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

struct Karta<O: View>: View {
    @ViewBuilder var obsah: O
    var body: some View {
        obsah.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Barva.plocha, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct Ikona: View {
    let znak: String
    var barva: Color = Barva.akcent
    var body: some View {
        Image(systemName: znak).font(.system(size: 17, weight: .semibold)).foregroundStyle(Barva.naBarve)
            .frame(width: 36, height: 36).background(barva, in: RoundedRectangle(cornerRadius: 11, style: .continuous)).accessibilityHidden(true)
    }
}
struct Sipka: View { var body: some View { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi.opacity(0.6)).accessibilityHidden(true) } }
struct Cara: View { var odsad: CGFloat = 48; var body: some View { Divider().padding(.leading, odsad) } }

enum Vzhled: String, CaseIterable, Identifiable {
    case svetly, tmavy, telefon
    var id: String { rawValue }
    var nazev: String { switch self { case .svetly: return "Světlý"; case .tmavy: return "Tmavý"; case .telefon: return "Podle iPhonu" } }
    var schema: ColorScheme? { switch self { case .svetly: return .light; case .tmavy: return .dark; case .telefon: return nil } }
    static let vychozi = Vzhled.svetly
}

struct Moznosti: Layout {
    var mezera: CGFloat = 8
    func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize {
        let w = p.width.flatMap { $0.isFinite ? $0 : nil } ?? 320
        return CGSize(width: w, height: mista(w, s).map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews s: Subviews, cache: inout ()) {
        for (x, r) in zip(s, mista(b.width, s)) { x.place(at: CGPoint(x: b.minX + r.minX, y: b.minY + r.minY), proposal: ProposedViewSize(r.size)) }
    }
    private func mista(_ w: CGFloat, _ s: Subviews) -> [CGRect] {
        let pul = (w - mezera) / 2
        if s.count == 2, s.allSatisfy({ $0.sizeThatFits(.unspecified).width <= pul }) {
            let h = s.map { $0.sizeThatFits(ProposedViewSize(width: pul, height: nil)).height }.max() ?? 0
            return [CGRect(x: 0, y: 0, width: pul, height: h), CGRect(x: pul + mezera, y: 0, width: pul, height: h)]
        }
        var y: CGFloat = 0
        return s.map { x in let h = x.sizeThatFits(ProposedViewSize(width: w, height: nil)).height; defer { y += h + mezera }; return CGRect(x: 0, y: y, width: w, height: h) }
    }
}

struct Nadpis: View {
    let t: String
    init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.title3.weight(.semibold)).foregroundStyle(Barva.text).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 14).accessibilityAddTraits(.isHeader) }
}

struct Prazdno: View {
    let znak: String, text: String
    var pod: String?
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: znak).font(.system(size: 30, weight: .light)).foregroundStyle(Barva.slabsi)
            Text(text).font(.body).foregroundStyle(Barva.text)
            if let pod { Text(pod).font(.footnote).foregroundStyle(Barva.slabsi) }
        }
        .multilineTextAlignment(.center).padding(.vertical, 40).padding(.horizontal, 24).frame(maxWidth: .infinity)
    }
}

struct Obrazovka<T, O: View>: View {
    let nazev: String
    let zdroj: Zdroj<T>
    let prazdne: (T) -> Bool
    let znak: String, nic: String
    var velky = false
    let obnov: () async -> Void
    @ViewBuilder var obsah: (T) -> O
    @EnvironmentObject var v: Velin

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if zdroj.neumi { Prazdno(znak: "hourglass", text: "Server tohle zatím neumí", pod: "Přibude s novější verzí serveru.") }
                else if let d = zdroj.data {
                    if let k = zdroj.kdy {
                        if zdroj.pcSpi { StaraData(kdy: k, pcSpi: true) } else if zdroj.chyba != nil || (v.zkuseno && !v.spojeno) { StaraData(kdy: k) }
                    }
                    if prazdne(d) { Prazdno(znak: znak, text: nic) } else { obsah(d) }
                } else if let c = zdroj.chyba { Prazdno(znak: "wifi.slash", text: c) }
                else { ProgressView().padding(.top, 60) }
            }
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
        }
        .background(Barva.pozadi)
        .navigationTitle(nazev).navigationBarTitleDisplayMode(velky ? .large : .inline)
        .refreshable { await obnov() }
        .task { await obnov() }
    }
}

struct StaraData: View {
    let kdy: Date
    var pcSpi = false
    @EnvironmentObject var v: Velin
    var body: some View {
        Label(pcSpi ? "PC spí, stav \(Cas.stari(kdy, v.ted()))" : "Bez spojení, stav \(Cas.stari(kdy, v.ted()))", systemImage: pcSpi ? "moon.zzz" : "clock.arrow.circlepath")
            .font(.footnote).foregroundStyle(Barva.pozor).frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TextOdpovedi: View {
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(Blok.rozeber(text).enumerated()), id: \.offset) { _, b in blok(b) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Barva.text).tint(Barva.akcent)
    }
    @ViewBuilder private func blok(_ b: Blok) -> some View {
        switch b {
        case .nadpis(let u, let t): Self.radek(t).font(u == 1 ? .title2.weight(.semibold) : u == 2 ? .title3.weight(.semibold) : .headline).padding(.top, 4)
        case .odstavec(let t): Self.radek(t).lineSpacing(3)
        case .polozka(let u, let z, let t):
            HStack(alignment: .firstTextBaseline, spacing: 8) { Text(z).foregroundStyle(Barva.slabsi).monospacedDigit(); Self.radek(t).lineSpacing(3) }.padding(.leading, CGFloat(u) * 18)
        case .citace(let t):
            Self.radek(t).foregroundStyle(Barva.slabsi).padding(.leading, 12).overlay(alignment: .leading) { Capsule().fill(Barva.okraj).frame(width: 3) }
        case .cara: Divider()
        case .kod(let jazyk, let t): Kod(jazyk: jazyk, text: t)
        case .tabulka(let h, let r): Tabulka(hlava: h, radky: r)
        }
    }
    static func radek(_ t: String) -> Text {
        let n = Cesky.nelamat(t)
        let a = try? AttributedString(markdown: n, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace, failurePolicy: .returnPartiallyParsedIfPossible))
        return Text(a ?? AttributedString(n))
    }
}

private struct Kod: View {
    let jazyk: String, text: String
    @State private var zkopirovano = false
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(jazyk.isEmpty ? "text" : jazyk).font(.caption.monospaced().weight(.semibold))
                Spacer()
                Button { UIPasteboard.general.string = text; zkopirovano = true } label: { Label(zkopirovano ? "Zkopírováno" : "Kopírovat", systemImage: zkopirovano ? "checkmark" : "doc.on.doc").font(.caption) }
            }
            .foregroundStyle(Barva.slabsi).padding(.horizontal, 12).padding(.vertical, 8).background(Barva.plocha2)
            ScrollView(.horizontal, showsIndicators: false) { Text(text).font(.footnote.monospaced()).padding(12) }
        }
        .background(Barva.plocha).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct Tabulka: View {
    let hlava: [String], radky: [[String]]
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                radek(hlava).fontWeight(.semibold)
                ForEach(Array(radky.enumerated()), id: \.offset) { i, r in
                    Divider().gridCellUnsizedAxes(.horizontal)
                    radek(r)
                }
            }
            .background(Barva.plocha).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
    private func radek(_ b: [String]) -> some View {
        GridRow { ForEach(Array(b.enumerated()), id: \.offset) { _, t in TextOdpovedi.radek(t).font(.subheadline).frame(maxWidth: 220, alignment: .leading).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 12).padding(.vertical, 8) } }
    }
}

struct Tlacitko: ButtonStyle {
    var hlavni = false
    var siroke = false
    var naPozadi = false
    var vyska: CGFloat = 48
    func makeBody(configuration c: Configuration) -> some View { Telo(c: c, s: self) }
    private struct Telo: View {
        let c: ButtonStyleConfiguration, s: Tlacitko
        @Environment(\.isEnabled) private var jde
        var body: some View {
            c.label.font(.callout.weight(.semibold)).multilineTextAlignment(.center)
                .padding(.horizontal, s.siroke ? 10 : 16).padding(.vertical, 8).frame(maxWidth: s.siroke ? .infinity : nil, minHeight: s.vyska)
                .foregroundStyle(!jde ? Barva.slabsi : s.hlavni ? Barva.naBarve : Barva.text)
                .background(jde && s.hlavni ? Barva.akcent : s.naPozadi ? Barva.plocha : Barva.plocha2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .opacity(c.isPressed ? 0.6 : 1)
        }
    }
}

struct Poznamka: View {
    let t: String
    init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.footnote).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6) }
}
struct Textove: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View { c.label.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()).foregroundStyle(Barva.akcent).opacity(c.isPressed ? 0.5 : 1) }
}

struct Zalomeni: Layout {
    var mezera: CGFloat = 8
    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { rozloz(p.width ?? 320, subviews).velikost }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (s, r) in zip(subviews, rozloz(b.width, subviews).mista) { s.place(at: CGPoint(x: b.minX + r.minX, y: b.minY + r.minY), proposal: ProposedViewSize(r.size)) }
    }
    private func rozloz(_ sirka: CGFloat, _ s: Subviews) -> (velikost: CGSize, mista: [CGRect]) {
        var x: CGFloat = 0, y: CGFloat = 0, v: CGFloat = 0, m: [CGRect] = [], nej: CGFloat = 0
        for u in s {
            var z = u.sizeThatFits(.unspecified)
            if z.width > sirka { z = u.sizeThatFits(ProposedViewSize(width: sirka, height: nil)) }
            if x > 0, x + z.width > sirka { x = 0; y += v + mezera; v = 0 }
            m.append(CGRect(origin: CGPoint(x: x, y: y), size: z)); x += z.width + mezera; v = max(v, z.height); nej = max(nej, x - mezera)
        }
        return (CGSize(width: nej, height: y + v), m)
    }
}
