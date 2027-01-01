import XCTest

final class Dotyky: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = true; Self.necekej }
    private static let necekej: Void = {
        guard let t = NSClassFromString("XCUIApplicationProcess") else { return }
        if let m = class_getInstanceMethod(t, NSSelectorFromString("waitForQuiescenceIncludingAnimationsIdle:")) { let b: @convention(block) (AnyObject, Bool) -> Void = { _, _ in }; method_setImplementation(m, imp_implementationWithBlock(b)) }
        if let m = class_getInstanceMethod(t, NSSelectorFromString("waitForQuiescenceIncludingAnimationsIdle:isPreEvent:")) { let b: @convention(block) (AnyObject, Bool, Bool) -> Void = { _, _, _ in }; method_setImplementation(m, imp_implementationWithBlock(b)) }
    }()
    private func spust(_ dalsi: [String] = []) {
        app.launchArguments = ["-ukazka", "plochadotyky", "-stisk", ProcessInfo.processInfo.environment["STISK"] ?? "1"] + dalsi; app.launch()
        XCTAssert(vec("Složka").waitForExistence(timeout: 25) || dalsi.contains("-pamet"), "plocha se neukázala")
    }
    private func vec(_ n: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label == %@", n)).firstMatch }
    private var tecky: XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Stránka ' AND label CONTAINS ' z '")).firstMatch }
    private func pryc(_ co: String) { XCTAssert(tecky.waitForNonExistence(timeout: 5), "\(co): klepnutí nic neotevřelo") }
    private func domu() {
        for _ in 0..<4 where !tecky.exists { app.buttons["Domů"].firstMatch.tap(); if tecky.waitForExistence(timeout: 2) { break } }
        XCTAssert(tecky.exists, "nejde se vrátit na Domů")
    }
    private func prostredek(_ e: XCUIElement, _ y: CGFloat = 0.35) -> XCUICoordinate { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)) }
    private enum Jak: String, CaseIterable { case kratce, pomalu, chveje }
    private func klepni(_ e: XCUIElement, _ jak: Jak) {
        Thread.sleep(forTimeInterval: 0.7)
        let c = prostredek(e)
        switch jak {
        case .kratce: c.tap()
        case .pomalu: c.press(forDuration: 0.25)
        case .chveje: c.press(forDuration: 0.06, thenDragTo: c.withOffset(CGVector(dx: 5, dy: 4)), withVelocity: .slow, thenHoldForDuration: 0)
        }
    }
    private func zkus(_ n: String, _ jak: Jak = .kratce, _ kde: String = "") {
        let e = vec(n); guard e.waitForExistence(timeout: 5) else { return XCTFail("\(kde) \(n): není na ploše") }
        klepni(e, jak); pryc("\(kde) \(n) \(jak.rawValue)"); domu()
    }
    private func uprav() { prostredek(vec("Hledat")).press(forDuration: 0.9); XCTAssert(app.buttons["Hotovo"].waitForExistence(timeout: 4), "podržení nespustilo úpravy") }
    private func hotovo() { app.buttons["Hotovo"].firstMatch.tap(); XCTAssert(app.buttons["Hotovo"].waitForNonExistence(timeout: 4), "Hotovo neukončilo úpravy") }
    private var zavrit: XCUIElement { app.descendants(matching: .any)["Zavřít složku"].firstMatch }
    private func otevriSlozku(_ n: String = "Složka", _ jak: Jak = .kratce) { klepni(vec(n), jak); XCTAssert(zavrit.waitForExistence(timeout: 4), "složka \(jak.rawValue): neotevřela se") }

    func test1Loga() { spust(); for j in Jak.allCases { zkus("Výroba", j, "loga") }; zkus("Hledat", .kratce, "loga")
        klepni(vec("Hokej"), .pomalu); XCTAssert(app.buttons["Zavřít Hokej"].waitForExistence(timeout: 6), "Hokej se neotevřel"); app.buttons["Zavřít Hokej"].tap(); XCTAssert(tecky.waitForExistence(timeout: 5), "Hokej se nezavřel") }
    func test2DruhaStranka() {
        spust(); app.swipeLeft(); XCTAssert(vec("Nastavení").waitForExistence(timeout: 4), "nepřelistovalo")
        for j in Jak.allCases { zkus("Nastavení", j, "druhá stránka"); if !vec("Nastavení").exists { app.swipeLeft() } }
        zkus("Souhrn", .kratce, "druhá stránka"); if vec("Nastavení").exists { app.swipeRight() }; zkus("Výroba", .kratce, "zpátky na první")
    }
    func test3Slozka() {
        spust()
        for j in Jak.allCases { otevriSlozku("Složka", j); let e = vec("Galerie"); XCTAssert(e.waitForExistence(timeout: 3)); klepni(e, j); pryc("ve složce \(j.rawValue)"); domu(); if zavrit.exists { app.buttons["Domů"].firstMatch.tap() } }
    }
    func test4PoUpravach() {
        spust(); uprav()
        for j in Jak.allCases { otevriSlozku("Složka", j); app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap(); XCTAssert(zavrit.waitForNonExistence(timeout: 3), "složka se nezavřela") }
        hotovo(); zkus("Výroba", .kratce, "po Hotovo"); zkus("Hledat", .pomalu, "po Hotovo"); otevriSlozku()
    }
    func test5PoPresunu() {
        spust(); uprav()
        let o = prostredek(vec("Výroba")), okraj = app.coordinate(withNormalizedOffset: CGVector(dx: 0.985, dy: 0.5))
        o.press(forDuration: 0.5, thenDragTo: okraj, withVelocity: .default, thenHoldForDuration: 1.0)
        hotovo(); if !vec("Výroba").exists { app.swipeLeft() }
        XCTAssert(vec("Nastavení").waitForExistence(timeout: 3) && vec("Výroba").exists, "přesun na druhou stránku se nepovedl")
        zkus("Výroba", .kratce, "po přesunu"); if !vec("Nastavení").exists { app.swipeLeft() }; zkus("Nastavení", .pomalu, "po přesunu")
    }
    func test6PoZalozce() {
        spust(); app.buttons["Kalendář"].firstMatch.tap(); pryc("záložka"); app.buttons["Domů"].firstMatch.tap(); XCTAssert(tecky.waitForExistence(timeout: 4)); zkus("Výroba", .kratce, "po záložce"); otevriSlozku()
        prostredek(zavrit, 0.9).tap()
    }
    private func prejmenuj(_ na: String) {
        let p = app.textFields["Název složky"].firstMatch
        guard p.waitForExistence(timeout: 3) else { return XCTFail("název nejde upravit") }
        Thread.sleep(forTimeInterval: 0.6); p.tap(); XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 4), "klepnutí na název neotevřelo klávesnici")
        if app.buttons["Smazat název"].exists { app.buttons["Smazat název"].tap() }
        p.typeText(na + "\n")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap(); if zavrit.exists { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap() }
        XCTAssert(vec(na).waitForExistence(timeout: 4), "nový název \(na) se na ploše neukázal")
    }
    func test7Nazev() {
        spust(["-pamet"]); let stara = ["Složka", "Prvni", "Druha"].first { vec($0).waitForExistence(timeout: 8) } ?? "Složka"
        otevriSlozku(stara); prejmenuj("Prvni")
        uprav(); otevriSlozku("Prvni"); prejmenuj("Druha"); hotovo(); XCTAssert(vec("Druha").exists, "název zmizel po Hotovo")
        app.terminate(); app.launch(); XCTAssert(vec("Druha").waitForExistence(timeout: 20), "název nepřežil nové spuštění")
    }
}
