import SwiftUI

struct PrihlaseniView: View {
    @EnvironmentObject var stav: Stav
    @State private var adresa = Klicenka.nacti("adresa") ?? Soukrome.adresa
    @State private var kod = ""
    @State private var chyba = ""
    @State private var pracuje = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("JARVIS")
                .font(.system(size: 13, weight: .semibold, design: .monospaced)).tracking(6)
                .foregroundStyle(Color(red: 0.88, green: 0.08, blue: 0.12).opacity(0.8))
                .frame(maxWidth: .infinity)
            HStack {
                Text("Připojit ke Kanceláři").font(.title2.weight(.semibold))
                Spacer()
                Button("Později") { stav.prihlasit = false }.foregroundStyle(.white.opacity(0.5))
            }
            Text("Zapni Tailscale. V okně Kanceláře na PC si nech ukázat kód pro telefon a opiš ho sem.")
                .font(.callout).foregroundStyle(.white.opacity(0.6))
            TextField("Adresa", text: $adresa)
                .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                .padding(12).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
            TextField("Kód", text: $kod)
                .textInputAutocapitalization(.characters).autocorrectionDisabled()
                .font(.body.monospacedDigit())
                .padding(12).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
            if !chyba.isEmpty { Text(chyba).font(.callout).foregroundStyle(Color(red: 0.71, green: 0.42, blue: 1)) }
            Button {
                Task { await prihlas() }
            } label: {
                Text(pracuje ? "Připojuji…" : "Připojit").font(.headline).frame(maxWidth: .infinity).padding(14)
                    .background(Color(red: 0.88, green: 0.08, blue: 0.12), in: RoundedRectangle(cornerRadius: 12))
            }
            .disabled(pracuje || kod.trimmingCharacters(in: .whitespaces).isEmpty)
            Spacer()
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 24)
        .foregroundStyle(.white)
        .background(Color(red: 5/255, green: 8/255, blue: 12/255).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    func prihlas() async {
        pracuje = true; chyba = ""
        defer { pracuje = false }
        guard let url = URL(string: adresa.trimmingCharacters(in: .whitespaces)), url.scheme == "https", url.host != nil else {
            chyba = "Adresa musí začínat https:// (adresa PC v Tailscale)."; return
        }
        do {
            let t = try await TailnetApi.prihlas(adresa: url, kod: kod.trimmingCharacters(in: .whitespaces), nazev: "Jarvis – \(UIDevice.current.name)")
            guard Klicenka.uloz(url.absoluteString, "adresa"), Klicenka.uloz(t, "token") else {
                chyba = "Přístup se nepodařilo uložit do iPhonu – zkus to znovu."; return
            }
            stav.pripoj(TailnetApi(adresa: url, token: t))
        } catch { chyba = error.localizedDescription }
    }
}
