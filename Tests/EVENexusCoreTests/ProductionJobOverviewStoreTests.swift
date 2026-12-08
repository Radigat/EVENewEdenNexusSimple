import CSQLite
import Foundation
import Testing

@testable import EVENexusCore

/// Storage of the production overview from ESI jobs in the trade logbook
/// file, schema 5 (PRODUKTIONSUEBERSICHT_ESI_PLAN P2, D1). Fixtures only, no
/// productive user data.
@Suite("Production overview storage")
struct ProductionJobOverviewStoreTests {
  private static let seller: Int64 = 91
  private static let soldAt = Date(timeIntervalSince1970: 1_796_000_000)

  // MARK: Migration and schema

  @Test
  func aSchemaFourLogbookMigratesToTheCurrentSchemaWithoutLoss() async throws {
    let url = temporaryStoreURL()
    defer { removeStore(url) }
    let entry = logbookEntry(sales: [
      TradeLogbookSale(
        soldAt: Self.soldAt, quantity: 3, unitPrice: 690_000, kind: .listedSellOrder,
        kindSource: .detected, salesTaxPaid: 74_520,
        walletLink: TradeWalletLink(characterID: Self.seller, transactionID: 1))
    ])
    // A version 4 file: the store as written before, without the new tables.
    do {
      let store = try await TradeLogbookStore.open(url: url)
      try await store.save(entry)
      try await recordWallet(store)
      try await store.setSetting("wallet-import-start", value: "1795132800.0")
      await store.close()
    }
    try execute(
      url,
      """
      DROP TABLE production_job_settings;
      DROP TABLE production_job_sales;
      DROP TABLE production_sale_exclusions;
      PRAGMA user_version = 4;
      """)
    #expect(try userVersion(url) == 4)

    let store = try await TradeLogbookStore.open(url: url)
    #expect(try userVersion(url) == Int64(TradeLogbookStore.schemaVersion))
    #expect(try await store.entries() == [entry])
    #expect(try await store.walletTransactions().map(\.transactionID) == [1, 2])
    #expect(try await store.walletJournal().map(\.journalID) == [7, 8])
    #expect(
      try await store.walletContractItems() == [
        TradeWalletContractItem(
          characterID: Self.seller, contractID: 55, recordID: 1, typeID: 482, quantity: 5,
          isIncluded: true)
      ])
    #expect(try await store.setting("wallet-import-start") == "1795132800.0")
    #expect(try await store.productionJobSettings().isEmpty)
    #expect(try await store.productionJobSales().isEmpty)
    #expect(try await store.productionSaleExclusions().isEmpty)
    #expect(try await store.productionOverviewStartDate() == ProductionJobOverview.defaultStartDate)
    // The new tables work right away.
    try await store.setProductionJobUsage(.consumption, jobIDs: [1])
    #expect(try await store.productionJobSettings()[1]?.usage == .consumption)
    await store.close()
  }

  @Test
  func aNewerSchemaIsRefusedAndLeftUnchanged() async throws {
    let url = temporaryStoreURL()
    defer { removeStore(url) }
    do {
      let store = try await TradeLogbookStore.open(url: url)
      try await store.setProductionJobUsage(.furtherProduction, jobIDs: [5])
      await store.close()
    }
    let newer = TradeLogbookStore.schemaVersion + 1
    try execute(url, "PRAGMA user_version = \(newer)")
    await #expect(throws: TradeLogbookStoreError.unsupportedSchemaVersion(newer)) {
      _ = try await TradeLogbookStore.open(url: url)
    }
    #expect(try userVersion(url) == Int64(newer))
    #expect(try count(url, "production_job_settings") == 1)
  }

  @Test
  func aSchemaFiveFileGetsTheUnknownFeeMarkWithoutLoss() async throws {
    let url = temporaryStoreURL()
    defer { removeStore(url) }
    let contract = sale(
      jobID: 100, source: .contract, reference: 7, contractID: 55, quantity: 2,
      gross: 2_000, contractFee: 30, assignment: .manual)
    do {
      let store = try await TradeLogbookStore.open(url: url)
      try await recordWallet(store)
      try await store.saveManualProductionSale(contract, archiveUsage: .init())
      await store.close()
    }
    try execute(
      url,
      """
      ALTER TABLE production_job_sales DROP COLUMN contract_fee_unknown;
      PRAGMA user_version = 5;
      """)
    let store = try await TradeLogbookStore.open(url: url)
    #expect(try userVersion(url) == Int64(TradeLogbookStore.schemaVersion))
    #expect(try await store.productionJobSales() == [contract])
    // A contract with a combined deposit and sales tax booking.
    let unknown = ProductionJobSale(
      jobID: 101, source: .contract, characterID: Self.seller, referenceID: 7, contractID: 55,
      soldAt: Self.soldAt, quantity: 1, grossAmount: 1_000, contractFeeUnknown: true,
      assignment: .manual)
    try await store.saveManualProductionSale(unknown, archiveUsage: .init())
    #expect(Set(try await store.productionJobSales()) == [contract, unknown])
    // The mark only belongs to a contract without a known fee.
    await #expect(throws: TradeLogbookStoreError.invalidProductionValue) {
      try await store.saveManualProductionSale(
        ProductionJobSale(
          jobID: 102, source: .contract, characterID: Self.seller, referenceID: 7,
          contractID: 55, soldAt: Self.soldAt, quantity: 1, grossAmount: 1_000,
          contractFee: 10, contractFeeUnknown: true, assignment: .manual),
        archiveUsage: .init())
    }
    await store.close()
  }

  /// SELL_ORDER_ZUORDNUNG_PLAN O2: schema 7 adds the origin of a usage.
  @Test
  func aSchemaSixFileGetsTheUsageOriginWithoutLossAndKeepsUsagesManual() async throws {
    let url = temporaryStoreURL()
    defer { removeStore(url) }
    let entry = logbookEntry(sales: [logbookSale(quantity: 3)])
    let production = sale(jobID: 100, source: .market, reference: 1, quantity: 5)
    let excluded = ProductionSaleReference(
      source: .contract, characterID: Self.seller, referenceID: 7)
    do {
      let store = try await TradeLogbookStore.open(url: url)
      try await recordWallet(store)
      try await store.applyReconciliation(
        changedEntries: [entry], productionSales: [production], archiveUsage: .init())
      try await store.setProductionJobUsage(.sale(.hub(.home)), jobIDs: [100])
      try await store.setProductionJobUsage(.unassigned, jobIDs: [101])
      try await store.setProductionJobPlannedUnitPrice(2_000_000, jobID: 102)
      try await store.excludeFromProductionAssignment(excluded)
      try await store.setProductionOverviewStartDate(Self.soldAt)
      await store.close()
    }
    // A version 6 file: the store as written before, without the column.
    try execute(
      url,
      """
      ALTER TABLE production_job_settings DROP COLUMN usage_origin;
      PRAGMA user_version = 6;
      """)

    let store = try await TradeLogbookStore.open(url: url)
    #expect(try userVersion(url) == 7)
    #expect(try await store.entries() == [entry])
    #expect(try await store.productionJobSales() == [production])
    #expect(try await store.productionSaleExclusions() == [excluded])
    #expect(try await store.productionOverviewStartDate() == Self.soldAt)
    #expect(try await store.walletTransactions().map(\.transactionID) == [1, 2])
    let settings = try await store.productionJobSettings()
    #expect(
      settings == [
        100: ProductionJobSettings(jobID: 100, usage: .sale(.hub(.home))),
        101: ProductionJobSettings(jobID: 101, usage: .unassigned),
        102: ProductionJobSettings(jobID: 102, plannedUnitPrice: 2_000_000),
      ])
    #expect(settings.values.allSatisfy { $0.usageOrigin == .manual })
    // The new column works right away.
    try await store.applyReconciliation(
      changedEntries: [], productionSales: [], archiveUsage: .init(), orderUsages: [102: .main])
    #expect(try await store.productionJobSettings()[102]?.usageOrigin == .sellOrder)
    await store.close()
  }

  // MARK: Settings

  @Test
  func usagesAndManualValuesRoundTrip() async throws {
    try await withStore { store in
      try await store.setProductionJobUsage(.sale(.hub(.home)), jobIDs: [1, 2, 3])
      try await store.setProductionJobUsage(.sale(.alliance), jobIDs: [4])
      try await store.setProductionJobPlannedUnitPrice(2_000_000, jobID: 1)
      try await store.setProductionJobLogisticsCost(500_000, jobID: 1)
      try await store.setProductionJobAllianceFeeRate(0.02, jobID: 4)
      // A manually chosen „Nicht festgelegt“ is a value of its own.
      try await store.setProductionJobUsage(.unassigned, jobIDs: [2])

      var settings = try await store.productionJobSettings()
      #expect(
        settings[1]
          == ProductionJobSettings(
            jobID: 1, usage: .sale(.hub(.home)), plannedUnitPrice: 2_000_000,
            logisticsCostTotal: 500_000))
      #expect(settings[2] == ProductionJobSettings(jobID: 2, usage: .unassigned))
      #expect(settings[3]?.usage == .sale(.hub(.home)))
      #expect(
        settings[4]
          == ProductionJobSettings(jobID: 4, usage: .sale(.alliance), allianceFeeRate: 0.02))

      // „Vorschlag wiederherstellen“ deletes the manual choice only; a row
      // without any manual value disappears.
      try await store.setProductionJobUsage(nil, jobIDs: [1, 3])
      settings = try await store.productionJobSettings()
      #expect(
        settings[1]
          == ProductionJobSettings(
            jobID: 1, plannedUnitPrice: 2_000_000, logisticsCostTotal: 500_000))
      #expect(settings[3] == nil)

      try await store.setProductionJobPlannedUnitPrice(nil, jobID: 1)
      try await store.setProductionJobLogisticsCost(nil, jobID: 1)
      try await store.setProductionJobAllianceFeeRate(nil, jobID: 4)
      settings = try await store.productionJobSettings()
      #expect(settings[1] == nil)
      #expect(settings[4] == ProductionJobSettings(jobID: 4, usage: .sale(.alliance)))
      #expect(Set(settings.keys) == [2, 4])
    }
  }

  @Test
  func theUsageOriginRoundTripsAndAManualChoiceReplacesIt() async throws {
    try await withStore { store in
      try await store.applyReconciliation(
        changedEntries: [], productionSales: [], archiveUsage: .init(),
        orderUsages: [1: .home, 2: .main])
      var settings = try await store.productionJobSettings()
      #expect(
        settings[1]
          == ProductionJobSettings(
            jobID: 1, usage: .sale(.hub(.home)), usageOrigin: .sellOrder))
      #expect(settings[2]?.usage == .sale(.hub(.main)) && settings[2]?.usageOrigin == .sellOrder)

      // Other manual values keep the origin.
      try await store.setProductionJobPlannedUnitPrice(2_000_000, jobID: 1)
      #expect(try await store.productionJobSettings()[1]?.usageOrigin == .sellOrder)
      // A choice by hand, even the same usage, is manual from then on.
      try await store.setProductionJobUsage(.sale(.hub(.home)), jobIDs: [1])
      settings = try await store.productionJobSettings()
      #expect(
        settings[1]
          == ProductionJobSettings(
            jobID: 1, usage: .sale(.hub(.home)), plannedUnitPrice: 2_000_000))
      // „Vorschlag wiederherstellen“ deletes usage and origin.
      try await store.setProductionJobUsage(nil, jobIDs: [2])
      #expect(try await store.productionJobSettings()[2] == nil)
      // A later run may set it again.
      try await store.applyReconciliation(
        changedEntries: [], productionSales: [], archiveUsage: .init(), orderUsages: [2: .home])
      #expect(try await store.productionJobSettings()[2]?.usageOrigin == .sellOrder)
    }
  }

  @Test
  func anOrderUsageNeverOverwritesAStoredUsage() async throws {
    try await withStore { store in
      try await store.setProductionJobUsage(.unassigned, jobIDs: [3])
      try await store.setProductionJobUsage(.consumption, jobIDs: [4])
      try await store.setProductionJobPlannedUnitPrice(1_500_000, jobID: 5)
      try await store.applyReconciliation(
        changedEntries: [], productionSales: [], archiveUsage: .init(),
        orderUsages: [3: .home, 4: .home, 5: .main, 6: .coalition])
      try await store.applyReconciliation(
        changedEntries: [], productionSales: [], archiveUsage: .init(), orderUsages: [6: .home])
      let settings = try await store.productionJobSettings()
      #expect(settings[3] == ProductionJobSettings(jobID: 3, usage: .unassigned))
      #expect(settings[4] == ProductionJobSettings(jobID: 4, usage: .consumption))
      #expect(
        settings[5]
          == ProductionJobSettings(
            jobID: 5, usage: .sale(.hub(.main)), usageOrigin: .sellOrder,
            plannedUnitPrice: 1_500_000))
      // The first order's hub stays.
      #expect(
        settings[6]
          == ProductionJobSettings(
            jobID: 6, usage: .sale(.hub(.coalition)), usageOrigin: .sellOrder))
    }
  }

  @Test
  func anUnknownStoredOriginIsAnInvalidRow() async throws {
    let url = temporaryStoreURL()
    defer { removeStore(url) }
    do {
      let store = try await TradeLogbookStore.open(url: url)
      try await store.setProductionJobUsage(.consumption, jobIDs: [1])
      await store.close()
    }
    try execute(url, "UPDATE production_job_settings SET usage_origin = 'future-origin'")
    let store = try await TradeLogbookStore.open(url: url)
    await #expect(throws: TradeLogbookStoreError.invalidRow) {
      _ = try await store.productionJobSettings()
    }
    await store.close()
  }

  @Test
  func everyUsageRoundTrips() async throws {
    try await withStore { store in
      let usages = ProductionJobUsage.allCases
      for (index, usage) in usages.enumerated() {
        try await store.setProductionJobUsage(usage, jobIDs: [Int64(index + 1)])
      }
      let settings = try await store.productionJobSettings()
      #expect(usages.enumerated().allSatisfy { settings[Int64($0.offset + 1)]?.usage == $0.element })
    }
  }

  @Test
  func invalidManualValuesAreRejectedWithoutWriting() async throws {
    try await withStore { store in
      try await store.setProductionJobPlannedUnitPrice(1_000, jobID: 1)
      for price in [-1, Double.nan, .infinity] {
        await #expect(throws: TradeLogbookStoreError.invalidProductionValue) {
          try await store.setProductionJobPlannedUnitPrice(price, jobID: 1)
        }
      }
      await #expect(throws: TradeLogbookStoreError.invalidProductionValue) {
        try await store.setProductionJobLogisticsCost(-0.01, jobID: 1)
      }
      for rate in [-0.01, 1, Double.nan] {
        await #expect(throws: TradeLogbookStoreError.invalidProductionValue) {
          try await store.setProductionJobAllianceFeeRate(rate, jobID: 1)
        }
      }
      await #expect(throws: TradeLogbookStoreError.invalidProductionValue) {
        try await store.setProductionJobUsage(.consumption, jobIDs: [2, 0])
      }
      #expect(
        try await store.productionJobSettings()
          == [1: ProductionJobSettings(jobID: 1, plannedUnitPrice: 1_000)])
    }
  }

  @Test
  func bulkUsageIsOneTransaction() async throws {
    let url = temporaryStoreURL()
    defer { removeStore(url) }
    do {
      let store = try await TradeLogbookStore.open(url: url)
      try await store.setProductionJobUsage(.sale(.hub(.main)), jobIDs: [1, 2])
      await store.close()
    }
    // A failure while writing the third job must undo the first two.
    try execute(
      url,
      """
      CREATE TRIGGER fixture_fail_job_three
      BEFORE INSERT ON production_job_settings WHEN NEW.job_id = 3
      BEGIN SELECT RAISE(ABORT, 'fixture'); END;
      """)
    let store = try await TradeLogbookStore.open(url: url)
    await #expect(throws: TradeLogbookStoreError.self) {
      try await store.setProductionJobUsage(.consumption, jobIDs: [1, 2, 3])
    }
    let settings = try await store.productionJobSettings()
    #expect(settings[1]?.usage == .sale(.hub(.main)))
    #expect(settings[2]?.usage == .sale(.hub(.main)))
    #expect(settings[3] == nil)
    try await store.setProductionJobUsage(.consumption, jobIDs: [1, 2])
    #expect(try await store.productionJobSettings()[2]?.usage == .consumption)
    await store.close()
  }

  @Test
  func theStartDateDefaultsToTheTwentiethOfNovember() async throws {
    try await withStore { store in
      #expect(
        try await store.productionOverviewStartDate()
          == Date(timeIntervalSince1970: 1_795_132_800))
      let start = Date(timeIntervalSince1970: 1_796_256_000)
      try await store.setProductionOverviewStartDate(start)
      #expect(try await store.productionOverviewStartDate() == start)
      #expect(
        try await store.setting(TradeLogbookStore.productionOverviewStartKey)
          == "1796256000.0")
      try await store.setProductionOverviewStartDate(nil)
      #expect(
        try await store.productionOverviewStartDate() == ProductionJobOverview.defaultStartDate)
    }
  }

  // MARK: Sales and exclusions

  @Test
  func manualSalesRoundTripAndReleaseExcludesTheBooking() async throws {
    try await withStore { store in
      try await recordWallet(store)
      let market = sale(
        jobID: 100, source: .market, reference: 1, quantity: 4, gross: 2_760_000,
        tax: 99_360, broker: 41_400, kind: .listedSellOrder, kindSource: .detected,
        assignment: .manual)
      let transfer = sale(
        jobID: 101, source: .transfer, reference: 8, quantity: 2, gross: 300_000_000,
        assignment: .manual)
      let byHand = ProductionJobSale(
        jobID: 102, source: .manual, soldAt: Self.soldAt, quantity: 1,
        grossAmount: 12_000_000, assignment: .manual)
      for value in [market, transfer, byHand] {
        try await store.saveManualProductionSale(value, archiveUsage: .init())
      }
      #expect(Set(try await store.productionJobSales()) == [market, transfer, byHand])

      #expect(try await store.releaseProductionSale(id: market.id))
      #expect(try await store.releaseProductionSale(id: market.id) == false)
      #expect(try await store.releaseProductionSale(id: byHand.id))
      #expect(try await store.productionJobSales() == [transfer])
      // A hand-entered sale has no booking to exclude.
      #expect(
        try await store.productionSaleExclusions()
          == [ProductionSaleReference(source: .market, characterID: Self.seller, referenceID: 1)])

      // „Keine Produktion“ excludes without an assignment; twice is once.
      let contract = ProductionSaleReference(
        source: .contract, characterID: Self.seller, referenceID: 7)
      try await store.excludeFromProductionAssignment(contract)
      try await store.excludeFromProductionAssignment(contract)
      #expect(try await store.productionSaleExclusions().count == 2)
      await #expect(throws: TradeLogbookStoreError.invalidProductionValue) {
        try await store.excludeFromProductionAssignment(
          ProductionSaleReference(source: .manual, characterID: Self.seller, referenceID: 1))
      }
    }
  }

  @Test
  func invalidOrUnknownManualSalesAreRejected() async throws {
    try await withStore { store in
      try await recordWallet(store)
      let invalid: [ProductionJobSale] = [
        // Only the automatic matching writes FIFO assignments.
        sale(jobID: 1, source: .market, reference: 1, quantity: 1, assignment: .fifo),
        sale(jobID: 1, source: .market, reference: 1, quantity: 0, assignment: .manual),
        sale(jobID: 0, source: .market, reference: 1, quantity: 1, assignment: .manual),
        sale(jobID: 1, source: .market, reference: 1, quantity: 1, gross: .nan, assignment: .manual),
        sale(jobID: 1, source: .market, reference: 1, quantity: 1, tax: -1, assignment: .manual),
        ProductionJobSale(
          jobID: 1, source: .market, soldAt: Self.soldAt, quantity: 1, grossAmount: 1,
          assignment: .manual),
        ProductionJobSale(
          jobID: 1, source: .manual, characterID: Self.seller, referenceID: 1,
          soldAt: Self.soldAt, quantity: 1, grossAmount: 1, assignment: .manual),
      ]
      for value in invalid {
        await #expect(throws: TradeLogbookStoreError.invalidProductionValue) {
          try await store.saveManualProductionSale(value, archiveUsage: .init())
        }
      }
      // A buy transaction, a missing transaction and a journal booking of
      // the wrong kind are no sale.
      let unknown: [(ProductionJobSaleSource, Int64)] = [
        (.market, 2), (.market, 99), (.transfer, 7), (.contract, 8),
      ]
      for (source, reference) in unknown {
        await #expect(
          throws: TradeLogbookStoreError.walletReferenceUnknown(
            ProductionSaleReference(
              source: source, characterID: Self.seller, referenceID: reference))
        ) {
          try await store.saveManualProductionSale(
            sale(jobID: 1, source: source, reference: reference, quantity: 1, assignment: .manual),
            archiveUsage: .init())
        }
      }
      #expect(try await store.productionJobSales().isEmpty)
    }
  }

  // MARK: applyReconciliation

  @Test
  func reconciliationWritesLogbookAndProductionTogether() async throws {
    try await withStore { store in
      try await recordWallet(store)
      let entry = logbookEntry(sales: [logbookSale(quantity: 3)])
      let production = sale(jobID: 100, source: .market, reference: 1, quantity: 5)
      let contract = sale(
        jobID: 101, source: .contract, reference: 7, contractID: 55, quantity: 4,
        gross: 6_200_000_000, contractFee: 10_000)
      // 3 logbook + 5 production + 2 archive = the 10 units of the sale;
      // 4 production + 1 archive = the 5 contract units.
      try await store.applyReconciliation(
        changedEntries: [entry], productionSales: [production, contract],
        archiveUsage: archive(market: 2, contract: 1))
      #expect(try await store.entries() == [entry])
      #expect(Set(try await store.productionJobSales()) == [production, contract])

      // Nothing new: no write at all.
      try await store.applyReconciliation(
        changedEntries: [], productionSales: [], archiveUsage: .init())
      #expect(try await store.productionJobSales().count == 2)
    }
  }

  @Test
  func reconciliationRollsBackCompletelyOnAnyProblem() async throws {
    try await withStore { store in
      try await recordWallet(store)
      let original = logbookEntry(sales: [logbookSale(quantity: 3)])
      let first = sale(jobID: 100, source: .market, reference: 1, quantity: 5)
      try await store.applyReconciliation(
        changedEntries: [original], productionSales: [first], archiveUsage: .init())

      var changed = original
      changed.notes = "Changed by the matching"
      changed.sales.append(logbookSale(quantity: 1))
      let excludedContract = ProductionSaleReference(
        source: .contract, characterID: Self.seller, referenceID: 7)
      try await store.excludeFromProductionAssignment(excludedContract)

      let failures: [(ProductionJobSale, ProductionSaleArchiveUsage, TradeLogbookStoreError)] = [
        // A used unit: 4 logbook + 5 stored + 2 new = 11 of 10.
        (
          sale(jobID: 101, source: .market, reference: 1, quantity: 2), .init(),
          .walletReferenceOverused(
            ProductionSaleReference(source: .market, characterID: Self.seller, referenceID: 1))
        ),
        // The archive receipt already uses the last unit.
        (
          sale(jobID: 101, source: .market, reference: 1, quantity: 1), archive(market: 1),
          .walletReferenceOverused(
            ProductionSaleReference(source: .market, characterID: Self.seller, referenceID: 1))
        ),
        (
          sale(jobID: 101, source: .market, reference: 1, quantity: 0), .init(),
          .invalidProductionValue
        ),
        (first, .init(), .productionSaleAlreadyStored(first.id)),
        (
          sale(jobID: 101, source: .market, reference: 99, quantity: 1), .init(),
          .walletReferenceUnknown(
            ProductionSaleReference(source: .market, characterID: Self.seller, referenceID: 99))
        ),
      ]
      for (value, usage, error) in failures {
        await #expect(throws: error) {
          try await store.applyReconciliation(
            changedEntries: [changed], productionSales: [value], archiveUsage: usage)
        }
        #expect(try await store.entries() == [original])
        #expect(try await store.productionJobSales() == [first])
      }

      let excluded = sale(
        jobID: 101, source: .contract, reference: 7, contractID: 55, quantity: 1)
      await #expect(throws: TradeLogbookStoreError.productionSaleExcluded(excluded.id)) {
        try await store.applyReconciliation(
          changedEntries: [changed], productionSales: [excluded], archiveUsage: .init())
      }
      #expect(try await store.entries() == [original])
      #expect(try await store.productionJobSales() == [first])
    }
  }

  @Test
  func orderUsagesRollBackWithTheWholeRun() async throws {
    try await withStore { store in
      try await recordWallet(store)
      let original = logbookEntry(sales: [logbookSale(quantity: 3)])
      try await store.applyReconciliation(
        changedEntries: [original], productionSales: [], archiveUsage: .init())
      var changed = original
      changed.notes = "Changed by the matching"
      try await store.excludeFromProductionAssignment(
        ProductionSaleReference(source: .contract, characterID: Self.seller, referenceID: 7))

      // An excluded booking fails the run inside the transaction.
      let excluded = sale(
        jobID: 101, source: .contract, reference: 7, contractID: 55, quantity: 1)
      await #expect(throws: TradeLogbookStoreError.productionSaleExcluded(excluded.id)) {
        try await store.applyReconciliation(
          changedEntries: [changed], productionSales: [excluded], archiveUsage: .init(),
          orderUsages: [7: .home])
      }
      // An invalid job ID fails before writing.
      await #expect(throws: TradeLogbookStoreError.invalidProductionValue) {
        try await store.applyReconciliation(
          changedEntries: [changed], productionSales: [], archiveUsage: .init(),
          orderUsages: [8: .home, 0: .main])
      }
      #expect(try await store.entries() == [original])
      #expect(try await store.productionJobSales().isEmpty)
      #expect(try await store.productionJobSettings().isEmpty)
    }
  }

  @Test
  func contractUnitsAreLimitedByTheStoredItemLines() async throws {
    try await withStore { store in
      try await recordWallet(store)
      let reference = ProductionSaleReference(
        source: .contract, characterID: Self.seller, referenceID: 7)
      try await store.saveManualProductionSale(
        sale(jobID: 100, source: .contract, reference: 7, contractID: 55, quantity: 3,
          assignment: .manual),
        archiveUsage: .init())
      await #expect(throws: TradeLogbookStoreError.walletReferenceOverused(reference)) {
        try await store.saveManualProductionSale(
          sale(jobID: 101, source: .contract, reference: 7, contractID: 55, quantity: 2,
            assignment: .manual),
          archiveUsage: archive(contract: 1))
      }
      try await store.saveManualProductionSale(
        sale(jobID: 101, source: .contract, reference: 7, contractID: 55, quantity: 2,
          assignment: .manual),
        archiveUsage: .init())
      #expect(try await store.productionJobSales().map(\.quantity).reduce(0, +) == 5)
    }
  }

  // MARK: Journal tax of stored sales (07.12.2026)

  @Test
  func missingSalesTaxIsFilledButAStoredTaxIsNeverOverwritten() async throws {
    let url = temporaryStoreURL()
    defer { removeStore(url) }
    var withTax = logbookSale(quantity: 2)
    withTax.salesTaxPaid = 9
    let withoutTax = logbookSale(quantity: 3)
    let entry = logbookEntry(sales: [withoutTax, withTax])
    let market = sale(jobID: 100, source: .market, reference: 1, quantity: 4)
    let paidMarket = sale(jobID: 101, source: .market, reference: 1, quantity: 1, tax: 5)
    let store = try await TradeLogbookStore.open(url: url)
    try await recordWallet(store)
    try await store.applyReconciliation(
      changedEntries: [entry], productionSales: [market, paidMarket], archiveUsage: .init())

    let backfill = TradeSalesTaxBackfill(
      logbookSales: [withoutTax.id: 30, withTax.id: 99],
      productionSales: [market.id: 40, paidMarket.id: 99])
    #expect(try await store.fillMissingSalesTax(backfill))
    let sales = try await store.entries().first?.sales ?? []
    #expect(sales.first { $0.id == withoutTax.id }?.salesTaxPaid == 30)
    #expect(sales.first { $0.id == withTax.id }?.salesTaxPaid == 9)
    let stored = try await store.productionJobSales()
    #expect(stored.first { $0.id == market.id }?.salesTaxPaid == 40)
    #expect(stored.first { $0.id == paidMarket.id }?.salesTaxPaid == 5)

    // A rerun changes nothing; an empty or invalid backfill writes nothing.
    #expect(try await store.fillMissingSalesTax(backfill))
    #expect(try await store.productionJobSales() == stored)
    #expect(try await store.fillMissingSalesTax(TradeSalesTaxBackfill()) == false)
    await #expect(throws: TradeLogbookStoreError.self) {
      try await store.fillMissingSalesTax(
        TradeSalesTaxBackfill(logbookSales: [withoutTax.id: -.infinity]))
    }
    await store.close()
  }

  // MARK: Fixtures

  private func sale(
    jobID: Int64,
    source: ProductionJobSaleSource,
    reference: Int64,
    contractID: Int64? = nil,
    quantity: Int64,
    gross: Double = 1_000_000,
    tax: Double? = nil,
    broker: Double? = 0,
    contractFee: Double? = nil,
    kind: TradeSaleKind? = nil,
    kindSource: TradeValueSource? = nil,
    assignment: ProductionJobSaleAssignment = .fifo
  ) -> ProductionJobSale {
    ProductionJobSale(
      jobID: jobID, source: source, characterID: Self.seller, referenceID: reference,
      contractID: contractID, soldAt: Self.soldAt, quantity: quantity, grossAmount: gross,
      salesTaxPaid: tax, brokerFee: source == .market ? broker : nil,
      contractFee: contractFee, kind: kind, kindSource: kindSource, assignment: assignment)
  }

  private func archive(market: Int64 = 0, contract: Int64 = 0) -> ProductionSaleArchiveUsage {
    ProductionSaleArchiveUsage(
      market: market > 0
        ? [TradeWalletLink(characterID: Self.seller, transactionID: 1): market] : [:],
      journal: contract > 0
        ? [TradeWalletJournalLink(characterID: Self.seller, journalID: 7): contract] : [:])
  }

  private func logbookSale(quantity: Int64) -> TradeLogbookSale {
    TradeLogbookSale(
      soldAt: Self.soldAt, quantity: quantity, unitPrice: 690_000, kind: .listedSellOrder,
      kindSource: .detected,
      walletLink: TradeWalletLink(characterID: Self.seller, transactionID: 1))
  }

  private func logbookEntry(sales: [TradeLogbookSale]) -> TradeLogbookEntry {
    // Whole seconds: dates are stored as seconds since 1970.
    TradeLogbookEntry(
      createdAt: Date(timeIntervalSince1970: 1_795_900_000),
      updatedAt: Date(timeIntervalSince1970: 1_795_900_000),
      purchasedAt: Date(timeIntervalSince1970: 1_795_900_000),
      typeID: 482,
      typeName: "Miner II",
      quantity: 10,
      buyUnitPrice: 500_000,
      buySide: .maxBuy,
      buyBrokerFeeRate: 0.01,
      sourceRole: .main,
      sourceLocationName: "Fixture Main",
      targetRole: .home,
      targetLocationName: "Fixture Home",
      plannedSellUnitPrice: 690_000,
      transportCostTotal: 10_000,
      salesTaxRate: 0.036,
      sellBrokerFeeRate: 0.015,
      sales: sales
    )
  }

  /// A sell transaction (1, 10 units), a buy transaction (2), a contract
  /// payment (journal 7, contract 55 with 5 included units) and an ISK
  /// transfer (journal 8).
  private func recordWallet(_ store: TradeLogbookStore) async throws {
    let transactions = [
      ESIWalletTransactionDTO(
        clientID: 9_000, date: Self.soldAt, isBuy: false, quantity: 10, transactionID: 1,
        typeID: 482, unitPrice: 690_000, locationID: 60_003_760, journalRefID: 50_001,
        isPersonal: true),
      ESIWalletTransactionDTO(
        clientID: 9_000, date: Self.soldAt, isBuy: true, quantity: 10, transactionID: 2,
        typeID: 482, unitPrice: 500_000, locationID: 60_003_760, journalRefID: 50_002,
        isPersonal: true),
    ]
    let journal = [
      ESIWalletJournalDTO(
        amount: 6_200_000_000, contextID: 55, contextIDType: "contract_id",
        date: Self.soldAt, journalID: 7, refType: "contract_price"),
      ESIWalletJournalDTO(
        amount: 300_000_000, date: Self.soldAt, journalID: 8, refType: "player_donation",
        firstPartyID: 500, secondPartyID: Self.seller),
    ]
    try await store.recordWallet(
      characterID: Self.seller, characterName: "Fixture Seller",
      transactions: sourced(transactions), journal: sourced(journal))
    try await store.recordContractItems(
      characterID: Self.seller, contractID: 55,
      items: [
        ESIPrivateContractItemDTO(
          isIncluded: true, quantity: 5, rawQuantity: nil, recordID: 1, typeID: 482)
      ])
  }

  private func sourced<Value>(_ value: Value) -> Sourced<Value> {
    Sourced(
      state: .fresh, value: value,
      source: SourceIdentity(provider: "fixture", version: "1"), diagnostics: [])
  }

  private func withStore(_ body: (TradeLogbookStore) async throws -> Void) async throws {
    let url = temporaryStoreURL()
    defer { removeStore(url) }
    let store = try await TradeLogbookStore.open(url: url)
    do {
      try await body(store)
    } catch {
      await store.close()
      throw error
    }
    await store.close()
  }

  private func temporaryStoreURL() -> URL {
    FileManager.default.temporaryDirectory
      .appendingPathComponent("production-overview-\(UUID().uuidString)", isDirectory: true)
      .appendingPathComponent("trade", isDirectory: true)
      .appendingPathComponent("trade-logbook.sqlite")
  }

  private func removeStore(_ url: URL) {
    try? FileManager.default.removeItem(
      at: url.deletingLastPathComponent().deletingLastPathComponent())
  }

  private func execute(_ url: URL, _ sql: String) throws {
    var handle: OpaquePointer?
    defer { sqlite3_close(handle) }
    guard sqlite3_open(url.path, &handle) == SQLITE_OK,
      sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK
    else { throw TradeLogbookStoreError.database("fixture") }
  }

  private func scalar(_ url: URL, _ sql: String) throws -> Int64 {
    var handle: OpaquePointer?
    var statement: OpaquePointer?
    defer {
      sqlite3_finalize(statement)
      sqlite3_close(handle)
    }
    guard sqlite3_open(url.path, &handle) == SQLITE_OK,
      sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK,
      sqlite3_step(statement) == SQLITE_ROW
    else { throw TradeLogbookStoreError.database("fixture") }
    return sqlite3_column_int64(statement, 0)
  }

  private func userVersion(_ url: URL) throws -> Int64 {
    try scalar(url, "PRAGMA user_version")
  }

  private func count(_ url: URL, _ table: String) throws -> Int64 {
    try scalar(url, "SELECT COUNT(*) FROM \(table)")
  }
}
