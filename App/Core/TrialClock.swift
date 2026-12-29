import Foundation

/// Без квеста и покупки открыты первые три украшения каждого вида; ретро-квест открывает украшения, разовая покупка — всё навсегда (Unlock).
/// Старые 3 бесплатных дня больше не предлагаются, уже начатые досчитываются от даты, которую назвал App Store. Чистый расчёт, без StoreKit
enum TrialClock {
    enum Stage: Hashable {
        /// бесплатные дни ещё не начинали
        case fresh
        /// идут до этой даты
        case trial(Date)
        /// закончились, приложение не куплено
        case ended
        /// куплено навсегда
        case full
    }

    static let days = 3
    /// сколько украшений каждого вида открыто всегда
    static let free = 3

    static func stage(started: Date?, full: Bool, now: Date) -> Stage {
        if full { return .full }
        guard let s = started else { return .fresh }
        let end = s.addingTimeInterval(Double(days) * 86_400)
        return now < end ? .trial(end) : .ended
    }

    /// App Store на связи, а записанной покупки не видит. StoreKit изредка ошибается и отдаёт пустой список,
    /// поэтому доступ снимаем, только если её нет целые сутки
    static func isLost(since: Date, now: Date) -> Bool { now >= since.addingTimeInterval(86_400) }

    /// место в ленте открыто: первые три, считая с карточки, с которой лента начинается
    static func open(_ i: Int, start: Int, count: Int) -> Bool { count > 0 && LoopMath.wrap(i - start, count) < free }
}

/// Время, которое не идёт назад: часы телефона перевели — счёт продолжается от самой поздней увиденной минуты
struct SteadyClock {
    private var top: Date
    private var mark: ContinuousClock.Instant

    init(seen: Date?, wall: Date = Date(), at: ContinuousClock.Instant = .now) {
        top = max(wall, seen ?? wall)
        mark = at
    }

    mutating func now(wall: Date = Date(), at: ContinuousClock.Instant = .now) -> Date {
        let d = mark.duration(to: at).components
        top = max(wall, top.addingTimeInterval(Double(d.seconds) + Double(d.attoseconds) / 1e18))
        mark = at
        return top
    }

    /// дата из ответа App Store: раньше неё сейчас быть не может
    mutating func see(_ d: Date, at: ContinuousClock.Instant = .now) {
        if d > now(at: at) { top = d }
    }

    /// App Store ответил только что: прежние показания часов больше не важны
    mutating func trust(_ d: Date, at: ContinuousClock.Instant = .now) { top = d; mark = at }
}
