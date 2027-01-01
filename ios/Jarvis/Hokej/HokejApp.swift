import SwiftUI

struct HokejApp: View {
    enum Zalozka: String, CaseIterable, Identifiable {
        case dnes, trenink, kadr, dresy, testy
        var id: String { rawValue }
        var nazev: String { switch self { case .dnes: return "Dnes"; case .trenink: return "Trénink"; case .kadr: return "Kádr"; case .dresy: return "Dresy"; case .testy: return "Testy" } }
        var znak: String { switch self { case .dnes: return "figure.hockey"; case .trenink: return "list.clipboard"; case .kadr: return "person.3"; case .dresy: return "tshirt"; case .testy: return "stopwatch" } }
    }
    @EnvironmentObject var v: Velin
    @Environment(\.dismiss) private var zavri
    private var kadr: KadrStav { v.kadr }
    @AppStorage("hokejZalozka") private var ulozena = Zalozka.dnes.rawValue
    @State private var cesty: [Zalozka: NavigationPath] = [:]
    @State private var klavesnice = false
    private var zalozka: Zalozka { Zalozka(rawValue: ulozena) ?? .dnes }
    @State private var vybrany: Trenink?
    private var naRade: (trenink: Trenink?, nabidka: [Trenink]) { Trenink.naRade(v.treninky.data ?? [], jede: v.naLede.flatMap { $0.plati(v.ted()) ? $0.klic : nil }, vybrany: vybrany, v.ted()) }
    private var trenink: Trenink? { naRade.trenink }
    private struct KeStazeni: Equatable { var plany: [PlanTreninku], spojeno: Bool }
    private var keStazeni: KeStazeni { KeStazeni(plany: naRade.nabidka.compactMap { v.konceptTreninku($0)?.plan ?? $0.plan }, spojeno: v.spojeno) }
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                ForEach(Zalozka.allCases) { z in
                    if z == zalozka {
                        NavigationStack(path: Binding(get: { cesty[z] ?? NavigationPath() }, set: { cesty[z] = $0 })) {
                            obsah(z).toolbar { ToolbarItem(placement: .topBarLeading) { Button { zavri() } label: { Image(systemName: "chevron.down").fontWeight(.semibold) }.accessibilityLabel("Zavřít Hokej") } }
                                .navigationDestination(for: StavOblasti.self) { DomenaView(id: $0.id, jenStav: true) }
                        }.transition(.opacity)
                    }
                }
            }
            if !klavesnice { lista }
        }
        .background(Pozadi()).vec(.domena("treninky")).environmentObject(kadr)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in klavesnice = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in klavesnice = false }
        .task(id: v.spojeno) { await v.obnovTreninky() }
        .task(id: keStazeni) {
            let x = keStazeni; guard x.spojeno, !x.plany.isEmpty else { return }
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            await v.obnovCviceni()
            for p in x.plany where !Task.isCancelled { await v.stahniSchemata(p); await v.stahniAnimace(p) }
        }
        .onAppear { if v.pripravHned { ulozena = Zalozka.trenink.rawValue }; kadr.vybrany = trenink?.klic }
        .onChange(of: trenink?.klic) { _, k in kadr.vybrany = k }
    }
    @ViewBuilder private func obsah(_ z: Zalozka) -> some View {
        switch z {
        case .dnes: DnesNaLedeView(trenink: trenink, prepinac: prepinac)
        case .trenink: TreninkView(trenink: trenink)
        case .kadr: KadrView()
        case .dresy: DresyView(trenink: trenink, prepinac: prepinac)
        case .testy: TestyView()
        }
    }
    private var prepinac: PrepinacTreninku { PrepinacTreninku(nabidka: naRade.nabidka, vybrany: trenink?.id) { vybrany = $0 } }
    private var lista: some View {
        HStack(spacing: 0) {
            ForEach(Zalozka.allCases) { z in
                let je = z == zalozka
                Button { if je { cesty[z] = NavigationPath() } else { withAnimation(.easeOut(duration: 0.15)) { ulozena = z.rawValue } } } label: {
                    VStack(spacing: 3) { Image(systemName: z.znak).symbolVariant(je ? .fill : .none).font(.system(size: 20, weight: .medium)).frame(height: 26); Text(z.nazev).font(.system(size: 13, weight: je ? .semibold : .medium)).lineLimit(1) }
                        .foregroundStyle(je ? Barva.text : Barva.slabsi).frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
                }.buttonStyle(Stisk()).accessibilityLabel(z.nazev).accessibilityAddTraits(je ? .isSelected : [])
            }
        }.padding(6).sklo(32).padding(.horizontal, 12).padding(.top, 5).padding(.bottom, 2).sensoryFeedback(.selection, trigger: ulozena)
    }
}

struct PrepinacTreninku: View {
    let nabidka: [Trenink], vybrany: String?
    let vyber: (Trenink) -> Void
    var body: some View {
        if nabidka.count > 1 {
            HStack(spacing: 6) {
                ForEach(nabidka) { t in
                    let je = t.id == vybrany
                    Button { withAnimation(.snappy(duration: 0.2)) { vyber(t) } } label: {
                        Text([t.druh.nazev, t.od.map { Cas.hodiny($0) }].compactMap { $0 }.joined(separator: " ")).font(.body.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                            .foregroundStyle(je ? Color.black : Barva.text).frame(maxWidth: .infinity, minHeight: 48)
                            .background(je ? Color.white : .clear, in: Capsule()).contentShape(Capsule())
                    }.buttonStyle(Stisk()).accessibilityAddTraits(je ? .isSelected : [])
                }
            }.padding(4).background(Barva.plocha2, in: Capsule()).sensoryFeedback(.selection, trigger: vybrany)
        }
    }
}
