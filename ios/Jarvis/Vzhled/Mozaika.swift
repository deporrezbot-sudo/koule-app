import SwiftUI

struct Mozaika: Layout {
    var sloupcu = 5, mezera: CGFloat = 10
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
    @Environment(\.vec) private var vec
    @Environment(\.bezPozadi) private var bez
    @ObservedObject private var denni = Denni.spolecne
    private var podklad: Color { switch denni.doba { case .den: return Self.b(0xbda4f4); case .vecer: return Self.b(0x0a080a); case .noc: return Self.b(0x070608) } }
    private static func b(_ v: UInt32, _ k: Double = 1) -> Color { Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255).opacity(k) }
    var body: some View { if bez { Color.clear } else { podklad.overlay(alignment: .top) { plne }.clipped().ignoresSafeArea().accessibilityHidden(true) } }
    private var plne: some View {
        let o = UIScreen.main.bounds, w = o.width, h = o.height, tma = denni.doba.tmava
        func zare(_ c: UInt32, _ x: Double, _ y: Double, _ r: Double) -> RadialGradient { RadialGradient(colors: [Self.b(c), Self.b(c, 0)], center: UnitPoint(x: x, y: y), startRadius: 0, endRadius: w * r) }
        return ZStack {
            if let vec {
                LinearGradient(stops: [.init(color: vec.barva.opacity(tma ? 0.2 : 0.24), location: 0), .init(color: vec.barva.opacity(tma ? 0.09 : 0.11), location: 0.22), .init(color: vec.barva.opacity(0), location: 0.5)], startPoint: .top, endPoint: .bottom)
                znak(vec, w).position(x: w * 0.66, y: h * 0.57)
            } else {
                switch denni.doba {
                case .den: zare(0x93aeff, 0.04, 0, 1.15); zare(0xcf92f7, 1.06, 0.14, 1.15)
                case .vecer: zare(0x3b2227, 0.88, 0, 0.95); zare(0x1c2029, 0, 0.38, 1.05)
                case .noc: zare(0x1b1518, 0.7, 0, 0.9)
                }
            }
            if denni.doba == .den { zare(0xf08cc8, 0, 0.88, 1) }
            ZareZespodu(doba: denni.doba, detail: vec != nil)
        }.frame(width: w, height: h)
    }
    @ViewBuilder private func znak(_ v: Vec, _ w: CGFloat) -> some View {
        if let l = v.logo.flatMap(Loga.obrazek) { Image(uiImage: l).resizable().interpolation(.high).scaledToFit().frame(width: w * 0.95).opacity(0.06) }
        else { Image(systemName: v.znak).resizable().scaledToFit().fontWeight(.semibold).foregroundStyle(v.barva).frame(width: w * 0.72).opacity(0.065) }
    }
}
struct Sklo: ViewModifier {
    var roh: CGFloat = 26
    func body(content: Content) -> some View {
        let t = RoundedRectangle(cornerRadius: roh, style: .continuous)
        content.background { t.fill(LinearGradient(colors: [Barva.kartaNahore, Barva.kartaDole], startPoint: .top, endPoint: .bottom)).overlay { t.strokeBorder(Barva.kartaOkraj, lineWidth: 1) }.shadow(color: Barva.stin, radius: 12, y: 7) }
    }
}
extension View { func sklo(_ roh: CGFloat = 26) -> some View { modifier(Sklo(roh: roh)) } }

extension View {
    func mekkyDole() -> some View { mask { VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 18) }.ignoresSafeArea(edges: [.top, .horizontal]) } }
    func pasDole() -> some View { background { VStack(spacing: 0) { LinearGradient(colors: [Barva.pozadi.opacity(0), Barva.pozadi], startPoint: .top, endPoint: .bottom).frame(height: 26); Barva.pozadi }.padding(.top, -14).ignoresSafeArea(edges: .bottom) } }
    func mekkyNahore() -> some View { mask { VStack(spacing: 0) { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 14); Color.black } } }
}

struct Stisk: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.95 : 1).opacity(c.isPressed ? 0.88 : 1).animation(c.isPressed ? .snappy(duration: 0.12) : .spring(response: 0.34, dampingFraction: 0.62), value: c.isPressed) } }

extension Barva {
    static let stin = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0, alpha: 0.45) : UIColor(red: 0.23, green: 0.10, blue: 0.50, alpha: 0.2) })
    private static func b(_ v: UInt32) -> Color { Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }
    static let modra = b(0x5b6fd6), zelena = b(0x4f9a7a), oranzova = b(0xc96a00), fialova = b(0x7a45e6), tyrkys = b(0x0b7f92), ruzova = b(0xcf2f77), seda = b(0x5b6478)
    static func veci(_ id: String) -> Color {
        jmenem(Soukrome.barvy[id] ?? ["prace": "fialova", "oblasti": "ruzova", "souhrn": "oranzova", "vysledky": "modra", "rutiny": "zelena", "ucty": "zelena", "email": "oranzova", "kredity": "oranzova", "kalendar": "tyrkys", "nastaveni": "seda", "vyuziti": "seda"][id] ?? "modra")
    }
    static func jmenem(_ b: String) -> Color {
        ["fialova": fialova, "ruzova": ruzova, "zelena": zelena, "oranzova": oranzova, "tyrkys": tyrkys, "seda": seda][b] ?? modra
    }
}
