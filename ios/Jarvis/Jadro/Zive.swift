import Foundation

struct ZivaData: Equatable {
    struct Vydani: Equatable { var id: String, nazev: String, kdy: Date, stav: StavVydani }
    struct Prace: Equatable { var id: String, nazev: String, kdo: String?, hotovo: Int?, konec: Date?, zmeneno: Date, stav: String }
    var vydani: [Vydani], prace: [Prace]
    init(_ j: J) {
        vydani = j.pole("vydani").compactMap { x in
            guard let i = x.s("id"), let k = x.cas("kdy") else { return nil }
            var s = StavVydani(rawValue: x.s("stav") ?? "") ?? .nevim
            if s == .vyslo, x.cas("overeno") == nil { s = .nevim }
            return Vydani(id: i, nazev: x.s("nazev") ?? "Video", kdy: k, stav: s)
        }.sorted { ($0.kdy, $0.id) < ($1.kdy, $1.id) }
        prace = j.pole("prace").compactMap { x in
            guard let i = x.s("id"), let z = x.cas("zmeneno") else { return nil }
            return Prace(id: i, nazev: x.s("nazev") ?? "Práce", kdo: x.s("kdo"), hotovo: x.i("hotovo").map { min(100, max(0, $0)) }, konec: x.cas("konec"), zmeneno: z, stav: x.s("stav") ?? "nevim")
        }
    }
    static let dopredu: TimeInterval = 7.5 * 3600, platiPrace: TimeInterval = 20 * 60
    func kVydani(_ ted: Date) -> Vydani? {
        vydani.first { $0.stav == .ceka && $0.kdy > ted && $0.kdy.timeIntervalSince(ted) < Self.dopredu } ?? vydani.last { $0.kdy <= ted && ted.timeIntervalSince($0.kdy) < 3600 }
    }
    func kPraci(_ ted: Date) -> Prace? {
        prace.filter { $0.stav == "bezi" && ($0.hotovo ?? 0) < 100 && $0.hotovo != nil && ted.timeIntervalSince($0.zmeneno) < Self.platiPrace && ($0.konec.map { $0 > ted } ?? true) }
            .max { ($0.konec ?? .distantPast, $0.id) < ($1.konec ?? .distantPast, $1.id) }
    }
}
struct StavPrubehu: Codable, Hashable {
    enum Faze: String, Codable { case ceka, vyslo, nevyslo, nevim, bezi, hotovo }
    var nazev: String, faze: Faze, kdy: Date?, procent: Int?, konec: Date?, kdo: String?, zjisteno: Date
    init(_ v: ZivaData.Vydani, ted: Date) { nazev = v.nazev; kdy = v.kdy; zjisteno = ted; switch v.stav { case .vyslo: faze = .vyslo; case .nevyslo: faze = .nevyslo; case .ceka where v.kdy > ted: faze = .ceka; default: faze = .nevim } }
    init(_ p: ZivaData.Prace) { nazev = p.nazev; faze = .bezi; procent = p.hotovo; konec = p.konec; kdo = p.kdo; zjisteno = p.zmeneno }
    var platiDo: Date? { switch faze { case .ceka: return kdy; case .bezi: return zjisteno.addingTimeInterval(ZivaData.platiPrace); default: return nil } }
    func ted(_ t: Date, zastarale: Bool) -> Faze { zastarale || platiDo.map { $0 <= t } ?? false ? .nevim : faze }
}
