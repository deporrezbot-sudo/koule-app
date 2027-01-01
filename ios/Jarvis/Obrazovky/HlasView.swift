import SwiftUI

struct HlasView: View {
    @EnvironmentObject var v: Velin
    @StateObject private var h: HlasovyRezim
    @ObservedObject private var popredi = Popredi.spolecne
    init(_ v: Velin) { _h = StateObject(wrappedValue: HlasovyRezim(v)) }
    var body: some View {
        VStack(spacing: 0) {
            HStack { Spacer(); Button { h.zavri(); v.hlasOtevren = false } label: { Image(systemName: "xmark").font(.title3).frame(width: 44, height: 44) }.accessibilityLabel("Zavřít") }.padding(.horizontal, 12)
            Emko(velikost: 168, pohyb: pohyb, sila: h.sila, zari: true).padding(.vertical, 70).contentShape(Circle()).onTapGesture { h.klepnuti() }
                .accessibilityElement().accessibilityLabel("Porrez").accessibilityHint("Klepni a mluv").accessibilityAddTraits(.isButton).accessibilityAction { h.klepnuti() }
            Text(popisek).font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.6)).padding(.bottom, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !h.prepis.isEmpty { Text(h.prepis).foregroundStyle(.white.opacity(0.6)).frame(maxWidth: .infinity, alignment: .trailing).multilineTextAlignment(.trailing) }
                    if !h.odpoved.isEmpty { TextOdpovedi(text: h.odpoved) }
                    if !h.chyba.isEmpty { Text(h.chyba).foregroundStyle(Barva.pozor) }
                }.padding(.horizontal, 20).padding(.bottom, 24)
            }
        }
        .foregroundStyle(.white).background { Color(red: 7/255, green: 6/255, blue: 8/255).overlay(alignment: .top) { ZareZespodu(doba: .vecer, pohyb: pohyb, sila: h.sila) }.clipped().ignoresSafeArea() }
        .environment(\.colorScheme, .dark).preferredColorScheme(.dark)
        .onAppear(perform: zacni).onChange(of: v.hlasHned) { zacni() }.onChange(of: popredi.aktivni) { zacni() }
        .onChange(of: v.kPotvrzeni != nil) { _, je in if je { v.hlasHned = false; h.prerus() } }
        .onDisappear { h.zavri() }
    }
    private func zacni() { guard v.hlasHned, popredi.aktivni else { return }; let smi = v.smiPoslouchatHned && v.kPotvrzeni == nil; v.hlasHned = false; if smi { h.hned() } }
    private var pohyb: Emko.Pohyb { switch h.faze { case .posloucha, .mluvi: return .vlni; case .premysli: return .dycha; default: return .klid } }
    private var popisek: String { switch h.faze { case .klid: return "Klepni a mluv"; case .posloucha: return "Poslouchám…"; case .premysli: return h.bezSpojeni ? "Čekám na spojení…" : "Porrez pracuje…"; case .mluvi: return "Mluvím, klepnutím přerušíš"; case .chyba: return "Klepni a zkus to znovu" } }
}
