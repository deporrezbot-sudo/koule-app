import SwiftUI

@MainActor
final class Denni: ObservableObject {
    static let spolecne = Denni()
    @Published private(set) var doba: Doba
    @Published var volba: Doba.Volba { didSet { guard volba != oldValue else { return }; if Uloziste.zapnuto { Klicenka.uloz(volba.rawValue, "vzhled") }; srovnej(); Widgety.vzhled() } }
    private var hodiny: Task<Void, Never>?
    private init() {
        let v = Klicenka.nacti("vzhled").flatMap(Doba.Volba.init) ?? .tmavy
        volba = v; doba = Self.ted(v)
    }
    private static func ted(_ v: Doba.Volba) -> Doba {
        return .podle(Date(), v)
    }
    func srovnej() {
        if Uloziste.zapnuto, let u = Klicenka.nacti("vzhled").flatMap(Doba.Volba.init), u != volba { volba = u; return }
        let n = Self.ted(volba)
        if n != doba { withAnimation(.easeInOut(duration: 0.6)) { doba = n }; OknoPotvrzeni.prebarvi() }
        hodiny?.cancel()
        hodiny = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1, Doba.dalsi(Date()).timeIntervalSinceNow + 1)))
            if !Task.isCancelled { self?.srovnej() }
        }
    }
    func zastav() { hodiny?.cancel(); hodiny = nil }
    var schema: ColorScheme { doba.tmava ? .dark : .light }
}
