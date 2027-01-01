import Foundation

struct PrilohaZpravy: Identifiable, Equatable, Codable {
    var id: String, nazev: String, mime: String, velikost: Int?, sirka: Int?, vyska: Int?, nahled: String?, soubor: String?
    init?(_ j: J) {
        guard let i = j.s("id") else { return nil }
        id = i; nazev = j.s("nazev") ?? "Příloha"; mime = j.s("mime") ?? ""; velikost = j.i("velikost")
        sirka = j.i("sirka"); vyska = j.i("vyska"); nahled = j.s("nahled"); soubor = j.s("soubor")
    }
    var druh: String { Nahledy.druh(mime) }
    var pripona: String {
        let p = (nazev as NSString).pathExtension.filter { $0.isLetter || $0.isNumber }
        return !p.isEmpty ? p : druh == "obrazek" ? "jpg" : druh == "video" ? "mp4" : druh == "pdf" ? "pdf" : "dat"
    }
}

enum RadekChatu: Identifiable, Equatable {
    case zprava(Zprava), vystupy([Vystup])
    var id: String {
        switch self { case .zprava(let z): return z.id; case .vystupy(let v): return "vystup-" + (v.first?.id ?? "") }
    }
}

enum Nahledy {
    static let vedleSebe: TimeInterval = 120

    static func druh(_ mime: String) -> String { mime.hasPrefix("image/") ? "obrazek" : mime.hasPrefix("video/") ? "video" : mime == "application/pdf" ? "pdf" : "jine" }
    static func pomer(_ sirka: Int?, _ vyska: Int?, _ druh: String) -> Double {
        guard let s = sirka, let v = vyska, s > 0, v > 0 else { return druh == "pdf" ? 0.71 : druh == "video" ? 0.5625 : 1 }
        return min(2, max(0.5625, Double(s) / Double(v)))
    }
    static func sluc(_ mame: [Vystup], _ nove: [Vystup]) -> [Vystup] {
        var p: [String: Vystup] = [:]
        for v in mame + nove where v.chatCas != nil { p[v.id] = v }
        return p.values.sorted { a, b in a.chatCas! != b.chatCas! ? a.chatCas! < b.chatCas! : a.id.compare(b.id, options: .numeric) == .orderedAscending }
    }
    static func radky(_ zpravy: [Zprava], _ vystupy: [Vystup]) -> [RadekChatu] {
        var r: [RadekChatu] = [], i = 0
        func vloz(_ v: Vystup) {
            if case .vystupy(let s)? = r.last, let p = s.last, s.count < 2, p.agent == v.agent, let a = p.chatCas, let b = v.chatCas, b.timeIntervalSince(a) <= vedleSebe { r[r.count - 1] = .vystupy(s + [v]) }
            else { r.append(.vystupy([v])) }
        }
        for z in zpravy {
            if let c = z.cas { while i < vystupy.count, let t = vystupy[i].chatCas, t < c { vloz(vystupy[i]); i += 1 } }
            r.append(.zprava(z))
        }
        while i < vystupy.count { vloz(vystupy[i]); i += 1 }
        return r
    }
    static func odPrvni(_ vystupy: [Vystup], _ zpravy: [Zprava], starsi: Bool) -> [Vystup] {
        guard starsi, let c = zpravy.lazy.compactMap(\.cas).first else { return vystupy }
        return vystupy.filter { ($0.chatCas ?? c) >= c }
    }
    static func mistnosti(_ j: J) -> [(kontext: String, cas: Date?)] {
        j.pole("mistnosti").flatMap { m -> [(kontext: String, cas: Date?)] in
            let c = m.cas("chat_cas")
            return [m.s("agent").map { ($0.lowercased() == "jarvis" ? "jarvis" : "agent:" + $0, c) }, m.s("oblast").map { ("oblast:" + $0, c) }].compactMap { $0 }
        }
    }
}
