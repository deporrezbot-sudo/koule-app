import XCTest

final class DotykyHokej: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = false; Self.necekej }
    private static let necekej: Void = {
        guard let t = NSClassFromString("XCUIApplicationProcess") else { return }
        if let m = class_getInstanceMethod(t, NSSelectorFromString("waitForQuiescenceIncludingAnimationsIdle:")) { let b: @convention(block) (AnyObject, Bool) -> Void = { _, _ in }; method_setImplementation(m, imp_implementationWithBlock(b)) }
        if let m = class_getInstanceMethod(t, NSSelectorFromString("waitForQuiescenceIncludingAnimationsIdle:isPreEvent:")) { let b: @convention(block) (AnyObject, Bool, Bool) -> Void = { _, _, _ in }; method_setImplementation(m, imp_implementationWithBlock(b)) }
    }()

    private var tecky: XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Stránka ' AND label CONTAINS ' z '")).firstMatch }
    private func vsude(_ format: String, _ co: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: format, co)).firstMatch }
    private func tlacitka(_ format: String, _ co: String) -> XCUIElementQuery { app.buttons.matching(NSPredicate(format: format, co)) }
    private func vrchni(_ q: XCUIElementQuery) -> XCUIElement? { q.allElementsBoundByIndex.last { $0.exists && $0.isHittable } }
    private func najdi(_ q: XCUIElementQuery, _ co: String, rolovat: Int = 6) -> XCUIElement {
        _ = q.firstMatch.waitForExistence(timeout: 6)
        for _ in 0..<rolovat { if let e = vrchni(q) { return e }; app.swipeUp(velocity: .slow); Thread.sleep(forTimeInterval: 0.5) }
        if let e = vrchni(q) { return e }
        XCTFail("\(co): není na obrazovce nebo na něj nejde klepnout")
        return q.firstMatch
    }
    private func klepni(_ e: XCUIElement) {
        Thread.sleep(forTimeInterval: 0.7)
        for _ in 0..<12 where !e.isEnabled { Thread.sleep(forTimeInterval: 0.5) }
        XCTAssert(e.isEnabled, "tlačítko „\(e.label)“ zůstalo šedé")
        let hrana = app.frame.maxY - 100
        if e.frame.minY < hrana - 5, e.frame.midY > hrana { app.swipeUp(velocity: .slow); Thread.sleep(forTimeInterval: 0.8) }
        e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.15)
    }
    private func klep(_ n: String) { klepni(najdi(tlacitka("label == %@", n), n)) }
    private func je(_ n: String, _ co: String) { XCTAssert(app.buttons[n].firstMatch.waitForExistence(timeout: 6), "\(co): neukázalo se „\(n)“") }
    private func pryc(_ n: String, _ co: String) { XCTAssert(app.buttons[n].firstMatch.waitForNonExistence(timeout: 8), "\(co): „\(n)“ nezmizelo") }
    private func nadpis(_ n: String, _ co: String) { XCTAssert(app.navigationBars[n].waitForExistence(timeout: 6), "\(co): neotevřela se obrazovka „\(n)“") }
    private func zalozka(_ n: String) { klep(n) }
    private func otevriHokej() {
        app.launchArguments = ["-ukazka", "plochadotyky", "-stisk", ProcessInfo.processInfo.environment["STISK"] ?? "1"]; app.launch()
        XCTAssert(app.buttons["Hokej"].firstMatch.waitForExistence(timeout: 25), "na ploše není Hokej")
        for p in 1...3 where !app.buttons["Hokej"].firstMatch.isHittable {
            Thread.sleep(forTimeInterval: 3)
            if app.buttons["Hokej"].firstMatch.isHittable { break }
            XCTContext.runActivity(named: "START nevidět \(p), stav appky \(app.state.rawValue), plocha telefonu \(XCUIApplication(bundleIdentifier: "com.apple.springboard").state.rawValue)") { _ in }
            app.activate(); Thread.sleep(forTimeInterval: 2)
        }
        klep("Hokej"); je("Zavřít Hokej", "otevření z plochy")
    }

    func test1OtevreniZalozkyZavreni() {
        otevriHokej()
        for (z, n) in [("Trénink", "Trénink"), ("Kádr", "Kádr"), ("Dresy", "Dresy a pětky"), ("Testy", "Testy"), ("Dnes", "Dnes")] { zalozka(z); nadpis(n, "záložka \(z)") }
        klep("Zavřít Hokej")
        XCTAssert(tecky.waitForExistence(timeout: 6), "po zavření se neukázala plocha")
        klep("Hokej"); je("Zavřít Hokej", "druhé otevření"); klep("Zavřít Hokej")
    }

    func test2Dochazka() {
        otevriHokej(); zalozka("Dnes")
        let dlazdice = app.buttons.matching(NSPredicate(format: "label ENDSWITH ', Přijde' OR label ENDSWITH ', Omluven' OR label ENDSWITH ', Nepřijde' OR label ENDSWITH ', neví se'"))
        _ = najdi(dlazdice, "dlaždice hráče"); app.swipeUp(velocity: .slow); Thread.sleep(forTimeInterval: 1)
        let prvni = najdi(dlazdice, "dlaždice hráče")
        let pred = prvni.label, druha = dlazdice.element(boundBy: 1), kde = druha.frame.minY
        klepni(prvni)
        for p in ["hned", "po uložení"] {
            Thread.sleep(forTimeInterval: p == "hned" ? 0.5 : 5)
            XCTAssertEqual(druha.frame.minY, kde, accuracy: 2, "mřížka po klepnutí ujela (\(p))")
        }
        XCTAssertFalse(app.buttons[pred].exists, "klepnutí na hráče nezměnilo docházku")
    }
    func test3Dresy() {
        otevriHokej(); zalozka("Dresy")
        for zpusob in ["Jako vždy", "Náhodně"] {
            klep(zpusob); je("Uložit", zpusob)
            zalozka("Dnes"); nadpis("Dnes", "odskok z dresů"); zalozka("Dresy")
            je("Uložit", "návrh po přepnutí záložky")
            klep("Uložit"); pryc("Uložit", "uložení po „\(zpusob)“")
        }
    }

    func test4TreninkZVetyAzNaLed() {
        otevriHokej(); zalozka("Dnes")
        klep("Napsat trénink větou")
        nadpis("Trénink z věty", "trénink z věty")
        let pole = app.descendants(matching: .any).matching(NSPredicate(format: "(elementType == %d OR elementType == %d) AND label == 'Co se bude dělat'", XCUIElement.ElementType.textView.rawValue, XCUIElement.ElementType.textField.rawValue)).firstMatch
        XCTAssert(pole.waitForExistence(timeout: 6), "není pole na větu")
        klepni(pole); app.typeText("Začnem bruslením přes kužely, pak kačenky, na konec hra na malý")
        klep("Hotovo")
        klep("Dát do přípravy")
        XCTAssert(vsude("label == %@", "Návrh, zatím neuložený").waitForExistence(timeout: 6), "návrh se nedostal do přípravy")
        klep("Uložit"); pryc("Uložit", "uložení přípravy")

        klep("Spustit trénink")
        je("Start", "režim na ledě")
        klep("Start"); je("Pauza", "spuštění času")
        klep("Další")
        XCTAssert(vsude("label CONTAINS %@", "2 z ").waitForExistence(timeout: 4), "Další nepřepnulo na druhé cvičení")
        klep("Pauza"); je("Start", "pauza")
        for _ in 0..<12 where !app.buttons["Konec"].exists { klep("Další") }
        klep("Konec"); klep("Ukončit")
        pryc("Celý trénink", "ukončení tréninku"); je("Spustit trénink", "po ukončení")
    }

    func test5Animace() {
        otevriHokej(); zalozka("Trénink")
        klepni(najdi(tlacitka("label CONTAINS %@", "neověřeno"), "připravený trénink v seznamu"))
        klep("Schéma cvičení")
        let cas = app.sliders["Čas"].firstMatch
        XCTAssert(cas.waitForExistence(timeout: 4), "není posuvník času")
        klep("0,25×")   // pomalu, ať přehrávání neskončí dřív, než se zkouška podívá
        let pred = cas.value as? String
        let r = app.buttons["Pustit"].firstMatch.frame
        let misto = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: r.midX, dy: r.midY))
        klep("Pustit"); je("Pauza", "přehrávání")
        Thread.sleep(forTimeInterval: 3)
        XCTAssertNotEqual(cas.value as? String, pred, "animace se nehýbe")
        for _ in 0..<3 where !app.buttons["Pustit"].firstMatch.exists {
            misto.press(forDuration: 0.15)
            _ = app.buttons["Pustit"].firstMatch.waitForExistence(timeout: 4)
        }
        je("Pustit", "zastavení")
    }

    func test6KartaHrace() {
        otevriHokej(); zalozka("Kádr")
        klepni(najdi(tlacitka("label CONTAINS %@", " let"), "řádek hráče"))
        je("Upravit", "karta hráče")
        XCTAssert(app.staticTexts["Docházka"].firstMatch.waitForExistence(timeout: 6), "karta hráče se nenačetla")
        zalozka("Kádr"); nadpis("Kádr", "zpátky z karty")
    }
    func test7VysledekTestu() {
        otevriHokej(); zalozka("Testy")
        klepni(najdi(tlacitka("label BEGINSWITH %@", "Sprint"), "test v seznamu"))
        klep("Zadat měření"); nadpis("Měření", "zadání měření")
        let pole = app.textFields.matching(NSPredicate(format: "label BEGINSWITH 'Výsledek'"))
        klepni(najdi(pole, "pole pro výsledek", rolovat: 3)); app.typeText("5,1")
        klep("Uložit")
        XCTAssert(app.navigationBars["Měření"].waitForNonExistence(timeout: 8), "výsledek se neuložil")
    }
    func test8Beh() {
        otevriHokej(); zalozka("Testy")
        klepni(najdi(tlacitka("label BEGINSWITH %@", "Běh"), "běh v seznamu"))
        klep("Zadat měření"); nadpis("Měření", "zadání měření")
        klepni(najdi(app.textFields.matching(NSPredicate(format: "label ENDSWITH 'minuty'")), "pole pro minuty", rolovat: 3)); app.typeText("5")
        app.toolbars.buttons["Další"].firstMatch.exists ? app.toolbars.buttons["Další"].firstMatch.tap() : klep("Další")
        app.typeText("10")
        XCTAssert(app.textFields.matching(NSPredicate(format: "label ENDSWITH 'vteřiny' AND value == '10'")).firstMatch.waitForExistence(timeout: 5), "Další nepřešlo na vteřiny")
        klep("Uložit")
        XCTAssert(app.navigationBars["Měření"].waitForNonExistence(timeout: 8), "čas se neuložil")
    }

    func test9DvaTreninky() {
        app.launchArguments = ["-ukazka", "hokejdva"]; app.launch()
        _ = app.buttons["Led 16:00"].firstMatch.waitForExistence(timeout: 40)
        je("Led 16:00", "přepínač tréninků")
        XCTAssert(app.buttons["Suchá 15:00"].firstMatch.isSelected, "první je na řadě suchá")
        klep("Led 16:00")
        XCTAssert(app.staticTexts["16:00–17:15"].firstMatch.waitForExistence(timeout: 6), "Dnes neukázalo led")
        zalozka("Dresy"); nadpis("Dresy a pětky", "dresy")
        XCTAssert(app.buttons["Led 16:00"].firstMatch.waitForExistence(timeout: 6) && app.buttons["Led 16:00"].firstMatch.isSelected, "výběr neplatí pro dresy")
        klep("Suchá 15:00"); zalozka("Dnes")
        XCTAssert(app.staticTexts["15:00–15:45"].firstMatch.waitForExistence(timeout: 6), "zpátky na suchou to nejde")
    }
}
