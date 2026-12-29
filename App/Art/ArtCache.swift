import UIKit

/// Картинки в памяти. Старые уходят сами (давно не показанные — первыми), прежняя ёлка и закрытые страницы — по команде drop.
/// Предел зависит от памяти телефона
final class ArtCache: @unchecked Sendable {
    private struct Slot { let image: UIImage; let cost: Int; var used: Int }

    private let lock = NSLock()
    private var slots: [String: Slot] = [:]
    /// то, что ещё держит экран: кэш очищен, а картинка жива — второй раз не разбираем
    private let live = NSMapTable<NSString, UIImage>.strongToWeakObjects()
    private var total = 0
    private var clock = 0
    let limit: Int

    init(memory: UInt64 = ProcessInfo.processInfo.physicalMemory) {
        let gb = Double(memory) / 1_073_741_824
        limit = (gb < 3.5 ? 40 : (gb < 5 ? 56 : 88)) * 1024 * 1024
    }

    func get(_ key: String) -> UIImage? {
        lock.lock(); defer { lock.unlock() }
        guard var s = slots[key] else { return live.object(forKey: key as NSString) }
        clock += 1
        s.used = clock
        slots[key] = s
        return s.image
    }

    func put(_ image: UIImage, _ key: String, cost: Int) {
        lock.lock(); defer { lock.unlock() }
        clock += 1
        if let old = slots[key] { total -= old.cost }
        slots[key] = Slot(image: image, cost: cost, used: clock)
        live.setObject(image, forKey: key as NSString)
        total += cost
        if total > limit { shrink(to: limit * 3 / 4, except: key) }
    }

    /// выбросить всё, чей путь начинается так
    func drop(_ prefix: String) {
        lock.lock(); defer { lock.unlock() }
        for (k, s) in slots where k.hasPrefix(prefix) { slots[k] = nil; total -= s.cost }
        for case let k as NSString in live.keyEnumerator().allObjects where k.hasPrefix(prefix) { live.removeObject(forKey: k) }
    }

    func clear() {
        lock.lock(); defer { lock.unlock() }
        slots.removeAll(); total = 0
    }

    private func shrink(to goal: Int, except key: String) {
        for (k, s) in slots.sorted(by: { $0.value.used < $1.value.used }) where k != key {
            if total <= goal { return }
            slots[k] = nil
            total -= s.cost
        }
    }
}
