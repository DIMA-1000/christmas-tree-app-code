import Foundation

/// Как мигают гирлянды
enum LightMode: Int, CaseIterable, Sendable {
    /// через одну: плавно гаснут и загораются по очереди
    case turns = 1
    /// свет тихо бежит вдоль гирлянды
    case wave = 2
    /// прежнее мигание показа: быстрее, через одну
    case classic = 3

    /// полный круг мигания, секунды
    var period: Double {
        switch self {
        case .turns: 2.6
        case .wave: 3.2
        case .classic: 1.5
        }
    }

    /// с какого места круга начинает лампочка номер i (доля круга)
    func start(_ i: Int) -> Double {
        switch self {
        case .turns, .classic: return i % 2 == 0 ? 0 : 0.5
        case .wave:
            // длина волны — 11 лампочек; соседняя вспыхивает чуть позже
            let p = 1 - (Double(i) / 11).truncatingRemainder(dividingBy: 1)
            return p >= 1 ? 0 : p
        }
    }

    /// сила света 0…1 в точке круга t
    func power(_ t: Double) -> Double {
        let c = 0.5 + 0.5 * cos(2 * .pi * t)
        return self == .wave ? c * c : c
    }

    /// сила света по кругу равными шагами: первая и последняя точки совпадают, стыка не видно
    func curve(low: Double, high: Double, steps: Int = 24) -> [Double] {
        (0...steps).map { low + (high - low) * power(Double($0) / Double(steps)) }
    }
}

/// Насколько ярко горят гирлянды: спокойно, пока ёлку наряжают, и в полную силу в показе
enum LightLevel: String, Sendable {
    case home, show

    /// самый слабый и самый сильный свет лампочки
    func range(_ m: LightMode) -> (low: Double, high: Double) {
        switch self {
        case .home: (m == .classic ? 0.4 : 0.22, 0.95)
        case .show: (m == .classic ? 0.3 : 0.05, 1)
        }
    }

    /// насколько затемнена погасшая лампочка
    var dark: Double { self == .home ? 0.26 : 0.46 }
    /// радиус мягкого света в размерах лампочки
    var halo: Double { self == .home ? 1.3 : 1.45 }
    /// широкий слабый отсвет на ветках; nil — его нет
    var wash: Double? { self == .home ? nil : 1.95 }
}
