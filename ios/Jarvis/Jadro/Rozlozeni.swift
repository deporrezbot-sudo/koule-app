import Foundation

enum Velikost: String, Codable, CaseIterable, Identifiable {
    case mala, siroka, velka
    var id: String { rawValue }
    var nazev: String { switch self { case .mala: return "Malá"; case .siroka: return "Široká"; case .velka: return "Velká" } }
    func sloupcu(z n: Int) -> Int { switch self { case .mala: return 1; case .siroka: return min(2, n); case .velka: return n } }
}

struct Dil: Codable, Equatable, Identifiable {
    var id: String, velikost: Velikost
    var druh: String { String(id.prefix { $0 != ":" }) }
    var klic: String { String(id.drop { $0 != ":" }.dropFirst()) }
}

struct Rozlozeni: Codable, Equatable {
    var dily: [Dil]
    var zname: [String]

    static let zaklad = [Dil(id: "vec:ceka", velikost: .velka)], konec = [Dil(id: "vec:kalendar", velikost: .velka), Dil(id: "vec:platby", velikost: .velka)]
    static func vychozi(_ domeny: [String]) -> [Dil] { zaklad + domeny.map { Dil(id: "domena:" + $0, velikost: .mala) } + konec }

    static func kUkazani(_ r: Rozlozeni?, domeny: [String], problemy: [String]) -> [Dil] {
        guard let r else { return vychozi(problemy.filter(domeny.contains) + domeny.filter { !problemy.contains($0) }) }
        var d = r.dily.filter { $0.druh != "domena" || domeny.contains($0.klic) }
        let ma = Set(r.dily.map(\.id))
        let nove = domeny.filter { !r.zname.contains($0) && !ma.contains("domena:" + $0) }
        let kde = (d.lastIndex { $0.druh == "domena" }).map { $0 + 1 } ?? d.count
        d.insert(contentsOf: nove.map { Dil(id: "domena:" + $0, velikost: .mala) }, at: kde)
        let chybi = problemy.filter { p in domeny.contains(p) && !d.contains { $0.id == "domena:" + p } }
        return chybi.map { Dil(id: "domena:" + $0, velikost: .mala) } + d
    }
    static let znackaDomu = "domu:1", penize = Dil(id: "vic:ucty", velikost: .mala)
    static func vychoziDomu(_ domeny: [String], hlavni: [[String]]) -> [Dil] {
        func je(_ s: [String]) -> [Dil] { s.first(where: domeny.contains).map { [Dil(id: "domena:" + $0, velikost: .mala)] } ?? [] }
        return zaklad + hlavni.prefix(4).flatMap(je) + [Dil(id: "vec:kalendar", velikost: .velka)] + hlavni.dropFirst(4).flatMap(je) + [penize]
    }
    static func domu(_ r: Rozlozeni?, domeny: [String], problemy: [String], hlavni: [[String]]) -> [Dil] {
        if let r {
            let d = kUkazani(r, domeny: domeny, problemy: problemy)
            return r.zname.contains(znackaDomu) || d.contains { $0.id == penize.id } ? d : d + [penize]
        }
        let d = vychoziDomu(domeny, hlavni: hlavni), ma = Set(d.map(\.id))
        let kde = d.firstIndex { $0.id == "vec:kalendar" } ?? d.count
        return d.prefix(kde) + problemy.filter { domeny.contains($0) && !ma.contains("domena:" + $0) }.map { Dil(id: "domena:" + $0, velikost: .mala) } + d.dropFirst(kde)
    }
    static func kUlozeni(_ d: [Dil], zacatek: [Dil], puvodni r: Rozlozeni?, domeny: [String]) -> Rozlozeni {
        var n = d
        if let r {
            let ma = Set(r.dily.map(\.id))
            n = d.enumerated().filter { i, x in
                let jenProblem = x.druh == "domena" && !ma.contains(x.id) && r.zname.contains(x.klic) && zacatek.contains(x)
                return !(jenProblem && zacatek.firstIndex(of: x) == i)
            }.map(\.element)
            for (i, x) in r.dily.enumerated() where x.druh == "domena" && !domeny.contains(x.klic) && !n.contains(where: { $0.id == x.id }) { n.insert(x, at: min(i, n.count)) }
        }
        return Rozlozeni(dily: n, zname: Array(Set((r?.zname ?? []) + domeny)).sorted())
    }
    static func presun(_ d: [Dil], _ co: String, na: String) -> [Dil] {
        guard co != na, let a = d.firstIndex(where: { $0.id == co }), let b = d.firstIndex(where: { $0.id == na }) else { return d }
        var n = d; let x = n.remove(at: a); n.insert(x, at: b); return n
    }
    struct Skupina: Identifiable, Equatable { var dily: [Dil], posuvna: Bool; var id: String { dily.first?.id ?? "" } }
    static func skupiny(_ d: [Dil], sloupcu n: Int) -> [Skupina] {
        var r: [[Dil]] = []
        for x in d { if let p = r.last?.last, p.velikost == x.velikost { r[r.count - 1].append(x) } else { r.append([x]) } }
        var s: [Skupina] = []
        for x in r {
            let posuvna = x.count > n && x[0].velikost == .mala
            if !posuvna, x[0].velikost != .velka, let p = s.last, !p.posuvna, p.dily[0].velikost != .velka { s[s.count - 1].dily += x } else { s.append(Skupina(dily: x, posuvna: posuvna)) }
        }
        return s
    }
    static func radky(_ sirky: [Int], sloupcu n: Int) -> [[Int]] {
        var r: [[Int]] = [], volno = 0
        for (i, s) in sirky.enumerated() {
            let s = min(max(s, 1), n)
            if s > volno { r.append([]); volno = n }
            r[r.count - 1].append(i); volno -= s
        }
        return r
    }
}

struct UlozeneDnes: Codable, Equatable {
    var rozlozeni: Rozlozeni?
    var zmeneno: Date?
    var odeslano = true
    enum Krok: Equatable { case nic, prevzit, poslat }
    func krok(server: Date?) -> Krok {
        guard let z = zmeneno else { return server == nil ? .nic : .prevzit }
        if let server, server.timeIntervalSince(z) > 1 { return .prevzit }
        return odeslano && server != nil ? .nic : .poslat
    }
}
