import Foundation
import Testing

@testable import EVENexusCore

@Suite("Jump Freighter service routes")
struct JumpFreighterServiceRouteTests {
  private static let jita = JumpFreighterServiceRouteSystem(
    solarSystemID: ProcurementLocation.jita.solarSystemID!,
    solarSystemName: "Jita"
  )
  private static let amarr = JumpFreighterServiceRouteSystem(
    solarSystemID: ProcurementLocation.amarr.solarSystemID!,
    solarSystemName: "Amarr"
  )
  private static let coalitionSystem = JumpFreighterServiceRouteSystem(
    solarSystemID: 30_000_002,
    solarSystemName: "UALX-3"
  )

  /// GDSO-like route Jita ↔ Amarr: 800 ISK/m³ or 0.5 %, minimum 5M, rush 200M.
  private static func gdsoRoute(
    name: String = "Jita <-> Amarr",
    rate: Double = 800,
    minimumPrice: Double? = 5_000_000,
    rushFee: Double? = 200_000_000,
    maximumCollateral: Double? = 100_000_000_000,
    formula: JumpFreighterServiceFormula = .higherOfVolumeOrCollateral,
    isActive: Bool = true,
    group: String = "1: Tenerifis"
  ) -> JumpFreighterServiceRoute {
    JumpFreighterServiceRoute(
      provider: "GDSO",
      group: group,
      name: name,
      isActive: isActive,
      pickupSystems: [jita, amarr],
      deliverySystems: [jita, amarr],
      iskPerCubicMeter: rate,
      collateralRate: 0.005,
      formula: formula,
      maximumCollateral: maximumCollateral,
      minimumPrice: minimumPrice,
      rushFee: rushFee
    )
  }

  private static func basis(
    routes: [JumpFreighterServiceRoute],
    mainToHome: HubTransportLegSetting? = HubTransportLegSetting(
      leg: .mainToHome,
      method: .jumpFreighterService
    ),
    chargeMode: LogisticsContractChargeMode = .singleContract,
    coalitionSystemID: Int64? = 30_000_002
  ) -> ProductionBasis {
    let main = TradingLocationConfiguration(location: .jita)
    let home = TradingLocationConfiguration(location: .amarr)
    let coalition = TradingLocationConfiguration(
      location: ProcurementLocation(
        id: "structure:1040000000001",
        name: "Coalition Keepstar",
        locationID: 1_040_000_000_001,
        kind: .playerStructure,
        solarSystemID: coalitionSystemID,
        regionID: 10_000_001
      )
    )
    var logistics = LogisticsConfiguration(isEnabled: true, iskPerCubicMeter: 900)
    logistics.serviceRoutes = routes
    logistics.contractChargeMode = chargeMode
    if let mainToHome { logistics.hubTransport.set(mainToHome) }
    return ProductionBasis(
      tradingLocations: [main, home, coalition],
      mainTradingLocationID: main.id,
      homeTradingLocationID: home.id,
      coalitionTradingLocationID: coalition.id,
      logistics: logistics
    )
  }

  private static func cargo(
    volume: Double,
    collateral: Double,
    quantity: Int64 = 1
  ) -> [LogisticsCargoItem] {
    [
      LogisticsCargoItem(
        typeID: 34,
        quantity: quantity,
        collateral: collateral,
        packagedVolumePerUnit: volume / Double(quantity),
        name: "Tritanium"
      )
    ]
  }

  private static func price(
    _ pricing: LogisticsLegPricing,
    volume: Double,
    collateral: Double,
    quantity: Int64 = 1
  ) -> (legs: [LogisticsCostLeg], warnings: [DomainWarning])? {
    guard case .contract(let contract) = pricing else { return nil }
    return LogisticsCostCalculator.calculateLegs(
      kind: .inboundMaterials,
      origin: "Jita",
      destination: "Amarr",
      cargo: cargo(volume: volume, collateral: collateral, quantity: quantity),
      pricing: contract
    )
  }

  @Test
  func olderSettingsDecodeWithoutRoutesAndKeepTheirRule() throws {
    let legacy = Data(
      #"{"isEnabled":true,"iskPerCubicMeter":900,"hubTransport":{"legSettings":[{"leg":"mainToHome","method":"jumpFreighterService","service":{"iskPerCubicMeter":800,"collateralRate":0.01,"maximumContractVolumeM3":350000}}],"mainToCoalitionRouting":"viaHome","coalitionToMainRouting":"viaHome"}}"#
        .utf8
    )
    let configuration = try JSONDecoder().decode(LogisticsConfiguration.self, from: legacy)
    #expect(configuration.serviceRoutes.isEmpty)
    #expect(configuration.contractChargeMode == .singleContract)
    #expect(configuration.resolvedHubSystems == nil)
    #expect(!configuration.transportSetting(for: .mainToHome).rushRequested)
    // The fallback prices still add volume and collateral without rounding
    // and without a minimum: 10 m³ × 800 + 1 % of 1,000,000.
    let result = try #require(
      Self.price(
        configuration.legPricing(for: .mainToHome),
        volume: 10,
        collateral: 1_000_000
      )
    )
    #expect(result.legs.map(\.roundedCharge) == [18_000])
    #expect(result.legs.first?.route == nil)
    #expect(result.legs.first?.minimumPrice == nil)
    // A setting without rush does not write the new key.
    let encoded = String(
      decoding: try JSONEncoder().encode(
        HubTransportLegSetting(leg: .mainToHome, method: .jumpFreighterService)
      ),
      as: UTF8.self
    )
    #expect(!encoded.contains("usesRush"))
  }

  @Test
  func routeAppliesTheHigherChargeThenTheMinimumPrice() throws {
    let logistics = Self.basis(routes: [Self.gdsoRoute()]).resolvedLogistics()
    let pricing = logistics.legPricing(for: .mainToHome)
    // 1,000 m³ × 800 = 800,000 beats 0.5 % of 100M = 500,000, but the
    // minimum price of 5M sets the contract.
    let small = try #require(Self.price(pricing, volume: 1_000, collateral: 100_000_000))
    let leg = try #require(small.legs.first)
    #expect(leg.volumeCharge == 800_000)
    #expect(leg.collateralCharge == 500_000)
    #expect(leg.chargedBy == .minimumPrice)
    #expect(leg.minimumPrice == 5_000_000)
    #expect(leg.roundedCharge == 5_000_000)
    #expect(leg.route?.name == "Jita <-> Amarr")
    #expect(leg.route?.provider == "GDSO")
    // 10,000 m³ × 800 = 8M is above the minimum and is not rounded.
    let large = try #require(Self.price(pricing, volume: 10_000, collateral: 100_000_000))
    #expect(large.legs.map(\.roundedCharge) == [8_000_000])
    #expect(large.legs.first?.chargedBy == .volume)
    #expect(large.legs.first?.minimumPrice == nil)
  }

  @Test
  func sumFormulaAddsVolumeAndCollateral() throws {
    let logistics = Self.basis(
      routes: [Self.gdsoRoute(minimumPrice: nil, formula: .sumOfVolumeAndCollateral)]
    ).resolvedLogistics()
    let result = try #require(
      Self.price(
        logistics.legPricing(for: .mainToHome),
        volume: 1_000,
        collateral: 100_000_000
      )
    )
    #expect(result.legs.map(\.roundedCharge) == [1_300_000])
  }

  @Test
  func bundledFreightDropsMinimumAndCourierRoundingButKeepsRush() throws {
    var rushLeg = HubTransportLegSetting(leg: .mainToHome, method: .jumpFreighterService)
    rushLeg.usesRush = true
    let bundled = Self.basis(
      routes: [Self.gdsoRoute()],
      mainToHome: rushLeg,
      chargeMode: .bundledShare
    ).resolvedLogistics()
    let rush = try #require(
      Self.price(bundled.legPricing(for: .mainToHome), volume: 1_000, collateral: 100_000_000)
    )
    // Proportional 800,000 plus the full 200M rush fee.
    #expect(rush.legs.map(\.roundedCharge) == [200_800_000])
    #expect(rush.legs.first?.rushCharge == 200_000_000)
    #expect(rush.legs.first?.minimumPrice == nil)

    // The Profile courier rounds single contracts only.
    var courier = LogisticsConfiguration(isEnabled: true, iskPerCubicMeter: 800)
    let single = try #require(
      Self.price(courier.legPricing(for: .mainToHome), volume: 10, collateral: 1_000)
    )
    #expect(single.legs.map(\.roundedCharge) == [1_000_000])
    courier.contractChargeMode = .bundledShare
    let share = try #require(
      Self.price(courier.legPricing(for: .mainToHome), volume: 10, collateral: 1_000)
    )
    #expect(share.legs.map(\.roundedCharge) == [8_000])
    // The per-plan override reaches the pricing through the resolved basis.
    let planned = Self.basis(routes: [Self.gdsoRoute()])
      .resolvedLogistics(chargeMode: .bundledShare)
    let plannedShare = try #require(
      Self.price(planned.legPricing(for: .mainToHome), volume: 1_000, collateral: 100_000_000)
    )
    #expect(plannedShare.legs.map(\.roundedCharge) == [800_000])
  }

  @Test
  func cheapestMatchingRouteWinsAndTiesKeepDisplayOrder() throws {
    let expensive = Self.gdsoRoute(name: "A expensive", rate: 800, minimumPrice: 5_000_000)
    let cheap = Self.gdsoRoute(name: "B cheap", rate: 700, minimumPrice: 1_000_000)
    let logistics = Self.basis(routes: [expensive, cheap]).resolvedLogistics()
    let pricing = logistics.legPricing(for: .mainToHome)
    guard case .contract(let contract) = pricing else {
      Issue.record("Two matching routes must price the leg.")
      return
    }
    #expect(contract.candidates.map { $0.route?.name } == ["A expensive", "B cheap"])
    let small = try #require(Self.price(pricing, volume: 1_000, collateral: 100_000_000))
    #expect(small.legs.first?.route?.name == "B cheap")
    #expect(small.legs.map(\.roundedCharge) == [1_000_000])

    let twin = Self.gdsoRoute(name: "A twin")
    let tie = Self.basis(routes: [Self.gdsoRoute(name: "B twin"), twin]).resolvedLogistics()
    let tied = try #require(
      Self.price(tie.legPricing(for: .mainToHome), volume: 1_000, collateral: 100_000_000)
    )
    #expect(tied.legs.first?.route?.name == "A twin")
  }

  @Test
  func matchingFollowsDirectionActivityAndRush() throws {
    // One-way route Jita → Amarr does not serve Amarr → Jita.
    var oneWay = Self.gdsoRoute()
    oneWay.pickupSystems = [Self.jita]
    oneWay.deliverySystems = [Self.amarr]
    let basis = Self.basis(
      routes: [oneWay],
      mainToHome: nil
    )
    var logistics = basis.resolvedLogistics()
    logistics.hubTransport.set(
      HubTransportLegSetting(leg: .homeToMain, method: .jumpFreighterService)
    )
    guard case .unavailable(let back) = logistics.legPricing(for: .homeToMain) else {
      Issue.record("A one-way route must not serve the opposite direction.")
      return
    }
    #expect(back.code == "logistics.jf-service-route-missing")

    // An inactive route is ignored.
    let inactive = Self.basis(routes: [Self.gdsoRoute(isActive: false)]).resolvedLogistics()
    guard case .unavailable(let missing) = inactive.legPricing(for: .mainToHome) else {
      Issue.record("An inactive route must not price a leg.")
      return
    }
    #expect(missing.code == "logistics.jf-service-rate-missing")

    // Rush excludes a route without rush; complete fallback prices apply
    // without rush and say so.
    var rushLeg = HubTransportLegSetting(
      leg: .mainToHome,
      method: .jumpFreighterService,
      service: JumpFreighterServiceRate(iskPerCubicMeter: 500, collateralRate: 0.01)
    )
    rushLeg.usesRush = true
    let noRush = Self.basis(routes: [Self.gdsoRoute(rushFee: nil)], mainToHome: rushLeg)
      .resolvedLogistics()
    let fallback = try #require(
      Self.price(noRush.legPricing(for: .mainToHome), volume: 10, collateral: 1_000_000)
    )
    #expect(fallback.legs.map(\.roundedCharge) == [15_000])
    #expect(fallback.legs.first?.route == nil)
    #expect(fallback.warnings.map(\.code) == ["logistics.jf-service-fallback-without-rush"])

    var rushWithoutFallback = HubTransportLegSetting(
      leg: .mainToHome,
      method: .jumpFreighterService
    )
    rushWithoutFallback.usesRush = true
    let blocked = Self.basis(
      routes: [Self.gdsoRoute(rushFee: nil)],
      mainToHome: rushWithoutFallback
    ).resolvedLogistics()
    guard case .unavailable(let rushMissing) = blocked.legPricing(for: .mainToHome) else {
      Issue.record("Rush without a rush route and without fallback stays unavailable.")
      return
    }
    #expect(rushMissing.code == "logistics.jf-service-rush-route-missing")
  }

  @Test
  func unresolvedHubSystemsMatchNoRoute() {
    // Not resolved through the Production Basis.
    let unresolved = Self.basis(routes: [Self.gdsoRoute()]).logistics
    guard case .unavailable(let warning) = unresolved.legPricing(for: .mainToHome) else {
      Issue.record("Without hub systems no route may match.")
      return
    }
    #expect(warning.code == "logistics.jf-service-hub-system-unknown")

    // A coalition hub without a solar system.
    let route = JumpFreighterServiceRoute(
      name: "Amarr <-> UALX-3",
      pickupSystems: [Self.amarr, Self.coalitionSystem],
      deliverySystems: [Self.amarr, Self.coalitionSystem],
      iskPerCubicMeter: 450,
      collateralRate: 0.005
    )
    var logistics = Self.basis(routes: [route], coalitionSystemID: nil).resolvedLogistics()
    logistics.hubTransport.set(
      HubTransportLegSetting(leg: .homeToCoalition, method: .jumpFreighterService)
    )
    guard case .unavailable(let coalition) = logistics.legPricing(for: .homeToCoalition)
    else {
      Issue.record("An unknown hub system must keep the leg unavailable.")
      return
    }
    #expect(coalition.code == "logistics.jf-service-hub-system-unknown")
  }

  @Test
  func comparisonMarketsMatchRoutesToTheHomeHub() throws {
    let dodixie = TradingLocationConfiguration(location: .dodixie)
    var basis = Self.basis(routes: [])
    basis.tradingLocations.append(dodixie)
    basis.comparisonTradingLocationIDs = [dodixie.id]
    let route = JumpFreighterServiceRoute(
      name: "Dodixie -> Amarr",
      pickupSystems: [
        JumpFreighterServiceRouteSystem(
          solarSystemID: try #require(ProcurementLocation.dodixie.solarSystemID),
          solarSystemName: "Dodixie"
        )
      ],
      deliverySystems: [Self.amarr],
      iskPerCubicMeter: 300,
      collateralRate: 0.01,
      minimumPrice: 2_000_000
    )
    basis.logistics.serviceRoutes = [route]
    basis.logistics.setMarketRoute(
      MarketTransportSetting(marketID: dodixie.id, method: .jumpFreighterService)
    )
    let logistics = basis.resolvedLogistics()
    #expect(logistics.resolvedHubSystems?.markets[dodixie.id] == ProcurementLocation.dodixie.solarSystemID)
    let result = try #require(
      Self.price(
        logistics.marketRoutePricing(marketID: dodixie.id),
        volume: 100,
        collateral: 10_000_000
      )
    )
    #expect(result.legs.map(\.roundedCharge) == [2_000_000])
    #expect(result.legs.first?.route?.name == "Dodixie -> Amarr")
  }

  @Test
  func cargoSplitsByCollateralAndBlocksAnOversizedUnit() throws {
    let logistics = Self.basis(
      routes: [Self.gdsoRoute(minimumPrice: nil, maximumCollateral: 100_000_000)]
    ).resolvedLogistics()
    let pricing = logistics.legPricing(for: .mainToHome)
    // Three units of 60M each: 100M per contract allows one unit each.
    let split = try #require(
      Self.price(pricing, volume: 30, collateral: 180_000_000, quantity: 3)
    )
    #expect(split.legs.count == 3)
    #expect(split.legs.allSatisfy { $0.collateral == 60_000_000 })
    #expect(split.warnings.contains { $0.code == "logistics.contracts-split" })
    // One unit of 150M exceeds the limit and needs a manual transfer.
    let oversized = try #require(
      Self.price(pricing, volume: 10, collateral: 150_000_000)
    )
    #expect(oversized.legs.isEmpty)
    #expect(
      oversized.warnings.map(\.code) == ["logistics.single-item-collateral-exceeded"]
    )
  }

  @Test
  func volumeOnlyPackingStaysAsBefore() {
    // Without a collateral limit the packing equals the earlier rule.
    let result = LogisticsCostCalculator.calculateLegs(
      kind: .inboundMaterials,
      origin: "Jita",
      destination: "Amarr",
      cargo: [
        LogisticsCargoItem(
          typeID: 1,
          quantity: 5,
          collateral: 5_000,
          packagedVolumePerUnit: 100_000
        ),
        LogisticsCargoItem(typeID: 2, quantity: 3, collateral: 30, packagedVolumePerUnit: 0),
      ],
      iskPerCubicMeter: 1,
      maximumContractVolumeM3: 350_000
    )
    #expect(result.legs.map(\.cargoVolumeM3) == [300_000, 200_000])
    #expect(result.legs.map(\.roundedCharge) == [1_000_000, 1_000_000])
    #expect(result.legs.first?.cargoItems.map(\.typeID) == [1, 2])
  }

  @Test
  func unitEstimateUsesTheCheapestShareWithoutMinimumOrRush() throws {
    var rushLeg = HubTransportLegSetting(leg: .mainToHome, method: .jumpFreighterService)
    rushLeg.usesRush = true
    let logistics = Self.basis(
      routes: [
        Self.gdsoRoute(name: "A", rate: 800),
        Self.gdsoRoute(name: "B", rate: 400, formula: .sumOfVolumeAndCollateral),
      ],
      mainToHome: rushLeg
    ).resolvedLogistics()
    guard case .contract(let pricing) = logistics.legPricing(for: .mainToHome) else {
      Issue.record("Matching routes must price the leg.")
      return
    }
    // A: max(10 × 800, 0.5 % × 100,000) = 8,000; B: 4,000 + 500 = 4,500.
    #expect(pricing.cheapestUnitCharge(volume: 10, collateral: 100_000) == 4_500)
    let estimate = LogisticsCostCalculator.calculateLegs(
      kind: .inboundMaterials,
      origin: "Jita",
      destination: "Amarr",
      cargo: Self.cargo(volume: 10, collateral: 100_000),
      pricing: pricing.unitEstimate
    )
    #expect(estimate.legs.map(\.unroundedCharge) == [4_500])
    #expect(estimate.legs.map(\.roundedCharge) == [4_500])
  }

  @Test
  func calculatorQuotesLikeTheProvider() throws {
    let route = Self.gdsoRoute()
    let quote = JumpFreighterServiceQuote.quote(
      route: route,
      volumeM3: 1_000,
      collateral: 100_000_000,
      usesRush: false,
      chargeMode: .singleContract
    )
    #expect(quote.total == 5_000_000)
    #expect(quote.contracts.first?.minimumApplied == true)
    #expect(quote.issues.isEmpty)
    let rush = JumpFreighterServiceQuote.quote(
      route: route,
      volumeM3: 1_000,
      collateral: 100_000_000,
      usesRush: true,
      chargeMode: .singleContract
    )
    #expect(rush.total == 205_000_000)
    let share = JumpFreighterServiceQuote.quote(
      route: route,
      volumeM3: 1_000,
      collateral: 100_000_000,
      usesRush: false,
      chargeMode: .bundledShare
    )
    #expect(share.total == 800_000)
    // 700,000 m³ needs two contracts of 350,000 m³ at 280M each.
    let large = JumpFreighterServiceQuote.quote(
      route: route,
      volumeM3: 700_000,
      collateral: 1_000_000_000,
      usesRush: false,
      chargeMode: .singleContract
    )
    #expect(large.contracts.count == 2)
    #expect(large.total == 560_000_000)
    #expect(large.issues == [.exceedsMaximumVolume(350_000)])
    let noRush = JumpFreighterServiceQuote.quote(
      route: Self.gdsoRoute(rushFee: nil),
      volumeM3: 1,
      collateral: 1,
      usesRush: true,
      chargeMode: .singleContract
    )
    #expect(noRush.issues == [.rushUnavailable])
    #expect(noRush.total == nil)
  }

  @Test
  func tradeQuotesUseTheRouteMinimumButTilesOnlyTheShare() throws {
    let pricing = try #require(
      Self.gdsoRoute().pricing(usesRush: false, chargeMode: .singleContract)
    )
    let transport = TradeTransportBasis(legs: [
      .courier(TradeCourierLeg(origin: "Jita", destination: "Amarr", pricing: pricing))
    ])
    // Tile per unit: max(10 m³ × 800, 0.5 % × 1M) = 8,000 without the minimum.
    let perUnit = TradeCalculator.transportPerUnit(
      packagedVolume: 10,
      collateral: 1_000_000,
      transport: transport
    )
    #expect(perUnit.cost == 8_000)
    // Quantity quote: 3 units = 24,000, raised to the 5M minimum.
    let quote = TradeCalculator.transportQuote(
      typeID: 34,
      name: "Fixture",
      quantity: 3,
      packagedVolumePerUnit: 10,
      unitCollateral: 1_000_000,
      transport: transport
    )
    #expect(quote.total == 5_000_000)
    let bundled = TradeTransportBasis(legs: [
      .courier(
        TradeCourierLeg(
          origin: "Jita",
          destination: "Amarr",
          pricing: pricing.withChargeMode(.bundledShare)
        )
      )
    ])
    let share = TradeCalculator.transportQuote(
      typeID: 34,
      name: "Fixture",
      quantity: 3,
      packagedVolumePerUnit: 10,
      unitCollateral: 1_000_000,
      transport: bundled
    )
    #expect(share.total == 24_000)
  }

  @Test
  func routesRoundTripThroughTheProductionBasis() throws {
    let basis = Self.basis(routes: [Self.gdsoRoute()], chargeMode: .bundledShare)
    let data = try JSONEncoder().encode(basis)
    let decoded = try JSONDecoder().decode(ProductionBasis.self, from: data)
    #expect(decoded.logistics.serviceRoutes == basis.logistics.serviceRoutes)
    #expect(decoded.logistics.contractChargeMode == .bundledShare)
    #expect(decoded.logistics.resolvedHubSystems == nil)
    let resolved = decoded.resolvedLogistics()
    #expect(resolved.resolvedHubSystems?.main == ProcurementLocation.jita.solarSystemID)
    #expect(resolved.resolvedHubSystems?.home == ProcurementLocation.amarr.solarSystemID)
    #expect(resolved.resolvedHubSystems?.coalition == 30_000_002)
  }
}
