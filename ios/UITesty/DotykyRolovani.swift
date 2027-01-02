import XCTest

final class DotykyRolovani: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = true; DotykyPridani.bezCekani() }
    private var nadpis: XCUIElement { app.staticTexts["vyber-nadpis"].firstMatch }
    private func otevri() {
        app.launchArguments = ["-ukazka", "plochadotyky"] + (ProcessInfo.processInfo.environment["KLID"] == nil ? ["-neklid"] : []); app.launch()
        let plus = app.buttons["Přidat na plochu"].firstMatch
        XCTAssert(plus.waitForExistence(timeout: 25), "plocha se neukázala"); Thread.sleep(forTimeInterval: 3)
        vyber()
    }
    private func vyber() {
        let f = app.buttons["Přidat na plochu"].firstMatch.frame
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).press(forDuration: 0.1)
        XCTAssert(nadpis.waitForExistence(timeout: 30), "plus neotevřel výběr"); Thread.sleep(forTimeInterval: 1.2)
    }
    private var dotyk: [Int] { ((try? String(contentsOfFile: "/tmp/dotyk.txt", encoding: .utf8)) ?? "").split(separator: ":").compactMap { Int($0) } }
    private func radky() -> [String: CGFloat] {
        guard let s = try? app.snapshot() else { return [:] }
        var v: [String: CGFloat] = [:], fronta: [XCUIElementSnapshot] = [s]
        while let x = fronta.popLast() { if x.label.hasPrefix("Přidat ") && x.label != "Přidat na plochu" || x.label == "Vrátit výchozí plochu" { v[x.label] = x.frame.minY }; fronta += x.children }
        return v
    }
    private func klid() -> [String: CGFloat] {
        var a = radky()
        for _ in 0..<12 { Thread.sleep(forTimeInterval: 0.25); let b = radky(); if a == b { return b }; a = b }
        return a
    }
    private func posun(_ a: [String: CGFloat], _ b: [String: CGFloat]) -> CGFloat? { a.keys.filter { b[$0] != nil }.map { b[$0]! - a[$0]! }.sorted { abs($0) < abs($1) }.last }
    private func tah(_ x: CGFloat, _ od: CGFloat, _ po: CGFloat, _ drz: TimeInterval, _ r: XCUIGestureVelocity) {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: od)).press(forDuration: drz, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: po)), withVelocity: r, thenHoldForDuration: 0)
    }
    private func tahy(_ zpusoby: [(String, TimeInterval, XCUIGestureVelocity)]) {
        otevri(); let okno = app.frame.height
        var ted = klid(), dolu = true, spatne: [String] = [], n = 0, nedorazilo = 0
        XCTAssertFalse(ted.isEmpty, "ve výběru nejsou řádky")
        for (jak, drz, rychlost) in zpusoby {
            for y in [0.36, 0.52, 0.68, 0.82] as [CGFloat] {
                for x in [0.06, 0.16, 0.45, 0.7, 0.87] as [CGFloat] {
                    if let k = ted["Vrátit výchozí plochu"], k < okno { dolu = false }
                    if let k = ted["Přidat widget Hodiny, malý"], k > okno * 0.1 { dolu = true }
                    let cil = dolu ? max(0.14, y - 0.24) : min(0.95, y + 0.24)
                    var po: [String: CGFloat] = [:], d: CGFloat?, ok = false
                    while true {
                        let pred = dotyk
                        tah(x, y, cil, drz, rychlost); po = klid()
                        d = posun(ted, po); ok = !po.isEmpty && (d.map { dolu ? $0 < -25 : $0 > 25 } ?? true)
                        let ted2 = dotyk   // bez měření platí nejpřísnější výklad: tah dorazil
                        let dorazil = pred.count != 3 || ted2.count != 3 || (ted2[0] > pred[0] && ted2[2] == pred[2] && CGFloat(ted2[1]) > abs(cil - y) * okno * 0.6)
                        if ok || dorazil || nedorazilo >= 4 { break }
                        nedorazilo += 1; print("NEDORAZIL \(jak) x\(x) y\(y) před \(pred) po \(ted2)"); ted = klid()
                    }
                    n += 1
                    print("TAH \(n) \(jak) x\(x) y\(y) \(dolu ? "dolů" : "nahoru") \(d.map { String(Int($0)) } ?? "celá") \(ok ? "ok" : "NEPOSUNUL") dotyk \(dotyk)")
                    if !ok { spatne.append("\(jak) x\(x) y\(y) \(dolu ? "dolů" : "nahoru")") }
                    if !nadpis.exists { spatne.append("zavřelo se: \(jak) x\(x) y\(y)"); vyber() }
                    ted = nadpis.exists ? klid() : [:]
                }
            }
        }
        print("TAHY \(n - spatne.count)/\(n), nedorazilo \(nedorazilo)")
        XCTAssert(spatne.isEmpty, "neposunulo se \(spatne.count) z \(n): \(spatne.joined(separator: "; "))")
    }
    func test1Rychle() { tahy([("rychle", 0.02, .fast)]) }
    func test2Pomalu() { tahy([("pomalu", 0.05, .slow)]) }
    func test3PoPodrzeni() { tahy([("podržení", 0.35, .default)]) }
    func test4Zavreni() {
        otevri()
        tah(0.45, 0.8, 0.3, 0.02, .fast); _ = klid(); tah(0.45, 0.8, 0.3, 0.02, .fast); _ = klid()
        tah(0.45, 0.4, 0.6, 0.02, .default); _ = klid(); XCTAssert(nadpis.exists, "tah z rozjetého seznamu výběr zavřel")
        for _ in 0..<12 { if let y = klid()["Přidat widget Hodiny, malý"], y > app.frame.height * 0.15 { break }; tah(0.45, 0.45, 0.6, 0.02, .slow) }
        XCTAssert(nadpis.exists, "dojetí nahoru výběr zavřelo")
        for _ in 0..<3 where nadpis.exists { tah(0.45, 0.35, 0.95, 0.02, .fast); _ = nadpis.waitForNonExistence(timeout: 3) }
        XCTAssertFalse(nadpis.exists, "tah dolů z horní polohy výběr nezavřel")
    }
    func test5Klepnuti() {
        otevri(); let b = app.buttons["Přidat widget Hodiny, malý"].firstMatch; XCTAssert(b.waitForExistence(timeout: 10), "tlačítko není ve výběru")
        var f = b.frame; for _ in 0..<20 where f.isInfinite || f.isNull || f.isEmpty { Thread.sleep(forTimeInterval: 0.5); f = b.frame }   // na zahlceném stroji ještě nemá polohu
        guard !f.isInfinite, !f.isNull, !f.isEmpty else { return XCTFail("tlačítko nemá polohu") }
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).press(forDuration: 0.05)
        XCTAssert(nadpis.waitForNonExistence(timeout: 5), "klepnutí nepřidalo widget"); XCTAssert(app.buttons["Hodiny"].firstMatch.waitForExistence(timeout: 5), "widget není na ploše")
    }
    func test6Ikona() {
        otevri()
        for _ in 0..<5 {
            guard let s = try? app.snapshot() else { continue }
            var fronta: [XCUIElementSnapshot] = [s], cil: XCUIElementSnapshot?
            while let x = fronta.popLast() {
                if x.label.hasPrefix("Přidat "), !x.label.hasPrefix("Přidat widget"), x.label != "Přidat na plochu", (x.value as? String ?? "").isEmpty, x.frame.minY > app.frame.height * 0.25, x.frame.maxY < app.frame.height * 0.9 { cil = x }
                fronta += x.children
            }
            guard let c = cil else { tah(0.45, 0.8, 0.45, 0.05, .default); _ = klid(); continue }
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: c.frame.midX, dy: c.frame.midY)).press(forDuration: 0.05)
            let b = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value == %@", c.label, "už na ploše")).firstMatch
            XCTAssert(b.waitForExistence(timeout: 10), "ikona se neoznačila jako přidaná"); XCTAssert(nadpis.exists, "výběr se po přidání ikony zavřel")
            return
        }
        XCTFail("ve výběru není nic k přidání")
    }
    func test7Plus() {
        var nereaguje = 0, nedorazilo = 0
        for n in 1...10 {
            app.launchArguments = ["-ukazka", "plochadotyky"] + (ProcessInfo.processInfo.environment["KLID"] == nil ? ["-neklid"] : []); app.launch()
            let plus = app.buttons["Přidat na plochu"].firstMatch
            guard plus.waitForExistence(timeout: 25) else { XCTFail("plocha se neukázala"); continue }
            Thread.sleep(forTimeInterval: n % 2 == 0 ? 0.3 : 2)   // i hned po startu, než dojedou přechody
            let f = plus.frame, pred = dotyk
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).press(forDuration: 0.1)
            let ok = nadpis.waitForExistence(timeout: 8), po = dotyk
            let dorazil = pred.count != 3 || po.count != 3 || po[0] > pred[0]
            print("PLUS \(n) \(ok ? "ok" : dorazil ? "NEREAGUJE" : "nedorazilo") poloha \(f) před \(pred) po \(po)")
            if !ok { if dorazil { nereaguje += 1 } else { nedorazilo += 1 } }
        }
        print("PLUS CELKEM nereaguje \(nereaguje), nedorazilo \(nedorazilo) z 10")
        XCTAssertEqual(nereaguje, 0, "plus dostal klepnutí a výběr se neotevřel"); XCTAssertLessThan(nedorazilo, 5, "zkouška nic neřekla")
    }
}
