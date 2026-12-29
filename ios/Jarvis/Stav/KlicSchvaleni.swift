import Foundation
import LocalAuthentication
import Security

enum KlicSchvaleni {
    enum Vysledek { case podpis(String), zruseno, chyba(String) }
    private static let nazev = "klic_schvaleni"
    private static func znacka(_ id: String) -> Data { Data((Soukrome.klicenka + ".schvaleni." + id).utf8) }

    static var duvod: String {
        get { UserDefaults.standard.string(forKey: "klic_duvod") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "klic_duvod") }
    }

    static func novy() -> (klic: (id: String, verejny: String)?, duvod: String) {
        let id = UUID().uuidString.lowercased()
        guard SecureEnclaveJe else { return (nil, "Tenhle telefon klíč pro schvalování neumí.") }
        guard LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return (nil, "Face ID je pro appku vypnuté. Povol ho v Nastavení iPhonu → Jarvis a pak se tu přihlas znovu.") }
        guard let pristup = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, [.privateKeyUsage, .biometryCurrentSet], nil) else { return (nil, "iPhone nedovolil chráněný klíč.") }
        let popis: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeySizeInBits as String: 256,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecPrivateKeyAttrs as String: [kSecAttrIsPermanent as String: true, kSecAttrApplicationTag as String: znacka(id), kSecAttrAccessControl as String: pristup] as [String: Any]]
        var e: Unmanaged<CFError>?
        guard let k = SecKeyCreateRandomKey(popis as CFDictionary, &e) else {
            let kod = e.map { ($0.takeRetainedValue() as Error as NSError).code } ?? 0
            return (nil, "Klíč pro schvalování v iPhonu nevznikl (chyba \(kod)).")
        }
        guard let v = SecKeyCopyPublicKey(k), let d = SecKeyCopyExternalRepresentation(v, nil) as Data? else { zahod(id); return (nil, "Klíč pro schvalování nejde přečíst.") }
        return ((id, d.base64EncodedString()), "")
    }
    static func pouzij(_ id: String?) {
        let stary = Klicenka.nacti(nazev)
        if let id { if !Klicenka.uloz(id, nazev) { zahod(id) } } else { Klicenka.smaz(nazev) }
        if let stary, stary != id { zahod(stary) }
    }
    static func zahod(_ id: String) {
        SecItemDelete([kSecClass as String: kSecClassKey, kSecAttrApplicationTag as String: znacka(id)] as CFDictionary)
    }
    static func podepis(_ veta: String, _ proc: String) async -> Vysledek {
        await Task.detached(priority: .userInitiated) { () -> Vysledek in
            let znovu = "Klíč pro schvalování v telefonu není nebo už neplatí. Přihlas telefon znovu kódem z okna Kanceláře."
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
            if let p = SecKeyCreateSignature(v as! SecKey, .ecdsaSignatureMessageX962SHA256, Data(veta.utf8) as CFData, &e) as Data? { return .podpis(p.base64EncodedString()) }
            let n = e.map { $0.takeRetainedValue() as Error as NSError }
            if n?.domain == LAError.errorDomain {
                switch n.flatMap({ LAError.Code(rawValue: $0.code) }) {
                case .userCancel?, .appCancel?, .systemCancel?: return .zruseno
                case .biometryNotAvailable?: return .chyba("Face ID je pro appku vypnuté. Povol ho v Nastavení iPhonu, nebo schval v okně na PC.")
                case .biometryLockout?: return .chyba("Face ID je zamčené po moc pokusech. Odemkni iPhone kódem a zkus to znovu.")
                case .authenticationFailed?: return .chyba("Neschváleno, Face ID neprošlo.")
                default: break
                }
            }
            if n?.code == Int(errSecUserCanceled) { return .zruseno }
            return .chyba("Neschváleno. Když se to opakuje, přihlas telefon znovu kódem z okna Kanceláře.")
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
