import ScreenSaver

/// Hours and minutes on a black background. Each digit cracks more and more as its time runs out.
/// The moment it changes, it falls to pieces, and the next one is stamped in its place.
@objc(ClockiniumView)
final class ClockiniumView: ScreenSaverView {
    private let textColor = NSColor(white: 0.73, alpha: 1)

    // Four digits: two for the hours (the first can be a space), two for the minutes
    private var previous: [String] = []
    private var current: [String] = []
    /// The time of the picture being drawn.
    private var now = Date()
    /// Seconds since the numbers changed; nil at rest.
    private var elapsed: Double?
    private var changeDate = Date.distantPast
    /// When each current digit replaced another one, and when it will be replaced.
    private var lives: [DateInterval] = []
    private var lastRefresh = Date.distantPast

    /// How a digit breaks. Prepared in advance, because it takes a while.
    private struct Breakage {
        let pieces: [Shard], cracks: Cracks, splinters: [Shard]
    }
    private struct Place: Hashable {
        let index: Int, text: String, x: CGFloat, side: CGFloat
    }
    private var breakages: [Place: Breakage] = [:]

    // Seconds: how long a stamp takes to come down, the gap between two stamps, and the time to settle after the last one
    private static let stamp = 0.16, gap = 0.2, settling = 1.45

    private var settings = Settings.load()
    private lazy var optionsSheet = OptionsSheet { [weak self] settings in
        settings.save()
        self?.reload()
    }
    private var fontCache: (side: CGFloat, face: Settings.Face, font: CTFont)?

    private static let frakturDescriptor = descriptor("DominiumFraktur-Bold")
    /// The same digits before they cracked.
    private static let solidDescriptor = descriptor("UnifrakturCook-Bold")

    private static func descriptor(_ name: String) -> CTFontDescriptor? {
        guard let url = Bundle(for: ClockiniumView.self).url(forResource: name, withExtension: "ttf") else { return nil }
        return (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first
    }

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

    /// With several screens, macOS can ask for the animation before the views exist, and one of them never starts.
    /// So each view starts by itself as soon as it is on a screen.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, !isAnimating else { return }
        startAnimation()
    }

    /// Reads the settings again and shows the current time, without animation.
    private func reload() {
        settings = Settings.load()
        now = Date()
        current = time(now)
        previous = current
        lives = current.indices.map(life(of:))
        elapsed = nil
        breakages = [:]
        needsDisplay = true
    }

    override func startAnimation() {
        reload()
        // The small preview of System Settings shows the effect at once
        if isPreview { change(from: time(Date(timeIntervalSinceNow: -60)), to: current) }
        // Never two timers for one view
        if !isAnimating { super.startAnimation() }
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
        return ((hours.count < 2 ? " " : "") + hours + String(format: "%02d", now.minute ?? 0)).map(String.init)
    }

    /// From the last change of a digit to the next one.
    private func life(of i: Int) -> DateInterval {
        // Short enough to never miss a change, in any time zone
        let step: Double = [900, 900, 300, 60][i]
        let start = Date(timeIntervalSinceReferenceDate: (now.timeIntervalSinceReferenceDate / step).rounded(.down) * step)
        let digit = time(now)[i]
        var birth = start, death = start + step
        for _ in 0..<100 where time(birth - step)[i] == digit { birth -= step }
        for _ in 0..<100 where time(death)[i] == digit { death += step }
        return DateInterval(start: birth, end: death)
    }

    private func change(from old: [String], to new: [String]) {
        previous = old
        current = new
        lives = current.indices.map(life(of:))
        changeDate = now
        elapsed = 0
        // The other digits will break differently next time
        let kept = Set(current.indices.flatMap { [place($0, of: old), place($0, of: new)] })
        breakages = breakages.filter { kept.contains($0.key) }
        needsDisplay = true
    }

    /// The window of an external screen can belong to no screen, as far as macOS knows.
    /// There, each picture of the change is drawn and sent at once.
    private func refreshChange() {
        needsDisplay = true
        guard elapsed != nil, let window, window.screen == nil else { return }
        displayIfNeeded()
        CATransaction.flush()
    }

    override func animateOneFrame() {
        now = Date()
        if elapsed != nil {
            let time = max(0, now.timeIntervalSince(changeDate))
            elapsed = time < duration ? time : nil
            refreshChange()
            return
        }
        let text = time(now)
        if text != current { return change(from: current, to: text) }

        // Break the next digits in advance, one at a time
        let next = time(now + 60)
        if let i = next.indices.first(where: { breakages[place($0, of: next)] == nil }) { _ = breakage(of: next, at: i) }

        // Only draw when there is something to see: a crack that spreads, or once a second for those that widen
        if now.timeIntervalSince(lastRefresh) >= 1 {
            lastRefresh = now
            needsDisplay = true
        } else {
            for i in current.indices where breakage(of: current, at: i).cracks.isSpreading(age: age(of: i), life: lives[i].duration) {
                setNeedsDisplay(cell(i, of: current))
            }
        }
    }

    private func age(of i: Int) -> Double { now.timeIntervalSince(lives[i].start) }

    // MARK: - Drawing

    /// The size of the square that holds two digits.
    private var side: CGFloat { min(bounds.width * 0.84 / 2.2, bounds.height * 0.9) }

    /// The square around one digit. Each one keeps its place, whatever its neighbours are.
    private func cell(_ i: Int, of text: [String]) -> NSRect {
        // From the middle of the screen, in sides
        var x: CGFloat = [-0.86, -0.36, 0.36, 0.86][i]
        // 9:59 is centred without its missing digit; all the digits change when it comes or goes
        if text[0] == " " { x -= 0.25 }
        return NSRect(x: bounds.midX + (x - 0.5) * side, y: bounds.midY - side / 2, width: side, height: side)
    }

    override func draw(_ rect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        guard let elapsed else {
            for i in current.indices { drawCurrent(i, in: ctx) }
            return
        }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return fade(at: elapsed, in: ctx) }

        // Every blow shakes the whole screen
        let blows = current.indices.filter { current[$0] != " " }.compactMap(blow(at:)).map { elapsed - $0 }.filter { $0 >= 0 }
        let shake = blows.map { CGFloat(exp(-$0 * 11) * cos($0 * 75)) * side * 0.022 }.reduce(0, +)
        ctx.translateBy(x: shake * 0.35, y: -shake)

        for i in current.indices {
            guard let blow = blow(at: i) else {
                drawCurrent(i, in: ctx)
                continue
            }
            if elapsed < Shard.gone {
                for piece in breakage(of: previous, at: i).pieces {
                    piece.draw(at: elapsed, height: bounds.height, color: textColor.cgColor, in: ctx)
                }
            } else if elapsed >= blow {
                // White-hot for an instant
                drawCurrent(i, shown: elapsed - blow, white: CGFloat(exp(-(elapsed - blow) * 7)), in: ctx)
                for splinter in breakage(of: current, at: i).splinters {
                    splinter.draw(at: elapsed - blow, height: bounds.height, color: textColor.cgColor, in: ctx)
                }
            } else if elapsed > blow - Self.stamp {
                // Still in one piece, coming down faster and faster
                let way = CGFloat(1 - (blow - elapsed) / Self.stamp)
                let scale = 1 + 0.7 * (1 - way * way)
                ctx.saveGState()
                ctx.translateBy(x: cell(i, of: current).midX, y: cell(i, of: current).midY)
                ctx.scaleBy(x: scale, y: scale)
                ctx.translateBy(x: -cell(i, of: current).midX, y: -cell(i, of: current).midY)
                fill(outline(current[i], in: cell(i, of: current), solid: true), in: ctx, alpha: min(1, 0.15 + way))
                ctx.restoreGState()
            }
        }
    }

    /// When the new digit hits the screen; nil if this one does not change. Several digits strike one after the other.
    private func blow(at i: Int) -> Double? {
        guard previous[i] != current[i] else { return nil }
        let before = current.indices.prefix(i).filter { previous[$0] != current[$0] && current[$0] != " " }.count
        return Shard.gone + Self.stamp + Double(before) * Self.gap
    }

    private var duration: Double {
        (current.indices.compactMap(blow(at:)).max() ?? 0) + Self.settling
    }

    /// A current digit, as cracked as its age wants. `shown`: seconds since it hit the screen.
    private func drawCurrent(_ i: Int, shown: Double = .infinity, white: CGFloat = 0, alpha: CGFloat = 1, in ctx: CGContext) {
        fill(outline(current[i], in: cell(i, of: current)), in: ctx, alpha: alpha, white: white)
        breakage(of: current, at: i).cracks.draw(age: age(of: i), life: lives[i].duration, shown: shown, in: ctx)
    }

    /// With Reduce motion: one number fades out, then the next one fades in.
    private func fade(at elapsed: Double, in ctx: CGContext) {
        for i in current.indices {
            let changes = previous[i] != current[i]
            let alpha = changes ? Self.ease(abs(elapsed - 0.6) / 0.6) : 1
            if changes, elapsed < 0.6 {
                let color = textColor.withAlphaComponent(alpha).cgColor
                for piece in breakage(of: previous, at: i).pieces { piece.draw(at: 0, height: bounds.height, color: color, in: ctx) }
            } else {
                drawCurrent(i, alpha: alpha, in: ctx)
            }
        }
    }

    private static func ease(_ x: Double) -> CGFloat {
        let x = min(1, max(0, x))
        return CGFloat(x * x * (3 - 2 * x))
    }

    private func fill(_ path: CGPath, in ctx: CGContext, alpha: CGFloat = 1, white: CGFloat = 0) {
        ctx.setFillColor((textColor.blended(withFraction: white, of: .white) ?? textColor).withAlphaComponent(alpha).cgColor)
        ctx.addPath(path)
        ctx.fillPath()
    }

    private func place(_ i: Int, of text: [String]) -> Place {
        Place(index: i, text: text[i], x: cell(i, of: text).minX, side: side)
    }

    private func breakage(of text: [String], at i: Int) -> Breakage {
        let place = place(i, of: text)
        if let known = breakages[place] { return known }
        let shape = outline(text[i], in: cell(i, of: text))
        let (pieces, cracks) = Shard.shatter(shape, side: side)
        let solid = outline(text[i], in: cell(i, of: text), solid: true)
        let breakage = Breakage(pieces: pieces, cracks: cracks, splinters: Shard.splinters(from: solid, to: shape, side: side))
        breakages[place] = breakage
        return breakage
    }

    /// The shape of a digit, centred in its square.
    /// Centred on the ink of the digits, not on their advance width (a "1" would look off).
    /// Vertically, all ten digits are the reference, so the baseline never moves.
    /// `solid`: before it cracked, at exactly the same place.
    private func outline(_ text: String, in cell: NSRect, solid: Bool = false) -> CGPath {
        let font = digitFont(for: cell.width)
        let line = Self.line(text, font: font)
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let digits = CTLineGetBoundsWithOptions(Self.line("0123456789", font: font), .useGlyphPathBounds)
        var drawn = font
        if solid, settings.face == .fraktur, let descriptor = Self.solidDescriptor {
            drawn = CTFontCreateWithFontDescriptor(descriptor, CTFontGetSize(font), nil)
        }
        let path = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            if solid {
                var characters = Array(text.utf16)
                guard characters.count == count, CTFontGetGlyphsForCharacters(drawn, &characters, &glyphs, count) else { continue }
            }
            for (glyph, position) in zip(glyphs, positions) {
                guard let shape = CTFontCreatePathForGlyph(drawn, glyph, nil) else { continue }
                path.addPath(shape, transform: CGAffineTransform(translationX: cell.midX - ink.midX + position.x, y: cell.midY - digits.midY + position.y))
            }
        }
        return path
    }

    /// Largest size at which any two digits fit side by side in the square.
    private func digitFont(for side: CGFloat) -> CTFont {
        if let cached = fontCache, cached.side == side, cached.face == settings.face { return cached.font }
        let reference = Self.font(settings.face, size: 100)
        var width: CGFloat = 1
        var height: CGFloat = 1
        for digit in 0...9 {
            let ink = CTLineGetBoundsWithOptions(Self.line("\(digit)", font: reference), .useGlyphPathBounds)
            width = max(width, ink.width)
            height = max(height, ink.height)
        }
        let font = Self.font(settings.face, size: 100 * side * min(0.475 / width, 0.94 / height))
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
