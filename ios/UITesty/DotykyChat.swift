import XCTest

final class DotykyChat: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = true; DotykyPridani.bezCekani() }
    private func snimek(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
    private func strom() -> [(String, CGRect)] {
        guard let s = try? app.snapshot() else { return [] }
        var v: [(String, CGRect)] = [], f: [XCUIElementSnapshot] = [s]
        while let x = f.popLast() { if !x.label.isEmpty { v.append((x.label, x.frame)) }; f += x.children }
        return v
    }
    private func nahledy(_ s: [(String, CGRect)]) -> [(String, CGRect)] { s.filter { $0.0.hasPrefix("Video: Klip") || $0.0.hasPrefix("Obrázek: Foto") } }
    private func otevri() {
        app.launchArguments = ["-ukazka", "chatnahledy3", "-mereni"]; app.launch()
        XCTAssert(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Video: Klip 60")).firstMatch.waitForExistence(timeout: 40), "poslední video v chatu není")
    }
    private func zatez(_ kdy: String) {
        Thread.sleep(forTimeInterval: 12)
        let t = strom().map(\.0).first { $0.hasPrefix("vlákno ") } ?? "", n = Int(t.split(separator: " ").dropFirst().first ?? "")
        print("MERENI \(kdy): \(t)"); XCTAssertNotNil(n, "měření nedorazilo"); XCTAssertLessThan(n ?? 100, 40, "\(kdy): hlavní vlákno jede, i když se nic neděje")
    }
    func test1Posouvani() {
        otevri(); snimek("dole"); zatez("v klidu")
        XCTAssert(strom().contains { $0.0.contains("pracuje…") }, "zkouška má běžet, když agent pracuje")
        var spatne = 0, n = 0
        for (i, dolu) in [true, true, true, true, true, true, false, false, false, false].enumerated() {
            let a = strom(), od: CGFloat = dolu ? 0.35 : 0.65
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: od)).press(forDuration: 0.02, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1 - od)), withVelocity: .default, thenHoldForDuration: 0)
            Thread.sleep(forTimeInterval: 1.5); let b = strom(); n += 1
            let posun = nahledy(a).compactMap { x in b.first { $0.0 == x.0 }.map { $0.1.minY - x.1.minY } }.max { abs($0) < abs($1) }
            let ok = !b.isEmpty && (posun.map { dolu ? $0 > 25 : $0 < -25 } ?? true)
            let dvakrat = Dictionary(grouping: nahledy(b), by: \.0).filter { $0.value.count > 1 }.keys
            print("TAH \(i + 1) \(dolu ? "starší" : "novější") \(posun.map { String(Int($0)) } ?? "celá") \(ok ? "ok" : "NEPOSUNUL")")
            if !ok { spatne += 1 }; XCTAssert(dvakrat.isEmpty, "dvakrát: \(dvakrat.joined(separator: ", "))")
        }
        print("TAHY \(n - spatne)/\(n)"); XCTAssertEqual(spatne, 0, "chat se neposunul"); snimek("uprostred"); zatez("po posouvání")
    }
    private func klepni(_ zacatek: String) {
        for _ in 0..<5 {
            if let x = nahledy(strom()).first(where: { $0.0.hasPrefix(zacatek) && $0.1.midY > app.frame.height * 0.16 && $0.1.midY < app.frame.height * 0.78 }) {
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x.1.midX, dy: x.1.midY)).press(forDuration: 0.05)
                let zavrit = app.buttons["Zavřít"].firstMatch
                XCTAssert(zavrit.waitForExistence(timeout: 10), "\(x.0) se neotevřelo"); Thread.sleep(forTimeInterval: 3); snimek(x.0)
                zavrit.tap(); XCTAssert(zavrit.waitForNonExistence(timeout: 8), "\(x.0) se nezavřelo"); return
            }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).press(forDuration: 0.02, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65)), withVelocity: .slow, thenHoldForDuration: 0.1)
            Thread.sleep(forTimeInterval: 1)
        }
        XCTFail("náhled \(zacatek) není na obrazovce")
    }
    func test2Otevreni() {
        otevri(); Thread.sleep(forTimeInterval: 2)
        klepni("Video: Klip"); klepni("Obrázek: Foto"); zatez("po zavření")
    }
}
