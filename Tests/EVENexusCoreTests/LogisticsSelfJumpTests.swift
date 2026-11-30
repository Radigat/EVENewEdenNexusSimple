import Foundation
import Testing

@testable import EVENexusCore

/// Logistics layout of 29.11.2026: service routes or the own Jump Freighter,
/// no Profile courier.
@Suite("Logistics: service or own jump")
struct LogisticsSelfJumpTests {
  static let jitaSystem = JumpFreighterServiceRouteSystem(
    solarSystemID: ProcurementLocation.jita.solarSystemID!,
    solarSystemName: "Jita"
  )
  static let amarrSystem = JumpFreighterServiceRouteSystem(
    solarSystemID: ProcurementLocation.amarr.solarSystemID!,
    solarSystemName: "Amarr"
  )

  static func pilot() -> JumpFreighterPilot {
    JumpFreighterPilot(
      characterID: 42,
      characterName: "Xanira",
      jumpDriveCalibrationLevel: 5,
      jumpFuelConservationLevel: 5,
      jumpFreightersLevel: 5,
      skillSource: SourceIdentity(provider: "ESI", version: "fixture")
    )
  }

  /// 10,000 isotopes per flight at an average of 500 ISK = 5M per flight.
  static func tariff(
    fuelPerFlight: Int64 = 10_000,
    capacity: Double = 300_000,
    originJumpPoint: String? = nil
  ) -> LogisticsSelfJumpTariff {
    let request = JumpRouteRequest(
      originSystemName: originJumpPoint ?? "Jita",
      destinationSystemName: "Amarr",
      hull: .ark,
      pilot: pilot()
    )
    let route = JumpRouteSnapshot(
      request: request,
      legs: [
        JumpRouteLeg(
          originSystemName: originJumpPoint ?? "Jita",
          destinationSystemName: "Amarr",
          distanceLightYears: 5,
          isotopeQuantity: fuelPerFlight
        )
      ],
      totalDistanceLightYears: 5,
      isotope: .helium,
      isotopeQuantityPerFlight: fuelPerFlight,
      isotopeVolumePerFlightM3: Double(fuelPerFlight) * 0.03,
      sourceURL: URL(string: "https://evemaps.dotlan.net/jump")!,
      source: SourceIdentity(provider: "DOTLAN", version: "fixture")
    )
    let prices = JumpFuelIsotope.allCases.map {
      JumpFuelPriceEntry(
        isotope: $0,
        unitPrice: 500,
        capturedAt: Date(timeIntervalSince1970: 0),
        source: SourceIdentity(provider: "fixture", version: "1")
      )
    }
    return LogisticsSelfJumpTariff(
      route: route,
      usableCargoCapacityM3: capacity,
      isotopePrices: prices,
      averageIsotopeUnitPrice: 500,
      originJumpPoint: originJumpPoint
    )
  }

  static func serviceRoute(rate: Double = 800, minimum: Double? = nil) -> JumpFreighterServiceRoute {
    JumpFreighterServiceRoute(
      provider: "GDSO",
      name: "Jita -> Amarr",
      pickupSystems: [jitaSystem],
      deliverySystems: [amarrSystem],
      iskPerCubicMeter: rate,
      collateralRate: 0.005,
      minimumPrice: minimum
    )
  }

  static func basis(
    routes: [JumpFreighterServiceRoute] = [],
    mainToHome: HubTransportMode? = nil,
    selfJump: LogisticsSelfJumpResolution? = nil
  ) -> ProductionBasis {
    let main = TradingLocationConfiguration(location: .jita)
    let home = TradingLocationConfiguration(location: .amarr)
    var logistics = LogisticsConfiguration(isEnabled: true)
    logistics.serviceRoutes = routes
    if let mainToHome {
      logistics.hubTransport.set(HubTransportLegSetting(leg: .mainToHome, mode: mainToHome))
    }
    if let selfJump {
      logistics.resolvedSelfJumps = [
        LogisticsSelfJumpEntry(key: .hub(.mainToHome), resolution: selfJump)
      ]
    }
    return ProductionBasis(
      tradingLocations: [main, home],
      mainTradingLocationID: main.id,
      homeTradingLocationID: home.id,
      logistics: logistics
    )
  }

  @Test
  func legacyMethodsMapToTheNewRules() throws {
    #expect(HubTransportMode(legacyMethod: .profileCourier) == .automatic)
    #expect(HubTransportMode(legacyMethod: nil) == .automatic)
    #expect(HubTransportMode(legacyMethod: .jumpFreighterService) == .serviceOnly)
    #expect(HubTransportMode(legacyMethod: .selfJump) == .selfJumpOnly)
    // A stored Profile courier leg still decodes and follows the automatic rule.
    let legacy = Data(
      #"{"leg":"mainToHome","method":"profileCourier","service":{"maximumContractVolumeM3":350000}}"#
        .utf8
    )
    let setting = try JSONDecoder().decode(HubTransportLegSetting.self, from: legacy)
    #expect(setting.effectiveMode == .automatic)
    // Legs without a stored setting are automatic, also Home ↔ Coalition.
    #expect(HubTransportConfiguration().setting(for: .homeToCoalition).effectiveMode == .automatic)
    #expect(MarketTransportSetting(marketID: UUID()).effectiveMode == .automatic)
  }

  @Test
  func automaticPrefersAMatchingServiceRoute() {
    let logistics = Self.basis(
      routes: [Self.serviceRoute()],
      selfJump: .tariff(Self.tariff())
    ).resolvedLogistics()
    guard case .contract(let pricing) = logistics.legPricing(for: .mainToHome) else {
      Issue.record("A matching service route must win in automatic mode.")
      return
    }
    #expect(pricing.route?.name == "Jita -> Amarr")
  }

  @Test
  func automaticJumpsWithoutAMatchingService() {
    let logistics = Self.basis(selfJump: .tariff(Self.tariff())).resolvedLogistics()
    guard case .selfJump(let tariff) = logistics.legPricing(for: .mainToHome) else {
      Issue.record("Without a service route the own Jump Freighter must jump.")
      return
    }
    #expect(tariff.costPerFlight == 5_000_000)
    // Unresolved and unavailable own jumps keep the leg unavailable.
    let unresolved = Self.basis().resolvedLogistics()
    guard case .unavailable(let missing) = unresolved.legPricing(for: .mainToHome) else {
      Issue.record("An unresolved own jump must stay unavailable.")
      return
    }
    #expect(missing.code == "logistics.self-jump-unresolved")
    let disabled = Self.basis(
      selfJump: .unavailable(LogisticsSelfJumpWarning.disabled())
    ).resolvedLogistics()
    guard case .unavailable(let reason) = disabled.legPricing(for: .mainToHome) else {
      Issue.record("A disabled own Jump Freighter must stay unavailable.")
      return
    }
    #expect(reason.code == "logistics.self-jump-disabled")
  }

  @Test
  func modeOverridesLimitTheWay() {
    let serviceOnly = Self.basis(
      mainToHome: .serviceOnly,
      selfJump: .tariff(Self.tariff())
    ).resolvedLogistics()
    guard case .unavailable(let warning) = serviceOnly.legPricing(for: .mainToHome) else {
      Issue.record("Service only must not fall back to the own Jump Freighter.")
      return
    }
    #expect(warning.code == "logistics.jf-service-route-missing")
    let jumpOnly = Self.basis(
      routes: [Self.serviceRoute()],
      mainToHome: .selfJumpOnly,
      selfJump: .tariff(Self.tariff())
    ).resolvedLogistics()
    guard case .selfJump = jumpOnly.legPricing(for: .mainToHome) else {
      Issue.record("Self jump only must ignore matching service routes.")
      return
    }
  }

  @Test
  func requirementsListOnlyRoutesThatNeedTheOwnJump() {
    let withService = Self.basis(routes: [Self.serviceRoute()])
    let keys = withService.selfJumpRequirements()
    #expect(!keys.contains(.hub(.mainToHome)))
    #expect(keys.contains(.hub(.homeToMain)))
    let serviceOnly = Self.basis(mainToHome: .serviceOnly)
    #expect(!serviceOnly.selfJumpRequirements().contains(.hub(.mainToHome)))
    // Without a Coalition Hub there is no Home ↔ Coalition route.
    #expect(!keys.contains(.hub(.homeToCoalition)))
  }

  @Test
  func tariffChargesFullLoadSharesAndStartedFlights() throws {
    let tariff = Self.tariff()
    // 5M per flight for 300,000 m³: 1,000 m³ = 1/300 of a flight.
    #expect(abs(try #require(tariff.unitCharge(volume: 1_000)) - 5_000_000 / 300.0) < 0.001)
    #expect(tariff.unitCharge(volume: 400_000) == nil)
    // 700 units of 1,000 m³: 300 per flight, three started flights.
    #expect(tariff.charge(quantity: 700, unitVolume: 1_000) == 15_000_000)
    let result = JumpFreighterLogisticsCalculator.calculate(
      tariff: tariff,
      cargo: [
        LogisticsCargoItem(
          typeID: 34,
          quantity: 700,
          collateral: 1,
          packagedVolumePerUnit: 1_000,
          name: "Fixture"
        )
      ]
    )
    #expect(result.status == .calculated)
    #expect(result.breakdown?.flights.count == 3)
    #expect(result.breakdown?.totalCost == 15_000_000)
    let oversized = JumpFreighterLogisticsCalculator.calculate(
      tariff: tariff,
      cargo: [
        LogisticsCargoItem(
          typeID: 35,
          quantity: 1,
          collateral: 1,
          packagedVolumePerUnit: 400_000
        )
      ]
    )
    #expect(oversized.status == .manualTransferRequired)
    #expect(
      LogisticsCostCalculator.manualTransferWarningCodes.contains(
        "jump-freighter.single-item-volume-exceeded"
      )
    )
  }

  @Test
  func layoutMigrationMovesFallbackPricesAndProfiles() throws {
    let main = TradingLocationConfiguration(location: .jita)
    let home = TradingLocationConfiguration(location: .amarr)
    let dodixie = TradingLocationConfiguration(location: .dodixie)
    var logistics = LogisticsConfiguration(isEnabled: true, iskPerCubicMeter: 900)
    let profile = JumpRouteProfile(
      name: "Jita gate",
      waypoints: [
        JumpRouteWaypoint(solarSystemID: 30_002_813, solarSystemName: "Tama")
      ]
    )
    logistics.jumpFreighter.routeProfiles = [profile]
    logistics.hubTransport.set(
      HubTransportLegSetting(
        leg: .mainToHome,
        method: .jumpFreighterService,
        service: JumpFreighterServiceRate(iskPerCubicMeter: 700, collateralRate: 0.01)
      )
    )
    logistics.hubTransport.set(
      HubTransportLegSetting(leg: .homeToMain, method: .selfJump, jumpRouteProfileID: profile.id)
    )
    logistics.setMarketRoute(
      MarketTransportSetting(
        marketID: dodixie.id,
        method: .jumpFreighterService,
        service: JumpFreighterServiceRate(iskPerCubicMeter: 300, collateralRate: 0.02)
      )
    )
    var basis = ProductionBasis(
      tradingLocations: [main, home, dodixie],
      mainTradingLocationID: main.id,
      homeTradingLocationID: home.id,
      comparisonTradingLocationIDs: [dodixie.id],
      logistics: logistics
    )
    let names: [Int64: String] = [
      try #require(ProcurementLocation.jita.solarSystemID): "Jita",
      try #require(ProcurementLocation.amarr.solarSystemID): "Amarr",
      try #require(ProcurementLocation.dodixie.solarSystemID): "Dodixie",
    ]
    let changed = basis.migrateLogisticsLayout(systemNames: names)
    #expect(changed)
    #expect(basis.logistics.serviceRoutes.count == 2)
    let converted = try #require(
      basis.logistics.serviceRoutes.first { $0.name == "Main → Home (übernommen)" }
    )
    #expect(converted.formula == .sumOfVolumeAndCollateral)
    #expect(converted.minimumPrice == nil)
    #expect(converted.pickupSystems.map(\.solarSystemName) == ["Jita"])
    #expect(converted.deliverySystems.map(\.solarSystemName) == ["Amarr"])
    #expect(!basis.logistics.transportSetting(for: .mainToHome).service.isComplete)
    #expect(basis.logistics.transportSetting(for: .mainToHome).effectiveMode == .serviceOnly)
    #expect(basis.logistics.jumpPoint(for: main.id)?.solarSystemName == "Tama")
    #expect(!basis.logistics.marketRoute(for: dodixie.id).service.isComplete)
    // The converted route prices the leg exactly like the fallback did.
    let pricing = basis.resolvedLogistics().legPricing(for: .mainToHome)
    guard case .contract(let contract) = pricing else {
      Issue.record("The converted route must price Main → Home.")
      return
    }
    let legs = LogisticsCostCalculator.calculateLegs(
      kind: .inboundMaterials,
      origin: "Jita",
      destination: "Amarr",
      cargo: [
        LogisticsCargoItem(
          typeID: 34,
          quantity: 1,
          collateral: 1_000_000,
          packagedVolumePerUnit: 10
        )
      ],
      pricing: contract
    ).legs
    #expect(legs.map(\.roundedCharge) == [17_000])
    // A second run changes nothing.
    let changedAgain = basis.migrateLogisticsLayout(systemNames: names)
    #expect(!changedAgain)
    #expect(basis.logistics.serviceRoutes.count == 2)
  }

  @Test
  func migrationKeepsFallbacksWithoutSystemNames() {
    let main = TradingLocationConfiguration(location: .jita)
    let home = TradingLocationConfiguration(location: .amarr)
    var logistics = LogisticsConfiguration(isEnabled: true)
    logistics.hubTransport.set(
      HubTransportLegSetting(
        leg: .mainToHome,
        method: .jumpFreighterService,
        service: JumpFreighterServiceRate(iskPerCubicMeter: 700, collateralRate: 0.01)
      )
    )
    var basis = ProductionBasis(
      tradingLocations: [main, home],
      mainTradingLocationID: main.id,
      homeTradingLocationID: home.id,
      logistics: logistics
    )
    basis.migrateLogisticsLayout(systemNames: [:])
    #expect(basis.logistics.serviceRoutes.isEmpty)
    #expect(basis.logistics.transportSetting(for: .mainToHome).service.isComplete)
  }

  @Test
  func jumpPointsAndResolvedRoutesRoundTrip() throws {
    var logistics = LogisticsConfiguration()
    let marketID = UUID()
    let tariff = Self.tariff()
    logistics.setJumpPoint(
      LogisticsJumpPoint(tradingLocationID: marketID, solarSystemID: 30_002_813, solarSystemName: "Tama"),
      for: marketID
    )
    logistics.resolvedSelfJumps = [
      LogisticsSelfJumpEntry(key: .market(marketID), resolution: .tariff(tariff)),
      LogisticsSelfJumpEntry(
        key: .hub(.homeToMain),
        resolution: .unavailable(LogisticsSelfJumpWarning.jumpPointMissing("Jita"))
      ),
    ]
    let decoded = try JSONDecoder().decode(
      LogisticsConfiguration.self,
      from: JSONEncoder().encode(logistics)
    )
    #expect(decoded.jumpPoint(for: marketID)?.solarSystemName == "Tama")
    #expect(decoded.selfJumpResolution(for: .market(marketID)) == .tariff(tariff))
    guard case .unavailable(let warning)? = decoded.selfJumpResolution(for: .hub(.homeToMain))
    else {
      Issue.record("The unavailable resolution must survive a saved scan.")
      return
    }
    #expect(warning.code == "logistics.jump-point-missing")
  }
}
