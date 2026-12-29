import Combine
import Foundation
import StoreKit

/// 22.12 (владелец): всегда открыты первые три украшения каждого вида. Ретро-квест открывает все остальные украшения (и ретро),
/// кисти и фоны показа; разовая покупка всего приложения — навсегда это же и две особые ёлки. Подписки нет.
/// Старый товар «3-day Trial» с нулевой ценой больше не предлагаем; уже начатые им дни досчитываются. Что куплено, решает StoreKit;
/// в Связке ключей — только копия, чтобы открыться сразу и без сети. Дни идут от даты покупки: переустановка и «Восстановить» новых не дают.
/// 23.12 р6 (владелец): новая модель с первой сборки Unlock.firstNewBuild. Одиночный режим: ретро, сердечки, кисти и фоны — разовая покупка
/// или ретро-квест (всем); 3 дополнительные ёлки — только покупка. «С друзьями»: ретро и сердечки — только покупка (и старым), сервер проверяет.
/// Старым (AppTransaction.originalAppVersion меньше) в одиночном ещё открыто то, что было: начатые 3 дня, первые три каждого вида на ретро-ёлке и в сердечках.
/// TestFlight и песочница — новый пользователь; «как старый» — скрытое долгое касание номера версии в шестерёнке (не в App Store)
@MainActor
final class Shop: ObservableObject {
    static let shared = Shop()
    static let fullID = Unlock.fullID, trialID = Unlock.productBundleID + ".trial3"
    /// настройка: окно «3 дня закончились» уже показывали
    static let endSeen = "pay.seen.end"

    @Published private(set) var stage: TrialClock.Stage
    /// ретро-квест пройден: все украшения, кисти и фоны открыты навсегда (Связка ключей — переживает переустановку). Ёлки квест не открывает
    @Published private(set) var questDone: Bool
    /// цена в деньгах страны покупателя; nil — App Store ещё не ответил, цифру не показываем
    @Published private(set) var price: String?
    @Published private(set) var busy = false
    /// строка под кнопкой: «не получилось», «ждёт подтверждения»
    @Published var note: String?
    /// App Store уже сказал, куплено ли приложение
    private(set) var known = false
    /// старый пользователь: впервые установил до новой модели (или тестер включил «как старый»)
    @Published private(set) var legacy: Bool
    /// TestFlight, песочница или отладка: виден тестовый переключатель «старый пользователь»
    @Published private(set) var tester: Bool
    /// только что купили или восстановили: открытое на несколько секунд слегка подсвечено
    @Published private(set) var glow = false
    /// р7: StoreKit в этом запуске подтвердил действительную покупку всего приложения (Transaction.currentEntitlements, проверенная,
    /// не отозванная). Копия в Связке ключей сюда не входит — по ней выбор ёлки «С друзьями» не открывается
    @Published private(set) var owned = false
    /// где сделана подтверждённая покупка: "Production" — App Store, "Sandbox" — TestFlight или песочница, "Xcode" — отладка; nil — покупки нет
    @Published private(set) var boughtIn: String?
    /// что сказал App Store о первой установке (Связка ключей — копия, чтобы не ждать)
    private var bornOld: Bool
    private var glowTask: Task<Void, Never>?
    private static let testOldKey = "test.legacy"

    private typealias Deal = StoreKit.Transaction
    private var product: Product?
    private var trial: Product?
    /// когда App Store оформил бесплатные дни; nil — ещё не начинали
    private var begun: Date?
    private var full: Bool
    private var clock: SteadyClock
    /// номер последней покупки: ответ, запрошенный до неё, уже устарел
    private var turn = 0
    private var updates: Task<Void, Never>?
    private var alarm: Task<Void, Never>?
    private static let fullKey = "full", daysKey = "days", seenKey = "seen", lostKey = "lost", questKey = "quest", oldKey = "legacy"

    /// не автотест: App Store и Связка ключей настоящие
    private var live: Bool { updates != nil }

    private init() {
        #if DEBUG
        // автотест со снимками: App Store не трогаем, вид окна задаёт сам тест
        if let d = Demo.shop {
            questDone = d.quest; begun = nil; full = d.stage == .full; clock = SteadyClock(seen: nil); stage = d.stage; price = d.price; known = true
            bornOld = Demo.old; legacy = Demo.old; tester = false
            owned = d.stage == .full; boughtIn = owned ? "Xcode" : nil
            return
        }
        #endif
        questDone = Vault.read(Self.questKey) != nil
        begun = Self.date(Self.daysKey)
        full = Vault.read(Self.fullKey) != nil
        clock = SteadyClock(seen: begun == nil ? nil : Self.date(Self.seenKey))
        stage = .fresh
        bornOld = Vault.read(Self.oldKey) == "1"
        #if DEBUG
        tester = true
        #else
        tester = false
        #endif
        legacy = bornOld
        updates = Task { [weak self] in
            for await r in Deal.updates {
                guard case .verified(let t) = r else { continue }
                self?.take(t)
                await t.finish()
                // деньги вернули, но могла остаться другая, действующая покупка
                if t.revocationDate != nil { await self?.refresh() }
            }
        }
        count()
        Task { await learn() }
    }

    private static func date(_ key: String) -> Date? { Vault.read(key).flatMap(Double.init).map(Date.init(timeIntervalSinceReferenceDate:)) }
    private static func keep(_ key: String, _ d: Date?) { Vault.write(key, d.map { String($0.timeIntervalSinceReferenceDate) }) }

    /// особые ёлки открыты: только разовая покупка всего приложения
    var paid: Bool { Unlock.trees(stage) }
    /// одиночный режим: ретро, сердечки, кисти и фоны закрыты. Открывает покупка или квест; старым ещё начатые 3 дня
    var limited: Bool { !Unlock.solo(legacy: legacy, quest: questDone, stage) }
    /// «С друзьями»: ретро и сердечки закрыты, пока нет покупки (и старым)
    var friendsLimited: Bool { !Unlock.friends(stage) }
    /// ретро-квест в одиночном режиме — всем
    var questOffered: Bool { Unlock.questOffered(legacy: legacy) }
    /// р7: «С друзьями» — страница «Выберите ёлку» и особые ёлки: только подтверждённая StoreKit покупка (не квест, не старый, не копия)
    var picks: Bool { Unlock.pick(owned: owned, stage) }
    /// р7: замочек на сердечке и 4 ретро-кнопках — только читать. friends: режим «С друзьями» (там открывает только покупка)
    func locked(friends: Bool) -> Bool { Unlock.locked(friends: friends, legacy: legacy, quest: questDone, stage) }

    /// р7: спросить StoreKit прямо сейчас, есть ли действительная покупка всего приложения. Список прав хранится на телефоне —
    /// ответ быстрый и без сети. Возвращает picks. Связку ключей не читает: старая копия «куплено» выбор ёлки не открывает
    @discardableResult func confirm() async -> Bool {
        guard live else { return picks }
        var ok = false, env: String?
        for await r in Deal.currentEntitlements {
            let t: Deal, verified: Bool
            switch r {
            case .verified(let v): t = v; verified = true
            case .unverified(let v, _): t = v; verified = false
            }
            if Unlock.owns(product: t.productID, verified: verified, revoked: t.revocationDate != nil) { ok = true; env = t.environment.rawValue }
        }
        own(ok, env)
        if ok { set(full: true); count() }
        // TestFlight и песочница: StoreKit покупку этого Apple ID не подтвердил — копия в Связке ключей ничего не открывает
        else if full, !Unlock.keepsCopy(tester: tester, owned: false) { set(full: false); count() }
        return picks
    }

    private func own(_ on: Bool, _ env: String?) {
        if owned != on { owned = on }
        let e = on ? env : nil
        if boughtIn != e { boughtIn = e }
    }

    /// тестовый переключатель «старый пользователь» (только TestFlight и отладка)
    var testOld: Bool { UserDefaults.standard.bool(forKey: Self.testOldKey) }
    func setTestOld(_ on: Bool) {
        guard tester else { return }
        UserDefaults.standard.set(on, forKey: Self.testOldKey)
        decide()
    }

    /// кто это: старый или новый. App Store отвечает про первую установку; в песочнице (TestFlight) номер не настоящий — новый
    func learn() async {
        guard live, let r = try? await AppTransaction.shared else { decide(); return }
        guard case .verified(let a) = r else { decide(); return }
        let test = a.environment != .production
        #if DEBUG
        tester = true
        #else
        if tester != test { tester = test }
        #endif
        if !test {
            bornOld = Unlock.legacy(original: a.originalAppVersion)
            Vault.write(Self.oldKey, bornOld ? "1" : "0")
        } else {
            bornOld = false
        }
        decide()
        // TestFlight и песочница узнались только сейчас: сверить копию «куплено» с StoreKit (Unlock.keepsCopy)
        if test { await confirm() }
    }

    private func decide() {
        let now = tester ? testOld : bornOld
        if legacy != now { legacy = now }
    }

    /// подписанная App Store покупка всего приложения (JWS) — для сервера «С друзьями». Берётся свежей перед запросом, на диск не пишется. nil — покупки нет
    func pass() async -> String? {
        guard stage == .full, live, let r = await Deal.latest(for: Self.fullID) else { return nil }
        guard case .verified(let t) = r, t.revocationDate == nil else { return nil }
        return r.jwsRepresentation
    }

    /// ретро-квест пройден: все украшения, кисти и фоны навсегда. Ёлки остаются закрытыми
    func openDecor() {
        guard !questDone else { return }
        if live { Vault.write(Self.questKey, "1") }
        questDone = true
    }

    /// при каждом входе в приложение: что куплено и какая цена
    func refresh() async {
        guard live else { return }
        await confirm()
        // пока спрашивали, пришла новая покупка — спросить ещё раз
        var found = await ask()
        if found == nil { found = await ask() }
        if let found { put(found) }
        count()
        known = true
        let gone = found.map(missing) ?? false
        if found != nil, !gone, Vault.read(Self.lostKey) != nil { Vault.write(Self.lostKey, nil) }
        guard gone || product == nil || trial == nil else { return }
        // нет сети — пустой ответ ничего не значит, доступ остаётся
        guard await load(), gone, let again = await ask() else { return }
        put(again)
        settle(again)
        count()
    }

    /// другой аккаунт App Store: покупки нет и через сутки — доступ снимается
    private func settle(_ found: [String: Deal]) {
        let now = clock.now()
        guard missing(found) else { Vault.write(Self.lostKey, nil); return }
        guard let since = Self.date(Self.lostKey) else { Self.keep(Self.lostKey, now); return }
        guard TrialClock.isLost(since: since, now: now) else { return }
        if found[Self.fullID] == nil { set(full: false) }
        if found[Self.trialID] == nil { set(begun: nil) }
        Vault.write(Self.lostKey, nil)
    }

    /// записано у нас, а StoreKit об этом не знает
    private func missing(_ found: [String: Deal]) -> Bool {
        (full && found[Self.fullID] == nil) || (begun != nil && found[Self.trialID] == nil)
    }

    /// что StoreKit знает об обеих покупках, вместе с возвращёнными; nil — ответу верить нельзя
    private func ask() async -> [String: Deal]? {
        let was = turn
        var found: [String: Deal] = [:]
        for await r in Deal.currentEntitlements {
            // неподтверждённые бесплатные дни не мешают верной покупке
            if case .unverified(let t, _) = r, t.productID == Self.trialID { continue }
            guard case .verified(let t) = r else { return nil }
            found[t.productID] = t
        }
        // возвращённых в списке прав нет
        for id in [Self.fullID, Self.trialID] where found[id] == nil {
            guard let r = await Deal.latest(for: id) else { continue }
            guard case .verified(let t) = r else { if id == Self.trialID { continue }; return nil }
            found[id] = t
        }
        return Task.isCancelled || was != turn ? nil : found
    }

    /// «удалить все данные»: и покупка, и начатые дни остаются; окно «дни закончились» второй раз не нужно
    func restart() {
        guard live else { return }
        count()
        if stage == .ended { UserDefaults.standard.set(true, forKey: Self.endSeen) }
    }

    /// true — App Store ответил
    @discardableResult private func load() async -> Bool {
        guard let list = try? await Product.products(for: [Self.fullID, Self.trialID]), !list.isEmpty else { return false }
        for p in list {
            if p.id == Self.trialID { trial = p; continue }
            product = p
            if p.displayPrice != price { price = p.displayPrice }
        }
        return true
    }

    private func take(_ t: Deal) {
        turn += 1
        // покупка или возврат денег прямо сейчас (транзакция уже проверена)
        if t.productID == Self.fullID { own(Unlock.owns(product: t.productID, verified: true, revoked: t.revocationDate != nil), t.environment.rawValue) }
        put([t.productID: t])
        count()
    }

    private func put(_ found: [String: Deal]) {
        for t in found.values { clock.see(t.signedDate) }
        if let t = found[Self.fullID] { set(full: t.revocationDate == nil) }
        // отозванные дни — закончились
        if let t = found[Self.trialID] { set(begun: t.revocationDate == nil ? t.originalPurchaseDate : .distantPast) }
    }

    private func set(full on: Bool) {
        guard full != on else { return }
        full = on
        Vault.write(Self.fullKey, on ? "1" : nil)
    }

    private func set(begun d: Date?) {
        guard begun != d else { return }
        begun = d
        Self.keep(Self.daysKey, d)
    }

    /// приложение уходит с экрана: запомнить, который час
    func tick() { if live { count() } }

    /// сверить срок и поставить будильник ровно на его конец
    private func count() {
        let now = clock.now(), s = TrialClock.stage(started: begun, full: full, now: now)
        if s != stage {
            // купили или восстановили сейчас (а не узнали при запуске): открытое ненадолго подсвечено
            if s == .full, known { light() }
            stage = s
        }
        if live, begun != nil, !full { Self.keep(Self.seenKey, now) }
        alarm?.cancel()
        guard case .trial(let end) = s else { return }
        alarm = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSince(now)) + 0.1))
            if !Task.isCancelled { self?.count() }
        }
    }

    private func light() {
        glowTask?.cancel()
        glow = true
        glowTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            if !Task.isCancelled { self?.glow = false }
        }
    }

    /// один платёж навсегда
    func buy() async {
        guard !busy, stage != .full else { return }
        busy = true; note = nil
        defer { busy = false }
        if product == nil {
            // цена пришла — окно показало её на кнопке, покупает второе нажатие
            await load()
            if product == nil { note = L("pay.failed") }
            return
        }
        guard let p = product else { return }
        await finish(pay(p))
    }

    private func finish(_ r: Outcome) {
        switch r {
        case .done: if !limited { Haptics.ok() }
        case .failed: note = L("pay.failed")
        case .pending: note = L("pay.pending")
        case .cancelled: break
        }
    }

    /// вернуть купленное. Бесплатные дни возвращаются со своей прежней датой, новых не будет
    func restore() async {
        guard !busy, live else { return }
        busy = true; note = nil
        defer { busy = false }
        let fresh = stage == .fresh
        do { try await AppStore.sync() } catch StoreKitError.userCancelled { return } catch { note = L("pay.failed"); return }
        await refresh()
        switch stage {
        case .full: Haptics.ok()
        case .trial where fresh: Haptics.ok()
        default: note = L("pay.nothing")
        }
    }

    private enum Outcome { case done, pending, cancelled, failed }

    private func pay(_ p: Product) async -> Outcome {
        guard let r = try? await p.purchase() else { return .failed }
        switch r {
        case .success(.verified(let t)):
            clock.trust(t.signedDate)
            take(t)
            await t.finish()
            return .done
        case .success: return .failed
        case .pending: return .pending
        case .userCancelled: return .cancelled
        @unknown default: return .failed
        }
    }
}
