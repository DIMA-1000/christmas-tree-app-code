import Foundation

/// Черновик каждой ёлки — отдельный файл. Пишется по очереди в фоне; при выходе — сразу
struct DraftStore {
    private let dir: URL
    private static let queue = DispatchQueue(label: "drafts", qos: .utility)
    /// что уже лежит в файлах: второй раз то же самое не пишется (выход из приложения зовёт запись дважды). Только на queue
    private static var written: [String: EditHistory] = [:]

    init() {
        let fm = FileManager.default
        dir = (fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory).appendingPathComponent("drafts", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    private func url(_ id: String) -> URL { dir.appendingPathComponent(id + ".json") }

    func load(_ id: String) -> EditHistory? {
        let u = url(id)
        // сначала дописать то, что ещё пишется
        guard let d = Self.queue.sync(execute: { try? Data(contentsOf: u) }), let v = try? JSONDecoder().decode(EditHistory.self, from: d), v.state.tree == id else { return nil }
        return v
    }

    func save(_ v: EditHistory, wait: Bool) {
        let u = url(v.state.tree)
        let work: @Sendable () -> Void = {
            guard Self.written[v.state.tree] != v, let d = try? JSONEncoder().encode(v) else { return }
            Self.written[v.state.tree] = (try? d.write(to: u, options: .atomic)) == nil ? nil : v
        }
        if wait { Self.queue.sync(execute: work) } else { Self.queue.async(execute: work) }
    }

    func wipe() {
        Self.queue.sync {
            let fm = FileManager.default
            Self.written = [:]
            for f in (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [] { try? fm.removeItem(at: f) }
        }
    }
}
