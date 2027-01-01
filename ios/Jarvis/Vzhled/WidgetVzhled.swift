import SwiftUI

struct WidgetKulaty: View {
    let stav: StavWidgetu?, ted: Date
    var body: some View {
        let n = stav?.pocet(ted), s = stav?.stav(ted) ?? .nevim
        VStack(spacing: 0) {
            Image(systemName: s == .chyba || s == .pozor ? s.znak : "tray.fill").font(.system(size: 13, weight: .semibold))
            Text(n.map { "\(min($0, 99))" } ?? "?").font(.system(size: 22, weight: .bold)).monospacedDigit()
        }.accessibilityElement(children: .ignore).accessibilityLabel(StavWidgetu.veci(n)).accessibilityValue(stav?.veta(ted) ?? "")
    }
}
struct WidgetObdelnik: View {
    let stav: StavWidgetu?, prihlasen: Bool, ted: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if prihlasen {
                Text(StavWidgetu.veci(stav?.pocet(ted))).font(.headline)
                if let r = stav?.rozpis(ted), !r.isEmpty { Text(r).font(.footnote) }
                if let stav { (Text(Image(systemName: stav.stav(ted).znak)) + Text(" \(stav.kratce(ted)) · stav \(stav.cas(ted))")).font(.footnote) }
            } else { Text("Otevři \(Soukrome.appka)").font(.headline); Text("Bez přihlášení nic nevím.").font(.footnote) }
        }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
    }
}
