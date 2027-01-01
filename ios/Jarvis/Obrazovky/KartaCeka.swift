import SwiftUI

struct KartaCeka: View {
    @EnvironmentObject var v: Velin
    @Environment(\.dynamicTypeSize) private var pismo
    @Environment(\.podrzeno) private var podrzeno
    @State private var nacteno: Nacteno?
    struct Nacteno { let id: String; var obraz: UIImage?, popis: String }
    private static var minule: Nacteno?
    private var veci: [Otazka] { v.keSchvaleni }

    var body: some View {
        VStack(spacing: 0) {
            if let o = veci.first {
                Button { jdi(o) } label: { if o.vystupId != nil { velka(o) } else { slovem(o) } }.buttonStyle(Stisk())
                    .accessibilityElement(children: .ignore).accessibilityLabel("Čeká na tebe \(v.cekaNaTebe): \(nazev(o))").accessibilityAddTraits(.isButton)
            }
            if veci.count > 1 { radek(veci[1]) }
            if zbytek > 0 { konec }
        }
        .sklo().clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).shadow(color: Barva.stin, radius: 12, y: 7)
        .animation(.snappy, value: veci.map(\.id))
        .task(id: "\(veci.first?.vystupId ?? "")\(v.spojeno)") { await nacti(veci.first?.vystupId) }
    }
    private func jdi(_ o: Otazka?) {
        if podrzeno?.wrappedValue == true { podrzeno?.wrappedValue = false; return }
        if let o { v.cil = .otazka(o.id) }
        v.zalozka = .schvalit
    }

    private var obraz: Nacteno? { [nacteno, Self.minule].compactMap { $0 }.first { $0.id == veci.first?.vystupId } }
    private func velka(_ o: Otazka) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [Color(red: 0.23, green: 0.19, blue: 0.36), Color(red: 0.09, green: 0.08, blue: 0.12)], startPoint: .top, endPoint: .bottom)
                .overlay { if let i = obraz?.obraz { Image(uiImage: i).resizable().interpolation(.high).scaledToFill().transition(.opacity) } }.clipped()
            LinearGradient(colors: [.clear, Color(red: 0.09, green: 0.08, blue: 0.12).opacity(0.88)], startPoint: UnitPoint(x: 0.5, y: 0.4), endPoint: .bottom)
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Čeká na tebe").font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.85))
                    Text(nazev(o)).font(.title2.weight(.bold)).foregroundStyle(.white).lineLimit(pismo.isAccessibilitySize ? 5 : o.oVideu ? 2 : 3).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: o.oVideu ? "play.fill" : "arrow.right").font(.system(size: 19, weight: .semibold)).foregroundStyle(Barva.cerna).frame(width: 50, height: 50).background(.white, in: Circle())
            }.padding(18)
        }.frame(height: pismo.isAccessibilitySize ? 400 : 238).frame(maxWidth: .infinity).contentShape(Rectangle())
    }
    private func slovem(_ o: Otazka) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(o.castka != nil ? "Žádost o kredity" : "Čeká na tebe").font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi)
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(nazev(o)).font(.title2.weight(.bold)).foregroundStyle(Barva.text).lineLimit(4).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                    if let c = o.castka { Text("Nejvýš \(c)").font(.subheadline).foregroundStyle(Barva.slabsi) }
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.right").font(.system(size: 19, weight: .semibold)).foregroundStyle(Barva.naBarve).frame(width: 50, height: 50).background(Barva.hlavni, in: Circle())
            }
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
    }
    private func radek(_ o: Otazka) -> some View {
        Button { jdi(o) } label: {
            HStack(spacing: 14) {
                LogoVeci(vec: o.oKreditech ? Vec(znak: "creditcard") : .agent(o.agent))
                VStack(alignment: .leading, spacing: 2) {
                    Text(nazev(o)).font(.body.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(1)
                    Text(o.oKreditech ? "Žádost o kredity" + (o.castka.map { ", nejvýš \($0)" } ?? "") : o.oVideu ? "Video, \(Cesky.jmeno(o.agent))" : Cesky.jmeno(o.agent)).font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(1)
                }
                Spacer(minLength: 0); Sipka()
            }.padding(.horizontal, 18).padding(.vertical, 12).contentShape(Rectangle())
        }.buttonStyle(Stisk()).accessibilityElement(children: .combine)
    }
    private var zbytek: Int { max(0, veci.count - 2) + v.vOkne }
    private var konec: some View {
        let d = max(0, veci.count - 2), pc = v.vOkne
        let t = veci.isEmpty ? "\((2...4).contains(pc) ? "Čekají" : "Čeká") \(Cesky.pocet(pc, "věc", "věci", "věcí")) jen v okně na PC" : [d > 0 ? "A \(Cesky.pocet(d, "další", "další", "dalších"))" : nil, pc > 0 ? (d > 0 ? "" : "Ještě ") + "\(pc) jen na PC" : nil].compactMap { $0 }.joined(separator: ", ")
        return VStack(spacing: 0) {
            if !veci.isEmpty { Divider().padding(.horizontal, 18) }
            Button { jdi(nil) } label: {
                HStack(spacing: 14) { if veci.isEmpty { Ikona(znak: "desktopcomputer") }; Text(t).font(veci.isEmpty ? .body.weight(.semibold) : .subheadline).foregroundStyle(veci.isEmpty ? Barva.text : Barva.slabsi).multilineTextAlignment(.leading); Spacer(minLength: 0); Sipka() }
                    .padding(.horizontal, 18).padding(.vertical, 12).contentShape(Rectangle())
            }.buttonStyle(Stisk())
        }
    }
    private func nazev(_ o: Otazka) -> String {
        if o.id == veci.first?.id, let p = obraz?.popis, o.oVideu, !p.isEmpty { return Cesky.nelamat(p) }
        if o.oKreditech, let u = o.ucel, !u.isEmpty { return Cesky.nelamat(u) }
        let r = o.text.split(separator: "\n").first.map(String.init) ?? o.text
        let bez = ["Schválit video: ", "Schválit video "].first(where: r.hasPrefix).map { String(r.dropFirst($0.count)) } ?? r
        return Cesky.nelamat(bez.replacingOccurrences(of: "**", with: ""))
    }
    private func nacti(_ id: String?) async {
        guard let id else { return }
        if obraz?.obraz != nil { return }
        guard let j = try? await v.nacti("api/vystupy?id=\(v.cast(id))", uloz: false), let x = j.pole("vystupy").compactMap(Vystup.init).first(where: { $0.id == id }) else { return }
        var n = Nacteno(id: id, obraz: nil, popis: x.popis)
        nacteno = n
        guard let u = x.nahled, let d = try? await v.spojeni?.volej("GET", u, nil), let i = UIImage(data: d) else { return }
        n.obraz = await i.byPreparingForDisplay() ?? i
        withAnimation(.easeOut(duration: 0.25)) { nacteno = n }
        Self.minule = n
    }
}
