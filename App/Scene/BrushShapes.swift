import UIKit

/// Сердечко и блёстка кистей
enum BrushShapes {
    static func heart(size s: CGFloat) -> CGPath {
        let p = CGMutablePath()
        func q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: (x - 0.5) * s, y: (y - 0.5) * s) }
        p.move(to: q(0.5, 0.92))
        p.addCurve(to: q(0.04, 0.35), control1: q(0.2, 0.75), control2: q(0.04, 0.58))
        p.addCurve(to: q(0.5, 0.22), control1: q(0.04, 0.08), control2: q(0.4, 0.02))
        p.addCurve(to: q(0.96, 0.35), control1: q(0.6, 0.02), control2: q(0.96, 0.08))
        p.addCurve(to: q(0.5, 0.92), control1: q(0.96, 0.58), control2: q(0.8, 0.75))
        p.closeSubpath()
        return p
    }

    static func sparkle(at c: CGPoint, r: CGFloat) -> CGPath {
        let p = CGMutablePath(), k = r * 0.28
        p.move(to: CGPoint(x: c.x, y: c.y - r))
        p.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + k, y: c.y - k))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x + k, y: c.y + k))
        p.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - k, y: c.y + k))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x - k, y: c.y - k))
        p.closeSubpath()
        return p
    }
}
