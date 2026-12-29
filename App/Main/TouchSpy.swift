import SwiftUI
import UIKit
#if os(iOS)
import UIKit.UIGestureRecognizerSubclass
#endif

/// Замечает любое касание экрана и ничего не перехватывает: кнопки, лента, окна и прокрутка работают как без него.
/// Висит на окне, пока экран ёлки виден
struct TouchSpy: UIViewRepresentable {
    let touched: () -> Void

    func makeUIView(context: Context) -> SpyView {
        let v = SpyView(frame: .zero)
        v.isUserInteractionEnabled = false
        v.spy.quiet()
        v.spy.touched = touched
        return v
    }

    func updateUIView(_ v: SpyView, context: Context) { v.spy.touched = touched }
    static func dismantleUIView(_ v: SpyView, coordinator: ()) { v.detach() }
}

final class SpyView: UIView {
    let spy = SpyGesture(target: nil, action: nil)

    override func didMoveToWindow() {
        super.didMoveToWindow()
        detach()
        guard let window else { return }
        // на окне всегда только один
        for g in window.gestureRecognizers ?? [] where g is SpyGesture { window.removeGestureRecognizer(g) }
        window.addGestureRecognizer(spy)
    }

    func detach() { spy.view?.removeGestureRecognizer(spy) }
}

/// Сообщает о касании и сразу выходит из игры: ничего не ждёт, не задерживает и не отменяет
final class SpyGesture: UIGestureRecognizer, UIGestureRecognizerDelegate {
    var touched: () -> Void = {}

    func quiet() {
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        touched()
        state = .failed
    }

    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}
