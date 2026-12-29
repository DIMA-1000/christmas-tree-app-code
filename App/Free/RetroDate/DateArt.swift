import UIKit

/// Дата на фотографии: место цифр и готовый файл. Полное фото разбирается только здесь, в фоне, и сразу отпускается
enum DateArt {
    /// правый нижний угол, высота цифр — 5 % короткой стороны
    static func rect(_ text: String, _ size: CGSize) -> CGRect {
        let m = max(1, min(size.width, size.height)), unit = DateGlyphs.width(text, h: 1)
        let h = min(m * 0.05, size.width * 0.9 / max(1, unit)), gap = m * 0.055
        return CGRect(x: size.width - gap - unit * h, y: size.height - gap - h, width: unit * h, height: h)
    }

    /// готовый JPEG; digits == nil — дата выключена
    static func jpeg(_ file: Data, _ text: String, _ digits: UIImage?) -> Data? {
        autoreleasepool {
            // разобранное фото отпускается до сжатия: в памяти остаётся одна большая картинка, а не две
            autoreleasepool { stamped(file, text, digits) }?.jpegData(compressionQuality: 0.95)
        }
    }

    private static func stamped(_ file: Data, _ text: String, _ digits: UIImage?) -> UIImage? {
        guard let photo = PickedPhoto.decode(file, side: 4032) else { return nil }
        guard let ink = digits?.cgImage else { return photo }
        guard let cg = photo.cgImage, let c = canvas(cg) else { return nil }
        let size = CGSize(width: cg.width, height: cg.height), r = rect(text, size)
        c.interpolationQuality = .high
        // прозрачная картинка ложится на белое, как на экране
        c.setFillColor(UIColor.white.cgColor)
        c.fill(CGRect(origin: .zero, size: size))
        c.draw(cg, in: CGRect(origin: .zero, size: size))
        // у CoreGraphics начало координат внизу
        c.draw(ink, in: CGRect(x: r.minX, y: size.height - r.maxY, width: r.width, height: r.height))
        return c.makeImage().map { UIImage(cgImage: $0) }
    }

    /// холст в цветах самого фото, 4 байта на точку
    private static func canvas(_ cg: CGImage) -> CGContext? {
        let own = cg.colorSpace.flatMap { $0.model == .rgb && $0.supportsOutput ? $0 : nil }
        for space in [own, CGColorSpace(name: CGColorSpace.sRGB)].compactMap({ $0 }) {
            if let c = CGContext(data: nil, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                 bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) { return c }
        }
        return nil
    }
}
