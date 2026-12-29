import SwiftUI

extension DecorGroup {
    /// подпись для VoiceOver: «Игрушки», «Ретро · Игрушки»
    var label: String { isRetro ? "\(L("controls.retro")) · \(L("kind." + kind.rawValue))" : L("kind." + kind.rawValue) }
}

extension Catalog {
    func entries(_ g: DecorGroup, tree id: String) -> [Entry] { entries(g.kind, tree: id, set: g.set) }
}

extension EditorModel {
    /// набор столбика, если он не ёлкин; nil — свой набор ёлки
    var away: String? { strip == .heart ? nil : shelf.flatMap { $0 == catalog.tree(tree).set ? nil : $0 } }
    /// карточки столбика справа
    var cards: [Catalog.Entry] { catalog.entries(strip, tree: tree, set: away) }
    /// какая из 9 кнопок сейчас открыта
    var group: DecorGroup { DecorGroup.of(kind: strip, set: shelf ?? catalog.tree(tree).set) }

    /// коснулись одной из 9 кнопок: столбик справа сразу переходит на её украшения
    func openGroup(_ g: DecorGroup) {
        guard g != group else { return }
        withAnimation(.easeInOut(duration: 0.22)) {
            strip = g.kind
            if let s = g.set { shelf = s }
            selected = nil
        }
        arm()
    }
}
