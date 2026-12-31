import SwiftUI

struct PrehledView: View {
    @EnvironmentObject var v: Velin
    @State private var cesta = NavigationPath()
    @State private var vystup: Vystup?
    @Environment(\.dynamicTypeSize) private var pismo
    @State private var odemcena: Int?

    var body: some View {
        NavigationStack(path: $cesta) {
            ScrollView {
                TimelineView(.periodic(from: .now, by: 30)) { _ in
                    VStack(spacing: 14) {
                        hlavicka
                        if let d = PlatnostPodpisu.zbyva(v.ted()), d <= 2 {
                            Karta { Label(d < 0 ? "Podpis appky vypršel" : d == 0 ? "Appka dnes přestane jít otevřít. Je potřeba ji obnovit." : "Appku je potřeba obnovit do \(Cesky.pocet(d, "dne", "dnů", "dnů")).", systemImage: "calendar.badge.exclamationmark").font(.subheadline).foregroundStyle(Barva.pozor) }
                        }
                        karty
                        cekaNaTebe
                        platby
                        dalsi
                        vyuziti
                    }
                    .padding(.horizontal, 16).padding(.bottom, 24)
                }
            }
            .background(Barva.pozadi)
            .navigationTitle(cesta.isEmpty ? nadpis : "Přehled").navigationBarTitleDisplayMode(.large)
            .refreshable { await v.obnovPrehled() }
            .navigationDestination(for: Domena.ID.self) { DomenaView(id: $0) }
            .navigationDestination(for: Sekce.self) { $0.obrazovka }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { v.hlasOtevren = true } label: { Image(systemName: "waveform.circle.fill").font(.title2) }.accessibilityLabel("Mluvit s Jarvisem") } }
        }
        .onAppear(perform: cil).onChange(of: v.cil) { cil() }
        .task { await v.obnovUcty() }
        .animation(.default, value: prvni?.id)
        .onChange(of: v.zavriListy) { vystup = nil }
        .sheet(item: $vystup) { Prohlizec(vystup: $0).zakryt(list: true) }
    }
    private func cil() {
        switch v.cil {
        case .domena(let id)?: cesta = NavigationPath([id]); v.cil = nil
        case .prehled?: cesta = NavigationPath(); v.cil = nil
        default: break
        }
    }

    private var nadpis: String {
        if v.zdravi.neumi && v.spojeno { return "Přehled" }
        if !v.zkuseno && !v.spojeno { return "Připojuji se…" }
        if v.chybaServeru != nil { return "Server hlásí chybu" }
        if !v.spojeno { return "Server se neozývá" }
        switch Cas.kalendar.component(.hour, from: v.ted()) { case 4..<9: return "Dobré ráno"; case 9..<18: return "Dobrý den"; default: return "Dobrý večer" }
    }
    private var hlavicka: some View {
        let s = v.souhrn
        return VStack(alignment: .leading, spacing: 4) {
            if v.zdravi.neumi && v.spojeno { veta("Hlídání stavu se teprve chystá", "hourglass", Barva.nevim); drobne("Otázky, úkoly a chat už fungují.") }
            else if !v.zkuseno && !v.spojeno {
                HStack(spacing: 10) { ProgressView(); if let k = v.zdravi.kdy ?? v.prehledKdy { drobne("Zatím vidíš stav \(Cas.stari(k, v.ted())).") } }
            } else if let c = v.chybaServeru { veta(c, "exclamationmark.triangle.fill", Barva.pozor) }
            else {
                if v.spojeno { veta(s.nadpis, s.celkem.znak, Barva.stavu(s.celkem)) }
                if v.spojeno, s.celkem == .chyba, let d = v.zdravi.data?.domeny.first(where: { $0.id == s.problemy.first }) {
                    NavigationLink(value: d.id) { Text("\(Text(d.nazev).foregroundStyle(Barva.text).fontWeight(.medium)): \(duvod(d, v.stav(d), v.ted()))").font(.subheadline).foregroundStyle(Barva.slabsi).multilineTextAlignment(.leading).lineLimit(4).frame(minHeight: 32).contentShape(Rectangle()) }.buttonStyle(.plain)
                }
                if let p = pod(s) { drobne(p) }
                if !v.spojeno { Button("Zkusit znovu") { Task { await v.obnovPrehled() } }.buttonStyle(Tlacitko(hlavni: true)).padding(.top, 8) }
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 4)
    }
    private func veta(_ t: String, _ znak: String, _ b: Color) -> some View { Label { Text(t).foregroundStyle(Barva.text) } icon: { Image(systemName: znak).foregroundStyle(b) }.font(.title3.weight(.medium)) }
    private func drobne(_ t: String) -> some View { Text(t).font(.subheadline).foregroundStyle(Barva.slabsi) }
    private func pod(_ s: Souhrn) -> String? {
        var c: [String] = []
        if !v.spojeno { c.append("Je zapnutý Tailscale?"); if let k = v.zdravi.kdy ?? v.prehledKdy { c.append("Poslední stav \(Cas.stari(k, v.ted())).") } }
        if v.zastaveno { c.append("Agenti Kanceláře stojí\(v.zastavenoOd.map { " (zastaveno \(Cas.stari($0, v.ted())))" } ?? ""), dokud nedáš START v Chatu.") }
        if let n = v.zdravi.data?.nehlidane, !n.isEmpty { c.append("Zatím se nehlídá: \(n.joined(separator: ", ")).") }
        else if v.spojeno, v.zdravi.data != nil, v.zdravi.data?.nehlidane == nil { c.append("Server zatím nehlídá všechno.") }
        if v.zdravi.data?.pcSpi == true { c.append("PC spí" + (v.zdravi.data?.dataZ.map { ", poslední data z něj: \(Cas.stari($0, v.ted()))." } ?? ".")) }
        if s.ztisenych > 0 { c.append("Ztišené: \(s.ztisenych).") }
        return c.isEmpty ? nil : c.joined(separator: " ")
    }

    private var prvni: Otazka? { v.otazky.first { $0.jdeVyridit(v.ted()) } ?? v.otazky.first }
    @ViewBuilder private var cekaNaTebe: some View {
        if let o = prvni { KartaOtazky(o: o, otevri: { let z = v.zavriListy, x = await v.vystup($0); if z == v.zavriListy { vystup = x } }).transition(.opacity)
                .task {
                    if odemcena != nil, odemcena != o.id { do { try await Task.sleep(nanoseconds: 1_200_000_000) } catch { return } }
                    odemcena = o.id
                }.id(o.id)
                .disabled(odemcena != o.id)
        }
        let dalsich = v.cekaNaTebe - (v.otazky.isEmpty ? 0 : 1)
        if dalsich > 0 {
            Button { v.zalozka = .prace } label: {
                Karta { radek("hand.raised.fill", Barva.pozorPlna, "\((2...4).contains(dalsich) ? "Čekají" : "Čeká") na tebe \(v.otazky.isEmpty ? "" : "ještě ")\(Cesky.pocet(dalsich, "věc", "věci", "věcí"))", v.otazky.isEmpty ? "Vyřídit jde v okně na PC." : nil) }
            }.buttonStyle(.plain)
        }
    }
    private func radek(_ znak: String, _ b: Color, _ t: String, _ pod: String? = nil) -> some View {
        HStack(spacing: 12) {
            Ikona(znak: znak, barva: b)
            VStack(alignment: .leading, spacing: 2) { Text(t).font(.body.weight(.medium)).multilineTextAlignment(.leading); if let pod { Text(pod).font(.footnote).foregroundStyle(Barva.slabsi).multilineTextAlignment(.leading) } }
            Spacer(minLength: 0); Sipka()
        }.frame(minHeight: 36).contentShape(Rectangle())
    }

    @ViewBuilder private var platby: some View {
        ForEach(v.ucty.data?.filter { $0.platba.map { (0...3).contains(Cas.dnu(od: v.ted(), do: $0)) } ?? false } ?? []) { u in
            NavigationLink(value: Sekce.ucty) { Karta { radek("creditcard.fill", Barva.pozorPlna, u.sluzba, u.platba.map { "Platba \(Cas.den($0, v.ted()).lowercased())" }) } }.buttonStyle(.plain)
        }
    }

    @ViewBuilder private var karty: some View {
        let ted = v.ted(), s = v.souhrn
        let vse = v.zdravi.data?.domeny ?? []
        let serazene = s.problemy.compactMap { id in vse.first { $0.id == id } } + vse.filter { d in !s.problemy.contains(d.id) }
        if !serazene.isEmpty {
            mrizka { ForEach(serazene) { d in NavigationLink(value: d.id) { DlazdiceDomeny(d: d, s: v.stav(d), ted: ted, ziva: v.spojeno) }.buttonStyle(.plain) } }
        }
    }
    private func mrizka<O: View>(@ViewBuilder _ o: () -> O) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: pismo.isAccessibilitySize ? 2 : pismo > .xLarge ? 4 : 5), spacing: 8, content: o)
    }
    @ViewBuilder private var vyuziti: some View {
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
    private var dalsi: some View {
        mrizka { ForEach(Sekce.allCases) { s in NavigationLink(value: s) { Dlazdice(nazev: s.kratce) { Ikona(znak: s.znak).scaleEffect(40 / 36) } }.buttonStyle(.plain).accessibilityLabel(s.nazev) } }
    }
}

enum Sekce: String, CaseIterable, Identifiable, Hashable {
    case kalendar, email, rutiny, ucty
    var id: String { rawValue }
    var nazev: String { switch self { case .kalendar: return "Kalendář"; case .email: return "Emaily k odpovědi"; case .rutiny: return "Rutiny"; case .ucty: return "Účty" } }
    var kratce: String { self == .email ? "Emaily" : nazev }
    var znak: String { switch self { case .kalendar: return "calendar"; case .email: return "envelope"; case .rutiny: return "arrow.triangle.2.circlepath"; case .ucty: return "creditcard" } }
    @MainActor @ViewBuilder var obrazovka: some View { switch self { case .kalendar: KalendarView(); case .email: EmailView(); case .rutiny: RutinyView(); case .ucty: UctyView() } }
}

struct Dlazdice<O: View>: View {
    let nazev: String
    @ViewBuilder var obraz: O
    var body: some View {
        VStack(spacing: 5) {
            obraz.frame(width: 40, height: 40)
            Text(nazev).font(.caption2.weight(.medium)).foregroundStyle(Barva.text).lineLimit(1).minimumScaleFactor(0.75)
        }
        .padding(.vertical, 9).padding(.horizontal, 3).frame(maxWidth: .infinity)
        .background(Barva.plocha, in: RoundedRectangle(cornerRadius: 16, style: .continuous)).contentShape(Rectangle())
    }
}
struct DlazdiceDomeny: View {
    let d: Domena, s: StavKarty, ted: Date, ziva: Bool
    var body: some View {
        let t = d.ztisena(ted), zle = ziva && !t && s != .ok
        Dlazdice(nazev: Soukrome.kratce[d.id] ?? d.nazev) { LogoDomeny(id: d.id, znak: d.znak) }
            .overlay(alignment: .topTrailing) {
                Group {
                    if t { Image(systemName: "bell.slash.fill").foregroundStyle(Barva.nevim) }
                    else if s == .ok { Circle().fill(Barva.ok).frame(width: 9, height: 9).padding(3) }
                    else { Image(systemName: s.znak).foregroundStyle(Barva.stavu(s)) }
                }.font(.system(size: 15, weight: .bold)).background(Barva.plocha, in: Circle()).padding(4)
            }
            .overlay { if zle { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Barva.plna(s), lineWidth: 2.5) } }
            .accessibilityElement(children: .ignore).accessibilityLabel(d.nazev).accessibilityAddTraits(.isButton)
            .accessibilityValue((t ? "ztišeno, " : "") + s.slovo + (s == .ok ? "" : ", " + duvod(d, s, ted)))
    }
}
struct LogoDomeny: View {
    let id: String, znak: String
    private static var nactene: [String: UIImage] = [:]
    private static func obrazek(_ n: String) -> UIImage? {
        if let o = nactene[n] { return o }
        let o = ["webp", "png"].lazy.compactMap { Bundle.main.path(forResource: n, ofType: $0) }.first.flatMap(UIImage.init(contentsOfFile:))
        nactene[n] = o
        return o
    }
    var body: some View {
        let jmena = Soukrome.loga[id] ?? [], loga = jmena.compactMap(Self.obrazek)
        ZStack {
            if jmena == ["jarvis"] { Znacka().scaleEffect(1.5) }
            else if loga.count == 2 {
                ForEach(0..<2, id: \.self) { i in
                    Image(uiImage: loga[i]).resizable().scaledToFill().frame(width: 27, height: 27).clipShape(Circle()).overlay { Circle().stroke(Barva.plocha, lineWidth: 1.5) }.offset(x: i == 0 ? -7 : 7, y: i == 0 ? -6 : 6)
                }
            }
            else if let o = loga.first { Image(uiImage: o).resizable().scaledToFit() }
            else { Ikona(znak: znak).scaleEffect(40 / 36) }
        }
        .frame(width: 40, height: 40)
        .overlay(alignment: .bottomLeading) {
            if !loga.isEmpty, let z = Soukrome.znacky[id] {
                Image(systemName: z).font(.system(size: 9, weight: .bold)).foregroundStyle(Barva.naBarve).frame(width: 17, height: 17).background(Barva.akcent, in: Circle()).overlay { Circle().stroke(Barva.plocha, lineWidth: 1.5) }.offset(x: -4, y: 3)
            }
        }.accessibilityHidden(true)
    }
}
extension Domena {
    var znak: String { Soukrome.znaky[id] ?? "square.grid.2x2.fill" }
}
func duvod(_ d: Domena, _ s: StavKarty, _ ted: Date) -> String {
    if s == .nevim, d.stav != .nevim { return "Nevím, naposledy " + (d.dataZ.map { Cas.stari($0, ted) } ?? "neznámo kdy") }
    return Cesky.nelamat(d.duvod.isEmpty ? s.slovo : d.duvod)
}
struct DomenaView: View {
    let id: String
    @EnvironmentObject var v: Velin
    var body: some View {
        ScrollView {
            if let d = v.zdravi.data?.domeny.first(where: { $0.id == id }) {
                let ted = v.ted(), s = v.stav(d)
                Karta { VStack(alignment: .leading, spacing: 14) {
                    Label(s.slovo, systemImage: s.znak).font(.title2.weight(.bold)).foregroundStyle(Barva.stavu(s))
                    Text(duvod(d, s, ted)).font(.body)
                    if let c = d.dataZ { Text("Stav \(Cas.stari(c, ted))").font(.footnote).foregroundStyle(Barva.slabsi) }
                    if d.ztisena(ted), let k = d.ztisenoDo { Label("Ztišeno do \(Cas.den(k, ted).lowercased()) \(Cas.hodiny(k))", systemImage: "bell.slash").font(.footnote) }
                    Zalomeni {
                        Button("Předat Jarvisovi") { v.predejJarvisovi(d) }.buttonStyle(Tlacitko(hlavni: true))
                        Button("Ověřit znovu") { Task { await v.over(d) } }.buttonStyle(Tlacitko())
                        if d.ztisena(ted) { Button("Zrušit ztišení") { Task { await v.ztis(d, nil) } }.buttonStyle(Tlacitko()) }
                        else {
                            Menu("Ztišit") {
                                Button("Na hodinu") { Task { await v.ztis(d, v.ted().addingTimeInterval(3600)) } }
                                Button("Do rána") { Task { await v.ztis(d, rano(v.ted())) } }
                                Button("Na týden") { Task { await v.ztis(d, v.ted().addingTimeInterval(7 * 86400)) } }
                            }.buttonStyle(Tlacitko())
                        }
                    }
                    Text("„Ověřit znovu“ jen znovu zjistí stav, nic nespustí.").font(.footnote).foregroundStyle(Barva.slabsi)
                } }.padding(16)
            } else { Prazdno(znak: "questionmark.circle", text: "Tahle oblast už v přehledu není") }
        }
        .background(Barva.pozadi).navigationTitle(v.zdravi.data?.domeny.first { $0.id == id }?.nazev ?? "").navigationBarTitleDisplayMode(.inline)
    }
}
func rano(_ ted: Date) -> Date { Cas.kalendar.nextDate(after: ted, matching: DateComponents(hour: 8, minute: 0), matchingPolicy: .nextTime) ?? ted.addingTimeInterval(8 * 3600) }

enum PlatnostPodpisu {
    static let datum: Date? = {
        guard let u = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"), let d = try? Data(contentsOf: u),
              let a = d.range(of: Data("<?xml".utf8)), let b = d.range(of: Data("</plist>".utf8)), a.lowerBound < b.upperBound,
              let p = try? PropertyListSerialization.propertyList(from: d[a.lowerBound..<b.upperBound], format: nil) as? [String: Any] else { return nil }
        return p["ExpirationDate"] as? Date
    }()
    static func zbyva(_ ted: Date) -> Int? { datum.map { $0 < ted ? -1 : Cas.dnu(od: ted, do: $0) } }
}
