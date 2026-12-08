import XCTest

/// UI tests. Names carry TEST-CASES.md ids; screenshots go to $SIMULATOR_HOST_HOME/ui-shots/<lang>/.
final class UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @discardableResult
    func launch(_ lang: String = "en", pro: Bool = false, reset: Bool = true, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        let region = ["en": "en_US", "zh-Hans": "zh_CN", "de": "de_DE", "ja": "ja_JP", "zh-Hant": "zh_TW"][lang] ?? lang
        app.launchArguments = ["-UITour", "-AppleLanguages", "(\(lang))", "-AppleLocale", region] + extra
        if reset { app.launchArguments.append("-UITourReset") }
        if pro { app.launchArguments.append("-UITourPro") }
        app.launch()
        return app
    }

    func shot(_ app: XCUIApplication, _ name: String, _ lang: String = "en") {
        let host = ProcessInfo.processInfo.environment["SIMULATOR_HOST_HOME"] ?? NSTemporaryDirectory()
        let dir = URL(fileURLWithPath: host).appendingPathComponent("ui-shots/\(lang)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let s = XCUIScreen.main.screenshot()
        try? s.pngRepresentation.write(to: dir.appendingPathComponent("\(name).png"))
        let a = XCTAttachment(screenshot: s)
        a.name = "\(lang)-\(name)"
        a.lifetime = .keepAlways
        add(a)
    }

    func tab(_ app: XCUIApplication, _ i: Int) {
        let b = app.tabBars.buttons.element(boundBy: i)
        XCTAssertTrue(b.waitForExistence(timeout: 5))
        b.tap()
    }

    func text(_ app: XCUIApplication, _ id: String, timeout: Double = 8) -> String {
        let e = app.staticTexts[id]
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "\(id) visible")
        return e.label
    }

    /// Scrolls until the element is on screen.
    func reveal(_ app: XCUIApplication, _ e: XCUIElement, up: Bool = true) {
        var tries = 0
        while !(e.exists && e.isHittable) && tries < 10 { up ? app.swipeUp() : app.swipeDown(); tries += 1 }
    }

    func replace(_ field: XCUIElement, with value: String) {
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10))
        field.typeText(value + "\n")
    }

    // MARK: Functional

    /// TC-UX-01: cold start shows a solved profile with zero taps (shoulder fillet ends at Ø24, Z−20).
    func testTC_UX_01_firstScreenShowsAnswer() {
        let app = launch()
        XCTAssertTrue(app.otherElements["profile-drawing"].waitForExistence(timeout: 8) || app.images["profile-drawing"].exists)
        let x = app.staticTexts["node-5-x"]
        reveal(app, x)
        XCTAssertEqual(x.label, "24.000")
        XCTAssertEqual(text(app, "node-5-z"), "-20.000")
    }

    /// TC-PRF-02: changing the corner R updates the tangent points at once.
    func testTC_PRF_02_editUpdatesResult() {
        let app = launch()
        let f = app.textFields["el1-corner-size"]
        reveal(app, f)
        replace(f, with: "3")
        let z = app.staticTexts["node-4-z"]
        reveal(app, z)
        XCTAssertEqual(z.label, "-17.000")
    }

    /// TC-UX-02: what was typed survives closing the app.
    func testTC_UX_02_inputsSurviveRelaunch() {
        var app = launch()
        let f = app.textFields["el1-corner-size"]
        reveal(app, f)
        replace(f, with: "4")
        app.terminate()
        app = launch(reset: false)
        let z = app.staticTexts["node-4-z"]
        reveal(app, z)
        XCTAssertEqual(z.label, "-16.000")
    }

    /// TC-PAY-01: program generation on the free tier opens the paywall (price, restore, privacy).
    func testTC_PAY_01_programOpensPaywall() {
        let app = launch()
        let g = app.buttons["generate"]
        reveal(app, g)
        g.tap()
        XCTAssertTrue(app.staticTexts["paywall-title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["paywall-buy"].exists)
        XCTAssertTrue(app.buttons["paywall-restore"].exists)
        XCTAssertTrue(app.buttons["paywall-privacy"].exists)
        app.buttons["paywall-close"].tap()
    }

    /// TC-PRG-07: with Pro the program appears with copy.
    func testTC_PRG_07_programAppears() {
        let app = launch(pro: true)
        let g = app.buttons["generate"]
        reveal(app, g)
        g.tap()
        let copy = app.buttons["program-copy"]
        reveal(app, copy)
        XCTAssertTrue(copy.exists)
    }

    /// TC-SET-04: privacy is on the first Settings screen, right under Language.
    func testTC_SET_04_privacyUnderLanguage() {
        let app = launch()
        app.buttons["open-settings"].firstMatch.tap()
        let lang = app.buttons["settings-language"], privacy = app.buttons["settings-privacy"]
        XCTAssertTrue(lang.waitForExistence(timeout: 5))
        XCTAssertTrue(privacy.exists && privacy.isHittable)
        XCTAssertGreaterThan(privacy.frame.minY, lang.frame.minY)
    }

    /// TC-L10N-02: switching language inside the app applies at once.
    func testTC_L10N_02_inAppLanguageSwitch() {
        let app = launch()
        app.buttons["open-settings"].firstMatch.tap()
        app.buttons["settings-language"].tap()
        let zh = app.buttons["lang-zh-Hans"]
        XCTAssertTrue(zh.waitForExistence(timeout: 5))
        zh.tap()
        XCTAssertTrue(app.tabBars.buttons["螺纹"].waitForExistence(timeout: 8))
    }

    /// TC-SHARE-01: the profile can be shared as a card.
    func testTC_SHARE_01_shareCard() {
        let app = launch()
        app.buttons["profile-share"].tap()
        XCTAssertTrue(app.images["share-card"].waitForExistence(timeout: 8))
    }

    /// TC-THR-13: thread tab shows M20 basics; limits are a Pro unlock.
    func testTC_THR_13_threadBasics() {
        let app = launch()
        tab(app, 1)
        XCTAssertEqual(text(app, "thread-major"), "20.000")
        XCTAssertEqual(text(app, "thread-pitch"), "18.376")
        let unlock = app.buttons["tolerance-unlock"]
        reveal(app, unlock)
        XCTAssertTrue(unlock.exists)
    }

    // MARK: Tours (screenshots for review and the store)

    func tour(_ lang: String) {
        var app = launch(lang, pro: true)
        _ = app.otherElements["profile-drawing"].waitForExistence(timeout: 10)
        sleep(1)
        shot(app, "01-profile", lang)
        app.swipeUp(); app.swipeUp(); sleep(1)
        shot(app, "02-points", lang)
        let g = app.buttons["generate"]
        reveal(app, g)
        g.tap(); sleep(1)
        let copy = app.buttons["program-copy"]
        reveal(app, copy)
        app.swipeUp(); sleep(1)
        shot(app, "03-program", lang)
        app.terminate()

        app = launch(lang, pro: true, extra: ["-UITourRing"])
        sleep(2)
        shot(app, "04-ring-groove", lang)
        tab(app, 1); sleep(1)
        shot(app, "05-thread", lang)
        let tg = app.buttons["thread-generate"]
        reveal(app, tg)
        tg.tap(); sleep(1)
        app.swipeUp(); sleep(1)
        shot(app, "06-thread-program", lang)
        tab(app, 2); sleep(1)
        shot(app, "07-tools", lang)
        app.buttons["tool-taper"].tap(); sleep(1)
        shot(app, "08-taper", lang)
        app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1)
        let fits = app.buttons["tool-fits"]
        reveal(app, fits)
        fits.tap(); sleep(1)
        shot(app, "11-fits", lang)
        app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1)
        let worm = app.buttons["tool-worm"]
        reveal(app, worm, up: false)
        worm.tap(); sleep(1)
        app.swipeUp(); sleep(1)
        shot(app, "12-worm", lang)
        app.terminate()

        app = launch(lang)
        app.buttons["open-settings"].firstMatch.tap(); sleep(1)
        shot(app, "09-settings", lang)
        if app.buttons["settings-pro"].waitForExistence(timeout: 3) {
            app.buttons["settings-pro"].tap(); sleep(2)
            shot(app, "10-paywall", lang)
        }
    }

    /// TC-ED-04: a generated program opens in the editor and passes its check.
    func testTC_ED_04_editorChecksProgram() {
        let app = launch(pro: true)
        let g = app.buttons["generate"]
        reveal(app, g)
        g.tap(); sleep(1)
        let edit = app.buttons["program-edit"]
        reveal(app, edit)
        edit.tap()
        XCTAssertTrue(app.textViews["editor-text"].waitForExistence(timeout: 5))
        app.buttons["editor-check"].tap()
        XCTAssertTrue(app.staticTexts["editor-ok"].waitForExistence(timeout: 3) || app.otherElements["editor-ok"].exists)
        app.buttons["editor-save"].tap()
    }

    /// TC-FIT-04: H7/g6 at 40 shows the ISO limits.
    func testTC_FIT_04_fitsTool() {
        let app = launch()
        tab(app, 2)
        let fits = app.buttons["tool-fits"]
        reveal(app, fits)
        fits.tap()
        XCTAssertEqual(text(app, "fit-hole-max"), "40.025")
        XCTAssertEqual(text(app, "fit-shaft-min"), "39.975")
    }

    func testTourSimplifiedChinese() { tour("zh-Hans") }
    func testTourEnglish() { tour("en") }
    func testTourTraditionalChinese() { tour("zh-Hant") }
    func testTourJapanese() { tour("ja") }
    func testTourGerman() { tour("de") }
}
