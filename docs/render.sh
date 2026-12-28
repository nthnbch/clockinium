#!/bin/sh
# Redraws the README images and the thumbnail shown in System Settings with the real drawing code of the screen saver.
set -eu
cd "$(dirname "$0")/.."
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
# In the same file as the view, so the extension can reach its private state
{ cat Sources/ClockiniumView.swift; cat <<'SWIFT'

extension ClockiniumView {
    /// 10:40:45 turning to 46, or 10:40 at rest, as a PNG of the size of the view times `scale`.
    func savePreview(_ face: Settings.Face, seconds: Bool = true, scale: CGFloat = 1, to path: String) throws {
        settings = Settings(face: face, showSeconds: seconds)
        previous = ["10", "40", "45"]; current = ["10", "40", "46"]; progress = 0.55
        if !seconds { previous = ["10", "40"]; current = previous; progress = 1 }
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(bounds.width * scale), pixelsHigh: Int(bounds.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)
        draw(bounds)
        try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}
SWIFT
} > "$TMP/ClockiniumView.swift"
cat > "$TMP/main.swift" <<'SWIFT'
import AppKit
let view = ClockiniumView(frame: NSRect(x: 0, y: 0, width: 1200, height: 675), isPreview: true)!
try view.savePreview(.fraktur, to: "docs/fraktur.png")
try view.savePreview(.helvetica, to: "docs/helvetica.png")
let small = ClockiniumView(frame: NSRect(x: 0, y: 0, width: 90, height: 58), isPreview: true)!
try small.savePreview(.fraktur, seconds: false, to: "Resources/thumbnail.png")
try small.savePreview(.fraktur, seconds: false, scale: 2, to: "Resources/thumbnail@2x.png")
SWIFT
cp Resources/DominiumFraktur-Bold.ttf "$TMP/"
swiftc "$TMP/main.swift" "$TMP/ClockiniumView.swift" Sources/Settings.swift Sources/OptionsSheet.swift -o "$TMP/render"
"$TMP/render"
echo "Redrew docs/*.png and Resources/thumbnail*.png"
