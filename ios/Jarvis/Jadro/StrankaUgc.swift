import Foundation

struct StrankaUgc: Identifiable, Equatable {
    struct Video: Identifiable, Equatable {
        var id: String, nazev: String, kdy: Date?, stav: String?, ceka: [String]?, vystup: String?, otazka: Int?, odkaz: URL?, kdo: String?, overeno: Bool
        init?(_ j: J, _ i: Int) {
            guard let n = j.s("nazev") ?? j.s("text") else { return nil }
            nazev = n; id = j.s("id") ?? "\(i)-\(n)"; kdy = j.cas("kdy") ?? j.cas("do"); stav = j.s("stav"); ceka = j.ma("ceka_na") ? j.texty("ceka_na") : nil
            vystup = j.s("vystup"); otazka = j.i("otazka"); odkaz = StrankaUgc.odkaz(j.s("odkaz")); kdo = j.s("kdo"); overeno = j.b("overeno") ?? true
        }
        var slovo: String? {
            if otazka != nil || ceka?.contains(Soukrome.uzivatel) == true { return "čeká na tebe" }
            if let c = ceka?.first { return c == Soukrome.prijemce ? "čeká na \(Soukrome.kdo)a" : c == "kontrola" ? "čeká na kontrolu" : nil }
            switch stav { case "nevyslo": return "nevyšlo"; case "nevim": return "neví se, jestli vyšlo"; case "bezi": return "dělá se"; case "hotovo": return "hotovo"; default: return overeno ? nil : "neověřeno" }
        }
    }
    struct Radek: Identifiable, Equatable {
        var c: Int, koncept: String, viral: Bool, stav: String?, kdy: Date?, vyslo: Bool, rucne: Bool, predloha: URL?, popisPredlohy: String?, vystup: String?, otazka: Int?, ceka: [String]?
        var id: Int { c }
        init?(_ j: J) {
            guard let n = j.i("c") else { return nil }
            c = n; koncept = j.s("koncept") ?? "Bez konceptu"; viral = j.s("skupina") == "viral"; stav = j.s("stav"); kdy = j.cas("datum"); vyslo = j.b("vyslo") ?? false; rucne = j.s("zdroj") == Soukrome.uzivatel
            predloha = StrankaUgc.odkaz(j.o("predloha").s("url")); popisPredlohy = j.o("predloha").s("popis"); vystup = j.s("vystup"); otazka = j.i("otazka"); ceka = j.ma("ceka_na") ? j.texty("ceka_na") : nil
        }
        var naTebe: Bool { !vyslo && (otazka != nil || stav == "ceka_" + Soukrome.uzivatel || ceka?.contains(Soukrome.uzivatel) == true) }
        var slovo: String {
            if vyslo { return "vyšlo" }
            if naTebe { return "čeká na tebe" }
            switch stav { case "nezacato": return "nezačato"; case "vyrabi": return "vyrábí se"; case "ceka_" + Soukrome.prijemce: return "čeká na \(Soukrome.kdo)a"; case "schvaleno": return "schváleno, bez termínu"; case "naplanovano": return "naplánováno" + (ceka?.first.map { $0 == Soukrome.prijemce ? ", čeká na \(Soukrome.kdo)a" : $0 == "kontrola" ? ", čeká na kontrolu" : "" } ?? ""); default: return "neznámé" }
        }
    }
    struct Test: Equatable {
        var nazev: String, radky: [Radek], celkem: Int?
        var hotovo: Int { radky.filter(\.vyslo).count }
    }
    var id: String, nazev: String, produkt: String?, logo: String?, barva: String?, zkratka: String, maStranku: Bool, odkaz: URL?, nejblizsi: Date?
    var vyslo: [Video]?, vyjde: [Video]?, udelat: [Video]?, test: Test?
    init?(_ j: J) {
        guard let i = j.s("id") else { return nil }
        let k = j.o("ikona")
        id = i; nazev = j.s("nazev") ?? i; produkt = j.s("produkt"); logo = k.s("logo"); barva = k.s("barva"); zkratka = String((k.s("zkratka") ?? nazev).prefix(3)).uppercased()
        maStranku = j.b("ma_stranku") ?? true; odkaz = Self.odkaz(j.s("odkaz")); nejblizsi = j.cas("dalsi")
        func cast(_ k: String) -> [Video]? { j.ma(k) ? j.pole(k).enumerated().compactMap { Video($1, $0) } : nil }
        vyslo = cast("vyslo")?.sorted { ($0.kdy ?? .distantPast) > ($1.kdy ?? .distantPast) }
        vyjde = cast("vyjde")?.sorted { ($0.kdy ?? .distantFuture) < ($1.kdy ?? .distantFuture) }
        udelat = cast("ukoly")?.filter { $0.stav != "hotovo" }
        if j.ma("test") { let t = j.o("test"); test = Test(nazev: t.s("nazev") ?? "Test produktu", radky: t.pole("videa").compactMap(Radek.init).sorted { $0.c < $1.c }, celkem: j.o("souhrn").i("test_celkem")) }
    }
    static func stejna(_ a: String, _ b: String) -> Bool {
        func p(_ t: String) -> String { t.lowercased().filter { $0.isLetter || $0.isNumber } }
        let x = p(a), y = p(b); return x == y || min(x.count, y.count) > 3 && (x.hasPrefix(y) || y.hasPrefix(x))
    }
    static func najdi(_ k: String, _ v: [StrankaUgc]?) -> StrankaUgc? {
        v?.first { $0.id == k || $0.nazev == k } ?? v?.first { stejna($0.nazev, k) }
    }
    func dalsi(_ ted: Date) -> Video? { vyjde?.first { ($0.kdy ?? .distantPast) > ted } }
    var ceka: [Int] {
        var r: [Int] = []
        for o in (udelat ?? []).compactMap(\.otazka) + (vyjde ?? []).compactMap(\.otazka) + (test?.radky ?? []).filter(\.naTebe).compactMap(\.otazka) where !r.contains(o) { r.append(o) }
        return r
    }
    static func odkaz(_ t: String?) -> URL? { t.flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil } }
}
