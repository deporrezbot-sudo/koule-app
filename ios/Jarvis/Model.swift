import Foundation


struct Kancelar: Decodable {
    var agenti: [Agent]
    var otazky: [Otazka]
}

struct Agent: Decodable, Identifiable {
    var jmeno: String
    var role: String?
    var stav: String?
    var dela: String?
    var ceka_na: String?
    var id: String { jmeno }
}

struct Otazka: Decodable, Identifiable, Equatable {
    var id: Int
    var agent: String
    var text: String
    var moznosti: [String]
    var cas: String?
    var kredity: Int? = nil
    var jen_v_okne: Bool? = nil
    var vOkne: Bool { jen_v_okne == true }
}

struct Udalost: Decodable {
    var p: Int
    var t: String
    var text: String?
    var nazev: String?
    var popis: String?
    var cas: String?
    var jak: String?
}

struct Proud: Decodable {
    var udalosti: [Udalost]
}

extension Proud {
    func odpoved(po od: Int) -> String? {
        let texty = udalosti.filter { $0.p > od && $0.t == "text" }.compactMap { $0.text?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return texty.isEmpty ? nil : texty.joined(separator: "\n\n")
    }
    var konecTahu: Bool { udalosti.last?.t == "tah_konec" }
    var posledniP: Int { udalosti.map(\.p).max() ?? 0 }
}

struct UkazkaSouboru: Identifiable, Equatable {
    var id: String
    var agent: String
    var nazev: String
    var mime: String
    var popis: String
    var cas: String?
    var druh: String { mime.hasPrefix("image/") ? "obrazek" : mime.hasPrefix("video/") ? "video" : mime == "application/pdf" ? "pdf" : "jine" }
    var pripona: String { (nazev as NSString).pathExtension.isEmpty ? (druh == "obrazek" ? "jpg" : druh == "video" ? "mp4" : "pdf") : (nazev as NSString).pathExtension }
}
