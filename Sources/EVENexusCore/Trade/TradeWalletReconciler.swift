import Foundation

/// Inputs of one reconciliation run (HANDEL_PLAN P7).
public struct TradeReconciliationContext: Sendable {
  /// Purchases before this time are never imported.
  public let startDate: Date
  /// Exact station or structure of each configured hub role.
  public let hubLocations: [OpportunityHubRole: Int64]
  public let hubNames: [OpportunityHubRole: String]
  public let fees: [OpportunityHubRole: TradeHubFees]
  /// Materials of active Planner plans; their purchases are not trade.
  public let manufacturingTypeIDs: Set<Int64>
  public let transportBases: [TradeRoute: TradeTransportBasis]
  public let packagedVolumes: [Int64: Double]
  public let typeNames: [Int64: String]
  /// Characters whose own open orders and order history were delivered.
  public let charactersWithOrders: Set<Int64>
  /// Units of wallet sales already assigned to a production as sale
  /// receipt; the logbook does not take them again.
  public let productionSaleQuantities: [TradeWalletLink: Int64]
  public let now: Date

  public init(
    startDate: Date,
    hubLocations: [OpportunityHubRole: Int64],
    hubNames: [OpportunityHubRole: String] = [:],
    fees: [OpportunityHubRole: TradeHubFees],
    manufacturingTypeIDs: Set<Int64>,
    transportBases: [TradeRoute: TradeTransportBasis],
    packagedVolumes: [Int64: Double],
    typeNames: [Int64: String],
    charactersWithOrders: Set<Int64>,
    productionSaleQuantities: [TradeWalletLink: Int64] = [:],
    now: Date = .now
  ) {
    self.productionSaleQuantities = productionSaleQuantities
    self.startDate = startDate
    self.hubLocations = hubLocations
    self.hubNames = hubNames
    self.fees = fees
    self.manufacturingTypeIDs = manufacturingTypeIDs
    self.transportBases = transportBases
    self.packagedVolumes = packagedVolumes
    self.typeNames = typeNames
    self.charactersWithOrders = charactersWithOrders
    self.now = now
  }
}

/// Units of a sale transaction that no open logbook purchase took.
public struct TradeUnassignedSale: Identifiable, Equatable, Sendable {
  public var id: String { "\(link.characterID):\(link.transactionID)" }
  public let link: TradeWalletLink
  public let date: Date
  public let typeID: Int64
  public let remainingQuantity: Int64
  public let totalQuantity: Int64
  public let unitPrice: Double
  public let locationID: Int64?
  /// Hub roles of the sale location; empty outside the configured hubs.
  public let hubRoles: [OpportunityHubRole]
  public let kind: TradeSaleKind
  public let kindSource: TradeValueSource
  /// Paid sales tax of the whole transaction from the journal.
  public let salesTaxPaid: Double?

  public init(
    link: TradeWalletLink,
    date: Date,
    typeID: Int64,
    remainingQuantity: Int64,
    totalQuantity: Int64,
    unitPrice: Double,
    locationID: Int64?,
    hubRoles: [OpportunityHubRole],
    kind: TradeSaleKind,
    kindSource: TradeValueSource,
    salesTaxPaid: Double?
  ) {
    self.link = link
    self.date = date
    self.typeID = typeID
    self.remainingQuantity = remainingQuantity
    self.totalQuantity = totalQuantity
    self.unitPrice = unitPrice
    self.locationID = locationID
    self.hubRoles = hubRoles
    self.kind = kind
    self.kindSource = kindSource
    self.salesTaxPaid = salesTaxPaid
  }
}

public struct TradeReconciliationResult: Equatable, Sendable {
  /// New and changed entries; unchanged entries are not repeated.
  public let changedEntries: [TradeLogbookEntry]
  public let unassignedSales: [TradeUnassignedSale]
  /// Purchases skipped because the catalog could not name their type.
  public let unresolvedTypePurchases: Int
  /// New automatic assignments of the production overview from ESI jobs;
  /// stored ones are not repeated.
  public let productionSales: [ProductionJobSale]
  /// Sales with units (or an amount) no production row took.
  public let unassignedProductionSales: [ProductionUnassignedSale]
  /// The job history was not readable: purchases were imported, the sale
  /// pass waits.
  public let salesPassSkipped: Bool
  /// Rows without a stored usage that took units of an open sell order,
  /// with its hub (SELL_ORDER_ZUORDNUNG_PLAN C2); the store writes "sale at
  /// this hub" for them with the origin "from order".
  public let orderUsages: [Int64: OpportunityHubRole]

  public init(
    changedEntries: [TradeLogbookEntry],
    unassignedSales: [TradeUnassignedSale],
    unresolvedTypePurchases: Int,
    productionSales: [ProductionJobSale] = [],
    unassignedProductionSales: [ProductionUnassignedSale] = [],
    salesPassSkipped: Bool = false,
    orderUsages: [Int64: OpportunityHubRole] = [:]
  ) {
    self.changedEntries = changedEntries
    self.unassignedSales = unassignedSales
    self.unresolvedTypePurchases = unresolvedTypePurchases
    self.productionSales = productionSales
    self.unassignedProductionSales = unassignedProductionSales
    self.salesPassSkipped = salesPassSkipped
    self.orderUsages = orderUsages
  }
}

/// A purchase or production row that may take units of a sale or of an open
/// sell order. Wallet matching and the order allocation share this order
/// (PRODUKTIONSUEBERSICHT_ESI_PLAN C5, SELL_ORDER_ZUORDNUNG_PLAN C1).
enum TradeInflowCandidate {
  case logbook(id: UUID, date: Date)
  case production(jobID: Int64, date: Date, role: OpportunityHubRole)

  /// Inflow date, then logbook before production, then ID (plan C5).
  static func precedes(_ left: Self, _ right: Self) -> Bool {
    switch (left, right) {
    case (.logbook(let leftID, let leftDate), .logbook(let rightID, let rightDate)):
      return leftDate != rightDate
        ? leftDate < rightDate : leftID.uuidString < rightID.uuidString
    case (.production(let leftJob, let leftDate, _), .production(let rightJob, let rightDate, _)):
      return leftDate != rightDate ? leftDate < rightDate : leftJob < rightJob
    case (.logbook(_, let leftDate), .production(_, let rightDate, _)):
      return leftDate <= rightDate
    case (.production(_, let leftDate, _), .logbook(_, let rightDate)):
      return leftDate < rightDate
    }
  }
}

/// Journal tax for stored sale assignments that still lack it, by sale ID.
public struct TradeSalesTaxBackfill: Equatable, Sendable {
  /// `TradeLogbookSale.id` → paid tax of its units.
  public var logbookSales: [UUID: Double] = [:]
  /// `ProductionJobSale.id` → paid tax of its units.
  public var productionSales: [UUID: Double] = [:]

  public init(logbookSales: [UUID: Double] = [:], productionSales: [UUID: Double] = [:]) {
    self.logbookSales = logbookSales
    self.productionSales = productionSales
  }

  public var isEmpty: Bool { logbookSales.isEmpty && productionSales.isEmpty }
}

/// Pure wallet-to-logbook reconciliation (HANDEL_PLAN P7, U6–U8):
/// - every purchase in a configured hub from the start date becomes one
///   entry, keyed by character and transaction so a rerun adds nothing;
/// - target hub: Main → Home, Home → Coalition and Coalition → Home when the
///   other hub is a separate place, otherwise the purchase hub (owner
///   decision 22.10.2026, no station trading);
/// - purchases of active-plan materials become "manufacturing, ignored";
/// - transport is estimated for the quantity and marked as estimated;
/// - sales are assigned first-in-first-out per item and target hub; the
///   rest of a sale of a logged item stays unassigned;
/// - paid sales tax comes from the journal (`transaction_tax`), the broker
///   fee is calculated from the frozen rate;
/// - units of a sale assigned to a production as sale receipt are neither
///   assigned to a purchase nor reported as unassigned;
/// - an own order is detected from the character's orders; without order
///   data a purchase counts as instant and a sale as own sell order
///   ("assumed").
///
/// Shared FIFO with the production overview from ESI jobs
/// (PRODUKTIONSUEBERSICHT_ESI_PLAN C5): the purchase pass is unchanged; the
/// sale pass offers each market sale to open logbook entries (from the
/// logbook import start) and open delivered production rows (from the
/// production start, usage „Verkauf in“ the sale's hub) together, ordered by
/// inflow date, then logbook before production, then ID. Excluded bookings
/// take part in no automatic assignment. Contracts and transfers follow in
/// `ProductionSaleReconciliation`. Without production input the result is
/// exactly the logbook matching as before.
public enum TradeWalletReconciler {
  public static func reconcile(
    entries: [TradeLogbookEntry],
    transactions: [TradeWalletTransaction],
    journal: [TradeWalletJournalEntry],
    orders: [TradeWalletOrder],
    context: TradeReconciliationContext,
    production: ProductionSaleReconciliationInput = .none
  ) -> TradeReconciliationResult {
    var working = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
    var changed = Set<UUID>()
    var order: [UUID] = entries.map(\.id)
    let linkedPurchases = Set(entries.compactMap(\.walletLink))
    let rolesByLocation = Self.rolesByLocation(context.hubLocations)
    let taxByTransaction = Self.paidTax(journal)
    let ordersByKey = Self.ordersByKey(orders)
    func isSeparate(_ role: OpportunityHubRole, from other: OpportunityHubRole) -> Bool {
      context.hubLocations[role] != nil
        && context.hubLocations[role] != context.hubLocations[other]
    }
    let sorted = transactions.sorted {
      if $0.date != $1.date { return $0.date < $1.date }
      if $0.characterID != $1.characterID { return $0.characterID < $1.characterID }
      return $0.transactionID < $1.transactionID
    }
    var unresolved = 0

    for transaction in sorted where transaction.isBuy {
      let link = TradeWalletLink(
        characterID: transaction.characterID,
        transactionID: transaction.transactionID
      )
      guard transaction.date >= context.startDate,
        !linkedPurchases.contains(link),
        let location = transaction.locationID,
        let source = rolesByLocation[location]?.first
      else { continue }
      guard let name = context.typeNames[transaction.typeID] else {
        unresolved += 1
        continue
      }
      let preferredTarget: OpportunityHubRole =
        switch source {
        case .main, .coalition: .home
        case .home: .coalition
        }
      let target =
        isSeparate(preferredTarget, from: source) ? preferredTarget : source
      let detection = ownOrder(transaction, ordersByKey, context.charactersWithOrders)
      let buySide: TradeQuoteSide = detection.isOwnOrder ? .maxBuy : .minSell
      let brokerRate =
        buySide == .maxBuy ? context.fees[source]?.brokerFeeRate : nil
      let unitCost: Double? =
        buySide == .maxBuy
        ? brokerRate.map { transaction.unitPrice * (1 + $0) }
        : transaction.unitPrice
      let transport: Double?
      let estimated: Bool
      if source == target {
        transport = 0
        estimated = false
      } else {
        transport = context.transportBases[
          TradeRoute(source: source, target: target)
        ].flatMap { basis in
          TradeCalculator.transportQuote(
            typeID: transaction.typeID,
            name: name,
            quantity: transaction.quantity,
            packagedVolumePerUnit: context.packagedVolumes[transaction.typeID],
            unitCollateral: unitCost,
            transport: basis
          ).total
        }
        estimated = true
      }
      let targetFees = context.fees[target]
      let entry = TradeLogbookEntry(
        createdAt: context.now,
        updatedAt: context.now,
        purchasedAt: transaction.date,
        typeID: transaction.typeID,
        typeName: name,
        quantity: transaction.quantity,
        buyUnitPrice: transaction.unitPrice,
        buySide: buySide,
        buyBrokerFeeRate: brokerRate,
        sourceRole: source,
        sourceLocationName: context.hubNames[source],
        targetRole: target,
        targetLocationName: context.hubNames[target],
        plannedSellUnitPrice: nil,
        transportCostTotal: transport,
        salesTaxRate: targetFees?.salesTaxRate,
        sellBrokerFeeRate: targetFees?.brokerFeeRate,
        status: context.manufacturingTypeIDs.contains(transaction.typeID)
          ? .manufacturingIgnored : .bought,
        walletLink: link,
        buySideSource: detection.source,
        transportEstimated: estimated
      )
      working[entry.id] = entry
      order.append(entry.id)
      changed.insert(entry.id)
    }

    guard production.isAvailable else {
      return TradeReconciliationResult(
        changedEntries: order.filter(changed.contains).compactMap { working[$0] },
        unassignedSales: [],
        unresolvedTypePurchases: unresolved,
        salesPassSkipped: true
      )
    }

    // Rows without a stored usage that take units of an open sell order
    // sell at its hub from this run on (SELL_ORDER_ZUORDNUNG_PLAN C2), so
    // the sales of the order land there too.
    var production = production
    var openUnits = ProductionSaleReconciliation.openUnits(production)
    var orderUsages: [Int64: OpportunityHubRole] = [:]
    if !production.openSellOrders.isEmpty {
      orderUsages = OpenSellOrderAllocation.allocate(
        OpenSellOrderAllocationInput(
          orders: production.openSellOrders,
          hubLocations: context.hubLocations,
          logbookEntries: order.compactMap { working[$0] },
          inflows: production.inflows,
          productionOpenUnits: openUnits,
          productionStartDate: production.startDate)
      ).orderUsages
      production.inflows = production.inflows.map { inflow in
        guard let role = orderUsages[inflow.jobID] else { return inflow }
        return ProductionSaleInflow(
          jobID: inflow.jobID, typeID: inflow.typeID, startedAt: inflow.startedAt,
          availableAt: inflow.availableAt, units: inflow.units, usage: .sale(.hub(role)))
      }
    }

    var assignedBySale = context.productionSaleQuantities
    for entry in working.values {
      for sale in entry.sales {
        if let link = sale.walletLink {
          assignedBySale[link, default: 0] += sale.quantity
        }
      }
    }
    for sale in production.storedSales where sale.source == .market {
      if let reference = sale.reference {
        assignedBySale[
          TradeWalletLink(characterID: reference.characterID, transactionID: reference.referenceID),
          default: 0] += sale.quantity
      }
    }
    let loggedTypeIDs = Set(working.values.map(\.typeID))
    let productionTypeIDs = Set(production.inflows.map(\.typeID))
    var unassigned: [TradeUnassignedSale] = []
    var productionSales: [ProductionJobSale] = []
    var unassignedProduction: [ProductionUnassignedSale] = []

    for transaction in sorted where !transaction.isBuy {
      let logbookEligible = transaction.date >= context.startDate
      let productionEligible = transaction.date >= production.startDate
      guard logbookEligible || productionEligible else { continue }
      let link = TradeWalletLink(
        characterID: transaction.characterID,
        transactionID: transaction.transactionID
      )
      var remaining = transaction.quantity - assignedBySale[link, default: 0]
      guard remaining > 0 else { continue }
      let roles = transaction.locationID.flatMap { rolesByLocation[$0] } ?? []
      let detection = ownOrder(transaction, ordersByKey, context.charactersWithOrders)
      let kind: TradeSaleKind =
        detection.isOwnOrder ? .listedSellOrder : .directToBuyOrder
      let tax = taxByTransaction[link]
      let reference = ProductionSaleReference(
        source: .market,
        characterID: transaction.characterID,
        referenceID: transaction.transactionID
      )
      let excluded = production.exclusions.contains(reference)
      var candidates: [TradeInflowCandidate] = []
      if !excluded, logbookEligible {
        candidates += working.values.filter {
          $0.typeID == transaction.typeID
            && roles.contains($0.targetRole)
            && $0.openQuantity > 0
            && $0.purchasedAt <= transaction.date
        }.map { .logbook(id: $0.id, date: $0.purchasedAt) }
      }
      if !excluded, productionEligible {
        for inflow in production.inflows {
          guard case .sale(.hub(let role)) = inflow.usage, roles.contains(role),
            ProductionSaleReconciliation.isOpen(
              inflow, typeID: transaction.typeID, at: transaction.date,
              startDate: production.startDate, openUnits: openUnits),
            let availableAt = inflow.availableAt
          else { continue }
          candidates.append(.production(jobID: inflow.jobID, date: availableAt, role: role))
        }
      }
      candidates.sort(by: TradeInflowCandidate.precedes)
      for candidate in candidates where remaining > 0 {
        switch candidate {
        case .logbook(let id, _):
          guard var entry = working[id] else { continue }
          let take = min(remaining, entry.openQuantity)
          guard take > 0 else { continue }
          entry.sales.append(
            TradeLogbookSale(
              soldAt: transaction.date,
              quantity: take,
              unitPrice: transaction.unitPrice,
              kind: kind,
              kindSource: detection.source,
              salesTaxPaid: tax.map { $0 * Double(take) / Double(transaction.quantity) },
              walletLink: link
            )
          )
          if entry.soldQuantity >= entry.quantity { entry.status = .sold }
          entry.updatedAt = context.now
          working[entry.id] = entry
          changed.insert(entry.id)
          remaining -= take
        case .production(let jobID, _, let role):
          let take = min(remaining, openUnits[jobID, default: 0])
          let gross = transaction.unitPrice * Double(take)
          guard take > 0, gross.isFinite else { continue }
          // The broker fee of an own sell order is frozen now from the
          // target hub's current rate (owner decision 03.12.2026).
          let brokerFee: Double? =
            kind == .listedSellOrder
            ? context.fees[role]?.brokerFeeRate.map { gross * $0 } : 0
          productionSales.append(
            ProductionJobSale(
              jobID: jobID,
              source: .market,
              characterID: transaction.characterID,
              referenceID: transaction.transactionID,
              soldAt: transaction.date,
              quantity: take,
              grossAmount: gross,
              salesTaxPaid: tax.map { $0 * Double(take) / Double(transaction.quantity) },
              brokerFee: brokerFee,
              kind: kind,
              kindSource: detection.source,
              assignment: .fifo
            )
          )
          openUnits[jobID, default: 0] -= take
          remaining -= take
        }
      }
      if remaining > 0, logbookEligible, loggedTypeIDs.contains(transaction.typeID) {
        unassigned.append(
          TradeUnassignedSale(
            link: link,
            date: transaction.date,
            typeID: transaction.typeID,
            remainingQuantity: remaining,
            totalQuantity: transaction.quantity,
            unitPrice: transaction.unitPrice,
            locationID: transaction.locationID,
            hubRoles: roles,
            kind: kind,
            kindSource: detection.source,
            salesTaxPaid: tax
          )
        )
      }
      if remaining > 0, productionEligible, productionTypeIDs.contains(transaction.typeID) {
        unassignedProduction.append(
          ProductionUnassignedSale(
            reference: reference,
            date: transaction.date,
            typeID: transaction.typeID,
            totalQuantity: transaction.quantity,
            remainingQuantity: remaining,
            unitPrice: transaction.unitPrice,
            hubRoles: roles,
            kind: kind,
            kindSource: detection.source,
            salesTaxPaid: tax,
            isExcluded: excluded
          )
        )
      }
    }

    let journalPass = ProductionSaleReconciliation.journalPass(
      journal: journal,
      input: production,
      openUnits: &openUnits,
      productionTypeIDs: productionTypeIDs
    )
    let listed = (unassignedProduction + journalPass.unassigned).sorted {
      $0.date != $1.date ? $0.date < $1.date : $0.id < $1.id
    }

    return TradeReconciliationResult(
      changedEntries: order.filter(changed.contains).compactMap { working[$0] },
      unassignedSales: unassigned,
      unresolvedTypePurchases: unresolved,
      productionSales: productionSales + journalPass.sales,
      unassignedProductionSales: listed,
      orderUsages: orderUsages
    )
  }

  /// Manual assignment of an unassigned sale to one entry; takes as many
  /// units as both still have. `nil` when nothing can be assigned.
  public static func assign(
    _ sale: TradeUnassignedSale,
    to entry: TradeLogbookEntry,
    now: Date = .now
  ) -> TradeLogbookEntry? {
    guard entry.typeID == sale.typeID else { return nil }
    let take = min(sale.remainingQuantity, entry.openQuantity)
    guard take > 0 else { return nil }
    var updated = entry
    updated.sales.append(
      TradeLogbookSale(
        soldAt: sale.date,
        quantity: take,
        unitPrice: sale.unitPrice,
        kind: sale.kind,
        kindSource: sale.kindSource,
        salesTaxPaid: sale.salesTaxPaid.map {
          $0 * Double(take) / Double(sale.totalQuantity)
        },
        walletLink: sale.link
      )
    )
    if updated.soldQuantity >= updated.quantity { updated.status = .sold }
    updated.updatedAt = now
    return updated
  }

  // Shared with `TradeSalesLedger`, so the sale list detects the order type
  // and the paid tax exactly like the matching.
  struct OrderKey: Hashable {
    let characterID: Int64
    let typeID: Int64
    let locationID: Int64
    let isBuy: Bool
  }

  static func ordersByKey(_ orders: [TradeWalletOrder]) -> [OrderKey: [TradeWalletOrder]] {
    Dictionary(grouping: orders) {
      OrderKey(
        characterID: $0.characterID,
        typeID: $0.typeID,
        locationID: $0.locationID,
        isBuy: $0.isBuy
      )
    }
  }

  static func rolesByLocation(
    _ hubs: [OpportunityHubRole: Int64]
  ) -> [Int64: [OpportunityHubRole]] {
    var result: [Int64: [OpportunityHubRole]] = [:]
    for role in OpportunityHubRole.allCases {
      if let location = hubs[role] { result[location, default: []].append(role) }
    }
    return result
  }

  /// Largest time gap between a sale's `market_transaction` booking and the
  /// `transaction_tax` booking paired with it.
  static let taxPairingWindow: TimeInterval = 2

  /// Paid sales tax per sale transaction (positive ISK).
  ///
  /// A `transaction_tax` booking that names its transaction counts directly.
  /// ESI delivers the sales tax without a context, though (seen in all
  /// stored data on 07.12.2026); such a booking is paired with the sale's
  /// `market_transaction` booking, which names the transaction: same
  /// character, booked before the tax at most `taxPairingWindow` earlier,
  /// not paired yet, oldest first, and the tax must be above zero and below
  /// the sale amount. A tax without such a booking stays unknown.
  static func paidTax(
    _ journal: [TradeWalletJournalEntry]
  ) -> [TradeWalletLink: Double] {
    var result: [TradeWalletLink: Double] = [:]
    var pairing: [Int64: [TradeWalletJournalEntry]] = [:]
    for entry in journal {
      switch entry.refType {
      case "transaction_tax":
        if let transactionID = entry.contextID {
          guard entry.contextIDType == "market_transaction_id",
            let amount = entry.amount, amount.isFinite
          else { continue }
          result[
            TradeWalletLink(characterID: entry.characterID, transactionID: transactionID),
            default: 0
          ] += abs(amount)
        } else if entry.contextIDType == nil {
          pairing[entry.characterID, default: []].append(entry)
        }
      case "market_transaction":
        guard entry.contextIDType == "market_transaction_id", entry.contextID != nil,
          let amount = entry.amount, amount.isFinite, amount > 0
        else { continue }
        pairing[entry.characterID, default: []].append(entry)
      default:
        continue
      }
    }
    let taxedByContext = Set(result.keys)
    for (characterID, rows) in pairing {
      var open: [(transactionID: Int64, date: Date, amount: Double)] = []
      for row in rows.sorted(by: { $0.journalID < $1.journalID }) {
        if row.refType == "market_transaction" {
          guard let transactionID = row.contextID, let amount = row.amount else { continue }
          let link = TradeWalletLink(characterID: characterID, transactionID: transactionID)
          if !taxedByContext.contains(link) {
            open.append((transactionID, row.date, amount))
          }
          continue
        }
        open.removeAll { row.date.timeIntervalSince($0.date) > taxPairingWindow }
        guard let amount = row.amount, amount.isFinite, amount != 0 else { continue }
        let tax = abs(amount)
        guard
          let index = open.firstIndex(where: {
            tax < $0.amount && abs(row.date.timeIntervalSince($0.date)) <= taxPairingWindow
          })
        else { continue }
        let sale = open.remove(at: index)
        result[
          TradeWalletLink(characterID: characterID, transactionID: sale.transactionID),
          default: 0
        ] += tax
      }
    }
    return result
  }

  /// Journal tax for stored assignments that still lack it (owner decision
  /// 07.12.2026): logbook sales with a wallet link and production sales from
  /// the market, each with no paid tax yet, get their share of the paid tax
  /// (units ÷ units of the transaction). Values already stored stay.
  public static func missingSalesTax(
    entries: [TradeLogbookEntry],
    productionSales: [ProductionJobSale],
    transactions: [TradeWalletTransaction],
    journal: [TradeWalletJournalEntry]
  ) -> TradeSalesTaxBackfill {
    let tax = paidTax(journal)
    guard !tax.isEmpty else { return TradeSalesTaxBackfill() }
    var quantities: [TradeWalletLink: Int64] = [:]
    for transaction in transactions where !transaction.isBuy && transaction.quantity > 0 {
      quantities[
        TradeWalletLink(
          characterID: transaction.characterID, transactionID: transaction.transactionID)
      ] = transaction.quantity
    }
    func share(_ link: TradeWalletLink, _ units: Int64) -> Double? {
      guard units > 0, let paid = tax[link], let total = quantities[link], total > 0,
        units <= total
      else { return nil }
      let value = paid * Double(units) / Double(total)
      return value.isFinite && value >= 0 ? value : nil
    }
    var backfill = TradeSalesTaxBackfill()
    for entry in entries {
      for sale in entry.sales where sale.salesTaxPaid == nil {
        guard let link = sale.walletLink, let value = share(link, sale.quantity) else { continue }
        backfill.logbookSales[sale.id] = value
      }
    }
    for sale in productionSales where sale.source == .market && sale.salesTaxPaid == nil {
      guard let characterID = sale.characterID, let referenceID = sale.referenceID,
        let value = share(
          TradeWalletLink(characterID: characterID, transactionID: referenceID), sale.quantity)
      else { continue }
      backfill.productionSales[sale.id] = value
    }
    return backfill
  }

  /// An own order of the same character, item, place and side that was
  /// active at the trade time.
  static func ownOrder(
    _ transaction: TradeWalletTransaction,
    _ ordersByKey: [OrderKey: [TradeWalletOrder]],
    _ charactersWithOrders: Set<Int64>
  ) -> (isOwnOrder: Bool, source: TradeValueSource) {
    let assumedOwnOrder = !transaction.isBuy
    guard charactersWithOrders.contains(transaction.characterID),
      let location = transaction.locationID
    else { return (assumedOwnOrder, .assumed) }
    let key = OrderKey(
      characterID: transaction.characterID,
      typeID: transaction.typeID,
      locationID: location,
      isBuy: transaction.isBuy
    )
    let matches = (ordersByKey[key] ?? []).contains { order in
      guard let issued = order.issued else { return true }
      guard issued <= transaction.date else { return false }
      // A duration of 0 is an immediate order, i.e. an instant trade.
      guard let duration = order.duration else { return true }
      guard duration > 0 else { return false }
      let end = issued.addingTimeInterval(Double(duration + 1) * 86_400)
      return transaction.date <= end
    }
    return (matches, .detected)
  }
}
