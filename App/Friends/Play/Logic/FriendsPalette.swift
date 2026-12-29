import Foundation

/// 23.12: свободный выбор в «С друзьями» — то, что выбрано в панели (9 кнопок и столбик 7 плиток, FriendsControls).
/// В руке одна карточка: выбранное украшение с uid; повесил — та же карточка с новым uid (у пары — следующая половинка).
/// Сервер списывает один кусок из выданного человеку (счётчик «9/10»).
/// Без покупки — как в одиночном: все обычные украшения открыты (и подарок toy_21), ретро и сердечки — только после покупки
struct FriendsPalette: Equatable {
    struct Slot: Equatable {
        var kind: DecorKind
        var art: String
        var top: Bool
        var uid: String
    }

    private(set) var tree = ""
    private(set) var limited = false
    /// выбранное: вид, половинки (у одинарного — одна), какая сейчас
    private(set) var kind: DecorKind?
    private(set) var parts: [String] = []
    private(set) var top = false
    private(set) var half = 0
    private(set) var slot: Slot?
    /// 24.12: повешенные половинки пары, ещё не принятые сервером: uid → какая половинка. Не примут — она снова в руке (back)
    private(set) var sent: [String: Int] = [:]

    static func uid() -> String { "f-" + UUID().uuidString.lowercased() }

    /// открыто без покупки: обычные — да; ретро (набор retro: ретро-ёлки или с пометкой «@retro») и сердечки — нет
    static func open(_ kind: DecorKind, art: String, tree: String, catalog: Catalog, limited: Bool) -> Bool {
        guard limited else { return true }
        if kind == .heart { return false }
        return (ArtPath.foreign(art) ?? catalog.tree(tree).set) != "retro"
    }

    /// ёлка или покупка поменялись: выбор чужой ёлки сбрасывается (пометки наборов у неё другие), закрытое без покупки — тоже
    mutating func fit(tree: String, limited: Bool, catalog: Catalog) {
        if tree != self.tree { clear() }
        self.tree = tree
        self.limited = limited
        if let k = kind, let a = parts.first, !Self.open(k, art: a, tree: tree, catalog: catalog, limited: limited) { clear() }
    }

    /// выбрали в панели. Закрытое без покупки не берётся (панель его и не даёт). true — выбор поменялся
    @discardableResult mutating func choose(_ kind: DecorKind, _ e: Catalog.Entry, catalog: Catalog) -> Bool {
        let list = e.pieces
        guard !list.isEmpty, list.allSatisfy({ Self.open(kind, art: $0, tree: tree, catalog: catalog, limited: limited) }) else { return false }
        guard kind != self.kind || list != parts else { return false }
        self.kind = kind
        parts = list
        top = e.isTop
        half = 0
        sent = [:]
        slot = Slot(kind: kind, art: list[0], top: e.isTop, uid: Self.uid())
        return true
    }

    /// в руке: выбранная карточка (или ничего)
    var pieces: [FriendsPiece] { slot.map { [FriendsPiece(uid: $0.uid, kind: $0.kind, art: $0.art, top: $0.top, free: true)] } ?? [] }

    /// карточку повесили: на её месте — такая же с новым uid, у пары — следующая половинка. Возвращает новый uid
    @discardableResult mutating func renew(_ uid: String) -> String? {
        guard var s = slot, s.uid == uid else { return nil }
        if parts.count > 1 { sent[uid] = half }
        half = parts.isEmpty ? 0 : (half + 1) % parts.count
        if parts.indices.contains(half) { s.art = parts[half] }
        s.uid = Self.uid()
        slot = s
        return s.uid
    }

    /// 24.12 (владелец: «вторым не туда попал — попытка пропала»): сервер не принял половинку пары (место заняли, выданное кончилось) —
    /// в руке снова она, с новым uid: вторая половинка не теряется. true — рука поменялась
    @discardableResult mutating func back(_ uid: String) -> Bool {
        guard let h = sent.removeValue(forKey: uid), var s = slot, parts.indices.contains(h) else { return false }
        half = h
        s.art = parts[h]
        s.uid = Self.uid()
        slot = s
        return true
    }

    /// сервер принял — помнить больше не нужно
    mutating func settled(_ uid: String) { sent.removeValue(forKey: uid) }

    private mutating func clear() {
        sent = [:]
        kind = nil
        parts = []
        top = false
        half = 0
        slot = nil
    }
}
