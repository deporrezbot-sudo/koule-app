import SwiftUI

struct PruhPrubehu: View {
    let prubehy: [Prubeh]
    var nejvys = 4
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo
    var body: some View {
        let n = min(nejvys, pismo.isAccessibilitySize ? 2 : 4)
        if !prubehy.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(prubehy.prefix(n)) { radek($0) }
                if prubehy.count > n { Text("a další \(prubehy.count - n)").font(.caption).foregroundStyle(Barva.slabsi) }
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
                Text(Cesky.nelamat(p.popis)).font(.subheadline.weight(.medium)).foregroundStyle(Barva.text).lineLimit(1)
                Spacer(minLength: 0)
                Text(p.slovo).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(barva ?? (p.bezi ? Barva.text : Barva.slabsi)).fixedSize()
            }
            if let h = p.pruh {
                GeometryReader { g in
                    Capsule().fill(Barva.plocha2).overlay(alignment: .leading) { Capsule().fill(p.stav == "stoji" ? Barva.pozorPlna : Barva.akcent).frame(width: g.size.width * h) }.clipShape(Capsule())
                }.frame(height: 5).accessibilityHidden(true)
            }
            let u = p.udaje(v.ted())
            if !u.isEmpty { Text(Cesky.nelamat(u.joined(separator: ", "))).font(.caption).monospacedDigit().foregroundStyle(barva ?? Barva.slabsi).lineLimit(2) }
        }.accessibilityElement(children: .combine)
    }
}
