import AppKit
import WebKit
import UniformTypeIdentifiers
import Carbon.HIToolbox

final class Panel: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    var onShortcut: ((String)->Void)?
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection([.command,.control,.shift,.option])
        if mods == [.command], let key = event.charactersIgnoringModifiers?.lowercased() {
            switch key {
            case "w": onShortcut?("hide"); return true
            case "n": onShortcut?("new"); return true
            case "k": onShortcut?("history"); return true
            case "q": NSApp.terminate(nil); return true
            case "1": onShortcut?("follow");return true
            default: break
            }
        }
        return super.performKeyEquivalent(with:event)
    }
}
// The borderless window has no system chrome, including the resize rim.
// These transparent, mouse-only edge zones preserve all eight resize handles.
final class ResizeZone: NSView {
    let horizontal: Int
    let vertical: Int
    var onResize: ()->Void = {}
    private var initial: (CGRect,CGPoint)?
    init(_ h: Int,_ v: Int) {
        horizontal=h;vertical=v
        super.init(frame:.zero)
        setAccessibilityElement(false)
    }
    required init?(coder:NSCoder) {fatalError("Not in a storyboard")}
    override var isOpaque: Bool {false}
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool {true}
    override func resetCursorRects() {
        super.resetCursorRects()
        let cursor:NSCursor
        if #available(macOS 15.0,*) {
            let edge: NSCursor.FrameResizePosition
            switch (horizontal,vertical) {
            case (-1,1):edge = .topLeft
            case (1,1):edge = .topRight
            case (-1,-1):edge = .bottomLeft
            case (1,-1):edge = .bottomRight
            case (0,1):edge = .top
            case (0,-1):edge = .bottom
            case (-1,0):edge = .left
            default:edge = .right
            }
            cursor = NSCursor.frameResize(position:edge,directions:.all)
        } else {cursor = horizontal == 0 ? .resizeUpDown : .resizeLeftRight}
        addCursorRect(bounds,cursor:cursor)
    }
    override func mouseDown(with event:NSEvent) {
        if let window {initial=(window.frame,NSEvent.mouseLocation)}
    }
    static func frame(_ old:CGRect,dx:CGFloat,dy:CGFloat,h:Int,v:Int,minSize:CGSize,maxSize:CGSize) -> CGRect {
        var r=old
        let w = min(maxSize.width,max(minSize.width,old.width+CGFloat(h)*dx))
        let height = min(maxSize.height,max(minSize.height,old.height+CGFloat(v)*dy))
        r.size=CGSize(width:w,height:height)
        if h < 0 {r.origin.x=old.maxX-w}
        if v < 0 {r.origin.y=old.maxY-height}
        return r.integral
    }
    override func mouseDragged(with event:NSEvent) {
        guard let (origin,start)=initial,let window else {return}
        let cur=NSEvent.mouseLocation
        let r=Self.frame(origin,dx:cur.x-start.x,dy:cur.y-start.y,h:horizontal,v:vertical,minSize:window.minSize,maxSize:window.maxSize)
        if r != window.frame {onResize();window.setFrame(r,display:true)}
    }
    override func mouseUp(with event:NSEvent) {initial=nil}
}

final class ClearRoot: NSView {
    override var isOpaque: Bool {false}
    override func layout() {
        super.layout()
        let s: CGFloat=5,c: CGFloat=13
        for zone in subviews.compactMap({$0 as? ResizeZone}) {
            let h=zone.horizontal,v=zone.vertical,corner=h != 0 && v != 0
            let w=h==0 ? bounds.width-2*c : (corner ? c : s)
            let height=v==0 ? bounds.height-2*c : (corner ? c : s)
            let x=h<0 ? 0 : h>0 ? bounds.width-w : c
            let y=v<0 ? 0 : v>0 ? bounds.height-height : c
            zone.frame=CGRect(x:x,y:y,width:w,height:height)
        }
    }
}

final class DragZone: NSView {
    override func mouseDown(with event:NSEvent) { window?.performDrag(with:event) }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
}
final class WebPanel: WKWebView {
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
}

struct DockGeometry {
    static func frame(for target: CGRect?, on screen: CGRect, existing: CGRect?) -> CGRect {
        let margin: CGFloat = 10, minW: CGFloat = 336
        let area = screen.insetBy(dx:margin,dy:margin)
        var w = min(existing?.width ?? 406,area.width)
        var h = min(existing?.height ?? min(820,area.height),area.height)
        var x = area.maxX-w
        var y = area.midY - h/2
        if let t = target, t.intersects(area), t.width > 260 && t.height > 260 {
            let right = area.maxX - t.maxX - margin
            let left = t.minX - area.minX - margin
            if right >= minW {
                w = min(w,right)
                x = t.maxX+margin
            } else if left >= minW {
                w = min(w,left)
                x = t.minX-margin-w
            } else {
                // Keep the main app unchanged when it occupies the entire screen.
                w = min(w,362)
                x = area.maxX-w
            }
            h = min(area.height,max(500,min(t.height,existing?.height ?? 920)))
            y = max(area.minY,min(area.maxY-h,t.maxY-h))
        }
        return CGRect(x:x,y:y,width:w,height:h).integral
    }
}

final class Host: NSObject, NSApplicationDelegate, NSWindowDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    var desk: Desk!
    var panel: Panel!
    var browser: WebPanel!
    var status: NSStatusItem!
    private let glass = NSVisualEffectView()
    var timer: Timer?
    var hotkey: EventHotKeyRef?
    var eventHandler: EventHandlerRef?
    var lastBounds: CGRect?
    var placing = false
    var manualDrag = false
    var ready = false
    let prefs = UserDefaults.standard
    var url: URL { Bundle.main.url(forResource:"index",withExtension:"html")! }
    var base: URL {
        #if QA
        return URL(fileURLWithPath:ProcessInfo.processInfo.environment["PANGWEN_TEST"]!,isDirectory:true)
        #else
        return FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Pangwen",isDirectory:true)
        #endif
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        signal(SIGPIPE,SIG_IGN)
        #if QA
        desk = Desk(Archive(base),local:LocalContext(base.appendingPathComponent("codex")))
        #else
        desk = Desk(Archive(base))
        #endif
        desk.emit = { [weak self] obj in self?.post(obj) }
        configureMenu()
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(self,name:"bridge")
        browser = WebPanel(frame:.zero,configuration:config)
        browser.navigationDelegate = self
        browser.setValue(false,forKey:"drawsBackground")
        browser.underPageBackgroundColor = .clear
        panel = Panel(contentRect:CGRect(x:0,y:0,width:408,height:768),styleMask:.borderless,backing:.buffered,defer:false)
        panel.title = "旁问 · Side Chat"
        panel.appearance = NSAppearance(named:.darkAqua)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.minSize = NSSize(width:336,height:446)
        panel.maxSize = NSSize(width:1150,height:2700)
        // Use the normal macOS window stack and stay on the user's current Space.
        panel.collectionBehavior = []
        panel.delegate = self
        panel.level = desk.library.floating ? .floating : .normal
        panel.animationBehavior = .documentWindow
        panel.onShortcut = { [weak self] cmd in self?.shortcut(cmd) }
        let root = ClearRoot(frame:panel.contentView!.bounds)
        root.wantsLayer=true
        root.layer?.cornerRadius=18
        root.layer?.cornerCurve = .continuous
        root.layer?.masksToBounds=true
        panel.contentView = root
        // Only the material behind the page is translucent. Never fade the
        // window or the web view, which would reduce text and image contrast.
        glass.frame = root.bounds
        glass.autoresizingMask = [.width,.height]
        glass.material = .hudWindow
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.alphaValue = 0.32
        root.addSubview(glass)
        browser.frame = root.bounds
        browser.autoresizingMask = [.width,.height]
        root.addSubview(browser)
        let zone = DragZone(frame:NSRect(x:0,y:root.bounds.height-51,width:root.bounds.width-190,height:51))
        zone.autoresizingMask = [.width,.minYMargin]
        root.addSubview(zone)
        for h in -1...1 {
            for v in -1...1 where h != 0 || v != 0 {
                let edge=ResizeZone(h,v)
                edge.onResize = { [weak self] in
                    guard let self else {return}
                    if self.desk.library.autoDock {
                        self.desk.library.autoDock=false
                        self.desk.saveSoon()
                        self.desk.publish()
                    }
                }
                root.addSubview(edge)
            }
        }
        root.needsLayout=true
        restore()
        browser.loadFileURL(url,allowingReadAccessTo:url.deletingLastPathComponent())
        #if !QA
        registerHotKey()
        #endif
        timer = Timer.scheduledTimer(withTimeInterval:1.25,repeats:true) { [weak self] _ in
            guard let self, self.panel.isVisible, self.ready else { return }
            self.desk.refresh()
            if self.desk.library.autoDock && !self.manualDrag {
                let b = self.bounds()
                if let b, b != self.lastBounds { self.place(b) }
            }
        }
        if let timer { timer.tolerance = 0.35 }
        #if QA
        print("Main screen and test frame",NSScreen.main?.visibleFrame ?? .zero,panel.frame)
        DispatchQueue.main.asyncAfter(deadline:.now()+15) { [weak self] in
            guard self?.ready != true else {return}
            print("FAIL WebKit did not initialize")
            exit(1)
        }
        #endif
        NotificationCenter.default.addObserver(self,selector:#selector(screenChange),name:NSApplication.didChangeScreenParametersNotification,object:nil)
    }
    func webView(_ webView:WKWebView,decidePolicyFor navigationAction:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void) {
        let dest = navigationAction.request.url
        if navigationAction.targetFrame?.isMainFrame == true, dest?.isFileURL == true, dest?.standardizedFileURL == url.standardizedFileURL {
            decisionHandler(.allow)
        } else { decisionHandler(.cancel) }
    }
    func webViewWebContentProcessDidTerminate(_ webView:WKWebView) {
        ready = false
        browser.loadFileURL(url,allowingReadAccessTo:url.deletingLastPathComponent())
    }
    func configureMenu() {
        let menu = NSMenu()
        let item = NSMenuItem()
        menu.addItem(item)
        let file = NSMenu()
        file.addItem(withTitle:"隐藏旁问",action:#selector(hide),keyEquivalent:"w").target = self
        file.addItem(withTitle:"退出旁问",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item.submenu = file
        let edit = NSMenuItem()
        edit.title = "编辑"
        let commands = NSMenu(title:"编辑")
        for (title,sel,key) in [("撤销","undo:","z"),("重做","redo:","Z"),("剪切","cut:","x"),("复制","copy:","c"),("粘贴","paste:","v"),("全选","selectAll:","a")] {
            commands.addItem(withTitle:title,action:Selector(sel),keyEquivalent:key)
        }
        edit.submenu = commands
        menu.addItem(edit)
        NSApp.mainMenu = menu
        #if !QA
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        status.button?.image = NSImage(systemSymbolName:"bubble.left.and.bubble.right",accessibilityDescription:"旁问")
        status.button?.toolTip = "旁问 · 点击显示或隐藏，右键打开菜单"
        status.button?.target = self
        status.button?.action = #selector(statusClick(_:))
        status.button?.sendAction(on:[.leftMouseUp,.rightMouseUp])
        #endif
    }
    @objc func statusClick(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            let menu = NSMenu()
            menu.addItem(withTitle:panel.isVisible ? "隐藏旁问" : "显示旁问",action:#selector(toggle),keyEquivalent:"").target = self
            menu.addItem(withTitle:"重新靠近 Codex",action:#selector(dock),keyEquivalent:"").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle:"退出旁问",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
            menu.popUp(positioning:nil,at:NSPoint(x:0,y:sender.bounds.minY+2),in:sender)
        } else { toggle() }
    }
    func registerHotKey() {
        var keySpec = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        let ptr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _,_,data in
            guard let data else { return OSStatus(eventNotHandledErr) }
            let app = Unmanaged<Host>.fromOpaque(data).takeUnretainedValue()
            DispatchQueue.main.async { app.toggle() }
            return noErr
        },1,&keySpec,ptr,&eventHandler)
        let keyID = EventHotKeyID(signature:0x50574E51,id:1)
        RegisterEventHotKey(UInt32(kVK_ANSI_J),UInt32(cmdKey | optionKey),keyID,GetApplicationEventTarget(),0,&hotkey)
    }
    @objc func toggle() {
        // A visible but covered window should be raised on request, never by polling.
        if panel.isVisible && panel.isKeyWindow && NSApp.isActive { hide() }
        else { reveal(true) }
    }
    @objc func hide() {
        desk.save()
        panel.orderOut(nil)
    }
    func reveal(_ focus: Bool) {
        desk.refresh(force:true)
        if desk.library.autoDock { place(bounds()) }
        if focus {
            NSApp.activate()
            panel.makeKeyAndOrderFront(nil)
            panel.makeFirstResponder(browser)
            post(["kind":"focus"])
        } else { panel.orderFront(nil) }
    }
    @objc func dock() {
        desk.library.autoDock = true
        place(bounds(),reset:true)
        desk.save()
        desk.publish()
        panel.orderFront(nil)
    }
    func bounds() -> CGRect? {
        // Electron stores screen coordinates relative to the upper left of the primary display.
        guard let raw = desk.local.desktopBounds(), let primary = NSScreen.screens.first else { return nil }
        return CGRect(x:raw.minX,y:primary.frame.maxY-raw.maxY,width:raw.width,height:raw.height)
    }
    func place(_ b: CGRect?,reset: Bool = false) {
        lastBounds = b
        let screen = NSScreen.screens.max { l,r in
            func area(_ x: NSScreen) -> CGFloat {
                let overlap = (b ?? panel.frame).intersection(x.frame)
                return overlap.isNull ? 0 : overlap.width * overlap.height
            }
            return area(l) < area(r)
        } ?? NSScreen.main
        guard let screen else { return }
        let newFrame = DockGeometry.frame(for:b,on:screen.visibleFrame,existing:reset ? nil : panel.frame)
        placing = true
        panel.setFrame(newFrame,display:true)
        placing = false
    }
    func restore() {
        if let saved = prefs.string(forKey:"PangwenWindowFrame") {
            let rect = NSRectFromString(saved)
            if NSScreen.screens.contains(where: { $0.visibleFrame.intersection(rect).height>250 && $0.visibleFrame.intersection(rect).width>260 }) {
                panel.setFrame(rect,display:false)
                if !desk.library.autoDock { return }
            }
        }
        place(bounds(),reset:prefs.string(forKey:"PangwenWindowFrame") == nil)
    }
    @objc func screenChange() {
        if desk.library.autoDock || !NSScreen.screens.contains(where: { $0.visibleFrame.intersection(panel.frame).width > 120 }) { place(bounds()) }
    }
    func windowWillMove(_ notification:Notification) { if !placing { manualDrag = true } }
    func windowDidMove(_ notification:Notification) {
        guard !placing else { return }
        if manualDrag {
            manualDrag = false
            if desk.library.autoDock {
                desk.library.autoDock = false
                desk.saveSoon()
                desk.publish()
            }
        }
        prefs.set(NSStringFromRect(panel.frame),forKey:"PangwenWindowFrame")
    }
    func windowDidResize(_ notification:Notification) {
        if !placing, ready {prefs.set(NSStringFromRect(panel.frame),forKey:"PangwenWindowFrame")}
    }
    func windowDidEndLiveResize(_ notification:Notification) {
        prefs.set(NSStringFromRect(panel.frame),forKey:"PangwenWindowFrame")
    }
    func windowShouldClose(_ sender:NSWindow) -> Bool { hide();return false }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool) -> Bool { if ready {reveal(true)};return true }
    func applicationWillTerminate(_ notification:Notification) {
        timer?.invalidate()
        if let hotkey { UnregisterEventHotKey(hotkey) }
        if let eventHandler { RemoveEventHandler(eventHandler) }
        desk?.close()
    }
    func post(_ obj: Object) {
        guard ready else { return }
        browser.callAsyncJavaScript("window.receive(packet)",arguments:["packet":obj],in:nil,in:.page) { result in
            #if QA
            if case .failure(let err) = result { print("JS failure",err) }
            #endif
        }
    }
    func shortcut(_ type: String) {
        switch type {
        case "hide":hide()
        case "new","follow":desk.choose(type);post(["kind":"focus"])
        default:post(["kind":"shortcut","name":type])
        }
    }
    func export() {
        let text = desk.chat.markdown
        let dialog = NSSavePanel()
        dialog.nameFieldStringValue = "旁问-" + String(desk.chat.title.prefix(45)).replacingOccurrences(of:"/",with:"-").replacingOccurrences(of:":",with:"-") + ".md"
        dialog.beginSheetModal(for:panel) { [weak self] result in
            guard result == .OK,let file = dialog.url else { return }
            do {
                try text.write(to:file,atomically:true,encoding:.utf8)
                self?.desk.toast("已导出 Markdown")
            } catch { self?.desk.toast("未能写入文件，请检查保存位置。") }
        }
    }
    func pictureAction(_ action: String, value: String, id: String) {
        let payload: String
        if id.isEmpty {payload = value}
        else {
            guard desk.chat.exchanges.contains(where:{$0.picture == id}),
                  let url = desk.pictures.dataURL(id) else {desk.toast("插图已不可用。");return}
            payload = url
        }
        guard let data = Pictures.decode(payload) else {desk.toast("图片无法读取，请重试。");return}
        if action == "copyPNG" {
            let board = NSPasteboard.general
            board.clearContents()
            desk.toast(board.setData(data,forType:.png) ? "已复制图片" : "未能复制图片")
            return
        }
        let dialog = NSSavePanel()
        dialog.allowedContentTypes = [.png]
        dialog.nameFieldStringValue = id.isEmpty ? "旁问-图解.png" : "旁问-插图.png"
        dialog.beginSheetModal(for:panel) { [weak self] response in
            guard response == .OK, let file = dialog.url else {return}
            do {
                try data.write(to:file,options:.atomic)
                self?.desk.toast("已保存图片")
            } catch {self?.desk.toast("未能保存图片，请检查所选文件夹。")}
        }
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url?.standardizedFileURL == url.standardizedFileURL,
              let data = message.body as? Object, let action = data["action"] as? String else { return }
        let s = data["value"] as? String ?? ""
        let id = data["id"] as? String ?? ""
        switch action {
        case "ready":
            ready = true
            post(["kind":"keys","shortcut":hotkey != nil])
            #if QA
            runQA()
            #else
            reveal(false)
            #endif
        case "hide":hide()
        case "quit":NSApp.terminate(nil)
        case "dock":dock()
        case "edit":desk.edit(s,id:id)
        case "send":
            desk.send(s,id:id,seen:data["seen"] as? String ?? "",seenQuote:data["quote"] as? String,
                      seenImage:data["image"] as? String,seenScope:data["scope"] as? String,visual:data["visual"] as? String)
        case "quote":desk.selectQuote(s,passage:id,chatID:data["chat"] as? String ?? "")
        case "picture":desk.loadPicture(id,chatID:s)
        case "attach":desk.attach(id,chatID:s)
        case "savePNG","copyPNG":pictureAction(action,value:s,id:id)
        case "sync":
            desk.refresh(force:true)
            if desk.contextIssue == nil {desk.toast("已重新读取当前会话")}
        case "stop":desk.stop()
        case "history":desk.history(s)
        case "sources":desk.sources()
        case "passages":desk.passages(s)
        case "preview":desk.preview(id)
        case "choose":desk.choose(s,id:id)
        case "remove":desk.remove(id)
        case "export":export()
        case "settings":
            switch id {
            case "effort": if ["low","medium","high"].contains(s) {desk.library.effort = s}
            case "enter": desk.library.enterSends = s == "yes"
            case "darkness":
                desk.library.darkness = min(100,max(48,Int(s) ?? 72))
                desk.save()
                desk.publish()
                return
            case "size": desk.library.fontSize = max(13,min(21,Int(s) ?? 15))
            case "dock": desk.library.autoDock = s == "yes"; if desk.library.autoDock {dock()}
            case "floating":
                desk.library.floating = s == "yes"
                panel.level = desk.library.floating ? .floating : .normal
                desk.toast(desk.library.floating ? "已置顶，再点图钉可取消" : "已恢复正常窗口顺序")
            default: return
            }
            desk.save()
            desk.publish()
        case "copy":
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(s,forType:.string)
            desk.toast("已复制")
        case "link":
            if let link = URL(string:s),["http","https"].contains(link.scheme?.lowercased() ?? ""),link.host != nil { NSWorkspace.shared.open(link) }
        #if QA
        case "qa": print("QA JS",s)
        #endif
        default: break
        }
    }
}
