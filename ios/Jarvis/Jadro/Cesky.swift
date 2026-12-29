import Foundation

enum Cesky {
    static func pocet(_ n: Int, _ jeden: String, _ dva: String, _ pet: String) -> String {
        "\(n) " + (n == 1 ? jeden : (2...4).contains(n) ? dva : pet)
    }
    static func otazek(_ n: Int) -> String { pocet(n, "otázka", "otázky", "otázek") }

    static func jmeno(_ id: String) -> String { nelamat(Soukrome.jmena[id] ?? id) }

    static func nelamat(_ t: String) -> String {
        t.replacingOccurrences(of: #"(?<=\p{L})-(?=\p{L})"#, with: "\u{2011}", options: .regularExpression)
    }
}
