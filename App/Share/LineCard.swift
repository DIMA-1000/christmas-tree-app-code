import UIKit

// LINE: карточка через собственное LIFF-приложение и собственный backend (server/line).
// Экспорт не привязан к существующему LINE-каналу. Настройте LineLIFFID и LineShareAPIBase в Info.plist.
// Изображение передаётся настроенному серверу, share_id UUID выдаёт сервер; LINE открывает LIFF с путём /tree.
// Без настройки, LINE, сети или ответа сервера — false: стандартное меню iPhone, отправка не подтверждена.

@MainActor
enum LineCard {
    /// Публичный LIFF ID собственного приложения. Пустая/неразрешённая настройка отключает карточки.
    static var liff: String {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "LineLIFFID") as? String,
              value.range(of: #"^[0-9]+-[A-Za-z0-9_-]+$"#, options: .regularExpression) != nil else { return "" }
        return value
    }
    /// Путь страницы ёлки в собственном LIFF.
    private static let page = "tree"
    private static var api: URL? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "LineShareAPIBase") as? String,
              let parts = URLComponents(string: value), parts.scheme?.lowercased() == "https",
              let host = parts.host, !host.isEmpty, parts.user == nil, parts.password == nil,
              parts.query == nil, parts.fragment == nil else { return nil }
        return parts.url
    }

    /// true — LINE открыт с выбором друга; false — не вышло: вызывающий идёт меню iPhone
    static func send(_ img: UIImage) async -> Bool {
        guard !liff.isEmpty, api != nil, let link = ShareCard.link, let app = URL(string: "line://"), UIApplication.shared.canOpenURL(app) else { return false }
        guard let pic = await jpeg(img), let id = await upload(pic, link: link),
              let url = URL(string: "https://liff.line.me/\(liff)/\(page)?s=\(id)") else { return false }
        // только в приложении LINE: страница LIFF в Safari выбора друга не покажет
        guard await UIApplication.shared.open(url, options: [.universalLinksOnly: true]) else { return false }
        ShareProof.shared.sent("line", id: id)
        return true
    }

    private struct Pic: Sendable {
        let data: Data
        let width: Int
        let height: Int
    }

    /// копия для карточки: LINE показывает картинку до 1024 точек
    private static func jpeg(_ img: UIImage) async -> Pic? {
        await Task.detached(priority: .userInitiated) { () -> Pic? in
            guard let out = ShareCard.scaled(img, side: 1024), let d = out.jpegData(compressionQuality: 0.9) else { return nil }
            return Pic(data: d, width: Int(out.size.width * out.scale), height: Int(out.size.height * out.scale))
        }.value
    }

    private struct Answer: Decodable { let id: String }

    private static func upload(_ p: Pic, link: URL) async -> String? {
        guard let base = api else { return nil }
        let url = base.appendingPathComponent("up")
        let body: [String: Any] = ["img": p.data.base64EncodedString(), "w": p.width, "h": p.height,
                                   "link": link.absoluteString, "text": ShareCard.text, "button": ShareCard.button]
        var r = URLRequest(url: url, timeoutInterval: 20)
        r.httpMethod = "POST"
        r.setValue("tree", forHTTPHeaderField: "x-app")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (data, resp) = try? await URLSession.shared.data(for: r), (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return (try? JSONDecoder().decode(Answer.self, from: data))?.id
    }
}
