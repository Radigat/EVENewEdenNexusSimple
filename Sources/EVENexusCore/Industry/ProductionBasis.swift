import Foundation

public enum ManufacturingCategory: String, Codable, CaseIterable, Identifiable,
  Sendable
{
  case capital
  case medium
  case large
  case small
  case module
  case structures

  public var id: Self { self }

  public var displayName: String {
    switch self {
    case .capital: "Capital"
    case .large: "Large"
    case .medium: "Medium"
    case .small: "Small"
    case .module: "Modules & Components"
    case .structures: "Structures & Fuel"
    }
  }
}

public struct IndustryItemClassification: Codable, Equatable, Sendable {
  public let categoryName: String
  public let groupName: String
  public let manufacturingCategory: ManufacturingCategory
  public let metaGroupID: Int64?
  public let techLevel: Int?

  public init(
    categoryName: String,
    groupName: String,
    manufacturingCategory: ManufacturingCategory,
    metaGroupID: Int64? = nil,
    techLevel: Int? = nil
  ) {
    self.categoryName = categoryName
    self.groupName = groupName
    self.manufacturingCategory = manufacturingCategory
    self.metaGroupID = metaGroupID
    self.techLevel = techLevel
  }
}

public enum IndustryActivitySystem: String, Codable, CaseIterable, Identifiable,
  Sendable
{
  case manufacturing
  case reaction
  case invention
  case copying
  case materialResearch
  case timeResearch

  public var id: Self { self }

  public var displayName: String {
    switch self {
    case .manufacturing: "Manufacturing"
    case .reaction: "Reaction"
    case .invention: "Invention"
    case .copying: "Blueprint Copying"
    case .materialResearch: "Material Research"
    case .timeResearch: "Time Research"
    }
  }

  public var costActivity: IndustryCostActivity {
    switch self {
    case .manufacturing: .manufacturing
    case .reaction: .reaction
    case .invention: .invention
    case .copying: .copying
    case .materialResearch: .researchingMaterialEfficiency
    case .timeResearch: .researchingTimeEfficiency
    }
  }

  public var isScienceActivity: Bool {
    switch self {
    case .invention, .copying, .materialResearch, .timeResearch:
      true
    case .manufacturing, .reaction:
      false
    }
  }
}

public enum ManufacturingSystemLabel: String, Codable, CaseIterable,
  Identifiable, Sendable
{
  case all
  case smallShips
  case mediumShips
  case largeShips
  case capitalShips
  case modulesAndComponents
  case structuresAndFuel

  public var id: Self { self }

  public var displayName: String {
    switch self {
    case .all: "All manufacturing"
    case .smallShips: "Small ships"
    case .mediumShips: "Medium ships"
    case .largeShips: "Large ships"
    case .capitalShips: "Capital ships"
    case .modulesAndComponents: "Modules & components"
    case .structuresAndFuel: "Structures & fuel"
    }
  }
}

public struct ActivitySystemConfiguration: Identifiable, Codable, Equatable,
  Sendable
{
  public let id: UUID
  public var activity: IndustryActivitySystem
  public var solarSystemID: Int64
  public var solarSystemName: String
  public var constellationID: Int64?
  public var constellationName: String?
  public var regionID: Int64?
  public var regionName: String?
  public var securityStatus: Double?
  public var securityClass: String?
  public var costIndexOverride: Double?
  public var productionLabels: Set<ManufacturingSystemLabel>

  public init(
    id: UUID = UUID(),
    activity: IndustryActivitySystem,
    solarSystemID: Int64 = EVEConstants.jitaSystemID,
    solarSystemName: String = "Jita",
    constellationID: Int64? = nil,
    constellationName: String? = nil,
    regionID: Int64? = nil,
    regionName: String? = nil,
    securityStatus: Double? = nil,
    securityClass: String? = nil,
    costIndexOverride: Double? = nil,
    productionLabels: Set<ManufacturingSystemLabel> = [.all]
  ) {
    self.id = id
    self.activity = activity
    self.solarSystemID = solarSystemID
    self.solarSystemName = solarSystemName
    self.constellationID = constellationID
    self.constellationName = constellationName
    self.regionID = regionID
    self.regionName = regionName
    self.securityStatus = securityStatus
    self.securityClass = securityClass
    self.costIndexOverride = costIndexOverride
    self.productionLabels =
      productionLabels.isEmpty ? [.all] : productionLabels
  }

  private enum CodingKeys: String, CodingKey {
    case id
    case activity
    case solarSystemID
    case solarSystemName
    case constellationID
    case constellationName
    case regionID
    case regionName
    case securityStatus
    case securityClass
    case costIndexOverride
    case productionLabels
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
    activity = try container.decode(
      IndustryActivitySystem.self,
      forKey: .activity
    )
    solarSystemID = try container.decode(Int64.self, forKey: .solarSystemID)
    solarSystemName = try container.decode(
      String.self,
      forKey: .solarSystemName
    )
    constellationID = try container.decodeIfPresent(
      Int64.self,
      forKey: .constellationID
    )
    constellationName = try container.decodeIfPresent(
      String.self,
      forKey: .constellationName
    )
    regionID = try container.decodeIfPresent(
      Int64.self,
      forKey: .regionID
    )
    regionName = try container.decodeIfPresent(
      String.self,
      forKey: .regionName
    )
    securityStatus = try container.decodeIfPresent(
      Double.self,
      forKey: .securityStatus
    )
    securityClass = try container.decodeIfPresent(
      String.self,
      forKey: .securityClass
    )
    costIndexOverride = try container.decodeIfPresent(
      Double.self,
      forKey: .costIndexOverride
    )
    productionLabels =
      try container.decodeIfPresent(
        Set<ManufacturingSystemLabel>.self,
        forKey: .productionLabels
      ) ?? [.all]
    if productionLabels.isEmpty {
      productionLabels = [.all]
    }
  }

  public var productionLabelSummary: String {
    if productionLabels.contains(.all) { return ManufacturingSystemLabel.all.displayName }
    return ManufacturingSystemLabel.allCases
      .filter { productionLabels.contains($0) }
      .map(\.displayName)
      .joined(separator: ", ")
  }

  public var securityBand: SecurityBand {
    SecurityBand.resolved(
      solarSystemID: solarSystemID,
      securityStatus: securityStatus,
      regionID: regionID
    )
  }

  public mutating func apply(_ details: SolarSystemDetails) {
    solarSystemName = details.name
    constellationID = details.constellationID
    constellationName = details.constellationName
    regionID = details.regionID
    regionName = details.regionName
    securityStatus = details.securityStatus
    securityClass = details.securityClass
  }
}

public enum IndustryStructureKind: String, Codable, CaseIterable, Identifiable,
  Sendable
{
  case npcStation
  case raitaru
  case athanor
  case astrahus
  case azbel
  case tatara
  case fortizar
  case sotiyo
  case keepstar
  case draccousFortizar
  case horizonFortizar
  case marginisFortizar
  case moreauFortizar
  case prometheusFortizar
  case palatineKeepstar
  case custom

  public var id: Self { self }

  public var displayName: String {
    switch self {
    case .npcStation: "NPC Station / No structure bonus"
    case .raitaru: "Raitaru"
    case .athanor: "Athanor"
    case .astrahus: "Astrahus"
    case .azbel: "Azbel"
    case .tatara: "Tatara"
    case .fortizar: "Fortizar"
    case .sotiyo: "Sotiyo"
    case .keepstar: "Keepstar"
    case .draccousFortizar: "'Draccous' Fortizar"
    case .horizonFortizar: "'Horizon' Fortizar"
    case .marginisFortizar: "'Marginis' Fortizar"
    case .moreauFortizar: "'Moreau' Fortizar"
    case .prometheusFortizar: "'Prometheus' Fortizar"
    case .palatineKeepstar: "Upwell Palatine Keepstar"
    case .custom: "Custom"
    }
  }

  public static var selectableCases: [Self] {
    allCases.filter { $0 != .custom }
  }

  public var typeID: Int64? {
    switch self {
    case .npcStation, .custom: nil
    case .raitaru: 35_825
    case .azbel: 35_826
    case .sotiyo: 35_827
    case .astrahus: 35_832
    case .fortizar: 35_833
    case .keepstar: 35_834
    case .athanor: 35_835
    case .tatara: 35_836
    case .palatineKeepstar: 40_340
    case .moreauFortizar: 47_512
    case .draccousFortizar: 47_513
    case .horizonFortizar: 47_514
    case .marginisFortizar: 47_515
    case .prometheusFortizar: 47_516
    }
  }

  public init?(typeID: Int64) {
    guard
      let resolved = Self.selectableCases.first(where: {
        $0.typeID == typeID
      })
    else { return nil }
    self = resolved
  }

  public var defaultManufacturingMaterialBonusPercent: Double {
    switch self {
    case .raitaru, .azbel, .sotiyo: 1
    default: 0
    }
  }

  public var defaultManufacturingTimeBonusPercent: Double {
    switch self {
    case .raitaru: 15
    case .azbel: 20
    case .sotiyo: 30
    default: 0
    }
  }

  public var defaultReprocessingEfficiencyBonusPercent: Double {
    switch self {
    case .athanor: 2
    case .tatara: 5.5
    default: 0
    }
  }

  /// Owner-defined standard job facility tax for every player structure
  /// while no tax is entered. NPC stations keep their stored value.
  public var defaultFacilityTaxRate: Double? {
    switch self {
    case .npcStation: nil
    default: 0.01
    }
  }

  /// Owner-defined standard Reprocessing service tax for every player
  /// structure while no tax is entered. NPC stations have no structure
  /// service fee standard and stay explicitly unknown.
  public var defaultReprocessingTaxRate: Double? {
    switch self {
    case .npcStation: nil
    default: 0.01
    }
  }
}

public enum IndustryRigKind: String, Codable, CaseIterable, Identifiable,
  Sendable
{
  case none
  case smallShipI
  case smallShipII
  case mediumShipI
  case mediumShipII
  case largeShipI
  case largeShipII
  case capitalShipI
  case capitalShipII
  case equipmentI
  case equipmentII
  case structureI
  case structureII
  case compositeReactionI
  case compositeReactionII
  case hybridReactionI
  case hybridReactionII
  case biochemicalReactionI
  case biochemicalReactionII
  case custom

  public var id: Self { self }

  public var displayName: String {
    switch self {
    case .none: "No Rig"
    case .smallShipI: "Standup Ship Manufacturing Efficiency I — Small"
    case .smallShipII: "Standup Ship Manufacturing Efficiency II — Small"
    case .mediumShipI: "Standup Ship Manufacturing Efficiency I — Medium"
    case .mediumShipII: "Standup Ship Manufacturing Efficiency II — Medium"
    case .largeShipI: "Standup Ship Manufacturing Efficiency I — Large"
    case .largeShipII: "Standup Ship Manufacturing Efficiency II — Large"
    case .capitalShipI: "Standup Capital Ship Manufacturing Efficiency I"
    case .capitalShipII: "Standup Capital Ship Manufacturing Efficiency II"
    case .equipmentI: "Standup Equipment Manufacturing Efficiency I"
    case .equipmentII: "Standup Equipment Manufacturing Efficiency II"
    case .structureI: "Standup Structure Manufacturing Efficiency I"
    case .structureII: "Standup Structure Manufacturing Efficiency II"
    case .compositeReactionI: "Standup Composite Reactor Efficiency I"
    case .compositeReactionII: "Standup Composite Reactor Efficiency II"
    case .hybridReactionI: "Standup Hybrid Reactor Efficiency I"
    case .hybridReactionII: "Standup Hybrid Reactor Efficiency II"
    case .biochemicalReactionI:
      "Standup Biochemical Reactor Efficiency I"
    case .biochemicalReactionII:
      "Standup Biochemical Reactor Efficiency II"
    case .custom: "Custom Rig"
    }
  }

  public var manufacturingCategory: ManufacturingCategory? {
    switch self {
    case .smallShipI, .smallShipII: .small
    case .mediumShipI, .mediumShipII: .medium
    case .largeShipI, .largeShipII: .large
    case .capitalShipI, .capitalShipII: .capital
    case .equipmentI, .equipmentII: .module
    case .structureI, .structureII: .structures
    default: nil
    }
  }

  public var isReactionRig: Bool {
    switch self {
    case .compositeReactionI, .compositeReactionII,
      .hybridReactionI, .hybridReactionII,
      .biochemicalReactionI, .biochemicalReactionII:
      true
    default:
      false
    }
  }

  fileprivate var tier: Int? {
    switch self {
    case .smallShipI, .mediumShipI, .largeShipI, .capitalShipI,
      .equipmentI, .structureI, .compositeReactionI, .hybridReactionI,
      .biochemicalReactionI:
      1
    case .smallShipII, .mediumShipII, .largeShipII, .capitalShipII,
      .equipmentII, .structureII, .compositeReactionII, .hybridReactionII,
      .biochemicalReactionII:
      2
    default:
      nil
    }
  }
}

public enum IndustryModifierSource: String, Codable, Sendable {
  case ravworksReference
  case manual
  case staticData
  case unresolved
}

public struct IndustryRigConfiguration: Identifiable, Codable, Equatable,
  Sendable
{
  public let id: UUID
  public var kind: IndustryRigKind
  public var name: String
  public var materialBonusPercent: Double
  public var timeBonusPercent: Double
  public var source: IndustryModifierSource
  public var typeID: Int64?
  public var compatibleStructureSize: IndustryStructureSize?
  public var manufacturingCategories: [ManufacturingCategory]?
  public var reactionRig: Bool?
  public var scienceActivities: [IndustryActivitySystem]?
  public var baseMaterialBonusPercent: Double?
  public var baseTimeBonusPercent: Double?
  public var jobCostBonusPercent: Double?
  public var baseJobCostBonusPercent: Double?
  public var lowSecurityMultiplier: Double?
  public var nullSecurityMultiplier: Double?
  public var normalOreYieldMultiplier: Double?
  public var moonOreYieldMultiplier: Double?
  public var iceYieldMultiplier: Double?

  public init(
    id: UUID = UUID(),
    kind: IndustryRigKind = .none,
    name: String? = nil,
    materialBonusPercent: Double? = nil,
    timeBonusPercent: Double? = nil,
    securityBand: SecurityBand = .highSecurity,
    source: IndustryModifierSource? = nil
  ) {
    self.id = id
    self.kind = kind
    self.name = name ?? kind.displayName
    let scale = Self.securityScale(securityBand)
    let baseMaterial = kind.tier == 2 ? 2.4 : (kind.tier == 1 ? 2 : 0)
    let baseTime = kind.tier == 2 ? 24.0 : (kind.tier == 1 ? 20 : 0)
    self.materialBonusPercent = materialBonusPercent ?? baseMaterial * scale
    self.timeBonusPercent = timeBonusPercent ?? baseTime * scale
    self.source = source ?? (kind == .custom ? .manual : .ravworksReference)
    self.typeID = nil
    self.compatibleStructureSize = nil
    self.manufacturingCategories = nil
    self.reactionRig = nil
    self.scienceActivities = nil
    self.baseMaterialBonusPercent = nil
    self.baseTimeBonusPercent = nil
    self.jobCostBonusPercent = nil
    self.baseJobCostBonusPercent = nil
    self.lowSecurityMultiplier = nil
    self.nullSecurityMultiplier = nil
    self.normalOreYieldMultiplier = nil
    self.moonOreYieldMultiplier = nil
    self.iceYieldMultiplier = nil
  }

  public init(
    id: UUID = UUID(),
    definition: IndustryRigDefinition
  ) {
    self.id = id
    self.kind = .none
    self.name = definition.name
    self.materialBonusPercent = definition.materialBonusPercent
    self.timeBonusPercent = definition.timeBonusPercent
    self.source = .staticData
    self.typeID = definition.typeID
    self.compatibleStructureSize = definition.size
    self.manufacturingCategories = definition.manufacturingCategories
    self.reactionRig = definition.isReactionRig
    self.scienceActivities = definition.scienceActivities
    self.baseMaterialBonusPercent = definition.materialBonusPercent
    self.baseTimeBonusPercent = definition.timeBonusPercent
    self.jobCostBonusPercent = definition.jobCostBonusPercent
    self.baseJobCostBonusPercent = definition.jobCostBonusPercent
    self.lowSecurityMultiplier = definition.lowSecurityMultiplier
    self.nullSecurityMultiplier = definition.nullSecurityMultiplier
    self.normalOreYieldMultiplier = definition.normalOreYieldMultiplier
    self.moonOreYieldMultiplier = definition.moonOreYieldMultiplier
    self.iceYieldMultiplier = definition.iceYieldMultiplier
  }

  public func supports(_ category: ManufacturingCategory) -> Bool {
    if let manufacturingCategories {
      return manufacturingCategories.contains(category)
    }
    return kind.manufacturingCategory == category
  }

  public var isReactionRig: Bool {
    reactionRig ?? kind.isReactionRig
  }

  public func supportsScience(_ activity: IndustryActivitySystem) -> Bool {
    activity.isScienceActivity
      && (scienceActivities?.contains(activity) ?? false)
  }

  public func materialBonus(in band: SecurityBand) -> Double {
    guard let baseMaterialBonusPercent else {
      return materialBonusPercent
    }
    return baseMaterialBonusPercent * securityMultiplier(in: band)
  }

  public func timeBonus(in band: SecurityBand) -> Double {
    guard let baseTimeBonusPercent else {
      return timeBonusPercent
    }
    return baseTimeBonusPercent * securityMultiplier(in: band)
  }

  public func jobCostBonus(in band: SecurityBand) -> Double {
    guard let baseJobCostBonusPercent else {
      return jobCostBonusPercent ?? 0
    }
    return baseJobCostBonusPercent * securityMultiplier(in: band)
  }

  public func reprocessingYieldMultiplier(
    for kind: ReprocessableMaterialKind,
    in band: SecurityBand
  ) -> Double? {
    let base: Double?
    switch kind {
    case .asteroidOre:
      base = normalOreYieldMultiplier
    case .moonOre:
      base = moonOreYieldMultiplier
    case .ice:
      base = iceYieldMultiplier
    case .gas, .unknown:
      base = nil
    }
    guard let base, base.isFinite, base > 0 else { return nil }
    return base * securityMultiplier(in: band)
  }

  private func securityMultiplier(in band: SecurityBand) -> Double {
    switch band {
    case .highSecurity: 1
    case .lowSecurity: lowSecurityMultiplier ?? 1
    case .nullSecurity, .wormhole: nullSecurityMultiplier ?? 1
    case .unknown: 1
    }
  }

  public static func securityScale(_ band: SecurityBand) -> Double {
    switch band {
    case .highSecurity: 1
    case .lowSecurity: 1.9
    case .nullSecurity, .wormhole: 2.1
    case .unknown: 1
    }
  }
}

public struct IndustryServiceModuleConfiguration: Identifiable, Codable,
  Equatable, Sendable
{
  public let id: UUID
  public var typeID: Int64?
  public var name: String
  public var activities: [IndustryFacilityServiceActivity]
  public var compatibleStructureGroupIDs: [Int64]
  public var compatibleStructureTypeIDs: [Int64]
  public var normalOreYieldMultiplier: Double?
  public var moonOreYieldMultiplier: Double?
  public var iceYieldMultiplier: Double?
  public var gasYieldMultiplier: Double?
  public var source: IndustryModifierSource

  public init(
    id: UUID = UUID(),
    definition: IndustryServiceModuleDefinition? = nil
  ) {
    self.id = id
    typeID = definition?.typeID
    name = definition?.name ?? "Select service module"
    activities = definition?.activities ?? []
    compatibleStructureGroupIDs =
      definition?.compatibleStructureGroupIDs ?? []
    compatibleStructureTypeIDs =
      definition?.compatibleStructureTypeIDs ?? []
    normalOreYieldMultiplier = definition?.normalOreYieldMultiplier
    moonOreYieldMultiplier = definition?.moonOreYieldMultiplier
    iceYieldMultiplier = definition?.iceYieldMultiplier
    gasYieldMultiplier = definition?.gasYieldMultiplier
    source = definition == nil ? .unresolved : .staticData
  }

  public func supports(
    _ activity: IndustryFacilityServiceActivity
  ) -> Bool {
    source != .unresolved && activities.contains(activity)
  }

  public func isCompatible(
    structureTypeID: Int64?,
    structureGroupID: Int64?
  ) -> Bool {
    if let structureTypeID,
      compatibleStructureTypeIDs.contains(structureTypeID)
    {
      return true
    }
    if let structureGroupID,
      compatibleStructureGroupIDs.contains(structureGroupID)
    {
      return true
    }
    return compatibleStructureTypeIDs.isEmpty
      && compatibleStructureGroupIDs.isEmpty
  }
}

public enum IndustryStructureActivityAssignmentMode: String, Codable,
  CaseIterable, Equatable, Identifiable, Sendable
{
  case automaticFromServiceModules
  case manual

  public var id: Self { self }

  public var displayName: String {
    switch self {
    case .automaticFromServiceModules: "Automatic from service modules"
    case .manual: "Manual selection"
    }
  }
}

public enum ReprocessingReadinessIssue: String, CaseIterable, Equatable,
  Sendable
{
  case missingService
  case missingOreYield
  case unconfirmedTax
}

public enum ReprocessingYieldSourceKind: String, Equatable, Sendable {
  case serviceModule
  case rig
}

public struct ReprocessingYieldBasis: Equatable, Sendable {
  public let sourceKind: ReprocessingYieldSourceKind
  public let sourceName: String
  public let sourceTypeID: Int64?
  /// Equipment yield after the security-space multiplier, before the
  /// structure hull bonus and character multipliers.
  public let equipmentYieldMultiplier: Double
  public let structureBonusPercent: Double
  /// Facility-only result before character skills and a planned implant.
  public let effectiveYieldMultiplier: Double

  public init(
    sourceKind: ReprocessingYieldSourceKind,
    sourceName: String,
    sourceTypeID: Int64?,
    equipmentYieldMultiplier: Double,
    structureBonusPercent: Double,
    effectiveYieldMultiplier: Double
  ) {
    self.sourceKind = sourceKind
    self.sourceName = sourceName
    self.sourceTypeID = sourceTypeID
    self.equipmentYieldMultiplier = equipmentYieldMultiplier
    self.structureBonusPercent = structureBonusPercent
    self.effectiveYieldMultiplier = effectiveYieldMultiplier
  }
}

private struct ReprocessingYieldCandidate {
  let sourceKind: ReprocessingYieldSourceKind
  let sourceName: String
  let sourceTypeID: Int64?
  let multiplier: Double
}

public struct ConfiguredIndustryStructure: Identifiable, Codable, Equatable,
  Sendable
{
  public let id: UUID
  public var name: String
  public var kind: IndustryStructureKind
  public var manufacturingSystemID: UUID?
  public var solarSystemID: Int64
  public var solarSystemName: String
  public var securityBand: SecurityBand
  /// Persisted job facility tax under the historical `facilityTaxRate` key.
  /// Use `facilityTaxRate` or `enteredFacilityTaxRate` instead.
  private var storedFacilityTaxRate: Double
  /// Whether the owner entered the job facility tax. `nil` on profiles
  /// written before the structure standard existed: their stored zero was
  /// the former default and is read as not entered, any other stored value
  /// as entered.
  private var facilityTaxRateIsEntered: Bool?
  /// Owner-configured Reprocessing tax. `nil` means unknown, while an
  /// explicitly entered zero is a confirmed fee-free facility.
  public var reprocessingTaxRate: Double?
  /// When absent, the Planner chooses the best connected character per ore.
  public var reprocessingCharacterID: Int64?
  /// Optional per-character choices keep older production profiles decodable.
  /// A missing entry means that no Reprocessing implant is assumed.
  public var reprocessingImplantsByCharacterID: [Int64: OreRefiningImplant]?
  /// Who runs each kind of job here. A missing crew allows everyone.
  public var jobCrews: [IndustrySlotPool: IndustryLocationCrew]?
  /// Read once: a single producer list saved before the crews; see `crew(for:)`.
  var productionCharacterIDs: [Int64]?
  public var rigs: [IndustryRigConfiguration]
  public var serviceModules: [IndustryServiceModuleConfiguration]?
  /// Optional storage keeps profiles written before activity assignment modes
  /// backward-compatible. A missing value means automatic inference.
  public var activityAssignmentMode: IndustryStructureActivityAssignmentMode?
  public var manuallyEnabledActivities: Set<IndustryActivitySystem>?
  public var structureMaterialBonusPercent: Double
  public var structureTimeBonusPercent: Double
  /// SDE-backed Upwell structure bonus. Optional storage keeps older saved
  /// profiles decodable; known structure kinds provide the current fallback.
  public var reprocessingEfficiencyBonusPercent: Double?
  public var jobCostMultiplier: Double
  public var source: IndustryModifierSource
  public var structureID: Int64?
  public var eveStructureName: String?
  public var ownerCorporationID: Int64?
  public var structureTypeID: Int64?
  public var structureGroupID: Int64?
  public var rigSize: IndustryStructureSize?
  public var maximumRigSlots: Int?
  public var securityStatus: Double?

  private enum CodingKeys: String, CodingKey {
    case id, name, kind, manufacturingSystemID, solarSystemID
    case solarSystemName, securityBand
    case storedFacilityTaxRate = "facilityTaxRate"
    case facilityTaxRateIsEntered
    case reprocessingTaxRate, reprocessingCharacterID
    case reprocessingImplantsByCharacterID, jobCrews, productionCharacterIDs, rigs, serviceModules
    case activityAssignmentMode, manuallyEnabledActivities
    case structureMaterialBonusPercent, structureTimeBonusPercent
    case reprocessingEfficiencyBonusPercent, jobCostMultiplier, source
    case structureID, eveStructureName, ownerCorporationID
    case structureTypeID, structureGroupID, rigSize, maximumRigSlots
    case securityStatus
  }

  public init(
    id: UUID = UUID(),
    name: String = "",
    kind: IndustryStructureKind = .npcStation,
    manufacturingSystemID: UUID? = nil,
    solarSystemID: Int64 = EVEConstants.jitaSystemID,
    solarSystemName: String = "Jita",
    securityBand: SecurityBand? = nil,
    securityStatus: Double? = nil,
    regionID: Int64? = nil,
    facilityTaxRate: Double? = nil,
    reprocessingTaxRate: Double? = nil,
    reprocessingCharacterID: Int64? = nil,
    reprocessingImplantsByCharacterID: [Int64: OreRefiningImplant]? = nil,
    rigs: [IndustryRigConfiguration] = [],
    serviceModules: [IndustryServiceModuleConfiguration]? = nil,
    activityAssignmentMode: IndustryStructureActivityAssignmentMode =
      .automaticFromServiceModules,
    manuallyEnabledActivities: Set<IndustryActivitySystem>? = nil,
    structureMaterialBonusPercent: Double? = nil,
    structureTimeBonusPercent: Double? = nil,
    reprocessingEfficiencyBonusPercent: Double? = nil,
    jobCostMultiplier: Double = 1,
    source: IndustryModifierSource? = nil
  ) {
    self.id = id
    self.name = name
    self.kind = kind
    self.manufacturingSystemID = manufacturingSystemID
    self.solarSystemID = solarSystemID
    self.solarSystemName = solarSystemName
    self.securityBand =
      securityBand
      ?? SecurityBand.resolved(
        solarSystemID: solarSystemID,
        securityStatus: securityStatus,
        regionID: regionID
      )
    let enteredFacilityTaxRate = Self.acceptedRate(facilityTaxRate)
    self.storedFacilityTaxRate = enteredFacilityTaxRate ?? 0
    self.facilityTaxRateIsEntered = enteredFacilityTaxRate != nil
    self.reprocessingTaxRate = Self.acceptedRate(reprocessingTaxRate)
    self.reprocessingCharacterID = reprocessingCharacterID
    self.reprocessingImplantsByCharacterID =
      reprocessingImplantsByCharacterID
    self.rigs = rigs
    self.serviceModules = serviceModules
    self.activityAssignmentMode = activityAssignmentMode
    self.manuallyEnabledActivities = manuallyEnabledActivities
    self.structureMaterialBonusPercent =
      structureMaterialBonusPercent
      ?? kind.defaultManufacturingMaterialBonusPercent
    self.structureTimeBonusPercent =
      structureTimeBonusPercent
      ?? kind.defaultManufacturingTimeBonusPercent
    self.reprocessingEfficiencyBonusPercent =
      reprocessingEfficiencyBonusPercent
      ?? kind.defaultReprocessingEfficiencyBonusPercent
    self.jobCostMultiplier = jobCostMultiplier
    self.source = source ?? (kind == .custom ? .manual : .ravworksReference)
    self.structureID = nil
    self.eveStructureName = nil
    self.ownerCorporationID = nil
    self.structureTypeID = kind.typeID
    self.structureGroupID = nil
    self.rigSize = nil
    self.maximumRigSlots = kind == .npcStation ? 0 : 3
    self.securityStatus = securityStatus
  }

  /// The kinds of jobs this location can run.
  public var jobPools: [IndustrySlotPool] {
    IndustrySlotPool.allCases.filter { pool in
      switch pool {
      case .manufacturing: supportsActivity(.manufacturing)
      case .reaction: isReactionCapable
      case .science:
        IndustryActivitySystem.allCases.contains {
          $0.isScienceActivity && isScienceCapable(for: $0)
        }
      }
    }
  }

  public func crew(for pool: IndustrySlotPool) -> IndustryLocationCrew {
    jobCrews?[pool] ?? IndustryLocationCrew()
  }

  public mutating func setCrewMember(
    _ isMember: Bool,
    characterID: Int64,
    pool: IndustrySlotPool
  ) {
    var crew = crew(for: pool)
    crew.characterIDs.removeAll { $0 == characterID }
    if isMember { crew.characterIDs.append(characterID) }
    jobCrews = (jobCrews ?? [:]).merging([pool: crew]) { _, new in new }
  }

  public mutating func setTimeImplant(
    _ implant: IndustryTimeImplant?,
    inSlot slot: Int,
    characterID: Int64,
    pool: IndustrySlotPool
  ) {
    var crew = crew(for: pool)
    crew.setTimeImplant(implant, inSlot: slot, for: characterID)
    jobCrews = (jobCrews ?? [:]).merging([pool: crew]) { _, new in new }
  }

  /// Moves a producer list saved before the crews to the kind of job it meant.
  mutating func moveProducersToCrew() {
    guard let producers = productionCharacterIDs else { return }
    productionCharacterIDs = nil
    let pool: IndustrySlotPool =
      !supportsActivity(.manufacturing) && isReactionCapable ? .reaction : .manufacturing
    guard jobCrews?[pool] == nil else { return }
    for characterID in producers {
      setCrewMember(true, characterID: characterID, pool: pool)
    }
  }

  public func reprocessingImplant(
    for characterID: Int64
  ) -> OreRefiningImplant {
    reprocessingImplantsByCharacterID?[characterID] ?? .none
  }

  public mutating func setReprocessingImplant(
    _ implant: OreRefiningImplant,
    for characterID: Int64
  ) {
    var selections = reprocessingImplantsByCharacterID ?? [:]
    if implant == .none {
      selections.removeValue(forKey: characterID)
    } else {
      selections[characterID] = implant
    }
    reprocessingImplantsByCharacterID = selections.isEmpty ? nil : selections
  }

  public mutating func apply(
    definition: IndustryStructureDefinition
  ) {
    structureTypeID = definition.typeID
    structureGroupID = definition.groupID
    kind = IndustryStructureKind(typeID: definition.typeID) ?? kind
    rigSize = definition.size
    maximumRigSlots = definition.rigSlots
    structureMaterialBonusPercent =
      definition.manufacturingMaterialBonusPercent
    structureTimeBonusPercent = definition.manufacturingTimeBonusPercent
    reprocessingEfficiencyBonusPercent =
      definition.reprocessingEfficiencyBonusPercent
      ?? kind.defaultReprocessingEfficiencyBonusPercent
    jobCostMultiplier = definition.jobCostMultiplier
    source = .staticData
    rigs = Array(
      rigs.filter {
        $0.compatibleStructureSize == nil
          || $0.compatibleStructureSize == definition.size
      }.prefix(definition.rigSlots)
    )
    if let serviceModules {
      self.serviceModules = serviceModules.filter {
        $0.isCompatible(
          structureTypeID: definition.typeID,
          structureGroupID: definition.groupID
        )
      }
    }
  }

  public func materialBonusPercent(for category: ManufacturingCategory) -> Double {
    (1 - materialMultiplier(for: category)) * 100
  }

  public func timeBonusPercent(for category: ManufacturingCategory) -> Double {
    (1 - timeMultiplier(for: category)) * 100
  }

  public func materialMultiplier(for category: ManufacturingCategory) -> Double {
    let structureMultiplier = max(
      0,
      1 - structureMaterialBonusPercent / 100
    )
    return rigs.filter {
      $0.source != .unresolved
        && $0.supports(category)
        && ($0.compatibleStructureSize == nil
          || $0.compatibleStructureSize == rigSize)
    }.reduce(structureMultiplier) { multiplier, rig in
      multiplier * max(0, 1 - rig.materialBonus(in: securityBand) / 100)
    }
  }

  public func timeMultiplier(for category: ManufacturingCategory) -> Double {
    let structureMultiplier = max(
      0,
      1 - structureTimeBonusPercent / 100
    )
    return rigs.filter {
      $0.source != .unresolved
        && $0.supports(category)
        && ($0.compatibleStructureSize == nil
          || $0.compatibleStructureSize == rigSize)
    }.reduce(structureMultiplier) { multiplier, rig in
      multiplier * max(0, 1 - rig.timeBonus(in: securityBand) / 100)
    }
  }

  public var needsReview: Bool {
    securityBand == .unknown
      || source == .unresolved
      || rigs.contains { $0.source == .unresolved }
      || activityCapabilityNeedsReview
  }

  public var serviceCapabilityNeedsReview: Bool {
    kind == .npcStation
      || serviceModules == nil
      || serviceModules?.contains { $0.source == .unresolved } == true
  }

  public var effectiveActivityAssignmentMode: IndustryStructureActivityAssignmentMode {
    activityAssignmentMode ?? .automaticFromServiceModules
  }

  public var automaticallyEnabledActivities: Set<IndustryActivitySystem> {
    Set(
      IndustryActivitySystem.allCases.filter {
        supportsService(IndustryFacilityServiceActivity($0))
      }
    )
  }

  public var enabledActivities: Set<IndustryActivitySystem> {
    switch effectiveActivityAssignmentMode {
    case .automaticFromServiceModules:
      automaticallyEnabledActivities
    case .manual:
      manuallyEnabledActivities ?? []
    }
  }

  public var activityCapabilityNeedsReview: Bool {
    effectiveActivityAssignmentMode == .automaticFromServiceModules
      && serviceCapabilityNeedsReview
  }

  public mutating func setActivityAssignmentMode(
    _ mode: IndustryStructureActivityAssignmentMode
  ) {
    if mode == .manual,
      effectiveActivityAssignmentMode != .manual
    {
      manuallyEnabledActivities = automaticallyEnabledActivities
    }
    activityAssignmentMode = mode
  }

  public mutating func setActivity(
    _ activity: IndustryActivitySystem,
    enabled: Bool
  ) {
    if effectiveActivityAssignmentMode != .manual {
      setActivityAssignmentMode(.manual)
    }
    var activities = manuallyEnabledActivities ?? []
    if enabled {
      activities.insert(activity)
    } else {
      activities.remove(activity)
    }
    manuallyEnabledActivities = activities
  }

  public func supportsService(
    _ activity: IndustryFacilityServiceActivity
  ) -> Bool {
    if kind == .npcStation { return true }
    guard let serviceModules else {
      return true
    }
    return serviceModules.contains { $0.supports(activity) }
  }

  public func supportsActivity(
    _ activity: IndustryActivitySystem
  ) -> Bool {
    enabledActivities.contains(activity)
  }

  public var hasReprocessingService: Bool {
    supportsService(.reprocessing)
  }

  public func effectiveReprocessingYieldMultiplier(
    for kind: ReprocessableMaterialKind
  ) -> Double? {
    reprocessingYieldBasis(for: kind)?.effectiveYieldMultiplier
  }

  public func reprocessingYieldBasis(
    for kind: ReprocessableMaterialKind
  ) -> ReprocessingYieldBasis? {
    let serviceCandidates = (serviceModules ?? []).compactMap {
      module -> ReprocessingYieldCandidate? in
      guard module.supports(.reprocessing) else { return nil }
      let multiplier: Double?
      switch kind {
      case .asteroidOre: multiplier = module.normalOreYieldMultiplier
      case .moonOre: multiplier = module.moonOreYieldMultiplier
      case .ice: multiplier = module.iceYieldMultiplier
      case .gas: multiplier = module.gasYieldMultiplier
      case .unknown: multiplier = nil
      }
      guard let multiplier, multiplier.isFinite, multiplier > 0 else {
        return nil
      }
      return ReprocessingYieldCandidate(
        sourceKind: .serviceModule,
        sourceName: module.name,
        sourceTypeID: module.typeID,
        multiplier: multiplier
      )
    }
    guard !serviceCandidates.isEmpty else { return nil }

    let rigCandidates = rigs.compactMap {
      rig -> ReprocessingYieldCandidate? in
      guard rig.source != .unresolved,
        rig.compatibleStructureSize == nil
          || rigSize == nil
          || rig.compatibleStructureSize == rigSize
      else { return nil }
      guard
        let multiplier = rig.reprocessingYieldMultiplier(
          for: kind,
          in: securityBand
        ), multiplier.isFinite, multiplier > 0
      else { return nil }
      return ReprocessingYieldCandidate(
        sourceKind: .rig,
        sourceName: rig.name,
        sourceTypeID: rig.typeID,
        multiplier: multiplier
      )
    }
    let candidates =
      kind == .gas ? serviceCandidates : serviceCandidates + rigCandidates
    guard
      let selected = candidates.max(by: { lhs, rhs in
        if lhs.multiplier != rhs.multiplier {
          return lhs.multiplier < rhs.multiplier
        }
        return lhs.sourceKind == .serviceModule && rhs.sourceKind == .rig
      })
    else { return nil }
    let structureBonus =
      reprocessingEfficiencyBonusPercent
      ?? self.kind.defaultReprocessingEfficiencyBonusPercent
    guard structureBonus.isFinite, structureBonus >= 0 else { return nil }
    let yield = selected.multiplier * (1 + structureBonus / 100)
    guard yield.isFinite, yield > 0 else { return nil }
    return ReprocessingYieldBasis(
      sourceKind: selected.sourceKind,
      sourceName: selected.sourceName,
      sourceTypeID: selected.sourceTypeID,
      equipmentYieldMultiplier: selected.multiplier,
      structureBonusPercent: structureBonus,
      effectiveYieldMultiplier: yield
    )
  }

  public var isReprocessingCapable: Bool {
    reprocessingReadinessIssues.isEmpty
  }

  public var reprocessingReadinessIssues: [ReprocessingReadinessIssue] {
    var issues: [ReprocessingReadinessIssue] = []
    if !hasReprocessingService {
      issues.append(.missingService)
    }
    if effectiveReprocessingYieldMultiplier(for: .asteroidOre) == nil,
      effectiveReprocessingYieldMultiplier(for: .moonOre) == nil
    {
      issues.append(.missingOreYield)
    }
    if effectiveReprocessingTaxRate == nil {
      issues.append(.unconfirmedTax)
    }
    return issues
  }

  /// The owner-entered job facility tax, or `nil` when the structure uses
  /// its standard. Setting `nil` returns to the standard.
  public var enteredFacilityTaxRate: Double? {
    get {
      (facilityTaxRateIsEntered ?? (storedFacilityTaxRate != 0))
        ? storedFacilityTaxRate : nil
    }
    set {
      if let accepted = Self.acceptedRate(newValue) {
        storedFacilityTaxRate = accepted
        facilityTaxRateIsEntered = true
      } else {
        storedFacilityTaxRate = 0
        facilityTaxRateIsEntered = false
      }
    }
  }

  /// Effective job facility tax for Manufacturing, Reactions and Science:
  /// the entered tax, otherwise the standard of the structure kind.
  public var facilityTaxRate: Double {
    get {
      enteredFacilityTaxRate
        ?? kind.defaultFacilityTaxRate
        ?? storedFacilityTaxRate
    }
    set { enteredFacilityTaxRate = newValue }
  }

  /// The entered Reprocessing tax, otherwise the standard of the structure
  /// kind. `nil` remains an explicitly unknown tax.
  public var effectiveReprocessingTaxRate: Double? {
    reprocessingTaxRate ?? kind.defaultReprocessingTaxRate
  }

  private static func acceptedRate(_ value: Double?) -> Double? {
    guard let value, value.isFinite, value >= 0, value < 1 else { return nil }
    return value
  }

  public var isReactionCapable: Bool {
    guard securityBand != .highSecurity, securityBand != .unknown else {
      return false
    }
    return (kind == .athanor || kind == .tatara)
      && supportsActivity(.reaction)
  }

  public var reactionMaterialMultiplier: Double {
    let bonus = rigs.filter {
      $0.source != .unresolved && $0.isReactionRig
    }
    .map { $0.materialBonus(in: securityBand) }.reduce(0, +)
    return max(0, 1 - bonus / 100)
  }

  public var reactionTimeMultiplier: Double {
    let bonus = rigs.filter {
      $0.source != .unresolved && $0.isReactionRig
    }
    .map { $0.timeBonus(in: securityBand) }.reduce(0, +)
    return max(0, 1 - bonus / 100)
  }

  public var isScienceCapable: Bool {
    IndustryActivitySystem.allCases.contains {
      $0.isScienceActivity && isScienceCapable(for: $0)
    }
  }

  public func isScienceCapable(
    for activity: IndustryActivitySystem
  ) -> Bool {
    activity.isScienceActivity
      && securityBand != .unknown
      && kind != .custom
      && supportsActivity(activity)
  }

  public func scienceTimeMultiplier(
    for activity: IndustryActivitySystem
  ) -> Double {
    guard activity.isScienceActivity else { return 1 }
    return rigs.filter {
      $0.source != .unresolved
        && $0.supportsScience(activity)
        && ($0.compatibleStructureSize == nil
          || $0.compatibleStructureSize == rigSize)
    }.reduce(1) { multiplier, rig in
      multiplier * max(0, 1 - rig.timeBonus(in: securityBand) / 100)
    }
  }

  public func scienceJobCostMultiplier(
    for activity: IndustryActivitySystem
  ) -> Double {
    guard activity.isScienceActivity else { return jobCostMultiplier }
    let rigMultiplier = rigs.filter {
      $0.source != .unresolved
        && $0.supportsScience(activity)
        && ($0.compatibleStructureSize == nil
          || $0.compatibleStructureSize == rigSize)
    }.reduce(1) { multiplier, rig in
      multiplier * max(0, 1 - rig.jobCostBonus(in: securityBand) / 100)
    }
    return jobCostMultiplier * rigMultiplier
  }

  public var displayName: String {
    let accepted = name.trimmingCharacters(in: .whitespacesAndNewlines)
    if !accepted.isEmpty { return accepted }
    if let eveStructureName, !eveStructureName.isEmpty {
      return eveStructureName
    }
    return "Unnamed structure / station"
  }
}

public enum MarketBrokerFeeSource: String, Codable, Equatable, Sendable {
  case npcStation
  case manualFallback
  case playerStructureNotExposedByESI
  case unresolvedLocation
}

public struct MarketFeeCalculation: Codable, Equatable, Sendable {
  public let characterID: Int64
  public let locationID: Int64?
  public let locationName: String?
  public let brokerFeeSource: MarketBrokerFeeSource?
  public let accountingLevel: Int?
  public let brokerRelationsLevel: Int?
  public let factionStanding: Double?
  public let corporationStanding: Double?
  public let skillsState: DataFreshness
  public let standingsState: DataFreshness
  public let skillsSource: SourceIdentity
  public let standingsSource: SourceIdentity
  public let calculatedAt: Date
  public let ruleVersion: String
  public let warnings: [String]

  public init(
    characterID: Int64,
    locationID: Int64? = nil,
    locationName: String? = nil,
    brokerFeeSource: MarketBrokerFeeSource? = nil,
    accountingLevel: Int?,
    brokerRelationsLevel: Int?,
    factionStanding: Double?,
    corporationStanding: Double?,
    skillsState: DataFreshness,
    standingsState: DataFreshness,
    skillsSource: SourceIdentity,
    standingsSource: SourceIdentity,
    calculatedAt: Date,
    ruleVersion: String,
    warnings: [String]
  ) {
    self.characterID = characterID
    self.locationID = locationID
    self.locationName = locationName
    self.brokerFeeSource = brokerFeeSource
    self.accountingLevel = accountingLevel
    self.brokerRelationsLevel = brokerRelationsLevel
    self.factionStanding = factionStanding
    self.corporationStanding = corporationStanding
    self.skillsState = skillsState
    self.standingsState = standingsState
    self.skillsSource = skillsSource
    self.standingsSource = standingsSource
    self.calculatedAt = calculatedAt
    self.ruleVersion = ruleVersion
    self.warnings = warnings
  }

  public var freshness: DataFreshness {
    if skillsState == .forbidden || standingsState == .forbidden {
      return .forbidden
    }
    if skillsState == .unavailable || standingsState == .unavailable {
      return .unavailable
    }
    if skillsState == .partial || standingsState == .partial {
      return .partial
    }
    if skillsState == .stale || standingsState == .stale {
      return .stale
    }
    return .fresh
  }
}

public enum SalesMarginAssessment: String, Codable, Equatable, Sendable {
  case belowMinimum
  case belowTarget
  case meetsMinimum
  case meetsTarget
}

public struct MarketProfitabilityConfiguration: Codable, Equatable, Sendable {
  public private(set) var minimumSalesMarginRate: Double?
  public private(set) var targetSalesMarginRate: Double?

  public init(
    minimumSalesMarginRate: Double? = nil,
    targetSalesMarginRate: Double? = nil
  ) {
    self.minimumSalesMarginRate = Self.validMarginRate(
      minimumSalesMarginRate
    )
    self.targetSalesMarginRate = Self.validMarginRate(targetSalesMarginRate)
  }

  public var isValid: Bool {
    guard let minimumSalesMarginRate, let targetSalesMarginRate else {
      return true
    }
    return minimumSalesMarginRate <= targetSalesMarginRate
  }

  public mutating func setMinimumSalesMarginRate(_ rate: Double?) {
    guard let rate else {
      minimumSalesMarginRate = nil
      return
    }
    guard let accepted = Self.validMarginRate(rate) else { return }
    minimumSalesMarginRate = accepted
  }

  public mutating func setTargetSalesMarginRate(_ rate: Double?) {
    guard let rate else {
      targetSalesMarginRate = nil
      return
    }
    guard let accepted = Self.validMarginRate(rate) else { return }
    targetSalesMarginRate = accepted
  }

  public func assessment(for margin: Double?) -> SalesMarginAssessment? {
    guard isValid, let margin, margin.isFinite else { return nil }
    if let targetSalesMarginRate, margin >= targetSalesMarginRate {
      return .meetsTarget
    }
    if let minimumSalesMarginRate {
      return margin >= minimumSalesMarginRate
        ? .meetsMinimum : .belowMinimum
    }
    return targetSalesMarginRate == nil ? nil : .belowTarget
  }

  private enum CodingKeys: String, CodingKey {
    case minimumSalesMarginRate
    case targetSalesMarginRate
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      minimumSalesMarginRate: try container.decodeIfPresent(
        Double.self,
        forKey: .minimumSalesMarginRate
      ),
      targetSalesMarginRate: try container.decodeIfPresent(
        Double.self,
        forKey: .targetSalesMarginRate
      )
    )
  }

  private static func validMarginRate(_ rate: Double?) -> Double? {
    guard let rate, rate.isFinite, rate >= 0, rate < 1 else { return nil }
    return rate
  }
}

public struct MarketTaxConfiguration: Codable, Equatable, Sendable {
  public static let ruleVersion = "ccp-market-fees-2026-08-13"
  public static let exordiumRegionID: Int64 = 10_001_004
  public static let exordiumNonImmediateOrderFeeRate = 0.05

  public var traderCharacterID: Int64?
  public var salesTaxRate: Double?
  public var brokerFeeRate: Double?
  public var manualBrokerFeeRate: Double?
  public var manualBrokerFeeUpdatedAt: Date?
  public var calculation: MarketFeeCalculation?

  public init(
    traderCharacterID: Int64? = nil,
    salesTaxRate: Double? = nil,
    brokerFeeRate: Double? = nil,
    manualBrokerFeeRate: Double? = nil,
    manualBrokerFeeUpdatedAt: Date? = nil,
    calculation: MarketFeeCalculation? = nil
  ) {
    self.traderCharacterID = traderCharacterID
    self.salesTaxRate = salesTaxRate
    self.brokerFeeRate = brokerFeeRate
    self.manualBrokerFeeRate = Self.validRate(manualBrokerFeeRate)
    self.manualBrokerFeeUpdatedAt =
      self.manualBrokerFeeRate == nil ? nil : manualBrokerFeeUpdatedAt
    self.calculation = calculation
  }

  public var effectiveSalesTaxRate: Double? {
    guard calculation?.characterID == traderCharacterID else { return nil }
    return salesTaxRate
  }

  public var effectiveBrokerFeeRate: Double? {
    automaticBrokerFeeRate ?? Self.validRate(manualBrokerFeeRate)
  }

  public var automaticBrokerFeeRate: Double? {
    guard calculation?.characterID == traderCharacterID else { return nil }
    return Self.validRate(brokerFeeRate)
  }

  public var effectiveBrokerFeeSource: MarketBrokerFeeSource? {
    if automaticBrokerFeeRate != nil {
      return calculation?.brokerFeeSource
    }
    return Self.validRate(manualBrokerFeeRate) == nil ? nil : .manualFallback
  }

  public var isManualBrokerFeeFallbackActive: Bool {
    effectiveBrokerFeeSource == .manualFallback
  }

  public mutating func setManualBrokerFeeRate(
    _ rate: Double?,
    updatedAt: Date = .now
  ) {
    guard let rate else {
      manualBrokerFeeRate = nil
      manualBrokerFeeUpdatedAt = nil
      return
    }
    guard let acceptedRate = Self.validRate(rate) else { return }
    manualBrokerFeeRate = acceptedRate
    manualBrokerFeeUpdatedAt = updatedAt
  }

  public func isTraderSelectionValid(
    connectedCharacterIDs: Set<Int64>
  ) -> Bool {
    guard let traderCharacterID else { return true }
    return connectedCharacterIDs.contains(traderCharacterID)
  }

  public mutating func selectTrader(
    characterID: Int64?,
    capability: CharacterCapabilitySnapshot?
  ) {
    traderCharacterID = characterID
    guard let characterID,
      let capability,
      capability.character.id == characterID
    else {
      salesTaxRate = nil
      brokerFeeRate = nil
      calculation = nil
      return
    }
    apply(capability: capability)
  }

  public mutating func apply(
    capability: CharacterCapabilitySnapshot,
    at location: ProcurementLocation = .jita
  ) {
    traderCharacterID = capability.character.id
    let acceptedSkillStates: Set<DataFreshness> = [.fresh, .stale]
    let acceptedStandingStates: Set<DataFreshness> = [.fresh, .stale]
    let skillValues =
      acceptedSkillStates.contains(capability.skills.state)
      ? capability.skills.value : nil
    let standingValues =
      acceptedStandingStates.contains(capability.standings.state)
      ? capability.standings.value : nil
    let accountingLevel = skillValues.map { skills in
      skills.first {
        $0.skillID == EVEConstants.accountingSkillTypeID
      }?.activeLevel ?? 0
    }
    let brokerRelationsLevel = skillValues.map { skills in
      skills.first {
        $0.skillID == EVEConstants.brokerRelationsSkillTypeID
      }?.activeLevel ?? 0
    }
    let factionStanding = standingValues.flatMap { standings in
      location.ownerFactionID.map { standings[$0] ?? 0 }
    }
    let corporationStanding = standingValues.flatMap { standings in
      location.ownerCorporationID.map { standings[$0] ?? 0 }
    }

    salesTaxRate = accountingLevel.map {
      max(0, 0.075 * (1 - 0.11 * Double(min(max($0, 0), 5))))
    }
    let brokerFeeSource: MarketBrokerFeeSource
    if location.kind == .playerStructure {
      brokerFeeSource = .playerStructureNotExposedByESI
      brokerFeeRate = nil
    } else if let brokerRelationsLevel, let factionStanding,
      let corporationStanding
    {
      brokerFeeSource = .npcStation
      let standardBrokerFeeRate = max(
        0.01,
        0.03
          - 0.003 * Double(min(max(brokerRelationsLevel, 0), 5))
          - 0.0003 * min(max(factionStanding, -10), 10)
          - 0.0002 * min(max(corporationStanding, -10), 10)
      )
      brokerFeeRate =
        standardBrokerFeeRate
        + (location.regionID == Self.exordiumRegionID
          ? Self.exordiumNonImmediateOrderFeeRate : 0)
    } else {
      brokerFeeSource = .unresolvedLocation
      brokerFeeRate = nil
    }

    var warnings: [String] = []
    if salesTaxRate == nil {
      warnings.append("Accounting skill data is unavailable.")
    }
    if brokerFeeSource == .playerStructureNotExposedByESI {
      warnings.append(
        "The Player Structure broker fee is owner-defined and is not exposed by ESI."
      )
    } else if brokerFeeRate == nil {
      warnings.append(
        "The station owner, Broker Relations or standing data is unavailable."
      )
    }
    if brokerFeeRate != nil, location.regionID == Self.exordiumRegionID {
      warnings.append(
        "The fee includes Exordium's additional 5% charge for non-immediate market orders."
      )
    }
    if capability.skills.state == .stale
      || capability.standings.state == .stale
    {
      warnings.append("The fee calculation uses a stale ESI snapshot.")
    }
    calculation = MarketFeeCalculation(
      characterID: capability.character.id,
      locationID: location.locationID,
      locationName: location.name,
      brokerFeeSource: brokerFeeSource,
      accountingLevel: accountingLevel,
      brokerRelationsLevel: brokerRelationsLevel,
      factionStanding: factionStanding,
      corporationStanding: corporationStanding,
      skillsState: capability.skills.state,
      standingsState: capability.standings.state,
      skillsSource: capability.skills.source,
      standingsSource: capability.standings.source,
      calculatedAt: .now,
      ruleVersion: Self.ruleVersion,
      warnings: warnings
    )
  }

  private enum CodingKeys: String, CodingKey {
    case traderCharacterID
    case salesTaxRate
    case brokerFeeRate
    case manualBrokerFeeRate
    case manualBrokerFeeUpdatedAt
    case calculation
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    traderCharacterID = try container.decodeIfPresent(
      Int64.self,
      forKey: .traderCharacterID
    )
    salesTaxRate = try container.decodeIfPresent(
      Double.self,
      forKey: .salesTaxRate
    )
    brokerFeeRate = try container.decodeIfPresent(
      Double.self,
      forKey: .brokerFeeRate
    )
    manualBrokerFeeRate = Self.validRate(
      try container.decodeIfPresent(
        Double.self,
        forKey: .manualBrokerFeeRate
      )
    )
    manualBrokerFeeUpdatedAt =
      manualBrokerFeeRate == nil
      ? nil
      : try container.decodeIfPresent(
        Date.self,
        forKey: .manualBrokerFeeUpdatedAt
      )
    calculation = try container.decodeIfPresent(
      MarketFeeCalculation.self,
      forKey: .calculation
    )
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encodeIfPresent(
      traderCharacterID,
      forKey: .traderCharacterID
    )
    try container.encodeIfPresent(salesTaxRate, forKey: .salesTaxRate)
    try container.encodeIfPresent(brokerFeeRate, forKey: .brokerFeeRate)
    try container.encodeIfPresent(
      manualBrokerFeeRate,
      forKey: .manualBrokerFeeRate
    )
    try container.encodeIfPresent(
      manualBrokerFeeUpdatedAt,
      forKey: .manualBrokerFeeUpdatedAt
    )
    try container.encodeIfPresent(calculation, forKey: .calculation)
  }

  private static func validRate(_ rate: Double?) -> Double? {
    guard let rate, rate.isFinite, rate >= 0, rate < 1 else { return nil }
    return rate
  }
}

/// Per-plan Planner choice whether jobs of the final products and of the
/// intermediates are split by the scheduling rules. Switched off, a stage is
/// not split at all: final products keep one job per request line (and per
/// supplied BPO/BPC slice), intermediates one job per product and Blueprint
/// slice. Both default to `true`; a missing value (older plans) means both.
public struct IndustryJobSplitting: Codable, Equatable, Sendable {
  public var splitsFinalProducts: Bool
  public var splitsIntermediates: Bool

  public init(splitsFinalProducts: Bool = true, splitsIntermediates: Bool = true) {
    self.splitsFinalProducts = splitsFinalProducts
    self.splitsIntermediates = splitsIntermediates
  }

  private enum CodingKeys: String, CodingKey {
    case splitsFinalProducts, splitsIntermediates
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    splitsFinalProducts =
      try container.decodeIfPresent(Bool.self, forKey: .splitsFinalProducts) ?? true
    splitsIntermediates =
      try container.decodeIfPresent(Bool.self, forKey: .splitsIntermediates) ?? true
  }
}

public struct ProductionSchedulingConfiguration: Codable, Equatable, Sendable {
  /// Former manual slot counts. Kept in the stored format for compatibility
  /// but no longer used: without an enabled character every pool uses
  /// `fallbackSlotsPerPool`.
  public var reactionSlots: Int
  public var manufacturingSlots: Int
  public var scienceSlots: Int
  public var doNotSplitShorterThanDays: Double
  public var maximumJobDays: Double
  /// Standard reaction batch for the time schedule. A reaction job is split
  /// into batches of at least this many runs; `0` uses the day window.
  public var reactionRunsPerJob: Int
  public var alwaysUseDefaultMode: Bool
  /// Per-character industry permissions. As soon as one assignment is
  /// enabled, the enabled characters' slots replace the one-slot fallback.
  public var characterAssignments: [CharacterIndustryAssignment]

  public init(
    reactionSlots: Int = 1,
    manufacturingSlots: Int = 1,
    scienceSlots: Int = 1,
    doNotSplitShorterThanDays: Double = 1,
    maximumJobDays: Double = 3,
    reactionRunsPerJob: Int = 100,
    alwaysUseDefaultMode: Bool = false,
    characterAssignments: [CharacterIndustryAssignment] = []
  ) {
    self.reactionSlots = reactionSlots
    self.manufacturingSlots = manufacturingSlots
    self.scienceSlots = scienceSlots
    self.doNotSplitShorterThanDays = doNotSplitShorterThanDays
    self.maximumJobDays = maximumJobDays
    self.reactionRunsPerJob = max(0, reactionRunsPerJob)
    self.alwaysUseDefaultMode = alwaysUseDefaultMode
    self.characterAssignments = characterAssignments
  }

  private enum CodingKeys: String, CodingKey {
    case reactionSlots, manufacturingSlots, scienceSlots
    case doNotSplitShorterThanDays, maximumJobDays, reactionRunsPerJob
    case alwaysUseDefaultMode, characterAssignments
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    reactionSlots = try container.decode(Int.self, forKey: .reactionSlots)
    manufacturingSlots = try container.decode(
      Int.self,
      forKey: .manufacturingSlots
    )
    scienceSlots =
      try container.decodeIfPresent(Int.self, forKey: .scienceSlots) ?? 1
    doNotSplitShorterThanDays = try container.decode(
      Double.self,
      forKey: .doNotSplitShorterThanDays
    )
    maximumJobDays = try container.decode(Double.self, forKey: .maximumJobDays)
    reactionRunsPerJob = max(
      0,
      try container.decodeIfPresent(Int.self, forKey: .reactionRunsPerJob)
        ?? 100
    )
    alwaysUseDefaultMode = try container.decode(
      Bool.self,
      forKey: .alwaysUseDefaultMode
    )
    characterAssignments =
      try container.decodeIfPresent(
        [CharacterIndustryAssignment].self,
        forKey: .characterAssignments
      ) ?? []
  }

  /// Slots per pool while no character is enabled for industry.
  public static let fallbackSlotsPerPool = 1

  /// Maximum number of schedule pieces of one job; keeps the estimate cheap.
  public static let maximumPiecesPerJob = 500

  /// Splits one planned job into the runs of its scheduled pieces.
  ///
  /// - Reactions with `reactionRunsPerJob > 0` become `runs / batch` batches
  ///   (at least one), so every batch has at least the standard run count; a
  ///   remainder makes batches longer instead of creating a short batch.
  /// - Manufacturing (and reactions without a batch size) uses the day window:
  ///   a job up to "don't split shorter than" stays whole; otherwise it is
  ///   split so no piece is longer than "no jobs longer than" and, to fill
  ///   free compatible slots, into more pieces as long as each piece keeps at
  ///   least the minimum length. Both limits are checked against whole runs,
  ///   so rounding never creates a piece shorter than the minimum or (beyond a
  ///   single run) longer than the maximum. A single run longer than the
  ///   maximum stays a longer job.
  /// - Science jobs are never split.
  ///
  /// Runs are distributed evenly; earlier pieces take the extra runs.
  public func splitRuns(
    runs: Int,
    durationSeconds: Int64,
    activity: IndustrySlotActivity,
    compatibleSlots: Int
  ) -> [Int] {
    guard runs > 1, durationSeconds > 0, activity.pool != .science else {
      return [max(0, runs)]
    }
    let pieces: Int
    if activity == .reaction, reactionRunsPerJob > 0 {
      pieces = max(1, runs / reactionRunsPerJob)
    } else {
      let day = 86_400.0
      let duration = Double(durationSeconds)
      let minimum =
        doNotSplitShorterThanDays.isFinite
        ? max(0, doNotSplitShorterThanDays) * day : 0
      let maximum =
        maximumJobDays.isFinite && maximumJobDays > 0
        ? maximumJobDays * day : .infinity
      guard duration > minimum else { return [runs] }
      // Pieces hold whole runs, so both limits are applied in runs: the
      // shortest piece must still reach the minimum and the longest must
      // stay within the maximum (a single run may still be longer).
      let runDuration = duration / Double(runs)
      let tolerance = 1e-9
      let forcedByMaximum: Int
      if maximum.isFinite {
        let maximumRunsPerPiece = max(
          1,
          Int(min(1e9, floor(maximum / runDuration + tolerance)))
        )
        forcedByMaximum =
          (runs + maximumRunsPerPiece - 1) / maximumRunsPerPiece
      } else {
        forcedByMaximum = 1
      }
      let slotLimit = max(1, compatibleSlots)
      let fillingSlots: Int
      if minimum > 0 {
        let minimumRunsPerPiece = max(
          1,
          Int(min(1e9, ceil(minimum / runDuration - tolerance)))
        )
        fillingSlots = min(slotLimit, runs / minimumRunsPerPiece)
      } else {
        fillingSlots = slotLimit
      }
      pieces = max(1, forcedByMaximum, fillingSlots)
    }
    let count = min(pieces, runs, Self.maximumPiecesPerJob)
    let base = runs / count
    let extra = runs % count
    return (0..<count).map { $0 < extra ? base + 1 : base }
  }

  public func assignment(for characterID: Int64) -> CharacterIndustryAssignment? {
    characterAssignments.first { $0.characterID == characterID }
  }

  /// Inserts or replaces the assignment of one character.
  public mutating func setAssignment(_ assignment: CharacterIndustryAssignment) {
    if let index = characterAssignments.firstIndex(where: {
      $0.characterID == assignment.characterID
    }) {
      characterAssignments[index] = assignment
    } else {
      characterAssignments.append(assignment)
    }
  }

  /// Resolves the slot pools used for the elapsed-time estimate. Enabled
  /// characters contribute `min(skill maximum, configured limit)` per pool;
  /// without any enabled character every pool falls back to exactly one
  /// slot. The stored manual slot counts are no longer used (owner decision
  /// 25.10.2026); they stay in the format only for compatibility.
  public func resolvedSlotGroups(
    capabilities: [CharacterCapabilitySnapshot]
  ) -> IndustrySlotResolution {
    let enabled = characterAssignments.filter(\.isEnabled)
    guard !enabled.isEmpty else {
      return IndustrySlotResolution(
        source: .manual,
        groups: [
          IndustrySlotGroup(
            characterID: nil,
            pool: .manufacturing,
            count: Self.fallbackSlotsPerPool,
            activities: [.manufacturing]
          ),
          IndustrySlotGroup(
            characterID: nil,
            pool: .reaction,
            count: Self.fallbackSlotsPerPool,
            activities: [.reaction]
          ),
          IndustrySlotGroup(
            characterID: nil,
            pool: .science,
            count: Self.fallbackSlotsPerPool,
            activities: [.copying, .research, .invention]
          ),
        ],
        enabledCharacterCount: 0,
        warnings: []
      )
    }
    var groups: [IndustrySlotGroup] = []
    var warnings: [DomainWarning] = []
    for assignment in enabled.sorted(by: { $0.characterID < $1.characterID }) {
      let snapshot = capabilities.first {
        $0.character.id == assignment.characterID
      }
      let maximum = IndustrySkillSlotLimits(snapshot: snapshot)
      for pool in IndustrySlotPool.allCases {
        let activities = assignment.allowedActivities.filter {
          $0.pool == pool
        }
        guard !activities.isEmpty else { continue }
        let limit = assignment.slotLimit(for: pool)
        let count: Int
        if let skillMaximum = maximum.slots(for: pool) {
          count = min(skillMaximum, limit ?? skillMaximum)
        } else if let limit {
          count = limit
          warnings.append(
            DomainWarning(
              code: "industry.slots.skills-unavailable-manual-limit",
              format:
                "Skills of %@ are unavailable; the configured %@ slot limit %@ is used without skill verification.",
              arguments: [assignment.characterName, pool.rawValue, "\(limit)"],
              severity: .warning
            )
          )
        } else {
          count = 0
          warnings.append(
            DomainWarning(
              code: "industry.slots.skills-unavailable",
              format:
                "Skills of %@ are unavailable; this character contributes no %@ slots until skills are synchronized or a slot limit is entered.",
              arguments: [assignment.characterName, pool.rawValue],
              severity: .warning
            )
          )
        }
        guard count > 0 else { continue }
        groups.append(
          IndustrySlotGroup(
            characterID: assignment.characterID,
            pool: pool,
            count: count,
            activities: activities
          )
        )
      }
    }
    return IndustrySlotResolution(
      source: .characters,
      groups: groups,
      enabledCharacterCount: enabled.count,
      warnings: warnings
    )
  }
}

/// Industry activities that occupy a character job slot.
public enum IndustrySlotActivity: String, Codable, CaseIterable, Hashable,
  Identifiable, Sendable
{
  case manufacturing
  case reaction
  case copying
  case research
  case invention

  public var id: String { rawValue }

  public var pool: IndustrySlotPool {
    switch self {
    case .manufacturing: .manufacturing
    case .reaction: .reaction
    case .copying, .research, .invention: .science
    }
  }
}

/// EVE slot pools: copying, research and invention share the science slots.
public enum IndustrySlotPool: String, Codable, CaseIterable, Hashable,
  Identifiable, Sendable
{
  case manufacturing
  case reaction
  case science

  public var id: String { rawValue }
}

public struct CharacterIndustryAssignment: Codable, Equatable, Identifiable,
  Sendable
{
  public var id: Int64 { characterID }
  public let characterID: Int64
  /// Last known name, kept for display while no capability snapshot exists.
  public var characterName: String
  public var isEnabled: Bool
  public var allowedActivities: Set<IndustrySlotActivity>
  /// `nil` uses the skill maximum of the pool.
  public var manufacturingSlotLimit: Int?
  public var reactionSlotLimit: Int?
  public var scienceSlotLimit: Int?
  /// Read once: implants saved per character move to the locations on load.
  var timeImplants: [IndustryTimeImplant]? = nil

  public init(
    characterID: Int64,
    characterName: String,
    isEnabled: Bool = false,
    allowedActivities: Set<IndustrySlotActivity> = Set(
      IndustrySlotActivity.allCases
    ),
    manufacturingSlotLimit: Int? = nil,
    reactionSlotLimit: Int? = nil,
    scienceSlotLimit: Int? = nil
  ) {
    self.characterID = characterID
    self.characterName = characterName
    self.isEnabled = isEnabled
    self.allowedActivities = allowedActivities
    self.manufacturingSlotLimit = manufacturingSlotLimit.map { max(0, $0) }
    self.reactionSlotLimit = reactionSlotLimit.map { max(0, $0) }
    self.scienceSlotLimit = scienceSlotLimit.map { max(0, $0) }
  }

  public func slotLimit(for pool: IndustrySlotPool) -> Int? {
    switch pool {
    case .manufacturing: manufacturingSlotLimit.map { max(0, $0) }
    case .reaction: reactionSlotLimit.map { max(0, $0) }
    case .science: scienceSlotLimit.map { max(0, $0) }
    }
  }

  public mutating func setSlotLimit(_ limit: Int?, for pool: IndustrySlotPool) {
    let value = limit.map { max(0, $0) }
    switch pool {
    case .manufacturing: manufacturingSlotLimit = value
    case .reaction: reactionSlotLimit = value
    case .science: scienceSlotLimit = value
    }
  }
}

/// Who runs one kind of job at a location, and the implants planned for them
/// there. They are an assumption per location, not read from the current clone.
public struct IndustryLocationCrew: Codable, Equatable, Sendable {
  /// Empty allows every character.
  public var characterIDs: [Int64] = []
  public var timeImplantsByCharacterID: [Int64: [IndustryTimeImplant]] = [:]

  public init() {}

  public func includes(characterID: Int64) -> Bool {
    characterIDs.isEmpty || characterIDs.contains(characterID)
  }

  public func timeImplants(for characterID: Int64) -> [IndustryTimeImplant] {
    timeImplantsByCharacterID[characterID] ?? []
  }

  public func timeImplant(inSlot slot: Int, for characterID: Int64) -> IndustryTimeImplant? {
    timeImplants(for: characterID).first { $0.slot == slot }
  }

  /// A slot holds one implant.
  public mutating func setTimeImplant(
    _ implant: IndustryTimeImplant?,
    inSlot slot: Int,
    for characterID: Int64
  ) {
    var implants = timeImplants(for: characterID).filter { $0.slot != slot }
    if let implant { implants.append(implant) }
    timeImplantsByCharacterID[characterID] = implants.isEmpty ? nil : implants
  }
}

/// "Beancounter" implants that shorten industry jobs. Each implant slot holds
/// one implant; bonuses are the SDE values. The SDE has none for reactions.
public enum IndustryTimeImplant: Int64, Codable, CaseIterable, Identifiable, Sendable {
  case industryBX801 = 27_170
  case industryBX802 = 27_167
  case industryBX804 = 27_171
  case scienceSC801 = 27_185
  case scienceSC803 = 27_178
  case scienceSC805 = 27_184
  case researchRR601 = 27_180
  case researchRR603 = 27_177
  case researchRR605 = 27_179
  case metallurgyMY701 = 27_182
  case metallurgyMY703 = 27_176
  case metallurgyMY705 = 27_181

  public var id: Int64 { rawValue }
  public var typeID: Int64 { rawValue }

  public var name: String {
    switch self {
    case .industryBX801: "Zainou 'Beancounter' Industry BX-801"
    case .industryBX802: "Zainou 'Beancounter' Industry BX-802"
    case .industryBX804: "Zainou 'Beancounter' Industry BX-804"
    case .scienceSC801: "Zainou 'Beancounter' Science SC-801"
    case .scienceSC803: "Zainou 'Beancounter' Science SC-803"
    case .scienceSC805: "Zainou 'Beancounter' Science SC-805"
    case .researchRR601: "Zainou 'Beancounter' Research RR-601"
    case .researchRR603: "Zainou 'Beancounter' Research RR-603"
    case .researchRR605: "Zainou 'Beancounter' Research RR-605"
    case .metallurgyMY701: "Zainou 'Beancounter' Metallurgy MY-701"
    case .metallurgyMY703: "Zainou 'Beancounter' Metallurgy MY-703"
    case .metallurgyMY705: "Zainou 'Beancounter' Metallurgy MY-705"
    }
  }

  public var slot: Int {
    switch self {
    case .researchRR601, .researchRR603, .researchRR605: 6
    case .metallurgyMY701, .metallurgyMY703, .metallurgyMY705: 7
    default: 8
    }
  }

  public var shortName: String {
    String(name.split(separator: " ").last ?? "")
  }

  public var pool: IndustrySlotPool {
    switch self {
    case .industryBX801, .industryBX802, .industryBX804: .manufacturing
    default: .science
    }
  }

  /// The implant slots that matter for a kind of job, in slot order.
  public static func slots(for pool: IndustrySlotPool) -> [Int] {
    Set(allCases.filter { $0.pool == pool }.map(\.slot)).sorted()
  }

  public var timeBonusPercent: Double {
    switch self {
    case .industryBX801, .scienceSC801, .researchRR601, .metallurgyMY701: 1
    case .industryBX802: 2
    case .scienceSC803, .researchRR603, .metallurgyMY703: 3
    case .industryBX804: 4
    case .scienceSC805, .researchRR605, .metallurgyMY705: 5
    }
  }

  func applies(to kind: BlueprintActivityDefinition.Kind) -> Bool {
    switch self {
    case .industryBX801, .industryBX802, .industryBX804: kind == .manufacturing
    case .scienceSC801, .scienceSC803, .scienceSC805: kind == .copying
    case .researchRR601, .researchRR603, .researchRR605: kind == .timeResearch
    case .metallurgyMY701, .metallurgyMY703, .metallurgyMY705: kind == .materialResearch
    }
  }
}

/// The time factors of the character chosen for production. All bonuses multiply,
/// as the SDE effects do; `active` skill levels count.
public struct IndustryJobTimeProfile: Equatable, Sendable {
  static let industry: Int64 = 3_380
  static let advancedIndustry: Int64 = 3_388
  static let scienceSkill: Int64 = 3_402
  static let research: Int64 = 3_403
  static let metallurgy: Int64 = 3_409
  /// Science skills a blueprint requires shorten its manufacturing per level
  /// (`manufactureTimePerLevel` in the SDE).
  static let manufacturingScienceBonusPercent: [Int64: Double] = [
    3_395: 1, 3_396: 1, 3_397: 1, 3_398: 1, 3_400: 1, 11_433: 1, 11_441: 1, 11_442: 1,
    11_443: 1, 11_444: 1, 11_445: 1, 11_446: 1, 11_447: 1, 11_448: 1, 11_449: 1,
    11_450: 1, 11_451: 1, 11_452: 1, 11_453: 1, 11_454: 1, 11_455: 1, 11_529: 1,
    52_307: 1, 77_725: 1, 81_050: 1, 81_896: 2,
  ]

  public let characterID: Int64
  public let characterName: String
  /// `false` when the character's skills are unavailable; only implants count then.
  public let hasSkills: Bool
  public internal(set) var implants: [IndustryTimeImplant]
  private let skillLevels: [Int64: Int]

  public init(
    characterID: Int64,
    characterName: String,
    snapshot: CharacterCapabilitySnapshot?,
    implants: [IndustryTimeImplant]
  ) {
    self.characterID = characterID
    self.characterName = characterName
    self.implants = implants
    let skills =
      snapshot.flatMap { snapshot -> [TrainedSkill]? in
        guard snapshot.skills.state != .forbidden, snapshot.skills.state != .unavailable
        else { return nil }
        return snapshot.skills.value
      }
    hasSkills = skills != nil
    skillLevels = Dictionary(
      (skills ?? []).map { ($0.skillID, min(5, max(0, $0.activeLevel))) },
      uniquingKeysWith: { current, _ in current }
    )
  }

  private func bonus(_ skill: Int64, percentPerLevel: Double) -> Double {
    max(0, 1 - percentPerLevel * Double(skillLevels[skill] ?? 0) / 100)
  }

  /// The factor for a job of this kind. `requiredSkillTypeIDs` are the skills of
  /// the blueprint activity.
  public func multiplier(
    for kind: BlueprintActivityDefinition.Kind,
    requiredSkillTypeIDs: [Int64] = []
  ) -> Double {
    let skills: Double
    let advancedIndustry = bonus(Self.advancedIndustry, percentPerLevel: 3)
    switch kind {
    case .manufacturing:
      skills = Set(requiredSkillTypeIDs).reduce(
        bonus(Self.industry, percentPerLevel: 4) * advancedIndustry
      ) { factor, skill in
        Self.manufacturingScienceBonusPercent[skill].map {
          factor * bonus(skill, percentPerLevel: $0)
        } ?? factor
      }
    case .reaction:
      skills = bonus(IndustrySkillSlotLimits.reactions, percentPerLevel: 4)
    case .copying:
      skills = bonus(Self.scienceSkill, percentPerLevel: 5) * advancedIndustry
    case .timeResearch:
      skills = bonus(Self.research, percentPerLevel: 5) * advancedIndustry
    case .materialResearch:
      skills = bonus(Self.metallurgy, percentPerLevel: 5) * advancedIndustry
    case .invention:
      skills = advancedIndustry
    }
    return implants.filter { $0.applies(to: kind) }.reduce(skills) {
      $0 * max(0, 1 - $1.timeBonusPercent / 100)
    }
  }
}

/// Which character runs which job: the end product's character, if the crew of
/// the job's location includes that character, otherwise the crew's first by
/// name. The implants are those planned for that character at that location.
public struct IndustryJobCharacterAssignment: Sendable {
  public let productCharacterIDs: [Int64: Int64]
  private let profiles: [Int64: IndustryJobTimeProfile]
  private let crews: [UUID: [IndustrySlotPool: IndustryLocationCrew]]
  private let characterIDsByName: [Int64]

  public init(
    productCharacterIDs: [Int64: Int64],
    characters: [CharacterIdentity],
    capabilities: [CharacterCapabilitySnapshot],
    structures: [ConfiguredIndustryStructure]
  ) {
    self.productCharacterIDs = productCharacterIDs
    profiles = Dictionary(
      characters.map { character in
        (
          character.id,
          IndustryJobTimeProfile(
            characterID: character.id,
            characterName: character.name,
            snapshot: capabilities.first { $0.character.id == character.id },
            implants: []
          )
        )
      },
      uniquingKeysWith: { current, _ in current }
    )
    crews = Dictionary(
      structures.compactMap { structure in structure.jobCrews.map { (structure.id, $0) } },
      uniquingKeysWith: { current, _ in current }
    )
    characterIDsByName = characters.sorted {
      $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }.map(\.id)
  }

  public func profile(
    ownerProductTypeID: Int64?,
    pool: IndustrySlotPool,
    structureID: UUID?
  ) -> IndustryJobTimeProfile? {
    let crew = structureID.flatMap { crews[$0]?[pool] } ?? IndustryLocationCrew()
    let chosen = ownerProductTypeID.flatMap { productCharacterIDs[$0] }
    let characterID: Int64?
    if crew.characterIDs.isEmpty || chosen.map(crew.characterIDs.contains) == true {
      characterID = chosen
    } else {
      characterID = characterIDsByName.first(where: crew.characterIDs.contains)
    }
    guard let characterID, var profile = profiles[characterID] else { return nil }
    profile.implants = crew.timeImplants(for: characterID)
    return profile
  }
}

extension IndustryJobTimeProfile {
  /// The character shown as chosen: the saved choice while it exists, otherwise
  /// the first character enabled for industry, otherwise the first character.
  public static func effectiveCharacterID(
    saved: Int64?,
    characterIDs: [Int64],
    scheduling: ProductionSchedulingConfiguration
  ) -> Int64? {
    if let saved, characterIDs.contains(saved) { return saved }
    return characterIDs.first { scheduling.assignment(for: $0)?.isEnabled == true }
      ?? characterIDs.first
  }
}

/// Slot maximums derived from trained skills (active level):
/// manufacturing 1 + Mass Production + Advanced Mass Production,
/// reactions 1 + Mass Reactions + Advanced Mass Reactions (0 without the
/// Reactions skill), science 1 + Laboratory Operation + Advanced Laboratory
/// Operation. `nil` means the skills are unavailable.
public struct IndustrySkillSlotLimits: Equatable, Sendable {
  public static let massProduction: Int64 = 3_387
  public static let advancedMassProduction: Int64 = 24_625
  public static let reactions: Int64 = 45_746
  public static let massReactions: Int64 = 45_748
  public static let advancedMassReactions: Int64 = 45_749
  public static let laboratoryOperation: Int64 = 3_406
  public static let advancedLaboratoryOperation: Int64 = 24_624

  public let manufacturing: Int?
  public let reaction: Int?
  public let science: Int?

  public init(snapshot: CharacterCapabilitySnapshot?) {
    guard let snapshot,
      snapshot.skills.state != .forbidden,
      snapshot.skills.state != .unavailable,
      snapshot.skills.value != nil
    else {
      manufacturing = nil
      reaction = nil
      science = nil
      return
    }
    func level(_ typeID: Int64) -> Int {
      min(5, max(0, snapshot.skillLevel(typeID) ?? 0))
    }
    manufacturing =
      1 + level(Self.massProduction) + level(Self.advancedMassProduction)
    reaction =
      level(Self.reactions) == 0
      ? 0
      : 1 + level(Self.massReactions) + level(Self.advancedMassReactions)
    science =
      1 + level(Self.laboratoryOperation)
      + level(Self.advancedLaboratoryOperation)
  }

  public func slots(for pool: IndustrySlotPool) -> Int? {
    switch pool {
    case .manufacturing: manufacturing
    case .reaction: reaction
    case .science: science
    }
  }
}

public struct IndustrySlotGroup: Equatable, Sendable {
  /// `nil` for the manual slot counts.
  public let characterID: Int64?
  public let pool: IndustrySlotPool
  public let count: Int
  public let activities: Set<IndustrySlotActivity>

  public init(
    characterID: Int64?,
    pool: IndustrySlotPool,
    count: Int,
    activities: Set<IndustrySlotActivity>
  ) {
    self.characterID = characterID
    self.pool = pool
    self.count = max(0, count)
    self.activities = activities
  }

  /// `allowedCharacterIDs` is the crew of a job's location; `nil` allows everyone.
  public func serves(_ activity: IndustrySlotActivity, allowedCharacterIDs: Set<Int64>?) -> Bool {
    guard count > 0, activities.contains(activity) else { return false }
    guard let allowedCharacterIDs, let characterID else { return true }
    return allowedCharacterIDs.contains(characterID)
  }
}

public struct IndustrySlotResolution: Equatable, Sendable {
  public let source: IndustrySlotScheduleSummary.Source
  public let groups: [IndustrySlotGroup]
  public let enabledCharacterCount: Int
  public let warnings: [DomainWarning]

  public func slotCount(for pool: IndustrySlotPool) -> Int {
    groups.filter { $0.pool == pool }.reduce(0) { $0 + $1.count }
  }
}

public struct LogisticsConfiguration: Codable, Equatable, Sendable {
  public static let ruleVersion = "planner-hub-routes-2026-08-04"
  public static let legacySingleContractRuleVersion =
    "standard-haulage-2026-07-30"
  public static let collateralRate = 0.005
  public static let defaultMaximumContractVolumeM3 = 350_000.0
  public static let roundingIncrement = 1_000_000.0

  public var isEnabled: Bool
  public var includeInboundMaterials: Bool
  public var includeOutboundProducts: Bool
  public var productionLocationName: String
  public var marketLocationName: String
  public var homeTradeHub: ProcurementLocation
  public var iskPerCubicMeter: Double?
  public var maximumContractVolumeM3: Double
  public var jumpFreighter: JumpFreighterLogisticsConfiguration
  /// Transport method per directed hub leg; used by the Trade view.
  public var hubTransport: HubTransportConfiguration
  /// Routes from comparison markets to the Home Hub; used by the Planner.
  public var marketRoutes: [MarketTransportSetting]? = nil
  /// Published Jump Freighter service routes (owner request 28.11.2026). A
  /// leg or market set to Jump Freighter service uses the cheapest matching
  /// active route; its own prices remain the fallback without a match.
  public var serviceRoutes: [JumpFreighterServiceRoute] = []
  /// Default for all areas: pay every contract on its own (minimum price,
  /// courier rounding) or only the proportional share of bundled freight.
  /// The Planner may override it per plan.
  public var contractChargeMode: LogisticsContractChargeMode = .singleContract
  /// Hub and market solar systems, filled by
  /// `ProductionBasis.resolvedLogistics` for pricing and frozen with
  /// opportunity scans. Never edited and never stored in the Production
  /// Basis itself; `nil` matches no service route.
  public var resolvedHubSystems: LogisticsHubSystems? = nil
  /// Lowsec jump points of high-security markets for the own Jump Freighter
  /// (owner decision 29.11.2026).
  public var jumpPoints: [LogisticsJumpPoint] = []
  /// Own Jump Freighter routes resolved with DOTLAN before a calculation and
  /// frozen with opportunity scans. Never edited and never stored in the
  /// Production Basis itself; `nil` means not resolved.
  public var resolvedSelfJumps: [LogisticsSelfJumpEntry]? = nil
  public var ruleVersion: String

  public init(
    isEnabled: Bool = false,
    includeInboundMaterials: Bool = true,
    includeOutboundProducts: Bool = false,
    productionLocationName: String = "UALX-3 - Mothership Bellicose",
    marketLocationName: String =
      "Jita IV - Moon 4 - Caldari Navy Assembly Plant",
    homeTradeHub: ProcurementLocation? = nil,
    iskPerCubicMeter: Double? = nil,
    maximumContractVolumeM3: Double =
      LogisticsConfiguration.defaultMaximumContractVolumeM3,
    jumpFreighter: JumpFreighterLogisticsConfiguration = .init(),
    hubTransport: HubTransportConfiguration = .init(),
    ruleVersion: String = LogisticsConfiguration.ruleVersion
  ) {
    self.isEnabled = isEnabled
    self.includeInboundMaterials = includeInboundMaterials
    self.includeOutboundProducts = includeOutboundProducts
    self.productionLocationName = productionLocationName
    self.marketLocationName = marketLocationName
    self.homeTradeHub =
      homeTradeHub ?? .legacy(name: productionLocationName)
    self.iskPerCubicMeter = iskPerCubicMeter
    self.maximumContractVolumeM3 = maximumContractVolumeM3
    self.jumpFreighter = jumpFreighter
    self.hubTransport = hubTransport
    self.ruleVersion = ruleVersion
  }

  public var effectiveISKPerCubicMeter: Double? {
    guard let iskPerCubicMeter, iskPerCubicMeter.isFinite,
      iskPerCubicMeter > 0
    else { return nil }
    return iskPerCubicMeter
  }

  public var effectiveMaximumContractVolumeM3: Double? {
    guard maximumContractVolumeM3.isFinite, maximumContractVolumeM3 > 0
    else { return nil }
    return maximumContractVolumeM3
  }

  public var effectiveRuleVersion: String {
    Self.ruleVersion
  }

  private enum CodingKeys: String, CodingKey {
    case isEnabled, includeInboundMaterials, includeOutboundProducts
    case productionLocationName, marketLocationName, homeTradeHub
    case iskPerCubicMeter, maximumContractVolumeM3, jumpFreighter, hubTransport
    case marketRoutes, serviceRoutes, contractChargeMode, resolvedHubSystems
    case jumpPoints, resolvedSelfJumps
    case ruleVersion
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
    includeInboundMaterials =
      try container.decodeIfPresent(Bool.self, forKey: .includeInboundMaterials) ?? true
    includeOutboundProducts =
      try container.decodeIfPresent(Bool.self, forKey: .includeOutboundProducts) ?? false
    productionLocationName =
      try container.decodeIfPresent(String.self, forKey: .productionLocationName) ?? "UALX"
    marketLocationName =
      try container.decodeIfPresent(String.self, forKey: .marketLocationName)
      ?? ProcurementLocation.jita.name
    homeTradeHub =
      try container.decodeIfPresent(ProcurementLocation.self, forKey: .homeTradeHub)
      ?? .legacy(name: productionLocationName)
    iskPerCubicMeter = try container.decodeIfPresent(Double.self, forKey: .iskPerCubicMeter)
    maximumContractVolumeM3 =
      try container.decodeIfPresent(Double.self, forKey: .maximumContractVolumeM3)
      ?? Self.defaultMaximumContractVolumeM3
    jumpFreighter =
      try container.decodeIfPresent(
        JumpFreighterLogisticsConfiguration.self,
        forKey: .jumpFreighter
      ) ?? .init()
    hubTransport =
      try container.decodeIfPresent(
        HubTransportConfiguration.self,
        forKey: .hubTransport
      ) ?? .init()
    marketRoutes = try container.decodeIfPresent(
      [MarketTransportSetting].self,
      forKey: .marketRoutes
    )
    serviceRoutes =
      try container.decodeIfPresent(
        [JumpFreighterServiceRoute].self,
        forKey: .serviceRoutes
      ) ?? []
    contractChargeMode =
      try container.decodeIfPresent(
        LogisticsContractChargeMode.self,
        forKey: .contractChargeMode
      ) ?? .singleContract
    resolvedHubSystems = try container.decodeIfPresent(
      LogisticsHubSystems.self,
      forKey: .resolvedHubSystems
    )
    jumpPoints =
      try container.decodeIfPresent([LogisticsJumpPoint].self, forKey: .jumpPoints) ?? []
    resolvedSelfJumps = try container.decodeIfPresent(
      [LogisticsSelfJumpEntry].self,
      forKey: .resolvedSelfJumps
    )
    ruleVersion =
      try container.decodeIfPresent(String.self, forKey: .ruleVersion) ?? Self.ruleVersion
  }
}

public struct TradingLocationConfiguration: Identifiable, Codable, Equatable,
  Sendable
{
  public let id: UUID
  public var location: ProcurementLocation
  public var marketTaxes: MarketTaxConfiguration
  /// Manually confirmed, combined non-refundable public-contract fee rate.
  /// A refundable contract deposit is deliberately not a cost.
  public var publicContractFeeRate: Double?
  /// Latest complete fee outcome observed through the selected trader's ESI
  /// contract and wallet history at this exact location. It remains evidence
  /// until the owner explicitly confirms its rate for planning.
  public var observedPublicContractFee: PublicContractFeeEvidence?
  /// Owner statement that this location is the only market of its region
  /// (owner decision 2026-10-24). The Trade area then uses the regional ESI
  /// market history as this hub's traded volume, visibly marked.
  public var isOnlyMarketInRegion: Bool

  public init(
    id: UUID = UUID(),
    location: ProcurementLocation,
    traderCharacterID: Int64? = nil,
    marketTaxes: MarketTaxConfiguration? = nil,
    publicContractFeeRate: Double? = nil,
    observedPublicContractFee: PublicContractFeeEvidence? = nil,
    isOnlyMarketInRegion: Bool = false
  ) {
    self.id = id
    self.location = location
    self.isOnlyMarketInRegion = isOnlyMarketInRegion
    self.marketTaxes =
      marketTaxes
      ?? MarketTaxConfiguration(traderCharacterID: traderCharacterID)
    self.publicContractFeeRate = Self.validPublicContractFeeRate(
      publicContractFeeRate
    )
    self.observedPublicContractFee = Self.validObservedPublicContractFee(
      observedPublicContractFee,
      traderCharacterID: self.marketTaxes.traderCharacterID,
      locationID: location.locationID
    )
  }

  public var traderCharacterID: Int64? {
    get { marketTaxes.traderCharacterID }
    set {
      marketTaxes.selectTrader(characterID: newValue, capability: nil)
    }
  }

  private enum CodingKeys: String, CodingKey {
    case id
    case location
    case traderCharacterID
    case marketTaxes
    case publicContractFeeRate
    case observedPublicContractFee
    case isOnlyMarketInRegion
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
    isOnlyMarketInRegion =
      try container.decodeIfPresent(Bool.self, forKey: .isOnlyMarketInRegion)
      ?? false
    location = try container.decode(
      ProcurementLocation.self,
      forKey: .location
    )
    if let decodedTaxes = try container.decodeIfPresent(
      MarketTaxConfiguration.self,
      forKey: .marketTaxes
    ) {
      marketTaxes = decodedTaxes
    } else {
      marketTaxes = MarketTaxConfiguration(
        traderCharacterID: try container.decodeIfPresent(
          Int64.self,
          forKey: .traderCharacterID
        )
      )
    }
    publicContractFeeRate = Self.validPublicContractFeeRate(
      try container.decodeIfPresent(
        Double.self,
        forKey: .publicContractFeeRate
      )
    )
    observedPublicContractFee = Self.validObservedPublicContractFee(
      try container.decodeIfPresent(
        PublicContractFeeEvidence.self,
        forKey: .observedPublicContractFee
      ),
      traderCharacterID: marketTaxes.traderCharacterID,
      locationID: location.locationID
    )
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(location, forKey: .location)
    try container.encode(marketTaxes, forKey: .marketTaxes)
    try container.encodeIfPresent(
      publicContractFeeRate,
      forKey: .publicContractFeeRate
    )
    try container.encodeIfPresent(
      observedPublicContractFee,
      forKey: .observedPublicContractFee
    )
    // Written only when set, so existing stored configurations keep their
    // exact encoding.
    if isOnlyMarketInRegion {
      try container.encode(true, forKey: .isOnlyMarketInRegion)
    }
  }

  private static func validPublicContractFeeRate(_ rate: Double?) -> Double? {
    guard let rate, rate.isFinite, rate >= 0, rate < 1 else { return nil }
    return rate
  }

  private static func validObservedPublicContractFee(
    _ evidence: PublicContractFeeEvidence?,
    traderCharacterID: Int64?,
    locationID: Int64?
  ) -> PublicContractFeeEvidence? {
    guard let evidence,
      evidence.characterID == traderCharacterID,
      evidence.locationID == locationID,
      evidence.effectiveRate != nil
    else { return nil }
    return evidence
  }
}

extension ProcurementLocation {
  public static func playerStructure(
    _ structure: ConfiguredIndustryStructure
  ) -> ProcurementLocation? {
    guard structure.structureID != nil || structure.eveStructureName != nil else {
      return nil
    }
    return ProcurementLocation(
      id: structure.structureID.map { "structure:\($0)" }
        ?? "structure:\(structure.id.uuidString)",
      name: structure.displayName,
      locationID: structure.structureID,
      kind: .playerStructure,
      solarSystemID: structure.solarSystemID
    )
  }
}

public enum ProductionBlacklistPreset: String, Codable, CaseIterable,
  Identifiable, Sendable
{
  case fuelBlocks
  case tools
  case techOneHulls
  case capitalComponents
  case advancedComponents
  case advancedCapitalComponents
  case hybridComponents
  case intermediateCompositeReactions
  case compositeReactions
  case hybridReactions
  case biochemicalReactions
  case gasPhaseReactions

  public var id: Self { self }

  public var displayName: String {
    switch self {
    case .fuelBlocks: "Fuel Blocks"
    case .tools: "Tools (R.A.M.)"
    case .techOneHulls: "Tech 1 Hulls"
    case .capitalComponents: "Capital Components"
    case .advancedComponents: "Advanced Components"
    case .advancedCapitalComponents: "Advanced Capital Components"
    case .hybridComponents: "Hybrid Components"
    case .intermediateCompositeReactions:
      "Intermediate Composite Reactions"
    case .compositeReactions: "Composite Reactions"
    case .hybridReactions: "Hybrid Reactions"
    case .biochemicalReactions: "Biochemical Reactions"
    case .gasPhaseReactions: "Gas-Phase Reactions"
    }
  }
}

public struct ProductionBlacklistConfiguration: Codable, Equatable, Sendable {
  public var presets: Set<ProductionBlacklistPreset>
  public var typeNames: [String]

  public init(
    presets: Set<ProductionBlacklistPreset> = [],
    typeNames: [String] = []
  ) {
    self.presets = presets
    self.typeNames = typeNames
  }

  public func blocks(
    typeName: String,
    classification: IndustryItemClassification?
  ) -> Bool {
    if typeNames.contains(where: {
      $0.caseInsensitiveCompare(typeName) == .orderedSame
    }) {
      return true
    }
    let name = typeName.lowercased()
    let group = classification?.groupName.lowercased() ?? ""
    let category = classification?.categoryName.lowercased() ?? ""
    for preset in presets {
      switch preset {
      case .fuelBlocks where group.contains("fuel block"):
        return true
      case .tools
      where group.contains("tool") || name.hasPrefix("r.a.m."):
        return true
      case .techOneHulls where category == "ship":
        return true
      case .capitalComponents
      where group.contains("capital construction component"):
        return true
      case .advancedComponents
      where group.contains("advanced component"):
        return true
      case .advancedCapitalComponents
      where group.contains("advanced capital"):
        return true
      case .hybridComponents where group.contains("hybrid component"):
        return true
      case .intermediateCompositeReactions
      where group.contains("intermediate") && group.contains("reaction"):
        return true
      case .compositeReactions where group.contains("composite reaction"):
        return true
      case .hybridReactions where group.contains("hybrid reaction"):
        return true
      case .biochemicalReactions where group.contains("biochemical reaction"):
        return true
      case .gasPhaseReactions where group.contains("gas") && group.contains("reaction"):
        return true
      default:
        continue
      }
    }
    return false
  }
}

public struct InventionConfiguration: Codable, Equatable, Sendable {
  public var jobCostReductionRate: Double
  public var encryptionSkillLevel: Int?
  public var scienceSkillOneLevel: Int?
  public var scienceSkillTwoLevel: Int?

  public init(
    jobCostReductionRate: Double = 0,
    encryptionSkillLevel: Int? = nil,
    scienceSkillOneLevel: Int? = nil,
    scienceSkillTwoLevel: Int? = nil
  ) {
    self.jobCostReductionRate = jobCostReductionRate
    self.encryptionSkillLevel = encryptionSkillLevel
    self.scienceSkillOneLevel = scienceSkillOneLevel
    self.scienceSkillTwoLevel = scienceSkillTwoLevel
  }
}

public struct ProductionFacilitySelection: Codable, Equatable, Sendable {
  public let category: ManufacturingCategory
  public let structureID: UUID
  public let structureName: String
  public let solarSystemID: Int64?
  public let solarSystemName: String?
  public let materialBonusPercent: Double
  public let timeBonusPercent: Double
  public let materialMultiplier: Double
  public let timeMultiplier: Double
  public let isManualAssignment: Bool
  public let needsReview: Bool
  public let explanation: String
}

public struct ReactionFacilitySelection: Codable, Equatable, Sendable {
  public let structureID: UUID
  public let structureName: String
  public let solarSystemID: Int64
  public let solarSystemName: String
  public let materialBonusPercent: Double
  public let timeBonusPercent: Double
  public let materialMultiplier: Double
  public let timeMultiplier: Double
  public let isManualAssignment: Bool
  public let needsReview: Bool
  public let explanation: String
}

public struct ScienceFacilitySelection: Codable, Equatable, Sendable {
  public let activity: IndustryActivitySystem
  public let structureID: UUID
  public let structureName: String
  public let solarSystemID: Int64
  public let solarSystemName: String
  public let jobCostBonusPercent: Double
  public let timeBonusPercent: Double
  public let jobCostMultiplier: Double
  public let timeMultiplier: Double
  public let isManualAssignment: Bool
  public let needsReview: Bool
  public let explanation: String
}

public struct ProductionWarehouseLocation: Identifiable, Codable, Equatable,
  Sendable
{
  public var id: Int64 { locationID }
  public let locationID: Int64
  public let structureName: String
  public let solarSystemID: Int64
  public let solarSystemName: String
  public let activities: Set<IndustryActivitySystem>

  public init(
    locationID: Int64,
    structureName: String,
    solarSystemID: Int64,
    solarSystemName: String,
    activities: Set<IndustryActivitySystem>
  ) {
    self.locationID = locationID
    self.structureName = structureName
    self.solarSystemID = solarSystemID
    self.solarSystemName = solarSystemName
    self.activities = activities
  }
}

public struct ProductionWarehouseScope: Codable, Equatable, Sendable {
  public let locations: [ProductionWarehouseLocation]
  public let unresolvedActivities: Set<IndustryActivitySystem>

  public init(
    locations: [ProductionWarehouseLocation],
    unresolvedActivities: Set<IndustryActivitySystem> = []
  ) {
    self.locations = locations
    self.unresolvedActivities = unresolvedActivities
  }

  public var locationIDs: Set<Int64> {
    Set(locations.map(\.locationID))
  }

  public var summaryName: String {
    switch locations.count {
    case 0: "Production locations unresolved"
    case 1: locations[0].structureName
    default: "\(locations.count) production locations"
    }
  }
}

public struct ProductionBasis: Identifiable, Codable, Equatable, Sendable {
  public let id: UUID
  public var name: String
  public var manufacturingSystems: [ActivitySystemConfiguration]
  public var reactionSystems: [ActivitySystemConfiguration]
  public var inventionSystems: [ActivitySystemConfiguration]
  public var copyingSystems: [ActivitySystemConfiguration]
  public var materialResearchSystems: [ActivitySystemConfiguration]
  public var timeResearchSystems: [ActivitySystemConfiguration]
  public var cloneState: CloneState
  public var marketTaxes: MarketTaxConfiguration
  public var marketProfitability: MarketProfitabilityConfiguration
  public var tradingLocations: [TradingLocationConfiguration]
  public var mainTradingLocationID: UUID?
  public var homeTradingLocationID: UUID?
  public var coalitionTradingLocationID: UUID?
  public var comparisonTradingLocationIDs: Set<UUID>
  public var logistics: LogisticsConfiguration
  public var compressedOreRefining: CompressedOreRefiningConfiguration
  public var scheduling: ProductionSchedulingConfiguration
  public var invention: InventionConfiguration
  public var blacklist: ProductionBlacklistConfiguration
  public var structures: [ConfiguredIndustryStructure]
  public var automaticStructureSelection: Bool
  public var manufacturingAssignments: [ManufacturingCategory: UUID]
  public var reactionStructureID: UUID?
  public var scienceAssignments: [IndustryActivitySystem: UUID]
  public var defaultIntermediateME: Int
  public var defaultIntermediateTE: Int
  public var ruleVersion: String

  public init(
    id: UUID = UUID(),
    name: String = "Production Basis",
    manufacturingSystems: [ActivitySystemConfiguration] = [
      .init(activity: .manufacturing)
    ],
    reactionSystem: ActivitySystemConfiguration = .init(
      activity: .reaction,
      solarSystemID: 0,
      solarSystemName: "Select reaction system"
    ),
    inventionSystem: ActivitySystemConfiguration = .init(
      activity: .invention,
      solarSystemID: 0,
      solarSystemName: "Select invention system"
    ),
    copyingSystem: ActivitySystemConfiguration = .init(
      activity: .copying,
      solarSystemID: 0,
      solarSystemName: "Select copying system"
    ),
    materialResearchSystem: ActivitySystemConfiguration = .init(
      activity: .materialResearch,
      solarSystemID: 0,
      solarSystemName: "Select material research system"
    ),
    timeResearchSystem: ActivitySystemConfiguration = .init(
      activity: .timeResearch,
      solarSystemID: 0,
      solarSystemName: "Select time research system"
    ),
    reactionSystems: [ActivitySystemConfiguration]? = nil,
    inventionSystems: [ActivitySystemConfiguration]? = nil,
    copyingSystems: [ActivitySystemConfiguration]? = nil,
    materialResearchSystems: [ActivitySystemConfiguration]? = nil,
    timeResearchSystems: [ActivitySystemConfiguration]? = nil,
    cloneState: CloneState = .unknown,
    marketTaxes: MarketTaxConfiguration = .init(),
    marketProfitability: MarketProfitabilityConfiguration = .init(),
    tradingLocations: [TradingLocationConfiguration] = [],
    mainTradingLocationID: UUID? = nil,
    homeTradingLocationID: UUID? = nil,
    coalitionTradingLocationID: UUID? = nil,
    comparisonTradingLocationIDs: Set<UUID> = [],
    logistics: LogisticsConfiguration = .init(),
    compressedOreRefining: CompressedOreRefiningConfiguration = .init(),
    scheduling: ProductionSchedulingConfiguration = .init(),
    invention: InventionConfiguration = .init(),
    blacklist: ProductionBlacklistConfiguration = .init(),
    structures: [ConfiguredIndustryStructure] = [],
    automaticStructureSelection: Bool = true,
    manufacturingAssignments: [ManufacturingCategory: UUID] = [:],
    reactionStructureID: UUID? = nil,
    scienceAssignments: [IndustryActivitySystem: UUID] = [:],
    defaultIntermediateME: Int = 10,
    defaultIntermediateTE: Int = 20,
    ruleVersion: String = IndustryRuleSet.current.version
  ) {
    let acceptedManufacturingSystems = Self.acceptedSystems(
      manufacturingSystems,
      activity: .manufacturing,
      placeholderName: "Select manufacturing system"
    )
    self.id = id
    self.name = name
    self.manufacturingSystems = acceptedManufacturingSystems
    self.reactionSystems = Self.acceptedSystems(
      reactionSystems ?? [reactionSystem],
      activity: .reaction,
      placeholderName: "Select reaction system"
    )
    self.inventionSystems = Self.acceptedSystems(
      inventionSystems ?? [inventionSystem],
      activity: .invention,
      placeholderName: "Select invention system"
    )
    self.copyingSystems = Self.acceptedSystems(
      copyingSystems ?? [copyingSystem],
      activity: .copying,
      placeholderName: "Select copying system"
    )
    self.materialResearchSystems = Self.acceptedSystems(
      materialResearchSystems ?? [materialResearchSystem],
      activity: .materialResearch,
      placeholderName: "Select material research system"
    )
    self.timeResearchSystems = Self.acceptedSystems(
      timeResearchSystems ?? [timeResearchSystem],
      activity: .timeResearch,
      placeholderName: "Select time research system"
    )
    self.cloneState = cloneState
    self.marketTaxes = marketTaxes
    self.marketProfitability = marketProfitability
    self.tradingLocations = tradingLocations
    self.mainTradingLocationID = mainTradingLocationID
    self.homeTradingLocationID = homeTradingLocationID
    self.coalitionTradingLocationID = coalitionTradingLocationID
    self.comparisonTradingLocationIDs = comparisonTradingLocationIDs
    self.logistics = logistics
    self.compressedOreRefining = compressedOreRefining
    self.scheduling = scheduling
    self.invention = invention
    self.blacklist = blacklist
    if structures.isEmpty {
      let system = acceptedManufacturingSystems[0]
      self.structures = [
        ConfiguredIndustryStructure(
          manufacturingSystemID: system.id,
          solarSystemID: system.solarSystemID,
          solarSystemName: system.solarSystemName
        )
      ]
    } else {
      self.structures = structures
    }
    self.automaticStructureSelection = automaticStructureSelection
    self.manufacturingAssignments = manufacturingAssignments
    self.reactionStructureID = reactionStructureID
    self.scienceAssignments = scienceAssignments
    self.defaultIntermediateME = defaultIntermediateME
    self.defaultIntermediateTE = defaultIntermediateTE
    self.ruleVersion = ruleVersion
    normalizeTradingLocations()
    synchronizeStructuresWithManufacturingSystems()
    refreshAutomaticFacilityAssignments()
  }

  public var defaultManufacturingSystem: ActivitySystemConfiguration? {
    manufacturingSystems.first
  }

  public var reactionSystem: ActivitySystemConfiguration {
    get {
      reactionSystems.first
        ?? ActivitySystemConfiguration(
          activity: .reaction,
          solarSystemID: 0,
          solarSystemName: "Select reaction system"
        )
    }
    set {
      let accepted = Self.acceptedSystem(newValue, for: .reaction)
      if reactionSystems.isEmpty {
        reactionSystems = [accepted]
      } else {
        reactionSystems[0] = accepted
      }
    }
  }

  public var inventionSystem: ActivitySystemConfiguration {
    get {
      inventionSystems.first
        ?? ActivitySystemConfiguration(
          activity: .invention,
          solarSystemID: 0,
          solarSystemName: "Select invention system"
        )
    }
    set {
      let accepted = Self.acceptedSystem(newValue, for: .invention)
      if inventionSystems.isEmpty {
        inventionSystems = [accepted]
      } else {
        inventionSystems[0] = accepted
      }
    }
  }

  public var copyingSystem: ActivitySystemConfiguration {
    get {
      copyingSystems.first
        ?? ActivitySystemConfiguration(
          activity: .copying,
          solarSystemID: 0,
          solarSystemName: "Select copying system"
        )
    }
    set {
      let accepted = Self.acceptedSystem(newValue, for: .copying)
      if copyingSystems.isEmpty {
        copyingSystems = [accepted]
      } else {
        copyingSystems[0] = accepted
      }
    }
  }

  public var materialResearchSystem: ActivitySystemConfiguration {
    get {
      materialResearchSystems.first
        ?? ActivitySystemConfiguration(
          activity: .materialResearch,
          solarSystemID: 0,
          solarSystemName: "Select material research system"
        )
    }
    set {
      let accepted = Self.acceptedSystem(
        newValue,
        for: .materialResearch
      )
      if materialResearchSystems.isEmpty {
        materialResearchSystems = [accepted]
      } else {
        materialResearchSystems[0] = accepted
      }
    }
  }

  public var timeResearchSystem: ActivitySystemConfiguration {
    get {
      timeResearchSystems.first
        ?? ActivitySystemConfiguration(
          activity: .timeResearch,
          solarSystemID: 0,
          solarSystemName: "Select time research system"
        )
    }
    set {
      let accepted = Self.acceptedSystem(newValue, for: .timeResearch)
      if timeResearchSystems.isEmpty {
        timeResearchSystems = [accepted]
      } else {
        timeResearchSystems[0] = accepted
      }
    }
  }

  private static func acceptedSystem(
    _ system: ActivitySystemConfiguration,
    for activity: IndustryActivitySystem
  ) -> ActivitySystemConfiguration {
    var accepted = system
    accepted.activity = activity
    return accepted
  }

  private static func acceptedSystems(
    _ systems: [ActivitySystemConfiguration],
    activity: IndustryActivitySystem,
    placeholderName: String
  ) -> [ActivitySystemConfiguration] {
    guard !systems.isEmpty else {
      return [
        ActivitySystemConfiguration(
          activity: activity,
          solarSystemID: 0,
          solarSystemName: placeholderName
        )
      ]
    }
    return systems.map { acceptedSystem($0, for: activity) }
  }

  public func systemConfigurations(
    for activity: IndustryActivitySystem
  ) -> [ActivitySystemConfiguration] {
    switch activity {
    case .manufacturing: manufacturingSystems
    case .reaction: reactionSystems
    case .invention: inventionSystems
    case .copying: copyingSystems
    case .materialResearch: materialResearchSystems
    case .timeResearch: timeResearchSystems
    }
  }

  public var configuredActivitySystems: [ActivitySystemConfiguration] {
    manufacturingSystems
      + reactionSystems
      + inventionSystems
      + copyingSystems
      + materialResearchSystems
      + timeResearchSystems
  }

  public var priceSourceTradingLocation: TradingLocationConfiguration? {
    mainTradingLocation
  }

  public var mainTradingLocation: TradingLocationConfiguration? {
    guard let mainTradingLocationID else { return nil }
    return tradingLocations.first { $0.id == mainTradingLocationID }
  }

  public var homeTradingLocation: TradingLocationConfiguration? {
    guard let homeTradingLocationID else { return nil }
    return tradingLocations.first { $0.id == homeTradingLocationID }
  }

  public var coalitionTradingLocation: TradingLocationConfiguration? {
    guard let coalitionTradingLocationID else { return nil }
    return tradingLocations.first { $0.id == coalitionTradingLocationID }
  }

  /// Comparison markets that are not at the place of a hub, by name.
  public var comparisonPurchaseLocations: [TradingLocationConfiguration] {
    let hubs = [mainTradingLocation, homeTradingLocation, coalitionTradingLocation]
      .compactMap { $0?.location }
    return tradingLocations.filter { market in
      comparisonTradingLocationIDs.contains(market.id)
        && !hubs.contains { $0.representsSameLocation(as: market.location) }
    }.sorted {
      $0.location.name.localizedCaseInsensitiveCompare($1.location.name) == .orderedAscending
    }
  }

  /// What the Planner may buy from: the hubs, then the comparison markets.
  public var plannerPurchaseLocations: [TradingLocationConfiguration] {
    var options: [TradingLocationConfiguration] = []
    for market in [mainTradingLocation, homeTradingLocation, coalitionTradingLocation]
      .compactMap({ $0 }) + comparisonPurchaseLocations
    where !options.contains(where: { $0.location.representsSameLocation(as: market.location) }) {
      options.append(market)
    }
    return options
  }

  /// Solar systems of the hubs and comparison markets for matching Jump
  /// Freighter service routes (owner decision 28.11.2026).
  public var logisticsHubSystems: LogisticsHubSystems {
    LogisticsHubSystems(
      main: mainTradingLocation?.location.solarSystemID,
      home: homeTradingLocation?.location.solarSystemID,
      coalition: coalitionTradingLocation?.location.solarSystemID,
      markets: Dictionary(
        comparisonPurchaseLocations.compactMap { market in
          market.location.solarSystemID.map { (market.id, $0) }
        },
        uniquingKeysWith: { first, _ in first }
      )
    )
  }

  /// The logistics settings ready for pricing: hub systems resolved and,
  /// for the Planner, the per-plan charge mode applied. Never store this
  /// value back into the Production Basis.
  public func resolvedLogistics(
    chargeMode: LogisticsContractChargeMode? = nil,
    selfJumps: [LogisticsSelfJumpEntry]? = nil
  ) -> LogisticsConfiguration {
    var configuration = logistics
    configuration.resolvedHubSystems = logisticsHubSystems
    if let chargeMode { configuration.contractChargeMode = chargeMode }
    if let selfJumps { configuration.resolvedSelfJumps = selfJumps }
    return configuration
  }

  /// The trading locations at both ends of `key`; `nil` when a hub is not
  /// configured or both ends are the same place (no transport).
  public func logisticsEndpoints(
    for key: LogisticsLegKey
  ) -> (origin: TradingLocationConfiguration, destination: TradingLocationConfiguration)? {
    func hub(_ role: OpportunityHubRole) -> TradingLocationConfiguration? {
      switch role {
      case .main: mainTradingLocation
      case .home: homeTradingLocation
      case .coalition: coalitionTradingLocation
      }
    }
    let origin: TradingLocationConfiguration?
    let destination: TradingLocationConfiguration?
    switch key {
    case .hub(let leg):
      origin = hub(leg.origin)
      destination = hub(leg.destination)
    case .market(let id):
      origin = comparisonPurchaseLocations.first { $0.id == id }
      destination = homeTradingLocation
    }
    guard let origin, let destination,
      !origin.location.representsSameLocation(as: destination.location)
    else { return nil }
    return (origin, destination)
  }

  /// Every route the logistics settings price: the hub legs the routing uses
  /// and every comparison market to the Home Hub (owner decision 29.11.2026).
  public var logisticsLegKeys: [LogisticsLegKey] {
    var legs: [HubTransportLeg] = [.mainToHome, .homeToMain, .homeToCoalition, .coalitionToHome]
    if logistics.hubTransport.mainToCoalitionRouting == .direct { legs.append(.mainToCoalition) }
    if logistics.hubTransport.coalitionToMainRouting == .direct { legs.append(.coalitionToMain) }
    return legs.map(LogisticsLegKey.hub) + comparisonPurchaseLocations.map { .market($0.id) }
  }

  /// Routes whose pricing needs the own Jump Freighter: "self jump only", or
  /// "automatic" without a matching service route.
  public func selfJumpRequirements() -> [LogisticsLegKey] {
    let resolved = resolvedLogistics()
    return logisticsLegKeys.filter { key in
      guard logisticsEndpoints(for: key) != nil else { return false }
      let mode: HubTransportMode
      let usesRush: Bool
      let originSystemID: Int64?
      let destinationSystemID: Int64?
      switch key {
      case .hub(let leg):
        let setting = resolved.transportSetting(for: leg)
        mode = setting.effectiveMode
        usesRush = setting.rushRequested
        originSystemID = resolved.resolvedHubSystems?.system(for: leg.origin)
        destinationSystemID = resolved.resolvedHubSystems?.system(for: leg.destination)
      case .market(let id):
        let setting = resolved.marketRoute(for: id)
        mode = setting.effectiveMode
        usesRush = setting.rushRequested
        originSystemID = resolved.resolvedHubSystems?.markets[id]
        destinationSystemID = resolved.resolvedHubSystems?.home
      }
      switch mode {
      case .serviceOnly: return false
      case .selfJumpOnly: return true
      case .automatic:
        return resolved.servicePricing(
          usesRush: usesRush,
          originSystemID: originSystemID,
          destinationSystemID: destinationSystemID
        ) == nil
      }
    }
  }

  /// One-time move to the layout of 29.11.2026 (idempotent): complete
  /// per-route fallback prices become service routes, and a fixed jump
  /// profile on a Main leg becomes the Main Hub's jump point. `systemNames`
  /// resolves solar-system names; a fallback whose systems cannot be named
  /// stays untouched. Returns whether anything changed.
  @discardableResult
  public mutating func migrateLogisticsLayout(systemNames: [Int64: String]) -> Bool {
    var changed = false
    func route(
      name: String,
      origin: TradingLocationConfiguration?,
      destination: TradingLocationConfiguration?,
      rate: JumpFreighterServiceRate
    ) -> JumpFreighterServiceRoute? {
      guard rate.isComplete,
        let originID = origin?.location.solarSystemID,
        let destinationID = destination?.location.solarSystemID,
        let originName = systemNames[originID],
        let destinationName = systemNames[destinationID]
      else { return nil }
      return JumpFreighterServiceRoute(
        provider: "Ersatzwert",
        name: name,
        pickupSystems: [
          JumpFreighterServiceRouteSystem(solarSystemID: originID, solarSystemName: originName)
        ],
        deliverySystems: [
          JumpFreighterServiceRouteSystem(
            solarSystemID: destinationID,
            solarSystemName: destinationName
          )
        ],
        iskPerCubicMeter: rate.effectiveISKPerCubicMeter,
        collateralRate: rate.effectiveCollateralRate,
        formula: .sumOfVolumeAndCollateral,
        maximumContractVolumeM3: rate.effectiveMaximumContractVolumeM3
          ?? LogisticsConfiguration.defaultMaximumContractVolumeM3
      )
    }
    for var setting in logistics.hubTransport.legSettings {
      let endpoints = logisticsEndpoints(for: .hub(setting.leg))
      if setting.service.isComplete,
        let converted = route(
          name: "\(setting.leg.migrationName) (übernommen)",
          origin: endpoints?.origin,
          destination: endpoints?.destination,
          rate: setting.service
        )
      {
        logistics.serviceRoutes.append(converted)
        setting.service = JumpFreighterServiceRate()
        changed = true
      }
      if setting.leg.touchesMain, let profileID = setting.jumpRouteProfileID,
        let main = mainTradingLocation, logistics.jumpPoint(for: main.id) == nil,
        let profile = logistics.jumpFreighter.routeProfiles.first(where: { $0.id == profileID }),
        let waypoint = setting.leg.origin == .main
          ? profile.waypoints.first : profile.waypoints.last,
        waypoint.solarSystemID > 0
      {
        logistics.setJumpPoint(
          LogisticsJumpPoint(
            tradingLocationID: main.id,
            solarSystemID: waypoint.solarSystemID,
            solarSystemName: waypoint.solarSystemName
          ),
          for: main.id
        )
        changed = true
      }
      if setting.mode == nil {
        setting.setMode(setting.effectiveMode)
        changed = true
      }
      logistics.hubTransport.set(setting)
    }
    for var market in logistics.marketRoutes ?? [] {
      let endpoints = logisticsEndpoints(for: .market(market.marketID))
      if market.service.isComplete,
        let converted = route(
          name: "\(endpoints?.origin.location.name ?? "Market") → Home (übernommen)",
          origin: endpoints?.origin,
          destination: endpoints?.destination,
          rate: market.service
        )
      {
        logistics.serviceRoutes.append(converted)
        market.service = JumpFreighterServiceRate()
        changed = true
      }
      if market.mode == nil {
        market.setMode(market.effectiveMode)
        changed = true
      }
      logistics.setMarketRoute(market)
    }
    return changed
  }

  /// Solar systems a layout migration needs names for.
  public var logisticsMigrationSystemIDs: Set<Int64> {
    Set(tradingLocations.compactMap(\.location.solarSystemID))
  }

  public var marketHubSnapshots: [MarketHubConfigurationSnapshot] {
    var selectedIDs = comparisonTradingLocationIDs
    selectedIDs.formUnion(
      [
        mainTradingLocationID,
        homeTradingLocationID,
        coalitionTradingLocationID,
      ].compactMap { $0 }
    )
    return tradingLocations.filter { selectedIDs.contains($0.id) }.map {
      configuration in
      var roles = Set<MarketHubRole>()
      if configuration.id == mainTradingLocationID { roles.insert(.main) }
      if configuration.id == homeTradingLocationID { roles.insert(.home) }
      if configuration.id == coalitionTradingLocationID {
        roles.insert(.coalition)
      }
      if roles.isEmpty,
        comparisonTradingLocationIDs.contains(configuration.id)
      {
        roles.insert(.comparison)
      }
      return MarketHubConfigurationSnapshot(
        id: configuration.id,
        location: configuration.location,
        roles: roles
      )
    }
    .sorted { lhs, rhs in
      func priority(_ roles: Set<MarketHubRole>) -> Int {
        if roles.contains(.main) { return 0 }
        if roles.contains(.home) { return 1 }
        if roles.contains(.coalition) { return 2 }
        if roles.contains(.comparison) { return 3 }
        return 4
      }
      let left = priority(lhs.roles)
      let right = priority(rhs.roles)
      return left == right
        ? lhs.location.name.localizedCaseInsensitiveCompare(rhs.location.name)
          == .orderedAscending
        : left < right
    }
  }

  public var mainAndHomeAreIdentical: Bool {
    guard let main = mainTradingLocation?.location,
      let home = homeTradingLocation?.location
    else {
      return false
    }
    return main.representsSameLocation(as: home)
  }

  public var mainTradeHub: MarketTradeHub {
    guard let stationID = mainTradingLocation?.location.locationID,
      let hub = MarketTradeHub.matching(stationID: stationID)
    else {
      return .jita
    }
    return hub
  }

  public var configuredProcurementLocations: [ProcurementLocation] {
    tradingLocations.map(\.location)
  }

  private static func isResolvedMarketLocation(
    _ location: ProcurementLocation
  ) -> Bool {
    switch location.kind {
    case .npcTradeHub:
      location.locationID != nil
        && location.solarSystemID != nil
        && location.regionID != nil
    case .playerStructure:
      location.locationID != nil && location.solarSystemID != nil
    case .legacy:
      false
    }
  }

  /// Solar systems of stored locations (Trading Locations and the legacy
  /// logistics hub) whose region is still unknown.
  public var solarSystemIDsWithoutRegion: Set<Int64> {
    let locations = tradingLocations.map(\.location) + [logistics.homeTradeHub]
    return Set(
      locations.compactMap { location in
        location.regionID == nil ? location.solarSystemID : nil
      }.filter { $0 > 0 }
    )
  }

  /// Fills unknown regions of stored locations from `regionsBySolarSystemID`;
  /// a known region is never replaced. Returns whether anything changed.
  @discardableResult
  public mutating func applyLocationRegions(
    _ regionsBySolarSystemID: [Int64: Int64]
  ) -> Bool {
    func region(of location: ProcurementLocation) -> Int64? {
      location.solarSystemID.flatMap { regionsBySolarSystemID[$0] }
    }
    var changed = false
    for index in tradingLocations.indices {
      let location = tradingLocations[index].location
      let updated = location.withRegionID(region(of: location))
      if updated != location {
        tradingLocations[index].location = updated
        changed = true
      }
    }
    let legacy = logistics.homeTradeHub.withRegionID(
      region(of: logistics.homeTradeHub)
    )
    if legacy != logistics.homeTradeHub {
      logistics.homeTradeHub = legacy
      changed = true
    }
    return changed
  }

  public mutating func setOnlyMarketInRegion(
    _ isOnlyMarket: Bool,
    forTradingLocationID id: UUID
  ) {
    guard let index = tradingLocations.firstIndex(where: { $0.id == id })
    else { return }
    tradingLocations[index].isOnlyMarketInRegion = isOnlyMarket
  }

  public mutating func normalizeTradingLocations() {
    var seenLocationIDs = Set<String>()
    tradingLocations = tradingLocations.filter {
      seenLocationIDs.insert($0.location.id).inserted
    }
    for index in tradingLocations.indices {
      let current = tradingLocations[index].location
      guard
        let known = ProcurementLocation.standardTradeHubs.first(where: {
          $0.locationID == current.locationID
        })
      else { continue }
      tradingLocations[index].location = ProcurementLocation(
        id: current.id,
        name: current.name,
        locationID: current.locationID,
        kind: current.kind,
        solarSystemID: current.solarSystemID ?? known.solarSystemID,
        regionID: current.regionID ?? known.regionID,
        ownerCorporationID:
          current.ownerCorporationID ?? known.ownerCorporationID,
        ownerFactionID: current.ownerFactionID ?? known.ownerFactionID
      )
    }

    let legacyMainLocation =
      ProcurementLocation.standardTradeHubs.first {
        $0.locationID == logistics.homeTradeHub.locationID
      } ?? .jita
    if !tradingLocations.contains(where: {
      $0.location.id == legacyMainLocation.id
    }) {
      tradingLocations.insert(
        TradingLocationConfiguration(
          location: legacyMainLocation,
          marketTaxes: marketTaxes
        ),
        at: 0
      )
    }

    let mainIsValid =
      mainTradingLocationID.map { mainID in
        tradingLocations.contains {
          $0.id == mainID
            && $0.location.kind == .npcTradeHub
            && $0.location.locationID != nil
            && $0.location.solarSystemID != nil
            && $0.location.regionID != nil
        }
      } ?? false
    if !mainIsValid {
      mainTradingLocationID =
        tradingLocations.first {
          $0.location.id == legacyMainLocation.id
        }?.id
        ?? tradingLocations.first {
          $0.location.id == ProcurementLocation.jita.id
        }?.id
    }

    if let mainIndex = tradingLocations.firstIndex(where: {
      $0.id == mainTradingLocationID
    }) {
      let configuredTaxes = tradingLocations[mainIndex].marketTaxes
      if configuredTaxes.calculation == nil,
        marketTaxes.calculation != nil,
        configuredTaxes.traderCharacterID == marketTaxes.traderCharacterID
      {
        tradingLocations[mainIndex].marketTaxes = marketTaxes
      } else if configuredTaxes.traderCharacterID == nil,
        marketTaxes.traderCharacterID != nil
      {
        tradingLocations[mainIndex].marketTaxes = marketTaxes
      } else {
        marketTaxes = tradingLocations[mainIndex].marketTaxes
      }
      logistics.homeTradeHub = tradingLocations[mainIndex].location
    }

    if let homeTradingLocationID,
      !tradingLocations.contains(where: { $0.id == homeTradingLocationID })
    {
      self.homeTradingLocationID = nil
    }
    if let coalitionTradingLocationID,
      !tradingLocations.contains(where: {
        $0.id == coalitionTradingLocationID
          && $0.location.kind == .playerStructure
          && $0.location.locationID != nil
      })
    {
      self.coalitionTradingLocationID = nil
    }
    let resolvedMarketIDs = Set(
      tradingLocations.filter {
        Self.isResolvedMarketLocation($0.location)
      }.map(\.id)
    )
    comparisonTradingLocationIDs.formIntersection(resolvedMarketIDs)
    if let homeTradingLocation {
      logistics.productionLocationName = homeTradingLocation.location.name
    }
  }

  @discardableResult
  public mutating func addTradingLocation(
    _ location: ProcurementLocation,
    includeAsComparison: Bool = true
  ) -> Bool {
    guard
      !tradingLocations.contains(where: {
        $0.location.id == location.id
      })
    else { return false }
    if location.kind == .playerStructure,
      let legacyIndex = tradingLocations.firstIndex(where: {
        $0.location.kind == .legacy
          && $0.location.name.localizedCaseInsensitiveCompare(location.name)
            == .orderedSame
      })
    {
      if tradingLocations[legacyIndex].location.locationID != location.locationID {
        tradingLocations[legacyIndex].publicContractFeeRate = nil
        tradingLocations[legacyIndex].observedPublicContractFee = nil
      }
      tradingLocations[legacyIndex].location = location
      if includeAsComparison,
        Self.isResolvedMarketLocation(location)
      {
        comparisonTradingLocationIDs.insert(tradingLocations[legacyIndex].id)
      }
      normalizeTradingLocations()
      return true
    }
    let configuration = TradingLocationConfiguration(location: location)
    tradingLocations.append(configuration)
    if includeAsComparison,
      Self.isResolvedMarketLocation(location)
    {
      comparisonTradingLocationIDs.insert(configuration.id)
    }
    normalizeTradingLocations()
    return true
  }

  @discardableResult
  public mutating func replaceTradingLocation(
    id configurationID: UUID,
    with location: ProcurementLocation
  ) -> Bool {
    guard tradingLocations.contains(where: { $0.id == configurationID })
    else { return false }

    if let duplicate = tradingLocations.first(where: {
      $0.id != configurationID && $0.location.id == location.id
    }) {
      if mainTradingLocationID == duplicate.id {
        mainTradingLocationID = configurationID
      }
      if homeTradingLocationID == duplicate.id {
        homeTradingLocationID = configurationID
      }
      if coalitionTradingLocationID == duplicate.id {
        coalitionTradingLocationID = configurationID
      }
      if comparisonTradingLocationIDs.remove(duplicate.id) != nil {
        comparisonTradingLocationIDs.insert(configurationID)
      }
      tradingLocations.removeAll { $0.id == duplicate.id }
    }

    guard
      let index = tradingLocations.firstIndex(where: {
        $0.id == configurationID
      })
    else { return false }
    if tradingLocations[index].location.locationID != location.locationID {
      tradingLocations[index].publicContractFeeRate = nil
      tradingLocations[index].observedPublicContractFee = nil
    }
    tradingLocations[index].location = location
    normalizeTradingLocations()
    return true
  }

  @discardableResult
  public mutating func removeTradingLocation(id: UUID) -> Bool {
    guard tradingLocations.contains(where: { $0.id == id }),
      id != mainTradingLocationID,
      id != homeTradingLocationID,
      id != coalitionTradingLocationID
    else { return false }
    tradingLocations.removeAll { $0.id == id }
    comparisonTradingLocationIDs.remove(id)
    normalizeTradingLocations()
    return true
  }

  public mutating func setMainTradingLocation(id: UUID) {
    guard let location = tradingLocations.first(where: { $0.id == id }),
      location.location.kind == .npcTradeHub,
      location.location.locationID != nil,
      location.location.solarSystemID != nil,
      location.location.regionID != nil
    else { return }
    mainTradingLocationID = id
    normalizeTradingLocations()
  }

  public mutating func setMainTradeHub(_ hub: MarketTradeHub) {
    let location = hub.procurementLocation
    if let existing = tradingLocations.first(where: {
      $0.location.id == location.id
    }) {
      setMainTradingLocation(id: existing.id)
      return
    }
    tradingLocations.append(TradingLocationConfiguration(location: location))
    mainTradingLocationID = tradingLocations.last?.id
    normalizeTradingLocations()
  }

  public mutating func setHomeTradingLocation(id: UUID?) {
    guard let id else {
      homeTradingLocationID = nil
      return
    }
    guard tradingLocations.contains(where: { $0.id == id }) else { return }
    homeTradingLocationID = id
    normalizeTradingLocations()
  }

  public mutating func setCoalitionTradingLocation(id: UUID?) {
    guard let id else {
      coalitionTradingLocationID = nil
      return
    }
    guard
      tradingLocations.contains(where: {
        $0.id == id && $0.location.kind == .playerStructure
          && $0.location.locationID != nil
      })
    else { return }
    coalitionTradingLocationID = id
    normalizeTradingLocations()
  }

  public mutating func setComparisonTradingLocation(
    id: UUID,
    isSelected: Bool
  ) {
    guard isSelected else {
      comparisonTradingLocationIDs.remove(id)
      return
    }
    guard
      tradingLocations.contains(where: {
        $0.id == id && Self.isResolvedMarketLocation($0.location)
      })
    else { return }
    comparisonTradingLocationIDs.insert(id)
  }

  public mutating func selectTrader(
    characterID: Int64?,
    forTradingLocationID id: UUID,
    capability: CharacterCapabilitySnapshot? = nil
  ) {
    guard let index = tradingLocations.firstIndex(where: { $0.id == id })
    else { return }
    if tradingLocations[index].traderCharacterID != characterID {
      tradingLocations[index].publicContractFeeRate = nil
      tradingLocations[index].observedPublicContractFee = nil
    }
    tradingLocations[index].marketTaxes.selectTrader(
      characterID: characterID,
      capability: nil
    )
    if let capability, capability.character.id == characterID {
      tradingLocations[index].marketTaxes.apply(
        capability: capability,
        at: tradingLocations[index].location
      )
    }
    if id == mainTradingLocationID {
      marketTaxes = tradingLocations[index].marketTaxes
    }
  }

  public mutating func updateTradingLocation(
    id: UUID,
    location: ProcurementLocation
  ) {
    guard let index = tradingLocations.firstIndex(where: { $0.id == id })
    else { return }
    let previous = tradingLocations[index].location
    let acceptedLocation: ProcurementLocation
    if previous.locationID == location.locationID {
      acceptedLocation = ProcurementLocation(
        id: location.id,
        name: location.name,
        locationID: location.locationID,
        kind: location.kind,
        solarSystemID: location.solarSystemID ?? previous.solarSystemID,
        regionID: location.regionID ?? previous.regionID,
        ownerCorporationID:
          location.ownerCorporationID ?? previous.ownerCorporationID,
        ownerFactionID: location.ownerFactionID ?? previous.ownerFactionID
      )
    } else {
      acceptedLocation = location
    }
    tradingLocations[index].location = acceptedLocation
    if previous.locationID != acceptedLocation.locationID {
      tradingLocations[index].publicContractFeeRate = nil
      tradingLocations[index].observedPublicContractFee = nil
      tradingLocations[index].isOnlyMarketInRegion = false
    }
    if id == mainTradingLocationID {
      logistics.homeTradeHub = acceptedLocation
    }
  }

  public mutating func applyMarketFees(
    capability: CharacterCapabilitySnapshot,
    forTradingLocationID id: UUID
  ) {
    guard let index = tradingLocations.firstIndex(where: { $0.id == id }),
      tradingLocations[index].traderCharacterID == capability.character.id
    else { return }
    tradingLocations[index].marketTaxes.apply(
      capability: capability,
      at: tradingLocations[index].location
    )
    if id == mainTradingLocationID {
      marketTaxes = tradingLocations[index].marketTaxes
    }
  }

  public mutating func setManualBrokerFeeRate(
    _ rate: Double?,
    forTradingLocationID id: UUID,
    updatedAt: Date = .now
  ) {
    guard let index = tradingLocations.firstIndex(where: { $0.id == id })
    else { return }
    tradingLocations[index].marketTaxes.setManualBrokerFeeRate(
      rate,
      updatedAt: updatedAt
    )
    if id == mainTradingLocationID {
      marketTaxes = tradingLocations[index].marketTaxes
    }
  }

  public mutating func setPublicContractFeeRate(
    _ rate: Double?,
    forTradingLocationID id: UUID
  ) {
    guard let index = tradingLocations.firstIndex(where: { $0.id == id })
    else { return }
    guard let rate else {
      tradingLocations[index].publicContractFeeRate = nil
      return
    }
    tradingLocations[index].publicContractFeeRate =
      rate.isFinite && rate >= 0 && rate < 1 ? rate : nil
  }

  @discardableResult
  public mutating func setObservedPublicContractFee(
    _ evidence: PublicContractFeeEvidence?,
    forTradingLocationID id: UUID
  ) -> Bool {
    guard let index = tradingLocations.firstIndex(where: { $0.id == id })
    else { return false }
    guard let evidence else {
      tradingLocations[index].observedPublicContractFee = nil
      return true
    }
    guard
      tradingLocations[index].traderCharacterID == evidence.characterID,
      tradingLocations[index].location.locationID == evidence.locationID,
      evidence.effectiveRate != nil
    else { return false }
    tradingLocations[index].observedPublicContractFee = evidence
    return true
  }

  @discardableResult
  public mutating func confirmObservedPublicContractFee(
    forTradingLocationID id: UUID
  ) -> Bool {
    guard let index = tradingLocations.firstIndex(where: { $0.id == id }),
      let rate = tradingLocations[index].observedPublicContractFee?.effectiveRate
    else { return false }
    tradingLocations[index].publicContractFeeRate = rate
    return true
  }

  public mutating func refreshResolvableMarketFees(
    capabilities: [CharacterCapabilitySnapshot]
  ) {
    for configuration in tradingLocations {
      let needsCalculation =
        configuration.marketTaxes.calculation == nil
        || (configuration.location.kind == .npcTradeHub
          && configuration.marketTaxes.automaticBrokerFeeRate == nil)
      guard needsCalculation,
        let characterID = configuration.traderCharacterID,
        let capability = capabilities.first(where: {
          $0.character.id == characterID
        })
      else { continue }
      applyMarketFees(
        capability: capability,
        forTradingLocationID: configuration.id
      )
    }
  }

  public func areTraderSelectionsValid(
    connectedCharacterIDs: Set<Int64>
  ) -> Bool {
    tradingLocations.allSatisfy { configuration in
      guard let traderCharacterID = configuration.traderCharacterID else {
        return true
      }
      return connectedCharacterIDs.contains(traderCharacterID)
    }
  }

  public func systemConfiguration(
    for activity: IndustryActivitySystem
  ) -> ActivitySystemConfiguration? {
    systemConfigurations(for: activity).first
  }

  public func systemConfiguration(
    for activity: IndustryActivitySystem,
    structure: ConfiguredIndustryStructure
  ) -> ActivitySystemConfiguration? {
    let systems = systemConfigurations(for: activity)
    if let configuredID = structure.manufacturingSystemID,
      let exact = systems.first(where: { $0.id == configuredID })
    {
      return exact
    }
    return systems.first {
      $0.solarSystemID > 0
        && $0.solarSystemID == structure.solarSystemID
    }
  }

  public func manufacturingSystem(
    for structure: ConfiguredIndustryStructure?
  ) -> ActivitySystemConfiguration? {
    guard let structure else { return defaultManufacturingSystem }
    if let systemID = structure.manufacturingSystemID,
      let configured = manufacturingSystems.first(where: {
        $0.id == systemID
      })
    {
      return configured
    }
    return manufacturingSystems.first {
      $0.solarSystemID == structure.solarSystemID
    }
  }

  public func configuredSystem(
    for structure: ConfiguredIndustryStructure
  ) -> ActivitySystemConfiguration? {
    if let systemID = structure.manufacturingSystemID,
      let configured = configuredActivitySystems.first(where: {
        $0.id == systemID
      })
    {
      return configured
    }
    return configuredActivitySystems.first {
      $0.solarSystemID == structure.solarSystemID
    }
  }

  public func eligibleActivities(
    for structure: ConfiguredIndustryStructure
  ) -> [IndustryActivitySystem] {
    IndustryActivitySystem.allCases.filter { activity in
      let hasMatchingSystem: Bool
      hasMatchingSystem = systemConfigurations(for: activity).contains {
        $0.solarSystemID > 0
          && $0.solarSystemID == structure.solarSystemID
      }
      guard hasMatchingSystem else { return false }
      if activity == .reaction {
        return structure.isReactionCapable
      }
      if activity.isScienceActivity {
        return structure.isScienceCapable(for: activity)
      }
      return structure.supportsActivity(activity)
    }
  }

  public mutating func applySystemDetails(_ details: SolarSystemDetails) {
    applySystemDetails(details, to: &manufacturingSystems)
    applySystemDetails(details, to: &reactionSystems)
    applySystemDetails(details, to: &inventionSystems)
    applySystemDetails(details, to: &copyingSystems)
    applySystemDetails(details, to: &materialResearchSystems)
    applySystemDetails(details, to: &timeResearchSystems)
    synchronizeStructuresWithManufacturingSystems()
    refreshAutomaticFacilityAssignments()
  }

  private func applySystemDetails(
    _ details: SolarSystemDetails,
    to systems: inout [ActivitySystemConfiguration]
  ) {
    for index in systems.indices
    where systems[index].solarSystemID == details.id {
      systems[index].apply(details)
    }
  }

  private mutating func synchronizeStructuresWithManufacturingSystems() {
    for index in structures.indices {
      let structure = structures[index]
      let assignedSystem = configuredSystem(for: structure)
      guard let assignedSystem else { continue }

      structures[index].solarSystemID = assignedSystem.solarSystemID
      structures[index].solarSystemName = assignedSystem.solarSystemName
      structures[index].securityStatus = assignedSystem.securityStatus
      structures[index].securityBand = assignedSystem.securityBand
    }
  }

  public mutating func applyFacilityReferences(
    _ snapshot: IndustryFacilityReferenceSnapshot
  ) {
    for index in structures.indices {
      if structures[index].kind == .custom {
        structures[index].kind = .npcStation
        structures[index].structureTypeID = nil
        structures[index].structureGroupID = nil
        structures[index].rigSize = nil
        structures[index].maximumRigSlots = 0
        structures[index].structureMaterialBonusPercent = 0
        structures[index].structureTimeBonusPercent = 0
        structures[index].jobCostMultiplier = 1
        structures[index].source = .staticData
        structures[index].rigs = []
        continue
      }
      if structures[index].kind == .npcStation {
        structures[index].structureTypeID = nil
        structures[index].structureGroupID = nil
        structures[index].rigSize = nil
        structures[index].maximumRigSlots = 0
        structures[index].structureMaterialBonusPercent = 0
        structures[index].structureTimeBonusPercent = 0
        structures[index].jobCostMultiplier = 1
        structures[index].source = .staticData
        structures[index].rigs = []
        continue
      }
      guard
        let definition = snapshot.structure(
          typeID: structures[index].kind.typeID
        )
      else {
        structures[index].source = .unresolved
        continue
      }
      structures[index].apply(definition: definition)
      structures[index].rigs = structures[index].rigs.map { configured in
        guard
          let definition = snapshot.rig(typeID: configured.typeID),
          definition.size == structures[index].rigSize
        else {
          var unresolved = configured
          unresolved.source = .unresolved
          return unresolved
        }
        return IndustryRigConfiguration(
          id: configured.id,
          definition: definition
        )
      }
      if let serviceModules = structures[index].serviceModules {
        structures[index].serviceModules = serviceModules.map { configured in
          guard
            let definition = snapshot.serviceModule(
              typeID: configured.typeID
            ),
            definition.isCompatible(
              structureTypeID: structures[index].structureTypeID,
              structureGroupID: structures[index].structureGroupID
            )
          else {
            var unresolved = configured
            unresolved.source = .unresolved
            return unresolved
          }
          return IndustryServiceModuleConfiguration(
            id: configured.id,
            definition: definition
          )
        }
      }
    }
    refreshAutomaticFacilityAssignments()
  }

  private enum CodingKeys: String, CodingKey {
    case id
    case name
    case manufacturingSystems
    case manufacturingSystem
    case reactionSystems
    case reactionSystem
    case inventionSystems
    case inventionSystem
    case copyingSystems
    case copyingSystem
    case materialResearchSystems
    case materialResearchSystem
    case timeResearchSystems
    case timeResearchSystem
    case cloneState
    case marketTaxes
    case marketProfitability
    case tradingLocations
    case mainTradingLocationID
    case homeTradingLocationID
    case coalitionTradingLocationID
    case comparisonTradingLocationIDs
    case logistics
    case compressedOreRefining
    case scheduling
    case invention
    case blacklist
    case structures
    case automaticStructureSelection
    case manufacturingAssignments
    case reactionStructureID
    case scienceAssignments
    case defaultIntermediateME
    case defaultIntermediateTE
    case ruleVersion
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let decodedSystems = try container.decodeIfPresent(
      [ActivitySystemConfiguration].self,
      forKey: .manufacturingSystems
    )
    let legacySystem = try container.decodeIfPresent(
      ActivitySystemConfiguration.self,
      forKey: .manufacturingSystem
    )
    var systems = decodedSystems ?? legacySystem.map { [$0] } ?? []
    if systems.isEmpty {
      systems = [ActivitySystemConfiguration(activity: .manufacturing)]
    }
    var decodedStructures =
      try container.decodeIfPresent(
        [ConfiguredIndustryStructure].self,
        forKey: .structures
      ) ?? []
    if decodedStructures.isEmpty {
      let system = systems[0]
      decodedStructures = [
        ConfiguredIndustryStructure(
          manufacturingSystemID: system.id,
          solarSystemID: system.solarSystemID,
          solarSystemName: system.solarSystemName
        )
      ]
    } else {
      for index in decodedStructures.indices
      where decodedStructures[index].manufacturingSystemID == nil {
        decodedStructures[index].manufacturingSystemID =
          systems.first {
            $0.solarSystemID == decodedStructures[index].solarSystemID
          }?.id
      }
    }

    id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
    name =
      try container.decodeIfPresent(String.self, forKey: .name)
      ?? "Production Basis"
    manufacturingSystems = systems
    let legacyReactionSystem = try container.decodeIfPresent(
      ActivitySystemConfiguration.self,
      forKey: .reactionSystem
    )
    reactionSystems = Self.acceptedSystems(
      try container.decodeIfPresent(
        [ActivitySystemConfiguration].self,
        forKey: .reactionSystems
      ) ?? legacyReactionSystem.map { [$0] } ?? [],
      activity: .reaction,
      placeholderName: "Select reaction system"
    )
    let legacyInventionSystem = try container.decodeIfPresent(
      ActivitySystemConfiguration.self,
      forKey: .inventionSystem
    )
    inventionSystems = Self.acceptedSystems(
      try container.decodeIfPresent(
        [ActivitySystemConfiguration].self,
        forKey: .inventionSystems
      ) ?? legacyInventionSystem.map { [$0] } ?? [],
      activity: .invention,
      placeholderName: "Select invention system"
    )
    let legacyCopyingSystem = try container.decodeIfPresent(
      ActivitySystemConfiguration.self,
      forKey: .copyingSystem
    )
    copyingSystems = Self.acceptedSystems(
      try container.decodeIfPresent(
        [ActivitySystemConfiguration].self,
        forKey: .copyingSystems
      ) ?? legacyCopyingSystem.map { [$0] } ?? [],
      activity: .copying,
      placeholderName: "Select copying system"
    )
    let legacyMaterialResearchSystem = try container.decodeIfPresent(
      ActivitySystemConfiguration.self,
      forKey: .materialResearchSystem
    )
    materialResearchSystems = Self.acceptedSystems(
      try container.decodeIfPresent(
        [ActivitySystemConfiguration].self,
        forKey: .materialResearchSystems
      ) ?? legacyMaterialResearchSystem.map { [$0] } ?? [],
      activity: .materialResearch,
      placeholderName: "Select material research system"
    )
    let legacyTimeResearchSystem = try container.decodeIfPresent(
      ActivitySystemConfiguration.self,
      forKey: .timeResearchSystem
    )
    timeResearchSystems = Self.acceptedSystems(
      try container.decodeIfPresent(
        [ActivitySystemConfiguration].self,
        forKey: .timeResearchSystems
      ) ?? legacyTimeResearchSystem.map { [$0] } ?? [],
      activity: .timeResearch,
      placeholderName: "Select time research system"
    )
    cloneState =
      try container.decodeIfPresent(CloneState.self, forKey: .cloneState)
      ?? .unknown
    marketTaxes =
      try container.decodeIfPresent(
        MarketTaxConfiguration.self,
        forKey: .marketTaxes
      ) ?? .init()
    marketProfitability =
      try container.decodeIfPresent(
        MarketProfitabilityConfiguration.self,
        forKey: .marketProfitability
      ) ?? .init()
    tradingLocations =
      try container.decodeIfPresent(
        [TradingLocationConfiguration].self,
        forKey: .tradingLocations
      ) ?? []
    let decodedLegacyOrHomeTradingLocationID = try container.decodeIfPresent(
      UUID.self,
      forKey: .homeTradingLocationID
    )
    mainTradingLocationID = try container.decodeIfPresent(
      UUID.self,
      forKey: .mainTradingLocationID
    )
    if mainTradingLocationID == nil {
      // Before the split, homeTradingLocationID actually named the Planner
      // Main Hub. Preserve that selection while leaving the new Home Hub
      // explicitly unconfigured.
      mainTradingLocationID = decodedLegacyOrHomeTradingLocationID
      homeTradingLocationID = nil
    } else {
      homeTradingLocationID = decodedLegacyOrHomeTradingLocationID
    }
    coalitionTradingLocationID = try container.decodeIfPresent(
      UUID.self,
      forKey: .coalitionTradingLocationID
    )
    let decodedComparisonTradingLocationIDs = try container.decodeIfPresent(
      Set<UUID>.self,
      forKey: .comparisonTradingLocationIDs
    )
    comparisonTradingLocationIDs = decodedComparisonTradingLocationIDs ?? []
    logistics =
      try container.decodeIfPresent(
        LogisticsConfiguration.self,
        forKey: .logistics
      ) ?? .init()
    compressedOreRefining =
      try container.decodeIfPresent(
        CompressedOreRefiningConfiguration.self,
        forKey: .compressedOreRefining
      ) ?? .init()
    scheduling =
      try container.decodeIfPresent(
        ProductionSchedulingConfiguration.self,
        forKey: .scheduling
      ) ?? .init()
    invention =
      try container.decodeIfPresent(
        InventionConfiguration.self,
        forKey: .invention
      ) ?? .init()
    blacklist =
      try container.decodeIfPresent(
        ProductionBlacklistConfiguration.self,
        forKey: .blacklist
      ) ?? .init()
    structures = decodedStructures
    automaticStructureSelection =
      try container.decodeIfPresent(
        Bool.self,
        forKey: .automaticStructureSelection
      ) ?? true
    manufacturingAssignments =
      try container.decodeIfPresent(
        [ManufacturingCategory: UUID].self,
        forKey: .manufacturingAssignments
      ) ?? [:]
    reactionStructureID = try container.decodeIfPresent(
      UUID.self,
      forKey: .reactionStructureID
    )
    scienceAssignments =
      try container.decodeIfPresent(
        [IndustryActivitySystem: UUID].self,
        forKey: .scienceAssignments
      ) ?? [:]
    defaultIntermediateME =
      try container.decodeIfPresent(
        Int.self,
        forKey: .defaultIntermediateME
      ) ?? 10
    defaultIntermediateTE =
      try container.decodeIfPresent(
        Int.self,
        forKey: .defaultIntermediateTE
      ) ?? 20
    ruleVersion =
      try container.decodeIfPresent(String.self, forKey: .ruleVersion)
      ?? IndustryRuleSet.current.version
    normalizeTradingLocations()
    if decodedComparisonTradingLocationIDs == nil {
      let assignedRoleIDs = Set(
        [
          mainTradingLocationID,
          homeTradingLocationID,
          coalitionTradingLocationID,
        ].compactMap { $0 }
      )
      comparisonTradingLocationIDs = Set(
        tradingLocations.filter {
          !assignedRoleIDs.contains($0.id)
            && Self.isResolvedMarketLocation($0.location)
        }.map(\.id)
      )
    }
    synchronizeStructuresWithManufacturingSystems()
    moveCharacterChoicesToLocations()
    refreshAutomaticFacilityAssignments()
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(name, forKey: .name)
    try container.encode(manufacturingSystems, forKey: .manufacturingSystems)
    try container.encode(reactionSystems, forKey: .reactionSystems)
    try container.encode(reactionSystem, forKey: .reactionSystem)
    try container.encode(inventionSystems, forKey: .inventionSystems)
    try container.encode(inventionSystem, forKey: .inventionSystem)
    try container.encode(copyingSystems, forKey: .copyingSystems)
    try container.encode(copyingSystem, forKey: .copyingSystem)
    try container.encode(
      materialResearchSystems,
      forKey: .materialResearchSystems
    )
    try container.encode(
      materialResearchSystem,
      forKey: .materialResearchSystem
    )
    try container.encode(timeResearchSystems, forKey: .timeResearchSystems)
    try container.encode(timeResearchSystem, forKey: .timeResearchSystem)
    try container.encode(cloneState, forKey: .cloneState)
    try container.encode(marketTaxes, forKey: .marketTaxes)
    try container.encode(marketProfitability, forKey: .marketProfitability)
    try container.encode(tradingLocations, forKey: .tradingLocations)
    try container.encodeIfPresent(
      mainTradingLocationID,
      forKey: .mainTradingLocationID
    )
    try container.encodeIfPresent(
      homeTradingLocationID,
      forKey: .homeTradingLocationID
    )
    try container.encodeIfPresent(
      coalitionTradingLocationID,
      forKey: .coalitionTradingLocationID
    )
    try container.encode(
      comparisonTradingLocationIDs,
      forKey: .comparisonTradingLocationIDs
    )
    try container.encode(logistics, forKey: .logistics)
    try container.encode(
      compressedOreRefining,
      forKey: .compressedOreRefining
    )
    try container.encode(scheduling, forKey: .scheduling)
    try container.encode(invention, forKey: .invention)
    try container.encode(blacklist, forKey: .blacklist)
    try container.encode(structures, forKey: .structures)
    try container.encode(
      automaticStructureSelection,
      forKey: .automaticStructureSelection
    )
    try container.encode(
      manufacturingAssignments,
      forKey: .manufacturingAssignments
    )
    try container.encodeIfPresent(
      reactionStructureID,
      forKey: .reactionStructureID
    )
    try container.encode(scienceAssignments, forKey: .scienceAssignments)
    try container.encode(defaultIntermediateME, forKey: .defaultIntermediateME)
    try container.encode(defaultIntermediateTE, forKey: .defaultIntermediateTE)
    try container.encode(ruleVersion, forKey: .ruleVersion)
  }

  public func selection(
    for category: ManufacturingCategory
  ) -> ProductionFacilitySelection? {
    let assigned = manufacturingAssignments[category].flatMap { id in
      structures.first { $0.id == id }
    }
    let selected: ConfiguredIndustryStructure?
    let manual: Bool
    if !automaticStructureSelection, let assigned {
      selected = assigned
      manual = true
    } else {
      selected =
        structures.filter {
          manufacturingSystem(for: $0) != nil
            && $0.supportsActivity(.manufacturing)
        }.sorted {
          let lhsMaterial = $0.materialBonusPercent(for: category)
          let rhsMaterial = $1.materialBonusPercent(for: category)
          if lhsMaterial != rhsMaterial { return lhsMaterial > rhsMaterial }
          let lhsTime = $0.timeBonusPercent(for: category)
          let rhsTime = $1.timeBonusPercent(for: category)
          if lhsTime != rhsTime { return lhsTime > rhsTime }
          return $0.name.localizedCaseInsensitiveCompare($1.name)
            == .orderedAscending
        }.first
      manual = false
    }
    guard let selected else { return nil }
    let material = selected.materialBonusPercent(for: category)
    let time = selected.timeBonusPercent(for: category)
    let system = manufacturingSystem(for: selected)
    return ProductionFacilitySelection(
      category: category,
      structureID: selected.id,
      structureName: selected.displayName,
      solarSystemID: system?.solarSystemID,
      solarSystemName: system?.solarSystemName,
      materialBonusPercent: material,
      timeBonusPercent: time,
      materialMultiplier: selected.materialMultiplier(for: category),
      timeMultiplier: selected.timeMultiplier(for: category),
      isManualAssignment: manual,
      needsReview:
        selected.needsReview || !selected.supportsActivity(.manufacturing),
      explanation:
        manual
        ? "Manual assignment for \(category.displayName)."
        : "Automatically selected by highest material bonus, then time bonus."
    )
  }

  public func structure(id: UUID?) -> ConfiguredIndustryStructure? {
    guard let id else { return nil }
    return structures.first { $0.id == id }
  }

  /// The characters whose slots may run these jobs here; `nil` allows everyone.
  public func slotCharacterIDs(
    for pool: IndustrySlotPool,
    structureID: UUID?
  ) -> Set<Int64>? {
    guard let crew = structure(id: structureID)?.crew(for: pool),
      !crew.characterIDs.isEmpty
    else { return nil }
    return Set(crew.characterIDs)
  }

  /// Producer lists and per-character implants saved earlier belong to locations
  /// now. Implants go to each location where the character may run such jobs.
  private mutating func moveCharacterChoicesToLocations() {
    for index in structures.indices { structures[index].moveProducersToCrew() }
    for assignmentIndex in scheduling.characterAssignments.indices {
      let characterID = scheduling.characterAssignments[assignmentIndex].characterID
      guard let implants = scheduling.characterAssignments[assignmentIndex].timeImplants
      else { continue }
      scheduling.characterAssignments[assignmentIndex].timeImplants = nil
      for index in structures.indices {
        for pool in structures[index].jobPools {
          let crew = structures[index].crew(for: pool)
          guard crew.includes(characterID: characterID),
            crew.timeImplantsByCharacterID[characterID] == nil
          else { continue }
          for implant in implants where implant.pool == pool {
            structures[index].setTimeImplant(
              implant, inSlot: implant.slot, characterID: characterID, pool: pool
            )
          }
        }
      }
    }
  }

  public mutating func refreshAutomaticReactionAssignment() {
    guard automaticStructureSelection else { return }
    reactionStructureID = automaticReactionStructure?.id
  }

  public mutating func refreshAutomaticFacilityAssignments() {
    guard automaticStructureSelection else { return }
    refreshAutomaticReactionAssignment()
    for activity in IndustryActivitySystem.allCases
    where activity.isScienceActivity {
      if let structure = automaticScienceStructure(for: activity) {
        scienceAssignments[activity] = structure.id
      } else {
        scienceAssignments.removeValue(forKey: activity)
      }
    }
  }

  public var reactionSelection: ReactionFacilitySelection? {
    let selected: ConfiguredIndustryStructure?
    let manual: Bool
    if automaticStructureSelection {
      selected = automaticReactionStructure
      manual = false
    } else {
      selected = structure(id: reactionStructureID)
      manual = true
    }
    guard let selected,
      let system = systemConfiguration(for: .reaction, structure: selected)
    else { return nil }
    return ReactionFacilitySelection(
      structureID: selected.id,
      structureName: selected.displayName,
      solarSystemID: system.solarSystemID,
      solarSystemName: system.solarSystemName,
      materialBonusPercent: (1 - selected.reactionMaterialMultiplier) * 100,
      timeBonusPercent: (1 - selected.reactionTimeMultiplier) * 100,
      materialMultiplier: selected.reactionMaterialMultiplier,
      timeMultiplier: selected.reactionTimeMultiplier,
      isManualAssignment: manual,
      needsReview: selected.needsReview || !selected.isReactionCapable,
      explanation:
        manual
        ? "Manual reaction-facility assignment."
        : "Automatically selected in the reaction system by material bonus, time bonus, job-cost multiplier and facility tax."
    )
  }

  private var automaticReactionStructure: ConfiguredIndustryStructure? {
    structures.filter {
      systemConfiguration(for: .reaction, structure: $0) != nil
        && $0.isReactionCapable
    }.sorted {
      if $0.reactionMaterialMultiplier != $1.reactionMaterialMultiplier {
        return $0.reactionMaterialMultiplier < $1.reactionMaterialMultiplier
      }
      if $0.reactionTimeMultiplier != $1.reactionTimeMultiplier {
        return $0.reactionTimeMultiplier < $1.reactionTimeMultiplier
      }
      if $0.jobCostMultiplier != $1.jobCostMultiplier {
        return $0.jobCostMultiplier < $1.jobCostMultiplier
      }
      if $0.facilityTaxRate != $1.facilityTaxRate {
        return $0.facilityTaxRate < $1.facilityTaxRate
      }
      return $0.displayName.localizedCaseInsensitiveCompare($1.displayName)
        == .orderedAscending
    }.first
  }

  public func scienceSelection(
    for activity: IndustryActivitySystem
  ) -> ScienceFacilitySelection? {
    guard activity.isScienceActivity else { return nil }
    let selected: ConfiguredIndustryStructure?
    let manual: Bool
    if automaticStructureSelection {
      selected = automaticScienceStructure(for: activity)
      manual = false
    } else {
      selected = structure(id: scienceAssignments[activity])
      manual = true
    }
    guard let selected else { return nil }
    let matchingSystem = systemConfiguration(
      for: activity,
      structure: selected
    )
    guard let system = matchingSystem ?? systemConfiguration(for: activity),
      system.solarSystemID > 0
    else { return nil }
    let timeMultiplier = selected.scienceTimeMultiplier(for: activity)
    let jobCostMultiplier = selected.scienceJobCostMultiplier(for: activity)
    let rigJobCostMultiplier =
      selected.jobCostMultiplier > 0
      ? jobCostMultiplier / selected.jobCostMultiplier
      : 1
    let matchesSystem = matchingSystem != nil
    return ScienceFacilitySelection(
      activity: activity,
      structureID: selected.id,
      structureName: selected.displayName,
      solarSystemID: system.solarSystemID,
      solarSystemName: system.solarSystemName,
      jobCostBonusPercent: max(0, (1 - rigJobCostMultiplier) * 100),
      timeBonusPercent: max(0, (1 - timeMultiplier) * 100),
      jobCostMultiplier: jobCostMultiplier,
      timeMultiplier: timeMultiplier,
      isManualAssignment: manual,
      needsReview:
        selected.needsReview
        || !selected.isScienceCapable(for: activity)
        || !matchesSystem,
      explanation:
        manual
        ? "Manual \(activity.displayName.lowercased()) facility assignment."
        : "Automatically selected in the configured system by job-cost multiplier, time multiplier and facility tax."
    )
  }

  /// The exact ESI asset locations that form the combined production
  /// warehouse. Only facilities selected for an active manufacturing,
  /// reaction or science system are included; merely configured but unused
  /// structures do not become allocatable stock.
  public var productionWarehouseScope: ProductionWarehouseScope {
    struct PendingLocation {
      let locationID: Int64
      let structureName: String
      let solarSystemID: Int64
      let solarSystemName: String
      var activities: Set<IndustryActivitySystem>
    }

    var locations: [Int64: PendingLocation] = [:]
    var unresolved = Set<IndustryActivitySystem>()

    func selectedStructure(
      configurationID: UUID
    ) -> ConfiguredIndustryStructure? {
      structures.first { $0.id == configurationID }
    }

    func system(
      for activity: IndustryActivitySystem,
      structure: ConfiguredIndustryStructure
    ) -> ActivitySystemConfiguration? {
      switch activity {
      case .manufacturing:
        manufacturingSystem(for: structure)
      default:
        systemConfiguration(for: activity, structure: structure)
      }
    }

    func add(
      configurationID: UUID,
      activity: IndustryActivitySystem
    ) {
      guard let structure = selectedStructure(configurationID: configurationID),
        let locationID = structure.structureID,
        locationID > 0,
        let configuredSystem = system(for: activity, structure: structure),
        configuredSystem.solarSystemID > 0,
        structure.solarSystemID == configuredSystem.solarSystemID
      else {
        unresolved.insert(activity)
        return
      }
      if var existing = locations[locationID] {
        existing.activities.insert(activity)
        locations[locationID] = existing
      } else {
        locations[locationID] = PendingLocation(
          locationID: locationID,
          structureName: structure.displayName,
          solarSystemID: configuredSystem.solarSystemID,
          solarSystemName: configuredSystem.solarSystemName,
          activities: [activity]
        )
      }
    }

    for category in ManufacturingCategory.allCases {
      guard let selection = selection(for: category) else {
        unresolved.insert(.manufacturing)
        continue
      }
      add(configurationID: selection.structureID, activity: .manufacturing)
    }

    if reactionSystems.contains(where: { $0.solarSystemID > 0 }) {
      if let selection = reactionSelection {
        add(configurationID: selection.structureID, activity: .reaction)
      } else {
        unresolved.insert(.reaction)
      }
    }

    for activity in IndustryActivitySystem.allCases
    where activity.isScienceActivity
      && systemConfigurations(for: activity).contains(where: {
        $0.solarSystemID > 0
      })
    {
      if let selection = scienceSelection(for: activity) {
        add(configurationID: selection.structureID, activity: activity)
      } else {
        unresolved.insert(activity)
      }
    }

    let resolved = locations.values.map {
      ProductionWarehouseLocation(
        locationID: $0.locationID,
        structureName: $0.structureName,
        solarSystemID: $0.solarSystemID,
        solarSystemName: $0.solarSystemName,
        activities: $0.activities
      )
    }.sorted {
      $0.structureName.localizedCaseInsensitiveCompare($1.structureName)
        == .orderedAscending
    }
    return ProductionWarehouseScope(
      locations: resolved,
      unresolvedActivities: unresolved
    )
  }

  private func automaticScienceStructure(
    for activity: IndustryActivitySystem
  ) -> ConfiguredIndustryStructure? {
    return structures.filter {
      systemConfiguration(for: activity, structure: $0) != nil
        && $0.isScienceCapable(for: activity)
    }.sorted {
      let lhsCost = $0.scienceJobCostMultiplier(for: activity)
      let rhsCost = $1.scienceJobCostMultiplier(for: activity)
      if lhsCost != rhsCost { return lhsCost < rhsCost }
      let lhsTime = $0.scienceTimeMultiplier(for: activity)
      let rhsTime = $1.scienceTimeMultiplier(for: activity)
      if lhsTime != rhsTime { return lhsTime < rhsTime }
      if $0.facilityTaxRate != $1.facilityTaxRate {
        return $0.facilityTaxRate < $1.facilityTaxRate
      }
      return $0.displayName.localizedCaseInsensitiveCompare($1.displayName)
        == .orderedAscending
    }.first
  }

  public var configuredReactionProfile: ReactionProfile? {
    guard let selection = reactionSelection,
      let structure = structure(id: selection.structureID),
      let system = systemConfiguration(for: .reaction, structure: structure)
    else {
      return nil
    }
    return ReactionProfile(
      name: "\(name) — Reactions",
      solarSystemID: system.solarSystemID,
      securityBand: structure.securityBand,
      structureName: structure.displayName,
      facilityTaxRate: structure.facilityTaxRate,
      cloneState: cloneState,
      manualEffectiveMaterialMultiplier:
        structure.reactionMaterialMultiplier,
      manualEffectiveTimeMultiplier: structure.reactionTimeMultiplier,
      manualEffectiveJobCostMultiplier: structure.jobCostMultiplier,
      ruleVersion: ruleVersion
    )
  }
}
