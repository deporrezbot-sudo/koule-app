import Foundation

@MainActor
final class TailnetApi: KancelarApi {
    let adresa: URL
    private let token: String
    private let sezeni: URLSession

    init(adresa: URL, token: String) {
        self.adresa = adresa
        self.token = token
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        sezeni = URLSession(configuration: c)
    }

    private static let prihlasovaci: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        return URLSession(configuration: c)
    }()

    static func prihlas(adresa: URL, kod: String, nazev: String) async throws -> String {
        var r = URLRequest(url: URL(string: "api/prihlaseni", relativeTo: adresa)!)
        r.httpShouldHandleCookies = false
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try JSONSerialization.data(withJSONObject: ["kod": kod, "nazev": nazev])
        let (d, o) = try await Self.prihlasovaci.data(for: r)
        try Self.zkontroluj(o, d)
        guard let j = try JSONSerialization.jsonObject(with: d) as? [String: Any], let t = j["token"] as? String else {
            throw Chyba.text("Kancelář nevrátila přístup.")
        }
        return t
    }

    enum Chyba: LocalizedError {
        case text(String), odhlaseno, moc(String?), konflikt(String?, String?), sit, zastaven(stoji: Bool)
        var errorDescription: String? {
            switch self {
            case .text(let t): return t
            case .odhlaseno: return "Telefon je odhlášený – přihlas se znovu kódem z Kanceláře."
            case .moc(let t): return t ?? "Kancelář chce chvíli klid – zkus to za moment."
            case .konflikt(let t, _): return t ?? "Už vyřízeno."
            case .sit: return "Kancelář není dostupná – je zapnutý Tailscale?"
            case .zastaven(let stoji): return stoji ? "Jarvis stojí (limit účtu nebo restart) – zpráva na něj počká v Kanceláři." : "Jarvis je zastavený – zpráva na něj čeká v Kanceláři."
            }
        }
    }

    static func zkontroluj(_ o: URLResponse, _ d: Data) throws {
        guard let h = o as? HTTPURLResponse, !(200..<300).contains(h.statusCode) else { return }
        let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any]
        let veta = j?["chyba"] as? String
        let duvod = j?["duvod"] as? String
        switch h.statusCode {
        case 401 where j == nil || (j?["prihlaseni"] as? Bool) == true || duvod == "prihlaseni": throw Chyba.odhlaseno
        case 429: throw Chyba.moc(veta)
        case 502, 503, 504: throw Chyba.sit
        case 409: throw Chyba.konflikt(veta, duvod)
        default: throw Chyba.text(veta ?? "Kancelář odpověděla chybou \(h.statusCode).")
        }
    }

    private func pozadavek(_ cesta: String, _ telo: [String: Any]? = nil) async throws -> Any {
        guard let url = URL(string: cesta, relativeTo: adresa) else { throw Chyba.text("Špatná adresa.") }
        var r = URLRequest(url: url)
        r.httpShouldHandleCookies = false
        r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let telo {
            r.httpMethod = "POST"
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: telo)
        }
        let d: Data, o: URLResponse
        do { (d, o) = try await sezeni.data(for: r) }
        catch { throw Chyba.sit }
        try Self.zkontroluj(o, d)
        return d.isEmpty ? [:] : try JSONSerialization.jsonObject(with: d)
    }

    struct Zprava { var id: String; var odUzivatele: Bool; var zpravaId: String?; var text: String; var proUzivatele: Bool; var otazka: Bool; var odpovedNa: String? = nil }
    private(set) var pracuje = false
    private(set) var piseUzivateli: Bool?
    private(set) var jarvisStav: String?
    private(set) var jarvisTed: String?
    private(set) var tahKonec: String?
    private(set) var znaOdpovedNa = false
    private(set) var tahKonecNa: String?
    private(set) var tahKonecNaZnam = false

    func zpravy() async throws -> [Zprava] {
        let j = try await pozadavek("api/jarvis/zpravy?pocet=200&vse=1")
        let d = j as? [String: Any]
        pracuje = (d?["pracuje"] as? Bool) ?? false
        piseUzivateli = d?[Soukrome.klicPise] as? Bool
        jarvisTed = d?["stav"] as? String
        tahKonec = d?["tah_konec"] as? String
        tahKonecNaZnam = d?.keys.contains("tah_konec_na") ?? false
        tahKonecNa = d?["tah_konec_na"].flatMap { $0 is NSNull ? nil : "\($0)" }
        let pole = (d?["zpravy"] as? [[String: Any]]) ?? []
        znaOdpovedNa = pole.contains { $0["odpoved_na"] != nil }
        return pole.map { z in
            let od = ((z["od"] as? String) ?? "").lowercased()
            return Zprava(id: z["id"].map { "\($0)" } ?? "", odUzivatele: od == Soukrome.uzivatel,
                          zpravaId: z["zprava_id"].map { "\($0)" }, text: (z["text"] as? String) ?? "",
                          proUzivatele: (z[Soukrome.klicPro] as? Bool) ?? true, otazka: z["otazka"] != nil,
                          odpovedNa: z["odpoved_na"].flatMap { $0 is NSNull ? nil : "\($0)" })
        }
    }

    struct StavOdpovedi { var dorucena: Bool; var texty: [String]; var dalsi: Bool; var cizi: Bool; var id: String = ""; var moje: Set<String> = []; var pozdejsi: Set<String> = [] }

    func odpovedNa(_ zid: String) async throws -> StavOdpovedi? {
        let vse = try await zpravy()
        guard let i = vse.lastIndex(where: { $0.odUzivatele && $0.zpravaId == zid }) else { return nil }
        var texty: [String] = []
        var dalsi = false
        var cizi = false
        let mojeId = vse[i].id
        if znaOdpovedNa || tahKonecNaZnam {
            var videlMoje = false
            var moje: Set<String> = [mojeId]
            var pozdejsi: Set<String> = []
            for z in vse[(i + 1)...] where z.odUzivatele {
                if !z.otazka || !pozdejsi.isEmpty { pozdejsi.insert(z.id) } else { moje.insert(z.id) }
            }
            for z in vse[(i + 1)...] where !z.odUzivatele {
                if let na = z.odpovedNa {
                    if moje.contains(na) { if !z.text.isEmpty { texty.append(z.text) }; videlMoje = true }
                    else if videlMoje { dalsi = true }
                } else if !z.proUzivatele {
                    if videlMoje { dalsi = true } else { cizi = true }
                }
            }
            return StavOdpovedi(dorucena: !mojeId.hasPrefix("c"), texty: texty, dalsi: dalsi, cizi: cizi, id: mojeId, moje: moje, pozdejsi: pozdejsi)
        }
        for z in vse[(i + 1)...] {
            if z.odUzivatele && !z.otazka { dalsi = true; break }
            if z.odUzivatele { continue }
            if !z.proUzivatele { if !texty.isEmpty { dalsi = true; break } else { cizi = true; continue } }
            if !z.text.isEmpty { texty.append(z.text) }
        }
        return StavOdpovedi(dorucena: !mojeId.hasPrefix("c"), texty: texty, dalsi: dalsi, cizi: cizi, id: mojeId, moje: [mojeId])
    }

    func zeptejSe(_ text: String) async throws -> String {
        let j: Any
        do { j = try await pozadavek("api/jarvis/zprava", ["text": String(text.prefix(8000))]) }
        catch Chyba.sit { throw Chyba.text("Nevím, jestli zpráva došla – mrkni do Kanceláře, než ji pošleš znovu.") }
        let d = j as? [String: Any]
        guard let zid = d?["id"].map({ "\($0)" }) else { throw Chyba.text("Kancelář zprávu nepřijala.") }
        if (d?["bezi"] as? Bool) == false {
            return "Jarvis teď neběží. Zpráva na něj čeká v Kanceláři."
        }
        let konec = Date().addingTimeInterval(15 * 60)
        var videlPracovat = false
        var videlPsat = false
        var klid = 0
        var stoji = 0
        var nenalezeno = 0
        var posledni: [String] = [] // naposledy viděné texty odpovědi (pro konec čekání)
        var videlStat = false
        var celaPredStatem = false
        var doruceno = false
        var konecPocet = 0
        var stejnyKonec = 0
        var posledniKlic = ""
        while Date() < konec {
            try await Task.sleep(nanoseconds: 2_000_000_000)
            do {
                guard let st = try await odpovedNa(zid) else {
                    nenalezeno += 1
                    if nenalezeno >= 15 {
                        if !posledni.isEmpty { return posledni.joined(separator: "\n\n") + "\n\n(Zbytek najdeš v Kanceláři.)" }
                        throw Chyba.text("Odpověď najdeš v Kanceláři – v telefonu ji teď nevidím.")
                    }
                    continue
                }
                nenalezeno = 0
                if st.dorucena && !st.texty.isEmpty { posledni = st.texty }
                let staty = jarvisTed == "stoji" || jarvisTed == "zastaven"
                if st.dorucena { doruceno = true }
                if staty {
                    stoji += 1
                    if st.dorucena && !videlStat && !pracuje { videlStat = true; celaPredStatem = st.dalsi }
                } else { stoji = 0 }
                let pozn = "\n\n(Jarvis se mezitím zastavil nebo restartoval – zbytek možná chybí, mrkni do Kanceláře.)"
                if stoji >= (jarvisTed == "stoji" ? 15 : 3) {
                    let cela = videlStat ? celaPredStatem : st.dalsi
                    if st.dorucena && !st.texty.isEmpty { return st.texty.joined(separator: "\n\n") + (cela ? "" : pozn) }
                    if st.dorucena { throw Chyba.text("Jarvis se uprostřed práce zastavil – mrkni do Kanceláře.") }
                    throw Chyba.zastaven(stoji: jarvisTed == "stoji")
                }
                guard st.dorucena, stoji == 0 else { continue }
                if pracuje { videlPracovat = true; klid = 0 } else { klid += 1 }
                let maText = !st.texty.isEmpty
                if tahKonecNaZnam {
                    if maText && st.dalsi { return st.texty.joined(separator: "\n\n") }
                    let text = st.texty.joined(separator: "\n\n")
                    let klic = "\(tahKonec ?? "-")|\(tahKonecNa ?? "-")"
                    if klic == posledniKlic { stejnyKonec += 1 } else { stejnyKonec = 0; posledniKlic = klic }
                    if piseUzivateli != true, let k = tahKonec, let na = tahKonecNa, st.moje.contains(na) {
                        if k != "ok" || !pracuje { konecPocet += 1 } else { konecPocet = 0 }
                        if konecPocet >= 2 || stejnyKonec >= 15 {
                            if k == "ok" { return maText ? text : "Hotovo – Jarvis to udělal bez odpovědi textem." }
                            let proc = k == "preruseno" ? "Jarvis byl přerušen" : "Jarvisovi tah spadl"
                            if maText { return text + "\n\n(\(proc) – zbytek možná chybí, mrkni do Kanceláře.)" }
                            throw Chyba.text("\(proc) – mrkni do Kanceláře.")
                        }
                    } else {
                        konecPocet = 0
                        if piseUzivateli != true, tahKonec != nil, let na = tahKonecNa, !st.moje.contains(na), !pracuje, klid >= 3 {
                            if st.pozdejsi.contains(na) {
                                return maText ? text : "Jarvis odpověděl až na další zprávu – mrkni do Kanceláře."
                            }
                            if videlStat {
                                if maText { return text + pozn }
                                throw Chyba.text("Jarvis se uprostřed práce restartoval – mrkni do Kanceláře.")
                            }
                        }
                    }
                    continue
                }
                if piseUzivateli == true { videlPsat = true }
                let hotovo: Bool
                if let p = piseUzivateli {
                    hotovo = !p && (videlPsat || maText || videlStat) && ((maText && (st.dalsi || klid >= 2)) || (!maText && (st.dalsi || klid >= 3)))
                } else {
                    hotovo = (maText && (st.dalsi || klid >= 2)) || (!maText && (videlPracovat || videlStat) && klid >= (st.cizi && !videlStat ? 60 : 3))
                }
                let hotovoPoPadu = videlStat && !celaPredStatem && st.dalsi
                if hotovo || hotovoPoPadu {
                    if videlStat && !celaPredStatem {
                        if maText { return st.texty.joined(separator: "\n\n") + pozn }
                        throw Chyba.text("Jarvis se uprostřed práce restartoval – mrkni do Kanceláře.")
                    }
                    return maText ? st.texty.joined(separator: "\n\n") : "Hotovo – Jarvis to udělal bez odpovědi textem."
                }
            } catch Chyba.odhlaseno { throw Chyba.odhlaseno }
            catch Chyba.moc(_) { try await Task.sleep(nanoseconds: 5_000_000_000) }
            catch Chyba.sit { /* výpadek sítě – zkusíme znovu */ }
            catch is CancellationError { throw CancellationError() }
            catch { throw error }
        }
        if !posledni.isEmpty { return posledni.joined(separator: "\n\n") + ((pracuje || stoji > 0 || videlStat) ? "\n\n(Jarvis ještě nedokončil – zbytek najdeš v Kanceláři.)" : "") }
        if !doruceno { throw Chyba.text("Jarvis je zaneprázdněný – zpráva na něj čeká v Kanceláři.") }
        throw Chyba.text("Jarvis na tom ještě pracuje – odpověď najdeš v Kanceláři.")
    }

    func otazky() async throws -> [Otazka] {
        let j = try await pozadavek("api/prehled")
        jarvisStav = ((j as? [String: Any])?["jarvis"] as? [String: Any])?["stav"] as? String
        let pole = ((j as? [String: Any])?["otazky"] as? [[String: Any]]) ?? []
        return pole.compactMap { o in
            guard let id = (o["id"] as? Int) ?? Int("\(o["id"] ?? "")"), let text = o["text"] as? String else { return nil }
            var m = (o["moznosti"] as? [String]) ?? []
            if m.isEmpty, let s = o["moznosti"] as? String { m = s.split(separator: "|").map { String($0) } }
            return Otazka(id: id, agent: (o["agent"] as? String) ?? "", text: text, moznosti: m, cas: o["cas"] as? String,
                          kredity: o["kredity"] as? Int, jen_v_okne: o["jen_v_okne"] as? Bool)
        }
    }

    func odhlas() async {
        _ = try? await pozadavek("api/odhlaseni", [:])
    }

    func ukazky() async throws -> [UkazkaSouboru] {
        let j = try await pozadavek("api/ukazky")
        let pole = ((j as? [String: Any])?["ukazky"] as? [[String: Any]]) ?? []
        return pole.compactMap { u in
            guard let id = u["id"].map({ "\($0)" }), let mime = u["mime"] as? String else { return nil }
            return UkazkaSouboru(id: id, agent: (u["agent"] as? String) ?? "", nazev: (u["nazev"] as? String) ?? "ukázka",
                                 mime: mime, popis: (u["popis"] as? String) ?? "", cas: u["cas"] as? String)
        }.filter { $0.druh != "jine" }
    }

    func stahni(_ u: UkazkaSouboru) async throws -> URL {
        let cil = FileManager.default.temporaryDirectory.appendingPathComponent("ukazka-\(adresa.host ?? "")-\(u.id).\(u.pripona)")
        if FileManager.default.fileExists(atPath: cil.path) { return cil }
        guard let url = URL(string: "api/ukazky/\(u.id)", relativeTo: adresa) else { throw Chyba.text("Špatná adresa.") }
        var r = URLRequest(url: url)
        r.timeoutInterval = 300
        r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (soubor, o) = try await sezeni.download(for: r)
        try Self.zkontroluj(o, (try? Data(contentsOf: soubor)) ?? Data())
        try? FileManager.default.removeItem(at: cil)
        try FileManager.default.moveItem(at: soubor, to: cil)
        try? (cil as NSURL).setResourceValue(URLFileProtection.complete, forKey: .fileProtectionKey)
        return cil
    }

    func odpovez(_ otazka: Otazka, _ odpoved: String) async throws {
        do { _ = try await pozadavek("api/otazky/\(otazka.id)/odpoved", ["text": odpoved]) }
        catch Chyba.konflikt(_, let duvod) where duvod == "zodpovezeno" { /* už zodpovězená – pro nás hotovo */ }
    }
}
