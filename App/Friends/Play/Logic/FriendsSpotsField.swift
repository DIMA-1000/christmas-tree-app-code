import Foundation

/// Чужие места: маски сервера без моего. Меняются только с новым rev
struct FriendsSpots: Equatable, Sendable {
    var toys = FriendsMask()
    var lines = FriendsMask()
}

/// Пятна: клетки маски → серое размытие ровно по занятым клеткам: под одиночной вещью круг, у стоящих рядом — сплошная полоса одной ширины,
/// край короткий и чёткий (не квадраты). Только числа, картинку из них делает FriendsSpotsView
extension FriendsSpots {
    /// точек картинки на сторону клетки: края круглые, а не ступеньками
    static let zoom = 4
    /// р8 (владелец 24.12): в «С друзьями» занятое видно всегда и чуть темнее, чем в одиночном (Taken.strength 0,55, светлое):
    /// вид того, что в руке, — strength, другой вид — faint
    /// р9 (владелец 24.12 19:28): серого почти не видно — гуще, примерно наполовину закрашено, сквозь него чуть видно ёлку
    /// р10 (расчёт по средним цветам Res/trees, ΔE Lab): при 0,82 на зелёных ёлках оставалось 18 % ёлки — почти сплошной туман,
    /// а на белой и розово-сиреневой (white, candy) серый тон совпадал с хвоей — ΔE 9–13, «почти не видно».
    /// Теперь 0,74: сквозь серое видна четверть ёлки; на светлых ёлках серое темнее (lightTrees) — ΔE от 18 до 41 на всех пяти.
    /// р10: серое = нельзя ни повесить, ни провести (правило 1), поэтому другой вид почти так же заметен (0,66, не бледный)
    static let strength = 0.74, faint = 0.66
    /// светлые ёлки: светло-серое на них сливается с хвоей — там серое «С друзьями» темнее (но не чёрное: L* около 47, холодно-серое)
    static let lightTrees: Set<String> = ["white", "candy"]
    /// цвет серого: светлый (одиночный) и чуть темнее («С друзьями»); на светлой ёлке «С друзьями» — темнее
    static func tone(dark: Bool, lightTree: Bool = false) -> (r: Float, g: Float, b: Float) {
        guard dark else { return (0.74, 0.76, 0.8) }
        return lightTree ? (0.42, 0.44, 0.49) : (0.58, 0.6, 0.64)
    }

    /// точки RGBA (с умноженной прозрачностью) размером с сетку × zoom; пустая маска — nil
    static func pixels(_ m: FriendsMask, strength: Double, dark: Bool = false, lightTree: Bool = false) -> (width: Int, height: Int, rgba: [UInt8])? {
        guard !m.isEmpty else { return nil }
        let gw = FriendsRules.gridW, gh = FriendsRules.gridH, w = gw * zoom, h = gh * zoom
        // клетки → поле: каждая клетка — zoom × zoom точек
        var field = [Float](repeating: 0, count: w * h)
        for r in 0..<gh {
            for c in 0..<gw where m[r * gw + c] {
                for dy in 0..<zoom { for dx in 0..<zoom { field[(r * zoom + dy) * w + c * zoom + dx] = 1 } }
            }
        }
        // размытие около клетки: ступеньки сетки сливаются в ровный край, соседние места — в одну полосу
        field = blur(blur(field, w, h, along: true), w, h, along: false)
        // р8 (владелец 23.12): светлое и полупрозрачное, как в сборке 50; граница — ровно по краю клеток (половина размытия),
        // поэтому ширина серого — ширина самой вещи, на всех телефонах одинаково
        let tone = Self.tone(dark: dark, lightTree: lightTree), k = Float(min(1, max(0, strength)))
        var px = [UInt8](repeating: 0, count: w * h * 4)
        for i in 0..<(w * h) {
            let a = min(1, max(0, (field[i] - 0.3) / 0.4)), s = a * a * (3 - 2 * a) * k
            px[i * 4] = UInt8(tone.r * s * 255)
            px[i * 4 + 1] = UInt8(tone.g * s * 255)
            px[i * 4 + 2] = UInt8(tone.b * s * 255)
            px[i * 4 + 3] = UInt8(s * 255)
        }
        return (w, h, px)
    }

    /// гауссово размытие в одну сторону: сигма — полклетки (край ровный, тонкая мишура в одну клетку тоже видна)
    private static let bell: [Float] = {
        let sigma = Float(zoom) / 2, n = Int((sigma * 3).rounded(.up))
        let raw = (-n...n).map { exp(-Float($0 * $0) / (2 * sigma * sigma)) }, sum = raw.reduce(0, +)
        return raw.map { $0 / sum }
    }()

    private static func blur(_ f: [Float], _ w: Int, _ h: Int, along x: Bool) -> [Float] {
        let k = bell, n = k.count / 2
        var out = [Float](repeating: 0, count: f.count)
        for y in 0..<h {
            for i in 0..<w {
                var s: Float = 0
                for (j, q) in k.enumerated() {
                    let xx = x ? i + j - n : i, yy = x ? y : y + j - n
                    guard xx >= 0, xx < w, yy >= 0, yy < h else { continue }
                    s += f[yy * w + xx] * q
                }
                out[y * w + i] = s
            }
        }
        return out
    }
}
