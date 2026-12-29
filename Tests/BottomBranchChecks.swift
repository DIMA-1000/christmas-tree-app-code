import Foundation

/// Нижние ветки: точное касание/небольшой промах — украшение; горизонтальный свайп у низа — перелистывание.
/// Геометрия всех настоящих ёлок и экранов, включая Pink Snow крупно (только одиночный режим).
func bottomBranchChecks(_ cat: Catalog, _ check: (Bool, String) -> Void) {
    let sizes: [(String, CGFloat, CGFloat, CGFloat)] = [
        ("SE крупно", 320, 568, 20), ("SE", 375, 667, 20), ("11 Pro", 375, 812, 44),
        ("13 mini", 375, 812, 50), ("13/14", 390, 844, 47), ("15/16", 393, 852, 59),
        ("17/17 Pro", 402, 874, 62), ("Air", 420, 912, 68), ("14 Plus", 428, 926, 47),
        ("16 Plus", 430, 932, 59), ("17 Pro Max", 440, 956, 62)
    ]
    let nearBelow: CGFloat = 4, farBelow: CGFloat = 24
    var overlappingPlacements = 0
    func square(_ p: CGPoint, side: CGFloat = 18) -> CGRect {
        CGRect(x: p.x - side / 2, y: p.y - side / 2, width: side, height: side)
    }
    for (name, w, h, top) in sizes {
        let size = CGSize(width: w, height: h)
        let solo = DecorLayout(size: size, top: top, trees: cat.trees.map(\.shape))
        let friends = FriendsLayout(size: size, top: top, bottom: 0)
        // Не добавляем зазор и не уменьшаем ёлки: прежний максимум нижних веток у стекла.
        let lowest = cat.trees.map { solo.scene.minY + CGFloat(TreeFit.low($0.shape)) * solo.scene.height }.max() ?? 0
        check(abs(lowest - (solo.keysTop - TreeFit.glassGap)) <= 1.1, "\(name): прежнее место ёлок, без нового зазора")
        for t in cat.trees {
            let s = t.shape
            guard let last = s.edges.last?.t else { check(false, "\(name) \(t.id): нет нижних веток"); continue }
            let suffix = "\(name) \(t.id)"
            // Близкий вид — отдельная раскладка: линия низа и полоса должны считаться по активному stage.
            let rectangles = t.shape.photo == nil ? [solo.scene] : [solo.scene, solo.near(s)]
            for r in rectangles {
                let l = solo.looking(at: r), floor = TreeFit.branchFloor(s, in: r)
                let x = r.minX + CGFloat(s.cx) * r.width
                let on = CGPoint(x: x, y: floor - 1)
                let low = CGPoint(x: x, y: floor)
                let near = CGPoint(x: x, y: floor + nearBelow)
                let far = CGPoint(x: x, y: floor + farBelow)
                check(abs(floor - (r.minY + CGFloat(s.sceneY(last)) * r.height)) < 0.01,
                      "\(suffix): низ по контуру активной ёлки")
                check(TreeFit.bottomTap(on, shape: s, in: r) == on &&
                      TreeFit.bottomTap(low, shape: s, in: r) == low,
                      "\(suffix): точное касание нижней ветки не сдвигается")
                let snapped = TreeFit.bottomTap(near, shape: s, in: r)
                check(snapped.map { abs($0.x - x) < 0.01 && abs($0.y - floor) < 0.01 } ?? false,
                      "\(suffix): небольшой промах ниже липнет к последней ветке")
                check(TreeFit.bottomTap(far, shape: s, in: r) == nil,
                      "\(suffix): далеко ниже веток игрушка не вешается")
                let outer = CGFloat(max(s.half(at: last), s.half(at: last - 0.08))) * r.width
                check(TreeFit.bottomTap(CGPoint(x: x + outer + 40, y: near.y), shape: s, in: r) == nil,
                      "\(suffix): промах далеко сбоку не считается нижней веткой")

                let belt = l.swipeBelt(for: s)
                // На той же полосе короткое касание принимает bottomTap, а заметный горизонтальный жест листает.
                let under = CGPoint(x: belt.midX, y: floor + 1)
                check(belt.width > 0 && belt.contains(under) && !belt.contains(CGPoint(x: belt.midX, y: floor - 1)) && TreeFit.bottomBranch(on, shape: s, in: r),
                      "\(suffix): широкая полоса свайпа у нижних веток")
                let above = CGPoint(x: belt.midX, y: r.minY + CGFloat(s.sceneY(0.55)) * r.height)
                check(!belt.contains(above), "\(suffix): свайп смены ёлки не захватывает середину веток")
                check(l.treeKeyZones.allSatisfy { key in !belt.contains(CGPoint(x: key.midX, y: key.midY)) },
                      "\(suffix): полоса свайпа не перехватывает кнопки соседних ёлок")
                check(l.reachable(square(on), on: s), "\(suffix): нижняя ветка доступна для игрушки, даже у стекла")
                // Соседние ёлки — имеющиеся кнопки, их центр не место для нового украшения.
                check(l.treeKeyZones.allSatisfy { key in !l.reachable(square(CGPoint(x: key.midX, y: key.midY)), on: s) },
                      "\(suffix): фактическая зона кнопок соседних ёлок не вешает игрушки")

                // С обеих сторон возле нижних веток: внутри контура, не под самой кнопкой, разрешён край квадрата поверх кнопки.
                // Не требуем такого пересечения у КАЖДОЙ формы/экрана — оно есть не у всех.
                for k in [0.83, 0.87, 0.91, last - 0.01] where k < last {
                    let y = r.minY + CGFloat(s.sceneY(k)) * r.height
                    for side in [-1.0, 1.0] {
                        let p = CGPoint(x: x + CGFloat(side * s.half(at: k) * 0.9) * r.width, y: y)
                        let box = square(p, side: 36)
                        let clearCenter = (l.treeKeyZones + l.keysZones + [l.rail]).allSatisfy { !$0.contains(p) } && p.x >= 0 && p.x <= w
                        let intersectsKey = l.treeKeyZones.contains { $0.intersects(box) }
                        if clearCenter && intersectsKey && p.y < l.keysTop && TreeFit.bottomBranch(p, shape: s, in: r) {
                            overlappingPlacements += 1
                            check(l.reachable(box, on: s),
                                  "\(suffix): открытая крайняя ветка доступна, даже если рисунок игрушки заходит на кнопку")
                        }
                    }
                }
            }

            // FriendsFit в общей ёлке: та же нижняя граница, без допуска в подставку;
            // Pink Snow проверяем геометрически, но реально выбор фото-ёлки в комнате недоступен.
            let r = friends.scene(s), fit = FriendsFit(shape: s, total: 110)
            let tolerance = Double(FriendsFit.bottomTouchPoints / r.height)
            let y = s.sceneY(last), x = s.cx, width = 0.08
            let on = fit.spot(x: x, y: y, width: width, bottomTolerance: tolerance)
            let close = fit.spot(x: x, y: y + tolerance * 0.5, width: width, bottomTolerance: tolerance)
            let far = fit.spot(x: x, y: y + tolerance * 2, width: width, bottomTolerance: tolerance)
            check(on.map { abs($0.x - x) < 1e-9 && abs($0.y - y) < 1e-9 } ?? false,
                  "\(suffix): FriendsFit принимает самую нижнюю ветку точно")
            check((close.map { abs($0.x - x) < 1e-9 && abs($0.y - y) < 1e-9 } ?? false) && far == nil && fit.spot(x: x, y: y + tolerance * 0.5, width: width) == nil,
                  "\(suffix): FriendsFit подтягивает только небольшой промах снизу")

            if Catalog.together(t) {
                // Проверка конца игры: новое доступное место именно в последнем ряду не должно считаться заполненной ёлкой.
                let lastPlace = fit.freeToy(width: width, in: FriendsMask(), allowed: { _, yy in abs(yy - y) < 1e-8 })
                check(lastPlace.map { abs($0.y - y) < 1e-8 } ?? false,
                      "\(suffix): поиск свободного места учитывает последний ряд")
                let occupied = FriendsMask(0..<FriendsMask.count)
                check(fit.freeToy(width: width, in: FriendsMask(), hard: occupied, allowed: { _, yy in abs(yy - y) < 1e-8 }) == nil,
                      "\(suffix): чужим занятым местом новая ветка не пренебрегает")
                let floor = r.minY + CGFloat(y) * r.height
                check(abs(floor - (friends.deck.top - TreeFit.glassGap)) <= 1.1,
                      "\(suffix): общая ёлка остаётся на прежней высоте и размере")
                let at = CGPoint(x: r.minX + CGFloat(x) * r.width, y: floor)
                check(FriendsFit.reachable(x: x, y: y, frame: r, shut: friends.keep),
                      "\(suffix): в общей ёлке низ по центру доступен")
                // Синтетическая кнопка на 3 pt в стороне от центра: картинка пересекается, а её центр нет.
                let adjacent = CGRect(x: at.x + 3, y: at.y - 10, width: 20, height: 20)
                let over = square(at, side: 30)
                check(over.intersects(adjacent) && !adjacent.contains(at) &&
                      FriendsFit.reachable(x: x, y: y, frame: r, shut: [adjacent]),
                      "\(suffix): общая ёлка не запрещает край игрушки поверх кнопки")
                let blocked = square(at, side: 30)
                check(!FriendsFit.reachable(x: x, y: y, frame: r, shut: [blocked]),
                      "\(suffix): общая ёлка не принимает центр под кнопкой")
            }
        }
    }
    check(overlappingPlacements > 0, "проверены реальные открытые боковые ветки, край украшения пересекается с зоной кнопки")
    check(Flick.turn(dx: 0, dy: 0, min: 22) == nil &&
          Flick.turn(dx: -45, dy: 1, min: 22) == .left &&
          Flick.turn(dx: 45, dy: 1, min: 22) == .right &&
          Flick.turn(dx: 3, dy: 45, min: 22) == .down,
          "короткое касание не листает, под ёлкой листает только горизонтальный свайп")

    // В SwiftUI эту часть реально вызывает палец: не допускаем, чтобы одиночное касание сразу стало сменой ёлки.
    // Эти проверки дополняют, а не заменяют UI-smoke на устройстве (Linux без SwiftUI).
    func source(_ path: String) -> String { (try? String(contentsOfFile: path, encoding: .utf8)) ?? "" }
    let touch = source("App/Main/SceneTouch.swift"), place = source("App/Main/SceneTouch+Place.swift")
    let top = source("App/Main/MainTopKeys.swift"), key = source("App/Main/TreeKey.swift")
    check(!touch.isEmpty && !place.isEmpty && !touch.contains("tapTurn(") && !place.contains("func tapTurn("),
          "касание под ёлкой не вызывает смену ёлки")
    check(touch.contains("case .belt") && place.contains("turnTree(") && place.contains("bottomTap("),
          "нижний свайп и привязка касания подключены к обработчикам пальца")
    check(top.contains("key(-1)") && top.contains("key(1)") && top.contains("flow.turn(step)") &&
          key.contains("\"key.tree\"") && key.contains("\"key.tree.prev\""),
          "реальные предыдущая/следующая кнопки остались и переключают ёлку")
    // Ползунок должен забрать жест с первого касания, а не уступать свайпу страницы.
    let slider = source("App/Main/SizeSlider.swift"), editor = source("App/Main/DecorateScreen.swift")
    check(slider.contains(".highPriorityGesture(") && slider.contains("DragGesture(minimumDistance: 0") &&
          slider.contains("coordinateSpace: .local") && slider.contains(".onChanged {") && slider.contains(".onEnded {") &&
          slider.contains("move(endpoint(v, look))") &&
          slider.contains("size.slider") && slider.contains("accessibilityAdjustableAction"),
          "ползунок: локальный приоритет, тап и медленный drag меняют размер, доступность сохранена")
    check(DecorScale.endpoint(at: 0.2, horizontal: 3, vertical: 1) == 1 &&
          DecorScale.endpoint(at: 0.8, horizontal: -3, vertical: 1) == 0 &&
          DecorScale.endpoint(at: 0.2, horizontal: 2, vertical: 1) == 0 &&
          DecorScale.endpoint(at: 0.8, horizontal: -6, vertical: 20) == 1 &&
          DecorScale.endpoint(at: 0.2) == 0 && DecorScale.endpoint(at: 0.8) == 1,
          "ползунок: лёгкий горизонтальный жест и обычный тап, вертикальное движение не переключает край")
    check(editor.contains(".defersSystemGestures(on: .bottom)"),
          "системный горизонтальный жест снизу не забирает первое движение ползунка")
    let group = source("App/Friends/Play/FriendsPlay+Touch.swift")
    check(group.contains("bottomTolerance:") && group.contains("FriendsFit.reachable("),
          "общая ёлка использует новые правила при касании")
}
