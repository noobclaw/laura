import XCTest

/// UI tests. Names carry TEST-CASES.md ids; screenshots go to $SIMULATOR_HOST_HOME/ui-shots/<lang>/.
final class UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @discardableResult
    func launch(_ lang: String = "en", pro: Bool = false, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        let region = ["en": "en_US", "es": "es_US", "de": "de_DE", "ja": "ja_JP", "zh-Hant": "zh_TW"][lang] ?? lang
        app.launchArguments = ["-UITour", "-UITourReset", "-AppleLanguages", "(\(lang))", "-AppleLocale", region] + extra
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
        if app.keyboards.count > 0, app.buttons["keyboard-done"].exists { app.buttons["keyboard-done"].tap() }
        let b = app.tabBars.buttons.element(boundBy: i)
        XCTAssertTrue(b.waitForExistence(timeout: 5))
        b.tap()
    }

    func tapTool(_ app: XCUIApplication, _ id: String) {
        let b = app.buttons["tool-\(id)"]
        XCTAssertTrue(b.waitForExistence(timeout: 5))
        var tries = 0
        let chips = app.scrollViews["tool-chips"]
        let screen = app.windows.firstMatch.frame
        func onScreen() -> Bool { b.frame.minX >= screen.minX && b.frame.maxX <= screen.maxX }
        while !onScreen() && tries < 6 { (chips.exists ? chips : app.scrollViews.firstMatch).swipeLeft(); tries += 1 }
        b.tap()
    }

    func label(_ app: XCUIApplication, _ id: String) -> String {
        let e = app.staticTexts[id]
        XCTAssertTrue(e.waitForExistence(timeout: 8), "\(id) visible")
        return e.label
    }

    // MARK: Functional

    /// TC-UX-01: cold start shows a computed answer with zero taps (24" offset at 45°).
    func testTC_UX_01_firstScreenShowsAnswer() {
        let app = launch()
        XCTAssertEqual(label(app, "offset-travel"), "2' 9 15/16\"")
        XCTAssertEqual(label(app, "offset-run"), "2'")
    }

    /// TC-OFF-07: typing field notation updates the result.
    func testTC_OFF_07_typingUpdatesResult() {
        let app = launch()
        let f = app.textFields["offset-offset"]
        XCTAssertTrue(f.waitForExistence(timeout: 8))
        f.tap()
        f.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8))
        f.typeText("1' 6")
        XCTAssertTrue(app.staticTexts["offset-offset-parsed"].label.contains("1' 6"))
        // 18" at 45° → travel 25.456 → 25 7/16"
        XCTAssertEqual(label(app, "offset-travel"), "2' 1 7/16\"")
    }

    /// TC-OFF-08: rolling offset tool with the 3D box.
    func testTC_OFF_08_rollingTool() {
        let app = launch()
        tapTool(app, "rolling")
        XCTAssertTrue(app.otherElements["rolling-box"].waitForExistence(timeout: 5) || app.staticTexts["roll-travel"].exists)
        XCTAssertEqual(label(app, "roll-true"), "1' 8\"")
    }

    /// TC-TPL-07: templates tab shows the free template preview without paying.
    func testTC_TPL_07_templatePreviewIsFree() {
        let app = launch()
        tab(app, 1)
        XCTAssertTrue(app.otherElements["template-preview"].waitForExistence(timeout: 5) || app.images["template-preview"].exists)
        XCTAssertFalse(label(app, "tpl-depth").isEmpty)
        XCTAssertTrue(app.buttons["tpl-print"].isEnabled)
    }

    /// TC-PAY-01: a Pro feature opens the paywall first (price, unlock, restore, privacy).
    func testTC_PAY_01_pdfOpensPaywall() {
        let app = launch()
        tab(app, 1)
        let pdf = app.buttons["tpl-pdf"]
        XCTAssertTrue(pdf.waitForExistence(timeout: 5))
        pdf.tap()
        XCTAssertTrue(app.buttons["paywall-buy"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["paywall-restore"].exists)
        XCTAssertTrue(app.buttons["paywall-privacy"].exists)
        app.buttons["paywall-close"].tap()
    }

    /// TC-SET-04: privacy is on the first Settings screen, right under Language.
    func testTC_SET_04_privacyUnderLanguage() {
        let app = launch()
        app.buttons["open-settings"].tap()
        let lang = app.buttons["settings-language"], privacy = app.buttons["settings-privacy"]
        XCTAssertTrue(lang.waitForExistence(timeout: 5))
        XCTAssertTrue(privacy.exists && privacy.isHittable)
        XCTAssertGreaterThan(privacy.frame.minY, lang.frame.minY)
        XCTAssertTrue(app.buttons["settings-rate"].exists || app.staticTexts["settings-rate"].exists || app.cells.buttons["settings-rate"].exists)
    }

    /// TC-L10N-02: switching language inside the app applies at once.
    func testTC_L10N_02_inAppLanguageSwitch() {
        let app = launch()
        app.buttons["open-settings"].tap()
        app.buttons["settings-language"].tap()
        let es = app.buttons["lang-es"]
        XCTAssertTrue(es.waitForExistence(timeout: 5))
        es.tap()
        XCTAssertTrue(app.tabBars.buttons["Calcular"].waitForExistence(timeout: 8))
    }

    /// TC-SHARE-01: a result can be shared as a card.
    func testTC_SHARE_01_shareCard() {
        let app = launch()
        let share = app.buttons["offset-share"]
        var tries = 0
        while !(share.exists && share.isHittable) && tries < 5 { app.swipeUp(); tries += 1 }
        share.tap()
        XCTAssertTrue(app.images["share-card"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["share-send"].exists || app.links["share-send"].exists || app.otherElements["share-send"].exists)
    }

    // MARK: Tours (screenshots for review and the store)

    func tour(_ lang: String) {
        let app = launch(lang)
        _ = app.staticTexts["offset-travel"].waitForExistence(timeout: 10)
        shot(app, "01-offset", lang)
        tapTool(app, "rolling"); sleep(1)
        shot(app, "02-rolling", lang)
        tapTool(app, "calculator"); sleep(1)
        for k in ["5", "'", "6", "+", "1", "␣", "1", "/", "2", "="] {
            let b = app.buttons["key-\(k)"]
            if b.waitForExistence(timeout: 3) { b.tap() }
        }
        shot(app, "03-calculator", lang)
        tab(app, 1); sleep(1)
        shot(app, "04-template-cope", lang)
        let kinds = app.segmentedControls["tpl-kind"].buttons
        if kinds.count >= 4 {
            kinds.element(boundBy: 2).tap(); sleep(1); shot(app, "05-template-saddle", lang)
            kinds.element(boundBy: 3).tap(); sleep(1); shot(app, "06-template-miter", lang)
            kinds.element(boundBy: 0).tap()
        }
        tab(app, 2); sleep(1)
        shot(app, "07-pipe-data", lang)
        app.buttons["open-settings"].firstMatch.tap(); sleep(1)
        shot(app, "08-settings", lang)
        if app.buttons["settings-pro"].waitForExistence(timeout: 3) {
            app.buttons["settings-pro"].tap(); sleep(2)
            shot(app, "09-paywall", lang)
        }
    }

    func testTourEnglish() { tour("en") }
    func testTourSpanish() { tour("es") }
    func testTourTraditionalChinese() { tour("zh-Hant") }
    func testTourJapanese() { tour("ja") }
    func testTourGerman() { tour("de") }
}
