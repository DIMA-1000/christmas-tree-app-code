import SwiftUI

/// Невидимый сторож: возврат денег — с особой ёлки на обычную; что закрылось — убрать с экрана
struct ShopWatch: View {
    let flow: MainFlow
    @ObservedObject private var shop = Shop.shared
    @Environment(\.scenePhase) private var phase

    private struct Moment: Hashable { let stage: TrialClock.Stage; let active: Bool }

    var body: some View {
        Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
            // конец дней меняет stage (будильник в Shop), и всё проверяется сразу, а не при следующем входе
            .task(id: Moment(stage: shop.stage, active: phase == .active)) {
                // уходим с экрана — запомнить время
                guard phase == .active else { shop.tick(); return }
                await shop.refresh()
                guard shop.known, !Task.isCancelled else { return }
                flow.leaveExtra()
                // показ, рисование, отправку и открытые страницы не прерываем: ждём, пока закончатся
                while shop.limited, !quiet {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    if Task.isCancelled { return }
                }
                flow.back.settle()
            }
    }

    private var quiet: Bool {
        let m = flow.model
        return !flow.busy && flow.flying == nil && !m.sending && !m.lit && m.count == nil
    }
}
