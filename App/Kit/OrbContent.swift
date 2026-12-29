import SwiftUI

/// Картинка внутри круглой кнопки
struct OrbPicture: View {
    let path: String
    let side: CGFloat
    var fraction: CGFloat = 0.8
    var circle = false
    var body: some View {
        let s = side * fraction
        if circle { ArtImage(path: path, points: s, fill: true).frame(width: s, height: s).clipShape(Circle()) } else { ArtImage(path: path, points: s).frame(width: s, height: s) }
    }
}

/// Хрустальная кнопка и белый значок поверх
struct CrystalIcon: View {
    let symbol: String
    let side: CGFloat
    var body: some View {
        ZStack {
            ArtImage(path: "ui/key_crystal", points: side, hold: true).frame(width: side, height: side)
            Image(systemName: symbol).font(.system(size: side * 0.44, weight: .semibold)).foregroundStyle(.white)
                .shadow(color: Color(red: 0.35, green: 0.05, blue: 0.55), radius: 2, y: 1)
        }
    }
}

/// Галерея: две цветные фотокарточки в белых рамках, сверху — ёлка
struct PhotoPair: View {
    let side: CGFloat
    var body: some View {
        ZStack {
            card("show/bg4_card").rotationEffect(.degrees(-13)).offset(x: -side * 0.11, y: -side * 0.05)
            card("show/bg1_card", tree: true).rotationEffect(.degrees(9)).offset(x: side * 0.09, y: side * 0.05)
        }
    }

    private func card(_ path: String, tree: Bool = false) -> some View {
        let w = side * 0.46, h = side * 0.54, shape = RoundedRectangle(cornerRadius: side * 0.06, style: .continuous)
        return ZStack {
            ArtImage(path: path, points: h, fill: true, hold: true).frame(width: w, height: h).clipped()
            if tree { ArtImage(path: ArtPath.tree("modern"), points: h * 0.9, lane: .strip, hold: true).frame(width: w * 0.9, height: h * 0.9) }
        }
        .frame(width: w, height: h)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white, lineWidth: max(1.5, side * 0.045)))
        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
    }
}
