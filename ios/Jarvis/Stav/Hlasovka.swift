import AVFoundation
import Speech

@MainActor
final class Hlasovka: NSObject, ObservableObject {
    @Published private(set) var nahrava = false
    @Published private(set) var trva = 0.0
    @Published private(set) var sila: CGFloat = 0
    @Published var chyba: String?
    static let nejvys = 120.0
    private var zaznam: AVAudioRecorder?
    private var hodiny: Timer?
    private var hrac: AVAudioPlayer?
    private var smi = false

    func povol() async {
        smi = await Hlas.povoleni()
    }
    func zacni(_ id: String) {
        chyba = nil
        guard smi else { chyba = "Povol mikrofon a rozpoznávání řeči v Nastavení iPhonu."; return }
        hrac?.stop()
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth]); try s.setActive(true)
            let r = try AVAudioRecorder(url: Uloziste.hlasovka(id), settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 24000, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 48000])
            r.isMeteringEnabled = true
            guard r.record(forDuration: Self.nejvys) else { throw Chyba.text("Mikrofon teď není k dispozici.") }
            zaznam = r; nahrava = true; trva = 0
            hodiny = .scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in MainActor.assumeIsolated {
                guard let self, let r = self.zaznam, r.isRecording else { return }
                r.updateMeters(); self.trva = r.currentTime; self.sila = CGFloat(max(0, (r.averagePower(forChannel: 0) + 45) / 45))
            } }
        } catch { chyba = error.localizedDescription; uklid() }
    }
    func konec() -> Bool {
        guard let r = zaznam else { return false }
        let t = max(trva, r.currentTime), u = r.url
        r.stop(); uklid()
        guard t >= 0.6 else { try? FileManager.default.removeItem(at: u); chyba = "Mikrofon při mluvení drž."; return false }
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: u.path)
        return true
    }
    func zrus() { if let r = zaznam { let u = r.url; r.stop(); try? FileManager.default.removeItem(at: u) }; hrac?.stop(); uklid() }
    private func uklid() { zaznam = nil; hodiny?.invalidate(); hodiny = nil; nahrava = false; sila = 0; try? AVAudioSession.sharedInstance().setCategory(.playback) }
    func prehraj(_ id: String) {
        try? AVAudioSession.sharedInstance().setCategory(.playback); try? AVAudioSession.sharedInstance().setActive(true)
        hrac = try? AVAudioPlayer(contentsOf: Uloziste.hlasovka(id)); hrac?.play()
    }

    func prepis(_ id: String, server: () async -> String?) async -> String? {
        if let t = await server(), !t.isEmpty { return t }
        return await vTelefonu(Uloziste.hlasovka(id))
    }
    private func vTelefonu(_ u: URL) async -> String? {
        guard let r = SFSpeechRecognizer(locale: Locale(identifier: "cs-CZ")), r.isAvailable else { return nil }
        let p = SFSpeechURLRecognitionRequest(url: u); p.addsPunctuation = true; p.shouldReportPartialResults = false
        if r.supportsOnDeviceRecognition { p.requiresOnDeviceRecognition = true }
        let jednou = Jednou()
        return await withCheckedContinuation { c in
            let ukol = r.recognitionTask(with: p) { v, e in
                if let v, v.isFinal { jednou.dej { c.resume(returning: v.bestTranscription.formattedString) } } else if e != nil { jednou.dej { c.resume(returning: nil) } }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 40) { jednou.dej { ukol.cancel(); c.resume(returning: nil) } }
        }
    }
    private final class Jednou: @unchecked Sendable { private let z = NSLock(); private var hotovo = false; func dej(_ f: () -> Void) { z.lock(); let p = hotovo; hotovo = true; z.unlock(); if !p { f() } } }
}
