import SwiftUI

struct NaLedeView: View {
    let t: Trenink, plan: PlanTreninku
    @Environment(Velin.self) var v
    @Environment(\.dismiss) private var zavri
    @Environment(\.scenePhase) private var faze
    @State private var p: PrubehTreninku
    @State private var seznam = false
    @State private var schema: Cviceni?
    @State private var vyprselo = 0
    @State private var zamceno = false
    @State private var ukoncit = false
    @State private var konci = false
    @State private var dochazka = false
    private let kadr: KadrStav?
    @ScaledMetric(relativeTo: .title) private var velke: CGFloat = 36
    private let kroky: [PrubehTreninku.Krok]
    init(t: Trenink, plan: PlanTreninku, prubeh: PrubehTreninku, kadr: KadrStav? = nil) { self.kadr = kadr; self.t = t; self.plan = plan; let k = PrubehTreninku.kroky(plan); kroky = k; var x = prubeh; x.srovnej(k, Date()); _p = State(initialValue: x) }
    private var i: Int { p.platny(kroky.count) }
    var body: some View {
        VStack(spacing: 0) {
            hlava
            if kroky.indices.contains(i) { TimelineView(.periodic(from: .now, by: p.bezi == nil ? 30 : 0.5)) { _ in ViewThatFits(in: .vertical) { ted(kroky[i], nakres: true); ted(kroky[i], nakres: false) } } }
            if kroky.indices.contains(i + 1) { potom(kroky[i + 1]) }
            ovladani
        }
        .padding(.horizontal, 20).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.black.ignoresSafeArea()).foregroundStyle(.white)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .onChange(of: p, initial: true) { _, n in if !konci, n.bezi != nil || v.naLede?.klic == n.klic { v.ulozPrubeh(n) } }
        .task(id: "\(p.bezi != nil)\(faze == .active)") { await nespi() }.onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .task(id: p) { await pockejNaKonec() }
        .sensoryFeedback(.warning, trigger: vyprselo)
        .sheet(isPresented: $seznam) { vse.zakryt(list: true) }
        .sheet(isPresented: $dochazka) { if let kadr { kdoJeNaLede.environmentObject(kadr).zakryt(list: true) } }
        .sheet(item: $schema) { SchemaCviceni(c: $0).zakryt(list: true) }
        .onChange(of: v.zavriListy) { zavri() }
        .confirmationDialog("Ukončit trénink?", isPresented: $ukoncit, titleVisibility: .visible) { Button("Ukončit", role: .destructive) { konci = true; v.ulozPrubeh(nil); zavri() }; Button("Zpět", role: .cancel) {} }
    }
    private func nespi() async {
        UIApplication.shared.isIdleTimerDisabled = faze == .active
        guard p.bezi == nil, faze == .active else { return }
        try? await Task.sleep(for: .seconds(600)); if !Task.isCancelled { UIApplication.shared.isIdleTimerDisabled = false }
    }
    private func jdi(_ n: Int) {
        guard !zamceno else { return }
        zamceno = true; p.jdi(na: n, z: kroky.count, v.ted()); p.srovnej(kroky, v.ted())
        Task { try? await Task.sleep(for: .milliseconds(500)); zamceno = false }
    }
    private func pockejNaKonec() async {
        guard p.bezi != nil, kroky.indices.contains(i), let z = p.zbyva(kroky[i], v.ted()), z > 0 else { return }
        try? await Task.sleep(for: .seconds(z)); for _ in 0..<3 where !Task.isCancelled { vyprselo += 1; try? await Task.sleep(for: .milliseconds(700)) }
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
            if kadr != nil { Button { dochazka = true } label: { Image(systemName: "person.badge.clock").font(.system(size: 19, weight: .semibold)).frame(width: 52, height: 52).background(.white.opacity(0.12), in: Circle()) }.accessibilityLabel("Docházka") }
            Button { seznam = true } label: { Image(systemName: "list.bullet").font(.system(size: 19, weight: .semibold)).frame(width: 52, height: 52).background(.white.opacity(0.12), in: Circle()) }.accessibilityLabel("Celý trénink")
        }.buttonStyle(.plain).padding(.top, 8)
    }
    private func ted(_ k: PrubehTreninku.Krok, nakres: Bool) -> some View {
        let z = p.zbyva(k, v.ted()), pres = (z ?? 0) < 0
        return VStack(spacing: 14) {
            Spacer(minLength: 0)
            Text(k.radek.popis.isEmpty ? "Bez popisu" : PlanTreninku.naLede(k.radek.popis)).font(.system(size: velke, weight: .bold)).multilineTextAlignment(.center).lineLimit(6).minimumScaleFactor(0.55)
            if !k.radek.opakovani.isEmpty { Text(PlanTreninku.naLede(k.radek.opakovani)).font(.title2.weight(.semibold)).foregroundStyle(.white.opacity(0.75)).lineLimit(2) }
            if let c = Cviceni.proRadek(k.radek, v.cviceni.data ?? []), c.nahled {
                Button { schema = c } label: { if nakres { ObrazCviceni(c: c, naLede: true).id(c.id) } else { StitekSchema() } }.buttonStyle(.plain)
                    .accessibilityLabel("Schéma cvičení").accessibilityHint("Otevře velký nákres s přehráním")
            }
            Spacer(minLength: 0)
            Text(PrubehTreninku.hodiny(z ?? p.ubehlo(v.ted()))).font(.system(size: 92, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).foregroundStyle((pres ? Barva.pozor : .white).opacity(p.bezi == nil ? 0.65 : 1))
                .accessibilityLabel(pres ? "přetahuje se" : z == nil ? "běží" : "zbývá").accessibilityValue(PrubehTreninku.hodiny(z ?? p.ubehlo(v.ted())))
            Text(p.bezi == nil ? "Čas stojí" : pres ? "přes čas" : z == nil ? "bez minut, jen měřím" : " ").font(.title2.weight(.semibold)).foregroundStyle(p.bezi == nil ? .white : pres ? Barva.pozor : .white.opacity(0.7))
            if k.vterin != nil { HStack(spacing: 14) { Button { p.pridej(-60, k: k, v.ted()) } label: { Label("1 min", systemImage: "minus").font(.headline).padding(.horizontal, 20).frame(minHeight: 52).background(.white.opacity(0.12), in: Capsule()) }.buttonStyle(.plain).accessibilityLabel("Zkrátit o minutu"); Button { p.pridej(60, k: k, v.ted()) } label: { Label("1 min", systemImage: "plus").font(.headline).padding(.horizontal, 20).frame(minHeight: 52).background(.white.opacity(0.12), in: Capsule()) }.buttonStyle(.plain).accessibilityLabel("Prodloužit o minutu") } }
            if let s = p.delka(k) { Capsule().fill(.white.opacity(0.16)).frame(height: 8).overlay(alignment: .leading) { GeometryReader { g in Capsule().fill(pres ? Barva.pozor : .white).frame(width: g.size.width * min(1, p.ubehlo(v.ted()) / s)) } }.accessibilityHidden(true) }
        }.frame(maxHeight: .infinity)
    }
    private func potom(_ k: PrubehTreninku.Krok) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) { Text("Potom").foregroundStyle(.white.opacity(0.6)); Text(k.radek.popis.isEmpty ? k.cast.nazev : PlanTreninku.naLede(k.radek.popis)).lineLimit(2); Spacer(minLength: 6); if !k.radek.minuty.isEmpty { Text(k.radek.minuty + " min").foregroundStyle(.white.opacity(0.6)) } }
            .font(.headline).padding(.vertical, 16).accessibilityElement(children: .combine)
    }
    private var ovladani: some View {
        HStack(spacing: 12) {
            tlacitko("backward.fill", "Zpět", i > 0) { jdi(i - 1) }
            Button { p.prepni(v.ted()) } label: { Image(systemName: p.bezi == nil ? "play.fill" : "pause.fill").font(.system(size: 32, weight: .bold)).foregroundStyle(.black).frame(maxWidth: .infinity, minHeight: 88).background(.white, in: RoundedRectangle(cornerRadius: 30, style: .continuous)) }.accessibilityLabel(p.bezi == nil ? "Start" : "Pauza")
            if i + 1 < kroky.count { tlacitko("forward.fill", "Další", true) { jdi(i + 1) } } else { tlacitko("flag.checkered", "Konec", true) { if !zamceno { ukoncit = true } } }
        }.buttonStyle(Stisk()).padding(.top, kroky.indices.contains(i + 1) ? 0 : 20).padding(.bottom, 12).sensoryFeedback(.impact(weight: .medium), trigger: p.krok)
    }
    private func tlacitko(_ znak: String, _ nazev: String, _ jde: Bool, _ co: @escaping () -> Void) -> some View {
        Button(action: co) { VStack(spacing: 5) { Image(systemName: znak).font(.system(size: 24, weight: .bold)); Text(nazev).font(.subheadline.weight(.semibold)) }.frame(maxWidth: .infinity, minHeight: 88).background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 30, style: .continuous)) }.disabled(!jde).opacity(jde ? 1 : 0.3)
    }
    private var kdoJeNaLede: some View {
        NavigationStack {
            ScrollView { DochazkaPrehled(t: t, velke: true).padding(.horizontal, 16).padding(.bottom, 24) }
                .background(Pozadi()).foregroundStyle(Barva.text)
                .navigationTitle("Docházka").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { dochazka = false } } }
        }
        .task { await kadr?.obnovKadr(); await kadr?.nactiDochazku(t) }
    }
    private var vse: some View {
        NavigationStack {
            List { ForEach(Array(kroky.enumerated()), id: \.offset) { n, k in
                Button { jdi(n); seznam = false } label: {
                    HStack(alignment: .firstTextBaseline) { VStack(alignment: .leading, spacing: 2) { Text(k.radek.popis.isEmpty ? "Bez popisu" : PlanTreninku.naLede(k.radek.popis)).font(.body.weight(n == i ? .bold : .regular)); Text(k.cast.nazev).font(.footnote).foregroundStyle(Barva.slabsi) }; Spacer(); Text(k.radek.minuty.isEmpty ? "" : k.radek.minuty + " min").foregroundStyle(Barva.slabsi) }.frame(minHeight: 48).contentShape(Rectangle())
                }.listRowBackground(n == i ? Barva.pruh : Barva.plocha).accessibilityAddTraits(n == i ? .isSelected : [])
            }
                Button("Ukončit trénink", role: .destructive) { seznam = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { ukoncit = true } }.frame(minHeight: 48).listRowBackground(Barva.plocha)
            }.scrollContentBackground(.hidden).background(Pozadi()).foregroundStyle(Barva.text)
                .navigationTitle("Celý trénink").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { seznam = false } } }
        }
    }
}
