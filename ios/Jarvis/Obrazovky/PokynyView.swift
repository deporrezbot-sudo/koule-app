import SwiftUI

struct PruhPokynu: View {
    let pokyny: [Pokyn]
    let otevri: () -> Void
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo
    private var velke: Bool { pismo.isAccessibilitySize }
    var body: some View {
        let s = Pokyn.souhrn(pokyny, v.pokynyTed)
        Button(action: otevri) {
            HStack(spacing: 8) {
                if hori(s.stav) { Image(systemName: StavKarty.chyba.znak).foregroundStyle(Barva.chyba).accessibilityHidden(true) }
                Text("Moje pokyny").font(.subheadline.weight(.semibold)).foregroundStyle(Barva.text)
                if hori(s.stav), !velke { Text(s.text).font(.subheadline).foregroundStyle(Barva.chyba).lineLimit(1).minimumScaleFactor(0.75) }
                else if v.pokynyZive, s.stav == .pozor, !velke { Text(s.text).font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(1).minimumScaleFactor(0.75) }
                else if !v.pokynyZive { Text(v.spojeno ? "PC spí" : "bez spojení").font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(1) }
                Spacer(minLength: 8)
                Text("\(pokyny.filter { !$0.vyrizeny }.count)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Barva.slabsi).accessibilityHidden(true)
                Sipka()
            }
            .padding(.horizontal, 17).frame(minHeight: 44).background(.white.opacity(0.72), in: Capsule()).contentShape(Capsule())
        }
        .accessibilityLabel("Moje pokyny, \(v.pokynyZive ? s.text : s.text + v.pokynyStari)")
        .buttonStyle(Stisk()).padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 4)
    }
    private func hori(_ s: StavKarty) -> Bool { v.pokynyZive && s == .chyba }
}

extension Velin {
    var pokynyStari: String { prehledKdy.map { " (stav \(Cas.stari($0, ted())))" } ?? "" }
}

struct PokynyList: View {
    let ukaz: (Pokyn.Cast) -> Void
    @EnvironmentObject var v: Velin
    @Environment(\.dismiss) private var zavri
    @State private var rozbaleny: Int?
    @Environment(\.dynamicTypeSize) private var pismo
    @State private var posila: Set<Int> = []
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if !v.pokynyZive, let k = v.prehledKdy { StaraData(kdy: k, pcSpi: v.spojeno && v.pcSpi) }
                    if let p = v.pokyny {
                        if p.isEmpty { Prazdno(znak: "checkmark.circle", text: "Všechno vyřízené") } else { ForEach(p) { karta($0) } }
                    } else { Prazdno(znak: "hourglass", text: "Seznam teď není k dispozici") }
                    Poznamka("Vyřízené pokyny samy zmizí po 10 minutách.")
                }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
            }
            .background(Pozadi()).navigationTitle("Moje pokyny").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Zavřít") { zavri() } } }
            .refreshable { await v.obnovPrehled() }
        }
        .presentationDetents([.large]).presentationBackground { Pozadi() }.presentationCornerRadius(34)
    }

    private func karta(_ p: Pokyn) -> some View {
        let otevreny = rozbaleny == p.id
        return Karta {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    Button { zmen(p) } label: {
                        Image(systemName: p.vyrizeny ? "checkmark.circle.fill" : "circle").font(.system(size: 25, weight: .light)).foregroundStyle(p.vyrizeny ? Barva.akcent : Barva.slabsi).contentTransition(.symbolEffect(.replace)).frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).disabled(p.vyrizeny || nejde(p)).padding(.leading, -10).padding(.top, -8)
                    .accessibilityLabel(p.vyrizeny ? "Vyřízeno" : "Odškrtnout \(p.nazev)")
                    Button { withAnimation(.snappy) { rozbaleny = otevreny ? nil : p.id } } label: {
                        HStack(alignment: .top, spacing: 8) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(Cesky.nelamat(p.nazev)).font(.body.weight(.semibold)).foregroundStyle(p.vyrizeny ? Barva.slabsi : Barva.text).lineLimit(otevreny ? nil : pismo.isAccessibilitySize ? 4 : 2)
                                Label(Cesky.nelamat(p.popis(v.pokynyTed)), systemImage: znak(p)).font(.subheadline.weight(p.dlouho(v.pokynyTed) ? .semibold : .regular)).foregroundStyle(barva(p))
                                if let u = udaje(p) { Text(u).font(.caption).foregroundStyle(Barva.slabsi) }
                            }.multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi.opacity(0.6)).rotationEffect(.degrees(otevreny ? 180 : 0)).padding(.top, 5).accessibilityHidden(true)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityHint(otevreny ? "Sbalit" : "Ukázat zprávy a odpověď")
                }
                if otevreny { podrobnosti(p) }
            }
        }
    }
    @ViewBuilder private func podrobnosti(_ p: Pokyn) -> some View {
        ForEach(Array(p.zpravy.enumerated()), id: \.offset) { _, z in
            VStack(alignment: .leading, spacing: 2) {
                Text("Napsal jsi" + (z.cas.map { " \(Cas.stari($0, v.ted()))" } ?? "")).font(.caption).foregroundStyle(Barva.slabsi)
                if !z.text.isEmpty { Text(Cesky.nelamat(z.text)).font(.callout).foregroundStyle(Barva.text) }
                if z.prilohy { Label("s přílohou", systemImage: "paperclip").font(.caption).foregroundStyle(Barva.slabsi) }
            }
        }
        if let o = p.odpoved {
            VStack(alignment: .leading, spacing: 4) {
                Text("Jarvis odpověděl" + (p.odpovedCas.map { " \(Cas.stari($0, v.ted()))" } ?? "")).font(.caption).foregroundStyle(Barva.slabsi)
                TextOdpovedi(text: o).font(.callout)
            }
        }
        ForEach(Array(p.ukoly.enumerated()), id: \.offset) { _, u in
            VStack(alignment: .leading, spacing: 2) {
                Label(Cesky.nelamat(u.text), systemImage: u.hotovy ? "checkmark.circle.fill" : "wrench.and.screwdriver").font(.callout).foregroundStyle(Barva.text)
                Text([Cesky.jmeno(u.pro), u.hotovy ? "hotovo" : u.procent.map { "\($0) %" }, u.hotovy ? nil : u.proc.map(Cesky.nelamat)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")).font(.caption).foregroundStyle(Barva.slabsi)
            }
        }
        Moznosti {
            if let z = p.zpravy.last(where: { !$0.text.isEmpty || $0.id != nil }) { Button("Ukázat v rozhovoru") { zavri(); ukaz(z) }.buttonStyle(Tlacitko(hlavni: true, siroke: true, vyska: 44)) }
            Button(p.vyrizeny ? "Vrátit Jarvisovi" : "Odškrtnout") { zmen(p) }.buttonStyle(Tlacitko(siroke: true, vyska: 44)).disabled(nejde(p))
        }
    }
    private func nejde(_ p: Pokyn) -> Bool { posila.contains(p.id) || !v.spojeno || v.pokynySePosunuly }
    private func zmen(_ p: Pokyn) {
        guard !nejde(p) else { return }
        posila.insert(p.id)
        Task { await v.zmenPokyn(p, hotovo: !p.vyrizeny); posila.remove(p.id) }
    }
    private func udaje(_ p: Pokyn) -> String? {
        let t = [p.cas.map { "Napsáno \(Cas.stari($0, v.ted()))" }, p.pripomenuto > 0 ? "připomenuto \(p.pripomenuto)×" : nil].compactMap { $0 }
        return t.isEmpty ? nil : t.joined(separator: ", ")
    }
    private func znak(_ p: Pokyn) -> String {
        if p.dlouho(v.pokynyTed) { return StavKarty.chyba.znak }
        switch p.stav {
        case "ceka", "slibeno": return "clock"
        case "vzato": return "eye"
        case "na_tebe": return "hand.raised"
        case "resi": return "wrench.and.screwdriver"
        case "odpovezeno", "hotovo": return "checkmark"
        default: return "questionmark.circle"
        }
    }
    private func barva(_ p: Pokyn) -> Color {
        guard v.pokynyZive else { return Barva.slabsi }
        return p.dlouho(v.pokynyTed) ? Barva.chyba : p.stav == "na_tebe" ? Barva.akcent : Barva.slabsi
    }
}
