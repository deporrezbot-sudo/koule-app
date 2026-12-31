import Foundation

struct PoznamkaVidea: Identifiable, Equatable, Codable {
    var id = UUID().uuidString.lowercased()
    var cas: Double
    var text = "", hlasovka = false, snimek = false
    var hlasovkaId: String?, snimekId: String?
    static func cas(_ s: Double) -> String { let c = max(0, Int(s)); return "\(c / 60):" + String(format: "%02d", c % 60) }
    var radek: String { Self.cas(cas) + " " + text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var prazdna: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

struct Rozhodnuti: Identifiable, Equatable, Codable {
    var klic = UUID().uuidString.lowercased()
    var otazka: Int, vystup: String, popis: String, volba: String
    var md5: String?
    var schvaleno: Bool
    var predat = false, poznamky: [PoznamkaVidea] = []
    var odejde: Date
    var id: String { klic }
    static let vraceni: TimeInterval = 5
    var text: String { schvaleno ? volba : poznamky.sorted { $0.cas < $1.cas }.map(\.radek).joined(separator: "\n") }
    var telo: [String: Any] {
        ["klic": klic, "druh": schvaleno ? "schvaleno" : "upravit", "md5": md5 ?? NSNull(),
         "poznamky": poznamky.sorted { $0.cas < $1.cas }.map { ["cas_s": ($0.cas * 10).rounded() / 10, "text": $0.text.trimmingCharacters(in: .whitespacesAndNewlines), "hlasovka": $0.hlasovkaId ?? NSNull(), "snimek": $0.snimekId ?? NSNull()] as [String: Any] }]
    }
    var hlaska: String { schvaleno ? (predat ? "Schváleno, půjde \(Soukrome.komu)" : "Schváleno") : "Vráceno k úpravě" }
}

struct ZadostPredani: Identifiable, Equatable, Codable {
    var vystup: String, popis: String, md5: String?
    var chyba: String?
    var znala: Date?
    var id: String { vystup }
    func platiPro(_ v: Vystup) -> Bool { vystup == v.id && znala == v.predaniCas }
    var klic: String { "\(Soukrome.prijemce)-\(vystup)-\(md5 ?? "")" }
}

enum Cekani {
    static func veta(_ n: Int, proc: String?) -> String? {
        guard n > 0, let proc else { return nil }
        return "\(n) rozhodnutí \((2...4).contains(n) ? "čekají" : "čeká") na odeslání: \(proc)."
    }
}

enum Zasobnik {
    static func poradi(_ o: [Otazka], rozhodnuto: Set<Int>, pozdeji: [Int]) -> [Otazka] {
        let z = o.filter { !rozhodnuto.contains($0.id) }
        return z.filter { !pozdeji.contains($0.id) } + pozdeji.compactMap { i in z.first { $0.id == i } }
    }
}
