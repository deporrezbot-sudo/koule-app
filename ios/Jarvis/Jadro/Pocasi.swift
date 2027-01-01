import Foundation

struct Mesto: Codable, Equatable, Identifiable {
    var id: Int, name: String, latitude: Double, longitude: Double
    var admin1: String?, country: String?
    var kde: String { [admin1, country].compactMap { $0 }.filter { $0 != name }.joined(separator: ", ") }
    private struct Odpoved: Codable { var results: [Mesto]? }
    static func cti(_ d: Data) -> [Mesto]? { (try? JSONDecoder().decode(Odpoved.self, from: d)).map { $0.results ?? [] } }
    static func hledani(_ t: String) -> URL? {
        var u = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        u?.queryItems = [URLQueryItem(name: "name", value: t), URLQueryItem(name: "count", value: "12"), URLQueryItem(name: "language", value: "cs"), URLQueryItem(name: "format", value: "json")]
        return u?.url
    }
    var predpoved: URL? {
        func c(_ x: Double) -> String { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), x) }
        return URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(c(latitude))&longitude=\(c(longitude))&current=temperature_2m,weather_code,is_day&hourly=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=7&forecast_hours=36&timeformat=unixtime")
    }
}

enum DruhOblohy: String, CaseIterable { case jasno, pol, zat, mlha, dest, snih, bour }

struct Pocasi: Equatable {
    struct Den: Equatable, Identifiable { var kdy: Date, kod: Int, nejvic: Int, nejmin: Int; var id: Date { kdy } }
    var dny: [Den] = []
    static func druh(_ k: Int) -> DruhOblohy {
        switch k { case 0, 1: return .jasno; case 2: return .pol; case 45, 48: return .mlha; case 51...67, 80...82: return .dest; case 71...77, 85, 86: return .snih; case 95...99: return .bour; default: return .zat }
    }
    func v(_ ted: Date) -> (stupne: Int, kod: Int, den: Bool) {
        guard ted.timeIntervalSince(kdy) > 2700, let h = hodiny.last(where: { $0.kdy <= ted }), ted.timeIntervalSince(h.kdy) < 3600 else { return (stupne, kod, den) }
        return (h.stupne, h.kod, h.den)
    }
    func rozsah(_ ted: Date) -> String { let d = dny.first { Cas.dnu(od: ted, do: $0.kdy) == 0 }; return "max \(Self.cislo(d?.nejvic ?? nejvic)) · min \(Self.cislo(d?.nejmin ?? nejmin))" }
    static func cislo(_ n: Int) -> String { n < 0 ? "−\(-n)°" : "\(n)°" }
    struct Hodina: Equatable, Identifiable { var kdy: Date, stupne: Int, kod: Int, den: Bool; var id: Date { kdy } }
    var kdy: Date, stupne: Int, kod: Int, den: Bool, nejvic: Int, nejmin: Int, hodiny: [Hodina]
    private struct Syrove: Codable {
        struct Ted: Codable { var time: Double, temperature_2m: Double, weather_code: Int, is_day: Int }
        struct Hodiny: Codable { var time: [Double], temperature_2m: [Double?], weather_code: [Int?], is_day: [Int?] }
        struct Dny: Codable { var time: [Double]?, weather_code: [Int?]?, temperature_2m_max: [Double?], temperature_2m_min: [Double?] }
        var current: Ted, hourly: Hodiny, daily: Dny
    }
    init?(_ d: Data) {
        guard let s = try? JSONDecoder().decode(Syrove.self, from: d), let a = s.daily.temperature_2m_max.first ?? nil, let b = s.daily.temperature_2m_min.first ?? nil else { return nil }
        func c(_ x: Double) -> Int { Int(x.rounded()) }
        kdy = Date(timeIntervalSince1970: s.current.time); stupne = c(s.current.temperature_2m); kod = s.current.weather_code; den = s.current.is_day == 1
        nejvic = max(c(a), stupne); nejmin = min(c(b), stupne)
        let h = s.hourly, n = [h.time.count, h.temperature_2m.count, h.weather_code.count, h.is_day.count].min() ?? 0
        hodiny = (0..<n).compactMap { i in h.temperature_2m[i].flatMap { t in h.weather_code[i].map { Hodina(kdy: Date(timeIntervalSince1970: h.time[i]), stupne: c(t), kod: $0, den: h.is_day[i] == 1) } } }
        let d = s.daily; if let t = d.time, let w = d.weather_code {
            dny = (0..<min(t.count, w.count, d.temperature_2m_max.count, d.temperature_2m_min.count)).compactMap { i in
                guard let k = w[i], let x = d.temperature_2m_max[i], let y = d.temperature_2m_min[i] else { return nil }
                return Den(kdy: Date(timeIntervalSince1970: t[i]), kod: k, nejvic: c(x), nejmin: c(y)) }
        }
    }
    enum Stav: Equatable { case cerstve, starsi, prosle }
    func stav(_ ted: Date) -> Stav { let s = ted.timeIntervalSince(kdy); return s < 7200 ? .cerstve : s < 43200 ? .starsi : .prosle }
    func dalsi(_ ted: Date, _ n: Int) -> [Hodina] { Array(hodiny.filter { $0.kdy > ted }.prefix(n)) }
    static func slovo(_ k: Int) -> String {
        switch k {
        case 0: return "Jasno"; case 1: return "Skoro jasno"; case 2: return "Polojasno"; case 3: return "Zataženo"; case 45, 48: return "Mlha"
        case 51...57: return "Mrholení"; case 61, 63, 65: return "Déšť"; case 66, 67: return "Mrznoucí déšť"; case 71...77: return "Sněžení"
        case 80...82: return "Přeháňky"; case 85, 86: return "Sněhové přeháňky"; case 95...99: return "Bouřka"; default: return "Počasí" }
    }
    static func znak(_ k: Int, den: Bool) -> String {
        switch k {
        case 0: return den ? "sun.max.fill" : "moon.stars.fill"; case 1, 2: return den ? "cloud.sun.fill" : "cloud.moon.fill"; case 3: return "cloud.fill"; case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"; case 61, 63, 80, 81: return "cloud.rain.fill"; case 65, 82: return "cloud.heavyrain.fill"; case 66, 67: return "cloud.sleet.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"; case 95...99: return "cloud.bolt.rain.fill"; default: return "cloud.fill" }
    }
}
