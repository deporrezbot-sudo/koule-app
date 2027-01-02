import XCTest

final class DotykyRozhodni: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = false; DotykyPridani.bezCekani() }
    private func snimek(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a); Thread.sleep(forTimeInterval: 1) }
    private func tlacitko(_ t: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", t)).firstMatch }
    func test1Odpoved() {
        app.launchArguments = ["-ukazka", "rozhodni"]; app.launch()
        let pruh = tlacitko("Rozhodni, ")
        XCTAssert(pruh.waitForExistence(timeout: 30), "na ploše chybí pruh Rozhodni"); Thread.sleep(forTimeInterval: 2); snimek("plocha")
        let pred = pruh.label
        pruh.tap()
        let ano = app.buttons["Ano, ve 14:30"].firstMatch
        XCTAssert(ano.waitForExistence(timeout: 8), "seznam neukázal otázku s tlačítky"); Thread.sleep(forTimeInterval: 2); snimek("seznam")
        XCTAssert(ano.isHittable, "tlačítko první otázky není vidět bez posouvání")
        let jina = app.buttons["Jiná odpověď…"].firstMatch
        for _ in 0..<3 where !jina.isHittable { app.swipeUp(velocity: .slow) }
        jina.tap(); XCTAssert(app.buttons["Poslat"].firstMatch.waitForExistence(timeout: 5), "vlastní odpověď nemá kam psát"); Thread.sleep(forTimeInterval: 1); snimek("jina")
        app.buttons["Zavřít"].firstMatch.tap(); Thread.sleep(forTimeInterval: 1)
        ano.tap()
        XCTAssert(ano.waitForNonExistence(timeout: 8), "vyřízená karta nezmizela"); Thread.sleep(forTimeInterval: 2); snimek("odpovezeno")
        app.swipeUp(); Thread.sleep(forTimeInterval: 1); snimek("dole")
        let video = tlacitko("Podívat se a rozhodnout")
        if video.waitForExistence(timeout: 5) {
            for _ in 0..<4 where !video.isHittable { app.swipeUp() }
            video.tap()
            let zpet = app.buttons["Zpět na seznam"].firstMatch
            XCTAssert(zpet.waitForExistence(timeout: 8), "video nejde zavřít zpátky na seznam"); Thread.sleep(forTimeInterval: 3); snimek("video")
            zpet.tap(); XCTAssert(zpet.waitForNonExistence(timeout: 5)); XCTAssert(video.waitForExistence(timeout: 5), "po zavření videa není vidět seznam"); Thread.sleep(forTimeInterval: 1); snimek("zpet")
            XCTAssert(video.isHittable, "po návratu z videa je seznam jinde než předtím")
            let pokyn = tlacitko("Odpovědět na "); for _ in 0..<4 where !pokyn.isHittable { app.swipeUp() }
            snimek("pokyn"); pokyn.tap(); Thread.sleep(forTimeInterval: 2); snimek("pokynotevreny")
        } else { XCTFail("v ukázce chybí video") }
        app.terminate(); _ = pred
    }
}
