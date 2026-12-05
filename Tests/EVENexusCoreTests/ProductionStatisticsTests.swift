import Foundation
import Testing

@testable import EVENexusCore

@Suite("Production statistics")
struct ProductionStatisticsTests {
  /// 2026-11-01 00:00 UTC.
  private static let now = Date(timeIntervalSince1970: 1_793_491_200)
  private static let day: TimeInterval = 24 * 60 * 60

  private static let outputTable = ProductionStatisticsOutputTable(
    manufacturing: [1_000: [2_000: 100], 1_001: [2_001: 1]],
    reaction: [3_000: [4_000: 200]]
  )

  @Test
  func onlyDeliveredJobsCount() {
    let records = ["active", "paused", "ready", "cancelled", "reverted", "delivered"]
      .enumerated()
      .map { index, status in Self.record(id: Int64(index), runs: 2, status: status) }
    let result = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [2_000: "Ammo"])
    #expect(result.countedJobCount == 1)
    #expect(result.rows.count == 1)
    #expect(result.rows.first?.runs == 2)
    #expect(result.rows.first?.items == .count(200))
  }

  @Test
  func manufacturingAndReactionsCountRunsTimesTheSDEOutputPerRun() {
    let records = [
      Self.record(id: 1, runs: 3),
      Self.record(id: 2, runs: 4),
      Self.record(
        id: 3, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 5),
      // Activity 11 is the accepted alternate reaction identifier.
      Self.record(
        id: 4, activityID: 11, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 1),
    ]
    let rows = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:]
    ).rows
    let manufacturing = rows.first { $0.category == .manufacturing }
    let reaction = rows.first { $0.category == .reaction }
    #expect(manufacturing?.runs == 7)
    #expect(manufacturing?.items == .count(700))
    #expect(manufacturing?.jobCount == 2)
    #expect(reaction?.runs == 6)
    #expect(reaction?.items == .count(1_200))
    #expect(reaction?.jobCount == 2)
  }

  @Test
  func missingSDEOutputMakesTheWholeRowUnknownNeverZero() {
    let records = [
      Self.record(id: 1, runs: 3),
      Self.record(id: 2, runs: 4),
    ]
    let rows = ProductionStatistics.result(
      records: records, outputTable: .empty, names: [:]
    ).rows
    #expect(rows.count == 1)
    #expect(rows.first?.runs == 7)
    #expect(rows.first?.items == .unknown)
    #expect(rows.first?.value(.items) == nil)
  }

  @Test
  func inventionCopyingAndResearchFollowTheOwnerRules() {
    let records = [
      // Invention: runs are attempts, items the invented copies.
      Self.record(
        id: 1, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000, runs: 10,
        successfulRuns: 4),
      Self.record(
        id: 2, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000, runs: 10,
        successfulRuns: 6),
      // Copying: runs and items are the copies.
      Self.record(
        id: 3, activityID: 5, blueprintTypeID: 5_000, productTypeID: 5_000, runs: 8),
      // Research has no product; the row is the researched blueprint.
      Self.record(
        id: 4, activityID: 4, blueprintTypeID: 5_000, productTypeID: 7_777, runs: 3),
      Self.record(
        id: 5, activityID: 3, blueprintTypeID: 5_000, productTypeID: nil, runs: 2),
    ]
    let rows = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:]
    ).rows
    let invention = rows.first { $0.category == .invention }
    #expect(invention?.typeID == 6_000)
    #expect(invention?.runs == 20)
    #expect(invention?.items == .count(10))
    let copying = rows.first { $0.category == .copying }
    #expect(copying?.runs == 8)
    #expect(copying?.items == .count(8))
    let material = rows.first { $0.category == .materialResearch }
    #expect(material?.typeID == 5_000)
    #expect(material?.runs == 3)
    #expect(material?.items == .notApplicable)
    let time = rows.first { $0.category == .timeResearch }
    #expect(time?.typeID == 5_000)
    #expect(time?.items == .notApplicable)
  }

  @Test
  func inventionWithoutSuccessfulRunsIsUnknown() {
    let rows = ProductionStatistics.result(
      records: [
        Self.record(
          id: 1, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000, runs: 10)
      ],
      outputTable: Self.outputTable,
      names: [:]
    ).rows
    #expect(rows.first?.items == .unknown)
  }

  @Test
  func unknownActivitiesAreCountedAndLeftOut() {
    let result = ProductionStatistics.result(
      records: [Self.record(id: 1, activityID: 7), Self.record(id: 2)],
      outputTable: Self.outputTable,
      names: [:]
    )
    #expect(result.unknownActivityJobCount == 1)
    #expect(result.countedJobCount == 1)
    #expect(result.rows.count == 1)
  }

  @Test
  func characterAndPeriodFiltersUseTheCompletionDate() {
    let records = [
      Self.record(id: 1, characterID: 9, completedDaysAgo: 10),
      Self.record(id: 2, characterID: 9, completedDaysAgo: 100),
      Self.record(id: 3, characterID: 10, completedDaysAgo: 5),
      // Without a completion date the end date counts.
      Self.record(id: 4, characterID: 10, completedDaysAgo: nil, endDaysAgo: 40),
    ]
    func jobs(_ characterID: Int64?, _ period: ProductionStatisticsPeriod) -> Int {
      ProductionStatistics.result(
        records: records,
        outputTable: Self.outputTable,
        names: [:],
        characterID: characterID,
        since: period.startDate(now: Self.now)
      ).countedJobCount
    }
    #expect(jobs(nil, .allTime) == 4)
    #expect(jobs(nil, .last30Days) == 2)
    #expect(jobs(nil, .last90Days) == 3)
    #expect(jobs(nil, .last365Days) == 4)
    #expect(jobs(9, .allTime) == 2)
    #expect(jobs(9, .last30Days) == 1)
    #expect(jobs(10, .last30Days) == 1)
  }

  @Test
  func lastCompletedIsTheLatestCompletionOfTheRow() {
    let rows = ProductionStatistics.result(
      records: [
        Self.record(id: 1, completedDaysAgo: 10),
        Self.record(id: 2, completedDaysAgo: 3),
        Self.record(id: 3, completedDaysAgo: 20),
      ],
      outputTable: Self.outputTable,
      names: [:]
    ).rows
    #expect(rows.first?.lastCompletedAt == Self.now.addingTimeInterval(-3 * Self.day))
    #expect(rows.first?.jobCount == 3)
  }

  @Test
  func charactersIncludeEveryStoredCharacterWithItsLatestName() {
    let records = [
      Self.record(id: 1, characterID: 10, characterName: "Zed", seenDaysAgo: 5),
      Self.record(id: 2, characterID: 9, characterName: "Old name", seenDaysAgo: 5),
      Self.record(id: 3, characterID: 9, characterName: "Alpha", seenDaysAgo: 1),
    ]
    #expect(
      ProductionStatistics.characters(in: records).map(\.characterName) == ["Alpha", "Zed"]
    )
  }

  @Test
  func startOrderIsCategoryRankThenItemName() {
    let rows = [
      Self.row(.reaction, typeID: 1, name: "Beta"),
      Self.row(.manufacturing, typeID: 2, name: "Zulu"),
      Self.row(.manufacturing, typeID: 3, name: "Alpha"),
      Self.row(.timeResearch, typeID: 4, name: "Gamma"),
      Self.row(.invention, typeID: 5, name: "Alpha"),
      Self.row(.manufacturing, typeID: 6, name: nil),
    ]
    let sorted = rows.sorted(using: ProductionStatistics.defaultSortOrder)
    #expect(sorted.map(\.typeID) == [3, 2, 6, 1, 5, 4])
    // Descending categories keep the items A–Z inside each category.
    let descending = rows.sorted(
      using: ProductionStatisticsComparator(column: .category, order: .reverse))
    #expect(descending.map(\.typeID) == [4, 5, 1, 3, 2, 6])
  }

  @Test
  func missingItemsSortAfterKnownAscendingAndBeforeDescending() {
    let rows = [
      Self.row(.manufacturing, typeID: 1, items: .count(50)),
      Self.row(.materialResearch, typeID: 2, items: .notApplicable),
      Self.row(.manufacturing, typeID: 3, items: .unknown),
      Self.row(.reaction, typeID: 4, items: .count(10)),
    ]
    let ascending = rows.sorted(using: ProductionStatisticsComparator(column: .items))
    #expect(ascending.map(\.typeID) == [4, 1, 3, 2])
    let descending = rows.sorted(
      using: ProductionStatisticsComparator(column: .items, order: .reverse))
    #expect(descending.map(\.typeID) == [3, 2, 1, 4])
  }

  @Test
  func equalValuesUseCategoryRankAndTypeIDAsTieBreaker() {
    let rows = [
      Self.row(.reaction, typeID: 9, runs: 5),
      Self.row(.manufacturing, typeID: 8, runs: 5),
      Self.row(.manufacturing, typeID: 7, runs: 5),
    ]
    for order in [SortOrder.forward, .reverse] {
      let sorted = rows.sorted(using: ProductionStatisticsComparator(column: .runs, order: order))
      #expect(sorted.map(\.typeID) == [7, 8, 9])
    }
  }

  @Test
  func unresolvedNamesSortAfterResolvedNamesAscending() {
    let rows = [
      Self.row(.manufacturing, typeID: 1, name: nil),
      Self.row(.manufacturing, typeID: 2, name: "Bravo"),
      Self.row(.manufacturing, typeID: 3, name: "alpha"),
    ]
    #expect(
      rows.sorted(using: ProductionStatisticsComparator(column: .item)).map(\.typeID)
        == [3, 2, 1])
    #expect(
      rows.sorted(using: ProductionStatisticsComparator(column: .item, order: .reverse))
        .map(\.typeID) == [1, 2, 3])
  }

  @Test
  func outputTableIsBuiltFromSDEDefinitionsOfTheMatchingActivity() {
    let source = SourceIdentity(provider: "test", version: "1", capturedAt: Self.now)
    func definition(
      _ blueprint: Int64, _ product: Int64, _ quantity: Int64,
      _ kind: BlueprintActivityDefinition.Kind
    ) -> BlueprintDefinition {
      BlueprintDefinition(
        blueprintTypeID: blueprint,
        productTypeID: product,
        maxProductionLimit: nil,
        activity: BlueprintActivityDefinition(
          kind: kind,
          durationSeconds: 60,
          materials: [],
          products: [BlueprintProduct(typeID: product, quantity: quantity, probability: nil)]
        ),
        source: source
      )
    }
    let table = ProductionStatisticsOutputTable(
      manufacturingDefinitions: [definition(1, 2, 100, .manufacturing)],
      reactionDefinitions: [definition(3, 4, 200, .reaction), definition(5, 6, 1, .manufacturing)]
    )
    #expect(table.quantityPerRun(category: .manufacturing, blueprintTypeID: 1, productTypeID: 2) == 100)
    #expect(table.quantityPerRun(category: .reaction, blueprintTypeID: 3, productTypeID: 4) == 200)
    #expect(table.quantityPerRun(category: .reaction, blueprintTypeID: 5, productTypeID: 6) == nil)
    #expect(table.quantityPerRun(category: .reaction, blueprintTypeID: 1, productTypeID: 2) == nil)
  }

  @Test
  func mainHubBuyPriceComesFirstAndTheESIAverageIsTheFallback() {
    let prices = ProductionStatisticsPriceTable(
      mainHubBuy: [1: 200, 2: 0, 3: .nan],
      esiAverage: [1: 999, 2: 150, 3: 80, 4: -5]
    )
    #expect(prices.unitPrice(typeID: 1) == .init(value: 200, source: .mainHubBuy))
    #expect(prices.unitPrice(typeID: 2) == .init(value: 150, source: .esiAverage))
    #expect(prices.unitPrice(typeID: 3) == .init(value: 80, source: .esiAverage))
    #expect(prices.unitPrice(typeID: 4) == nil)
    #expect(prices.unitPrice(typeID: 5) == nil)
  }

  @Test
  func onlyManufacturingAndReactionsGetAValue() {
    let records = [
      Self.record(id: 1, runs: 3),
      Self.record(
        id: 2, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 2),
      Self.record(
        id: 3, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000, runs: 10,
        successfulRuns: 4),
      Self.record(
        id: 4, activityID: 5, blueprintTypeID: 5_000, productTypeID: 5_000, runs: 8),
      Self.record(
        id: 5, activityID: 4, blueprintTypeID: 5_000, productTypeID: 5_000, runs: 3),
    ]
    let prices = ProductionStatisticsPriceTable(
      mainHubBuy: [2_000: 200, 6_000: 1_000_000, 5_000: 1_000_000],
      esiAverage: [4_000: 50]
    )
    let result = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:], prices: prices)
    func value(_ category: ProductionStatisticsCategory) -> ProductionStatisticsValue? {
      result.rows.first { $0.category == category }?.value
    }
    // 3 runs × 100 per run × 200 ISK.
    #expect(value(.manufacturing) == .estimated(60_000, source: .mainHubBuy))
    // 2 runs × 200 per run × 50 ISK (ESI fallback).
    #expect(value(.reaction) == .estimated(20_000, source: .esiAverage))
    #expect(value(.invention) == .notApplicable)
    #expect(value(.copying) == .notApplicable)
    #expect(value(.materialResearch) == .notApplicable)
    #expect(result.totalValue == 80_000)
    #expect(result.rowsWithoutValue == 0)
    #expect(result.rowsWithFallbackPrice == 1)
  }

  @Test
  func missingPricesOrUnknownItemsLeaveTheValueUnknownAndOutOfTheTotal() {
    let records = [
      Self.record(id: 1, runs: 3),
      // No SDE output per run for this blueprint: items and value unknown.
      Self.record(id: 2, blueprintTypeID: 1_999, productTypeID: 2_999, runs: 1),
      // Known items, but no price anywhere.
      Self.record(id: 3, blueprintTypeID: 1_001, productTypeID: 2_001, runs: 5),
    ]
    let result = ProductionStatistics.result(
      records: records,
      outputTable: Self.outputTable,
      names: [:],
      prices: ProductionStatisticsPriceTable(mainHubBuy: [2_000: 10, 2_999: 10], esiAverage: [:])
    )
    let byType = Dictionary(uniqueKeysWithValues: result.rows.map { ($0.typeID, $0.value) })
    #expect(byType[2_000] == .estimated(3_000, source: .mainHubBuy))
    #expect(byType[2_999] == .unknown)
    #expect(byType[2_001] == .unknown)
    #expect(result.totalValue == 3_000)
    #expect(result.rowsWithoutValue == 2)
  }

  @Test
  func categoryFilterKeepsOnlyTheChosenCategories() {
    let records = [
      Self.record(id: 1, runs: 3),
      Self.record(
        id: 2, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 2),
      Self.record(
        id: 3, activityID: 5, blueprintTypeID: 5_000, productTypeID: 5_000, runs: 8),
      Self.record(id: 4, activityID: 7),
    ]
    let chosen = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:],
      categories: [.manufacturing, .reaction])
    #expect(Set(chosen.rows.map(\.category)) == [.manufacturing, .reaction])
    #expect(chosen.countedJobCount == 2)
    // Unknown activities belong to no category; they are only reported while
    // every category is shown.
    #expect(chosen.unknownActivityJobCount == 0)
    let all = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:],
      categories: Set(ProductionStatisticsCategory.allCases))
    #expect(all.rows.count == 3)
    #expect(all.unknownActivityJobCount == 1)
    let none = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:], categories: [])
    #expect(none.rows.isEmpty)
    #expect(none.countedJobCount == 0)
  }

  @Test
  func valueSortsTypedWithMissingValuesLastAscendingAndFirstDescending() {
    let rows = [
      Self.row(.manufacturing, typeID: 1, value: .estimated(5_000_000_000, source: .mainHubBuy)),
      Self.row(.copying, typeID: 2, value: .notApplicable),
      Self.row(.manufacturing, typeID: 3, value: .unknown),
      Self.row(.reaction, typeID: 4, value: .estimated(60_000_000, source: .esiAverage)),
    ]
    #expect(
      rows.sorted(using: ProductionStatisticsComparator(column: .value)).map(\.typeID)
        == [4, 1, 3, 2])
    #expect(
      rows.sorted(using: ProductionStatisticsComparator(column: .value, order: .reverse))
        .map(\.typeID) == [3, 2, 1, 4])
  }

  @Test
  func jobCostDecodesFromESIAndOldSnapshotsWithoutIt() throws {
    let json = """
      [{"activity_id":1,"blueprint_id":5,"blueprint_type_id":1000,"end_date":"2026-11-01T00:00:00Z",
        "facility_id":1,"job_id":7,"runs":2,"status":"delivered","cost":1234.5},
       {"activity_id":1,"blueprint_id":6,"blueprint_type_id":1000,"end_date":"2026-11-01T00:00:00Z",
        "facility_id":1,"job_id":8,"runs":2,"status":"delivered"}]
      """
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let jobs = try decoder.decode([ESIIndustryJobDTO].self, from: Data(json.utf8))
    #expect(jobs.map(\.cost) == [1_234.5, nil])
    #expect(jobs[0].withFacilityName("Station").cost == 1_234.5)
  }

  @Test
  func pricesAreTheVolumeWeightedAverageOfThirtyDays() {
    let prices = MarketTypeDailyPrices.make(
      typeID: 34,
      regionID: 10_000_002,
      rows: [
        Self.historyRow("2026-09-30", 999, volume: 100),
        Self.historyRow("2026-10-01", 4, volume: 300),
        Self.historyRow("2026-10-20", 8, volume: 100),
        // A single traded unit barely moves the average.
        Self.historyRow("2026-10-28", 1_000, volume: 1),
        Self.historyRow("2026-10-29", -1, volume: 10),
        Self.historyRow("2026-10-27", 7, volume: 0),
        Self.historyRow("not a day", 9, volume: 10),
      ]
    )
    #expect(prices.averagesByDay.count == 4)
    // 30 days up to and including 30.10. are 01.10. to 30.10.; 30.09. is the
    // 31st day and stays outside.
    // Price × volume per day, summed in steps: one long literal expression
    // exceeds the type-check time limit of Swift 6.1 on the CI runner.
    let weightedTerms: [Double] = [4 * 300, 8 * 100, 1_000 * 1]
    let weighted = weightedTerms.reduce(0, +)
    let lateEnd = Self.day("2026-10-30").addingTimeInterval(3_600)
    #expect(prices.volumeWeightedAverage(endingOn: lateEnd) == weighted / 401)
    // Up to 19.10.: 20.09. to 19.10., later days stay outside.
    let earlyWeighted: Double = 999 * 100 + 4 * 300
    let early = prices.volumeWeightedAverage(endingOn: Self.day("2026-10-19"))
    #expect(early == earlyWeighted / 400)
    #expect(prices.volumeWeightedAverage(endingOn: Self.day("2026-09-29")) == nil)
    #expect(prices.volumeWeightedAverage(endingOn: Self.day("2026-11-30")) == nil)
  }

  @Test
  func valuationUsesMEAndThePricesOfTheStartAndCompletionDays() throws {
    let table = Self.recipeTable
    let record = Self.record(
      id: 1, runs: 10, completedDaysAgo: 1, startDaysAgo: 3, cost: 500)
    let snapshot = MarketDailyPriceSnapshot(
      regionID: 10_000_002,
      pricesByType: [
        // Product up to the completion day (1 day ago): (40 × 3 + 20 × 1) ÷ 4;
        // the price of today lies after it.
        2_000: Self.series(2_000, [(1, 40, 3), (3, 20, 1), (0, 999, 50)]),
        // Materials up to the start day (3 days ago); later days and days
        // more than 30 days before stay outside.
        34: Self.series(34, [(3, 5, 10), (1, 999, 10)]),
        35: Self.series(35, [(5, 20, 2), (40, 77, 500)]),
      ]
    )
    #expect(
      ProductionJobValuator.priceTypeIDs(for: record, outputTable: table) == [2_000, 34, 35])
    let valuation = try #require(
      ProductionJobValuator.valuation(
        record: record, outputTable: table, materialEfficiency: 10,
        materialEfficiencySource: .blueprint, prices: snapshot, valuedAt: Self.now))
    #expect(valuation.productUnitPrice == 35)
    #expect(valuation.productPriceDay == MarketTypeVolumeHistory.utcDay(Self.now.addingTimeInterval(-Self.day)))
    #expect(valuation.ruleVersion == ProductionJobValuator.ruleVersion)
    // 34: 100 × 10 runs × 0.9 = 900 × 5 ISK; 35: 3 × 10 × 0.9 = 27 × 20 ISK.
    let expectedMaterialValue: Double = 900 * 5 + 27 * 20
    #expect(valuation.materialValue == expectedMaterialValue)
    #expect(valuation.materialsWithoutPrice == 0)
    #expect(valuation.materialEfficiency == 10)
    #expect(valuation.materialEfficiencySource == .blueprint)
  }

  @Test
  func reactionsUseNoMEAndMissingTradesStayUnknown() throws {
    let record = Self.record(
      id: 1, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 2,
      completedDaysAgo: 1, startDaysAgo: 2)
    let snapshot = MarketDailyPriceSnapshot(
      regionID: 10_000_002,
      pricesByType: [
        4_000: Self.series(4_000, []),
        36: Self.series(36, [(2, 10, 1)]),
        37: Self.series(37, [(40, 10, 1)]),
      ]
    )
    let valuation = try #require(
      ProductionJobValuator.valuation(
        record: record, outputTable: Self.recipeTable, materialEfficiency: 10,
        materialEfficiencySource: .preset, prices: snapshot, valuedAt: Self.now))
    #expect(valuation.materialEfficiency == 0)
    #expect(valuation.materialEfficiencySource == .reaction)
    #expect(valuation.productUnitPrice == nil)
    #expect(valuation.materialValue == nil)
    #expect(valuation.materialsWithoutPrice == 1)
  }

  @Test
  func valuationWaitsForMissingSeriesAndUnknownRecipes() {
    let record = Self.record(id: 1, runs: 10)
    let partial = MarketDailyPriceSnapshot(
      regionID: 1,
      pricesByType: [2_000: Self.series(2_000, [(1, 1, 1)]), 34: Self.series(34, [(1, 1, 1)])],
      unavailableTypeIDs: [35]
    )
    #expect(
      ProductionJobValuator.valuation(
        record: record, outputTable: Self.recipeTable, materialEfficiency: 0,
        materialEfficiencySource: .preset, prices: partial, valuedAt: Self.now) == nil)
    let unknownBlueprint = Self.record(id: 2, blueprintTypeID: 1_999, productTypeID: 2_999)
    #expect(
      ProductionJobValuator.priceTypeIDs(for: unknownBlueprint, outputTable: Self.recipeTable)
        .isEmpty)
    let copying = Self.record(id: 3, activityID: 5, blueprintTypeID: 1_000, productTypeID: 1_000)
    #expect(ProductionJobValuator.priceTypeIDs(for: copying, outputTable: Self.recipeTable).isEmpty)
  }

  @Test
  func rowsSumJobCostsMaterialValuesAndGrossProfits() {
    let records = [
      Self.record(id: 1, runs: 2, cost: 100),
      Self.record(id: 2, runs: 3, cost: 50),
      Self.record(
        id: 3, activityID: 5, blueprintTypeID: 5_000, productTypeID: 5_000, runs: 8, cost: 7),
    ]
    let valuations: [Int64: IndustryJobValuation] = [
      1: Self.frozen(1, productUnitPrice: 10, materialValue: 600),
      2: Self.frozen(2, productUnitPrice: 12, materialValue: 900),
    ]
    let result = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:], valuations: valuations,
      blueprintCopyCosts: [1: Self.original(1), 2: Self.original(2)])
    let manufacturing = try! #require(result.rows.first { $0.category == .manufacturing })
    #expect(manufacturing.jobCost == .known(150))
    #expect(manufacturing.blueprintCopyCost == .known(0))
    #expect(manufacturing.materialValue == .known(1_500))
    // Job 1: 200 items × 10 − 600 − 100 = 1.300; job 2: 300 × 12 − 900 − 50 = 2.650.
    #expect(manufacturing.grossProfit == .known(3_950))
    let copying = try! #require(result.rows.first { $0.category == .copying })
    #expect(copying.jobCost == .known(7))
    #expect(copying.materialValue == .notApplicable)
    #expect(copying.grossProfit == .notApplicable)
    #expect(result.totalGrossProfit == 3_950)
    #expect(result.rowsWithoutGrossProfit == 0)
    #expect(result.jobsWithoutValuation == 0)
  }

  @Test
  func aMissingValuationOrJobCostMakesTheRowUnknown() {
    let records = [
      Self.record(id: 1, runs: 2, cost: 100),
      Self.record(id: 2, runs: 3, cost: nil),
      Self.record(
        id: 3, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 1, cost: 5),
    ]
    let result = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:],
      valuations: [1: Self.frozen(1, productUnitPrice: 10, materialValue: 600)])
    let manufacturing = try! #require(result.rows.first { $0.category == .manufacturing })
    #expect(manufacturing.jobCost == .unknown)
    #expect(manufacturing.materialValue == .unknown)
    #expect(manufacturing.grossProfit == .unknown)
    let reaction = try! #require(result.rows.first { $0.category == .reaction })
    #expect(reaction.jobCost == .known(5))
    #expect(reaction.grossProfit == .unknown)
    #expect(result.rowsWithoutGrossProfit == 2)
    #expect(result.jobsWithoutValuation == 2)
    #expect(
      ProductionStatistics.recordsNeedingValuation(
        records, valuations: [1: Self.frozen(1, productUnitPrice: 10, materialValue: 600)]
      ).map(\.jobID) == [2, 3])
  }

  @Test
  func grossProfitSortsTypedWithNegativeValues() {
    let rows = [
      Self.row(.manufacturing, typeID: 1, grossProfit: .known(5_000)),
      Self.row(.manufacturing, typeID: 2, grossProfit: .known(-200)),
      Self.row(.reaction, typeID: 3, grossProfit: .unknown),
      Self.row(.copying, typeID: 4, grossProfit: .notApplicable),
    ]
    #expect(
      rows.sorted(using: ProductionStatisticsComparator(column: .grossProfit)).map(\.typeID)
        == [2, 1, 3, 4])
    #expect(
      rows.sorted(using: ProductionStatisticsComparator(column: .grossProfit, order: .reverse))
        .map(\.typeID) == [3, 4, 1, 2])
  }

  @Test
  func copyRunPriceIsTheMedianOfAttributableSingleCopyOffers() {
    let offers = [
      Self.offer(1, price: 1_000_000, runs: 10),
      Self.offer(2, price: 3_000_000, runs: 10),
      // An original (runs −1), a bundle, a request and an offer without a
      // price are no copy price.
      Self.offer(3, price: 50_000_000, runs: -1, isCopy: false),
      Self.offer(4, price: 100, runs: 10, offeredLines: 2),
      Self.offer(5, price: 100, runs: 10, requestedLines: 1),
      Self.offer(6, price: nil, runs: 10),
    ]
    // Even count: the mean of the two middle prices per run.
    let median = ProductionBlueprintCopyCostValuator.medianPricePerRun(offers)
    #expect(median?.price == 200_000)
    #expect(median?.count == 2)
    #expect(ProductionBlueprintCopyCostValuator.medianPricePerRun([]) == nil)
    // Odd count: the middle price per run.
    let odd = ProductionBlueprintCopyCostValuator.medianPricePerRun(
      offers + [Self.offer(7, price: 5_000_000, runs: 2)])
    #expect(odd?.price == 300_000)
    #expect(odd?.count == 3)
  }

  @Test
  func oneAbsurdCopyOfferNoLongerSetsTheCopyCost() {
    // Owner report 05.12.2026: 33 Gila copies for 30–45 million ISK and one
    // for 36 billion; the mean was 1.1 billion ISK per run.
    var offers: [PublicContractSearchResult] = []
    for index in 0..<33 {
      let contractID = Int64(index + 1)
      let price = 30_000_000 + index * 450_000
      offers.append(Self.offer(contractID, price: Double(price), runs: 1))
    }
    offers.append(Self.offer(99, price: 36_000_000_000, runs: 1))
    let median = ProductionBlueprintCopyCostValuator.medianPricePerRun(offers)
    #expect(median?.count == 34)
    #expect(median.map { $0.price > 30_000_000 && $0.price < 45_000_000 } == true)
    let cost = ProductionBlueprintCopyCostValuator.cost(
      record: Self.record(id: 7, runs: 1), blueprintKind: .copy, offers: offers,
      valuedAt: Self.now)
    #expect(cost.cost < 45_000_000)
    #expect(cost.ruleVersion == 3)
  }

  @Test
  func aContractCountsOnceInTheCopyMedian() {
    // The same contract may come twice from the index; it counts once.
    let offers = [
      Self.offer(1, price: 1_000_000, runs: 1),
      Self.offer(1, price: 1_000_000, runs: 1),
      Self.offer(1, price: 1_000_000, runs: 1),
      Self.offer(2, price: 9_000_000, runs: 1),
    ]
    let median = ProductionBlueprintCopyCostValuator.medianPricePerRun(offers)
    #expect(median?.count == 2)
    #expect(median?.price == 5_000_000)
  }

  @Test
  func originalsAndInventionCostsCarryOverToTheMedianRule() {
    func cost(
      _ kind: IndustryJobBlueprintCopyCost.Kind,
      _ source: IndustryJobBlueprintCopyCost.Source,
      ruleVersion: Int
    ) -> IndustryJobBlueprintCopyCost {
      IndustryJobBlueprintCopyCost(
        jobID: 7, valuedAt: Self.now.addingTimeInterval(-3 * Self.day), kind: kind,
        averagePricePerRun: kind == .original ? nil : 30, offerCount: 0,
        cost: kind == .original ? 0 : 120, source: source, ruleVersion: ruleVersion)
    }
    for old in [cost(.original, .original, ruleVersion: 2), cost(.copy, .invention, ruleVersion: 2)] {
      let carried = ProductionBlueprintCopyCostValuator.carriedOver(old)
      #expect(carried?.ruleVersion == ProductionBlueprintCopyCostValuator.ruleVersion)
      #expect(carried?.kind == old.kind)
      #expect(carried?.source == old.source)
      #expect(carried?.cost == old.cost)
      #expect(carried?.averagePricePerRun == old.averagePricePerRun)
      #expect(carried?.valuedAt == old.valuedAt)
    }
    // Contract prices follow the median; older or current rules are not
    // carried over.
    #expect(ProductionBlueprintCopyCostValuator.carriedOver(
      cost(.copy, .contracts, ruleVersion: 2)) == nil)
    #expect(ProductionBlueprintCopyCostValuator.carriedOver(
      cost(.original, .original, ruleVersion: 1)) == nil)
    #expect(ProductionBlueprintCopyCostValuator.carriedOver(
      cost(.copy, .invention, ruleVersion: 3)) == nil)
  }

  @Test
  func aUsedUpCopyKeepsTheMaterialEfficiencyOfItsEarlierValuation() {
    let record = Self.record(id: 7)
    let blueprintID = record.blueprintID ?? 0
    func previous(_ source: IndustryJobMaterialEfficiencySource, jobID: Int64 = 7)
      -> IndustryJobValuation
    {
      IndustryJobValuation(
        jobID: jobID, regionID: 10_000_002, valuedAt: Self.now, productUnitPrice: 1,
        productPriceDay: Self.now, materialValue: 1, materialsWithoutPrice: 0,
        materialEfficiency: 4, materialEfficiencySource: source, ruleVersion: 4)
    }
    // The snapshot comes first.
    #expect(
      ProductionJobValuator.blueprintMaterialEfficiency(
        of: record, snapshots: [blueprintID: 7], previous: previous(.blueprint)) == 7)
    // Without the item: the ME the earlier valuation took from it.
    #expect(
      ProductionJobValuator.blueprintMaterialEfficiency(
        of: record, snapshots: [:], previous: previous(.blueprint)) == 4)
    // A preset or another job's valuation is no known ME.
    #expect(
      ProductionJobValuator.blueprintMaterialEfficiency(
        of: record, snapshots: [:], previous: previous(.preset)) == nil)
    #expect(
      ProductionJobValuator.blueprintMaterialEfficiency(
        of: record, snapshots: [:], previous: previous(.blueprint, jobID: 8)) == nil)
    #expect(
      ProductionJobValuator.blueprintMaterialEfficiency(
        of: record, snapshots: [:], previous: nil) == nil)
  }

  @Test
  func copyCostFollowsTheBlueprintKind() {
    let record = Self.record(id: 7, runs: 4)
    let offers = [Self.offer(1, price: 500_000, runs: 10)]
    func cost(_ kind: BlueprintCopyKind?, _ offers: [PublicContractSearchResult])
      -> IndustryJobBlueprintCopyCost
    {
      ProductionBlueprintCopyCostValuator.cost(
        record: record, blueprintKind: kind, offers: offers, valuedAt: Self.now)
    }
    #expect(cost(.original, offers).kind == .original)
    #expect(cost(.original, offers).cost == 0)
    #expect(cost(.original, offers).lacksOffers == false)
    // 50.000 ISK per run × 4 runs, for a copy, an unclear kind or a blueprint
    // no longer in the snapshots (used-up copy).
    for kind in [BlueprintCopyKind.copy, .unknown, nil] {
      let value = cost(kind, offers)
      #expect(value.kind == .copy)
      #expect(value.cost == 200_000)
      #expect(value.averagePricePerRun == 50_000)
      #expect(value.offerCount == 1)
    }
    let missing = cost(.copy, [])
    #expect(missing.cost == 0)
    #expect(missing.lacksOffers)
  }

  @Test
  func blueprintCopyCostsEnterManufacturingGrossProfitOnly() {
    let records = [
      Self.record(id: 1, runs: 2, cost: 100),
      Self.record(id: 2, runs: 3, cost: 50),
      Self.record(
        id: 3, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 1, cost: 5),
    ]
    let valuations: [Int64: IndustryJobValuation] = [
      1: Self.frozen(1, productUnitPrice: 10, materialValue: 600),
      2: Self.frozen(2, productUnitPrice: 12, materialValue: 900),
      3: Self.frozen(3, productUnitPrice: 1, materialValue: 50),
    ]
    let costs: [Int64: IndustryJobBlueprintCopyCost] = [
      1: IndustryJobBlueprintCopyCost(
        jobID: 1, valuedAt: Self.now, kind: .copy, averagePricePerRun: 150,
        offerCount: 2, cost: 300),
      2: IndustryJobBlueprintCopyCost(
        jobID: 2, valuedAt: Self.now, kind: .copy, averagePricePerRun: nil,
        offerCount: 0, cost: 0),
    ]
    let result = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:],
      valuations: valuations, blueprintCopyCosts: costs)
    let manufacturing = try! #require(result.rows.first { $0.category == .manufacturing })
    #expect(manufacturing.blueprintCopyCost == .known(300))
    #expect(manufacturing.jobsWithoutBlueprintCopyOffers == 1)
    // 200 × 10 − 600 − 100 − 300 = 1.000; 300 × 12 − 900 − 50 − 0 = 2.650.
    #expect(manufacturing.grossProfit == .known(3_650))
    let reaction = try! #require(result.rows.first { $0.category == .reaction })
    #expect(reaction.blueprintCopyCost == .notApplicable)
    // 200 × 1 − 50 − 5, no blueprint copy for reactions.
    #expect(reaction.grossProfit == .known(145))
    #expect(result.jobsWithoutBlueprintCopyOffers == 1)
    #expect(result.jobsWithoutBlueprintCopyCost == 0)
  }

  @Test
  func manufacturingWaitsForItsBlueprintCopyCost() {
    let records = [
      Self.record(id: 1, runs: 2, cost: 100),
      Self.record(
        id: 2, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 1, cost: 5),
      Self.record(id: 3, runs: 2, status: "active"),
    ]
    let result = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:],
      valuations: [1: Self.frozen(1, productUnitPrice: 10, materialValue: 600)])
    let manufacturing = try! #require(result.rows.first { $0.category == .manufacturing })
    #expect(manufacturing.blueprintCopyCost == .unknown)
    #expect(manufacturing.grossProfit == .unknown)
    #expect(result.jobsWithoutBlueprintCopyCost == 1)
    #expect(
      ProductionStatistics.recordsNeedingBlueprintCopyCost(records, costs: [:]).map(\.jobID)
        == [1])
  }

  @Test
  func valuationsOfTheOlderDailyPriceRuleAreValuedAgain() {
    let records = [Self.record(id: 1, runs: 2, cost: 100), Self.record(id: 2, runs: 2, cost: 100)]
    let valuations: [Int64: IndustryJobValuation] = [
      1: Self.frozen(1, productUnitPrice: 10, materialValue: 600, ruleVersion: 1),
      2: Self.frozen(2, productUnitPrice: 10, materialValue: 600),
    ]
    #expect(
      ProductionStatistics.recordsNeedingValuation(records, valuations: valuations)
        .map(\.jobID) == [1])
    let result = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:], valuations: valuations,
      blueprintCopyCosts: [1: Self.original(1), 2: Self.original(2)])
    // The old valuation is not mixed in; the row waits for the new one.
    #expect(result.rows.first?.materialValue == .unknown)
    #expect(result.jobsWithoutValuation == 1)
  }

  @Test
  func ownProductionCostsReplaceMarketPricesOfSelfProducedMaterials() throws {
    let record = Self.record(
      id: 1, runs: 10, completedDaysAgo: 1, startDaysAgo: 3, cost: 500)
    let snapshot = MarketDailyPriceSnapshot(
      regionID: 10_000_002,
      pricesByType: [
        2_000: Self.series(2_000, [(1, 40, 1)]),
        34: Self.series(34, [(3, 5, 1)]),
        35: Self.series(35, [(3, 20, 1)]),
      ]
    )
    let valuation = try #require(
      ProductionJobValuator.valuation(
        record: record, outputTable: Self.recipeTable, materialEfficiency: 10,
        materialEfficiencySource: .blueprint, prices: snapshot,
        ownUnitCosts: [35: 2], valuedAt: Self.now))
    // Market: 900 × 5 + 27 × 20; own costs: 900 × 5 + 27 × 2.
    let market: Double = 900 * 5 + 27 * 20
    let own: Double = 900 * 5 + 27 * 2
    #expect(valuation.materialValue == market)
    #expect(valuation.ownMaterialValue == own)
    #expect(valuation.ownCostMaterialCount == 1)
    // An own cost also covers a material without any market price.
    let noPrice = MarketDailyPriceSnapshot(
      regionID: 10_000_002,
      pricesByType: [2_000: Self.series(2_000, []), 34: Self.series(34, []), 35: Self.series(35, [])])
    let partial = try #require(
      ProductionJobValuator.valuation(
        record: record, outputTable: Self.recipeTable, materialEfficiency: 10,
        materialEfficiencySource: .blueprint, prices: noPrice,
        ownUnitCosts: [34: 1, 35: 2], valuedAt: Self.now))
    #expect(partial.materialValue == nil)
    let ownOnly: Double = 900 * 1 + 27 * 2
    #expect(partial.ownMaterialValue == ownOnly)
  }

  @Test
  func ownUnitCostsAverageAllEarlierOwnJobs() {
    // Job 10 builds 2.000 (blueprint 1000) and starts 3 days ago; material
    // 4.000 comes from own reactions (formula 3000, 200 units per run).
    let consumer = Self.record(id: 10, runs: 1, completedDaysAgo: 1, startDaysAgo: 3)
    let sources = [
      // 1 run = 200 units, own material 1.000 + cost 200 → 6 ISK per unit.
      Self.record(
        id: 1, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 1,
        completedDaysAgo: 5, cost: 200),
      // 3 runs = 600 units, own material 1.400 + cost 400 → 3 ISK per unit.
      Self.record(
        id: 2, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 3,
        completedDaysAgo: 10, cost: 400),
      // After the start: outside. 40 days before it: inside (all earlier
      // own jobs count), 200 units, own material 100 + cost 1.
      Self.record(
        id: 3, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 1,
        completedDaysAgo: 2, cost: 1),
      Self.record(
        id: 4, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 1,
        completedDaysAgo: 40, cost: 1),
      // Without a job cost: final, so it is left out instead of waited for.
      Self.record(
        id: 5, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 1,
        completedDaysAgo: 6, cost: nil),
    ]
    let valuations: [Int64: IndustryJobValuation] = [
      1: Self.frozen(1, productUnitPrice: 1, materialValue: 9, ownMaterialValue: 1_000),
      2: Self.frozen(2, productUnitPrice: 1, materialValue: 9, ownMaterialValue: 1_400),
      4: Self.frozen(4, productUnitPrice: 1, materialValue: 9, ownMaterialValue: 100),
      5: Self.frozen(5, productUnitPrice: 1, materialValue: 9, ownMaterialValue: 1),
    ]
    let resolution = ProductionOwnCostResolver.resolve(
      for: consumer,
      materialTypeIDs: [4_000, 34],
      sourcesByProduct: ProductionOwnCostResolver.sourcesByProduct(sources + [consumer]),
      valuations: valuations,
      blueprintCopyCosts: [:],
      outputTable: Self.recipeTable
    )
    // (1.200 + 1.800 + 101) ÷ (200 + 600 + 200) units.
    #expect(resolution == .ready([4_000: 3.101]))
  }

  @Test
  func ownUnitCostsWaitForUnvaluedSourcesAndTheirCopyCosts() {
    let consumer = Self.record(
      id: 10, activityID: 9, blueprintTypeID: 3_000, productTypeID: 4_000, runs: 1,
      completedDaysAgo: 1, startDaysAgo: 3)
    // The consumer's material 2.000 comes from own manufacturing job 1.
    let source = Self.record(id: 1, runs: 1, completedDaysAgo: 5, cost: 100)
    let byProduct = ProductionOwnCostResolver.sourcesByProduct([source, consumer])
    func resolve(
      _ valuations: [Int64: IndustryJobValuation],
      _ copies: [Int64: IndustryJobBlueprintCopyCost]
    ) -> ProductionOwnCostResolver.Resolution {
      ProductionOwnCostResolver.resolve(
        for: consumer, materialTypeIDs: [2_000], sourcesByProduct: byProduct,
        valuations: valuations, blueprintCopyCosts: copies, outputTable: Self.recipeTable)
    }
    // No valuation of the current rule yet.
    #expect(resolve([:], [:]) == .waiting)
    #expect(
      resolve([1: Self.frozen(1, productUnitPrice: 1, materialValue: 1, ruleVersion: 2)], [:])
        == .waiting)
    let valued: [Int64: IndustryJobValuation] = [
      1: Self.frozen(1, productUnitPrice: 1, materialValue: 1, ownMaterialValue: 400)
    ]
    // A manufacturing source also needs its blueprint copy cost.
    #expect(resolve(valued, [:]) == .waiting)
    let copy = IndustryJobBlueprintCopyCost(
      jobID: 1, valuedAt: Self.now, kind: .copy, averagePricePerRun: 500, offerCount: 1, cost: 500)
    // (400 + 100 + 500) ÷ 100 units.
    #expect(resolve(valued, [1: copy]) == .ready([2_000: 10]))
  }

  @Test
  func chainGrossProfitUsesTheOwnMaterialValue() {
    let records = [Self.record(id: 1, runs: 2, cost: 100)]
    let result = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:],
      valuations: [1: Self.frozen(1, productUnitPrice: 10, materialValue: 600, ownMaterialValue: 250)],
      blueprintCopyCosts: [1: Self.original(1)])
    let row = try! #require(result.rows.first)
    // 200 × 10 − 600 − 100 and 200 × 10 − 250 − 100.
    #expect(row.grossProfit == .known(1_300))
    #expect(row.ownMaterialValue == .known(250))
    #expect(row.chainGrossProfit == .known(1_650))
    // Only the market gross profit is summed.
    #expect(result.totalGrossProfit == 1_300)
  }

  @Test
  func theStructureMultiplierReducesMaterialQuantities() throws {
    let record = Self.record(id: 1, runs: 10, completedDaysAgo: 1, startDaysAgo: 3)
    let snapshot = MarketDailyPriceSnapshot(
      regionID: 10_000_002,
      pricesByType: [
        2_000: Self.series(2_000, [(1, 40, 1)]),
        34: Self.series(34, [(3, 5, 1)]),
        35: Self.series(35, [(3, 20, 1)]),
      ]
    )
    let valuation = try #require(
      ProductionJobValuator.valuation(
        record: record, outputTable: Self.recipeTable, materialEfficiency: 10,
        materialEfficiencySource: .blueprint, prices: snapshot,
        materialMultiplier: 0.94, materialMultiplierSource: .structure, valuedAt: Self.now))
    // 34: ceil(100 × 10 × 0.9 × 0.94) = 846; 35: ceil(3 × 10 × 0.9 × 0.94) = 26.
    let expected: Double = 846 * 5 + 26 * 20
    #expect(valuation.materialValue == expected)
    #expect(valuation.materialMultiplier == 0.94)
    #expect(valuation.materialMultiplierSource == .structure)
    #expect(valuation.ruleVersion == ProductionJobValuator.ruleVersion)
    // Without a structure: factor 1 and source none.
    let plain = try #require(
      ProductionJobValuator.valuation(
        record: record, outputTable: Self.recipeTable, materialEfficiency: 10,
        materialEfficiencySource: .blueprint, prices: snapshot, valuedAt: Self.now))
    #expect(plain.materialMultiplier == 1)
    #expect(plain.materialMultiplierSource == .none)
  }

  @Test
  func ownSalesSetTheProductPriceOfTheSixtyDaysAfterCompletion() {
    let completed = Self.now.addingTimeInterval(-10 * Self.day)
    let transactions = [
      TradeWalletTransaction(
        characterID: 9, transactionID: 1, date: completed.addingTimeInterval(Self.day),
        typeID: 2_000, quantity: 100, unitPrice: 12, isBuy: false, clientID: 1,
        locationID: nil, journalRefID: nil, isPersonal: true),
      // A purchase is no sale.
      TradeWalletTransaction(
        characterID: 9, transactionID: 2, date: completed.addingTimeInterval(Self.day),
        typeID: 2_000, quantity: 100, unitPrice: 1, isBuy: true, clientID: 1,
        locationID: nil, journalRefID: nil, isPersonal: true),
      // Before the completion: outside.
      TradeWalletTransaction(
        characterID: 9, transactionID: 3, date: completed.addingTimeInterval(-Self.day),
        typeID: 2_000, quantity: 100, unitPrice: 99, isBuy: false, clientID: 1,
        locationID: nil, journalRefID: nil, isPersonal: true),
    ]
    let journal = [
      TradeWalletJournalEntry(
        characterID: 9, journalID: 1, date: completed.addingTimeInterval(2 * Self.day),
        refType: "contract_price", amount: 1_800, contextID: 77, contextIDType: "contract_id",
        tax: nil, description: nil),
      // A contract with two item types names no single price.
      TradeWalletJournalEntry(
        characterID: 9, journalID: 2, date: completed.addingTimeInterval(2 * Self.day),
        refType: "contract_price", amount: 50_000, contextID: 78, contextIDType: "contract_id",
        tax: nil, description: nil),
    ]
    let items = [
      TradeWalletContractItem(
        characterID: 9, contractID: 77, recordID: 1, typeID: 2_000, quantity: 100,
        isIncluded: true),
      // The same line stored for a second character counts once.
      TradeWalletContractItem(
        characterID: 10, contractID: 77, recordID: 1, typeID: 2_000, quantity: 100,
        isIncluded: true),
      TradeWalletContractItem(
        characterID: 9, contractID: 78, recordID: 1, typeID: 2_000, quantity: 1,
        isIncluded: true),
      TradeWalletContractItem(
        characterID: 9, contractID: 78, recordID: 2, typeID: 34, quantity: 1,
        isIncluded: true),
    ]
    let prices = ProductionStatisticsSalePrices.build(
      transactions: transactions, journal: journal, contractItems: items)
    // (100 × 12 + 100 × 18) ÷ 200.
    #expect(prices.averageUnitPrice(typeID: 2_000, completedAt: completed) == 15)
    #expect(
      prices.averageUnitPrice(
        typeID: 2_000, completedAt: completed.addingTimeInterval(-70 * Self.day)) == nil)
    #expect(prices.averageUnitPrice(typeID: 34, completedAt: completed) == nil)

    // The gross profit uses the own sale price instead of the frozen market
    // price; the frozen valuation itself stays.
    let records = [Self.record(id: 1, runs: 2, completedDaysAgo: 10, cost: 100)]
    let result = ProductionStatistics.result(
      records: records, outputTable: Self.outputTable, names: [:],
      valuations: [1: Self.frozen(1, productUnitPrice: 10, materialValue: 600, ownMaterialValue: 250)],
      blueprintCopyCosts: [1: Self.original(1)], salePrices: prices)
    let row = try! #require(result.rows.first)
    // 200 × 15 − 600 − 100 and 200 × 15 − 250 − 100.
    #expect(row.grossProfit == .known(2_300))
    #expect(row.chainGrossProfit == .known(2_650))
    #expect(row.jobsWithOwnSalePrice == 1)
    #expect(result.jobsWithOwnSalePrice == 1)
    #expect(result.jobsWithoutStructureBonus == 1)
  }

  @Test
  func ownInventionCostsReplaceContractPricesOfInventedBlueprints() {
    let records = [
      Self.record(id: 1, activityID: 8, blueprintTypeID: 5_000, productTypeID: 1_000, status: "delivered"),
      Self.record(
        id: 2, characterID: 10, activityID: 8, blueprintTypeID: 5_000, productTypeID: 1_000,
        status: "active", startDaysAgo: 0),
      Self.record(id: 3, activityID: 8, blueprintTypeID: 5_000, productTypeID: 6_000),
    ]
    // The latest invention of a blueprint names its inventor.
    #expect(
      ProductionBlueprintCopyCostValuator.inventedBlueprints(records) == [1_000: 10, 6_000: 9])
    let job = Self.record(id: 7, runs: 4)
    let cost = ProductionBlueprintCopyCostValuator.inventionCost(
      record: job, costPerRun: 30_000, valuedAt: Self.now)
    #expect(cost?.cost == 120_000)
    #expect(cost?.source == .invention)
    #expect(cost?.lacksOffers == false)
    #expect(cost?.ruleVersion == ProductionBlueprintCopyCostValuator.ruleVersion)
    // A contract-based cost of the first rule is valued again.
    let old = IndustryJobBlueprintCopyCost(
      jobID: 7, valuedAt: Self.now, kind: .copy, averagePricePerRun: 1, offerCount: 1,
      cost: 4, source: .contracts, ruleVersion: 1)
    #expect(
      ProductionStatistics.recordsNeedingBlueprintCopyCost([job], costs: [7: old]).map(\.jobID)
        == [7])
  }

  // MARK: Helpers

  private static func record(
    id: Int64,
    characterID: Int64 = 9,
    characterName: String = "Pilot",
    activityID: Int = 1,
    blueprintTypeID: Int64 = 1_000,
    productTypeID: Int64? = 2_000,
    runs: Int64 = 1,
    successfulRuns: Int64? = nil,
    status: String = "delivered",
    completedDaysAgo: Double? = 1,
    endDaysAgo: Double = 1,
    seenDaysAgo: Double = 0,
    startDaysAgo: Double? = nil,
    cost: Double? = nil
  ) -> IndustryJobHistoryRecord {
    IndustryJobHistoryRecord(
      jobID: id,
      characterID: characterID,
      characterName: characterName,
      activityID: activityID,
      blueprintTypeID: blueprintTypeID,
      productTypeID: productTypeID,
      runs: runs,
      successfulRuns: successfulRuns,
      status: status,
      startDate: startDaysAgo.map { now.addingTimeInterval(-$0 * day) },
      endDate: now.addingTimeInterval(-endDaysAgo * day),
      completedDate: completedDaysAgo.map { now.addingTimeInterval(-$0 * day) },
      firstSeenAt: now.addingTimeInterval(-seenDaysAgo * day),
      lastSeenAt: now.addingTimeInterval(-seenDaysAgo * day),
      blueprintID: 900 + id,
      cost: cost
    )
  }

  /// Output of `outputTable` plus materials: blueprint 1000 needs 100 × 34
  /// and 3 × 35 per run, reaction formula 3000 needs 50 × 36 and 50 × 37.
  private static let recipeTable = ProductionStatisticsOutputTable(
    manufacturing: [1_000: [2_000: 100], 1_001: [2_001: 1]],
    reaction: [3_000: [4_000: 200]],
    manufacturingMaterials: [1_000: [34: 100, 35: 3]],
    reactionMaterials: [3_000: [36: 50, 37: 50]]
  )

  /// Daily averages `(daysAgo, price)` counted back from `now`.
  /// Daily averages `(daysAgo, price, volume)` counted back from `now`.
  private static func series(
    _ typeID: Int64, _ days: [(Double, Double, Int64)]
  ) -> MarketTypeDailyPrices {
    func key(_ daysAgo: Double) -> Date {
      MarketTypeVolumeHistory.utcDay(now.addingTimeInterval(-daysAgo * day))
    }
    return MarketTypeDailyPrices(
      typeID: typeID,
      regionID: 10_000_002,
      averagesByDay: Dictionary(uniqueKeysWithValues: days.map { (key($0.0), $0.1) }),
      volumesByDay: Dictionary(uniqueKeysWithValues: days.map { (key($0.0), $0.2) })
    )
  }

  private static func frozen(
    _ jobID: Int64, productUnitPrice: Double?, materialValue: Double?,
    ownMaterialValue: Double? = nil,
    ruleVersion: Int = ProductionJobValuator.ruleVersion
  ) -> IndustryJobValuation {
    IndustryJobValuation(
      jobID: jobID, regionID: 10_000_002, valuedAt: now,
      productUnitPrice: productUnitPrice, productPriceDay: now,
      materialValue: materialValue, materialsWithoutPrice: 0,
      materialEfficiency: 10, materialEfficiencySource: .blueprint,
      ruleVersion: ruleVersion, ownMaterialValue: ownMaterialValue)
  }

  private static func historyRow(
    _ date: String, _ average: Double, volume: Int64 = 1
  ) -> ESIMarketHistoryDTO {
    try! JSONDecoder().decode(
      ESIMarketHistoryDTO.self,
      from: Data(
        "{\"average\":\(average),\"date\":\"\(date)\",\"highest\":1,\"lowest\":1,\"order_count\":1,\"volume\":\(volume)}"
          .utf8))
  }

  private static func original(_ jobID: Int64) -> IndustryJobBlueprintCopyCost {
    IndustryJobBlueprintCopyCost(
      jobID: jobID, valuedAt: now, kind: .original, averagePricePerRun: nil,
      offerCount: 0, cost: 0)
  }

  private static func offer(
    _ id: Int64,
    price: Double?,
    runs: Int,
    isCopy: Bool = true,
    offeredLines: Int = 1,
    requestedLines: Int = 0
  ) -> PublicContractSearchResult {
    PublicContractSearchResult(
      contractID: id, recordID: id, regionID: 10_000_002, regionName: "The Forge",
      contractType: "item_exchange", price: price, dateIssued: now,
      dateExpired: now.addingTimeInterval(30 * day), typeID: 1_000, isIncluded: true,
      quantity: 1, isBlueprintCopy: isCopy, materialEfficiency: 10, timeEfficiency: 20,
      runs: runs, offeredLineCount: offeredLines, requestedLineCount: requestedLines)
  }

  private static func day(_ value: String) -> Date {
    MarketTypeVolumeHistory.parseDay(value)!
  }

  private static func row(
    _ category: ProductionStatisticsCategory,
    typeID: Int64,
    name: String? = "Item",
    runs: Int64 = 1,
    items: ProductionStatisticsItems = .count(1),
    value: ProductionStatisticsValue = .notApplicable,
    grossProfit: ProductionStatisticsAmount = .notApplicable
  ) -> ProductionStatisticsRow {
    ProductionStatisticsRow(
      category: category,
      typeID: typeID,
      name: name,
      runs: runs,
      items: items,
      jobCount: 1,
      lastCompletedAt: now,
      value: value,
      grossProfit: grossProfit
    )
  }
}
