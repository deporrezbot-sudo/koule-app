import SwiftUI

struct VecNaPlose: View {
    let p: NaPlose, ikona: CGFloat, velikost: CGSize
    var uprava = false
    var cil = false
    @EnvironmentObject var v: Velin
    static let nad: CGFloat = 6
    static func nazev(_ p: NaPlose, _ v: Velin) -> String { p.slozka ? p.nazev ?? "Složka" : p.widget ? WidgetPlochy.nazev(p.klic) : DilDnes.nazev(p.id, v) }
    var body: some View {
        if p.widget { WidgetPlochy(druh: p.klic, siroky: p.siroky == true).frame(width: velikost.width, height: velikost.height) }
        else {
            VStack(spacing: 6) {
                obraz.frame(width: ikona, height: ikona)
                    .background { if cil { RoundedRectangle(cornerRadius: ikona * 0.3, style: .continuous).fill(Barva.text.opacity(0.28)).padding(-9) } }
                    .overlay(alignment: .topTrailing) { if !uprava, let o = OdznakPlochy.pro(p, v) { Odznacek(o: o).offset(x: 9, y: -9) } }
                Text(Self.nazev(p, v)).font(.plocha(13, .medium)).foregroundStyle(Barva.text).lineLimit(1).truncationMode(.tail).shadow(color: .black.opacity(0.35), radius: 2, y: 1).padding(.horizontal, 2)
                Spacer(minLength: 0)
            }.padding(.top, Self.nad).frame(width: velikost.width, height: velikost.height)
        }
    }
    @ViewBuilder private var obraz: some View {
        if let o = p.obsah {
            let m = ikona * 0.25, mezera = ikona * 0.06
            RoundedRectangle(cornerRadius: ikona * IkonaPlochy.roh, style: .continuous).fill(Color(white: 0.34).opacity(0.75))
                .overlay { VStack(alignment: .leading, spacing: mezera) { ForEach(0..<3, id: \.self) { r in HStack(spacing: mezera) { ForEach(0..<3, id: \.self) { s in if o.indices.contains(r * 3 + s) { IkonaPlochy(id: o[r * 3 + s], strana: m) } else { Color.clear.frame(width: m, height: m) } } } } } }
        } else { IkonaPlochy(id: p.id, strana: ikona).rozvin(p.id, ikona * IkonaPlochy.roh) }
    }
}

struct IkonaPlochy: View {
    let id: String, strana: CGFloat
    static let roh = DlazdiceLoga.roh
    @EnvironmentObject var v: Velin
    static let barvy: [String: String] = ["vic:prace": "5e5ce6", "vic:oblasti": "a067f5", "vic:souhrn": "ff9f0a", "vic:vysledky": "20a8bd", "vic:email": "0a84ff", "vic:rutiny": "7d951c", "vic:ucty": "30b859", "vic:doplnek": "96694a", "vec:platby": "30b859", "vec:hledat": "8e8e93", "vic:nastaveni": "8e8e93", "vec:schvalit": "ff453a", "vec:ugc": "ff2d78", "vec:agenti": "6e5bff",
        "domena:vyroba": "d12d8a", "domena:lide": "b04fc8", "domena:kredity": "c98a10", "domena:vypadky": "e06a1e", "domena:schvalovani": "4f9a7a"]
    private static let znaky = ["vic:oblasti": "photo.stack.fill", "vic:souhrn": "sun.horizon.fill", "vic:prace": "checklist", "domena:vyroba": "film.fill", "vec:schvalit": "checkmark.circle.fill", "vec:hledat": "magnifyingglass", "vec:agenti": "person.3.fill", "vec:vyuziti": "gauge.with.needle.fill"]
    var body: some View {
        if id == "vec:kalendar" {
            DlazdiceLoga(obsah: .prazdno, strana: strana, barva: .white)
                .overlay { VStack(spacing: -strana * 0.05) { Text(Self.den(v.ted())).font(.system(size: strana * 0.2, weight: .semibold)).foregroundStyle(Color(red: 1, green: 0.23, blue: 0.19)); Text("\(Cas.kalendar.component(.day, from: v.ted()))").font(.system(size: strana * 0.6, weight: .regular)).foregroundStyle(.black) } }
                .environment(\.colorScheme, .dark).accessibilityHidden(true)
        } else {
            let x = ObrazDilu.vec(id, v)
            LogoVeci(vec: Vec(logo: x.logo, znak: Self.znaky[id] ?? x.znak, barva: Barva.hex(Self.barvy[id]) ?? x.barva), strana: strana)
        }
    }
    private static func den(_ d: Date) -> String { ["ne", "po", "út", "st", "čt", "pá", "so"][Cas.kalendar.component(.weekday, from: d) - 1] }
}

enum OdznakPlochy: Equatable {
    case cislo(Int), hori
    @MainActor static func pro(_ p: NaPlose, _ v: Velin) -> OdznakPlochy? {
        guard v.spojeno else { return nil }
        if let o = p.obsah {
            let x = o.compactMap { pro(NaPlose(id: $0), v) }
            if x.contains(.hori) { return .hori }
            let n = x.reduce(0) { if case .cislo(let c) = $1 { return $0 + c }; return $0 }
            return n > 0 ? .cislo(n) : nil
        }
        let ted = v.ted()
        func cerstve(_ k: Date?) -> Bool { k.map { ted.timeIntervalSince($0) < 900 } ?? false }
        switch p.druh {
        case "domena": return v.zdravi.data?.domeny.first { $0.id == p.klic }.flatMap { !$0.ztisena(ted) && v.stav($0) == .chyba ? .hori : nil }
        case "stranka":
            let z = v[kalendar: Mrizka.klic(ted)]
            guard z.chyba == nil, !z.pcSpi, cerstve(z.kdy), let u = z.data?.udalosti else { return nil }
            return u.contains { $0.stranka == p.klic && $0.patri(ted) && $0.vydani(ted) == .nevyslo } ? .hori : nil
        default:
            switch p.id {
            case "vec:ugc": let n = (v.strankyUgc.data ?? []).reduce(0) { $0 + $1.ceka.count }; return n > 0 && cerstve(v.strankyUgc.kdy) ? .cislo(n) : nil
            case "vec:agenti": return v.agentiZive && v.agenti.contains { $0.stav == "stoji" } ? .hori : nil
            case "vec:schvalit": return v.cekaNaTebe > 0 ? .cislo(v.cekaNaTebe) : nil
            case "vic:email": return v.emaily.chyba == nil && cerstve(v.emaily.kdy) ? v.emaily.data.flatMap { $0.isEmpty ? nil : .cislo($0.count) } : nil
            case "vic:rutiny": return v.rutiny.chyba == nil && cerstve(v.rutiny.kdy) && v.rutiny.data?.contains { $0.stav == .chyba } == true ? .hori : nil
            default: return nil
            }
        }
    }
    @MainActor static func slovy(_ p: NaPlose, _ v: Velin) -> String {
        if p.widget { return WidgetPlochy.slovy(p.klic, v) }
        switch pro(p, v) { case .cislo(let n)?: return "čeká \(n)"; case .hori?: return "hoří"; case nil: return p.obsah.map { Cesky.pocet($0.count, "věc", "věci", "věcí") } ?? "" }
    }
}
private struct Odznacek: View {
    let o: OdznakPlochy
    var body: some View {
        Group { switch o { case .cislo(let n): Text("\(min(n, 99))").monospacedDigit().contentTransition(.numericText()); case .hori: Text("!") } }
            .font(.plocha(15, .semibold)).foregroundStyle(.white).padding(.horizontal, 7).frame(minWidth: 25, minHeight: 25).background(Color(red: 0.90, green: 0.16, blue: 0.14), in: Capsule())
    }
}

@MainActor
final class UzNaPlose: ObservableObject {
    @Published private(set) var ma: Set<String> = []
    @Published private(set) var widgety: [NaPlose] = []
    func nastav(_ p: Plocha) {
        let i = p.ids, w = p.vse.filter(\.widget)
        if i != ma { ma = i }
        if w != widgety { widgety = w }
    }
}

struct Knihovna: View {
    @ObservedObject var uz: UzNaPlose
    private var ma: Set<String> { uz.ma }
    private var widgety: [NaPlose] { uz.widgety }
    let v: Velin, pridej: (NaPlose) -> Void, vychozi: () -> Void, zavri: () -> Void
    @State private var hledam = ""
    @State private var ptaSe = false
    @State private var vse: [Skupina] = []
    private struct Polozka: Identifiable, Equatable { var id: String, nazev: String, vec: Vec }
    private struct Skupina: Identifiable, Equatable { var nazev: String, polozky: [Polozka]; var id: String { nazev } }
    private var skupiny: [Skupina] {
        let h = Self.prosty(hledam)
        return h.isEmpty ? vse : vse.compactMap { s in let p = s.polozky.filter { Self.prosty($0.nazev).contains(h) }; return p.isEmpty ? nil : Skupina(nazev: s.nazev, polozky: p) }
    }
    private func spocitej() {
        let ted = v.ted(), zKalendare = (v[kalendar: Mrizka.klic(ted)].data?.udalosti ?? []).compactMap(\.stranka)
        let stranky = Soukrome.strankyPlochy + Set(zKalendare + (v.strankyUgc.data ?? []).map(\.nazev)).filter { x in !Soukrome.strankyPlochy.contains { StrankaUgc.stejna($0, x) } }.sorted()
        let veci = (v.naPlochu.contains("@ugc") ? ["vec:ugc"] : []) + (v.naPlochu.contains("@agenti") ? ["vec:agenti"] : []) + ["vec:schvalit", "vec:kalendar"] + (v.umi.contains("hledani") || ma.contains("vec:hledat") ? ["vec:hledat"] : []) + Vic.vse(v).map { "vic:" + $0.rawValue } + ["vec:vyuziti"]
        let nove: [(nazev: String, ids: [String])] = [("Stránky", stranky.map { "stranka:" + $0 }), ("Porrez", veci), ("Oblasti", v.domeny.map { "domena:" + $0 }),
                   ("Agenti", v.agenti.map { "agent:" + $0.jmeno }), ("Pracovníci", (v.pracovnici.data ?? []).map { "clovek:" + $0.jmeno }), ("Složky v galerii", (v.oblasti.data ?? []).map { "oblast:" + $0.id })]
        let n = nove.filter { !$0.ids.isEmpty }.map { s in Skupina(nazev: s.nazev, polozky: s.ids.map { Polozka(id: $0, nazev: DilDnes.nazev($0, v), vec: ObrazDilu.vec($0, v)) }) }
        if n != vse { vse = n }
    }
    private static func prosty(_ t: String) -> String { t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ")).trimmingCharacters(in: .whitespaces) }
    var body: some View {
            VStack(spacing: 0) {
                hlavicka
                pole
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        if hledam.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                skupina("Widgety", WidgetPlochy.vse, id: \.self) { widget($0) }
                                Text("Každý widget je na ploše jednou. Druhá velikost ho vymění.").font(.footnote).foregroundStyle(Barva.slabsi).padding(.horizontal, 16)
                            }
                        }
                        ForEach(skupiny) { s in skupina(s.nazev, s.polozky, id: \.id) { ikona($0) } }
                        if !hledam.isEmpty, skupiny.isEmpty { Text("Nic takového tu není.").foregroundStyle(Barva.slabsi).padding(.horizontal, 16) }
                        if hledam.isEmpty {
                            Button { ptaSe = true } label: { Text("Vrátit výchozí plochu").frame(maxWidth: .infinity, minHeight: 52, alignment: .leading).padding(.horizontal, 16).background(Barva.plocha2, in: RoundedRectangle(cornerRadius: 20, style: .continuous)).contentShape(Rectangle()) }.buttonStyle(.plain)
                        }
                    }.padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 32)
                }.scrollDismissesKeyboard(.immediately)
            }
            .background(Barva.plocha.ignoresSafeArea()).foregroundStyle(Barva.text)
            .confirmationDialog("Vrátit výchozí plochu? Tvoje rozložení a složky zmizí.", isPresented: $ptaSe, titleVisibility: .visible) { Button("Vrátit výchozí", role: .destructive, action: vychozi); Button("Zpět", role: .cancel) {} }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge).onAppear(perform: spocitej).task { await v.obnovPracovniky(); spocitej() }
    }
    private var hlavicka: some View {
        ZStack {
            Text("Přidat na plochu").font(.headline).accessibilityAddTraits(.isHeader).accessibilityIdentifier("vyber-nadpis")
            HStack { Spacer(); Button { zavri() } label: { Text("Hotovo").font(.body.weight(.semibold)).foregroundStyle(Barva.akcent).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain) }
        }.padding(.horizontal, 20).padding(.top, 14)
    }
    private var pole: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Barva.slabsi).accessibilityHidden(true)
            TextField("Hledat ikonu", text: $hledam, prompt: Text("Hledat ikonu").foregroundStyle(Barva.slabsi)).autocorrectionDisabled().submitLabel(.search)
            if !hledam.isEmpty { Button { hledam = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Barva.slabsi).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("Smazat hledání") }
        }
        .font(.body).padding(.leading, 14).padding(.trailing, hledam.isEmpty ? 14 : 0).frame(minHeight: 44)
        .background(Barva.plocha2, in: Capsule()).padding(.horizontal, 16).padding(.vertical, 8)
    }
    private func skupina<P, I: Hashable, R: View>(_ n: String, _ co: [P], id: KeyPath<P, I>, @ViewBuilder _ radek: @escaping (P) -> R) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(n).font(.headline).padding(.horizontal, 16).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { ForEach(co, id: id) { radek($0) } }.padding(.vertical, 4).background(Barva.plocha2, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }
    private func widget(_ k: String) -> some View {
        let n = WidgetPlochy.nazev(k), (znak, barva) = WidgetPlochy.ikona(k)
        return HStack(spacing: 12) {
            DlazdiceLoga(obsah: .znak(znak), strana: 40, barva: Barva.hex(barva) ?? .gray)
            Text(n).font(.body.weight(.medium)).lineLimit(1).minimumScaleFactor(0.85)
            Spacer(minLength: 4)
            ForEach([false, true], id: \.self) { s in
                let je = widgety.contains { $0.klic == k && ($0.siroky == true) == s }
                tlacitko(je ? "✓" : s ? "Široký" : "Malý", je: je) { pridej(NaPlose(id: "widget:" + k, siroky: s)) }
                    .accessibilityLabel("Přidat widget \(n), \(s ? "široký" : "malý")").accessibilityValue(je ? "už na ploše" : "")
            }
        }.padding(.horizontal, 16).padding(.vertical, 6)
    }
    private func ikona(_ p: Polozka) -> some View {
        let je = ma.contains(p.id), n = p.nazev
        return HStack(spacing: 12) {
            LogoVeci(vec: p.vec, strana: 40)
            Text(n).font(.body.weight(.medium)).lineLimit(1)
            Spacer(minLength: 4)
            tlacitko(je ? "✓" : "Přidat", je: je) { pridej(NaPlose(id: p.id)) }.accessibilityLabel("Přidat \(n)").accessibilityValue(je ? "už na ploše" : "")
        }.padding(.horizontal, 16).padding(.vertical, 6)
    }
    private func tlacitko(_ t: String, je: Bool, _ a: @escaping () -> Void) -> some View {
        Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(je ? Barva.slabsi : Barva.text).frame(minWidth: 44, minHeight: 30)
            .padding(.horizontal, 12).padding(.vertical, 2).background(Color.white.opacity(je ? 0.05 : 0.13), in: Capsule())
            .frame(minHeight: 44).contentShape(Rectangle())
            .onTapGesture { if !je { a() } }
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityAction { if !je { a() } }
    }
}
