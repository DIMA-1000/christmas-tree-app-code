import SwiftUI
import CoreImage

/// QR-код ссылки на ёлку: чёткие квадраты, тёмные на белой скруглённой карточке
enum FriendsQR {
    /// картинка с полем в один квадрат, не больше pixels пикселей: каждый квадрат — целое число пикселей. Показывать без сглаживания и в размере картинки
    static func image(_ text: String, pixels: CGFloat) -> UIImage? {
        guard let f = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        f.setValue(Data(text.utf8), forKey: "inputMessage")
        f.setValue("M", forKey: "inputCorrectionLevel")
        guard let out = f.outputImage, out.extent.width > 0 else { return nil }
        let k = max(1, (pixels / out.extent.width).rounded(.down))
        let big = out.transformed(by: CGAffineTransform(scaleX: k, y: k))
        // р7: без видеокарты — ролик рисует QR в фоновом потоке, и приложение в это время могло уйти в фон (там GPU iOS не даёт);
        // картинка маленькая, процессор справляется мгновенно, квадраты те же
        guard let cg = CIContext(options: [.cacheIntermediates: false, .useSoftwareRenderer: true]).createCGImage(big, from: big.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// Карточка с QR для комнаты
struct FriendsQRCard: View {
    let code: String
    let side: CGFloat
    @Environment(\.displayScale) private var scale
    @State private var image: UIImage?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        ZStack {
            shape.fill(.white)
            // в точках ровно столько, сколько пикселей в картинке: квадраты одинаковые и чёткие
            if let image { Image(uiImage: image).resizable().interpolation(.none).frame(width: image.size.width / scale, height: image.size.height / scale) }
        }
        .frame(width: side, height: side)
        .shadow(color: .black.opacity(0.3), radius: 6, y: 2)
        .accessibilityElement().accessibilityLabel(FriendsCode.link(code))
        .task(id: code) { image = FriendsQR.image(FriendsCode.link(code), pixels: side * 0.9 * scale) }
    }
}
