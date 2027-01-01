import Foundation

struct SouhrnDne: Equatable {
    struct Radek: Equatable { var text: String, stav: StavKarty, ceka = false, odkaz: URL? }
    struct Cast: Equatable { var nadpis: String, radky: [Radek] }
    var pripraveno: Date?, casti: [Cast]
    init(_ j: J) {
        pripraveno = j.cas("pripraveno")
        casti = j.pole("casti").compactMap { c in
            let r = c.pole("radky").compactMap { x in x.s("text").map { Radek(text: $0, stav: StavKarty(x.s("stav")), ceka: x.s("stav") == "ceka", odkaz: x.s("odkaz").flatMap(URL.init).flatMap { $0.host == "vec" && Odkaz.cti($0) != nil ? $0 : nil }) } }
            return r.isEmpty ? nil : Cast(nadpis: c.s("nadpis") ?? "", radky: r)
        }
    }
    static func podleHodiny(_ ted: Date) -> String { (3..<15).contains(Cas.kalendar.component(.hour, from: ted)) ? "rano" : "vecer" }
}

struct VysledkyVidei: Equatable {
    struct Video: Identifiable, Equatable {
        var id: String, nazev: String, stranka: String, sit: String?, vydano: Date?, cisla: [Cislo], odkaz: URL?
    }
    struct Cislo: Equatable { var co: String, znak: String, kolik: Int }
    var zmereno: Date?, duvod: String?, videa: [Video]
    init(_ j: J) {
        zmereno = j.cas("zmereno"); duvod = j.s("duvod")
        videa = j.pole("videa").compactMap { x in
            guard let i = x.s("id") else { return nil }
            let c = [("zhlednuti", "zhlédnutí", "eye.fill"), ("lajky", "lajky", "heart.fill"), ("komentare", "komentáře", "bubble.left.fill"), ("sdileni", "sdílení", "arrowshape.turn.up.right.fill")].compactMap { k, co, z in x.i(k).map { Cislo(co: co, znak: z, kolik: $0) } }
            return Video(id: i, nazev: x.s("nazev") ?? "Video", stranka: x.s("stranka") ?? "", sit: x.s("sit")?.split(separator: "+").map { $0.capitalized }.joined(separator: " a "), vydano: x.cas("vydano"), cisla: c, odkaz: x.s("odkaz").flatMap(URL.init).flatMap { $0.scheme == "https" ? $0 : nil })
        }.sorted { ($0.vydano ?? .distantPast) > ($1.vydano ?? .distantPast) }
    }
    func poDnech() -> [(Date?, [Video])] {
        Dictionary(grouping: videa) { $0.vydano.map { Cas.kalendar.startOfDay(for: $0) } }.map { ($0.key, $0.value) }.sorted { ($0.0 ?? .distantPast) > ($1.0 ?? .distantPast) }
    }
    static func pocty(_ v: [Date], ted: Date) -> [(den: Date, n: Int)] {
        (0..<7).reversed().compactMap { z in Cas.kalendar.date(byAdding: .day, value: -z, to: Cas.kalendar.startOfDay(for: ted)).map { d in (d, v.filter { Cas.kalendar.isDate($0, inSameDayAs: d) }.count) } }
    }
    static func kratce(_ n: Int) -> String {
        switch n { case ..<1000: return "\(n)"
        case ..<1_000_000: return desetina(n, 1000) + " tis."
        default: return desetina(n, 1_000_000) + " mil." }
    }
    private static func desetina(_ n: Int, _ d: Int) -> String { let x = n * 10 / d; return x >= 100 || x % 10 == 0 ? "\(x / 10)" : "\(x / 10),\(x % 10)" }
}
