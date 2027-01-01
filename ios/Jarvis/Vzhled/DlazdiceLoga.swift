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
            switch obsah {
            case .logo(let n): if let l = Loga.obrazek(n) { Image(uiImage: l).resizable().interpolation(.high).scaledToFill().shadow(color: .black.opacity(0.18), radius: strana * 0.02, y: strana * 0.012) }
            case .znak(let z): Image(systemName: z.replacingOccurrences(of: ".fill", with: "")).font(.system(size: strana * 0.45, weight: .semibold)).symbolRenderingMode(.monochrome).foregroundStyle(.white).shadow(color: .black.opacity(0.18), radius: strana * 0.02, y: strana * 0.012)
            case .prazdno: EmptyView()
            }
        }
        .frame(width: strana, height: strana).clipShape(t)
        .overlay { t.fill(LinearGradient(stops: [.init(color: .white.opacity(0.14), location: 0), .init(color: .white.opacity(0), location: 0.4)], startPoint: .top, endPoint: .bottom)) }
        .overlay { t.strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.18), .white.opacity(0.26)], startPoint: .top, endPoint: .bottom), lineWidth: strana < 30 ? 0.5 : 0.8) }
        .accessibilityHidden(true)
    }
    @ViewBuilder private func podklad(_ t: RoundedRectangle) -> some View {
        if case .logo(let n) = obsah, let b = Loga.barvy[n] { t.fill(LinearGradient(colors: b, startPoint: .top, endPoint: .bottom)) }
        else { t.fill(barva).overlay { t.fill(LinearGradient(colors: [.white.opacity(0.2), .clear, .black.opacity(0.3)], startPoint: .top, endPoint: .bottom)) } }
    }
}

extension Loga {
    static let barvy: [String: [Color]] = {
        guard let u = Bundle.main.url(forResource: "barvy", withExtension: "json"), let d = try? Data(contentsOf: u), let x = try? JSONDecoder().decode([String: [String]].self, from: d) else { return [:] }
        return x.mapValues { $0.compactMap(Barva.hex) }.filter { $0.value.count == 2 }
    }()
}
