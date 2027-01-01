import SwiftUI

struct SouhrnView: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        let kdy = v.souhrnKdy ?? SouhrnDne.podleHodiny(v.ted())
        VStack(spacing: 0) { Obrazovka(nazev: "Souhrn", zdroj: v.souhrny[kdy] ?? Zdroj(), prazdne: { _ in false }, znak: "sun.horizon.fill", nic: "", obnov: { await v.obnovSouhrn(kdy) }) { s in
            Picker("Souhrn", selection: Binding(get: { kdy }, set: { v.souhrnKdy = $0 })) { Text("Ráno").tag("rano"); Text("Večer").tag("vecer") }.pickerStyle(.segmented)
            ForEach(Array(s.casti.enumerated()), id: \.offset) { _, c in
                Karta { VStack(alignment: .leading, spacing: 4) {
                    Text(Cesky.porrez(c.nadpis)).font(.headline).accessibilityAddTraits(.isHeader).padding(.bottom, 4)
                    ForEach(Array(c.radky.enumerated()), id: \.offset) { _, r in
                        if let u = r.odkaz { Button { v.otevri(u) } label: { radek(r, sipka: true) }.buttonStyle(.plain) } else { radek(r, sipka: false) }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading) }
            }
            if let p = s.pripraveno { Poznamka("Složeno \(Cas.stari(p, v.ted())).") }
        }.id(kdy) }.onDisappear { v.souhrnKdy = nil }
    }
    private func radek(_ r: SouhrnDne.Radek, sipka: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: r.ceka ? "clock" : r.stav == .ok ? "circle.fill" : r.stav.znak).font(.footnote.weight(.bold)).imageScale(r.stav == .ok ? .small : .medium)
                .foregroundStyle(r.ceka || r.stav == .ok ? Barva.slabsi : Barva.stavu(r.stav)).accessibilityLabel(r.ceka ? "Čeká" : r.stav.slovo).accessibilityHidden(r.stav == .ok)
            Text(Cesky.nelamat(r.text)).font(.subheadline).foregroundStyle(Barva.text).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            if sipka { Sipka() }
        }.frame(minHeight: sipka ? 44 : 30).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}

struct VysledkyView: View {
    @EnvironmentObject var v: Velin
    @Environment(\.openURL) private var otevri
    var body: some View {
        Obrazovka(nazev: "Výsledky videí", zdroj: v.vysledky, prazdne: { $0.videa.isEmpty }, znak: "chart.bar.fill", nic: "Za poslední týden nic nevyšlo", obnov: { await v.obnovVysledky() }) { s in
            if s.zmereno == nil { Poznamka(s.duvod ?? "Zhlédnutí a lajky zatím nikdo neměří, vidíš jen vydaná videa.") }
            else if let z = s.zmereno { Poznamka("Změřeno \(Cas.stari(z, v.ted())).") }
            ForEach(Array(s.poDnech().enumerated()), id: \.offset) { _, d in
                Nadpis(d.0.map { Cas.den($0, v.ted()) } ?? "Bez času")
                Karta { VStack(spacing: 14) { ForEach(d.1) { video($0) } } }
            }
        }
    }
    @ViewBuilder private func video(_ x: VysledkyVidei.Video) -> some View {
        let r = HStack(alignment: .top, spacing: 12) {
            LogoVeci(vec: .stranka(x.stranka))
            VStack(alignment: .leading, spacing: 4) {
                Text(Cesky.nelamat(x.nazev)).font(.body.weight(.medium)).foregroundStyle(Barva.text).multilineTextAlignment(.leading)
                Text([x.stranka, x.sit, x.vydano.map { Cas.hodiny($0) }].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(Barva.slabsi)
                if !x.cisla.isEmpty { Zalomeni { ForEach(x.cisla, id: \.co) { c in Label(VysledkyVidei.kratce(c.kolik), systemImage: c.znak).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(Barva.text).accessibilityLabel("\(c.co) \(c.kolik)") } } }
            }.frame(maxWidth: .infinity, alignment: .leading)
            if x.odkaz != nil { Sipka() }
        }.contentShape(Rectangle()).accessibilityElement(children: .combine)
        if let u = x.odkaz { Button { otevri(u) } label: { r }.buttonStyle(.plain) } else { r }
    }
}
