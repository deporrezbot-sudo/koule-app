import ActivityKit
import SwiftUI
import WidgetKit

struct PrubehWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PrubehAtributy.self) { c in
            PrubehZamek(s: c.state, f: c.state.ted(Date(), zastarale: c.isStale)).padding(16)
                .activityBackgroundTint(Color(red: 0.05, green: 0.04, blue: 0.05)).activitySystemActionForegroundColor(.white).environment(\.colorScheme, .dark).widgetURL(cil(c.attributes))
        } dynamicIsland: { c in
            let s = c.state, f = s.ted(Date(), zastarale: c.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: PrubehText.znak(f)).font(.title2).foregroundStyle(PrubehText.barva(f)).padding(.leading, 4) }
                DynamicIslandExpandedRegion(.trailing) { PrubehText.cislo(s, f).font(.title2.weight(.semibold)).monospacedDigit().multilineTextAlignment(.trailing).frame(maxWidth: 96, alignment: .trailing) }
                DynamicIslandExpandedRegion(.center) { Text(Cesky.porrez(s.nazev)).font(.headline).lineLimit(1) }
                DynamicIslandExpandedRegion(.bottom) { PrubehSpodek(s: s, f: f) }
            } compactLeading: { Image(systemName: PrubehText.znak(f)).foregroundStyle(PrubehText.barva(f)) }
            compactTrailing: { PrubehText.cislo(s, f).monospacedDigit().multilineTextAlignment(.trailing).frame(maxWidth: 58) }
            minimal: { Image(systemName: PrubehText.znak(f)).foregroundStyle(PrubehText.barva(f)) }
            .widgetURL(cil(c.attributes)).keylineTint(Color(red: 1, green: 0.2, blue: 0.2))
        }
    }
    private func cil(_ a: PrubehAtributy) -> URL? { URL(string: a.druh == "vydani" ? "jarvis://vec/kalendar" : "jarvis://vec/" + (Int(a.id) != nil ? "ukol/" + a.id : "ceka")) }
}

private enum PrubehText {
    static func znak(_ f: StavPrubehu.Faze) -> String { switch f { case .ceka: return "clock"; case .vyslo, .hotovo: return "checkmark.circle.fill"; case .nevyslo: return "exclamationmark.triangle.fill"; case .nevim: return "questionmark.circle"; case .bezi: return "gearshape" } }
    static func barva(_ f: StavPrubehu.Faze) -> Color { switch f { case .nevyslo: return Barva.chyba; case .nevim: return Barva.slabsi; case .bezi, .ceka: return Color(red: 1, green: 0.32, blue: 0.3); default: return .white } }
    static func cislo(_ s: StavPrubehu, _ f: StavPrubehu.Faze) -> Text {
        switch f {
        case .ceka: let t = Date(); if let k = s.kdy, k > t { return Text(timerInterval: t...k, countsDown: true) }; return Text("?")
        case .bezi: return Text(s.procent.map { "\($0) %" } ?? "?")
        case .vyslo: return Text("vyšlo"); case .hotovo: return Text("hotovo"); case .nevyslo: return Text("nevyšlo"); case .nevim: return Text("?")
        }
    }
    static func veta(_ s: StavPrubehu, _ f: StavPrubehu.Faze) -> String {
        switch f {
        case .ceka: return s.kdy.map { "vychází v " + Cas.hodiny($0) + ", podle plánu z " + Cas.hodiny(s.zjisteno) } ?? ""
        case .vyslo: return s.kdy.map { "vyšlo, plán byl " + Cas.hodiny($0) } ?? "vyšlo"
        case .nevyslo: return s.kdy.map { "nevyšlo, plán byl " + Cas.hodiny($0) } ?? "nevyšlo"
        case .hotovo: return "hotovo"
        case .bezi: return "stav z " + Cas.hodiny(s.zjisteno) + (s.konec.map { ", hotovo asi " + Cas.hodiny($0) } ?? "")
        case .nevim: return s.faze == .bezi ? "\(s.procent.map { "\($0) % " } ?? "")v \(Cas.hodiny(s.zjisteno)), dál zatím nevím" : s.kdy.map { "mělo vyjít v \(Cas.hodiny($0)), zatím nevím" } ?? "zatím nevím"
        }
    }
}
private struct PrubehSpodek: View {
    let s: StavPrubehu, f: StavPrubehu.Faze
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if f == .bezi, let p = s.procent { ProgressView(value: Double(p), total: 100).tint(Color(red: 1, green: 0.23, blue: 0.21)) }
            HStack {
                Text(Cesky.porrez(PrubehText.veta(s, f))).font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(2)
                Spacer(minLength: 8)
                if f == .nevim { Button(intent: OveritPrubeh()) { Text("Ověřit").font(.subheadline.weight(.semibold)) }.buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.black) }
            }
        }.environment(\.colorScheme, .dark)
    }
}
private struct PrubehZamek: View {
    let s: StavPrubehu, f: StavPrubehu.Faze
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: PrubehText.znak(f)).foregroundStyle(PrubehText.barva(f))
                Text(Cesky.porrez(s.nazev)).fontWeight(.semibold).lineLimit(1)
                Spacer(minLength: 8)
                PrubehText.cislo(s, f).font(.title2.weight(.bold)).monospacedDigit().multilineTextAlignment(.trailing).frame(maxWidth: 110, alignment: .trailing)
            }.font(.headline).foregroundStyle(.white)
            PrubehSpodek(s: s, f: f)
        }.accessibilityElement(children: .contain)
    }
}
