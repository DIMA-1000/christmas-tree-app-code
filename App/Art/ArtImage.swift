import SwiftUI

/// Картинка из Res: размер — по месту на экране, загрузка в фоне. Ушла с экрана — отпускает память
struct ArtImage: View {
    let path: String
    /// большая сторона на экране в точках
    let points: CGFloat
    var fill = false
    var lane: ArtLane = .scene
    /// кнопки: пока грузится новая картинка, стоит прежняя — кнопка не мигает
    var hold = false
    /// со своей тенью: картинка занимает место больше в Lift.scale раз
    var lift = false
    /// карточка ленты: картинку не отпускает, пока сама жива
    var stay = false

    @Environment(\.displayScale) private var scale
    @State private var loaded: (key: String, image: UIImage)?

    private var side: Int { ArtStore.step(points * scale) }
    private var key: String { ArtStore.key(path, side, lift: lift) }

    private var image: UIImage? {
        if let l = loaded, l.key == key { return l.image }
        return ArtStore.shared.cached(path, side: side, lift: lift) ?? (hold ? loaded?.image : nil)
    }

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().interpolation(.high)
                    .aspectRatio(contentMode: fill ? .fill : .fit)
            } else {
                Color.clear
            }
        }
        .task(id: key) {
            let k = key, p = path
            if loaded?.key == k { return }
            // уже разобрана (та же игрушка висит рядом) — без очереди
            if let img = ArtStore.shared.cached(p, side: side, lift: lift) { loaded = (k, img); return }
            if let img = await lane.load(p, side: side, lift: lift), !Task.isCancelled { loaded = (k, img) }
        }
        .onDisappear { if !stay { loaded = nil } }
    }
}
