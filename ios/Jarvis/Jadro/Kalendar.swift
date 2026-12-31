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
