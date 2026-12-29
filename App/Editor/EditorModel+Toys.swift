import SwiftUI

/// Игрушки, пары, верхушка: повесить, взять, посадить на макушку
extension EditorModel {
    /// размер нового предмета: игрушки — по ползунку, верхушка — всегда крупная
    func hungWidth(_ e: Catalog.Entry) -> Double { e.isTop ? (e.width ?? 0.17) * DecorScale.big : (e.width ?? 0.15) * scale }

    /// верхушка на макушке: посадка считается от её ширины на ёлке
    private func tipItem(_ e: Catalog.Entry, width w: Double) -> DecorItem {
        let tip = catalog.shape(tree).tip
        return DecorItem(art: e.id, top: true, x: tip.x, y: tip.y - w * TreeShape.sceneAspect * ((e.sit ?? 0.97) - 0.5) + TreeShape.topperSeat, width: w)
    }

    /// взять в руку карточку из рамки: у пары — первую половинку
    func arm() {
        if pair != PairHand() { pair.arm() }
        grabbed = nil
        if !armed { armed = true }
        point(false)
    }

    /// половинка повешена: в руке вторая; обе висят — снова первая (24.12: рука не пустеет). Обычная игрушка остаётся в руке
    private func advance(_ e: Catalog.Entry) {
        point(false)
        guard let n = e.parts?.count else { return }
        withAnimation(.easeOut(duration: 0.2)) { pair.placed(of: n) }
    }

    /// коснулись половинки пары в руке — она и повиснет следующей; уже повешенная половинка не сбрасывает вторую (24.12)
    func choose(_ half: Int) {
        Haptics.tap()
        // прежний пунктир гаснет: следующее касание ёлки сразу вешает
        withAnimation(.easeOut(duration: 0.15)) { pair.choose(half); armed = true; selected = nil }
    }

    /// 24.12 (владелец): касание ёлки ничего не повесило. Половинка пары остаётся в руке; 2 промаха подряд — стрелка к паре
    func missed() {
        guard focused?.parts != nil else { return }
        if pair.missed() { point(true) }
    }

    /// маленькая стрелка к паре вверху справа: гаснет сама через 3 секунды или при успешной постановке
    func point(_ on: Bool) {
        pointTask?.cancel()
        if pointPair != on { withAnimation(.easeOut(duration: 0.25)) { pointPair = on } }
        guard on else { return }
        pointTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.4)) { self?.pointPair = false } }
        }
    }

    /// вещь отпустили на месте украшения «в руке»: новая возвращается в руку, висевшая — туда, где была, верхушка садится на макушку
    func giveBack(_ i: DecorItem, fresh: Int?) {
        if let half = fresh, !i.top {
            selected = nil
            edit { $0.live { $0.remove(i.id) } }
            // 24.12: взятая половинка снова в руке — ничего не потрачено
            if let e = focused, e.parts != nil {
                if let g = grabbed { pair.drop(back: g) }
                choose(half)
            }
            grabbed = nil
            return
        }
        // висевшая осталась как была: шаг «назад» не нужен
        if fresh == nil { selected = nil }
        var to = (x: i.x, y: i.y)
        if fresh != nil, let e = catalog.hanging(i.art, tree: tree) { let t = tipItem(e, width: i.width); to = (t.x, t.y) }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { edit { $0.live { $0.update(i.id) { $0.x = to.x; $0.y = to.y } } } }
    }

    private func piece(_ e: Catalog.Entry) -> String { e.pieces[min(part, e.pieces.count - 1)] }

    private func put(_ item: DecorItem, _ e: Catalog.Entry) {
        var done = false
        withAnimation(.spring(response: 0.36, dampingFraction: 0.72)) {
            done = edit { $0.apply { if item.top { $0.setTopper(item) } else { $0.items.append(item) } } }
        }
        Haptics.land()
        if done { changed() }
        advance(e)
    }

    /// коснулись места на экране — украшение из руки повисло там; верхушка садится на макушку
    func place(_ e: Catalog.Entry, x: Double, y: Double) {
        guard armed else { return }
        guard e.isTop || !state.isFull else { flash(L("tree.full")); return }
        put(e.isTop ? tipItem(e, width: hungWidth(e)) : DecorItem(art: piece(e), x: x, y: y, width: hungWidth(e)).clamped(), e)
    }

    // р7 (владелец, сборка 50): «само на свободную ветку» (прежний hang) убрано совсем — касание карточки только выбирает,
    // вешается только place(…) по касанию ёлки (SceneTouch+Place.tap) или переносом пальцем (grab). Проверка: Tests/TapSelectChecks.swift

    /// взяли украшение из верхней трети экрана и повели на ёлку — новый предмет под пальцем. half — какую половинку пары
    func grab(_ e: Catalog.Entry, half: Int, x: Double, y: Double) -> DecorItem? {
        guard e.isTop || !state.isFull else { flash(L("tree.full")); return nil }
        if !armed { arm() }
        let item = DecorItem(art: piece(e), top: e.isTop, x: x, y: y, width: hungWidth(e)).clamped()
        begin()
        edit { $0.live { if item.top { $0.setTopper(item) } else { $0.items.append(item) } } }
        selected = item.id
        // половинку взяли пальцем: пока её не отпустили, в руке уже следующая; не примут — вернётся (giveBack)
        point(false)
        if let n = e.parts?.count { grabbed = pair.lift(half, of: n) } else { grabbed = nil }
        return item
    }

    /// верхушку поднесли к макушке — садится ровно
    func snapTop(_ id: UUID) {
        guard let i = state.items.first(where: { $0.id == id }), i.top, let e = catalog.hanging(i.art, tree: tree) else { return }
        let t = tipItem(e, width: i.width)
        guard abs(i.x - t.x) < 0.07, abs(i.y - t.y) < 0.05 else { return }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { edit { $0.live { $0.update(id) { $0.x = t.x; $0.y = t.y; $0.angle = 0 } } } }
        Haptics.land()
    }

    // MARK: занятые места (23.12) — та же сетка 48×80, что у «С друзьями»: серое размытие на ёлке и запрет вешать на занятое

    /// клетки висящих игрушек; except — та, что сейчас под пальцем
    func takenToys(except: UUID? = nil) -> FriendsMask { Taken.toys(state.items, except: except) }

    /// клетки гирлянд и мишуры
    func takenLines(except: UUID? = nil) -> FriendsMask {
        Taken.lines(state.strands, band: { s in self.catalog.entry(s.kind, s.art, tree: self.tree).map(FriendsCells.band) }, shape: catalog.shape(tree), except: except)
    }

    /// игрушку шириной width можно повесить сюда (доли сцены): места хватает. except — сама она, если её двигают
    func mayHang(x: Double, y: Double, width: Double, except: UUID? = nil) -> Bool {
        Taken.fits(x: x, y: y, width: width, in: takenToys(except: except))
    }

    /// р7 (п.20): занято под пальцем — ближайшее свободное место рядом (не дальше Taken.pull ширины игрушки), где accept согласен. nil — рядом нет
    func freeNear(x: Double, y: Double, width: Double, except: UUID? = nil, accept: (Double, Double) -> Bool) -> (x: Double, y: Double)? {
        Taken.nearest(x: x, y: y, width: width, in: takenToys(except: except), reach: width * Taken.pull, accept: accept)
    }

    /// место занято: короткая вибрация и та же подсказка, что в «С друзьями»
    func refuseTaken() {
        Haptics.tap()
        flash(L("friends.taken"))
    }
}
