import AppKit
import WebKit
extension Host {
    func runQA() {
        timer?.invalidate()
        panel.alphaValue = 0.001
        panel.setFrame(NSRect(x:180,y:100,width:404,height:774),display:true)
        panel.orderFrontRegardless()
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
    @MainActor func qaFlow() async throws {
        try await js("!!view && view.passage.id==='t2' && document.body.scrollWidth===window.innerWidth")
        try await snapshot("01-home")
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
        try await js("view.selected==='t1' && !view.follow")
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
        panel.orderFrontRegardless()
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
            panel.orderFrontRegardless()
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
        try await js("view.messages.length===1 && !view.follow")
        try await js("$('more').click();true")
        try await snapshot("08-settings")
        try await js("$('dismiss').click();true")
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
