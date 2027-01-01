import Foundation

enum Chyba: LocalizedError, Equatable {
    case text(String), odhlaseno, klid(String?), konflikt(String?), neumi, sit, neodeslo, klic, pcSpi
    var errorDescription: String? {
        switch self {
        case .text(let t): return Cesky.porrez(t)
        case .odhlaseno: return "Telefon je odhlášený. Přihlas se znovu kódem z okna Kanceláře."
        case .klid(let t): return t.map(Cesky.porrez) ?? "Server chce chvíli klid, zkus to za moment."
        case .konflikt(let t): return t.map(Cesky.porrez) ?? "Už vyřízeno jinde."
        case .klic: return "Server nepřijal klíč pro schvalování kreditů."
        case .pcSpi: return "PC spí. Půjde to, až se zapne."
        case .neumi: return "Server tohle zatím neumí."
        case .sit, .neodeslo: return "Server se neozývá. Je zapnutý Tailscale?"
        }
    }

    static func ze(kod: Int, telo: Data, cteni: Bool) -> Chyba {
        let j = J(data: telo), veta = j.s("chyba"), duvod = j.s("duvod")
        if kod == 400, duvod == "klic" { return .klic }
        if duvod == "pc_spi", kod == 409 || kod == 503 { return .pcSpi }
        if duvod == "pc", kod == 503 { return .pcSpi }
        if kod == 503, duvod == "jarvis" { return .klid(veta) }
        if kod == 409, duvod == "zmenen", let veta { return .text(veta) }
        switch kod {
        case 401: return .odhlaseno
        case 404 where veta == nil || (cteni && duvod == nil), 405, 501: return .neumi
        case 409: return .konflikt(duvod == "zodpovezeno" ? "Už odpovězeno jinde." : veta)
        case 429: return .klid(veta)
        case 502, 503, 504: return .sit
        default: return .text(veta ?? "Server odpověděl chybou \(kod).")
        }
    }
}
