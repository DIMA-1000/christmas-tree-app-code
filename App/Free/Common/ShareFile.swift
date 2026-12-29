import UIKit

/// Временный файл для меню «отправить»: у каждой отправки своя папка. Её убирает ShareSheet после закрытия меню,
/// а если приложение закрыли раньше — следующий запуск
enum ShareFile {
    private static let mark = "free-send-"

    static func write(_ d: Data, _ name: String) async -> URL? { await Task.detached(priority: .userInitiated) { put(d, name) }.value }

    /// то же сразу; вызывать в фоне
    static func put(_ d: Data, _ name: String) -> URL? {
        let fm = FileManager.default, dir = fm.temporaryDirectory.appendingPathComponent(mark + UUID().uuidString, isDirectory: true)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let u = dir.appendingPathComponent(name)
            try d.write(to: u, options: .atomic)
            return u
        } catch {
            try? fm.removeItem(at: dir)
            return nil
        }
    }

    /// своя временная копия; снимок из галереи — нет, его не трогаем
    static func isCopy(_ u: URL) -> Bool { u.isFileURL && u.deletingLastPathComponent().lastPathComponent.hasPrefix(mark) }

    static func remove(_ u: URL) {
        guard isCopy(u) else { return }
        let dir = u.deletingLastPathComponent()
        Task.detached(priority: .utility) { try? FileManager.default.removeItem(at: dir) }
    }

    /// меню закрыто совсем (а не только отменено одно из приложений) и прошла ещё минута — получатель уже забрал файл
    @MainActor
    static func removeAfterSending(_ file: URL) async {
        while ShareSheet.isOpen || TopController.find() is UIActivityViewController { try? await Task.sleep(nanoseconds: 500_000_000) }
        try? await Task.sleep(nanoseconds: 60_000_000_000)
        remove(file)
    }

    /// при запуске: остатки прошлого раза, старше десяти минут — вдруг получатель ещё читает. «show» — папка прежних сборок
    static func sweep() async {
        await Task.detached(priority: .utility) {
            let fm = FileManager.default, old = Date().addingTimeInterval(-600)
            for f in (try? fm.contentsOfDirectory(at: fm.temporaryDirectory, includingPropertiesForKeys: [.creationDateKey])) ?? [] where f.lastPathComponent.hasPrefix(mark) || f.lastPathComponent == "show" {
                let made = (try? f.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast
                if made < old { try? fm.removeItem(at: f) }
            }
        }.value
    }
}
