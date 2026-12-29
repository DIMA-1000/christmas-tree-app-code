import SwiftUI
import PhotosUI

/// «Ретро-дата на вашей фотографии»: фото → оранжевая дата плёночной мыльницы справа внизу, та же панель даты; сохранить или отправить.
/// В памяти — файл фото и маленькая картинка для экрана; полный размер разбирается только при сохранении и отправке
@MainActor
struct RetroDateTool: View {
    let close: () -> Void
    @State private var out = FreeOutput()
    @State private var item: PhotosPickerItem?
    @State private var picking = false
    @State private var photo: Picked?
    @State private var loading = false
    @State private var loadTask: Task<Void, Never>?
    @State private var working = false
    @State private var now = Date()
    @State private var stamp = DateStamp()

    private struct Picked: Sendable {
        let file: Data
        let small: UIImage
        let taken: Date?
    }

    /// дата съёмки фото, а если её нет — сегодня
    private var day: Date { photo?.taken ?? now }

    var body: some View {
        GeometryReader { g in
            VStack(spacing: 0) {
                area.padding(.horizontal, 22).padding(.top, 48).padding(.bottom, 8).frame(maxHeight: .infinity)
                if photo != nil {
                    HStack(spacing: 10) {
                        FreePill(title: L("save"), icon: "square.and.arrow.down", light: true) { make { await out.save(data: $0) } }
                        FreePill(title: L("send"), icon: "paperplane.fill") { let page = TopController.find(); make { await out.send(data: $0, from: page) } }
                    }
                    .disabled(working).padding(.bottom, 6)
                }
                DatePanel(date: stamp, set: { change in change(&stamp) }, now: day, size: CGSize(width: g.size.width, height: 178), theme: .light, close: close)
            }
        }
        .overlay { FreeNote(out: out) }
        .freePage(back: close)
        .photosPicker(isPresented: $picking, selection: $item, matching: .images)
        .onChange(of: item) { _, i in load(i) }
        .onDisappear { loadTask?.cancel() }
        .ignoresSafeArea(.keyboard)
    }

    @ViewBuilder private var area: some View {
        if let photo {
            RetroPhotoArea(photo: photo.small, text: stamp.on ? stamp.text(now: day) : nil, color: stamp.color, loading: loading) { picking = true }.equatable()
        } else {
            PickField(loading: loading) { picking = true }
        }
    }

    /// выбрали другое фото, пока грузилось прежнее, — важно только последнее
    private func load(_ i: PhotosPickerItem?) {
        guard let i else { return }
        loading = true
        loadTask?.cancel()
        loadTask = Task {
            let p = await Self.read(i)
            if Task.isCancelled { return }
            loading = false
            item = nil
            if let p { photo = p } else { out.say(L("shot.failed")) }
        }
    }

    private static func read(_ i: PhotosPickerItem) async -> Picked? {
        guard let d = try? await i.loadTransferable(type: Data.self), !Task.isCancelled else { return nil }
        return await Task.detached(priority: .userInitiated) {
            autoreleasepool { PickedPhoto.decode(d, side: 1400).map { Picked(file: d, small: $0, taken: PickedPhoto.date(d)) } }
        }.value
    }

    private func make(_ then: @escaping @MainActor (Data) async -> Void) {
        guard !working, let file = photo?.file else { return }
        working = true
        let text = stamp.text(now: day), digits = stamp.on ? DateDigits.image(text, h: 200, color: stamp.color, keep: false) : nil
        Task {
            let d = await Task.detached(priority: .userInitiated) { DateArt.jpeg(file, text, digits) }.value
            working = false
            if let d { await then(d) } else { out.say(L("shot.failed")) }
        }
    }
}
