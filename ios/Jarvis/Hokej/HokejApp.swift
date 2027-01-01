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
    @StateObject private var kadr = KadrStav()
    @AppStorage("hokejZalozka") private var ulozena = Zalozka.dnes.rawValue
    @State private var cesty: [Zalozka: NavigationPath] = [:]
    @State private var klavesnice = false
    private var zalozka: Zalozka { Zalozka(rawValue: ulozena) ?? .dnes }
    private var trenink: Trenink? {
        let ted = v.ted(), vse = (v.treninky.data ?? []).filter { $0.druh != .zapas }.sorted { $0.kdy < $1.kdy }
        return vse.first { t in v.naLede.map { $0.klic == t.klic && $0.plati(ted) } ?? false } ?? vse.first { !$0.probehl(ted) }
    }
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
        .onAppear { kadr.pripoj(v) }
        .onChange(of: v.spojeno) { _, s in if s { kadr.pripoj(v) } }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in klavesnice = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in klavesnice = false }
        .task(id: v.spojeno) { await v.obnovTreninky() }
    }
    @ViewBuilder private func obsah(_ z: Zalozka) -> some View {
        switch z {
        case .dnes: DnesNaLedeView(trenink: trenink)
        case .trenink: TreninkView(trenink: trenink)
        case .kadr: KadrView()
        case .dresy: DresyView(trenink: trenink)
        case .testy: TestyView()
        }
    }
    private var lista: some View {
        HStack(spacing: 0) {
            ForEach(Zalozka.allCases) { z in
                let je = z == zalozka
                Button { if je { cesty[z] = NavigationPath() } else { withAnimation(.easeOut(duration: 0.15)) { ulozena = z.rawValue } } } label: {
                    VStack(spacing: 3) { Image(systemName: z.znak).symbolVariant(je ? .fill : .none).font(.system(size: 20, weight: .medium)).frame(height: 26); Text(z.nazev).font(.system(size: 11, weight: je ? .semibold : .medium)).lineLimit(1) }
                        .foregroundStyle(je ? Barva.text : Barva.slabsi).frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
                }.buttonStyle(Stisk()).accessibilityLabel(z.nazev).accessibilityAddTraits(je ? .isSelected : [])
            }
        }.padding(6).sklo(32).padding(.horizontal, 12).padding(.top, 5).padding(.bottom, 2).sensoryFeedback(.selection, trigger: ulozena)
    }
}
