import SwiftUI
import UIKit

@objc(SdileniController)
final class SdileniController: UIViewController {
    private let m = SdileniModel()
    private var hotovo = false

    override func viewDidLoad() {
        super.viewDidLoad()
        isModalInPresentation = true
        overrideUserInterfaceStyle = Klicenka.doba(Date()).tmava ? .dark : .light
        m.overPrihlaseni()
        m.zavri = { [weak self] poslano in
            guard let self, !self.hotovo else { return }
            self.hotovo = true; Nacteni.uklid(self.m)
            if poslano { self.extensionContext?.completeRequest(returningItems: nil, completionHandler: nil) }
            else { self.extensionContext?.cancelRequest(withError: NSError(domain: NSCocoaErrorDomain, code: NSUserCancelledError)) }
        }
        let h = UIHostingController(rootView: SdileniVzhled(m: m).environment(\.locale, Locale(identifier: "cs_CZ")))
        addChild(h)
        h.view.frame = view.bounds; h.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(h.view); h.didMove(toParent: self)
        let veci = (extensionContext?.inputItems ?? []).compactMap { $0 as? NSExtensionItem }
        Task { await Nacteni.nacti(veci, do: m) }
    }
}
