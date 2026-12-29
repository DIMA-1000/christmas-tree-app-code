import SwiftUI

/// Украшаем: ёлка по середине как можно крупнее, занятые места — серое размытие под украшениями, снизу стеклянная полоса с 9 кнопками и справа 7 плиток (как в одиночном,
/// без рисовалки), слева столбик друзей с «‹» внизу, снег и подарок. Каждый слой слушает только своё: пока палец несёт игрушку, ёлка не перестраивается
struct FriendsDecorate: View {
    @ObservedObject var play: FriendsPlay
    @ObservedObject var store: FriendsStore
    let layout: FriendsLayout
    let close: () -> Void

    var body: some View {
        let lo = layout, tree = play.state?.tree ?? "modern", shape = play.catalog.shape(tree), r = lo.scene(shape)
        ZStack(alignment: .topLeading) {
            // scene: фон всегда, у каждого свой (подарок с цифрой); в ролике — фон создателя
            SceneBackdrop(size: lo.size)
            // снег по кнопкам-снежинкам: половина позади ёлки, слева и справа от неё (с вырезом по ёлке)
            FriendsSnow(size: lo.size, hole: shape.snowHole(in: r, pad: 4), depth: .back)
            // 23.12: на ёлке под украшениями — серое размытие занятых мест (FriendsTree)
            FriendsTree(play: play, tree: tree, width: r.width).offset(x: r.minX, y: r.minY)
            FriendsLiveLine(live: play.live, catalog: play.catalog, tree: tree, width: r.width).offset(x: r.minX, y: r.minY)
            // р9 (владелец 24.12): вторая половина снега — спереди, по ёлке и украшениям; под рамкой плиток и кнопками; только картинка, касаний не ловит
            FriendsSnow(size: lo.size, hole: [], depth: .front)
            // 23.12: рамка плиток — ряд сверху, столбик слева: друзья и картинки ёлок. Поверх ёлки: крупные нижние ветки заходят под плитки
            FriendsFrame(layout: lo.frame, members: (play.state?.members ?? []).map(\.no).sorted(), me: play.state?.me.no)
            touch
            FriendsCarried(carry: play.carry, set: play.set, width: r.width).offset(x: r.minX, y: r.minY)
            if play.waiting {
                FriendsWait(play: play, layout: lo).transition(.opacity)
            } else if play.free {
                // 23.12: та же панель, что в одиночном: 9 кнопок, квадрат выбранной, 7 плиток справа; ретро и сердечки — шторка покупки без квеста
                FriendsControls(catalog: play.catalog, tree: tree, size: lo.size, rail: lo.rail, choice: play.choice,
                                chose: { kind, e in play.choose(kind, e) },
                                // р7 (владелец, сборка 50): касание плитки в рамке или квадрата только выбирает — место выбирают касанием ёлки
                                again: { kind, e in play.choose(kind, e); play.askPlace() })
                    .transition(.opacity)
            } else {
                // сервер ещё без свободного выбора: прежняя полоса выданных карточек
                FriendsStrip(play: play, layout: lo).transition(.opacity)
            }
            // р7 (п.11): на месте квадрата выбранной — «55/55» (мои оставшиеся) и «Осталось» с таймером
            if play.free, !play.waiting { FriendsTally(play: play, store: store, layout: lo.deck).transition(.opacity) }
            plate.position(x: lo.size.width / 2, y: lo.deck.top - 26)
            // р7 (владелец): сверху капсул «Осталось … · N/110» и «55/55» нет — сколько осталось и таймер в нижней панели
            left
        }
        .frame(width: lo.size.width, height: lo.size.height, alignment: .topLeading)
        .animation(.easeOut(duration: 0.3), value: play.waiting)
        .onAppear { place(r) }
        .onChange(of: r) { _, n in place(n) }
        .onChange(of: play.free) { _, _ in place(r) }
    }

    /// «37/110» и «+5» — числа, не текст для перевода
    static func count(_ a: Int, _ b: Int?) -> String { b.map { "\(a)/\($0)" } ?? "+\(a)" }

    /// куда возвращаются игрушки и где ёлка — модели нужно знать для пальца
    private func place(_ r: CGRect) {
        play.frame = r
        // Центр украшения — только в открытом месте, но края его картинки под кнопками допустимы.
        play.shut = layout.placementKeep(free: play.free)
        // несомое улетает обратно в плитку в рамке справа (прежняя полоса — в её первую карточку)
        play.stripPoint = play.free ? layout.rail.framePoint : CGPoint(x: layout.stripPad + layout.card / 2, y: layout.stripY)
    }

    /// касания ёлки: от верхней строки до стекла (7 плиток справа лежат выше слоем и ловят свои касания сами)
    private var touch: some View {
        let up = layout.frame.up
        // Краткое касание чуть ниже нижних веток: только с выбранной игрушкой, не с верхушкой
        // или линией. Действующие кнопки/лента лежат поверх touch и сохраняют приоритет.
        let extra = play.pickedPiece.map { $0.kind.hangs && !$0.top } == true ? FriendsFit.bottomTouchPoints : 0
        let keep = layout.placementKeep(free: play.free)
        let end = min(layout.size.height, layout.deck.top + extra)
        return FriendsTouch(play: play, size: CGSize(width: layout.size.width, height: max(1, end - up)), keep: keep).offset(y: up)
    }

    @ViewBuilder private var plate: some View {
        if let t = play.note ?? (store.offline ? L("friends.offline") : nil) { Plate(text: t).frame(maxWidth: layout.size.width - 48) }
    }

    /// слева (р7, владелец): «‹» — в самом низу столбика плиток друзей; правее столбика — плашка 5 кнопок снега и подарок с цифрой фона
    /// размером с «‹» (scene, у каждого свой выбор). Кнопки смены ёлки нет (владелец 23.12): ёлку выбирают при создании, она одна для всех
    private var left: some View {
        let f = layout.frame
        return ZStack(alignment: .topLeading) {
            BackKey(disc: f.backDisc) { close() }
                .position(f.back)
            SceneColumn(side: f.giftSide, disc: f.snowDisc)
                .position(x: f.sceneX, y: f.sceneTop + f.sceneHeight / 2)
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }
}

/// Палец на ёлке. У самого левого края разрешаем короткое касание, но не перехватываем свайп «назад».
/// Жест прервала система — несомое возвращается в полосу
private struct FriendsTouch: View {
    let play: FriendsPlay
    let size: CGSize
    /// под кнопками и плитками: отпустили здесь — несомое возвращается, ничего не вешается
    var keep: [CGRect] = []
    @GestureState private var dragging = false
    @State private var t = Track()

    /// ход касания: обычный объект, экран из-за него не перестраивается
    private final class Track { var on = false; var edge = false; var blocked = false }

    var body: some View {
        Color.clear.contentShape(Rectangle())
            .frame(width: size.width, height: size.height)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named(FriendsScreen.space))
                .updating($dragging) { _, s, _ in s = true }
                .onChanged { v in
                    if !t.on {
                        t.on = true; t.edge = v.startLocation.x < 28; t.blocked = under(v.startLocation)
                        if !t.edge, !t.blocked { play.treeDown(v.location) }
                        return
                    }
                    if !t.edge, !t.blocked { play.touchMove(v.location) }
                }
                .onEnded { v in
                    // У края короткое касание — украшение; горизонтальный свайп оставляем EdgeBack.
                    if t.on, !t.blocked {
                        if t.edge {
                            if hypot(v.translation.width, v.translation.height) <= 8, !under(v.location) {
                                play.treeDown(v.location); play.touchUp(v.location)
                            }
                        } else { play.touchUp(v.location) }
                    }
                    t.on = false
                })
            .onChange(of: dragging) { _, on in
                guard !on, t.on else { return }
                t.on = false
                play.stopTouch()
            }
            .accessibilityHidden(true)
    }

    private func under(_ p: CGPoint) -> Bool { keep.contains { $0.contains(p) } }
}

/// Ёлка с моим (чужое до финала — сюрприз, видно только серым) — родной движок, гирлянды мигают сами
private struct FriendsTree: View {
    @ObservedObject var play: FriendsPlay
    let tree: String
    let width: CGFloat

    var body: some View {
        var s = SceneState(tree: tree)
        s.items = play.toys
        s.strands = play.lines
        // занятые места всех — из той же сетки, что не даёт повесить (моё и чужое), под украшениями.
        // владелец 24.12: видны всегда, пока украшают, появляются сразу, чуть темнее, шириной ровно в саму вещь (FriendsScene.shade)
        return SceneView(state: s, catalog: play.catalog, width: width, lit: false, taken: play.shade).equatable()
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Линия, которую палец ведёт прямо сейчас
private struct FriendsLiveLine: View {
    @ObservedObject var live: LiveStroke
    let catalog: Catalog
    let tree: String
    let width: CGFloat

    var body: some View {
        if let s = live.strand {
            StrandsView(strands: [s], catalog: catalog, tree: tree, width: width, lit: false).allowsHitTesting(false)
        }
    }
}

/// Игрушка под пальцем и те, что улетают обратно в полосу. Мимо ёлки или на занятом месте — бледнее
private struct FriendsCarried: View {
    @ObservedObject var carry: FriendsCarry
    let set: String
    let width: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(carry.flying) { i in toy(i).opacity(0.85) }
            if let i = carry.item { toy(i).scaleEffect(1.06).opacity(carry.ok ? 1 : 0.55) }
        }
        .frame(width: width, height: width / CGFloat(TreeShape.sceneAspect), alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func toy(_ i: DecorItem) -> some View {
        let side = CGFloat(i.width) * width
        return ArtImage(path: ArtPath.hanging(i.art, set: set), points: side * 1.25, hold: true, lift: true)
            .frame(width: side * Lift.scale, height: side * Lift.scale)
            .position(x: CGFloat(i.x) * width, y: CGFloat(i.y) * width / CGFloat(TreeShape.sceneAspect))
    }
}

/// Всё своё повесил: спокойно ждём друзей — их значки внизу
private struct FriendsWait: View {
    @ObservedObject var play: FriendsPlay
    let layout: FriendsLayout

    var body: some View {
        let busy = (play.state?.members ?? []).filter { !$0.done && $0.no != play.state?.me.no }
        VStack(spacing: 8) {
            Text(L("friends.done.wait")).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85)
            if !busy.isEmpty {
                HStack(spacing: 4) {
                    ForEach(busy.prefix(12)) { m in
                        ArtImage(path: ArtPath.item(.heart, m.emblem, set: ""), points: 26, hold: true).frame(width: 26, height: 26)
                    }
                    if busy.count > 12 { Text(FriendsDecorate.count(busy.count - 12, nil)).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.8)) }
                }
                .environment(\.layoutDirection, .leftToRight)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.black.opacity(0.3)))
        .frame(maxWidth: layout.size.width - 40)
        .position(x: layout.size.width / 2, y: layout.deck.glass.midY)
        .accessibilityElement(children: .combine)
    }
}
