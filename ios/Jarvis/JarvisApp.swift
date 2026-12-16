import SwiftUI

@main
struct JarvisApp: App {
    @StateObject private var stav: Stav

    init() {
        var s: Stav
        if let a = Klicenka.nacti("adresa").flatMap(URL.init(string:)), let t = Klicenka.nacti("token") {
            s = Stav(api: TailnetApi(adresa: a, token: t))
        } else {
            s = Stav(api: NepripojenoApi())
            s.prihlasit = true
        }
        _stav = StateObject(wrappedValue: s)
    }

    var body: some Scene {
        WindowGroup {
            HlavniView().environmentObject(stav)
        }
    }
}
