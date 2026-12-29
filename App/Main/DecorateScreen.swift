import SwiftUI

/// Главный экран — сразу ёлка. Корень только раскладывает блоки и ни на что частое не подписан:
/// каждый блок слушает своё и перестраивается сам, пока игрушку тащат — движется только она
struct DecorateScreen: View {
    let flow: MainFlow
    @ObservedObject private var lang = Lang.shared
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let model = flow.model, id = lang.current.id
        GeometryReader { geo in
            let full = CGSize(width: geo.size.width, height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
            let LO = DecorLayout(size: full, top: geo.safeAreaInsets.top, trees: model.catalog.trees.map(\.shape))
            ZStack(alignment: .topLeading) {
                MainSky(model: model, layout: LO)
                // scene: фон за ёлкой есть всегда (подарок с цифрой листает по кругу); у ёлки-фото — её собственный
                MainBackdrop(model: model, size: LO.size)
                // снег по кнопкам-снежинкам: половина позади ёлки, слева и справа от неё (с вырезом по ёлке)
                MainSnow(model: model, layout: LO, depth: .back)
                MainStage(model: model, flow: flow, layout: LO, lang: id)
                // р9 (владелец 24.12): вторая половина снега — спереди, по ёлке и украшениям; под кнопками; только картинка, касаний не ловит
                MainSnow(model: model, layout: LO, depth: .front)
                // controls (23.12): тонкую линию заменила стеклянная полоса; столбик справа — 7 плиток открытой кнопки (App/Controls)
                ControlsRail(model: model, flow: flow, layout: LO, lang: id)
                MainTopKeys(model: model, flow: flow, layout: LO, lang: id)
                MainShow(model: model, back: flow.back, layout: LO, lang: id)
                // controls (23.12): стеклянная полоса, 9 кнопок украшений (р8: без квадрата выбранной), рисовалка, галерея, затвор, размер, шестерёнка
                SoloControls(model: model, flow: flow, layout: LO, lang: id)
                TreeTour(model: model, flow: flow, layout: LO, lang: id)
                MainPlates(model: model, layout: LO, lang: id)
                MainFlying(flow: flow, layout: LO)
                MainPaint(model: model, layout: LO, lang: id)
                ShopWatch(flow: flow)
            }
            .frame(width: full.width, height: full.height, alignment: .topLeading)
            // раскладка — от самого верха экрана, а не от безопасной зоны
            .offset(y: -geo.safeAreaInsets.top)
            // Auto и касание карточки на ёлке-фото крупно: игрушка не под лентой и не за краем
            // р6: и не под кнопками соседних ёлок и не под стеклом (ёлка крупнее, нижние ветки заходят под них)
            .task(id: LO) { model.room = { LO.room($0) }; model.reach = { LO.reach($0, near: $1) } }
        }
        .background { TouchSpy { flow.wake.touch() }.frame(width: 1, height: 1).accessibilityHidden(true) }
        // вернулись на главный экран — ёлка-фото снова целиком
        .onAppear {
            flow.wake.touch(); model.farther()
            #if DEBUG
            if Demo.near { model.closer() }
            #endif
        }
        // r7: ушли на первый экран (свайп от края идёт и во время отсчёта 3-2-1 и показа) — отсчёт и показ гаснут,
        // иначе за первым экраном щёлкает отбой и 20 секунд идёт невидимый показ
        .onDisappear { flow.leaveScreen() }
        .environment(\.layoutDirection, .leftToRight)
        // Горка размера стоит около полоски Home. Первый жест снизу должен получить редактор;
        // повторный намеренный системный жест остаётся доступен. Другие страницы не меняем.
        .defersSystemGestures(on: .bottom)
        .task(id: phase) {
            guard phase == .active else { return }
            await Breeze.shared.run { flow.busy }
        }
        .onChange(of: phase) { _, p in if p == .active { flow.wake.touch() } else { flow.pause(hide: p == .background) } }
    }
}
