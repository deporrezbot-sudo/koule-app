import SwiftUI

struct PrehledView: View {
    @EnvironmentObject var v: Velin
    @EnvironmentObject var cesty: Cesty
    @Namespace private var prostor
    @Environment(\.dynamicTypeSize) private var pismo

    @State private var uprava: [Dil]?
    @State private var zacatek: [Dil] = []
    @State private var podrzel = false
    static var otevriUpravu = false

    var body: some View {
        if let u = uprava {
            UpravaDnes(dily: Binding(get: { uprava ?? u }, set: { uprava = $0 }), sloupcu: sloupcu,
                       hotovo: { let d = uprava ?? u; if d != zacatek { v.ulozDnes(Rozlozeni.kUlozeni(d, zacatek: zacatek, puvodni: v.dnes.rozlozeni, domeny: v.domeny)) }; withAnimation(.snappy) { uprava = nil } },
                       vychozi: { v.ulozDnes(nil); withAnimation(.snappy) { uprava = nil } },
                       zrus: { withAnimation(.snappy) { uprava = nil } })
                .transition(.opacity).onChange(of: v.zavriListy) { uprava = nil }.task { await v.obnovPracovniky() }
        } else { obrazovka.transition(.opacity) }
    }
    private var obrazovka: some View {
        NavigationStack(path: $cesty.dnes) {
            ScrollView {
                TimelineView(.periodic(from: .now, by: 30)) { _ in
                    VStack(spacing: 14) {
                        hlavicka
                        if let x = v.obnova { Karta { KartaObnovy(x: x) } }
                        ForEach(v.cekajiciTelefony) { t in Karta { KartaTelefonu(t: t) } }
                        mozaika
                        Button { zacniUpravu(nil) } label: { Label("Upravit", systemImage: "square.grid.2x2") }.buttonStyle(Textove()).font(.footnote).foregroundStyle(Barva.slabsi)
                    }
                    .padding(.horizontal, 16).padding(.bottom, 20)
                }
            }
            .background(Pozadi())
            .navigationTitle("Dnes").toolbar(.hidden, for: .navigationBar)
            .refreshable { await v.obnovPrehled() }
            .navigationDestination(for: Domena.ID.self) { DomenaView(id: $0).rozvinuto("domena:" + $0) }
            .cile()
        }
        .environment(\.prostor, prostor).sensoryFeedback(.impact(weight: .light), trigger: cesty.dnes.count)
        .onAppear(perform: cil).onChange(of: v.cil) { cil() }
        .onAppear { if Self.otevriUpravu { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { zacniUpravu(nil) } } }
        .task { await v.obnovUcty(); let d = Set(v.dilyDnes.map(\.id)); if d.contains("vic:rutiny") { await v.obnovRutiny() }; if d.contains("vic:vysledky") { await v.obnovVysledky() }; if d.contains("vic:email") { await v.obnovEmaily() }; if d.contains(where: { $0.hasPrefix("clovek:") || $0 == "domena:lide" }) { await v.obnovPracovniky() } }
        .task { while !Task.isCancelled { let t = v.ted(); await v.obnovKalendar(t); if let z = Cas.kalendar.date(byAdding: .day, value: 1, to: t), Mrizka.klic(z) != Mrizka.klic(t) { await v.obnovKalendar(z) }; try? await Task.sleep(for: .seconds(180)) } }
    }
    private func cil() {
        switch v.cil {
        case .domena(let id)?: cesty.dnes = NavigationPath([id]); v.cil = nil
        case .prehled?: cesty.dnes = NavigationPath(); v.cil = nil
        default: break
        }
    }

    private var nadpis: String {
        if v.zdravi.neumi && v.spojeno { return "Přehled" }
        if !v.zkuseno && !v.spojeno { return "Připojuji se…" }
        if v.chybaServeru != nil { return "Server hlásí chybu" }
        if !v.spojeno { return "Server se neozývá" }
        let p: String
        switch Cas.kalendar.component(.hour, from: v.ted()) { case 4..<9: p = "Dobré ráno"; case 9..<11: p = "Dobré dopoledne"; case 11..<13: p = "Dobré poledne"; case 13..<18: p = "Dobré odpoledne"; default: p = "Dobrý večer" }
        return Soukrome.osloveni.isEmpty ? p : p + ",\n" + Soukrome.osloveni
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
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 1) { Text(Cas.denDatum(v.ted())).font(.subheadline.weight(.semibold)).foregroundStyle(Barva.slabsi); Text(nadpis).font(.largeTitle.weight(.bold)).foregroundStyle(Barva.text).lineLimit(2).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader) }
                Spacer(minLength: 8)
                if let d = videaDnes { Kolecko(hotovo: d.0, celkem: d.1) }
            }
            if v.zdravi.neumi && v.spojeno { veta("Hlídání stavu se teprve chystá", "hourglass", Barva.nevim); drobne("Otázky, úkoly a chat už fungují.") }
            else if !v.zkuseno && !v.spojeno {
                HStack(spacing: 10) { ProgressView(); if let k = v.zdravi.kdy ?? v.prehledKdy { drobne("Zatím vidíš stav \(Cas.stari(k, v.ted())).") } }
            } else if let c = v.chybaServeru { veta(c, "exclamationmark.triangle.fill", Barva.pozor) }
            else {
                if v.spojeno {
                    if s.celkem != .ok, !jednaChyba(s) { veta(s.nadpis, s.celkem.znak, Barva.stavu(s.celkem)) }
                    ceka(s).font(.body).foregroundStyle(Barva.slabsi).lineSpacing(2)
                }
                if v.spojeno, s.celkem == .chyba, let d = v.zdravi.data?.domeny.first(where: { $0.id == s.problemy.first }) {
                    NavigationLink(value: d.id) { Text("\(jednaChyba(s) ? Text("\(Image(systemName: "xmark.octagon.fill")) ").foregroundStyle(Barva.chyba) : Text(""))\(Text(d.nazev).foregroundStyle(Barva.text).fontWeight(.medium)): \(duvod(d, v.stav(d), v.ted()))").font(.subheadline).foregroundStyle(Barva.slabsi).multilineTextAlignment(.leading).lineLimit(4).frame(minHeight: 32).contentShape(Rectangle()) }.buttonStyle(.plain)
                }
                if let p = pod(s) { drobne(p) }
                if !v.spojeno { Button("Zkusit znovu") { Task { await v.obnovPrehled() } }.buttonStyle(Tlacitko(hlavni: true)).padding(.top, 8) }
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4).padding(.top, 10).padding(.bottom, 4)
    }
    private func jednaChyba(_ s: Souhrn) -> Bool { s.celkem == .chyba && v.zdravi.data?.domeny.filter { s.problemy.contains($0.id) && v.stav($0) == .chyba }.count == 1 }
    private var videaDnes: (Int, Int)? {
        let u = v[kalendar: Mrizka.klic(v.ted())].data?.dne(v.ted(), .ugc).filter { $0.vydani != nil } ?? []
        return u.isEmpty ? nil : (u.filter { $0.vydani == .vyslo }.count, u.count)
    }
    private func veta(_ t: String, _ znak: String, _ b: Color, _ pismo: Color = Barva.text) -> some View { Label { Text(t).foregroundStyle(pismo) } icon: { Image(systemName: znak).foregroundStyle(b) }.font(.title3.weight(.medium)) }
    private func drobne(_ t: String) -> some View { Text(t).font(.subheadline).foregroundStyle(Barva.slabsi) }
    private func pod(_ s: Souhrn) -> String? {
        var c: [String] = []
        if !v.spojeno { c.append("Je zapnutý Tailscale?"); if let k = v.zdravi.kdy ?? v.prehledKdy { c.append("Poslední stav \(Cas.stari(k, v.ted())).") } }
        if let r = v.cekajiRozhodnuti { c.append(r) }
        if v.zastaveno { c.append("Agenti Kanceláře stojí\(v.zastavenoOd.map { " (zastaveno \(Cas.stari($0, v.ted())))" } ?? ""), dokud nedáš START v Chatu.") }
        if let n = v.zdravi.data?.nehlidane, !n.isEmpty { c.append("Zatím se nehlídá: \(n.joined(separator: ", ")).") }
        else if v.spojeno, v.zdravi.data != nil, v.zdravi.data?.nehlidane == nil { c.append("Server zatím nehlídá všechno.") }
        if v.zdravi.data?.pcSpi == true { c.append("PC spí" + (v.zdravi.data?.dataZ.map { ", poslední data z něj: \(Cas.stari($0, v.ted()))." } ?? ".")) }
        if s.ztisenych > 0 { c.append("Ztišené: \(s.ztisenych).") }
        return c.isEmpty ? nil : c.joined(separator: " ")
    }

    private var sloupcu: Int { pismo.isAccessibilitySize ? 2 : pismo > .xLarge ? 4 : 5 }
    private var mozaika: some View {
        Mozaika(sloupcu: sloupcu) {
            ForEach(v.dilyDnes.filter { DilDnes.jeCo($0, v) }) { d in
                Button { otevri(d) } label: { DilDnes(d: d).rozvin(d.id, d.velikost == .velka ? 24 : 19) }.buttonStyle(Stisk()).layoutValue(key: Mozaika.Sirka.self, value: d.velikost)
                    .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in podrzel = true; zacniUpravu(d.id) })
                    .accessibilityAction(named: "Upravit Dnes") { zacniUpravu(d.id) }
            }
        }
    }
    private func otevri(_ d: Dil) {
        if podrzel { podrzel = false; return }
        switch d.druh {
        case "domena": cesty.dnes.append(d.klic)
        case "vic": if let x = Vic(rawValue: d.klic) { cesty.dnes.append(x) }
        case "clovek": if v.domeny.contains("lide") { cesty.dnes.append("lide") } else { cesty.dnes.append(Vic.prace) }
        case "oblast": cesty.dnes.append(Slozka(id: d.klic))
        case "stranka": v.zalozka = .kalendar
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
    @EnvironmentObject var v: Velin
    @State private var tazeny: String?
    @State private var vybrany: String?
    @State private var velikost = Velikost.mala
    @State private var ptaSe = false
    @Environment(\.accessibilityReduceMotion) private var bezPohybu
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
                    ForEach(dily) { d in dil(d).layoutValue(key: Mozaika.Sirka.self, value: d.velikost) }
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
        if vybrany != nil { velikost = d.velikost }
    }
    private func vzhled(_ d: Dil) -> some View {
        Group { if DilDnes.jeCo(d, v) { DilDnes(d: d) } else { Prazdny(d: d) } }
            .allowsHitTesting(false)
            .overlay { if vybrany == d.id { RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(Barva.akcent, lineWidth: 2.5) } }
    }
    private func ubrat(_ d: Dil) -> some View {
        Button { dily.removeAll { $0.id == d.id }; if vybrany == d.id { vybrany = nil } } label: { Image(systemName: "minus").font(.system(size: 12, weight: .heavy)).foregroundStyle(.white).frame(width: 24, height: 24).background(Barva.seda, in: Circle()).overlay { Circle().stroke(.white, lineWidth: 2) }.frame(width: 44, height: 44).contentShape(Rectangle()) }
            .buttonStyle(.plain).offset(x: -16, y: -16).accessibilityLabel("Ubrat \(DilDnes.nazev(d.id, v))")
    }
    private func posun(_ d: Dil, _ o: Int) { if let i = dily.firstIndex(of: d), dily.indices.contains(i + o) { dily = Rozlozeni.presun(dily, d.id, na: dily[i + o].id) } }
    private var pridat: some View {
        VStack(spacing: 12) {
            HStack {
                Text(vybrany.map { DilDnes.nazev($0, v) } ?? "Přidat").font(.title3.weight(.semibold)).lineLimit(1)
                Spacer()
                Picker("Velikost", selection: $velikost) { ForEach(Velikost.allCases) { Text($0.nazev).tag($0) } }.pickerStyle(.segmented).frame(maxWidth: 230)
                    .onChange(of: velikost) { _, n in if let i = dily.firstIndex(where: { $0.id == vybrany }) { dily[i].velikost = n } }
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: sloupcu > 4 ? 4 : sloupcu), spacing: 10) {
                    ForEach(nabidka, id: \.self) { id in
                        Button { withAnimation(.snappy) { dily.append(Dil(id: id, velikost: velikost)); vybrany = nil } } label: {
                            VStack(spacing: 5) { ObrazDilu(id: id); Text(DilDnes.nazev(id, v)).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.72) }.foregroundStyle(Barva.text)
                                .padding(.vertical, 9).padding(.horizontal, 3).frame(maxWidth: .infinity).background(Barva.plocha2.opacity(0.6), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
                                .overlay(alignment: .topTrailing) { Image(systemName: "plus.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white, Barva.zelena).font(.system(size: 20)).offset(x: 4, y: -4) }
                        }.buttonStyle(Stisk()).accessibilityLabel("Přidat \(DilDnes.nazev(id, v))")
                    }
                }.padding(.top, 5).padding(.horizontal, 3)
                if nabidka.isEmpty { Text("Všechno už na Dnes je.").font(.subheadline).foregroundStyle(Barva.slabsi).padding(.vertical, 24) }
            }.frame(height: 200)
        }
        .padding(.horizontal, 16).padding(.top, 16)
        .background { UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous).fill(.white).shadow(color: .black.opacity(0.1), radius: 16, y: -4).ignoresSafeArea(edges: .bottom) }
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
    @EnvironmentObject var v: Velin
    var body: some View {
        HStack(spacing: 10) { ObrazDilu(id: d.id); if d.velikost != .mala { VStack(alignment: .leading) { Text(DilDnes.nazev(d.id, v)).font(.footnote.weight(.semibold)); Text("ukáže se, až něco bude").font(.caption2).foregroundStyle(Barva.slabsi) }; Spacer(minLength: 0) } }
            .foregroundStyle(Barva.text).padding(11).frame(maxWidth: .infinity, maxHeight: .infinity).sklo(19)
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

private struct Kolecko: View {
    let hotovo: Int, celkem: Int
    var body: some View {
        ZStack {
            Circle().stroke(Barva.modra.opacity(0.14), lineWidth: 8)
            Circle().trim(from: 0, to: CGFloat(hotovo) / CGFloat(max(1, celkem))).stroke(AngularGradient(colors: [Barva.modra, Barva.fialova], center: .center, startAngle: .zero, endAngle: .degrees(360)), style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90))
            VStack(spacing: -1) { Text("\(hotovo)").font(.system(size: 20, weight: .bold)); Text("z \(celkem)").font(.system(size: 11, weight: .semibold)).foregroundStyle(Barva.slabsi) }.monospacedDigit().foregroundStyle(Barva.text)
        }.frame(width: 72, height: 72).padding(4).animation(.snappy, value: hotovo).accessibilityElement(children: .ignore).accessibilityLabel("Dnes vyšlo \(hotovo) z \(celkem) videí")
    }
}
struct LogoDomeny: View {
    let id: String, znak: String
    var body: some View {
        let jmena = Soukrome.loga[id] ?? [], loga = jmena.compactMap(Loga.obrazek)
        ZStack {
            if jmena == ["jarvis"] { Znacka(velikost: 40) }
            else if loga.count == 2 {
                ForEach(0..<2, id: \.self) { i in
                    Image(uiImage: loga[i]).resizable().scaledToFill().frame(width: 27, height: 27).clipShape(Circle()).overlay { Circle().stroke(Barva.plocha, lineWidth: 1.5) }.offset(x: i == 0 ? -7 : 7, y: i == 0 ? -6 : 6)
                }
            }
            else if let o = loga.first { Image(uiImage: o).resizable().scaledToFit() }
            else { Ikona(znak: znak, barva: Barva.veci(id), strana: 40) }
        }
        .frame(width: 40, height: 40)
        .overlay(alignment: .bottomLeading) {
            if !loga.isEmpty, let z = Soukrome.znacky[id] {
                Image(systemName: z).font(.system(size: 9, weight: .bold)).foregroundStyle(Barva.naBarve).frame(width: 17, height: 17).background(Barva.akcent, in: Circle()).overlay { Circle().stroke(Barva.plocha, lineWidth: 1.5) }.offset(x: -4, y: 3)
            }
        }.accessibilityHidden(true)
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
    @EnvironmentObject var v: Velin
    private var dm: Domena? { v.zdravi.data?.domeny.first { $0.id == id } }
    var body: some View {
        ScrollView {
            if let d = dm {
                let ted = v.ted(), s = v.stav(d)
                Karta { VStack(alignment: .leading, spacing: 14) {
                    Label(s.slovo, systemImage: s.znak).font(.title2.weight(.bold)).foregroundStyle(Barva.stavu(s))
                    Text(duvod(d, s, ted)).font(.body)
                    if let c = d.dataZ { Text("Stav \(Cas.stari(c, ted))").font(.footnote).foregroundStyle(Barva.slabsi) }
                    if d.ztisena(ted), let k = d.ztisenoDo { Label("Ztišeno do \(Cas.den(k, ted).lowercased()) \(Cas.hodiny(k))", systemImage: "bell.slash").font(.footnote) }
                    Zalomeni {
                        Button("Předat Jarvisovi") { v.predejJarvisovi(d) }.buttonStyle(Tlacitko(hlavni: true))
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
        .background(Pozadi()).hlavicka(.domena(id), dm?.nazev ?? "", dm.map { v.stav($0).slovo }, tecka: dm.map { Barva.stavu(v.stav($0)) })
    }
}
func rano(_ ted: Date) -> Date { Cas.kalendar.nextDate(after: ted, matching: DateComponents(hour: 8, minute: 0), matchingPolicy: .nextTime) ?? ted.addingTimeInterval(8 * 3600) }
