import SwiftUI
import CoreImage

/// Рисует ретро-дату теми же цифрами, что в Тихой камере: готовая картинка цифр, цвет — поворотом оттенка.
/// Последние строки хранятся: дата меняется раз в минуту, а экран рисуется часто. Запас маленький и сам очищается
@MainActor
enum DateDigits {
    static let tones: [(hue: CGFloat, sat: CGFloat, swatch: UIColor)] = [
        (0, 1, UIColor(red: 1.0, green: 0.55, blue: 0.16, alpha: 1)),
        (-0.42, 1.05, UIColor(red: 1.0, green: 0.22, blue: 0.16, alpha: 1)),
        (-1.05, 1, UIColor(red: 1.0, green: 0.36, blue: 0.68, alpha: 1)),
        (0.38, 1, UIColor(red: 1.0, green: 0.86, blue: 0.2, alpha: 1)),
        (1.45, 1, UIColor(red: 0.35, green: 1.0, blue: 0.42, alpha: 1)),
        (0, 0.08, UIColor(red: 0.97, green: 0.96, blue: 0.92, alpha: 1)),
    ]
    /// полоски цифр двух последних цветов: каждая около 1,7 МБ
    private static let strips: NSCache<NSNumber, CGImage> = { let c = NSCache<NSNumber, CGImage>(); c.countLimit = 2; return c }()
    /// готовые строки: на экране их четыре, остальное — запас на выключатели и набор своей даты
    private static let lines: NSCache<NSString, UIImage> = { let c = NSCache<NSString, UIImage>(); c.countLimit = 24; return c }()
    private static var context: CIContext?
    /// не хватает памяти или приложение ушло в фон — всё отпустить
    private static let guarded: Void = MemoryGuard.add { _ in Task { @MainActor in clear() } }

    static func swatch(_ i: Int) -> Color { Color(uiColor: tones[min(tones.count - 1, max(0, i))].swatch) }

    /// закрылись страницы с датой или мало памяти
    static func clear() {
        strips.removeAllObjects()
        lines.removeAllObjects()
        context = nil
    }

    /// полоска цифр нужного цвета: из картинки берётся только ряд с цифрами
    private static func strip(_ i: Int) -> CGImage? {
        if let s = strips.object(forKey: NSNumber(value: i)) { return s }
        guard let u = ArtStore.shared.url("date/digits"), let base = UIImage(contentsOfFile: u.path)?.cgImage else { return nil }
        let t = tones[i], h = DateGlyphs.bottom - DateGlyphs.top
        var img = CIImage(cgImage: base)
        if t.hue != 0 { img = img.applyingFilter("CIHueAdjust", parameters: [kCIInputAngleKey: t.hue]) }
        if t.sat != 1 { img = img.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: t.sat, kCIInputBrightnessKey: 0.12]) }
        let c = context ?? CIContext(options: [.cacheIntermediates: false])
        context = c
        // у CoreImage начало координат внизу
        let row = CGRect(x: 0, y: CGFloat(base.height) - DateGlyphs.bottom, width: CGFloat(base.width), height: h)
        let out = c.createCGImage(img, from: row) ?? base.cropping(to: CGRect(x: 0, y: DateGlyphs.top, width: CGFloat(base.width), height: h))
        if let out { strips.setObject(out, forKey: NSNumber(value: i)) }
        return out
    }

    /// строка высотой h пикселей; keep: false — разовая (крупная, для сохранения), в запас не кладётся
    static func image(_ text: String, h: CGFloat, color: Int, keep: Bool = true) -> UIImage {
        _ = guarded
        let i = min(tones.count - 1, max(0, color))
        let key = "\(text)|\(h)|\(i)" as NSString
        if let c = lines.object(forKey: key) { return c }
        let size = CGSize(width: max(1, DateGlyphs.width(text, h: h)), height: max(1, h))
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = false
        let img = UIGraphicsImageRenderer(size: size, format: f).image { c in
            if let s = strip(i) { draw(text, s, tones[i].swatch, h, c.cgContext) }
        }
        if keep { lines.setObject(img, forKey: key) }
        return img
    }

    /// два прохода: сами цифры и поверх — лёгкое свечение
    private static func draw(_ text: String, _ strip: CGImage, _ dot: UIColor, _ h: CGFloat, _ c: CGContext) {
        let row = DateGlyphs.bottom - DateGlyphs.top
        for pass in 0..<2 {
            var x: CGFloat = 0
            for ch in text {
                if ch == ":" {
                    c.setFillColor(dot.withAlphaComponent(pass == 0 ? 0.92 : 0.4).cgColor)
                    let r = h * 0.06
                    c.fillEllipse(in: CGRect(x: x + h * 0.1, y: h * 0.28, width: r * 2, height: r * 2))
                    c.fillEllipse(in: CGRect(x: x + h * 0.1, y: h * 0.62, width: r * 2, height: r * 2))
                } else if let g = DateGlyphs.cell(ch), let cut = strip.cropping(to: CGRect(x: g.0, y: 0, width: g.1 - g.0, height: row)) {
                    let w = (g.1 - g.0) * h / row
                    UIImage(cgImage: cut).draw(in: CGRect(x: x, y: 0, width: w, height: h), blendMode: pass == 0 ? .normal : .screen, alpha: pass == 0 ? 0.92 : 0.55)
                }
                x += DateGlyphs.advance(ch, h: h)
            }
        }
    }
}
