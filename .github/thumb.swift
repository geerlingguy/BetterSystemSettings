import AppKit
import ImageIO
let dir = URL(fileURLWithPath: "/System/Library/Desktop Pictures")
var all = (try! FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles))
    .filter { ["heic", "jpg", "jpeg", "png"].contains($0.pathExtension.lowercased()) }.sorted { $0.path < $1.path }
if let s = NSScreen.main, let u = NSWorkspace.shared.desktopImageURL(for: s) { print("current", u.path, "->", u.resolvingSymlinksInPath().path); all.append(u) }
print("default", URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic").resolvingSymlinksInPath().path)
func preview(of url: URL) -> URL? {
    let picture = url.resolvingSymlinksInPath()
    let folder = picture.deletingLastPathComponent()
    guard folder.path == "/System/Library/Desktop Pictures" else { return nil }
    let preview = folder.appendingPathComponent(".thumbnails").appendingPathComponent(picture.lastPathComponent)
    return FileManager.default.fileExists(atPath: preview.path) ? preview : nil
}
func load(_ u: URL) -> CGImage? {
    let options = [kCGImageSourceCreateThumbnailFromImageIfAbsent: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 320] as CFDictionary
    guard let s = CGImageSourceCreateWithURL((preview(of: u) ?? u) as CFURL, nil) else { return nil }
    return CGImageSourceCreateThumbnailAtIndex(s, 0, options)
}
let c = ContinuousClock(), start = c.now
var out = [String](repeating: "", count: all.count)
let lock = NSLock()
DispatchQueue.concurrentPerform(iterations: all.count) { i in
    let t = load(all[i]); lock.lock(); out[i] = "\(all[i].lastPathComponent) preview \(preview(of: all[i]) != nil) \(t.map { "\($0.width)x\($0.height)" } ?? "FAILED")"; lock.unlock()
}
print("all at once", c.now - start); out.forEach { print($0) }
