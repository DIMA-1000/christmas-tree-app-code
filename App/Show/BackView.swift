import SwiftUI

/// Фон за ёлкой во весь экран. Новый плавно проступает, только когда уже разобран, — пустого места между ними нет.
/// Без фона — ровная чернота
struct BackView: View {
    let id: String
    let size: CGSize
    @Environment(\.displayScale) private var scale
    @State private var picture: (id: String, image: UIImage)?

    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(hex: 0x1B181F), Color(hex: 0x08070A)], center: .center, startRadius: 0, endRadius: size.height * 0.6)
            if let p = picture {
                let r = ShowWall.place(p.id, image: p.image.size, in: size)
                Image(uiImage: p.image).resizable().interpolation(.high)
                    .frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
                    .frame(width: size.width, height: size.height).clipped()
                    .id(p.id).transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false).accessibilityHidden(true)
        .task(id: id) {
            guard let path = ShowBack.path(id) else {
                withAnimation(.easeInOut(duration: 0.35)) { picture = nil }
                return
            }
            // в памяти — только тот фон, что на экране
            let img = await ArtLane.scene.load(path, side: ArtStore.step(size.height * scale))
            if let img, !Task.isCancelled { withAnimation(.easeInOut(duration: 0.35)) { picture = (id, img) } }
            ArtStore.shared.drop(path + "|")
        }
    }
}

/// Тень на полу: широкая от веток, мягкая от подставки и узкая там, где подставка касается пола. Ёлка стоит, а не висит
struct FloorShadow: View {
    /// место сцены на экране
    let scene: CGRect
    let shape: TreeShape
    /// без фона пола нет — вместо тени слабое светлое пятно
    var light = false

    var body: some View {
        let w = scene.width * CGFloat(shape.standWidth), tree = scene.width * CGFloat(shape.far * shape.width) * 2
        let x = scene.minX + CGFloat(shape.cx) * scene.width, y = scene.minY + scene.height * CGFloat(shape.bottom)
        ZStack {
            Ellipse().fill((light ? Color.white : .black).opacity(light ? 0.06 : 0.22)).frame(width: tree * 0.7, height: tree * 0.07).blur(radius: 14).position(x: x, y: y - w * 0.04)
            if !light {
                Ellipse().fill(.black.opacity(0.4)).frame(width: w * 1.12, height: w * 0.18).blur(radius: w * 0.05).position(x: x, y: y - w * 0.05)
                Ellipse().fill(.black.opacity(0.6)).frame(width: w * 0.9, height: w * 0.05).blur(radius: 2).position(x: x, y: y - 2)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Где лежит фон: во весь кадр; ретро-комната чуть крупнее, левее и ниже, чтобы лампа не задевала верхушку и часы
enum ShowWall {
    static func place(_ path: String, image: CGSize, in size: CGSize) -> CGRect {
        let room = path.hasSuffix("bg1"), k = max(size.width / image.width, size.height / image.height) * (room ? 1.05 : 1), w = image.width * k, h = image.height * k
        return CGRect(x: room ? size.width - w : (size.width - w) / 2, y: room ? 0 : (size.height - h) / 2, width: w, height: h)
    }
}
