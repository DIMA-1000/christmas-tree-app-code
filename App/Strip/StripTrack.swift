import SwiftUI

/// Едущие карточки. Каждый кадр меняется только общий сдвиг; сами карточки перестраиваются,
/// лишь когда в окно входит новая или рамка переходит на соседнюю
struct StripTrack: View {
    @ObservedObject var motion: LoopMotion
    let cards: [Catalog.Entry]
    let kind: DecorKind
    let set: String
    let card: CGFloat
    let gap: CGFloat
    let visible: Int
    let row: Int
    let peek: CGFloat
    let width: CGFloat
    let lang: String
    let folder: String?
    let centered: (Int) -> Void
    let tapped: (Catalog.Entry) -> Void

    var body: some View {
        let w = LoopMath.window(pos: motion.pos - Double(row) - 1, visible: visible + 2), now = Int(motion.pos.rounded()), pitch = card + gap
        StripCards(range: w, now: now, cards: cards, kind: kind, set: set, card: card, pitch: pitch, width: width, lang: lang, folder: folder,
                   press: { j in if j == now { tapped(cards[LoopMath.wrap(j, cards.count)]) } else { motion.glide(to: Double(j)) } })
            .equatable()
            .offset(y: CGFloat(Double(row) - motion.pos) * pitch + peek)
            // едет только сдвиг: чужая анимация не тянет карточки друг на друга
            .transaction { $0.animation = nil }
            .onChange(of: LoopMath.wrap(now, cards.count)) { _, c in centered(c) }
    }
}

private struct StripCards: View, Equatable {
    let range: ClosedRange<Int>
    let now: Int
    let cards: [Catalog.Entry]
    let kind: DecorKind
    let set: String
    let card: CGFloat
    let pitch: CGFloat
    let width: CGFloat
    let lang: String
    let folder: String?
    let press: (Int) -> Void

    static func == (a: StripCards, b: StripCards) -> Bool {
        a.range == b.range && a.now == b.now && a.kind == b.kind && a.set == b.set && a.card == b.card && a.pitch == b.pitch && a.width == b.width && a.lang == b.lang && a.folder == b.folder && a.cards == b.cards
    }

    var body: some View {
        let n = cards.count
        ZStack(alignment: .topLeading) {
            ForEach(Array(range), id: \.self) { j in
                let i = LoopMath.wrap(j, n)
                StripCard(path: StripCard.path(cards[i].id, kind: kind, set: set, folder: folder), side: card, on: j == now, kind: kind, number: i + 1, count: n, lang: lang)
                    .equatable()
                    .accessibilityAction { press(j) }
                    // место карточки постоянное: окно сдвинулось — остальные не переставляются
                    .position(x: width / 2, y: CGFloat(j) * pitch + card / 2)
            }
        }
        .frame(width: width, height: card, alignment: .topLeading)
    }
}
