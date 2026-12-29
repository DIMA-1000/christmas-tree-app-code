import SwiftUI

/// Рисовалка Тихой камеры: кисти, наклейки, цвета, ластик. Стоит под приподнятой ёлкой.
/// Закрыть: ✕ справа или потянуть вниз — за любое место панели и за полосу над её краем
struct DrawPanel: View {
    @ObservedObject var model: EditorModel
    let size: CGSize
    /// высота полосы над панелью, где палец не рисует, а закрывает
    let above: CGFloat
    let theme: Theme
    let close: () -> Void
    @State private var pull: CGFloat = 0
    @GestureState private var held = false
    /// панель тянули: кнопка, с которой начали, не нажимается
    @State private var pulled = false

    var body: some View {
        // панель на 30 % выше прежней, кнопки крупнее (владелец 23.12): кисти, под ними цвета и ластик
        VStack(spacing: 14) {
            Capsule().fill(theme.ink.opacity(0.4)).frame(width: 44, height: 5).padding(.top, 9).accessibilityHidden(true)
            // ✕ стоит в одном ряду с кистями: ничего не закрывает и высоты не просит
            HStack(spacing: 4) {
                brushes
                GlassKey(symbol: "xmark", label: "back", dark: true, flat: true, disc: 38, action: close).padding(.trailing, 10)
            }
            colors
            Spacer(minLength: 0)
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .background {
            // то же тёмное матовое стекло, что у окон снизу (SheetGlass)
            let shape = UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
            shape.fill(.ultraThinMaterial).environment(\.colorScheme, .dark)
                .overlay(shape.fill(LinearGradient(colors: [Color(hex: 0x3A3148).opacity(0.62), Color(hex: 0x1B1822).opacity(0.80)], startPoint: .top, endPoint: .bottom)))
                .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 1))
                .padding(.horizontal, -1).padding(.bottom, -200)
        }
        // кисти листаются вбок, кнопки нажимаются, а движение вниз с любого места тянет панель
        .contentShape(Rectangle())
        .simultaneousGesture(drag)
        .overlay(alignment: .top) {
            Color.clear.frame(height: above).contentShape(Rectangle()).gesture(drag).offset(y: -above).accessibilityHidden(true)
        }
        .offset(y: pull)
        // жест прервала система — панель возвращается на место
        .onChange(of: held) { _, on in
            guard !on else { return }
            if model.painting { back() }
            Task { @MainActor in try? await Task.sleep(nanoseconds: 60_000_000); pulled = false }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { close() }
    }

    /// координаты экрана: панель едет за пальцем, а счёт не сбивается
    private var drag: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating($held) { _, s, _ in s = true }
            .onChanged { v in if pull > 0 || v.translation.height > abs(v.translation.width) { pull = max(0, v.translation.height); if pull > 0, !pulled { pulled = true } } }
            .onEnded { v in
                let down = v.translation.height > abs(v.translation.width)
                // любой свайп вниз закрывает: хватает короткого движения или броска
                if down, v.translation.height > 16 || v.predictedEndTranslation.height > 60 { close() } else { back() }
            }
    }

    private func back() { if pull > 0 { withAnimation(.easeOut(duration: 0.2)) { pull = 0 } } }

    private var brushes: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(Brush.allCases.enumerated()), id: \.element) { n, b in
                    key(on: !model.erasing && model.brush == b, label: L("draw.brush") + " \(n + 1)") { pick(b) } content: {
                        if b == .neon {
                            Capsule().fill(.white).frame(width: icon * 0.8, height: 7)
                                .shadow(color: tint, radius: 3).shadow(color: tint, radius: 6).rotationEffect(.degrees(-24))
                        } else if b == .heart {
                            Image(systemName: "heart").font(.system(size: icon * 0.68, weight: .semibold)).foregroundStyle(.white)
                                .shadow(color: tint, radius: 1.5).shadow(color: tint, radius: 3).shadow(color: tint, radius: 6)
                        } else { ArtImage(path: BrushArt.icon(b), points: icon).frame(width: icon, height: icon) }
                    }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 3)
        }
    }

    /// сторона кнопки кисти и ластика; картинка кисти внутри
    private var side: CGFloat { size.width < 350 ? 54 : 60 }
    private var icon: CGFloat { (side * 0.74).rounded() }
    /// место под один цвет: семь цветов и ластик в одну строку на любом экране
    private var dot: CGFloat { min(46, ((size.width - side - 28) / CGFloat(BrushArt.colors.count)).rounded(.down)) }

    private func pick(_ b: Brush) {
        guard !Shop.shared.limited || b.isFree else { model.onLimit(); return }
        model.erasing = false; model.brush = b
    }

    private var colors: some View {
        return HStack(spacing: 0) {
            key(on: model.erasing, label: L("draw.eraser")) { model.erasing.toggle() } content: {
                Image(systemName: "eraser").font(.system(size: 25, weight: .medium)).foregroundStyle(theme.mark)
            }
            .padding(.trailing, 4)
            ForEach(0..<BrushArt.colors.count, id: \.self) { i in
                Button { if !pulled { Haptics.tap(); model.color = i; model.erasing = false; if !model.brush.usesColor { model.brush = .neon } } } label: {
                    Circle().fill(Color(uiColor: BrushArt.colors[i])).frame(width: min(32, dot - 8), height: min(32, dot - 8))
                        .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                        .overlay(Circle().stroke(Theme.pink, lineWidth: model.color == i && model.brush.usesColor && !model.erasing ? 2.5 : 0).padding(-4))
                        .frame(width: dot, height: 50).contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("\(L("date.color")) \(i + 1)")
            }
        }
    }

    private var tint: Color { Color(uiColor: BrushArt.colors[model.color]) }

    private func key<C: View>(on: Bool, label: String, action: @escaping () -> Void, @ViewBuilder content: () -> C) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let inside = content()
        return Button { if !pulled { Haptics.tap(); action() } } label: {
            inside.frame(width: side, height: side).background(shape.fill(theme.key))
                .overlay(shape.strokeBorder(on ? Theme.pink : .white.opacity(0.16), lineWidth: on ? 2.5 : 1))
        }
        .buttonStyle(PressStyle()).accessibilityLabel(label).accessibilityAddTraits(on ? .isSelected : [])
    }
}
