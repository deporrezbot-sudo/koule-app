import SwiftUI

struct KalendarView: View {
    @EnvironmentObject var v: Velin
    @AppStorage("kalendarVyber") private var vyberUlozeny = ""
    @AppStorage("kalendarTyden") private var tyden = false
    @Environment(\.dynamicTypeSize) private var pismo
    @State private var den = Date.distantPast
    @State private var otevrena: Udalost?
    @State private var uprava: UpravaUdalosti.Co?
    @State private var smazane = false
    static var otevri: String?

    private var vyber: DruhKalendare? { DruhKalendare(rawValue: vyberUlozeny) }
    private var dnes: Date { Cas.kalendar.startOfDay(for: v.ted()) }
    private var zdroj: Zdroj<ObsahKalendare> { var z = v[kalendar: Mrizka.klic(den)]; z.data = z.data?.sFrontou(v.zapisy); return z }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                prepinac
                if den != .distantPast {
                    hlavicka
                    if zdroj.neumi { Prazdno(znak: "hourglass", text: "Server tohle zatím neumí", pod: "Přibude s novější verzí serveru.") }
                    else {
                        Karta { VStack(spacing: 6) { nazvyDnu; tyden ? AnyView(rada(Mrizka.tyden(den))) : AnyView(mrizka) } }
                            .gesture(DragGesture(minimumDistance: 40).onEnded { g in if abs(g.translation.width) > 2 * abs(g.translation.height) { posun(g.translation.width < 0 ? 1 : -1) } })
                        obsah
                    }
                }
            }
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
        }
        .mekkyDole().background(Pozadi())
        .navigationTitle("Kalendář").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if den != dnes { Button("Dnes") { zmen(dnes) } }
                if v.jdeZapsatKalendar {
                    Menu { Button("Smazané události", systemImage: "trash") { smazane = true } } label: { Image(systemName: "ellipsis.circle") }.accessibilityLabel("Další")
                    Button { uprava = .nova(vyber == .hokej ? .hokej : .osobni, novyCas) } label: { Image(systemName: "plus") }.accessibilityLabel("Přidat událost")
                }
            }
        }
        .sheet(item: $uprava) { UpravaUdalosti($0).zakryt(list: true) }
        .sheet(isPresented: $smazane) { SmazaneUdalosti().zakryt(list: true) }
        .refreshable { await v.obnovKalendar(den) }
        .task(id: Mrizka.klic(den)) {
            guard den != .distantPast else { return }
            while !Task.isCancelled { await v.obnovKalendar(den); try? await Task.sleep(for: .seconds(120)) }
        }
        .onAppear { if den == .distantPast { den = dnes } }
        .sheet(item: $otevrena) { DetailUdalosti(u: $0).zakryt(list: true) }
        .onChange(of: zdroj.kdy) { if Self.otevri == "nova" { Self.otevri = nil; uprava = .nova(.osobni, novyCas) }
            if let i = Self.otevri, let u = zdroj.data?.udalosti.first(where: { $0.id == i }) { Self.otevri = nil; otevrena = u } }
    }

    private var novyCas: Date {
        let h = den == dnes ? min(Cas.kalendar.component(.hour, from: v.ted()) + 1, 23) : 17
        return Cas.kalendar.date(bySettingHour: h, minute: 0, second: 0, of: den) ?? den
    }
    private func zmen(_ d: Date) { withAnimation(.easeInOut(duration: 0.2)) { den = d } }
    private func posun(_ n: Int) { zmen(Mrizka.posun(den, o: n, tyden: tyden, ted: v.ted())) }

    private var prepinac: some View {
        Zalomeni {
            volba(nil, "Vše", Barva.text)
            ForEach(DruhKalendare.allCases) { volba($0, $0.nazev, Barva.kalendare($0)) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func volba(_ d: DruhKalendare?, _ t: String, _ b: Color) -> some View {
        let je = vyber == d
        return Button { vyberUlozeny = d?.rawValue ?? "" } label: {
            HStack(spacing: 6) { if d != nil { Circle().fill(je ? Barva.naBarve : b).frame(width: 9, height: 9) }; Text(t) }
                .font(.subheadline.weight(.semibold)).foregroundStyle(je ? (d == nil ? Barva.pozadi : Barva.naBarve) : Barva.text)
                .padding(.horizontal, 14).frame(minHeight: 44).background(je ? b : Barva.plocha, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(je ? .isSelected : [])
    }
    private var hlavicka: some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                Text(tyden ? Mrizka.nazevTydne(den) : Mrizka.nazev(den)).font(.title2.weight(.bold)).foregroundStyle(Barva.text).lineLimit(2).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button { posun(-1) } label: { Image(systemName: "chevron.left").fontWeight(.semibold) }.accessibilityLabel(tyden ? "Předchozí týden" : "Předchozí měsíc")
                Button { posun(1) } label: { Image(systemName: "chevron.right").fontWeight(.semibold) }.accessibilityLabel(tyden ? "Další týden" : "Další měsíc")
            }.buttonStyle(Textove())
            Picker("Pohled", selection: $tyden) { Text("Měsíc").tag(false); Text("Týden").tag(true) }.pickerStyle(.segmented)
        }
    }

    private var nazvyDnu: some View {
        HStack(spacing: 0) { ForEach(["Po", "Út", "St", "Čt", "Pá", "So", "Ne"], id: \.self) { Text($0).font(.caption2.weight(.semibold)).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity) } }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge).accessibilityHidden(true)
    }
    private var mrizka: some View {
        let d = Mrizka.dny(den)
        return VStack(spacing: 2) { ForEach(0..<(d.count / 7), id: \.self) { t in rada(Array(d[(t * 7)..<(t * 7 + 7)])) } }
    }
    private func rada(_ dny: [Date]) -> some View { HStack(spacing: 0) { ForEach(dny, id: \.self) { bunka($0) } }.dynamicTypeSize(...DynamicTypeSize.xxLarge) }
    private func bunka(_ d: Date) -> some View {
        let u = zdroj.data?.dne(d, vyber) ?? [], druhy = DruhKalendare.allCases.filter { x in u.contains { $0.druh == x } }
        let je = d == den, dnesni = d == dnes, nevyslo = u.contains { $0.vydani == .nevyslo }
        let cizi = !tyden && Mrizka.mesic(d) != Mrizka.mesic(den)
        return Button { zmen(d) } label: {
            VStack(spacing: 3) {
                Text("\(Cas.kalendar.component(.day, from: d))").font(.body.weight(je || dnesni ? .bold : .regular)).monospacedDigit()
                    .foregroundStyle(je ? (dnesni ? Barva.naBarve : Barva.pozadi) : dnesni ? Barva.akcent : cizi ? Barva.slabsi : Barva.text)
                    .frame(width: 34, height: 34).background { if je { Circle().fill(dnesni ? Barva.akcent : Barva.text) } }
                HStack(spacing: 3) {
                    ForEach(druhy) { Circle().fill(Barva.kalendare($0)).frame(width: 6, height: 6) }
                    if nevyslo { Image(systemName: "exclamationmark").font(.system(size: 8, weight: .black)).foregroundStyle(Barva.chyba) }
                }.frame(height: 8)
            }
            .opacity(cizi && !je ? 0.55 : 1).frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(je ? .isSelected : [])
        .accessibilityLabel("\(Cas.den(d, v.ted())) \(Cas.datum(d))" + (u.isEmpty ? "" : ", " + Cesky.pocet(u.count, "událost", "události", "událostí")) + (nevyslo ? ", něco nevyšlo" : ""))
    }

    @ViewBuilder private var obsah: some View {
        if let d = zdroj.data {
            if let k = zdroj.kdy {
                if zdroj.pcSpi { StaraData(kdy: k, pcSpi: true) } else if zdroj.chyba != nil || (v.zkuseno && !v.spojeno) { StaraData(kdy: k) }
            }
            OdmitnuteZapisy()
            let vyhrady = d.vyhrady(vyber)
            if tyden { ForEach(Mrizka.tyden(den), id: \.self) { x in nadpis(x); seznam(d.dne(x, vyber), x, vyhrady.isEmpty) } }
            else { nadpis(den); denni(d.dne(den, vyber), vyhrady.isEmpty) }
            ForEach(vyhrady, id: \.self) { Label($0, systemImage: "info.circle").font(.footnote).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity, alignment: .leading) }
        } else if let c = zdroj.chyba { Prazdno(znak: "calendar.badge.exclamationmark", text: c) }
        else { ProgressView().padding(.top, 40) }
    }
    private func nadpis(_ d: Date) -> some View { Nadpis(abs(Cas.dnu(od: v.ted(), do: d)) <= 1 ? "\(Cas.den(d, v.ted())) \(Cas.datum(d))" : Cas.den(d, v.ted())) }
    @ViewBuilder private func denni(_ u: [Udalost], _ uplne: Bool) -> some View {
        let osa = Osa(u, den: den, ted: v.ted())
        if osa.bloky.isEmpty || osa.nejvicSloupcu > 3 || pismo.isAccessibilitySize { seznam(u, den, uplne) }
        else {
            let cele = u.filter(\.celyDen)
            if !cele.isEmpty { seznam(cele, den, uplne) }
            Karta { OsaDne(osa: osa, dnesni: den == dnes, ted: v.ted()) { otevrena = $0 } }
        }
    }
    @ViewBuilder private func seznam(_ u: [Udalost], _ d: Date, _ uplne: Bool) -> some View {
        if u.isEmpty { Text(uplne ? "Nic v plánu" : "Nic, o čem by server věděl").font(.subheadline).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity, alignment: .leading) }
        else { Karta { VStack(alignment: .leading, spacing: 4) { ForEach(u) { x in Button { otevrena = x } label: { radek(x, d) }.buttonStyle(.plain) } } } }
    }
    private func radek(_ x: Udalost, _ d: Date) -> some View {
        let r = pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        return HStack(spacing: 12) {
            Capsule().fill(Barva.kalendare(x.druh)).frame(width: 4)
            r {
                Text(x.celyDen ? "celý\u{a0}den" : x.od < d ? "od\u{a0}včera" : Cas.hodiny(x.od)).monospacedDigit().foregroundStyle(Barva.slabsi).frame(minWidth: 46, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Cesky.nelamat(x.titulek)).foregroundStyle(Barva.text).multilineTextAlignment(.leading)
                    let p = [x.konec, x.stranka, x.trenink, x.misto].compactMap { $0 }
                    if !p.isEmpty { Text(p.joined(separator: " · ")).font(.caption).foregroundStyle(Barva.slabsi).multilineTextAlignment(.leading) }
                    if x.neovereno { StitekNeovereno() }
                    if x.zapis != nil { Label("čeká na odeslání", systemImage: "clock.arrow.circlepath").font(.caption).foregroundStyle(Barva.pozor) }
                }
            }
            Spacer(minLength: 4)
            if let s = x.vydani(v.ted()) { Label(s.slovo, systemImage: s.znak).font(.caption.weight(.semibold)).foregroundStyle(s.barva).labelStyle(.titleAndIcon) }
        }
        .font(.subheadline).fixedSize(horizontal: false, vertical: true).frame(minHeight: 44).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}

extension StavVydani {
    var znak: String { switch self { case .vyslo: return "checkmark.circle.fill"; case .ceka: return "clock"; case .nevyslo: return "xmark.octagon.fill"; case .nevim: return "questionmark.circle" } }
    var barva: Color { switch self { case .vyslo: return Barva.ok; case .ceka: return Barva.slabsi; case .nevyslo: return Barva.chyba; case .nevim: return Barva.nevim } }
}
private struct StitekNeovereno: View {
    var body: some View { Text("neověřeno").font(.caption2.weight(.semibold)).foregroundStyle(Barva.slabsi).padding(.horizontal, 7).padding(.vertical, 2).background(Barva.plocha2, in: Capsule()) }
}

private struct OsaDne: View {
    let osa: Osa, dnesni: Bool, ted: Date
    let klepnuto: (Udalost) -> Void
    @ScaledMetric(relativeTo: .caption) private var hodina: CGFloat = 76
    private let leva: CGFloat = 44
    private func y(_ m: Int) -> CGFloat { CGFloat(m - osa.prvni * 60) / 60 * hodina }
    var body: some View {
        GeometryReader { g in
            let w = g.size.width - leva
            ZStack(alignment: .topLeading) {
                ForEach(osa.prvni...osa.posledni, id: \.self) { h in
                    HStack(spacing: 6) { Text("\(h):00").font(.caption2).monospacedDigit().foregroundStyle(Barva.slabsi).frame(width: leva - 8, alignment: .trailing); Rectangle().fill(Barva.okraj).frame(height: 0.5) }
                        .frame(height: 14).offset(y: y(h * 60) - 7).accessibilityHidden(true)
                }
                ForEach(osa.bloky, id: \.u.id) { b in
                    let s = w / CGFloat(b.sloupcu)
                    Button { klepnuto(b.u) } label: { blok(b) }.buttonStyle(.plain)
                        .frame(width: s - 3, height: max(y(b.do) - y(b.od) - 2, 20)).offset(x: leva + s * CGFloat(b.sloupec), y: y(b.od) + 1)
                }
                if dnesni {
                    let m = Cas.kalendar.component(.hour, from: ted) * 60 + Cas.kalendar.component(.minute, from: ted)
                    HStack(spacing: 0) { Circle().frame(width: 8, height: 8); Rectangle().frame(height: 1.5) }.foregroundStyle(Barva.chyba)
                        .offset(x: leva - 4, y: y(m) - 4).frame(width: w + 4, height: 8, alignment: .leading).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
        }
        .frame(height: CGFloat(osa.posledni - osa.prvni) * hodina + 8).padding(.top, 6)
    }
    private func blok(_ b: Osa.Blok) -> some View {
        let u = b.u, barva = Barva.kalendare(u.druh)
        return HStack(alignment: .top, spacing: 6) {
            Capsule().fill(barva).frame(width: 3)
            VStack(alignment: .leading, spacing: 1) {
                Text(Cesky.nelamat(u.titulek)).font(.caption.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(b.do - b.od > 50 ? 2 : 1)
                HStack(spacing: 4) {
                    if let s = u.vydani(ted) { Image(systemName: s.znak).foregroundStyle(s.barva).accessibilityLabel(s.slovo) }
                    Text(([Cas.hodiny(u.od)] + [b.sloupcu < 3 ? u.stranka ?? u.trenink : nil, b.sloupcu < 2 ? u.misto : nil].compactMap { $0 }).joined(separator: " · ")).lineLimit(1)
                }.font(.caption2).foregroundStyle(Barva.slabsi)
                if u.neovereno, b.do - b.od >= 45 { StitekNeovereno() }
                if u.zapis != nil { Label("čeká na odeslání", systemImage: "clock.arrow.circlepath").font(.caption2).foregroundStyle(Barva.pozor).lineLimit(1) }
            }
            Spacer(minLength: 0)
        }
        .padding(4).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(barva.opacity(0.13), in: RoundedRectangle(cornerRadius: 7, style: .continuous)).clipped()
        .overlay { if u.neovereno { RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(barva.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])) } }
        .contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}

private struct DetailUdalosti: View {
    let u: Udalost
    @EnvironmentObject var v: Velin
    @Environment(\.dismiss) private var zavri
    @State private var uprava: UpravaUdalosti.Co?
    @State private var smazat = false
    private var zapis: ZapisKalendare? { u.zapis.flatMap { k in v.zapisy.first { $0.klic == k } } }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Cesky.nelamat(u.titulek)).font(.title2.weight(.bold)).foregroundStyle(Barva.text)
                    Label(kdy, systemImage: "clock")
                    if let s = u.stranka { Label(s, systemImage: "rectangle.stack") }
                    if let t = u.trenink { Label(t, systemImage: "figure.hockey") }
                    if let m = u.misto { Label(m, systemImage: "mappin.and.ellipse") }
                    if let p = u.poznamka { Label(Cesky.nelamat(p), systemImage: "text.alignleft") }
                    if let s = u.vydani(v.ted()) { Label(s.slovo.prefix(1).uppercased() + s.slovo.dropFirst(), systemImage: s.znak).foregroundStyle(s.barva) }
                    if u.neovereno { Label("Neověřeno: termín je odhad podle opakování, nikdo ho nepotvrdil.", systemImage: "questionmark.circle").foregroundStyle(Barva.pozor) }
                    if let o = u.opakovani { Label(o.popis, systemImage: "repeat") }
                    if let m = u.pripomenuti { Label("Připomenout: " + UpravaUdalosti.predem(m).lowercased(), systemImage: "bell") }
                    Label(u.druh.nazev, systemImage: "circle.fill").foregroundStyle(Barva.kalendare(u.druh))
                    if let z = zapis {
                        Label("Čeká na odeslání, zatím je to jen v telefonu.", systemImage: "clock.arrow.circlepath").foregroundStyle(Barva.pozor)
                        if z.jdePrepsat {
                            Button("Upravit") { uprava = .zapis(z) }.buttonStyle(Tlacitko(siroke: true))
                            Button("Zahodit změnu", role: .destructive) { v.zahodZapis(z); zavri() }.buttonStyle(Tlacitko(siroke: true))
                        }
                    } else if u.upravit, v.jdeZapsatKalendar {
                        Button("Upravit") { uprava = .udalost(u) }.buttonStyle(Tlacitko(hlavni: true, siroke: true))
                        Button("Smazat", role: .destructive) { smazat = true }.buttonStyle(Tlacitko(siroke: true))
                            .confirmationDialog("Smazat událost?", isPresented: $smazat, titleVisibility: .visible) {
                                if u.opakovani != nil { Button("Smazat jen tuhle", role: .destructive) { smaz(false) }; Button("Smazat všechny", role: .destructive) { smaz(true) } }
                                else { Button("Smazat", role: .destructive) { smaz(true) } }
                                Button("Zpět", role: .cancel) {}
                            } message: { Text("Vrátit ji jde 30 dní v nabídce Smazané události.") }
                    }
                }
                .foregroundStyle(Barva.text).frame(maxWidth: .infinity, alignment: .leading).padding(20).sklo().padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Pozadi()).toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Hotovo") { zavri() } } }
        }.presentationDetents([.medium, .large])
        .sheet(item: $uprava) { UpravaUdalosti($0, hotovo: { zavri() }).zakryt(list: true) }
        .onChange(of: v.zavriListy) { zavri() }
    }
    private func smaz(_ vse: Bool) { v.zapis(.smazat(u, vse: vse)); zavri() }
    private var kdy: String {
        let d = Cas.den(u.od, v.ted()), k = abs(Cas.dnu(od: v.ted(), do: u.od)) <= 1 ? "\(d) \(Cas.datum(u.od))" : d
        return ([k, u.celyDen ? "celý den" : Cas.hodiny(u.od)] + [u.konec].compactMap { $0 }).joined(separator: " · ")
    }
}
