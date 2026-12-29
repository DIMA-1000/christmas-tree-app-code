import SwiftUI

/// Одиночный режим (23.12, владелец): стеклянная полоса под ёлкой с 9 кнопками украшений (р8: квадрата выбранной нет — выбранное видно рамкой в столбике),
/// ниже компактно — рисовалка, галерея, затвор 3-2-1, размер, шестерёнка. Заменяет прежний нижний ряд (MainBottom) и меню видов
struct SoloControls: View {
    @ObservedObject var model: EditorModel
    let flow: MainFlow
    let layout: DecorLayout
    let lang: String
    @ObservedObject private var shop = Shop.shared

    var body: some View {
        let lo = layout.deck, quiet = model.lit
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                ControlsDeck(layout: lo, current: model.group, locked: { $0.locked && shop.locked(friends: false) && !flow.partlyOpen($0) },
                             choose: { flow.openGroup($0) })
                SoloKeys(layout: lo, painting: model.painting, lang: lang, draw: { flow.paint() }, gallery: { flow.openGallery() }, settings: { flow.show(.settings) })
                    .equatable()
                SizeSlider(model: model, flow: flow, bar: lo.sizeBar, lang: lang)
            }
            .opacity(quiet ? 0 : 1).allowsHitTesting(!quiet).accessibilityHidden(quiet)
            SoloShutter(counting: model.count != nil, lit: model.lit, side: lo.shutter, light: { flow.light() })
                .position(model.lit ? layout.showPoint : lo.shutterPoint)
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .animation(.easeOut(duration: 0.2), value: quiet)
    }
}

/// Нижняя компактная строка одиночного режима: рисовалка, галерея, шестерёнка
private struct SoloKeys: View, Equatable {
    let layout: ControlsLayout
    let painting: Bool
    let lang: String
    let draw: () -> Void
    let gallery: () -> Void
    let settings: () -> Void

    static func == (a: SoloKeys, b: SoloKeys) -> Bool { a.layout == b.layout && a.painting == b.painting && a.lang == b.lang }

    var body: some View {
        let s = layout.key
        ZStack(alignment: .topLeading) {
            OrbKey(side: s, on: painting, label: L("draw.title"), action: draw) { OrbPicture(path: "draw/pencil", side: s, fraction: 0.86, circle: true) }
                .accessibilityIdentifier("key.draw").position(layout.draw)
            OrbKey(side: s, label: L("gallery.title"), action: gallery) { PhotoPair(side: s) }
                .accessibilityIdentifier("key.gallery").position(layout.gallery)
            OrbKey(side: s, label: L("menu"), action: settings) { CrystalIcon(symbol: "gearshape.fill", side: s) }
                .accessibilityIdentifier("key.menu").position(layout.settings)
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }
}

/// Затвор 3-2-1: в показе остаётся один, вместо красного кружка — стрелка возврата (как прежде в BottomKeys)
private struct SoloShutter: View {
    let counting: Bool
    let lit: Bool
    let side: CGFloat
    let light: () -> Void

    var body: some View {
        // у картинки прозрачные поля: сам круг — 0.89 её стороны
        let d = side / 0.89
        Button(action: light) {
            ArtImage(path: counting ? "ui/shutter_down" : "ui/shutter_up", points: d * 1.5, hold: true).frame(width: d, height: d)
                .overlay { if lit { mark(d).transition(.opacity) } }
                .shadow(color: .black.opacity(0.35), radius: 5, y: 2)
                .padding(6).contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .disabled(counting)
        .accessibilityLabel(L(lit ? "back" : "shoot")).accessibilityIdentifier("shutter")
    }

    private func mark(_ d: CGFloat) -> some View {
        ZStack {
            Circle().fill(Color(hex: 0xFEFEFC)).frame(width: d * 0.46, height: d * 0.46)
            Image(systemName: "arrow.uturn.backward").font(.system(size: d * 0.3, weight: .bold)).foregroundStyle(Theme.plum)
        }
        .frame(width: d, height: d)
    }
}

/// Столбик справа от ёлки: всегда 7 плиток открытой кнопки, выбранная — посередине в розовой рамке; над ним «Auto».
/// Пока человек занят ёлкой — в тени (как прежний MainRail)
struct ControlsRail: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var flow: MainFlow
    let layout: DecorLayout
    let lang: String

    var body: some View {
        let LO = layout, set = model.catalog.tree(model.tree).set
        let quiet = flow.finger || model.isDrawing || model.painting || model.lit
        ZStack(alignment: .topLeading) {
            DecorStrip(key: "\(model.tree)\(model.group.rawValue)\(flow.fresh)", kind: model.strip, set: set, cards: model.cards,
                       focused: model.focused?.id, card: LO.card, gap: LO.railGap, visible: LO.railVisible, row: LO.railFrame, auto: flow.auto, lang: lang,
                       focus: { model.setFocus($0) }, tapped: { flow.tapped($0) }, touched: { flow.touchedStrip() }, peek: LO.railPeek)
                .equatable()
                .frame(width: LO.rail.width, height: LO.rail.height)
                .offset(x: LO.rail.minX, y: LO.rail.minY)
            AutoKey(on: flow.auto, width: LO.autoWidth, height: LO.autoHeight) { flow.auto.toggle() } finish: { flow.stopAuto() }
                .position(LO.autoPoint)
        }
        .frame(width: LO.size.width, height: LO.size.height, alignment: .topLeading)
        .opacity(quiet ? 0.18 : 1).allowsHitTesting(!quiet).accessibilityHidden(quiet)
        .animation(.easeOut(duration: 0.18), value: quiet)
    }
}

extension MainFlow {
    /// одна из 9 кнопок: столбик сразу на её украшениях; закрытые (ретро, сердечки) — ещё и шторка покупки с квестом
    func openGroup(_ g: DecorGroup) {
        stopAuto()
        model.openGroup(g)
        if g.locked, Shop.shared.limited, !partlyOpen(g) { Haptics.tap(); show(.decor) }
    }

    /// шторка «или используй обычные игрушки»: тот же вид, обычный набор
    func useRegular() {
        let g = model.group, to = DecorGroup.regular.first { $0.kind == g.kind } ?? .toy
        model.openGroup(to)
    }
}
