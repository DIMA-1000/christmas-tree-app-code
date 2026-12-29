import Foundation

/// Гирлянда и мишура: размеры на ёлке и где стоит каждая лампочка
enum StrandSpec {
    /// шаг лампочек в ширинах сцены
    static let bulbStep = 0.055
    /// размер лампочек и провода: ширин сцены на шаг листа. Чуть крупнее шага — лампочки висят плотно
    static let bulbSize = 0.068
    static let maxBulbs = 33
    /// сколько ширин сцены в одной точке листа мишуры
    static let tinselScale = 0.00056
    static let maxTinsel = 1.9

    static func limit(_ kind: DecorKind) -> Double { kind == .garland ? bulbStep * Double(maxBulbs) : maxTinsel }

    /// р8: мишура пышная и колючая (той же плотной фольгой) — ещё два прохода тех же ломтиков наискось (поворот, с какого ломтика) и выше во столько раз
    static let fluff: [(rot: Double, shift: Int)] = [(0.3, 3), (-0.3, 7)]
    static let fluffTall = 1.28
    /// полутолщина видимой полосы мишуры (доля высоты картинки фольги; пышные пряди чуть выше самой полосы) — по ней TwigPick решает,
    /// какая веточка ёлки пересекает мишуру с края (владелец 24.12: мишура сплошная, веточка местами поверх чётким контуром)
    static let tinselHalf = 0.6
    // проверяющий р8: замер видимой полосы с пышными прядями — 0,56–0,62 высоты фольги (медиана 0,59)
    /// владелец 24.12: край фольги плотный, без полупрозрачной дымки — слабее нижнего порога (доля плотности) прядь не рисуется,
    /// с верхнего — полностью плотная; между ними узкий переход, чтобы край колючих прядей был гладким
    static let tinselEdge = (low: 0.14, high: 0.62)

    /// плотность края фольги по плотности картинки (0…255)
    static func solidEdge(_ a: Int) -> Int {
        let lo = tinselEdge.low * 255, hi = tinselEdge.high * 255
        return Int((min(1, max(0, (Double(a) - lo) / (hi - lo))) * 255).rounded())
    }

    /// р8: лампочек на одной линии не больше — только защита от бесконечной линии (≈ 33 ширины сцены, рукой столько не провести);
    /// длиннее — лампочки чуть реже, линия не обрезается
    static let bulbCeiling = 600
    /// сколько лампочек поместилось на линии: тем же шагом по всей длине. р8 (владелец 24.12): в одиночном гирлянда без предела длины.
    /// «С друзьями» линия не длиннее limit (FriendsFit) — там по-прежнему не больше maxBulbs
    static func bulbs(_ length: Double) -> Int {
        guard length.isFinite, length > 0 else { return 1 }
        return min(bulbCeiling, max(1, Int((length / bulbStep).rounded())))
    }
    /// где лампочка n из count
    static func position(_ n: Int, count: Int, length: Double) -> Double { length * (Double(n) + 0.5) / Double(count) }
    /// наклон лампочки: висит ровно, чуть следуя за проводом
    static func tilt(_ angle: Double) -> Double {
        var a = angle
        if a > .pi / 2 { a -= .pi } else if a < -.pi / 2 { a += .pi }
        return a * 0.3
    }
    /// концы мишуры сужаются
    static func taper(_ s: Double, length: Double, thick: Double) -> Double {
        let d = min(s, length - s) / max(0.0001, min(thick * 0.6, length / 3))
        return min(1, 0.35 + 0.65 * max(0, d))
    }
}
