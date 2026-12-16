import SwiftUI

struct HlavniView: View {
    @EnvironmentObject var stav: Stav

    var body: some View {
        ZStack {
            Color(red: 5/255, green: 8/255, blue: 12/255).ignoresSafeArea()
            VStack(spacing: 0) {
                Text("JARVIS")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .tracking(6)
                    .foregroundStyle(Color(red: 0.88, green: 0.08, blue: 0.12).opacity(0.8))
                    .padding(.top, 8)
                    .contextMenu {
                        Button("Připojit znovu (kód)", systemImage: "link") { stav.prihlasit = true }
                        Button(stav.hlas.nahlas ? "Nemluvit nahlas" : "Mluvit nahlas", systemImage: stav.hlas.nahlas ? "speaker.slash" : "speaker.wave.2") {
                            stav.hlas.nahlas.toggle(); stav.objectWillChange.send()
                        }
                        Button("Odhlásit telefon", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) { stav.odhlas() }
                    }

                if !stav.ukazky.isEmpty { PasUkazek() }

                KouleView(ovladac: stav.koule)
                    .aspectRatio(1, contentMode: .fit)
                    .padding(.horizontal, 12)
                    .contentShape(Circle())
                    .onTapGesture { stav.klepnuti() }
                    .accessibilityLabel("Jarvis – klepni a mluv")

                Text(popisek)
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(.bottom, 10)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if !stav.prepis.isEmpty {
                            Text(stav.prepis)
                                .font(.callout).foregroundStyle(.white.opacity(0.55))
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .multilineTextAlignment(.trailing)
                        }
                        if !stav.odpoved.isEmpty {
                            Text(Cesky.nelamat(stav.odpoved))
                                .font(.body).foregroundStyle(.white)
                                .textSelection(.enabled)
                        }
                        if !stav.chyba.isEmpty {
                            Text(stav.chyba).font(.callout).foregroundStyle(Color(red: 0.71, green: 0.42, blue: 1))
                        }
                        ForEach(stav.otazky) { o in KartaOtazky(otazka: o) }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
        }
        .preferredColorScheme(.dark)
        .task { await stav.hlidej() }
        .fullScreenCover(isPresented: $stav.prihlasit) { PrihlaseniView().environmentObject(stav) }
    }

    var popisek: String {
        switch stav.faze {
        case .klid: return stav.otazky.isEmpty ? "Klepni a mluv" : "Na tebe čeká \(Cesky.otazek(stav.otazky.count))"
        case .posloucha: return "Poslouchám…"
        case .premysli: return "Přemýšlím…"
        case .mluvi: return "Mluvím… klepnutím přerušíš"
        case .chyba: return "Klepni a zkus to znovu"
        }
    }
}

struct KartaOtazky: View {
    @EnvironmentObject var stav: Stav
    let otazka: Otazka

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Cesky.jmeno(otazka.agent))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(red: 1, green: 0.71, blue: 0.28))
            Text(otazka.text).font(.callout).foregroundStyle(.white)
            if otazka.vOkne {
                Text("Útrata\(otazka.kredity.map { " \($0) kreditů" } ?? "") – schval v okně Kanceláře na PC.")
                    .font(.footnote).foregroundStyle(.white.opacity(0.5))
            } else {
            HStack(spacing: 8) {
                ForEach(otazka.moznosti, id: \.self) { m in
                    Button(m) { stav.odpovez(otazka, m) }
                        .font(.callout.weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Color.white.opacity(0.08), in: Capsule())
                        .overlay(Capsule().stroke(Color(red: 1, green: 0.71, blue: 0.28).opacity(0.5)))
                        .foregroundStyle(.white)
                }
            }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(red: 1, green: 0.71, blue: 0.28).opacity(0.25)))
    }
}
