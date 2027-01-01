import SwiftUI
import UIKit

@MainActor
final class SdileniModel: ObservableObject {
    struct Priloha: Identifiable {
        let id = UUID()
        var nazev: String, znak = "doc.fill", mime = "application/octet-stream"
        var soubor: URL?, nahled: UIImage?, chyba: String?, pozn: String?, idServeru: String?
    }
    @Published var prilohy: [Priloha] = []
    @Published var odkazy: [String] = []
    @Published var texty: [String] = []
    @Published var poznamka = ""
    @Published var nacita = true
    @Published var prihlasen = true
    @Published var posila = false
    @Published var poslano = false
    @Published var ulozeno = false
    private var jenChat = false
    var slozka: URL?
    private(set) var zavreno = false
    private var prace: Task<Void, Never>?
    @Published var nejiste = false
    @Published var hlaska: String?
    @Published var krok = ""
    var zavri: (_ poslano: Bool) -> Void = { _ in }

    private var klic = UUID().uuidString.lowercased(), nahrazuje: String?
    private var token: String?
    private var umi: Set<String>?
    var znaKlic: Bool { umi?.contains("klic") ?? true }

    var text: String { Sdileni.text(poznamka, odkazy: odkazy, texty: texty) }
    var zamceno: Bool { posila || nejiste || poslano }
    var prazdne: Bool { prilohy.isEmpty && text.isEmpty }
    var prekazka: String? { Sdileni.prekazka(text: text, priloh: prilohy.count, vadnych: prilohy.filter { $0.chyba != nil }.count) }
    var jdePoslat: Bool { !nacita && !posila && !poslano && !prazdne && prekazka == nil && (!nejiste || znaKlic) && !jenChat }
    var jdeZrusit: Bool { !posila || krok != Self.posilam }
    private static let posilam = "Posílám"
    func spust() { prace = Task { await posli() } }
    func zastav() { if krok != Self.posilam { prace?.cancel() } }
    func konec(_ p: Bool) { zavreno = true; prace?.cancel(); zavri(p) }

    func overPrihlaseni() { prihlasen = Klicenka.nacti("token") != nil && Klicenka.nacti("adresa").flatMap(Odkaz.adresaVTailnetu) != nil }
    func odeber(_ p: Priloha) { guard !zamceno else { return }; if let u = p.soubor { try? FileManager.default.removeItem(at: u) }; prilohy.removeAll { $0.id == p.id } }

    func posli() async {
        guard jdePoslat, !Task.isCancelled else { return }
        overPrihlaseni()
        guard prihlasen, let t = Klicenka.nacti("token"), let a = Klicenka.nacti("adresa").flatMap(Odkaz.adresaVTailnetu) else { hlaska = "Neodesláno. Otevři \(Soukrome.appka), přihlas se a pak tu klepni na Poslat."; return }
        if let token, token != t {
            guard !nejiste else { hlaska = "Mezitím ses přihlásil znovu. Jestli zpráva došla, uvidíš v chatu v appce."; return }
            for i in prilohy.indices { prilohy[i].idServeru = nil }
            umi = nil
        }
        token = t; posila = true; hlaska = nil
        defer { posila = false; krok = "" }
        let s = ServerSpojeni(adresa: a, token: t)
        do {
            if umi == nil { krok = "Připojuji se"; umi = Set(J(data: try await s.volej("GET", "api/prehled", nil)).texty("umi")) }
            if !prilohy.isEmpty, umi?.contains("prilohy") != true { umi = nil; throw Chyba.text("Přílohy teď server nebere. Zkus to za chvíli.") }
            for i in prilohy.indices where prilohy[i].idServeru == nil {
                guard let u = prilohy[i].soubor else { throw Chyba.text("Příloha se nenačetla.") }
                krok = prilohy.count == 1 ? "Nahrávám přílohu" : "Nahrávám \(i + 1). z \(prilohy.count)"
                let n = prilohy[i].nazev.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_"))) ?? "soubor"
                guard let id = J(data: try await s.nahrajSoubor("api/prilohy?nazev=" + n, u, mime: prilohy[i].mime)).s("id") else { throw Chyba.text("Server přílohu nepřijal.") }
                prilohy[i].idServeru = id
            }
        } catch {
            guard !Task.isCancelled else {
                if nejiste { hlaska = Sdileni.hlaska(.nejiste, nejiste: true, znaKlic: znaKlic, chyba: "") }
                return
            }
            hlaska = Sdileni.hlaska(.neodeslo, nejiste: nejiste, znaKlic: znaKlic, chyba: (error as? Chyba ?? .sit).localizedDescription)
            return
        }
        guard !Task.isCancelled, !zavreno else { return }
        krok = Self.posilam
        var telo: [String: Any] = ["text": text, "klic": klic]
        if let nahrazuje { telo["nahrazuje"] = nahrazuje }
        if !prilohy.isEmpty { telo["prilohy"] = prilohy.compactMap(\.idServeru) }
        var pokus = 0
        while true {
            pokus += 1
            var e: Chyba?
            var stav: String?
            do { let j = J(data: try await s.volej("POST", "api/jarvis/zprava", telo)); if j.s("id") == nil { e = .sit } else { stav = j.s("stav") } } catch { e = error as? Chyba ?? .sit }
            var k = Sdileni.krok(e, pokus: pokus, znaKlic: znaKlic)
            if k == .poslano { k = Sdileni.dorucena(stav); jenChat = k == .nejiste }
            nejiste = Sdileni.nejiste(nejiste, po: k)
            if k == .znovu { try? await Task.sleep(nanoseconds: 2_000_000_000); continue }
            if k == .nedorucitelne { nahrazuje = klic; klic = UUID().uuidString.lowercased() }
            if k == .odmitnuto || k == .nedorucitelne { for i in prilohy.indices { prilohy[i].idServeru = nil } }
            hlaska = Sdileni.hlaska(k, nejiste: nejiste, znaKlic: znaKlic && !jenChat, chyba: e?.localizedDescription ?? "")
            guard k == .poslano || k == .ulozeno else { return }
            ulozeno = k == .ulozeno; poslano = true
            Task { try? await Task.sleep(nanoseconds: ulozeno ? 2_500_000_000 : 900_000_000); konec(true) }
            return
        }
    }
}
