import SwiftUI

/// Широкая прозрачная стеклянная окантовка (владелец 23.12, образец — шторка с широкой стеклянной рамкой):
/// со всех сторон широкий прозрачный край, сквозь него прямо видно то, что позади (ёлки фона, снег);
/// середина — тёмное матовое стекло. Общая для блоков первого экрана и шторок покупки, «i» и мессенджеров.
/// Шторка: `.bottomSheet(..., under: снимок, wide: true)` — там край рисует ThickGlass по снимку экрана
enum WideGlass {
    /// ширина края: большие iPhone — 20, SE и mini — 15
    static func rim(_ width: CGFloat) -> CGFloat { width < 390 ? 15 : 20 }
    /// скругление блока
    static let radius: CGFloat = 30
    /// сколько высоты шторки `wide: true` уходит на отступы от края (сверху и снизу) — прибавить к высоте содержимого для `.height(...)`.
    /// width — ширина экрана, safe — нижний безопасный отступ (полоска «домой»; на SE 0)
    static func sheetExtra(width: CGFloat, safe: CGFloat) -> CGFloat { let r = rim(width); return r + 6 + max(6, r + 8 - safe) }

    /// блики граней: ярче у углов и посередине — те же, что у шторки настроек
    static let shine = LinearGradient(stops: [
        .init(color: .white.opacity(0.95), location: 0), .init(color: .white.opacity(0.45), location: 0.16), .init(color: .white.opacity(0.8), location: 0.5),
        .init(color: .white.opacity(0.4), location: 0.84), .init(color: .white.opacity(0.95), location: 1)
    ], startPoint: .leading, endPoint: .trailing)
    static let pearl = LinearGradient(colors: [Color(hex: 0xF7B6D9), Color(hex: 0xCDB8F5), Color(hex: 0xBFEDE3), Color(hex: 0xF7B6D9)], startPoint: .leading, endPoint: .trailing)
    static let smoke = LinearGradient(colors: [Color(hex: 0x34343A).opacity(0.82), Color(hex: 0x1C1C20).opacity(0.9)], startPoint: .top, endPoint: .bottom)
    /// свет сверху: верх края бликует, бока почти чистые, низ чуть светится
    static let gloss = LinearGradient(stops: [
        .init(color: .white.opacity(0.20), location: 0), .init(color: .white.opacity(0.05), location: 0.3),
        .init(color: .white.opacity(0.02), location: 0.7), .init(color: .white.opacity(0.09), location: 1)
    ], startPoint: .top, endPoint: .bottom)
}

/// Блок со стеклом: широкий прозрачный край со всех сторон, середина тёмная матовая, на ней содержимое (обрезано по внутреннему скруглению).
/// Край «живой»: не размывает и не серит фон, только чуть высветляет и даёт перламутровый отлив; две грани и блики делают его толстым
struct WideGlassPane<Content: View>: View {
    var radius: CGFloat = WideGlass.radius
    let rim: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        let e = rim, rIn = max(10, radius - e / 2), rMid = (radius + rIn) / 2
        let outer = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let inner = RoundedRectangle(cornerRadius: rIn, style: .continuous)
        ZStack {
            // прозрачный край: чуть светлее фона, с перламутровым отливом
            outer.strokeBorder(Color.white.opacity(0.07), lineWidth: e)
            outer.strokeBorder(WideGlass.pearl, lineWidth: e).opacity(0.13)
            // наружная грань светлее внутренней — край читается толстым стеклом
            outer.strokeBorder(Color.white.opacity(0.07), lineWidth: e / 2)
            outer.strokeBorder(WideGlass.gloss, lineWidth: e)
            // середина: тёмное матовое стекло, на нём картинка и текст
            ZStack { WideGlass.smoke; content() }
                .clipShape(inner).padding(e)
            // тень под краем на середине
            inner.stroke(Color.black.opacity(0.7), lineWidth: 5).blur(radius: 3)
                .padding(e).mask(inner.padding(e)).allowsHitTesting(false)
            // грани и блики
            RoundedRectangle(cornerRadius: rMid, style: .continuous).stroke(WideGlass.shine, lineWidth: 0.8).opacity(0.5).padding(e / 2).allowsHitTesting(false)
            inner.stroke(WideGlass.shine, lineWidth: 1.1).padding(e).allowsHitTesting(false)
            outer.strokeBorder(WideGlass.shine, lineWidth: 1.5).allowsHitTesting(false)
        }
        // узкая мягкая тень по наружному краю: блок отделяется от пёстрого фона, сам край не темнеет
        .background(outer.stroke(Color.black.opacity(0.32), lineWidth: 3).blur(radius: 4).offset(y: 2))
    }
}
