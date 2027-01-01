import SwiftUI

@MainActor
final class Chat: ObservableObject, Identifiable {
    let kontext: String
    var id: String { kontext }
    @Published var zpravy: [Zprava] = [] { didSet { if zpravy != oldValue { poskladej() } } }
    @Published private(set) var vystupy: [Vystup] = [] { didSet { if vystupy != oldValue { poskladej() } } }
    private(set) var radky: [RadekChatu] = []
    @Published var pracuje = false
    @Published var starsi = false
    @Published var nacteno = false
    @Published var chyba: String?
    @Published var rozepsane = ""
    @Published var konce: [String: String] = [:]
    @Published var koncept = ""
    @Published var prilohy: [ChatView.Priloha] = []
    private weak var velin: Velin?
    private var prichozi = Rozepsane()

    init(_ kontext: String, _ velin: Velin) {
        self.kontext = kontext
        self.velin = velin
        if let u = Uloziste.nacti(cesta) { prevezmi(J(data: u.data), zUloziste: true) }
    }
    private var cesta: String {
        var c = "api/jarvis/zpravy?pocet=50"
        if kontext.hasPrefix("oblast:") { c += "&oblast=" + (velin?.cast(String(kontext.dropFirst(7))) ?? "") }
        if kontext.hasPrefix("agent:") { c += "&agent=" + (velin?.cast(String(kontext.dropFirst(6))) ?? "") }
        return c
    }
    var fronta: [KOdeslani] { velin?.fronta.filter { $0.kontext == kontext } ?? [] }

    func obnov() async {
        guard let velin else { return }
        if kontext != "jarvis", !velin.umi.contains("agent") { if velin.spojeno { chyba = Chyba.neumi.errorDescription }; return }
        do { prevezmi(try await velin.nacti(cesta), zUloziste: false); chyba = nil }
        catch is CancellationError {}
        catch { chyba = error.localizedDescription }
    }
    func nactiStarsi() async {
        guard let velin, starsi, let p = zpravy.first(where: { $0.stav != .ceka }) else { return }
        guard let j = try? await velin.nacti(cesta + "&pred=" + velin.cast(p.id), uloz: false) else { return }
        let nove = cti(j)
        starsi = (j.b("starsi") ?? false) && !nove.isEmpty
        vystupy = Nahledy.sluc(j.pole("vystupy").compactMap(Vystup.init), vystupy)
        zpravy = Rozhovor.sluc(zpravy, nove, nejvys: .max)
    }
    private func poskladej() { radky = Nahledy.radky(zpravy, vystupy) }
    func ukazano(_ x: Vystup) {
        let n = Nahledy.odPrvni([x], zpravy, starsi: starsi)
        if !n.isEmpty { vystupy = Nahledy.sluc(vystupy, n) }
    }
    private func cti(_ j: J) -> [Zprava] { j.pole("zpravy").compactMap { Zprava($0, uzivatel: Soukrome.uzivatel, klicPro: Soukrome.klicPro) } }

    private func prevezmi(_ j: J, zUloziste: Bool) {
        let nove = cti(j)
        let jsouStarsi = j.b("starsi") ?? false
        let navazuje = Rozhovor.bezDiry(zpravy, nove, starsi: jsouStarsi)
        if navazuje.isEmpty { starsi = jsouStarsi }
        zpravy = Rozhovor.sluc(navazuje, nove, nejvys: max(200, navazuje.count + nove.count))
        vystupy = Nahledy.odPrvni(Nahledy.sluc(vystupy, j.pole("vystupy").compactMap(Vystup.init)), zpravy, starsi: starsi)
        if let na = j.s("tah_konec_na"), let jak = j.s("tah_konec") { konce[na] = jak }
        guard !zUloziste else { return }
        nacteno = true
        pracuje = j.b(Soukrome.klicPise) ?? j.b("pracuje") ?? false
        if let velin {
            for z in nove { if let k = z.klic { velin.idZprav[k] = z.id } }
            velin.fronta = Rozhovor.zbyva(velin.fronta.filter { $0.kontext == kontext }, zpravy) + velin.fronta.filter { $0.kontext != kontext }
        }
        if !pracuje { prichozi.smaz() }
        prekresliRozepsane()
    }

    func kus(_ j: J) {
        prichozi.pridej(j.d["kus"] as? String ?? "", na: j.s("zprava_id") ?? "", poradi: j.i("poradi"))
        prekresliRozepsane()
        if !rozepsane.isEmpty { pracuje = true }
    }
    private func prekresliRozepsane() {
        let t = prichozi.text(zpravy)
        if t != rozepsane { rozepsane = t }
    }
    func hotovo(_ j: J) {
        let jak = j.s("jak") ?? "ok"
        for i in j.texty("zprava_ids") { konce[i] = jak }
    }

    func konec(_ klic: String, idServeru: String?) -> (jak: String, text: String)? {
        guard let z = zpravy.last(where: { $0.klic == klic || (idServeru != nil && ($0.id == idServeru || $0.zpravaId == idServeru)) }) else { return nil }
        let id = [z.id, z.zpravaId].compactMap { $0 }
        let pozdejsi = zpravy.suffix(from: zpravy.lastIndex(of: z)!).dropFirst().contains { p in p.moje && [p.id, p.zpravaId].compactMap { $0 }.contains { konce[$0] != nil } }
        let maOdpoved = zpravy.contains { !$0.moje && $0.odpovedNa.map(id.contains) == true }
        guard let jak = konce[z.id] ?? z.zpravaId.flatMap({ konce[$0] }) ?? (pozdejsi && maOdpoved ? "ok" : nil), !pracuje || pozdejsi else { return nil }
        return (jak, zpravy.filter { !$0.moje && $0.odpovedNa.map(id.contains) == true }.map(\.text).joined(separator: "\n\n"))
    }
    static func poznamka(_ jak: String?, agent: String? = nil) -> String? {
        switch jak {
        case "preruseno": return "Přerušeno, zbytek možná chybí."
        case "chyba": return agent.map { "\($0): odpověď spadla, zbytek možná chybí." } ?? "Porrezovi to spadlo, zbytek možná chybí."
        case "limit": return (agent.map { "\($0): došel limit účtu." } ?? "Porrezovi došel limit účtu.") + " Pokračovat může, až se obnoví."
        default: return nil
        }
    }
}
