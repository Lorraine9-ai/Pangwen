import AppKit

let app = NSApplication.shared
let host = Host()
app.setActivationPolicy(.accessory)
app.delegate = host
app.run()
