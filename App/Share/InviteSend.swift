import SwiftUI
import UIKit

/// 23.12 (владелец): отправка приглашения в ёлку с друзьями прямо в выбранный мессенджер (порядок и адреса — SendRule).
/// KakaoTalk и LINE — карточкой с открыткой ёлки и кнопкой-ссылкой (готовые модули KakaoCard, LineCard; ссылка и текст — ShareCard,
/// в комнате это код и [настроенный backend]/<код>). WhatsApp, Сообщения — окно сообщения уже с приглашением и ссылкой.
/// Instagram, TikTok, Facebook текст из адреса не берут: приглашение копируется, строка «скопировано — вставьте» видна миг, потом мессенджер.
/// Facebook: есть Messenger — ссылка уходит в Messenger сама. Мессенджера нет на телефоне или он не открылся — меню iPhone «Поделиться» с тем же текстом.
/// Установлен ли — canOpenURL, схемы в LSApplicationQueriesSchemes (App/Info.plist)
@MainActor
final class InviteSend: ObservableObject {
    static let shared = InviteSend()

    /// идёт отправка (готовится открытка для KakaoTalk или LINE): другие нажатия ждут
    @Published private(set) var busy: String?
    /// «Приглашение скопировано — вставьте в чат»
    @Published private(set) var pasted = false

    private init() {}

    /// страна как у квеста: App Store, запасной — регион телефона
    static var region: String? { RetroQuest.region }
    /// значки кнопки и шторки: только те, чья официальная картинка есть в приложении (Сообщения — значок iPhone)
    static var button: [String] { SendRule.button(region).filter(hasIcon) }
    static var sheet: [String] { SendRule.sheet(region).filter(hasIcon) }
    static func hasIcon(_ id: String) -> Bool { id == "messages" || ArtStore.shared.url("ui/share/\(id)") != nil }

    static func name(_ id: String) -> String {
        switch id {
        case "messages": return L("share.messages")
        default: return RetroQuest.name(id)
        }
    }

    /// схемы для проверки «установлен ли» (все есть в LSApplicationQueriesSchemes)
    private static func probes(_ id: String) -> [String] {
        switch id {
        case "line": return ["line://"]
        case "kakaotalk": return ["kakaotalk://"]
        case "instagram": return ["instagram://"]
        case "tiktok": return ["snssdk1233://", "tiktok://"]
        case "whatsapp": return ["whatsapp://"]
        case "facebook": return ["fb-messenger://", "fb://"]
        default: return []
        }
    }

    private static func can(_ s: String) -> Bool { URL(string: s).map { UIApplication.shared.canOpenURL($0) } ?? false }

    /// мессенджер есть на телефоне (Сообщения есть на каждом iPhone)
    static func installed(_ id: String) -> Bool { id == "messages" || probes(id).contains(where: can) }

    /// приглашение: строка с кодом и ссылка на ёлку
    static func text(_ code: String) -> String {
        String(format: L("friends.share"), FriendsCode.spaced(code)) + "\n" + FriendsCode.link(code)
    }

    /// меню iPhone «Поделиться»: одна строка текста и ссылка — так её принимают все
    static func system(_ code: String) { ShareSheet.show([text(code)]) }

    func send(_ id: String, code: String) {
        guard busy == nil else { return }
        let text = Self.text(code)
        guard Self.installed(id) else { Self.system(code); return }
        busy = id
        let mine = UUID()
        turn = mine
        // Kakao не ответил (его SDK может молчать без сети): через 25 с значки снова нажимаются, поздний ответ уже ничего не делает
        Task {
            try? await Task.sleep(nanoseconds: Self.patience)
            if turn == mine { turn = nil; busy = nil }
        }
        Task {
            let ok = await open(id, code: code, text: text)
            guard turn == mine else { return }
            turn = nil
            busy = nil
            if !ok { Self.system(code) }
        }
    }

    /// текущая отправка: её ответ ещё ждут
    private var turn: UUID?
    /// сколько ждать мессенджер, нс
    static let patience: UInt64 = 25_000_000_000

    private func open(_ id: String, code: String, text: String) async -> Bool {
        switch id {
        case "kakaotalk":
            guard let card = await FriendCard.make() else { return false }
            return await KakaoCard.send(card)
        case "line":
            if let card = await FriendCard.make(), await LineCard.send(card) { return true }
            return await go(SendRule.url(id, text: text))
        case "facebook" where Self.can("fb-messenger://"):
            var allowed = CharacterSet.urlQueryAllowed
            allowed.remove(charactersIn: "&+=?#/:")
            return await go(FriendsCode.link(code).addingPercentEncoding(withAllowedCharacters: allowed).map { "fb-messenger://share?link=" + $0 })
        default:
            if SendRule.pastes(id) { return await paste(id, text: text) }
            return await go(SendRule.url(id, text: text))
        }
    }

    /// Instagram, TikTok, Facebook: приглашение в буфер, короткая строка «вставьте», потом мессенджер — сразу чаты, где можно
    private func paste(_ id: String, text: String) async -> Bool {
        let doors: [String]
        switch id {
        case "instagram": doors = ["instagram://direct-inbox", "instagram://app"]
        case "tiktok": doors = ["snssdk1233://", "tiktok://"]
        default: doors = ["fb://"]
        }
        guard let door = doors.first(where: Self.can) else { return false }
        UIPasteboard.general.string = text
        Haptics.ok()
        withAnimation(.easeOut(duration: 0.15)) { pasted = true }
        try? await Task.sleep(nanoseconds: 1_100_000_000)
        var ok = await go(door)
        if !ok, let last = doors.last, last != door, Self.can(last) { ok = await go(last) }
        withAnimation(.easeOut(duration: 0.3)) { pasted = false }
        return ok
    }

    private func go(_ s: String?) async -> Bool {
        guard let s, let u = URL(string: s) else { return false }
        return await UIApplication.shared.open(u)
    }
}
