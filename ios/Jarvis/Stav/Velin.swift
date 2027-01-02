import Observation
import SwiftUI

struct Zdroj<T> {
    var data: T?
    var kdy: Date?
    var pcSpi = false
    var neumi = false
    var chyba: String?
}
extension Zdroj where T: Equatable {
    func stejnyJako(_ s: Zdroj) -> Bool { data == s.data && pcSpi == s.pcSpi && neumi == s.neumi && chyba == s.chyba && Cas.blizko(kdy, s.kdy) }
}

enum Zalozka: Hashable { case dnes, schvalit, jarvis, kalendar, vic }

@MainActor
@Observable
final class Velin {
    var zdravi = Zdroj<Zdravi>()
    var spojeno = false { didSet { if spojeno, !oldValue { kadr.poSpojeni() } } }
    let kadr = KadrStav()
    var nacteno = false
    var zkuseno = false
    var otazky: [Otazka] = [] {
        didSet {
            if odlozene?.isEmpty == false, oldValue.map(\.id) != otazky.map(\.id) { zamkniOdlozene() }
            guard !oldValue.isEmpty, !otazky.isEmpty, !otazky.map(\.id).starts(with: oldValue.map(\.id)) else { return }
            zamkniKarty()
        }
    }
    func zamkniKarty() {
        otazkySePosunuly = true; uklidZamku?.cancel()
        uklidZamku = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 800_000_000) } catch { return }
            self?.otazkySePosunuly = false
        }
    }
    private(set) var otazkySePosunuly = false
    @ObservationIgnored private var uklidZamku: Task<Void, Never>?
    @ObservationIgnored var koncepty: [String: String] = [:]
    @ObservationIgnored var novyKoncept: (text: String, agent: String, klic: String)?
    private(set) var zavriListy = 0
    var agenti: [Agent] = []
    var ukoly: [Ukol] = [] {
        didSet { if odlozene?.isEmpty == false, oldValue.map(\.id) != ukoly.map(\.id) { zamkniOdlozene() } }
    }
    var odlozene: [Ukol]? {
        didSet {
            if let s = oldValue, let n = odlozene, !s.isEmpty, !n.isEmpty, !n.map(\.id).starts(with: s.map(\.id)) { zamkniOdlozene() }
        }
    }
    private func zamkniOdlozene() {
        odlozeneSePosunuly = true; uklidOdlozenych?.cancel()
        uklidOdlozenych = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 1_200_000_000) } catch { return }
            self?.odlozeneSePosunuly = false
        }
    }
    private(set) var odlozeneSePosunuly = false
    @ObservationIgnored private var uklidOdlozenych: Task<Void, Never>?
    private var prubehyVse: [String: [Prubeh]] = [:]
    private var selhani = 2
    func prubehy(_ kontext: String) -> [Prubeh] {
        guard selhani < 2, !pcSpi else { return [] }
        return prubehyVse[kontext.hasPrefix("agent:") ? String(kontext.dropFirst(6)).lowercased() : kontext] ?? []
    }
    var pokyny: [Pokyn]? {
        didSet {
            guard let s = oldValue, let n = pokyny, !s.isEmpty, !n.isEmpty, s.map({ "\($0.id)\($0.vyrizeny)" }) != n.map({ "\($0.id)\($0.vyrizeny)" }) else { return }
            pokynySePosunuly = true; uklidPokynu?.cancel()
            uklidPokynu = Task { [weak self] in
                do { try await Task.sleep(nanoseconds: 1_200_000_000) } catch { return }
                self?.pokynySePosunuly = false
            }
        }
    }
    private var poslaneOdpovedi: [OdpovedPokynu] = [] { didSet { if poslaneOdpovedi != oldValue, let d = try? JSONEncoder().encode(poslaneOdpovedi) { Uloziste.uloz("pokyny-odpovedi", d) } } }
    private(set) var pokynySePosunuly = false
    @ObservationIgnored private var uklidPokynu: Task<Void, Never>?
    var psatelni: Set<String> = []
    var umi: Set<String> = []
    var jarvisStav = ""
    var jarvisPracuje = false
    var zastaveno = false
    var zastavenoOd: Date?
    var vystupyZmena = 0
    var nejiste: [Int: String] = [:]
    var vyrizeno: [Int: String] = [:]
    var faceIdZmena = false
    private(set) var galerieUlozena = false
    var vOkne = 0 {
        didSet { if odlozene?.isEmpty == false, (oldValue > 0) != (vOkne > 0) { zamkniOdlozene() } }
    }
    var vyuziti: [Vyuziti] = []
    @ObservationIgnored private var pustene: [Int: (ukol: Ukol, kdy: Date)] = [:]
    var vOkneZname = false
    var smiKredity = false
    var cekamNaPotvrzeni = false
    var telefony: [Telefon] = []
    var obnova: Obnova?
    var umiTelefony = false
    var cekajiciTelefony: [Telefon] { smiKredity ? telefony.filter { $0.ceka && $0.kPodpisu != nil } : [] }
    var duvodOdhlaseni: String?
    var prehledKdy: Date?
    var pcSpi = false
    var chybaServeru: String?
    @ObservationIgnored var idZprav: [String: String] = [:]
    private(set) var posilaSe: String?
    var oblasti = Zdroj<[Oblast]>()
    var pracovnici = Zdroj<[Pracovnik]>()
    private var kalendare: [String: Zdroj<ObsahKalendare>] = [:]
    subscript(kalendar m: String) -> Zdroj<ObsahKalendare> { get { kalendare[m] ?? Zdroj() } set { kalendare[m] = newValue } }
    var emaily = Zdroj<[CekajiciEmail]>()
    var treninky = Zdroj<[Trenink]>()
    private(set) var kalendarHokejeNejde = false
    var cviceni = Zdroj<[Cviceni]>()
    @ObservationIgnored var pripravHned = false
    private(set) var konceptyTreninku: [String: KonceptTreninku] = [:]
    var souhrny: [String: Zdroj<SouhrnDne>] = [:]
    var souhrnKdy: String?
    private(set) var podepisuje = false
    var vysledky = Zdroj<VysledkyVidei>()
    var strankyUgc = Zdroj<[StrankaUgc]>()
    var krokyAgentu = Zdroj<[String: PohybAgenta]>()
    subscript(souhrn k: String) -> Zdroj<SouhrnDne> { get { souhrny[k] ?? Zdroj() } set { souhrny[k] = newValue } }
    var rutiny = Zdroj<[Rutina]>()
    var ucty = Zdroj<[Ucet]>()
    var penize = Zdroj<Penize>()
    var push = Zdroj<NastaveniPush>()
    var zalozka: Zalozka = .dnes
    var prihlasit = false
    var predvyplneno: (adresa: String, kod: String)?
    var hlaska: String? {
        didSet {
            uklidHlasky?.cancel(); uklidHlasky = nil
            guard let h = hlaska else { return }
            let doba: UInt64 = h.hasPrefix("Odpovězeno:") ? 2_500_000_000 : 5_000_000_000
            uklidHlasky = Task { [weak self] in
                do { try await Task.sleep(nanoseconds: doba) } catch { return }
                guard !Task.isCancelled else { return }
                self?.hlaska = nil
            }
        }
    }
    @ObservationIgnored private var uklidHlasky: Task<Void, Never>?
    var cil: Odkaz?
    var hlasOtevren = false
    var hokejOtevren = false
    func otevriHokej() -> Bool { guard umi.contains("hokej") || treninky.data != nil else { return false }; hokejOtevren = true; return true }
    var fronta: [KOdeslani] = [] { didSet { if fronta != oldValue { ulozFrontu() } } }

    private(set) var spojeni: Spojeni?
    @ObservationIgnored private(set) var generace = 0
    @ObservationIgnored private var chaty: [String: Chat] = [:]
    @ObservationIgnored private var odesilani: Task<Void, Never>?
    @ObservationIgnored private var beh: Task<Void, Never>?
    @ObservationIgnored private let hodiny: () -> Date
    var tik = 0
    @ObservationIgnored private var tikKdy = Date.distantPast
    func ted() -> Date { _ = tik; return hodiny() }
    private func tikni() { if abs(tikKdy.timeIntervalSinceNow) >= 14 { tikKdy = Date(); tik += 1 } }
    private func zmen<T: Equatable>(_ kam: ReferenceWritableKeyPath<Velin, T>, _ n: T) { if self[keyPath: kam] != n { self[keyPath: kam] = n } }
    private func zmen<T: Equatable>(_ kam: ReferenceWritableKeyPath<Velin, Zdroj<T>>, zdroj n: Zdroj<T>) { let s = self[keyPath: kam]; if !n.stejnyJako(s) { self[keyPath: kam] = n } }

    init(spojeni: Spojeni?, ted: @escaping () -> Date = { Date() }) {
        self.spojeni = spojeni
        hodiny = ted
        prihlasit = spojeni == nil
        nactiFrontu()
        kadr.pripoj(self)
        if spojeni != nil { zUloziste() }
    }

    var jarvis: Chat { chat("jarvis") }
    func chat(_ kontext: String) -> Chat {
        if let c = chaty[kontext] { return c }
        let c = Chat(kontext, self); chaty[kontext] = c
        return c
    }
    var souhrn: Souhrn { .spocitej(zdravi.data ?? Zdravi(), spojeno: spojeno, zastaveno: zastaveno, ted: ted()) }
    var cekaNaTebe: Int { keSchvaleni.count + vOkne }
    var kPotvrzeni: Otazka? {
        guard smiKredity else { return nil }
        return otazky.first { o in o.cekaNaTelefon != nil && o.jdeVyridit(ted()) && odlozenaPotvrzeni[o.id] != o.cekaNaTelefon }
    }
    var odlozenaPotvrzeni: [Int: Date] = [:]
    func stav(_ d: Domena) -> StavKarty { if zdravi.data?.nehlidane?.contains(d.nazev) == true { return .nevim }; let s = d.skutecny(ted()); return !spojeno && s == .ok ? .nevim : s }
    var ulozeno: Bool { !spojeno && nacteno }

    func nacti(_ cesta: String, uloz: Bool = true, klic: String? = nil) async throws -> J {
        guard let s = spojeni else { throw Chyba.odhlaseno }
        let g = generace
        do {
            let d = try await s.volej("GET", cesta, nil)
            guard g == generace else { throw CancellationError() }
            if uloz { Uloziste.uloz(klic ?? cesta, d) }
            return J(data: d)
        } catch { try osetri(error, g); throw error }
    }
    @discardableResult
    func posli(_ metoda: String, _ cesta: String, _ telo: [String: Any]? = nil) async throws -> J {
        guard let s = spojeni else { throw Chyba.odhlaseno }
        let g = generace
        do {
            let d = try await s.volej(metoda, cesta, telo ?? [:])
            guard g == generace else { throw CancellationError() }
            return J(data: d)
        } catch { try osetri(error, g); throw error }
    }
    private func osetri(_ e: Error, _ g: Int) throws {
        guard g == generace else { throw CancellationError() }
        if case Chyba.odhlaseno? = e as? Chyba { odhlas(volat: false); duvodOdhlaseni = Chyba.odhlaseno.errorDescription! + (fronta.isEmpty ? "" : " Neodeslané zprávy zůstaly v telefonu a odejdou potom.") }
    }

    private func napln<T: Equatable>(_ kam: ReferenceWritableKeyPath<Velin, Zdroj<T>>, _ cesta: String, klic: String? = nil, _ cti: (J) -> T) async {
        do {
            let j = try await nacti(cesta, klic: klic)
            zmen(kam, zdroj: Zdroj(data: cti(j), kdy: j.cas("data_z") ?? ted(), pcSpi: j.b("pc_spi") ?? false))
        } catch is CancellationError { return }
        catch Chyba.neumi { zmen(kam, zdroj: Zdroj(neumi: true)) }
        catch { let c = error.localizedDescription; if self[keyPath: kam].chyba != c { self[keyPath: kam].chyba = c } }
    }

    var umiKroky: Bool { umi.contains("agenti-kroky") }
    func obnovKroky() async {
        guard umiKroky else { return }
        do {
            let j = try await nacti("api/agenti/kroky", uloz: false)
            zmen(\.krokyAgentu, zdroj: Zdroj(data: PohybAgenta.vsichni(j), kdy: j.cas("data_z") ?? ted(), pcSpi: j.b("pc_spi") ?? false))
        } catch is CancellationError { return }
        catch { let c = error.localizedDescription; if krokyAgentu.chyba != c { krokyAgentu.chyba = c } }
    }
    func sledujKroky() async {
        while !Task.isCancelled {
            await obnovKroky()
            try? await Task.sleep(for: .seconds(5))
        }
    }
    func pohyb(_ jmeno: String) -> PohybAgenta? {
        guard agentiZive, krokyAgentu.chyba == nil, !krokyAgentu.pcSpi, let k = krokyAgentu.kdy, ted().timeIntervalSince(k) < 60 else { return nil }
        return krokyAgentu.data?[jmeno]
    }
    var agentiZive: Bool { spojeno && !staryPrehled && !pcSpi }

    func obnovPrehled() async {
        defer { tikni() }
        do {
            let j = try await nacti("api/prehled")
            prevezmi(j); let k = j.cas("data_z") ?? ted(); if !Cas.blizko(k, prehledKdy) { prehledKdy = k }
            zmen(\.chybaServeru, nil); zmen(\.spojeno, true); zmen(\.nacteno, true); umiZive = true; zmen(\.zkuseno, true); zmen(\.selhani, 0)
        } catch is CancellationError { return }
        catch {
            zmen(\.spojeno, false); zmen(\.zkuseno, true); selhani += 1
            switch error as? Chyba { case .sit?, .neodeslo?, .odhlaseno?, nil: zmen(\.chybaServeru, nil); default: zmen(\.chybaServeru, error.localizedDescription) }
            return
        }
        await napln(\.zdravi, "api/velin/zdravi") { [zdravi] in Zdravi($0).klidne(zdravi.data) }
        if oblastiKdy.map({ ted().timeIntervalSince($0) > 60 }) ?? true { oblastiKdy = ted(); await obnovOblasti() }
        if dilyDnes.contains(where: { $0.id == "domena:lide" || $0.druh == "clovek" }), pracovniciZkus.map({ ted().timeIntervalSince($0) > 300 }) ?? true { pracovniciZkus = ted(); await obnovPracovniky() }
        Widgety.obnov(self)
        if Uloziste.zapnuto { await ZivyPrubeh.obnov(spojeni, umi: umi.contains("zive")) }
    }
    @ObservationIgnored private var pracovniciZkus: Date?
    func dnes(_ p: Pracovnik) -> Int? { Pracovnik.platiDnes(pracovnici.kdy, chyba: pracovnici.chyba != nil || pracovnici.pcSpi, ted: ted()) ? p.dnes : nil }
    @ObservationIgnored private var oblastiKdy: Date?
    private func prevezmi(_ j: J) {
        zmen(\.pcSpi, j.b("pc_spi") ?? false)
        zmen(\.otazky, j.pole("otazky").compactMap(Otazka.init))
        zmen(\.nejiste, nejiste.filter { n in otazky.contains { $0.id == n.key } })
        zmen(\.agenti, j.pole("agenti").compactMap(Agent.init).sorted { ($0.poradi, $0.jmeno) < ($1.poradi, $1.jmeno) })
        zmen(\.psatelni, Set(j.pole("agenti").filter { $0.b("psat") ?? false }.compactMap { $0.s("jmeno") }))
        var u = j.pole("ukoly").compactMap(Ukol.init), o = j.ma("odlozene") ? j.pole("odlozene").compactMap(Ukol.init) : nil
        pustene = pustene.filter { ted().timeIntervalSince($0.value.kdy) < 10 }
        for (i, p) in pustene where o?.contains(where: { $0.id == i }) == true {
            o?.removeAll { $0.id == i }
            if !u.contains(where: { $0.id == i }) { u.append(p.ukol) }
        }
        zmen(\.ukoly, u)
        if o != odlozene { odlozene = o }
        prevezmiPokyny(j)
        zmen(\.vyuziti, j.pole("ucty").compactMap(Vyuziti.init))
        zmen(\.prubehyVse, Dictionary(j.o("prubehy").d.keys.map { ($0.lowercased(), j.o("prubehy").pole($0).compactMap(Prubeh.init)) }, uniquingKeysWith: { a, _ in a }))
        zmen(\.umi, Set(j.texty("umi")))
        zmen(\.jarvisStav, j.o("jarvis").s("stav") ?? "")
        zmen(\.jarvisPracuje, j.o("jarvis").b("pracuje") ?? false)
        zmen(\.zastaveno, j.b("zastaveno") ?? false); zmen(\.zastavenoOd, zastaveno ? j.cas("zastaveno_od") : nil)
        zmen(\.vOkne, j.i("v_okne") ?? 0); zmen(\.vOkneZname, j.ma("v_okne"))
        zmen(\.smiKredity, j.o("zarizeni").b("schvaluje_kredity") ?? false); zmen(\.faceIdZmena, smiKredity && KlicSchvaleni.zmeneno)
        zmen(\.cekamNaPotvrzeni, !smiKredity && (j.o("zarizeni").b("ceka_na_potvrzeni") ?? false))
        zmen(\.umiTelefony, j.ma("telefony"))
        let tel = j.pole("telefony").compactMap(Telefon.init); if tel != telefony { telefony = tel }
        let ob = j.ma("obnova") ? Obnova(j.o("obnova")) : nil; if ob != obnova { obnova = ob }
    }
    private func prevezmiPokyny(_ j: J) {
        let n = j.ma("pokyny") ? j.pole("pokyny").compactMap(Pokyn.init) : nil
        if n != pokyny { pokyny = n }
        if let n { zmen(\.poslaneOdpovedi, OdpovedPokynu.uklid(poslaneOdpovedi, n)) }
    }
    func odpovezPokyn(_ p: Pokyn, _ text: String, hotovo: Bool) -> Bool {
        guard let z = KOdeslani.naPokyn(p, text, hotovo: hotovo, klic: UUID().uuidString.lowercased(), cas: ted()) else {
            if text.count > 8000 { hlaska = "Odpověď je moc dlouhá, zkrať ji prosím." }
            return false
        }
        fronta.append(z)
        Task { await odesli() }
        return true
    }
    func odpovediNa(_ p: Pokyn) -> [OdpovedPokynu] { OdpovedPokynu.vse(p, poslaneOdpovedi, fronta) }
    var pokynyZive: Bool { spojeno && !pcSpi }
    var pokynyTed: Date { pokynyZive ? ted() : prehledKdy ?? ted() }
    func obnovOblasti() async { await napln(\.oblasti, "api/oblasti") { $0.pole("oblasti").compactMap(Oblast.init).sorted { ($0.poradi, $0.nazev) < ($1.poradi, $1.nazev) } } }
    func obnovPracovniky() async { await napln(\.pracovnici, "api/velin/pracovnici") { $0.pole("pracovnici").compactMap(Pracovnik.init) } }
    func obnovKalendar(_ den: Date) async {
        let m = Mrizka.klic(den), dny = Mrizka.dny(den), klic = "kalendar-" + m
        if self[kalendar: m].data == nil, let u = Uloziste.nacti(klic) {
            let j = J(data: u.data)
            self[kalendar: m] = Zdroj(data: ObsahKalendare(j), kdy: j.cas("data_z") ?? u.kdy, pcSpi: j.b("pc_spi") ?? false)
        }
        let hotove = Set(zapisy.filter { $0.stav == .odeslano }.map(\.klic))
        func t(_ x: Date) -> String { String(Cas.iso(x).prefix(10)) }
        await napln(\.[kalendar: m], "api/velin/kalendar?od=\(t(dny[0]))&do=\(t(dny[dny.count - 1]))", klic: klic, ObsahKalendare.init)
        if self[kalendar: m].chyba == nil { zapisy.removeAll { hotove.contains($0.klic) } }
    }
    var dnes = UlozeneDnes() { didSet { if dnes != oldValue, let d = try? JSONEncoder().encode(dnes) { Uloziste.uloz("dnes", d) } } }
    @ObservationIgnored private var dnesSrovnano = false
    func ulozDnes(_ r: Rozlozeni?) {
        guard r != dnes.rozlozeni else { return }
        if !stareDnes, Uloziste.nacti("dnes-ikony") == nil { odlozDnes("dnes-ikony") }
        dnes = UlozeneDnes(rozlozeni: r, zmeneno: Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded()), odeslano: false)
        Task { await srovnejDnes() }
    }
    private func odlozDnes(_ klic: String) { if let d = try? JSONEncoder().encode(UlozeneDnes(rozlozeni: dnes.rozlozeni)) { Uloziste.uloz(klic, d) } }
    func prepniDnes(_ stare: Bool) {
        guard stare != stareDnes else { return }
        let jina = stare ? "dnes-ikony" : "dnes-dlazdice"
        let d = Uloziste.nacti(jina).flatMap { try? JSONDecoder().decode(UlozeneDnes.self, from: $0.data) }
        odlozDnes(stare ? "dnes-dlazdice" : "dnes-ikony")
        stareDnes = stare
        if let d { ulozDnes(d.rozlozeni) }
    }
    var plocha: Plocha? { didSet { if plocha != oldValue, let d = try? JSONEncoder().encode(plocha) { Uloziste.uloz("plocha", d) } } }
    var bezPlochy = UserDefaults.standard.bool(forKey: "bezPlochy") { didSet { UserDefaults.standard.set(bezPlochy, forKey: "bezPlochy") } }
    var domuNahoru = 0
    var plochaNaPosledni = 0
    @ObservationIgnored var plochaNaKonci = false
    @ObservationIgnored var plochaZaneprazdnena = false
    func nactiPlochu() { if let u = Uloziste.nacti("plocha"), let p = try? JSONDecoder().decode(Plocha?.self, from: u.data) { plocha = p } }
    var plochaDomu: Plocha { (plocha ?? vychoziPlocha).sNovymi(naPlochu, hlavni: Soukrome.hlavni) }
    private var vychoziPlocha: Plocha {
        Plocha.vychozi(domeny: naPlochu, hlavni: Soukrome.hlavni, stranky: Soukrome.strankyPlochy, agent: Soukrome.agentPlochy, vic: Vic.vse(self).map { "vic:" + $0.rawValue }, vlastni: dnes.rozlozeni?.dily.map(\.id))
    }
    func naDomu(_ id: String) -> Bool { bezPlochy ? dilyDnes.contains { $0.id == id } : plochaDomu.ids.contains(id) }
    var naPlochu: [String] { domeny + (umi.contains("ugc-stranky") || strankyUgc.data != nil ? ["@ugc"] : []) + (agenti.isEmpty ? [] : ["@agenti"]) }
    var domeny: [String] { zdravi.data?.domeny.map(\.id) ?? [] }
    var stareDnes = UserDefaults.standard.bool(forKey: "stareDnes") { didSet { UserDefaults.standard.set(stareDnes, forKey: "stareDnes") } }
    var dilyDnes: [Dil] { stareDnes ? Rozlozeni.kUkazani(dnes.rozlozeni, domeny: domeny, problemy: souhrn.problemy) : Rozlozeni.domu(dnes.rozlozeni, domeny: domeny, problemy: souhrn.problemy, hlavni: Soukrome.hlavni) }
    func pridejNaDnes(_ id: String, _ v: Velikost = .mala) {
        if !bezPlochy { var p = plochaDomu; p.zname = Array(Set(p.zname + naPlochu)).sorted(); plocha = p.pridano(NaPlose(id: id), strana: 0, radku: 6); return }
        var d = dnes.rozlozeni?.dily ?? (stareDnes ? Rozlozeni.vychozi(domeny) : Rozlozeni.vychoziDomu(domeny, hlavni: Soukrome.hlavni))
        guard !d.contains(where: { $0.id == id }) else { return }
        d.append(Dil(id: id, velikost: v)); ulozDnes(Rozlozeni(dily: d, zname: Array(Set((dnes.rozlozeni?.zname ?? (stareDnes ? [] : [Rozlozeni.znackaDomu])) + domeny)).sorted()))
    }
    func srovnejDnes() async {
        guard umi.contains("rozlozeni"), !dnesSrovnano || !dnes.odeslano, let j = try? await nacti("api/telefon/rozlozeni", uloz: false) else { return }
        let ze = j.cas("zmeneno")
        switch dnes.krok(server: ze) {
        case .nic: break
        case .prevzit:
            let r = j.ma("rozlozeni") ? (try? JSONSerialization.data(withJSONObject: j.o("rozlozeni").d)).flatMap { try? JSONDecoder().decode(Rozlozeni.self, from: $0) } : nil
            if j.ma("rozlozeni"), r == nil { break }
            dnes = UlozeneDnes(rozlozeni: r, zmeneno: ze)
        case .poslat:
            let posilam = dnes
            let telo: Any = posilam.rozlozeni.flatMap { try? JSONEncoder().encode($0) }.flatMap { try? JSONSerialization.jsonObject(with: $0) } ?? NSNull()
            guard (try? await posli("PUT", "api/telefon/rozlozeni", ["rozlozeni": telo, "zmeneno": Cas.iso(posilam.zmeneno ?? Date())])) != nil else { return }
            if dnes == posilam { dnes.odeslano = true }
        }
        dnesSrovnano = true
    }
    var rozhodnuti: [Rozhodnuti] = [] { didSet { if rozhodnuti != oldValue, let d = try? JSONEncoder().encode(rozhodnuti) { Uloziste.uloz("rozhodnuti", d) } } }
    var poznamky: [String: [PoznamkaVidea]] = [:] { didSet { if poznamky != oldValue, let d = try? JSONEncoder().encode(poznamky) { Uloziste.uloz("poznamky", d) } } }
    var pozdeji: [Int] = []
    var hlasHned = false
    var tmavaLista = false
    var oblohaListy: Color?
    var obrazVidea: UIImage?
    var bezListy = false
    var vicNahoru = 0
    var potvrzeno = 0
    var poslednich = Zdroj<[Vystup]>()
    var posledniVidea: [Vystup] { Array((poslednich.data ?? []).prefix(3)) }
    @ObservationIgnored private var odesilaRozhodnuti = false
    var keSchvaleni: [Otazka] { Zasobnik.poradi(otazky, rozhodnuto: Set(rozhodnuti.map(\.otazka)), pozdeji: pozdeji) }
    var jdouVratit: [Rozhodnuti] { _ = tik; return rozhodnuti.filter { $0.odejde > Date() } }
    var umiSchvalovani: Bool { umi.contains("schvalovani_videi") }
    var zadosti: [ZadostPredani] = [] { didSet { if zadosti != oldValue, let d = try? JSONEncoder().encode(zadosti) { Uloziste.uloz("zadosti", d) } } }
    private(set) var predano: [String: ZadostPredani] = [:]
    var prepisuji: Set<String> = []
    private var procCeka: String?
    @ObservationIgnored private var umiZive = false
    var cekajiRozhodnuti: String? {
        let n = rozhodnuti.filter { $0.odejde <= Date() }.count + zadosti.filter { $0.chyba == nil }.count
        return Cekani.veta(n, proc: procCeka ?? (zkuseno && !spojeno ? "bez spojení" : nil))
    }
    func jdePoslat(_ p: PoznamkaVidea) -> Bool { !p.prazdna || (p.hlasovka && umiSchvalovani && umi.contains("prilohy")) }

    @discardableResult func rozhodni(_ r: Rozhodnuti) -> Bool {
        guard !rozhodnuti.contains(where: { $0.otazka == r.otazka }) else { return false }
        nejiste[r.otazka] = nil
        rozhodnuti.append(r)
        if !r.schvaleno { let jde = Set(r.poznamky.map(\.id)), z = (poznamky[r.vystup] ?? []).filter { !jde.contains($0.id) }; poznamky[r.vystup] = z.isEmpty ? nil : z }
        Task { try? await Task.sleep(for: .seconds(Rozhodnuti.vraceni + 0.1)); tik += 1; await odesliRozhodnuti() }
        return true
    }
    func vrat(_ r: Rozhodnuti) {
        guard let i = rozhodnuti.firstIndex(where: { $0.klic == r.klic }), rozhodnuti[i].odejde > Date() else { hlaska = "Už odešlo. Napiš připomínku u videa v Galerii."; return }
        rozhodnuti.remove(at: i)
        if !r.schvaleno { vratPoznamky(r.poznamky, r.vystup) }
        pozdeji.removeAll { $0 == r.otazka }
    }
    private func vratPoznamky(_ p: [PoznamkaVidea], _ vystup: String) { let ma = poznamky[vystup] ?? []; poznamky[vystup] = p + ma.filter { x in !p.contains { $0.id == x.id } } }
    private func odesliRozhodnutiHned() {
        guard rozhodnuti.contains(where: { $0.odejde > Date() }), spojeni != nil else { return }
        for i in rozhodnuti.indices { rozhodnuti[i].odejde = .distantPast }
        Task { await odesliRozhodnuti() }
    }
    private func uvazlo(_ proc: String) { if procCeka == nil { hlaska = "Rozhodnutí čeká v telefonu: \(proc). Odejde samo." }; procCeka = proc }
    func odesliRozhodnuti() async {
        guard !odesilaRozhodnuti, spojeni != nil, umiZive, rozhodnuti.contains(where: { $0.odejde <= Date() }) || zadosti.contains(where: { $0.chyba == nil }) else { return }
        odesilaRozhodnuti = true; defer { odesilaRozhodnuti = false }
        var pozadi = UIBackgroundTaskIdentifier.invalid
        pozadi = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(pozadi); pozadi = .invalid }
        defer { if pozadi != .invalid { UIApplication.shared.endBackgroundTask(pozadi) } }
        let g = generace
        while let r = rozhodnuti.first(where: { $0.odejde <= Date() }) {
            do {
                if umiSchvalovani { try await posli("POST", "api/vystupy/\(cast(r.vystup))/rozhodnuti", try await sPrilohami(r).telo) }
                else { try await posli("POST", "api/otazky/\(r.otazka)/odpoved", ["text": r.text]) }
                hotovo(r)
            }
            catch Chyba.odhlaseno { return }
            catch Chyba.pcSpi { uvazlo("PC spí"); return }
            catch Chyba.klid(let t) { uvazlo(t?.trimmingCharacters(in: CharacterSet(charactersIn: ". ")) ?? "server chce chvíli klid"); return }
            catch Chyba.sit, Chyba.neodeslo { uvazlo("server se neozývá"); return }
            catch is CancellationError { return }
            catch Chyba.konflikt(let t) where !umiSchvalovani { hlaska = t; hotovo(r) }
            catch {
                guard g == generace else { return }
                rozhodnuti.removeAll { $0.klic == r.klic }
                if !r.schvaleno { vratPoznamky(r.poznamky.map { var p = $0; p.hlasovkaId = nil; p.snimekId = nil; return p }, r.vystup) }
                nejiste[r.otazka] = "Neuloženo: " + error.localizedDescription; hlaska = nejiste[r.otazka]
            }
        }
        guard g == generace else { return }
        await odesliZadosti(g)
        if g == generace, procCeka == nil, rozhodnuti.contains(where: { $0.odejde <= Date() }) { Task { await odesliRozhodnuti() } }
    }
    private func hotovo(_ r: Rozhodnuti) {
        if r.schvaleno { potvrzeno += 1 }
        if r.predat { zadej(ZadostPredani(vystup: r.vystup, popis: r.popis, md5: r.md5)) }
        rozhodnuti.removeAll { $0.klic == r.klic }; otazky.removeAll { $0.id == r.otazka }; vyrizeno[r.otazka] = r.hlaska
        for p in r.poznamky { Uloziste.smazPoznamku(p.id) }
    }
    private func sPrilohami(_ r: Rozhodnuti) async throws -> Rozhodnuti {
        guard umi.contains("prilohy"), let s = spojeni else { return r }
        var n = r
        func cti(_ u: URL) throws -> Data? {
            guard FileManager.default.fileExists(atPath: u.path) else { return nil }
            guard let d = try? Data(contentsOf: u) else { throw Chyba.sit }
            return d
        }
        for i in n.poznamky.indices {
            let p = n.poznamky[i]
            if p.hlasovka, p.hlasovkaId == nil, let d = try cti(Uloziste.hlasovka(p.id)) { n.poznamky[i].hlasovkaId = J(data: try await s.nahraj("api/prilohy?nazev=poznamka-\(p.id).m4a", d, mime: "audio/mp4")).s("id") }
            if p.snimek, p.snimekId == nil, let d = try cti(Uloziste.snimek(p.id)) { n.poznamky[i].snimekId = J(data: try await s.nahraj("api/prilohy?nazev=poznamka-\(p.id).jpg", d, mime: "image/jpeg")).s("id") }
            if let k = rozhodnuti.firstIndex(where: { $0.klic == r.klic }) { rozhodnuti[k].poznamky = n.poznamky }
        }
        return n
    }
    private func zadej(_ z: ZadostPredani) { zadosti.removeAll { $0.vystup == z.vystup }; zadosti.append(z) }
    func predej(_ z: ZadostPredani) { var n = z; n.chyba = nil; zadej(n); hlaska = "Žádost odchází."; Task { await odesliRozhodnuti() } }
    private func odesliZadosti(_ g: Int) async {
        while let z = zadosti.first(where: { $0.chyba == nil }) {
            guard umi.contains(Soukrome.predat) else {
                zadosti.removeAll { $0.vystup == z.vystup }
                _ = zarad("Pošli prosím \(Soukrome.komu) \(Soukrome.kam) schválené video „\(z.popis)“ (výstup č. \(z.vystup)\(z.md5.map { ", md5 " + $0 } ?? "")). Čisté video bez textu. Až odejde, napiš mi to.", kontext: "jarvis"); continue
            }
            do {
                try await posli("POST", "api/vystupy/\(cast(z.vystup))/\(Soukrome.predat)", ["klic": z.klic, "md5": z.md5 ?? NSNull()])
                predano[z.vystup] = z; zadosti.removeAll { $0 == z }; hlaska = "Porrez to pošle \(Soukrome.komu)."
            }
            catch Chyba.odhlaseno { return }
            catch Chyba.pcSpi { uvazlo("PC spí"); return }
            catch Chyba.klid(let t) { uvazlo(t?.trimmingCharacters(in: CharacterSet(charactersIn: ". ")) ?? "server chce chvíli klid"); return }
            catch Chyba.sit, Chyba.neodeslo { uvazlo("server se neozývá"); return }
            catch is CancellationError { return }
            catch { guard g == generace else { return }; if let i = zadosti.firstIndex(of: z) { zadosti[i].chyba = error.localizedDescription } }
        }
        procCeka = nil
    }
    func prepis(_ p: PoznamkaVidea) async -> String? {
        guard umi.contains("prepis"), let s = spojeni, let d = try? Data(contentsOf: Uloziste.hlasovka(p.id)),
              let id = (try? await s.nahraj("api/prilohy?nazev=poznamka-\(p.id).m4a", d, mime: "audio/mp4")).flatMap({ J(data: $0).s("id") }) else { return nil }
        return (try? await posli("POST", "api/prepis", ["priloha": id]))?.s("text")
    }

    var zapisy: [ZapisKalendare] = [] { didSet { if zapisy != oldValue, let d = try? JSONEncoder().encode(zapisy) { Uloziste.uloz("kalendar-zapisy", d) } } }
    var jdeZapsatKalendar: Bool { umi.contains("kalendar_zapis") }
    @ObservationIgnored private var zapisuje = false
    func zapis(_ z: ZapisKalendare, misto stary: String? = nil) {
        if let s = stary { guard zapisy.first(where: { $0.klic == s })?.jdePrepsat == true else { hlaska = "Mezitím odešlo. Podívej se na událost znovu."; return }; zapisy.removeAll { $0.klic == s } }
        zapisy.append(z)
        Task { await odesliKalendar() }
    }
    func zahodZapis(_ z: ZapisKalendare) {
        guard zapisy.first(where: { $0.klic == z.klic })?.jdePrepsat == true else { hlaska = "Už odchází, zahodit nejde."; return }
        zapisy.removeAll { $0.klic == z.klic }
    }
    func odesliKalendar() async {
        guard !zapisuje, spojeni != nil, jdeZapsatKalendar else { return }
        zapisuje = true; defer { zapisuje = false }
        let g = generace
        var pozadi = UIBackgroundTaskIdentifier.invalid
        pozadi = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(pozadi); pozadi = .invalid }
        defer { if pozadi != .invalid { UIApplication.shared.endBackgroundTask(pozadi) } }
        var odeslo = false
        while let z = zapisy.first(where: { $0.stav == .ceka }) {
            func nastav(_ s: ZapisKalendare.Stav) { if let i = zapisy.firstIndex(where: { $0.klic == z.klic }) { zapisy[i].stav = s } }
            if let i = zapisy.firstIndex(where: { $0.klic == z.klic }) { zapisy[i].pokusu += 1 }
            do { try await posli(z.metoda, z.cesta, z.telo); nastav(.odeslano); odeslo = true }
            catch Chyba.neodeslo { if g == generace, let i = zapisy.firstIndex(where: { $0.klic == z.klic }) { zapisy[i].pokusu -= 1 }; break }
            catch Chyba.sit, Chyba.klid, Chyba.pcSpi, Chyba.odhlaseno { break }
            catch is CancellationError { break }
            catch Chyba.konflikt(let t) { nastav(.odmitnuto(t ?? "Událost se mezitím změnila jinde.")) }
            catch { nastav(.odmitnuto(error.localizedDescription)) }
        }
        guard odeslo, g == generace else { return }
        for m in kalendare.keys { if let d = Cas.cti(m + "-01") { await obnovKalendar(d) } }
    }
    func platna(_ z: ZapisKalendare) -> Udalost? { kalendare.values.lazy.compactMap { $0.data?.udalosti.first(where: z.tyka) }.first }
    func smazaneUdalosti() async throws -> [Udalost] { try await nacti("api/velin/kalendar/smazane", uloz: false).pole("udalosti").compactMap(Udalost.init) }
    func vratUdalost(_ id: String, klic: String) async -> Bool {
        guard await akce({ try await posli("POST", "api/velin/kalendar/\(id)/obnovit", ["klic": klic]) }) else { return false }
        for m in kalendare.keys { if let d = Cas.cti(m + "-01") { await obnovKalendar(d) } }
        return true
    }
    private static func ctiZapisy() -> [ZapisKalendare] { Uloziste.nacti("kalendar-zapisy").flatMap { try? JSONDecoder().decode([ZapisKalendare].self, from: $0.data) } ?? [] }

    func obnovEmaily() async { await napln(\.emaily, "api/velin/email") { $0.pole("emaily").compactMap(CekajiciEmail.init).sorted { ($0.cekaOd ?? .distantFuture) < ($1.cekaOd ?? .distantFuture) } } }
    func obnovPosledni() async { await napln(\.poslednich, "api/vystupy") { Array($0.pole("vystupy").compactMap(Vystup.init).filter { $0.druh == "video" && $0.nahled != nil }.prefix(60)) } }
    func obnovRutiny() async { await napln(\.rutiny, "api/velin/rutiny") { $0.pole("rutiny").compactMap(Rutina.init) } }
    func obnovUcty() async {
        guard penizeZive else { if umiZive { penize = Zdroj() }; if penize.data == nil { await obnovStareUcty() }; return }
        await napln(\.penize, "api/velin/penize", Penize.init); prevezmiPlatby()
    }
    private func prevezmiPlatby() { if let p = penize.data { ucty = Zdroj(data: Ucet.serad(p.predplatna.filter { !$0.zrusene }.map(Ucet.init)), kdy: penize.kdy, pcSpi: penize.pcSpi) } }
    var penizeZive: Bool { umi.contains("penize") }
    var umiPenize: Bool { umi.contains("penize") || penize.data != nil }
    private func obnovStareUcty() async { await napln(\.ucty, "api/velin/ucty") { Ucet.serad($0.pole("ucty").compactMap(Ucet.init)) } }
    func obnovSouhrn(_ k: String) async { await napln(\.[souhrn: k], "api/velin/souhrn?kdy=\(k)", klic: "souhrn-\(k)", SouhrnDne.init) }
    func obnovVysledky() async { await napln(\.vysledky, "api/velin/vysledky?dni=7", klic: "vysledky", VysledkyVidei.init) }
    func obnovStranky() async {
        guard umi.contains("ugc-stranky") else { return }
        await napln(\.strankyUgc, "api/velin/ugc", klic: "stranky-ugc") { $0.pole("stranky").compactMap(StrankaUgc.init) }
    }
    func odskrtni(_ stranka: String, _ c: Int, _ vyslo: Bool?) async throws {
        let o: Any = vyslo ?? NSNull()
        let d = try await posli("PUT", "api/velin/ugc/test", ["stranka": stranka, "c": c, "vyslo": o])
        if let s = StrankaUgc(d.ma("stranka") && d.o("stranka").ma("id") ? d.o("stranka") : d), let i = strankyUgc.data?.firstIndex(where: { $0.id == s.id }) { strankyUgc.data?[i] = s } else { await obnovStranky() }
    }
    func obnovTreninky() async {
        guard umi.contains("hokej") else { return }
        func den(_ n: Int) -> String { String(Cas.iso(Cas.kalendar.date(byAdding: .day, value: n, to: ted()) ?? ted()).prefix(10)) }
        await napln(\.treninky, "api/velin/hokej/treninky?od=\(den(-90))&do=\(den(60))", klic: "hokej-treninky") { [weak self] j in
            self?.kalendarHokejeNejde = j.b("kalendar_ok") == false
            return j.pole("treninky").compactMap(Trenink.init)
        }
    }
    private(set) var naLede: PrubehTreninku?
    func ulozPrubeh(_ p: PrubehTreninku?) { guard spojeni != nil, naLede != p else { return }; naLede = p; if let d = try? JSONEncoder().encode(p) { Uloziste.uloz("hokej-na-lede", d) } }
    func stahniSchemata(_ p: PlanTreninku) async {
        for c in Set(p.radky.compactMap { Cviceni.proRadek($0, cviceni.data ?? [])?.id }) where cviceni.data?.first(where: { $0.id == c })?.nahled == true && Uloziste.nacti("hokej-nahled-" + c) == nil {
            if let d = try? await spojeni?.volej("GET", "api/velin/hokej/cviceni/\(cast(c))/nahled", nil) { Uloziste.uloz("hokej-nahled-" + c, d) }
        }
    }
    func obnovCviceni() async { guard umi.contains("hokej") else { return }; await napln(\.cviceni, "api/velin/hokej/cviceni", klic: "hokej-cviceni") { $0.pole("cviceni").compactMap(Cviceni.init) } }
    func konceptTreninku(_ t: Trenink) -> KonceptTreninku? { konceptyTreninku[t.klic] }
    func ulozKoncept(_ t: Trenink, _ k: KonceptTreninku?) {
        guard konceptyTreninku[t.klic] != k else { return }
        konceptyTreninku[t.klic] = k
        if let d = try? JSONEncoder().encode(konceptyTreninku) { Uloziste.uloz("hokej-koncepty", d) }
    }
    var osireleKoncepty: [Trenink] {
        guard !kalendarHokejeNejde, treninky.chyba == nil else { return [] }
        let ma = Set((treninky.data ?? []).map(\.klic))
        return konceptyTreninku.keys.filter { !ma.contains($0) }.sorted().compactMap { k in Trenink.Druh(rawValue: String(k.dropFirst(11))).map { Trenink(datum: String(k.prefix(10)), druh: $0) } }
    }
    func prenesKoncept(_ z: Trenink, na n: Trenink) {
        guard let k = konceptTreninku(z), konceptTreninku(n) == nil, n.plan == nil else { return }
        ulozKoncept(n, KonceptTreninku(plan: k.plan.kopie(), verze: n.verze)); ulozKoncept(z, nil)
    }
    enum VysledekUlozeni { case ulozeno, zmeneno(String), neulozeno(String) }
    func navrhniTrenink(_ t: Trenink, _ text: String, _ plan: PlanTreninku?) async throws -> PlanTreninku {
        let j = try await posli("POST", "api/velin/hokej/navrh", ["datum": t.datum, "druh": t.druh.rawValue, "minut": t.minut.flatMap { (5...240).contains($0) ? $0 : nil } ?? NSNull(), "text": String(text.prefix(2000)), "plan": plan?.telo ?? NSNull()])
        return PlanTreninku(j.o("plan"))
    }
    func ulozTrenink(_ t: Trenink, _ plan: PlanTreninku, verze: String?) async -> VysledekUlozeni {
        func prevezmi(_ n: Trenink) { if let i = t.najdi(treninky.data ?? []) { treninky.data?[i] = n } else { treninky.data?.append(n) } }
        do {
            guard let n = Trenink(try await posli("PUT", "api/velin/hokej/trenink", t.telo(plan, verze: verze))), n.plan.map(plan.ulozeneJako) == true else { await obnovTreninky(); return .neulozeno("Server uložil něco jiného, než je tady. Otevři trénink znovu a zkontroluj ho.") }
            prevezmi(n); return .ulozeno
        } catch is CancellationError { return .neulozeno("Ukládání se přerušilo.") }
        catch Chyba.konflikt(let c) { await obnovTreninky(); return .zmeneno((c ?? "Trénink se mezitím změnil jinde.") + " Tvoje úpravy zůstaly v telefonu.") }
        catch Chyba.sit {
            await obnovTreninky()
            guard treninky.chyba == nil else { return .neulozeno("Nevím, jestli se to uložilo, server se neozývá. Úpravy zůstaly v telefonu, uložit jde bezpečně znovu.") }
            return t.najdi(treninky.data ?? []).flatMap { treninky.data?[$0] }?.prijal(plan, od: verze) == true ? .ulozeno : .neulozeno("Neuložilo se. Úpravy zůstaly v telefonu, zkus to za chvíli znovu.")
        }
        catch { return .neulozeno("Neuloženo. " + error.localizedDescription) }
    }
    func obnovPush() async { await napln(\.push, "api/push/nastaveni", NastaveniPush.init) }

    private func zUloziste() {
        func z<T>(_ kam: ReferenceWritableKeyPath<Velin, Zdroj<T>>, _ klic: String, _ cti: (J) -> T) {
            guard let u = Uloziste.nacti(klic) else { return }
            let j = J(data: u.data)
            self[keyPath: kam] = Zdroj(data: cti(j), kdy: j.cas("data_z") ?? u.kdy, pcSpi: j.b("pc_spi") ?? false)
        }
        if let u = Uloziste.nacti("api/prehled") { let j = J(data: u.data); prevezmi(j); umi = []; nacteno = true; prehledKdy = j.cas("data_z") ?? u.kdy }
        galerieUlozena = Uloziste.nacti("api/vystupy") != nil
        z(\.zdravi, "api/velin/zdravi", Zdravi.init)
        z(\.oblasti, "api/oblasti") { $0.pole("oblasti").compactMap(Oblast.init).sorted { ($0.poradi, $0.nazev) < ($1.poradi, $1.nazev) } }
        z(\.pracovnici, "api/velin/pracovnici") { $0.pole("pracovnici").compactMap(Pracovnik.init) }
        z(\.emaily, "api/velin/email") { $0.pole("emaily").compactMap(CekajiciEmail.init) }
        z(\.rutiny, "api/velin/rutiny") { $0.pole("rutiny").compactMap(Rutina.init) }
        z(\.ucty, "api/velin/ucty") { Ucet.serad($0.pole("ucty").compactMap(Ucet.init)) }
        z(\.penize, "api/velin/penize", Penize.init); prevezmiPlatby()
        z(\.push, "api/push/nastaveni", NastaveniPush.init)
        for k in ["rano", "vecer"] { z(\.[souhrn: k], "souhrn-\(k)", SouhrnDne.init) }
        z(\.vysledky, "vysledky", VysledkyVidei.init)
        z(\.strankyUgc, "stranky-ugc") { $0.pole("stranky").compactMap(StrankaUgc.init) }
        kalendarHokejeNejde = Uloziste.nacti("hokej-treninky").map { J(data: $0.data).b("kalendar_ok") == false } ?? false
        z(\.treninky, "hokej-treninky") { $0.pole("treninky").compactMap(Trenink.init) }
        z(\.cviceni, "hokej-cviceni") { $0.pole("cviceni").compactMap(Cviceni.init) }
    }
    private func nactiFrontu() {
        zapisy = Self.ctiZapisy()
        naLede = Uloziste.nacti("hokej-na-lede").flatMap { try? JSONDecoder().decode(PrubehTreninku?.self, from: $0.data) } ?? nil
        konceptyTreninku = Uloziste.nacti("hokej-koncepty").map { KonceptTreninku.nacti($0.data) } ?? [:]
        nactiPlochu()
        dnes = Uloziste.nacti("dnes").flatMap { try? JSONDecoder().decode(UlozeneDnes.self, from: $0.data) } ?? UlozeneDnes()
        rozhodnuti = Uloziste.nacti("rozhodnuti").flatMap { try? JSONDecoder().decode([Rozhodnuti].self, from: $0.data) } ?? []
        zadosti = Uloziste.nacti("zadosti").flatMap { try? JSONDecoder().decode([ZadostPredani].self, from: $0.data) } ?? []
        poznamky = Uloziste.nacti("poznamky").flatMap { try? JSONDecoder().decode([String: [PoznamkaVidea]].self, from: $0.data) } ?? [:]
        poslaneOdpovedi = Uloziste.nacti("pokyny-odpovedi").flatMap { try? JSONDecoder().decode([OdpovedPokynu].self, from: $0.data) } ?? []
        guard let u = Uloziste.nacti("fronta"), var f = try? JSONDecoder().decode([KOdeslani].self, from: u.data) else { return }
        let znaKlic = Uloziste.nacti("api/prehled").map { J(data: $0.data).texty("umi").contains("klic") } ?? false
        if !znaKlic { for i in f.indices where f[i].stav == .ceka && f[i].pokusu > 0 { f[i].stav = .nejiste } }
        fronta = f
    }
    private func ulozFrontu() { if let d = try? JSONEncoder().encode(fronta) { Uloziste.uloz("fronta", d) } }

    func spust() {
        guard beh == nil, spojeni != nil else { return }
        if UIApplication.shared.isProtectedDataAvailable { Uloziste.uklid(poznamky: idPoznamek) }
        beh = Task { [weak self] in
            await withTaskGroup(of: Void.self) { g in
                g.addTask { [weak self] in
                    while !Task.isCancelled {
                        await self?.obnovPrehled()
                        await self?.odesli()
                        await self?.odesliKalendar()
                        await self?.odesliRozhodnuti()
                        await self?.srovnejDnes()
                        try? await Task.sleep(nanoseconds: 15_000_000_000)
                    }
                }
                g.addTask { [weak self] in await self?.poslouchejZive() }
            }
        }
    }
    private(set) var postaveno = 0
    func nactiZnovu() { beh?.cancel(); beh = nil; postaveno += 1; spust() }
    var posledniStav: String? {
        guard nacteno, let k = prehledKdy else { return nil }
        let n = cekaNaTebe
        return "Poslední známý stav \(Cas.stari(k, ted())): " + (n == 0 ? "nic na tebe nečekalo." : "\((2...4).contains(n) ? "čekaly" : n == 1 ? "čekala" : "čekalo") na tebe \(Cesky.pocet(n, "věc", "věci", "věcí")).")
    }
    func zastavBeh() { if spojeno { Widgety.obnov(self) }; odesliRozhodnutiHned(); beh?.cancel(); beh = nil; selhani = 2; spojeno = false; zkuseno = false }

    private func poslouchejZive() async {
        var pauza: UInt64 = 1
        while !Task.isCancelled {
            guard let s = spojeni else { return }
            for await d in s.zive() {
                pauza = 1
                ramec(J(data: d))
            }
            if Task.isCancelled { return }
            try? await Task.sleep(nanoseconds: pauza * 1_000_000_000)
            pauza = min(pauza * 2, 30)
        }
    }
    @ObservationIgnored private var ceka: Set<String> = []
    private func brzy(_ co: String, za: Double = 0.4, _ prace: @escaping @MainActor () async -> Void) {
        guard ceka.insert(co).inserted else { return }
        Task { try? await Task.sleep(nanoseconds: UInt64(za * 1e9)); ceka.remove(co); await prace() }
    }
    private func zmenaAgenta(_ a: J) {
        guard let n = Agent(a) else { return }
        agenti = (agenti.filter { $0.jmeno != n.jmeno } + [n]).sorted { ($0.poradi, $0.jmeno) < ($1.poradi, $1.jmeno) }
        if n.jmeno.lowercased() == "jarvis" {
            jarvisStav = n.stav; jarvisPracuje = a.b("pracuje") ?? (n.stav == "pracuje")
            brzy("chat:jarvis") { [weak self] in await self?.chaty["jarvis"]?.obnov() }
        }
    }
    private func ramec(_ j: J) {
        let kontext = j.s("agent").map { "agent:" + $0 } ?? j.s("oblast").map { "oblast:" + $0 } ?? "jarvis"
        switch j.s("typ") {
        case "text": chaty[kontext]?.kus(j)
        case "odpoved_hotova": chaty[kontext]?.hotovo(j); brzy("chat:" + kontext) { [weak self] in await self?.chaty[kontext]?.obnov() }
        case "zprava":
            for (k, c) in chaty { brzy("chat:" + k) { await c.obnov() } }
            brzy("oblasti") { [weak self] in await self?.obnovOblasti() }
        case "agent" where !j.o("agent").d.isEmpty: zmenaAgenta(j.o("agent"))
        case "zdravi", "otazky", "agent", "ukoly", "prehled", "v_okne": brzy("prehled", za: j.s("typ") == "otazky" ? 0.4 : 5) { [weak self] in await self?.obnovPrehled() }
        case "prubehy": if let a = j.s("agent")?.lowercased() { prubehyVse[a] = j.pole("prubehy").compactMap(Prubeh.init) }
        case "telefony", "obnova": brzy("prehled") { [weak self] in await self?.obnovPrehled() }
        case "pokyny" where j.ma("pokyny"): prevezmiPokyny(j)
        case "ucty" where j.ma("ucty"): vyuziti = j.pole("ucty").compactMap(Vyuziti.init)
        case "vystup", "ukazka":
            for m in Nahledy.mistnosti(j) {
                guard var x = Vystup(j.o("vystup")) else { break }
                x.chatCas = m.cas ?? x.chatCas
                chaty.first { $0.key.lowercased() == m.kontext.lowercased() }?.value.ukazano(x)
            }
            brzy("vystupy") { [weak self] in self?.vystupyZmena += 1; await self?.obnovOblasti() }
        case "oblast": brzy("oblasti") { [weak self] in await self?.obnovOblasti() }
        default: break
        }
    }

    func zarad(_ text: String, kontext: String, prilohy: [String] = []) -> String {
        let z = KOdeslani(klic: UUID().uuidString.lowercased(), text: text, kontext: kontext, prilohy: prilohy, cas: ted())
        fronta.append(z)
        Task { await odesli() }
        return z.klic
    }
    func znovu(_ klic: String) {
        guard let i = fronta.firstIndex(where: { $0.klic == klic }), [.nejiste, .selhalo].contains(fronta[i].stav) else { return }
        fronta[i] = Rozhovor.znovu(fronta[i], klic: fronta[i].pokyn == nil ? UUID().uuidString.lowercased() : klic)
        Task { await odesli() }
    }
    func znovu(_ z: Zprava, kontext: String) {
        var n = KOdeslani(klic: UUID().uuidString.lowercased(), text: z.text, kontext: kontext, cas: ted())
        n.nahrazuje = z.klic
        fronta.append(n)
        Task { await odesli() }
    }
    func zrus(_ z: Zprava, _ chat: Chat) async {
        await akce {
            do { try await posli("DELETE", "api/jarvis/zprava/\(cast(z.zpravaId ?? z.id))"); chat.zpravy.removeAll { $0.id == z.id } }
            catch Chyba.konflikt { hlaska = "Už odešla, zrušit nejde." }
        }
        await chat.obnov()
    }
    func zahod(_ klic: String) { fronta.removeAll { $0.klic == klic } }

    func odesli() async {
        if let o = odesilani { await o.value; return }
        guard spojeni != nil, fronta.contains(where: { $0.stav == .ceka }) else { return }
        let g = generace
        var pozadi = UIBackgroundTaskIdentifier.invalid
        pozadi = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(pozadi); pozadi = .invalid }
        let t = Task { await odesliVse() }
        odesilani = t
        await t.value
        if g == generace { odesilani = nil; posilaSe = nil }
        if pozadi != .invalid { UIApplication.shared.endBackgroundTask(pozadi) }
    }
    private func odesliVse() async {
        let znaKlic = umi.contains("klic")
        while let z = fronta.first(where: { $0.stav == .ceka && ($0.kontext == "jarvis" || umi.contains("agent")) }) {
            let (cesta, text) = z.cesta(umiPokyny: umi.contains("pokyny-odpoved")), pokyn = cesta.hasPrefix("api/pokyny/")
            var telo: [String: Any] = ["text": text, "klic": z.klic]
            if pokyn { telo["hotovo"] = z.hotovo ?? false }
            if z.kontext.hasPrefix("oblast:") { telo["oblast"] = String(z.kontext.dropFirst(7)) }
            if z.kontext.hasPrefix("agent:") { telo["agent"] = String(z.kontext.dropFirst(6)) }
            if !z.prilohy.isEmpty { telo["prilohy"] = z.prilohy }
            if let n = z.nahrazuje { telo["nahrazuje"] = n }
            if let i = fronta.firstIndex(where: { $0.klic == z.klic }) { fronta[i].pokusu += 1 }
            posilaSe = z.klic
            defer { if posilaSe == z.klic { posilaSe = nil } }
            let v: Rozhovor.Vysledek
            do {
                let j = try await posli("POST", cesta, telo)
                if let n = z.pokyn { poslaneOdpovedi.append(OdpovedPokynu(pokyn: n, klic: z.klic, text: z.hotovo == true && z.text == KOdeslani.udelano ? "" : z.text, hotovo: z.hotovo ?? false, cas: z.cas)) }
                if pokyn {
                    if let n = Pokyn(j.o("pokyn")), let i = pokyny?.firstIndex(where: { $0.id == n.id }) { pokyny?[i] = n }
                    fronta.removeAll { $0.klic == z.klic }
                    await chaty[z.kontext]?.obnov(); continue
                }
                if let i = j.s("id") { idZprav[z.klic] = i }
                if let n = z.nahrazuje { chaty[z.kontext]?.zpravy.removeAll { $0.klic == n } }
                v = .prijato(j.s("id") ?? "")
            } catch is CancellationError { return }
            catch Chyba.neodeslo, Chyba.klid, Chyba.pcSpi { v = .neodeslo }
            catch Chyba.sit { v = .sit }
            catch Chyba.odhlaseno {
                if let i = fronta.firstIndex(where: { $0.klic == z.klic }) { fronta[i].pokusu = 0; fronta[i].stav = .ceka }
                return
            }
            catch { v = .odmitnuto; hlaska = error.localizedDescription }
            guard let i = fronta.firstIndex(where: { $0.klic == z.klic }) else { continue }
            var n = Rozhovor.poPokusu(fronta[i], v, znaKlic: znaKlic)
            if case .neodeslo = v { n.pokusu = 0 }
            fronta[i] = n
            if n.stav == .ceka { return }
            if n.stav == .odeslano { await chaty[z.kontext]?.obnov() }
        }
    }

    @discardableResult
    func akce(_ prace: () async throws -> Void) async -> Bool {
        do { try await prace(); return true }
        catch is CancellationError { return false }
        catch { hlaska = error.localizedDescription; return false }
    }
    func odpovez(_ o: Otazka, _ text: String) async {
        guard !o.vOkne else { return }
        nejiste[o.id] = nil
        let nevim = "Nevím, jestli odpověď „\(text)“ došla. Když došla, otázka po obnovení zmizí."
        do {
            try await posli("POST", "api/otazky/\(o.id)/odpoved", ["text": text])
            vyrizeno[o.id] = "Odpovězeno: \(text)"; otazky.removeAll { $0.id == o.id }
            hlaska = "Odpovězeno: \(text.count > 80 ? text.prefix(80) + "…" : text)"
            return
        }
        catch is CancellationError { nejiste[o.id] = nevim }
        catch Chyba.konflikt {
            hlaska = "Už je odpovězeno. Jak to dopadlo, uvidíš v okně na PC."
            vyrizeno[o.id] = hlaska; nejiste[o.id] = hlaska
        }
        catch Chyba.sit { nejiste[o.id] = nevim; hlaska = nevim }
        catch { hlaska = "Odpověď neodešla. " + error.localizedDescription; nejiste[o.id] = hlaska }
        Task { await obnovPrehled() }
    }
    func schval(_ o: Otazka) async {
        podepisuje = true; defer { podepisuje = false }
        guard let veta = o.kPodpisu, let castka = o.castka, smiKredity else { return }
        guard !o.vyprsela(ted()) else { hlaska = "Žádost už vypršela, agent se musí zeptat znovu."; return }
        let g = generace
        let podpis: String
        switch await KlicSchvaleni.podepis(veta, "Schválit \(castka)") {
        case .podpis(let p): podpis = p
        case .zruseno: hlaska = "Neschváleno."; return
        case .chyba(let t): hlaska = t; nejiste[o.id] = t; return
        }
        guard g == generace else { return }
        guard otazky.contains(o), let telo = o.teloSchvaleni(podpis: podpis) else { hlaska = "Žádost se mezitím změnila. Podívej se na ni znovu."; return }
        await vyrid(o, telo, "Schváleno: \(castka).", nejiste: "Nevím, jestli schválení došlo. Ověř to v okně na PC.")
    }
    func potvrd(_ t: Telefon) async {
        guard smiKredity, let veta = t.kPodpisu, Telefon.jeVeta(veta) else { return }
        let g = generace
        switch await KlicSchvaleni.podepis(veta, "Povolit telefonu \(t.nazev) schvalovat kredity") {
        case .podpis(let p):
            guard g == generace, telefony.contains(t) else { hlaska = "Telefon se mezitím změnil. Podívej se na něj znovu."; return }
            if await akce({ try await posli("POST", "api/telefony/\(cast(t.id))/potvrdit", ["podpis": p]) }) { hlaska = "\(t.nazev) teď smí schvalovat kredity." }
            await obnovPrehled()
        case .zruseno: hlaska = "Nepotvrzeno."
        case .chyba(let e): hlaska = e
        }
    }
    func zrusObnovu(_ x: Obnova) async {
        guard smiKredity, let veta = x.kPodpisu else { return }
        let g = generace
        switch await KlicSchvaleni.podepis(veta, "Zrušit předání schvalování kreditů") {
        case .podpis(let p):
            guard g == generace, obnova?.id == x.id else { hlaska = "Předání se mezitím změnilo. Podívej se na něj znovu."; return }
            if await akce({ try await posli("POST", "api/obnova/zrusit", ["podpis": p]) }) { hlaska = "Zrušeno, kredity schvaluje dál tenhle telefon." }
            await obnovPrehled()
        case .zruseno: hlaska = "Předání pořád běží, nezrušil jsi ho."
        case .chyba(let e): hlaska = e
        }
    }
    func odmitni(_ t: Telefon) async {
        if await akce({ try await posli("POST", "api/telefony/\(cast(t.id))/odmitnout") }) { hlaska = "Odmítnuto, \(t.nazev) kredity neschválí." }
        await obnovPrehled()
    }
    func zamitni(_ o: Otazka, _ poznamka: String) async {
        guard o.oKreditech, o.kPodpisu != nil else { return }
        await vyrid(o, ["text": Otazka.zamitnuti(poznamka)], "Zamítnuto, nic se neutratí.", nejiste: "Nevím, jestli zamítnutí došlo. Ověř to v okně na PC.")
    }
    private func vyrid(_ o: Otazka, _ telo: [String: Any], _ hotovo: String, nejiste: String) async {
        self.nejiste[o.id] = nil
        var uloha = UIBackgroundTaskIdentifier.invalid
        uloha = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(uloha); uloha = .invalid }
        defer { if uloha != .invalid { UIApplication.shared.endBackgroundTask(uloha) } }
        do {
            try await posli("POST", "api/otazky/\(o.id)/odpoved", telo)
            otazky.removeAll { $0.id == o.id }; hlaska = hotovo; vyrizeno[o.id] = hotovo
        }
        catch is CancellationError { hlaska = nejiste }
        catch Chyba.sit { hlaska = nejiste; self.nejiste[o.id] = nejiste }
        catch Chyba.konflikt(let t) { hlaska = (t ?? "Už odpovězeno jinde.") + ((t ?? "odpovězeno").contains("odpovězeno") ? " Jak to dopadlo, uvidíš v okně na PC." : ""); vyrizeno[o.id] = hlaska; self.nejiste[o.id] = hlaska }
        catch { hlaska = "Neprošlo. " + error.localizedDescription; self.nejiste[o.id] = hlaska }
        Task { await obnovPrehled() }
    }
    func over(_ d: Domena) async { if await akce({ try await posli("POST", "api/velin/zdravi/\(cast(d.id))/over") }) { await obnovPrehled() } }
    func ztis(_ d: Domena, _ kdy: Date?) async {
        if await akce({ try await posli("POST", "api/velin/zdravi/\(cast(d.id))/ztis", ["do": kdy.map { Cas.iso($0) as Any } ?? NSNull()]) }) { await obnovPrehled() }
    }
    func predejJarvisovi(_ d: Domena) {
        let s = d.skutecny(ted())
        _ = zarad("Koukni na oblast „\(d.nazev)“: \(s.slovo.lowercased())\(d.duvod.isEmpty ? "" : ", \(d.duvod)"). Zjisti příčinu a napiš mi, co s tím.", kontext: "jarvis")
        zalozka = .jarvis
    }
    func zastavOdpoved(_ chat: Chat) async {
        let telo = chat.kontext.hasPrefix("agent:") ? ["agent": String(chat.kontext.dropFirst(6))] : nil
        if await akce({ try await posli("POST", "api/jarvis/zastav", telo) }) { await chat.obnov() }
    }
    func stop(_ zastavit: Bool) async {
        var predano = true, spi = false
        if await akce({ let j = try await posli("POST", zastavit ? "api/stop" : "api/start", zastavit ? ["potvrzeno": true] : nil); predano = j.b("predano") ?? true; spi = j.b("pc_spi") ?? pcSpi }) {
            zastaveno = zastavit
            if !predano, !spi { hlaska = "Zapsáno, ale PC to ještě nepotvrdilo. Agenti na něm můžou chvíli běžet dál." }
            else if !predano { hlaska = zastavit ? "Zapsáno. PC spí, agenti na něm zůstanou stát i po zapnutí." : "Zapsáno. PC spí, agenti se rozjedou po zapnutí." }
            await obnovPrehled()
        }
    }
    func zmenPokyn(_ p: Pokyn, hotovo: Bool) async {
        do {
            let j = try await posli("POST", "api/pokyny/\(p.id)", ["akce": hotovo ? "hotovo" : "vratit"])
            if let n = Pokyn(j.o("pokyn")), let i = pokyny?.firstIndex(where: { $0.id == n.id }) { pokyny?[i] = n }
            hlaska = (hotovo ? "Odškrtnuto: " : "Vráceno Porrezovi: ") + (p.nazev.count > 60 ? p.nazev.prefix(60) + "…" : p.nazev)
        }
        catch is CancellationError { return }
        catch Chyba.sit { hlaska = "Nevím, jestli to došlo. Klidně to zkus znovu." }
        catch { hlaska = error.localizedDescription }
        await obnovPrehled()
    }
    func novyUkol(_ text: String, _ agent: String?, klic: String) async -> Bool {
        var t: [String: Any] = ["text": text, "klic": klic]
        if let agent { t["agent"] = agent }
        let ok = await akce { try await posli("POST", "api/ukoly", t) }
        if ok { await obnovPrehled() }
        return ok
    }
    func zmenUkol(_ u: Ukol, _ zmena: [String: Any]) async -> Bool {
        let ok = await akce { try await posli("PATCH", "api/ukoly/\(u.id)", zmena) }
        if ok { await obnovPrehled() }
        return ok
    }
    func pustUkol(_ u: Ukol) async {
        do {
            let j = try await posli("PATCH", "api/ukoly/\(u.id)", ["pustit": true]), n = j.o("ukol")
            if let z = j.s("zprava") { hlaska = z }
            else if j.b("agent_stoji") == true { hlaska = "Úkol č. \(u.id) počká, agent teď stojí." }
            else if n.s("ted") ?? "bezi" != "bezi" { hlaska = "Agent dostal zprávu, úkol zatím čeká" + ((n.s("ceka_na") ?? n.s("proc")).map { ": \($0)" } ?? ".") }
            else {
                hlaska = "Puštěno: \(u.text.count > 60 ? u.text.prefix(60) + "…" : u.text)"
                if let novy = Ukol(n) { pustene[u.id] = (novy, ted()); odlozene?.removeAll { $0.id == u.id }; if !ukoly.contains(where: { $0.id == u.id }) { ukoly.append(novy) } }
                brzy("prehled", za: 5) { [weak self] in await self?.obnovPrehled() }
                brzy("pustene", za: 11) { [weak self] in await self?.obnovPrehled() }
                return
            }
        }
        catch is CancellationError { return }
        catch Chyba.sit { hlaska = "Nevím, jestli to došlo. Klidně to zkus znovu." }
        catch { hlaska = error.localizedDescription }
        await obnovPrehled()
    }
    func ulozPush(_ n: NastaveniPush) async {
        let drive = push.data
        push.data = n
        if await !akce({ try await posli("PUT", "api/push/nastaveni", n.telo) }) { push.data = drive }
    }
    func vystup(_ id: String) async -> Vystup? {
        do {
            let x = try await nacti("api/vystupy?id=\(cast(id))", uloz: false).pole("vystupy").compactMap(Vystup.init).first { $0.id == id }
            if x == nil { hlaska = "Tahle věc už na serveru není." }
            return x
        } catch is CancellationError {} catch { hlaska = error.localizedDescription }
        return nil
    }
    func soubor(_ v: Vystup) async throws -> URL {
        guard let s = spojeni else { throw Chyba.odhlaseno }
        let cil = Uloziste.misto(v)
        if FileManager.default.fileExists(atPath: cil.path) { return cil }
        do { try await s.stahni("api/vystupy/\(cast(v.id))", do: cil) }
        catch Chyba.neumi {
            do { try await s.stahni("api/ukazky/\(cast(v.id))", do: cil) }
            catch Chyba.neumi { throw Chyba.text("Tenhle soubor už na serveru není.") }
        }
        return cil
    }
    func soubor(_ p: PrilohaZpravy) async throws -> URL {
        guard let s = spojeni else { throw Chyba.odhlaseno }
        guard let z = p.soubor else { throw Chyba.text("Tenhle soubor už na serveru není.") }
        let cil = Uloziste.misto(p)
        if !FileManager.default.fileExists(atPath: cil.path) { try await s.stahni(z, do: cil) }
        return cil
    }
    func video(_ x: Vystup) async throws -> (URL, Bool) {
        let cil = Uloziste.misto(x)
        if !FileManager.default.fileExists(atPath: cil.path), umi.contains("lehke_video"), x.md5 != nil, Sit.draha || pcSpi, let s = spojeni {
            let l = Uloziste.lehke(x)
            if FileManager.default.fileExists(atPath: l.path) { return (l, false) }
            do { try await s.stahni("api/vystupy/\(cast(x.id))/lehky", do: l); return (l, false) }
            catch is CancellationError { throw CancellationError() } catch {}
        }
        return (try await soubor(x), true)
    }
    func cast(_ t: String) -> String { t.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_"))) ?? "" }

    func pripoj(_ s: Spojeni, stejny: Bool) {
        if let stare = spojeni { Task { _ = try? await stare.volej("POST", "api/odhlaseni", [:]) } }
        var f = frontaBezJistoty()
        if !stejny { for i in f.indices where f[i].stav != .nejiste { f[i].stav = .selhalo }; for i in f.indices where f[i].pokyn != nil { f[i].text = f[i].cesta(umiPokyny: false).text; f[i].pokyn = nil } }
        var k = zapisy
        if !stejny { for i in k.indices where k[i].stav == .ceka { k[i].stav = .odmitnuto("Změna patřila k jinému serveru.") } }
        let r = stejny ? rozhodnuti : [], p = stejny ? poznamky : [:], u = stejny ? dnes : UlozeneDnes(), y = stejny ? zadosti : [], pl = stejny ? plocha : nil
        let z = stejny ? Self.odloz() : [:], h = konceptyTreninku, hk = kadr.odlozene
        vycisti(nechat: stejny ? idPoznamek : []); vrat(z); if stejny { vratKoncepty(h); kadr.vrat(hk) }; fronta = f; zapisy = k; rozhodnuti = r; poznamky = p; dnes = u; zadosti = y; plocha = pl; spojeni = s; prihlasit = false; predvyplneno = nil
        spust()
    }
    func odhlas(volat: Bool = true) {
        let s = spojeni, f = frontaBezJistoty(), k = zapisy, r = rozhodnuti, p = poznamky, u = dnes, y = zadosti, pl = plocha
        if volat, let s {
            Task { do { _ = try await s.volej("POST", "api/odhlaseni", [:]) } catch { hlaska = "V telefonu je smazáno, ale server se to nedozvěděl. Odhlas telefon i v okně Kanceláře." } }
        }
        Klicenka.smaz("token"); KlicSchvaleni.pouzij(nil)
        let z = volat ? [:] : Self.odloz(), h = konceptyTreninku, hk = kadr.odlozene
        vycisti(nechat: volat ? [] : idPoznamek); vrat(z); if !volat { vratKoncepty(h); kadr.vrat(hk) }; ukazPrihlaseni(po: 0.7)
        if !volat { fronta = f; zapisy = k; rozhodnuti = r; poznamky = p; dnes = u; zadosti = y; plocha = pl }
    }
    func ukazPrihlaseni(po: Double = 0) {
        let cekej = prihlasit ? max(po, 0.3) : po, g = generace
        guard cekej > 0 else { prihlasit = true; return }
        prihlasit = false
        Task { try? await Task.sleep(nanoseconds: UInt64(cekej * 1e9)); if g == generace { prihlasit = true } }
    }
    private func frontaBezJistoty() -> [KOdeslani] {
        fronta.map { var z = $0; if z.klic == posilaSe, !umi.contains("klic") { z.stav = .nejiste }; return z }
    }
    private var idPoznamek: Set<String> { Set((rozhodnuti.flatMap(\.poznamky) + poznamky.values.flatMap { $0 }).map(\.id)) }
    private static func odloz() -> [String: Data] { Dictionary(uniqueKeysWithValues: ["dnes-ikony", "dnes-dlazdice"].compactMap { k in Uloziste.nacti(k).map { (k, $0.data) } }) }
    private func vratKoncepty(_ h: [String: KonceptTreninku]) { guard !h.isEmpty else { return }; konceptyTreninku = h; if let d = try? JSONEncoder().encode(h) { Uloziste.uloz("hokej-koncepty", d) } }
    private func vrat(_ z: [String: Data]) {
        for (k, d) in z { Uloziste.uloz(k, d) }
    }
    private func vycisti(nechat: Set<String> = []) {
        generace += 1; spojeno = false; pracovniciZkus = nil
        zastavBeh(); Widgety.zapomen(); odesilani?.cancel(); odesilani = nil; posilaSe = nil
        MaleObrazky.smaz()
        spojeni = nil; chaty = [:]; fronta = []; zapisy = []; idZprav = [:]
        kadr.vycisti()
        Uloziste.smazVse(nechat: nechat)
        otazky = []; agenti = []; ukoly = []; odlozene = nil; pustene = [:]; selhani = 2; vyuziti = []; prubehyVse = [:]; pokyny = nil; poslaneOdpovedi = []; psatelni = []; umi = []; vOkne = 0; vOkneZname = false; smiKredity = false; cekamNaPotvrzeni = false; telefony = []; obnova = nil; umiTelefony = false; duvodOdhlaseni = nil; jarvisStav = ""; jarvisPracuje = false; zastaveno = false; zastavenoOd = nil; nejiste = [:]; vyrizeno = [:]; faceIdZmena = false; galerieUlozena = false
        odlozenaPotvrzeni = [:]; zdravi = Zdroj(); oblasti = Zdroj(); pracovnici = Zdroj(); kalendare = [:]; emaily = Zdroj(); souhrny = [:]; souhrnKdy = nil; vysledky = Zdroj(); strankyUgc = Zdroj(); krokyAgentu = Zdroj(); rutiny = Zdroj(); ucty = Zdroj(); push = Zdroj()
        spojeno = false; nacteno = false; zkuseno = false; prehledKdy = nil; pcSpi = false; chybaServeru = nil; oblastiKdy = nil
        poslednich = Zdroj(); treninky = Zdroj(); cviceni = Zdroj(); konceptyTreninku = [:]; naLede = nil; penize = Zdroj(); zavriListy += 1; zalozka = .dnes; rozhodnuti = []; poznamky = [:]; zadosti = []; predano = [:]; prepisuji = []; procCeka = nil; umiZive = false; dnes = UlozeneDnes(); plocha = nil; dnesSrovnano = false; pozdeji = []; hlasHned = false; cil = nil; hlasOtevren = false; hokejOtevren = false; koncepty = [:]; novyKoncept = nil
    }

    @ObservationIgnored private var mluvitOd = Date.distantPast
    var smiPoslouchatHned: Bool { hlasHned && Date().timeIntervalSince(mluvitOd) < 30 }
    func mluv() {
        guard spojeni != nil else { hlaska = "Nejdřív se přihlas."; return }
        guard kPotvrzeni == nil, !podepisuje else { hlaska = "Nejdřív vyřiď žádost o kredity."; return }
        hlasHned = true; mluvitOd = Date()
        guard !hlasOtevren else { return }
        zavriListy += 1; prihlasit = false; hokejOtevren = false
        func list() -> UIViewController? { UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first { $0.presentedViewController != nil } }
        let g = generace
        Task {
            if list() != nil { try? await Task.sleep(for: .milliseconds(650)) }
            if let l = list() { l.dismiss(animated: false); try? await Task.sleep(for: .milliseconds(150)) }
            if g == generace, smiPoslouchatHned, kPotvrzeni == nil { hlasOtevren = true } else { hlasHned = false }
        }
    }

    func otevri(_ u: URL) {
        guard let o = Odkaz.cti(u) else { return }
        if case .prihlas(let a, let k) = o { predvyplneno = (a, k); prihlasit = true; return }
        if case .mluvit = o { mluv(); return }
        guard spojeni != nil else { return }
        hlasOtevren = false; hokejOtevren = false; zavriListy += 1
        switch o {
        case .otazka, .video, .schvalit: zalozka = .schvalit
        case .zprava: zalozka = .jarvis
        case .vystup, .ukol, .souhrn, .penize: zalozka = .vic
        case .kalendar: zalozka = .kalendar
        default: zalozka = .dnes
        }
        let g = generace, zacatek = Date()
        Task {
            if case .zprava = o { await jarvis.obnov() }
            await obnovPrehled()
            let zbyva = 0.6 - Date().timeIntervalSince(zacatek)
            if zbyva > 0 { try? await Task.sleep(nanoseconds: UInt64(zbyva * 1_000_000_000)) }
            if g == generace, o != .schvalit, o != .kalendar { cil = o }
        }
    }
}
