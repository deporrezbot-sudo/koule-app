import SwiftUI

struct SdileniVzhled: View {
    @ObservedObject var m: SdileniModel
    @FocusState private var pise: Bool
    @State private var zahodit = false
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Zrušit") { guard m.jdeZrusit else { return }; m.zastav(); if m.poslano { m.konec(true) } else if m.nejiste || !m.poznamka.isEmpty { zahodit = true } else { m.konec(false) } }.disabled(!m.jdeZrusit).frame(minHeight: 44)
                Spacer()
            }.overlay { Text("Poslat Jarvisovi").font(.headline).foregroundStyle(Barva.text) }.padding(.horizontal, 16).padding(.top, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    TextField("Co s tím?", text: $m.poznamka, axis: .vertical).lineLimit(3...8).font(.body).focused($pise).disabled(m.zamceno)
                        .padding(14).background(karta).accessibilityLabel("Co s tím má Jarvis udělat")
                    nahled
                }.padding(16)
            }.scrollDismissesKeyboard(.interactively)
            VStack(spacing: 10) {
                if let t = m.hlaska ?? (m.nacita ? nil : m.prekazka) ?? (m.prihlasen ? nil : "Nejsi přihlášený. Otevři Jarvise, přihlas se a pak tu klepni na Poslat.") {
                    Label(t, systemImage: m.nejiste ? "questionmark.circle.fill" : "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(m.nejiste ? Barva.nevim : Barva.pozor).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                }
                Button { pise = false; m.spust() } label: {
                    HStack(spacing: 8) {
                        if m.posila { ProgressView().tint(.white) } else if m.poslano { Image(systemName: "checkmark") }
                        Text(m.ulozeno ? "Uloženo, předá se, až bude spojení" : m.poslano ? "Posláno" : m.posila ? (m.krok.isEmpty ? "Posílám" : m.krok) : m.nejiste ? "Poslat znovu" : "Poslat")
                    }.font(.callout.weight(.semibold)).foregroundStyle(aktivni ? .white : Barva.slabsi).frame(maxWidth: .infinity, minHeight: 50)
                        .background(!aktivni ? Color.black.opacity(0.08) : m.poslano ? Barva.ok : Barva.akcent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }.buttonStyle(.plain).disabled(!m.jdePoslat)
            }.padding(16)
        }
        .background { LinearGradient(colors: [Color(red: 0.90, green: 0.92, blue: 1), Color(red: 0.95, green: 0.955, blue: 0.975), Color(red: 0.973, green: 0.941, blue: 0.929)], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
        .tint(Barva.akcent).environment(\.colorScheme, .light).onAppear { pise = m.prihlasen }
        .confirmationDialog(m.nejiste ? "Nevím, jestli zpráva došla. Uvidíš to v chatu v Jarvisovi." : "Neodeslaný text se zahodí.", isPresented: $zahodit, titleVisibility: .visible) {
            Button(m.nejiste ? "Zavřít" : "Zahodit", role: .destructive) { m.konec(false) }
            Button("Zpátky", role: .cancel) {}
        }
    }
    private var aktivni: Bool { m.jdePoslat || m.posila || m.poslano }
    private var karta: some View { RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.92)) }

    @ViewBuilder private var nahled: some View {
        if m.nacita { HStack(spacing: 10) { ProgressView(); Text("Načítám sdílené").foregroundStyle(Barva.slabsi) }.font(.footnote).padding(14) }
        ForEach(m.prilohy) { p in
            HStack(spacing: 12) {
                Group {
                    if let o = p.nahled { Image(uiImage: o).resizable().scaledToFill() }
                    else { Image(systemName: p.znak).font(.system(size: 20, weight: .semibold)).foregroundStyle(Barva.akcent).frame(maxWidth: .infinity, maxHeight: .infinity).background(Barva.akcent.opacity(0.12)) }
                }.frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.nazev).font(.subheadline.weight(.medium)).foregroundStyle(Barva.text).lineLimit(1).truncationMode(.middle)
                    if let c = p.chyba { Text(c).font(.footnote).foregroundStyle(Barva.chyba) } else if let c = p.pozn { Text(c).font(.footnote).foregroundStyle(Barva.pozor) }
                }
                Spacer(minLength: 0)
                if !m.zamceno { Button { m.odeber(p) } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 20)).foregroundStyle(Barva.slabsi).frame(width: 44, height: 44) }.buttonStyle(.plain).accessibilityLabel("Odebrat \(p.nazev)") }
            }.padding(10).background(karta)
        }
        ForEach(m.odkazy, id: \.self) { o in cast("link", o, 2) }
        ForEach(m.texty, id: \.self) { t in cast("text.quote", t, 5) }
    }
    private func cast(_ znak: String, _ t: String, _ radku: Int) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: znak).foregroundStyle(Barva.akcent)
            Text(t).foregroundStyle(Barva.text).lineLimit(radku).frame(maxWidth: .infinity, alignment: .leading)
        }.font(.subheadline).padding(14).background(karta)
    }
}
