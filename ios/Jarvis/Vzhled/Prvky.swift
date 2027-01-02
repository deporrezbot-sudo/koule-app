import SwiftUI
import UIKit

struct Karta<O: View>: View {
    @ViewBuilder var obsah: O
    var body: some View {
        obsah.padding(18).frame(maxWidth: .infinity, alignment: .leading).sklo()
    }
}

struct Prepinac: ToggleStyle { func makeBody(configuration: Configuration) -> some View { Toggle(configuration).tint(Barva.prepinac) } }
struct Ikona: View {
    let znak: String
    var strana: CGFloat = 36
    private static let barvy: [(String, String)] = [("checklist", "5e5ce6"), ("rectangle.stack", "a067f5"), ("photo.stack", "a067f5"), ("sun.horizon", "ff9f0a"), ("chart.bar", "20a8bd"), ("envelope", "0a84ff"), ("arrow.triangle.2.circlepath", "7d951c"), ("creditcard", "30b859"), ("gear", "8e8e93"), ("magnifyingglass", "8e8e93"), ("figure.hockey", "1f6fd0"), ("film", "d6409f"), ("play", "a067f5"), ("calendar", "ff453a"), ("checkmark", "ff453a")]
    var body: some View {
        if let b = Self.barvy.first(where: { znak.hasPrefix($0.0) }).flatMap({ Barva.hex($0.1) }) { DlazdiceLoga(obsah: .znak(znak), strana: strana, barva: b) }
        else { DlazdiceLoga(obsah: .znak(znak), strana: strana) }
    }
}
struct Sipka: View { var body: some View { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi.opacity(0.6)).accessibilityHidden(true) } }
struct Cara: View { var odsad: CGFloat = 48; var body: some View { Divider().padding(.leading, odsad) } }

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
            Ikona(znak: znak, strana: 64).shadow(color: Barva.stin, radius: 10, y: 5).padding(.bottom, 6)
            Text(text).font(.title3.weight(.semibold)).foregroundStyle(Barva.text)
            if let pod { Text(pod).font(.subheadline).foregroundStyle(Barva.slabsi) }
        }
        .multilineTextAlignment(.center).padding(.vertical, 40).padding(.horizontal, 24).frame(maxWidth: .infinity)
    }
}

private struct Plynule<H: Equatable>: ViewModifier {
    let a: Animation, h: H
    @Environment(\.accessibilityReduceMotion) private var bezPohybu
    func body(content: Content) -> some View { content.animation(bezPohybu ? nil : a, value: h) }
}
extension View {
    func plynule<H: Equatable>(_ a: Animation = .snappy, pri h: H) -> some View { modifier(Plynule(a: a, h: h)) }
}
extension AnyTransition {
    static var dosedne: AnyTransition { .asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .identity) }
    static var pribude: AnyTransition { .asymmetric(insertion: .opacity.combined(with: .offset(y: -8)), removal: .opacity) }
}

struct Obrazovka<T, O: View>: View {
    let nazev: String
    let zdroj: Zdroj<T>
    let prazdne: (T) -> Bool
    let znak: String, nic: String
    var nahore: AnyView? = nil
    let obnov: () async -> Void
    @ViewBuilder var obsah: (T) -> O
    @Environment(Velin.self) var v

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if let nahore { nahore }
                if zdroj.neumi { Prazdno(znak: "hourglass", text: "Server tohle zatím neumí", pod: "Přibude s novější verzí serveru.") }
                else if let d = zdroj.data {
                    if let k = zdroj.kdy {
                        if zdroj.pcSpi { StaraData(kdy: k, pcSpi: true) } else if zdroj.chyba != nil || (v.zkuseno && !v.spojeno) { StaraData(kdy: k) }
                    }
                    if prazdne(d) { Prazdno(znak: znak, text: nic).transition(.dosedne) } else { obsah(d).transition(.dosedne) }
                } else if let c = zdroj.chyba { Prazdno(znak: "wifi.slash", text: c) }
                else { Kostra().transition(.identity) }
            }
            .plynule(.snappy(duration: 0.3), pri: zdroj.data == nil)
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
        }
        .mekkyDole().background(Pozadi())
        .navigationTitle(nazev).navigationBarTitleDisplayMode(.inline)
        .refreshable { await obnov() }
        .task { await obnov() }
    }
}

struct Kostra: View {
    var kolik = 4
    @Environment(\.accessibilityReduceMotion) private var bezPohybu
    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<kolik, id: \.self) { _ in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 11, style: .continuous).frame(width: 38, height: 38)
                    VStack(alignment: .leading, spacing: 8) { Capsule().frame(width: 150, height: 12); Capsule().frame(width: 96, height: 10) }
                    Spacer(minLength: 0)
                }.foregroundStyle(Barva.plocha2).padding(18).sklo()
            }
        }
        .phaseAnimator([false, true]) { o, p in o.opacity(p && !bezPohybu ? 0.55 : 1) } animation: { _ in .easeInOut(duration: 0.9) }
        .accessibilityElement(children: .ignore).accessibilityLabel("Načítám")
    }
}

struct StaraData: View {
    let kdy: Date
    var pcSpi = false
    @Environment(Velin.self) var v
    var body: some View {
        Label(pcSpi ? "PC spí, stav \(Cas.stari(kdy, v.ted()))" : "Bez spojení, stav \(Cas.stari(kdy, v.ted()))", systemImage: pcSpi ? "moon.zzz" : "clock.arrow.circlepath")
            .font(.footnote.weight(.medium)).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TextOdpovedi: View {
    let text: String
    var karty = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(Self.kusy(Blok.rozeber(text), karty: karty).enumerated()), id: \.offset) { _, k in if k.count > 1 { KartaSeznamu(polozky: k) } else if let b = k.first { blok(b) } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Barva.text).tint(Barva.akcent)
    }
    private static func kusy(_ b: [Blok], karty: Bool) -> [[Blok]] {
        guard karty else { return b.map { [$0] } }
        var r: [[Blok]] = []
        for x in b { if case .polozka = x, let p = r.last?.last, case .polozka = p { r[r.count - 1].append(x) } else { r.append([x]) } }
        return r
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

private struct KartaSeznamu: View {
    let polozky: [Blok]
    @Environment(\.dynamicTypeSize) private var pismo
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(polozky.enumerated()), id: \.offset) { i, b in
                if case .polozka(let u, let z, let t) = b {
                    if i > 0 { Divider() }
                    radek(z, t).padding(.leading, CGFloat(u) * 18).padding(.vertical, 12).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                }
            }
        }.padding(.horizontal, 16).sklo(22)
    }
    @ViewBuilder private func radek(_ z: String, _ t: String) -> some View {
        if let (cas, zbytek) = Self.cas(t) {
            let logo = Vec.stranka(zbytek).logo
            (pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 14))) {
                Text(cas).fontWeight(.semibold).monospacedDigit()
                if logo != nil { LogoVeci(vec: .stranka(zbytek), strana: 34) }
                TextOdpovedi.radek(zbytek)
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if z.contains(where: \.isNumber) { Text(z).foregroundStyle(Barva.slabsi).monospacedDigit() }
                TextOdpovedi.radek(t).lineSpacing(3)
            }
        }
    }
    private static func cas(_ t: String) -> (String, String)? {
        guard let m = t.range(of: #"^(\*\*\d{1,2}:\d{2}\*\*|\d{1,2}:\d{2})\s*[-–:,]?\s+(?!\d{1,2}:\d{2})(?![-–])"#, options: .regularExpression) else { return nil }
        let c = String(t[m].filter { $0.isNumber || $0 == ":" }), z = String(t[m.upperBound...])
        return z.isEmpty ? nil : (c.hasSuffix(":") ? String(c.dropLast()) : c, z)
    }
}

private struct Kod: View {
    let jazyk: String, text: String
    @State private var zkopirovano = false
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(jazyk.isEmpty ? "text" : jazyk).font(.footnote.monospaced().weight(.semibold))
                Spacer()
                Button { UIPasteboard.general.string = text; zkopirovano = true } label: { Label(zkopirovano ? "Zkopírováno" : "Kopírovat", systemImage: zkopirovano ? "checkmark" : "doc.on.doc").font(.footnote) }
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
                .background(jde && s.hlavni ? Barva.hlavni : s.naPozadi ? Barva.plocha : Barva.plocha2, in: RoundedRectangle(cornerRadius: s.vyska / 2, style: .continuous))
                .overlay { if !(jde && s.hlavni) { RoundedRectangle(cornerRadius: s.vyska / 2, style: .continuous).strokeBorder(Barva.hrana, lineWidth: 1) } }
                .animation(.easeInOut(duration: 0.2), value: jde)
                .scaleEffect(c.isPressed ? 0.97 : 1).opacity(c.isPressed ? 0.85 : 1).animation(c.isPressed ? .snappy(duration: 0.12) : .spring(response: 0.34, dampingFraction: 0.62), value: c.isPressed)
                .sensoryFeedback(.impact(weight: .light), trigger: c.isPressed) { _, n in n && s.hlavni }
        }
    }
}

struct Poznamka: View {
    let t: String
    init(_ t: String) { self.t = t }
    var body: some View { Text(Cesky.porrez(t)).font(.footnote).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6) }
}
struct Textove: ButtonStyle {
    var barva: Color = Barva.akcent
    func makeBody(configuration c: Configuration) -> some View { c.label.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()).foregroundStyle(barva).opacity(c.isPressed ? 0.5 : 1) }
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
