import SwiftUI

extension View {
    /// Круглое стекло под значком с тонким ободком. flat — без размытия, для главного экрана: размытие над живой сценой
    /// пересчитывается каждый кадр. Цвет замерен по снимкам: на тоне #1E1B22 оба вида дают одно и то же (46, 44, 48)
    @ViewBuilder func glassDisc(dark: Bool, flat: Bool) -> some View {
        if flat {
            background { Circle().fill(dark ? GlassPaint.dark : GlassPaint.light) }.glassRim(dark)
        } else {
            background(.ultraThinMaterial, in: Circle())
                .environment(\.colorScheme, dark ? .dark : .light)
                .glassRim(dark)
        }
    }

    private func glassRim(_ dark: Bool) -> some View {
        overlay(Circle().strokeBorder(.white.opacity(dark ? 0.18 : 0.6), lineWidth: 0.8))
    }
}

private enum GlassPaint {
    static let dark = Color(red: 0.196, green: 0.189, blue: 0.202).opacity(0.8)
    static let light = Color.white.opacity(0.6)
}
