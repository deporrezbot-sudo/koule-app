import SwiftUI
import UIKit

struct Zalozky: UIViewControllerRepresentable {
    let v: Velin, zamek: Zamek, cesty: Cesty, zalozka: Zalozka
    @Environment(\.scenePhase) private var faze
    func makeUIViewController(context: Context) -> ZalozkyVC { ZalozkyVC(v, zamek, cesty, zalozka, faze) }
    func updateUIViewController(_ c: ZalozkyVC, context: Context) { if c.prostredi.faze != faze { c.prostredi.faze = faze }; c.ukaz(zalozka) }
}
final class ProstrediZalozek: ObservableObject { @Published var faze: ScenePhase; init(_ f: ScenePhase) { faze = f } }

private struct Zalozkova: View {
    let z: Zalozka
    @ObservedObject var p: ProstrediZalozek
    var body: some View {
        Group {
            switch z {
            case .dnes: PrehledView()
            case .schvalit: SchvalitView().onAppear { HlidacStartu.spolecny.obsah() }
            case .jarvis: ChatZalozka().onAppear { HlidacStartu.spolecny.obsah() }
            case .kalendar: NavigationStack { KalendarView() }.onAppear { HlidacStartu.spolecny.obsah() }
            case .vic: VicView().onAppear { HlidacStartu.spolecny.obsah() }
            }
        }.tint(Barva.akcent).toggleStyle(Prepinac()).environment(\.scenePhase, p.faze).environment(\.locale, Locale(identifier: "cs_CZ"))
    }
}

@MainActor
final class ZalozkyVC: UIViewController, UIGestureRecognizerDelegate {
    static let rada: [Zalozka] = [.dnes, .schvalit, .kalendar, .vic]
    static var zakazDo = Date.distantPast, drziOsu = false
    let prostredi: ProstrediZalozek
    private let v: Velin, zamek: Zamek, cesty: Cesty
    private var deti: [Zalozka: UIViewController] = [:]
    private var ted: Zalozka
    private var vedle: Zalozka?
    private var smer: CGFloat = 1
    private var beh = 0
    init(_ v: Velin, _ zamek: Zamek, _ cesty: Cesty, _ z: Zalozka, _ f: ScenePhase) { self.v = v; self.zamek = zamek; self.cesty = cesty; ted = z; prostredi = ProstrediZalozek(f); super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear; view.clipsToBounds = true
        pridej(ted)
        let p = UIPanGestureRecognizer(target: self, action: #selector(tah)); p.delegate = self; p.maximumNumberOfTouches = 1
        view.addGestureRecognizer(p)
    }
    private func dite(_ z: Zalozka) -> UIViewController {
        if let d = deti[z] { return d }
        let d = UIHostingController(rootView: Zalozkova(z: z, p: prostredi).environment(v).environmentObject(zamek).environmentObject(cesty))
        d.view.backgroundColor = .clear; deti[z] = d
        return d
    }
    private func pridej(_ z: Zalozka) {
        let d = dite(z)
        if d.parent == nil { addChild(d); view.addSubview(d.view); d.didMove(toParent: self) }
        d.view.layer.removeAllAnimations()
        d.view.transform = .identity; d.view.alpha = 1; d.view.isHidden = false; view.bringSubviewToFront(d.view); srovnej(d)
    }
    private func srovnej(_ d: UIViewController) { d.view.bounds = CGRect(origin: .zero, size: view.bounds.size); d.view.center = CGPoint(x: view.bounds.midX, y: view.bounds.midY) }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); for d in children { srovnej(d) } }
    private func uber(_ z: Zalozka) { guard let d = deti[z], d.parent != nil else { return }; d.willMove(toParent: nil); d.view.removeFromSuperview(); d.removeFromParent(); d.view.transform = .identity; d.view.alpha = 1; d.view.isHidden = false }
    private func uklid() { for k in deti.keys where k != ted && k != vedle { uber(k) } }
    private static let poradi: [Zalozka] = [.dnes, .schvalit, .jarvis, .kalendar, .vic]
    func ukaz(_ z: Zalozka) {
        guard isViewLoaded, z != ted else { return }
        beh += 1
        let b = beh, stara = ted, s = deti[stara]?.view, n = dite(z).view!
        vedle = nil; ted = z; pridej(z)
        let prolnout = view.window != nil && s?.isHidden == false
        for (k, d) in deti where k != z && d.parent != nil && !(prolnout && k == stara) { d.view.isHidden = true }
        if prolnout, let s {
            let x: CGFloat = UIAccessibility.isReduceMotionEnabled ? 0 : (Self.poradi.firstIndex(of: z) ?? 0) > (Self.poradi.firstIndex(of: stara) ?? 0) ? 22 : -22
            n.alpha = 0; n.transform = CGAffineTransform(translationX: x, y: 0)
            DispatchQueue.main.async { [weak self] in
                guard let self, b == self.beh else { return }
                UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 1, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState]) { n.alpha = 1; n.transform = .identity }
                UIView.animate(withDuration: 0.12, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState, .curveEaseOut]) { s.alpha = 0 } completion: { [weak self] _ in
                    guard let self, self.ted != stara, self.vedle != stara else { return }
                    s.isHidden = true
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in guard let self, b == self.beh else { return }; self.uklid() }
    }

    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard let p = g as? UIPanGestureRecognizer, vedle == nil, !Self.drziOsu, Date() > Self.zakazDo, !v.bezListy, presentedViewController == nil else { return false }
        let r = p.velocity(in: view)
        guard abs(r.x) > abs(r.y) * 1.4, let i = Self.rada.firstIndex(of: ted), Self.rada.indices.contains(i + (r.x < 0 ? 1 : -1)) else { return false }
        switch ted {
        case .dnes: if !cesty.dnes.isEmpty || v.plochaZaneprazdnena || (!v.bezPlochy && !v.plochaNaKonci) { return false }
        case .vic: if !cesty.vic.isEmpty { return false }
        default: break
        }
        var x = view.hitTest(p.location(in: view), with: nil)
        while let y = x, y !== view { if let s = y as? UIScrollView, s.isScrollEnabled, s.contentSize.width > s.bounds.width + 1 { return false }; x = y.superview }
        return true
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy o: UIGestureRecognizer) -> Bool { o is UIPanGestureRecognizer && o.view is UIScrollView }
    @objc private func tah(_ g: UIPanGestureRecognizer) {
        let w = max(1, view.bounds.width), t = g.translation(in: view).x
        switch g.state {
        case .began:
            guard let i = Self.rada.firstIndex(of: ted) else { return }
            smer = g.velocity(in: view).x < 0 ? 1 : -1
            guard Self.rada.indices.contains(i + Int(smer)) else { return }
            let z = Self.rada[i + Int(smer)]
            view.endEditing(true); vedle = z
            if z == .dnes { v.plochaNaPosledni += 1 }
            pridej(z); posun(t, w)
        case .changed: posun(t, w)
        case .ended, .cancelled, .failed:
            guard let z = vedle else { return }
            let r = g.velocity(in: view).x, dal = g.state == .ended && (-smer * (t + r * 0.18) > w * 0.45)
            let stara = ted
            beh += 1; let b = beh
            if dal { ted = z; v.zalozka = z; UISelectionFeedbackGenerator().selectionChanged() }
            UIView.animate(withDuration: 0.34, delay: 0, usingSpringWithDamping: 1, initialSpringVelocity: min(3, abs(r) / w), options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.deti[stara]?.view.transform = dal ? CGAffineTransform(translationX: -self.smer * w, y: 0) : .identity
                self.deti[z]?.view.transform = dal ? .identity : CGAffineTransform(translationX: self.smer * w, y: 0)
            } completion: { _ in
                guard b == self.beh else { return }
                self.vedle = nil; self.uklid()
            }
        default: break
        }
    }
    private func posun(_ t: CGFloat, _ w: CGFloat) {
        guard let z = vedle else { return }
        let x = smer > 0 ? min(0, max(-w, t)) : max(0, min(w, t))
        deti[ted]?.view.transform = CGAffineTransform(translationX: x, y: 0)
        deti[z]?.view.transform = CGAffineTransform(translationX: x + smer * w, y: 0)
    }
}
