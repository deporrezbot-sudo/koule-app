import SwiftUI

final class Sila { var ted: Float = 0 }

struct Emko: View {
    enum Pohyb: Equatable {
        case stoji, klid, vlni, dycha, hori
        var slovo: String { switch self { case .stoji: return "stojí"; case .klid: return "v klidu"; case .vlni: return "poslouchá"; case .dycha: return "pracuje"; case .hori: return "něco hoří" } }
    }
    var velikost: CGFloat = 24
    var pohyb: Pohyb = .klid
    var sila: Sila?
    var zari = false
    @ObservedObject private var denni = Denni.spolecne
    @ObservedObject private var d = Dychani.spolecne
    @Environment(\.accessibilityReduceMotion) private var bezPohybu
    private static let logo = Bundle.main.path(forResource: "m", ofType: "webp").flatMap(UIImage.init(contentsOfFile:))
    private var tma: Bool { denni.doba.tmava }
    private static let cervena = Color(red: 1, green: 0.15, blue: 0.15)
    private var barva: Color { tma ? Self.cervena : Color(red: 0.29, green: 0.133, blue: 0.831) }
    private var ohen: Color { tma ? Color(red: 0.91, green: 0.36, blue: 0.13) : Color(red: 0.827, green: 0.13, blue: 0.106) }
    private var druha: Color { tma ? Color(red: 1, green: 0.55, blue: 0.52) : Color(red: 1, green: 0.54, blue: 0.42) }

    var body: some View {
        kruh
            .background {
                if (zari && pohyb != .stoji) || pohyb == .vlni {
                    svetlo
                    if pohyb == .dycha { Oblouk(barva: UIColor(druha), tloustka: max(1.5, velikost / 28), stoji: bezPohybu || d.usporny || d.video).frame(width: velikost * 1.15, height: velikost * 1.15) }
                    if pohyb == .vlni { Vlny(velikost: velikost, sila: sila, stoji: bezPohybu || d.usporny, barva: barva, druha: druha) }
                }
            }
            .animation(bezPohybu ? nil : .easeInOut(duration: 0.3), value: pohyb)
            .frame(width: velikost, height: velikost).accessibilityHidden(true)
    }
    private var kruh: some View {
        ZStack {
            if pohyb == .hori { Circle().fill(ohen) }
            else { Circle().fill(LinearGradient(colors: [Color(red: 0.17, green: 0.18, blue: 0.2), Color(red: 8/255, green: 9/255, blue: 10/255)], startPoint: .topLeading, endPoint: .center)) }
            if let o = Self.logo { Image(uiImage: o).resizable().interpolation(.high).scaledToFit().padding(velikost * 0.15) }
            else { Image(systemName: "waveform").font(.system(size: velikost * 0.42, weight: .bold)).foregroundStyle(Color(red: 246/255, green: 242/255, blue: 233/255)) }
        }
        .overlay {
            if zari, pohyb == .stoji { Circle().strokeBorder(Color(white: 0.55), lineWidth: max(1, velikost / 34)) }
            else if tma, zari, pohyb != .hori { Circle().strokeBorder(Self.cervena, lineWidth: max(1, velikost / 34)) }
            else { Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.65), .white.opacity(0.08), .white.opacity(0.28)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: max(0.7, velikost / 48)) }
        }
        .overlay(alignment: .bottom) {
            if pohyb == .hori, velikost >= 40 {
                HStack(spacing: 2) { Image(systemName: "exclamationmark"); Text("Hoří") }.font(.system(size: max(11, velikost * 0.15), weight: .bold)).foregroundStyle(Color(red: 0.16, green: 0.06, blue: 0.02))
                    .padding(.horizontal, 6).padding(.vertical, 1).background(Color(red: 1, green: 0.79, blue: 0.62), in: Capsule()).fixedSize().offset(y: velikost * 0.1)
            }
        }
    }
    private var svetlo: some View {
        let c = UIColor(pohyb == .hori ? ohen : barva)
        return DychajiciZare(barvy: [(c, 0.6), (c.withAlphaComponent(0.35), 0.76), (c.withAlphaComponent(0), 1)], pohyb: pohyb, sila: sila, mira: 1.3, stoji: d.usporny || (d.video && pohyb != .vlni))
            .frame(width: velikost * 1.52, height: velikost * 1.52).opacity(tma ? 0.85 : 0.55).allowsHitTesting(false)
    }

    private struct Oblouk: UIViewRepresentable {
        let barva: UIColor, tloustka: CGFloat, stoji: Bool
        func makeUIView(context: Context) -> Kolo { Kolo() }
        func updateUIView(_ v: Kolo, context: Context) { v.nastav(barva, tloustka, stoji) }
        final class Kolo: UIView {
            private let o = CAShapeLayer()
            private var stoji = true
            override init(frame: CGRect) {
                super.init(frame: frame); isUserInteractionEnabled = false; isAccessibilityElement = false
                o.fillColor = nil; o.lineCap = .round; layer.addSublayer(o)
            }
            required init?(coder: NSCoder) { nil }
            func nastav(_ b: UIColor, _ t: CGFloat, _ s: Bool) {
                CATransaction.begin(); CATransaction.setDisableActions(true); o.strokeColor = b.cgColor; o.lineWidth = t; CATransaction.commit()
                if s != stoji { stoji = s; roztoc() }
            }
            override func layoutSubviews() {
                super.layoutSubviews()
                CATransaction.begin(); CATransaction.setDisableActions(true)
                o.bounds = bounds; o.position = CGPoint(x: bounds.midX, y: bounds.midY)
                o.path = UIBezierPath(arcCenter: CGPoint(x: bounds.midX, y: bounds.midY), radius: bounds.width / 2 - o.lineWidth / 2, startAngle: -.pi / 2, endAngle: 0, clockwise: true).cgPath
                CATransaction.commit()
            }
            override func didMoveToWindow() { super.didMoveToWindow(); roztoc() }
            private func roztoc() {
                o.removeAllAnimations()
                guard !stoji, window != nil else { return }
                let a = CABasicAnimation(keyPath: "transform.rotation.z"), ted = o.convertTime(CACurrentMediaTime(), from: nil)
                a.fromValue = 0; a.toValue = 2 * Double.pi; a.duration = 3; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
                a.beginTime = ted - ted.truncatingRemainder(dividingBy: 3); a.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
                o.add(a, forKey: "tocit")
            }
        }
    }

    private struct Vlny: View {
        let velikost: CGFloat, sila: Sila?, stoji: Bool, barva: Color, druha: Color
        @State private var hladka = Hladka()
        private final class Hladka { var v = 0.0 }
        var body: some View {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: stoji)) { t in
                let c = t.date.timeIntervalSinceReferenceDate, s = zmer()
                Canvas { g, r in
                    let m = CGPoint(x: r.width / 2, y: r.height / 2), v = Double(velikost)
                    g.stroke(cara(m, v * (0.56 + 0.05 * s), v * (0.008 + 0.085 * s), c, 0), with: .color(barva), lineWidth: max(1.5, velikost / 34))
                    g.stroke(cara(m, v * (0.61 + 0.1 * s), v * (0.008 + 0.095 * s), c, 2), with: .color(druha.opacity(0.8)), lineWidth: max(1, velikost / 70))
                }.frame(width: velikost * 1.9, height: velikost * 1.9)
            }.allowsHitTesting(false)
        }
        private func cara(_ m: CGPoint, _ r: Double, _ a: Double, _ c: Double, _ f: Double) -> Path {
            Path { p in
                for i in 0...72 {
                    let u = Double(i) / 72 * 2 * .pi
                    let q = r + a * (0.5 * sin(3 * u + 2.5 * c + f) + 0.35 * sin(5 * u - 3.8 * c + 2 * f) + 0.3 * sin(8 * u + 5 * c + 3 * f))
                    let b = CGPoint(x: m.x + q * cos(u), y: m.y + q * sin(u))
                    if i == 0 { p.move(to: b) } else { p.addLine(to: b) }
                }
                p.closeSubpath()
            }
        }
        private func zmer() -> Double { let c = Double(min(1, max(0, sila?.ted ?? 0))); hladka.v += (c - hladka.v) * (c > hladka.v ? 0.5 : 0.16); return hladka.v }
    }
}

@MainActor
final class Poslech: ObservableObject {
    static let spolecny = Poslech()
    @Published var jede = false { didSet { if jede != oldValue { sila.ted = 0 } } }
    let sila = Sila()
}
struct ZiveM: View {
    let velikost: CGFloat
    @EnvironmentObject var v: Velin
    @ObservedObject private var poslech = Poslech.spolecny
    var body: some View { Emko(velikost: velikost, pohyb: poslech.jede ? .vlni : v.stavM, sila: poslech.sila, zari: true) }
}
extension Velin {
    var staryPrehled: Bool { prehledKdy.map { ted().timeIntervalSince($0) >= 900 } ?? true }
    var stavM: Emko.Pohyb {
        guard spojeno, !zastaveno, !pcSpi else { return .stoji }
        if souhrn.celkem == .chyba { return .hori }
        if staryPrehled { return .stoji }
        return jarvisPracuje ? .dycha : .klid
    }
}
struct Znacka: View {
    var velikost: CGFloat = 24
    var body: some View { Emko(velikost: velikost) }
}
