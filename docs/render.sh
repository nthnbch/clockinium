#!/bin/sh
# Redraws docs/clockinium.gif and the thumbnail shown in System Settings with the real drawing code of the screen saver.
set -eu
cd "$(dirname "$0")/.."
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
# In the same file as the view, so the extension can reach its private state
{ cat Sources/ClockiniumView.swift; cat <<'SWIFT'

extension ClockiniumView {
    /// 10:59 turning to 11:00, `elapsed` seconds after the change (nil: 10:59 at rest).
    func picture(at elapsed: Double?, scale: CGFloat = 1) -> NSBitmapImageRep {
        settings = Settings(face: .fraktur)
        previous = "1059".map(String.init); current = elapsed == nil ? previous : "1100".map(String.init)
        self.elapsed = elapsed
        if elapsed == 0 { prepareSplinters() }
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(bounds.width * scale), pixelsHigh: Int(bounds.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)
        draw(bounds)
        return image
    }
}
SWIFT
} > "$TMP/ClockiniumView.swift"
cat > "$TMP/main.swift" <<'SWIFT'
import AppKit
import UniformTypeIdentifiers

let small = ClockiniumView(frame: NSRect(x: 0, y: 0, width: 90, height: 58), isPreview: true)!
for (scale, name) in [(CGFloat(1), "thumbnail"), (2, "thumbnail@2x")] {
    try small.picture(at: nil, scale: scale).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "Resources/\(name).png"))
}

// 25 images per second, with a pause on each time
let view = ClockiniumView(frame: NSRect(x: 0, y: 0, width: 800, height: 450), isPreview: true)!
let frames = [(nil, 1.0)] + stride(from: 0, to: 5.6, by: 0.04).map { ($0, 0.04) } + [(5.6, 1.5)] as [(Double?, Double)]
let gif = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "docs/clockinium.gif") as CFURL, UTType.gif.identifier as CFString, frames.count, nil)!
CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for (time, delay) in frames {
    CGImageDestinationAddImage(gif, view.picture(at: time).cgImage!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
}
guard CGImageDestinationFinalize(gif) else { fatalError("docs/clockinium.gif not written") }
SWIFT
cp Resources/*.ttf "$TMP/"
swiftc "$TMP/main.swift" "$TMP/ClockiniumView.swift" Sources/Shard.swift Sources/Settings.swift Sources/OptionsSheet.swift -o "$TMP/render"
"$TMP/render"
echo "Redrew docs/clockinium.gif and Resources/thumbnail*.png"
