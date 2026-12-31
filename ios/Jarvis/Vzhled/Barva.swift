import SwiftUI
import UIKit

enum Barva {
    private static func dve(_ s: UInt32, _ t: UInt32) -> Color {
        func c(_ v: UInt32) -> UIColor { UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1) }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? c(t) : c(s) })
    }
    static let pozadi = dve(0xf4f2f7, 0x000000)
    static let plocha = dve(0xffffff, 0x1b1c20)
    static let plocha2 = dve(0xeceaf3, 0x2b2933)
    static let text = dve(0x17141f, 0xfbfbfc)
    static let cerna = Color(red: 0.09, green: 0.08, blue: 0.12)
    static let hlavni = dve(0x17141f, 0xfbfbfc)
    static let slabsi = dve(0x625e70, 0xa9a5b8)
    static let okraj = dve(0xe2dfea, 0x35323e)
    static let akcent = dve(0x5b41e0, 0xa997ff)
    static let naBarve = dve(0xffffff, 0x101114)
    static let ok = dve(0x3d384b, 0xd8d4e4)
    static let pozor = dve(0x9a5600, 0xffb547)
    static let chyba = dve(0xcb3227, 0xff7a6e)
    static func kalendare(_ d: DruhKalendare) -> Color { switch d { case .ugc: return kUgc; case .hokej: return kHokej; case .osobni: return kOsobni } }
    private static let kUgc = dve(0x7038e0, 0xb79bff), kHokej = dve(0x00758a, 0x45cbdf), kOsobni = dve(0xbd2f79, 0xff85bd)
    static let nevim = dve(0x625e70, 0xa9a5b8)

    static let pozorPlna = dve(0xd97706, 0xffb547)
    static func plna(_ s: StavKarty) -> Color { s == .pozor ? pozorPlna : stavu(s) }

    static func stavu(_ s: StavKarty) -> Color { switch s { case .ok: return ok; case .pozor: return pozor; case .chyba: return chyba; case .nevim: return nevim } }
    static func hex(_ t: String?) -> Color? {
        guard let t, let v = UInt32(t.replacingOccurrences(of: "#", with: ""), radix: 16), t.count >= 6 else { return nil }
        return Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }
}

extension StavKarty {
    var znak: String { switch self { case .ok: return "checkmark.circle.fill"; case .pozor: return "exclamationmark.triangle.fill"; case .chyba: return "xmark.octagon.fill"; case .nevim: return "questionmark.circle.fill" } }
}
