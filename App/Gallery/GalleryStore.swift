import UIKit

/// Галерея приложения: ёлки и фото человека (в телефоне, в папке приложения). Своих картинок в ней нет;
/// если когда-нибудь понадобятся готовые — папка Res/gallery
@MainActor
final class GalleryStore: ObservableObject {
    /// wiped — пока снимок готовился, нажали «удалить все данные»: в галерею он не попал
    enum Added: Sendable { case done, unreadable, noSpace, wiped }
    /// большая сторона своего фото в точках
    private static let side: CGFloat = 2600

    @Published private(set) var list = GalleryList()
    private let disk = GalleryDisk()
    /// последний выданный номер снимка
    private var last = 0
    /// поколение данных: запоминается до начала работы над снимком и передаётся в add(since:)
    var round: Int { disk.round }

    init() {
        list = disk.load()
        last = list.lastStamp
        sync()
        let d = disk
        for n in [UIApplication.didEnterBackgroundNotification, UIApplication.willTerminateNotification] {
            _ = NotificationCenter.default.addObserver(forName: n, object: nil, queue: nil) { _ in d.flush() }
        }
    }

    private func sync() {
        let root = ArtStore.shared.root?.appendingPathComponent("gallery")
        let names = (root.flatMap { try? FileManager.default.contentsOfDirectory(atPath: $0.path) } ?? []).sorted()
        list.sync(samples: names.map { "s/" + ($0 as NSString).deletingPathExtension })
    }

    func url(_ p: GalleryList.Photo) -> URL {
        if p.isSample, let u = ArtStore.shared.url("gallery/" + p.id.dropFirst(2)) { return u }
        return disk.file(p.id)
    }

    func path(_ p: GalleryList.Photo) -> String { p.isSample ? "gallery/" + p.id.dropFirst(2) : url(p).absoluteString }

    private func edit(_ f: (inout GalleryList) -> Void) {
        f(&list)
        disk.save(list)
    }

    /// снимок ёлки или своё фото; false — нет места
    func add(_ image: UIImage, photo: Bool = false, since r: Int) async -> Bool {
        let side = Self.side
        let a = await put(photo ? "p" : "t", since: r) {
            guard let full = image.jpegData(compressionQuality: 0.95) else { return nil }
            // снимок камеры — до 2600 точек, как и выбранные фото
            guard photo, max(image.size.width, image.size.height) * image.scale > side else { return full }
            return PickedPhoto.decode(full, side: side)?.jpegData(compressionQuality: 0.95) ?? full
        }
        return a == .done || a == .wiped
    }

    /// выбранное фото прямо из файла: разобранная картинка наружу не выходит и сразу освобождается
    func add(data: Data, since r: Int) async -> Added {
        let side = Self.side
        return await put("p", since: r) { PickedPhoto.decode(data, side: side)?.jpegData(compressionQuality: 0.95) }
    }

    private func put(_ kind: String, since started: Int, _ make: @escaping @Sendable () -> Data?) async -> Added {
        guard started == round else { return .wiped }
        // номер занят сразу: снимки, добавленные в одну миллисекунду, не затирают друг друга
        last = GalleryList.stamp(now: Int(Date().timeIntervalSince1970 * 1000), last: last)
        let id = kind + String(last), disk = disk
        let r = await Task.detached(priority: .userInitiated) { () -> Added in
            autoreleasepool {
                guard let d = make() else { return .unreadable }
                guard let ok = disk.write(d, id, since: started) else { return .wiped }
                return ok ? .done : .noSpace
            }
        }.value
        // успел записаться до удаления — файл уже стёрт вместе со всеми, в список не попадёт
        guard started == round else { return .wiped }
        guard r == .done else { return r }
        edit { $0.add(id) }
        return r
    }

    func toggle(_ id: String) { edit { $0.toggle(id) } }

    func remove(_ p: GalleryList.Photo) {
        let shown = path(p)
        if !p.isSample { disk.delete(p.id) }
        edit { $0.remove(p.id) }
        ArtStore.shared.drop(shown)
    }

    /// «удалить все данные»: всё стёрто, полки пустые
    func wipe() {
        disk.wipe()
        ArtStore.shared.drop("file:")
        list = GalleryList()
        sync()
    }
}
