import AppKit
import Foundation
@main struct Tests {
 static func main() throws {
    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let a = try Archive(tmp.appendingPathComponent("clips"))
    defer { try? FileManager.default.removeItem(at:tmp) }
    let original = tmp.appendingPathComponent("sample.mov")
    try Data([1,2,3]).write(to:original)
    let video = try a.save(file:original)
    let image = try a.save(data:Data([4]),type:.png)
    let text = try a.save(text:"Hello 🌏")
    try FileManager.default.removeItem(at:original)
    var pinned = text
    pinned.pinned = true
    try a.update(pinned)
    let b = try Archive(a.root)
    let items = try b.load()
    precondition(items.first { $0.id == text.id }?.pinned == true)
    let data = try Data(contentsOf:video.url(a.root))
    precondition(items.count == 3 && video.kind == "Video" && data == Data([1,2,3]))
    precondition(image.kind == "Image" && items.contains { $0.value == text.value })
    for item in items { try b.remove(item) }
    let empty = try b.load()
    precondition(empty.isEmpty)
    print("Archive tests passed")
 }
}
