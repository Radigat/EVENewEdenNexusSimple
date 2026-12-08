import Foundation

/// Life cycle of a logged purchase. `manufacturingIgnored` (shown as
/// production), `consumed` and `excluded` keep the record but take it out of
/// open quantities (HANDEL_PLAN P5/P7). The raw value `manufacturingIgnored`
/// stays for stored rows.
public enum TradeLogbookStatus: String, Codable, CaseIterable, Sendable {
  case bought
  case inTransit
  case listed
  case sold
  case manufacturingIgnored
  case consumed
  case excluded

  /// Units of an open entry still wait for their sale.
  public var isOpen: Bool {
    switch self {
    case .bought, .inTransit, .listed: true
    case .sold, .manufacturingIgnored, .consumed, .excluded: false
    }
  }

  /// Statuses that state the use instead of a sale life cycle.
  public var isUsage: Bool {
    self == .manufacturingIgnored || self == .consumed
  }

  /// Documented sort rank: the order of the life cycle above.
  public var sortRank: Int {
    Self.allCases.firstIndex(of: self) ?? Self.allCases.count
  }
}

/// What a whole logged purchase is for: a sale at one hub, own production or
/// consumption. Production and consumption close the entry.
public enum TradeLogbookUsage: Hashable, Sendable {
  case sale(OpportunityHubRole)
  case production
  case consumption

  public static var allCases: [TradeLogbookUsage] {
    OpportunityHubRole.allCases.map(Self.sale) + [.production, .consumption]
  }

  /// Documented rank: the hubs Main, Home, Coalition, then production and
  /// consumption.
  public var sortRank: Int {
    Self.allCases.firstIndex(of: self) ?? Self.allCases.count
  }
}

public enum TradeSaleKind: String, Codable, CaseIterable, Sendable {
  /// Own sell order: sales tax and broker fee.
  case listedSellOrder
  /// Sale into a buy order: sales tax only.
  case directToBuyOrder
}

/// How a value was obtained (HANDEL_PLAN P7): typed by the user, detected
/// from wallet and order data, or assumed by the documented default.
public enum TradeValueSource: String, Codable, CaseIterable, Sendable {
  case manual
  case detected
  case assumed
}

/// The wallet transaction a logbook row was created from.
public struct TradeWalletLink: Hashable, Codable, Sendable {
  public let characterID: Int64
  public let transactionID: Int64

  public init(characterID: Int64, transactionID: Int64) {
    self.characterID = characterID
    self.transactionID = transactionID
  }
}

/// A wallet journal booking (contract payment or ISK transfer) a sale
/// assignment refers to (PRODUKTIONSUEBERSICHT_ESI_PLAN D1).
public struct TradeWalletJournalLink: Hashable, Codable, Sendable {
  public let characterID: Int64
  public let journalID: Int64

  public init(characterID: Int64, journalID: Int64) {
    self.characterID = characterID
    self.journalID = journalID
  }
}

public struct TradeLogbookSale: Identifiable, Equatable, Sendable {
  public let id: UUID
  public var soldAt: Date
  public var quantity: Int64
  public var unitPrice: Double
  public var kind: TradeSaleKind
  public var kindSource: TradeValueSource
  /// Sales tax actually paid for these units, taken from the wallet journal
  /// (positive ISK). `nil` falls back to the frozen tax rate.
  public var salesTaxPaid: Double?
  public var walletLink: TradeWalletLink?

  public init(
    id: UUID = UUID(),
    soldAt: Date,
    quantity: Int64,
    unitPrice: Double,
    kind: TradeSaleKind,
    kindSource: TradeValueSource = .manual,
    salesTaxPaid: Double? = nil,
    walletLink: TradeWalletLink? = nil
  ) {
    self.id = id
    self.soldAt = soldAt
    self.quantity = quantity
    self.unitPrice = unitPrice
    self.kind = kind
    self.kindSource = kindSource
    self.salesTaxPaid = salesTaxPaid
    self.walletLink = walletLink
  }
}

/// Where the market currently stands relative to the planned sale price.
public enum TradeLogbookReminder: Equatable, Sendable {
  case noPlannedPrice
  case marketUnknown
  /// The best sell price at the target hub is at or above the plan.
  case reached(currentBestSell: Double)
  /// The best sell price at the target hub is below the plan.
  case below(currentBestSell: Double)
}

public enum TradeLogbookValidationError: Error, Equatable, Sendable {
  case invalidField(String)
  case soldMoreThanBought
}

/// One logged purchase with its sales. Rates are frozen when the entry is
/// created so later fee changes never rewrite history. Unknown values stay
/// `nil`, never zero.
public struct TradeLogbookEntry: Identifiable, Equatable, Sendable {
  public let id: UUID
  public var createdAt: Date
  public var updatedAt: Date
  public var purchasedAt: Date
  public var typeID: Int64
  public var typeName: String
  public var quantity: Int64
  /// Price paid per unit, without the buy-order broker fee.
  public var buyUnitPrice: Double
  public var buySide: TradeQuoteSide
  public var buyBrokerFeeRate: Double?
  public var sourceRole: OpportunityHubRole
  public var sourceLocationName: String?
  public var targetRole: OpportunityHubRole
  public var targetLocationName: String?
  public var plannedSellUnitPrice: Double?
  /// Transport for the whole quantity; zero for station trading, `nil` when
  /// unknown.
  public var transportCostTotal: Double?
  public var salesTaxRate: Double?
  public var sellBrokerFeeRate: Double?
  public var status: TradeLogbookStatus
  public var notes: String
  public var sales: [TradeLogbookSale]
  public var walletLink: TradeWalletLink?
  public var buySideSource: TradeValueSource
  /// The transport was estimated from the transport basis, not entered.
  public var transportEstimated: Bool

  public init(
    id: UUID = UUID(),
    createdAt: Date = .now,
    updatedAt: Date = .now,
    purchasedAt: Date = .now,
    typeID: Int64,
    typeName: String,
    quantity: Int64,
    buyUnitPrice: Double,
    buySide: TradeQuoteSide,
    buyBrokerFeeRate: Double?,
    sourceRole: OpportunityHubRole,
    sourceLocationName: String?,
    targetRole: OpportunityHubRole,
    targetLocationName: String?,
    plannedSellUnitPrice: Double?,
    transportCostTotal: Double?,
    salesTaxRate: Double?,
    sellBrokerFeeRate: Double?,
    status: TradeLogbookStatus = .bought,
    notes: String = "",
    sales: [TradeLogbookSale] = [],
    walletLink: TradeWalletLink? = nil,
    buySideSource: TradeValueSource = .manual,
    transportEstimated: Bool = false
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.purchasedAt = purchasedAt
    self.typeID = typeID
    self.typeName = typeName
    self.quantity = quantity
    self.buyUnitPrice = buyUnitPrice
    self.buySide = buySide
    self.buyBrokerFeeRate = buyBrokerFeeRate
    self.sourceRole = sourceRole
    self.sourceLocationName = sourceLocationName
    self.targetRole = targetRole
    self.targetLocationName = targetLocationName
    self.plannedSellUnitPrice = plannedSellUnitPrice
    self.transportCostTotal = transportCostTotal
    self.salesTaxRate = salesTaxRate
    self.sellBrokerFeeRate = sellBrokerFeeRate
    self.status = status
    self.notes = notes
    self.sales = sales
    self.walletLink = walletLink
    self.buySideSource = buySideSource
    self.transportEstimated = transportEstimated
  }

  public var usage: TradeLogbookUsage {
    switch status {
    case .manufacturingIgnored: .production
    case .consumed: .consumption
    default: .sale(targetRole)
    }
  }

  /// Sets the use of the whole entry. Returning to a sale reopens a
  /// production or consumption entry as bought; the target hub of such an
  /// entry stays unchanged.
  public mutating func setUsage(_ usage: TradeLogbookUsage) {
    switch usage {
    case .sale(let role):
      targetRole = role
      if status.isUsage { status = .bought }
    case .production:
      status = .manufacturingIgnored
    case .consumption:
      status = .consumed
    }
  }

  /// Sets one usage for several entries at once, with the same rules as the
  /// editor: a changed target hub takes that hub's current location name, and
  /// an entry reopened for a sale whose units are all sold stays sold.
  /// Returns only the entries that actually change, in input order.
  public static func applyingUsage(
    _ usage: TradeLogbookUsage,
    to entries: [TradeLogbookEntry],
    targetLocationNames: [OpportunityHubRole: String]
  ) -> [TradeLogbookEntry] {
    entries.compactMap { entry in
      var updated = entry
      updated.setUsage(usage)
      if updated.targetRole != entry.targetRole {
        updated.targetLocationName = targetLocationNames[updated.targetRole]
      }
      if updated.status.isOpen, updated.soldQuantity >= updated.quantity {
        updated.status = .sold
      }
      return updated == entry ? nil : updated
    }
  }

  public var soldQuantity: Int64 {
    sales.reduce(0) { $0 + $1.quantity }
  }

  /// Units still waiting for their sale; closed statuses count zero.
  public var openQuantity: Int64 {
    status.isOpen ? max(0, quantity - soldQuantity) : 0
  }

  /// Purchase cost per unit including the buy-order broker fee.
  public var purchaseCostPerUnit: Double? {
    switch buySide {
    case .minSell:
      return buyUnitPrice
    case .maxBuy:
      return buyBrokerFeeRate.map { buyUnitPrice * (1 + $0) }
    }
  }

  public var transportCostPerUnit: Double? {
    guard quantity > 0 else { return nil }
    return transportCostTotal.map { $0 / Double(quantity) }
  }

  public var costPerUnit: Double? {
    guard let purchase = purchaseCostPerUnit,
      let transport = transportCostPerUnit
    else { return nil }
    return purchase + transport
  }

  /// Planned net sale per unit through an own sell order.
  public var plannedNetSalePerUnit: Double? {
    guard let price = plannedSellUnitPrice,
      let keep = keepFraction(for: .listedSellOrder)
    else { return nil }
    return price * keep
  }

  public var plannedProfit: Double? {
    guard let net = plannedNetSalePerUnit, let cost = costPerUnit else {
      return nil
    }
    return (net - cost) * Double(quantity)
  }

  /// Result of the recorded sales: net revenue minus the cost of exactly the
  /// sold units. Paid sales tax from the journal replaces the frozen tax
  /// rate; the broker fee of an own sell order is always calculated.
  /// `nil` until something is sold or while a needed rate is unknown.
  public var realizedProfit: Double? {
    guard !sales.isEmpty, let cost = costPerUnit else { return nil }
    var revenue = 0.0
    for sale in sales {
      guard let net = netRevenue(of: sale) else { return nil }
      revenue += net
    }
    let result = revenue - Double(soldQuantity) * cost
    return result.isFinite ? result : nil
  }

  /// Quantity-weighted average sale price; `nil` without sales.
  public var averageSalePrice: Double? {
    let quantity = soldQuantity
    guard quantity > 0 else { return nil }
    let gross = sales.reduce(0.0) { $0 + Double($1.quantity) * $1.unitPrice }
    return gross / Double(quantity)
  }

  /// `(average sale − planned) ÷ planned`; negative means below plan.
  public var saleDeviationFromPlan: Double? {
    guard let average = averageSalePrice,
      let planned = plannedSellUnitPrice, planned > 0
    else { return nil }
    return (average - planned) / planned
  }

  public func netRevenue(of sale: TradeLogbookSale) -> Double? {
    let gross = Double(sale.quantity) * sale.unitPrice
    guard let broker = brokerFee(of: sale), let tax = salesTax(of: sale) else { return nil }
    return gross - tax - broker
  }

  /// Broker fee of a sale: the frozen rate for an own sell order, 0 for a
  /// sale into a buy order; `nil` while the rate is unknown.
  public func brokerFee(of sale: TradeLogbookSale) -> Double? {
    switch sale.kind {
    case .directToBuyOrder:
      return 0
    case .listedSellOrder:
      guard let rate = sellBrokerFeeRate else { return nil }
      return Double(sale.quantity) * sale.unitPrice * rate
    }
  }

  /// Sales tax of a sale: the paid tax when recorded, otherwise the frozen
  /// rate; `nil` while both are unknown.
  public func salesTax(of sale: TradeLogbookSale) -> Double? {
    if let paid = sale.salesTaxPaid { return paid }
    guard let tax = salesTaxRate else { return nil }
    return Double(sale.quantity) * sale.unitPrice * tax
  }

  public func reminder(currentBestSell: Double?) -> TradeLogbookReminder {
    guard let planned = plannedSellUnitPrice else { return .noPlannedPrice }
    guard let current = currentBestSell, current.isFinite, current > 0 else {
      return .marketUnknown
    }
    return current >= planned
      ? .reached(currentBestSell: current) : .below(currentBestSell: current)
  }

  public func validate() throws {
    guard !typeName.trimmingCharacters(in: .whitespaces).isEmpty, typeID > 0
    else { throw TradeLogbookValidationError.invalidField("type") }
    guard quantity > 0 else {
      throw TradeLogbookValidationError.invalidField("quantity")
    }
    guard buyUnitPrice.isFinite, buyUnitPrice >= 0 else {
      throw TradeLogbookValidationError.invalidField("buyUnitPrice")
    }
    for (name, rate) in [
      ("buyBrokerFeeRate", buyBrokerFeeRate),
      ("salesTaxRate", salesTaxRate),
      ("sellBrokerFeeRate", sellBrokerFeeRate),
    ] {
      if let rate, !(rate.isFinite && rate >= 0 && rate < 1) {
        throw TradeLogbookValidationError.invalidField(name)
      }
    }
    for (name, amount) in [
      ("plannedSellUnitPrice", plannedSellUnitPrice),
      ("transportCostTotal", transportCostTotal),
    ] {
      if let amount, !(amount.isFinite && amount >= 0) {
        throw TradeLogbookValidationError.invalidField(name)
      }
    }
    for sale in sales {
      guard sale.quantity > 0 else {
        throw TradeLogbookValidationError.invalidField("sale.quantity")
      }
      guard sale.unitPrice.isFinite, sale.unitPrice >= 0 else {
        throw TradeLogbookValidationError.invalidField("sale.unitPrice")
      }
    }
    guard soldQuantity <= quantity else {
      throw TradeLogbookValidationError.soldMoreThanBought
    }
  }

  /// Share of the gross a sale of this entry keeps after the frozen sales
  /// tax and, for an own sell order, the frozen sell broker fee; `nil` while
  /// a needed rate is unknown. Also values the units of an open sell order
  /// (SELL_ORDER_ZUORDNUNG_PLAN C4).
  public func keepFraction(for kind: TradeSaleKind) -> Double? {
    guard let tax = salesTaxRate else { return nil }
    switch kind {
    case .directToBuyOrder:
      return tax < 1 ? 1 - tax : nil
    case .listedSellOrder:
      guard let broker = sellBrokerFeeRate, tax + broker < 1 else { return nil }
      return 1 - tax - broker
    }
  }
}

public enum TradeLogbookSummary {
  /// Open units per type for one target hub.
  public static func openQuantities(
    _ entries: [TradeLogbookEntry],
    targetRole: OpportunityHubRole
  ) -> [Int64: Int64] {
    entries.reduce(into: [:]) { result, entry in
      guard entry.targetRole == targetRole, entry.openQuantity > 0 else {
        return
      }
      result[entry.typeID, default: 0] += entry.openQuantity
    }
  }
}

public enum TradeLogbookSortColumn: String, CaseIterable, Hashable, Sendable {
  case purchasedAt
  case item
  case quantity
  case openQuantity
  case buyUnitPrice
  case costPerUnit
  case targetHub
  case plannedSellUnitPrice
  case averageSalePrice
  case currentBestSell
  case plannedProfit
  case realizedProfit
  case status
}

/// Typed logbook sorting: unknown values follow known ones ascending and
/// precede them descending; the entry ID is the final tie-breaker. The target
/// column sorts by the usage rank (Main, Home, Coalition, production,
/// consumption); statuses by their documented life-cycle rank.
public enum TradeLogbookSorter {
  public static func sorted(
    _ entries: [TradeLogbookEntry],
    by column: TradeLogbookSortColumn,
    ascending: Bool,
    currentBestSell: [UUID: Double] = [:]
  ) -> [TradeLogbookEntry] {
    entries.sorted { lhs, rhs in
      if column == .item {
        let order = lhs.typeName.localizedCaseInsensitiveCompare(rhs.typeName)
        if order != .orderedSame {
          return ascending
            ? order == .orderedAscending : order == .orderedDescending
        }
        return lhs.id.uuidString < rhs.id.uuidString
      }
      let left = value(lhs, column, currentBestSell)
      let right = value(rhs, column, currentBestSell)
      switch (left, right) {
      case (let left?, let right?):
        if left != right { return ascending ? left < right : left > right }
      case (.some, nil):
        return ascending
      case (nil, .some):
        return !ascending
      case (nil, nil):
        break
      }
      return lhs.id.uuidString < rhs.id.uuidString
    }
  }

  private static func value(
    _ entry: TradeLogbookEntry,
    _ column: TradeLogbookSortColumn,
    _ currentBestSell: [UUID: Double]
  ) -> Double? {
    switch column {
    case .item: nil
    case .purchasedAt: entry.purchasedAt.timeIntervalSince1970
    case .quantity: Double(entry.quantity)
    case .openQuantity: Double(entry.openQuantity)
    case .buyUnitPrice: entry.buyUnitPrice
    case .costPerUnit: entry.costPerUnit
    case .targetHub: Double(entry.usage.sortRank)
    case .plannedSellUnitPrice: entry.plannedSellUnitPrice
    case .averageSalePrice: entry.averageSalePrice
    case .currentBestSell: currentBestSell[entry.id]
    case .plannedProfit: entry.plannedProfit
    case .realizedProfit: entry.realizedProfit
    case .status: Double(entry.status.sortRank)
    }
  }
}

/// Where a sale of the logbook's sale list comes from (owner decision
/// 07.12.2026: market and contract sales of the wallet plus sales typed in
/// the logbook editor).
public enum TradeSaleRecordSource: String, CaseIterable, Sendable {
  /// Sale transaction of the wallet.
  case market
  /// `contract_price` booking of the wallet journal (accepted own contract).
  case contract
  /// Sale typed in the logbook editor, without a wallet booking.
  case manual

  /// Documented sort rank: market, contract, typed by hand.
  public var sortRank: Int {
    Self.allCases.firstIndex(of: self) ?? Self.allCases.count
  }
}

/// What a listed sale sold.
public enum TradeSaleRecordContent: Equatable, Sendable {
  case item(typeID: Int64)
  /// A contract with several item types or requested items; the amount
  /// cannot be split by type.
  case severalItems
  /// A contract whose items are not stored.
  case unknownItems

  public var typeID: Int64? {
    if case .item(let typeID) = self { return typeID }
    return nil
  }
}

/// Where a market sale took place.
public enum TradeSalePlace: Equatable, Sendable {
  /// First configured hub role of the sale's location.
  case hub(OpportunityHubRole)
  case outsideHubs
  /// No location is known (contracts, sales typed by hand, old data).
  case unknown

  /// Documented sort rank: Main, Home, Coalition, outside the hubs;
  /// `nil` while unknown.
  public var sortRank: Int? {
    switch self {
    case .hub(let role): OpportunityHubRole.allCases.firstIndex(of: role)
    case .outsideHubs: OpportunityHubRole.allCases.count
    case .unknown: nil
    }
  }
}

/// One sale of the logbook's sale list. Unknown values stay `nil`, never
/// zero.
public struct TradeSaleRecord: Identifiable, Equatable, Sendable {
  /// `market:<character>:<transaction>`, `contract:<character>:<journal>`
  /// or `manual:<sale>`.
  public let id: String
  public let source: TradeSaleRecordSource
  public let characterID: Int64?
  public let soldAt: Date
  public let content: TradeSaleRecordContent
  /// Sold units; `nil` when the contract items are unknown.
  public let quantity: Int64?
  /// `nil` for contracts whose amount cannot be split by unit.
  public let unitPrice: Double?
  /// Gross amount before taxes and fees.
  public let grossAmount: Double
  public let place: TradeSalePlace
  /// Order type of a market or typed sale; `nil` for contracts.
  public let kind: TradeSaleKind?
  public let kindSource: TradeValueSource?
  /// Paid sales tax of a market sale from the journal.
  public let salesTaxPaid: Double?
  /// Fee of a contract from the seller's journal; `nil` for other sources.
  public let contractFee: ProductionContractFee?
  public let walletLink: TradeWalletLink?
  public let journalLink: TradeWalletJournalLink?
  /// Logbook entry of a sale typed by hand.
  public let logbookEntryID: UUID?

  public init(
    id: String,
    source: TradeSaleRecordSource,
    characterID: Int64?,
    soldAt: Date,
    content: TradeSaleRecordContent,
    quantity: Int64?,
    unitPrice: Double?,
    grossAmount: Double,
    place: TradeSalePlace,
    kind: TradeSaleKind?,
    kindSource: TradeValueSource?,
    salesTaxPaid: Double?,
    contractFee: ProductionContractFee?,
    walletLink: TradeWalletLink? = nil,
    journalLink: TradeWalletJournalLink? = nil,
    logbookEntryID: UUID? = nil
  ) {
    self.id = id
    self.source = source
    self.characterID = characterID
    self.soldAt = soldAt
    self.content = content
    self.quantity = quantity
    self.unitPrice = unitPrice
    self.grossAmount = grossAmount
    self.place = place
    self.kind = kind
    self.kindSource = kindSource
    self.salesTaxPaid = salesTaxPaid
    self.contractFee = contractFee
    self.walletLink = walletLink
    self.journalLink = journalLink
    self.logbookEntryID = logbookEntryID
  }

  /// Paid sales tax (market) or known contract fee; `nil` when none is
  /// recorded or the fee is unknown.
  public var feeAmount: Double? {
    if let contractFee {
      if case .known(let fee) = contractFee { return fee }
      return nil
    }
    return salesTaxPaid
  }
}

/// Where the units of a listed sale went. Documented sort rank: the order of
/// the cases.
public enum TradeSaleAssignmentState: Int, CaseIterable, Sendable {
  /// Every unit belongs to logbook purchases.
  case logbook
  /// Every unit belongs to the production overview.
  case production
  /// Every unit belongs to sale receipts of the planner archive.
  case plannerArchive
  /// All units are assigned, to more than one of the above.
  case several
  /// Some units are assigned, some are not.
  case partial
  /// No unit is assigned.
  case unassigned

  public var sortRank: Int { rawValue }
}

public struct TradeSaleAssignment: Equatable, Sendable {
  public let logbookUnits: Int64
  public let productionUnits: Int64
  public let plannerArchiveUnits: Int64
  /// Units nobody took; `nil` when the sale has no known unit count.
  public let openUnits: Int64?
  public let state: TradeSaleAssignmentState

  public init(
    logbookUnits: Int64,
    productionUnits: Int64,
    plannerArchiveUnits: Int64,
    totalUnits: Int64?
  ) {
    self.logbookUnits = logbookUnits
    self.productionUnits = productionUnits
    self.plannerArchiveUnits = plannerArchiveUnits
    let assigned = logbookUnits + productionUnits + plannerArchiveUnits
    openUnits = totalUnits.map { max(0, $0 - assigned) }
    let targets = [logbookUnits, productionUnits, plannerArchiveUnits].filter { $0 > 0 }
    if assigned <= 0 {
      state = .unassigned
    } else if let open = openUnits, open > 0 {
      state = .partial
    } else if targets.count > 1 {
      state = .several
    } else if logbookUnits > 0 {
      state = .logbook
    } else if productionUnits > 0 {
      state = .production
    } else {
      state = .plannerArchive
    }
  }
}

/// The sale list of the trade logbook: every market sale and every accepted
/// own contract (`contract_price`) of the stored wallet data, plus the sales
/// typed in the logbook editor. Order type and paid tax are detected exactly
/// like in the wallet matching; transfers are no sales.
public enum TradeSalesLedger {
  /// Market and contract sales of the stored wallet data, oldest first.
  public static func walletRecords(
    transactions: [TradeWalletTransaction],
    journal: [TradeWalletJournalEntry],
    contractItems: [TradeWalletContractItem],
    orders: [TradeWalletOrder],
    hubLocations: [OpportunityHubRole: Int64],
    charactersWithOrders: Set<Int64>
  ) -> [TradeSaleRecord] {
    let rolesByLocation = TradeWalletReconciler.rolesByLocation(hubLocations)
    let taxByTransaction = TradeWalletReconciler.paidTax(journal)
    let ordersByKey = TradeWalletReconciler.ordersByKey(orders)
    var records: [TradeSaleRecord] = []

    for transaction in transactions where !transaction.isBuy {
      let gross = Double(transaction.quantity) * transaction.unitPrice
      guard transaction.quantity > 0, gross.isFinite else { continue }
      let link = TradeWalletLink(
        characterID: transaction.characterID,
        transactionID: transaction.transactionID
      )
      let place: TradeSalePlace =
        if let location = transaction.locationID {
          rolesByLocation[location]?.first.map(TradeSalePlace.hub) ?? .outsideHubs
        } else {
          .unknown
        }
      let detection = TradeWalletReconciler.ownOrder(
        transaction, ordersByKey, charactersWithOrders)
      records.append(
        TradeSaleRecord(
          id: "market:\(transaction.characterID):\(transaction.transactionID)",
          source: .market,
          characterID: transaction.characterID,
          soldAt: transaction.date,
          content: .item(typeID: transaction.typeID),
          quantity: transaction.quantity,
          unitPrice: transaction.unitPrice,
          grossAmount: gross,
          place: place,
          kind: detection.isOwnOrder ? .listedSellOrder : .directToBuyOrder,
          kindSource: detection.source,
          salesTaxPaid: taxByTransaction[link],
          contractFee: nil,
          walletLink: link
        )
      )
    }

    let itemsByContract = Dictionary(grouping: contractItems) {
      ProductionContractKey(characterID: $0.characterID, contractID: $0.contractID)
    }
    let fees = ProductionSaleReconciliation.contractFees(journal)
    for entry in journal where entry.refType == "contract_price" {
      guard let amount = entry.amount, amount.isFinite, amount > 0 else { continue }
      let contractID = entry.contextIDType == "contract_id" ? entry.contextID : nil
      let key = contractID.map {
        ProductionContractKey(characterID: entry.characterID, contractID: $0)
      }
      let content: TradeSaleRecordContent
      let quantity: Int64?
      switch ProductionSaleDetector.contractContent(key.flatMap { itemsByContract[$0] } ?? []) {
      case .single(let typeID, let units):
        content = .item(typeID: typeID)
        quantity = units > 0 ? units : nil
      case .several(let includedQuantity):
        content = .severalItems
        quantity = includedQuantity > 0 ? includedQuantity : nil
      case .unavailable:
        content = .unknownItems
        quantity = nil
      }
      let unitPrice: Double? =
        if case .item = content, let quantity { amount / Double(quantity) } else { nil }
      records.append(
        TradeSaleRecord(
          id: "contract:\(entry.characterID):\(entry.journalID)",
          source: .contract,
          characterID: entry.characterID,
          soldAt: entry.date,
          content: content,
          quantity: quantity,
          unitPrice: unitPrice,
          grossAmount: amount,
          place: .unknown,
          kind: nil,
          kindSource: nil,
          salesTaxPaid: nil,
          contractFee: key.flatMap { fees[$0] } ?? ProductionContractFee.none,
          journalLink: TradeWalletJournalLink(
            characterID: entry.characterID, journalID: entry.journalID)
        )
      )
    }
    return records.sorted { $0.soldAt != $1.soldAt ? $0.soldAt < $1.soldAt : $0.id < $1.id }
  }

  /// Sales typed in the logbook editor; wallet sales of an entry are already
  /// listed as market sales.
  public static func manualRecords(_ entries: [TradeLogbookEntry]) -> [TradeSaleRecord] {
    entries.flatMap { entry in
      entry.sales.compactMap { sale -> TradeSaleRecord? in
        guard sale.walletLink == nil else { return nil }
        let gross = Double(sale.quantity) * sale.unitPrice
        guard gross.isFinite else { return nil }
        return TradeSaleRecord(
          id: "manual:\(sale.id.uuidString)",
          source: .manual,
          characterID: nil,
          soldAt: sale.soldAt,
          content: .item(typeID: entry.typeID),
          quantity: sale.quantity,
          unitPrice: sale.unitPrice,
          grossAmount: gross,
          place: .unknown,
          kind: sale.kind,
          kindSource: sale.kindSource,
          salesTaxPaid: sale.salesTaxPaid,
          contractFee: nil,
          logbookEntryID: entry.id
        )
      }
    }
  }

  /// Where the units of each listed sale went, by record ID: logbook sales
  /// with the wallet link, stored production assignments and sale receipts of
  /// the planner archive.
  public static func assignments(
    for records: [TradeSaleRecord],
    entries: [TradeLogbookEntry],
    productionSales: [ProductionJobSale],
    plannerArchiveMarket: [TradeWalletLink: Int64],
    plannerArchiveJournal: [TradeWalletJournalLink: Int64]
  ) -> [String: TradeSaleAssignment] {
    var logbook: [TradeWalletLink: Int64] = [:]
    for entry in entries {
      for sale in entry.sales {
        if let link = sale.walletLink { logbook[link, default: 0] += sale.quantity }
      }
    }
    var productionMarket: [TradeWalletLink: Int64] = [:]
    var productionJournal: [TradeWalletJournalLink: Int64] = [:]
    for sale in productionSales {
      guard let characterID = sale.characterID, let referenceID = sale.referenceID
      else { continue }
      switch sale.source {
      case .market:
        productionMarket[
          TradeWalletLink(characterID: characterID, transactionID: referenceID),
          default: 0] += sale.quantity
      case .contract:
        productionJournal[
          TradeWalletJournalLink(characterID: characterID, journalID: referenceID),
          default: 0] += sale.quantity
      case .transfer, .manual:
        continue
      }
    }
    var result: [String: TradeSaleAssignment] = [:]
    for record in records {
      switch record.source {
      case .manual:
        result[record.id] = TradeSaleAssignment(
          logbookUnits: record.quantity ?? 0, productionUnits: 0, plannerArchiveUnits: 0,
          totalUnits: record.quantity)
      case .market:
        guard let link = record.walletLink else { continue }
        result[record.id] = TradeSaleAssignment(
          logbookUnits: logbook[link, default: 0],
          productionUnits: productionMarket[link, default: 0],
          plannerArchiveUnits: plannerArchiveMarket[link, default: 0],
          totalUnits: record.quantity)
      case .contract:
        guard let link = record.journalLink else { continue }
        result[record.id] = TradeSaleAssignment(
          logbookUnits: 0,
          productionUnits: productionJournal[link, default: 0],
          plannerArchiveUnits: plannerArchiveJournal[link, default: 0],
          totalUnits: record.quantity)
      }
    }
    return result
  }
}

// MARK: Net profit of the sale list (owner decision 07.12.2026)

/// One share of a wallet sale that a planner archive production took as
/// sale receipt, with the production's frozen cost per unit.
public struct TradeSaleArchiveShare: Equatable, Sendable {
  public let rowID: UUID
  public let quantity: Int64
  /// Gross amount of the share before taxes and fees.
  public let grossAmount: Double
  /// `nil` when the frozen cost or one of its parts is missing.
  public let costPerUnit: Double?

  public init(rowID: UUID, quantity: Int64, grossAmount: Double, costPerUnit: Double?) {
    self.rowID = rowID
    self.quantity = quantity
    self.grossAmount = grossAmount
    self.costPerUnit = costPerUnit
  }
}

/// Archive shares of all wallet sales, by booking.
public struct TradeSaleArchiveShares: Equatable, Sendable {
  public var market: [TradeWalletLink: [TradeSaleArchiveShare]]
  public var journal: [TradeWalletJournalLink: [TradeSaleArchiveShare]]

  public init(
    market: [TradeWalletLink: [TradeSaleArchiveShare]] = [:],
    journal: [TradeWalletJournalLink: [TradeSaleArchiveShare]] = [:]
  ) {
    self.market = market
    self.journal = journal
  }
}

/// Cost basis of a production overview row for the sale list.
public struct TradeSaleProductionBasis: Equatable, Sendable {
  /// Full production cost per unit of the row; `nil` while unknown.
  public let costPerUnit: Double?
  /// Current sales tax rate of the row's target hub, used when the paid tax
  /// of a sale is missing.
  public let salesTaxRate: Double?

  public init(costPerUnit: Double?, salesTaxRate: Double?) {
    self.costPerUnit = costPerUnit
    self.salesTaxRate = salesTaxRate
  }
}

/// Everything the net profit of the sale list reads.
public struct TradeSaleProfitInputs: Sendable {
  public var entries: [TradeLogbookEntry]
  public var productionSales: [ProductionJobSale]
  /// Production overview rows by job ID; without a row the cost of its
  /// units stays unknown.
  public var production: [Int64: TradeSaleProductionBasis]
  public var archive: TradeSaleArchiveShares
  /// Current fees of the hubs, for archive shares and unassigned units.
  public var hubFees: [OpportunityHubRole: TradeHubFees]

  public init(
    entries: [TradeLogbookEntry] = [],
    productionSales: [ProductionJobSale] = [],
    production: [Int64: TradeSaleProductionBasis] = [:],
    archive: TradeSaleArchiveShares = TradeSaleArchiveShares(),
    hubFees: [OpportunityHubRole: TradeHubFees] = [:]
  ) {
    self.entries = entries
    self.productionSales = productionSales
    self.production = production
    self.archive = archive
    self.hubFees = hubFees
  }
}

/// A sum over the units of one or more sales: the sum of the known shares,
/// which covers `coveredUnits` of `totalUnits`. `nil` when no share is
/// known, never 0.
public struct TradeSaleAmount: Equatable, Sendable {
  public let value: Double?
  public let coveredUnits: Int64
  /// Units of the sales; 0 for a sale without a known unit count.
  public let totalUnits: Int64

  public init(value: Double?, coveredUnits: Int64, totalUnits: Int64) {
    self.value = value
    self.coveredUnits = coveredUnits
    self.totalUnits = totalUnits
  }

  /// A known value that covers only part of the units.
  public var isPartial: Bool { value != nil && coveredUnits < totalUnits }

  /// Sum of several amounts; known values add up, `nil` only when none is
  /// known.
  public static func sum(_ amounts: [TradeSaleAmount]) -> TradeSaleAmount {
    let known = amounts.compactMap(\.value)
    return TradeSaleAmount(
      value: known.isEmpty ? nil : known.reduce(0, +),
      coveredUnits: amounts.reduce(0) { $0 + $1.coveredUnits },
      totalUnits: amounts.reduce(0) { $0 + $1.totalUnits })
  }
}

/// Where the sales tax of a listed sale comes from.
public enum TradeSaleTaxOrigin: Equatable, Sendable {
  /// Paid tax from the wallet journal or typed in the logbook.
  case paid
  /// At least one share is calculated from a tax rate because no paid tax
  /// is recorded; the rate when all those shares use the same one.
  case rate(Double?)
  /// Contract: broker fee plus contract sales tax of the seller's journal.
  case contractFee
}

/// Net profit of one listed sale (owner decision 07.12.2026). The units are
/// split into the shares of logbook entries, production rows, planner
/// archive rows and the unassigned rest. Each share keeps the fees as its
/// target booked them; the cost comes from the target. Known shares add up;
/// a value that covers fewer than all units is partial.
public struct TradeSaleProfit: Equatable, Sendable {
  public let salesTax: TradeSaleAmount
  public let taxOrigin: TradeSaleTaxOrigin
  /// `nil` for contracts: their broker fee is part of the contract fee.
  public let brokerFee: TradeSaleAmount?
  public let net: TradeSaleAmount
  public let cost: TradeSaleAmount
  public let profit: TradeSaleAmount
  /// The sale has a known unit count.
  public let quantityKnown: Bool
  /// Units no logbook entry, production or archive row took.
  public let openUnits: Int64
  /// Assigned units whose cost is unknown.
  public let unknownCostUnits: Int64
  /// Units with a known cost whose net is unknown.
  public let unknownNetUnits: Int64

  public init(
    salesTax: TradeSaleAmount,
    taxOrigin: TradeSaleTaxOrigin,
    brokerFee: TradeSaleAmount?,
    net: TradeSaleAmount,
    cost: TradeSaleAmount,
    profit: TradeSaleAmount,
    quantityKnown: Bool,
    openUnits: Int64,
    unknownCostUnits: Int64,
    unknownNetUnits: Int64
  ) {
    self.salesTax = salesTax
    self.taxOrigin = taxOrigin
    self.brokerFee = brokerFee
    self.net = net
    self.cost = cost
    self.profit = profit
    self.quantityKnown = quantityKnown
    self.openUnits = openUnits
    self.unknownCostUnits = unknownCostUnits
    self.unknownNetUnits = unknownNetUnits
  }

  /// Net profit per unit of the covered units.
  public var profitPerUnit: Double? {
    guard let value = profit.value, profit.coveredUnits > 0 else { return nil }
    return value / Double(profit.coveredUnits)
  }
}

/// Net profit of the sale list (owner decision 07.12.2026):
/// - logbook share: paid tax or the entry's frozen tax rate, broker fee from
///   the entry's frozen rate (0 into a buy order), cost per unit of the
///   entry (purchase, broker at purchase, transport);
/// - production share: paid tax or the row's tax rate, broker fee frozen at
///   assignment, contract fee share; full production cost per unit;
/// - planner archive share: its part of the paid tax (otherwise the sale
///   hub's tax rate), broker fee from the sale hub's current rate for an own
///   sell order, the frozen archive cost per unit;
/// - unassigned units: tax and broker fee like the archive, no cost.
/// Contracts keep their fee in the tax column; a contract without a known
/// unit count has a net but no cost and no profit.
public enum TradeSaleProfitCalculator {
  private struct Share {
    let units: Int64
    let tax: Double?
    /// The tax rate used when no paid tax is recorded; `nil` when paid.
    let taxRate: Double??
    let broker: Double?
    let net: Double?
    let costPerUnit: Double?
    let assigned: Bool
  }

  /// Net profit of every record, by record ID.
  public static func profits(
    for records: [TradeSaleRecord],
    inputs: TradeSaleProfitInputs
  ) -> [String: TradeSaleProfit] {
    var logbookByLink: [TradeWalletLink: [(TradeLogbookEntry, TradeLogbookSale)]] = [:]
    var manualByID: [String: (TradeLogbookEntry, TradeLogbookSale)] = [:]
    for entry in inputs.entries {
      for sale in entry.sales {
        if let link = sale.walletLink {
          logbookByLink[link, default: []].append((entry, sale))
        } else {
          manualByID["manual:\(sale.id.uuidString)"] = (entry, sale)
        }
      }
    }
    var productionMarket: [TradeWalletLink: [ProductionJobSale]] = [:]
    var productionJournal: [TradeWalletJournalLink: [ProductionJobSale]] = [:]
    for sale in inputs.productionSales {
      guard let characterID = sale.characterID, let referenceID = sale.referenceID else {
        continue
      }
      switch sale.source {
      case .market:
        productionMarket[
          TradeWalletLink(characterID: characterID, transactionID: referenceID), default: []
        ].append(sale)
      case .contract:
        productionJournal[
          TradeWalletJournalLink(characterID: characterID, journalID: referenceID),
          default: []
        ].append(sale)
      case .transfer, .manual:
        continue
      }
    }
    var result: [String: TradeSaleProfit] = [:]
    for record in records {
      var shares: [Share] = []
      switch record.source {
      case .market:
        if let link = record.walletLink {
          shares += (logbookByLink[link] ?? []).map(logbookShare)
          shares += (productionMarket[link] ?? []).map { productionShare($0, inputs) }
          shares += (inputs.archive.market[link] ?? []).map {
            ownShare(record, inputs, units: $0.quantity, gross: $0.grossAmount,
                     costPerUnit: $0.costPerUnit, assigned: true)
          }
        }
      case .contract:
        if let link = record.journalLink {
          shares += (productionJournal[link] ?? []).map { productionShare($0, inputs) }
          shares += (inputs.archive.journal[link] ?? []).map {
            ownShare(record, inputs, units: $0.quantity, gross: $0.grossAmount,
                     costPerUnit: $0.costPerUnit, assigned: true)
          }
        }
      case .manual:
        if let match = manualByID[record.id] { shares.append(logbookShare(match)) }
      }
      result[record.id] = profit(of: record, shares: shares, inputs: inputs)
    }
    return result
  }

  private static func profit(
    of record: TradeSaleRecord,
    shares assignedShares: [Share],
    inputs: TradeSaleProfitInputs
  ) -> TradeSaleProfit {
    let total = record.quantity ?? 0
    let quantityKnown = total > 0
    var shares = assignedShares
    var openUnits: Int64 = 0
    if quantityKnown {
      let assigned = shares.reduce(Int64(0)) { $0 + $1.units }
      openUnits = max(0, total - assigned)
      if openUnits > 0 {
        shares.append(
          ownShare(
            record, inputs, units: openUnits,
            gross: record.grossAmount * Double(openUnits) / Double(total),
            costPerUnit: nil, assigned: false))
      }
    } else {
      // Without a unit count only the whole sale has a net.
      shares = [
        ownShare(
          record, inputs, units: 0, gross: record.grossAmount, costPerUnit: nil,
          assigned: false)
      ]
    }
    func amount(_ pick: (Share) -> Double?) -> TradeSaleAmount {
      var sum = 0.0
      var covered: Int64 = 0
      var known = false
      for share in shares {
        guard let value = pick(share), value.isFinite else { continue }
        sum += value
        covered += share.units
        known = true
      }
      return TradeSaleAmount(
        value: known ? sum : nil, coveredUnits: covered, totalUnits: quantityKnown ? total : 0)
    }
    let taxOrigin: TradeSaleTaxOrigin
    if record.source == .contract {
      taxOrigin = .contractFee
    } else {
      let rates = shares.compactMap { share -> Double?? in
        share.tax == nil ? nil : share.taxRate
      }
      if rates.isEmpty {
        taxOrigin = .paid
      } else {
        let distinct = Set(rates.map { $0 ?? -1 })
        taxOrigin = .rate(distinct.count == 1 ? rates[0] : nil)
      }
    }
    return TradeSaleProfit(
      salesTax: amount(\.tax),
      taxOrigin: taxOrigin,
      brokerFee: record.source == .contract ? nil : amount(\.broker),
      net: amount(\.net),
      cost: amount { share in share.costPerUnit.map { $0 * Double(share.units) } },
      profit: amount { share in
        guard let net = share.net, let unit = share.costPerUnit else { return nil }
        return net - unit * Double(share.units)
      },
      quantityKnown: quantityKnown,
      openUnits: openUnits,
      unknownCostUnits: shares.filter { $0.assigned && $0.costPerUnit == nil }
        .reduce(0) { $0 + $1.units },
      unknownNetUnits: shares.filter { $0.costPerUnit != nil && $0.net == nil }
        .reduce(0) { $0 + $1.units })
  }

  private static func logbookShare(_ match: (TradeLogbookEntry, TradeLogbookSale)) -> Share {
    let (entry, sale) = match
    return Share(
      units: sale.quantity,
      tax: entry.salesTax(of: sale),
      taxRate: sale.salesTaxPaid == nil ? .some(entry.salesTaxRate) : nil,
      broker: entry.brokerFee(of: sale),
      net: entry.netRevenue(of: sale),
      costPerUnit: entry.costPerUnit,
      assigned: true)
  }

  private static func productionShare(
    _ sale: ProductionJobSale,
    _ inputs: TradeSaleProfitInputs
  ) -> Share {
    let basis = inputs.production[sale.jobID]
    let tax: Double?
    let taxRate: Double??
    let broker: Double?
    switch sale.source {
    case .market:
      if let paid = sale.salesTaxPaid {
        tax = paid
        taxRate = nil
      } else {
        tax = basis?.salesTaxRate.map { sale.grossAmount * $0 }
        taxRate = .some(basis?.salesTaxRate)
      }
      broker = sale.brokerFee
    case .contract:
      tax = sale.contractFeeUnknown ? nil : (sale.contractFee ?? 0)
      taxRate = nil
      broker = nil
    case .transfer, .manual:
      tax = 0
      taxRate = nil
      broker = 0
    }
    return Share(
      units: sale.quantity,
      tax: tax,
      taxRate: taxRate,
      broker: broker,
      net: sale.netAmount(salesTaxRate: basis?.salesTaxRate),
      costPerUnit: basis?.costPerUnit,
      assigned: true)
  }

  /// A share valued with the sale's own data: its part of the paid tax or
  /// contract fee, otherwise the sale hub's current rates.
  private static func ownShare(
    _ record: TradeSaleRecord,
    _ inputs: TradeSaleProfitInputs,
    units: Int64,
    gross: Double,
    costPerUnit: Double?,
    assigned: Bool
  ) -> Share {
    let total = record.quantity ?? 0
    let fraction = total > 0 && units > 0 ? Double(units) / Double(total) : 1
    if record.source == .contract {
      let fee: Double? =
        switch record.contractFee {
        case .some(.known(let value)): value * fraction
        case .some(.unknown): nil
        case .some(ProductionContractFee.none), nil: 0
        }
      return Share(
        units: units, tax: fee, taxRate: nil, broker: nil,
        net: fee.map { gross - $0 }, costPerUnit: costPerUnit, assigned: assigned)
    }
    let fees: TradeHubFees? =
      if case .hub(let role) = record.place { inputs.hubFees[role] } else { nil }
    let tax: Double?
    let taxRate: Double??
    if let paid = record.salesTaxPaid {
      tax = paid * fraction
      taxRate = nil
    } else {
      tax = fees?.salesTaxRate.map { gross * $0 }
      taxRate = .some(fees?.salesTaxRate)
    }
    let broker: Double? =
      switch record.kind {
      case .directToBuyOrder: 0
      case .listedSellOrder: fees?.brokerFeeRate.map { gross * $0 }
      case nil: nil
      }
    let net: Double? =
      if let tax, let broker { gross - tax - broker } else { nil }
    return Share(
      units: units, tax: tax, taxRate: taxRate, broker: broker, net: net,
      costPerUnit: costPerUnit, assigned: assigned)
  }
}

/// Totals of the sale list for the line above the table.
public struct TradeSaleProfitTotals: Equatable, Sendable {
  public let saleCount: Int
  public let grossAmount: Double
  public let salesTax: TradeSaleAmount
  public let brokerFee: TradeSaleAmount
  public let net: TradeSaleAmount
  public let profit: TradeSaleAmount
  /// Sales whose net profit covers only part of their units.
  public let partialProfitCount: Int
  /// Sales without any net profit.
  public let missingProfitCount: Int

  public init(records: [TradeSaleRecord], profits: [String: TradeSaleProfit]) {
    let values = records.compactMap { profits[$0.id] }
    saleCount = records.count
    grossAmount = records.reduce(0) { $0 + $1.grossAmount }
    salesTax = TradeSaleAmount.sum(values.map(\.salesTax))
    brokerFee = TradeSaleAmount.sum(values.compactMap(\.brokerFee))
    net = TradeSaleAmount.sum(values.map(\.net))
    profit = TradeSaleAmount.sum(values.map(\.profit))
    partialProfitCount = values.filter { $0.profit.isPartial }.count
    missingProfitCount =
      records.count - values.filter { $0.profit.value != nil }.count
  }
}

/// One row of the summary per item above the sale list (owner decision
/// 07.12.2026): the sales of one item type, or the collective row of the
/// contracts without a single item.
public struct TradeSaleItemSummaryRow: Identifiable, Equatable, Sendable {
  /// `item:<typeID>` or `without-single-item`.
  public let id: String
  /// `nil` for the collective row.
  public let typeID: Int64?
  public let saleCount: Int
  /// Sold units; `nil` for the collective row.
  public let quantity: Int64?
  public let grossAmount: Double
  public let salesTax: TradeSaleAmount
  /// `nil` when every sale of the row is a contract.
  public let brokerFee: TradeSaleAmount?
  public let net: TradeSaleAmount
  public let cost: TradeSaleAmount
  public let profit: TradeSaleAmount

  public static let withoutSingleItemID = "without-single-item"

  public var isWithoutSingleItem: Bool { typeID == nil }

  /// Net profit per covered unit.
  public var profitPerUnit: Double? {
    guard let value = profit.value, profit.coveredUnits > 0 else { return nil }
    return value / Double(profit.coveredUnits)
  }

  /// Rows per item type plus, when present, the collective row of the
  /// contracts without a single item; unordered.
  public static func rows(
    records: [TradeSaleRecord],
    profits: [String: TradeSaleProfit]
  ) -> [TradeSaleItemSummaryRow] {
    var groups: [Int64?: [TradeSaleRecord]] = [:]
    for record in records { groups[record.content.typeID, default: []].append(record) }
    return groups.map { typeID, records in
      let values = records.compactMap { profits[$0.id] }
      let marketValues = values.filter { $0.brokerFee != nil }
      // A contract has no separate broker fee: its units count as covered.
      let contractUnits = values.filter { $0.brokerFee == nil }
        .reduce(Int64(0)) { $0 + $1.net.totalUnits }
      var broker: TradeSaleAmount?
      if !marketValues.isEmpty {
        let sum = TradeSaleAmount.sum(marketValues.compactMap(\.brokerFee))
        broker = TradeSaleAmount(
          value: sum.value, coveredUnits: sum.coveredUnits + contractUnits,
          totalUnits: sum.totalUnits + contractUnits)
      }
      return TradeSaleItemSummaryRow(
        id: typeID.map { "item:\($0)" } ?? withoutSingleItemID,
        typeID: typeID,
        saleCount: records.count,
        quantity: typeID == nil ? nil : records.reduce(Int64(0)) { $0 + ($1.quantity ?? 0) },
        grossAmount: records.reduce(0) { $0 + $1.grossAmount },
        salesTax: TradeSaleAmount.sum(values.map(\.salesTax)),
        brokerFee: broker,
        net: TradeSaleAmount.sum(values.map(\.net)),
        cost: TradeSaleAmount.sum(values.map(\.cost)),
        profit: TradeSaleAmount.sum(values.map(\.profit)))
    }
  }
}

public enum TradeSaleItemSortColumn: String, CaseIterable, Hashable, Sendable {
  case item
  case saleCount
  case quantity
  case grossAmount
  case salesTax
  case brokerFee
  case net
  case cost
  case profit
  case profitPerUnit
}

/// Typed sorting of the summary per item: names textually, numbers
/// numerically; unknown values follow known ones ascending and precede them
/// descending; the type ID is the final tie-breaker. The collective row of
/// the contracts without a single item always stays last.
public enum TradeSaleItemSorter {
  public static func sorted(
    _ rows: [TradeSaleItemSummaryRow],
    by column: TradeSaleItemSortColumn,
    ascending: Bool,
    itemNames: [Int64: String] = [:]
  ) -> [TradeSaleItemSummaryRow] {
    rows.sorted { lhs, rhs in
      if lhs.isWithoutSingleItem != rhs.isWithoutSingleItem { return rhs.isWithoutSingleItem }
      if column == .item {
        let left = lhs.typeID.flatMap { itemNames[$0] }
        let right = rhs.typeID.flatMap { itemNames[$0] }
        switch (left, right) {
        case (let left?, let right?):
          let order = left.localizedCaseInsensitiveCompare(right)
          if order != .orderedSame {
            return ascending ? order == .orderedAscending : order == .orderedDescending
          }
        case (.some, nil):
          return ascending
        case (nil, .some):
          return !ascending
        case (nil, nil):
          break
        }
      } else {
        switch (value(lhs, column), value(rhs, column)) {
        case (let left?, let right?):
          if left != right { return ascending ? left < right : left > right }
        case (.some, nil):
          return ascending
        case (nil, .some):
          return !ascending
        case (nil, nil):
          break
        }
      }
      return (lhs.typeID ?? .max) < (rhs.typeID ?? .max)
    }
  }

  private static func value(
    _ row: TradeSaleItemSummaryRow,
    _ column: TradeSaleItemSortColumn
  ) -> Double? {
    switch column {
    case .item: nil
    case .saleCount: Double(row.saleCount)
    case .quantity: row.quantity.map(Double.init)
    case .grossAmount: row.grossAmount
    case .salesTax: row.salesTax.value
    case .brokerFee: row.brokerFee?.value
    case .net: row.net.value
    case .cost: row.cost.value
    case .profit: row.profit.value
    case .profitPerUnit: row.profitPerUnit
    }
  }
}

public enum TradeSaleSortColumn: String, CaseIterable, Hashable, Sendable {
  case soldAt
  case character
  case item
  case source
  case quantity
  case unitPrice
  case grossAmount
  case place
  case kind
  /// Sales tax (contracts: contract fee) of the net profit.
  case fee
  case brokerFee
  case net
  case cost
  case profit
  case profitPerUnit
  case assignment
}

/// Typed sorting of the sale list: names textually, numbers numerically,
/// dates chronologically, source, place, order type and assignment by their
/// documented rank. Unknown values follow known ones ascending and precede
/// them descending; the record ID is the final tie-breaker.
public enum TradeSaleSorter {
  public static func sorted(
    _ records: [TradeSaleRecord],
    by column: TradeSaleSortColumn,
    ascending: Bool,
    characterNames: [Int64: String] = [:],
    itemNames: [Int64: String] = [:],
    assignments: [String: TradeSaleAssignment] = [:],
    profits: [String: TradeSaleProfit] = [:]
  ) -> [TradeSaleRecord] {
    records.sorted { lhs, rhs in
      switch column {
      case .character, .item:
        let left = name(lhs, column, characterNames, itemNames)
        let right = name(rhs, column, characterNames, itemNames)
        switch (left, right) {
        case (let left?, let right?):
          let order = left.localizedCaseInsensitiveCompare(right)
          if order != .orderedSame {
            return ascending ? order == .orderedAscending : order == .orderedDescending
          }
        case (.some, nil):
          return ascending
        case (nil, .some):
          return !ascending
        case (nil, nil):
          break
        }
      default:
        let left = value(lhs, column, assignments, profits)
        let right = value(rhs, column, assignments, profits)
        switch (left, right) {
        case (let left?, let right?):
          if left != right { return ascending ? left < right : left > right }
        case (.some, nil):
          return ascending
        case (nil, .some):
          return !ascending
        case (nil, nil):
          break
        }
      }
      return lhs.id < rhs.id
    }
  }

  private static func name(
    _ record: TradeSaleRecord,
    _ column: TradeSaleSortColumn,
    _ characterNames: [Int64: String],
    _ itemNames: [Int64: String]
  ) -> String? {
    switch column {
    case .character: record.characterID.flatMap { characterNames[$0] }
    case .item: record.content.typeID.flatMap { itemNames[$0] }
    default: nil
    }
  }

  private static func value(
    _ record: TradeSaleRecord,
    _ column: TradeSaleSortColumn,
    _ assignments: [String: TradeSaleAssignment],
    _ profits: [String: TradeSaleProfit]
  ) -> Double? {
    let profit = profits[record.id]
    return switch column {
    case .character, .item: nil
    case .soldAt: record.soldAt.timeIntervalSince1970
    case .source: Double(record.source.sortRank)
    case .quantity: record.quantity.map(Double.init)
    case .unitPrice: record.unitPrice
    case .grossAmount: record.grossAmount
    case .place: record.place.sortRank.map(Double.init)
    case .kind: record.kind.flatMap { TradeSaleKind.allCases.firstIndex(of: $0) }.map(Double.init)
    case .fee: profit.map { $0.salesTax.value } ?? record.feeAmount
    case .brokerFee: profit?.brokerFee?.value
    case .net: profit?.net.value
    case .cost: profit?.cost.value
    case .profit: profit?.profit.value
    case .profitPerUnit: profit?.profitPerUnit
    case .assignment: assignments[record.id].map { Double($0.state.sortRank) }
    }
  }
}
