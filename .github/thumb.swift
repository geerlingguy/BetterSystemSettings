import Foundation
import ImageIO
import QuickLookThumbnailing
let dir = URL(fileURLWithPath: "/System/Library/Desktop Pictures")
let all = (try! FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles))
    .filter { ["heic", "jpg", "jpeg", "png"].contains($0.pathExtension.lowercased()) }.sorted { $0.path < $1.path }
print("cpus", ProcessInfo.processInfo.activeProcessorCount, "pictures", all.count)
func timed(_ f: () -> String) -> String {
    let c = ContinuousClock(), s = c.now; let r = f(); return "\(c.now - s) \(r)"
}
func thumb(_ u: URL, _ o: [CFString: Any]) -> String {
    var o = o; o[kCGImageSourceThumbnailMaxPixelSize] = 320; o[kCGImageSourceCreateThumbnailWithTransform] = true
    guard let s = CGImageSourceCreateWithURL(u as CFURL, nil) else { return "no source" }
    guard let t = CGImageSourceCreateThumbnailAtIndex(s, 0, o as CFDictionary) else { return "FAILED" }
    return "\(t.width)x\(t.height)"
}
for u in all {
    let s = CGImageSourceCreateWithURL(u as CFURL, nil)!
    let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any] ?? [:]
    print(u.lastPathComponent, "images", CGImageSourceGetCount(s), p[kCGImagePropertyPixelWidth] ?? "?", "x", p[kCGImagePropertyPixelHeight] ?? "?")
    print("  embedded only:", timed { thumb(u, [:]) })
    print("  if absent:    ", timed { thumb(u, [kCGImageSourceCreateThumbnailFromImageIfAbsent: true]) })
    print("  always:       ", timed { thumb(u, [kCGImageSourceCreateThumbnailFromImageAlways: true]) })
}
func parallel(_ name: String, _ o: [CFString: Any]) {
    print(name, timed { DispatchQueue.concurrentPerform(iterations: all.count) { _ = thumb(all[$0], o) }; return "all at once" })
}
parallel("if absent", [kCGImageSourceCreateThumbnailFromImageIfAbsent: true])
print("quicklook", timed {
    let g = DispatchGroup()
    for u in all { g.enter()
        let r = QLThumbnailGenerator.Request(fileAt: u, size: CGSize(width: 320, height: 200), scale: 1, representationTypes: .thumbnail)
        QLThumbnailGenerator.shared.generateBestRepresentation(for: r) { t, e in if let e { print(u.lastPathComponent, e) }; g.leave() } }
    g.wait(); return "" })
