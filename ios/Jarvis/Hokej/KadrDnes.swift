import SwiftUI

struct DnesNaLedeView: View {
    let trenink: Trenink?
    let prepinac: PrepinacTreninku
    @EnvironmentObject var k: KadrStav
    @Environment(Velin.self) var v
    @State private var led: Trenink?
    @State private var priprava: Priprava?
    @State private var minuly: Trenink?
    struct Priprava: Identifiable { let t: Trenink; let zVety: Bool; var id: String { t.id } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let t = trenink {
                    prepinac
                    karta(t)
                    DochazkaPrehled(t: t)
                    minule
                } else if v.treninky.data != nil { Prazdno(znak: "calendar", text: "Žádný trénink v plánu", pod: "V kalendáři teď není další trénink ani suchá.") }
                else if let c = v.treninky.chyba { ChybaZnovu(text: c) { await v.obnovTreninky() } }
                else { Kostra(kolik: 4) }
            }.padding(.horizontal, 16).padding(.vertical, 12)
        }
        .mekkyDole().background(Pozadi())
        .navigationTitle("Dnes")
        .refreshable { await v.obnovTreninky(); await k.obnovKadr(); if let trenink { await k.nactiDochazku(trenink) } }
        .task(id: (trenink?.id ?? "") + (v.spojeno ? "1" : "0")) { await k.obnovKadr(); if let trenink { await k.nactiDochazku(trenink) } }
        .sheet(item: $minuly) { MinulaDochazka(t: $0).zakryt(list: true) }
        .sheet(item: $priprava) { PripravaTreninku(t: $0.t, zacni: nil, zVety: $0.zVety).zakryt(list: true) }
        .fullScreenCover(item: $led) { t in NaLedeView(t: t, plan: plan(t) ?? PlanTreninku(), prubeh: rozjety(t) ?? PrubehTreninku(klic: t.klic, ted: v.ted()), kadr: k).zakryt() }
        .onChange(of: v.zavriListy) { led = nil; priprava = nil; minuly = nil }
    }
    @ViewBuilder private var minule: some View {
        let x = (v.treninky.data ?? []).filter { $0.druh != .zapas && $0.probehl(v.ted()) && $0.id != trenink?.id && Cas.dnu(od: $0.kdy, do: v.ted()) <= 14 }.sorted { $0.kdy > $1.kdy }.prefix(3)
        if !x.isEmpty {
            Nadpis("Docházka zpětně")
            VStack(spacing: 0) {
                ForEach(Array(x)) { t in
                    Button { minuly = t } label: {
                        HStack { Text(Cas.denDatum(t.kdy) + " · " + t.druh.nazev).font(.body.weight(.semibold)).foregroundStyle(Barva.text); Spacer(); Sipka() }
                            .padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
                    }.buttonStyle(Stisk())
                }
            }.sklo()
        }
    }
    private func plan(_ t: Trenink) -> PlanTreninku? { (v.konceptTreninku(t)?.plan ?? t.plan).flatMap { $0.radky.isEmpty ? nil : $0 } }
    private func rozjety(_ t: Trenink) -> PrubehTreninku? { v.naLede.flatMap { $0.klic == t.klic && $0.plati(v.ted()) ? $0 : nil } }
    private func den(_ t: Trenink) -> String { let d = Cas.dnu(od: v.ted(), do: t.kdy); return d == 0 ? "Dnes" : d == 1 ? "Zítra" : Cas.denDatum(t.kdy) }
    private func cas(_ t: Trenink) -> String { t.od.map { Cas.hodiny($0) + (t.do.map { "–" + Cas.hodiny($0) } ?? "") } ?? "čas nevím" }
    private func stav(_ t: Trenink) -> String {
        let vse = v.treninky.data ?? []
        let s = rozjety(t) != nil ? "právě běží" : t.nemaMisto(vse) ? "druhý trénink téhož dne, Second Brain ho neumí uložit" : v.konceptTreninku(t) != nil ? "rozdělaný v telefonu" : t.slovoPripravy
        let z = t.plan?.zamereni ?? ""
        return z.isEmpty ? s : s + ", " + z
    }
    private func jdePripravit(_ t: Trenink) -> Bool { t.druh != .zapas && !t.nemaMisto(v.treninky.data ?? []) }
    private func karta(_ t: Trenink) -> some View {
        Karta {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(den(t)).font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi)
                    Text(cas(t)).font(.largeTitle.weight(.bold)).monospacedDigit().foregroundStyle(Barva.text)
                    Text([t.druh.nazev, t.misto, t.minut.map { "\($0) min" }].compactMap { $0 }.joined(separator: " · ")).font(.body).foregroundStyle(Barva.text)
                    let p = plan(t)
                    Label(stav(t), systemImage: p != nil ? "checkmark.circle.fill" : "circle.dashed")
                        .font(.subheadline.weight(.medium)).foregroundStyle(p != nil ? Barva.text : Barva.pozor)
                }
                let naLed = plan(t)
                if jdePripravit(t) {
                    Moznosti {
                        if naLed != nil { Button(rozjety(t) != nil ? "Pokračovat na ledě" : "Spustit trénink") { led = t }.buttonStyle(Tlacitko(hlavni: true, siroke: true)) }
                        if naLed == nil { Button { priprava = Priprava(t: t, zVety: true) } label: { Label("Napsat trénink větou", systemImage: "text.bubble") }.buttonStyle(Tlacitko(hlavni: true, siroke: true)) }
                        Button(t.pripraveno || v.konceptTreninku(t) != nil ? "Upravit přípravu" : "Připravit ručně") { priprava = Priprava(t: t, zVety: false) }.buttonStyle(Tlacitko(siroke: true))
                    }
                } else if naLed != nil { Button("Spustit trénink") { led = t }.buttonStyle(Tlacitko(hlavni: true, siroke: true)) }
                if let p = naLed { Text(Cesky.pocet(p.radky.count, "cvičení", "cvičení", "cvičení") + (p.minut > 0 ? " · \(Int(p.minut)) min" : "")).font(.footnote).foregroundStyle(Barva.slabsi) }
            }
        }
    }
}

struct DochazkaPrehled: View {
    let t: Trenink
    var velke = false
    @EnvironmentObject var k: KadrStav
    @State private var hromadne: [String] = []
    @Environment(Velin.self) var v
    var body: some View {
        let d = k.dochazka(t), tym = k.hraci.filter(\.naTrenink), p = PoctyNaLede(tym, d), stav = k.stavNacteni(t)
        VStack(alignment: .leading, spacing: 12) {
            if k.kadr.neumi { Prazdno(znak: "hourglass", text: "Server docházku zatím neumí") }
            else if k.kadr.data == nil {
                if let c = k.kadr.chyba { ChybaZnovu(text: c) { await k.obnovKadr() } } else { Kostra(kolik: 2) }
            } else if tym.isEmpty { Prazdno(znak: "person.3", text: "V kádru nikdo netrénuje", pod: "Přidej hráče v záložce Kádr.") }
            else if stav == .nacitam {
                Nadpis("Kdo přijde")
                HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Načítám docházku…").font(.footnote).foregroundStyle(Barva.slabsi) }
                Kostra(kolik: 2)
            } else {
                HStack(alignment: .firstTextBaseline) { Nadpis("Kdo přijde"); stavKratce }
                HStack(spacing: 8) {
                    Pocet(n: p.prijde, t: "přijde", barva: KadrBarvy.stav(.prijde))
                    Pocet(n: p.omluven, t: "omluven", barva: KadrBarvy.stav(.omluven))
                    Pocet(n: p.neprijde, t: "nepřijde", barva: KadrBarvy.stav(.neprijde))
                    Pocet(n: p.nevi, t: "neví se")
                }
                HStack(spacing: 14) {
                    ForEach(Post.allCases) { x in Label("\(p.pocet(x)) \(x.zkratka)", systemImage: x == .brankar ? "shield.lefthalf.filled" : x == .obrance ? "shield" : "bolt").font(.subheadline.weight(.semibold)).foregroundStyle(Barva.text).accessibilityLabel("\(x.mnozne) \(p.pocet(x))") }
                    ForEach([Skupina.A, .mezi, .B], id: \.self) { s in if let n = p.podleSkupiny[s], n > 0 { Stitek("\(s.zkratka) \(n)", barva: KadrBarvy.skupina(s)) } }
                    Spacer(minLength: 0)
                }.frame(minHeight: 28)
                if stav == .neznamo {
                    Label("Docházku ze serveru ještě neznám: kdo tu nic nemá, mohl být omluvený. Klepej po jednom.", systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(Barva.pozor)
                } else {
                    Button(!hromadne.isEmpty ? "Vrátit (\(hromadne.count))" : p.nevi > 0 ? "Ostatní přijdou (\(p.nevi))" : "U všech je jasno") {
                        if hromadne.isEmpty { let ids = tym.filter { d.stavy[$0.id] == nil }.map(\.id); k.nastavVsem(.prijde, ids, t); hromadne = ids }
                        else { k.nastavVsem(nil, hromadne.filter { d.stavy[$0] == .prijde }, t); hromadne = [] }
                    }.buttonStyle(Tlacitko(siroke: true)).disabled(p.nevi == 0 && hromadne.isEmpty)
                        .task(id: hromadne) { guard !hromadne.isEmpty else { return }; try? await Task.sleep(for: .seconds(8)); if !Task.isCancelled { hromadne = [] } }
                        .onChange(of: t.klic) { hromadne = [] }
                }
                DochazkaMrizka(t: t, velke: velke)
                Upozorneni(t: p.upozorneni())
                StavOdeslani(t: t)
                Poznamka("Klepnutím: přijde → omluven → nepřijde → neví se. Podržením vybereš rovnou. Důvod se nikam neukládá.")
                uzavreni(d, p)
            }
        }
        .task(id: t.klic + (v.spojeno ? "1" : "0")) { if k.kadr.data == nil { await k.obnovKadr() }; await k.nactiDochazku(t) }
    }
    @ViewBuilder private func uzavreni(_ d: Dochazka, _ p: PoctyNaLede) -> some View {
        if d.uzavreno { Label("Docházka je uzavřená a počítá se do statistik. Opravy se ukládají dál.", systemImage: "checkmark.seal.fill").font(.footnote.weight(.medium)).foregroundStyle(KadrBarvy.stav(.prijde)) }
        else if t.kdy <= v.ted(), p.prijde + p.omluven + p.neprijde > 0 {
            Button("Uzavřít docházku") { k.uzavri(t) }.buttonStyle(Tlacitko(siroke: true))
            Poznamka(p.nevi > 0 ? "Po uzavření se počítá do statistik. Ještě u \(Cesky.pocet(p.nevi, "hráče", "hráčů", "hráčů")) nevíš." : "Po uzavření se počítá do statistik.")
        }
    }
    private var stavKratce: some View {
        let n = k.cekaNaOdeslani(t), c = k.chybaOdeslani(t)
        return Text(n == 0 ? " " : c == nil ? "Ukládám…" : c?.trvala == true ? "Server odmítl, viz dole" : "Neodesláno \(n)").font(.footnote.weight(.medium)).lineLimit(1).fixedSize()
            .foregroundStyle(c == nil ? Barva.slabsi : c?.trvala == true ? Barva.chyba : Barva.pozor).accessibilityHidden(n == 0)
    }
}

struct StavOdeslani: View {
    let t: Trenink
    @EnvironmentObject var k: KadrStav
    @State private var zahodit = false
    @ViewBuilder var body: some View {
        let n = k.cekaNaOdeslani(t)
        if n > 0, let c = k.chybaOdeslani(t), c.trvala {
            VStack(alignment: .leading, spacing: 8) {
                Label("Server to odmítl: \(c.text)", systemImage: "xmark.octagon.fill").font(.footnote.weight(.medium)).foregroundStyle(Barva.chyba)
                Moznosti {
                    Button("Zkusit znovu") { k.zkusOdeslat(t) }.buttonStyle(Tlacitko(siroke: true))
                    Button("Zahodit neodeslané (\(n))") { zahodit = true }.buttonStyle(Tlacitko(siroke: true))
                        .confirmationDialog("Zahodit neodeslanou docházku?", isPresented: $zahodit, titleVisibility: .visible) { Button("Zahodit", role: .destructive) { k.zahod(t) }; Button("Nechat", role: .cancel) {} }
                }
            }
        } else if n > 0 {
            let chyba = k.chybaOdeslani(t)
            HStack(spacing: 8) {
                if chyba != nil { Image(systemName: "icloud.slash").foregroundStyle(Barva.pozor) } else { ProgressView().controlSize(.small) }
                Text(chyba != nil ? "Neodesláno (\(n)), zkusím znovu, až bude signál." : "Ukládám…").font(.footnote.weight(.medium)).foregroundStyle(chyba != nil ? Barva.pozor : Barva.slabsi)
                Spacer(minLength: 0)
                if chyba != nil { Button("Zkusit") { k.zkusOdeslat(t) }.font(.footnote.weight(.semibold)) }
            }
        } else if let c = k.chybaDochazky(t) {
            if let kdy = k.kdyDochazka(t) { StaraData(kdy: kdy) }
            else { Label("Docházka ze serveru nejde načíst: \(c)", systemImage: "wifi.slash").font(.footnote).foregroundStyle(Barva.pozor) }
        }
    }
}

struct MinulaDochazka: View {
    let t: Trenink
    @Environment(\.dismiss) private var zavri
    var body: some View {
        NavigationStack {
            ScrollView { DochazkaPrehled(t: t).padding(.horizontal, 16).padding(.vertical, 12) }
                .background(Pozadi())
                .navigationTitle(Cas.denDatum(t.kdy)).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { zavri() } } }
        }
    }
}

struct DochazkaMrizka: View {
    let t: Trenink
    var velke = false
    @EnvironmentObject var k: KadrStav
    var body: some View {
        let d = k.dochazka(t), tym = Kadr.serad(k.hraci.filter(\.naTrenink))
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Post.allCases) { p in
                let x = tym.filter { $0.post == p }
                if !x.isEmpty { skupina(p.mnozne, x, d) }
            }
            let bez = tym.filter { $0.post == nil }
            if !bez.isEmpty { skupina("Bez postu", bez, d) }
        }
    }
    private func skupina(_ nazev: String, _ x: [Hrac], _ d: Dochazka) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(nazev).font(.subheadline.weight(.semibold)).foregroundStyle(Barva.slabsi).padding(.top, 6)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: velke ? 104 : 92), spacing: 8)], spacing: 8) {
                ForEach(x) { h in Dlazdice(h: h, s: d.stavy[h.id], velke: velke) { k.nastav(StavDochazky.dalsi(d.stavy[h.id]), h.id, t) } vyber: { k.nastav($0, h.id, t) } }
            }
        }
    }
    private struct Dlazdice: View {
        let h: Hrac, s: StavDochazky?
        let velke: Bool
        let klep: () -> Void, vyber: (StavDochazky?) -> Void
        var body: some View {
            Button(action: klep) {
                VStack(spacing: 6) {
                    ZStack(alignment: .bottomTrailing) {
                        HracKolecko(h: h, strana: velke ? 50 : 42).opacity(s == .prijde || s == nil ? 1 : 0.55)
                        Image(systemName: KadrBarvy.znakStavu(s)).font(.system(size: velke ? 12 : 10, weight: .heavy)).foregroundStyle(.black)
                            .frame(width: velke ? 22 : 18, height: velke ? 22 : 18).background(KadrBarvy.stav(s), in: Circle()).offset(x: 4, y: 4)
                    }
                    Text(h.kratce).font((velke ? Font.body : .subheadline).weight(.semibold)).foregroundStyle(Barva.text).lineLimit(1).minimumScaleFactor(0.75)
                    Text(s?.nazev ?? "neví se").font(.footnote.weight(.medium)).foregroundStyle(KadrBarvy.stav(s))
                }
                .frame(maxWidth: .infinity, minHeight: velke ? 128 : 112)
                .background(KadrBarvy.stav(s).opacity(s == nil ? 0.06 : 0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(KadrBarvy.stav(s).opacity(s == nil ? 0.2 : 0.55), lineWidth: 1.5))
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(Stisk())
            .sensoryFeedback(.selection, trigger: s)
            .contextMenu {
                ForEach(StavDochazky.allCases, id: \.self) { x in Button(x.nazev, systemImage: KadrBarvy.znakStavu(x)) { vyber(x) } }
                Button("Neví se", systemImage: "questionmark") { vyber(nil) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(h.kratce), \(s?.nazev ?? "neví se")")
            .accessibilityHint("Klepnutím změníš docházku")
        }
    }
}
