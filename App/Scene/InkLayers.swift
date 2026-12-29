import SwiftUI

/// Рисунок поверх ёлки. Готовые линии лежат пачками по нескольку штук: добавили или стёрли одну — перерисовалась её пачка.
/// Линия под пальцем — отдельный холст (его ставит рисовалка)
struct ScribblesView: View, Equatable {
    let scribbles: [Scribble]
    let width: CGFloat
    /// линию ещё ведёт палец: холст растёт крупными шагами
    var live = true
    /// рисунок уже не меняется (показ): хватает одного холста
    var still = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            if width > 0, !scribbles.isEmpty {
                ForEach(packs) { p in InkLayer(list: p.list, width: width, live: live).equatable().transition(.identity) }
            }
        }
        .frame(width: width, height: width / CGFloat(TreeShape.sceneAspect), alignment: .topLeading)
        .transaction { $0.animation = nil }
        .allowsHitTesting(false)
    }

    private struct Pack: Identifiable { let id: UUID; let list: [Scribble] }

    private var packs: [Pack] {
        (live || still ? [scribbles] : InkPack.split(scribbles)).compactMap { l in l.first.map { Pack(id: $0.id, list: l) } }
    }
}

/// Холст одной пачки, обрезанный по её рамке
private struct InkLayer: View, Equatable {
    let list: [Scribble]
    let width: CGFloat
    let live: Bool
    @Environment(\.displayScale) private var scale

    static func == (a: InkLayer, b: InkLayer) -> Bool { a.width == b.width && a.live == b.live && a.list == b.list }

    var body: some View {
        let pixels = width * scale
        BoxCanvas(box: InkPack.frame(list, width: width, grid: live ? 48 : 1 / scale)) { x in
            for s in list { BrushArt.draw(s, width: width, pixels: pixels, in: x) }
        }
    }
}
