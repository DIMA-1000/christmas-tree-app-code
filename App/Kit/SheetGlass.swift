import SwiftUI

/// Фон всех окон снизу: тёмное матовое стекло, сверху чуть светлее, тонкий светлый край
struct SheetGlass: View {
    var body: some View {
        Rectangle().fill(.ultraThinMaterial).environment(\.colorScheme, .dark)
            .overlay(LinearGradient(colors: [Color(hex: 0x3A3148).opacity(0.62), Color(hex: 0x1B1822).opacity(0.80)], startPoint: .top, endPoint: .bottom))
            .ignoresSafeArea()
    }
}

extension View {
    /// Одинаковая оболочка окон снизу: стекло, полоска, высота не больше двух третей экрана; вправо или вниз — закрыть.
    /// grow — можно вытянуть за полоску на весь экран (галерея); at — выбранная ступенька высоты; under — снимок экрана под толстым стеклом;
    /// wide — широкая прозрачная окантовка со всех сторон (WideGlass): содержимое само отодвигается от неё, своих отступов под край не нужно
    func bottomSheet(_ detents: Set<PresentationDetent> = [.fraction(2.0 / 3)], grow: Bool = false, at: Binding<PresentationDetent>? = nil, under: UIImage? = nil, wide: Bool = false, close: @escaping () -> Void) -> some View {
        let rim: CGFloat = wide ? under.map { WideGlass.rim($0.size.width) } ?? 0 : 0
        return modifier(WideInset(rim: rim))
            .background { if let under { ThickGlass(under: under, rim: rim > 0 ? rim : ThickGlass.edge, closed: rim > 0) } }
            // любой свайп вниз по окну или чуть выше его края закрывает (владелец 23.12)
            .swipeDownCloses(close)
            // своя полоска — ниже каёмки; у широкой — посередине верхнего края
            .overlay(alignment: .top) { if under != nil { Capsule().fill(.white.opacity(0.6)).frame(width: 44, height: 5).padding(.top, rim > 0 ? (rim - 5) / 2 : 17).allowsHitTesting(false).accessibilityHidden(true) } }
            .environment(\.colorScheme, .dark)
            // и системные части окна: полоска сверху, вопросы «удалить?»
            .preferredColorScheme(.dark)
            // самый крупный шрифт телефона: тексты и цена на кнопке влезают целиком, остальное прокручивается
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .modifier(SheetSteps(detents: grow ? detents.union([.large]) : detents, at: at))
            .presentationDragIndicator(under == nil ? .visible : .hidden)
            .presentationBackground { if under == nil { SheetGlass() } else { Color.clear } }
            .presentationCornerRadius(28)
            .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { v in
                if v.translation.width > 90, abs(v.translation.height) < 50 { close() }
            })
    }
}

/// Ступеньки высоты окна: сама выбирает телефон или следим мы
private struct SheetSteps: ViewModifier {
    let detents: Set<PresentationDetent>
    let at: Binding<PresentationDetent>?

    func body(content: Content) -> some View {
        if let at { content.presentationDetents(detents, selection: at) } else { content.presentationDetents(detents) }
    }
}

/// Отступ содержимого шторки от широкой окантовки: по бокам и сверху — её ширина и чуть воздуха,
/// снизу — столько, чтобы содержимое не заходило на нижний край (на телефонах с полоской «домой» её место уже отступ)
private struct WideInset: ViewModifier {
    let rim: CGFloat
    @State private var safe: CGFloat = 0

    func body(content: Content) -> some View {
        if rim > 0 {
            content
                .padding(.horizontal, rim + 4)
                // те же числа, что WideGlass.sheetExtra
                .padding(.top, rim + 6)
                .padding(.bottom, max(6, rim + 8 - safe))
                .background { GeometryReader { g in Color.clear.onAppear { safe = g.safeAreaInsets.bottom }.onChange(of: g.safeAreaInsets.bottom) { _, v in safe = v } }.ignoresSafeArea() }
        } else {
            content
        }
    }
}
