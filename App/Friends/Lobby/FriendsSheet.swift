import SwiftUI

/// Одна шторка снизу, без переходов: нет ёлки — «Создать» и клетки кода; ёлка создана или найдена — та же шторка становится комнатой.
/// Свайп вниз только сворачивает: ёлка остаётся, на главном экране «Вернуться в ёлку»
struct FriendsSheet: View {
    let flow: MainFlow
    @ObservedObject var pages: Pages
    @ObservedObject private var store = FriendsStore.shared
    @ObservedObject private var lang = Lang.shared
    @State private var tall: CGFloat = 360

    var body: some View {
        ScrollView {
            content
                .frame(maxWidth: 420).frame(maxWidth: .infinity)
                .padding(.horizontal, 22).padding(.top, 30).padding(.bottom, 8)
                .background { GeometryReader { g in Color.clear.onAppear { fit(g.size.height) }.onChange(of: g.size.height) { _, h in fit(h) } } }
        }
        .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.layoutDirection, lang.current.rightToLeft ? .rightToLeft : .leftToRight)
        .bottomSheet([.height(tall)], under: pages.under) { pages.friends = false }
        .modifier(FriendsSwap(flow: flow, pages: pages))
    }

    @ViewBuilder private var content: some View {
        if let s = store.state, s.phase == .lobby {
            FriendsRoom(flow: flow, state: s)
        } else if store.joined, store.state == nil {
            FriendsWaiting(store: store)
        } else if store.state?.phase == .decorating {
            // ёлку уже украшают (шторка ещё закрывается, или открыта ради вопроса о другой ёлке): не «Создать» —
            // иначе одно касание бросило бы идущую ёлку
            FriendsGoing(flow: flow, store: store)
        } else {
            FriendsEntry(flow: flow, pages: pages)
        }
    }

    /// не выше двух третей экрана; на телефонах без кнопки «Домой» система сама добавляет снизу ещё 34
    private func fit(_ h: CGFloat) {
        let screen = UIScreen.main.bounds.height
        let t = min(h, (screen * 2 / 3).rounded(.down) - (screen > 800 ? 34 : 0))
        if abs(t - tall) > 0.5 { tall = t }
    }
}

/// Ёлка была, а её состояние ещё не пришло: ждём; нет сети — так и сказать, выйти можно всегда
private struct FriendsWaiting: View {
    @ObservedObject var store: FriendsStore

    var body: some View {
        VStack(spacing: 14) {
            ProgressView().tint(.white).frame(height: 44)
            if store.offline { Text(L("friends.offline")).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.main.remove) }
            FriendsLink(title: L("friends.leave")) { Task { await store.leave() } }
        }
        .frame(maxWidth: .infinity, minHeight: 180)
        .task { await store.refresh() }
    }
}

/// Ёлку уже украшают: «Вернуться в ёлку» и «Выйти»
private struct FriendsGoing: View {
    let flow: MainFlow
    @ObservedObject var store: FriendsStore

    var body: some View {
        VStack(spacing: 14) {
            TextKey(title: L("friends.back"), filled: true, theme: Theme.main) { flow.openPlay() }
                .accessibilityIdentifier("friends.going")
            if store.offline { Text(L("friends.offline")).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.main.remove) }
            FriendsLink(title: L("friends.leave")) { Task { await store.leave() } }
        }
        .frame(maxWidth: .infinity, minHeight: 180)
    }
}

/// Маленькая подчёркнутая кнопка: «Выйти», «Позже»
struct FriendsLink: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Text(title).font(.system(size: 14, weight: .medium)).underline().foregroundStyle(Theme.main.soft)
                .fixedSize()
                .padding(.horizontal, 6).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// «Перейти в другую ёлку?» — пришла ссылка, а эта ещё идёт
struct FriendsSwap: ViewModifier {
    let flow: MainFlow
    @ObservedObject var pages: Pages

    func body(content: Content) -> some View {
        content.alert(L("friends.swap.ask"), isPresented: Binding(get: { pages.swap != nil }, set: { if !$0 { pages.swap = nil } })) {
            Button(L("no"), role: .cancel) { pages.swap = nil }
            Button(L("yes")) { if let c = pages.swap { flow.swapTree(c) } }
        } message: { Text(L("friends.swap.text")) }
    }
}
