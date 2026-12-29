import Foundation

/// Папка галереи. Список и удаления пишутся в фоне строго по очереди; список — целиком или никак (.atomic).
/// Порядок такой, что после внезапного закрытия ничего не теряется: сначала файл снимка, потом список
struct GalleryDisk: Sendable {
    let dir: URL
    private let index: URL
    private let gate = WriteGate("gallery")
    /// поколение данных: после «удалить все данные» — новое
    var round: Int { gate.round }

    init() {
        let fm = FileManager.default
        dir = (fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory).appendingPathComponent("gallery", isDirectory: true)
        index = dir.appendingPathComponent("index.json", isDirectory: false)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    func file(_ id: String) -> URL { dir.appendingPathComponent(id + ".jpg", isDirectory: false) }

    /// список и то, что на самом деле лежит в папке
    func load() -> GalleryList {
        var l = GalleryList()
        if let d = try? Data(contentsOf: index), let v = try? JSONDecoder().decode(GalleryList.self, from: d) { l = v }
        if let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) { l.match(files: names) }
        return l
    }

    func save(_ l: GalleryList) {
        let u = index
        gate.later { if let d = try? JSONEncoder().encode(l) { try? d.write(to: u, options: .atomic) } }
    }

    /// снимок: вызывать в фоне; false — нет места, nil — все данные с тех пор удалили
    func write(_ d: Data, _ id: String, since r: Int) -> Bool? { gate.write(since: r) { (try? d.write(to: file(id), options: .atomic)) != nil } }

    func delete(_ id: String) {
        let u = file(id)
        gate.later { try? FileManager.default.removeItem(at: u) }
    }

    /// дописать всё, что в очереди (приложение уходит в фон)
    func flush() { gate.flush() }

    func wipe() {
        gate.wipe {
            let fm = FileManager.default
            for f in (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [] { try? fm.removeItem(at: f) }
        }
    }
}
