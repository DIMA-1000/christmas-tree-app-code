import SwiftUI

/// Что выбрано в панели «С друзьями»: открытая из 9 кнопок и плитка в рамке у каждой кнопки. Своё у каждого человека, на сервер не уходит
@MainActor
final class FriendsChoice: ObservableObject {
    @Published private(set) var group: DecorGroup = .toy
    @Published private var focus: [DecorGroup: String] = [:]

    /// плитки столбика открытой кнопки: обычные и ретро — на любой ёлке (чужой набор помечен: «toy_12@retro»)
    func cards(_ c: Catalog, tree: String) -> [Catalog.Entry] { c.entries(group.kind, tree: tree, set: group.set) }
    /// плитка в рамке; новая кнопка — с первой плитки
    func focused(_ c: Catalog, tree: String) -> Catalog.Entry? {
        let list = cards(c, tree: tree)
        return list.first { $0.id == focus[group] } ?? list.first
    }
    func open(_ g: DecorGroup) {
        guard g != group else { return }
        withAnimation(.easeInOut(duration: 0.22)) { group = g }
    }
    func setFocus(_ id: String) { if focus[group] != id { focus[group] = id } }
}

/// «С друзьями» (23.12, владелец): та же стеклянная полоса с 9 кнопками, что в одиночном, и столбик 7 плиток справа.
/// р7: квадрата выбранной нет — выделение только в столбике (рамка вдвое толще); на его месте FriendsTally («55/55», «Осталось» и таймер).
/// Без рисовалки, галереи и затвора. Ретро и сердечки без покупки — шторка покупки (BuySheet, без квеста).
/// Куда что вешать, решает FriendsPlay: панель только говорит, что выбрано (`chose`) и что коснулись выбранного ещё раз (`again`).
/// р7: сама панель ничего на ёлку не вешает — место всегда выбирает человек касанием ёлки
struct FriendsControls: View {
    let catalog: Catalog
    /// ёлка комнаты (её набор — для путей картинок)
    let tree: String
    /// весь экран, точки от его верха
    let size: CGSize
    /// столбик плиток справа (FriendsLayout.rail): р7 — поднят до самого верха, низ вровень со столбиком друзей слева
    let rail: ControlsRailLayout
    @ObservedObject var choice: FriendsChoice
    /// выбранное украшение: вид и плитка (у пары — обе половинки в `pieces`, у чужого набора — с пометкой «@retro»)
    let chose: (DecorKind, Catalog.Entry) -> Void
    /// коснулись плитки в рамке или квадрата: выбранное остаётся выбранным, вешается только касанием ёлки (р7)
    let again: (DecorKind, Catalog.Entry) -> Void
    /// у кнопки не осталось выданных украшений — тусклая (по умолчанию все яркие)
    var empty: (DecorGroup) -> Bool = { _ in false }
    @ObservedObject private var shop = Shop.shared
    @ObservedObject private var lang = Lang.shared
    @State private var pay = false
    /// снимок экрана в момент нажатия: виден сквозь широкую стеклянную окантовку шторки
    @State private var shot: UIImage?

    var deck: ControlsLayout { ControlsLayout(size: size, solo: false) }
    var body: some View {
        let lo = deck, rl = rail, set = catalog.tree(tree).set, g = choice.group
        let cards = choice.cards(catalog, tree: tree), picked = choice.focused(catalog, tree: tree)
        ZStack(alignment: .topLeading) {
            DecorStrip(key: "\(tree)\(g.rawValue)", kind: g.kind, set: set, cards: cards, focused: picked?.id,
                       card: rl.card, gap: rl.gap, visible: ControlsRailLayout.visible, row: ControlsRailLayout.frameRow, auto: false, lang: lang.current.id,
                       focus: { id in choice.setFocus(id); if let e = cards.first(where: { $0.id == id }) { tell(g, e) } },
                       tapped: { e in act(g, e) }, touched: {}, peek: rl.peek, ring: ControlsRailLayout.ring)
                .equatable()
                .frame(width: rl.rail.width, height: rl.rail.height)
                .offset(x: rl.rail.minX, y: rl.rail.minY)
            ControlsDeck(layout: lo, current: g, locked: closed, empty: empty, choose: { open($0) })
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        // р6: розовый замочек — стеклянная шторка около 40% с широкой окантовкой: разовая покупка, 3 ёлки, цена, «Восстановить»
        .sheet(isPresented: $pay) {
            BuySheet { pay = false }
                .bottomSheet([BuySheet.height], under: shot, wide: true) { pay = false }
        }
        // купили: замочки уходят, выбранное открывается; сервер узнаёт о покупке (ретро вешает только купивший)
        .onChange(of: shop.friendsLimited) { _, now in
            guard !now else { return }
            if let e = choice.focused(catalog, tree: tree) { tell(choice.group, e) }
            Task { await FriendsStore.shared.sendBuy() }
        }
    }

    /// без покупки ретро и сердечки закрыты (и старым пользователям — «С друзьями» только покупка)
    /// р7: замочек и шторка — та же проверка, что у логики (Shop.locked(friends:)): «С друзьями» открывает только покупка
    private func closed(_ g: DecorGroup) -> Bool { g.locked && shop.locked(friends: true) }

    private func ask() {
        Haptics.tap()
        shot = UnderSheet.take()
        pay = true
    }

    private func open(_ g: DecorGroup) {
        choice.open(g)
        if closed(g) { ask(); return }
        if let e = choice.focused(catalog, tree: tree) { chose(g.kind, e) }
    }

    /// лента встала на плитку: закрытое не выбирается
    private func tell(_ g: DecorGroup, _ e: Catalog.Entry) { if !closed(g) { chose(g.kind, e) } }

    private func act(_ g: DecorGroup, _ e: Catalog.Entry) {
        guard !closed(g) else { ask(); return }
        again(g.kind, e)
    }
}
