import SwiftUI

final class Sila { var ted: Float = 0 }

struct Emko: View {
    enum Pohyb { case klid, vlni, dycha }
    var velikost: CGFloat = 24
    var pohyb: Pohyb = .klid
    var sila: Sila?
    @Environment(\.accessibilityReduceMotion) private var bezPohybu
    private static let logo = Bundle.main.path(forResource: "m", ofType: "webp").flatMap(UIImage.init(contentsOfFile:))

    var body: some View {
        kruh
            .modifier(Dech(jede: pohyb == .dycha && !bezPohybu))
            .background { if pohyb == .vlni { Vlny(velikost: velikost, sila: sila, stoji: bezPohybu) } else if pohyb == .dycha { zare(0.5).modifier(Dech(jede: !bezPohybu, silne: true)) } }
            .frame(width: velikost, height: velikost).accessibilityHidden(true)
    }
    private var kruh: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(red: 0.17, green: 0.18, blue: 0.2), Color(red: 8/255, green: 9/255, blue: 10/255)], startPoint: .topLeading, endPoint: .center))
            if let o = Self.logo { Image(uiImage: o).resizable().interpolation(.high).scaledToFit().padding(velikost * 0.15) }
            else { Image(systemName: "waveform").font(.system(size: velikost * 0.42, weight: .bold)).foregroundStyle(Color(red: 246/255, green: 242/255, blue: 233/255)) }
        }
        .overlay { Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.65), .white.opacity(0.08), .white.opacity(0.28)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: max(0.7, velikost / 48)) }
    }
    static let barvy = AngularGradient(colors: [Color(red: 0.36, green: 0.25, blue: 0.88), Color(red: 0.72, green: 0.45, blue: 1), Color(red: 1, green: 0.55, blue: 0.42), Color(red: 0.36, green: 0.25, blue: 0.88)], center: .center)
    private func zare(_ kryti: Double) -> some View { Circle().fill(Self.barvy).blur(radius: velikost * 0.14).opacity(kryti).scaleEffect(1.12) }

    private struct Vlny: View {
        let velikost: CGFloat, sila: Sila?, stoji: Bool
        @State private var hladka = Hladka()
        private final class Hladka { var v = 0.0 }
        var body: some View {
            TimelineView(.animation(minimumInterval: 1 / 60, paused: stoji)) { t in
                let c = t.date.timeIntervalSinceReferenceDate, s = zmer()
                ZStack {
                    Circle().fill(Emko.barvy).blur(radius: velikost * 0.16).opacity(0.55 + 0.35 * s).scaleEffect(1.14 + 0.22 * s).rotationEffect(.radians(c * 0.9))
                    ForEach(0..<2, id: \.self) { i in
                        let f = (c / 2.4 + Double(i) / 2).truncatingRemainder(dividingBy: 1)
                        Circle().stroke(Emko.barvy, lineWidth: max(1, velikost / 40)).scaleEffect(1.04 + f * (0.3 + 0.35 * s)).opacity((1 - f) * 0.6)
                    }
                }
            }.allowsHitTesting(false)
        }
        private func zmer() -> Double { let c = Double(min(1, max(0, sila?.ted ?? 0.3))); hladka.v += (c - hladka.v) * (c > hladka.v ? 0.35 : 0.08); return hladka.v }
    }
    private struct Dech: ViewModifier {
        let jede: Bool
        var silne = false
        func body(content: Content) -> some View {
            if jede { content.phaseAnimator([false, true]) { o, p in o.scaleEffect(p ? (silne ? 1.1 : 1.035) : 1).opacity(p || !silne ? 1 : 0.35) } animation: { _ in .easeInOut(duration: 1.7) } } else { content }
        }
    }
}
struct Znacka: View {
    var velikost: CGFloat = 24
    var body: some View { Emko(velikost: velikost) }
}
