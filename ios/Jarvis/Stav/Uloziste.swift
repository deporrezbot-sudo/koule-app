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
    static func smazVse() {
        for f in (try? FileManager.default.contentsOfDirectory(at: slozka, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) }
        let t = FileManager.default.temporaryDirectory
        for f in (try? FileManager.default.contentsOfDirectory(at: t, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) }
    }
    static func uklid() {
        for f in (try? FileManager.default.contentsOfDirectory(at: slozka, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] where f.lastPathComponent.hasPrefix("vystup-") {
            if let d = try? f.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, d < Date().addingTimeInterval(-3 * 86400) { try? FileManager.default.removeItem(at: f) }
        }
    }
}
