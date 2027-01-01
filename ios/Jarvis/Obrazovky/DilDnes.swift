import SwiftUI

struct DilDnes: View {
    let d: Dil
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo
    var body: some View {
        switch d.id {
        case "vec:ceka": if d.velikost == .velka { KartaCeka() } else { mala }
        case "vec:kalendar" where d.velikost == .velka: DenPoHodinach()
        case "vec:platby" where d.velikost == .velka: VStack(spacing: 0) { ForEach(platby) { u in if u.id != platby.first?.id { Divider().padding(.leading, 66) }; Radek(znak: "creditcard", nazev: u.sluzba, pod: u.platba.map { "Platba \(Cas.den($0, v.ted()).lowercased())" }) } }.sklo()
        default: if d.velikost == .velka { velka } else { mala }
        }
    }
    static func jeCo(_ d: Dil, _ v: Velin) -> Bool {
        switch d.id {
        case "vec:ceka": return v.cekaNaTebe > 0
        case "vec:platby": return !Self.blizke(v).isEmpty
        case "vec:kalendar": return d.velikost != .velka || !DilDnes.osa(v).prazdna
        case _ where d.druh == "vic": return Vic(rawValue: d.klic) != nil
        default: return ["domena", "vec", "clovek", "stranka", "oblast"].contains(d.druh)
        }
    }
    static func nazev(_ id: String, _ v: Velin) -> String {
        let d = Dil(id: id, velikost: .mala), k = d.klic
        switch d.druh {
        case "domena": return Soukrome.kratce[k] ?? Cesky.porrez(v.zdravi.data?.domeny.first { $0.id == k }?.nazev ?? k)
        case "vic": return Vic(rawValue: k)?.kratce ?? k
        case "oblast": return Cesky.porrez(v.oblasti.data?.first { $0.id == k }?.nazev ?? k)
        case "vec": return ["ugc": "UGC", "agenti": "Agenti", "ceka": "Čeká na tebe", "kalendar": "Kalendář", "platby": "Platby", "vyuziti": "Využití", "schvalit": "Schválit", "hledat": "Hledat"][k] ?? k
        case "stranka": return Soukrome.kratce[k] ?? StrankaUgc.najdi(k, v.strankyUgc.data)?.nazev ?? k
        case "agent": return Soukrome.kratce[k] ?? Cesky.jmeno(k)
        default: return k
        }
    }

    private var domena: Domena? { d.druh == "domena" ? v.zdravi.data?.domeny.first { $0.id == d.klic } : nil }
    private var mala: some View {
        Group {
            if d.velikost == .mala {
                VStack(spacing: 7) {
                    ikona(56, zdroj: true).shadow(color: Barva.stin, radius: 6, y: 4)
                    Text(Self.nazev(d.id, v)).font(.footnote.weight(.medium)).lineLimit(1).minimumScaleFactor(0.78)
                }.padding(.top, 8).padding(.bottom, 3)
            } else {
                HStack(spacing: 11) {
                    ikona(40)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Self.nazev(d.id, v)).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        if let h = hodnota { Text(h).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(3).minimumScaleFactor(0.85).multilineTextAlignment(.leading) }
                    }
                    Spacer(minLength: 0)
                }.padding(12).frame(maxHeight: .infinity).sklo(22)
            }
        }
        .foregroundStyle(Barva.text).frame(maxWidth: .infinity)
        .contentShape(Rectangle()).accessibilityElement(children: .ignore).accessibilityLabel(Self.nazev(d.id, v)).accessibilityValue(popis)
    }
    private var popis: String {
        guard let x = domena else { return hodnota ?? "" }
        let s = v.stav(x); return (x.ztisena(v.ted()) ? "ztišeno, " : "") + s.slovo + (s == .ok ? "" : ", " + Cesky.porrez(duvod(x, s, v.ted())))
    }
    private func ikona(_ strana: CGFloat, zdroj: Bool = false) -> some View {
        let s = domena.map { v.stav($0) } ?? .ok, t = domena?.ztisena(v.ted()) ?? false
        return Group {
            if d.id == "vec:ceka" { Text("\(v.cekaNaTebe)").font(.system(size: strana * 0.42, weight: .bold)).monospacedDigit().foregroundStyle(Barva.naBarve).frame(width: strana, height: strana).background(Barva.hlavni, in: RoundedRectangle(cornerRadius: strana * DlazdiceLoga.roh, style: .continuous)) }
            else if zdroj { ObrazDilu(id: d.id, strana: strana).rozvin(d.id, strana * DlazdiceLoga.roh) }
            else { ObrazDilu(id: d.id, strana: strana) }
        }
        .saturation(s == .nevim ? 0.2 : 1).opacity(s == .nevim ? 0.5 : 1)
        .overlay(alignment: .topTrailing) {
            if t { znacka("bell.slash.fill", Barva.slabsi, Barva.plocha) }
            else if v.spojeno, s == .chyba { znacka("exclamationmark", Barva.naBarve, Barva.chyba) }
            else if v.spojeno, s == .pozor { znacka("exclamationmark", Barva.text, Barva.plocha) }
            else if v.spojeno, s == .nevim { znacka("questionmark", Barva.slabsi, Barva.plocha) }
        }
    }
    private func znacka(_ z: String, _ barva: Color, _ pod: Color) -> some View {
        Image(systemName: z).font(.system(size: 11, weight: .heavy)).foregroundStyle(barva).frame(width: 21, height: 21).background(pod, in: Circle()).overlay { Circle().strokeBorder(Barva.plocha, lineWidth: 1.5) }.shadow(color: Barva.stin, radius: 2, y: 1).offset(x: 7, y: -7)
    }
    private var hodnota: String? {
        let k = d.klic
        switch d.druh {
        case "domena": return domena.map { Cesky.porrez(duvod($0, v.stav($0), v.ted())) }
        case "vic": return Vic(rawValue: k)?.hodnota(v)
        case "oblast": return v.oblasti.data?.first { $0.id == k }.map { $0.neprectene > 0 ? Cesky.pocet($0.neprectene, "nová", "nové", "nových") : "nic nového" }
        case "clovek": return v.pracovnici.data?.first { $0.jmeno == k }.map { p in v.dnes(p).map { "dnes \(Cesky.pocet($0, "video", "videa", "videí"))" } ?? "dnešek nevím" }
        case "stranka": return kalendar(k).first.map { "další " + cas($0) } ?? "dnes ani zítra nic"
        default:
            switch k { case "ceka": return v.cekaNaTebe == 0 ? "nic nečeká" : Cesky.pocet(v.cekaNaTebe, "věc", "věci", "věcí")
            case "kalendar": return kalendar(nil).first.map { cas($0) + " " + Cesky.porrez($0.titulek) } ?? "dnes ani zítra nic"
            case "platby": return platby.first.map { "\($0.sluzba) \($0.platba.map { Cas.den($0, v.ted()).lowercased() } ?? "")" } ?? "do 3 dnů žádná"
            case "vyuziti": return v.vyuziti.isEmpty ? "nezjištěno" : v.vyuziti.map { "\($0.id.uppercased()): \($0.tyden.map { "\($0) %" } ?? "?")" }.joined(separator: ", ")
            default: return nil }
        }
    }

    @ViewBuilder private var velka: some View {
        switch d.id {
        case "vic:prace":
            let u = v.ukoly.filter { !$0.hotovy }.prefix(3)
            karta { ForEach(Array(u)) { x in HStack { Text(Cesky.nelamat(x.text)).lineLimit(1); Spacer(minLength: 8); if let p = x.procent { Text("\(p) %").monospacedDigit().foregroundStyle(Barva.slabsi) } } } ; if u.isEmpty { Text("Žádný rozdělaný úkol").foregroundStyle(Barva.slabsi) } }
        case "vec:vyuziti": VyuzitiUctu().allowsHitTesting(false)
        case "domena:lide" where v.pracovnici.data?.isEmpty == false:
            karta { ForEach(v.pracovnici.data ?? []) { p in HStack { Text(p.jmeno); Spacer(minLength: 8); Text(v.dnes(p).map { "dnes \($0)" } ?? "nevím").monospacedDigit().foregroundStyle(Barva.slabsi) } } }
        case _ where d.druh == "stranka": seznam(kalendar(d.klic), prazdne: "Dnes ani zítra nic")
        default: karta { if let h = hodnota { Text(h).foregroundStyle(domena.map { v.stav($0) == .ok } ?? true ? Barva.slabsi : Barva.text).lineLimit(4).multilineTextAlignment(.leading) } }
        }
    }
    private func karta<O: View>(@ViewBuilder _ o: () -> O) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ikona(40)
            VStack(alignment: .leading, spacing: 7) { Text(Self.nazev(d.id, v)).font(.body.weight(.semibold)); o().font(.subheadline) }.frame(maxWidth: .infinity, alignment: .leading)
        }.foregroundStyle(Barva.text).padding(18).sklo().contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
    private func seznam(_ u: [Udalost], prazdne: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if d.id != "vec:kalendar" { HStack(spacing: 12) { ikona(40); Text(Self.nazev(d.id, v)).font(.body.weight(.semibold)) }.padding(.top, 14).padding(.bottom, 4) }
            if u.isEmpty { Text(prazdne).foregroundStyle(Barva.slabsi).padding(.vertical, 16) }
            ForEach(u.prefix(3)) { x in
                if x.id != u.first?.id { Divider() }
                (pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 14))) {
                    Text(cas(x)).monospacedDigit().fontWeight(.semibold).lineLimit(1).fixedSize()
                    logo(x)
                    Text(Cesky.nelamat(x.titulek)).lineLimit(pismo.isAccessibilitySize ? 2 : 1)
                    if !pismo.isAccessibilitySize { Spacer(minLength: 0) }
                    if x.neovereno { Text("neověřeno").font(.subheadline).foregroundStyle(Barva.slabsi) }
                    else if let k = zaKolik(x) { Text(k).font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(1).fixedSize() }
                }.padding(.vertical, 10).frame(minHeight: 54).accessibilityElement(children: .combine)
            }
        }.font(.body).foregroundStyle(Barva.text).padding(.horizontal, 18).frame(maxWidth: .infinity, alignment: .leading).sklo().contentShape(Rectangle())
    }
    private func logo(_ x: Udalost) -> some View { LogoVeci(vec: x.stranka.map(Vec.stranka) ?? (x.druh == .hokej ? Vec.domena("treninky") : Vec(znak: "calendar")), strana: 34) }
    private func zaKolik(_ x: Udalost) -> String? {
        guard !x.celyDen, x.od > v.ted(), Cas.dnu(od: v.ted(), do: x.od) == 0 else { return nil }
        return Self.zaKolik(x.od, v.ted())
    }
    static func zaKolik(_ d: Date, _ ted: Date) -> String {
        let s = d.timeIntervalSince(ted)
        return s < 3570 ? "za \(max(1, Int((s / 60).rounded()))) min" : "za \(Int((s / 3600).rounded())) h"
    }
    private func cas(_ x: Udalost) -> String { (Cas.dnu(od: v.ted(), do: x.od) == 1 ? "zítra " : "") + (x.celyDen ? "celý den" : Cas.hodiny(x.od)) }
    static func udalosti(_ v: Velin) -> [Udalost] {
        let ted = v.ted(), zitra = Cas.kalendar.date(byAdding: .day, value: 1, to: ted) ?? ted
        return vsechny(v).filter { !$0.probehla(ted) && $0.vydani != .vyslo && ($0.patri(ted) || $0.patri(zitra)) }
    }
    static func osa(_ v: Velin) -> Dnesek { Dnesek(vsechny(v), ted: v.ted()) }
    static func vyhrady(_ v: Velin) -> [String] { guard let d = v[kalendar: Mrizka.klic(v.ted())].data else { return ["Kalendář se zatím nenačetl."] }; return DruhKalendare.allCases.filter { d.zdroje[$0].map { !["ok", "zadny"].contains($0.stav) } ?? false }.flatMap { d.vyhrady($0) } }
    private static func vsechny(_ v: Velin) -> [Udalost] {
        let ted = v.ted(), zitra = Cas.kalendar.date(byAdding: .day, value: 1, to: ted) ?? ted
        var ids = Set<String>()
        return Set([Mrizka.klic(ted), Mrizka.klic(zitra)]).flatMap { v[kalendar: $0].data?.sFrontou(v.zapisy).udalosti ?? [] }.filter { ids.insert($0.id).inserted }.sorted { $0.od < $1.od }
    }
    private func kalendar(_ stranka: String?) -> [Udalost] { Self.udalosti(v).filter { stranka == nil || $0.stranka == stranka } }
    static func blizke(_ v: Velin) -> [Ucet] { v.ucty.data?.filter { $0.platba.map { (0...3).contains(Cas.dnu(od: v.ted(), do: $0)) } ?? false } ?? [] }
    private var platby: [Ucet] { Self.blizke(v) }
}
private struct Radek: View {
    let znak: String, nazev: String, pod: String?
    var body: some View {
        HStack(spacing: 12) {
            Ikona(znak: znak)
            VStack(alignment: .leading, spacing: 2) { Text(nazev).font(.body.weight(.medium)); if let pod { Text(pod).font(.footnote).foregroundStyle(Barva.slabsi) } }
            Spacer(minLength: 0); Sipka()
        }.foregroundStyle(Barva.text).padding(.horizontal, 18).padding(.vertical, 13).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}
struct ObrazDilu: View {
    let id: String
    var strana: CGFloat = 40
    @EnvironmentObject var v: Velin
    var body: some View { LogoVeci(vec: Self.vec(id, v), strana: strana) }
    @MainActor static func vec(_ id: String, _ v: Velin) -> Vec {
        let d = Dil(id: id, velikost: .mala), k = d.klic
        switch d.druh {
        case "domena": return .domena(k)
        case "vic": return Vic(rawValue: k).map(Vec.vic) ?? Vec(znak: "square.grid.2x2")
        case "oblast": return .oblast(k, DilDnes.nazev(id, v), nil)
        case "stranka": return .ugc(k, StrankaUgc.najdi(k, v.strankyUgc.data))
        case "clovek": return Vec(znak: "person.fill")
        case "agent": return .agent(k)
        default: return Vec(znak: ["ceka": "checkmark.circle", "kalendar": "calendar", "platby": "creditcard", "vyuziti": "gauge.with.needle", "schvalit": "checkmark.circle", "hledat": "magnifyingglass", "ugc": "play.rectangle.on.rectangle.fill", "agenti": "person.3.fill"][k] ?? "square.grid.2x2")
        }
    }
}
