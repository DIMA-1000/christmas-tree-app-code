import SwiftUI

/// Невидимый сторож ёлки с друзьями: связь только пока приложение на экране; началось украшение — полный экран сам,
/// готовая ёлка — один раз сама; ёлки не стало — полный экран закрывается
struct FriendsWatch: View {
    let flow: MainFlow
    @ObservedObject private var store = FriendsStore.shared
    @Environment(\.scenePhase) private var phase

    private struct Now: Equatable {
        let id: String?
        let phase: FriendsPhase?
    }

    var body: some View {
        Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
            .onChange(of: phase, initial: true) { _, p in store.wake(p == .active) }
            .onChange(of: Now(id: store.state?.id, phase: store.state?.phase), initial: true) { a, b in turned(a, b) }
    }

    private func turned(_ a: Now, _ b: Now) {
        guard let p = b.phase else {
            if flow.pages.play { flow.closePlay() }
            return
        }
        switch p {
        case .lobby: return
        // свернули украшение — само больше не открывается, только по плашке
        case .decorating: if a != b { flow.openPlay() }
        case .finished: if flow.pages.play { store.seeFinal() } else if !store.finalSeen { flow.openPlay() }
        }
    }
}
