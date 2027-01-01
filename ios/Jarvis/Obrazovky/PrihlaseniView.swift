import SwiftUI
import VisionKit

struct PrihlaseniView: View {
    @EnvironmentObject var v: Velin
    @State private var adresa = ""
    @State private var kod = ""
    @State private var chyba = ""
    @State private var pracuje = false
    @State private var qr = false
    @State private var ztrata: String?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Znacka(velikost: 64).frame(maxWidth: .infinity).padding(.vertical, 28)
                    Text("Připojit \(Soukrome.appka)").font(.title.weight(.bold))
                    if let d = v.duvodOdhlaseni { Label(d, systemImage: "exclamationmark.triangle").font(.subheadline).foregroundStyle(Barva.pozor) }
                    Text("Zapni v iPhonu Tailscale. V okně Kanceláře na PC klikni dole na Mobil a pak na Ukázat kód.").foregroundStyle(Barva.slabsi)
                    if DataScannerViewController.isSupported { Button { qr = true } label: { Label("Načíst QR kód", systemImage: "qrcode.viewfinder").frame(maxWidth: .infinity) }.buttonStyle(Tlacitko(naPozadi: true)) }
                    pole("Adresa serveru", "https://….ts.net", $adresa).keyboardType(.URL)
                    pole("Kód", "6 číslic", $kod).keyboardType(.asciiCapableNumberPad).font(.title3.monospacedDigit())
                    if !chyba.isEmpty { Label(chyba, systemImage: "exclamationmark.triangle").font(.subheadline).foregroundStyle(Barva.chyba) }
                    Button { Task { await prihlas() } } label: { Text(pracuje ? "Připojuji…" : "Připojit").frame(maxWidth: .infinity) }.buttonStyle(Tlacitko(hlavni: true)).disabled(pracuje || kod.isEmpty || adresa.isEmpty)
                }.padding(20)
            }
            .background(Pozadi())
            .toolbar { if v.spojeni != nil { Button("Zavřít") { v.prihlasit = false; v.predvyplneno = nil } } }
        }
        .interactiveDismissDisabled(v.spojeni == nil)
        .alert("Telefon by přestal schvalovat kredity", isPresented: Binding(get: { ztrata != nil }, set: { if !$0 { ztrata = nil } })) {
            Button("Nepřihlašovat", role: .cancel) {}
            Button("Přihlásit bez schvalování", role: .destructive) { Task { await prihlas(presto: true) } }
        } message: { Text((ztrata ?? "") + "\n\n" + (!v.umiTelefony ? "Když budeš pokračovat, kredity možná půjde schválit až po dalším přihlášení." : "Když budeš pokračovat, musí ho potvrdit jiný tvůj telefon, který kredity schvaluje, nebo obnova v okně na PC. Ta trvá 24 hodin.")) }
        .onAppear { adresa = Klicenka.nacti("adresa") ?? Soukrome.adresa; predvypln() }
        .onChange(of: v.predvyplneno?.kod) { predvypln() }
        .sheet(isPresented: $qr) { CteckaQR { t in guard let u = URL(string: t), case .prihlas(let a, let k)? = Odkaz.cti(u) else { return false }; adresa = a; kod = k; qr = false; return true }.ignoresSafeArea() }
    }
    private func predvypln() { if let p = v.predvyplneno { adresa = p.adresa; kod = p.kod } }
    private func pole(_ n: String, _ napoveda: String, _ t: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) { Text(n).font(.footnote).foregroundStyle(Barva.slabsi); TextField(n, text: t, prompt: Text(napoveda).foregroundStyle(Barva.slabsi)).textInputAutocapitalization(.never).autocorrectionDisabled().padding(14).background(Barva.plocha, in: RoundedRectangle(cornerRadius: 14, style: .continuous)) }
    }
    private func prihlas(presto: Bool = false) async {
        guard let u = Odkaz.adresaVTailnetu(adresa) else { chyba = "Adresa musí být z Tailscale: https://….ts.net"; return }
        pracuje = true; chyba = ""; defer { pracuje = false }
        var (novy, proc) = KlicSchvaleni.novy()
        var ujato = false
        defer { if !ujato, let novy { KlicSchvaleni.zahod(novy.id) } }
        do {
            var podpis: String?
            let ma = !presto && KlicSchvaleni.je && v.spojeni != nil && !v.cekamNaPotvrzeni && Klicenka.nacti("adresa").flatMap(Odkaz.adresaVTailnetu) == u
            if ma, novy == nil { ztrata = proc; return }
            if ma, let n = novy {
                guard KlicSchvaleni.jdeUlozit(n.id) else { ztrata = "Nový klíč se nepodařilo uložit do iPhonu."; return }
                switch await KlicSchvaleni.podepis(KlicSchvaleni.veta(n.verejny), "Přenést schvalování kreditů na nové přihlášení", priPrihlaseni: true) {
                case .podpis(let p): podpis = p
                case .zruseno: chyba = "Bez Face ID by telefon přestal schvalovat kredity. Zkus to znovu."; return
                case .chyba(let t): ztrata = t; return
                }
            }
            let cisty = kod.trimmingCharacters(in: .whitespaces), nazev = "Jarvis, \(UIDevice.current.name)"
            let t: String
            do { t = try await ServerSpojeni.prihlas(adresa: u, kod: cisty, nazev: nazev, klicSchvalovani: novy?.verejny, podpis: podpis) }
            catch Chyba.klic {
                if let n = novy { KlicSchvaleni.zahod(n.id) }
                if ma { novy = nil; ztrata = "Server klíč pro schvalování nepřijal."; return }
                novy = nil; proc = "Server klíč pro schvalování nepřijal."
                t = try await ServerSpojeni.prihlas(adresa: u, kod: cisty, nazev: nazev, klicSchvalovani: nil)
            }
            let stejny = Klicenka.nacti("adresa").flatMap(Odkaz.adresaVTailnetu) == u
            guard Klicenka.uloz(u.absoluteString, "adresa"), Klicenka.uloz(t, "token") else { chyba = "Přístup se nepodařilo uložit do iPhonu, zkus to znovu."; return }
            ujato = true; KlicSchvaleni.pouzij(novy?.id); KlicSchvaleni.duvod = proc; UserDefaults.standard.set(novy.map { Telefon.kod(KlicSchvaleni.veta($0.verejny)) }, forKey: "klic_kod")
            v.pripoj(ServerSpojeni(adresa: u, token: t), stejny: stejny)
        } catch Chyba.odhlaseno { chyba = "Kód neplatí. Nech si ukázat nový." }
        catch { chyba = error.localizedDescription }
    }
}
struct CteckaQR: UIViewControllerRepresentable {
    let precteno: (String) -> Bool
    func makeCoordinator() -> K { K(precteno) }
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let c = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], isHighlightingEnabled: true)
        c.delegate = context.coordinator
        Task { @MainActor in try? c.startScanning() }
        return c
    }
    func updateUIViewController(_ c: DataScannerViewController, context: Context) {}
    @MainActor final class K: NSObject, DataScannerViewControllerDelegate {
        let precteno: (String) -> Bool
        private var hotovo = false
        init(_ p: @escaping (String) -> Bool) { precteno = p }
        func dataScanner(_ s: DataScannerViewController, didAdd p: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let b) in p where !hotovo { if let t = b.payloadStringValue, precteno(t) { hotovo = true; s.stopScanning() } }
        }
    }
}
