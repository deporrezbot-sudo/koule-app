import SwiftUI

struct DlazdiceDomu: View {
    let d: Dil
    var otevri: () -> Void = {}
    var smi: () -> Bool = { true }
    var upravuje = false
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo

    static func sirka(_ d: Dil) -> Velikost { d.velikost == .velka ? .velka : .mala }
    static func agentni(_ k: String) -> Bool { ["vyroba", "kancelar"].contains(k) }
    static func jeCo(_ d: Dil, _ v: Velin) -> Bool { d.id == "vec:kalendar" || DilDnes.jeCo(d, v) }

    private var siroka: Bool { d.velikost == .velka }
    private var k: String { d.klic }
    private var domena: Domena? { d.druh == "domena" ? v.zdravi.data?.domeny.first { $0.id == k } : nil }
    private var stav: StavKarty { domena.map { v.stav($0) } ?? .ok }
    private var ztisena: Bool { domena?.ztisena(v.ted()) ?? false }
    private var zive: Bool { v.spojeno && !v.pcSpi && !v.staryPrehled }

    var body: some View {
        switch d.id {
        case "vec:ceka" where siroka: KartaCeka(akce: !upravuje)
        case "vec:platby" where siroka, "vec:vyuziti" where siroka, "domena:lide" where siroka, _ where siroka && d.druh == "stranka": klepni { DilDnes(d: d) }
        default: karta
        }
    }
    private func klepni<O: View>(@ViewBuilder _ o: () -> O) -> some View {
        let obsah = o()
        return Group { if upravuje { obsah } else { Button(action: otevri) { obsah }.buttonStyle(Stisk()) } }
    }
    private var karta: some View {
        VStack(spacing: 0) {
            klepni {
                VStack(alignment: .leading, spacing: 12) {
                    if d.id == "vec:kalendar", siroka { dnes } else { nahled; popis }
                    Spacer(minLength: 0)
                }.padding(15).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).contentShape(Rectangle())
                    .accessibilityElement(children: .ignore).accessibilityLabel(DilDnes.nazev(d.id, v)).accessibilityValue(proCtecku).accessibilityAddTraits(.isButton)
            }
            if !upravuje, let a = akce {
                Button { if smi() { a.udelej() } } label: { Text(a.nazev).lineLimit(1).minimumScaleFactor(0.75) }.buttonStyle(Tlacitko(siroke: true, vyska: 44)).padding(.horizontal, 12).padding(.bottom, 12)
            }
        }.frame(maxHeight: .infinity).sklo().rozvin(d.id, 26)
    }
    private var popis: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 7) {
                if maNahled { ObrazDilu(id: d.id, strana: 24) }
                Text(DilDnes.nazev(d.id, v)).font(.body.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if ztisena { Image(systemName: "bell.slash.fill").font(.footnote).foregroundStyle(Barva.slabsi) }
                else if v.spojeno, stav == .chyba { Image(systemName: "exclamationmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Barva.naBarve).frame(width: 20, height: 20).background(Barva.plna(.chyba), in: Circle()) }
            }
            if let t = veta { Text(Cesky.nelamat(t)).font(.subheadline).foregroundStyle(stav == .chyba ? Barva.text : Barva.slabsi).lineLimit(pismo.isAccessibilitySize ? 5 : 3).multilineTextAlignment(.leading) }
        }
    }
    private var proCtecku: String { d.id == "vec:kalendar" ? (blizko.isEmpty ? "nic dalšího" : blizko.map { cas($0) + " " + $0.titulek }.joined(separator: ", ")) : [ztisena ? "ztišeno" : nil, stav == .ok ? nil : stav.slovo, veta].compactMap { $0 }.joined(separator: ", ") }

    private var akce: (nazev: String, udelej: () -> Void)? {
        guard let x = domena, v.spojeno, !ztisena else { return nil }
        if k == "treninky", stav == .pozor, v.umi.contains("hokej") { return ("Připravit trénink", { v.pripravHned = true; otevri() }) }
        switch stav {
        case .chyba, .pozor: return ("Předat Porrezovi", { v.predejJarvisovi(x) })
        case .nevim: return v.pcSpi ? nil : ("Ověřit znovu", { Task { await v.over(x) } })
        case .ok: return k == "kancelar" ? ("Zadat práci", { v.zalozka = .jarvis }) : nil
        }
    }

    private var veta: String? {
        let ted = v.ted()
        if let x = domena {
            if stav != .ok { return duvod(x, stav, ted) }
            switch k {
            case "vydavani", "ugc":
                let n = vydaniDnes.filter { $0.vydani(ted) == .nevim }.count
                if n > 0 { return "u \(n) zatím nevím, jestli vyšlo" }
                if let u = dalsiVydani { return "další " + (zaKolik(u) ?? cas(u)) + (u.stranka.map { ", " + $0 } ?? "") }
            case "vyroba", "kancelar": if zive, !lide.isEmpty { return pracuji.isEmpty ? "teď nikdo nepracuje" : k == "kancelar" ? pracuji.first.map { Cesky.jmeno($0.jmeno) + ($0.dela.isEmpty ? "" : ": " + Tajne.zakryj($0.dela)) } : Cesky.pocet(pracuji.count, "agent pracuje", "agenti pracují", "agentů pracuje") }
            case "treninky": if let h = hokej { return [h.neovereno ? "neověřeno" : zaKolik(h), h.misto].compactMap { $0 }.joined(separator: ", ") }
            default: break
            }
            return duvod(x, stav, ted)
        }
        switch d.druh {
        case "vic": return Vic(rawValue: k)?.hodnota(v) ?? (k == "ucty" && v.ucty.data == nil && v.penize.data == nil ? "zatím nenačteno" : nil)
        case "oblast": return v.oblasti.data?.first { $0.id == k }.map { $0.neprectene > 0 ? Cesky.pocet($0.neprectene, "nová", "nové", "nových") : "nic nového" }
        case "clovek": return v.pracovnici.data?.first { $0.jmeno == k }.map { p in v.dnes(p).map { "dnes \(Cesky.pocet($0, "video", "videa", "videí"))" } ?? "dnešek nevím" }
        case "stranka": return DilDnes.udalosti(v).first { $0.stranka == k }.map { "další " + cas($0) } ?? (DilDnes.vyhrady(v).isEmpty ? "dnes ani zítra nic" : "kalendář teď nevím")
        default:
            switch k {
            case "ceka": return Cesky.pocet(v.cekaNaTebe, "věc", "věci", "věcí")
            case "kalendar": return blizko.first.map { cas($0) + " " + $0.titulek } ?? (DilDnes.vyhrady(v).first ?? "nic dalšího")
            case "platby": return DilDnes.blizke(v).first.map { u in u.sluzba + (u.platba.map { " " + Cas.den($0, ted).lowercased() } ?? "") }
            case "vyuziti": return v.vyuziti.isEmpty ? "nezjištěno" : v.vyuziti.map { "\($0.id.uppercased()): \($0.tyden.map { "\($0) %" } ?? "?")" }.joined(separator: ", ")
            default: return nil }
        }
    }

    private var maNahled: Bool {
        guard d.druh == "domena", stav == .ok || stav == .pozor || stav == .chyba else { return false }
        switch k {
        case "vydavani", "ugc": return !vydaniDnes.isEmpty
        case "vyroba": return zive && !pracuji.isEmpty
        case "kancelar": return zive && !lide.isEmpty
        case "treninky": return hokej != nil
        default: return false
        }
    }
    private var nahled: some View {
        Group {
            if d.druh == "vic", let x = Vic(rawValue: k) { NahledVic(x: x) }
            else if d.id == "vec:ceka" { Text("\(v.cekaNaTebe)").font(.system(size: 44, weight: .bold)).monospacedDigit().foregroundStyle(Barva.text) }
            else if maNahled {
                switch k { case "vydavani", "ugc": vydavani; case "vyroba": vyroba; case "kancelar": kancelar; default: trenink }
            } else { ObrazDilu(id: d.id, strana: 46).saturation(stav == .nevim ? 0.2 : 1).opacity(stav == .nevim ? 0.55 : 1) }
        }.frame(maxWidth: .infinity, minHeight: NahledVic.vyska, maxHeight: pismo.isAccessibilitySize ? nil : NahledVic.vyska, alignment: .topLeading).accessibilityHidden(true)
    }

    private var vydaniDnes: [Udalost] { !veri(.ugc) ? [] : kalendar(v.ted()).filter { $0.druh == .ugc && $0.patri(v.ted()) } }
    private var dalsiVydani: Udalost? { !veri(.ugc) ? nil : DilDnes.udalosti(v).first { $0.druh == .ugc && $0.vydani(v.ted()) == .ceka && $0.od > v.ted() } }
    private var vydavani: some View {
        let u = vydaniDnes, ven = u.filter { $0.vydani == .vyslo }.count
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 4) { Text("\(ven)").font(.largeTitle.weight(.bold)).foregroundStyle(Barva.text); Text("z \(u.count) venku").font(.subheadline).foregroundStyle(Barva.slabsi) }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                HStack(spacing: 4) {
                    ForEach(u.prefix(14)) { x in
                        switch x.vydani(v.ted()) {
                        case .vyslo?: Capsule().fill(Barva.hlavni).frame(height: 7)
                        case .nevyslo?: Capsule().fill(Barva.chyba).frame(height: 7)
                        default: Capsule().strokeBorder(Barva.slabsi, lineWidth: 1.5).frame(height: 7)
                        }
                    }
                }
            }
            if let x = obrazDalsiho { MaleVideo(x: x) }
        }
    }
    private var obrazDalsiho: Vystup? {
        guard let n = dalsiVydani?.video?.lowercased(), n.count > 5 else { return nil }
        let s = (v.poslednich.data ?? []).filter { $0.popis.lowercased().contains(n) || $0.nazev.lowercased().contains(n) }
        return s.count == 1 ? s[0] : nil
    }

    private var lide: [Agent] { k == "vyroba" ? v.agenti.filter { Vec.agent($0.jmeno).znak == "film" } : v.agenti }
    private var pracuji: [Agent] { lide.filter { $0.stav == "pracuje" } }
    private var vyroba: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(pracuji.prefix(2)) { a in
                let p = v.ukoly.first { !$0.hotovy && $0.procent != nil && $0.agent.lowercased() == a.jmeno.lowercased() }?.procent
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) { Text(Cesky.jmeno(a.jmeno)).lineLimit(1); Spacer(minLength: 0); if let p { Text("\(min(100, max(0, p))) %").monospacedDigit().fixedSize() } }.font(.footnote.weight(.semibold)).foregroundStyle(Barva.text)
                    if let p { CaraPrace(podil: Double(p) / 100) } else if !a.dela.isEmpty { Text(Tajne.zakryj(a.dela)).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(1) }
                }
            }
        }
    }
    private var kancelar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) { Text("\(pracuji.count)").font(.largeTitle.weight(.bold)).foregroundStyle(Barva.text); Text("z \(lide.count) pracuje").font(.subheadline).foregroundStyle(Barva.slabsi) }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: 5) { ForEach(pracuji.prefix(siroka ? 9 : 4)) { LogoVeci(vec: .agent($0.jmeno), strana: 26) }; if pracuji.count > (siroka ? 9 : 4) { Text("+\(pracuji.count - (siroka ? 9 : 4))").font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi).fixedSize() } }
        }
    }

    private var hokej: Udalost? { guard veri(.hokej) else { return nil }; let t = v.ted(); return kalendar(Cas.kalendar.date(byAdding: .day, value: 10, to: t) ?? t).first { $0.druh == .hokej && !$0.probehla(t) } }
    @ViewBuilder private var trenink: some View {
        if let h = hokej {
            VStack(alignment: .leading, spacing: 2) {
                Text(Cas.den(h.od, v.ted())).font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi).lineLimit(1)
                Text(h.celyDen ? "celý den" : Cas.hodiny(h.od)).font(.title.weight(.bold)).monospacedDigit().foregroundStyle(Barva.text).lineLimit(1)
                Text(Cesky.porrez(h.trenink ?? h.titulek)).font(.subheadline.weight(.medium)).foregroundStyle(Barva.text).lineLimit(1)
            }
        }
    }

    private var blizko: [Udalost] { Array(DilDnes.udalosti(v).prefix(3)) }
    private var dnes: some View {
        let u = blizko, vyhrady = DilDnes.vyhrady(v)
        return VStack(alignment: .leading, spacing: 0) {
            HStack { Text("Dnes").font(.title3.weight(.bold)).foregroundStyle(Barva.text); Spacer(); Text("Celý den").font(.subheadline).foregroundStyle(Barva.slabsi); Sipka() }.padding(.bottom, 4)
            ForEach(u) { x in
                if x.id != u.first?.id { Divider() }
                (pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))) {
                    Text(cas(x)).fontWeight(.semibold).monospacedDigit().fixedSize()
                    LogoVeci(vec: x.stranka.map(Vec.stranka) ?? (x.druh == .hokej ? Vec.domena("treninky") : Vec(znak: "calendar")), strana: 30)
                    Text(Cesky.nelamat(x.titulek)).lineLimit(pismo.isAccessibilitySize ? 2 : 1)
                    if !pismo.isAccessibilitySize { Spacer(minLength: 0) }
                    if let t = x.neovereno ? "neověřeno" : zaKolik(x) { Text(t).font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(1).fixedSize() }
                }.font(.body).foregroundStyle(Barva.text).padding(.vertical, 8).frame(minHeight: 48)
            }
            ForEach(vyhrady, id: \.self) { Text($0).font(.footnote).foregroundStyle(Barva.slabsi).padding(.vertical, 6) }
            if u.isEmpty, vyhrady.isEmpty { Text("Dnes ani zítra už nic dalšího.").font(.subheadline).foregroundStyle(Barva.slabsi).padding(.vertical, 8) }
        }
    }
    private func cas(_ x: Udalost) -> String { (Cas.dnu(od: v.ted(), do: x.od) == 1 ? "zítra " : "") + (x.celyDen ? "celý den" : Cas.hodiny(x.od)) }
    private func zaKolik(_ x: Udalost) -> String? {
        guard !x.celyDen, x.od > v.ted(), Cas.dnu(od: v.ted(), do: x.od) == 0 else { return nil }
        return DilDnes.zaKolik(x.od, v.ted())
    }
    private func veri(_ x: DruhKalendare) -> Bool {
        let z = v[kalendar: Mrizka.klic(v.ted())]
        return zive && z.chyba == nil && !z.pcSpi && z.data?.zdroje[x]?.stav == "ok"
    }
    private func kalendar(_ konec: Date) -> [Udalost] {
        var ids = Set<String>()
        return Set([Mrizka.klic(v.ted()), Mrizka.klic(konec)]).flatMap { v[kalendar: $0].data?.udalosti ?? [] }.filter { ids.insert($0.id).inserted }.sorted { ($0.od, $0.id) < ($1.od, $1.id) }
    }
}
