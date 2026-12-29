import Foundation

/// 23.12 (владелец): куда отправить приглашение в ёлку с друзьями. На сиреневой кнопке «Отправить» — 5 официальных значков,
/// в шторке — все мессенджеры. Порядок по стране (как у квеста, QuestRule.region): Япония — LINE первым, Корея — KakaoTalk первым,
/// остальные страны — WhatsApp, Instagram, TikTok, KakaoTalk, LINE в конце. Только логика: проверяется без iPhone (Tests/main.swift)
enum SendRule {
    /// все места шторки
    static let all = ["line", "kakaotalk", "instagram", "tiktok", "whatsapp", "messages", "facebook"]

    /// 5 значков на кнопке
    static func button(_ region: String?) -> [String] {
        switch region {
        case "JP": return ["line", "kakaotalk", "instagram", "tiktok", "whatsapp"]
        case "KR": return ["kakaotalk", "line", "instagram", "tiktok", "whatsapp"]
        default: return ["whatsapp", "instagram", "tiktok", "kakaotalk", "line"]
        }
    }

    /// шторка: сначала значки кнопки (тот же порядок), за ними Сообщения, Facebook
    static func sheet(_ region: String?) -> [String] {
        let first = button(region)
        return first + all.filter { !first.contains($0) }
    }

    /// мессенджеры, которые сами берут текст из адреса (приглашение и ссылка уже в окне сообщения)
    static func url(_ id: String, text: String) -> String? {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?#/:")
        guard let t = text.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        switch id {
        case "whatsapp": return "whatsapp://send?text=" + t
        // официальный адрес LINE «поделиться текстом» (запасной, если карточка LINE не вышла)
        case "line": return "https://line.me/R/share?text=" + t
        case "messages": return "sms:&body=" + t
        default: return nil
        }
    }

    /// Instagram, TikTok, Facebook не берут текст из адреса: приглашение копируется, мессенджер открывается — человек вставляет
    static func pastes(_ id: String) -> Bool { id == "instagram" || id == "tiktok" || id == "facebook" }
}
