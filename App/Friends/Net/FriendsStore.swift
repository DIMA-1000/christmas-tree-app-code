import SwiftUI

/// Ёлка с друзьями: что сейчас известно с сервера. Одна на приложение; помнит, в какой ёлке мы были.
/// Связь (FriendsLine) живёт, только пока приложение на экране и ёлка ещё не закончена
@MainActor
final class FriendsStore: ObservableObject {
    static let shared = FriendsStore()

    @Published private(set) var state: FriendsState?
    /// ёлка есть, даже если её состояние ещё не пришло
    @Published private(set) var joined = false
    /// последний запрос не дошёл
    @Published private(set) var offline = false
    /// ёлка, в которой мы были, закрылась сама
    @Published private(set) var lost = false
    /// «Новая ёлка»: главный экран закрывает финал (р7: шторку создания больше не открывает — человек на главном экране)
    var onAgain: () -> Void = {}

    private let net = FriendsNet()
    private var line: FriendsLine?
    private var awake = false
    private(set) var id: String?
    private var savedCode: String?
    /// часы сервера минус часы телефона, мс
    private var shift: Double?

    private enum Key { static let id = "friends.id", code = "friends.code", seen = "friends.seen", forget = "friends.forget" }

    private init() {
        id = UserDefaults.standard.string(forKey: Key.id)
        savedCode = UserDefaults.standard.string(forKey: Key.code)
        joined = id != nil
        #if DEBUG
        if let s = FriendsDemo.state { id = s.id; savedCode = s.code; joined = true; take(s) }
        #endif
    }

    /// часы сервера, мс
    var clock: Double { Self.local + (shift ?? 0) }
    private static var local: Double { Date().timeIntervalSince1970 * 1000 }
    var code: String? { state?.code ?? savedCode }

    // MARK: вход

    /// код с четвёркой или с нуля — сразу «нет такой ёлки», сервер не спрашиваем
    func peek(_ code: String) async throws -> FriendsPeek {
        guard FriendsCode.possible(code) else { throw FriendsError.notFound }
        return try await net.peek(code)
    }
    /// р6: с покупкой серверу уходит её подпись — особая ёлка и ретро разрешены
    func create(_ tree: String) async throws {
        let buy = await Shop.shared.pass()
        try await enter { [net] in try await net.create(tree, buy: buy) }
    }
    func join(_ code: String) async throws {
        guard FriendsCode.possible(code) else { throw FriendsError.notFound }
        let buy = await Shop.shared.pass()
        try await enter { [net] in try await net.join(code, buy: buy) }
    }

    /// р6: купил или восстановил в ёлке (или сервер ещё не знает о покупке) — подпись покупки серверу. true — сервер признал
    @discardableResult func sendBuy() async -> Bool {
        guard state?.paid != true, let jws = await Shop.shared.pass() else { return state?.paid == true }
        do { try await act { [net] in try await net.buy($0, jws) } } catch { return false }
        return state?.paid == true
    }
    /// одна попытка на ёлку, если сервер сам не знает о покупке
    private var buyTold: String?

    /// шторку закрыли на полпути — запрос всё равно доводится до конца: на сервере мы уже в ёлке
    private func enter(_ call: @escaping @Sendable () async throws -> FriendsState) async throws {
        lost = false
        let s = try await Task { try await call() }.value
        line?.stop(); line = nil
        state = nil
        keep(s.id, s.code)
        take(s)
        tune()
    }

    // MARK: комната

    func start() async throws { try await act { [net] in try await net.start($0) } }
    func extend() async throws { try await act { [net] in try await net.extend($0) } }
    /// р7 (п.22): места для моих украшений больше нет. Старый сервер такого не знает — тогда ёлку закончат 110 повешенных или 30 минут
    /// true — сервер ответил (принял или ёлка уже закончена); false — не дошло
    @discardableResult func full() async -> Bool { (try? await act { [net] in try await net.full($0) }) != nil }
    /// 23.12: создатель меняет ёлку у всех
    func setTree(_ tree: String) async throws { try await act { [net] in try await net.setTree($0, tree) } }

    /// 23.12: фон и снег создателя — для итогового ролика у всех. Не создатель или ёлки нет — ничего; повтор того же не шлём
    func setLook(_ look: FriendsLook) {
        guard let s = state, s.owner, s.look != look else { return }
        lookTask?.cancel()
        let net = self.net
        lookTask = Task { [weak self] in
            // листают фоны быстро — шлём последний
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            try? await self?.act { try await net.setLook($0, look) }
        }
    }
    private var lookTask: Task<Void, Never>?

    // MARK: украшаем

    /// место занято — .taken. Повтор того же украшения сервер ошибкой не считает, поэтому при плохой связи пробуем ещё раз
    func place(_ p: FriendsPlacement) async throws {
        do {
            try await act { [net] id in
                do { return try await net.place(id, p) } catch FriendsError.offline {
                    try await Task.sleep(nanoseconds: 1_000_000_000)
                    return try await net.place(id, p)
                }
            }
        } catch FriendsError.taken {
            // р10: в ответе «занято» нет состояния — новые серые места тянем сразу, не ждём рассылки или опроса:
            // иначе (сокет молчит) человек снова тянет вещь на то же место, ещё не видя серого. Вещь возвращается в руку без задержки
            Task { [weak self] in await self?.refresh() }
            throw FriendsError.taken
        }
    }

    private func act(_ call: @escaping @Sendable (String) async throws -> FriendsState) async throws {
        guard let id else { throw FriendsError.closed }
        do { take(try await Task { try await call(id) }.value) } catch FriendsError.closed {
            // закрыт только этот шаг или вся ёлка — скажет её состояние
            await refresh()
            throw FriendsError.closed
        }
    }

    // MARK: выход

    /// выйти из ёлки: у себя сразу, серверу — следом
    func leave() async {
        guard let id else { return }
        drop()
        try? await Task { [net] in try await net.leave(id) }.value
    }

    /// р8 (владелец 24.12): красный ✕ на первом экране — у себя сразу (крестик уходит, следующее нажатие создаёт новую чистую ёлку),
    /// серверу следом: создатель закрывает ёлку у всех, участник просто выходит. Отказ (не создатель, сервер до выкладки) — выход
    func closeTree() async {
        guard let id else { return }
        // состояние ещё не пришло — пробуем закрыть: «не создатель» сервер скажет сам
        let owner = state?.owner != false
        drop()
        let net = self.net
        if owner, (try? await Task { try await net.close(id) }.value) != nil { return }
        try? await Task { try await net.leave(id) }.value
    }

    /// красный ✕ на первом экране: есть незаконченная ёлка (в комнате, украшают или состояние ещё не пришло)
    var unfinished: Bool { CloseHold.shown(joined: joined, finished: state?.phase == .finished) }

    /// убрать готовую ёлку с главного экрана
    func close() { drop() }

    /// закрыть и открыть шторку создания
    func again() { drop(); onAgain() }

    /// «удалить все данные»; dev — номер, под которым нас знает сервер. Нет сети — сотрём при следующем запуске
    func wipe(_ dev: String?) {
        drop()
        guard let dev else { return }
        UserDefaults.standard.set(dev, forKey: Key.forget)
        Task { await sendForget() }
    }

    private func sendForget() async {
        guard let dev = UserDefaults.standard.string(forKey: Key.forget), (try? await net.forget(dev)) != nil else { return }
        UserDefaults.standard.removeObject(forKey: Key.forget)
    }

    // MARK: связь

    /// приложение на экране или нет
    func wake(_ on: Bool) {
        guard awake != on else { return }
        awake = on
        // пока нас не было, часы телефона могли перевести
        if on { shift = nil; Task { await sendForget() } }
        tune()
    }

    func refresh() async {
        guard let id else { return }
        do {
            let s = try await net.get(id)
            if offline { offline = false }
            take(s)
        } catch FriendsError.closed, FriendsError.notFound {
            if id == self.id { drop(); lost = true }
        } catch FriendsError.offline {
            if id == self.id, !offline { offline = true }
        } catch {}
    }

    private func tune() {
        #if DEBUG
        if FriendsDemo.state != nil { return }
        #endif
        guard awake, let id, state?.phase != .finished else { line?.stop(); line = nil; return }
        guard line == nil else { return }
        let l = FriendsLine(net: net, id: id, take: { [weak self] in self?.take($0) }, poll: { [weak self] in await self?.refresh() })
        line = l
        l.start()
    }

    private func take(_ s: FriendsState) {
        // ответ о прошлой ёлке или старее того, что уже есть
        guard s.id == id, (state?.rev ?? s.rev) <= s.rev else { return }
        // ответ был в пути, поэтому верная поправка — самая большая
        let d = s.now - Self.local
        if let old = shift, abs(d - old) < 5000 { shift = max(old, d) } else { shift = d }
        // изменилось только время — экраны не перерисовываем
        if var old = state { old.now = s.now; if old == s { return } }
        if s.code != savedCode, !s.code.isEmpty { keep(s.id, s.code) }
        if offline { offline = false }
        state = s
        if s.phase == .finished { tune() }
        // куплено, а сервер не знает (купили в другой ёлке, восстановили, ответ потерялся) — сказать один раз
        if s.paid == false, s.phase != .finished, Shop.shared.stage == .full, buyTold != s.id {
            buyTold = s.id
            Task { await sendBuy() }
        }
    }

    private func keep(_ id: String, _ code: String) {
        self.id = id; savedCode = code
        UserDefaults.standard.set(id, forKey: Key.id)
        UserDefaults.standard.set(code, forKey: Key.code)
        if !joined { joined = true }
    }

    private func drop() {
        line?.stop(); line = nil
        id = nil; savedCode = nil; shift = nil
        for k in [Key.id, Key.code, Key.seen] { UserDefaults.standard.removeObject(forKey: k) }
        state = nil; joined = false; offline = false; lost = false
    }

    // MARK: финал открывается сам один раз

    var finalSeen: Bool { id != nil && UserDefaults.standard.string(forKey: Key.seen) == id }
    func seeFinal() { if let id, state?.phase == .finished { UserDefaults.standard.set(id, forKey: Key.seen) } }
}

extension FriendsError {
    /// что сказать человеку
    @MainActor var text: String {
        switch self {
        case .offline: return L("friends.offline")
        case .notFound: return L("friends.none")
        case .full: return L("friends.full")
        case .wait: return L("friends.wait")
        case .taken: return L("friends.taken")
        case .spent: return L("friends.spent")
        case .paid: return L("tree.locked")
        case .closed: return L("friends.gone")
        case .server: return L("shot.failed")
        }
    }
}
