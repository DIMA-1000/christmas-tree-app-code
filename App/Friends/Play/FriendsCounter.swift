import SwiftUI

/// р7 (владелец, п.11): в нижней панели «С друзьями» на месте квадрата выбранной — две маленькие стеклянные половинки одна над другой.
/// Сверху маленькая игрушка и «55/55» в один ряд — сколько осталось из моих выданных (кусок гирлянды или мишуры = 1, игрушка = 1);
/// повесил — число уменьшается и коротко «пульсирует». Снизу «Осталось» и таймер в 2 строки. Общее «N/110» не показываем никому
struct FriendsTally: View {
    @ObservedObject var play: FriendsPlay
    @ObservedObject var store: FriendsStore
    let layout: ControlsLayout

    var body: some View {
        let lo = layout, r = lo.tally, up = lo.tallyTop, low = r.height - lo.tallyGap - up, round = min(12, up * 0.45)
        VStack(spacing: lo.tallyGap) {
            TallyCount(left: play.left, quota: play.quota, font: lo.tallyFont)
                .frame(width: r.width, height: up)
                .background(TallyGlass(shape: UnevenRoundedRectangle(topLeadingRadius: round, bottomLeadingRadius: 4, bottomTrailingRadius: 4, topTrailingRadius: round, style: .continuous)))
            VStack(spacing: -1) {
                Text(L("friends.left")).font(.system(size: lo.tallyLabel, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1).minimumScaleFactor(0.7)
                FriendsTimer(store: store, size: lo.tallyFont, color: .white).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 5)
            .frame(width: r.width, height: low)
            .background(TallyGlass(shape: UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: round, bottomTrailingRadius: round, topTrailingRadius: 4, style: .continuous)))
            .accessibilityElement(children: .combine)
        }
        .frame(width: r.width, height: r.height)
        .position(x: r.midX, y: r.midY)
        .allowsHitTesting(false)
    }
}

/// Маленькая игрушка и «55/55» в один ряд. Повесил — число коротко «пульсирует»
private struct TallyCount: View {
    let left: Int
    let quota: Int
    let font: CGFloat
    @State private var beat = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        // р8 (владелец 24.12): «83/1…» обрезалось — размеры те же, что у раскладки (TallyText, ControlsLayout.tallyNeed): «110/110» целиком, буквы не мельчают
        let toy = (font * TallyText.toy).rounded()
        HStack(spacing: TallyText.space) {
            // красный шар из набора игрушек
            ArtImage(path: "modern/toys/toy_01", points: toy, lane: .strip, hold: true).frame(width: toy, height: toy)
            // ещё не выдали — прочерк, общее «0/110» не показываем
            Text(quota > 0 ? "\(left)/\(quota)" : "–")
                .font(.system(size: font, weight: .bold, design: .rounded)).monospacedDigit()
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1).fixedSize()
        }
        .padding(.horizontal, TallyText.pad)
        .environment(\.layoutDirection, .leftToRight)
        .scaleEffect(beat ? 1.15 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("friends.mine") + ": " + String(format: L("friends.count"), left, quota))
        .onChange(of: left) { old, new in
            guard new < old, !still else { return }
            withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { beat = true }
            Task {
                try? await Task.sleep(nanoseconds: 220_000_000)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) { beat = false }
            }
        }
    }
}

/// Стекло половинки: светлее тёмной середины полосы, с тонкой прозрачной гранью
private struct TallyGlass<S: Shape>: View {
    let shape: S
    var body: some View {
        shape.fill(.white.opacity(0.10))
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.14)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
    }
}

/// 23.12: создатель меняет ёлку у всех — маленький кружок с ёлкой, на которую переключит касание. Особые ёлки — только после покупки
struct FriendsTreeKey: View {
    let next: String
    var side: CGFloat = 34
    let action: () -> Void

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            SceneDisc(side: side) {
                ArtImage(path: ArtPath.tree(next), points: side * 0.78, lane: .strip, hold: true).frame(width: side * 0.78, height: side * 0.78)
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(L("friends.tree.next"))
        .accessibilityIdentifier("friends.tree")
    }
}
