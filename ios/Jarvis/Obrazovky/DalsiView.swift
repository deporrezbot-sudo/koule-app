import SwiftUI
import AppIntents

struct EmailView: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        Obrazovka(nazev: "Emaily k odpovědi", zdroj: v.emaily, prazdne: { $0.isEmpty }, znak: "envelope.open", nic: "Nikdo nečeká", obnov: { await v.obnovEmaily() }) { e in
            ForEach(e) { x in
                Karta { VStack(alignment: .leading, spacing: 4) { HStack(alignment: .firstTextBaseline) { Text(x.odesilatel).font(.headline); Spacer(); if let c = x.cekaOd { Text("čeká \(Cas.trvani(c, v.ted()))").font(.footnote).foregroundStyle(Barva.pozor) } }; Text(Cesky.porrez(x.predmet)).font(.subheadline).foregroundStyle(Barva.slabsi) } }
            }
            Poznamka("Jen emaily, u kterých se čeká na tebe. Odpovídá se mimo appku.")
        }
    }
}
struct RutinyView: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        Obrazovka(nazev: "Rutiny", zdroj: v.rutiny, prazdne: { $0.isEmpty }, znak: "arrow.triangle.2.circlepath", nic: "Zatím žádné rutiny", obnov: { await v.obnovRutiny() }) { r in
            ForEach(Rutina.serad(r)) { x in
                Karta {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { Text(Cesky.porrez(x.nazev)).font(.headline); Spacer(); if x.stav != .ok { Label(x.stav.slovo, systemImage: x.stav.znak).font(.subheadline.weight(.semibold)).foregroundStyle(Barva.stavu(x.stav)) } }
                        if !x.duvod.isEmpty { Text(Cesky.nelamat(x.duvod)).font(.subheadline).foregroundStyle(Barva.slabsi) }
                        Text([x.posledni.map { "naposledy \(Cas.stari($0, v.ted()))" } ?? "naposledy neznámo", x.dalsi.map { "další \(Cas.den($0, v.ted()).lowercased()) \(Cas.hodiny($0))" }].compactMap { $0 }.joined(separator: " · ")).font(.footnote).foregroundStyle(Barva.slabsi)
                        if !x.denik.isEmpty { DisclosureGroup("Deník") { VStack(alignment: .leading, spacing: 4) { ForEach(Array(x.denik.enumerated()), id: \.offset) { Text($0.element).font(.footnote.monospaced()).frame(maxWidth: .infinity, alignment: .leading) } }.padding(.top, 4) }.font(.footnote) }
                    }
                }
            }
        }
    }
}
struct VyuzitiUctu: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        if !v.vyuziti.isEmpty {
            Karta {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Využití Claude").font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(v.vyuziti) { u in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Účet \(u.id.uppercased())").font(.body.weight(.medium))
                            Text("Týden: \(u.tydenText(v.ted()))").font(.subheadline).monospacedDigit().foregroundStyle(Barva.slabsi)
                            Text("5 hodin: \(u.petihodText(v.ted()))").font(.subheadline).monospacedDigit().foregroundStyle(Barva.slabsi)
                        }.multilineTextAlignment(.leading).accessibilityElement(children: .combine)
                        if u.id != v.vyuziti.last?.id { Cara(odsad: 0) }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct PenizeNeboUcty: View { @EnvironmentObject var v: Velin; var body: some View { if v.umiPenize { PenizeView() } else { UctyView() } } }
struct UctyView: View {
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo
    private var velke: Bool { pismo.isAccessibilitySize }
    var body: some View {
        Obrazovka(nazev: "Peníze", zdroj: v.ucty, prazdne: { $0.isEmpty }, znak: "creditcard", nic: "Seznam účtů se připravuje", nahore: AnyView(VyuzitiUctu()), obnov: { await v.obnovUcty() }) { u in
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
                            if let dnu { Text(dnu < 0 ? "už proběhla" : dnu == 0 ? "dnes" : dnu == 1 ? "zítra" : "za \(Cesky.pocet(dnu, "den", "dny", "dní"))").font(.footnote).foregroundStyle((0...3).contains(dnu) ? Barva.pozor : Barva.slabsi) }
                        }
                    }
                }
            }
            Poznamka("Datum ukazuje další platbu. Hesla ani karty tu nejsou.")
        }
    }
}

struct KartaTelefonu: View {
    @EnvironmentObject var v: Velin
    let t: Telefon
    @State private var bezi = false
    static var vetaCekam: String { "Tenhle telefon musí nejdřív potvrdit tvůj stávající." + (UserDefaults.standard.string(forKey: "klic_kod").map { " Kontrolní kód: \($0)." } ?? "") }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Nový telefon chce schvalovat kredity", systemImage: "iphone.gen3.badge.exclamationmark").font(.headline).foregroundStyle(Barva.pozor)
            Text(Cesky.telefon(t.nazev) + (t.cas.map { ", přihlášený \(Cas.stari($0, v.ted()))" } ?? "")).font(.subheadline)
            if let k = t.kod { VStack(alignment: .leading, spacing: 3) { Text("Na něm musí být stejný kontrolní kód:").font(.footnote).foregroundStyle(Barva.slabsi); Text(k.replacingOccurrences(of: " ", with: "\u{00A0}")).font(.title3.monospaced().weight(.bold)).lineLimit(1).minimumScaleFactor(0.5) } }
            Text("Když jsi ho nepřihlašoval ty, odmítni ho.").font(.footnote).foregroundStyle(Barva.slabsi)
            HStack(spacing: 10) {
                Button("Odmítnout") { spust { await v.odmitni(t) } }.buttonStyle(Tlacitko(hlavni: true, siroke: true)).disabled(v.obnova != nil)
                Button("Potvrdit") { spust { await v.potvrd(t) } }.buttonStyle(Tlacitko(siroke: true))
            }.disabled(bezi || !v.spojeno)
            if v.obnova != nil { Text("Odmítnout půjde, až zrušíš předání.").font(.footnote).foregroundStyle(Barva.slabsi) }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
    }
    private func spust(_ p: @escaping () async -> Void) { bezi = true; Task { await p(); bezi = false } }
}

struct KartaObnovy: View {
    @EnvironmentObject var v: Velin
    let x: Obnova
    @State private var bezi = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if v.smiKredity {
                Label("Telefon \(Cesky.telefon(x.nazev)) má převzít schvalování kreditů", systemImage: "exclamationmark.shield.fill").font(.headline).foregroundStyle(Barva.chyba)
                Text((kdy.map { "Stane se to \($0)." } ?? "Lhůta 24 hodin ještě nezačala.") + " Nejsi to ty? Zruš to.").font(.subheadline)
                if x.kPodpisu != nil { Button("Zrušit předání") { bezi = true; Task { await v.zrusObnovu(x); bezi = false } }.buttonStyle(Tlacitko(hlavni: true, siroke: true)).disabled(bezi || !v.spojeno) }
                else { Text("Zrušit to jde v okně na PC.").font(.footnote).foregroundStyle(Barva.slabsi) }
            } else {
                Label("Schvalování kreditů se předává", systemImage: "hourglass").font(.headline)
                Text("Telefon \(Cesky.telefon(x.nazev)) ho dostane \(kdy ?? "24 hodin po prvním upozornění").").font(.subheadline)
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
    }
    private var kdy: String? { x.konec.map { Cas.kdy($0, v.ted()) } }
}

struct NastaveniView: View {
    @EnvironmentObject var v: Velin
    @EnvironmentObject var zamek: Zamek
    @ObservedObject private var denni = Denni.spolecne
    @AppStorage(ZivyPrubeh.klic) private var zivy = true
    @AppStorage("nahlas") private var nahlas = true
    @State private var odhlasit = false
    @State private var starty: [ZaznamStartu] = []
    var body: some View {
        Group {
            Form { Group {
                Section {
                    if let p = v.push.data {
                        if let d = p.vypnutoDo, d > v.ted() { HStack { Label("Vypnutá do \(Cas.den(d, v.ted()).lowercased()) \(Cas.hodiny(d))", systemImage: "bell.slash.fill"); Spacer(); Button("Zapnout") { zmen { $0.vypnutoDo = nil } } } }
                        else { Menu { Button("Na hodinu") { zmen { $0.vypnutoDo = v.ted().addingTimeInterval(3600) } }; Button("Do rána") { zmen { $0.vypnutoDo = rano(v.ted()) } } } label: { Text("Vypnout upozornění").multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) } }
                        DatePicker("Ticho od", selection: cas(\.tichoOd), displayedComponents: .hourAndMinute)
                        DatePicker("Ticho do", selection: cas(\.tichoDo), displayedComponents: .hourAndMinute)
                        Toggle("Výpadky hlásit i v noci", isOn: Binding(get: { p.horiVNoci }, set: { n in zmen { $0.horiVNoci = n } }))
                        if p.penize != nil { Toggle("Platba za 3 dny", isOn: Binding(get: { p.penize ?? true }, set: { n in zmen { $0.penize = n } })) }
                    } else if v.push.neumi { Text("Nastavení přibude s novým serverem.").foregroundStyle(Barva.slabsi) }
                    else if let c = v.push.chyba { Text(c).foregroundStyle(Barva.pozor) } else { ProgressView() }
                } header: { hl("Upozornění") } footer: { hl("Chodí přes appku ntfy, když na tebe něco čeká nebo něco přestane běžet. V době ticha počkají na ráno, výpadky jen když je nechceš hlásit i v noci. Dokud jsou vypnutá, nepřijde nic, ani výpadek.") }
                if let p = v.push.data, p.umiSouhrn {
                    Section { souhrn("Ranní souhrn", \.souhrnRano, "08:00"); souhrn("Večerní souhrn", \.souhrnVecer, "21:00") } header: { hl("Souhrn") } footer: { hl("Ráno, co tě dnes čeká, večer, jak to dopadlo. Přijde přes ntfy, i když je ticho.") }
                }
                Section { Picker("Vzhled", selection: $denni.volba) { ForEach(Doba.Volba.allCases) { Text($0.nazev).tag($0) } }.pickerStyle(.segmented) } header: { hl("Vzhled") } footer: { hl("Světlý je barevný. Sám: přes den barevný, od 18:00 do 6:00 tmavý.") }
                Section { Picker("Domů", selection: Binding(get: { !v.bezPlochy ? 0 : v.stareDnes ? 2 : 1 }, set: { v.bezPlochy = $0 != 0; if $0 != 0 { v.prepniDnes($0 == 2) } })) { Text("Plocha").tag(0); Text("Dlaždice").tag(1); Text("Malé ikony").tag(2) } } footer: { hl("Plocha je jako na iPhonu: podrž ikonu a uprav si ji. Každá podoba si pamatuje svoje rozložení.") }
                if v.umi.contains("zive") { Section { Toggle("Průběh na zamčené obrazovce", isOn: $zivy).onChange(of: zivy) { _, z in if !z { Task { await ZivyPrubeh.konec() } } } } footer: { hl("Odpočet do vydání a dlouhá práce v procentech. Spustí se, když otevřeš \(Soukrome.appka). Když po čase vydání telefon neví, jak dopadlo, napíše to a nabídne Ověřit.") } }
                Section { Toggle("Číst odpovědi nahlas při mluvení", isOn: $nahlas); ShortcutsLink().frame(maxWidth: .infinity) } header: { hl("Hlas") } footer: { hl("Mluvit jedním stiskem: v Nastavení iPhonu otevři Tlačítko akce, posuň na Zkratku a vyber \(Soukrome.appka), Mluvit. V appce stačí podržet M uprostřed dole.") }
                Section { Toggle("Zamykat přes Face ID", isOn: Binding(get: { zamek.zapnuto }, set: { n in Task { await zamek.prepni(n) } })) } header: { hl("Zámek") } footer: { hl("Po 5 minutách mimo appku a po každém novém spuštění.") }
                Section {
                    LabeledContent("Server") { hl(v.spojeno ? "připojeno" : "neozývá se") }
                    LabeledContent("Obnova appky") { hl("sama, když jsi na domácí Wi-Fi a běží PC") }
                    LabeledContent("Verze", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                    LabeledContent("Poslední starty") { hl(ZaznamStartu.veta(starty)) }
                    LabeledContent("Kredity z telefonu") { hl(v.cekamNaPotvrzeni ? "čeká na potvrzení" : v.faceIdZmena ? "přes Face ID, možná nepůjde" : v.smiKredity ? "přes Face ID" : "jen na PC") }
                    if v.faceIdZmena { Text(KlicSchvaleni.vetaZmena).font(.footnote).foregroundStyle(Barva.slabsi) }
                    if v.cekamNaPotvrzeni { Text(KartaTelefonu.vetaCekam).font(.footnote).foregroundStyle(Barva.pozor) }
                    else if !v.smiKredity, !KlicSchvaleni.duvod.isEmpty { Text(KlicSchvaleni.duvod).font(.footnote).foregroundStyle(Barva.slabsi) }
                    Button("Přihlásit znovu") { v.ukazPrihlaseni() }
                    Button("Odhlásit telefon", role: .destructive) { odhlasit = true }
                } header: { hl("Připojení") }
                if let x = v.obnova { Section { KartaObnovy(x: x) } }
                if !v.cekajiciTelefony.isEmpty { Section { ForEach(v.cekajiciTelefony) { KartaTelefonu(t: $0) } } header: { hl("Čeká na potvrzení") } }
                Section { NavigationLink("Licence") { ScrollView { Text(Licence.text).font(.footnote.monospaced()).padding() }.navigationTitle("Licence") } }
            }.listRowBackground(Barva.plocha) }
            .scrollContentBackground(.hidden).background(Pozadi())
            .navigationTitle("Nastavení").navigationBarTitleDisplayMode(.inline)
        }
        .task { starty = await HlidacStartu.spolecny.starty(); await v.obnovPush() }
        .confirmationDialog("Odhlásit telefon?", isPresented: $odhlasit, titleVisibility: .visible) { Button("Odhlásit a smazat obsah", role: .destructive) { v.odhlas() }; Button("Zpět", role: .cancel) {} } message: { Text("Smaže se přístup, uložená historie i neodeslané zprávy." + (v.umiTelefony && v.smiKredity && v.telefony.filter(\.schvaluje).count <= 1 ? " Je to tvůj jediný telefon, který schvaluje kredity. Po odhlášení ho nebude čím potvrdit. Když chceš jen nový kód, použij Přihlásit znovu." : "")) }
    }
    private func hl(_ t: String) -> Text { Text(t).foregroundStyle(Barva.slabsi) }
    private func zmen(_ z: (inout NastaveniPush) -> Void) { guard var n = v.push.data else { return }; z(&n); Task { await v.ulozPush(n) } }
    @ViewBuilder private func souhrn(_ n: String, _ k: WritableKeyPath<NastaveniPush, String?>, _ vychozi: String) -> some View {
        Toggle(n, isOn: Binding(get: { v.push.data?[keyPath: k] != nil }, set: { z in zmen { $0[keyPath: k] = z ? vychozi : nil } }))
        if v.push.data?[keyPath: k] != nil {
            DatePicker("Čas", selection: Binding(get: { Self.hodina(v.push.data?[keyPath: k] ?? vychozi) }, set: { d in zmen { $0[keyPath: k] = Self.text(d) } }), displayedComponents: .hourAndMinute).accessibilityLabel(n + ", čas")
        }
    }
    private static func hodina(_ t: String) -> Date { let c = t.split(separator: ":").compactMap { Int($0) }; return Calendar.current.date(bySettingHour: c.first ?? 8, minute: c.count > 1 ? c[1] : 0, second: 0, of: Date()) ?? Date() }
    private static func text(_ d: Date) -> String { let c = Calendar.current.dateComponents([.hour, .minute], from: d); return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) }
    private func cas(_ k: WritableKeyPath<NastaveniPush, String>) -> Binding<Date> {
        Binding(get: { let c = (v.push.data?[keyPath: k] ?? "22:00").split(separator: ":").compactMap { Int($0) }; return Calendar.current.date(bySettingHour: c.first ?? 22, minute: c.count > 1 ? c[1] : 0, second: 0, of: Date()) ?? Date() },
                set: { d in let c = Calendar.current.dateComponents([.hour, .minute], from: d); zmen { $0[keyPath: k] = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) } })
    }
}
enum Licence {
    static var text: String { ["LICENSE-Enchanted"].compactMap { Bundle.main.url(forResource: $0, withExtension: "txt") }.compactMap { try? String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n\n———\n\n") }
}
