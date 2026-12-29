import SwiftUI

/// Полный экран ёлки с друзьями (FriendsScreen): пока украшаем, экран телефона не гаснет
struct FriendsCover: View {
    let flow: MainFlow
    @ObservedObject var pages: Pages
    @ObservedObject private var store = FriendsStore.shared

    var body: some View {
        FriendsScreen(store: store, catalog: flow.model.catalog) { flow.closePlay() }
            .modifier(FriendsSwap(flow: flow, pages: pages))
            .onChange(of: store.state?.phase == .decorating, initial: true) { _, on in UIApplication.shared.isIdleTimerDisabled = on }
            .onChange(of: store.state?.phase) { _, p in if p == .finished { store.seeFinal() } }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
