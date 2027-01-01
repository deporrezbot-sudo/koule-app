import Foundation

enum DruhKalendare: String, CaseIterable, Identifiable {
    case ugc, hokej, osobni
    var id: String { rawValue }
    var nazev: String { switch self { case .ugc: return "UGC"; case .hokej: return "Hokej"; case .osobni: return "Osobní" } }
    init(_ kalendar: String?, domena: String?) {
        self = kalendar.flatMap(Self.init(rawValue:)) ?? (["vydavani", "vyroba", "ugc"].contains(domena) ? .ugc : domena == "treninky" ? .hokej : .osobni)
    }
}

enum StavVydani: String {
    case vyslo, ceka, nevyslo, nevim
    var slovo: String { switch self { case .vyslo: return "vyšlo"; case .ceka: return "čeká"; case .nevyslo: return "nevyšlo"; case .nevim: return "výsledek neznámý" } }
}

struct Udalost: Identifiable, Equatable {
    var id: String, nazev: String, od: Date, `do`: Date?, domena: String?, celyDen: Bool
    var druh: DruhKalendare, stranka: String?, video: String?, vydani: StavVydani?, trenink: String?, misto: String?, poznamka: String?, neovereno: Bool
    var upravit: Bool, serie: String?, verze: String?, vyskyt: String?, opakovani: Opakovani?, pripomenuti: Int?
    var zapis: String?
    init?(_ j: J) {
        guard let n = j.s("nazev"), let o = j.cas("od") else { return nil }
        od = o; `do` = j.cas("do"); domena = j.s("domena"); celyDen = j.b("cely_den") ?? false; id = j.s("id") ?? "\(n)-\(o.timeIntervalSince1970)"
        druh = DruhKalendare(j.s("kalendar"), domena: domena)
        stranka = j.s("stranka"); video = j.s("video"); misto = j.s("misto"); poznamka = j.s("poznamka")
        vydani = j.s("stav").map { StavVydani(rawValue: $0) ?? .nevim }
        switch j.s("druh") { case "led": trenink = "Led"; case "sucha": trenink = "Suchá"; case "zapas": trenink = "Zápas"; default: trenink = nil }
        let zavorka = " (podle opakování, neověřeno)"
        neovereno = j.b("neovereno") ?? n.hasSuffix(zavorka)
        nazev = n.hasSuffix(zavorka) ? String(n.dropLast(zavorka.count)) : n
        serie = j.s("serie"); verze = j.s("verze"); vyskyt = j.s("vyskyt"); pripomenuti = j.i("pripomenuti")
        opakovani = j.ma("opakovani") ? Opakovani(j.o("opakovani")) : nil
        upravit = (j.b("upravit") ?? false) && serie != nil && verze != nil && druh != .ugc
    }
    var konec: String? { `do`.flatMap { d in celyDen ? (Cas.dnu(od: od, do: d) > 0 ? "do \(Cas.datum(d))" : nil) : "do \(Cas.hodiny(d))" } }
    func probehla(_ ted: Date) -> Bool { celyDen ? max(od, `do` ?? od) < Cas.kalendar.startOfDay(for: ted) : (`do` ?? od) < ted }
    var titulek: String { video ?? (nazev.hasPrefix("Vydání: ") ? String(nazev.dropFirst(8)) : nazev) }
    func vydani(_ ted: Date) -> StavVydani? { vydani == .ceka && od.addingTimeInterval(1800) < ted ? .nevim : vydani }

    func patri(_ den: Date) -> Bool {
        let c = Cas.kalendar, z = c.startOfDay(for: den), k = c.date(byAdding: .day, value: 1, to: z)!
        if celyDen { return od < k && c.startOfDay(for: max(od, `do` ?? od)) >= z }
        return od < k && (od >= z || (`do` ?? od) > z)
    }
}

struct Dnesek: Equatable {
    var pred: [Udalost], po: [Udalost], zitra: [Udalost], dalsich: Int
    init(_ u: [Udalost], ted: Date) {
        let z = Cas.kalendar.date(byAdding: .day, value: 1, to: ted) ?? ted, dnes = u.filter { $0.patri(ted) }.sorted { ($0.od, $0.id) < ($1.od, $1.id) }
        func bylo(_ x: Udalost) -> Bool { !x.celyDen && (x.probehla(ted) || x.vydani == .vyslo) }
        pred = Array(dnes.filter(bylo).suffix(2)); let d = dnes.filter { !bylo($0) }; po = Array(d.prefix(6)); dalsich = d.count - po.count
        zitra = Array(u.filter { $0.patri(z) && !$0.patri(ted) }.sorted { ($0.od, $0.id) < ($1.od, $1.id) }.prefix(max(0, min(2, 5 - po.count))))
    }
    var prazdna: Bool { pred.isEmpty && po.isEmpty && zitra.isEmpty }
}

struct ZdrojKalendare: Equatable { var stav: String, veta: String? }

struct ObsahKalendare: Equatable {
    var udalosti: [Udalost], zdroje: [DruhKalendare: ZdrojKalendare]
    init(_ j: J) {
        udalosti = j.pole("udalosti").compactMap(Udalost.init).sorted { ($0.od, $0.id) < ($1.od, $1.id) }
        zdroje = [:]
        for d in DruhKalendare.allCases where j.o("zdroje").ma(d.rawValue) {
            let z = j.o("zdroje").o(d.rawValue)
            zdroje[d] = ZdrojKalendare(stav: z.s("stav") ?? "chyba", veta: z.s("veta"))
        }
    }
    func dne(_ den: Date, _ v: DruhKalendare?) -> [Udalost] { udalosti.filter { (v == nil || $0.druh == v) && $0.patri(den) } }
    func vyhrady(_ v: DruhKalendare?) -> [String] {
        DruhKalendare.allCases.filter { v == nil || $0 == v }.compactMap { d in
            guard let z = zdroje[d] else { return d == .osobni && !udalosti.contains { $0.druh == .osobni } ? "Osobní: server zatím žádné události neposílá." : nil }
            switch z.stav {
            case "ok": return nil
            case "zadny": return "\(d.nazev): \(z.veta ?? "zatím nemá zdroj.")"
            default: return "\(d.nazev): \(z.veta ?? "teď nejde přečíst.")"
            }
        }
    }
}

enum Mrizka {
    static func mesic(_ d: Date) -> Date { Cas.kalendar.dateInterval(of: .month, for: d)!.start }
    static func klic(_ d: Date) -> String { String(Cas.iso(mesic(d)).prefix(7)) }
    static func dny(_ d: Date) -> [Date] {
        let c = Cas.kalendar, m = mesic(d), z = tyden(m)[0]
        let n = c.range(of: .day, in: .month, for: m)!.count + Cas.dnu(od: z, do: m)
        return (0..<((n + 6) / 7 * 7)).map { c.date(byAdding: .day, value: $0, to: z)! }
    }
    static func tyden(_ d: Date) -> [Date] {
        let c = Cas.kalendar, s = c.startOfDay(for: d), z = c.date(byAdding: .day, value: -((c.component(.weekday, from: s) + 5) % 7), to: s)!
        return (0..<7).map { c.date(byAdding: .day, value: $0, to: z)! }
    }
    static let mesice = ["Leden", "Únor", "Březen", "Duben", "Květen", "Červen", "Červenec", "Srpen", "Září", "Říjen", "Listopad", "Prosinec"]
    static func nazev(_ d: Date) -> String { let c = Cas.kalendar.dateComponents([.month, .year], from: d); return "\(mesice[c.month! - 1]) \(c.year!)" }
    static func nazevTydne(_ d: Date) -> String { let t = tyden(d); return "\(Cas.datum(t[0])) – \(Cas.datum(t[6]))" }
    static func posun(_ d: Date, o n: Int, tyden t: Bool, ted: Date) -> Date {
        let c = Cas.kalendar
        if t { return c.date(byAdding: .day, value: 7 * n, to: c.startOfDay(for: d))! }
        let m = c.date(byAdding: .month, value: n, to: mesic(d))!
        return mesic(ted) == m ? c.startOfDay(for: ted) : m
    }
}

struct Osa: Equatable {
    struct Blok: Equatable { var u: Udalost, od: Int, `do`: Int, sloupec: Int, sloupcu: Int }
    var bloky: [Blok] = [], prvni = 8, posledni = 20
    static let nejmensi = 35
    var nejvicSloupcu: Int { bloky.map(\.sloupcu).max() ?? 0 }

    init(_ udalosti: [Udalost], den: Date, ted: Date) {
        let c = Cas.kalendar
        func min(_ d: Date) -> Int { let r = Cas.dnu(od: den, do: d); if r < 0 { return 0 }; if r > 0 { return 1440 }; let k = c.dateComponents([.hour, .minute], from: d); return k.hour! * 60 + k.minute! }
        var skupina: [Blok] = [], konce: [Int] = []
        func zavri() { bloky += skupina.map { var b = $0; b.sloupcu = konce.count; return b }; skupina = []; konce = [] }
        for u in udalosti.filter({ !$0.celyDen }).sorted(by: { ($0.od, $0.id) < ($1.od, $1.id) }) {
            let z = min(u.od), k = Swift.max(u.do.map(min) ?? 0, z + Self.nejmensi)
            if let m = konce.max(), m <= z { zavri() }
            let s = konce.firstIndex { $0 <= z } ?? konce.count
            if s == konce.count { konce.append(k) } else { konce[s] = k }
            skupina.append(Blok(u: u, od: z, do: k, sloupec: s, sloupcu: 1))
        }
        zavri()
        guard !bloky.isEmpty else { return }
        prvni = bloky.map(\.od).min()! / 60; posledni = (bloky.map(\.do).max()! + 59) / 60
        if c.isDate(den, inSameDayAs: ted) { let h = min(ted) / 60; prvni = Swift.min(prvni, h); posledni = Swift.max(posledni, h + 1) }
        posledni = Swift.max(posledni, prvni + 2)
    }
}

struct Opakovani: Equatable, Codable {
    enum Kazdy: String, CaseIterable, Codable, Identifiable { case den, tyden, mesic, rok; var id: String { rawValue }
        var nazev: String { switch self { case .den: return "Každý den"; case .tyden: return "Každý týden"; case .mesic: return "Každý měsíc"; case .rok: return "Každý rok" } } }
    var kazdy: Kazdy, po = 1, konec: String?
    init(_ k: Kazdy, konec: String? = nil) { kazdy = k; self.konec = konec }
    init?(_ j: J) { guard let k = j.s("kazdy").flatMap(Kazdy.init) else { return nil }; kazdy = k; po = max(1, j.i("po") ?? 1); konec = j.s("konec") }
    var telo: [String: Any] { ["kazdy": kazdy.rawValue, "po": po, "konec": konec ?? NSNull()] }
    var popis: String {
        let p = po == 1 ? kazdy.nazev : "Každé \(po) " + ["den": "dny", "tyden": "týdny", "mesic": "měsíce", "rok": "roky"][kazdy.rawValue]!
        return p + (konec.flatMap(Cas.cti).map { " do \(Cas.datum($0))" } ?? "")
    }
}

struct PoleUdalosti: Equatable, Codable {
    var kalendar: String, nazev: String, od: Date, `do`: Date?, celyDen: Bool, misto = "", poznamka = "", opakovani: Opakovani?, pripomenuti: Int?
    init(_ d: DruhKalendare, od: Date) { kalendar = d == .hokej ? "hokej" : "osobni"; nazev = ""; self.od = od; `do` = od.addingTimeInterval(3600); celyDen = false }
    init(_ u: Udalost) { kalendar = u.druh.rawValue; nazev = u.nazev; od = u.od; `do` = u.do; celyDen = u.celyDen; misto = u.misto ?? ""; poznamka = u.poznamka ?? ""; opakovani = u.opakovani; pripomenuti = u.pripomenuti }
    private static func bez(_ t: String) -> String { t.trimmingCharacters(in: .whitespacesAndNewlines) }
    var chyba: String? {
        if Self.bez(nazev).isEmpty { return "Chybí název." }
        if let d = `do`, celyDen ? Cas.dnu(od: od, do: d) < 0 : d < od { return "Konec je dřív než začátek." }
        if let k = opakovani?.konec.flatMap(Cas.cti), Cas.dnu(od: od, do: k) < 0 { return "Opakování končí dřív, než událost začne." }
        return nil
    }
    var telo: [String: Any] {
        func c(_ d: Date) -> String { Cas.iso(celyDen ? Cas.kalendar.startOfDay(for: d) : d) }
        func t(_ x: String) -> Any { let b = Self.bez(x); return b.isEmpty ? NSNull() : b }
        return ["kalendar": kalendar, "nazev": Self.bez(nazev), "od": c(od), "do": `do`.map(c) ?? NSNull(), "cely_den": celyDen, "misto": t(misto), "poznamka": t(poznamka), "opakovani": opakovani?.telo ?? NSNull(), "pripomenuti": pripomenuti ?? NSNull()]
    }
}

struct ZapisKalendare: Identifiable, Equatable, Codable {
    enum Akce: String, Codable { case pridat, zmenit, smazat }
    enum Stav: Equatable, Codable { case ceka, odeslano, odmitnuto(String) }
    var klic = UUID().uuidString.lowercased()
    var akce: Akce
    var serie: String? = nil, verze: String? = nil, vyskyt: String? = nil
    var vse = false
    var pole: PoleUdalosti? = nil, puvodniOd: Date? = nil, stav = Stav.ceka, pokusu = 0
    var id: String { klic }
    var chyba: String? { if case .odmitnuto(let t) = stav { return t }; return nil }

    static func pridat(_ p: PoleUdalosti) -> Self { Self(akce: .pridat, pole: p) }
    static func zmenit(_ u: Udalost, _ p: PoleUdalosti, vse: Bool) -> Self { Self(akce: .zmenit, serie: u.serie, verze: u.verze, vyskyt: u.opakovani == nil ? nil : u.vyskyt, vse: vse, pole: p, puvodniOd: u.od) }
    static func smazat(_ u: Udalost, vse: Bool) -> Self { Self(akce: .smazat, serie: u.serie, verze: u.verze, vyskyt: u.opakovani == nil ? nil : u.vyskyt, vse: vse, puvodniOd: u.od) }

    var metoda: String { switch akce { case .pridat: return "POST"; case .zmenit: return "PUT"; case .smazat: return "DELETE" } }
    var cesta: String { "api/velin/kalendar" + (serie.map { "/" + ($0.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_"))) ?? $0) } ?? "") }
    var telo: [String: Any] {
        var t = pole?.telo ?? [:]
        t["klic"] = klic
        if let v = verze { t["verze"] = Int(v) ?? v }
        if let v = vyskyt { t["vyskyt"] = v; t["rozsah"] = vse ? "vse" : "tato" }
        return t
    }
    var jdePrepsat: Bool { chyba != nil || (stav == .ceka && pokusu == 0) }
    func tyka(_ u: Udalost) -> Bool { serie != nil && u.serie == serie && (vyskyt == nil || vse || u.vyskyt == vyskyt) }
}

extension Udalost {
    init(_ p: PoleUdalosti, zapis z: String) {
        id = "zapis-" + z; nazev = ""; od = p.od; celyDen = false; druh = .osobni; neovereno = false; upravit = false; zapis = z
        prepis(p, posun: nil)
    }
    mutating func prepis(_ p: PoleUdalosti, posun: TimeInterval?) {
        nazev = p.nazev.trimmingCharacters(in: .whitespacesAndNewlines); celyDen = p.celyDen; misto = p.misto.isEmpty ? nil : p.misto; poznamka = p.poznamka.isEmpty ? nil : p.poznamka
        od = posun.map { od.addingTimeInterval($0) } ?? p.od
        `do` = p.do.map { od.addingTimeInterval($0.timeIntervalSince(p.od)) }
        druh = DruhKalendare(rawValue: p.kalendar) ?? .osobni; opakovani = p.opakovani; pripomenuti = p.pripomenuti
    }
}

extension ObsahKalendare {
    func sFrontou(_ f: [ZapisKalendare]) -> ObsahKalendare {
        var n = self
        for z in f where z.chyba == nil {
            switch z.akce {
            case .pridat: if let p = z.pole { n.udalosti.append(Udalost(p, zapis: z.klic)) }
            case .smazat: n.udalosti.removeAll(where: z.tyka)
            case .zmenit:
                guard let p = z.pole else { continue }
                for i in n.udalosti.indices where z.tyka(n.udalosti[i]) {
                    n.udalosti[i].prepis(p, posun: z.vse && z.vyskyt != nil ? p.od.timeIntervalSince(z.puvodniOd ?? p.od) : nil)
                    n.udalosti[i].zapis = z.klic; n.udalosti[i].upravit = false
                }
            }
        }
        n.udalosti.sort { ($0.od, $0.id) < ($1.od, $1.id) }
        return n
    }
}
