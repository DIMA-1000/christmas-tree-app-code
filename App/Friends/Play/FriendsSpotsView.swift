import SwiftUI
import UIKit

/// Занятые места — мягкое серое размытие (оба режима). Одна маленькая картинка на маску: считается в фоне только при новой маске
/// или другой вещи в руке, на экране её растягивает видеокарта — дальше она ничего не стоит
struct FriendsSpotsView: View {
    let input: TakenInput
    let size: CGSize
    /// р10: светлая ёлка (FriendsSpots.lightTrees) — серое «С друзьями» темнее, иначе сливается с хвоей
    var lightTree = false
    @State private var image: UIImage?

    /// сама маска (чужие места в финале и ролике); dark — тон «С друзьями», чуть темнее
    init(mask: FriendsMask, strength: Double, dark: Bool = false, size: CGSize, tree: String? = nil) {
        input = TakenInput(mask: mask, strength: strength, dark: dark)
        self.size = size
        lightTree = tree.map(FriendsSpots.lightTrees.contains) ?? false
    }

    /// куда новую вещь не повесить: input.size — её ширина или толщина линии
    init(input: TakenInput, size: CGSize, tree: String? = nil) {
        self.input = input
        self.size = size
        lightTree = tree.map(FriendsSpots.lightTrees.contains) ?? false
    }

    var body: some View {
        ZStack {
            if let image { Image(uiImage: image).resizable().interpolation(.high) }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false).accessibilityHidden(true)
        .task(id: Key(input: input, lightTree: lightTree)) {
            let i = input, light = lightTree
            let img = await Task.detached(priority: .utility) { FriendsSpots.picture(i.cells, strength: i.strength, dark: i.dark, lightTree: light) }.value
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.2)) { image = img } }
        }
    }
}

private extension FriendsSpotsView {
    /// картинка пересчитывается и при смене ёлки (светлая/тёмная)
    struct Key: Equatable { let input: TakenInput; let lightTree: Bool }
}

extension FriendsSpots {
    /// картинка пятен (FriendsSpots.pixels); пустая маска — nil
    static func picture(_ m: FriendsMask, strength: Double, dark: Bool = false, lightTree: Bool = false) -> UIImage? {
        guard let p = pixels(m, strength: strength, dark: dark, lightTree: lightTree), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var px = p.rgba
        let made: CGImage? = px.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: p.width, height: p.height, bitsPerComponent: 8, bytesPerRow: p.width * 4, space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
        }
        return made.map { UIImage(cgImage: $0) }
    }
}
