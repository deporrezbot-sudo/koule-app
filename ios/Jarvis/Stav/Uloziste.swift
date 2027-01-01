import Foundation

enum Uloziste {
    static var zapnuto = true
    private static let slozka: URL = {
        var u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("obsah", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete])
        var v = URLResourceValues(); v.isExcludedFromBackup = true
        try? u.setResourceValues(v)
        return u
    }()
    private static func soubor(_ klic: String) -> URL {
        slozka.appendingPathComponent(Data(klic.utf8).base64EncodedString().replacingOccurrences(of: "/", with: "_").suffix(180) + ".json")
    }
    static func uloz(_ klic: String, _ d: Data) {
        guard zapnuto else { return }
        try? d.write(to: soubor(klic), options: [.atomic, .completeFileProtection])
    }
    static func nacti(_ klic: String) -> (data: Data, kdy: Date)? {
        guard zapnuto, let d = try? Data(contentsOf: soubor(klic)) else { return nil }
        let k = (try? FileManager.default.attributesOfItem(atPath: soubor(klic).path)[.modificationDate]) as? Date
        return (d, k ?? .distantPast)
    }
    static func misto(_ v: Vystup) -> URL { slozka.appendingPathComponent("vystup-" + v.id.filter { $0.isLetter || $0.isNumber || $0 == "-" } + "." + v.pripona) }
    static func misto(_ p: PrilohaZpravy) -> URL { slozka.appendingPathComponent("vystup-priloha-" + p.id.filter { $0.isLetter || $0.isNumber || $0 == "-" } + "." + p.pripona) }
    static func lehke(_ v: Vystup) -> URL { slozka.appendingPathComponent("vystup-lehky-" + v.id.filter { $0.isLetter || $0.isNumber || $0 == "-" } + ".mp4") }
    static func jeLehke(_ u: URL) -> Bool { u.lastPathComponent.hasPrefix("vystup-lehky-") }
    static func ulozeneVideo(_ v: Vystup) -> URL? { [misto(v), lehke(v)].first { FileManager.default.fileExists(atPath: $0.path) } }
    static func hlasovka(_ id: String) -> URL { slozka.appendingPathComponent("poznamka-\(id).m4a") }
    static func snimek(_ id: String) -> URL { slozka.appendingPathComponent("poznamka-\(id).jpg") }
    static func smazPoznamku(_ id: String) { for u in [hlasovka(id), snimek(id)] { try? FileManager.default.removeItem(at: u) } }
    private static func jeZ(_ u: URL, _ poznamky: Set<String>) -> Bool { u.lastPathComponent.hasPrefix("poznamka-") && poznamky.contains(String(u.deletingPathExtension().lastPathComponent.dropFirst(9))) }
    static func smazVse(nechat: Set<String> = []) {
        for f in (try? FileManager.default.contentsOfDirectory(at: slozka, includingPropertiesForKeys: nil)) ?? [] where !jeZ(f, nechat) { try? FileManager.default.removeItem(at: f) }
        let t = FileManager.default.temporaryDirectory
        for f in (try? FileManager.default.contentsOfDirectory(at: t, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) }
    }
    static func uklid(poznamky: Set<String>) {
        for f in (try? FileManager.default.contentsOfDirectory(at: slozka, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] where f.lastPathComponent.hasPrefix("vystup-") || (f.lastPathComponent.hasPrefix("poznamka-") && !jeZ(f, poznamky)) {
            if let d = try? f.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, d < Date().addingTimeInterval(-3 * 86400) { try? FileManager.default.removeItem(at: f) }
        }
    }
}
