import XCTest

final class DotykyPridani: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = false; Self.necekej }
    static func bezCekani() { _ = necekej }
    private static let necekej: Void = {
        guard let t = NSClassFromString("XCUIApplicationProcess") else { return }
        if let m = class_getInstanceMethod(t, NSSelectorFromString("waitForQuiescenceIncludingAnimationsIdle:")) { let b: @convention(block) (AnyObject, Bool) -> Void = { _, _ in }; method_setImplementation(m, imp_implementationWithBlock(b)) }
        if let m = class_getInstanceMethod(t, NSSelectorFromString("waitForQuiescenceIncludingAnimationsIdle:isPreEvent:")) { let b: @convention(block) (AnyObject, Bool, Bool) -> Void = { _, _, _ in }; method_setImplementation(m, imp_implementationWithBlock(b)) }
    }()

    private func spust(_ dalsi: [String] = []) {
        app.launchArguments = ["-ukazka", "plochadotyky"] + dalsi; app.launch()
        XCTAssert(vec("Hledat").waitForExistence(timeout: 25), "plocha se neukázala"); Thread.sleep(forTimeInterval: 3)
    }
    private func vec(_ n: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label == %@", n)).firstMatch }
    private func bod(_ e: XCUIElement, _ x: CGFloat = 0.5, _ y: CGFloat = 0.35) -> XCUICoordinate { e.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
    private func klep(_ n: String) {
        let e = vec(n); XCTAssert(e.waitForExistence(timeout: 8), "\(n): není vidět")
        let okno = app.frame; var minule = CGRect.zero
        for _ in 0..<20 {
            let f = e.exists ? e.frame : .zero
            if f == minule, f.width > 1, f.minY >= okno.minY, f.maxY < okno.maxY - 20 { break }
            if f == minule, f.maxY >= okno.maxY - 20 { app.swipeUp(velocity: .slow) }
            minule = f; Thread.sleep(forTimeInterval: 0.7)
        }
        let f = e.frame; XCTAssert(f.width > 1 && okno.contains(CGPoint(x: f.midX, y: f.midY)), "\(n): mimo obrazovku \(f)")
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).press(forDuration: 0.1)
    }
    private func jeNaPlose(_ n: String, _ co: String) {
        let e = vec(n); XCTAssert(e.waitForExistence(timeout: 6), "\(co): \(n) není na ploše")
        for _ in 0..<8 where !e.isHittable { Thread.sleep(forTimeInterval: 0.5) }
        XCTAssert(e.isHittable, "\(co): \(n) není na stránce, kterou vidím")
    }
    private func uprav() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.76)).press(forDuration: 0.9)
        XCTAssert(vec("Hotovo").waitForExistence(timeout: 4), "podržení plochy nespustilo úpravy")
        Thread.sleep(forTimeInterval: 1.5); XCTAssert(vec("Hotovo").exists, "úpravy po puštění prstu hned skončily")
    }
    private func hotovo() { Thread.sleep(forTimeInterval: 0.8); vec("Hotovo").tap(); XCTAssert(vec("Hotovo").waitForNonExistence(timeout: 5), "Hotovo neukončilo úpravy") }
    private func vyber() { klep("Přidat na plochu"); XCTAssert(app.staticTexts["vyber-nadpis"].firstMatch.waitForExistence(timeout: 5), "plus neotevřel výběr") }
    private func widget(_ n: String, _ velikost: String) {
        vyber(); klep("Přidat widget \(n), \(velikost == "Malé" ? "malý" : "široký")")
        XCTAssert(app.staticTexts["vyber-nadpis"].firstMatch.waitForNonExistence(timeout: 5), "výběr se po přidání nezavřel")
    }
    private func smaz(_ n: String, _ x: CGFloat, _ y: CGFloat) {
        Thread.sleep(forTimeInterval: 0.8); vec(n).coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)).press(forDuration: 0.1)
        XCTAssert(vec(n).waitForNonExistence(timeout: 5), "mínus neodebralo \(n)")
    }
    private func tahni(_ a: XCUICoordinate, _ b: XCUICoordinate, _ drz: TimeInterval = 1) { Thread.sleep(forTimeInterval: 0.8); a.press(forDuration: 0.5, thenDragTo: b, withVelocity: .default, thenHoldForDuration: drz); Thread.sleep(forTimeInterval: 1) }

    private var konec: XCUIElement { app.buttons["Vrátit výchozí plochu"].firstMatch }
    func test0Rolovani() {
        spust(); uprav(); vyber()
        let prvni = vec("Přidat widget Hodiny, malý"), posledni = vec("Přidat widget Hokej, malý")
        XCTAssert(prvni.waitForExistence(timeout: 5)); let y = prvni.frame.minY
        app.swipeUp(); Thread.sleep(forTimeInterval: 1); XCTAssertLessThan(prvni.exists ? prvni.frame.minY : -1, y - 50, "výběr neroluje")
        for _ in 0..<6 where !konec.isHittable { app.swipeUp() }
        XCTAssert(konec.isHittable, "na konec výběru se nedá dojet"); XCTAssert(posledni.isHittable, "poslední widget není vidět")
        bod(posledni, 0.5, 0.5).tap(); XCTAssert(app.staticTexts["vyber-nadpis"].firstMatch.waitForNonExistence(timeout: 5), "klepnutí na poslední nic neudělalo"); jeNaPlose("Hokej", "poslední widget")
        vyber(); for _ in 0..<12 where !konec.isHittable { app.swipeUp() }; XCTAssert(konec.isHittable, "na konec ikon se nedá dojet")
        for _ in 0..<12 where !vec("Přidat Stránka A").isHittable { app.swipeDown() }; klep("Přidat Stránka A"); XCTAssertEqual(vec("Přidat Stránka A").value as? String, "už na ploše", "klepnutí na ikonu nic neudělalo")
        vec("Hotovo").tap(); hotovo()
    }

    func test1Widgety() {
        spust(["-pamet"]); uprav()
        widget("Hodiny", "Malé"); jeNaPlose("Hodiny", "přidání")
        widget("Další vydání", "Malé"); jeNaPlose("Další vydání", "druhý widget")
        let maly = vec("Hodiny").frame
        widget("Hodiny", "Široké"); jeNaPlose("Hodiny", "jiná velikost")
        XCTAssertGreaterThan(vec("Hodiny").frame.width, maly.width * 1.5, "velikost se nezměnila")
        widget("Hodiny", "Malé"); jeNaPlose("Hodiny", "zpátky malý")
        smaz("Další vydání", 3, 3)
        hotovo(); jeNaPlose("Hodiny", "po Hotovo")
        app.terminate(); app.launch(); XCTAssert(vec("Hodiny").waitForExistence(timeout: 25), "widget nepřežil nové spuštění"); XCTAssertFalse(vec("Další vydání").exists, "smazaný widget se vrátil")
    }
    func test8Plus() {
        spust(["-pamet"]); widget("Hodiny", "Malé"); jeNaPlose("Hodiny", "plus bez podržení")
        XCTAssert((vec("Hodiny").value as? String)?.contains(":") == true, "hodiny neukazují čas: \(vec("Hodiny").value as? String ?? "nic")"); hotovo(); jeNaPlose("Hodiny", "po Hotovo")
    }
    func test2Pocasi() {
        spust(["-pamet", "-zive"]); widget("Počasí", "Malé")
        let pole = app.textFields["Město nebo obec"].firstMatch
        XCTAssert(pole.waitForExistence(timeout: 8), "výběr města se sám neotevřel"); Thread.sleep(forTimeInterval: 1); pole.tap(); pole.typeText("Brno")
        let m = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Brno'")).firstMatch
        XCTAssert(m.waitForExistence(timeout: 15), "město se nenašlo"); Thread.sleep(forTimeInterval: 0.6); m.tap()
        XCTAssert(pole.waitForNonExistence(timeout: 5), "výběr města se nezavřel"); jeNaPlose("Počasí", "s městem")
        let stupne = NSPredicate(format: "value BEGINSWITH 'Brno' AND value CONTAINS 'stupňů'")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: stupne, object: vec("Počasí"))], timeout: 25), .completed, "počasí nepřišlo: \(vec("Počasí").value as? String ?? "")")
        hotovo(); klep("Počasí"); XCTAssert(pole.waitForExistence(timeout: 6), "klepnutí na počasí neotevřelo město"); app.buttons["Zavřít"].firstMatch.tap()
        app.terminate(); app.launch(); XCTAssert(vec("Počasí").waitForExistence(timeout: 25)); XCTAssert((vec("Počasí").value as? String)?.hasPrefix("Brno") == true, "město nepřežilo nové spuštění")
    }

    func test3Ikony() {
        spust(["-pamet"]); uprav(); vyber(); klep("Ikony")
        let uz = vec("Přidat Galerie"); for _ in 0..<5 where !uz.exists { app.swipeUp(velocity: .slow) }
        XCTAssert(uz.waitForExistence(timeout: 4) && !uz.isEnabled, "co je ve složce, jde přidat podruhé")
        for _ in 0..<5 where !vec("Přidat Stránka A").isHittable { app.swipeDown(velocity: .slow) }
        klep("Přidat Stránka A"); klep("Přidat Stránka B"); vec("Hotovo").tap()
        XCTAssert(app.staticTexts["vyber-nadpis"].firstMatch.waitForNonExistence(timeout: 5), "výběr nejde zavřít"); jeNaPlose("Stránka B", "ikona")
        if !vec("Stránka A").isHittable { app.swipeRight() }; jeNaPlose("Stránka A", "ikona")
        smaz("Stránka A", 15, 8); hotovo()
        app.terminate(); app.launch(); XCTAssert(vec("Stránka B").waitForExistence(timeout: 25), "ikona nepřežila nové spuštění"); XCTAssertFalse(vec("Stránka A").exists, "smazaná ikona se vrátila")
    }
    func test4PlnaStranka() {
        spust(); uprav()
        for w in ["Hodiny", "Počasí", "Kalendář", "Další vydání"] { widget(w, "Široké"); jeNaPlose(w, "plná stránka") }
        hotovo()
    }

    func test5Slozka() {
        spust(); uprav()
        let slozky = app.buttons.matching(NSPredicate(format: "label == 'Složka'")), zavrit = app.descendants(matching: .any)["Zavřít složku"].firstMatch
        let v = vec("Výroba"); tahni(bod(v), bod(vec("Kancelář")), 1.2)
        XCTAssertEqual(slozky.count, 2, "tažením na ikonu nevznikla složka"); XCTAssertFalse(v.exists, "ikona zůstala i na ploše")
        let nova = slozky.element(boundBy: 0); Thread.sleep(forTimeInterval: 0.6); bod(nova).tap()
        XCTAssert(zavrit.waitForExistence(timeout: 4), "složka se v úpravách neotevřela"); XCTAssert(v.waitForExistence(timeout: 3), "ikona ve složce není")
        tahni(bod(v), app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.88)), 0.5)
        XCTAssert(zavrit.waitForNonExistence(timeout: 5), "složka se po vytažení nezavřela"); jeNaPlose("Výroba", "vytažení ze složky")
        let stara = slozky.element(boundBy: slozky.count - 1); bod(stara).tap(); XCTAssert(zavrit.waitForExistence(timeout: 4))
        smaz("Galerie", 15, 8); hotovoPresSlozku(zavrit)
    }
    private func hotovoPresSlozku(_ z: XCUIElement) { if z.exists { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap() }; XCTAssert(z.waitForNonExistence(timeout: 4), "složka nejde zavřít"); hotovo() }
    func test6ZVic() {
        spust(); app.swipeLeft(); XCTAssert(vec("Nastavení").waitForExistence(timeout: 5), "nepřelistovalo"); bod(vec("Nastavení")).press(forDuration: 0.9)
        XCTAssert(vec("Hotovo").waitForExistence(timeout: 4)); smaz("Nastavení", 15, 8); hotovo()
        app.buttons["Víc"].firstMatch.tap(); Thread.sleep(forTimeInterval: 1.5)
        let e = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Nastavení'")).firstMatch
        for _ in 0..<5 where !(e.exists && e.isHittable) { app.swipeUp(velocity: .slow); Thread.sleep(forTimeInterval: 0.4) }
        XCTAssert(e.exists, "Nastavení není ve Víc"); bod(e, 0.5, 0.5).press(forDuration: 1.2)
        let p = app.buttons["Přidat na Domů"].firstMatch; XCTAssert(p.waitForExistence(timeout: 5), "podržení ve Víc nenabídlo Přidat na Domů"); p.tap()
        Thread.sleep(forTimeInterval: 1); app.buttons["Domů"].firstMatch.tap(); Thread.sleep(forTimeInterval: 1)
        if !(vec("Nastavení").exists && vec("Nastavení").isHittable) { app.swipeLeft() }; jeNaPlose("Nastavení", "přidání z Víc")
    }
    func test7Mezi() {
        spust(); uprav(); widget("Hodiny", "Malé"); jeNaPlose("Hodiny", "před přesunem")
        let okraj = app.coordinate(withNormalizedOffset: CGVector(dx: 0.985, dy: 0.5))
        tahni(bod(vec("Hodiny"), 0.5, 0.5), okraj, 3.2); hotovo()
        let t = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Stránka ' AND label CONTAINS ' z '")).firstMatch
        XCTAssertEqual(t.label, "Stránka 3 z 3", "nová stránka nevznikla"); jeNaPlose("Hodiny", "na nové stránce"); app.swipeRight(); XCTAssert(vec("Nastavení").waitForExistence(timeout: 4), "zpátky nejde listovat")
    }
}
