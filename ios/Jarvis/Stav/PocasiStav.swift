import SwiftUI
import WidgetKit

@MainActor
final class PocasiStav: ObservableObject {
    static let spolecny = PocasiStav()
    @Published private(set) var mesto: Mesto?
    @Published private(set) var data: Pocasi?
    @Published private(set) var chyba = false
    private var zkuseno = Date.distantPast, bezi = false
    private static let sezeni: URLSession = { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 12; return URLSession(configuration: c) }()
    private init() {
        mesto = UserDefaults.standard.data(forKey: "pocasiMesto").flatMap { try? JSONDecoder().decode(Mesto.self, from: $0) }
        data = mesto == nil ? nil : UserDefaults.standard.data(forKey: "pocasiData").flatMap(Pocasi.init)
        doWidgetu()
    }
    func vyber(_ m: Mesto) {
        guard m != mesto else { return }
        mesto = m; data = nil; chyba = false; zkuseno = .distantPast
        UserDefaults.standard.set(try? JSONEncoder().encode(m), forKey: "pocasiMesto"); UserDefaults.standard.removeObject(forKey: "pocasiData")
        doWidgetu(); Task { await obnov() }
    }
    private func doWidgetu() {
        guard Uloziste.zapnuto, let m = mesto, let d = try? JSONEncoder().encode(m) else { return }
        let t = String(decoding: d, as: UTF8.self)
        if Klicenka.nacti("pocasi") != t { Klicenka.uloz(t, "pocasi"); WidgetCenter.shared.reloadTimelines(ofKind: "JarvisPocasi") }
    }
    func obnov() async {
        guard let m = mesto, let u = m.predpoved, !bezi, Date().timeIntervalSince(zkuseno) > (chyba ? 120 : 1200) else { return }
        bezi = true; zkuseno = Date(); defer { bezi = false }
        let d = try? await Self.stahni(u), p = d.flatMap(Pocasi.init)
        guard m == mesto else { zkuseno = .distantPast; bezi = false; await obnov(); return }
        chyba = p == nil
        if let p { data = p; UserDefaults.standard.set(d, forKey: "pocasiData") }
    }
    static func hledej(_ t: String) async throws -> [Mesto] {
        guard let u = Mesto.hledani(t), let m = Mesto.cti(try await stahni(u)) else { throw URLError(.cannotParseResponse) }
        return m
    }
    private static func stahni(_ u: URL) async throws -> Data {
        let (d, o) = try await sezeni.data(from: u)
        guard (o as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return d
    }
}
