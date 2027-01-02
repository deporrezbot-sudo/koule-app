import SwiftUI
import AVKit

@MainActor
enum MaleObrazky {
    private static let pamet: NSCache<NSString, UIImage> = { let c = NSCache<NSString, UIImage>(); c.totalCostLimit = 60_000_000; return c }()
    static func mam(_ cesta: String?) -> UIImage? { cesta.flatMap { pamet.object(forKey: $0 as NSString) } }
    static func smaz() { pamet.removeAllObjects() }
    static func nacti(_ cesta: String, _ s: any Spojeni) async -> UIImage? {
        if let o = mam(cesta) { return o }
        guard let d = try? await s.volej("GET", cesta, nil), let u = UIImage(data: d) else { return nil }
        let m = min(1, 720 / max(u.size.width, u.size.height, 1))
        guard let o = await u.byPreparingThumbnail(ofSize: CGSize(width: u.size.width * m, height: u.size.height * m)) else { return nil }
        pamet.setObject(o, forKey: cesta as NSString, cost: Int(o.size.width * o.scale * o.size.height * o.scale * 4))
        return o
    }
}

struct MalyNahled: View {
    let cesta: String?
    let druh: String
    let pomer: Double
    let stopaz: String?
    let popis: String
    let vedle: Bool
    let otevri: () -> Void
    @Environment(Velin.self) var v
    @State private var obraz: UIImage?
    var body: some View {
        Button(action: otevri) {
            Color.clear.aspectRatio(pomer, contentMode: .fit)
                .overlay {
                    ZStack {
                        Rectangle().fill(Barva.plocha2)
                        if let o = obraz ?? MaleObrazky.mam(cesta) { Image(uiImage: o).resizable().scaledToFill() }
                        else if druh != "video" { Image(systemName: druh == "pdf" ? "doc.richtext" : druh == "obrazek" ? "photo" : "doc").font(.title).foregroundStyle(Barva.slabsi) }
                        if druh == "video" { Image(systemName: "play.circle.fill").font(.system(size: 50)).symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.55)) }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(alignment: .bottomTrailing) { stitek }
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(Stisk())
        .frame(maxWidth: vedle ? .infinity : pomer >= 1 ? 300 : max(190, 320 * pomer))
        .accessibilityLabel((druh == "video" ? "Video: " : druh == "pdf" ? "PDF: " : druh == "obrazek" ? "Obrázek: " : "Soubor: ") + popis)
        .task(id: (cesta ?? "") + (v.spojeno ? "+" : "-")) {
            guard obraz == nil, let cesta, let s = v.spojeni else { return }
            obraz = await MaleObrazky.nacti(cesta, s)
        }
    }
    @ViewBuilder private var stitek: some View {
        if let t = stopaz ?? (druh == "pdf" ? "PDF" : nil) {
            Text(t).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 8).padding(.vertical, 3).background(.black.opacity(0.65), in: Capsule()).padding(8)
        }
    }
}

struct ProhlizecPrilohy: View {
    let p: PrilohaZpravy
    @Environment(Velin.self) var v
    @Environment(\.dismiss) private var zavri
    @State private var soubor: URL?
    @State private var obrazek: UIImage?
    @State private var prehravac: AVPlayer?
    @State private var chyba: String?
    @State private var pokus = 0
    var body: some View {
        NavigationStack {
            obsah.frame(maxWidth: .infinity, maxHeight: .infinity).background(Pozadi())
                .navigationTitle(p.nazev).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button { zavri() } label: { Image(systemName: "chevron.down") }.accessibilityLabel("Zavřít") }
                    ToolbarItem(placement: .topBarTrailing) { if let soubor { ShareLink(item: soubor) } }
                }
        }
        .task(id: pokus) {
            chyba = nil
            do {
                let u = try await v.soubor(p)
                if p.druh == "obrazek", let i = UIImage(contentsOfFile: u.path) { obrazek = await i.byPreparingForDisplay() ?? i }
                if p.druh == "video" { prehravac = AVPlayer(url: u) }
                soubor = u
            } catch is CancellationError {} catch { chyba = error.localizedDescription }
        }
        .onDisappear { prehravac?.pause() }
    }
    @ViewBuilder private var obsah: some View {
        if let soubor {
            switch p.druh {
            case "obrazek": if let i = obrazek { Zvetseni(rozmer: i.size) { Image(uiImage: i).resizable() } } else { Prazdno(znak: "photo", text: "Obrázek nejde otevřít") }
            case "video": VideoPlayer(player: prehravac)
            case "pdf": PdfView(url: soubor)
            default: Prazdno(znak: "doc", text: p.nazev)
            }
        } else if let chyba { VStack(spacing: 0) { Prazdno(znak: "exclamationmark.triangle", text: chyba); Button("Zkusit znovu") { pokus += 1 }.buttonStyle(Tlacitko()) } }
        else { ProgressView("Stahuji…") }
    }
}
