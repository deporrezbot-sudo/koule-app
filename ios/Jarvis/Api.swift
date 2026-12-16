import Foundation

@MainActor
protocol KancelarApi: AnyObject {
    func zeptejSe(_ text: String) async throws -> String
    func otazky() async throws -> [Otazka]
    func odpovez(_ otazka: Otazka, _ odpoved: String) async throws
    var jarvisStav: String? { get }
    func ukazky() async throws -> [UkazkaSouboru]
    func stahni(_ u: UkazkaSouboru) async throws -> URL
    func odhlas() async
}

extension KancelarApi {
    func odhlas() async {}
}

enum ApiChyba: LocalizedError {
    case nepripojeno
    var errorDescription: String? { "Nepřipojeno – podrž nápis JARVIS a připoj se kódem z Kanceláře." }
}

@MainActor
final class NepripojenoApi: KancelarApi {
    func zeptejSe(_ text: String) async throws -> String { throw ApiChyba.nepripojeno }
    func otazky() async throws -> [Otazka] { [] }
    func odpovez(_ otazka: Otazka, _ odpoved: String) async throws { throw ApiChyba.nepripojeno }
    var jarvisStav: String? { nil }
    func ukazky() async throws -> [UkazkaSouboru] { [] }
    func stahni(_ u: UkazkaSouboru) async throws -> URL { throw ApiChyba.nepripojeno }
}
