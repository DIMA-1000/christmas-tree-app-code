import Foundation
#if canImport(FoundationNetworking)
// только для проверки типов на Linux
import FoundationNetworking
#endif

/// Живая связь с ёлкой: сокет, при обрыве — снова, всё реже (до 10 с). Каждые 10 с «ping»: по нему сервер знает, что я на связи (нужно чаще 25 с).
/// Пока сокет молчит — опрос раз в 2 с (владелец 24.12: серое место чужой вещи появляется у всех за 1–2 с и без сокета).
/// Работает, только пока её держит FriendsStore: ушли с экрана — stop()
@MainActor
final class FriendsLine {
    private let net: FriendsNet
    private let id: String
    private let take: (FriendsState) -> Void
    private let poll: () async -> Void
    private var tasks: [Task<Void, Never>] = []
    private var socket: URLSessionWebSocketTask?
    /// когда сервер последний раз отозвался по сокету и когда открыт последний сокет
    private var heard = Date.distantPast
    private var opened = Date.distantPast

    private static let step = 10.0
    /// опрос, пока сокет молчит
    private static let quick = 2.0
    private static let final = [4001, 4003, 4010]

    init(net: FriendsNet, id: String, take: @escaping (FriendsState) -> Void, poll: @escaping () async -> Void) {
        self.net = net; self.id = id; self.take = take; self.poll = poll
    }

    func start() {
        guard tasks.isEmpty else { return }
        tasks = [Task { await listen() }, Task { await beat() }]
    }

    func stop() {
        tasks.forEach { $0.cancel() }
        tasks = []
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
    }

    private func listen() async {
        var pause = 1.0
        while !Task.isCancelled {
            guard let s = net.socket(id) else { return }
            socket = s
            opened = Date()
            s.resume()
            var first = true
            do {
                try await s.send(.string("ping"))
                while !Task.isCancelled {
                    let m = try await s.receive()
                    if Task.isCancelled { break }
                    heard = Date()
                    let got = Self.state(m)
                    if let got { take(got) }
                    // связь появилась, а состояния в ней ещё нет: могли что-то пропустить
                    if first, got == nil { await poll() }
                    first = false
                    pause = 1
                }
            } catch {}
            // 4001 — у этой установки открыт другой сокет, 4003 — вышли или стёрли данные, 4010 — ёлки нет: заново не подключаемся, дальше решит опрос
            let shut = s.closeCode.rawValue
            s.cancel(with: .goingAway, reason: nil)
            if Self.final.contains(shut) {
                if shut != 4001 { await poll() }
                return
            }
            await Self.rest(pause)
            pause = min(Self.step, pause * 2)
        }
    }

    private func beat() async {
        await poll()
        while !Task.isCancelled {
            await Self.rest(live ? Self.step : Self.quick)
            if Task.isCancelled { return }
            if live {
                try? await socket?.send(.string("ping"))
            } else {
                // сокет не держится (молчит дольше 25 с после открытия): listen откроет новый; а пока спрашиваем сами, часто
                if Date().timeIntervalSince(opened) > Self.step * 2.5 { socket?.cancel(with: .goingAway, reason: nil) }
                await poll()
            }
        }
    }

    /// сокет отвечает: по нему приходит всё сразу (рассылка не позже 300 мс)
    private var live: Bool { Date().timeIntervalSince(heard) < Self.step * 2.5 }

    private static func rest(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }

    private static func state(_ m: URLSessionWebSocketTask.Message) -> FriendsState? {
        switch m {
        case .string(let s): return FriendsWire.pushed(Data(s.utf8))
        case .data(let d): return FriendsWire.pushed(d)
        @unknown default: return nil
        }
    }
}
