import SwiftUI

/// Размер того, что повесят: горка под затвором. Положений два: слева маленький, справа крупный, посередине кружок не стоит.
/// Коснулись половины или повели пальцем — кружок сам перескакивает на этот край
struct SizeSlider: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var flow: MainFlow
    let bar: CGRect
    let lang: String

    @State private var value = 0.0
    @GestureState private var down = false

    var body: some View {
        let look = SizeLook(size: bar.size), x = look.knobX(value)
        let gone = model.painting || model.count != nil || model.lit, quiet = flow.finger || model.isDrawing
        ZStack(alignment: .topLeading) {
            ball(look.small).position(x: look.small / 2, y: look.floor - look.small / 2)
            ball(look.big).position(x: bar.width - look.big / 2, y: look.floor - look.big / 2)
            SizeWedge(size: look.wedge.size, pink: false).equatable().offset(x: look.wedge.minX, y: look.wedge.minY)
            SizeWedge(size: look.wedge.size, pink: true).equatable()
                .frame(width: max(0, x - look.wedge.minX), height: look.wedge.height, alignment: .leading).clipped()
                .offset(x: look.wedge.minX, y: look.wedge.minY)
            Circle().fill(Color.white)
                .overlay { Circle().strokeBorder(Theme.pink, lineWidth: 2) }
                .frame(width: look.knob, height: look.knob)
                .scaleEffect(down ? 1.14 : 1)
                .animation(.easeOut(duration: 0.12), value: down)
                .shadow(color: .black.opacity(0.24), radius: 3, y: 1.5)
                .position(x: x, y: look.knobY(value))
        }
        .frame(width: bar.width, height: bar.height, alignment: .topLeading)
        .contentShape(Rectangle())
        // Горка берёт касание сразу; даже короткий жест вбок переключает край, а вертикальное
        // движение не переключает размер вслед за случайным смещением пальца.
        .highPriorityGesture(DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($down) { _, s, _ in s = true }
            .onChanged { v in flow.stopAuto(); move(endpoint(v, look)) }
            .onEnded { v in move(endpoint(v, look)) }, including: .all)
        .onChange(of: down) { _, d in if d { flow.stopAuto() } }
        // размер сбросили снаружи («удалить все данные»)
        .onChange(of: model.slider, initial: true) { _, v in value = DecorScale.endpoint(at: v) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("size.slider")).accessibilityValue("\(Int((value * 100).rounded())) %")
        .accessibilityAdjustableAction { d in
            flow.stopAuto()
            move(d == .increment ? 1 : 0)
        }
        .accessibilityIdentifier("size.slider")
        .accessibilityHidden(gone)
        .opacity(gone ? 0 : (quiet ? 0.18 : 1)).allowsHitTesting(!gone && !quiet)
        .animation(.easeOut(duration: 0.18), value: quiet)
        .position(x: bar.midX, y: bar.midY)
    }

    private func ball(_ side: CGFloat) -> some View {
        ArtImage(path: "modern/toys/toy_05", points: side, lane: .strip).frame(width: side, height: side)
            .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
    }

    /// Касание — половина горки; короткое движение — направление, а не полный путь до другого края.
    private func endpoint(_ v: DragGesture.Value, _ look: SizeLook) -> Double {
        DecorScale.endpoint(at: look.value(v.startLocation.x), horizontal: Double(v.translation.width), vertical: Double(v.translation.height))
    }

    private func move(_ at: Double) {
        let v = DecorScale.endpoint(at: at)
        guard v != value else { return }
        Haptics.tap()
        withAnimation(.easeOut(duration: 0.14)) { value = v }
        model.slider = v
    }
}

/// Размеры горки внутри своей полоски
private struct SizeLook {
    let size: CGSize

    var small: CGFloat { (size.height * 0.28).rounded() }
    var big: CGFloat { min(28, (size.height * 0.62).rounded()) }
    var knob: CGFloat { min(22, (size.height * 0.5).rounded()) }
    /// шары и горка стоят на одной линии
    var floor: CGFloat { (size.height + big) / 2 }
    var wedge: CGRect {
        let h = (big * 0.56).rounded(), x = small + 3
        return CGRect(x: x, y: floor - h - 1, width: max(1, size.width - x - big - 2), height: h)
    }
    private var from: CGFloat { wedge.minX + knob * 0.4 }
    private var way: CGFloat { max(1, wedge.maxX - knob * 0.4 - from) }

    func knobX(_ v: Double) -> CGFloat { from + way * CGFloat(v) }
    /// кружок идёт по середине горки и чуть поднимается вместе с ней
    func knobY(_ v: Double) -> CGFloat { wedge.maxY - wedge.height * CGFloat(0.2 + 0.3 * v) }
    func value(_ x: CGFloat) -> Double { Double(min(1, max(0, (x - from) / way))) }
}

/// Горка: низ ровный, слева тонкая, справа высокая, углы круглые. Рисуется один раз
private struct SizeWedge: View, Equatable {
    let size: CGSize
    /// пройденная часть, слева от кружка
    let pink: Bool

    var body: some View {
        Canvas { c, _ in
            c.withCGContext { x in
                let p = Self.path(size)
                x.addPath(p)
                x.setFillColor(UIColor(pink ? Theme.pink.opacity(0.75) : Color.white.opacity(0.24)).cgColor)
                x.fillPath()
                if !pink {
                    x.addPath(p)
                    x.setStrokeColor(UIColor(Theme.beige.opacity(0.18)).cgColor)
                    x.setLineWidth(0.8)
                    x.strokePath()
                }
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private static func path(_ s: CGSize) -> CGPath {
        let m: CGFloat = 0.5, l = m, r = s.width - m, t = m, b = s.height - m, low: CGFloat = 3, c = min(4, (b - t) / 3)
        // подъём верхней стороны на точку длины
        let k = (b - low - t) / max(1, r - l)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: l + low / 2, y: b))
        p.addLine(to: CGPoint(x: r - c, y: b))
        p.addQuadCurve(to: CGPoint(x: r, y: b - c), control: CGPoint(x: r, y: b))
        p.addLine(to: CGPoint(x: r, y: t + c))
        p.addQuadCurve(to: CGPoint(x: r - c, y: t + c * k), control: CGPoint(x: r, y: t))
        p.addLine(to: CGPoint(x: l + low / 2, y: b - low - low / 2 * k))
        p.addQuadCurve(to: CGPoint(x: l + low / 2, y: b), control: CGPoint(x: l - low / 2, y: b - low / 2))
        p.closeSubpath()
        return p
    }
}
