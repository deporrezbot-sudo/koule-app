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
                Text(Self.nazev(p, v)).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Barva.text).lineLimit(1).minimumScaleFactor(0.85).truncationMode(.tail).shadow(color: .black.opacity(0.5), radius: 2, y: 1).padding(.horizontal, 2)
                Spacer(minLength: 0)
            }.padding(.top, Self.nad).frame(width: velikost.width, height: velikost.height)
        }
    }
    @ViewBuilder private var obraz: some View {
        if let o = p.obsah {
            let m = ikona * 0.25, mezera = ikona * 0.06
            RoundedRectangle(cornerRadius: ikona * IkonaPlochy.roh, style: .continuous).fill(Color(white: 0.34).opacity(0.75))
                .overlay { VStack(alignment: .leading, spacing: mezera) { ForEach(0..<3, id: \.self) { r in HStack(spacing: mezera) { ForEach(0..<3, id: \.self) { s in if o.indices.contains(r * 3 + s) { IkonaPlochy(id: o[r * 3 + s], strana: m) } else { Color.clear.frame(width: m, height: m) } } } } } }
        } else { IkonaPlochy(id: p.id, strana: ikona).shadow(color: .black.opacity(0.4), radius: 5, y: 3).rozvin(p.id, ikona * IkonaPlochy.roh) }
    }
}

struct IkonaPlochy: View {
    let id: String, strana: CGFloat
    static let roh: CGFloat = 0.235
    @EnvironmentObject var v: Velin
    private static let barvy: [String: UInt32] = ["vic:prace": 0x8ab8ff, "vic:oblasti": 0xb99bff, "vic:souhrn": 0xffb35c, "vic:vysledky": 0x8ab8ff, "vic:email": 0x5cc8ff, "vic:rutiny": 0x63d59b, "vic:ucty": 0x63d59b, "vic:doplnek": 0x5cd6e8, "vec:platby": 0x63d59b, "domena:vyroba": 0xff7ab8, "domena:lide": 0xcbb8ff, "domena:kredity": 0xffcf5c, "domena:vypadky": 0xffb35c, "domena:schvalovani": 0xf7f5f6]
    private static let znaky = ["vic:oblasti": "photo.stack.fill", "vic:souhrn": "sun.horizon.fill", "vic:prace": "checklist", "domena:vyroba": "film.fill", "vec:schvalit": "checkmark.circle.fill", "vec:hledat": "magnifyingglass", "vec:vyuziti": "gauge.with.needle.fill"]
    var body: some View {
        let vec = ObrazDilu.vec(id, v)
        Group {
            if id == "vec:kalendar" { podklad { VStack(spacing: -strana * 0.03) { Text(Self.den(v.ted())).font(.system(size: strana * 0.17, weight: .bold)).foregroundStyle(Barva.prubeh); Text("\(Cas.kalendar.component(.day, from: v.ted()))").font(.system(size: strana * 0.52, weight: .regular)).foregroundStyle(Barva.text) } } }
            else if vec.logo.flatMap(Loga.obrazek) != nil { LogoVeci(vec: vec, strana: strana, bila: true, roh: Self.roh) }
            else {
                let c = Self.barvy[id] ?? 0xe6e1e4
                podklad { Image(systemName: Self.znaky[id] ?? vec.znak).font(.system(size: strana * 0.46, weight: .medium)).symbolRenderingMode(.monochrome).foregroundStyle(LinearGradient(colors: [Self.b(c), Self.b(c).opacity(0.78)], startPoint: .top, endPoint: .bottom)) }
            }
        }.frame(width: strana, height: strana).accessibilityHidden(true)
    }
    private func podklad<O: View>(@ViewBuilder _ o: () -> O) -> some View {
        let t = RoundedRectangle(cornerRadius: strana * Self.roh, style: .continuous)
        return t.fill(LinearGradient(colors: [Self.b(0x37323a), Self.b(0x171417)], startPoint: .top, endPoint: .bottom)).overlay { o() }.overlay { t.strokeBorder(Barva.hrana, lineWidth: 1) }.environment(\.colorScheme, .dark)
    }
    private static func b(_ v: UInt32) -> Color { Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }
    private static func den(_ d: Date) -> String { ["NE", "PO", "ÚT", "ST", "ČT", "PÁ", "SO"][Cas.kalendar.component(.weekday, from: d) - 1] }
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
            .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).padding(.horizontal, 7).frame(minWidth: 25, minHeight: 25).background(Color(red: 0.90, green: 0.16, blue: 0.14), in: Capsule())
    }
}

struct WidgetPlochy: View {
    let druh: String, siroky: Bool
    static let vse = ["hodiny", "pocasi", "dnes", "vydani", "ceka", "hokej"]
    static func nazev(_ k: String) -> String { ["ceka": "Čeká na tebe", "hodiny": "Hodiny", "pocasi": "Počasí", "dnes": "Kalendář", "vydani": "Další vydání", "hokej": "Hokej"][k] ?? k }
    @EnvironmentObject var v: Velin
    @ObservedObject private var pocasi = PocasiStav.spolecny
    var body: some View {
        Group { switch druh { case "ceka": ceka; case "dnes": dnes; case "hokej": hokej; case "hodiny": hodiny; case "pocasi": predpoved; case "vydani": vydani; default: Text("Tenhle widget appka nezná.").font(.footnote).foregroundStyle(Barva.slabsi) } }
            .padding(17).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).foregroundStyle(Barva.text).sklo(24)
    }
    private func hlava(_ t: String) -> some View { Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(Barva.slabsi).lineLimit(1) }

    private var hodiny: some View {
        TimelineView(.everyMinute) { t in
            let d = Self.cas(t.date, v)
            VStack(alignment: .leading, spacing: 0) {
                hlava(Self.denTydne(d)); Spacer(minLength: 0)
                Text(Cas.hodiny(d)).font(.system(size: siroky ? 72 : 46, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                Text(Self.datum(d, rok: siroky)).font(.system(size: siroky ? 16 : 14, weight: .medium)).foregroundStyle(Barva.slabsi).lineLimit(1)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
    private static func cas(_ d: Date, _ v: Velin) -> Date {
        return d
    }
    static func denTydne(_ d: Date) -> String { ["Neděle", "Pondělí", "Úterý", "Středa", "Čtvrtek", "Pátek", "Sobota"][Cas.kalendar.component(.weekday, from: d) - 1] }
    static func datum(_ d: Date, rok: Bool) -> String {
        let c = Cas.kalendar.dateComponents([.day, .month, .year], from: d), m = ["ledna", "února", "března", "dubna", "května", "června", "července", "srpna", "září", "října", "listopadu", "prosince"]
        return "\(c.day ?? 1). \(m[(c.month ?? 1) - 1])" + (rok ? " \(c.year ?? 0)" : "")
    }

    private var predpoved: some View {
        let ted = v.ted(), p = pocasi.data.flatMap { $0.stav(ted) == .prosle ? nil : $0 }
        return Group {
            if let m = pocasi.mesto, let p {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 0) {
                            hlava(m.name)
                            Text("\(p.stupne)°").font(.system(size: siroky ? 44 : 46, weight: .bold)).monospacedDigit().lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if siroky { VStack(alignment: .trailing, spacing: 3) { znak(p.kod, p.den, 24); Text(Pocasi.slovo(p.kod)).font(.system(size: 14, weight: .semibold)).lineLimit(1); Text(Self.rozsah(p, ted)).font(.system(size: 13)).foregroundStyle(Barva.slabsi).lineLimit(1) } }
                        else { znak(p.kod, p.den, 22) }
                    }
                    Spacer(minLength: 0)
                    if siroky { HStack(spacing: 0) { ForEach(p.dalsi(ted, 6)) { h in VStack(spacing: 4) { Text("\(Cas.kalendar.component(.hour, from: h.kdy))").foregroundStyle(Barva.slabsi); znak(h.kod, h.den, 15).frame(height: 17); Text("\(h.stupne)°").fontWeight(.semibold) }.font(.system(size: 13)).monospacedDigit().frame(maxWidth: .infinity) } } }
                    else { Text(Pocasi.slovo(p.kod)).font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8); Text(Self.rozsah(p, ted)).font(.system(size: 13)).foregroundStyle(Barva.slabsi).lineLimit(1).minimumScaleFactor(0.8) }
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    hlava(pocasi.mesto?.name ?? "Počasí"); Spacer(minLength: 0)
                    Image(systemName: "cloud.sun.fill").font(.system(size: 26)).foregroundStyle(Barva.slabsi)
                    Text(pocasi.mesto == nil ? "Vyber město" : pocasi.chyba ? "Počasí se nenačetlo" : "Načítám…").font(.system(size: 15, weight: .semibold)).lineLimit(2)
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }.task { while !Task.isCancelled { await pocasi.obnov(); try? await Task.sleep(for: .seconds(60)) } }
    }
    private func znak(_ k: Int, _ den: Bool, _ s: CGFloat) -> some View { Image(systemName: Pocasi.znak(k, den: den)).font(.system(size: s)).symbolRenderingMode(.multicolor) }
    private static func rozsah(_ p: Pocasi, _ ted: Date) -> String { p.stav(ted) == .cerstve ? "\(p.nejmin)° až \(p.nejvic)°" : "údaj z \(Cas.hodiny(p.kdy))" }

    static func vydani(_ v: Velin) -> [Udalost] { Self.vsechna(v).filter { $0.vydani(v.ted()) == .ceka && !$0.probehla(v.ted()) } }
    private static func nevyslo(_ v: Velin) -> Int { vsechna(v).filter { $0.patri(v.ted()) && $0.vydani(v.ted()) == .nevyslo }.count }
    private static func vsechna(_ v: Velin) -> [Udalost] {
        let t = v.ted(), konec = Cas.kalendar.date(byAdding: .day, value: 10, to: t) ?? t; var ids = Set<String>()
        return Set([Mrizka.klic(t), Mrizka.klic(konec)]).flatMap { v[kalendar: $0].data?.udalosti ?? [] }.filter { $0.druh == .ugc && $0.od < konec && ids.insert($0.id).inserted }.sorted { ($0.od, $0.id) < ($1.od, $1.id) }
    }
    private var vydani: some View {
        let u = Self.vydani(v), zle = Self.nevyslo(v), zna = v[kalendar: Mrizka.klic(v.ted())].data != nil
        return VStack(alignment: .leading, spacing: siroky ? 9 : 2) {
            HStack { hlava("Další vydání"); Spacer(minLength: 4); if zle > 0 { Text(siroky ? "dnes nevyšlo \(zle)" : "\(zle) nevyšlo").font(.system(size: 13, weight: .semibold)).foregroundStyle(Barva.chyba).lineLimit(1) } }
            if let x = u.first {
                if siroky { ForEach(u.prefix(3)) { x in HStack(spacing: 10) { if let s = x.stranka { IkonaPlochy(id: "stranka:" + s, strana: 24) }; Text(Self.kdy(x, v)).font(.system(size: 15, weight: .semibold)).monospacedDigit().fixedSize(); Text(x.titulek).font(.system(size: 15)).lineLimit(1); Spacer(minLength: 0) } } }
                else {
                    Spacer(minLength: 0)
                    HStack(spacing: 8) { if let s = x.stranka { IkonaPlochy(id: "stranka:" + s, strana: 28) }; Text(Cas.hodiny(x.od)).font(.system(size: 34, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6) }
                    Text(x.titulek).font(.system(size: 14, weight: .medium)).lineLimit(1)
                    Text(Cas.den(x.od, v.ted())).font(.system(size: 13)).foregroundStyle(Barva.slabsi).lineLimit(1)
                }
            } else { Spacer(minLength: 0); Text(zna ? "Do deseti dnů nic nečeká." : "Kalendář teď nevím.").font(.system(size: 15, weight: .medium)).lineLimit(3) }
            Spacer(minLength: 0)
        }
    }
    private static func kdy(_ x: Udalost, _ v: Velin) -> String { (Cas.dnu(od: v.ted(), do: x.od) == 0 ? "" : Cas.den(x.od, v.ted()) + " ") + Cas.hodiny(x.od) }

    private var ceka: some View {
        let zna = v.spojeno, u = Array(v.keSchvaleni.prefix(2)), n = v.cekaNaTebe
        return HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                hlava("Čeká na tebe"); Spacer(minLength: 0)
                Text(zna ? "\(n)" : "–").font(.system(size: 58, weight: .bold)).monospacedDigit().minimumScaleFactor(0.6).lineLimit(1).contentTransition(.numericText())
                if !siroky { Text(zna ? (n == 0 ? "nic nečeká" : u.first.map(Self.nazev) ?? "v okně na PC") : "bez spojení").font(.system(size: 13)).foregroundStyle(Barva.slabsi).lineLimit(1) }
            }.frame(maxWidth: siroky ? 92 : .infinity, maxHeight: .infinity, alignment: .leading)
            if siroky {
                VStack(alignment: .leading, spacing: 11) {
                    if !zna { radek("Bez spojení", "číslo teď nevím") }
                    else if n == 0 { radek("Nic nečeká", v.vOkneZname ? "máš hotovo" : nil) }
                    else if u.isEmpty { radek("V okně na PC", nil) }
                    else { ForEach(u) { o in radek(Self.nazev(o), [Self.druh(o), Cesky.jmeno(o.agent)].filter { !$0.isEmpty }.joined(separator: ", ")) } }
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
    }
    private func radek(_ t: String, _ p: String?) -> some View { VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 15, weight: .semibold)).lineLimit(1); if let p { Text(p).font(.system(size: 13)).foregroundStyle(Barva.slabsi).lineLimit(1) } } }
    private static func druh(_ o: Otazka) -> String { o.oVideu ? "video" : o.oKreditech ? "kredity" : "otázka" }
    static func nazev(_ o: Otazka) -> String {
        if o.oKreditech, let u = o.ucel, !u.isEmpty { return Tajne.zakryj(u) }
        let r = o.text.split(separator: "\n").first.map(String.init) ?? o.text
        let bez = ["Schválit video: ", "Schválit video "].first(where: r.hasPrefix).map { String(r.dropFirst($0.count)) } ?? r
        return Tajne.zakryj(bez.replacingOccurrences(of: "**", with: ""))
    }

    private var dnes: some View {
        let vse = DilDnes.udalosti(v), u = Array(vse.prefix(siroky ? 3 : 2)), vyhrada = DilDnes.vyhrady(v).first
        return VStack(alignment: .leading, spacing: siroky ? 8 : 7) {
            hlava(Cas.denDatum(v.ted()))
            ForEach(u) { x in
                if siroky { HStack(spacing: 10) { Text(Self.cas(x, v)).font(.system(size: 15, weight: .semibold)).monospacedDigit().fixedSize(); Text(x.titulek).font(.system(size: 15)).lineLimit(1); Spacer(minLength: 0) } }
                else { VStack(alignment: .leading, spacing: 1) { Text(Self.cas(x, v)).font(.system(size: 14, weight: .semibold)).monospacedDigit(); Text(x.titulek).font(.system(size: 13)).foregroundStyle(Barva.slabsi).lineLimit(1) } }
            }
            if let t = vyhrada ?? (u.isEmpty ? "Dnes ani zítra už nic." : nil) { Text(t).font(.system(size: 13)).foregroundStyle(Barva.slabsi).lineLimit(u.isEmpty ? 3 : 1) }
            else if vse.count > u.count { Text("a další \(vse.count - u.count)").font(.system(size: 13)).foregroundStyle(Barva.slabsi) }
            Spacer(minLength: 0)
        }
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
                    Text(Cas.den(h.od, v.ted())).font(.system(size: 14, weight: .medium)).foregroundStyle(Barva.slabsi).lineLimit(1)
                    Text(h.celyDen ? "celý den" : Cas.hodiny(h.od)).font(.system(size: 34, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    Text(h.neovereno ? "neověřeno" : h.trenink ?? h.titulek).font(.system(size: 14)).lineLimit(1)
                } else { Text(v[kalendar: Mrizka.klic(v.ted())].data == nil ? "Kalendář teď nevím." : "Do deseti dnů nic.").font(.system(size: 15, weight: .medium)).lineLimit(2); Spacer(minLength: 0) }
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

struct Knihovna: View {
    let ma: Set<String>, widgety: [NaPlose], pridej: (NaPlose) -> Void, vychozi: () -> Void
    @EnvironmentObject var v: Velin
    @Environment(\.dismiss) private var zavri
    @State private var hledam = ""
    @State private var ptaSe = false
    @State private var ikony = false
    @State private var siroke = false
    private struct Skupina: Identifiable { var nazev: String, ids: [String]; var id: String { nazev } }
    private var skupiny: [Skupina] {
        let ted = v.ted(), zKalendare = (v[kalendar: Mrizka.klic(ted)].data?.udalosti ?? []).compactMap(\.stranka)
        let stranky = Soukrome.strankyPlochy + Set(zKalendare).subtracting(Soukrome.strankyPlochy).sorted()
        let veci = ["vec:schvalit", "vec:kalendar"] + (v.umi.contains("hledani") || ma.contains("vec:hledat") ? ["vec:hledat"] : []) + Vic.vse(v).map { "vic:" + $0.rawValue } + ["vec:vyuziti"]
        let vse = [Skupina(nazev: "Stránky", ids: stranky.map { "stranka:" + $0 }), Skupina(nazev: "Jarvis", ids: veci), Skupina(nazev: "Oblasti", ids: v.domeny.map { "domena:" + $0 }),
                   Skupina(nazev: "Agenti", ids: v.agenti.map { "agent:" + $0.jmeno }), Skupina(nazev: "Pracovníci", ids: (v.pracovnici.data ?? []).map { "clovek:" + $0.jmeno }), Skupina(nazev: "Složky v galerii", ids: (v.oblasti.data ?? []).map { "oblast:" + $0.id })]
        let h = Self.prosty(hledam)
        return vse.compactMap { s in let i = h.isEmpty ? s.ids : s.ids.filter { Self.prosty(DilDnes.nazev($0, v)).contains(h) }; return i.isEmpty ? nil : Skupina(nazev: s.nazev, ids: i) }
    }
    private static func prosty(_ t: String) -> String { t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ")).trimmingCharacters(in: .whitespaces) }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(spacing: 10) { Image(systemName: "magnifyingglass").foregroundStyle(Barva.slabsi); TextField("Hledat ikonu", text: $hledam).autocorrectionDisabled().submitLabel(.search) }.padding(.horizontal, 15).frame(height: 46).background(Barva.plocha2, in: Capsule()).padding(.horizontal, 18)
                    if hledam.isEmpty {
                        volba("Co přidat", $ikony, "Widgety", "Ikony")
                        if !ikony { widgetyKPridani }
                    }
                    if ikony || !hledam.isEmpty { ForEach(skupiny) { s in
                        VStack(alignment: .leading, spacing: 10) {
                            nadpis(s.nazev)
                            radky(s.ids, po: 4, mezera: 12) { ikona($0) }.padding(.horizontal, 10)
                        }
                    }
                    }
                    if !hledam.isEmpty, skupiny.isEmpty { Text("Nic takového tu není.").foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity).padding(.vertical, 30) }
                    if hledam.isEmpty { Button("Vrátit výchozí plochu") { ptaSe = true }.buttonStyle(Textove()).frame(maxWidth: .infinity).padding(.bottom, 30) }
                }.padding(.top, 8)
            }
            .scrollDismissesKeyboard(.immediately).background(Barva.plocha.ignoresSafeArea()).foregroundStyle(Barva.text)
            .navigationTitle("Přidat na plochu").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { zavri() } } }
            .confirmationDialog("Vrátit výchozí plochu? Tvoje rozložení a složky zmizí.", isPresented: $ptaSe, titleVisibility: .visible) { Button("Vrátit výchozí", role: .destructive, action: vychozi); Button("Zpět", role: .cancel) {} }
        }.dynamicTypeSize(...DynamicTypeSize.xxLarge).task { await v.obnovPracovniky() }
    }
    private func nadpis(_ t: String) -> some View { Text(t).font(.headline).padding(.horizontal, 20).accessibilityAddTraits(.isHeader) }
    private func volba(_ nazev: String, _ co: Binding<Bool>, _ ne: String, _ ano: String) -> some View {
        Picker(nazev, selection: co) { Text(ne).tag(false); Text(ano).tag(true) }.pickerStyle(.segmented).padding(.horizontal, 18)
    }
    private func radky<O: View>(_ x: [String], po n: Int, mezera: CGFloat, @ViewBuilder _ o: @escaping (String) -> O) -> some View {
        VStack(spacing: mezera) {
            ForEach(Array(stride(from: 0, to: x.count, by: n)), id: \.self) { i in
                HStack(alignment: .top, spacing: 0) { ForEach(0..<n, id: \.self) { j in Group { if x.indices.contains(i + j) { o(x[i + j]) } else { Color.clear.frame(height: 1) } }.frame(maxWidth: .infinity) } }
            }
        }
    }
    private var widgetyKPridani: some View {
        VStack(alignment: .leading, spacing: 16) {
            volba("Velikost", $siroke, "Malé", "Široké")
            radky(WidgetPlochy.vse, po: siroke ? 1 : 2, mezera: 18) { k in
                    let s = siroke, je = widgety.contains { $0.klic == k && ($0.siroky == true) == s }
                    Button { pridej(NaPlose(id: "widget:" + k, siroky: s)) } label: {
                        VStack(spacing: 8) {
                            WidgetPlochy(druh: k, siroky: s).frame(width: s ? 330 : 156, height: 152).allowsHitTesting(false).overlay(alignment: .topTrailing) { znacka(je).offset(x: 6, y: -6) }
                            Text(WidgetPlochy.nazev(k)).font(.caption.weight(.medium))
                        }.contentShape(Rectangle())
                    }.buttonStyle(Stisk()).disabled(je).accessibilityElement(children: .ignore).accessibilityLabel("Přidat widget \(WidgetPlochy.nazev(k)), \(s ? "široký" : "malý")").accessibilityValue(je ? "už na ploše" : "").accessibilityAddTraits(.isButton)
            }.padding(.horizontal, 10)
            Text("Klepnutím se přidá na plochu. Jinou velikost stejného widgetu jen vymění.").font(.footnote).foregroundStyle(Barva.slabsi).padding(.horizontal, 20)
        }
    }
    private func ikona(_ id: String) -> some View {
        let je = ma.contains(id)
        return Button { pridej(NaPlose(id: id)) } label: {
            VStack(spacing: 6) { IkonaPlochy(id: id, strana: 60).opacity(je ? 0.5 : 1).overlay(alignment: .topTrailing) { znacka(je).offset(x: 8, y: -8) }; Text(DilDnes.nazev(id, v)).font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8) }
                .padding(.top, 8).frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(Stisk()).disabled(je).accessibilityElement(children: .ignore).accessibilityLabel("Přidat \(DilDnes.nazev(id, v))").accessibilityValue(je ? "už na ploše" : "").accessibilityAddTraits(.isButton)
    }
    private func znacka(_ je: Bool) -> some View { Image(systemName: je ? "checkmark" : "plus").font(.system(size: 12, weight: .heavy)).foregroundStyle(je ? Barva.text : Barva.naBarve).frame(width: 24, height: 24).background(je ? Barva.plocha2 : Barva.akcent, in: Circle()) }
}
