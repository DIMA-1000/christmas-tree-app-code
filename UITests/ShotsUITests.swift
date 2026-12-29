import XCTest

/// Снимки экранов настоящего приложения (процесс Xcode Cloud «ChristmasTree Shots»). Один язык — японский.
/// Все экраны — на каждом телефоне прогона (SE, 15, Air, 17 Pro Max); кадры для страницы App Store — только на самом большом
@MainActor
final class ShotsUITests: XCTestCase {
    private var app = XCUIApplication()

    private func start(_ args: String...) { launch(args) }

    private func launch(_ args: [String]) {
        continueAfterFailure = true
        app = XCUIApplication()
        // «-start» — показать первый экран с вопросом; иначе сразу ёлка
        app.launchArguments = (args.contains("-start") ? args : args + ["-solo"]) + ["-AppleLanguages", "(\(Self.lang))", "-AppleLocale", Self.lang == "ko" ? "ko_KR" : "ja_JP"]
        app.launch()
        _ = app.buttons[args.contains("-start") ? "start.solo" : "shutter"].waitForExistence(timeout: 20)
        sleep(2)
    }

    /// имя: ширина×высота экрана — номер — экран
    private func shot(_ name: String) {
        let s = app.frame.size
        let a = XCTAttachment(data: XCUIScreen.main.screenshot().pngRepresentation, uniformTypeIdentifier: "public.png")
        a.name = "christmas-tree-\(Int(s.width))x\(Int(s.height))-\(name).png"
        a.lifetime = .keepAlways
        add(a)
    }

    private var biggest: Bool { app.frame.height > 950 }

    private func tap(_ id: String, wait: UInt32 = 1) {
        let b = app.buttons[id].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 6), "нет кнопки \(id)")
        if b.exists { b.tap(); sleep(wait) }
    }

    /// точка экрана в долях. Все точки посчитаны по DecorLayout и форме ёлок для 375×667, 393×852, 420×912 и 440×956:
    /// линия над кнопками — на 80 % высоты, кнопки ёлок — ниже 75 %; лента — правее 0.83 ширины, на SE от 8 до 56 % высоты,
    /// на остальных от 9 до 52 %; украшение «в руке» — правее 0.63, выше 24 %; кнопки слева — левее 0.18, выше 34 % на SE и 31 % на остальных.
    /// Ветки зелёной ёлки по ширине: на 42 % высоты экрана — 0.28…0.66, на 50 % — 0.22…0.71, на 62–64 % (самое широкое место) — 0.12…0.78
    private func at(_ x: Double, _ y: Double) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.width * x, dy: app.frame.height * y))
    }

    /// ползунок размера под затвором — до правого края
    private func sizeUp() {
        let bar = app.descendants(matching: .any)["size.slider"].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 6), "нет ползунка размера")
        guard bar.exists else { return }
        bar.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).press(forDuration: 0.1, thenDragTo: bar.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.5)))
        sleep(1)
        XCTAssertEqual(bar.value as? String, "100 %", "ползунок не дошёл до края")
    }

    /// Прогон только для страницы App Store: true — идёт один test0_store (на 17 Pro Max), остальные пропускаются сразу.
    /// После прогона кадров магазина вернуть false — тогда снова снимаются все экраны на всех телефонах
    private static let storeOnly = false

    /// язык прогона: один на прогон (правило владельца). "ja" — Япония; "ko" — Корея, только по его разрешению и только с storeOnly = false
    private static let lang = "ja"
    /// цена разовой покупки, как в App Store этой страны (база США 1,19 $ → Япония ¥200, Корея ₩2,200; решение владельца 23.12)
    private static var price: String { lang == "ko" ? "₩2,200" : "¥200" }

    /// остальные проверки: в прогоне только для магазина — пропуск (приложение даже не запускается)
    private func others() throws {
        try XCTSkipIf(Self.storeOnly, "прогон только для страницы App Store")
    }

    /// кадр магазина: «-store» — для приложения знак «снимок для страницы App Store» (строка состояния скрыта, если приложение это поддерживает)
    private func store(_ args: String...) { launch(args + ["-store"]) }

    /// Страница App Store 5.0.2 (дизайн раунда 6): только самый большой экран (17 Pro Max, 1320×2868), японский, около 16 кадров.
    /// Имя: christmas-tree-440x956-sNN<буква>-что, NN — место на странице, буквы — варианты (снег падает случайно). Кадры «-price» (s08*) — с ценой в иенах:
    /// только review-скриншот покупки для проверяющего, на страницу магазина не идут (tools/store_compose_502.py их пропускает).
    /// «С друзьями» без сервера (FriendsDemo): не открылось — кадр пропускается, прогон не падает
    func test0_store() throws {
        store("-start", "-demo")
        try XCTSkipUnless(biggest, "кадры магазина — только на 17 Pro Max")
        // 1. Первый экран: «С друзьями» и «Украшаю сам» в широкой стеклянной окантовке
        shot("s01a-start")
        // 2. Украшаю сам: наряженная зелёная ёлка, розовый снег; запасной — без снега
        store("-demo", "-snow.kind", "pink"); sleep(3); shot("s02a-solo-snow")
        store("-demo"); shot("s02b-solo")
        // 3. «С друзьями»: общая ёлка, панель 9 кнопок (покупка есть — без замочков)
        if friends("-play", "-snow.kind", "pink") { sleep(2); shot("s03a-friends-play-snow") }
        if friends("-play") { shot("s03b-friends-play") }
        // 4. Финал: ёлка с друзьями наряжена всеми двенадцатью; запасной — показ одиночной ёлки после 3-2-1
        if friends("-done", wait: "finale.restart") {
            sleep(2); shot("s04a-friends-final")
            // 24.12: внизу без слов — мессенджеры, «Поделиться», «Сохранить» и зелёная стрелка; «Ещё раз» нет
            XCTAssertTrue(app.buttons["finale.send"].exists && app.buttons["finale.share"].exists && app.buttons["finale.save"].exists, "финал: нет кнопок отправки")
            XCTAssertFalse(app.buttons["friends.replay"].exists, "финал: осталась «Ещё раз»")
        }
        store("-demo", "-show.back", "bg2"); tap("shutter", wait: 6); shot("s04b-lit-city")
        // 5. Розовая снежная ёлка (Pink Snow) под розовым снегом
        store("-demo", "-pinksnow", "-snow.kind", "pink"); sleep(3); shot("s05a-pinksnow-snow")
        store("-demo", "-pinksnow", "-near"); sleep(1); shot("s05b-pinksnow-near")
        // 6. Ретро-ёлка с игрушками 2000-х; запасной — она же горит в ретро-комнате
        store("-demo", "-retro"); shot("s06a-retro")
        store("-demo", "-retro", "-show.back", "bg1"); tap("shutter", wait: 6); shot("s06b-retro-show")
        // 7. Ретро-квест «Отправить друзьям»: страница мест, без цены
        store("-demo", "-pay", "fresh", "-sheet", "quest"); sleep(2); shot("s07a-quest-page")
        // 8. Покупка (только review-скриншот, цена ¥200, как в App Store Японии): «С друзьями» — розовый замочек ретро → BuySheet;
        //    запасной — та же BuyOffer в одиночном режиме (шестерёнка / ёлка с замочком)
        if friends("-play", "-pay", "fresh", "-price", Self.price), tapIf("group.retroToy", wait: 2),
           app.buttons["pay.main"].firstMatch.waitForExistence(timeout: 4) { sleep(1); shot("s08a-buy-friends") }
        store("-demo", "-pay", "fresh", "-price", Self.price, "-sheet", "buy"); sleep(2); shot("s08b-buy-solo")
        XCTAssertTrue(app.buttons["pay.main"].firstMatch.exists, "нет кнопки покупки на шторке")
        XCTAssertTrue(app.buttons["pay.restore"].firstMatch.exists, "нет «Восстановить покупку»")
    }

    /// «С друзьями» без сервера: первый экран → «С друзьями» → украшение (-play) или финал (-done). true — экран открылся
    private func friends(_ args: String..., wait id: String = "friends.tree") -> Bool {
        launch(["-start", "-demo"] + args + ["-store"])
        let mark = app.descendants(matching: .any)[id].firstMatch
        // финал открывается сам (FriendsWatch); иначе — касание «С друзьями»
        if !mark.waitForExistence(timeout: 3) { _ = tapIf("friends.title", wait: 1) }
        guard mark.waitForExistence(timeout: 8) else {
            print("«С друзьями» \(args.joined(separator: " ")) не открылось — кадр пропущен")
            return false
        }
        sleep(2)
        return true
    }

    /// Ползунок: короткое и медленное горизонтальное движение не должно перелистывать ёлку,
    /// касание переключает размер, само украшение при этом не вешается.
    func test8_size_slider() throws {
        try others()
        start("-fresh", "-pay", "fresh")
        let slider = app.descendants(matching: .any)["size.slider"].firstMatch
        let prev = app.buttons["key.tree.prev"].firstMatch, next = app.buttons["key.tree"].firstMatch
        XCTAssertTrue(slider.waitForExistence(timeout: 6) && prev.exists && next.exists)
        guard slider.exists, prev.exists, next.exists else { return }
        let prevLabel = prev.label, nextLabel = next.label
        let undoWasEnabled = app.buttons["undo"].isEnabled
        func p(_ x: CGFloat) -> XCUICoordinate {
            slider.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5))
        }
        p(0.1).tap()
        XCTAssertEqual(slider.value as? String, "0 %")
        // Небольшой проход через середину (20–30 pt).
        p(0.35).press(forDuration: 0.1, thenDragTo: p(0.65))
        XCTAssertEqual(slider.value as? String, "100 %", "медленный жест должен изменить размер")
        p(0.1).tap()
        XCTAssertEqual(slider.value as? String, "0 %", "короткое касание должно изменить размер")
        p(0.9).tap()
        XCTAssertEqual(slider.value as? String, "100 %")
        XCTAssertTrue(app.buttons["shutter"].exists && prev.label == prevLabel && next.label == nextLabel, "ползунок не листает экран или ёлку")
        XCTAssertEqual(app.buttons["undo"].isEnabled, undoWasEnabled, "ползунок не вешает украшение")
    }

    /// главный экран: только открыли, наряженные ёлки, показ на чёрном
    func test1_main() throws {
        try others()
        start("-fresh"); shot("01-first")
        start("-demo"); shot("02-modern")
        tap("shutter", wait: 5); shot("03-show")
        start("-demo", "-retro"); shot("04-retro")
        // 23.12: меню видов заменили 9 круглых кнопок под ёлкой (App/Controls): ретро-гирлянды
        tap("group.retroGarland", wait: 2); shot("05-retro-lights")
        // пять секунд без касаний: кнопки слева и кнопки ёлок побледнели
        start("-demo", "-retro", "-pale"); sleep(6); shot("44-pale")
    }

    /// всё руками, как человек: повесить мелкие, ползунок, крупная рядом, провести гирлянду, перелистнуть, сохранить в галерею
    func test2_hands() throws {
        try others()
        start("-fresh")
        // ветки зелёной ёлки: выше середины, в середине, слева — три мелкие игрушки, друг от друга дальше 60 точек
        at(0.36, 0.42).tap(); sleep(1)
        at(0.50, 0.55).tap(); sleep(1)
        at(0.28, 0.51).tap(); sleep(1)
        sizeUp()
        // просвет между ними (до соседей 49 точек и больше) — крупная, мелкие остались мелкими
        at(0.46, 0.47).tap(); sleep(1)
        shot("43-size")
        tap("group.garland")
        // по самым широким веткам, под игрушками, слева направо; лента кончается выше
        at(0.20, 0.64).press(forDuration: 0.1, thenDragTo: at(0.66, 0.61), withVelocity: 180, thenHoldForDuration: 0.2); sleep(1)
        shot("06-hands")
        XCTAssertTrue(app.buttons["undo"].isEnabled, "ничего не повесилось")
        // р8 (владелец 24.12): квадрата выбранной в нижней панели и столбика плиток ёлок слева вверху нет — ёлки листают только внизу
        XCTAssertFalse(app.buttons["controls.square"].exists, "в нижней панели остался квадрат выбранной")
        XCTAssertFalse(app.buttons["tile.tree.more"].exists || app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tile.tree.'")).count > 0, "слева вверху остались плитки ёлок")
        XCTAssertTrue(app.buttons["key.tree"].exists && app.buttons["key.tree.prev"].exists, "внизу нет кнопок соседних ёлок")
        tap("key.gallery", wait: 2); shot("14-gallery-empty")
        let plus = app.buttons["gallery.add"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 5), "нет пустой плитки")
        plus.tap(); sleep(1); shot("15-gallery-plus")
        // снимок рисуется 1800×3000 и на медленных симуляторах идёт долго: галерея открыта и ждёт его до 45 с
        start("-demo")
        // для разбора, если снимок не ляжет: сколько кнопок «save», где они и можно ли их нажать
        let keys = app.buttons.matching(identifier: "save")
        let before = (0..<keys.count).map { i -> String in let e = keys.element(boundBy: i); return "\(e.frame) en=\(e.isEnabled) hit=\(e.isHittable)" }.joined(separator: "; ")
        tap("save", wait: 1); shot("17-saving-1s")
        sleep(1)
        let notes = app.staticTexts.allElementsBoundByIndex.prefix(10).map(\.label).joined(separator: " | ")
        sleep(4); shot("17-saving")
        tap("key.gallery", wait: 1)
        let first = app.descendants(matching: .any)["gallery.photo"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 45), "снимок не лёг в галерею за 50 с; save: \(before); тексты через 2 с: \(notes)")
        shot("07-gallery")
        if first.exists { first.tap() } else { at(0.16, 0.56).tap() }
        sleep(2); shot("16-photo")
        XCTAssertTrue(app.buttons["share.story"].exists && app.buttons["send"].exists, "нет кнопок под снимком")
        tap("delete", wait: 1); shot("18-delete")
        let yes = app.alerts.buttons["はい"].firstMatch
        XCTAssertTrue(yes.waitForExistence(timeout: 4), "нет вопроса об удалении")
        if yes.exists { yes.tap(); sleep(1) }
        shot("19-after-delete")
    }

    /// все пять ёлок на каждом телефоне: голая, наряженная и показ (наряженные зелёные и показ 2027 — в test1); Pink Snow — далеко и близко
    func test4_trees() throws {
        try others()
        start("-demo", "-bare"); shot("45-modern-bare")
        for id in ["retro", "white", "candy"] { start("-demo", "-bare", "-" + id); shot("45-\(id)-bare") }
        start("-demo", "-retro"); tap("shutter", wait: 6); shot("46-retro-show")
        // Pink Snow — ёлка-фото: листают — целиком на своём фото («далеко»); начали украшать — крупно во всю ширину («близко»)
        start("-demo", "-bare", "-pinksnow"); shot("47-pinksnow-bare-far")
        start("-demo", "-pinksnow"); shot("47-pinksnow-far")
        // коснулись ветки слева под большим шаром — игрушка повисла, ёлка плавно приблизилась
        at(0.3, 0.6).tap(); sleep(2); shot("47-pinksnow-near-tap")
        start("-demo", "-pinksnow", "-near"); sleep(1); shot("47-pinksnow-near")
        tap("shutter", wait: 6); shot("47-pinksnow-show")
        for id in ["white", "candy"] {
            start("-demo", "-" + id); shot("40-\(id)")
            tap("shutter", wait: 6); shot("41-\(id)-show")
        }
        guard biggest else { return }
        // для страницы App Store: по три кадра, снежинки падают случайно — выбрать без снежинки на макушке
        for (name, args) in [("48-modern-dark", ["-demo", "-show.back", "none"]), ("48-modern-city", ["-demo", "-show.back", "bg2"]), ("48-modern-street", ["-demo", "-show.back", "bg4"]), ("48-retro-room", ["-demo", "-retro"])] {
            launch(args); tap("shutter", wait: 6)
            for n in 1...3 { shot("\(name)-\(n)"); sleep(1) }
        }
        // всего понемногу на одной ёлке: с кнопками и зажжённая
        for (id, args) in [("modern", [String]()), ("retro", ["-retro"])] {
            for back in ["none", id == "modern" ? "bg2" : "bg1"] {
                launch(["-demo", "-full", "-show.back", back] + args)
                if back == "none" { shot("49-\(id)-full") }
                tap("shutter", wait: 6)
                for n in 1...2 { shot("49-\(id)-full-\(back)-\(n)"); sleep(1) }
            }
        }
        // показ без фона
        for id in ["white", "candy"] {
            start("-demo", "-" + id, "-show.back", "none"); tap("shutter", wait: 6); shot("42-\(id)-dark")
        }
    }

    /// первый запуск без окон, шторка ретро-украшений, квест, кнопки ёлок, шторка покупки всего приложения
    func test5_shop() throws {
        try others()
        start("-fresh", "-pay", "fresh", "-price", "¥200")
        XCTAssertFalse(app.buttons["pay.main"].firstMatch.exists, "окно открылось само")
        shot("30-first")
        // 23.12: ретро закрыты (розовый замочек) — касание кнопки ретро-игрушек открывает шторку разовой покупки с квестом «Отправить друзьям»
        tap("group.retroToy", wait: 2)
        XCTAssertTrue(app.buttons["lock.send"].firstMatch.waitForExistence(timeout: 4), "закрытое украшение не открыло шторку ретро-украшений")
        XCTAssertTrue(app.buttons["pay.main"].firstMatch.exists, "в шторке ретро нет кнопки покупки")
        shot("34-decor-lock")
        // «Отправить друзьям» — страница квеста; «‹» — обратно к шторке
        tap("lock.send", wait: 2)
        XCTAssertTrue(app.buttons["quest.line"].firstMatch.waitForExistence(timeout: 4), "«Отправить друзьям» не открыло квест")
        shot("37-quest")
        if tapIf("quest.back", wait: 2) { XCTAssertTrue(app.buttons["lock.send"].firstMatch.waitForExistence(timeout: 4), "«‹» квеста не вернул шторку") }
        closeSheet()
        tap("key.tree"); shot("35-retro-start")
        // следующая — белая с замочком: открывается окно, ёлка остаётся прежней
        tap("key.tree", wait: 2); shot("35-locked-tree"); tap("tree.lock", wait: 2)
        XCTAssertTrue(app.buttons["pay.main"].firstMatch.exists, "ёлка с замочком не открыла шторку покупки")
        XCTAssertTrue(app.buttons["pay.restore"].firstMatch.exists, "нет «Восстановить покупку»")
        shot("36-buy-all")
        closeSheet()
        // первый экран: вопрос «Как будем украшать ёлку?»
        start("-start", "-demo"); shot("31-start")
        tap("start.solo", wait: 3)
        tap("shutter", wait: 6); shot("38-show-free")
        start("-demo"); tap("shutter", wait: 6); tap("key.back", wait: 2); shot("33-backs")
        guard biggest else { return }
        // ёлка на остальных фонах: стоит ли на полу
        for n in 2...5 { start("-demo", n % 2 == 0 ? "-candy" : "-retro", "-show.back", "bg\(n)"); tap("shutter", wait: 6); shot("47-bg\(n)") }
    }

    /// остальные страницы — на каждом телефоне
    func test3_pages() throws {
        try others()
        start("-demo")
        tap("group.pair"); shot("08-pairs")
        tap("group.heart"); shot("09-hearts")
        tap("key.draw", wait: 2)
        // третья кисть — сердечки: линия остаётся на ёлке, тени не обрезаны
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "ブラシ")).element(boundBy: 2).tap()
        // поперёк средних веток, выше панели (она ниже 80 %, сцена на этом экране не поднимается)
        at(0.30, 0.46).press(forDuration: 0.1, thenDragTo: at(0.66, 0.50), withVelocity: 180, thenHoldForDuration: 0.2); sleep(1)
        shot("10-draw")
        // свернули и вернулись, свайп на другую ёлку и обратно: картинки на местах
        start("-demo")
        XCUIDevice.shared.press(.home); sleep(2); app.activate(); sleep(2); shot("20-back")
        tap("key.tree", wait: 2); shot("21-next-tree")
        tap("key.tree.prev", wait: 2); shot("22-tree-back")
        // голая ёлка: повесили два шара, нижний взяли и повели вниз влево, к широким веткам — пунктир едет с ним
        start("-fresh"); at(0.36, 0.42).tap(); sleep(1); at(0.42, 0.55).tap(); sleep(1)
        at(0.42, 0.55).press(forDuration: 0.1, thenDragTo: at(0.30, 0.62), withVelocity: 200, thenHoldForDuration: 0.1); shot("23-moved")
        start("-demo"); tap("key.menu", wait: 2); tap("key.free", wait: 3); shot("11-free")
        tap("free.daily", wait: 2); shot("12-daily")
        start("-demo"); tap("key.menu", wait: 2); shot("13-menu")
        // 9 кнопок под ёлкой: открыты парные украшения, справа их столбик
        start("-demo"); tap("group.pair"); shot("24-kinds")
    }

    /// мягко: есть — нажать, нет — снимок всё равно
    /// шторка снизу закрывается касанием мимо неё (вверху экрана, где нет кнопок)
    private func closeSheet() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32)).tap(); sleep(2)
    }

    private func tapIf(_ id: String, wait: UInt32 = 1) -> Bool {
        let b = app.buttons[id].firstMatch
        guard b.waitForExistence(timeout: 5), b.isHittable else { return false }
        b.tap(); sleep(wait); return true
    }

    /// кнопка по видимой надписи (японский)
    private func tapText(_ text: String, wait: UInt32 = 1) -> Bool {
        let b = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        guard b.waitForExistence(timeout: 5), b.isHittable else { return false }
        b.tap(); sleep(wait); return true
    }

    /// первый экран и ёлка с друзьями на 2–3 нажатия вглубь (без сервера: -room, -play, -done — демо-ёлка)
    func test6_start_friends() throws {
        try others()
        start("-start", "-demo"); shot("50-start")
        tap("start.solo", wait: 2); shot("51-solo-tree")
        // «‹» на ёлке — назад к вопросу
        _ = tapIf("back", wait: 2); shot("52-back-to-start")
        tap("friends.title", wait: 2); shot("53-friends-entry")
        app.swipeDown(); sleep(1)
        start("-start", "-demo", "-room"); tap("friends.title", wait: 3); shot("54-friends-room")
        if tapIf("friends.how", wait: 1) { shot("55-friends-how") }
        start("-start", "-demo", "-play"); _ = tapIf("friends.title", wait: 4); shot("56-friends-play")
        start("-start", "-demo", "-done"); sleep(4); shot("57-friends-final")
        // р7 п.4: круговая стрелка финала — без вылета на главный экран (блоки «С друзьями» / «Украшаю сам»), без кадра
        if tapIf("finale.restart", wait: 3) {
            XCTAssertTrue(app.buttons["start.solo"].waitForExistence(timeout: 5), "круговая стрелка финала не вернула на главный экран")
        }
    }

    /// шестерёнка, покупка, бесплатные приложения и их вторые страницы, показ 3-2-1, салют квеста
    func test7_deep() throws {
        try others()
        start("-demo", "-pay", "fresh", "-price", "¥200")
        tap("key.menu", wait: 2); shot("60-menu-buy")
        if tapIf("menu.buy", wait: 2) { shot("63-pay") }
        start("-demo", "-pay", "fresh", "-price", "¥200"); tap("key.menu", wait: 2)
        if tapText("言語", wait: 1) { shot("61-menu-lang"); _ = tapText("言語", wait: 1) }
        if tapText("規約", wait: 1) { shot("62-menu-docs") }
        // каждое бесплатное приложение — с нового запуска: «‹» шкафа закрывает всю шторку
        for (n, id) in [("64", "retro"), ("65", "stickers"), ("66", "daily"), ("67", "match")] {
            start("-demo"); tap("key.menu", wait: 2); tap("key.free", wait: 3)
            guard tapIf("free." + id, wait: 2) else { continue }
            shot("\(n)-free-\(id)")
            if id == "match", tapText("見る", wait: 2) { shot("68-free-match-result") }
            if id == "daily", tapText("日付", wait: 2) { shot("69-free-daily-date") }
        }
        // показ: отсчёт 3-2-1, потом ёлка горит
        start("-demo"); tap("shutter", wait: 0); usleep(900_000); shot("70-count")
        sleep(6); shot("71-show")
        // шторки сразу при запуске: ретро-украшения, покупка всего приложения, квест
        for (n, id) in [("75", "decor"), ("76", "buy"), ("77", "quest")] {
            start("-demo", "-pay", "fresh", "-price", "¥200", "-sheet", id); sleep(2); shot("\(n)-sheet-\(id)")
        }
        // квест пройден: на странице квеста «レトロがずっと使えます», ёлки по-прежнему закрыты
        start("-demo", "-pay", "fresh", "-quest", "1", "-sheet", "quest"); sleep(2); shot("78-quest-done")
        // салют: квест пройден
        start("-demo", "-questparty"); sleep(1); shot("72-quest-party")
        // снятый салют касанием, потом гирлянды и мишура кнопками под ёлкой
        app.tap(); sleep(1)
        tap("group.garland", wait: 2); shot("73-kinds")
        tap("group.tinsel", wait: 2); shot("74-tinsel")
    }
}

