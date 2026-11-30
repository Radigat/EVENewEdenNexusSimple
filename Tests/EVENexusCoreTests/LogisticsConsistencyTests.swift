import Foundation
import Testing

@testable import EVENexusCore

/// Logistics check of 29.11.2026: one cargo on one route costs the same in
/// the Planner, the Hub opportunities, the Reactions and Trade, whether a
/// service route or the own Jump Freighter carries it.
@Suite("Logistics: same cargo, same cost in every area")
struct LogisticsConsistencyTests {
  static let productTypeID: Int64 = 71
  static let cargoTypeID: Int64 = 72
  static let cargoName = "Consistency Cargo"
  /// 100 units × 1 m³, bought at 10 ISK each: 100 m³ and 1,000 ISK collateral.
  static let quantity: Int64 = 100
  static let unitPrice = 10.0
  static let unitVolume = 1.0

  enum Way {
    /// 800 ISK/m³, 0.5 %, higher value: 100 m³ × 800 = 80,000 ISK.
    case service
    /// 10,000 isotopes × 500 ISK = 5M ISK per started flight.
    case selfJump
    /// Only a service route is allowed, and none matches.
    case unavailable
  }

  static func basis(_ way: Way) -> ProductionBasis {
    let main = TradingLocationConfiguration(location: .jita)
    let home = TradingLocationConfiguration(location: .amarr)
    var logistics = LogisticsConfiguration(
      isEnabled: true,
      includeInboundMaterials: true,
      productionLocationName: ProcurementLocation.amarr.name
    )
    switch way {
    case .service:
      logistics.serviceRoutes = [LogisticsSelfJumpTests.serviceRoute()]
    case .selfJump:
      logistics.hubTransport.set(HubTransportLegSetting(leg: .mainToHome, mode: .selfJumpOnly))
      logistics.resolvedSelfJumps = [
        LogisticsSelfJumpEntry(
          key: .hub(.mainToHome),
          resolution: .tariff(LogisticsSelfJumpTests.tariff())
        )
      ]
    case .unavailable:
      logistics.hubTransport.set(HubTransportLegSetting(leg: .mainToHome, mode: .serviceOnly))
    }
    return ProductionBasis(
      tradingLocations: [main, home],
      mainTradingLocationID: main.id,
      homeTradingLocationID: home.id,
      logistics: logistics
    )
  }

  static let source = SourceIdentity(provider: "fixture", version: "1")

  static func market() -> MarketOrderSnapshot {
    let location = ProcurementLocation.jita
    let locationID = location.locationID ?? 0
    func order(_ id: Int64, _ typeID: Int64, _ side: MarketOrderSide, _ price: Double) -> MarketOrder {
      MarketOrder(
        id: id,
        typeID: typeID,
        locationID: locationID,
        systemID: location.solarSystemID ?? 0,
        side: side,
        price: price,
        volumeRemaining: 1_000_000,
        minimumVolume: 1,
        issued: .now
      )
    }
    return MarketOrderSnapshot(
      id: UUID(),
      regionID: location.regionID ?? 0,
      locationID: locationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [
        productTypeID: [
          order(1, productTypeID, .buy, 100_000_000),
          order(2, productTypeID, .sell, 120_000_000),
        ],
        cargoTypeID: [order(3, cargoTypeID, .sell, unitPrice)],
      ],
      source: source
    )
  }

  static var cargo: [LogisticsCargoItem] {
    [
      LogisticsCargoItem(
        typeID: cargoTypeID,
        quantity: quantity,
        collateral: Double(quantity) * unitPrice,
        packagedVolumePerUnit: unitVolume,
        name: cargoName
      )
    ]
  }

  static func plannerCost(_ way: Way) async throws -> (cost: Double?, plan: IndustryPlanSnapshot) {
    let product = BlueprintDefinition(
      blueprintTypeID: 701,
      productTypeID: productTypeID,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 1,
        materials: [BlueprintMaterial(typeID: cargoTypeID, quantity: quantity)],
        products: [BlueprintProduct(typeID: productTypeID, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let plan = try await IndustryPlanner().plan(
      input: "Consistency Product 1 0 0",
      context: IndustryPlanningContext(
        manufacturingProfile: ManufacturingProfile(),
        productionBasis: basis(way),
        catalog: ConsistencyCatalog(
          names: [productTypeID: "Consistency Product", cargoTypeID: cargoName],
          definitions: [productTypeID: product],
          packagedVolumes: [productTypeID: 1, cargoTypeID: unitVolume]
        ),
        market: market(),
        adjustedPrices: [
          cargoTypeID: AdjustedPrice(typeID: cargoTypeID, adjustedPrice: 1, averagePrice: 1)
        ],
        systemIndices: [
          IndustrySystemIndex(
            solarSystemID: EVEConstants.jitaSystemID,
            activity: .manufacturing,
            costIndex: 0
          )
        ],
        defaultPurchaseLocation: .jita,
        sdeBuild: 1
      )
    )
    return (plan.costBreakdown?.logisticsCost, plan)
  }

  static func hubOpportunityCost(_ way: Way) -> (cost: Double?, warnings: [DomainWarning]) {
    let logistics = basis(way).resolvedLogistics()
    let priced = ManufacturingOpportunityScenarioProjector.price(
      logistics.legPricing(for: .mainToHome),
      kind: .inboundMaterials,
      origin: ProcurementLocation.jita.name,
      destination: ProcurementLocation.amarr.name,
      cargo: cargo
    )
    let blocked = priced.warnings.contains { $0.severity == .blocking }
    return (blocked ? nil : priced.total, priced.warnings)
  }

  static func reactionCost(_ way: Way) -> (cost: Double?, warnings: [DomainWarning]) {
    let quote = PreparedMarketOrderBook(snapshot: market()).quote(
      typeID: cargoTypeID,
      quantity: quantity,
      scenario: .materialBuy
    )
    return ReactionProfitabilityAnalyzer.logisticsCost(
      cargo: [
        ReactionMaterialValuation(
          typeID: cargoTypeID,
          name: cargoName,
          quantity: quantity,
          quote: quote
        )
      ],
      context: ReactionLogisticsCostContext(
        configuration: basis(way).resolvedLogistics(),
        origin: .jita,
        destinationName: ProcurementLocation.amarr.name,
        destinationLocationID: ProcurementLocation.amarr.locationID,
        packagedVolumes: [cargoTypeID: unitVolume]
      ),
      source: source
    )
  }

  static func tradeTransport(_ way: Way) -> TradeTransportBasis {
    TradeTransportBasis(
      legs: [
        TradeTransportLeg(
          pricing: basis(way).resolvedLogistics().legPricing(for: .mainToHome),
          origin: ProcurementLocation.jita.name,
          destination: ProcurementLocation.amarr.name
        )
      ]
    )
  }

  static func tradeCost(_ way: Way) -> TradeTransportQuote {
    TradeCalculator.transportQuote(
      typeID: cargoTypeID,
      name: cargoName,
      quantity: quantity,
      packagedVolumePerUnit: unitVolume,
      unitCollateral: unitPrice,
      transport: tradeTransport(way)
    )
  }

  @Test(arguments: [(Way.service, 80_000.0), (Way.selfJump, 5_000_000.0)])
  func everyAreaChargesTheSameForTheSameCargo(way: Way, expected: Double) async throws {
    let planner = try await Self.plannerCost(way)
    #expect(planner.cost == expected)
    #expect(Self.hubOpportunityCost(way).cost == expected)
    #expect(Self.reactionCost(way).cost == expected)
    #expect(Self.tradeCost(way).total == expected)
    let logistics = try #require(planner.plan.costBreakdown?.logistics)
    switch way {
    case .service:
      #expect(logistics.legs.first?.route?.provider == "GDSO")
      #expect(logistics.jumpFlights?.isEmpty ?? true)
    case .selfJump:
      #expect(logistics.legs.isEmpty)
      #expect(logistics.jumpFlights?.count == 1)
      #expect(logistics.jumpFlights?.first?.flights.count == 1)
    case .unavailable:
      Issue.record("Not part of this matrix")
    }
  }

  /// Tile estimates per unit carry the same proportional share everywhere
  /// (full load for own flights, no minimum price).
  @Test
  func perUnitEstimatesMatchTheRouteShare() throws {
    let service = TradeCalculator.transportPerUnit(
      packagedVolume: Self.unitVolume,
      collateral: Self.unitPrice,
      transport: Self.tradeTransport(.service)
    )
    #expect(service.cost == 800)
    let jump = TradeCalculator.transportPerUnit(
      packagedVolume: Self.unitVolume,
      collateral: Self.unitPrice,
      transport: Self.tradeTransport(.selfJump)
    )
    let share = try #require(LogisticsSelfJumpTests.tariff().unitCharge(volume: Self.unitVolume))
    #expect(abs((jump.cost ?? 0) - share) < 0.000_001)
    #expect(abs(share - 5_000_000.0 / 300_000) < 0.000_001)
  }

  @Test
  func anUnavailableRouteStaysUnknownEverywhere() async throws {
    let planner = try await Self.plannerCost(.unavailable)
    #expect(planner.cost == nil)
    #expect(planner.plan.warnings.contains { $0.code == "logistics.jf-service-route-missing" })
    let hub = Self.hubOpportunityCost(.unavailable)
    #expect(hub.cost == nil)
    #expect(hub.warnings.contains { $0.code == "logistics.jf-service-route-missing" })
    let reaction = Self.reactionCost(.unavailable)
    #expect(reaction.cost == nil)
    #expect(reaction.warnings.contains { $0.code == "logistics.jf-service-route-missing" })
    let trade = Self.tradeCost(.unavailable)
    #expect(trade.total == nil)
    #expect(trade.issues.contains(.transportUnavailable))
  }

  /// The rule per route overrides the automatic choice: with a service route
  /// and an own jump available, Automatik uses the service, "only own jump"
  /// the flights.
  @Test
  func theRouteRuleDecidesBetweenServiceAndOwnJump() {
    var basis = Self.basis(.service)
    basis.logistics.resolvedSelfJumps = [
      LogisticsSelfJumpEntry(
        key: .hub(.mainToHome),
        resolution: .tariff(LogisticsSelfJumpTests.tariff())
      )
    ]
    func way() -> String {
      switch basis.resolvedLogistics().legPricing(for: .mainToHome) {
      case .contract: "service"
      case .selfJump: "jump"
      case .unavailable: "unavailable"
      }
    }
    #expect(way() == "service")
    basis.logistics.hubTransport.set(HubTransportLegSetting(leg: .mainToHome, mode: .selfJumpOnly))
    #expect(way() == "jump")
    basis.logistics.hubTransport.set(HubTransportLegSetting(leg: .mainToHome, mode: .serviceOnly))
    #expect(way() == "service")
    basis.logistics.serviceRoutes = []
    #expect(way() == "unavailable")
    basis.logistics.hubTransport.set(HubTransportLegSetting(leg: .mainToHome, mode: .automatic))
    #expect(way() == "jump")
  }

  /// Jump point rules: a configured jump point wins, a high-security market
  /// without one is unavailable, low security and unknown security use the
  /// market's own system.
  @Test
  func jumpEndpointsFollowTheJumpPointRule() {
    let jita = TradingLocationConfiguration(location: .jita)
    let point = LogisticsJumpPoint(
      tradingLocationID: jita.id,
      solarSystemID: 30_002_813,
      solarSystemName: "Tama"
    )
    #expect(
      LogisticsSelfJumpEndpoint.decide(market: jita, jumpPoint: point, securityStatus: 0.95)
        == .jumpPoint("Tama")
    )
    guard
      case .unavailable(let warning) = LogisticsSelfJumpEndpoint.decide(
        market: jita,
        jumpPoint: nil,
        securityStatus: 0.95
      )
    else {
      Issue.record("A high-security market without a jump point must stay unavailable")
      return
    }
    #expect(warning.code == "logistics.jump-point-missing")
    let jitaSystem = ProcurementLocation.jita.solarSystemID ?? 0
    #expect(
      LogisticsSelfJumpEndpoint.decide(market: jita, jumpPoint: nil, securityStatus: 0.3)
        == .ownSystem(jitaSystem)
    )
    #expect(
      LogisticsSelfJumpEndpoint.decide(market: jita, jumpPoint: nil, securityStatus: nil)
        == .ownSystem(jitaSystem)
    )
    let unknown = TradingLocationConfiguration(
      location: ProcurementLocation(
        id: "fixture:unknown",
        name: "Unknown Structure",
        kind: .playerStructure
      )
    )
    guard
      case .unavailable(let missing) = LogisticsSelfJumpEndpoint.decide(
        market: unknown,
        jumpPoint: nil,
        securityStatus: nil
      )
    else {
      Issue.record("A market without a solar system must stay unavailable")
      return
    }
    #expect(missing.code == "logistics.self-jump-system-unresolved")
  }
}

private struct ConsistencyCatalog: IndustryCatalogQuerying {
  let names: [Int64: String]
  let definitions: [Int64: BlueprintDefinition]
  let packagedVolumes: [Int64: Double]

  func typeID(named name: String) async throws -> Int64? {
    names.first { $0.value.caseInsensitiveCompare(name) == .orderedSame }?.key
  }

  func typeName(id: Int64) async throws -> String? { names[id] }

  func productionDefinition(productTypeID: Int64) async throws -> BlueprintDefinition? {
    definitions[productTypeID]
  }

  func industryClassification(productTypeID: Int64) async throws
    -> IndustryItemClassification?
  { nil }

  func packagedVolume(typeID: Int64) async throws -> Double? { packagedVolumes[typeID] }

  func compressedOreOptions(
    producing materialTypeIDs: Set<Int64>
  ) async throws -> [CompressedOreOption] { [] }
}
