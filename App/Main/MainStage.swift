import SwiftUI

/// Воздух вокруг ёлки. У ёлки-фото здесь же её фото с фоном во весь экран: позади снега, украшения — выше, в MainStage
struct MainSky: View {
    @ObservedObject var model: EditorModel
    let layout: DecorLayout

    var body: some View {
        let tree = model.catalog.tree(model.tree), size = layout.size
        ZStack(alignment: .topLeading) {
            // под фото — тёмное небо его же цвета: пока фото проступает, светлого не мелькает
            Sky(colors: tree.shape.photo == nil ? tree.sky : [tree.sky[0], tree.sky[0]]).frame(width: size.width, height: size.height)
            if tree.shape.photo != nil {
                let far = layout.scene, close = layout.near(tree.shape), at = model.near ? close : far
                TreePhoto(id: tree.id, shape: tree.shape, width: at.width, artWidth: far.width).equatable()
                    .frame(width: at.width, height: at.height, alignment: .topLeading)
                    .modifier(Settled(near: model.near))
                    .modifier(ZoomLens(p: model.near ? 1 : 0, far: far, near: close, final: at))
                    .offset(y: model.painting ? -layout.looking(at: at).lift : 0)
                    .id(tree.id)
                    // ёлка-фото — это сама ёлка: уезжает и выезжает вместе со своими игрушками (TurnSlide), а не гаснет на месте.
                    // Раньше фото проступало на месте, а игрушки на нём выезжали сбоку — при листании это и был «глюк»
                    .transition(TurnSlide(model: model, width: layout.scene.width))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Ёлка-фото приближается и отдаляется плавно. Сцена сразу разложена на конечном месте (резко, гирлянды не перерисовываются по ходу),
/// а по дороге она только сдвигается и масштабируется — фото, ёлка и украшения вместе. Сама ставит сцену на экран (вместо offset).
/// back: то, что стоит внутри сцены, но привязано к экрану («в руке», подсказка), — обратным ходом остаётся на месте
struct ZoomLens: ViewModifier, Animatable {
    /// 0 — далеко, 1 — близко
    var p: CGFloat
    let far: CGRect
    let near: CGRect
    /// где сцена уже разложена
    let final: CGRect
    var back = false

    /// обратный ход для того, что привязано к экрану
    var undo: ZoomLens { ZoomLens(p: p, far: far, near: near, final: final, back: true) }

    var animatableData: CGFloat {
        get { p }
        set { p = newValue }
    }

    func body(content: Content) -> some View {
        let w = far.width + (near.width - far.width) * p, x = far.minX + (near.minX - far.minX) * p, y = far.minY + (near.minY - far.minY) * p
        let k = final.width > 0 && w > 0 ? w / final.width : 1
        if back {
            content.scaleEffect(1 / k, anchor: .topLeading).offset(x: (final.minX - x) / k, y: (final.minY - y) / k)
        } else {
            content.scaleEffect(k, anchor: .topLeading).offset(x: x, y: y)
        }
    }
}

/// Сцена 3:5: ёлка, линия под пальцем, украшение «в руке», касания и подсказка
struct MainStage: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var flow: MainFlow
    let layout: DecorLayout
    let lang: String
    @Environment(\.displayScale) private var scale

    var body: some View {
        // ёлку-фото украшают крупно: сцена стоит в другом месте экрана, всё остальное считается от него
        let shape = model.catalog.shape(model.tree), far = layout.scene, close = layout.near(shape), F = model.near ? close : far
        let LO = layout.looking(at: F), w = F.width, h = F.height, e = model.focused, hand = LO.hand(pair: e?.parts != nil)
        let at = LO.lockPoint(shape), lock = CGPoint(x: at.x - F.minX, y: at.y - F.minY), near = model.near
        let lens = ZoomLens(p: near ? 1 : 0, far: far, near: close, final: F)
        ZStack(alignment: .topLeading) {
            // места внутри сцены сразу конечные (Settled), плавность приближения — только у ZoomLens снаружи
            MainTree(model: model, box: model.box, width: w, artWidth: far.width, hand: takenHand).environment(\.windless, model.lit).accessibilityHidden(true).modifier(Settled(near: near))
            LiveLine(live: model.live, model: model, width: w).modifier(Settled(near: near))
            if !model.painting, !flow.finger, !model.isDrawing, let e {
                // «в руке» привязано к экрану: при приближении стоит на месте
                HandView(entry: e, kind: model.strip, set: model.catalog.tree(model.tree).set, side: LO.previewSide, armed: model.armed, part: model.part)
                    .transition(.opacity)
                    .position(x: hand.midX, y: hand.midY)
                    .modifier(Settled(near: near))
                    .modifier(lens.undo)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                // 24.12: 2 промаха подряд с парой — маленькая стрелка к ней (3 с или до успешной постановки)
                if model.pointPair, e.parts != nil {
                    let at = PairPointer.center(of: model.part, hand: hand, side: LO.previewSide)
                    PairPointer()
                        .transition(.opacity)
                        .position(x: at.x, y: at.y)
                        .modifier(Settled(near: near))
                        .modifier(lens.undo)
                }
            }
            Group {
                if model.painting {
                    DrawSurface(model: model, width: w)
                } else {
                    SceneTouch(model: model, flow: flow, size: F.size, rightLimit: LO.rightLimit, preview: hand, belt: LO.swipeBelt(for: shape).offsetBy(dx: -F.minX, dy: -F.minY), keys: LO.keysZones.map { $0.offsetBy(dx: -F.minX, dy: -F.minY) },
                               reach: { LO.reachable($0.offsetBy(dx: F.minX, dy: F.minY), on: shape) })
                    SelectionFrame(model: model, box: model.box, size: F.size, rightLimit: LO.rightLimit, hand: hand, held: flow.finger, lang: lang)
                }
                TreeLock(tree: model.catalog.tree(model.tree), side: LO.lockSide, point: lock) { flow.askTrees() }
            }
            .modifier(Settled(near: near))
            // подсказка — между столбиком кнопок слева и лентой
            MainHint(model: model, flow: flow, width: w, left: LO.hintLeft - F.minX, right: LO.rail.minX - 4 - F.minX, y: LO.hintY + (model.painting ? LO.lift : 0), lang: lang)
                .modifier(Settled(near: near))
                .modifier(lens.undo)
        }
        .frame(width: w, height: h)
        .accessibilityHidden(model.lit)
        .animation(.easeOut(duration: 0.18), value: flow.finger || model.isDrawing)
        // картинки разбираются под обычный размер сцены: крупный вид берёт их же, ничего не мигает
        .onChange(of: far.width * scale, initial: true) { _, _ in
            model.warm.width = far.width; model.warm.card = LO.card; model.warm.scale = scale
            model.warmNext()
        }
        .modifier(lens)
        .offset(y: model.painting ? -LO.lift : 0)
    }
}

/// Приближение ёлки-фото не двигает места внутри сцены по ходу: они сразу конечные, плавность даёт ZoomLens снаружи
struct Settled: ViewModifier {
    let near: Bool
    func body(content: Content) -> some View { content.transaction(value: near) { $0.animation = nil } }
}

extension MainStage {
    /// 23.12: что в руке для серого размытия занятых мест: игрушка — её ширина, гирлянда и мишура — толщина. В рисовалке, показе и с верхушкой — нет.
    /// р8 (владелец 23.12): серое видно, только пока палец несёт вещь над ёлкой или ведёт линию; отпустил — серого нет
    var takenHand: TakenHand? {
        guard flow.finger || model.isDrawing, !model.painting, !model.lit else { return nil }
        // палец двигает уже висящее — по нему
        if !model.isDrawing, let id = model.selected {
            if let i = model.state.items.first(where: { $0.id == id }) { return i.top ? nil : TakenHand(size: i.width, hangs: true) }
            if let l = model.state.strands.first(where: { $0.id == id }), let e = model.catalog.entry(l.kind, l.art, tree: model.tree) { return TakenHand(size: FriendsCells.band(e).thick, hangs: false) }
        }
        guard let e = model.focused, !e.isTop else { return nil }
        return model.strip.hangs ? TakenHand(size: model.hungWidth(e), hangs: true) : TakenHand(size: FriendsCells.band(e).thick, hangs: false)
    }
}

/// для какой вещи считать занятые места
struct TakenHand: Equatable {
    let size: Double
    let hangs: Bool
}

/// Сама ёлка: единственный блок, который меняется на каждое движение пальца
private struct MainTree: View {
    let model: EditorModel
    @ObservedObject var box: SceneBox
    let width: CGFloat
    let artWidth: CGFloat
    let hand: TakenHand?
    /// маски занятых мест считаются заново, только когда изменились игрушки или линии
    @State private var memo = TakenMemo()

    var body: some View {
        // занятые места: та же сетка, что не даёт повесить (EditorModel.mayHang); то, что сейчас несёт палец, — не в счёт
        let moving = box.history.inGesture ? model.selected : nil
        let taken = hand.map { h in
            TakenInput(mask: h.hangs ? memo.toys(box.state.items, except: moving) : memo.lines(box.state.strands, tree: box.state.tree, catalog: model.catalog, except: moving),
                       size: h.size, hangs: h.hangs, strength: Taken.strength)
        }
        // фото ёлки-фото лежит позади снега (MainSky), здесь — только украшения
        SceneView(state: box.state, catalog: model.catalog, width: width, lit: false, artWidth: artWidth, photo: false, taken: taken.map { [$0] } ?? []).equatable()
            .id(box.state.tree)
            .transition(TurnSlide(model: model, width: width))
    }
}

/// Ёлки меняются сдвигом. Сдвиг короткий, чтобы не проезжать под лентой. Сторона берётся в момент смены, поэтому старая всегда уезжает туда, куда вели пальцем
struct TurnSlide: Transition {
    let model: EditorModel
    let width: CGFloat

    func body(content: Content, phase: TransitionPhase) -> some View {
        let x: CGFloat = -CGFloat(phase.value) * CGFloat(model.turn) * width * 0.45
        let seen: Double = phase.isIdentity ? 1 : 0
        // старая гаснет, новая проступает следом: две ёлки не просвечивают друг сквозь друга
        let fade: Animation = phase == .didDisappear ? .easeOut(duration: 0.28) : .easeOut(duration: 0.4).delay(0.18)
        // ёлка и игрушки проступают одной картинкой, а не каждая сама по себе
        return content.compositingGroup().offset(x: x).animation(fade) { $0.opacity(seen) }
    }
}

/// Гирлянда или мишура, которую палец ведёт прямо сейчас
private struct LiveLine: View {
    @ObservedObject var live: LiveStroke
    let model: EditorModel
    let width: CGFloat

    var body: some View {
        if let s = live.strand {
            StrandsView(strands: live.parts ?? [s], catalog: model.catalog, tree: model.tree, width: width, lit: false).allowsHitTesting(false)
        }
    }
}

/// Последние маски занятых мест: пока палец двигает вещь, остальные не пересчитываются
@MainActor
final class TakenMemo {
    private var items: [DecorItem] = [], itemsOut: UUID?, toyMask = FriendsMask()
    private var strands: [Strand] = [], strandsOut: UUID?, tree = "", lineMask = FriendsMask()

    func toys(_ list: [DecorItem], except: UUID?) -> FriendsMask {
        if list != items || except != itemsOut { items = list; itemsOut = except; toyMask = Taken.toys(list, except: except) }
        return toyMask
    }

    func lines(_ list: [Strand], tree t: String, catalog: Catalog, except: UUID?) -> FriendsMask {
        if list != strands || except != strandsOut || t != tree {
            strands = list; strandsOut = except; tree = t
            lineMask = Taken.lines(list, band: { s in catalog.entry(s.kind, s.art, tree: t).map(FriendsCells.band) }, shape: catalog.shape(t), except: except)
        }
        return lineMask
    }
}
