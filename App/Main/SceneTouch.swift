import SwiftUI

/// Касания сцены. Сам ни на что не подписан: палец ведёт модель, модель двигает ёлку.
/// Коснулись места — украшение из руки повисло там. Коснулись висящего — вокруг пунктир: держишь и двигаешь;
/// через 3 секунды или касанием мимо пунктир исчезает, вещь остаётся на месте.
/// Коснулись просвета между игрушками — там повисла новая.
/// Закрытая особенная ёлка: столбик листается, остальное открывает окно покупки
/// Гирлянда и мишура: палец ведёт линию по ёлке. Мимо ёлки (или резким броском) — свайп вверх и вниз — столбик.
/// Здесь — ход касания; куда встаёт вещь, касание и перелистывание — SceneTouch+Place
struct SceneTouch: View {
    let model: EditorModel
    let flow: MainFlow
    let size: CGSize
    /// правая граница на этой высоте сцены: рядом — лента, под лентой — край сцены. Украшения под карточки не попадают
    let rightLimit: (CGFloat) -> CGFloat
    /// украшение «в руке» в верхней трети (координаты сцены)
    let preview: CGRect
    /// полоса у подставки (координаты сцены): провели вбок — другая ёлка
    let belt: CGRect
    /// место кнопок слева вверху (координаты сцены): промахнулись мимо кнопки — ничего не вешается
    /// р8: места кнопок слева — два столбика («‹» со снегом и сохранить · убрать всё · шаг назад), у каждого свой край
    let keys: [CGRect]
    /// р6: квадрат игрушки (координаты сцены) можно повесить здесь — не под кнопками соседних ёлок и не под стеклом
    var reach: (CGRect) -> Bool = { _ in true }

    enum Act { case none, item(DecorItem), fresh(Catalog.Entry), line(Strand), strand, closed(Catalog.Entry), locked, swipe, belt }

    /// ход одного касания: обычный объект, экран из-за него не перестраивается
    final class Track {
        var act = Act.none
        var started: Date?
        var last: CGSize = .zero
        var path = 0.0
        var moved = false
        /// что было в пунктире до касания
        var before: UUID?
        /// вещь взяли из руки этим касанием: какая половинка
        var half: Int?

        func clear() { act = .none; started = nil; last = .zero; path = 0; moved = false; before = nil; half = nil }
    }

    @GestureState private var dragging = false
    @State var t = Track()

    var body: some View {
        Color.clear.contentShape(Rectangle()).gesture(drag)
            .frame(width: size.width, height: size.height)
            .onChange(of: dragging) { _, on in if !on { finish() } }
            .onDisappear { finish() }
    }

    /// правее этого места ничего не повесить: зелёная и ретро на экране сдвинуты влево, а в показе и в снимке ёлка стоит посередине — вещь ушла бы за край
    var side: CGFloat {
        let s = model.catalog.shape(model.tree)
        return min(1, CGFloat(s.cx + s.far * s.width / 0.94)) * size.width
    }

    private func point(_ p: CGPoint) -> LinePoint { LinePoint(x: Double(min(p.x, side - size.width * 0.03) / size.width), y: Double(p.y / size.width)) }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($dragging) { _, s, _ in s = true }
            .onChanged { v in
                if t.started == nil { start(v) }
                t.path += Double(hypot(v.translation.width - t.last.width, v.translation.height - t.last.height))
                t.last = v.translation
                if abs(v.translation.width) + abs(v.translation.height) > 5 { t.moved = true }
                if t.moved { moved(v) }
            }
            .onEnded { v in lifted(v); finish() }
    }

    private func start(_ v: DragGesture.Value) {
        t.clear()
        flow.stopAuto()
        t.started = Date()
        // особенная ёлка без покупки: ничего не берём и не вешаем
        if flow.closed { t.act = belt.contains(v.startLocation) ? .belt : .locked; return }
        t.before = model.selected
        let p = v.startLocation, hangs = model.strip.hangs, s = model.state
        // Под нижними ветками сначала различаем тап и свайп, даже если край уже
        // повешенной игрушки свешивается сюда. На самих ветках её по-прежнему можно выбрать.
        if belt.contains(p) { t.act = .belt; return }
        // вещь в пунктире двигается в любом режиме; остальные игрушки — когда открыт их столбик
        // широкая зона вещи в пунктире не закрывает украшение «в руке»
        let wide = preview.contains(p) ? nil : t.before
        // коснулись украшения «в руке» — соседняя игрушка с ёлки касание не перехватывает
        let hand = hangs && model.focused != nil && preview.contains(p)
        let near = s.items.filter { i in (hangs || i.id == t.before) && (!hand || preview.contains(CGPoint(x: CGFloat(i.x) * size.width, y: CGFloat(i.y) * size.height))) }
        if let id = HitTest.item(at: p, in: near, size: size, selected: wide), let i = s.items.first(where: { $0.id == id }) {
            t.act = .item(i); model.select(id); Breeze.shared.nudge.send(id); return
        }
        if let l = s.strands.first(where: { $0.id == t.before }), HitTest.strand(at: p, in: [l], width: size.width, shape: model.catalog.shape(model.tree)) != nil { t.act = .line(l); model.select(l.id); return }
        // у кнопок слева не вешаем; пунктир погасить и столбик листнуть можно
        if keys.contains(where: { $0.contains(p) }) { t.act = .swipe; return }
        free(v)
    }

    /// мимо висящих вещей: украшение «в руке», новая гирлянда или столбик
    private func free(_ v: DragGesture.Value) {
        if flow.closed { t.act = .locked; return }
        let p = v.startLocation, hangs = model.strip.hangs
        guard let e = model.focused else { t.act = .swipe; return }
        if hangs, preview.insetBy(dx: -8, dy: -8).contains(p) { t.act = .fresh(e); return }
        if !hangs, !preview.contains(p), model.catalog.shape(model.tree).contains(x: Double(p.x / size.width), y: Double(p.y / size.height)) {
            // закрытая гирлянда: окно — когда палец поднимут; листать столбик и трогать свои линии можно
            guard flow.isOpen(e) else { t.act = .closed(e); return }
            t.act = .strand
            model.strandBegin(point(p), e)
            return
        }
        t.act = .swipe
    }

    private func moved(_ v: DragGesture.Value) {
        let dx = Double(v.translation.width / size.width), dy = Double(v.translation.height)
        // от подставки повели не вбок — дальше как везде
        if case .belt = t.act, abs(v.translation.height) > 10, abs(v.translation.height) > abs(v.translation.width) { free(v) }
        switch t.act {
        case .strand: model.strandMove(point(v.location))
        case .fresh(let e):
            // палец чуть дрогнул — это ещё касание
            guard hypot(v.translation.width, v.translation.height) > 16 || !preview.insetBy(dx: -8, dy: -8).contains(v.location) else { break }
            // повели украшение из верхнего угла — под пальцем новое
            let half = v.startLocation.y > preview.midY ? 1 : 0
            if flow.allow(e), let i = model.grab(e, half: half, x: Double(v.startLocation.x / size.width), y: Double(v.startLocation.y / size.height)) {
                t.half = half; t.act = .item(i); carry(i, dx, dy)
            } else { t.act = .none }
        case .item(let i): carry(i, dx, dy)
        case .line(let s):
            if !flow.finger { flow.finger = true }
            model.begin()
            let far = LinePath.unpack(s.path).map(\.x).max() ?? 0
            model.moveStrand(s.id, from: s.path, dx: min(dx, max(0, Double(side / size.width) - 0.03 - far)), dy: dy / Double(size.width))
        case .swipe, .closed, .locked, .belt, .none: break
        }
    }

    private func lifted(_ v: DragGesture.Value) {
        let quick = -(t.started?.timeIntervalSinceNow ?? 0), straight = Double(hypot(v.translation.width, v.translation.height))
        // быстрый бросок вверх или вниз листает столбик; быстрая линия вбок остаётся линией
        let flick = Flick.isFlick(seconds: quick, drawn: t.path, straight: straight) && abs(v.translation.height) > abs(v.translation.width) * 1.15
        if case .belt = t.act, !t.moved, abs(v.translation.width) + abs(v.translation.height) <= 5 {
            // Короткое касание в нижней полосе украшает, но никогда не меняет ёлку.
            if flow.closed {
                if TreeFit.bottomTap(v.location, shape: model.catalog.shape(model.tree), in: CGRect(origin: .zero, size: size)) != nil { flow.askTrees() }
            } else { tap(v.location) }
            t.act = .none
        }
        switch t.act {
        case .strand:
            model.strandEnd(keep: t.moved && !flick)
            if !t.moved { tap(v.location) } else if flick { swipe(v) }
        case .closed(let e):
            if t.moved, flick { swipe(v) } else if !t.moved, t.before != nil || HitTest.strand(at: v.location, in: model.state.strands, width: size.width, shape: model.catalog.shape(model.tree)) != nil { tap(v.location) } else { _ = flow.allow(e) }
        case .locked: if !t.moved || decorates(v.startLocation, flick) { flow.askTrees() } else { swipe(v) }
        case .swipe: if t.moved { swipe(v) } else { tap(v.location) }
        // пара: коснулись половинки — выбрали её; одиночное — тоже только выбрано (р7: само на ветку не вешается, место — касанием ёлки)
        case .fresh(let e): if flow.allow(e) { if e.parts != nil { model.choose(v.startLocation.y > preview.midY ? 1 : 0) } else { flow.hold(e) } }
        case .item(let i):
            if t.moved, onHand(i.id) { model.giveBack(i, fresh: t.half) } else if t.moved { if !refuseDrop(i) { model.snapTop(i.id) } } else { retap(v.startLocation, i.id) }
        case .belt: turnTree(v)
        case .line, .none: break
        }
    }

    /// палец убран или жест прервала система (звонок, второй палец)
    private func finish() {
        guard t.started != nil else { return }
        if case .strand = t.act { model.strandEnd(keep: t.moved) }
        // жест прервали, пока новая вещь ещё лежала на руке
        if case .item(let i) = t.act, let h = t.half, onHand(i.id) { model.giveBack(i, fresh: h) }
        model.end()
        model.keepFrame()
        t.clear()
        if flow.finger { flow.finger = false }
    }
}
