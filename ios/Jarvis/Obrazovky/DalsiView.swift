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
                                Text(x.celyDen ? "celý\u{a0}den" : Cas.hodiny(x.od)).monospacedDigit().foregroundStyle(Barva.slabsi).frame(minWidth: 46, alignment: .trailing)
                                VStack(alignment: .leading, spacing: 1) { Text(Cesky.nelamat(x.nazev)); let kde = v.zdravi.data?.domeny.first { $0.id == x.domena }?.nazev
                                    if (x.do != nil && !x.celyDen) || kde != nil { Text([x.celyDen ? nil : x.do.map { "do \(Cas.hodiny($0))" }, kde].compactMap { $0 }.joined(separator: " · ")).font(.caption).foregroundStyle(Barva.slabsi) } }
                            }.font(.subheadline).opacity(x.probehla(v.ted()) ? 0.5 : 1)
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
        Obrazovka(nazev: "Emaily k odpovědi", zdroj: v.emaily, prazdne: { $0.isEmpty }, znak: "envelope.open", nic: "Nikdo nečeká", obnov: { await v.obnovEmaily() }) { e in
            ForEach(e) { x in
                Karta { VStack(alignment: .leading, spacing: 4) { HStack(alignment: .firstTextBaseline) { Text(x.odesilatel).font(.headline); Spacer(); if let c = x.cekaOd { Text("čeká \(Cas.trvani(c, v.ted()))").font(.caption).foregroundStyle(Barva.pozor) } }; Text(x.predmet).font(.subheadline).foregroundStyle(Barva.slabsi) } }
            }
            Poznamka("Jen emaily, u kterých se čeká na tebe. Odpovídá se mimo appku.")
        }
    }
}
struct RutinyView: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        Obrazovka(nazev: "Rutiny", zdroj: v.rutiny, prazdne: { $0.isEmpty }, znak: "arrow.triangle.2.circlepath", nic: "Zatím žádné rutiny", obnov: { await v.obnovRutiny() }) { r in
            ForEach(r) { x in
                Karta {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { Text(x.nazev).font(.headline); Spacer(); Label(x.stav.slovo, systemImage: x.stav.znak).font(.caption.weight(.semibold)).foregroundStyle(Barva.stavu(x.stav)) }
                        if !x.duvod.isEmpty { Text(Cesky.nelamat(x.duvod)).font(.subheadline).foregroundStyle(Barva.slabsi) }
                        Text([x.posledni.map { "naposledy \(Cas.stari($0, v.ted()))" } ?? "naposledy neznámo", x.dalsi.map { "další \(Cas.den($0, v.ted()).lowercased()) \(Cas.hodiny($0))" }].compactMap { $0 }.joined(separator: " · ")).font(.caption).foregroundStyle(Barva.slabsi)
                        if !x.denik.isEmpty { DisclosureGroup("Deník") { VStack(alignment: .leading, spacing: 4) { ForEach(Array(x.denik.enumerated()), id: \.offset) { Text($0.element).font(.caption.monospaced()).frame(maxWidth: .infinity, alignment: .leading) } }.padding(.top, 4) }.font(.footnote) }
                    }
                }
            }
        }
    }
}
struct UctyView: View {
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo
    private var velke: Bool { pismo.isAccessibilitySize }
    var body: some View {
        Obrazovka(nazev: "Účty", zdroj: v.ucty, prazdne: { $0.isEmpty }, znak: "creditcard", nic: "Seznam účtů se připravuje", obnov: { await v.obnovUcty() }) { u in
            ForEach(u) { x in
                let dnu = x.platba.map { Cas.dnu(od: v.ted(), do: $0) }
                Karta {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(x.sluzba).font(.headline); Spacer()
                            Text(x.platba.map(Cas.datum) ?? "datum neznámé").font(.subheadline.weight(x.platba == nil ? .regular : .semibold)).foregroundStyle(x.platba == nil ? Barva.slabsi : Barva.text)
                        }
                        let r = velke ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                        r {
                            Text(x.email ?? "email neznámý").lineLimit(1).minimumScaleFactor(0.5).font(.subheadline).foregroundStyle(Barva.slabsi).textSelection(.enabled).layoutPriority(1)
                            if !velke { Spacer() }
                            if let dnu { Text(dnu < 0 ? "už proběhla" : dnu == 0 ? "dnes" : dnu == 1 ? "zítra" : "za \(Cesky.pocet(dnu, "den", "dny", "dní"))").font(.caption).foregroundStyle((0...3).contains(dnu) ? Barva.pozor : Barva.slabsi) }
                        }
                    }
                }
            }
            Poznamka("Datum ukazuje další platbu. Hesla ani karty tu nejsou.")
        }
    }
}

struct NastaveniView: View {
    @EnvironmentObject var v: Velin
    @EnvironmentObject var zamek: Zamek
    @AppStorage("nahlas") private var nahlas = true
    @AppStorage("vzhled") private var vzhled = Vzhled.vychozi
    @State private var odhlasit = false
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let p = v.push.data {
                        if let d = p.vypnutoDo, d > v.ted() { HStack { Label("Vypnutá do \(Cas.den(d, v.ted()).lowercased()) \(Cas.hodiny(d))", systemImage: "bell.slash.fill"); Spacer(); Button("Zapnout") { zmen { $0.vypnutoDo = nil } } } }
                        else { Menu { Button("Na hodinu") { zmen { $0.vypnutoDo = v.ted().addingTimeInterval(3600) } }; Button("Do rána") { zmen { $0.vypnutoDo = rano(v.ted()) } } } label: { Text("Vypnout upozornění").multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) } }
                        DatePicker("Ticho od", selection: cas(\.tichoOd), displayedComponents: .hourAndMinute)
                        DatePicker("Ticho do", selection: cas(\.tichoDo), displayedComponents: .hourAndMinute)
                        Toggle("„Hoří“ i v tichu", isOn: Binding(get: { p.horiVNoci }, set: { n in zmen { $0.horiVNoci = n } }))
                    } else if v.push.neumi { Text("Nastavení přibude s novým serverem.").foregroundStyle(Barva.slabsi) }
                    else if let c = v.push.chyba { Text(c).foregroundStyle(Barva.pozor) } else { ProgressView() }
                } header: { hl("Upozornění") } footer: { hl("Chodí přes appku ntfy. Ozve se jen to, co hoří nebo čeká na tebe. „Hoří“ je tvůj budík a porucha, která právě působí škodu; projde i při vypnutých upozorněních, dokud ho nevypneš tady.") }
                Section { Picker("Vzhled", selection: $vzhled) { ForEach(Vzhled.allCases) { Text($0.nazev).tag($0) } }.pickerStyle(.segmented) } header: { hl("Vzhled") }
                Section { Toggle("Číst odpovědi nahlas u koule", isOn: $nahlas) } header: { hl("Hlas") }
                Section { Toggle("Zamykat přes Face ID", isOn: Binding(get: { zamek.zapnuto }, set: { n in Task { await zamek.prepni(n) } })) } header: { hl("Zámek") } footer: { hl("Po 5 minutách mimo appku a po každém novém spuštění.") }
                Section { NavigationLink { UctyView() } label: { Label("Účty", systemImage: "creditcard") } }
                Section {
                    LabeledContent("Server") { hl(v.spojeno ? "připojeno" : "neozývá se") }
                    if let d = PlatnostPodpisu.datum { LabeledContent("Appka platí do", value: "\(Cas.datum(d)) \(Cas.hodiny(d))") }
                    LabeledContent("Verze", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                    LabeledContent("Kredity z telefonu") { hl(v.faceIdZmena ? "přes Face ID, možná nepůjde" : v.smiKredity ? "přes Face ID" : "jen na PC") }
                    if v.faceIdZmena { Text(KlicSchvaleni.vetaZmena).font(.footnote).foregroundStyle(Barva.slabsi) }
                    if !v.smiKredity, !KlicSchvaleni.duvod.isEmpty { Text(KlicSchvaleni.duvod).font(.footnote).foregroundStyle(Barva.slabsi) }
                    Button("Přihlásit znovu") { v.ukazPrihlaseni() }
                    Button("Odhlásit telefon", role: .destructive) { odhlasit = true }
                } header: { hl("Připojení") }
                Section { NavigationLink("Licence") { ScrollView { Text(Licence.text).font(.caption.monospaced()).padding() }.navigationTitle("Licence") } }
            }
            .scrollContentBackground(.hidden).background(Barva.pozadi)
            .navigationTitle("Nastavení").navigationBarTitleDisplayMode(.large)
        }
        .task { await v.obnovPush() }
        .confirmationDialog("Odhlásit telefon?", isPresented: $odhlasit, titleVisibility: .visible) { Button("Odhlásit a smazat obsah", role: .destructive) { v.odhlas() }; Button("Zpět", role: .cancel) {} } message: { Text("Smaže se přístup, uložená historie i neodeslané zprávy.") }
    }
    private func hl(_ t: String) -> Text { Text(t).foregroundStyle(Barva.slabsi) }
    private func zmen(_ z: (inout NastaveniPush) -> Void) { guard var n = v.push.data else { return }; z(&n); Task { await v.ulozPush(n) } }
    private func cas(_ k: WritableKeyPath<NastaveniPush, String>) -> Binding<Date> {
        Binding(get: { let c = (v.push.data?[keyPath: k] ?? "22:00").split(separator: ":").compactMap { Int($0) }; return Calendar.current.date(bySettingHour: c.first ?? 22, minute: c.count > 1 ? c[1] : 0, second: 0, of: Date()) ?? Date() },
                set: { d in let c = Calendar.current.dateComponents([.hour, .minute], from: d); zmen { $0[keyPath: k] = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) } })
    }
}
enum Licence {
    static var text: String { ["LICENSE-Enchanted", "LICENSE-adewaskar-jarvis"].compactMap { Bundle.main.url(forResource: $0, withExtension: "txt") }.compactMap { try? String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n\n———\n\n") }
}
