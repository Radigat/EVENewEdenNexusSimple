import Foundation

// Production overview from ESI industry jobs (owner order and decisions
// 03.12.2026, Documentation/PRODUKTIONSUEBERSICHT_ESI_PLAN.md, sections C1–C4
// and C6). One row per character industry job of the job history:
// manufacturing, reactions, invention and copying in every state except
// cancelled and reverted; no ME/TE research, no corporation jobs. Each job is
// given a usage (sale at a hub or to the alliance, further production,
// consumption, not set). Sales come from the wallet; the material is valued
// at own production costs of the chain. Pure core: no storage, no runtime and
// no UI. Missing data stays explicitly unknown and never becomes 0.

// MARK: - Usage

/// Where a job's product is sold.
public enum ProductionSaleTarget: Hashable, Sendable {
  case hub(OpportunityHubRole)
  /// Hand-over to the alliance (manual price, contract or ISK transfer).
  case alliance
}

/// What a produced item is for (owner decision 03.12.2026).
public enum ProductionJobUsage: Hashable, Sendable {
  case sale(ProductionSaleTarget)
  case furtherProduction
  case consumption
  case unassigned

  /// Documented rank: Main, Home, Coalition, alliance, further production,
  /// consumption, not set.
  public static var allCases: [ProductionJobUsage] {
    OpportunityHubRole.allCases.map { Self.sale(.hub($0)) }
      + [.sale(.alliance), .furtherProduction, .consumption, .unassigned]
  }

  public var sortRank: Int {
    Self.allCases.firstIndex(of: self) ?? Self.allCases.count
  }

  public var isSale: Bool { saleTarget != nil }

  public var saleTarget: ProductionSaleTarget? {
    if case .sale(let target) = self { return target }
    return nil
  }

  /// Stable value for the storage (P2); never a display text.
  public var storageValue: String {
    switch self {
    case .sale(.hub(let role)): "sale.\(role.rawValue)"
    case .sale(.alliance): "sale.alliance"
    case .furtherProduction: "further-production"
    case .consumption: "consumption"
    case .unassigned: "unassigned"
    }
  }

  public init?(storageValue: String) {
    guard let usage = Self.allCases.first(where: { $0.storageValue == storageValue })
    else { return nil }
    self = usage
  }
}

/// Who set a stored usage (SELL_ORDER_ZUORDNUNG_PLAN C2).
public enum ProductionJobUsageOrigin: Hashable, Sendable {
  /// Chosen by hand in the overview.
  case manual
  /// Set by the matching because an open own sell order at a hub offers the
  /// product of a row without a manual choice; changeable like a manual one.
  case sellOrder

  /// Stable value for the storage (`production_job_settings.usage_origin`,
  /// trade logbook schema 7); `nil` = a manual choice, as in every row
  /// stored before.
  public var storageValue: String? {
    switch self {
    case .manual: nil
    case .sellOrder: "sell-order"
    }
  }

  /// `nil` for an unknown stored value.
  public init?(storageValue: String?) {
    switch storageValue {
    case nil: self = .manual
    case "sell-order": self = .sellOrder
    default: return nil
    }
  }
}

/// The usage a row works with: a stored usage wins, otherwise the
/// suggestion. A manual "not set" is a choice of its own (owner decision
/// 03.12.2026); only "restore suggestion" removes it.
public struct ProductionJobUsageChoice: Hashable, Sendable {
  /// Where the effective usage comes from.
  public enum Source: Hashable, Sendable {
    case manual
    /// Stored automatically from an open sell order („aus Order“).
    case sellOrder
    case suggestion
  }

  public let usage: ProductionJobUsage
  public let source: Source
  /// Further production or not set; never a sale.
  public let suggestion: ProductionJobUsage

  /// A manual choice; a usage from a sell order is no manual choice.
  public var isManual: Bool { source == .manual }

  public init(
    manual: ProductionJobUsage?,
    origin: ProductionJobUsageOrigin = .manual,
    suggestsFurtherProduction: Bool
  ) {
    suggestion = suggestsFurtherProduction ? .furtherProduction : .unassigned
    usage = manual ?? suggestion
    switch (manual, origin) {
    case (nil, _): source = .suggestion
    case (.some, .manual): source = .manual
    case (.some, .sellOrder): source = .sellOrder
    }
  }

  /// A row without a stored usage whose suggestion is "not set": an open
  /// sell order may set its usage (owner decision 04.12.2026).
  public var acceptsOrderUsage: Bool {
    source == .suggestion && usage == .unassigned
  }
}

// MARK: - Job kind and status

/// Activities shown as rows, in their display rank.
public enum ProductionJobKind: Int, CaseIterable, Identifiable, Hashable, Sendable {
  case manufacturing = 0
  case reaction = 1
  case invention = 2
  case copying = 3

  public var id: Self { self }

  /// `nil` for ME/TE research and activities the app does not know.
  public init?(esiActivityID: Int) {
    guard let activity = DashboardIndustryActivity(esiActivityID: esiActivityID) else {
      return nil
    }
    switch activity {
    case .manufacturing: self = .manufacturing
    case .reaction: self = .reaction
    case .invention: self = .invention
    case .copying: self = .copying
    case .materialResearch, .timeResearch: return nil
    }
  }

  public var statisticsCategory: ProductionStatisticsCategory {
    switch self {
    case .manufacturing: .manufacturing
    case .reaction: .reaction
    case .invention: .invention
    case .copying: .copying
    }
  }

  public var rank: Int { rawValue }
}

/// Display state of a job in rank order: running, paused, finished (ready
/// for delivery), delivered.
public enum ProductionJobStatus: Int, CaseIterable, Hashable, Sendable {
  case running = 0
  case paused = 1
  case ready = 2
  case delivered = 3

  /// `nil` for cancelled, reverted and unknown states: those jobs are not
  /// shown. An active job past its end date is finished.
  public static func resolve(_ record: IndustryJobHistoryRecord, now: Date) -> Self? {
    switch record.status.lowercased() {
    case "active": record.endDate <= now ? .ready : .running
    case "paused": .paused
    case "ready": .ready
    case "delivered": .delivered
    default: nil
    }
  }

  public var rank: Int { rawValue }
  public var isDelivered: Bool { self == .delivered }
}

// MARK: - Facility

/// A configured structure as far as the facility lookup needs it.
public struct ProductionFacilityStructure: Hashable, Sendable {
  public let structureID: Int64
  public let solarSystemID: Int64
  public let solarSystemName: String

  public init(structureID: Int64, solarSystemID: Int64, solarSystemName: String) {
    self.structureID = structureID
    self.solarSystemID = solarSystemID
    self.solarSystemName = solarSystemName
  }
}

/// A configured trade hub as far as the facility lookup needs it.
public struct ProductionFacilityHub: Hashable, Sendable {
  public let role: OpportunityHubRole
  public let locationID: Int64?
  public let solarSystemID: Int64?
  public let solarSystemName: String?

  public init(
    role: OpportunityHubRole,
    locationID: Int64?,
    solarSystemID: Int64?,
    solarSystemName: String? = nil
  ) {
    self.role = role
    self.locationID = locationID
    self.solarSystemID = solarSystemID
    self.solarSystemName = solarSystemName
  }
}

/// Where a job ran.
public struct ProductionFacilityPlace: Hashable, Sendable {
  public enum Source: Hashable, Sendable {
    /// System stored with the job (job history schema 7).
    case storedSystem
    /// A configured structure whose EVE structure ID is the facility.
    case configuredStructure
    /// The station of a configured trade hub.
    case hubStation
    /// Only the facility name is known: "system not assigned".
    case facilityNameOnly
    case unknown
  }

  public let solarSystemID: Int64?
  public let systemName: String?
  public let facilityName: String?
  /// Hubs at the facility or in its system, in the order Main, Home,
  /// Coalition.
  public let hubRoles: [OpportunityHubRole]
  public let source: Source
  /// The facility is one of the configured production structures.
  public let isConfiguredStructure: Bool

  public static let unknown = Self(
    solarSystemID: nil, systemName: nil, facilityName: nil, hubRoles: [], source: .unknown)

  public init(
    solarSystemID: Int64?,
    systemName: String?,
    facilityName: String?,
    hubRoles: [OpportunityHubRole],
    source: Source,
    isConfiguredStructure: Bool = false
  ) {
    self.solarSystemID = solarSystemID
    self.systemName = systemName
    self.facilityName = facilityName
    self.hubRoles = hubRoles
    self.source = source
    self.isConfiguredStructure = isConfiguredStructure
  }

  public var isSystemKnown: Bool { solarSystemID != nil }

  /// A configured production structure outside every hub system counts as
  /// the production base at the Home Hub, like in the planner (owner
  /// decision 05.12.2026): its products leave from the Home Hub.
  public var countsAsHomeHub: Bool { hubRoles.isEmpty && isConfiguredStructure }

  /// Hubs the outbound transport starts from: the hubs at the place,
  /// otherwise the Home Hub for a configured production structure.
  public var transportOrigins: [OpportunityHubRole] {
    countsAsHomeHub ? [.home] : hubRoles
  }
}

/// Resolves a job facility to its system (owner decision 03.12.2026, plan
/// C1): the system stored with the job, otherwise a configured structure
/// with this structure ID, otherwise a hub station, otherwise only the
/// facility name. Nothing is guessed.
public enum ProductionFacilityResolver {
  public static func resolve(
    facilityID: Int64?,
    storedSolarSystemID: Int64? = nil,
    storedSystemName: String? = nil,
    facilityName: String?,
    structures: [ProductionFacilityStructure],
    hubs: [ProductionFacilityHub]
  ) -> ProductionFacilityPlace {
    let name = facilityName.flatMap { $0.isEmpty ? nil : $0 }
    let isConfiguredStructure =
      facilityID.map { id in structures.contains { $0.structureID == id } } ?? false
    if let storedSolarSystemID {
      let systemName =
        storedSystemName.flatMap { $0.isEmpty ? nil : $0 }
        ?? structures.first { $0.solarSystemID == storedSolarSystemID }?.solarSystemName
        ?? hubs.first {
          $0.solarSystemID == storedSolarSystemID && $0.solarSystemName != nil
        }?.solarSystemName
      return ProductionFacilityPlace(
        solarSystemID: storedSolarSystemID,
        systemName: systemName,
        facilityName: name,
        hubRoles: hubRoles(facilityID: facilityID, solarSystemID: storedSolarSystemID, hubs: hubs),
        source: .storedSystem,
        isConfiguredStructure: isConfiguredStructure)
    }
    if let facilityID,
      let structure = structures.first(where: { $0.structureID == facilityID })
    {
      return ProductionFacilityPlace(
        solarSystemID: structure.solarSystemID,
        systemName: structure.solarSystemName,
        facilityName: name,
        hubRoles: hubRoles(
          facilityID: facilityID, solarSystemID: structure.solarSystemID, hubs: hubs),
        source: .configuredStructure,
        isConfiguredStructure: true)
    }
    if let facilityID,
      let hub = hubs.first(where: { $0.locationID == facilityID }),
      let solarSystemID = hub.solarSystemID
    {
      return ProductionFacilityPlace(
        solarSystemID: solarSystemID,
        systemName: hub.solarSystemName,
        facilityName: name,
        hubRoles: hubRoles(facilityID: facilityID, solarSystemID: solarSystemID, hubs: hubs),
        source: .hubStation,
        isConfiguredStructure: isConfiguredStructure)
    }
    guard name != nil || facilityID != nil else { return .unknown }
    return ProductionFacilityPlace(
      solarSystemID: nil,
      systemName: nil,
      facilityName: name,
      hubRoles: hubRoles(facilityID: facilityID, solarSystemID: nil, hubs: hubs),
      source: name == nil ? .unknown : .facilityNameOnly,
      isConfiguredStructure: isConfiguredStructure)
  }

  private static func hubRoles(
    facilityID: Int64?, solarSystemID: Int64?, hubs: [ProductionFacilityHub]
  ) -> [OpportunityHubRole] {
    OpportunityHubRole.allCases.filter { role in
      hubs.contains { hub in
        guard hub.role == role else { return false }
        if let facilityID, hub.locationID == facilityID { return true }
        if let solarSystemID, hub.solarSystemID == solarSystemID { return true }
        return false
      }
    }
  }
}

// MARK: - Usage suggestion

/// Suggestion "further production" (owner decision 03.12.2026, plan C2): the
/// product of job J is used as material (SDE) or as blueprint by another own
/// job that starts later, or it is a material of an active plan. Cancelled
/// and reverted jobs consume nothing. Computed live, never stored.
public enum ProductionJobUsageSuggester {
  public static func furtherProductionJobIDs(
    records: [IndustryJobHistoryRecord],
    outputTable: ProductionStatisticsOutputTable,
    activePlanMaterialTypeIDs: Set<Int64>
  ) -> Set<Int64> {
    // Latest start of an own job consuming the type, as material or as
    // blueprint.
    var latestConsumerStart: [Int64: Date] = [:]
    func consume(_ typeID: Int64, at start: Date) {
      if let current = latestConsumerStart[typeID], current >= start { return }
      latestConsumerStart[typeID] = start
    }
    for record in records {
      guard !isCancelledOrReverted(record),
        let kind = ProductionJobKind(esiActivityID: record.activityID)
      else { continue }
      let start = startDate(of: record)
      switch kind {
      case .manufacturing, .reaction:
        let materials =
          outputTable.materialsPerRun(
            category: kind.statisticsCategory, blueprintTypeID: record.blueprintTypeID) ?? [:]
        for typeID in materials.keys { consume(typeID, at: start) }
        if kind == .manufacturing { consume(record.blueprintTypeID, at: start) }
      case .invention, .copying:
        consume(record.blueprintTypeID, at: start)
      }
    }
    var result: Set<Int64> = []
    for record in records where !isCancelledOrReverted(record) {
      guard let kind = ProductionJobKind(esiActivityID: record.activityID),
        let product = ProductionJobOverview.productTypeID(of: record, kind: kind)
      else { continue }
      if activePlanMaterialTypeIDs.contains(product) {
        result.insert(record.jobID)
      } else if let consumerStart = latestConsumerStart[product],
        consumerStart > startDate(of: record)
      {
        result.insert(record.jobID)
      }
    }
    return result
  }

  public static func startDate(of record: IndustryJobHistoryRecord) -> Date {
    record.startDate ?? record.endDate
  }

  static func isCancelledOrReverted(_ record: IndustryJobHistoryRecord) -> Bool {
    ["cancelled", "reverted"].contains(record.status.lowercased())
  }
}

// MARK: - Inputs of the row calculation

/// Manual values of one job (stored from P2 on).
public struct ProductionJobSettings: Hashable, Sendable {
  public let jobID: Int64
  /// Stored usage; `nil` = none (the suggestion applies).
  public var usage: ProductionJobUsage?
  /// Who set `usage`; without a usage it has no meaning.
  public var usageOrigin: ProductionJobUsageOrigin
  /// Manual planned sale price per unit; `nil` = best sell at the target.
  public var plannedUnitPrice: Double?
  /// Manual logistics cost of the whole job; `nil` = route estimate.
  public var logisticsCostTotal: Double?
  /// Alliance fee rate; `nil` = the documented 0 % assumption.
  public var allianceFeeRate: Double?

  public init(
    jobID: Int64,
    usage: ProductionJobUsage? = nil,
    usageOrigin: ProductionJobUsageOrigin = .manual,
    plannedUnitPrice: Double? = nil,
    logisticsCostTotal: Double? = nil,
    allianceFeeRate: Double? = nil
  ) {
    self.jobID = jobID
    self.usage = usage
    self.usageOrigin = usageOrigin
    self.plannedUnitPrice = plannedUnitPrice
    self.logisticsCostTotal = logisticsCostTotal
    self.allianceFeeRate = allianceFeeRate
  }
}

/// Where an assigned sale comes from.
public enum ProductionJobSaleSource: String, CaseIterable, Hashable, Sendable {
  /// Market sale from the wallet transactions.
  case market
  /// Accepted contract with exactly one item type.
  case contract
  /// ISK transfer assigned by hand.
  case transfer
  /// Sale entered by hand.
  case manual
}

/// A wallet booking a production sale refers to: transaction ID for a
/// market sale, journal ID for a contract or an ISK transfer. „Lösen“ and
/// „Keine Produktion“ exclude it from the automatic assignment.
public struct ProductionSaleReference: Hashable, Sendable {
  public let source: ProductionJobSaleSource
  public let characterID: Int64
  public let referenceID: Int64

  public init(source: ProductionJobSaleSource, characterID: Int64, referenceID: Int64) {
    self.source = source
    self.characterID = characterID
    self.referenceID = referenceID
  }
}

/// How an assignment came about.
public enum ProductionJobSaleAssignment: String, Hashable, Sendable {
  case fifo
  case manual
}

/// A wallet sale (or a part of one) assigned to a job. Stored assignments
/// never change (owner decision 03.12.2026).
public struct ProductionJobSale: Identifiable, Hashable, Sendable {
  public let id: UUID
  public let jobID: Int64
  public let source: ProductionJobSaleSource
  public let characterID: Int64?
  /// Transaction ID (market) or journal ID (contract, transfer).
  public let referenceID: Int64?
  public let contractID: Int64?
  public let soldAt: Date
  public let quantity: Int64
  /// Gross amount of the assigned units, before taxes and fees.
  public let grossAmount: Double
  /// Sales tax share from the wallet journal; `nil` = the target hub's rate.
  public let salesTaxPaid: Double?
  /// Broker fee frozen at assignment (0 for a sale into a buy order); `nil`
  /// = unknown.
  public let brokerFee: Double?
  /// Contract fee attributable to the contract (share of broker fee and
  /// contract sales tax); `nil` = none attributable.
  public let contractFee: Double?
  /// The contract has a combined deposit and sales tax booking
  /// (`contract_deposit_sales_tax`), so its fee is unknown and the net
  /// proceeds stay unavailable (owner decision 04.12.2026).
  public let contractFeeUnknown: Bool
  /// Order type of a market sale (own sell order or sale into a buy order)
  /// and how it was obtained; `nil` for other sources or when unknown.
  public let kind: TradeSaleKind?
  public let kindSource: TradeValueSource?
  public let assignment: ProductionJobSaleAssignment

  public init(
    id: UUID = UUID(),
    jobID: Int64,
    source: ProductionJobSaleSource,
    characterID: Int64? = nil,
    referenceID: Int64? = nil,
    contractID: Int64? = nil,
    soldAt: Date,
    quantity: Int64,
    grossAmount: Double,
    salesTaxPaid: Double? = nil,
    brokerFee: Double? = nil,
    contractFee: Double? = nil,
    contractFeeUnknown: Bool = false,
    kind: TradeSaleKind? = nil,
    kindSource: TradeValueSource? = nil,
    assignment: ProductionJobSaleAssignment
  ) {
    self.id = id
    self.jobID = jobID
    self.source = source
    self.characterID = characterID
    self.referenceID = referenceID
    self.contractID = contractID
    self.soldAt = soldAt
    self.quantity = quantity
    self.grossAmount = grossAmount
    self.salesTaxPaid = salesTaxPaid
    self.brokerFee = brokerFee
    self.contractFee = contractFee
    self.contractFeeUnknown = contractFeeUnknown
    self.kind = kind
    self.kindSource = kindSource
    self.assignment = assignment
  }

  /// The wallet booking this sale uses; `nil` for a sale entered by hand.
  public var reference: ProductionSaleReference? {
    guard source != .manual, let characterID, let referenceID else { return nil }
    return ProductionSaleReference(
      source: source, characterID: characterID, referenceID: referenceID)
  }

  /// Storable (plan D1): a positive job ID and quantity, finite non-negative
  /// amounts, a wallet reference for market, contract and transfer and none
  /// for a sale entered by hand; the automatic assignment only takes market
  /// sales and single-type contracts.
  public var isValid: Bool {
    guard jobID > 0, quantity > 0, soldAt.timeIntervalSince1970.isFinite,
      grossAmount.isFinite, grossAmount >= 0
    else { return false }
    for value in [salesTaxPaid, brokerFee, contractFee] {
      if let value, !value.isFinite || value < 0 { return false }
    }
    switch source {
    case .market, .contract, .transfer:
      guard reference != nil else { return false }
    case .manual:
      guard characterID == nil, referenceID == nil, contractID == nil else { return false }
    }
    if assignment == .fifo, source != .market, source != .contract { return false }
    if contractFeeUnknown, source != .contract || contractFee != nil { return false }
    return true
  }

  /// Net proceeds (plan C4): market = gross − sales tax (journal share,
  /// otherwise `salesTaxRate`) − frozen broker fee; contract = gross −
  /// attributable contract fee; transfer and manual = gross. `nil` when a
  /// part is unknown or invalid.
  public func netAmount(salesTaxRate: Double?) -> Double? {
    guard quantity > 0, grossAmount.isFinite, grossAmount >= 0 else { return nil }
    let net: Double
    switch source {
    case .market:
      let tax: Double
      if let salesTaxPaid {
        guard salesTaxPaid.isFinite, salesTaxPaid >= 0 else { return nil }
        tax = salesTaxPaid
      } else {
        guard let salesTaxRate, salesTaxRate.isFinite, salesTaxRate >= 0,
          salesTaxRate < 1
        else { return nil }
        tax = grossAmount * salesTaxRate
      }
      guard let brokerFee, brokerFee.isFinite, brokerFee >= 0 else { return nil }
      net = grossAmount - tax - brokerFee
    case .contract:
      guard !contractFeeUnknown else { return nil }
      let fee = contractFee ?? 0
      guard fee.isFinite, fee >= 0 else { return nil }
      net = grossAmount - fee
    case .transfer, .manual:
      net = grossAmount
    }
    return net.isFinite ? net : nil
  }
}

/// Current effective fee rates of a target hub.
public struct ProductionJobFeeRates: Hashable, Sendable {
  public let salesTaxRate: Double?
  public let brokerFeeRate: Double?

  public init(salesTaxRate: Double?, brokerFeeRate: Double?) {
    self.salesTaxRate = salesTaxRate
    self.brokerFeeRate = brokerFeeRate
  }
}

/// Best sell price of an item at a hub.
public struct ProductionJobMarketPrice: Hashable, Sendable {
  public enum Source: Hashable, Sendable {
    /// Hub scan of the current session.
    case hubScan
    /// Latest stored market stock point (no hub scan in the session).
    case marketStockPoint
  }

  public let unitPrice: Double
  public let source: Source
  public let observedAt: Date?

  public init(unitPrice: Double, source: Source, observedAt: Date? = nil) {
    self.unitPrice = unitPrice
    self.source = source
    self.observedAt = observedAt
  }
}

/// Why the route estimate of the outbound transport is missing.
public enum ProductionJobLogisticsIssue: String, Hashable, Sendable {
  /// The system of the facility is not known.
  case productionSystemUnknown
  /// No logistics route from the production system to the target hub.
  case routeMissing
  /// The route exists, but the quote lacks a volume, price or rate.
  case quoteUnavailable
}

/// Route estimate of the outbound transport of a whole job to one hub,
/// computed by the runtime from the logistics settings.
public enum ProductionJobLogisticsEstimate: Hashable, Sendable {
  case cost(Double)
  case unavailable(ProductionJobLogisticsIssue)
}

public struct ProductionJobLogisticsKey: Hashable, Sendable {
  public let jobID: Int64
  public let role: OpportunityHubRole

  public init(jobID: Int64, role: OpportunityHubRole) {
    self.jobID = jobID
    self.role = role
  }
}

/// ME and TE of a blueprint item in a character snapshot.
public struct ProductionJobBlueprintEfficiency: Hashable, Sendable {
  public let materialEfficiency: Int
  public let timeEfficiency: Int

  public init(materialEfficiency: Int, timeEfficiency: Int) {
    self.materialEfficiency = materialEfficiency
    self.timeEfficiency = timeEfficiency
  }
}

public struct ProductionJobOverviewInput: Sendable {
  public var records: [IndustryJobHistoryRecord]
  public var outputTable: ProductionStatisticsOutputTable
  /// Type names of the active SDE; unresolved types are missing.
  public var names: [Int64: String]
  /// Frozen valuations; only those of the current rule count.
  public var valuations: [Int64: IndustryJobValuation]
  /// In-memory valuations of jobs not yet delivered, at the start-day price.
  public var provisionalValuations: [Int64: IndustryJobValuation]
  public var blueprintCopyCosts: [Int64: IndustryJobBlueprintCopyCost]
  public var provisionalBlueprintCopyCosts: [Int64: IndustryJobBlueprintCopyCost]
  public var settings: [Int64: ProductionJobSettings]
  public var sales: [ProductionJobSale]
  public var activePlanMaterialTypeIDs: Set<Int64>
  /// Resolved facility per job ID; missing jobs have an unknown place.
  public var places: [Int64: ProductionFacilityPlace]
  public var feeRates: [OpportunityHubRole: ProductionJobFeeRates]
  public var bestSellPrices: [OpportunityHubRole: [Int64: ProductionJobMarketPrice]]
  public var logisticsEstimates: [ProductionJobLogisticsKey: ProductionJobLogisticsEstimate]
  /// Blueprint item ID → ME/TE in the character snapshots.
  public var blueprintEfficiencies: [Int64: ProductionJobBlueprintEfficiency]
  /// Product type ID → ME preset of the planner hammer.
  public var materialEfficiencyPresets: [Int64: Int]
  /// Units of open own sell orders per job (SELL_ORDER_ZUORDNUNG_PLAN C1,
  /// `OpenSellOrderAllocation.listingsByJob`); `nil` without any usable
  /// order data, so the listed units stay unknown.
  public var listings: [Int64: [ProductionJobListing]]?
  /// Confirmed public-contract fee rate of the Home Hub: the alliance fee
  /// of rows without a manual rate, like in the planner (owner decision
  /// 05.12.2026); `nil` keeps the documented 0 % assumption.
  public var allianceContractFeeRate: Double?
  /// Jobs started before this date are not shown (owner decision 03.12.2026).
  public var startDate: Date
  public var now: Date

  public init(
    records: [IndustryJobHistoryRecord],
    outputTable: ProductionStatisticsOutputTable,
    names: [Int64: String] = [:],
    valuations: [Int64: IndustryJobValuation] = [:],
    provisionalValuations: [Int64: IndustryJobValuation] = [:],
    blueprintCopyCosts: [Int64: IndustryJobBlueprintCopyCost] = [:],
    provisionalBlueprintCopyCosts: [Int64: IndustryJobBlueprintCopyCost] = [:],
    settings: [Int64: ProductionJobSettings] = [:],
    sales: [ProductionJobSale] = [],
    activePlanMaterialTypeIDs: Set<Int64> = [],
    places: [Int64: ProductionFacilityPlace] = [:],
    feeRates: [OpportunityHubRole: ProductionJobFeeRates] = [:],
    bestSellPrices: [OpportunityHubRole: [Int64: ProductionJobMarketPrice]] = [:],
    logisticsEstimates: [ProductionJobLogisticsKey: ProductionJobLogisticsEstimate] = [:],
    blueprintEfficiencies: [Int64: ProductionJobBlueprintEfficiency] = [:],
    materialEfficiencyPresets: [Int64: Int] = [:],
    listings: [Int64: [ProductionJobListing]]? = nil,
    allianceContractFeeRate: Double? = nil,
    startDate: Date,
    now: Date
  ) {
    self.records = records
    self.outputTable = outputTable
    self.names = names
    self.valuations = valuations
    self.provisionalValuations = provisionalValuations
    self.blueprintCopyCosts = blueprintCopyCosts
    self.provisionalBlueprintCopyCosts = provisionalBlueprintCopyCosts
    self.settings = settings
    self.sales = sales
    self.activePlanMaterialTypeIDs = activePlanMaterialTypeIDs
    self.places = places
    self.feeRates = feeRates
    self.bestSellPrices = bestSellPrices
    self.logisticsEstimates = logisticsEstimates
    self.blueprintEfficiencies = blueprintEfficiencies
    self.materialEfficiencyPresets = materialEfficiencyPresets
    self.listings = listings
    self.allianceContractFeeRate = allianceContractFeeRate
    self.startDate = startDate
    self.now = now
  }
}

// MARK: - Row

/// An ISK amount of a row: known, unknown (never 0) or not applicable.
public typealias ProductionJobAmount = ProductionStatisticsAmount

/// ME or TE of a row.
public enum ProductionJobEfficiency: Hashable, Sendable {
  /// From the job's frozen valuation or the blueprint item in a snapshot.
  case known(Int)
  /// The hammer preset, because the blueprint item was not found.
  case preset(Int)
  case unknown
  case notApplicable

  public var value: Int? {
    switch self {
    case .known(let value), .preset(let value): value
    case .unknown, .notApplicable: nil
    }
  }
}

/// Planned sale price per unit of a row.
public enum ProductionJobPlannedPrice: Hashable, Sendable {
  case manual(Double)
  case market(ProductionJobMarketPrice)
  /// No price known, or an alliance sale without a manual price.
  case unavailable
  /// The row is not for sale.
  case notApplicable

  public var unitPrice: Double? {
    switch self {
    case .manual(let price): price
    case .market(let price): price.unitPrice
    case .unavailable, .notApplicable: nil
    }
  }
}

/// Logistics of a row.
public enum ProductionJobLogistics: Hashable, Sendable {
  case manual(Double)
  case estimated(Double)
  /// Alliance sale: hand-over at the production location, 0 ISK.
  case allianceHandover
  case unavailable(ProductionJobLogisticsIssue)
  /// The row is not for sale.
  case notApplicable

  public var amount: Double? {
    switch self {
    case .manual(let value), .estimated(let value): value
    case .allianceHandover: 0
    case .unavailable, .notApplicable: nil
    }
  }
}

/// Units of a row in open own sell orders (SELL_ORDER_ZUORDNUNG_PLAN A7).
public enum ProductionJobListedUnits: Hashable, Sendable {
  case known(Int64)
  /// No usable order data of any character.
  case unknown
  /// No sale at a hub: the row cannot be in a market order.
  case notApplicable

  public var value: Int64? {
    if case .known(let units) = self { return units }
    return nil
  }
}

/// Sale total, sales tax and broker fee of a sale row, split into the sold
/// units with the values actually paid according to the wallet and the open
/// units at the planned price and the current rates (owner decision
/// 05.12.2026). A part is `nil` when it is unknown; a part without units is
/// 0.
public struct ProductionJobSaleSplit: Hashable, Sendable {
  public let soldUnits: Int64
  /// Gross amount of the assigned sales.
  public let soldGross: Double?
  /// Sales tax share of market sales (journal, otherwise the rate) plus the
  /// attributable contract fees; transfers and sales by hand pay none.
  public let soldTax: Double?
  /// Frozen broker fees of market sales; `nil` also when not applicable.
  public let soldBroker: Double?
  /// Open units; `nil` when the units are unknown.
  public let openUnits: Int64?
  public let plannedGross: Double?
  public let plannedTax: Double?
  public let plannedBroker: Double?

  public static func total(_ sold: Double?, _ planned: Double?) -> Double? {
    guard let sold, let planned else { return nil }
    let total = sold + planned
    return total.isFinite ? total : nil
  }
}

public struct ProductionJobOverviewRow: Identifiable, Hashable, Sendable {
  public var id: Int64 { jobID }
  public let jobID: Int64
  public let characterID: Int64
  public let characterName: String
  public let kind: ProductionJobKind
  public let status: ProductionJobStatus
  /// Start of the job; the end date when the stored job names none (for
  /// the start-date filter and the sale matching).
  public let startDate: Date
  /// Start as ESI reported it; `nil` when the stored job names none. The
  /// column „Start“ shows it and never the end date in its place.
  public let recordedStartDate: Date?
  /// Completion date; for jobs not yet delivered the (expected) end date.
  public let date: Date
  /// Product type; the blueprint type when ESI names no product.
  public let typeID: Int64
  /// `nil` when the active SDE does not resolve the type.
  public let productName: String?
  public let runs: Int64
  /// `nil` when unknown (no SDE output, invention not finished).
  public let units: Int64?
  public let materialEfficiency: ProductionJobEfficiency
  public let timeEfficiency: ProductionJobEfficiency
  public let place: ProductionFacilityPlace
  public let usage: ProductionJobUsageChoice
  /// Material at own costs of the chain.
  public let materialCost: ProductionJobAmount
  /// Material at market prices, for the tooltip.
  public let materialMarketValue: Double?
  public let installationCost: ProductionJobAmount
  public let logistics: ProductionJobLogistics
  public let blueprintCost: ProductionJobAmount
  /// The job ran from a copy without any matching contract offer (0 ISK).
  public let blueprintCostLacksOffers: Bool
  public let salesTaxRate: Double?
  /// Where the fee rate of an alliance row comes from; `nil` for other rows.
  public let allianceFeeSource: PlannerAllianceFeeSource?
  public let brokerFeeRate: Double?
  /// Sold units as paid, open units at the planned rates.
  public let salesTax: ProductionJobAmount
  public let brokerFee: ProductionJobAmount
  public let productionCost: ProductionJobAmount
  public let costPerUnit: ProductionJobAmount
  /// Gross amount of the sold units plus planned price × open units.
  public let saleTotal: ProductionJobAmount
  /// The parts of sale total, tax and broker; `nil` for rows not for sale.
  public let saleSplit: ProductionJobSaleSplit?
  public let minimumSalePricePerUnit: ProductionJobAmount
  public let plannedPrice: ProductionJobPlannedPrice
  public let projectedProfit: ProductionJobAmount
  public let margin: ProductionJobAmount
  public let soldUnits: Int64
  /// Units still for sale; 0 for rows without a sale usage, `nil` when the
  /// units are unknown.
  public let openUnits: Int64?
  /// Open units in open own sell orders.
  public let listedUnits: ProductionJobListedUnits
  /// The orders holding them, in allocation order.
  public let listings: [ProductionJobListing]
  /// Σ order price × listed units × (1 − tax − broker) at the target hub's
  /// current rates (owner decision 04.12.2026).
  public let listedNet: ProductionJobAmount
  public let realizedNet: ProductionJobAmount
  public let realProfit: ProductionJobAmount
  /// Gross amount per sold unit over all assigned sales.
  public let averageSaleUnitPrice: Double?
  public let sales: [ProductionJobSale]
  /// Not yet delivered: material, costs and profit are provisional ("~").
  public var isProvisional: Bool { !status.isDelivered }

  /// Delivered and done (owner decision 05.12.2026): every unit of a sale
  /// row is sold, or the row is for further production or consumption.
  /// Such rows leave the open table for the group „Abgeschlossen“. A row
  /// sold before delivery, a row without a usage and a sale row with unknown
  /// units stay open.
  public var isCompleted: Bool {
    guard status.isDelivered else { return false }
    switch usage.usage {
    case .furtherProduction, .consumption:
      return true
    case .sale:
      guard let units else { return false }
      return soldUnits >= units
    case .unassigned:
      return false
    }
  }
}

// MARK: - Calculation

public enum ProductionJobOverview {
  /// Default start date (owner decision 03.12.2026): 2026-11-20 00:00 UTC,
  /// the day after the last planner row.
  public static let defaultStartDate = Date(timeIntervalSince1970: 1_795_132_800)

  /// Product of a job; the blueprint type when ESI names none.
  public static func productTypeID(
    of record: IndustryJobHistoryRecord, kind: ProductionJobKind
  ) -> Int64? {
    record.productTypeID ?? (kind == .copying ? record.blueprintTypeID : nil)
  }

  /// Units of a job (plan C1); `nil` when unknown, never 0 for unknown.
  public static func units(
    of record: IndustryJobHistoryRecord,
    kind: ProductionJobKind,
    outputTable: ProductionStatisticsOutputTable
  ) -> Int64? {
    ProductionStatistics.producedItems(
      record, category: kind.statisticsCategory, outputTable: outputTable)
  }

  /// Jobs that are rows: a shown activity, a shown state and a start on or
  /// after the start date.
  public static func visibleRecords(
    _ records: [IndustryJobHistoryRecord], startDate: Date, now: Date
  ) -> [IndustryJobHistoryRecord] {
    records.filter { record in
      ProductionJobKind(esiActivityID: record.activityID) != nil
        && ProductionJobStatus.resolve(record, now: now) != nil
        && ProductionJobUsageSuggester.startDate(of: record) >= startDate
    }
  }

  /// All rows from the start date on, in job ID order.
  public static func rows(_ input: ProductionJobOverviewInput) -> [ProductionJobOverviewRow] {
    let suggested = ProductionJobUsageSuggester.furtherProductionJobIDs(
      records: input.records,
      outputTable: input.outputTable,
      activePlanMaterialTypeIDs: input.activePlanMaterialTypeIDs)
    let salesByJob = Dictionary(grouping: input.sales, by: \.jobID)
    return visibleRecords(input.records, startDate: input.startDate, now: input.now)
      .sorted { $0.jobID < $1.jobID }
      .compactMap { record in
        row(
          record: record, input: input,
          suggestsFurtherProduction: suggested.contains(record.jobID),
          sales: (salesByJob[record.jobID] ?? []).sorted {
            $0.soldAt != $1.soldAt ? $0.soldAt < $1.soldAt : $0.id.uuidString < $1.id.uuidString
          })
      }
  }

  static func row(
    record: IndustryJobHistoryRecord,
    input: ProductionJobOverviewInput,
    suggestsFurtherProduction: Bool,
    sales: [ProductionJobSale]
  ) -> ProductionJobOverviewRow? {
    guard let kind = ProductionJobKind(esiActivityID: record.activityID),
      let status = ProductionJobStatus.resolve(record, now: input.now)
    else { return nil }
    let settings = input.settings[record.jobID]
    let usage = ProductionJobUsageChoice(
      manual: settings?.usage, origin: settings?.usageOrigin ?? .manual,
      suggestsFurtherProduction: suggestsFurtherProduction)
    let typeID = Self.productTypeID(of: record, kind: kind) ?? record.blueprintTypeID
    let units = Self.units(of: record, kind: kind, outputTable: input.outputTable)
    let place = input.places[record.jobID] ?? .unknown

    // Costs (plan C3).
    let valuation = Self.valuation(of: record, status: status, input: input)
    let materialEfficiency = Self.materialEfficiency(
      of: record, kind: kind, valuation: valuation, typeID: typeID, input: input)
    let timeEfficiency = Self.timeEfficiency(of: record, kind: kind, input: input)
    let materialCost: ProductionJobAmount
    switch kind {
    case .manufacturing, .reaction:
      materialCost = amount(valuation?.ownMaterialValue)
    case .invention:
      // Bought datacores: no own-cost chain, the market value is the cost.
      materialCost = amount(valuation?.ownMaterialValue ?? valuation?.materialValue)
    case .copying:
      materialCost = .notApplicable
    }
    let installationCost = amount(record.cost)
    let copyCost =
      kind == .manufacturing
      ? Self.blueprintCopyCost(of: record, status: status, input: input) : nil
    let blueprintCost: ProductionJobAmount =
      kind == .manufacturing ? amount(copyCost?.cost) : .notApplicable

    // Target, fees and logistics.
    let target = usage.usage.saleTarget
    let salesTaxRate: Double?
    var allianceFeeSource: PlannerAllianceFeeSource?
    let brokerFeeRate: Double?
    let brokerFeeIsApplicable: Bool
    let logistics: ProductionJobLogistics
    switch target {
    case .hub(let role):
      let rates = input.feeRates[role]
      salesTaxRate = rates?.salesTaxRate
      brokerFeeRate = rates?.brokerFeeRate
      brokerFeeIsApplicable = true
      if let manual = validMoney(settings?.logisticsCostTotal) {
        logistics = .manual(manual)
      } else {
        switch input.logisticsEstimates[
          ProductionJobLogisticsKey(jobID: record.jobID, role: role)]
        {
        case .cost(let cost)?:
          logistics = validMoney(cost).map { .estimated($0) } ?? .unavailable(.quoteUnavailable)
        case .unavailable(let issue)?:
          logistics = .unavailable(issue)
        case nil:
          logistics = .unavailable(
            place.isSystemKnown ? .routeMissing : .productionSystemUnknown)
        }
      }
    case .alliance:
      // Manual rate, otherwise the confirmed public-contract fee of the Home
      // Hub like in the planner, otherwise 0 % (owner decision 05.12.2026).
      if let manual = settings?.allianceFeeRate {
        salesTaxRate = manual
        allianceFeeSource = .manual
      } else if let contract = validRate(input.allianceContractFeeRate) {
        salesTaxRate = contract
        allianceFeeSource = .publicContract
      } else {
        salesTaxRate = 0
        allianceFeeSource = .assumption
      }
      brokerFeeRate = nil
      brokerFeeIsApplicable = false
      logistics = validMoney(settings?.logisticsCostTotal).map { .manual($0) } ?? .allianceHandover
    case nil:
      salesTaxRate = nil
      brokerFeeRate = nil
      brokerFeeIsApplicable = false
      logistics = .notApplicable
    }

    let plannedPrice: ProductionJobPlannedPrice
    switch target {
    case nil:
      plannedPrice = .notApplicable
    case .alliance:
      plannedPrice = validMoney(settings?.plannedUnitPrice).map { .manual($0) } ?? .unavailable
    case .hub(let role):
      if let manual = validMoney(settings?.plannedUnitPrice) {
        plannedPrice = .manual(manual)
      } else if let market = input.bestSellPrices[role]?[typeID],
        validMoney(market.unitPrice) != nil, market.unitPrice > 0
      {
        plannedPrice = .market(market)
      } else {
        plannedPrice = .unavailable
      }
    }

    let calculation = ProductionOverviewCalculation(
      units: units ?? 0,
      materialCost: materialCost.calculationValue,
      installationCost: installationCost.calculationValue,
      blueprintCost: blueprintCost.calculationValue,
      logisticsCost: target == nil ? 0 : logistics.amount,
      salesTaxRate: salesTaxRate,
      brokerFeeRate: brokerFeeRate,
      brokerFeeIsApplicable: brokerFeeIsApplicable,
      salePricePerUnit: plannedPrice.unitPrice,
      soldUnits: 0)
    let productionCost = amount(calculation.productionCost)
    let costPerUnit: ProductionJobAmount =
      units == nil ? .unknown : amount(calculation.costPerUnit)

    // Sales and profit (plan C4).
    let soldUnits = sales.reduce(Int64(0)) { saturatedAdd($0, max($1.quantity, 0)) }
    let grossSold = sales.reduce(0.0) { $0 + $1.grossAmount }
    let averageSaleUnitPrice =
      soldUnits > 0 && grossSold.isFinite ? grossSold / Double(soldUnits) : nil
    guard target != nil else {
      return ProductionJobOverviewRow(
        jobID: record.jobID, characterID: record.characterID,
        characterName: record.characterName, kind: kind, status: status,
        startDate: ProductionJobUsageSuggester.startDate(of: record),
        recordedStartDate: record.startDate,
        date: ProductionStatistics.completionDate(of: record),
        typeID: typeID, productName: input.names[typeID], runs: record.runs,
        units: units,
        materialEfficiency: materialEfficiency, timeEfficiency: timeEfficiency,
        place: place,
        usage: usage, materialCost: materialCost,
        materialMarketValue: valuation?.materialValue,
        installationCost: installationCost, logistics: logistics,
        blueprintCost: blueprintCost,
        blueprintCostLacksOffers: copyCost?.lacksOffers ?? false,
        salesTaxRate: nil, allianceFeeSource: nil, brokerFeeRate: nil,
        salesTax: .notApplicable, brokerFee: .notApplicable,
        productionCost: productionCost, costPerUnit: costPerUnit,
        saleTotal: .notApplicable, saleSplit: nil, minimumSalePricePerUnit: .notApplicable,
        plannedPrice: .notApplicable, projectedProfit: .notApplicable,
        margin: .notApplicable, soldUnits: soldUnits, openUnits: 0,
        listedUnits: .notApplicable, listings: [], listedNet: .notApplicable,
        realizedNet: .notApplicable, realProfit: .notApplicable,
        averageSaleUnitPrice: averageSaleUnitPrice, sales: sales)
    }

    let openUnits = units.map { max(0, $0 - soldUnits) }
    var realizedNet: Double? = 0
    for sale in sales {
      guard let current = realizedNet, let net = sale.netAmount(salesTaxRate: salesTaxRate)
      else {
        realizedNet = nil
        break
      }
      realizedNet = current + net
    }
    if let value = realizedNet, !value.isFinite { realizedNet = nil }
    let realProfit = realizedNet.flatMap { net in
      calculation.productionCost.map { net - $0 }
    }
    // Open units in sell orders count at their order price, only the rest
    // at the planned price (SELL_ORDER_ZUORDNUNG_PLAN C3).
    let listings: [ProductionJobListing]
    let listedUnits: ProductionJobListedUnits
    if case .hub = target {
      listings = input.listings?[record.jobID] ?? []
      listedUnits =
        input.listings == nil
        ? .unknown
        : .known(listings.reduce(Int64(0)) { saturatedAdd($0, max($1.quantity, 0)) })
    } else {
      listings = []
      listedUnits = .notApplicable
    }
    let listedNet: Double? =
      listedUnits == .notApplicable
      ? 0
      : Self.listedNet(
        listings, salesTaxRate: salesTaxRate, brokerFeeRate: brokerFeeRate,
        brokerFeeIsApplicable: brokerFeeIsApplicable)
    let restUnits = openUnits.map { max(0, $0 - (listedUnits.value ?? 0)) }
    let plannedOpenNet = plannedNet(
      openUnits: restUnits, price: plannedPrice.unitPrice,
      salesTaxRate: salesTaxRate, brokerFeeRate: brokerFeeRate,
      brokerFeeIsApplicable: brokerFeeIsApplicable)
    var projectedProfit: Double?
    var margin: Double?
    if let realizedNet, let listedNet, let plannedOpenNet, let cost = calculation.productionCost {
      let proceeds = realizedNet + listedNet + plannedOpenNet
      let profit = proceeds - cost
      if profit.isFinite {
        projectedProfit = profit
        if proceeds != 0, proceeds.isFinite { margin = profit / proceeds }
      }
    }
    let saleSplit = Self.saleSplit(
      sales: sales, soldUnits: soldUnits, openUnits: openUnits,
      price: plannedPrice.unitPrice, salesTaxRate: salesTaxRate,
      brokerFeeRate: brokerFeeRate, brokerFeeIsApplicable: brokerFeeIsApplicable)

    return ProductionJobOverviewRow(
      jobID: record.jobID, characterID: record.characterID,
      characterName: record.characterName, kind: kind, status: status,
      startDate: ProductionJobUsageSuggester.startDate(of: record),
      recordedStartDate: record.startDate,
      date: ProductionStatistics.completionDate(of: record),
      typeID: typeID, productName: input.names[typeID], runs: record.runs,
      units: units,
      materialEfficiency: materialEfficiency, timeEfficiency: timeEfficiency,
      place: place,
      usage: usage, materialCost: materialCost,
      materialMarketValue: valuation?.materialValue,
      installationCost: installationCost, logistics: logistics,
      blueprintCost: blueprintCost,
      blueprintCostLacksOffers: copyCost?.lacksOffers ?? false,
      salesTaxRate: salesTaxRate, allianceFeeSource: allianceFeeSource,
      brokerFeeRate: brokerFeeIsApplicable ? brokerFeeRate : nil,
      salesTax: amount(ProductionJobSaleSplit.total(saleSplit.soldTax, saleSplit.plannedTax)),
      brokerFee: brokerFeeIsApplicable
        ? amount(ProductionJobSaleSplit.total(saleSplit.soldBroker, saleSplit.plannedBroker))
        : .notApplicable,
      productionCost: productionCost, costPerUnit: costPerUnit,
      saleTotal: amount(ProductionJobSaleSplit.total(saleSplit.soldGross, saleSplit.plannedGross)),
      saleSplit: saleSplit,
      minimumSalePricePerUnit: units == nil
        ? .unknown : amount(calculation.minimumSalePricePerUnit),
      plannedPrice: plannedPrice,
      projectedProfit: amount(projectedProfit),
      margin: amount(margin),
      soldUnits: soldUnits, openUnits: openUnits,
      listedUnits: listedUnits, listings: listings,
      listedNet: Self.listedNetAmount(listedUnits: listedUnits, net: listedNet),
      realizedNet: amount(realizedNet), realProfit: amount(realProfit),
      averageSaleUnitPrice: averageSaleUnitPrice, sales: sales)
  }

  /// Planned net proceeds of the open units; 0 without open units, `nil`
  /// when a needed price or rate is missing.
  static func plannedNet(
    openUnits: Int64?,
    price: Double?,
    salesTaxRate: Double?,
    brokerFeeRate: Double?,
    brokerFeeIsApplicable: Bool
  ) -> Double? {
    guard let openUnits else { return nil }
    guard openUnits > 0 else { return 0 }
    guard let price = validMoney(price),
      let tax = validRate(salesTaxRate)
    else { return nil }
    let broker: Double
    if brokerFeeIsApplicable {
      guard let rate = validRate(brokerFeeRate) else { return nil }
      broker = rate
    } else {
      broker = 0
    }
    let retained = 1 - tax - broker
    guard retained > 0 else { return nil }
    let net = price * Double(openUnits) * retained
    return net.isFinite ? net : nil
  }

  /// Sale total, tax and broker of a sale row (owner decision 05.12.2026):
  /// the sold units with the wallet values (gross; the journal's tax share,
  /// otherwise the rate; the frozen broker fee; the attributable contract
  /// fee in the tax), the open units at the planned price and the current
  /// rates. Broker parts are `nil` when the broker fee is not applicable.
  static func saleSplit(
    sales: [ProductionJobSale],
    soldUnits: Int64,
    openUnits: Int64?,
    price: Double?,
    salesTaxRate: Double?,
    brokerFeeRate: Double?,
    brokerFeeIsApplicable: Bool
  ) -> ProductionJobSaleSplit {
    var soldGross: Double? = 0
    var soldTax: Double? = 0
    var soldBroker: Double? = brokerFeeIsApplicable ? 0 : nil
    func add(_ total: inout Double?, _ value: Double?) {
      guard let current = total, let value, value.isFinite, value >= 0 else {
        total = nil
        return
      }
      total = current + value
    }
    for sale in sales {
      let gross = validMoney(sale.grossAmount)
      add(&soldGross, gross)
      switch sale.source {
      case .market:
        add(
          &soldTax,
          sale.salesTaxPaid ?? gross.flatMap { gross in validRate(salesTaxRate).map { gross * $0 } })
        if brokerFeeIsApplicable { add(&soldBroker, sale.brokerFee) }
      case .contract:
        add(&soldTax, sale.contractFeeUnknown ? nil : (sale.contractFee ?? 0))
        if brokerFeeIsApplicable { add(&soldBroker, 0) }
      case .transfer, .manual:
        add(&soldTax, 0)
        if brokerFeeIsApplicable { add(&soldBroker, 0) }
      }
    }
    let plannedGross: Double?
    let plannedTax: Double?
    let plannedBroker: Double?
    switch openUnits {
    case nil:
      (plannedGross, plannedTax, plannedBroker) = (nil, nil, nil)
    case let open? where open <= 0:
      (plannedGross, plannedTax, plannedBroker) = (0, 0, brokerFeeIsApplicable ? 0 : nil)
    case let open?:
      let gross = validMoney(price).map { $0 * Double(open) }.flatMap { $0.isFinite ? $0 : nil }
      plannedGross = gross
      plannedTax = gross.flatMap { gross in validRate(salesTaxRate).map { gross * $0 } }
      plannedBroker =
        brokerFeeIsApplicable
        ? gross.flatMap { gross in validRate(brokerFeeRate).map { gross * $0 } } : nil
    }
    return ProductionJobSaleSplit(
      soldUnits: soldUnits, soldGross: soldGross, soldTax: soldTax, soldBroker: soldBroker,
      openUnits: openUnits, plannedGross: plannedGross, plannedTax: plannedTax,
      plannedBroker: plannedBroker)
  }

  /// The row value of the listed net: not applicable and unknown follow the
  /// listed units; the profit still counts unknown order data as no listing.
  static func listedNetAmount(
    listedUnits: ProductionJobListedUnits, net: Double?
  ) -> ProductionJobAmount {
    switch listedUnits {
    case .notApplicable: .notApplicable
    case .unknown: .unknown
    case .known: amount(net)
    }
  }

  /// Net proceeds of the listed units at their order prices; 0 without a
  /// listing, `nil` when a needed price or rate is missing.
  static func listedNet(
    _ listings: [ProductionJobListing],
    salesTaxRate: Double?,
    brokerFeeRate: Double?,
    brokerFeeIsApplicable: Bool
  ) -> Double? {
    var total = 0.0
    for listing in listings where listing.quantity > 0 {
      guard
        let net = plannedNet(
          openUnits: listing.quantity, price: listing.order.price,
          salesTaxRate: salesTaxRate, brokerFeeRate: brokerFeeRate,
          brokerFeeIsApplicable: brokerFeeIsApplicable)
      else { return nil }
      total += net
    }
    return total.isFinite ? total : nil
  }

  /// Delivered: the frozen valuation of the current rule. Not delivered: the
  /// provisional valuation at the start-day price.
  static func valuation(
    of record: IndustryJobHistoryRecord,
    status: ProductionJobStatus,
    input: ProductionJobOverviewInput
  ) -> IndustryJobValuation? {
    let candidate =
      status.isDelivered
      ? input.valuations[record.jobID] : input.provisionalValuations[record.jobID]
    guard let candidate, candidate.ruleVersion == ProductionJobValuator.ruleVersion
    else { return nil }
    return candidate
  }

  static func blueprintCopyCost(
    of record: IndustryJobHistoryRecord,
    status: ProductionJobStatus,
    input: ProductionJobOverviewInput
  ) -> IndustryJobBlueprintCopyCost? {
    let candidate =
      status.isDelivered
      ? input.blueprintCopyCosts[record.jobID]
      : input.provisionalBlueprintCopyCosts[record.jobID]
    guard let candidate,
      candidate.ruleVersion == ProductionBlueprintCopyCostValuator.ruleVersion
    else { return nil }
    return candidate
  }

  /// ME (plan C1): delivered manufacturing from its valuation, otherwise
  /// the blueprint item, otherwise the hammer preset; copying the ME of the
  /// original; reactions and invention have none.
  static func materialEfficiency(
    of record: IndustryJobHistoryRecord,
    kind: ProductionJobKind,
    valuation: IndustryJobValuation?,
    typeID: Int64,
    input: ProductionJobOverviewInput
  ) -> ProductionJobEfficiency {
    let blueprint = record.blueprintID.flatMap { input.blueprintEfficiencies[$0] }
    switch kind {
    case .reaction, .invention:
      return .notApplicable
    case .copying:
      return blueprint.map { .known($0.materialEfficiency) } ?? .unknown
    case .manufacturing:
      if let valuation {
        switch valuation.materialEfficiencySource {
        case .blueprint: return .known(valuation.materialEfficiency)
        case .preset: return .preset(valuation.materialEfficiency)
        case .reaction, .invention: return .notApplicable
        }
      }
      if let blueprint { return .known(blueprint.materialEfficiency) }
      if let preset = input.materialEfficiencyPresets[typeID] { return .preset(preset) }
      return .unknown
    }
  }

  /// TE (plan C1): the current state of the blueprint item; reactions and
  /// invention have none.
  static func timeEfficiency(
    of record: IndustryJobHistoryRecord,
    kind: ProductionJobKind,
    input: ProductionJobOverviewInput
  ) -> ProductionJobEfficiency {
    switch kind {
    case .reaction, .invention:
      return .notApplicable
    case .manufacturing, .copying:
      guard let blueprint = record.blueprintID.flatMap({ input.blueprintEfficiencies[$0] })
      else { return .unknown }
      return .known(blueprint.timeEfficiency)
    }
  }

  static func amount(_ value: Double?) -> ProductionJobAmount {
    guard let value, value.isFinite else { return .unknown }
    return .known(value)
  }

  private static func validMoney(_ value: Double?) -> Double? {
    guard let value, value.isFinite, value >= 0 else { return nil }
    return value
  }

  private static func validRate(_ value: Double?) -> Double? {
    guard let value, value.isFinite, value >= 0, value < 1 else { return nil }
    return value
  }

  private static func saturatedAdd(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    let (value, overflow) = lhs.addingReportingOverflow(rhs)
    return overflow ? .max : value
  }
}

extension ProductionStatisticsAmount {
  /// Value for the shared overview calculation: a known amount, 0 when not
  /// applicable, `nil` when unknown.
  var calculationValue: Double? {
    switch self {
    case .known(let value): value
    case .notApplicable: 0
    case .unknown: nil
    }
  }
}

// MARK: - Filters and summary

/// "Show" filter of the view (owner decision 03.12.2026).
public enum ProductionJobOverviewFilter: String, CaseIterable, Identifiable,
  Hashable, Sendable
{
  case all
  /// Every sale usage, hubs and alliance.
  case sale
  case furtherProduction
  case consumption
  case unassigned
  /// Every job not yet delivered.
  case running

  public var id: Self { self }

  public func matches(_ row: ProductionJobOverviewRow) -> Bool {
    switch self {
    case .all: true
    case .sale: row.usage.usage.isSale
    case .furtherProduction: row.usage.usage == .furtherProduction
    case .consumption: row.usage.usage == .consumption
    case .unassigned: row.usage.usage == .unassigned
    case .running: !row.status.isDelivered
    }
  }
}

/// Sums of the summary cards: delivered sale rows of the chosen character,
/// period, job kinds and item filter, independent of the "show" filter;
/// known values are summed and rows without a value are counted.
public struct ProductionJobOverviewSummary: Equatable, Sendable {
  public let productionCount: Int
  public let units: Int64
  public let rowsWithoutUnits: Int
  public let projectedProfit: Double
  public let rowsWithoutProjectedProfit: Int
  public let realProfit: Double
  public let rowsWithoutRealProfit: Int
  /// Sale rows inside the filters not yet delivered ("+ n running").
  public let runningSaleRows: Int

  public static let empty = Self(
    productionCount: 0, units: 0, rowsWithoutUnits: 0, projectedProfit: 0,
    rowsWithoutProjectedProfit: 0, realProfit: 0, rowsWithoutRealProfit: 0,
    runningSaleRows: 0)

  public init(
    productionCount: Int,
    units: Int64,
    rowsWithoutUnits: Int,
    projectedProfit: Double,
    rowsWithoutProjectedProfit: Int,
    realProfit: Double,
    rowsWithoutRealProfit: Int,
    runningSaleRows: Int
  ) {
    self.productionCount = productionCount
    self.units = units
    self.rowsWithoutUnits = rowsWithoutUnits
    self.projectedProfit = projectedProfit
    self.rowsWithoutProjectedProfit = rowsWithoutProjectedProfit
    self.realProfit = realProfit
    self.rowsWithoutRealProfit = rowsWithoutRealProfit
    self.runningSaleRows = runningSaleRows
  }
}

extension ProductionJobOverview {
  /// Quick item filter (owner decision 07.12.2026): the query is a part of
  /// the shown item name, case and diacritics ignored, surrounding spaces
  /// trimmed. An empty query matches everything; a name the active SDE does
  /// not resolve never matches a query.
  public static func itemMatches(_ name: String?, query: String) -> Bool {
    let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return true }
    guard let name else { return false }
    return name.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
  }

  /// Character, period, job kind and item filter; the period counts back on
  /// the row date. No chosen kind shows no row (owner decision 04.12.2026:
  /// the kinds narrow the table and the cards alike; owner decision
  /// 07.12.2026: so does the item filter on the product name).
  public static func rows(
    _ rows: [ProductionJobOverviewRow],
    characterID: Int64?,
    since: Date?,
    kinds: Set<ProductionJobKind> = Set(ProductionJobKind.allCases),
    itemQuery: String = ""
  ) -> [ProductionJobOverviewRow] {
    let itemQuery = itemQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    return rows.filter { row in
      if let characterID, row.characterID != characterID { return false }
      if let since, row.date < since { return false }
      guard kinds.contains(row.kind) else { return false }
      return itemMatches(row.productName, query: itemQuery)
    }
  }

  /// Rows shown in the table: character, period, job kind, item and "show"
  /// filter.
  public static func filtered(
    _ rows: [ProductionJobOverviewRow],
    characterID: Int64?,
    since: Date?,
    kinds: Set<ProductionJobKind> = Set(ProductionJobKind.allCases),
    itemQuery: String = "",
    filter: ProductionJobOverviewFilter
  ) -> [ProductionJobOverviewRow] {
    Self.rows(
      rows, characterID: characterID, since: since, kinds: kinds, itemQuery: itemQuery
    ).filter(filter.matches)
  }

  public static func summary(
    _ rows: [ProductionJobOverviewRow],
    characterID: Int64?,
    since: Date?,
    kinds: Set<ProductionJobKind> = Set(ProductionJobKind.allCases),
    itemQuery: String = ""
  ) -> ProductionJobOverviewSummary {
    var productionCount = 0
    var units: Int64 = 0
    var rowsWithoutUnits = 0
    var projectedProfit = 0.0
    var rowsWithoutProjectedProfit = 0
    var realProfit = 0.0
    var rowsWithoutRealProfit = 0
    var runningSaleRows = 0
    for row in Self.rows(
      rows, characterID: characterID, since: since, kinds: kinds, itemQuery: itemQuery)
    where row.usage.usage.isSale {
      guard row.status.isDelivered else {
        runningSaleRows += 1
        continue
      }
      productionCount += 1
      if let count = row.units {
        units = saturatedAddition(units, count)
      } else {
        rowsWithoutUnits += 1
      }
      if let profit = row.projectedProfit.amount {
        projectedProfit += profit
      } else {
        rowsWithoutProjectedProfit += 1
      }
      if let profit = row.realProfit.amount {
        realProfit += profit
      } else {
        rowsWithoutRealProfit += 1
      }
    }
    return ProductionJobOverviewSummary(
      productionCount: productionCount,
      units: units,
      rowsWithoutUnits: rowsWithoutUnits,
      projectedProfit: projectedProfit.isFinite ? projectedProfit : 0,
      rowsWithoutProjectedProfit: rowsWithoutProjectedProfit,
      realProfit: realProfit.isFinite ? realProfit : 0,
      rowsWithoutRealProfit: rowsWithoutRealProfit,
      runningSaleRows: runningSaleRows)
  }

  private static func saturatedAddition(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    let (value, overflow) = lhs.addingReportingOverflow(rhs)
    return overflow ? .max : value
  }
}

// MARK: - Sorting

public enum ProductionJobOverviewColumn: String, CaseIterable, Hashable, Sendable {
  /// Job start according to ESI (owner decision 07.12.2026).
  case start
  /// Completion or expected end; titled „Ende“ since 07.12.2026.
  case date
  case status
  case character
  case product
  case runs
  case materialEfficiency
  case timeEfficiency
  case system
  case units
  case materialCost
  case installationCost
  case logistics
  case blueprintCost
  case salesTax
  case brokerFee
  case productionCost
  case saleTotal
  case costPerUnit
  case minimumSalePrice
  case plannedPrice
  /// Units in open sell orders (SELL_ORDER_ZUORDNUNG_PLAN A7).
  case listed
  case projectedProfit
  case margin
  case soldUnits
  case realProfit
  case usage

  /// Columns sorted by resolved names.
  var isTextual: Bool {
    switch self {
    case .character, .product, .system: true
    default: false
    }
  }
}

extension ProductionJobOverviewRow {
  /// Typed sort value of a numeric column; `nil` when missing.
  public func sortValue(_ column: ProductionJobOverviewColumn) -> Double? {
    switch column {
    case .start: recordedStartDate?.timeIntervalSince1970
    case .date: date.timeIntervalSince1970
    case .status: Double(status.rank)
    case .runs: Double(runs)
    case .materialEfficiency: materialEfficiency.value.map(Double.init)
    case .timeEfficiency: timeEfficiency.value.map(Double.init)
    case .units: units.map(Double.init)
    case .materialCost: materialCost.amount
    case .installationCost: installationCost.amount
    case .logistics: logistics.amount
    case .blueprintCost: blueprintCost.amount
    case .salesTax: salesTax.amount
    case .brokerFee: brokerFee.amount
    case .productionCost: productionCost.amount
    case .saleTotal: saleTotal.amount
    case .costPerUnit: costPerUnit.amount
    case .minimumSalePrice: minimumSalePricePerUnit.amount
    case .plannedPrice: plannedPrice.unitPrice
    case .listed: listedUnits.value.map(Double.init)
    case .projectedProfit: projectedProfit.amount
    case .margin: margin.amount
    case .soldUnits: Double(soldUnits)
    case .realProfit: realProfit.amount
    case .usage: Double(usage.usage.sortRank)
    case .character, .product, .system: nil
    }
  }

  /// Resolved name of a textual column; `nil` when unresolved.
  public func sortName(_ column: ProductionJobOverviewColumn) -> String? {
    switch column {
    case .character: characterName.isEmpty ? nil : characterName
    case .product: productName
    case .system: place.systemName ?? place.facilityName
    default: nil
    }
  }
}

/// Sort comparator of the overview: typed values, missing values after known
/// ones ascending and before them descending, the job ID as stable final
/// tie-breaker.
public struct ProductionJobOverviewComparator: SortComparator, Hashable, Sendable {
  public var column: ProductionJobOverviewColumn
  public var order: SortOrder

  public init(column: ProductionJobOverviewColumn, order: SortOrder = .forward) {
    self.column = column
    self.order = order
  }

  public func compare(
    _ lhs: ProductionJobOverviewRow,
    _ rhs: ProductionJobOverviewRow
  ) -> ComparisonResult {
    let primary: ComparisonResult
    if column.isTextual {
      primary = Self.compare(lhs.sortName(column), rhs.sortName(column)) {
        $0.localizedStandardCompare($1)
      }
    } else {
      primary = Self.compare(lhs.sortValue(column), rhs.sortValue(column)) {
        $0 < $1 ? .orderedAscending : $0 > $1 ? .orderedDescending : .orderedSame
      }
    }
    if primary != .orderedSame {
      guard order == .reverse else { return primary }
      return primary == .orderedAscending ? .orderedDescending : .orderedAscending
    }
    return lhs.jobID < rhs.jobID
      ? .orderedAscending : lhs.jobID > rhs.jobID ? .orderedDescending : .orderedSame
  }

  private static func compare<Value>(
    _ lhs: Value?, _ rhs: Value?, by compare: (Value, Value) -> ComparisonResult
  ) -> ComparisonResult {
    switch (lhs, rhs) {
    case (let left?, let right?): compare(left, right)
    case (.some, nil): .orderedAscending
    case (nil, .some): .orderedDescending
    case (nil, nil): .orderedSame
    }
  }
}

/// Sorts rows with one comparator (the table sorts by one column at a time).
public enum ProductionJobOverviewSorter {
  public static func sorted(
    _ rows: [ProductionJobOverviewRow],
    by comparator: ProductionJobOverviewComparator
  ) -> [ProductionJobOverviewRow] {
    rows.sorted { comparator.compare($0, $1) == .orderedAscending }
  }
}

// MARK: - Runtime helpers (P4)

/// Outbound transport of a job to a target hub (plan C3): 0 when the target
/// hub is at the production place or in its system, otherwise the trade
/// route from a hub at the production place to the target by volume with
/// the planned price as collateral. A configured production structure
/// outside every hub system counts as the Home Hub, like in the planner
/// (owner decision 05.12.2026). Without a known system or a route the
/// estimate stays unavailable with its reason; nothing is guessed.
public enum ProductionJobLogisticsEstimator {
  public static func estimate(
    place: ProductionFacilityPlace,
    target: OpportunityHubRole,
    typeID: Int64,
    name: String?,
    units: Int64?,
    packagedVolumePerUnit: Double?,
    unitCollateral: Double?,
    transportBases: [TradeRoute: TradeTransportBasis]
  ) -> ProductionJobLogisticsEstimate {
    guard place.isSystemKnown else { return .unavailable(.productionSystemUnknown) }
    let origins = place.transportOrigins
    if origins.contains(target) { return .cost(0) }
    guard
      let basis = origins.lazy.compactMap({
        transportBases[TradeRoute(source: $0, target: target)]
      }).first
    else { return .unavailable(.routeMissing) }
    guard let units, units > 0 else { return .unavailable(.quoteUnavailable) }
    let quote = TradeCalculator.transportQuote(
      typeID: typeID,
      name: name,
      quantity: units,
      packagedVolumePerUnit: packagedVolumePerUnit,
      unitCollateral: unitCollateral,
      transport: basis)
    guard let total = quote.total, total.isFinite, total >= 0 else {
      return .unavailable(.quoteUnavailable)
    }
    return .cost(total)
  }
}

extension ProductionJobValuator {
  /// Material value of an invention job (plan C3): the invention inputs of
  /// the source blueprint per attempt (SDE) × attempts at the 30-day
  /// volume-weighted price ending on the start day. ESI names no decryptor,
  /// so none is included. `nil` while a price series is not loaded (valued
  /// again later); a series without trades leaves the value unknown.
  public static func inventionValuation(
    record: IndustryJobHistoryRecord,
    materialsPerAttempt: [Int64: Int64],
    prices: MarketDailyPriceSnapshot,
    valuedAt: Date
  ) -> IndustryJobValuation? {
    guard !materialsPerAttempt.isEmpty,
      materialsPerAttempt.keys.allSatisfy({ prices.pricesByType[$0] != nil })
    else { return nil }
    let start = record.startDate ?? ProductionStatistics.completionDate(of: record)
    let attempts = Double(max(record.runs, 0))
    var value = 0.0
    var missing = 0
    for (typeID, perAttempt) in materialsPerAttempt.sorted(by: { $0.key < $1.key }) {
      guard let price = prices.pricesByType[typeID]?.volumeWeightedAverage(endingOn: start)
      else {
        missing += 1
        continue
      }
      value += Double(max(perAttempt, 0)) * attempts * price
    }
    return IndustryJobValuation(
      jobID: record.jobID,
      regionID: prices.regionID,
      valuedAt: valuedAt,
      productUnitPrice: nil,
      productPriceDay: nil,
      materialValue: missing == 0 && value.isFinite ? value : nil,
      materialsWithoutPrice: missing,
      materialEfficiency: 0,
      materialEfficiencySource: .invention,
      ruleVersion: ruleVersion
    )
  }
}
