import SwiftUI

struct PrehledView: View {
    @EnvironmentObject var v: Velin
    @State private var cesta = NavigationPath()
    @Environment(\.dynamicTypeSize) private var pismo
    private var velke: Bool { pismo.isAccessibilitySize }

    var body: some View {
        NavigationStack(path: $cesta) {
            TimelineView(.periodic(from: .now, by: 30)) { _ in
                ScrollView {
                    VStack(spacing: 12) {
                        hlavicka
                        if let d = PlatnostPodpisu.zbyva(v.ted()), d <= 2 {
                            Karta(okraj: Barva.pozor) { Label(d < 0 ? "Podpis appky vypršel" : d == 0 ? "Appka dnes přestane jít otevřít. Je potřeba ji obnovit." : "Appku je potřeba obnovit do \(Cesky.pocet(d, "dne", "dnů", "dnů")).", systemImage: "calendar.badge.exclamationmark").font(.subheadline).foregroundStyle(Barva.pozor) }
                        }
                        cekaNaTebe
                        platby
                        karty
                        dalsi
                    }
                    .padding(.horizontal, 16).padding(.bottom, 24)
                }
            }
            .background(Barva.pozadi)
            .navigationTitle("Přehled").navigationBarTitleDisplayMode(.inline)
            .refreshable { await v.obnovPrehled() }
            .navigationDestination(for: Domena.ID.self) { DomenaView(id: $0) }
            .navigationDestination(for: Sekce.self) { $0.obrazovka }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { v.hlasOtevren = true } label: { Image(systemName: "waveform.circle.fill").font(.title2) }.accessibilityLabel("Mluvit s Jarvisem") } }
        }
        .onAppear(perform: cil).onChange(of: v.cil) { cil() }
        .task { await v.obnovUcty() }
    }
    private func cil() {
        switch v.cil {
        case .domena(let id)?: cesta = NavigationPath([id]); v.cil = nil
        case .prehled?: cesta = NavigationPath(); v.cil = nil
        default: break
        }
    }

    private var hlavicka: some View {
        let s = v.souhrn, neumi = v.zdravi.neumi && v.spojeno
        return VStack(spacing: 6) {
            if neumi {
                Image(systemName: "hourglass").font(.system(size: 40)).foregroundStyle(Barva.nevim)
                Text("Hlídání stavu se teprve chystá").font(.title3.weight(.semibold)).multilineTextAlignment(.center)
                Text("Otázky, úkoly a chat už fungují.").font(.subheadline).foregroundStyle(Barva.slabsi)
            } else if !v.zkuseno && !v.spojeno {
                ProgressView().padding(.vertical, 14); Text("Připojuji se…").font(.title3.weight(.semibold))
                if let k = v.zdravi.kdy ?? v.prehledKdy { Text("Zatím vidíš stav \(Cas.stari(k, v.ted())).").font(.subheadline).foregroundStyle(Barva.slabsi) }
            } else if let c = v.chybaServeru {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 44)).foregroundStyle(Barva.pozor)
                Text("Server hlásí chybu").font(.title.weight(.bold)); Text(c).font(.subheadline).foregroundStyle(Barva.slabsi).multilineTextAlignment(.center)
            } else {
                Image(systemName: s.celkem.znak).font(.system(size: 44)).foregroundStyle(Barva.stavu(s.celkem))
                Text(s.nadpis).font(.title.weight(.bold)).multilineTextAlignment(.center)
                if let p = pod(s) { Text(p).font(.subheadline).foregroundStyle(Barva.slabsi).multilineTextAlignment(.center) }
                if !v.spojeno { Button("Zkusit znovu") { Task { await v.obnovPrehled() } }.buttonStyle(Tlacitko()).padding(.top, 6) }
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 18)
    }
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

    @ViewBuilder private var cekaNaTebe: some View {
        if v.cekaNaTebe > 0 {
            Button { v.zalozka = .prace } label: {
                Karta(okraj: Barva.pozor) {
                    HStack(spacing: 12) {
                        Image(systemName: "hand.raised.fill").foregroundStyle(Barva.pozor).font(.title3).frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\((2...4).contains(v.cekaNaTebe) ? "Čekají" : "Čeká") na tebe \(Cesky.pocet(v.cekaNaTebe, "věc", "věci", "věcí"))").font(.headline)
                            if let o = v.otazky.first { Text(Cesky.nelamat(o.text)).font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(3).multilineTextAlignment(.leading) }
                            else { Text("Vyřídit jde v okně na PC.").font(.subheadline).foregroundStyle(Barva.slabsi) }
                        }
                        Spacer(minLength: 0); Image(systemName: "chevron.right").foregroundStyle(Barva.slabsi)
                    }
                }
            }.buttonStyle(.plain)
        }
    }

    @ViewBuilder private var platby: some View {
        ForEach(v.ucty.data?.filter { $0.platba.map { (0...3).contains(Cas.dnu(od: v.ted(), do: $0)) } ?? false } ?? []) { u in
            NavigationLink(value: Sekce.ucty) {
                Karta(okraj: Barva.pozor) {
                    HStack(spacing: 12) {
                        Image(systemName: "creditcard.fill").foregroundStyle(Barva.pozor).font(.title3).frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) { Text(u.sluzba).font(.headline); if let p = u.platba { Text("Platba \(Cas.den(p, v.ted()).lowercased())").font(.subheadline).foregroundStyle(Barva.slabsi) } }
                        Spacer(minLength: 0); Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Barva.slabsi)
                    }
                }
            }.buttonStyle(.plain)
        }
    }

    private var karty: some View {
        let ted = v.ted(), s = v.souhrn
        let vse = v.zdravi.data?.domeny ?? []
        let problemy = s.problemy.compactMap { id in vse.first { $0.id == id } }
        let ostatni = vse.filter { d in !s.problemy.contains(d.id) }
        return VStack(spacing: 10) {
            ForEach(problemy) { d in NavigationLink(value: d.id) { KartaDomeny(d: d, s: v.stav(d), ted: ted) }.buttonStyle(.plain) }
            LazyVGrid(columns: velke ? [GridItem(.flexible())] : [GridItem(.flexible(), spacing: 10, alignment: .top), GridItem(.flexible(), alignment: .top)], spacing: 10) {
                ForEach(ostatni) { d in NavigationLink(value: d.id) { DlazdiceDomeny(d: d, s: v.stav(d), ted: ted) }.buttonStyle(.plain) }
            }
        }
    }
    private var dalsi: some View {
        VStack(spacing: 0) {
            ForEach(Sekce.allCases) { s in
                NavigationLink(value: s) {
                    HStack(spacing: 14) { Image(systemName: s.znak).frame(width: 26).foregroundStyle(Barva.akcent); Text(s.nazev); Spacer(); Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Barva.slabsi) }
                        .padding(.vertical, 14).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if s != Sekce.allCases.last { Divider() }
            }
        }.padding(.top, 8)
    }
}

enum Sekce: String, CaseIterable, Identifiable, Hashable {
    case kalendar, email, rutiny, ucty
    var id: String { rawValue }
    var nazev: String { switch self { case .kalendar: return "Kalendář"; case .email: return "Emaily k odpovědi"; case .rutiny: return "Rutiny"; case .ucty: return "Účty" } }
    var znak: String { switch self { case .kalendar: return "calendar"; case .email: return "envelope"; case .rutiny: return "arrow.triangle.2.circlepath"; case .ucty: return "creditcard" } }
    @MainActor @ViewBuilder var obrazovka: some View { switch self { case .kalendar: KalendarView(); case .email: EmailView(); case .rutiny: RutinyView(); case .ucty: UctyView() } }
}

struct KartaDomeny: View {
    let d: Domena, s: StavKarty, ted: Date
    var body: some View {
        Karta(okraj: Barva.stavu(s)) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: s.znak).foregroundStyle(Barva.stavu(s)).font(.title3).frame(width: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text(d.nazev).font(.headline)
                    Text(duvod(d, s, ted)).font(.subheadline).foregroundStyle(Barva.slabsi).multilineTextAlignment(.leading)
                    if let c = casKarty(d, s, ted) { Text(c).font(.caption).foregroundStyle(Barva.slabsi) }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Barva.slabsi)
            }
        }.accessibilityElement(children: .combine).accessibilityValue(s.slovo)
    }
}
func casKarty(_ d: Domena, _ s: StavKarty, _ ted: Date) -> String? { s == .nevim && d.stav != .nevim ? nil : d.dataZ.map { "stav \(Cas.stari($0, ted))" } }
func duvod(_ d: Domena, _ s: StavKarty, _ ted: Date) -> String {
    if s == .nevim, d.stav != .nevim { return "Nevím, naposledy " + (d.dataZ.map { Cas.stari($0, ted) } ?? "neznámo kdy") }
    return Cesky.nelamat(d.duvod.isEmpty ? s.slovo : d.duvod)
}
struct DlazdiceDomeny: View {
    let d: Domena, s: StavKarty, ted: Date
    var body: some View {
        let t = d.ztisena(ted)
        Karta {
            VStack(alignment: .leading, spacing: 6) {
                HStack { Image(systemName: t ? "bell.slash.fill" : s.znak).foregroundStyle(t ? Barva.nevim : Barva.stavu(s)); Spacer() }
                Text(d.nazev).font(.subheadline.weight(.semibold)).lineLimit(2, reservesSpace: false)
                Text(t ? "Ztišeno, \(s.slovo.lowercased())" : duvod(d, s, ted)).font(.caption).foregroundStyle(Barva.slabsi).lineLimit(3).multilineTextAlignment(.leading)
                if let c = casKarty(d, s, ted) { Text(c).font(.caption2).foregroundStyle(Barva.slabsi) }
                Spacer(minLength: 0)
            }
        }.accessibilityElement(children: .combine).accessibilityValue(s.slovo)
    }
}

struct DomenaView: View {
    let id: String
    @EnvironmentObject var v: Velin
    var body: some View {
        ScrollView {
            if let d = v.zdravi.data?.domeny.first(where: { $0.id == id }) {
                let ted = v.ted(), s = v.stav(d)
                VStack(alignment: .leading, spacing: 14) {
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
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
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
