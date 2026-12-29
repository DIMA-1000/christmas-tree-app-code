import Foundation
#if canImport(FoundationNetworking)
// только для проверки типов на Linux
import FoundationNetworking
#endif

/// Запросы к серверу ёлки. На диск ничего не пишет: ни кэша, ни кук
struct FriendsNet: Sendable {
    private let session: URLSession

    init() {
        let c = URLSessionConfiguration.ephemeral
        c.urlCache = nil
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.timeoutIntervalForRequest = 15
        session = URLSession(configuration: c)
    }

    /// р6: buy — подписанная App Store покупка всего приложения (JWS); без неё — только зелёная ёлка и без ретро
    func create(_ tree: String, buy: String? = nil) async throws -> FriendsState { try await state("create", body: Self.with(["tree": tree], buy)) }
    func join(_ code: String, buy: String? = nil) async throws -> FriendsState { try await state("join", body: Self.with(["code": code], buy)) }
    /// р6: купил или восстановил, уже будучи в ёлке
    func buy(_ id: String, _ jws: String) async throws -> FriendsState { try await state("t/\(id)/buy", body: ["buy": jws]) }
    private static func with(_ b: [String: String], _ buy: String?) -> [String: String] {
        var b = b
        if let buy { b["buy"] = buy }
        return b
    }
    func get(_ id: String) async throws -> FriendsState { try await state("t/\(id)", method: "GET") }
    func start(_ id: String) async throws -> FriendsState { try await state("t/\(id)/start") }
    /// р7 (п.22): на ёлке нет места ни для одного моего украшения — я закончил
    func full(_ id: String) async throws -> FriendsState { try await state("t/\(id)/full") }
    func extend(_ id: String) async throws -> FriendsState { try await state("t/\(id)/extend") }
    func place(_ id: String, _ p: FriendsPlacement) async throws -> FriendsState { try await state("t/\(id)/place", body: ["placement": p]) }
    /// 23.12: создатель меняет ёлку у всех
    func setTree(_ id: String, _ tree: String) async throws -> FriendsState { try await state("t/\(id)/tree", body: ["tree": tree]) }
    /// 23.12: фон и снег создателя для ролика
    func setLook(_ id: String, _ look: FriendsLook) async throws -> FriendsState { try await state("t/\(id)/look", body: ["back": look.back], also: ["snow": look.snow]) }

    func peek(_ code: String) async throws -> FriendsPeek {
        guard let w = try? JSONDecoder().decode(FriendsPeekWire.self, from: try await send("peek", body: ["code": code])) else { throw FriendsError.server }
        return w.plain
    }
    func leave(_ id: String) async throws { _ = try await send("t/\(id)/leave") }
    /// р8: создатель закрывает незаконченную ёлку у всех. Не создатель — 403 owner; сервер до выкладки — 404 notfound
    func close(_ id: String) async throws { _ = try await send("t/\(id)/close") }
    /// стереть на сервере всё про этот номер установки
    func forget(_ dev: String) async throws { _ = try await send("forget", dev: dev) }

    /// прямая связь: сервер сам присылает новое состояние
    func socket(_ id: String) -> URLSessionWebSocketTask? {
        guard var r = request("t/\(id)/ws", scheme: "wss") else { return nil }
        // молчит дольше — связь оборвана, FriendsLine откроет новую
        r.timeoutInterval = 60
        return session.webSocketTask(with: r)
    }

    private func state(_ path: String, method: String = "POST", body: [String: some Encodable] = [String: String](), also: [String: String] = [:]) async throws -> FriendsState {
        let d = try await send(path, method: method, body: body, also: also)
        guard let s = (try? JSONDecoder().decode(FriendsWire.self, from: d))?.state else { throw FriendsError.server }
        return s
    }

    private func request(_ path: String, scheme: String = "https", dev: String? = nil) -> URLRequest? {
        guard let host = FriendsRules.backendHost, scheme == "https" || scheme == "wss", path.hasPrefix("/") else { return nil }
        var endpoint = URLComponents()
        endpoint.scheme = scheme
        endpoint.host = host
        endpoint.path = path
        guard let u = endpoint.url else { return nil }
        var r = URLRequest(url: u)
        r.setValue("6", forHTTPHeaderField: "x-app")
        // р6: новая модель покупки (ёлку после создания не меняют, ретро — только с покупкой); без заголовка сервер считает сборку старой
        r.setValue("2", forHTTPHeaderField: "x-v")
        r.setValue(dev ?? FriendsDevice.current(), forHTTPHeaderField: "x-dev")
        return r
    }

    /// also — строки рядом с полями body (фон — число, снег — строка)
    private func send(_ path: String, method: String = "POST", body: [String: some Encodable] = [String: String](), also: [String: String] = [:], dev: String? = nil) async throws -> Data {
        guard FriendsRules.backendHost != nil else { throw FriendsError.offline }
        guard var r = request(path, dev: dev) else { throw FriendsError.server }
        r.httpMethod = method
        if method == "POST" {
            r.setValue("application/json", forHTTPHeaderField: "content-type")
            r.httpBody = try? JSONEncoder().encode(body)
            if !also.isEmpty, let d = r.httpBody, var o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] {
                for (k, v) in also { o[k] = v }
                r.httpBody = try? JSONSerialization.data(withJSONObject: o)
            }
        }
        let d: Data, a: URLResponse
        do { (d, a) = try await session.data(for: r) } catch {
            try Task.checkCancellation()
            throw FriendsError.offline
        }
        guard let code = (a as? HTTPURLResponse)?.statusCode, (200..<300).contains(code) else { throw FriendsRefusal.read(d) }
        return d
    }
}
