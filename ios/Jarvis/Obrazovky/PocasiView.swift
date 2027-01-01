import SwiftUI

struct PocasiAppka: Hashable {}

struct PocasiView: View {
    @EnvironmentObject private var v: Velin
    @ObservedObject private var s = PocasiStav.spolecny
    @ObservedObject private var dychani = Dychani.spolecne
    @Environment(\.scenePhase) private var faze
    @Environment(\.accessibilityReduceMotion) private var klid
    @State private var mesto = false
    @State private var videt = false
    var body: some View {
        let ted = v.ted(), p = s.data.flatMap { $0.stav(ted) == .prosle ? nil : $0 }, spodek = Self.spodek(p, ted)
        ScrollView {
            if let m = s.mesto, let p { obsah(m, p, ted) } else { prazdno }
        }
        .scrollIndicators(.hidden).mekkyDole()
        .foregroundStyle(.white).environment(\.colorScheme, .dark)
        .background {
            Group {
                if let p { let t = p.v(ted); ZivaObloha(druh: Pocasi.druh(t.kod), den: t.den, stoji: klid || dychani.usporny || faze != .active || !videt || mesto) }
                else { Kresba.prechod(0x3d5f86, 0x23364f) }
            }
            .overlay(alignment: .bottom) { LinearGradient(colors: [spodek.opacity(0), spodek], startPoint: .top, endPoint: .bottom).frame(height: 120) }
            .ignoresSafeArea()
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { mesto = true } label: { Image(systemName: "magnifyingglass") }.accessibilityLabel("Změnit město") } }
        .toolbarBackground(.hidden, for: .navigationBar).toolbarColorScheme(.dark, for: .navigationBar)
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $mesto) { VyberMesta().zakryt(list: true) }
        .onChange(of: v.zavriListy) { mesto = false }
        .onAppear { videt = true; v.oblohaListy = spodek }.onDisappear { videt = false; v.oblohaListy = nil }
        .onChange(of: spodek) { _, b in if videt { v.oblohaListy = b } }
        .task { while !Task.isCancelled { await s.obnov(); try? await Task.sleep(for: .seconds(60)) } }
        .refreshable { await s.obnov() }
    }
    private static func spodek(_ p: Pocasi?, _ ted: Date) -> Color {
        guard let p else { return Kresba.b(0x23364f) }
        let t = p.v(ted); return Obloha.spodek(Pocasi.druh(t.kod), t.den)
    }
    private func obsah(_ m: Mesto, _ p: Pocasi, _ ted: Date) -> some View {
        let t = p.v(ted)
        return VStack(spacing: 14) {
            VStack(spacing: 2) {
                Text(m.name).font(.plocha(30, .medium)).lineLimit(1).minimumScaleFactor(0.6)
                Text(Pocasi.cislo(t.stupne)).font(.system(size: 104, weight: .thin)).monospacedDigit().contentTransition(.numericText()).padding(.vertical, -8)
                Text(Pocasi.slovo(t.kod)).font(.plocha(20, .semibold))
                Text(p.rozsah(ted)).font(.plocha(18, .medium)).monospacedDigit()
                if p.stav(ted) != .cerstve { Text("údaj z \(Cas.hodiny(p.kdy))").font(.plocha(15, .medium)).padding(.top, 2) }
            }.shadow(color: .black.opacity(0.3), radius: 8, y: 1).padding(.top, 14).padding(.bottom, 30).accessibilityElement(children: .combine)
            karta("clock", "Po hodinách") {
                ScrollView(.horizontal) { HStack(spacing: 24) { ForEach(p.dalsi(ted, 24)) { PocasiHodina(h: $0, velka: true) } }.padding(.horizontal, 16) }.scrollIndicators(.hidden).padding(.horizontal, -16)
            }
            if !p.dny.isEmpty { karta("calendar", "Celý týden") { PocasiDny(dny: p.dny.filter { Cas.dnu(od: ted, do: $0.kdy) >= 0 }, ted: ted, mezera: 17, velke: true).padding(.vertical, 3) } }
            Text("Počasí je z Open-Meteo.com. Polohu telefonu nečtu, město vybíráš ty.").font(.plocha(13)).opacity(0.9).multilineTextAlignment(.center).padding(.vertical, 8)
        }.padding(.horizontal, 16)
    }
    private func karta(_ znak: String, _ t: String, @ViewBuilder _ o: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 13) { Label(t, systemImage: znak).font(.plocha(13, .semibold)).opacity(0.9); o() }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 20, style: .continuous)).background(.ultraThinMaterial.opacity(0.55), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    private var prazdno: some View {
        VStack(spacing: 14) {
            Image(systemName: "cloud.sun.fill").font(.system(size: 64)).symbolRenderingMode(.multicolor)
            Text(s.mesto == nil ? "Vyber město" : s.chyba ? "Počasí se nenačetlo" : "Načítám počasí…").font(.plocha(20, .semibold))
            if s.mesto == nil { Button { mesto = true } label: { Text("Vybrat").font(.plocha(17, .semibold)).padding(.horizontal, 26).frame(minHeight: 48).background(.white.opacity(0.22), in: Capsule()) }.buttonStyle(Stisk()) }
            else if s.chyba { Text("Zkusím to znovu za dvě minuty.").font(.plocha(15)).opacity(0.9) }
        }.frame(maxWidth: .infinity).padding(.top, 150)
    }
}
