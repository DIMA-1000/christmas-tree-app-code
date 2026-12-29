import SwiftUI

/// Снег по выбору снежинок. р9 (владелец 24.12): depth .back — за ёлкой, с вырезом по контуру ёлки; .front — спереди, по ёлке и украшениям, без выреза;
/// .all — весь снег без выреза (показ, финал). Снег — только картинка: касаний не ловит, на места, ветки, мишуру, рисовалку и данные ёлки не влияет.
/// Летит целиком на видеокарте (CAEmitterLayer); в фоне снега нет; энергосбережение и нагрев снег не уменьшают, критический перегрев — снега нет
struct SnowCurtain: View {
    let kind: SnowKind
    let size: CGSize
    /// контур ёлки в точках этого вида: там снега нет
    let hole: [CGPoint]
    /// за ёлкой, спереди или весь
    var depth: SnowDepth = .all
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.displayScale) private var scale
    @Environment(\.scenePhase) private var phase
    @State private var allowed = SnowPower.allowed
    @State private var lite = SnowPower.lite

    var body: some View {
        ZStack(alignment: .topLeading) {
            if allowed, phase != .background {
                SnowSheetLayer(kind: kind, calm: calm, lite: lite, scale: scale, hole: depth == .back ? hole : [], depth: depth).transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
        .animation(.easeInOut(duration: 0.6), value: allowed)
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in recheck() }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in recheck() }
    }

    /// уведомления приходят не с главного потока
    private func recheck() { DispatchQueue.main.async { allowed = SnowPower.allowed; lite = SnowPower.lite } }
}

extension TreeShape {
    /// контур ёлки в точках экрана по самым дальним кончикам веток (как DecorLayout.branches): вниз по левому краю, вверх по правому
    func snowHole(in r: CGRect, pad: CGFloat) -> [CGPoint] {
        let far = [0] + (reach ?? edges.map(\.half)), n = 18, mid = r.minX + CGFloat(cx) * r.width
        var left: [CGPoint] = [], right: [CGPoint] = []
        for i in 0...n {
            let t = Double(i) / Double(n), j = min(far.count - 1, Int((t * Double(far.count - 1)).rounded(.up)))
            let y = r.minY + CGFloat(sceneY(t)) * r.height, half = CGFloat(far[j] * width) * r.width + pad
            left.append(CGPoint(x: mid - half, y: y)); right.append(CGPoint(x: mid + half, y: y))
        }
        let peak = CGPoint(x: r.minX + CGFloat(tip.x) * r.width, y: r.minY + CGFloat(sceneY(0)) * r.height - pad * 3)
        return [peak] + left + right.reversed()
    }
}

private struct SnowSheetLayer: UIViewRepresentable {
    let kind: SnowKind
    let calm: Bool
    let lite: Bool
    let scale: CGFloat
    let hole: [CGPoint]
    let depth: SnowDepth

    func makeUIView(context: Context) -> SnowSheet { SnowSheet(kind: kind, calm: calm, scale: scale, lite: lite, depth: depth) }
    func updateUIView(_ v: SnowSheet, context: Context) { v.set(kind: kind, calm: calm, scale: scale, hole: hole, lite: lite) }
    static func dismantleUIView(_ v: SnowSheet, coordinator: ()) { v.clear() }
}
