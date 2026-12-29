import SwiftUI
import UIKit

/// 23.12, владелец: касание QR в комнате → чёрный экран целиком, посередине белая карточка: QR крупно (нарисован заново
/// в нужном размере, квадраты чёткие, не растянут) и под ним код ёлки. Любое касание — мягко сворачивается.
/// Показывается через fullScreenCover без системного выезда снизу: появление и уход — своя плавная анимация
struct QRZoom: View {
    let code: String
    /// сторона QR в комнате: крупный — в 4 раза больше, но не шире экрана
    let small: CGFloat
    let close: () -> Void
    @Environment(\.displayScale) private var scale
    @State private var image: UIImage?
    @State private var shown = false
    @State private var leaving = false

    /// поля карточки вокруг QR и отступ карточки от краёв экрана
    private static let pad: CGFloat = 18, margin: CGFloat = 20

    /// сторона QR в точках: 4× от комнаты; на любом iPhone упирается в ширину экрана (и не выше 55% высоты)
    static func side(small: CGFloat, screen: CGSize) -> CGFloat {
        max(small, min(small * 4, screen.width - 2 * (pad + margin), screen.height * 0.55)).rounded(.down)
    }

    var body: some View {
        let screen = UIScreen.main.bounds.size, side = Self.side(small: small, screen: screen)
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        ZStack {
            Color.black.opacity(shown ? 1 : 0).ignoresSafeArea()
            VStack(spacing: screen.height <= 700 ? 8 : 12) {
                ZStack {
                    // в точках ровно столько, сколько пикселей в картинке: каждый квадрат — целое число пикселей
                    if let image { Image(uiImage: image).resizable().interpolation(.none).frame(width: image.size.width / scale, height: image.size.height / scale) }
                }
                .frame(width: side, height: side)
                Text(FriendsCode.spaced(code)).font(.system(size: screen.height <= 700 ? 36 : 42, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(Theme.light.ink).lineLimit(1).minimumScaleFactor(0.6)
                    .environment(\.layoutDirection, .leftToRight)
            }
            .padding(Self.pad)
            .background(shape.fill(.white))
            .scaleEffect(shown ? 1 : 0.88)
            .opacity(shown ? 1 : 0)
        }
        .contentShape(Rectangle())
        .onTapGesture { hide() }
        .presentationBackground(.clear)
        .statusBarHidden()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("friends.qrClose") + ", " + L("friends.key") + " " + code.map(String.init).joined(separator: " "))
        .accessibilityAddTraits([.isButton, .isModal])
        .accessibilityAction { hide() }
        .accessibilityIdentifier("friends.qrZoom")
        .task(id: code) { image = FriendsQR.image(FriendsCode.link(code), pixels: side * scale) }
        .onAppear {
            // пока QR открыт, друг сканирует: экран не гаснет (комната под ним могла получить onDisappear)
            UIApplication.shared.isIdleTimerDisabled = true
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) { shown = true }
        }
    }

    private func hide() {
        guard !leaving else { return }
        leaving = true
        Haptics.tap()
        withAnimation(.easeIn(duration: 0.2)) { shown = false } completion: { close() }
    }
}
