import StoreKit
import SwiftUI

/// 22.12 (владелец): ретро-квест для друзей. 7 значков во всех странах (KakaoTalk, LINE, Instagram, TikTok, WhatsApp, Facebook, YouTube Shorts).
/// Япония и Корея — любые 4 разных места, и среди них хотя бы одна подтверждённая сервером отправка через KakaoTalk или LINE (ShareProof);
/// остальные страны — любые 3 разных места, считается нажатие. Бесплатно всегда первые 3 украшения каждого вида; квест открывает
/// все остальные украшения (и ретро), кисти и фоны показа; особые ёлки — только разовая покупка. Открыл — салют из Тихой камеры и надпись.
/// Условие — QuestRule (App/Core/Unlock.swift)
@MainActor
final class RetroQuest: ObservableObject {
    static let shared = RetroQuest()
    private static let key = "quest.pressed"

    /// куда уже отправляли
    @Published private(set) var pressed: Set<String>
    /// салют на весь экран: квест только что пройден
    @Published var party = false
    /// идёт отправка (готовится открытка, грузится картинка LINE или Kakao): другие нажатия ждут, на значке — маленький индикатор
    @Published private(set) var busy: String?

    private init() {
        pressed = Set(UserDefaults.standard.stringArray(forKey: Self.key) ?? [])
        // страна App Store спрашивается один раз при запуске (async) и запоминается
        Task { Self.store = await Storefront.current?.countryCode }
        #if DEBUG
        // автотест со снимками: «-questparty» — салют квеста сразу при запуске
        if ProcessInfo.processInfo.arguments.contains("-questparty") { party = true }
        #endif
    }

    /// страна App Store ("JPN", "KOR"); nil — App Store ещё не ответил
    private static var store: String?
    /// страна для квеста: сначала App Store (регион в Настройках iPhone меняется одним касанием), запасной — регион телефона.
    /// JP и KR — строгое условие
    static var region: String? { QuestRule.region(store: store, phone: Locale.current.region?.identifier) }
    /// сколько разных мест нужно здесь
    static var need: Int { QuestRule.need(region) }

    /// порядок по стране телефона: Япония — LINE первым, Корея — KakaoTalk, остальные — WhatsApp.
    /// Значок показывается, только если его картинка есть в приложении
    static var places: [String] { QuestRule.order(region).filter { ArtStore.shared.url("ui/share/\($0)") != nil } }

    static func name(_ id: String) -> String {
        switch id {
        case "line": return "LINE"
        case "kakaotalk": return "KakaoTalk"
        case "tiktok": return "TikTok"
        case "whatsapp": return "WhatsApp"
        case "youtube": return "YouTube Shorts"
        case "facebook": return "Facebook"
        default: return "Instagram"
        }
    }

    /// «Удалить все данные»: куда отправляли — забыть и в памяти (настройки уже стёрты)
    func reset() {
        pressed = []
        party = false
        busy = nil
    }

    private var confirmed: Set<String> { Set(QuestRule.proven.filter { ShareProof.shared.isConfirmed($0) }) }
    /// значок с галочкой: нажимали или сервер подтвердил
    func sent(_ id: String) -> Bool { pressed.contains(id) || (QuestRule.proven.contains(id) && ShareProof.shared.isConfirmed(id)) }
    /// сколько разных мест уже есть (не больше нужного)
    var count: Int { min(QuestRule.places(pressed, confirmed: confirmed).count, Self.need) }
    /// Япония и Корея: подтверждённой отправки через LINE или KakaoTalk ещё нет
    var asksProof: Bool { QuestRule.asksProof(confirmed: confirmed, region: Self.region) }
    private var passed: Bool { QuestRule.passed(pressed, confirmed: confirmed, region: Self.region) }

    /// кнопка нажата: открытка или ролик — в меню iPhone (KakaoTalk и LINE — своей карточкой). Повторное нажатие того же места не считается.
    /// Условие уже выполнено — всё записано в Связку ключей до отправки: из меню человек может уйти в LINE или Instagram,
    /// и iPhone закроет приложение. Иначе, когда человек вернулся, — спросить сервер о LINE и KakaoTalk. Салют — один раз, приложение снова на экране
    func send(_ id: String, close: @escaping () -> Void) {
        // повторное нажатие во время отправки — не считается: иначе параллельные загрузки и несколько окон LINE
        guard busy == nil else { return }
        busy = id
        pressed.insert(id)
        UserDefaults.standard.set(pressed.sorted(), forKey: Self.key)
        let done = open()
        Task {
            await Self.post(id)
            busy = nil
            // салют — после меню «Отправить», иначе его не видно
            try? await Task.sleep(nanoseconds: 400_000_000)
            while ShareSheet.isOpen || !Self.onScreen { try? await Task.sleep(nanoseconds: 300_000_000) }
            if done { celebrate(close); return }
            await recheck(close: close)
        }
    }

    /// вернулись в приложение или открыли страницу квеста: Япония и Корея — спросить сервер, подтвердилась ли отправка через LINE или KakaoTalk
    /// (ShareProof сам спрашивает до трёх раз с паузой)
    func recheck(close: (() -> Void)? = nil) async {
        guard Shop.shared.limited, QuestRule.strict(Self.region) else { return }
        await ShareProof.shared.refresh()
        proved(close: close)
    }

    /// сервер подтвердил LINE или KakaoTalk (ShareProof проверяет и сам при каждом возврате приложения): условие могло выполниться
    func proved(close: (() -> Void)?) { if open() { celebrate(close) } }

    /// условие выполнено — все украшения, кисти и фоны навсегда; true — открыли только что
    private func open() -> Bool {
        guard Shop.shared.limited, passed else { return false }
        Shop.shared.openDecor()
        return true
    }

    private func celebrate(_ close: (() -> Void)?) {
        Task {
            close?()
            try? await Task.sleep(nanoseconds: 450_000_000)
            Haptics.ok()
            withAnimation(.easeOut(duration: 0.3)) { party = true }
        }
    }

    /// приложение на экране, а не ушло в LINE или Instagram
    private static var onScreen: Bool { UIApplication.shared.connectedScenes.contains { $0.activationState == .foregroundActive } }

    /// 22.12 (владелец): что уходит. KakaoTalk и LINE — карточка с открыткой и кнопкой (App/Share), если ключ задан и приложение есть.
    /// Остальное (и Kakao/LINE без карточки) — меню iPhone «Поделиться»: последний ролик «С друзьями», если он есть;
    /// нет ролика — открытка, а для YouTube Shorts (берёт только видео) — открытка роликом. Ссылку на App Store добавляет ShareSheet
    private static func post(_ id: String) async {
        if id == "kakaotalk" || id == "line", let card = await FriendCard.make() {
            if id == "kakaotalk", await KakaoCard.send(card) { return }
            if id == "line", await LineCard.send(card) { return }
            let item: Any = FriendsFilm.last ?? card
            ShareSheet.show([item])
            return
        }
        if let film = FriendsFilm.last { ShareSheet.show([film]); return }
        if id == "youtube", let clip = await FriendCard.film() { ShareSheet.show([clip]); return }
        guard let card = await FriendCard.make() else { return }
        ShareSheet.show([card])
    }
}
