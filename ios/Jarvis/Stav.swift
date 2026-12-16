import SwiftUI

enum Faze: Equatable { case klid, posloucha, premysli, mluvi, chyba }

@MainActor
final class Stav: ObservableObject {
    @Published var faze: Faze = .klid { didSet { obarvi() } }
    @Published var prepis = ""
    @Published var odpoved = ""
    @Published var chyba = ""
    @Published var otazky: [Otazka] = [] { didSet { obarvi() } }
    @Published var prihlasit = false
    @Published var ukazky: [UkazkaSouboru] = []

    let koule = KouleOvladac()
    private var dotaz: Task<Void, Never>?
    let hlas = Hlas()
    var api: KancelarApi

    init(api: KancelarApi) {
        self.api = api
        hlas.naPrepis = { [weak self] t in self?.prepis = t }
        hlas.naHlasitost = { [weak self] v in self?.koule.hlasitost(v) }
        hlas.naKonecPoslechu = { [weak self] t in self?.poslechHotov(t) }
        hlas.naKonecMluveni = { [weak self] in if self?.faze == .mluvi { self?.faze = .klid } }
        obarvi()
    }

    func obarvi() {
        switch faze {
        case .klid where !otazky.isEmpty: koule.nastav("#ffb547", 0.5)
        case .klid:
            switch api.jarvisStav {
            case "pracuje": koule.nastav("#e0141e", 0.85)
            case "potrebuje_te": koule.nastav("#ffb547", 0.5)
            case "stoji": koule.nastav("#b46bff", 0.3)
            case "zastaven": koule.nastav("#3b5866", 0)
            default: koule.nastav("#9e1b22", 0.15)
            }
        case .posloucha: koule.nastav("#ff3d5a", 0.5)
        case .premysli: koule.nastav("#e0141e", 0.85, rychle: true)
        case .mluvi: koule.nastav("#ff5a36", 0.65)
        case .chyba: koule.nastav("#b46bff", 0.3)
        }
    }

    func klepnuti() {
        switch faze {
        case .posloucha: hlas.skonci()
        case .mluvi: hlas.zastavMluveni(); faze = .klid
        case .premysli: dotaz?.cancel(); dotaz = nil; faze = .klid
        case .klid, .chyba: Task { await poslouchej() }
        }
    }

    func poslouchej() async {
        chyba = ""
        guard await Hlas.povoleni() else { ukazChybu("Povol mikrofon a rozpoznávání řeči v Nastavení."); return }
        do {
            prepis = ""
            try hlas.poslouchej()
            faze = .posloucha
        } catch { ukazChybu(error.localizedDescription) }
    }

    private func poslechHotov(_ text: String) {
        guard !text.isEmpty else { faze = .klid; return }
        dotaz = Task { await posli(text) }
    }

    func posli(_ text: String) async {
        prepis = text
        odpoved = ""
        faze = .premysli
        let a = api
        do {
            let o = try await a.zeptejSe(text)
            guard !Task.isCancelled else { return }
            odpoved = o
            if hlas.nahlas && !Hlas.bezZnacek(o).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                faze = .mluvi
                hlas.rekni(o)
            } else { faze = .klid }
        } catch is CancellationError { return }
        catch { if !Task.isCancelled { zpracuj(error, a) } }
        await obnovOtazky()
    }

    func obnovOtazky() async {
        let a = api
        do {
            let o = try await a.otazky()
            let u = try? await a.ukazky()
            guard a === api else { return }
            otazky = o; obarvi()
            if let u { ukazky = Array(u.suffix(5).reversed()) }
        }
        catch {
            if case TailnetApi.Chyba.odhlaseno? = error as? TailnetApi.Chyba, a === api { odhlas() }
        }
    }

    func hlidej() async {
        while !Task.isCancelled {
            await obnovOtazky()
            try? await Task.sleep(nanoseconds: 20_000_000_000)
        }
    }

    func odpovez(_ o: Otazka, _ volba: String) {
        Task {
            let a = api
            do { try await a.odpovez(o, volba); otazky.removeAll { $0.id == o.id } }
            catch { zpracuj(error, a) }
        }
    }

    private func zpracuj(_ e: Error, _ a: KancelarApi) {
        if case TailnetApi.Chyba.odhlaseno? = e as? TailnetApi.Chyba {
            if a === api { odhlas() }
            return
        }
        ukazChybu(e.localizedDescription)
    }

    func pripoj(_ a: KancelarApi) {
        dotaz?.cancel(); dotaz = nil
        let stare = api
        if stare is TailnetApi { Task { await stare.odhlas() } }
        api = a; prihlasit = false; chyba = ""; faze = .klid
        Task { await obnovOtazky() }
    }

    func odhlas() {
        let stare = api
        dotaz?.cancel(); dotaz = nil
        if faze != .klid { faze = .klid }
        Task { await stare.odhlas() }
        Klicenka.smaz("token")
        let tmp = FileManager.default.temporaryDirectory
        for f in (try? FileManager.default.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil)) ?? [] where f.lastPathComponent.hasPrefix("ukazka-") {
            try? FileManager.default.removeItem(at: f)
        }
        api = NepripojenoApi()
        otazky = []; ukazky = []
        prihlasit = true
    }

    private func ukazChybu(_ t: String) {
        chyba = t; faze = .chyba
    }
}
