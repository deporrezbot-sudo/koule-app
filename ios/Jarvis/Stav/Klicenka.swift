import Foundation
import Security

enum Klicenka {
    private static let sluzba = Soukrome.klicenka

    @discardableResult
    static func uloz(_ hodnota: String, _ klic: String) -> Bool {
        let co: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sluzba, kSecAttrAccount as String: klic]
        let e = SecItemUpdate(co as CFDictionary, [kSecValueData as String: Data(hodnota.utf8), kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly] as CFDictionary)
        guard e == errSecItemNotFound else { return e == errSecSuccess }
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
    static var nejdeCist: Bool {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sluzba, kSecAttrAccount as String: "token", kSecReturnData as String: true]
        var v: AnyObject?
        let e = SecItemCopyMatching(q as CFDictionary, &v)
        return e != errSecSuccess && e != errSecItemNotFound
    }
    static func smaz(_ klic: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sluzba, kSecAttrAccount as String: klic]
        SecItemDelete(q as CFDictionary)
    }
}

extension Klicenka {
    static func ulozWidget(_ s: StavWidgetu) { if let d = try? JSONEncoder().encode(s) { uloz(String(decoding: d, as: UTF8.self), "widget") } }
    static func stavWidgetu() -> StavWidgetu? { nacti("widget").flatMap { try? JSONDecoder().decode(StavWidgetu.self, from: Data($0.utf8)) } }
    static func smazWidget() { smaz("widget") }
    static func doba(_ ted: Date) -> Doba { .podle(ted, nacti("vzhled").flatMap(Doba.Volba.init) ?? .tmavy) }
}
