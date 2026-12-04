import EVENexusCore
import Foundation
import SwiftData

/// The open orders of every connected character as the last character sync
/// stored them (`AppSettingKey.openOrders`). One decoder for the market
/// orders and the wallet matching (SELL_ORDER_ZUORDNUNG_PLAN O4); the state
/// of each character stays explicit, nothing is fetched here.
enum StoredOpenOrders {
  /// Decodes one stored order list. Missing or unreadable data is
  /// `.unavailable` with the diagnostic `orders.not-synchronized`, never an
  /// empty list.
  static func decode(_ encoded: String?, lastSyncAt: Date?) -> Sourced<[ESICharacterOrderDTO]> {
    guard
      let encoded,
      let data = Data(base64Encoded: encoded),
      let value = try? JSONDecoder().decode(Sourced<[ESICharacterOrderDTO]>.self, from: data)
    else {
      return Sourced(
        state: .unavailable,
        value: nil,
        source: SourceIdentity(
          provider: "ESI",
          version: EVEConstants.esiCompatibilityDate,
          capturedAt: lastSyncAt ?? .distantPast
        ),
        diagnostics: ["orders.not-synchronized"]
      )
    }
    return value
  }

  /// Orders of the characters from already fetched settings, in the order
  /// of `characters`.
  static func inputs(
    characters: [StoredCharacter],
    settings: [AppSetting]
  ) -> [CharacterMarketOrderInput] {
    let values = Dictionary(
      settings.map { ($0.key, $0.value) }, uniquingKeysWith: { first, _ in first })
    return characters.map { character in
      CharacterMarketOrderInput(
        character: CharacterIdentity(
          id: character.characterID,
          name: character.characterName,
          corporationID: character.corporationID
        ),
        orders: decode(
          values[AppSettingKey.openOrders(characterID: character.characterID)],
          lastSyncAt: character.lastSyncAt)
      )
    }
  }

  /// Orders of every stored character, sorted by name like the market
  /// orders view.
  @MainActor
  static func inputs(in modelContext: ModelContext) -> [CharacterMarketOrderInput] {
    let characters =
      (try? modelContext.fetch(
        FetchDescriptor<StoredCharacter>(sortBy: [SortDescriptor(\.characterName)]))) ?? []
    let prefix = AppSettingKey.openOrdersPrefix
    let settings =
      (try? modelContext.fetch(
        FetchDescriptor<AppSetting>(predicate: #Predicate { $0.key.starts(with: prefix) }))) ?? []
    return inputs(characters: characters, settings: settings)
  }
}
