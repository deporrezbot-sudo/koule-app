import Foundation

struct Penize: Equatable {
    struct Kredit: Identifiable, Equatable { var id: String, nazev: String, ucet: String?, zustatek: String?, jednotka: String, zjisteno: Date?, zdroj: String?, duvod: String? }
    struct Predplatne: Identifiable, Equatable { var id: String, sluzba: String, ucet: String?, castka: String?, mena: String?, obdobi: String?, platba: Date?, zrusene: Bool, zjisteno: Date?, zdroj: String? }
    struct Faktura: Identifiable, Equatable {
        enum Stav: Equatable { case zaplaceno, ceka, nevim }
        var id: String, cislo: String?, kdo: String?, vydana: Bool, castka: String?, mena: String?, vystaveno: Date?, splatnost: Date?, stav: Stav, zaplaceno: Date?, zjisteno: Date?, zdroj: String?
    }
    var kredity: [Kredit], predplatna: [Predplatne], faktury: [Faktura]
    var vyhrady: [String: String]
    init(_ j: J) {
        kredity = j.pole("kredity").compactMap { x in
            guard let i = x.s("id") else { return nil }
            return Kredit(id: i, nazev: x.s("nazev") ?? "Kredity", ucet: x.s("ucet"), zustatek: x.cas("zjisteno") == nil ? nil : x.s("zustatek"), jednotka: x.s("jednotka") ?? "", zjisteno: x.cas("zjisteno"), zdroj: x.s("zdroj"), duvod: x.s("duvod"))
        }
        predplatna = j.pole("predplatna").compactMap { x in
            guard let i = x.s("id"), let s = x.s("sluzba") else { return nil }
            let ma = x.cas("zjisteno") != nil
            return Predplatne(id: i, sluzba: s, ucet: x.s("ucet"), castka: ma ? x.s("castka") : nil, mena: x.s("mena"), obdobi: x.s("obdobi"), platba: ma ? x.cas("dalsi_platba") : nil, zrusene: x.s("stav") == "zrusene", zjisteno: x.cas("zjisteno"), zdroj: x.s("zdroj"))
        }
        faktury = j.pole("faktury").compactMap { x in
            guard let i = x.s("id") else { return nil }
            let ma = x.cas("zjisteno") != nil
            return Faktura(id: i, cislo: x.s("cislo"), kdo: x.s("kdo"), vydana: x.s("smer") == "vydana", castka: ma ? x.s("castka") : nil, mena: x.s("mena"), vystaveno: x.cas("vystaveno"), splatnost: x.cas("splatnost"),
                           stav: !ma ? .nevim : x.s("stav") == "zaplaceno" ? .zaplaceno : x.s("stav") == "ceka" ? .ceka : .nevim, zaplaceno: x.cas("zaplaceno"), zjisteno: x.cas("zjisteno"), zdroj: x.s("zdroj"))
        }.sorted { ($0.vystaveno ?? .distantPast) > ($1.vystaveno ?? .distantPast) }
        vyhrady = [:]
        for k in ["kredity", "predplatna", "faktury"] {
            let z = j.o("zdroje").o(k)
            if z.s("stav") != "ok" { vyhrady[k] = z.s("veta") ?? "Teď to nejde zjistit." }
        }
    }
    func prijde(_ ted: Date) -> [Predplatne] { predplatna.filter { !$0.zrusene && $0.platba.map { Cas.dnu(od: ted, do: $0) >= 0 } ?? false }.sorted { ($0.platba!, $0.sluzba) < ($1.platba!, $1.sluzba) } }
    func bezData(_ ted: Date) -> [Predplatne] { let p = Set(prijde(ted).map(\.id)); return predplatna.filter { !$0.zrusene && !p.contains($0.id) }.sorted { $0.sluzba < $1.sluzba } }
    var zrusene: [Predplatne] { predplatna.filter(\.zrusene).sorted { $0.sluzba < $1.sluzba } }

    static func castka(_ t: String?, _ mena: String?) -> String? {
        guard let t else { return nil }
        let m = mena.map { ["CZK": "Kč", "EUR": "€", "USD": "$", "GBP": "£", "kr": "kreditů"][$0] ?? $0 }
        return cislo(t) + (m.map { "\u{a0}" + $0 } ?? "")
    }
    static func cislo(_ t: String) -> String {
        let minus = t.hasPrefix("-"), c = (minus ? String(t.dropFirst()) : t).split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard (1...2).contains(c.count), c.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }) else { return t }
        var cele = ""
        for (i, z) in c[0].enumerated() { if i > 0, (c[0].count - i) % 3 == 0 { cele += "\u{a0}" }; cele.append(z) }
        return (minus ? "−" : "") + cele + (c.count == 2 ? "," + c[1] : "")
    }
}
extension Ucet { init(_ p: Penize.Predplatne) { sluzba = p.sluzba; email = p.ucet; platba = p.platba; cislo = p.id } }
