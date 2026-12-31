import SwiftUI

struct Mozaika: Layout {
    var sloupcu = 5, mezera: CGFloat = 9
    struct Sirka: LayoutValueKey { static let defaultValue = Velikost.mala }
    func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize {
        let w = p.width.flatMap { $0.isFinite ? $0 : nil } ?? 360
        return CGSize(width: w, height: mista(w, s).map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews s: Subviews, cache: inout ()) {
        for (x, r) in zip(s, mista(b.width, s)) { x.place(at: CGPoint(x: b.minX + r.minX, y: b.minY + r.minY), proposal: ProposedViewSize(r.size)) }
    }
    private func mista(_ w: CGFloat, _ s: Subviews) -> [CGRect] {
        let n = max(1, sloupcu), pole = (w - CGFloat(n - 1) * mezera) / CGFloat(n), sirky = s.map { $0[Sirka.self].sloupcu(z: n) }
        var r = Array(repeating: CGRect.zero, count: s.count), y: CGFloat = 0
        for radek in Rozlozeni.radky(sirky, sloupcu: n) {
            let sirka = { (i: Int) in CGFloat(sirky[i]) * pole + CGFloat(sirky[i] - 1) * mezera }
            let h = radek.map { s[$0].sizeThatFits(ProposedViewSize(width: sirka($0), height: nil)).height }.max() ?? 0
            var x: CGFloat = 0
            for i in radek { r[i] = CGRect(x: x, y: y, width: sirka(i), height: h); x += sirka(i) + mezera }
            if h > 0 { y += h + mezera }
        }
        return r
    }
}

struct Pozadi: View {
    static let dole = Color(red: 0.973, green: 0.941, blue: 0.929)
    @Environment(\.vec) private var vec
    @Environment(\.bezPozadi) private var bez
    var body: some View { if bez { Color.clear } else { plne } }
    private var plne: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                LinearGradient(stops: [.init(color: Color(red: 0.95, green: 0.955, blue: 0.975), location: 0), .init(color: Color(red: 0.955, green: 0.957, blue: 0.972), location: 0.55), .init(color: Self.dole, location: 1)], startPoint: .top, endPoint: .bottom)
                if let vec {
                    LinearGradient(stops: [.init(color: vec.barva.opacity(0.24), location: 0), .init(color: vec.barva.opacity(0.11), location: 0.22), .init(color: vec.barva.opacity(0), location: 0.5)], startPoint: .top, endPoint: .bottom)
                    znak(vec, w).position(x: w * 0.66, y: h * 0.57)
                } else {
                    RadialGradient(colors: [Color(red: 0.80, green: 0.86, blue: 1), .clear], center: UnitPoint(x: 0.05, y: 0), startRadius: 0, endRadius: max(w * 0.95, h * 0.36))
                    RadialGradient(colors: [Color(red: 0.90, green: 0.835, blue: 1), .clear], center: UnitPoint(x: 1, y: 0.08), startRadius: 0, endRadius: max(w * 0.9, h * 0.34))
                }
            }
        }.clipped().ignoresSafeArea().accessibilityHidden(true)
    }
    @ViewBuilder private func znak(_ v: Vec, _ w: CGFloat) -> some View {
        if let l = v.logo.flatMap(Loga.obrazek) { Image(uiImage: l).resizable().interpolation(.high).scaledToFit().frame(width: w * 0.95).opacity(0.075) }
        else { Image(systemName: v.znak).resizable().scaledToFit().fontWeight(.semibold).foregroundStyle(v.barva).frame(width: w * 0.72).opacity(0.065) }
    }
}
struct Sklo: ViewModifier {
    var roh: CGFloat = 24
    var nadech: Color?
    func body(content: Content) -> some View {
        let t = RoundedRectangle(cornerRadius: roh, style: .continuous)
        content.background { t.fill(LinearGradient(colors: [.white.opacity(0.94), .white.opacity(0.78)], startPoint: .top, endPoint: .bottom)).overlay { if let nadech { t.fill(LinearGradient(colors: [nadech.opacity(0), nadech.opacity(0.15)], startPoint: UnitPoint(x: 0.5, y: 0.3), endPoint: .bottom)) } }.overlay { t.strokeBorder(.white, lineWidth: 1) }.shadow(color: Color(red: 0.16, green: 0.2, blue: 0.4).opacity(0.08), radius: 9, y: 4) }
    }
}
extension View { func sklo(_ roh: CGFloat = 24, nadech: Color? = nil) -> some View { modifier(Sklo(roh: roh, nadech: nadech)) } }

struct Stisk: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.96 : 1).animation(.snappy(duration: 0.18), value: c.isPressed) } }

extension Barva {
    private static func b(_ v: UInt32) -> Color { Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }
    static let modra = b(0x2f6bff), zelena = b(0x1b8a4c), oranzova = b(0xc96a00), fialova = b(0x7a45e6), tyrkys = b(0x0b7f92), ruzova = b(0xcf2f77), seda = b(0x5b6478)
    static func veci(_ id: String) -> Color {
        jmenem(Soukrome.barvy[id] ?? ["prace": "fialova", "oblasti": "ruzova", "souhrn": "oranzova", "vysledky": "modra", "rutiny": "zelena", "ucty": "zelena", "email": "oranzova", "kredity": "oranzova", "kalendar": "tyrkys", "nastaveni": "seda", "vyuziti": "seda"][id] ?? "modra")
    }
    static func jmenem(_ b: String) -> Color {
        ["fialova": fialova, "ruzova": ruzova, "zelena": zelena, "oranzova": oranzova, "tyrkys": tyrkys, "seda": seda][b] ?? modra
    }
}
