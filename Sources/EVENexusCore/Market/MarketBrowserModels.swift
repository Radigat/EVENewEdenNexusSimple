import Foundation

/// EVE-client display rule for a solar system's security status.
public enum MarketSecurityBand {
  public static func eveDisplayStatus(
    _ securityStatus: Double?
  ) -> Double? {
    guard let securityStatus, securityStatus.isFinite else { return nil }
    if securityStatus > 0, securityStatus < 0.05 { return 0.1 }
    return (securityStatus * 10).rounded() / 10
  }
}

public struct ManufacturingOpportunityScanProgress: Equatable, Sendable {
  public let completedPages: Int
  public let totalPages: Int

  public init(completedPages: Int = 0, totalPages: Int = 0) {
    self.completedPages = completedPages
    self.totalPages = totalPages
  }

  public var fractionCompleted: Double? {
    guard totalPages > 0 else { return nil }
    return min(1, max(0, Double(completedPages) / Double(totalPages)))
  }
}

public struct ManufacturingOpportunitySettings: Codable, Equatable, Sendable {
  public static let maximumRequestedRuns = 1_000_000
  public static let maximumTargetQuantity = Int64(
    ProductionInputParser.maximumWantedQuantity
  )

  public var targetQuantity: Int64
  /// Legacy explicit Blueprint runs retained only so older snapshots remain
  /// readable. Current Main-Hub scenarios use `targetQuantity` and derive the
  /// required runs independently for every product's SDE output per run.
  public var requestedRuns: Int?
  public var materialEfficiency: Int
  public var timeEfficiency: Int

  public init(
    targetQuantity: Int64 = 1,
    requestedRuns: Int? = nil,
    materialEfficiency: Int = 10,
    timeEfficiency: Int = 20
  ) {
    self.targetQuantity = min(
      Self.maximumTargetQuantity,
      max(1, targetQuantity)
    )
    self.requestedRuns = requestedRuns.map {
      min(Self.maximumRequestedRuns, max(1, $0))
    }
    self.materialEfficiency = min(10, max(0, materialEfficiency))
    self.timeEfficiency = min(20, max(0, timeEfficiency))
  }

  public func resolvedRuns(outputPerRun: Int64) -> Int {
    if let requestedRuns { return requestedRuns }
    let target = min(targetQuantity, Int64(Int.max))
    return IndustryPlanner.runsRequired(
      wantedQuantity: Int(target),
      outputPerRun: outputPerRun
    )
  }

  /// Main-Hub screening compares recipes before a concrete owned or acquired
  /// Blueprint is selected. Research levels therefore belong to the later
  /// production decision and must not be silently assumed by the opportunity
  /// scan.
  public var mainHubOpportunityBaseline: Self {
    Self(
      targetQuantity: targetQuantity,
      requestedRuns: nil,
      materialEfficiency: 0,
      timeEfficiency: 0
    )
  }
}

public enum ManufacturingOpportunityProductFamily: String, Codable,
  CaseIterable, Identifiable, Sendable
{
  case ships
  case modules
  case charges
  case drones
  case rigs
  case structures
  case reactions
  case boosters
  case implants
  case components
  case deployables
  case other

  public var id: Self { self }

  public static func classify(
    categoryName: String,
    groupName: String
  ) -> Self {
    let category = categoryName.lowercased()
    let group = groupName.lowercased()
    if category.contains("ship") { return .ships }
    if category.contains("charge") { return .charges }
    if category.contains("drone") { return .drones }
    if category.contains("structure") || group.contains("structure") {
      return .structures
    }
    if category.contains("deployable") { return .deployables }
    if category.contains("implant") { return .implants }
    if group.contains("booster") { return .boosters }
    if group.contains("reaction") { return .reactions }
    if group.contains("rig") { return .rigs }
    if group.contains("component") || category.contains("material") {
      return .components
    }
    if category.contains("module") { return .modules }
    return .other
  }
}

public enum ManufacturingOpportunityProductionClass: String, Codable,
  CaseIterable, Identifiable, Sendable
{
  case techI
  case techII
  case techIII
  case faction
  case storyline
  case other

  public var id: Self { self }

  public static func classify(
    metaGroupID: Int64?,
    techLevel: Int?
  ) -> Self {
    switch metaGroupID {
    case 1: return .techI
    case 2: return .techII
    case 14: return .techIII
    case 4: return .faction
    case 3: return .storyline
    case .some: return .other
    case nil:
      switch techLevel {
      case 1: return .techI
      case 2: return .techII
      case 3: return .techIII
      default: return .other
      }
    }
  }
}

public struct ManufacturingOpportunityEfficiencyAssumption: Equatable, Sendable {
  public let materialEfficiency: Int
  public let timeEfficiency: Int

  public init(materialEfficiency: Int, timeEfficiency: Int) {
    self.materialEfficiency = min(10, max(0, materialEfficiency))
    self.timeEfficiency = min(20, max(0, timeEfficiency))
  }
}

/// ME/TE a manufacturing row uses when no own or bought Blueprint states its
/// values (owner decision 29.11.2026): the Planner presets (Tech I 10/20,
/// Tech II/III 3/2, Faction, Storyline and others 0/0). Loyalty Store BPCs
/// keep 0/0 because ESI states no ME/TE for them; reactions use neither.
public enum ManufacturingOpportunityEfficiencyDefaults {
  public static func resolve(
    blueprintTypeID: Int64,
    activityKind: BlueprintActivityDefinition.Kind = .manufacturing,
    metaGroupID: Int64?,
    techLevel: Int?,
    loyaltyStoreBlueprintTypeIDs: Set<Int64>
  ) -> ManufacturingOpportunityEfficiencyAssumption {
    if activityKind == .reaction
      || loyaltyStoreBlueprintTypeIDs.contains(blueprintTypeID)
    {
      return ManufacturingOpportunityEfficiencyAssumption(
        materialEfficiency: 0,
        timeEfficiency: 0
      )
    }
    let preset = PlannerBuildEfficiencyPreset.resolve(
      activity: activityKind,
      metaGroupID: metaGroupID,
      techLevel: techLevel
    )
    return ManufacturingOpportunityEfficiencyAssumption(
      materialEfficiency: preset.materialEfficiency,
      timeEfficiency: preset.timeEfficiency
    )
  }

  public static func resolve(
    for row: ManufacturingOpportunityRow,
    loyaltyStoreBlueprintTypeIDs: Set<Int64>
  ) -> ManufacturingOpportunityEfficiencyAssumption {
    resolve(
      blueprintTypeID: row.blueprintTypeID,
      activityKind: row.effectiveActivityKind,
      metaGroupID: row.metaGroupID,
      techLevel: row.techLevel,
      loyaltyStoreBlueprintTypeIDs: loyaltyStoreBlueprintTypeIDs
    )
  }
}

public enum ManufacturingOpportunityCatalogFilter {
  public static func accepts(
    activityKind: BlueprintActivityDefinition.Kind = .manufacturing,
    categoryName: String,
    groupName: String,
    metaGroupID: Int64?,
    techLevel: Int?,
    productFamilies: Set<ManufacturingOpportunityProductFamily>,
    productionClasses: Set<ManufacturingOpportunityProductionClass>
  ) -> Bool {
    let productFamily: ManufacturingOpportunityProductFamily =
      activityKind == .reaction
      ? .reactions
      : ManufacturingOpportunityProductFamily.classify(
        categoryName: categoryName,
        groupName: groupName
      )
    return productFamilies.contains(productFamily)
      && productionClasses.contains(
        ManufacturingOpportunityProductionClass.classify(
          metaGroupID: metaGroupID,
          techLevel: techLevel
        )
      )
  }
}

public struct ManufacturingOpportunityCostSheet: Codable, Equatable, Sendable {
  public var includesInstallation: Bool
  public var includesSalesTax: Bool
  public var includesBrokerFee: Bool
  public var includesHauling: Bool
  public var haulingCostPerBatch: Double?

  public init(
    includesInstallation: Bool = true,
    includesSalesTax: Bool = true,
    includesBrokerFee: Bool = true,
    includesHauling: Bool = false,
    haulingCostPerBatch: Double? = nil
  ) {
    self.includesInstallation = includesInstallation
    self.includesSalesTax = includesSalesTax
    self.includesBrokerFee = includesBrokerFee
    self.includesHauling = includesHauling
    self.haulingCostPerBatch = haulingCostPerBatch
  }
}

/// ME/TE of one Blueprint.
public struct ManufacturingOpportunityBlueprintEfficiency: Equatable, Sendable {
  public let materialEfficiency: Int
  public let timeEfficiency: Int

  public init(materialEfficiency: Int, timeEfficiency: Int) {
    self.materialEfficiency = min(10, max(0, materialEfficiency))
    self.timeEfficiency = min(20, max(0, timeEfficiency))
  }

  /// Better ME first, then better TE, as the Planner draws runs.
  public static func isBetter(_ lhs: Self, than rhs: Self) -> Bool {
    if lhs.materialEfficiency != rhs.materialEfficiency {
      return lhs.materialEfficiency > rhs.materialEfficiency
    }
    return lhs.timeEfficiency > rhs.timeEfficiency
  }
}

/// Unreserved runs of one own BPC at a manufacturing location.
public struct ManufacturingOpportunityOwnedCopy: Equatable, Sendable {
  public let runs: Int
  public let efficiency: ManufacturingOpportunityBlueprintEfficiency

  public init(runs: Int, efficiency: ManufacturingOpportunityBlueprintEfficiency) {
    self.runs = max(0, runs)
    self.efficiency = efficiency
  }
}

/// Own Blueprints of one type, counted for the opportunity costs
/// (owner decision 29.11.2026).
public struct ManufacturingOpportunityOwnedBlueprint: Equatable, Sendable {
  /// Own BPOs at a manufacturing location of the Production Profile.
  public var originalCount = 0
  /// Own BPCs with unreserved runs at a manufacturing location.
  public var copyCount = 0
  /// Unreserved runs of those BPCs; runs reserved by active plans are taken.
  public var copyRuns = 0
  /// Own BPOs or BPCs at any other location; they do not count.
  public var elsewhereCount = 0
  /// ME/TE of the best own BPO at a manufacturing location.
  public var bestOriginal: ManufacturingOpportunityBlueprintEfficiency? = nil
  /// Own BPCs at a manufacturing location, best ME/TE first.
  public var copies: [ManufacturingOpportunityOwnedCopy] = []

  public init(
    originalCount: Int = 0,
    copyCount: Int = 0,
    copyRuns: Int = 0,
    elsewhereCount: Int = 0,
    bestOriginal: ManufacturingOpportunityBlueprintEfficiency? = nil,
    copies: [ManufacturingOpportunityOwnedCopy] = []
  ) {
    self.originalCount = originalCount
    self.copyCount = copyCount
    self.copyRuns = copyRuns
    self.elsewhereCount = elsewhereCount
    self.bestOriginal = bestOriginal
    self.copies = copies
  }

  public static let empty = Self()
}

/// Own BPOs and BPCs per Blueprint type at the manufacturing locations of the
/// Production Profile, and own reaction formulas at its reaction locations.
/// Only a Blueprint there counts; one at another location is reported but
/// never counted (owner decision 29.11.2026).
public struct ManufacturingOpportunityBlueprintOwnershipIndex: Equatable,
  Sendable
{
  public let blueprints: [Int64: ManufacturingOpportunityOwnedBlueprint]
  /// Own Blueprints counted at the reaction locations, for reaction formulas.
  public let formulas: [Int64: ManufacturingOpportunityOwnedBlueprint]
  /// The Production Profile names at least one manufacturing location.
  public let hasProductionLocation: Bool
  /// The Production Profile names at least one reaction location.
  public let hasReactionLocation: Bool

  public init(
    blueprints: [Int64: ManufacturingOpportunityOwnedBlueprint],
    formulas: [Int64: ManufacturingOpportunityOwnedBlueprint] = [:],
    hasProductionLocation: Bool,
    hasReactionLocation: Bool = false
  ) {
    self.blueprints = blueprints
    self.formulas = formulas
    self.hasProductionLocation = hasProductionLocation
    self.hasReactionLocation = hasReactionLocation
  }

  public func owned(blueprintTypeID: Int64) -> ManufacturingOpportunityOwnedBlueprint {
    blueprints[blueprintTypeID] ?? .empty
  }

  /// Own reaction formula of this type at a reaction location.
  public func ownedFormula(blueprintTypeID: Int64) -> ManufacturingOpportunityOwnedBlueprint {
    formulas[blueprintTypeID] ?? .empty
  }

  /// `nil` without any Blueprint snapshot, because then nothing is known
  /// about own Blueprints. A Blueprint inside a container is located by the
  /// station or structure that holds the container (`rootLocationIDByItemID`);
  /// without that mapping its own `locationID` is used. BPC runs reserved by
  /// active plans are not available, as in the Planner.
  public static func build(
    snapshots: [[OwnedBlueprintInstance]],
    rootLocationIDByItemID: [Int64: Int64],
    productionLocationIDs: Set<Int64>,
    reactionLocationIDs: Set<Int64> = [],
    reservations: [BlueprintRunReservation]
  ) -> Self? {
    guard !snapshots.isEmpty else { return nil }
    let reservedRunsByItemID = Dictionary(
      reservations.map { ($0.blueprintItemID, $0.runs) },
      uniquingKeysWith: { lhs, rhs in
        let total = lhs.addingReportingOverflow(rhs)
        return total.overflow ? .max : total.partialValue
      }
    )
    var blueprints: [Int64: ManufacturingOpportunityOwnedBlueprint] = [:]
    var formulas: [Int64: ManufacturingOpportunityOwnedBlueprint] = [:]
    var seenItemIDs = Set<Int64>()
    for instance in snapshots.joined() where seenItemIDs.insert(instance.id).inserted {
      let locationID = rootLocationIDByItemID[instance.id] ?? instance.locationID
      record(
        instance,
        atLocation: productionLocationIDs.contains(locationID),
        reservedRunsByItemID: reservedRunsByItemID,
        into: &blueprints
      )
      if !reactionLocationIDs.isEmpty {
        record(
          instance,
          atLocation: reactionLocationIDs.contains(locationID),
          reservedRunsByItemID: reservedRunsByItemID,
          into: &formulas
        )
      }
    }
    return Self(
      blueprints: blueprints,
      formulas: formulas,
      hasProductionLocation: !productionLocationIDs.isEmpty,
      hasReactionLocation: !reactionLocationIDs.isEmpty
    )
  }

  private static func record(
    _ instance: OwnedBlueprintInstance,
    atLocation atProduction: Bool,
    reservedRunsByItemID: [Int64: Int],
    into blueprints: inout [Int64: ManufacturingOpportunityOwnedBlueprint]
  ) {
    var owned = blueprints[instance.blueprintTypeID] ?? .empty
    let efficiency = ManufacturingOpportunityBlueprintEfficiency(
      materialEfficiency: instance.materialEfficiency,
      timeEfficiency: instance.timeEfficiency
    )
    switch (instance.kind, atProduction) {
    case (.original, true):
      owned.originalCount += 1
      if owned.bestOriginal.map({
        ManufacturingOpportunityBlueprintEfficiency.isBetter(efficiency, than: $0)
      }) ?? true {
        owned.bestOriginal = efficiency
      }
    case (.copy, true):
      let runs = max(
        0,
        instance.runs - max(0, reservedRunsByItemID[instance.id, default: 0])
      )
      guard runs > 0 else { return }
      owned.copyCount += 1
      let total = owned.copyRuns.addingReportingOverflow(runs)
      owned.copyRuns = total.overflow ? .max : total.partialValue
      owned.copies.append(
        ManufacturingOpportunityOwnedCopy(runs: runs, efficiency: efficiency)
      )
      owned.copies.sort {
        ManufacturingOpportunityBlueprintEfficiency.isBetter($0.efficiency, than: $1.efficiency)
      }
    case (.original, false), (.copy, false):
      owned.elsewhereCount += 1
    case (.unknown, _):
      return
    }
    blueprints[instance.blueprintTypeID] = owned
  }
}

/// One BPO (or reaction formula) purchase with the ME/TE it brings.
public struct ManufacturingOpportunityBlueprintOriginalPurchase: Equatable,
  Sendable
{
  public enum Source: Equatable, Sendable {
    /// Sell order at the Main-Hub market.
    case market
    /// Attributable public contract in the selected contract regions.
    case contract
  }

  public let source: Source
  /// Full purchase price.
  public let price: Double
  public let efficiency: ManufacturingOpportunityBlueprintEfficiency

  public init(
    source: Source,
    price: Double,
    efficiency: ManufacturingOpportunityBlueprintEfficiency
  ) {
    self.source = source
    self.price = price
    self.efficiency = efficiency
  }
}

/// Cheapest BPO offers of one Blueprint type or reaction formula. Buying one
/// is a route at its full price whenever no own BPO lies at the production
/// location (owner decision 29.11.2026, replacing "shown only").
public struct ManufacturingOpportunityBlueprintOriginalPrice: Equatable,
  Sendable
{
  /// Lowest sell order at the Main-Hub market.
  public let marketPrice: Double?
  /// Lowest attributable BPO contract in the selected contract regions.
  public let contractPrice: Double?
  /// ME/TE of that contract BPO; `nil` while unknown.
  public let contractEfficiency: ManufacturingOpportunityBlueprintEfficiency?

  public init(
    marketPrice: Double?,
    contractPrice: Double?,
    contractEfficiency: ManufacturingOpportunityBlueprintEfficiency? = nil
  ) {
    self.marketPrice = marketPrice
    self.contractPrice = contractPrice
    self.contractEfficiency = contractEfficiency
  }

  public var lowestPrice: Double? {
    [marketPrice, contractPrice].compactMap { $0 }.min()
  }

  /// The cheaper purchase, the market on equal price. Market BPOs are always
  /// unresearched (ME 0 / TE 0); a contract BPO keeps its ME/TE and counts as
  /// ME 0 / TE 0 while they are unknown.
  public var cheapestPurchase: ManufacturingOpportunityBlueprintOriginalPurchase? {
    let unresearched = ManufacturingOpportunityBlueprintEfficiency(
      materialEfficiency: 0,
      timeEfficiency: 0
    )
    let market = marketPrice.flatMap { price in
      price.isFinite && price >= 0
        ? ManufacturingOpportunityBlueprintOriginalPurchase(
          source: .market,
          price: price,
          efficiency: unresearched
        ) : nil
    }
    let contract = contractPrice.flatMap { price in
      price.isFinite && price >= 0
        ? ManufacturingOpportunityBlueprintOriginalPurchase(
          source: .contract,
          price: price,
          efficiency: contractEfficiency ?? unresearched
        ) : nil
    }
    return [market, contract].compactMap { $0 }.min { $0.price < $1.price }
  }

  /// Cheapest attributable BPO contract with its ME/TE; `nil` without one.
  public static func lowestContract(
    offers: [PublicContractSearchResult]
  ) -> Self? {
    let cheapest = offers.filter { offer in
      offer.isAttributableBlueprintOffer && offer.isBlueprintOriginal
        && offer.effectiveContractPrice != nil
    }.min { lhs, rhs in
      let lhsPrice = lhs.effectiveContractPrice ?? .infinity
      let rhsPrice = rhs.effectiveContractPrice ?? .infinity
      return lhsPrice != rhsPrice ? lhsPrice < rhsPrice : lhs.recordID < rhs.recordID
    }
    guard let cheapest, let price = cheapest.effectiveContractPrice else { return nil }
    let efficiency: ManufacturingOpportunityBlueprintEfficiency? =
      if let me = cheapest.materialEfficiency, let te = cheapest.timeEfficiency {
        ManufacturingOpportunityBlueprintEfficiency(
          materialEfficiency: me,
          timeEfficiency: te
        )
      } else { nil }
    return Self(marketPrice: nil, contractPrice: price, contractEfficiency: efficiency)
  }

  /// Lowest price of the attributable BPO contracts; `nil` without one.
  public static func lowestContractPrice(
    offers: [PublicContractSearchResult]
  ) -> Double? {
    offers.compactMap { offer -> Double? in
      guard offer.isAttributableBlueprintOffer, offer.isBlueprintOriginal,
        let price = offer.effectiveContractPrice, price.isFinite, price >= 0
      else { return nil }
      return price
    }.min()
  }
}

/// One row after Runs, Blueprint source and ME/TE are applied.
public struct ManufacturingOpportunityScenario: Sendable {
  public let row: ManufacturingOpportunityRow
  /// `nil` without a contract context.
  public let acquisition: ManufacturingOpportunityBlueprintAcquisition?

  public init(
    row: ManufacturingOpportunityRow,
    acquisition: ManufacturingOpportunityBlueprintAcquisition?
  ) {
    self.row = row
    self.acquisition = acquisition
  }
}

public struct ManufacturingOpportunityCostProjection: Equatable, Sendable {
  public let materialCost: Double?
  public let installationCost: Double?
  public let blueprintAllocation: Double?
  public let logisticsCost: Double?
  public let totalCost: Double?
  public let grossRevenue: Double?
  public let salesTax: Double?
  public let brokerFee: Double?
  public let netRevenue: Double?
  public let profit: Double?
  public let returnOnInvestment: Double?
  public let iskPerHour: Double?
  public let iskPerCubicMeter: Double?
  /// Home → Coalition share of `logisticsCost`; `nil` outside Coalition rows
  /// or while that transport is unavailable.
  public var onwardTransportCost: Double? = nil
  /// Sale through a public contract instead of the market (P8).
  public var contract: ManufacturingOpportunityContractProjection? = nil
  /// How the row obtains its Blueprint: own Blueprint at the production
  /// location or the cheapest acquisition. `nil` when the projection was made
  /// without a contract context.
  public var blueprintAcquisition: ManufacturingOpportunityBlueprintAcquisition? =
    nil
}

/// Public-contract inputs for opportunity rows: the local universe-wide
/// reference snapshot (same rule as the Planner Contract Sale) and the
/// confirmed non-refundable contract fee rate of the shown hub.
public struct ManufacturingOpportunityContractContext: Sendable {
  public let references: PublicContractReferenceSnapshot?
  public let contractFeeRate: Double?
  /// Included public-contract offers of Blueprint types, keyed by Blueprint
  /// type ID, read from the same local index and region scope as
  /// `references`.
  public let blueprintOffers: [Int64: [PublicContractSearchResult]]
  /// Blueprint types offered by at least one NPC Loyalty Store.
  public let loyaltyStoreBlueprintTypeIDs: Set<Int64>
  /// Loyalty Store offers of those Blueprints with LP value and the LP and
  /// wallet of the best-suited character.
  public let loyaltyStoreBlueprintOffers: [Int64: [LoyaltyStoreBlueprintOffer]]
  /// Invention estimates per invented Blueprint type; a missing entry means
  /// the estimate is not available yet, never free.
  public let inventionEstimates: [Int64: ManufacturingOpportunityInventionEstimate]
  /// Own Blueprints at the manufacturing locations; `nil` while no Blueprint
  /// snapshot is known, so every Blueprint is acquired.
  public let ownedBlueprints: ManufacturingOpportunityBlueprintOwnershipIndex?
  /// Cheapest BPO and reaction formula offers per type.
  public let originalPrices: [Int64: ManufacturingOpportunityBlueprintOriginalPrice]

  public init(
    references: PublicContractReferenceSnapshot?,
    contractFeeRate: Double?,
    blueprintOffers: [Int64: [PublicContractSearchResult]] = [:],
    loyaltyStoreBlueprintTypeIDs: Set<Int64> = [],
    loyaltyStoreBlueprintOffers: [Int64: [LoyaltyStoreBlueprintOffer]] = [:],
    inventionEstimates: [Int64: ManufacturingOpportunityInventionEstimate] = [:],
    ownedBlueprints: ManufacturingOpportunityBlueprintOwnershipIndex? = nil,
    originalPrices: [Int64: ManufacturingOpportunityBlueprintOriginalPrice] = [:]
  ) {
    self.references = references
    self.contractFeeRate = contractFeeRate
    self.blueprintOffers = blueprintOffers
    self.loyaltyStoreBlueprintTypeIDs = loyaltyStoreBlueprintTypeIDs
    self.loyaltyStoreBlueprintOffers = loyaltyStoreBlueprintOffers
    self.inventionEstimates = inventionEstimates
    self.ownedBlueprints = ownedBlueprints
    self.originalPrices = originalPrices
  }
}

/// Expected invention cost of one Tech II Blueprint without decryptor: T1
/// copy job, datacores at the Main Hub and invention fee per attempt, divided
/// by the success probability of the best trained skills and the output runs.
public struct ManufacturingOpportunityInventionEstimate: Equatable, Sendable {
  /// `nil` when a price, fee, facility or skill input is unavailable.
  public let costPerRun: Double?
  public let attemptCost: Double?
  public let successProbability: Double?
  public let outputRuns: Int?
  /// The Blueprint has no invention source (for example a Faction BPC).
  public let isInvented: Bool

  public init(
    costPerRun: Double?,
    attemptCost: Double?,
    successProbability: Double?,
    outputRuns: Int?,
    isInvented: Bool = true
  ) {
    self.costPerRun = costPerRun
    self.attemptCost = attemptCost
    self.successProbability = successProbability
    self.outputRuns = outputRuns
    self.isInvented = isInvented
  }

  public static let notInvented = Self(
    costPerRun: nil,
    attemptCost: nil,
    successProbability: nil,
    outputRuns: nil,
    isInvented: false
  )
}

/// The Loyalty Store route for one row's BPC.
public struct ManufacturingOpportunityLoyaltyStoreRoute: Equatable, Sendable {
  public let corporationID: Int64
  public let corporationName: String?
  public let purchases: Int
  /// Estimated runs per purchase (see `runsPerBlueprintCopy`).
  public let runsPerPurchase: Int
  public let totalLP: Int64
  public let totalISK: Double
  public let requiredItemsValue: Double?
  public let iskPerLP: Double?
  /// ISK + required items + LP × LP value; `nil` while a part is unknown.
  public let purchaseValue: Double?
  /// Allocated to the used runs.
  public let allocatedCost: Double?
  public let bestCharacterName: String?
  public let availableLP: Int64?
  public let availableISK: Double?

  /// ISK cash needed: store ISK cost plus buying the required items.
  public var cashRequirement: Double? {
    requiredItemsValue.map { totalISK + $0 }
  }

  /// `nil` while the character LP are unknown.
  public var hasEnoughLP: Bool? { availableLP.map { $0 >= totalLP } }

  /// `nil` while wallet or required-item value is unknown.
  public var hasEnoughISK: Bool? {
    guard let availableISK, let cashRequirement else { return nil }
    return availableISK >= cashRequirement
  }
}

/// Runs of a manufacturing row built with one ME/TE. A row uses several parts
/// when own BPC runs and bought runs, or several Contracts, differ in ME/TE
/// (owner decision 29.11.2026).
public struct ManufacturingOpportunityEfficiencyPart: Equatable, Sendable {
  public enum Source: Equatable, Sendable {
    /// Own BPO at the production location.
    case ownOriginal
    /// Own BPC at the production location.
    case ownCopy
    /// Bought BPC Contract.
    case contract
    /// Bought BPO (Main-Hub market or contract).
    case purchasedOriginal
    /// Planner preset: invention, Loyalty Store, missing or unavailable route.
    case preset
  }

  public let runs: Int
  public let efficiency: ManufacturingOpportunityBlueprintEfficiency
  public let source: Source

  public init(
    runs: Int,
    efficiency: ManufacturingOpportunityBlueprintEfficiency,
    source: Source
  ) {
    self.runs = max(0, runs)
    self.efficiency = efficiency
    self.source = source
  }
}

/// What the replacement value of own BPC runs is based on.
public enum ManufacturingOpportunityOwnedCopyValueBasis: Hashable, Sendable {
  /// Cheapest public BPC contract per run with at least the copy's ME/TE.
  case contract
  /// Loyalty Store purchase value per run.
  case loyaltyStore
  /// Expected invention cost per run.
  case invention
}

/// How a row obtains its Blueprint (owner decisions 29.11.2026): an own BPO
/// or reaction formula at the production location costs nothing; own BPC
/// runs there count at their replacement value; the remaining runs are priced
/// with the cheapest available route (BPC contracts, Loyalty Store with own
/// LP, invention, buying a BPO or formula at its full price).
public struct ManufacturingOpportunityBlueprintAcquisition: Equatable,
  Sendable
{
  public enum State: Equatable, Sendable {
    /// No Blueprint to acquire.
    case notRequired
    /// Own BPO, own formula or enough own BPC runs at the production
    /// location.
    case owned
    /// Remaining runs priced from attributable BPC contracts.
    case contract
    /// Remaining runs priced through the Loyalty Store with own LP.
    case loyaltyStore
    /// Remaining runs priced by the expected invention cost.
    case invention
    /// A BPO or reaction formula is bought at its full price.
    case originalPurchase
    /// Ordinary Blueprint or reaction formula without own copy and without
    /// any purchase: calculated without a Blueprint share and marked.
    case costMissing
    /// BPC-only Blueprint (Tech II/III, Loyalty Store, Faction, Storyline)
    /// without a usable route: cost and profit stay unavailable.
    case unavailable
  }

  /// Traffic light of the Blueprint source (owner decision 29.11.2026).
  public enum Signal: Equatable, Sendable {
    /// Own Blueprints at the production location cover every run.
    case available
    /// At least part of the runs is acquired through a priced route.
    case acquire
    /// No route for the runs to acquire, or own BPC runs without a
    /// replacement value.
    case missing
  }

  public let state: State
  /// Blueprint ISK of the row: the route cost of the acquired runs plus the
  /// replacement value of the own BPC runs; `0` for `notRequired`, `nil`
  /// while unavailable.
  public let cost: Double?
  /// Runs still to acquire after the own BPC runs at the production location.
  public let requiredRuns: Int
  public let coveredRuns: Int
  public let contractCount: Int
  /// Full price of the selected contracts; may exceed the allocated contract
  /// cost when a BPC has more runs than the scenario uses.
  public let purchasePrice: Double?
  /// Allocated contract cost, independent of the chosen route.
  public let contractCost: Double?
  /// The contract index is incomplete, so the contract price is provisional.
  public let isProvisional: Bool
  /// Cheapest Loyalty Store route, shown even when the LP do not suffice.
  public let loyaltyStore: ManufacturingOpportunityLoyaltyStoreRoute?
  /// Invention estimate of an invented Blueprint; `nil` otherwise or while
  /// it is still being calculated.
  public var invention: ManufacturingOpportunityInventionEstimate? = nil
  /// Expected invention cost for the used runs.
  public var inventionCost: Double? = nil
  /// The row needs invention (Tech II/III).
  public var requiresInvention = false
  /// The Blueprint exists only as a BPC (Tech II/III, Loyalty Store, Faction,
  /// Storyline); without a route its cost stays unavailable.
  public var requiresBlueprintCopy = false
  /// Runs of the row.
  public var totalRuns = 0
  /// Runs covered by own Blueprints at the production location.
  public var ownedRuns = 0
  /// Own Blueprints of this type; `nil` while no Blueprint snapshot is known.
  public var owned: ManufacturingOpportunityOwnedBlueprint? = nil
  /// ME/TE of the runs by Blueprint source, own Blueprints first; empty for
  /// reactions.
  public var efficiencyParts: [ManufacturingOpportunityEfficiencyPart] = []
  /// Cheapest BPO or formula purchase, whether chosen or not.
  public var originalOffer: ManufacturingOpportunityBlueprintOriginalPurchase? = nil
  /// Replacement value of the own BPC runs used, included in `cost`.
  public var ownedCopyValue: Double = 0
  /// Own BPC runs without a contract, Loyalty Store or invention value.
  public var ownedCopyRunsWithoutValue = 0
  public var ownedCopyValueBases: Set<ManufacturingOpportunityOwnedCopyValueBasis> = []
  /// The row is a reaction; its formula counts like a BPO.
  public var isReaction = false

  public var isRequired: Bool { state != .notRequired }
  /// A part of the Blueprint cost is unknown and left out.
  public var isCostMissing: Bool {
    state == .costMissing || ownedCopyRunsWithoutValue > 0
  }

  public var signal: Signal? {
    switch state {
    case .notRequired: nil
    case .costMissing, .unavailable: .missing
    case .owned: ownedCopyRunsWithoutValue > 0 ? .missing : .available
    case .contract, .loyaltyStore, .invention, .originalPurchase:
      ownedCopyRunsWithoutValue > 0 ? .missing : .acquire
    }
  }
}

public enum ManufacturingOpportunityBlueprintAcquisitionProjector {
  /// Manufacturing rows whose Blueprint is offered in a Loyalty Store, or
  /// whose product is Faction or Storyline, need a bought BPC.
  public static func requiresBlueprintCopy(
    row: ManufacturingOpportunityRow,
    loyaltyStoreBlueprintTypeIDs: Set<Int64>
  ) -> Bool {
    guard row.effectiveActivityKind == .manufacturing else { return false }
    if loyaltyStoreBlueprintTypeIDs.contains(row.blueprintTypeID) {
      return true
    }
    let productionClass = ManufacturingOpportunityProductionClass.classify(
      metaGroupID: row.metaGroupID,
      techLevel: row.techLevel
    )
    return productionClass == .faction || productionClass == .storyline
  }

  /// Tech II and Tech III Blueprints are obtained by invention or reverse
  /// engineering, never as a free original.
  public static func requiresInvention(row: ManufacturingOpportunityRow) -> Bool {
    guard row.effectiveActivityKind == .manufacturing else { return false }
    let productionClass = ManufacturingOpportunityProductionClass.classify(
      metaGroupID: row.metaGroupID,
      techLevel: row.techLevel
    )
    return productionClass == .techII || productionClass == .techIII
  }

  /// ESI does not state the runs of a Loyalty Store BPC. The most frequent
  /// run count of unresearched contract BPCs of the same type is used;
  /// without contract evidence one run per BPC is assumed, which can only
  /// overstate the cost.
  public static func runsPerBlueprintCopy(
    offers: [PublicContractSearchResult]
  ) -> Int {
    let runs = offers.compactMap { offer -> Int? in
      guard offer.isBlueprintCopy == true,
        offer.materialEfficiency == 0, offer.timeEfficiency == 0,
        let runs = offer.runs, runs > 0
      else { return nil }
      return runs
    }
    let counts = Dictionary(grouping: runs, by: { $0 }).mapValues(\.count)
    return counts.max {
      $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key
    }?.key ?? 1
  }

  /// `materialCost` values the materials of a run count at an ME; with it,
  /// BPC Contracts are chosen by Contract price plus materials, as in the
  /// Planner (owner decision 29.11.2026).
  public static func project(
    row: ManufacturingOpportunityRow,
    context: ManufacturingOpportunityContractContext,
    materialCost: ((_ runs: Int, _ materialEfficiency: Int) -> Double?)? = nil
  ) -> ManufacturingOpportunityBlueprintAcquisition {
    let totalRuns = max(0, row.runs)
    let isProvisional =
      !(context.references?.hasCompleteSearchCoverage ?? false)
    let originalOffer = context.originalPrices[row.blueprintTypeID]?.cheapestPurchase
    switch row.effectiveActivityKind {
    case .manufacturing:
      break
    case .reaction:
      return reactionFormula(
        row: row,
        totalRuns: totalRuns,
        context: context,
        offer: originalOffer,
        isProvisional: isProvisional
      )
    case .copying, .invention, .materialResearch, .timeResearch:
      return ManufacturingOpportunityBlueprintAcquisition(
        state: .notRequired,
        cost: 0,
        requiredRuns: 0,
        coveredRuns: 0,
        contractCount: 0,
        purchasePrice: nil,
        contractCost: nil,
        isProvisional: false,
        loyaltyStore: nil
      )
    }
    let estimate = context.inventionEstimates[row.blueprintTypeID]
    let needsInvention =
      requiresInvention(row: row) && estimate?.isInvented != false
    let needsCopy =
      needsInvention
      || requiresBlueprintCopy(
        row: row,
        loyaltyStoreBlueprintTypeIDs: context.loyaltyStoreBlueprintTypeIDs
      )
    // Own Blueprints count only at a manufacturing location: a BPO covers
    // every run, BPCs their unreserved runs; only the rest is acquired.
    let owned = context.ownedBlueprints?.owned(blueprintTypeID: row.blueprintTypeID)
    let ownedRuns =
      owned.map { $0.originalCount > 0 ? totalRuns : min(totalRuns, $0.copyRuns) }
      ?? 0
    let requiredRuns = totalRuns - ownedRuns
    let contractOffers = context.blueprintOffers[row.blueprintTypeID] ?? []
    let selection =
      requiredRuns > 0
      ? ProductionTreeBPCContractSelector.select(
        requiredRuns: requiredRuns,
        from: contractOffers,
        materialCost: materialCost
      ).flatMap { selection in
        selection.coveredRuns >= requiredRuns && selection.coveredRuns > 0
          && selection.totalPrice.isFinite && selection.totalPrice >= 0
          ? selection : nil
      } : nil
    // Runs left on a bought BPC keep their value for a later batch, so only
    // the used share is charged to this scenario.
    let contractCost = selection.flatMap { selection -> Double? in
      let value =
        selection.totalPrice
        * min(1, Double(requiredRuns) / Double(selection.coveredRuns))
      return value.isFinite ? value : nil
    }
    let loyaltyStore = cheapestLoyaltyStoreRoute(
      offers: context.loyaltyStoreBlueprintOffers[row.blueprintTypeID] ?? [],
      requiredRuns: requiredRuns,
      runsPerCopy: runsPerBlueprintCopy(offers: contractOffers)
    )
    let inventionCost: Double? =
      needsInvention
      ? estimate?.costPerRun.flatMap { perRun -> Double? in
        let value = perRun * Double(requiredRuns)
        return value.isFinite && value >= 0 ? value : nil
      } : nil
    // Own BPC runs count at their replacement value, as in the Planner
    // (owner decision 29.11.2026).
    let copyValuation = ownedCopyValuation(
      owned: owned,
      ownedRuns: ownedRuns,
      contractOffers: contractOffers,
      loyaltyStoreOffers: context.loyaltyStoreBlueprintOffers[row.blueprintTypeID] ?? [],
      runsPerCopy: runsPerBlueprintCopy(offers: contractOffers),
      inventionCostPerRun: needsInvention ? estimate?.costPerRun : nil
    )
    func result(
      _ state: ManufacturingOpportunityBlueprintAcquisition.State,
      cost: Double?
    ) -> ManufacturingOpportunityBlueprintAcquisition {
      var acquisition = ManufacturingOpportunityBlueprintAcquisition(
        state: state,
        cost: cost.flatMap { routeCost -> Double? in
          let total = routeCost + copyValuation.value
          return total.isFinite ? total : nil
        },
        requiredRuns: requiredRuns,
        coveredRuns: selection?.coveredRuns ?? 0,
        contractCount: selection?.contractCount ?? 0,
        purchasePrice: selection?.totalPrice,
        contractCost: contractCost,
        isProvisional: isProvisional
          && (contractCost != nil
            || (state == .originalPurchase && originalOffer?.source == .contract)),
        loyaltyStore: loyaltyStore
      )
      acquisition.invention = needsInvention ? estimate : nil
      acquisition.inventionCost = inventionCost
      acquisition.requiresInvention = needsInvention
      acquisition.requiresBlueprintCopy = needsCopy
      acquisition.totalRuns = totalRuns
      acquisition.ownedRuns = ownedRuns
      acquisition.owned = owned
      acquisition.originalOffer = originalOffer
      acquisition.ownedCopyValue = copyValuation.value
      acquisition.ownedCopyRunsWithoutValue = copyValuation.runsWithoutValue
      acquisition.ownedCopyValueBases = copyValuation.bases
      acquisition.efficiencyParts = efficiencyParts(
        state: state,
        totalRuns: totalRuns,
        owned: owned,
        ownedRuns: ownedRuns,
        selection: selection,
        original: originalOffer,
        preset: ManufacturingOpportunityEfficiencyDefaults.resolve(
          for: row,
          loyaltyStoreBlueprintTypeIDs: context.loyaltyStoreBlueprintTypeIDs
        )
      )
      return acquisition
    }
    guard requiredRuns > 0 else {
      return result(ownedRuns > 0 ? .owned : .notRequired, cost: 0)
    }
    // The LP route counts only with enough LP of a known character. A BPO
    // counts at its full price. The cheapest available route is priced; on
    // equal cost a BPC route wins.
    let loyaltyCost: Double? =
      loyaltyStore?.hasEnoughLP == true ? loyaltyStore?.allocatedCost : nil
    let routes: [(ManufacturingOpportunityBlueprintAcquisition.State, Double)] =
      [
        inventionCost.map { (.invention, $0) },
        contractCost.map { (.contract, $0) },
        loyaltyCost.map { (.loyaltyStore, $0) },
        originalOffer.map { (.originalPurchase, $0.price) },
      ].compactMap { $0 }
    guard let cheapest = routes.min(by: { $0.1 < $1.1 }) else {
      // A BPC-only Blueprint is never free; an ordinary one is calculated
      // without a Blueprint share and marked (owner decision 29.11.2026).
      return needsCopy
        ? result(.unavailable, cost: nil) : result(.costMissing, cost: 0)
    }
    return result(cheapest.0, cost: cheapest.1)
  }

  /// A reaction formula counts like a BPO (owner decision 29.11.2026): an
  /// own formula at a reaction location is free, otherwise the cheapest
  /// formula purchase is charged at its full price; without one the row is
  /// calculated without a formula share and marked. Reactions have no ME/TE.
  static func reactionFormula(
    row: ManufacturingOpportunityRow,
    totalRuns: Int,
    context: ManufacturingOpportunityContractContext,
    offer: ManufacturingOpportunityBlueprintOriginalPurchase?,
    isProvisional: Bool
  ) -> ManufacturingOpportunityBlueprintAcquisition {
    let owned = context.ownedBlueprints?.ownedFormula(blueprintTypeID: row.blueprintTypeID)
    let isOwned = (owned?.originalCount ?? 0) > 0
    let state: ManufacturingOpportunityBlueprintAcquisition.State =
      isOwned ? .owned : offer == nil ? .costMissing : .originalPurchase
    var acquisition = ManufacturingOpportunityBlueprintAcquisition(
      state: state,
      cost: state == .originalPurchase ? offer?.price : 0,
      requiredRuns: isOwned ? 0 : totalRuns,
      coveredRuns: 0,
      contractCount: 0,
      purchasePrice: nil,
      contractCost: nil,
      isProvisional: !isOwned && offer?.source != .market && isProvisional,
      loyaltyStore: nil
    )
    acquisition.totalRuns = totalRuns
    acquisition.ownedRuns = isOwned ? totalRuns : 0
    acquisition.owned = owned
    acquisition.originalOffer = offer
    acquisition.isReaction = true
    return acquisition
  }

  /// Replacement value of the own BPC runs a row uses, as in the Planner
  /// (owner decision 20.10.2026, applied to the opportunities 29.11.2026):
  /// the cheapest public BPC contract per run with at least the copy's ME and
  /// TE; without one the cheaper of the Loyalty Store value and the expected
  /// invention cost per run; otherwise the runs stay without a value. Own BPC
  /// runs without a recorded copy count with ME 0 / TE 0.
  static func ownedCopyValuation(
    owned: ManufacturingOpportunityOwnedBlueprint?,
    ownedRuns: Int,
    contractOffers: [PublicContractSearchResult],
    loyaltyStoreOffers: [LoyaltyStoreBlueprintOffer],
    runsPerCopy: Int,
    inventionCostPerRun: Double?
  ) -> (
    value: Double,
    runsWithoutValue: Int,
    bases: Set<ManufacturingOpportunityOwnedCopyValueBasis>
  ) {
    guard let owned, owned.originalCount == 0, ownedRuns > 0 else {
      return (0, 0, [])
    }
    var uses: [(runs: Int, efficiency: ManufacturingOpportunityBlueprintEfficiency)] = []
    var left = ownedRuns
    for copy in owned.copies where left > 0 {
      let runs = min(left, copy.runs)
      guard runs > 0 else { continue }
      uses.append((runs, copy.efficiency))
      left -= runs
    }
    if left > 0 {
      uses.append(
        (left, ManufacturingOpportunityBlueprintEfficiency(materialEfficiency: 0, timeEfficiency: 0))
      )
    }
    let loyaltyPerRun = loyaltyStoreOffers.compactMap { offer -> Double? in
      guard let items = offer.requiredItemsValue, let iskPerLP = offer.iskPerLP
      else { return nil }
      let runsPerPurchase = max(1, offer.quantity) * max(1, runsPerCopy)
      let value =
        (offer.iskCost + items + iskPerLP * Double(offer.lpCost))
        / Double(runsPerPurchase)
      return value.isFinite && value >= 0 ? value : nil
    }.min()
    let fallback: (perRun: Double, basis: ManufacturingOpportunityOwnedCopyValueBasis)? = [
      loyaltyPerRun.map { ($0, ManufacturingOpportunityOwnedCopyValueBasis.loyaltyStore) },
      inventionCostPerRun.flatMap {
        $0.isFinite && $0 >= 0 ? ($0, ManufacturingOpportunityOwnedCopyValueBasis.invention) : nil
      },
    ].compactMap { $0 }.min { $0.perRun < $1.perRun }
    var value = 0.0
    var runsWithoutValue = 0
    var bases = Set<ManufacturingOpportunityOwnedCopyValueBasis>()
    for use in uses {
      let contractPerRun = contractOffers.compactMap { offer -> Double? in
        guard offer.isBlueprintCopy == true,
          let runs = offer.runs, runs > 0,
          let me = offer.materialEfficiency, me >= use.efficiency.materialEfficiency,
          let te = offer.timeEfficiency, te >= use.efficiency.timeEfficiency,
          let price = offer.effectiveContractPrice
        else { return nil }
        return price / Double(runs)
      }.min()
      if let contractPerRun {
        value += contractPerRun * Double(use.runs)
        bases.insert(.contract)
      } else if let fallback {
        value += fallback.perRun * Double(use.runs)
        bases.insert(fallback.basis)
      } else {
        runsWithoutValue += use.runs
      }
    }
    return (value.isFinite ? value : 0, runsWithoutValue, bases)
  }

  /// Own BPO: every run at its ME/TE. Own BPCs: their runs, best ME/TE
  /// first. Bought Contracts: their runs in the selection's draw order. A
  /// bought BPO: every remaining run at its ME/TE. Every other run uses the
  /// preset.
  static func efficiencyParts(
    state: ManufacturingOpportunityBlueprintAcquisition.State,
    totalRuns: Int,
    owned: ManufacturingOpportunityOwnedBlueprint?,
    ownedRuns: Int,
    selection: ProductionTreeBPCContractSelection?,
    original: ManufacturingOpportunityBlueprintOriginalPurchase? = nil,
    preset: ManufacturingOpportunityEfficiencyAssumption
  ) -> [ManufacturingOpportunityEfficiencyPart] {
    guard totalRuns > 0, state != .notRequired || ownedRuns > 0 else { return [] }
    let presetEfficiency = ManufacturingOpportunityBlueprintEfficiency(
      materialEfficiency: preset.materialEfficiency,
      timeEfficiency: preset.timeEfficiency
    )
    if let owned, owned.originalCount > 0 {
      return [
        ManufacturingOpportunityEfficiencyPart(
          runs: totalRuns,
          efficiency: owned.bestOriginal ?? presetEfficiency,
          source: .ownOriginal
        )
      ]
    }
    var parts: [ManufacturingOpportunityEfficiencyPart] = []
    var ownedLeft = ownedRuns
    for copy in owned?.copies ?? [] where ownedLeft > 0 {
      let runs = min(ownedLeft, copy.runs)
      guard runs > 0 else { continue }
      parts.append(
        ManufacturingOpportunityEfficiencyPart(
          runs: runs,
          efficiency: copy.efficiency,
          source: .ownCopy
        )
      )
      ownedLeft -= runs
    }
    var remaining = totalRuns - parts.reduce(0) { $0 + $1.runs }
    if state == .contract, let selection, remaining > 0 {
      let order =
        selection.allocationRecordIDs.isEmpty
        ? selection.offers.map(\.recordID) : selection.allocationRecordIDs
      for recordID in order where remaining > 0 {
        guard let offer = selection.offers.first(where: { $0.recordID == recordID }),
          let offerRuns = offer.runs, offerRuns > 0
        else { continue }
        let runs = min(remaining, offerRuns)
        parts.append(
          ManufacturingOpportunityEfficiencyPart(
            runs: runs,
            efficiency: ManufacturingOpportunityBlueprintEfficiency(
              materialEfficiency: offer.materialEfficiency ?? preset.materialEfficiency,
              timeEfficiency: offer.timeEfficiency ?? preset.timeEfficiency
            ),
            source: .contract
          )
        )
        remaining -= runs
      }
    }
    if state == .originalPurchase, let original, remaining > 0 {
      parts.append(
        ManufacturingOpportunityEfficiencyPart(
          runs: remaining,
          efficiency: original.efficiency,
          source: .purchasedOriginal
        )
      )
      remaining = 0
    }
    if remaining > 0 {
      parts.append(
        ManufacturingOpportunityEfficiencyPart(
          runs: remaining,
          efficiency: presetEfficiency,
          source: .preset
        )
      )
    }
    return parts
  }

  static func cheapestLoyaltyStoreRoute(
    offers: [LoyaltyStoreBlueprintOffer],
    requiredRuns: Int,
    runsPerCopy: Int
  ) -> ManufacturingOpportunityLoyaltyStoreRoute? {
    guard requiredRuns > 0 else { return nil }
    let routes = offers.compactMap { offer -> ManufacturingOpportunityLoyaltyStoreRoute? in
      let runsPerPurchase = max(1, offer.quantity) * max(1, runsPerCopy)
      let purchases = (requiredRuns + runsPerPurchase - 1) / runsPerPurchase
      guard purchases > 0, offer.iskCost.isFinite, offer.iskCost >= 0 else {
        return nil
      }
      let totalLP = Int64(offer.lpCost) * Int64(purchases)
      let totalISK = offer.iskCost * Double(purchases)
      let items = offer.requiredItemsValue.map { $0 * Double(purchases) }
      let lpValue = offer.iskPerLP.map { $0 * Double(totalLP) }
      let purchaseValue: Double? =
        if let items, let lpValue { totalISK + items + lpValue } else { nil }
      let allocated = purchaseValue.flatMap { value -> Double? in
        let share = min(
          1,
          Double(requiredRuns) / Double(purchases * runsPerPurchase)
        )
        let cost = value * share
        return cost.isFinite ? cost : nil
      }
      return ManufacturingOpportunityLoyaltyStoreRoute(
        corporationID: offer.corporationID,
        corporationName: offer.corporationName,
        purchases: purchases,
        runsPerPurchase: runsPerPurchase,
        totalLP: totalLP,
        totalISK: totalISK,
        requiredItemsValue: items,
        iskPerLP: offer.iskPerLP,
        purchaseValue: purchaseValue,
        allocatedCost: allocated,
        bestCharacterName: offer.bestCharacterName,
        availableLP: offer.availableLP,
        availableISK: offer.availableISK
      )
    }
    // Prefer routes the user can pay in LP, then the lowest known cost.
    return routes.min { lhs, rhs in
      let lhsUsable = lhs.hasEnoughLP == true
      let rhsUsable = rhs.hasEnoughLP == true
      if lhsUsable != rhsUsable { return lhsUsable }
      switch (lhs.allocatedCost, rhs.allocatedCost) {
      case (let l?, let r?) where l != r: return l < r
      case (.some, nil): return true
      case (nil, .some): return false
      default:
        if lhs.totalLP != rhs.totalLP { return lhs.totalLP < rhs.totalLP }
        return lhs.corporationID < rhs.corporationID
      }
    }
  }
}

/// Contract sale of one row. Market tax and broker fee do not apply; the
/// confirmed contract fee rate is deducted instead.
public struct ManufacturingOpportunityContractProjection: Equatable, Sendable {
  /// Lowest comparable single-item offer per unit; `nil` without an offer.
  public let unitPrice: Double?
  public let grossRevenue: Double?
  /// `nil` while no confirmed fee rate exists (`isBeforeContractFee`).
  public let contractFee: Double?
  public let profit: Double?
  public let returnOnInvestment: Double?
  /// The index is incomplete, so the offer is a provisional estimate.
  public let isProvisional: Bool
  /// No confirmed rate: profit and ROI are shown before the contract fee.
  public let isBeforeContractFee: Bool
}

public enum ManufacturingOpportunityContractProjector {
  public static func project(
    row: ManufacturingOpportunityRow,
    totalCost: Double?,
    context: ManufacturingOpportunityContractContext
  ) -> ManufacturingOpportunityContractProjection {
    let validRate = context.contractFeeRate.flatMap { rate in
      rate.isFinite && rate >= 0 && rate < 1 ? rate : nil
    }
    let isProvisional =
      !(context.references?.hasCompleteSearchCoverage ?? false)
    guard let reference = context.references?.prices[row.productTypeID],
      reference.unitPrice.isFinite, reference.unitPrice > 0,
      row.producedQuantity > 0
    else {
      return ManufacturingOpportunityContractProjection(
        unitPrice: nil,
        grossRevenue: nil,
        contractFee: nil,
        profit: nil,
        returnOnInvestment: nil,
        isProvisional: isProvisional,
        isBeforeContractFee: validRate == nil
      )
    }
    let gross = reference.unitPrice * Double(row.producedQuantity)
    guard gross.isFinite else {
      return ManufacturingOpportunityContractProjection(
        unitPrice: reference.unitPrice,
        grossRevenue: nil,
        contractFee: nil,
        profit: nil,
        returnOnInvestment: nil,
        isProvisional: isProvisional,
        isBeforeContractFee: validRate == nil
      )
    }
    let fee = validRate.map { gross * $0 }
    let net = gross - (fee ?? 0)
    let profit = totalCost.flatMap { cost -> Double? in
      let value = net - cost
      return value.isFinite ? value : nil
    }
    let roi: Double? =
      if let profit, let totalCost, totalCost > 0 {
        profit / totalCost
      } else {
        nil
      }
    return ManufacturingOpportunityContractProjection(
      unitPrice: reference.unitPrice,
      grossRevenue: gross,
      contractFee: fee,
      profit: profit,
      returnOnInvestment: roi,
      isProvisional: isProvisional,
      isBeforeContractFee: validRate == nil
    )
  }
}

public enum ManufacturingOpportunitySortColumn: String, CaseIterable,
  Sendable
{
  case item
  case demand
  case quantity
  case runs
  case duration
  case cost
  case revenue
  case salesTax
  case brokerFee
  case profit
  case dailyProfitPotential
  case roi
  case iskPerHour
  case iskPerCubicMeter
  case materialEfficiency
  case timeEfficiency
  case group
  case category
  /// Coalition Hub only: Home → Coalition transport.
  case onwardTransport
  /// Lowest comparable public-contract unit price.
  case contractPrice
  /// Profit when selling through that public contract.
  case contractProfit
}

public enum ManufacturingOpportunitySortDirection: String, Sendable {
  case ascending
  case descending

  public var toggled: Self {
    self == .ascending ? .descending : .ascending
  }
}

/// Favorites lead the opportunity tables (owner decision 24.10.2026). Rows
/// arrive already sorted by the active column; the stable partition keeps that
/// order, including its tie-breaker, inside the favorite and the other block.
public enum ManufacturingOpportunityFavoriteOrdering {
  public static func favoritesFirst<Element>(
    _ elements: [Element],
    favorites: Set<Int64>,
    typeID: (Element) -> Int64
  ) -> [Element] {
    guard !favorites.isEmpty else { return elements }
    var leading: [Element] = []
    var trailing: [Element] = []
    for element in elements {
      if favorites.contains(typeID(element)) {
        leading.append(element)
      } else {
        trailing.append(element)
      }
    }
    return leading + trailing
  }
}

public struct ManufacturingOpportunitySortDescriptor: Equatable, Sendable {
  public let column: ManufacturingOpportunitySortColumn
  public let direction: ManufacturingOpportunitySortDirection

  public init(
    column: ManufacturingOpportunitySortColumn,
    direction: ManufacturingOpportunitySortDirection
  ) {
    self.column = column
    self.direction = direction
  }

  public func orderedBefore(
    lhs: ManufacturingOpportunityRow,
    lhsCosts: ManufacturingOpportunityCostProjection,
    rhs: ManufacturingOpportunityRow,
    rhsCosts: ManufacturingOpportunityCostProjection
  ) -> Bool {
    switch column {
    case .item:
      return compareText(lhs.productName, rhs.productName, lhs, rhs)
    case .demand:
      return compare(lhs.observedDailyDemand, rhs.observedDailyDemand, lhs, rhs)
    case .quantity:
      return compare(lhs.producedQuantity, rhs.producedQuantity, lhs, rhs)
    case .runs:
      return compare(Int64(lhs.runs), Int64(rhs.runs), lhs, rhs)
    case .duration:
      return compare(lhs.durationSeconds, rhs.durationSeconds, lhs, rhs)
    case .cost:
      return compare(lhsCosts.totalCost, rhsCosts.totalCost, lhs, rhs)
    case .revenue:
      return compare(lhsCosts.grossRevenue, rhsCosts.grossRevenue, lhs, rhs)
    case .salesTax:
      return compare(lhsCosts.salesTax, rhsCosts.salesTax, lhs, rhs)
    case .brokerFee:
      return compare(lhsCosts.brokerFee, rhsCosts.brokerFee, lhs, rhs)
    case .profit:
      return compare(lhsCosts.profit, rhsCosts.profit, lhs, rhs)
    case .dailyProfitPotential:
      return compare(
        ManufacturingOpportunityScenarioProjector.dailyProfitPotential(
          for: lhs,
          costs: lhsCosts
        ),
        ManufacturingOpportunityScenarioProjector.dailyProfitPotential(
          for: rhs,
          costs: rhsCosts
        ),
        lhs,
        rhs
      )
    case .roi:
      return compare(
        lhsCosts.returnOnInvestment,
        rhsCosts.returnOnInvestment,
        lhs,
        rhs
      )
    case .iskPerHour:
      return compare(lhsCosts.iskPerHour, rhsCosts.iskPerHour, lhs, rhs)
    case .onwardTransport:
      return compare(
        lhsCosts.onwardTransportCost,
        rhsCosts.onwardTransportCost,
        lhs,
        rhs
      )
    case .contractPrice:
      return compare(
        lhsCosts.contract?.unitPrice,
        rhsCosts.contract?.unitPrice,
        lhs,
        rhs
      )
    case .contractProfit:
      return compare(
        lhsCosts.contract?.profit,
        rhsCosts.contract?.profit,
        lhs,
        rhs
      )
    case .iskPerCubicMeter:
      return compare(
        lhsCosts.iskPerCubicMeter,
        rhsCosts.iskPerCubicMeter,
        lhs,
        rhs
      )
    case .materialEfficiency:
      return compare(
        lhs.displayedMaterialEfficiency.map(Int64.init),
        rhs.displayedMaterialEfficiency.map(Int64.init),
        lhs,
        rhs
      )
    case .timeEfficiency:
      return compare(
        lhs.displayedTimeEfficiency.map(Int64.init),
        rhs.displayedTimeEfficiency.map(Int64.init),
        lhs,
        rhs
      )
    case .group:
      return compareText(lhs.groupName, rhs.groupName, lhs, rhs)
    case .category:
      return compareText(lhs.categoryName, rhs.categoryName, lhs, rhs)
    }
  }

  private func compare(
    _ lhsValue: Double?,
    _ rhsValue: Double?,
    _ lhs: ManufacturingOpportunityRow,
    _ rhs: ManufacturingOpportunityRow
  ) -> Bool {
    switch (lhsValue, rhsValue) {
    case (let left?, let right?) where left != right:
      return direction == .ascending ? left < right : left > right
    case (_?, nil): return direction == .ascending
    case (nil, _?): return direction == .descending
    default: return byName(lhs, rhs)
    }
  }

  private func compare(
    _ lhsValue: Int64?,
    _ rhsValue: Int64?,
    _ lhs: ManufacturingOpportunityRow,
    _ rhs: ManufacturingOpportunityRow
  ) -> Bool {
    switch (lhsValue, rhsValue) {
    case (let left?, let right?) where left != right:
      return direction == .ascending ? left < right : left > right
    case (_?, nil): return direction == .ascending
    case (nil, _?): return direction == .descending
    default: return byName(lhs, rhs)
    }
  }

  private func compareText(
    _ lhsValue: String,
    _ rhsValue: String,
    _ lhs: ManufacturingOpportunityRow,
    _ rhs: ManufacturingOpportunityRow
  ) -> Bool {
    let comparison = lhsValue.localizedCaseInsensitiveCompare(rhsValue)
    guard comparison != .orderedSame else { return byName(lhs, rhs) }
    return direction == .ascending
      ? comparison == .orderedAscending
      : comparison == .orderedDescending
  }

  private func byName(
    _ lhs: ManufacturingOpportunityRow,
    _ rhs: ManufacturingOpportunityRow
  ) -> Bool {
    let comparison = lhs.productName.localizedCaseInsensitiveCompare(
      rhs.productName
    )
    if comparison != .orderedSame {
      return comparison == .orderedAscending
    }
    return lhs.productTypeID < rhs.productTypeID
  }
}

public struct ManufacturingOpportunityLogisticsProjection: Equatable, Sendable {
  public let cost: Double?
  public let legs: [LogisticsCostLeg]
  public let warnings: [DomainWarning]
  /// Home → Coalition amount contained in `cost` (Coalition route only).
  public let onwardTransportCost: Double?

  public init(
    cost: Double?,
    legs: [LogisticsCostLeg],
    warnings: [DomainWarning],
    onwardTransportCost: Double? = nil
  ) {
    self.cost = cost
    self.legs = legs
    self.warnings = warnings
    self.onwardTransportCost = onwardTransportCost
  }
}

public struct ManufacturingOpportunitySourcingLine: Identifiable, Equatable,
  Sendable
{
  public var id: Int64 { typeID }
  public let typeID: Int64
  public let name: String
  public let requiredQuantity: Int64
  public let factualWarehouseQuantity: Int64
  public let protectedQuantity: Int64
  public let reservedQuantity: Int64
  public let usableWarehouseQuantity: Int64
  public let fromWarehouse: Int64
  public let toBuy: Int64
  public let marketFilledQuantity: Int64
  public let weightedUnitPrice: Double?
  public let warehouseReplacementValue: Double?
  public let purchaseCashRequirement: Double?
  public let hasCompleteMarketCoverage: Bool
}

public struct ManufacturingOpportunityProcurementProjection: Equatable,
  Sendable
{
  public let lines: [ManufacturingOpportunitySourcingLine]
  public let warehouseReplacementValue: Double?
  public let purchaseCashRequirement: Double?

  public var totalQuantityToBuy: Int64 {
    lines.reduce(0) { partial, line in
      let (sum, overflow) = partial.addingReportingOverflow(line.toBuy)
      return overflow ? Int64.max : sum
    }
  }

  public var multibuyText: String {
    lines.filter { $0.toBuy > 0 }
      .sorted {
        $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
      }
      .map { "\($0.name) \($0.toBuy)" }
      .joined(separator: "\n")
  }
}

public struct ManufacturingOpportunityFacilityContext: Codable, Sendable {
  public let name: String
  public let materialMultiplier: Double
  public let timeMultiplier: Double
  public let jobCostMultiplier: Double
  public let facilityTaxRate: Double
  public let systemCostIndex: Double
  public let sccSurchargeRate: Double
  public let alphaSurchargeRate: Double
  public let needsReview: Bool

  public init(
    name: String,
    materialMultiplier: Double,
    timeMultiplier: Double,
    jobCostMultiplier: Double,
    facilityTaxRate: Double,
    systemCostIndex: Double,
    sccSurchargeRate: Double,
    alphaSurchargeRate: Double,
    needsReview: Bool = false
  ) {
    self.name = name
    self.materialMultiplier = materialMultiplier
    self.timeMultiplier = timeMultiplier
    self.jobCostMultiplier = jobCostMultiplier
    self.facilityTaxRate = facilityTaxRate
    self.systemCostIndex = systemCostIndex
    self.sccSurchargeRate = sccSurchargeRate
    self.alphaSurchargeRate = alphaSurchargeRate
    self.needsReview = needsReview
  }
}

public struct ManufacturingOpportunityMaterial: Identifiable, Codable,
  Sendable
{
  public var id: Int64 { typeID }
  public let typeID: Int64
  public let name: String
  /// Published SDE quantity before run, ME and facility modifiers. Older saved
  /// scans keep this unavailable and use an explicitly marked approximation
  /// when the owner changes ME without refreshing the scan.
  public var baseQuantityPerRun: Int64? = nil
  public let quantity: Int64
  public let quote: PriceQuote
  public let packagedVolumePerUnit: Double?
  /// Estimated cost of producing this input from its own materials instead
  /// of buying it; `nil` when it has no buildable recipe or a required value
  /// is unavailable, and on scans saved before this estimate existed.
  public var componentBuild: ManufacturingOpportunityComponentBuild? = nil
  /// Where the scan bought this input when several purchase locations were
  /// selected (owner decision 29.11.2026); `nil` for one location, a built
  /// input and older scans.
  public var purchaseAllocations: [PurchaseLocationAllocation]? = nil
}

/// A market the Hub opportunity scan buys from, with its route to the Home
/// Hub as in the Planner (owner decision 29.11.2026). `leg` and `marketID`
/// are both `nil` for the Home Hub itself, which needs no transport.
public struct ManufacturingOpportunityPurchaseSource: Codable, Equatable, Sendable {
  public let location: ProcurementLocation
  public let leg: HubTransportLeg?
  public let marketID: UUID?

  public init(location: ProcurementLocation, route: PlannerPurchaseRoute?) {
    self.location = location
    switch route {
    case .hub(let leg)?:
      self.leg = leg
      self.marketID = nil
    case .market(let id)?:
      self.leg = nil
      self.marketID = id
    case nil:
      self.leg = nil
      self.marketID = nil
    }
  }

  public var route: PlannerPurchaseRoute? {
    if let leg { return .hub(leg) }
    if let marketID { return .market(id: marketID) }
    return nil
  }
}

/// Self-build estimate of one direct input, resolved recursively down to
/// bought materials. Every intermediate node uses the cheaper of building and
/// buying at the Main Hub; installation and reaction job costs of the built
/// nodes use the same EIV formula as the final job.
public struct ManufacturingOpportunityComponentBuild: Codable, Equatable,
  Sendable
{
  /// Input quantity this estimate was resolved for.
  public let quantity: Int64
  /// Bought materials plus all intermediate installation/reaction job costs.
  public let totalCost: Double
  /// Share of `totalCost` that is installation or reaction job cost.
  public let installationCost: Double
  /// Packaged volume of every bought material; `nil` when one is unknown.
  public let purchaseVolume: Double?
  /// Number of nodes, including this input, that are built instead of bought.
  public let builtNodeCount: Int
  /// Bought materials of the whole build tree by type ID, for `quantity`.
  /// `nil` on scans saved before the shopping list existed.
  public var purchases: [Int64: Int64]? = nil

  public init(
    quantity: Int64,
    totalCost: Double,
    installationCost: Double,
    purchaseVolume: Double?,
    builtNodeCount: Int,
    purchases: [Int64: Int64]? = nil
  ) {
    self.quantity = quantity
    self.totalCost = totalCost
    self.installationCost = installationCost
    self.purchaseVolume = purchaseVolume
    self.builtNodeCount = builtNodeCount
    self.purchases = purchases
  }
}

public struct ManufacturingOpportunityRow: Identifiable, Codable, Sendable {
  public var id: Int64 { productTypeID }
  public let blueprintTypeID: Int64
  public let productTypeID: Int64
  public let productName: String
  public let categoryName: String
  public let groupName: String
  /// Missing only on legacy saved scans, which exclusively contained
  /// manufacturing rows.
  public var activityKind: BlueprintActivityDefinition.Kind? = nil
  public var metaGroupID: Int64? = nil
  public var techLevel: Int? = nil
  public let facilityName: String?
  public var facilityMaterialMultiplier: Double? = nil
  public var facilityTimeMultiplier: Double? = nil
  public var activityDurationSecondsPerRun: Int64? = nil
  public let runs: Int
  public let outputPerRun: Int64
  public let producedQuantity: Int64
  public let materialEfficiency: Int
  public let timeEfficiency: Int
  public let durationSeconds: Int64
  public let observedDailyDemand: Int64?
  public var previousDayDemand: Int64? = nil
  public var averageDailyDemand: Int64? = nil
  public var recordedDemandDayCount: Int? = nil
  public var demandChangeFromPreviousDayPercent: Double? = nil
  public let activeBuyDemand: Int64
  public let activeSellSupply: Int64
  public var materials: [ManufacturingOpportunityMaterial]
  public let materialCost: Double?
  public let installationCost: Double?
  public let productionCostBeforeBlueprintAndLogistics: Double?
  public let grossRevenue: Double?
  public let salesTax: Double?
  public let brokerFee: Double?
  public let netRevenue: Double?
  public let contributionProfit: Double?
  public let returnOnInvestment: Double?
  public let iskPerHour: Double?
  public let iskPerCubicMeter: Double?
  public let packagedVolumePerUnit: Double?
  public var warnings: [DomainWarning]

  public var effectiveActivityKind: BlueprintActivityDefinition.Kind {
    activityKind ?? .manufacturing
  }

  public var supportsBlueprintEfficiency: Bool {
    effectiveActivityKind == .manufacturing
  }

  public var displayedMaterialEfficiency: Int? {
    supportsBlueprintEfficiency ? materialEfficiency : nil
  }

  public var displayedTimeEfficiency: Int? {
    supportsBlueprintEfficiency ? timeEfficiency : nil
  }
}

public enum ManufacturingOpportunitySearchPolicy {
  public static let minimumQueryLength = 3

  public static func effectiveQuery(_ rawQuery: String) -> String? {
    let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.count >= minimumQueryLength else { return nil }
    return trimmed
  }

  public static func accepts(
    rawQuery: String,
    productName: String,
    groupName: String,
    categoryName: String
  ) -> Bool {
    accepts(
      effectiveQuery: effectiveQuery(rawQuery),
      productName: productName,
      groupName: groupName,
      categoryName: categoryName
    )
  }

  public static func accepts(
    effectiveQuery query: String?,
    productName: String,
    groupName: String,
    categoryName: String
  ) -> Bool {
    guard let query else { return true }
    return productName.localizedCaseInsensitiveContains(query)
      || groupName.localizedCaseInsensitiveContains(query)
      || categoryName.localizedCaseInsensitiveContains(query)
  }
}

public struct ManufacturingOpportunityDailyDemandRecord: Codable, Equatable,
  Sendable
{
  public let utcDay: Date
  public let observedAt: Date
  public let estimatedUnitsByType: [Int64: Int64]
  public let sourceSnapshotID: UUID

  public init(
    utcDay: Date,
    observedAt: Date,
    estimatedUnitsByType: [Int64: Int64],
    sourceSnapshotID: UUID
  ) {
    self.utcDay = utcDay
    self.observedAt = observedAt
    self.estimatedUnitsByType = estimatedUnitsByType
    self.sourceSnapshotID = sourceSnapshotID
  }

  public func estimatedUnits(for typeID: Int64) -> Int64? {
    estimatedUnitsByType[typeID]
  }
}

public struct ManufacturingOpportunityDailyDemandSummary: Equatable, Sendable {
  public let currentUnits: Int64?
  public let previousDayUnits: Int64?
  public let averageUnits: Int64?
  public let recordedDayCount: Int
  public let changeFromPreviousDayPercent: Double?
}

public struct ManufacturingOpportunityDemandSnapshot: Codable, Equatable,
  Sendable
{
  public static let methodVersion =
    "exact-hub-rolling-24h-surviving-order-depletion-daily-history-v3"
  public static let minimumRateObservationDuration: TimeInterval = 30 * 60

  public let regionID: Int64
  public let locationID: Int64
  public let utcDay: Date
  public let firstObservedAt: Date
  public let lastObservedAt: Date
  public let sampleCount: Int
  public let comparedOrderCount: Int
  public let decreasedOrderCount: Int
  public let comparedOrderCountByType: [Int64: Int]?
  public let observedUnitsByType: [Int64: Int64]
  public let dailyHistory: [ManufacturingOpportunityDailyDemandRecord]?
  public let source: SourceIdentity

  public init(
    regionID: Int64,
    locationID: Int64,
    utcDay: Date,
    firstObservedAt: Date,
    lastObservedAt: Date,
    sampleCount: Int,
    comparedOrderCount: Int,
    decreasedOrderCount: Int,
    comparedOrderCountByType: [Int64: Int]? = nil,
    observedUnitsByType: [Int64: Int64],
    dailyHistory: [ManufacturingOpportunityDailyDemandRecord]? = nil,
    source: SourceIdentity
  ) {
    self.regionID = regionID
    self.locationID = locationID
    self.utcDay = utcDay
    self.firstObservedAt = firstObservedAt
    self.lastObservedAt = lastObservedAt
    self.sampleCount = sampleCount
    self.comparedOrderCount = comparedOrderCount
    self.decreasedOrderCount = decreasedOrderCount
    self.comparedOrderCountByType = comparedOrderCountByType
    self.observedUnitsByType = observedUnitsByType
    self.dailyHistory = dailyHistory
    self.source = source
  }

  public func observedUnits(for typeID: Int64) -> Int64? {
    guard sampleCount >= 2,
      (comparedOrderCountByType?[typeID, default: 0] ?? 0) > 0
    else { return nil }
    return observedUnitsByType[typeID, default: 0]
  }

  public var observationDuration: TimeInterval {
    max(0, lastObservedAt.timeIntervalSince(firstObservedAt))
  }

  /// Normalizes the observed exact-hub lower bound to a 24-hour rate. A short
  /// manual rescan cannot create a misleading daily extrapolation.
  public func estimatedDailyUnits(for typeID: Int64) -> Double? {
    guard let observed = observedUnits(for: typeID),
      observationDuration >= Self.minimumRateObservationDuration
    else { return nil }
    let rate =
      Double(observed) * (24 * 60 * 60) / observationDuration
    return rate.isFinite && rate >= 0 ? rate : nil
  }

  public func dailySummary(
    for typeID: Int64
  ) -> ManufacturingOpportunityDailyDemandSummary {
    let currentUnits = Self.roundedDailyUnits(
      estimatedDailyUnits(for: typeID)
    )
    let records = (dailyHistory ?? []).sorted { $0.utcDay < $1.utcDay }
    let previousDay = utcDay.addingTimeInterval(-24 * 60 * 60)
    let previousUnits = records.first(where: { $0.utcDay == previousDay })?
      .estimatedUnits(for: typeID)
    let knownDailyUnits = records.compactMap { $0.estimatedUnits(for: typeID) }
    let averageUnits: Int64?
    if knownDailyUnits.isEmpty {
      averageUnits = nil
    } else {
      let average =
        knownDailyUnits.reduce(0.0) { $0 + Double($1) }
        / Double(knownDailyUnits.count)
      averageUnits = Self.roundedDailyUnits(average)
    }
    let changePercent: Double?
    if let currentUnits, let previousUnits {
      if previousUnits > 0 {
        let value =
          (Double(currentUnits) - Double(previousUnits))
          / Double(previousUnits) * 100
        changePercent = value.isFinite ? value : nil
      } else {
        changePercent = currentUnits == 0 ? 0 : nil
      }
    } else {
      changePercent = nil
    }
    return ManufacturingOpportunityDailyDemandSummary(
      currentUnits: currentUnits,
      previousDayUnits: previousUnits,
      averageUnits: averageUnits,
      recordedDayCount: knownDailyUnits.count,
      changeFromPreviousDayPercent: changePercent
    )
  }

  fileprivate func dailyRecord() -> ManufacturingOpportunityDailyDemandRecord? {
    guard observationDuration >= Self.minimumRateObservationDuration,
      let comparedOrderCountByType
    else { return nil }
    let values = comparedOrderCountByType.keys.reduce(
      into: [Int64: Int64]()
    ) { result, typeID in
      if let units = Self.roundedDailyUnits(estimatedDailyUnits(for: typeID)) {
        result[typeID] = units
      }
    }
    guard !values.isEmpty else { return nil }
    return ManufacturingOpportunityDailyDemandRecord(
      utcDay: utcDay,
      observedAt: lastObservedAt,
      estimatedUnitsByType: values,
      sourceSnapshotID: source.snapshotID
    )
  }

  fileprivate func withDailyHistory(
    _ history: [ManufacturingOpportunityDailyDemandRecord]?
  ) -> ManufacturingOpportunityDemandSnapshot {
    ManufacturingOpportunityDemandSnapshot(
      regionID: regionID,
      locationID: locationID,
      utcDay: utcDay,
      firstObservedAt: firstObservedAt,
      lastObservedAt: lastObservedAt,
      sampleCount: sampleCount,
      comparedOrderCount: comparedOrderCount,
      decreasedOrderCount: decreasedOrderCount,
      comparedOrderCountByType: comparedOrderCountByType,
      observedUnitsByType: observedUnitsByType,
      dailyHistory: history,
      source: source
    )
  }

  private static func roundedDailyUnits(_ rate: Double?) -> Int64? {
    guard let rate, rate.isFinite, rate >= 0, rate <= Double(Int64.max) else {
      return nil
    }
    return Int64(rate.rounded())
  }
}

public struct ManufacturingOpportunityDemandLedger: Codable, Equatable,
  Sendable
{
  public static let schemaVersion = 4
  private static let rollingWindow: TimeInterval = 24 * 60 * 60
  private static let maximumComparisonGap: TimeInterval = 24 * 60 * 60
  private static let retainedDailyHistoryCount = 30

  private struct OrderBaseline: Codable, Equatable, Sendable {
    let typeID: Int64
    let locationID: Int64
    let side: MarketOrderSide
    let volumeRemaining: Int64
  }

  private struct DemandInterval: Codable, Equatable, Sendable {
    let firstObservedAt: Date
    let lastObservedAt: Date
    let comparedOrderCount: Int
    let decreasedOrderCount: Int
    let comparedOrderCountByType: [Int64: Int]
    let observedUnitsByType: [Int64: Int64]
  }

  public let version: Int
  public private(set) var demand: ManufacturingOpportunityDemandSnapshot?
  private var previousOrdersByID: [Int64: OrderBaseline]
  private var previousSourceSnapshotID: UUID?
  private var previousObservedAt: Date?
  private var intervals: [DemandInterval]

  public var baselineOrderCount: Int { previousOrdersByID.count }

  public init() {
    version = Self.schemaVersion
    demand = nil
    previousOrdersByID = [:]
    previousSourceSnapshotID = nil
    previousObservedAt = nil
    intervals = []
  }

  @discardableResult
  public mutating func observe(
    _ market: MarketOrderSnapshot
  ) -> ManufacturingOpportunityDemandSnapshot {
    observe(market, cancellationCheck: {})
  }

  @discardableResult
  public mutating func observe(
    _ market: MarketOrderSnapshot,
    cancellationCheck: () throws -> Void
  ) rethrows -> ManufacturingOpportunityDemandSnapshot {
    try cancellationCheck()
    if previousSourceSnapshotID == market.source.snapshotID,
      let demand
    {
      return demand
    }

    let currentOrders = try Self.compactOrders(
      in: market,
      cancellationCheck: cancellationCheck
    )
    let comparisonGap = previousObservedAt.map {
      market.capturedAt.timeIntervalSince($0)
    }
    let scopeChanged =
      demand.map {
        $0.regionID != market.regionID
          || $0.locationID != market.locationID
      } ?? true
    let mustReset =
      scopeChanged
      || previousOrdersByID.isEmpty
      || comparisonGap == nil
      || comparisonGap.map { $0 <= 0 || $0 > Self.maximumComparisonGap }
        == true

    if mustReset {
      let initial = ManufacturingOpportunityDemandSnapshot(
        regionID: market.regionID,
        locationID: market.locationID,
        utcDay: Self.utcDay(containing: market.capturedAt),
        firstObservedAt: market.capturedAt,
        lastObservedAt: market.capturedAt,
        sampleCount: 1,
        comparedOrderCount: 0,
        decreasedOrderCount: 0,
        comparedOrderCountByType: [:],
        observedUnitsByType: [:],
        source: market.source
      )
      let history = Self.updatedDailyHistory(
        existing: scopeChanged ? [] : demand?.dailyHistory ?? [],
        snapshots: scopeChanged ? [] : [demand].compactMap { $0 },
        currentUTCDay: initial.utcDay
      )
      let initialWithHistory = initial.withDailyHistory(history)
      demand = initialWithHistory
      previousOrdersByID = currentOrders
      previousSourceSnapshotID = market.source.snapshotID
      previousObservedAt = market.capturedAt
      intervals = []
      return initialWithHistory
    }

    var intervalVolumes: [Int64: Int64] = [:]
    var intervalComparedByType: [Int64: Int] = [:]
    var intervalCompared = 0
    var intervalDecreased = 0
    var processedOrderCount = 0
    for (orderID, current) in currentOrders {
      processedOrderCount += 1
      if processedOrderCount.isMultiple(of: 2_048) {
        try cancellationCheck()
      }
      guard let previous = previousOrdersByID[orderID],
        previous.typeID == current.typeID,
        previous.locationID == current.locationID,
        previous.side == current.side
      else { continue }
      intervalCompared = Self.saturatedAdd(intervalCompared, 1)
      intervalComparedByType[current.typeID] = Self.saturatedAdd(
        intervalComparedByType[current.typeID, default: 0],
        1
      )
      guard current.volumeRemaining < previous.volumeRemaining else {
        continue
      }
      intervalDecreased = Self.saturatedAdd(intervalDecreased, 1)
      let delta = previous.volumeRemaining - current.volumeRemaining
      intervalVolumes[current.typeID] = Self.saturatedAdd(
        intervalVolumes[current.typeID, default: 0],
        delta
      )
    }
    try cancellationCheck()

    let interval = DemandInterval(
      firstObservedAt: previousObservedAt ?? market.capturedAt,
      lastObservedAt: market.capturedAt,
      comparedOrderCount: intervalCompared,
      decreasedOrderCount: intervalDecreased,
      comparedOrderCountByType: intervalComparedByType,
      observedUnitsByType: intervalVolumes
    )
    let cutoff = market.capturedAt.addingTimeInterval(-Self.rollingWindow)
    var acceptedIntervals = intervals.filter {
      $0.firstObservedAt >= cutoff && $0.lastObservedAt <= market.capturedAt
    }
    acceptedIntervals.append(interval)
    let aggregate = Self.aggregate(acceptedIntervals)
    let updated = ManufacturingOpportunityDemandSnapshot(
      regionID: market.regionID,
      locationID: market.locationID,
      utcDay: Self.utcDay(containing: market.capturedAt),
      firstObservedAt: aggregate.firstObservedAt,
      lastObservedAt: market.capturedAt,
      sampleCount: Self.saturatedAdd(acceptedIntervals.count, 1),
      comparedOrderCount: aggregate.comparedOrderCount,
      decreasedOrderCount: aggregate.decreasedOrderCount,
      comparedOrderCountByType: aggregate.comparedOrderCountByType,
      observedUnitsByType: aggregate.observedUnitsByType,
      source: market.source
    )
    let history = Self.updatedDailyHistory(
      existing: demand?.dailyHistory ?? [],
      snapshots: [demand, updated].compactMap { $0 },
      currentUTCDay: updated.utcDay
    )
    let updatedWithHistory = updated.withDailyHistory(history)
    demand = updatedWithHistory
    previousOrdersByID = currentOrders
    previousSourceSnapshotID = market.source.snapshotID
    previousObservedAt = market.capturedAt
    intervals = acceptedIntervals
    return updatedWithHistory
  }

  private static func updatedDailyHistory(
    existing: [ManufacturingOpportunityDailyDemandRecord],
    snapshots: [ManufacturingOpportunityDemandSnapshot],
    currentUTCDay: Date
  ) -> [ManufacturingOpportunityDailyDemandRecord] {
    var recordsByDay: [Date: ManufacturingOpportunityDailyDemandRecord] = [:]
    for record in existing {
      if let previous = recordsByDay[record.utcDay],
        previous.observedAt > record.observedAt
      {
        continue
      }
      recordsByDay[record.utcDay] = record
    }
    for snapshot in snapshots {
      guard let record = snapshot.dailyRecord() else { continue }
      if let previous = recordsByDay[record.utcDay],
        previous.observedAt > record.observedAt
      {
        continue
      }
      recordsByDay[record.utcDay] = record
    }
    let earliestRetainedDay = currentUTCDay.addingTimeInterval(
      -Double(Self.retainedDailyHistoryCount - 1) * 24 * 60 * 60
    )
    return recordsByDay.values
      .filter {
        $0.utcDay >= earliestRetainedDay && $0.utcDay <= currentUTCDay
      }
      .sorted { $0.utcDay < $1.utcDay }
      .suffix(Self.retainedDailyHistoryCount)
      .map { $0 }
  }

  private static func aggregate(
    _ intervals: [DemandInterval]
  ) -> (
    firstObservedAt: Date,
    comparedOrderCount: Int,
    decreasedOrderCount: Int,
    comparedOrderCountByType: [Int64: Int],
    observedUnitsByType: [Int64: Int64]
  ) {
    var compared = 0
    var decreased = 0
    var comparedByType: [Int64: Int] = [:]
    var unitsByType: [Int64: Int64] = [:]
    for interval in intervals {
      compared = saturatedAdd(compared, interval.comparedOrderCount)
      decreased = saturatedAdd(decreased, interval.decreasedOrderCount)
      for (typeID, count) in interval.comparedOrderCountByType {
        comparedByType[typeID] = saturatedAdd(
          comparedByType[typeID, default: 0],
          count
        )
      }
      for (typeID, units) in interval.observedUnitsByType {
        unitsByType[typeID] = saturatedAdd(
          unitsByType[typeID, default: 0],
          units
        )
      }
    }
    return (
      firstObservedAt: intervals.first?.firstObservedAt ?? .distantPast,
      comparedOrderCount: compared,
      decreasedOrderCount: decreased,
      comparedOrderCountByType: comparedByType,
      observedUnitsByType: unitsByType
    )
  }

  private static func compactOrders(
    in market: MarketOrderSnapshot,
    cancellationCheck: () throws -> Void
  ) rethrows -> [Int64: OrderBaseline] {
    var result: [Int64: OrderBaseline] = [:]
    result.reserveCapacity(
      market.ordersByType.values.reduce(0) { $0 + $1.count }
    )
    var processedOrderCount = 0
    for orders in market.ordersByType.values {
      for order in orders {
        processedOrderCount += 1
        if processedOrderCount.isMultiple(of: 2_048) {
          try cancellationCheck()
        }
        guard
          let compact = compactOrder(
            order,
            exactLocationID: market.locationID
          )
        else { continue }
        result[order.id] = compact
      }
    }
    try cancellationCheck()
    return result
  }

  private static func compactOrder(
    _ order: MarketOrder,
    exactLocationID: Int64
  ) -> OrderBaseline? {
    guard order.locationID == exactLocationID,
      order.price.isFinite,
      order.price > 0,
      order.volumeRemaining > 0
    else { return nil }
    return OrderBaseline(
      typeID: order.typeID,
      locationID: order.locationID,
      side: order.side,
      volumeRemaining: order.volumeRemaining
    )
  }

  private enum CodingKeys: String, CodingKey {
    case version = "v"
    case demand = "d"
    case orders = "o"
    case sourceSnapshotID = "s"
    case previousObservedAt = "p"
    case intervals = "i"
  }

  private enum LegacyCodingKeys: String, CodingKey {
    case version
    case demand
    case previousOrdersByID
    case previousSourceSnapshotID
  }

  public init(from decoder: any Decoder) throws {
    if let compact = try? decoder.container(keyedBy: CodingKeys.self),
      compact.contains(.version)
    {
      let decodedVersion = try compact.decode(Int.self, forKey: .version)
      guard (2...Self.schemaVersion).contains(decodedVersion) else {
        throw DecodingError.dataCorruptedError(
          forKey: .version,
          in: compact,
          debugDescription: "Unsupported demand-ledger version."
        )
      }
      version = Self.schemaVersion
      demand = try compact.decodeIfPresent(
        ManufacturingOpportunityDemandSnapshot.self,
        forKey: .demand
      )
      previousSourceSnapshotID = try compact.decodeIfPresent(
        UUID.self,
        forKey: .sourceSnapshotID
      )
      previousObservedAt =
        try compact.decodeIfPresent(
          Date.self,
          forKey: .previousObservedAt
        ) ?? demand?.lastObservedAt
      intervals =
        decodedVersion >= 3
        ? try compact.decodeIfPresent(
          [DemandInterval].self,
          forKey: .intervals
        ) ?? [] : []
      var decodedOrders: [Int64: OrderBaseline] = [:]
      var rows = try compact.nestedUnkeyedContainer(forKey: .orders)
      while !rows.isAtEnd {
        var row = try rows.nestedUnkeyedContainer()
        let orderID = try row.decode(Int64.self)
        let typeID = try row.decode(Int64.self)
        let locationID = try row.decode(Int64.self)
        let sideValue = try row.decode(UInt8.self)
        guard let side = Self.side(encodedAs: sideValue) else {
          throw DecodingError.dataCorruptedError(
            in: row,
            debugDescription: "Invalid compact market-order side."
          )
        }
        let volumeRemaining = try row.decode(Int64.self)
        decodedOrders[orderID] = OrderBaseline(
          typeID: typeID,
          locationID: locationID,
          side: side,
          volumeRemaining: volumeRemaining
        )
      }
      previousOrdersByID = decodedOrders
      return
    }

    let legacy = try decoder.container(keyedBy: LegacyCodingKeys.self)
    let legacyVersion = try legacy.decode(Int.self, forKey: .version)
    guard legacyVersion == 1 else {
      throw DecodingError.dataCorruptedError(
        forKey: .version,
        in: legacy,
        debugDescription: "Unsupported demand-ledger version."
      )
    }
    version = Self.schemaVersion
    demand = try legacy.decodeIfPresent(
      ManufacturingOpportunityDemandSnapshot.self,
      forKey: .demand
    )
    previousOrdersByID = try legacy.decode(
      [Int64: OrderBaseline].self,
      forKey: .previousOrdersByID
    )
    previousSourceSnapshotID = try legacy.decodeIfPresent(
      UUID.self,
      forKey: .previousSourceSnapshotID
    )
    previousObservedAt = demand?.lastObservedAt
    intervals = []
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(Self.schemaVersion, forKey: .version)
    try container.encodeIfPresent(demand, forKey: .demand)
    try container.encodeIfPresent(
      previousSourceSnapshotID,
      forKey: .sourceSnapshotID
    )
    try container.encodeIfPresent(
      previousObservedAt,
      forKey: .previousObservedAt
    )
    try container.encode(intervals, forKey: .intervals)
    var rows = container.nestedUnkeyedContainer(forKey: .orders)
    for (orderID, order) in previousOrdersByID {
      var row = rows.nestedUnkeyedContainer()
      try row.encode(orderID)
      try row.encode(order.typeID)
      try row.encode(order.locationID)
      try row.encode(Self.encodedSide(order.side))
      try row.encode(order.volumeRemaining)
    }
  }

  private static func encodedSide(_ side: MarketOrderSide) -> UInt8 {
    switch side {
    case .buy: 0
    case .sell: 1
    }
  }

  private static func side(encodedAs value: UInt8) -> MarketOrderSide? {
    switch value {
    case 0: .buy
    case 1: .sell
    default: nil
    }
  }

  private static func utcDay(containing date: Date) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar.startOfDay(for: date)
  }

  private static func saturatedAdd(_ lhs: Int, _ rhs: Int) -> Int {
    let (sum, overflow) = lhs.addingReportingOverflow(rhs)
    return overflow ? Int.max : sum
  }

  private static func saturatedAdd(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    let (sum, overflow) = lhs.addingReportingOverflow(rhs)
    return overflow ? Int64.max : sum
  }
}

public enum ManufacturingOpportunityAutomaticRefreshPolicy {
  public static let minimumInterval: TimeInterval = 6 * 60 * 60
  public static let startupDelay: TimeInterval = 15

  /// Hub order books live only in memory, so a session without a loaded
  /// Main-Hub order book (`hasSessionMarket == false`) is due right after the
  /// startup delay even when the saved scan is inside the reuse window.
  public static func shouldRefresh(
    lastObservedAt: Date?,
    hasSessionMarket: Bool = true,
    now: Date = .now
  ) -> Bool {
    guard hasSessionMarket, let lastObservedAt else { return true }
    return now.timeIntervalSince(lastObservedAt) >= minimumInterval
  }

  public static func nextAutomaticRunAt(
    lastObservedAt: Date?,
    hasSessionMarket: Bool = true,
    now: Date = .now
  ) -> Date {
    let startupBoundary = now.addingTimeInterval(startupDelay)
    guard hasSessionMarket, let lastObservedAt else { return startupBoundary }
    return max(
      startupBoundary,
      lastObservedAt.addingTimeInterval(minimumInterval)
    )
  }
}

public struct ManufacturingOpportunityCoverage: Codable, Equatable, Sendable {
  public let completeManufacturingDefinitionCount: Int
  /// Missing on legacy saved scans created before reactions were included.
  public var completeReactionDefinitionCount: Int? = nil
  public let mainHubActiveOrderTypeCount: Int
  public let candidateCount: Int
  public let candidatesWithSellOrders: Int
  public let candidatesWithBuyOrders: Int

  public init(
    completeManufacturingDefinitionCount: Int,
    completeReactionDefinitionCount: Int? = nil,
    mainHubActiveOrderTypeCount: Int,
    candidateCount: Int,
    candidatesWithSellOrders: Int,
    candidatesWithBuyOrders: Int
  ) {
    self.completeManufacturingDefinitionCount =
      completeManufacturingDefinitionCount
    self.completeReactionDefinitionCount = completeReactionDefinitionCount
    self.mainHubActiveOrderTypeCount = mainHubActiveOrderTypeCount
    self.candidateCount = candidateCount
    self.candidatesWithSellOrders = candidatesWithSellOrders
    self.candidatesWithBuyOrders = candidatesWithBuyOrders
  }
}

/// Market role whose sales an opportunity scan evaluates. Materials are always
/// bought at the Main Hub; only the sale market, fees and route differ.
public enum OpportunityHubRole: String, Codable, CaseIterable, Sendable {
  case main
  case home
  case coalition

  /// Stable file prefix. `main` keeps the historical `main-hub` file names.
  public var storageFilePrefix: String {
    switch self {
    case .main: "main-hub"
    case .home: "home-hub"
    case .coalition: "coalition-hub"
    }
  }

  /// Settings key for this role. `main` keeps the historical key unchanged;
  /// other roles insert their name after the first key component, for
  /// example `market-opportunities.home.filter.search-text`.
  public func storageKey(_ mainKey: String) -> String {
    guard self != .main else { return mainKey }
    guard let dot = mainKey.firstIndex(of: ".") else {
      return "\(mainKey).\(rawValue)"
    }
    return "\(mainKey[..<dot]).\(rawValue)\(mainKey[dot...])"
  }

  public var demandFileName: String { "\(storageFilePrefix)-demand.json" }
  public var opportunitiesFileName: String {
    "\(storageFilePrefix)-opportunities.json"
  }
}

/// Runs the Home and Coalition analyses of a Main-Hub scan at the same time
/// (owner decision 2026-11-05, ANALYSE_2026-11-02 G10). Each role keeps its
/// own state and stores and needs from the other only its configuration. A
/// cancellation stops both. Returns how long each role took.
public enum SecondaryHubScan {
  public static let roles: [OpportunityHubRole] = [.home, .coalition]

  public static func run(
    _ analyze: @escaping @Sendable (OpportunityHubRole) async throws -> Void
  ) async throws -> [OpportunityHubRole: Duration] {
    try await withThrowingTaskGroup(
      of: (OpportunityHubRole, Duration).self
    ) { group in
      for role in roles {
        group.addTask {
          let duration = try await ContinuousClock().measure {
            try await analyze(role)
          }
          return (role, duration)
        }
      }
      var durations: [OpportunityHubRole: Duration] = [:]
      for try await (role, duration) in group {
        durations[role] = duration
      }
      return durations
    }
  }
}

/// Frozen basis for the Home → Coalition transport of a Coalition-Hub scan.
/// Costs depend on each row's output and revenue, so the basis is stored and
/// the amount is derived per row (HUB_CHANCEN_PLAN P6).
public enum OpportunityCoalitionTransportBasis: Codable, Sendable {
  /// Courier contract with the Profile rate and contract-volume limit.
  case courier(
    homeHub: ProcurementLocation,
    coalitionHub: ProcurementLocation,
    iskPerCubicMeter: Double,
    maximumContractVolumeM3: Double
  )
  /// Jump Freighter cargo flight; isotope prices come from the Main Hub.
  case jumpFreighter(
    homeHub: ProcurementLocation,
    configuration: JumpFreighterLogisticsConfiguration,
    route: JumpRouteSnapshot,
    isotopeMarket: MarketOrderSnapshot
  )
  /// Jump Freighter service with user-entered prices for the Home →
  /// Coalition leg (owner request 27.10.2026): volume plus collateral
  /// charge, without rounding.
  case jumpFreighterService(
    homeHub: ProcurementLocation,
    coalitionHub: ProcurementLocation,
    rate: JumpFreighterServiceRate
  )
  /// Contract prices resolved from the logistics settings: matching Jump
  /// Freighter service routes, a fallback with a notice, or the bundled
  /// charge mode (owner decisions 28.11.2026).
  case contract(
    homeHub: ProcurementLocation,
    coalitionHub: ProcurementLocation,
    pricing: LogisticsContractPricing
  )
  /// No usable transport; profit stays unavailable.
  case unavailable(homeHub: ProcurementLocation?, code: String, message: String)

  public var homeHub: ProcurementLocation? {
    switch self {
    case .courier(let homeHub, _, _, _): homeHub
    case .jumpFreighterService(let homeHub, _, _): homeHub
    case .contract(let homeHub, _, _): homeHub
    case .jumpFreighter(let homeHub, _, _, _): homeHub
    case .unavailable(let homeHub, _, _): homeHub
    }
  }

  /// Home → Coalition cost for one row's complete output.
  public func transport(
    for row: ManufacturingOpportunityRow
  ) -> (cost: Double?, warnings: [DomainWarning]) {
    let selfJumps =
      row.categoryName.localizedCaseInsensitiveCompare("Ship") == .orderedSame
      && JumpRouteClass(groupName: row.groupName) != nil
    let cargo = [
      LogisticsCargoItem(
        typeID: row.productTypeID,
        quantity: row.producedQuantity,
        collateral: row.grossRevenue,
        packagedVolumePerUnit: row.packagedVolumePerUnit
      )
    ]
    switch self {
    case .unavailable(_, let code, let message):
      return (nil, [DomainWarning(code: code, message: message, severity: .blocking)])
    case .courier(let homeHub, let coalitionHub, let rate, let maximumVolume):
      if selfJumps {
        return (
          nil,
          [
            DomainWarning(
              code: "capital-self-jump.disabled",
              message:
                "At least one produced capital must self-jump from the Home Hub to the Coalition Hub. Enable jump logistics to calculate its DOTLAN route and fuel; the hull is not treated as courier cargo.",
              severity: .blocking
            )
          ]
        )
      }
      let result = LogisticsCostCalculator.calculateLegs(
        kind: .outboundProducts,
        origin: homeHub.name,
        destination: coalitionHub.name,
        cargo: cargo,
        iskPerCubicMeter: rate,
        maximumContractVolumeM3: maximumVolume
      )
      guard !result.warnings.contains(where: { $0.severity == .blocking })
      else { return (nil, result.warnings) }
      let total = result.legs.reduce(0) { $0 + $1.roundedCharge }
      return total.isFinite && total >= 0 ? (total, result.warnings) : (nil, result.warnings)
    case .jumpFreighterService(let homeHub, let coalitionHub, let rate):
      if selfJumps {
        return (
          nil,
          [
            DomainWarning(
              code: "capital-self-jump.contract-leg",
              message:
                "At least one produced capital must self-jump from the Home Hub to the Coalition Hub. The Home → Coalition leg uses a Jump Freighter service, so the hull is not treated as service cargo.",
              severity: .blocking
            )
          ]
        )
      }
      guard let iskPerCubicMeter = rate.effectiveISKPerCubicMeter,
        let collateralRate = rate.effectiveCollateralRate,
        let maximumVolume = rate.effectiveMaximumContractVolumeM3
      else {
        return (
          nil,
          [
            DomainWarning(
              code: "logistics.jf-service-rate-missing",
              message:
                "The Jump Freighter service prices of this leg are incomplete in the logistics settings.",
              severity: .blocking
            )
          ]
        )
      }
      let result = LogisticsCostCalculator.calculateLegs(
        kind: .outboundProducts,
        origin: homeHub.name,
        destination: coalitionHub.name,
        cargo: cargo,
        pricing: LogisticsContractPricing(
          iskPerCubicMeter: iskPerCubicMeter,
          maximumContractVolumeM3: maximumVolume,
          collateralRate: collateralRate,
          provider: .jumpFreighterService
        )
      )
      guard !result.warnings.contains(where: { $0.severity == .blocking })
      else { return (nil, result.warnings) }
      let total = result.legs.reduce(0) { $0 + $1.roundedCharge }
      return total.isFinite && total >= 0 ? (total, result.warnings) : (nil, result.warnings)
    case .contract(let homeHub, let coalitionHub, let pricing):
      if selfJumps {
        return (
          nil,
          [
            pricing.provider == .profileCourier
              ? DomainWarning(
                code: "capital-self-jump.disabled",
                message:
                  "At least one produced capital must self-jump from the Home Hub to the Coalition Hub. Enable jump logistics to calculate its DOTLAN route and fuel; the hull is not treated as courier cargo.",
                severity: .blocking
              )
              : DomainWarning(
                code: "capital-self-jump.contract-leg",
                message:
                  "At least one produced capital must self-jump from the Home Hub to the Coalition Hub. The Home → Coalition leg uses a Jump Freighter service, so the hull is not treated as service cargo.",
                severity: .blocking
              )
          ]
        )
      }
      let result = LogisticsCostCalculator.calculateLegs(
        kind: .outboundProducts,
        origin: homeHub.name,
        destination: coalitionHub.name,
        cargo: cargo,
        pricing: pricing
      )
      guard !result.warnings.contains(where: { $0.severity == .blocking })
      else { return (nil, result.warnings) }
      let total = result.legs.reduce(0) { $0 + $1.roundedCharge }
      return total.isFinite && total >= 0 ? (total, result.warnings) : (nil, result.warnings)
    case .jumpFreighter(_, let configuration, let route, let isotopeMarket):
      if selfJumps {
        return (
          nil,
          [
            DomainWarning(
              code: "capital-self-jump.opportunity-unsupported",
              message:
                "This capital self-jumps to the Coalition Hub. Its hull-specific DOTLAN route and fuel are calculated in the Planner; the opportunity list keeps its transport and profit unavailable.",
              severity: .blocking
            )
          ]
        )
      }
      let result = JumpFreighterLogisticsCalculator.calculate(
        configuration: configuration,
        route: route,
        cargo: cargo,
        mainHubMarket: PreparedMarketOrderBook(snapshot: isotopeMarket)
      )
      switch result.status {
      case .notRequired:
        return (0, result.warnings)
      case .calculated:
        return (result.breakdown?.totalCost, result.warnings)
      default:
        return (nil, result.warnings)
      }
    }
  }
}

public struct ManufacturingOpportunitySnapshot: Identifiable, Codable,
  Sendable
{
  public let id: UUID
  public let createdAt: Date
  public let settings: ManufacturingOpportunitySettings
  /// Procurement hub for every material purchase.
  public let mainHub: ProcurementLocation
  /// `nil` for Main-Hub scans, including every snapshot saved before roles.
  public let hubRole: OpportunityHubRole?
  /// Sale hub of a Home- or Coalition-Hub scan; `nil` means the Main Hub.
  public let saleHub: ProcurementLocation?
  /// Home → Coalition transport basis of a Coalition-Hub scan.
  public let coalitionTransport: OpportunityCoalitionTransportBasis?
  public let productionWarehouseScope: ProductionWarehouseScope
  public let logisticsConfiguration: LogisticsConfiguration?
  public let rows: [ManufacturingOpportunityRow]
  public let coverage: ManufacturingOpportunityCoverage
  public let demand: ManufacturingOpportunityDemandSnapshot?
  public let sdeSource: SourceIdentity
  public let marketSource: SourceIdentity
  public let warnings: [DomainWarning]
  /// `true` when the scan resolved self-build estimates for its inputs;
  /// `nil` on scans saved before that estimate existed.
  public var componentBuildsResolved: Bool? = nil
  /// Names of the bought materials inside self-build estimates, stored once
  /// per scan instead of in every row.
  public var componentPurchaseNames: [Int64: String]? = nil
  /// SDE group of every direct input and bought raw material, stored once
  /// per scan so the shopping list can be grouped. `nil` on older scans.
  public var materialGroupNames: [Int64: String]? = nil
  /// Purchase locations of the Planner the scan priced materials at (owner
  /// decision 29.11.2026); `nil` when only the Main Hub was used.
  public var purchaseSources: [ManufacturingOpportunityPurchaseSource]? = nil

  public init(
    id: UUID = UUID(),
    createdAt: Date = .now,
    settings: ManufacturingOpportunitySettings,
    mainHub: ProcurementLocation,
    productionWarehouseScope: ProductionWarehouseScope,
    logisticsConfiguration: LogisticsConfiguration? = nil,
    rows: [ManufacturingOpportunityRow],
    coverage: ManufacturingOpportunityCoverage,
    demand: ManufacturingOpportunityDemandSnapshot? = nil,
    sdeSource: SourceIdentity,
    marketSource: SourceIdentity,
    warnings: [DomainWarning],
    hubRole: OpportunityHubRole? = nil,
    saleHub: ProcurementLocation? = nil,
    coalitionTransport: OpportunityCoalitionTransportBasis? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.settings = settings
    self.mainHub = mainHub
    self.hubRole = hubRole
    self.saleHub = saleHub
    self.coalitionTransport = coalitionTransport
    self.productionWarehouseScope = productionWarehouseScope
    self.logisticsConfiguration = logisticsConfiguration
    self.rows = rows
    self.coverage = coverage
    self.demand = demand
    self.sdeSource = sdeSource
    self.marketSource = marketSource
    self.warnings = warnings
  }

  public var resolvedHubRole: OpportunityHubRole { hubRole ?? .main }
  public var resolvedSaleHub: ProcurementLocation { saleHub ?? mainHub }

  /// Row-independent route. Coalition needs the row for its onward cost, so
  /// this property reports that transport as unavailable; use
  /// `saleRoute(for:)` for projections.
  public var defaultSaleRoute: ManufacturingOpportunitySaleRoute {
    switch resolvedHubRole {
    case .main: .mainHubRoundTrip
    case .home: .homeHub(resolvedSaleHub)
    case .coalition:
      .coalitionHub(
        homeHub: coalitionTransport?.homeHub ?? resolvedSaleHub,
        onwardTransportCost: nil
      )
    }
  }

  /// Logistics route for one (possibly re-projected) row.
  public func saleRoute(
    for row: ManufacturingOpportunityRow
  ) -> ManufacturingOpportunitySaleRoute {
    guard resolvedHubRole == .coalition else { return defaultSaleRoute }
    guard let coalitionTransport, let homeHub = coalitionTransport.homeHub
    else { return defaultSaleRoute }
    return .coalitionHub(
      homeHub: homeHub,
      onwardTransportCost: coalitionTransport.transport(for: row).cost
    )
  }
}

public enum ManufacturingOpportunitySnapshotStoreError: Error, Equatable,
  Sendable
{
  case unsupportedVersion
  case unreadable
  case unwritable
}

/// Atomic last-known-good persistence for the catalog-wide opportunity list.
/// An unreadable existing file is never silently replaced by a new scan.
public actor ManufacturingOpportunitySnapshotStore {
  public static let schemaVersion = 1

  private struct Envelope: Codable, Sendable {
    let version: Int
    let snapshot: ManufacturingOpportunitySnapshot
  }

  private let fileURL: URL
  private var hasLoaded = false
  private var hasValidatedStoredSnapshot = false
  private var cachedSnapshot: ManufacturingOpportunitySnapshot?

  public init(fileURL: URL) {
    self.fileURL = fileURL
  }

  public func load() throws -> ManufacturingOpportunitySnapshot? {
    try loadExistingIfNeeded()
    return cachedSnapshot
  }

  public func save(_ snapshot: ManufacturingOpportunitySnapshot) throws {
    if !hasValidatedStoredSnapshot {
      try loadExistingIfNeeded()
    }
    let encoded: Data
    do {
      encoded = try JSONEncoder().encode(
        Envelope(version: Self.schemaVersion, snapshot: snapshot)
      )
    } catch {
      throw ManufacturingOpportunitySnapshotStoreError.unwritable
    }
    do {
      try FileManager.default.createDirectory(
        at: fileURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      try encoded.write(to: fileURL, options: .atomic)
    } catch {
      throw ManufacturingOpportunitySnapshotStoreError.unwritable
    }
    cachedSnapshot = snapshot
    hasLoaded = true
    hasValidatedStoredSnapshot = true
  }

  /// Releases the decoded in-memory copy while keeping the atomic on-disk
  /// snapshot as the last-known-good source for a later load.
  public func releaseCachedSnapshot() {
    cachedSnapshot = nil
    hasLoaded = false
  }

  private func loadExistingIfNeeded() throws {
    guard !hasLoaded else { return }
    guard FileManager.default.fileExists(atPath: fileURL.path) else {
      hasLoaded = true
      hasValidatedStoredSnapshot = true
      cachedSnapshot = nil
      return
    }
    let envelope: Envelope
    do {
      envelope = try JSONDecoder().decode(
        Envelope.self,
        from: Data(contentsOf: fileURL)
      )
    } catch {
      throw ManufacturingOpportunitySnapshotStoreError.unreadable
    }
    guard envelope.version == Self.schemaVersion else {
      throw ManufacturingOpportunitySnapshotStoreError.unsupportedVersion
    }
    cachedSnapshot = envelope.snapshot
    hasLoaded = true
    hasValidatedStoredSnapshot = true
  }
}

public enum ManufacturingOpportunityError: Error, Equatable, Sendable {
  case invalidSettings
  case noManufacturingDefinitions
  case inconsistentMarketLocation
}

public enum ManufacturingOpportunityAnalyzer {
  public static let blueprintCostScopeWarningCode =
    "manufacturing-opportunity.blueprint-cost-scope"
  /// Current wording of the Blueprint cost scope; saved scans keep their
  /// old message, so the view shows this text for the code instead.
  public static let blueprintCostScopeMessage =
    "Blueprint cost follows own Blueprints: an own BPO or reaction formula at a production location of the Production Profile costs nothing, own BPC runs there count at their replacement value; the remaining runs are priced with the cheapest route (BPC contracts in the selected contract regions, Loyalty Store with own LP, invention or a BPO or formula at its full price). Without a route, Tech II/III, Loyalty Store, Faction and Storyline Blueprints keep cost and profit unavailable; other rows are marked red. Logistics, installation, sales tax and broker fee use the saved Profile configuration automatically."

  public static func analyze(
    definitions: [BlueprintDefinition],
    typeNames: [Int64: String],
    classifications: [Int64: IndustryItemClassification],
    packagedVolumes: [Int64: Double],
    settings: ManufacturingOpportunitySettings,
    mainHub: ProcurementLocation,
    productionWarehouseScope: ProductionWarehouseScope,
    logisticsConfiguration: LogisticsConfiguration? = nil,
    market: MarketOrderSnapshot,
    demand: ManufacturingOpportunityDemandSnapshot? = nil,
    adjustedPrices: [Int64: AdjustedPrice],
    facilities: [ManufacturingCategory: ManufacturingOpportunityFacilityContext],
    reactionFacility: ReactionFacilityCostContext? = nil,
    salesTaxRate: Double?,
    brokerFeeRate: Double?,
    hubRole: OpportunityHubRole = .main,
    saleHub: ProcurementLocation? = nil,
    saleMarket: MarketOrderSnapshot? = nil,
    coalitionTransport: OpportunityCoalitionTransportBasis? = nil,
    intermediateMaterialEfficiency: Int = 10,
    productionBlacklist: ProductionBlacklistConfiguration = .init(),
    purchaseMarkets: [PlannerPurchaseMarket]? = nil,
    purchaseWarnings: [DomainWarning] = []
  ) throws -> ManufacturingOpportunitySnapshot {
    let requestedRunsAreValid =
      settings.requestedRuns.map {
        (1...ManufacturingOpportunitySettings.maximumRequestedRuns).contains(
          $0
        )
      } ?? true
    guard
      (1...ManufacturingOpportunitySettings.maximumTargetQuantity)
        .contains(settings.targetQuantity),
      requestedRunsAreValid,
      (0...10).contains(settings.materialEfficiency),
      (0...20).contains(settings.timeEfficiency)
    else { throw ManufacturingOpportunityError.invalidSettings }
    guard market.locationID == mainHub.locationID,
      mainHub.regionID.map({ $0 == market.regionID }) ?? true
    else { throw ManufacturingOpportunityError.inconsistentMarketLocation }
    // Main-Hub scans sell where they buy. Other roles need their own exact
    // sale market; materials still come from the Main-Hub market.
    let productMarket: MarketOrderSnapshot
    switch hubRole {
    case .main:
      guard saleHub == nil, saleMarket == nil else {
        throw ManufacturingOpportunityError.inconsistentMarketLocation
      }
      productMarket = market
    case .home, .coalition:
      guard let saleHub, let saleMarket,
        saleMarket.locationID == saleHub.locationID,
        saleHub.regionID.map({ $0 == saleMarket.regionID }) ?? true
      else { throw ManufacturingOpportunityError.inconsistentMarketLocation }
      productMarket = saleMarket
    }
    let manufacturing = definitions.filter {
      $0.activity.kind == .manufacturing
        && !$0.activity.materials.isEmpty
        && !$0.activity.products.isEmpty
    }
    let reactions = definitions.filter {
      $0.activity.kind == .reaction
        && !$0.activity.materials.isEmpty
        && !$0.activity.products.isEmpty
    }
    guard let sdeSource = (manufacturing.first ?? reactions.first)?.source else {
      throw ManufacturingOpportunityError.noManufacturingDefinitions
    }
    // Materials and bought intermediates come from the Planner's purchase
    // locations, cheapest unit first including its transport share (owner
    // decision 29.11.2026). The Main Hub alone keeps the previous path.
    let purchaseBook = purchaseBook(
      markets: purchaseMarkets,
      mainHub: mainHub,
      logistics: logisticsConfiguration,
      fallback: market,
      packagedVolumes: packagedVolumes
    )
    let componentCosts = ComponentCostResolver(
      manufacturing: manufacturing,
      reactions: reactions,
      typeNames: typeNames,
      classifications: classifications,
      packagedVolumes: packagedVolumes,
      market: market,
      adjustedPrices: adjustedPrices,
      facilities: facilities,
      reactionFacility: reactionFacility,
      intermediateMaterialEfficiency: min(10, max(0, intermediateMaterialEfficiency)),
      blacklist: productionBlacklist,
      purchaseBook: purchaseBook
    )

    var rows: [ManufacturingOpportunityRow] = []
    rows.reserveCapacity(manufacturing.count + reactions.count)
    for (index, definition) in manufacturing.enumerated() {
      if index.isMultiple(of: 64) {
        try Task.checkCancellation()
      }
      if let candidate = row(
        definition: definition,
        typeNames: typeNames,
        classification: classifications[definition.productTypeID],
        packagedVolume: packagedVolumes[definition.productTypeID],
        packagedVolumes: packagedVolumes,
        settings: settings,
        market: market,
        productMarket: productMarket,
        demandSummary: demand?.dailySummary(for: definition.productTypeID),
        adjustedPrices: adjustedPrices,
        facility: facilities[
          classifications[definition.productTypeID]?.manufacturingCategory
            ?? .module
        ],
        salesTaxRate: salesTaxRate,
        brokerFeeRate: brokerFeeRate,
        componentCosts: componentCosts,
        purchaseBook: purchaseBook
      ) {
        rows.append(candidate)
      }
    }
    for (index, definition) in reactions.enumerated() {
      if index.isMultiple(of: 64) {
        try Task.checkCancellation()
      }
      if let candidate = try reactionRow(
        definition: definition,
        typeNames: typeNames,
        classifications: classifications,
        packagedVolume: packagedVolumes[definition.productTypeID],
        packagedVolumes: packagedVolumes,
        settings: settings,
        market: market,
        productMarket: productMarket,
        demandSummary: demand?.dailySummary(for: definition.productTypeID),
        adjustedPrices: adjustedPrices,
        facility: reactionFacility,
        salesTaxRate: salesTaxRate,
        brokerFeeRate: brokerFeeRate,
        componentCosts: componentCosts,
        purchaseBook: purchaseBook
      ) {
        rows.append(candidate)
      }
    }
    rows.sort {
      $0.productName.localizedCaseInsensitiveCompare($1.productName)
        == .orderedAscending
    }
    var warnings = [
      DomainWarning(
        code: blueprintCostScopeWarningCode,
        message: blueprintCostScopeMessage,
        severity: .warning,
        source: sdeSource
      )
    ] + purchaseWarnings
    if logisticsConfiguration == nil {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.logistics-snapshot-missing",
          message:
            "This saved scan predates the automatic logistics calculation. Update it before using profit, ROI or ISK rates.",
          severity: .blocking,
          source: sdeSource
        )
      )
    }
    if let demand,
      demand.sampleCount >= 2,
      demand.comparedOrderCountByType != nil,
      demand.observationDuration
        >= ManufacturingOpportunityDemandSnapshot
        .minimumRateObservationDuration
    {
      warnings.insert(
        DomainWarning(
          code: "manufacturing-opportunity.observed-demand-lower-bound",
          message:
            "Daily demand is a 24-hour-normalized lower-bound rate from the rolling exact Main Hub observation window. It counts volume decreases only for order IDs present in consecutive snapshots; disappeared, expired or cancelled orders are not guessed, and each type needs at least one comparable order.",
          severity: .information,
          source: demand.source
        ),
        at: 0
      )
    } else {
      warnings.insert(
        DomainWarning(
          code: "manufacturing-opportunity.observed-demand-needs-baseline",
          message:
            "Daily demand is unavailable until two different exact Main Hub snapshots at least 30 minutes apart contain a comparable order for that type.",
          severity: .information,
          source: productMarket.source
        ),
        at: 0
      )
    }
    if salesTaxRate == nil || brokerFeeRate == nil {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.missing-sales-fees",
          message:
            "Trader sales tax or broker fee is unavailable, so net revenue, contribution, ROI and ISK rates remain unavailable.",
          severity: .blocking
        )
      )
    }
    var snapshot = ManufacturingOpportunitySnapshot(
      settings: settings,
      mainHub: mainHub,
      productionWarehouseScope: productionWarehouseScope,
      logisticsConfiguration: logisticsConfiguration,
      rows: rows,
      coverage: ManufacturingOpportunityCoverage(
        completeManufacturingDefinitionCount: manufacturing.count,
        completeReactionDefinitionCount: reactions.count,
        mainHubActiveOrderTypeCount: productMarket.ordersByType.values.reduce(0) {
          count, orders in
          count
            + (orders.contains(where: {
              $0.locationID == productMarket.locationID && $0.price.isFinite
                && $0.price > 0 && $0.volumeRemaining > 0
            }) ? 1 : 0)
        },
        candidateCount: rows.count,
        candidatesWithSellOrders: rows.count { $0.activeSellSupply > 0 },
        candidatesWithBuyOrders: rows.count { $0.activeBuyDemand > 0 }
      ),
      // Daily history stays in the dedicated compact demand summary/ledger.
      // Rows already freeze the current, previous-day and average values, so
      // duplicating up to 30 per-type dictionaries in the opportunity file
      // would only increase startup RSS and disk I/O.
      demand: demand?.withDailyHistory(nil),
      sdeSource: sdeSource,
      marketSource: productMarket.source,
      warnings: warnings,
      hubRole: hubRole == .main ? nil : hubRole,
      saleHub: hubRole == .main ? nil : saleHub,
      coalitionTransport: hubRole == .coalition ? coalitionTransport : nil
    )
    snapshot.componentBuildsResolved = true
    snapshot.componentPurchaseNames = componentCosts.purchasedTypeNames(
      for: snapshot.rows
    )
    var materialGroupNames: [Int64: String] = [:]
    for row in snapshot.rows {
      for material in row.materials {
        for typeID in [material.typeID]
          + Array(material.componentBuild?.purchases?.keys ?? [:].keys)
        where materialGroupNames[typeID] == nil {
          if let group = classifications[typeID]?.groupName {
            materialGroupNames[typeID] = group
          }
        }
      }
    }
    snapshot.materialGroupNames = materialGroupNames
    if purchaseBook != nil, let purchaseMarkets {
      snapshot.purchaseSources = purchaseMarkets.map {
        ManufacturingOpportunityPurchaseSource(location: $0.location, route: $0.route)
      }
    }
    return snapshot
  }

  /// `nil` when only the Main Hub is selected, so the previous single-market
  /// path and its exact quotes stay unchanged.
  static func purchaseBook(
    markets: [PlannerPurchaseMarket]?,
    mainHub: ProcurementLocation,
    logistics: LogisticsConfiguration?,
    fallback: MarketOrderSnapshot,
    packagedVolumes: [Int64: Double]
  ) -> PlannerPurchaseBook? {
    guard let markets, !markets.isEmpty,
      markets.count > 1
        || !markets[0].location.representsSameLocation(as: mainHub)
    else { return nil }
    return PlannerPurchaseBook.make(
      markets: markets,
      logistics: logistics,
      fallbackSnapshot: fallback,
      packagedVolumes: packagedVolumes
    )
  }

  private static func row(
    definition: BlueprintDefinition,
    typeNames: [Int64: String],
    classification: IndustryItemClassification?,
    packagedVolume: Double?,
    packagedVolumes: [Int64: Double],
    settings: ManufacturingOpportunitySettings,
    market: MarketOrderSnapshot,
    productMarket: MarketOrderSnapshot,
    demandSummary: ManufacturingOpportunityDailyDemandSummary?,
    adjustedPrices: [Int64: AdjustedPrice],
    facility: ManufacturingOpportunityFacilityContext?,
    salesTaxRate: Double?,
    brokerFeeRate: Double?,
    componentCosts: ComponentCostResolver,
    purchaseBook: PlannerPurchaseBook? = nil
  ) -> ManufacturingOpportunityRow? {
    let productOrders = (productMarket.ordersByType[definition.productTypeID] ?? [])
      .filter {
        $0.locationID == productMarket.locationID && $0.price.isFinite && $0.price > 0
          && $0.volumeRemaining > 0
      }
    guard
      let product = definition.activity.products.first(where: {
        $0.typeID == definition.productTypeID && $0.quantity > 0
      })
    else { return nil }
    let runs = settings.resolvedRuns(outputPerRun: product.quantity)
    guard runs > 0, let produced = multiplied(product.quantity, by: runs)
    else { return nil }

    var warnings: [DomainWarning] = []
    if !productOrders.contains(where: { $0.side == .sell }) {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.product-sell-order-unavailable",
          message:
            "No active sell order is available for this product at the exact Main Hub. Revenue and dependent profitability values remain unavailable.",
          severity: .blocking,
          source: productMarket.source
        )
      )
    }
    if facility == nil || facility?.needsReview == true {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.facility-unavailable",
          message:
            "The selected production facility or its modifiers are unavailable or need review.",
          severity: .blocking,
          source: definition.source
        )
      )
    }
    let multiplier = facility?.materialMultiplier ?? 1
    let materials = definition.activity.materials.compactMap {
      material -> ManufacturingOpportunityMaterial? in
      let quantity = IndustryPlanner.manufacturingMaterialQuantity(
        baseQuantity: material.quantity,
        runs: runs,
        materialEfficiency: settings.materialEfficiency,
        facilityMultiplier: multiplier
      )
      guard quantity > 0, quantity < Int64.max else { return nil }
      let quote =
        purchaseBook?.quote(
          typeID: material.typeID,
          quantity: quantity,
          scenario: .materialBuy
        )
        ?? MarketPriceEngine.quote(
          typeID: material.typeID,
          quantity: quantity,
          scenario: .materialBuy,
          snapshot: market
        )
      warnings.append(contentsOf: quote.warnings)
      var input = ManufacturingOpportunityMaterial(
        typeID: material.typeID,
        name: typeNames[material.typeID] ?? "Type \(material.typeID)",
        baseQuantityPerRun: material.quantity,
        quantity: quantity,
        quote: quote,
        packagedVolumePerUnit: packagedVolumes[material.typeID],
        componentBuild: componentCosts.build(
          typeID: material.typeID,
          quantity: quantity,
          consumerTypeID: definition.productTypeID
        )
      )
      input.purchaseAllocations = purchaseBook.map {
        $0.allocations(typeID: material.typeID, quantity: quantity)
      }
      return input
    }
    guard materials.count == definition.activity.materials.count else {
      return nil
    }
    let materialCost = sum(materials.map { $0.quote.total })
    let installationCost = facility.flatMap {
      installation(
        definition: definition,
        runs: runs,
        adjustedPrices: adjustedPrices,
        facility: $0
      )
    }
    if facility != nil, installationCost == nil {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.installation-unavailable",
          message:
            "Installation cost is unavailable because a required adjusted price or production-system index is missing.",
          severity: .blocking,
          source: definition.source
        )
      )
    }
    let operatingCost = pairSum(materialCost, installationCost)
    let bestSell = productOrders.filter { $0.side == .sell }.map(\.price).min()
    let grossRevenue = bestSell.flatMap { safeProduct($0, Double(produced)) }
    let salesTax = fee(grossRevenue, rate: salesTaxRate)
    let brokerFee = fee(grossRevenue, rate: brokerFeeRate)
    let netRevenue: Double?
    if let grossRevenue, let salesTax, let brokerFee {
      netRevenue = safeDifference(grossRevenue, salesTax + brokerFee)
    } else {
      netRevenue = nil
    }
    let contribution = difference(netRevenue, operatingCost)
    let roi: Double?
    if let contribution, let operatingCost, operatingCost > 0 {
      roi = finite(contribution / operatingCost)
    } else {
      roi = nil
    }
    let duration = durationSeconds(
      base: definition.activity.durationSeconds,
      runs: runs,
      timeEfficiency: settings.timeEfficiency,
      multiplier: facility?.timeMultiplier
    )
    let iskPerHour = contribution.flatMap {
      duration > 0 ? finite($0 / (Double(duration) / 3_600)) : nil
    }
    let totalVolume = packagedVolume.flatMap {
      $0 >= 0 ? safeProduct($0, Double(produced)) : nil
    }
    let iskPerCubicMeter = contribution.flatMap { profit in
      totalVolume.flatMap { $0 > 0 ? finite(profit / $0) : nil }
    }
    return ManufacturingOpportunityRow(
      blueprintTypeID: definition.blueprintTypeID,
      productTypeID: definition.productTypeID,
      productName: typeNames[definition.productTypeID]
        ?? "Type \(definition.productTypeID)",
      categoryName: classification?.categoryName ?? "Unclassified",
      groupName: classification?.groupName ?? "Unclassified",
      activityKind: .manufacturing,
      metaGroupID: classification?.metaGroupID,
      techLevel: classification?.techLevel,
      facilityName: facility?.name,
      facilityMaterialMultiplier: facility?.materialMultiplier,
      facilityTimeMultiplier: facility?.timeMultiplier,
      activityDurationSecondsPerRun: definition.activity.durationSeconds,
      runs: runs,
      outputPerRun: product.quantity,
      producedQuantity: produced,
      materialEfficiency: settings.materialEfficiency,
      timeEfficiency: settings.timeEfficiency,
      durationSeconds: duration,
      observedDailyDemand: demandSummary?.currentUnits,
      previousDayDemand: demandSummary?.previousDayUnits,
      averageDailyDemand: demandSummary?.averageUnits,
      recordedDemandDayCount: demandSummary?.recordedDayCount ?? 0,
      demandChangeFromPreviousDayPercent:
        demandSummary?.changeFromPreviousDayPercent,
      activeBuyDemand: saturatedVolume(productOrders, side: .buy),
      activeSellSupply: saturatedVolume(productOrders, side: .sell),
      materials: materials,
      materialCost: materialCost,
      installationCost: installationCost,
      productionCostBeforeBlueprintAndLogistics: operatingCost,
      grossRevenue: grossRevenue,
      salesTax: salesTax,
      brokerFee: brokerFee,
      netRevenue: netRevenue,
      contributionProfit: contribution,
      returnOnInvestment: roi,
      iskPerHour: iskPerHour,
      iskPerCubicMeter: iskPerCubicMeter,
      packagedVolumePerUnit: packagedVolume,
      warnings: warnings
    )
  }

  private static func reactionRow(
    definition: BlueprintDefinition,
    typeNames: [Int64: String],
    classifications: [Int64: IndustryItemClassification],
    packagedVolume: Double?,
    packagedVolumes: [Int64: Double],
    settings: ManufacturingOpportunitySettings,
    market: MarketOrderSnapshot,
    productMarket: MarketOrderSnapshot,
    demandSummary: ManufacturingOpportunityDailyDemandSummary?,
    adjustedPrices: [Int64: AdjustedPrice],
    facility: ReactionFacilityCostContext?,
    salesTaxRate: Double?,
    brokerFeeRate: Double?,
    componentCosts: ComponentCostResolver,
    purchaseBook: PlannerPurchaseBook? = nil
  ) throws -> ManufacturingOpportunityRow? {
    guard
      let product = definition.activity.products.first(where: {
        $0.typeID == definition.productTypeID && $0.quantity > 0
      })
    else { return nil }
    let runs = settings.resolvedRuns(outputPerRun: product.quantity)
    guard runs > 0, let produced = multiplied(product.quantity, by: runs)
    else { return nil }
    guard
      let reaction = try ReactionProfitabilityAnalyzer.productionCostRow(
        definition: definition,
        typeNames: typeNames,
        classifications: classifications,
        runs: runs,
        market: market,
        adjustedPrices: adjustedPrices,
        facility: facility
      )
    else { return nil }

    let productOrders = (productMarket.ordersByType[definition.productTypeID] ?? [])
      .filter {
        $0.locationID == productMarket.locationID && $0.price.isFinite && $0.price > 0
          && $0.volumeRemaining > 0
      }
    var warnings = reaction.warnings
    if !productOrders.contains(where: { $0.side == .sell }) {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.product-sell-order-unavailable",
          message:
            "No active sell order is available for this reaction product at the exact Main Hub. Revenue and dependent profitability values remain unavailable.",
          severity: .blocking,
          source: productMarket.source
        )
      )
    }
    if facility == nil {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.reaction-facility-unavailable",
          message:
            "The configured reaction facility or its reaction-system cost index is unavailable. Installation cost and dependent profitability values remain unavailable.",
          severity: .blocking,
          source: definition.source
        )
      )
    }
    let materials: [ManufacturingOpportunityMaterial] = reaction.inputs.compactMap {
      input -> ManufacturingOpportunityMaterial? in
      guard
        let base = definition.activity.materials.first(where: {
          $0.typeID == input.typeID
        })
      else { return nil }
      var material = ManufacturingOpportunityMaterial(
        typeID: input.typeID,
        name: input.name,
        baseQuantityPerRun: base.quantity,
        quantity: input.quantity,
        quote: purchaseBook?.quote(
          typeID: input.typeID,
          quantity: input.quantity,
          scenario: .materialBuy
        ) ?? input.quote,
        packagedVolumePerUnit: packagedVolumes[input.typeID],
        componentBuild: componentCosts.build(
          typeID: input.typeID,
          quantity: input.quantity,
          consumerTypeID: definition.productTypeID
        )
      )
      material.purchaseAllocations = purchaseBook.map {
        $0.allocations(typeID: input.typeID, quantity: input.quantity)
      }
      return material
    }
    guard materials.count == definition.activity.materials.count else {
      return nil
    }
    // Purchase locations re-price the reaction inputs.
    let materialCost =
      purchaseBook == nil ? reaction.materialCost : sum(materials.map(\.quote.total))
    let operatingCost = pairSum(materialCost, reaction.installationCost)
    let bestSell = productOrders.filter { $0.side == .sell }.map(\.price).min()
    let grossRevenue = bestSell.flatMap { safeProduct($0, Double(produced)) }
    let salesTax = fee(grossRevenue, rate: salesTaxRate)
    let brokerFee = fee(grossRevenue, rate: brokerFeeRate)
    let netRevenue: Double?
    if let grossRevenue, let salesTax, let brokerFee {
      netRevenue = safeDifference(grossRevenue, salesTax + brokerFee)
    } else {
      netRevenue = nil
    }
    let contribution = difference(netRevenue, operatingCost)
    let roi: Double?
    if let contribution, let operatingCost, operatingCost > 0 {
      roi = finite(contribution / operatingCost)
    } else {
      roi = nil
    }
    let iskPerHour = contribution.flatMap {
      reaction.durationSeconds > 0
        ? finite($0 / (Double(reaction.durationSeconds) / 3_600)) : nil
    }
    let totalVolume = packagedVolume.flatMap {
      $0 >= 0 ? safeProduct($0, Double(produced)) : nil
    }
    let iskPerCubicMeter = contribution.flatMap { profit in
      totalVolume.flatMap { $0 > 0 ? finite(profit / $0) : nil }
    }
    return ManufacturingOpportunityRow(
      blueprintTypeID: definition.blueprintTypeID,
      productTypeID: definition.productTypeID,
      productName: reaction.productName,
      categoryName: reaction.categoryName,
      groupName: reaction.groupName,
      activityKind: .reaction,
      metaGroupID: classifications[definition.productTypeID]?.metaGroupID,
      techLevel: classifications[definition.productTypeID]?.techLevel,
      facilityName: facility?.name,
      facilityMaterialMultiplier: facility?.materialMultiplier,
      facilityTimeMultiplier: facility?.timeMultiplier,
      activityDurationSecondsPerRun: definition.activity.durationSeconds,
      runs: runs,
      outputPerRun: product.quantity,
      producedQuantity: produced,
      materialEfficiency: 0,
      timeEfficiency: 0,
      durationSeconds: reaction.durationSeconds,
      observedDailyDemand: demandSummary?.currentUnits,
      previousDayDemand: demandSummary?.previousDayUnits,
      averageDailyDemand: demandSummary?.averageUnits,
      recordedDemandDayCount: demandSummary?.recordedDayCount ?? 0,
      demandChangeFromPreviousDayPercent:
        demandSummary?.changeFromPreviousDayPercent,
      activeBuyDemand: saturatedVolume(productOrders, side: .buy),
      activeSellSupply: saturatedVolume(productOrders, side: .sell),
      materials: materials,
      materialCost: materialCost,
      installationCost: reaction.installationCost,
      productionCostBeforeBlueprintAndLogistics: operatingCost,
      grossRevenue: grossRevenue,
      salesTax: salesTax,
      brokerFee: brokerFee,
      netRevenue: netRevenue,
      contributionProfit: contribution,
      returnOnInvestment: roi,
      iskPerHour: iskPerHour,
      iskPerCubicMeter: iskPerCubicMeter,
      packagedVolumePerUnit: packagedVolume,
      warnings: warnings
    )
  }

  private static func installation(
    definition: BlueprintDefinition,
    runs: Int,
    adjustedPrices: [Int64: AdjustedPrice],
    facility: ManufacturingOpportunityFacilityContext
  ) -> Double? {
    let values = [
      facility.materialMultiplier, facility.timeMultiplier,
      facility.jobCostMultiplier, facility.facilityTaxRate,
      facility.systemCostIndex, facility.sccSurchargeRate,
      facility.alphaSurchargeRate,
    ]
    guard values.allSatisfy({ $0.isFinite && $0 >= 0 }),
      facility.materialMultiplier > 0, facility.timeMultiplier > 0,
      facility.jobCostMultiplier > 0
    else { return nil }
    var eiv = 0.0
    for material in definition.activity.materials {
      guard let price = adjustedPrices[material.typeID]?.adjustedPrice,
        price.isFinite, price >= 0,
        let quantity = multiplied(material.quantity, by: runs),
        let value = safeProduct(price, Double(quantity))
      else { return nil }
      eiv += value
      guard eiv.isFinite else { return nil }
    }
    let rate =
      facility.systemCostIndex * facility.jobCostMultiplier
      + facility.facilityTaxRate + facility.sccSurchargeRate
      + facility.alphaSurchargeRate
    return safeProduct(eiv, rate)
  }

  private static func durationSeconds(
    base: Int64,
    runs: Int,
    timeEfficiency: Int,
    multiplier: Double?
  ) -> Int64 {
    guard base > 0, runs > 0, let multiplier,
      multiplier.isFinite, multiplier > 0
    else { return 0 }
    let value =
      Double(base) * Double(runs) * multiplier
      * (1 - Double(timeEfficiency) / 100)
    guard value.isFinite, value > 0, value < Double(Int64.max) else {
      return 0
    }
    return Int64(ceil(value))
  }

  private static func saturatedVolume(
    _ orders: [MarketOrder], side: MarketOrderSide
  ) -> Int64 {
    orders.lazy.filter { $0.side == side }.reduce(0) { partial, order in
      let (sum, overflow) = partial.addingReportingOverflow(order.volumeRemaining)
      return overflow ? Int64.max : sum
    }
  }

  private static func multiplied(_ value: Int64, by multiplier: Int) -> Int64? {
    guard value > 0, multiplier > 0, let accepted = Int64(exactly: multiplier)
    else { return nil }
    let (result, overflow) = value.multipliedReportingOverflow(by: accepted)
    return overflow ? nil : result
  }

  private static func sum(_ values: [Double?]) -> Double? {
    var result = 0.0
    for value in values {
      guard let value, value.isFinite, value >= 0 else { return nil }
      result += value
      guard result.isFinite else { return nil }
    }
    return result
  }

  private static func pairSum(_ lhs: Double?, _ rhs: Double?) -> Double? {
    guard let lhs, let rhs else { return nil }
    let value = lhs + rhs
    return value.isFinite ? value : nil
  }

  private static func difference(_ lhs: Double?, _ rhs: Double?) -> Double? {
    guard let lhs, let rhs else { return nil }
    return finite(lhs - rhs)
  }

  private static func safeDifference(_ lhs: Double, _ rhs: Double) -> Double? {
    finite(lhs - rhs)
  }

  private static func safeProduct(_ lhs: Double, _ rhs: Double) -> Double? {
    finite(lhs * rhs)
  }

  private static func fee(_ gross: Double?, rate: Double?) -> Double? {
    guard let gross, let rate, rate.isFinite, rate >= 0 else { return nil }
    return safeProduct(gross, rate)
  }

  private static func finite(_ value: Double) -> Double? {
    value.isFinite ? value : nil
  }
}

extension ManufacturingOpportunityAnalyzer {
  /// Recursive self-build estimate for the inputs of a scan (owner decision
  /// 24.10.2026). Each node uses the cheaper complete supply of buying at the
  /// Main Hub and building from its recipe. Manufacturing nodes use the
  /// Planner's default intermediate ME and the category facility; reaction
  /// nodes have no ME/TE and use only the reaction facility multiplier. A node
  /// without recipe, facility, adjusted price or complete supply is not built.
  /// The estimate rounds per node over its whole quantity, without job splits.
  final class ComponentCostResolver {
    static let maximumDepth = 12

    enum Strategy {
      /// The cheaper complete supply per node.
      case cheapest
      /// Every node with a complete self-build is built, even when dearer.
      case alwaysBuild
    }

    /// One resolved direct input with its traced supply tree.
    struct ResolvedInput {
      let node: ReactionSupplyNode
      let installationCost: Double
      let builtNodeCount: Int
      let purchases: [Int64: Int64]
    }

    private struct Supply {
      let total: Double
      /// `total` plus the purchase surcharge; decides between buying and building.
      let comparisonTotal: Double
      let installation: Double
      let purchaseVolume: Double?
      let builtNodeCount: Int
      /// Bought materials by type ID.
      let purchases: [Int64: Int64]
      let node: ReactionSupplyNode
    }

    private struct Key: Hashable {
      let typeID: Int64
      let quantity: Int64
    }

    private let manufacturingByProduct: [Int64: BlueprintDefinition]
    private let reactionsByProduct: [Int64: BlueprintDefinition]
    private let typeNames: [Int64: String]
    private let classifications: [Int64: IndustryItemClassification]
    private let packagedVolumes: [Int64: Double]
    private let market: MarketOrderSnapshot
    private let adjustedPrices: [Int64: AdjustedPrice]
    private let facilities: [ManufacturingCategory: ManufacturingOpportunityFacilityContext]
    private let reactionFacility: ReactionFacilityCostContext?
    private let intermediateMaterialEfficiency: Int
    private let blacklist: ProductionBlacklistConfiguration
    private let strategy: Strategy
    private let purchaseSurcharge: ((Int64, Int64, Double) -> Double)?
    /// Planner purchase locations; `nil` buys at the Main Hub.
    private let purchaseBook: PlannerPurchaseBook?
    private var sortedSellOrders: [Int64: [MarketOrder]] = [:]
    private var purchases: [Key: Supply?] = [:]
    private var builds: [Key: Supply?] = [:]

    init(
      manufacturing: [BlueprintDefinition],
      reactions: [BlueprintDefinition],
      typeNames: [Int64: String],
      classifications: [Int64: IndustryItemClassification],
      packagedVolumes: [Int64: Double],
      market: MarketOrderSnapshot,
      adjustedPrices: [Int64: AdjustedPrice],
      facilities: [ManufacturingCategory: ManufacturingOpportunityFacilityContext],
      reactionFacility: ReactionFacilityCostContext?,
      intermediateMaterialEfficiency: Int,
      blacklist: ProductionBlacklistConfiguration,
      strategy: Strategy = .cheapest,
      purchaseSurcharge: ((Int64, Int64, Double) -> Double)? = nil,
      purchaseBook: PlannerPurchaseBook? = nil
    ) {
      // One recipe per product, the lowest Blueprint ID first, so repeated
      // scans resolve the same recipe.
      func index(_ definitions: [BlueprintDefinition]) -> [Int64: BlueprintDefinition] {
        definitions.reduce(into: [:]) { result, definition in
          if let existing = result[definition.productTypeID],
            existing.blueprintTypeID <= definition.blueprintTypeID
          {
            return
          }
          result[definition.productTypeID] = definition
        }
      }
      manufacturingByProduct = index(manufacturing)
      reactionsByProduct = index(reactions)
      self.typeNames = typeNames
      self.classifications = classifications
      self.packagedVolumes = packagedVolumes
      self.market = market
      self.adjustedPrices = adjustedPrices
      self.facilities = facilities
      self.reactionFacility = reactionFacility
      self.intermediateMaterialEfficiency = intermediateMaterialEfficiency
      self.blacklist = blacklist
      self.strategy = strategy
      self.purchaseSurcharge = purchaseSurcharge
      self.purchaseBook = purchaseBook
    }

    /// Supply of one direct input of `consumerTypeID` under this strategy.
    func resolve(
      typeID: Int64,
      quantity: Int64,
      consumerTypeID: Int64
    ) -> ResolvedInput? {
      guard quantity > 0,
        let supply = cheapest(
          typeID: typeID,
          quantity: quantity,
          depth: 1,
          path: [consumerTypeID]
        )
      else { return nil }
      return ResolvedInput(
        node: supply.node,
        installationCost: supply.installation,
        builtNodeCount: supply.builtNodeCount,
        purchases: supply.purchases
      )
    }

    /// Self-build estimate of one direct input of `consumerTypeID`.
    func build(
      typeID: Int64,
      quantity: Int64,
      consumerTypeID: Int64
    ) -> ManufacturingOpportunityComponentBuild? {
      guard quantity > 0,
        let supply = built(
          typeID: typeID,
          quantity: quantity,
          depth: 1,
          path: [consumerTypeID]
        )
      else { return nil }
      return ManufacturingOpportunityComponentBuild(
        quantity: quantity,
        totalCost: supply.total,
        installationCost: supply.installation,
        purchaseVolume: supply.purchaseVolume,
        builtNodeCount: supply.builtNodeCount,
        purchases: supply.purchases
      )
    }

    /// Names of every material bought inside the rows' self-build estimates.
    func purchasedTypeNames(
      for rows: [ManufacturingOpportunityRow]
    ) -> [Int64: String] {
      var names: [Int64: String] = [:]
      for row in rows {
        for material in row.materials {
          for typeID in material.componentBuild?.purchases?.keys ?? [:].keys {
            names[typeID] = typeNames[typeID] ?? "Type \(typeID)"
          }
        }
      }
      return names
    }

    private func cheapest(
      typeID: Int64,
      quantity: Int64,
      depth: Int,
      path: Set<Int64>
    ) -> Supply? {
      let bought = purchase(typeID: typeID, quantity: quantity)
      let selfBuilt = built(
        typeID: typeID,
        quantity: quantity,
        depth: depth,
        path: path
      )
      switch (bought, selfBuilt) {
      case (let bought?, let selfBuilt?):
        if strategy == .alwaysBuild { return selfBuilt }
        return selfBuilt.comparisonTotal < bought.comparisonTotal
          ? selfBuilt : bought
      case (let bought?, nil): return bought
      case (nil, let selfBuilt?): return selfBuilt
      case (nil, nil): return nil
      }
    }

    private func purchase(typeID: Int64, quantity: Int64) -> Supply? {
      let key = Key(typeID: typeID, quantity: quantity)
      if let cached = purchases[key] { return cached }
      let quote: PriceQuote
      if let purchaseBook {
        quote = purchaseBook.quote(
          typeID: typeID,
          quantity: quantity,
          scenario: .materialBuy
        )
      } else {
        quote = mainHubQuote(typeID: typeID, quantity: quantity)
      }
      return purchaseSupply(key: key, typeID: typeID, quantity: quantity, quote: quote)
    }

    private func mainHubQuote(typeID: Int64, quantity: Int64) -> PriceQuote {
      let orders: [MarketOrder]
      if let cached = sortedSellOrders[typeID] {
        orders = cached
      } else {
        orders = MarketPriceEngine.sortedOrders(
          typeID: typeID,
          scenario: .materialBuy,
          snapshot: market
        )
        sortedSellOrders[typeID] = orders
      }
      return MarketPriceEngine.quote(
        typeID: typeID,
        quantity: quantity,
        scenario: .materialBuy,
        snapshot: market,
        sortedOrders: orders,
        salesTaxRate: nil,
        brokerFeeRate: nil
      )
    }

    private func purchaseSupply(
      key: Key,
      typeID: Int64,
      quantity: Int64,
      quote: PriceQuote
    ) -> Supply? {
      var supply: Supply?
      if quote.isComplete, let total = quote.total, total.isFinite, total >= 0 {
        let surcharge = purchaseSurcharge?(typeID, quantity, total) ?? 0
        supply = Supply(
          total: total,
          comparisonTotal: total + surcharge,
          installation: 0,
          purchaseVolume: packagedVolumes[typeID].flatMap {
            $0 >= 0 ? safeProduct($0, Double(quantity)) : nil
          },
          builtNodeCount: 0,
          purchases: [typeID: quantity],
          node: ReactionSupplyNode(
            typeID: typeID,
            name: typeNames[typeID] ?? "Type \(typeID)",
            quantity: quantity,
            isBuilt: false,
            cost: total,
            installationCost: 0,
            children: []
          )
        )
      }
      purchases[key] = .some(supply)
      return supply
    }

    private func built(
      typeID: Int64,
      quantity: Int64,
      depth: Int,
      path: Set<Int64>
    ) -> Supply? {
      guard depth <= Self.maximumDepth, !path.contains(typeID) else {
        return nil
      }
      let key = Key(typeID: typeID, quantity: quantity)
      if let cached = builds[key] { return cached }
      let classification = classifications[typeID]
      let name = typeNames[typeID] ?? "Type \(typeID)"
      var supply: Supply?
      if !blacklist.blocks(typeName: name, classification: classification) {
        var childPath = path
        childPath.insert(typeID)
        if let definition = manufacturingByProduct[typeID] {
          supply = manufactured(
            definition,
            quantity: quantity,
            category: classification?.manufacturingCategory ?? .module,
            depth: depth,
            path: childPath
          )
        } else if let definition = reactionsByProduct[typeID] {
          supply = reacted(
            definition,
            quantity: quantity,
            depth: depth,
            path: childPath
          )
        }
      }
      builds[key] = .some(supply)
      return supply
    }

    private func manufactured(
      _ definition: BlueprintDefinition,
      quantity: Int64,
      category: ManufacturingCategory,
      depth: Int,
      path: Set<Int64>
    ) -> Supply? {
      guard let facility = facilities[category], !facility.needsReview,
        let runs = Self.runs(for: definition, quantity: quantity),
        let installation = installation(
          definition: definition,
          runs: runs,
          adjustedPrices: adjustedPrices,
          facility: facility
        )
      else { return nil }
      let inputs = definition.activity.materials.map {
        material -> (typeID: Int64, quantity: Int64) in
        (
          material.typeID,
          IndustryPlanner.manufacturingMaterialQuantity(
            baseQuantity: material.quantity,
            runs: runs,
            materialEfficiency: intermediateMaterialEfficiency,
            facilityMultiplier: facility.materialMultiplier
          )
        )
      }
      return combined(
        product: definition.productTypeID,
        quantity: quantity,
        inputs: inputs,
        installation: installation,
        depth: depth,
        path: path
      )
    }

    private func reacted(
      _ definition: BlueprintDefinition,
      quantity: Int64,
      depth: Int,
      path: Set<Int64>
    ) -> Supply? {
      // Reactions have no ME or TE; productionCostRow applies only the
      // reaction facility's material multiplier.
      guard let reactionFacility,
        let runs = Self.runs(for: definition, quantity: quantity),
        let reaction = try? ReactionProfitabilityAnalyzer.productionCostRow(
          definition: definition,
          typeNames: typeNames,
          classifications: classifications,
          runs: runs,
          market: market,
          adjustedPrices: adjustedPrices,
          facility: reactionFacility
        ),
        let installation = reaction.installationCost,
        reaction.inputs.count == definition.activity.materials.count
      else { return nil }
      return combined(
        product: definition.productTypeID,
        quantity: quantity,
        inputs: reaction.inputs.map { ($0.typeID, $0.quantity) },
        installation: installation,
        depth: depth,
        path: path
      )
    }

    private func combined(
      product: Int64,
      quantity: Int64,
      inputs: [(typeID: Int64, quantity: Int64)],
      installation: Double,
      depth: Int,
      path: Set<Int64>
    ) -> Supply? {
      guard installation.isFinite, installation >= 0 else { return nil }
      var total = installation
      var comparisonTotal = installation
      var children: [ReactionSupplyNode] = []
      var installationTotal = installation
      var volume: Double? = 0
      var builtNodes = 1
      var bought: [Int64: Int64] = [:]
      for input in inputs {
        guard input.quantity > 0, input.quantity < Int64.max,
          let supply = cheapest(
            typeID: input.typeID,
            quantity: input.quantity,
            depth: depth + 1,
            path: path
          )
        else { return nil }
        total += supply.total
        comparisonTotal += supply.comparisonTotal
        children.append(supply.node)
        installationTotal += supply.installation
        builtNodes += supply.builtNodeCount
        bought.merge(supply.purchases) { lhs, rhs in
          let (sum, overflow) = lhs.addingReportingOverflow(rhs)
          return overflow ? Int64.max : sum
        }
        volume = volume.flatMap { current in
          supply.purchaseVolume.map { current + $0 }
        }
        guard total.isFinite, installationTotal.isFinite else { return nil }
      }
      return Supply(
        total: total,
        comparisonTotal: comparisonTotal,
        installation: installationTotal,
        purchaseVolume: volume.flatMap { $0.isFinite ? $0 : nil },
        builtNodeCount: builtNodes,
        purchases: bought,
        node: ReactionSupplyNode(
          typeID: product,
          name: typeNames[product] ?? "Type \(product)",
          quantity: quantity,
          isBuilt: true,
          cost: total,
          installationCost: installationTotal,
          children: children
        )
      )
    }

    private static func runs(
      for definition: BlueprintDefinition,
      quantity: Int64
    ) -> Int? {
      guard quantity > 0,
        let output = definition.activity.products.first(where: {
          $0.typeID == definition.productTypeID && $0.quantity > 0
        })?.quantity
      else { return nil }
      let (runs, remainder) = quantity.quotientAndRemainder(dividingBy: output)
      let total = runs + (remainder > 0 ? 1 : 0)
      return Int(exactly: total).flatMap { $0 > 0 ? $0 : nil }
    }
  }
}

/// Spreads a quantity over the purchase locations of a scan in their scanned
/// proportions; the largest remainders get the rounding units, so the parts
/// always add up (owner decision 29.11.2026).
public enum PurchaseAllocationScaling {
  public static func scaled(
    _ allocations: [PurchaseLocationAllocation],
    to quantity: Int64
  ) -> [PurchaseLocationAllocation] {
    let usable = allocations.filter { $0.quantity > 0 }
    let scanned = usable.reduce(Int64(0)) { $0 + $1.quantity }
    guard quantity > 0, scanned > 0 else { return [] }
    if scanned == quantity { return usable }
    let exact = usable.map { Double($0.quantity) * Double(quantity) / Double(scanned) }
    var parts = exact.map { Int64($0.rounded(.down)) }
    var missing = quantity - parts.reduce(0, +)
    for index in exact.indices.sorted(by: {
      let lhs = exact[$0] - exact[$0].rounded(.down)
      let rhs = exact[$1] - exact[$1].rounded(.down)
      return lhs != rhs ? lhs > rhs : $0 < $1
    }) where missing > 0 {
      parts[index] += 1
      missing -= 1
    }
    return zip(usable, parts).compactMap { allocation, part in
      guard part > 0 else { return nil }
      let unitPrice = allocation.total / Double(allocation.quantity)
      return PurchaseLocationAllocation(
        location: allocation.location,
        quantity: part,
        total: unitPrice * Double(part)
      )
    }
  }
}

/// Applies the "build intermediates yourself" switch to one scanned row: an
/// input with a complete self-build estimate uses it when it is cheaper than
/// buying or when buying is incomplete. The row's costs are then recomputed by
/// the run projector from the replaced inputs.
public enum ManufacturingOpportunityComponentBuildPolicy {
  public static let builtWarningCode = "manufacturing-opportunity.component-built"

  public static func applying(
    _ row: ManufacturingOpportunityRow,
    buildsIntermediates: Bool
  ) -> ManufacturingOpportunityRow {
    guard buildsIntermediates else { return row }
    var replacedWarningIDs: Set<UUID> = []
    var replaced = false
    let materials = row.materials.map { material in
      guard let build = material.componentBuild,
        build.quantity == material.quantity,
        material.quantity > 0,
        build.totalCost.isFinite, build.totalCost >= 0
      else { return material }
      if material.quote.isComplete, let bought = material.quote.total,
        bought <= build.totalCost
      {
        return material
      }
      replaced = true
      replacedWarningIDs.formUnion(material.quote.warnings.map(\.id))
      let quantity = Double(material.quantity)
      let quote = PriceQuote(
        id: UUID(),
        typeID: material.typeID,
        quantity: material.quantity,
        scenario: .materialBuy,
        total: build.totalCost,
        weightedUnitPrice: build.totalCost / quantity,
        filledQuantity: material.quantity,
        capturedAt: material.quote.capturedAt,
        source: material.quote.source,
        warnings: [
          DomainWarning(
            code: builtWarningCode,
            message:
              "Built from its materials: bought materials plus the installation or reaction cost of every built intermediate job.",
            severity: .information,
            source: material.quote.source
          )
        ]
      )
      // A built input is not bought, so it has no purchase location.
      return ManufacturingOpportunityMaterial(
        typeID: material.typeID,
        name: material.name,
        baseQuantityPerRun: material.baseQuantityPerRun,
        quantity: material.quantity,
        quote: quote,
        packagedVolumePerUnit: build.purchaseVolume.map { $0 / quantity },
        componentBuild: build
      )
    }
    guard replaced else { return row }
    var updated = row
    updated.materials = materials
    updated.warnings = row.warnings.filter { !replacedWarningIDs.contains($0.id) }
    return ManufacturingOpportunityRunProjector.project(
      updated,
      requestedRuns: updated.runs,
      materialEfficiency: updated.materialEfficiency,
      timeEfficiency: updated.timeEfficiency
    ) ?? row
  }

  /// Number of inputs of a (policy-applied) row that are built, and the
  /// intermediate installation/reaction cost they contain.
  public static func summary(
    of row: ManufacturingOpportunityRow
  ) -> (builtInputs: Int, installationCost: Double) {
    row.materials.reduce(into: (0, 0.0)) { result, material in
      guard material.quote.warnings.contains(where: { $0.code == builtWarningCode }),
        let build = material.componentBuild
      else { return }
      result.0 += 1
      result.1 += build.installationCost * Double(material.quantity)
        / Double(max(1, build.quantity))
    }
  }
}

/// One input of the cost explanation: quantity, unit price and total exactly
/// as the (self-build-applied) row costs it.
public struct ManufacturingOpportunityMaterialCostLine: Identifiable, Equatable,
  Sendable
{
  public var id: Int64 { typeID }
  public let typeID: Int64
  public let name: String
  public let quantity: Int64
  /// `nil` when the market quote is incomplete; never replaced by zero.
  public let unitPrice: Double?
  public let total: Double?
  /// Costed from its materials instead of bought at the Main Hub.
  public let isBuilt: Bool
  /// Purchase locations of a bought input, largest share first; empty when
  /// the scan bought at the Main Hub alone (owner decision 29.11.2026).
  public var purchaseLocationNames: [String] = []

  public init(
    typeID: Int64,
    name: String,
    quantity: Int64,
    unitPrice: Double?,
    total: Double?,
    isBuilt: Bool
  ) {
    self.typeID = typeID
    self.name = name
    self.quantity = quantity
    self.unitPrice = unitPrice
    self.total = total
    self.isBuilt = isBuilt
  }

  public static func lines(
    for row: ManufacturingOpportunityRow
  ) -> [ManufacturingOpportunityMaterialCostLine] {
    row.materials.map { material in
      let complete = material.quote.isComplete
      var line = ManufacturingOpportunityMaterialCostLine(
        typeID: material.typeID,
        name: material.name,
        quantity: material.quantity,
        unitPrice: complete ? material.quote.weightedUnitPrice : nil,
        total: complete ? material.quote.total : nil,
        isBuilt: material.quote.warnings.contains {
          $0.code == ManufacturingOpportunityComponentBuildPolicy.builtWarningCode
        }
      )
      var names: [String] = []
      for allocation in (material.purchaseAllocations ?? []).sorted(by: {
        $0.quantity != $1.quantity
          ? $0.quantity > $1.quantity : $0.location.name < $1.location.name
      }) where allocation.quantity > 0 && !names.contains(allocation.location.name) {
        names.append(allocation.location.name)
      }
      line.purchaseLocationNames = line.isBuilt ? [] : names
      return line
    }
  }
}

/// EVE Multibuy shopping list of one opportunity row, in the Planner's
/// format. It always contains the full required quantity (owner decision
/// 25.10.2026): bought inputs directly, and for inputs costed as self-built
/// the raw materials of their whole build tree, summed per type. Usable
/// Warehouse stock is reported separately and never deducted.
public enum ManufacturingOpportunityMultibuy {
  public struct ShoppingList: Equatable, Sendable {
    public let items: [EVEShoppingListItem]
    /// Built inputs from scans saved before raw materials were recorded;
    /// they cannot be expanded and are missing from `items`.
    public let unexpandedBuiltInputCount: Int
  }

  /// Item that usable Warehouse stock already covers in part or full.
  public struct StockCoverage: Identifiable, Equatable, Sendable {
    public var id: Int64 { typeID }
    public let typeID: Int64
    public let name: String
    public let covered: Int64
    public let required: Int64

    public var isComplete: Bool { covered >= required }
  }

  public static func shoppingList(
    for row: ManufacturingOpportunityRow,
    purchaseNames: [Int64: String]
  ) -> ShoppingList {
    var quantities: [Int64: Int64] = [:]
    var names: [Int64: String] = [:]
    var quotes: [Int64: PriceQuote] = [:]
    var expandedTypeIDs: Set<Int64> = []
    var unexpanded = 0
    func add(_ typeID: Int64, _ quantity: Int64) {
      let (sum, overflow) = quantities[typeID, default: 0]
        .addingReportingOverflow(quantity)
      quantities[typeID] = overflow ? Int64.max : sum
    }
    for material in row.materials where material.quantity > 0 {
      guard isBuilt(material) else {
        add(material.typeID, material.quantity)
        names[material.typeID] = material.name
        quotes[material.typeID] = material.quote
        continue
      }
      guard let build = material.componentBuild, build.quantity > 0,
        let purchases = build.purchases
      else {
        unexpanded += 1
        continue
      }
      // Runs or ME changed in the table scale the scanned tree; rounding up
      // never leaves a material short.
      let scale = Double(material.quantity) / Double(build.quantity)
      for (typeID, quantity) in purchases where quantity > 0 {
        let scaled =
          material.quantity == build.quantity
          ? quantity : Int64(min(ceil(Double(quantity) * scale), Double(Int64.max)))
        add(typeID, scaled)
        expandedTypeIDs.insert(typeID)
        if names[typeID] == nil {
          names[typeID] = purchaseNames[typeID] ?? "Type \(typeID)"
        }
      }
    }
    let items = quantities.map { typeID, quantity in
      EVEShoppingListItem(
        typeID: typeID,
        name: names[typeID] ?? "Type \(typeID)",
        quantity: quantity,
        // A direct quote no longer matches a quantity that includes
        // self-built raw materials.
        marketQuote: expandedTypeIDs.contains(typeID) ? nil : quotes[typeID]
      )
    }
    .sorted {
      let order = $0.name.localizedCaseInsensitiveCompare($1.name)
      return order == .orderedSame ? $0.typeID < $1.typeID : order == .orderedAscending
    }
    return ShoppingList(items: items, unexpandedBuiltInputCount: unexpanded)
  }

  /// Usable stock per item, after protected targets and active reservations,
  /// exactly as the procurement projection derives it.
  public static func stockCoverage(
    for items: [EVEShoppingListItem],
    factualWarehouseQuantities: [Int64: Int64],
    protectedQuantities: [Int64: Int64],
    reservedQuantities: [Int64: Int64]
  ) -> [StockCoverage] {
    items.compactMap { item in
      let factual = max(0, factualWarehouseQuantities[item.typeID, default: 0])
      let protected = min(factual, max(0, protectedQuantities[item.typeID, default: 0]))
      let afterProtection = factual - protected
      let reserved = min(
        afterProtection,
        max(0, reservedQuantities[item.typeID, default: 0])
      )
      let covered = min(item.quantity, afterProtection - reserved)
      guard covered > 0 else { return nil }
      return StockCoverage(
        typeID: item.typeID,
        name: item.name,
        covered: covered,
        required: item.quantity
      )
    }
  }

  public enum Column: Hashable, Sendable {
    /// SDE group, then name, so related materials stay together.
    case group
    case material
    case quantity
    case inStock
  }

  /// Sorts by the typed value; the type ID breaks ties. Items without a
  /// known group follow the grouped ones ascending and precede them
  /// descending.
  public static func sorted(
    _ items: [EVEShoppingListItem],
    coverage: [StockCoverage],
    groups: [Int64: String] = [:],
    by column: Column,
    ascending: Bool
  ) -> [EVEShoppingListItem] {
    let inStock = Dictionary(
      coverage.map { ($0.typeID, $0.covered) },
      uniquingKeysWith: { first, _ in first }
    )
    func byName(_ lhs: EVEShoppingListItem, _ rhs: EVEShoppingListItem) -> Bool? {
      let order = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
      guard order != .orderedSame else { return nil }
      return ascending ? order == .orderedAscending : order == .orderedDescending
    }
    return items.sorted { lhs, rhs in
      switch column {
      case .group:
        switch (groups[lhs.typeID], groups[rhs.typeID]) {
        case (let left?, let right?):
          let order = left.localizedCaseInsensitiveCompare(right)
          if order != .orderedSame {
            return ascending ? order == .orderedAscending : order == .orderedDescending
          }
        case (_?, nil): return ascending
        case (nil, _?): return !ascending
        case (nil, nil): break
        }
        if let result = byName(lhs, rhs) { return result }
      case .material:
        if let result = byName(lhs, rhs) { return result }
      case .quantity:
        if lhs.quantity != rhs.quantity {
          return ascending ? lhs.quantity < rhs.quantity : lhs.quantity > rhs.quantity
        }
      case .inStock:
        let left = inStock[lhs.typeID, default: 0]
        let right = inStock[rhs.typeID, default: 0]
        if left != right {
          return ascending ? left < right : left > right
        }
      }
      return lhs.typeID < rhs.typeID
    }
  }

  private static func isBuilt(_ material: ManufacturingOpportunityMaterial) -> Bool {
    material.quote.warnings.contains {
      $0.code == ManufacturingOpportunityComponentBuildPolicy.builtWarningCode
    }
  }
}

public enum ManufacturingOpportunityMaterialCostColumn: Hashable, Sendable {
  case material
  case quantity
  case unitPrice
  case total
  /// Bought ranks before built.
  case source
}

public enum ManufacturingOpportunityMaterialCostSort {
  /// Sorts by the typed value. Unavailable prices follow known ones when
  /// ascending and precede them when descending; the type ID breaks ties.
  public static func sorted(
    _ lines: [ManufacturingOpportunityMaterialCostLine],
    by column: ManufacturingOpportunityMaterialCostColumn,
    ascending: Bool
  ) -> [ManufacturingOpportunityMaterialCostLine] {
    lines.sorted { lhs, rhs in
      switch column {
      case .material:
        let order = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
        if order != .orderedSame {
          return ascending ? order == .orderedAscending : order == .orderedDescending
        }
      case .quantity:
        if lhs.quantity != rhs.quantity {
          return ascending ? lhs.quantity < rhs.quantity : lhs.quantity > rhs.quantity
        }
      case .unitPrice:
        if let result = compare(lhs.unitPrice, rhs.unitPrice, ascending: ascending) {
          return result
        }
      case .total:
        if let result = compare(lhs.total, rhs.total, ascending: ascending) {
          return result
        }
      case .source:
        if lhs.isBuilt != rhs.isBuilt {
          return ascending ? !lhs.isBuilt : lhs.isBuilt
        }
      }
      return lhs.typeID < rhs.typeID
    }
  }

  private static func compare(
    _ lhs: Double?,
    _ rhs: Double?,
    ascending: Bool
  ) -> Bool? {
    switch (lhs, rhs) {
    case (let left?, let right?) where left != right:
      return ascending ? left < right : left > right
    case (_?, nil): return ascending
    case (nil, _?): return !ascending
    default: return nil
    }
  }
}

public enum ManufacturingOpportunityRunProjector {
  public static func project(
    _ row: ManufacturingOpportunityRow,
    requestedRuns: Int,
    materialEfficiency requestedME: Int? = nil,
    timeEfficiency requestedTE: Int? = nil
  ) -> ManufacturingOpportunityRow? {
    let materialEfficiency =
      row.supportsBlueprintEfficiency
      ? (requestedME ?? row.materialEfficiency) : 0
    let timeEfficiency =
      row.supportsBlueprintEfficiency
      ? (requestedTE ?? row.timeEfficiency) : 0
    guard row.runs > 0,
      (1...ManufacturingOpportunitySettings.maximumRequestedRuns).contains(
        requestedRuns
      ),
      (0...10).contains(materialEfficiency),
      (0...20).contains(timeEfficiency),
      let producedQuantity = multiplied(
        row.outputPerRun,
        by: requestedRuns
      ),
      let durationSeconds = projectedDuration(
        row,
        requestedRuns: requestedRuns,
        timeEfficiency: timeEfficiency
      )
    else { return nil }
    let scale = Double(requestedRuns) / Double(row.runs)
    guard scale.isFinite, scale > 0 else { return nil }
    let materials = row.materials.compactMap { material in
      projectedMaterial(
        material,
        row: row,
        requestedRuns: requestedRuns,
        materialEfficiency: materialEfficiency,
        scale: scale
      )
    }
    guard materials.count == row.materials.count else { return nil }
    let materialCost = sumProjected(materials.map(\.quote.total))
    let installationCost = scaledAmount(row.installationCost, by: scale)
    let productionCost = sumProjected([materialCost, installationCost])
    let grossRevenue = scaledAmount(row.grossRevenue, by: scale)
    let salesTax = scaledAmount(row.salesTax, by: scale)
    let brokerFee = scaledAmount(row.brokerFee, by: scale)
    let deductions = sumProjected([salesTax, brokerFee])
    let netRevenue = differenceProjected(grossRevenue, deductions)
    let contribution = differenceProjected(netRevenue, productionCost)
    let roi: Double?
    if let contribution, let productionCost, productionCost > 0 {
      roi = finiteProjected(contribution / productionCost)
    } else {
      roi = nil
    }
    let iskPerHour = contribution.flatMap {
      durationSeconds > 0
        ? finiteProjected($0 / (Double(durationSeconds) / 3_600)) : nil
    }
    let totalVolume = row.packagedVolumePerUnit.flatMap {
      finiteProjected($0 * Double(producedQuantity))
    }
    let iskPerCubicMeter = contribution.flatMap { profit in
      totalVolume.flatMap { $0 > 0 ? finiteProjected(profit / $0) : nil }
    }
    var warnings = row.warnings.filter {
      $0.code != "manufacturing-opportunity.run-projection"
    }
    if requestedRuns != row.runs
      || materialEfficiency != row.materialEfficiency
      || timeEfficiency != row.timeEfficiency
    {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.run-projection",
          message:
            "This item-only Runs/ME/TE scenario reuses the captured weighted Main Hub unit prices. It does not claim newly fetched market depth; run the full Main Hub update for a fresh depth snapshot.",
          severity: .information
        )
      )
    }
    if materialEfficiency != row.materialEfficiency,
      row.facilityMaterialMultiplier == nil
        || row.materials.contains(where: { $0.baseQuantityPerRun == nil })
    {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.efficiency-approximation",
          message:
            "This older saved scan does not contain every exact SDE rounding input. Update Main Hub Opportunities before treating the changed ME result as final.",
          severity: .warning
        )
      )
    }
    return ManufacturingOpportunityRow(
      blueprintTypeID: row.blueprintTypeID,
      productTypeID: row.productTypeID,
      productName: row.productName,
      categoryName: row.categoryName,
      groupName: row.groupName,
      activityKind: row.activityKind,
      metaGroupID: row.metaGroupID,
      techLevel: row.techLevel,
      facilityName: row.facilityName,
      facilityMaterialMultiplier: row.facilityMaterialMultiplier,
      facilityTimeMultiplier: row.facilityTimeMultiplier,
      activityDurationSecondsPerRun: row.activityDurationSecondsPerRun,
      runs: requestedRuns,
      outputPerRun: row.outputPerRun,
      producedQuantity: producedQuantity,
      materialEfficiency: materialEfficiency,
      timeEfficiency: timeEfficiency,
      durationSeconds: durationSeconds,
      observedDailyDemand: row.observedDailyDemand,
      previousDayDemand: row.previousDayDemand,
      averageDailyDemand: row.averageDailyDemand,
      recordedDemandDayCount: row.recordedDemandDayCount,
      demandChangeFromPreviousDayPercent: row.demandChangeFromPreviousDayPercent,
      activeBuyDemand: row.activeBuyDemand,
      activeSellSupply: row.activeSellSupply,
      materials: materials,
      materialCost: materialCost,
      installationCost: installationCost,
      productionCostBeforeBlueprintAndLogistics: productionCost,
      grossRevenue: grossRevenue,
      salesTax: salesTax,
      brokerFee: brokerFee,
      netRevenue: netRevenue,
      contributionProfit: contribution,
      returnOnInvestment: roi,
      iskPerHour: iskPerHour,
      iskPerCubicMeter: iskPerCubicMeter,
      packagedVolumePerUnit: row.packagedVolumePerUnit,
      warnings: warnings
    )
  }

  /// Runs with different ME/TE: materials and duration are the sums of the
  /// parts; revenue, installation and the displayed ME/TE follow the part
  /// with the most runs (owner decision 29.11.2026).
  public static func project(
    _ row: ManufacturingOpportunityRow,
    parts: [ManufacturingOpportunityEfficiencyPart]
  ) -> ManufacturingOpportunityRow? {
    let usable = parts.filter { $0.runs > 0 }
    guard
      let main = usable.enumerated().max(by: {
        $0.element.runs != $1.element.runs
          ? $0.element.runs < $1.element.runs : $0.offset > $1.offset
      })?.element
    else { return nil }
    let totalRuns = usable.reduce(0) { $0 + $1.runs }
    guard
      let full = project(
        row,
        requestedRuns: totalRuns,
        materialEfficiency: main.efficiency.materialEfficiency,
        timeEfficiency: main.efficiency.timeEfficiency
      )
    else { return nil }
    guard usable.count > 1, row.supportsBlueprintEfficiency else { return full }
    let partRows = usable.compactMap {
      project(
        row,
        requestedRuns: $0.runs,
        materialEfficiency: $0.efficiency.materialEfficiency,
        timeEfficiency: $0.efficiency.timeEfficiency
      )
    }
    guard partRows.count == usable.count,
      partRows.allSatisfy({ $0.materials.count == full.materials.count })
    else { return nil }
    let materials = full.materials.enumerated().map { index, material in
      let pieces = partRows.map { $0.materials[index] }
      let quantity = pieces.reduce(Int64(0)) { $0 + $1.quantity }
      let totals = pieces.map(\.quote.total)
      let total = totals.contains(where: { $0 == nil })
        ? nil : finiteProjected(totals.compactMap { $0 }.reduce(0, +))
      let quote = PriceQuote(
        id: UUID(),
        typeID: material.quote.typeID,
        quantity: quantity,
        scenario: material.quote.scenario,
        total: total,
        weightedUnitPrice: material.quote.weightedUnitPrice,
        filledQuantity: total == nil ? 0 : quantity,
        capturedAt: material.quote.capturedAt,
        source: material.quote.source,
        warnings: material.quote.warnings
      )
      var merged = ManufacturingOpportunityMaterial(
        typeID: material.typeID,
        name: material.name,
        baseQuantityPerRun: material.baseQuantityPerRun,
        quantity: quantity,
        quote: quote,
        packagedVolumePerUnit: material.packagedVolumePerUnit,
        componentBuild: material.componentBuild
      )
      merged.purchaseAllocations = material.purchaseAllocations.map {
        PurchaseAllocationScaling.scaled($0, to: quantity)
      }
      return merged
    }
    let durations = partRows.map(\.durationSeconds)
    let duration = durations.reduce(Int64(0)) {
      let sum = $0.addingReportingOverflow($1)
      return sum.overflow ? .max : sum.partialValue
    }
    let materialCost = sumProjected(materials.map(\.quote.total))
    let productionCost = sumProjected([materialCost, full.installationCost])
    let contribution = differenceProjected(full.netRevenue, productionCost)
    let roi: Double? =
      if let contribution, let productionCost, productionCost > 0 {
        finiteProjected(contribution / productionCost)
      } else {
        nil
      }
    let iskPerHour = contribution.flatMap {
      duration > 0 ? finiteProjected($0 / (Double(duration) / 3_600)) : nil
    }
    let totalVolume = full.packagedVolumePerUnit.flatMap {
      finiteProjected($0 * Double(full.producedQuantity))
    }
    let iskPerCubicMeter = contribution.flatMap { profit in
      totalVolume.flatMap { $0 > 0 ? finiteProjected(profit / $0) : nil }
    }
    return ManufacturingOpportunityRow(
      blueprintTypeID: full.blueprintTypeID,
      productTypeID: full.productTypeID,
      productName: full.productName,
      categoryName: full.categoryName,
      groupName: full.groupName,
      activityKind: full.activityKind,
      metaGroupID: full.metaGroupID,
      techLevel: full.techLevel,
      facilityName: full.facilityName,
      facilityMaterialMultiplier: full.facilityMaterialMultiplier,
      facilityTimeMultiplier: full.facilityTimeMultiplier,
      activityDurationSecondsPerRun: full.activityDurationSecondsPerRun,
      runs: full.runs,
      outputPerRun: full.outputPerRun,
      producedQuantity: full.producedQuantity,
      materialEfficiency: full.materialEfficiency,
      timeEfficiency: full.timeEfficiency,
      durationSeconds: duration,
      observedDailyDemand: full.observedDailyDemand,
      previousDayDemand: full.previousDayDemand,
      averageDailyDemand: full.averageDailyDemand,
      recordedDemandDayCount: full.recordedDemandDayCount,
      demandChangeFromPreviousDayPercent: full.demandChangeFromPreviousDayPercent,
      activeBuyDemand: full.activeBuyDemand,
      activeSellSupply: full.activeSellSupply,
      materials: materials,
      materialCost: materialCost,
      installationCost: full.installationCost,
      productionCostBeforeBlueprintAndLogistics: productionCost,
      grossRevenue: full.grossRevenue,
      salesTax: full.salesTax,
      brokerFee: full.brokerFee,
      netRevenue: full.netRevenue,
      contributionProfit: contribution,
      returnOnInvestment: roi,
      iskPerHour: iskPerHour,
      iskPerCubicMeter: iskPerCubicMeter,
      packagedVolumePerUnit: full.packagedVolumePerUnit,
      warnings: full.warnings
    )
  }

  private static func projectedMaterial(
    _ material: ManufacturingOpportunityMaterial,
    row: ManufacturingOpportunityRow,
    requestedRuns: Int,
    materialEfficiency: Int,
    scale: Double
  ) -> ManufacturingOpportunityMaterial? {
    let quantity: Int64
    let usedApproximation: Bool
    if row.effectiveActivityKind == .reaction,
      let baseQuantity = material.baseQuantityPerRun,
      let facilityMultiplier = row.facilityMaterialMultiplier,
      baseQuantity > 0,
      facilityMultiplier.isFinite,
      facilityMultiplier > 0,
      let rawQuantity = multiplied(baseQuantity, by: requestedRuns)
    {
      let value = Double(rawQuantity) * facilityMultiplier
      guard value.isFinite, value > 0, value < Double(Int64.max) else {
        return nil
      }
      quantity = max(Int64(requestedRuns), Int64(ceil(value)))
      usedApproximation = false
    } else if let baseQuantity = material.baseQuantityPerRun,
      let facilityMultiplier = row.facilityMaterialMultiplier,
      baseQuantity > 0,
      facilityMultiplier.isFinite,
      facilityMultiplier > 0
    {
      quantity = IndustryPlanner.manufacturingMaterialQuantity(
        baseQuantity: baseQuantity,
        runs: requestedRuns,
        materialEfficiency: materialEfficiency,
        facilityMultiplier: facilityMultiplier
      )
      usedApproximation = false
    } else if materialEfficiency == row.materialEfficiency,
      let scaled = scaledInteger(
        material.quantity,
        fromRuns: row.runs,
        toRuns: requestedRuns
      )
    {
      quantity = scaled
      usedApproximation = false
    } else {
      let oldFactor = 1 - Double(row.materialEfficiency) / 100
      let newFactor = 1 - Double(materialEfficiency) / 100
      guard oldFactor > 0,
        let scaledRuns = scaledInteger(
          material.quantity,
          fromRuns: row.runs,
          toRuns: requestedRuns
        ),
        let approximated = finiteProjected(
          Double(scaledRuns) * newFactor / oldFactor
        ),
        approximated > 0,
        approximated < Double(Int64.max)
      else { return nil }
      quantity = Int64(ceil(approximated))
      usedApproximation = true
    }
    var warnings = material.quote.warnings.filter {
      $0.code != "manufacturing-opportunity.run-projection"
        && $0.code != "manufacturing-opportunity.efficiency-approximation"
    }
    if row.runs != requestedRuns {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.run-projection",
          message:
            "The run-specific estimate reuses this quote's captured weighted unit price; additional market depth was not fetched.",
          severity: .information,
          source: material.quote.source
        )
      )
    }
    if usedApproximation {
      warnings.append(
        DomainWarning(
          code: "manufacturing-opportunity.efficiency-approximation",
          message:
            "This older saved scan has no published base material quantity. The changed ME quantity is an explicitly marked approximation; update Main Hub Opportunities for exact SDE rounding.",
          severity: .warning,
          source: material.quote.source
        )
      )
    }
    let total =
      material.quote.weightedUnitPrice.flatMap {
        finiteProjected($0 * Double(quantity))
      } ?? scaledAmount(material.quote.total, by: scale)
    let quote = PriceQuote(
      id: UUID(),
      typeID: material.quote.typeID,
      quantity: quantity,
      scenario: material.quote.scenario,
      total: total,
      weightedUnitPrice: material.quote.weightedUnitPrice,
      filledQuantity: total == nil ? 0 : quantity,
      capturedAt: material.quote.capturedAt,
      source: material.quote.source,
      warnings: warnings
    )
    var projected = ManufacturingOpportunityMaterial(
      typeID: material.typeID,
      name: material.name,
      baseQuantityPerRun: material.baseQuantityPerRun,
      quantity: quantity,
      quote: quote,
      packagedVolumePerUnit: material.packagedVolumePerUnit,
      componentBuild: material.componentBuild
    )
    projected.purchaseAllocations = material.purchaseAllocations.map {
      PurchaseAllocationScaling.scaled($0, to: quantity)
    }
    return projected
  }

  private static func projectedDuration(
    _ row: ManufacturingOpportunityRow,
    requestedRuns: Int,
    timeEfficiency: Int
  ) -> Int64? {
    if let base = row.activityDurationSecondsPerRun,
      let multiplier = row.facilityTimeMultiplier,
      base > 0,
      multiplier.isFinite,
      multiplier > 0
    {
      let efficiencyMultiplier =
        row.supportsBlueprintEfficiency
        ? (1 - Double(timeEfficiency) / 100) : 1
      let value =
        Double(base) * Double(requestedRuns) * multiplier
        * efficiencyMultiplier
      guard value.isFinite, value > 0, value < Double(Int64.max) else {
        return nil
      }
      return Int64(ceil(value))
    }
    if timeEfficiency == row.timeEfficiency {
      return scaledInteger(
        row.durationSeconds,
        fromRuns: row.runs,
        toRuns: requestedRuns
      )
    }
    let oldFactor = 1 - Double(row.timeEfficiency) / 100
    let newFactor = 1 - Double(timeEfficiency) / 100
    guard oldFactor > 0,
      let scaledRuns = scaledInteger(
        row.durationSeconds,
        fromRuns: row.runs,
        toRuns: requestedRuns
      ),
      let value = finiteProjected(Double(scaledRuns) * newFactor / oldFactor),
      value >= 0,
      value < Double(Int64.max)
    else { return nil }
    return Int64(ceil(value))
  }

  private static func multiplied(_ value: Int64, by multiplier: Int) -> Int64? {
    let (result, overflow) = value.multipliedReportingOverflow(
      by: Int64(multiplier)
    )
    return overflow || result <= 0 ? nil : result
  }

  private static func scaledInteger(
    _ value: Int64,
    fromRuns: Int,
    toRuns: Int
  ) -> Int64? {
    guard value >= 0, fromRuns > 0, toRuns > 0 else { return nil }
    let (product, overflow) = value.multipliedReportingOverflow(
      by: Int64(toRuns)
    )
    guard !overflow else { return nil }
    let divisor = Int64(fromRuns)
    let quotient = product / divisor
    return product % divisor == 0 ? quotient : quotient + 1
  }

  private static func scaledAmount(_ value: Double?, by scale: Double) -> Double? {
    guard let value else { return nil }
    return finiteProjected(value * scale)
  }

  private static func sumProjected(_ values: [Double?]) -> Double? {
    var total = 0.0
    for value in values {
      guard let value, value.isFinite, value >= 0 else { return nil }
      total += value
      guard total.isFinite else { return nil }
    }
    return total
  }

  private static func differenceProjected(
    _ lhs: Double?,
    _ rhs: Double?
  ) -> Double? {
    guard let lhs, let rhs else { return nil }
    return finiteProjected(lhs - rhs)
  }

  private static func finiteProjected(_ value: Double) -> Double? {
    value.isFinite ? value : nil
  }
}

/// Sale route of an opportunity row. Materials always start at the Main Hub.
public enum ManufacturingOpportunitySaleRoute: Equatable, Sendable {
  /// Main Hub → production → back to the Main Hub (historical behavior).
  case mainHubRoundTrip
  /// Main Hub → production at or near the Home Hub; no return leg.
  case homeHub(ProcurementLocation)
  /// Like `homeHub`, plus the separately calculated Home → Coalition transport.
  /// `nil` marks that transport as unavailable.
  case coalitionHub(
    homeHub: ProcurementLocation,
    onwardTransportCost: Double?
  )

  public var isCoalition: Bool {
    if case .coalitionHub = self { return true }
    return false
  }
}

public enum ManufacturingOpportunityScenarioProjector {
  /// Profit that the selected run batch can realize against observed exact-hub
  /// daily demand. Demand below the produced quantity reduces the potential;
  /// demand at or above the batch quantity cannot exceed the batch profit.
  public static func dailyProfitPotential(
    for row: ManufacturingOpportunityRow,
    costs: ManufacturingOpportunityCostProjection
  ) -> Double? {
    guard let demand = row.observedDailyDemand,
      demand >= 0,
      row.producedQuantity > 0,
      let profit = costs.profit,
      profit.isFinite
    else { return nil }
    let unitProfit = profit / Double(row.producedQuantity)
    let sellableUnits = min(row.producedQuantity, demand)
    return finite(unitProfit * Double(sellableUnits))
  }

  public static func estimatedSellThroughDays(
    for row: ManufacturingOpportunityRow
  ) -> Double? {
    guard let demand = row.observedDailyDemand, demand > 0,
      row.producedQuantity > 0
    else { return nil }
    return finite(Double(row.producedQuantity) / Double(demand))
  }

  /// Without a contract context no BPC contract price is known, so an
  /// enabled Blueprint allocation is reported as missing.
  public static func costs(
    for row: ManufacturingOpportunityRow,
    sheet: ManufacturingOpportunityCostSheet
  ) -> ManufacturingOpportunityCostProjection {
    let manualHauling = selected(
      sheet.includesHauling,
      value: sheet.haulingCostPerBatch
    )
    return costs(for: row, sheet: sheet, logisticsCost: manualHauling)
  }

  public static func costs(
    for row: ManufacturingOpportunityRow,
    sheet: ManufacturingOpportunityCostSheet,
    logistics: ManufacturingOpportunityLogisticsProjection
  ) -> ManufacturingOpportunityCostProjection {
    var projection = costs(for: row, sheet: sheet, logisticsCost: logistics.cost)
    projection.onwardTransportCost = logistics.onwardTransportCost
    return projection
  }

  /// Runs, Blueprint source and ME/TE of one scanned row (owner decision
  /// 29.11.2026). Without an explicit ME or TE the Blueprint source decides:
  /// own Blueprints at the production location and bought BPC Contracts bring
  /// their ME/TE, every other run uses the Planner preset. BPC Contracts are
  /// chosen by price plus materials. An explicit ME or TE overrides both
  /// values for every run.
  public static func scenario(
    for scannedRow: ManufacturingOpportunityRow,
    requestedRuns: Int? = nil,
    materialEfficiency requestedME: Int? = nil,
    timeEfficiency requestedTE: Int? = nil,
    contract: ManufacturingOpportunityContractContext?
  ) -> ManufacturingOpportunityScenario? {
    let runs = requestedRuns ?? scannedRow.runs
    guard scannedRow.supportsBlueprintEfficiency else {
      guard
        let row = runs == scannedRow.runs
          ? scannedRow
          : ManufacturingOpportunityRunProjector.project(
            scannedRow,
            requestedRuns: runs
          )
      else { return nil }
      return ManufacturingOpportunityScenario(
        row: row,
        acquisition: contract.map {
          ManufacturingOpportunityBlueprintAcquisitionProjector.project(
            row: row,
            context: $0
          )
        }
      )
    }
    let preset = ManufacturingOpportunityEfficiencyDefaults.resolve(
      for: scannedRow,
      loyaltyStoreBlueprintTypeIDs: contract?.loyaltyStoreBlueprintTypeIDs ?? []
    )
    let materialEfficiency = requestedME ?? preset.materialEfficiency
    let timeEfficiency = requestedTE ?? preset.timeEfficiency
    guard
      let base = ManufacturingOpportunityRunProjector.project(
        scannedRow,
        requestedRuns: runs,
        materialEfficiency: materialEfficiency,
        timeEfficiency: timeEfficiency
      )
    else { return nil }
    guard let contract else {
      return ManufacturingOpportunityScenario(row: base, acquisition: nil)
    }
    let acquisition = ManufacturingOpportunityBlueprintAcquisitionProjector.project(
      row: base,
      context: contract,
      materialCost: materialCostOfRuns(base)
    )
    guard requestedME == nil, requestedTE == nil,
      !acquisition.efficiencyParts.isEmpty,
      let row = ManufacturingOpportunityRunProjector.project(
        scannedRow,
        parts: acquisition.efficiencyParts
      )
    else {
      return ManufacturingOpportunityScenario(row: base, acquisition: acquisition)
    }
    return ManufacturingOpportunityScenario(row: row, acquisition: acquisition)
  }

  /// Materials of `runs` runs of `row` at an ME, from its captured unit
  /// prices; used to choose BPC Contracts as the Planner does.
  public static func materialCostOfRuns(
    _ row: ManufacturingOpportunityRow
  ) -> (_ runs: Int, _ materialEfficiency: Int) -> Double? {
    { runs, materialEfficiency in
      ManufacturingOpportunityRunProjector.project(
        row,
        requestedRuns: runs,
        materialEfficiency: materialEfficiency,
        timeEfficiency: row.timeEfficiency
      )?.materialCost
    }
  }

  /// Market costs plus the public-contract sale of the same scenario.
  public static func costs(
    for row: ManufacturingOpportunityRow,
    sheet: ManufacturingOpportunityCostSheet,
    logistics: ManufacturingOpportunityLogisticsProjection,
    contract: ManufacturingOpportunityContractContext,
    acquisition precomputed: ManufacturingOpportunityBlueprintAcquisition? = nil
  ) -> ManufacturingOpportunityCostProjection {
    let acquisition =
      precomputed
      ?? ManufacturingOpportunityBlueprintAcquisitionProjector.project(
        row: row,
        context: contract,
        materialCost: row.supportsBlueprintEfficiency ? materialCostOfRuns(row) : nil
      )
    var projection = costs(
      for: row,
      sheet: sheet,
      logisticsCost: logistics.cost,
      blueprintAcquisition: acquisition
    )
    projection.onwardTransportCost = logistics.onwardTransportCost
    projection.blueprintAcquisition = acquisition
    projection.contract = ManufacturingOpportunityContractProjector.project(
      row: row,
      totalCost: projection.totalCost,
      context: contract
    )
    return projection
  }

  public static func logistics(
    for row: ManufacturingOpportunityRow,
    procurement: ManufacturingOpportunityProcurementProjection,
    configuration: LogisticsConfiguration?,
    mainHub: ProcurementLocation,
    warehouseIsAvailable: Bool,
    route: ManufacturingOpportunitySaleRoute = .mainHubRoundTrip,
    purchaseSources: [ManufacturingOpportunityPurchaseSource]? = nil
  ) -> ManufacturingOpportunityLogisticsProjection {
    guard let configuration else {
      return ManufacturingOpportunityLogisticsProjection(
        cost: nil,
        legs: [],
        warnings: [
          DomainWarning(
            code: "manufacturing-opportunity.logistics-snapshot-missing",
            message:
              "The saved opportunity scan has no logistics configuration. Update the scan before using profit, ROI or ISK rates.",
            severity: .blocking
          )
        ]
      )
    }
    if route != .mainHubRoundTrip {
      return saleHubLogistics(
        for: row,
        procurement: procurement,
        configuration: configuration,
        mainHub: mainHub,
        warehouseIsAvailable: warehouseIsAvailable,
        route: route,
        purchaseSources: purchaseSources
      )
    }
    let homeHub = configuration.homeTradeHub
    let configuredProductionLocation = configuration.productionLocationName
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let productionLocation =
      configuredProductionLocation.isEmpty
      ? homeHub.name : configuredProductionLocation
    let productionIsMainHub =
      productionLocation.compare(
        mainHub.name,
        options: [.caseInsensitive, .diacriticInsensitive]
      ) == .orderedSame
      || configuredProductionLocation.isEmpty
        && mainHub.representsSameLocation(as: homeHub)
    if productionIsMainHub {
      return ManufacturingOpportunityLogisticsProjection(
        cost: 0,
        legs: [],
        warnings: []
      )
    }
    guard configuration.isEnabled else {
      return unavailableLogistics(
        code: "manufacturing-opportunity.round-trip-logistics-disabled",
        message:
          "The Main Hub and Home Hub differ, but Profile logistics is disabled. Round-trip logistics and profit remain unavailable instead of being treated as zero."
      )
    }
    // Main → Home and Home → Main follow the leg choice of the logistics
    // settings (owner request 27.10.2026).
    let inboundPricing: LogisticsContractPricing
    switch contractPricing(configuration, leg: .mainToHome) {
    case .success(let pricing): inboundPricing = pricing
    case .failure(let failure): return failure.projection
    }
    let outboundPricing: LogisticsContractPricing
    switch contractPricing(configuration, leg: .homeToMain) {
    case .success(let pricing): outboundPricing = pricing
    case .failure(let failure): return failure.projection
    }

    var legs: [LogisticsCostLeg] = []
    var warnings: [DomainWarning] = []
    guard warehouseIsAvailable else {
      return unavailableLogistics(
        code: "manufacturing-opportunity.production-warehouse-unavailable",
        message:
          "The production warehouse snapshot is unavailable, so the quantity that must be hauled from the Main Hub cannot be determined."
      )
    }
    switch inboundLegs(
      for: row,
      procurement: procurement,
      configuration: configuration,
      mainHub: mainHub,
      mainHubPricing: inboundPricing,
      productionLocation: productionLocation,
      purchaseSources: purchaseSources
    ) {
    case .success(let inbound):
      legs.append(contentsOf: inbound.legs)
      warnings.append(contentsOf: inbound.warnings)
    case .failure(let failure):
      return failure.projection
    }
    let outbound = LogisticsCostCalculator.calculateLegs(
      kind: .outboundProducts,
      origin: productionLocation,
      destination: mainHub.name,
      cargo: [
        LogisticsCargoItem(
          typeID: row.productTypeID,
          quantity: row.producedQuantity,
          collateral: row.grossRevenue,
          packagedVolumePerUnit: row.packagedVolumePerUnit
        )
      ],
      pricing: outboundPricing
    )
    legs.append(contentsOf: outbound.legs)
    warnings.append(contentsOf: outbound.warnings)
    guard !warnings.contains(where: { $0.severity == .blocking }) else {
      return ManufacturingOpportunityLogisticsProjection(
        cost: nil,
        legs: [],
        warnings: warnings
      )
    }
    let total = legs.reduce(0) { $0 + $1.roundedCharge }
    guard total.isFinite, total >= 0 else {
      return unavailableLogistics(
        code: "logistics.invalid-total",
        message: "The logistics total exceeded safe numeric limits."
      )
    }
    return ManufacturingOpportunityLogisticsProjection(
      cost: total,
      legs: legs,
      warnings: warnings
    )
  }

  /// Home- and Coalition-Hub sales: materials travel from the Main Hub to the
  /// production location; the product is not returned to the Main Hub. Like the
  /// Planner, a Home-Hub sale carries only this inbound leg (plus a hop from a
  /// differing production location to the Home Hub). A Coalition-Hub sale adds
  /// the separately calculated Home-to-Coalition transport; a missing amount
  /// keeps profit unavailable instead of becoming zero.
  private static func saleHubLogistics(
    for row: ManufacturingOpportunityRow,
    procurement: ManufacturingOpportunityProcurementProjection,
    configuration: LogisticsConfiguration,
    mainHub: ProcurementLocation,
    warehouseIsAvailable: Bool,
    route: ManufacturingOpportunitySaleRoute,
    purchaseSources: [ManufacturingOpportunityPurchaseSource]? = nil
  ) -> ManufacturingOpportunityLogisticsProjection {
    let homeHub: ProcurementLocation
    let onwardTransportCost: Double?
    switch route {
    case .mainHubRoundTrip:
      preconditionFailure("Main-Hub routes use the round-trip projection.")
    case .homeHub(let hub):
      homeHub = hub
      onwardTransportCost = 0
    case .coalitionHub(let hub, let cost):
      homeHub = hub
      onwardTransportCost = cost
    }
    guard let onwardTransportCost,
      onwardTransportCost.isFinite, onwardTransportCost >= 0
    else {
      return unavailableLogistics(
        code: "manufacturing-opportunity.coalition-transport-unavailable",
        message:
          "The Home Hub to Coalition Hub transport is unavailable. Coalition Hub profit, ROI and ISK rates remain unavailable instead of treating transport as zero."
      )
    }
    let configuredProductionLocation = configuration.productionLocationName
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let productionLocation =
      configuredProductionLocation.isEmpty
      ? homeHub.name : configuredProductionLocation
    let productionIsMainHub = sameLocationName(productionLocation, mainHub.name)
    let productionIsHomeHub = sameLocationName(productionLocation, homeHub.name)
    let recordedOnwardCost: Double? =
      route.isCoalition ? onwardTransportCost : nil
    if productionIsMainHub, mainHub.representsSameLocation(as: homeHub) {
      return ManufacturingOpportunityLogisticsProjection(
        cost: onwardTransportCost,
        legs: [],
        warnings: [],
        onwardTransportCost: recordedOnwardCost
      )
    }
    guard configuration.isEnabled else {
      return unavailableLogistics(
        code: "manufacturing-opportunity.sale-hub-logistics-disabled",
        message:
          "The Main Hub, production location and sale hub differ, but Profile logistics is disabled. Logistics and profit remain unavailable instead of being treated as zero."
      )
    }
    // Main → Home follows the leg choice (owner request 27.10.2026); a hop
    // from a differing production location to the Home Hub stays with the
    // Profile courier.
    var inboundPricing: LogisticsContractPricing?
    if !productionIsMainHub {
      switch contractPricing(configuration, leg: .mainToHome) {
      case .success(let pricing): inboundPricing = pricing
      case .failure(let failure): return failure.projection
      }
    }
    var homeHopPricing: LogisticsContractPricing?
    if !productionIsHomeHub {
      guard let rate = configuration.effectiveISKPerCubicMeter else {
        return unavailableLogistics(
          code: "logistics.missing-volume-rate",
          message:
            "Logistics is enabled in Profile, but the ISK per m³ rate is missing or invalid."
        )
      }
      guard let maximumVolume = configuration.effectiveMaximumContractVolumeM3
      else {
        return unavailableLogistics(
          code: "logistics.invalid-volume-limit",
          message:
            "Logistics is enabled in Profile, but the contract volume limit is invalid."
        )
      }
      homeHopPricing = LogisticsContractPricing(
        iskPerCubicMeter: rate,
        maximumContractVolumeM3: maximumVolume,
        chargeMode: configuration.contractChargeMode
      )
    }
    guard warehouseIsAvailable else {
      return unavailableLogistics(
        code: "manufacturing-opportunity.production-warehouse-unavailable",
        message:
          "The production warehouse snapshot is unavailable, so the quantity that must be hauled from the Main Hub cannot be determined."
      )
    }
    var legs: [LogisticsCostLeg] = []
    var warnings: [DomainWarning] = []
    if let inboundPricing {
      switch inboundLegs(
        for: row,
        procurement: procurement,
        configuration: configuration,
        mainHub: mainHub,
        mainHubPricing: inboundPricing,
        productionLocation: productionLocation,
        purchaseSources: purchaseSources
      ) {
      case .success(let inbound):
        legs.append(contentsOf: inbound.legs)
        warnings.append(contentsOf: inbound.warnings)
      case .failure(let failure):
        return failure.projection
      }
    }
    if let homeHopPricing {
      let toHomeHub = LogisticsCostCalculator.calculateLegs(
        kind: .outboundProducts,
        origin: productionLocation,
        destination: homeHub.name,
        cargo: [
          LogisticsCargoItem(
            typeID: row.productTypeID,
            quantity: row.producedQuantity,
            collateral: row.grossRevenue,
            packagedVolumePerUnit: row.packagedVolumePerUnit
          )
        ],
        pricing: homeHopPricing
      )
      legs.append(contentsOf: toHomeHub.legs)
      warnings.append(contentsOf: toHomeHub.warnings)
    }
    guard !warnings.contains(where: { $0.severity == .blocking }) else {
      return ManufacturingOpportunityLogisticsProjection(
        cost: nil,
        legs: [],
        warnings: warnings
      )
    }
    let total = legs.reduce(onwardTransportCost) { $0 + $1.roundedCharge }
    guard total.isFinite, total >= 0 else {
      return unavailableLogistics(
        code: "logistics.invalid-total",
        message: "The logistics total exceeded safe numeric limits."
      )
    }
    return ManufacturingOpportunityLogisticsProjection(
      cost: total,
      legs: legs,
      warnings: warnings,
      onwardTransportCost: recordedOnwardCost
    )
  }

  private struct LegPricingFailure: Error {
    let projection: ManufacturingOpportunityLogisticsProjection
  }

  private static func contractPricing(
    _ configuration: LogisticsConfiguration,
    leg: HubTransportLeg
  ) -> Result<LogisticsContractPricing, LegPricingFailure> {
    switch configuration.legPricing(for: leg) {
    case .contract(let pricing):
      return .success(pricing)
    case .unavailable(let warning):
      return .failure(
        LegPricingFailure(
          projection: unavailableLogistics(
            code: warning.code,
            message: warning.message
          )
        )
      )
    case .selfJump:
      return .failure(
        LegPricingFailure(
          projection: unavailableLogistics(
            code: "logistics.main-self-jump-unsupported",
            message:
              "A self-jump to or from the Main Hub is calculated only in Trade."
          )
        )
      )
    }
  }

  private static func sameLocationName(_ lhs: String, _ rhs: String) -> Bool {
    lhs.compare(rhs, options: [.caseInsensitive, .diacriticInsensitive])
      == .orderedSame
  }

  /// Units still to buy per purchase location, in the scan's proportions of
  /// each material (owner decision 29.11.2026). A material without recorded
  /// locations comes from the Main Hub, as before.
  static func inboundCargoByLocation(
    for row: ManufacturingOpportunityRow,
    procurement: ManufacturingOpportunityProcurementProjection,
    mainHub: ProcurementLocation
  ) -> [(location: ProcurementLocation, cargo: [LogisticsCargoItem])] {
    let sourcingByTypeID = procurement.lines.reduce(
      into: [Int64: ManufacturingOpportunitySourcingLine]()
    ) { result, line in
      result[line.typeID] = line
    }
    var order: [ProcurementLocation] = []
    var cargoByLocation: [ProcurementLocation: [LogisticsCargoItem]] = [:]
    func add(_ item: LogisticsCargoItem, at location: ProcurementLocation) {
      let key = order.first { $0.representsSameLocation(as: location) } ?? location
      if cargoByLocation[key] == nil { order.append(key) }
      cargoByLocation[key, default: []].append(item)
    }
    for material in row.materials {
      guard let sourcing = sourcingByTypeID[material.typeID], sourcing.toBuy > 0
      else { continue }
      let allocations = PurchaseAllocationScaling.scaled(
        material.purchaseAllocations ?? [],
        to: sourcing.toBuy
      )
      guard !allocations.isEmpty else {
        add(
          LogisticsCargoItem(
            typeID: material.typeID,
            quantity: sourcing.toBuy,
            collateral: sourcing.purchaseCashRequirement,
            packagedVolumePerUnit: material.packagedVolumePerUnit
          ),
          at: mainHub
        )
        continue
      }
      for allocation in allocations {
        add(
          LogisticsCargoItem(
            typeID: material.typeID,
            quantity: allocation.quantity,
            collateral: allocation.total,
            packagedVolumePerUnit: material.packagedVolumePerUnit
          ),
          at: allocation.location
        )
      }
    }
    return order.map { ($0, cargoByLocation[$0] ?? []) }
  }

  /// Inbound legs from every purchase location to the production location,
  /// priced like the Planner: the Main Hub by its leg choice, the Home Hub
  /// without transport, the Coalition Hub and comparison markets by their
  /// routes.
  private static func inboundLegs(
    for row: ManufacturingOpportunityRow,
    procurement: ManufacturingOpportunityProcurementProjection,
    configuration: LogisticsConfiguration,
    mainHub: ProcurementLocation,
    mainHubPricing: LogisticsContractPricing,
    productionLocation: String,
    purchaseSources: [ManufacturingOpportunityPurchaseSource]?
  ) -> Result<(legs: [LogisticsCostLeg], warnings: [DomainWarning]), LegPricingFailure> {
    var legs: [LogisticsCostLeg] = []
    var warnings: [DomainWarning] = []
    for (location, cargo) in inboundCargoByLocation(
      for: row,
      procurement: procurement,
      mainHub: mainHub
    ) where !cargo.isEmpty {
      let pricing: LogisticsContractPricing
      if location.representsSameLocation(as: mainHub) {
        pricing = mainHubPricing
      } else if let source = purchaseSources?.first(where: {
        $0.location.representsSameLocation(as: location)
      }) {
        guard let route = source.route else { continue }
        switch configuration.pricing(for: route) {
        case .contract(let routePricing):
          pricing = routePricing
        case .unavailable(let warning):
          return .failure(
            LegPricingFailure(
              projection: unavailableLogistics(code: warning.code, message: warning.message)
            )
          )
        case .selfJump:
          return .failure(
            LegPricingFailure(
              projection: unavailableLogistics(
                code: "logistics.self-jump-not-contract",
                message:
                  "This leg is carried by an own Jump Freighter and has no courier contracts."
              )
            )
          )
        }
      } else {
        pricing = mainHubPricing
      }
      let inbound = LogisticsCostCalculator.calculateLegs(
        kind: .inboundMaterials,
        origin: location.name,
        destination: productionLocation,
        cargo: cargo,
        pricing: pricing
      )
      legs.append(contentsOf: inbound.legs)
      warnings.append(contentsOf: inbound.warnings)
    }
    return .success((legs, warnings))
  }

  private static func costs(
    for row: ManufacturingOpportunityRow,
    sheet: ManufacturingOpportunityCostSheet,
    logisticsCost: Double?,
    blueprintAcquisition: ManufacturingOpportunityBlueprintAcquisition? = nil
  ) -> ManufacturingOpportunityCostProjection {
    let installation = selected(
      sheet.includesInstallation,
      value: row.installationCost
    )
    // The acquired runs and the replacement value of own BPC runs are
    // charged; an unavailable BPC-only route keeps the total unavailable. A
    // missing part adds nothing; the acquisition marks it.
    let blueprintAllocation: Double? =
      switch blueprintAcquisition?.state {
      case .notRequired?, nil:
        0
      case .owned?, .contract?, .loyaltyStore?, .invention?, .originalPurchase?,
        .costMissing?, .unavailable?:
        blueprintAcquisition?.cost
      }
    let totalCost = sum([
      row.materialCost,
      installation,
      blueprintAllocation,
      logisticsCost,
    ])
    let salesTax = selected(sheet.includesSalesTax, value: row.salesTax)
    let brokerFee = selected(sheet.includesBrokerFee, value: row.brokerFee)
    let deductions = sum([salesTax, brokerFee])
    let netRevenue = difference(row.grossRevenue, deductions)
    let profit = difference(netRevenue, totalCost)
    let roi: Double?
    if let profit, let totalCost, totalCost > 0 {
      roi = finite(profit / totalCost)
    } else {
      roi = nil
    }
    let iskPerHour = profit.flatMap {
      row.durationSeconds > 0
        ? finite($0 / (Double(row.durationSeconds) / 3_600)) : nil
    }
    let totalVolume = row.packagedVolumePerUnit.flatMap {
      finite($0 * Double(row.producedQuantity))
    }
    let iskPerCubicMeter = profit.flatMap { acceptedProfit in
      totalVolume.flatMap {
        $0 > 0 ? finite(acceptedProfit / $0) : nil
      }
    }
    return ManufacturingOpportunityCostProjection(
      materialCost: row.materialCost,
      installationCost: installation,
      blueprintAllocation: blueprintAllocation,
      logisticsCost: logisticsCost,
      totalCost: totalCost,
      grossRevenue: row.grossRevenue,
      salesTax: salesTax,
      brokerFee: brokerFee,
      netRevenue: netRevenue,
      profit: profit,
      returnOnInvestment: roi,
      iskPerHour: iskPerHour,
      iskPerCubicMeter: iskPerCubicMeter
    )
  }

  private static func unavailableLogistics(
    code: String,
    message: String
  ) -> ManufacturingOpportunityLogisticsProjection {
    ManufacturingOpportunityLogisticsProjection(
      cost: nil,
      legs: [],
      warnings: [
        DomainWarning(code: code, message: message, severity: .blocking)
      ]
    )
  }

  public static func procurement(
    for row: ManufacturingOpportunityRow,
    factualWarehouseQuantities: [Int64: Int64],
    protectedQuantities: [Int64: Int64],
    reservedQuantities: [Int64: Int64]
  ) -> ManufacturingOpportunityProcurementProjection {
    let lines = row.materials.map { material in
      sourcingLine(
        material,
        factualQuantity: factualWarehouseQuantities[material.typeID, default: 0],
        protectedQuantity: protectedQuantities[material.typeID, default: 0],
        reservedQuantity: reservedQuantities[material.typeID, default: 0]
      )
    }
    return ManufacturingOpportunityProcurementProjection(
      lines: lines,
      warehouseReplacementValue: sum(
        lines.map(\.warehouseReplacementValue)
      ),
      purchaseCashRequirement: sum(
        lines.map(\.purchaseCashRequirement)
      )
    )
  }

  /// Computes only the wallet cash needed for the factual material shortfall.
  /// This is the allocation-equivalent fast path for screening large candidate
  /// sets where constructing every detailed sourcing line would be wasteful.
  public static func purchaseCashRequirement(
    for row: ManufacturingOpportunityRow,
    factualWarehouseQuantities: [Int64: Int64],
    protectedQuantities: [Int64: Int64],
    reservedQuantities: [Int64: Int64]
  ) -> Double? {
    var total = 0.0
    for material in row.materials {
      let factual = max(
        0,
        factualWarehouseQuantities[material.typeID, default: 0]
      )
      let protected = min(
        factual,
        max(0, protectedQuantities[material.typeID, default: 0])
      )
      let afterProtection = factual - protected
      let reserved = min(
        afterProtection,
        max(0, reservedQuantities[material.typeID, default: 0])
      )
      let usable = afterProtection - reserved
      let toBuy = material.quantity - min(material.quantity, usable)
      guard toBuy > 0 else { continue }
      guard material.quote.isComplete,
        let unitPrice = material.quote.weightedUnitPrice,
        unitPrice.isFinite,
        unitPrice >= 0
      else { return nil }
      total += unitPrice * Double(toBuy)
      guard total.isFinite else { return nil }
    }
    return total
  }

  private static func sourcingLine(
    _ material: ManufacturingOpportunityMaterial,
    factualQuantity: Int64,
    protectedQuantity: Int64,
    reservedQuantity: Int64
  ) -> ManufacturingOpportunitySourcingLine {
    let factual = max(0, factualQuantity)
    let protected = min(factual, max(0, protectedQuantity))
    let afterProtection = factual - protected
    let reserved = min(afterProtection, max(0, reservedQuantity))
    let usable = afterProtection - reserved
    let fromWarehouse = min(material.quantity, usable)
    let toBuy = material.quantity - fromWarehouse
    let complete = material.quote.isComplete
    let unitPrice = complete ? material.quote.weightedUnitPrice : nil
    let stockValue = allocatedValue(
      quantity: fromWarehouse,
      unitPrice: unitPrice
    )
    let purchaseCash = allocatedValue(
      quantity: toBuy,
      unitPrice: unitPrice
    )
    return ManufacturingOpportunitySourcingLine(
      typeID: material.typeID,
      name: material.name,
      requiredQuantity: material.quantity,
      factualWarehouseQuantity: factual,
      protectedQuantity: protected,
      reservedQuantity: reserved,
      usableWarehouseQuantity: usable,
      fromWarehouse: fromWarehouse,
      toBuy: toBuy,
      marketFilledQuantity: material.quote.filledQuantity,
      weightedUnitPrice: unitPrice,
      warehouseReplacementValue: stockValue,
      purchaseCashRequirement: purchaseCash,
      hasCompleteMarketCoverage: complete
    )
  }

  private static func selected(_ isIncluded: Bool, value: Double?) -> Double? {
    guard isIncluded else { return 0 }
    guard let value, value.isFinite, value >= 0 else { return nil }
    return value
  }

  private static func allocatedValue(
    quantity: Int64,
    unitPrice: Double?
  ) -> Double? {
    guard quantity > 0 else { return 0 }
    guard let unitPrice, unitPrice.isFinite, unitPrice >= 0 else { return nil }
    return finite(unitPrice * Double(quantity))
  }

  private static func sum(_ values: [Double?]) -> Double? {
    var result = 0.0
    for value in values {
      guard let value, value.isFinite, value >= 0 else { return nil }
      result += value
      guard result.isFinite else { return nil }
    }
    return result
  }

  private static func difference(_ lhs: Double?, _ rhs: Double?) -> Double? {
    guard let lhs, let rhs else { return nil }
    return finite(lhs - rhs)
  }

  private static func finite(_ value: Double) -> Double? {
    value.isFinite ? value : nil
  }
}

/// Applies an optional wallet-facing ceiling to the factual material shortfall.
/// Stock already present in the production Warehouse retains its replacement
/// value in profit, but it does not consume new wallet cash and is therefore not
/// counted here.
public enum ManufacturingOpportunityBudgetFilter {
  public static func accepts(
    maximumMaterialPurchaseISK: Double?,
    purchaseCashRequirement: Double?
  ) -> Bool {
    guard let maximumMaterialPurchaseISK else { return true }
    guard maximumMaterialPurchaseISK.isFinite,
      maximumMaterialPurchaseISK >= 0,
      let purchaseCashRequirement,
      purchaseCashRequirement.isFinite,
      purchaseCashRequirement >= 0
    else { return false }
    return purchaseCashRequirement <= maximumMaterialPurchaseISK
  }
}

/// Applies the optional quick filter to the factual multi-day demand average.
/// Zero disables the filter so unavailable averages remain visible. A
/// positive threshold requires a known average and never treats unavailable
/// demand as zero.
public enum ManufacturingOpportunityAverageDemandFilter {
  public static func accepts(
    minimumAverageDailyDemand: Int64,
    averageDailyDemand: Int64?
  ) -> Bool {
    guard minimumAverageDailyDemand > 0 else { return true }
    guard let averageDailyDemand else { return false }
    return averageDailyDemand >= minimumAverageDailyDemand
  }
}

/// Figure compared by the minimum-profit filter: the row's market profit or
/// its daily profit potential, never both (owner decision 28.11.2026).
public enum ManufacturingOpportunityProfitThresholdMetric: String,
  CaseIterable, Identifiable, Sendable
{
  case profit
  case dailyProfitPotential

  public var id: Self { self }
}

/// Minimum ROI, ISK per hour and profit or daily profit potential of the
/// opportunity filters, applied to the market figures of a row. Like the
/// demand filter, zero disables a threshold and keeps unavailable values; a
/// positive threshold requires a known value at or above it.
public struct ManufacturingOpportunityMinimumResultFilter: Hashable, Sendable {
  /// Minimum ROI in percent (15 = 15 %).
  public var minimumReturnOnInvestmentPercent: Double
  public var minimumISKPerHour: Double
  public var profitMetric: ManufacturingOpportunityProfitThresholdMetric
  public var minimumProfit: Double

  public init(
    minimumReturnOnInvestmentPercent: Double = 0,
    minimumISKPerHour: Double = 0,
    profitMetric: ManufacturingOpportunityProfitThresholdMetric = .profit,
    minimumProfit: Double = 0
  ) {
    self.minimumReturnOnInvestmentPercent = Self.sanitized(
      minimumReturnOnInvestmentPercent
    )
    self.minimumISKPerHour = Self.sanitized(minimumISKPerHour)
    self.profitMetric = profitMetric
    self.minimumProfit = Self.sanitized(minimumProfit)
  }

  public static let disabled = Self()

  public var isActive: Bool {
    minimumReturnOnInvestmentPercent > 0 || minimumISKPerHour > 0
      || minimumProfit > 0
  }

  /// `dailyProfitPotential` is evaluated only while that metric is active.
  public func accepts(
    costs: ManufacturingOpportunityCostProjection,
    dailyProfitPotential: @autoclosure () -> Double?
  ) -> Bool {
    guard isActive else { return true }
    if minimumReturnOnInvestmentPercent > 0 {
      guard let roi = costs.returnOnInvestment, roi.isFinite,
        roi * 100 >= minimumReturnOnInvestmentPercent
      else { return false }
    }
    if minimumISKPerHour > 0 {
      guard let iskPerHour = costs.iskPerHour, iskPerHour.isFinite,
        iskPerHour >= minimumISKPerHour
      else { return false }
    }
    if minimumProfit > 0 {
      let value: Double? =
        switch profitMetric {
        case .profit: costs.profit
        case .dailyProfitPotential: dailyProfitPotential()
        }
      guard let value, value.isFinite, value >= minimumProfit else {
        return false
      }
    }
    return true
  }

  /// Negative, infinite or NaN input disables the threshold.
  public static func sanitized(_ value: Double) -> Double {
    value.isFinite && value > 0 ? value : 0
  }
}

/// Places where a row's Blueprint or reaction formula can be obtained
/// (owner decision 28.11.2026): a BPO sell order at the Main Hub, an own BPO
/// or BPC of any character, or an attributable BPC or BPO contract in the
/// selected contract regions. Invention and Loyalty Store do not count.
public struct ManufacturingOpportunityBlueprintSources: OptionSet, Hashable,
  Sendable
{
  public let rawValue: Int

  public init(rawValue: Int) { self.rawValue = rawValue }

  public static let market = Self(rawValue: 1 << 0)
  public static let ownAssets = Self(rawValue: 1 << 1)
  public static let contracts = Self(rawValue: 1 << 2)
  public static let all: Self = [.market, .ownAssets, .contracts]
}

public enum ManufacturingOpportunityBlueprintAvailability: Equatable,
  Sendable
{
  /// Found in at least one source.
  case available(ManufacturingOpportunityBlueprintSources)
  /// All three sources are loaded and none offers the Blueprint.
  case missing
  /// Not found in the loaded sources while the listed sources are not
  /// loaded; never treated as missing.
  case unknown(notLoaded: ManufacturingOpportunityBlueprintSources)
}

/// Blueprint type IDs per source; `nil` while a source is not loaded (no
/// Main-Hub scan, no Blueprint sync, contract index not ready).
public struct ManufacturingOpportunityBlueprintSourceIndex: Equatable,
  Sendable
{
  public var marketBlueprintTypeIDs: Set<Int64>?
  public var ownedBlueprintTypeIDs: Set<Int64>?
  public var contractBlueprintTypeIDs: Set<Int64>?

  public init(
    marketBlueprintTypeIDs: Set<Int64>? = nil,
    ownedBlueprintTypeIDs: Set<Int64>? = nil,
    contractBlueprintTypeIDs: Set<Int64>? = nil
  ) {
    self.marketBlueprintTypeIDs = marketBlueprintTypeIDs
    self.ownedBlueprintTypeIDs = ownedBlueprintTypeIDs
    self.contractBlueprintTypeIDs = contractBlueprintTypeIDs
  }

  public static let unloaded = Self()

  public func availability(
    blueprintTypeID: Int64
  ) -> ManufacturingOpportunityBlueprintAvailability {
    var found: ManufacturingOpportunityBlueprintSources = []
    var notLoaded: ManufacturingOpportunityBlueprintSources = []
    for (source, typeIDs) in [
      (ManufacturingOpportunityBlueprintSources.market, marketBlueprintTypeIDs),
      (.ownAssets, ownedBlueprintTypeIDs),
      (.contracts, contractBlueprintTypeIDs),
    ] {
      guard let typeIDs else {
        notLoaded.insert(source)
        continue
      }
      if typeIDs.contains(blueprintTypeID) { found.insert(source) }
    }
    if !found.isEmpty { return .available(found) }
    return notLoaded.isEmpty ? .missing : .unknown(notLoaded: notLoaded)
  }

  /// Main-Hub sell orders of the given Blueprint types (BPOs; BPCs cannot be
  /// listed on the market).
  public static func marketBlueprintTypeIDs(
    summary: MarketOrderSummarySnapshot,
    blueprintTypeIDs: Set<Int64>
  ) -> Set<Int64> {
    blueprintTypeIDs.filter {
      summary.pricesByType[$0]?.bestSellPrice != nil
    }
  }

  /// Blueprint types with an attributable BPC or BPO contract.
  public static func contractBlueprintTypeIDs(
    offers: [Int64: [PublicContractSearchResult]]
  ) -> Set<Int64> {
    Set(
      offers.compactMap { typeID, offers in
        offers.contains { $0.isAttributableBlueprintOffer } ? typeID : nil
      }
    )
  }

  /// Blueprint types of every own BPO or BPC; `nil` without any Blueprint
  /// snapshot, because then nothing is known about own Blueprints.
  public static func ownedBlueprintTypeIDs(
    snapshots: [[OwnedBlueprintInstance]]
  ) -> Set<Int64>? {
    guard !snapshots.isEmpty else { return nil }
    return Set(snapshots.flatMap { $0.map(\.blueprintTypeID) })
  }
}

/// "Blueprint" result filter: all rows, rows with a Blueprint source, or rows
/// whose Blueprint is missing in all three sources. Rows with unknown
/// availability appear only under `all`.
public enum ManufacturingOpportunityBlueprintAvailabilityFilter: String,
  CaseIterable, Identifiable, Sendable
{
  case all
  case available
  case missing

  public var id: Self { self }

  public func accepts(
    _ availability: ManufacturingOpportunityBlueprintAvailability
  ) -> Bool {
    switch (self, availability) {
    case (.all, _): true
    case (.available, .available): true
    case (.missing, .missing): true
    default: false
    }
  }
}

public struct ManufacturingOpportunityScreeningCandidate: Sendable {
  public let row: ManufacturingOpportunityRow
  public let purchaseCashRequirement: Double?

  public init(
    row: ManufacturingOpportunityRow,
    purchaseCashRequirement: Double?
  ) {
    self.row = row
    self.purchaseCashRequirement = purchaseCashRequirement
  }
}

/// Produces the complete ranked Main-Hub screening used by the experimental
/// workflow. Presentation decides how many rows are visible at once; this
/// domain projection deliberately has no arbitrary top-N cutoff.
public enum ManufacturingOpportunityScreening {
  public static func candidates(
    snapshot: ManufacturingOpportunitySnapshot,
    query: String,
    factualWarehouseQuantities: [Int64: Int64],
    protectedQuantities: [Int64: Int64],
    reservedQuantities: [Int64: Int64],
    maximumMaterialPurchaseISK: Double?,
    productFamilies: Set<ManufacturingOpportunityProductFamily> = Set(
      ManufacturingOpportunityProductFamily.allCases
    ),
    productionClasses: Set<ManufacturingOpportunityProductionClass> = Set(
      ManufacturingOpportunityProductionClass.allCases
    ),
    selectedCategory: String = "",
    selectedGroup: String = "",
    loyaltyStoreBlueprintsOnly: Bool = false,
    loyaltyStoreBlueprintTypeIDs: Set<Int64> = []
  ) -> [ManufacturingOpportunityScreeningCandidate] {
    let acceptedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return snapshot.rows.compactMap { row in
      guard
        acceptedQuery.isEmpty
          || row.productName.localizedCaseInsensitiveContains(acceptedQuery)
          || row.groupName.localizedCaseInsensitiveContains(acceptedQuery)
          || row.categoryName.localizedCaseInsensitiveContains(acceptedQuery)
      else { return nil }
      guard
        ManufacturingOpportunityCatalogFilter.accepts(
          activityKind: row.effectiveActivityKind,
          categoryName: row.categoryName,
          groupName: row.groupName,
          metaGroupID: row.metaGroupID,
          techLevel: row.techLevel,
          productFamilies: productFamilies,
          productionClasses: productionClasses
        ),
        selectedCategory.isEmpty || row.categoryName == selectedCategory,
        selectedGroup.isEmpty || row.groupName == selectedGroup,
        !loyaltyStoreBlueprintsOnly
          || loyaltyStoreBlueprintTypeIDs.contains(row.blueprintTypeID)
      else { return nil }
      let purchaseCashRequirement: Double?
      if maximumMaterialPurchaseISK == nil {
        // Preserve the previous inexpensive screening path when no wallet
        // ceiling is active. Exact procurement is still calculated after a
        // product is selected.
        purchaseCashRequirement = nil
      } else {
        purchaseCashRequirement =
          ManufacturingOpportunityScenarioProjector
          .purchaseCashRequirement(
            for: row,
            factualWarehouseQuantities: factualWarehouseQuantities,
            protectedQuantities: protectedQuantities,
            reservedQuantities: reservedQuantities
          )
      }
      guard
        ManufacturingOpportunityBudgetFilter.accepts(
          maximumMaterialPurchaseISK: maximumMaterialPurchaseISK,
          purchaseCashRequirement: purchaseCashRequirement
        )
      else { return nil }
      return ManufacturingOpportunityScreeningCandidate(
        row: row,
        purchaseCashRequirement: purchaseCashRequirement
      )
    }.sorted { lhs, rhs in
      orderedBefore(lhs.row, rhs.row)
    }
  }

  private static func orderedBefore(
    _ lhs: ManufacturingOpportunityRow,
    _ rhs: ManufacturingOpportunityRow
  ) -> Bool {
    switch (lhs.contributionProfit, rhs.contributionProfit) {
    case (.some(let left), .some(let right)) where left != right:
      return left > right
    case (.some, .none):
      return true
    case (.none, .some):
      return false
    default:
      let order = lhs.productName.localizedCaseInsensitiveCompare(
        rhs.productName
      )
      return order == .orderedSame
        ? lhs.productTypeID < rhs.productTypeID : order == .orderedAscending
    }
  }
}
