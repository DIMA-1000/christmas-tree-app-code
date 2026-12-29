import Foundation

/// Наклон телефона → наклон висящих игрушек. Только числа: датчик и экран — в Scene/Tilt.swift
enum TiltMath {
    /// самый большой наклон игрушки, градусы
    static let most = 34.0
    /// меньше этой разницы (градусы) экран не трогаем
    static let step = 0.5

    /// Куда тянет «низ» в плоскости экрана, градусы: 0 — телефон стоит прямо, + — правый край ниже.
    /// gx, gy — сила тяжести в осях телефона (y вверх по экрану); ax, ay — рывок рукой: игрушка отстаёт от телефона, как настоящая.
    /// Телефон лежит плашмя — тянуть некуда, игрушки висят ровно
    static func lean(gx: Double, gy: Double, ax: Double = 0, ay: Double = 0) -> Double {
        let x = gx - shake(ax), y = gy - shake(ay)
        let flat = (x * x + y * y).squareRoot()
        guard flat.isFinite, flat > 0.2 else { return 0 }
        let fade = min(1, (flat - 0.2) / 0.3)
        let a = atan2(x, -y) * 180 / .pi
        return max(-most, min(most, a)) * fade
    }

    /// дрожание руки не считаем, резкий рывок — вполсилы
    private static func shake(_ a: Double) -> Double {
        guard a.isFinite, abs(a) > 0.04 else { return 0 }
        return (a - (a > 0 ? 0.04 : -0.04)) * 0.6
    }

    /// Характер одной игрушки, всегда один и тот же по её номеру: крупная — тяжелее и медленнее.
    /// gain — доля наклона, response — время качания (с), damping — как быстро затихает
    struct Feel: Equatable {
        let gain: Double
        let response: Double
        let damping: Double
    }

    static func feel(width: Double, seed: Int) -> Feel {
        func part(_ k: Double) -> Double { (Double(abs(seed) % 997 + 1) * k).truncatingRemainder(dividingBy: 1) }
        let w = max(0.05, min(0.4, width.isFinite ? width : 0.15))
        return Feel(gain: 0.86 + 0.14 * part(0.7071), response: 0.55 + w * 1.3 + 0.18 * part(0.3819), damping: 0.26 + 0.1 * part(0.5772))
    }

    /// наклон игрушки в градусах по экрану (+ — по часовой)
    static func toy(lean: Double, feel: Feel) -> Double {
        -max(-most, min(most, lean * feel.gain))
    }

    /// Кадры тормозят: средняя длительность кадра дольше 1/40 с несколько секунд подряд
    struct LagWatch {
        static let limit = 1.0 / 40
        static let span = 3.0
        private(set) var avg = 1.0 / 60
        private var since: Double?

        mutating func reset() { avg = 1.0 / 60; since = nil }

        /// true — тормозит уже span секунд
        mutating func frame(_ dt: Double, at now: Double) -> Bool {
            guard dt.isFinite, dt > 0 else { return false }
            avg += (min(dt, 0.25) - avg) * 0.15
            guard avg > Self.limit else { since = nil; return false }
            if since == nil { since = now }
            return now - (since ?? now) >= Self.span
        }
    }
}
