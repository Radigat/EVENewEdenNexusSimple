import Foundation
import Testing

@testable import EVENexusCore

@Suite("Production overview from ESI jobs")
struct ProductionJobOverviewTests {
  /// 2026-12-03 00:00 UTC.
  private static let now = Date(timeIntervalSince1970: 1_796_256_000)
  private static let day: TimeInterval = 24 * 60 * 60
  /// 2026-11-25 00:00 UTC, after the default start date.
  private static let jobStart = ProductionJobOverview.defaultStartDate.addingTimeInterval(5 * day)

  /// Ship blueprint 1_001 → 1 ship 2_001 per run (materials 3_000, 3_001);
  /// component blueprint 1_000 → 100 × 2_000 per run; reaction 4_000 → 200 ×
  /// 4_001 per run (material 2_000).
  private static let outputTable = ProductionStatisticsOutputTable(
    manufacturing: [1_000: [2_000: 100], 1_001: [2_001: 1]],
    reaction: [4_000: [4_001: 200]],
    manufacturingMaterials: [1_000: [3_000: 10], 1_001: [3_000: 5, 3_001: 2, 4_001: 7]],
    reactionMaterials: [4_000: [2_000: 100]]
  )

  // MARK: Units, status, visibility

  @Test
  func unitsFollowTheKindAndUnknownStaysUnknown() {
    let table = Self.outputTable
    #expect(units(Self.record(id: 1, blueprintTypeID: 1_000, productTypeID: 2_000, runs: 3), table) == 300)
    #expect(
      units(
        Self.record(id: 2, activityID: 9, blueprintTypeID: 4_000, productTypeID: 4_001, runs: 2),
        table) == 400)
    #expect(
      units(
        Self.record(
          id: 3, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000, runs: 10,
          successfulRuns: 4), table) == 4)
    // A running invention has no successful runs yet.
    #expect(
      units(
        Self.record(
          id: 4, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000, runs: 10,
          status: "active", endDate: Self.now.addingTimeInterval(Self.day)), table) == nil)
    #expect(
      units(Self.record(id: 5, activityID: 5, blueprintTypeID: 5_000, productTypeID: 5_000, runs: 6), table)
        == 6)
    // Without SDE output the units are unknown, never 0.
    #expect(units(Self.record(id: 6, blueprintTypeID: 9_999, productTypeID: 9_998, runs: 3), table) == nil)
  }

  @Test
  func statusHasARankAndAnActiveJobPastItsEndIsReady() {
    let future = Self.now.addingTimeInterval(Self.day)
    let past = Self.now.addingTimeInterval(-Self.day)
    func status(_ value: String, end: Date) -> ProductionJobStatus? {
      ProductionJobStatus.resolve(Self.record(id: 1, status: value, endDate: end), now: Self.now)
    }
    #expect(status("active", end: future) == .running)
    #expect(status("active", end: past) == .ready)
    #expect(status("paused", end: future) == .paused)
    #expect(status("ready", end: past) == .ready)
    #expect(status("delivered", end: past) == .delivered)
    #expect(status("cancelled", end: past) == nil)
    #expect(status("reverted", end: past) == nil)
    #expect(status("something-new", end: past) == nil)
    #expect(
      ProductionJobStatus.allCases.map(\.rank) == [0, 1, 2, 3]
        && ProductionJobStatus.allCases == [.running, .paused, .ready, .delivered])
  }

  @Test
  func onlyShownActivitiesStatesAndJobsFromTheStartDateAreRows() {
    let records = [
      Self.record(id: 1),
      Self.record(id: 2, activityID: 3),  // TE research
      Self.record(id: 3, activityID: 4),  // ME research
      Self.record(id: 4, status: "cancelled"),
      Self.record(id: 5, status: "reverted"),
      Self.record(id: 6, start: ProductionJobOverview.defaultStartDate.addingTimeInterval(-1)),
      Self.record(id: 7, start: ProductionJobOverview.defaultStartDate),
      Self.record(id: 8, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000),
      Self.record(id: 9, activityID: 5, blueprintTypeID: 5_000, productTypeID: 5_000),
      Self.record(id: 10, status: "active", endDate: Self.now.addingTimeInterval(Self.day)),
      Self.record(id: 11, activityID: 99),
    ]
    let rows = ProductionJobOverview.rows(
      ProductionJobOverviewInput(
        records: records, outputTable: Self.outputTable,
        startDate: ProductionJobOverview.defaultStartDate, now: Self.now))
    #expect(rows.map(\.jobID) == [1, 7, 8, 9, 10])
    #expect(rows.first { $0.jobID == 10 }?.isProvisional == true)
    #expect(rows.first { $0.jobID == 1 }?.isProvisional == false)
  }

  // MARK: Usage and suggestion

  @Test
  func usageStorageValuesRoundTripAndFollowTheDocumentedRank() {
    let all = ProductionJobUsage.allCases
    #expect(
      all == [
        .sale(.hub(.main)), .sale(.hub(.home)), .sale(.hub(.coalition)), .sale(.alliance),
        .furtherProduction, .consumption, .unassigned,
      ])
    #expect(all.map(\.sortRank) == Array(0..<all.count))
    for usage in all {
      #expect(ProductionJobUsage(storageValue: usage.storageValue) == usage)
    }
    #expect(Set(all.map(\.storageValue)).count == all.count)
    #expect(ProductionJobUsage(storageValue: "sale.unknown") == nil)
    #expect(all.filter(\.isSale).count == 4)
  }

  @Test
  func suggestionMarksProductsUsedByLaterOwnJobsOrActivePlans() {
    let records = [
      // Component 2_000, used by the later reaction 20 as material.
      Self.record(id: 1, blueprintTypeID: 1_000, productTypeID: 2_000, start: Self.jobStart),
      Self.record(
        id: 20, activityID: 9, blueprintTypeID: 4_000, productTypeID: 4_001,
        start: Self.jobStart.addingTimeInterval(Self.day)),
      // Reaction product 4_001 is a ship material, but the ship started
      // earlier: no suggestion.
      Self.record(id: 30, blueprintTypeID: 1_001, productTypeID: 2_001, start: Self.jobStart),
      // Copy 5_000 → invention 40 uses it later as blueprint.
      Self.record(
        id: 2, activityID: 5, blueprintTypeID: 5_000, productTypeID: 5_000, start: Self.jobStart),
      Self.record(
        id: 40, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000,
        start: Self.jobStart.addingTimeInterval(Self.day)),
      // Invented copy 6_000 → manufacturing 50 uses it later as blueprint.
      Self.record(
        id: 50, blueprintTypeID: 6_000, productTypeID: 7_000,
        start: Self.jobStart.addingTimeInterval(2 * Self.day)),
      // Product 7_000 is a material of an active plan.
      // Product 3_000 of job 60 is used only by a cancelled later job.
      Self.record(id: 60, blueprintTypeID: 1_002, productTypeID: 3_000, start: Self.jobStart),
      Self.record(
        id: 61, blueprintTypeID: 1_000, productTypeID: 2_000, status: "cancelled",
        start: Self.jobStart.addingTimeInterval(Self.day)),
    ]
    let suggested = ProductionJobUsageSuggester.furtherProductionJobIDs(
      records: records, outputTable: Self.outputTable, activePlanMaterialTypeIDs: [7_000])
    #expect(suggested == [1, 2, 40, 50])
  }

  @Test
  func aManualChoiceWinsIncludingAManualNotSet() {
    let suggested = ProductionJobUsageChoice(manual: nil, suggestsFurtherProduction: true)
    #expect(suggested.usage == .furtherProduction && !suggested.isManual)
    let none = ProductionJobUsageChoice(manual: nil, suggestsFurtherProduction: false)
    #expect(none.usage == .unassigned && !none.isManual)
    let manualNotSet = ProductionJobUsageChoice(
      manual: .unassigned, suggestsFurtherProduction: true)
    #expect(manualNotSet.usage == .unassigned && manualNotSet.isManual)
    #expect(manualNotSet.suggestion == .furtherProduction)
    let manualSale = ProductionJobUsageChoice(
      manual: .sale(.hub(.home)), suggestsFurtherProduction: true)
    #expect(manualSale.usage == .sale(.hub(.home)) && manualSale.isManual)

    let records = [
      Self.record(id: 1, blueprintTypeID: 1_000, productTypeID: 2_000, start: Self.jobStart),
      Self.record(
        id: 2, activityID: 9, blueprintTypeID: 4_000, productTypeID: 4_001,
        start: Self.jobStart.addingTimeInterval(Self.day)),
    ]
    let rows = ProductionJobOverview.rows(
      ProductionJobOverviewInput(
        records: records, outputTable: Self.outputTable,
        settings: [1: ProductionJobSettings(jobID: 1, usage: .consumption)],
        startDate: ProductionJobOverview.defaultStartDate, now: Self.now))
    #expect(rows.first { $0.jobID == 1 }?.usage.usage == .consumption)
    #expect(rows.first { $0.jobID == 1 }?.usage.suggestion == .furtherProduction)
    #expect(rows.first { $0.jobID == 2 }?.usage.usage == .unassigned)
  }

  // MARK: Costs and profit

  @Test
  func aHubSaleWithoutSalesUsesThePlannedPriceForTheProjectedProfit() throws {
    let row = try #require(Self.shipRow())
    #expect(row.units == 4)
    #expect(row.materialCost == .known(4_000_000))
    #expect(row.materialMarketValue == 4_400_000)
    #expect(row.installationCost == .known(200_000))
    #expect(row.blueprintCost == .known(300_000))
    #expect(row.logistics == .estimated(500_000))
    #expect(row.productionCost == .known(5_000_000))
    #expect(row.costPerUnit == .known(1_250_000))
    #expect(row.plannedPrice.unitPrice == 2_000_000)
    #expect(row.saleTotal == .known(8_000_000))
    expectClose(row.salesTax.amount, 320_000)
    expectClose(row.brokerFee.amount, 160_000)
    expectClose(row.minimumSalePricePerUnit.amount, 5_000_000 * 1.1 / 0.94 / 4)
    expectClose(row.projectedProfit.amount, 2_520_000)
    expectClose(row.margin.amount, 2_520_000 / 7_520_000)
    #expect(row.soldUnits == 0)
    #expect(row.openUnits == 4)
    #expect(row.realizedNet == .known(0))
    expectClose(row.realProfit.amount, -5_000_000)
  }

  @Test
  func aPartialSaleCombinesRealizedAndPlannedProceeds() throws {
    let sale = ProductionJobSale(
      jobID: 1, source: .market, characterID: 9, referenceID: 77,
      soldAt: Self.now.addingTimeInterval(-Self.day), quantity: 1, grossAmount: 2_100_000,
      salesTaxPaid: 84_000, brokerFee: 42_000, assignment: .fifo)
    let row = try #require(Self.shipRow(sales: [sale]))
    #expect(row.soldUnits == 1)
    #expect(row.openUnits == 3)
    expectClose(row.realizedNet.amount, 1_974_000)
    expectClose(row.projectedProfit.amount, 1_974_000 + 5_640_000 - 5_000_000)
    expectClose(row.margin.amount, 2_614_000 / (1_974_000 + 5_640_000))
    expectClose(row.realProfit.amount, 1_974_000 - 5_000_000)
    #expect(row.averageSaleUnitPrice == 2_100_000)
  }

  @Test
  func whenEverythingIsSoldProjectedEqualsRealProfit() throws {
    // Without a journal share the sales tax follows the target hub's rate.
    let sales = (0..<2).map { index in
      ProductionJobSale(
        jobID: 1, source: .market, soldAt: Self.now.addingTimeInterval(-Double(index) * 60),
        quantity: 2, grossAmount: 4_000_000, brokerFee: 80_000, assignment: .fifo)
    }
    let row = try #require(Self.shipRow(sales: sales))
    #expect(row.openUnits == 0)
    expectClose(row.realizedNet.amount, 7_520_000)
    expectClose(row.realProfit.amount, 2_520_000)
    expectClose(row.projectedProfit.amount, 2_520_000)
  }

  @Test
  func aMarketSaleWithoutBrokerFeeLeavesTheProfitUnknownNeverZero() throws {
    let sale = ProductionJobSale(
      jobID: 1, source: .market, soldAt: Self.now, quantity: 1, grossAmount: 2_000_000,
      salesTaxPaid: 80_000, assignment: .fifo)
    let row = try #require(Self.shipRow(sales: [sale]))
    #expect(row.realizedNet == .unknown)
    #expect(row.realProfit == .unknown)
    #expect(row.projectedProfit == .unknown)
  }

  @Test
  func netProceedsFollowTheSaleSource() {
    func sale(_ source: ProductionJobSaleSource, contractFee: Double? = nil) -> ProductionJobSale {
      ProductionJobSale(
        jobID: 1, source: source, soldAt: Self.now, quantity: 2, grossAmount: 1_000,
        brokerFee: source == .market ? 10 : nil, contractFee: contractFee, assignment: .manual)
    }
    expectClose(sale(.market).netAmount(salesTaxRate: 0.05), 940)
    #expect(sale(.market).netAmount(salesTaxRate: nil) == nil)
    expectClose(sale(.contract, contractFee: 25).netAmount(salesTaxRate: nil), 975)
    expectClose(sale(.contract).netAmount(salesTaxRate: nil), 1_000)
    expectClose(sale(.transfer).netAmount(salesTaxRate: nil), 1_000)
    expectClose(sale(.manual).netAmount(salesTaxRate: nil), 1_000)
  }

  @Test
  func rowsWithoutASaleShowNoSaleOrProfitValues() throws {
    for usage in [ProductionJobUsage.furtherProduction, .consumption, .unassigned] {
      let row = try #require(Self.shipRow(usage: usage))
      #expect(row.logistics == .notApplicable)
      // Without logistics: material + installation + copy.
      #expect(row.productionCost == .known(4_500_000))
      #expect(row.costPerUnit == .known(1_125_000))
      #expect(row.salesTax == .notApplicable)
      #expect(row.brokerFee == .notApplicable)
      #expect(row.saleTotal == .notApplicable)
      #expect(row.minimumSalePricePerUnit == .notApplicable)
      #expect(row.plannedPrice == .notApplicable)
      #expect(row.projectedProfit == .notApplicable)
      #expect(row.margin == .notApplicable)
      #expect(row.realProfit == .notApplicable)
      #expect(row.openUnits == 0)
    }
  }

  @Test
  func anAllianceSaleUsesItsFeeNoBrokerAHandOverAndOnlyAManualPrice() throws {
    let withoutPrice = try #require(Self.shipRow(usage: .sale(.alliance)))
    #expect(withoutPrice.logistics == .allianceHandover)
    #expect(withoutPrice.productionCost == .known(4_500_000))
    #expect(withoutPrice.salesTaxRate == 0)
    #expect(withoutPrice.brokerFee == .notApplicable)
    // The best sell of a hub never applies to the alliance.
    #expect(withoutPrice.plannedPrice == .unavailable)
    #expect(withoutPrice.projectedProfit == .unknown)

    let priced = try #require(
      Self.shipRow(
        settings: ProductionJobSettings(
          jobID: 1, usage: .sale(.alliance), plannedUnitPrice: 1_500_000,
          allianceFeeRate: 0.02)))
    #expect(priced.plannedPrice == .manual(1_500_000))
    expectClose(priced.salesTax.amount, 6_000_000 * 0.02)
    expectClose(priced.projectedProfit.amount, 6_000_000 * 0.98 - 4_500_000)
    expectClose(priced.minimumSalePricePerUnit.amount, 4_500_000 * 1.1 / 0.98 / 4)
  }

  @Test
  func manualPriceAndLogisticsWinAndMissingRoutesAreExplained() throws {
    let manual = try #require(
      Self.shipRow(
        settings: ProductionJobSettings(
          jobID: 1, usage: .sale(.hub(.home)), plannedUnitPrice: 2_500_000,
          logisticsCostTotal: 100_000)))
    #expect(manual.plannedPrice == .manual(2_500_000))
    #expect(manual.logistics == .manual(100_000))
    #expect(manual.productionCost == .known(4_600_000))

    let noRoute = try #require(Self.shipRow(logistics: [:]))
    #expect(noRoute.logistics == .unavailable(.routeMissing))
    #expect(noRoute.productionCost == .unknown)
    #expect(noRoute.projectedProfit == .unknown)

    let noSystem = try #require(Self.shipRow(logistics: [:], place: .unknown))
    #expect(noSystem.logistics == .unavailable(.productionSystemUnknown))

    let issue = try #require(
      Self.shipRow(
        logistics: [ProductionJobLogisticsKey(jobID: 1, role: .home): .unavailable(.quoteUnavailable)]))
    #expect(issue.logistics == .unavailable(.quoteUnavailable))
  }

  @Test
  func aMarketStockPricePassesItsSourceAndAMissingPriceStaysUnavailable() throws {
    let observed = Self.now.addingTimeInterval(-3_600)
    let stock = try #require(
      Self.shipRow(
        prices: [
          .home: [2_001: ProductionJobMarketPrice(
            unitPrice: 1_900_000, source: .marketStockPoint, observedAt: observed)]
        ]))
    #expect(
      stock.plannedPrice
        == .market(
          ProductionJobMarketPrice(
            unitPrice: 1_900_000, source: .marketStockPoint, observedAt: observed)))
    let none = try #require(Self.shipRow(prices: [:]))
    #expect(none.plannedPrice == .unavailable)
    #expect(none.saleTotal == .unknown)
    #expect(none.projectedProfit == .unknown)
    // Real profit needs no planned price.
    expectClose(none.realProfit.amount, -5_000_000)
  }

  @Test
  func runningJobsUseTheProvisionalValuationAndDeliveredJobsOnlyAFrozenOne() throws {
    let end = Self.now.addingTimeInterval(Self.day)
    let running = Self.record(
      id: 1, blueprintTypeID: 1_001, productTypeID: 2_001, runs: 4, status: "active",
      start: Self.jobStart, endDate: end, blueprintID: 500, cost: 200_000)
    let rows = ProductionJobOverview.rows(
      Self.input(
        records: [running],
        provisionalValuations: [1: Self.valuation(jobID: 1, own: 3_000_000, market: 3_300_000)],
        provisionalCopyCosts: [1: Self.copyCost(jobID: 1, cost: 300_000)]))
    let row = try #require(rows.first)
    #expect(row.isProvisional)
    #expect(row.status == .running)
    #expect(row.materialCost == .known(3_000_000))
    #expect(row.blueprintCost == .known(300_000))

    // A delivered job ignores provisional values and waits for its frozen
    // valuation; a valuation of an older rule does not count either.
    let delivered = Self.record(
      id: 2, blueprintTypeID: 1_001, productTypeID: 2_001, runs: 4, start: Self.jobStart,
      blueprintID: 500, cost: 200_000)
    let deliveredRows = ProductionJobOverview.rows(
      Self.input(
        records: [delivered],
        valuations: [2: Self.valuation(jobID: 2, own: 1, market: 1, rule: 1)],
        provisionalValuations: [2: Self.valuation(jobID: 2, own: 3_000_000, market: 3_300_000)]))
    let deliveredRow = try #require(deliveredRows.first)
    #expect(!deliveredRow.isProvisional)
    #expect(deliveredRow.materialCost == .unknown)
    #expect(deliveredRow.blueprintCost == .unknown)
    #expect(deliveredRow.productionCost == .unknown)
  }

  @Test
  func inventionUsesTheMarketValueOfItsInputsAndCopyingHasNoMaterial() throws {
    let invention = Self.record(
      id: 1, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000, runs: 10,
      successfulRuns: 4, start: Self.jobStart, cost: 50_000)
    let copying = Self.record(
      id: 2, activityID: 5, blueprintTypeID: 5_000, productTypeID: 5_000, runs: 10,
      start: Self.jobStart, cost: 20_000)
    let rows = ProductionJobOverview.rows(
      Self.input(
        records: [invention, copying],
        valuations: [1: Self.valuation(jobID: 1, own: nil, market: 700_000)],
        settings: [:]))
    let inventionRow = try #require(rows.first { $0.jobID == 1 })
    #expect(inventionRow.units == 4)
    #expect(inventionRow.materialCost == .known(700_000))
    #expect(inventionRow.blueprintCost == .notApplicable)
    #expect(inventionRow.productionCost == .known(750_000))
    #expect(inventionRow.materialEfficiency == .notApplicable)
    let copyingRow = try #require(rows.first { $0.jobID == 2 })
    #expect(copyingRow.materialCost == .notApplicable)
    #expect(copyingRow.productionCost == .known(20_000))
  }

  @Test
  func efficienciesComeFromTheValuationTheBlueprintOrThePreset() throws {
    let inventory: [Int64: ProductionJobBlueprintEfficiency] = [
      500: ProductionJobBlueprintEfficiency(materialEfficiency: 8, timeEfficiency: 16)
    ]
    let presetRow = try #require(
      ProductionJobOverview.rows(
        Self.input(
          records: [Self.record(id: 1, blueprintTypeID: 1_001, productTypeID: 2_001, blueprintID: 501)],
          valuations: [1: Self.valuation(jobID: 1, own: 1, market: 1, me: 10, meSource: .preset)],
          blueprints: inventory)
      ).first)
    #expect(presetRow.materialEfficiency == .preset(10))
    #expect(presetRow.timeEfficiency == .unknown)

    let running = Self.record(
      id: 2, blueprintTypeID: 1_001, productTypeID: 2_001, status: "active",
      endDate: Self.now.addingTimeInterval(Self.day), blueprintID: 500)
    let runningRow = try #require(
      ProductionJobOverview.rows(Self.input(records: [running], blueprints: inventory)).first)
    #expect(runningRow.materialEfficiency == .known(8))
    #expect(runningRow.timeEfficiency == .known(16))

    let unknown = Self.record(
      id: 3, blueprintTypeID: 1_001, productTypeID: 2_001, status: "active",
      endDate: Self.now.addingTimeInterval(Self.day), blueprintID: 999)
    let presetOnly = try #require(
      ProductionJobOverview.rows(
        Self.input(records: [unknown], blueprints: inventory, presets: [2_001: 10])
      ).first)
    #expect(presetOnly.materialEfficiency == .preset(10))

    let reaction = Self.record(
      id: 4, activityID: 9, blueprintTypeID: 4_000, productTypeID: 4_001, blueprintID: 500)
    let reactionRow = try #require(
      ProductionJobOverview.rows(Self.input(records: [reaction], blueprints: inventory)).first)
    #expect(reactionRow.materialEfficiency == .notApplicable)
    #expect(reactionRow.timeEfficiency == .notApplicable)
  }

  // MARK: Facility

  @Test
  func facilitiesResolveToAStoredSystemAStructureAHubOrOnlyAName() {
    let structures = [
      ProductionFacilityStructure(
        structureID: 1_000_000_000_001, solarSystemID: 30_000_001, solarSystemName: "B9E-H6")
    ]
    let hubs = [
      ProductionFacilityHub(
        role: .main, locationID: 60_003_760, solarSystemID: 30_000_142,
        solarSystemName: "Jita"),
      ProductionFacilityHub(
        role: .home, locationID: 1_000_000_000_009, solarSystemID: 30_000_001,
        solarSystemName: "B9E-H6"),
    ]
    let stored = ProductionFacilityResolver.resolve(
      facilityID: 1_000_000_000_777, storedSolarSystemID: 30_000_001, storedSystemName: nil,
      facilityName: "Fremde Struktur", structures: structures, hubs: hubs)
    #expect(stored.source == .storedSystem)
    #expect(stored.systemName == "B9E-H6")
    #expect(stored.hubRoles == [.home])
    #expect(stored.facilityName == "Fremde Struktur")

    let structure = ProductionFacilityResolver.resolve(
      facilityID: 1_000_000_000_001, facilityName: nil, structures: structures, hubs: hubs)
    #expect(structure.source == .configuredStructure)
    #expect(structure.solarSystemID == 30_000_001)
    #expect(structure.hubRoles == [.home])

    let hub = ProductionFacilityResolver.resolve(
      facilityID: 60_003_760, facilityName: "Jita IV - Moon 4", structures: structures, hubs: hubs)
    #expect(hub.source == .hubStation)
    #expect(hub.systemName == "Jita")
    #expect(hub.hubRoles == [.main])

    let nameOnly = ProductionFacilityResolver.resolve(
      facilityID: 60_000_001, facilityName: "Irgendeine Station", structures: structures,
      hubs: hubs)
    #expect(nameOnly.source == .facilityNameOnly)
    #expect(!nameOnly.isSystemKnown)
    #expect(nameOnly.hubRoles.isEmpty)

    let nothing = ProductionFacilityResolver.resolve(
      facilityID: nil, facilityName: nil, structures: structures, hubs: hubs)
    #expect(nothing == .unknown)
  }

  @Test
  func aConfiguredStructureOutsideEveryHubSystemCountsAsTheHomeHub() {
    // Owner decision 05.12.2026: like in the planner. B9E-H6 has two
    // configured structures, the Home Hub is in UALX-3.
    let structures = [
      ProductionFacilityStructure(
        structureID: 1_046_987_538_959, solarSystemID: 30_002_110, solarSystemName: "B9E-H6"),
      ProductionFacilityStructure(
        structureID: 1_047_214_915_313, solarSystemID: 30_004_807, solarSystemName: "UALX-3"),
    ]
    let hubs = [
      ProductionFacilityHub(
        role: .main, locationID: 60_003_760, solarSystemID: 30_000_142, solarSystemName: "Jita"),
      ProductionFacilityHub(
        role: .home, locationID: 1_046_664_001_931, solarSystemID: 30_004_807,
        solarSystemName: "UALX-3"),
    ]
    let stored = ProductionFacilityResolver.resolve(
      facilityID: 1_046_987_538_959, storedSolarSystemID: 30_002_110,
      facilityName: "B9E-H6 - GEZ T1 Ship Comp Equip", structures: structures, hubs: hubs)
    #expect(stored.source == .storedSystem)
    #expect(stored.isConfiguredStructure)
    #expect(stored.hubRoles.isEmpty)
    #expect(stored.countsAsHomeHub)
    #expect(stored.transportOrigins == [.home])

    // A structure in the Home system keeps its real hub.
    let atHome = ProductionFacilityResolver.resolve(
      facilityID: 1_047_214_915_313, facilityName: nil, structures: structures, hubs: hubs)
    #expect(atHome.isConfiguredStructure && atHome.hubRoles == [.home])
    #expect(!atHome.countsAsHomeHub && atHome.transportOrigins == [.home])

    // A foreign structure in the same system is no production base.
    let foreign = ProductionFacilityResolver.resolve(
      facilityID: 1_000_000_000_777, storedSolarSystemID: 30_002_110,
      facilityName: "Fremde Struktur", structures: structures, hubs: hubs)
    #expect(!foreign.isConfiguredStructure && !foreign.countsAsHomeHub)
    #expect(foreign.transportOrigins.isEmpty)
  }

  @Test
  func logisticsFromAProductionStructureStartAtTheHomeHub() {
    let structure = ProductionFacilityPlace(
      solarSystemID: 30_002_110, systemName: "B9E-H6", facilityName: "Factory", hubRoles: [],
      source: .storedSystem, isConfiguredStructure: true)
    let courier = TradeTransportBasis(
      legs: [.courier(TradeCourierLeg(origin: "Home", destination: "Jita", iskPerCubicMeter: 1_000))])
    func estimate(_ target: OpportunityHubRole) -> ProductionJobLogisticsEstimate {
      ProductionJobLogisticsEstimator.estimate(
        place: structure, target: target, typeID: 2_001, name: "Ship", units: 3,
        packagedVolumePerUnit: 10, unitCollateral: 1_000_000,
        transportBases: [TradeRoute(source: .home, target: .main): courier])
    }
    // Sold at the Home Hub: no transport, like in the planner.
    #expect(estimate(.home) == .cost(0))
    let expected = TradeCalculator.transportQuote(
      typeID: 2_001, name: "Ship", quantity: 3, packagedVolumePerUnit: 10,
      unitCollateral: 1_000_000, transport: courier
    ).total
    #expect(expected.map { $0 > 0 } == true)
    #expect(estimate(.main) == expected.map { .cost($0) })
    #expect(estimate(.coalition) == .unavailable(.routeMissing))
  }

  @Test
  func theAllianceFeeIsManualThenTheHomeHubsContractFeeThenZero() throws {
    func row(manual: Double?, contract: Double?) throws -> ProductionJobOverviewRow {
      let record = Self.record(
        id: 1, blueprintTypeID: 1_001, productTypeID: 2_001, runs: 4, start: Self.jobStart,
        blueprintID: 500, cost: 200_000)
      var input = Self.input(
        records: [record],
        valuations: [1: Self.valuation(jobID: 1, own: 4_000_000, market: 4_400_000)],
        copyCosts: [1: Self.copyCost(jobID: 1, cost: 300_000)],
        settings: [
          1: ProductionJobSettings(
            jobID: 1, usage: .sale(.alliance), plannedUnitPrice: 1_500_000,
            allianceFeeRate: manual)
        ])
      input.allianceContractFeeRate = contract
      return try #require(ProductionJobOverview.rows(input).first)
    }
    let contract = try row(manual: nil, contract: 0.01)
    #expect(contract.salesTaxRate == 0.01 && contract.allianceFeeSource == .publicContract)
    expectClose(contract.salesTax.amount, 6_000_000 * 0.01)
    expectClose(contract.minimumSalePricePerUnit.amount, 4_500_000 * 1.1 / 0.99 / 4)
    let manual = try row(manual: 0.02, contract: 0.01)
    #expect(manual.salesTaxRate == 0.02 && manual.allianceFeeSource == .manual)
    let assumption = try row(manual: nil, contract: nil)
    #expect(assumption.salesTaxRate == 0 && assumption.allianceFeeSource == .assumption)
    // An invalid contract rate never applies.
    let invalid = try row(manual: nil, contract: 1.5)
    #expect(invalid.salesTaxRate == 0 && invalid.allianceFeeSource == .assumption)
    // Hub rows have no alliance fee source.
    #expect(try #require(Self.shipRow()).allianceFeeSource == nil)
  }

  // MARK: Sold units as paid, open units as planned (05.12.2026)

  @Test
  func soldUnitsShowTheirWalletValuesAndOpenUnitsThePlannedValues() throws {
    // 1 of 4 sold for 2.1 M with 84 k tax from the journal and 42 k broker;
    // 3 open at 2 M with 4 % tax and 2 % broker.
    let sale = ProductionJobSale(
      jobID: 1, source: .market, characterID: 9, referenceID: 77,
      soldAt: Self.now.addingTimeInterval(-Self.day), quantity: 1, grossAmount: 2_100_000,
      salesTaxPaid: 84_000, brokerFee: 42_000, assignment: .fifo)
    let row = try #require(Self.shipRow(sales: [sale]))
    let split = try #require(row.saleSplit)
    #expect(split.soldUnits == 1 && split.openUnits == 3)
    #expect(split.soldGross == 2_100_000 && split.soldTax == 84_000 && split.soldBroker == 42_000)
    expectClose(split.plannedGross, 6_000_000)
    expectClose(row.saleTotal.amount, 8_100_000)
    expectClose(row.salesTax.amount, 84_000 + 6_000_000 * 0.04)
    expectClose(row.brokerFee.amount, 42_000 + 6_000_000 * 0.02)
    // Production cost and the minimum price stay cost based.
    #expect(row.productionCost == .known(5_000_000))
    expectClose(row.minimumSalePricePerUnit.amount, 5_000_000 * 1.1 / 0.94 / 4)

    // Without a journal share the tax of a sold unit follows the rate.
    let rateSale = ProductionJobSale(
      jobID: 1, source: .market, soldAt: Self.now, quantity: 4, grossAmount: 9_000_000,
      brokerFee: 180_000, assignment: .fifo)
    let sold = try #require(Self.shipRow(sales: [rateSale], prices: [:]))
    // Everything sold: no planned price needed.
    #expect(sold.saleTotal == .known(9_000_000))
    expectClose(sold.salesTax.amount, 9_000_000 * 0.04)
    #expect(sold.brokerFee == .known(180_000))

    // A market sale without a known broker fee leaves the broker unknown.
    let noBroker = ProductionJobSale(
      jobID: 1, source: .market, soldAt: Self.now, quantity: 1, grossAmount: 2_000_000,
      salesTaxPaid: 80_000, assignment: .fifo)
    let unknown = try #require(Self.shipRow(sales: [noBroker]))
    #expect(unknown.brokerFee == .unknown)
    expectClose(unknown.salesTax.amount, 80_000 + 6_000_000 * 0.04)
  }

  @Test
  func anAllianceRowSoldByContractShowsTheContractFeeAsTax() throws {
    func row(_ sale: ProductionJobSale) throws -> ProductionJobOverviewRow {
      try #require(
        Self.shipRow(
          settings: ProductionJobSettings(jobID: 1, usage: .sale(.alliance)), sales: [sale]))
    }
    // All 4 units by one contract of 6.3 M with 63 k fees, no planned price.
    let contract = try row(
      ProductionJobSale(
        jobID: 1, source: .contract, characterID: 9, referenceID: 5, contractID: 11,
        soldAt: Self.now, quantity: 4, grossAmount: 6_300_000, contractFee: 63_000,
        assignment: .fifo))
    #expect(contract.plannedPrice == .unavailable)
    #expect(contract.saleTotal == .known(6_300_000))
    #expect(contract.salesTax == .known(63_000))
    #expect(contract.brokerFee == .notApplicable)
    // A combined deposit booking leaves the fee unknown, never 0.
    let unknownFee = try row(
      ProductionJobSale(
        jobID: 1, source: .contract, characterID: 9, referenceID: 5, contractID: 11,
        soldAt: Self.now, quantity: 4, grossAmount: 6_300_000, contractFeeUnknown: true,
        assignment: .fifo))
    #expect(unknownFee.salesTax == .unknown)
    #expect(unknownFee.saleTotal == .known(6_300_000))
    // A sale by hand pays no fee.
    let manual = try row(
      ProductionJobSale(
        jobID: 1, source: .manual, soldAt: Self.now, quantity: 4, grossAmount: 6_500_000,
        assignment: .manual))
    #expect(manual.salesTax == .known(0))
    #expect(manual.saleTotal == .known(6_500_000))
    // Partly sold without a planned price: the open part is unknown.
    let partial = try row(
      ProductionJobSale(
        jobID: 1, source: .manual, soldAt: Self.now, quantity: 1, grossAmount: 1_600_000,
        assignment: .manual))
    #expect(partial.saleTotal == .unknown)
    #expect(partial.salesTax == .unknown)
  }

  // MARK: Completed rows (05.12.2026)

  @Test
  func completedRowsAreDeliveredAndSoldOutOrForFurtherProductionOrConsumption() throws {
    func sale(_ quantity: Int64) -> ProductionJobSale {
      ProductionJobSale(
        jobID: 1, source: .manual, soldAt: Self.now, quantity: quantity,
        grossAmount: Double(quantity) * 2_000_000, assignment: .manual)
    }
    #expect(try #require(Self.shipRow(sales: [sale(4)])).isCompleted)
    #expect(try #require(Self.shipRow(sales: [sale(3)])).isCompleted == false)
    #expect(try #require(Self.shipRow()).isCompleted == false)
    #expect(try #require(Self.shipRow(usage: .furtherProduction)).isCompleted)
    #expect(try #require(Self.shipRow(usage: .consumption)).isCompleted)
    #expect(try #require(Self.shipRow(usage: .unassigned)).isCompleted == false)
    #expect(
      try #require(
        Self.shipRow(
          settings: ProductionJobSettings(jobID: 1, usage: .sale(.alliance)), sales: [sale(4)])
      ).isCompleted)

    // Sold before delivery stays open; so do unknown units.
    let rows = Self.filterRows()
    #expect(rows.first { $0.jobID == 6 }?.isCompleted == false)
    #expect(rows.first { $0.jobID == 3 }?.isCompleted == true)
    #expect(rows.first { $0.jobID == 4 }?.isCompleted == true)
    let unknownUnits = ProductionJobOverview.rows(
      Self.input(
        records: [
          Self.record(id: 9, blueprintTypeID: 9_999, productTypeID: 9_998, runs: 3)
        ],
        settings: [9: ProductionJobSettings(jobID: 9, usage: .sale(.hub(.home)))]))
    #expect(unknownUnits.first?.units == nil)
    #expect(unknownUnits.first?.isCompleted == false)
  }

  // MARK: Filters, summary, sorting

  @Test
  func filtersSelectByCharacterPeriodAndUsage() {
    let rows = Self.filterRows()
    func ids(_ filter: ProductionJobOverviewFilter, character: Int64? = nil, since: Date? = nil)
      -> [Int64]
    {
      ProductionJobOverview.filtered(rows, characterID: character, since: since, filter: filter)
        .map(\.jobID)
    }
    #expect(ids(.all) == [1, 2, 3, 4, 5, 6])
    #expect(ids(.sale) == [1, 2, 6])
    #expect(ids(.furtherProduction) == [3])
    #expect(ids(.consumption) == [4])
    #expect(ids(.unassigned) == [5])
    #expect(ids(.running) == [6])
    #expect(ids(.all, character: 2) == [2, 4])
    #expect(ids(.all, since: Self.now.addingTimeInterval(-2 * Self.day)) == [1, 2, 6])
  }

  @Test
  func theSummaryCountsDeliveredSaleRowsAndTheRunningOnesSeparately() {
    let rows = Self.filterRows()
    let summary = ProductionJobOverview.summary(rows, characterID: nil, since: nil)
    #expect(summary.productionCount == 2)
    #expect(summary.runningSaleRows == 1)
    #expect(summary.units == 8)
    #expect(summary.rowsWithoutUnits == 0)
    // Row 2 has no planned price: no projected profit, but a real one.
    #expect(summary.rowsWithoutProjectedProfit == 1)
    expectClose(summary.projectedProfit, 2_520_000)
    #expect(summary.rowsWithoutRealProfit == 0)
    expectClose(summary.realProfit, -10_000_000)
    let character = ProductionJobOverview.summary(rows, characterID: 2, since: nil)
    #expect(character.productionCount == 1)
    #expect(character.runningSaleRows == 0)
  }

  /// Owner decision 04.12.2026: the job kinds narrow the table and the cards.
  @Test
  func theJobKindsNarrowTheTableAndTheCardsAlike() {
    let records = [
      Self.record(id: 1, blueprintTypeID: 1_000, productTypeID: 2_000),
      Self.record(
        id: 2, characterID: 2, characterName: "Bravo", activityID: 9, blueprintTypeID: 4_000,
        productTypeID: 4_001),
      Self.record(
        id: 3, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000, runs: 2,
        successfulRuns: 1),
      Self.record(id: 4, activityID: 5, blueprintTypeID: 5_000, productTypeID: 5_000, runs: 3),
    ]
    let rows = ProductionJobOverview.rows(
      Self.input(
        records: records,
        settings: [
          1: ProductionJobSettings(jobID: 1, usage: .sale(.hub(.home))),
          2: ProductionJobSettings(jobID: 2, usage: .sale(.hub(.main))),
          3: ProductionJobSettings(jobID: 3, usage: .sale(.alliance)),
        ]))
    #expect(
      rows.sorted { $0.jobID < $1.jobID }.map(\.kind)
        == [.manufacturing, .reaction, .invention, .copying])
    func ids(
      _ kinds: Set<ProductionJobKind>, filter: ProductionJobOverviewFilter = .all,
      character: Int64? = nil
    ) -> [Int64] {
      ProductionJobOverview.filtered(
        rows, characterID: character, since: nil, kinds: kinds, filter: filter
      ).map(\.jobID).sorted()
    }
    #expect(ids(Set(ProductionJobKind.allCases)) == [1, 2, 3, 4])
    #expect(ids([.manufacturing, .reaction]) == [1, 2])
    #expect(ids([.invention]) == [3])
    #expect(ids([.copying], filter: .sale).isEmpty)
    #expect(ids([.reaction], character: 1).isEmpty)
    #expect(ids([]).isEmpty)
    // Without kinds every kind is shown.
    #expect(
      ProductionJobOverview.filtered(rows, characterID: nil, since: nil, filter: .all).count == 4)

    func summary(_ kinds: Set<ProductionJobKind>) -> ProductionJobOverviewSummary {
      ProductionJobOverview.summary(rows, characterID: nil, since: nil, kinds: kinds)
    }
    #expect(ProductionJobOverview.summary(rows, characterID: nil, since: nil).productionCount == 3)
    #expect(summary([.manufacturing, .reaction]).productionCount == 2)
    #expect(summary([.manufacturing, .reaction]).units == 300)
    #expect(summary([.reaction]).productionCount == 1)
    #expect(summary([.reaction]).units == 200)
    #expect(summary([]) == .empty)
  }

  /// Owner decision 07.12.2026: the item filter is a part of the shown name,
  /// case and diacritics ignored; an unresolved name never matches a query.
  @Test
  func theItemMatchIgnoresCaseAndDiacriticsAndNeverMatchesAMissingName() {
    #expect(ProductionJobOverview.itemMatches("Fenrir", query: ""))
    #expect(ProductionJobOverview.itemMatches(nil, query: " "))
    #expect(ProductionJobOverview.itemMatches(nil, query: "fen") == false)
    #expect(ProductionJobOverview.itemMatches("Fenrir Blueprint", query: "  RIR BLUE "))
    #expect(ProductionJobOverview.itemMatches("Ëxample Plate", query: "exa"))
    #expect(ProductionJobOverview.itemMatches("Fenrir", query: "Rhea") == false)
  }

  /// Owner decision 07.12.2026: the item filter narrows the table and the
  /// cards alike, together with the other filters.
  @Test
  func theItemFilterNarrowsTheTableAndTheCardsAlike() {
    let records = [
      Self.record(id: 1, blueprintTypeID: 1_000, productTypeID: 2_000),
      Self.record(
        id: 2, characterID: 2, characterName: "Bravo", activityID: 9, blueprintTypeID: 4_000,
        productTypeID: 4_001),
      Self.record(
        id: 3, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000, runs: 2,
        successfulRuns: 1),
      Self.record(id: 4, activityID: 5, blueprintTypeID: 5_000, productTypeID: 5_000, runs: 3),
    ]
    var input = Self.input(
      records: records,
      settings: [
        1: ProductionJobSettings(jobID: 1, usage: .sale(.hub(.home))),
        2: ProductionJobSettings(jobID: 2, usage: .sale(.hub(.main))),
        3: ProductionJobSettings(jobID: 3, usage: .sale(.alliance)),
      ])
    input.names = [2_000: "Capital Armor Plates", 4_001: "Fenrir", 6_000: "Fenrir Blueprint"]
    let rows = ProductionJobOverview.rows(input)
    func ids(
      _ query: String, filter: ProductionJobOverviewFilter = .all, character: Int64? = nil,
      kinds: Set<ProductionJobKind> = Set(ProductionJobKind.allCases)
    ) -> [Int64] {
      ProductionJobOverview.filtered(
        rows, characterID: character, since: nil, kinds: kinds, itemQuery: query, filter: filter
      ).map(\.jobID).sorted()
    }
    #expect(ids("") == [1, 2, 3, 4])
    #expect(ids("   ") == [1, 2, 3, 4])
    #expect(ids("fenrir") == [2, 3])
    #expect(ids(" FENRIR blue") == [3])
    #expect(ids("armor") == [1])
    #expect(ids("Rhea").isEmpty)
    // The unresolved copy product never matches a query, not even its ID.
    #expect(ids("5000").isEmpty)
    #expect(ids("5_000").isEmpty)
    // Together with the other filters.
    #expect(ids("fenrir", character: 2) == [2])
    #expect(ids("fenrir", kinds: [.invention]) == [3])
    #expect(ids("armor", filter: .running).isEmpty)

    let all = ProductionJobOverview.summary(rows, characterID: nil, since: nil)
    #expect(all.productionCount == 3)
    let fenrir = ProductionJobOverview.summary(
      rows, characterID: nil, since: nil, itemQuery: "fenrir")
    #expect(fenrir.productionCount == 2)
    #expect(fenrir.units == 201)
    #expect(
      ProductionJobOverview.summary(rows, characterID: nil, since: nil, itemQuery: " ") == all)
    #expect(
      ProductionJobOverview.summary(rows, characterID: nil, since: nil, itemQuery: "Rhea")
        == .empty)
  }

  @Test
  func sortingUsesTypedValuesKeepsMissingValuesLastAndTheJobIDAsTieBreaker() {
    let rows = Self.filterRows()
    func order(_ column: ProductionJobOverviewColumn, _ order: SortOrder = .forward) -> [Int64] {
      ProductionJobOverviewSorter.sorted(
        rows, by: ProductionJobOverviewComparator(column: column, order: order)
      ).map(\.jobID)
    }
    // Planned price: 1 and 6 known (2 M each), the rest missing.
    #expect(order(.plannedPrice) == [1, 6, 2, 3, 4, 5])
    #expect(order(.plannedPrice, .reverse) == [2, 3, 4, 5, 1, 6])
    // Usage rank: Main sale, Home sales, further production, consumption,
    // not set; equal ranks keep the job ID order in both directions.
    #expect(order(.usage) == [2, 1, 6, 3, 4, 5])
    #expect(order(.usage, .reverse) == [5, 4, 3, 1, 6, 2])
    // Status: running before delivered.
    #expect(order(.status) == [6, 1, 2, 3, 4, 5])
    // Product names: resolved A–Z, the unresolved product 9_999 last.
    #expect(order(.product).last == 5)
    #expect(order(.product, .reverse).first == 5)
    #expect(order(.character) == [1, 3, 5, 6, 2, 4])
  }

  /// Column „Start“ (owner decision 07.12.2026): the start ESI reported; a
  /// stored job without one stays missing and never borrows the end date.
  @Test
  func theStartColumnSortsByTheReportedStartAndKeepsAMissingStartLast() {
    let end3 = Self.jobStart.addingTimeInterval(3 * Self.day)
    let withoutStart = IndustryJobHistoryRecord(
      jobID: 3, characterID: 1, characterName: "Alpha", activityID: 1,
      blueprintTypeID: 1_000, productTypeID: 2_000, runs: 1, successfulRuns: nil,
      status: "delivered", startDate: nil, endDate: end3, completedDate: end3,
      firstSeenAt: Self.jobStart, lastSeenAt: end3, blueprintID: nil, cost: nil)
    let records = [
      Self.record(
        id: 1, start: Self.jobStart.addingTimeInterval(2 * Self.day),
        endDate: Self.jobStart.addingTimeInterval(2.5 * Self.day)),
      Self.record(
        id: 2, start: Self.jobStart, endDate: Self.jobStart.addingTimeInterval(4 * Self.day)),
      withoutStart,
    ]
    let rows = ProductionJobOverview.rows(Self.input(records: records))
    #expect(rows.count == 3)
    func order(_ column: ProductionJobOverviewColumn, _ order: SortOrder = .forward) -> [Int64] {
      ProductionJobOverviewSorter.sorted(
        rows, by: ProductionJobOverviewComparator(column: column, order: order)
      ).map(\.jobID)
    }
    let missing = rows.first { $0.jobID == 3 }
    #expect(missing?.recordedStartDate == nil)
    #expect(missing?.sortValue(.start) == nil)
    // The start-date filter and the sale matching keep the end as fallback.
    #expect(missing?.startDate == end3)
    #expect(rows.first { $0.jobID == 2 }?.recordedStartDate == Self.jobStart)
    #expect(order(.start) == [2, 1, 3])
    #expect(order(.start, .reverse) == [3, 1, 2])
    // Start and end are separate columns with their own order.
    #expect(order(.date) == [1, 3, 2])
    #expect(ProductionJobOverviewColumn.allCases.prefix(2) == [.start, .date])
  }

  // MARK: Open sell orders (SELL_ORDER_ZUORDNUNG_PLAN O1)

  @Test
  func listedUnitsCountAtTheirOrderPriceAndOnlyTheRestAtThePlannedPrice() throws {
    let row = try #require(
      Self.shipRow(listings: [1: [Self.listing(1, price: 2_500_000, quantity: 3)]]))
    #expect(row.listedUnits == .known(3))
    #expect(row.listings.map(\.order.orderID) == [1])
    // 3 × 2.5 M × 0.94 at the order price, 1 × 2 M × 0.94 at the plan price.
    expectClose(row.listedNet.amount, 7_050_000)
    expectClose(row.projectedProfit.amount, 7_050_000 + 1_880_000 - 5_000_000)
    expectClose(row.margin.amount, 3_930_000 / 8_930_000)
    // Planned values of the row stay at the planned price.
    #expect(row.saleTotal == .known(8_000_000))
    #expect(row.plannedPrice.unitPrice == 2_000_000)
    #expect(row.openUnits == 4)
  }

  @Test
  func whenEveryOpenUnitIsListedTheProjectedProfitNeedsNoPlannedPrice() throws {
    let noPrice: [OpportunityHubRole: [Int64: ProductionJobMarketPrice]] = [:]
    let unlisted = try #require(Self.shipRow(prices: noPrice, listings: [:]))
    #expect(unlisted.listedUnits == .known(0))
    #expect(unlisted.listedNet == .known(0))
    #expect(unlisted.projectedProfit == .unknown)

    let listed = try #require(
      Self.shipRow(
        prices: noPrice,
        listings: [
          1: [
            Self.listing(1, price: 2_500_000, quantity: 3),
            Self.listing(2, character: 2, price: 2_400_000, quantity: 1),
          ]
        ]))
    #expect(listed.listedUnits == .known(4))
    expectClose(listed.listedNet.amount, (7_500_000 + 2_400_000) * 0.94)
    expectClose(listed.projectedProfit.amount, 9_306_000 - 5_000_000)
  }

  @Test
  func soldListedAndRestUnitsAddUpInTheProjectedProfit() throws {
    let sale = ProductionJobSale(
      jobID: 1, source: .market, characterID: 9, referenceID: 77,
      soldAt: Self.now.addingTimeInterval(-Self.day), quantity: 1, grossAmount: 2_100_000,
      salesTaxPaid: 84_000, brokerFee: 42_000, assignment: .fifo)
    let row = try #require(
      Self.shipRow(
        sales: [sale], listings: [1: [Self.listing(1, price: 2_500_000, quantity: 2)]]))
    #expect(row.openUnits == 3)
    #expect(row.listedUnits == .known(2))
    // Realized 1.974 M + listed 2 × 2.5 M × 0.94 + rest 1 × 2 M × 0.94.
    expectClose(row.projectedProfit.amount, 1_974_000 + 4_700_000 + 1_880_000 - 5_000_000)
    expectClose(row.realProfit.amount, 1_974_000 - 5_000_000)
  }

  @Test
  func listedUnitsAreUnknownWithoutOrderDataAndNotApplicableOutsideAHubSale() throws {
    // Without order data the planned price values every open unit as before.
    let unknown = try #require(Self.shipRow())
    #expect(unknown.listedUnits == .unknown)
    #expect(unknown.listedNet == .unknown)
    expectClose(unknown.projectedProfit.amount, 2_520_000)

    let listings: [Int64: [ProductionJobListing]] = [
      1: [Self.listing(1, price: 2_500_000, quantity: 3)]
    ]
    let consumption = try #require(Self.shipRow(usage: .consumption, listings: listings))
    #expect(consumption.listedUnits == .notApplicable)
    #expect(consumption.listedNet == .notApplicable)
    #expect(consumption.listings.isEmpty)
    let alliance = try #require(
      Self.shipRow(
        settings: ProductionJobSettings(
          jobID: 1, usage: .sale(.alliance), plannedUnitPrice: 1_900_000),
        listings: listings))
    #expect(alliance.listedUnits == .notApplicable)
    #expect(alliance.listings.isEmpty)
    expectClose(alliance.projectedProfit.amount, 4 * 1_900_000 - 4_500_000)
  }

  @Test
  func aMissingRateMakesTheListedNetAndTheProjectedProfitUnknown() throws {
    var input = Self.input(
      records: [
        Self.record(
          id: 1, blueprintTypeID: 1_001, productTypeID: 2_001, runs: 4, start: Self.jobStart,
          blueprintID: 500, cost: 200_000)
      ],
      valuations: [1: Self.valuation(jobID: 1, own: 4_000_000, market: 4_400_000)],
      copyCosts: [1: Self.copyCost(jobID: 1, cost: 300_000)],
      settings: [1: ProductionJobSettings(jobID: 1, usage: .sale(.hub(.coalition)))],
      logistics: [ProductionJobLogisticsKey(jobID: 1, role: .coalition): .cost(0)])
    input.listings = [1: [Self.listing(1, price: 2_500_000, quantity: 4)]]
    let row = try #require(ProductionJobOverview.rows(input).first)
    #expect(row.listedUnits == .known(4))
    #expect(row.listedNet == .unknown)
    #expect(row.projectedProfit == .unknown)
  }

  @Test
  func theUsageKnowsWhetherItCameFromASellOrder() throws {
    let fromOrder = ProductionJobUsageChoice(
      manual: .sale(.hub(.main)), origin: .sellOrder, suggestsFurtherProduction: false)
    #expect(fromOrder.source == .sellOrder && !fromOrder.isManual)
    #expect(fromOrder.usage == .sale(.hub(.main)) && !fromOrder.acceptsOrderUsage)
    let open = ProductionJobUsageChoice(manual: nil, suggestsFurtherProduction: false)
    #expect(open.source == .suggestion && open.acceptsOrderUsage)
    let further = ProductionJobUsageChoice(manual: nil, suggestsFurtherProduction: true)
    #expect(!further.acceptsOrderUsage)
    let manualNotSet = ProductionJobUsageChoice(
      manual: .unassigned, suggestsFurtherProduction: false)
    #expect(manualNotSet.source == .manual && !manualNotSet.acceptsOrderUsage)

    let row = try #require(
      Self.shipRow(
        settings: ProductionJobSettings(
          jobID: 1, usage: .sale(.hub(.home)), usageOrigin: .sellOrder)))
    #expect(row.usage.source == .sellOrder)
    #expect(row.usage.usage == .sale(.hub(.home)))
    #expect(!ProductionSaleInflow(row: row).acceptsOrderUsage)
    let unassigned = try #require(Self.shipRow(settings: ProductionJobSettings(jobID: 1)))
    #expect(unassigned.usage.source == .suggestion)
    #expect(ProductionSaleInflow(row: unassigned).acceptsOrderUsage)
  }

  @Test
  func theListedColumnSortsKnownUnitsFirstWithTheJobIDAsTieBreaker() {
    let rows = Self.filterRows(listings: [1: [Self.listing(1, price: 2_500_000, quantity: 3)]])
    func order(_ order: SortOrder) -> [Int64] {
      ProductionJobOverviewSorter.sorted(
        rows, by: ProductionJobOverviewComparator(column: .listed, order: order)
      ).map(\.jobID)
    }
    // Hub sales 2 and 6 list nothing, 1 lists 3; 3, 4, 5 sell at no hub.
    #expect(order(.forward) == [2, 6, 1, 3, 4, 5])
    #expect(order(.reverse) == [3, 4, 5, 1, 2, 6])
  }

  // MARK: - Helpers

  private static func listing(
    _ orderID: Int64, character: Int64 = 1, price: Double, quantity: Int64
  ) -> ProductionJobListing {
    ProductionJobListing(
      order: OpenSellOrder(
        characterID: character, characterName: "Alpha", orderID: orderID, typeID: 2_001,
        locationID: 1_035_466_617_946, price: price, volumeRemain: quantity,
        issued: now.addingTimeInterval(-day)),
      quantity: quantity)
  }

  private func units(
    _ record: IndustryJobHistoryRecord, _ table: ProductionStatisticsOutputTable
  ) -> Int64? {
    guard let kind = ProductionJobKind(esiActivityID: record.activityID) else { return nil }
    return ProductionJobOverview.units(of: record, kind: kind, outputTable: table)
  }

  private func expectClose(
    _ value: Double?, _ expected: Double, sourceLocation: SourceLocation = #_sourceLocation
  ) {
    guard let value else {
      Issue.record("Value is missing, expected \(expected)", sourceLocation: sourceLocation)
      return
    }
    #expect(abs(value - expected) < 0.000_1, sourceLocation: sourceLocation)
  }

  /// Six rows: 1 a Home sale with a best sell, 2 a Main sale without a
  /// price, 3 further production, 4 consumption, 5 not set (unresolved
  /// product), 6 a running Home sale. Characters: 1 "Alpha" (1, 3, 5, 6), 2
  /// "Bravo" (2, 4).
  private static func filterRows(
    listings: [Int64: [ProductionJobListing]]? = nil
  ) -> [ProductionJobOverviewRow] {
    let early = now.addingTimeInterval(-5 * day)
    let late = now.addingTimeInterval(-day)
    func ship(_ id: Int64, character: Int64, completed: Date, status: String = "delivered")
      -> IndustryJobHistoryRecord
    {
      record(
        id: id, characterID: character, characterName: character == 1 ? "Alpha" : "Bravo",
        blueprintTypeID: 1_001, productTypeID: 2_001, runs: 4, status: status,
        start: jobStart, endDate: status == "delivered" ? completed : now.addingTimeInterval(day),
        completedDate: status == "delivered" ? completed : nil, blueprintID: 500,
        cost: 200_000)
    }
    let records = [
      ship(1, character: 1, completed: late),
      ship(2, character: 2, completed: late),
      ship(3, character: 1, completed: early),
      ship(4, character: 2, completed: early),
      record(
        id: 5, characterID: 1, characterName: "Alpha", blueprintTypeID: 1_009,
        productTypeID: 9_999, runs: 1, start: jobStart, endDate: early, completedDate: early,
        cost: 1),
      ship(6, character: 1, completed: late, status: "active"),
    ]
    var valuations: [Int64: IndustryJobValuation] = [:]
    var copyCosts: [Int64: IndustryJobBlueprintCopyCost] = [:]
    for id in [Int64(1), 2, 3, 4] {
      valuations[id] = valuation(jobID: id, own: 4_000_000, market: 4_400_000)
      copyCosts[id] = copyCost(jobID: id, cost: 300_000)
    }
    var input = input(
      records: records, valuations: valuations,
      provisionalValuations: [6: valuation(jobID: 6, own: 4_000_000, market: 4_400_000)],
      copyCosts: copyCosts,
      provisionalCopyCosts: [6: copyCost(jobID: 6, cost: 300_000)],
      settings: [
        1: ProductionJobSettings(jobID: 1, usage: .sale(.hub(.home))),
        2: ProductionJobSettings(jobID: 2, usage: .sale(.hub(.main))),
        3: ProductionJobSettings(jobID: 3, usage: .furtherProduction),
        4: ProductionJobSettings(jobID: 4, usage: .consumption),
        6: ProductionJobSettings(jobID: 6, usage: .sale(.hub(.home))),
      ],
      logistics: [
        ProductionJobLogisticsKey(jobID: 1, role: .home): .cost(500_000),
        ProductionJobLogisticsKey(jobID: 2, role: .main): .cost(500_000),
        ProductionJobLogisticsKey(jobID: 6, role: .home): .cost(500_000),
      ])
    input.names = [2_001: "Rhea"]
    input.bestSellPrices = [
      .home: [2_001: ProductionJobMarketPrice(unitPrice: 2_000_000, source: .hubScan)]
    ]
    input.listings = listings
    return ProductionJobOverview.rows(input)
  }

  /// One delivered Rhea job (4 units) for sale at the Home Hub with own
  /// material 4.0 M (market 4.4 M), installation 0.2 M, copy 0.3 M,
  /// logistics 0.5 M; Home fees 4 % tax and 2 % broker; best sell 2 M.
  private static func shipRow(
    usage: ProductionJobUsage = .sale(.hub(.home)),
    settings: ProductionJobSettings? = nil,
    sales: [ProductionJobSale] = [],
    logistics: [ProductionJobLogisticsKey: ProductionJobLogisticsEstimate]? = nil,
    place: ProductionFacilityPlace? = nil,
    prices: [OpportunityHubRole: [Int64: ProductionJobMarketPrice]]? = nil,
    listings: [Int64: [ProductionJobListing]]? = nil
  ) -> ProductionJobOverviewRow? {
    let record = record(
      id: 1, blueprintTypeID: 1_001, productTypeID: 2_001, runs: 4, start: jobStart,
      blueprintID: 500, cost: 200_000)
    var input = input(
      records: [record],
      valuations: [1: valuation(jobID: 1, own: 4_000_000, market: 4_400_000)],
      copyCosts: [1: copyCost(jobID: 1, cost: 300_000)],
      settings: [1: settings ?? ProductionJobSettings(jobID: 1, usage: usage)],
      logistics: logistics ?? [ProductionJobLogisticsKey(jobID: 1, role: .home): .cost(500_000)])
    input.sales = sales
    input.places = [
      1: place
        ?? ProductionFacilityPlace(
          solarSystemID: 30_000_001, systemName: "B9E-H6", facilityName: nil, hubRoles: [],
          source: .configuredStructure)
    ]
    input.bestSellPrices =
      prices ?? [.home: [2_001: ProductionJobMarketPrice(unitPrice: 2_000_000, source: .hubScan)]]
    input.listings = listings
    return ProductionJobOverview.rows(input).first
  }

  private static func input(
    records: [IndustryJobHistoryRecord],
    valuations: [Int64: IndustryJobValuation] = [:],
    provisionalValuations: [Int64: IndustryJobValuation] = [:],
    copyCosts: [Int64: IndustryJobBlueprintCopyCost] = [:],
    provisionalCopyCosts: [Int64: IndustryJobBlueprintCopyCost] = [:],
    settings: [Int64: ProductionJobSettings] = [:],
    logistics: [ProductionJobLogisticsKey: ProductionJobLogisticsEstimate] = [:],
    blueprints: [Int64: ProductionJobBlueprintEfficiency] = [:],
    presets: [Int64: Int] = [:]
  ) -> ProductionJobOverviewInput {
    ProductionJobOverviewInput(
      records: records,
      outputTable: outputTable,
      valuations: valuations,
      provisionalValuations: provisionalValuations,
      blueprintCopyCosts: copyCosts,
      provisionalBlueprintCopyCosts: provisionalCopyCosts,
      settings: settings,
      feeRates: [
        .home: ProductionJobFeeRates(salesTaxRate: 0.04, brokerFeeRate: 0.02),
        .main: ProductionJobFeeRates(salesTaxRate: 0.036, brokerFeeRate: 0.015),
      ],
      logisticsEstimates: logistics,
      blueprintEfficiencies: blueprints,
      materialEfficiencyPresets: presets,
      startDate: ProductionJobOverview.defaultStartDate,
      now: now)
  }

  private static func valuation(
    jobID: Int64,
    own: Double?,
    market: Double?,
    me: Int = 10,
    meSource: IndustryJobMaterialEfficiencySource = .blueprint,
    rule: Int = ProductionJobValuator.ruleVersion
  ) -> IndustryJobValuation {
    IndustryJobValuation(
      jobID: jobID, regionID: 10_000_002, valuedAt: now, productUnitPrice: nil,
      productPriceDay: nil, materialValue: market, materialsWithoutPrice: 0,
      materialEfficiency: me, materialEfficiencySource: meSource, ruleVersion: rule,
      ownMaterialValue: own)
  }

  private static func copyCost(jobID: Int64, cost: Double) -> IndustryJobBlueprintCopyCost {
    IndustryJobBlueprintCopyCost(
      jobID: jobID, valuedAt: now, kind: .copy, averagePricePerRun: cost / 4, offerCount: 3,
      cost: cost)
  }

  // MARK: Runtime helpers (P4)

  @Test
  func inflowsOfTheSharedFIFOFollowTheRowRules() {
    let records = [
      Self.record(id: 1, blueprintTypeID: 1_001, productTypeID: 2_001, runs: 2),
      // Running (ready, not delivered): nothing to sell yet.
      Self.record(id: 2, blueprintTypeID: 1_001, productTypeID: 2_001, status: "active"),
      // Started before the overview start.
      Self.record(
        id: 3, blueprintTypeID: 1_001, productTypeID: 2_001,
        start: ProductionJobOverview.defaultStartDate.addingTimeInterval(-Self.day)),
      Self.record(id: 4, blueprintTypeID: 1_001, productTypeID: 2_001, status: "cancelled"),
      // Its product is the material of the later reaction 6.
      Self.record(id: 5, blueprintTypeID: 1_000, productTypeID: 2_000),
      Self.record(
        id: 6, activityID: 11, blueprintTypeID: 4_000, productTypeID: 4_001,
        start: Self.jobStart.addingTimeInterval(Self.day)),
    ]
    let inflows = ProductionSaleInflow.inflows(
      records: records,
      outputTable: Self.outputTable,
      settings: [1: ProductionJobSettings(jobID: 1, usage: .sale(.hub(.home)))],
      activePlanMaterialTypeIDs: [],
      startDate: ProductionJobOverview.defaultStartDate,
      now: Self.now)
    #expect(inflows.map(\.jobID) == [1, 2, 5, 6])
    #expect(inflows.map(\.typeID) == [2_001, 2_001, 2_000, 4_001])
    #expect(inflows.map(\.units) == [2, 1, 100, 200])
    #expect(inflows.map(\.usage) == [.sale(.hub(.home)), .unassigned, .furtherProduction, .unassigned])
    // Only rows without a stored usage and the suggestion „Nicht festgelegt“
    // may take a usage from an open sell order (SELL_ORDER_ZUORDNUNG_PLAN O3).
    #expect(inflows.map(\.acceptsOrderUsage) == [false, true, false, true])
    let stored = ProductionSaleInflow.inflows(
      records: records,
      outputTable: Self.outputTable,
      settings: [
        2: ProductionJobSettings(jobID: 2, usage: .unassigned),
        6: ProductionJobSettings(jobID: 6, usage: .sale(.hub(.main)), usageOrigin: .sellOrder),
      ],
      activePlanMaterialTypeIDs: [],
      startDate: ProductionJobOverview.defaultStartDate,
      now: Self.now)
    #expect(stored.map(\.acceptsOrderUsage) == [true, false, false, false])
    #expect(stored.last?.usage == .sale(.hub(.main)))
    #expect(inflows[0].availableAt == Self.jobStart.addingTimeInterval(Self.day))
    #expect(inflows[1].availableAt == nil)
    #expect(inflows[0].startedAt == Self.jobStart)
  }

  @Test
  func logisticsEstimatesNeedASystemAndARoute() {
    let atMain = ProductionFacilityPlace(
      solarSystemID: 30_000_142, systemName: "Jita", facilityName: "Factory",
      hubRoles: [.main], source: .storedSystem)
    let elsewhere = ProductionFacilityPlace(
      solarSystemID: 30_000_001, systemName: "Elsewhere", facilityName: "Factory",
      hubRoles: [], source: .storedSystem)
    let courier = TradeTransportBasis(
      legs: [.courier(TradeCourierLeg(origin: "Jita", destination: "Home", iskPerCubicMeter: 1_000))])
    let bases = [TradeRoute(source: .main, target: .home): courier]
    func estimate(
      _ place: ProductionFacilityPlace, _ target: OpportunityHubRole, units: Int64? = 3
    ) -> ProductionJobLogisticsEstimate {
      ProductionJobLogisticsEstimator.estimate(
        place: place, target: target, typeID: 2_001, name: "Ship", units: units,
        packagedVolumePerUnit: 10, unitCollateral: 1_000_000, transportBases: bases)
    }
    #expect(estimate(.unknown, .home) == .unavailable(.productionSystemUnknown))
    #expect(estimate(atMain, .main) == .cost(0))
    let expected = TradeCalculator.transportQuote(
      typeID: 2_001, name: "Ship", quantity: 3, packagedVolumePerUnit: 10,
      unitCollateral: 1_000_000, transport: courier
    ).total
    #expect(expected.map { $0 > 0 } == true)
    #expect(estimate(atMain, .home) == expected.map { .cost($0) })
    #expect(estimate(atMain, .coalition) == .unavailable(.routeMissing))
    #expect(estimate(elsewhere, .home) == .unavailable(.routeMissing))
    #expect(estimate(atMain, .home, units: nil) == .unavailable(.quoteUnavailable))
  }

  @Test
  func inventionInputsAreValuedAtTheStartDayPrice() throws {
    let invention = Self.record(id: 7, activityID: 8, blueprintTypeID: 1_000, runs: 4)
    func series(_ typeID: Int64, _ days: [(Double, Double)]) -> MarketTypeDailyPrices {
      let points = days.map {
        (MarketTypeVolumeHistory.utcDay(Self.jobStart.addingTimeInterval($0.0 * Self.day)), $0.1)
      }
      return MarketTypeDailyPrices(
        typeID: typeID, regionID: 10_000_002,
        averagesByDay: Dictionary(uniqueKeysWithValues: points),
        volumesByDay: Dictionary(uniqueKeysWithValues: points.map { ($0.0, Int64(1)) }))
    }
    let prices = MarketDailyPriceSnapshot(
      regionID: 10_000_002,
      pricesByType: [
        // A price after the start day stays outside.
        20_000: series(20_000, [(-1, 100), (1, 999)]),
        20_001: series(20_001, [(0, 50)]),
      ])
    let valuation = try #require(
      ProductionJobValuator.inventionValuation(
        record: invention, materialsPerAttempt: [20_000: 2, 20_001: 3], prices: prices,
        valuedAt: Self.now))
    // (2 × 100 + 3 × 50) × 4 attempts.
    #expect(valuation.materialValue == 1_400)
    #expect(valuation.productUnitPrice == nil && valuation.ownMaterialValue == nil)
    #expect(valuation.materialEfficiencySource == .invention)
    #expect(valuation.ruleVersion == ProductionJobValuator.ruleVersion)
    // A series that is not loaded yet: valued again later.
    #expect(
      ProductionJobValuator.inventionValuation(
        record: invention, materialsPerAttempt: [20_000: 2, 20_002: 1], prices: prices,
        valuedAt: Self.now) == nil)
    // A loaded series without a trade in the window: the value stays unknown.
    let empty = MarketDailyPriceSnapshot(
      regionID: 10_000_002, pricesByType: [20_000: series(20_000, [(5, 100)])])
    let unknown = try #require(
      ProductionJobValuator.inventionValuation(
        record: invention, materialsPerAttempt: [20_000: 2], prices: empty, valuedAt: Self.now))
    #expect(unknown.materialValue == nil && unknown.materialsWithoutPrice == 1)
    // The row of a delivered invention uses this value as material.
    let rows = ProductionJobOverview.rows(
      ProductionJobOverviewInput(
        records: [invention], outputTable: Self.outputTable, valuations: [7: valuation],
        startDate: ProductionJobOverview.defaultStartDate, now: Self.now))
    #expect(rows.first?.materialCost == .known(1_400))
  }

  private static func record(
    id: Int64,
    characterID: Int64 = 1,
    characterName: String = "Alpha",
    activityID: Int = 1,
    blueprintTypeID: Int64 = 1_000,
    productTypeID: Int64? = 2_000,
    runs: Int64 = 1,
    successfulRuns: Int64? = nil,
    status: String = "delivered",
    start: Date? = nil,
    endDate: Date? = nil,
    completedDate: Date? = nil,
    blueprintID: Int64? = nil,
    cost: Double? = nil
  ) -> IndustryJobHistoryRecord {
    let startDate = start ?? jobStart
    let end = endDate ?? startDate.addingTimeInterval(day)
    return IndustryJobHistoryRecord(
      jobID: id,
      characterID: characterID,
      characterName: characterName,
      activityID: activityID,
      blueprintTypeID: blueprintTypeID,
      productTypeID: productTypeID,
      runs: runs,
      successfulRuns: successfulRuns,
      status: status,
      startDate: startDate,
      endDate: end,
      completedDate: completedDate ?? (status == "delivered" ? end : nil),
      firstSeenAt: startDate,
      lastSeenAt: end,
      blueprintID: blueprintID,
      cost: cost)
  }
}
