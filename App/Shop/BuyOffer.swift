import SwiftUI
import UIKit

/// 23.12 р6 (владелец): разовая покупка навсегда всего приложения — ретро-игрушки, ретро-гирлянды, ретро-мишура и 3 дополнительные ёлки.
/// Одна строка текста, миниатюры белой, розовой и розовой с бантом ёлок, кнопка с ценой из App Store (displayPrice), «Восстановить покупку».
/// Без зачёркнутых цен, процентов, таймеров и «бесплатно» (закон Японии и Кореи, Apple 3.1). Общая часть шторки «С друзьями» и окна покупки одиночного режима
struct BuyOffer: View {
    let theme: Theme
    /// миниатюры ёлок: на маленьком экране чуть ниже
    var thumb: CGFloat = 64
    @ObservedObject private var shop = Shop.shared

    /// три дополнительные ёлки: белая, розовая (пастельная), розовая с бантом
    static let trees = ["white", "candy", "pinksnow"]

    var body: some View {
        VStack(spacing: 8) {
            Text(L("buy.all")).font(.subheadline.weight(.medium)).foregroundStyle(theme.ink.opacity(0.92))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
            HStack(spacing: 14) {
                ForEach(Self.trees, id: \.self) { id in
                    TreeThumb(id: id, photo: id == "pinksnow", width: thumb * 0.66, height: thumb)
                }
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Crystal Idol, Candy Idol, Pink Snow")
            price
            // не подписка, само ничего не спишется
            Text(L("buy.once")).font(.footnote).foregroundStyle(theme.soft)
            if let n = shop.note { Text(n).font(.footnote).foregroundStyle(theme.remove).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
            Button { Haptics.tap(); Task { await shop.restore() } } label: {
                Text(L("pay.restore")).font(.footnote.weight(.medium)).underline().foregroundStyle(theme.soft).frame(minHeight: 36).contentShape(Rectangle())
            }
            .buttonStyle(.plain).disabled(shop.busy).accessibilityIdentifier("pay.restore")
        }
    }

    /// «Всё приложение — ¥180» одной строкой. Цены ещё нет — без цифры: первое нажатие спрашивает App Store, покупает второе
    private var price: some View {
        TextKey(title: shop.price.map { String(format: L("buy.key.price"), $0) } ?? L("buy.key"), filled: true, theme: theme, oneLine: true) { Task { await shop.buy() } }
            .opacity(shop.busy ? 0.35 : 1).disabled(shop.busy)
            .overlay { if shop.busy { ProgressView() } }
            .accessibilityIdentifier("pay.main").padding(.vertical, -3)
    }
}

/// Шторка покупки «С друзьями»: снизу, около 40% экрана, широкая прозрачная стеклянная окантовка со всех сторон (WideGlass, агент start),
/// середина — тёмное матовое стекло. Закрывается свайпом вниз и вправо, касанием мимо. Купили — одно сообщение «Куплено: всё ретро и все ёлки», и шторка уходит
struct BuySheet: View {
    let close: () -> Void
    @ObservedObject private var shop = Shop.shared
    @State private var thanks = false

    var body: some View {
        ScrollView {
            BuyOffer(theme: .main, thumb: UIScreen.main.bounds.height < 700 ? 54 : 66)
                .frame(maxWidth: 420).frame(maxWidth: .infinity)
                .padding(.horizontal, 8).padding(.top, 6)
        }
        .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
        .onAppear { shop.note = nil }
        .task { await shop.refresh() }
        .onDisappear { shop.note = nil }
        .overlay { if thanks { OwnedNote(title: L("buy.done"), theme: .main, close: close) } }
        .onChange(of: shop.stage) { _, now in if now == .full { withAnimation(.easeOut(duration: 0.2)) { thanks = true } } }
    }

    /// около 40% экрана; крупный шрифт телефона — содержимое прокручивается
    static var height: PresentationDetent { .fraction(UIScreen.main.bounds.height < 700 ? 0.46 : 0.4) }
}
