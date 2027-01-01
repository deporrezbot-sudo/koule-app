import Foundation

enum CastTreninku: String, CaseIterable, Identifiable, Codable {
    case zapracovani, rozdeleniSkupin, hlavniCast, zaverecnaCast
    var id: String { rawValue }
    var nazev: String { switch self { case .zapracovani: return "Zapracování"; case .rozdeleniSkupin: return "Rozdělení skupin"; case .hlavniCast: return "Hlavní část"; case .zaverecnaCast: return "Závěrečná část" } }
}

struct PlanTreninku: Equatable, Codable {
    struct Radek: Identifiable, Equatable, Codable {
        var cislo: String?
        var popis = "", opakovani = "", minuty = ""
        var id = UUID()
        var prazdny: Bool { [popis, opakovani, minuty].allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
        var kolik: Double? { Double(minuty.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")).flatMap { $0.isFinite && $0 >= 0 && $0 < 1000 ? $0 : nil } }
        static func == (a: Radek, b: Radek) -> Bool { a.cislo == b.cislo && a.stejny(b) }
        func stejny(_ b: Radek) -> Bool { popis == b.popis && opakovani == b.opakovani && minuty == b.minuty }
    }
    static let skryte = "▒▒▒"
    var meta: [String: String] = [:], casti: [CastTreninku: [Radek]] = [:], pomucky = ""
    init() {}
    init(_ j: J) {
        meta = j.o("meta").d.compactMapValues { $0 as? String }; pomucky = j.s("pomucky") ?? ""
        for c in CastTreninku.allCases { casti[c] = j.o("sections").pole(c.rawValue).map { Radek(cislo: $0.s("id"), popis: $0.s("popis") ?? "", opakovani: $0.s("opakovani") ?? "", minuty: $0.s("minuty") ?? "") } }
    }
    subscript(_ c: CastTreninku) -> [Radek] { get { casti[c] ?? [] } set { casti[c] = newValue } }
    var zamereni: String { get { meta["zamereni"] ?? "" } set { meta["zamereni"] = newValue } }
    var radky: [Radek] { CastTreninku.allCases.flatMap { self[$0] }.filter { !$0.prazdny } }
    var minut: Double { radky.compactMap(\.kolik).reduce(0, +) }
    var bezMinut: Int { radky.filter { $0.kolik == nil }.count }
    var telo: [String: Any] {
        var s: [String: Any] = [:]
        for c in CastTreninku.allCases {
            s[c.rawValue] = self[c].filter { !$0.prazdny }.map { r -> [String: Any] in
                var x: [String: Any] = ["popis": r.popis, "opakovani": r.opakovani, "minuty": r.minuty]
                if let i = r.cislo { x["id"] = i }
                return x
            }
        }
        return ["meta": meta, "sections": s, "pomucky": pomucky]
    }
    func stejnyObsah(_ b: PlanTreninku) -> Bool {
        func cisty(_ m: [String: String]) -> [String: String] { m.filter { !$0.value.isEmpty } }
        return cisty(meta) == cisty(b.meta) && pomucky == b.pomucky && CastTreninku.allCases.allSatisfy { c in
            let x = self[c].filter { !$0.prazdny }, y = b[c].filter { !$0.prazdny }
            return x.count == y.count && zip(x, y).allSatisfy { $0.stejny($1) }
        }
    }
    func kopie() -> PlanTreninku {
        func bez(_ t: String) -> String { t.replacingOccurrences(of: Self.skryte, with: "hráč") }
        var n = self
        n.meta = meta.mapValues(bez); n.meta["datum"] = nil; n.meta["cisloTJ"] = nil; n.pomucky = bez(pomucky)
        for c in CastTreninku.allCases { n[c] = self[c].filter { !$0.prazdny }.map { Radek(popis: bez($0.popis), opakovani: bez($0.opakovani), minuty: $0.minuty) } }
        return n
    }
    mutating func presun(_ r: Radek, z: CastTreninku, do kam: CastTreninku) { guard z != kam, let i = self[z].firstIndex(where: { $0.id == r.id }) else { return }; let x = self[z].remove(at: i); self[kam].append(x) }
}

struct Trenink: Identifiable, Equatable {
    enum Druh: String { case led, sucha, zapas; var nazev: String { switch self { case .led: return "Led"; case .sucha: return "Suchá"; case .zapas: return "Zápas" } } }
    var cislo: String?, datum: String, od: Date?, `do`: Date?, druh: Druh, misto: String?, nazev: String?, neovereno: Bool, vKalendari: Bool, pripraveno: Bool, verze: String?, plan: PlanTreninku?
    var id: String { datum + "-" + druh.rawValue + "-" + (cislo ?? od.map(Cas.iso) ?? "") }
    init?(_ j: J) {
        guard let d = j.s("datum"), Cas.cti(d) != nil, let k = j.s("druh").flatMap(Druh.init) else { return nil }
        cislo = j.s("id"); datum = d; od = j.cas("od"); `do` = j.cas("do"); druh = k; misto = j.s("misto"); nazev = j.s("nazev"); neovereno = j.b("neovereno") ?? false
        vKalendari = j.b("v_kalendari") ?? false; pripraveno = j.b("pripraveno") ?? false; verze = j.s("verze"); plan = j.ma("plan") ? PlanTreninku(j.o("plan")) : nil
    }
    var kdy: Date { od ?? Cas.cti(datum) ?? .distantPast }
    var minut: Int? { guard let od, let k = self.do else { return nil }; let m = Int(k.timeIntervalSince(od) / 60); return m > 0 ? m : nil }
    func probehl(_ ted: Date) -> Bool { (self.do ?? od ?? Cas.kalendar.date(byAdding: .day, value: 1, to: kdy) ?? kdy) < ted }
    func stejny(_ b: Trenink) -> Bool { if let cislo, let c = b.cislo { return cislo == c }; return datum == b.datum && druh == b.druh && (od == nil || b.od == nil || od == b.od) }
    func telo(_ p: PlanTreninku, verze: String?) -> [String: Any] {
        var t: [String: Any] = ["id": cislo ?? NSNull(), "datum": datum, "druh": druh.rawValue, "verze": verze ?? NSNull(), "plan": p.telo]
        if cislo == nil { if let od { t["od"] = Cas.iso(od) }; if let k = self.do { t["do"] = Cas.iso(k) } }
        return t
    }
}

struct KonceptTreninku: Codable, Equatable { var plan: PlanTreninku, verze: String? }

struct Cviceni: Identifiable, Equatable {
    var id: String, nazev: String, led: Bool, nahled: Bool, zamereni: String?
    init?(_ j: J) { guard let i = j.s("id") else { return nil }; id = i; nazev = j.s("nazev") ?? "Cvičení"; led = j.s("rezim") != "sucha"; nahled = j.b("nahled") ?? false; zamereni = j.s("zamereni") }
    static func hledej(_ c: [Cviceni], _ dotaz: String) -> [Cviceni] {
        func p(_ t: String) -> String { t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ")) }
        let slova = p(dotaz).split(separator: " ")
        return c.filter { x in let t = p(x.nazev + " " + (x.zamereni ?? "")); return slova.allSatisfy { t.contains($0) } }
    }
    static func proRadek(_ r: PlanTreninku.Radek, _ c: [Cviceni]) -> Cviceni? { c.filter { !$0.nazev.isEmpty && r.popis.hasPrefix($0.nazev) }.max { $0.nazev.count < $1.nazev.count } }
}
