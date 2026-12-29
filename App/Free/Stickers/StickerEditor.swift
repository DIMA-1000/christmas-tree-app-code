import SwiftUI

/// Своё фото в рамке, карусель рамок, сохранить и отправить
@MainActor
struct StickerEditor: View {
    let source: UIImage
    let work: StickerWork
    let out: FreeOutput
    let pick: () -> Void
    @State private var busy = false

    var body: some View {
        VStack(spacing: 14) {
            StickerPicture(shot: work.shot, source: source)
                .overlay(alignment: .topTrailing) { GlassKey(symbol: "photo.on.rectangle", label: "free.pick", action: pick).padding(8) }
                .padding(.horizontal, 16)
            StickerCarousel(thumbs: work.thumbs) { work.choose($0) }
            HStack(spacing: 10) {
                FreePill(title: L("save"), icon: "square.and.arrow.down", light: true) { take { out.save($0, png: true) } }
                FreePill(title: L("send"), icon: "paperplane.fill") { let page = TopController.find(); take { out.send($0, png: true, from: page) } }
            }
        }
        .padding(.top, 48).padding(.bottom, 14)
    }

    /// берётся наклейка с рамкой, которая сейчас в центре, даже если она ещё дорисовывается
    private func take(_ then: @escaping @MainActor (UIImage) -> Void) {
        guard !busy else { return }
        busy = true
        Task {
            let i = await work.shot.ready()
            busy = false
            if let i { then(i) } else if work.source != nil { out.say(L("shot.failed")) }
        }
    }
}

/// Большая картинка: готовая наклейка, а пока её нет — само фото
private struct StickerPicture: View {
    @ObservedObject var shot: StickerShot
    let source: UIImage
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white.opacity(0.8))
            Image(uiImage: shot.image ?? source).resizable().interpolation(.high).scaledToFit().padding(22)
        }
    }
}
