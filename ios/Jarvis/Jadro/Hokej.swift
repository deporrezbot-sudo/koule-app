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
        var cviceni: String?
        var otazka: String?
        var id = UUID()
        var prazdny: Bool { [popis, opakovani, minuty].allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
        var kolik: Double? { Double(minuty.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")).flatMap { $0.isFinite && $0 >= 0 && $0 < 1000 ? $0 : nil } }
        static func == (a: Radek, b: Radek) -> Bool { a.cislo == b.cislo && a.stejny(b) }
        func stejny(_ b: Radek) -> Bool { popis == b.popis && opakovani == b.opakovani && minuty == b.minuty }
    }
    static let skryte = "▒▒▒"
    static func citelne(_ t: String) -> String { t.replacingOccurrences(of: skryte, with: "(jméno)") }
    static func naLede(_ t: String) -> String {
        t.replacingOccurrences(of: "s " + skryte + " v (bráně|brance)", with: "na brankáře", options: .regularExpression).replacingOccurrences(of: skryte, with: "hráč")
    }
    var meta: [String: String] = [:], casti: [CastTreninku: [Radek]] = [:], pomucky = ""
    init() {}
    init(_ j: J) {
        meta = j.o("meta").d.compactMapValues { $0 as? String }; pomucky = j.s("pomucky") ?? ""
        for c in CastTreninku.allCases { casti[c] = j.o("sections").pole(c.rawValue).map { Radek(cislo: $0.s("id"), popis: $0.s("popis") ?? "", opakovani: $0.s("opakovani") ?? "", minuty: $0.s("minuty") ?? "", cviceni: $0.s("cviceni"), otazka: $0.s("otazka")) } }
    }
    subscript(_ c: CastTreninku) -> [Radek] { get { casti[c] ?? [] } set { casti[c] = newValue } }
    var zamereni: String { get { meta["zamereni"] ?? "" } set { meta["zamereni"] = newValue } }
    var radky: [Radek] { CastTreninku.allCases.flatMap { self[$0] }.filter { !$0.prazdny } }
    var minut: Double { radky.compactMap(\.kolik).reduce(0, +) }
    var bezMinut: Int { radky.filter { $0.kolik == nil }.count }
    var skrytych: Int { radky.filter { ($0.popis + $0.opakovani).contains(Self.skryte) }.count }
    var telo: [String: Any] {
        var s: [String: Any] = [:]
        for c in CastTreninku.allCases {
            s[c.rawValue] = self[c].filter { !$0.prazdny }.map { r -> [String: Any] in
                var x: [String: Any] = ["popis": Self.orez(r.popis), "opakovani": Self.orez(r.opakovani), "minuty": Self.orez(r.minuty)]
                if let i = r.cislo { x["id"] = i }
                return x
            }
        }
        return ["meta": meta.mapValues(Self.orez), "sections": s, "pomucky": Self.orez(pomucky)]
    }
    static func orez(_ t: String) -> String { t.trimmingCharacters(in: .whitespacesAndNewlines) }
    func stejnyObsah(_ b: PlanTreninku) -> Bool {
        func cisty(_ m: [String: String]) -> [String: String] { m.mapValues(Self.orez).filter { !$0.value.isEmpty } }
        return cisty(meta) == cisty(b.meta) && Self.orez(pomucky) == Self.orez(b.pomucky) && stejneRadky(b) { $0 == $1 }
    }
    func ulozeneJako(_ b: PlanTreninku) -> Bool {
        meta.allSatisfy { Self.sedi(Self.orez($0.value), Self.orez(b.meta[$0.key] ?? "")) } && Self.sedi(Self.orez(pomucky), Self.orez(b.pomucky)) && stejneRadky(b, Self.sedi)
    }
    private func stejneRadky(_ b: PlanTreninku, _ jako: (String, String) -> Bool) -> Bool {
        CastTreninku.allCases.allSatisfy { c in
            let x = self[c].filter { !$0.prazdny }, y = b[c].filter { !$0.prazdny }
            return x.count == y.count && zip(x, y).allSatisfy { a, b in jako(Self.orez(a.popis), Self.orez(b.popis)) && jako(Self.orez(a.opakovani), Self.orez(b.opakovani)) && Self.orez(a.minuty) == Self.orez(b.minuty) }
        }
    }
    static func sedi(_ poslane: String, _ vracene: String) -> Bool {
        if poslane == vracene { return true }
        let k = vracene.components(separatedBy: skryte)
        guard k.count > 1, poslane.hasPrefix(k[0]) else { return false }
        var zbytek = poslane.dropFirst(k[0].count)
        for x in k.dropFirst().dropLast() where !x.isEmpty { guard let r = zbytek.range(of: x) else { return false }; zbytek = zbytek[r.upperBound...] }
        return zbytek.hasSuffix(k[k.count - 1])
    }
    func kopie() -> PlanTreninku {
        func bez(_ t: String) -> String { t.replacingOccurrences(of: Self.skryte, with: "hráč") }
        var n = self
        n.meta = meta.mapValues(bez); n.meta["datum"] = nil; n.meta["cisloTJ"] = nil; n.pomucky = bez(pomucky)
        for c in CastTreninku.allCases { n[c] = self[c].filter { !$0.prazdny }.map { Radek(popis: bez($0.popis), opakovani: bez($0.opakovani), minuty: $0.minuty) } }
        return n
    }
    func sNavrhem(_ n: PlanTreninku) -> PlanTreninku {
        var v = self; v.casti = n.casti
        if !Self.orez(n.zamereni).isEmpty, !zamereni.contains(Self.skryte) { v.zamereni = n.zamereni }
        if !Self.orez(n.pomucky).isEmpty, !pomucky.contains(Self.skryte) { v.pomucky = n.pomucky }
        return v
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
    var slovoPripravy: String {
        guard pripraveno else { return "není připravený" }
        guard let m = minut, let q = plan, q.bezMinut == 0, case let p = q.minut, p > 0, Double(m) - p >= 5 else { return "připravený" }
        return "připravený, chybí \(Int(Double(m) - p)) min"
    }
    var minut: Int? { guard let od, let k = self.do else { return nil }; let m = Int(k.timeIntervalSince(od) / 60); return m > 0 ? m : nil }
    func probehl(_ ted: Date) -> Bool { (od == nil ? Cas.kalendar.date(byAdding: .day, value: 1, to: Cas.cti(datum) ?? kdy) ?? kdy : self.do ?? kdy) < ted }
    init(datum: String, druh: Druh) { self.datum = datum; self.druh = druh; neovereno = false; vKalendari = false; pripraveno = false }
    static func naRade(_ vse: [Trenink], jede: String?, vybrany: Trenink?, _ ted: Date) -> (trenink: Trenink?, nabidka: [Trenink]) {
        let v = vse.filter { $0.druh != .zapas }.sorted { $0.kdy < $1.kdy }, zbyva = v.filter { !$0.probehl(ted) }
        let bezi = jede.flatMap { k in zbyva.first { $0.klic == k } ?? v.last { $0.klic == k } }
        let vychozi = bezi.map { b in b.probehl(ted) ? zbyva.first { $0.datum == b.datum } ?? b : b } ?? zbyva.first
        guard let vychozi else { return (nil, []) }
        let den = zbyva.filter { $0.datum == vychozi.datum }, n = den.isEmpty ? [vychozi] : den
        return (vybrany.flatMap { x in n.first { $0.id == x.id } ?? n.first { $0.klic == x.klic } } ?? vychozi, n)
    }
    var klic: String { datum + "-" + druh.rawValue }
    func prijal(_ p: PlanTreninku, od verze: String?) -> Bool { self.verze != verze && plan.map(p.ulozeneJako) == true }
    func najdi(_ v: [Trenink]) -> Int? {
        if let cislo { return v.firstIndex { $0.cislo == cislo } }
        let k = v.indices.filter { v[$0].klic == klic }
        return k.first { v[$0].od == od } ?? (k.count == 1 ? k[0] : nil)
    }
    func nemaMisto(_ v: [Trenink]) -> Bool { cislo == nil && v.contains { $0.klic == klic && $0.cislo != nil } }
    func telo(_ p: PlanTreninku, verze: String?) -> [String: Any] {
        var t: [String: Any] = ["id": cislo ?? NSNull(), "datum": datum, "druh": druh.rawValue, "verze": verze ?? NSNull(), "plan": p.telo]
        if cislo == nil, let od { t["od"] = Cas.iso(od); if let k = self.do { t["do"] = Cas.iso(k) } }
        return t
    }
}

struct KonceptTreninku: Codable, Equatable {
    var plan: PlanTreninku, verze: String?
    var pred: [PlanTreninku]?
}
extension KonceptTreninku {
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(plan: try c.decode(PlanTreninku.self, forKey: .plan), verze: try c.decodeIfPresent(String.self, forKey: .verze), pred: try? c.decodeIfPresent([PlanTreninku].self, forKey: .pred))
    }
    private struct Mozna: Decodable { let k: KonceptTreninku?; init(from d: Decoder) throws { k = try? KonceptTreninku(from: d) } }
    static func nacti(_ d: Data) -> [String: KonceptTreninku] { ((try? JSONDecoder().decode([String: Mozna].self, from: d)) ?? [:]).compactMapValues(\.k) }
}

struct Cviceni: Identifiable, Equatable {
    var id: String, nazev: String, led: Bool, nahled: Bool, zamereni: String?
    init?(_ j: J) { guard let i = j.s("id") else { return nil }; id = i; nazev = j.s("nazev") ?? "Cvičení"; led = j.s("rezim") != "sucha"; nahled = j.b("nahled") ?? false; zamereni = j.s("zamereni") }
    static func hledej(_ c: [Cviceni], _ dotaz: String) -> [Cviceni] {
        func p(_ t: String) -> String { t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ")) }
        let slova = p(dotaz).split(separator: " ")
        return c.filter { x in let t = p(x.nazev + " " + (x.zamereni ?? "")); return slova.allSatisfy { t.contains($0) } }
    }
    static func proRadek(_ r: PlanTreninku.Radek, _ c: [Cviceni]) -> Cviceni? {
        if let i = r.cviceni, let x = c.first(where: { $0.id == i }) { return x }
        if let x = c.first(where: { !$0.nazev.isEmpty && r.popis.contains("„" + $0.nazev + "“") }) { return x }
        return c.filter { !$0.nazev.isEmpty && r.popis.hasPrefix($0.nazev) }.max { $0.nazev.count < $1.nazev.count }
    }
}
