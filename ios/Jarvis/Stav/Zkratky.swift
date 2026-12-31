import AppIntents

struct MluvitZkratka: AppIntent {
    static let title: LocalizedStringResource = "Mluvit"
    static let description = IntentDescription("Otevře appku a hned poslouchá, co chceš zadat.")
    static let openAppWhenRun = true
    @MainActor static weak var velin: Velin?
    @MainActor func perform() async throws -> some IntentResult { Self.velin?.mluv(); return .result() }
}
struct Zkratky: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: MluvitZkratka(), phrases: ["Mluvit s \(.applicationName)", "Zadat úkol přes \(.applicationName)", "Otevři mluvení v \(.applicationName)"], shortTitle: "Mluvit", systemImageName: "waveform")
    }
}
