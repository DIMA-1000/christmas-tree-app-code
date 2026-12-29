import SwiftUI

/// «Бесплатные приложения»: одна шторка на 80 % экрана со стеклянным краем, как в «Записи экрана».
/// Сначала голубой шкаф с четырьмя плитками, потом само приложение в той же шторке. Закрывается вниз, вправо и касанием мимо
struct FreeHub: View {
    let close: () -> Void
    enum Page: String, CaseIterable, Identifiable {
        case retro, stickers, daily, match
        var id: String { rawValue }
        var art: String { self == .retro ? "retrodate" : rawValue }
    }
    @State private var page: Page?

    /// доля считается от самой высокой шторки: 0,86 от неё — это 80 % экрана
    private static let share: CGFloat = 0.86
    private static let tall = PresentationDetent.fraction(share)
    /// нижняя ступенька: пока шторку к ней тянут, край «играет»; дотянули — закрыли
    private static let drop = PresentationDetent.fraction(0.3)
    @State private var height = FreeHub.start
    /// высота содержимого шкафа, гороскопа и совместимости: шторка по нему, пустой полки не видно
    @State private var fit = FreeHub.shelfFit(UIScreen.main.bounds.width)

    /// шкаф, гороскоп и совместимость — шторка по содержимому; ретро-дата и стикеры — 80 % экрана, как раньше
    private var compact: Bool { page == nil || page == .daily || page == .match }
    private var screen: CGFloat { UIScreen.main.bounds.height }
    private var low: CGFloat? { compact ? Self.low(fit) : nil }

    /// высота короткой шторки: содержимое, отступ под стеклянным краем, на телефонах без кнопки «Домой» — ещё 34 снизу.
    /// Не ниже ступеньки закрытия; выше 80 % экрана — обычная шторка
    private static func low(_ fit: CGFloat) -> CGFloat? {
        let screen = UIScreen.main.bounds.height
        guard fit > 0 else { return nil }
        let h = (fit + 12 + (screen > 800 ? 34 : 8)).rounded(.up)
        return h >= screen * 0.8 ? nil : max(h, screen * 0.3 + 80)
    }
    /// размер плиток шкафа — от ширины экрана, не от высоты шторки
    private static func tile(_ width: CGFloat) -> (w: CGFloat, h: CGFloat) {
        let w = min(190, (width - 32 - 12) / 2).rounded(.down)
        return (w, max(112, w * 0.92).rounded(.down))
    }
    private static func shelfFit(_ width: CGFloat) -> CGFloat { 50 + tile(width).h * 2 + 12 + 16 }
    /// шторка сразу открывается на высоту шкафа, без рывка
    private static var start: PresentationDetent { low(shelfFit(UIScreen.main.bounds.width)).map { .height($0) } ?? tall }
    private var detent: PresentationDetent { low.map { .height($0) } ?? Self.tall }

    var body: some View {
        ZStack(alignment: .top) {
            GlassShelf(path: page == .retro ? "free/sleeve" : "free/bg", share: low.map { $0 / (screen * 0.93) } ?? Self.share)
            // ниже стеклянного края: прокрутка на него не заезжает
            Group { if let page { open(page) } else { shelf } }.padding(.top, 12)
            Capsule().fill(.white.opacity(0.9)).frame(width: 64, height: 6).shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                .padding(.top, 14).allowsHitTesting(false).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.layoutDirection, .leftToRight).environment(\.colorScheme, .light)
        .presentationDetents([Self.drop, detent], selection: $height)
        .onChange(of: height) { _, now in if now == Self.drop { close() } }
        // любой свайп вниз по шторке или чуть выше её края закрывает (владелец 23.12)
        .swipeDownCloses(close)
        // открыли другую страницу или содержимое выросло — шторка встаёт на новую высоту
        .onChange(of: detent) { _, d in if height != Self.drop { withAnimation(.easeOut(duration: 0.25)) { height = d } } }
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(26)
        .task { await ShareFile.sweep() }
        // приложение закрыто — его картинки больше не нужны; шкаф остаётся
        .onChange(of: page) { _, p in if p == nil { Self.forget(["free/glass/", "free/ex/", "free/sleeve", "date/"]) } }
        .onDisappear { Self.forget(["free/", "date/"]) }
    }

    /// шкаф: все четыре плитки видны сразу, даже на самом маленьком экране
    private var shelf: some View {
        GeometryReader { g in
            // плитки своего размера, не от высоты шторки: шторка подстраивается под них
            let gap: CGFloat = 12, t = Self.tile(g.size.width), w = t.w, h = t.h
            ScrollView {
                LazyVGrid(columns: [GridItem(.fixed(w), spacing: gap), GridItem(.fixed(w), spacing: gap)], spacing: gap) {
                    ForEach(Page.allCases) { p in
                        Button { Haptics.tap(); show(p) } label: { FreeTile(art: p.art, title: L("free." + p.rawValue), size: CGSize(width: w, height: h)).equatable() }
                            .buttonStyle(PressStyle()).accessibilityIdentifier("free." + p.rawValue)
                    }
                }
                .frame(maxWidth: .infinity).padding(.top, 50).padding(.bottom, 16)
            }
            .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
            .onAppear { fit = Self.shelfFit(g.size.width) }
        }
        .freePage(back: close)
    }

    @ViewBuilder private func open(_ p: Page) -> some View {
        switch p {
        case .retro: RetroDateTool(close: { show(nil) })
        case .stickers: StickerTool(close: { show(nil) })
        case .daily: LuckPage(match: false, close: { show(nil) }, fit: { fit = $0 })
        case .match: LuckPage(match: true, close: { show(nil) }, fit: { fit = $0 })
        }
    }

    private func show(_ p: Page?) { withAnimation(.easeInOut(duration: 0.2)) { page = p } }

    private static func forget(_ art: [String]) {
        for p in art { ArtStore.shared.drop(p) }
        DateDigits.clear()
    }
}
