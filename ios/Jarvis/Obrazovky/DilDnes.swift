import SwiftUI

struct DilDnes: View {
    let d: Dil
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo
    var body: some View {
        switch d.id {
        case "vec:ceka": ceka
        case "vec:kalendar" where d.velikost == .velka: seznam(kalendar(nil), prazdne: "Dnes ani zítra nic")
        case "vec:platby" where d.velikost == .velka: VStack(spacing: 9) { ForEach(platby) { u in Radek(znak: "creditcard.fill", barva: Barva.oranzova, nazev: u.sluzba, pod: u.platba.map { "Platba \(Cas.den($0, v.ted()).lowercased())" }) } }
        default: if d.velikost == .velka { velka } else { mala }
        }
    }
    static func jeCo(_ d: Dil, _ v: Velin) -> Bool {
        switch d.id {
        case "vec:ceka": return v.cekaNaTebe > 0
        case "vec:platby": return !Self.blizke(v).isEmpty
        case "vec:kalendar": return d.velikost != .velka || !DilDnes.udalosti(v).isEmpty
        case _ where d.druh == "vic": return Vic(rawValue: d.klic) != nil
        default: return ["domena", "vec", "clovek", "stranka", "oblast"].contains(d.druh)
        }
    }
    static func nazev(_ id: String, _ v: Velin) -> String {
        let d = Dil(id: id, velikost: .mala), k = d.klic
        switch d.druh {
        case "domena": return Soukrome.kratce[k] ?? v.zdravi.data?.domeny.first { $0.id == k }?.nazev ?? k
        case "vic": return Vic(rawValue: k)?.kratce ?? k
        case "oblast": return v.oblasti.data?.first { $0.id == k }?.nazev ?? k
        case "vec": return ["ceka": "Čeká na tebe", "kalendar": "Kalendář", "platby": "Platby", "vyuziti": "Využití"][k] ?? k
        default: return k
        }
    }

    private var domena: Domena? { d.druh == "domena" ? v.zdravi.data?.domeny.first { $0.id == d.klic } : nil }
    private var mala: some View {
        let sir = d.velikost == .siroka
        return Group {
            if sir {
                HStack(spacing: 9) {
                    ObrazDilu(id: d.id)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Self.nazev(d.id, v)).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        if let h = hodnota { Text(h).font(.caption2).foregroundStyle(Barva.slabsi).lineLimit(3).minimumScaleFactor(0.85).multilineTextAlignment(.leading) }
                    }
                    Spacer(minLength: 0)
                }.padding(.horizontal, 10)
            } else {
                VStack(spacing: 5) { ObrazDilu(id: d.id); Text(Self.nazev(d.id, v)).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.72) }.padding(.horizontal, 3)
            }
        }
        .foregroundStyle(Barva.text).padding(.vertical, 9).frame(maxWidth: .infinity, maxHeight: .infinity).sklo(19, nadech: nadech).overlay { stav }
        .contentShape(Rectangle()).accessibilityElement(children: .ignore).accessibilityLabel(Self.nazev(d.id, v)).accessibilityValue(popis)
    }
    private var nadech: Color {
        switch d.druh { case "domena": return Vec.domena(d.klic).barva; case "oblast": return Vec.oblast(d.klic, Self.nazev(d.id, v), nil).barva; case "stranka": return Vec.stranka(d.klic).barva; case "clovek": return Barva.fialova; default: return Barva.veci(d.klic) }
    }
    private var popis: String {
        guard let x = domena else { return hodnota ?? "" }
        let s = v.stav(x); return (x.ztisena(v.ted()) ? "ztišeno, " : "") + s.slovo + (s == .ok ? "" : ", " + duvod(x, s, v.ted()))
    }
    @ViewBuilder private var stav: some View {
        if let x = domena {
            let s = v.stav(x), t = x.ztisena(v.ted()), zle = v.spojeno && !t && s != .ok
            ZStack(alignment: .topTrailing) {
                if zle { RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(Barva.plna(s), lineWidth: 2.5) } else { Color.clear }
                Image(systemName: t ? "bell.slash.fill" : s.znak).font(.system(size: 15, weight: .bold)).foregroundStyle(t ? Barva.nevim : Barva.stavu(s)).background(.white, in: Circle()).padding(4)
            }.allowsHitTesting(false)
        }
    }
    private var hodnota: String? {
        let k = d.klic
        switch d.druh {
        case "domena": return domena.map { duvod($0, v.stav($0), v.ted()) }
        case "vic": return Vic(rawValue: k)?.hodnota(v)
        case "oblast": return v.oblasti.data?.first { $0.id == k }.map { $0.neprectene > 0 ? Cesky.pocet($0.neprectene, "nová", "nové", "nových") : "nic nového" }
        case "clovek": return v.pracovnici.data?.first { $0.jmeno == k }.map { p in v.dnes(p).map { "dnes \(Cesky.pocet($0, "video", "videa", "videí"))" } ?? "dnešek nevím" }
        case "stranka": return kalendar(k).first.map { "další " + cas($0) } ?? "dnes ani zítra nic"
        default:
            switch k { case "kalendar": return kalendar(nil).first.map { cas($0) + " " + $0.titulek } ?? "dnes ani zítra nic"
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
            karta { ForEach(v.pracovnici.data ?? []) { p in HStack { Text(p.jmeno); Spacer(minLength: 8); Text(v.dnes(p).map { "dnes \($0)" } ?? "nevím").monospacedDigit().foregroundStyle(Barva.slabsi) } } }.overlay { stav }
        case _ where d.druh == "stranka": seznam(kalendar(d.klic), prazdne: "Dnes ani zítra nic")
        default: karta { if let h = hodnota { Text(h).foregroundStyle(domena.map { v.stav($0) == .ok } ?? true ? Barva.slabsi : Barva.text).lineLimit(4).multilineTextAlignment(.leading) } }.overlay { stav.opacity(domena == nil ? 0 : 1) }
        }
    }
    private func karta<O: View>(@ViewBuilder _ o: () -> O) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ObrazDilu(id: d.id)
            VStack(alignment: .leading, spacing: 7) { Text(Self.nazev(d.id, v)).font(.body.weight(.semibold)); o().font(.subheadline) }.frame(maxWidth: .infinity, alignment: .leading)
        }.foregroundStyle(Barva.text).padding(14).sklo().contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
    private func seznam(_ u: [Udalost], prazdne: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if d.id != "vec:kalendar" { Text(Self.nazev(d.id, v)).font(.body.weight(.semibold)) }
            if u.isEmpty { Text(prazdne).foregroundStyle(Barva.slabsi) }
            ForEach(u.prefix(3)) { x in
                HStack(spacing: 10) {
                    logo(x)
                    Text(cas(x)).monospacedDigit().fontWeight(.semibold)
                    Text(Cesky.nelamat(x.titulek)).lineLimit(1)
                    Spacer(minLength: 0)
                    if x.neovereno { Text("neověřeno").font(.caption).foregroundStyle(Barva.pozor) }
                    else if let k = zaKolik(x) { Text(k).font(.caption).foregroundStyle(Barva.slabsi) }
                }.fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
            }
        }.font(.subheadline).foregroundStyle(Barva.text).padding(15).frame(maxWidth: .infinity, alignment: .leading).sklo().contentShape(Rectangle())
    }
    @ViewBuilder private func logo(_ x: Udalost) -> some View {
        let z = x.stranka.map(Vec.stranka) ?? (x.druh == .hokej ? Vec.domena("treninky") : nil)
        if let z, z.logo != nil { LogoVeci(vec: z, strana: 26) }
        else if let n = x.stranka?.prefix(1) { Text(n.uppercased()).font(.system(size: 13, weight: .bold)).foregroundStyle(Barva.ruzova).frame(width: 26, height: 26).background(Barva.ruzova.opacity(0.13), in: Circle()) }
        else { Capsule().fill(Barva.kalendare(x.druh)).frame(width: 4, height: 20).frame(width: 26) }
    }
    private func zaKolik(_ x: Udalost) -> String? {
        let s = x.od.timeIntervalSince(v.ted())
        guard !x.celyDen, s > 0, Cas.dnu(od: v.ted(), do: x.od) == 0 else { return nil }
        return s < 7200 ? "za \(max(1, Int(s / 60))) min" : "za \(Int((s / 3600).rounded())) h"
    }
    private func cas(_ x: Udalost) -> String { (Cas.dnu(od: v.ted(), do: x.od) == 1 ? "zítra " : "") + (x.celyDen ? "celý den" : Cas.hodiny(x.od)) }
    static func udalosti(_ v: Velin) -> [Udalost] {
        let ted = v.ted(), zitra = Cas.kalendar.date(byAdding: .day, value: 1, to: ted) ?? ted
        var ids = Set<String>()
        let vse = Set([Mrizka.klic(ted), Mrizka.klic(zitra)]).flatMap { v[kalendar: $0].data?.sFrontou(v.zapisy).udalosti ?? [] }.filter { ids.insert($0.id).inserted }.sorted { $0.od < $1.od }
        return vse.filter { !$0.probehla(ted) && $0.vydani != .vyslo && ($0.patri(ted) || $0.patri(zitra)) }
    }
    private func kalendar(_ stranka: String?) -> [Udalost] { Self.udalosti(v).filter { stranka == nil || $0.stranka == stranka } }
    static func blizke(_ v: Velin) -> [Ucet] { v.ucty.data?.filter { $0.platba.map { (0...3).contains(Cas.dnu(od: v.ted(), do: $0)) } ?? false } ?? [] }
    private var platby: [Ucet] { Self.blizke(v) }

    private var ceka: some View {
        let n = v.cekaNaTebe, o = v.keSchvaleni, vi = o.filter(\.oVideu).count, k = o.filter(\.oKreditech).count, j = o.count - vi - k
        let co = [vi > 0 ? Cesky.pocet(vi, "video", "videa", "videí") : nil, j > 0 ? Cesky.pocet(j, "otázka", "otázky", "otázek") : nil, k > 0 ? Cesky.pocet(k, "žádost o kredity", "žádosti o kredity", "žádostí o kredity") : nil, v.vOkne > 0 ? "\(v.vOkne) jen na PC" : nil].compactMap { $0 }.joined(separator: "\u{00A0}· ")
        return Group {
            if d.velikost == .velka {
                (pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 13)) : AnyLayout(HStackLayout(spacing: 13))) {
                    NahledFronty(n: n, video: (o.first { $0.oVideu } ?? o.first { $0.vystupId != nil })?.vystupId)
                    VStack(alignment: .leading, spacing: 2) { Text(co).font(.body.weight(.semibold)).multilineTextAlignment(.leading); Text((2...4).contains(n) ? "čekají na tebe" : "čeká na tebe").font(.footnote).foregroundStyle(Barva.slabsi) }
                    if !pismo.isAccessibilitySize { Spacer(minLength: 4) }
                    Text("Vyřídit").font(.callout.weight(.semibold)).lineLimit(1).foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 46).background(Barva.akcent, in: RoundedRectangle(cornerRadius: 16, style: .continuous)).shadow(color: Barva.akcent.opacity(0.3), radius: 6, y: 3)
                }.frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(Barva.text).padding(13).sklo(26).contentShape(Rectangle())
            } else {
                VStack(spacing: 5) { Text("\(n)").font(.title2.weight(.bold)).foregroundStyle(Barva.pozorPlna).frame(height: 40); Text("Čeká").font(.caption2.weight(.semibold)) }.foregroundStyle(Barva.text).padding(.vertical, 9).frame(maxWidth: .infinity, maxHeight: .infinity).sklo(19)
            }
        }.accessibilityElement(children: .ignore).accessibilityLabel("Čeká na tebe \(n)").accessibilityValue(co)
    }
}
private struct NahledFronty: View {
    let n: Int, video: String?
    @EnvironmentObject var v: Velin
    @State private var obraz: UIImage?
    var body: some View {
        Group {
            if let obraz {
                Image(uiImage: obraz).resizable().scaledToFill().frame(width: 48, height: 60).clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(alignment: .bottomTrailing) { Text("\(n)").font(.system(size: 13, weight: .bold)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 6).frame(minWidth: 24, minHeight: 24).background(Barva.pozorPlna, in: Capsule()).overlay { Capsule().strokeBorder(.white, lineWidth: 2) }.offset(x: 8, y: 6) }.padding(.trailing, 6)
            } else { Text("\(n)").font(.title2.weight(.bold)).monospacedDigit().foregroundStyle(.white).frame(minWidth: 48, minHeight: 48).background(LinearGradient(colors: [Color(red: 0.96, green: 0.6, blue: 0.15), Barva.pozorPlna], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 15, style: .continuous)) }
        }
        .task(id: video) {
            guard let video else { obraz = nil; return }
            guard let j = try? await v.nacti("api/vystupy?id=\(v.cast(video))", uloz: false), let u = j.pole("vystupy").compactMap(Vystup.init).first(where: { $0.id == video })?.nahled,
                  let d = try? await v.spojeni?.volej("GET", u, nil), let i = UIImage(data: d) else { obraz = nil; return }
            obraz = await i.byPreparingThumbnail(ofSize: CGSize(width: 180, height: 180 * i.size.height / max(i.size.width, 1)))
        }
    }
}
private struct Radek: View {
    let znak: String, barva: Color, nazev: String, pod: String?
    var body: some View {
        HStack(spacing: 12) {
            Ikona(znak: znak, barva: barva)
            VStack(alignment: .leading, spacing: 2) { Text(nazev).font(.body.weight(.medium)); if let pod { Text(pod).font(.footnote).foregroundStyle(Barva.slabsi) } }
            Spacer(minLength: 0); Sipka()
        }.foregroundStyle(Barva.text).padding(13).sklo().contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}
struct ObrazDilu: View {
    let id: String
    @EnvironmentObject var v: Velin
    var body: some View {
        let d = Dil(id: id, velikost: .mala), k = d.klic
        switch d.druh {
        case "domena": LogoDomeny(id: k, znak: Soukrome.znaky[k] ?? "square.grid.2x2.fill")
        case "vic": Ikona(znak: Vic(rawValue: k)?.znak ?? "questionmark", barva: Barva.veci(k), strana: 40)
        case "oblast" where Vec.oblast(k, DilDnes.nazev(id, v), nil).logo != nil: LogoVeci(vec: .oblast(k, DilDnes.nazev(id, v), nil), strana: 40)
        case "oblast": Ikona(znak: "photo.on.rectangle.angled", barva: Barva.veci("oblasti"), strana: 40)
        case "stranka" where Vec.stranka(k).logo != nil: LogoVeci(vec: .stranka(k), strana: 40)
        case "clovek", "stranka": Text(k.prefix(1).uppercased()).font(.system(size: 18, weight: .bold)).foregroundStyle(d.druh == "clovek" ? Barva.fialova : Barva.ruzova).frame(width: 40, height: 40).background((d.druh == "clovek" ? Barva.fialova : Barva.ruzova).opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous)).accessibilityHidden(true)
        default: Ikona(znak: ["ceka": "hand.raised.fill", "kalendar": "calendar", "platby": "creditcard.fill", "vyuziti": "gauge.with.needle"][k] ?? "square", barva: Barva.veci(k), strana: 40)
        }
    }
}
