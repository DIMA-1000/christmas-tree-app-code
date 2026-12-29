import CoreGraphics

/// Раскладка главного экрана. Внизу — затвор с ползунком посередине и по треугольнику с боков: слева пары и сердце, под ними рисовалка; справа красный шар и шестерёнка, под ними галерея.
/// Окна с рамкой нет: ёлка стоит прямо на экране; сцена 3:5 — то, что попадёт в снимок.
/// Части: здесь — низ, сцена, лента, «в руке»; кнопки слева, снег, показ, соседние ёлки, замочек, меню, рисовалка — DecorLayout+Keys; ёлка-фото крупно — DecorLayout+Near
struct DecorLayout: Equatable {
    let size: CGSize
    let top: CGFloat
    /// формы всех ёлок: карточки ленты такие, чтобы ветки ни одной из них не зашли под ленту; при смене ёлки лента не прыгает
    let trees: [TreeShape]
    /// где сцена на экране сейчас: ёлку-фото украшают крупно (near). Нет — обычное место (scene)
    private(set) var lens: CGRect?
    var stage: CGRect { lens ?? scene }
    /// та же раскладка, но сцена стоит в этом месте экрана: касания, «в руке» и лента считаются от него
    func looking(at r: CGRect) -> DecorLayout { var c = self; c.lens = r == scene ? nil : r; return c }
    /// карточка ленты: как обычно, а где веткам тесно — чуть меньше
    private(set) var card: CGFloat = 0

    init(size: CGSize, top: CGFloat, trees: [TreeShape] = []) {
        self.size = size; self.top = top; self.trees = trees
        // р6: плитки как раньше на широкой ёлке (0,16 ширины экрана) — столбик кончается над кнопкой соседней ёлки справа
        card = (size.width * 0.16).rounded()
        // controls (23.12): 7 плиток столбика целиком над стеклянной полосой
        card = min(card, ((deck.top - 8 - (autoTop + autoHeight + 2) - railPeek * 2 - railGap * CGFloat(railVisible - 1)) / CGFloat(railVisible)).rounded(.down))
        fit()
    }

    /// левый край сцены и её ширина: подбирает fit()
    private(set) var shift: CGFloat = 0
    private(set) var sceneWidth: CGFloat = 0

    /// size (р6, F — владелец 23.12): ёлка как можно крупнее. Макушка — под вырезом (crownLine), ствол и подставка уходят под стеклянную
    /// полосу: нижние ветки кончаются чуть выше неё (TreeFit). Верхняя часть всех ёлок не заходит под кнопки и ленту (keep), нижние ветки
    /// могут — туда не вешают (keysZone, rightLimit). Ось посередине экрана, тесно — чуть в сторону (не больше 4 % ширины), иначе мельче
    private mutating func fit() {
        let floor = keysTop - TreeFit.glassGap, lowF = CGFloat(low), crownF = CGFloat(crown)
        var w = (max(100, floor - crownLine) / max(0.1, lowF - crownF) * CGFloat(TreeShape.sceneAspect)).rounded(.down)
        let most = (size.width * TreeFit.drift).rounded()
        let shifts = [CGFloat(0)] + stride(from: CGFloat(2), through: most, by: 2).flatMap { [-$0, $0] }
        while w > size.width * 0.5 {
            sceneWidth = w
            for dx in shifts {
                shift = ((size.width - w) / 2 + dx).rounded()
                let r = scene, keep = keep
                if trees.allSatisfy({ TreeFit.fits($0, r, size: size, keep: keep) }) { return }
            }
            w -= 1
        }
        sceneWidth = w; shift = ((size.width - w) / 2).rounded()
    }

    /// под чем верхняя часть ёлок не бывает: «‹», снег и подарок, сохранить, корзина, шаг назад, Auto, плитки ленты, украшение «в руке»
    var keep: [CGRect] {
        let d = topDisc, left = [back, save, trash, undo].map { CGRect(x: $0.x - d / 2, y: $0.y - d / 2, width: d, height: d) }
        let auto = CGRect(x: autoPoint.x - autoWidth / 2, y: autoPoint.y - autoHeight / 2, width: autoWidth, height: autoHeight)
        let cards = CGRect(x: cardsLeft, y: rail.minY, width: card, height: rail.height)
        return left + [sceneColumnRect, auto, cards, handOnScreen(pair: false).insetBy(dx: -4, dy: -4), handOnScreen(pair: true).insetBy(dx: -4, dy: -4)]
    }

        /// масштаб от ширины экрана
    var k: CGFloat { min(1.6, max(0.9, size.width / 393)) }
    var small: Bool { size.height <= 667 }
    /// 12, 13 и mini: кнопки чуть меньше, чем на 15-м и больших
    var middle: Bool { !small && size.width <= 390 }

    // MARK: низ экрана: две строки по одной сетке из пяти колонок
    /// видимый круг затвора: такой же, как соседние кнопки
    var shutter: CGFloat { button }
    var margin: CGFloat { small ? 12 : (16 * k).rounded() }
    /// нижняя строка лежит почти на краю экрана: дальше от кнопок соседних ёлок
    var bottomGap: CGFloat { small ? 3 : middle ? 9 : (14 * k).rounded() }
    var button: CGFloat { small ? 38 : middle ? 46 : (52 * k).rounded() }
    /// воздух между строками и над верхней
    private var rowGap: CGFloat { small ? 10 : middle ? 9 : (8 * k).rounded() }
    var lowY: CGFloat { size.height - bottomGap - button / 2 }
    var rowY: CGFloat { lowY - button - rowGap }
    var shutterPoint: CGPoint { CGPoint(x: size.width / 2, y: rowY) }
    /// середина колонки 0…4: крайние — у полей, средняя — по центру экрана
    private func column(_ i: CGFloat) -> CGFloat { margin + button / 2 + (size.width - margin * 2 - button) / 4 * i }

    /// треугольники: вверху 0 и 1 слева, 3 и 5 справа; 2 и 4 — внизу, ровно между верхними
    func slot(_ i: Int) -> CGPoint {
        switch i {
        case 0: CGPoint(x: column(0), y: rowY)
        case 1: CGPoint(x: column(1), y: rowY)
        case 2: CGPoint(x: column(0.5), y: lowY)
        case 3: CGPoint(x: column(3), y: rowY)
        case 4: CGPoint(x: column(3.5), y: lowY)
        default: CGPoint(x: column(4), y: rowY)
        }
    }
    /// controls (23.12): низ ёлки — верх стеклянной полосы с 9 кнопками (App/Controls/ControlsLayout)
    var keysTop: CGFloat { deck.top }
    /// кнопка-картинка пар и сердце: фигурные, поэтому чуть крупнее круглых
    var pairSide: CGFloat { (button * 1.04).rounded() }
    var pairPoint: CGPoint { slot(0) }
    var heartSide: CGFloat { (button * 1.04).rounded() }
    var heartPoint: CGPoint { slot(1) }

    /// ползунок размера: под затвором, короткий, ровно по центру; на одной линии с рисовалкой и галереей
    var sizeBar: CGRect {
        let w = (size.width * 0.262).rounded()
        return CGRect(x: (size.width - w) / 2, y: lowY - 24, width: w, height: 44)
    }

    // MARK: сцена 3:5. Ёлка стоит высоко и никуда не двигается (владелец 23.12): макушка почти под вырезом; р6 (F): ёлка как можно крупнее —
    // ствол и подставка под стеклянной полосой, нижние ветки чуть выше неё (fit)
    /// верх украшения-верхушки самой высокой ёлки: сразу под островом или чёлкой (остров кончается на 11 pt выше безопасной зоны), на SE — под строкой часов
    var crownLine: CGFloat { top > 30 ? top - 9 : top + 2 }
    /// верх самой высокой ёлки вместе с украшением-верхушкой, доля сцены
    private var crown: Double { max(0, trees.map { crownTop($0, Self.crownWidth) }.min() ?? 0) }
    /// низ нижних веток самой низкой ёлки, доля сцены
    var low: Double { trees.map(TreeFit.low).max() ?? 0.97 }
    var scene: CGRect {
        let h = sceneWidth / CGFloat(TreeShape.sceneAspect)
        return CGRect(x: shift, y: (keysTop - TreeFit.glassGap - CGFloat(low) * h).rounded(), width: sceneWidth, height: h)
    }

    /// ветки ёлки в точках экрана: самое широкое место от макушки до высоты y
    func branches(_ s: TreeShape, to y: CGFloat) -> (left: CGFloat, right: CGFloat) {
        let r = stage, t = min(1, (Double((y - r.minY) / r.height) - s.top) / s.height)
        let far = [0] + (s.reach ?? s.edges.map(\.half)), i = min(far.count - 1, Int((max(0, t) * Double(far.count - 1)).rounded(.up)))
        let half = far[i] * s.width
        return (r.minX + CGFloat(s.cx - half) * r.width, r.minX + CGFloat(s.cx + half) * r.width)
    }

    /// ширина украшения-верхушки в каталоге (доли ширины сцены); вешается × DecorScale.big
    static let crownWidth = 0.17
    /// верх украшения такой ширины в долях высоты сцены: посажена как в EditorModel.tipItem
    func crownTop(_ s: TreeShape, _ w: Double) -> Double { s.tip.y + TreeShape.topperSeat - w * TreeShape.sceneAspect }
    /// место новой верхушки на экране
    func topper(_ s: TreeShape) -> CGRect {
        let r = stage, d = Self.crownWidth * DecorScale.big, w = CGFloat(d) * r.width
        return CGRect(x: r.minX + CGFloat(s.tip.x) * r.width - w / 2, y: r.minY + CGFloat(crownTop(s, d)) * r.height, width: w, height: w)
    }

    // MARK: лента справа: «Auto» сразу под значками часов, под ним 6 целых карточек, рамка на третьей; над ними и под ними — только птички
    /// controls (23.12): всегда 7 плиток, выбранная — посередине
    var railVisible: Int { 7 }
    var railFrame: Int { 3 }
    var railGap: CGFloat { small ? 4 : 5 }
    /// полоса птички «вверх» над первой карточкой и «вниз» под последней: ни карточек, ни подложки в ней нет
    var railPeek: CGFloat { small ? 15 : 18 }
    /// низ пятой карточки: до него ветки под ленту не заходят, под шестую кончик ветки зайти может
    var railClear: CGFloat { rail.minY + railPeek + strip(5) }
    /// 1 мм до края экрана
    var railRight: CGFloat { 6 }
    var autoHeight: CGFloat { small ? 21 : 24 }
    var autoWidth: CGFloat { card }
    private var autoTop: CGFloat { small ? 22 : max(30, top - 16) }
    /// верх кнопок слева и украшения «в руке»
    var keysLine: CGFloat { small ? 22 : max(24, top - 8) }
    func strip(_ n: Int) -> CGFloat { CGFloat(n) * card + CGFloat(n - 1) * railGap }
    var rail: CGRect {
        let w = max(44, card + 8)
        return CGRect(x: size.width - railRight + 4 - w, y: autoTop + autoHeight + 2, width: w, height: strip(railVisible) + railPeek * 2)
    }
    var autoPoint: CGPoint { CGPoint(x: size.width - railRight - autoWidth / 2, y: autoTop + autoHeight / 2) }
    /// левый край карточек (зона касания ленты шире на 4)
    var cardsLeft: CGFloat { size.width - railRight - card }

    /// до какого x (в координатах сцены) можно вешать на высоте y: рядом с лентой — до неё, ниже ленты — вся сцена
    func rightLimit(_ y: CGFloat) -> CGFloat {
        let s = stage, near = min(s.width, rail.minX - s.minX), k = min(1, max(0, (y + s.minY - rail.maxY) / 30))
        return near + (s.width - near) * k
    }

    // MARK: украшение «в руке» — между верхушкой и лентой, как можно выше
    /// от ширины экрана, а не сцены: размер ёлки подбирается по месту «в руке» (fit)
    var previewSide: CGFloat { (size.width * 0.195).rounded() }
    /// вместе с пунктиром
    private var previewBox: CGFloat { previewSide + 8 }
    /// левее «Auto», чуть ниже строки часов: запас на экраны с другим вырезом
    private var previewTop: CGFloat { keysLine + (small ? 6 : 8) }
    var preview: CGPoint { CGPoint(x: size.width - railRight - autoWidth - 6 - previewBox / 2, y: previewTop + previewBox / 2) }

    /// половинка пары чуть мельче одиночного украшения
    static let pairPart: CGFloat = 0.56
    /// пара стоит на полсантиметра ниже одиночного: обе половинки спокойно помещаются
    private var pairDrop: CGFloat { 30 }

    /// место украшения «в руке» в координатах сцены. Пара стоит узким столбиком ниже одиночного, правый край тот же
    func hand(pair: Bool) -> CGRect { handOnScreen(pair: pair).offsetBy(dx: -stage.minX, dy: -stage.minY) }

    /// то же место в точках экрана: от сцены не зависит
    func handOnScreen(pair: Bool) -> CGRect {
        let h = pair ? (previewSide * Self.pairPart * 2 + 12).rounded() : previewSide, w = pair ? (previewSide * Self.pairPart).rounded() : previewSide
        return CGRect(x: preview.x + previewSide / 2 - w, y: previewTop + 4 + (pair ? pairDrop : 0), width: w, height: h)
    }

    /// подсказка — в координатах сцены, под украшением «в руке»: верхушку и ленту не закрывает
    var hintY: CGFloat { hand(pair: true).maxY + 40 }
}
