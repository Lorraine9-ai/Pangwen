import Foundation
import ImageIO
import UniformTypeIdentifiers

enum VisualMode: String, Codable {
    case auto, diagram, illustration
    // Only the user's new question or an explicit button can enable generation.
    static func resolve(_ selection: String, question: String) -> VisualMode {
        if let choice = VisualMode(rawValue:selection), choice != .auto { return choice }
        let q = question.lowercased().replacingOccurrences(of:" ",with:"")
        if ["不要画","不用画","无需画","不要生图","不要图","纯文字","别画","不要插图","不需要图片","仅文字","textonly","don'tdraw","noimage"].contains(where:q.contains) { return .auto }
        if ["画一张插图","生成一张插图","生成图片","生成一张图片","绘制插图","生成插图","生一张图","generateanimage","createanimage"].contains(where:q.contains) { return .illustration }
        return ["画","图解","配图","用图","图示","图形解释","示意图","流程图","函数图","折线图","可视化","演示","分步图","diagram","visualize","visualise","draw","plot","illustrate"].contains(where:q.contains) ? .diagram : .auto
    }
}

// The WebView never gets filesystem access. The only binary payloads accepted are
// bounded PNGs returned inline by Codex, and PNG exports from the local canvas.
struct Pictures {
    let base: URL
    var directory: URL { base.appendingPathComponent("Images",isDirectory:true) }
    static func decode(_ payload: String) -> Data? {
        let prefix = "data:image/png;base64,"
        let encoded = payload.hasPrefix(prefix) ? String(payload.dropFirst(prefix.count)) : payload
        guard encoded.utf8.count <= 24_000_000, let data = Data(base64Encoded:encoded),
              data.count >= 32, data.starts(with:[137,80,78,71,13,10,26,10]),
              let s = CGImageSourceCreateWithData(data as CFData,nil),
              (CGImageSourceGetType(s) as String?) == UTType.png.identifier,
              CGImageSourceGetCount(s) == 1,
              let p = CGImageSourceCopyPropertiesAtIndex(s,0,nil) as? [CFString:Any],
              let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int,
              w > 0, h > 0, w <= 6000, h <= 6000, w*h <= 18_000_000,
              CGImageSourceCreateImageAtIndex(s,0,nil) != nil else { return nil }
        return data
    }
    private func url(_ id: String) -> URL? {
        guard UUID(uuidString:id)?.uuidString == id else {return nil}
        return directory.appendingPathComponent(id+".png")
    }
    func save(_ payload: String) throws -> String {
        guard let data = Self.decode(payload) else {throw Notice("插图格式无效，请重试。")}
        let id = UUID().uuidString, fm = FileManager.default
        try fm.createDirectory(at:directory,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        guard let file = url(id) else {throw Notice("无法创建图片文件。")}
        try data.write(to:file,options:.atomic)
        try fm.setAttributes([.posixPermissions:0o600],ofItemAtPath:file.path)
        return id
    }
    private func bytes(_ id: String) -> Data? {
        guard let file = url(id), let info = try? file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey]),
              info.isRegularFile == true, info.isSymbolicLink != true, let size = info.fileSize, size <= 18_000_000,
              let data = try? Data(contentsOf:file), data.starts(with:[137,80,78,71,13,10,26,10]) else {return nil}
        return data
    }
    func dataURL(_ id: String) -> String? {
        guard let data=bytes(id) else {return nil}
        return "data:image/png;base64," + data.base64EncodedString()
    }
    // Keep the original PNG for display and export. Only compress a temporary
    // copy of a large illustration when the user explicitly asks about it.
    func modelInput(_ id: String) -> String? {
        guard let data=bytes(id) else {return nil}
        if data.count < 300_000 {return "data:image/png;base64," + data.base64EncodedString()}
        let options: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1400]
        let output=NSMutableData()
        guard let src=CGImageSourceCreateWithData(data as CFData,nil),
              let image=CGImageSourceCreateThumbnailAtIndex(src,0,options as CFDictionary),
              let dest=CGImageDestinationCreateWithData(output,UTType.jpeg.identifier as CFString,1,nil) else {return nil}
        CGImageDestinationAddImage(dest,image,[kCGImageDestinationLossyCompressionQuality:0.88] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else {return nil}
        return "data:image/jpeg;base64," + (output as Data).base64EncodedString()
    }
    func remove(_ id: String) {
        if let file = url(id) {try? FileManager.default.removeItem(at:file)}
    }
}
