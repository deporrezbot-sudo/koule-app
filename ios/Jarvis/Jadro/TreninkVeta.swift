import Foundation

enum TreninkVeta {
    enum Druh: String, Codable, Equatable {
        case rozbrusleni, brusleni, dovednost, souboj, hra, brankar, kondice, vyjeti, pauza, vysvetleni, neznamy, organizace
        var vaha: Double {
            switch self {
            case .rozbrusleni, .brusleni: return 8
            case .dovednost, .neznamy: return 10
            case .souboj, .hra: return 12
            case .brankar, .organizace: return 0
            case .kondice: return 6
            case .vyjeti: return 4
            case .pauza: return 2
            case .vysvetleni: return 3
            }
        }
        var pevny: Bool { [.pauza, .vysvetleni, .brankar, .organizace].contains(self) }
    }

    struct Moznost: Equatable, Codable, Identifiable {
        var text: String
        var nazev: String
        var druh: Druh?
        var akce: String?
        var id: String { text }
    }
    struct Otazka: Equatable, Codable {
        var text: String
        var moznosti: [Moznost] = []
        var druh: String?
    }
    static let dlouhe = 25

    struct Cvik: Identifiable, Equatable, Codable {
        var id = UUID()
        var puvodni: String
        var nazev: String?
        var doplnky: [String] = []
        var druh: Druh
        var cast: CastTreninku
        var minuty = 0
        var pevneMinuty = false
        var opakovani = ""
        var pomucky: [String] = []
        var otazka: Otazka?
        var nakres: String?
        var castZVety = false
        var stanoviste = false
        var dlouheOK = false

        var popis: String {
            guard let nazev else { return TreninkVeta.velke(puvodni) }
            return doplnky.isEmpty ? nazev : nazev + " – " + doplnky.joined(separator: ", ")
        }
        var radek: PlanTreninku.Radek { .init(popis: popis, opakovani: opakovani, minuty: minuty > 0 ? String(minuty) : "") }
    }

    struct Rozepsane: Codable, Equatable {
        var text: String
        var rucniDelka: Int?
        var vysledek: Vysledek
        static func nacti(_ d: Data, text: String) -> Rozepsane? {
            (try? JSONDecoder().decode(Rozepsane.self, from: d)).flatMap { $0.text == text && !$0.vysledek.cviky.isEmpty ? $0 : nil }
        }
    }

    struct Vysledek: Equatable, Codable {
        var cviky: [Cvik] = []
        var delka: Int
        var delkaZVety = false
        var otazek: Int { cviky.filter { $0.otazka != nil }.count }
        var soucet: Int { cviky.map(\.minuty).reduce(0, +) }
        var pomucky: [String] { TreninkVeta.sjednot(cviky.flatMap(\.pomucky)) }
        var upozorneni: String? {
            let s = soucet
            if cviky.isEmpty { return nil }
            if s > delka { return "Cvičení mají dohromady \(s) min, trénink je na \(delka) min." }
            if s < delka { return "Nerozděleno \(delka - s) min z \(delka)." }
            return nil
        }

        func plan(k puvodnimu: PlanTreninku = PlanTreninku()) -> PlanTreninku {
            var p = PlanTreninku()
            for c in CastTreninku.allCases { p[c] = cviky.filter { $0.cast == c }.map(\.radek) }
            let mam = puvodni(puvodnimu.pomucky)
            let nove = pomucky.filter { x in !mam.contains { TreninkVeta.holy($0) == TreninkVeta.holy(x) } }
            p.pomucky = (mam + nove).joined(separator: ", ")
            return p
        }
        private func puvodni(_ t: String) -> [String] { t.split(whereSeparator: { $0 == "," || $0 == ";" }).map { PlanTreninku.orez(String($0)) }.filter { !$0.isEmpty } }

        mutating func odpovez(_ id: UUID, _ m: Moznost) {
            guard let i = cviky.firstIndex(where: { $0.id == id }) else { return }
            if m.akce == "nechat" { cviky[i].dlouheOK = true; cviky[i].otazka = nil; return }
            if m.akce == "rozdelit" {
                cviky[i].dlouheOK = true; cviky[i].otazka = nil
                var d = Cvik(puvodni: cviky[i].popis + " (2. část)", druh: cviky[i].druh, cast: cviky[i].cast, otazka: Otazka(text: "Co bude ve druhé části? Napiš cvičení, nebo to nech."))
                d.dlouheOK = true; d.stanoviste = cviky[i].stanoviste
                if cviky[i].pevneMinuty { let m = cviky[i].minuty; cviky[i].minuty = m / 2; d.minuty = m - m / 2; d.pevneMinuty = true }
                cviky.insert(d, at: i + 1); rozdel(); return
            }
            cviky[i].nazev = m.nazev; cviky[i].otazka = nil
            if let d = m.druh { cviky[i].druh = d; cviky[i].pomucky = TreninkVeta.sjednot(cviky[i].pomucky + TreninkVeta.pomuckyPro(d)) }
            rozdel()
        }
        mutating func upresni(_ id: UUID, _ text: String) {
            guard let i = cviky.firstIndex(where: { $0.id == id }) else { return }
            let t = PlanTreninku.orez(text); guard !t.isEmpty else { return }
            var n = TreninkVeta.poznej(t, cast: cviky[i].cast, prvni: i == 0, posledni: i == cviky.count - 1) ?? Cvik(puvodni: t, druh: .neznamy, cast: cviky[i].cast)
            if n.nazev == nil || n.otazka?.moznosti.isEmpty == true { n.nazev = TreninkVeta.velke(t); n.otazka = nil }
            n.id = cviky[i].id; n.cast = cviky[i].cast; n.castZVety = cviky[i].castZVety
            if cviky[i].pevneMinuty { n.minuty = cviky[i].minuty; n.pevneMinuty = true }
            if n.opakovani.isEmpty { n.opakovani = cviky[i].opakovani }
            cviky[i] = n; rozdel()
        }
        mutating func nechej(_ id: UUID) {
            guard let i = cviky.firstIndex(where: { $0.id == id }) else { return }
            if cviky[i].nazev == nil { cviky[i].nazev = TreninkVeta.velke(cviky[i].puvodni) }
            cviky[i].otazka = nil
        }
        mutating func minuty(_ id: UUID, _ m: Int) {
            guard let i = cviky.firstIndex(where: { $0.id == id }) else { return }
            cviky[i].minuty = max(0, min(240, m)); cviky[i].pevneMinuty = true; rozdel()
        }
        mutating func presun(_ id: UUID, do c: CastTreninku) {
            guard let i = cviky.firstIndex(where: { $0.id == id }) else { return }
            var x = cviky.remove(at: i); x.cast = c; x.castZVety = true
            let za = cviky.lastIndex { $0.cast.poradi <= c.poradi }.map { $0 + 1 } ?? 0
            cviky.insert(x, at: za)
        }
        mutating func prevezmi(_ stary: Vysledek) {
            var pouzite = Set<UUID>()
            for i in cviky.indices {
                guard let s = stary.cviky.first(where: { !pouzite.contains($0.id) && $0.puvodni == cviky[i].puvodni && $0.druh != .organizace }) else { continue }
                pouzite.insert(s.id)
                let sCastiZVety = cviky[i].castZVety
                let zvetyMinuty = cviky[i].pevneMinuty
                cviky[i].id = s.id
                if s.nazev != cviky[i].nazev || s.otazka != cviky[i].otazka { cviky[i].nazev = s.nazev; cviky[i].otazka = s.otazka; cviky[i].druh = s.druh; cviky[i].doplnky = s.doplnky; cviky[i].pomucky = s.pomucky }
                if s.pevneMinuty, !zvetyMinuty { cviky[i].minuty = s.minuty; cviky[i].pevneMinuty = true }
                if s.castZVety, !sCastiZVety, s.cast != cviky[i].cast { cviky[i].cast = s.cast; cviky[i].castZVety = true }
                cviky[i].dlouheOK = s.dlouheOK
            }
            if let o = stary.cviky.first(where: { $0.druh == .organizace }), let i = cviky.firstIndex(where: { $0.druh == .organizace }) { cviky[i].id = o.id }
            rozdel()
        }
        mutating func smaz(_ id: UUID) { cviky.removeAll { $0.id == id }; rozdel() }
        mutating func delka(_ m: Int) { delka = max(5, min(240, m)); rozdel() }

        mutating func rozdel() {
            let volne = cviky.indices.filter { !cviky[$0].pevneMinuty && !cviky[$0].druh.pevny }
            for i in cviky.indices where !cviky[i].pevneMinuty && cviky[i].druh.pevny { cviky[i].minuty = Int(cviky[i].druh.vaha) }
            let pevne = cviky.indices.filter { !volne.contains($0) }.map { cviky[$0].minuty }.reduce(0, +)
            if !volne.isEmpty {
                let zbyva = max(0, delka - pevne)
                let vahy = cviky.map { $0.stanoviste ? 10 : $0.druh.vaha }; let vaha: (Int) -> Double = { vahy[$0] }
                let zap = volne.filter { cviky[$0].cast == .zapracovani }, ostatni = volne.filter { cviky[$0].cast != .zapracovani }
                let strop = min(15, Int((Double(delka) * 0.25).rounded())), vse = volne.map(vaha).reduce(0, +)
                let zapNaivne = Double(zbyva) * zap.map(vaha).reduce(0, +) / max(vse, 0.001)
                if !ostatni.isEmpty, !zap.isEmpty, zapNaivne > Double(strop) {
                    let pevneZap = cviky.indices.filter { cviky[$0].cast == .zapracovani && !volne.contains($0) }.map { cviky[$0].minuty }.reduce(0, +)
                    let z = max(0, min(zbyva, strop - pevneZap))
                    rozdel(zap, z, vahy); rozdel(ostatni, zbyva - z, vahy)
                } else { rozdel(volne, zbyva, vahy) }
                let st = volne.filter { cviky[$0].stanoviste }
                if st.count > 1 {
                    let suma = st.map { cviky[$0].minuty }.reduce(0, +), x = suma / st.count, zbytek = suma - x * st.count
                    for i in st { cviky[i].minuty = x }
                    if zbytek > 0 { if let j = volne.last(where: { !cviky[$0].stanoviste && cviky[$0].cast != .zapracovani }) ?? volne.last(where: { !cviky[$0].stanoviste }) { cviky[j].minuty += zbytek } else { cviky[st[0]].minuty += zbytek } }
                }
            }
            let st = cviky.filter(\.stanoviste)
            for i in cviky.indices where cviky[i].druh == .organizace {
                cviky[i].nazev = "Rozdělení do \(st.count) skupin – stanoviště" + (st.first.map { $0.minuty > 0 ? ", střídání po \($0.minuty) min" : "" } ?? "")
            }
            for i in cviky.indices where cviky[i].druh != .organizace {
                let m = cviky[i].minuty
                if cviky[i].otazka?.druh == "dlouhe", m <= TreninkVeta.dlouhe || cviky[i].dlouheOK { cviky[i].otazka = nil }
                if m > TreninkVeta.dlouhe, !cviky[i].dlouheOK, cviky[i].otazka == nil || cviky[i].otazka?.druh == "dlouhe" {
                    cviky[i].otazka = Otazka(text: "\(m) min v jednom cvičení. Rozdělit na dvě, nebo nechat?", moznosti: [Moznost(text: "Rozdělit", nazev: "", akce: "rozdelit"), Moznost(text: "Nechat", nazev: "", akce: "nechat")], druh: "dlouhe")
                }
            }
        }
        private mutating func rozdel(_ kde: [Int], _ zbyva: Int, _ vahy: [Double]) {
            guard !kde.isEmpty else { return }
            let w = kde.map { vahy[$0] }, suma = max(w.reduce(0, +), 0.001)
            let presne = w.map { Double(zbyva) * $0 / suma }
            var cele = presne.map { Int($0.rounded(.down)) }
            var navic = zbyva - cele.reduce(0, +)
            for k in presne.indices.sorted(by: { presne[$0] - Double(cele[$0]) > presne[$1] - Double(cele[$1]) }) where navic > 0 { cele[k] += 1; navic -= 1 }
            for (k, i) in kde.enumerated() { cviky[i].minuty = cele[k] }
        }
    }


    static func rozloz(_ text: String, delka: Int?) -> Vysledek {
        let useky = rozdel(text)
        var v = Vysledek(delka: delka.flatMap { (5...240).contains($0) ? $0 : nil } ?? 60)
        var cast: CastTreninku = .zapracovani, zacalo = false, stanoviste: Int?, naStanovistich = false
        var jenRozbrusleni = true
        for (n, u) in useky.enumerated() {
            var t = cisla(u.holy)
            if let d = delkaLedu(t) {
                v.delka = d; v.delkaZVety = true
                t = PlanTreninku.orez(rx(delkaVzor).stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: " "))
                if zbytek(t, bez: nil).isEmpty { continue }
            }
            var hint: CastTreninku?
            if has(t, #"\b(zacn\w*|zacin\w*|zacatek|zacatku|nejdriv|nejdrive|nejprve|uvodem|na\s+uvod|rozjeti\s+na\s+zacatek)\b"#) { hint = .zapracovani }
            if has(t, #"\bhlavni\w*\b"#) { hint = .hlavniCast }
            if has(t, #"\b(stanovist\w*|ve\s+skupinach|po\s+skupinach|na\s+skupiny|rozdel\w*(\s+se)?(\s+na)?\s+(\d|skupin\w*|dve|tri|ctyri))"#) { hint = .rozdeleniSkupin }
            if has(t, #"\b(na\s+konec|nakonec|na\s+zaver|zaverem|konec|koncime|skoncime|zaverecn\w*)\b"#) { hint = .zaverecnaCast }
            if let h = hint, !(h == .zapracovani && zacalo && cast != .zapracovani) { cast = h == .rozdeleniSkupin ? .hlavniCast : h; naStanovistich = h == .rozdeleniSkupin }
            let posledni = n == useky.count - 1
            guard var c = poznej(u.puvodni, cast: cast, prvni: !zacalo, posledni: posledni, hint: hint, holy: t, jenRozbrusleni: jenRozbrusleni) else {
                if hint == .rozdeleniSkupin { stanoviste = v.cviky.count }
                continue
            }
            if hint == .rozdeleniSkupin { stanoviste = nil }
            c.castZVety = hint != nil
            if naStanovistich {
                if [.hra, .kondice, .vyjeti].contains(c.druh) { naStanovistich = false }
                else if ![.pauza, .vysvetleni].contains(c.druh) { c.stanoviste = true; c.cast = .hlavniCast; if c.opakovani.isEmpty { c.opakovani = "střídání" } }
            }
            if c.cast.poradi > cast.poradi, c.druh != .pauza, c.druh != .vysvetleni { cast = c.cast }
            if ![.rozbrusleni, .brusleni, .pauza, .vysvetleni].contains(c.druh) { jenRozbrusleni = false }
            zacalo = true
            v.cviky.append(c)
        }
        if let s = v.cviky.firstIndex(where: \.stanoviste) { v.cviky.insert(Cvik(puvodni: "stanoviště", nazev: "Rozdělení do skupin – stanoviště", druh: .organizace, cast: .rozdeleniSkupin), at: s); stanoviste = nil }
        if let s = stanoviste {
            v.cviky.insert(Cvik(puvodni: "stanoviště", nazev: nil, druh: .neznamy, cast: .rozdeleniSkupin, otazka: Otazka(text: "Co bude na stanovištích? Napiš cvičení, třeba „přihrávky, střelba, slalom“.")), at: s)
        }
        v.rozdel()
        return v
    }

    static func poznej(_ puvodni: String, cast: CastTreninku, prvni: Bool, posledni: Bool, hint: CastTreninku? = nil, holy: String? = nil, jenRozbrusleni: Bool = true) -> Cvik? {
        let t = holy ?? cisla(Self.holy(puvodni))
        let p = ukaz(puvodni)
        var c = Cvik(puvodni: p, druh: .neznamy, cast: cast)
        if let m = first(t, #"(\d+(?:[.,]\d+)?)\s*(?:min\w*|')"#).flatMap({ Double($0.replacingOccurrences(of: ",", with: ".")) }), m > 0, m <= 240 { c.minuty = Int(m.rounded()); c.pevneMinuty = true }
        c.opakovani = opakovani(t)
        if let z = zkus(t) {
            c.nazev = z.nazev; c.druh = z.druh; c.doplnky = z.doplnky; c.pomucky = z.pomucky; c.otazka = z.otazka; c.nakres = z.nakres
        } else {
            let zbyva = zbytek(t, bez: nil)
            if zbyva.isEmpty { return nil }
            c.otazka = Otazka(text: "Tohle neznám. Co se v tom dělá? Napiš to jinak, nebo to nech, jak je.")
        }
        if c.druh == .brusleni, c.nazev == "Bruslení" {
            if prvni || hint == .zapracovani { c.nazev = "Rozbruslení"; c.druh = .rozbrusleni }
            else { c.otazka = Otazka(text: "Jaké bruslení?", moznosti: [
                Moznost(text: "Vpřed", nazev: "Bruslení vpřed"), Moznost(text: "Vzad", nazev: "Jízda vzad"),
                Moznost(text: "Starty a zastavení", nazev: "Starty a zastavení"), Moznost(text: "Po hranách", nazev: "Jízda po hranách")]) }
        }
        c.cast = castPro(c.druh, ted: cast, hint: hint, prvni: prvni, posledni: posledni, jenRozbrusleni: jenRozbrusleni)
        return c
    }

    private static func castPro(_ d: Druh, ted: CastTreninku, hint: CastTreninku?, prvni: Bool, posledni: Bool, jenRozbrusleni: Bool) -> CastTreninku {
        if let hint { return hint == .zapracovani && !prvni && !jenRozbrusleni ? ted : hint }
        func aspon(_ c: CastTreninku) -> CastTreninku { ted.poradi >= c.poradi ? ted : c }
        switch d {
        case .rozbrusleni: return ted
        case .brusleni: return prvni ? .zapracovani : aspon(.hlavniCast)
        case .brankar: return ted == .zapracovani ? .zapracovani : aspon(.hlavniCast)
        case .organizace: return .rozdeleniSkupin
        case .dovednost, .souboj, .neznamy: return aspon(.hlavniCast)
        case .hra: return posledni && !prvni ? .zaverecnaCast : aspon(.hlavniCast)
        case .kondice, .vyjeti: return prvni ? aspon(.hlavniCast) : .zaverecnaCast
        case .pauza, .vysvetleni: return ted
        }
    }


    struct Zasah { var nazev: String?; var druh: Druh; var doplnky: [String] = []; var pomucky: [String] = []; var otazka: Otazka?; var nakres: String? }

    static let puky = "puky", kuzely = "kužely", rozlisovaky = "rozlišováky"
    static func pomuckyPro(_ d: Druh) -> [String] { d == .hra ? [puky, rozlisovaky] : [] }

    static func zkus(_ t: String) -> Zasah? {
        func mod(_ m: [(String, String)]) -> [String] { m.filter { has(t, $0.0) }.map(\.1) }
        let sPukem = #"\bs\s+(pukem|puky|kotoucem|hokejkou)\b|vedeni\w*\s+puk|\bs\s+vedenim"#, bezPuku = #"\bbez\s+(puku|puk|kotouce)\b"#

        if has(t, #"prohazovac\w*"#) { return Zasah(nazev: nil, druh: .dovednost, otazka: Otazka(text: "Co se dělá při prohazovačce? Napiš jednou větou.")) }
        if has(t, #"stahovac\w*"#) { return Zasah(nazev: nil, druh: .dovednost, otazka: Otazka(text: "Co se dělá při stahovačce? Napiš jednou větou.")) }
        if has(t, #"\bu\s+hodin\b"#) { return Zasah(nazev: nil, druh: .dovednost, otazka: Otazka(text: "Kde jsou „hodiny“ a co se u nich dělá? Napiš jednou větou.")) }

        if has(t, #"zapasov\w*\s+rozcvick\w*|rozcvick\w*\s+jako\s+pred\s+zapasem|predzapasov\w*"#) { return Zasah(nazev: "Zápasová rozcvička", druh: .rozbrusleni, pomucky: [puky], nakres: nil) }

        let hra = has(t, #"\b(hr[aouy]|hrat|hraji|hrajem\w*|hrani|hrou|zapas\w*|hricka|hricku)\b"#)
        let nm = nNaM(t)
        let maly = #"\b(na\s+mal\w*|mal\w*\s+(hr\w*|hrist\w*|prostor\w*|branky|brank\w*)|malem\s+prostoru|v\s+pasmu|napric|pres\s+sirku|na\s+tretin\w*|na\s+polovin\w*|na\s+pul\s+hrist\w*)\b"#
        if let (a, b) = nm, hra || has(t, maly) {
            return Zasah(nazev: "Hra \(a) na \(b) v malém prostoru", druh: .hra, doplnky: mod([(#"napric|pres\s+sirku"#, "napříč pásmem"), (#"tretin"#, "na třetiny"), (#"malych?\s+brank|male\s+branky|malé\s+brank"#, "na malé branky")]), pomucky: [puky, rozlisovaky])
        }
        if has(t, maly) && (hra || has(t, #"\bna\s+mal\w*\b"#)) {
            let d = mod([(#"napric|pres\s+sirku|v\s+pasmu"#, "v pásmu napříč"), (#"tretin"#, "na třetiny"), (#"polovin|pul\s+hrist|pulk"#, "na polovinu hřiště")])
            let o = d.isEmpty ? Otazka(text: "Hra na malé hřiště: v pásmu napříč, nebo na třetiny?", moznosti: [Moznost(text: "V pásmu napříč", nazev: "Hra na malé hřiště – v pásmu napříč"), Moznost(text: "Na třetiny", nazev: "Hra na malé hřiště – na třetiny"), Moznost(text: "Na polovinu", nazev: "Hra na malé hřiště – na polovinu hřiště")]) : nil
            return Zasah(nazev: "Hra na malé hřiště", druh: .hra, doplnky: d, pomucky: [puky, rozlisovaky], otazka: o)
        }
        if has(t, #"\bna\s+velk\w*|\bvelk\w*\s+(hr\w*|hrist\w*)|pres\s+cel\w*\s+hrist\w*|na\s+cel\w*\s+hrist\w*"#) || (hra && has(t, #"\bzapas\w*\b"#)) {
            return Zasah(nazev: has(t, #"\bzapas(?!ov)\w*"#) ? "Zápas (hra na velké hřiště)" : "Hra na velké hřiště", druh: .hra, pomucky: [puky, rozlisovaky])
        }
        if hra, nm == nil, !has(t, #"\b(prihr|nahr|strel|brusl)"#) {
            return Zasah(nazev: "Hra", druh: .hra, pomucky: [puky, rozlisovaky], otazka: Otazka(text: "Hra na malé, nebo na velké hřiště?", moznosti: [Moznost(text: "Na malé", nazev: "Hra na malé hřiště", druh: .hra), Moznost(text: "Na velké", nazev: "Hra na velké hřiště", druh: .hra)]))
        }

        if let (a, b) = nm {
            let nazev: String, nakres: String?
            switch (a, b) {
            case (1, 0): nazev = "Nájezd 1 na 0"; nakres = "najezd"
            case (_, 0): nazev = "Útok \(a) na 0"; nakres = nil
            case (1, 1): nazev = "Souboj 1 na 1"; nakres = "jedenNaJedna"
            case let (x, y) where x > y: nazev = "Přečíslení \(x) na \(y)"; nakres = (x, y) == (2, 1) ? "dvaNaJedna" : (x, y) == (3, 2) ? "triNaDva" : nil
            case let (x, y) where x == y: nazev = "Souboj \(x) na \(y)"; nakres = nil
            default: nazev = "Oslabení \(a) na \(b)"; nakres = nil
            }
            let d = mod([(#"\bz\s+modr\w*"#, "start z modré"), (#"\bz\s+cerven\w*|\bod\s+cerven\w*|\bze\s+stred\w*|\bod\s+stred\w*"#, "start z červené"), (#"\bz\s+roh\w*"#, "start z rohu"), (#"\bz\s+brankov\w*"#, "start z brankové"),
                         (#"napada\w*"#, "obránce napadá"), (#"couva\w*|jede\s+vzad|pozadu"#, "obránce couvá"), (#"pasivn\w*"#, "pasivní obránce"), (#"navrat\w*"#, "s návratem do obrany"),
                         (#"\bbez\s+strel\w*"#, "bez střely"), (#"(?<!bez\s)\b(strel\w*|zakonc\w*|strili\w*|na\s+branku)\b"#, "zakončení střelou"), (#"doraz\w*"#, "s dorážkou")])
            return Zasah(nazev: nazev, druh: .souboj, doplnky: d.contains("bez střely") ? d.filter { $0 != "zakončení střelou" } : d, pomucky: [puky], nakres: nakres)
        }
        if has(t, #"najezd\w*|samostatn\w*\s+najezd"#) { return Zasah(nazev: "Nájezdy 1 na 0", druh: .souboj, doplnky: mod([(#"klick\w*"#, "s kličkou"), (#"\bz\s+cerven\w*|\bze\s+stred\w*"#, "ze středu")]), pomucky: [puky], nakres: "najezd") }

        if has(t, #"rozchyt\w*|rozstril\w*|brankar\w*\s+(rozcvick|rozstrel|rozchyt)\w*"#) { return Zasah(nazev: "Rozchytání brankáře", druh: .brankar, doplnky: ["souběžně se zapracováním"], pomucky: [puky]) }
        if has(t, #"tecov\w*"#) { return Zasah(nazev: "Tečování střel", druh: .dovednost, pomucky: [puky]) }
        if has(t, #"doraz\w*"#) { return Zasah(nazev: "Dorážky", druh: .dovednost, pomucky: [puky]) }
        if has(t, #"\bclon\w*"#) { return Zasah(nazev: "Clonění brankáře", druh: .dovednost, pomucky: [puky]) }
        if has(t, #"\b(strel\w*|strilen\w*|strilet|strili\w*|strilime)\b"#) {
            var n = "Střelba na branku"
            if has(t, #"z\s+prvni"#) { n = "Střelba z první" } else if has(t, #"z\s+pohybu|z\s+jizdy|za\s+jizdy|v\s+jizde|v\s+pohybu"#) { n = "Střelba z pohybu" }
            let d = mod([(#"zapest\w*"#, "zápěstím"), (#"svih\w*"#, "švihem"), (#"priklep\w*|golfak\w*"#, "příklepem"), (#"bekhend\w*"#, "bekhendem"), (#"\bz\s+modr\w*|od\s+modr\w*"#, "od modré"), (#"\bze?\s+slot\w*|\bslot\w*"#, "ze slotu"), (#"\bz\s+kruh\w*|z\s+buly"#, "z kruhů")])
            return Zasah(nazev: n, druh: .dovednost, doplnky: d, pomucky: [puky])
        }

        if has(t, #"rychlostn\w*\s+vstup\w*|vstup\w*\s+do\s+(utocn\w*\s+)?pasma"#) { return Zasah(nazev: "Rychlostní vstup do pásma kolem kruhů", druh: .dovednost, pomucky: [puky]) }
        if has(t, #"rozehr\w*|vyvez\w*|vyvaz\w*\s+puk|vyjezd\w*\s+z\s+(obran\w*|pasm\w*)"#) { return Zasah(nazev: "Rozehrávka – vyvezení puku z obranného pásma", druh: .dovednost, pomucky: [puky]) }
        if has(t, #"napadan\w*|forc[h]?ek\w*|forecheck\w*"#) { return Zasah(nazev: "Napadání (forčeking)", druh: .souboj, pomucky: [puky]) }
        if has(t, #"bekc[h]?ek\w*|backcheck\w*|navrat\w*\s+do\s+obran\w*|vraceni\s+do\s+obran\w*"#) { return Zasah(nazev: "Návrat do obrany (bekčeking)", druh: .souboj, pomucky: [puky]) }
        if has(t, #"\bprechod\w*"#) { return Zasah(nazev: "Přechod z obrany do útoku", druh: .souboj, pomucky: [puky]) }
        if has(t, #"vhazov\w*|\bbuly\b|\bbulik\w*"#) { return Zasah(nazev: "Vhazování", druh: .dovednost, pomucky: [puky]) }

        if has(t, #"nahraj\w*\s+a\s+jed\w*|nacasov\w*"#) { return Zasah(nazev: "Nahraj a jeď (přihrávka do jízdy a načasování)", druh: .dovednost, pomucky: [puky], nakres: "nahrajAJed") }
        let prihr = #"\b(prihr\w*|nahrav\w*|nahravk\w*|nahraj\w*|nahrat|pasy|pasik\w*|pasov\w*)\b"#
        if has(t, prihr) {
            let n = has(t, #"o\s+mantinel\w*|od\s+mantinel\w*|pres\s+mantinel\w*"#) ? "Přihrávka o mantinel" : "Přihrávky"
            var d = mod([(#"ve\s+dvojic\w*|po\s+dvojic\w*|ve\s+dvou\b|v\s+paru|\b2\s+a\s+2\b"#, "ve dvojicích"), (#"ve\s+trojic\w*|po\s+trojic\w*|ve\s+trech\b"#, "ve trojicích"),
                         (#"v\s+pohybu|za\s+jizdy|do\s+jizdy|v\s+jizde|z\s+jizdy"#, "v pohybu"), (#"na\s+miste|z\s+mista"#, "na místě"), (#"z\s+prvni"#, "z první"), (#"prijem\w*|prijim\w*"#, "příjem")])
            let f = has(t, #"forhend\w*"#), b = has(t, #"bekhend\w*"#)
            if f && b { d.append("forhendem i bekhendem") } else if f { d.append("forhendem") } else if b { d.append("bekhendem") }
            return Zasah(nazev: n, druh: .dovednost, doplnky: d, pomucky: [puky])
        }

        if has(t, #"kondic\w*|do\s+selhan\w*|do\s+vycerpan\w*|dokud\s+(nepadnou|vydrz\w*|muzou)|sebevrah\w*|\bbehy?\s+mezi\s+car"#) {
            return Zasah(nazev: has(t, #"selhan|vycerpan|nepadnou|vydrz"#) ? "Kondice do selhání" : "Kondiční bruslení", druh: .kondice)
        }
        if has(t, #"slalom\w*|kuzel\w*|kuzl\w*|kuzelk\w*"#) {
            var d = mod([(sPukem, "s vedením puku"), (bezPuku, "bez puku"), (#"\bvzad\b|pozadu"#, "jízdou vzad"), (#"preslap\w*|preklad\w*|prelozen\w*"#, "s přešlapováním")])
            if d.contains("s vedením puku") { d.removeAll { $0 == "bez puku" } }
            return Zasah(nazev: "Slalom mezi kužely", druh: .brusleni, doplnky: d, pomucky: [kuzely] + (d.contains("s vedením puku") ? [puky] : []), nakres: "slalom")
        }
        if has(t, #"klick\w*|klicko\w*"#) { return Zasah(nazev: "Kličky s pukem", druh: .dovednost, pomucky: [puky]) }
        if has(t, #"vedeni\w*\s+puk\w*|vest\s+puk|prace\s+s\s+puk\w*|hokejkov\w*\s+technik\w*|technik\w*\s+s\s+puk\w*|stickhandl\w*|vedeni\s+kotouc\w*"#) { return Zasah(nazev: "Vedení puku", druh: .dovednost, pomucky: [puky]) }
        if has(t, #"osmick\w*"#) { return Zasah(nazev: "Osmička kolem kruhů", druh: .brusleni, doplnky: mod([(sPukem, "s vedením puku"), (#"\bvzad\b|pozadu"#, "jízdou vzad")]), pomucky: has(t, sPukem) ? [puky] : []) }
        if has(t, #"\bkolec(ka|ko|ek|kach)\b|kolem\s+kruh\w*|kruhy\s+pro\s+vhaz\w*"#) { return Zasah(nazev: "Kolečka kolem kruhů pro vhazování", druh: .brusleni, doplnky: mod([(sPukem, "s vedením puku"), (#"\bvzad\b|pozadu"#, "jízdou vzad")]), pomucky: has(t, sPukem) ? [puky] : []) }
        if has(t, #"\bhran(y|ach|ami|u|a)\b|vnejsi\w*\s+hran|vnitrni\w*\s+hran"#) {
            let i = has(t, #"vnitrni"#), o = has(t, #"vnejsi"#)
            return Zasah(nazev: "Jízda po hranách", druh: .brusleni, doplnky: (i && o) || (!i && !o) ? [] : [i ? "vnitřní" : "vnější"] + mod([(sPukem, "s pukem")]))
        }
        if has(t, #"preslap\w*|preklad\w*|prelozen\w*|prekladan\w*|crossover\w*"#) { return Zasah(nazev: has(t, #"\bvzad\b|pozadu|couv"#) ? "Přešlapování jízdou vzad" : "Přešlapování v oblouku", druh: .brusleni, doplnky: mod([(sPukem, "s pukem")]), pomucky: has(t, sPukem) ? [puky] : []) }
        if has(t, #"obratnost\w*"#) { return Zasah(nazev: "Obratnost", druh: .brusleni, otazka: Otazka(text: "Jaká obratnost?", moznosti: [Moznost(text: "Slalom", nazev: "Obratnost – slalom mezi kužely"), Moznost(text: "Obraty", nazev: "Obratnost – obraty a změny směru"), Moznost(text: "Starty a zastavení", nazev: "Obratnost – starty a zastavení")])) }
        if has(t, #"\bobrat\w*|otock\w*|zmen\w*\s+smer\w*|otaceni\w*"#) { return Zasah(nazev: "Změna směru (obraty)", druh: .brusleni, doplnky: mod([(sPukem, "s pukem")])) }
        if has(t, #"\bstart\w*|zastav\w*|brzd\w*|\bvyjezd\w*"#) { return Zasah(nazev: "Starty a zastavení", druh: .brusleni, doplnky: mod([(#"na\s+100"#, "na 100 %"), (sPukem, "s pukem")])) }
        if has(t, #"sprint\w*|rychlostn\w*\s+brusl\w*|na\s+rychlost|na\s+100"#) { return Zasah(nazev: "Rychlostní bruslení (sprinty)", druh: .brusleni, doplnky: mod([(#"na\s+100"#, "na 100 %")])) }
        if has(t, #"jedn\w*\s+noz\w*|po\s+jedne\b|na\s+1\s+noz\w*"#) { return Zasah(nazev: "Jízda na jedné noze (rovnováha)", druh: .brusleni) }
        if has(t, #"vyskok\w*|vyskak\w*|\bskok\w*|\bskak\w*|preskok\w*|preskak\w*"#) { return Zasah(nazev: "Výskoky za jízdy", druh: .brusleni) }
        if has(t, #"za\s+brank\w*|kolem\s+brank\w*|objet\w*\s+brank\w*|objizd\w*\s+brank\w*"#) { return Zasah(nazev: "Jízda za branku (objetí branky)", druh: .brusleni, doplnky: mod([(sPukem, "s pukem")]), pomucky: has(t, sPukem) ? [puky] : []) }
        if has(t, #"\b(vzad|pozadu|couvan\w*|couvat)\b"#) { return Zasah(nazev: "Jízda vzad", druh: .brusleni, doplnky: mod([(sPukem, "s pukem")])) }
        if has(t, #"stafet\w*|\bsoutez\w*|\bzavod\w*"#) { return Zasah(nazev: "Štafeta", druh: .kondice, pomucky: [kuzely]) }
        if has(t, #"vyjet\w*|vyjizden\w*|volne\s+brusl\w*|vybrusl\w*|uklidnen\w*|vyklus\w*"#) { return Zasah(nazev: "Vyjetí (volné bruslení)", druh: .vyjeti) }
        if has(t, #"protaz\w*|strec\w*|strech\w*"#) { return Zasah(nazev: "Protažení", druh: .vyjeti) }
        if has(t, #"pauz\w*|napit\w*|\bpiti\b|pitn\w*|oddech\w*"#) { return Zasah(nazev: "Pauza na pití", druh: .pauza) }
        if has(t, #"vysvetl\w*|rozbor\w*|\bporad\w*|brief\w*|ukazk\w*\s+cvicen\w*"#) { return Zasah(nazev: "Vysvětlení cvičení", druh: .vysvetleni) }
        if has(t, #"dokola|kolem\s+(hrist\w*|mantinel\w*)|podel\s+mantinel\w*"#) { return Zasah(nazev: "Bruslení dokola", druh: .rozbrusleni, doplnky: mod([(sPukem, "s pukem"), (#"\bvzad\b|pozadu"#, "jízdou vzad")]), pomucky: has(t, sPukem) ? [puky] : []) }
        if has(t, #"rozbrusl\w*|rozjet\w*|rozjezd\w*|rozcvick\w*|zahrat\w*|zahrivac\w*"#) { return Zasah(nazev: "Rozbruslení", druh: .rozbrusleni, doplnky: mod([(sPukem, "s pukem")]), pomucky: has(t, sPukem) ? [puky] : []) }
        if has(t, #"\bbrusl\w*"#) { return Zasah(nazev: "Bruslení", druh: .brusleni, doplnky: mod([(sPukem, "s pukem")])) }
        return nil
    }

    static func nNaM(_ t: String) -> (Int, Int)? {
        guard let m = rx(#"(?<![\d,.])(\d)\s*(?:na|proti|vs|v|:|-)\s*(\d)(?![\d,.]|\s*min)"#).firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
              let a = Range(m.range(at: 1), in: t), let b = Range(m.range(at: 2), in: t), let x = Int(t[a]), let y = Int(t[b]), x >= 1, x <= 5, y <= 5 else { return nil }
        return (x, y)
    }


    struct Usek: Equatable { var puvodni: String; var holy: String }

    static func rozdel(_ text: String) -> [Usek] {
        let (h, mapa) = holyMapa(text)
        let znaky = Array(text)
        let oddel = rx(#"(?<!\d)[,;.!?:\n]+(?!\d)|[,;!?\n]+|\s+-\s+|\s+–\s+|\b(?:a\s+)?(?:pak|potom|pote|nasledne|dale|dal|jeste|taky|pak\s+jeste|potom\s+jeste)\b|(?=\b(?:na\s+konec|nakonec|na\s+zaver|zaverem|na\s+zacatek|nejdriv|nejprve|hlavni\s+cast|v\s+hlavni)\b)"#)
        var kusy: [(Int, Int)] = [], od = 0
        let hs = h as NSString
        for m in oddel.matches(in: h, range: NSRange(location: 0, length: hs.length)) {
            if m.range.location > od { kusy.append((od, m.range.location)) }
            od = max(od, m.range.location + m.range.length)
        }
        if od < hs.length { kusy.append((od, hs.length)) }
        var vysledek: [Usek] = []
        for (a, b) in kusy {
            let kus = hs.substring(with: NSRange(location: a, length: b - a)) as NSString
            var casti: [(Int, Int)] = [], z = 0
            for m in rx(#"\s+(?:a|i|a\s+taky|a\s+potom)\s+"#).matches(in: kus as String, range: NSRange(location: 0, length: kus.length)) {
                casti.append((z, m.range.location)); z = m.range.location + m.range.length
            }
            casti.append((z, kus.length))
            var spojene: [(Int, Int)] = []
            for c in casti {
                let t = cisla(kus.substring(with: NSRange(location: c.0, length: c.1 - c.0)))
                let cvik = zkus(t) != nil
                if let posledni = spojene.last {
                    let predchozi = cisla(kus.substring(with: NSRange(location: posledni.0, length: posledni.1 - posledni.0)))
                    let spolu = cisla(kus.substring(with: NSRange(location: posledni.0, length: c.1 - posledni.0)))
                    if cvik, let z = zkus(predchozi), z.nazev == nil || z.nazev != zkus(t)?.nazev, !pevneSpojeni(spolu) { spojene.append(c) } else { spojene[spojene.count - 1].1 = c.1 }
                } else { spojene.append(c) }
            }
            for c in spojene {
                let x = a + c.0, y = a + c.1
                let holyKus = PlanTreninku.orez(hs.substring(with: NSRange(location: x, length: y - x)))
                guard !holyKus.isEmpty else { continue }
                let o1 = mapa[x], o2 = y < mapa.count ? mapa[y] : znaky.count
                vysledek.append(Usek(puvodni: PlanTreninku.orez(String(znaky[o1..<max(o1, o2)])), holy: holyKus))
            }
        }
        return vysledek
    }
    private static func pevneSpojeni(_ t: String) -> Bool { has(t, #"nahraj\w*\s+a\s+jed\w*|prihrav\w*\s+a\s+nacasov\w*|start\w*\s+a\s+zastav\w*|vnejsi\w*\s+a\s+vnitrni|vnitrni\w*\s+a\s+vnejsi|forhend\w*\s+a\s+bekhend|bekhend\w*\s+a\s+forhend|s\s+pukem\s+a\s+bez|bez\s+puku\s+a\s+s"#) }

    static func holyMapa(_ text: String) -> (String, [Int]) {
        var h = "", mapa: [Int] = []
        for (i, ch) in text.enumerated() {
            let f = String(ch).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ")).lowercased()
            let z: Character = f.count == 1 && f.unicodeScalars.allSatisfy(\.isASCII) ? Character(f) : ch == "'" || ch == "’" ? "'" : ch == "×" ? "x" : " "
            h.append(z); mapa.append(i)
        }
        return (h, mapa)
    }
    static func holy(_ t: String) -> String { holyMapa(t).0 }

    static func cisla(_ t: String) -> String {
        var s = " " + t.lowercased() + " "
        let slova: [(String, String)] = [
            (#"hodinu\s+a\s+ctvrt|hodina\s+a\s+ctvrt|5\s*\/\s*4\s+hodiny"#, "75 min"), (#"hodinu\s+a\s+pul|hodina\s+a\s+pul|1,5\s+hodiny"#, "90 min"), (#"tri\s+ctvrte\s+hodiny|3\s*\/\s*4\s+hodiny"#, "45 min"),
            (#"pul\s*hodiny|pulhodin\w*"#, "30 min"), (#"ctvrt\s*hodiny|ctvrthodin\w*"#, "15 min"), (#"\b(hodinu|hodina|hodinovy|1\s+hodinu|1\s+hodina)\b"#, "60 min"),
            (#"\bdvacet\s+pet\b"#, "25"), (#"\bdvacet\b"#, "20"), (#"\btricet\b"#, "30"), (#"\bpatnact\w*\b"#, "15"), (#"\bdvanact\w*\b"#, "12"), (#"\bdeset\w*\b"#, "10"), (#"\bosm\b"#, "8"), (#"\bsedm\b"#, "7"), (#"\bsest\b"#, "6"), (#"\bpet\b"#, "5"),
            (#"\bjedenkrat\b"#, "1x"), (#"\bdvakrat\b"#, "2x"), (#"\btrikrat\b"#, "3x"), (#"\bctyrikrat\b"#, "4x"), (#"\bpetkrat\b"#, "5x"), (#"\bsestkrat\b"#, "6x"),
            (#"\b(jeden|jednoho|jednomu|jedna|jednu|jednim|jednomu)\b"#, "1"), (#"\b(dva|dve|dvou|dvema)\b"#, "2"), (#"\b(tri|trech|trem|tremi)\b"#, "3"), (#"\b(ctyri|ctyrech|ctyrem)\b"#, "4"),
            (#"(\d)\s*[x×]\s*(?=\d)"#, "$1 na ")]
        for (vzor, za) in slova { s = rx(vzor).stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: za) }
        return PlanTreninku.orez(s)
    }

    static let delkaVzor = #"\b(?:(?:led\w*|trenink\w*)(?:\s+(?:mame|mam|je|bude|ma|trva))?|mame|mam|celkem|trva)\s+(?:jen\s+|asi\s+|celkem\s+)?(?:na\s+)?(\d{2,3})\s*min\w*(?:\s+ledu|\s+na\s+ledu|\s+celkem)?|\b(\d{2,3})\s*min\w*\s+(?:ledu|na\s+ledu|celkem)\b"#
    static func delkaLedu(_ t: String) -> Int? {
        guard let x = rx(delkaVzor).firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
        let r = [1, 2].compactMap { Range(x.range(at: $0), in: t) }.first
        guard let r, let m = Int(t[r]), (20...240).contains(m) else { return nil }
        return m
    }

    static func zbytek(_ t: String, bez vzor: String?) -> String {
        var s = t
        if let vzor { s = rx(vzor).stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: " ") }
        let vata: Set<String> = ["a", "i", "pak", "potom", "tak", "no", "takze", "zacnem", "zacneme", "zacnu", "zacinam", "zaciname", "budem", "budeme", "dame", "dam", "si", "se", "udelame", "udelam", "jdem", "jdeme", "pojedem", "pojedeme", "jedem", "jedeme", "delame", "budou", "kluci", "deti", "hraci", "nejdriv", "nejdrive", "nejprve", "na", "konec", "nakonec", "zaver", "zaverem", "zacatek", "zacatku", "hlavni", "cast", "casti", "castí", "jeste", "taky", "tam", "to", "je", "bude", "s", "v", "ve", "do", "z", "ze", "u", "k", "pro", "ted", "min", "minut", "minuty", "minutek", "x", "mame", "mam", "led", "ledu", "trenink", "treninku", "celkem", "asi", "jen", "hotovo", "diky", "vse", "vsechno", "ok", "dobre", "stanoviste", "stanovistich", "stanovist", "skupinach", "skupiny", "skupin", "rozdelime", "rozdelit", "rozdeleni", "po", "kazdy", "kazde", "tom", "uvod", "uvodem", "tohle", "ty", "toho", "koncime", "skoncime", "zaverecna", "zaverecnou", "chci", "chtel", "bych", "bychom", "by", "nam", "me", "mi", "ja", "my", "dneska", "dnes", "zitra", "pondeli", "utery", "streda", "ctvrtek", "patek", "jo", "jasne", "super", "dik", "ahoj", "cau", "nic", "vic", "zbytek", "zbytku"]
        return s.split { !$0.isLetter }.map(String.init).filter { !vata.contains($0) && $0.count > 1 }.joined(separator: " ")
    }

    static func opakovani(_ t: String) -> String {
        if let l = first(t, #"(\d+)\s*x\s*(?:z\s+)?(?:l|leve|leva|vlevo|zleva)\b"#), let p = first(t, #"(\d+)\s*x\s*(?:z\s+)?(?:p|prave|prava|vpravo|zprava)\b"#) { return "\(l)× L / \(p)× P" }
        if let n = first(t, #"(?<![\d])(\d+)\s*x\b"#) { return n + "×" }
        if let n = first(t, #"(\d+)\s*(?:serie|serii|opakovani|kola|kol)\b"#) { return n + " " + (Int(n) ?? 0 >= 5 ? "sérií" : "série") }
        return ""
    }


    static func ukaz(_ t: String) -> String {
        var s = PlanTreninku.orez(t)
        let uvod = rx(#"^(?:(?:a|i|pak|potom|tak|no|takze|a\s+pak|a\s+potom)\s+)+"#, velka: true)
        s = uvod.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "")
        return s
    }
    static func velke(_ t: String) -> String { let s = ukaz(t); return s.prefix(1).uppercased() + s.dropFirst() }
    static func sjednot(_ x: [String]) -> [String] { var v: [String] = []; for i in x where !v.contains(i) { v.append(i) }; return v }

    nonisolated(unsafe) private static var rxCache: [String: NSRegularExpression] = [:]
    private static let rxZamek = NSLock()
    static func rx(_ vzor: String, velka: Bool = false) -> NSRegularExpression {
        let k = (velka ? "i:" : "") + vzor
        rxZamek.lock(); defer { rxZamek.unlock() }
        if let r = rxCache[k] { return r }
        let r = try! NSRegularExpression(pattern: vzor, options: velka ? [.caseInsensitive] : [])
        rxCache[k] = r; return r
    }
    static func has(_ t: String, _ vzor: String) -> Bool { rx(vzor).firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
    static func first(_ t: String, _ vzor: String) -> String? {
        guard let m = rx(vzor).firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: t) else { return nil }
        return String(t[r])
    }
}

extension CastTreninku {
    var poradi: Int { CastTreninku.allCases.firstIndex(of: self) ?? 0 }
}
