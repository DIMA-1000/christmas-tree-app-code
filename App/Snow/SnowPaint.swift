import SwiftUI
import UIKit

/// Выбранный снег (розовый, блестящий, белый) для картинки и ролика: те же снежинки владельца, что идут на экране.
/// Места и скорости — свои у каждой снежинки, без случайности: кадр в момент t всегда одинаковый. Картинки грузит сам, можно в фоне
final class FilmSnow: @unchecked Sendable {
    private struct Bit {
        let flake: SnowFlake
        let image: UIImage
        /// место по ширине и сдвиг по высоте, 0…1
        let x: Double
        let phase: Double
        let n: Int
    }

    /// ширина экрана, под которую подобраны размеры снежинок
    private static let base: CGFloat = 393
    private static let edge: CGFloat = 50
    private let bits: [Bit]
    /// светящиеся точки мерцают не ниже этой яркости (р9: блестящий и розовый — 0,6, иначе 0,35, как на экране)
    private let dim: Double

    /// мелкие и средние снежинки (не крупные размытые у глаза) — до стольких точек
    static let middle: CGFloat = 30

    /// nil — без снега (draw ничего не рисует). width — ширина кадра в пикселях: картинки снежинок под неё.
    /// more — во сколько раз больше мелких и средних снежинок (итоговый ролик «С друзьями», владелец 23.12: вдвое); крупные — как есть.
    /// р9 (владелец 24.12): количество уже ×2 (SnowKind.more внутри flakes); розовый — ярко-розовый непрозрачный, блестящий — с белым гало (SnowArt).
    /// depth: .all — весь снег (как раньше); .back — половина за ёлкой (рисовать под ёлкой), .front — половина спереди (рисовать поверх ёлки и украшений)
    init(kind: SnowKind?, width: CGFloat, more: Double = 1, depth: SnowDepth = .all) {
        dim = kind == .sparkle || kind == .pink ? 0.6 : 0.35
        guard let kind else { bits = []; return }
        let k = width / Self.base
        var list: [Bit] = [], n = depth == .front ? 7919 : 0
        for f in kind.flakes(depth) {
            guard let cg = SnowArt.image(f, side: Int((f.points * k).rounded(.up))) else { continue }
            let img = UIImage(cgImage: cg)
            let count = f.points < Self.middle ? f.count * max(1, more) : f.count
            for _ in 0..<max(1, Int(count.rounded())) {
                // последовательность R2: снежинки ровно рассыпаны по кадру, без полос и строя
                list.append(Bit(flake: f, image: img, x: Self.part(n, 0.7548776662), phase: Self.part(n, 0.5698402910), n: n))
                n += 1
            }
        }
        bits = list
    }

    private static func part(_ n: Int, _ k: Double) -> Double { (Double(n + 1) * k).truncatingRemainder(dividingBy: 1) }

    /// кадр в момент t (секунды) на холст size (начало слева вверху, как у UIKit)
    func draw(t: Double, in x: CGContext, size: CGSize) {
        guard !bits.isEmpty else { return }
        let k = size.width / Self.base, box = CGSize(width: Self.base, height: size.height / k)
        let path = Double(box.height + Self.edge * 2)
        UIGraphicsPushContext(x)
        defer { UIGraphicsPopContext() }
        for b in bits {
            let f = b.flake
            let y = (b.phase * path + Double(f.speed) * t).truncatingRemainder(dividingBy: path) - Double(Self.edge)
            let sway = sin(t * 0.55 + Double(b.n) * 1.7) * 12
            let px = (b.x * Double(box.width + 40) - 20 + sway) * Double(k), py = y * Double(k)
            var alpha = Double(f.alpha)
            if f.glow { alpha *= dim + (1 - dim) * (0.5 + 0.5 * sin(t * 2.6 + Double(b.n))) }
            // картинка разобрана в пикселях кадра (масштаб 1): рисуем её пиксель в пиксель
            let w = b.image.size.width, h = b.image.size.height
            x.saveGState()
            x.translateBy(x: CGFloat(px), y: CGFloat(py))
            if f.spin > 0 { x.rotate(by: CGFloat(t) * f.spin + CGFloat(b.n)) }
            b.image.draw(in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), blendMode: .normal, alpha: CGFloat(alpha))
            x.restoreGState()
        }
    }
}

/// Снег во весь экран без выреза под ёлку: показ после 3-2-1 и финал «С друзьями». nil — снега нет
struct SceneSnow: View {
    let kind: SnowKind?
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let kind { SnowCurtain(kind: kind, size: size, hole: []).id(kind).transition(.opacity) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
        .animation(.easeInOut(duration: 0.5), value: kind)
    }
}
