import SwiftUI

struct HokejView: View {
    let d: Domena?
    @Environment(Velin.self) var v
    @State private var otevreny: Otevreny?
    @State private var led: Otevreny?
    struct Otevreny: Identifiable { let t: Trenink, plan: PlanTreninku?; var id: String { t.id } }
    private var vse: [Trenink] { v.treninky.data ?? [] }
    private var dalsi: [Trenink] { vse.filter { !$0.probehl(v.ted()) || rozjety($0) != nil }.sorted { $0.kdy < $1.kdy } }
    private var minule: [Trenink] { vse.filter { $0.probehl(v.ted()) && rozjety($0) == nil && ($0.pripraveno || v.konceptTreninku($0) != nil) }.sorted { $0.kdy > $1.kdy } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let k = v.treninky.kdy, v.treninky.chyba != nil || !v.spojeno { StaraData(kdy: k) }
                if let d, v.stav(d) == .chyba { NavigationLink(value: StavOblasti(id: d.id)) { Karta { Label(duvod(d, .chyba, v.ted()), systemImage: "xmark.octagon.fill").font(.subheadline).foregroundStyle(Barva.text) } }.buttonStyle(Stisk()) }
                if v.kalendarHokejeNejde { Text("Kalendář teď nejde přečíst, vidíš jen uložené tréninky.").font(.footnote).foregroundStyle(Barva.pozor) }
                if let t = dalsi.first {
                    hlavni(t)
                    let druhy = t.probehl(v.ted()) ? dalsi.dropFirst().first { Cas.dnu(od: v.ted(), do: $0.kdy) == 0 } : nil
                    if let druhy { hlavni(druhy) }
                    let zbytek = dalsi.dropFirst().filter { $0.id != druhy?.id }
                    if !zbytek.isEmpty { Nadpis("Další"); seznam(Array(zbytek.prefix(12))) }
                } else if v.treninky.data != nil { Prazdno(znak: "calendar", text: "Nic v plánu", pod: "V nejbližších dvou měsících není žádný trénink.") }
                else if let c = v.treninky.chyba { VStack(spacing: 12) { Prazdno(znak: "wifi.slash", text: "Tréninky nejdou načíst", pod: c); Button("Zkusit znovu") { Task { await v.obnovTreninky() } }.buttonStyle(Tlacitko()) }.frame(maxWidth: .infinity) }
                else { ProgressView().frame(maxWidth: .infinity).padding(.top, 60) }
                if v.treninky.data != nil, !v.osireleKoncepty.isEmpty { Nadpis("Rozdělané, v kalendáři už nejsou"); osirele }
                if !minule.isEmpty { Nadpis("Minulé"); seznam(Array(minule.prefix(10))) }
            }.padding(.horizontal, 16).padding(.vertical, 12)
        }
        .background(Pozadi()).refreshable { await v.obnovTreninky() }
        .task(id: v.spojeno) {
            await v.obnovTreninky()
            if v.pripravHned, !Task.isCancelled { v.pripravHned = false; if otevreny == nil, let t = dalsi.first(where: { jdePripravit($0) && !$0.pripraveno }) { otevreny = Otevreny(t: t, plan: nil) } }
            await v.obnovCviceni()
            if let t = dalsi.first, let p = plan(t) { await v.stahniSchemata(p) }
        }
        .sheet(item: $otevreny) { PripravaTreninku(t: $0.t, zacni: $0.plan).zakryt(list: true) }
        .fullScreenCover(item: $led) { x in NaLedeView(t: x.t, plan: x.plan ?? PlanTreninku(), prubeh: rozjety(x.t) ?? PrubehTreninku(klic: x.t.klic, ted: v.ted())).zakryt() }
        .onChange(of: v.zavriListy) { otevreny = nil; led = nil }.onDisappear { v.pripravHned = false }
    }
    private func den(_ t: Trenink) -> String { let d = Cas.dnu(od: v.ted(), do: t.kdy); return d == 0 ? "Dnes" : d == 1 ? "Zítra" : Cas.denDatum(t.kdy) }
    private func cas(_ t: Trenink) -> String { t.od.map { Cas.hodiny($0) + (t.do.map { "–" + Cas.hodiny($0) } ?? "") } ?? "čas nevím" }
    private func stav(_ t: Trenink) -> String { t.druh == .zapas ? "" : t.nemaMisto(vse) ? "druhý trénink téhož dne, Second Brain ho neumí uložit" : v.konceptTreninku(t) != nil ? "rozdělaný v telefonu" : t.pripraveno ? "připravený" : "není připravený" }

    private func plan(_ t: Trenink) -> PlanTreninku? { (v.konceptTreninku(t)?.plan ?? t.plan).flatMap { $0.radky.isEmpty ? nil : $0 } }
    private func rozjety(_ t: Trenink) -> PrubehTreninku? { v.naLede.flatMap { $0.klic == t.klic && $0.plati(v.ted()) ? $0 : nil } }
    private func jdePripravit(_ t: Trenink) -> Bool { t.druh != .zapas && !t.nemaMisto(vse) }
    private func hlavni(_ t: Trenink) -> some View {
        Karta {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(den(t)).font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi)
                    Text(cas(t)).font(.largeTitle.weight(.bold)).monospacedDigit().foregroundStyle(Barva.text)
                    Text([t.druh.nazev, t.misto, t.neovereno ? "neověřeno" : nil].compactMap { $0 }.joined(separator: ", ")).font(.body).foregroundStyle(Barva.text)
                    let s = [stav(t), t.plan.flatMap { $0.zamereni.isEmpty ? nil : $0.zamereni }].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
                    if !s.isEmpty { Text(s).font(.subheadline).foregroundStyle(Barva.slabsi) }
                }
                if t.druh != .zapas, t.cislo == nil, vse.filter({ $0.klic == t.klic }).count > 1 { Text("V tenhle den jde uložit jen jeden trénink stejného druhu.").font(.footnote).foregroundStyle(Barva.slabsi) }
                if jdePripravit(t) {
                    let naLed = plan(t), dnes = Cas.dnu(od: v.ted(), do: t.kdy) == 0
                    Moznosti {
                        if let naLed { Button(rozjety(t) != nil ? "Pokračovat" : "Spustit trénink") { led = Otevreny(t: t, plan: naLed) }.buttonStyle(Tlacitko(hlavni: dnes, siroke: true)) }
                        Button(t.pripraveno || v.konceptTreninku(t) != nil ? "Upravit přípravu" : "Připravit") { otevreny = Otevreny(t: t, plan: nil) }.buttonStyle(Tlacitko(hlavni: naLed == nil || !dnes, siroke: true))
                        if !t.pripraveno, v.konceptTreninku(t) == nil, let m = minule.first(where: { $0.druh == t.druh && $0.plan != nil }), let p = m.plan { Button("Jako minule") { otevreny = Otevreny(t: t, plan: p.kopie()) }.buttonStyle(Tlacitko(siroke: true)) }
                    }
                }
            }
        }
    }
    private var osirele: some View {
        VStack(spacing: 0) {
            ForEach(v.osireleKoncepty) { t in
                let kam = dalsi.filter { $0.druh == t.druh && $0.plan == nil && jdePripravit($0) && v.konceptTreninku($0) == nil }.prefix(6)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(den(t)).font(.body.weight(.semibold)).foregroundStyle(Barva.text)
                        Text([t.druh.nazev, v.konceptTreninku(t).map { Cesky.pocet($0.plan.radky.count, "řádek", "řádky", "řádků") }].compactMap { $0 }.joined(separator: ", ")).font(.subheadline).foregroundStyle(Barva.slabsi)
                    }
                    Spacer()
                    Menu("Co s tím") {
                        ForEach(Array(kam)) { n in Button("Přenést na " + den(n).lowercased() + " " + cas(n)) { v.prenesKoncept(t, na: n) } }
                        Button("Smazat", systemImage: "trash", role: .destructive) { v.ulozKoncept(t, nil) }
                    }.font(.subheadline.weight(.medium)).frame(minHeight: 44)
                }.padding(.horizontal, 16).padding(.vertical, 8)
            }
        }.sklo()
    }
    private func seznam(_ x: [Trenink]) -> some View {
        VStack(spacing: 0) {
            ForEach(x) { t in
                if t.id != x.first?.id { Divider().padding(.leading, 16) }
                Button { otevreny = Otevreny(t: t, plan: nil) } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(den(t)).font(.body.weight(.semibold)).foregroundStyle(Barva.text)
                            Text([cas(t), t.druh.nazev, t.neovereno ? "neověřeno" : nil].compactMap { $0 }.joined(separator: ", ")).font(.subheadline).foregroundStyle(Barva.slabsi)
                            if !stav(t).isEmpty { Text(stav(t)).font(.footnote).foregroundStyle(Barva.slabsi) }
                        }
                        Spacer(minLength: 0)
                        if t.pripraveno { Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(Barva.text) }
                        if jdePripravit(t) { Sipka() }
                    }.padding(.horizontal, 16).padding(.vertical, 11).contentShape(Rectangle())
                }.buttonStyle(Stisk()).disabled(!jdePripravit(t)).accessibilityElement(children: .combine)
            }
        }.sklo()
    }
}
struct StavOblasti: Hashable { let id: String }

struct PripravaTreninku: View {
    let t: Trenink
    var zacni: PlanTreninku?
    var zVety = false
    @Environment(Velin.self) var v
    @Environment(\.dismiss) private var zavri
    @Environment(\.dynamicTypeSize) private var pismo
    @State private var plan = PlanTreninku()
    @State private var verze: String?
    @State private var puvodni = PlanTreninku()
    @State private var nacteno = false
    @State private var uklada = false
    @State private var chyba: String?
    @State private var zmeneny = false
    @State private var kam: CastTreninku?
    @State private var schema: Cviceni?
    @State private var zahodit = false
    @State private var radi = false
    @State private var navrhuje = false
    @State private var vetou = false
    @State private var vratit = false
    @State private var zadani = ""
    @State private var predNavrhem: [PlanTreninku] = []
    @State private var pomalu = false
    @State private var zavreno = false
    @State private var neodkladat = false
    @FocusState private var pise: UUID?
    @Environment(\.scenePhase) private var faze
    private var zmena: Bool { !plan.stejnyObsah(puvodni) }
    private var cviceni: [Cviceni] { v.cviceni.data ?? [] }
    var body: some View {
        NavigationStack {
            ScrollViewReader { posun in
            List {
                Section {
                    minuty
                    if let p = procNejde { Text(p).font(.footnote).foregroundStyle(Barva.slabsi) }
                    popisek("Zaměření") { TextField("Zaměření", text: $plan.zamereni, prompt: Text("Na co je trénink zaměřený").foregroundStyle(Barva.slabsi), axis: .vertical).lineLimit(1...4).disabled(puvodni.zamereni.contains(PlanTreninku.skryte)) }
                    popisek("Pomůcky") { TextField("Pomůcky", text: $plan.pomucky, prompt: Text("Kužely, branky…").foregroundStyle(Barva.slabsi), axis: .vertical).lineLimit(1...3).disabled(puvodni.pomucky.contains(PlanTreninku.skryte)) }
                    if (puvodni.zamereni + puvodni.pomucky).contains(PlanTreninku.skryte) { Text("Kde je schované jméno hráče, jde text upravit jen v Second Brainu.").font(.footnote).foregroundStyle(Barva.slabsi) }
                    if !predNavrhem.isEmpty, zmena {
                        VStack(alignment: .leading, spacing: 4) { Text("Návrh, zatím neuložený").font(.subheadline.weight(.semibold)); Button("Vrátit, co tu bylo") { schovejKlavesnici(); vratit = true }.buttonStyle(Tlacitko()) }
                    }
                    if puvodni.skrytych > plan.skrytych { Text("V přípravě chybí řádek se jménem hráče. Uložením by z tréninku zmizel.").font(.footnote).foregroundStyle(Barva.pozor) }
                    Button { schovejKlavesnici(); radi = false; vetou = true } label: { Label("Trénink z věty", systemImage: "text.bubble").frame(minHeight: 32) }
                    if v.umi.contains("hokej-navrh") { Button { schovejKlavesnici(); radi = false; navrhuje = true } label: { Label(predNavrhem.isEmpty ? "Navrhnout od Porreze" : "Navrhnout jinak", systemImage: "sparkles").frame(minHeight: 32) }.disabled(!v.spojeno); if !v.spojeno { Text("Návrh potřebuje spojení.").font(.footnote).foregroundStyle(Barva.slabsi) } }
                }.listRowBackground(Barva.plocha)
                if let chyba { Section { Label(chyba, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(Barva.pozor).id("chyba"); if zmeneny { Button("Nechat svoje a pokračovat") { Task { await navazat(svoje: true) } }; Button("Vzít uložené, svoje zahodit", role: .destructive) { Task { await navazat(svoje: false) } } } }.listRowBackground(Barva.plocha) }
                ForEach(CastTreninku.allCases) { c in cast(c) }
                if zmena { Section { Button("Zahodit úpravy", role: .destructive) { zahodit = true } }.listRowBackground(Barva.plocha) }
            }
            .scrollContentBackground(.hidden).background(Pozadi()).foregroundStyle(Barva.text).scrollDismissesKeyboard(.interactively).disabled(uklada)
            .environment(\.editMode, .constant(radi ? .active : .inactive))
            .onChange(of: chyba) { _, c in if c != nil { withAnimation { posun.scrollTo("chyba", anchor: .center) } } }
            .safeAreaInset(edge: .bottom) { if uklada, pomalu { Text("Server odpovídá pomalu. Můžeš zavřít, rozdělané zůstane v telefonu.").font(.footnote).foregroundStyle(Barva.text).padding(14).frame(maxWidth: .infinity, alignment: .leading).sklo(18).padding(.horizontal, 16).padding(.bottom, 8) } }
            }
            .navigationTitle(nadpis).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { zavreno = true; zavri() }.disabled(uklada && !pomalu) }
                ToolbarItem(placement: .confirmationAction) { if uklada { ProgressView() } else if radi { Button("Hotovo") { withAnimation { radi = false } }.fontWeight(.semibold) } else { Button("Uložit") { schovejKlavesnici(); radi = false; Task { await uloz() } }.fontWeight(.semibold).disabled(!zmena || !v.spojeno || zmeneny || plan.radky.isEmpty) } }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Hotovo") { schovejKlavesnici() } }
            }
        }
        .interactiveDismissDisabled(uklada)
        .onAppear { otevri(); if zVety { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { vetou = true } } }
        .task(id: plan) { try? await Task.sleep(for: .milliseconds(500)); if !Task.isCancelled { odloz() } }
        .onChange(of: faze) { _, f in if f != .active { odloz() } }.onDisappear(perform: odloz)
        .sheet(item: $kam) { c in VyberCviceni(cast: c) { x in plan[c].append(.init(popis: x.nazev)) }.zakryt(list: true) }
        .sheet(item: $schema) { SchemaCviceni(c: $0).zakryt(list: true) }
        .sheet(isPresented: $navrhuje) {
            NavrhTreninku(t: t, rozdelany: plan.radky.isEmpty ? nil : plan, text: $zadani) { n in prijmi(n); zadani = "" }.zakryt(list: true)
        }
        .sheet(isPresented: $vetou) { TreninkVetaView(t: t, puvodni: plan) { prijmi($0) }.zakryt(list: true) }
        .confirmationDialog("Vrátit přípravu před posledním návrhem?", isPresented: $vratit, titleVisibility: .visible) { Button("Vrátit", role: .destructive) { if let p = predNavrhem.last { withAnimation { plan = p; predNavrhem.removeLast() } } }; Button("Zpět", role: .cancel) {} } message: { Text("Návrh i úpravy po něm zmizí.") }
        .confirmationDialog("Zahodit rozdělané úpravy?", isPresented: $zahodit, titleVisibility: .visible) { Button("Zahodit", role: .destructive) { if zmeneny { Task { await navazat(svoje: false) } } else { plan = puvodni; predNavrhem = []; chyba = nil } }; Button("Zpět", role: .cancel) {} }
        .onChange(of: v.zavriListy) { if v.treninky.data != nil { odloz() }; neodkladat = true; zavreno = true; zavri() }
    }
    private func odloz() { if nacteno, !neodkladat, v.spojeni != nil { let hotove = t.najdi(v.treninky.data ?? []).flatMap { v.treninky.data?[$0].plan }.map(plan.stejnyObsah) == true; v.ulozKoncept(t, zmena && !hotove ? KonceptTreninku(plan: plan, verze: verze, pred: predNavrhem) : nil) } }
    private func prijmi(_ n: PlanTreninku) { predNavrhem = Array(predNavrhem.prefix(1)) + (predNavrhem.dropFirst() + (predNavrhem.isEmpty ? [] : [plan])).suffix(4) + (predNavrhem.isEmpty ? [plan] : []); withAnimation { plan = plan.sNavrhem(n) } }
    private func schovejKlavesnici() { pise = nil; UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
    private var procNejde: String? {
        guard zmena, !zmeneny, !uklada else { return nil }
        if !v.spojeno { return "Bez spojení nejde uložit, rozdělané zůstává v telefonu." }
        return plan.radky.isEmpty ? "Uložit půjde, až přidáš aspoň jeden řádek." : nil
    }
    private var nadpis: String { Cas.datum(t.kdy) + " " + t.druh.nazev + (t.od.map { " " + Cas.hodiny($0) } ?? "") }

    private func popisek<O: View>(_ t: String, @ViewBuilder _ o: () -> O) -> some View { VStack(alignment: .leading, spacing: 2) { Text(t).font(.footnote).foregroundStyle(Barva.slabsi).accessibilityHidden(true); o() } }
    private var minuty: some View {
        let m = plan.minut, d = t.minut, pres = d.map { m > Double($0) } ?? false
        func c(_ x: Double) -> String { x == x.rounded() ? "\(Int(x))" : String(format: "%.1f", x).replacingOccurrences(of: ".", with: ",") }
        return VStack(alignment: .leading, spacing: 8) {
            (pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 5))) {
                Text(c(m)).font(.title.weight(.bold)).monospacedDigit()
                Text(d.map { "z \($0) minut" } ?? "minut").foregroundStyle(Barva.slabsi)
                if !pismo.isAccessibilitySize { Spacer() }
                if let d { Text(pres ? "o \(c(m - Double(d))) moc" : m == Double(d) ? "sedí" : "zbývá \(c(Double(d) - m))").font(.subheadline.weight(.medium)).foregroundStyle(pres ? Barva.pozor : Barva.slabsi) }
            }
            if let d { Capsule().fill(Barva.okraj).frame(height: 6).overlay(alignment: .leading) { GeometryReader { g in Capsule().fill(pres ? Barva.pozor : Barva.hlavni).frame(width: g.size.width * min(1, m / Double(d))) } }.animation(.snappy, value: m) }
            if plan.bezMinut > 0 { Text("\(Cesky.pocet(plan.bezMinut, "řádek nemá", "řádky nemají", "řádků nemá")) minuty.").font(.footnote).foregroundStyle(Barva.slabsi) }
        }.padding(.vertical, 4).accessibilityElement(children: .combine)
    }
    private func cast(_ c: CastTreninku) -> some View {
        Section {
            ForEach(plan[c]) { r in
                if radi { holy(r) } else { radek(vazba(r, c), c) }
            }
            .onMove { plan[c].move(fromOffsets: $0, toOffset: $1) }.onDelete { schovejKlavesnici(); plan[c].remove(atOffsets: $0) }
            if !radi { Zalomeni(mezera: 18) {
                Button { let r = PlanTreninku.Radek(); plan[c].append(r); DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { pise = r.id } } label: { pridat("plus", "Řádek") }
                if !cviceni.isEmpty { Button { kam = c } label: { pridat("square.grid.2x2", "Z cvičení") } }
            }.font(.subheadline.weight(.medium)).buttonStyle(.borderless).foregroundStyle(Barva.text).alignmentGuide(.listRowSeparatorLeading) { _ in 0 } }
        } header: {
            HStack {
                Text(c.nazev).font(.subheadline.weight(.semibold)).foregroundStyle(Barva.slabsi)
                Spacer()
                if !radi, plan[c].count > 1 { Button("Seřadit") { schovejKlavesnici(); withAnimation { radi.toggle() } }.font(.subheadline.weight(.medium)).foregroundStyle(Barva.text).frame(minHeight: 32).contentShape(Rectangle()) }
            }.textCase(nil)
        }.listRowBackground(Barva.plocha)
    }
    private func holy(_ r: PlanTreninku.Radek) -> some View {
        HStack { Text(r.popis.isEmpty ? "Bez popisu" : PlanTreninku.citelne(r.popis)).lineLimit(2); Spacer(minLength: 8); if !r.minuty.isEmpty { Text(r.minuty + " min").font(.subheadline).monospacedDigit().foregroundStyle(Barva.slabsi) } }
    }
    private func nabidka(_ r: PlanTreninku.Radek, _ c: CastTreninku) -> some View {
        Menu {
            ForEach(CastTreninku.allCases.filter { $0 != c }) { k in Button("Do části " + k.nazev) { schovejKlavesnici(); withAnimation { plan.presun(r, z: c, do: k) } } }
            Button("Smazat", systemImage: "trash", role: .destructive) { schovejKlavesnici(); withAnimation { plan[c].removeAll { $0.id == r.id } } }
        } label: { Image(systemName: "ellipsis").foregroundStyle(Barva.slabsi).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(.borderless).accessibilityLabel("Přesunout nebo smazat řádek")
    }
    private func pridat(_ znak: String, _ t: String) -> some View { HStack(spacing: 7) { Image(systemName: znak); Text(t).lineLimit(1) }.frame(minHeight: 44).contentShape(Rectangle()) }
    private func vazba(_ r: PlanTreninku.Radek, _ c: CastTreninku) -> Binding<PlanTreninku.Radek> {
        Binding(get: { plan[c].first { $0.id == r.id } ?? r }, set: { n in if let i = plan[c].firstIndex(where: { $0.id == r.id }) { plan[c][i] = n } })
    }
    private func radek(_ r: Binding<PlanTreninku.Radek>, _ c: CastTreninku) -> some View {
        let skryte = r.wrappedValue.cislo != nil && (r.wrappedValue.popis + r.wrappedValue.opakovani).contains(PlanTreninku.skryte)
        return VStack(alignment: .leading, spacing: 6) {
            if skryte { Text(PlanTreninku.citelne(r.wrappedValue.popis)) } else { TextField("Co se dělá", text: r.popis, prompt: Text("Co se dělá").foregroundStyle(Barva.slabsi), axis: .vertical).lineLimit(1...8).focused($pise, equals: r.wrappedValue.id) }
            HStack(spacing: 10) {
                TextField("Opakování", text: r.opakovani, prompt: Text("opakování").foregroundStyle(Barva.slabsi)).font(.subheadline).disabled(skryte)
                if let x = Cviceni.proRadek(r.wrappedValue, cviceni), x.nahled { Button { schema = x } label: { Image(systemName: "figure.hockey").frame(width: 44, height: 36) }.buttonStyle(.borderless).accessibilityLabel("Schéma cvičení") }
                TextField("Minuty", text: r.minuty, prompt: Text("0").foregroundStyle(Barva.slabsi)).keyboardType(.decimalPad).multilineTextAlignment(.trailing).font(.body.weight(.semibold)).monospacedDigit().frame(width: 52).disabled(skryte)
                Text("min").font(.subheadline).foregroundStyle(Barva.slabsi)
                nabidka(r.wrappedValue, c)
            }
            if let o = r.wrappedValue.otazka {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Label(o, systemImage: "questionmark.circle").font(.footnote.weight(.medium)).foregroundStyle(Barva.pozor).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("Nechat") { r.wrappedValue.otazka = nil }.font(.footnote.weight(.semibold)).buttonStyle(.borderless).foregroundStyle(Barva.text).frame(minWidth: 44, minHeight: 44)
                }
            }
            if skryte { Text("Jméno hráče je schované. Řádek jde přesunout nebo smazat, upravit jen v Second Brainu.").font(.footnote).foregroundStyle(Barva.slabsi) }
        }.padding(.vertical, 2).alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
        .onChange(of: r.wrappedValue.popis) { r.wrappedValue.otazka = nil }
    }

    private func otevri() {
        guard !nacteno else { return }
        puvodni = t.plan ?? PlanTreninku(); verze = t.verze
        if let k = v.konceptTreninku(t), !k.plan.stejnyObsah(puvodni) { plan = k.plan; verze = k.verze; predNavrhem = k.pred ?? []; if k.verze != t.verze { zmeneny = true; chyba = "Trénink se mezitím změnil jinde. Tvoje rozdělaná příprava je pořád tady." } }
        else if let zacni { plan = zacni } else { plan = puvodni }
        DispatchQueue.main.async { nacteno = true; v.ulozKoncept(t, zmena ? KonceptTreninku(plan: plan, verze: verze, pred: predNavrhem) : nil) }
    }
    private func uloz() async {
        odloz(); uklada = true; pomalu = false; chyba = nil; defer { uklada = false }
        let cekani = Task { try? await Task.sleep(for: .seconds(10)); if !Task.isCancelled { pomalu = true } }; defer { cekani.cancel() }
        let poslano = plan
        switch await v.ulozTrenink(t, poslano, verze: verze) {
        case .ulozeno:
            if !zavreno || v.konceptTreninku(t)?.plan.stejnyObsah(poslano) == true { v.ulozKoncept(t, nil) }
            v.hlaska = "Trénink je uložený."; neodkladat = true; if !zavreno { zavri() }
        case .zmeneno(let c): zmeneny = true; chyba = c; if zavreno { v.hlaska = c }
        case .neulozeno(let c): chyba = c; if zavreno { v.hlaska = c }
        }
    }
    private func navazat(svoje: Bool) async {
        uklada = true; defer { uklada = false }
        await v.obnovTreninky()
        guard v.treninky.chyba == nil, let s = v.treninky.data, let n = t.najdi(s).map({ s[$0] }) else { chyba = "Nejde načíst, zkus to za chvíli. Tvoje úpravy zůstaly."; return }
        puvodni = n.plan ?? PlanTreninku(); verze = n.verze; zmeneny = false; chyba = nil; predNavrhem = []
        if svoje, zmena { v.ulozKoncept(t, KonceptTreninku(plan: plan, verze: verze, pred: predNavrhem)) } else { plan = puvodni; predNavrhem = []; v.ulozKoncept(t, nil) }
    }
}

private struct NavrhTreninku: View {
    let t: Trenink, rozdelany: PlanTreninku?
    @Binding var text: String
    let hotovo: (PlanTreninku) -> Void
    @Environment(Velin.self) var v
    @Environment(\.dismiss) private var zavri
    @State private var vyjit = true
    @State private var chyba: String?
    @State private var prace: Task<Void, Never>?
    @State private var dlouho = false
    @FocusState private var pise: Bool
    private var prazdne: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text([t.druh.nazev, t.minut.map { "\($0) minut" }, Cas.datum(t.kdy)].compactMap { $0 }.joined(separator: ", ")).font(.subheadline).foregroundStyle(Barva.slabsi)
                    TextField("Na co má být trénink", text: $text, prompt: Text("Třeba: bruslení a přechod do útoku, na konec hra na malém prostoru").foregroundStyle(Barva.slabsi), axis: .vertical).lineLimit(4...12).focused($pise).padding(16).sklo(20).disabled(prace != nil)
                    if rozdelany != nil { Toggle("Upravit to, co už tu je", isOn: $vyjit).disabled(prace != nil); Text(vyjit ? "Porrez vyjde z rozdělané přípravy." : "Porrez začne od nuly a tvoje řádky nahradí. Vrátit půjdou.").font(.footnote).foregroundStyle(Barva.slabsi) }
                    if let chyba { Label(chyba, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(Barva.pozor) }
                    if prace != nil { HStack(spacing: 12) { ProgressView(); Text(dlouho ? "Trvá to déle, nejvýš dvě minuty. Můžeš to zrušit, zadání tu zůstane." : "Porrez připravuje návrh, většinou asi 10 sekund.").font(.subheadline).foregroundStyle(Barva.slabsi) } }
                    else { Button("Navrhnout") { zacni() }.buttonStyle(Tlacitko(hlavni: true, siroke: true)).disabled(prazdne || !v.spojeno) }
                    Text("Nic se neuloží, dokud v přípravě nedáš Uložit.").font(.footnote).foregroundStyle(Barva.slabsi)
                }.padding(20)
            }.background(Pozadi()).foregroundStyle(Barva.text).scrollDismissesKeyboard(.interactively)
                .navigationTitle("Navrhnout trénink").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button(prace == nil ? "Zavřít" : "Zrušit") { if let p = prace { p.cancel(); prace = nil } else { zavri() } } } }
        }
        .interactiveDismissDisabled(prace != nil).onDisappear { prace?.cancel() }.onChange(of: v.zavriListy) { zavri() }
        .task(id: prace != nil) { dlouho = false; if prace != nil { try? await Task.sleep(for: .seconds(20)); if !Task.isCancelled { dlouho = true } } }
        .onAppear { if Self.klavesnice { pise = true } else if Self.hned { zacni() } }
    }
    private static var hned: Bool {
        return false
    }
    private static var klavesnice: Bool {
        return true
    }
    private func zacni() {
        pise = false; chyba = nil
        prace = Task {
            do {
                let n = try await v.navrhniTrenink(t, text, vyjit ? rozdelany : nil)
                guard !Task.isCancelled else { return }
                prace = nil
                if n.radky.isEmpty { chyba = "Porrez nic nenavrhl, zkus to napsat jinak." } else { hotovo(n); zavri() }
            } catch { guard !Task.isCancelled else { return }; prace = nil; chyba = error is CancellationError ? nil : error.localizedDescription }
        }
    }
}

private struct VyberCviceni: View {
    let cast: CastTreninku, vyber: (Cviceni) -> Void
    @Environment(Velin.self) var v
    @Environment(\.dismiss) private var zavri
    @State private var dotaz = ""
    private var nalezena: [Cviceni] { Cviceni.hledej(v.cviceni.data ?? [], dotaz) }
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                    ForEach(nalezena) { c in
                        Button { vyber(c); zavri() } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                ObrazCviceni(c: c).frame(height: 84)
                                Text(c.nazev).font(.subheadline.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(2).multilineTextAlignment(.leading)
                                Text([c.led ? "Led" : "Suchá", c.zamereni].compactMap { $0 }.joined(separator: ", ")).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(1)
                            }.padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).sklo(20).contentShape(Rectangle())
                        }.buttonStyle(Stisk())
                    }
                }.padding(16)
                if nalezena.isEmpty { Text("Takové cvičení tu není.").foregroundStyle(Barva.slabsi).padding(.top, 30) }
            }
            .background(Pozadi()).searchable(text: $dotaz, placement: .navigationBarDrawer(displayMode: .always), prompt: "Hledat cvičení")
            .navigationTitle("Přidat do: " + cast.nazev).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { zavri() } } }
        }
    }
}
struct StitekSchema: View {
    var body: some View { Label("Schéma", systemImage: "figure.hockey").font(.headline).padding(.horizontal, 22).frame(minHeight: 52).background(.white.opacity(0.12), in: Capsule()) }
}
struct SchemaCviceni: View {
    let c: Cviceni
    @Environment(\.dismiss) private var zavri
    var body: some View {
        NavigationStack {
            ScrollView { AnimaceCviceni(c: c) { ObrazCviceni(c: c) }.padding(16) }.background(Pozadi())
                .navigationTitle(c.nazev).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { zavri() } } }
        }
    }
}
struct ObrazCviceni: View {
    let c: Cviceni
    var naLede = false
    @Environment(Velin.self) var v
    @State private var obraz: UIImage?
    var body: some View {
        Group {
            if let obraz {
                Image(uiImage: obraz).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .frame(minHeight: naLede ? 120 : nil, idealHeight: naLede ? 140 : nil, maxHeight: naLede ? 190 : nil)
            } else if naLede { StitekSchema() }
            else { Ikona(znak: "figure.hockey", strana: 46) }
        }.frame(maxWidth: .infinity, alignment: .center).accessibilityHidden(true)
        .task(id: v.spojeno) {
            guard obraz == nil, c.nahled else { return }
            let k = "hokej-nahled-" + c.id
            if let u = Uloziste.nacti(k), let i = UIImage(data: u.data) { obraz = await i.byPreparingForDisplay() ?? i }
            guard let d = try? await v.spojeni?.volej("GET", "api/velin/hokej/cviceni/\(v.cast(c.id))/nahled", nil), let i = UIImage(data: d) else { return }
            Uloziste.uloz(k, d); obraz = await i.byPreparingForDisplay() ?? i
        }
    }
}
