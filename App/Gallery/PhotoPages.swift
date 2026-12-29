import SwiftUI

/// Картинки открытого снимка: в памяти только он и два соседних, остальные страницы пустые.
/// Пока крупная разбирается, стоит картинка плитки, если она ещё в памяти
@MainActor
final class PhotoPages: ObservableObject {
    struct Page: Equatable {
        let id: String
        let url: URL
        /// путь картинки плитки в общем кэше
        let path: String
    }
    @Published private(set) var images: [String: UIImage] = [:]
    private var want: [Page] = []
    /// уже крупные (или файл не читается — второй раз не пробуем)
    private var full: Set<String> = []
    private var box = CGSize.zero
    private var scale: CGFloat = 1
    private var thumb = 0
    private var running = false

    /// место под картинку на экране
    func fit(_ b: CGSize, width: CGFloat, scale s: CGFloat) {
        guard b != box || s != scale else { return }
        box = b
        scale = s
        thumb = ArtStore.step(GalleryTile.points(GalleryGrid.cell(width).height) * s)
        full = []
        show(want)
    }

    /// нужные страницы по важности: открытая, следующая, предыдущая
    func show(_ pages: [Page]) {
        want = pages
        let ids = Set(pages.map(\.id))
        full.formIntersection(ids)
        var keep = images.filter { ids.contains($0.key) }
        for p in pages where keep[p.id] == nil { keep[p.id] = ArtStore.shared.cached(p.path, side: thumb) }
        images = keep
        run()
    }

    private func run() {
        guard !running, box.width > 0, box.height > 0 else { return }
        running = true
        Task {
            while let p = want.first(where: { !full.contains($0.id) }) {
                let b = box
                let img = await PhotoLane.shared.load(p.url, box: b, scale: scale)
                // пока разбирали, человек мог уйти дальше
                guard b == box, want.contains(p) else { continue }
                full.insert(p.id)
                if let img { images[p.id] = img }
            }
            running = false
        }
    }

    /// снимок закрыли: картинки уходят, когда он погаснет
    func stop() {
        want = []
        full = []
        Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            if want.isEmpty { images = [:] }
        }
    }
}
