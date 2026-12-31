import SwiftUI

struct PraceView: View {
    @EnvironmentObject var v: Velin
    @State private var novy = false
    @State private var uprava: Ukol?
    @State private var agent: Agent?
    @State private var hotove = false
    @State private var odlozene = false
    @State private var pousti: Set<Int> = []
    @Environment(\.dynamicTypeSize) private var pismo
    @State private var vystup: Vystup?

    var body: some View {
        NavigationStack {
            ScrollViewReader { p in
                ScrollView {
                    VStack(spacing: 12) {
                        if let k = v.prehledKdy { if v.zkuseno && !v.spojeno { StaraData(kdy: k) } else if v.pcSpi { StaraData(kdy: k, pcSpi: true) } }
                        Nadpis("Čeká na tebe")
                        if !v.nacteno && !v.zkuseno { ProgressView().padding() }
                        else if v.cekaNaTebe == 0, !v.zkuseno { Karta { Text("Připojuji se…").font(.subheadline).foregroundStyle(Barva.slabsi) } }
                        else if v.cekaNaTebe == 0, !v.spojeno || !v.vOkneZname { Karta { Text(v.spojeno ? "Žádná otázka. Kolik věcí čeká v okně na PC, teď nevím." : "Bez spojení nevím, jestli něco čeká.").font(.subheadline).foregroundStyle(Barva.slabsi) } }
                        else if v.nacteno && v.cekaNaTebe == 0 { Karta { Label("Nic, všechno je zodpovězené", systemImage: "checkmark").foregroundStyle(Barva.slabsi).font(.subheadline) } }
                        ForEach(v.otazky) { KartaOtazky(o: $0, otevri: { let z = v.zavriListy, x = await v.vystup($0); if z == v.zavriListy { vystup = x } }).id("o\($0.id)") }
                        if v.vOkne > 0 { Karta { Label("Jen v okně na PC \(v.vOkne < 5 && v.vOkne > 1 ? "čekají" : "čeká") \(Cesky.pocet(v.vOkne, "rozhodnutí", "rozhodnutí", "rozhodnutí")).", systemImage: "desktopcomputer").font(.subheadline) } }
                        ukoly
                        lide
                        agenti
                        Color.clear.frame(height: 1).id("dole")
                    }.padding(.horizontal, 16).padding(.bottom, 24)
                }
                .onAppear { cil(p) }.onChange(of: v.cil) { cil(p) }
            }
            .background(Barva.pozadi).navigationTitle("Práce").navigationBarTitleDisplayMode(.large)
            .refreshable { await v.obnovPrehled(); await v.obnovPracovniky() }
            .toolbar { Button { if v.umi.contains("ukoly") { novy = true } else { v.hlaska = "Zadávat úkoly server zatím neumí. Napiš to Jarvisovi v Chatu." } } label: { Image(systemName: "plus") }.accessibilityLabel("Nový úkol") }
            .navigationDestination(item: $agent) { a in
                ChatView(chat: a.jmeno.lowercased() == "jarvis" ? v.jarvis : v.chat("agent:" + a.jmeno), nazev: a.jmeno).navigationTitle(Cesky.jmeno(a.jmeno)).navigationBarTitleDisplayMode(.inline)
                    .safeAreaInset(edge: .top) { Text("Píšeš přímo: \(Cesky.jmeno(a.jmeno)) (\(a.slovo))").font(.footnote).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity).padding(6).background(Barva.pozadi) }
            }
        }
        .task { await v.obnovPracovniky() }
        .onChange(of: v.zavriListy) { vystup = nil; uprava = nil; novy = false }
        .sheet(isPresented: $novy) { UpravaUkolu(ukol: nil).zakryt(list: true) }
        .sheet(item: $vystup) { Prohlizec(vystup: $0).zakryt(list: true) }
        .sheet(item: $uprava) { UpravaUkolu(ukol: $0).zakryt(list: true) }
    }
    private func cil(_ p: ScrollViewProxy) {
        let kam: String
        switch v.cil { case .otazka(let i)?: kam = "o\(i)"; if !v.otazky.contains(where: { $0.id == i }), true { v.hlaska = v.spojeno ? "Tahle otázka už je vyřízená." : "Bez spojení otázku nejde ukázat." }
        case .ukol(let i)?: kam = "u\(i)"; hotove = true; if v.odlozene?.contains(where: { $0.id == i }) == true { odlozene = true } else if !v.ukoly.contains(where: { $0.id == i }) { v.hlaska = v.spojeno ? "Úkol č. \(i) už v tabulce není." : "Bez spojení úkol nejde ukázat." }
        default: return }
        v.cil = nil; agent = nil; uprava = nil; vystup = nil; novy = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { withAnimation { p.scrollTo(kam, anchor: .top) } }
    }

    @ViewBuilder private var ukoly: some View {
        let bezi = v.ukoly.filter { !$0.hotovy }, hot = v.ukoly.filter(\.hotovy)
        Nadpis("Úkoly")
        if bezi.isEmpty { Karta { Text(v.odlozene?.isEmpty == false ? "Teď se na žádném úkolu nepracuje" : "Žádný rozdělaný úkol").font(.subheadline).foregroundStyle(Barva.slabsi) } }
        else { seznam(bezi) }
        if let o = v.odlozene, !o.isEmpty {
            Button { withAnimation { odlozene.toggle() } } label: {
                HStack(spacing: 6) { Text("Odložené \(o.count)"); Image(systemName: "chevron.down").font(.caption.weight(.semibold)).rotationEffect(.degrees(odlozene ? 180 : 0)).accessibilityHidden(true) }
            }.buttonStyle(Textove()).font(.footnote).accessibilityHint(odlozene ? "Skrýt" : "Ukázat").id("odlozene")
            if odlozene { Karta { VStack(spacing: 12) { ForEach(o) { u in
                (pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))) {
                    radek(u, odlozeny: true)
                    Button("Pustit") { pousti.insert(u.id); Task { await v.pustUkol(u); pousti.remove(u.id) } }
                        .buttonStyle(Tlacitko(vyska: 44)).fixedSize().disabled(pousti.contains(u.id) || !v.spojeno || v.odlozeneSePosunuly).accessibilityLabel("Pustit úkol č. \(u.id)")
                }.id("u\(u.id)")
                if u.id != o.last?.id { Divider() }
            } } } }
        }
        if !hot.isEmpty {
            Button(hotove ? "Skrýt hotové" : "Ukázat hotové (\(hot.count))") { withAnimation { hotove.toggle() } }.buttonStyle(Textove()).font(.footnote)
            if hotove { seznam(hot) }
        }
    }
    private func seznam(_ l: [Ukol]) -> some View {
        Karta { VStack(spacing: 12) { ForEach(l) { u in radek(u).id("u\(u.id)"); if u.id != l.last?.id { Divider() } } } }
    }
    private func radek(_ u: Ukol, odlozeny: Bool = false) -> some View {
        Button { if v.umi.contains("ukoly") { uprava = u } else { v.hlaska = "Měnit úkoly server zatím neumí. Napiš to Jarvisovi v Chatu." } } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Cesky.nelamat(u.text)).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                    Text(["č. \(u.id)", u.agent.isEmpty ? nil : Cesky.jmeno(u.agent), u.hotovy ? nil : u.odhad.map { "hotovo asi \(Cas.stejnyDen($0, v.ted()) ? "" : Cas.den($0, v.ted()).lowercased() + " ")\(Cas.hodiny($0))" }].compactMap { $0 }.joined(separator: ", ")).font(.footnote).foregroundStyle(Barva.slabsi).multilineTextAlignment(.leading)
                    if u.hotovy { Label(u.zruseny ? "zrušeno" : "hotovo", systemImage: u.zruseny ? "xmark" : "checkmark").font(.footnote).foregroundStyle(u.zruseny ? Barva.slabsi : Barva.ok) }
                    else if u.stav == "stoji" { Label("stojí" + (u.cekaNa.map { ": " + Cesky.nelamat($0) } ?? ""), systemImage: "pause.circle.fill").font(.footnote).foregroundStyle(odlozeny ? Barva.slabsi : Barva.chyba).multilineTextAlignment(.leading) }
                    else if u.stav == "ceka" { Label(Cesky.nelamat(u.proc ?? "čeká"), systemImage: "hourglass").font(.footnote).foregroundStyle(Barva.pozor).multilineTextAlignment(.leading) }
                }
                Spacer(minLength: 0)
                if !u.hotovy, let p = u.procent { Text("\(p) %").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Barva.slabsi).fixedSize() }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    @ViewBuilder private var lide: some View {
        Nadpis("Pracovníci")
        if v.pracovnici.neumi { Karta { Text("Výkon pracovníků server zatím neumí.").font(.subheadline).foregroundStyle(Barva.slabsi) } }
        else if v.pracovnici.data == nil { Karta { if let c = v.pracovnici.chyba { Label(c, systemImage: "wifi.slash").font(.subheadline).foregroundStyle(Barva.pozor) } else { ProgressView() } } }
        if let l = v.pracovnici.data {
            if v.pracovnici.pcSpi, let k = v.pracovnici.kdy { StaraData(kdy: k, pcSpi: true) }
            else if v.spojeno, let k = v.pracovnici.kdy, v.pracovnici.chyba != nil || v.ted().timeIntervalSince(k) > 1800 { Poznamka("Stav \(Cas.stari(k, v.ted())), novější údaje nejsou.") }
            ForEach(l) { p in
                Karta {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { Text(p.jmeno).font(.headline); Spacer(); if let z = p.strojZije { Label(z ? "stroj běží" : "stroj vypnutý", systemImage: z ? "desktopcomputer" : "powersleep").font(.caption).foregroundStyle(z ? Barva.ok : Barva.slabsi) } }
                        let udaje: [(String, String)] = [("dnes", p.dnes), ("za týden", p.tyden), ("kreditů", p.kredity)].compactMap { n, h in h.map { (n, "\($0)") } }
                        if !udaje.isEmpty { HStack(spacing: 22) { ForEach(udaje, id: \.0) { u in VStack(alignment: .leading) { Text(u.1).font(.title3.weight(.semibold)).monospacedDigit(); Text(u.0).font(.caption).foregroundStyle(Barva.slabsi) } } } }
                        if let t = p.veta { Text(Cesky.nelamat(t)).font(.subheadline).foregroundStyle(Barva.slabsi) }
                        if let s = p.splneno, let c = p.celkem { Label("postup splněn \(s) z \(c)", systemImage: s == c ? "checkmark.circle" : "exclamationmark.triangle").font(.footnote).foregroundStyle(s == c ? Barva.ok : Barva.pozor) }
                        if let n = p.nabor { Text("Nábor: \(n)").font(.subheadline).foregroundStyle(Barva.slabsi) }
                    }
                }
            }
        }
    }
    @ViewBuilder private var agenti: some View {
        if !v.agenti.isEmpty {
            Nadpis("Agenti")
            if v.spojeno, !v.umi.contains("agent") { Poznamka("Psát agentům přímo server zatím neumí. Vzkaz předá Jarvis.") }
            Karta { VStack(spacing: 10) {
                ForEach(v.agenti) { a in
                    let psat = v.psatelni.contains(a.jmeno) && v.umi.contains("agent")
                    Button { if psat { agent = a } } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Text(Cesky.jmeno(a.jmeno).prefix(1).uppercased()).font(.system(size: 16, weight: .semibold)).foregroundStyle(Barva.text).frame(width: 36, height: 36).background(Barva.plocha2, in: Circle())
                                .overlay(alignment: .bottomTrailing) { Circle().fill(barva(a.stav)).frame(width: 11, height: 11).overlay(Circle().strokeBorder(Barva.plocha, lineWidth: 2)) }.accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack { Text(Cesky.jmeno(a.jmeno)).font(.body.weight(.medium)); Text(a.slovo).font(.footnote).foregroundStyle(Barva.slabsi) }
                                if !a.dela.isEmpty { Text(Cesky.nelamat(a.dela)).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(2).multilineTextAlignment(.leading) }
                            }
                            Spacer(minLength: 0)
                            if psat { Image(systemName: "bubble.left").foregroundStyle(Barva.akcent) }
                        }.frame(minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityHint(psat ? "Napsat agentovi" : "")
                    if a.jmeno != v.agenti.last?.jmeno { Cara() }
                }
            } }
        }
    }
    private func barva(_ s: String) -> Color { switch s { case "pracuje": return Barva.ok; case "potrebuje_te": return Barva.pozor; case "stoji": return Barva.chyba; default: return Barva.nevim } }
}
extension Agent: Hashable { func hash(into h: inout Hasher) { h.combine(jmeno) } }
extension Cas { static func stejnyDen(_ a: Date, _ b: Date) -> Bool { dnu(od: a, do: b) == 0 } }

struct KartaOtazky: View {
    let o: Otazka
    var otevri: ((String) async -> Void)?
    @State private var otevira = false
    @State private var vyskaTextu: CGFloat = 60
    @ScaledMetric(relativeTo: .callout) private var stropTextu: CGFloat = 100
    @EnvironmentObject var v: Velin
    @State private var vlastni = false
    @State private var text = ""
    @State private var posila = false
    @State private var kPotvrzeni: Otazka?
    var body: some View {
        Karta {
            VStack(alignment: .leading, spacing: 12) {
                Text([Cesky.jmeno(o.agent), o.cas.map { "čeká \(Cas.trvani($0, v.ted()))" }].compactMap { $0 }.joined(separator: ", ")).font(.footnote).foregroundStyle(Barva.slabsi)
                if let otevri {
                    HStack(alignment: .top, spacing: 0) {
                        TextOdpovedi(text: o.text).font(o.text.count < 160 ? .title3.weight(.semibold) : .body)
                        if let id = o.vystupId { NahledOtazky(id: id) { await otevri(id) } }
                    }
                }
                else {
                    ScrollView { TextOdpovedi(text: o.text).font(.callout).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { vyskaTextu = $0 } }
                        .scrollBounceBehavior(.basedOnSize).frame(height: min(vyskaTextu, stropTextu))
                    if vyskaTextu > stropTextu + 1 { Label("Otázka pokračuje, posuň text.", systemImage: "arrow.up.and.down").font(.caption).foregroundStyle(Barva.pozor) }
                }
                if let otevri, let id = o.vystupId {
                    Button { otevira = true; Task { await otevri(id); otevira = false } } label: { Label(otevira ? "Otevírám…" : "Podívat se, o co jde", systemImage: "eye") }
                        .buttonStyle(Textove()).font(.callout.weight(.medium)).disabled(otevira)
                }
                if let n = v.nejiste[o.id] { Label(n, systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(Barva.pozor) }
                if let u = o.ucel, !o.text.contains(u) { Text(Cesky.nelamat(u)).font(.subheadline).foregroundStyle(Barva.slabsi) }
                if o.oKreditech { kredity }
                else if o.vOkne { Label("Vyřiď v okně na PC.", systemImage: "desktopcomputer").font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi) }
                else {
                    VStack(spacing: 4) {
                        Moznosti { ForEach(o.moznosti, id: \.self) { m in Button(Cesky.nelamat(m)) { posli(m) }.buttonStyle(Tlacitko(hlavni: m == o.moznosti.first && !vlastni, siroke: true, vyska: vyskaTlacitka)) } }
                        Button(vlastni ? "Zavřít" : "Odpovědět jinak") { vlastni.toggle() }.buttonStyle(Textove()).font(.callout)
                    }.frame(maxWidth: .infinity).disabled(posila || !v.spojeno || v.otazkySePosunuly)
                    if vlastni { pole("Vlastní odpověď", "Poslat") { posli(text) } }
                }
            }
        }
    }
    private var vyskaTlacitka: CGFloat { otevri == nil ? 44 : 50 }
    @ViewBuilder private var kredity: some View {
        let prosla = o.vyprsela(v.ted())
        Label(o.castka.map { "Nejvýš \($0)" } ?? "Částku nejde přečíst", systemImage: "creditcard").font(.title3.weight(.semibold))
        if let a = o.proAgenta { Text("Utratí \(Cesky.jmeno(a))").font(.subheadline).foregroundStyle(Barva.slabsi) }
        if let p = o.platiDo { Text(prosla ? "Žádost vypršela, agent se musí zeptat znovu." : "Platí \(Cas.platnost(p, v.ted())).").font(.caption).foregroundStyle(Barva.slabsi) }
        if !prosla, o.kPodpisu == nil || !v.smiKredity { Label("Schval v okně na PC.", systemImage: "desktopcomputer").font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi) }
        if o.kPodpisu != nil {
            if !v.smiKredity, !prosla { Text(KlicSchvaleni.duvod.isEmpty ? "Aby to šlo i tady: Nastavení → Přihlásit znovu, kódem z okna Kanceláře." : KlicSchvaleni.duvod).font(.caption).foregroundStyle(Barva.slabsi) }
            if v.faceIdZmena, !prosla { Text(KlicSchvaleni.vetaZmena).font(.caption).foregroundStyle(Barva.pozor) }
            VStack(spacing: 4) {
                Moznosti {
                    if v.smiKredity { Button("Schválit…") { kPotvrzeni = o }.buttonStyle(Tlacitko(hlavni: !vlastni, siroke: true, vyska: vyskaTlacitka)).disabled(prosla) }
                    Button("Zamítnout") { spust { await v.zamitni(o, "") } }.buttonStyle(Tlacitko(siroke: true, vyska: vyskaTlacitka))
                }
                Button(vlastni ? "Zavřít" : "Zamítnout s poznámkou") { vlastni.toggle() }.buttonStyle(Textove()).font(.callout)
            }.frame(maxWidth: .infinity).disabled(posila || !v.spojeno || v.otazkySePosunuly)
            .sheet(item: $kPotvrzeni) { PotvrzeniUtraty(o: $0).zakryt(list: true) }
            if vlastni {
                pole("Proč ne, co jinak", "Zamítnout") { spust { await v.zamitni(o, text) } }
                Text("Poznámkou se nic neschválí, žádost se s ní zamítne.").font(.caption).foregroundStyle(Barva.slabsi)
            }
        }
    }
    private func pole(_ napoveda: String, _ tlacitko: String, _ akce: @escaping () -> Void) -> some View {
        HStack {
            TextField(napoveda, text: $text, axis: .vertical).lineLimit(1...5).padding(12).background(Barva.plocha2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            Button(tlacitko, action: akce).buttonStyle(Tlacitko(hlavni: true)).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty || posila || !v.spojeno || v.otazkySePosunuly)
        }
    }
    private func spust(_ p: @escaping () async -> Void) { guard !posila else { return }; posila = true; Task { await p(); posila = false } }
    private func posli(_ t: String) { guard !posila else { return }; posila = true; Task { await v.odpovez(o, t); posila = false } }
}

private struct NahledOtazky: View {
    let id: String
    let otevri: () async -> Void
    @EnvironmentObject var v: Velin
    @State private var obrazek: UIImage?
    var body: some View {
        Group {
            if let obrazek {
                Button { Task { await otevri() } } label: { Image(uiImage: obrazek).resizable().scaledToFill().frame(width: 62, height: 84).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).contentShape(Rectangle()) }
                    .padding(.leading, 14)
                    .buttonStyle(.plain).accessibilityHidden(true)
            } else { Color.clear.frame(width: 0, height: 0) }
        }
        .task(id: "\(v.spojeno)\(v.vystupyZmena)") {
            guard obrazek == nil, let s = v.spojeni, let d = try? await s.volej("GET", "api/vystupy/\(v.cast(id))/nahled", nil), let u = UIImage(data: d) else { return }
            obrazek = await u.byPreparingThumbnail(ofSize: CGSize(width: 252 * max(1, u.size.width / max(u.size.height, 1)), height: 252 * max(1, u.size.height / max(u.size.width, 1))))
        }
    }
}

struct PotvrzeniUtraty: View {
    let o: Otazka
    var zOkna = false
    @EnvironmentObject var v: Velin
    @Environment(\.dismiss) private var zavri
    @State private var posila = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if zOkna { Text("V okně na PC někdo klikl na schválení. Platí až po tvém Face ID tady.").font(.subheadline).foregroundStyle(Barva.slabsi) }
                    Text(o.zkouska ? "Zkouška, nic se neutratí" : "Nejvýš \(o.castka ?? "")").font(.largeTitle.weight(.bold))
                    Karta { VStack(alignment: .leading, spacing: 12) {
                        radek("Na co", o.ucel ?? "")
                        if let a = o.proAgenta { radek("Kdo utratí", Cesky.jmeno(a)) }
                        if let p = o.platiDo { radek("Platí", Cas.platnost(p, v.ted())) }
                        VStack(alignment: .leading, spacing: 4) { Text("Celá žádost").font(.footnote).foregroundStyle(Barva.slabsi); TextOdpovedi(text: o.text).font(.callout) }
                    } }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                if let p = proc { Text(p).font(.footnote).foregroundStyle(Barva.pozor).multilineTextAlignment(.center) }
                Button { posila = true; Task { await v.schval(o); posila = false; if !zOkna { zavri() } } } label: { Label("Schválit \(o.castka ?? "")", systemImage: "faceid").frame(maxWidth: .infinity) }
                    .buttonStyle(Tlacitko(hlavni: true, vyska: 52)).disabled(posila || !v.spojeno || o.vyprsela(v.ted()))
                if zOkna { Button("Zamítnout") { posila = true; Task { await v.zamitni(o, ""); posila = false } }.buttonStyle(Tlacitko(siroke: true)).disabled(posila || !v.spojeno) }
                }.padding(20).background(Barva.list)
            }
            .background(Barva.list).navigationTitle("Schválit útratu").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(zOkna ? "Později" : "Zpět") { if zOkna { v.odlozenaPotvrzeni[o.id] = o.cekaNaTelefon } else { zavri() } }.disabled(posila) } }
        }
        .onChange(of: v.zavriListy) { if !posila { zavri() } }
        .interactiveDismissDisabled(posila)
        .presentationDetents([.medium, .large]).presentationBackground(Barva.list)
    }
    private var proc: String? {
        if o.vyprsela(v.ted()) { return "Žádost vypršela, agent se musí zeptat znovu." }
        return v.spojeno ? nil : "Bez spojení schválit nejde."
    }
    private func radek(_ n: String, _ h: String) -> some View {
        VStack(alignment: .leading, spacing: 2) { Text(n).font(.footnote).foregroundStyle(Barva.slabsi); Text(h).font(.body) }
    }
}

struct UpravaUkolu: View {
    let ukol: Ukol?
    @EnvironmentObject var v: Velin
    @Environment(\.dismiss) private var zavri
    @State private var text = ""
    @State private var agent = ""
    @State private var uklada = false
    @State private var zrusit = false
    @State private var hotovo = false
    @State private var konec = false
    @State private var klic = UUID().uuidString.lowercased()
    var body: some View {
        NavigationStack {
            Form {
                TextField("Co je potřeba", text: $text, axis: .vertical).lineLimit(2...6)
                Picker("Kdo", selection: $agent) {
                    Text("Rozhodne Jarvis").tag("")
                    ForEach(v.agenti) { Text(Cesky.jmeno($0.jmeno)).tag($0.jmeno) }
                    if !agent.isEmpty, !v.agenti.contains(where: { $0.jmeno == agent }) { Text(agent).tag(agent) }
                }.disabled(ukol?.hotovy ?? false)
                if let ukol, !ukol.hotovy { Button("Označit jako hotový") { hotovo = true }.disabled(uklada)
                        .confirmationDialog("Je úkol hotový?", isPresented: $hotovo, titleVisibility: .visible) {
                            Button("Ano, je hotový") { uloz { await v.zmenUkol(ukol, zmeny(ukol).filter { $0.key == "text" && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.merging(["stav": "hotovo"]) { _, b in b }) } }
                            Button("Zpět", role: .cancel) {}
                        } message: { Text("Vrátit mezi rozdělané ho z telefonu nejde." + (agent != ukol.agent ? " Změna v poli Kdo se neuloží." : "")) }
                    Button("Zrušit úkol", role: .destructive) { zrusit = true }.disabled(uklada)
                        .confirmationDialog("Zrušit úkol?", isPresented: $zrusit, titleVisibility: .visible) {
                            Button("Zrušit úkol", role: .destructive) { uloz { await v.zmenUkol(ukol, ["stav": "zruseno"]) } }
                            Button("Zpět", role: .cancel) {}
                        } message: { Text(ukol.agent.isEmpty ? "Přestane se na něm pracovat." : "\(Cesky.jmeno(ukol.agent)) se to dozví a přestane na něm pracovat.") }
                }
            }
            .scrollContentBackground(.hidden).background(Barva.list)
            .navigationTitle(ukol.map { "Úkol č. \($0.id)" } ?? "Nový úkol").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { konec = true; if ukol == nil { v.novyKoncept = nil }; zavri() } }
                ToolbarItem(placement: .confirmationAction) { Button("Uložit") { uloz { if let ukol { let z = zmeny(ukol); return z.isEmpty ? true : await v.zmenUkol(ukol, z) } else { return await v.novyUkol(text, agent.isEmpty ? nil : agent, klic: klic) } } }.disabled(uklada || text.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
        }
        .presentationDetents([.medium, .large]).presentationBackground(Barva.list)
        .onAppear {
            text = ukol?.text ?? ""; agent = ukol?.agent ?? ""
            if ukol == nil, let k = v.novyKoncept { text = k.text; agent = k.agent; klic = k.klic }
        }
        .onChange(of: text) { odloz() }.onChange(of: agent) { odloz() }
    }
    private func odloz() {
        guard ukol == nil, !uklada, !konec else { return }
        v.novyKoncept = text.isEmpty ? nil : (text, agent, klic)
    }
    private func zmeny(_ u: Ukol) -> [String: Any] {
        var z: [String: Any] = [:]
        if text != u.text { z["text"] = text }
        if agent != u.agent { z["agent"] = agent.isEmpty ? "Jarvis" : agent }
        return z
    }
    private func uloz(_ p: @escaping () async -> Bool) { uklada = true; Task { if await p() { konec = true; if ukol == nil { v.novyKoncept = nil }; zavri() }; uklada = false } }
}
