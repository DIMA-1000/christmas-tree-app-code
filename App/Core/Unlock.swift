import Foundation

/// 22.12 (владелец): что чем открывается. Чистый расчёт, без StoreKit и экрана — его проверяет Tests/main.swift.
/// Бесплатно всегда первые 3 украшения каждого вида. Ретро-квест открывает все остальные украшения (и ретро), кисти и фоны показа.
/// Особые ёлки Crystal Idol и Candy Idol — только разовая покупка всего приложения; она же открывает и все украшения
enum Unlock {
    /// особые ёлки: только покупка
    static func trees(_ s: TrialClock.Stage) -> Bool { s == .full }

    /// украшения сверх первых трёх каждого вида, кисти и фоны: квест, покупка или ещё идущие старые бесплатные дни
    static func decor(quest: Bool, _ s: TrialClock.Stage) -> Bool {
        if quest { return true }
        switch s {
        case .full, .trial: return true
        case .fresh, .ended: return false
        }
    }

    /// 23.12 р6 (владелец): первая сборка с новой моделью покупки. Кто впервые установил приложение раньше неё (AppTransaction.originalAppVersion
    /// меньше), — «старый»: в одиночном режиме у него открыто всё, что было (начатые 3 дня, первые три каждого вида на ретро-ёлке и в сердечках).
    /// В App Store была только сборка 28 (5.0.1), поэтому граница — 29: верно при любом номере сборки 5.0.2 (49, 50 и дальше).
    /// Проверяющий №2: при 50 сборка 49 в магазине сделала бы всех новых «старыми»
    static let firstNewBuild = 29

    /// старый пользователь по номеру сборки первой установки. Номер не число (TestFlight и песочница дают «1.0») — новый
    static func legacy(original: String?) -> Bool {
        guard let o = original?.trimmingCharacters(in: .whitespaces), !o.contains("."), let n = Int(o) else { return false }
        return n < firstNewBuild
    }

    /// одиночный режим: ретро, сердечки, кисти и фоны. Всем — разовая покупка или ретро-квест; старым ещё и начатые 3 дня (как было)
    static func solo(legacy: Bool, quest: Bool, _ s: TrialClock.Stage) -> Bool {
        if s == .full || quest { return true }
        return legacy && decor(quest: false, s)
    }

    /// «С друзьями»: ретро и сердечки — только разовая покупка, и старым, и новым (сервер проверяет так же)
    static func friends(_ s: TrialClock.Stage) -> Bool { s == .full }

    /// товар: разовая покупка всего приложения
    static let productBundleID = Bundle.main.bundleIdentifier ?? "com.example.christmastree"
    static let fullID = productBundleID + ".full"

    /// р7 (владелец, сборка 50): эта транзакция — действительная покупка всего приложения. Только проверенная StoreKit
    /// (Transaction.currentEntitlements, .verified), именно товар fullID и не отозванная (деньги не вернули).
    /// Копия в Связке ключей, квест, старый пользователь, начатые 3 дня (trial3) покупкой не считаются
    static func owns(product: String, verified: Bool, revoked: Bool) -> Bool {
        verified && !revoked && product == fullID
    }

    /// р7: страница «Выберите ёлку» и особые ёлки «С друзьями» — только если StoreKit в этом запуске подтвердил покупку.
    /// Не купивший нажал «Создать» — сразу зелёная, без страницы выбора. Входящий по коду или ссылке ёлку не выбирает никогда
    static func pick(owned: Bool, _ s: TrialClock.Stage) -> Bool { owned && s == .full }

    /// р7: копия «куплено» в Связке ключей (переживает переустановку). В App Store держится, пока StoreKit не ответил (нет сети,
    /// другой аккаунт — снимается через сутки). В TestFlight и песочнице — только пока StoreKit подтверждает покупку этого Apple ID:
    /// иначе старая тестовая покупка с другого аккаунта или сборки открывала бы ретро и сердечки новому пользователю
    static func keepsCopy(tester: Bool, owned: Bool) -> Bool { owned || !tester }

    /// р7: замочек на сердечке и 4 ретро-кнопках (одна и та же проверка для экрана и логики). friends — режим «С друзьями»:
    /// там только покупка; в одиночном — покупка, ретро-квест, старым ещё начатые 3 дня
    static func locked(friends: Bool, legacy: Bool, quest: Bool, _ s: TrialClock.Stage) -> Bool {
        friends ? !Self.friends(s) : !solo(legacy: legacy, quest: quest, s)
    }

    /// решение раунда 3 (координатор р6): ретро-квест «Отправить друзьям» в одиночном режиме — всем, и старым, и новым; в «С друзьями» квеста нет
    static func questOffered(legacy: Bool) -> Bool { true }
}

/// Условие ретро-квеста. Япония и Корея (страна App Store, запасной — регион телефона): любые 4 разных места, и среди них хотя бы одна
/// подтверждённая сервером отправка через KakaoTalk или LINE. Остальные страны: любые 3 разных места, без подтверждения
enum QuestRule {
    /// места, чью отправку подтверждает сервер
    static let proven: Set<String> = ["kakaotalk", "line"]

    /// страна для квеста: страна App Store (StoreKit, "JPN"/"KOR") главнее региона телефона ("JP"/"KR"), его меняют в Настройках.
    /// Ответ — двухбуквенный для Японии и Кореи, иначе как есть
    static func region(store: String?, phone: String?) -> String? {
        switch store?.uppercased() {
        case "JPN", "JP": return "JP"
        case "KOR", "KR": return "KR"
        case nil, "": return phone
        default: return store
        }
    }

    /// Япония и Корея: нужна подтверждённая отправка
    static func strict(_ region: String?) -> Bool { region == "JP" || region == "KR" }

    /// сколько разных мест нужно
    static func need(_ region: String?) -> Int { strict(region) ? 4 : 3 }

    /// 7 значков во всех странах. Япония — LINE первым, Корея — KakaoTalk, остальные — WhatsApp
    static func order(_ region: String?) -> [String] {
        switch region {
        case "JP": return ["line", "instagram", "tiktok", "youtube", "kakaotalk", "whatsapp", "facebook"]
        case "KR": return ["kakaotalk", "instagram", "youtube", "tiktok", "line", "facebook", "whatsapp"]
        default: return ["whatsapp", "instagram", "tiktok", "youtube", "facebook", "line", "kakaotalk"]
        }
    }

    /// разные места, куда отправляли: подтверждённая сервером отправка тоже считается местом
    static func places(_ pressed: Set<String>, confirmed: Set<String>) -> Set<String> {
        pressed.union(confirmed.intersection(proven))
    }

    /// есть подтверждённая отправка через KakaoTalk или LINE
    static func proved(_ confirmed: Set<String>) -> Bool { !confirmed.isDisjoint(with: proven) }

    /// квест пройден
    static func passed(_ pressed: Set<String>, confirmed: Set<String>, region: String?) -> Bool {
        guard places(pressed, confirmed: confirmed).count >= need(region) else { return false }
        return !strict(region) || proved(confirmed)
    }

    /// Япония и Корея, подтверждения ещё нет: тихая подсказка «Нужна отправка через LINE или KakaoTalk» (видна сразу, а не после 4 мест)
    static func asksProof(confirmed: Set<String>, region: String?) -> Bool { strict(region) && !proved(confirmed) }
}
