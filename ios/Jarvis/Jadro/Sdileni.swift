import Foundation

enum Sdileni {
    static let nejvysPriloh = 10, nejvysBajtu = 20 * 1024 * 1024, nejvysZnaku = 8000

    static func text(_ poznamka: String, odkazy: [String], texty: [String]) -> String {
        let p = poznamka.trimmingCharacters(in: .whitespacesAndNewlines)
        return ([p] + odkazy.map { "Sdílený odkaz: " + $0 } + texty.map { "Sdílený text:\n" + $0.trimmingCharacters(in: .whitespacesAndNewlines) }).filter { !$0.isEmpty }.joined(separator: "\n\n")
    }
    static func bezOpakovani(_ texty: [String], odkazy: [String]) -> [String] {
        var ven: [String] = []
        for t in texty.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }) where !t.isEmpty && !odkazy.contains(t) && !ven.contains(t) { ven.append(t) }
        return ven
    }

    static func prekazka(text: String, priloh: Int, vadnych: Int) -> String? {
        if vadnych > 0 { return vadnych == 1 ? "Jednu věc poslat nejde. Odeber ji křížkem." : "Některé věci poslat nejdou. Odeber je křížkem." }
        if priloh > nejvysPriloh { return "Najednou jde poslat nejvýš \(nejvysPriloh) příloh, tady je jich \(priloh)." }
        if text.unicodeScalars.count > nejvysZnaku { return "Text je moc dlouhý, server vezme nejvýš \(nejvysZnaku) znaků. Pošli ho jako soubor." }
        return nil
    }

    enum Krok: Equatable { case poslano, ulozeno, nedorucitelne, znovu, nejiste, neodeslo, odmitnuto }
    static func dorucena(_ stav: String?) -> Krok { switch stav { case "ceka": return .ulozeno; case "selhalo": return .nedorucitelne; case "nejiste", nil: return .nejiste; default: return .poslano } }
    static func krok(_ chyba: Chyba?, pokus: Int, znaKlic: Bool) -> Krok {
        switch chyba {
        case nil: return .poslano
        case .sit?: return znaKlic && pokus < 2 ? .znovu : .nejiste
        case .neodeslo?, .klid?, .pcSpi?, .odhlaseno?: return .neodeslo
        case .konflikt?: return .nejiste
        default: return .odmitnuto
        }
    }
    static func nejiste(_ bylo: Bool, po k: Krok) -> Bool { switch k { case .nejiste, .znovu: return true; case .neodeslo: return bylo; case .poslano, .ulozeno, .nedorucitelne, .odmitnuto: return false } }
    static func hlaska(_ k: Krok, nejiste: Bool, znaKlic: Bool, chyba: String) -> String? {
        if k == .poslano || k == .ulozeno { return nil }
        if k == .nedorucitelne { return "Jarvis zprávu nedostal. Pošli ji znovu." }
        if nejiste { return znaKlic ? "Nevím, jestli zpráva došla. Poslat znovu můžeš klidně, podruhé se nezapíše." : "Nevím, jestli zpráva došla. Podívej se do chatu v Jarvisovi." }
        return (k == .odmitnuto ? "Server zprávu nepotvrdil. " : "Neodesláno. ") + chyba
    }
}
