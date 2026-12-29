import UIKit

/// 22.12 (владелец): карточка для KakaoTalk и LINE — картинка ёлки (открытка FriendCard), короткое приглашение и кнопка со ссылкой.
/// Человек в комнате совместной ёлки, пока её не начали, — ссылка на эту ёлку ([ссылка настроенного backend]<код>), иначе — ёлка в App Store.
/// Kakao и LINE работают с настройками отдельного приложения; без них остаётся стандартное меню «Поделиться».
/// Нет KakaoTalk или LINE, нет сети, сервис отказал — кнопка идёт прежним путём: меню iPhone «Поделиться» (ShareSheet)
@MainActor
enum ShareCard {
    /// куда ведут карточка и её кнопка (в Kakao Developers оба адреса — в Product Link → Web domain)
    static var link: URL? {
        if let code = lobby, let u = URL(string: FriendsCode.link(code)), u.host?.hasSuffix(".invalid") == false { return u }
        return AppInfo.store
    }

    /// приглашение: в комнате — с кодом ёлки, иначе приглашение с открытки (share.event: «Украсьте одну ёлку вместе с друзьями», без цвета снега и «бесплатно»)
    static var text: String {
        if let code = lobby { return String(format: L("friends.share"), FriendsCode.spaced(code)) }
        return L("share.event")
    }

    /// надпись на кнопке карточки
    /// LINE режет подпись кнопки до 20 знаков: длинное название (греческий, румынский, вьетнамский) — «🎄»
    static var button: String { let n = L("app.name"); return n.count <= 20 ? n : "🎄" }

    /// код совместной ёлки, в которую ещё можно войти
    private static var lobby: String? {
        guard let s = FriendsStore.shared.state, s.phase == .lobby, FriendsCode.possible(s.code) else { return nil }
        return s.code
    }

    /// уменьшенная копия открытки: длинная сторона не больше side (открытка непрозрачная, фон не нужен)
    nonisolated static func scaled(_ img: UIImage, side: CGFloat) -> UIImage? {
        let w = img.size.width * img.scale, h = img.size.height * img.scale
        guard w > 0, h > 0 else { return nil }
        let k = min(1, side / max(w, h))
        let size = CGSize(width: (w * k).rounded(), height: (h * k).rounded())
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = true; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: f).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
    }
}
