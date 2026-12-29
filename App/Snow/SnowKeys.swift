import SwiftUI

/// 23.12 (владелец, вечер): кнопки снега — как в «Живых обоях» (их SnowKeyFace, SnowKit/Screen): снежинка в полный цвет без своего кружка,
/// все 5 лежат на одной тёмной плашке-капсуле. Выбранная горит: заливка своим цветом, белое кольцо, мягкое сияние. kind nil — «без снега»:
/// перечёркнутая снежинка, у выбранной только тонкий белый контур. Готовых картинок кнопок в «Живых обоях» нет — там они тоже из символа
/// snowflake; здесь перенесены один в один (цвета, кольцо, сияние, черта), добавлены блестящий (сиреневый с золотой искрой) и синий
struct SnowKey: View {
    let kind: SnowKind?
    /// видимый кружок
    var side: CGFloat = 32
    /// высота зоны касания (шаг в плашке)
    var pitch: CGFloat = 44
    @ObservedObject private var choice = SnowChoice.shared

    var body: some View {
        let on = choice.kind == kind
        Button { Haptics.tap(); withAnimation(.easeInOut(duration: 0.5)) { choice.choose(kind) }; SceneLook.report() } label: {
            SnowFace(kind: kind, on: on, side: side)
                .frame(width: side, height: side)
                .frame(width: max(side + 6, 44), height: pitch)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(L(kind?.label ?? "snow.none"))
        .accessibilityIdentifier(kind?.label ?? "snow.none")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Лицо кнопки снега без действия: перенос SnowKeyFace из «Живых обоев». Тоже в финале (столбик снега для ролика) и в шторке «i»
struct SnowFace: View {
    let kind: SnowKind?
    let on: Bool
    let side: CGFloat

    var body: some View {
        ZStack {
            if on { ring }
            flake
        }
        .frame(width: side, height: side)
    }

    @ViewBuilder private var ring: some View {
        if kind == nil {
            // снега нет — ничего не горит, только тонкий контур
            Circle().strokeBorder(.white.opacity(0.75), lineWidth: 1).padding(side * 0.06)
        } else {
            Circle().fill(RadialGradient(colors: [kind == .white ? .white : tint, tint], center: .center, startRadius: 0, endRadius: side * 0.5))
                .overlay { Circle().strokeBorder(.white, lineWidth: max(2, side * 0.055)) }
                .padding(side * 0.04)
                .shadow(color: tint.opacity(0.95), radius: side * 0.16)
                // тёмная кромка отделяет кольцо от светлого фона
                .shadow(color: .black.opacity(0.4), radius: 1.5)
        }
    }

    private var flake: some View {
        ZStack {
            Image(systemName: "snowflake")
                .font(.system(size: side * (kind == .sparkle ? 0.54 : 0.6), weight: .bold))
                .foregroundStyle(kind == nil ? .white : ink)
                .overlay { if kind == nil { SnowSlash(side: side * 0.56) } }
            // блестящий: золотая искра у снежинки
            if kind == .sparkle {
                Image(systemName: "sparkle").font(.system(size: side * 0.26, weight: .bold))
                    .foregroundStyle(on ? Color.white : Color(hex: 0xF5D27A))
                    .offset(x: side * 0.24, y: -side * 0.24)
            }
        }
        .compositingGroup()
        .shadow(color: on && kind != nil ? tint : .black.opacity(0.6), radius: on ? side * 0.1 : 1.5)
    }

    /// свет вокруг
    private var tint: Color {
        switch kind {
        case .pink: Color(red: 1, green: 0.36, blue: 0.66)
        case .sparkle: Color(red: 0.66, green: 0.52, blue: 0.95)
        case .blue: Color(red: 0.24, green: 0.6, blue: 1)
        case .white, nil: Color(red: 0.86, green: 0.9, blue: 0.97)
        }
    }

    /// сама снежинка
    private var ink: Color {
        switch kind {
        case .pink: on ? .white : Color(red: 1, green: 0.45, blue: 0.72)
        case .sparkle: on ? .white : Color(red: 0.85, green: 0.8, blue: 0.97)
        case .blue: on ? .white : Color(red: 0.38, green: 0.72, blue: 1)
        // на белой заливке белая снежинка пропала бы
        case .white: on ? Color(red: 0.36, green: 0.47, blue: 0.64) : .white
        case nil: .white
        }
    }
}

/// Косая черта поверх снежинки «без снега». Прорезь вокруг неё отделяет её от лучей
private struct SnowSlash: View {
    let side: CGFloat

    var body: some View {
        ZStack {
            Capsule().frame(width: side * 0.26, height: side * 1.2).blendMode(.destinationOut)
            Capsule().fill(.white).frame(width: side * 0.09, height: side * 1.14)
        }
        .rotationEffect(.degrees(-45))
    }
}

/// Плашка снега, как в «Живых обоях»: 5 кнопок на одной тёмной капсуле с тонким светлым краем
struct SnowPlate: View {
    /// ширина столбика (LeftColumn): кружок, шаг и поля — из неё
    let side: CGFloat
    /// кружок снежинки, если задан отдельно («С друзьями», р7: размер «‹»)
    var disc: CGFloat?

    var body: some View {
        let d = disc ?? LeftColumn.disc(side), p = LeftColumn.pad(disc: d), st = LeftColumn.pitch(disc: d)
        VStack(spacing: 0) {
            ForEach(0..<SceneColumn.snows.count, id: \.self) { i in SnowKey(kind: SceneColumn.snows[i], side: d, pitch: st) }
        }
        .padding(.vertical, p)
        .frame(width: LeftColumn.plateWidth(disc: d))
        .background {
            Capsule().fill(.black.opacity(0.46))
                .overlay { Capsule().strokeBorder(.white.opacity(0.3), lineWidth: 0.8) }
        }
        .animation(.easeOut(duration: 0.22), value: SnowChoice.shared.kind)
        .accessibilityElement(children: .contain)
    }
}

/// Нарисованный кружок кнопок фона и снега: тёмный с тонким светлым краем, выбранный — розовый с белым ободком. Зона касания не меньше 44
struct SceneDisc<Content: View>: View {
    let side: CGFloat
    var on = false
    @ViewBuilder let content: Content

    static var pink: Color { Color(hex: 0xF59AC4) }
    static var rose: LinearGradient { LinearGradient(colors: [Color(hex: 0xF7A9CD), Color(hex: 0xE2649F)], startPoint: .top, endPoint: .bottom) }
    static var dusk: LinearGradient { LinearGradient(colors: [Color(hex: 0x3D3442), Color(hex: 0x1E1A23)], startPoint: .top, endPoint: .bottom) }

    var body: some View {
        content
            .frame(width: side, height: side)
            .background { Circle().fill(on ? Self.rose : Self.dusk) }
            .overlay { Circle().strokeBorder(.white.opacity(on ? 0.95 : 0.22), lineWidth: on ? 1.6 : 0.8).padding(on ? 1.5 : 0) }
            .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
            .frame(width: max(44, side + 6), height: max(44, side + 6))
            .contentShape(Circle())
    }
}

/// Подарок с цифрой фона: касание — следующий фон по кругу
struct BackdropKey: View {
    var side: CGFloat = 32
    /// у ёлки-фото фон свой: подарок бледный и не нажимается
    var enabled = true
    @ObservedObject private var back = SceneBack.shared
    @ObservedObject private var shop = Shop.shared

    var body: some View {
        let n = back.number
        Button { Haptics.tap(); back.next(); SceneLook.report() } label: {
            SceneDisc(side: side) {
                ArtImage(path: "modern/pairs/one_20", points: side * 0.74, lane: .strip).frame(width: side * 0.74, height: side * 0.74)
            }
            // р7 (владелец): цифра — ровно в середине кружка подарка
            .overlay(alignment: .center) {
                Text(String(n))
                    .font(.system(size: max(13, (side * 0.21).rounded()), weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(.white)
                    .frame(minWidth: max(18, (side * 0.29).rounded()), minHeight: max(18, (side * 0.29).rounded()))
                    .background(Circle().fill(SceneDisc<EmptyView>.rose))
                    .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1))
                    .allowsHitTesting(false)
            }
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(L("show.back")).accessibilityValue(String(n))
        .accessibilityIdentifier("key.scene.back")
        .animation(.easeOut(duration: 0.2), value: n)
    }
}

/// Столбик снега и фона (одиночный режим и «С друзьями», владелец 23.12 вечер): сверху плашка из 5 кнопок снега (розовый, блестящий, белый,
/// синий, без снега), под ней подарок с цифрой фона — чуть крупнее снежинок. Размеры — LeftColumn
struct SceneColumn: View {
    /// сторона подарка (одиночный: LeftColumn.side — она же ширина столбика)
    var side: CGFloat = 74
    /// кружок снежинки, если задан отдельно («С друзьями», р7: размер «‹», FriendsFrameLayout.snowDisc); иначе side / 1,15
    var disc: CGFloat?
    /// у ёлки-фото фон свой: подарок бледный
    var gift = true

    /// видимая высота столбика: от верха плашки до низа подарка
    static func height(side: CGFloat) -> CGFloat { LeftColumn.height(side) }
    /// ширина зоны касания
    static func width(side: CGFloat) -> CGFloat { max(44, side + 6) }
    /// кнопки по порядку сверху вниз
    static let snows: [SnowKind?] = [.pink, .sparkle, .white, .blue, nil]

    var body: some View {
        let d = disc ?? LeftColumn.disc(side)
        VStack(spacing: LeftColumn.gap(disc: d)) {
            SnowPlate(side: side, disc: d).frame(height: LeftColumn.plate(disc: d))
            // зона касания подарка (не меньше 44) может выйти за видимый кружок — место в столбике по видимому
            BackdropKey(side: side, enabled: gift).frame(height: side)
        }
        // середина рамки = середина видимого столбика: ставить .position(x: …, y: верх + высота видимого столбика / 2)
        .frame(width: max(Self.width(side: side), LeftColumn.plateWidth(disc: d)), height: LeftColumn.height(disc: d, gift: side))
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// Снег на главном экране, до самого низа экрана (и за нижней стеклянной полоской). На показе — SceneSnow.
/// 23.12 (владелец): снег идёт всегда, при рисовании тоже. р9 (24.12): два слоя — .back позади ёлки над фоном (с вырезом по ёлке)
/// и .front спереди: поверх ёлки и украшений, под кнопками (DecorateScreen). Только картинка — касаний не ловит
struct MainSnow: View {
    @ObservedObject var model: EditorModel
    let layout: DecorLayout
    /// за ёлкой или спереди
    var depth: SnowDepth = .back
    @ObservedObject private var choice = SnowChoice.shared
    /// ёлка-фото приближается или отдаляется (0,6 с): вырез под ёлку стоит сразу на конечном месте — снег на это время гаснет, не прыгает
    @State private var zooming = false
    @State private var zoomEnd: Task<Void, Never>?

    var body: some View {
        let shape = model.catalog.shape(model.tree)
        ZStack(alignment: .topLeading) {
            if let k = choice.kind, !model.lit, !zooming {
                SnowCurtain(kind: k, size: layout.size, hole: depth == .back ? shape.snowHole(in: layout.stage(shape, near: model.near), pad: 4) : [], depth: depth)
                    .id(k).transition(.opacity)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
        .animation(.easeInOut(duration: 0.5), value: model.lit)
        .animation(.easeInOut(duration: 0.5), value: choice.kind)
        .animation(.easeInOut(duration: 0.2), value: zooming)
        .onChange(of: model.near) { _, _ in
            guard shape.photo != nil else { return }
            zooming = true
            zoomEnd?.cancel()
            zoomEnd = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 650_000_000)
                if !Task.isCancelled { zooming = false }
            }
        }
    }
}

/// Снег на экране «С друзьями». У каждого свой выбор снега. р9 (24.12): .back — позади ёлки над фоном (с вырезом по ёлке),
/// .front — спереди, поверх ёлки и украшений, под рамкой плиток и кнопками (FriendsDecorate). Только картинка — касаний не ловит
struct FriendsSnow: View {
    let size: CGSize
    let hole: [CGPoint]
    /// за ёлкой или спереди
    var depth: SnowDepth = .back
    @ObservedObject private var choice = SnowChoice.shared

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let k = choice.kind { SnowCurtain(kind: k, size: size, hole: depth == .back ? hole : [], depth: depth).id(k).transition(.opacity) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
