import SwiftUI

struct PruhPrubehu: View {
    let prubehy: [Prubeh]
    var nejvys = 4
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo
    private var velke: Bool { pismo.isAccessibilitySize }
    var body: some View {
        let n = min(nejvys, velke ? 1 : 4)
        if !prubehy.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(prubehy.prefix(n)) { radek($0) }
                if prubehy.count > n { let d = Prubeh.dalsi(Array(prubehy.dropFirst(n))); Text(Cesky.porrez(d.text)).font(.footnote.weight(d.chyba ? .semibold : .regular)).foregroundStyle(d.chyba ? Barva.chyba : Barva.slabsi) }
            }
            .padding(.horizontal, 14).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Barva.plocha, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 12).padding(.top, 6)
        }
    }
    private func radek(_ p: Prubeh) -> some View {
        let barva = p.karta.map(Barva.stavu)
        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(Cesky.nelamat(p.popis)).font(.subheadline.weight(.medium)).foregroundStyle(Barva.text).lineLimit(velke ? 3 : 1).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text(p.slovo).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(barva ?? (p.bezi ? Barva.text : Barva.slabsi)).fixedSize()
            }
            if let h = p.pruh {
                GeometryReader { g in
                    Capsule().fill(Barva.plocha2).overlay(alignment: .leading) { Capsule().fill(p.stav == "stoji" ? Barva.pozorPlna : Barva.prubeh).frame(width: g.size.width * h) }.clipShape(Capsule())
                }.frame(height: 5).accessibilityHidden(true)
            }
            let u = p.udaje(v.ted())
            if !u.isEmpty { Text(Cesky.nelamat(u.joined(separator: ", "))).font(.footnote).monospacedDigit().foregroundStyle(barva ?? Barva.slabsi).lineLimit(velke ? 4 : 2).fixedSize(horizontal: false, vertical: true) }
        }.accessibilityElement(children: .combine)
    }
}
