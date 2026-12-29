import SwiftUI

/// «Предсказание на день» и «Совместимость пары»: дата рождения запоминается в телефоне, всё считается здесь же
@MainActor
struct LuckPage: View {
    let match: Bool
    let close: () -> Void
    /// высота содержимого: по ней шторка «Бесплатных приложений» встаёт без пустой полки
    var fit: (CGFloat) -> Void = { _ in }
    @State private var out = FreeOutput()
    @AppStorage("luck.birth.day") private var birth: Int = 0
    @AppStorage("luck.partner.day") private var partner: Int = 0
    @State private var editing = false

    private var ready: Bool { birth != 0 && (!match || partner != 0) && !editing }

    private var card: LuckCard {
        let a = LuckDay.date(birth)
        return LuckCard(kind: match ? .pair(Luck.match(a, LuckDay.date(partner))) : .day(Luck.day(a)))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if ready {
                    card
                    LuckKeys(match: match, change: { withAnimation(.easeOut(duration: 0.25)) { editing = true } },
                             save: { if let i = card.picture() { out.save(i) } }, send: { if let i = card.picture() { out.send(i, from: TopController.find()) } })
                } else {
                    LuckAsk(match: match, birth: birth, partner: partner) { a, b in
                        birth = a
                        if match { partner = b }
                        withAnimation(.easeOut(duration: 0.25)) { editing = false }
                    }
                }
                Text(L("luck.fun")).font(FreeInk.font(13, .semibold)).foregroundStyle(FreeInk.text.opacity(0.6)).multilineTextAlignment(.center).padding(.horizontal, 24)
            }
            .padding(.horizontal, 18).padding(.top, 50).padding(.bottom, 20).frame(maxWidth: 440).frame(maxWidth: .infinity)
            // шторка по содержимому: пустой полки под карточкой не видно
            .background { GeometryReader { g in Color.clear.onAppear { fit(g.size.height) }.onChange(of: g.size.height) { _, h in fit(h) } } }
        }
        .scrollIndicators(.hidden)
        .overlay { FreeNote(out: out) }
        .freePage(back: close)
    }
}

/// Кнопки под карточкой: в ряд, а если не помещаются — столбиком
private struct LuckKeys: View {
    let match: Bool
    let change: () -> Void
    let save: () -> Void
    let send: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { keys }
            VStack(spacing: 4) { keys }
        }
    }

    @ViewBuilder private var keys: some View {
        FreePill(title: L(match ? "luck.again" : "luck.change"), icon: "calendar", light: true, action: change).fixedSize()
        FreePill(title: L("save"), icon: "square.and.arrow.down", light: true, action: save).fixedSize()
        FreePill(title: L("send"), icon: "paperplane.fill", action: send).fixedSize()
    }
}
