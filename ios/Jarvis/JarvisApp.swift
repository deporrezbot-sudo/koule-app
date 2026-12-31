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
    @AppStorage("vzhled") private var vzhled = Vzhled.vychozi
    var body: some View {
        Group { if zamek.zamceno { Zamceno() } else { zalozky.zakryt() } }
            .tint(Barva.akcent).preferredColorScheme(vzhled.schema)
            .onChange(of: zamek.zamceno ? nil : v.kPotvrzeni, initial: true) { _, o in OknoPotvrzeni.ukaz(o, v, vzhled) }
    }
    private var zalozky: some View {
        TabView(selection: $v.zalozka) {
            PrehledView().tabItem { Label("Přehled", systemImage: "house") }.tag(Zalozka.prehled)
            ChatZalozka().tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right") }.tag(Zalozka.chat)
            OblastiView().tabItem { Label("Oblasti", systemImage: "square.grid.2x2") }.tag(Zalozka.oblasti).badge(v.oblasti.data?.filter { $0.ceka > 0 }.count ?? 0)
            PraceView().tabItem { Label("Práce", systemImage: "checklist") }.tag(Zalozka.prace).badge(v.cekaNaTebe)
            NastaveniView().tabItem { Label("Nastavení", systemImage: "gearshape") }.tag(Zalozka.nastaveni)
        }
        .fullScreenCover(isPresented: $v.hlasOtevren) { hlas.zakryt() }
        .sheet(isPresented: $v.prihlasit) { PrihlaseniView().zakryt(list: true).environmentObject(v) }
    }
    @ViewBuilder private var hlas: some View {
        HlasView(v).environmentObject(v)
    }
}

@MainActor
enum OknoPotvrzeni {
    private static var okno: UIWindow?
    private static weak var predtim: UIWindow?
    static func ukaz(_ o: Otazka?, _ v: Velin, _ vzhled: Vzhled) {
        guard let o else { okno?.isHidden = true; okno = nil; predtim?.makeKey(); return }
        guard let s = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        if okno == nil { predtim = s.keyWindow; predtim?.endEditing(true) }
        let w = okno ?? UIWindow(windowScene: s)
        w.windowLevel = .alert
        w.overrideUserInterfaceStyle = vzhled == .svetly ? .light : vzhled == .tmavy ? .dark : .unspecified
        w.rootViewController = UIHostingController(rootView: PotvrzeniUtraty(o: o, zOkna: true).zakryt(list: true).environment(\.locale, Locale(identifier: "cs_CZ")).environmentObject(v).tint(Barva.akcent))
        okno = w; w.makeKeyAndVisible()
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
    let list: Bool
    @EnvironmentObject var v: Velin
    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let h = v.hlaska {
                Text(h).font(.subheadline).multilineTextAlignment(.center).padding(.horizontal, 16).padding(.vertical, 12).background(Barva.plocha, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).shadow(color: .black.opacity(0.18), radius: 14, y: 4).padding(.horizontal, 24).padding(.top, list ? 64 : 6)
                    .onTapGesture { v.hlaska = nil }.transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.default, value: v.hlaska)
    }
}
extension View { func zakryt(list: Bool = false) -> some View { modifier(Hlaska(list: list)).modifier(Zakryti()) } }
