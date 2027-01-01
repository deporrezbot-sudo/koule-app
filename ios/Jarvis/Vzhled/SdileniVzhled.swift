import SwiftUI

struct SdileniVzhled: View {
    @ObservedObject var m: SdileniModel
    @FocusState private var pise: Bool
    @State private var zahodit = false
    @Environment(\.colorScheme) private var schema
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Zrušit") { guard m.jdeZrusit else { return }; m.zastav(); if m.poslano { m.konec(true) } else if m.nejiste || !m.poznamka.isEmpty { zahodit = true } else { m.konec(false) } }.disabled(!m.jdeZrusit).frame(minHeight: 44)
                Spacer()
            }.overlay { Text("Poslat Porrezovi").font(.headline).foregroundStyle(Barva.text) }.padding(.horizontal, 16).padding(.top, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    TextField("Co s tím?", text: $m.poznamka, prompt: Text("Co s tím?").foregroundStyle(Barva.slabsi), axis: .vertical).lineLimit(3...8).font(.body).focused($pise).disabled(m.zamceno)
                        .padding(14).background(karta).accessibilityLabel("Co s tím má Porrez udělat")
                    nahled
                }.padding(16)
            }.scrollDismissesKeyboard(.interactively)
            VStack(spacing: 10) {
                if let t = m.hlaska ?? (m.nacita ? nil : m.prekazka) ?? (m.prihlasen ? nil : "Nejsi přihlášený. Otevři \(Soukrome.appka), přihlas se a pak tu klepni na Poslat.") {
                    Label(t, systemImage: m.nejiste ? "questionmark.circle.fill" : "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(m.nejiste ? Barva.nevim : Barva.pozor).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                }
                Button { pise = false; m.spust() } label: {
                    HStack(spacing: 8) {
                        if m.posila { ProgressView().tint(Barva.naBarve) } else if m.poslano { Image(systemName: "checkmark") }
                        Text(m.ulozeno ? "Uloženo, předá se, až bude spojení" : m.poslano ? "Posláno" : m.posila ? (m.krok.isEmpty ? "Posílám" : m.krok) : m.nejiste ? "Poslat znovu" : "Poslat")
                    }.font(.callout.weight(.semibold)).foregroundStyle(aktivni ? Barva.naBarve : Barva.slabsi).frame(maxWidth: .infinity, minHeight: 50)
                        .background(!aktivni ? Barva.plocha2 : Barva.hlavni, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                }.buttonStyle(.plain).disabled(!m.jdePoslat)
            }.padding(16)
        }
        .background { LinearGradient(colors: Barva.listu(schema == .dark), startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
        .tint(Barva.akcent).onAppear { pise = m.prihlasen }
        .confirmationDialog(m.nejiste ? "Nevím, jestli zpráva došla. Uvidíš to v chatu v appce." : "Neodeslaný text se zahodí.", isPresented: $zahodit, titleVisibility: .visible) {
            Button(m.nejiste ? "Zavřít" : "Zahodit", role: .destructive) { m.konec(false) }
            Button("Zpátky", role: .cancel) {}
        }
    }
    private var aktivni: Bool { m.jdePoslat || m.posila || m.poslano }
    private var karta: some View { RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Barva.kartaNahore) }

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
