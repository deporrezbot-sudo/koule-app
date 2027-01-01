import SwiftUI

@main
struct JarvisApp: App {
    @StateObject private var velin: Velin
    @StateObject private var zamek: Zamek
    @StateObject private var cesty = Cesty()
    @Environment(\.scenePhase) private var faze

    init() {
        HlidacStartu.spolecny.krok("start")
        var v: Velin?, bezZamku = false
        let s: Spojeni? = v != nil ? nil : Klicenka.nacti("adresa").flatMap(Odkaz.adresaVTailnetu).flatMap { a in Klicenka.nacti("token").map { ServerSpojeni(adresa: a, token: $0) } }
        let hotovy = v ?? Velin(spojeni: s)
        _velin = StateObject(wrappedValue: hotovy)
        MluvitZkratka.velin = hotovy
        Sit.zacni()
        let z = Zamek(vypnuto: bezZamku || hotovy.spojeni == nil)
        _zamek = StateObject(wrappedValue: z)
        HlidacStartu.spolecny.zacni(hotovy, z)
    }

    var body: some Scene {
        WindowGroup {
            koren.environment(\.locale, Locale(identifier: "cs_CZ")).environmentObject(velin).environmentObject(zamek).environmentObject(cesty)
                .onOpenURL { velin.otevri($0) }
                .onChange(of: faze, initial: true) { _, f in
                    switch f {
                    case .active: Denni.spolecne.srovnej(); zamek.zpet(); velin.spust()
                    case .inactive: zamek.zkontroluj()
                    case .background: Denni.spolecne.zastav(); zamek.pryc(); velin.zastavBeh()
                    default: break
                    }
                }
        }
    }
}

extension JarvisApp {
    @ViewBuilder private var koren: some View {
        Koren()
    }
}

struct Koren: View {
    @EnvironmentObject var v: Velin
    @EnvironmentObject var cesty: Cesty
    @EnvironmentObject var zamek: Zamek
    @ObservedObject private var denni = Denni.spolecne
    @ObservedObject private var poslech = Poslech.spolecny
    var body: some View {
        Group { if zamek.zamceno { Zamceno().onAppear { HlidacStartu.spolecny.obsah() } } else if prazdno { Color(red: 0.039, green: 0.031, blue: 0.039).ignoresSafeArea() } else { zalozky.zakryt().id(v.postaveno) } }
            .onAppear { HlidacStartu.spolecny.krok("koren") }
            .tint(Barva.akcent).toggleStyle(Prepinac()).preferredColorScheme(denni.schema)
            .onChange(of: poslech.jede ? .vlni : v.stavM, initial: true) { _, p in Dychani.spolecne.nastav(\.pohyb, p) }
            .onChange(of: v.zalozka != .dnes && v.zalozka != .jarvis, initial: true) { _, j in Dychani.spolecne.nastav(\.jemne, j) }
            .onChange(of: v.zalozka == .schvalit && v.tmavaLista, initial: true) { _, h in Dychani.spolecne.nastav(\.video, h) }
            .sensoryFeedback(.impact(flexibility: .rigid, intensity: 0.6), trigger: v.potvrzeno)
            .statusBarHidden(!zamek.zamceno && v.zalozka == .schvalit && v.tmavaLista)
            .onChange(of: zamek.zamceno ? nil : v.kPotvrzeni, initial: true) { _, o in OknoPotvrzeni.ukaz(o, v) }
    }
    private var prazdno: Bool {
        return false
    }
    @State private var klavesnice = false
    private var zalozky: some View {
        VStack(spacing: 0) {
            Zalozky(v: v, zamek: zamek, cesty: cesty, zalozka: v.zalozka).ignoresSafeArea(.container, edges: [.top, .horizontal])
            if !klavesnice, !v.bezListy { Lista() }
        }
        .background { if v.zalozka == .schvalit, v.tmavaLista { OkoloVidea(obraz: v.obrazVidea).overlay { Color.black.opacity(OkoloVidea.dole).ignoresSafeArea() }.animation(.easeInOut(duration: 0.3), value: v.obrazVidea) } else { Pozadi() } }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in klavesnice = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in klavesnice = false }
        .overlay(alignment: .top) { if v.zalozka != .schvalit { VStack(spacing: 8) { ForEach(v.jdouVratit) { PruhVraceni(r: $0).transition(.move(edge: .top).combined(with: .opacity)) } }.animation(.snappy, value: v.jdouVratit.map(\.klic)).padding(.top, 52) } }
        .fullScreenCover(isPresented: $v.hokejOtevren) { HokejApp().zakryt() }
        .fullScreenCover(isPresented: $v.hlasOtevren) { hlas.zakryt() }
        .sheet(isPresented: $v.prihlasit) { PrihlaseniView().zakryt(list: true).environmentObject(v) }
    }
    @ViewBuilder private var hlas: some View {
        HlasView(v).environmentObject(v)
    }
}

struct Lista: View {
    @EnvironmentObject var v: Velin
    var body: some View {
        HStack(spacing: 0) {
            polozka(.dnes, "Domů", "house"); polozka(.schvalit, "Schválit", "checkmark.circle", odznak: v.cekaNaTebe)
            jarvis
            polozka(.kalendar, "Kalendář", "calendar"); polozka(.vic, "Víc", "square.grid.2x2")
        }
        .padding(.vertical, 6).padding(.horizontal, 6)
        .background { if v.zalozka == .schvalit, v.tmavaLista { RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Barva.plocha) } }
        .sklo(32).padding(.horizontal, 12).padding(.top, 5).padding(.bottom, 2)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge).sensoryFeedback(.selection, trigger: v.zalozka)
    }
    private func polozka(_ z: Zalozka, _ t: String, _ znak: String, odznak: Int = 0) -> some View {
        let je = v.zalozka == z
        return Button { if je { v.cil = z == .dnes ? .prehled : nil; if z == .vic { v.vicNahoru += 1 } } else { v.zalozka = z } } label: {
            VStack(spacing: 3) {
                Image(systemName: znak).symbolVariant(je ? .fill : .none).font(.system(size: 21, weight: .medium)).frame(height: 26)
                    .overlay(alignment: .topTrailing) { if odznak > 0 { Text("\(min(odznak, 99))").font(.system(size: 13, weight: .bold)).monospacedDigit().foregroundStyle(Barva.naBarve).padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18).contentTransition(.numericText()).background(Barva.akcent, in: Capsule()).offset(x: 13, y: -6).animation(.snappy, value: odznak) } }
                Text(t).font(.system(size: 13, weight: je ? .semibold : .medium)).lineLimit(1)
            }.foregroundStyle(je ? Barva.text : Barva.slabsi).frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
        }.buttonStyle(Stisk()).accessibilityLabel(odznak > 0 ? "\(t), čeká \(odznak)" : t).accessibilityAddTraits(je ? .isSelected : [])
    }
    private var jarvis: some View {
        ZiveM(velikost: 48)
            .background { if v.zalozka == .jarvis { Circle().strokeBorder(Barva.akcent, lineWidth: 2).padding(-7).transition(.scale(scale: 0.85).combined(with: .opacity)) } }.animation(.snappy(duration: 0.22), value: v.zalozka)
            .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
            .onTapGesture { v.zalozka = .jarvis }
            .onLongPressGesture(minimumDuration: 0.3) { UIImpactFeedbackGenerator(style: .medium).impactOccurred(); v.mluv() }
            .accessibilityElement().accessibilityLabel("Porrez").accessibilityValue(v.stavM.slovo).accessibilityAddTraits(v.zalozka == .jarvis ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { v.zalozka = .jarvis }.accessibilityAction(named: "Mluvit") { v.mluv() }
    }
}

@MainActor
enum OknoPotvrzeni {
    private static var okno: UIWindow?
    private static weak var predtim: UIWindow?
    private static var styl: UIUserInterfaceStyle { Denni.spolecne.doba.tmava ? .dark : .light }
    static func prebarvi() { okno?.overrideUserInterfaceStyle = styl }
    static func ukaz(_ o: Otazka?, _ v: Velin) {
        guard let o else { okno?.isHidden = true; okno = nil; predtim?.makeKey(); return }
        guard let s = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        if okno == nil { predtim = s.keyWindow; predtim?.endEditing(true) }
        let w = okno ?? UIWindow(windowScene: s)
        w.windowLevel = .alert
        w.overrideUserInterfaceStyle = styl
        w.rootViewController = UIHostingController(rootView: PotvrzeniUtraty(o: o, zOkna: true).zakryt(list: true).environment(\.locale, Locale(identifier: "cs_CZ")).environmentObject(v).tint(Barva.akcent))
        okno = w; w.makeKeyAndVisible()
    }
}

struct Zamceno: View {
    @EnvironmentObject var zamek: Zamek
    var body: some View {
        VStack(spacing: 22) {
            Znacka(velikost: 68).padding(.bottom, 16)
            Text("\(Soukrome.appka) je zamčený").font(.title3.weight(.semibold))
            if !zamek.chyba.isEmpty { Text(zamek.chyba).font(.subheadline).foregroundStyle(Barva.slabsi) }
            Button { Task { await zamek.odemkni() } } label: { Label("Odemknout", systemImage: "faceid") }.buttonStyle(Tlacitko(hlavni: true))
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Pozadi())
    }
}

@MainActor
final class Popredi: ObservableObject {
    static let spolecne = Popredi()
    @Published private(set) var aktivni = UIApplication.shared.applicationState == .active
    private var cekaji: [NSObjectProtocol] = []
    private init() {
        for (n, a) in [(UIApplication.didBecomeActiveNotification, true), (UIApplication.willResignActiveNotification, false)] {
            cekaji.append(NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.aktivni = a } })
        }
    }
}
private struct Zakryti: ViewModifier {
    @ObservedObject private var p = Popredi.spolecne
    func body(content: Content) -> some View {
        content.overlay { if !p.aktivni { Pozadi().overlay { Znacka(velikost: 68) } } }
    }
}
private struct Hlaska: ViewModifier {
    let list: Bool
    @EnvironmentObject var v: Velin
    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let h = v.hlaska {
                Text(Cesky.porrez(h)).font(.subheadline).multilineTextAlignment(.center).padding(.horizontal, 16).padding(.vertical, 12).background(Barva.plocha, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).shadow(color: .black.opacity(0.14), radius: 16, y: 6).padding(.horizontal, 24).padding(.top, list ? 64 : 6)
                    .onTapGesture { v.hlaska = nil }.transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: v.hlaska)
    }
}
extension View { func zakryt(list: Bool = false) -> some View { modifier(Hlaska(list: list)).modifier(Zakryti()).environment(\.bezPozadi, false) } }

struct HolySeznam: View {
    let vListu: Bool
    @State private var otevreno = false
    private var seznam: some View { Self.obsah }
    static var obsah: some View {
        NavigationStack {
            ScrollView { VStack(spacing: 0) { ForEach(0..<45, id: \.self) { i in let t = i == 0 ? "Přidat widget Hodiny, malý" : i == 44 ? "Vrátit výchozí plochu" : "Přidat \(i)"; Text(t).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading).padding(.horizontal, 16).accessibilityElement(children: .ignore).accessibilityLabel(t).accessibilityAddTraits(.isButton) } } }
                .navigationTitle("Přidat na plochu").navigationBarTitleDisplayMode(.inline)
        }
    }
    var body: some View {
        Group { if otevreno && !vListu { seznam } else { Button("Přidat na plochu") { otevreno = true }.frame(maxWidth: .infinity, maxHeight: .infinity) } }
            .sheet(isPresented: Binding(get: { otevreno && vListu }, set: { otevreno = $0 })) { seznam }
            .onAppear { HlidacStartu.spolecny.obsah() }
    }
}
