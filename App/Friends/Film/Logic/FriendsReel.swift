import Foundation

/// Кто что повесил — по порядку: повтор на экране и ролик. Здесь только время и места, без картинок
enum FriendsReel {
    /// ролик: 18 секунд, 30 кадров в секунду
    static let fps = 30
    static let seconds = 18.0
    static var frames: Int { Int(seconds) * fps }
    /// 0–1 — готовая горящая ёлка, 1,4–13,4 — этапы украшения (FriendsEpisodes), 13,4–15,3 — огни, салют и мелко «App · …»,
    /// 15,3–18 — стеклянная карточка с QR на App Store (появляется за qrFade)
    static let intro = 1.0, build = 13.4
    static let qr = 15.3, qrFade = 0.5
    /// игрушка вырастает за столько секунд
    static let pop = 0.3

    /// порядок появления: как вешали (seq сервера); без номера — в конце
    static func order(_ list: [FriendsPlacement]) -> [FriendsPlacement] {
        list.enumerated().sorted { a, b in
            let x = a.element.seq ?? Int.max, y = b.element.seq ?? Int.max
            return x != y ? x < y : a.offset < b.offset
        }.map(\.element)
    }

    /// когда появляется каждое из n: поровну между from и to, последнее успевает вырасти до to
    static func times(_ n: Int, from: Double, to: Double) -> [Double] {
        guard n > 0 else { return [] }
        let span = max(0, to - from - pop)
        return (0..<n).map { from + (n == 1 ? 0 : span * Double($0) / Double(n - 1)) }
    }

    /// сколько уже появилось к моменту t
    static func shown(_ times: [Double], at t: Double) -> Int {
        var lo = 0, hi = times.count
        while lo < hi { let m = (lo + hi) / 2; if times[m] <= t { lo = m + 1 } else { hi = m } }
        return lo
    }

    /// повтор на экране: украшения появляются пачками не чаще раза в every секунд (на iPhone SE много вещей сразу — одна перестройка)
    static func steps(_ times: [Double], every: Double) -> [(at: Double, upTo: Int)] {
        var out: [(at: Double, upTo: Int)] = []
        for (i, t) in times.enumerated() {
            if let last = out.last, t - last.at < every { out[out.count - 1].upTo = i + 1 } else { out.append((t, i + 1)) }
        }
        return out
    }

    /// сколько секунд виден значок автора: вещей много — короче, чтобы значков на экране было немного
    static func badgeLife(_ n: Int) -> Double { n > 60 ? 0.6 : (n > 25 ? 0.9 : 1.3) }

    /// прозрачность значка через age секунд после появления вещи
    static func badgeAlpha(age: Double, life: Double) -> Double {
        guard age >= 0, age < life else { return 0 }
        return min(1, age / 0.15, (life - age) / 0.3)
    }

    /// где значок автора: у игрушки — справа сверху, у линии — над серединой. x — доля ширины сцены, y — высоты
    static func badge(_ p: FriendsPlacement) -> UnitPoint2? {
        if let x = p.x, let y = p.y, let w = p.width {
            return UnitPoint2(x: x + w * 0.42, y: y - w * 0.42 * TreeShape.sceneAspect)
        }
        guard let path = p.path, path.count >= 4 else { return nil }
        let pts = LinePath.unpack(path), walk = LineWalk(pts), mid = walk.at(walk.length / 2).p
        return UnitPoint2(x: mid.x, y: (mid.y - 0.04) * TreeShape.sceneAspect)
    }

    /// рост с лёгким перелётом: 0 → 1
    static func grow(_ k: Double) -> Double {
        let x = min(1, max(0, k)), c1 = 1.4, c3 = c1 + 1
        return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
    }
}

/// Лёгкий салют: несколько вспышек круглых искр. Всё постоянное — без случайности, ролик всегда одинаковый
enum FriendsSalute {
    struct Burst: Equatable, Sendable {
        /// когда (с) и где (доли кадра)
        let t: Double
        let x: Double
        let y: Double
        /// цвет искр
        let color: String
        let sparks: Int
    }

    struct Spark: Equatable { let x: Double; let y: Double; let size: Double; let alpha: Double }

    static let colors = ["FFD27A", "FF9CC8", "FFFFFF", "C9B2F5", "9FE3D2"]
    /// искра живёт столько секунд
    static let life = 1.9

    /// вспышки с момента start: по сторонам ёлки, выше её середины
    static func bursts(from start: Double, count: Int = 5) -> [Burst] {
        (0..<count).map { i in
            Burst(t: start + Double(i) * 0.62, x: [0.24, 0.76, 0.5, 0.18, 0.82][i % 5], y: [0.2, 0.17, 0.1, 0.32, 0.3][i % 5],
                  color: colors[i % colors.count], sparks: 34)
        }
    }

    private static func rnd(_ i: Int, _ k: Int) -> Double {
        let x = sin(Double(i * 211 + k * 7907) * 12.9898) * 43758.5453
        return x - x.rounded(.down)
    }

    /// искры вспышки в момент t: место в долях ширины кадра от точки вспышки (y вниз), размер — доля ширины кадра
    static func sparks(_ b: Burst, at t: Double, aspect: Double) -> [Spark] {
        let a = t - b.t
        guard a >= 0, a < life else { return [] }
        return (0..<b.sparks).map { i in
            let angle = Double(i) / Double(b.sparks) * 2 * .pi + rnd(i, 1) * 0.3, reach = 0.13 + 0.07 * rnd(i, 2)
            // разлетаются и тормозят, потом чуть опускаются
            let go = reach * (1 - exp(-3.2 * a)), fall = 0.025 * a * a
            let x = b.x + cos(angle) * go, y = b.y + (sin(angle) * go + fall) * aspect
            let fade = pow(max(0, 1 - a / life), 1.4) * (0.75 + 0.25 * sin(a * 18 + Double(i)))
            return Spark(x: x, y: y, size: 0.012 + 0.008 * rnd(i, 3), alpha: max(0, fade))
        }
    }
}
