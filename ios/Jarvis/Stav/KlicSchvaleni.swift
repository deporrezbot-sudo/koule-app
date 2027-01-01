import CryptoKit
import Foundation
import LocalAuthentication
import Security

enum KlicSchvaleni {
    enum Vysledek { case podpis(String), zruseno, chyba(String) }
    static let vetaNeplati = "Starý klíč v telefonu už neplatí."
    private static let nazev = "klic_schvaleni"
    private static func znacka(_ id: String) -> Data { Data((Soukrome.klicenka + ".schvaleni." + id).utf8) }

    static var duvod: String {
        get { UserDefaults.standard.string(forKey: "klic_duvod") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "klic_duvod") }
    }

    private static var tvar: Data? {
        let c = LAContext()
        guard c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return nil }
        return c.evaluatedPolicyDomainState
    }
    private static func zapisTvar() { UserDefaults.standard.set(tvar, forKey: "klic_tvar") }
    static let vetaZmena = "Face ID se v iPhonu možná změnilo. Když podpis neprojde, přihlas telefon znovu kódem z okna Kanceláře. Pak ho musí potvrdit jiný tvůj telefon, nebo obnova na PC (24 hodin)."
    static var zmeneno: Bool {
        guard let stary = UserDefaults.standard.data(forKey: "klic_tvar"), let novy = tvar else { return false }
        return stary != novy
    }

    static func novy() -> (klic: (id: String, verejny: String)?, duvod: String) {
        let id = UUID().uuidString.lowercased()
        guard SecureEnclaveJe else { return (nil, "Tenhle telefon klíč pro schvalování neumí. Kredity schvaluj v okně na PC.") }
        var potiz: NSError?
        guard LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &potiz) else {
            switch potiz.flatMap({ LAError.Code(rawValue: $0.code) }) {
            case .biometryLockout?: return (nil, "Face ID je zamčené po moc pokusech. Zamkni a odemkni iPhone kódem a pak se tu přihlas znovu.")
            case .biometryNotEnrolled?: return (nil, "V iPhonu není nastavené Face ID. Nastav ho a pak se tu přihlas znovu.")
            case .passcodeNotSet?: return (nil, "iPhone nemá kód. Nastav kód i Face ID a pak se tu přihlas znovu.")
            default: return (nil, "Face ID je pro appku vypnuté. Povol ho v Nastavení iPhonu → \(Soukrome.appka) a pak se tu přihlas znovu.")
            }
        }
        guard let pristup = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, [.privateKeyUsage, .biometryCurrentSet], nil) else { return (nil, "iPhone nedovolil chráněný klíč. Napiš to Porrezovi, zatím schvaluj v okně na PC.") }
        let popis: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeySizeInBits as String: 256,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecPrivateKeyAttrs as String: [kSecAttrIsPermanent as String: true, kSecAttrApplicationTag as String: znacka(id), kSecAttrAccessControl as String: pristup] as [String: Any]]
        var e: Unmanaged<CFError>?
        guard let k = SecKeyCreateRandomKey(popis as CFDictionary, &e) else {
            let kod = e.map { ($0.takeRetainedValue() as Error as NSError).code } ?? 0
            return (nil, "Klíč pro schvalování v iPhonu nevznikl (chyba \(kod)). Napiš to Porrezovi, zatím schvaluj v okně na PC.")
        }
        guard let v = SecKeyCopyPublicKey(k), let d = SecKeyCopyExternalRepresentation(v, nil) as Data? else { zahod(id); return (nil, "Klíč pro schvalování nejde přečíst. Napiš to Porrezovi, zatím schvaluj v okně na PC.") }
        return ((id, d.base64EncodedString()), "")
    }
    static func pouzij(_ id: String?) {
        let stary = Klicenka.nacti(nazev)
        if let id {
            guard Klicenka.uloz(id, nazev) else { zahod(id); return }
        } else { Klicenka.smaz(nazev) }
        if let stary, stary != id { zahod(stary) }
        if id == nil { UserDefaults.standard.removeObject(forKey: "klic_tvar") } else { zapisTvar() }
    }
    static var je: Bool { Klicenka.nacti(nazev) != nil }
    static func veta(_ verejny: String) -> String { Telefon.predpona + SHA256.hash(data: Data(verejny.utf8)).map { String(format: "%02x", $0) }.joined() }
    static func jdeUlozit(_ id: String) -> Bool { defer { Klicenka.smaz(nazev + "_novy") }; return Klicenka.uloz(id, nazev + "_novy") }
    static func zahod(_ id: String) {
        SecItemDelete([kSecClass as String: kSecClassKey, kSecAttrApplicationTag as String: znacka(id)] as CFDictionary)
    }
    static func podepis(_ veta: String, _ proc: String, priPrihlaseni: Bool = false) async -> Vysledek {
        await Task.detached(priority: .userInitiated) { () -> Vysledek in
            let znovu = priPrihlaseni ? vetaNeplati : "Klíč pro schvalování v telefonu není nebo už neplatí. Přihlas telefon znovu kódem z okna Kanceláře, pak ho musí potvrdit jiný tvůj telefon, nebo obnova na PC (24 hodin)."
            guard let id = Klicenka.nacti(nazev) else { return .chyba(znovu) }
            let c = LAContext()
            c.localizedReason = proc
            c.localizedFallbackTitle = ""
            c.touchIDAuthenticationAllowableReuseDuration = 0
            let q: [String: Any] = [kSecClass as String: kSecClassKey, kSecAttrApplicationTag as String: znacka(id), kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
                                    kSecReturnRef as String: true, kSecUseAuthenticationContext as String: c]
            var v: CFTypeRef?
            guard SecItemCopyMatching(q as CFDictionary, &v) == errSecSuccess, let v, CFGetTypeID(v) == SecKeyGetTypeID() else { return .chyba(znovu) }
            var e: Unmanaged<CFError>?
            if let p = SecKeyCreateSignature(v as! SecKey, .ecdsaSignatureMessageX962SHA256, Data(veta.utf8) as CFData, &e) as Data? { zapisTvar(); return .podpis(p.base64EncodedString()) }
            let n = e.map { $0.takeRetainedValue() as Error as NSError }
            if n?.domain == LAError.errorDomain {
                switch n.flatMap({ LAError.Code(rawValue: $0.code) }) {
                case .userCancel?, .appCancel?, .systemCancel?: return .zruseno
                case .biometryNotAvailable?: return .chyba("Face ID je pro appku vypnuté. Povol ho v Nastavení iPhonu a zkus to znovu.")
                case .biometryNotEnrolled?: return .chyba("V iPhonu není nastavené Face ID. Nastav ho a přihlas telefon znovu.")
                case .biometryLockout?: return .chyba("Face ID je zamčené po moc pokusech. Odemkni iPhone kódem a zkus to znovu.")
                case .authenticationFailed?: return .chyba("Face ID neprošlo, nic se neodeslalo. Zkus to znovu.")
                default: break
                }
            }
            if n?.code == Int(errSecUserCanceled) { return .zruseno }
            return .chyba("Podpis se nepovedl, nic se neodeslalo. Zkus to znovu.")
        }.value
    }
    private static var SecureEnclaveJe: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return true
        #endif
    }
}
