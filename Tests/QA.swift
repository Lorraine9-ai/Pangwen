import AppKit
import WebKit
import SQLite3
extension Host {
    func runQA() {
        timer?.invalidate()
        panel.alphaValue = 0.001
        panel.setFrame(NSRect(x:180,y:100,width:404,height:774),display:true)
        panel.orderFront(nil)
        desk.publish()
        print("QA ready.")
        Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds:400_000_000)
                try await qaFlow()
                print("PASS WebKit / native app")
                exit(0)
            } catch {
                print("FAIL WebKit check:",error)
                exit(1)
            }
        }
    }
    @MainActor func snapshot(_ name:String) async throws {
        try await Task.sleep(nanoseconds:310_000_000)
        let image = try await browser.takeSnapshot(configuration:nil)
        let bitmap = NSBitmapImageRep(data:image.tiffRepresentation!)!
        try bitmap.representation(using:.png,properties:[:])!.write(to:base.appendingPathComponent(name+".png"))
    }
    @MainActor func js(_ script:String) async throws {
        let value = try await browser.evaluateJavaScript(script)
        if let b = value as? Bool, !b { throw Notice("JS assertion: "+script) }
        try await Task.sleep(nanoseconds:150_000_000)
    }
    @MainActor func qaOrdering() async throws {
        let layout=ResizeZone.frame(CGRect(x:80,y:100,width:490,height:600),dx:430,dy:410,h:-1,v:-1,minSize:panel.minSize,maxSize:panel.maxSize)
        guard layout.width==336,layout.height==446,layout.maxX==570,layout.maxY==700,
              panel.contentView?.subviews.compactMap({$0 as? ResizeZone}).count == 8 else {throw Notice("Borderless sizing")}
        guard !panel.isOpaque,!panel.hasShadow,panel.styleMask.isEmpty,panel.level == .normal, panel.canBecomeMain, !panel.styleMask.contains(.nonactivatingPanel),
              !panel.collectionBehavior.contains(.canJoinAllSpaces), !panel.collectionBehavior.contains(.fullScreenAuxiliary),
              !panel.collectionBehavior.contains(.ignoresCycle), !desk.library.floating else { throw Notice("Expected normal window") }
        let other = NSWindow(contentRect:panel.frame,styleMask:[.titled],backing:.buffered,defer:false)
        other.alphaValue=0.002
        other.isReleasedWhenClosed=false
        defer {other.orderOut(nil);other.close()}
        func isAbove(_ a:NSWindow,_ b:NSWindow) -> Bool {
            let ids=NSWindow.windowNumbers(options:[])?.map(\.intValue) ?? []
            guard let ai=ids.firstIndex(of:a.windowNumber),let bi=ids.firstIndex(of:b.windowNumber) else {return false}
            return ai < bi
        }
        other.orderFront(nil)
        try await Task.sleep(nanoseconds:280_000_000)
        guard isAbove(other,panel) else {throw Notice("Normal window must cover side chat")}
        desk.refresh(force:true)
        place(bounds())
        try await Task.sleep(nanoseconds:240_000_000)
        guard isAbove(other,panel) else {throw Notice("Sync and docking must not raise side chat")}
        panel.orderFront(nil)
        try await Task.sleep(nanoseconds:180_000_000)
        guard isAbove(panel,other) else {throw Notice("Bring side chat forward on demand")}
        try await js("$('pin').click();true")
        other.orderFront(nil)
        try await Task.sleep(nanoseconds:220_000_000)
        guard panel.level == .floating && isAbove(panel,other) && Archive(base).load().floating else {throw Notice("Explicit pin")}
        try await js("$('pin').click();true")
        other.orderFront(nil)
        try await Task.sleep(nanoseconds:220_000_000)
        guard panel.level == .normal && isAbove(other,panel) && !Archive(base).load().floating else {throw Notice("Unpin")}
        panel.setFrame(NSRect(x:180,y:100,width:404,height:774),display:true)
        try await js("$('toast').hidden=true;true")
        print("PASS native window ordering, polling, docking, pin, unpin")
    }
    @MainActor func waitForModel(_ name: String, timeout: Double = 200) async throws -> Exchange {
        let end = Date().addingTimeInterval(timeout)
        try await Task.sleep(nanoseconds:300_000_000)
        while desk.busy && Date()<end {try await Task.sleep(nanoseconds:300_000_000)}
        guard !desk.busy, let message = Archive(base).load().chats.first?.exchanges.last else {throw Notice("Timeout \(name)")}
        print("Live check",name,message.state,message.reply.count,message.error ?? "",message.mediaWarning ?? "")
        guard message.state=="done" else {throw Notice("Live \(name)")}
        try await Task.sleep(nanoseconds:300_000_000)
        return message
    }
    @MainActor func qaVisuals() async throws {
        let b = "10000000-0000-7000-a000-000000000002"
        var db: OpaquePointer?
        let testDB = base.appendingPathComponent("codex/.codex-global-state.sqlite")
        guard sqlite3_open_v2(testDB.path,&db,SQLITE_OPEN_READWRITE,nil) == SQLITE_OK,
              sqlite3_exec(db,"UPDATE settings SET value='{\"route\":\"/local/\(b)\"}' WHERE key='desktop-last-route-v1'",nil,nil,nil) == SQLITE_OK else {throw Notice("test fixture")}
        sqlite3_close(db)
        desk.choose("follow")
        try await Task.sleep(nanoseconds:250_000_000)
        try await js("view.count===9 && view.follow && view.passage.id==='b9' && $('mode').textContent.includes('9')")
        try await js("$('ref').click();true")
        try await js("const field=document.querySelector('input.search');field.value='selection sort';field.dispatchEvent(new Event('input'));true")
        try await Task.sleep(nanoseconds:300_000_000)
        try await js("turns.length===1 && turns[0].number===3 && $('turnResults').innerText.includes('Selection Sort')")
        try await snapshot("10-search")
        try await js("$('turnResults').querySelector('button[title^=查看]').click();true")
        try await js("page==='preview' && document.querySelectorAll('.match').length===1 && document.querySelector('.match').textContent.includes('选择排序')")
        try await snapshot("11-match")
        try await js("document.querySelector('.match>button').click();true")
        try await js("view.selected==='b3' && view.quote.includes('Selection Sort') && view.follow && !$('attached').hidden")
        try await js("$('range').click();document.querySelectorAll('#content .row')[1].click();true")
        try await js("view.scope==='all' && !!view.quote && $('range').innerText==='全会话'")
        try await js("$('visual').click();document.querySelectorAll('#content .row')[1].click();true")
        try await js("view.visual==='diagram' && $('visual').classList.contains('active')")
        try await js("setInput('这段里，为什么第一轮要交换 5 和 1？');true")
        try await snapshot("12-quote")
        hide()
        let saved = Archive(base).load().chats.first
        guard saved?.visual == .diagram, saved?.quote?.contains("Selection Sort") == true, saved?.draft.contains("交换") == true else {throw Notice("draft context restore")}
        panel.orderFront(nil)
        try await js("setInput('');choose('passage');true")
        try await js("!view.quote && view.passage.id==='b9' && view.visual==='diagram'")
        if ProcessInfo.processInfo.environment["PANGWEN_LIVE"]=="1" {
            try await js("setInput('请找出 selection sort 所在的原文小节名及轮次，按那里的原数组做一个分步图解。');$('send').click();true")
            let m = try await waitForModel("older turn + diagram")
            guard m.reply.contains("萤火虫"),m.links?["3"]=="b3" else {throw Notice("old answer")}
            try await js("!!document.querySelector('.diagram canvas') && !document.querySelector('.answer pre') && !!document.querySelector('.citation')")
            try await snapshot("13-live-diagram")
        }
        desk.chat.visual = nil
        desk.chat.draftReferenceID = nil
        let code = """
        它在 [第3轮] 的 **4.7 萤火虫练习**。每一轮把剩下的最小值放到最前面。

        ```pangwen
        {"title":"选择排序 · 从小到大","kind":"array","frames":[
        {"label":"第一轮 · 找到最小值","caption":"最小值 1 在末尾，把它和开头的 5 交换。","values":[5,2,4,1],"active":[0,3],"swap":[0,3]},
        {"label":"第一轮 · 1 已经归位","caption":"接下来只需检查右边的 2、4、5。","values":[1,2,4,5],"done":[0],"active":[1,2,3]},
        {"label":"第二轮 · 检查 2","caption":"2 已在剩余元素的最前面，无需交换。","values":[1,2,4,5],"done":[0,1]},
        {"label":"第三轮 · 排序完成","caption":"4 也在正确位置，整个数组已按升序排列。","values":[1,2,4,5],"done":[0,1,2,3]}]}
        ```
        """
        panel.setFrame(NSRect(x:155,y:75,width:416,height:904),display:true)
        let lesson = Exchange(question:"选择排序在哪一节？能画给我看吗？",referenceID:"b9",reference:"怎么检查数组越界？",reply:code,state:"done",number:9,links:["3":"b3","9":"b9"],contextInfo:"已带入 9 轮",visual:.diagram)
        desk.chat.exchanges=[lesson]
        desk.chat.scope = .through
        desk.save()
        desk.publish()
        try await Task.sleep(nanoseconds:250_000_000)
        try await js("bottom();input.blur();document.querySelectorAll('.diagram canvas').length===1 && document.querySelector('.stepCount').textContent==='1 / 4'")
        try await snapshot("14-diagram")
        try await js("document.querySelector('button[title=下一步]').click();document.querySelector('.stepCount').textContent==='2 / 4' && document.querySelector('.visualInfo').innerText.includes('归位')")
        try await js("document.querySelector('.stage').click();page==='viewer' && !!document.querySelector('.viewer canvas')")
        try await js("document.querySelector('.zoom button:last-child').click();document.querySelector('.zoom span').innerText==='150%'")
        try await snapshot("15-zoom")
        try await js("closeSheet();document.querySelector('.citation').click();true")
        try await js("page==='preview' && $('heading').textContent.includes('3') && content.innerText.includes('萤火虫')")
        try await js("closeSheet();document.querySelector('.askVisual').click();input.value.includes('第 2 步') && input.value.includes('只需检查')")
        try await js("setInput('');document.querySelector('.steps button').click();true")
        for _ in 0..<60 {
            try await Task.sleep(nanoseconds:200_000_000)
            let text=try await browser.evaluateJavaScript("document.querySelector('.stepCount').textContent") as? String
            if text == "3 / 4" || text == "4 / 4" {break}
        }
        try await js("if(document.querySelector('.steps button').title==='暂停')document.querySelector('.steps button').click();['3 / 4','4 / 4'].includes(document.querySelector('.stepCount').textContent)")
        try await js(#"""
          const diagrams=[
            {kind:"flow",frames:[{nodes:["起点","中间","终点"],active:[1]}]},
            {kind:"bars",frames:[{labels:["小组 A","小组 B"],values:[3,7]}]},
            {kind:"plot",frames:[{series:[{name:"y=x²",points:[[-2,4],[-1,1],[0,0],[1,1],[2,4]]}],markers:[[1,1,"P"]]}]},
            {kind:"drawing",frames:[{shapes:[["arrow",20,50,295,50,"blue"],["circle",185,140,65,"green","#edfff6"],["text",185,145,"圆","green",24],["script","alert(1)"]]}]}
          ];diagrams.every(obj=>{const spec=PangwenVisual.parse(JSON.stringify(obj));return PangwenVisual.render(spec,0).width===1080 && PangwenVisual.png(spec,0).startsWith('data:image/png;base64,')})
          """#)
        try await js(#"""
          const fbox=el("div"),fence="```pangwen\n";rich(fence+'{"kind":"array"',fbox,false,{});
          !!fbox.querySelector(".drawingWait")&&!fbox.innerText.includes("kind")
          """#)
        try await js(#"""
          rich(fence+'{"kind":"drawing","title":"<img src=x onerror=alert(1)>","frames":[{"shapes":[["text",80,80,"<script>","red"]]}]}\n```',fbox,true,{});
          !!fbox.querySelector('canvas')&&!fbox.querySelector("script,img,object,iframe")
          """#)
        try await js(#"rich(fence+'broken\n```',fbox,true,{});!!fbox.querySelector('.diagramError') && !fbox.querySelector('pre')"#)
        guard let png = try await browser.evaluateJavaScript("PangwenVisual.png(PangwenVisual.parse(JSON.stringify(diagrams[3])),0)") as? String else {throw Notice("PNG export")}
        let picture = try desk.pictures.save(png)
        guard desk.pictures.dataURL(picture)==png else {throw Notice("image read")}
        desk.chat.exchanges[0].picture = picture
        desk.save()
        desk.publish()
        try await Task.sleep(nanoseconds:500_000_000)
        try await js("document.querySelector('.picture img')?.naturalWidth===1080")
        try await js("document.querySelector('.picture .askVisual').click();true")
        try await js("!!view.attached && $('attached').innerText.includes('插图')")
        try await js("$('attached').querySelector('button').click();true")
        try await js("!view.attached")
        // Optionally replay an image generated by the synthetic seedling test
        // without charging for a second image. Read only the isolated QA fixture.
        if ProcessInfo.processInfo.environment["PANGWEN_REPLAY"]=="1" {
            let seed=try Data(contentsOf:base.appendingPathComponent("sample-seedling.png"))
            let id=try desk.pictures.save(seed.base64EncodedString())
            guard let optimized=desk.pictures.modelInput(id),optimized.hasPrefix("data:image/") else {throw Notice("input image")}
            print("Image request size",optimized.utf8.count,"original",seed.count)
            desk.choose("new")
            desk.chat.exchanges=[Exchange(question:"生成一张关于光合作用的插图。",reference:"",reply:"植物通过光合作用储存能量。",state:"done",visual:.illustration,picture:id)]
            desk.save();desk.publish()
            try await Task.sleep(nanoseconds:700_000_000)
            try await js("document.querySelector('.picture img').naturalWidth>300")
            try await snapshot("16-live-image")
            try await js("document.querySelector('.picture .askVisual').click();true")
            try await js("setInput('根据这张插图，用一句话描述植物的根在什么位置。');$('send').click();true")
            let reply=try await waitForModel("image follow-up")
            guard reply.attached==id && reply.reply.contains("根") else {throw Notice("image follow-up")}
            try await snapshot("17-image-followup")
        }
        if ProcessInfo.processInfo.environment["PANGWEN_IMAGE"]=="1" {
            desk.choose("new")
            try await Task.sleep(nanoseconds:250_000_000)
            try await js("$('visual').click();document.querySelectorAll('#content .row')[2].click();true")
            try await js("view.visual==='illustration'")
            try await js("setInput('画一张无字插图。阳光从左上照在一株嫩苗上，能看见土壤里的根。用一句话解释植物如何获得能量。');$('send').click();true")
            let image = try await waitForModel("image_generation",timeout:405)
            guard let id=image.picture,desk.pictures.dataURL(id) != nil else {throw Notice("generated image")}
            try await js("document.querySelector('.picture img').naturalWidth>300")
            try await snapshot("16-live-image")
            try await js("document.querySelector('.picture .askVisual').click();true")
            try await js("setInput('请用一句话说明这张图里植物的根在什么位置。');$('send').click();true")
            let reply = try await waitForModel("image follow-up")
            guard reply.attached == id && reply.reply.contains("根") else {throw Notice("image follow-up")}
            try await snapshot("17-image-followup")
        }
        desk.choose("new")
        try await Task.sleep(nanoseconds:150_000_000)
        desk.choose("history",id:saved!.id)
        try await Task.sleep(nanoseconds:500_000_000)
        try await js("!!document.querySelector('.diagram canvas')&&document.querySelector('.picture img').naturalWidth===1080")
        desk.remove(desk.chat.id)
        guard desk.pictures.dataURL(picture)==nil else {throw Notice("image cleanup")}
        desk.chat.exchanges=[lesson]
        desk.save();desk.publish()
        try await Task.sleep(nanoseconds:350_000_000)
    }
    @MainActor func qaFlow() async throws {
        try await js("!!view && view.passage.id==='t2' && document.body.scrollWidth===window.innerWidth")
        try await snapshot("01-home")
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
            let start = try Data(contentsOf:base.appendingPathComponent("01-home.png"))
            let alpha=NSBitmapImageRep(data:start)?.colorAt(x:8,y:650)?.alphaComponent ?? 1
            print("Backdrop alpha",alpha)
            if abs(alpha-0.72)>0.04 {throw Notice("Transparency pass")}
        }
        try await qaOrdering()
        let bounds = panel.contentView!.superview!.bounds
        for offset in [24,60,92,125,157] {
            if let view = panel.contentView!.superview!.hitTest(NSPoint(x:bounds.width-CGFloat(offset),y:bounds.height-26)) {
                print("Toolbar hit target",offset,NSStringFromClass(type(of:view)))
            }
        }
        let right = DockGeometry.frame(for:CGRect(x:44,y:54,width:961,height:1029),on:CGRect(x:0,y:53,width:1728,height:1031),existing:nil)
        if right.minX < 1005 || right.maxX > 1728 {throw Notice("Docking on right")}
        let left = DockGeometry.frame(for:CGRect(x:590,y:0,width:940,height:888),on:CGRect(x:0,y:0,width:1530,height:900),existing:nil)
        if left.maxX > 590 || left.minX < 0 {throw Notice("Docking on left")}
        try await js("$('ref').click();true")
        try await snapshot("02-turns")
        try await js("page==='passages' && document.querySelectorAll('.group').length===2")
        try await js("document.querySelectorAll('.group')[1].querySelector('button').click();true")
        try await js("view.selected==='t1' && view.follow")
        try await js("$('inspect').click();true")
        try await snapshot("03-original")
        try await js("page==='preview' && !!document.querySelector('.katex')")
        try await js("$('dismiss').click();$('source').click();true")
        try await snapshot("04-sources")
        try await js("page==='sources' && sources.length===2")
        try await js("document.querySelector('#content .row').click();true")
        try await js("view.follow && view.passage.id==='t2'")
        try await js("setInput('中文草稿');input.dispatchEvent(new KeyboardEvent('keydown',{key:'Enter',isComposing:true,bubbles:true}));!sendLock")
        try await js("input.value==='中文草稿'")
        if desk.chat.draft != "中文草稿" || desk.busy {throw Notice("IME")}
        hide()
        if Archive(base).load().chats.first?.draft != "中文草稿" {throw Notice("Draft")}
        panel.orderFront(nil)
        if ProcessInfo.processInfo.environment["PANGWEN_LIVE"] == "1" {
            try await js("setInput('刚才原文用什么自然现象举例？用一句话回答。');$('send').click();true")
            try await Task.sleep(nanoseconds:300_000_000)
            guard desk.busy else {throw Notice("Send")}
            hide()
            for _ in 0..<180 {
                if !desk.busy {break}
                try await Task.sleep(nanoseconds:350_000_000)
            }
            let saved = Archive(base).load().chats.first?.exchanges.last
            print("Saved answer:",saved?.reply ?? "-",saved?.error ?? "-")
            guard let saved,saved.state=="done",saved.reply.contains("雨") else {throw Notice("Live")}
            panel.orderFront(nil)
            try await snapshot("05-live")
        }
        try await js("setInput('');input.blur();true")
        desk.chat.draft = ""
        desk.chat.exchanges = [Exchange(question:"能用具体数字把这个例子算一遍吗？",referenceID:"t2",reference:"如何用贝叶斯公式更新一个判断？",reply:"假设过去 100 天中，有 **20 天下雨**。我们再看看地面湿的天数。\n\n| 天气 | 地面湿 | 地面干 |\n|---|---:|---:|\n| 下雨 | 18 | 2 |\n| 没下雨 | 8 | 72 |\n\n现在看到地面湿了，范围就缩小到 26 天。其中 18 天下过雨，所以\n\n$$P(下雨 \\mid 地面湿)=\\frac{18}{26}\\approx69\\%$$\n\n新证据使判断从 **20%** 更新到了 **约 69%**。",state:"done")]
        desk.save()
        desk.publish()
        try await snapshot("06-reply")
        try await js("!!document.querySelector('.katex') && !!document.querySelector('table') && !document.querySelector('img') && document.querySelector('.katex-html').textContent.includes('%')")
        try await js(#"let f=el('div');rich('行内 \\(a^2+b^2\\) 和 \\[x_1=0\\]，以及 '+String.fromCharCode(96)+'$5$'+String.fromCharCode(96),f);f.querySelectorAll('.katex').length===2 && f.querySelector('code').textContent==='$5$'"#)
        try await js("$('new').click();true")
        try await js("view.messages.length===0")
        try await js("$('history').click();true")
        try await snapshot("07-history")
        try await js("$('found').querySelector('button').click();true")
        try await js("view.messages.length===1 && view.follow")
        try await js("$('more').click();true")
        try await snapshot("08-settings")
        try await js("!!$('darkness') && view.darkness===72 && $('darkness').value==='72'")
        try await js("const shade=$('darkness');shade.value=58;shade.dispatchEvent(new Event('input'));shade.dispatchEvent(new Event('change'));true")
        try await js("view.darkness===58 && document.documentElement.style.getPropertyValue('--tint')==='0.58'")
        guard Archive(base).load().tint == 58 else {throw Notice("tint persistence")}
        try await js("$('darkness').value=72;$('darkness').dispatchEvent(new Event('input'));$('darkness').dispatchEvent(new Event('change'));true")
        try await js("$('dismiss').click();true")
        try await js("['context','composer','input','visual'].every(id=>getComputedStyle($(id)).borderTopWidth==='0px' && getComputedStyle($(id)).boxShadow==='none')")
        try await js("getComputedStyle(document.body).color==='rgb(255, 255, 255)' && (matchMedia('(prefers-reduced-transparency: reduce)').matches || getComputedStyle($('backdrop')).backgroundColor.includes('0.72'))")
        try await qaVisuals()
        panel.setFrame(NSRect(x:100,y:80,width:336,height:446),display:true)
        panel.appearance=NSAppearance(named:.darkAqua)
        try await snapshot("09-small")
        try await js("document.body.scrollWidth===window.innerWidth && $('input').getBoundingClientRect().bottom<window.innerHeight")
        try await js("const tmp=el('div');rich('<img src=x onerror=alert(1)> [x](javascript:alert(1)) ![img](https://example.org/file)',tmp);!tmp.querySelector('img,script,iframe,object,a[href]')")
        try await js("let m=view.messages[0];m.reply='一段很长的文字。'.repeat(400);m.state='streaming';stream(m);log.scrollTop=0;true")
        try await js("view.messages[0].reply+='新增内容';stream(view.messages[0]);log.scrollTop<5")
        try await js("window.receive({kind:'focus'});input.value='另一个草稿';input.dispatchEvent(new Event('input'));true")
        desk.close()
        guard Archive(base).load().chats.first?.draft == "另一个草稿" else { throw Notice("Restart") }
    }
}
