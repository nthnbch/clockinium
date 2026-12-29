import CoreGraphics
import Foundation

/// A piece of a crumbling digit: it comes loose, then falls off the screen.
struct Shard {
    private let path: CGPath
    private let center: CGPoint
    private let release: Double  // when it comes loose
    private let drift: CGFloat   // sideways speed, in screen heights per second
    private let lift: CGFloat    // upward speed at the start, same unit
    private let spin: CGFloat    // radians per second

    /// By then, every piece has left the screen.
    static let gone = 1.8
    private static let gravity: CGFloat = 1.7  // screen heights per second squared

    /// Breaks a digit along its cracks. It starts at the bottom right, like DominiumFraktur itself.
    static func shatter(_ shape: CGPath, side: CGFloat) -> (pieces: [Shard], cracks: Cracks) {
        let box = shape.boundingBoxOfPath
        let step = side / 13, width = side * 0.005
        let seeds = seeds(in: box, step: step)
        let pieces = split(shape, seeds: seeds, step: step, gap: width).map { path, center in
            // 0 at the bottom right, 1 at the top left
            let order = Double((box.maxX - center.x) / box.width * 0.4 + (center.y - box.minY) / box.height * 0.6)
            return Shard(path: path, center: center, release: max(0, order * 0.6 + .random(in: -0.08...0.08)),
                         drift: .random(in: -0.035...0.05), lift: 0, spin: .random(in: -2.6...2.6))
        }
        return (pieces, Cracks(in: shape, seeds: seeds, reach: step * 3, width: width))
    }

    /// The splinters that fly off when a digit is stamped: exactly what its cracks are missing.
    static func splinters(from solid: CGPath, to cracked: CGPath, side: CGFloat) -> [Shard] {
        let box = solid.boundingBoxOfPath
        let step = side / 22
        let missing = solid.subtracting(cracked, using: .winding)
        return split(missing, seeds: seeds(in: missing.boundingBoxOfPath, step: step), step: step, gap: 0).map { path, center in
            let outward = (center.x - box.midX) / box.width
            return Shard(path: path, center: center, release: 0,
                         drift: outward * .random(in: 0.2...1.1) + .random(in: -0.08...0.08), lift: .random(in: 0...0.55),
                         spin: .random(in: -9...9))
        }
    }

    /// The middles of the pieces, scattered over a rectangle.
    private static func seeds(in box: CGRect, step: CGFloat) -> [CGPoint] {
        guard !box.isEmpty else { return [] }
        var seeds: [CGPoint] = []
        for x in stride(from: box.minX - step / 2, to: box.maxX + step, by: step) {
            for y in stride(from: box.minY - step / 2, to: box.maxY + step, by: step) {
                seeds.append(CGPoint(x: x + .random(in: -0.48...0.48) * step, y: y + .random(in: -0.48...0.48) * step))
                // A few smaller pieces
                if Int.random(in: 0..<4) == 0 { seeds.append(CGPoint(x: x + .random(in: 0...1) * step, y: y + .random(in: 0...1) * step)) }
            }
        }
        return seeds
    }

    /// Cuts a shape along a Voronoi pattern, with a gap between the pieces.
    private static func split(_ shape: CGPath, seeds: [CGPoint], step: CGFloat, gap: CGFloat) -> [(CGPath, center: CGPoint)] {
        seeds.indices.flatMap { seed -> [(CGPath, center: CGPoint)] in
            let corners = polygon(around: seed, among: seeds, reach: step * 3, gap: gap)
            guard corners.count > 2 else { return [] }
            let cell = CGMutablePath()
            cell.addLines(between: corners.map(\.point))
            cell.closeSubpath()
            return shape.intersection(cell, using: .winding).componentsSeparated(using: .winding).compactMap { path in
                let bounds = path.boundingBoxOfPath
                guard bounds.width > 0.2 || bounds.height > 0.2 else { return nil }
                return (path, CGPoint(x: bounds.midX, y: bounds.midY))
            }
        }
    }

    /// The Voronoi cell of a seed: a square, cut halfway to each neighbour.
    /// Each corner comes with the neighbour behind the side that starts there; nil on the square itself.
    static func polygon(around index: Int, among seeds: [CGPoint], reach: CGFloat, gap: CGFloat = 0) -> [(point: CGPoint, neighbour: Int?)] {
        let seed = seeds[index]
        var corners: [(point: CGPoint, neighbour: Int?)] = [(-1, -1), (1, -1), (1, 1), (-1, 1)].map {
            (CGPoint(x: seed.x + $0.0 * reach, y: seed.y + $0.1 * reach), nil)
        }
        for (n, other) in seeds.enumerated() where n != index && abs(other.x - seed.x) < reach && abs(other.y - seed.y) < reach {
            let dx = other.x - seed.x, dy = other.y - seed.y
            let limit = (dx * (other.x + seed.x) + dy * (other.y + seed.y) - gap * hypot(dx, dy)) / 2
            var kept: [(point: CGPoint, neighbour: Int?)] = []
            for (i, corner) in corners.enumerated() {
                let a = corner.point, b = corners[(i + 1) % corners.count].point
                let da = dx * a.x + dy * a.y - limit, db = dx * b.x + dy * b.y - limit
                if da <= 0 { kept.append(corner) }
                if (da <= 0) != (db <= 0) {
                    let t = da / (da - db)
                    // On the way out, the new side starts here; on the way in, the old one goes on
                    kept.append((CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t), da <= 0 ? n : corner.neighbour))
                }
            }
            corners = kept
        }
        return corners
    }

    func draw(at time: Double, height: CGFloat, color: CGColor, in ctx: CGContext) {
        let fall = CGFloat(max(0, time - release))
        let y = (lift - Self.gravity * fall / 2) * height * fall
        guard path.boundingBoxOfPath.maxY + y > -height * 0.05 else { return }

        ctx.saveGState()
        ctx.translateBy(x: center.x + drift * height * fall, y: center.y + y)
        ctx.rotate(by: spin * fall)
        ctx.translateBy(x: -center.x, y: -center.y)
        ctx.setFillColor(color)
        ctx.addPath(path)
        ctx.fillPath()
        ctx.restoreGState()
    }
}
