import SwiftUI

/// Сердечко «нравится»: контур заметен и на белом, и на тёмном; отмечено — розовое
struct StarMark: View {
    let on: Bool
    let size: CGFloat
    var body: some View {
        ZStack {
            Image(systemName: "heart.fill").foregroundStyle(on ? Theme.pink : .black.opacity(0.22))
            Image(systemName: "heart").foregroundStyle(.white.opacity(on ? 1 : 0.75))
        }
        .font(.system(size: size, weight: .medium))
        .shadow(color: .black.opacity(0.55), radius: 2)
    }
}

/// Сердечко-кнопка: на плитке и на открытом снимке
struct StarButton: View {
    let on: Bool
    let size: CGFloat
    let side: CGFloat
    let action: () -> Void
    var body: some View {
        Button { action() } label: { StarMark(on: on, size: size).frame(width: side, height: side).contentShape(Rectangle()) }
            .buttonStyle(PressStyle())
            .accessibilityLabel(L("gallery.star")).accessibilityAddTraits(on ? .isSelected : [])
    }
}
