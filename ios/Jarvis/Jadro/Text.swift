import Foundation

enum Blok: Equatable {
    case nadpis(Int, String), odstavec(String), polozka(uroven: Int, znak: String, String), kod(String, String), citace(String)
    case tabulka([String], [[String]]), cara

    static func rozeber(_ text: String) -> [Blok] {
        var ven: [Blok] = [], odst: [String] = []
        func konec() { if !odst.isEmpty { ven.append(.odstavec(odst.joined(separator: "\n"))); odst = [] } }
        let r = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var i = 0
        while i < r.count {
            let radek = r[i], t = radek.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") {
                konec()
                let jazyk = String(t.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var k: [String] = []; i += 1
                while i < r.count, !r[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") { k.append(r[i]); i += 1 }
                ven.append(.kod(jazyk, k.joined(separator: "\n"))); i += 1; continue
            }
            if t.isEmpty { konec(); i += 1; continue }
            if let m = t.range(of: #"^#{1,6} +"#, options: .regularExpression) {
                konec(); ven.append(.nadpis(t[m].filter { $0 == "#" }.count, String(t[m.upperBound...]))); i += 1; continue
            }
            if t.range(of: #"^([-*_])( *\1){2,}$"#, options: .regularExpression) != nil { konec(); ven.append(.cara); i += 1; continue }
            if t.contains("|"), i + 1 < r.count, oddelovac(r[i + 1]) {
                konec()
                let hlava = bunky(t); var radky: [[String]] = []; i += 2
                while i < r.count, r[i].contains("|"), !r[i].trimmingCharacters(in: .whitespaces).isEmpty {
                    var b = bunky(r[i]); while b.count < hlava.count { b.append("") }
                    radky.append(Array(b.prefix(hlava.count))); i += 1
                }
                ven.append(.tabulka(hlava, radky)); continue
            }
            if t.range(of: #"^\d{1,2}\. *\d{1,2}\."#, options: .regularExpression) == nil,
               let m = t.range(of: #"^([-*+•]|\d{1,3}[.)]) +"#, options: .regularExpression) {
                konec()
                let z = t[m].trimmingCharacters(in: .whitespaces)
                let odsazeni = radek.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
                ven.append(.polozka(uroven: min(odsazeni / 2, 3), znak: z.first!.isNumber ? z : "•", String(t[m.upperBound...]))); i += 1; continue
            }
            if t.hasPrefix(">") {
                konec(); var c: [String] = []
                while i < r.count, case let u = r[i].trimmingCharacters(in: .whitespaces), u.hasPrefix(">") {
                    c.append(u.dropFirst().trimmingCharacters(in: .whitespaces)); i += 1
                }
                ven.append(.citace(c.joined(separator: "\n"))); continue
            }
            odst.append(t); i += 1
        }
        konec()
        return ven
    }
    private static func oddelovac(_ r: String) -> Bool {
        let t = r.trimmingCharacters(in: .whitespaces)
        return t.contains("-") && t.contains("|") && t.allSatisfy { "|-: ".contains($0) }
    }
    private static func bunky(_ r: String) -> [String] {
        var t = r.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("|") { t.removeFirst() }
        if t.hasSuffix("|"), !t.hasSuffix("\\|") { t.removeLast() }
        return t.replacingOccurrences(of: "\\|", with: "\u{1}").components(separatedBy: "|")
            .map { $0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\u{1}", with: "|") }
    }

    static func proHlas(_ t: String) -> String {
        rozeber(t).compactMap { b -> String? in
            switch b {
            case .nadpis(_, let s), .odstavec(let s), .citace(let s): return s
            case .polozka(_, _, let s): return s
            case .tabulka(let h, let r): return r.map { zip(h, $0).map { "\($0): \($1)" }.joined(separator: ", ") }.joined(separator: ". ")
            case .kod, .cara: return nil
            }
        }.map {
            $0.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
              .replacingOccurrences(of: #"https?://\S+"#, with: "odkaz", options: .regularExpression)
              .replacingOccurrences(of: #"[*_`]"#, with: "", options: .regularExpression)
        }.joined(separator: "\n")
    }
}
