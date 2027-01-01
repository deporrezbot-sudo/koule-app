import Foundation

struct NaPlose: Codable, Equatable, Identifiable {
    var id: String
    var siroky: Bool? = nil
    var nazev: String? = nil, obsah: [String]? = nil
    var druh: String { String(id.prefix { $0 != ":" }) }
    var klic: String { String(id.drop { $0 != ":" }.dropFirst()) }
    var widget: Bool { druh == "widget" }
    var slozka: Bool { obsah != nil }
    var sloupcu: Int { widget ? (siroky == true ? 4 : 2) : 1 }
    var radku: Int { widget ? 2 : 1 }
}

struct Plocha: Codable, Equatable {
    var stranky: [[NaPlose]]
    var zname: [String] = []
    static let sloupcu = 4

    struct Misto: Equatable { var x: Int, y: Int }
    static func mista(_ s: [NaPlose], radku: Int) -> [Misto?] {
        var plno = Array(repeating: Array(repeating: false, count: sloupcu), count: max(1, radku))
        return s.map { p in
            let w = p.sloupcu, h = p.radku
            guard h <= plno.count else { return nil }
            for y in 0...(plno.count - h) { for x in 0...(sloupcu - w) where !(y..<y + h).contains(where: { j in (x..<x + w).contains { plno[j][$0] } }) {
                for j in y..<y + h { for i in x..<x + w { plno[j][i] = true } }
                return Misto(x: x, y: y)
            } }
            return nil
        }
    }
    func srovnana(radku: Int) -> Plocha {
        var n = self, i = 0
        while i < n.stranky.count {
            let m = Self.mista(n.stranky[i], radku: radku)
            let ven = zip(n.stranky[i], m).filter { $0.1 == nil }.map(\.0)
            if !ven.isEmpty, ven.count < n.stranky[i].count {
                n.stranky[i] = zip(n.stranky[i], m).filter { $0.1 != nil }.map(\.0)
                if i + 1 == n.stranky.count { n.stranky.append([]) }
                n.stranky[i + 1].insert(contentsOf: ven, at: 0)
            }
            i += 1
        }
        return n
    }
    var vse: [NaPlose] { stranky.flatMap { $0 } }
    var ids: Set<String> { Set(vse.flatMap { [$0.id] + ($0.obsah ?? []) }) }
    func kde(_ id: String) -> (s: Int, i: Int)? { for (s, x) in stranky.enumerated() { if let i = x.firstIndex(where: { $0.id == id }) { return (s, i) } }; return nil }
    func bez(_ id: String) -> Plocha { var n = self; for s in n.stranky.indices { n.stranky[s].removeAll { $0.id == id } }; return n }
    func uklizena() -> Plocha { var n = self; n.stranky.removeAll(where: \.isEmpty); if n.stranky.isEmpty { n.stranky = [[]] }; return n }

    enum Cil: Equatable { case pred(String), za(String), konec(Int), do_(String) }
    func vlozeno(_ p: NaPlose, _ c: Cil) -> Plocha {
        var n = self
        func konec(_ s: Int) { while n.stranky.count <= s { n.stranky.append([]) }; n.stranky[s].append(p) }
        switch c {
        case .konec(let s): konec(max(0, s))
        case .pred(let id): if let k = kde(id) { n.stranky[k.s].insert(p, at: k.i) } else { konec(max(0, stranky.count - 1)) }
        case .za(let id): if let k = kde(id) { n.stranky[k.s].insert(p, at: k.i + 1) } else { konec(max(0, stranky.count - 1)) }
        case .do_(let id):
            guard let k = kde(id), !p.widget, !p.slozka else { return vlozeno(p, .za(id)) }
            let na = n.stranky[k.s][k.i]
            if na.widget { return vlozeno(p, .za(id)) }
            if na.slozka { n.stranky[k.s][k.i].obsah = (na.obsah ?? []) + [p.id] }
            else { n.stranky[k.s][k.i] = NaPlose(id: "slozka:" + na.id + "+" + p.id, nazev: "Složka", obsah: [na.id, p.id]) }
        }
        return n
    }
    func odebrano(_ id: String) -> Plocha { bez(id).bezVeSlozce(id) }
    private func bezVeSlozce(_ id: String) -> Plocha {
        var n = self
        for s in n.stranky.indices {
            for i in n.stranky[s].indices where n.stranky[s][i].obsah?.contains(id) == true { n.stranky[s][i].obsah?.removeAll { $0 == id } }
            n.stranky[s].removeAll { $0.obsah?.isEmpty == true }
        }
        return n
    }
    func vyndano(_ id: String, ze slozka: String) -> Plocha {
        guard let k = kde(slozka), stranky[k.s][k.i].obsah?.contains(id) == true else { return self }
        var n = self; n.stranky[k.s].insert(NaPlose(id: id), at: k.i + 1)
        n.stranky[k.s][k.i].obsah?.removeAll { $0 == id }
        if n.stranky[k.s][k.i].obsah?.isEmpty == true { n.stranky[k.s].remove(at: k.i) }
        return n
    }
    func uprava(_ id: String, _ f: (inout NaPlose) -> Void) -> Plocha { guard let k = kde(id) else { return self }; var n = self; f(&n.stranky[k.s][k.i]); return n }
    func pridano(_ p: NaPlose, strana: Int, radku: Int) -> Plocha {
        guard p.widget || !ids.contains(p.id) else { return self }
        if p.widget, kde(p.id) != nil { return uprava(p.id) { $0.siroky = p.siroky } }
        for s in max(0, strana)..<max(stranky.count, max(0, strana) + 1) where s < stranky.count {
            if Self.mista(stranky[s] + [p], radku: radku).allSatisfy({ $0 != nil }) { return vlozeno(p, .konec(s)) }
        }
        return vlozeno(p, .konec(stranky.count))
    }
    func sNovymi(_ domeny: [String], hlavni: [[String]] = []) -> Plocha {
        let ma = ids; var nove = domeny.filter { !zname.contains($0) && !ma.contains(Self.vec($0)) }
        guard !nove.isEmpty else { return self }
        var n = self; if n.stranky.isEmpty { n.stranky = [[]] }
        for a in nove where a.hasPrefix("@") { let k = n.stranky[0].lastIndex { $0.id.hasPrefix("stranka:") }.map { $0 + 1 } ?? n.stranky[0].firstIndex { !$0.widget } ?? n.stranky[0].count; n.stranky[0].insert(NaPlose(id: Self.vec(a)), at: k) }
        nove.removeAll { $0.hasPrefix("@") }
        if zname.isEmpty {
            let prvni = Self.hlavniOblasti(hlavni, domeny).filter(nove.contains); nove.removeAll(where: prvni.contains)
            let kde = n.stranky[0].lastIndex { $0.id.hasPrefix("stranka:") }.map { $0 + 1 } ?? n.stranky[0].count
            n.stranky[0].insert(contentsOf: prvni.map { NaPlose(id: "domena:" + $0) }, at: kde)
        }
        n.stranky[n.stranky.count - 1] += nove.map { NaPlose(id: "domena:" + $0) }
        return n
    }
    private static func vec(_ d: String) -> String { d.hasPrefix("@") ? "vec:" + d.dropFirst() : "domena:" + d }
    private static func hlavniOblasti(_ hlavni: [[String]], _ domeny: [String]) -> [String] {
        [3, 4, 2, 1].compactMap { hlavni.indices.contains($0) ? hlavni[$0].first(where: domeny.contains) : nil }
    }
    static func vychozi(domeny: [String], hlavni: [[String]], stranky: [String], agent: String, vic: [String], vlastni: [String]?) -> Plocha {
        let vydavani = Set(hlavni.first ?? [])
        var prvni = domeny.filter { $0.hasPrefix("@") }.map(vec) + stranky.map { "stranka:" + $0 }
        if let v = vlastni { prvni += v.filter { !["vec:ceka", "vec:kalendar"].contains($0) && !($0.hasPrefix("domena:") && vydavani.contains(String($0.dropFirst(7)))) } }
        else { prvni += hlavniOblasti(hlavni, domeny).map { "domena:" + $0 } + ["vic:ucty"] }
        prvni += (agent.isEmpty ? [] : ["agent:" + agent]) + (vic.contains("vic:doplnek") ? ["vic:doplnek"] : []) + ["vic:ucty", "vic:oblasti", "vec:hledat"]
        var videno = Set<String>()
        prvni = prvni.filter { videno.insert($0).inserted }
        let druha = (["vec:schvalit", "vec:kalendar"] + domeny.map(vec) + vic + ["vec:vyuziti"]).filter { videno.insert($0).inserted }
        return Plocha(stranky: [[NaPlose(id: "widget:ceka", siroky: true)] + prvni.map { NaPlose(id: $0) }, druha.map { NaPlose(id: $0) }], zname: domeny)
    }
}
