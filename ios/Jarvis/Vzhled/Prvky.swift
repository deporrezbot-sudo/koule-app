import SwiftUI
import UIKit

enum Barva {
    private static func dve(_ s: UInt32, _ t: UInt32) -> Color {
        func c(_ v: UInt32) -> UIColor { UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1) }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? c(t) : c(s) })
    }
    static let pozadi = dve(0xffffff, 0x000000)
    static let plocha = dve(0xf7f7f9, 0x18191d)
    static let plocha2 = dve(0xececf0, 0x25262a)
    static let list = dve(0xffffff, 0x18191d)
    static let text = dve(0x060606, 0xfbfbfc)
    static let slabsi = dve(0x5c5f6b, 0xa3a5b0)
    static let okraj = dve(0xe4e4e8, 0x33343a)
    static let akcent = dve(0x2c65cf, 0x4c8ef8)
    static let ok = dve(0x1d7f43, 0x43c778)
    static let pozor = dve(0xa85f00, 0xffb547)
    static let chyba = dve(0xc9202c, 0xff6b6b)
    static let nevim = dve(0x5c5f6b, 0xa3a5b0)

    static func stavu(_ s: StavKarty) -> Color { switch s { case .ok: return ok; case .pozor: return pozor; case .chyba: return chyba; case .nevim: return nevim } }
    static func hex(_ t: String?) -> Color? {
        guard let t, let v = UInt32(t.replacingOccurrences(of: "#", with: ""), radix: 16), t.count >= 6 else { return nil }
        return Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }
}

extension StavKarty {
    var znak: String { switch self { case .ok: return "checkmark.circle.fill"; case .pozor: return "exclamationmark.triangle.fill"; case .chyba: return "xmark.octagon.fill"; case .nevim: return "questionmark.circle.fill" } }
}

struct Karta<O: View>: View {
    var okraj: Color = Barva.okraj
    @ViewBuilder var obsah: O
    var body: some View {
        obsah.padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(Barva.plocha, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(okraj, lineWidth: 0.7))
    }
}

struct Nadpis: View {
    let t: String
    init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8).accessibilityAddTraits(.isHeader) }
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
    let obnov: () async -> Void
    @ViewBuilder var obsah: (T) -> O
    @EnvironmentObject var v: Velin

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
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
        .navigationTitle(nazev).navigationBarTitleDisplayMode(.inline)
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
        .background(Barva.plocha).clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Barva.okraj, lineWidth: 0.7))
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
                    radek(r).background(i % 2 == 1 ? Barva.plocha : .clear)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Barva.okraj, lineWidth: 0.7)).clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
    private func radek(_ b: [String]) -> some View {
        GridRow { ForEach(Array(b.enumerated()), id: \.offset) { _, t in TextOdpovedi.radek(t).font(.subheadline).frame(maxWidth: 220, alignment: .leading).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 12).padding(.vertical, 8) } }
    }
}

struct Tlacitko: ButtonStyle {
    var hlavni = false
    var barva: Color = Barva.akcent
    func makeBody(configuration c: Configuration) -> some View { Telo(c: c, hlavni: hlavni, barva: barva) }
    private struct Telo: View {
        let c: ButtonStyleConfiguration, hlavni: Bool, barva: Color
        @Environment(\.isEnabled) private var jde
        var body: some View {
            c.label.font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                .padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 44)
                .foregroundStyle(!jde ? Barva.slabsi : hlavni ? Color(uiColor: .systemBackground) : barva)
                .background(!jde ? Barva.plocha2 : hlavni ? barva : barva.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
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
