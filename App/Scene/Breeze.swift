import Combine
import SwiftUI

/// Лёгкий ветерок: раз в несколько секунд игрушки и гирлянды медленно качнутся и замрут.
/// Вещи разложены по веточкам, порыв трогает столько веточек, чтобы качалось не больше сорока вещей, в следующий раз — другие.
/// Остальные о порыве даже не узнают; между порывами ничего не считается
@MainActor
final class Breeze: ObservableObject {
    static let shared = Breeze()
    /// коснулись этой игрушки
    let nudge = PassthroughSubject<UUID, Never>()
    /// вместе качается не больше
    static let most = 40

    /// веточка: её вещи слушают только её
    @MainActor
    final class Twig: ObservableObject {
        @Published fileprivate(set) var gust = 0
        var count = 0
    }

    private let twigs = (0..<16).map { _ in Twig() }
    private var next = 0
    private var hangs = 0, since = 0.0
    /// отдых между порывами и сам порыв
    private static let rest: UInt64 = 5, blow: UInt64 = 5

    private init() {}

    func twig(_ seed: Int) -> Twig { twigs[(seed >> 8) % twigs.count] }

    /// следующие веточки по кругу, пока не набралось most вещей. На показе ёлок две, и та, что под ним, тоже в счёте: качается меньше
    private func blowOnce() {
        var sum = 0
        for _ in twigs {
            let t = twigs[next]
            if sum > 0, sum + t.count > Self.most { return }
            next = (next + 1) % twigs.count
            sum += t.count
            if t.count > 0 { t.gust += 1 }
        }
    }

    /// только что появившаяся игрушка может качнуться: не больше most за секунду
    func mayHang() -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        if now - since > 1 { since = now; hangs = 0 }
        hangs += 1
        return hangs <= Self.most
    }

    /// calm — сейчас не время: палец на ёлке, рисуют, открыта страница
    func run(_ calm: @escaping () -> Bool) async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: Self.rest * 1_000_000_000)
            if Task.isCancelled { return }
            if calm() || ProcessInfo.processInfo.isLowPowerModeEnabled { continue }
            blowOnce()
            try? await Task.sleep(nanoseconds: Self.blow * 1_000_000_000)
        }
    }
}

/// Качание одной вещи. Размах, сторона и задержка у каждой свои, но всегда одни и те же — по её номеру.
/// Между шагами качания SwiftUI ведёт готовый слой сам: вещь заново не рисуется
struct Sway: ViewModifier {
    /// градусы
    let reach: Double
    let seed: Int
    var anchor = UnitPoint.top
    @ObservedObject private var twig: Breeze.Twig
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.windless) private var windless
    @State private var go = 0

    @MainActor
    init(reach: Double, seed: Int, anchor: UnitPoint = .top) {
        self.reach = reach
        self.seed = seed
        self.anchor = anchor
        twig = Breeze.shared.twig(seed)
    }

    private func part(_ k: Double) -> Double { (Double(seed % 997 + 1) * k).truncatingRemainder(dividingBy: 1) }

    /// размах в свою сторону
    private var swing: Double {
        let power: Double = 0.6 + 0.4 * part(0.618)
        return seed % 2 == 0 ? reach * power : -reach * power
    }

    /// в одну сторону, в другую, чуть обратно — и на место
    private var steps: [Double] {
        let a = swing
        return [0, a, a * -0.7, a * 0.35]
    }

    func body(content: Content) -> some View {
        let pivot: UnitPoint = anchor
        let first: Double = swing
        let wait: Double = 0.05 + part(0.414) * 0.7
        content
            .phaseAnimator(steps, trigger: go) { view, angle in
                view.rotationEffect(.degrees(angle), anchor: pivot)
            } animation: { angle in
                if angle == first { return Animation.easeInOut(duration: 1.0).delay(wait) }
                return Animation.easeInOut(duration: angle == 0 ? 0.9 : 1.15)
            }
            .onChange(of: twig.gust) { _, _ in
                if !calm, !windless, reach > 0 { go += 1 }
            }
            .onAppear { twig.count += 1 }
            .onDisappear { twig.count -= 1 }
    }
}

private struct WindlessKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// ветра нет: ёлка под показом не видна, качать её незачем
    var windless: Bool {
        get { self[WindlessKey.self] }
        set { self[WindlessKey.self] = newValue }
    }
}

extension UUID {
    /// постоянное число вещи
    var seed: Int { Int(uuid.0) << 8 | Int(uuid.15) }
}
