import Foundation

/// Записи и удаления — строго по очереди. «Удалить все данные» начинает новое поколение:
/// запись, начатая в прежнем, уже не выполнится, а успевшая — будет стёрта
final class WriteGate: @unchecked Sendable {
    private let queue: DispatchQueue
    private let lock = NSLock()
    private var number = 0

    init(_ label: String) { queue = DispatchQueue(label: label, qos: .utility) }

    /// нынешнее поколение
    var round: Int { lock.lock(); defer { lock.unlock() }; return number }

    /// записать и дождаться (вызывать в фоне); nil — данные с тех пор удалили, ничего не записано
    func write<T>(since r: Int, _ f: () -> T) -> T? { queue.sync { round == r ? f() : nil } }

    /// в очередь, не дожидаясь
    func later(_ f: @escaping @Sendable () -> Void) { queue.async(execute: f) }

    /// дописать всё, что в очереди
    func flush() { queue.sync {} }

    func wipe(_ f: () -> Void) {
        lock.lock(); number += 1; lock.unlock()
        queue.sync(execute: f)
    }
}
