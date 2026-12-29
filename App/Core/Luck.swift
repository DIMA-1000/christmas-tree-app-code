import Foundation

/// «Предсказание на день» и «Совместимость пары» Тихой камеры: всё считается на телефоне — знак по дате рождения, число дня и хэш
enum Luck {
    static let glyphs = ["♈", "♉", "♊", "♋", "♌", "♍", "♎", "♏", "♐", "♑", "♒", "♓"].map { $0 + "\u{FE0E}" }
    static let phrases = 10

    private static let gregorian = Calendar(identifier: .gregorian)

    private static func number(_ d: Date) -> UInt32 {
        let c = gregorian.dateComponents([.year, .month, .day], from: d)
        let y: Int = c.year ?? 2000, m: Int = c.month ?? 1, d: Int = c.day ?? 1
        let n: Int = y * 10000 + m * 100 + d
        return UInt32(max(0, n))
    }

    /// знак зодиака 0…11 (Овен…Рыбы)
    static func sign(_ d: Date) -> Int {
        switch Int(number(d) % 10000) {
        case 321...419: return 0
        case 420...520: return 1
        case 521...621: return 2
        case 622...722: return 3
        case 723...822: return 4
        case 823...922: return 5
        case 923...1022: return 6
        case 1023...1121: return 7
        case 1122...1221: return 8
        case 120...218: return 10
        case 219...320: return 11
        default: return 9
        }
    }

    static func hash(_ n: UInt32) -> UInt32 {
        var x = (n ^ 61) ^ (n >> 16)
        x = x &+ (x << 3)
        x ^= x >> 4
        x = x &* 0x27d4eb2d
        x ^= x >> 15
        return x
    }

    struct Day: Equatable {
        let sign: Int
        /// 2…5 звёзд
        let love: Int, work: Int, money: Int
        /// 1…99
        let number: Int
        /// 0…11
        let color: Int
        /// 0…9
        let phrase: Int
    }

    static func day(_ birth: Date, on date: Date = Date()) -> Day {
        let h = hash(number(date) &* 31 &+ number(birth))
        return Day(sign: sign(birth), love: 2 + Int(h % 4), work: 2 + Int((h >> 4) % 4), money: 2 + Int((h >> 8) % 4),
                   number: 1 + Int((h >> 12) % 99), color: Int((h >> 19) % 12), phrase: Int((h >> 23) % UInt32(phrases)))
    }

    struct Match: Equatable {
        let a: Int, b: Int
        /// 55…99
        let percent: Int
        /// чувства, общение, доверие, страсть — 50…100
        let bars: [Int]
        /// 0…4
        let tier: Int
    }

    static func match(_ x: Date, _ y: Date, on date: Date = Date()) -> Match {
        let kx = number(x), ky = number(y)
        let h = hash(number(date) &* 17 &+ min(kx, ky) &* 7 &+ max(kx, ky))
        let p = 55 + Int(h % 45)
        let bars = (0..<4).map { i -> Int in
            let add = Int((h >> UInt32(6 + i * 5)) % 25)
            return max(50, min(100, p - 12 + add))
        }
        return Match(a: sign(x), b: sign(y), percent: p, bars: bars, tier: p >= 93 ? 4 : p >= 85 ? 3 : p >= 75 ? 2 : p >= 65 ? 1 : 0)
    }
}

/// Стеклянные рамки наклеек Тихой камеры: рамка + маска, фото по центру безопасной зоны (cx, cy, r — доли)
struct GlassFrame: Equatable, Sendable {
    let id: String
    let cx: Double, cy: Double, r: Double

    static let all: [GlassFrame] = [
        .init("circle_pink_1", 0.499, 0.503, 0.471), .init("heart_pink_1", 0.498, 0.527, 0.356),
        .init("cloud_mint_1", 0.498, 0.537, 0.327), .init("bow_silver_1", 0.762, 0.396, 0.215), .init("circle_amber_1", 0.499, 0.5, 0.476),
        .init("flower_mint_1", 0.5, 0.525, 0.345), .init("moon_violet_1", 0.28, 0.499, 0.258), .init("sakura_pink_1", 0.499, 0.527, 0.334),
        .init("square_mint_1", 0.489, 0.5, 0.468), .init("pill_amber_1", 0.5, 0.499, 0.213), .init("arch_silver_1", 0.499, 0.493, 0.476),
        .init("cat_clear_1", 0.501, 0.563, 0.396), .init("dog_silver_1", 0.494, 0.497, 0.365), .init("gem_crystal_1", 0.491, 0.403, 0.342),
        .init("circle_silver_1", 0.498, 0.506, 0.47), .init("circle_violet_1", 0.499, 0.503, 0.472), .init("circle_mint_1", 0.498, 0.503, 0.468),
        .init("circle_sky_1", 0.499, 0.505, 0.47), .init("circle_clear_1", 0.498, 0.501, 0.479), .init("square_silver_1", 0.485, 0.499, 0.465),
        .init("square_amber_1", 0.504, 0.499, 0.474), .init("rect_amber_1", 0.5, 0.498, 0.242), .init("rect_mint_1", 0.5, 0.498, 0.231),
        .init("rect_sky_1", 0.5, 0.498, 0.224), .init("pill_violet_1", 0.5, 0.499, 0.225), .init("pill_sky_1", 0.5, 0.499, 0.221),
        .init("oval_pink_1", 0.499, 0.518, 0.472), .init("oval_violet_1", 0.499, 0.505, 0.47), .init("oval_lavender_1", 0.499, 0.504, 0.467),
        .init("drop_amber_1", 0.498, 0.624, 0.462), .init("drop_sky_1", 0.498, 0.605, 0.465), .init("cloud_pink_1", 0.498, 0.539, 0.342),
        .init("cloud_green_1", 0.505, 0.543, 0.305), .init("sakura_silver_1", 0.5, 0.525, 0.33),
        .init("moon_silver_1", 0.269, 0.516, 0.247), .init("moon_crystal_1", 0.25, 0.518, 0.227), .init("bow_crystal_1", 0.748, 0.378, 0.205),
        .init("scallop_silver_1", 0.498, 0.503, 0.447), .init("scallop_crystal_1", 0.499, 0.498, 0.428), .init("bunny_silver_1", 0.496, 0.638, 0.424),
    ]

    private init(_ id: String, _ cx: Double, _ cy: Double, _ r: Double) { self.id = id; self.cx = cx; self.cy = cy; self.r = r }
}
