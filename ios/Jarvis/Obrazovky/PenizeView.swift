import SwiftUI

struct PenizeView: View {
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo
    var body: some View {
        Obrazovka(nazev: "Peníze", zdroj: v.penize, prazdne: { _ in false }, znak: "creditcard", nic: "", obnov: { await v.obnovUcty() }) { p in
            cast("Kredity", p.vyhrady["kredity"], p.kredity.isEmpty) { ForEach(p.kredity) { kredit($0) } }
            let ted = v.ted(), brzy = p.prijde(ted), bez = p.bezData(ted)
            cast("Co se strhne", p.vyhrady["predplatna"], p.predplatna.isEmpty) {
                if brzy.isEmpty, !p.predplatna.isEmpty { Text("Žádné příští datum neznám.").font(.subheadline).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity, alignment: .leading) }
                if !brzy.isEmpty { skupina(brzy) { predplatne($0) } }
                if !bez.isEmpty { podnadpis("Kdy se strhne, nevím"); skupina(bez) { predplatne($0) } }
                if !p.zrusene.isEmpty { podnadpis("Zrušená"); skupina(p.zrusene) { predplatne($0) } }
            }
            let vydane = p.faktury.filter(\.vydana), prijate = p.faktury.filter { !$0.vydana }
            cast("Faktury", p.vyhrady["faktury"], p.faktury.isEmpty) {
                if !prijate.isEmpty { podnadpis("Přijaté"); skupina(prijate) { faktura($0) } }
                if !vydane.isEmpty { podnadpis("Vydané, peníze pro tebe"); skupina(vydane) { faktura($0) } }
            }
            VyuzitiUctu()
            Poznamka("Jen ke čtení. Nic se odsud neplatí ani neobnovuje.")
        }
    }
    private func cast<O: View>(_ n: String, _ vyhrada: String?, _ prazdna: Bool, @ViewBuilder _ o: () -> O) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(n).font(.title3.weight(.bold)).foregroundStyle(Barva.text).accessibilityAddTraits(.isHeader)
            if let vyhrada { Label(vyhrada, systemImage: "questionmark.circle").font(.subheadline).foregroundStyle(Barva.slabsi) }
            else if prazdna { Text("Nic tu není.").font(.subheadline).foregroundStyle(Barva.slabsi) }
            o()
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10)
    }
    private func podnadpis(_ t: String) -> some View { Text(t).font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi).padding(.top, 4).padding(.leading, 4) }
    private func skupina<T: Identifiable, O: View>(_ d: [T], @ViewBuilder _ o: @escaping (T) -> O) -> some View {
        VStack(spacing: 0) { ForEach(Array(d.enumerated()), id: \.element.id) { i, x in if i > 0 { Divider().padding(.leading, 18) }; o(x).padding(.horizontal, 18).padding(.vertical, 12).accessibilityElement(children: .combine) } }.sklo()
    }
    private func puvod(_ kdy: Date?, _ odkud: String?) -> String { (kdy.map { "zjištěno " + Cas.stari($0, v.ted()) } ?? "kdy zjištěno, nevím") + (odkud.map { ", " + $0 } ?? "") }

    private func kredit(_ k: Penize.Kredit) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(Cesky.porrez(k.nazev + (k.ucet.map { ", " + $0 } ?? ""))).font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi)
            Text(Penize.castka(k.zustatek, k.jednotka) ?? "Nevím").font(.system(.largeTitle, weight: .bold)).monospacedDigit().foregroundStyle(Barva.text).lineLimit(1).minimumScaleFactor(0.6)
            Text(k.zustatek == nil ? k.duvod.map(Cesky.porrez) ?? "Zůstatek teď nejde zjistit." : puvod(k.zjisteno, k.zdroj)).font(.footnote).foregroundStyle(Barva.slabsi)
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).sklo().accessibilityElement(children: .combine)
    }
    private func radek<A: View, B: View>(@ViewBuilder _ a: () -> A, @ViewBuilder _ b: () -> B) -> some View {
        let l = pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return l { VStack(alignment: .leading, spacing: 2) { a() }.frame(maxWidth: .infinity, alignment: .leading); VStack(alignment: pismo.isAccessibilitySize ? .leading : .trailing, spacing: 2) { b() }.fixedSize(horizontal: !pismo.isAccessibilitySize, vertical: false) }
    }
    private func predplatne(_ x: Penize.Predplatne) -> some View {
        let n = x.platba.map { Cas.dnu(od: v.ted(), do: $0) }
        return radek {
            Text(x.sluzba).font(.body.weight(.semibold)).foregroundStyle(Barva.text)
            if let u = x.ucet { Text(u).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(1).minimumScaleFactor(0.7) }
            Text(puvod(x.zjisteno, x.zdroj)).font(.footnote).foregroundStyle(Barva.slabsi)
        } _: {
            if x.zrusene { Text("zrušeno").font(.subheadline).foregroundStyle(Barva.slabsi) }
            else if let d = x.platba, let n {
                if n < 0 { Text("naposledy znám \(Cas.datum(d))").font(.footnote).foregroundStyle(Barva.slabsi) }
                else { Text(n == 0 ? "dnes" : n == 1 ? "zítra" : "za " + Cesky.pocet(n, "den", "dny", "dní")).font(.subheadline.weight(.semibold)).foregroundStyle(n <= 3 ? Barva.pozor : Barva.text); Text(Cas.datum(d)).font(.footnote).foregroundStyle(Barva.slabsi) }
            }
            Text(Penize.castka(x.castka, x.mena).map { $0 + (x.obdobi == "mesic" ? " měsíčně" : x.obdobi == "rok" ? " ročně" : "") } ?? "částku nevím").font(.footnote).foregroundStyle(Barva.slabsi)
        }
    }
    private func faktura(_ x: Penize.Faktura) -> some View {
        radek {
            Text(Cesky.porrez(x.kdo ?? (x.vydana ? "Komu, nevím" : "Od koho, nevím"))).font(.body.weight(.semibold)).foregroundStyle(Barva.text)
            Text(x.cislo.map { "č. " + $0 } ?? "číslo nevím").font(.footnote).foregroundStyle(Barva.slabsi)
            if let s = x.splatnost, x.stav != .zaplaceno { Text("splatnost " + Cas.datum(s)).font(.footnote).foregroundStyle(Barva.slabsi) }
            Text(puvod(x.zjisteno, x.zdroj)).font(.footnote).foregroundStyle(Barva.slabsi)
        } _: {
            Text(Penize.castka(x.castka, x.mena) ?? "částku nevím").font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(x.castka == nil ? Barva.slabsi : Barva.text)
            switch x.stav {
            case .zaplaceno: Label("zaplaceno", systemImage: "checkmark").font(.footnote).foregroundStyle(Barva.ok)
            case .ceka: Text("čeká na zaplacení").font(.footnote).foregroundStyle(Barva.pozor)
            case .nevim: Text("zaplaceno? nevím").font(.footnote).foregroundStyle(Barva.slabsi)
            }
        }
    }
}
