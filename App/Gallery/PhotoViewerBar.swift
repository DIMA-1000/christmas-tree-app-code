import SwiftUI

/// Низ открытого снимка, один ряд: сохранить, «9:16», отправить и отдельно удалить; над ним надпись
struct PhotoViewerBar: View, Equatable {
    let photo: GalleryList.Photo?
    let file: URL?
    /// снимок закрывают: новые окна уже не нужны
    let leaving: Bool
    let delete: () -> Void
    @State private var note = GalleryNote()
    @State private var saving = false
    @State private var busy = false
    @State private var making: Task<Void, Never>?
    /// диаметр кружков
    private let disc: CGFloat = 48

    nonisolated static func == (a: PhotoViewerBar, b: PhotoViewerBar) -> Bool { a.photo == b.photo && a.file == b.file && a.leaving == b.leaving }

    var body: some View {
        VStack(spacing: 10) {
            NotePlate(note: note)
            HStack(spacing: 16) {
                GlassKey(symbol: "square.and.arrow.down", label: "save", dark: true, disc: disc) { save() }
                StoryKey(disc: disc, busy: busy) { story() }
                GlassKey(symbol: "square.and.arrow.up", label: "send", dark: true, disc: disc) { send() }
                // «удалить» подальше от остальных, чтобы не нажать случайно
                GlassKey(symbol: "trash", label: "delete", dark: true, tint: Color(red: 1, green: 0.45, blue: 0.45), disc: disc) { making?.cancel(); delete() }
                    .padding(.leading, 20)
            }
        }
        // перелистнули или закрыли, пока картинка рисовалась, — меню уже не откроется
        .onChange(of: file) { _, _ in making?.cancel() }
        .onChange(of: leaving) { _, _ in making?.cancel() }
        .onDisappear { making?.cancel() }
    }

    private func say(_ t: String) { note.say(t, for: 2.6) }

    /// обычное меню iPhone: картинка как есть
    private func send() {
        guard let file, !leaving else { return }
        making?.cancel()
        making = Task { await ShareSheet.photo(file) }
    }

    /// картинка 9:16 и то же меню iPhone
    private func story() {
        guard let file, let photo, !busy, !leaving else { return }
        busy = true
        let tree = photo.isTree
        making = Task {
            let img = await Task.detached(priority: .userInitiated) { StoryArt.make(file, tree: tree) }.value
            busy = false
            if Task.isCancelled { return }
            if let img { ShareSheet.show([img]) } else { say(L("shot.failed")) }
        }
    }

    private func save() {
        // пока снимок пишется в Фото, второй такой же не нужен
        guard let file, !saving else { return }
        saving = true
        Task {
            let r = await Snapshot.save(file)
            saving = false
            if r == .saved { Haptics.ok() }
            say(L(r == .saved ? "saved" : (r == .noAccess ? "no.access" : "no.space")))
        }
    }
}
