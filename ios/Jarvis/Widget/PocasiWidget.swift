import SwiftUI
import WidgetKit

struct PocasiWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "JarvisPocasi", provider: PocasiPoskytovatel()) { PocasiPohled(z: $0) }
            .configurationDisplayName("Počasí")
            .description("Obloha podle skutečného počasí, teplota a předpověď.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
            .containerBackgroundRemovable(false)
    }
}

struct PocasiZaznam: TimelineEntry { let date: Date; var mesto: String?, p: Pocasi?, chyba = false }

private struct PocasiPohled: View {
    let z: PocasiZaznam
    @Environment(\.widgetFamily) private var velikost
    @Environment(\.widgetRenderingMode) private var rezim
    private var platne: Pocasi? { z.p.flatMap { $0.stav(z.date) == .prosle ? nil : $0 } }
    var body: some View {
        Group {
            switch velikost {
            case .accessoryCircular: ZStack { AccessoryWidgetBackground(); PocasiKulate(p: z.p, ted: z.date) }
            case .accessoryRectangular: PocasiObdelnik(mesto: z.mesto, p: z.p, ted: z.date)
            case .systemSmall: PocasiKresba(velikost: .maly, mesto: z.mesto, p: z.p, ted: z.date, chyba: z.chyba)
            case .systemLarge: PocasiKresba(velikost: .velky, mesto: z.mesto, p: z.p, ted: z.date, chyba: z.chyba)
            default: PocasiKresba(velikost: .stredni, mesto: z.mesto, p: z.p, ted: z.date, chyba: z.chyba)
            }
        }
        .animation(.easeInOut(duration: 1.5), value: platne?.v(z.date).stupne)
        .widgetURL(URL(string: "jarvis://vec/pocasi"))
        .containerBackground(for: .widget) {
            if rezim == .fullColor, velikost != .accessoryCircular, velikost != .accessoryRectangular { PocasiPozadi(p: platne, ted: z.date).animation(.easeInOut(duration: 1.5), value: platne?.v(z.date).kod) } else { Color.clear }
        }
    }
}

struct PocasiPoskytovatel: TimelineProvider {
    func placeholder(in context: Context) -> PocasiZaznam { PocasiZaznam(date: Date(), mesto: "Počasí") }
    func getSnapshot(in context: Context, completion: @escaping (PocasiZaznam) -> Void) { Task { let z = await Self.nacti(); completion(z) } }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PocasiZaznam>) -> Void) {
        Task {
            let z = await Self.nacti()
            var rada = [z]
            if let p = z.p { rada += p.dalsi(z.date, 5).map { PocasiZaznam(date: $0.kdy, mesto: z.mesto, p: p) } }
            completion(Timeline(entries: rada, policy: .after(z.date.addingTimeInterval(z.chyba ? 15 * 60 : 60 * 60))))
        }
    }
    private static func nacti() async -> PocasiZaznam {
        let d = UserDefaults.standard, ted = Date()
        if let t = Klicenka.nacti("pocasi") { d.set(Data(t.utf8), forKey: "mesto") }
        guard let m = d.data(forKey: "mesto").flatMap({ try? JSONDecoder().decode(Mesto.self, from: $0) }), let u = m.predpoved else { return PocasiZaznam(date: ted) }
        let stare = d.string(forKey: "odkaz") == u.absoluteString ? d.data(forKey: "data").flatMap(Pocasi.init) : nil
        if let stare, (0..<900).contains(ted.timeIntervalSince(stare.kdy)) { return PocasiZaznam(date: ted, mesto: m.name, p: stare) }
        let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 12
        if let (data, o) = try? await URLSession(configuration: c).data(from: u), (o as? HTTPURLResponse)?.statusCode == 200, let p = Pocasi(data) {
            d.set(data, forKey: "data"); d.set(u.absoluteString, forKey: "odkaz")
            return PocasiZaznam(date: ted, mesto: m.name, p: p)
        }
        return PocasiZaznam(date: ted, mesto: m.name, p: stare, chyba: true)
    }
}
