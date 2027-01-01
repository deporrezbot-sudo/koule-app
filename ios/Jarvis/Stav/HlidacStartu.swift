import SwiftUI

final class HlidacStartu: @unchecked Sendable {
    static let spolecny = HlidacStartu()
    static let trpelivost = 3.0
    private let zamek = NSLock(), fronta = DispatchQueue(label: "start", qos: .utility)
    private let zacatek = DispatchTime.now()
    private var z = ZaznamStartu(kdy: Date()), historie: [ZaznamStartu] = []
    private var pokus = 0
    private func novyPokus() -> Int { zamek.lock(); defer { zamek.unlock() }; pokus += 1; return pokus }
    private func plati(_ p: Int) -> Bool { zamek.lock(); defer { zamek.unlock() }; return pokus == p && z.obsah == nil }
    @MainActor private var okno: UIWindow?
    @MainActor private var tik: CADisplayLink?, tiku = 0
    @MainActor private weak var velin: Velin?
    @MainActor private weak var zamekAppky: Zamek?
    private static let soubor: URL = {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u.appendingPathComponent("starty.json")
    }()
    private var ms: Int { Int((DispatchTime.now().uptimeNanoseconds - zacatek.uptimeNanoseconds) / 1_000_000) }
    private func zmen(_ f: (inout ZaznamStartu) -> Void) {
        zamek.lock(); f(&z); let kopie = z; zamek.unlock()
        fronta.async { [self] in
            if historie.isEmpty, let d = try? Data(contentsOf: Self.soubor) { historie = (try? JSONDecoder().decode([ZaznamStartu].self, from: d)) ?? [] }
            historie = ZaznamStartu.pridej(kopie, k: historie)
            if let d = try? JSONEncoder().encode(historie) { try? d.write(to: Self.soubor, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
        }
    }
    func krok(_ co: String) { let t = ms; zmen { if $0.obsah == nil, $0.kroky.count < 20 { $0.kroky.append(.init(co: co, ms: t)) } } }
    func starty() async -> [ZaznamStartu] { await withCheckedContinuation { c in fronta.async { [self] in c.resume(returning: historie) } } }
    private var videt: Bool { zamek.lock(); defer { zamek.unlock() }; return z.obsah != nil }

    @MainActor func zacni(_ v: Velin, _ k: Zamek) {
        velin = v; zamekAppky = k; krok("pripraveno")
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [self] _ in MainActor.assumeIsolated { guard !videt else { return }; krok("popredi"); hlidej() } }
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [self] _ in _ = novyPokus() }
        hlidej()
    }
    private func hlidej() {
        let p = novyPokus()
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + Self.trpelivost) { [self] in
            guard plati(p) else { return }
            zmen { $0.stoji = true; $0.pojistka = true }
            DispatchQueue.main.async { [self] in
                MainActor.assumeIsolated {
                    let pozadi = UIApplication.shared.applicationState == .background
                    zmen { $0.stoji = false; $0.naPozadi = pozadi; if pozadi { $0.pojistka = false } }
                    if !pozadi, plati(p) { ukaz() }
                }
            }
        }
    }
    @MainActor func obsah() {
        guard !videt, tik == nil else { return }
        krok("obsah")
        let t = CADisplayLink(target: self, selector: #selector(snimek)); tiku = 0; tik = t; t.add(to: .main, forMode: .common)
    }
    @MainActor @objc private func snimek() {
        tiku += 1; guard tiku >= 2 else { return }
        tik?.invalidate(); tik = nil
        let t = ms; zmen { $0.obsah = t; $0.naPozadi = false }
        okno?.isHidden = true; okno = nil
    }
    @MainActor private func ukaz() {
        guard okno == nil else { return }
        let sceny = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let s = sceny.first(where: { $0.activationState == .foregroundActive }) ?? sceny.first else { krok("bez sceny"); hlidej(); return }
        krok("pojistka")
        let w = UIWindow(windowScene: s); w.windowLevel = .normal + 1; w.overrideUserInterfaceStyle = .dark
        w.rootViewController = Pojistka(stav: zamekAppky?.zamceno == false ? velin?.posledniStav : nil) { [self] in
            okno?.isHidden = true; okno = nil; krok("znovu"); velin?.nactiZnovu(); hlidej()
        }
        okno = w; w.isHidden = false
    }
}

private final class Pojistka: UIViewController {
    private let stav: String?, znovu: () -> Void
    init(stav: String?, znovu: @escaping () -> Void) { self.stav = stav; self.znovu = znovu; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { nil }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.039, green: 0.031, blue: 0.039, alpha: 1)
        func text(_ t: String, _ f: UIFont.TextStyle, _ c: UIColor, tucne: Bool = false) -> UILabel {
            let l = UILabel(); l.text = t; l.numberOfLines = 0; l.textAlignment = .center; l.textColor = c; l.adjustsFontForContentSizeCategory = true
            let p = UIFont.preferredFont(forTextStyle: f); l.font = tucne ? UIFont(descriptor: p.fontDescriptor.withSymbolicTraits(.traitBold) ?? p.fontDescriptor, size: 0) : p
            return l
        }
        var k = UIButton.Configuration.filled(); k.title = "Načíst znovu"; k.cornerStyle = .capsule; k.baseBackgroundColor = .white; k.baseForegroundColor = .black; k.contentInsets = .init(top: 15, leading: 30, bottom: 15, trailing: 30)
        let b = UIButton(configuration: k, primaryAction: UIAction { [znovu] _ in znovu() })
        let s = UIStackView(arrangedSubviews: [text("\(Soukrome.appka) se nenačetl", .title2, .white, tucne: true), stav.map { text($0, .body, UIColor(white: 0.72, alpha: 1)) }, b].compactMap { $0 })
        s.axis = .vertical; s.alignment = .center; s.spacing = 14; s.setCustomSpacing(26, after: s.arrangedSubviews[s.arrangedSubviews.count - 2]); s.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(s)
        NSLayoutConstraint.activate([s.centerYAnchor.constraint(equalTo: view.centerYAnchor), s.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32), s.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32)])
    }
}
