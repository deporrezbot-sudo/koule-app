import SwiftUI

@MainActor
final class KadrStav: ObservableObject {
    private weak var v: Velin?
    @Published var kadr = Zdroj<[Hrac]>()
    @Published private(set) var karty: [String: KartaHrace] = [:]
    @Published private(set) var kartaChyba: [String: String] = [:]
    @Published private(set) var dochazky: [String: Dochazka] = [:]
    @Published private(set) var dochazkaChyba: [String: String] = [:]
    @Published private(set) var dochazkaKdy: [String: Date] = [:]
    @Published private(set) var fronta = FrontaDochazky()
    @Published private(set) var konceptyTestu: [String: KonceptTestu] = [:]
    @Published private(set) var navrhy: [String: NavrhDresu] = [:]
    var vybrany: String?
    @Published var pravidla = Zdroj<UlozenaPravidla>()
    @Published var testy = Zdroj<PrehledTestu>()
    private var cekani: [String: Task<Void, Never>] = [:]
    private var zapsano: [String: Int] = [:]
    private var epocha = 0

    struct UlozenaPravidla: Equatable { var pravidla: PravidlaDresu, text: String, verze: String? }

    var umiKadr: Bool { v?.umi.contains("hokej-kadr") ?? false }
    var umiDochazku: Bool { v?.umi.contains("hokej-dochazka") ?? false }
    var umiDresy: Bool { v?.umi.contains("hokej-dresy") ?? false }
    var umiTesty: Bool { v?.umi.contains("hokej-testy") ?? false }
    var spojeno: Bool { v?.spojeno ?? false }
    func ted() -> Date { v?.ted() ?? Date() }

    func pripoj(_ v: Velin) {
        self.v = v
        nactiZTelefonu()
        poSpojeni()
    }
    func poSpojeni() { for k in fronta.kOdeslani { naplanuj(k, hned: true) } }

    struct Odlozene { var fronta: FrontaDochazky, koncepty: [String: KonceptTestu], navrhy: [String: NavrhDresu] }
    var odlozene: Odlozene { Odlozene(fronta: fronta.odlozena, koncepty: konceptyTestu, navrhy: navrhy) }
    func vycisti() {
        epocha += 1
        for t in cekani.values { t.cancel() }
        cekani = [:]; zapsano = [:]
        kadr = Zdroj(); karty = [:]; kartaChyba = [:]; dochazky = [:]; dochazkaChyba = [:]; dochazkaKdy = [:]
        fronta = FrontaDochazky(); konceptyTestu = [:]; navrhy = [:]; pravidla = Zdroj(); testy = Zdroj()
    }
    func vrat(_ o: Odlozene) {
        fronta = o.fronta; konceptyTestu = o.koncepty; navrhy = o.navrhy
        ulozFrontu(); ulozKoncepty(); ulozNavrhy()
    }

    var hraci: [Hrac] { kadr.data ?? [] }
    func hrac(_ id: String) -> Hrac? { hraci.first { $0.id == id } }
    func jmeno(_ id: String) -> String { hrac(id)?.kratce ?? "Hráč" }

    func obnovKadr() async {
        guard let v else { return }
        do {
            let j = try await v.nacti("api/velin/hokej/kadr", klic: "hokej-kadr")
            kadr = Zdroj(data: j.pole("hraci").compactMap(Hrac.init), kdy: j.cas("data_z") ?? ted())
        } catch is CancellationError { return }
        catch Chyba.neumi { kadr = Zdroj(data: kadr.data, kdy: kadr.kdy, neumi: kadr.data == nil) }
        catch { kadr.chyba = error.localizedDescription }
    }
    func uloz(_ puvodni: Hrac?, _ novy: Hrac) async throws -> Hrac {
        guard let v else { throw Chyba.odhlaseno }
        let j = try await v.posli("PUT", "api/velin/hokej/hrac", Kadr.zmeny(puvodni, novy))
        guard let h = Hrac(j) else { throw Chyba.text("Server vrátil něco nečitelného. Načti kádr znovu.") }
        var x = hraci
        if let i = x.firstIndex(where: { $0.id == h.id }) { x[i] = h } else { x.append(h) }
        kadr.data = x
        if let d = try? JSONSerialization.data(withJSONObject: ["hraci": x.map(Self.zpet), "data_z": Cas.iso(ted())]) { Uloziste.uloz("hokej-kadr", d) }
        karty[h.id] = nil
        return h
    }
    private static func zpet(_ h: Hrac) -> [String: Any] {
        ["id": h.id, "jmeno": h.jmeno, "kratce": h.kratce, "post": h.post?.rawValue ?? NSNull(), "skupina": h.skupina?.rawValue ?? NSNull(), "cislo": h.cislo ?? NSNull(), "vek": h.vek ?? NSNull(),
         "trenuje": h.trenuje, "aktivni": h.aktivni, "ma_testy": h.maTesty, "verze": h.verze ?? NSNull()]
    }
    func karta(_ id: String) -> KartaHrace? { karty[id] }
    func chybaKarty(_ id: String) -> String? { kartaChyba[id] }
    func nactiKartu(_ id: String) async {
        guard let v else { return }
        do {
            let j = try await v.nacti("api/velin/hokej/hrac/" + (id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? id), klic: "hokej-hrac-" + id)
            karty[id] = KartaHrace(j); kartaChyba[id] = nil
        } catch is CancellationError { return }
        catch {
            if karty[id] == nil, let u = Uloziste.nacti("hokej-hrac-" + id) { karty[id] = KartaHrace(J(data: u.data)) }
            kartaChyba[id] = error.localizedDescription
        }
    }

    func klic(_ t: Trenink) -> String { Dochazka.klic(t.datum, t.druh.rawValue) }
    func dochazka(_ t: Trenink) -> Dochazka {
        let k = klic(t)
        return (dochazky[k] ?? Dochazka(datum: t.datum, druh: t.druh.rawValue)).s(fronta.zmeny[k])
    }
    func stavNacteni(_ t: Trenink) -> StavNacteni { .zjisti(maKopii: dochazky[klic(t)] != nil, chyba: dochazkaChyba[klic(t)] != nil) }
    func cekaNaOdeslani(_ t: Trenink) -> Int { fronta.zmeny[klic(t)].map { $0.stavy.count + $0.dresy.count + ($0.petky == nil ? 0 : 1) + ($0.uzavreno == nil ? 0 : 1) } ?? 0 }
    func chybaDochazky(_ t: Trenink) -> String? { dochazkaChyba[klic(t)] }
    func chybaOdeslani(_ t: Trenink) -> ChybaOdeslani? { fronta.chyby[klic(t)] }
    func kdyDochazka(_ t: Trenink) -> Date? { dochazkaKdy[klic(t)] }

    func nactiDochazku(_ t: Trenink) async {
        guard let v else { return }
        let k = klic(t), e = epocha
        if dochazky[k] == nil, let u = Uloziste.nacti("hokej-dochazka-" + k), let d = Dochazka(J(data: u.data)) { dochazky[k] = d; dochazkaKdy[k] = u.kdy }
        let pred = zapsano[k]
        do {
            let j = try await v.nacti("api/velin/hokej/dochazka?datum=\(t.datum)&druh=\(t.druh.rawValue)", uloz: false)
            guard e == epocha, pred == zapsano[k] else { return }
            if let d = Dochazka(j) { prijmi(d, j, k); dochazkaChyba[k] = nil }
        } catch is CancellationError { return }
        catch { guard e == epocha else { return }; dochazkaChyba[k] = error.localizedDescription }
        if fronta.kOdeslani.contains(k) { naplanuj(k, hned: true) }
    }
    private func prijmi(_ d: Dochazka, _ j: J, _ k: String) {
        dochazky[k] = d; dochazkaKdy[k] = j.cas("data_z") ?? ted()
        if let data = try? JSONSerialization.data(withJSONObject: j.d) { Uloziste.uloz("hokej-dochazka-" + k, data) }
    }
    func nastav(_ s: StavDochazky?, _ hracId: String, _ t: Trenink) { zmen(t) { $0.stavy[hracId] = .some(s) } }
    func nastavVsem(_ s: StavDochazky?, _ ids: [String], _ t: Trenink) { zmen(t) { z in for i in ids { z.stavy[i] = .some(s) } } }
    func ulozSestavu(_ dresy: [String: String], _ petky: [Petka], _ t: Trenink) {
        let puvodni = dochazka(t).dresy
        zmen(t) { z in
            for (h, b) in dresy where puvodni[h] != b { z.dresy[h] = .some(b) }
            for h in puvodni.keys where dresy[h] == nil { z.dresy[h] = .some(nil) }
            z.petky = petky
        }
    }
    func uzavri(_ t: Trenink) { zmen(t) { $0.uzavreno = true } }
    private func zmen(_ t: Trenink, _ f: (inout ZmenyDochazky) -> Void) {
        let k = klic(t)
        fronta.zmen(k, vychozi: ZmenyDochazky(datum: t.datum, druh: t.druh.rawValue, od: t.cislo == nil ? t.od.map(Cas.iso) : nil, do: t.cislo == nil ? t.do.map(Cas.iso) : nil), f)
        ulozFrontu()
        naplanuj(k, hned: false)
    }
    private func naplanuj(_ k: String, hned: Bool, za: UInt64 = 2) {
        cekani[k]?.cancel()
        cekani[k] = Task { [weak self] in
            if !hned { do { try await Task.sleep(nanoseconds: za * 1_000_000_000) } catch { return } }
            guard !Task.isCancelled else { return }
            Task { [weak self] in await self?.odesli(k) }
        }
    }
    func zkusOdeslat(_ t: Trenink) { naplanuj(klic(t), hned: true) }
    func zahod(_ t: Trenink) {
        fronta.zahod(klic(t)); ulozFrontu()
        Task { await nactiDochazku(t) }
    }
    private func odesli(_ k: String) async {
        guard let v, v.spojeni != nil, let z = fronta.zacni(k) else { return }
        let e = epocha
        do {
            let j = try await v.posli("PUT", "api/velin/hokej/dochazka", z.telo)
            guard e == epocha else { return }
            zapsano[k, default: 0] += 1
            if let d = Dochazka(j) { prijmi(d, j, k) }
            let dalsi = fronta.uspech(k, z)
            ulozFrontu()
            if dalsi { naplanuj(k, hned: false) }
            await v.obnovTreninky()
        } catch is CancellationError { if e == epocha { fronta.pust(k) } }
        catch {
            guard e == epocha else { return }
            let trvala = (error as? Chyba)?.trvala ?? false
            fronta.neuspech(k, ChybaOdeslani(text: error.localizedDescription, trvala: trvala))
            if !trvala { naplanuj(k, hned: false, za: 30) }
        }
    }
    private func ulozFrontu() { if let d = try? JSONEncoder().encode(fronta.zmeny) { Uloziste.uloz("hokej-dochazka-fronta", d) } }
    func navrh(_ t: Trenink) -> NavrhDresu? { navrhy[klic(t)] }
    func odloz(_ n: NavrhDresu?, _ t: Trenink) {
        navrhy[klic(t)] = n
        navrhy = NavrhDresu.uklid(navrhy, od: String(Cas.iso(ted().addingTimeInterval(-7 * 86400)).prefix(10)))
        ulozNavrhy()
    }
    private func ulozNavrhy() { if let d = try? JSONEncoder().encode(navrhy) { Uloziste.uloz("hokej-dresy-navrhy", d) } }
    func uloz(_ k: KonceptTestu) {
        let novy = k.prazdny ? nil : k
        guard konceptyTestu[k.klic] != novy else { return }
        konceptyTestu[k.klic] = novy
        ulozKoncepty()
    }
    func zahodKoncept(_ klic: String) { konceptyTestu[klic] = nil; ulozKoncepty() }
    private func ulozKoncepty() { if let d = try? JSONEncoder().encode(konceptyTestu) { Uloziste.uloz("hokej-testy-koncept", d) } }
    private func nactiZTelefonu() {
        if let u = Uloziste.nacti("hokej-dochazka-fronta"), let f = try? JSONDecoder().decode([String: ZmenyDochazky].self, from: u.data) { fronta = FrontaDochazky(f) }
        if let u = Uloziste.nacti("hokej-testy-koncept"), let f = try? JSONDecoder().decode([String: KonceptTestu].self, from: u.data) { konceptyTestu = f }
        if let u = Uloziste.nacti("hokej-dresy-navrhy"), let f = try? JSONDecoder().decode([String: NavrhDresu].self, from: u.data) { navrhy = f }
        if kadr.data == nil, let u = Uloziste.nacti("hokej-kadr") { let j = J(data: u.data); kadr = Zdroj(data: j.pole("hraci").compactMap(Hrac.init), kdy: j.cas("data_z") ?? u.kdy) }
        if pravidla.data == nil, let u = Uloziste.nacti("hokej-pravidla") { let j = J(data: u.data); pravidla = Zdroj(data: UlozenaPravidla(pravidla: PravidlaDresu(j.o("pravidla")), text: j.s("text") ?? "", verze: j.s("verze")), kdy: u.kdy) }
        if testy.data == nil, let u = Uloziste.nacti("hokej-testy") { testy = Zdroj(data: PrehledTestu(J(data: u.data)), kdy: u.kdy) }
    }
    func minuleDresy(_ t: Trenink) -> [String: String]? {
        dochazky.values.filter { $0.datum < t.datum && !$0.dresy.isEmpty }.max { $0.datum < $1.datum }?.dresy
    }

    func obnovPravidla() async {
        guard let v else { return }
        do {
            let j = try await v.nacti("api/velin/hokej/pravidla", klic: "hokej-pravidla")
            pravidla = Zdroj(data: UlozenaPravidla(pravidla: PravidlaDresu(j.o("pravidla")), text: j.s("text") ?? "", verze: j.s("verze")), kdy: ted())
        } catch is CancellationError { return }
        catch Chyba.neumi { pravidla.neumi = pravidla.data == nil }
        catch { pravidla.chyba = error.localizedDescription }
    }
    func rozeber(_ text: String) async throws -> RozborPravidel {
        guard let v else { throw Chyba.odhlaseno }
        return RozborPravidel(try await v.posli("POST", "api/velin/hokej/pravidla", ["text": String(text.prefix(1500))]))
    }
    func ulozPravidla(_ p: PravidlaDresu, text: String) async throws {
        guard let v else { throw Chyba.odhlaseno }
        let j = try await v.posli("PUT", "api/velin/hokej/pravidla", ["verze": pravidla.data?.verze ?? NSNull(), "pravidla": p.telo, "text": text])
        let u = UlozenaPravidla(pravidla: j.ma("pravidla") ? PravidlaDresu(j.o("pravidla")) : p, text: j.s("text") ?? text, verze: j.s("verze"))
        pravidla = Zdroj(data: u, kdy: ted())
        if let d = try? JSONSerialization.data(withJSONObject: ["pravidla": u.pravidla.telo, "text": u.text, "verze": u.verze ?? NSNull()]) { Uloziste.uloz("hokej-pravidla", d) }
    }
    func rozdel(_ zpusob: Rozdeleni.Zpusob, _ t: Trenink, barvy: [String]) async -> (vysledek: Rozdeleni.Vysledek, zTelefonu: Bool) {
        let pritomni = dochazka(t).pritomni(hraci)
        if let v, umiDresy, spojeno {
            do {
                let dotaz = Task { try await v.posli("POST", "api/velin/hokej/rozdel", ["zpusob": zpusob.rawValue, "pritomni": pritomni.map(\.id), "barvy": barvy, "datum": t.datum]) }
                let strop = Task { try? await Task.sleep(for: .seconds(4)); if !Task.isCancelled { dotaz.cancel() } }
                defer { strop.cancel() }
                let j = try await dotaz.value
                let dresy = j.o("dresy").d.compactMapValues { ($0 as? String).map(BarvaDresu.normalni) }
                let upoz = j.pole("upozorneni").compactMap { $0.s("text") }
                return (Rozdeleni.Vysledek(dresy: dresy, petky: j.pole("petky").map(Petka.init).map { var p = $0; p.barva = p.barva.map(BarvaDresu.normalni); return p }, upozorneni: upoz.isEmpty ? Rozdeleni.upozorneni(dresy, pritomni, barvy) : upoz), false)
            } catch {}
        }
        var g = SystemRandomNumberGenerator()
        return (Rozdeleni.vse(zpusob, pritomni: pritomni, barvy: barvy, pravidla: pravidla.data?.pravidla, minule: minuleDresy(t), nahoda: &g), true)
    }

    var dnesniDochazka: Dochazka? { let dnes = String(Cas.iso(ted()).prefix(10)), d = dochazky.values.filter { $0.datum == dnes }; return (d.first { $0.klic == vybrany } ?? d.max { $0.stavy.count < $1.stavy.count }).map { $0.s(fronta.zmeny[$0.klic]) } }

    func obnovTesty() async {
        guard let v else { return }
        do {
            let j = try await v.nacti("api/velin/hokej/testy", klic: "hokej-testy")
            testy = Zdroj(data: PrehledTestu(j), kdy: j.cas("data_z") ?? ted())
        } catch is CancellationError { return }
        catch Chyba.neumi { testy.neumi = testy.data == nil }
        catch { testy.chyba = error.localizedDescription }
    }
    func ulozTest(datum: String, nazev: String, jednotka: String?, vysledky: [String: Double?]) async throws {
        guard let v else { throw Chyba.odhlaseno }
        var t: [String: Any] = ["datum": datum, "nazev": nazev, "vysledky": vysledky.mapValues { $0.map { $0 as Any } ?? NSNull() }]
        if let jednotka, !jednotka.isEmpty { t["jednotka"] = jednotka }
        _ = try await v.posli("PUT", "api/velin/hokej/testy", t)
        await obnovTesty()
        karty = [:]
    }
}
