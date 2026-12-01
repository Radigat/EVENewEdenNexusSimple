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
