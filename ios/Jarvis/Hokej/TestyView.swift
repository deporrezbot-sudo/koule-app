import SwiftUI

struct TestyView: View {
    @EnvironmentObject var k: KadrStav
    @EnvironmentObject var v: Velin
    @State private var zadani: Zadani?
    struct Zadani: Identifiable { var test: PrehledTestu.Test?; var id: String { test?.nazev ?? "+" } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let kdy = k.testy.kdy, k.testy.data != nil, k.testy.chyba != nil || !v.spojeno { StaraData(kdy: kdy) }
                if k.testy.neumi { Prazdno(znak: "hourglass", text: "Server testy zatím neumí") }
                else if let d = k.testy.data {
                    ForEach(k.konceptyTestu.values.sorted { $0.klic < $1.klic }, id: \.klic) { x in
                        Button { zadani = Zadani(test: d.testy.first { $0.nazev == x.test }) } label: {
                            Label("Rozdělané měření: \(x.test ?? (x.nazev.isEmpty ? "nový test" : x.nazev)) (\(x.vyplneno)) – pokračovat", systemImage: "pencil.circle.fill")
                        }.buttonStyle(Tlacitko(siroke: true))
                    }
                    if d.testy.isEmpty {
                        VStack(spacing: 12) {
                            Prazdno(znak: "stopwatch", text: "Zatím žádné testy", pod: "Zadej první měření přímo na ledě.")
                            Button("Nový test") { zadani = Zadani(test: nil) }.buttonStyle(Tlacitko(hlavni: true))
                        }.frame(maxWidth: .infinity)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(d.testy) { t in
                                if t.id != d.testy.first?.id { Divider().padding(.leading, 64) }
                                NavigationLink(value: TestOdkaz(nazev: t.nazev)) {
                                    HStack(spacing: 12) {
                                        Ikona(znak: t.vicLepsi == false ? "stopwatch" : "chart.line.uptrend.xyaxis")
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(t.nazev).font(.body.weight(.semibold)).foregroundStyle(Barva.text)
                                            Text([t.hracu == 0 ? "zatím neměřeno" : Cesky.pocet(t.hracu, "hráč", "hráči", "hráčů"), t.jednotka.isEmpty ? nil : "v " + (["s": "sekundách", "min": "minutách"][t.jednotka] ?? t.jednotka), t.vicLepsi.map { $0 ? "víc je líp" : "míň je líp" }].compactMap { $0 }.joined(separator: " · ")).font(.subheadline).foregroundStyle(Barva.slabsi)
                                        }
                                        Spacer(minLength: 0)
                                        Sipka()
                                    }.padding(.horizontal, 14).padding(.vertical, 11).contentShape(Rectangle())
                                }.buttonStyle(Stisk())
                            }
                        }.sklo()
                    }
                } else if let c = k.testy.chyba { ChybaZnovu(text: c) { await k.obnovTesty() } }
                else { Kostra(kolik: 5) }
            }.padding(.horizontal, 16).padding(.vertical, 12)
        }
        .mekkyDole().background(Pozadi())
        .navigationTitle("Testy")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { zadani = Zadani(test: nil) } label: { Image(systemName: "plus") }.accessibilityLabel("Nový test").disabled(k.testy.data == nil) } }
        .navigationDestination(for: TestOdkaz.self) { TestDetail(nazev: $0.nazev) }
        .sheet(item: $zadani) { ZadaniTestu(test: $0.test).zakryt(list: true) }
        .refreshable { await k.obnovTesty() }
        .task(id: v.spojeno) { await k.obnovKadr(); await k.obnovTesty() }
    }
}

struct TestOdkaz: Hashable { let nazev: String }

struct TestDetail: View {
    let nazev: String
    @EnvironmentObject var k: KadrStav
    @State private var skupina: Skupina?
    @State private var zadat = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let d = k.testy.data, let t = d.testy.first(where: { $0.nazev == nazev }) {
                    Button("Zadat měření") { zadat = true }.buttonStyle(Tlacitko(hlavni: true, siroke: true)).padding(.top, 4)
                    .sheet(isPresented: $zadat) { ZadaniTestu(test: t).zakryt(list: true) }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Filtr(t: "Všichni", je: skupina == nil) { skupina = nil }
                            ForEach(Skupina.allCases) { s in if k.hraci.contains(where: { $0.skupina == s && d.hraci[$0.id]?[nazev]?.isEmpty == false }) { Filtr(t: s.nazev, je: skupina == s) { skupina = skupina == s ? nil : s } } }
                        }
                    }
                    let ids = skupina.map { s in Set(k.hraci.filter { $0.skupina == s }.map(\.id)) }
                    let p = d.poradi(t, mezi: ids)
                    if p.isEmpty { Prazdno(znak: "stopwatch", text: skupina == nil ? "Zatím nikdo změřený" : "V téhle skupině nikdo změřený") }
                    else {
                        VStack(spacing: 0) {
                            ForEach(Array(p.enumerated()), id: \.offset) { i, x in
                                if i > 0 { Divider().padding(.leading, 60) }
                                radek(i + 1, x.hrac, t, d)
                            }
                        }.sklo()
                    }
                } else if k.testy.data != nil { Prazdno(znak: "stopwatch", text: "Test už není") }
                else { Kostra() }
            }.padding(.horizontal, 16).padding(.vertical, 12)
        }
        .mekkyDole().background(Pozadi())
        .navigationTitle(nazev).navigationBarTitleDisplayMode(.inline)
        .refreshable { await k.obnovTesty() }
    }
    private func radek(_ poradi: Int, _ id: String, _ t: PrehledTestu.Test, _ d: PrehledTestu) -> some View {
        let h = k.hrac(id), m = d.mereni(id, t.nazev), z = d.zlepseni(id, t)
        return NavigationLink(value: HracOdkaz(id: id)) {
            HStack(spacing: 10) {
                Text("\(poradi).").font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(poradi <= 3 ? Barva.text : Barva.slabsi).frame(width: 30, alignment: .trailing)
                HracKolecko(h: h, strana: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(h?.kratce ?? "Hráč").font(.body.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(1)
                    if m.count > 1, let a = m.first { Text("poprvé " + PrehledTestu.cislo(a.hodnota, t.jednotka)).font(.footnote).foregroundStyle(Barva.slabsi) }
                }
                Spacer(minLength: 0)
                if let z, z != 0 { Image(systemName: z > 0 ? "arrow.up.right" : "arrow.down.right").font(.footnote.weight(.bold)).foregroundStyle(z > 0 ? KadrBarvy.stav(.prijde) : KadrBarvy.stav(.neprijde)).accessibilityLabel(z > 0 ? "zlepšení" : "zhoršení") }
                Text(m.last.map { PrehledTestu.cislo($0.hodnota, t.jednotka) } ?? "–").font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Barva.text)
            }.padding(.horizontal, 12).padding(.vertical, 9).contentShape(Rectangle())
        }.buttonStyle(Stisk()).disabled(h == nil)
    }
}

struct ZadaniTestu: View {
    let test: PrehledTestu.Test?
    @EnvironmentObject var k: KadrStav
    @Environment(\.dismiss) private var zavri
    @State private var nazev = ""
    @State private var jednotka = ""
    @State private var datum = Date()
    @State private var hodnoty: [String: String] = [:]
    @State private var jenDnes = true
    @State private var ukladam = false
    @State private var chyba: String?
    @State private var obnoveno = false
    @State private var zahodit = false
    @FocusState private var pole: String?

    private var hraci: [Hrac] {
        let vse = Kadr.serad(k.hraci.filter(\.aktivni))
        guard jenDnes, let d = k.dnesniDochazka else { return vse }
        let p = Set(d.pritomni(vse).map(\.id))
        return p.isEmpty ? vse : vse.filter { p.contains($0.id) }
    }
    private var vysledky: [String: Double?] { hodnoty.compactMapValues { t in t.trimmingCharacters(in: .whitespaces).isEmpty ? nil : PrehledTestu.cti(t, mera) } }
    private var mera: String { test?.jednotka ?? jednotka }
    private var minuty: Bool { PrehledTestu.jsouMinuty(mera) }
    private var koncept: KonceptTestu { KonceptTestu(test: test?.nazev, nazev: nazev, jednotka: jednotka, datum: String(Cas.iso(datum).prefix(10)), hodnoty: hodnoty) }
    private func obnov() {
        guard !obnoveno else { return }
        obnoveno = true
        guard let x = k.konceptyTestu[test?.nazev ?? ""] else { return }
        nazev = x.nazev; jednotka = x.jednotka; hodnoty = x.hodnoty
        if let d = Cas.cti(x.datum) { datum = d }
        if !x.hodnoty.isEmpty { jenDnes = false }
    }
    private var spatne: Bool { hodnoty.contains { !$0.value.trimmingCharacters(in: .whitespaces).isEmpty && PrehledTestu.cti($0.value, mera) == nil } }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if test == nil {
                        TextField("Název testu (třeba Sprint 30 m)", text: $nazev)
                        TextField("Jednotka (s, cm, počet…)", text: $jednotka).autocorrectionDisabled().textInputAutocapitalization(.never)
                    } else { LabeledContent("Test", value: test!.nazev) }
                    DatePicker("Den", selection: $datum, displayedComponents: .date).environment(\.locale, Locale(identifier: "cs_CZ"))
                    if k.dnesniDochazka != nil { Toggle("Jen dnes přítomní", isOn: $jenDnes).toggleStyle(Prepinac()) }
                }
                Section("Výsledky" + (minuty ? " (minuty : vteřiny)" : test.map { $0.jednotka.isEmpty ? "" : " (\($0.jednotka))" } ?? "")) {
                    ForEach(hraci) { h in
                        HStack(spacing: 10) {
                            HracKolecko(h: h, strana: 30)
                            Text(h.kratce).foregroundStyle(Barva.text)
                            Spacer()
                            let barva = PrehledTestu.cti(hodnoty[h.id] ?? "", mera) == nil && !(hodnoty[h.id] ?? "").isEmpty ? Barva.chyba : Barva.text
                            if minuty {
                                let c = PrehledTestu.casti(hodnoty[h.id] ?? "")
                                TextField("min", text: Binding(get: { c.min }, set: { hodnoty[h.id] = PrehledTestu.spoj($0, PrehledTestu.casti(hodnoty[h.id] ?? "").sek) }))
                                    .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 52, height: 44).focused($pole, equals: h.id).foregroundStyle(barva)
                                    .accessibilityLabel("Výsledek, \(h.kratce), minuty")
                                Text(":").foregroundStyle(Barva.slabsi).accessibilityHidden(true)
                                TextField("s", text: Binding(get: { c.sek }, set: { hodnoty[h.id] = PrehledTestu.spoj(PrehledTestu.casti(hodnoty[h.id] ?? "").min, $0) }))
                                    .keyboardType(.numberPad).frame(width: 40, height: 44).focused($pole, equals: h.id + "|s").foregroundStyle(barva)
                                    .accessibilityLabel("Výsledek, \(h.kratce), vteřiny")
                            } else {
                                TextField("–", text: Binding(get: { hodnoty[h.id] ?? "" }, set: { hodnoty[h.id] = $0 }))
                                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90).focused($pole, equals: h.id).foregroundStyle(barva)
                                    .accessibilityLabel("Výsledek, \(h.kratce)")
                            }
                        }
                    }
                }
                if spatne { Section { Label(minuty ? "Některý čas nesedí: minuty a vteřiny zvlášť, vteřiny do 59." : "Některé číslo nejde přečíst (použij čárku nebo tečku).", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Barva.pozor) } }
                if let chyba { Section { Label(chyba, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Barva.chyba) } }
            }
            .disabled(ukladam).scrollContentBackground(.hidden).background(Pozadi())
            .navigationTitle(test == nil ? "Nový test" : "Měření").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { if koncept.prazdny { zavri() } else { zahodit = true } } }
                ToolbarItem(placement: .confirmationAction) { if ukladam { ProgressView() } else { Button("Uložit") { Task { await uloz() } }.disabled(vysledky.isEmpty || spatne || (test == nil && nazev.trimmingCharacters(in: .whitespaces).isEmpty)) } }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Další") { dalsi() }; Button("Hotovo") { pole = nil } }
            }
            .confirmationDialog("Zapsaná čísla ještě nejsou uložená", isPresented: $zahodit, titleVisibility: .visible) {
                Button("Nechat rozdělané a zavřít") { zavri() }
                Button("Zahodit", role: .destructive) { k.zahodKoncept(test?.nazev ?? ""); zavri() }
            }
            .onAppear { obnov() }
            .onChange(of: koncept) { _, x in if obnoveno, !ukladam { k.uloz(x) } }
        }.interactiveDismissDisabled(ukladam || !koncept.prazdny)
    }
    private func dalsi() {
        if let p = pole, minuty, !p.hasSuffix("|s") { pole = p + "|s"; return }
        guard let p = pole?.replacingOccurrences(of: "|s", with: ""), let i = hraci.firstIndex(where: { $0.id == p }) else { return }
        pole = i + 1 < hraci.count ? hraci[i + 1].id : nil
    }
    private func uloz() async {
        ukladam = true; chyba = nil
        let den = String(Cas.iso(datum).prefix(10))
        do { try await k.ulozTest(datum: den, nazev: test?.nazev ?? nazev.trimmingCharacters(in: .whitespaces), jednotka: test == nil ? jednotka.trimmingCharacters(in: .whitespaces) : nil, vysledky: vysledky); k.zahodKoncept(test?.nazev ?? ""); zavri() }
        catch { chyba = error.localizedDescription }
        ukladam = false
    }
}
