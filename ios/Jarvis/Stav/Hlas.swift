import Foundation
import AVFoundation
import Speech

final class Hlas: NSObject, AVSpeechSynthesizerDelegate {
    private let rozpoznavac = SFSpeechRecognizer(locale: Locale(identifier: "cs-CZ"))
    private var motor = AVAudioEngine()
    private var poslech = 0
    private var slovo = 0
    private var pozadavek: SFSpeechAudioBufferRecognitionRequest?
    private var ukol: SFSpeechRecognitionTask?
    private var ticho: Timer?
    private let syntetizator = AVSpeechSynthesizer()

    var nahlas: Bool {
        get { UserDefaults.standard.object(forKey: "nahlas") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "nahlas") }
    }
    var naPrepis: ((String) -> Void)?
    var naHlasitost: ((Float) -> Void)?
    var naKonecPoslechu: ((String) -> Void)?
    var naKonecMluveni: (() -> Void)?
    private var text = ""
    private(set) var posloucha = false

    override init() {
        super.init()
        syntetizator.delegate = self
    }

    static func povoleni() async -> Bool {
        let rec = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) } }
        let mic = await AVAudioApplication.requestRecordPermission()
        return rec && mic
    }

    func poslouchej() throws {
        guard let rozpoznavac, rozpoznavac.isAvailable else { throw NSError(domain: "Hlas", code: 1, userInfo: [NSLocalizedDescriptionKey: "Rozpoznávání češtiny teď nejde."]) }
        zastavMluveni()
        poslech += 1
        let tenhle = poslech
        ukol?.cancel(); ukol = nil
        motor = AVAudioEngine()
        let s = AVAudioSession.sharedInstance()
        try s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
        try s.setActive(true, options: .notifyOthersOnDeactivation)

        let p = SFSpeechAudioBufferRecognitionRequest()
        p.shouldReportPartialResults = true
        if rozpoznavac.supportsOnDeviceRecognition { p.requiresOnDeviceRecognition = true }
        p.addsPunctuation = true
        pozadavek = p
        text = ""

        let vstup = motor.inputNode
        let format = vstup.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw NSError(domain: "Hlas", code: 2, userInfo: [NSLocalizedDescriptionKey: "Mikrofon teď není k dispozici."])
        }
        vstup.removeTap(onBus: 0)
        vstup.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buf, _ in
            p.append(buf)
            guard let ch = buf.floatChannelData?[0] else { return }
            let n = Int(buf.frameLength)
            var suma: Float = 0
            for i in 0..<n { suma += ch[i] * ch[i] }
            let rms = sqrt(suma / Float(max(n, 1)))
            let v = min(1, rms * 12)
            DispatchQueue.main.async { self?.naHlasitost?(v) }
        }
        motor.prepare()
        do { try motor.start() } catch { uvolni(); throw error }
        posloucha = true

        ukol = rozpoznavac.recognitionTask(with: p) { [weak self] vysledek, chyba in
            guard let self else { return }
            DispatchQueue.main.async {
                guard tenhle == self.poslech else { return }
                if let vysledek {
                    self.text = vysledek.bestTranscription.formattedString
                    self.naPrepis?(self.text)
                    self.hlidejTicho()
                    if vysledek.isFinal { self.skonci() }
                } else if chyba != nil { self.skonci() }
            }
        }
        hlidejTicho(prvni: true)
    }

    private func hlidejTicho(prvni: Bool = false) {
        ticho?.invalidate()
        ticho = Timer.scheduledTimer(withTimeInterval: prvni ? 6 : 2, repeats: false) { [weak self] _ in self?.skonci() }
    }

    func skonci() {
        guard posloucha else { return }
        posloucha = false
        ticho?.invalidate()
        motor.stop()
        motor.inputNode.removeTap(onBus: 0)
        pozadavek?.endAudio()
        let tenhle = poslech
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self, tenhle == self.poslech else { return }
            self.ukol?.cancel()
            self.ukol = nil
            self.pozadavek = nil
            self.uvolni()
            self.naKonecPoslechu?(self.text.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    func rekni(_ co: String) {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.soloAmbient, mode: .spokenAudio)
        try? s.setActive(true)
        let u = AVSpeechUtterance(string: Cesky.porrez(Blok.proHlas(co)))
        u.voice = Self.ceskyHlas()
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
        syntetizator.speak(u)
    }
    var mluvi: Bool { syntetizator.isSpeaking }

    func zastavMluveni() { if syntetizator.isSpeaking { syntetizator.stopSpeaking(at: .immediate) } }

    static func ceskyHlas() -> AVSpeechSynthesisVoice? {
        let cs = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "cs-CZ" }
        return cs.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "cs-CZ")
    }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, willSpeakRangeOfSpeechString r: NSRange, utterance: AVSpeechUtterance) {
        DispatchQueue.main.async {
            self.slovo += 1; let n = self.slovo
            self.naHlasitost?(min(1, 0.45 + 0.07 * Float(r.length)))
            DispatchQueue.main.asyncAfter(deadline: .now() + min(0.4, 0.08 + 0.03 * Double(r.length))) { if n == self.slovo, s.isSpeaking { self.naHlasitost?(0.08) } }
        }
    }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { DispatchQueue.main.async { self.uvolni(); self.naKonecMluveni?() } }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) { DispatchQueue.main.async { self.uvolni(); self.naKonecMluveni?() } }
    private func uvolni() {
        guard !posloucha, !syntetizator.isSpeaking else { return }
        guard Thread.isMainThread else { DispatchQueue.main.async { self.uvolni() }; return }
        if MainActor.assumeIsolated({ () -> Bool in guard let k = Kino.vlastnik else { return false }; Kino.zvuk(k); return true }) { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
