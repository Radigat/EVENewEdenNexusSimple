import Foundation

public enum DashboardIndustryActivity: String, Codable, CaseIterable,
  Identifiable, Hashable, Sendable
{
  case manufacturing
  case reaction
  case copying
  case invention
  case materialResearch
  case timeResearch

  public var id: Self { self }

  public init?(esiActivityID: Int) {
    switch esiActivityID {
    case 1: self = .manufacturing
    case 3: self = .timeResearch
    case 4: self = .materialResearch
    case 5: self = .copying
    case 8: self = .invention
    // ESI character industry jobs report reactions as activity 9. Activity 11
    // is retained as an accepted legacy/alternate reaction identifier so a
    // previously cached snapshot never regresses to an unknown activity.
    case 9, 11: self = .reaction
    default: return nil
    }
  }

  public var usesSharedScienceSlots: Bool {
    switch self {
    case .copying, .invention, .materialResearch, .timeResearch: true
    case .manufacturing, .reaction: false
    }
  }
}

public struct DashboardIndustryCharacterInput: Sendable {
  public let characterID: Int64
  public let characterName: String
  public let capabilitySnapshot: Data?
  public let jobSnapshot: Data?

  public init(
    characterID: Int64,
    characterName: String,
    capabilitySnapshot: Data?,
    jobSnapshot: Data?
  ) {
    self.characterID = characterID
    self.characterName = characterName
    self.capabilitySnapshot = capabilitySnapshot
    self.jobSnapshot = jobSnapshot
  }
}

public struct DashboardIndustryOwnedJob: Identifiable, Sendable {
  public let characterID: Int64
  public let characterName: String
  public let job: ESIIndustryJobDTO

  public var id: String { "\(characterID):\(job.jobID)" }
}

public struct DashboardIndustryCapacitySummary: Equatable, Sendable {
  public let value: Int?
  public let isComplete: Bool

  public init(value: Int?, isComplete: Bool) {
    self.value = value
    self.isComplete = isComplete
  }
}

public struct DashboardIndustrySnapshot: Sendable {
  public static let empty = DashboardIndustrySnapshot(
    jobs: [],
    decodedJobSnapshotCount: 0,
    characterCount: 0,
    incompleteJobSourceCount: 0,
    capacities: [:]
  )

  public let jobs: [DashboardIndustryOwnedJob]
  public let decodedJobSnapshotCount: Int
  public let characterCount: Int
  public let incompleteJobSourceCount: Int
  private let capacities: [DashboardIndustryActivity: DashboardIndustryCapacitySummary]

  public var hasAnyJobSnapshot: Bool { decodedJobSnapshotCount > 0 }

  public var jobTypeIDs: Set<Int64> {
    Set(jobs.map { $0.job.blueprintTypeID })
  }

  public func capacity(
    for activity: DashboardIndustryActivity
  ) -> DashboardIndustryCapacitySummary {
    capacities[activity]
      ?? DashboardIndustryCapacitySummary(value: nil, isComplete: false)
  }

  public var overallCapacity: DashboardIndustryCapacitySummary {
    let pools: [DashboardIndustryActivity] = [
      .manufacturing, .reaction, .copying,
    ]
    let summaries = pools.map(capacity(for:))
    guard summaries.allSatisfy({ $0.value != nil }) else {
      return DashboardIndustryCapacitySummary(value: nil, isComplete: false)
    }
    return DashboardIndustryCapacitySummary(
      value: summaries.compactMap(\.value).reduce(0, +),
      isComplete: summaries.allSatisfy(\.isComplete)
    )
  }

  fileprivate init(
    jobs: [DashboardIndustryOwnedJob],
    decodedJobSnapshotCount: Int,
    characterCount: Int,
    incompleteJobSourceCount: Int,
    capacities:
      [DashboardIndustryActivity: DashboardIndustryCapacitySummary]
  ) {
    self.jobs = jobs
    self.decodedJobSnapshotCount = decodedJobSnapshotCount
    self.characterCount = characterCount
    self.incompleteJobSourceCount = incompleteJobSourceCount
    self.capacities = capacities
  }
}

public enum DashboardIndustrySnapshotBuilder {
  public static func build(
    inputs: [DashboardIndustryCharacterInput]
  ) -> DashboardIndustrySnapshot {
    var jobs: [DashboardIndustryOwnedJob] = []
    var decodedJobSnapshotCount = 0
    var incompleteJobSourceCount = 0
    var capacityTotals = Dictionary(
      uniqueKeysWithValues: DashboardIndustryActivity.allCases.map { ($0, 0) }
    )
    var knownCapacityCounts = Dictionary(
      uniqueKeysWithValues: DashboardIndustryActivity.allCases.map { ($0, 0) }
    )

    for input in inputs {
      if let data = input.jobSnapshot,
        let snapshot = try? JSONDecoder().decode(
          Sourced<[ESIIndustryJobDTO]>.self,
          from: data
        )
      {
        decodedJobSnapshotCount += 1
        if snapshot.state != .fresh { incompleteJobSourceCount += 1 }
        jobs.append(
          contentsOf: (snapshot.value ?? []).map {
            DashboardIndustryOwnedJob(
              characterID: input.characterID,
              characterName: input.characterName,
              job: $0
            )
          }
        )
      } else {
        incompleteJobSourceCount += 1
      }

      guard let capabilityData = input.capabilitySnapshot,
        let capability = try? JSONDecoder().decode(
          CharacterCapabilitySnapshot.self,
          from: capabilityData
        )
      else { continue }
      for activity in DashboardIndustryActivity.allCases {
        guard
          let value = IndustrySlotCapacityRules.capacity(
            for: activity,
            skills: capability.skills
          )
        else { continue }
        capacityTotals[activity, default: 0] += value
        knownCapacityCounts[activity, default: 0] += 1
      }
    }

    let capacities = Dictionary(
      uniqueKeysWithValues: DashboardIndustryActivity.allCases.map { activity in
        let knownCount = knownCapacityCounts[activity, default: 0]
        return (
          activity,
          DashboardIndustryCapacitySummary(
            value: knownCount > 0 ? capacityTotals[activity] : nil,
            isComplete: knownCount == inputs.count
          )
        )
      }
    )
    return DashboardIndustrySnapshot(
      jobs: jobs,
      decodedJobSnapshotCount: decodedJobSnapshotCount,
      characterCount: inputs.count,
      incompleteJobSourceCount: incompleteJobSourceCount,
      capacities: capacities
    )
  }
}

public enum IndustrySlotCapacityRules {
  public static let massProductionSkillTypeID: Int64 = 3_387
  public static let advancedMassProductionSkillTypeID: Int64 = 24_625
  public static let laboratoryOperationSkillTypeID: Int64 = 3_406
  public static let advancedLaboratoryOperationSkillTypeID: Int64 = 24_624
  public static let massReactionsSkillTypeID: Int64 = 45_748
  public static let advancedMassReactionsSkillTypeID: Int64 = 45_749

  public static func capacity(
    for activity: DashboardIndustryActivity,
    skills: Sourced<[TrainedSkill]>
  ) -> Int? {
    guard let values = skills.value,
      skills.state != .forbidden,
      skills.state != .unavailable
    else { return nil }
    let levels = Dictionary(
      values.map { ($0.skillID, max(0, min(5, $0.activeLevel))) },
      uniquingKeysWith: max
    )
    switch activity {
    case .manufacturing:
      return 1
        + (levels[massProductionSkillTypeID] ?? 0)
        + (levels[advancedMassProductionSkillTypeID] ?? 0)
    case .reaction:
      return (levels[massReactionsSkillTypeID] ?? 0)
        + (levels[advancedMassReactionsSkillTypeID] ?? 0)
    case .copying, .invention, .materialResearch, .timeResearch:
      return 1
        + (levels[laboratoryOperationSkillTypeID] ?? 0)
        + (levels[advancedLaboratoryOperationSkillTypeID] ?? 0)
    }
  }
}

extension ESIIndustryJobDTO {
  public var dashboardActivity: DashboardIndustryActivity? {
    DashboardIndustryActivity(esiActivityID: activityID)
  }

  public func isRunning(at date: Date) -> Bool {
    let normalized = status.lowercased()
    return normalized == "paused" || (normalized == "active" && endDate > date)
  }

  public var isReadyForDelivery: Bool {
    status.caseInsensitiveCompare("ready") == .orderedSame
  }

  /// ESI snapshots are cached. A job whose last snapshot still says active is
  /// nevertheless ready once its authoritative end date has passed. Paused
  /// jobs remain paused because their progress may be suspended with a facility.
  public func isReadyForDelivery(at date: Date) -> Bool {
    isReadyForDelivery
      || (status.caseInsensitiveCompare("active") == .orderedSame
        && endDate <= date)
  }

  public var isDelivered: Bool {
    status.caseInsensitiveCompare("delivered") == .orderedSame
  }

  public var isCancelledOrReverted: Bool {
    ["cancelled", "reverted"].contains(status.lowercased())
  }
}

public enum PlanAction: String, Codable, CaseIterable, Sendable {
  case produce
  case buy
  case useStock
}

public enum MaterialSupplyMode: String, Codable, CaseIterable, Sendable {
  case produce
  case buy
  case warehouse

  public var displayName: String {
    switch self {
    case .produce: "Produce"
    case .buy: "Buy"
    case .warehouse: "Use warehouse"
    }
  }
}

public enum ProcurementLocationKind: String, Codable, Sendable {
  case npcTradeHub
  case playerStructure
  case legacy
}

public struct ProcurementLocation: Identifiable, Codable, Hashable, Sendable {
  public let id: String
  public let name: String
  public let locationID: Int64?
  public let kind: ProcurementLocationKind
  public let solarSystemID: Int64?
  public let regionID: Int64?
  public let ownerCorporationID: Int64?
  public let ownerFactionID: Int64?

  public init(
    id: String,
    name: String,
    locationID: Int64? = nil,
    kind: ProcurementLocationKind,
    solarSystemID: Int64? = nil,
    regionID: Int64? = nil,
    ownerCorporationID: Int64? = nil,
    ownerFactionID: Int64? = nil
  ) {
    self.id = id
    self.name = name
    self.locationID = locationID
    self.kind = kind
    self.solarSystemID = solarSystemID
    self.regionID = regionID
    self.ownerCorporationID = ownerCorporationID
    self.ownerFactionID = ownerFactionID
  }

  /// The same location with `regionID` filled in when it was unknown; a
  /// known region is never replaced.
  public func withRegionID(_ regionID: Int64?) -> ProcurementLocation {
    guard self.regionID == nil, let regionID else { return self }
    return ProcurementLocation(
      id: id,
      name: name,
      locationID: locationID,
      kind: kind,
      solarSystemID: solarSystemID,
      regionID: regionID,
      ownerCorporationID: ownerCorporationID,
      ownerFactionID: ownerFactionID
    )
  }

  /// Compares the stable ESI location identity when it is available. The
  /// fallback keeps legacy, unresolved locations deterministic without
  /// treating two merely similar display names as the same place.
  public func representsSameLocation(as other: ProcurementLocation) -> Bool {
    if let locationID, let otherLocationID = other.locationID {
      return locationID == otherLocationID
    }
    return kind == other.kind && id == other.id
  }

  public static let jita = ProcurementLocation(
    id: "npc:60003760",
    name: "Jita IV - Moon 4 - Caldari Navy Assembly Plant",
    locationID: 60_003_760,
    kind: .npcTradeHub,
    solarSystemID: 30_000_142,
    regionID: 10_000_002,
    ownerCorporationID: 1_000_035,
    ownerFactionID: 500_001
  )
  public static let amarr = ProcurementLocation(
    id: "npc:60008494",
    name: "Amarr VIII (Oris) - Emperor Family Academy",
    locationID: 60_008_494,
    kind: .npcTradeHub,
    solarSystemID: 30_002_187,
    regionID: 10_000_043,
    ownerCorporationID: 1_000_086,
    ownerFactionID: 500_003
  )
  public static let dodixie = ProcurementLocation(
    id: "npc:60011866",
    name: "Dodixie IX - Moon 20 - Federation Navy Assembly Plant",
    locationID: 60_011_866,
    kind: .npcTradeHub,
    solarSystemID: 30_002_659,
    regionID: 10_000_032,
    ownerCorporationID: 1_000_120,
    ownerFactionID: 500_004
  )
  public static let rens = ProcurementLocation(
    id: "npc:60004588",
    name: "Rens VI - Moon 8 - Brutor Tribe Treasury",
    locationID: 60_004_588,
    kind: .npcTradeHub,
    solarSystemID: 30_002_510,
    regionID: 10_000_030,
    ownerCorporationID: 1_000_049,
    ownerFactionID: 500_002
  )
  public static let hek = ProcurementLocation(
    id: "npc:60005686",
    name: "Hek VIII - Moon 12 - Boundless Creation Factory",
    locationID: 60_005_686,
    kind: .npcTradeHub,
    solarSystemID: 30_002_053,
    regionID: 10_000_042,
    ownerCorporationID: 1_000_057,
    ownerFactionID: 500_002
  )

  public static let standardTradeHubs: [ProcurementLocation] = [
    .jita, .amarr, .dodixie, .rens, .hek,
  ]

  public static func legacy(name: String) -> ProcurementLocation {
    ProcurementLocation(
      id: "legacy:\(name.lowercased())",
      name: name,
      kind: .legacy
    )
  }
}

public struct MaterialProcurementPreference: Codable, Equatable, Sendable {
  public var supplyMode: MaterialSupplyMode
  public var purchaseLocation: ProcurementLocation
  /// When enabled, factual allocatable production-warehouse stock is consumed
  /// before the selected build or buy fallback is applied to the shortfall.
  public var usesAvailableStockFirst: Bool

  public init(
    supplyMode: MaterialSupplyMode = .buy,
    purchaseLocation: ProcurementLocation = .jita,
    usesAvailableStockFirst: Bool = false
  ) {
    self.supplyMode = supplyMode
    self.purchaseLocation = purchaseLocation
    self.usesAvailableStockFirst = usesAvailableStockFirst
  }

  private enum CodingKeys: String, CodingKey {
    case supplyMode, purchaseLocation, usesAvailableStockFirst
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    supplyMode = try container.decode(
      MaterialSupplyMode.self,
      forKey: .supplyMode
    )
    purchaseLocation = try container.decode(
      ProcurementLocation.self,
      forKey: .purchaseLocation
    )
    usesAvailableStockFirst =
      try container.decodeIfPresent(
        Bool.self,
        forKey: .usesAvailableStockFirst
      ) ?? false
  }
}

public enum MakeOrBuyRecommendation: String, Codable, Sendable {
  case produce
  case buy
  case unavailable
}

public struct MaterialMakeOrBuyAnalysis: Codable, Sendable {
  public let requiredQuantity: Int64
  public let productionRuns: Int
  public let producedQuantity: Int64
  public let mainHub: ProcurementLocation
  public let purchaseQuote: PriceQuote
  public let purchaseLogisticsCost: Double?
  public let purchaseTotalCost: Double?
  public let buildMaterialCost: Double?
  public let buildInstallationCost: Double?
  public let buildLogisticsCost: Double?
  public let buildTotalCost: Double?
  public let recommendation: MakeOrBuyRecommendation
  public let savings: Double?
  public let warnings: [DomainWarning]
  /// Intermediates below this material that the cheapest chain builds.
  /// `nil` for snapshots from before the chain comparison (30.10.2026).
  public let chainBuiltTypeIDs: [Int64]?
  /// Materials the recommended build buys, at any depth below this material.
  public let chainBoughtTypeIDs: [Int64]?
  /// Blueprint cost inside `buildTotalCost`. `nil` when none is known or the
  /// comparison does not count Blueprint costs.
  public let buildBlueprintCost: Double?

  public init(
    requiredQuantity: Int64,
    productionRuns: Int,
    producedQuantity: Int64,
    mainHub: ProcurementLocation,
    purchaseQuote: PriceQuote,
    purchaseLogisticsCost: Double?,
    purchaseTotalCost: Double?,
    buildMaterialCost: Double?,
    buildInstallationCost: Double?,
    buildLogisticsCost: Double?,
    buildTotalCost: Double?,
    recommendation: MakeOrBuyRecommendation,
    savings: Double?,
    warnings: [DomainWarning],
    chainBuiltTypeIDs: [Int64]? = nil,
    chainBoughtTypeIDs: [Int64]? = nil,
    buildBlueprintCost: Double? = nil
  ) {
    self.buildBlueprintCost = buildBlueprintCost
    self.chainBuiltTypeIDs = chainBuiltTypeIDs
    self.chainBoughtTypeIDs = chainBoughtTypeIDs
    self.requiredQuantity = requiredQuantity
    self.productionRuns = productionRuns
    self.producedQuantity = producedQuantity
    self.mainHub = mainHub
    self.purchaseQuote = purchaseQuote
    self.purchaseLogisticsCost = purchaseLogisticsCost
    self.purchaseTotalCost = purchaseTotalCost
    self.buildMaterialCost = buildMaterialCost
    self.buildInstallationCost = buildInstallationCost
    self.buildLogisticsCost = buildLogisticsCost
    self.buildTotalCost = buildTotalCost
    self.recommendation = recommendation
    self.savings = savings
    self.warnings = warnings
  }
}

public struct MakeOrBuyRecommendationApplication: Sendable {
  public let preferences: [Int64: MaterialProcurementPreference]
  public let produceCount: Int
  public let buyCount: Int
  public let unavailableCount: Int

  public var appliedCount: Int {
    produceCount + buyCount
  }

  public var hasApplicableRecommendations: Bool {
    appliedCount > 0
  }

  public init(
    materials: [MaterialRequirement],
    existingPreferences: [Int64: MaterialProcurementPreference],
    mainHub: ProcurementLocation,
    lockedTypeIDs: Set<Int64> = []
  ) {
    var resolved = existingPreferences
    var produceCount = 0
    var buyCount = 0
    var unavailableCount = 0
    var chainBuilt = Set<Int64>()
    var chainBought = Set<Int64>()

    for material in materials {
      if resolved[material.typeID] == nil,
        let procurement = material.procurement
      {
        resolved[material.typeID] = procurement
      }
      guard material.canProduce, !lockedTypeIDs.contains(material.typeID) else {
        continue
      }
      guard let analysis = material.makeOrBuyAnalysis else {
        unavailableCount += 1
        continue
      }

      var preference =
        resolved[material.typeID]
        ?? MaterialProcurementPreference(
          supplyMode: .produce,
          purchaseLocation: mainHub
        )
      preference.purchaseLocation = mainHub
      switch analysis.recommendation {
      case .produce:
        preference.supplyMode = .produce
        produceCount += 1
      case .buy:
        preference.supplyMode = .buy
        buyCount += 1
      case .unavailable:
        unavailableCount += 1
        continue
      }
      resolved[material.typeID] = preference
      if analysis.recommendation == .produce {
        chainBuilt.formUnion(analysis.chainBuiltTypeIDs ?? [])
        chainBought.formUnion(analysis.chainBoughtTypeIDs ?? [])
      }
    }

    // Materials still hidden behind a bought parent need the chain's choice too,
    // or one click would not reach it: unset materials default to building. A
    // material with its own recommendation in this plan keeps it.
    let ownRecommendations = Set(
      materials.lazy.filter { $0.makeOrBuyAnalysis != nil }.map(\.typeID)
    ).union(lockedTypeIDs)
    for typeID in chainBuilt.subtracting(ownRecommendations) {
      resolved[typeID] = MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: mainHub
      )
    }
    for typeID in chainBought.subtracting(chainBuilt)
      .subtracting(ownRecommendations)
    {
      resolved[typeID] = MaterialProcurementPreference(
        supplyMode: .buy,
        purchaseLocation: mainHub
      )
    }

    self.preferences = resolved
    self.produceCount = produceCount
    self.buyCount = buyCount
    self.unavailableCount = unavailableCount
  }
}

public enum ManualBlueprintKind: String, Codable, CaseIterable, Sendable {
  case bpc = "BPC"
  case bpo = "BPO"
  case formula = "FORMULA"

  public var costTreatment: String {
    switch self {
    case .bpc:
      "Consumed copy acquisition cost"
    case .bpo:
      "Owner-entered BPO cost allocation"
    case .formula:
      "Explicit owned reaction formula allocation"
    }
  }
}

public struct PlanNode: Identifiable, Codable, Sendable {
  public let id: UUID
  public let typeID: Int64
  public let name: String
  /// Quantity requested by the parent. This differs from `requiredQuantity`
  /// when a recipe produces more than one unit per run or rounds up runs.
  public let requestedQuantity: Int64?
  public let requiredQuantity: Int64
  public let action: PlanAction
  public let activity: BlueprintActivityDefinition.Kind?
  public let runs: Int?
  public let materialEfficiency: Int?
  public let timeEfficiency: Int?
  public let blueprintTypeID: Int64?
  public let facilityName: String?
  public let manufacturingCategory: ManufacturingCategory?
  public let sourceCategory: String?
  public let sourceGroup: String?
  public let sourceTechLevel: Int?
  public let children: [UUID]
  public let topLevelRequestID: UUID?

  public init(
    id: UUID,
    typeID: Int64,
    name: String,
    requestedQuantity: Int64? = nil,
    requiredQuantity: Int64,
    action: PlanAction,
    activity: BlueprintActivityDefinition.Kind?,
    runs: Int?,
    materialEfficiency: Int?,
    timeEfficiency: Int?,
    blueprintTypeID: Int64? = nil,
    facilityName: String? = nil,
    manufacturingCategory: ManufacturingCategory? = nil,
    sourceCategory: String? = nil,
    sourceGroup: String? = nil,
    sourceTechLevel: Int? = nil,
    children: [UUID],
    topLevelRequestID: UUID?
  ) {
    self.id = id
    self.typeID = typeID
    self.name = name
    self.requestedQuantity = requestedQuantity
    self.requiredQuantity = requiredQuantity
    self.action = action
    self.activity = activity
    self.runs = runs
    self.materialEfficiency = materialEfficiency
    self.timeEfficiency = timeEfficiency
    self.blueprintTypeID = blueprintTypeID
    self.facilityName = facilityName
    self.manufacturingCategory = manufacturingCategory
    self.sourceCategory = sourceCategory
    self.sourceGroup = sourceGroup
    self.sourceTechLevel = sourceTechLevel
    self.children = children
    self.topLevelRequestID = topLevelRequestID
  }
}

public enum HighSecurityCapitalTransferPolicy {
  public static let ruleVersion = "ccp-capital-highsec-2024-07-15"

  public static func isRestrictedCapital(_ node: PlanNode) -> Bool {
    guard
      node.sourceCategory?.localizedCaseInsensitiveCompare("Ship")
        == .orderedSame,
      node.manufacturingCategory == .capital,
      let group = node.sourceGroup?.lowercased()
    else { return false }
    // Freighters and Jump Freighters are produced as large ships; the group check stays as a
    // safeguard for them as the ordinary high-security transport exceptions.
    return group != "freighter" && group != "jump freighter"
  }
}

/// How a warehouse material was valued when not at the selected markets' price.
public enum MaterialReplacementValuationSource: String, Codable, Sendable {
  /// Real orders of the Main Hub and Home Hub together.
  case combinedHubs
  /// Units count at the cheapest production chain.
  case productionChain
  /// Share of the cost of the same order calculated without stock.
  case planWithoutStock
}

public struct MaterialRequirement: Identifiable, Codable, Sendable {
  public var id: Int64 { typeID }
  public let typeID: Int64
  public let name: String
  public let required: Int64
  public let fromStock: Int64
  public let toBuy: Int64
  public let toProduce: Int64
  public let quote: PriceQuote?
  public let stockQuote: PriceQuote?
  public let replacementQuote: PriceQuote?
  public let procurement: MaterialProcurementPreference?
  public let sourceCategory: String?
  public let sourceGroup: String?
  public let productionActivity: BlueprintActivityDefinition.Kind?
  public let productionAllowed: Bool?
  public let makeOrBuyAnalysis: MaterialMakeOrBuyAnalysis?
  /// Where `toBuy` comes from. `nil` for snapshots from before the selectable
  /// purchase locations (30.10.2026) and for single-market plans without a price.
  public let purchaseAllocations: [PurchaseLocationAllocation]?
  /// Cheapest locations for the whole quantity incl. used stock. `nil` for plans
  /// without several purchase markets and for plans saved before this field.
  public var restockAllocations: [PurchaseLocationAllocation]? = nil
  /// Whether the owner fixed this supply by hand. `nil` for plans without
  /// automatic supply decisions.
  public internal(set) var isManualSupply: Bool? = nil
  /// Unit value of warehouse units when a supply chain or the other hub is
  /// cheaper than `replacementQuote`; `nil` means they count at that quote.
  public internal(set) var stockUnitValue: Double? = nil

  public init(
    typeID: Int64,
    name: String,
    required: Int64,
    fromStock: Int64,
    toBuy: Int64,
    toProduce: Int64,
    quote: PriceQuote?,
    stockQuote: PriceQuote? = nil,
    replacementQuote: PriceQuote? = nil,
    procurement: MaterialProcurementPreference? = nil,
    sourceCategory: String? = nil,
    sourceGroup: String? = nil,
    productionActivity: BlueprintActivityDefinition.Kind? = nil,
    productionAllowed: Bool? = nil,
    makeOrBuyAnalysis: MaterialMakeOrBuyAnalysis? = nil
,
    purchaseAllocations: [PurchaseLocationAllocation]? = nil
  ) {
    self.purchaseAllocations = purchaseAllocations
    self.typeID = typeID
    self.name = name
    self.required = required
    self.fromStock = fromStock
    self.toBuy = toBuy
    self.toProduce = toProduce
    self.quote = quote
    self.stockQuote = stockQuote
    self.replacementQuote = replacementQuote
    self.procurement = procurement
    self.sourceCategory = sourceCategory
    self.sourceGroup = sourceGroup
    self.productionActivity = productionActivity
    self.productionAllowed = productionAllowed
    self.makeOrBuyAnalysis = makeOrBuyAnalysis
  }

  public var isProducedMaterial: Bool {
    productionActivity != nil || toProduce > 0
  }

  public var canProduce: Bool {
    productionAllowed ?? (productionActivity != nil)
  }

  public var warehouseConsumptionValue: Double? {
    guard fromStock > 0 else { return 0 }
    guard let unitPrice = stockUnitValue ?? replacementQuote?.weightedUnitPrice,
      unitPrice.isFinite,
      unitPrice >= 0
    else {
      return nil
    }
    let value = Double(fromStock) * unitPrice
    return value.isFinite && value >= 0 ? value : nil
  }
}

public struct IndustryJobCost: Identifiable, Codable, Sendable {
  public let id: UUID
  public let typeID: Int64
  public let productName: String?
  public let activity: BlueprintActivityDefinition.Kind
  public let runs: Int?
  public let outputQuantity: Int64?
  public let materialEfficiency: Int?
  public let timeEfficiency: Int?
  public let isTopLevel: Bool?
  public let estimatedItemValue: Double
  public let systemCostIndex: Double
  public let bonusMultiplier: Double
  public let facilityTax: Double
  public let sccSurcharge: Double
  public let alphaSurcharge: Double
  public let total: Double
  public let facilityName: String?
  public let manufacturingCategory: ManufacturingCategory?
  public let blueprintSupplyJobID: UUID?
  public let blueprintSource: BlueprintSourceReference?
  public var durationSeconds: Int64? = nil
  /// Character whose skills and implants the duration uses; `nil` without one
  /// and in older snapshots.
  public var characterName: String? = nil
  /// 1-based piece of a split job and the piece count; `nil` before job
  /// splitting existed or for unsplit jobs of old plans.
  public var piece: Int? = nil
  public var pieceCount: Int? = nil

  public init(
    id: UUID,
    typeID: Int64,
    productName: String? = nil,
    activity: BlueprintActivityDefinition.Kind,
    runs: Int? = nil,
    outputQuantity: Int64? = nil,
    materialEfficiency: Int? = nil,
    timeEfficiency: Int? = nil,
    isTopLevel: Bool? = nil,
    estimatedItemValue: Double,
    systemCostIndex: Double,
    bonusMultiplier: Double,
    facilityTax: Double,
    sccSurcharge: Double,
    alphaSurcharge: Double,
    total: Double,
    facilityName: String? = nil,
    manufacturingCategory: ManufacturingCategory? = nil,
    blueprintSupplyJobID: UUID? = nil,
    blueprintSource: BlueprintSourceReference? = nil,
    durationSeconds: Int64? = nil,
    piece: Int? = nil,
    pieceCount: Int? = nil
  ) {
    self.id = id
    self.typeID = typeID
    self.productName = productName
    self.activity = activity
    self.runs = runs
    self.outputQuantity = outputQuantity
    self.materialEfficiency = materialEfficiency
    self.timeEfficiency = timeEfficiency
    self.isTopLevel = isTopLevel
    self.estimatedItemValue = estimatedItemValue
    self.systemCostIndex = systemCostIndex
    self.bonusMultiplier = bonusMultiplier
    self.facilityTax = facilityTax
    self.sccSurcharge = sccSurcharge
    self.alphaSurcharge = alphaSurcharge
    self.total = total
    self.facilityName = facilityName
    self.manufacturingCategory = manufacturingCategory
    self.blueprintSupplyJobID = blueprintSupplyJobID
    self.blueprintSource = blueprintSource
    self.durationSeconds = durationSeconds
    self.piece = piece
    self.pieceCount = pieceCount
  }
}

public enum LogisticsLegKind: String, Codable, CaseIterable, Sendable {
  case inboundMaterials
  case outboundProducts

  public var displayName: String {
    switch self {
    case .inboundMaterials: "Purchased materials"
    case .outboundProducts: "Finished products"
    }
  }
}

public enum LogisticsChargeBasis: String, Codable, Sendable {
  case volume
  case collateral
  /// The route's minimum price per contract was higher than the charge.
  case minimumPrice
}

public struct LogisticsCargoLine: Identifiable, Codable, Equatable, Sendable {
  public var id: Int64 { typeID }
  public let typeID: Int64
  public let name: String?
  public let quantity: Int64
  public let volumeM3: Double
  public let collateral: Double

  public init(
    typeID: Int64,
    name: String?,
    quantity: Int64,
    volumeM3: Double,
    collateral: Double
  ) {
    self.typeID = typeID
    self.name = name
    self.quantity = quantity
    self.volumeM3 = volumeM3
    self.collateral = collateral
  }
}

public struct LogisticsCostLeg: Identifiable, Codable, Equatable, Sendable {
  public let id: UUID
  public let kind: LogisticsLegKind
  public let origin: String
  public let destination: String
  public let contractNumber: Int?
  public let contractCount: Int?
  public let cargoVolumeM3: Double
  public let collateral: Double
  public let volumeCharge: Double
  public let collateralCharge: Double
  public let chargedBy: LogisticsChargeBasis
  /// Charge after the minimum price, before rounding and rush.
  public let unroundedCharge: Double
  /// Final contract price: rounded charge plus the rush fee.
  public let roundedCharge: Double
  /// The minimum price that set this contract's charge; `nil` otherwise.
  public var minimumPrice: Double? = nil
  /// Rush fee contained in `roundedCharge`; `nil` without rush.
  public var rushCharge: Double? = nil
  /// The Jump Freighter service route of this contract; `nil` for the
  /// Profile courier, the per-leg fallback prices and older snapshots.
  public var route: LogisticsServiceRouteReference? = nil
  /// `nil` identifies historical snapshots that predate per-contract cargo
  /// persistence. New calculations always persist a concrete collection.
  public let cargo: [LogisticsCargoLine]?

  public var cargoItems: [LogisticsCargoLine] { cargo ?? [] }

  public init(
    id: UUID = UUID(),
    kind: LogisticsLegKind,
    origin: String,
    destination: String,
    contractNumber: Int = 1,
    contractCount: Int = 1,
    cargoVolumeM3: Double,
    collateral: Double,
    volumeCharge: Double,
    collateralCharge: Double,
    chargedBy: LogisticsChargeBasis,
    unroundedCharge: Double,
    roundedCharge: Double,
    minimumPrice: Double? = nil,
    rushCharge: Double? = nil,
    route: LogisticsServiceRouteReference? = nil,
    cargo: [LogisticsCargoLine]? = nil
  ) {
    self.id = id
    self.minimumPrice = minimumPrice
    self.rushCharge = rushCharge
    self.route = route
    self.kind = kind
    self.origin = origin
    self.destination = destination
    self.contractNumber = contractNumber
    self.contractCount = contractCount
    self.cargoVolumeM3 = cargoVolumeM3
    self.collateral = collateral
    self.volumeCharge = volumeCharge
    self.collateralCharge = collateralCharge
    self.chargedBy = chargedBy
    self.unroundedCharge = unroundedCharge
    self.roundedCharge = roundedCharge
    self.cargo = cargo
  }
}

public struct BlueprintCostEntry: Identifiable, Codable, Equatable, Sendable {
  public var id: UUID { requestID }
  public let requestID: UUID
  public let productName: String
  public let kind: ManualBlueprintKind
  public let amount: Double
  public let treatment: String
}

public struct BlueprintCostBreakdown: Codable, Equatable, Sendable {
  public let entries: [BlueprintCostEntry]
  public let requestsWithoutEnteredCost: [UUID]
  /// Sum of the known entries only.
  public let total: Double
  /// Produced Blueprint sources without any attributable cost while a
  /// complete Blueprint cost was required. `nil` for historical plans.
  public var unresolvedBlueprintCount: Int? = nil

  /// The Blueprint cost that may enter totals: unavailable while a required
  /// Blueprint source remains unresolved, never silently counted as 0 ISK.
  public var acceptedTotal: Double? {
    (unresolvedBlueprintCount ?? 0) > 0 ? nil : total
  }
}

public struct LogisticsCostBreakdown: Codable, Equatable, Sendable {
  public let ruleVersion: String
  public let iskPerCubicMeter: Double
  public let collateralRate: Double
  public let maximumContractVolumeM3: Double
  public let roundingIncrement: Double
  public let legs: [LogisticsCostLeg]
  public let total: Double
  /// `.bundledShare` when the plan priced only proportional shares (no
  /// minimum price, no courier rounding); `nil` means single contracts and
  /// covers every older snapshot.
  public var chargeMode: LogisticsContractChargeMode? = nil
  /// Own Jump Freighter flights of this route, one entry per origin (owner
  /// decision 29.11.2026); `nil` without own flights and in older snapshots.
  /// Their cost is part of `total`.
  public var jumpFlights: [JumpFreighterCostBreakdown]? = nil
}

public enum LogisticsRouteStatus: String, Codable, Equatable, Sendable {
  case calculated
  case notRequired
  case manualTransferRequired
  case prohibited
  case unavailable
}

public struct LogisticsRouteAssessment: Codable, Equatable, Sendable {
  public let status: LogisticsRouteStatus
  public let origin: String
  public let destination: String
  public let breakdown: LogisticsCostBreakdown?
  public let jumpFreighter: JumpFreighterCostBreakdown?
  public let selfJumpingCapitals: CapitalSelfJumpCostBreakdown?
  public let cost: Double?
  public let reason: String?

  public init(
    status: LogisticsRouteStatus,
    origin: String,
    destination: String,
    breakdown: LogisticsCostBreakdown? = nil,
    jumpFreighter: JumpFreighterCostBreakdown? = nil,
    selfJumpingCapitals: CapitalSelfJumpCostBreakdown? = nil,
    cost: Double? = nil,
    reason: String? = nil
  ) {
    self.status = status
    self.origin = origin
    self.destination = destination
    self.breakdown = breakdown
    self.jumpFreighter = jumpFreighter
    self.selfJumpingCapitals = selfJumpingCapitals
    self.cost = cost
    self.reason = reason
  }
}

public struct IndustryCostBreakdown: Codable, Equatable, Sendable {
  public let materialCost: Double?
  public let purchasedMaterialCost: Double?
  public let stockMaterialCost: Double?
  public var refiningCost: Double? = nil
  public let blueprintCosts: BlueprintCostBreakdown?
  public let systemIndexCost: Double?
  public let facilityTax: Double?
  public let sccSurcharge: Double?
  public let alphaSurcharge: Double?
  public let installationCost: Double?
  public let logistics: LogisticsCostBreakdown?
  public let logisticsCost: Double?
  public let totalProductionCost: Double?

  public var effectiveLogisticsCost: Double? {
    logisticsCost
      ?? logistics?.total
      ?? (totalProductionCost == nil ? nil : 0)
  }

  public var productionCostBeforeLogistics: Double? {
    Self.total(
      materialCost: materialCost,
      blueprintCost: blueprintCosts?.acceptedTotal,
      installationCost: installationCost,
      logisticsCost: 0
    )
  }

  public var recomputedTotalProductionCost: Double? {
    Self.total(
      materialCost: materialCost,
      blueprintCost: blueprintCosts?.acceptedTotal,
      installationCost: installationCost,
      logisticsCost: effectiveLogisticsCost
    )
  }

  public var hasConsistentTotal: Bool {
    switch (recomputedTotalProductionCost, totalProductionCost) {
    case (nil, nil):
      return true
    case (.some(let recomputed), .some(let recorded)):
      let tolerance = max(0.01, abs(recorded) * 1e-12)
      return abs(recomputed - recorded) <= tolerance
    default:
      return false
    }
  }

  public static func total(
    materialCost: Double?,
    blueprintCost: Double?,
    installationCost: Double?,
    logisticsCost: Double?
  ) -> Double? {
    guard let materialCost,
      let blueprintCost,
      let installationCost,
      let logisticsCost
    else { return nil }
    let values = [
      materialCost,
      blueprintCost,
      installationCost,
      logisticsCost,
    ]
    guard values.allSatisfy({ $0.isFinite && $0 >= 0 }) else {
      return nil
    }
    let total = values.reduce(0, +)
    return total.isFinite && total >= 0 ? total : nil
  }
}

public struct SaleScenarioResult: Codable, Sendable {
  public let scenario: PriceScenario
  public let marketLocation: ProcurementLocation?
  public let grossRevenue: Double?
  public let salesTaxRate: Double?
  public let salesTax: Double?
  public let brokerFeeRate: Double?
  public let brokerFeeIsApplicable: Bool?
  public let brokerFee: Double?
  public let contractFee: Double?
  public let inboundLogisticsAssessment: LogisticsRouteAssessment?
  public let outboundLogisticsAssessment: LogisticsRouteAssessment?
  public let outboundLogistics: LogisticsCostBreakdown?
  public let outboundLogisticsCost: Double?
  public let totalCost: Double?
  public let grossOrNetRevenue: Double?
  public let profit: Double?
  public let margin: Double?
  public let roi: Double?
  public let quotes: [PriceQuote]
  /// Buy orders behind an immediate sale's quotes, so a part of a stack can
  /// be valued without a new calculation; `nil` for other scenarios and in
  /// older snapshots.
  public var buyOrderDepth: [PlannerBuyOrderDepth]? = nil

  /// The displayed scenario cost and profitability omit at least one route
  /// that requires a separate manual transport quote. The known subtotal is
  /// still useful, but it is not the final landed cost.
  public var hasPendingManualTransportCost: Bool {
    inboundLogisticsAssessment?.status == .manualTransferRequired
      || outboundLogisticsAssessment?.status == .manualTransferRequired
  }

  /// Public Contracts ESI observations do not include the personal fee quote
  /// for issuing a new contract. Until a confirmed rate is configured, the
  /// revenue and profitability values are explicitly before that fee.
  public var hasPendingPublicContractFee: Bool {
    scenario == .contractSale && grossRevenue != nil && contractFee == nil
  }

  /// A currently observed comparable public contract can support a useful
  /// estimate while the universe index is still finishing. It remains
  /// explicitly distinct from a proven complete-universe minimum.
  public var hasProvisionalPublicContractReference: Bool {
    quotes.contains { quote in
      quote.warnings.contains {
        $0.code == "contracts.reference-provisional"
      }
    }
  }

  public var hasPendingScenarioCost: Bool {
    hasPendingManualTransportCost || hasPendingPublicContractFee
  }

  public init(
    scenario: PriceScenario,
    marketLocation: ProcurementLocation? = nil,
    grossRevenue: Double? = nil,
    salesTaxRate: Double? = nil,
    salesTax: Double? = nil,
    brokerFeeRate: Double? = nil,
    brokerFeeIsApplicable: Bool? = nil,
    brokerFee: Double? = nil,
    contractFee: Double? = nil,
    inboundLogisticsAssessment: LogisticsRouteAssessment? = nil,
    outboundLogisticsAssessment: LogisticsRouteAssessment? = nil,
    outboundLogistics: LogisticsCostBreakdown? = nil,
    outboundLogisticsCost: Double? = nil,
    totalCost: Double? = nil,
    grossOrNetRevenue: Double?,
    profit: Double?,
    margin: Double?,
    roi: Double?,
    quotes: [PriceQuote]
  ) {
    self.scenario = scenario
    self.marketLocation = marketLocation
    self.grossRevenue = grossRevenue
    self.salesTaxRate = salesTaxRate
    self.salesTax = salesTax
    self.brokerFeeRate = brokerFeeRate
    self.brokerFeeIsApplicable = brokerFeeIsApplicable
    self.brokerFee = brokerFee
    self.contractFee = contractFee
    self.inboundLogisticsAssessment = inboundLogisticsAssessment
    self.outboundLogisticsAssessment = outboundLogisticsAssessment
    self.outboundLogistics = outboundLogistics
    self.outboundLogisticsCost = outboundLogisticsCost
    self.totalCost = totalCost
    self.grossOrNetRevenue = grossOrNetRevenue
    self.profit = profit
    self.margin = margin
    self.roi = roi
    self.quotes = quotes
  }
}

public struct ExplanationEdge: Identifiable, Codable, Sendable {
  public let id: UUID
  public let fromNodeID: UUID?
  public let toNodeID: UUID?
  public let rule: String
  public let explanation: String
  public let source: SourceIdentity?
}

public struct PlanProvenance: Codable, Sendable {
  public let sdeBuild: Int
  public let esiCompatibilityDate: String
  public let snapshotIDs: [UUID]
  public let priceTimestamp: Date
  public let ruleVersion: String
}

/// Owner input for the manual alliance-market sale (HUB_CHANCEN_PLAN P11).
public struct PlannerAllianceSaleInput: Codable, Equatable, Sendable {
  /// Agreed price per unit; `nil` keeps the scenario unavailable.
  public var unitPrice: Double?
  /// Units the alliance takes; `nil` means the complete output.
  public var acceptedQuantity: Int64?
  /// Optional hand-over hub; `nil` means at the production location.
  public var deliveryHub: PlannerTargetMarket?
  /// Manual fee rate; `nil` uses the confirmed public-contract fee rate of
  /// the delivery hub and, without one, the documented 0 % assumption.
  public var feeRate: Double?

  public init(
    unitPrice: Double? = nil,
    acceptedQuantity: Int64? = nil,
    deliveryHub: PlannerTargetMarket? = nil,
    feeRate: Double? = nil
  ) {
    self.unitPrice = unitPrice
    self.acceptedQuantity = acceptedQuantity
    self.deliveryHub = deliveryHub == .allianceMarket ? nil : deliveryHub
    self.feeRate = feeRate
  }
}

/// Where the alliance-sale fee rate came from.
public enum PlannerAllianceFeeSource: String, Codable, Sendable {
  /// Rate typed into the alliance fee field.
  case manual
  /// Confirmed public-contract fee rate of the delivery hub's trading location.
  case publicContract
  /// No rate available; the documented 0 % assumption applies.
  case assumption
}

/// Frozen alliance-market result. Production cost is always borne in full;
/// units above the accepted quantity stay unsold and earn nothing.
public struct PlannerAllianceSaleResult: Codable, Equatable, Sendable {
  public let input: PlannerAllianceSaleInput
  public let productName: String?
  public let producedQuantity: Int64?
  public let soldQuantity: Int64?
  public let grossRevenue: Double?
  public let fee: Double?
  public let feeIsManualAssumption: Bool
  /// Applied fee rate; `nil` in snapshots older than the fee source.
  public let appliedFeeRate: Double?
  public let feeSource: PlannerAllianceFeeSource?
  public let deliveryCost: Double?
  public let totalCost: Double?
  public let profit: Double?
  public let roi: Double?
  /// The delivery route still needs a manual transport quote.
  public let isProvisional: Bool
  /// Why the scenario is unavailable; `nil` when it was calculated.
  public let unavailableReason: String?
}

public enum PlannerAllianceSaleCalculator {
  /// `publicContractFeeRate` is the confirmed rate of the delivery hub; it
  /// applies whenever no manual fee rate was entered.
  public static func calculate(
    plan: IndustryPlanSnapshot,
    input: PlannerAllianceSaleInput,
    publicContractFeeRate: Double? = nil,
    requestID: UUID? = nil
  ) -> PlannerAllianceSaleResult {
    let contractRate = publicContractFeeRate.flatMap { rate in
      rate.isFinite && rate >= 0 && rate < 1 ? rate : nil
    }
    let feeSource: PlannerAllianceFeeSource =
      input.feeRate != nil
      ? .manual : (contractRate != nil ? .publicContract : .assumption)
    let feeRate = input.feeRate ?? contractRate ?? 0
    func unavailable(
      _ reason: String,
      productName: String? = nil,
      produced: Int64? = nil
    ) -> PlannerAllianceSaleResult {
      PlannerAllianceSaleResult(
        input: input,
        productName: productName,
        producedQuantity: produced,
        soldQuantity: nil,
        grossRevenue: nil,
        fee: nil,
        feeIsManualAssumption: feeSource == .assumption,
        appliedFeeRate: feeRate,
        feeSource: feeSource,
        deliveryCost: nil,
        totalCost: nil,
        profit: nil,
        roi: nil,
        isProvisional: false,
        unavailableReason: reason
      )
    }
    let selectedRequest =
      requestID.flatMap { id in plan.requests.first { $0.id == id } }
      ?? (plan.requests.count == 1 ? plan.requests.first : nil)
    guard let request = selectedRequest,
      let node = plan.topLevelProductNode(for: request.id),
      node.requiredQuantity > 0
    else {
      return unavailable(
        "The manual alliance sale needs a plan with exactly one end product, because one unit price applies."
      )
    }
    // A stack of several lines sells all their units (owner decision 02.12.2026).
    let stack = plan.saleStack(containing: request.id)
    let produced = stack?.units ?? node.requiredQuantity
    guard let price = input.unitPrice, price.isFinite, price > 0 else {
      return unavailable(
        "Enter an alliance price per unit. Without a price the scenario remains unavailable.",
        productName: node.name,
        produced: produced
      )
    }
    if let accepted = input.acceptedQuantity, accepted <= 0 {
      return unavailable(
        "The accepted quantity must be positive.",
        productName: node.name,
        produced: produced
      )
    }
    if let rate = input.feeRate, !(rate.isFinite && rate >= 0 && rate < 1) {
      return unavailable(
        "The manual fee rate must be at least 0 % and below 100 %.",
        productName: node.name,
        produced: produced
      )
    }
    let delivery: (cost: Double?, pending: Bool)
    switch input.deliveryHub {
    case nil, .allianceMarket:
      delivery = (0, false)
    case .mainHub:
      delivery = (
        plan.listedSale.outboundLogisticsCost,
        plan.listedSale.hasPendingManualTransportCost
      )
    case .homeHub:
      delivery = (
        plan.homeListedSale.map { $0.outboundLogisticsCost } ?? 0,
        plan.homeListedSale?.hasPendingManualTransportCost ?? false
      )
    case .coalitionHub:
      delivery = (
        plan.coalitionListedSale?.outboundLogisticsCost,
        plan.coalitionListedSale?.hasPendingManualTransportCost ?? false
      )
    }
    let productCosts =
      plan.requests.count > 1 ? stack.flatMap { plan.stackCosts($0) } : nil
    guard
      let deliveryCost = delivery.cost.map({ $0 * (productCosts?.outboundShare ?? 1) }),
      deliveryCost.isFinite,
      deliveryCost >= 0
    else {
      return unavailable(
        "The transport to the selected delivery hub is unavailable in this plan. Alliance profit is not calculated with free transport.",
        productName: node.name,
        produced: produced
      )
    }
    let sold = min(produced, input.acceptedQuantity ?? produced)
    let gross = price * Double(sold)
    let fee = gross * feeRate
    let productionCost =
      plan.requests.count > 1
      ? productCosts?.totalCost : plan.costBreakdown?.totalProductionCost
    let totalCost = productionCost.map { $0 + deliveryCost }
    let profit = totalCost.flatMap { cost -> Double? in
      let value = gross - fee - cost
      return value.isFinite ? value : nil
    }
    let roi: Double? =
      if let profit, let totalCost, totalCost > 0 { profit / totalCost } else { nil }
    return PlannerAllianceSaleResult(
      input: input,
      productName: node.name,
      producedQuantity: produced,
      soldQuantity: sold,
      grossRevenue: gross.isFinite ? gross : nil,
      fee: fee.isFinite ? fee : nil,
      feeIsManualAssumption: feeSource == .assumption,
      appliedFeeRate: feeRate,
      feeSource: feeSource,
      deliveryCost: deliveryCost,
      totalCost: totalCost,
      profit: profit,
      roi: roi,
      isProvisional: delivery.pending,
      unavailableReason: totalCost == nil
        ? "The production cost of this plan is unavailable, so alliance profit remains unavailable."
        : nil
    )
  }

  /// Copyable Slack offer; `nil` while no price exists.
  public static func offerText(
    for result: PlannerAllianceSaleResult,
    formattedUnitPrice: String,
    formattedTotal: String
  ) -> String? {
    guard let name = result.productName, let sold = result.soldQuantity,
      result.input.unitPrice != nil
    else { return nil }
    return "WTS \(sold)× \(name) @ \(formattedUnitPrice) each (\(formattedTotal) total)"
  }
}

/// Sale market chosen for a plan (HUB_CHANCEN_PLAN P10).
public enum PlannerTargetMarket: String, Codable, CaseIterable, Sendable {
  case mainHub = "main"
  case homeHub = "home"
  case coalitionHub = "coalition"
  /// Manual alliance sale (Slack), HUB_CHANCEN_PLAN P11.
  case allianceMarket = "alliance"

  public init(role: OpportunityHubRole) {
    switch role {
    case .main: self = .mainHub
    case .home: self = .homeHub
    case .coalition: self = .coalitionHub
    }
  }
}

/// Suggests the market of the sale scenario with the highest available
/// profit. Missing, non-finite or provisional (pending-cost) scenarios are
/// never suggested; equal profits prefer Main, then Home, then Coalition.
public enum PlannerTargetMarketSuggestion {
  public static func scenarios(
    of plan: IndustryPlanSnapshot
  ) -> [(market: PlannerTargetMarket, result: SaleScenarioResult?)] {
    [
      (.mainHub, plan.immediateSale),
      (.mainHub, plan.listedSale),
      (.mainHub, plan.mainContractSale),
      (.homeHub, plan.homeImmediateSale),
      (.homeHub, plan.homeListedSale),
      (.homeHub, plan.homeContractSale),
      (.coalitionHub, plan.coalitionImmediateSale),
      (.coalitionHub, plan.coalitionListedSale),
      (.coalitionHub, plan.coalitionContractSale),
    ]
  }

  public static func suggest(
    _ plan: IndustryPlanSnapshot
  ) -> (market: PlannerTargetMarket, profit: Double)? {
    var best: (market: PlannerTargetMarket, profit: Double)?
    for (market, result) in scenarios(of: plan) {
      guard let result, let profit = result.profit, profit.isFinite,
        !result.hasPendingScenarioCost
      else { continue }
      if best == nil || profit > best!.profit {
        best = (market, profit)
      }
    }
    // The manual alliance price is an owner assumption; it competes only when
    // complete and not provisional, and loses ties to the market scenarios.
    if let alliance = plan.allianceSale, let profit = alliance.profit,
      profit.isFinite, !alliance.isProvisional,
      best == nil || profit > best!.profit
    {
      best = (.allianceMarket, profit)
    }
    return best
  }
}

public struct IndustrySlotScheduleSummary: Codable, Equatable, Sendable {
  public enum Source: String, Codable, Sendable {
    /// Enabled characters with their skill-derived and limited slots.
    case characters
    /// Manual slot counts of the production configuration.
    case manual
  }

  public let source: Source
  public let enabledCharacterCount: Int
  public let manufacturingSlots: Int
  public let reactionSlots: Int
  public let scienceSlots: Int
  public let jobCount: Int
  /// Activities with jobs but without any slot allowed to run them.
  public let unschedulableActivities: [IndustrySlotActivity]
  /// Split rule used for the schedule.
  public var doNotSplitShorterThanDays: Double? = nil
  public var maximumJobDays: Double? = nil
  public var reactionRunsPerJob: Int? = nil
  /// Scheduled pieces (after splitting), empty without a complete schedule.
  public var entries: [IndustryScheduleEntry]? = nil

  public var isComplete: Bool { unschedulableActivities.isEmpty }

  public init(
    source: Source,
    enabledCharacterCount: Int,
    manufacturingSlots: Int,
    reactionSlots: Int,
    scienceSlots: Int,
    jobCount: Int,
    unschedulableActivities: [IndustrySlotActivity]
  ) {
    self.source = source
    self.enabledCharacterCount = enabledCharacterCount
    self.manufacturingSlots = manufacturingSlots
    self.reactionSlots = reactionSlots
    self.scienceSlots = scienceSlots
    self.jobCount = jobCount
    self.unschedulableActivities = unschedulableActivities
  }
}

public struct IndustryScheduleEntry: Codable, Equatable, Identifiable,
  Sendable
{
  /// Position in the schedule input; stable tie-breaker for sorting.
  public let id: Int
  public let typeID: Int64?
  /// `nil` keeps an unresolved product name explicit.
  public let name: String?
  public let activity: IndustrySlotActivity
  public let runs: Int
  /// 1-based piece number and piece count of the split planned job.
  public let piece: Int
  public let pieceCount: Int
  public let startSeconds: Int64
  public let finishSeconds: Int64

  public var durationSeconds: Int64 { max(0, finishSeconds - startSeconds) }

  public init(
    id: Int,
    typeID: Int64?,
    name: String?,
    activity: IndustrySlotActivity,
    runs: Int,
    piece: Int,
    pieceCount: Int,
    startSeconds: Int64,
    finishSeconds: Int64
  ) {
    self.id = id
    self.typeID = typeID
    self.name = name
    self.activity = activity
    self.runs = runs
    self.piece = piece
    self.pieceCount = pieceCount
    self.startSeconds = startSeconds
    self.finishSeconds = finishSeconds
  }
}

public struct IndustryScheduledJob: Equatable, Sendable {
  public let activity: IndustrySlotActivity
  public let durationSeconds: Int64
  /// Indices of jobs whose outputs must be finished before this job starts.
  public let dependencies: [Int]
  /// The crew of the job's location; `nil` allows the slots of everyone.
  public let allowedCharacterIDs: Set<Int64>?

  public init(
    activity: IndustrySlotActivity,
    durationSeconds: Int64,
    dependencies: [Int] = [],
    allowedCharacterIDs: Set<Int64>? = nil
  ) {
    self.activity = activity
    self.durationSeconds = max(0, durationSeconds)
    self.dependencies = dependencies
    self.allowedCharacterIDs = allowedCharacterIDs
  }

  func canRun(in group: IndustrySlotGroup) -> Bool {
    group.serves(activity, allowedCharacterIDs: allowedCharacterIDs)
  }
}

public struct IndustrySlotScheduleResult: Equatable, Sendable {
  /// `nil` when a job cannot be placed (no compatible slot or a cycle).
  public let makespanSeconds: Int64?
  public let unschedulableActivities: [IndustrySlotActivity]
  public let hasDependencyCycle: Bool
  /// Start and finish offsets per input job; empty without a schedule.
  public let startSeconds: [Int64]
  public let finishSeconds: [Int64]

  init(
    makespanSeconds: Int64?,
    unschedulableActivities: [IndustrySlotActivity],
    hasDependencyCycle: Bool,
    startSeconds: [Int64] = [],
    finishSeconds: [Int64] = []
  ) {
    self.makespanSeconds = makespanSeconds
    self.unschedulableActivities = unschedulableActivities
    self.hasDependencyCycle = hasDependencyCycle
    self.startSeconds = startSeconds
    self.finishSeconds = finishSeconds
  }
}

/// Deterministic list scheduling: a job starts only after every dependency
/// has finished (EVE consumes inputs at job start), jobs are taken by longest
/// remaining critical path and placed on the compatible slot that lets them
/// start first. Jobs are not split into several runs.
public enum IndustrySlotScheduler {
  public static func schedule(
    jobs: [IndustryScheduledJob],
    groups: [IndustrySlotGroup]
  ) -> IndustrySlotScheduleResult {
    guard !jobs.isEmpty else {
      return IndustrySlotScheduleResult(
        makespanSeconds: 0,
        unschedulableActivities: [],
        hasDependencyCycle: false
      )
    }
    let unplaceable = Set(
      jobs.filter { job in !groups.contains(where: job.canRun) }.map(\.activity)
    )
    let unschedulable = IndustrySlotActivity.allCases.filter(unplaceable.contains)
    // More slots of one group than compatible jobs cannot shorten the plan.
    var slotGroups: [IndustrySlotGroup] = []
    for group in groups where group.count > 0 {
      let compatibleJobs = jobs.filter { $0.canRun(in: group) }.count
      let count = min(group.count, compatibleJobs)
      slotGroups.append(contentsOf: Array(repeating: group, count: count))
    }
    var successors = Array(repeating: [Int](), count: jobs.count)
    var remainingDependencies = Array(repeating: 0, count: jobs.count)
    for (index, job) in jobs.enumerated() {
      let dependencies = Set(job.dependencies).filter {
        $0 != index && jobs.indices.contains($0)
      }
      remainingDependencies[index] = dependencies.count
      for dependency in dependencies { successors[dependency].append(index) }
    }
    // Topological order (Kahn) for the critical-path priorities.
    var order: [Int] = []
    var pending = remainingDependencies
    var queue = jobs.indices.filter { pending[$0] == 0 }
    while let next = queue.first {
      queue.removeFirst()
      order.append(next)
      for successor in successors[next] {
        pending[successor] -= 1
        if pending[successor] == 0 { queue.append(successor) }
      }
    }
    guard order.count == jobs.count else {
      return IndustrySlotScheduleResult(
        makespanSeconds: nil,
        unschedulableActivities: unschedulable,
        hasDependencyCycle: true
      )
    }
    guard unschedulable.isEmpty else {
      return IndustrySlotScheduleResult(
        makespanSeconds: nil,
        unschedulableActivities: unschedulable,
        hasDependencyCycle: false
      )
    }
    var priority = Array(repeating: Int64(0), count: jobs.count)
    for index in order.reversed() {
      let tail = successors[index].map { priority[$0] }.max() ?? 0
      priority[index] = saturatedAdd(jobs[index].durationSeconds, tail)
    }
    var slotFree = Array(repeating: Int64(0), count: slotGroups.count)
    let slotsByJob = jobs.map { job in
      slotGroups.indices.filter { job.canRun(in: slotGroups[$0]) }
    }
    var readyAt = Array(repeating: Int64(0), count: jobs.count)
    var startSeconds = Array(repeating: Int64(0), count: jobs.count)
    var finishSeconds = Array(repeating: Int64(0), count: jobs.count)
    var ready = Set(jobs.indices.filter { remainingDependencies[$0] == 0 })
    var makespan: Int64 = 0
    while !ready.isEmpty {
      // Earliest possible start first, then the longest critical path, then
      // the input order; slots are compared by index for determinism.
      var choice: (job: Int, slot: Int, start: Int64)?
      for candidate in ready.sorted() {
        for slot in slotsByJob[candidate] {
          let start = max(readyAt[candidate], slotFree[slot])
          guard let current = choice else {
            choice = (candidate, slot, start)
            continue
          }
          if start < current.start
            || (start == current.start
              && priority[candidate] > priority[current.job])
          {
            choice = (candidate, slot, start)
          }
        }
      }
      guard let choice else {
        let activities = Set(ready.map { jobs[$0].activity })
        return IndustrySlotScheduleResult(
          makespanSeconds: nil,
          unschedulableActivities: IndustrySlotActivity.allCases.filter {
            activities.contains($0)
          },
          hasDependencyCycle: false
        )
      }
      let job = choice.job
      let slot = choice.slot
      ready.remove(job)
      let finish = saturatedAdd(choice.start, jobs[job].durationSeconds)
      startSeconds[job] = choice.start
      finishSeconds[job] = finish
      slotFree[slot] = finish
      makespan = max(makespan, finish)
      for successor in successors[job] {
        readyAt[successor] = max(readyAt[successor], finish)
        remainingDependencies[successor] -= 1
        if remainingDependencies[successor] == 0 { ready.insert(successor) }
      }
    }
    return IndustrySlotScheduleResult(
      makespanSeconds: makespan,
      unschedulableActivities: [],
      hasDependencyCycle: false,
      startSeconds: startSeconds,
      finishSeconds: finishSeconds
    )
  }

  private static func saturatedAdd(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    let (result, overflow) = lhs.addingReportingOverflow(rhs)
    return overflow ? Int64.max : result
  }
}

public struct IndustryPlanSnapshot: Identifiable, Codable, Sendable {
  public let id: UUID
  public let createdAt: Date
  public let requests: [ProductionRequestLine]
  public let nodes: [PlanNode]
  public internal(set) var materials: [MaterialRequirement]
  public let stockAllocations: [StockAllocation]
  public let jobs: [IndustryJobCost]
  public let materialCost: Double?
  public let installationCost: Double?
  public let costBreakdown: IndustryCostBreakdown?
  public var compressedOreRefining: CompressedOreRefiningPlan? = nil
  /// `nil` identifies historical snapshots created before concrete Blueprint
  /// source, job and run allocation was persisted.
  public var blueprintSupplyPlans: [BlueprintSupplyPlan]? = nil
  /// Explicitly chosen sale market (HUB_CHANCEN_PLAN P10). `nil` means not
  /// chosen, including every snapshot saved before this field existed. It is
  /// a decision label only and never changes the frozen calculation.
  public var targetMarket: PlannerTargetMarket? = nil
  /// Manual alliance-market scenario (P11); `nil` when never entered.
  public var allianceSale: PlannerAllianceSaleResult? = nil
  /// Warehouse materials not valued from the selected markets alone; `nil`
  /// when every value comes from them and in older snapshots.
  public var materialValuationSources: [Int64: MaterialReplacementValuationSource]? = nil
  /// Causal cost shares per end product; `nil` in older snapshots.
  public var productEconomics: [PlannerProductCosts]? = nil
  /// Sale decisions per end product (request ID).
  public var productDecisions: [UUID: PlannerProductDecision]? = nil
  /// Slot basis of `makespanSeconds`; `nil` for snapshots saved before the
  /// dependency-aware slot schedule existed.
  public var slotSchedule: IndustrySlotScheduleSummary? = nil
  /// Per-plan job-splitting switches the jobs were built with; `nil` for
  /// snapshots saved before the switches existed (both split).
  public var jobSplitting: IndustryJobSplitting? = nil
  /// `.bundledShare` when the plan priced only proportional freight shares
  /// (no minimum price, no courier rounding); `nil` means single contracts
  /// and covers every older snapshot (owner decision 28.11.2026).
  public var logisticsChargeMode: LogisticsContractChargeMode? = nil
  /// Owned formulas to send along with the materials. Absent in older plans.
  public var formulaShipments: [PlannerFormulaShipment]? = nil
  /// `true` when the lines of one end product are sold as one stack and the
  /// sale quotes cover the stack (owner decision 02.12.2026); `nil` keeps
  /// one sale per input line in every older snapshot.
  public var stacksSalesByProduct: Bool? = nil
  public let immediateSale: SaleScenarioResult
  public let listedSale: SaleScenarioResult
  public let mainContractSale: SaleScenarioResult?
  public let homeImmediateSale: SaleScenarioResult?
  public let homeListedSale: SaleScenarioResult?
  public let homeContractSale: SaleScenarioResult?
  public let coalitionImmediateSale: SaleScenarioResult?
  public let coalitionListedSale: SaleScenarioResult?
  public let coalitionContractSale: SaleScenarioResult?
  public let totalJobSeconds: Int64
  public let makespanSeconds: Int64

  /// Elapsed time, or `nil` when an activity of the plan has no usable slot.
  public var estimatedMakespanSeconds: Int64? {
    slotSchedule?.isComplete == false ? nil : makespanSeconds
  }
  public internal(set) var warnings: [DomainWarning]
  public let explanations: [ExplanationEdge]
  public let provenance: PlanProvenance

  /// Market value of the warehouse consumption, for information. `nil` when
  /// the markets lack the depth for a stocked material.
  public var warehouseMarketValue: Double? {
    var total = 0.0
    for material in materials where material.fromStock > 0 {
      guard let value = material.stockQuote?.total else { return nil }
      total += value
    }
    return total.isFinite ? total : nil
  }

  public var warehouseConsumptionValue: Double? {
    var total = 0.0
    for material in materials where material.fromStock > 0 {
      guard let value = material.warehouseConsumptionValue else {
        return nil
      }
      let updated = total + value
      guard updated.isFinite, updated >= 0 else { return nil }
      total = updated
    }
    return total
  }

  /// Returns the produced root item for one top-level request.
  ///
  /// Recursive plans are stored child-first, so the first matching node can be
  /// a raw material or an intermediate. Item presentation and output costing
  /// must use the produced node that is not referenced as another node's child.
  public func topLevelProductNode(for requestID: UUID) -> PlanNode? {
    let requestNodes = nodes.filter { $0.topLevelRequestID == requestID }
    let referencedChildIDs = Set(requestNodes.flatMap(\.children))
    return requestNodes.last {
      $0.action == .produce && !referencedChildIDs.contains($0.id)
    }
  }

  public var plannedOutputUnits: Int64? {
    var total: Int64 = 0
    for request in requests {
      guard
        let node = topLevelProductNode(for: request.id),
        node.requiredQuantity > 0
      else { return nil }
      let addition = total.addingReportingOverflow(node.requiredQuantity)
      guard !addition.overflow else { return nil }
      total = addition.partialValue
    }
    return total > 0 ? total : nil
  }

  /// Landed cost per unit: production cost including Main Hub to Home Hub delivery
  /// (owner decision 2026-10-19). Unavailable while the landed total is unavailable.
  public var productionCostPerOutputUnit: Double? {
    guard let totalCost = costBreakdown?.totalProductionCost,
      totalCost.isFinite,
      totalCost >= 0,
      let plannedOutputUnits
    else { return nil }
    let value = totalCost / Double(plannedOutputUnits)
    return value.isFinite && value >= 0 ? value : nil
  }

  /// Sales tax and broker fee rates used by the listed-sale scenarios. All
  /// scenarios share the configured rates; the first complete pair is used.
  public var listingFeeRates: (salesTax: Double, brokerFee: Double)? {
    for sale in [listedSale, homeListedSale, coalitionListedSale] {
      guard let tax = sale?.salesTaxRate,
        let broker = sale?.brokerFeeRate,
        tax.isFinite, broker.isFinite,
        tax >= 0, broker >= 0,
        tax + broker < 1
      else { continue }
      return (tax, broker)
    }
    return nil
  }

  /// Break-even sell-order price per unit: the landed cost per unit grossed up
  /// by sales tax and broker fee, the inverse of the listed-sale net revenue
  /// rule. Unavailable while the cost or the fee rates are unavailable.
  public var minimumListingPricePerOutputUnit: Double? {
    guard let costPerUnit = productionCostPerOutputUnit,
      let rates = listingFeeRates
    else { return nil }
    let value = costPerUnit / (1 - rates.salesTax - rates.brokerFee)
    return value.isFinite && value >= 0 ? value : nil
  }
}

public protocol IndustryCatalogQuerying: Sendable {
  func typeID(named name: String) async throws -> Int64?
  func typeName(id: Int64) async throws -> String?
  func typeNames(ids: Set<Int64>) async throws -> [Int64: String]
  func productionDefinition(productTypeID: Int64) async throws
    -> BlueprintDefinition?
  func blueprintScienceActivities(blueprintTypeID: Int64) async throws
    -> [BlueprintScienceActivityDefinition]
  func decryptorDefinitions() async throws -> [BlueprintDecryptorDefinition]
  func manufacturingDefinitions() async throws -> [BlueprintDefinition]
  func reactionDefinitions() async throws -> [BlueprintDefinition]
  func industryClassification(productTypeID: Int64) async throws
    -> IndustryItemClassification?
  func industryClassifications(typeIDs: Set<Int64>) async throws
    -> [Int64: IndustryItemClassification]
  func packagedVolume(typeID: Int64) async throws -> Double?
  func packagedVolumes(typeIDs: Set<Int64>) async throws -> [Int64: Double]
  func compressedOreOptions(producing materialTypeIDs: Set<Int64>) async throws
    -> [CompressedOreOption]
}

extension IndustryCatalogQuerying {
  public func decryptorDefinitions() async throws
    -> [BlueprintDecryptorDefinition]
  {
    []
  }

  public func blueprintScienceActivities(blueprintTypeID: Int64) async throws
    -> [BlueprintScienceActivityDefinition]
  {
    []
  }

  public func typeNames(ids: Set<Int64>) async throws -> [Int64: String] {
    var result: [Int64: String] = [:]
    result.reserveCapacity(ids.count)
    for typeID in ids.sorted() {
      try Task.checkCancellation()
      if let name = try await typeName(id: typeID) {
        result[typeID] = name
      }
    }
    return result
  }

  public func manufacturingDefinitions() async throws -> [BlueprintDefinition] {
    []
  }

  public func reactionDefinitions() async throws -> [BlueprintDefinition] {
    []
  }

  public func industryClassification(productTypeID: Int64) async throws
    -> IndustryItemClassification?
  {
    nil
  }

  public func industryClassifications(typeIDs: Set<Int64>) async throws
    -> [Int64: IndustryItemClassification]
  {
    var result: [Int64: IndustryItemClassification] = [:]
    result.reserveCapacity(typeIDs.count)
    for typeID in typeIDs.sorted() {
      try Task.checkCancellation()
      if let classification = try await industryClassification(
        productTypeID: typeID
      ) {
        result[typeID] = classification
      }
    }
    return result
  }

  public func packagedVolume(typeID: Int64) async throws -> Double? {
    nil
  }

  public func packagedVolumes(typeIDs: Set<Int64>) async throws
    -> [Int64: Double]
  {
    var result: [Int64: Double] = [:]
    result.reserveCapacity(typeIDs.count)
    for typeID in typeIDs.sorted() {
      try Task.checkCancellation()
      if let volume = try await packagedVolume(typeID: typeID) {
        result[typeID] = volume
      }
    }
    return result
  }

  public func compressedOreOptions(
    producing materialTypeIDs: Set<Int64>
  ) async throws -> [CompressedOreOption] {
    []
  }
}

/// Shared wording for industry warnings that more than one planner stage emits, so the same
/// condition always reads identically and names the affected EVE type instead of its ID.
public enum IndustryWarningText {
  public static func blueprintRunsShort(
    blueprintName: String,
    missingRuns: Int
  ) -> String {
    String(
      format: blueprintRunsShortFormat(missingRuns: missingRuns),
      blueprintName,
      "\(missingRuns)"
    )
  }

  public static func blueprintRunsShortFormat(missingRuns: Int) -> String {
    missingRuns == 1
      ? "Not enough Blueprint runs for %@: %@ required run is not covered by your Blueprints."
      : "Not enough Blueprint runs for %@: %@ required runs are not covered by your Blueprints."
  }

  public static let courierItemTooLarge =
    "%@ is too large for a courier contract: %@ m³ packaged exceeds the configured %@ m³ contract limit. Transfer it manually."
}
