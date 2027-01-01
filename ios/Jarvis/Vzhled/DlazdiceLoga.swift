import SwiftUI
import UIKit

struct DlazdiceLoga: View {
    enum Obsah { case logo(String), znak(String), prazdno }
    let obsah: Obsah
    let strana: CGFloat
    var barva = Color(red: 0.36, green: 0.34, blue: 0.38)
    static let roh: CGFloat = 0.235
    var body: some View {
        let t = RoundedRectangle(cornerRadius: strana * Self.roh, style: .continuous)
        ZStack {
            podklad(t)
            Group {
                switch obsah {
                case .logo(let n): if let l = Loga.obrazek(n) { Image(uiImage: l).resizable().interpolation(.high).scaledToFit().frame(width: strana * (Loga.meritka[n] ?? 0.74), height: strana * (Loga.meritka[n] ?? 0.74)) }
                case .znak(let z): Image(systemName: z).symbolVariant(.fill).font(.system(size: strana * 0.48, weight: .medium)).symbolRenderingMode(.monochrome).foregroundStyle(.white)
                case .prazdno: EmptyView()
                }
            }.shadow(color: .black.opacity(strana < 30 ? 0 : 0.14), radius: strana * 0.03, y: strana * 0.018)
        }
        .frame(width: strana, height: strana).clipShape(t)
        .overlay { if strana >= 30 { t.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.34), location: 0), .init(color: .white.opacity(0), location: 0.3), .init(color: .white.opacity(0), location: 0.8), .init(color: .white.opacity(0.14), location: 1)], startPoint: .top, endPoint: .bottom), lineWidth: 0.6) } }
        .accessibilityHidden(true)
    }
    @ViewBuilder private func podklad(_ t: RoundedRectangle) -> some View {
        if case .logo(let n) = obsah, let b = Loga.barvy[n] { t.fill(LinearGradient(colors: b, startPoint: .top, endPoint: .bottom)) }
        else { t.fill(barva).overlay { t.fill(LinearGradient(colors: [.white.opacity(0.26), .white.opacity(0.04), .black.opacity(0.14)], startPoint: .top, endPoint: .bottom)) } }
    }
}

extension Loga {
    private static let vzhled: [String: [String]] = {
        guard let u = Bundle.main.url(forResource: "barvy", withExtension: "json"), let d = try? Data(contentsOf: u) else { return [:] }
        return (try? JSONDecoder().decode([String: [String]].self, from: d)) ?? [:]
    }()
    static let barvy = vzhled.mapValues { $0.prefix(2).compactMap(Barva.hex) }.filter { $0.value.count == 2 }
    static let meritka = vzhled.compactMapValues { $0.count > 2 ? Double($0[2]).map { CGFloat($0) } : nil }
}
