import SwiftUI
import UIKit

enum Barva {
    private static func dve(_ s: UInt32, _ t: UInt32) -> Color {
        func c(_ v: UInt32) -> UIColor { UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1) }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? c(t) : c(s) })
    }
    static let pozadi = dve(0xf1f1f4, 0x000000)
    static let plocha = dve(0xffffff, 0x1b1c20)
    static let plocha2 = dve(0xe8e9ee, 0x2b2c32)
    static let list = dve(0xf1f1f4, 0x101114)
    static let text = dve(0x101114, 0xfbfbfc)
    static let slabsi = dve(0x5c5f6b, 0xa3a5b0)
    static let okraj = dve(0xdfe0e5, 0x33343a)
    static let akcent = dve(0x1f5eff, 0x6a9dff)
    static let naBarve = dve(0xffffff, 0x101114)
    static let ok = dve(0x1a773e, 0x43c778)
    static let pozor = dve(0x9a5600, 0xffb547)
    static let chyba = dve(0xc9202c, 0xff6b6b)
    static func kalendare(_ d: DruhKalendare) -> Color { switch d { case .ugc: return kUgc; case .hokej: return kHokej; case .osobni: return kOsobni } }
    private static let kUgc = dve(0x7038e0, 0xb79bff), kHokej = dve(0x00758a, 0x45cbdf), kOsobni = dve(0xbd2f79, 0xff85bd)
    static let nevim = dve(0x5c5f6b, 0xa3a5b0)

    static let pozorPlna = dve(0xd97706, 0xffb547)
    static func plna(_ s: StavKarty) -> Color { s == .pozor ? pozorPlna : stavu(s) }

    static func stavu(_ s: StavKarty) -> Color { switch s { case .ok: return ok; case .pozor: return pozor; case .chyba: return chyba; case .nevim: return nevim } }
    static func svetla(_ t: String?) -> Bool {
        guard let c = hex(t) else { return false }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(c).getRed(&r, green: &g, blue: &b, alpha: &a)
        return 0.299 * r + 0.587 * g + 0.114 * b > 0.5
    }
    static func hex(_ t: String?) -> Color? {
        guard let t, let v = UInt32(t.replacingOccurrences(of: "#", with: ""), radix: 16), t.count >= 6 else { return nil }
        return Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }
}

extension StavKarty {
    var znak: String { switch self { case .ok: return "checkmark.circle.fill"; case .pozor: return "exclamationmark.triangle.fill"; case .chyba: return "xmark.octagon.fill"; case .nevim: return "questionmark.circle.fill" } }
}
