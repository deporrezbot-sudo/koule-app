import SwiftUI

struct NaLedeView: View {
    let t: Trenink, plan: PlanTreninku
    @EnvironmentObject var v: Velin
    @Environment(\.dismiss) private var zavri
    @Environment(\.scenePhase) private var faze
    @State private var p: PrubehTreninku
    @State private var seznam = false
    @State private var schema: Cviceni?
    @State private var vyprselo = 0
    private let kroky: [PrubehTreninku.Krok]
    init(t: Trenink, plan: PlanTreninku, prubeh: PrubehTreninku) { self.t = t; self.plan = plan; kroky = PrubehTreninku.kroky(plan); _p = State(initialValue: prubeh) }
    private var i: Int { p.platny(kroky.count) }
    var body: some View {
        VStack(spacing: 0) {
            hlava
            if kroky.indices.contains(i) { TimelineView(.periodic(from: .now, by: p.bezi == nil ? 30 : 0.5)) { _ in ted(kroky[i]) } }
            if kroky.indices.contains(i + 1) { potom(kroky[i + 1]) }
            ovladani
        }
        .padding(.horizontal, 20).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.black.ignoresSafeArea()).foregroundStyle(.white)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .onChange(of: p, initial: true) { _, n in v.ulozPrubeh(n); nespi() }
        .onChange(of: faze) { nespi() }.onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .task(id: p) { await pockejNaKonec() }
        .sensoryFeedback(.warning, trigger: vyprselo)
        .sheet(isPresented: $seznam) { vse.zakryt(list: true) }
        .sheet(item: $schema) { SchemaCviceni(c: $0).zakryt(list: true) }
        .onChange(of: v.zavriListy) { zavri() }
    }
    private func nespi() { UIApplication.shared.isIdleTimerDisabled = p.bezi != nil && faze == .active }
    private func pockejNaKonec() async {
        guard p.bezi != nil, kroky.indices.contains(i), let z = p.zbyva(kroky[i], v.ted()), z > 0 else { return }
        try? await Task.sleep(for: .seconds(z)); if !Task.isCancelled { vyprselo += 1 }
    }
    private var hlava: some View {
        HStack {
            Button { zavri() } label: { Image(systemName: "xmark").font(.system(size: 19, weight: .semibold)).frame(width: 52, height: 52).background(.white.opacity(0.12), in: Circle()) }.accessibilityLabel("Zavřít")
            Spacer()
            VStack(spacing: 1) {
                Text(kroky.indices.contains(i) ? kroky[i].cast.nazev : "").font(.headline)
                Text("\(i + 1) z \(kroky.count)" + (t.do.map { ", konec \(Cas.hodiny($0))" } ?? "")).font(.subheadline).foregroundStyle(.white.opacity(0.7)).monospacedDigit()
            }.accessibilityElement(children: .combine)
            Spacer()
            Button { seznam = true } label: { Image(systemName: "list.bullet").font(.system(size: 19, weight: .semibold)).frame(width: 52, height: 52).background(.white.opacity(0.12), in: Circle()) }.accessibilityLabel("Celý trénink")
        }.buttonStyle(.plain).padding(.top, 8)
    }
    private func ted(_ k: PrubehTreninku.Krok) -> some View {
        let z = p.zbyva(k, v.ted()), pres = (z ?? 0) < 0
        return VStack(spacing: 14) {
            Spacer(minLength: 0)
            Text(k.radek.popis.isEmpty ? "Bez popisu" : k.radek.popis).font(.system(size: 34, weight: .bold)).multilineTextAlignment(.center).lineLimit(6).minimumScaleFactor(0.55)
            if !k.radek.opakovani.isEmpty { Text(k.radek.opakovani).font(.title2.weight(.semibold)).foregroundStyle(.white.opacity(0.75)).lineLimit(2) }
            if let c = Cviceni.proRadek(k.radek, v.cviceni.data ?? []), c.nahled {
                Button { schema = c } label: { Label("Schéma", systemImage: "figure.hockey").font(.headline).padding(.horizontal, 22).frame(minHeight: 52).background(.white.opacity(0.12), in: Capsule()) }.buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            Text(PrubehTreninku.hodiny(z ?? p.ubehlo(v.ted()))).font(.system(size: 92, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(pres ? Barva.pozor : .white)
                .accessibilityLabel(pres ? "přetahuje se" : z == nil ? "běží" : "zbývá").accessibilityValue(PrubehTreninku.hodiny(z ?? p.ubehlo(v.ted())))
            Text(pres ? "přes čas" : z == nil ? "bez minut, jen měřím" : p.bezi == nil ? "stojí" : " ").font(.headline).foregroundStyle(pres ? Barva.pozor : .white.opacity(0.7))
            if let s = k.vterin { Capsule().fill(.white.opacity(0.16)).frame(height: 8).overlay(alignment: .leading) { GeometryReader { g in Capsule().fill(pres ? Barva.pozor : .white).frame(width: g.size.width * min(1, p.ubehlo(v.ted()) / s)) } }.accessibilityHidden(true) }
        }.frame(maxHeight: .infinity)
    }
    private func potom(_ k: PrubehTreninku.Krok) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) { Text("Potom").foregroundStyle(.white.opacity(0.6)); Text(k.radek.popis.isEmpty ? k.cast.nazev : k.radek.popis).lineLimit(1); Spacer(minLength: 6); if !k.radek.minuty.isEmpty { Text(k.radek.minuty + " min").foregroundStyle(.white.opacity(0.6)) } }
            .font(.headline).padding(.vertical, 16).accessibilityElement(children: .combine)
    }
    private var ovladani: some View {
        HStack(spacing: 12) {
            tlacitko("backward.fill", "Zpět", i > 0) { p.jdi(na: i - 1, z: kroky.count, v.ted()) }
            Button { p.prepni(v.ted()) } label: { Image(systemName: p.bezi == nil ? "play.fill" : "pause.fill").font(.system(size: 32, weight: .bold)).foregroundStyle(.black).frame(maxWidth: .infinity, minHeight: 88).background(.white, in: RoundedRectangle(cornerRadius: 30, style: .continuous)) }.accessibilityLabel(p.bezi == nil ? "Start" : "Pauza")
            tlacitko("forward.fill", "Další", i + 1 < kroky.count) { p.jdi(na: i + 1, z: kroky.count, v.ted()) }
        }.buttonStyle(Stisk()).padding(.bottom, 12).sensoryFeedback(.impact(weight: .medium), trigger: p.krok)
    }
    private func tlacitko(_ znak: String, _ nazev: String, _ jde: Bool, _ co: @escaping () -> Void) -> some View {
        Button(action: co) { VStack(spacing: 5) { Image(systemName: znak).font(.system(size: 24, weight: .bold)); Text(nazev).font(.subheadline.weight(.semibold)) }.frame(maxWidth: .infinity, minHeight: 88).background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 30, style: .continuous)) }.disabled(!jde).opacity(jde ? 1 : 0.3)
    }
    private var vse: some View {
        NavigationStack {
            List { ForEach(Array(kroky.enumerated()), id: \.offset) { n, k in
                Button { p.jdi(na: n, z: kroky.count, v.ted()); seznam = false } label: {
                    HStack(alignment: .firstTextBaseline) { VStack(alignment: .leading, spacing: 2) { Text(k.radek.popis.isEmpty ? "Bez popisu" : k.radek.popis).font(.body.weight(n == i ? .bold : .regular)); Text(k.cast.nazev).font(.footnote).foregroundStyle(Barva.slabsi) }; Spacer(); Text(k.radek.minuty.isEmpty ? "" : k.radek.minuty + " min").foregroundStyle(Barva.slabsi) }.frame(minHeight: 48).contentShape(Rectangle())
                }.listRowBackground(n == i ? Barva.pruh : Barva.plocha).accessibilityAddTraits(n == i ? .isSelected : [])
            } }.scrollContentBackground(.hidden).background(Pozadi()).foregroundStyle(Barva.text)
                .navigationTitle("Celý trénink").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { seznam = false } } }
        }
    }
}
