import SwiftUI

struct Zdroj<T> {
    var data: T?
    var kdy: Date?
    var neumi = false
    var chyba: String?
}

enum Zalozka: Hashable { case prehled, chat, oblasti, prace, nastaveni }

@MainActor
final class Velin: ObservableObject {
    @Published var zdravi = Zdroj<Zdravi>()
    @Published var spojeno = false
    @Published var nacteno = false
    @Published var zkuseno = false
    @Published var otazky: [Otazka] = []
    @Published var agenti: [Agent] = []
    @Published var ukoly: [Ukol] = []
    @Published var psatelni: Set<String> = []
    @Published var umi: Set<String> = []
    @Published var jarvisStav = ""
    @Published var jarvisPracuje = false
    @Published var zastaveno = false
    @Published var vOkne = 0
    @Published var oblasti = Zdroj<[Oblast]>()
    @Published var pracovnici = Zdroj<[Pracovnik]>()
    @Published var kalendar = Zdroj<[Udalost]>()
    @Published var emaily = Zdroj<[CekajiciEmail]>()
    @Published var rutiny = Zdroj<[Rutina]>()
    @Published var ucty = Zdroj<[Ucet]>()
    @Published var push = Zdroj<NastaveniPush>()
    @Published var zalozka: Zalozka = .prehled
    @Published var prihlasit = false
    @Published var predvyplneno: (adresa: String, kod: String)?
    @Published var hlaska: String?
    @Published var cil: Odkaz?
    @Published var hlasOtevren = false
    @Published var fronta: [KOdeslani] = [] { didSet { if fronta != oldValue { ulozFrontu() } } }

    private(set) var spojeni: Spojeni?
    private(set) var generace = 0
    private var chaty: [String: Chat] = [:]
    private var odesilani: Task<Void, Never>?
    private var beh: Task<Void, Never>?
    let ted: () -> Date

    init(spojeni: Spojeni?, ted: @escaping () -> Date = { Date() }) {
        self.spojeni = spojeni
        self.ted = ted
        prihlasit = spojeni == nil
        if spojeni != nil { zUloziste() }
    }

    var jarvis: Chat { chat("jarvis") }
    func chat(_ kontext: String) -> Chat {
        if let c = chaty[kontext] { return c }
        let c = Chat(kontext, self); chaty[kontext] = c
        return c
    }
    var souhrn: Souhrn { .spocitej(zdravi.data ?? Zdravi(), spojeno: spojeno, ted: ted()) }
    var ulozeno: Bool { !spojeno && nacteno }

    func nacti(_ cesta: String, uloz: Bool = true) async throws -> J {
        guard let s = spojeni else { throw Chyba.odhlaseno }
        let g = generace
        do {
            let d = try await s.volej("GET", cesta, nil)
            guard g == generace else { throw CancellationError() }
            if uloz { Uloziste.uloz(cesta, d) }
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
        if case Chyba.odhlaseno? = e as? Chyba { odhlas(volat: false); hlaska = Chyba.odhlaseno.errorDescription }
    }

    private func napln<T>(_ kam: ReferenceWritableKeyPath<Velin, Zdroj<T>>, _ cesta: String, _ cti: (J) -> T) async {
        do {
            let j = try await nacti(cesta)
            self[keyPath: kam] = Zdroj(data: cti(j), kdy: ted())
        } catch is CancellationError { return }
        catch Chyba.neumi { self[keyPath: kam] = Zdroj(neumi: true) }
        catch { self[keyPath: kam].chyba = error.localizedDescription }
    }

    func obnovPrehled() async {
        do {
            let j = try await nacti("api/prehled")
            prevezmi(j); spojeno = true; nacteno = true; zkuseno = true
        } catch is CancellationError { return }
        catch { spojeno = false; zkuseno = true; return }
        await napln(\.zdravi, "api/velin/zdravi", Zdravi.init)
    }
    private func prevezmi(_ j: J) {
        otazky = j.pole("otazky").compactMap(Otazka.init)
        agenti = j.pole("agenti").compactMap(Agent.init).sorted { ($0.poradi, $0.jmeno) < ($1.poradi, $1.jmeno) }
        psatelni = Set(j.pole("agenti").filter { $0.b("psat") ?? false }.compactMap { $0.s("jmeno") })
        ukoly = j.pole("ukoly").compactMap(Ukol.init)
        umi = Set(j.texty("umi"))
        jarvisStav = j.o("jarvis").s("stav") ?? ""
        jarvisPracuje = j.o("jarvis").b("pracuje") ?? false
        zastaveno = j.b("zastaveno") ?? false
        vOkne = j.i("v_okne") ?? 0
    }
    func obnovOblasti() async { await napln(\.oblasti, "api/oblasti") { $0.pole("oblasti").compactMap(Oblast.init).sorted { ($0.poradi, $0.nazev) < ($1.poradi, $1.nazev) } } }
    func obnovPracovniky() async { await napln(\.pracovnici, "api/velin/pracovnici") { $0.pole("pracovnici").compactMap(Pracovnik.init) } }
    func obnovKalendar() async {
        let od = Cas.kalendar.startOfDay(for: ted()), d = od.addingTimeInterval(8 * 86400)
        func den(_ x: Date) -> String { String(Cas.iso(x).prefix(10)) }
        await napln(\.kalendar, "api/velin/kalendar?od=\(den(od))&do=\(den(d))") { $0.pole("udalosti").compactMap(Udalost.init).sorted { $0.od < $1.od } }
    }
    func obnovEmaily() async { await napln(\.emaily, "api/velin/email") { $0.pole("emaily").compactMap(CekajiciEmail.init).sorted { ($0.cekaOd ?? .distantFuture) < ($1.cekaOd ?? .distantFuture) } } }
    func obnovRutiny() async { await napln(\.rutiny, "api/velin/rutiny") { $0.pole("rutiny").compactMap(Rutina.init) } }
    func obnovUcty() async { await napln(\.ucty, "api/velin/ucty") { Ucet.serad($0.pole("ucty").compactMap(Ucet.init)) } }
    func obnovPush() async { await napln(\.push, "api/push/nastaveni", NastaveniPush.init) }

    private func zUloziste() {
        if let u = Uloziste.nacti("api/prehled") { prevezmi(J(data: u.data)); umi = []; nacteno = true }
        if let u = Uloziste.nacti("api/velin/zdravi") { zdravi = Zdroj(data: Zdravi(J(data: u.data)), kdy: u.kdy) }
        if let u = Uloziste.nacti("api/oblasti") { oblasti = Zdroj(data: J(data: u.data).pole("oblasti").compactMap(Oblast.init), kdy: u.kdy) }
        if let u = Uloziste.nacti("api/velin/ucty") { ucty = Zdroj(data: Ucet.serad(J(data: u.data).pole("ucty").compactMap(Ucet.init)), kdy: u.kdy) }
        if let u = Uloziste.nacti("fronta"), var f = try? JSONDecoder().decode([KOdeslani].self, from: u.data) {
            let znaKlic = Uloziste.nacti("api/prehled").map { J(data: $0.data).texty("umi").contains("klic") } ?? false
            if !znaKlic { for i in f.indices where f[i].stav == .ceka && f[i].pokusu > 0 { f[i].stav = .nejiste } }
            fronta = f
        }
    }
    private func ulozFrontu() { if let d = try? JSONEncoder().encode(fronta) { Uloziste.uloz("fronta", d) } }

    func spust() {
        guard beh == nil, spojeni != nil else { return }
        Uloziste.uklid()
        beh = Task { [weak self] in
            await withTaskGroup(of: Void.self) { g in
                g.addTask { [weak self] in
                    while !Task.isCancelled {
                        await self?.obnovPrehled()
                        await self?.odesli()
                        try? await Task.sleep(nanoseconds: 15_000_000_000)
                    }
                }
                g.addTask { [weak self] in await self?.poslouchejZive() }
            }
        }
    }
    func zastavBeh() { beh?.cancel(); beh = nil }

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
    private var ceka: Set<String> = []
    private func brzy(_ co: String, _ prace: @escaping @MainActor () async -> Void) {
        guard ceka.insert(co).inserted else { return }
        Task { try? await Task.sleep(nanoseconds: 400_000_000); ceka.remove(co); await prace() }
    }
    private func ramec(_ j: J) {
        let kontext = j.s("agent").map { "agent:" + $0 } ?? j.s("oblast").map { "oblast:" + $0 } ?? "jarvis"
        switch j.s("typ") {
        case "text": chaty[kontext]?.kus(j)
        case "odpoved_hotova": chaty[kontext]?.hotovo(j); brzy("chat:" + kontext) { [weak self] in await self?.chaty[kontext]?.obnov() }
        case "zprava":
            for (k, c) in chaty { brzy("chat:" + k) { await c.obnov() } }
            brzy("oblasti") { [weak self] in await self?.obnovOblasti() }
        case "zdravi", "otazky", "agent", "ukoly", "prehled", "v_okne": brzy("prehled") { [weak self] in await self?.obnovPrehled() }
        case "oblast", "vystup", "ukazka": brzy("oblasti") { [weak self] in await self?.obnovOblasti() }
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
        fronta[i] = Rozhovor.znovu(fronta[i], klic: UUID().uuidString.lowercased())
        Task { await odesli() }
    }
    func zahod(_ klic: String) { fronta.removeAll { $0.klic == klic } }

    func odesli() async {
        if let o = odesilani { await o.value; return }
        let t = Task { await odesliVse() }
        odesilani = t
        await t.value
        odesilani = nil
    }
    private func odesliVse() async {
        let znaKlic = umi.contains("klic")
        while let z = fronta.first(where: { $0.stav == .ceka && ($0.kontext == "jarvis" || umi.contains("agent")) }) {
            var telo: [String: Any] = ["text": z.text, "klic": z.klic]
            if z.kontext.hasPrefix("oblast:") { telo["oblast"] = String(z.kontext.dropFirst(7)) }
            if z.kontext.hasPrefix("agent:") { telo["agent"] = String(z.kontext.dropFirst(6)) }
            if !z.prilohy.isEmpty { telo["prilohy"] = z.prilohy }
            if let n = z.nahrazuje { telo["nahrazuje"] = n }
            if let i = fronta.firstIndex(where: { $0.klic == z.klic }) { fronta[i].pokusu += 1 }
            let v: Rozhovor.Vysledek
            do {
                let j = try await posli("POST", "api/jarvis/zprava", telo)
                v = .prijato(j.s("id") ?? "")
            } catch is CancellationError { return }
            catch Chyba.neodeslo, Chyba.klid { v = .neodeslo }
            catch Chyba.sit { v = .sit }
            catch Chyba.odhlaseno { return }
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
        let ok = await akce {
            do { try await posli("POST", "api/otazky/\(o.id)/odpoved", ["text": text]) }
            catch Chyba.konflikt(let t) { hlaska = t ?? "Už odpovězeno jinde." }
        }
        if ok { otazky.removeAll { $0.id == o.id } }
    }
    func over(_ d: Domena) async { if await akce({ try await posli("POST", "api/velin/zdravi/\(cast(d.id))/over") }) { await obnovPrehled() } }
    func ztis(_ d: Domena, _ kdy: Date?) async {
        if await akce({ try await posli("POST", "api/velin/zdravi/\(cast(d.id))/ztis", ["do": kdy.map { Cas.iso($0) as Any } ?? NSNull()]) }) { await obnovPrehled() }
    }
    func predejJarvisovi(_ d: Domena) {
        let s = d.skutecny(ted())
        _ = zarad("Koukni na oblast „\(d.nazev)“: \(s.slovo.lowercased())\(d.duvod.isEmpty ? "" : ", \(d.duvod)"). Zjisti příčinu a napiš mi, co s tím.", kontext: "jarvis")
        zalozka = .chat
    }
    func zastavJarvise() async { if await akce({ try await posli("POST", "api/jarvis/zastav") }) { await jarvis.obnov() } }
    func stop(_ zastavit: Bool) async {
        if await akce({ try await posli("POST", zastavit ? "api/stop" : "api/start", zastavit ? ["potvrzeno": true] : nil) }) { zastaveno = zastavit; await obnovPrehled() }
    }
    func novyUkol(_ text: String, _ agent: String?) async -> Bool {
        var t: [String: Any] = ["text": text, "klic": UUID().uuidString.lowercased()]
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
    func ulozPush(_ n: NastaveniPush) async {
        let drive = push.data
        push.data = n
        if await !akce({ try await posli("PUT", "api/push/nastaveni", n.telo) }) { push.data = drive }
    }
    func soubor(_ v: Vystup) async throws -> URL {
        guard let s = spojeni else { throw Chyba.odhlaseno }
        let cil = Uloziste.misto(v)
        if FileManager.default.fileExists(atPath: cil.path) { return cil }
        do { try await s.stahni("api/vystupy/\(cast(v.id))", do: cil) }
        catch Chyba.neumi { try await s.stahni("api/ukazky/\(cast(v.id))", do: cil) }
        return cil
    }
    func cast(_ t: String) -> String { t.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_"))) ?? "" }

    func pripoj(_ s: Spojeni) {
        vycisti(); spojeni = s; prihlasit = false; predvyplneno = nil
        spust()
    }
    func odhlas(volat: Bool = true) {
        let s = spojeni
        if volat, let s { Task { _ = try? await s.volej("POST", "api/odhlaseni", [:]) } }
        Klicenka.smaz("token")
        vycisti(); prihlasit = true
    }
    private func vycisti() {
        generace += 1
        zastavBeh(); odesilani?.cancel(); odesilani = nil
        spojeni = nil; chaty = [:]; fronta = []
        Uloziste.smazVse()
        otazky = []; agenti = []; ukoly = []; psatelni = []; umi = []; vOkne = 0; jarvisStav = ""; jarvisPracuje = false; zastaveno = false
        zdravi = Zdroj(); oblasti = Zdroj(); pracovnici = Zdroj(); kalendar = Zdroj(); emaily = Zdroj(); rutiny = Zdroj(); ucty = Zdroj(); push = Zdroj()
        spojeno = false; nacteno = false; zkuseno = false; zalozka = .prehled; cil = nil; hlasOtevren = false
    }

    func otevri(_ u: URL) {
        guard let o = Odkaz.cti(u) else { return }
        if case .prihlas(let a, let k) = o { predvyplneno = (a, k); prihlasit = true; return }
        guard spojeni != nil else { return }
        hlasOtevren = false
        switch o {
        case .otazka, .ukol: zalozka = .prace
        case .zprava: zalozka = .chat
        case .vystup: zalozka = .oblasti
        default: zalozka = .prehled
        }
        cil = o
    }
}
