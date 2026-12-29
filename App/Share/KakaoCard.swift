import UIKit
#if canImport(KakaoSDKShare)
import KakaoSDKCommon
import KakaoSDKTemplate
import KakaoSDKShare
#endif

// KakaoTalk: карточка с картинкой ёлки и кнопкой приглашения через собственное приложение Kakao Developers.
// Native App Key — настройка экспорта (Info.plist KakaoAppKey), схема callback kakao<ключ>.
// Подтверждение отправки — собственный webhook Kakao, share_id UUID; ShareProof спрашивает настроенный сервер.
// На iOS-платформе Kakao зарегистрируйте bundle ID экспортированного приложения.
// Без действительной настройки, пакета Kakao или сети — false; открывается стандартное меню iPhone «Поделиться».
// Admin Key и другие серверные секреты в клиент не класть никогда.

@MainActor
enum KakaoCard {
    #if canImport(KakaoSDKShare)
    private static var started = false
    /// Native App Key ёлки из Info.plist (KakaoAppKey); пусто — карточки нет
    private static var key: String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "KakaoAppKey") as? String,
              value.range(of: #"^[A-Fa-f0-9]{32}$"#, options: .regularExpression) != nil else { return nil }
        return value
    }

    /// true — KakaoTalk открыт с карточкой; false — не вышло (нет ключа, нет KakaoTalk, нет сети): вызывающий идёт меню iPhone
    static func send(_ img: UIImage) async -> Bool {
        // нет KakaoTalk — сразу false, без загрузки картинки на сервер Kakao (схема kakaotalk есть в LSApplicationQueriesSchemes)
        guard let talk = URL(string: "kakaotalk://"), UIApplication.shared.canOpenURL(talk) else { return false }
        guard let target = ShareCard.link, start(), let small = await fit(img), let pic = await upload(small) else { return false }
        let link = Link(webUrl: target, mobileWebUrl: target)
        let card = FeedTemplate(
            content: Content(title: ShareCard.text, imageUrl: pic.url, imageWidth: pic.width, imageHeight: pic.height, link: link),
            buttons: [Button(title: ShareCard.button, link: link)])
        let id = UUID().uuidString.lowercased()
        guard let url = await talkURL(card, id: id), await UIApplication.shared.open(url) else { return false }
        ShareProof.shared.sent("kakaotalk", id: id)
        return true
    }

    private static func start() -> Bool {
        if started { return true }
        guard let key else { return false }
        KakaoSDK.initSDK(appKey: key)
        started = true
        return true
    }

    /// Kakao принимает файл до 5 МБ: уменьшается только копия для карточки
    private static func fit(_ img: UIImage) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { () -> UIImage? in
            for side in [CGFloat(1254), 1080, 800] {
                if let out = ShareCard.scaled(img, side: side), let png = out.pngData(), png.count < 4_800_000 { return out }
            }
            return nil
        }.value
    }

    private static func upload(_ img: UIImage) async -> (url: URL, width: Int, height: Int)? {
        await withCheckedContinuation { done in
            ShareApi.shared.imageUpload(image: img) { result, _ in
                let i = result?.infos.original
                done.resume(returning: i.map { (url: $0.url, width: $0.width, height: $0.height) })
            }
        }
    }

    /// share_id уходит в serverCallbackArgs: Kakao вернёт его вебхуку после отправки
    private static func talkURL(_ card: FeedTemplate, id: String) async -> URL? {
        await withCheckedContinuation { done in
            // pickerExtras: nil — явно новый вариант: старый (shareType/limit) в Kakao 2.30 устарел и дал бы предупреждение
            ShareApi.shared.shareDefault(templatable: card, serverCallbackArgs: ["share_id": id], pickerExtras: nil) { result, _ in
                done.resume(returning: result?.url)
            }
        }
    }
    #else
    /// модуль Kakao не подключён — карточки нет, кнопка идёт меню iPhone
    static func send(_ img: UIImage) async -> Bool { false }
    #endif
}
