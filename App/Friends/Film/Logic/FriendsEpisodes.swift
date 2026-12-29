import Foundation

/// 22.12 (владелец): ролик «С друзьями» эпизодами — ёлка собирается этапами «0:00 → 5:00 → 10:00 → …», в каждом этапе
/// вещи прилетают с той стороны кадра, где «сидит» друг. Время каждой вещи сервер не хранит (только порядок seq),
/// поэтому вещи по порядку делятся поровну на всё время украшения: от старта (endsAt − 30 минут) до финала
enum FriendsEpisodes {
    /// полёт вещи от друга до места, с
    static let fly = 0.8
    /// после посадки значок друга ещё виден, с
    static let linger = 0.5
    /// украшают не дольше (server/friends PLAY_MS)
    static let playSeconds = 30.0 * 60
    /// шаг этапа (секунды украшения): самый мелкий, при котором этапов не больше most
    static let steps = [60, 120, 180, 300, 600]
    static let most = 6
    /// в начале этапа подпись успевает смениться, в конце последняя вещь успевает долететь
    static let lead = 0.3, tail = 0.15

    struct Episode: Equatable, Sendable {
        /// с какой секунды украшения начинается этап: подпись «5:00»
        let clock: Int
        /// время в ролике
        let start: Double
        let end: Double
        /// вещи этапа: from..<upTo
        let from: Int
        let upTo: Int
    }

    struct Plan: Equatable, Sendable {
        let episodes: [Episode]
        /// когда вылетает каждая вещь (по порядку, не убывает)
        let starts: [Double]
        /// сколько секунд украшали
        let total: Int
    }

    /// сколько секунд украшали: от старта до финала; сроков нет — полчаса
    static func seconds(endsAt: Double?, finishedAt: Double?) -> Double {
        guard let e = endsAt else { return playSeconds }
        let start = e - playSeconds * 1000, end = finishedAt ?? e
        return min(playSeconds, max(1, (end - start) / 1000))
    }

    static func step(_ total: Double) -> Int {
        steps.first { (total / Double($0)).rounded(.up) <= Double(most) } ?? steps[steps.count - 1]
    }

    /// n вещей по этапам; этап без вещей пропускается, у остальных в ролике поровну времени между from и to
    static func make(count n: Int, seconds total: Double, from: Double, to: Double) -> Plan {
        let whole = Int(total.rounded())
        guard n > 0, to > from else { return Plan(episodes: [], starts: [], total: whole) }
        let st = step(total), slots = max(1, Int((total / Double(st)).rounded(.up)))
        var count = [Int](repeating: 0, count: slots)
        // вещь i — в середине своей доли времени украшения
        for i in 0..<n { count[min(slots - 1, Int(total * (Double(i) + 0.5) / Double(n)) / st)] += 1 }
        let used = count.indices.filter { count[$0] > 0 }
        let w = (to - from) / Double(used.count), span = max(0, w - lead - fly - tail)
        var eps: [Episode] = [], starts: [Double] = [], a = 0
        for (j, e) in used.enumerated() {
            let m = count[e], s = from + w * Double(j)
            eps.append(Episode(clock: e * st, start: s, end: s + w, from: a, upTo: a + m))
            for k in 0..<m { starts.append(s + lead + (m == 1 ? 0 : span * Double(k) / Double(m - 1))) }
            a += m
        }
        return Plan(episodes: eps, starts: starts, total: whole)
    }

    /// «5:00», «27:40»
    static func clock(_ s: Int) -> String {
        let v = max(0, s), ss = v % 60
        return "\(v / 60):" + (ss < 10 ? "0" : "") + "\(ss)"
    }

    /// место друга i из m у края кадра (доли кадра): по очереди слева и справа, сверху вниз, правые чуть ниже левых.
    /// Без друга — снизу по середине, за краем
    static func seat(_ i: Int, of m: Int) -> (x: Double, y: Double) {
        guard m > 0, i >= 0, i < m else { return (0.5, 1.03) }
        let left = (m + 1) / 2, right = m / 2, row = Double(i / 2)
        if i % 2 == 0 { return (0.045, 0.17 + 0.6 * (row + 0.5) / Double(left)) }
        return (0.955, 0.2 + 0.6 * (row + 0.5) / Double(max(1, right)))
    }

    /// полёт: 0 → 1 с мягким торможением у места
    static func ease(_ k: Double) -> Double { let x = min(1, max(0, k)); return 1 - pow(1 - x, 3) }

    /// точка на дуге от a до b: дуга выгибается вверх на lift (в тех же единицах)
    static func arc(_ a: (x: Double, y: Double), _ b: (x: Double, y: Double), lift: Double, at e: Double) -> (x: Double, y: Double) {
        let c = ((a.x + b.x) / 2, min(a.y, b.y) - lift), u = 1 - e
        return (u * u * a.x + 2 * u * e * c.0 + e * e * b.x, u * u * a.y + 2 * u * e * c.1 + e * e * b.y)
    }

    /// прозрачность подписи этапа: появляется за 0,25 с, гаснет за 0,2 с до конца
    static func labelAlpha(_ t: Double, start: Double, end: Double) -> Double {
        guard t >= start, t < end else { return 0 }
        return min(1, (t - start) / 0.25, (end - t) / 0.2)
    }
}
