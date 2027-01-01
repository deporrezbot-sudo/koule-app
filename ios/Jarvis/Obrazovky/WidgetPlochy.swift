import SwiftUI

struct WidgetPlochy: View {
    let druh: String, siroky: Bool
    static let vse = ["hodiny", "pocasi", "dnes", "vydani", "ceka", "hokej"]
    static func ikona(_ k: String) -> (String, String) { ["ceka": ("checkmark.circle.fill", "ff453a"), "hodiny": ("clock.fill", "1c1c1e"), "pocasi": ("cloud.sun.fill", "2f8ff0"), "dnes": ("calendar", "ff3b30"), "vydani": ("play.fill", "a067f5"), "hokej": ("figure.hockey", "2367c9")][k] ?? ("square.grid.2x2.fill", "76767c") }
    static func nazev(_ k: String) -> String { ["ceka": "Čeká na tebe", "hodiny": "Hodiny", "pocasi": "Počasí", "dnes": "Kalendář", "vydani": "Další vydání", "hokej": "Hokej"][k] ?? k }
    @EnvironmentObject var v: Velin
    @ObservedObject private var pocasi = PocasiStav.spolecny
    var body: some View {
        Group { switch druh { case "ceka": ceka; case "dnes": dnes; case "hokej": hokej; case "hodiny": hodiny; case "pocasi": predpoved; case "vydani": vydani; default: Text("Tenhle widget appka nezná.").font(.footnote) } }
            .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).foregroundStyle(.white).background { pozadi }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.13), lineWidth: 0.7))
            .environment(\.colorScheme, .dark)
    }
    @ViewBuilder private var pozadi: some View {
        switch druh {
        case "pocasi": PocasiPozadi(p: platne, ted: v.ted())
        case "ceka": CekaPozadi(podoba: udaj.podoba)
        case "hodiny": Kresba.prechod(0x2a3f78, 0x0c1430)
        case "vydani": Kresba.prechod(0x5b3fc4, 0x241457)
        case "hokej": ZStack { Kresba.prechod(0x1f6fb5, 0x0b2b52); Led() }
        default: Kresba.prechod(0x25262b, 0x17181b)
        }
    }
    private func hlava(_ t: String) -> some View { Text(t).font(.plocha(13, .semibold)).opacity(0.9).lineLimit(1) }

    private var hodiny: some View {
        TimelineView(.everyMinute) { t in
            let d = Uloziste.zapnuto ? t.date : v.ted()
            VStack(alignment: .leading, spacing: 0) {
                hlava(Self.denTydne(d)); Spacer(minLength: 0)
                Text(Cas.hodiny(d)).font(.system(size: siroky ? 82 : 52, weight: .light)).monospacedDigit().contentTransition(.numericText()).animation(.snappy, value: Cas.hodiny(d)).lineLimit(1).minimumScaleFactor(0.5)
                Text(Self.datum(d, rok: siroky)).font(.plocha(siroky ? 17 : 15, .medium)).opacity(0.9).lineLimit(1)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
    static func denTydne(_ d: Date) -> String { ["Neděle", "Pondělí", "Úterý", "Středa", "Čtvrtek", "Pátek", "Sobota"][Cas.kalendar.component(.weekday, from: d) - 1] }
    static func datum(_ d: Date, rok: Bool) -> String {
        let c = Cas.kalendar.dateComponents([.day, .month, .year], from: d), m = ["ledna", "února", "března", "dubna", "května", "června", "července", "srpna", "září", "října", "listopadu", "prosince"]
        return "\(c.day ?? 1). \(m[(c.month ?? 1) - 1])" + (rok ? " \(c.year ?? 0)" : "")
    }

    private var platne: Pocasi? { pocasi.data.flatMap { $0.stav(v.ted()) == .prosle ? nil : $0 } }
    private var predpoved: some View {
        PocasiKresba(velikost: siroky ? .stredni : .maly, mesto: pocasi.mesto?.name, p: pocasi.data, ted: v.ted(), chyba: pocasi.chyba)
            .animation(.easeInOut(duration: 0.8), value: pocasi.data)
            .task { while !Task.isCancelled { await pocasi.obnov(); try? await Task.sleep(for: .seconds(60)) } }
    }

    static func vydani(_ v: Velin) -> [Udalost] { Self.vsechna(v).filter { $0.vydani(v.ted()) == .ceka && !$0.probehla(v.ted()) } }
    private static func nevyslo(_ v: Velin) -> Int { vsechna(v).filter { $0.patri(v.ted()) && $0.vydani(v.ted()) == .nevyslo }.count }
    private static func vsechna(_ v: Velin) -> [Udalost] {
        let t = v.ted(), konec = Cas.kalendar.date(byAdding: .day, value: 10, to: t) ?? t; var ids = Set<String>()
        return Set([Mrizka.klic(t), Mrizka.klic(konec)]).flatMap { v[kalendar: $0].data?.udalosti ?? [] }.filter { $0.druh == .ugc && $0.od < konec && ids.insert($0.id).inserted }.sorted { ($0.od, $0.id) < ($1.od, $1.id) }
    }
    private var vydani: some View {
        let u = Self.vydani(v), zle = Self.nevyslo(v), zna = v[kalendar: Mrizka.klic(v.ted())].data != nil
        return VStack(alignment: .leading, spacing: siroky ? 9 : 2) {
            HStack { hlava(siroky || zle == 0 ? "Další vydání" : "Vydání"); Spacer(minLength: 4); if zle > 0 { Text(siroky ? "dnes nevyšlo \(zle)" : "\(zle) nevyšlo").font(.plocha(13, .semibold)).foregroundStyle(Kresba.b(0xffb3ad)).lineLimit(1) } }
            if let x = u.first {
                if siroky { ForEach(u.prefix(3)) { x in HStack(spacing: 10) { if let s = x.stranka { IkonaPlochy(id: "stranka:" + s, strana: 24) }; Text(Self.kdy(x, v)).font(.plocha(15, .semibold)).monospacedDigit().fixedSize(); Text(Cesky.porrez(x.titulek)).font(.plocha(15)).lineLimit(1); Spacer(minLength: 0) } } }
                else {
                    Spacer(minLength: 0)
                    HStack(spacing: 8) { if let s = x.stranka { IkonaPlochy(id: "stranka:" + s, strana: 28) }; Text(Cas.hodiny(x.od)).font(.system(size: 42, weight: .light)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6) }
                    Text(Cesky.porrez(x.titulek)).font(.plocha(14, .medium)).lineLimit(1)
                    Text(Cas.den(x.od, v.ted())).font(.plocha(13)).opacity(0.9).lineLimit(1)
                }
            } else { Spacer(minLength: 0); Text(zna ? "Do deseti dnů nic nečeká." : "Kalendář teď nevím.").font(.plocha(15, .medium)).lineLimit(3) }
            Spacer(minLength: 0)
        }
    }
    private static func kdy(_ x: Udalost, _ v: Velin) -> String { (Cas.dnu(od: v.ted(), do: x.od) == 0 ? "" : Cas.den(x.od, v.ted()) + " ") + Cas.hodiny(x.od) }

    private var udaj: CekaUdaj {
        let n = v.cekaNaTebe, zna = v.spojeno && (n > 0 || v.vOkneZname), u = v.keSchvaleni
        var veci = Array(u.prefix(2)).map(StavWidgetu.Vec.init)
        for i in veci.indices { veci[i].nazev = Self.nazev(u[i]); veci[i].druh = [veci[i].druh, Cesky.jmeno(u[i].agent)].filter { !$0.isEmpty }.joined(separator: ", ") }
        return CekaUdaj(n: zna ? n : nil, veci: veci, pata: !v.spojeno ? "bez spojení" : !zna ? "okno na PC se neozvalo" : n == 0 ? "máš hotovo" : n > veci.count && !veci.isEmpty ? "a další \(n - veci.count)" : "", naPC: v.vOkne)
    }
    private var ceka: some View {
        let u = udaj
        return CekaKresba(u: u, siroky: siroky).animation(.snappy, value: u.n).allowsHitTesting(false)
    }
    static func nazev(_ o: Otazka) -> String { StavWidgetu.nazev(o) }

    private var dnes: some View {
        let vse = DilDnes.udalosti(v), u = Array(vse.prefix(siroky ? 3 : 1)), vyhrada = DilDnes.vyhrady(v).first, t = v.ted()
        return Group {
            if siroky { HStack(alignment: .top, spacing: 18) { datumDne(t).frame(width: 84, alignment: .leading); seznam(u, vse.count, vyhrada) } }
            else { VStack(alignment: .leading, spacing: 0) { datumDne(t); Spacer(minLength: 4); seznam(u, vse.count, vyhrada) } }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    private func datumDne(_ t: Date) -> some View {
        VStack(alignment: .leading, spacing: -2) {
            Text(Self.denTydne(t).uppercased()).font(.plocha(13, .bold)).foregroundStyle(Kresba.b(0xff6a5f)).lineLimit(1).minimumScaleFactor(0.8)
            Text("\(Cas.kalendar.component(.day, from: t))").font(.system(size: 44, weight: .light)).monospacedDigit().lineLimit(1)
        }
    }
    private func seznam(_ u: [Udalost], _ vse: Int, _ vyhrada: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(u) { x in
                HStack(spacing: 8) {
                    Capsule().fill(Barva.kalendare(x.druh)).frame(width: 4)
                    VStack(alignment: .leading, spacing: 0) { Text(Cesky.porrez(x.titulek)).font(.plocha(14, .semibold)); Text(Self.cas(x, v)).font(.plocha(13)).monospacedDigit().opacity(0.9) }.lineLimit(1)
                }.fixedSize(horizontal: false, vertical: true)
            }
            if let t = vyhrada ?? (u.isEmpty ? "Dnes ani zítra už nic." : nil) { Text(t).font(.plocha(u.isEmpty ? 15 : 13, u.isEmpty ? .medium : .regular)).opacity(0.9).lineLimit(u.isEmpty ? 3 : 1) }
            else if vse > u.count, !siroky || u.count < 3 { Text("a další \(vse - u.count)").font(.plocha(13)).opacity(0.9) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    static func cas(_ x: Udalost, _ v: Velin) -> String { (Cas.dnu(od: v.ted(), do: x.od) == 1 ? "zítra " : "") + (x.celyDen ? "celý den" : Cas.hodiny(x.od)) }

    static func dalsi(_ v: Velin) -> Udalost? {
        let t = v.ted(), konec = Cas.kalendar.date(byAdding: .day, value: 10, to: t) ?? t
        return Set([Mrizka.klic(t), Mrizka.klic(konec)]).flatMap { v[kalendar: $0].data?.udalosti ?? [] }.filter { $0.druh == .hokej && !$0.probehla(t) }.min { ($0.od, $0.id) < ($1.od, $1.id) }
    }
    private var hokej: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                hlava("Hokej"); Spacer(minLength: 0)
                if let h = Self.dalsi(v) {
                    Text(Cas.den(h.od, v.ted())).font(.plocha(14, .medium)).opacity(0.9).lineLimit(1)
                    Text(h.celyDen ? "celý den" : Cas.hodiny(h.od)).font(.system(size: 42, weight: .light)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    Text(h.neovereno ? "neověřeno" : h.trenink ?? h.titulek).font(.plocha(14)).lineLimit(1)
                } else { Text(v[kalendar: Mrizka.klic(v.ted())].data == nil ? "Kalendář teď nevím." : "Do deseti dnů nic.").font(.plocha(15, .medium)).lineLimit(2); Spacer(minLength: 0) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            if siroky { IkonaPlochy(id: "domena:treninky", strana: 84) }
        }
    }
    @MainActor static func slovy(_ k: String, _ v: Velin) -> String {
        switch k {
        case "ceka": return v.spojeno ? v.cekaNaTebe == 0 ? "nic nečeká" : Cesky.pocet(v.cekaNaTebe, "věc", "věci", "věcí") + (v.keSchvaleni.first.map { ", první: " + nazev($0) } ?? "") : "bez spojení"
        case "dnes": return DilDnes.udalosti(v).prefix(3).map { cas($0, v) + " " + $0.titulek }.joined(separator: ", ")
        case "hokej": return dalsi(v).map { Cas.den($0.od, v.ted()) + " " + ($0.celyDen ? "celý den" : Cas.hodiny($0.od)) + " " + $0.titulek } ?? "nic"
        case "hodiny": return Cas.hodiny(v.ted()) + ", " + denTydne(v.ted()) + " " + datum(v.ted(), rok: false)
        case "pocasi": let s = PocasiStav.spolecny; return s.mesto.map { m in m.name + ", " + (s.data.flatMap { $0.stav(v.ted()) == .prosle ? nil : "\($0.stupne) stupňů, " + Pocasi.slovo($0.kod) } ?? "nenačteno") } ?? "vyber město"
        case "vydani": return vydani(v).first.map { kdy($0, v) + " " + $0.titulek } ?? "nic nečeká"
        default: return ""
        }
    }
}

private struct Led: View {
    var body: some View {
        Canvas { g, r in
            let p = r.height * 0.62, s = CGPoint(x: r.width * 0.9, y: r.height * 0.86)
            g.stroke(Path(ellipseIn: CGRect(x: s.x - p, y: s.y - p, width: 2 * p, height: 2 * p)), with: .color(.white.opacity(0.14)), lineWidth: 3)
            g.fill(Path(ellipseIn: CGRect(x: s.x - 5, y: s.y - 5, width: 10, height: 10)), with: .color(.white.opacity(0.2)))
            g.fill(Path(CGRect(x: r.width * 0.56, y: 0, width: 5, height: r.height)), with: .color(.white.opacity(0.08)))
        }.accessibilityHidden(true)
    }
}
