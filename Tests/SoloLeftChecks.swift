import Foundation

/// р8 (владелец 24.12, раунд 8 B и C): одиночный и «С друзьями» — кнопки слева, длина мишуры, надпись «55/55»
func soloLeftChecks(_ check: (Bool, String) -> Void) {
    func file(_ p: String) -> String { (try? String(contentsOfFile: p, encoding: .utf8)) ?? "" }
    func num(_ text: String, _ head: String) -> Double? {
        guard let r = text.range(of: head) else { return nil }
        return Double(text[r.upperBound...].prefix { "0123456789.".contains($0) })
    }
    let wake = file("App/Main/Wake.swift"), keys = file("App/Main/MainTopKeys.swift"), lines = file("App/Editor/EditorModel+Lines.swift")
    let decorate = file("App/Friends/Play/FriendsDecorate.swift"), counter = file("App/Friends/Play/FriendsCounter.swift"), fit = file("App/Friends/Play/Logic/FriendsFit.swift")
    check(!wake.isEmpty && !keys.isEmpty && !lines.isEmpty && !decorate.isEmpty && !counter.isEmpty && !fit.isEmpty, "р8 B/C: исходники читаются")

    // B4: кнопки слева никогда не тают до невидимых — бледные не прозрачнее 0,65 (было 0,42 и 0,5)
    let dim = num(wake, "static let dim = ") ?? 0, idle = num(keys, "private static let idle = ") ?? 0
    check(dim >= 0.65 && dim < 1 && idle >= 0.65 && idle < 1 && wake.contains("min(full, Wake.dim)"), "р8 B4 одиночный: бледные кнопки слева видны (\(dim), \(idle))")
    // палец на ёлке: «шаг назад» и «убрать всё» не пропадают (раньше if !busy), только бледнее и касаний не ловят
    check(!keys.contains("if !busy {") && keys.contains("low: busy") && keys.contains(".allowsHitTesting(!busy)"), "р8 B4 одиночный: кнопки слева не исчезают, пока ведёшь пальцем")
    // «С друзьями»: «‹» и столбик снега без затухания
    let left = decorate.range(of: "private var left: some View").map { String(decorate[$0.lowerBound...].prefix(700)) } ?? ""
    check(!left.isEmpty && !left.contains(".opacity(") && !left.contains("fades("), "р8 B4 «С друзьями»: кнопки слева не бледнеют")

    // B5: одиночный — мишура и гирлянда без ограничения длины, лампочки тем же шагом по всей длине; «С друзьями» считает как раньше
    check(StrandSpec.soloLimit(.tinsel) == .infinity && StrandSpec.soloLimit(.garland) == .infinity, "р8 B5: одиночные мишура и гирлянда без ограничения длины")
    check(StrandSpec.bulbs(StrandSpec.bulbStep * 120) == 120 && StrandSpec.bulbs(StrandSpec.limit(.garland)) == StrandSpec.maxBulbs
          && StrandSpec.bulbs(.infinity) == 1 && StrandSpec.bulbs(1e9) == StrandSpec.bulbCeiling, "р8 B5: длинная гирлянда — лампочки по всей длине, у друзей прежние 33")
    let gl = LinePath.length(LinePath.unpack(LinePath.finished(raw0(), limit: StrandSpec.soloLimit(.garland))))
    check(gl > StrandSpec.limit(.garland) * 3, "р8 B5: длинная гирлянда не обрезается (\(gl))")
    var raw: [LinePoint] = []
    for i in 0...600 { let t = Double(i) / 600; raw.append(LinePoint(x: 0.5 + 0.4 * sin(t * 30), y: 0.2 + 0.6 * t)) }
    let long = LinePath.length(raw), kept = LinePath.length(LinePath.unpack(LinePath.finished(raw, limit: StrandSpec.soloLimit(.tinsel))))
    check(long > StrandSpec.limit(.tinsel) * 3 && kept > long * 0.97, "р8 B5: длинная мишура не обрезается (\(kept) из \(long))")
    check(!lines.contains("StrandSpec.limit(") && lines.components(separatedBy: "StrandSpec.soloLimit(").count == 4, "р8 B5: одиночный режим берёт soloLimit")
    check(fit.contains("StrandSpec.limit(kind)") && !fit.contains("soloLimit"), "р8 B5: «С друзьями» — счёт длины прежний")

    // C: «83/1…» — число целиком, без мелких букв: вид берёт те же размеры, что раскладка, и не сжимает и не обрезает
    let count = counter.range(of: "private struct TallyCount").map { String(counter[$0.lowerBound...].prefix(1600)) } ?? ""
    check(count.contains("TallyText.toy") && count.contains("TallyText.space") && count.contains("TallyText.pad") && count.contains(".fixedSize()")
          && !count.contains("minimumScaleFactor"), "р8 C: «55/55» целиком, без уменьшения букв")
}

/// длинная линия пальца сверху вниз волной (около 15 ширин сцены)
private func raw0() -> [LinePoint] { (0...600).map { i in let t = Double(i) / 600; return LinePoint(x: 0.5 + 0.4 * sin(t * 30), y: 0.2 + 0.6 * t) } }
