import Foundation

enum Cesky {
    static func otazek(_ n: Int) -> String {
        switch n {
        case 1: return "1 otázka"
        case 2...4: return "\(n) otázky"
        default: return "\(n) otázek"
        }
    }

    static let jmena = Soukrome.jmena
    static func jmeno(_ id: String) -> String { nelamat(jmena[id] ?? id) }

    static func nelamat(_ t: String) -> String {
        t.replacingOccurrences(of: #"(?<=\p{L})-(?=\p{L})"#, with: "\u{2011}", options: .regularExpression)
    }
}
