import SwiftUI
import PhotosUI

/// «Стикеры из ваших фотографий»: примеры → своё фото → стеклянная рамка из карусели → сохранить или отправить
@MainActor
struct StickerTool: View {
    let close: () -> Void
    @StateObject private var work = StickerWork()
    @State private var out = FreeOutput()
    @State private var item: PhotosPickerItem?
    @State private var picking = false

    var body: some View {
        ZStack {
            if let photo = work.source { StickerEditor(source: photo, work: work, out: out) { picking = true } } else { StickerShowcase { picking = true } }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { if work.working { ZStack { Color.black.opacity(0.2).ignoresSafeArea(); ProgressView().controlSize(.large).tint(.white) } } }
        .overlay(alignment: .bottom) { FreeNote(out: out).padding(.bottom, 150) }
        .freePage {
            out.cancelSend()
            if work.source == nil { close() } else { withAnimation { work.clear() } }
        }
        .photosPicker(isPresented: $picking, selection: $item, matching: .images)
        .onChange(of: item) { _, i in if let i { work.load(i) { out.say(L("shot.failed")) } } }
        // загрузка кончилась — то же фото можно выбрать ещё раз
        .onChange(of: work.working) { _, on in if !on { item = nil } }
        .onDisappear { work.stop() }
    }
}
