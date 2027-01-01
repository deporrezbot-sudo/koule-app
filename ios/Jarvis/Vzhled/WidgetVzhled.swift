import SwiftUI
import UIKit


struct WidgetPozadi: View {
    var doba: Doba = .vecer
    private func b(_ v: UInt32) -> Color { Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }
    var body: some View {
        let c: (UInt32, UInt32, UInt32, UInt32) = doba == .den ? (0xbda4f4, 0xf3a9c4, 0x93aeff, 0xcf92f7) : doba == .vecer ? (0x0e0c0f, 0x3a0a0f, 0x1c2029, 0x3b2227) : (0x0a090b, 0x25080c, 0x15171c, 0x1f1518)
        GeometryReader { g in
            ZStack {
                LinearGradient(colors: [b(c.0), b(c.1)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [b(c.2), b(c.2).opacity(0)], center: .topLeading, startRadius: 0, endRadius: g.size.width * 0.8)
                RadialGradient(colors: [b(c.3), b(c.3).opacity(0)], center: .topTrailing, startRadius: 0, endRadius: g.size.width * 0.7)
            }
        }
    }
}

private struct WidgetZnak: View {
    let plne: Bool
    var strana: CGFloat = 28
    private static let logo = Bundle.main.path(forResource: "m", ofType: "webp").flatMap(UIImage.init(contentsOfFile:))?.preparingThumbnail(of: CGSize(width: 120, height: 120))
    var body: some View {
        ZStack {
            if plne { Circle().fill(Color(red: 8/255, green: 9/255, blue: 10/255)) }
            if let o = Self.logo { Image(uiImage: o).resizable().scaledToFit().padding(plne ? strana * 0.15 : 0) }
            else { Image(systemName: "waveform").font(.system(size: strana * 0.42, weight: .bold)).foregroundStyle(Color(red: 246/255, green: 242/255, blue: 233/255)) }
        }.frame(width: strana, height: strana).accessibilityHidden(true)
    }
}

private struct WidgetStav: View {
    let stav: StavWidgetu?, ted: Date
    var body: some View {
        let s = stav?.stav(ted) ?? .nevim
        HStack(spacing: 5) {
            if s != .ok { Image(systemName: s.znak).foregroundStyle(Barva.stavu(s)) }
            Text(stav?.veta(ted) ?? "Nevím, jestli vše jede").foregroundStyle(Barva.text).lineLimit(1).minimumScaleFactor(0.6)
        }.font(.footnote.weight(.semibold)).accessibilityElement(children: .combine)
    }
}
private struct WidgetCas: View {
    let stav: StavWidgetu?, ted: Date
    var body: some View { if let stav { Text("stav \(stav.cas(ted))").font(.footnote).monospacedDigit().foregroundStyle(stav.prosly(ted) ? Barva.pozor : Barva.slabsi).lineLimit(1) } }
}
private struct WidgetPocet: View {
    let n: Int?
    var velikost: CGFloat = 40
    var body: some View {
        Text(n.map { $0 == 0 ? "Nic" : "\($0)" } ?? "Nevím").font(.system(size: (n ?? 0) == 0 ? velikost * 0.7 : velikost, weight: .bold)).monospacedDigit()
            .foregroundStyle((n ?? 0) > 0 ? Barva.akcent : Barva.text).lineLimit(1).minimumScaleFactor(0.6)
    }
}
private struct WidgetOdhlaseny: View {
    let plne: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            WidgetZnak(plne: plne); Spacer(minLength: 4)
            Text("Otevři \(Soukrome.appka)").font(.headline).foregroundStyle(Barva.text)
            Text("Bez přihlášení nic nevím.").font(.footnote).foregroundStyle(Barva.slabsi)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct WidgetMaly: View {
    let stav: StavWidgetu?, prihlasen: Bool, ted: Date, plne: Bool
    var body: some View {
        let n = stav?.pocet(ted)
        Group {
            if !prihlasen { WidgetOdhlaseny(plne: plne) } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack { WidgetZnak(plne: plne); Spacer(); WidgetCas(stav: stav, ted: ted) }
                    Spacer(minLength: 2)
                    WidgetPocet(n: n)
                    Text(StavWidgetu.ceka(n)).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    WidgetStav(stav: stav, ted: ted)
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }.dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

struct WidgetStredni: View {
    let stav: StavWidgetu?, prihlasen: Bool, ted: Date, plne: Bool
    var body: some View {
        let n = stav?.pocet(ted), jenPC = n == nil ? 0 : stav?.jenPC ?? 0
        VStack(alignment: .leading, spacing: 8) {
            if prihlasen {
                HStack(spacing: 10) {
                    WidgetZnak(plne: plne, strana: 34)
                    WidgetPocet(n: n, velikost: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(StavWidgetu.ceka(n)).font(.subheadline.weight(.medium)).foregroundStyle(Barva.text)
                        if jenPC > 0 { Text("z toho \(jenPC) jen na PC").font(.footnote).foregroundStyle(Barva.slabsi) }
                    }.lineLimit(1).minimumScaleFactor(0.75)
                    Spacer(minLength: 0); mikrofon
                }
                Link(destination: StavWidgetu.schvalit) {
                    HStack(spacing: 8) {
                        dlazdice("questionmark.bubble", n == nil ? nil : stav?.otazky, StavWidgetu.otazek)
                        dlazdice("play.rectangle", n == nil ? nil : stav?.videa, StavWidgetu.videi)
                        dlazdice("creditcard", n == nil ? nil : stav?.kredity, StavWidgetu.zadosti)
                    }
                }
                Link(destination: StavWidgetu.dnes) { HStack { WidgetStav(stav: stav, ted: ted); Spacer(minLength: 4); WidgetCas(stav: stav, ted: ted) } }
            } else { HStack(alignment: .top) { WidgetOdhlaseny(plne: plne); mikrofon } }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
    private var mikrofon: some View {
        Link(destination: StavWidgetu.hlas) {
            Image(systemName: "mic.fill").font(.system(size: 19, weight: .semibold)).foregroundStyle(plne ? Barva.naBarve : .white).frame(width: 44, height: 44)
                .background(plne ? Barva.akcent : Color.white.opacity(0.2), in: Circle())
        }.accessibilityLabel("Mluvit s Porrezem")
    }
    private func dlazdice(_ znak: String, _ n: Int?, _ text: (Int) -> String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: znak).font(.system(size: 14, weight: .semibold)).foregroundStyle((n ?? 0) > 0 ? Barva.text : Barva.slabsi)
            Text(n.map(text) ?? "nevím").font(.footnote.weight(.semibold)).foregroundStyle((n ?? 0) > 0 ? Barva.text : Barva.slabsi).lineLimit(1).minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 4).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(plne ? Barva.kartaDole : Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous)).accessibilityElement(children: .combine)
    }
}

struct WidgetKulaty: View {
    let stav: StavWidgetu?, ted: Date
    var body: some View {
        let n = stav?.pocet(ted), s = stav?.stav(ted) ?? .nevim
        VStack(spacing: 0) {
            Image(systemName: s == .chyba || s == .pozor ? s.znak : "tray.fill").font(.system(size: 13, weight: .semibold))
            Text(n.map { "\(min($0, 99))" } ?? "?").font(.system(size: 22, weight: .bold)).monospacedDigit()
        }.accessibilityElement(children: .ignore).accessibilityLabel(StavWidgetu.veci(n)).accessibilityValue(stav?.veta(ted) ?? "")
    }
}
struct WidgetObdelnik: View {
    let stav: StavWidgetu?, prihlasen: Bool, ted: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if prihlasen {
                Text(StavWidgetu.veci(stav?.pocet(ted))).font(.headline)
                if let r = stav?.rozpis(ted), !r.isEmpty { Text(r).font(.footnote) }
                if let stav { (Text(Image(systemName: stav.stav(ted).znak)) + Text(" \(stav.kratce(ted)) · stav \(stav.cas(ted))")).font(.footnote) }
            } else { Text("Otevři \(Soukrome.appka)").font(.headline); Text("Bez přihlášení nic nevím.").font(.footnote) }
        }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
    }
}
