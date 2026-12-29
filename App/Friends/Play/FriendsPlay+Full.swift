import Foundation

/// р7 (п.22): ёлка с друзьями заканчивается при первом из трёх: повешены все 110, места больше нет, прошло 30 минут.
/// 110 и 30 минут считает сервер. «Места нет» видит телефон по общим маскам (у всех одинаковым) и говорит серверу один раз;
/// сервер считает участника закончившим, а когда так у всех — ставит «готово», и финал приходит всем одновременно
extension FriendsPlay {
    func checkFull() {
        // повешенное ещё в пути к серверу — ждём: сервер считает только дошедшее (FULL_SHARE), иначе «рано» и повтора не было бы
        guard decorating, !hand.isEmpty, carrying == nil, live.strand == nil, outbox.list.isEmpty, let s = state, fullSent != s.id, let fit,
              Double(s.hung) >= Double(s.total) * FriendsFit.fullShare else { return }
        let list = roomList(s)
        let toys = busyToys, lines = busyLines, hard = hard, id = s.id, frame = frame, shut = shut
        let reach: @Sendable (Double, Double, Double) -> Bool = { x, y, w in FriendsPlay.reachable(x: x, y: y, width: w, frame: frame, shut: shut) }
        fullTask?.cancel()
        fullTask = Task { [weak self] in
            let none = await Task.detached(priority: .utility) { fit.noRoom(list, toys: toys, lines: lines, hard: hard, reach: frame.width > 0 ? reach : nil) }.value
            guard !Task.isCancelled, none, let self, self.state?.id == id, self.decorating, self.fullSent != id else { return }
            self.fullSent = id
            // не дошло (сеть) — спросим снова при следующем обновлении ёлки
            if await !self.store.full(), self.fullSent == id { self.fullSent = nil }
        }
    }

    /// что ещё можно повесить: свободный выбор — любое украшение этой ёлки, иначе — моя рука
    private func roomList(_ s: FriendsState) -> [(entry: Catalog.Entry, kind: DecorKind)] {
        if free {
            return [DecorKind.toy, .garland, .tinsel].flatMap { k in catalog.entries(k, tree: s.tree).filter { !$0.isTop }.map { (entry: $0, kind: k) } }
        }
        return hand.compactMap { p in entry(p).map { (entry: $0, kind: p.kind) } }
    }
}
