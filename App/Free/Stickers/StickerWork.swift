import SwiftUI
import PhotosUI

/// Работа страницы стикеров: своё фото, выбранная рамка. Карусель и большая наклейка — отдельно, каждая обновляет только себя
@MainActor
final class StickerWork: ObservableObject {
    @Published private(set) var source: UIImage?
    @Published private(set) var working = false
    let thumbs = StickerThumbs()
    let shot = StickerShot()
    private var task: Task<Void, Never>?

    /// выбрали другое фото, пока грузилось прежнее, — важно только последнее
    func load(_ i: PhotosPickerItem, failed: @escaping @MainActor () -> Void) {
        task?.cancel()
        working = true
        task = Task { [weak self] in
            let r = await Self.read(i)
            guard !Task.isCancelled, let self else { return }
            self.working = false
            guard let r else { failed(); return }
            self.shot.clear()
            self.source = r.big
            self.thumbs.start(r.small)
            self.shot.render(r.big, 0)
        }
    }

    func choose(_ i: Int) {
        guard let source, i != thumbs.sel else { return }
        Haptics.click()
        thumbs.choose(i)
        shot.render(source, i)
    }

    /// назад к примерам: всё про прежнее фото отпускается
    func clear() {
        task?.cancel()
        task = nil; working = false; source = nil
        thumbs.clear(); shot.clear()
    }

    /// страница закрыта
    func stop() {
        task?.cancel()
        task = nil; working = false
        thumbs.pause(); shot.stop()
    }

    private static func read(_ i: PhotosPickerItem) async -> (big: UIImage, small: UIImage?)? {
        guard let d = try? await i.loadTransferable(type: Data.self), !Task.isCancelled else { return nil }
        return await Task.detached(priority: .userInitiated) {
            autoreleasepool { PickedPhoto.decode(d, side: 1600).map { (big: $0, small: PickedPhoto.decode(d, side: 360)) } }
        }.value
    }
}
