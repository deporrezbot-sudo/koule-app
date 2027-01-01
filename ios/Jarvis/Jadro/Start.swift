import Foundation

struct ZaznamStartu: Codable, Equatable {
    struct Krok: Codable, Equatable { let co: String, ms: Int }
    let kdy: Date
    var kroky: [Krok] = []
    var obsah: Int?
    var pojistka = false
    var stoji = false
    var naPozadi = false
    var selhal: Bool { !naPozadi && pojistka }

    static func pridej(_ z: ZaznamStartu, k h: [ZaznamStartu]) -> [ZaznamStartu] { Array((h.filter { $0.kdy != z.kdy } + [z]).suffix(20)) }
    static func veta(_ h: [ZaznamStartu]) -> String {
        let v = h.filter { !$0.naPozadi }, s = v.filter(\.selhal).count
        guard !v.isEmpty else { return "zatím žádný záznam" }
        return s == 0 ? "v pořádku" : "\(s) z \(v.count) se zasekl\(s == 1 ? "" : s < 5 ? "y" : "o")"
    }
}
