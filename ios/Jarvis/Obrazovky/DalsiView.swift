import SwiftUI

struct KalendarView: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        Obrazovka(nazev: "Kalendář", zdroj: v.kalendar, prazdne: { $0.isEmpty }, znak: "calendar", nic: "Tento týden nic", obnov: { await v.obnovKalendar() }) { u in
            let dny = u.map { Cas.kalendar.startOfDay(for: $0.od) }.reduce(into: [Date]()) { if !$0.contains($1) { $0.append($1) } }
            ForEach(dny, id: \.self) { d in
                Nadpis(Cas.den(d, v.ted()))
                Karta {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(u.filter { Cas.kalendar.isDate($0.od, inSameDayAs: d) }) { x in
                            HStack(alignment: .firstTextBaseline, spacing: 14) {
                                Text(Cas.hodiny(x.od)).monospacedDigit().foregroundStyle(Barva.slabsi).frame(minWidth: 46, alignment: .trailing)
                                VStack(alignment: .leading, spacing: 1) { Text(Cesky.nelamat(x.nazev)); if let k = x.do { Text("do \(Cas.hodiny(k))").font(.caption).foregroundStyle(Barva.slabsi) } }
                            }.font(.subheadline).opacity((x.do ?? x.od) < v.ted() ? 0.5 : 1)
                        }
                    }
                }
            }
        }
    }
}
struct EmailView: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        Obrazovka(nazev: "Čeká na odpověď", zdroj: v.emaily, prazdne: { $0.isEmpty }, znak: "envelope.open", nic: "Nikdo nečeká", obnov: { await v.obnovEmaily() }) { e in
            ForEach(e) { x in
                Karta { VStack(alignment: .leading, spacing: 4) { HStack(alignment: .firstTextBaseline) { Text(x.odesilatel).font(.headline); Spacer(); if let c = x.cekaOd { Text("čeká \(Cas.trvani(c, v.ted()))").font(.caption).foregroundStyle(Barva.pozor) } }; Text(x.predmet).font(.subheadline).foregroundStyle(Barva.slabsi) } }
            }
            Text("Jen emaily, u kterých se čeká na tebe. Odpovídá se mimo appku.").font(.footnote).foregroundStyle(Barva.slabsi).padding(.top, 6)
        }
    }
}
struct RutinyView: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        Obrazovka(nazev: "Rutiny", zdroj: v.rutiny, prazdne: { $0.isEmpty }, znak: "arrow.triangle.2.circlepath", nic: "Zatím žádné rutiny", obnov: { await v.obnovRutiny() }) { r in
            ForEach(r) { x in
                Karta(okraj: x.stav == .ok ? Barva.okraj : Barva.stavu(x.stav)) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { Text(x.nazev).font(.headline); Spacer(); Label(x.stav.slovo, systemImage: x.stav.znak).font(.caption.weight(.semibold)).foregroundStyle(Barva.stavu(x.stav)) }
                        if !x.duvod.isEmpty { Text(Cesky.nelamat(x.duvod)).font(.subheadline).foregroundStyle(Barva.slabsi) }
                        Text([x.posledni.map { "naposledy \(Cas.stari($0, v.ted()))" }, x.dalsi.map { "další \(Cas.den($0, v.ted()).lowercased()) \(Cas.hodiny($0))" }].compactMap { $0 }.joined(separator: " · ")).font(.caption).foregroundStyle(Barva.slabsi)
                        if !x.denik.isEmpty { DisclosureGroup("Deník") { VStack(alignment: .leading, spacing: 4) { ForEach(Array(x.denik.enumerated()), id: \.offset) { Text($0.element).font(.caption.monospaced()).frame(maxWidth: .infinity, alignment: .leading) } }.padding(.top, 4) }.font(.footnote) }
                    }
                }
            }
        }
    }
}
struct UctyView: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        Obrazovka(nazev: "Účty", zdroj: v.ucty, prazdne: { $0.isEmpty }, znak: "creditcard", nic: "Seznam účtů se připravuje", obnov: { await v.obnovUcty() }) { u in
            ForEach(u) { x in
                let dnu = x.platba.map { Cas.dnu(od: v.ted(), do: $0) }
                Karta(okraj: (dnu.map { (0...3).contains($0) } ?? false) ? Barva.pozor : Barva.okraj) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) { Text(x.sluzba).font(.headline); Text(x.email ?? "email neznámý").lineLimit(1).minimumScaleFactor(0.6).font(.subheadline).foregroundStyle(Barva.slabsi).textSelection(.enabled) }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text(x.platba.map(Cas.datum) ?? "neznámé").font(.subheadline.weight(.semibold))
                            if let dnu { Text(dnu < 0 ? "už proběhla" : dnu == 0 ? "dnes" : dnu == 1 ? "zítra" : "za \(Cesky.pocet(dnu, "den", "dny", "dní"))").font(.caption).foregroundStyle((0...3).contains(dnu) ? Barva.pozor : Barva.slabsi) }
                        }
                    }
                }
            }
            Text("Datum je další platba. Hesla ani karty tu nejsou.").font(.footnote).foregroundStyle(Barva.slabsi).padding(.top, 6)
        }
    }
}

struct NastaveniView: View {
    @EnvironmentObject var v: Velin
    @EnvironmentObject var zamek: Zamek
    @AppStorage("nahlas") private var nahlas = true
    @State private var odhlasit = false
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let p = v.push.data {
                        if let d = p.vypnutoDo, d > v.ted() { HStack { Label("Vypnutá do \(Cas.den(d, v.ted()).lowercased()) \(Cas.hodiny(d))", systemImage: "bell.slash.fill"); Spacer(); Button("Zapnout") { zmen { $0.vypnutoDo = nil } } } }
                        else { Menu("Vypnout upozornění") { Button("Na hodinu") { zmen { $0.vypnutoDo = v.ted().addingTimeInterval(3600) } }; Button("Do rána") { zmen { $0.vypnutoDo = rano(v.ted()) } } } }
                        DatePicker("Ticho od", selection: cas(\.tichoOd), displayedComponents: .hourAndMinute)
                        DatePicker("Ticho do", selection: cas(\.tichoDo), displayedComponents: .hourAndMinute)
                        Toggle("„Hoří“ smí vzbudit", isOn: Binding(get: { p.horiVNoci }, set: { n in zmen { $0.horiVNoci = n } }))
                    } else if v.push.neumi { Text("Nastavení přibude s novým serverem.").foregroundStyle(Barva.slabsi) }
                    else if let c = v.push.chyba { Text(c).foregroundStyle(Barva.pozor) } else { ProgressView() }
                } header: { Text("Upozornění") } footer: { Text("Chodí přes appku ntfy. Ozve se jen to, co hoří nebo čeká na tebe. „Hoří“ je tvůj budík a porucha, která právě působí škodu.") }
                Section("Hlas") { Toggle("Číst odpovědi nahlas u koule", isOn: $nahlas) }
                Section { Toggle("Zamykat přes Face ID", isOn: Binding(get: { zamek.zapnuto }, set: { n in Task { await zamek.prepni(n) } })) } header: { Text("Zámek") } footer: { Text("Po 5 minutách mimo appku a po každém novém spuštění.") }
                Section { NavigationLink { UctyView() } label: { Label("Účty", systemImage: "creditcard") } }
                Section("Připojení") {
                    LabeledContent("Server", value: v.spojeno ? "připojeno" : "neozývá se")
                    if let d = PlatnostPodpisu.datum { LabeledContent("Appka platí do", value: "\(Cas.datum(d)) \(Cas.hodiny(d))") }
                    LabeledContent("Verze", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                    Button("Přihlásit znovu") { v.prihlasit = true }
                    Button("Odhlásit telefon", role: .destructive) { odhlasit = true }
                }
                Section { NavigationLink("Licence") { ScrollView { Text(Licence.text).font(.caption.monospaced()).padding() }.navigationTitle("Licence") } }
            }
            .navigationTitle("Nastavení").navigationBarTitleDisplayMode(.inline)
        }
        .task { await v.obnovPush() }
        .confirmationDialog("Odhlásit telefon?", isPresented: $odhlasit, titleVisibility: .visible) { Button("Odhlásit a smazat obsah", role: .destructive) { v.odhlas() }; Button("Zpět", role: .cancel) {} } message: { Text("Smaže se přístup, uložená historie i neodeslané zprávy.") }
    }
    private func zmen(_ z: (inout NastaveniPush) -> Void) { guard var n = v.push.data else { return }; z(&n); Task { await v.ulozPush(n) } }
    private func cas(_ k: WritableKeyPath<NastaveniPush, String>) -> Binding<Date> {
        Binding(get: { let c = (v.push.data?[keyPath: k] ?? "22:00").split(separator: ":").compactMap { Int($0) }; return Calendar.current.date(bySettingHour: c.first ?? 22, minute: c.count > 1 ? c[1] : 0, second: 0, of: Date()) ?? Date() },
                set: { d in let c = Calendar.current.dateComponents([.hour, .minute], from: d); zmen { $0[keyPath: k] = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) } })
    }
}
enum Licence {
    static var text: String { ["LICENSE-Enchanted", "LICENSE-jarvis"].compactMap { Bundle.main.url(forResource: $0, withExtension: "txt") }.compactMap { try? String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n\n———\n\n") }
}
