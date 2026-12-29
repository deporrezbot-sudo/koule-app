import SwiftUI

enum Faze: Equatable { case klid, posloucha, premysli, mluvi, chyba }

@MainActor
final class HlasovyRezim: ObservableObject {
    @Published var faze: Faze = .klid { didSet { obarvi() } }
    @Published var prepis = ""
    @Published var odpoved = ""
    @Published var chyba = ""
    @Published var bezSpojeni = false
    let koule = KouleOvladac()
    let hlas = Hlas()
    private var cekani: Task<Void, Never>?
    private weak var velin: Velin?

    init(_ velin: Velin) {
        self.velin = velin
        hlas.naPrepis = { [weak self] t in self?.prepis = t }
        hlas.naHlasitost = { [weak self] v in self?.koule.hlasitost(v) }
        hlas.naKonecPoslechu = { [weak self] t in self?.doposlouchano(t) }
        hlas.naKonecMluveni = { [weak self] in if self?.faze == .mluvi { self?.faze = .klid } }
        obarvi()
    }

    func obarvi() {
        switch faze {
        case .klid where velin?.otazky.isEmpty == false: koule.nastav("#ffb547", 0.5)
        case .klid:
            switch velin?.jarvisStav {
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
        case .premysli: cekani?.cancel(); faze = .klid
        case .klid, .chyba: Task { await poslouchej() }
        }
    }
    private func poslouchej() async {
        chyba = ""; odpoved = ""; prepis = ""
        guard await Hlas.povoleni() else { selhalo("Povol mikrofon a rozpoznávání řeči v Nastavení iPhonu."); return }
        do { try hlas.poslouchej(); faze = .posloucha } catch { selhalo(error.localizedDescription) }
    }
    private func selhalo(_ t: String) { chyba = t; faze = .chyba }

    private func doposlouchano(_ t: String) {
        guard faze == .posloucha else { return }
        guard !t.isEmpty, let velin else { faze = .klid; return }
        faze = .premysli
        let klic = velin.zarad(t, kontext: "jarvis")
        cekani = Task { [weak self] in
            var id: String?
            for _ in 0..<600 {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard let self, !Task.isCancelled else { return }
                id = velin.idZprav[klic] ?? id
                self.bezSpojeni = !velin.spojeno
                if let f = velin.fronta.first(where: { $0.klic == klic }) {
                    if f.stav == .nejiste || f.stav == .selhalo { self.selhalo("Zpráva nejspíš neodešla. V chatu ji můžeš poslat znovu."); return }
                    if f.stav == .ceka { continue }
                }
                await velin.jarvis.obnov()
                if Task.isCancelled { return }
                guard let k = velin.jarvis.konec(klic, idServeru: id) else { continue }
                let pozn = Chat.poznamka(k.jak)
                self.odpoved = k.text.isEmpty ? (pozn ?? "Hotovo, Jarvis nic nepsal.") : k.text + (pozn.map { "\n\n" + $0 } ?? "")
                if self.hlas.nahlas, !Blok.proHlas(k.text).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { self.faze = .mluvi; self.hlas.rekni(k.text) }
                else { self.faze = .klid }
                return
            }
            self?.selhalo("Jarvis na tom ještě pracuje. Odpověď najdeš v chatu.")
        }
    }
    func zavri() { cekani?.cancel(); hlas.zastavMluveni(); if faze == .posloucha { faze = .klid; hlas.skonci() }; faze = .klid }
}
