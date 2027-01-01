import Foundation

struct PrubehTreninku: Codable, Equatable {
    struct Krok: Equatable { let cast: CastTreninku, radek: PlanTreninku.Radek; var vterin: Double? { radek.kolik.flatMap { $0 > 0 ? $0 * 60 : nil } } }
    let klic: String
    private(set) var krok = 0
    private(set) var bezi: Date?
    private(set) var predtim: Double = 0
    private(set) var ubehle: [Int: Double] = [:]
    private(set) var zmeneno: Date
    private(set) var popis: String?
    init(klic: String, ted: Date) { self.klic = klic; zmeneno = ted }

    static func kroky(_ p: PlanTreninku) -> [Krok] { CastTreninku.allCases.flatMap { c in p[c].filter { !$0.prazdny }.map { Krok(cast: c, radek: $0) } } }
    func ubehlo(_ ted: Date) -> Double { predtim + max(0, bezi.map { ted.timeIntervalSince($0) } ?? 0) }
    func zbyva(_ k: Krok, _ ted: Date) -> Double? { k.vterin.map { $0 - ubehlo(ted) } }
    mutating func prepni(_ ted: Date) { if bezi != nil { predtim = ubehlo(ted); bezi = nil } else { bezi = ted }; zmeneno = ted }
    mutating func jdi(na n: Int, z pocet: Int, _ ted: Date) {
        let n = min(max(0, n), max(0, pocet - 1)); guard n != krok else { return }
        ubehle[krok] = ubehlo(ted); krok = n; popis = nil; predtim = ubehle[n] ?? 0; if bezi != nil { bezi = ted }; zmeneno = ted
    }
    mutating func srovnej(_ k: [Krok], _ ted: Date) {
        if let popis, !(k.indices.contains(krok) && k[krok].radek.popis == popis) {
            let cas = ubehlo(ted), b = bezi != nil; ubehle = [:]
            if let n = k.firstIndex(where: { $0.radek.popis == popis }) { krok = n; predtim = cas } else { krok = platny(k.count); predtim = 0 }
            bezi = b ? ted : nil
        }
        krok = platny(k.count); popis = k.indices.contains(krok) ? k[krok].radek.popis : nil
    }
    func platny(_ pocet: Int) -> Int { min(krok, max(0, pocet - 1)) }
    func plati(_ ted: Date) -> Bool { ted.timeIntervalSince(zmeneno) < 4 * 3600 }
    static func hodiny(_ s: Double) -> String { let v = Int(abs(s).rounded(s >= 0 ? .up : .down)); return (s < 0 && v > 0 ? "+" : "") + "\(v / 60):" + String(format: "%02d", v % 60) }
}
