import SwiftUI

/// Полоса моих украшений снизу: крупные карточки, листается вбок. Выбранная — первая.
/// Коснулся карточки — выбрал (на ёлку ничего не вешается); потянул вверх — игрушка уже под пальцем, неси на ёлку
struct FriendsStrip: View {
    @ObservedObject var play: FriendsPlay
    let layout: FriendsLayout
    @State private var shift: CGFloat = 0
    @State private var start: CGFloat?
    /// жест решил, что он делает: листает или несёт
    @State private var mode: Mode = .none
    @GestureState private var held = false

    private enum Mode { case none, scroll, carry }

    /// выбранная — первой, остальные по порядку выдачи
    private var cards: [FriendsPiece] {
        guard let p = play.pickedPiece else { return play.hand }
        return [p] + play.hand.filter { $0.uid != p.uid }
    }

    private var step: CGFloat { layout.card + layout.cardGap }
    private var room: CGFloat { max(0, CGFloat(cards.count) * step - layout.cardGap + layout.stripPad * 2 - layout.size.width) }

    var body: some View {
        let list = cards, lo = layout, set = play.set
        let hit = lo.strip
        // Не захватываем системную нижнюю зону: вид полосы и положение карточек остаются прежними.
        let hitHeight = max(0, min(hit.maxY, lo.size.height - lo.bottom) - hit.minY)
        ZStack(alignment: .topLeading) {
            // за краем экрана карточки не рисуются: на двоих их до 55
            ForEach(Array(list.enumerated()).filter { seen(x($0.offset)) }, id: \.element.uid) { n, p in
                FriendsCard(piece: p, set: set, side: lo.card, picked: p.uid == play.picked, away: p.uid == play.carrying)
                    .position(x: x(n), y: lo.stripY)
            }
        }
        .frame(width: lo.size.width, height: lo.size.height, alignment: .topLeading)
        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: list.map(\.uid))
        .allowsHitTesting(false)
        .background(alignment: .topLeading) {
            // касания — по всей полосе, даже между карточками
            Color.clear.contentShape(Rectangle())
                .frame(width: hit.width, height: hitHeight)
                .offset(x: hit.minX, y: hit.minY)
                .gesture(drag)
        }
        // жест прервала система: несомое — обратно, полоса — в свои края
        .onChange(of: held) { _, on in
            guard !on, mode != .none else { return }
            if mode == .carry { play.stopTouch() }
            mode = .none; start = nil
            withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { shift = min(0, max(-room, shift)) }
        }
        .onChange(of: play.picked) { _, _ in withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) { shift = 0 } }
        .onChange(of: room) { _, r in if -shift > r { shift = -r } }
        .accessibilityElement(children: .contain)
    }

    private func x(_ n: Int) -> CGFloat { layout.stripPad + layout.card / 2 + CGFloat(n) * step + shift }
    private func seen(_ x: CGFloat) -> Bool { x > -layout.card && x < layout.size.width + layout.card }

    /// карточка под точкой экрана
    private func card(at p: CGPoint) -> FriendsPiece? {
        let i = Int(((p.x - layout.stripPad - shift) / step).rounded(.down)), list = cards
        guard list.indices.contains(i), p.x - layout.stripPad - shift - CGFloat(i) * step <= layout.card else { return nil }
        return list[i]
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(FriendsScreen.space))
            .updating($held) { _, s, _ in s = true }
            .onChanged { v in
                let dx = v.translation.width, dy = v.translation.height
                switch mode {
                case .none:
                    guard abs(dx) + abs(dy) > 8 else { return }
                    // вверх — несём, вбок — листаем
                    if -dy > abs(dx) * 0.8, let p = card(at: v.startLocation) {
                        mode = .carry
                        play.grab(p.uid, at: v.location)
                    } else {
                        mode = .scroll
                        start = shift
                    }
                case .scroll:
                    let s = (start ?? 0) + dx, r = room
                    // за краем — туго
                    shift = s > 0 ? s * 0.3 : (s < -r ? -r + (s + r) * 0.3 : s)
                case .carry: play.touchMove(v.location)
                }
            }
            .onEnded { v in
                switch mode {
                case .none: if let p = card(at: v.startLocation) { tap(p) }
                case .scroll:
                    let r = room, end = (start ?? 0) + v.predictedEndTranslation.width
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { shift = min(0, max(-r, end)) }
                case .carry: play.touchUp(v.location)
                }
                mode = .none
                start = nil
            }
    }

    private func tap(_ p: FriendsPiece) {
        // р7: выбранную карточку коснулись ещё раз — только подсказка; вешается (и верхушка тоже) касанием ёлки
        if play.picked == p.uid { play.askPlace(); return }
        play.pick(p.uid)
    }
}

/// Карточка украшения: стекло, картинка крупно. Выбранная — в пунктире
private struct FriendsCard: View {
    let piece: FriendsPiece
    let set: String
    let side: CGFloat
    let picked: Bool
    /// её сейчас несут
    let away: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous), art = side * (piece.kind.hangs ? 0.78 : 0.86)
        ZStack {
            shape.fill(.black.opacity(0.28))
            shape.strokeBorder(.white.opacity(picked ? 0 : 0.18), lineWidth: 0.8)
            ArtImage(path: ArtPath.item(piece.kind, piece.art, set: set), points: art, hold: true)
                .frame(width: art, height: art)
                .clipShape(RoundedRectangle(cornerRadius: piece.kind.hangs ? 0 : 12, style: .continuous))
            if picked { Dashes() }
        }
        .frame(width: side, height: side)
        .scaleEffect(picked ? 1 : 0.92)
        .opacity(away ? 0.3 : 1)
        .accessibilityElement()
        .accessibilityLabel(L(piece.kind.hangs ? "friends.hint.toy" : "friends.hint.line"))
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
    }
}
