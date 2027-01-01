import SwiftUI

struct DenPoHodinach: View {
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo
    var body: some View {
        let ted = v.ted(), o = DilDnes.osa(v), vyhrady = DilDnes.vyhrady(v)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(o.pred) { radek($0, bylo: true) }
            if !o.pred.isEmpty || !o.po.isEmpty { cara(ted) }
            ForEach(o.po) { radek($0, bylo: false) }
            if o.dalsich > 0 { Text("a další \(o.dalsich), jsou v kalendáři").font(.subheadline).foregroundStyle(Barva.slabsi).padding(.leading, sirkaCasu + 34).padding(.vertical, 6) }
            ForEach(vyhrady, id: \.self) { Text($0).font(.footnote).foregroundStyle(Barva.slabsi).padding(.leading, sirkaCasu + 34).padding(.vertical, 6) }
            if o.po.isEmpty, vyhrady.isEmpty { Text("Dnes už nic dalšího").font(.subheadline).foregroundStyle(Barva.slabsi).padding(.leading, sirkaCasu + 34).padding(.vertical, 8) }
            if !o.zitra.isEmpty {
                Text("Zítra").font(.subheadline.weight(.semibold)).foregroundStyle(Barva.slabsi).padding(.leading, sirkaCasu + 34).padding(.top, 12).padding(.bottom, 2)
                ForEach(o.zitra) { radek($0, bylo: false) }
            }
        }.padding(.horizontal, 4).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
    }
    private var sirkaCasu: CGFloat { pismo.isAccessibilitySize ? 84 : pismo > .xLarge ? 62 : 52 }
    private func cara(_ ted: Date) -> some View {
        HStack(spacing: 10) {
            Text(Cas.hodiny(ted)).font(.footnote.weight(.bold)).monospacedDigit().foregroundStyle(Barva.text).frame(width: sirkaCasu, alignment: .trailing)
            Rectangle().fill(Barva.prubeh).frame(height: 1.5)
        }.padding(.vertical, 5).accessibilityElement(children: .ignore).accessibilityLabel("Teď je \(Cas.hodiny(ted))")
    }
    private func radek(_ x: Udalost, bylo: Bool) -> some View {
        let s = stav(x, bylo)
        return HStack(spacing: 10) {
            Text(x.celyDen ? "celý den" : Cas.hodiny(x.od)).font(x.celyDen ? .footnote.weight(.semibold) : .body.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).frame(width: sirkaCasu, alignment: .trailing)
            Group { if bylo { Circle().fill(Barva.slabsi) } else { Circle().strokeBorder(Barva.slabsi, lineWidth: 2) } }.frame(width: 11, height: 11)
                .background { Rectangle().fill(Barva.okraj).frame(width: 1.5, height: 54) }
            LogoVeci(vec: x.stranka.map(Vec.stranka) ?? (x.druh == .hokej ? Vec.domena("treninky") : Vec(znak: "calendar")), strana: 32)
            (pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 8))) {
                Text(Cesky.nelamat(x.titulek)).fontWeight(.medium).lineLimit(pismo.isAccessibilitySize ? 2 : 1)
                if !pismo.isAccessibilitySize { Spacer(minLength: 0) }
                if let s { Text(s.0).font(.subheadline).foregroundStyle(s.1).lineLimit(1).fixedSize() }
            }
        }.font(.body).foregroundStyle(bylo ? Barva.slabsi : Barva.text).frame(minHeight: 46).accessibilityElement(children: .combine)
    }
    private func stav(_ x: Udalost, _ bylo: Bool) -> (String, Color)? {
        let ted = v.ted()
        if x.neovereno { return ("neověřeno", Barva.slabsi) }
        switch x.vydani(ted) {
        case .vyslo?: return ("vyšlo", Barva.slabsi)
        case .nevyslo?: return ("nevyšlo", Barva.chyba)
        case .ceka? where bylo: return ("zatím nevím", Barva.slabsi)
        case .nevim?: return ("zatím nevím", Barva.slabsi)
        default: break
        }
        if x.celyDen { return nil }
        if bylo { return x.do == nil ? nil : ("skončilo", Barva.slabsi) }
        if x.od <= ted { return x.konec.map { ($0, Barva.slabsi) } }
        guard Cas.dnu(od: ted, do: x.od) == 0 else { return nil }
        return (DilDnes.zaKolik(x.od, ted), Barva.slabsi)
    }
}
