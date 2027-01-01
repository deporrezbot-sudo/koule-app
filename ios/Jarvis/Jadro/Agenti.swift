import Foundation

struct KrokAgenta: Identifiable, Equatable {
    var id: String, text: String, od: Date?, konec: Date?, stav: String
    init?(_ j: J) {
        guard let t = j.s("text"), !t.isEmpty else { return nil }
        text = t; od = j.cas("od"); konec = j.cas("konec"); stav = j.s("stav") ?? ""
        id = j.s("id") ?? j.i("id").map(String.init) ?? (j.s("od") ?? "") + t
    }
    var bezi: Bool { stav == "bezi" }
    func doba(_ ted: Date) -> String? {
        guard let od, let k = bezi ? ted : konec else { return nil }
        return Self.delka(k.timeIntervalSince(od))
    }
    static func delka(_ s: Double) -> String {
        let s = Int(max(0, s)), m = s / 60
        if s < 60 { return "\(s) s" }
        if m < 10 { return "\(m) min \(s % 60) s" }
        return m < 60 ? "\(m) min" : "\(m / 60) h \(m % 60) min"
    }
    static func seznam(_ j: J) -> [KrokAgenta] {
        var zname = Set<String>()
        return j.pole("kroky").compactMap(KrokAgenta.init).filter { zname.insert($0.id).inserted }
    }
}

struct PohybAgenta: Equatable {
    var krok: KrokAgenta?, pohyb: Date?
    static func vsichni(_ j: J) -> [String: PohybAgenta] {
        Dictionary(j.pole("agenti").compactMap { a in a.s("jmeno").map { ($0, PohybAgenta(krok: KrokAgenta(a.o("krok")), pohyb: a.cas("pohyb"))) } }, uniquingKeysWith: { $1 })
    }
}

extension Agent {
    static let hlavni = "jarvis"
    var jeHlavni: Bool { jmeno.lowercased() == Self.hlavni }
    var maka: Bool { stav == "pracuje" || pracuje == true }
    var neaktivni: Bool {
        if maka || stav == "potrebuje_te" || stav == "stoji" { return false }
        if spi == true { return true }
        return !(stav == "ceka" && cekaNa?.isEmpty == false)
    }
    var slovoDlazdice: String {
        switch stav {
        case "potrebuje_te": return "čeká na tebe"
        case "stoji": return "stojí"
        case "pracuje": return "dělá"
        case _ where maka: return "dělá"
        case "zastaven": return "zastavený"
        case _ where spi == true: return "spí"
        case "ceka": return cekaNa.flatMap { $0.isEmpty ? nil : "čeká na " + $0 } ?? "teď nic nedělá"
        default: return slovo
        }
    }
    static func rozdel(_ a: [Agent]) -> (aktivni: [Agent], neaktivni: [Agent]) {
        let s = a.sorted { ($0.jeHlavni ? 0 : 1, $0.poradi, $0.jmeno) < ($1.jeHlavni ? 0 : 1, $1.poradi, $1.jmeno) }
        return (s.filter { $0.jeHlavni || !$0.neaktivni }, s.filter { !$0.jeHlavni && $0.neaktivni })
    }
    static func souhrn(_ a: [Agent]) -> String {
        let d = a.filter { $0.maka && $0.stav != "potrebuje_te" }.count, t = a.filter { $0.stav == "potrebuje_te" }.count, s = a.filter { $0.stav == "stoji" && !$0.maka }.count
        func veta(_ n: Int, _ jeden: String, _ vic: String) -> String? { n == 0 ? nil : "\(n) " + ((2...4).contains(n) ? vic : jeden) }
        let v = [veta(d, "dělá", "dělají"), veta(t, "čeká na tebe", "čekají na tebe"), veta(s, "stojí", "stojí")].compactMap { $0 }
        return v.isEmpty ? "Teď nikdo nic nedělá" : v.joined(separator: ", ")
    }
    func bezPohybu(_ p: PohybAgenta?, _ ted: Date) -> String? {
        guard maka, let p, p.krok?.bezi != true, let k = p.pohyb, ted.timeIntervalSince(k) >= 600 else { return nil }
        return "\(KrokAgenta.delka(ted.timeIntervalSince(k))) bez pohybu"
    }
}
