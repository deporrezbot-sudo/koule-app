import Foundation

enum Cesky {
    static func pocet(_ n: Int, _ jeden: String, _ dva: String, _ pet: String) -> String {
        "\(n) " + (n == 1 ? jeden : (2...4).contains(n) ? dva : pet)
    }
    static func otazek(_ n: Int) -> String { pocet(n, "otázka", "otázky", "otázek") }

    static func jmeno(_ id: String) -> String { nelamat(Soukrome.jmena[id] ?? id) }

    static func nelamat(_ t: String) -> String {
        porrez(t).replacingOccurrences(of: #"(?<=\p{L})-(?=\p{L})"#, with: "\u{2011}", options: .regularExpression)
    }

    static func porrez(_ t: String) -> String {
        guard t.contains("Jarvis") || t.contains("JARVIS") else { return t }
        var s = t
        for (r, na) in nahrady { s = r.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: na) }
        return s
    }
    private static let nahrady: [(NSRegularExpression, String)] = {
        let pred = #"(?<![\p{L}\p{N}_/.~@\-\x{2011}])"#, za = #"(?![\p{L}\p{N}_/\-\x{2011}]|\.\p{L})"#
        return [(pred + #"Jarvis([-\x{2011}])V[yý]voj"#, "Porrez$1Vývoj"), (pred + #"Jarvis(\p{Ll}*+)"# + za, "Porrez$1"), (pred + #"JARVIS(\p{Lu}*+)"# + za, "PORREZ$1")]
            .compactMap { v, na in (try? NSRegularExpression(pattern: v)).map { ($0, na) } }
    }()
    static func telefon(_ n: String) -> String { n.hasPrefix("Jarvis, ") ? Soukrome.appka + n.dropFirst(6) : porrez(n) }
}
