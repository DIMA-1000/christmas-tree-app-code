import SwiftUI
import UIKit

/// 22.12 (владелец): две короткие шторки, одна страница.
/// .decor — коснулись закрытого украшения (4-го и дальше любого вида): «ретро-игрушки, гирлянды и все остальные украшения откроются после квеста для друзей»,
/// «Отправить друзьям», мелко «или», разовая покупка всего приложения.
/// .buy — особая ёлка или шестерёнка: разовая покупка всего приложения навсегда (3 особые ёлки, все украшения, кисти и фоны), «Восстановить покупку».
/// Цена — только из App Store (displayPrice): без зачёркнутых цен, процентов, «обычной цены» и таймеров (закон Японии и Кореи, Apple 3.1).
/// Закрывается свайпом вниз, вправо и касанием мимо; высота по тексту, не больше двух третей экрана.
/// р6 (23.12): закрытое ретро или сердечки — разовая покупка (ретро и 3 дополнительные ёлки) и квест «Отправить друзьям» (в одиночном режиме — всем);
/// замок ёлки и шестерёнка — BuyOffer (текст, миниатюры трёх ёлок, цена, «Восстановить»), как шторка «С друзьями»
struct PayPage: View {
    /// откуда пришли: закрытое украшение или покупка
    let why: AppSheet
    let theme: Theme
    let tall: (CGFloat) -> Void
    /// «Отправить друзьям» — страница квеста; nil — квеста нет («С друзьями»)
    let quest: (() -> Void)?
    let close: () -> Void
    /// «или используй обычные игрушки»: столбик переходит на обычные того же вида
    var regular: () -> Void = {}
    @ObservedObject private var shop = Shop.shared
    /// купили: плашка «открыто навсегда», потом окно уходит
    @State private var thanks = false

    var body: some View {
        // прокрутка — запас для крупного шрифта телефона
        ScrollView {
            VStack(spacing: 6) {
                if shop.paid {
                    Text(L("menu.fullDone")).font(.subheadline.weight(.semibold)).foregroundStyle(theme.ink)
                } else if why == .decor, shop.questOffered {
                    decor
                    // «не получилось», «ждёт подтверждения», «покупок не нашлось»
                    if let n = shop.note { Text(n).font(.footnote).foregroundStyle(theme.remove) }
                } else {
                    // р6: новая модель — разовая покупка всего приложения: ретро и 3 дополнительные ёлки (BuyOffer — та же, что «С друзьями»)
                    BuyOffer(theme: theme, thumb: UIScreen.main.bounds.height < 700 ? 54 : 66)
                    if why == .decor { regularLink }
                }
            }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 420).frame(maxWidth: .infinity)
            .padding(.horizontal, 22).padding(.top, 34).padding(.bottom, 10)
            .background { GeometryReader { g in Color.clear.onAppear { fit(g.size.height) }.onChange(of: g.size.height) { _, h in fit(h) } } }
        }
        .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
        .onAppear { shop.note = nil }
        .task { await shop.refresh() }
        .onDisappear { shop.note = nil }
        .overlay { if thanks { OwnedNote(title: L("buy.done"), theme: theme, close: close) } }
        .onChange(of: shop.stage) { _, now in if now == .full { withAnimation(.easeOut(duration: 0.2)) { thanks = true } } }
    }

    /// две трети экрана; на телефонах без кнопки «Домой» система сама добавляет снизу ещё 34
    private func fit(_ h: CGFloat) {
        let screen = UIScreen.main.bounds.height
        tall(min(h, (screen * 2 / 3).rounded(.down) - (screen > 800 ? 34 : 0)))
    }

    /// 23.12 (владелец): коснулись ретро или сердечек — разовая покупка всего приложения с ценой из App Store,
    /// в одиночном режиме ниже квест «Отправить друзьям», в самом низу — «или используй обычные игрушки»
    @ViewBuilder private var decor: some View {
        Text(L("buy.all")).font(.subheadline).foregroundStyle(theme.ink).padding(.horizontal, 6).padding(.bottom, 4)
        buy(filled: true)
        once
        if let quest {
            Text(L("lock.or")).font(.footnote).foregroundStyle(theme.soft).padding(.top, 6)
            TextKey(title: L("lock.send"), filled: false, theme: theme, action: quest)
                .accessibilityIdentifier("lock.send").padding(.vertical, -3)
        }
        regularLink
        restore
    }

    /// «или используй обычные игрушки»: столбик переходит на обычные того же вида
    private var regularLink: some View {
        Button { Haptics.tap(); regular(); close() } label: {
            Text(L("lock.regular")).font(.footnote.weight(.medium)).underline().foregroundStyle(theme.soft).frame(minHeight: 40).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("lock.regular")
    }

    /// «Восстановить покупку»
    private var restore: some View {
        Button { Haptics.tap(); Task { await shop.restore() } } label: {
            Text(L("pay.restore")).font(.footnote.weight(.medium)).underline().foregroundStyle(theme.soft).frame(minHeight: 40).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(shop.busy).accessibilityIdentifier("pay.restore")
    }

    /// не подписка, само ничего не спишется
    private var once: some View { Text(L("buy.once")).font(.footnote).foregroundStyle(theme.soft) }

    /// «Всё приложение — ¥150», одна строка: кнопка = надпись и небольшой отступ. Цены ещё нет — без неё: первое нажатие спрашивает App Store, покупает второе
    private func buy(filled: Bool) -> some View {
        TextKey(title: shop.price.map { String(format: L("buy.key.price"), $0) } ?? L("buy.key"), filled: filled, theme: theme, oneLine: true) { Task { await shop.buy() } }
            .opacity(shop.busy ? 0.35 : 1).disabled(shop.busy)
            .overlay { if shop.busy { ProgressView() } }
            .accessibilityIdentifier("pay.main").padding(.vertical, -3)
    }
}
