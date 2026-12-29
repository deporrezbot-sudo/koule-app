import SwiftUI
import WebKit

final class KouleOvladac: ObservableObject {
    @Published private(set) var videt = false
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
    func spadlo() { nacteno = false; videt = false }
    func nakresleno() { videt = true }
    func hotovo() { nacteno = true; web?.evaluateJavaScript(posledni) }
}

struct Koule: View {
    @ObservedObject var ovladac: KouleOvladac
    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [Color(red: 0.75, green: 0.13, blue: 0.16), Color(red: 0.3, green: 0.05, blue: 0.07), .clear], center: .center, startRadius: 0, endRadius: 130))
                .overlay(Circle().strokeBorder(Color(red: 0.62, green: 0.11, blue: 0.13).opacity(0.7), lineWidth: 2).padding(24))
                .opacity(ovladac.videt ? 0 : 1)
            KouleView(ovladac: ovladac)
        }.animation(.easeOut(duration: 0.4), value: ovladac.videt)
    }
}

struct KouleView: UIViewRepresentable {
    let ovladac: KouleOvladac

    func makeCoordinator() -> Koordinator { Koordinator(ovladac) }

    func makeUIView(context: Context) -> WKWebView {
        let nastaveni = WKWebViewConfiguration()
        nastaveni.userContentController.add(context.coordinator, name: "koule")
        let web = WKWebView(frame: .zero, configuration: nastaveni)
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
    static func dismantleUIView(_ web: WKWebView, coordinator: Koordinator) { web.configuration.userContentController.removeScriptMessageHandler(forName: "koule") }

    final class Koordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let ovladac: KouleOvladac
        private var ztrat = 0
        init(_ o: KouleOvladac) { ovladac = o }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            guard m.body as? String == "ztraceno" else { ovladac.nakresleno(); return }
            ovladac.spadlo()
            if ztrat < 3 { ztrat += 1; m.webView?.reload() }
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { ovladac.hotovo() }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { ovladac.spadlo(); webView.reload() }
    }
}
