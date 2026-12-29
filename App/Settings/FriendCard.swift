import UIKit

/// Открытка для друга 4:5 (владелец 22.12): сверху строка «Укрась ёлку с друзьями под розовым снегом — бесплатно»,
/// ниже ёлка с иконки, название приложения справа внизу. Уходит через меню iPhone, в KakaoTalk и LINE — карточкой
enum FriendCard {
    /// холст и место картинки ёлки (квадрат 1254) в нём
    private static let side: CGFloat = 1254, top: CGFloat = 250, tall: CGFloat = 1568
    /// фон картинки ёлки: им же залито поле сверху и снизу
    static let green = UIColor(red: 1 / 255, green: 56 / 255, blue: 34 / 255, alpha: 1)

    @MainActor
    static func make() async -> UIImage? {
        let name = L("app.full"), line = L("share.event")
        return await Task.detached(priority: .userInitiated) { autoreleasepool { draw(name, line) } }.value
    }

    /// 22.12: ролика «С друзьями» ещё нет, а YouTube Shorts берёт только видео — открытка роликом 9:16, 6 секунд, со снегом
    @MainActor
    static func film() async -> URL? {
        let name = L("app.full"), line = L("share.event")
        return try? await FriendsFilmWriter.make(name: "tree.mp4", frames: FriendCardFilm.seconds * FriendsReel.fps, progress: { _ in }) {
            autoreleasepool { draw(name, line) }.map { FriendCardFilm(card: $0) }
        }
    }

    private static func draw(_ name: String, _ line: String) -> UIImage? {
        guard let art = ArtStore.shared.decode("ui/friend", side: 1800, keep: false) else { return nil }
        let size = CGSize(width: side, height: tall)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = true; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: f).image { _ in
            green.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            art.draw(in: CGRect(x: 0, y: top, width: side, height: side))
            // приглашение по середине поля над ёлкой, не больше двух строк
            let (font, lines) = FriendsFilmScene.wrap(line, size: 64, least: 42, width: side - 80 * 2)
            var y = (top - font.lineHeight * CGFloat(lines.count)) / 2 + 14
            for l in lines {
                let ink: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white]
                let w = (l as NSString).size(withAttributes: ink).width
                (l as NSString).draw(at: CGPoint(x: (side - w) / 2, y: y), withAttributes: ink)
                y += font.lineHeight
            }
            // «App: Укрась ёлку» и под ним остальное «Y2K·2027» — справа внизу, правее подставки
            var names = [name]
            if let cut = name.firstIndex(where: { "·・：".contains($0) }) { names = [String(name[..<cut]), String(name[name.index(after: cut)...])] }
            let nf = fit(names, side * 0.33)
            var ny = tall - 44 - nf.lineHeight * CGFloat(names.count)
            for l in names {
                let ink: [NSAttributedString.Key: Any] = [.font: nf, .foregroundColor: UIColor.white]
                let w = (l as NSString).size(withAttributes: ink).width
                (l as NSString).draw(at: CGPoint(x: side - 48 - w, y: ny), withAttributes: ink)
                ny += nf.lineHeight
            }
        }
    }

    /// самый крупный шрифт, с которым все строки помещаются в ширину
    private static func fit(_ lines: [String], _ width: CGFloat) -> UIFont {
        var s: CGFloat = 50
        while true {
            let base = UIFont.systemFont(ofSize: s, weight: .bold)
            let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 0) } ?? base
            let w = lines.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
            if w <= width || s <= 26 { return font }
            s -= 2
        }
    }
}

/// Открытка роликом 1080×1920: открытка по середине на её зелёном фоне, медленно приближается, падает снег
final class FriendCardFilm: FilmFrames {
    static let seconds = 6
    private let card: UIImage
    /// 23.12: розовый снег — как в строке открытки «под розовым снегом» и на экране по умолчанию
    private let snow = FilmSnow(kind: .pink, width: CGFloat(FriendsFilmScene.width))

    init(card: UIImage) {
        self.card = card
    }

    func frame(_ t: Double, in x: CGContext) {
        FriendsFilmScene.with(x) {
            let S = FriendsFilmScene.size
            FriendCard.green.setFill()
            UIRectFill(CGRect(origin: .zero, size: S))
            let k = CGFloat(1 + 0.05 * t / Double(Self.seconds)), w = S.width * k, h = w * card.size.height / max(1, card.size.width)
            card.draw(in: CGRect(x: (S.width - w) / 2, y: (S.height - h) / 2, width: w, height: h))
            snow.draw(t: t, in: x, size: S)
        }
    }
}
