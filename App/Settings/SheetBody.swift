import SwiftUI

/// Общая оболочка окон снизу: стекло, высота, закрытие; внутри — страница по виду окна
struct SheetBody: View {
    let kind: AppSheet
    let theme: Theme
    /// что было на экране: видно сквозь стекло
    let under: UIImage?
    let wipe: () -> Void
    let free: () -> Void
    let go: (AppSheet?) -> Void
    /// controls (23.12): «или используй обычные игрушки» в шторке ретро
    var regular: () -> Void = {}
    @ObservedObject private var lang = Lang.shared
    @State private var pay: CGFloat = 430
    /// меню ровно по содержимому, без пустого места внизу; высота взята в момент открытия
    @State private var menu = PresentationDetent.height(SettingsPage.natural)
    @State private var height = PresentationDetent.height(SettingsPage.natural)

    /// нижняя ступенька: пока меню к ней тянут, стеклянный край «играет»; дотянули — закрыли
    private static let drop = PresentationDetent.fraction(0.3)

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.layoutDirection, lang.current.rightToLeft ? .rightToLeft : .leftToRight)
            // свайп вправо: квест возвращается к шторке закрытых украшений, остальные окна закрываются
            // ступенька всегда через выбор: окно одно на все виды (AppSheet.id), меняется только высота
            .bottomSheet(detents, at: kind == .settings ? $height : Binding(get: { .height(pay) }, set: { _ in }), under: under) { kind == .quest ? questBack() : go(nil) }
            .onChange(of: height) { _, now in if now == Self.drop { go(nil) } }
    }

    private var detents: Set<PresentationDetent> {
        switch kind {
        case .settings: return [Self.drop, menu]
        case .decor, .buy, .quest: return [.height(pay)]
        }
    }

    /// «‹» квеста: назад к шторке закрытых украшений; украшения уже открыты — просто закрыть
    private func questBack() { go(Shop.shared.limited ? .decor : nil) }

    @ViewBuilder private var content: some View {
        switch kind {
        case .settings: SettingsPage(theme: theme, wipe: wipe, free: free, go: go)
        case .decor, .buy: PayPage(why: kind, theme: theme, tall: { pay = $0 }, quest: { go(.quest) }, close: { go(nil) }, regular: regular)
        case .quest: QuestPage(theme: theme, tall: { pay = $0 }, back: questBack) { go(nil) }
        }
    }
}
