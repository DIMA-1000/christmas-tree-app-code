import UIKit

/// Картинки ёлки заранее: сама ёлка, висящие игрушки и ближние карточки столбика.
/// Соседняя ёлка выезжает сразу целиком, а не по частям
@MainActor
final class TreeWarm {
    private struct Art: Hashable { let path: String; let side: Int; let lift: Bool }

    /// ширина сцены и карточки в точках, плотность экрана — их знает главный экран
    var width: CGFloat = 0
    var card: CGFloat = 0
    var scale: CGFloat = 0
    private var ahead: Task<Void, Never>?

    /// те же пути и размеры, что просят TreePicture, ToyView и StripCard
    private func list(_ s: SceneState, _ c: Catalog, strip: DecorKind, focus: String?) -> [Art] {
        guard width > 0, scale > 0 else { return [] }
        let tree = c.tree(s.tree), tall = CGFloat(tree.shape.pictureHeight) * CGFloat(1 / TreeShape.sceneAspect) * width
        var out = [Art(path: ArtPath.tree(s.tree), side: ArtStore.step(tall * scale), lift: false)], seen = Set(out)
        // ёлка-фото: и продление краёв фото (TreePhoto)
        if tree.shape.photo != nil { out.append(Art(path: ArtPath.back(s.tree), side: ArtStore.step(TreePhoto.backPoints * scale), lift: false)); seen.insert(out[1]) }
        // р8: лист передних веточек — поверх мишуры и проводов (StrandArt.Cover): тот же размер, что берёт сама линия
        // (и когда в столбике мишура или гирлянды — первая линия ляжет без задержки на разбор картинки)
        if !s.strands.isEmpty || strip == .tinsel || strip == .garland, let side = StrandArt.Cover.side(tree.shape, pixels: width * scale) {
            let a = Art(path: ArtPath.front(s.tree), side: side, lift: false)
            if seen.insert(a).inserted { out.append(a) }
        }
        for i in s.items {
            let a = Art(path: ArtPath.hanging(i.art, set: tree.set), side: ArtStore.step(CGFloat(i.width) * width * 1.25 * scale), lift: true)
            if seen.insert(a).inserted { out.append(a) }
        }
        let cards = c.entries(strip, tree: s.tree), n = cards.count, mid = cards.firstIndex { $0.id == focus } ?? cards.firstIndex { $0.id == c.first(strip, tree: s.tree)?.id } ?? 0
        if card > 0, n > 0 {
            for d in -3...3 {
                let a = Art(path: ArtPath.item(strip, cards[LoopMath.wrap(mid + d, n)].id, set: tree.set), side: ArtStore.step(card * scale), lift: false)
                if seen.insert(a).inserted { out.append(a) }
            }
        }
        return out
    }

    private static func missing(_ a: [Art]) -> [Art] { a.filter { ArtStore.shared.cached($0.path, side: $0.side, lift: $0.lift) == nil } }

    /// всё уже в памяти — ждать нечего
    func ready(_ s: SceneState, _ c: Catalog, strip: DecorKind, focus: String?) -> Bool { Self.missing(list(s, c, strip: strip, focus: focus)).isEmpty }

    /// разобрать недостающее, но не дольше, чем человек готов ждать: ёлка листается сразу (владелец 23.12), чуть позже догружаются мелочи
    func load(_ s: SceneState, _ c: Catalog, strip: DecorKind, focus: String?) async {
        ahead?.cancel()
        let need = Self.missing(list(s, c, strip: strip, focus: focus)), end = Date().addingTimeInterval(0.35)
        for a in need {
            if Task.isCancelled || Date() > end { return }
            _ = await ArtLane.scene.load(a.path, side: a.side, lift: a.lift)
        }
    }

    /// пока человек смотрит на ёлку, соседние готовятся в фоне
    func next(_ scenes: @escaping @MainActor () -> [(SceneState, String?)], _ c: Catalog, strip: DecorKind) {
        ahead?.cancel()
        ahead = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 900_000_000)
            if Task.isCancelled { return }
            for (s, f) in scenes() {
                guard let self else { return }
                for a in Self.missing(self.list(s, c, strip: strip, focus: f)) {
                    if Task.isCancelled { return }
                    _ = await ArtLane.scene.load(a.path, side: a.side, lift: a.lift)
                }
            }
        }
    }
}
