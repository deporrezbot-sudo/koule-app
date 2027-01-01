import Foundation

struct StavWidgetu: Codable, Equatable {
    var kdy: Date, zapsano: Date
    var otazky = 0, videa = 0, kredity = 0, jenPC = 0
    var jenPCZname = true
    var zdravi: StavKarty = .nevim, nadpis = ""
    var prvni: [Vec]?
    struct Vec: Codable, Equatable {
        var id: Int, nazev: String, druh: String
        var odkaz: URL { URL(string: "jarvis://vec/otazka/\(id)") ?? StavWidgetu.schvalit }
        init(_ o: Otazka) {
            id = o.id; druh = o.oVideu ? "video" : o.oKreditech ? "kredity" : "otázka"
            nazev = o.agent.hasPrefix("Hokej") ? "Otázka k hokeji" : StavWidgetu.nazev(o)
        }
    }
    static func nazev(_ o: Otazka) -> String {
        if o.oKreditech { return o.ucel.flatMap { $0.isEmpty ? nil : Tajne.zakryj($0) } ?? "Žádost o kredity" }
        let r = o.text.split(separator: "\n").first.map(String.init) ?? o.text
        let bez = ["Schválit video: ", "Schválit video "].first(where: r.hasPrefix).map { String(r.dropFirst($0.count)) } ?? r
        return String(Tajne.zakryj(bez.replacingOccurrences(of: "**", with: "")).prefix(90))
    }

    static let plati: TimeInterval = 3600

    init(otazky o: [Otazka], jenPC: Int, jenPCZname: Bool, souhrn: Souhrn, kdy: Date, ted: Date) {
        self.kdy = kdy; zapsano = ted
        videa = o.filter(\.oVideu).count; kredity = o.filter(\.oKreditech).count; otazky = o.count - videa - kredity
        self.jenPC = jenPC; self.jenPCZname = jenPCZname; zdravi = souhrn.celkem; nadpis = souhrn.nadpis; prvni = o.prefix(2).map(Vec.init)
    }
    init?(prehled p: J, zdravi z: J?, ted: Date) {
        guard p.d["otazky"] is [Any] else { return nil }
        let zd = z.map(Zdravi.init) ?? Zdravi()
        self.init(otazky: p.pole("otazky").compactMap(Otazka.init), jenPC: p.i("v_okne") ?? 0, jenPCZname: p.ma("v_okne"),
                  souhrn: .spocitej(zd, spojeno: true, zastaveno: p.b("zastaveno") ?? false, ted: ted), kdy: min(p.cas("data_z") ?? ted, zd.dataZ ?? ted), ted: ted)
    }

    var celkem: Int { otazky + videa + kredity + jenPC }
    func prosly(_ ted: Date) -> Bool { let s = ted.timeIntervalSince(kdy); return s >= Self.plati || s < -300 }
    func cerstvy(_ ted: Date) -> Bool { (0..<60).contains(ted.timeIntervalSince(zapsano)) && !prosly(ted) }
    func stejny(_ s: StavWidgetu) -> Bool { var a = self; a.kdy = s.kdy; a.zapsano = s.zapsano; return a == s }

    func pocet(_ ted: Date) -> Int? { prosly(ted) || (celkem == 0 && !jenPCZname) ? nil : celkem }
    func stav(_ ted: Date) -> StavKarty { prosly(ted) ? .nevim : zdravi }
    func veta(_ ted: Date) -> String { prosly(ted) ? "Nevím, jestli vše jede" : Cesky.porrez(nadpis) }
    func kratce(_ ted: Date) -> String { switch stav(ted) { case .chyba: return Cesky.porrez(nadpis); case .pozor: return "Pozor"; case .ok: return "Jede"; case .nevim: return "Nevím" } }
    func cas(_ ted: Date) -> String { Cas.dnu(od: kdy, do: ted) == 0 ? Cas.hodiny(kdy) : Cas.datum(kdy) + " " + Cas.hodiny(kdy) }

    static func ceka(_ n: Int?) -> String { n.map { $0 == 0 ? "na tebe nečeká" : (2...4).contains($0) ? "čekají na tebe" : "čeká na tebe" } ?? "co na tebe čeká" }
    static func veci(_ n: Int?) -> String { n.map { $0 == 0 ? "Nic nečeká" : Cesky.pocet($0, "věc", "věci", "věcí") + ((2...4).contains($0) ? " čekají" : " čeká") } ?? "Nevím, co čeká" }
    static func otazek(_ n: Int) -> String { Cesky.otazek(n) }
    static func videi(_ n: Int) -> String { Cesky.pocet(n, "video", "videa", "videí") }
    static func zadosti(_ n: Int) -> String { Cesky.pocet(n, "žádost", "žádosti", "žádostí") }
    func rozpis(_ ted: Date) -> String {
        guard pocet(ted) != nil else { return "" }
        return [otazky > 0 ? Self.otazek(otazky) : nil, videa > 0 ? Self.videi(videa) : nil, kredity > 0 ? Self.zadosti(kredity) : nil, jenPC > 0 ? "\(jenPC) na PC" : nil].compactMap { $0 }.joined(separator: " · ")
    }
    func cil(_ ted: Date) -> URL { (pocet(ted) ?? 0) > 0 ? prvni?.first?.odkaz ?? Self.schvalit : Self.dnes }
    static let schvalit = URL(string: "jarvis://schvalit")!, dnes = URL(string: "jarvis://vec")!, hlas = URL(string: "jarvis://hlas")!
}
