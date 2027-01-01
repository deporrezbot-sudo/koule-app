import SwiftUI

struct Vec: Equatable {
    var logo: String?
    var znak = "sparkles", barva = Barva.modra

    private static func logo(_ texty: [String?]) -> String? {
        for t in texty.compactMap({ $0.map(prosty) }) { if let n = Soukrome.logaVeci.first(where: { t.contains($0.0) })?.1, Loga.obrazek(n) != nil { return n } }
        return nil
    }
    private static func prosty(_ t: String) -> String { t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ")).lowercased() }
    private static func podle(_ texty: [String?], znak: String, barva: Color) -> Vec {
        let l = logo(texty)
        return Vec(logo: l, znak: znak, barva: l.flatMap { Barva.hex(Soukrome.barvyLog[$0]) } ?? barva)
    }
    static func domena(_ id: String) -> Vec {
        let l = Soukrome.loga[id].flatMap { $0.first }.flatMap { Loga.obrazek($0) != nil ? $0 : nil }
        return Vec(logo: l, znak: Soukrome.znaky[id] ?? "square.grid.2x2.fill", barva: l.flatMap { Barva.hex(Soukrome.barvyLog[$0]) } ?? Barva.veci(id))
    }
    static func agent(_ jmeno: String) -> Vec {
        let j = prosty(jmeno), r = Soukrome.roleAgentu.first { j.contains($0.0) }
        return podle([jmeno], znak: r?.1 ?? "sparkles", barva: r.map { Barva.jmenem($0.2) } ?? Barva.fialova)
    }
    static func oblast(_ id: String, _ nazev: String?, _ barva: String?) -> Vec {
        let l = logo([nazev, id]) ?? Soukrome.loga[id]?.first.flatMap { Loga.obrazek($0) != nil ? $0 : nil }
        return Vec(logo: l, znak: Soukrome.znaky[id] ?? "folder", barva: l.flatMap { Barva.hex(Soukrome.barvyLog[$0]) } ?? Barva.hex(barva) ?? Barva.ruzova)
    }
    static func stranka(_ n: String) -> Vec { podle([n], znak: "play.rectangle.fill", barva: Barva.ruzova) }
    static func vystup(_ x: Vystup) -> Vec { podle([x.projekt, x.nazev, x.popis, x.agent.flatMap { Soukrome.bezLoga.contains($0) ? nil : $0 }], znak: x.druh == "video" ? "play.fill" : x.druh == "pdf" ? "doc.richtext.fill" : "photo.fill", barva: Barva.fialova) }
    static func vic(_ x: Vic) -> Vec { Vec(znak: x == .prace ? "checkmark.circle.fill" : x.znak, barva: Barva.veci(x.rawValue)) }
}

enum Loga {
    private static var nactene: [String: UIImage?] = [:]
    static func obrazek(_ n: String) -> UIImage? {
        if let o = nactene[n] { return o }
        let o = ["webp", "png"].lazy.compactMap { Bundle.main.path(forResource: n, ofType: $0) }.first.flatMap(UIImage.init(contentsOfFile:))
        nactene.updateValue(o, forKey: n)
        return o
    }
}

extension EnvironmentValues {
    @Entry var vec: Vec? = nil
    @Entry var bezPozadi = false
    @Entry var prostor: Namespace.ID? = nil
    @Entry var podrzeno: Binding<Bool>? = nil
}

struct LogoVeci: View {
    let vec: Vec
    var strana: CGFloat = 36
    var bila = false
    var roh: CGFloat = 0.29
    var body: some View {
        Group {
            if let n = vec.logo, let l = Loga.obrazek(n) {
                let s = Soukrome.stylLog[n] ?? ("ffffff", 0.8)
                Image(uiImage: l).resizable().interpolation(.high).scaledToFit().scaleEffect(s.1).frame(width: strana, height: strana).background(Barva.hex(s.0) ?? .white)
                    .clipShape(RoundedRectangle(cornerRadius: strana * roh, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: strana * roh, style: .continuous).strokeBorder(Barva.hrana, lineWidth: 1) }
                    .overlay { if s.0 == "ffffff", !bila { RoundedRectangle(cornerRadius: strana * roh, style: .continuous).strokeBorder(Barva.okraj, lineWidth: 1) } }
            } else { Ikona(znak: vec.znak, strana: strana, bila: bila) }
        }.accessibilityHidden(true)
    }
}

extension View {
    func vec(_ v: Vec) -> some View { environment(\.vec, v) }
    func hlavicka(_ v: Vec, _ nazev: String, _ pod: String? = nil, tecka: Color? = nil) -> some View {
        navigationTitle(nazev).navigationBarTitleDisplayMode(.inline).vec(v)
            .toolbar { ToolbarItem(placement: .principal) { HlavickaVeci(vec: v, nazev: nazev, pod: pod, tecka: tecka) } }
    }
    func rozvin(_ id: String, _ roh: CGFloat = 22) -> some View { modifier(ZdrojRozvinu(id: id, roh: roh)) }
    func rozvinuto(_ id: String) -> some View { modifier(Rozvinuto(id: id)) }
}
struct HlavickaVeci: View {
    let vec: Vec, nazev: String
    var pod: String?
    var tecka: Color?
    var body: some View {
        HStack(spacing: 10) {
            LogoVeci(vec: vec, strana: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(nazev).font(.headline).foregroundStyle(Barva.text).lineLimit(1).minimumScaleFactor(0.72)
                if let pod { HStack(spacing: 5) { if let tecka { Circle().fill(tecka).frame(width: 7, height: 7) }; Text(pod).font(.caption).foregroundStyle(Barva.slabsi).lineLimit(1) } }
            }
            Spacer(minLength: 0)
        }.frame(idealWidth: 310, maxWidth: .infinity, alignment: .leading).dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityElement(children: .ignore).accessibilityLabel(nazev).accessibilityValue(pod ?? "").accessibilityAddTraits(.isHeader)
    }
}

private struct ZdrojRozvinu: ViewModifier {
    let id: String, roh: CGFloat
    @Environment(\.prostor) private var prostor
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *), let prostor { content.matchedTransitionSource(id: id, in: prostor) { $0.clipShape(RoundedRectangle(cornerRadius: roh, style: .continuous)) } } else { content }
    }
}
private struct Rozvinuto: ViewModifier {
    let id: String
    @Environment(\.prostor) private var prostor
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *), let prostor { content.navigationTransition(.zoom(sourceID: id, in: prostor)) } else { content }
    }
}

@MainActor
final class Cesty: ObservableObject {
    @Published var dnes = NavigationPath()
    @Published var vic = NavigationPath()
    func pridej<T: Hashable>(_ x: T, _ z: Zalozka) { if z == .dnes { dnes.append(x) } else { vic.append(x) } }
}
struct Mistnost: Hashable { let jmeno: String }
struct MistnostView: View {
    let jmeno: String
    @EnvironmentObject var v: Velin
    @AppStorage private var galerie: Bool
    init(jmeno: String) { self.jmeno = jmeno; _galerie = AppStorage(wrappedValue: false, "galerie:agent:" + jmeno) }
    private var maGalerii: Bool { v.umi.contains("vystupy") || v.galerieUlozena }
    var body: some View {
        VStack(spacing: 0) {
            if maGalerii { Picker("Zobrazit", selection: $galerie) { Text("Rozhovor").tag(false); Text("Hotové věci").tag(true) }.pickerStyle(.segmented).padding(.horizontal, 16).padding(.vertical, 8) }
            Group {
                if galerie, maGalerii { Galerie(oblast: nil, vnorena: true, jen: jmeno) }
                else { ChatView(chat: jmeno.lowercased() == "jarvis" ? v.jarvis : v.chat("agent:" + jmeno), nazev: jmeno) }
            }.environment(\.bezPozadi, true)
        }.background(Pozadi()).hlavicka(.agent(jmeno), Cesky.jmeno(jmeno), pod, tecka: v.agenti.first { $0.jmeno == jmeno }.map { Barva.agenta($0.stav) })
    }
    private var pod: String {
        guard let a = v.agenti.first(where: { $0.jmeno == jmeno }) else { return "píšeš přímo" }
        if a.stav == "pracuje", let k = v.ukoly.filter({ $0.agent == jmeno && !$0.hotovy }).compactMap(\.odhad).filter({ $0 > v.ted() }).min() { return "\(a.slovo), hotovo asi \(Cas.kdy(k, v.ted()))" }
        return a.slovo + (a.dela.isEmpty ? "" : ". " + a.dela)
    }
}
extension Barva {
    static func agenta(_ s: String) -> Color { switch s { case "pracuje": return akcent; case "potrebuje_te": return pozor; case "stoji": return chyba; default: return nevim } }
}
