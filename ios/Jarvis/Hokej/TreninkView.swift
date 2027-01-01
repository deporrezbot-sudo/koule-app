import SwiftUI

struct TreninkView: View {
    let trenink: Trenink?
    @EnvironmentObject var v: Velin
    @EnvironmentObject var kadr: KadrStav
    @State private var otevreny: Otevreny?
    @State private var led: Otevreny?
    struct Otevreny: Identifiable { let t: Trenink, plan: PlanTreninku?; var zVety = false; var id: String { t.id } }
    private var vse: [Trenink] { v.treninky.data ?? [] }
    private var dalsi: [Trenink] { vse.filter { !$0.probehl(v.ted()) || rozjety($0) != nil }.sorted { $0.kdy < $1.kdy } }
    private var minule: [Trenink] { vse.filter { $0.probehl(v.ted()) && rozjety($0) == nil && ($0.pripraveno || v.konceptTreninku($0) != nil) }.sorted { $0.kdy > $1.kdy } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let k = v.treninky.kdy, v.treninky.chyba != nil || !v.spojeno { StaraData(kdy: k) }
                if v.kalendarHokejeNejde { Text("Kalendář teď nejde přečíst, vidíš jen uložené tréninky.").font(.footnote).foregroundStyle(Barva.pozor) }
                if let t = trenink.flatMap({ x in dalsi.first { $0.id == x.id } }) ?? dalsi.first {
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
        .mekkyDole().background(Pozadi()).refreshable { await v.obnovTreninky() }
        .navigationTitle("Trénink")
        .task(id: v.spojeno) {
            await v.obnovTreninky()
            if v.pripravHned, !Task.isCancelled { v.pripravHned = false; if otevreny == nil, let t = dalsi.first(where: { jdePripravit($0) && !$0.pripraveno }) { otevreny = Otevreny(t: t, plan: nil, zVety: plan(t) == nil) } }
            await v.obnovCviceni()
            if let t = dalsi.first, let p = plan(t) { await v.stahniSchemata(p); await v.stahniAnimace(p) }
        }
        .sheet(item: $otevreny) { PripravaTreninku(t: $0.t, zacni: $0.plan, zVety: $0.zVety).zakryt(list: true) }
        .fullScreenCover(item: $led) { x in NaLedeView(t: x.t, plan: x.plan ?? PlanTreninku(), prubeh: rozjety(x.t) ?? PrubehTreninku(klic: x.t.klic, ted: v.ted()), kadr: kadr).zakryt() }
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
                        if naLed == nil { Button { otevreny = Otevreny(t: t, plan: nil, zVety: true) } label: { Label("Napsat trénink větou", systemImage: "text.bubble") }.buttonStyle(Tlacitko(hlavni: true, siroke: true)) }
                        Button(t.pripraveno || v.konceptTreninku(t) != nil ? "Upravit přípravu" : "Připravit ručně") { otevreny = Otevreny(t: t, plan: nil) }.buttonStyle(Tlacitko(hlavni: naLed != nil && !dnes, siroke: true))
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
                Button { otevreny = Otevreny(t: t, plan: nil, zVety: plan(t) == nil && !t.pripraveno) } label: {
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
