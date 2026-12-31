import SwiftUI

enum Vic: String, CaseIterable, Identifiable, Hashable {
    case prace, oblasti, souhrn, vysledky, email, rutiny, ucty, doplnek, nastaveni
    @MainActor static func vse(_ v: Velin) -> [Vic] {
        allCases.filter { x in
            switch x {
            case .doplnek: return !Doplnek.nazev.isEmpty
            case .souhrn: return v.umi.contains("souhrn") || !v.souhrny.isEmpty
            case .vysledky: return v.umi.contains("vysledky") || v.vysledky.data != nil
            default: return true
            }
        }
    }
    var id: String { rawValue }
    var nazev: String { switch self { case .prace: return "Práce agentů"; case .oblasti: return "Oblasti a galerie"; case .souhrn: return "Souhrn"; case .vysledky: return "Výsledky videí"; case .email: return "Emaily"; case .rutiny: return "Rutiny"; case .ucty: return "Účty a využití"; case .doplnek: return Doplnek.nazev; case .nastaveni: return "Nastavení" } }
    var znak: String { switch self { case .prace: return "checklist"; case .oblasti: return "photo.on.rectangle.angled"; case .souhrn: return "sun.horizon.fill"; case .vysledky: return "chart.bar.fill"; case .email: return "envelope.fill"; case .rutiny: return "arrow.triangle.2.circlepath"; case .ucty: return "creditcard.fill"; case .doplnek: return Doplnek.znak; case .nastaveni: return "gearshape.fill" } }
    var kratce: String { switch self { case .prace: return "Práce"; case .oblasti: return "Galerie"; case .vysledky: return "Výsledky"; case .ucty: return "Účty"; case .doplnek: return Doplnek.kratce; default: return nazev } }
    @MainActor func hodnota(_ v: Velin) -> String? {
        switch self {
        case .prace: let n = v.ukoly.filter { !$0.hotovy }.count; return n > 0 ? Cesky.pocet(n, "úkol", "úkoly", "úkolů") : v.nacteno ? "nic rozdělaného" : nil
        case .oblasti: let n = v.oblasti.data?.reduce(0) { $0 + $1.neprectene } ?? 0; return n > 0 ? Cesky.pocet(n, "nová", "nové", "nových") : nil
        case .souhrn: return SouhrnDne.podleHodiny(v.ted()) == "rano" ? "co dnes čeká" : "jak to dopadlo"
        case .vysledky: return v.vysledky.kdy.map { v.ted().timeIntervalSince($0) < 86400 } == true ? v.vysledky.data.map { Cesky.pocet($0.videa.count, "video", "videa", "videí") + " za týden" } : nil
        case .email: return v.emaily.data.map { $0.isEmpty ? "nic nečeká" : "\(Cesky.pocet($0.count, "čeká", "čekají", "čeká"))" }
        case .rutiny: return v.rutiny.data.map { r in let z = r.filter { $0.stav == .chyba || $0.stav == .pozor }.count; return z > 0 ? Cesky.pocet(z, "problém", "problémy", "problémů") : Cesky.pocet(r.count, "rutina", "rutiny", "rutin") }
        case .ucty: return v.ucty.data?.compactMap(\.platba).filter { $0 >= Cas.kalendar.startOfDay(for: v.ted()) }.min().map { "platba " + Cas.datum($0) }
        case .doplnek: return Doplnek.hodnota()
        case .nastaveni: return nil
        }
    }
    @MainActor @ViewBuilder var obrazovka: some View { switch self { case .prace: PraceView(); case .oblasti: OblastiView(); case .souhrn: SouhrnView(); case .vysledky: VysledkyView(); case .email: EmailView(); case .rutiny: RutinyView(); case .ucty: UctyView(); case .doplnek: Doplnek.obrazovka(); case .nastaveni: NastaveniView() } }
}

struct VicView: View {
    @EnvironmentObject var v: Velin
    @EnvironmentObject var cesty: Cesty
    @Namespace private var prostor
    @Environment(\.dynamicTypeSize) private var pismo
    var body: some View {
        NavigationStack(path: $cesty.vic) {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 11), count: pismo.isAccessibilitySize ? 1 : 2), spacing: 11) {
                    ForEach(Vic.vse(v)) { x in
                        NavigationLink(value: x) { dlazdice(x).rozvin("vic:" + x.rawValue, 24) }.buttonStyle(Stisk())
                            .contextMenu {
                                if naDnes(x) { Label("Už je na Dnes", systemImage: "checkmark") }
                                else { Button { v.pridejNaDnes("vic:" + x.rawValue); v.hlaska = "\(x.kratce) je na Dnes." } label: { Label("Přidat na Dnes", systemImage: "plus.square.on.square") } }
                            }
                    }
                }.padding(.horizontal, 16).padding(.top, 8)
                Label("Podrž dlaždici a přidej ji na Dnes", systemImage: "hand.tap").font(.footnote.weight(.medium)).foregroundStyle(Barva.slabsi).padding(.horizontal, 16).padding(.vertical, 12).sklo(18).padding(.vertical, 14)
            }
            .background(Pozadi()).navigationTitle("Víc").navigationBarTitleDisplayMode(.large)
            .cile()
        }
        .environment(\.prostor, prostor).sensoryFeedback(.impact(weight: .light), trigger: cesty.vic.count)
        .onAppear(perform: cil).onChange(of: v.cil) { cil() }
        .task { await v.obnovRutiny(); await v.obnovUcty(); await v.obnovEmaily(); if v.umi.contains("vysledky") { await v.obnovVysledky() } }
        .onChange(of: v.vicNahoru) { cesty.vic = NavigationPath() }
    }
    private func cil() {
        switch v.cil { case .ukol?: cesty.vic = NavigationPath([Vic.prace]); case .vystup?: cesty.vic = NavigationPath([Vic.oblasti]); case .souhrn(let k)?: v.souhrnKdy = k; cesty.vic = NavigationPath([Vic.souhrn]); v.cil = nil; default: break }
    }
    private func naDnes(_ x: Vic) -> Bool { v.dnes.rozlozeni?.dily.contains { $0.id == "vic:" + x.rawValue } ?? false }
    private func dlazdice(_ x: Vic) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Ikona(znak: x.znak, barva: Barva.veci(x.rawValue), strana: 46)
            VStack(alignment: .leading, spacing: 2) { Text(x.nazev).font(.body.weight(.semibold)).foregroundStyle(Barva.text); Text(x.hodnota(v) ?? " ").font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(1) }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).sklo(nadech: Barva.veci(x.rawValue)).contentShape(Rectangle()).accessibilityElement(children: .ignore).accessibilityLabel(x.nazev).accessibilityValue(x.hodnota(v) ?? "").accessibilityAddTraits(.isButton)
    }
}
