import SwiftUI

/// Фото отпечатком с белой рамкой, справа внизу — ретро-дата
struct RetroPhotoArea: View, Equatable {
    let photo: UIImage
    /// nil — дата выключена
    let text: String?
    let color: Int
    let loading: Bool
    let pick: () -> Void

    static func == (a: RetroPhotoArea, b: RetroPhotoArea) -> Bool {
        a.photo === b.photo && a.text == b.text && a.color == b.color && a.loading == b.loading
    }

    var body: some View {
        GeometryReader { g in
            let k = min((g.size.width - 14) / max(1, photo.size.width), (g.size.height - 14) / max(1, photo.size.height))
            let w = photo.size.width * k, h = photo.size.height * k
            ZStack(alignment: .topLeading) {
                Image(uiImage: photo).resizable().interpolation(.high).frame(width: w, height: h)
                if let text {
                    let r = DateArt.rect(text, CGSize(width: w, height: h))
                    Image(uiImage: DateDigits.image(text, h: 64, color: color)).resizable().interpolation(.high)
                        .frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
                }
            }
            .frame(width: w, height: h).padding(7)
            .background(Color(red: 1, green: 0.99, blue: 0.97)).shadow(color: .black.opacity(0.3), radius: 10, y: 5)
            .overlay(alignment: .topTrailing) { GlassKey(symbol: "photo.on.rectangle", label: "free.pick", dark: true, action: pick).padding(8) }
            .overlay { if loading { ProgressView().tint(.white) } }
            .position(x: g.size.width / 2, y: g.size.height / 2)
        }
    }
}
