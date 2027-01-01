import XCTest

final class DotykyUgc: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = false; DotykyPridani.bezCekani() }
    private func snimek(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a); Thread.sleep(forTimeInterval: 2) }
    func test1Ugc() {
        app.launchArguments = ["-ukazka", "plochadotyky", "-ugc"]; app.launch()
        let ikona = app.buttons["UGC"].firstMatch
        XCTAssert(ikona.waitForExistence(timeout: 30), "UGC není na ploše"); Thread.sleep(forTimeInterval: 3); snimek("plocha")
        ikona.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).press(forDuration: 0.1)
        let stranka = app.buttons.matching(NSPredicate(format: "value CONTAINS %@", "test 2 z 15")).firstMatch
        XCTAssert(stranka.waitForExistence(timeout: 8), "mřížka stránek se neukázala"); Thread.sleep(forTimeInterval: 1.5); snimek("mrizka")
        stranka.tap()
        let prvni = app.buttons["1, 3-2-1 doma"].firstMatch
        XCTAssert(prvni.waitForExistence(timeout: 8), "tabulka testu se neukázala"); XCTAssert((prvni.value as? String)?.hasPrefix("vyšlo") == true); Thread.sleep(forTimeInterval: 1.5); snimek("test")
        for (c, t) in [("Vyjde", "Video 3, velký zájem"), ("Udělat", "Dodělat novou verzi videa 6"), ("Vyšlo", "Video 1, 3-2-1 doma")] {
            app.buttons[c].firstMatch.tap(); XCTAssert(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", t)).firstMatch.waitForExistence(timeout: 5), "\(c): chybí obsah"); snimek(c)
        }
        app.buttons["Test 15"].firstMatch.tap(); XCTAssert(prvni.waitForExistence(timeout: 5))
        app.swipeUp(); app.swipeUp(); Thread.sleep(forTimeInterval: 1); XCTAssert(app.buttons["15, Podle virálu"].isHittable, "na konec tabulky se nedá dojet"); snimek("testdole")
    }
}
