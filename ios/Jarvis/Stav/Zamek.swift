import SwiftUI
import LocalAuthentication

@MainActor
final class Zamek: ObservableObject {
    @Published private(set) var zamceno: Bool
    @Published var chyba = ""
    @AppStorage("zamek") var zapnuto = true
    private var odesla: Date?
    private var ptaSe = false
    private var nabidnuto = false

    init(vypnuto: Bool = false) {
        zamceno = false
        zamceno = !vypnuto && Zamykani.maZamknout(zapnuto: zapnuto, odesla: nil, ted: Date())
    }
    func pryc() { if odesla == nil { odesla = Date() } }
    func zkontroluj() {
        if let o = odesla, Zamykani.maZamknout(zapnuto: zapnuto, odesla: o, ted: Date()) { zamceno = true }
    }
    func zpet() {
        let zeptatSe = odesla != nil || !nabidnuto
        if let o = odesla, Zamykani.maZamknout(zapnuto: zapnuto, odesla: o, ted: Date()) { zamceno = true }
        odesla = nil
        if zamceno && zeptatSe { nabidnuto = true; Task { await odemkni() } }
    }
    func odemkni() async {
        guard zamceno, !ptaSe else { return }
        ptaSe = true; defer { ptaSe = false }
        if await over("Odemknout \(Soukrome.appka)") { zamceno = false; chyba = "" }
        else { chyba = "Odemknutí se nepovedlo." }
    }
    func prepni(_ na: Bool) async { if na { zapnuto = true } else if await over("Vypnout zámek \(Soukrome.appka)") { zapnuto = false }; objectWillChange.send() }

    private func over(_ proc: String) async -> Bool {
        let c = LAContext()
        var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else { return e?.code == LAError.passcodeNotSet.rawValue }
        return (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: proc)) ?? false
    }
}
