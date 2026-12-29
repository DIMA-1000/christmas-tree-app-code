import CoreGraphics

/// Раскладка главного экрана: кнопки слева вверху, снежинки, показ, соседние ёлки, замочек, меню видов, панель рисовалки
extension DecorLayout {
    // MARK: левый столбик (одинаковый с «С друзьями», владелец 23.12): «‹» · 5 кнопок снега и подарок — один ровный столбик шириной «‹»;
    // р8 (владелец 24.12): снег шириной с «‹» — столбик стал выше, и «сохранить · убрать всё · шаг назад» под ним ложились бы на ветки
    // (на 15-м — на сам контур ёлки). Поэтому эти три — вторым столбиком правее «‹», вверху у макушки, где ёлка узкая (как второй столбик
    // снега в «С друзьями»; плиток ёлок там больше нет)
    /// диаметр кружка
    var topDisc: CGFloat { Self.topDisc(size) }
    /// тот же круг у «‹» на всех страницах (BackKey): показ, галерея, фото, квест, «С друзьями»
    static func topDisc(_ size: CGSize) -> CGFloat {
        size.height <= 667 ? 37 : size.width <= 390 ? 40 : (43 * min(1.6, max(0.9, size.width / 393))).rounded()
    }
    /// просвет между тремя кнопками второго столбика
    private var keyGap: CGFloat { 6 }
    private var keyPitch: CGFloat { topDisc + keyGap }
    /// просвет между столбиками
    var keyColumnGap: CGFloat { small ? 6 : 8 }
    /// «‹» — назад к вопросу «Как будем украшать ёлку?»: самая верхняя, как на всех страницах
    var back: CGPoint { CGPoint(x: margin + topDisc / 2, y: keysLine + topDisc / 2) }
    /// второй столбик: вровень с «‹», правее столбика снега
    var save: CGPoint { CGPoint(x: back.x + topDisc + keyColumnGap, y: back.y) }
    var trash: CGPoint { CGPoint(x: save.x, y: save.y + keyPitch) }
    /// «шаг назад» — нижняя во втором столбике
    var undo: CGPoint { CGPoint(x: trash.x, y: trash.y + keyPitch) }
    /// видимое место второго столбика
    var keyColumnRect: CGRect { CGRect(x: save.x - topDisc / 2, y: save.y - topDisc / 2, width: topDisc, height: undo.y - save.y + topDisc) }

    /// место кнопок слева вместе с просветами, до края экрана: украшения сюда не вешаются, даже когда кнопки спрятаны
    var keysZone: CGRect {
        CGRect(x: 0, y: 0, width: keyColumnRect.maxX + 10, height: max(sceneColumnRect.maxY, keyColumnRect.maxY) + 12)
    }
    /// р8: то же по отдельности — под «‹» со снегом (узкое, до низа подарка) и второй столбик (шире, короткое): между ними ветки свободны
    var keysZones: [CGRect] {
        [CGRect(x: 0, y: 0, width: max(back.x + topDisc / 2, sceneColumnRect.maxX) + 10, height: sceneColumnRect.maxY + 12),
         CGRect(x: 0, y: 0, width: keyColumnRect.maxX + 10, height: keyColumnRect.maxY + 12)]
    }
    /// верх первого столбика: «‹», снег и подарок — у макушки, где ёлка узкая
    var crownZone: CGRect { CGRect(x: 0, y: 0, width: max(back.x + topDisc / 2, sceneColumnRect.maxX) + (small ? 6 : 10), height: sceneColumnRect.maxY + 6) }
    /// второй столбик с просветом справа
    var keyColumnZone: CGRect { CGRect(x: keyColumnRect.minX, y: 0, width: keyColumnRect.width + 10, height: keyColumnRect.maxY + 6) }

    // MARK: 5 кнопок снега и подарок (вид SceneColumn) — прямо под «‹», ровно его ширины, одним столбиком с ним (р8, владелец 24.12)
    /// ширина столбика и сторона подарка — диаметр «‹»
    var sceneSide: CGFloat { topDisc }
    /// кружок снежинки: плашка снега вместе с полями ровно шириной «‹»
    var snowDisc: CGFloat { LeftColumn.disc(width: sceneSide) }
    /// середина столбика по x (по середине «‹») и его верх
    var sceneColumnX: CGFloat { back.x }
    var sceneColumnTop: CGFloat { back.y + topDisc / 2 + LeftColumn.below(small: small) }
    /// видимое место столбика: плашка снега и подарок
    var sceneColumnRect: CGRect { CGRect(x: sceneColumnX - sceneSide / 2, y: sceneColumnTop, width: sceneSide, height: LeftColumn.height(disc: snowDisc, gift: sceneSide)) }

    // MARK: показ ёлки: одна ёлка, как можно крупнее, над затвором
    /// место сцены на экране: ёлка посередине, верхушка под вырезом, подставка над затвором
    func show(_ shape: TreeShape) -> CGRect {
        let up = small ? 22 : max(16, top - 6), low = showPoint.y - shutter / 2 - (small ? 16 : 22), h0 = scene.width / 0.6
        let half = max(0.1, CGFloat(shape.far * shape.width))
        let crown = CGFloat(crownTop(shape, Self.crownWidth)), foot = CGFloat(shape.bottom)
        let k = min((size.width - 28) / (half * 2 * scene.width), (low - up) / ((foot - crown) * h0))
        let w = scene.width * k, h = w / 0.6
        return CGRect(x: size.width / 2 - CGFloat(shape.cx) * w, y: low - foot * h, width: w, height: h)
    }

    // MARK: низ места ёлки — край стеклянной полосы (р6: подставка под стеклом), над ним в углах — кнопки соседних ёлок
    var lineY: CGFloat { keysTop }
    /// кнопка соседней ёлки: крупная, нарисованная целиком, непрозрачная (владелец 23.12)
    var treeKey: CGSize { CGSize(width: small ? 66 : 78, height: small ? 34 : 42) }
    /// где кнопка ловит палец: шире и выше самой кнопки, до края экрана и до линии
    var treeZone: CGSize { CGSize(width: treeKey.width + margin * 2 + 8, height: treeKey.height + 10) }
    /// кнопки соседних ёлок — у подставки, низом почти на стеклянной полосе (тонкой линии больше нет): ниже нижних веток
    private var treeY: CGFloat { keysTop - 5 - treeKey.height / 2 }
    var prevTree: CGPoint { CGPoint(x: treeZone.width / 2, y: treeY) }
    /// справа; если столбик плиток справа доходит до кнопки (SE: 7 плиток до самой полосы) — кнопка встаёт левее столбика
    var nextTree: CGPoint {
        let right = rail.maxY > treeY - treeZone.height / 2 ? rail.minX - 2 : size.width
        return CGPoint(x: right - treeZone.width / 2, y: treeY)
    }

    /// низ веток всех ёлок (самый высокий из них): отсюда и до линии — широкая полоса листания
    private var branchFloor: CGFloat { trees.map { scene.minY + Self.inkFloor($0) * scene.height }.min() ?? lineY - 40 }
    /// под ёлкой, от нижних веток до линии, между кнопками соседних ёлок: провели вбок — другая ёлка.
    /// Начинается на 24 точки выше низа веток: туда легко попасть пальцем
    var swipeBelt: CGRect {
        let y = min(branchFloor - 24, lineY - treeZone.height - 8)
        return CGRect(x: treeZone.width, y: y, width: nextTree.x - treeZone.width / 2 - treeZone.width, height: lineY - y)
    }
    /// Полоса жеста строго под нижним контуром именно активной ёлки, включая приближение.
    /// Если до стекла всего 3 pt, берём ещё верх его прозрачной грани в пределах сцены:
    /// стекло само касаний не ловит, реальные кнопки остаются поверх SceneTouch.
    /// Касание в этой же полосе остаётся касанием для украшения, а не сменой ёлки.
    func swipeBelt(for shape: TreeShape) -> CGRect {
        let x = swipeBelt.minX, width = swipeBelt.width
        let floor = TreeFit.branchFloor(shape, in: stage)
        let y = max(0, floor + 0.5)
        let end = min(stage.maxY, max(lineY, floor + 20))
        return CGRect(x: x, y: y, width: max(0, width), height: max(0, end - y))
    }
    /// тонкая стрелка ↔ под ёлкой, у самой линии; посередине — просвет под подставку
    var turnArrowY: CGFloat { lineY - (small ? 6 : 8) }
    var turnArrowGap: CGFloat { (scene.width * 0.26).rounded() }
    /// левый край подсказки: правее левого столбика на её высоте
    var hintLeft: CGFloat {
        let band = CGRect(x: 0, y: scene.minY + hintY - 34, width: size.width, height: 68)
        let over = ([sceneColumnRect] + [back, save, trash, undo].map { disc($0, topDisc) }).filter { $0.intersects(band) }.map(\.maxX).max() ?? 0
        return max(margin, over + 8)
    }
    private func disc(_ c: CGPoint, _ d: CGFloat) -> CGRect { CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d) }

    // MARK: замочек закрытой ёлки: сердечко слева у середины ёлки, половина на ветках, половина на тёмном
    var lockSide: CGFloat { (size.width * 0.25).rounded() }
    /// в координатах экрана: кнопок слева не закрывает — правее них, если они на той же высоте, иначе у края ёлки
    func lockPoint(_ s: TreeShape) -> CGPoint {
        let t = 0.5, r = stage, edge = r.minX + CGFloat(s.cx - s.half(at: t)) * r.width, y = r.minY + CGFloat(s.sceneY(t)) * r.height
        let beside = keysZones.filter { y - lockSide / 2 < $0.maxY }.map { $0.maxX - 4 + lockSide / 2 }.max() ?? margin + lockSide / 2
        return CGPoint(x: max(beside, edge), y: y)
    }

    // MARK: меню видов: над красным шаром ещё два, мишура и гирлянда, к ним наискосок пунктир
    var kindSide: CGFloat { (button * 1.15).rounded() }
    var kindPoints: [CGPoint] {
        // выше кнопки соседней ёлки
        let c = slot(3), dx = kindSide * 0.85, y = min(c.y - button / 2 - kindSide * 1.35, treeY - treeKey.height / 2 - kindSide / 2 - 4)
        // лента на низком экране доходит до меню — оно встаёт левее неё
        let left = y - kindSide / 2 < rail.maxY - railPeek ? max(0, c.x + dx + kindSide / 2 + 4 - rail.minX) : 0
        return [CGPoint(x: c.x - dx - left, y: y), CGPoint(x: c.x + dx - left, y: y)]
    }

    // MARK: показ: подарок справа внизу и столбик фонов над ним
    /// в показе остальных кнопок нет: затвор и его соседи стоят ниже, посередине пустого низа
    var showPoint: CGPoint { CGPoint(x: size.width / 2, y: ((rowY + lowY) / 2).rounded()) }
    /// «Сохранить» и «Отправить» по бокам затвора
    var showDisc: CGFloat { small ? 42 : (48 * k).rounded() }
    var showStep: CGFloat { shutter / 2 + showDisc / 2 + 24 }
    var gift: CGPoint { CGPoint(x: size.width - margin - 22, y: showPoint.y) }
    var backVisible: Int { 4 }
    var backRail: CGRect {
        let h = strip(backVisible) + railPeek * 2
        return CGRect(x: rail.minX, y: gift.y - 40 - h, width: rail.width, height: h)
    }

    // MARK: панель рисовалки снизу: сцена приподнимается, ничего не закрыто
    /// на 30 % выше прежней (владелец 23.12): кнопки крупнее, места больше
    var panelHeight: CGFloat { small ? 182 : 240 }
    /// ёлка при рисовалке больше не поднимается (владелец 23.12: ёлка стоит на месте): панель ложится поверх низа ёлки
    var lift: CGFloat { 0 }
    /// низ нижних веток, доля высоты сцены: ниже не рисуют, там палец закрывает рисовалку
    static func inkFloor(_ s: TreeShape) -> CGFloat { CGFloat(s.top + s.height * 0.94) }
    /// полоса над панелью, от нижних веток до неё самой: потянули вниз — рисовалка закрылась
    /// Не меньше 22 точек над краем панели: потянуть вниз чуть выше края — тоже закрыть
    func panelCatch(_ s: TreeShape) -> CGFloat { max(22, size.height - panelHeight - (stage.minY - lift + Self.inkFloor(s) * stage.height)) }
}
