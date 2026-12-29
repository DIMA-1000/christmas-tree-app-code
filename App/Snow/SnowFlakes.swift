import CoreGraphics

/// Одна снежинка снега: картинка владельца, размер на экране, скорость падения и сколько таких сразу на экране
struct SnowFlake {
    let art: String
    /// большая сторона на экране, точки
    let points: CGFloat
    /// точек в секунду: крупные и размытые (ближе) падают быстрее, мелкие (дальше) — медленнее
    let speed: CGFloat
    /// сколько таких сразу на всём экране (часть прячется за ёлкой)
    let count: Double
    let alpha: Float
    /// оборотов в секунду (радианы)
    let spin: CGFloat
    /// светящаяся точка: мерцает
    var glow = false
    /// р9 (владелец 24.12): розовый снег — насыщенный ярко-розовый и непрозрачный (SnowArt перекрашивает картинку)
    var vivid = false
    /// р9: белое гало вокруг снежинки — во сколько раз картинка шире самой снежинки (1 — без гало). Светящийся (блестящий) снег
    var halo: CGFloat = 1
}

/// р9 (владелец 24.12): «4 слоя — 2 спереди ёлки, 2 за ёлкой». back — за ёлкой, с вырезом по контуру ёлки; front — спереди,
/// поверх ёлки и украшений, без выреза. all — весь снег одним слоем (показ, финал). back + front = all по количеству
enum SnowDepth: Sendable {
    case all, back, front

    /// доля каждой снежинки в этом слое
    var share: Double { self == .all ? 1 : 0.5 }
}

extension SnowKind {
    /// 23.12 (владелец): снега вдвое больше прежнего и падает медленнее, чем в «Живых обоях» — спокойно и бережёт батарею
    static let density = 2.0
    /// р9 (владелец 24.12): «снега в 2 раза больше везде» — уже внутри flakes (count): показ, картинка и ролик получают его сами, второй раз не умножать
    static let more = 2.0
    static let pace: CGFloat = 0.6

    /// весь снег одним слоем: около 180 белых, 160 розовых, 180 блестящих или 180 синих на экране
    var flakes: [SnowFlake] { flakes(.all) }

    /// снег одного слоя: за ёлкой или спереди — по половине каждой снежинки
    func flakes(_ depth: SnowDepth) -> [SnowFlake] {
        base.map { f in
            var g = SnowFlake(art: f.art, points: f.points, speed: f.speed * Self.pace, count: f.count * Self.density * Self.more * depth.share,
                              alpha: f.alpha, spin: f.spin * Self.pace)
            g.glow = f.glow
            g.vivid = self == .pink
            // светящийся (блестящий): у искорок большое белое гало, у кристаллов — поменьше
            if self == .sparkle { g.halo = f.glow ? SnowLook.halo : SnowLook.crystalHalo }
            return g
        }
    }

    /// прежние размеры и скорости, до density и pace
    private var base: [SnowFlake] {
        switch self {
        case .sparkle: [
            // р9 (владелец 24.12): светящийся снег белее — только серебряные и белые кристаллы (розовые p01, p10 заменены белыми), у каждого белое гало
            SnowFlake(art: "snow/w02", points: 18, speed: 36, count: 2, alpha: 1, spin: 0.3),
            SnowFlake(art: "snow/w09", points: 15, speed: 32, count: 3, alpha: 1, spin: 0.35),
            SnowFlake(art: "snow/w11", points: 12, speed: 28, count: 3, alpha: 1, spin: 0.35),
            SnowFlake(art: "snow/w01", points: 18, speed: 36, count: 2, alpha: 1, spin: 0.3),
            SnowFlake(art: "snow/w10", points: 13, speed: 30, count: 3, alpha: 1, spin: 0.35),
            SnowFlake(art: "snow/w12", points: 9, speed: 24, count: 3, alpha: 0.95, spin: 0.4),
            // искорки: белые светящиеся точки мерцают (лист 09); розоватые p15, p16 заменены белыми
            SnowFlake(art: "snow/w14", points: 10, speed: 22, count: 6, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/w15", points: 8, speed: 20, count: 6, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/w16", points: 6, speed: 18, count: 6, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/w14", points: 8, speed: 21, count: 5, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/w15", points: 7, speed: 19, count: 5, alpha: 1, spin: 0, glow: true),
        ]
        case .white: [
            // серебряные и жемчужные кристаллы (листы 03 и 01)
            SnowFlake(art: "snow/w01", points: 26, speed: 44, count: 3, alpha: 0.92, spin: 0.25),
            SnowFlake(art: "snow/w02", points: 24, speed: 40, count: 3, alpha: 0.92, spin: 0.2),
            SnowFlake(art: "snow/w03", points: 22, speed: 38, count: 3, alpha: 0.9, spin: 0.3),
            SnowFlake(art: "snow/w04", points: 18, speed: 34, count: 3, alpha: 0.85, spin: 0.3),
            SnowFlake(art: "snow/w05", points: 22, speed: 42, count: 3, alpha: 0.9, spin: 0.25),
            SnowFlake(art: "snow/w06", points: 28, speed: 48, count: 2.5, alpha: 0.92, spin: 0.2),
            // размытые крупные — близко к глазу (лист 02)
            SnowFlake(art: "snow/w07", points: 40, speed: 62, count: 2, alpha: 0.5, spin: 0.1),
            SnowFlake(art: "snow/w08", points: 34, speed: 56, count: 2, alpha: 0.5, spin: 0.1),
            // средние белые (лист 05) и мелкие далёкие (лист 04)
            SnowFlake(art: "snow/w09", points: 17, speed: 36, count: 3, alpha: 0.9, spin: 0.35),
            SnowFlake(art: "snow/w10", points: 15, speed: 32, count: 3, alpha: 0.88, spin: 0.35),
            SnowFlake(art: "snow/w11", points: 14, speed: 30, count: 3, alpha: 0.88, spin: 0.35),
            SnowFlake(art: "snow/w12", points: 10, speed: 24, count: 3, alpha: 0.8, spin: 0.4),
            SnowFlake(art: "snow/w13", points: 10, speed: 24, count: 3, alpha: 0.8, spin: 0.4),
            // светящиеся точки (лист 09)
            SnowFlake(art: "snow/w14", points: 9, speed: 22, count: 3, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/w15", points: 8, speed: 20, count: 3, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/w16", points: 6, speed: 18, count: 3, alpha: 1, spin: 0, glow: true),
        ]
        case .blue: [
            // 23.12: снежинки «Живых обоев» (их синий снег glow), Res/snow/b01–b26. Голубые кристаллы с ореолом (near)
            SnowFlake(art: "snow/b14", points: 30, speed: 42, count: 2.5, alpha: 0.92, spin: 0.25),
            SnowFlake(art: "snow/b16", points: 28, speed: 40, count: 2.5, alpha: 0.92, spin: 0.25),
            SnowFlake(art: "snow/b18", points: 30, speed: 42, count: 2.5, alpha: 0.92, spin: 0.25),
            SnowFlake(art: "snow/b20", points: 28, speed: 40, count: 2.5, alpha: 0.92, spin: 0.25),
            // мягкие голубые огоньки того же слоя
            SnowFlake(art: "snow/b15", points: 24, speed: 38, count: 1.5, alpha: 0.7, spin: 0, glow: true),
            SnowFlake(art: "snow/b17", points: 24, speed: 38, count: 1.5, alpha: 0.7, spin: 0, glow: true),
            SnowFlake(art: "snow/b19", points: 22, speed: 36, count: 1.5, alpha: 0.7, spin: 0, glow: true),
            // средние кристаллы и огоньки (mid)
            SnowFlake(art: "snow/b08", points: 18, speed: 34, count: 2.5, alpha: 0.9, spin: 0.3),
            SnowFlake(art: "snow/b10", points: 18, speed: 34, count: 2.5, alpha: 0.9, spin: 0.3),
            SnowFlake(art: "snow/b12", points: 16, speed: 32, count: 2.5, alpha: 0.9, spin: 0.3),
            SnowFlake(art: "snow/b07", points: 13, speed: 28, count: 2, alpha: 0.85, spin: 0, glow: true),
            SnowFlake(art: "snow/b09", points: 13, speed: 28, count: 2, alpha: 0.85, spin: 0, glow: true),
            SnowFlake(art: "snow/b11", points: 12, speed: 26, count: 2, alpha: 0.85, spin: 0, glow: true),
            SnowFlake(art: "snow/b13", points: 12, speed: 26, count: 2, alpha: 0.85, spin: 0, glow: true),
            // далёкие светящиеся точки (far)
            SnowFlake(art: "snow/b01", points: 8, speed: 20, count: 1.5, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/b02", points: 7, speed: 19, count: 1.5, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/b03", points: 8, speed: 20, count: 1.5, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/b04", points: 7, speed: 19, count: 1.5, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/b05", points: 6, speed: 18, count: 1.5, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/b06", points: 6, speed: 18, count: 1.5, alpha: 1, spin: 0, glow: true),
            // размытые крупные — близко к глазу (front)
            SnowFlake(art: "snow/b21", points: 42, speed: 62, count: 1, alpha: 0.45, spin: 0.08),
            SnowFlake(art: "snow/b24", points: 40, speed: 60, count: 1, alpha: 0.45, spin: 0.08),
            SnowFlake(art: "snow/b26", points: 38, speed: 58, count: 1, alpha: 0.45, spin: 0.08),
            SnowFlake(art: "snow/b22", points: 36, speed: 56, count: 1, alpha: 0.35, spin: 0),
            SnowFlake(art: "snow/b23", points: 36, speed: 56, count: 1, alpha: 0.35, spin: 0),
            SnowFlake(art: "snow/b25", points: 34, speed: 54, count: 1, alpha: 0.35, spin: 0),
        ]
        case .pink: [
            // р9 (владелец 24.12): розовый насыщенный и непрозрачный — SnowArt перекрашивает в ярко-розовый (SnowLook.pink), прозрачность 1
            // розовые кристаллы (листы 10 и 08)
            SnowFlake(art: "snow/p01", points: 26, speed: 44, count: 3, alpha: 1, spin: 0.25),
            SnowFlake(art: "snow/p02", points: 22, speed: 40, count: 3, alpha: 1, spin: 0.3),
            SnowFlake(art: "snow/p03", points: 22, speed: 38, count: 3, alpha: 1, spin: 0.3),
            SnowFlake(art: "snow/p04", points: 22, speed: 42, count: 3, alpha: 1, spin: 0.25),
            SnowFlake(art: "snow/p05", points: 18, speed: 36, count: 3, alpha: 1, spin: 0.3),
            SnowFlake(art: "snow/p06", points: 18, speed: 36, count: 3, alpha: 1, spin: 0.3),
            // размытые — близко к глазу (листы 08 и 06): мягкий край остаётся, но не прозрачные
            SnowFlake(art: "snow/p07", points: 36, speed: 58, count: 1.5, alpha: 0.92, spin: 0.1),
            SnowFlake(art: "snow/p08", points: 34, speed: 56, count: 1.5, alpha: 0.92, spin: 0.1),
            SnowFlake(art: "snow/p09", points: 32, speed: 54, count: 1.5, alpha: 0.9, spin: 0.1),
            SnowFlake(art: "snow/p13", points: 42, speed: 64, count: 1.5, alpha: 0.88, spin: 0.08),
            SnowFlake(art: "snow/p14", points: 30, speed: 52, count: 1.5, alpha: 0.9, spin: 0.1),
            // мелкие далёкие (лист 11)
            SnowFlake(art: "snow/p10", points: 14, speed: 30, count: 3, alpha: 1, spin: 0.35),
            SnowFlake(art: "snow/p11", points: 11, speed: 26, count: 3, alpha: 1, spin: 0.4),
            SnowFlake(art: "snow/p12", points: 11, speed: 26, count: 3, alpha: 1, spin: 0.4),
            // светящиеся розовые точки (лист 09)
            SnowFlake(art: "snow/p15", points: 8, speed: 20, count: 3, alpha: 1, spin: 0, glow: true),
            SnowFlake(art: "snow/p16", points: 6, speed: 18, count: 2.5, alpha: 1, spin: 0, glow: true),
        ]
        }
    }
}
