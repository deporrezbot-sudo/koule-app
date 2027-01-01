import Foundation

enum Doba: String {
    case den, vecer, noc
    var tmava: Bool { self != .den }

    enum Volba: String, CaseIterable, Identifiable {
        case sam, svetly, tmavy
        var id: String { rawValue }
        var nazev: String { switch self { case .sam: return "Sám"; case .svetly: return "Světlý"; case .tmavy: return "Tmavý" } }
    }
    private static let hranice = [6, 18, 22]
    static func podle(_ ted: Date, _ v: Volba) -> Doba {
        let h = Cas.kalendar.component(.hour, from: ted), d: Doba = h >= 22 || h < 6 ? .noc : h >= 18 ? .vecer : .den
        switch v { case .sam: return d; case .svetly: return .den; case .tmavy: return d == .den ? .vecer : d }
    }
    static func dalsi(_ ted: Date) -> Date {
        hranice.compactMap { Cas.kalendar.nextDate(after: ted, matching: DateComponents(hour: $0, minute: 0), matchingPolicy: .nextTime) }.min() ?? ted.addingTimeInterval(3600)
    }
}
