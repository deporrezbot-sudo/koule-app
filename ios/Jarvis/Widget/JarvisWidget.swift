import SwiftUI
import WidgetKit

@main
struct JarvisWidgety: WidgetBundle {
    var body: some Widget { NaPlochu(); PocasiWidget(); NaZamek(); PrubehWidget() }
}

struct Zaznam: TimelineEntry {
    let date: Date
    var stav: StavWidgetu?
    var prihlasen = true
}

struct Poskytovatel: TimelineProvider {
    func placeholder(in context: Context) -> Zaznam { Zaznam(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (Zaznam) -> Void) {
        completion(Zaznam(date: Date(), stav: Klicenka.nacti("token") == nil ? nil : Klicenka.stavWidgetu()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Zaznam>) -> Void) {
        Task { @MainActor in
            let z = await Self.nacti()
            var radek = [z]
            if let s = z.stav, !s.prosly(z.date) { radek.append(Zaznam(date: s.kdy.addingTimeInterval(StavWidgetu.plati), stav: s)) }
            let zmena = Doba.dalsi(z.date)
            var vecer = radek.last { $0.date <= zmena } ?? z
            vecer = Zaznam(date: zmena, stav: vecer.stav, prihlasen: vecer.prihlasen)
            radek = (radek.filter { $0.date != zmena } + [vecer]).sorted { $0.date < $1.date }
            completion(Timeline(entries: radek, policy: .after(z.date.addingTimeInterval(20 * 60))))
        }
    }

    @MainActor private static func nacti() async -> Zaznam {
        let odhlasen = Zaznam(date: Date(), prihlasen: false)
        if Klicenka.nejdeCist { return Zaznam(date: Date()) }
        guard let a = Klicenka.nacti("adresa").flatMap(Odkaz.adresaVTailnetu), let token = Klicenka.nacti("token") else { return odhlasen }
        let stary = Klicenka.stavWidgetu()
        if let stary, stary.cerstvy(Date()) { return Zaznam(date: Date(), stav: stary) }
        let s = ServerSpojeni(adresa: a, token: token)
        do {
            async let zdravi = try? s.volej("GET", "api/velin/zdravi", nil)
            let prehled = try await s.volej("GET", "api/prehled", nil)
            let z = await zdravi, ted = Date()
            guard Klicenka.nacti("token") == token else { return odhlasen }
            guard let novy = StavWidgetu(prehled: J(data: prehled), zdravi: z.map { J(data: $0) }, ted: ted) else { return Zaznam(date: ted, stav: stary) }
            Klicenka.ulozWidget(novy)
            return Zaznam(date: ted, stav: novy)
        } catch Chyba.odhlaseno {
            if Klicenka.nacti("token") == token { Klicenka.smazWidget() }
            return odhlasen
        } catch { return Zaznam(date: Date(), stav: Klicenka.nacti("token") == token ? stary : nil) }
    }
}

struct NaPlochu: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "JarvisPlocha", provider: Poskytovatel()) { PlochaPohled(z: $0) }
            .configurationDisplayName("Co na tebe čeká")
            .description("Otázky, videa ke schválení, žádosti o kredity a jestli všechno jede.")
            .supportedFamilies([.systemSmall, .systemMedium])
            .containerBackgroundRemovable(false)
    }
}
struct NaZamek: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "JarvisZamek", provider: Poskytovatel()) { ZamekPohled(z: $0) }
            .configurationDisplayName("Co na tebe čeká")
            .description("Jen počty a stav, žádné texty.")
            .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}

private struct PlochaPohled: View {
    let z: Zaznam
    @Environment(\.widgetFamily) private var velikost
    @Environment(\.widgetRenderingMode) private var rezim
    private var doba: Doba { Klicenka.doba(z.date) }
    var body: some View {
        Group {
            let u = CekaUdaj(z.stav, prihlasen: z.prihlasen, z.date)
            CekaKresba(u: u, siroky: velikost == .systemMedium, plne: rezim == .fullColor, mikrofon: velikost == .systemMedium).animation(.snappy(duration: 0.8), value: u.n)
        }
        .environment(\.colorScheme, doba.tmava ? .dark : .light)
        .widgetURL(z.stav?.cil(z.date) ?? StavWidgetu.dnes)
        .containerBackground(for: .widget) { CekaPozadi(podoba: CekaUdaj(z.stav, prihlasen: z.prihlasen, z.date).podoba).environment(\.colorScheme, doba.tmava ? .dark : .light) }
    }
}
private struct ZamekPohled: View {
    let z: Zaznam
    @Environment(\.widgetFamily) private var velikost
    var body: some View {
        Group {
            if velikost == .accessoryCircular { ZStack { AccessoryWidgetBackground(); WidgetKulaty(stav: z.stav, ted: z.date) } }
            else { WidgetObdelnik(stav: z.stav, prihlasen: z.prihlasen, ted: z.date) }
        }
        .widgetURL(z.stav?.cil(z.date) ?? StavWidgetu.dnes)
        .containerBackground(for: .widget) { Color.clear }
    }
}
