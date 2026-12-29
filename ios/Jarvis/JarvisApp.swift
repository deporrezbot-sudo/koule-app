import SwiftUI

@main
struct JarvisApp: App {
    @StateObject private var velin: Velin
    @StateObject private var zamek: Zamek
    @Environment(\.scenePhase) private var faze

    init() {
        var v: Velin?, bezZamku = false
        let s: Spojeni? = v != nil ? nil : Klicenka.nacti("adresa").flatMap(Odkaz.adresaVTailnetu).flatMap { a in Klicenka.nacti("token").map { ServerSpojeni(adresa: a, token: $0) } }
        let hotovy = v ?? Velin(spojeni: s)
        _velin = StateObject(wrappedValue: hotovy)
        _zamek = StateObject(wrappedValue: Zamek(vypnuto: bezZamku || hotovy.spojeni == nil))
    }

    var body: some Scene {
        WindowGroup {
            Koren().environment(\.locale, Locale(identifier: "cs_CZ")).environmentObject(velin).environmentObject(zamek)
                .onOpenURL { velin.otevri($0) }
                .onChange(of: faze, initial: true) { _, f in
                    switch f {
                    case .active: zamek.zpet(); velin.spust()
                    case .inactive: zamek.zkontroluj()
                    case .background: zamek.pryc(); velin.zastavBeh()
                    default: break
                    }
                }
        }
    }
}

struct Koren: View {
    @EnvironmentObject var v: Velin
    @EnvironmentObject var zamek: Zamek
    var body: some View {
        Group { if zamek.zamceno { Zamceno() } else { zalozky.zakryt() } }
            .tint(Barva.akcent)
    }
    private var zalozky: some View {
        TabView(selection: $v.zalozka) {
            PrehledView().tabItem { Label("Přehled", systemImage: "gauge.with.dots.needle.50percent") }.tag(Zalozka.prehled)
            ChatZalozka().tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right") }.tag(Zalozka.chat)
            OblastiView().tabItem { Label("Oblasti", systemImage: "square.grid.2x2") }.tag(Zalozka.oblasti).badge(v.oblasti.data?.filter { $0.ceka > 0 }.count ?? 0)
            PraceView().tabItem { Label("Práce", systemImage: "checklist") }.tag(Zalozka.prace).badge(v.cekaNaTebe)
            NastaveniView().tabItem { Label("Nastavení", systemImage: "gearshape") }.tag(Zalozka.nastaveni)
        }
        .fullScreenCover(isPresented: $v.hlasOtevren) { hlas.zakryt() }
        .sheet(isPresented: $v.prihlasit) { PrihlaseniView().zakryt().environmentObject(v) }
    }
    @ViewBuilder private var hlas: some View {
        HlasView(v).environmentObject(v)
    }
}

struct Zamceno: View {
    @EnvironmentObject var zamek: Zamek
    var body: some View {
        VStack(spacing: 22) {
            Znacka().scaleEffect(2.5).padding(.bottom, 16)
            Text("Jarvis je zamčený").font(.title3.weight(.semibold))
            if !zamek.chyba.isEmpty { Text(zamek.chyba).font(.subheadline).foregroundStyle(Barva.slabsi) }
            Button { Task { await zamek.odemkni() } } label: { Label("Odemknout", systemImage: "faceid") }.buttonStyle(Tlacitko(hlavni: true))
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Barva.pozadi)
    }
}

private struct Zakryti: ViewModifier {
    @Environment(\.scenePhase) private var faze
    func body(content: Content) -> some View {
        content.overlay { if faze != .active { Barva.pozadi.ignoresSafeArea().overlay { Znacka().scaleEffect(2.5) } } }
    }
}
private struct Hlaska: ViewModifier {
    @EnvironmentObject var v: Velin
    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let h = v.hlaska {
                Text(h).font(.subheadline).multilineTextAlignment(.center).padding(.horizontal, 16).padding(.vertical, 12).background(Barva.plocha2, in: RoundedRectangle(cornerRadius: 14)).shadow(radius: 8, y: 2).padding(.horizontal, 24).padding(.top, 6)
                    .onTapGesture { v.hlaska = nil }.transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: h) { try? await Task.sleep(nanoseconds: 5_000_000_000); if v.hlaska == h { v.hlaska = nil } }
            }
        }
        .animation(.default, value: v.hlaska)
    }
}
extension View { func zakryt() -> some View { modifier(Hlaska()).modifier(Zakryti()) } }
