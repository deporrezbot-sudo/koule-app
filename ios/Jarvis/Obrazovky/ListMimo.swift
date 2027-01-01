import SwiftUI

struct ListMimo<Obsah: View>: UIViewControllerRepresentable {
    @Binding var otevreno: Bool
    @ViewBuilder let obsah: () -> Obsah

    @MainActor final class Spravce: NSObject, UIAdaptivePresentationControllerDelegate {
        weak var list: UIViewController?
        var zavreno: () -> Void = {}
        func presentationControllerDidDismiss(_ p: UIPresentationController) { list = nil; zavreno() }
        func zavri() { let l = list; list = nil; l?.presentingViewController?.dismiss(animated: true) }
    }
    func makeCoordinator() -> Spravce { Spravce() }
    func makeUIViewController(context: Context) -> UIViewController { let c = UIViewController(); c.view.backgroundColor = .clear; c.view.isUserInteractionEnabled = false; return c }
    func updateUIViewController(_ c: UIViewController, context: Context) {
        let s = context.coordinator
        s.zavreno = { otevreno = false }
        if !otevreno { s.zavri() } else if s.list == nil {
            let l = UIHostingController(rootView: obsah())
            s.list = l
            l.modalPresentationStyle = .pageSheet
            l.sheetPresentationController?.detents = [.large()]
            l.sheetPresentationController?.prefersGrabberVisible = true
            l.presentationController?.delegate = s
            Task { @MainActor in
                guard s.list === l else { return }
                guard c.view.window != nil, c.presentedViewController == nil else { s.list = nil; otevreno = false; return }
                c.present(l, animated: true)
            }
        }
    }
    static func dismantleUIViewController(_ c: UIViewController, coordinator: Spravce) { coordinator.zavri() }
}
