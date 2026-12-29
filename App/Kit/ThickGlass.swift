import SwiftUI
import UIKit

/// Снимок экрана под шторкой: сделан в момент нажатия, живёт, пока она открыта
@MainActor
enum UnderSheet {
    static func take() -> UIImage? {
        guard let v = TopController.find()?.view, v.bounds.width > 0 else { return nil }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 2
        f.opaque = true
        f.preferredRange = .standard
        var ok = false
        let i = UIGraphicsImageRenderer(size: v.bounds.size, format: f).image { _ in ok = v.drawHierarchy(in: v.bounds, afterScreenUpdates: false) }
        return ok ? i : nil
    }
}

/// Окно снизу — плита толстого стекла. Середина тёмная матовая: ёлка едва угадывается. Сверху и по бокам до самого низа — прозрачная каёмка
/// из двух граней: в каждой то, что под шторкой, сдвинуто и увеличено по-своему. Шторку тянут вниз — картинка стоит, а каёмка едет по ней
struct ThickGlass: View {
    let under: UIImage
    /// ширина каёмки
    static let edge: CGFloat = 12
    /// своя ширина каёмки: широкая окантовка шторок (WideGlass.rim) — 14–18
    var rim: CGFloat = ThickGlass.edge
    /// окантовка и снизу: середина — отдельная плита, со всех сторон прозрачный край (шторки покупки, «i», мессенджеров)
    var closed = false

    /// верх скруглён как сама шторка; снизу у закрытой — мягкое скругление, чтобы край у круглых углов экрана не истончался
    private func slab(_ r: CGFloat, _ low: CGFloat = 0) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: closed ? low : 0, bottomTrailingRadius: closed ? low : 0, topTrailingRadius: r, style: .continuous)
    }

    /// блики: ярче у углов и посередине
    private static let shine = LinearGradient(stops: [
        .init(color: .white.opacity(0.95), location: 0), .init(color: .white.opacity(0.45), location: 0.16), .init(color: .white.opacity(0.8), location: 0.5),
        .init(color: .white.opacity(0.4), location: 0.84), .init(color: .white.opacity(0.95), location: 1)
    ], startPoint: .leading, endPoint: .trailing)
    private static let pearl = LinearGradient(colors: [Color(hex: 0xF7B6D9), Color(hex: 0xCDB8F5), Color(hex: 0xBFEDE3), Color(hex: 0xF7B6D9)], startPoint: .leading, endPoint: .trailing)
    private static let smoke = LinearGradient(colors: [Color(hex: 0x34343A).opacity(0.80), Color(hex: 0x1C1C20).opacity(0.90)], startPoint: .top, endPoint: .bottom)

    var body: some View {
        GeometryReader { g in
            let f = g.frame(in: .global), e = rim
            // у широкой окантовки внутренние скругления мягче: край одной ширины и в углах
            let rIn: CGFloat = closed ? max(16, 28 - e / 2) : 25, rMid: CGFloat = closed ? (28 + rIn) / 2 : 27
            let low = e * 2, lowMid = e * 2.5, lift: CGFloat = closed ? e : 0, liftMid: CGFloat = closed ? e / 2 : 0
            ZStack(alignment: .topLeading) {
                Color(hex: 0x1B1822)
                // наружная грань
                picture(f, zoom: 1.12, up: 30).overlay(Color.white.opacity(0.13))
                // внутренняя: преломляет в другую сторону
                picture(f, zoom: 0.98, up: -6).overlay(Color.white.opacity(0.07))
                    .mask(alignment: .top) { slab(rMid, lowMid).padding(.top, e / 2).padding(.horizontal, e / 2).padding(.bottom, liftMid) }
                Self.pearl.opacity(0.20)
                // середина
                ZStack(alignment: .topLeading) {
                    picture(f, zoom: 1, up: 0).blur(radius: 9, opaque: true)
                    Self.smoke
                    // тень под каёмкой: край выглядит толстым
                    slab(rIn, low).stroke(.black.opacity(0.75), lineWidth: 5).blur(radius: 3).padding(.top, e + 1).padding(.horizontal, e + 1).padding(.bottom, lift + (closed ? 1 : 0))
                }
                .mask(alignment: .top) { slab(rIn, low).padding(.top, e).padding(.horizontal, e).padding(.bottom, lift) }
                // грани и блики
                slab(rMid, lowMid).stroke(Self.shine, lineWidth: 0.8).opacity(0.45).padding(.top, e / 2).padding(.horizontal, e / 2).padding(.bottom, closed ? liftMid : -4)
                slab(rIn, low).stroke(Self.shine, lineWidth: 1.1).padding(.top, e).padding(.horizontal, e).padding(.bottom, closed ? lift : -4)
                UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous).strokeBorder(Self.shine, lineWidth: 1.6).padding(.bottom, -4)
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .topLeading).clipped()
        }
        .environment(\.layoutDirection, .leftToRight)
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }

    /// снимок стоит там же, где сам экран; zoom и up — как его преломляет стекло
    private func picture(_ f: CGRect, zoom z: CGFloat, up: CGFloat) -> some View {
        Image(uiImage: under).resizable().frame(width: under.size.width, height: under.size.height)
            .scaleEffect(z, anchor: .topLeading)
            .offset(x: f.width / 2 - z * f.midX, y: -up - z * f.minY)
            .frame(width: f.width, height: f.height, alignment: .topLeading).clipped()
    }
}
