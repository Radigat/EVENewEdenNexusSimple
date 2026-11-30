import Foundation

@testable import EVENexusCore

/// The Profile courier was removed on 29.11.2026 (owner decision). Tests
/// that priced transport with it now use an equivalent Jump Freighter
/// service route: the higher of volume × rate and 0.5 % of the collateral,
/// without minimum price and without the former 1,000,000 ISK rounding.
enum LogisticsTestSupport {
  /// Fixture solar system of a Home Hub that tests knew only by name.
  static let homeSystemID: Int64 = 30_000_777
  static let courierCollateralRate = 0.005

  static func courierRoute(
    rate: Double,
    from originSystemID: Int64,
    _ originName: String,
    to destinationSystemID: Int64,
    _ destinationName: String,
    maximumContractVolumeM3: Double = LogisticsConfiguration.defaultMaximumContractVolumeM3,
    collateralRate: Double = courierCollateralRate,
    formula: JumpFreighterServiceFormula = .higherOfVolumeOrCollateral
  ) -> JumpFreighterServiceRoute {
    let origin = JumpFreighterServiceRouteSystem(
      solarSystemID: originSystemID,
      solarSystemName: originName
    )
    let destination = JumpFreighterServiceRouteSystem(
      solarSystemID: destinationSystemID,
      solarSystemName: destinationName
    )
    return JumpFreighterServiceRoute(
      provider: "Fixture courier",
      name: "\(originName) <-> \(destinationName)",
      pickupSystems: [origin, destination],
      deliverySystems: [origin, destination],
      iskPerCubicMeter: rate,
      collateralRate: collateralRate,
      formula: formula,
      maximumContractVolumeM3: maximumContractVolumeM3
    )
  }

  /// `basis` with Main and Home trading locations (Home keeps the
  /// production-location name) and courier-equivalent service routes from
  /// the Main Hub and every comparison market to the Home Hub.
  static func withCourierEquivalent(
    _ basis: ProductionBasis?
  ) -> ProductionBasis? {
    basis.map { withCourierEquivalent($0) }
  }

  static func withCourierEquivalent(
    _ basis: ProductionBasis,
    rate: Double? = nil,
    main: ProcurementLocation = .jita,
    collateralRate: Double = courierCollateralRate,
    formula: JumpFreighterServiceFormula = .higherOfVolumeOrCollateral
  ) -> ProductionBasis {
    var basis = basis
    guard basis.logistics.isEnabled,
      let rate = rate ?? basis.logistics.iskPerCubicMeter
    else { return basis }
    if basis.mainTradingLocation == nil {
      let configuration = TradingLocationConfiguration(location: main)
      basis.tradingLocations.append(configuration)
      basis.mainTradingLocationID = configuration.id
    }
    if basis.homeTradingLocation == nil {
      let home = ProcurementLocation(
        id: "fixture:home",
        name: basis.logistics.productionLocationName,
        kind: .playerStructure,
        solarSystemID: homeSystemID
      )
      let configuration = TradingLocationConfiguration(location: home)
      basis.tradingLocations.append(configuration)
      basis.homeTradingLocationID = configuration.id
    }
    guard let mainSystem = basis.mainTradingLocation?.location.solarSystemID,
      let homeSystem = basis.homeTradingLocation?.location.solarSystemID
    else { return basis }
    let maximum = basis.logistics.maximumContractVolumeM3
    basis.logistics.serviceRoutes.append(
      courierRoute(
        rate: rate,
        from: mainSystem,
        "Main",
        to: homeSystem,
        "Home",
        maximumContractVolumeM3: maximum,
        collateralRate: collateralRate,
        formula: formula
      )
    )
    if let coalitionSystem = basis.coalitionTradingLocation?.location.solarSystemID {
      basis.logistics.serviceRoutes.append(
        courierRoute(
          rate: rate,
          from: homeSystem,
          "Home",
          to: coalitionSystem,
          "Coalition",
          maximumContractVolumeM3: maximum,
          collateralRate: collateralRate,
          formula: formula
        )
      )
    }
    for market in basis.comparisonPurchaseLocations {
      guard let system = market.location.solarSystemID else { continue }
      basis.logistics.serviceRoutes.append(
        courierRoute(
          rate: rate,
          from: system,
          market.location.name,
          to: homeSystem,
          "Home",
          maximumContractVolumeM3: maximum,
          collateralRate: collateralRate,
          formula: formula
        )
      )
    }
    return basis
  }

  /// A resolved own Jump Freighter tariff along `route`; the average isotope
  /// price is the arithmetic mean of `isotopePrices` (helium, hydrogen,
  /// nitrogen, oxygen).
  static func selfJumpTariff(
    route: JumpRouteSnapshot,
    usableCargoCapacityM3: Double,
    isotopePrices: [Double]
  ) -> LogisticsSelfJumpTariff {
    let entries = zip(JumpFuelIsotope.allCases, isotopePrices).map {
      JumpFuelPriceEntry(
        isotope: $0.0,
        unitPrice: $0.1,
        capturedAt: Date(timeIntervalSince1970: 0),
        source: SourceIdentity(provider: "fixture", version: "1")
      )
    }
    return LogisticsSelfJumpTariff(
      route: route,
      usableCargoCapacityM3: usableCargoCapacityM3,
      isotopePrices: entries,
      averageIsotopeUnitPrice: isotopePrices.reduce(0, +) / Double(max(1, isotopePrices.count))
    )
  }

  /// `basis` whose `leg` only uses the own Jump Freighter with `tariff`, as
  /// the runtime resolves it before a calculation.
  static func withSelfJump(
    _ basis: ProductionBasis,
    leg: HubTransportLeg,
    tariff: LogisticsSelfJumpTariff
  ) -> ProductionBasis {
    var basis = basis
    basis.logistics.hubTransport.set(HubTransportLegSetting(leg: leg, mode: .selfJumpOnly))
    var entries = basis.logistics.resolvedSelfJumps ?? []
    entries.removeAll { $0.key == .hub(leg) }
    entries.append(LogisticsSelfJumpEntry(key: .hub(leg), resolution: .tariff(tariff)))
    basis.logistics.resolvedSelfJumps = entries
    return basis
  }

  /// A logistics configuration with courier-equivalent routes between known
  /// hub systems, for code that prices without a Production Basis.
  static func resolved(
    _ logistics: LogisticsConfiguration,
    hubs: LogisticsHubSystems
  ) -> LogisticsConfiguration {
    var logistics = logistics
    logistics.resolvedHubSystems = hubs
    return logistics
  }
}
