import CoreGraphics
import Foundation

/// A piece of a crumbling number: it cracks, comes loose, then falls off the screen.
struct Shard {
    private let path: CGPath
    private let center: CGPoint
    private let release: Double  // when it comes loose
    private let drift: CGFloat   // sideways speed, in screen heights per second
    private let spin: CGFloat    // radians per second
    private let slip: CGVector   // how far it moves while cracking

    /// The last piece comes loose at `lastRelease`; the next number starts to appear at `arrival`.
    static let lastRelease = 2.2, arrival = 2.0, duration = 3.6
    private static let cracking = 0.7
    private static let gravity: CGFloat = 1.7  // screen heights per second squared

    /// Breaks a shape along a Voronoi pattern. It starts at the bottom right, like DominiumFraktur itself.
    static func shatter(_ shape: CGPath, side: CGFloat) -> [Shard] {
        let box = shape.boundingBoxOfPath
        guard !box.isEmpty else { return [] }
        let step = side / 13
        var seeds: [CGPoint] = []
        for x in stride(from: box.minX - step / 2, to: box.maxX + step, by: step) {
            for y in stride(from: box.minY - step / 2, to: box.maxY + step, by: step) {
                seeds.append(CGPoint(x: x + .random(in: -0.48...0.48) * step, y: y + .random(in: -0.48...0.48) * step))
                // A few smaller pieces
                if Int.random(in: 0..<4) == 0 { seeds.append(CGPoint(x: x + .random(in: 0...1) * step, y: y + .random(in: 0...1) * step)) }
            }
        }
        return seeds.flatMap { seed -> [Shard] in
            let cell = CGMutablePath()
            cell.addLines(between: polygon(around: seed, among: seeds, reach: step * 3))
            cell.closeSubpath()
            return shape.intersection(cell, using: .winding).componentsSeparated(using: .winding).compactMap { path in
                let bounds = path.boundingBoxOfPath
                guard bounds.width > 0.2 || bounds.height > 0.2 else { return nil }
                let center = CGPoint(x: bounds.midX, y: bounds.midY)
                // 0 at the bottom right, 1 at the top left
                let order = Double((box.maxX - center.x) / box.width * 0.4 + (center.y - box.minY) / box.height * 0.6)
                return Shard(path: path, center: center,
                             release: min(lastRelease, max(0.25, 0.3 + order * 1.7 + .random(in: -0.2...0.2))),
                             drift: .random(in: -0.035...0.05), spin: .random(in: -2.6...2.6),
                             slip: CGVector(dx: .random(in: -0.004...0.007) * side, dy: .random(in: -0.012...0) * side))
            }
        }
    }

    /// The Voronoi cell of a seed: a square, cut halfway to each neighbour.
    private static func polygon(around seed: CGPoint, among seeds: [CGPoint], reach: CGFloat) -> [CGPoint] {
        var points = [(-1, -1), (1, -1), (1, 1), (-1, 1)].map { CGPoint(x: seed.x + $0.0 * reach, y: seed.y + $0.1 * reach) }
        for other in seeds where other != seed && abs(other.x - seed.x) < reach && abs(other.y - seed.y) < reach {
            let dx = other.x - seed.x, dy = other.y - seed.y
            let limit = (dx * (other.x + seed.x) + dy * (other.y + seed.y)) / 2
            var kept: [CGPoint] = []
            for (i, a) in points.enumerated() {
                let b = points[(i + 1) % points.count]
                let da = dx * a.x + dy * a.y - limit, db = dx * b.x + dy * b.y - limit
                if da <= 0 { kept.append(a) }
                if (da < 0) != (db < 0), da != db {
                    let t = da / (da - db)
                    kept.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
                }
            }
            points = kept
        }
        return points
    }

    func draw(at time: Double, height: CGFloat, color: CGColor, in ctx: CGContext) {
        let crack = CGFloat(min(1, max(0, (time - release) / Self.cracking + 1)))
        let fall = CGFloat(max(0, time - release))
        let x = slip.dx * crack + drift * height * fall
        let y = slip.dy * crack - Self.gravity * height * fall * fall / 2
        guard path.boundingBoxOfPath.maxY + y > -height * 0.05 else { return }

        ctx.saveGState()
        ctx.translateBy(x: center.x + x, y: center.y + y)
        ctx.rotate(by: spin * fall)
        ctx.scaleBy(x: 1 - 0.06 * crack, y: 1 - 0.06 * crack)
        ctx.translateBy(x: -center.x, y: -center.y)
        ctx.setFillColor(color)
        ctx.addPath(path)
        if crack == 0 {
            // Hides the seams between pieces that have not cracked yet
            ctx.setStrokeColor(color)
            ctx.setLineWidth(0.7)
            ctx.drawPath(using: .fillStroke)
        } else {
            ctx.fillPath()
        }
        ctx.restoreGState()
    }
}
