import Foundation

/// р9 (владелец 24.12): снег — только картинка. Два слоя за ёлкой (с вырезом) и два спереди (поверх ёлки, под кнопками), всего вдвое больше;
/// ни один слой не ловит касаний и не участвует в расчёте мест, веток, мишуры, рисовалки и данных ёлки
func snowLayerChecks(_ check: (Bool, String) -> Void) {
    func file(_ p: String) -> String { (try? String(contentsOfFile: p, encoding: .utf8)) ?? "" }
    func files(_ dir: String) -> [String] {
        (FileManager.default.enumerator(atPath: dir)?.allObjects as? [String] ?? []).filter { $0.hasSuffix(".swift") }.map { dir + "/" + $0 }
    }
    func order(_ text: String, _ marks: [String]) -> Bool {
        var at = text.startIndex
        for m in marks {
            guard let r = text.range(of: m, range: at..<text.endIndex) else { return false }
            at = r.upperBound
        }
        return true
    }
    let curtain = file("App/Snow/SnowCurtain.swift"), sheet = file("App/Snow/SnowSheet.swift"), keys = file("App/Snow/SnowKeys.swift")
    let flakes = file("App/Snow/SnowFlakes.swift"), art = file("App/Snow/SnowArt.swift"), paint = file("App/Snow/SnowPaint.swift")
    let solo = file("App/Main/DecorateScreen.swift"), friends = file("App/Friends/Play/FriendsDecorate.swift"), choice = file("App/Snow/SnowChoice.swift")
    check(![curtain, sheet, keys, flakes, art, paint, solo, friends, choice].contains(where: \.isEmpty), "р9 снег: исходники читаются")

    // касания: снег нигде не ловит палец — ни SwiftUI, ни UIKit, ни VoiceOver
    check(curtain.contains(".allowsHitTesting(false).accessibilityHidden(true)") && sheet.contains("isUserInteractionEnabled = false")
          && keys.components(separatedBy: ".allowsHitTesting(false).accessibilityHidden(true)").count >= 3, "р9 снег: ни один слой снега не ловит касаний")
    check(!sheet.contains("addGestureRecognizer") && !curtain.contains("onTapGesture") && !curtain.contains(".gesture(") && !keys.contains("contentShape(Rectangle())\n            .gesture"),
          "р9 снег: у снега нет своих жестов")

    // слои: одиночная — за ёлкой (до сцены), спереди — после сцены с ёлкой и украшениями, но до всех кнопок
    check(order(solo, ["MainSnow(model: model, layout: LO, depth: .back)", "MainStage(", "MainSnow(model: model, layout: LO, depth: .front)", "ControlsRail(", "MainTopKeys(", "SoloControls(", "MainPaint("]),
          "р9 снег одиночная: два слоя за ёлкой, два спереди — поверх ёлки и под кнопками")
    // «С друзьями»: за ёлкой — до ёлки, спереди — после ёлки и линии, до рамки плиток, касаний и кнопок
    check(order(friends, ["FriendsSnow(size: lo.size, hole: shape.snowHole(in: r, pad: 4), depth: .back)", "FriendsTree(", "FriendsLiveLine(",
                          "FriendsSnow(size: lo.size, hole: [], depth: .front)", "FriendsFrame(", "touch", "FriendsCarried("]),
          "р9 снег «С друзьями»: два слоя за ёлкой, два спереди — поверх ёлки и под рамкой и кнопками")
    // вырез только у слоя за ёлкой; спереди — без маски
    check(sheet.contains("guard depth == .back, hole.count > 2 else") && sheet.contains("if depth == .back { box.mask = cut }")
          && curtain.contains("hole: depth == .back ? hole : []"), "р9 снег: вырез по ёлке только у слоя за ёлкой")
    // половина и половина: одни и те же снежинки не падают точка в точку
    check(flakes.contains("var share: Double { self == .all ? 1 : 0.5 }") && sheet.contains("e.seed = UInt32.random"), "р9 снег: спереди и сзади по половине, слои не совпадают")
    // вдвое больше везде, при энергосбережении не меньше
    check(flakes.contains("static let more = 2.0") && flakes.contains("Self.density * Self.more * depth.share")
          && !sheet.contains("lite ? 0.6") && choice.contains("thermalState != .critical"), "р9 снег: вдвое больше, энергосбережение не уменьшает")
    // цвета: розовый непрозрачный, светящийся с гало; обычный белый и синий без перекраски
    check(flakes.contains("g.vivid = self == .pink") && flakes.contains("if self == .sparkle { g.halo") && art.contains("na = 1 - (1 - a) * (1 - a)")
          && sheet.contains("c.alphaRange = f.vivid ? 0 : 0.08"), "р9 снег: розовый насыщенный и непрозрачный, светящийся с белым гало")
    // кэш картинок: новые ключи с версией, не путаются со старыми; NSCache с пределом
    check(art.contains("\"snow9|") && art.contains("countLimit") && art.contains("totalCostLimit"), "р9 снег: кэш картинок с новым ключом и пределом памяти")
    // нет двойных слоёв: при смене вида снег пересоздаётся (.id), разобранный вид чистит эмиттеры
    check(curtain.contains("static func dismantleUIView(_ v: SnowSheet, coordinator: ()) { v.clear() }") && sheet.contains("clear()\n        built = size")
          && keys.components(separatedBy: ".id(k).transition(.opacity)").count == 3, "р9 снег: без утечек и двойных слоёв при смене снега")
    // в фоне снега нет, при критическом перегреве — нет
    check(curtain.contains("if allowed, phase != .background"), "р9 снег: в фоне и при перегреве эмиттеров нет")

    // расчёт мест, веток, мишуры, рисовалки, «занятых мест» и данные для сервера про снег-слои не знают
    let logic = ["App/Core", "App/Layout", "App/Editor", "App/Controls/Logic"].flatMap(files)
        + files("App/Friends").filter { $0.contains("/Logic/") || $0.contains("/Net/") }
    let words = ["SnowCurtain", "SnowSheet", "SnowDepth", "MainSnow", "FriendsSnow", "SnowArt", "SnowLook", "FilmSnow"]
    let bad = logic.filter { p in let t = file(p); return words.contains { t.contains($0) } }
    check(logic.count > 10 && bad.isEmpty, "р9 снег: расчёт мест и данные ёлки не зависят от снега \(bad)")
}
