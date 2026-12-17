import AppKit

let out = URL(fileURLWithPath:CommandLine.arguments[1])
func color(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat) -> NSColor { NSColor(srgbRed:r/255,green:g/255,blue:b/255,alpha:1) }
func make(_ points:Int,_ scale:Int) throws {
    let size = points * scale
    let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    rep.size = NSSize(width:size,height:size)
    let ctx = NSGraphicsContext(bitmapImageRep:rep)!
    NSGraphicsContext.current = ctx
    ctx.cgContext.scaleBy(x:CGFloat(size)/1024,y:CGFloat(size)/1024)
    let bg = NSBezierPath(roundedRect:NSRect(x:90,y:90,width:844,height:844),xRadius:191,yRadius:191)
    NSGraphicsContext.saveGraphicsState()
    let s=NSShadow();s.shadowBlurRadius=24;s.shadowOffset=NSSize(width:0,height:-12);s.shadowColor=NSColor.black.withAlphaComponent(0.21);s.set()
    color(18,118,100).setFill();bg.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting:color(36,164,138),ending:color(10,87,79))!.draw(in:bg,angle:-70)
    let small = NSBezierPath(roundedRect:NSRect(x:369,y:292,width:427,height:330),xRadius:98,yRadius:98)
    color(146,235,201).setFill();small.fill()
    let tail = NSBezierPath();tail.move(to:NSPoint(x:666,y:311));tail.line(to:NSPoint(x:751,y:247));tail.line(to:NSPoint(x:751,y:343));tail.close();tail.fill()
    let large = NSBezierPath(roundedRect:NSRect(x:215,y:405,width:485,height:354),xRadius:114,yRadius:114)
    let t = NSBezierPath();t.move(to:NSPoint(x:259,y:490));t.line(to:NSPoint(x:259,y:339));t.line(to:NSPoint(x:403,y:439));t.close()
    NSColor.white.setFill();large.fill();t.fill()
    let strokes=NSBezierPath();strokes.lineWidth=42;strokes.lineCapStyle = .round
    strokes.move(to:NSPoint(x:337,y:630));strokes.line(to:NSPoint(x:575,y:630))
    strokes.move(to:NSPoint(x:337,y:534));strokes.line(to:NSPoint(x:487,y:534))
    color(19,121,104).setStroke();strokes.stroke()
    NSGraphicsContext.current = nil
    let path = out.appendingPathComponent("icon_\(points)x\(points)"+(scale==2 ? "@2x" : "")+".png")
    try rep.representation(using:.png,properties:[:])!.write(to:path)
}
for n in [16,32,128,256,512] { try make(n,1);try make(n,2) }
func block(_ type: String, _ bytes: Data) -> Data {
    var size = UInt32(bytes.count+8).bigEndian
    var result = Data(type.utf8)
    withUnsafeBytes(of:&size) { result.append(contentsOf:$0) }
    result.append(bytes)
    return result
}
let entries = [("icp4",16,1),("ic11",16,2),("icp5",32,1),("ic12",32,2),("ic07",128,1),("ic13",128,2),("ic08",256,1),("ic14",256,2),("ic09",512,1),("ic10",512,2)]
var icon = Data()
for (type,n,scale) in entries {
    let path=out.appendingPathComponent("icon_\(n)x\(n)"+(scale==2 ? "@2x" : "")+".png")
    icon.append(block(type,try Data(contentsOf:path)))
}
try block("icns",icon).write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
