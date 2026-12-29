import SwiftUI

/// Рамки по кругу, розовая рамка в центре. Палец двигает только карусель, остальная страница не перестраивается
struct StickerCarousel: View {
    @ObservedObject var thumbs: StickerThumbs
    let choose: (Int) -> Void
    @State private var drag: CGFloat = 0
    @State private var steps = 0
    private let side: CGFloat = 76

    private struct Slot: Identifiable {
        /// номер рамки: рамка едет вместе со своей картинкой, а не меняет картинку на месте
        let id: Int
        let k: Int
    }

    var body: some View {
        let n = GlassFrame.all.count, step = side + 14
        let slots = (-3...3).map { Slot(id: LoopMath.wrap(thumbs.sel + $0, n), k: $0) }
        ZStack {
            ForEach(slots) { s in
                StickerThumb(glass: GlassFrame.all[s.id].id, image: thumbs.images[s.id], side: side).equatable()
                    .frame(width: side, height: side).scaleEffect(s.k == 0 ? 1 : 0.82).offset(x: CGFloat(s.k) * step + drag)
                    .onTapGesture { if s.k != 0 { choose(s.id) } }
            }
            RoundedRectangle(cornerRadius: 20).stroke(Theme.pink, lineWidth: 4).frame(width: side + 12, height: side + 12).allowsHitTesting(false)
        }
        .frame(height: side + 20).frame(maxWidth: .infinity).clipped().contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("free.stickers")).accessibilityValue("\(thumbs.sel + 1) / \(n)")
        .accessibilityAdjustableAction { choose(LoopMath.wrap(thumbs.sel + ($0 == .increment ? 1 : -1), n)) }
        .gesture(DragGesture(minimumDistance: 6)
            .onChanged { v in
                let s = Int((v.translation.width / step).rounded())
                while steps != s {
                    let d = s > steps ? 1 : -1
                    steps += d
                    choose(LoopMath.wrap(thumbs.sel - d, n))
                }
                drag = v.translation.width - CGFloat(steps) * step
            }
            .onEnded { _ in steps = 0; withAnimation(.easeOut(duration: 0.18)) { drag = 0 } })
    }
}

/// Одна рамка карусели: своя наклейка, а пока её нет — пустое стекло
private struct StickerThumb: View, Equatable {
    let glass: String
    let image: UIImage?
    let side: CGFloat

    static func == (a: StickerThumb, b: StickerThumb) -> Bool { a.glass == b.glass && a.image === b.image && a.side == b.side }

    var body: some View {
        if let image { Image(uiImage: image).resizable().scaledToFit() } else {
            ArtImage(path: "free/glass/" + glass, points: side, lane: .strip).opacity(0.6)
        }
    }
}
