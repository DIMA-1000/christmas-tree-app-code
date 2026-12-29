import Foundation
import Network

/// «Создать» и «Войти» без сети: пауза перед новой попыткой. Кончается сразу, как только у телефона появилась связь
/// (после короткой паузы: сеть может быть, а сервер не отвечать), иначе через `most` секунд. Ничего не пишет и не хранит
enum FriendsOnline {
    private static let queue = DispatchQueue(label: "friends.online", qos: .utility)

    static func wait(least: Double = 1.5, most: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(least * 1_000_000_000))
        guard !Task.isCancelled else { return }
        let gate = Gate(), monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { if $0.status == .satisfied { gate.open() } }
        monitor.start(queue: queue)
        queue.asyncAfter(deadline: .now() + max(0, most - least)) { gate.open() }
        await withTaskCancellationHandler {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in gate.hold(c) }
        } onCancel: { gate.open() }
        monitor.cancel()
    }

    /// открывается один раз: связь появилась, время вышло или ожидание отменили
    private final class Gate: @unchecked Sendable {
        private let lock = NSLock()
        private var waiting: CheckedContinuation<Void, Never>?
        private var done = false

        func hold(_ c: CheckedContinuation<Void, Never>) {
            lock.lock()
            if done { lock.unlock(); c.resume(); return }
            waiting = c
            lock.unlock()
        }

        func open() {
            lock.lock()
            guard !done else { lock.unlock(); return }
            done = true
            let c = waiting; waiting = nil
            lock.unlock()
            c?.resume()
        }
    }
}
