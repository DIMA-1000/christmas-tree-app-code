import UIKit

/// Подтверждённая отправка через собственный KakaoTalk или LINE backend.
/// Для квеста в Японии и Корее нужно реальное подтверждение сервера.
/// Номер отправки UUID записывается после открытия карточки; webhook/LIFF сообщает подтверждение бэкенду.
/// ShareProofURL — собственная функция проверки на настроенном сервере (server/share-proof).
/// Без настройки, сети или ответа — не подтверждено. Квест читает isConfirmed; refresh() проверяет при возвращении в приложение.
@MainActor
final class ShareProof: ObservableObject {
    static let shared = ShareProof()
    /// подтверждённые места: "kakaotalk", "line" (навсегда: квест разовый)
    @Published private(set) var confirmed: Set<String>

    private static let doneKey = "share.proof.confirmed"
    private static let waitKey = "share.proof.pending"
    private static var ask: URL? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "ShareProofURL") as? String,
              let parts = URLComponents(string: value), parts.scheme?.lowercased() == "https",
              let host = parts.host, !host.isEmpty, parts.user == nil, parts.password == nil,
              parts.query == nil, parts.fragment == nil else { return nil }
        return parts.url
    }
    /// номер ждёт подтверждения не дольше недели и не больше 10 на место
    private static let keep: TimeInterval = 7 * 86_400
    private static let most = 10

    /// ожидающие номера: место → [номер: когда отправлен]
    private var pending: [String: [String: Double]]
    private var busy = false
    /// «Удалить все данные» во время запроса: ответ старого запроса уже не записывается
    private var generation = 0

    private init() {
        let d = UserDefaults.standard
        confirmed = Set(d.stringArray(forKey: Self.doneKey) ?? [])
        pending = (d.dictionary(forKey: Self.waitKey) as? [String: [String: Double]]) ?? [:]
        _ = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in await ShareProof.shared.refresh() }
        }
    }

    func isConfirmed(_ id: String) -> Bool { confirmed.contains(id) }

    /// «Удалить все данные»: подтверждения и ожидающие номера — забыть и в памяти (настройки уже стёрты)
    func reset() {
        generation += 1
        busy = false
        confirmed = []
        pending = [:]
    }

    /// карточка открыта (KakaoCard/LineCard): запомнить номер отправки до ответа сервера
    func sent(_ place: String, id: String) {
        guard place == "kakaotalk" || place == "line", Self.uuid(id) else { return }
        var list = pending[place] ?? [:]
        list[id] = Date().timeIntervalSince1970
        if list.count > Self.most {
            for old in list.sorted(by: { $0.value < $1.value }).prefix(list.count - Self.most) { list[old.key] = nil }
        }
        pending[place] = list
        save()
    }

    /// спросить сервер о последних отправках (после возврата в приложение). Kakao вызывает наш сервер через секунду-две
    /// после отправки, поэтому свежую отправку (до 10 минут) спрашиваем до 3 раз с паузой
    func refresh() async {
        guard Self.ask != nil, !busy else { return }
        busy = true
        let gen = generation
        defer { if gen == generation { busy = false } }
        for round in 0..<3 {
            drop()
            let ask = pending.filter { !confirmed.contains($0.key) && !$0.value.isEmpty }
            guard !ask.isEmpty else { return }
            let yes = await Self.check(ask.mapValues { Array($0.keys) })
            // пока ждали сервер, данные стёрли — подтверждение не возвращается
            guard gen == generation else { return }
            if let yes {
                for (place, ids) in yes where !ids.isEmpty && (place == "kakaotalk" || place == "line") {
                    confirmed.insert(place)
                    pending[place] = nil
                }
                save()
            }
            let now = Date().timeIntervalSince1970
            let fresh = pending.contains { !confirmed.contains($0.key) && $0.value.values.contains { now - $0 < 600 } }
            guard fresh, round < 2 else { return }
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard gen == generation else { return }
        }
    }

    /// убрать старые номера и места, уже подтверждённые
    private func drop() {
        let now = Date().timeIntervalSince1970
        for (place, list) in pending {
            let left = list.filter { now - $0.value < Self.keep }
            pending[place] = left.isEmpty || confirmed.contains(place) ? nil : left
        }
    }

    private func save() {
        let d = UserDefaults.standard
        d.set(confirmed.sorted(), forKey: Self.doneKey)
        d.set(pending, forKey: Self.waitKey)
    }

    private static func uuid(_ s: String) -> Bool { UUID(uuidString: s) != nil && s == s.lowercased() }

    private struct Answer: Decodable {
        let kakaotalk: [String]?
        let line: [String]?
    }

    /// POST {"kakaotalk": [номера], "line": [номера], "app": "tree"} → те же ключи, только подтверждённые номера
    private static func check(_ ask: [String: [String]]) async -> [String: [String]]? {
        guard let endpoint = Self.ask else { return nil }
        var body: [String: Any] = ask
        body["app"] = "tree"
        var r = URLRequest(url: endpoint, timeoutInterval: 10)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (data, resp) = try? await URLSession.shared.data(for: r), (resp as? HTTPURLResponse)?.statusCode == 200,
              let a = try? JSONDecoder().decode(Answer.self, from: data) else { return nil }
        // засчитываем только номера, о которых спрашивали
        var out: [String: [String]] = [:]
        out["kakaotalk"] = (a.kakaotalk ?? []).filter { (ask["kakaotalk"] ?? []).contains($0) }
        out["line"] = (a.line ?? []).filter { (ask["line"] ?? []).contains($0) }
        return out
    }
}
