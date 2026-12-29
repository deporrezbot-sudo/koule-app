import SwiftUI
import WebKit

final class KouleOvladac {
    weak var web: WKWebView?
    private var nacteno = false
    private var posledni = "nastav('#9e1b22',0.15,false)"

    func nastav(_ barva: String, _ level: Double, rychle: Bool = false) {
        posledni = "nastav('\(barva)',\(level),\(rychle))"
        if nacteno { web?.evaluateJavaScript(posledni) }
    }
    func hlasitost(_ v: Float) {
        guard nacteno else { return }
        web?.evaluateJavaScript("hlasitost(\(v))")
    }
    func pauza(_ p: Bool) { if nacteno { web?.evaluateJavaScript("pauza(\(p))") } }
    func spadlo() { nacteno = false }
    func hotovo() { nacteno = true; web?.evaluateJavaScript(posledni) }
}

struct KouleView: UIViewRepresentable {
    let ovladac: KouleOvladac

    func makeCoordinator() -> Koordinator { Koordinator(ovladac) }

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.isUserInteractionEnabled = false
        web.navigationDelegate = context.coordinator
        ovladac.web = web
        if let url = Bundle.main.url(forResource: "koule", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }
    func updateUIView(_ web: WKWebView, context: Context) {}

    final class Koordinator: NSObject, WKNavigationDelegate {
        let ovladac: KouleOvladac
        init(_ o: KouleOvladac) { ovladac = o }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { ovladac.hotovo() }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { ovladac.spadlo(); webView.reload() }
    }
}
