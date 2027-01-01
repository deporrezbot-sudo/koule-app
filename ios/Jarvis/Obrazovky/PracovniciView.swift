import SwiftUI

struct SeznamPracovniku: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        VStack(spacing: 12) {
            if v.pracovnici.neumi { Karta { Text("Výkon pracovníků server zatím neumí.").font(.subheadline).foregroundStyle(Barva.slabsi) } }
            else if v.pracovnici.data == nil { Karta { if let c = v.pracovnici.chyba { Label(c, systemImage: "wifi.slash").font(.subheadline).foregroundStyle(Barva.pozor) } else { ProgressView().frame(maxWidth: .infinity) } } }
            if let l = v.pracovnici.data {
                if v.pracovnici.pcSpi, let k = v.pracovnici.kdy { StaraData(kdy: k, pcSpi: true) }
                else if v.spojeno, let k = v.pracovnici.kdy, v.pracovnici.chyba != nil || v.ted().timeIntervalSince(k) > 1800 || !dnesni { Poznamka("Stav \(Cas.stari(k, v.ted())), novější údaje nejsou.") }
                if l.isEmpty { Karta { Text("Zatím tu nikdo není").font(.subheadline).foregroundStyle(Barva.slabsi) } }
                ForEach(l) { karta($0) }
            }
        }.task { await v.obnovPracovniky() }
    }
    private var dnesni: Bool { v.pracovnici.kdy.map { Cas.kalendar.isDate($0, inSameDayAs: v.ted()) } ?? false }
    private func karta(_ p: Pracovnik) -> some View {
        Karta {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) { ObrazDilu(id: "clovek:" + p.jmeno); Text(p.jmeno).font(.headline) }
                let udaje: [(String, Int?)] = [("odevzdáno dnes", dnesni ? p.dnes : nil), ("za týden", p.tyden)]
                HStack(alignment: .top, spacing: 28) { ForEach(udaje, id: \.0) { u in VStack(alignment: .leading, spacing: 1) { Text(u.1.map(String.init) ?? "nevím").font(.title2.weight(.bold)).monospacedDigit().foregroundStyle(u.1 == nil ? Barva.nevim : Barva.text); Text(u.0).font(.footnote).foregroundStyle(Barva.slabsi) }.accessibilityElement(children: .combine) } }
                ForEach(Array(p.radky.enumerated()), id: \.offset) { _, r in Text(Cesky.nelamat(r)).font(.subheadline).foregroundStyle(Barva.slabsi).fixedSize(horizontal: false, vertical: true) }
                if let s = p.splneno, let c = p.celkem { Label("postup splněn \(s) z \(c)", systemImage: s == c ? "checkmark.circle" : "exclamationmark.triangle").font(.footnote).foregroundStyle(s == c ? Barva.ok : Barva.pozor) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
