import Foundation

/// Ёлка-фото вместе с фоном: где в сцене лежит всё фото и его мягкое продление. Доли сцены: x — ширины, y — высоты
extension TreeShape {
    /// всё фото: рамка ёлки (aspect, height, cx, top) стоит там же, где у обычной ёлки картинка
    var photoRect: CGRect? {
        guard let p = photo, p.w > 0, p.h > 0 else { return nil }
        let w = width / p.w, h = height / p.h
        return CGRect(x: cx - width / 2 - p.x * w, y: top - p.y * h, width: w, height: h)
    }

    /// продление краёв фото (Res/trees/<id>_back): крайние пиксели, всё мягче к краю экрана
    var bleedRect: CGRect? {
        guard let p = photo, let r = photoRect else { return nil }
        return r.insetBy(dx: -r.width * p.bleedX, dy: -r.height * p.bleedY)
    }

    /// высота картинки ёлки в долях высоты сцены: у фото — всё фото
    var pictureHeight: Double { photo.map { height / max(0.01, $0.h) } ?? height }

    /// края фото тают в продление на столько (доли фото): шва не видно
    static let photoFeather = (x: 0.035, y: 0.022)
}
