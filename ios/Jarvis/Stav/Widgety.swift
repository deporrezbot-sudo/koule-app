import Foundation
import WidgetKit

@MainActor
enum Widgety {
    private static var posledni: StavWidgetu?
    static func obnov(_ v: Velin) {
        guard Uloziste.zapnuto, v.spojeno, v.spojeni != nil else { return }
        let ted = v.ted(), zdravi = v.zdravi.chyba == nil ? v.zdravi.kdy : nil
        let s = StavWidgetu(otazky: v.keSchvaleni, jenPC: v.vOkne, jenPCZname: v.vOkneZname, souhrn: v.souhrn, kdy: min(v.prehledKdy ?? ted, zdravi ?? ted), ted: ted)
        if let p = posledni, p.stejny(s), ted.timeIntervalSince(p.zapsano) < 300 { return }
        posledni = s; Klicenka.ulozWidget(s)
        WidgetCenter.shared.reloadAllTimelines()
    }
    static func vzhled() { if Uloziste.zapnuto { WidgetCenter.shared.reloadAllTimelines() } }
    static func zapomen() {
        guard Uloziste.zapnuto else { return }
        posledni = nil; Klicenka.smazWidget(); Task { await ZivyPrubeh.konec() }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
