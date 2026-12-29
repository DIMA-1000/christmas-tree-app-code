import SwiftUI

/// Палец: игрушка — ровно под пальцем (23.12: прежде несли на 46+ pt выше пальца, и она вставала выше касания), отпускают на ёлке;
/// гирлянду и мишуру ведут линией прямо под пальцем, верхушка садится на макушку по касанию ёлки.
/// р7: касание плитки/карточки только выбирает — ничего не вешается само (askPlace).
/// Все точки — экрана (пространство «friends»), место ёлки — frame
extension FriendsPlay {
    /// Центр украшения (доли сцены) должен быть в открытом месте; края картинки не мешают кнопкам.
    /// Серым не рисуется: не занято, а недоступно
    func reachable(x: Double, y: Double, width: Double) -> Bool { Self.reachable(x: x, y: y, width: width, frame: frame, shut: shut) }

    /// то же без самой игры — для расчёта в фоне (FriendsPlay+Full)
    nonisolated static func reachable(x: Double, y: Double, width: Double, frame: CGRect, shut: [CGRect]) -> Bool {
        FriendsFit.reachable(x: x, y: y, frame: frame, shut: shut)
    }

    /// точка экрана → доли сцены (x — ширины, y — высоты)
    func unit(_ p: CGPoint) -> (x: Double, y: Double) { FriendsLayout.unit(p, in: frame) }

    /// Допуск на нижние ветки: 12 pt в долях конкретной сцены.
    private var bottomTolerance: Double { Double(FriendsFit.bottomTouchPoints / max(1, frame.height)) }

    /// точка экрана → точка линии (обе оси в ширинах сцены)
    func linePoint(_ p: CGPoint) -> LinePoint {
        let w = max(1, frame.width)
        return LinePoint(x: min(0.98, max(0.02, Double((p.x - frame.minX) / w))), y: Double((p.y - frame.minY) / w))
    }

    // MARK: начало касания

    /// палец потянул карточку из полосы вверх
    func grab(_ uid: String, at p: CGPoint) {
        guard decorating, carrying == nil, live.strand == nil, let piece = hand.first(where: { $0.uid == uid }) else { return }
        if picked != uid { picked = uid; hintOnce() }
        // линию ведут по самой ёлке, верхушка садится касанием ёлки (р7: сама не садится): карточка только выбрана
        guard piece.kind.hangs, !piece.top else { Haptics.tap(); return }
        startCarry(piece, at: p)
    }

    /// палец лёг на ёлку
    func treeDown(_ p: CGPoint) {
        guard decorating, carrying == nil, live.strand == nil, let piece = pickedPiece else { return }
        if piece.top { crown(piece); return }
        if piece.kind.hangs { startCarry(piece, at: p); return }
        lineBegin(piece, at: p)
    }

    func touchMove(_ p: CGPoint) {
        if carrying != nil { carryTo(p) } else if live.strand != nil { lineMove(p) }
    }

    func touchUp(_ p: CGPoint) {
        if carrying != nil { drop(p) } else if live.strand != nil { lineEnd() }
    }

    /// касание прервано или экран закрыт: несомое — обратно в полосу, недоведённая линия пропадает
    func stopTouch() {
        if let i = carry.item { flyBack(i) }
        carry.item = nil
        carrying = nil
        if live.strand != nil { live.strand = nil }
        live.raw = []
        setDrawing(false)
    }

    // MARK: игрушка

    private func startCarry(_ piece: FriendsPiece, at p: CGPoint) {
        guard let e = entry(piece), let fit else { return }
        let w = fit.width(e)
        carrying = piece.uid
        carry.item = DecorItem(id: FriendsScene.id(piece.uid), art: piece.art, x: 0.5, y: 0.5, width: w)
        Haptics.tap()
        carryTo(p)
    }

    private func carryTo(_ p: CGPoint) {
        guard var i = carry.item, let fit else { return }
        let u = unit(p)
        i.x = u.x; i.y = u.y
        carry.item = i
        // р7: рядом со свободным местом тоже «можно» — при отпускании игрушка мягко встанет туда (drop)
        let w = i.width
        let ok = !shut.contains(where: { $0.contains(p) }) && (fit.spot(x: u.x, y: u.y, width: w, bottomTolerance: bottomTolerance).map { q in
            reachable(x: q.x, y: q.y, width: w) && freeNear(q, width: w, fit: fit) != nil
        } ?? false)
        if carry.ok != ok { carry.ok = ok }
    }

    private func drop(_ p: CGPoint) {
        guard let uid = carrying, var i = carry.item, let fit, let piece = hand.first(where: { $0.uid == uid }) else { stopTouch(); return }
        let u = unit(p)
        carrying = nil
        carry.item = nil
        carry.ok = true
        // Под настоящей кнопкой — не вешать; мимо ёлки — тихо обратно.
        guard !shut.contains(where: { $0.contains(p) }) else { flyBack(i); Haptics.tap(); return }
        guard let q = fit.spot(x: u.x, y: u.y, width: i.width, bottomTolerance: bottomTolerance) else { i.x = u.x; i.y = u.y; flyBack(i); return }
        i.x = q.x; i.y = q.y
        // под кнопками и плитками — обратно в квадрат выбранной, короткая вибрация
        guard reachable(x: q.x, y: q.y, width: i.width) else { flyBack(i); Haptics.tap(); return }
        // занято: р7 (п.20) — мягко к ближайшему свободному месту рядом (на ветках и не под кнопками); нет такого — обратно
        let w = i.width
        guard let f = freeNear(q, width: w, fit: fit) else { flyBack(i); refuse(); return }
        i.x = f.x; i.y = f.y
        hang(FriendsScene.placement(piece, item: i))
    }

    /// р7 (п.20): свободное место для игрушки шириной w у точки q (доли сцены) — она сама или ближайшее рядом (Taken.pull):
    /// на ветках (FriendsFit.spot её не двигает) и не под столбиками и плитками. nil — рядом всё занято
    func freeNear(_ q: UnitPoint2, width w: Double, fit: FriendsFit) -> (x: Double, y: Double)? {
        Taken.nearest(x: q.x, y: q.y, width: w, in: busyToys, hard: hard, reach: w * Taken.pull) { [self] x, y in
            guard let s = fit.spot(x: x, y: y, width: w), abs(s.x - x) < 1e-6, abs(s.y - y) < 1e-6 else { return false }
            return reachable(x: x, y: y, width: w)
        }
    }

    /// верхушка: одна на ёлку, садится на макушку сама; занятость проверяет только сервер
    func crown(_ piece: FriendsPiece) {
        guard let e = entry(piece), let fit else { return }
        let c = fit.crown(e)
        let i = DecorItem(id: FriendsScene.id(piece.uid), art: piece.art, top: true, x: c.x, y: c.y, width: c.width)
        hang(FriendsScene.placement(piece, item: i))
    }

    /// р7 (владелец, сборка 50): коснулись плитки в рамке, квадрата над сердечками или выбранной карточки ещё раз — ничего не вешается
    /// (раньше выбранное само вставало на свободное место, ретро-мишура «наносилась сама»). Только подсказка, как повесить: место выбирает человек
    func askPlace() {
        guard decorating, carrying == nil, live.strand == nil, let p = pickedPiece else { return }
        Haptics.tap()
        say(L(p.kind.hangs ? "friends.hint.toy" : "friends.hint.line"), for: 3.2)
    }

    // MARK: гирлянда и мишура

    private func lineBegin(_ piece: FriendsPiece, at p: CGPoint) {
        let u = unit(p)
        guard let e = entry(piece), let s = state, catalog.shape(s.tree).contains(x: u.x, y: u.y) else { return }
        let q = linePoint(p), band = FriendsCells.band(e)
        // р10: на сером чужом месте линию не начать
        guard hard.isEmpty || hard.hits(FriendsCells.line(LinePath.pack([q]), thick: band.thick, drop: band.drop)) == 0 else { refuse(); return }
        carrying = nil
        live.raw = [q]; live.drawn = 0
        live.strand = Strand(id: FriendsScene.id(piece.uid), kind: piece.kind, art: piece.art, path: LinePath.pack(live.raw))
        setDrawing(true)
    }

    private func lineMove(_ p: CGPoint) {
        guard var s = live.strand, let last = live.raw.last, let e = catalog.entry(s.kind, s.art, tree: state?.tree ?? ""), let fit else { return }
        let q = linePoint(p), limit = fit.limit(e, kind: s.kind)
        guard last.distance(q) > 0.006, live.drawn < limit else { return }
        // р10: на серое чужое место линия не идёт — стоит у края серого, пока палец не уведёт её мимо
        guard hard.isEmpty || hard.hits(FriendsCells.line(LinePath.pack([last, q]), thick: FriendsCells.band(e).thick, drop: FriendsCells.band(e).drop)) == 0 else { return }
        live.drawn += last.distance(q)
        live.raw.append(q)
        if live.drawn >= limit { Haptics.land() }
        s.path = LinePath.pack(LinePath.simplify(LinePath.clipped(live.raw, to: limit), eps: 0.003))
        live.strand = s
    }

    private func lineEnd() {
        defer { live.strand = nil; live.raw = []; setDrawing(false) }
        guard let s = live.strand, let e = catalog.entry(s.kind, s.art, tree: state?.tree ?? ""), let fit,
              let piece = hand.first(where: { FriendsScene.id($0.uid) == s.id }), LinePath.length(live.raw) > 0.05 else { return }
        // р8 (владелец 24.12): линия вдвое длиннее — точек пути не больше, чем примет сервер
        let raw = LinePath.capped(LinePath.finished(live.raw, limit: fit.limit(e, kind: s.kind)), most: FriendsFit.mostPath), band = FriendsCells.band(e), shape = catalog.shape(state?.tree ?? "")
        // задела чужую линию чуть-чуть — р7 (п.20): мягко сдвигается к свободному месту рядом.
        // р8: место — там, где линия ляжет на ветки (волной, вертикальная мишура — ярусами); точки сервер хранит как провёл палец
        // р10: не легла и рядом — линия кончается у серого чужого места (самое длинное начало, что ложится); и его нет — «место занято»
        guard let path = Taken.nudge(path: raw, band: band, in: busyLines, hard: hard, reach: band.thick * Taken.linePull, kind: s.kind, shape: shape)
                ?? Taken.cut(path: raw, band: band, in: busyLines, hard: hard, least: 0.05, kind: s.kind, shape: shape) else { refuse(); return }
        hang(FriendsScene.placement(piece, path: path, band: band, shape: shape))
    }

    // MARK: повесить

    /// видно сразу; сервер узнаёт следом (FriendsPlay+Send)
    private func hang(_ p: FriendsPlacement) {
        Haptics.land()
        if free {
            // свободный выбор: та же карточка остаётся выбранной, у неё новый uid
            let next = palette.renew(p.uid)
            if picked == p.uid { picked = next }
        } else {
            // следующее по полосе — пока повешенное ещё в ней
            pickNext(after: p.uid)
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            outbox.add(p)
            keep()
            rebuild()
        }
        pump()
    }

    /// место занято: короткая вибрация и подсказка
    func refuse() {
        Haptics.tap()
        say(L("friends.taken"))
    }

    /// игрушка плавно улетает обратно к полосе
    func flyBack(_ i: DecorItem) {
        guard frame.width > 0 else { return }
        // р7: та же карточка (свободный выбор — тот же uid) могла ещё лететь от прошлого раза: два одинаковых id в ForEach слоя игрушек недопустимы
        carry.flying.removeAll { $0.id == i.id }
        carry.flying.append(i)
        let home = unit(stripPoint)
        withAnimation(.easeInOut(duration: 0.38)) {
            if let n = carry.flying.firstIndex(where: { $0.id == i.id }) {
                carry.flying[n].x = home.x; carry.flying[n].y = home.y; carry.flying[n].width = i.width * 0.7
            }
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 420_000_000)
            withAnimation(.easeOut(duration: 0.15)) { self?.carry.flying.removeAll { $0.id == i.id } }
        }
    }
}
