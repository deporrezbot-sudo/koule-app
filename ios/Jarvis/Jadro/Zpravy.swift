import Foundation

enum StavZpravy: String, Codable { case ceka, odeslano, nejiste, selhalo }

struct Zprava: Identifiable, Equatable, Codable {
    var id: String
    var klic: String?
    var zpravaId: String?
    var ode: String
    var text: String
    var cas: Date?
    var stav: StavZpravy = .odeslano
    var odpovedel: String?
    var odpovedNa: String?
    var prilohy: [String] = []
    var prilohyInfo: [PrilohaZpravy] = []
    var otazka: Int?
    var moje: Bool
    var cizi = false

    init(id: String, klic: String? = nil, ode: String, text: String, cas: Date?, stav: StavZpravy = .odeslano, moje: Bool) {
        self.id = id; self.klic = klic; self.ode = ode; self.text = text; self.cas = cas; self.stav = stav; self.moje = moje
    }
    init?(_ j: J, uzivatel: String, klicPro: String) {
        guard let i = j.s("id") else { return nil }
        id = i; klic = j.s("klic"); zpravaId = j.s("zprava_id"); ode = j.s("kdo") ?? j.s("od") ?? ""; text = j.s("text") ?? ""; cas = j.cas("cas")
        moje = !uzivatel.isEmpty && ode.lowercased() == uzivatel
        stav = StavZpravy(rawValue: j.s("stav") ?? "") ?? ((j.b("ceka") ?? false) ? .ceka : .odeslano)
        odpovedel = j.s("odpovedel"); odpovedNa = j.s("odpoved_na"); otazka = j.i("otazka")
        cizi = !(j.b(klicPro) ?? true)
        prilohy = j.pole("prilohy").compactMap { $0.s("nazev") }
        if prilohy.isEmpty { prilohy = j.texty("prilohy") }
        prilohyInfo = j.pole("prilohy_info").compactMap(PrilohaZpravy.init)
    }
    var totoznost: String { moje ? zpravaId.map { "z" + $0 } ?? id : id }
}

struct KOdeslani: Identifiable, Equatable, Codable {
    var klic: String
    var text: String
    var kontext: String
    var prilohy: [String] = []
    var nahrazuje: String?
    var cas: Date
    var stav: StavZpravy = .ceka
    var idServeru: String?
    var pokusu = 0
    var pokyn: Int?
    var pokynNazev: String?
    var hotovo: Bool?
    var id: String { klic }

    static let udelano = "Hotovo, udělal jsem to."
    static func naPokyn(_ p: Pokyn, _ text: String, hotovo: Bool, klic: String, cas: Date) -> KOdeslani? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard hotovo || !t.isEmpty, t.count <= 8000 else { return nil }
        var z = KOdeslani(klic: klic, text: t.isEmpty ? udelano : t, kontext: "jarvis", cas: cas)
        z.pokyn = p.id; z.pokynNazev = p.nazev; z.hotovo = hotovo
        return z
    }
    func cesta(umiPokyny: Bool) -> (cesta: String, text: String) {
        guard let n = pokyn else { return ("api/jarvis/zprava", text) }
        let udelal = hotovo ?? false
        if umiPokyny { return ("api/pokyny/\(n)/odpoved", udelal && text == Self.udelano ? "" : text) }
        let nazev = (pokynNazev ?? "").count > 120 ? (pokynNazev ?? "").prefix(120) + "…" : pokynNazev ?? ""
        return ("api/jarvis/zprava", "K pokynu č. \(n)" + (nazev.isEmpty ? "" : " „\(nazev)“") + ": " + (udelal && text != Self.udelano ? Self.udelano + " " : "") + text)
    }
}

struct Rozepsane: Equatable {
    private(set) var na = ""
    private(set) var kusy: [Int: String] = [:]
    mutating func pridej(_ kus: String, na k: String, poradi: Int?) {
        if k != na { kusy = [:]; na = k }
        kusy[poradi ?? kusy.count] = kus
    }
    mutating func smaz() { kusy = [:] }

    private static func holy(_ t: String) -> String { String(t.filter { !$0.isWhitespace }) }
    private func hotove(_ zpravy: [Zprava]) -> [String] {
        let i = zpravy.lastIndex { $0.moje && ($0.id == na || $0.zpravaId == na) }
        let ids = Set([na] + (i.map { [zpravy[$0].id, zpravy[$0].zpravaId].compactMap { $0 } } ?? []))
        return zpravy.enumerated().filter { n, z in
            guard !z.moje else { return false }
            if let o = z.odpovedNa, ids.contains(o) { return true }
            guard let i, n > i else { return false }
            return z.odpovedNa == nil || zpravy[i].otazka != nil
        }.map(\.element.text)
    }
    func text(_ zpravy: [Zprava]) -> String {
        let k = kusy.keys.sorted().map { kusy[$0]! }, h = k.map(Self.holy)
        var volne = hotove(zpravy).map { (text: Self.holy($0), useknuta: $0.count >= 8000 && $0.hasSuffix("…")) }.filter { !$0.text.isEmpty }
        var zbylo: [String] = [], i = 0
        while i < k.count {
            var slozeno = "", nalez: (konec: Int, zprava: Int)?
            for j in i..<k.count where !h[i].isEmpty {
                slozeno += h[j]
                if let z = volne.firstIndex(where: { $0.text == slozeno || ($0.useknuta && slozeno.hasPrefix($0.text.dropLast())) || (j == k.count - 1 && $0.text.hasPrefix(slozeno)) }) { nalez = (j, z) }
            }
            if let n = nalez { volne.remove(at: n.zprava); i = n.konec + 1 } else { zbylo.append(k[i]); i += 1 }
        }
        return zbylo.joined().trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum Rozhovor {
    static func bezDiry(_ mame: [Zprava], _ nove: [Zprava], starsi: Bool) -> [Zprava] {
        guard starsi, !nove.isEmpty else { return mame }
        let zname = Set(mame.map(\.totoznost))
        return nove.contains { zname.contains($0.totoznost) && $0.stav != .ceka } ? mame : []
    }

    static func sluc(_ mame: [Zprava], _ nove: [Zprava], nejvys: Int = 200) -> [Zprava] {
        var podle: [String: Zprava] = [:]
        var poradi: [String] = []
        for z in mame + nove where !z.cizi {
            if podle[z.totoznost] == nil { poradi.append(z.totoznost) }
            podle[z.totoznost] = z
        }
        let vse = poradi.enumerated().map { (i: $0.offset, z: podle[$0.element]!) }
        let serazene = vse.sorted { a, b in
            if let x = a.z.cas, let y = b.z.cas, x != y { return x < y }
            return a.i < b.i
        }.map(\.z)
        var klice = Set<String>()
        var ven: [Zprava] = []
        for z in serazene.reversed() {
            if let k = z.klic, z.moje { if klice.contains(k) { continue }; klice.insert(k) }
            ven.append(z)
        }
        return Array(ven.reversed().suffix(max(nejvys, nove.count)))
    }

    static func zbyva(_ fronta: [KOdeslani], _ historie: [Zprava]) -> [KOdeslani] {
        let klice = Set(historie.compactMap(\.klic)), id = Set(historie.map(\.id)).union(historie.compactMap(\.zpravaId))
        var volne = historie.filter { $0.moje && $0.klic == nil }
        return fronta.filter { f in
            if klice.contains(f.klic) || (f.idServeru.map(id.contains) ?? false) { return false }
            guard f.stav == .nejiste, let i = volne.firstIndex(where: { z in z.text.trimmingCharacters(in: .whitespacesAndNewlines) == f.text.trimmingCharacters(in: .whitespacesAndNewlines) && (z.cas.map { $0 >= f.cas.addingTimeInterval(-5) } ?? false) }) else { return true }
            volne.remove(at: i)
            return false
        }
    }

    enum Vysledek { case prijato(String), sit, neodeslo, odmitnuto }
    static func poPokusu(_ z: KOdeslani, _ v: Vysledek, znaKlic: Bool) -> KOdeslani {
        var n = z; n.pokusu += 1
        switch v {
        case .prijato(let id): n.stav = .odeslano; n.idServeru = id
        case .sit: n.stav = znaKlic ? .ceka : .nejiste
        case .neodeslo: n.stav = .ceka
        case .odmitnuto: n.stav = .selhalo
        }
        return n
    }
    static func znovu(_ z: KOdeslani, klic: String) -> KOdeslani {
        var n = z; n.stav = .ceka; n.pokusu = 0; n.idServeru = nil
        if z.stav == .nejiste, z.pokyn == nil { n.klic = klic; n.nahrazuje = z.klic }
        return n
    }
}
