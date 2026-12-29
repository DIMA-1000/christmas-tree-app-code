import SwiftUI

/// Сцена без единой кнопки: ёлка → мишура → гирлянды → игрушки → рисунок.
/// Те же картинки, места и кисти рисует Snapshot, поэтому снимок совпадает с тем, что видно.
/// Каждая вещь сравнивает только свои данные: тащат одну игрушку — остальное не трогается
struct SceneView: View, Equatable {
    let state: SceneState
    let catalog: Catalog
    let width: CGFloat
    /// гирлянды зажжены и мигают
    let lit: Bool
    /// под какую ширину сцены разбирать картинки: крупный показ берёт уже разобранные ёлку и игрушки главного экрана
    var artWidth: CGFloat?
    /// ёлка-фото рисует своё фото с фоном; на главном экране фото лежит позади снега (MainSky) — тогда здесь только украшения
    var photo = true
    /// 23.12: занятые места — серое размытие поверх хвои, под украшениями (только при украшении; в показе и снимке нет)
    var taken: [TakenInput] = []

    static func == (a: SceneView, b: SceneView) -> Bool {
        a.width == b.width && a.lit == b.lit && a.artWidth == b.artWidth && a.photo == b.photo && a.taken == b.taken && a.state == b.state
    }

    var body: some View {
        let tree = catalog.tree(state.tree), art = artWidth ?? width
        ZStack {
            if tree.shape.photo == nil {
                TreePicture(id: state.tree, shape: tree.shape, width: width, artWidth: art).equatable()
            } else if photo {
                TreePhoto(id: state.tree, shape: tree.shape, width: width, artWidth: art).equatable()
            }
            ForEach(taken.indices, id: \.self) { i in FriendsSpotsView(input: taken[i], size: CGSize(width: width, height: width / CGFloat(TreeShape.sceneAspect)), tree: state.tree) }
            StrandsView(strands: state.strands, catalog: catalog, tree: state.tree, width: width, lit: lit, live: false).equatable()
            ForEach(state.items) { i in
                ToyView(item: i, set: tree.set, width: width, artWidth: art).equatable()
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            ScribblesView(scribbles: state.scribbles, width: width, live: false, still: lit).equatable()
        }
        .frame(width: width, height: width / CGFloat(TreeShape.sceneAspect))
    }
}

/// Ёлка-фото вместе с фоном, в координатах сцены шириной width: всё фото и вокруг — мягкое продление его краёв.
/// Выходит за сцену: закрывает весь экран. Края фото тают в продление — шва нет
struct TreePhoto: View, Equatable {
    /// продление краёв маленькое и размытое: разбирается целиком
    static let backPoints: CGFloat = 1024
    let id: String
    let shape: TreeShape
    let width: CGFloat
    let artWidth: CGFloat

    var body: some View {
        let full = width / CGFloat(TreeShape.sceneAspect)
        if let p = shape.photoRect, let b = shape.bleedRect {
            let f = TreeShape.photoFeather
            ZStack(alignment: .topLeading) {
                ArtImage(path: ArtPath.back(id), points: Self.backPoints)
                    .frame(width: b.width * width, height: b.height * full)
                    .offset(x: b.minX * width, y: b.minY * full)
                ArtImage(path: ArtPath.tree(id), points: p.height * full * artWidth / width)
                    .frame(width: p.width * width, height: p.height * full)
                    .mask {
                        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: f.x), .init(color: .black, location: 1 - f.x), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)
                            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: f.y), .init(color: .black, location: 1 - f.y), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    }
                    .offset(x: p.minX * width, y: p.minY * full)
            }
            .frame(width: width, height: full, alignment: .topLeading)
            .allowsHitTesting(false)
        }
    }
}

/// Сама ёлка
private struct TreePicture: View, Equatable {
    let id: String
    let shape: TreeShape
    let width: CGFloat
    let artWidth: CGFloat

    var body: some View {
        let full = CGFloat(1 / TreeShape.sceneAspect), h = CGFloat(shape.height) * full
        ArtImage(path: ArtPath.tree(id), points: h * artWidth)
            .frame(width: CGFloat(shape.width) * width, height: h * width)
            .position(x: CGFloat(shape.cx) * width, y: CGFloat(shape.top + shape.height / 2) * full * width)
    }
}
