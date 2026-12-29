import SwiftUI

/// Стеклянная полоса под ёлкой и 9 круглых кнопок с картинками украшений (23.12, владелец). Одинаковая в одиночном режиме и «С друзьями».
/// Ретро и сердечки без покупки — с маленьким золотым замочком внутри кнопки внизу слева (р7, владелец). Квадрата выбранной игрушки нет
/// (р8, владелец 24.12: дублировал рамку в столбике справа); «С друзьями» посередине — половинки «55/55» и «Осталось» с таймером (FriendsTally)
struct ControlsDeck: View {
    let layout: ControlsLayout
    /// открытая кнопка (розовое свечение)
    let current: DecorGroup?
    /// показывать замочек
    let locked: (DecorGroup) -> Bool
    /// у кнопки нет украшений («С друзьями»: таких не выдали) — тусклая
    var empty: (DecorGroup) -> Bool = { _ in false }
    let choose: (DecorGroup) -> Void

    var body: some View {
        let lo = layout
        ZStack(alignment: .topLeading) {
            DeckGlass().frame(width: lo.glass.width, height: lo.glass.height).offset(x: lo.glass.minX, y: lo.glass.minY)
            ForEach(DecorGroup.allCases) { g in
                GroupKey(group: g, side: lo.orb, width: lo.orbWidth, corner: lo.orbCorner, on: current == g, locked: locked(g), dim: empty(g), shrink: lo.rect ? 0.94 : 0.86) { choose(g) }
                    .position(lo.point(g))
            }
        }
        .frame(width: lo.size.width, height: lo.size.height, alignment: .topLeading)
    }
}

/// Широкая горизонтальная полоса стекла — как край шторки настроек: тёмная матовая середина, по верху и бокам двойная прозрачная грань.
/// Снег за ней виден размытыми пятнами
struct DeckGlass: View {
    private static let r: CGFloat = 28
    private static func slab(_ r: CGFloat) -> UnevenRoundedRectangle { UnevenRoundedRectangle(topLeadingRadius: r, topTrailingRadius: r, style: .continuous) }
    private static let shine = LinearGradient(stops: [
        .init(color: .white.opacity(0.95), location: 0), .init(color: .white.opacity(0.45), location: 0.16), .init(color: .white.opacity(0.8), location: 0.5),
        .init(color: .white.opacity(0.4), location: 0.84), .init(color: .white.opacity(0.95), location: 1)
    ], startPoint: .leading, endPoint: .trailing)
    private static let pearl = LinearGradient(colors: [Color(hex: 0xF7B6D9), Color(hex: 0xCDB8F5), Color(hex: 0xBFEDE3), Color(hex: 0xF7B6D9)], startPoint: .leading, endPoint: .trailing)
    private static let smoke = LinearGradient(colors: [Color(hex: 0x2A2830).opacity(0.62), Color(hex: 0x16151A).opacity(0.78)], startPoint: .top, endPoint: .bottom)

    var body: some View {
        let e: CGFloat = 9
        ZStack(alignment: .topLeading) {
            // наружная грань: светлое прозрачное стекло
            Self.slab(Self.r).fill(.ultraThinMaterial).overlay(Self.slab(Self.r).fill(Self.pearl).opacity(0.10))
            // середина: тёмное матовое
            Self.slab(Self.r - e / 2).fill(.ultraThinMaterial).overlay(Self.slab(Self.r - e / 2).fill(Self.smoke))
                .padding(.top, e).padding(.horizontal, e).padding(.bottom, -2)
            // грани и блики
            Self.slab(Self.r - e / 4).stroke(Self.shine, lineWidth: 0.7).opacity(0.45).padding(.top, e / 2).padding(.horizontal, e / 2).padding(.bottom, -4)
            Self.slab(Self.r - e / 2).stroke(Self.shine, lineWidth: 1).padding(.top, e).padding(.horizontal, e).padding(.bottom, -4)
            Self.slab(Self.r).strokeBorder(Self.shine, lineWidth: 1.4).padding(.bottom, -4)
        }
        .environment(\.colorScheme, .dark)
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 8, y: -2)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Круглая кнопка с картинкой украшения (на SE и 12/13 mini — скруглённый прямоугольник); закрытая — маленький золотой замочек внутри кнопки внизу слева.
/// Только что купили — открытые ретро и сердечки несколько секунд мягко светятся
struct GroupKey: View {
    let group: DecorGroup
    let side: CGFloat
    /// шире side — скруглённый прямоугольник (SE и 12/13 mini, владелец 23.12)
    var width: CGFloat? = nil
    var corner: CGFloat = 0
    let on: Bool
    let locked: Bool
    var dim = false
    /// р9 (владелец 24.12): кнопки украшений меньше на вид (места прежние, касание — по всему месту): круглые на больших iPhone заметно, на SE чуть-чуть
    var shrink: CGFloat = 1
    let action: () -> Void
    @ObservedObject private var shop = Shop.shared
    /// закрытая кнопка — 86 % открытой
    static let lockedScale: CGFloat = 0.86

    var body: some View {
        let lit = shop.glow && group.locked && !locked
        let w = max(side, width ?? side), wide = w > side + 0.5
        OrbKey(side: side, on: on, label: group.label, action: action, width: wide ? w : nil, corner: corner) {
            if wide && group.fills {
                // мишура во всю кнопку: картинка заполняет прямоугольник
                ArtImage(path: group.art, points: w * 0.92, fill: true).frame(width: w * 0.92, height: side * 0.84)
                    .clipShape(RoundedRectangle(cornerRadius: max(0, corner - side * 0.08), style: .continuous))
            } else {
                OrbPicture(path: group.art, side: side, fraction: group.fills ? 0.8 : 0.84, circle: group.fills)
            }
        }
        // р7 (13а/13б): золотой замочек целиком внутри кружка (прямоугольника) внизу слева, не выходит за край
        .overlay(alignment: .bottomLeading) {
            if locked {
                let d = wide ? GoldLock.inset(corner: corner, side: side) : GoldLock.inset(circle: side)
                GoldLock(height: GoldLock.height(side)).padding(.leading, d).padding(.bottom, d).transition(.scale.combined(with: .opacity))
            }
        }
        .background { if lit { RoundedRectangle(cornerRadius: wide ? corner * 1.18 : side * 0.59, style: .circular).fill(Theme.pink.opacity(0.35)).blur(radius: side * 0.16).frame(width: w + side * 0.18, height: side * 1.18).transition(.opacity).allowsHitTesting(false) } }
        .animation(.easeInOut(duration: 0.6), value: lit)
        .animation(.easeOut(duration: 0.25), value: locked)
        .shadow(color: on ? Theme.pink.opacity(0.9) : .clear, radius: on ? 6 : 0)
        // р9 (владелец 24.12): закрытые ретро-кнопки с замком чуть меньше открытых — сразу видно, что они закрыты
        .scaleEffect(shrink * (locked ? Self.lockedScale : 1))
        .opacity(dim ? 0.4 : 1)
        .frame(width: max(44, w), height: max(44, side))
        // р9: кнопка на вид меньше (scaleEffect), а касание — по всему прежнему месту
        .contentShape(Rectangle()).onTapGesture { Haptics.tap(); action() }
        .accessibilityValue(locked ? L("tree.locked") : "")
        .accessibilityIdentifier("group." + group.rawValue)
    }
}

/// Золотой замочек с бантом и розовым сердцем (р7, 13б: картинка владельца Res/ui/lock_gold) — на всех закрытых кнопках: сердечки, 4 ретро,
/// плитки ёлок, сердечко на особенной ёлке. Маленький, целиком внутри кнопки внизу слева (13а)
struct GoldLock: View {
    /// высота; ширина — по картинке (94×120)
    let height: CGFloat
    static let aspect: CGFloat = 94.0 / 120.0

    var body: some View {
        // р9 (владелец 24.12): тонкий тёмно-синий контур по форме замка, чтобы был сразу виден
        let o: CGFloat = max(0.8, height * 0.045), ink = Color(hex: 0x1C2A4A)
        ArtImage(path: "ui/lock_gold", points: height, lane: .strip, hold: true)
            .frame(width: (height * Self.aspect).rounded(), height: height)
            .shadow(color: ink, radius: 0, x: o, y: 0).shadow(color: ink, radius: 0, x: -o, y: 0)
            .shadow(color: ink, radius: 0, x: 0, y: o).shadow(color: ink, radius: 0, x: 0, y: -o)
            .compositingGroup()
            .shadow(color: .black.opacity(0.4), radius: 1.2, y: 0.8)
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    /// высота на кнопке: заметный, но не раздражает (около трети кнопки), не мельче 13
    static func height(_ side: CGFloat) -> CGFloat { max(17, (side * 0.46).rounded()) }  // р9: крупнее (было 0,3), с учётом уменьшения закрытой кнопки
    /// отступ от низа и левого края кружка диаметра side, чтобы весь замочек (его угол внизу слева) лежал внутри кружка и не задевал кант
    static func inset(circle side: CGFloat) -> CGFloat {
        let r = side / 2, edge = max(2.5, side * 0.07)
        return (r * (1 - 0.5.squareRoot()) + edge * 0.5.squareRoot()).rounded(.up)
    }
    /// то же у скруглённого прямоугольника (и плиток ёлок) со скруглением corner
    static func inset(corner: CGFloat, side: CGFloat) -> CGFloat {
        let edge = max(2.5, side * 0.07)
        return (corner * (1 - 0.5.squareRoot()) + edge).rounded(.up)
    }
}
