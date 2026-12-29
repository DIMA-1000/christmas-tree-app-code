import SwiftUI
import QuartzCore

/// Движение ленты — механика ленты фильтров Тихой камеры: позиция одним числом, палец ведёт сразу,
/// доводка на целую карточку своим таймером кадров. Таймер живёт только пока лента едет
@MainActor
final class LoopMotion: ObservableObject {
    @Published private(set) var pos: Double = 0
    private var link: CADisplayLink?
    private var from = 0.0, to = 0.0, speed = 0.0, start = 0.0, time = 0.3

    private final class Ticker: NSObject {
        weak var owner: LoopMotion?
        @MainActor @objc func tick(_ l: CADisplayLink) {
            if let owner { owner.frame(l.targetTimestamp) } else { l.invalidate() }
        }
    }
    private let ticker = Ticker()

    init() { ticker.owner = self }

    var moving: Bool { link != nil }
    /// карточка, на которую лента едет или на которой стоит
    var goal: Double { moving ? to : pos.rounded() }

    func set(_ p: Double) { stop(); if p != pos { pos = p } }

    /// палец: лента за ним
    func follow(_ p: Double) { if p != pos { pos = p } }

    func stop() { link?.invalidate(); link = nil }

    func glide(to p: Double, velocity: Double = 0) {
        stop()
        guard abs(p - pos) > 0.001 else { if p != pos { pos = p }; return }
        from = pos; to = p; speed = velocity; time = LoopMath.glideTime(p - pos); start = CACurrentMediaTime()
        let l = CADisplayLink(target: ticker, selector: #selector(Ticker.tick(_:)))
        let fps = Float(ProcessInfo.processInfo.isLowPowerModeEnabled ? 60 : UIScreen.main.maximumFramesPerSecond)
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: fps, preferred: fps)
        l.add(to: .main, forMode: .common)
        link = l
    }

    private func frame(_ now: Double) {
        let s = (now - start) / time
        if s >= 1 { stop(); pos = to } else { pos = LoopMath.glide(from: from, to: to, velocity: speed, duration: time, at: s) }
    }
}
