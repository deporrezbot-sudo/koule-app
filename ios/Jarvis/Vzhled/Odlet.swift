import UIKit

@MainActor
enum Odlet {
    static func pust() {
        guard let s = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive }),
              let o = s.windows.first(where: \.isKeyWindow), let f = o.snapshotView(afterScreenUpdates: false) else { return }
        f.isUserInteractionEnabled = false; f.accessibilityElementsHidden = true
        f.layer.cornerRadius = 44; f.layer.cornerCurve = .continuous; f.clipsToBounds = true
        o.addSubview(f)
        let klid = UIAccessibility.isReduceMotionEnabled
        UIView.animate(withDuration: klid ? 0.25 : 0.42, delay: 0, options: [.curveEaseIn]) {
            if klid { f.alpha = 0 } else { f.transform = CGAffineTransform(translationX: 0, y: -o.bounds.height * 1.02).scaledBy(x: 0.86, y: 0.86) }
        } completion: { _ in f.removeFromSuperview() }
    }
}
