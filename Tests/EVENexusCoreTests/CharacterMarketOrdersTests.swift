import Foundation
import Testing

@testable import EVENexusCore

@Suite("Market order overview")
struct CharacterMarketOrdersTests {
  private static let capturedAt = Date(timeIntervalSince1970: 1_800_000_000)
  private static let source = SourceIdentity(
    provider: "ESI", version: "fixture", capturedAt: capturedAt)

  // MARK: DTO

  @Test
  func orderDecodesTheOriginalQuantityAndRoundTripsThePlace() throws {
    let order = try JSONDecoder().decode(
      ESICharacterOrderDTO.self,
      from: Data(
        #"{"location_id":60003760,"order_id":1,"price":5.5,"type_id":34,"volume_remain":40,"volume_total":100}"#
          .utf8)
    )
    #expect(order.volumeTotal == 100)
    #expect(order.locationName == nil)
    #expect(order.solarSystemID == nil)

    let placed = order.withPlace(
      MarketOrderPlace(
        name: "Jita IV - Moon 4 - Caldari Navy Assembly Plant",
        solarSystemID: 30_000_142,
        solarSystemName: "Jita"
      ))
    let roundTrip = try JSONDecoder().decode(
      ESICharacterOrderDTO.self, from: JSONEncoder().encode(placed))
    #expect(roundTrip.volumeRemain == 40)
    #expect(roundTrip.volumeTotal == 100)
    #expect(roundTrip.locationName == "Jita IV - Moon 4 - Caldari Navy Assembly Plant")
    #expect(roundTrip.solarSystemID == 30_000_142)
    #expect(roundTrip.solarSystemName == "Jita")
    #expect(roundTrip.price == 5.5)
  }

  @Test
  func ordersStoredBeforeTheOverviewKeepTheirMissingFieldsExplicit() throws {
    let order = try JSONDecoder().decode(
      ESICharacterOrderDTO.self,
      from: Data(
        #"{"is_buy_order":true,"location_id":60003760,"order_id":2,"price":8,"type_id":35,"volume_remain":5}"#
          .utf8)
    )
    #expect(order.volumeTotal == nil)
    #expect(order.locationName == nil)
    #expect(order.solarSystemName == nil)
  }

  // MARK: Overview

  @Test
  func overviewListsUsableOrdersAndKeepsUnusableCharactersAsStates() {
    let alpha = CharacterIdentity(id: 1, name: "Alpha")
    let beta = CharacterIdentity(id: 2, name: "Beta")
    let gamma = CharacterIdentity(id: 3, name: "Gamma")
    let delta = CharacterIdentity(id: 4, name: "Delta")
    let overview = CharacterMarketOrderOverview.build(
      inputs: [
        CharacterMarketOrderInput(
          character: alpha,
          orders: Sourced(
            state: .fresh,
            value: [
              Self.order(id: 10, typeID: 34, remain: 40, total: 100, price: 5, system: "Jita"),
              Self.order(id: 11, typeID: 35, remain: 5, total: 10, price: 8, buy: true, system: "Amarr"),
              Self.order(id: 12, typeID: 36, remain: 0, total: 10, price: 9, system: "Jita"),
            ],
            source: Self.source
          )
        ),
        CharacterMarketOrderInput(
          character: beta,
          orders: Sourced(
            state: .stale,
            value: [Self.order(id: 20, typeID: 34, remain: 2, total: nil, price: 6, system: nil)],
            source: Self.source,
            diagnostics: ["latest-refresh-state:unavailable"]
          )
        ),
        CharacterMarketOrderInput(
          character: gamma,
          orders: Sourced(state: .forbidden, value: nil, source: Self.source)
        ),
        CharacterMarketOrderInput(
          character: delta,
          orders: Sourced(state: .unavailable, value: nil, source: Self.source)
        ),
      ],
      typeNames: [34: "Tritanium", 35: "Pyerite"]
    )

    #expect(overview.rows.map(\.orderID) == [10, 11, 20])
    #expect(overview.rows.first?.typeName == "Tritanium")
    #expect(overview.rows.first?.totalValue == 200)
    #expect(overview.sellCount == 2)
    #expect(overview.buyCount == 1)
    #expect(overview.sellTotal == 212)
    #expect(overview.buyTotal == 40)
    #expect(overview.unresolvedPlaceCount == 1)
    #expect(overview.missingTotalQuantityCount == 1)
    #expect(overview.characters.map(\.state) == [.fresh, .stale, .forbidden, .unavailable])
    #expect(overview.characters.map(\.orderCount) == [2, 1, 0, 0])
    #expect(overview.characters.map(\.capturedAt) == [Self.capturedAt, Self.capturedAt, nil, nil])
    #expect(overview.oldestCapturedAt == Self.capturedAt)
  }

  @Test
  func overviewWithoutTypeNameKeepsTheNameMissing() {
    let overview = CharacterMarketOrderOverview.build(
      inputs: [
        CharacterMarketOrderInput(
          character: CharacterIdentity(id: 1, name: "Alpha"),
          orders: Sourced(
            state: .fresh,
            value: [Self.order(id: 1, typeID: 999, remain: 1, total: 1, price: 1, system: "Jita")],
            source: Self.source
          )
        )
      ],
      typeNames: [:]
    )
    #expect(overview.rows.first?.typeName == nil)
    #expect(overview.rows.first?.typeID == 999)
  }

  // MARK: Sorting

  @Test
  func sellAndBuyOrdersAreSplitForTheirOwnTables() {
    let rows = Self.rows([
      Self.order(id: 1, typeID: 34, remain: 1, total: 1, price: 1, buy: true, system: "Jita"),
      Self.order(id: 2, typeID: 34, remain: 1, total: 1, price: 1, system: "Jita"),
      Self.order(id: 3, typeID: 34, remain: 2, total: 2, price: 3, buy: true, system: "Amarr"),
    ])
    let overview = CharacterMarketOrderOverview(rows: rows, characters: [])
    #expect(overview.sellRows.map(\.orderID) == [2])
    #expect(overview.buyRows.map(\.orderID) == [1, 3])
    #expect(overview.buyTotal == 7)
  }

  @Test
  func missingSystemsFollowKnownOnesAscendingAndPrecedeThemDescending() {
    let rows = Self.rows([
      Self.order(id: 1, typeID: 34, remain: 1, total: 1, price: 1, system: nil),
      Self.order(id: 2, typeID: 34, remain: 1, total: 1, price: 1, system: "Jita"),
      Self.order(id: 3, typeID: 34, remain: 1, total: 1, price: 1, system: "Amarr"),
    ])
    #expect(
      rows.sorted(using: CharacterMarketOrderComparator(column: .system)).map(\.orderID)
        == [3, 2, 1])
    #expect(
      rows.sorted(using: CharacterMarketOrderComparator(column: .system, order: .reverse))
        .map(\.orderID) == [1, 2, 3])
  }

  @Test
  func numbersSortNumericallyWithTheOrderIDAsTieBreaker() {
    let rows = Self.rows([
      Self.order(id: 3, typeID: 34, remain: 9, total: 100, price: 2, system: "Jita"),
      Self.order(id: 1, typeID: 34, remain: 10, total: 10, price: 1, system: "Jita"),
      Self.order(id: 2, typeID: 34, remain: 9, total: 9, price: 2, system: "Jita"),
    ])
    // Quantity sorts by the remaining quantity, not by the displayed text.
    #expect(
      rows.sorted(using: CharacterMarketOrderComparator(column: .quantity)).map(\.orderID)
        == [2, 3, 1])
    #expect(
      rows.sorted(using: CharacterMarketOrderComparator(column: .price, order: .reverse))
        .map(\.orderID) == [2, 3, 1])
    // 10 × 1 = 10 < 9 × 2 = 18.
    #expect(
      rows.sorted(using: CharacterMarketOrderComparator(column: .totalValue)).map(\.orderID)
        == [1, 2, 3])
  }

  // MARK: Potential profit (SELL_ORDER_ZUORDNUNG_PLAN C4, O1)

  @Test
  func potentialProfitValuesProductionAndLogbookSharesAndLeavesTheRestOut() throws {
    let row = try #require(Self.productionRow())
    let entry = Self.logbookEntry(salesTaxRate: 0.04)
    let profit = CharacterMarketOrderProfit.evaluate(
      Self.assignment(
        shares: [
          OpenSellOrderShare(source: .production(jobID: 1), quantity: 3, role: .home),
          OpenSellOrderShare(source: .logbook(entry.id), quantity: 2, role: .home),
        ],
        unassigned: 1, issue: .noOpenInflow),
      productionRows: [1: row], logbookEntries: [entry.id: entry], feeRates: Self.feeRates)
    #expect(profit.productionUnits == 3 && profit.logbookUnits == 2)
    #expect(profit.unassignedUnits == 1 && profit.issue == .noOpenInflow)
    // (3 × 1.25 M + 2 × 1 M) ÷ 5.
    Self.expectClose(profit.costPerUnit.amount, 1_150_000)
    // 3 × (2.5 M × 0.94 − 1.25 M) + 2 × (2.5 M × 0.94 − 1 M); the unit
    // without an inflow is not valued.
    Self.expectClose(profit.potentialProfit.amount, 3_300_000 + 2_700_000)
    #expect(profit.productionShares.first?.costPerUnit == 1_250_000)
    #expect(profit.logbookShares.first?.costPerUnit == 1_000_000)
  }

  @Test
  func aShareWithoutCostOrRateMakesTheValueUnknownWithoutAShareItIsNotApplicable() throws {
    let row = try #require(Self.productionRow())
    let noTax = Self.logbookEntry(salesTaxRate: nil)
    let rateMissing = CharacterMarketOrderProfit.evaluate(
      Self.assignment(shares: [
        OpenSellOrderShare(source: .production(jobID: 1), quantity: 1, role: .home),
        OpenSellOrderShare(source: .logbook(noTax.id), quantity: 1, role: .home),
      ]),
      productionRows: [1: row], logbookEntries: [noTax.id: noTax], feeRates: Self.feeRates)
    Self.expectClose(rateMissing.costPerUnit.amount, 1_125_000)
    #expect(rateMissing.potentialProfit == .unknown)

    // Main has no rates and job 2 no row.
    let unknown = CharacterMarketOrderProfit.evaluate(
      Self.assignment(shares: [
        OpenSellOrderShare(source: .production(jobID: 1), quantity: 1, role: .main),
        OpenSellOrderShare(source: .production(jobID: 2), quantity: 1, role: .home),
      ]),
      productionRows: [1: row], logbookEntries: [:], feeRates: Self.feeRates)
    #expect(unknown.costPerUnit == .unknown)
    #expect(unknown.potentialProfit == .unknown)

    let none = CharacterMarketOrderProfit.evaluate(
      Self.assignment(shares: [], unassigned: 6, issue: .notAtHub),
      productionRows: [:], logbookEntries: [:], feeRates: Self.feeRates)
    #expect(none.costPerUnit == .notApplicable && none.potentialProfit == .notApplicable)
    #expect(none.unassignedUnits == 6 && none.issue == .notAtHub)
  }

  @Test
  func theOverviewEvaluatesSellOrdersSumsThemAndSortsMissingValuesLast() throws {
    let row = try #require(Self.productionRow())
    let home: Int64 = 1_035_466_617_946
    func dto(_ id: Int64, location: Int64 = home, remain: Int64, buy: Bool = false)
      -> ESICharacterOrderDTO
    {
      ESICharacterOrderDTO(
        isBuyOrder: buy, locationID: location, orderID: id, price: 2_500_000, typeID: 2_001,
        volumeRemain: remain, issued: Date(timeIntervalSince1970: 1_796_000_000 + Double(id)))
    }
    let inputs = [
      CharacterMarketOrderInput(
        character: CharacterIdentity(id: 1, name: "Alpha"),
        orders: Sourced(
          state: .fresh,
          value: [
            dto(1, remain: 3), dto(2, remain: 2), dto(3, location: 60_008_494, remain: 5),
            dto(4, remain: 1, buy: true),
          ],
          source: Self.source))
    ]
    let allocation = OpenSellOrderAllocation.allocate(
      OpenSellOrderAllocationInput(
        orders: OpenSellOrder.orders(from: inputs),
        hubLocations: [.home: home],
        inflows: [ProductionSaleInflow(row: row)],
        productionOpenUnits: [1: 4],
        productionStartDate: ProductionJobOverview.defaultStartDate))
    let overview = CharacterMarketOrderOverview.build(inputs: inputs, typeNames: [:])
      .withProfits(
        allocation, productionRows: [row], logbookEntries: [], feeRates: Self.feeRates)
    let byID = Dictionary(uniqueKeysWithValues: overview.rows.map { ($0.orderID, $0) })
    #expect(byID[1]?.profit?.productionUnits == 3)
    // Only one of the order's two units has a production left.
    #expect(byID[2]?.profit?.productionUnits == 1 && byID[2]?.profit?.unassignedUnits == 1)
    #expect(byID[3]?.profit?.issue == .notAtHub)
    #expect(byID[4]?.profit == nil)
    let summary = try #require(overview.profitSummary)
    // 4 × (2.5 M × 0.94 − 1.25 M).
    Self.expectClose(summary.potentialProfit, 4_400_000)
    #expect(summary.valuedOrders == 2 && summary.ordersWithoutValue == 0)
    #expect(summary.ordersWithUnassignedUnits == 2)
    #expect(CharacterMarketOrderOverview.build(inputs: inputs, typeNames: [:]).profitSummary == nil)

    let sells = overview.sellRows
    #expect(
      sells.sorted(using: CharacterMarketOrderComparator(column: .potentialProfit))
        .map(\.orderID) == [2, 1, 3])
    #expect(
      sells.sorted(using: CharacterMarketOrderComparator(column: .potentialProfit, order: .reverse))
        .map(\.orderID) == [3, 1, 2])
    #expect(
      sells.sorted(using: CharacterMarketOrderComparator(column: .productionUnits))
        .map(\.orderID) == [3, 2, 1])
    #expect(
      sells.sorted(using: CharacterMarketOrderComparator(column: .costPerUnit)).map(\.orderID)
        == [1, 2, 3])
    #expect(
      sells.sorted(using: CharacterMarketOrderComparator(column: .logbookUnits)).map(\.orderID)
        == [1, 2, 3])
  }

  // MARK: Character sync

  @Test
  func characterSyncResolvesStationsStructuresAndSystemsOfOpenOrders() async {
    let scopes: Set<String> = [
      "esi-markets.read_character_orders.v1",
      PlayerStructureSearchService.detailScope,
    ]
    let snapshot = await CharacterSyncService(
      esi: ESIClient(transport: OrderPlaceTransport())
    ).synchronize(
      authorization: AuthorizationSnapshot(
        characterID: 99, characterName: "Trader", scopes: scopes),
      lease: AccessTokenLease(
        characterID: 99, accessToken: "fixture", expiresAt: .distantFuture, scopes: scopes)
    )

    let orders = Dictionary(
      uniqueKeysWithValues: (snapshot.openOrders.value ?? []).map { ($0.orderID, $0) })
    #expect(snapshot.openOrders.state == .fresh)
    #expect(orders[1]?.locationName == "Jita IV - Moon 4 - Caldari Navy Assembly Plant")
    #expect(orders[1]?.solarSystemID == 30_000_142)
    #expect(orders[1]?.solarSystemName == "Jita")
    #expect(orders[1]?.volumeTotal == 100)
    #expect(orders[2]?.locationName == "Fixture Keepstar")
    #expect(orders[2]?.solarSystemID == 30_002_187)
    #expect(orders[2]?.solarSystemName == "Amarr")
    // A structure without docking access stays unresolved and counted.
    #expect(orders[3]?.locationName == nil)
    #expect(orders[3]?.solarSystemID == nil)
    #expect(snapshot.openOrders.diagnostics == ["esi.character-orders.unresolved-locations:1"])
  }

  // MARK: Fixtures

  private static func order(
    id: Int64,
    typeID: Int64,
    remain: Int64,
    total: Int64?,
    price: Double,
    buy: Bool = false,
    system: String?
  ) -> ESICharacterOrderDTO {
    ESICharacterOrderDTO(
      isBuyOrder: buy,
      locationID: 60_003_760,
      orderID: id,
      price: price,
      typeID: typeID,
      volumeRemain: remain,
      volumeTotal: total,
      locationName: system.map { "\($0) Station" },
      solarSystemID: system == nil ? nil : 30_000_000 + id,
      solarSystemName: system
    )
  }

  private static let feeRates: [OpportunityHubRole: ProductionJobFeeRates] = [
    .home: ProductionJobFeeRates(salesTaxRate: 0.04, brokerFeeRate: 0.02)
  ]

  /// A delivered Rhea job (4 units) for sale at the Home Hub at 1.25 M per
  /// unit: material 4 M, installation 0.2 M, copy 0.3 M, logistics 0.5 M.
  private static func productionRow() -> ProductionJobOverviewRow? {
    let start = ProductionJobOverview.defaultStartDate.addingTimeInterval(24 * 60 * 60)
    let end = start.addingTimeInterval(24 * 60 * 60)
    let record = IndustryJobHistoryRecord(
      jobID: 1, characterID: 1, characterName: "Alpha", activityID: 1,
      blueprintTypeID: 1_001, productTypeID: 2_001, runs: 4, successfulRuns: nil,
      status: "delivered", startDate: start, endDate: end, completedDate: end,
      firstSeenAt: start, lastSeenAt: end, blueprintID: 500, cost: 200_000)
    let input = ProductionJobOverviewInput(
      records: [record],
      outputTable: ProductionStatisticsOutputTable(
        manufacturing: [1_001: [2_001: 1]], reaction: [:]),
      valuations: [
        1: IndustryJobValuation(
          jobID: 1, regionID: 10_000_002, valuedAt: end, productUnitPrice: nil,
          productPriceDay: nil, materialValue: 4_400_000, materialsWithoutPrice: 0,
          materialEfficiency: 10, materialEfficiencySource: .blueprint,
          ruleVersion: ProductionJobValuator.ruleVersion, ownMaterialValue: 4_000_000)
      ],
      blueprintCopyCosts: [
        1: IndustryJobBlueprintCopyCost(
          jobID: 1, valuedAt: end, kind: .copy, averagePricePerRun: 75_000, offerCount: 3,
          cost: 300_000)
      ],
      settings: [1: ProductionJobSettings(jobID: 1, usage: .sale(.hub(.home)))],
      feeRates: feeRates,
      logisticsEstimates: [ProductionJobLogisticsKey(jobID: 1, role: .home): .cost(500_000)],
      startDate: ProductionJobOverview.defaultStartDate,
      now: end.addingTimeInterval(24 * 60 * 60))
    return ProductionJobOverview.rows(input).first
  }

  /// A logbook purchase at 1 M per unit without transport.
  private static func logbookEntry(salesTaxRate: Double?) -> TradeLogbookEntry {
    TradeLogbookEntry(
      typeID: 2_001, typeName: "Rhea", quantity: 5, buyUnitPrice: 1_000_000, buySide: .minSell,
      buyBrokerFeeRate: nil, sourceRole: .main, sourceLocationName: nil, targetRole: .home,
      targetLocationName: nil, plannedSellUnitPrice: nil, transportCostTotal: 0,
      salesTaxRate: salesTaxRate, sellBrokerFeeRate: 0.02)
  }

  private static func assignment(
    shares: [OpenSellOrderShare], unassigned: Int64 = 0, issue: OpenSellOrderIssue? = nil
  ) -> OpenSellOrderAssignment {
    let quantity = shares.reduce(Int64(0)) { $0 + $1.quantity } + unassigned
    return OpenSellOrderAssignment(
      order: OpenSellOrder(
        characterID: 1, orderID: 1, typeID: 2_001, locationID: 1_035_466_617_946,
        price: 2_500_000, volumeRemain: quantity, issued: nil),
      shares: shares, unassignedQuantity: unassigned, issue: issue)
  }

  private static func expectClose(
    _ value: Double?, _ expected: Double, sourceLocation: SourceLocation = #_sourceLocation
  ) {
    guard let value else {
      Issue.record("Value is missing, expected \(expected)", sourceLocation: sourceLocation)
      return
    }
    #expect(abs(value - expected) < 0.000_1, sourceLocation: sourceLocation)
  }

  private static func rows(_ orders: [ESICharacterOrderDTO]) -> [CharacterMarketOrderRow] {
    CharacterMarketOrderOverview.build(
      inputs: [
        CharacterMarketOrderInput(
          character: CharacterIdentity(id: 1, name: "Alpha"),
          orders: Sourced(state: .fresh, value: orders, source: source)
        )
      ],
      typeNames: [34: "Tritanium"]
    ).rows
  }
}

/// ESI fixture: three open orders at an NPC station, an accessible and an
/// inaccessible structure, plus their station, structure and system names.
private actor OrderPlaceTransport: ESIHTTPTransporting {
  func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
    let path = request.url?.path ?? ""
    let body: String
    var status = 200
    switch path {
    case "/characters/99/orders":
      body = """
        [
          {"is_buy_order":false,"location_id":60003760,"order_id":1,"price":5,"type_id":34,"volume_remain":40,"volume_total":100},
          {"is_buy_order":true,"location_id":1000000000001,"order_id":2,"price":8,"type_id":35,"volume_remain":5,"volume_total":5},
          {"is_buy_order":false,"location_id":1000000000002,"order_id":3,"price":9,"type_id":36,"volume_remain":1,"volume_total":1}
        ]
        """
    case "/universe/stations/60003760":
      body = #"{"name":"Jita IV - Moon 4 - Caldari Navy Assembly Plant","owner":1000035,"system_id":30000142}"#
    case "/universe/structures/1000000000001":
      body = #"{"name":"Fixture Keepstar","owner_id":98000001,"solar_system_id":30002187,"type_id":35834}"#
    case "/universe/structures/1000000000002":
      body = #"{"error":"Forbidden"}"#
      status = 403
    case "/universe/names":
      body = """
        [
          {"category":"solar_system","id":30000142,"name":"Jita"},
          {"category":"solar_system","id":30002187,"name":"Amarr"}
        ]
        """
    case "/characters/99":
      body = #"{"name":"Trader","corporation_id":98000001}"#
    default:
      body = #"{"error":"Fixture endpoint unavailable"}"#
      status = 404
    }
    return (
      Data(body.utf8),
      HTTPURLResponse(
        url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: [:])!
    )
  }
}
