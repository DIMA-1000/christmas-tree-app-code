import UIKit

extension BrushArt {
    /// width — ширина сцены в точках; размеры кистей заданы для экрана 393.
    /// pixels — ширина сцены в точках устройства: под неё разбираются наклейки; nil — снимок, полный размер без запаса в памяти
    static func draw(_ s: Scribble, width: CGFloat, pixels: CGFloat? = nil, in x: CGContext) {
        let raw = LinePath.unpack(s.path)
        guard !raw.isEmpty, width > 0 else { return }
        let k = width / 393
        x.saveGState(); defer { x.restoreGState() }
        x.scaleBy(x: k, y: k)
        x.setLineCap(.round); x.setLineJoin(.round)
        let pen = Pen(x: x, s: s, line: LinePath.smooth(raw, step: 0.006), color: colors[min(colors.count - 1, max(0, s.color))])
        switch s.brush {
        case .rainbow: pen.rainbow()
        case .neon: pen.neon()
        case .heart: pen.hearts()
        default:
            let side = pixels.map { ArtStore.step(40 * CGFloat(s.factor) * $0 / 393) } ?? 256
            if let img = ArtStore.shared.decode(icon(s.brush), side: side, keep: pixels != nil)?.cgImage { pen.stamps(img) }
        }
    }
}

/// Одна линия одной кистью
private struct Pen {
    let x: CGContext
    let s: Scribble
    /// плавная линия: в ширинах сцены и в точках рисунка (393)
    let line: [LinePoint]
    let pts: [CGPoint]
    let color: UIColor
    /// тени заданы в точках устройства, а не рисунка
    private let dpi: CGFloat
    /// размер меток этой линии (у радуги и неона — 1)
    private let f: CGFloat

    init(x: CGContext, s: Scribble, line: [LinePoint], color: UIColor) {
        self.x = x; self.s = s; self.line = line; self.color = color
        pts = line.map { CGPoint(x: $0.x * 393, y: $0.y * 393) }
        f = CGFloat(s.factor)
        let m = x.ctm
        dpi = max(1, (m.a * m.a + m.b * m.b).squareRoot())
    }

    private func shadow(_ blur: CGFloat, _ c: UIColor, dy: CGFloat = 0) { x.setShadow(offset: CGSize(width: 0, height: dy * f * dpi), blur: blur * f * dpi, color: c.cgColor) }

    func rainbow() {
        var len = CGFloat(s.offset) * 393
        shadow(8, UIColor.white.withAlphaComponent(0.7))
        x.setLineWidth(11)
        guard pts.count > 1 else {
            x.setFillColor(UIColor.systemPink.cgColor)
            x.fillEllipse(in: CGRect(x: pts[0].x - 5.5, y: pts[0].y - 5.5, width: 11, height: 11))
            return
        }
        for (a, b) in zip(pts, pts.dropFirst()) {
            len += hypot(b.x - a.x, b.y - a.y)
            x.setStrokeColor(UIColor(hue: (len / 260).truncatingRemainder(dividingBy: 1), saturation: 0.75, brightness: 1, alpha: 0.95).cgColor)
            x.move(to: a); x.addLine(to: b); x.strokePath()
        }
        shadow(3, .white)
        x.setFillColor(UIColor.white.withAlphaComponent(0.95).cgColor)
        each(step: 15) { p, i in
            let side: CGFloat = i % 2 == 0 ? 1 : -1
            x.addPath(BrushShapes.sparkle(at: CGPoint(x: p.x + side * CGFloat(i % 3) * 1.6, y: p.y - side * CGFloat((i + 1) % 3) * 1.6), r: i % 4 == 0 ? 3.6 : 2.2))
            x.fillPath()
        }
    }

    func neon() {
        let path = CGMutablePath()
        path.move(to: pts[0])
        if pts.count == 1 { path.addLine(to: CGPoint(x: pts[0].x + 0.1, y: pts[0].y)) } else { pts.dropFirst().forEach { path.addLine(to: $0) } }
        shadow(14, color)
        x.setStrokeColor(color.withAlphaComponent(0.85).cgColor); x.setLineWidth(8)
        x.addPath(path); x.strokePath()
        shadow(4, color)
        x.setStrokeColor(BrushArt.lighter(color, 0.72).cgColor); x.setLineWidth(3.6)
        x.addPath(path); x.strokePath()
    }

    func hearts() {
        each { p, i in
            let size: CGFloat = (i % 3 == 1 ? 26 : 19) * f
            x.saveGState()
            x.translateBy(x: p.x, y: p.y); x.rotate(by: [-0.2, 0.12, -0.06, 0.18][i % 4])
            let h = BrushShapes.heart(size: size)
            shadow(9, color)
            x.setStrokeColor(color.cgColor); x.setLineWidth(3.4 * f)
            x.addPath(h); x.strokePath()
            shadow(2, color)
            x.setStrokeColor(BrushArt.lighter(color, 0.75).cgColor); x.setLineWidth(1.3 * f)
            x.addPath(h); x.strokePath()
            if i % 3 == 0 {
                shadow(4, .white)
                x.setFillColor(UIColor(red: 1, green: 0.97, blue: 0.9, alpha: 1).cgColor)
                x.addPath(BrushShapes.sparkle(at: CGPoint(x: size * 0.55, y: size * 0.4), r: 5 * f)); x.fillPath()
            }
            x.restoreGState()
        }
    }

    func stamps(_ img: CGImage) {
        let ar = CGFloat(img.height) / CGFloat(max(1, img.width))
        each { p, i in
            let size: CGFloat = (i % 3 == 1 ? 40 : 32) * f
            let w = ar > 1 ? size / ar : size, h = ar > 1 ? size : size * ar
            x.saveGState()
            x.translateBy(x: p.x, y: p.y); x.rotate(by: [-0.18, 0.12, -0.05, 0.2][i % 4])
            x.scaleBy(x: 1, y: -1)
            shadow(3, UIColor.black.withAlphaComponent(0.3), dy: 1.5)
            x.draw(img, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
            x.restoreGState()
        }
    }

    /// метки вдоль линии; step — в точках рисунка, без него — шаг кисти с размером линии
    private func each(step: CGFloat? = nil, _ f: (CGPoint, Int) -> Void) {
        for m in InkMarks.places(line, offset: s.offset, lead: s.lead, step: step.map { Double($0) / 393 } ?? s.markStep) {
            f(CGPoint(x: m.p.x * 393, y: m.p.y * 393), m.n)
        }
    }
}
