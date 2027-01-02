import SwiftUI

struct NahledVic: View {
    let x: Vic
    @Environment(Velin.self) var v
    @Environment(\.dynamicTypeSize) private var pismo
    static let vyska: CGFloat = 78
    var body: some View {
        Group {
            switch x {
            case .prace where !bezi.isEmpty: prace
            case .oblasti where !posledni.isEmpty: galerie
            case .vysledky where dny != nil: graf
            case .ucty where platba != nil: ucty
            case .email where v.emaily.data?.isEmpty == false: email
            case .rutiny where v.rutiny.data?.isEmpty == false: rutiny
            default: Ikona(znak: x.znak, strana: 46)
            }
        }.frame(maxWidth: .infinity, minHeight: Self.vyska, maxHeight: Self.vyska, alignment: .topLeading).clipped().accessibilityHidden(true)
    }
    private var zive: Bool { v.spojeno && !v.pcSpi && !v.staryPrehled }

    private var bezi: [Ukol] { Array(v.ukoly.filter { !$0.hotovy && $0.procent != nil }.prefix(pismo.isAccessibilitySize ? 1 : 2)) }
    private var prace: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(bezi) { u in
                let p = min(100, max(0, u.procent ?? 0))
                VStack(spacing: 5) {
                    HStack(spacing: 6) { Text(Tajne.zakryj(u.text)).lineLimit(pismo.isAccessibilitySize ? 2 : 1); Spacer(minLength: 0); Text("\(p) %").monospacedDigit().fixedSize() }.font(.footnote.weight(.medium)).foregroundStyle(Barva.text)
                    CaraPrace(podil: Double(p) / 100, zive: zive)
                }
            }
        }
    }

    private var posledni: [Vystup] { Array(v.posledniVidea.prefix(3)) }
    private var galerie: some View { HStack(spacing: 7) { ForEach(posledni) { MaleVideo(x: $0) } } }

    private var dny: [(den: Date, n: Int)]? {
        guard let d = v.vysledky.data, let k = v.vysledky.kdy, v.ted().timeIntervalSince(k) < 86400, d.videa.contains(where: { $0.vydano != nil }) else { return nil }
        return VysledkyVidei.pocty(d.videa.compactMap(\.vydano), ted: v.ted())
    }
    private var graf: some View {
        let d = dny ?? [], m = max(1, d.map(\.n).max() ?? 1)
        return HStack(alignment: .bottom, spacing: 5) {
            ForEach(d, id: \.den) { x in
                let dnes = Cas.kalendar.isDate(x.den, inSameDayAs: v.ted())
                VStack(spacing: 3) {
                    Spacer(minLength: 0)
                    RoundedRectangle(cornerRadius: 4, style: .continuous).fill(dnes ? Barva.hlavni : Barva.slabsi.opacity(0.45)).frame(height: x.n == 0 ? 2 : max(6, 58 * Double(x.n) / Double(m)))
                    Text(Cas.zkratkaDne(x.den)).font(.system(size: 13, weight: dnes ? .semibold : .regular)).foregroundStyle(dnes ? Barva.text : Barva.slabsi)
                }.frame(maxWidth: .infinity)
            }
        }.dynamicTypeSize(.large)
    }

    private var platba: Ucet? { v.ucty.data?.filter { $0.platba.map { $0 >= Cas.kalendar.startOfDay(for: v.ted()) } ?? false }.min { $0.platba! < $1.platba! } }
    private var ucty: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let u = platba, let d = u.platba {
                let n = Cas.dnu(od: v.ted(), do: d)
                Text(n == 0 ? "dnes" : n == 1 ? "zítra" : "za " + Cesky.pocet(n, "den", "dny", "dní")).font(.title2.weight(.bold)).foregroundStyle(Barva.text).lineLimit(1).minimumScaleFactor(0.7)
                Text(u.sluzba).font(.subheadline.weight(.medium)).foregroundStyle(Barva.text).lineLimit(1)
            }
        }
    }
    private var email: some View {
        HStack(alignment: .top, spacing: 9) {
            Ikona(znak: "envelope", strana: 36)
            if let e = v.emaily.data?.first {
                VStack(alignment: .leading, spacing: 1) {
                    Text(Tajne.zakryj(e.odesilatel)).font(.subheadline.weight(.medium)).foregroundStyle(Barva.text).lineLimit(2)
                    if let o = e.cekaOd { Text("čeká " + Cas.trvani(o, v.ted())).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(1) }
                }
            }
        }
    }
    private var rutiny: some View {
        let r = Rutina.serad(v.rutiny.data ?? [])
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(20), spacing: 7), count: 5), alignment: .leading, spacing: 7) {
            ForEach(r.prefix(15)) { x in
                switch zive && !v.rutiny.pcSpi ? x.stav : .nevim {
                case .ok: Circle().fill(Barva.slabsi).frame(width: 20, height: 20)
                case .nevim: Circle().strokeBorder(Barva.slabsi, lineWidth: 1.5).frame(width: 20, height: 20)
                case .pozor, .chyba: Image(systemName: "exclamationmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Barva.naBarve).frame(width: 20, height: 20).background(Barva.plna(x.stav), in: Circle())
                }
            }
        }
    }
}

struct MaleVideo: View {
    let x: Vystup
    @Environment(Velin.self) var v
    @State private var obraz: UIImage?
    var body: some View {
        Barva.plocha2.overlay { if let obraz { Image(uiImage: obraz).resizable().scaledToFill() } }
            .frame(maxWidth: 46, maxHeight: .infinity).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .task(id: x.nahled) {
                guard obraz == nil, let n = x.nahled, let d = try? await v.spojeni?.volej("GET", n, nil), let u = UIImage(data: d) else { return }
                obraz = await u.byPreparingThumbnail(ofSize: CGSize(width: 150, height: 150 * u.size.height / max(u.size.width, 1)))
            }
    }
}

struct CaraPrace: View {
    let podil: Double
    var zive = true
    @Environment(\.accessibilityReduceMotion) private var bezPohybu
    var body: some View {
        Capsule().fill(Barva.okraj).frame(height: 5).overlay(alignment: .leading) {
            GeometryReader { g in
                let w = max(5, g.size.width * min(1, max(0, podil)))
                Capsule().fill(zive ? Barva.prubeh : Barva.slabsi).frame(width: w).animation(.easeOut(duration: 0.5), value: podil)
                    .overlay { if zive, !bezPohybu, w > 20 { LeskCary().allowsHitTesting(false).accessibilityHidden(true) } }
                    .clipShape(Capsule())
            }
        }
    }
}

private struct LeskCary: UIViewRepresentable {
    func makeUIView(context: Context) -> Platno { Platno() }
    func updateUIView(_ p: Platno, context: Context) {}
    final class Platno: UIView {
        private let svetlo = CAGradientLayer()
        private var sirka: CGFloat = 0
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false; isAccessibilityElement = false; clipsToBounds = true
            svetlo.colors = [UIColor.white.withAlphaComponent(0).cgColor, UIColor.white.withAlphaComponent(0.55).cgColor, UIColor.white.withAlphaComponent(0).cgColor]
            svetlo.startPoint = CGPoint(x: 0, y: 0.5); svetlo.endPoint = CGPoint(x: 1, y: 0.5)
            layer.addSublayer(svetlo)
        }
        required init?(coder: NSCoder) { nil }
        override func layoutSubviews() {
            super.layoutSubviews()
            guard abs(bounds.width - sirka) > 0.5 || svetlo.bounds.height != bounds.height else { return }
            sirka = bounds.width
            CATransaction.begin(); CATransaction.setDisableActions(true)
            svetlo.bounds = CGRect(x: 0, y: 0, width: 26, height: bounds.height); svetlo.position = CGPoint(x: -13, y: bounds.midY)
            CATransaction.commit()
            rozjed()
        }
        override func didMoveToWindow() { super.didMoveToWindow(); rozjed() }
        private func rozjed() {
            svetlo.removeAllAnimations()
            guard window != nil, sirka > 20 else { return }
            let a = CABasicAnimation(keyPath: "position.x"), ted = svetlo.convertTime(CACurrentMediaTime(), from: nil)
            a.fromValue = -13; a.toValue = sirka + 13; a.duration = 2
            a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            let s = CAAnimationGroup()
            s.animations = [a]; s.duration = 3; s.repeatCount = .infinity; s.isRemovedOnCompletion = false
            s.beginTime = ted - ted.truncatingRemainder(dividingBy: 3)
            s.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 60, preferred: 30)
            svetlo.add(s, forKey: "lesk")
        }
    }
}
