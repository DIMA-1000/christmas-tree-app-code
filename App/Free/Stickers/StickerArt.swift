import UIKit

/// Готовая наклейка: фото, обрезанное по маске, под стеклянной рамкой. Рамка и маска в памяти не остаются
enum StickerArt {
    static func compose(_ photo: UIImage, _ f: GlassFrame, side: CGFloat) -> UIImage? {
        autoreleasepool {
            guard let frame = ArtStore.shared.decode("free/glass/" + f.id, side: ArtStore.step(side), keep: false),
                  let mask = ArtStore.shared.decode("free/glass/" + f.id + "_mask", side: ArtStore.step(side), keep: false) else { return nil }
            let k = min(1, side / max(frame.size.width, frame.size.height)), W = (frame.size.width * k).rounded(), H = (frame.size.height * k).rounded()
            let pw = photo.size.width, ph = photo.size.height
            guard pw > 0, ph > 0, W > 0, H > 0 else { return nil }
            let s = max(W / pw, H / ph, 2 * CGFloat(f.r) * W / min(pw, ph)), w = pw * s, h = ph * s
            let x = min(0, max(W - w, CGFloat(f.cx) * W - w / 2)), y = min(0, max(H - h, CGFloat(f.cy) * H - h / 2))
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 1; fmt.opaque = false
            let box = CGRect(x: 0, y: 0, width: W, height: H)
            return UIGraphicsImageRenderer(size: box.size, format: fmt).image { c in
                photo.draw(in: CGRect(x: x, y: y, width: w, height: h))
                c.cgContext.setBlendMode(.destinationIn)
                mask.draw(in: box, blendMode: .destinationIn, alpha: 1)
                c.cgContext.setBlendMode(.normal)
                frame.draw(in: box)
            }
        }
    }
}

/// Очередь в фоне: по одной наклейке. Отменённые до начала работы пропускаются сразу
actor StickerLane {
    func make(_ photo: UIImage, _ f: GlassFrame, side: CGFloat) -> UIImage? {
        Task.isCancelled ? nil : StickerArt.compose(photo, f, side: side)
    }
}
