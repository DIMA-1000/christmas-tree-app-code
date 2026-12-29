import UIKit

/// Localized display name of the standalone app (InfoPlist, CFBundleDisplayName).
enum AppName {
    static var shown: String {
        let key = "CFBundleDisplayName"
        if let p = Bundle.main.path(forResource: Lang.shared.current.table, ofType: "lproj"), let b = Bundle(path: p) {
            let s = b.localizedString(forKey: key, value: nil, table: "InfoPlist")
            if s != key, !s.isEmpty { return s }
        }
        return (Bundle.main.infoDictionary?[key] as? String) ?? "Christmas Tree"
    }
}

/// Ролик «С друзьями», конец (владелец 23.12): сначала готовая ёлка и мелко внизу слева «App · Укрась»,
/// потом снизу стеклянная карточка: QR на страницу приложения в App Store, название и приглашение.
/// Обе картинки рисуются один раз; в кадре — только наложение с прозрачностью
extension FriendsFilmScene {
    /// где карточка в кадре 1080×1920: под ёлкой (она кончается на 0,76 высоты)
    static var cardRect: CGRect {
        let w: CGFloat = 968, h: CGFloat = 372
        return CGRect(x: (CGFloat(width) - w) / 2, y: CGFloat(height) - 58 - h, width: w, height: h)
    }
    /// поле под мягкую тень вокруг карточки
    static let cardShade: CGFloat = 28

    /// прозрачность подписи «App · …» и карточки в момент t
    static func endAlpha(_ t: Double) -> (mark: Double, card: Double) {
        let card = min(1, max(0, (t - FriendsReel.qr) / FriendsReel.qrFade))
        let mark = min(1, max(0, (t - FriendsReel.build - 0.3) / 0.3)) * (1 - card)
        return (mark, card)
    }

    /// «App · Укрась» — небольшими буквами внизу слева, с тенью, чтобы читалось на любом фоне
    static func mark(_ name: String) -> UIImage? {
        let text = "App · " + name, f = fit(text, size: 36, bold: false, width: 700), shade = NSShadow()
        shade.shadowColor = UIColor.black.withAlphaComponent(0.6); shade.shadowBlurRadius = 8; shade.shadowOffset = .zero
        let ink: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: UIColor(white: 1, alpha: 0.9), .shadow: shade]
        let s = (text as NSString).size(withAttributes: ink), box = CGSize(width: ceil(s.width) + 24, height: ceil(f.lineHeight) + 16)
        let fm = UIGraphicsImageRendererFormat()
        fm.scale = 1; fm.opaque = false
        return UIGraphicsImageRenderer(size: box, format: fm).image { _ in (text as NSString).draw(at: CGPoint(x: 8, y: 6), withAttributes: ink) }
    }

    /// место подписи: внизу слева, на высоте середины будущей карточки не мешает — карточка приходит, подпись уходит
    static func markRect(_ img: UIImage) -> CGRect {
        CGRect(x: 56, y: CGFloat(height) - 60 - img.size.height, width: img.size.width, height: img.size.height)
    }

    /// стеклянная карточка: сквозь неё размыто видна готовая ёлка (under — кадр с ней), белая плитка QR, название и приглашение
    static func endCard(_ plan: FriendsFilmPlan, under: CGImage) -> UIImage? {
        // No App Store URL configured: do not render an invitation or QR to a nonexistent listing.
        guard !plan.store.isEmpty else { return nil }
        let r = cardRect, pad = cardShade, box = CGSize(width: r.width + pad * 2, height: r.height + pad * 2)
        let local = CGRect(x: pad, y: pad, width: r.width, height: r.height), radius: CGFloat = 52
        let blur = blurred(under, r.insetBy(dx: -pad, dy: -pad))
        let fm = UIGraphicsImageRendererFormat()
        fm.scale = 1; fm.opaque = false
        return UIGraphicsImageRenderer(size: box, format: fm).image { ctx in
            let c = ctx.cgContext
            // мягкая тень под стеклом
            c.saveGState()
            c.setShadow(offset: CGSize(width: 0, height: 10), blur: 26, color: UIColor.black.withAlphaComponent(0.45).cgColor)
            c.setFillColor(UIColor(white: 0, alpha: 0.35).cgColor)
            c.addPath(rounded(local, radius))
            c.fillPath()
            c.restoreGState()
            // стекло: размытая ёлка, дымка, светлее сверху
            c.saveGState()
            UIBezierPath(roundedRect: local, cornerRadius: radius).addClip()
            if let blur { UIImage(cgImage: blur).draw(in: CGRect(origin: .zero, size: box)) }
            c.setFillColor(UIColor(red: 0.10, green: 0.08, blue: 0.13, alpha: 0.42).cgColor)
            c.fill(local)
            let sheen = [UIColor(white: 1, alpha: 0.20).cgColor, UIColor(white: 1, alpha: 0.05).cgColor, UIColor(white: 1, alpha: 0.10).cgColor]
            if let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: sheen as CFArray, locations: [0, 0.55, 1]) {
                c.drawLinearGradient(g, start: CGPoint(x: local.minX, y: local.minY), end: CGPoint(x: local.minX, y: local.maxY), options: [])
            }
            c.restoreGState()
            // грани стекла: светлая снаружи, тонкая внутри
            c.setLineWidth(3)
            c.setStrokeColor(UIColor(white: 1, alpha: 0.55).cgColor)
            c.addPath(rounded(local.insetBy(dx: 1.5, dy: 1.5), radius - 1.5))
            c.strokePath()
            c.setLineWidth(1.5)
            c.setStrokeColor(UIColor(white: 1, alpha: 0.2).cgColor)
            c.addPath(rounded(local.insetBy(dx: 9, dy: 9), radius - 9))
            c.strokePath()

            // QR: белая плитка слева, квадраты без сглаживания
            let inset: CGFloat = 32, tile = local.height - inset * 2
            let tileRect = CGRect(x: local.minX + inset, y: local.minY + inset, width: tile, height: tile)
            c.setFillColor(UIColor.white.cgColor)
            c.addPath(rounded(tileRect, 30))
            c.fillPath()
            if let qr = FriendsQR.image(plan.store, pixels: tile - 36) {
                let q = qr.size
                c.interpolationQuality = .none
                qr.draw(in: CGRect(x: (tileRect.midX - q.width / 2).rounded(), y: (tileRect.midY - q.height / 2).rounded(), width: q.width, height: q.height))
                c.interpolationQuality = .high
            }

            // справа: название крупно (до «·» — главное, после — мельче), под ним приглашение
            let left = tileRect.maxX + 36, room = local.maxX - 36 - left
            var title = plan.app.hasPrefix("App: ") ? String(plan.app.dropFirst(5)) : plan.app
            var tail = ""
            if let cut = title.firstIndex(where: { "·・：".contains($0) }) {
                tail = String(title[title.index(after: cut)...]); title = String(title[..<cut])
            }
            let shade = NSShadow()
            shade.shadowColor = UIColor.black.withAlphaComponent(0.45); shade.shadowBlurRadius = 6; shade.shadowOffset = .zero
            let f1 = fit(title, size: 52, bold: true, width: room), f2 = fit(tail, size: 34, bold: false, width: room)
            let (f3, invite) = wrap(plan.end, size: 32, least: 24, width: room)
            var rows: [(String, UIFont, CGFloat)] = [(title, f1, 1)]
            if !tail.isEmpty { rows.append((tail, f2, 0.82)) }
            let gap: CGFloat = 18
            let tall = rows.reduce(0) { $0 + $1.1.lineHeight } + gap + CGFloat(invite.count) * (f3.lineHeight + 2)
            var y = local.midY - tall / 2
            for (s, f, a) in rows {
                (s as NSString).draw(at: CGPoint(x: left, y: y), withAttributes: [.font: f, .foregroundColor: UIColor(white: 1, alpha: a), .shadow: shade])
                y += f.lineHeight
            }
            y += gap
            for l in invite {
                (l as NSString).draw(at: CGPoint(x: left, y: y), withAttributes: [.font: f3, .foregroundColor: UIColor(white: 1, alpha: 0.86), .shadow: shade])
                y += f3.lineHeight + 2
            }
        }
    }

    /// кусок кадра под карточкой, размытый: уменьшить в 14 раз и растянуть обратно (дёшево, один раз на ролик)
    private static func blurred(_ img: CGImage, _ r: CGRect) -> CGImage? {
        let k: CGFloat = 14, w = max(2, Int((r.width / k).rounded(.up))), h = max(2, Int((r.height / k).rounded(.up)))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        c.interpolationQuality = .high
        // весь кадр в маленький холст так, чтобы в него попал только кусок r (у CGContext начало внизу)
        let s = CGFloat(w) / r.width
        c.scaleBy(x: s, y: s)
        c.translateBy(x: -r.minX, y: -(CGFloat(height) - r.maxY))
        c.draw(img, in: CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height)))
        return c.makeImage()
    }

    /// скруглённый прямоугольник контуром
    private static func rounded(_ r: CGRect, _ rad: CGFloat) -> CGPath {
        let p = CGMutablePath(), k = min(rad, r.width / 2, r.height / 2)
        p.move(to: CGPoint(x: r.minX + k, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - k, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + k), control: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - k))
        p.addQuadCurve(to: CGPoint(x: r.maxX - k, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + k, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - k), control: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + k))
        p.addQuadCurve(to: CGPoint(x: r.minX + k, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
        p.closeSubpath()
        return p
    }
}
