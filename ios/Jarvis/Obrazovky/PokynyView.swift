import SwiftUI

struct PruhPokynu: View {
    let pokyny: [Pokyn]
    let otevri: () -> Void
    @Environment(Velin.self) var v
    @Environment(\.dynamicTypeSize) private var pismo
    private var velke: Bool { pismo.isAccessibilitySize }
    var body: some View {
        let s = Pokyn.souhrn(pokyny, v.pokynyTed)
        Button(action: otevri) {
            HStack(spacing: 8) {
                if hori(s.stav) { Image(systemName: StavKarty.chyba.znak).foregroundStyle(Barva.chyba).accessibilityHidden(true) }
                Text("Moje pokyny").font(.subheadline.weight(.semibold)).foregroundStyle(Barva.text)
                if hori(s.stav), !velke { Text(Cesky.porrez(s.text)).font(.subheadline).foregroundStyle(Barva.chyba).lineLimit(1).minimumScaleFactor(0.75) }
                else if v.pokynyZive, s.stav == .pozor, !velke { Text(Cesky.porrez(s.text)).font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(1).minimumScaleFactor(0.75) }
                else if !v.pokynyZive { Text(v.spojeno ? "PC spí" : "bez spojení").font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(1) }
                Spacer(minLength: 8)
                Text("\(pokyny.filter { !$0.vyrizeny }.count)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Barva.slabsi).accessibilityHidden(true)
                Sipka()
            }
            .padding(.horizontal, 17).frame(minHeight: 44).background(Barva.pruh, in: Capsule()).contentShape(Capsule())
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
    var zacit: Int?
    let ukaz: (Pokyn.Cast) -> Void
    @Environment(Velin.self) var v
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
                        if p.isEmpty { Prazdno(znak: "checkmark.circle", text: "Všechno vyřízené") } else { ForEach(p) { karta($0).transition(.pribude) } }
                    } else { Prazdno(znak: "hourglass", text: "Seznam teď není k dispozici") }
                    Poznamka("Vyřízené pokyny samy zmizí po 10 minutách.")
                }.plynule(pri: v.pokyny?.map(\.id) ?? []).padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Pozadi()).navigationTitle("Moje pokyny").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Zavřít") { zavri() } } }
            .refreshable { await v.obnovPrehled() }
        }
        .presentationDetents([.large]).presentationBackground { Pozadi() }.presentationCornerRadius(34)
        .onAppear { if let zacit { rozbaleny = zacit } }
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
                    .accessibilityLabel(p.vyrizeny ? "Vyřízeno" : Cesky.porrez("Odškrtnout \(p.nazev)"))
                    Button { withAnimation(.snappy) { rozbaleny = otevreny ? nil : p.id } } label: {
                        HStack(alignment: .top, spacing: 8) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(Cesky.nelamat(p.nazev)).font(.body.weight(.semibold)).foregroundStyle(p.vyrizeny ? Barva.slabsi : Barva.text).lineLimit(otevreny ? nil : pismo.isAccessibilitySize ? 4 : 2)
                                Label(Cesky.nelamat(otevreny && p.coChce != nil ? "Čeká na tebe" : p.popis(v.pokynyTed)), systemImage: znak(p)).lineLimit(otevreny || pismo.isAccessibilitySize ? nil : 3).font(.subheadline.weight(p.dlouho(v.pokynyTed) ? .semibold : .regular)).foregroundStyle(barva(p))
                                if let u = udaje(p) { Text(u).font(.footnote).foregroundStyle(Barva.slabsi) }
                            }.multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi.opacity(0.6)).rotationEffect(.degrees(otevreny ? 180 : 0)).padding(.top, 5).accessibilityHidden(true)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityHint(otevreny ? "Sbalit" : "Ukázat zprávy a odpověď")
                }
                if otevreny { podrobnosti(p) }
                else if let o = v.odpovediNa(p).last, !p.vyrizeny, p.coChce == nil || o.cerstva(v.ted()) { StavOdpovedi(o: o, kratce: true) }
                else if p.coChce != nil { Button("Odpovědět") { withAnimation(.snappy) { rozbaleny = p.id } }.buttonStyle(Tlacitko(hlavni: true, siroke: true, vyska: 44)).accessibilityLabel(Cesky.porrez("Odpovědět na \(p.nazev)")) }
            }
        }
    }
    @ViewBuilder private func podrobnosti(_ p: Pokyn) -> some View {
        if let c = p.coChce {
            VStack(alignment: .leading, spacing: 4) {
                Text("Co potřebuje od tebe").font(.footnote.weight(.semibold)).foregroundStyle(Barva.akcent)
                Text(Cesky.nelamat(c)).font(.title3.weight(.semibold)).foregroundStyle(Barva.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(14).background(Barva.plocha2, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityElement(children: .combine)
        }
        ForEach(Array(v.odpovediNa(p).enumerated()), id: \.offset) { _, o in StavOdpovedi(o: o) }
        if !p.vyrizeny { OdpovedNaPokyn(p: p, v: v) }
        ForEach(Array(p.zpravy.enumerated()), id: \.offset) { _, z in
            VStack(alignment: .leading, spacing: 2) {
                Text("Napsal jsi" + (z.cas.map { " \(Cas.stari($0, v.ted()))" } ?? "")).font(.footnote).foregroundStyle(Barva.slabsi)
                if !z.text.isEmpty { Text(Cesky.nelamat(z.text)).font(.callout).foregroundStyle(Barva.text) }
                if z.prilohy { Label("s přílohou", systemImage: "paperclip").font(.footnote).foregroundStyle(Barva.slabsi) }
            }
        }
        if let o = p.odpoved {
            VStack(alignment: .leading, spacing: 4) {
                Text("Porrez odpověděl" + (p.odpovedCas.map { " \(Cas.stari($0, v.ted()))" } ?? "")).font(.footnote).foregroundStyle(Barva.slabsi)
                TextOdpovedi(text: o).font(.callout)
            }
        }
        ForEach(Array(p.ukoly.enumerated()), id: \.offset) { _, u in
            VStack(alignment: .leading, spacing: 2) {
                Label(Cesky.nelamat(u.text), systemImage: u.hotovy ? "checkmark.circle.fill" : "wrench.and.screwdriver").font(.callout).foregroundStyle(Barva.text)
                Text([Cesky.jmeno(u.pro), u.hotovy ? "hotovo" : u.procent.map { "\($0) %" }, u.hotovy ? nil : u.proc.map(Cesky.nelamat)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")).font(.footnote).foregroundStyle(Barva.slabsi)
            }
        }
        Moznosti {
            if let z = p.zpravy.last(where: { !$0.text.isEmpty || $0.id != nil }) { Button("Ukázat v rozhovoru") { zavri(); ukaz(z) }.buttonStyle(Tlacitko(hlavni: p.coChce == nil, siroke: true, vyska: 44)) }
            Button(p.vyrizeny ? "Vrátit Porrezovi" : "Odškrtnout") { zmen(p) }.buttonStyle(Tlacitko(siroke: true, vyska: 44)).disabled(nejde(p))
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

private struct StavOdpovedi: View {
    let o: OdpovedPokynu
    var kratce = false
    @Environment(Velin.self) var v
    @Environment(\.dynamicTypeSize) private var pismo
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !kratce {
                if o.hotovo { Label("Hotovo, udělal jsem to", systemImage: "checkmark.circle.fill").font(.callout.weight(.semibold)).foregroundStyle(Barva.text) }
                if !o.text.isEmpty { Text(Cesky.nelamat(o.text)).font(.callout).foregroundStyle(Barva.text).textSelection(.enabled) }
            }
            switch o.stav {
            case .odeslano: stitek((o.hotovo ? "Nahlášeno Porrezovi" : "Odpověď odeslaná") + (o.cas.map { " \(Cas.stari($0, v.ted()))" } ?? ""), "checkmark", Barva.slabsi)
            case .ceka: stitek(!v.spojeno ? "Odejde, až se server ozve" : v.pcSpi ? "Odejde, až se zapne PC" : "Odesílá se", "clock", Barva.slabsi)
            case .nejiste: vyreseni("Nevím, jestli došla")
            case .selhalo: vyreseni("Neodeslalo se")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(kratce ? 0 : 12).background { if !kratce { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Barva.hrana, lineWidth: 1) } }
    }
    private func stitek(_ t: String, _ i: String, _ b: Color) -> some View { Label(t, systemImage: i).font(.footnote).foregroundStyle(b) }
    @ViewBuilder private func vyreseni(_ t: String) -> some View {
        let r = pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 16))
        r {
            stitek(t, "exclamationmark.triangle.fill", Barva.pozor)
            Button("Poslat znovu") { v.znovu(o.klic) }.buttonStyle(Textove()).fontWeight(.semibold)
            Button("Smazat") { v.zahod(o.klic) }.buttonStyle(Textove())
        }.font(.footnote)
    }
}

private struct OdpovedNaPokyn: View {
    let p: Pokyn
    let v: Velin
    @State private var text: String
    @StateObject private var diktat = Diktat()
    @FocusState private var pise: Bool
    init(p: Pokyn, v: Velin) { self.p = p; self.v = v; _text = State(initialValue: v.koncepty["pokyn:\(p.id)"] ?? "") }
    private var prazdny: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var nahlaseno: Bool { v.odpovediNa(p).contains { $0.hotovo && $0.cerstva(v.ted()) } }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom, spacing: 2) {
                TextField("Odpověď", text: $text, prompt: Text(diktat.bezi ? "Poslouchám…" : "Odpovědět Porrezovi").foregroundStyle(Barva.slabsi), axis: .vertical).lineLimit(1...8).focused($pise)
                    .padding(.leading, 12).padding(.vertical, 10).frame(minHeight: 44)
                Button { diktat.prepni(text) { text = $0 } } label: {
                    Image(systemName: diktat.bezi ? "stop.circle.fill" : "mic").font(.system(size: 20, weight: .medium)).foregroundStyle(diktat.bezi ? Barva.chyba : Barva.text).frame(width: 44, height: 44).contentShape(Rectangle())
                }.buttonStyle(Stisk()).accessibilityLabel(diktat.bezi ? "Ukončit diktování" : "Diktovat odpověď")
                Button { posli(hotovo: false) } label: { Kolecko(znak: "arrow.up", barva: Barva.kolecko) }.buttonStyle(Stisk()).frame(width: 44, height: 44).disabled(prazdny || v.pokynySePosunuly).accessibilityLabel("Odeslat odpověď")
            }
            .padding(5).background(Barva.plocha2, in: RoundedRectangle(cornerRadius: 27, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 27, style: .continuous).strokeBorder(diktat.bezi || pise ? Barva.akcent : Barva.hrana, lineWidth: diktat.bezi || pise ? 2 : 1) }
            if !diktat.chyba.isEmpty { Text(diktat.chyba).font(.footnote).foregroundStyle(Barva.pozor) }
            if p.coChce != nil, !nahlaseno {
                Button { posli(hotovo: true) } label: { Label("Hotovo, udělal jsem to", systemImage: "checkmark") }.buttonStyle(Tlacitko(hlavni: true, siroke: true)).disabled(v.pokynySePosunuly)
            }
        }
        .onChange(of: text) { _, t in v.koncepty["pokyn:\(p.id)"] = t.isEmpty ? nil : t }
        .onDisappear { diktat.konec() }
    }
    private func posli(hotovo: Bool) {
        diktat.konec()
        guard v.odpovezPokyn(p, text, hotovo: hotovo) else { return }
        if !hotovo { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        text = ""; pise = false
    }
}
