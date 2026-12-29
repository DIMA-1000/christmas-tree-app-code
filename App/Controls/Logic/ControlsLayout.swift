import CoreGraphics

/// Раскладка нижней стеклянной полосы (23.12, владелец): в одиночном режиме и «С друзьями».
/// Нижний ряд — пять колонок: ретро-гирлянды и ретро-мишура, сердечки посередине, гирлянды и мишура.
/// Одиночный (р8, владелец 24.12): квадрата выбранной над сердечками нет — верхние 4 кнопки (ретро-игрушки, ретро-пары, игрушки, пары)
/// стоят ровно между нижними, «кирпичиком», с тем же шагом. «С друзьями»: верхние 4 — над нижними, посередине половинки «55/55» и «Осталось».
/// В одиночном ниже — компактная строка: рисовалка, галерея, затвор 3-2-1, размер, шестерёнка
struct ControlsLayout: Equatable {
    let size: CGSize
    /// одиночный режим: есть нижняя компактная строка
    let solo: Bool

    var k: CGFloat { min(1.6, max(0.9, size.width / 393)) }
    var small: Bool { size.height <= 667 }
    var middle: Bool { !small && size.width <= 390 }
    /// SE с крупным видом (320×568): кнопки чуть меньше, чтобы 7 плиток справа остались не меньше 44
    var tiny: Bool { size.height < 600 }

    /// G (владелец 23.12, вечер): на SE и 12/13 mini (экран до 375 pt шириной) 9 кнопок украшений — скруглённые прямоугольники
    /// шириной в 1,5 кружка (сколько помещается при зазоре около 1 мм), высота прежняя; на остальных — круглые, чуть крупнее прежних
    var rect: Bool { size.width <= 375 }
    /// зазор около 1 мм: между прямоугольниками и между рядами кнопок
    var hair: CGFloat { 6 }
    /// высота кнопки украшений (у круглой — диаметр): на больших iPhone крупнее прежних 50/54
    var orb: CGFloat { tiny ? 38 : small ? 42 : middle ? (rect ? 50 : 53) : (57 * k).rounded() }
    /// ширина кнопки украшений: прямоугольник — 1,5 высоты, но не шире пятой части ряда с зазорами; круг — диаметр.
    /// «С друзьями» (р8): прямоугольники чуть уже, если иначе половинкам посередине не хватит места на «110/110»
    var orbWidth: CGFloat {
        guard rect else { return orb }
        let fifth = (size.width - margin * 2 - hair * 4) / 5, room = (size.width - margin * 2 - hair * 2 - centre) / 4
        return min((orb * 1.5).rounded(), (solo ? fifth : min(fifth, room)).rounded(.down))
    }
    /// скругление прямоугольной кнопки
    var orbCorner: CGFloat { (orb * 0.3).rounded() }
    /// компактные кнопки нижней строки
    var key: CGFloat { small ? 34 : middle ? 38 : (40 * k).rounded() }
    var shutter: CGFloat { tiny ? 38 : small ? 40 : middle ? 44 : (46 * k).rounded() }
    /// поля слева и справа: у прямоугольников уже — им нужна ширина
    var margin: CGFloat { rect ? 8 : small ? 12 : (16 * k).rounded() }
    /// между рядами — около 1 мм (было 9 на больших)
    private var gap: CGFloat { hair }
    /// низ: нижняя строка почти у края экрана
    private var floor: CGFloat { small ? 5 : (12 * k).rounded() }
    /// воздух над верхним рядом до края стекла
    private var pad: CGFloat { small ? 7 : 10 }

    /// середина колонки 0…4 (ровная сетка: нижняя строка одиночного режима и кнопки одиночного)
    func column(_ i: CGFloat) -> CGFloat { margin + orbWidth / 2 + (size.width - margin * 2 - orbWidth) / 4 * i }
    /// середина колонки кнопок украшений 0…4. «С друзьями» (р8): колонки 1 и 3 ближе к краям, если иначе середина уже `centre`
    func keyColumn(_ i: Int) -> CGFloat {
        guard !solo, i == 1 || i == 3 else { return column(CGFloat(i)) }
        let inner = min(column(1), size.width / 2 - centre / 2 - orbWidth / 2)
        return i == 1 ? inner : size.width - inner
    }
    /// место кнопки украшений на экране
    func frame(_ g: DecorGroup) -> CGRect { let p = point(g); return CGRect(x: p.x - orbWidth / 2, y: p.y - orb / 2, width: orbWidth, height: orb) }

    /// нижняя компактная строка (только одиночный)
    var lowY: CGFloat { size.height - floor - max(key, shutter) / 2 }
    /// ряд гирлянд, мишуры и сердечек
    var rowB: CGFloat { solo ? lowY - max(key, shutter) / 2 - gap - orb / 2 : size.height - floor - 6 - orb / 2 }
    /// ряд игрушек и пар
    var rowA: CGFloat { rowB - orb - gap }
    /// верх стеклянной полосы: выше ёлка. Одиночный — сразу над верхним рядом. «С друзьями» — как было с квадратом (р7): посередине
    /// половинкам «55/55» и «Осталось» нужна высота квадрата (на 1,2 кнопки, над сердечками с просветом 5) — иначе на SE строки не помещаются
    var top: CGFloat { ((solo ? rowA - orb / 2 : min(rowA - tallyRoom / 2, rowB - orb / 2 - 5 - tallyRoom)) - pad).rounded(.down) }
    /// «С друзьями»: высота места половинок посередине (прежний квадрат выбранной)
    var tallyRoom: CGFloat { (orb * 1.2).rounded() }
    var glass: CGRect { CGRect(x: 0, y: top, width: size.width, height: size.height - top) }

    /// место кнопки: ретро — слева, обычные — справа; игрушки и пары сверху, гирлянды и мишура снизу; сердечки — середина снизу.
    /// Одиночный (р8): верхние 4 — ровно между нижними (колонки 0,5 · 1,5 · 2,5 · 3,5)
    func point(_ g: DecorGroup) -> CGPoint {
        let up: (Int, CGFloat) -> CGPoint = { i, half in CGPoint(x: solo ? column(half) : keyColumn(i), y: rowA) }
        return switch g {
        case .retroToy: up(0, 0.5)
        case .retroPair: up(1, 1.5)
        case .toy: up(3, 2.5)
        case .pair: up(4, 3.5)
        case .retroGarland: CGPoint(x: keyColumn(0), y: rowB)
        case .retroTinsel: CGPoint(x: keyColumn(1), y: rowB)
        case .heart: CGPoint(x: keyColumn(2), y: rowB)
        case .garland: CGPoint(x: keyColumn(3), y: rowB)
        case .tinsel: CGPoint(x: keyColumn(4), y: rowB)
        }
    }

    // MARK: «С друзьями» (р7, п.11): посередине верхнего ряда — две стеклянные половинки одна над другой:
    // сверху маленькая игрушка и «55/55» в один ряд, снизу «Осталось» и таймер в 2 строки (бок о бок буквы стали бы мелкими).
    // р8 (владелец 24.12): «83/1…» обрезалось — половинки шире, ровно под самое длинное «110/110» без мелких букв (колонки 1 и 3 раздвигаются)

    /// ширина верхней половинки под «110/110»: цифры круглого жирного шрифта около 0,63 кегля (с запасом 4,4 кегля на 7 знаков),
    /// игрушка 0,9 кегля, просвет 3 и поля по 4
    var tallyNeed: CGFloat { (tallyFont * (TallyText.em + TallyText.toy) + TallyText.space + TallyText.pad * 2).rounded(.up) }
    /// просвет от половинок до соседних кнопок
    var tallySide: CGFloat { rect ? 4 : 6 }
    /// середина ряда «С друзьями» между кнопками колонок 1 и 3: половинки и просветы
    var centre: CGFloat { tallyNeed + tallySide * 2 }

    /// место обеих половинок: между кнопками колонок 1 и 3, от верха стекла до сердечек
    var tally: CGRect {
        let side = tallySide
        let l = keyColumn(1) + orbWidth / 2 + side, r = keyColumn(3) - orbWidth / 2 - side
        let w = min(r - l, tallyNeed + 12)
        let up = top + (small ? 4 : 6), down = rowB - orb / 2 - (small ? 4 : 6)
        let h = min(down - up, small ? 56 : (76 * k).rounded())
        return CGRect(x: (column(2) - w / 2).rounded(), y: ((up + down) / 2 - h / 2).rounded(), width: w.rounded(.down), height: h.rounded(.down))
    }
    /// просвет между половинками
    var tallyGap: CGFloat { 3 }
    /// верхняя половинка (игрушка и «55/55») — ниже нижней (там две строки)
    var tallyTop: CGFloat { ((tally.height - tallyGap) * 0.38).rounded() }
    /// «55/55» и таймер: на SE и mini чуть меньше, на больших — крупнее; не мельче 14
    var tallyFont: CGFloat { tiny ? 14 : (small || rect) ? 15 : min(19, (17 * k).rounded()) }
    /// слово «Осталось» (11 только на SE, на mini и больше не мельче 12)
    var tallyLabel: CGFloat { small ? 11 : min(13, max(12, (12 * k).rounded())) }

    // MARK: одиночный: нижняя строка
    var draw: CGPoint { CGPoint(x: column(0), y: lowY) }
    var gallery: CGPoint { CGPoint(x: column(1), y: lowY) }
    var shutterPoint: CGPoint { CGPoint(x: column(2), y: lowY) }
    var settings: CGPoint { CGPoint(x: column(4), y: lowY) }
    /// ползунок размера — между затвором и шестерёнкой
    var sizeBar: CGRect {
        let l = column(2) + shutter / 2 + 10, r = column(4) - key / 2 - 10
        return CGRect(x: l, y: lowY - 22, width: max(60, r - l), height: 44)
    }
}

extension DecorLayout {
    /// нижняя стеклянная полоса одиночного режима
    var deck: ControlsLayout { ControlsLayout(size: size, solo: true) }
}

/// р8: размеры строки «55/55» в верхней половинке «С друзьями» (в долях кегля и точках) — раскладка и вид берут одни и те же
enum TallyText {
    /// «110/110»: 6 цифр (около 0,63 кегля у круглого жирного) и косая черта (около 0,38) — с запасом около 5%
    static let em: CGFloat = 4.4
    /// игрушка перед числом
    static let toy: CGFloat = 0.9
    /// просвет между игрушкой и числом
    static let space: CGFloat = 3
    /// поля слева и справа
    static let pad: CGFloat = 4
}
