import SwiftUI

struct Stranka: Hashable { let id: String }

struct StrankaView: View {
    enum Cast: String, CaseIterable, Identifiable { case test = "Test 15", vyjde = "Vyjde", udelat = "Udělat", vyslo = "Vyšlo"; var id: String { rawValue } }
    let id: String
    @Environment(Velin.self) var v
    @Environment(\.openURL) private var ven
    @State private var cast: Cast?
    @State private var radek: StrankaUgc.Radek?
    @State private var video: Vystup?
    @State private var nacita: String?
    private var s: StrankaUgc? { StrankaUgc.najdi(id, v.strankyUgc.data) }
    private var vybrana: Cast { cast ?? (s?.test != nil ? .test : .vyjde) }
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let s {
                    if let k = v.strankyUgc.kdy, v.strankyUgc.pcSpi || v.strankyUgc.chyba != nil || (v.zkuseno && !v.spojeno) { StaraData(kdy: k, pcSpi: v.strankyUgc.pcSpi) }
                    nahore(s)
                    Picker("Část", selection: Binding(get: { vybrana }, set: { cast = $0 })) { ForEach(Cast.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                    switch vybrana {
                    case .test: test(s)
                    case .vyjde: seznam(s.vyjde, "calendar", "Nic naplánovaného", "Jakmile bude mít video termín, objeví se tady.", "Plán teď nevím")
                    case .udelat: seznam(s.udelat, "checkmark", "Není co dělat", "Až bude něco potřeba, uvidíš to tady.", "Co je potřeba, teď nevím")
                    case .vyslo: seznam(s.vyslo, "play", "Zatím nic nevyšlo", "První vydané video se tu ukáže samo.", "Co vyšlo, teď nevím")
                    }
                }
                else if v.strankyUgc.neumi || (!v.umi.contains("ugc-stranky") && v.spojeno && v.strankyUgc.data == nil) { Prazdno(znak: "hourglass", text: "Server stránky zatím neumí", pod: "Přibudou s novější verzí serveru.") }
                else if v.strankyUgc.data != nil { Prazdno(znak: "questionmark", text: "O téhle stránce nic nevím", pod: "Server ji v přehledu nemá.") }
                else if let c = v.strankyUgc.chyba { Prazdno(znak: "wifi.slash", text: c) }
                else { Kostra() }
            }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
        }
        .mekkyDole().background(Pozadi()).hlavicka(.ugc(id, s), s?.nazev ?? Soukrome.kratce[id] ?? id, s?.produkt ?? "UGC stránka")
        .refreshable { await v.obnovStranky() }.task { await v.obnovStranky() }
        .sheet(item: $radek) { r in RadekVidea(r: r, stranka: s?.id ?? id, prehraj: { radek = nil; prehraj($0) }, schval: { radek = nil; schval($0) }).zakryt(list: true) }
        .fullScreenCover(item: $video) { Prohlizec(vystup: $0).zakryt(list: true) }
    }

    private func nahore(_ s: StrankaUgc) -> some View {
        Karta {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nejbližší vydání").font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi)
                    if let d = s.dalsi(v.ted()), let k = d.kdy {
                        Text(Cas.kdy(k, v.ted())).font(.title2.weight(.bold)).monospacedDigit()
                        Text(Cesky.nelamat(d.nazev)).font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(2)
                    } else { Text(s.vyjde == nil ? "Plán teď nevím" : "Nic naplánovaného").font(.title3.weight(.semibold)) }
                }.accessibilityElement(children: .combine)
                if let o = s.ceka.first {
                    Button { schval(o) } label: {
                        HStack { Label(s.ceka.count == 1 ? "1 věc čeká na tebe" : "\(Cesky.pocet(s.ceka.count, "věc", "věci", "věcí")) čeká na tebe", systemImage: "checkmark.circle.fill").font(.body.weight(.semibold)); Spacer(minLength: 4); Sipka() }.frame(minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(Barva.pozor)
                }
                if !s.maStranku { Text("Stránka ještě není založená.").font(.footnote).foregroundStyle(Barva.slabsi) }
            }
        }
    }

    @ViewBuilder private func seznam(_ x: [StrankaUgc.Video]?, _ znak: String, _ nic: String, _ pod: String, _ nevim: String) -> some View {
        if let x {
            if x.isEmpty { Prazdno(znak: znak, text: nic, pod: pod) }
            else { Karta { VStack(spacing: 0) { ForEach(Array(x.enumerated()), id: \.element.id) { i, r in if i > 0 { Divider() }; polozka(r) } } } }
        } else { Prazdno(znak: "questionmark", text: nevim, pod: "Server tuhle část zatím neposílá.") }
    }
    @ViewBuilder private func polozka(_ x: StrankaUgc.Video) -> some View {
        let ceka = x.slovo == "čeká na tebe"
        let jde = x.otazka != nil || x.vystup != nil || x.odkaz != nil
        let r = HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Cesky.nelamat(x.nazev)).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                let d = [x.kdy.map { Cas.kdy($0, v.ted()) }, ceka ? nil : x.slovo, x.kdo.map(Cesky.jmeno)].compactMap { $0 }.joined(separator: " · ")
                if !d.isEmpty { Text(d).font(.footnote).foregroundStyle(Barva.slabsi) }
                if ceka { Text("čeká na tebe").font(.footnote.weight(.semibold)).foregroundStyle(Barva.pozor) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            if nacita != nil, nacita == x.vystup { ProgressView() } else if jde { Image(systemName: x.otazka == nil && x.vystup != nil ? "play.circle.fill" : "chevron.right").foregroundStyle(Barva.slabsi) }
        }.padding(.vertical, 10).frame(minHeight: 52).contentShape(Rectangle()).accessibilityElement(children: .combine)
        if jde { Button { if let o = x.otazka { schval(o) } else if let i = x.vystup { prehraj(i) } else if let u = x.odkaz { ven(u) } } label: { r }.buttonStyle(.plain) } else { r }
    }

    @ViewBuilder private func test(_ s: StrankaUgc) -> some View {
        if let t = s.test, !t.radky.isEmpty {
            Karta {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) { Text(Cesky.porrez(t.nazev)).font(.headline); Spacer(); Text("\(t.hotovo)/\(t.celkem ?? t.radky.count)").font(.title2.weight(.bold)).monospacedDigit() }
                    ProgressView(value: Double(t.hotovo), total: Double(max(t.celkem ?? t.radky.count, t.hotovo, 1))).tint(Barva.prubeh)
                }.accessibilityElement(children: .ignore).accessibilityLabel("\(Cesky.porrez(t.nazev)), vyšlo \(t.hotovo) z \(t.celkem ?? t.radky.count)")
            }
            Karta {
                VStack(spacing: 0) {
                    ForEach(Array(t.radky.enumerated()), id: \.element.id) { i, r in
                        if i > 0, r.viral, !t.radky[i - 1].viral { Text("Podle virálů").font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 16).padding(.bottom, 4) }
                        if i > 0 { Divider() }
                        Button { radek = r } label: {
                            HStack(spacing: 12) {
                                Text("\(r.c)").font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Barva.slabsi).frame(width: 26, alignment: .trailing)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Cesky.nelamat(r.koncept)).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                                    Text([r.slovo, r.kdy.map { Cas.kdy($0, v.ted()) }].compactMap { $0 }.joined(separator: " · ")).font(.footnote).foregroundStyle(r.naTebe ? Barva.pozor : Barva.slabsi)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: r.vyslo ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(r.vyslo ? Barva.text : Barva.slabsi.opacity(0.5)).contentTransition(.symbolEffect(.replace)).plynule(pri: r.vyslo)
                            }.padding(.vertical, 9).frame(minHeight: 52).contentShape(Rectangle()).accessibilityElement(children: .ignore).accessibilityLabel("\(r.c), \(r.koncept)").accessibilityValue([r.slovo, r.kdy.map { Cas.kdy($0, v.ted()) }].compactMap { $0 }.joined(separator: ", "))
                        }.buttonStyle(.plain)
                    }
                }
            }
        } else { Prazdno(znak: "list.number", text: s.test == nil ? "Test tu teď neběží" : "Test ještě nemá videa", pod: "Jakmile budou koncepty, bude tu tabulka všech videí testu.") }
    }
    private func schval(_ o: Int) { v.cil = .otazka(o); v.zalozka = .schvalit }
    private func prehraj(_ i: String) {
        guard nacita == nil else { return }
        nacita = i
        Task { let x = await v.vystup(i); nacita = nil; if let x { video = x } else { v.hlaska = "Video se nepodařilo načíst." } }
    }
}

private struct RadekVidea: View {
    let r: StrankaUgc.Radek, stranka: String, prehraj: (String) -> Void, schval: (Int) -> Void
    @Environment(Velin.self) var v
    @Environment(\.openURL) private var ven
    @Environment(\.dismiss) private var zavri
    @State private var uklada = false
    @State private var chyba: String?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Cesky.nelamat(r.koncept)).font(.title2.weight(.bold))
                    Text([r.slovo, r.kdy.map { Cas.kdy($0, v.ted()) }].compactMap { $0 }.joined(separator: " · ")).foregroundStyle(Barva.slabsi)
                    if let o = r.otazka, !r.vyslo { tlacitko("Schválit video", "checkmark.circle.fill") { schval(o) } }
                    if let i = r.vystup { tlacitko("Pustit naše video", "play.fill") { prehraj(i) } } else { Poznamka("Naše video zatím není.") }
                    if let u = r.predloha { tlacitko("Otevřít předlohu", "arrow.up.right") { ven(u) }; if let p = r.popisPredlohy { Poznamka(p) } } else { Poznamka(r.popisPredlohy ?? "Předloha zatím není vybraná.") }
                    if v.umi.contains("ugc-odskrtnout") { rucne } else { Poznamka("Po vydání se odškrtne samo.") }
                }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
            }.background(Barva.plocha.ignoresSafeArea()).foregroundStyle(Barva.text)
            .navigationTitle("Video \(r.c)").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { zavri() } } }
        }.presentationDetents([.medium, .large])
    }
    @ViewBuilder private var rucne: some View {
        Divider().padding(.vertical, 4)
        tlacitko(r.vyslo ? "Zrušit odškrtnutí" : "Odškrtnout, že vyšlo", r.vyslo ? "circle" : "checkmark.circle") { zapis(!r.vyslo) }.disabled(uklada || !v.spojeno)
        if r.rucne { tlacitko("Vrátit na automatické", "arrow.uturn.backward") { zapis(nil) }.disabled(uklada || !v.spojeno) }
        Poznamka(chyba ?? (!v.spojeno ? "Odškrtnout jde jen se spojením." : r.rucne ? "Tenhle řádek je nastavený ručně." : "Po vydání se odškrtne samo."))
    }
    private func zapis(_ x: Bool?) {
        uklada = true; chyba = nil
        Task { do { try await v.odskrtni(stranka, r.c, x); UINotificationFeedbackGenerator().notificationOccurred(.success); zavri() } catch { chyba = "Nepodařilo se uložit. " + error.localizedDescription }; uklada = false }
    }
    private func tlacitko(_ t: String, _ z: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Label(t, systemImage: z).font(.body.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 34) }.buttonStyle(.bordered).buttonBorderShape(.capsule).tint(Barva.text)
    }
}

struct UgcAppka: Hashable {}
struct UgcView: View {
    @Environment(Velin.self) var v
    @Environment(\.dynamicTypeSize) private var pismo
    var body: some View {
        Obrazovka(nazev: "UGC", zdroj: v.umi.contains("ugc-stranky") || !v.spojeno || v.strankyUgc.data != nil ? v.strankyUgc : Zdroj(neumi: true), prazdne: { $0.isEmpty }, znak: "play.rectangle.on.rectangle.fill", nic: "Zatím tu není žádná stránka", obnov: { await v.obnovStranky() }) { s in
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: pismo.isAccessibilitySize ? 1 : 2), spacing: 12) {
                ForEach(s) { x in NavigationLink(value: Stranka(id: x.id)) { dlazdice(x) }.buttonStyle(Stisk()) }
            }
        }
    }
    private func dlazdice(_ x: StrankaUgc) -> some View {
        let n = x.ceka.count, d = x.dalsi(v.ted())?.kdy
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                LogoVeci(vec: .ugc(x.id, x), strana: 60)
                Spacer(minLength: 0)
                if let t = x.test, !t.radky.isEmpty { Text("\(t.hotovo)/\(t.celkem ?? t.radky.count)").font(.headline).monospacedDigit() }
            }
            .overlay(alignment: .topLeading) { if n > 0 { Text("\(n)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 7).frame(minWidth: 25, minHeight: 25).background(Color(red: 0.9, green: 0.16, blue: 0.14), in: Capsule()).offset(x: 46, y: -9) } }
            VStack(alignment: .leading, spacing: 2) {
                Text(Cesky.porrez(x.nazev)).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                Text(d.map { "vyjde " + Cas.kdy($0, v.ted()) } ?? (x.vyjde == nil ? "plán neznámý" : "nic naplánovaného")).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading)
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(Barva.text).sklo(24).contentShape(Rectangle())
            .accessibilityElement(children: .ignore).accessibilityLabel(Cesky.porrez(x.nazev)).accessibilityAddTraits(.isButton)
            .accessibilityValue([n > 0 ? "\(n) čeká na tebe" : nil, d.map { "vyjde " + Cas.kdy($0, v.ted()) } ?? "nic naplánovaného", x.test.map { "test \($0.hotovo) z \($0.celkem ?? $0.radky.count)" }].compactMap { $0 }.joined(separator: ", "))
    }
}
