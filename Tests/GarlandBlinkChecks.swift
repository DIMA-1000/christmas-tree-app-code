import Foundation

/// р8 (владелец 24.12): «красная гирлянда тоже должна мигать». Каждая гирлянда каталога на каждой ёлке — своя и из чужого набора —
/// мигает: у неё есть лампочки, соседние горят не в такт в каждом режиме, и каждая лампочка за круг заметно ярче погасшей
func garlandBlinkChecks(_ cat: Catalog, _ check: (Bool, String) -> Void) {
    // красный свет на зелёной ёлке раньше почти не менял яркость — проверка ловит именно это
    check(BulbTone.deep("FF2D29") && BulbTone.deep("1B62FF") && BulbTone.deep("FF2288") && !BulbTone.deep("FFCC8F") && !BulbTone.deep("3AFE73"),
          "гирлянды: красный, синий, малиновый — глубокие цвета, белый и зелёный — нет")
    check(BulbTone.boost("FF2D29") > BulbTone.boost("3AFE73") && BulbTone.boost("3AFE73") > BulbTone.boost("FFCC8F"), "гирлянды: красные чуть ярче цветных, цветные ярче белых")
    check(BulbTone.pace("FF2D29") > 1.3 && BulbTone.pace("FFCC8F") == 1, "гирлянды: красная мигает медленно и плавно, белые — как раньше")
    check(BulbTone.shade("FF2D29", 0) == 0 && BulbTone.shade("FFCC8F", 0.26) == 0.26 && BulbTone.shade("FF2D29", 0.26) > 0.26, "гирлянды: погасшая красная темнее, без затемнения — как картинка")

    for m in LightMode.allCases {
        let r = LightLevel.home.range(m), c = m.curve(low: r.low, high: r.high)
        check(c.count > 2 && abs(c.first! - c.last!) < 1e-9 && (c.max()! - c.min()!) > 0.5, "гирлянды: \(m) — свет плавно меняется по кругу без стыка")
        check(m.start(0) != m.start(1), "гирлянды: \(m) — соседние лампочки не в такт")
    }

    var seen = 0
    for t in cat.trees {
        for s in Array(cat.sets.keys).sorted() {
            for e in cat.entries(.garland, tree: t.id, set: s) {
                seen += 1
                guard let l = e.light else { check(false, "гирлянды: \(t.id) \(e.id) без света"); continue }
                check(l.bulbs.count == 3 && l.step > 0 && StrandSpec.bulbs(0.3) >= 2, "гирлянды: \(t.id) \(e.id) — лампочки на проводе")
                for b in l.bulbs {
                    for (level, mode) in [(LightLevel.home, LightMode.wave), (.home, .turns), (.show, .wave), (.show, .turns)] {
                        let r = level.range(mode), f = BulbTone.flash(b.c, dark: level.dark, low: r.low, high: r.high)
                        check(f >= 0.15, "гирлянды: \(t.id) \(e.id) лампочка \(b.c) мигает незаметно (\(level) \(mode): \(f))")
                    }
                }
            }
        }
    }
    check(seen >= cat.trees.count * 2 * 11, "гирлянды: проверены все гирлянды всех ёлок (\(seen))")
}
