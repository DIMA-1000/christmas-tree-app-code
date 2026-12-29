import Foundation

/// Ластик рисовалки Тихой камеры: стирает кусок под кружком, остальное остаётся на своих местах
enum Eraser {
    static let radius = 18.0 / 393

    static func erase(_ list: [Scribble], at p: LinePoint, radius r: Double = radius) -> [Scribble] {
        var out: [Scribble] = []
        for s in list {
            let raw = LinePath.unpack(s.path)
            guard near(raw, p, r) else { out.append(s); continue }
            // режется та же плавная линия, что на экране: метки остаются на местах. У мелких меток срез точнее.
            // Радиус — нарисованный кружок: стирается метка, чья середина под ним, при любом размере
            let pts = dense(LinePath.smooth(raw, step: 0.006), step: r / 4 * min(1, s.factor))
            guard pts.contains(where: { $0.distance(p) < r }) else { out.append(s); continue }
            var cur: [LinePoint] = [], offset = s.offset, lead = s.lead, len = s.offset
            var prev: LinePoint?
            func close() {
                if cur.count > 1 || (cur.count == 1 && pts.count == 1) {
                    var n = s
                    n.id = UUID(); n.path = LinePath.pack(LinePath.simplify(cur, eps: 0.0008)); n.offset = offset; n.lead = lead
                    out.append(n)
                }
                cur = []
            }
            for q in pts {
                let gap = prev.map { $0.distance(q) } ?? 0
                len += gap
                if q.distance(p) < r { close() } else {
                    if cur.isEmpty { offset = len; lead = prev == nil ? s.lead : gap }
                    cur.append(q)
                }
                prev = q
            }
            close()
        }
        return out
    }

    /// Кружок достаёт до линии? Плавная линия отходит от прямых отрезков не дальше трети их длины
    private static func near(_ p: [LinePoint], _ c: LinePoint, _ r: Double) -> Bool {
        guard p.count > 1 else { return true }
        return LinePath.distance(c, to: p) < r + (zip(p, p.dropFirst()).map { $0.distance($1) }.max() ?? 0) / 3
    }

    private static func dense(_ p: [LinePoint], step: Double) -> [LinePoint] {
        guard var last = p.first else { return [] }
        var out = [last]
        for q in p.dropFirst() {
            let n = max(1, Int((last.distance(q) / step).rounded(.up)))
            for i in 1...n { let t = Double(i) / Double(n); out.append(LinePoint(x: last.x + (q.x - last.x) * t, y: last.y + (q.y - last.y) * t)) }
            last = q
        }
        return out
    }
}
