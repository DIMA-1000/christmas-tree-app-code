import UIKit

/// Картинка для сторис 1080×1920. Ёлка — на своём же тёмном фоне, крупно; своё фото — отпечатком с белой рамкой на размытом фоне
enum StoryArt {
    static let size = CGSize(width: 1080, height: 1920)
    /// место под своё фото внутри белой рамки
    private static let paper = CGSize(width: 860, height: 1300)

    /// вызывать в фоне
    static func make(_ file: URL, tree: Bool) -> UIImage? { autoreleasepool { draw(file, tree: tree) } }

    private static func draw(_ file: URL, tree: Bool) -> UIImage? {
        // ёлка — точь-в-точь; своё фото — с запасом на четверть: отпечаток чуть повёрнут
        guard let photo = PhotoFile.fit(file, box: tree ? size : paper, scale: tree ? 1 : 1.25), let cg = photo.cgImage else { return nil }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: size, format: f).image { c in
            let x = c.cgContext
            UIColor(red: 0x1E / 255, green: 0x1B / 255, blue: 0x22 / 255, alpha: 1).setFill()
            x.fill(CGRect(origin: .zero, size: size))
            if tree {
                let k = min(size.width / w, size.height / h)
                photo.draw(in: CGRect(x: (size.width - w * k) / 2, y: (size.height - h * k) / 2, width: w * k, height: h * k))
                return
            }
            // фон: то же фото, уменьшенное до нескольких точек и растянутое — мягкое размытие без тяжёлых фильтров
            if let tiny = PhotoFile.fit(file, box: CGSize(width: 24, height: 24)) {
                let k = max(size.width / w, size.height / h) * 1.15
                x.interpolationQuality = .high
                tiny.draw(in: CGRect(x: (size.width - w * k) / 2, y: (size.height - h * k) / 2, width: w * k, height: h * k))
                UIColor.black.withAlphaComponent(0.3).setFill()
                x.fill(CGRect(origin: .zero, size: size))
            }
            let s = min(paper.width / w, paper.height / h), pw = w * s, ph = h * s
            x.translateBy(x: size.width / 2, y: size.height / 2 - 30)
            x.rotate(by: -0.025)
            x.saveGState()
            x.setShadow(offset: CGSize(width: 0, height: 18), blur: 40, color: UIColor.black.withAlphaComponent(0.45).cgColor)
            UIColor(red: 0.99, green: 0.98, blue: 0.95, alpha: 1).setFill()
            x.fill(CGRect(x: -pw / 2 - 28, y: -ph / 2 - 28, width: pw + 56, height: ph + 120))
            x.restoreGState()
            photo.draw(in: CGRect(x: -pw / 2, y: -ph / 2, width: pw, height: ph))
        }
    }
}
