import Foundation

struct Nalez: Identifiable, Equatable {
    enum Druh: String, CaseIterable, Identifiable {
        case zprava, otazka, rozhodnuti, ukol, vystup, prijemce
        var id: String { rawValue }
        var klic: String { self == .rozhodnuti ? Soukrome.zapisRozhodnuti : self == .prijemce ? Soukrome.prijemce : rawValue }
        var nazev: String { switch self { case .zprava: return "Rozhovory"; case .otazka: return "Otázky"; case .rozhodnuti: return "Rozhodnutí"; case .ukol: return "Úkoly"; case .vystup: return "Videa a výstupy"; case .prijemce: return Soukrome.kdo } }
        var znak: String { switch self { case .zprava: return "bubble.left"; case .otazka: return "questionmark.bubble"; case .rozhodnuti: return "checkmark.seal"; case .ukol: return "checklist"; case .vystup: return "play.rectangle"; case .prijemce: return "person" } }
    }
    var druh: Druh, cislo: String, kdo: String?, kdy: Date?, kde: String, nadpis: String?, uryvek: String, shody: [Range<Int>]
    var id: String { druh.rawValue + ":" + cislo }
    init?(_ j: J) {
        guard let d = j.s("druh").flatMap({ k in Druh.allCases.first { $0.klic == k } }), let i = j.s("id"), let u = j.s("uryvek") else { return nil }
        druh = d; cislo = i; kdo = j.s("kdo"); kdy = j.cas("kdy"); kde = Tajne.zakryj(j.s("kde") ?? ""); nadpis = j.s("nadpis").map(Tajne.zakryj); uryvek = Tajne.zakryj(u)
        let n = u.unicodeScalars.count
        shody = (j.d["shody"] as? [[Any]] ?? []).compactMap { p in
            guard p.count == 2, let a = (p[0] as? NSNumber)?.intValue, let k = (p[1] as? NSNumber)?.intValue, a >= 0, k > 0, a < n else { return nil }
            return a..<min(n, a + k)
        }
    }
    static func useky(_ t: String, _ shody: [Range<Int>]) -> [(text: String, shoda: Bool)] {
        var r: [(String, Bool)] = []
        for (i, z) in t.unicodeScalars.enumerated() {
            let s = shody.contains { $0.contains(i) }
            if r.last?.1 == s { r[r.count - 1].0.unicodeScalars.append(z) } else { r.append((String(z), s)) }
        }
        return r
    }
}
struct Nalezy: Equatable {
    var nalezy: [Nalez], dalsi: String?, neprohledano: [String]
    init(_ j: J) { var ids = Set<String>(); nalezy = j.pole("vysledky").compactMap(Nalez.init).filter { ids.insert($0.id).inserted }; dalsi = j.s("dalsi"); neprohledano = j.pole("neprohledano").compactMap { $0.s("veta") } }
}
struct MistoNalezu: Equatable {
    struct Polozka: Identifiable, Equatable { var id: String, kdo: String?, kdy: Date?, text: String, hledana: Bool }
    var nadpis: String?, kde: String, polozky: [Polozka], agent: String?, vystup: String?, ukol: Int?
    init(_ j: J) {
        nadpis = j.s("nadpis").map(Tajne.zakryj); kde = Tajne.zakryj(j.s("kde") ?? ""); agent = j.s("agent"); vystup = j.s("vystup"); ukol = j.i("ukol")
        polozky = j.pole("polozky").enumerated().compactMap { i, x in x.s("text").map { Polozka(id: x.s("id") ?? "\(i)", kdo: x.s("kdo"), kdy: x.cas("kdy"), text: Tajne.zakryj($0), hledana: x.b("hledana") ?? false) } }
    }
}
enum Tajne {
    private static let slovo = #"(?i)(?<![\p{L}\p{N}])(?:[a-z0-9]{1,20}[_-]){0,4}(?:hesl(?:o|a|u|e|em|y|ům|ech)|hesel|password(?:em|u|y)?|passwd|passphrase|pass|pwd|(?:access|refresh|auth|id)?token(?:u|em|y|ů|s)?|(?:client)?secret|(?:api|private|access|auth|secret)[ _-]?key|(?<=[_-])key|(?:api[ _-]?)?klíč(?:e|i|em|ů)?|pin(?:u|em)?|(?:ověřovací|přihlašovací|jednorázový) kód|kód ke? [^\s:]{1,30})(?![\p{L}\p{N}])"#
    private static let vzory: [(NSRegularExpression, Int)] = [
        (slovo + #"(?:[ \t]+[^\s:=]{1,20}){0,3}["'„“”`]?\s*(?:je|is|zní)?\s*[:=–]?\s*["„“]([^"„“”\n]{3,80})["“”]"#, 1),
        (slovo + #"(?:[ \t]+[^\s:=]{1,20}){0,3}["'„“”`]?\s*(?:je|is)?\s*[:=–]\s*["'„“”`]?([^\s"'“”`]{3,})"#, 1),
        (slovo + #"(?:\s+[\p{L}-]{1,15}){0,3}?\s+(?:je|is|zní)\s+["'„“”`]?(?!(?:špatn|správn|uložen|potřeb|povinn|zapom|nov|star|stejn|jin|prázdn)\p{L}*)([^\s"'“”`]{4,})"#, 1),
        (slovo + #"(?:\s+[\p{L}-]{1,15}){0,3}?\s+["'„“”`]?(?!\d{1,2}[:.]\d{2}(?!\d))(?!\d{4}-\d{2}-\d{2})((?=[^\s"'“”`]{0,200}\d)[^\s"'“”`]{4,})"#, 1),
        (#"(?i)\bbearer\s+([A-Za-z0-9._~+/=-]{8,})"#, 1),
        (#"\b((?:sk|pk|rk|ghp|gho|ghs|github_pat|xox[abprs]|tskey|AKIA|AIza|glpat|hf)[-_A-Za-z0-9]{12,})"#, 1),
        (#"\b(eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_.-]{10,})"#, 1),
        (#"(?i)https?://[^\s/:@]+:([^\s/@]+)@"#, 1),
        (#"(?i)[?&](?:token|key|auth|password|sig|signature)=([^\s&]{4,})"#, 1),
        (#"(?<![A-Za-z0-9+/_-])((?=[A-Za-z0-9+/_-]*[0-9])(?=[A-Za-z0-9+/_-]*[A-Z])(?=[A-Za-z0-9+/_-]*[a-z])[A-Za-z0-9+_-]{32,}={0,2})(?![A-Za-z0-9+/_-])"#, 1),
    ].compactMap { v, s in (try? NSRegularExpression(pattern: v)).map { ($0, s) } }
    static func zakryj(_ t: String) -> String {
        var s = Cesky.porrez(t)
        for (r, k) in vzory {
            for m in r.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
                guard let u = Range(m.range(at: k), in: s) else { continue }
                s.replaceSubrange(u, with: String(repeating: "•", count: s[u].unicodeScalars.count))
            }
        }
        return s
    }
}
