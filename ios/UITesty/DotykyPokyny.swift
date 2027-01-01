import XCTest

final class DotykyPokyny: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = false; DotykyPridani.bezCekani() }
    private func snimek(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a); Thread.sleep(forTimeInterval: 1.5) }
    private func text(_ t: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", t)).firstMatch }
    func test1Odpoved() {
        app.launchArguments = ["-ukazka", "pokyny"]; app.launch()
        let otevri = app.buttons["Odpovědět na Popisky na zítra"].firstMatch
        XCTAssert(otevri.waitForExistence(timeout: 30), "u čekajícího pokynu chybí Odpovědět"); Thread.sleep(forTimeInterval: 2); snimek("seznam")
        otevri.tap()
        let pole = app.descendants(matching: .any).matching(NSPredicate(format: "(elementType == %d OR elementType == %d) AND (placeholderValue CONTAINS %@ OR label == %@)", XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue, "Odpovědět Jarvisovi", "Odpověď")   // pod listem je i pole chatu).firstMatch
        XCTAssert(text("Co potřebuje od tebe").waitForExistence(timeout: 5), "chybí, co se po mně chce"); XCTAssert(pole.waitForExistence(timeout: 5), "chybí pole odpovědi"); Thread.sleep(forTimeInterval: 1); snimek("rozbaleno")
        pole.tap(); XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 5), "po klepnutí do pole nevyjela klávesnice"); pole.typeText("Ber tu druhou."); snimek("psani")
        app.buttons["Odeslat odpověď"].firstMatch.tap()
        XCTAssert(text("Odpověď odeslaná").waitForExistence(timeout: 10), "odpověď se neukázala jako odeslaná"); XCTAssert(text("Ber tu druhou.").exists); snimek("odeslano")
        let hotovo = app.buttons["Hotovo, udělal jsem to"].firstMatch
        XCTAssert(hotovo.waitForExistence(timeout: 5)); hotovo.tap()
        XCTAssert(text("Nahlášeno Jarvisovi").waitForExistence(timeout: 10), "hotovo se neukázalo jako nahlášené"); Thread.sleep(forTimeInterval: 1); snimek("hotovo")
        XCTAssertFalse(app.buttons["Hotovo, udělal jsem to"].exists, "hotovo jde nahlásit podruhé")
    }
}
