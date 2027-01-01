import ActivityKit
import AppIntents
import Foundation

struct PrubehAtributy: ActivityAttributes {
    typealias ContentState = StavPrubehu
    var druh: String
    var id: String
}

struct OveritPrubeh: LiveActivityIntent {
    static let title: LocalizedStringResource = "Ověřit průběh"
    static let isDiscoverable = false
    func perform() async throws -> some IntentResult { await ZivyPrubeh.over(); return .result() }
}

@MainActor
enum ZivyPrubeh {
    static let klic = "zivy-prubeh"
    static var zapnuto: Bool { UserDefaults.standard.object(forKey: klic) as? Bool ?? true }
    private static var naposledy = Date.distantPast
    private static var bezi = false

    static func over() async {
        guard let a = Klicenka.nacti("adresa").flatMap(Odkaz.adresaVTailnetu), let t = Klicenka.nacti("token"),
              let d = try? await ServerSpojeni(adresa: a, token: t).volej("GET", "api/zive", nil) else { return }
        await srovnej(ZivaData(J(data: d)), smiZacit: false)
    }
    static func obnov(_ s: Spojeni?, umi: Bool) async {
        guard let s, umi, zapnuto, !bezi, Date().timeIntervalSince(naposledy) > 55 else { if !umi || !zapnuto { await konec() }; return }
        bezi = true; defer { bezi = false }
        naposledy = Date()
        guard let d = try? await s.volej("GET", "api/zive", nil) else { return }
        await srovnej(ZivaData(J(data: d)), smiZacit: true)
    }
    static func konec() async { for d in ["vydani", "prace"] { UserDefaults.standard.removeObject(forKey: klic + d) }; for a in Activity<PrubehAtributy>.activities { await a.end(nil, dismissalPolicy: .immediate) } }

    private static func srovnej(_ z: ZivaData, smiZacit: Bool) async {
        let ted = Date()
        let v = z.kVydani(ted), p = z.kPraci(ted)
        await jedna("vydani", v.map { ($0.id, StavPrubehu($0, ted: ted)) }, z.vydani.map { ($0.id, StavPrubehu($0, ted: ted)) }, smiZacit)
        await jedna("prace", p.map { ($0.id, StavPrubehu($0)) }, z.prace.map { x in var s = StavPrubehu(x); s.faze = x.stav == "hotovo" ? .hotovo : x.stav == "bezi" ? .bezi : .nevim; return (x.id, s) }, smiZacit)
    }
    private static func jedna(_ druh: String, _ chci: (id: String, stav: StavPrubehu)?, _ vse: [(id: String, stav: StavPrubehu)], _ smiZacit: Bool) async {
        var uz = false
        for a in Activity<PrubehAtributy>.activities where a.attributes.druh == druh && a.activityState != .ended && a.activityState != .dismissed {
            let s = vse.first { $0.id == a.attributes.id }?.stav, hotova = s.map { [.vyslo, .nevyslo, .hotovo].contains($0.faze) } ?? true
            if a.attributes.id == chci?.id, !hotova, let s { uz = true; await a.update(ActivityContent(state: s, staleDate: s.platiDo)) }
            else if hotova, let s { await a.end(ActivityContent(state: s, staleDate: nil), dismissalPolicy: .after(Date().addingTimeInterval(900))) }
            else if smiZacit || s == nil { UserDefaults.standard.removeObject(forKey: klic + druh); await a.end(nil, dismissalPolicy: .immediate) }
            else if let s { await a.update(ActivityContent(state: s, staleDate: s.platiDo)) }
        }
        guard smiZacit, !uz, let chci, [.ceka, .bezi].contains(chci.stav.faze), ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        guard UserDefaults.standard.string(forKey: klic + druh) != chci.id else { return }
        if (try? Activity.request(attributes: PrubehAtributy(druh: druh, id: chci.id), content: ActivityContent(state: chci.stav, staleDate: chci.stav.platiDo), pushType: nil)) != nil { UserDefaults.standard.set(chci.id, forKey: klic + druh) }
    }
}
