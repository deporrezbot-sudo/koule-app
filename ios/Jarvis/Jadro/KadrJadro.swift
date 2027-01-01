import Foundation


enum Post: String, CaseIterable, Codable, Identifiable {
    case brankar = "B", obrance = "O", utocnik = "U"
    var id: String { rawValue }
    var nazev: String { switch self { case .brankar: return "Brankář"; case .obrance: return "Obránce"; case .utocnik: return "Útočník" } }
    var mnozne: String { switch self { case .brankar: return "Brankáři"; case .obrance: return "Obránci"; case .utocnik: return "Útočníci" } }
    var zkratka: String { switch self { case .brankar: return "G"; case .obrance: return "O"; case .utocnik: return "Ú" } }
}

enum Skupina: String, CaseIterable, Codable, Identifiable {
    case A, mezi = "Mezi", B, SZ, ostatni
    var id: String { rawValue }
    var nazev: String { switch self { case .A: return "Áčko"; case .mezi: return "Mezi"; case .B: return "Béčko"; case .SZ: return "Starší žáci"; case .ostatni: return "Ostatní" } }
    var zkratka: String { switch self { case .A: return "A"; case .mezi: return "M"; case .B: return "B"; case .SZ: return "SŽ"; case .ostatni: return "–" } }
}

struct Hrac: Identifiable, Equatable, Codable {
    var id: String, jmeno: String, kratce: String
    var post: Post?, skupina: Skupina?, cislo: Int?, vek: Int?
    var trenuje: Bool
    var aktivni: Bool
    var maTesty: Bool
    var verze: String?
    init(id: String, jmeno: String, kratce: String? = nil, post: Post?, skupina: Skupina?, cislo: Int? = nil, vek: Int? = nil, trenuje: Bool = true, aktivni: Bool = true, maTesty: Bool = false, verze: String? = nil) {
        self.id = id; self.jmeno = jmeno; self.kratce = kratce ?? jmeno.split(separator: " ").last.map(String.init) ?? jmeno
        self.post = post; self.skupina = skupina; self.cislo = cislo; self.vek = vek; self.trenuje = trenuje; self.aktivni = aktivni; self.maTesty = maTesty; self.verze = verze
    }
    init?(_ j: J) {
        guard let i = j.s("id") else { return nil }
        let jm = j.s("jmeno") ?? "Hráč"
        self.init(id: i, jmeno: jm, kratce: j.s("kratce") ?? j.s("prijmeni"), post: j.s("post").flatMap(Post.init), skupina: j.s("skupina").flatMap(Skupina.init), cislo: j.i("cislo"), vek: j.i("vek"),
                  trenuje: j.b("trenuje") ?? true, aktivni: j.b("aktivni") ?? true, maTesty: j.b("ma_testy") ?? false, verze: j.s("verze"))
    }
    var naTrenink: Bool { trenuje && aktivni }
    var chybiUdaje: Bool { post == nil || skupina == nil }
    var inicialy: String { String(jmeno.split(separator: " ").prefix(2).compactMap(\.first)).uppercased() }
}

enum Kadr {
    static func hledej(_ h: [Hrac], _ dotaz: String) -> [Hrac] {
        func p(_ t: String) -> String { t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ")) }
        let slova = p(dotaz).split(separator: " ")
        guard !slova.isEmpty else { return h }
        return h.filter { x in let t = p(x.jmeno); return slova.allSatisfy { t.contains($0) } }
    }
    static func serad(_ h: [Hrac]) -> [Hrac] {
        h.sorted { a, b in
            let pa = a.post.map { Post.allCases.firstIndex(of: $0)! } ?? 9, pb = b.post.map { Post.allCases.firstIndex(of: $0)! } ?? 9
            return pa != pb ? pa < pb : a.kratce.localizedStandardCompare(b.kratce) == .orderedAscending
        }
    }
    static func zmeny(_ puvodni: Hrac?, _ novy: Hrac) -> [String: Any] {
        var z: [String: Any] = [:]
        func n<T>(_ x: T?) -> Any { x.map { $0 as Any } ?? NSNull() }
        if puvodni?.jmeno != novy.jmeno { z["jmeno"] = novy.jmeno.trimmingCharacters(in: .whitespacesAndNewlines) }
        if puvodni == nil || puvodni?.post != novy.post { z["post"] = n(novy.post?.rawValue) }
        if puvodni == nil || puvodni?.skupina != novy.skupina { z["skupina"] = n(novy.skupina?.rawValue) }
        if puvodni?.vek != novy.vek { z["vek"] = n(novy.vek) }
        if puvodni?.cislo != novy.cislo { z["cislo"] = n(novy.cislo.flatMap { (0...99).contains($0) ? $0 : nil }) }
        if puvodni == nil || puvodni?.trenuje != novy.trenuje { z["trenuje"] = novy.trenuje }
        if puvodni == nil || puvodni?.aktivni != novy.aktivni { z["aktivni"] = novy.aktivni }
        return ["id": puvodni?.id ?? NSNull(), "verze": n(puvodni?.verze), "zmeny": z]
    }
}

struct KartaHrace: Equatable {
    struct Mereni: Equatable {
        var kolo: Int?, datum: String?, hodnota: Double
        init(kolo: Int?, datum: String?, hodnota: Double) { self.kolo = kolo; self.datum = datum; self.hodnota = hodnota }
    }
    struct Test: Equatable, Identifiable {
        var nazev: String, jednotka: String, vyssiLepsi: Bool?, mereni: [Mereni], poradi: Int?, z: Int?, prumer: Double?, zlepseni: Double?
        var id: String { nazev }
    }
    var hrac: Hrac, testy: [Test], akci: Int, byl: Int, omluven: Int, neprijde: Int, procent: Int?, naposledy: String?, dovednosti: [(nazev: String, uroven: Int)]
    static func == (a: KartaHrace, b: KartaHrace) -> Bool { a.hrac == b.hrac && a.testy == b.testy && a.procent == b.procent && a.akci == b.akci }
    init?(_ j: J) {
        guard let h = Hrac(j) else { return nil }
        hrac = h
        testy = j.pole("testy").map { t in
            Test(nazev: t.s("nazev") ?? "Test", jednotka: t.s("jednotka") ?? "", vyssiLepsi: t.s("lepsi").map { $0 == "vic" },
                 mereni: t.pole("mereni").compactMap { m in m.cislo("hodnota").map { Mereni(kolo: m.i("test"), datum: m.s("datum"), hodnota: $0) } },
                 poradi: t.i("poradi"), z: t.i("z"), prumer: t.cislo("prumer"), zlepseni: t.cislo("zlepseni"))
        }
        let d = j.o("dochazka")
        akci = d.i("akci") ?? 0; byl = d.i("byl") ?? 0; omluven = d.i("omluven") ?? 0; neprijde = d.i("neprijde") ?? 0; procent = d.i("procent"); naposledy = d.s("naposledy")
        dovednosti = j.pole("dovednosti").compactMap { x in x.s("nazev").map { ($0, min(10, max(1, x.i("uroven") ?? 1))) } }
    }
}


enum StavDochazky: String, Codable, CaseIterable {
    case prijde, omluven, neprijde
    var nazev: String { switch self { case .prijde: return "Přijde"; case .omluven: return "Omluven"; case .neprijde: return "Nepřijde" } }
    static func dalsi(_ s: StavDochazky?) -> StavDochazky? { switch s { case nil: return .prijde; case .prijde?: return .omluven; case .omluven?: return .neprijde; case .neprijde?: return nil } }
}

struct MistoVPetce: Codable, Equatable, Hashable { var id: String, misto: String? }

struct Petka: Codable, Equatable, Identifiable {
    var nazev: String, barva: String?, hraci: [MistoVPetce]
    var id: String { (barva ?? "") + "|" + nazev }
    static let brankari = "Brankáři"
    var jeBrankari: Bool { nazev == Self.brankari }
    init(nazev: String, barva: String?, hraci: [MistoVPetce]) { self.nazev = nazev; self.barva = barva; self.hraci = hraci }
    init(_ j: J) { nazev = j.s("nazev") ?? "Pětka"; barva = j.s("barva"); hraci = j.pole("hraci").compactMap { h in h.s("id").map { MistoVPetce(id: $0, misto: h.s("misto")) } } }
    var telo: [String: Any] { ["nazev": nazev, "barva": barva.map { $0 as Any } ?? NSNull(), "hraci": hraci.map { ["id": $0.id, "misto": $0.misto.map { $0 as Any } ?? NSNull()] as [String: Any] }] }
}

struct Dochazka: Codable, Equatable {
    var id: String?, datum: String, druh: String
    var stavy: [String: StavDochazky] = [:], dresy: [String: String] = [:], petky: [Petka] = [], uzavreno = false
    var klic: String { Self.klic(datum, druh) }
    static func klic(_ datum: String, _ druh: String) -> String { datum + "-" + druh }
    init(datum: String, druh: String) { self.datum = datum; self.druh = druh }
    init?(_ j: J) {
        guard let d = j.s("datum"), let k = j.s("druh") else { return nil }
        id = j.s("id"); datum = d; druh = k; uzavreno = j.b("uzavreno") ?? false
        stavy = j.o("stavy").d.compactMapValues { ($0 as? String).flatMap(StavDochazky.init) }
        dresy = j.o("dresy").d.compactMapValues { ($0 as? String).flatMap { $0.isEmpty ? nil : $0 } }
        petky = j.pole("petky").map(Petka.init)
    }
    func pritomni(_ h: [Hrac]) -> [Hrac] { h.filter { $0.naTrenink && stavy[$0.id] == .prijde } }
    func s(_ z: ZmenyDochazky?) -> Dochazka {
        guard let z else { return self }
        var d = self
        for (h, s) in z.stavy { d.stavy[h] = s }
        for (h, b) in z.dresy { d.dresy[h] = b }
        if let p = z.petky { d.petky = p }
        if let u = z.uzavreno { d.uzavreno = u }
        return d
    }
}

struct ZmenyDochazky: Codable, Equatable {
    var datum: String, druh: String
    var od: String?, `do`: String?
    var stavy: [String: StavDochazky?] = [:], dresy: [String: String?] = [:], petky: [Petka]?, uzavreno: Bool?
    var prazdne: Bool { stavy.isEmpty && dresy.isEmpty && petky == nil && uzavreno == nil }
    init(datum: String, druh: String, od: String? = nil, do k: String? = nil) { self.datum = datum; self.druh = druh; self.od = od; self.do = k }
    var telo: [String: Any] {
        var t: [String: Any] = ["datum": datum, "druh": druh]
        if let od { t["od"] = od }; if let k = self.do { t["do"] = k }
        if !stavy.isEmpty { t["stavy"] = stavy.mapValues { $0?.rawValue as Any? ?? NSNull() } }
        if !dresy.isEmpty { t["dresy"] = dresy.mapValues { $0 as Any? ?? NSNull() } }
        if let petky { t["petky"] = petky.map(\.telo) }
        if let uzavreno { t["uzavreno"] = uzavreno }
        return t
    }
    func bez(_ odeslane: ZmenyDochazky) -> ZmenyDochazky {
        var z = self
        for (h, s) in odeslane.stavy where z.stavy[h] == s { z.stavy[h] = nil }
        for (h, b) in odeslane.dresy where z.dresy[h] == b { z.dresy[h] = nil }
        if z.petky == odeslane.petky { z.petky = nil }
        if z.uzavreno == odeslane.uzavreno { z.uzavreno = nil }
        return z
    }
}

struct PoctyNaLede: Equatable {
    var prijde = 0, omluven = 0, neprijde = 0, nevi = 0
    var podlePostu: [Post: Int] = [:], bezPostu = 0
    var podleSkupiny: [Skupina: Int] = [:]
    init(_ h: [Hrac], _ d: Dochazka) {
        for x in h where x.naTrenink {
            switch d.stavy[x.id] {
            case .prijde?:
                prijde += 1
                if let p = x.post { podlePostu[p, default: 0] += 1 } else { bezPostu += 1 }
                if let s = x.skupina { podleSkupiny[s, default: 0] += 1 }
            case .omluven?: omluven += 1
            case .neprijde?: neprijde += 1
            case nil: nevi += 1
            }
        }
    }
    func pocet(_ p: Post) -> Int { podlePostu[p] ?? 0 }
    func upozorneni(barev: Int = 2) -> [String] {
        guard prijde > 0 else { return [] }
        var u: [String] = []
        let b = pocet(.brankar), o = pocet(.obrance)
        if b == 0 { u.append("Chybí brankář.") } else if b < barev { u.append(b == 1 ? "Jen 1 brankář – střídá obě barvy." : "Jen \(b) brankáři na \(barev) barvy.") }
        if o < 2 * barev { u.append(o == 0 ? "Žádný obránce – obranu hrají útočníci." : "Málo obránců (\(o)) – část obrany hrají útočníci.") }
        if bezPostu > 0 { u.append(Cesky.pocet(bezPostu, "hráč nemá", "hráči nemají", "hráčů nemá") + " vyplněný post.") }
        return u
    }
}


struct PravidlaDresu: Codable, Equatable {
    struct Skupina: Codable, Equatable { var barva: String, hraci: [String] }
    var skupiny: [Skupina] = [], spolu: [[String]] = [], neSpolu: [[String]] = []
    var prazdna: Bool { skupiny.allSatisfy { $0.hraci.isEmpty } && spolu.isEmpty && neSpolu.isEmpty }
    init() {}
    init(_ j: J) {
        skupiny = j.pole("skupiny").compactMap { s in s.s("barva").map { Skupina(barva: $0, hraci: s.texty("hraci")) } }
        func dvojice(_ k: String) -> [[String]] { (j.d[k] as? [Any] ?? []).compactMap { ($0 as? [Any])?.compactMap { $0 as? String } }.filter { $0.count > 1 } }
        spolu = dvojice("spolu"); neSpolu = dvojice("ne_spolu")
    }
    var telo: [String: Any] { ["skupiny": skupiny.map { ["barva": $0.barva, "hraci": $0.hraci] }, "spolu": spolu, "ne_spolu": neSpolu] }
    func barva(_ id: String) -> String? { skupiny.first { $0.hraci.contains(id) }?.barva }
}

struct RozborPravidel: Equatable {
    struct Nejasne: Equatable { var slovo: String, moznosti: [String] }
    var pravidla: PravidlaDresu, nejasne: [Nejasne], otazky: [String]
    init(_ j: J) {
        pravidla = PravidlaDresu(j.o("pravidla"))
        nejasne = j.pole("nejasne").compactMap { n in n.s("slovo").map { Nejasne(slovo: $0, moznosti: n.texty("moznosti")) } }
        otazky = j.texty("otazky")
    }
}


enum BarvaDresu {
    static let vychozi = ["modra", "zluta"]
    static let nabidka = ["modra", "zluta", "bila", "cerna", "cervena", "zelena"]
    static func nazev(_ b: String) -> String {
        switch b { case "modra": return "Modří"; case "zluta": return "Žlutí"; case "bila": return "Bílí"; case "cerna": return "Černí"; case "cervena": return "Červení"; case "zelena": return "Zelení"; default: return b.capitalized }
    }
    static func jednotne(_ b: String) -> String { switch b { case "modra": return "modrá"; case "zluta": return "žlutá"; case "bila": return "bílá"; case "cerna": return "černá"; case "cervena": return "červená"; case "zelena": return "zelená"; default: return b } }
    static func normalni(_ b: String) -> String {
        let x = b.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ")).trimmingCharacters(in: .whitespaces)
        switch x { case "blue", "modri", "modre": return "modra"; case "gold", "yellow", "zluti", "zlute": return "zluta"; case "white": return "bila"; case "black": return "cerna"; default: return x }
    }
}


enum Rozdeleni {
    enum Zpusob: String { case jakoVzdy = "jako_vzdy", nahodne }
    struct Vysledek: Equatable { var dresy: [String: String], petky: [Petka], upozorneni: [String] }
    static func mimoPost(_ m: MistoVPetce, _ h: Hrac?) -> Post? {
        guard let h, let misto = m.misto else { return nil }
        if ["LD", "RD"].contains(misto), h.post == .utocnik { return .obrance }
        if ["LW", "C", "RW"].contains(misto), h.post == .obrance { return .utocnik }
        return nil
    }

    static func dresy<G: RandomNumberGenerator>(_ zpusob: Zpusob, pritomni: [Hrac], barvy: [String], pravidla: PravidlaDresu?, minule: [String: String]? = nil, nahoda: inout G) -> [String: String] {
        guard barvy.count >= 2, !pritomni.isEmpty else { return barvy.count == 1 ? Dictionary(uniqueKeysWithValues: pritomni.map { ($0.id, barvy[0]) }) : [:] }
        let pokusu = zpusob == .nahodne && minule != nil ? 12 : 1
        var nejlepsi: [String: String] = [:]
        for _ in 0..<pokusu {
            let d = jednou(zpusob, pritomni, barvy, zpusob == .jakoVzdy ? pravidla : nil, &nahoda)
            nejlepsi = d
            guard let minule else { break }
            if !stejneSlozeni(d, minule, pritomni.map(\.id)) { break }
        }
        return nejlepsi
    }
    static func stejneSlozeni(_ a: [String: String], _ b: [String: String], _ ids: [String]) -> Bool {
        func tymy(_ d: [String: String]) -> Set<Set<String>> { Set(Dictionary(grouping: ids.filter { d[$0] != nil }) { d[$0]! }.values.map(Set.init)) }
        return tymy(a) == tymy(b)
    }
    private static func jednou<G: RandomNumberGenerator>(_ zpusob: Zpusob, _ pritomni: [Hrac], _ barvy: [String], _ pravidla: PravidlaDresu?, _ nahoda: inout G) -> [String: String] {
        let ids = Set(pritomni.map(\.id)), podle = Dictionary(uniqueKeysWithValues: pritomni.map { ($0.id, $0) })
        var dresy: [String: String] = [:]
        var jednotky: [[String]] = []
        var vJednotce = Set<String>()
        for s in pravidla?.spolu ?? [] {
            let c = s.filter { ids.contains($0) && !vJednotce.contains($0) }
            if c.count > 1 { jednotky.append(c); vJednotce.formUnion(c) }
        }
        for h in pritomni where !vJednotce.contains(h.id) { jednotky.append([h.id]) }
        var volne: [[String]] = []
        for j in jednotky {
            if let b = j.lazy.compactMap({ pravidla?.barva($0) }).first(where: { barvy.contains($0) }) { for i in j { dresy[i] = b } } else { volne.append(j) }
        }
        volne.shuffle(using: &nahoda)
        func vaha(_ j: [String]) -> Int { (j.contains { podle[$0]?.post == .brankar } ? 100 : 0) + j.count * 10 + (j.contains { podle[$0]?.post == .obrance } ? 5 : 0) }
        volne.sort { vaha($0) > vaha($1) }
        let ne = pravidla?.neSpolu ?? []
        for j in volne {
            var kandidati: [(String, Int)] = []
            for b in barvy {
                var zk = dresy; for i in j { zk[i] = b }
                let konflikt = ne.contains { par in let v = par.filter { ids.contains($0) }; return v.count > 1 && Set(v.compactMap { zk[$0] }).count < v.compactMap({ zk[$0] }).count }
                kandidati.append((b, nerovnovaha(zk, pritomni, barvy) + (konflikt ? 10_000 : 0)))
            }
            let min = kandidati.map(\.1).min()!
            let nej = kandidati.filter { $0.1 == min }.map(\.0)
            let b = nej.randomElement(using: &nahoda)!
            for i in j { dresy[i] = b }
        }
        return dresy
    }
    static func nerovnovaha(_ dresy: [String: String], _ hraci: [Hrac], _ barvy: [String]) -> Int {
        func rozptyl(_ f: (Hrac) -> Bool) -> Int {
            let c = barvy.map { b in hraci.filter { dresy[$0.id] == b && f($0) }.count }
            return (c.max() ?? 0) - (c.min() ?? 0)
        }
        func kvadrat(_ x: Int) -> Int { x * x }
        return 1000 * kvadrat(rozptyl { $0.post == .brankar })
            + 40 * kvadrat(rozptyl { $0.post == .obrance }) + 40 * kvadrat(rozptyl { $0.post == .utocnik || $0.post == nil })
            + 20 * kvadrat(rozptyl { $0.skupina == .A }) + 20 * kvadrat(rozptyl { $0.skupina == .B }) + 5 * kvadrat(rozptyl { $0.skupina == .mezi || $0.skupina == .SZ || $0.skupina == .ostatni })
            + 10 * kvadrat(rozptyl { _ in true })
    }

    static func petky(barva: String, _ hraci: [Hrac]) -> [Petka] {
        var out: [Petka] = []
        let bran = hraci.filter { $0.post == .brankar }
        if !bran.isEmpty { out.append(Petka(nazev: Petka.brankari, barva: barva, hraci: bran.map { MistoVPetce(id: $0.id, misto: "G") })) }
        func poradi(_ h: Hrac) -> Int { switch h.skupina { case .A?: return 0; case .mezi?: return 1; case .B?: return 2; case .SZ?: return 3; case .ostatni?, nil: return 4 } }
        var o = hraci.filter { $0.post == .obrance }.sorted { poradi($0) < poradi($1) }
        var u = hraci.filter { $0.post == .utocnik || $0.post == nil }.sorted { poradi($0) < poradi($1) }
        let n = o.count + u.count
        guard n > 0 else { return out }
        var pocet = max(1, n / 5)
        let navic = n - 5 * pocet
        if n >= 5, navic > pocet, navic >= 3 { pocet += 1 }
        var p = (0..<pocet).map { _ in [MistoVPetce]() }
        for i in 0..<pocet {
            for m in ["LD", "RD"] { if let x = o.first { o.removeFirst(); p[i].append(.init(id: x.id, misto: m)) } }
        }
        for i in 0..<pocet {
            for m in ["LW", "C", "RW"] { if let x = u.first { u.removeFirst(); p[i].append(.init(id: x.id, misto: m)) } }
        }
        for i in 0..<pocet {
            for m in ["LD", "RD"] where !p[i].contains(where: { $0.misto == m }) { if let x = u.popLast() { p[i].append(.init(id: x.id, misto: m)) } }
            for m in ["LW", "C", "RW"] where !p[i].contains(where: { $0.misto == m }) { if let x = o.popLast() { p[i].append(.init(id: x.id, misto: m)) } }
        }
        var i = 0
        for x in o + u { p[i % pocet].append(.init(id: x.id, misto: nil)); i += 1 }
        let mista = ["LD", "RD", "LW", "C", "RW"]
        for k in p.indices { p[k].sort { (mista.firstIndex(of: $0.misto ?? "") ?? 9) < (mista.firstIndex(of: $1.misto ?? "") ?? 9) } }
        out += p.enumerated().map { Petka(nazev: "\($0.offset + 1). pětka", barva: barva, hraci: $0.element) }
        return out
    }

    static func vse<G: RandomNumberGenerator>(_ zpusob: Zpusob, pritomni: [Hrac], barvy: [String], pravidla: PravidlaDresu?, minule: [String: String]? = nil, nahoda: inout G) -> Vysledek {
        let d = dresy(zpusob, pritomni: pritomni, barvy: barvy, pravidla: pravidla, minule: minule, nahoda: &nahoda)
        return Vysledek(dresy: d, petky: petkyVse(d, pritomni, barvy), upozorneni: upozorneni(d, pritomni, barvy))
    }
    static func petkyVse(_ d: [String: String], _ pritomni: [Hrac], _ barvy: [String]) -> [Petka] {
        barvy.flatMap { b in petky(barva: b, pritomni.filter { d[$0.id] == b }) }
    }
    static func upozorneni(_ d: [String: String], _ pritomni: [Hrac], _ barvy: [String]) -> [String] {
        var u: [String] = []
        let b = pritomni.filter { $0.post == .brankar }
        if b.isEmpty { u.append("Chybí brankář.") } else if b.count == 1, barvy.count > 1 { u.append("Jen 1 brankář – střídá obě barvy.") }
        else { for x in barvy where !b.contains(where: { d[$0.id] == x }) { u.append("\(BarvaDresu.nazev(x)) nemají brankáře.") } }
        let bez = pritomni.filter { d[$0.id] == nil }.count
        if bez > 0 { u.append(Cesky.pocet(bez, "přítomný nemá", "přítomní nemají", "přítomných nemá") + " barvu.") }
        return u
    }
    static func prohod(_ a: String, _ b: String, dresy: inout [String: String], petky: inout [Petka]) {
        let da = dresy[a], db = dresy[b]
        dresy[a] = db; dresy[b] = da
        for i in petky.indices {
            for k in petky[i].hraci.indices {
                if petky[i].hraci[k].id == a { petky[i].hraci[k].id = b } else if petky[i].hraci[k].id == b { petky[i].hraci[k].id = a }
            }
        }
    }
    static func presun(_ id: String, do barva: String, dresy: inout [String: String], petky: inout [Petka]) {
        dresy[id] = barva
        for i in petky.indices { petky[i].hraci.removeAll { $0.id == id } }
        petky.removeAll { $0.hraci.isEmpty }
        if let i = petky.lastIndex(where: { $0.barva == barva && !$0.jeBrankari }) { petky[i].hraci.append(.init(id: id, misto: nil)) }
        else { petky.append(Petka(nazev: "1. pětka", barva: barva, hraci: [.init(id: id, misto: nil)])) }
    }
    static func doplnit(_ pritomni: [Hrac], barvy: [String], dresy: [String: String], petky: [Petka]) -> (dresy: [String: String], petky: [Petka]) {
        let ids = Set(pritomni.map(\.id))
        var d = dresy.filter { ids.contains($0.key) }
        var p = petky.map { var x = $0; x.hraci.removeAll { !ids.contains($0.id) }; return x }.filter { !$0.hraci.isEmpty }
        for h in pritomni where d[h.id] == nil {
            let b = barvy.min { a, c in var x = d; x[h.id] = a; var y = d; y[h.id] = c; return nerovnovaha(x, pritomni, barvy) < nerovnovaha(y, pritomni, barvy) } ?? barvy[0]
            d[h.id] = b
            if h.post == .brankar {
                if let i = p.firstIndex(where: { $0.barva == b && $0.jeBrankari }) { p[i].hraci.append(.init(id: h.id, misto: "G")) } else { p.insert(Petka(nazev: Petka.brankari, barva: b, hraci: [.init(id: h.id, misto: "G")]), at: 0) }
            } else if let i = p.lastIndex(where: { $0.barva == b && !$0.jeBrankari }) { p[i].hraci.append(.init(id: h.id, misto: nil)) }
            else { p.append(Petka(nazev: "1. pětka", barva: b, hraci: [.init(id: h.id, misto: nil)])) }
        }
        return (d, p)
    }
}

struct Nahoda: RandomNumberGenerator {
    private var s: UInt64
    init(_ semeno: UInt64) { s = semeno &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
}


struct PrehledTestu: Equatable {
    struct Test: Equatable, Identifiable { var nazev: String, jednotka: String, vicLepsi: Bool?, hracu: Int; var id: String { nazev } }
    struct Mereni: Equatable {
        var kolo: Int?, datum: String?, hodnota: Double
        init(kolo: Int?, datum: String?, hodnota: Double) { self.kolo = kolo; self.datum = datum; self.hodnota = hodnota }
    }
    var testy: [Test], hraci: [String: [String: [Mereni]]]
    init(testy: [Test], hraci: [String: [String: [Mereni]]]) { self.testy = testy; self.hraci = hraci }
    init(_ j: J) {
        testy = j.pole("testy").compactMap { t in t.s("nazev").map { Test(nazev: $0, jednotka: t.s("jednotka") ?? "", vicLepsi: t.s("lepsi").map { $0 == "vic" }, hracu: t.i("hracu") ?? 0) } }
        var h: [String: [String: [Mereni]]] = [:]
        for (id, x) in j.o("hraci").d {
            let o = J(x)
            var m: [String: [Mereni]] = [:]
            for (n, _) in o.d { m[n] = o.pole(n).compactMap { y in y.cislo("hodnota").map { Mereni(kolo: y.i("test"), datum: y.s("datum"), hodnota: $0) } } }
            h[id] = m
        }
        hraci = h
    }
    func mereni(_ hrac: String, _ test: String) -> [Mereni] {
        (hraci[hrac]?[test] ?? []).sorted { ($0.datum ?? "", $0.kolo ?? 0) < ($1.datum ?? "", $1.kolo ?? 0) }
    }
    func zlepseni(_ hrac: String, _ test: Test) -> Double? {
        let m = mereni(hrac, test.nazev)
        guard m.count > 1, let a = m.first?.hodnota, let b = m.last?.hodnota, let vic = test.vicLepsi else { return nil }
        return vic ? b - a : a - b
    }
    func poradi(_ test: Test, mezi ids: Set<String>? = nil) -> [(hrac: String, hodnota: Double)] {
        let x = hraci.compactMap { (id, _) -> (String, Double)? in
            guard ids?.contains(id) ?? true, let p = mereni(id, test.nazev).last else { return nil }
            return (id, p.hodnota)
        }
        return x.sorted { test.vicLepsi == false ? $0.1 < $1.1 : $0.1 > $1.1 }.map { ($0.0, $0.1) }
    }
    static func cislo(_ x: Double, _ jednotka: String) -> String {
        if jsouMinuty(jednotka) { let s = Int((abs(x) * 60).rounded()); return (x < 0 && s > 0 ? "−" : "") + "\(s / 60):" + String(format: "%02d", s % 60) }
        let f = NumberFormatter(); f.locale = Locale(identifier: "cs_CZ"); f.maximumFractionDigits = 2; f.minimumFractionDigits = 0
        return (f.string(from: NSNumber(value: x)) ?? "\(x)") + (jednotka.isEmpty ? "" : " " + jednotka)
    }
    static func jsouMinuty(_ jednotka: String) -> Bool { ["min", "min.", "minuty", "minut", "m:ss", "min:s"].contains(jednotka.trimmingCharacters(in: .whitespaces).lowercased()) }
    static func cti(_ t: String, _ jednotka: String) -> Double? {
        guard jsouMinuty(jednotka) else { return cti(t) }
        let d = t.split(separator: ":", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        func cele(_ x: String) -> Int? { x.isEmpty ? 0 : x.allSatisfy { ("0"..."9").contains($0) } && x.count < 4 ? Int(x) : nil }
        guard (1...2).contains(d.count), d.contains(where: { !$0.isEmpty }), let m = cele(d[0]), let s = d.count == 2 ? cele(d[1]) : 0, s < 60, m + s > 0 else { return nil }
        return Double(m) + Double(s) / 60
    }
    static func casti(_ t: String) -> (min: String, sek: String) { let d = t.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init); return (d.first ?? "", d.count > 1 ? d[1] : "") }
    static func spoj(_ min: String, _ sek: String) -> String { min.isEmpty && sek.isEmpty ? "" : sek.isEmpty ? min : min + ":" + sek }
    static func cti(_ t: String) -> Double? { Double(t.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")).flatMap { $0.isFinite ? $0 : nil } }
}

struct NavrhDresu: Codable, Equatable {
    var dresy: [String: String], petky: [Petka], upozorneni: [String], zTelefonu: Bool
    var rucne = false
    static func uklid(_ n: [String: NavrhDresu], od den: String) -> [String: NavrhDresu] { n.filter { $0.key.prefix(10) >= den } }
}


struct ChybaOdeslani: Equatable { var text: String, trvala: Bool }

extension Chyba {
    var trvala: Bool { switch self { case .text, .konflikt, .neumi, .klic: return true; default: return false } }
}

struct FrontaDochazky: Equatable {
    var zmeny: [String: ZmenyDochazky] = [:]
    private(set) var posila: Set<String> = []
    private(set) var chyby: [String: ChybaOdeslani] = [:]
    init(_ zmeny: [String: ZmenyDochazky] = [:]) { self.zmeny = zmeny.filter { !$0.value.prazdne } }

    mutating func zmen(_ klic: String, vychozi: ZmenyDochazky, _ f: (inout ZmenyDochazky) -> Void) {
        var z = zmeny[klic] ?? vychozi
        f(&z)
        zmeny[klic] = z.prazdne ? nil : z
        chyby[klic] = nil
    }
    mutating func zacni(_ klic: String) -> ZmenyDochazky? {
        guard !posila.contains(klic), let z = zmeny[klic], !z.prazdne else { return nil }
        posila.insert(klic)
        return z
    }
    @discardableResult mutating func uspech(_ klic: String, _ odeslane: ZmenyDochazky) -> Bool {
        posila.remove(klic); chyby[klic] = nil
        guard let zbytek = zmeny[klic]?.bez(odeslane) else { return false }
        zmeny[klic] = zbytek.prazdne ? nil : zbytek
        return !zbytek.prazdne
    }
    mutating func neuspech(_ klic: String, _ chyba: ChybaOdeslani) {
        posila.remove(klic)
        if zmeny[klic] != nil { chyby[klic] = chyba }
    }
    mutating func pust(_ klic: String) { posila.remove(klic) }
    mutating func zahod(_ klic: String) { zmeny[klic] = nil; chyby[klic] = nil }
    var kOdeslani: [String] { zmeny.keys.filter { !posila.contains($0) && chyby[$0]?.trvala != true }.sorted() }
    var odlozena: FrontaDochazky { FrontaDochazky(zmeny) }
}

enum StavNacteni: Equatable {
    case nacitam
    case znamo
    case neznamo
    static func zjisti(maKopii: Bool, chyba: Bool) -> StavNacteni { maKopii ? .znamo : chyba ? .neznamo : .nacitam }
}

struct KonceptTestu: Codable, Equatable {
    var test: String?, nazev = "", jednotka = "", datum = "", hodnoty: [String: String] = [:]
    var prazdny: Bool { hodnoty.values.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty } }
    var klic: String { test ?? "" }
    var vyplneno: Int { hodnoty.values.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count }
}
