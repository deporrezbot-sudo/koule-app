import Foundation

struct PrubehTreninku: Codable, Equatable {
    struct Krok: Equatable { let cast: CastTreninku, radek: PlanTreninku.Radek; var vterin: Double? { radek.kolik.flatMap { $0 > 0 ? $0 * 60 : nil } } }
    let klic: String
    private(set) var krok = 0
    private(set) var bezi: Date?
    private(set) var predtim: Double = 0
    private(set) var ubehle: [Int: Double] = [:]
    private(set) var zmeneno: Date
    private(set) var klice: [String] = []
    private(set) var navic: [Int: Double]?
    init(klic: String, ted: Date) { self.klic = klic; zmeneno = ted }

    static func kroky(_ p: PlanTreninku) -> [Krok] { CastTreninku.allCases.flatMap { c in p[c].filter { !$0.prazdny }.map { Krok(cast: c, radek: $0) } } }
    func ubehlo(_ ted: Date) -> Double { predtim + max(0, bezi.map { ted.timeIntervalSince($0) } ?? 0) }
    func zbyva(_ k: Krok, _ ted: Date) -> Double? { delka(k).map { $0 - ubehlo(ted) } }
    func delka(_ k: Krok) -> Double? { k.vterin.map { $0 + (navic?[krok] ?? 0) } }
    mutating func pridej(_ s: Double, k: Krok, _ ted: Date) {
        guard let d = delka(k), d + s >= 60 else { return }
        var n = navic ?? [:]; n[krok, default: 0] += s; navic = n; zmeneno = ted
    }
    mutating func prepni(_ ted: Date) { if bezi != nil { predtim = ubehlo(ted); bezi = nil } else { bezi = ted }; zmeneno = ted }
    mutating func jdi(na n: Int, z pocet: Int, _ ted: Date) {
        let n = min(max(0, n), max(0, pocet - 1)); guard n != krok else { return }
        ubehle[krok] = ubehlo(ted); krok = n; predtim = ubehle[n] ?? 0; if bezi != nil { bezi = ted }; zmeneno = ted
    }
    mutating func srovnej(_ k: [Krok], _ ted: Date) {
        let n = k.map { $0.cast.rawValue + "|" + $0.radek.popis + "|" + $0.radek.minuty }, stare = klice
        klice = n
        guard !stare.isEmpty, n != stare else { krok = platny(k.count); return }
        func misto(_ i: Int) -> Int? {
            guard stare.indices.contains(i) else { return nil }
            let m = n.indices.filter { n[$0] == stare[i] }, p = stare[..<i].filter { $0 == stare[i] }.count
            return m.indices.contains(p) ? m[p] : m.last ?? (n.count == stare.count && !stare.contains(n[i]) ? i : nil)
        }
        let cas = ubehlo(ted), b = bezi != nil, m = misto(krok)
        var u: [Int: Double] = [:]; for (i, c) in ubehle where i != krok { if let x = misto(i), x != m { u[x] = c } }
        var nn: [Int: Double] = [:]; for (i, c) in navic ?? [:] { if i == krok { if let m { nn[m] = c } } else if let x = misto(i), x != m { nn[x] = c } }
        navic = nn.isEmpty ? nil : nn
        ubehle = u; krok = m ?? platny(k.count); predtim = m == nil ? 0 : cas; bezi = b ? ted : nil
    }
    func platny(_ pocet: Int) -> Int { min(krok, max(0, pocet - 1)) }
    func plati(_ ted: Date) -> Bool { ted.timeIntervalSince(zmeneno) < 4 * 3600 }
    static func hodiny(_ s: Double) -> String { let v = Int(abs(s).rounded(s >= 0 ? .up : .down)); return (s < 0 && v > 0 ? "+" : "") + "\(v / 60):" + String(format: "%02d", v % 60) }
}
