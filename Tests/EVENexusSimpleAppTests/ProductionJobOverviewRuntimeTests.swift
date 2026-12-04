import CSQLite
@testable import EVENexusCore
import Foundation
import Testing

@testable import EVENexusSimpleApp

/// Runtime of the production overview from ESI jobs
/// (PRODUKTIONSUEBERSICHT_ESI_PLAN P4): job history and wallet data in their
/// own files, the shared FIFO with the logbook and the setters. Uses the
/// golden planner fixture (local SDE, Jita and Amarr as Main and Home Hub,
/// no network); no productive user data.
@MainActor
@Suite("Production overview runtime", .serialized)
struct ProductionJobOverviewRuntimeTests {
  /// 2026-12-01 00:00 UTC, after the default overview start 20.11.2026.
  private static let dayZero = Date(timeIntervalSince1970: 1_796_083_200)
  private static let day: TimeInterval = 86_400
  private static let trader: Int64 = 91
  private static let amarrStation: Int64 = 60_008_494
  private static let jitaStation: Int64 = 60_003_760
  private static let jobID: Int64 = 7_001

  @Test
  func aDeliveredJobTakesItsWalletSaleOnceItsUsageIsASale() async throws {
    let fixture = try await GoldenPlannerFixture.make()
    defer { fixture.remove() }
    let runtime = fixture.runtime
    try await prepare(runtime)
    let context = Self.context

    // Without a manual usage the row is no sale row: nothing is assigned,
    // the sale is listed for the production.
    await runtime.reconcileTradeLogbook(inputs: context.reconciliation)
    #expect(runtime.tradeWalletError == nil)
    #expect(runtime.productionSalesPassIssue == nil)
    #expect(runtime.productionJobSales.isEmpty)
    #expect(runtime.productionUnassignedSales.map(\.remainingQuantity) == [2])

    await runtime.loadProductionJobOverview(context: context)
    #expect(runtime.productionJobOverviewState == .ready)
    let before = try #require(runtime.productionJobOverviewRows.first)
    #expect(runtime.productionJobOverviewRows.count == 1)
    #expect(before.jobID == Self.jobID && before.status == .delivered)
    #expect(before.units == 3)
    #expect(before.usage.usage == .unassigned)

    // Choosing „Verkauf in Home“ runs the matching: the row takes the sale.
    await runtime.setProductionJobUsage(
      .sale(.hub(.home)), jobIDs: [Self.jobID], context: context)
    #expect(runtime.productionJobOverviewChangeError == nil)
    #expect(runtime.productionJobSettings[Self.jobID]?.usage == .sale(.hub(.home)))
    let sale = try #require(runtime.productionJobSales.first)
    #expect(runtime.productionJobSales.count == 1)
    #expect(sale.jobID == Self.jobID && sale.source == .market && sale.assignment == .fifo)
    #expect(sale.quantity == 2 && sale.grossAmount == 2_000_000)
    // Assumed own sell order (no order data): Home broker fee 2 %, frozen.
    #expect(sale.brokerFee == 40_000)
    #expect(runtime.productionUnassignedSales.isEmpty)
    let row = try #require(runtime.productionJobOverviewRows.first)
    #expect(row.soldUnits == 2 && row.openUnits == 1)
    // The Amarr station is the Home Hub: no outbound transport.
    #expect(row.logistics == .estimated(0))

    // The receipts of the planner archive no longer offer these units.
    let wallet = try #require(await runtime.productionSaleWalletData())
    #expect(
      wallet.tradeAssigned[TradeWalletLink(characterID: Self.trader, transactionID: 9_001)]
        == 2)

    // „Vorschlag wiederherstellen“ keeps the stored assignment.
    await runtime.restoreProductionJobSuggestion(jobIDs: [Self.jobID], context: context)
    #expect(runtime.productionJobSettings[Self.jobID] == nil)
    #expect(runtime.productionJobSales.map(\.id) == [sale.id])
  }

  @Test
  func theStartDateHidesEarlierJobsFromRowsAndMatching() async throws {
    let fixture = try await GoldenPlannerFixture.make()
    defer { fixture.remove() }
    let runtime = fixture.runtime
    try await prepare(runtime)
    let context = Self.context

    let later = Self.dayZero.addingTimeInterval(Self.day / 2)
    await runtime.setProductionOverviewStartDate(later, context: context)
    #expect(runtime.productionJobOverviewStartDate == later)
    #expect(runtime.productionJobOverviewRows.isEmpty)
    await runtime.setProductionJobUsage(
      .sale(.hub(.home)), jobIDs: [Self.jobID], context: context)
    #expect(runtime.productionJobSales.isEmpty)

    // Back to the default: the job is a row again and takes its sale.
    await runtime.setProductionOverviewStartDate(nil, context: context)
    #expect(runtime.productionJobOverviewStartDate == ProductionJobOverview.defaultStartDate)
    #expect(runtime.productionJobOverviewRows.map(\.jobID) == [Self.jobID])
    #expect(runtime.productionJobSales.map(\.quantity) == [2])
  }

  @Test
  func manualAssignmentReleaseAndExclusionGoThroughTheMatching() async throws {
    let fixture = try await GoldenPlannerFixture.make()
    defer { fixture.remove() }
    let runtime = fixture.runtime
    try await prepare(runtime)
    let context = Self.context
    await runtime.reconcileTradeLogbook(inputs: context.reconciliation)
    await runtime.loadProductionJobOverview(context: context)

    // „Keine Produktion“: the sale stays listed as excluded and the
    // automatic assignment leaves it alone.
    let listed = try #require(runtime.productionUnassignedSales.first)
    await runtime.excludeProductionSale(listed.reference, context: context)
    await runtime.setProductionJobUsage(
      .sale(.hub(.home)), jobIDs: [Self.jobID], context: context)
    #expect(runtime.productionJobSales.isEmpty)
    #expect(runtime.productionSaleExclusions == [listed.reference])
    let excluded = try #require(runtime.productionUnassignedSales.first)
    #expect(excluded.isExcluded)

    // By hand it can still be assigned; „Lösen“ removes it again.
    await runtime.assignProductionSale(
      excluded, toJobID: Self.jobID, quantity: 1, context: context)
    #expect(runtime.productionJobOverviewChangeError == nil)
    let manual = try #require(runtime.productionJobSales.first)
    #expect(manual.assignment == .manual && manual.quantity == 1)
    #expect(runtime.productionJobOverviewRows.first?.soldUnits == 1)
    await runtime.releaseProductionSale(id: manual.id, context: context)
    #expect(runtime.productionJobSales.isEmpty)
    #expect(runtime.productionJobOverviewRows.first?.soldUnits == 0)

    // An impossible assignment changes nothing and says so.
    await runtime.assignProductionSale(excluded, toJobID: 99, context: context)
    #expect(runtime.productionJobOverviewChangeError != nil)
    #expect(runtime.productionJobSales.isEmpty)

    // Manual values reach the row.
    await runtime.setProductionJobPlannedUnitPrice(1_500_000, jobID: Self.jobID, context: context)
    await runtime.setProductionJobLogisticsCost(25_000, jobID: Self.jobID, context: context)
    let row = try #require(runtime.productionJobOverviewRows.first)
    #expect(row.plannedPrice == .manual(1_500_000))
    #expect(row.logistics == .manual(25_000))
    await runtime.setProductionJobUsage(.sale(.alliance), jobIDs: [Self.jobID], context: context)
    await runtime.setProductionJobAllianceFeeRate(0.01, jobID: Self.jobID, context: context)
    #expect(runtime.productionJobOverviewRows.first?.salesTaxRate == 0.01)
    // An invalid value is rejected without a change.
    await runtime.setProductionJobAllianceFeeRate(1.5, jobID: Self.jobID, context: context)
    #expect(runtime.productionJobOverviewChangeError != nil)
    #expect(runtime.productionJobSettings[Self.jobID]?.allianceFeeRate == 0.01)
  }

  @Test
  func anUnreadableJobHistoryLetsTheSalePassWait() async throws {
    let fixture = try await GoldenPlannerFixture.make()
    defer { fixture.remove() }
    let runtime = fixture.runtime
    // A job history of a newer app version is refused and left untouched.
    let url = runtime.industryJobHistoryURL
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    var handle: OpaquePointer?
    #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
    #expect(sqlite3_exec(handle, "PRAGMA user_version = 99", nil, nil, nil) == SQLITE_OK)
    sqlite3_close(handle)

    await runtime.setTradeWalletImportStart(Self.dayZero.addingTimeInterval(-10 * Self.day))
    await runtime.recordTradeWallet(
      characterID: Self.trader,
      characterName: "Fixture Trader",
      transactions: Self.sourced([
        Self.transaction(
          9_101, type: GoldenType.tritanium, isBuy: true, quantity: 1_000, price: 4,
          location: Self.jitaStation, date: Self.dayZero),
        Self.transaction(
          9_102, type: GoldenType.tritanium, isBuy: false, quantity: 400, price: 6,
          location: Self.amarrStation, date: Self.dayZero.addingTimeInterval(Self.day)),
      ]),
      journal: Self.sourced([]))

    await runtime.reconcileTradeLogbook(inputs: Self.context.reconciliation)
    #expect(runtime.tradeWalletError == nil)
    #expect(runtime.productionSalesPassIssue != nil)
    // The purchase is imported, its sale waits.
    let entry = try #require(runtime.tradeLogbookEntries.first)
    #expect(entry.walletLink?.transactionID == 9_101)
    #expect(entry.sales.isEmpty)
    #expect(runtime.tradeUnassignedSales.isEmpty)

    await runtime.loadProductionJobOverview(context: Self.context)
    #expect(runtime.productionJobOverviewState == .failed)
    #expect(runtime.productionJobOverviewError != nil)
  }

  // MARK: Open sell orders (SELL_ORDER_ZUORDNUNG_PLAN O4)

  @Test
  func anOpenSellOrderSetsTheUsageAndListsTheUnitsAtTheOrderPrice() async throws {
    let fixture = try await GoldenPlannerFixture.make()
    defer { fixture.remove() }
    let runtime = fixture.runtime
    try await prepare(runtime)
    let context = Self.orderContext([Self.orders(Self.trader, [Self.sellOrder(remain: 1)])])

    // The row without a usage sells at the Home Hub from the order on; the
    // sale of day 2 lands there in the same run.
    await runtime.reconcileTradeLogbook(inputs: context.reconciliation)
    #expect(runtime.tradeWalletError == nil)
    #expect(runtime.productionJobSales.map(\.quantity) == [2])
    #expect(runtime.productionUnassignedSales.isEmpty)

    await runtime.loadProductionJobOverview(context: context)
    #expect(
      runtime.productionJobSettings[Self.jobID]
        == ProductionJobSettings(
          jobID: Self.jobID, usage: .sale(.hub(.home)), usageOrigin: .sellOrder))
    let row = try #require(runtime.productionJobOverviewRows.first)
    #expect(row.usage.source == .sellOrder)
    #expect(row.soldUnits == 2 && row.openUnits == 1)
    #expect(row.listedUnits == .known(1))
    #expect(row.listings.map(\.order.price) == [1_200_000])
    // Home Hub of the fixture: 4.5 % tax, 2 % broker.
    #expect(row.salesTaxRate == 0.045 && row.brokerFeeRate == 0.02)
    let listedNet = try #require(row.listedNet.amount)
    #expect(abs(listedNet - 1_200_000 * 0.935) < 0.001)

    // The values the market orders show.
    let order = OpenSellOrder.ID(characterID: Self.trader, orderID: 8_001)
    let profit = try #require(runtime.productionOpenSellOrderProfits[order])
    #expect(profit.productionUnits == 1 && profit.logbookUnits == 0)
    #expect(profit.unassignedUnits == 0 && profit.issue == nil)
    #expect(
      runtime.productionOpenSellOrderAllocation.listingsByJob[Self.jobID]?.map(\.quantity) == [1])
    #expect(runtime.productionOpenOrderStates.map(\.state) == [.fresh])

    // A second run changes nothing.
    await runtime.reconcileTradeLogbook(inputs: context.reconciliation)
    #expect(runtime.productionJobSales.map(\.quantity) == [2])
  }

  @Test
  func aManualChoiceStaysWhenAnOrderAppears() async throws {
    let fixture = try await GoldenPlannerFixture.make()
    defer { fixture.remove() }
    let runtime = fixture.runtime
    try await prepare(runtime)
    await runtime.setProductionJobUsage(.unassigned, jobIDs: [Self.jobID], context: Self.context)
    let context = Self.orderContext([Self.orders(Self.trader, [Self.sellOrder(remain: 1)])])

    await runtime.reconcileTradeLogbook(inputs: context.reconciliation)
    await runtime.loadProductionJobOverview(context: context)
    #expect(
      runtime.productionJobSettings[Self.jobID]
        == ProductionJobSettings(jobID: Self.jobID, usage: .unassigned))
    #expect(runtime.productionJobSales.isEmpty)
    let row = try #require(runtime.productionJobOverviewRows.first)
    #expect(row.usage.source == .manual)
    #expect(row.listedUnits == .notApplicable)
    // The order has no inflow: its units stay without one.
    let order = OpenSellOrder.ID(characterID: Self.trader, orderID: 8_001)
    #expect(runtime.productionOpenSellOrderProfits[order]?.issue == .noOpenInflow)
  }

  @Test
  func charactersWithoutUsableOrdersAppearInTheStates() async throws {
    let fixture = try await GoldenPlannerFixture.make()
    defer { fixture.remove() }
    let runtime = fixture.runtime
    try await prepare(runtime)
    await runtime.setProductionJobUsage(
      .sale(.hub(.home)), jobIDs: [Self.jobID], context: Self.context)

    // Only a character without permission: the listed units stay unknown.
    let forbidden = Self.orderContext([
      Self.orders(Self.trader + 1, [Self.sellOrder(remain: 1)], state: .forbidden)
    ])
    await runtime.loadProductionJobOverview(context: forbidden)
    #expect(runtime.productionOpenOrderStates.map(\.state) == [.forbidden])
    #expect(runtime.productionJobOverviewRows.first?.listedUnits == .unknown)
    #expect(runtime.productionOpenSellOrderAllocation.assignments.isEmpty)

    // With a usable character the known units count, the other stays named.
    let mixed = Self.orderContext([
      Self.orders(Self.trader, [Self.sellOrder(remain: 1)]),
      Self.orders(Self.trader + 1, [], state: .forbidden),
    ])
    await runtime.loadProductionJobOverview(context: mixed)
    #expect(runtime.productionOpenOrderStates.map(\.state) == [.fresh, .forbidden])
    #expect(runtime.productionJobOverviewRows.first?.listedUnits == .known(1))
  }

  @Test
  func anUnreadableJobHistorySetsNoUsageFromAnOrder() async throws {
    let fixture = try await GoldenPlannerFixture.make()
    defer { fixture.remove() }
    let runtime = fixture.runtime
    // A job history of a newer app version is refused before its first use.
    let url = runtime.industryJobHistoryURL
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    var handle: OpaquePointer?
    #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
    #expect(sqlite3_exec(handle, "PRAGMA user_version = 99", nil, nil, nil) == SQLITE_OK)
    sqlite3_close(handle)
    await runtime.setTradeWalletImportStart(Self.dayZero.addingTimeInterval(-10 * Self.day))
    await runtime.recordTradeWallet(
      characterID: Self.trader,
      characterName: "Fixture Trader",
      transactions: Self.sourced([
        Self.transaction(
          9_001, type: GoldenType.module, isBuy: false, quantity: 2, price: 1_000_000,
          location: Self.amarrStation, date: Self.dayZero.addingTimeInterval(2 * Self.day))
      ]),
      journal: Self.sourced([]))
    let context = Self.orderContext([Self.orders(Self.trader, [Self.sellOrder(remain: 1)])])

    await runtime.reconcileTradeLogbook(inputs: context.reconciliation)
    #expect(runtime.productionSalesPassIssue != nil)
    let store = try await TradeLogbookStore.open(url: runtime.tradeLogbookURL)
    #expect(try await store.productionJobSettings().isEmpty)
    #expect(try await store.productionJobSales().isEmpty)
    await store.close()
  }

  @Test
  func storedOrdersDecodeAndMissingOnesStayUnavailable() throws {
    let stored = Sourced(
      state: .stale,
      value: [Self.sellOrder(remain: 4)],
      source: SourceIdentity(
        provider: "ESI", version: "fixture", capturedAt: Self.dayZero))
    let encoded = try JSONEncoder().encode(stored).base64EncodedString()
    let decoded = StoredOpenOrders.decode(encoded, lastSyncAt: nil)
    #expect(decoded.state == .stale)
    #expect(decoded.value?.map(\.volumeRemain) == [4])
    #expect(decoded.source.capturedAt == Self.dayZero)

    for missing in [nil, "not base64", Data("{}".utf8).base64EncodedString()] {
      let unavailable = StoredOpenOrders.decode(missing, lastSyncAt: Self.dayZero)
      #expect(unavailable.state == .unavailable && unavailable.value == nil)
      #expect(unavailable.diagnostics == ["orders.not-synchronized"])
      #expect(unavailable.source.capturedAt == Self.dayZero)
    }
  }

  @Test
  func everyNewRuntimeTextIsTranslatedInBothLanguages() throws {
    let keys = [
      "The industry jobs could not be read, so sales were not matched; purchases were imported. Sales are matched once the jobs can be read again.",
      "The production overview could not read the industry jobs. Stored jobs were not changed.",
      "The production overview could not read its settings and sales from the trade logbook. Nothing was changed.",
      "This sale cannot be assigned to the chosen production. Nothing was changed.",
      "The change could not be stored. Nothing was changed.",
    ]
    for language in AppLanguage.allCases {
      let path = try #require(
        AppLocalization.resourceBundle.path(forResource: language.rawValue, ofType: "lproj"))
      let bundle = try #require(Bundle(path: path))
      for key in keys {
        let missing = "\u{0}missing"
        #expect(
          bundle.localizedString(forKey: key, value: missing, table: nil) != missing,
          "\(language.rawValue): \(key)")
      }
    }
    #expect(
      AppLanguage.german.localized("The change could not be stored. Nothing was changed.")
        == "Die Änderung konnte nicht gespeichert werden. Es wurde nichts geändert.")
  }

  // MARK: Fixtures

  private static let context = ProductionJobOverviewContext(
    reconciliation: TradeReconciliationInputs(manufacturingTypeIDs: []))

  private static func orderContext(
    _ orders: [CharacterMarketOrderInput]
  ) -> ProductionJobOverviewContext {
    ProductionJobOverviewContext(
      reconciliation: TradeReconciliationInputs(manufacturingTypeIDs: [], openOrders: orders))
  }

  private static func orders(
    _ characterID: Int64,
    _ orders: [ESICharacterOrderDTO],
    state: DataFreshness = .fresh
  ) -> CharacterMarketOrderInput {
    CharacterMarketOrderInput(
      character: CharacterIdentity(
        id: characterID, name: characterID == trader ? "Fixture Trader" : "Fixture Alt"),
      orders: Sourced(
        state: state, value: orders,
        source: SourceIdentity(
          provider: "ESI", version: "fixture",
          capturedAt: dayZero.addingTimeInterval(3 * day))))
  }

  /// An own sell order of the Golden Module at the Amarr station (Home Hub),
  /// listed after the job's delivery.
  private static func sellOrder(remain: Int64) -> ESICharacterOrderDTO {
    ESICharacterOrderDTO(
      isBuyOrder: false, locationID: amarrStation, orderID: 8_001, price: 1_200_000,
      typeID: GoldenType.module, volumeRemain: remain,
      issued: dayZero.addingTimeInterval(1.5 * day), duration: 90, volumeTotal: 3,
      locationName: "Amarr VIII (Oris) - Emperor Family Academy")
  }

  /// One delivered Golden Module job (3 runs) at the Amarr station and one
  /// market sale of 2 units there a day after its completion.
  private func prepare(_ runtime: RuntimeState) async throws {
    await runtime.setTradeWalletImportStart(Self.dayZero.addingTimeInterval(-10 * Self.day))
    await runtime.recordIndustryJobHistory(
      characterID: Self.trader,
      characterName: "Fixture Trader",
      jobs: [
        ESIIndustryJobDTO(
          activityID: 1,
          blueprintID: 5_001,
          blueprintTypeID: GoldenType.moduleBlueprint,
          completedDate: Self.dayZero.addingTimeInterval(Self.day),
          endDate: Self.dayZero.addingTimeInterval(Self.day),
          facilityID: Self.amarrStation,
          jobID: Self.jobID,
          productTypeID: GoldenType.module,
          runs: 3,
          startDate: Self.dayZero,
          status: "delivered",
          successfulRuns: 3,
          cost: 10_000
        )
      ],
      seenAt: Self.dayZero.addingTimeInterval(Self.day))
    #expect(runtime.industryJobHistoryError == nil)
    await runtime.recordTradeWallet(
      characterID: Self.trader,
      characterName: "Fixture Trader",
      transactions: Self.sourced([
        Self.transaction(
          9_001, type: GoldenType.module, isBuy: false, quantity: 2, price: 1_000_000,
          location: Self.amarrStation, date: Self.dayZero.addingTimeInterval(2 * Self.day))
      ]),
      journal: Self.sourced([]))
    #expect(runtime.tradeWalletError == nil)
  }

  private static func transaction(
    _ id: Int64, type: Int64, isBuy: Bool, quantity: Int64, price: Double, location: Int64,
    date: Date
  ) -> ESIWalletTransactionDTO {
    ESIWalletTransactionDTO(
      clientID: 9_000, date: date, isBuy: isBuy, quantity: quantity, transactionID: id,
      typeID: type, unitPrice: price, locationID: location, journalRefID: nil,
      isPersonal: true)
  }

  private static func sourced<Value>(_ value: Value) -> Sourced<Value> {
    Sourced(
      state: .fresh, value: value, source: SourceIdentity(provider: "fixture", version: "1"))
  }
}
