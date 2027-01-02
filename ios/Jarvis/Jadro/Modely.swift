import Foundation

struct J {
    let d: [String: Any]
    init(_ a: Any?) { d = (a as? [String: Any]) ?? [:] }
    init(data: Data) { self.init(try? JSONSerialization.jsonObject(with: data)) }
    func ma(_ k: String) -> Bool { d[k] != nil && !(d[k] is NSNull) }
    func s(_ k: String) -> String? {
        switch d[k] {
        case let t as String: return t.isEmpty ? nil : t
        case let n as NSNumber: return n.stringValue
        default: return nil
        }
    }
    func i(_ k: String) -> Int? { (d[k] as? NSNumber)?.intValue ?? (d[k] as? String).flatMap { Int($0) } }
    func b(_ k: String) -> Bool? { (d[k] as? NSNumber)?.boolValue }
    func cislo(_ k: String) -> Double? { (d[k] as? NSNumber)?.doubleValue }
    func cas(_ k: String) -> Date? { s(k).flatMap(Cas.cti) }
    func o(_ k: String) -> J { J(d[k]) }
    func pole(_ k: String) -> [J] { (d[k] as? [Any] ?? []).map { J($0) } }
    func texty(_ k: String) -> [String] {
        if let p = d[k] as? [Any] { return p.compactMap { ($0 as? String) ?? ($0 as? NSNumber)?.stringValue } }
        return (d[k] as? String)?.split(separator: "|").map(String.init) ?? []
    }
}

struct Telefon: Identifiable, Equatable {
    static let predpona = "jarvis-telefon-v1|"
    var id: String, nazev: String, cas: Date?, schvaluje: Bool, ceka: Bool, kPodpisu: String?
    init?(_ j: J) {
        guard let i = j.s("id") else { return nil }
        id = i; nazev = j.s("nazev") ?? "Telefon"; cas = j.cas("cas"); schvaluje = j.b("schvaluje_kredity") ?? false; ceka = j.b("ceka_na_potvrzeni") ?? false
        kPodpisu = j.s("k_podpisu").flatMap { Self.jeVeta($0) ? $0 : nil }
    }
    static func jeVeta(_ t: String) -> Bool {
        guard t.hasPrefix(predpona) else { return false }
        let h = t.dropFirst(predpona.count).utf8
        return h.count == 64 && h.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
    static func kod(_ veta: String) -> String { let h = Array(veta.dropFirst(predpona.count).prefix(12).uppercased()); return stride(from: 0, to: h.count, by: 4).map { String(h[$0..<min($0 + 4, h.count)]) }.joined(separator: " ") }
    var kod: String? { kPodpisu.map(Self.kod) }
}

struct Obnova: Equatable {
    var id: String, zarizeni: String?, nazev: String, konec: Date?, kPodpisu: String?
    init?(_ j: J) {
        guard let i = j.s("id") else { return nil }
        id = i; zarizeni = j.s("zarizeni"); nazev = j.s("nazev") ?? "jiný telefon"; konec = j.cas("konec")
        let v = "jarvis-obnova-zrusit-v1|\(i)|\(j.s("spusteno") ?? "")"
        kPodpisu = Int(i) != nil && j.cas("spusteno") != nil && j.s("k_podpisu") == v ? v : nil
    }
}

enum StavKarty: String, Codable {
    case ok, pozor, chyba, nevim
    init(_ t: String?) { self = StavKarty(rawValue: (t ?? "").lowercased()) ?? .nevim }
    var zavaznost: Int { switch self { case .chyba: return 3; case .pozor: return 2; case .nevim: return 1; case .ok: return 0 } }
    var slovo: String { switch self { case .ok: return "V pořádku"; case .pozor: return "Pozor"; case .chyba: return "Chyba"; case .nevim: return "Nevím" } }
}

struct Domena: Identifiable, Equatable {
    var id: String, nazev: String, stav: StavKarty, duvod: String
    var dataZ: Date?, platnost: Int?, ztisenoDo: Date?, odkaz: String?
    init(_ j: J) {
        id = j.s("id") ?? ""; nazev = j.s("nazev") ?? id; stav = StavKarty(j.s("stav")); duvod = j.s("duvod") ?? ""
        dataZ = j.cas("data_z"); platnost = j.i("platnost_s"); ztisenoDo = j.cas("ztiseno_do"); odkaz = j.s("odkaz")
    }
    func ztisena(_ ted: Date) -> Bool { ztisenoDo.map { $0 > ted } ?? false }
    func skutecny(_ ted: Date) -> StavKarty {
        guard let dataZ else { return stav == .ok ? .nevim : stav }
        if ted.timeIntervalSince(dataZ) > Double(platnost ?? 900) { return .nevim }
        return stav
    }
}

struct Zdravi: Equatable {
    var domeny: [Domena] = [], pcSpi = false, dataZ: Date?
    var nehlidane: [String]?
    init() {}
    init(_ j: J) { domeny = j.pole("domeny").enumerated().map { i, x in
            var d = Domena(x)
            if d.id.isEmpty { d.id = "neznama-\(i)"; d.nazev = x.s("nazev") ?? "Neznámá oblast"; d.stav = .nevim }
            return d
        }
        nehlidane = j.ma("nehlidane") ? j.texty("nehlidane") : nil
        pcSpi = j.b("pc_spi") ?? false; dataZ = j.cas("data_z") }
    func klidne(_ s: Zdravi?) -> Zdravi {
        guard let s else { return self }
        var n = self
        if Cas.blizko(dataZ, s.dataZ) { n.dataZ = s.dataZ }
        for i in n.domeny.indices { if let d = s.domeny.first(where: { $0.id == n.domeny[i].id }), Cas.blizko(d.dataZ, n.domeny[i].dataZ) { n.domeny[i].dataZ = d.dataZ } }
        return n
    }
}

struct Otazka: Identifiable, Equatable {
    var id: Int, agent: String, text: String, moznosti: [String], cas: Date?, kredity: Double?, ucel: String?, vOkne: Bool, platiDo: Date?, oKreditech: Bool, kPodpisu: String?, proAgenta: String?, vystupId: String?, cekaNaTelefon: Date?, zkouska: Bool, oVideu: Bool
    init?(_ j: J) {
        guard let i = j.i("id"), let t = j.s("text") else { return nil }
        id = i; text = t; agent = j.s("agent") ?? ""; moznosti = j.texty("moznosti"); cas = j.cas("cas"); kredity = (j.d["kredity"] as? NSNumber)?.doubleValue ?? j.s("kredity").flatMap(Double.init); ucel = j.s("ucel")
        if let k = kredity, !(k.isFinite && k >= 0 && k < 1_000_000) { kredity = nil }
        proAgenta = j.s("pro_agenta").flatMap { $0.isEmpty ? nil : $0 }
        platiDo = j.cas("plati_do"); vystupId = j.s("vystup_id")
        oKreditech = j.ma("kredity")
        oVideu = vystupId != nil && !oKreditech && (j.b("video") ?? (moznosti.count == 1 && moznosti[0].lowercased().hasPrefix("schválit") && text.hasPrefix("Schválit video")))
        cekaNaTelefon = j.cas("ceka_na_telefon"); zkouska = j.b("zkouska") ?? false
        vOkne = (j.b("jen_v_okne") ?? false) || oKreditech
        kPodpisu = nil
        if let v = j.s("k_podpisu"), let k = kredity, k > 0 || (k == 0 && zkouska), let u = ucel, !u.isEmpty, platiDo != nil {
            let c = v.components(separatedBy: "|")
            if c.count == 5, c[0] == "jarvis-kredity-v1", Int(c[1]) == i, Double(c[2]) == k, c[3] == j.s("plati_do"), !c[4].isEmpty { kPodpisu = v }
        }
    }
    func jdeVyridit(_ ted: Date) -> Bool { oKreditech ? kPodpisu != nil && !vyprsela(ted) : !vOkne }
    func vyprsela(_ ted: Date) -> Bool { platiDo.map { $0 <= ted } ?? false }
    func teloSchvaleni(podpis: String) -> [String: Any]? {
        guard kPodpisu != nil, let k = kredity, !podpis.isEmpty else { return nil }
        return ["text": "Jo", "schvaleno": true, "kredity": k, "podpis": podpis]
    }
    static func zamitnuti(_ poznamka: String) -> String {
        let p = poznamka.trimmingCharacters(in: .whitespacesAndNewlines)
        return p.isEmpty ? "Ne" : "Ne. " + p
    }
    var castka: String? {
        kredity.map { $0 == $0.rounded() ? Cesky.pocet(Int($0), "kredit", "kredity", "kreditů") : "\($0)".replacingOccurrences(of: ".", with: ",") + " kreditu" }
    }
}

struct Agent: Identifiable, Equatable {
    var jmeno: String, stav: String, dela: String, cekaNa: String?
    var spi: Bool?, pracuje: Bool?, zmenen: Date?
    var id: String { jmeno }
    init?(_ j: J) {
        guard let n = j.s("jmeno") ?? j.s("id") else { return nil }
        jmeno = n; stav = j.s("stav") ?? ""; dela = j.s("dela") ?? ""; cekaNa = j.s("ceka_na")
        spi = j.b("spi"); pracuje = j.b("pracuje"); zmenen = j.cas("zmenen")
    }
    var slovo: String {
        switch stav {
        case "pracuje": return "pracuje"
        case "ceka": return "čeká"
        case "potrebuje_te": return "potřebuje tě"
        case "stoji": return "stojí"
        case "zastaven": return "zastavený"
        default: return stav.isEmpty ? "neznámý stav" : stav
        }
    }
    var poradi: Int { ["potrebuje_te": 0, "stoji": 1, "pracuje": 2, "ceka": 3, "zastaven": 4][stav] ?? 5 }
}

struct Ukol: Identifiable, Equatable {
    var id: Int, text: String, agent: String, stav: String, procent: Int?, odhad: Date?, cekaNa: String?
    private var naCo: Bool
    init?(_ j: J) {
        guard let i = j.i("id") ?? j.i("cislo") else { return nil }
        id = i; text = j.s("text") ?? j.s("co") ?? j.s("nazev") ?? ""; agent = j.s("agent") ?? j.s("pro") ?? j.s("kdo") ?? ""
        stav = j.s("stav").flatMap { $0.hasPrefix("hotov") || $0.hasPrefix("zrus") ? $0 : nil } ?? j.s("ted") ?? j.s("stav") ?? ""; procent = j.i("procent"); odhad = j.cas("hotovo_v") ?? j.cas("odhad"); cekaNa = j.s("ceka_na") ?? j.s("proc"); naCo = j.s("ceka_na") != nil
    }
    var proc: String? { cekaNa.map { (naCo ? "čeká na: " : $0.hasPrefix("na ") ? "čeká " : "") + $0 } }
    var zruseny: Bool { stav.hasPrefix("zrus") }
    var hotovy: Bool { stav.hasPrefix("hotov") || zruseny }
}

struct Prubeh: Identifiable, Equatable {
    var id: String, popis: String, stav: String, od: Date?, konec: Date?, stojiOd: Date?, druh: String?, hotovo: Double?, celkem: Double?, jednotka: String, procent: Int?, zbyva: Double?, duvod: String?
    init?(_ j: J) {
        guard let i = j.s("id") else { return nil }
        id = i; popis = j.s("popis") ?? "Příkaz bez popisu"; stav = j.s("stav") ?? ""; od = j.cas("od"); konec = j.cas("konec"); stojiOd = j.cas("stoji_od"); druh = j.s("druh")
        hotovo = j.cislo("hotovo"); celkem = j.cislo("celkem"); jednotka = j.s("jednotka") ?? ""; zbyva = j.cislo("zbyva_s"); duvod = j.s("duvod")
        procent = j.cislo("procent").map { Int(min(100, max(0, $0))) }
    }
    var bezi: Bool { stav == "bezi" || stav == "stoji" }
    var pruh: Double? { bezi ? procent.map { Double($0) / 100 } : nil }
    var karta: StavKarty? { switch stav { case "stoji": return .pozor; case "hotovo": return .ok; case "chyba": return .chyba; default: return nil } }
    var slovo: String {
        switch stav {
        case "bezi": return procent.map { "\($0) %" } ?? "běží"
        case "stoji": return procent.map { "\($0) %" } ?? "stojí"
        case "fronta": return "ve frontě"
        default: return stav.isEmpty ? "neznámý stav" : stav
        }
    }
    func udaje(_ ted: Date) -> [String] {
        func doba(_ a: Date?, _ b: Date?, _ pred: String) -> String? { a.map { pred + " " + Self.hodinyMinuty((b ?? ted).timeIntervalSince($0)) } }
        switch stav {
        case "bezi": return [druh, kolik, zbyvaText, doba(od, nil, "běží")].compactMap { $0 }
        case "stoji": return [kolik, doba(stojiOd, nil, "nic se neděje"), doba(od, nil, "běží")].compactMap { $0 }
        case "fronta": return ["čeká, až doběhne jiná těžká práce"]
        case "hotovo": return [doba(od, konec, "trvalo")].compactMap { $0 }
        case "chyba": return [duvod, doba(od, konec, duvod == nil ? "skončilo chybou, běželo" : "běželo")].compactMap { $0 }
        default: return [duvod, doba(od, konec, "běželo")].compactMap { $0 }
        }
    }
    var kolik: String? {
        guard let h = hotovo, h.isFinite, h >= 0, h < 1e18, jednotka != "%" else { return nil }
        let c = celkem.flatMap { $0.isFinite && $0 > 0 && $0 < 1e18 ? $0 : nil }
        func slozit(_ f: (Double) -> String, _ j: String) -> String { f(h) + (c.map { " z " + f($0) } ?? "") + (j.isEmpty ? "" : " " + j) }
        func cislo(_ x: Double, _ desetin: Bool) -> String { desetin && x != x.rounded() ? String(format: "%.1f", x).replacingOccurrences(of: ".", with: ",").replacingOccurrences(of: ",0", with: "") : "\(Int(x.rounded(.down)))" }
        if jednotka == "s" { return slozit({ "\(Int($0) / 60):" + String(format: "%02d", Int($0) % 60) }, "") }
        guard jednotka == "B" else { return slozit({ cislo($0, true) }, jednotka) }
        func bajty(_ x: Double) -> (String, String) {
            let (d, j) = x >= 1e9 ? (1e9, "GB") : x >= 1e6 ? (1e6, "MB") : (1e3, "kB")
            return (cislo(x / d, (c ?? x) / d < 10), j)
        }
        let ma = bajty(h)
        guard let c else { return ma.0 + " " + ma.1 }
        let z = bajty(c)
        if c < 1000 { return "\(Int(h)) z \(Int(c)) B" }
        if h < 1000 { return "0 z " + z.0 + " " + z.1 }
        return ma.0 + (ma.1 == z.1 ? "" : " " + ma.1) + " z " + z.0 + " " + z.1
    }
    static func dalsi(_ s: [Prubeh]) -> (text: String, chyba: Bool) {
        let n = s.filter { $0.stav == "chyba" }.count
        return ("a další \(s.count)" + (n > 0 ? ", z toho " + Cesky.pocet(n, "chyba", "chyby", "chyb") : ""), n > 0)
    }
    static func hodinyMinuty(_ s: Double) -> String {
        guard s >= 60, s < 1e8 else { return "méně než minutu" }
        let m = Int(s / 60)
        return [m >= 60 ? "\(m / 60) h" : nil, m % 60 > 0 ? "\(m % 60) min" : nil].compactMap { $0 }.joined(separator: " ")
    }
    private var zbyvaText: String? {
        guard let z = zbyva, z.isFinite, z >= 0, z < 1e7 else { return nil }
        let m = Int((z / 60).rounded())
        if m < 1 { return "zbývá méně než minuta" }
        if m < 10 { return "zbývá asi \(m) min" }
        let k = m < 60 ? (m + 2) / 5 * 5 : (m + 5) / 10 * 10
        return "zbývá asi " + (k < 60 ? "\(k) min" : "\(k / 60) h" + (k % 60 > 0 ? " \(k % 60) min" : ""))
    }
}

struct OdpovedPokynu: Codable, Equatable {
    var pokyn: Int, klic: String, text: String, hotovo: Bool, cas: Date?
    var stav: StavZpravy = .odeslano
    func cerstva(_ ted: Date) -> Bool { stav != .odeslano || (cas.map { ted.timeIntervalSince($0) < 600 } ?? false) }
    static func vse(_ p: Pokyn, _ poslane: [OdpovedPokynu], _ fronta: [KOdeslani]) -> [OdpovedPokynu] {
        var klice = Set(p.odpovedi.map(\.klic)), ven = p.odpovedi
        let ceka = fronta.filter { $0.pokyn == p.id }.map { OdpovedPokynu(pokyn: p.id, klic: $0.klic, text: $0.hotovo == true && $0.text == KOdeslani.udelano ? "" : $0.text, hotovo: $0.hotovo ?? false, cas: $0.cas, stav: $0.stav) }
        for o in ceka + poslane.filter({ $0.pokyn == p.id }) where klice.insert(o.klic).inserted { ven.append(o) }
        return ven.enumerated().sorted { ($0.element.cas ?? .distantPast, $0.offset) < ($1.element.cas ?? .distantPast, $1.offset) }.map(\.element)
    }
    static func uklid(_ poslane: [OdpovedPokynu], _ pokyny: [Pokyn]) -> [OdpovedPokynu] {
        poslane.filter { o in pokyny.first { $0.id == o.pokyn }.map { p in !p.odpovedi.contains { $0.klic == o.klic } } ?? false }
    }
}

struct Pokyn: Identifiable, Equatable {
    struct Cast: Equatable { let id: String?; let text: String; let cas: Date?; let prilohy: Bool }
    struct Prace: Equatable { var text: String, pro: String, procent: Int?, proc: String?, hotovy: Bool }
    var id: Int, nazev: String, cas: Date?, stav: String, cekaOd: Date?, kdy: Date?, pripomenuto: Int, cekaNa: String?, kdo: [String], procent: Int?
    var zpravy: [Cast], odpoved: String?, odpovedCas: Date?, ukoly: [Prace]
    var odpovedi: [OdpovedPokynu]
    private var po: Bool
    init?(_ j: J) {
        guard let i = j.i("id") else { return nil }
        odpovedi = j.pole("odpovedi").map { OdpovedPokynu(pokyn: i, klic: $0.s("klic") ?? "", text: $0.s("text") ?? "", hotovo: $0.b("hotovo") ?? false, cas: $0.cas("cas")) }
        id = i; cas = j.cas("cas"); stav = j.s("stav") ?? ""; cekaOd = j.cas("ceka_od"); kdy = j.cas("kdy"); pripomenuto = j.i("pripomenuto") ?? 0
        cekaNa = j.s("ceka_na"); kdo = j.texty("kdo"); procent = j.i("procent"); odpoved = j.s("odpoved"); odpovedCas = j.cas("odpoved_cas"); po = j.b("po") ?? false
        zpravy = j.pole("zpravy").map { Cast(id: $0.s("id"), text: $0.s("text") ?? "", cas: $0.cas("cas"), prilohy: $0.b("prilohy") ?? false) }
        ukoly = j.pole("ukoly").map { Prace(text: $0.s("text") ?? "", pro: $0.s("pro") ?? "", procent: $0.i("procent"), proc: $0.s("proc"), hotovy: $0.s("ted") == "hotovo") }
        nazev = j.s("nazev") ?? zpravy.first { !$0.text.isEmpty }?.text ?? "Pokyn č. \(i)"
    }
    var bezOdpovedi: Bool { ["ceka", "vzato"].contains(stav) }
    var vyrizeny: Bool { ["odpovezeno", "hotovo"].contains(stav) }
    static func najdi(_ c: Cast, v zpravy: [Zprava], presne: Bool = false) -> String? {
        func cisty(_ t: String) -> String { String(t.replacingOccurrences(of: #"^\s*(\[[^\]]*\]\s*)+"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)) }
        func cislo(_ z: Zprava) -> Bool { c.id != nil && (z.id == c.id || z.zpravaId == c.id) }
        func rozdil(_ z: Zprava) -> Double { z.cas.flatMap { a in c.cas.map { abs(a.timeIntervalSince($0)) } } ?? .infinity }
        let t = cisty(c.text), stejne = zpravy.filter { $0.moje && cisty($0.text) == t }
        if let z = stejne.first(where: cislo) { return z.id }
        guard !t.isEmpty, let z = stejne.min(by: { rozdil($0) < rozdil($1) }), !presne || rozdil(z) < 180 else { return nil }
        return z.id
    }
    var coChce: String? {
        guard stav == "na_tebe" else { return nil }
        let t = (cekaNa ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Porrez čeká na tebe, ale nenapsal na co. Zeptej se ho tady." : t.prefix(1).uppercased() + t.dropFirst()
    }
    func dlouho(_ ted: Date) -> Bool { bezOdpovedi && (po || cekaOd.map { ted.timeIntervalSince($0) > 900 } ?? false) }
    func popis(_ ted: Date) -> String {
        func kdyz(_ t: String, _ d: Date?) -> String { t + (d.map { " \(Cas.stari($0, ted))" } ?? "") }
        let ceka = cekaOd.map { " \(Cas.trvani($0, ted))" } ?? ""
        switch stav {
        case "ceka": return "Čeká na odpověď" + ceka
        case "vzato": return "Porrez četl, bez odpovědi" + ceka
        case "na_tebe": return "Čeká na tebe" + (cekaNa.map { ": \($0)" } ?? "")
        case "resi": return (kdo.isEmpty ? "Řeší se" : "Řeší " + kdo.map(Cesky.jmeno).joined(separator: ", ")) + (procent.map { ", \($0) %" } ?? "")
        case "slibeno": return kdyz("Odpověděl", odpovedCas) + ", výsledek ještě dodá"
        case "odpovezeno": return kdyz("Odpovězeno", odpovedCas ?? kdy)
        case "hotovo": return kdyz("Hotovo", kdy)
        default: return stav.isEmpty ? "Neznámý stav" : stav
        }
    }
    static func souhrn(_ p: [Pokyn], _ ted: Date) -> (text: String, stav: StavKarty) {
        let bez = p.filter(\.bezOdpovedi), naTebe = p.filter { $0.stav == "na_tebe" }.count, zbytek = p.filter { !$0.vyrizeny && !$0.bezOdpovedi && $0.stav != "na_tebe" }.count
        var v: [String] = []
        if !bez.isEmpty { v.append("\(bez.count) bez odpovědi" + (bez.compactMap(\.cekaOd).min().map { (bez.count > 1 ? ", nejdéle " : " ") + Cas.trvani($0, ted) } ?? "")) }
        if naTebe > 0 { v.append(naTebe == 1 ? "1 čeká na tebe" : naTebe < 5 ? "\(naTebe) čekají na tebe" : "\(naTebe) čeká na tebe") }
        if v.isEmpty { return zbytek > 0 ? ("\(zbytek) se řeší", .nevim) : ("Všechno vyřízené", .ok) }
        return (v.joined(separator: ", "), bez.contains { $0.dlouho(ted) } ? .chyba : naTebe > 0 ? .pozor : .nevim)
    }
}

struct Oblast: Identifiable, Equatable {
    var id: String, nazev: String, barva: String?, poradi: Int, neprectene: Int, ceka: Int, ztisenoDo: Date?
    init?(_ j: J) {
        guard let i = j.s("id") else { return nil }
        id = i; nazev = j.s("nazev") ?? i; barva = j.s("barva"); poradi = j.i("poradi") ?? 999
        neprectene = j.i("neprectene") ?? 0; ceka = j.i("ceka") ?? 0; ztisenoDo = j.cas("ztiseno_do")
    }
}

struct Vystup: Identifiable, Equatable {
    var id: String, oblast: String?, projekt: String?, popis: String, nazev: String, mime: String, nahled: String?, disk: URL?, cas: Date?, agent: String?
    var sirka: Int?, vyska: Int?, delka: Int?, otazkaId: Int?, stavSouboru: String?, rozhodnuti: String?, cekaNaTebe: Bool, soubor: String?, velikost: Int?
    var md5: String?, nahrazuje: String?, minule: [String], predani: String?, predaniChyba = false, predaniCas: Date?
    var chatCas: Date?
    init?(_ j: J) {
        guard let i = j.s("id") else { return nil }
        id = i; oblast = j.s("oblast"); projekt = j.s("projekt"); nazev = j.s("nazev") ?? ""; popis = j.s("popis") ?? nazev
        mime = j.s("mime") ?? ""; nahled = j.s("nahled"); cas = j.cas("cas"); agent = j.s("agent"); chatCas = j.cas("chat_cas") ?? cas
        sirka = j.i("sirka"); vyska = j.i("vyska"); delka = (j.d["delka_s"] as? NSNumber).map { Int($0.doubleValue.rounded()) }
        otazkaId = j.i("otazka_id"); stavSouboru = j.s("stav_souboru"); soubor = j.s("soubor"); velikost = j.i("velikost")
        let druhStavu = j.o("stav").s("druh") ?? j.s("stav")
        cekaNaTebe = druhStavu == "ceka"; rozhodnuti = druhStavu == "rozhodnuto" ? j.o("stav").s("odpoved") ?? "rozhodnuto" : nil
        md5 = j.s("md5"); nahrazuje = j.s("nahrazuje")
        minule = j.pole("poznamky_minule").compactMap { p in p.s("text").map { t in (p.cislo("cas_s").map { PoznamkaVidea.cas($0) + " " } ?? "") + t } }
        let k = j.o(Soukrome.prijemce)
        predaniCas = k.cas("cas")
        switch k.s("stav") { case "zadano": predani = "Porrez posílá \(Soukrome.komu)"; case "odeslano": predani = "\(Soukrome.kdo) to má"; case "odpovedel": predani = "\(Soukrome.kdo): " + (k.s("text") ?? "odpověděl"); case "chyba": predani = "\(Soukrome.komu) se to neposlalo" + (k.s("text").map { ": " + $0 } ?? ""); predaniChyba = true; default: predani = nil }
        disk = j.s("disk_url").flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil }
    }
    static func sluc(_ mame: [Vystup], melo: Bool, prvni: [Vystup], ma: Bool) -> (data: [Vystup], starsi: Bool) {
        guard let p = prvni.last, let i = mame.firstIndex(where: { $0.id == p.id }) else { return (prvni, ma) }
        let zbytek = mame[(i + 1)...]
        return (prvni + zbytek, zbytek.isEmpty ? ma : melo)
    }
    var jdePredat: Bool { druh == "video" && md5 != nil && !cekaNaTebe && rozhodnuti?.hasPrefix("Schváleno") == true && souborPryc == nil && (predani == nil || predaniChyba) }
    var mega: String? { velikost.flatMap { $0 >= 1_000_000 ? "\($0 / 1_000_000) MB" : nil } }
    var stopaz: String? { druh == "video" ? delka.map { "\($0 / 60):" + String(format: "%02d", $0 % 60) } : nil }
    var souborPryc: String? { stavSouboru == "chybi" ? "Soubor už na PC není." : stavSouboru == "zmenen" ? "Soubor agent mezitím přepsal novou verzí." : nil }
    var druh: String { mime.hasPrefix("image/") ? "obrazek" : mime.hasPrefix("video/") ? "video" : mime == "application/pdf" ? "pdf" : "jine" }
    var pripona: String {
        let p = ((soubor ?? nazev) as NSString).pathExtension.filter { $0.isLetter || $0.isNumber }
        return p.isEmpty ? (druh == "obrazek" ? "jpg" : druh == "video" ? "mp4" : "pdf") : p
    }
}

struct Pracovnik: Identifiable, Equatable {
    var jmeno: String, dnes: Int?, tyden: Int?, splneno: Int?, celkem: Int?, veta: String?
    var id: String { jmeno }
    static func platiDnes(_ kdy: Date?, chyba: Bool, ted: Date) -> Bool { kdy.map { !chyba && Cas.kalendar.isDate($0, inSameDayAs: ted) && ted.timeIntervalSince($0) <= 1800 } ?? false }
    var radky: [String] { (veta ?? "").components(separatedBy: "; ").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " .;")) }.filter { !$0.isEmpty }.map { $0.prefix(1).uppercased() + $0.dropFirst() } }
    init?(_ j: J) {
        guard let n = j.s("jmeno") else { return nil }
        jmeno = n; dnes = j.i("videa_dnes"); tyden = j.i("videa_tyden"); veta = j.s("veta").flatMap { $0.isEmpty ? nil : $0 }
        splneno = j.o("dodrzeni").i("splneno"); celkem = j.o("dodrzeni").i("celkem")
    }
}

struct CekajiciEmail: Identifiable, Equatable {
    var id: String, odesilatel: String, predmet: String, cekaOd: Date?
    init?(_ j: J) {
        guard let o = j.s("odesilatel") else { return nil }
        odesilatel = o; predmet = j.s("predmet") ?? "(bez předmětu)"; cekaOd = j.cas("ceka_od"); id = j.s("id") ?? o + predmet
    }
}

struct Rutina: Identifiable, Equatable {
    var id: String, nazev: String, stav: StavKarty, duvod: String, posledni: Date?, dalsi: Date?, denik: [String]
    init?(_ j: J) {
        guard let i = j.s("id") else { return nil }
        id = i; nazev = j.s("nazev") ?? i; stav = StavKarty(j.s("stav")); duvod = j.s("duvod") ?? ""
        posledni = j.cas("posledni_beh"); dalsi = j.cas("dalsi_beh"); denik = j.texty("denik")
    }
    static func serad(_ r: [Rutina]) -> [Rutina] {
        func kam(_ x: Rutina) -> Int { x.stav == .chyba ? 0 : x.stav == .pozor ? 1 : 2 }
        return r.enumerated().sorted { (kam($0.element), $0.offset) < (kam($1.element), $1.offset) }.map(\.element)
    }
}

struct Ucet: Identifiable, Equatable {
    var sluzba: String, email: String?, platba: Date?, cislo: String? = nil
    var id: String { cislo ?? sluzba + (email ?? "") }
    init?(_ j: J) {
        guard let s = j.s("sluzba") else { return nil }
        sluzba = s; email = j.s("email"); platba = j.cas("dalsi_platba")
    }
    static func serad(_ u: [Ucet]) -> [Ucet] { u.sorted { ($0.platba ?? .distantFuture, $0.sluzba) < ($1.platba ?? .distantFuture, $1.sluzba) } }
}

struct Vyuziti: Identifiable, Equatable {
    var id: String, tyden: Int?, tydenObnova: Date?, petihod: Int?, petihodObnova: Date?, zjisteno: Date?
    init?(_ j: J) {
        guard let u = j.s("ucet") else { return nil }
        id = u; tyden = j.i("tyden"); tydenObnova = j.cas("tyden_obnova"); petihod = j.i("petihod"); petihodObnova = j.cas("petihod_obnova"); zjisteno = j.cas("zjisteno")
    }
    func tydenText(_ ted: Date) -> String { veta(tyden, tydenObnova, ted) }
    func petihodText(_ ted: Date) -> String { veta(petihod, petihodObnova, ted) }
    private func veta(_ p: Int?, _ obnova: Date?, _ ted: Date) -> String {
        guard let p, let z = zjisteno, ted.timeIntervalSince(z) <= 900, obnova.map({ $0 > ted }) ?? true else { return "nezjištěno" }
        return "\(p) %" + (obnova.map { ", obnova \(Cas.den($0, ted).lowercased()) \(Cas.hodiny($0))" } ?? "")
    }
}

struct NastaveniPush: Equatable {
    var tichoOd = "22:00", tichoDo = "08:00", horiVNoci = false, vypnutoDo: Date?
    var souhrnRano: String?, souhrnVecer: String?, umiSouhrn = false
    var penize: Bool?
    init() {}
    init(_ j: J) {
        tichoOd = j.s("ticho_od") ?? tichoOd; tichoDo = j.s("ticho_do") ?? tichoDo
        umiSouhrn = j.d["souhrn_rano"] != nil || j.d["souhrn_vecer"] != nil; souhrnRano = j.s("souhrn_rano"); souhrnVecer = j.s("souhrn_vecer")
        penize = j.b("penize"); horiVNoci = j.b("hori_v_noci") ?? false; vypnutoDo = j.cas("vypnuto_do")
    }
    var telo: [String: Any] {
        var s: [String: Any] = umiSouhrn ? ["souhrn_rano": souhrnRano ?? NSNull(), "souhrn_vecer": souhrnVecer ?? NSNull()] : [:]
        if let penize { s["penize"] = penize }
        return s.merging(["ticho_od": tichoOd, "ticho_do": tichoDo, "hori_v_noci": horiVNoci, "vypnuto_do": vypnutoDo.map { Cas.iso($0) as Any } ?? NSNull()]) { $1 }
    }
}
