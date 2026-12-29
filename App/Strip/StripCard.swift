import SwiftUI

/// Карточка: только тонкий тёмно-бежевый контур, внутри тот же фон, что и везде; украшение почти во весь квадрат
struct StripCard: View, Equatable {
    let path: String
    let side: CGFloat
    let on: Bool
    let kind: DecorKind
    let number: Int
    let count: Int
    /// язык: подпись для VoiceOver
    let lang: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        picture
            // украшение не касается краёв карточки: вокруг ровный воздух
            .padding(back ? 2 : (side * (kind == .garland ? 0.03 : 0.07)).rounded())
            .frame(width: side, height: side)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Theme.beige.opacity(on ? 0 : 0.6), lineWidth: 1))
            .contentShape(shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(back ? L("show.back") : L("kind." + kind.rawValue)) \(number) / \(count)")
            .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    /// карточка фона, а не украшения
    private var back: Bool { path.hasPrefix("show/") }

    static func path(_ id: String, kind: DecorKind, set: String, folder: String?) -> String { folder.map { "\($0)/\(id)" } ?? ArtPath.item(kind, id, set: set) }
    /// какая картинка стоит на карточке; nil — значок «без фона»
    static func art(_ path: String) -> String? { path == "show/" + ShowBack.none ? nil : path.hasPrefix("show/") ? path + "_card" : path }

    @ViewBuilder private var picture: some View {
        if let art = Self.art(path) {
            if back {
                ArtImage(path: art, points: side, fill: true, lane: .strip, stay: true).frame(width: side - 4, height: side - 4).clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            } else {
                ArtImage(path: art, points: side, lane: .strip, stay: true)
            }
        } else {
            // без фона: неяркий перечёркнутый кружок
            Image(systemName: "circle.slash").font(.system(size: side * 0.5, weight: .light)).foregroundStyle(.white.opacity(0.55)).frame(width: side - 4, height: side - 4)
        }
    }
}
