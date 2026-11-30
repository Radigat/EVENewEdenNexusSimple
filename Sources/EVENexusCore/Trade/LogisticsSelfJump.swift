import Foundation

/// The rule a leg or comparison market follows (owner decision 29.11.2026):
/// a matching Jump Freighter service route or the own Jump Freighter.
public enum HubTransportMode: String, Codable, CaseIterable, Identifiable,
  Sendable
{
  /// The cheapest matching active service route; without one the own Jump
  /// Freighter jumps along the automatic DOTLAN route.
  case automatic
  /// Only a matching service route; otherwise the leg is unavailable.
  case serviceOnly
  /// Only the own Jump Freighter.
  case selfJumpOnly

  public var id: Self { self }

  /// Maps the transport method stored before 29.11.2026. The Profile courier
  /// no longer exists; such legs follow the automatic rule.
  public init(legacyMethod: HubTransportMethod?) {
    switch legacyMethod {
    case .jumpFreighterService: self = .serviceOnly
    case .selfJump: self = .selfJumpOnly
    case .profileCourier, nil: self = .automatic
    }
  }

  /// The method written next to the mode, so that the stored value stays
  /// meaningful for the earlier decoding.
  public var legacyMethod: HubTransportMethod {
    switch self {
    case .automatic: .profileCourier
    case .serviceOnly: .jumpFreighterService
    case .selfJumpOnly: .selfJump
    }
  }
}

/// A lowsec solar system near a high-security market from which the own Jump
/// Freighter jumps; the rest is gate travel without fuel (owner decision
/// 29.11.2026).
public struct LogisticsJumpPoint: Codable, Equatable, Identifiable, Sendable {
  public var id: UUID { tradingLocationID }
  public let tradingLocationID: UUID
  public var solarSystemID: Int64
  public var solarSystemName: String

  public init(tradingLocationID: UUID, solarSystemID: Int64, solarSystemName: String) {
    self.tradingLocationID = tradingLocationID
    self.solarSystemID = solarSystemID
    self.solarSystemName = solarSystemName
  }
}

/// One directed route the logistics settings price: a hub leg or the way
/// from a comparison market to the Home Hub.
public enum LogisticsLegKey: Codable, Hashable, Sendable {
  case hub(HubTransportLeg)
  case market(UUID)
}

/// The own Jump Freighter on one route, resolved with DOTLAN and the current
/// Main Hub isotope prices before a calculation.
public struct LogisticsSelfJumpTariff: Codable, Equatable, Sendable {
  public let route: JumpRouteSnapshot
  public let usableCargoCapacityM3: Double
  public let isotopePrices: [JumpFuelPriceEntry]
  public let averageIsotopeUnitPrice: Double
  /// Jump point used instead of the origin market's own system.
  public let originJumpPoint: String?
  /// Jump point used instead of the destination market's own system.
  public let destinationJumpPoint: String?

  public init(
    route: JumpRouteSnapshot,
    usableCargoCapacityM3: Double,
    isotopePrices: [JumpFuelPriceEntry],
    averageIsotopeUnitPrice: Double,
    originJumpPoint: String? = nil,
    destinationJumpPoint: String? = nil
  ) {
    self.route = route
    self.usableCargoCapacityM3 = usableCargoCapacityM3
    self.isotopePrices = isotopePrices
    self.averageIsotopeUnitPrice = averageIsotopeUnitPrice
    self.originJumpPoint = originJumpPoint
    self.destinationJumpPoint = destinationJumpPoint
  }

  public var hull: JumpFreighterHull { route.request.hull }
  public var pilot: JumpFreighterPilot { route.request.pilot }

  /// Fuel cost of one one-way flight; return flights are not included.
  public var costPerFlight: Double {
    Double(route.isotopeQuantityPerFlight) * averageIsotopeUnitPrice
  }

  /// Proportional per-unit share assuming a full load, as Trade does;
  /// `nil` when one unit does not fit into the usable cargo.
  public func unitCharge(volume: Double) -> Double? {
    guard volume.isFinite, volume >= 0, usableCargoCapacityM3 > 0,
      volume <= usableCargoCapacityM3
    else { return nil }
    let charge = costPerFlight / usableCargoCapacityM3 * volume
    return charge.isFinite ? charge : nil
  }

  /// Every started flight is paid in full.
  public func charge(quantity: Int64, unitVolume: Double) -> Double? {
    guard quantity > 0 else { return 0 }
    guard unitVolume.isFinite, unitVolume > 0, unitVolume <= usableCargoCapacityM3
    else { return nil }
    let unitsPerFlight = max(1, Int64((usableCargoCapacityM3 / unitVolume).rounded(.down)))
    let flights = (quantity + unitsPerFlight - 1) / unitsPerFlight
    let charge = Double(flights) * costPerFlight
    return charge.isFinite ? charge : nil
  }
}

public enum LogisticsSelfJumpResolution: Codable, Equatable, Sendable {
  case tariff(LogisticsSelfJumpTariff)
  case unavailable(DomainWarning)
}

/// A resolved route stored with the logistics settings for one calculation.
public struct LogisticsSelfJumpEntry: Codable, Equatable, Sendable {
  public let key: LogisticsLegKey
  public let resolution: LogisticsSelfJumpResolution

  public init(key: LogisticsLegKey, resolution: LogisticsSelfJumpResolution) {
    self.key = key
    self.resolution = resolution
  }
}

/// Reasons why the own Jump Freighter cannot carry a route.
public enum LogisticsSelfJumpWarning {
  public static func disabled() -> DomainWarning {
    DomainWarning(
      code: "logistics.self-jump-disabled",
      message:
        "No matching Jump Freighter service route, and no own Jump Freighter is configured in the logistics settings.",
      severity: .blocking
    )
  }

  public static func jumpPointMissing(_ marketName: String) -> DomainWarning {
    DomainWarning(
      code: "logistics.jump-point-missing",
      format:
        "%@ is in high security. Enter a jump point in the logistics settings so the own Jump Freighter can serve it.",
      arguments: [marketName],
      severity: .blocking
    )
  }

  public static func systemUnresolved() -> DomainWarning {
    DomainWarning(
      code: "logistics.self-jump-system-unresolved",
      message:
        "The solar system of a market on this route is unknown, so no own Jump Freighter route can be calculated.",
      severity: .blocking
    )
  }

  public static func pilotUnavailable() -> DomainWarning {
    DomainWarning(
      code: "logistics.self-jump-pilot-unavailable",
      message:
        "No eligible Jump Freighter pilot with fresh skills is available for the own Jump Freighter.",
      severity: .blocking
    )
  }

  public static func routeUnavailable() -> DomainWarning {
    DomainWarning(
      code: "logistics.self-jump-route-unavailable",
      message:
        "DOTLAN did not return a verifiable Jump Freighter route for this route. It stays unavailable instead of 0 ISK.",
      severity: .blocking
    )
  }

  public static func isotopePriceUnavailable() -> DomainWarning {
    DomainWarning(
      code: "logistics.self-jump-isotope-price-unavailable",
      message:
        "One of the four Main Hub isotope sell prices is unavailable, so the own Jump Freighter fuel cost stays unavailable.",
      severity: .blocking
    )
  }

  public static func unresolved() -> DomainWarning {
    DomainWarning(
      code: "logistics.self-jump-unresolved",
      message:
        "The own Jump Freighter route of this route has not been resolved yet. Recalculate to load it.",
      severity: .blocking
    )
  }
}

/// Where the own Jump Freighter starts or ends at a market (owner decision
/// 29.11.2026): the configured jump point, otherwise the market's own system
/// unless it is in high security. An unknown security status tries the
/// direct route; DOTLAN then decides.
public enum LogisticsSelfJumpEndpoint: Equatable, Sendable {
  /// Jumps from or to the named jump point; the rest is gate travel.
  case jumpPoint(String)
  /// Jumps from or to the market's own solar system; its name still has to
  /// be resolved.
  case ownSystem(Int64)
  case unavailable(DomainWarning)

  public static func decide(
    market: TradingLocationConfiguration,
    jumpPoint: LogisticsJumpPoint?,
    securityStatus: Double?
  ) -> LogisticsSelfJumpEndpoint {
    if let jumpPoint { return .jumpPoint(jumpPoint.solarSystemName) }
    guard let systemID = market.location.solarSystemID else {
      return .unavailable(LogisticsSelfJumpWarning.systemUnresolved())
    }
    if SecurityBand.resolved(
      solarSystemID: systemID,
      securityStatus: securityStatus,
      regionID: market.location.regionID
    ) == .highSecurity {
      return .unavailable(LogisticsSelfJumpWarning.jumpPointMissing(market.location.name))
    }
    return .ownSystem(systemID)
  }
}

extension TradeTransportLeg {
  /// The Trade leg for one priced route; Trade uses the same service
  /// contracts and own Jump Freighter tariffs as every other area.
  public init(pricing: LogisticsLegPricing, origin: String, destination: String) {
    switch pricing {
    case .contract(let contract):
      self = .courier(
        TradeCourierLeg(origin: origin, destination: destination, pricing: contract)
      )
    case .selfJump(let tariff):
      self = .jumpFreighter(
        TradeJumpFreighterLeg(
          origin: origin,
          destination: destination,
          costPerFlight: tariff.costPerFlight,
          usableCargoCapacityM3: tariff.usableCargoCapacityM3
        )
      )
    case .unavailable(let warning):
      self = .unavailable(code: warning.code)
    }
  }
}
