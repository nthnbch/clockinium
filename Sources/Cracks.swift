import CoreGraphics

/// The cracks that spread through a digit during its life. At the end, they outline exactly the pieces that fall.
struct Cracks {
    private struct Segment {
        let from: CGPoint, to: CGPoint
        let start: Double  // share of the digit's life after which its crack appears
        let delay: Double  // seconds after the start of the crack
    }
    private struct Edge {
        let ends: [[Int]]  // each corner is named after the three pieces that meet there
        let points: [CGPoint]
        let isRim: Bool
    }

    private let segments: [Segment]
    private let width: CGFloat

    /// Seconds: how long a segment takes to tear, and the gap between two segments of the same crack
    private static let tearing = 0.25, gap = 0.12
    private static let longest = 7
    /// Share of the cracks that the stamp opens at once.
    private static let first = 0.1
    /// Everything is open this long before the end.
    private static let margin = Double(longest) * gap + tearing

    init(in shape: CGPath, seeds: [CGPoint], reach: CGFloat, width: CGFloat) {
        self.width = width
        var edges: [Edge] = []
        for seed in seeds.indices {
            let corners = Shard.polygon(around: seed, among: seeds, reach: reach)
            for (i, corner) in corners.enumerated() {
                // Each side is shared by two pieces: keep it once
                guard let neighbour = corner.neighbour, neighbour > seed else { continue }
                let next = corners[(i + 1) % corners.count]
                guard let before = corners[(i + corners.count - 1) % corners.count].neighbour, let after = next.neighbour else { continue }
                let a = corner.point, b = next.point
                let inside = (0...8).map { step -> Bool in
                    let t = CGFloat(step) / 8
                    return shape.contains(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
                }
                guard inside.contains(true) else { continue }
                edges.append(Edge(ends: [[seed, neighbour, before].sorted(), [seed, neighbour, after].sorted()],
                                  points: [a, b], isRim: inside.first != inside.last))
            }
        }
        var around: [[Int]: [Int]] = [:]
        for (i, edge) in edges.enumerated() { for end in edge.ends { around[end, default: []].append(i) } }

        // Crack after crack: each one starts at the rim or on another crack, and goes as straight as it can
        var closed = Set(edges.indices)
        var reached = Set<[Int]>()
        var segments: [Segment] = []
        while !closed.isEmpty {
            let branches = closed.filter { !reached.isDisjoint(with: edges[$0].ends) }
            let rims = closed.filter { edges[$0].isRim }
            let choices = Bool.random() ? [rims, branches] : [branches, rims]
            guard var edge = (choices.first { !$0.isEmpty } ?? closed).randomElement() else { break }
            var entry = edges[edge].ends.firstIndex(where: reached.contains)
                ?? (shape.contains(edges[edge].points[0]) ? 1 : 0)

            let share = Double(segments.count) / Double(edges.count)
            // Slowly at first, then faster and faster
            let start = pow(max(0, share - Self.first) / (1 - Self.first), 1 / 1.5)
            for i in 0..<Int.random(in: 3...Self.longest) {
                closed.remove(edge)
                let from = edges[edge].points[entry], to = edges[edge].points[1 - entry]
                let corner = edges[edge].ends[1 - entry]
                segments.append(Segment(from: from, to: to, start: start, delay: Double(i) * Self.gap))
                reached.formUnion(edges[edge].ends)

                func turn(_ next: Int) -> CGFloat {
                    let side = edges[next].ends[0] == corner ? 0 : 1
                    let a = edges[next].points[side], b = edges[next].points[1 - side]
                    let u = CGVector(dx: to.x - from.x, dy: to.y - from.y), v = CGVector(dx: b.x - a.x, dy: b.y - a.y)
                    return (u.dx * v.dx + u.dy * v.dy) / max(0.0001, hypot(u.dx, u.dy) * hypot(v.dx, v.dy))
                }
                guard let next = (around[corner] ?? []).filter(closed.contains).max(by: { turn($0) < turn($1) }) else { break }
                entry = edges[next].ends[0] == corner ? 0 : 1
                edge = next
            }
        }
        self.segments = segments
    }

    /// Seconds since a segment began to tear; negative before.
    private func time(of segment: Segment, age: Double, life: Double) -> Double {
        age - segment.start * max(0, life - Self.margin) - segment.delay
    }

    /// Whether a crack is spreading right now.
    func isSpreading(age: Double, life: Double) -> Bool {
        segments.contains { (0...Self.tearing + 0.05).contains(time(of: $0, age: age, life: life)) }
    }

    /// `age` and `life` of the digit in seconds; `shown`: seconds since it hit the screen.
    /// The cracks have the colour of the background.
    func draw(age: Double, life: Double, shown: Double, in ctx: CGContext) {
        ctx.setStrokeColor(CGColor(gray: 0, alpha: 1))
        ctx.setLineCap(.round)
        let progress = min(1, age / life)
        for segment in segments {
            let time = min(time(of: segment, age: age, life: life), shown - segment.delay)
            guard time > 0 else { continue }
            let torn = CGFloat(min(1, time / Self.tearing))
            // Thin at first; all of them are fully open at the end
            let open = segment.start < 1 ? max(0, (progress - segment.start) / (1 - segment.start)) : 1
            ctx.setLineWidth(width * CGFloat(0.35 + 0.65 * open))
            ctx.move(to: segment.from)
            ctx.addLine(to: CGPoint(x: segment.from.x + (segment.to.x - segment.from.x) * torn,
                                    y: segment.from.y + (segment.to.y - segment.from.y) * torn))
            ctx.strokePath()
        }
    }
}
