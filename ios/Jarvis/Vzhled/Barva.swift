import SwiftUI
import UIKit

enum Barva {
    private static func dve(_ s: UInt32, _ t: UInt32) -> Color {
        func c(_ v: UInt32) -> UIColor { UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1) }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? c(t) : c(s) })
    }
    private static func bila(_ s: CGFloat, _ t: CGFloat) -> Color { Color(UIColor { UIColor(white: 1, alpha: $0.userInterfaceStyle == .dark ? t : s) }) }
    static let kartaNahore = karta(0.55, 0x272427), kartaDole = karta(0.36, 0x191719)
    private static func karta(_ den: Double, _ tma: UInt32) -> Color { Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: Double(tma >> 16 & 255) / 255, green: Double(tma >> 8 & 255) / 255, blue: Double(tma & 255) / 255, alpha: 1) : UIColor(white: 1, alpha: den) }) }
    static let kartaOkraj = bila(0.34, 0.09)
    static let pruh = karta(0.5, 0x252225)
    static let dlazdice = karta(0.56, 0x272427)
    static func listu(_ tma: Bool) -> [Color] {
        tma ? [Color(red: 0.12, green: 0.10, blue: 0.12), Color(red: 0.03, green: 0.025, blue: 0.03)] : [Color(red: 0.73, green: 0.79, blue: 1), Color(red: 0.83, green: 0.75, blue: 0.97), Color(red: 0.96, green: 0.78, blue: 0.79)]
    }
    static let bublina = dve(0x2b1858, 0x2f2a2f)
    static let kolecko = dve(0x3c17b4, 0xf7f5f6)
    static let pozadi = dve(0xbda4f4, 0x0a080a)
    static let plocha = dve(0xe9dcff, 0x1b181b)
    static let plocha2 = dve(0xd9c8fa, 0x2f2a2f)
    static let text = dve(0x1a1030, 0xf7f5f6)
    static let cerna = Color(red: 0.09, green: 0.08, blue: 0.12)
    static let hlavni = dve(0x24124e, 0xf7f5f6)
    static let slabsi = dve(0x382b54, 0xbcb5b9)
    static let hrana = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.17) : .clear })
    static let okraj = dve(0xbfa9ea, 0x353035)
    static let akcent = dve(0x3c17b4, 0xf7f5f6)
    static let naBarve = dve(0xffffff, 0x141013)
    static let ok = dve(0x33284c, 0xd9d4d7)
    static let pozor = dve(0x572900, 0xffbe5c)
    static let chyba = dve(0x7d0b0b, 0xffa07a)
    static func kalendare(_ d: DruhKalendare) -> Color { switch d { case .ugc: return kUgc; case .hokej: return kHokej; case .osobni: return kOsobni } }
    private static let kUgc = dve(0x4418a4, 0xcbb8ff), kHokej = dve(0x004454, 0x5cd6e8), kOsobni = dve(0x76104a, 0xffa3cd)
    static let prubeh = dve(0x3c17b4, 0xff3b36)
    static let prepinac = dve(0x4a22d4, 0xd81f1f)
    static let nevim = dve(0x382b54, 0xbcb5b9)

    static let pozorPlna = dve(0xa85400, 0xffbe5c)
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
