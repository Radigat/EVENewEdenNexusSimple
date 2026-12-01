import Foundation

/// Stored open orders of one connected character.
public struct CharacterMarketOrderInput: Sendable {
  public let character: CharacterIdentity
  public let orders: Sourced<[ESICharacterOrderDTO]>

  public init(character: CharacterIdentity, orders: Sourced<[ESICharacterOrderDTO]>) {
    self.character = character
    self.orders = orders
  }
}

/// One open own market order in the market order overview (owner request
/// 30.11.2026). Missing names stay `nil`; they are never replaced by IDs or
/// guesses.
public struct CharacterMarketOrderRow: Identifiable, Equatable, Sendable {
  public struct ID: Hashable, Sendable {
    public let characterID: Int64
    public let orderID: Int64
  }

  public enum Column: Hashable, Sendable {
    case character
    case system
    case location
    case item
    case quantity
    case price
    case totalValue
  }

  public var id: ID { ID(characterID: characterID, orderID: orderID) }
  public let characterID: Int64
  public let characterName: String
  public let orderID: Int64
  public let isBuyOrder: Bool
  public let typeID: Int64
  public let typeName: String?
  public let locationID: Int64
  public let locationName: String?
  public let solarSystemID: Int64?
  public let solarSystemName: String?
  public let volumeRemain: Int64
  /// `nil` for orders stored before the overview existed.
  public let volumeTotal: Int64?
  public let price: Double

  /// Remaining quantity × price: the ISK still listed (sell) or still
  /// wanted (buy) on the market.
  public var totalValue: Double { Double(volumeRemain) * price }
}

public struct CharacterMarketOrderOverview: Equatable, Sendable {
  /// Order state of one character, also when it has no usable orders.
  public struct CharacterStatus: Identifiable, Equatable, Sendable {
    public var id: Int64 { characterID }
    public let characterID: Int64
    public let characterName: String
    public let state: DataFreshness
    /// Retrieval time of the shown orders; `nil` without usable orders.
    public let capturedAt: Date?
    public let orderCount: Int
  }

  public let rows: [CharacterMarketOrderRow]
  public let characters: [CharacterStatus]

  /// The sell orders (upper table) and buy orders (lower table).
  public var sellRows: [CharacterMarketOrderRow] { rows.filter { !$0.isBuyOrder } }
  public var buyRows: [CharacterMarketOrderRow] { rows.filter(\.isBuyOrder) }
  public var sellCount: Int { sellRows.count }
  public var buyCount: Int { buyRows.count }
  public var sellTotal: Double { sellRows.reduce(0) { $0 + $1.totalValue } }
  public var buyTotal: Double { buyRows.reduce(0) { $0 + $1.totalValue } }
  /// Orders whose station or structure has no resolved solar system.
  public var unresolvedPlaceCount: Int {
    rows.filter { $0.solarSystemID == nil }.count
  }
  /// Orders stored before the original quantity was recorded.
  public var missingTotalQuantityCount: Int {
    rows.filter { $0.volumeTotal == nil }.count
  }
  /// Oldest retrieval time of the shown orders.
  public var oldestCapturedAt: Date? {
    characters.compactMap(\.capturedAt).min()
  }

  public static let empty = Self(rows: [], characters: [])

  public init(rows: [CharacterMarketOrderRow], characters: [CharacterStatus]) {
    self.rows = rows
    self.characters = characters
  }

  /// Rows of all characters with usable orders (fresh, partial or stale, as
  /// in the net worth). Forbidden or unavailable orders give no rows but
  /// keep their state in `characters`. Orders without remaining quantity
  /// are skipped.
  public static func build(
    inputs: [CharacterMarketOrderInput],
    typeNames: [Int64: String]
  ) -> Self {
    var rows: [CharacterMarketOrderRow] = []
    var statuses: [CharacterStatus] = []
    var seen: Set<CharacterMarketOrderRow.ID> = []
    for input in inputs {
      let usable: [ESICharacterOrderDTO]?
      switch input.orders.state {
      case .fresh, .partial, .stale: usable = input.orders.value
      case .forbidden, .unavailable: usable = nil
      }
      var count = 0
      for order in usable ?? [] where order.volumeRemain > 0 {
        let row = CharacterMarketOrderRow(
          characterID: input.character.id,
          characterName: input.character.name,
          orderID: order.orderID,
          isBuyOrder: order.isBuyOrder,
          typeID: order.typeID,
          typeName: typeNames[order.typeID],
          locationID: order.locationID,
          locationName: order.locationName,
          solarSystemID: order.solarSystemID,
          solarSystemName: order.solarSystemName,
          volumeRemain: order.volumeRemain,
          volumeTotal: order.volumeTotal,
          price: order.price
        )
        guard seen.insert(row.id).inserted else { continue }
        rows.append(row)
        count += 1
      }
      statuses.append(
        CharacterStatus(
          characterID: input.character.id,
          characterName: input.character.name,
          state: input.orders.state,
          capturedAt: usable == nil ? nil : input.orders.source.capturedAt,
          orderCount: count
        )
      )
    }
    return Self(rows: rows, characters: statuses)
  }
}

/// Sorts the overview by the factual typed value of a column. Missing names
/// follow known ones in ascending and precede them in descending order; the
/// character and order ID keep equal values in a stable order.
public struct CharacterMarketOrderComparator: SortComparator, Hashable, Sendable {
  public var column: CharacterMarketOrderRow.Column
  public var order: SortOrder

  public init(column: CharacterMarketOrderRow.Column, order: SortOrder = .forward) {
    self.column = column
    self.order = order
  }

  public func compare(
    _ lhs: CharacterMarketOrderRow,
    _ rhs: CharacterMarketOrderRow
  ) -> ComparisonResult {
    let primary: ComparisonResult
    switch column {
    case .character: primary = Self.compareText(lhs.characterName, rhs.characterName)
    case .system: primary = Self.compareText(lhs.solarSystemName, rhs.solarSystemName)
    case .location: primary = Self.compareText(lhs.locationName, rhs.locationName)
    case .item: primary = Self.compareText(lhs.typeName, rhs.typeName)
    case .quantity: primary = Self.compare(lhs.volumeRemain, rhs.volumeRemain)
    case .price: primary = Self.compare(lhs.price, rhs.price)
    case .totalValue: primary = Self.compare(lhs.totalValue, rhs.totalValue)
    }
    if primary != .orderedSame {
      guard order == .reverse else { return primary }
      return primary == .orderedAscending ? .orderedDescending : .orderedAscending
    }
    let character = Self.compare(lhs.characterID, rhs.characterID)
    return character != .orderedSame ? character : Self.compare(lhs.orderID, rhs.orderID)
  }

  private static func compare<Value: Comparable>(_ lhs: Value, _ rhs: Value) -> ComparisonResult {
    lhs < rhs ? .orderedAscending : lhs > rhs ? .orderedDescending : .orderedSame
  }

  private static func compareText(_ lhs: String?, _ rhs: String?) -> ComparisonResult {
    switch (lhs, rhs) {
    case (let left?, let right?): left.localizedStandardCompare(right)
    case (.some, nil): .orderedAscending
    case (nil, .some): .orderedDescending
    case (nil, nil): .orderedSame
    }
  }
}
