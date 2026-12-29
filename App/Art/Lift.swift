import UIKit

/// Тень под висящей игрушкой: широкая мягкая снизу и узкая тёмная по краю
enum Lift {
    /// во сколько раз холст с тенью больше самой картинки
    static let scale: CGFloat = 1.24

    static func draw(_ img: UIImage) -> UIImage {
        let w = img.size.width * img.scale, h = img.size.height * img.scale, side = max(w, h), full = CGSize(width: w * scale, height: h * scale)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let box = CGRect(x: (full.width - w) / 2, y: (full.height - h) / 2, width: w, height: h)
        return UIGraphicsImageRenderer(size: full, format: f).image { ctx in
            let x = ctx.cgContext
            x.interpolationQuality = .high
            x.setShadow(offset: CGSize(width: 0, height: side * 0.03), blur: side * 0.085, color: UIColor.black.withAlphaComponent(0.6).cgColor)
            img.draw(in: box)
            x.setShadow(offset: .zero, blur: side * 0.025, color: UIColor.black.withAlphaComponent(0.55).cgColor)
            img.draw(in: box)
        }
    }
}
