import SwiftUI

struct HlasView: View {
    @EnvironmentObject var v: Velin
    @StateObject private var h: HlasovyRezim
    init(_ v: Velin) { _h = StateObject(wrappedValue: HlasovyRezim(v)) }
    var body: some View {
        VStack(spacing: 0) {
            HStack { Spacer(); Button { h.zavri(); v.hlasOtevren = false } label: { Image(systemName: "xmark").font(.title3).frame(width: 44, height: 44) }.accessibilityLabel("Zavřít") }.padding(.horizontal, 12)
            KouleView(ovladac: h.koule).aspectRatio(1, contentMode: .fit).padding(.horizontal, 12).contentShape(Circle()).onTapGesture { h.klepnuti() }
                .accessibilityElement().accessibilityLabel("Jarvis").accessibilityHint("Klepni a mluv").accessibilityAddTraits(.isButton).accessibilityAction { h.klepnuti() }
            Text(popisek).font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.6)).padding(.bottom, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !h.prepis.isEmpty { Text(h.prepis).foregroundStyle(.white.opacity(0.6)).frame(maxWidth: .infinity, alignment: .trailing).multilineTextAlignment(.trailing) }
                    if !h.odpoved.isEmpty { TextOdpovedi(text: h.odpoved) }
                    if !h.chyba.isEmpty { Text(h.chyba).foregroundStyle(Barva.pozor) }
                }.padding(.horizontal, 20).padding(.bottom, 24)
            }
        }
        .foregroundStyle(.white).background(Color(red: 5/255, green: 8/255, blue: 12/255).ignoresSafeArea())
        .environment(\.colorScheme, .dark).preferredColorScheme(.dark)
        .onChange(of: v.jarvisStav) { h.obarvi() }.onDisappear { h.zavri() }
    }
    private var popisek: String { switch h.faze { case .klid: return "Klepni a mluv"; case .posloucha: return "Poslouchám…"; case .premysli: return h.bezSpojeni ? "Čekám na spojení…" : "Jarvis pracuje…"; case .mluvi: return "Mluvím, klepnutím přerušíš"; case .chyba: return "Klepni a zkus to znovu" } }
}
