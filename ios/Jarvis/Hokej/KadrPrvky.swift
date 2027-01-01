import SwiftUI

enum KadrBarvy {
    static func skupina(_ s: Skupina?) -> Color {
        switch s {
        case .A?: return Color(red: 0.36, green: 0.84, blue: 0.91)
        case .mezi?: return Color(red: 0.72, green: 0.62, blue: 1.0)
        case .B?: return Color(red: 1.0, green: 0.71, blue: 0.36)
        case .SZ?: return Color(red: 0.62, green: 0.86, blue: 0.55)
        case .ostatni?, nil: return Color(white: 0.6)
        }
    }
    static func dres(_ b: String) -> Color {
        switch b {
        case "modra": return Color(red: 0.25, green: 0.52, blue: 0.98)
        case "zluta": return Color(red: 0.99, green: 0.80, blue: 0.20)
        case "bila": return Color(white: 0.93)
        case "cerna": return Color(white: 0.28)
        case "cervena": return Color(red: 0.93, green: 0.25, blue: 0.22)
        case "zelena": return Color(red: 0.22, green: 0.76, blue: 0.42)
        default: return Color(white: 0.6)
        }
    }
    static func naDresu(_ b: String) -> Color { ["zluta", "bila"].contains(b) ? .black : .white }
    static func stav(_ s: StavDochazky?) -> Color {
        switch s {
        case .prijde?: return Color(red: 0.27, green: 0.80, blue: 0.47)
        case .omluven?: return Color(red: 1.0, green: 0.74, blue: 0.36)
        case .neprijde?: return Color(red: 1.0, green: 0.42, blue: 0.38)
        case nil: return Color(white: 0.45)
        }
    }
    static func znakStavu(_ s: StavDochazky?) -> String {
        switch s { case .prijde?: return "checkmark"; case .omluven?: return "moon.zzz"; case .neprijde?: return "xmark"; case nil: return "questionmark" }
    }
}

struct HracKolecko: View {
    let h: Hrac?
    var strana: CGFloat = 40
    var dres: String? = nil
    var body: some View {
        let t = h?.cislo.map(String.init) ?? h?.inicialy ?? "?"
        Text(t).font(.system(size: strana * (t.count > 2 ? 0.3 : 0.4), weight: .bold, design: .rounded)).monospacedDigit()
            .foregroundStyle(dres.map(KadrBarvy.naDresu) ?? Barva.text)
            .frame(width: strana, height: strana)
            .background(dres.map(KadrBarvy.dres) ?? Barva.plocha2, in: Circle())
            .overlay(Circle().strokeBorder(KadrBarvy.skupina(h?.skupina), lineWidth: max(2, strana / 16)))
            .accessibilityHidden(true)
    }
}

struct Stitek: View {
    let t: String
    var barva: Color = Barva.slabsi
    init(_ t: String, barva: Color = Barva.slabsi) { self.t = t; self.barva = barva }
    var body: some View {
        Text(t).font(.footnote.weight(.bold)).foregroundStyle(barva).padding(.horizontal, 6).padding(.vertical, 2)
            .background(barva.opacity(0.14), in: Capsule()).lineLimit(1).fixedSize()
    }
}

struct Filtr: View {
    let t: String, je: Bool
    let akce: () -> Void
    var body: some View {
        Button(action: akce) {
            Text(t).font(.subheadline.weight(je ? .semibold : .medium)).foregroundStyle(je ? Barva.naBarve : Barva.text)
                .padding(.horizontal, 14).frame(minHeight: 36)
                .background(je ? Barva.hlavni : Barva.plocha2, in: Capsule())
                .overlay { if !je { Capsule().strokeBorder(Barva.hrana, lineWidth: 1) } }
        }.buttonStyle(Stisk()).accessibilityAddTraits(je ? .isSelected : [])
    }
}

struct Pocet: View {
    let n: Int, t: String
    var barva: Color = Barva.text
    var body: some View {
        VStack(spacing: 2) {
            Text("\(n)").font(.title.weight(.bold)).monospacedDigit().foregroundStyle(barva).contentTransition(.numericText())
            Text(t).font(.footnote.weight(.medium)).foregroundStyle(Barva.slabsi).lineLimit(1).minimumScaleFactor(0.8)
        }.frame(maxWidth: .infinity).padding(.vertical, 12).background(Barva.plocha2.opacity(0.6), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct ChybaZnovu: View {
    let text: String
    let znovu: () async -> Void
    var body: some View {
        VStack(spacing: 12) {
            Prazdno(znak: "wifi.slash", text: "Nejde načíst", pod: text)
            Button("Zkusit znovu") { Task { await znovu() } }.buttonStyle(Tlacitko())
        }.frame(maxWidth: .infinity)
    }
}

struct Upozorneni: View {
    let t: [String]
    var body: some View {
        if !t.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(t, id: \.self) { x in Label(x, systemImage: "exclamationmark.triangle.fill").font(.subheadline.weight(.medium)).foregroundStyle(Barva.pozor) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct HracOdkaz: Hashable { let id: String }
