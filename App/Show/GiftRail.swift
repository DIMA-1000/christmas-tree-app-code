import SwiftUI

/// Полупрозрачный подарок справа внизу: коснулись — из него вверх вырастает столбик фонов, такой же, как столбик украшений
struct GiftRail: View {
    @ObservedObject var back: ShowBack
    let layout: DecorLayout
    let lang: String

    var body: some View {
        let LO = layout, r = LO.backRail
        ZStack(alignment: .topLeading) {
            if back.open {
                ZStack(alignment: .topLeading) {
                    DecorStrip(key: "show", kind: .toy, set: "show", cards: back.cards, focused: back.pick, card: LO.card, gap: LO.railGap, visible: LO.backVisible, row: LO.backVisible / 2,
                               auto: back.auto, lang: lang, focus: { back.choose($0) }, tapped: { back.choose($0.id) }, touched: { back.touched() },
                               folder: "show", pace: 2, peek: LO.railPeek, released: { back.released() })
                        .equatable()
                        .frame(width: r.width, height: r.height)
                        .offset(x: r.minX, y: r.minY)
                    AutoKey(on: back.auto, width: LO.autoWidth, height: LO.autoHeight) { back.toggleAuto() } finish: { back.close() }
                        .position(x: LO.autoPoint.x, y: r.minY - 8 - LO.autoHeight / 2)
                }
                .transition(.scale(scale: 0.05, anchor: UnitPoint(x: LO.gift.x / LO.size.width, y: LO.gift.y / LO.size.height)).combined(with: .opacity))
            }
            Button { Haptics.tap(); back.toggle() } label: {
                ArtImage(path: "modern/pairs/one_20", points: 44, lane: .strip).frame(width: 44, height: 44)
                    .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
                    .frame(width: 52, height: 52).contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .opacity(back.open ? 1 : 0.72)
            .accessibilityLabel(L("show.back")).accessibilityIdentifier("key.back")
            .position(LO.gift)
        }
        .frame(width: LO.size.width, height: LO.size.height, alignment: .topLeading)
    }
}
