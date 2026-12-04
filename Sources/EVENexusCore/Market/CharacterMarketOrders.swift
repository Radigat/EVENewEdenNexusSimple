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
    /// Units of the order from production rows (SELL_ORDER_ZUORDNUNG_PLAN C4).
    case productionUnits
    /// Units of the order from trade logbook purchases.
    case logbookUnits
    case costPerUnit
    case potentialProfit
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

  /// Origin of the units and potential profit of a sell order; `nil` until
  /// evaluated (and always for buy orders).
  public var profit: CharacterMarketOrderProfit? = nil

  /// Remaining quantity × price: the ISK still listed (sell) or still
  /// wanted (buy) on the market.
  public var totalValue: Double { Double(volumeRemain) * price }

  /// The key of the order in `OpenSellOrderAllocation`.
  public var allocationID: OpenSellOrder.ID {
    OpenSellOrder.ID(characterID: characterID, orderID: orderID)
  }
}

/// Where the units of one own sell order come from and what they would earn
/// (SELL_ORDER_ZUORDNUNG_PLAN C4, owner decisions 04.12.2026): production
/// shares at the cost per unit of their row and the current fee rates of
/// the target hub, logbook shares at the cost per unit and the frozen rates
/// of their entry. Units without an inflow are not valued.
public struct CharacterMarketOrderProfit: Equatable, Sendable {
  public struct ProductionShare: Equatable, Sendable {
    public let jobID: Int64
    public let quantity: Int64
    public let role: OpportunityHubRole
    /// `nil` when the row or its cost is unknown.
    public let costPerUnit: Double?
  }

  public struct LogbookShare: Equatable, Sendable {
    public let entryID: UUID
    public let quantity: Int64
    public let purchasedAt: Date?
    /// `nil` when the entry or its cost is unknown.
    public let costPerUnit: Double?
  }

  public let productionShares: [ProductionShare]
  public let logbookShares: [LogbookShare]
  public let unassignedUnits: Int64
  /// Reason for `unassignedUnits`.
  public let issue: OpenSellOrderIssue?
  /// Unit-weighted cost of the assigned units; not applicable without a
  /// share, unknown when one share has no cost.
  public let costPerUnit: ProductionJobAmount
  /// Net of the assigned units minus their cost; not applicable without a
  /// share, unknown when one share lacks a cost or a rate.
  public let potentialProfit: ProductionJobAmount

  public var productionUnits: Int64 { productionShares.reduce(0) { $0 + $1.quantity } }
  public var logbookUnits: Int64 { logbookShares.reduce(0) { $0 + $1.quantity } }

  public static func evaluate(
    _ assignment: OpenSellOrderAssignment,
    productionRows: [Int64: ProductionJobOverviewRow],
    logbookEntries: [UUID: TradeLogbookEntry],
    feeRates: [OpportunityHubRole: ProductionJobFeeRates]
  ) -> Self {
    let price = assignment.order.price
    var productionShares: [ProductionShare] = []
    var logbookShares: [LogbookShare] = []
    var units: Int64 = 0
    var cost: Double? = 0
    var profit: Double? = 0
    for share in assignment.shares where share.quantity > 0 {
      let unitCost: Double?
      let keep: Double?
      switch share.source {
      case .production(let jobID):
        unitCost = productionRows[jobID]?.costPerUnit.amount
        keep = Self.listedKeep(feeRates[share.role])
        productionShares.append(
          ProductionShare(
            jobID: jobID, quantity: share.quantity, role: share.role, costPerUnit: unitCost))
      case .logbook(let id):
        let entry = logbookEntries[id]
        unitCost = entry?.costPerUnit
        keep = entry?.keepFraction(for: .listedSellOrder)
        logbookShares.append(
          LogbookShare(
            entryID: id, quantity: share.quantity, purchasedAt: entry?.purchasedAt,
            costPerUnit: unitCost))
      }
      units += share.quantity
      let quantity = Double(share.quantity)
      if let unitCost, unitCost.isFinite, let total = cost {
        cost = total + unitCost * quantity
      } else {
        cost = nil
      }
      if let unitCost, unitCost.isFinite, let keep, let total = profit {
        profit = total + (price * keep - unitCost) * quantity
      } else {
        profit = nil
      }
    }
    let costPerUnit: ProductionJobAmount
    let potentialProfit: ProductionJobAmount
    if units == 0 {
      costPerUnit = .notApplicable
      potentialProfit = .notApplicable
    } else {
      costPerUnit = Self.amount(cost.map { $0 / Double(units) })
      potentialProfit = Self.amount(profit)
    }
    return Self(
      productionShares: productionShares,
      logbookShares: logbookShares,
      unassignedUnits: assignment.unassignedQuantity,
      issue: assignment.issue,
      costPerUnit: costPerUnit,
      potentialProfit: potentialProfit)
  }

  /// Every order of an allocation, evaluated with the production rows and
  /// logbook entries of the same load.
  public static func evaluate(
    _ allocation: OpenSellOrderAllocation,
    productionRows: [ProductionJobOverviewRow],
    logbookEntries: [TradeLogbookEntry],
    feeRates: [OpportunityHubRole: ProductionJobFeeRates]
  ) -> [OpenSellOrder.ID: Self] {
    let rowsByJob = Dictionary(
      productionRows.map { ($0.jobID, $0) }, uniquingKeysWith: { first, _ in first })
    let entries = Dictionary(
      logbookEntries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    var result: [OpenSellOrder.ID: Self] = [:]
    for assignment in allocation.assignments where result[assignment.order.id] == nil {
      result[assignment.order.id] = evaluate(
        assignment, productionRows: rowsByJob, logbookEntries: entries, feeRates: feeRates)
    }
    return result
  }

  /// Share an own sell order keeps at the hub: 1 − sales tax − broker fee.
  static func listedKeep(_ rates: ProductionJobFeeRates?) -> Double? {
    guard let tax = rates?.salesTaxRate, let broker = rates?.brokerFeeRate,
      tax.isFinite, broker.isFinite, tax >= 0, broker >= 0, tax + broker < 1
    else { return nil }
    return 1 - tax - broker
  }

  private static func amount(_ value: Double?) -> ProductionJobAmount {
    guard let value, value.isFinite else { return .unknown }
    return .known(value)
  }
}

/// Sum of the potential profit of the evaluated sell orders.
public struct CharacterMarketOrderProfitSummary: Equatable, Sendable {
  /// Sum of the known values.
  public let potentialProfit: Double
  /// Orders with assigned units whose value is unknown.
  public let ordersWithoutValue: Int
  /// Orders with units no inflow took.
  public let ordersWithUnassignedUnits: Int
  /// Orders with a known value.
  public let valuedOrders: Int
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

  /// Sell orders with their evaluated origin and potential profit (plan
  /// C4); orders the allocation does not hold stay unevaluated.
  public func withProfits(
    _ allocation: OpenSellOrderAllocation,
    productionRows: [ProductionJobOverviewRow],
    logbookEntries: [TradeLogbookEntry],
    feeRates: [OpportunityHubRole: ProductionJobFeeRates]
  ) -> Self {
    withProfits(
      CharacterMarketOrderProfit.evaluate(
        allocation, productionRows: productionRows, logbookEntries: logbookEntries,
        feeRates: feeRates))
  }

  /// Sell orders with already evaluated profits by order; others stay
  /// unevaluated.
  public func withProfits(_ profits: [OpenSellOrder.ID: CharacterMarketOrderProfit]) -> Self {
    let evaluated = rows.map { row -> CharacterMarketOrderRow in
      guard !row.isBuyOrder, let profit = profits[row.allocationID] else { return row }
      var row = row
      row.profit = profit
      return row
    }
    return Self(rows: evaluated, characters: characters)
  }

  /// Sum of the evaluated sell orders; `nil` while none is evaluated.
  public var profitSummary: CharacterMarketOrderProfitSummary? {
    let evaluated = sellRows.compactMap(\.profit)
    guard !evaluated.isEmpty else { return nil }
    var total = 0.0
    var valued = 0
    var withoutValue = 0
    for profit in evaluated {
      switch profit.potentialProfit {
      case .known(let value):
        total += value
        valued += 1
      case .unknown:
        withoutValue += 1
      case .notApplicable:
        break
      }
    }
    return CharacterMarketOrderProfitSummary(
      potentialProfit: total.isFinite ? total : 0,
      ordersWithoutValue: withoutValue,
      ordersWithUnassignedUnits: evaluated.filter { $0.unassignedUnits > 0 }.count,
      valuedOrders: valued)
  }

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
    case .productionUnits:
      primary = Self.compareOptional(lhs.profit?.productionUnits, rhs.profit?.productionUnits)
    case .logbookUnits:
      primary = Self.compareOptional(lhs.profit?.logbookUnits, rhs.profit?.logbookUnits)
    case .costPerUnit:
      primary = Self.compareOptional(lhs.profit?.costPerUnit.amount, rhs.profit?.costPerUnit.amount)
    case .potentialProfit:
      primary = Self.compareOptional(
        lhs.profit?.potentialProfit.amount, rhs.profit?.potentialProfit.amount)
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

  /// Missing values follow known ones; the caller reverses for descending.
  private static func compareOptional<Value: Comparable>(
    _ lhs: Value?, _ rhs: Value?
  ) -> ComparisonResult {
    switch (lhs, rhs) {
    case (let left?, let right?): compare(left, right)
    case (.some, nil): .orderedAscending
    case (nil, .some): .orderedDescending
    case (nil, nil): .orderedSame
    }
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
