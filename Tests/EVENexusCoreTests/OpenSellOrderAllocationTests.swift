import Foundation
import Testing

@testable import EVENexusCore

/// SELL_ORDER_ZUORDNUNG_PLAN C1 (O1): open sell orders go to the oldest open
/// inflows of the logbook and the production overview.
@Suite("Open sell order allocation")
struct OpenSellOrderAllocationTests {
  /// 2026-12-03 00:00 UTC.
  private static let base = Date(timeIntervalSince1970: 1_796_256_000)
  private static let rhea: Int64 = 2_001
  private static let mainHub: Int64 = 60_003_760
  private static let homeHub: Int64 = 1_035_466_617_946
  private static let coalitionHub: Int64 = 1_040_000_000_002
  private static let hubs: [OpportunityHubRole: Int64] = [
    .main: mainHub, .home: homeHub, .coalition: coalitionHub,
  ]

  // MARK: Order of the inflows

  @Test
  func theOldestInflowTakesTheUnitsFirst() throws {
    let allocation = Self.allocate(
      orders: [Self.order(1, remain: 15, issued: Self.day(0))],
      inflows: [
        Self.inflow(1, available: -3, units: 10),
        Self.inflow(2, available: -5, units: 10),
      ])
    let assignment = try #require(allocation.assignments.first)
    #expect(
      assignment.shares == [
        OpenSellOrderShare(source: .production(jobID: 2), quantity: 10, role: .home),
        OpenSellOrderShare(source: .production(jobID: 1), quantity: 5, role: .home),
      ])
    #expect(assignment.unassignedQuantity == 0 && assignment.issue == nil)
    #expect(assignment.productionQuantity == 15 && assignment.logbookQuantity == 0)
    #expect(allocation.listingsByJob[2]?.map(\.quantity) == [10])
    #expect(allocation.listingsByJob[1]?.map(\.quantity) == [5])
    #expect(allocation.listingsByJob[1]?.first?.order.orderID == 1)
    #expect(allocation.orderUsages.isEmpty)
  }

  @Test
  func aLogbookPurchaseOfTheSameDateGoesBeforeAProduction() throws {
    let entry = Self.entry(purchased: -4, quantity: 5)
    let allocation = Self.allocate(
      orders: [Self.order(1, remain: 7, issued: Self.day(0))],
      logbook: [entry],
      inflows: [Self.inflow(1, available: -4, units: 5)])
    let assignment = try #require(allocation.assignments.first)
    #expect(
      assignment.shares == [
        OpenSellOrderShare(source: .logbook(entry.id), quantity: 5, role: .home),
        OpenSellOrderShare(source: .production(jobID: 1), quantity: 2, role: .home),
      ])
    #expect(allocation.listedQuantityByLogbookEntry == [entry.id: 5])
    #expect(assignment.logbookQuantity == 5 && assignment.productionQuantity == 2)
  }

  @Test
  func anOlderProductionGoesBeforeALogbookPurchaseAndSoldUnitsAreNotListed() throws {
    var entry = Self.entry(purchased: -2, quantity: 6)
    entry.sales = [
      TradeLogbookSale(soldAt: Self.day(-1), quantity: 4, unitPrice: 10, kind: .listedSellOrder)
    ]
    let allocation = Self.allocate(
      orders: [Self.order(1, remain: 20, issued: Self.day(0))],
      logbook: [entry],
      inflows: [Self.inflow(1, available: -3, units: 10)],
      open: [1: 7])
    let assignment = try #require(allocation.assignments.first)
    #expect(
      assignment.shares == [
        OpenSellOrderShare(source: .production(jobID: 1), quantity: 7, role: .home),
        OpenSellOrderShare(source: .logbook(entry.id), quantity: 2, role: .home),
      ])
    #expect(assignment.unassignedQuantity == 11 && assignment.issue == .noOpenInflow)
  }

  // MARK: Hubs and dates

  @Test
  func onlyOrdersAtAConfiguredHubAreAssigned() throws {
    let allocation = Self.allocate(
      orders: [Self.order(1, location: 60_008_494, remain: 4, issued: Self.day(0))],
      inflows: [Self.inflow(1, available: -3, units: 10)])
    let assignment = try #require(allocation.assignments.first)
    #expect(assignment.shares.isEmpty)
    #expect(assignment.unassignedQuantity == 4 && assignment.issue == .notAtHub)
    #expect(allocation.listingsByJob.isEmpty)
  }

  @Test
  func hubsAtTheSamePlaceKeepTheRowsHubAndGiveARowWithoutUsageTheFirstRole() throws {
    let allocation = OpenSellOrderAllocation.allocate(
      OpenSellOrderAllocationInput(
        orders: [Self.order(1, location: Self.mainHub, remain: 6, issued: Self.day(0))],
        hubLocations: [.main: Self.mainHub, .home: Self.mainHub],
        inflows: [
          Self.inflow(1, available: -5, units: 3, usage: .sale(.hub(.home))),
          Self.inflow(2, available: -4, units: 3, usage: .unassigned, accepts: true),
        ],
        productionStartDate: ProductionJobOverview.defaultStartDate))
    let assignment = try #require(allocation.assignments.first)
    #expect(assignment.shares.map(\.role) == [.home, .main])
    #expect(allocation.orderUsages == [2: .main])
  }

  @Test
  func anInflowAfterTheIssueTimeDoesNotCountWithoutAnIssueTimeItDoes() throws {
    let entry = Self.entry(purchased: 1, quantity: 5)
    let later = Self.allocate(
      orders: [Self.order(1, remain: 4, issued: Self.day(0))],
      logbook: [entry],
      inflows: [Self.inflow(1, available: 0.5, units: 10)])
    #expect(later.assignments.first?.shares.isEmpty == true)
    #expect(later.assignments.first?.issue == .noOpenInflow)

    let unknownIssue = Self.allocate(
      orders: [Self.order(1, remain: 4, issued: nil)],
      inflows: [Self.inflow(1, available: 0.5, units: 10)])
    #expect(unknownIssue.assignments.first?.productionQuantity == 4)
  }

  // MARK: Which rows take units

  @Test
  func onlyHubSalesAtThePlaceAndRowsWithoutUsageTakeUnits() throws {
    let allocation = Self.allocate(
      orders: [Self.order(1, remain: 100, issued: Self.day(0))],
      inflows: [
        Self.inflow(1, available: -9, units: 5, usage: .sale(.hub(.main))),
        Self.inflow(2, available: -8, units: 5, usage: .furtherProduction),
        Self.inflow(3, available: -7, units: 5, usage: .consumption),
        Self.inflow(4, available: -6, units: 5, usage: .sale(.alliance)),
        // A manual "not set" is a choice of its own.
        Self.inflow(5, available: -5, units: 5, usage: .unassigned, accepts: false),
        // The suggestion "not set" takes units and gets the hub of the order.
        Self.inflow(6, available: -4, units: 5, usage: .unassigned, accepts: true),
        Self.inflow(7, available: -3, units: 5, usage: .sale(.hub(.home))),
      ])
    let assignment = try #require(allocation.assignments.first)
    #expect(assignment.shares.map(\.source) == [.production(jobID: 6), .production(jobID: 7)])
    #expect(allocation.orderUsages == [6: .home])
    #expect(assignment.unassignedQuantity == 90)
  }

  @Test
  func runningJobsUnknownUnitsAndJobsBeforeTheStartTakeNothing() throws {
    let start = ProductionJobOverview.defaultStartDate
    let allocation = Self.allocate(
      orders: [Self.order(1, remain: 30, issued: Self.day(0))],
      inflows: [
        Self.inflow(1, available: nil, units: 10),
        Self.inflow(2, available: -3, units: nil),
        ProductionSaleInflow(
          jobID: 3, typeID: Self.rhea, startedAt: start.addingTimeInterval(-1),
          availableAt: Self.day(-3), units: 10, usage: .sale(.hub(.home))),
        Self.inflow(4, type: 2_002, available: -3, units: 10),
      ])
    let assignment = try #require(allocation.assignments.first)
    #expect(assignment.shares.isEmpty)
    #expect(assignment.unassignedQuantity == 30 && assignment.issue == .noOpenInflow)
  }

  // MARK: Several orders

  @Test
  func severalOrdersShareTheOpenUnitsWithoutDoubleUseOldestIssueFirst() throws {
    // 10 units, 4 already sold: 6 open.
    let allocation = Self.allocate(
      orders: [
        Self.order(2, remain: 4, issued: Self.day(-1)),
        Self.order(1, remain: 4, issued: Self.day(-2)),
        Self.order(3, character: 2, remain: 4, issued: nil),
      ],
      inflows: [Self.inflow(1, available: -5, units: 10)],
      open: [1: 6])
    // Unknown issue first, then by issue time.
    #expect(allocation.assignments.map(\.order.orderID) == [3, 1, 2])
    #expect(allocation.assignments.map(\.productionQuantity) == [4, 2, 0])
    #expect(allocation.assignments.map(\.unassignedQuantity) == [0, 2, 4])
    #expect(allocation.listingsByJob[1]?.map(\.quantity) == [4, 2])
    #expect(allocation.listingsByJob[1]?.map(\.order.characterID) == [2, 1])
  }

  @Test
  func aRowWithoutUsageKeepsTheHubOfItsFirstOrder() throws {
    let allocation = Self.allocate(
      orders: [
        Self.order(1, remain: 3, issued: Self.day(-1)),
        Self.order(2, location: Self.mainHub, remain: 3, issued: Self.day(0)),
      ],
      inflows: [Self.inflow(1, available: -5, units: 10, usage: .unassigned, accepts: true)])
    #expect(allocation.orderUsages == [1: .home])
    #expect(allocation.assignments.map(\.productionQuantity) == [3, 0])
    #expect(allocation.assignments.last?.issue == .noOpenInflow)
  }

  @Test
  func anInvalidPriceTakesNothing() throws {
    let allocation = Self.allocate(
      orders: [Self.order(1, price: .nan, remain: 3, issued: Self.day(0))],
      inflows: [Self.inflow(1, available: -5, units: 10)])
    #expect(allocation.assignments.first?.issue == .invalidPrice)
    #expect(allocation.listingsByJob.isEmpty)
  }

  // MARK: Stored character orders

  @Test
  func storedOrdersGiveUsableSellOrdersOnly() {
    let source = SourceIdentity(provider: "ESI", version: "fixture", capturedAt: Self.base)
    func dto(_ id: Int64, buy: Bool = false, remain: Int64 = 5) -> ESICharacterOrderDTO {
      ESICharacterOrderDTO(
        isBuyOrder: buy, locationID: Self.homeHub, orderID: id, price: 100, typeID: Self.rhea,
        volumeRemain: remain, issued: Self.day(-1), locationName: "Home")
    }
    let orders = OpenSellOrder.orders(from: [
      CharacterMarketOrderInput(
        character: CharacterIdentity(id: 1, name: "Alpha"),
        orders: Sourced(
          state: .fresh, value: [dto(1), dto(2, buy: true), dto(3, remain: 0), dto(1)],
          source: source)),
      CharacterMarketOrderInput(
        character: CharacterIdentity(id: 2, name: "Bravo"),
        orders: Sourced(state: .stale, value: [dto(4)], source: source)),
      CharacterMarketOrderInput(
        character: CharacterIdentity(id: 3, name: "Charlie"),
        orders: Sourced(state: .forbidden, value: [dto(5)], source: source)),
    ])
    #expect(orders.map(\.orderID) == [1, 4])
    #expect(orders.map(\.characterName) == ["Alpha", "Bravo"])
    #expect(orders.first?.locationName == "Home")
    #expect(orders.first?.issued == Self.day(-1))
    #expect(orders.first?.capturedAt == Self.base)
  }

  // MARK: Helpers

  private static func day(_ offset: Double) -> Date {
    base.addingTimeInterval(offset * 24 * 60 * 60)
  }

  private static func order(
    _ id: Int64,
    character: Int64 = 1,
    type: Int64 = rhea,
    location: Int64 = homeHub,
    price: Double = 2_000_000,
    remain: Int64,
    issued: Date?
  ) -> OpenSellOrder {
    OpenSellOrder(
      characterID: character, characterName: character == 1 ? "Alpha" : "Bravo",
      orderID: id, typeID: type, locationID: location, price: price, volumeRemain: remain,
      issued: issued)
  }

  private static func inflow(
    _ jobID: Int64,
    type: Int64 = rhea,
    available: Double?,
    units: Int64?,
    usage: ProductionJobUsage = .sale(.hub(.home)),
    accepts: Bool = false
  ) -> ProductionSaleInflow {
    ProductionSaleInflow(
      jobID: jobID, typeID: type,
      startedAt: ProductionJobOverview.defaultStartDate.addingTimeInterval(60),
      availableAt: available.map(day), units: units, usage: usage, acceptsOrderUsage: accepts)
  }

  private static func entry(purchased: Double, quantity: Int64) -> TradeLogbookEntry {
    TradeLogbookEntry(
      purchasedAt: day(purchased), typeID: rhea, typeName: "Rhea", quantity: quantity,
      buyUnitPrice: 1_000_000, buySide: .minSell, buyBrokerFeeRate: nil, sourceRole: .main,
      sourceLocationName: nil, targetRole: .home, targetLocationName: nil,
      plannedSellUnitPrice: nil, transportCostTotal: 0, salesTaxRate: 0.04,
      sellBrokerFeeRate: 0.02)
  }

  private static func allocate(
    orders: [OpenSellOrder],
    logbook: [TradeLogbookEntry] = [],
    inflows: [ProductionSaleInflow],
    open: [Int64: Int64] = [:]
  ) -> OpenSellOrderAllocation {
    OpenSellOrderAllocation.allocate(
      OpenSellOrderAllocationInput(
        orders: orders, hubLocations: hubs, logbookEntries: logbook, inflows: inflows,
        productionOpenUnits: open, productionStartDate: ProductionJobOverview.defaultStartDate))
  }
}
