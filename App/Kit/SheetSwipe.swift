import SwiftUI
import UIKit

extension View {
    /// Окно снизу закрывается любым свайпом вниз (владелец 23.12): по самому окну и чуть выше его края.
    /// Раньше окно настроек чуть опускалось и возвращалось: системное окно закрывается, только если его протащить далеко.
    /// Теперь: окно правда поехало вниз и палец отпустили — оно уходит, а не возвращается. Прокрутка внутри окна его не закрывает
    func swipeDownCloses(_ close: @escaping () -> Void) -> some View {
        #if os(iOS)
        background(SheetSwipe(close: close).frame(width: 1, height: 1).allowsHitTesting(false).accessibilityHidden(true))
        #else
        self
        #endif
    }
}

#if os(iOS)
/// Невидимая точка внутри окна: находит само окно и слушает его системный жест, ничего в нём не меняя
private struct SheetSwipe: UIViewRepresentable {
    let close: () -> Void

    func makeUIView(context: Context) -> SheetSwipeView {
        let v = SheetSwipeView(frame: .zero)
        v.isUserInteractionEnabled = false
        v.watch.close = close
        return v
    }

    func updateUIView(_ v: SheetSwipeView, context: Context) { v.watch.close = close }
    static func dismantleUIView(_ v: SheetSwipeView, coordinator: ()) { v.watch.detach() }
}

private final class SheetSwipeView: UIView {
    let watch = SheetSwipeWatch()

    override func didMoveToWindow() {
        super.didMoveToWindow()
        watch.detach()
        guard window != nil else { return }
        watch.host = self
        // окно ещё выезжает: его жест и место на экране готовы к концу показа
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard let self, self.window != nil else { return }
            self.watch.attach()
        }
    }
}

@MainActor
private final class SheetSwipeWatch: NSObject, UIGestureRecognizerDelegate {
    weak var host: UIView?
    var close: () -> Void = {}
    /// системные жесты окна: только слушаем
    private var watched: [UIPanGestureRecognizer] = []
    /// свой жест на полосе над краем окна (в общем контейнере показа)
    private var above: UIPanGestureRecognizer?
    /// где была точка окна в начале и при последнем движении пальца (координаты экрана)
    private var startY: CGFloat?
    private var lastY: CGFloat?
    private var closing = false
    /// полоса над краем окна, где свайп вниз тоже закрывает
    private static let band: CGFloat = 60

    /// окно, в котором стоит эта точка
    private var sheet: UIPresentationController? {
        var r: UIResponder? = host
        var vc: UIViewController?
        while let n = r {
            if let c = n as? UIViewController { vc = c; break }
            r = n.next
        }
        while let p = vc?.parent { vc = p }
        guard let top = vc, top.presentingViewController != nil else { return nil }
        return top.presentationController
    }

    /// точка окна на экране: едет вместе с окном, прокрутка внутри на неё не влияет
    private var hostY: CGFloat? {
        guard let host, host.window != nil else { return nil }
        return host.convert(CGPoint.zero, to: nil).y
    }

    func attach() {
        detach()
        guard let host, let pc = sheet, let box = pc.containerView else { return }
        // жест окна висит на самом окне или выше по иерархии — до общего контейнера показа
        var seen: Set<ObjectIdentifier> = []
        var v: UIView? = host
        while let x = v {
            if !(x is UIScrollView) {
                for g in x.gestureRecognizers ?? [] {
                    guard let p = g as? UIPanGestureRecognizer, seen.insert(ObjectIdentifier(p)).inserted else { continue }
                    p.addTarget(self, action: #selector(sheetMoved(_:)))
                    watched.append(p)
                }
            }
            if x === box { break }
            v = x.superview
        }
        let g = UIPanGestureRecognizer(target: self, action: #selector(aboveMoved(_:)))
        g.delegate = self
        g.cancelsTouchesInView = false
        box.addGestureRecognizer(g)
        above = g
    }

    func detach() {
        for p in watched { p.removeTarget(self, action: #selector(sheetMoved(_:))) }
        watched = []
        if let g = above { g.view?.removeGestureRecognizer(g) }
        above = nil
        startY = nil; lastY = nil
    }

    /// системный жест окна: окно протащили вниз хоть немного и отпустили — закрыть
    @objc private func sheetMoved(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began: startY = hostY; lastY = startY
        case .changed: lastY = hostY ?? lastY
        case .ended:
            defer { startY = nil; lastY = nil }
            guard let s = startY, let l = lastY else { return }
            // галерею, вытянутую на весь экран, свайп вниз сначала опускает до обычной высоты (так делает само окно)
            if let pc = sheet as? UISheetPresentationController, pc.selectedDetentIdentifier == .large, pc.detents.count > 1 { return }
            let speed = g.velocity(in: nil).y
            if l - s > 6 || (l - s > 1 && speed > 200) { shut() }
        default: startY = nil; lastY = nil
        }
    }

    /// свайп вниз чуть выше края окна
    @objc private func aboveMoved(_ g: UIPanGestureRecognizer) {
        guard g.state == .ended else { return }
        let t = g.translation(in: g.view), v = g.velocity(in: g.view)
        if (t.y > 10 || v.y > 250), t.y > abs(t.x) { shut() }
    }

    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard g === above, let pan = g as? UIPanGestureRecognizer, let box = g.view, let shown = sheet?.presentedView else { return false }
        let top = shown.convert(shown.bounds, to: box).minY, p = pan.location(in: box), v = pan.velocity(in: box)
        return p.y < top + 4 && p.y > top - Self.band && v.y > abs(v.x)
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

    private func shut() {
        guard !closing else { return }
        closing = true
        close()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            self?.closing = false
        }
    }
}
#endif
