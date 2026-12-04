import Foundation

// Production side of the shared first-in-first-out matching with the trade
// logbook (PRODUKTIONSUEBERSICHT_ESI_PLAN C5, P3). `TradeWalletReconciler`
// runs the market pass for logbook and production together; this file holds
// the production inputs, the contract pass (alliance rows only), the list of
// unassigned sales and the manual assignment. Everything here is pure.

/// A production row as the shared FIFO needs it.
public struct ProductionSaleInflow: Equatable, Sendable {
  public let jobID: Int64
  public let typeID: Int64
  public let startedAt: Date
  /// Delivery of the job; `nil` while it runs, pauses or waits for delivery:
  /// there is nothing to sell yet.
  public let availableAt: Date?
  /// Produced units; `nil` = unknown, the row takes no sale.
  public let units: Int64?
  /// Effective usage (stored usage, otherwise the suggestion).
  public let usage: ProductionJobUsage
  /// No stored usage and the suggestion "not set": an open sell order may
  /// set "sale at its hub" (SELL_ORDER_ZUORDNUNG_PLAN C2).
  public let acceptsOrderUsage: Bool

  public init(
    jobID: Int64,
    typeID: Int64,
    startedAt: Date,
    availableAt: Date?,
    units: Int64?,
    usage: ProductionJobUsage,
    acceptsOrderUsage: Bool = false
  ) {
    self.jobID = jobID
    self.typeID = typeID
    self.startedAt = startedAt
    self.availableAt = availableAt
    self.units = units
    self.usage = usage
    self.acceptsOrderUsage = acceptsOrderUsage
  }

  /// A delivered row is available from its completion on.
  public init(row: ProductionJobOverviewRow) {
    self.init(
      jobID: row.jobID,
      typeID: row.typeID,
      startedAt: row.startDate,
      availableAt: row.status.isDelivered ? row.date : nil,
      units: row.units,
      usage: row.usage.usage,
      acceptsOrderUsage: row.usage.acceptsOrderUsage
    )
  }
}

/// A contract of one character.
public struct ProductionContractKey: Hashable, Sendable {
  public let characterID: Int64
  public let contractID: Int64

  public init(characterID: Int64, contractID: Int64) {
    self.characterID = characterID
    self.contractID = contractID
  }
}

/// Fee of a contract from the journal of its seller (plan C4, decision 7).
public enum ProductionContractFee: Equatable, Sendable {
  /// No broker fee or contract sales tax is booked for the contract.
  case none
  /// Broker fee plus contract sales tax (positive ISK).
  case known(Double)
  /// A combined deposit and sales tax booking hides the fee (owner decision
  /// 04.12.2026).
  case unknown

  /// Share of `part` units out of `total`.
  func share(_ part: Int64, of total: Int64) -> (amount: Double?, unknown: Bool) {
    switch self {
    case .none:
      return (nil, false)
    case .unknown:
      return (nil, true)
    case .known(let fee):
      guard total > 0, part > 0 else { return (nil, true) }
      let amount = fee * Double(part) / Double(total)
      return amount.isFinite ? (amount, false) : (nil, true)
    }
  }
}

/// Production inputs of one matching run.
public struct ProductionSaleReconciliationInput: Sendable {
  /// `false` while the job history cannot be read: the sale pass waits, so
  /// no sale lands at the logbook for good by mistake (plan C5).
  public var isAvailable: Bool
  /// Production overview start (job start); sales before it are never
  /// assigned to production.
  public var startDate: Date
  public var inflows: [ProductionSaleInflow]
  /// Stored assignments; they never change.
  public var storedSales: [ProductionJobSale]
  /// Bookings „Lösen“ or „Keine Produktion“ excluded from the whole shared
  /// FIFO (owner decision 04.12.2026); only a manual assignment takes them.
  public var exclusions: Set<ProductionSaleReference>
  /// Units of contract and transfer bookings the planner archive receipts
  /// use (`ProductionSaleDetector.walletJournalSaleQuantities`).
  public var archiveJournalQuantities: [TradeWalletJournalLink: Int64]
  public var contractItems: [TradeWalletContractItem]
  /// Own characters by ID with their names; their transfers are no sales.
  public var ownCharacters: [Int64: String]
  /// Open own sell orders of all characters (SELL_ORDER_ZUORDNUNG_PLAN C2):
  /// rows without a stored usage that take units of one become sales at its
  /// hub before the sale pass.
  public var openSellOrders: [OpenSellOrder]

  public init(
    isAvailable: Bool = true,
    startDate: Date,
    inflows: [ProductionSaleInflow] = [],
    storedSales: [ProductionJobSale] = [],
    exclusions: Set<ProductionSaleReference> = [],
    archiveJournalQuantities: [TradeWalletJournalLink: Int64] = [:],
    contractItems: [TradeWalletContractItem] = [],
    ownCharacters: [Int64: String] = [:],
    openSellOrders: [OpenSellOrder] = []
  ) {
    self.isAvailable = isAvailable
    self.startDate = startDate
    self.inflows = inflows
    self.storedSales = storedSales
    self.exclusions = exclusions
    self.archiveJournalQuantities = archiveJournalQuantities
    self.contractItems = contractItems
    self.ownCharacters = ownCharacters
    self.openSellOrders = openSellOrders
  }

  /// No production overview: the logbook matching works exactly as before.
  public static let none = Self(startDate: .distantFuture)
  /// The job history is not readable: purchases only, the sale pass waits.
  public static let unavailable = Self(isAvailable: false, startDate: .distantFuture)
}

/// A wallet sale with units (or an amount) no production row took
/// („Nicht zugeordnete Verkäufe“).
public struct ProductionUnassignedSale: Identifiable, Equatable, Sendable {
  public var id: String {
    "\(reference.source.rawValue):\(reference.characterID):\(reference.referenceID)"
  }
  public let reference: ProductionSaleReference
  public let date: Date
  public let contractID: Int64?
  /// Sold type; `nil` while `issue` is set.
  public let typeID: Int64?
  /// Units of the whole booking: market quantity or the included units of a
  /// contract; `nil` when unknown.
  public let totalQuantity: Int64?
  /// Units nobody took yet; `nil` for bookings without item units.
  public let remainingQuantity: Int64?
  /// Price per unit of a market sale.
  public let unitPrice: Double?
  /// Booked amount of a contract or transfer.
  public let totalAmount: Double?
  /// Hub roles of a market sale's location.
  public let hubRoles: [OpportunityHubRole]
  public let kind: TradeSaleKind?
  public let kindSource: TradeValueSource?
  /// Paid sales tax of the whole market transaction from the journal.
  public let salesTaxPaid: Double?
  public let contractFee: ProductionContractFee
  public let issue: ProductionSaleItemIssue?
  /// `false` when neither party ID nor booking text names a transfer's
  /// sender.
  public let senderKnown: Bool
  /// Excluded from the automatic assignment; still assignable by hand.
  public let isExcluded: Bool

  public init(
    reference: ProductionSaleReference,
    date: Date,
    contractID: Int64? = nil,
    typeID: Int64?,
    totalQuantity: Int64?,
    remainingQuantity: Int64?,
    unitPrice: Double? = nil,
    totalAmount: Double? = nil,
    hubRoles: [OpportunityHubRole] = [],
    kind: TradeSaleKind? = nil,
    kindSource: TradeValueSource? = nil,
    salesTaxPaid: Double? = nil,
    contractFee: ProductionContractFee = .none,
    issue: ProductionSaleItemIssue? = nil,
    senderKnown: Bool = true,
    isExcluded: Bool = false
  ) {
    self.reference = reference
    self.date = date
    self.contractID = contractID
    self.typeID = typeID
    self.totalQuantity = totalQuantity
    self.remainingQuantity = remainingQuantity
    self.unitPrice = unitPrice
    self.totalAmount = totalAmount
    self.hubRoles = hubRoles
    self.kind = kind
    self.kindSource = kindSource
    self.salesTaxPaid = salesTaxPaid
    self.contractFee = contractFee
    self.issue = issue
    self.senderKnown = senderKnown
    self.isExcluded = isExcluded
  }
}

public enum ProductionSaleReconciliation {
  /// Fees per contract from the seller's journal: negative
  /// `contract_brokers_fee` and `contract_sales_tax` bookings with the exact
  /// contract ID (ESI ref types 72 and 73 carry the contract ID). A
  /// `contract_deposit_sales_tax` booking (75) or a fee booking without a
  /// usable amount makes the fee unknown; deposits and refunds are no fee.
  public static func contractFees(
    _ journal: [TradeWalletJournalEntry]
  ) -> [ProductionContractKey: ProductionContractFee] {
    var known: [ProductionContractKey: Double] = [:]
    var unknown = Set<ProductionContractKey>()
    for entry in journal where entry.contextIDType == "contract_id" {
      guard let contractID = entry.contextID else { continue }
      let key = ProductionContractKey(characterID: entry.characterID, contractID: contractID)
      switch entry.refType {
      case "contract_brokers_fee", "contract_sales_tax":
        guard let amount = entry.amount, amount.isFinite else {
          unknown.insert(key)
          continue
        }
        if amount < 0 { known[key, default: 0] += -amount }
      case "contract_deposit_sales_tax":
        unknown.insert(key)
      default:
        continue
      }
    }
    var result: [ProductionContractKey: ProductionContractFee] = [:]
    for (key, fee) in known { result[key] = .known(fee) }
    for key in unknown { result[key] = .unknown }
    return result
  }

  /// Units each row still has for sales: known units minus every stored
  /// assignment.
  static func openUnits(_ input: ProductionSaleReconciliationInput) -> [Int64: Int64] {
    openUnits(inflows: input.inflows, storedSales: input.storedSales)
  }

  /// Units each row still has for sales: known units minus the stored
  /// assignments; rows with unknown units are missing.
  public static func openUnits(
    inflows: [ProductionSaleInflow], storedSales: [ProductionJobSale]
  ) -> [Int64: Int64] {
    var sold: [Int64: Int64] = [:]
    for sale in storedSales { sold[sale.jobID, default: 0] += sale.quantity }
    var result: [Int64: Int64] = [:]
    for inflow in inflows {
      guard let units = inflow.units, units > 0 else { continue }
      result[inflow.jobID] = max(0, units - sold[inflow.jobID, default: 0])
    }
    return result
  }

  /// A delivered row from the start date on that is open for a sale of the
  /// type at the date with the given usage.
  static func isOpen(
    _ inflow: ProductionSaleInflow,
    typeID: Int64,
    at date: Date,
    startDate: Date,
    openUnits: [Int64: Int64]
  ) -> Bool {
    guard inflow.typeID == typeID,
      inflow.startedAt >= startDate,
      let availableAt = inflow.availableAt, availableAt <= date
    else { return false }
    return openUnits[inflow.jobID, default: 0] > 0
  }

  /// Contracts and transfers after the market pass, oldest booking first:
  /// contracts with exactly one item type go first-in-first-out to delivered
  /// rows with usage „Verkauf an Allianz“; contracts with several types or
  /// without stored items and transfers of other characters are only listed.
  static func journalPass(
    journal: [TradeWalletJournalEntry],
    input: ProductionSaleReconciliationInput,
    openUnits: inout [Int64: Int64],
    productionTypeIDs: Set<Int64>
  ) -> (sales: [ProductionJobSale], unassigned: [ProductionUnassignedSale]) {
    let itemsByContract = Dictionary(grouping: input.contractItems) {
      ProductionContractKey(characterID: $0.characterID, contractID: $0.contractID)
    }
    let fees = contractFees(journal)
    var used: [ProductionSaleReference: Int64] = [:]
    for sale in input.storedSales {
      if let reference = sale.reference { used[reference, default: 0] += sale.quantity }
    }
    let ownNames = Set(input.ownCharacters.values)
    let allianceRows = input.inflows
      .filter { $0.usage == .sale(.alliance) }
      .sorted {
        let left = $0.availableAt ?? .distantFuture
        let right = $1.availableAt ?? .distantFuture
        return left != right ? left < right : $0.jobID < $1.jobID
      }
    let ordered = journal.sorted {
      if $0.date != $1.date { return $0.date < $1.date }
      if $0.characterID != $1.characterID { return $0.characterID < $1.characterID }
      return $0.journalID < $1.journalID
    }
    var sales: [ProductionJobSale] = []
    var unassigned: [ProductionUnassignedSale] = []

    for entry in ordered {
      guard entry.date >= input.startDate,
        let amount = entry.amount, amount.isFinite, amount > 0
      else { continue }
      let link = TradeWalletJournalLink(characterID: entry.characterID, journalID: entry.journalID)
      let archived = input.archiveJournalQuantities[link, default: 0]
      switch entry.refType {
      case "contract_price":
        let reference = ProductionSaleReference(
          source: .contract, characterID: entry.characterID, referenceID: entry.journalID)
        let taken = used[reference, default: 0] + archived
        let excluded = input.exclusions.contains(reference)
        let contractID = entry.contextIDType == "contract_id" ? entry.contextID : nil
        let key = contractID.map {
          ProductionContractKey(characterID: entry.characterID, contractID: $0)
        }
        let fee = key.flatMap { fees[$0] } ?? .none
        let content = ProductionSaleDetector.contractContent(
          key.flatMap { itemsByContract[$0] } ?? [])
        switch content {
        case .single(let typeID, let quantity):
          var remaining = quantity - taken
          guard remaining > 0 else { continue }
          if !excluded {
            for row in allianceRows where remaining > 0 {
              guard
                isOpen(
                  row, typeID: typeID, at: entry.date, startDate: input.startDate,
                  openUnits: openUnits)
              else { continue }
              let take = min(remaining, openUnits[row.jobID, default: 0])
              let gross = amount * Double(take) / Double(quantity)
              guard take > 0, gross.isFinite else { continue }
              let share = fee.share(take, of: quantity)
              sales.append(
                ProductionJobSale(
                  jobID: row.jobID, source: .contract, characterID: entry.characterID,
                  referenceID: entry.journalID, contractID: contractID, soldAt: entry.date,
                  quantity: take, grossAmount: gross, contractFee: share.amount,
                  contractFeeUnknown: share.unknown, assignment: .fifo))
              openUnits[row.jobID, default: 0] -= take
              remaining -= take
            }
          }
          if remaining > 0, productionTypeIDs.contains(typeID) {
            unassigned.append(
              ProductionUnassignedSale(
                reference: reference, date: entry.date, contractID: contractID,
                typeID: typeID, totalQuantity: quantity, remainingQuantity: remaining,
                totalAmount: amount, contractFee: fee, isExcluded: excluded))
          }
        case .several(let includedQuantity):
          // The amount cannot be split by type: one manual assignment takes
          // the whole booking.
          guard taken == 0 else { continue }
          unassigned.append(
            ProductionUnassignedSale(
              reference: reference, date: entry.date, contractID: contractID, typeID: nil,
              totalQuantity: includedQuantity, remainingQuantity: nil, totalAmount: amount,
              contractFee: fee, issue: .contractHasSeveralItems, isExcluded: excluded))
        case .unavailable:
          guard taken == 0 else { continue }
          unassigned.append(
            ProductionUnassignedSale(
              reference: reference, date: entry.date, contractID: contractID, typeID: nil,
              totalQuantity: nil, remainingQuantity: nil, totalAmount: amount,
              contractFee: fee, issue: .contractItemsUnavailable, isExcluded: excluded))
        }
      case "player_donation":
        let reference = ProductionSaleReference(
          source: .transfer, characterID: entry.characterID, referenceID: entry.journalID)
        guard used[reference, default: 0] + archived == 0 else { continue }
        var senderKnown = true
        if let senderID = entry.firstPartyID {
          if input.ownCharacters[senderID] != nil { continue }
        } else if let sender = ProductionSaleDetector.sender(of: entry) {
          if ownNames.contains(sender) { continue }
        } else {
          senderKnown = false
        }
        unassigned.append(
          ProductionUnassignedSale(
            reference: reference, date: entry.date, typeID: nil, totalQuantity: nil,
            remainingQuantity: nil, totalAmount: amount, issue: .transferHasNoItem,
            senderKnown: senderKnown, isExcluded: input.exclusions.contains(reference)))
      default:
        continue
      }
    }
    return (sales, unassigned)
  }
}

/// Manual assignment from „Nicht zugeordnete Verkäufe“ (plan E).
public enum ProductionSaleAssigner {
  /// Assigns a listed sale to a delivered sale row.
  /// - Market sales and single-type contracts take as many units as the
  ///   sale has left, the row has open and `quantity` allows (when given);
  ///   the type must match.
  /// - Bookings without item units (several types, items unavailable,
  ///   transfers) go to one row as a whole with the units the user names,
  ///   at most the row's open units.
  /// - The broker fee of an own sell order is frozen now from the row's hub
  ///   rate (otherwise the sale location's first hub); a sale into a buy
  ///   order pays none.
  /// Returns `nil` when nothing can be assigned.
  public static func assign(
    _ sale: ProductionUnassignedSale,
    to row: ProductionSaleInflow,
    openUnits: Int64,
    quantity: Int64? = nil,
    fees: [OpportunityHubRole: TradeHubFees] = [:]
  ) -> ProductionJobSale? {
    guard row.availableAt != nil, row.usage.isSale, openUnits > 0,
      quantity.map({ $0 > 0 }) ?? true
    else { return nil }
    let reference = sale.reference
    if let typeID = sale.typeID {
      guard row.typeID == typeID, let remaining = sale.remainingQuantity,
        let total = sale.totalQuantity, total > 0
      else { return nil }
      let take = min(remaining, openUnits, quantity ?? .max)
      guard take > 0 else { return nil }
      switch reference.source {
      case .market:
        guard let unitPrice = sale.unitPrice else { return nil }
        let gross = unitPrice * Double(take)
        guard gross.isFinite, gross >= 0 else { return nil }
        let brokerFee: Double?
        if sale.kind == .directToBuyOrder {
          brokerFee = 0
        } else {
          let role: OpportunityHubRole?
          if case .hub(let target) = row.usage.saleTarget {
            role = target
          } else {
            role = sale.hubRoles.first
          }
          brokerFee = role.flatMap { fees[$0]?.brokerFeeRate }.map { gross * $0 }
        }
        return ProductionJobSale(
          jobID: row.jobID, source: .market, characterID: reference.characterID,
          referenceID: reference.referenceID, soldAt: sale.date, quantity: take,
          grossAmount: gross,
          salesTaxPaid: sale.salesTaxPaid.map { $0 * Double(take) / Double(total) },
          brokerFee: brokerFee, kind: sale.kind, kindSource: sale.kindSource,
          assignment: .manual)
      case .contract:
        guard let amount = sale.totalAmount else { return nil }
        let gross = amount * Double(take) / Double(total)
        guard gross.isFinite, gross >= 0 else { return nil }
        let share = sale.contractFee.share(take, of: total)
        return ProductionJobSale(
          jobID: row.jobID, source: .contract, characterID: reference.characterID,
          referenceID: reference.referenceID, contractID: sale.contractID,
          soldAt: sale.date, quantity: take, grossAmount: gross,
          contractFee: share.amount, contractFeeUnknown: share.unknown,
          assignment: .manual)
      case .transfer, .manual:
        return nil
      }
    }
    guard let quantity, quantity <= openUnits, let amount = sale.totalAmount,
      amount.isFinite, amount >= 0
    else { return nil }
    switch reference.source {
    case .contract:
      let share = sale.contractFee.share(1, of: 1)
      return ProductionJobSale(
        jobID: row.jobID, source: .contract, characterID: reference.characterID,
        referenceID: reference.referenceID, contractID: sale.contractID,
        soldAt: sale.date, quantity: quantity, grossAmount: amount,
        contractFee: share.amount, contractFeeUnknown: share.unknown,
        assignment: .manual)
    case .transfer:
      return ProductionJobSale(
        jobID: row.jobID, source: .transfer, characterID: reference.characterID,
        referenceID: reference.referenceID, soldAt: sale.date, quantity: quantity,
        grossAmount: amount, assignment: .manual)
    case .market, .manual:
      return nil
    }
  }
}

extension ProductionSaleInflow {
  /// Inflows of the shared FIFO straight from the job history (P4), without
  /// prices or valuations: every visible job from the start date with its
  /// product, units, delivery and effective usage (manual choice, otherwise
  /// the live suggestion). The same rules as the overview rows.
  public static func inflows(
    records: [IndustryJobHistoryRecord],
    outputTable: ProductionStatisticsOutputTable,
    settings: [Int64: ProductionJobSettings],
    activePlanMaterialTypeIDs: Set<Int64>,
    startDate: Date,
    now: Date
  ) -> [ProductionSaleInflow] {
    let suggested = ProductionJobUsageSuggester.furtherProductionJobIDs(
      records: records,
      outputTable: outputTable,
      activePlanMaterialTypeIDs: activePlanMaterialTypeIDs)
    return ProductionJobOverview.visibleRecords(records, startDate: startDate, now: now)
      .compactMap { record in
        guard let kind = ProductionJobKind(esiActivityID: record.activityID),
          let status = ProductionJobStatus.resolve(record, now: now),
          let typeID = ProductionJobOverview.productTypeID(of: record, kind: kind)
        else { return nil }
        let choice = ProductionJobUsageChoice(
          manual: settings[record.jobID]?.usage,
          origin: settings[record.jobID]?.usageOrigin ?? .manual,
          suggestsFurtherProduction: suggested.contains(record.jobID)
        )
        return ProductionSaleInflow(
          jobID: record.jobID,
          typeID: typeID,
          startedAt: ProductionJobUsageSuggester.startDate(of: record),
          availableAt: status.isDelivered ? ProductionStatistics.completionDate(of: record) : nil,
          units: ProductionJobOverview.units(of: record, kind: kind, outputTable: outputTable),
          usage: choice.usage,
          acceptsOrderUsage: choice.acceptsOrderUsage
        )
      }
  }
}
