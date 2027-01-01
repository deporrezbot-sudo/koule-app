import SwiftUI
import UIKit

@MainActor
final class Dychani: ObservableObject {
    static let spolecne = Dychani()
    @Published var pohyb: Emko.Pohyb = .stoji
    @Published var jemne = false
    @Published var video = false
    @Published private(set) var usporny = ProcessInfo.processInfo.isLowPowerModeEnabled
    private init() {
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { _ in
            Task { @MainActor in Dychani.spolecne.usporny = ProcessInfo.processInfo.isLowPowerModeEnabled }
        }
    }
    func nastav<T: Equatable>(_ k: ReferenceWritableKeyPath<Dychani, T>, _ n: T) { if self[keyPath: k] != n { self[keyPath: k] = n } }
}

struct Nadech {
    let perioda: Double, kryti: Double, zvetseni: Double
    let tvar: (Double) -> Double
    private static func vlna(_ u: Double) -> Double { (1 + cos(2 * .pi * u)) / 2 }
    private static func udery(_ u: Double) -> Double {
        func s(_ c: Double) -> Double { exp(-pow((u - c) / (u < c ? 0.035 : 0.1), 2)) }
        return min(1, s(0.12) + 0.8 * s(0.38))
    }
    init?(_ p: Emko.Pohyb) {
        switch p {
        case .klid: (perioda, kryti, zvetseni, tvar) = (6, 0.16, 0.04, Self.vlna)
        case .dycha: (perioda, kryti, zvetseni, tvar) = (3, 0.42, 0.11, Self.vlna)
        case .hori: (perioda, kryti, zvetseni, tvar) = (2, 0.55, 0.09, Self.udery)
        case .stoji, .vlni: return nil
        }
    }
    func sytost(_ u: Double, _ mira: Double) -> Double { 1 - min(0.8, kryti * mira) * (1 - tvar(u)) }
    func velikost(_ u: Double, _ mira: Double) -> Double { 1 + zvetseni * mira * tvar(u) }
}

struct DychajiciZare: UIViewRepresentable {
    var barvy: [(UIColor, Double)]
    var pohyb: Emko.Pohyb
    var sila: Sila?
    var mira = 1.0
    var stoji = false
    func makeUIView(context: Context) -> Vrstva { Vrstva() }
    func updateUIView(_ v: Vrstva, context: Context) { v.nastav(self) }

    final class Vrstva: UIView {
        private let g = CAGradientLayer()
        private var d: DychajiciZare?, klic = "", odkaz: CADisplayLink?, hladka = 0.0, zbyva = (kryti: 0.0, zvetseni: 0.0)
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false; isAccessibilityElement = false
            g.type = .radial; g.startPoint = CGPoint(x: 0.5, y: 0.5); g.endPoint = CGPoint(x: 1, y: 1)
            layer.addSublayer(g)
            NotificationCenter.default.addObserver(self, selector: #selector(zmena), name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
        }
        required init?(coder: NSCoder) { nil }
        @objc private func zmena() { rozjed() }
        func nastav(_ n: DychajiciZare) {
            d = n
            tise { g.colors = n.barvy.map(\.0.cgColor); g.locations = n.barvy.map { NSNumber(value: $0.1) } }
            rozjed()
        }
        override func layoutSubviews() { super.layoutSubviews(); tise { g.bounds = bounds; g.position = CGPoint(x: bounds.midX, y: bounds.midY) } }
        override func didMoveToWindow() { super.didMoveToWindow(); klic = ""; rozjed() }
        private func tise(_ a: () -> Void) { CATransaction.begin(); CATransaction.setDisableActions(true); a(); CATransaction.commit() }

        private func rozjed() {
            guard let d, window != nil else { odkaz?.invalidate(); odkaz = nil; g.removeAllAnimations(); klic = ""; return }
            let stoji = d.stoji || UIAccessibility.isReduceMotionEnabled, n = "\(d.pohyb)|\(d.mira)|\(stoji)"
            guard n != klic else { return }
            let predtim = klic.isEmpty ? nil : g.presentation()?.opacity, predtimVelke = Double(g.presentation()?.transform.m11 ?? 1)
            klic = n
            odkaz?.invalidate(); odkaz = nil; g.removeAllAnimations()
            let zaklad = d.pohyb == .stoji ? 0.7 : d.pohyb == .vlni ? 0.65 : 0.95
            tise { g.opacity = Float(zaklad); g.transform = CATransform3DIdentity }
            var nove = zaklad
            if !stoji, d.pohyb == .vlni {
                hladka = 0; zbyva = predtim.map { (Double($0) - zaklad, predtimVelke - 1) } ?? (0, 0)
                hlas()
                let o = CADisplayLink(target: Prostrednik(self), selector: #selector(Prostrednik.tik))
                o.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30); o.add(to: .main, forMode: .common); odkaz = o
            } else if !stoji, let k = Nadech(d.pohyb) {
                let ted = g.convertTime(CACurrentMediaTime(), from: nil), zbytek = ted.truncatingRemainder(dividingBy: k.perioda)
                let body = (0...48).map { Double($0) / 48 }
                func smycka(_ cesta: String, _ h: [Double]) {
                    let a = CAKeyframeAnimation(keyPath: cesta)
                    a.values = h; a.keyTimes = body.map { NSNumber(value: $0) }; a.duration = k.perioda; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
                    a.beginTime = ted - zbytek; a.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
                    g.add(a, forKey: cesta)
                }
                smycka("opacity", body.map { k.sytost($0, d.mira) }); smycka("transform.scale", body.map { k.velikost($0, d.mira) })
                nove = k.sytost(zbytek / k.perioda, d.mira)
            }
            if let predtim, abs(Double(predtim) - nove) > 0.02, d.pohyb != .vlni {
                let a = CABasicAnimation(keyPath: "opacity")
                a.fromValue = Double(predtim) - nove; a.toValue = 0; a.isAdditive = true; a.duration = 0.7; a.timingFunction = CAMediaTimingFunction(name: .easeOut)
                g.add(a, forKey: "prechod")
            }
        }
        fileprivate func hlas() {
            let c = Double(min(1, max(0, d?.sila?.ted ?? 0))), m = min(1, d?.mira ?? 1)
            hladka += (c - hladka) * (c > hladka ? 0.5 : 0.16)
            zbyva = (zbyva.kryti * 0.87, zbyva.zvetseni * 0.87)
            tise { g.opacity = Float(min(1, 0.65 + 0.35 * hladka + zbyva.kryti)); let z = 1 + 0.2 * m * hladka + zbyva.zvetseni; g.transform = CATransform3DMakeScale(z, z, 1) }
        }
    }
    private final class Prostrednik: NSObject {
        weak var v: Vrstva?
        init(_ v: Vrstva) { self.v = v }
        @MainActor @objc func tik() { v?.hlas() }
    }
}

struct ZareZespodu: View {
    var doba: Doba
    var pohyb: Emko.Pohyb?
    var sila: Sila?
    var detail = false
    @ObservedObject private var d = Dychani.spolecne
    private func b(_ v: UInt32, _ k: Double = 1) -> UIColor { UIColor(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255, alpha: k) }
    var body: some View {
        let o = UIScreen.main.bounds, p = pohyb ?? d.pohyb, r = o.width * 1.72
        DychajiciZare(barvy: barvy(p == .hori), pohyb: p, sila: sila ?? Poslech.spolecny.sila, mira: (pohyb == nil && (d.jemne || detail) ? 0.5 : 1) * (doba == .den ? 0.6 : 1), stoji: d.usporny || (d.video && pohyb == nil))
            .frame(width: r, height: r).position(x: o.width * 0.5, y: o.height * 0.95).frame(width: o.width, height: o.height).allowsHitTesting(false).accessibilityHidden(true)
    }
    private func barvy(_ hori: Bool) -> [(UIColor, Double)] {
        let c: (UInt32, UInt32) = switch (doba, hori) {
        case (.den, false): (0xffa886, 0xf79fb0)
        case (.den, true): (0xff9a5c, 0xffa886)
        case (.vecer, false): (0x8a0f16, 0x4a0a10)
        case (.noc, false): (0x640d14, 0x38080c)
        case (_, true): (0x6e290b, 0x451909)
        }
        return [(b(c.0), 0), (b(c.1), 0.38), (b(c.1, 0.35), 0.62), (b(c.1, 0), 1)]
    }
}
