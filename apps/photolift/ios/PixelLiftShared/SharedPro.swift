import Foundation
import Security

/// Pro state shared between the app and its Photos / share extensions through
/// a shared keychain access group (no App Group to register by hand).
enum SharedPro {
  private static let service = "com.noobclaw.photolift.shared"
  private static let account = "pro"

  private static var accessGroup: String? {
    guard let prefix = Bundle.main.object(forInfoDictionaryKey: "AppIdentifierPrefix") as? String,
          !prefix.isEmpty, !prefix.hasPrefix("$(") else { return nil }
    return prefix + "com.noobclaw.photolift.shared"
  }

  private static func baseQuery() -> [String: Any]? {
    guard let group = accessGroup else { return nil }
    return [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecAttrAccessGroup as String: group,
    ]
  }

  static var isPro: Bool {
    guard var q = baseQuery() else { return false }
    q[kSecReturnData as String] = true
    q[kSecMatchLimit as String] = kSecMatchLimitOne
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return false }
    return d.first == 1
  }

  static func set(_ pro: Bool) {
    guard let q = baseQuery() else { return }
    let data = Data([pro ? 1 : 0])
    let attrs: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
    ]
    if SecItemUpdate(q as CFDictionary, attrs as CFDictionary) == errSecItemNotFound {
      var add = q
      attrs.forEach { add[$0.key] = $0.value }
      SecItemAdd(add as CFDictionary, nil)
    }
  }
}
