import SwiftUI

/// Сколько осталось: до старта в комнате, до конца — пока украшаем. Обновляется раз в секунду, только пока виден
struct FriendsTimer: View {
    @ObservedObject var store: FriendsStore
    var size: CGFloat = 15
    var color: Color = .white
    /// крупный таймер комнаты: «4:59»
    var short = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            Text(short ? Self.minutes(left) : Self.text(left)).font(.system(size: size, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(color)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private var left: Double {
        guard let s = store.state else { return 0 }
        return (s.phase == .lobby ? s.lobbyEnds : s.endsAt ?? s.lobbyEnds) - store.clock
    }

    /// 4:59 (FriendsClock: пустое или безумное время с сервера не роняет приложение)
    static func minutes(_ ms: Double) -> String { FriendsClock.minutes(ms) }

    /// 09:41
    static func text(_ ms: Double) -> String { FriendsClock.text(ms) }
}
