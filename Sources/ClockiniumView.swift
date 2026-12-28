import ScreenSaver

/// Hours and minutes on a black background. When a number is over, it crumbles, falls off the screen, and the next one fades in.
@objc(ClockiniumView)
final class ClockiniumView: ScreenSaverView {
    private let textColor = NSColor(white: 0.73, alpha: 1)

    // [hours, minutes]
    private var previous: [String] = []
    private var current: [String] = []
    /// Seconds since the numbers changed; nil at rest.
    private var elapsed: Double?
    private var changeDate = Date.distantPast
    private var shards: [Int: (text: String, size: NSSize, pieces: [Shard])] = [:]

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

    /// Reads the settings again and shows the current time, without animation.
    private func reload() {
        settings = Settings.load()
        current = time()
        previous = current
        elapsed = nil
        shards = [:]
        needsDisplay = true
    }

    override func startAnimation() {
        reload()
        // The small preview of System Settings shows the effect at once
        if isPreview { change(from: time(Date(timeIntervalSinceNow: -60)), to: current) }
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
    private func time(_ date: Date = Date()) -> [String] {
        let now = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = now.hour ?? 0
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? ""
        let hours = format.contains("a")
            ? String((hour + 11) % 12 + 1)
            : String(format: "%02d", hour)
        return [hours, String(format: "%02d", now.minute ?? 0)]
    }

    private func change(from old: [String], to new: [String]) {
        previous = old
        current = new
        changeDate = Date()
        elapsed = 0
        needsDisplay = true
    }

    override func animateOneFrame() {
        if elapsed != nil {
            let now = max(0, Date().timeIntervalSince(changeDate))
            elapsed = now < Shard.duration ? now : nil
            needsDisplay = true
            return
        }
        let now = time()
        if now != current {
            change(from: current, to: now)
        } else {
            // Break the numbers in advance, while nothing moves
            for i in current.indices { _ = pieces(of: current[i], at: i) }
        }
    }

    // MARK: - Drawing

    /// The square that holds one number.
    private func cell(_ i: Int) -> NSRect {
        let side = min(bounds.width * 0.82 / 2.08, bounds.height * 0.9)
        let x = bounds.midX + (i == 0 ? -1.04 : 0.04) * side
        return NSRect(x: x, y: bounds.midY - side / 2, width: side, height: side)
    }

    override func draw(_ rect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        for i in current.indices {
            guard let elapsed, previous[i] != current[i] else {
                fill(outline(current[i], in: cell(i)), in: ctx)
                continue
            }
            let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            let arrival = Self.ease((elapsed - (calm ? 0.6 : Shard.arrival)) / (calm ? 0.8 : Shard.duration - Shard.arrival))
            if arrival > 0 {
                // The next number settles into place as it appears
                ctx.saveGState()
                ctx.translateBy(x: 0, y: calm ? 0 : (1 - arrival) * cell(i).height * 0.04)
                fill(outline(current[i], in: cell(i)), in: ctx, alpha: arrival)
                ctx.restoreGState()
            }
            if calm {
                fill(outline(previous[i], in: cell(i)), in: ctx, alpha: 1 - Self.ease(elapsed / 0.6))
            } else {
                for piece in pieces(of: previous[i], at: i) {
                    piece.draw(at: elapsed, height: bounds.height, color: textColor.cgColor, in: ctx)
                }
            }
        }
    }

    private static func ease(_ x: Double) -> CGFloat {
        let x = min(1, max(0, x))
        return CGFloat(x * x * (3 - 2 * x))
    }

    private func fill(_ path: CGPath, in ctx: CGContext, alpha: CGFloat = 1) {
        ctx.setFillColor(textColor.withAlphaComponent(alpha).cgColor)
        ctx.addPath(path)
        ctx.fillPath()
    }

    private func pieces(of text: String, at i: Int) -> [Shard] {
        if let known = shards[i], known.text == text, known.size == bounds.size { return known.pieces }
        let pieces = Shard.shatter(outline(text, in: cell(i)), side: cell(i).width)
        shards[i] = (text, bounds.size, pieces)
        return pieces
    }

    /// The shape of a number, centred in its square.
    /// Centred on the ink of the digits, not on their advance width (a "1" would shift everything).
    /// Vertically, all ten digits are the reference, so the baseline never moves.
    private func outline(_ text: String, in cell: NSRect) -> CGPath {
        let font = digitFont(for: cell.width)
        let line = Self.line(text, font: font)
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let digits = CTLineGetBoundsWithOptions(Self.line("0123456789", font: font), .useGlyphPathBounds)
        let path = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            for (glyph, position) in zip(glyphs, positions) {
                guard let shape = CTFontCreatePathForGlyph(font, glyph, nil) else { continue }
                path.addPath(shape, transform: CGAffineTransform(translationX: cell.midX - ink.midX + position.x, y: cell.midY - digits.midY + position.y))
            }
        }
        return path
    }

    /// Largest size at which every pair of digits fits in the square.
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
        let font = Self.font(settings.face, size: 100 * side * min(0.94 / width, 0.94 / height))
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
