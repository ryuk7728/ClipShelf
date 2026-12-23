import AppKit
import Foundation
import UniformTypeIdentifiers

struct Clip: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    var kind: String
    var title: String
    var value: String
    var stored = false
    var pinned: Bool? = nil
    func url(_ root: URL) -> URL {
        stored ? root.appendingPathComponent(id.uuidString).appendingPathComponent(value) : URL(fileURLWithPath: value)
    }
}
struct Archive {
    let root: URL
    let fm = FileManager.default
    init(_ root: URL) throws {
        self.root = root
        try fm.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }
    func load() throws -> [Clip] {
        try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .map { try JSONDecoder().decode(Clip.self, from: Data(contentsOf: $0)) }
            .sorted { $0.date > $1.date }
    }
    func save(text: String) throws -> Clip {
        try commit(Clip(kind:"Text",title:String(text.prefix(140)),value:text))
    }
    func save(file: URL) throws -> Clip {
        let ext = file.pathExtension.lowercased()
        let type = UTType(filenameExtension: ext) ?? (try? file.resourceValues(forKeys: [.contentTypeKey]).contentType)
        let image = ["png","jpg","jpeg","heic","gif","webp","tiff","tif","bmp","avif","svg"].contains(ext) || type?.conforms(to:.image) == true
        let video = ["mov","mp4","m4v","mkv","webm","avi","mpeg","mpg","wmv","mts"].contains(ext) || type?.conforms(to:.movie) == true
        let kind = image ? "Image" : video ? "Video" : "File"
        let name = file.lastPathComponent
        if kind == "File" { return try commit(Clip(kind:kind,title:name,value:file.path)) }
        return try commit(Clip(kind:kind,title:name,value:name,stored:true)) { try fm.copyItem(at:file,to:$0) }
    }
    func save(data: Data, type: UTType) throws -> Clip {
        let kind = type.conforms(to:.movie) ? "Video" : "Image"
        let name = "\(kind)-\(UUID().uuidString.prefix(6)).\(type.preferredFilenameExtension ?? "bin")"
        return try commit(Clip(kind:kind,title:name,value:name,stored:true)) { try data.write(to:$0) }
    }
    private func commit(_ item: Clip, write: ((URL) throws -> Void)? = nil) throws -> Clip {
        let dir = root.appendingPathComponent(item.id.uuidString)
        do {
            if let write {
                try fm.createDirectory(at:dir,withIntermediateDirectories:false)
                try write(item.url(root))
            }
            try JSONEncoder().encode(item).write(to:root.appendingPathComponent(item.id.uuidString+".json"),options:.atomic)
            return item
        } catch {
            if write != nil { try? fm.removeItem(at:dir) }
            throw error
        }
    }
    func update(_ clip:Clip) throws { _ = try commit(clip) }
    func remove(_ item: Clip) throws {
        let dir = root.appendingPathComponent(item.id.uuidString)
        if item.stored && fm.fileExists(atPath:dir.path) { try fm.removeItem(at:dir) }
        try fm.removeItem(at:root.appendingPathComponent(item.id.uuidString+".json"))
    }
}
