import SwiftUI

struct PrehledView: View {
    @Environment(Velin.self) var v
    @EnvironmentObject var cesty: Cesty
    @Namespace private var prostor
    @Environment(\.dynamicTypeSize) private var pismo

    @State private var uprava: [Dil]?
    @State private var zacatek: [Dil] = []
    @State private var podrzel = false
    @State private var mesto = false
    static var otevriUpravu = false

    var body: some View {
        if let u = uprava {
            UpravaDnes(dily: Binding(get: { uprava ?? u }, set: { uprava = $0 }), sloupcu: sloupcu,
                       hotovo: { let d = uprava ?? u; if d != zacatek { v.ulozDnes(Rozlozeni.kUlozeni(d, zacatek: zacatek, puvodni: v.dnes.rozlozeni, domeny: v.domeny + (v.stareDnes ? [] : [Rozlozeni.znackaDomu]))) }; withAnimation(.snappy) { uprava = nil } },
                       vychozi: { v.ulozDnes(nil); withAnimation(.snappy) { uprava = nil } },
                       zrus: { withAnimation(.snappy) { uprava = nil } })
                .transition(.opacity).onChange(of: v.zavriListy) { uprava = nil }.task { await v.obnovPracovniky() }
        } else { obrazovka.transition(.opacity) }
    }
    private var obrazovka: some View {
        NavigationStack(path: $cesty.dnes) {
            Group { if v.bezPlochy { dlazdice } else { PlochaView(otevri: otevriZPlochy).background(Pozadi()) } }
            .navigationTitle("Domů").toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Domena.ID.self) { DomenaView(id: $0).rozvinuto("domena:" + $0) }
            .cile()
        }
        .environment(\.prostor, prostor).environment(\.podrzeno, $podrzel).sensoryFeedback(.impact(weight: .light), trigger: cesty.dnes.count)
        .onAppear(perform: cil).onChange(of: v.cil) { cil() }
        .sheet(isPresented: $mesto) { VyberMesta().zakryt(list: true) }.onChange(of: v.zavriListy) { mesto = false }
        .onAppear { if Self.otevriUpravu { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { zacniUpravu(nil) } } }
        .task(id: v.penizeZive) { await v.obnovUcty() }
        .task { if v.bezPlochy, !v.stareDnes || v.dilyDnes.contains(where: { $0.id == "vic:oblasti" }) { await v.obnovPosledni() } }
        .task { let d = Set(v.dilyDnes.map(\.id)); if d.contains("vic:rutiny") { await v.obnovRutiny() }; if d.contains("vic:vysledky") { await v.obnovVysledky() }; if d.contains("vic:email") { await v.obnovEmaily() }; if d.contains(where: { $0.hasPrefix("clovek:") || $0 == "domena:lide" }) { await v.obnovPracovniky() } }
        .task { while !Task.isCancelled { let t = v.ted(); await v.obnovKalendar(t); if let z = Cas.kalendar.date(byAdding: .day, value: v.stareDnes ? 1 : 10, to: t), Mrizka.klic(z) != Mrizka.klic(t) { await v.obnovKalendar(z) }; if !v.bezPlochy { let d = v.plochaDomu.ids; if d.contains("vic:email") { await v.obnovEmaily() }; if d.contains("vic:rutiny") { await v.obnovRutiny() } }; try? await Task.sleep(for: .seconds(180)) } }
    }
    private var dlazdice: some View {
            ScrollView {
                TimelineView(.periodic(from: .now, by: 30)) { _ in
                    VStack(spacing: 16) {
                        if PruhRozhodni.je(v) { PruhRozhodni() }
                        hlavicka.onAppear { HlidacStartu.spolecny.obsah() }
                        if let x = v.obnova { Karta { KartaObnovy(x: x) } }
                        ForEach(v.cekajiciTelefony) { t in Karta { KartaTelefonu(t: t) } }
                        if v.stareDnes { mozaika } else { domu }
                        Button { zacniUpravu(nil) } label: { Label("Upravit", systemImage: "square.grid.2x2") }.buttonStyle(Textove()).font(.footnote).foregroundStyle(Barva.slabsi)
                    }
                    .padding(.horizontal, 16).padding(.bottom, 20)
                }
            }
            .mekkyDole().background(Pozadi())
            .refreshable { await v.obnovPrehled() }
    }
    private func cil() {
        switch v.cil {
        case .domena("treninky")? where v.otevriHokej(): v.cil = nil
        case .domena(let id)?: cesty.dnes = NavigationPath([id]); v.cil = nil
        case .pocasi?: cesty.dnes = NavigationPath(); cesty.dnes.append(PocasiAppka()); v.cil = nil
        case .prehled?: if cesty.dnes.isEmpty { v.domuNahoru += 1 } else { cesty.dnes = NavigationPath() }; v.cil = nil
        default: break
        }
    }

    private var nadpis: String {
        if v.zdravi.neumi && v.spojeno { return "Přehled" }
        if !v.zkuseno && !v.spojeno { return "Připojuji se…" }
        if v.chybaServeru != nil { return "Server hlásí chybu" }
        if !v.spojeno { return "Server se neozývá" }
        let p: String
        switch Cas.kalendar.component(.hour, from: v.ted()) { case 4..<9: p = "Dobré ráno"; case 9..<11: p = "Dobré dopoledne"; case 11..<13: p = "Dobré poledne"; case 13..<18: p = "Dobré odpoledne"; case 18..<22: p = "Dobrý večer"; default: p = "Dobrou noc" }
        return Soukrome.osloveni.isEmpty ? p : p + ", " + Soukrome.osloveni
    }
    private func ceka(_ s: Souhrn) -> Text {
        let n = v.cekaNaTebe, jede = s.celkem == .ok
        guard n > 0 else { return Text(!v.vOkneZname ? "Tady na tebe nic nečeká." : s.jede && s.ztisenych == 0 ? "Nic na tebe nečeká, všechno jede." : jede ? "Nic na tebe nečeká, hlídané věci jedou." : "Nic na tebe nečeká.") }
        let cim = v.keSchvaleni.first.map { $0.oVideu ? ", začni videem" : $0.oKreditech ? ", začni kredity" : ", začni otázkou" } ?? ", jen v okně na PC"
        return Text("\((2...4).contains(n) ? "Čekají" : "Čeká") na tebe ") + Text(Cesky.pocet(n, "věc", "věci", "věcí")).fontWeight(.bold).foregroundColor(Barva.text) + Text(cim + "." + (s.jede && s.ztisenych == 0 ? " Všechno ostatní jede." : jede ? " Hlídané věci jedou." : ""))
    }
    private var hlavicka: some View {
        let s = v.souhrn
        return VStack(alignment: .leading, spacing: 4) {
            Text(Cas.denDatum(v.ted())).font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi).padding(.trailing, lupa ? 60 : 0)
            Text(nadpis).font(.largeTitle.weight(.bold)).tracking(-0.6).foregroundStyle(Barva.text).padding(.trailing, lupa ? 54 : 0).lineLimit(pismo.isAccessibilitySize ? 3 : 1).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
            if v.zdravi.neumi && v.spojeno { veta("Hlídání stavu se teprve chystá", "hourglass", Barva.nevim); drobne("Otázky, úkoly a chat už fungují.") }
            else if !v.zkuseno && !v.spojeno {
                HStack(spacing: 10) { ProgressView(); if let k = v.zdravi.kdy ?? v.prehledKdy { drobne("Zatím vidíš stav \(Cas.stari(k, v.ted())).") } }
            } else if let c = v.chybaServeru { veta(c, "exclamationmark.triangle.fill", Barva.chyba) }
            else {
                if v.spojeno {
                    if s.celkem == .chyba { if !jednaChyba(s) { veta(s.nadpis, s.celkem.znak, Barva.chyba) } }
                    else if s.celkem != .ok { drobne(s.nadpis + (s.problemy.isEmpty ? "." : ": " + s.problemy.prefix(3).map { DilDnes.nazev("domena:" + $0, v) }.joined(separator: ", ") + (s.problemy.count > 3 ? " a další." : "."))) }
                    if !kartaCeka { ceka(s).font(.body).foregroundStyle(Barva.slabsi).lineSpacing(2) }
                }
                if v.spojeno, s.celkem == .chyba, let d = v.zdravi.data?.domeny.first(where: { $0.id == s.problemy.first }) {
                    NavigationLink(value: d.id) { Text("\(jednaChyba(s) ? Text("\(Image(systemName: "xmark.octagon.fill")) ").foregroundStyle(Barva.chyba) : Text(""))\(Text(Cesky.porrez(d.nazev)).foregroundStyle(Barva.text).fontWeight(.medium)): \(duvod(d, v.stav(d), v.ted()))").font(.subheadline).foregroundStyle(Barva.slabsi).multilineTextAlignment(.leading).lineLimit(4).frame(minHeight: 32).contentShape(Rectangle()) }.buttonStyle(.plain)
                }
                if let p = pod(s) { drobne(p) }
                if !v.spojeno { Button("Zkusit znovu") { Task { await v.obnovPrehled() } }.buttonStyle(Tlacitko(hlavni: true)).padding(.top, 8) }
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4).padding(.top, 10).padding(.bottom, 4)
            .overlay(alignment: .topTrailing) {
                if lupa { NavigationLink(value: Hledat()) { Image(systemName: "magnifyingglass").font(.system(size: 18, weight: .semibold)).foregroundStyle(Barva.text).frame(width: 44, height: 44).background(Barva.pruh, in: Circle()) }.buttonStyle(Stisk()).accessibilityLabel("Hledat ve všem").padding(.top, 14) }
            }
    }
    private var lupa: Bool { v.umi.contains("hledani") }
    private var kartaCeka: Bool { v.cekaNaTebe > 0 && v.dilyDnes.contains { $0.id == "vec:ceka" && $0.velikost == .velka } }
    private func jednaChyba(_ s: Souhrn) -> Bool { s.celkem == .chyba && v.zdravi.data?.domeny.filter { s.problemy.contains($0.id) && v.stav($0) == .chyba }.count == 1 }
    private func veta(_ t: String, _ znak: String, _ b: Color, _ pismo: Color = Barva.text) -> some View { Label { Text(t).foregroundStyle(pismo) } icon: { Image(systemName: znak).foregroundStyle(b) }.font(.title3.weight(.medium)) }
    private func drobne(_ t: String) -> some View { Text(t).font(.subheadline).foregroundStyle(Barva.slabsi) }
    private func pod(_ s: Souhrn) -> String? {
        var c: [String] = []
        if !v.spojeno { c.append("Je zapnutý Tailscale?"); if let k = v.zdravi.kdy ?? v.prehledKdy { c.append("Poslední stav \(Cas.stari(k, v.ted())).") } }
        if let r = v.cekajiRozhodnuti { c.append(r) }
        if v.zastaveno { c.append("Agenti Kanceláře stojí\(v.zastavenoOd.map { " (zastaveno \(Cas.stari($0, v.ted())))" } ?? ""), dokud je v chatu nespustíš.") }
        if let n = v.zdravi.data?.nehlidane, !n.isEmpty { c.append("Zatím se nehlídá: \(n.joined(separator: ", ")).") }
        else if v.spojeno, v.zdravi.data != nil, v.zdravi.data?.nehlidane == nil { c.append("Server zatím nehlídá všechno.") }
        if v.zdravi.data?.pcSpi == true { c.append("PC spí" + (v.zdravi.data?.dataZ.map { ", poslední data z něj: \(Cas.stari($0, v.ted()))." } ?? ".")) }
        if s.ztisenych > 0 { c.append("Ztišené: \(s.ztisenych).") }
        return c.isEmpty ? nil : c.joined(separator: " ")
    }

    private var sloupcu: Int { !v.stareDnes ? (pismo.isAccessibilitySize ? 1 : 2) : pismo.isAccessibilitySize ? 2 : pismo > .xLarge ? 4 : 5 }
    private var mozaika: some View {
        VStack(spacing: 14) {
            ForEach(Rozlozeni.skupiny(v.dilyDnes.filter { DilDnes.jeCo($0, v) }, sloupcu: sloupcu)) { s in
                if s.posuvna {
                    ScrollView(.horizontal, showsIndicators: false) { HStack(alignment: .top, spacing: 10) { ForEach(s.dily) { dil($0).frame(width: sirkaIkony) } }.padding(.horizontal, 16) }.padding(.horizontal, -16)
                } else { Mozaika(sloupcu: sloupcu) { ForEach(s.dily) { d in dil(d).layoutValue(key: Mozaika.Sirka.self, value: d.velikost) } } }
            }
        }
    }
    private var domu: some View {
        Mozaika(sloupcu: sloupcu, mezera: 12) {
            ForEach(v.dilyDnes.filter { DlazdiceDomu.jeCo($0, v) }) { d in
                DlazdiceDomu(d: d, otevri: { otevri(d) }, smi: { if podrzel { podrzel = false; return false }; return true })
                    .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in podrzel = true; zacniUpravu(d.id) })
                    .accessibilityAction(named: "Upravit Dnes") { zacniUpravu(d.id) }
                    .layoutValue(key: Mozaika.Sirka.self, value: DlazdiceDomu.sirka(d))
            }
        }
    }
    private var sirkaIkony: CGFloat { (UIScreen.main.bounds.width - 32) / (CGFloat(sloupcu) + (pismo.isAccessibilitySize ? 0.3 : -0.35)) - 10 }
    private func dil(_ d: Dil) -> some View {
        Group {
            if d.id == "vec:ceka", d.velikost == .velka { DilDnes(d: d) }
            else { Button { otevri(d) } label: { if d.velikost == .mala { DilDnes(d: d) } else { DilDnes(d: d).rozvin(d.id, d.velikost == .velka ? 26 : 22) } }.buttonStyle(Stisk()) }
        }
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in podrzel = true; zacniUpravu(d.id) })
        .accessibilityAction(named: "Upravit Dnes") { zacniUpravu(d.id) }
    }
    private func otevriZPlochy(_ id: String) {
        let d = Dil(id: id, velikost: .mala)
        switch (d.druh, d.klic) {
        case ("agent", let k): cesty.dnes.append(Mistnost(jmeno: k))
        case ("domena", "treninky") where v.otevriHokej(), ("widget", "hokej") where v.otevriHokej(): break
        case ("domena", let k): cesty.dnes.append(k)
        case ("vec", "ugc"): cesty.dnes.append(UgcAppka())
        case ("vec", "agenti"): cesty.dnes.append(AgentiAppka())
        case ("vec", "hledat"): cesty.dnes.append(Hledat())
        case ("vec", "schvalit"): v.zalozka = .schvalit
        case ("widget", "ceka"): if let o = v.keSchvaleni.first { v.cil = .otazka(o.id) }; v.zalozka = .schvalit
        case ("widget", "pocasi"): if PocasiStav.spolecny.mesto == nil { mesto = true } else { cesty.dnes.append(PocasiAppka()) }
        case ("widget", "hokej"): cesty.dnes.append("treninky")
        case ("widget", _): v.zalozka = .kalendar
        default: otevri(d)
        }
    }
    private func otevri(_ d: Dil) {
        if podrzel { podrzel = false; return }
        switch d.druh {
        case "domena" where d.klic == "treninky" && v.otevriHokej(): break
        case "domena":
            if !v.stareDnes, DlazdiceDomu.agentni(d.klic), v.zdravi.data?.domeny.first(where: { $0.id == d.klic }).map({ v.stav($0) }) == .ok { cesty.dnes.append(Vic.prace) } else { cesty.dnes.append(d.klic) }
        case "vic": if let x = Vic(rawValue: d.klic) { cesty.dnes.append(x) }
        case "clovek": if v.domeny.contains("lide") { cesty.dnes.append("lide") } else { cesty.dnes.append(Vic.prace) }
        case "oblast": cesty.dnes.append(Slozka(id: d.klic))
        case "stranka": cesty.dnes.append(Stranka(id: d.klic))
        default: switch d.klic { case "ceka": v.zalozka = .schvalit; case "kalendar": v.zalozka = .kalendar; default: cesty.dnes.append(Vic.ucty) }
        }
    }
    private func zacniUpravu(_ id: String?) {
        guard uprava == nil else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        zacatek = v.dilyDnes
        withAnimation(.snappy) { uprava = zacatek }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { podrzel = false }
    }
}

struct UpravaDnes: View {
    @Binding var dily: [Dil]
    let sloupcu: Int, hotovo: () -> Void, vychozi: () -> Void, zrus: () -> Void
    @Environment(Velin.self) var v
    @State private var tazeny: String?
    @State private var vybrany: String?
    @State private var velikost = Velikost.mala
    @State private var ptaSe = false
    @Environment(\.accessibilityReduceMotion) private var bezPohybu
    @Environment(\.dynamicTypeSize) private var pismo
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Zrušit", action: zrus).buttonStyle(Textove())
                Spacer()
                Button { ptaSe = true } label: { Label("Výchozí", systemImage: "arrow.uturn.backward") }.buttonStyle(Textove())
                Spacer()
                Button("Hotovo", action: hotovo).buttonStyle(Tlacitko(hlavni: true, vyska: 44))
            }.padding(.horizontal, 16).padding(.top, 6).dynamicTypeSize(...DynamicTypeSize.xxLarge)
            ScrollView {
                VStack(alignment: .leading, spacing: 2) { Text("Uprav si Dnes").font(.largeTitle.weight(.bold)); Text("Podrž a přetáhni. Klepnutím vybereš velikost.").font(.subheadline).foregroundStyle(Barva.slabsi) }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.bottom, 14)
                Mozaika(sloupcu: sloupcu, mezera: 11) {
                    ForEach(dily) { d in dil(d).layoutValue(key: Mozaika.Sirka.self, value: v.stareDnes ? d.velikost : DlazdiceDomu.sirka(d)) }
                }.padding(.horizontal, 16).padding(.bottom, 20).animation(.snappy, value: dily)
            }
            pridat
        }
        .background(Pozadi())
        .onDrop(of: [.text], isTargeted: nil) { _ in tazeny = nil; return true }
        .confirmationDialog("Vrátit výchozí rozložení?", isPresented: $ptaSe, titleVisibility: .visible) { Button("Vrátit výchozí", role: .destructive, action: vychozi); Button("Zpět", role: .cancel) {} }
        .sensoryFeedback(.selection, trigger: dily)
        .onAppear { v.bezListy = true }.onDisappear { v.bezListy = false }
    }
    private func dil(_ d: Dil) -> some View {
        vzhled(d)
            .overlay(alignment: .topLeading) { ubrat(d) }
            .modifier(Chveni(jede: !bezPohybu && tazeny == nil, posun: d.id.count % 2 == 0))
            .opacity(tazeny == d.id ? 0.35 : 1).contentShape(Rectangle())
            .onTapGesture { vyber(d) }
            .onDrag { tazeny = d.id; return NSItemProvider(object: d.id as NSString) }
            .onDrop(of: [.text], delegate: Presun(na: d.id, dily: $dily, tazeny: $tazeny))
            .accessibilityAction(named: "Posunout dopředu") { posun(d, -1) }.accessibilityAction(named: "Posunout dozadu") { posun(d, 1) }
    }
    private func vyber(_ d: Dil) {
        tazeny = nil; vybrany = vybrany == d.id ? nil : d.id
        if vybrany != nil { velikost = v.stareDnes ? d.velikost : DlazdiceDomu.sirka(d) }
    }
    private func vzhled(_ d: Dil) -> some View {
        Group { if !v.stareDnes { if d.id == "vec:ceka" { Prazdny(d: d, siroky: true, pod: v.cekaNaTebe > 0 ? "teď \(Cesky.pocet(v.cekaNaTebe, "věc", "věci", "věcí"))" : nil) } else if DlazdiceDomu.jeCo(d, v) { DlazdiceDomu(d: d, upravuje: true) } else { Prazdny(d: d, siroky: true) } } else if DilDnes.jeCo(d, v) { DilDnes(d: d) } else { Prazdny(d: d) } }
            .allowsHitTesting(false)
            .overlay { if vybrany == d.id { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Barva.akcent, lineWidth: 2.5) } }
    }
    private func ubrat(_ d: Dil) -> some View {
        Button { dily.removeAll { $0.id == d.id }; if vybrany == d.id { vybrany = nil } } label: { Image(systemName: "minus").font(.system(size: 12, weight: .heavy)).foregroundStyle(Barva.naBarve).frame(width: 24, height: 24).background(Barva.hlavni, in: Circle()).overlay { Circle().stroke(Barva.plocha, lineWidth: 2) }.frame(width: 44, height: 44).contentShape(Rectangle()) }
            .buttonStyle(.plain).offset(x: -16, y: -16).accessibilityLabel("Ubrat \(DilDnes.nazev(d.id, v))")
    }
    private func posun(_ d: Dil, _ o: Int) { if let i = dily.firstIndex(of: d), dily.indices.contains(i + o) { dily = Rozlozeni.presun(dily, d.id, na: dily[i + o].id) } }
    private var pridat: some View {
        VStack(spacing: 12) {
            HStack {
                Text(vybrany.map { DilDnes.nazev($0, v) } ?? "Přidat").font(.title3.weight(.semibold)).lineLimit(1)
                Spacer()
                Picker("Velikost", selection: $velikost) { if v.stareDnes { ForEach(Velikost.allCases) { Text($0.nazev).tag($0) } } else { Text("Malá").tag(Velikost.mala); Text("Široká").tag(Velikost.velka) } }.pickerStyle(.segmented).frame(maxWidth: 230)
                    .onChange(of: velikost) { _, n in if let i = dily.firstIndex(where: { $0.id == vybrany }), v.stareDnes || DlazdiceDomu.sirka(dily[i]) != n { dily[i].velikost = n } }
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: !v.stareDnes ? (pismo.isAccessibilitySize ? 2 : 4) : sloupcu > 4 ? 4 : sloupcu), spacing: 10) {
                    ForEach(nabidka, id: \.self) { id in
                        Button { withAnimation(.snappy) { dily.append(Dil(id: id, velikost: velikost)); vybrany = nil } } label: {
                            VStack(spacing: 6) { ObrazDilu(id: id, strana: 50); Text(DilDnes.nazev(id, v)).font(.footnote.weight(.medium)).lineLimit(1).minimumScaleFactor(0.72) }.foregroundStyle(Barva.text)
                                .padding(.vertical, 6).frame(maxWidth: .infinity).contentShape(Rectangle())
                                .overlay(alignment: .top) { Image(systemName: "plus.circle.fill").symbolRenderingMode(.palette).foregroundStyle(Barva.naBarve, Barva.akcent).font(.system(size: 20)).offset(x: 24, y: 0) }
                        }.buttonStyle(Stisk()).accessibilityLabel("Přidat \(DilDnes.nazev(id, v))")
                    }
                }.padding(.top, 5).padding(.horizontal, 3)
                if nabidka.isEmpty { Text("Všechno už na Dnes je.").font(.subheadline).foregroundStyle(Barva.slabsi).padding(.vertical, 24) }
            }.frame(height: v.stareDnes ? 200 : 160)
        }
        .padding(.horizontal, 16).padding(.top, 16)
        .background { UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous).fill(Barva.plocha).shadow(color: .black.opacity(0.1), radius: 16, y: -4).ignoresSafeArea(edges: .bottom) }
    }
    private var nabidka: [String] {
        let ma = Set(dily.map(\.id)), stranky = Set(DilDnes.udalosti(v).compactMap(\.stranka)).sorted()
        var vse: [String] = Vic.vse(v).map { "vic:" + $0.rawValue }
        vse += ["vec:ceka", "vec:kalendar", "vec:platby", "vec:vyuziti"]
        vse += v.domeny.map { "domena:" + $0 }
        vse += (v.pracovnici.data ?? []).map { "clovek:" + $0.jmeno }
        vse += stranky.map { "stranka:" + $0 }
        vse += (v.oblasti.data ?? []).map { "oblast:" + $0.id }
        return vse.filter { !ma.contains($0) }
    }
}
private struct Prazdny: View {
    let d: Dil
    var siroky = false
    var pod: String?
    @Environment(Velin.self) var v
    var body: some View {
        HStack(spacing: 10) { ObrazDilu(id: d.id); if siroky || d.velikost != .mala { VStack(alignment: .leading) { Text(DilDnes.nazev(d.id, v)).font(.subheadline.weight(.semibold)); Text(pod ?? "ukáže se, až něco bude").font(.footnote).foregroundStyle(Barva.slabsi) }; Spacer(minLength: 0) } }
            .foregroundStyle(Barva.text).padding(11).frame(maxWidth: .infinity, maxHeight: .infinity).sklo(22)
    }
}
private struct Presun: DropDelegate {
    let na: String
    @Binding var dily: [Dil]
    @Binding var tazeny: String?
    func dropEntered(info: DropInfo) { if let t = tazeny { dily = Rozlozeni.presun(dily, t, na: na) } }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool { tazeny = nil; return true }
}
private struct Chveni: ViewModifier {
    let jede: Bool, posun: Bool
    func body(content: Content) -> some View {
        if jede { content.phaseAnimator([false, true]) { o, p in o.rotationEffect(.degrees((p == posun) ? 0.7 : -0.7)) } animation: { _ in .easeInOut(duration: 0.16) } } else { content }
    }
}

extension Domena {
    var znak: String { Soukrome.znaky[id] ?? "square.grid.2x2.fill" }
}
func duvod(_ d: Domena, _ s: StavKarty, _ ted: Date) -> String {
    if s == .nevim, d.stav != .nevim { return "Nevím, naposledy " + (d.dataZ.map { Cas.stari($0, ted) } ?? "neznámo kdy") }
    return Cesky.nelamat(d.duvod.isEmpty ? s.slovo : d.duvod)
}
struct DomenaView: View {
    let id: String
    @Environment(Velin.self) var v
    var jenStav = false
    private var dm: Domena? { v.zdravi.data?.domeny.first { $0.id == id } }
    private var hokej: Bool { !jenStav && id == "treninky" && (v.umi.contains("hokej") || v.treninky.data != nil) }
    var body: some View {
        Group { if hokej { HokejView(d: dm) } else { stav } }
            .hlavicka(.domena(id), Soukrome.kratce[id] ?? dm?.nazev ?? "", dm.map { v.stav($0).slovo }, tecka: dm.flatMap { v.stav($0) == .chyba ? Barva.chyba : nil })
    }
    private var stav: some View {
        ScrollView {
            if let d = dm {
                let ted = v.ted(), s = v.stav(d)
                Karta { VStack(alignment: .leading, spacing: 14) {
                    if s == .chyba { Label(s.slovo, systemImage: s.znak).font(.title2.weight(.bold)).foregroundStyle(Barva.chyba) } else { Text(s.slovo.prefix(1).uppercased() + s.slovo.dropFirst()).font(.title2.weight(.bold)).foregroundStyle(Barva.text) }
                    Text(duvod(d, s, ted)).font(.body)
                    if let c = d.dataZ { Text("Stav \(Cas.stari(c, ted))").font(.footnote).foregroundStyle(Barva.slabsi) }
                    if d.ztisena(ted), let k = d.ztisenoDo { Label("Ztišeno do \(Cas.den(k, ted).lowercased()) \(Cas.hodiny(k))", systemImage: "bell.slash").font(.footnote) }
                    Zalomeni {
                        Button("Předat Porrezovi") { v.predejJarvisovi(d) }.buttonStyle(Tlacitko(hlavni: true))
                        Button("Ověřit znovu") { Task { await v.over(d) } }.buttonStyle(Tlacitko())
                        if d.ztisena(ted) { Button("Zrušit ztišení") { Task { await v.ztis(d, nil) } }.buttonStyle(Tlacitko()) }
                        else {
                            Menu("Ztišit") {
                                Button("Na hodinu") { Task { await v.ztis(d, v.ted().addingTimeInterval(3600)) } }
                                Button("Do rána") { Task { await v.ztis(d, rano(v.ted())) } }
                                Button("Na týden") { Task { await v.ztis(d, v.ted().addingTimeInterval(7 * 86400)) } }
                            }.buttonStyle(Tlacitko())
                        }
                    }
                    Text("„Ověřit znovu“ jen znovu zjistí stav, nic nespustí.").font(.footnote).foregroundStyle(Barva.slabsi)
                } }.padding(16)
                if id == "lide" { SeznamPracovniku().padding(.horizontal, 16).padding(.bottom, 24) }
            } else { Prazdno(znak: "questionmark.circle", text: "Tahle oblast už v přehledu není") }
        }
        .background(Pozadi())
    }
}
func rano(_ ted: Date) -> Date { Cas.kalendar.nextDate(after: ted, matching: DateComponents(hour: 8, minute: 0), matchingPolicy: .nextTime) ?? ted.addingTimeInterval(8 * 3600) }
