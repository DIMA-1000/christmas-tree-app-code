import UIKit

/// Память, как в Тихой камере: iPhone предупредил о нехватке или приложение ушло в фон — отпускаем всё, что легко собрать заново.
/// То, что сейчас на экране, держат сами картинки: ничего не мигает
enum MemoryGuard {
    private static let lock = NSLock()
    private static var jobs: [@Sendable (Bool) -> Void] = []
    private static var started = false

    /// hard = true — не хватает памяти, false — приложение ушло в фон
    static func add(_ f: @escaping @Sendable (_ hard: Bool) -> Void) {
        lock.lock(); defer { lock.unlock() }
        jobs.append(f)
    }

    /// один раз при запуске
    @MainActor
    static func start() {
        guard !started else { return }
        started = true
        let nc = NotificationCenter.default
        _ = nc.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in run(true) }
        _ = nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in run(false) }
    }

    static func run(_ hard: Bool) {
        lock.lock()
        let list = jobs
        lock.unlock()
        list.forEach { $0(hard) }
    }
}
