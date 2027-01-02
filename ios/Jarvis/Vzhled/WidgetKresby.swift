import SwiftUI
import UIKit


enum Kresba {
    static func pismo(_ s: CGFloat, _ v: Font.Weight = .regular) -> Font { .system(size: s > 24 ? s : max(13, min(s * 1.2, UIFontMetrics.default.scaledValue(for: s))), weight: v) }
    static func b(_ v: UInt32) -> Color { Color(.sRGB, red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }
    static func prechod(_ a: UInt32, _ c: UInt32) -> LinearGradient { LinearGradient(colors: [b(a), b(c)], startPoint: .topLeading, endPoint: .bottomTrailing) }
}


enum VelikostWidgetu { case maly, stredni, velky }

struct PocasiPozadi: View {
    let p: Pocasi?, ted: Date
    var body: some View {
        if let p { let s = p.v(ted), d = Pocasi.druh(s.kod); Obloha(druh: d, den: s.den).id("\(d.rawValue)\(s.den)").transition(.opacity) }
        else { Kresba.prechod(0x3d5f86, 0x23364f) }
    }
}

struct PocasiKresba: View {
    let velikost: VelikostWidgetu, mesto: String?, p: Pocasi?, ted: Date
    var chyba = false
    var body: some View {
        Group {
            if let mesto, let p, p.stav(ted) != .prosle { obsah(mesto, p, p.v(ted)) } else { prazdny }
        }.foregroundStyle(.white).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).shadow(color: .black.opacity(0.28), radius: 5, y: 1)
    }
    private var prazdny: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(mesto ?? "Počasí").font(Kresba.pismo(15, .semibold)).lineLimit(1); Spacer(minLength: 0)
            Image(systemName: "cloud.sun.fill").font(.system(size: 34)).symbolRenderingMode(.multicolor)
            Text(mesto == nil ? "Vyber město" : chyba ? "Počasí se nenačetlo" : p == nil ? "Načítám…" : "Čerstvé počasí teď nemám").font(Kresba.pismo(15, .semibold)).lineLimit(2).minimumScaleFactor(0.8)
        }
    }
    private func obsah(_ m: String, _ p: Pocasi, _ s: (stupne: Int, kod: Int, den: Bool)) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: -3) {
                    Text(m).font(Kresba.pismo(15, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Text(Pocasi.cislo(s.stupne)).font(.system(size: 50, weight: .light)).monospacedDigit().contentTransition(.numericText()).lineLimit(1)
                }
                if velikost != .maly {
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 3) { PocasiZnak(kod: s.kod, den: s.den, strana: 24); popis(p, s) }.padding(.top, 1)
                }
            }
            if velikost == .maly {
                Spacer(minLength: 0)
                PocasiZnak(kod: s.kod, den: s.den, strana: 19).padding(.bottom, 3)
                popis(p, s)
            } else {
                Spacer(minLength: 4)
                HStack(spacing: 0) { ForEach(p.dalsi(ted, 6)) { h in PocasiHodina(h: h).frame(maxWidth: .infinity) } }
                if velikost == .velky {
                    Rectangle().fill(.white.opacity(0.28)).frame(height: 0.7).padding(.vertical, 11)
                    PocasiDny(dny: Array(p.dny.filter { Cas.dnu(od: ted, do: $0.kdy) >= 0 }.prefix(5)), ted: ted, mezera: 8)
                }
            }
        }
    }
    @ViewBuilder private func popis(_ p: Pocasi, _ s: (stupne: Int, kod: Int, den: Bool)) -> some View {
        Text(Pocasi.slovo(s.kod)).font(Kresba.pismo(14, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
        Text(Self.rozsah(p, ted)).font(Kresba.pismo(13, .medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
    }
    static func rozsah(_ p: Pocasi, _ ted: Date) -> String { p.stav(ted) == .cerstve ? p.rozsah(ted) : "údaj z \(Cas.hodiny(p.kdy))" }
}

struct PocasiZnak: View {
    let kod: Int, den: Bool, strana: CGFloat
    var body: some View { Image(systemName: Pocasi.znak(kod, den: den)).font(.system(size: strana)).symbolRenderingMode(.multicolor).accessibilityHidden(true) }
}
struct PocasiHodina: View {
    let h: Pocasi.Hodina
    var velka = false
    var body: some View {
        VStack(spacing: velka ? 9 : 4) {
            Text("\(Cas.kalendar.component(.hour, from: h.kdy))").opacity(0.9)
            PocasiZnak(kod: h.kod, den: h.den, strana: velka ? 21 : 16).frame(height: velka ? 25 : 19)
            Text(Pocasi.cislo(h.stupne)).fontWeight(.semibold)
        }.font(Kresba.pismo(velka ? 16 : 13, .medium)).monospacedDigit().accessibilityElement(children: .combine)
    }
}
struct PocasiDny: View {
    let dny: [Pocasi.Den], ted: Date, mezera: CGFloat
    var velke = false
    var body: some View {
        let od = dny.map(\.nejmin).min() ?? 0, po = max(od + 1, dny.map(\.nejvic).max() ?? 1)
        VStack(spacing: mezera) {
            ForEach(dny) { d in
                HStack(spacing: 8) {
                    Text(Self.den(d.kdy, ted)).fixedSize().frame(width: velke ? 60 : 46, alignment: .leading)
                    PocasiZnak(kod: d.kod, den: true, strana: velke ? 20 : 16).frame(width: 30)
                    Text(Pocasi.cislo(d.nejmin)).opacity(0.85).frame(width: velke ? 44 : 38, alignment: .trailing)
                    pruh(d, od, po).frame(height: 5)
                    Text(Pocasi.cislo(d.nejvic)).frame(width: velke ? 44 : 38, alignment: .trailing)
                }.font(Kresba.pismo(velke ? 17 : 14, .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8).accessibilityElement(children: .combine)
            }
        }
    }
    private func pruh(_ d: Pocasi.Den, _ od: Int, _ po: Int) -> some View {
        GeometryReader { g in
            let c = Double(po - od), a = Double(d.nejmin - od) / c, s = max(0.06, Double(d.nejvic - d.nejmin) / c)
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.22))
                Capsule().fill(LinearGradient(colors: [Self.barva(d.nejmin), Self.barva(d.nejvic)], startPoint: .leading, endPoint: .trailing)).frame(width: g.size.width * min(1, s)).offset(x: g.size.width * min(a, 1 - s))
            }
        }
    }
    static func den(_ d: Date, _ ted: Date) -> String { Cas.dnu(od: ted, do: d) == 0 ? "Dnes" : ["ne", "po", "út", "st", "čt", "pá", "so"][Cas.kalendar.component(.weekday, from: d) - 1] }
    static func barva(_ t: Int) -> Color { Kresba.b(t < -8 ? 0x8f9dff : t < 0 ? 0x6fb7ff : t < 8 ? 0x63d8e6 : t < 15 ? 0x8fe08a : t < 22 ? 0xf7d64a : t < 29 ? 0xff9f3d : 0xff5a45) }
}

struct PocasiKulate: View {
    let p: Pocasi?, ted: Date
    var body: some View {
        if let p, p.stav(ted) != .prosle {
            let s = p.v(ted)
            VStack(spacing: 0) { Image(systemName: Pocasi.znak(s.kod, den: s.den)).font(.system(size: 17)); Text(Pocasi.cislo(s.stupne)).font(.system(size: 21, weight: .semibold)).monospacedDigit() }
                .accessibilityElement(children: .ignore).accessibilityLabel("\(s.stupne) stupňů, \(Pocasi.slovo(s.kod))")
        } else { Image(systemName: "cloud.sun").font(.system(size: 22)).accessibilityLabel("Počasí teď nevím") }
    }
}
struct PocasiObdelnik: View {
    let mesto: String?, p: Pocasi?, ted: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let mesto, let p, p.stav(ted) != .prosle {
                let s = p.v(ted)
                (Text(Image(systemName: Pocasi.znak(s.kod, den: s.den))) + Text(" \(Pocasi.cislo(s.stupne)) \(mesto)")).font(.headline)
                Text(Pocasi.slovo(s.kod)).font(.footnote); Text(PocasiKresba.rozsah(p, ted)).font(.footnote)
            } else { Text(mesto ?? "Počasí").font(.headline); Text(mesto == nil ? "Vyber město v appce." : "Teď nemám čerstvé údaje.").font(.footnote) }
        }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
    }
}


struct CekaUdaj {
    var n: Int?, veci: [StavWidgetu.Vec] = [], pata = "", pozor = false, naPC = 0, prihlasen = true
    enum Podoba { case klid, ceka, nevim }
    var podoba: Podoba { !prihlasen || n == nil ? .nevim : n == 0 ? .klid : .ceka }
    init(n: Int?, veci: [StavWidgetu.Vec], pata: String, naPC: Int) { self.n = n; self.veci = veci; self.pata = pata; self.naPC = naPC }
    init(_ s: StavWidgetu?, prihlasen: Bool, _ ted: Date) {
        self.prihlasen = prihlasen; n = prihlasen ? s?.pocet(ted) : nil
        guard let s, prihlasen else { return }
        if n != nil { veci = s.prvni ?? []; naPC = s.jenPC }
        pozor = [.chyba, .pozor].contains(s.stav(ted))
        pata = pozor ? s.veta(ted) : "stav \(s.cas(ted))"
    }
    var nadpis: String { !prihlasen ? "Otevři \(Soukrome.appka)" : n == nil ? "Nevím, co čeká" : n == 0 ? "Nic na tebe nečeká" : veci.first?.nazev ?? (naPC > 0 ? "V okně na PC" : "Čeká na tebe") }
    var podtitul: String { !prihlasen ? "Bez přihlášení nic nevím." : pata }
}

struct CekaPozadi: View {
    let podoba: CekaUdaj.Podoba
    @Environment(\.colorScheme) private var schema
    var body: some View {
        let t = schema == .dark
        ZStack {
            switch podoba {
            case .klid: t ? Kresba.prechod(0x14483a, 0x0a211b) : Kresba.prechod(0xdcf6ea, 0xb5e6d0)
            case .ceka: t ? Kresba.prechod(0xc31824, 0x5c0911) : Kresba.prechod(0xffe3e0, 0xffbcb9)
            case .nevim: t ? Kresba.prechod(0x2c2f35, 0x17181b) : Kresba.prechod(0xf0f1f4, 0xd5d8df)
            }
            RadialGradient(colors: [.white.opacity(t ? 0.14 : 0.5), .clear], center: .topLeading, startRadius: 0, endRadius: 190)
        }.id("\(podoba)\(t)").transition(.opacity)
    }
}

struct CekaZnak: View {
    let podoba: CekaUdaj.Podoba, plne: Bool, strana: CGFloat
    @Environment(\.colorScheme) private var schema
    var body: some View {
        let t = schema == .dark, kruh: Color = podoba == .ceka ? (t ? .white : Kresba.b(0xc81522)) : podoba == .klid ? Kresba.b(t ? 0x3ddc97 : 0x14805a) : Kresba.b(t ? 0x8a8f99 : 0x626874)
        let uvnitr: Color = podoba == .ceka ? (t ? Kresba.b(0xc31824) : .white) : podoba == .klid ? (t ? Kresba.b(0x07251b) : .white) : (t ? Kresba.b(0x17181b) : .white)
        Image(systemName: podoba == .ceka ? "exclamationmark" : podoba == .klid ? "checkmark" : "questionmark").font(.system(size: strana * (podoba == .ceka ? 0.66 : 0.5), weight: .heavy))
            .contentTransition(.symbolEffect(.replace)).foregroundStyle(plne ? uvnitr : .white).frame(width: strana, height: strana)
            .background { if plne { Circle().fill(kruh).shadow(color: kruh.opacity(t ? 0.35 : 0.2), radius: 9) } else { Circle().stroke(.white, lineWidth: 2) } }.accessibilityHidden(true)
    }
}

struct CekaKresba: View {
    let u: CekaUdaj, siroky: Bool
    var plne = true, mikrofon = false
    @Environment(\.colorScheme) private var schema
    private var text: Color { !plne || schema == .dark ? .white : Kresba.b(u.podoba == .ceka ? 0x3d0509 : u.podoba == .klid ? 0x06261b : 0x1b1d22) }
    var body: some View {
        Group { if siroky { sirka } else { ctverec } }.foregroundStyle(text).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    private func cislo(_ s: CGFloat) -> some View { Text("\(min(u.n ?? 0, 99))").font(.system(size: s, weight: .bold, design: .rounded)).monospacedDigit().contentTransition(.numericText()).lineLimit(1) }
    private var ctverec: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) { CekaZnak(podoba: u.podoba, plne: plne, strana: u.podoba == .ceka ? 46 : 54); Spacer(minLength: 4); if u.podoba == .ceka { cislo(48) } }
            Spacer(minLength: 4)
            if u.podoba == .ceka { Text("Čeká na tebe").font(Kresba.pismo(13, .semibold)).opacity(0.9).lineLimit(1) }
            nadpis(u.podoba == .ceka ? 15 : 17, 2)
            if u.podoba != .ceka || u.pozor { pata }
        }
    }
    private func nadpis(_ s: CGFloat, _ radku: Int) -> some View { Text(u.nadpis).font(Kresba.pismo(s, .semibold)).lineLimit(radku).minimumScaleFactor(0.85).privacySensitive(u.podoba == .ceka && !u.veci.isEmpty) }
    @ViewBuilder private var pata: some View {
        if !u.podtitul.isEmpty { HStack(spacing: 4) { if u.pozor { Image(systemName: "exclamationmark.triangle.fill") }; Text(u.podtitul) }.font(Kresba.pismo(13, u.pozor ? .semibold : .regular)).monospacedDigit().opacity(0.9).lineLimit(1).minimumScaleFactor(0.75) }
    }
    private var sirka: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                if u.podoba == .ceka { HStack(spacing: 9) { CekaZnak(podoba: .ceka, plne: plne, strana: 46); cislo(44).minimumScaleFactor(0.6) } } else { CekaZnak(podoba: u.podoba, plne: plne, strana: mikrofon ? 54 : 70) }
                Spacer(minLength: 0)
                if mikrofon {
                    Link(destination: StavWidgetu.hlas) { Image(systemName: "mic.fill").font(.system(size: 19, weight: .semibold)).foregroundStyle(text).frame(width: 46, height: 46).background(text.opacity(0.16), in: Circle()) }.accessibilityLabel("Mluvit s Porrezem")
                }
            }.frame(width: 100, alignment: .leading).frame(maxHeight: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 0) {
                if u.podoba == .ceka {
                    Text("Čeká na tebe").font(Kresba.pismo(13, .semibold)).opacity(0.9).padding(.bottom, 5)
                    if u.veci.isEmpty { nadpis(17, 2) }
                    ForEach(u.veci.prefix(2), id: \.id) { v in
                        Link(destination: v.odkaz) {
                            VStack(alignment: .leading, spacing: 1) { Text(v.nazev).font(Kresba.pismo(15, .semibold)).privacySensitive(); Text(v.druh).font(Kresba.pismo(13)).opacity(0.9) }.lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        }.padding(.bottom, 6)
                    }
                    Spacer(minLength: 0); pata
                } else { Spacer(minLength: 0); nadpis(20, 2); pata.padding(.top, 3); Spacer(minLength: 0) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}
