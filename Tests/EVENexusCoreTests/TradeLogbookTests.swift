import CSQLite
import Foundation
import Testing

@testable import EVENexusCore

@Suite("Trade logbook")
struct TradeLogbookTests {
  private func entry(
    quantity: Int64 = 100,
    buySide: TradeQuoteSide = .maxBuy,
    transport: Double? = 10_000,
    tax: Double? = 0.036,
    broker: Double? = 0.015,
    status: TradeLogbookStatus = .bought,
    target: OpportunityHubRole = .home,
    sales: [TradeLogbookSale] = []
  ) -> TradeLogbookEntry {
    // Whole seconds: dates are stored as seconds since 1970.
    TradeLogbookEntry(
      createdAt: Date(timeIntervalSince1970: 1_800_000_100),
      updatedAt: Date(timeIntervalSince1970: 1_800_000_200),
      purchasedAt: Date(timeIntervalSince1970: 1_800_000_000),
      typeID: 482,
      typeName: "Miner II",
      quantity: quantity,
      buyUnitPrice: 500_000,
      buySide: buySide,
      buyBrokerFeeRate: 0.01,
      sourceRole: .main,
      sourceLocationName: "Jita IV - Moon 4 - Caldari Navy Assembly Plant",
      targetRole: target,
      targetLocationName: "Home",
      plannedSellUnitPrice: 690_000,
      transportCostTotal: transport,
      salesTaxRate: tax,
      sellBrokerFeeRate: broker,
      status: status,
      notes: "Fixture",
      sales: sales
    )
  }

  private func temporaryStoreURL() -> URL {
    FileManager.default.temporaryDirectory
      .appendingPathComponent("trade-logbook-\(UUID().uuidString)", isDirectory: true)
      .appendingPathComponent("trade", isDirectory: true)
      .appendingPathComponent("trade-logbook.sqlite")
  }

  @Test
  func entriesRoundTripAndUnknownValuesStayUnknown() async throws {
    let url = temporaryStoreURL()
    defer {
      try? FileManager.default.removeItem(
        at: url.deletingLastPathComponent().deletingLastPathComponent()
      )
    }
    let sale = TradeLogbookSale(
      soldAt: Date(timeIntervalSince1970: 1_800_100_000),
      quantity: 40,
      unitPrice: 680_000,
      kind: .listedSellOrder
    )
    var stored = entry(sales: [sale])
    stored.plannedSellUnitPrice = nil
    var unknownTransport = entry(transport: nil)
    unknownTransport.purchasedAt = Date(timeIntervalSince1970: 1_700_000_000)

    let store = try await TradeLogbookStore.open(url: url)
    try await store.save(stored)
    try await store.save(unknownTransport)
    await store.close()

    // Reopening runs the migration again without touching the data.
    let reopened = try await TradeLogbookStore.open(url: url)
    let loaded = try await reopened.entries()
    #expect(loaded.count == 2)
    #expect(loaded.first == stored)
    #expect(loaded.first?.plannedSellUnitPrice == nil)
    #expect(loaded.last?.transportCostTotal == nil)
    #expect(loaded.last?.costPerUnit == nil)
    #expect(loaded.first?.sales == [sale])
    await reopened.close()
  }

  @Test
  func saveReplacesSalesAndDeleteRemovesThem() async throws {
    let url = temporaryStoreURL()
    defer {
      try? FileManager.default.removeItem(
        at: url.deletingLastPathComponent().deletingLastPathComponent()
      )
    }
    let store = try await TradeLogbookStore.open(url: url)
    var value = entry(
      sales: [
        TradeLogbookSale(soldAt: .now, quantity: 10, unitPrice: 1, kind: .directToBuyOrder)
      ]
    )
    try await store.save(value)
    value.sales = []
    value.status = .listed
    try await store.save(value)
    #expect(try await store.entries().first?.sales.isEmpty == true)
    #expect(try await store.entries().first?.status == .listed)

    value.sales = [
      TradeLogbookSale(soldAt: .now, quantity: 5, unitPrice: 2, kind: .listedSellOrder)
    ]
    try await store.save(value)
    try await store.delete(entryID: value.id)
    #expect(try await store.entries().isEmpty)
    await store.close()
  }

  @Test
  func invalidEntriesAreRejectedBeforeWriting() async throws {
    let url = temporaryStoreURL()
    defer {
      try? FileManager.default.removeItem(
        at: url.deletingLastPathComponent().deletingLastPathComponent()
      )
    }
    let store = try await TradeLogbookStore.open(url: url)
    await #expect(throws: TradeLogbookValidationError.soldMoreThanBought) {
      try await store.save(
        entry(
          quantity: 5,
          sales: [
            TradeLogbookSale(soldAt: .now, quantity: 6, unitPrice: 1, kind: .listedSellOrder)
          ]
        )
      )
    }
    await #expect(throws: TradeLogbookValidationError.invalidField("quantity")) {
      try await store.save(entry(quantity: 0))
    }
    await #expect(throws: TradeLogbookValidationError.invalidField("salesTaxRate")) {
      try await store.save(entry(tax: 1.2))
    }
    #expect(try await store.entries().isEmpty)
    await store.close()
  }

  @Test
  func aNewerSchemaVersionIsNotOpenedOrChanged() async throws {
    let url = temporaryStoreURL()
    defer {
      try? FileManager.default.removeItem(
        at: url.deletingLastPathComponent().deletingLastPathComponent()
      )
    }
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    var database: OpaquePointer?
    #expect(sqlite3_open(url.path, &database) == SQLITE_OK)
    let newer = TradeLogbookStore.schemaVersion + 1
    #expect(
      sqlite3_exec(database, "PRAGMA user_version = \(newer)", nil, nil, nil) == SQLITE_OK)
    sqlite3_close(database)

    await #expect(throws: TradeLogbookStoreError.unsupportedSchemaVersion(newer)) {
      _ = try await TradeLogbookStore.open(url: url)
    }
  }

  @Test
  func profitsUseFrozenRatesAndOnlyTheSoldUnits() throws {
    let listed = entry(
      sales: [
        TradeLogbookSale(soldAt: .now, quantity: 40, unitPrice: 680_000, kind: .listedSellOrder),
        TradeLogbookSale(soldAt: .now, quantity: 10, unitPrice: 600_000, kind: .directToBuyOrder),
      ]
    )
    // 500,000 × 1.01 purchase + 10,000 ÷ 100 transport per unit.
    let cost = 500_000 * 1.01 + 100
    #expect(listed.costPerUnit == cost)
    #expect(listed.soldQuantity == 50)
    #expect(listed.openQuantity == 50)
    let listedRevenue: Double = 40 * 680_000 * (1 - 0.036 - 0.015)
    let directRevenue: Double = 10 * 600_000 * (1 - 0.036)
    let revenue = listedRevenue + directRevenue
    let profit = try #require(listed.realizedProfit)
    #expect(abs(profit - (revenue - 50 * cost)) < 1e-6)
    let planned = try #require(listed.plannedProfit)
    #expect(abs(planned - (690_000 * 0.949 - cost) * 100) < 1e-6)

    // Instant purchases carry no broker fee.
    #expect(entry(buySide: .minSell).purchaseCostPerUnit == 500_000)
    // A missing rate keeps the result unknown instead of zero.
    #expect(entry(broker: nil, sales: listed.sales).realizedProfit == nil)
    #expect(entry().realizedProfit == nil)
    // Closed statuses do not count as open quantity.
    #expect(entry(status: .manufacturingIgnored).openQuantity == 0)
    #expect(entry(status: .sold).openQuantity == 0)
  }

  @Test
  func reminderComparesThePlanWithTheCurrentTargetPrice() {
    let value = entry()
    #expect(value.reminder(currentBestSell: 700_000) == .reached(currentBestSell: 700_000))
    #expect(value.reminder(currentBestSell: 690_000) == .reached(currentBestSell: 690_000))
    #expect(value.reminder(currentBestSell: 650_000) == .below(currentBestSell: 650_000))
    #expect(value.reminder(currentBestSell: nil) == .marketUnknown)
    var noPlan = value
    noPlan.plannedSellUnitPrice = nil
    #expect(noPlan.reminder(currentBestSell: 700_000) == .noPlannedPrice)
  }

  @Test
  func openQuantitiesAreSummedPerTypeForOneTargetHub() {
    let entries = [
      entry(quantity: 100),
      entry(
        quantity: 20,
        sales: [TradeLogbookSale(soldAt: .now, quantity: 5, unitPrice: 1, kind: .listedSellOrder)]
      ),
      entry(quantity: 7, target: .coalition),
      entry(quantity: 9, status: .excluded),
    ]
    #expect(TradeLogbookSummary.openQuantities(entries, targetRole: .home) == [482: 115])
    #expect(TradeLogbookSummary.openQuantities(entries, targetRole: .coalition) == [482: 7])
    #expect(TradeLogbookStatus.bought.sortRank < TradeLogbookStatus.excluded.sortRank)
  }

  @Test
  func usageClosesTheWholeEntryAndReturnsToASale() async throws {
    var value = entry(quantity: 800, target: .home)
    #expect(value.usage == .sale(.home))

    value.setUsage(.production)
    #expect(value.status == .manufacturingIgnored)
    #expect(value.usage == .production)
    #expect(value.openQuantity == 0)
    #expect(value.targetRole == .home)

    value.setUsage(.consumption)
    #expect(value.status == .consumed)
    #expect(value.usage == .consumption)
    #expect(value.openQuantity == 0)
    #expect(TradeLogbookSummary.openQuantities([value], targetRole: .home).isEmpty)

    // A sale reopens the entry; an existing open status stays untouched.
    value.setUsage(.sale(.coalition))
    #expect(value.status == .bought)
    #expect(value.usage == .sale(.coalition))
    #expect(value.openQuantity == 800)
    value.status = .listed
    value.setUsage(.sale(.main))
    #expect(value.status == .listed)

    // Hubs first, then production and consumption.
    let consumed = entry(quantity: 3, status: .consumed, target: .main)
    let produced = entry(quantity: 2, status: .manufacturingIgnored, target: .main)
    let coalition = entry(quantity: 1, target: .coalition)
    #expect(
      TradeLogbookSorter.sorted([consumed, produced, coalition], by: .targetHub, ascending: true)
        .map(\.quantity) == [1, 2, 3]
    )

    let url = temporaryStoreURL()
    defer {
      try? FileManager.default.removeItem(
        at: url.deletingLastPathComponent().deletingLastPathComponent()
      )
    }
    let store = try await TradeLogbookStore.open(url: url)
    try await store.save(consumed)
    #expect(try await store.entries().first?.usage == .consumption)
    await store.close()
  }

  @Test
  func bulkUsageChangesOnlyEntriesThatDifferAndFollowsTheEditorRules() async throws {
    let open = entry(quantity: 10, target: .home)
    let produced = entry(quantity: 20, status: .manufacturingIgnored, target: .home)
    let consumed = entry(quantity: 30, status: .consumed, target: .main)
    let soldOut = entry(
      quantity: 5,
      status: .manufacturingIgnored,
      target: .home,
      sales: [
        TradeLogbookSale(
          soldAt: Date(timeIntervalSince1970: 1_800_100_000),
          quantity: 5,
          unitPrice: 700_000,
          kind: .listedSellOrder
        )
      ]
    )
    let names: [OpportunityHubRole: String] = [.coalition: "Coalition Station"]

    // Production: the already produced entry is not changed again, the
    // target hub of the others stays.
    let production = TradeLogbookEntry.applyingUsage(
      .production,
      to: [open, produced, consumed],
      targetLocationNames: names
    )
    #expect(production.map(\.id) == [open.id, consumed.id])
    #expect(production.allSatisfy { $0.usage == .production && $0.openQuantity == 0 })
    #expect(production.map(\.targetRole) == [.home, .main])
    #expect(production.map(\.targetLocationName) == ["Home", "Home"])

    let consumption = TradeLogbookEntry.applyingUsage(
      .consumption,
      to: [open, produced, consumed],
      targetLocationNames: names
    )
    #expect(consumption.map(\.id) == [open.id, produced.id])
    #expect(consumption.allSatisfy { $0.status == .consumed })

    // Back to a sale: a new target hub takes its current location name, an
    // unknown name stays unknown, and fully sold units close as sold.
    let sale = TradeLogbookEntry.applyingUsage(
      .sale(.coalition),
      to: [open, consumed, soldOut],
      targetLocationNames: names
    )
    #expect(sale.map(\.id) == [open.id, consumed.id, soldOut.id])
    #expect(sale.allSatisfy { $0.usage == .sale(.coalition) })
    #expect(sale.map(\.targetLocationName) == ["Coalition Station", "Coalition Station", "Coalition Station"])
    #expect(sale.map(\.status) == [.bought, .bought, .sold])
    let unnamed = TradeLogbookEntry.applyingUsage(
      .sale(.main),
      to: [open],
      targetLocationNames: names
    )
    #expect(unnamed.first?.targetRole == .main)
    #expect(unnamed.first?.targetLocationName == nil)
    #expect(
      TradeLogbookEntry.applyingUsage(.sale(.home), to: [open], targetLocationNames: names)
        .isEmpty
    )
  }

  @Test
  func sortingUsesTypedValuesAndKeepsUnknownCostsLast() {
    var cheap = entry(quantity: 10)
    cheap.buyUnitPrice = 1
    var unknownCost = entry(quantity: 20, transport: nil)
    unknownCost.buyUnitPrice = 2
    let expensive = entry(quantity: 30)
    let entries = [unknownCost, expensive, cheap]

    #expect(
      TradeLogbookSorter.sorted(entries, by: .costPerUnit, ascending: true)
        .map(\.quantity) == [10, 30, 20]
    )
    #expect(
      TradeLogbookSorter.sorted(entries, by: .costPerUnit, ascending: false)
        .map(\.quantity) == [20, 30, 10]
    )
    #expect(
      TradeLogbookSorter.sorted(entries, by: .quantity, ascending: true)
        .map(\.quantity) == [10, 20, 30]
    )
    let prices = [expensive.id: 700_000.0]
    #expect(
      TradeLogbookSorter.sorted(
        entries, by: .currentBestSell, ascending: true, currentBestSell: prices
      ).first?.id == expensive.id
    )
  }

  private func transaction(
    _ id: Int64,
    isBuy: Bool = true,
    quantity: Int64 = 10,
    price: Double = 100,
    location: Int64? = 60_003_760
  ) -> ESIWalletTransactionDTO {
    ESIWalletTransactionDTO(
      clientID: 9_000,
      date: Date(timeIntervalSince1970: 1_800_000_000 + Double(id)),
      isBuy: isBuy,
      quantity: quantity,
      transactionID: id,
      typeID: 482,
      unitPrice: price,
      locationID: location,
      journalRefID: location == nil ? nil : 50_000 + id,
      isPersonal: location == nil ? nil : true
    )
  }

  private func sourced<Value>(
    _ value: Value?,
    _ state: DataFreshness = .fresh,
    diagnostics: [String] = []
  ) -> Sourced<Value> {
    Sourced(
      state: state,
      value: value,
      source: SourceIdentity(provider: "fixture", version: "1"),
      diagnostics: diagnostics
    )
  }

  @Test
  func walletHandOversAreIdempotentAndKeepOlderRows() async throws {
    let url = temporaryStoreURL()
    defer {
      try? FileManager.default.removeItem(
        at: url.deletingLastPathComponent().deletingLastPathComponent()
      )
    }
    let store = try await TradeLogbookStore.open(url: url)
    let journal = [
      ESIWalletJournalDTO(
        amount: -36,
        contextID: 2,
        contextIDType: "market_transaction_id",
        date: Date(timeIntervalSince1970: 1_800_000_002),
        journalID: 77,
        refType: "transaction_tax",
        tax: nil
      )
    ]
    let first = try await store.recordWallet(
      characterID: 91,
      characterName: "Trader",
      transactions: sourced([transaction(1), transaction(2, isBuy: false)]),
      journal: sourced(journal),
      at: Date(timeIntervalSince1970: 1_800_001_000)
    )
    #expect(first == TradeWalletRecordResult(
      newTransactions: 2, newJournalEntries: 1, skippedInvalidTransactions: 0
    ))

    // The next ESI window no longer contains transaction 1; it stays stored.
    let second = try await store.recordWallet(
      characterID: 91,
      characterName: "Trader",
      transactions: sourced([
        transaction(2, isBuy: false),
        transaction(3),
        transaction(4, quantity: 0),
      ]),
      journal: sourced(journal),
      at: Date(timeIntervalSince1970: 1_800_002_000)
    )
    #expect(second == TradeWalletRecordResult(
      newTransactions: 1, newJournalEntries: 0, skippedInvalidTransactions: 1
    ))
    let stored = try await store.walletTransactions(characterID: 91)
    #expect(stored.map(\.transactionID) == [1, 2, 3])
    #expect(stored.first?.locationID == 60_003_760)
    #expect(stored.first?.isPersonal == true)
    #expect(try await store.walletJournal(characterID: 91).first?.refType == "transaction_tax")

    let status = try #require(try await store.walletSyncStatuses().first)
    #expect(status.characterName == "Trader")
    #expect(status.storedTransactionCount == 3)
    #expect(status.storedJournalCount == 1)
    #expect(status.transactionsSyncedAt == Date(timeIntervalSince1970: 1_800_002_000))
    await store.close()
  }

  @Test
  func missingScopeIsRecordedWithoutLosingTheLastSuccess() async throws {
    let url = temporaryStoreURL()
    defer {
      try? FileManager.default.removeItem(
        at: url.deletingLastPathComponent().deletingLastPathComponent()
      )
    }
    let store = try await TradeLogbookStore.open(url: url)
    try await store.recordWallet(
      characterID: 91,
      characterName: "Trader",
      transactions: sourced([transaction(1, location: nil)]),
      journal: sourced([]),
      at: Date(timeIntervalSince1970: 1_800_000_000)
    )
    try await store.recordWallet(
      characterID: 91,
      characterName: "Trader",
      transactions: sourced(nil, .forbidden, diagnostics: ["esi.missing-scope"]),
      journal: sourced(nil, .forbidden),
      at: Date(timeIntervalSince1970: 1_800_009_000)
    )

    let status = try #require(try await store.walletSyncStatuses().first)
    #expect(status.transactionsState == .forbidden)
    #expect(status.attemptedAt == Date(timeIntervalSince1970: 1_800_009_000))
    #expect(status.transactionsSyncedAt == Date(timeIntervalSince1970: 1_800_000_000))
    #expect(status.diagnostics == ["esi.missing-scope"])
    #expect(status.storedTransactionCount == 1)
    // Fields an old snapshot lacked stay unknown.
    let stored = try #require(try await store.walletTransactions().first)
    #expect(stored.locationID == nil)
    #expect(stored.journalRefID == nil)
    #expect(stored.isPersonal == nil)
    await store.close()
  }

  @Test
  func aVersionOneLogbookIsMigratedWithoutLosingEntries() async throws {
    let url = temporaryStoreURL()
    defer {
      try? FileManager.default.removeItem(
        at: url.deletingLastPathComponent().deletingLastPathComponent()
      )
    }
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    // The exact schema written by P5 (version 1) with one purchase.
    var database: OpaquePointer?
    #expect(sqlite3_open(url.path, &database) == SQLITE_OK)
    #expect(
      sqlite3_exec(
        database,
        """
        CREATE TABLE trade_purchases (
          id TEXT PRIMARY KEY, created_at REAL NOT NULL, updated_at REAL NOT NULL,
          purchased_at REAL NOT NULL, type_id INTEGER NOT NULL,
          type_name TEXT NOT NULL, quantity INTEGER NOT NULL CHECK (quantity > 0),
          buy_unit_price REAL NOT NULL, buy_side TEXT NOT NULL,
          buy_broker_fee_rate REAL, source_role TEXT NOT NULL,
          source_location_name TEXT, target_role TEXT NOT NULL,
          target_location_name TEXT, planned_sell_unit_price REAL,
          transport_cost_total REAL, sales_tax_rate REAL,
          sell_broker_fee_rate REAL, status TEXT NOT NULL,
          notes TEXT NOT NULL DEFAULT ''
        );
        CREATE TABLE trade_sales (
          id TEXT PRIMARY KEY,
          purchase_id TEXT NOT NULL REFERENCES trade_purchases(id) ON DELETE CASCADE,
          sold_at REAL NOT NULL, quantity INTEGER NOT NULL CHECK (quantity > 0),
          unit_price REAL NOT NULL, kind TEXT NOT NULL
        );
        INSERT INTO trade_purchases VALUES (
          '00000000-0000-0000-0000-000000000001', 1, 2, 3, 482, 'Miner II', 4,
          500, 'minSell', NULL, 'main', NULL, 'home', NULL, 600, 10, 0.036,
          0.015, 'bought', ''
        );
        INSERT INTO trade_sales VALUES (
          '00000000-0000-0000-0000-000000000002',
          '00000000-0000-0000-0000-000000000001', 4, 1, 650, 'listedSellOrder'
        );
        PRAGMA user_version = 1;
        """,
        nil, nil, nil
      ) == SQLITE_OK
    )
    sqlite3_close(database)

    let migrated = try await TradeLogbookStore.open(url: url)
    let loaded = try await migrated.entries()
    #expect(loaded.count == 1)
    #expect(loaded.first?.buySideSource == .manual)
    #expect(loaded.first?.walletLink == nil)
    #expect(loaded.first?.transportEstimated == false)
    #expect(loaded.first?.sales.first?.kindSource == .manual)
    #expect(loaded.first?.sales.first?.salesTaxPaid == nil)
    #expect(try await migrated.walletSyncStatuses().isEmpty)
    try await migrated.recordWallet(
      characterID: 1,
      characterName: "A",
      transactions: sourced([transaction(1)]),
      journal: sourced([])
    )
    #expect(try await migrated.walletTransactions().count == 1)
    await migrated.close()
  }

  @Test
  func walletLinksOrdersAndSettingsArePersisted() async throws {
    let url = temporaryStoreURL()
    defer {
      try? FileManager.default.removeItem(
        at: url.deletingLastPathComponent().deletingLastPathComponent()
      )
    }
    let store = try await TradeLogbookStore.open(url: url)
    var linked = entry(
      sales: [
        TradeLogbookSale(
          soldAt: Date(timeIntervalSince1970: 1_800_100_000),
          quantity: 2,
          unitPrice: 700_000,
          kind: .directToBuyOrder,
          kindSource: .detected,
          salesTaxPaid: 50_400,
          walletLink: TradeWalletLink(characterID: 91, transactionID: 9)
        )
      ]
    )
    linked.walletLink = TradeWalletLink(characterID: 91, transactionID: 8)
    linked.buySideSource = .assumed
    linked.transportEstimated = true
    try await store.save([linked, entry(quantity: 3)])
    #expect(try await store.entries().first { $0.id == linked.id } == linked)

    // A second purchase entry for the same wallet transaction is refused.
    var duplicate = entry(quantity: 1)
    duplicate.walletLink = linked.walletLink
    await #expect(throws: TradeLogbookStoreError.self) {
      try await store.save(duplicate)
    }

    try await store.setSetting("wallet-import-start", value: "1800000000")
    #expect(try await store.setting("wallet-import-start") == "1800000000")
    try await store.setSetting("wallet-import-start", value: nil)
    #expect(try await store.setting("wallet-import-start") == nil)

    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let order = try decoder.decode(
      ESICharacterOrderDTO.self,
      from: Data(
        #"{"duration":90,"is_buy_order":true,"issued":"2026-10-22T10:00:00Z","location_id":60003760,"order_id":5,"price":99.5,"type_id":482,"volume_remain":3}"#
          .utf8
      )
    )
    try await store.recordWallet(
      characterID: 91,
      characterName: "Trader",
      transactions: sourced([]),
      journal: sourced([]),
      orders: [sourced([order]), sourced([])],
      at: Date(timeIntervalSince1970: 1_800_000_000)
    )
    let stored = try #require(try await store.walletOrders().first)
    #expect(stored.isBuy)
    #expect(stored.duration == 90)
    #expect(stored.issued != nil)
    #expect(
      try await store.walletSyncStatuses().first?.ordersSyncedAt
        == Date(timeIntervalSince1970: 1_800_000_000)
    )
    await store.close()
  }

  @Test
  func walletTransactionsDecodeTheP6FieldsAndOldSnapshots() throws {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let current = try decoder.decode(
      ESIWalletTransactionDTO.self,
      from: Data(
        #"{"client_id":1,"date":"2026-10-22T10:00:00Z","is_buy":true,"is_personal":true,"journal_ref_id":5,"location_id":60003760,"quantity":2,"transaction_id":3,"type_id":34,"unit_price":4.5}"#
          .utf8
      )
    )
    #expect(current.locationID == 60_003_760)
    #expect(current.journalRefID == 5)
    #expect(current.isPersonal == true)
    let legacy = try decoder.decode(
      ESIWalletTransactionDTO.self,
      from: Data(
        #"{"client_id":1,"date":"2026-10-22T10:00:00Z","is_buy":true,"quantity":2,"transaction_id":3,"type_id":34,"unit_price":4.5}"#
          .utf8
      )
    )
    #expect(legacy.locationID == nil)
    #expect(legacy.isPersonal == nil)
  }

  @Test
  func schemaFourKeepsPartyIDsAndContractItemsAndMigratesVersionThree() async throws {
    let url = temporaryStoreURL()
    defer {
      try? FileManager.default.removeItem(
        at: url.deletingLastPathComponent().deletingLastPathComponent()
      )
    }
    func journal(parties: Bool) -> [ESIWalletJournalDTO] {
      [
        ESIWalletJournalDTO(
          amount: 6_200_000_000,
          contextID: 55,
          contextIDType: "contract_id",
          date: Date(timeIntervalSince1970: 1_800_000_010),
          journalID: 7,
          refType: "contract_price",
          firstPartyID: parties ? 500 : nil,
          secondPartyID: parties ? 91 : nil
        )
      ]
    }
    let since = Date(timeIntervalSince1970: 1_800_000_000)
    // A version 3 file: the store as written before, without the new parts.
    do {
      let store = try await TradeLogbookStore.open(url: url)
      try await store.recordWallet(
        characterID: 91, characterName: "Seller",
        transactions: sourced([]), journal: sourced(journal(parties: false)))
      await store.close()
    }
    var database: OpaquePointer?
    #expect(sqlite3_open(url.path, &database) == SQLITE_OK)
    #expect(
      sqlite3_exec(
        database,
        """
        ALTER TABLE wallet_journal DROP COLUMN first_party_id;
        ALTER TABLE wallet_journal DROP COLUMN second_party_id;
        DROP TABLE wallet_contract_items;
        PRAGMA user_version = 3;
        """,
        nil, nil, nil
      ) == SQLITE_OK
    )
    sqlite3_close(database)

    let store = try await TradeLogbookStore.open(url: url)
    let migrated = try #require(try await store.walletJournal().first)
    #expect(migrated.amount == 6_200_000_000 && migrated.contextID == 55)
    #expect(migrated.firstPartyID == nil && migrated.secondPartyID == nil)
    #expect(try await store.walletContractItems().isEmpty)
    #expect(
      try await store.paidContractIDsWithoutItems(characterID: 91, since: since) == [55])
    #expect(
      try await store.paidContractIDsWithoutItems(
        characterID: 91, since: Date(timeIntervalSince1970: 1_800_000_011)
      ).isEmpty)

    // A later hand-over fills the party IDs of the stored row.
    try await store.recordWallet(
      characterID: 91, characterName: "Seller",
      transactions: sourced([]), journal: sourced(journal(parties: true)))
    let filled = try #require(try await store.walletJournal().first)
    #expect(filled.firstPartyID == 500 && filled.secondPartyID == 91)
    #expect(try await store.walletJournal().count == 1)

    let items = [
      ESIPrivateContractItemDTO(
        isIncluded: true, quantity: 1, rawQuantity: nil, recordID: 1, typeID: 28844),
      ESIPrivateContractItemDTO(
        isIncluded: false, quantity: 0, rawQuantity: nil, recordID: 2, typeID: 34),
    ]
    try await store.recordContractItems(characterID: 91, contractID: 55, items: items)
    try await store.recordContractItems(characterID: 91, contractID: 55, items: items)
    #expect(
      try await store.walletContractItems() == [
        TradeWalletContractItem(
          characterID: 91, contractID: 55, recordID: 1, typeID: 28844, quantity: 1,
          isIncluded: true)
      ])
    #expect(
      try await store.paidContractIDsWithoutItems(characterID: 91, since: since).isEmpty)
  }

}

@Suite("Trade wallet reconciliation")
struct TradeWalletReconcilerTests {
  private let jita: Int64 = 60_003_760
  private let home: Int64 = 1_000
  private let coalition: Int64 = 2_000
  private let start = Date(timeIntervalSince1970: 1_800_000_000)

  private func day(_ offset: Double) -> Date {
    start.addingTimeInterval(offset * 86_400)
  }

  private func transaction(
    _ id: Int64,
    character: Int64 = 91,
    type: Int64 = 482,
    isBuy: Bool,
    quantity: Int64,
    price: Double = 100,
    location: Int64?,
    date: Date
  ) -> TradeWalletTransaction {
    TradeWalletTransaction(
      characterID: character,
      transactionID: id,
      date: date,
      typeID: type,
      quantity: quantity,
      unitPrice: price,
      isBuy: isBuy,
      clientID: 1,
      locationID: location,
      journalRefID: nil,
      isPersonal: true
    )
  }

  private var context: TradeReconciliationContext {
    TradeReconciliationContext(
      startDate: start,
      hubLocations: [.main: jita, .home: home, .coalition: coalition],
      hubNames: [.main: "Jita", .home: "Home", .coalition: "Coalition"],
      fees: [
        .main: TradeHubFees(salesTaxRate: 0.036, brokerFeeRate: 0.01),
        .home: TradeHubFees(salesTaxRate: 0.036, brokerFeeRate: 0.015),
        .coalition: TradeHubFees(salesTaxRate: 0.04, brokerFeeRate: 0.02),
      ],
      manufacturingTypeIDs: [483],
      transportBases: [
        TradeRoute(source: .main, target: .home): TradeTransportBasis(
          legs: [.courier(TradeCourierLeg(origin: "Jita", destination: "Home", iskPerCubicMeter: 1_000))]
        ),
        TradeRoute(source: .home, target: .coalition): TradeTransportBasis(
          legs: [
            .jumpFreighter(
              TradeJumpFreighterLeg(
                origin: "Home", destination: "Coalition",
                costPerFlight: 30_000_000, usableCargoCapacityM3: 300_000
              )
            )
          ]
        ),
      ],
      packagedVolumes: [482: 10, 483: 1],
      typeNames: [482: "Miner II", 483: "Tritanium"],
      charactersWithOrders: [91],
      now: day(10)
    )
  }

  private var orders: [TradeWalletOrder] {
    [
      TradeWalletOrder(
        characterID: 91, orderID: 1, typeID: 482, locationID: jita, isBuy: true,
        price: 100, issued: day(0), duration: 90
      ),
      TradeWalletOrder(
        characterID: 91, orderID: 2, typeID: 482, locationID: home, isBuy: false,
        price: 150, issued: day(2), duration: 90
      ),
    ]
  }

  private var transactions: [TradeWalletTransaction] {
    [
      transaction(1, isBuy: true, quantity: 10, location: jita, date: day(1)),
      transaction(2, character: 92, type: 483, isBuy: true, quantity: 1_000, price: 4, location: jita, date: day(1)),
      transaction(3, isBuy: true, quantity: 7, location: jita, date: day(-1)),
      transaction(4, isBuy: true, quantity: 7, location: 5_555, date: day(1)),
      transaction(5, isBuy: true, quantity: 5, location: home, date: day(2)),
      transaction(6, isBuy: false, quantity: 12, price: 150, location: home, date: day(3)),
      transaction(7, isBuy: false, quantity: 3, price: 160, location: coalition, date: day(4)),
      transaction(8, type: 999, isBuy: false, quantity: 1, location: home, date: day(4)),
      transaction(9, type: 777, isBuy: true, quantity: 1, location: jita, date: day(1)),
    ]
  }

  private var journal: [TradeWalletJournalEntry] {
    [
      TradeWalletJournalEntry(
        characterID: 91, journalID: 1, date: day(3), refType: "transaction_tax",
        amount: -54, contextID: 6, contextIDType: "market_transaction_id",
        tax: nil, description: nil
      )
    ]
  }

  @Test
  func purchasesBecomeEntriesWithDetectedOrAssumedOrderType() throws {
    let result = TradeWalletReconciler.reconcile(
      entries: [], transactions: transactions, journal: journal,
      orders: orders, context: context
    )
    let entries = result.changedEntries
    // Before the start date, outside the hubs and unnamed types are skipped.
    #expect(Set(entries.compactMap(\.walletLink?.transactionID)) == [1, 2, 5])
    #expect(result.unresolvedTypePurchases == 1)

    let imported = try #require(entries.first { $0.walletLink?.transactionID == 1 })
    #expect(imported.sourceRole == .main)
    #expect(imported.targetRole == .home)
    #expect(imported.buySide == .maxBuy)
    #expect(imported.buySideSource == .detected)
    #expect(imported.buyBrokerFeeRate == 0.01)
    #expect(imported.transportEstimated)
    // 100 m³ × 1,000 ISK = 100,000 → one contract rounded to 1,000,000.
    #expect(imported.transportCostTotal == 1_000_000)
    #expect(imported.salesTaxRate == 0.036)
    #expect(imported.sellBrokerFeeRate == 0.015)

    let material = try #require(entries.first { $0.walletLink?.transactionID == 2 })
    #expect(material.status == .manufacturingIgnored)
    #expect(material.buySide == .minSell)
    #expect(material.buySideSource == .assumed)

    // A Home purchase now goes to the Coalition Hub (no station trading).
    let towardsCoalition = try #require(entries.first { $0.walletLink?.transactionID == 5 })
    #expect(towardsCoalition.sourceRole == .home)
    #expect(towardsCoalition.targetRole == .coalition)
    // 5 × 10 m³ fit into one flight of 30,000,000 ISK.
    #expect(towardsCoalition.transportCostTotal == 30_000_000)
    #expect(towardsCoalition.transportEstimated)
    #expect(towardsCoalition.salesTaxRate == 0.04)
  }

  @Test
  func purchasesStayInTheirHubWhenTheOtherHubIsTheSamePlace() throws {
    let shared = TradeReconciliationContext(
      startDate: start,
      hubLocations: [.main: jita, .home: home, .coalition: home],
      fees: [:],
      manufacturingTypeIDs: [],
      transportBases: [:],
      packagedVolumes: [:],
      typeNames: [482: "Miner II"],
      charactersWithOrders: [],
      now: day(10)
    )
    let result = TradeWalletReconciler.reconcile(
      entries: [],
      transactions: [transaction(1, isBuy: true, quantity: 2, location: home, date: day(1))],
      journal: [], orders: [], context: shared
    )
    let entry = try #require(result.changedEntries.first)
    #expect(entry.sourceRole == .home)
    #expect(entry.targetRole == .home)
    #expect(entry.transportCostTotal == 0)
    #expect(!entry.transportEstimated)
  }

  @Test
  func salesAreAssignedFirstInFirstOutPerItemAndTargetHub() throws {
    let result = TradeWalletReconciler.reconcile(
      entries: [], transactions: transactions, journal: journal,
      orders: orders, context: context
    )
    let imported = try #require(result.changedEntries.first { $0.walletLink?.transactionID == 1 })
    let towardsCoalition = try #require(result.changedEntries.first { $0.walletLink?.transactionID == 5 })
    #expect(imported.soldQuantity == 10)
    #expect(imported.status == .sold)
    // The Coalition sale goes to the Home purchase with target Coalition.
    #expect(towardsCoalition.soldQuantity == 3)
    #expect(towardsCoalition.status == .bought)

    let sale = try #require(imported.sales.first)
    #expect(sale.kind == .listedSellOrder)
    #expect(sale.kindSource == .detected)
    // 54 ISK tax for 12 units → 45 ISK for the 10 assigned units.
    #expect(sale.salesTaxPaid == 45)
    #expect(towardsCoalition.sales.first?.salesTaxPaid == nil)
    let profit = try #require(imported.realizedProfit)
    let revenue = 1_500.0 - 45 - 1_500 * 0.015
    let cost = 10 * (100 * 1.01 + 100_000)
    #expect(abs(profit - (revenue - cost)) < 1e-6)

    // Two units of the Home sale find no further purchase with target Home;
    // the unknown item's sale is not listed.
    #expect(result.unassignedSales.map(\.link.transactionID) == [6])
    #expect(result.unassignedSales.first?.hubRoles == [.home])
    #expect(result.unassignedSales.first?.remainingQuantity == 2)
    // 54 ISK tax for 12 units → 9 ISK for the remaining 2.
    #expect(result.unassignedSales.first?.salesTaxPaid == 54)
  }

  @Test
  func aSecondRunAddsNothing() {
    let first = TradeWalletReconciler.reconcile(
      entries: [], transactions: transactions, journal: journal,
      orders: orders, context: context
    )
    let second = TradeWalletReconciler.reconcile(
      entries: first.changedEntries, transactions: transactions, journal: journal,
      orders: orders, context: context
    )
    #expect(second.changedEntries.isEmpty)
    #expect(second.unassignedSales == first.unassignedSales)
  }

  @Test
  func withoutOrderDataSalesAreAssumedOwnSellOrders() throws {
    let unknownOrders = TradeReconciliationContext(
      startDate: start,
      hubLocations: [.main: jita, .home: home],
      fees: [:],
      manufacturingTypeIDs: [],
      transportBases: [:],
      packagedVolumes: [:],
      typeNames: [482: "Miner II"],
      charactersWithOrders: [],
      now: day(10)
    )
    let result = TradeWalletReconciler.reconcile(
      entries: [],
      transactions: [
        transaction(1, isBuy: true, quantity: 2, location: home, date: day(1)),
        transaction(2, isBuy: false, quantity: 1, location: home, date: day(2)),
      ],
      journal: [], orders: [], context: unknownOrders
    )
    let entry = try #require(result.changedEntries.first)
    #expect(entry.buySide == .minSell)
    #expect(entry.buySideSource == .assumed)
    #expect(entry.sales.first?.kind == .listedSellOrder)
    #expect(entry.sales.first?.kindSource == .assumed)
    // Unknown fees keep the profit unknown instead of zero.
    #expect(entry.realizedProfit == nil)
  }

  @Test
  func unassignedSalesCanBeAssignedManually() throws {
    let first = TradeWalletReconciler.reconcile(
      entries: [], transactions: transactions, journal: journal,
      orders: orders, context: context
    )
    let towardsCoalition = try #require(first.changedEntries.first { $0.walletLink?.transactionID == 5 })
    let sale = try #require(first.unassignedSales.first)
    let assigned = try #require(
      TradeWalletReconciler.assign(sale, to: towardsCoalition, now: day(11))
    )
    #expect(assigned.soldQuantity == 5)
    #expect(assigned.status == .sold)
    #expect(assigned.sales.last?.walletLink == sale.link)
    // 54 ISK tax of the 12-unit sale → 9 ISK for the 2 assigned units.
    #expect(assigned.sales.last?.salesTaxPaid == 9)

    let rerun = TradeWalletReconciler.reconcile(
      entries: first.changedEntries.map { $0.id == assigned.id ? assigned : $0 },
      transactions: transactions, journal: journal, orders: orders, context: context
    )
    #expect(rerun.unassignedSales.isEmpty)
    #expect(TradeWalletReconciler.assign(sale, to: assigned) == nil)
  }

  @Test
  func unitsUsedAsProductionSaleReceiptAreNotTakenAgain() throws {
    let link = TradeWalletLink(characterID: 91, transactionID: 2)
    func run(_ used: [TradeWalletLink: Int64]) -> TradeReconciliationResult {
      TradeWalletReconciler.reconcile(
        entries: [],
        transactions: [
          transaction(1, isBuy: true, quantity: 5, location: jita, date: day(1)),
          transaction(2, isBuy: false, quantity: 3, location: home, date: day(2)),
        ],
        journal: [], orders: [],
        context: TradeReconciliationContext(
          startDate: start,
          hubLocations: [.main: jita, .home: home],
          fees: [:],
          manufacturingTypeIDs: [],
          transportBases: [:],
          packagedVolumes: [:],
          typeNames: [482: "Miner II"],
          charactersWithOrders: [],
          productionSaleQuantities: used,
          now: day(10)
        )
      )
    }
    #expect(run([:]).changedEntries.first?.sales.map(\.quantity) == [3])
    // Two of the three units belong to a production; one is left for trade.
    #expect(run([link: 2]).changedEntries.first?.sales.map(\.quantity) == [1])
    let whole = run([link: 3])
    #expect(whole.changedEntries.first?.sales.isEmpty == true)
    #expect(whole.unassignedSales.isEmpty)
  }

}

@Suite("Trade logbook sale list")
struct TradeSalesLedgerTests {
  private let jita: Int64 = 60_003_760
  private let home: Int64 = 1_000
  private let start = Date(timeIntervalSince1970: 1_800_000_000)

  private func day(_ offset: Double) -> Date {
    start.addingTimeInterval(offset * 86_400)
  }

  private func sale(
    _ id: Int64,
    type: Int64 = 482,
    quantity: Int64,
    price: Double = 100,
    location: Int64?,
    date: Double,
    isBuy: Bool = false
  ) -> TradeWalletTransaction {
    TradeWalletTransaction(
      characterID: 91, transactionID: id, date: day(date), typeID: type,
      quantity: quantity, unitPrice: price, isBuy: isBuy, clientID: 1,
      locationID: location, journalRefID: nil, isPersonal: true)
  }

  private func booking(
    _ id: Int64,
    _ refType: String,
    amount: Double?,
    contract: Int64? = nil,
    transaction: Int64? = nil,
    date: Double = 3
  ) -> TradeWalletJournalEntry {
    TradeWalletJournalEntry(
      characterID: 91, journalID: id, date: day(date), refType: refType, amount: amount,
      contextID: contract ?? transaction,
      contextIDType: contract != nil
        ? "contract_id" : transaction != nil ? "market_transaction_id" : nil,
      tax: nil, description: nil)
  }

  private func item(contract: Int64, record: Int64, type: Int64, quantity: Int64)
    -> TradeWalletContractItem
  {
    TradeWalletContractItem(
      characterID: 91, contractID: contract, recordID: record, typeID: type,
      quantity: quantity, isIncluded: true)
  }

  private var records: [TradeSaleRecord] {
    TradeSalesLedger.walletRecords(
      transactions: [
        sale(1, quantity: 12, price: 150, location: home, date: 3),
        sale(2, quantity: 3, price: 160, location: jita, date: 4),
        sale(3, quantity: 1, location: 5_555, date: 5),
        sale(4, quantity: 2, location: nil, date: 6),
        sale(5, quantity: 9, location: jita, date: 1, isBuy: true),
      ],
      journal: [
        booking(1, "transaction_tax", amount: -54, transaction: 1),
        booking(2, "contract_price", amount: 1_000, contract: 77, date: 2),
        booking(3, "contract_brokers_fee", amount: -20, contract: 77),
        booking(4, "contract_sales_tax", amount: -10, contract: 77),
        booking(5, "contract_price", amount: 500, contract: 78, date: 2),
        booking(6, "contract_price", amount: 300, contract: 79, date: 2),
        booking(7, "contract_deposit_sales_tax", amount: -5, contract: 79),
        booking(8, "contract_price", amount: -400, contract: 80, date: 2),
        booking(9, "player_donation", amount: 2_000, date: 2),
      ],
      contractItems: [
        item(contract: 77, record: 1, type: 482, quantity: 4),
        item(contract: 78, record: 1, type: 482, quantity: 2),
        item(contract: 78, record: 2, type: 483, quantity: 5),
      ],
      orders: [
        TradeWalletOrder(
          characterID: 91, orderID: 1, typeID: 482, locationID: home, isBuy: false,
          price: 150, issued: day(2), duration: 90)
      ],
      hubLocations: [.main: jita, .home: home],
      charactersWithOrders: [91]
    )
  }

  @Test
  func walletSalesListMarketSalesAndOwnContractsButNoPurchasesOrTransfers() throws {
    let records = records
    #expect(
      records.map(\.id) == [
        "contract:91:2", "contract:91:5", "contract:91:6",
        "market:91:1", "market:91:2", "market:91:3", "market:91:4",
      ])

    let listed = try #require(records.first { $0.id == "market:91:1" })
    #expect(listed.source == .market)
    #expect(listed.content == .item(typeID: 482))
    #expect(listed.quantity == 12)
    #expect(listed.grossAmount == 1_800)
    #expect(listed.place == .hub(.home))
    #expect(listed.kind == .listedSellOrder)
    #expect(listed.kindSource == .detected)
    #expect(listed.salesTaxPaid == 54)
    #expect(listed.feeAmount == 54)
    #expect(listed.walletLink == TradeWalletLink(characterID: 91, transactionID: 1))

    // No own order at Jita: a detected direct sale.
    let direct = try #require(records.first { $0.id == "market:91:2" })
    #expect(direct.place == .hub(.main))
    #expect(direct.kind == .directToBuyOrder)
    #expect(direct.salesTaxPaid == nil)
    #expect(records.first { $0.id == "market:91:3" }?.place == .outsideHubs)
    let unknownPlace = try #require(records.first { $0.id == "market:91:4" })
    #expect(unknownPlace.place == .unknown)
    #expect(unknownPlace.kindSource == .assumed)

    let single = try #require(records.first { $0.id == "contract:91:2" })
    #expect(single.source == .contract)
    #expect(single.content == .item(typeID: 482))
    #expect(single.quantity == 4)
    #expect(single.unitPrice == 250)
    #expect(single.grossAmount == 1_000)
    #expect(single.kind == nil)
    #expect(single.contractFee == .known(30))
    #expect(single.feeAmount == 30)
    #expect(single.journalLink == TradeWalletJournalLink(characterID: 91, journalID: 2))

    let several = try #require(records.first { $0.id == "contract:91:5" })
    #expect(several.content == .severalItems)
    #expect(several.quantity == 7)
    #expect(several.unitPrice == nil)
    #expect(several.contractFee == ProductionContractFee.none)
    #expect(several.feeAmount == nil)

    let unknownItems = try #require(records.first { $0.id == "contract:91:6" })
    #expect(unknownItems.content == .unknownItems)
    #expect(unknownItems.quantity == nil)
    #expect(unknownItems.unitPrice == nil)
    #expect(unknownItems.contractFee == .unknown)
    #expect(unknownItems.feeAmount == nil)
  }

  @Test
  func onlySalesEnteredByHandAreListedFromTheLogbook() {
    let typed = TradeLogbookSale(
      soldAt: day(2), quantity: 4, unitPrice: 120, kind: .directToBuyOrder)
    let fromWallet = TradeLogbookSale(
      soldAt: day(3), quantity: 5, unitPrice: 150, kind: .listedSellOrder,
      kindSource: .detected,
      walletLink: TradeWalletLink(characterID: 91, transactionID: 1))
    let entry = TradeLogbookEntry(
      typeID: 482, typeName: "Miner II", quantity: 20, buyUnitPrice: 90,
      buySide: .minSell, buyBrokerFeeRate: nil, sourceRole: .main,
      sourceLocationName: nil, targetRole: .home, targetLocationName: nil,
      plannedSellUnitPrice: nil, transportCostTotal: 0, salesTaxRate: 0.036,
      sellBrokerFeeRate: 0.015, sales: [typed, fromWallet])

    let records = TradeSalesLedger.manualRecords([entry])
    #expect(records.map(\.id) == ["manual:\(typed.id.uuidString)"])
    let record = records[0]
    #expect(record.source == .manual)
    #expect(record.characterID == nil)
    #expect(record.content == .item(typeID: 482))
    #expect(record.quantity == 4)
    #expect(record.grossAmount == 480)
    #expect(record.place == .unknown)
    #expect(record.kind == .directToBuyOrder)
    #expect(record.logbookEntryID == entry.id)

    let assignment = TradeSalesLedger.assignments(
      for: records, entries: [entry], productionSales: [],
      plannerArchiveMarket: [:], plannerArchiveJournal: [:])
    #expect(assignment[record.id]?.state == .logbook)
    #expect(assignment[record.id]?.openUnits == 0)
  }

  @Test
  func assignmentsShowWhereTheUnitsOfASaleWent() throws {
    let records = records
    let wholeSale = TradeWalletLink(characterID: 91, transactionID: 1)
    let entry = TradeLogbookEntry(
      typeID: 482, typeName: "Miner II", quantity: 20, buyUnitPrice: 90,
      buySide: .minSell, buyBrokerFeeRate: nil, sourceRole: .main,
      sourceLocationName: nil, targetRole: .home, targetLocationName: nil,
      plannedSellUnitPrice: nil, transportCostTotal: 0, salesTaxRate: 0.036,
      sellBrokerFeeRate: 0.015,
      sales: [
        TradeLogbookSale(
          soldAt: day(3), quantity: 5, unitPrice: 150, kind: .listedSellOrder,
          walletLink: wholeSale),
        TradeLogbookSale(
          soldAt: day(4), quantity: 1, unitPrice: 160, kind: .directToBuyOrder,
          walletLink: TradeWalletLink(characterID: 91, transactionID: 2)),
      ])
    let production = [
      ProductionJobSale(
        jobID: 7, source: .market, characterID: 91, referenceID: 1, soldAt: day(3),
        quantity: 4, grossAmount: 600, assignment: .fifo),
      ProductionJobSale(
        jobID: 8, source: .contract, characterID: 91, referenceID: 2, soldAt: day(2),
        quantity: 4, grossAmount: 1_000, assignment: .fifo),
      // Transfers and sales typed by hand have no wallet sale here.
      ProductionJobSale(
        jobID: 9, source: .transfer, characterID: 91, referenceID: 1, soldAt: day(2),
        quantity: 3, grossAmount: 900, assignment: .manual),
    ]
    let assignments = TradeSalesLedger.assignments(
      for: records, entries: [entry], productionSales: production,
      plannerArchiveMarket: [wholeSale: 3],
      plannerArchiveJournal: [TradeWalletJournalLink(characterID: 91, journalID: 6): 1])

    let several = try #require(assignments["market:91:1"])
    #expect(several.logbookUnits == 5)
    #expect(several.productionUnits == 4)
    #expect(several.plannerArchiveUnits == 3)
    #expect(several.openUnits == 0)
    #expect(several.state == .several)

    let partial = try #require(assignments["market:91:2"])
    #expect(partial.state == .partial)
    #expect(partial.openUnits == 2)

    #expect(assignments["market:91:3"]?.state == .unassigned)
    #expect(assignments["market:91:3"]?.openUnits == 1)
    #expect(assignments["contract:91:2"]?.state == .production)
    // A contract without a known unit count is assigned or not.
    let archived = try #require(assignments["contract:91:6"])
    #expect(archived.state == .plannerArchive)
    #expect(archived.openUnits == nil)
    #expect(assignments["contract:91:5"]?.state == .unassigned)
    #expect(assignments["contract:91:5"]?.openUnits == 7)
  }

  @Test
  func saleSortingIsTypedWithUnknownValuesAfterKnownOnesAscending() {
    let records = records
    let ascending = TradeSaleSorter.sorted(records, by: .unitPrice, ascending: true)
    #expect(
      ascending.map(\.id) == [
        "market:91:3", "market:91:4", "market:91:1", "market:91:2", "contract:91:2",
        "contract:91:5", "contract:91:6",
      ])
    let descending = TradeSaleSorter.sorted(records, by: .unitPrice, ascending: false)
    #expect(
      descending.map(\.id) == [
        "contract:91:5", "contract:91:6", "contract:91:2", "market:91:2", "market:91:1",
        "market:91:3", "market:91:4",
      ])

    // Places by rank Main, Home, outside the hubs; unknown places last.
    let places = TradeSaleSorter.sorted(records, by: .place, ascending: true)
    #expect(Array(places.map(\.id).prefix(3)) == ["market:91:2", "market:91:1", "market:91:3"])

    // Items by name; contracts without one item follow ascending.
    let names = TradeSaleSorter.sorted(
      records, by: .item, ascending: true, itemNames: [482: "Miner II"])
    #expect(names.suffix(2).map(\.id) == ["contract:91:5", "contract:91:6"])

    let assignments = TradeSalesLedger.assignments(
      for: records, entries: [], productionSales: [
        ProductionJobSale(
          jobID: 8, source: .contract, characterID: 91, referenceID: 2, soldAt: day(2),
          quantity: 4, grossAmount: 1_000, assignment: .fifo)
      ], plannerArchiveMarket: [:], plannerArchiveJournal: [:])
    let byAssignment = TradeSaleSorter.sorted(
      records, by: .assignment, ascending: true, assignments: assignments)
    #expect(byAssignment.first?.id == "contract:91:2")
  }
}

/// Sales tax, broker fee, net and net profit of the sale list (owner
/// decision 07.12.2026). Fixtures only, no productive user data.
@Suite("Trade logbook sale list net profit")
struct TradeSaleProfitTests {
  private let jita: Int64 = 60_003_760
  private let home: Int64 = 1_000
  private let start = Date(timeIntervalSince1970: 1_800_000_000)

  private func day(_ offset: Double) -> Date {
    start.addingTimeInterval(offset * 86_400)
  }

  private func close(_ value: Double?, _ expected: Double) -> Bool {
    guard let value else { return false }
    return abs(value - expected) < 1e-6
  }

  private func transaction(
    _ id: Int64, type: Int64 = 482, quantity: Int64, price: Double, location: Int64?,
    date: Double, character: Int64 = 91
  ) -> TradeWalletTransaction {
    TradeWalletTransaction(
      characterID: character, transactionID: id, date: day(date), typeID: type,
      quantity: quantity, unitPrice: price, isBuy: false, clientID: 1,
      locationID: location, journalRefID: nil, isPersonal: true)
  }

  /// A booking as ESI delivers it: the sale names its transaction, the
  /// sales tax names nothing.
  private func booking(
    _ id: Int64, _ refType: String, amount: Double, context: Int64? = nil,
    contextType: String? = nil, at date: Date, character: Int64 = 91
  ) -> TradeWalletJournalEntry {
    TradeWalletJournalEntry(
      characterID: character, journalID: id, date: date, refType: refType, amount: amount,
      contextID: context, contextIDType: contextType, tax: nil, description: nil)
  }

  private func sold(_ id: Int64, _ transaction: Int64, _ amount: Double, at date: Date)
    -> TradeWalletJournalEntry
  {
    booking(
      id, "market_transaction", amount: amount, context: transaction,
      contextType: "market_transaction_id", at: date)
  }

  private func tax(_ id: Int64, _ amount: Double, at date: Date) -> TradeWalletJournalEntry {
    booking(id, "transaction_tax", amount: -amount, at: date)
  }

  private func entry(sales: [TradeLogbookSale], quantity: Int64 = 20) -> TradeLogbookEntry {
    TradeLogbookEntry(
      typeID: 482, typeName: "Miner II", quantity: quantity, buyUnitPrice: 90,
      buySide: .minSell, buyBrokerFeeRate: nil, sourceRole: .main,
      sourceLocationName: nil, targetRole: .home, targetLocationName: nil,
      plannedSellUnitPrice: nil, transportCostTotal: 0, salesTaxRate: 0.036,
      sellBrokerFeeRate: 0.015, sales: sales)
  }

  private var transactions: [TradeWalletTransaction] {
    [
      transaction(1, quantity: 12, price: 150, location: home, date: 3),
      transaction(2, quantity: 3, price: 160, location: jita, date: 4),
      transaction(3, type: 483, quantity: 2, price: 1_000, location: home, date: 5),
    ]
  }

  private var journal: [TradeWalletJournalEntry] {
    [
      sold(10, 1, 1_800, at: day(3)),
      tax(11, 75.6, at: day(3)),
      sold(20, 3, 2_000, at: day(5)),
      tax(21, 84, at: day(5)),
      booking(30, "contract_price", amount: 1_000, context: 77, contextType: "contract_id",
              at: day(2)),
      booking(31, "contract_brokers_fee", amount: -20, context: 77, contextType: "contract_id",
              at: day(2)),
      booking(32, "contract_sales_tax", amount: -10, context: 77, contextType: "contract_id",
              at: day(2)),
      booking(40, "contract_price", amount: 300, context: 79, contextType: "contract_id",
              at: day(2)),
      booking(41, "contract_deposit_sales_tax", amount: -5, context: 79,
              contextType: "contract_id", at: day(2)),
    ]
  }

  private var records: [TradeSaleRecord] {
    TradeSalesLedger.walletRecords(
      transactions: transactions,
      journal: journal,
      contractItems: [
        TradeWalletContractItem(
          characterID: 91, contractID: 77, recordID: 1, typeID: 482, quantity: 4,
          isIncluded: true)
      ],
      orders: [
        TradeWalletOrder(
          characterID: 91, orderID: 1, typeID: 482, locationID: home, isBuy: false,
          price: 150, issued: day(2), duration: 90),
        TradeWalletOrder(
          characterID: 91, orderID: 2, typeID: 483, locationID: home, isBuy: false,
          price: 1_000, issued: day(2), duration: 90),
      ],
      hubLocations: [.main: jita, .home: home],
      charactersWithOrders: [91])
  }

  private let hubFees: [OpportunityHubRole: TradeHubFees] = [
    .main: TradeHubFees(salesTaxRate: 0.036, brokerFeeRate: 0.03),
    .home: TradeHubFees(salesTaxRate: 0.042, brokerFeeRate: 0.02),
  ]

  // MARK: Journal tax

  @Test
  func salesTaxWithoutContextIsPairedWithTheSaleBookingOfTheSameCharacter() {
    let t0 = day(1)
    let journal = [
      // Tax right after its sale.
      sold(10, 1, 1_800, at: t0),
      tax(11, 75.6, at: t0),
      // Two sales in the same second: their taxes in the same order.
      sold(20, 2, 480, at: day(2)),
      sold(21, 3, 1_000, at: day(2)),
      tax(22, 20.16, at: day(2)),
      tax(23, 42, at: day(2)),
      // Another booking between sale and tax.
      sold(30, 4, 100, at: day(3)),
      booking(31, "brokers_fee", amount: -1, at: day(3)),
      tax(32, 4.2, at: day(3)),
      // A tax above the sale amount is not plausible.
      sold(40, 5, 50, at: day(4)),
      tax(41, 60, at: day(4)),
      // Too far apart.
      sold(50, 6, 100, at: day(5)),
      tax(51, 4, at: day(5).addingTimeInterval(10)),
      // A tax that names its transaction still counts directly.
      booking(
        60, "transaction_tax", amount: -7, context: 7, contextType: "market_transaction_id",
        at: day(6)),
      // Another character's sale never takes this character's tax.
      booking(
        70, "market_transaction", amount: 100, context: 8,
        contextType: "market_transaction_id", at: day(7), character: 92),
      tax(71, 4.2, at: day(7)),
    ]
    let paid = TradeWalletReconciler.paidTax(journal)
    func link(_ id: Int64, _ character: Int64 = 91) -> TradeWalletLink {
      TradeWalletLink(characterID: character, transactionID: id)
    }
    #expect(
      paid == [link(1): 75.6, link(2): 20.16, link(3): 42, link(4): 4.2, link(7): 7])
    #expect(paid[link(8, 92)] == nil)
  }

  @Test
  func theSaleListShowsTheJournalTaxOfMarketSales() throws {
    let records = records
    #expect(records.first { $0.id == "market:91:1" }?.salesTaxPaid == 75.6)
    #expect(records.first { $0.id == "market:91:3" }?.salesTaxPaid == 84)
    #expect(records.first { $0.id == "market:91:2" }?.salesTaxPaid == nil)
  }

  @Test
  func storedSalesWithoutTaxGetTheirShareOfTheJournalTax() {
    let link = TradeWalletLink(characterID: 91, transactionID: 1)
    let missing = TradeLogbookSale(
      soldAt: day(3), quantity: 5, unitPrice: 150, kind: .listedSellOrder, walletLink: link)
    let paid = TradeLogbookSale(
      soldAt: day(3), quantity: 1, unitPrice: 150, kind: .listedSellOrder, salesTaxPaid: 1,
      walletLink: link)
    let typed = TradeLogbookSale(
      soldAt: day(3), quantity: 1, unitPrice: 150, kind: .listedSellOrder)
    let market = ProductionJobSale(
      jobID: 7, source: .market, characterID: 91, referenceID: 1, soldAt: day(3),
      quantity: 4, grossAmount: 600, brokerFee: 9, assignment: .fifo)
    let contract = ProductionJobSale(
      jobID: 8, source: .contract, characterID: 91, referenceID: 30, soldAt: day(2),
      quantity: 4, grossAmount: 1_000, assignment: .fifo)
    let noJournal = ProductionJobSale(
      jobID: 9, source: .market, characterID: 91, referenceID: 2, soldAt: day(4),
      quantity: 3, grossAmount: 480, brokerFee: 0, assignment: .fifo)

    let backfill = TradeWalletReconciler.missingSalesTax(
      entries: [entry(sales: [missing, paid, typed])],
      productionSales: [market, contract, noJournal],
      transactions: transactions,
      journal: journal)
    #expect(backfill.logbookSales.count == 1)
    #expect(close(backfill.logbookSales[missing.id], 75.6 * 5 / 12))
    #expect(backfill.productionSales.count == 1)
    #expect(close(backfill.productionSales[market.id], 75.6 * 4 / 12))
    #expect(
      TradeWalletReconciler.missingSalesTax(
        entries: [], productionSales: [], transactions: transactions, journal: []
      ).isEmpty)
  }

  // MARK: Net profit per sale

  private var inputs: TradeSaleProfitInputs {
    let link = TradeWalletLink(characterID: 91, transactionID: 1)
    return TradeSaleProfitInputs(
      entries: [
        entry(sales: [
          TradeLogbookSale(
            soldAt: day(3), quantity: 5, unitPrice: 150, kind: .listedSellOrder,
            salesTaxPaid: 31.5, walletLink: link)
        ])
      ],
      productionSales: [
        ProductionJobSale(
          jobID: 7, source: .market, characterID: 91, referenceID: 1, soldAt: day(3),
          quantity: 4, grossAmount: 600, brokerFee: 9, assignment: .fifo),
        ProductionJobSale(
          jobID: 8, source: .contract, characterID: 91, referenceID: 30, contractID: 77,
          soldAt: day(2), quantity: 4, grossAmount: 1_000, contractFee: 30,
          assignment: .fifo),
      ],
      production: [
        7: TradeSaleProductionBasis(costPerUnit: 100, salesTaxRate: 0.042),
        8: TradeSaleProductionBasis(costPerUnit: 150, salesTaxRate: 0.042),
      ],
      archive: TradeSaleArchiveShares(market: [
        link: [TradeSaleArchiveShare(rowID: UUID(), quantity: 2, grossAmount: 300, costPerUnit: 80)]
      ]),
      hubFees: hubFees)
  }

  @Test
  func aSaleSplitIntoLogbookProductionArchiveAndOpenUnitsHasAPartialNetProfit() throws {
    let profit = try #require(
      TradeSaleProfitCalculator.profits(for: records, inputs: inputs)["market:91:1"])
    // Logbook: tax 31.5, broker 750 × 1.5 % = 11.25, cost 5 × 90.
    // Production: tax from the rate 600 × 4.2 % = 25.2, frozen broker 9, cost 4 × 100.
    // Archive: tax 75.6 × 2/12 = 12.6, broker 300 × 2 % = 6, cost 2 × 80.
    // Open: 1 unit, tax 6.3, broker 3, no cost.
    #expect(close(profit.salesTax.value, 75.6))
    #expect(profit.salesTax.coveredUnits == 12)
    #expect(profit.taxOrigin == .rate(0.042))
    #expect(close(profit.brokerFee?.value, 29.25))
    #expect(close(profit.net.value, 1_695.15))
    #expect(!profit.net.isPartial)
    #expect(close(profit.cost.value, 1_010))
    #expect(profit.cost.isPartial)
    #expect(close(profit.profit.value, 257.25 + 165.8 + 121.4))
    #expect(profit.profit.coveredUnits == 11)
    #expect(profit.profit.totalUnits == 12)
    #expect(profit.profit.isPartial)
    #expect(close(profit.profitPerUnit, (257.25 + 165.8 + 121.4) / 11))
    #expect(profit.openUnits == 1)
    #expect(profit.unknownCostUnits == 0)
    #expect(profit.unknownNetUnits == 0)
  }

  @Test
  func contractsKeepTheirFeeInTheTaxColumnAndHaveNoBrokerFee() throws {
    let profits = TradeSaleProfitCalculator.profits(for: records, inputs: inputs)
    let single = try #require(profits["contract:91:30"])
    #expect(single.taxOrigin == .contractFee)
    #expect(close(single.salesTax.value, 30))
    #expect(single.brokerFee == nil)
    #expect(close(single.net.value, 970))
    #expect(close(single.cost.value, 600))
    #expect(close(single.profit.value, 370))
    #expect(!single.profit.isPartial)

    // Unknown items and a combined deposit booking: no quantity, no fee.
    let unknown = try #require(profits["contract:91:40"])
    #expect(!unknown.quantityKnown)
    #expect(unknown.salesTax.value == nil)
    #expect(unknown.net.value == nil)
    #expect(unknown.cost.value == nil)
    #expect(unknown.profit.value == nil)
    #expect(unknown.profitPerUnit == nil)
  }

  @Test
  func unassignedSalesUseTheHubRatesAndHaveNoCost() throws {
    let profits = TradeSaleProfitCalculator.profits(for: records, inputs: inputs)
    // Direct sale at Jita without a journal tax: rate 3.6 %, no broker fee.
    let direct = try #require(profits["market:91:2"])
    #expect(direct.taxOrigin == .rate(0.036))
    #expect(close(direct.salesTax.value, 480 * 0.036))
    #expect(direct.brokerFee?.value == 0)
    #expect(close(direct.net.value, 480 - 480 * 0.036))
    #expect(direct.cost.value == nil)
    #expect(direct.profit.value == nil)
    #expect(direct.openUnits == 3)

    // Own sell order at Home with the journal tax: broker 2 % of 2,000.
    let listed = try #require(profits["market:91:3"])
    #expect(listed.taxOrigin == .paid)
    #expect(close(listed.brokerFee?.value, 40))
    #expect(close(listed.net.value, 2_000 - 84 - 40))

    // Without fees of the hub the tax stays unknown, never 0.
    let noFees = try #require(
      TradeSaleProfitCalculator.profits(
        for: records, inputs: TradeSaleProfitInputs())["market:91:2"])
    #expect(noFees.salesTax.value == nil)
    #expect(noFees.net.value == nil)
  }

  @Test
  func aSaleTypedInTheLogbookUsesTheEntryAndANegativeProfitStaysNegative() throws {
    let typed = TradeLogbookSale(
      soldAt: day(2), quantity: 4, unitPrice: 80, kind: .directToBuyOrder)
    let logbook = entry(sales: [typed])
    let records = TradeSalesLedger.manualRecords([logbook])
    let profit = try #require(
      TradeSaleProfitCalculator.profits(
        for: records, inputs: TradeSaleProfitInputs(entries: [logbook])
      )["manual:\(typed.id.uuidString)"])
    // 320 gross − 3.6 % tax − no broker − 4 × 90 cost.
    #expect(profit.taxOrigin == .rate(0.036))
    #expect(profit.brokerFee?.value == 0)
    #expect(close(profit.net.value, 320 - 11.52))
    #expect(close(profit.profit.value, 320 - 11.52 - 360))
    #expect((profit.profit.value ?? 0) < 0)
    #expect(!profit.profit.isPartial)
  }

  @Test
  func missingProductionCostsLeaveThoseUnitsOutOfTheProfit() throws {
    var inputs = inputs
    inputs.production = [:]
    let profit = try #require(
      TradeSaleProfitCalculator.profits(for: records, inputs: inputs)["market:91:1"])
    #expect(profit.unknownCostUnits == 4)
    #expect(profit.profit.coveredUnits == 7)
    #expect(close(profit.profit.value, 257.25 + 121.4))
    // The production share's tax had no paid value and now no rate either.
    #expect(profit.salesTax.coveredUnits == 8)
    #expect(profit.salesTax.isPartial)
  }

  // MARK: Totals and summary per item

  @Test
  func totalsAddTheKnownPartsAndCountTheIncompleteSales() {
    let records = records
    let profits = TradeSaleProfitCalculator.profits(for: records, inputs: inputs)
    let totals = TradeSaleProfitTotals(records: records, profits: profits)
    #expect(totals.saleCount == 5)
    #expect(close(totals.grossAmount, 1_800 + 480 + 2_000 + 1_000 + 300))
    #expect(close(totals.salesTax.value, 75.6 + 480 * 0.036 + 84 + 30))
    #expect(close(totals.profit.value, 257.25 + 165.8 + 121.4 + 370))
    #expect(totals.partialProfitCount == 1)
    // Direct Jita sale, Home order of 483 and the unknown contract.
    #expect(totals.missingProfitCount == 3)
  }

  @Test
  func theSummaryPerItemAddsTheSalesAndKeepsContractsWithoutOneItemLast() throws {
    let records = records
    let profits = TradeSaleProfitCalculator.profits(for: records, inputs: inputs)
    let rows = TradeSaleItemSummaryRow.rows(records: records, profits: profits)
    #expect(rows.count == 3)

    let miner = try #require(rows.first { $0.typeID == 482 })
    #expect(miner.saleCount == 3)
    #expect(miner.quantity == Int64(12 + 3 + 4))
    #expect(close(miner.grossAmount, 1_800 + 480 + 1_000))
    #expect(close(miner.profit.value, 257.25 + 165.8 + 121.4 + 370))
    #expect(miner.profit.coveredUnits == 15)
    #expect(miner.profit.totalUnits == 19)
    #expect(miner.profit.isPartial)
    #expect(close(miner.profitPerUnit, (257.25 + 165.8 + 121.4 + 370) / 15))
    // The contract units have no separate broker fee and count as covered.
    #expect(miner.brokerFee?.coveredUnits == 19)
    #expect(close(miner.brokerFee?.value, 29.25))

    let without = try #require(rows.first { $0.isWithoutSingleItem })
    #expect(without.id == TradeSaleItemSummaryRow.withoutSingleItemID)
    #expect(without.quantity == nil)
    #expect(without.brokerFee == nil)
    #expect(without.profit.value == nil)

    for ascending in [true, false] {
      let byProfit = TradeSaleItemSorter.sorted(rows, by: .profit, ascending: ascending)
      #expect(byProfit.last?.isWithoutSingleItem == true)
      // Known profit before unknown ascending, after it descending.
      #expect(byProfit.map(\.typeID) == (ascending ? [482, 483, nil] : [483, 482, nil]))
    }
    let byName = TradeSaleItemSorter.sorted(
      rows, by: .item, ascending: true, itemNames: [482: "Miner II", 483: "Afterburner"])
    #expect(byName.map(\.typeID) == [483, 482, nil])
  }

  @Test
  func theSaleListSortsByNetProfitWithUnknownValuesAfterKnownOnesAscending() {
    let records = records
    let profits = TradeSaleProfitCalculator.profits(for: records, inputs: inputs)
    let ascending = TradeSaleSorter.sorted(
      records, by: .profit, ascending: true, profits: profits)
    #expect(Array(ascending.map(\.id).prefix(2)) == ["contract:91:30", "market:91:1"])
    #expect(Set(ascending.map(\.id).suffix(3)) == ["market:91:2", "market:91:3", "contract:91:40"])
    let descending = TradeSaleSorter.sorted(
      records, by: .profit, ascending: false, profits: profits)
    #expect(Array(descending.map(\.id).suffix(2)) == ["market:91:1", "contract:91:30"])
  }
}
