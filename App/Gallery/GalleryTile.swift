import SwiftUI

/// Плитка со снимком. Перерисовывается, только если сменились фото, сердечко или размер; ушла с экрана — картинку отпускает ArtImage
struct GalleryTile: View, Equatable {
    let photo: GalleryList.Photo
    let path: String
    let size: CGSize
    let open: () -> Void
    let star: () -> Void

    nonisolated static func == (a: GalleryTile, b: GalleryTile) -> Bool { a.photo == b.photo && a.path == b.path && a.size == b.size }

    /// чуть меньше высоты: на iPhone 17 (513 точек) хватает ступени 512 — вчетверо легче, чем 1024, на глаз то же
    static func points(_ height: CGFloat) -> CGFloat { height * 0.98 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        // ёлка видна целиком, своё фото заполняет плитку
        ArtImage(path: path, points: Self.points(size.height), fill: !photo.isTree, lane: .strip)
            .frame(width: size.width, height: size.height)
            .background(Color(hex: 0x1E1B22))
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.18), lineWidth: 1))
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { star() }
            .onTapGesture { Haptics.tap(); open() }
            .overlay(alignment: .topTrailing) { StarButton(on: photo.star, size: 15, side: 44, action: star) }
            .accessibilityElement(children: .combine)
            .accessibilityAction { open() }
            .accessibilityAction(named: L("gallery.star")) { star() }
            .accessibilityLabel(L("gallery.photo")).accessibilityAddTraits(.isButton).accessibilityIdentifier("gallery.photo")
    }
}
