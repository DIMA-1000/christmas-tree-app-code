import Foundation

/// Прогулка по линии: где и под каким углом она на расстоянии s от начала
struct LineWalk: Sendable {
    let points: [LinePoint]
    private let sums: [Double]
    var length: Double { sums.last ?? 0 }

    init(_ p: [LinePoint]) {
        points = p
        var s = [0.0]
        for (a, b) in zip(p, p.dropFirst()) { s.append(s[s.count - 1] + a.distance(b)) }
        sums = s
    }

    func at(_ s: Double) -> (p: LinePoint, angle: Double) {
        guard points.count > 1 else { return (points.first ?? LinePoint(x: 0, y: 0), 0) }
        var lo = 0, hi = sums.count - 1
        while hi - lo > 1 { let m = (lo + hi) / 2; if sums[m] <= s { lo = m } else { hi = m } }
        let a = points[lo], b = points[lo + 1], d = sums[lo + 1] - sums[lo]
        let t = d > 1e-12 ? min(1, max(0, (s - sums[lo]) / d)) : 0
        return (LinePoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t), atan2(b.y - a.y, b.x - a.x))
    }
}

/// Метки кисти (сердечки, наклейки, блёстки) вдоль плавной линии: где стоит и какая по счёту
enum InkMarks {
    /// step — шаг в ширинах сцены. Кусок после ластика ставит метки на те же места с теми же номерами
    static func places(_ pts: [LinePoint], offset: Double, lead: Double, step: Double) -> [(p: LinePoint, n: Int)] {
        guard var prev = pts.first, step > 0 else { return [] }
        var out: [(p: LinePoint, n: Int)] = [], len = offset
        var before = offset == 0 && lead == 0 ? -1 : Int(((len - lead) / step).rounded(.down))
        for p in pts {
            let d = prev.distance(p)
            // длинный отрезок может перешагнуть несколько меток
            let next = Int(((len + d) / step).rounded(.down))
            if next > before {
                for n in (before + 1)...next {
                    let t = d > 0 ? min(1, max(0, (Double(n) * step - len) / d)) : 0
                    out.append((LinePoint(x: prev.x + (p.x - prev.x) * t, y: prev.y + (p.y - prev.y) * t), n + 1))
                }
                before = next
            }
            len += d
            prev = p
        }
        return out
    }
}

extension Brush {
    /// размер с ползунка — только у наклеек и сердечек; радуга и неон всегда своей толщины
    var isSized: Bool { isStamp || self == .heart }
}

extension Scribble {
    /// множитель рисунка меток и шага между ними; старая линия — 1
    var factor: Double {
        guard brush.isSized, let k = size, k.isFinite else { return 1 }
        return min(2, max(0.2, k))
    }

    /// шаг меток этой линии (ширины сцены)
    var markStep: Double { brush.step * factor / 393 }
}
