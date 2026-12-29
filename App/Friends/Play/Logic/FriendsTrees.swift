import Foundation

/// р6 (владелец 23.12): ёлка «С друзьями» выбирается один раз — при создании, потом одна для всех и не меняется (сервер с x-v: 2 тоже не даёт).
/// Купил разовую покупку — страница «Выберите ёлку» (зелёная, белая, розовая, ретро-зелёная); не купил — сразу зелёная.
/// Ёлка-фото Pink Snow (розовая с бантом) «С друзьями» пока не украшается: её нет на сервере и в ролике (Catalog.together)
enum FriendsTrees {
    /// зелёная — всем без покупки
    static let basic = "modern"
    /// порядок на странице выбора: зелёная, белая, розовая, розовая с бантом; остальные ёлки «С друзьями» — следом
    static let order = ["modern", "white", "candy", "pinksnow", "retro"]

    /// что можно выбрать при создании. Без покупки — только зелёная
    static func offer(_ c: Catalog, paid: Bool) -> [String] {
        guard paid else { return [basic] }
        let ok = c.trees.filter { Catalog.together($0) }.map(\.id)
        return order.filter(ok.contains) + ok.filter { !order.contains($0) }
    }

    /// ёлку создаём такую: выбранная, если она есть в списке, иначе зелёная
    static func create(_ picked: String?, _ c: Catalog, paid: Bool) -> String {
        guard let picked, offer(c, paid: paid).contains(picked) else { return basic }
        return picked
    }

    /// после создания ёлку не меняют: переключать не на что
    static func choices(_ s: FriendsState, _ c: Catalog, paid: Bool) -> [String] { [] }

    /// следующая по кругу — больше не бывает (кнопка смены ёлки убрана)
    static func next(_ s: FriendsState, _ c: Catalog, paid: Bool) -> String? { nil }
}
