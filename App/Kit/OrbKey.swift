import SwiftUI

/// Круглая перламутровая кнопка Тихой камеры (VPearlOrb): стеклянный пузырь, радужный кант, блик
struct OrbKey<Content: View>: View {
    let side: CGFloat
    var on = false
    let label: String
    let action: () -> Void
    /// шире side — скруглённый прямоугольник той же высоты (нижние кнопки на SE и 12/13 mini, владелец 23.12); нет — круг
    var width: CGFloat? = nil
    var corner: CGFloat = 0
    @ViewBuilder let content: Content

    var body: some View {
        if let w = width, w > side + 0.5 { wide(w) } else { round }
    }

    /// скруглённый прямоугольник: то же стекло, кант и блик в левом верхнем углу
    private func wide(_ w: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous), inner = RoundedRectangle(cornerRadius: max(0, corner - side * 0.09), style: .continuous)
        return Button { Haptics.tap(); action() } label: {
            ZStack {
                shape.fill(RadialGradient(colors: OrbPaint.bubble, center: UnitPoint(x: 0.42, y: 0.38), startRadius: 0, endRadius: w * 0.6))
                shape.fill(Theme.iris).opacity(0.14)
                content
                inner.stroke(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: max(1.2, side * 0.035), lineCap: .round))
                    .padding(side * 0.09)
                    .mask(LinearGradient(stops: [.init(color: .white, location: 0), .init(color: .white, location: 0.16), .init(color: .clear, location: 0.3)], startPoint: .topLeading, endPoint: .bottomTrailing))
                shape.strokeBorder(on ? OrbPaint.ringOn : OrbPaint.ring, lineWidth: max(1.5, side * (on ? 0.06 : 0.045)))
                shape.strokeBorder(Color.white.opacity(0.9), lineWidth: max(0.9, side * 0.018))
            }
            .frame(width: w, height: side)
            .clipShape(shape)
            .shadow(color: OrbPaint.shade, radius: 5, y: 2)
            .padding(side * 0.1).contentShape(shape).padding(-side * 0.1)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var round: some View {
        Button { Haptics.tap(); action() } label: {
            ZStack {
                Circle().fill(RadialGradient(colors: OrbPaint.bubble, center: UnitPoint(x: 0.42, y: 0.38), startRadius: 0, endRadius: side * 0.6))
                Circle().fill(Theme.iris).opacity(0.14)
                content
                Circle().trim(from: 0.56, to: 0.74)
                    .stroke(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: max(1.2, side * 0.035), lineCap: .round))
                    .padding(side * 0.09)
                Circle().strokeBorder(on ? OrbPaint.ringOn : OrbPaint.ring, lineWidth: max(1.5, side * (on ? 0.06 : 0.045)))
                Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: max(0.9, side * 0.018))
            }
            .frame(width: side, height: side)
            .clipShape(Circle())
            .shadow(color: OrbPaint.shade, radius: 5, y: 2)
            .padding(side * 0.1).contentShape(Circle()).padding(-side * 0.1)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Краски кнопки: собираются один раз, а не при каждой перерисовке
private enum OrbPaint {
    static let bubble = [Color(red: 0.95, green: 0.95, blue: 0.99), Color(red: 0.89, green: 0.88, blue: 0.96), Color(red: 0.85, green: 0.83, blue: 0.93)]
    static let ring = AnyShapeStyle(Theme.iris)
    static let ringOn = AnyShapeStyle(LinearGradient(colors: [Color(red: 1, green: 0.55, blue: 0.75), Theme.deepPink], startPoint: .top, endPoint: .bottom))
    static let shade = Color(red: 0.45, green: 0.40, blue: 0.6).opacity(0.22)
}
