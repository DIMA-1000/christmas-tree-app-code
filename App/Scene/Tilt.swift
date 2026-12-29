import CoreMotion
import QuartzCore
import SwiftUI

/// Наклон телефона: игрушки на ёлке висят на ветках и качаются к низу. Ёлка, гирлянды, мишура и верхушка стоят.
/// Датчик работает, только пока на экране есть ёлка с игрушками и приложение открыто; телефон в покое — датчик редкий, экран не перерисовывается.
/// Выключается сам: «Уменьшить движение», режим энергосбережения, телефон перегрелся, кадры тормозят (тогда на 2 минуты).
/// Ничего никуда не отправляет, в снимки и ролики не попадает: их рисуют без этого слоя
@MainActor
final class Tilt: ObservableObject {
    static let shared = Tilt()
    /// наклон, градусы (TiltMath.lean), с шагом TiltMath.step
    @Published private(set) var lean = 0.0
    /// эту игрушку держит палец: не качается
    @Published private(set) var held: UUID?

    private let motion = CMMotionManager()
    private var users = 0
    private var running = false
    private var back = false
    /// ёлку закрыл полный экран «С друзьями» (до 30 минут): под ним её не видно — датчик и кадры не нужны
    private var covered = false
    private var smooth = 0.0
    private var fast = true
    private var lastMove = 0.0
    private var pausedUntil = 0.0
    private var link: CADisplayLink?
    private var lastFrame = 0.0
    private var watch = TiltMath.LagWatch()
    private var later: Task<Void, Never>?
    /// повтор после паузы «тормоза» (slow): отдельно от later
    private var retry: Task<Void, Never>?

    /// пока качается — 30 раз в секунду, в покое — 5
    private static let quick = 1.0 / 30, rare = 1.0 / 5
    /// сколько секунд без движения — уже покой
    private static let still = 2.0
    /// кадры тормозили — пауза
    private static let pause = 120.0

    private final class Ticker: NSObject {
        @MainActor @objc func tick(_ l: CADisplayLink) { Tilt.shared.frame() }
    }
    private let ticker = Ticker()

    private init() {
        let nc = NotificationCenter.default
        let names = [ProcessInfo.thermalStateDidChangeNotification, Notification.Name.NSProcessInfoPowerStateDidChange, UIAccessibility.reduceMotionStatusDidChangeNotification]
        for n in names { _ = nc.addObserver(forName: n, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Tilt.shared.refresh() } } }
        _ = nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Tilt.shared.setBack(true) } }
        _ = nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Tilt.shared.setBack(false) } }
    }

    // MARK: кто смотрит

    /// игрушка появилась на экране
    func attach() { users += 1; refresh() }

    /// игрушка ушла с экрана. Ёлки меняются сдвигом: старые уходят, новые приходят — датчик не дёргаем
    func detach() {
        users = max(0, users - 1)
        guard users == 0 else { return }
        later?.cancel()
        later = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            if !Task.isCancelled { self?.refresh() }
        }
    }

    /// палец взял игрушку (nil — отпустил)
    func hold(_ id: UUID?) { if held != id { held = id } }

    private func setBack(_ b: Bool) { back = b; refresh() }

    /// полный экран поверх ёлки открыт (true) или закрыт; игрушки под ним остаются на экране, поэтому считаем отдельно
    func cover(_ on: Bool) {
        guard covered != on else { return }
        covered = on
        refresh()
    }

    // MARK: можно ли

    private var allowed: Bool {
        let heat = ProcessInfo.processInfo.thermalState
        return users > 0 && !back && !covered && motion.isDeviceMotionAvailable
            && !UIAccessibility.isReduceMotionEnabled
            && !ProcessInfo.processInfo.isLowPowerModeEnabled
            && heat != .serious && heat != .critical
            && CACurrentMediaTime() >= pausedUntil
    }

    private func refresh() {
        let on = allowed
        if on, !running { start() } else if !on, running { stop() }
    }

    private func start() {
        running = true
        smooth = lean
        fast = true
        lastMove = CACurrentMediaTime()
        motion.deviceMotionUpdateInterval = Self.quick
        motion.startDeviceMotionUpdates(to: .main) { m, _ in
            guard let m else { return }
            let gx = m.gravity.x, gy = m.gravity.y, ax = m.userAcceleration.x, ay = m.userAcceleration.y
            MainActor.assumeIsolated { Tilt.shared.feed(gx: gx, gy: gy, ax: ax, ay: ay) }
        }
    }

    /// всё стоп, игрушки плавно повисают ровно
    private func stop() {
        running = false
        motion.stopDeviceMotionUpdates()
        stopLink()
        smooth = 0
        if lean != 0 { lean = 0 }
    }

    // MARK: датчик

    private func feed(gx: Double, gy: Double, ax: Double, ay: Double) {
        guard running else { return }
        let now = CACurrentMediaTime(), raw = TiltMath.lean(gx: gx, gy: gy, ax: ax, ay: ay)
        smooth += (raw - smooth) * (fast ? 0.45 : 0.8)
        let q = (smooth / TiltMath.step).rounded() * TiltMath.step
        if abs(q - lean) >= TiltMath.step {
            lean = q
            lastMove = now
            if !fast { fast = true; motion.deviceMotionUpdateInterval = Self.quick }
            startLink()
        } else if fast, now - lastMove > Self.still {
            fast = false
            motion.deviceMotionUpdateInterval = Self.rare
        }
    }

    // MARK: кадры — следим только пока качается

    private func startLink() {
        guard link == nil else { return }
        let l = CADisplayLink(target: ticker, selector: #selector(Ticker.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common)
        link = l
        lastFrame = 0
        watch.reset()
    }

    private func stopLink() { link?.invalidate(); link = nil }

    private func frame() {
        let now = CACurrentMediaTime()
        defer { lastFrame = now }
        // игрушки успокоились — следить незачем
        if now - lastMove > 1.6 { stopLink(); return }
        guard lastFrame > 0 else { return }
        if watch.frame(now - lastFrame, at: now) { slow(now) }
    }

    /// кадры тормозят: выключаем на 2 минуты, потом пробуем снова
    private func slow(_ now: Double) {
        pausedUntil = now + Self.pause
        stop()
        // свой повтор: detach() отменяет только свой «later», пауза «тормоза» не теряется
        retry?.cancel()
        retry = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.pause * 1_000_000_000) + 100_000_000)
            if !Task.isCancelled { self?.refresh() }
        }
    }
}

/// Одна игрушка: поворот вокруг петельки, к низу. Своя пружина — у каждой игрушки свой вес и своё покачивание.
/// Двигается только готовый слой, картинка заново не рисуется
struct Lean: ViewModifier {
    let id: UUID
    /// верхушка не качается
    let top: Bool
    let feel: TiltMath.Feel
    @ObservedObject private var tilt: Tilt
    @Environment(\.windless) private var windless
    @State private var on = false

    /// петелька — у верхнего края картинки (холст с тенью чуть больше игрушки)
    private static let loop = UnitPoint(x: 0.5, y: 0.1)

    @MainActor
    init(id: UUID, width: Double, top: Bool) {
        self.id = id
        self.top = top
        feel = TiltMath.feel(width: width, seed: id.seed)
        tilt = Tilt.shared
    }

    func body(content: Content) -> some View {
        let a: Double = top || windless || tilt.held == id ? 0 : TiltMath.toy(lean: tilt.lean, feel: feel)
        let pivot: UnitPoint = Self.loop
        let spring: Animation = .spring(response: feel.response, dampingFraction: feel.damping)
        content
            .animation(spring) { $0.rotationEffect(.degrees(a), anchor: pivot) }
            .onAppear { if !top, !windless, !on { on = true; tilt.attach() } }
            .onDisappear { if on { on = false; tilt.detach() } }
            // ёлка ушла под показ — ей датчик не нужен
            .onChange(of: windless) { _, w in
                if w, on { on = false; tilt.detach() } else if !w, !top, !on { on = true; tilt.attach() }
            }
    }
}
