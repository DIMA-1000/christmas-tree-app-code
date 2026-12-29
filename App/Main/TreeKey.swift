import SwiftUI

/// Кнопка соседней ёлки под ёлкой: стрелка и картинка следующей ёлки. Крупная, нарисованная целиком, непрозрачная и никогда не бледнеет (владелец 23.12).
/// Зона касания больше самой кнопки. Замочек особенной ёлки висит на ней самой (TreeLock), здесь он закрывал бы картинку
struct TreeKey: View {
    let tree: String
    /// ёлка-фото: на кнопке маленькое фото
    var photo = false
    let right: Bool
    let locked: Bool
    let layout: DecorLayout
    let action: () -> Void

    var body: some View {
        let h = layout.treeKey.height, art = h * 0.84
        Button(action: action) {
            HStack(spacing: 6) {
                if !right { arrow("chevron.left") }
                TreeThumb(id: tree, photo: photo, width: art * 2 / 3, height: art, hold: true)
                if right { arrow("chevron.right") }
            }
            .frame(width: layout.treeKey.width, height: h)
            .background(TreeKeyFace(radius: h * 0.3))
            .padding(.horizontal, layout.margin)
            .frame(width: layout.treeZone.width, height: layout.treeZone.height, alignment: right ? .trailing : .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(L(right ? "tree.next" : "tree.prev") + (locked ? ", " + L("tree.locked") : ""))
        .accessibilityIdentifier(right ? "key.tree" : "key.tree.prev")
    }

    private func arrow(_ s: String) -> some View {
        Image(systemName: s).font(.system(size: layout.small ? 15 : 17, weight: .bold)).foregroundStyle(.white)
            .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
    }
}

/// Лицо кнопки ёлки: тёмная сливовая плашка со светлым верхом и тонкой золотистой каймой — как нарисованная, сквозь неё ничего не видно
struct TreeKeyFace: View {
    let radius: CGFloat
    var on = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous), inner = RoundedRectangle(cornerRadius: max(0, radius - 1.5), style: .continuous)
        shape.fill(LinearGradient(colors: [Color(hex: 0x4A3F5A), Color(hex: 0x2A2333), Color(hex: 0x1D1824)], startPoint: .top, endPoint: .bottom))
            .overlay(inner.strokeBorder(LinearGradient(colors: [.white.opacity(0.32), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 1).padding(1.5))
            .overlay(shape.strokeBorder(on ? Theme.pink : Theme.beige.opacity(0.75), lineWidth: on ? 2.5 : 1.2))
            .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
    }
}

/// Картинка ёлки на кнопках и в окне покупки. Ёлка-фото — маленькое фото со скруглёнными углами
struct TreeThumb: View {
    let id: String
    let photo: Bool
    let width: CGFloat
    let height: CGFloat
    var hold = false

    var body: some View {
        if photo {
            ArtImage(path: ArtPath.tree(id), points: height, fill: true, lane: .strip, hold: hold)
                .frame(width: min(width, height * 0.6), height: height)
                .clipShape(RoundedRectangle(cornerRadius: height * 0.14, style: .continuous))
                .frame(width: width, height: height)
        } else {
            ArtImage(path: ArtPath.tree(id), points: height, lane: .strip, hold: hold).frame(width: width, height: height)
        }
    }
}
