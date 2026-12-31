import Foundation
import Security

enum Klicenka {
    private static let sluzba = Soukrome.klicenka

    @discardableResult
    static func uloz(_ hodnota: String, _ klic: String) -> Bool {
        let co: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sluzba, kSecAttrAccount as String: klic]
        if SecItemUpdate(co as CFDictionary, [kSecValueData as String: Data(hodnota.utf8), kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly] as CFDictionary) == errSecSuccess { return true }
        smaz(klic)
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sluzba,
                                kSecAttrAccount as String: klic, kSecValueData as String: Data(hodnota.utf8),
                                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
    static func nacti(_ klic: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sluzba,
                                kSecAttrAccount as String: klic, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var v: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &v) == errSecSuccess, let d = v as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    static func smaz(_ klic: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sluzba, kSecAttrAccount as String: klic]
        SecItemDelete(q as CFDictionary)
    }
}
