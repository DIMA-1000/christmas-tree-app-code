import SwiftUI

/// Какое мигание сейчас включено
@MainActor
final class LightChoice: ObservableObject {
    static let shared = LightChoice()
    /// сколько секунд идёт один вид мигания
    static let turn: UInt64 = 60

    /// волна и «через одну» сменяют друг друга каждую минуту, с самого начала (решение владельца 22.12)
    @Published private(set) var mode = LightMode.wave
    private var task: Task<Void, Never>?

    private init() {
        task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: Self.turn * 1_000_000_000)
                guard let self else { return }
                self.mode = self.mode == .wave ? .turns : .wave
            }
        }
    }
}
