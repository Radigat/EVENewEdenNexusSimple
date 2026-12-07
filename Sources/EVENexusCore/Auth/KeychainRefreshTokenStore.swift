import Foundation
import Security

protocol KeychainSecItemOperating: Sendable {
  func update(
    query: [String: Any],
    attributes: [String: Any]
  ) -> OSStatus
  func add(attributes: [String: Any]) -> OSStatus
  func copy(query: [String: Any]) -> (OSStatus, Data?)
  func delete(query: [String: Any]) -> OSStatus
}

private struct SystemKeychainSecItemClient: KeychainSecItemOperating {
  func update(
    query: [String: Any],
    attributes: [String: Any]
  ) -> OSStatus {
    SecItemUpdate(
      query as CFDictionary,
      attributes as CFDictionary
    )
  }

  func add(attributes: [String: Any]) -> OSStatus {
    SecItemAdd(attributes as CFDictionary, nil)
  }

  func copy(query: [String: Any]) -> (OSStatus, Data?) {
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    return (status, result as? Data)
  }

  func delete(query: [String: Any]) -> OSStatus {
    SecItemDelete(query as CFDictionary)
  }
}

public protocol RefreshTokenStoring: Sendable {
  func save(_ token: String, characterID: Int64) throws
  func load(characterID: Int64) throws -> String?
  func delete(characterID: Int64) throws
}

public struct KeychainRefreshTokenStore: RefreshTokenStoring, Sendable {
  private let service: String
  private let client: any KeychainSecItemOperating

  // DEV exports use their own keychain namespace; production identities stay unchanged.
  static func serviceName(applicationIdentifier: String?) -> String {
    if applicationIdentifier == "com.local.EVENexusSimple.DEV" {
      return "com.local.EVENexusSimple.DEV.refresh-token"
    }
    return "com.local.EVENexusSimple.refresh-token"
  }

  public init(service: String? = nil) {
    self.service = service ?? Self.serviceName(applicationIdentifier: Bundle.main.bundleIdentifier)
    self.client = SystemKeychainSecItemClient()
  }

  init(
    service: String = "com.local.EVENexusSimple.refresh-token",
    client: any KeychainSecItemOperating
  ) {
    self.service = service
    self.client = client
  }

  public func save(_ token: String, characterID: Int64) throws {
    try saveProtected(token, characterID: characterID)
  }

  private func saveProtected(_ token: String, characterID: Int64) throws {
    let base = protectedBase(characterID: characterID)
    let data = Data(token.utf8)
    let update = client.update(
      query: base,
      attributes: [kSecValueData as String: data]
    )
    if update == errSecItemNotFound {
      try addProtected(token, characterID: characterID)
    } else if update != errSecSuccess {
      throw AuthError.keychain(update)
    }
  }

  private func addProtected(_ token: String, characterID: Int64) throws {
    var addition = protectedBase(characterID: characterID)
    addition[kSecValueData as String] = Data(token.utf8)
    addition[kSecAttrAccessible as String] =
      kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    let status = client.add(attributes: addition)
    guard status == errSecSuccess else {
      throw AuthError.keychain(status)
    }
  }

  public func load(characterID: Int64) throws -> String? {
    if let token = try load(
      query: protectedBase(characterID: characterID)
    ) {
      return token
    }

    // Releases before the data-protection migration used the legacy
    // file-based macOS keychain. Reading it once may show the existing macOS
    // access dialog; after migration all normal access uses the modern,
    // app-scoped data-protection keychain.
    let legacy = legacyBase(characterID: characterID)
    guard let token = try load(query: legacy) else { return nil }
    try addProtected(token, characterID: characterID)
    let deletion = client.delete(query: legacy)
    guard deletion == errSecSuccess || deletion == errSecItemNotFound else {
      throw AuthError.keychain(deletion)
    }
    return token
  }

  private func load(query base: [String: Any]) throws -> String? {
    var query = base
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    let (status, data) = client.copy(query: query)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess, let data else {
      throw AuthError.keychain(status)
    }
    return String(data: data, encoding: .utf8)
  }

  public func delete(characterID: Int64) throws {
    let protectedStatus = client.delete(
      query: protectedBase(characterID: characterID)
    )
    guard
      protectedStatus == errSecSuccess
        || protectedStatus == errSecItemNotFound
        || protectedStatus == errSecMissingEntitlement
    else {
      throw AuthError.keychain(protectedStatus)
    }

    let legacyStatus = client.delete(
      query: legacyBase(characterID: characterID)
    )
    guard legacyStatus == errSecSuccess || legacyStatus == errSecItemNotFound
    else {
      throw AuthError.keychain(legacyStatus)
    }
  }

  private func protectedBase(characterID: Int64) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: String(characterID),
      kSecUseDataProtectionKeychain as String: true,
    ]
  }

  private func legacyBase(characterID: Int64) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: String(characterID),
    ]
  }
}
