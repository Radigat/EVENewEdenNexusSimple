import Foundation

/// How a Jump Freighter service route combines its volume and collateral
/// charge before the minimum price applies (owner decision 28.11.2026).
public enum JumpFreighterServiceFormula: String, Codable, CaseIterable,
  Identifiable, Sendable
{
  /// The higher of volume × rate and collateral × tax, as public courier
  /// calculators state it ("ISK/m³ or % collateral").
  case higherOfVolumeOrCollateral
  /// Volume × rate plus collateral × tax; the rule of the earlier per-leg
  /// Jump Freighter service prices.
  case sumOfVolumeAndCollateral

  public var id: Self { self }

  public var displayName: String {
    switch self {
    case .higherOfVolumeOrCollateral: "Higher of volume or collateral"
    case .sumOfVolumeAndCollateral: "Volume plus collateral"
    }
  }

  public func baseCharge(volumeCharge: Double, collateralCharge: Double) -> Double {
    switch self {
    case .higherOfVolumeOrCollateral: max(volumeCharge, collateralCharge)
    case .sumOfVolumeAndCollateral: volumeCharge + collateralCharge
    }
  }
}

/// Whether a shipment pays per contract (minimum price and the Profile
/// courier's 1,000,000 ISK rounding) or only its proportional share because
/// it travels together with other orders (owner decision 28.11.2026). A rush
/// fee is always paid in full per contract.
public enum LogisticsContractChargeMode: String, Codable, CaseIterable,
  Identifiable, Sendable
{
  case singleContract
  case bundledShare

  public var id: Self { self }
}

/// One solar system of a route's pickup or delivery list.
public struct JumpFreighterServiceRouteSystem: Codable, Hashable, Identifiable,
  Sendable
{
  public var id: Int64 { solarSystemID }
  public let solarSystemID: Int64
  public let solarSystemName: String

  public init(solarSystemID: Int64, solarSystemName: String) {
    self.solarSystemID = solarSystemID
    self.solarSystemName = solarSystemName
  }
}

/// A Jump Freighter service route as published by a hauling provider
/// (owner request 28.11.2026). It applies automatically to every leg whose
/// origin hub lies in a pickup system and whose destination hub lies in a
/// delivery system. Missing or invalid prices keep the route out of every
/// calculation; they never become 0 ISK.
public struct JumpFreighterServiceRoute: Codable, Identifiable, Equatable,
  Sendable
{
  public var id: UUID
  public var provider: String
  public var group: String
  public var name: String
  public var isActive: Bool
  public var pickupSystems: [JumpFreighterServiceRouteSystem]
  public var deliverySystems: [JumpFreighterServiceRouteSystem]
  public var iskPerCubicMeter: Double?
  /// Fraction of the collateral, for example 0.005 for 0.5 %.
  public var collateralRate: Double?
  public var formula: JumpFreighterServiceFormula
  public var maximumContractVolumeM3: Double
  /// `nil` means the route states no collateral limit.
  public var maximumCollateral: Double?
  /// `nil` means the route states no minimum price.
  public var minimumPrice: Double?
  /// `nil` means rush delivery is unavailable on this route.
  public var rushFee: Double?

  public init(
    id: UUID = UUID(),
    provider: String = "",
    group: String = "",
    name: String = "",
    isActive: Bool = true,
    pickupSystems: [JumpFreighterServiceRouteSystem] = [],
    deliverySystems: [JumpFreighterServiceRouteSystem] = [],
    iskPerCubicMeter: Double? = nil,
    collateralRate: Double? = nil,
    formula: JumpFreighterServiceFormula = .higherOfVolumeOrCollateral,
    maximumContractVolumeM3: Double =
      LogisticsConfiguration.defaultMaximumContractVolumeM3,
    maximumCollateral: Double? = nil,
    minimumPrice: Double? = nil,
    rushFee: Double? = nil
  ) {
    self.id = id
    self.provider = provider
    self.group = group
    self.name = name
    self.isActive = isActive
    self.pickupSystems = pickupSystems
    self.deliverySystems = deliverySystems
    self.iskPerCubicMeter = iskPerCubicMeter
    self.collateralRate = collateralRate
    self.formula = formula
    self.maximumContractVolumeM3 = maximumContractVolumeM3
    self.maximumCollateral = maximumCollateral
    self.minimumPrice = minimumPrice
    self.rushFee = rushFee
  }

  private enum CodingKeys: String, CodingKey {
    case id, provider, group, name, isActive, pickupSystems, deliverySystems
    case iskPerCubicMeter, collateralRate, formula, maximumContractVolumeM3
    case maximumCollateral, minimumPrice, rushFee
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
    provider = try container.decodeIfPresent(String.self, forKey: .provider) ?? ""
    group = try container.decodeIfPresent(String.self, forKey: .group) ?? ""
    name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
    isActive = try container.decodeIfPresent(Bool.self, forKey: .isActive) ?? true
    pickupSystems =
      try container.decodeIfPresent(
        [JumpFreighterServiceRouteSystem].self,
        forKey: .pickupSystems
      ) ?? []
    deliverySystems =
      try container.decodeIfPresent(
        [JumpFreighterServiceRouteSystem].self,
        forKey: .deliverySystems
      ) ?? []
    iskPerCubicMeter = try container.decodeIfPresent(Double.self, forKey: .iskPerCubicMeter)
    collateralRate = try container.decodeIfPresent(Double.self, forKey: .collateralRate)
    formula =
      try container.decodeIfPresent(
        JumpFreighterServiceFormula.self,
        forKey: .formula
      ) ?? .higherOfVolumeOrCollateral
    maximumContractVolumeM3 =
      try container.decodeIfPresent(Double.self, forKey: .maximumContractVolumeM3)
      ?? LogisticsConfiguration.defaultMaximumContractVolumeM3
    maximumCollateral = try container.decodeIfPresent(Double.self, forKey: .maximumCollateral)
    minimumPrice = try container.decodeIfPresent(Double.self, forKey: .minimumPrice)
    rushFee = try container.decodeIfPresent(Double.self, forKey: .rushFee)
  }

  public var effectiveISKPerCubicMeter: Double? {
    guard let iskPerCubicMeter, iskPerCubicMeter.isFinite, iskPerCubicMeter >= 0
    else { return nil }
    return iskPerCubicMeter
  }

  /// Providers may charge up to the full collateral (a route priced only by
  /// its minimum states 100 %).
  public var effectiveCollateralRate: Double? {
    guard let collateralRate, collateralRate.isFinite, collateralRate >= 0,
      collateralRate <= 1
    else { return nil }
    return collateralRate
  }

  public var effectiveMaximumContractVolumeM3: Double? {
    guard maximumContractVolumeM3.isFinite, maximumContractVolumeM3 > 0
    else { return nil }
    return maximumContractVolumeM3
  }

  /// Whether every entered optional value is usable; an absent optional
  /// value is valid and means "no limit", "no minimum" or "no rush".
  private var optionalValuesAreValid: Bool {
    if let maximumCollateral, !(maximumCollateral.isFinite && maximumCollateral > 0) {
      return false
    }
    if let minimumPrice, !(minimumPrice.isFinite && minimumPrice >= 0) {
      return false
    }
    if let rushFee, !(rushFee.isFinite && rushFee >= 0) {
      return false
    }
    return true
  }

  public var isComplete: Bool {
    effectiveISKPerCubicMeter != nil && effectiveCollateralRate != nil
      && effectiveMaximumContractVolumeM3 != nil && optionalValuesAreValid
      && !pickupSystems.isEmpty && !deliverySystems.isEmpty
  }

  public var offersRush: Bool { rushFee != nil }

  public func serves(originSystemID: Int64?, destinationSystemID: Int64?) -> Bool {
    guard let originSystemID, let destinationSystemID else { return false }
    return pickupSystems.contains { $0.solarSystemID == originSystemID }
      && deliverySystems.contains { $0.solarSystemID == destinationSystemID }
  }

  /// Contract pricing of this route; `nil` while the route is incomplete or
  /// rush is requested but unavailable.
  public func pricing(
    usesRush: Bool,
    chargeMode: LogisticsContractChargeMode
  ) -> LogisticsContractPricing? {
    guard isComplete,
      let rate = effectiveISKPerCubicMeter,
      let collateralRate = effectiveCollateralRate,
      let maximumVolume = effectiveMaximumContractVolumeM3
    else { return nil }
    if usesRush, !offersRush { return nil }
    let appliedRush = usesRush ? rushFee : nil
    return LogisticsContractPricing(
      iskPerCubicMeter: rate,
      maximumContractVolumeM3: maximumVolume,
      collateralRate: collateralRate,
      provider: .jumpFreighterService,
      formula: formula,
      minimumPrice: minimumPrice,
      maximumCollateral: maximumCollateral,
      rushFee: appliedRush,
      route: LogisticsServiceRouteReference(
        route: self,
        rushFee: appliedRush
      ),
      chargeMode: chargeMode
    )
  }

  /// Deterministic order: group, name, provider, then identity.
  public static func displayOrder(
    _ lhs: JumpFreighterServiceRoute,
    _ rhs: JumpFreighterServiceRoute
  ) -> Bool {
    for (left, right) in [
      (lhs.group, rhs.group), (lhs.name, rhs.name), (lhs.provider, rhs.provider),
    ] {
      let order = left.localizedStandardCompare(right)
      if order != .orderedSame { return order == .orderedAscending }
    }
    return lhs.id.uuidString < rhs.id.uuidString
  }
}

/// Frozen description of the service route a contract was priced with.
public struct LogisticsServiceRouteReference: Codable, Equatable, Sendable {
  public let routeID: UUID
  public let name: String
  public let provider: String
  public let group: String
  public let formula: JumpFreighterServiceFormula
  public let iskPerCubicMeter: Double
  public let collateralRate: Double
  public let maximumContractVolumeM3: Double
  public let maximumCollateral: Double?
  public let minimumPrice: Double?
  /// The rush fee applied per contract; `nil` without rush.
  public let rushFee: Double?

  public init(
    routeID: UUID,
    name: String,
    provider: String,
    group: String,
    formula: JumpFreighterServiceFormula,
    iskPerCubicMeter: Double,
    collateralRate: Double,
    maximumContractVolumeM3: Double,
    maximumCollateral: Double?,
    minimumPrice: Double?,
    rushFee: Double?
  ) {
    self.routeID = routeID
    self.name = name
    self.provider = provider
    self.group = group
    self.formula = formula
    self.iskPerCubicMeter = iskPerCubicMeter
    self.collateralRate = collateralRate
    self.maximumContractVolumeM3 = maximumContractVolumeM3
    self.maximumCollateral = maximumCollateral
    self.minimumPrice = minimumPrice
    self.rushFee = rushFee
  }

  init(route: JumpFreighterServiceRoute, rushFee: Double?) {
    self.init(
      routeID: route.id,
      name: route.name,
      provider: route.provider,
      group: route.group,
      formula: route.formula,
      iskPerCubicMeter: route.effectiveISKPerCubicMeter ?? 0,
      collateralRate: route.effectiveCollateralRate ?? 0,
      maximumContractVolumeM3: route.effectiveMaximumContractVolumeM3
        ?? LogisticsConfiguration.defaultMaximumContractVolumeM3,
      maximumCollateral: route.maximumCollateral,
      minimumPrice: route.minimumPrice,
      rushFee: rushFee
    )
  }
}

/// Solar systems of the configured hubs and comparison markets, resolved from
/// the Production Basis whenever logistics is priced. Routes are matched only
/// against these systems; an unknown system matches no route.
public struct LogisticsHubSystems: Codable, Equatable, Sendable {
  public var main: Int64?
  public var home: Int64?
  public var coalition: Int64?
  /// Comparison market (trading location ID) → solar system.
  public var markets: [UUID: Int64]

  public init(
    main: Int64? = nil,
    home: Int64? = nil,
    coalition: Int64? = nil,
    markets: [UUID: Int64] = [:]
  ) {
    self.main = main
    self.home = home
    self.coalition = coalition
    self.markets = markets
  }

  public func system(for role: OpportunityHubRole) -> Int64? {
    switch role {
    case .main: main
    case .home: home
    case .coalition: coalition
    }
  }
}

/// Result of the settings calculator for one route and a manually entered
/// cargo (owner request 28.11.2026).
public struct JumpFreighterServiceQuote: Equatable, Sendable {
  public struct Contract: Equatable, Sendable {
    public let volumeM3: Double
    public let collateral: Double
    public let volumeCharge: Double
    public let collateralCharge: Double
    public let baseCharge: Double
    public let minimumApplied: Bool
    public let rushCharge: Double
    public let price: Double
  }

  public enum Issue: Equatable, Sendable {
    case incompleteRoute
    case rushUnavailable
    case invalidInput
    case exceedsMaximumVolume(Double)
    case exceedsMaximumCollateral(Double)
  }

  public let contracts: [Contract]
  public let issues: [Issue]

  public var total: Double? {
    contracts.isEmpty ? nil : contracts.reduce(0) { $0 + $1.price }
  }

  /// Splits the entered cargo evenly into the fewest contracts that respect
  /// both route limits, then prices every contract.
  public static func quote(
    route: JumpFreighterServiceRoute,
    volumeM3: Double,
    collateral: Double,
    usesRush: Bool,
    chargeMode: LogisticsContractChargeMode
  ) -> JumpFreighterServiceQuote {
    guard volumeM3.isFinite, volumeM3 >= 0, collateral.isFinite, collateral >= 0
    else { return .init(contracts: [], issues: [.invalidInput]) }
    guard route.isComplete,
      let rate = route.effectiveISKPerCubicMeter,
      let collateralRate = route.effectiveCollateralRate,
      let maximumVolume = route.effectiveMaximumContractVolumeM3
    else { return .init(contracts: [], issues: [.incompleteRoute]) }
    if usesRush, !route.offersRush {
      return .init(contracts: [], issues: [.rushUnavailable])
    }
    var issues: [Issue] = []
    var count = max(1.0, ceil(volumeM3 / maximumVolume))
    if volumeM3 > maximumVolume { issues.append(.exceedsMaximumVolume(maximumVolume)) }
    if let maximumCollateral = route.maximumCollateral {
      count = max(count, ceil(collateral / maximumCollateral))
      if collateral > maximumCollateral {
        issues.append(.exceedsMaximumCollateral(maximumCollateral))
      }
    }
    guard count <= 100_000 else {
      return .init(contracts: [], issues: issues + [.invalidInput])
    }
    let contractVolume = volumeM3 / count
    let contractCollateral = collateral / count
    let volumeCharge = contractVolume * rate
    let collateralCharge = contractCollateral * collateralRate
    let base = route.formula.baseCharge(
      volumeCharge: volumeCharge,
      collateralCharge: collateralCharge
    )
    var afterMinimum = base
    var minimumApplied = false
    if chargeMode == .singleContract, let minimum = route.minimumPrice, minimum > base {
      afterMinimum = minimum
      minimumApplied = true
    }
    let rush = usesRush ? (route.rushFee ?? 0) : 0
    let contract = Contract(
      volumeM3: contractVolume,
      collateral: contractCollateral,
      volumeCharge: volumeCharge,
      collateralCharge: collateralCharge,
      baseCharge: base,
      minimumApplied: minimumApplied,
      rushCharge: rush,
      price: afterMinimum + rush
    )
    return .init(
      contracts: Array(repeating: contract, count: Int(count)),
      issues: issues
    )
  }
}
