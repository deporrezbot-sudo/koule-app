import SwiftUI

struct KadrView: View {
    @EnvironmentObject var k: KadrStav
    @EnvironmentObject var v: Velin
    @State private var skupina: Skupina?
    @State private var post: Post?
    @State private var hledat = ""
    @State private var novy = false
    @State private var ukazSkoncene = false

    private var vse: [Hrac] { k.hraci }
    private func projde(_ h: Hrac) -> Bool { (skupina == nil || h.skupina == skupina) && (post == nil || h.post == post) }
    private var nalezeni: [Hrac] { Kadr.serad(Kadr.hledej(vse, hledat).filter(projde)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let kdy = k.kadr.kdy, k.kadr.data != nil, k.kadr.chyba != nil || !v.spojeno { StaraData(kdy: kdy) }
                if k.kadr.neumi { Prazdno(znak: "hourglass", text: "Server tohle zatím neumí", pod: "Kádr přibude s novější verzí brány.") }
                else if let d = k.kadr.data {
                    if d.isEmpty {
                        VStack(spacing: 12) {
                            Prazdno(znak: "person.3", text: "Zatím žádní hráči", pod: "Přidej prvního hráče, nebo zkus soupisku načíst znovu tažením dolů.")
                            Button("Přidat hráče") { novy = true }.buttonStyle(Tlacitko(hlavni: true))
                        }.frame(maxWidth: .infinity)
                    } else { obsah }
                } else if let c = k.kadr.chyba { ChybaZnovu(text: c) { await k.obnovKadr() } }
                else { Kostra(kolik: 6) }
            }.padding(.horizontal, 16).padding(.vertical, 12)
        }
        .mekkyDole().background(Pozadi())
        .navigationTitle("Kádr")
        .searchable(text: $hledat, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Hledat hráče")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { novy = true } label: { Image(systemName: "plus") }.accessibilityLabel("Přidat hráče") } }
        .navigationDestination(for: HracOdkaz.self) { KartaHraceView(id: $0.id) }
        .sheet(isPresented: $novy) { UpravaHrace(puvodni: nil).zakryt(list: true) }
        .refreshable { await k.obnovKadr() }
        .task(id: v.spojeno) { await k.obnovKadr() }
    }

    @ViewBuilder private var obsah: some View {
        let tym = vse.filter(\.naTrenink)
        souhrn(tym)
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Filtr(t: "Všichni", je: skupina == nil) { skupina = nil }
                ForEach([Skupina.A, .mezi, .B, .SZ], id: \.self) { s in if vse.contains(where: { $0.skupina == s }) { Filtr(t: s.nazev, je: skupina == s) { skupina = skupina == s ? nil : s } } }
                Divider().frame(height: 24)
                ForEach(Post.allCases) { p in Filtr(t: p.mnozne, je: post == p) { post = post == p ? nil : p } }
            }.padding(.vertical, 2)
        }
        let n = nalezeni
        let aktivni = n.filter(\.naTrenink), testovani = n.filter { !$0.trenuje && $0.aktivni }, skoncili = n.filter { !$0.aktivni }
        if n.isEmpty { Prazdno(znak: "magnifyingglass", text: "Nikdo takový", pod: "Zkus jiný filtr nebo jméno.") }
        let bezUdaju = aktivni.filter(\.chybiUdaje)
        if !bezUdaju.isEmpty { Label(Cesky.pocet(bezUdaju.count, "hráč nemá", "hráči nemají", "hráčů nemá") + " vyplněný post nebo skupinu – doplň na kartě.", systemImage: "pencil.circle").font(.footnote.weight(.medium)).foregroundStyle(Barva.pozor) }
        ForEach(Post.allCases) { p in
            let x = aktivni.filter { $0.post == p }
            if !x.isEmpty { Nadpis("\(p.mnozne) · \(x.count)"); seznam(x) }
        }
        let bezPostu = aktivni.filter { $0.post == nil }
        if !bezPostu.isEmpty { Nadpis("Bez postu · \(bezPostu.count)"); seznam(bezPostu) }
        if !testovani.isEmpty { Nadpis("Jen testovaní · \(testovani.count)"); Poznamka("Starší žáci: testují se, do docházky ani dresů nejdou."); seznam(testovani) }
        if !skoncili.isEmpty {
            Button { withAnimation(.snappy) { ukazSkoncene.toggle() } } label: {
                HStack { Text("Skončili · \(skoncili.count)").font(.title3.weight(.semibold)).foregroundStyle(Barva.text); Spacer(); Image(systemName: ukazSkoncene ? "chevron.up" : "chevron.down").foregroundStyle(Barva.slabsi) }.padding(.top, 14).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if ukazSkoncene { seznam(skoncili) }
        }
    }
    private func souhrn(_ tym: [Hrac]) -> some View {
        HStack(spacing: 8) {
            Pocet(n: tym.count, t: "v týmu")
            Pocet(n: tym.filter { $0.post == .brankar }.count, t: "brankáři")
            Pocet(n: tym.filter { $0.post == .obrance }.count, t: "obránci")
            Pocet(n: tym.filter { $0.post == .utocnik }.count, t: "útočníci")
        }
    }
    private func seznam(_ x: [Hrac]) -> some View {
        VStack(spacing: 0) {
            ForEach(x) { h in
                if h.id != x.first?.id { Divider().padding(.leading, 68) }
                NavigationLink(value: HracOdkaz(id: h.id)) { RadekHrace(h: h) }.buttonStyle(Stisk())
            }
        }.sklo()
    }
}

struct RadekHrace: View {
    let h: Hrac
    var body: some View {
        HStack(spacing: 12) {
            HracKolecko(h: h, strana: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(h.jmeno).font(.body.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(2).multilineTextAlignment(.leading)
                HStack(spacing: 5) {
                    if let s = h.skupina { Stitek(s.nazev, barva: KadrBarvy.skupina(s)) }
                    if let p = h.post { Stitek(p.nazev) }
                    if h.chybiUdaje { Stitek("doplnit", barva: Barva.pozor) }
                    if !h.aktivni { Stitek("skončil") } else if !h.trenuje { Stitek("jen testy") }
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            if let v = h.vek { Text("\(v) let").font(.subheadline).foregroundStyle(Barva.slabsi).fixedSize() }
            Sipka()
        }.padding(.horizontal, 14).padding(.vertical, 10).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct KartaHraceView: View {
    let id: String
    @EnvironmentObject var k: KadrStav
    @EnvironmentObject var v: Velin
    @State private var uprava = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let h = k.hrac(id) {
                    hlavicka(h)
                    if let c = k.karta(id) { podrobnosti(c) }
                    else if let ch = k.chybaKarty(id) { ChybaZnovu(text: ch) { await k.nactiKartu(id) } }
                    else { Kostra(kolik: 3) }
                } else if k.kadr.data != nil { Prazdno(znak: "person.crop.circle.badge.questionmark", text: "Hráč už v kádru není") }
                else { Kostra(kolik: 3) }
            }.padding(.horizontal, 16).padding(.vertical, 12)
        }
        .mekkyDole().background(Pozadi())
        .navigationTitle(k.hrac(id)?.kratce ?? "Hráč").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Upravit") { uprava = true }.disabled(k.hrac(id) == nil) } }
        .sheet(isPresented: $uprava) { UpravaHrace(puvodni: k.hrac(id)).zakryt(list: true) }
        .refreshable { await k.nactiKartu(id) }
        .task(id: v.spojeno) { await k.nactiKartu(id) }
    }
    private func hlavicka(_ h: Hrac) -> some View {
        Karta {
            HStack(spacing: 16) {
                HracKolecko(h: h, strana: 72)
                VStack(alignment: .leading, spacing: 4) {
                    Text(h.jmeno).font(.title2.weight(.bold)).foregroundStyle(Barva.text)
                    Text([h.post?.nazev ?? "post nevyplněný", h.skupina?.nazev ?? "skupina nevyplněná", h.vek.map { "\($0) let" }].compactMap { $0 }.joined(separator: " · ")).font(.subheadline).foregroundStyle(Barva.slabsi)
                    HStack(spacing: 5) {
                        if !h.aktivni { Stitek("skončil") } else if !h.trenuje { Stitek("jen testy") }
                        if h.chybiUdaje { Stitek("doplnit údaje", barva: Barva.pozor) }
                    }
                }
            }
        }
    }
    @ViewBuilder private func podrobnosti(_ c: KartaHrace) -> some View {
        Nadpis("Docházka")
        Karta {
            HStack(alignment: .center, spacing: 18) {
                ZStack {
                    Circle().stroke(Barva.plocha2, lineWidth: 8)
                    Circle().trim(from: 0, to: CGFloat(c.procent ?? 0) / 100).stroke(KadrBarvy.stav(.prijde), style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90))
                    Text(c.procent.map { "\($0) %" } ?? "–").font(.headline.weight(.bold)).monospacedDigit().foregroundStyle(Barva.text)
                }.frame(width: 74, height: 74)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Byl \(c.byl) z \(c.akci)").font(.body.weight(.semibold)).foregroundStyle(Barva.text)
                    Text("omluven \(c.omluven) · nepřišel \(c.neprijde)").font(.subheadline).foregroundStyle(Barva.slabsi)
                    if let n = c.naposledy, let d = Cas.cti(n) { Text("naposledy " + Cas.denDatum(d).lowercased()).font(.subheadline).foregroundStyle(Barva.slabsi) }
                }
                Spacer(minLength: 0)
            }
        }
        Nadpis("Testy")
        if c.testy.isEmpty { Karta { Text("Zatím bez měření.").foregroundStyle(Barva.slabsi) } }
        else {
            VStack(spacing: 0) {
                ForEach(c.testy) { t in
                    if t.id != c.testy.first?.id { Divider().padding(.leading, 16) }
                    RadekTestu(t: t)
                }
            }.sklo()
        }
        if !c.dovednosti.isEmpty {
            Nadpis("Dovednosti")
            Karta {
                VStack(spacing: 10) {
                    ForEach(Array(c.dovednosti.enumerated()), id: \.offset) { _, d in
                        HStack(spacing: 10) {
                            Text(d.nazev).font(.subheadline).foregroundStyle(Barva.text).frame(width: 120, alignment: .leading).lineLimit(1)
                            GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Barva.plocha2); Capsule().fill(KadrBarvy.skupina(.A)).frame(width: g.size.width * CGFloat(d.uroven) / 10) } }.frame(height: 8)
                            Text("\(d.uroven)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Barva.text).frame(width: 22, alignment: .trailing)
                        }.accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

struct RadekTestu: View {
    let t: KartaHrace.Test
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(t.nazev).font(.body.weight(.semibold)).foregroundStyle(Barva.text)
                Spacer()
                if let p = t.poradi, let z = t.z { Text("\(p). z \(z)").font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi) }
            }
            HStack(spacing: 8) {
                ForEach(Array(t.mereni.enumerated()), id: \.offset) { i, m in
                    if i > 0 { Image(systemName: "arrow.right").font(.footnote).foregroundStyle(Barva.slabsi) }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(PrehledTestu.cislo(m.hodnota, t.jednotka)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Barva.text)
                        Text(m.kolo.map { "\($0). test" } ?? m.datum.flatMap(Cas.cti).map(Cas.denDatum) ?? "měření").font(.footnote).foregroundStyle(Barva.slabsi)
                    }
                }
                Spacer(minLength: 0)
                if let z = t.zlepseni, z != 0 {
                    Label(PrehledTestu.cislo(abs(z), t.jednotka), systemImage: z > 0 ? "arrow.up.right" : "arrow.down.right").font(.subheadline.weight(.bold))
                        .foregroundStyle(z > 0 ? KadrBarvy.stav(.prijde) : KadrBarvy.stav(.neprijde))
                        .accessibilityLabel(z > 0 ? "zlepšení" : "zhoršení")
                }
            }
            if let p = t.prumer { Text("průměr kategorie " + PrehledTestu.cislo(p, t.jednotka)).font(.footnote).foregroundStyle(Barva.slabsi) }
        }.padding(.horizontal, 16).padding(.vertical, 11)
    }
}

struct UpravaHrace: View {
    let puvodni: Hrac?
    @EnvironmentObject var k: KadrStav
    @Environment(\.dismiss) private var zavri
    @State private var h = Hrac(id: "", jmeno: "", post: nil, skupina: nil)
    @State private var cislo = ""
    @State private var vek = ""
    @State private var ukladam = false
    @State private var chyba: String?
    @State private var nacteno = false
    @State private var zahodit = false
    private var jdeUlozit: Bool { !h.jmeno.trimmingCharacters(in: .whitespaces).isEmpty && !ukladam && (cislo.isEmpty || Int(cislo).map { (0...99).contains($0) } == true) }
    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("Jméno a příjmení", text: $h.jmeno).textContentType(.name).autocorrectionDisabled() }
                Section("Post") {
                    Picker("Post", selection: $h.post) { Text("Nevím").tag(Post?.none); ForEach(Post.allCases) { Text($0.nazev).tag(Post?.some($0)) } }.pickerStyle(.segmented)
                }
                Section("Skupina") {
                    Picker("Skupina", selection: $h.skupina) { Text("Nevím").tag(Skupina?.none); ForEach(Skupina.allCases) { Text($0.nazev).tag(Skupina?.some($0)) } }
                }
                Section {
                    HStack { Text("Číslo dresu"); Spacer(); TextField("–", text: $cislo).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 80).accessibilityLabel("Číslo dresu") }
                    HStack { Text("Věk"); Spacer(); TextField("–", text: $vek).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 80).accessibilityLabel("Věk") }
                }
                Section {
                    Toggle("Trénuje s týmem", isOn: $h.trenuje).toggleStyle(Prepinac())
                    Toggle("Skončil", isOn: Binding(get: { !h.aktivni }, set: { h.aktivni = !$0 })).toggleStyle(Prepinac())
                } footer: { Text("Kdo netrénuje, jen se testuje. Kdo skončil, zůstává kvůli historii, ale nenabízí se.") }
                if let chyba { Section { Label(chyba, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Barva.chyba) } }
            }
            .scrollContentBackground(.hidden).background(Pozadi())
            .navigationTitle(puvodni == nil ? "Nový hráč" : "Upravit hráče").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { if zmeneno { zahodit = true } else { zavri() } } }
                ToolbarItem(placement: .confirmationAction) { if ukladam { ProgressView() } else { Button("Uložit") { Task { await uloz() } }.disabled(!jdeUlozit) } }
            }
            .onAppear { guard !nacteno else { return }; nacteno = true; if let puvodni { h = puvodni; cislo = puvodni.cislo.map(String.init) ?? ""; vek = puvodni.vek.map(String.init) ?? "" } }
        }
        .interactiveDismissDisabled(ukladam || zmeneno)
        .confirmationDialog("Změny nejsou uložené", isPresented: $zahodit, titleVisibility: .visible) { Button("Zahodit změny", role: .destructive) { zavri() }; Button("Pokračovat v úpravách", role: .cancel) {} }
    }
    private var zmeneno: Bool { nacteno && (h != (puvodni ?? Hrac(id: "", jmeno: "", post: nil, skupina: nil)) || cislo != (puvodni?.cislo.map(String.init) ?? "") || vek != (puvodni?.vek.map(String.init) ?? "")) }
    private func uloz() async {
        ukladam = true; chyba = nil
        var n = h
        n.jmeno = n.jmeno.trimmingCharacters(in: .whitespacesAndNewlines)
        n.cislo = Int(cislo); n.vek = Int(vek)
        do { _ = try await k.uloz(puvodni, n); zavri() } catch { chyba = error.localizedDescription }
        ukladam = false
    }
}
