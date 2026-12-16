import SwiftUI
import AVKit
import PDFKit

struct PasUkazek: View {
    @EnvironmentObject var stav: Stav
    @State private var otevrena: UkazkaSouboru?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(stav.ukazky) { u in
                    Button { otevrena = u } label: {
                        HStack(spacing: 8) {
                            Image(systemName: u.druh == "video" ? "play.rectangle.fill" : u.druh == "pdf" ? "doc.richtext.fill" : "photo.fill")
                                .foregroundStyle(Color(red: 0.88, green: 0.08, blue: 0.12))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(u.popis.isEmpty ? u.nazev : u.popis).font(.footnote.weight(.semibold)).lineLimit(2).multilineTextAlignment(.leading)
                                Text(Cesky.jmeno(u.agent)).font(.caption2).foregroundStyle(.white.opacity(0.45))
                            }
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .foregroundStyle(.white)
                    .containerRelativeFrame(.horizontal, count: 2, spacing: 8)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 20, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .padding(.top, 10)
        .fullScreenCover(item: $otevrena) { u in ProhlizecUkazky(ukazka: u).environmentObject(stav) }
    }
}

struct ProhlizecUkazky: View {
    @EnvironmentObject var stav: Stav
    @Environment(\.dismiss) private var zavri
    let ukazka: UkazkaSouboru
    @State private var soubor: URL?
    @State private var chyba = ""

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            Group {
                if let soubor {
                    switch ukazka.druh {
                    case "video": VideoPlayer(player: AVPlayer(url: soubor)).ignoresSafeArea()
                    case "pdf": PdfView(url: soubor)
                    default:
                        if let img = UIImage(contentsOfFile: soubor.path) {
                            ScrollView([.horizontal, .vertical]) { Image(uiImage: img).resizable().scaledToFit().frame(maxWidth: .infinity) }
                        }
                    }
                } else if !chyba.isEmpty {
                    Text(chyba).foregroundStyle(.white.opacity(0.7)).padding()
                } else {
                    ProgressView("Stahuji…").tint(.white).foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Button { zavri() } label: {
                Image(systemName: "xmark.circle.fill").font(.system(size: 30)).foregroundStyle(.white.opacity(0.8))
            }
            .padding(16)
        }
        .overlay(alignment: .bottomLeading) {
            Text(ukazka.popis.isEmpty ? ukazka.nazev : ukazka.popis)
                .font(.footnote).foregroundStyle(.white.opacity(0.7)).padding(16)
                .allowsHitTesting(false)
        }
        .task {
            do { soubor = try await stav.api.stahni(ukazka) } catch { chyba = error.localizedDescription }
        }
    }
}

struct PdfView: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.backgroundColor = .black
        v.document = PDFDocument(url: url)
        return v
    }
    func updateUIView(_ v: PDFView, context: Context) {}
}
