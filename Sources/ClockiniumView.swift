import ScreenSaver

/// Split-flap clock: hours, minutes and optional seconds on a black background.
@objc(ClockiniumView)
final class ClockiniumView: ScreenSaverView {
    private let flipDuration = 0.6
    private let cardColor = NSColor(white: 0.07, alpha: 1)
    private let textColor = NSColor(white: 0.73, alpha: 1)

    // [hours, minutes] or [hours, minutes, seconds]
    private var previous: [String] = []
    private var current: [String] = []
    private var progress: CGFloat = 1  // 0 = the flap starts to fall, 1 = at rest
    private var flipStart = Date.distantPast

    private var settings = Settings.load()
    private lazy var optionsSheet = OptionsSheet { [weak self] settings in
        settings.save()
        self?.reload()
    }
    private var fontCache: (side: CGFloat, face: Settings.Face, font: CTFont)?

    private static let frakturDescriptor: CTFontDescriptor? = {
        guard let url = Bundle(for: ClockiniumView.self).url(forResource: "DominiumFraktur-Bold", withExtension: "ttf")
        else { return nil }
        return (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first
    }()

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        animationTimeInterval = 1 / 60
        reload()
        // Since Sonoma, macOS does not always call stopAnimation() when the saver ends.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(willStop),
            name: Notification.Name("com.apple.screensaver.willstop"), object: nil)
    }

    deinit {
        DistributedNotificationCenter.default().removeObserver(self)
    }

    @objc private func willStop() {
        if !isPreview { stopAnimation() }
    }

    /// Reads the settings again and shows the current time, without a flip.
    private func reload() {
        settings = Settings.load()
        current = time()
        previous = current
        progress = 1
        needsDisplay = true
    }

    override func startAnimation() {
        reload()
        super.startAnimation()
    }

    // MARK: - Options

    override var hasConfigureSheet: Bool { true }

    override var configureSheet: NSWindow? {
        optionsSheet.show(settings)
        return optionsSheet.window
    }

    // MARK: - Clock

    /// Follows the 12 h / 24 h setting of the system.
    private func time() -> [String] {
        let now = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
        let hour = now.hour ?? 0
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? ""
        let hours = format.contains("a")
            ? String((hour + 11) % 12 + 1)
            : String(format: "%02d", hour)
        let parts = [hours, String(format: "%02d", now.minute ?? 0), String(format: "%02d", now.second ?? 0)]
        return settings.showSeconds ? parts : Array(parts.prefix(2))
    }

    override func animateOneFrame() {
        if progress < 1 {
            progress = min(1, max(0, Date().timeIntervalSince(flipStart) / flipDuration))
            needsDisplay = true
            return
        }
        let now = time()
        if now != current {
            previous = current
            current = now
            flipStart = Date()
            progress = 0
            needsDisplay = true
        }
    }

    override func draw(_ rect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()

        let count = CGFloat(current.count)
        let side = min(bounds.width * 0.8 / (count + (count - 1) * 0.07), bounds.height * 0.8)
        let gap = side * 0.07
        let left = bounds.midX - (count * side + (count - 1) * gap) / 2
        let y = bounds.midY - side / 2
        for i in current.indices {
            let x = left + CGFloat(i) * (side + gap)
            drawCard(from: previous[i], to: current[i], in: NSRect(x: x, y: y, width: side, height: side))
        }
    }

    private func drawCard(from old: String, to new: String, in card: NSRect) {
        if old == new || progress >= 1 {
            drawHalf(new, in: card, top: true)
            drawHalf(new, in: card, top: false)
        } else {
            // Behind: new top, old bottom. In front: the falling flap.
            drawHalf(new, in: card, top: true)
            drawHalf(old, in: card, top: false)
            let angle = progress * progress * .pi  // speeds up like a fall
            let falling = angle < .pi / 2
            drawHalf(falling ? old : new, in: card, top: falling,
                     scale: abs(cos(angle)), shade: sin(angle) * 0.6)
        }
        // Slit between the two halves
        NSColor.black.setFill()
        let slit = max(1, card.height * 0.008)
        NSRect(x: card.minX, y: card.midY - slit / 2, width: card.width, height: slit).fill()
    }

    /// Draws one half of a card, squashed towards the hinge by `scale`.
    private func drawHalf(_ text: String, in card: NSRect, top: Bool, scale: CGFloat = 1, shade: CGFloat = 0) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: 0, y: card.midY)
        ctx.scaleBy(x: 1, y: max(scale, 0.001))
        ctx.translateBy(x: 0, y: -card.midY)
        ctx.clip(to: NSRect(x: card.minX, y: top ? card.midY : card.minY,
                            width: card.width, height: card.height / 2))

        let shape = NSBezierPath(roundedRect: card, xRadius: card.width * 0.07, yRadius: card.width * 0.07)
        cardColor.setFill()
        shape.fill()

        // Centred on the ink of the digits, not on their advance width (a "1" would shift everything).
        // Vertically, all ten digits are the reference, so the baseline never moves.
        let font = digitFont(for: card.width)
        let line = Self.line(text, font: font)
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let digits = CTLineGetBoundsWithOptions(Self.line("0123456789", font: font), .useGlyphPathBounds)
        ctx.setFillColor(textColor.cgColor)
        ctx.textPosition = CGPoint(x: card.midX - ink.midX, y: card.midY - digits.midY)
        CTLineDraw(line, ctx)

        if shade > 0 {
            NSColor.black.withAlphaComponent(shade).setFill()
            shape.fill()
        }
    }

    /// Largest size at which every pair of digits fits in the card.
    private func digitFont(for side: CGFloat) -> CTFont {
        if let cached = fontCache, cached.side == side, cached.face == settings.face { return cached.font }
        let reference = Self.font(settings.face, size: 100)
        var width: CGFloat = 1
        var height: CGFloat = 1
        for digit in 0...9 {
            let ink = CTLineGetBoundsWithOptions(Self.line("\(digit)\(digit)", font: reference), .useGlyphPathBounds)
            width = max(width, ink.width)
            height = max(height, ink.height)
        }
        let font = Self.font(settings.face, size: 100 * side * min(0.86 / width, 0.72 / height))
        fontCache = (side, settings.face, font)
        return font
    }

    private static func font(_ face: Settings.Face, size: CGFloat) -> CTFont {
        if face == .fraktur, let descriptor = frakturDescriptor {
            return CTFontCreateWithFontDescriptor(descriptor, size, nil)
        }
        return CTFontCreateWithName("HelveticaNeue-CondensedBold" as CFString, size, nil)
    }

    private static func line(_ text: String, font: CTFont) -> CTLine {
        CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
        ]))
    }
}
