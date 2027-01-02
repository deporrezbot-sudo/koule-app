import Foundation

enum Cas {
    static func blizko(_ a: Date?, _ b: Date?) -> Bool { a == b || a.flatMap { x in b.map { abs(x.timeIntervalSince($0)) < 20 } } ?? false }
    static func denDatum(_ d: Date) -> String {
        let c = kalendar.dateComponents([.weekday, .day, .month], from: d)
        let dny = ["Neděle", "Pondělí", "Úterý", "Středa", "Čtvrtek", "Pátek", "Sobota"], m = ["ledna", "února", "března", "dubna", "května", "června", "července", "srpna", "září", "října", "listopadu", "prosince"]
        return "\(dny[c.weekday! - 1]) \(c.day!). \(m[c.month! - 1])"
    }
    static func cti(_ t: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        if let d = f.date(from: t) { return d }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: t) { return d }
        let m = DateFormatter(); m.locale = Locale(identifier: "en_US_POSIX"); m.timeZone = praha
        for v in ["yyyy-MM-dd'T'HH:mm:ss.SSSSSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd"] {
            m.dateFormat = v
            if let d = m.date(from: t) { return d }
        }
        return nil
    }
    static let praha = TimeZone(identifier: "Europe/Prague") ?? .current
    static var kalendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = praha; c.firstWeekday = 2; c.locale = Locale(identifier: "cs_CZ"); return c }
    static func iso(_ d: Date) -> String { let f = ISO8601DateFormatter(); f.timeZone = praha; return f.string(from: d) }
    static func hodiny(_ d: Date) -> String {
        let c = kalendar.dateComponents([.hour, .minute], from: d)
        return "\(c.hour ?? 0):" + String(format: "%02d", c.minute ?? 0)
    }
    static func kdy(_ d: Date, _ ted: Date) -> String {
        let h = kalendar.component(.hour, from: d), n = dnu(od: ted, do: d)
        return (n == 0 ? "" : n == 1 ? "zítra " : datum(d) + " ") + ([2, 3, 4, 12, 13, 14, 20, 21, 22, 23].contains(h) ? "ve " : "v ") + hodiny(d)
    }
    static func datum(_ d: Date) -> String {
        let c = kalendar.dateComponents([.day, .month], from: d)
        return "\(c.day ?? 0).\u{a0}\(c.month ?? 0)."
    }
    static func dnu(od: Date, do d: Date) -> Int { kalendar.dateComponents([.day], from: kalendar.startOfDay(for: od), to: kalendar.startOfDay(for: d)).day ?? 0 }
    static func zkratkaDne(_ d: Date) -> String { ["Ne", "Po", "Út", "St", "Čt", "Pá", "So"][kalendar.component(.weekday, from: d) - 1] }
    static let dny = ["neděle", "pondělí", "úterý", "středa", "čtvrtek", "pátek", "sobota"]
    static func den(_ d: Date, _ ted: Date) -> String {
        switch dnu(od: ted, do: d) {
        case 0: return "Dnes"
        case 1: return "Zítra"
        case -1: return "Včera"
        default:
            let j = dny[kalendar.component(.weekday, from: d) - 1]
            return j.prefix(1).uppercased() + j.dropFirst() + " " + datum(d)
        }
    }
    static func platnost(_ d: Date, _ ted: Date) -> String {
        switch dnu(od: ted, do: d) {
        case 0: return "dnes do \(hodiny(d))"
        case 1: return "do zítra \(hodiny(d))"
        default: return "do \(datum(d)) \(hodiny(d))"
        }
    }
    static func stari(_ d: Date, _ ted: Date) -> String {
        let s = ted.timeIntervalSince(d)
        if s < 60 { return "teď" }
        if s < 3600 { return "před \(Int(s / 60)) min" }
        switch dnu(od: d, do: ted) {
        case 0: return "dnes \(hodiny(d))"
        case 1: return "včera \(hodiny(d))"
        default: return "\(datum(d)) \(hodiny(d))"
        }
    }
    static func trvani(_ od: Date, _ ted: Date) -> String {
        let m = max(0, Int(ted.timeIntervalSince(od) / 60))
        if m < 60 { return "\(m) min" }
        if m < 48 * 60 { return "\(m / 60) h" }
        return Cesky.pocet(m / 1440, "den", "dny", "dní")
    }
}

struct Souhrn: Equatable {
    var jede: Bool, nadpis: String, problemy: [String], ztisenych: Int, celkem: StavKarty

    static func spocitej(_ z: Zdravi, spojeno: Bool, zastaveno: Bool = false, ted: Date) -> Souhrn {
        let slysitelne = z.domeny.filter { !$0.ztisena(ted) }
        let zle = slysitelne.filter { $0.skutecny(ted) != .ok }
            .sorted { ($0.skutecny(ted).zavaznost, $1.nazev) > ($1.skutecny(ted).zavaznost, $0.nazev) }
        let ztisenych = z.domeny.count - slysitelne.count
        let hor = zle.first?.skutecny(ted) ?? .ok
        if !spojeno { return Souhrn(jede: false, nadpis: "Server se neozývá", problemy: zle.map(\.id), ztisenych: ztisenych, celkem: .nevim) }
        if slysitelne.isEmpty { return Souhrn(jede: false, nadpis: z.domeny.isEmpty ? "Zatím nic nevím" : "Všechno je ztišené", problemy: [], ztisenych: ztisenych, celkem: .nevim) }
        if zastaveno, hor != .chyba { return Souhrn(jede: false, nadpis: "Všechno je zastavené", problemy: zle.map(\.id), ztisenych: ztisenych, celkem: .pozor) }
        if zle.isEmpty, z.nehlidane?.isEmpty != true { return Souhrn(jede: false, nadpis: "Hlídané věci jedou", problemy: [], ztisenych: ztisenych, celkem: .ok) }
        if zle.isEmpty { return Souhrn(jede: true, nadpis: "Vše jede", problemy: [], ztisenych: ztisenych, celkem: .ok) }
        let n: String
        switch hor {
        case .chyba: let k = zle.filter { $0.skutecny(ted) == .chyba }.count; n = Cesky.pocet(k, "chyba", "chyby", "chyb")
        case .pozor: let k = zle.filter { $0.skutecny(ted) == .pozor }.count; n = k == 1 ? "1 věc potřebuje pozornost" : k < 5 ? "\(k) věci potřebují pozornost" : "\(k) věcí potřebuje pozornost"
        default: n = "Něco se neozývá"
        }
        return Souhrn(jede: false, nadpis: n, problemy: zle.map(\.id), ztisenych: ztisenych, celkem: hor)
    }
}

enum Odkaz: Equatable {
    case prehled, penize, mluvit, schvalit, kalendar, pocasi, souhrn(String), otazka(Int), zprava(String), domena(String), ukol(Int), vystup(String), video(String), prihlas(adresa: String, kod: String)

    static func cti(_ u: URL) -> Odkaz? {
        guard u.scheme?.lowercased() == "jarvis" else { return nil }
        if u.host == "prihlas" {
            let q = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems ?? []
            guard let a = q.first(where: { $0.name == "adresa" })?.value, adresaVTailnetu(a) != nil,
                  let k = q.first(where: { $0.name == "kod" })?.value, k.count <= 32, k.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
            return .prihlas(adresa: a, kod: k)
        }
        if u.host == "hlas" { return .mluvit }
        if u.host == "schvalit" { return .schvalit }
        if u.host == "penize" { return .penize }
        guard u.host == "vec" else { return nil }
        let c = u.pathComponents.filter { $0 != "/" }
        if c == ["kalendar"] { return .kalendar }
        if c == ["pocasi"] { return .pocasi }
        if c == ["ceka"] { return .schvalit }
        guard c.count == 2 else { return .prehled }
        switch c[0] {
        case "otazka": return Int(c[1]).map(Odkaz.otazka) ?? .prehled
        case "ukol": return Int(c[1]).map(Odkaz.ukol) ?? .prehled
        case "souhrn": return ["rano", "vecer"].contains(c[1]) ? .souhrn(c[1]) : .prehled
        case "zprava": return .zprava(c[1])
        case "domena": return .domena(c[1])
        case "vystup": return .vystup(c[1])
        case "video": return .video(c[1])
        default: return .prehled
        }
    }

    static func adresaVTailnetu(_ t: String) -> URL? {
        guard let u = URL(string: t.trimmingCharacters(in: .whitespacesAndNewlines)), u.scheme?.lowercased() == "https", u.user == nil, u.password == nil,
              let h = u.host?.lowercased(), h.hasSuffix(".ts.net"), h.count > 7 else { return nil }
        var c = URLComponents(); c.scheme = "https"; c.host = h; c.port = u.port; c.path = "/"
        return c.url
    }
}

enum Zamykani {
    static let po: TimeInterval = 5 * 60
    static func maZamknout(zapnuto: Bool, odesla: Date?, ted: Date) -> Bool {
        guard zapnuto else { return false }
        guard let odesla else { return true }
        let d = ted.timeIntervalSince(odesla)
        return d >= po || d < 0
    }
}
