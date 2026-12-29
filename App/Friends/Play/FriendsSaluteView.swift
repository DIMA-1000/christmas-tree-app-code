import SwiftUI

/// Салют финала: несколько вспышек круглых искр (без лучей), те же, что в ролике. Отгорел — кадры больше не идут
struct FriendsSaluteView: View {
    let start: Date
    let size: CGSize
    @State private var over = false

    private static let bursts = FriendsSalute.bursts(from: 0.2)
    private static var length: Double { (bursts.last?.t ?? 0) + FriendsSalute.life }
    private static let colors = FriendsSalute.colors.reduce(into: [String: UIColor]()) { d, h in
        let v = UInt32(h, radix: 16) ?? 0xFFFFFF
        d[h] = UIColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }

    var body: some View {
        ZStack {
            if !over {
                // искрам хватает 30 кадров: телефон не греется
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: over)) { tl in
                    let t = tl.date.timeIntervalSince(start)
                    Canvas { c, _ in c.withCGContext { x in draw(t, in: x) } }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false).accessibilityHidden(true)
        .task(id: start) {
            over = false
            let left = Self.length - Date().timeIntervalSince(start)
            if left > 0 { try? await Task.sleep(nanoseconds: UInt64(left * 1_000_000_000)) }
            if !Task.isCancelled { over = true }
        }
    }

    private func draw(_ t: Double, in x: CGContext) {
        let W = size.width, H = size.height, aspect = Double(W / max(1, H))
        x.setBlendMode(.plusLighter)
        for b in Self.bursts {
            let c = Self.colors[b.color] ?? .white
            for s in FriendsSalute.sparks(b, at: t, aspect: aspect) where s.alpha > 0.01 {
                let p = CGPoint(x: CGFloat(s.x) * W, y: CGFloat(s.y) * H), d = CGFloat(s.size) * W
                x.setFillColor(c.withAlphaComponent(CGFloat(s.alpha * 0.22)).cgColor)
                x.fillEllipse(in: CGRect(x: p.x - d * 1.3, y: p.y - d * 1.3, width: d * 2.6, height: d * 2.6))
                x.setFillColor(c.withAlphaComponent(CGFloat(s.alpha)).cgColor)
                x.fillEllipse(in: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d))
            }
        }
    }
}
