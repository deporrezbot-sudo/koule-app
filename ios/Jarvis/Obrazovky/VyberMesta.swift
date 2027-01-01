import SwiftUI

struct VyberMesta: View {
    @ObservedObject private var p = PocasiStav.spolecny
    @Environment(\.dismiss) private var zavri
    @State private var hledam = ""
    @State private var nalez: [Mesto]?
    @State private var chyba = false
    @FocusState private var pise: Bool
    private var dotaz: String { hledam.trimmingCharacters(in: .whitespaces) }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) { Image(systemName: "magnifyingglass").foregroundStyle(Barva.slabsi); TextField("Město nebo obec", text: $hledam).focused($pise).autocorrectionDisabled().submitLabel(.search) }.padding(.horizontal, 15).frame(height: 46).background(Barva.plocha2, in: Capsule())
                    if let n = nalez, dotaz.count > 1 {
                        if n.isEmpty { Text("Takové místo jsem nenašel.").foregroundStyle(Barva.slabsi) }
                        else {
                            Karta { VStack(spacing: 0) { ForEach(n) { m in
                                Button { p.vyber(m); zavri() } label: {
                                    HStack { VStack(alignment: .leading, spacing: 2) { Text(m.name).font(.body.weight(.semibold)); if !m.kde.isEmpty { Text(m.kde).font(.footnote).foregroundStyle(Barva.slabsi) } }; Spacer(); if m.id == p.mesto?.id { Image(systemName: "checkmark") } }.frame(minHeight: 52).contentShape(Rectangle())
                                }.buttonStyle(Stisk())
                                if m.id != n.last?.id { Divider().overlay(Barva.kartaOkraj) }
                            } } }
                        }
                    } else if chyba { Text("Hledání teď nejde, zkontroluj připojení.").foregroundStyle(Barva.slabsi) }
                    else if let m = p.mesto { Text("Teď ukazuju: \(m.name)").foregroundStyle(Barva.slabsi) }
                    Text("Polohu telefonu nečtu. Počasí je z Open-Meteo.com.").font(.footnote).foregroundStyle(Barva.slabsi)
                }.padding(18)
            }
            .scrollDismissesKeyboard(.immediately).background(Barva.plocha.ignoresSafeArea()).foregroundStyle(Barva.text)
            .navigationTitle("Počasí").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { zavri() } } }
        }
        .onAppear { pise = true }
        .task(id: dotaz) {
            chyba = false
            guard dotaz.count > 1 else { nalez = nil; return }
            try? await Task.sleep(for: .milliseconds(350)); guard !Task.isCancelled else { return }
            do { let n = try await PocasiStav.hledej(dotaz); if !Task.isCancelled { nalez = n } } catch { if !Task.isCancelled { nalez = nil; chyba = true } }
        }
    }
}
