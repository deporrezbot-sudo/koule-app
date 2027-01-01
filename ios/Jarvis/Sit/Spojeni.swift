import Foundation

@MainActor
protocol Spojeni: AnyObject {
    func volej(_ metoda: String, _ cesta: String, _ telo: [String: Any]?) async throws -> Data
    func nahraj(_ cesta: String, _ data: Data, mime: String) async throws -> Data
    func stahni(_ cesta: String, do cil: URL) async throws
    func zive() -> AsyncStream<Data>
}

@MainActor
final class ServerSpojeni: Spojeni {
    let adresa: URL
    private let token: String
    private let sezeni: URLSession

    init(adresa: URL, token: String) {
        self.adresa = adresa
        self.token = token
        sezeni = URLSession(configuration: Self.nastaveni(), delegate: BezPresmerovani(), delegateQueue: nil)
    }
    private static func nastaveni() -> URLSessionConfiguration {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        return c
    }

    private func pozadavek(_ cesta: String, _ metoda: String = "GET") throws -> URLRequest {
        guard let u = URL(string: cesta, relativeTo: adresa), u.host == adresa.host else { throw Chyba.text("Špatná adresa.") }
        var r = URLRequest(url: u)
        r.httpMethod = metoda
        r.httpShouldHandleCookies = false
        r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return r
    }

    func volej(_ metoda: String, _ cesta: String, _ telo: [String: Any]?) async throws -> Data {
        var r = try pozadavek(cesta, metoda)
        if cesta == "api/velin/hokej/trenink" { r.timeoutInterval = 60 } else if cesta == "api/velin/hokej/navrh" { r.timeoutInterval = 115 } else if cesta == "api/prepis" { r.timeoutInterval = 150 } else if cesta.hasSuffix("/rozhodnuti") || cesta.hasSuffix("/" + Soukrome.predat) { r.timeoutInterval = 60 }
        if let telo {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: telo)
        }
        return try await Self.proved(sezeni, r)
    }
    func nahraj(_ cesta: String, _ data: Data, mime: String) async throws -> Data {
        var r = try pozadavek(cesta, "POST")
        r.timeoutInterval = 300
        r.setValue(mime, forHTTPHeaderField: "Content-Type")
        r.httpBody = data
        return try await Self.proved(sezeni, r)
    }
    func nahrajSoubor(_ cesta: String, _ soubor: URL, mime: String) async throws -> Data {
        var r = try pozadavek(cesta, "POST")
        r.timeoutInterval = 300
        r.setValue(mime, forHTTPHeaderField: "Content-Type")
        return try await Self.proved(sezeni, r, soubor)
    }
    func stahni(_ cesta: String, do cil: URL) async throws {
        var r = try pozadavek(cesta)
        r.timeoutInterval = 300
        let soubor: URL, o: URLResponse
        do { (soubor, o) = try await sezeni.download(for: r) } catch { throw Self.preloz(error) }
        defer { try? FileManager.default.removeItem(at: soubor) }
        if let h = o as? HTTPURLResponse, !(200..<300).contains(h.statusCode) { try Self.zkontroluj(o, (try? Data(contentsOf: soubor)) ?? Data(), "GET") }
        try? FileManager.default.removeItem(at: cil)
        try FileManager.default.moveItem(at: soubor, to: cil)
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: cil.path)
    }

    func zive() -> AsyncStream<Data> {
        AsyncStream { c in
            var u = URLComponents(url: adresa, resolvingAgainstBaseURL: false)!
            u.scheme = "wss"; u.path = "/ws"
            var r = URLRequest(url: u.url!)
            r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            let ws = sezeni.webSocketTask(with: r)
            ws.maximumMessageSize = 4 * 1024 * 1024
            ws.resume()
            let cteni = Task {
                while !Task.isCancelled {
                    guard let m = try? await ws.receive() else { break }
                    switch m {
                    case .string(let t): c.yield(Data(t.utf8))
                    case .data(let d): c.yield(d)
                    @unknown default: break
                    }
                }
                c.finish()
            }
            let ping = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 25_000_000_000)
                    if Task.isCancelled { break }
                    ws.sendPing { e in if e != nil { ws.cancel(with: .goingAway, reason: nil) } }
                }
            }
            c.onTermination = { _ in cteni.cancel(); ping.cancel(); ws.cancel(with: .goingAway, reason: nil) }
        }
    }

    static func prihlas(adresa: URL, kod: String, nazev: String, klicSchvalovani: String?, podpis: String? = nil) async throws -> String {
        var r = URLRequest(url: URL(string: "api/prihlaseni", relativeTo: adresa)!)
        r.httpMethod = "POST"
        r.httpShouldHandleCookies = false
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try JSONSerialization.data(withJSONObject: ["kod": kod, "nazev": nazev].merging(klicSchvalovani.map { ["klic_schvalovani": $0].merging(podpis.map { ["podpis_stavajici": $0] } ?? [:]) { a, _ in a } } ?? [:]) { a, _ in a })
        let s = URLSession(configuration: nastaveni(), delegate: BezPresmerovani(), delegateQueue: nil)
        defer { s.finishTasksAndInvalidate() }
        guard let t = J(data: try await proved(s, r)).s("token") else { throw Chyba.text("Server nevrátil přístup.") }
        return t
    }

    private static func proved(_ s: URLSession, _ r: URLRequest, _ soubor: URL? = nil) async throws -> Data {
        let d: Data, o: URLResponse
        do { if let soubor { (d, o) = try await s.upload(for: r, fromFile: soubor) } else { (d, o) = try await s.data(for: r) } } catch { throw preloz(error) }
        try zkontroluj(o, d, r.httpMethod ?? "GET")
        return d
    }
    private static func preloz(_ e: Error) -> Error {
        guard let u = e as? URLError else { return e is CancellationError ? e : Chyba.sit }
        switch u.code {
        case .cancelled: return CancellationError()
        case .notConnectedToInternet, .cannotFindHost, .dnsLookupFailed, .cannotConnectToHost, .dataNotAllowed, .internationalRoamingOff,
             .secureConnectionFailed, .serverCertificateUntrusted: return Chyba.neodeslo
        default: return Chyba.sit
        }
    }
    private static func zkontroluj(_ o: URLResponse, _ d: Data, _ metoda: String) throws {
        guard let h = o as? HTTPURLResponse else { throw Chyba.sit }
        guard !(200..<300).contains(h.statusCode) else { return }
        throw Chyba.ze(kod: h.statusCode, telo: d, cteni: metoda == "GET")
    }
}

private final class BezPresmerovani: NSObject, URLSessionTaskDelegate {
    func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
