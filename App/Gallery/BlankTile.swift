import SwiftUI

/// Пустая плитка: тонкая рамка и прозрачный плюсик. Касание — камера или фото из телефона
struct BlankTile: View, Equatable {
    let size: CGSize
    let shoot: () -> Void
    let pick: () -> Void

    nonisolated static func == (a: BlankTile, b: BlankTile) -> Bool { a.size == b.size }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Menu {
            Button { shoot() } label: { Label(L("gallery.camera"), systemImage: "camera") }
            Button { pick() } label: { Label(L("free.pick"), systemImage: "photo") }
        } label: {
            Image(systemName: "plus").font(.system(size: 22, weight: .light)).foregroundStyle(.white.opacity(0.5))
                .frame(width: size.width, height: size.height)
                .background(shape.fill(.white.opacity(0.06)))
                .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 1))
                .contentShape(Rectangle())
        }
        .accessibilityLabel(L("gallery.add")).accessibilityIdentifier("gallery.add")
    }
}
