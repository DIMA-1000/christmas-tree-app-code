import SwiftUI

/// Кто уже в комнате: 30 мест в две строки, лишнее уходит вбок (листается пальцем); пустые места — едва заметные точки.
/// Значки появляются по одному
struct FriendsCrowd: View {
    let members: [FriendsMember]
    let me: Int
    var rows = 2
    @State private var shown: [FriendsMember] = []
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ScrollView(.horizontal) {
            LazyHGrid(rows: Array(repeating: GridItem(.fixed(30), spacing: 4), count: rows), spacing: 3) {
                ForEach(0..<FriendsRules.most, id: \.self) { i in
                    ZStack {
                        if i < shown.count { emblem(shown[i]).transition(.scale(scale: 0.3).combined(with: .opacity)) } else {
                            Circle().fill(.white.opacity(0.16)).frame(width: 5, height: 5)
                        }
                    }
                    .frame(width: 30, height: 30)
                }
            }
            .padding(.horizontal, 2)
        }
        .scrollIndicators(.hidden)
        .frame(height: CGFloat(rows) * 34 - 4)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: L("friends.count"), members.count, FriendsRules.most))
        .task(id: members.map(\.no)) { await follow() }
    }

    private func emblem(_ m: FriendsMember) -> some View {
        ArtImage(path: ArtPath.item(.heart, m.emblem, set: ""), points: 28, hold: true).frame(width: 28, height: 28)
            .background { if m.no == me { Circle().fill(Theme.pink.opacity(0.28)).frame(width: 31, height: 31) } }
    }

    /// ушедшие пропадают сразу, новые встают по одному
    private func follow() async {
        let now = Set(members.map(\.no)), first = shown.isEmpty
        if shown.contains(where: { !now.contains($0.no) }) { withAnimation(.easeOut(duration: 0.2)) { shown.removeAll { !now.contains($0.no) } } }
        for m in members where !shown.contains(where: { $0.no == m.no }) {
            if Task.isCancelled { return }
            if still { shown.append(m); continue }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.62)) { shown.append(m) }
            if !first { Haptics.land() }
            try? await Task.sleep(nanoseconds: 140_000_000)
        }
    }
}
