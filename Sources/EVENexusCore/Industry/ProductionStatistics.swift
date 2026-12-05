import Foundation

// Production statistics (owner order and decisions 28.11.2026): what the
// characters really produced according to ESI, never planner data. Only
// delivered jobs count. Manufacturing and reactions count runs times the
// output per run of the active SDE, invention counts successful runs
// (invented blueprint copies), copying counts the copies, ME/TE research has
// no product.
//
// Value (owner order and decisions 28.11.2026): a rough order of magnitude,
// not a profit. Only manufacturing and reactions get one: produced items times
// the highest buy price at the Main Hub (latest market stock point), without a
// buy order there the ESI average price (as on the Dashboard), marked as
// fallback.

/// Category of a statistics row in its fixed display rank (owner decision
/// 28.11.2026): manufacturing, reaction, invention, copying, ME research,
/// TE research.
public enum ProductionStatisticsCategory: Int, CaseIterable, Identifiable,
  Hashable, Sendable
{
  case manufacturing = 0
  case reaction = 1
  case invention = 2
  case copying = 3
  case materialResearch = 4
  case timeResearch = 5

  public var id: Self { self }
  public var rank: Int { rawValue }

  public init(_ activity: DashboardIndustryActivity) {
    switch activity {
    case .manufacturing: self = .manufacturing
    case .reaction: self = .reaction
    case .invention: self = .invention
    case .copying: self = .copying
    case .materialResearch: self = .materialResearch
    case .timeResearch: self = .timeResearch
    }
  }

  /// Research changes a blueprint and produces no item.
  public var producesItems: Bool {
    switch self {
    case .manufacturing, .reaction, .invention, .copying: true
    case .materialResearch, .timeResearch: false
    }
  }

  /// Manufacturing jobs may run from a blueprint copy whose cost counts
  /// (owner decision 28.11.2026); reaction formulas are not copied.
  public var usesBlueprintCopies: Bool { self == .manufacturing }

  /// Only manufactured and reacted items get a market value; blueprint
  /// copies and research do not (owner decision 28.11.2026).
  public var hasMarketValue: Bool {
    switch self {
    case .manufacturing, .reaction: true
    case .invention, .copying, .materialResearch, .timeResearch: false
    }
  }
}

/// Where a unit price comes from.
public enum ProductionStatisticsPriceSource: Hashable, Sendable {
  /// Highest buy order at the Main Hub at the latest market stock point.
  case mainHubBuy
  /// ESI average price (adjusted price without one), used when the Main Hub
  /// has no buy order for the item.
  case esiAverage
}

public struct ProductionStatisticsUnitPrice: Hashable, Sendable {
  public let value: Double
  public let source: ProductionStatisticsPriceSource
}

/// Unit prices for the value column: Main Hub buy first, ESI average price as
/// fallback. Missing or non-positive prices stay unknown.
public struct ProductionStatisticsPriceTable: Equatable, Sendable {
  public let mainHubBuy: [Int64: Double]
  public let esiAverage: [Int64: Double]

  public static let empty = Self(mainHubBuy: [:], esiAverage: [:])

  public init(mainHubBuy: [Int64: Double], esiAverage: [Int64: Double]) {
    self.mainHubBuy = mainHubBuy
    self.esiAverage = esiAverage
  }

  public func unitPrice(typeID: Int64) -> ProductionStatisticsUnitPrice? {
    if let price = mainHubBuy[typeID], price.isFinite, price > 0 {
      return ProductionStatisticsUnitPrice(value: price, source: .mainHubBuy)
    }
    if let price = esiAverage[typeID], price.isFinite, price > 0 {
      return ProductionStatisticsUnitPrice(value: price, source: .esiAverage)
    }
    return nil
  }
}

/// Estimated value of a row: a rough value, unknown (no price or unknown
/// items; never 0) or none for categories without a market value.
public enum ProductionStatisticsValue: Hashable, Sendable {
  case estimated(Double, source: ProductionStatisticsPriceSource)
  case unknown
  case notApplicable

  public var amount: Double? {
    if case .estimated(let value, _) = self { return value }
    return nil
  }
}

/// An ISK amount of a row (job costs, material value, gross profit): known,
/// unknown (never 0) or not applicable for the category.
public enum ProductionStatisticsAmount: Hashable, Sendable {
  case known(Double)
  case unknown
  case notApplicable

  public var amount: Double? {
    if case .known(let value) = self { return value }
    return nil
  }
}

/// Produced items of a row: a known count, unknown (no SDE output per run or
/// no successful runs from ESI; never 0) or no product at all (research).
public enum ProductionStatisticsItems: Hashable, Sendable {
  case count(Int64)
  case unknown
  case notApplicable

  public var count: Int64? {
    if case .count(let value) = self { return value }
    return nil
  }
}

/// Period filter, counted back from now on the completion date.
public enum ProductionStatisticsPeriod: String, CaseIterable, Identifiable,
  Hashable, Sendable
{
  case allTime
  case last30Days
  case last90Days
  case last365Days

  public var id: Self { self }

  public var days: Int? {
    switch self {
    case .allTime: nil
    case .last30Days: 30
    case .last90Days: 90
    case .last365Days: 365
    }
  }

  public func startDate(now: Date) -> Date? {
    days.map { now.addingTimeInterval(-Double($0) * 24 * 60 * 60) }
  }
}

/// Output per run of manufacturing blueprints and reaction formulas,
/// derived from the active SDE at display time.
public struct ProductionStatisticsOutputTable: Equatable, Sendable {
  /// Blueprint type ID → product type ID → quantity per run.
  public let manufacturing: [Int64: [Int64: Int64]]
  public let reaction: [Int64: [Int64: Int64]]
  /// Blueprint type ID → material type ID → base quantity per run.
  public let manufacturingMaterials: [Int64: [Int64: Int64]]
  public let reactionMaterials: [Int64: [Int64: Int64]]

  public static let empty = Self(manufacturing: [:], reaction: [:])

  public init(
    manufacturing: [Int64: [Int64: Int64]],
    reaction: [Int64: [Int64: Int64]],
    manufacturingMaterials: [Int64: [Int64: Int64]] = [:],
    reactionMaterials: [Int64: [Int64: Int64]] = [:]
  ) {
    self.manufacturing = manufacturing
    self.reaction = reaction
    self.manufacturingMaterials = manufacturingMaterials
    self.reactionMaterials = reactionMaterials
  }

  public init(
    manufacturingDefinitions: [BlueprintDefinition],
    reactionDefinitions: [BlueprintDefinition]
  ) {
    self.init(
      manufacturing: Self.table(manufacturingDefinitions, kind: .manufacturing),
      reaction: Self.table(reactionDefinitions, kind: .reaction),
      manufacturingMaterials: Self.materialTable(
        manufacturingDefinitions, kind: .manufacturing),
      reactionMaterials: Self.materialTable(reactionDefinitions, kind: .reaction)
    )
  }

  /// Base material quantities per run; `nil` when the active SDE does not
  /// know the blueprint for this category.
  public func materialsPerRun(
    category: ProductionStatisticsCategory,
    blueprintTypeID: Int64
  ) -> [Int64: Int64]? {
    switch category {
    case .manufacturing: manufacturingMaterials[blueprintTypeID]
    case .reaction: reactionMaterials[blueprintTypeID]
    default: nil
    }
  }

  public func quantityPerRun(
    category: ProductionStatisticsCategory,
    blueprintTypeID: Int64,
    productTypeID: Int64
  ) -> Int64? {
    let table: [Int64: [Int64: Int64]]
    switch category {
    case .manufacturing: table = manufacturing
    case .reaction: table = reaction
    default: return nil
    }
    guard let quantity = table[blueprintTypeID]?[productTypeID], quantity > 0
    else { return nil }
    return quantity
  }

  private static func materialTable(
    _ definitions: [BlueprintDefinition],
    kind: BlueprintActivityDefinition.Kind
  ) -> [Int64: [Int64: Int64]] {
    var result: [Int64: [Int64: Int64]] = [:]
    for definition in definitions where definition.activity.kind == kind {
      var materials: [Int64: Int64] = [:]
      for material in definition.activity.materials where material.quantity > 0 {
        materials[material.typeID, default: 0] += material.quantity
      }
      result[definition.blueprintTypeID] = materials
    }
    return result
  }

  private static func table(
    _ definitions: [BlueprintDefinition],
    kind: BlueprintActivityDefinition.Kind
  ) -> [Int64: [Int64: Int64]] {
    var result: [Int64: [Int64: Int64]] = [:]
    for definition in definitions where definition.activity.kind == kind {
      for product in definition.activity.products where product.quantity > 0 {
        result[definition.blueprintTypeID, default: [:]][product.typeID] =
          product.quantity
      }
    }
    return result
  }
}

public struct ProductionStatisticsRow: Identifiable, Hashable, Sendable {
  public struct ID: Hashable, Sendable {
    public let category: ProductionStatisticsCategory
    public let typeID: Int64
  }

  public enum Column: String, Hashable, Sendable {
    case category
    case item
    case runs
    case items
    case jobs
    case lastCompleted
    case value
    case jobCost
    case materialValue
    case blueprintCopyCost
    case grossProfit
    case chainGrossProfit
  }

  public var id: ID { ID(category: category, typeID: typeID) }
  public let category: ProductionStatisticsCategory
  /// Product type; for research the researched blueprint.
  public let typeID: Int64
  /// `nil` when the active SDE does not resolve the type.
  public let name: String?
  public let runs: Int64
  public let items: ProductionStatisticsItems
  public let jobCount: Int
  public let lastCompletedAt: Date
  public let value: ProductionStatisticsValue
  /// Sum of the ESI job costs; every category.
  public let jobCost: ProductionStatisticsAmount
  /// Frozen material value at the start day; manufacturing and reactions.
  public let materialValue: ProductionStatisticsAmount
  /// Frozen blueprint copy costs from public contracts; manufacturing only.
  public let blueprintCopyCost: ProductionStatisticsAmount
  /// Jobs of the row made from a copy without any matching contract offer;
  /// they count with 0 ISK and are flagged.
  public let jobsWithoutBlueprintCopyOffers: Int
  /// Product value at the completion day − material value − job costs;
  /// manufacturing and reactions.
  public let grossProfit: ProductionStatisticsAmount
  /// Material value with own production costs for self-produced materials.
  public let ownMaterialValue: ProductionStatisticsAmount
  /// Like `grossProfit`, but with `ownMaterialValue` (chain view); not summed
  /// because self-produced materials have their own rows.
  public let chainGrossProfit: ProductionStatisticsAmount
  /// Jobs of the row whose product price is the own sale price.
  public let jobsWithOwnSalePrice: Int

  public init(
    category: ProductionStatisticsCategory,
    typeID: Int64,
    name: String?,
    runs: Int64,
    items: ProductionStatisticsItems,
    jobCount: Int,
    lastCompletedAt: Date,
    value: ProductionStatisticsValue = .notApplicable,
    jobCost: ProductionStatisticsAmount = .unknown,
    materialValue: ProductionStatisticsAmount = .notApplicable,
    blueprintCopyCost: ProductionStatisticsAmount = .notApplicable,
    jobsWithoutBlueprintCopyOffers: Int = 0,
    grossProfit: ProductionStatisticsAmount = .notApplicable,
    ownMaterialValue: ProductionStatisticsAmount = .notApplicable,
    chainGrossProfit: ProductionStatisticsAmount = .notApplicable,
    jobsWithOwnSalePrice: Int = 0
  ) {
    self.category = category
    self.typeID = typeID
    self.name = name
    self.runs = runs
    self.items = items
    self.jobCount = jobCount
    self.lastCompletedAt = lastCompletedAt
    self.value = value
    self.jobCost = jobCost
    self.materialValue = materialValue
    self.blueprintCopyCost = blueprintCopyCost
    self.jobsWithoutBlueprintCopyOffers = jobsWithoutBlueprintCopyOffers
    self.grossProfit = grossProfit
    self.ownMaterialValue = ownMaterialValue
    self.chainGrossProfit = chainGrossProfit
    self.jobsWithOwnSalePrice = jobsWithOwnSalePrice
  }

  /// Typed sort value of the numeric columns; `nil` is a missing value.
  public func value(_ column: Column) -> Double? {
    switch column {
    case .category: Double(category.rank)
    case .item: nil
    case .runs: Double(runs)
    case .items: items.count.map(Double.init)
    case .jobs: Double(jobCount)
    case .lastCompleted: lastCompletedAt.timeIntervalSince1970
    case .value: value.amount
    case .jobCost: jobCost.amount
    case .materialValue: materialValue.amount
    case .blueprintCopyCost: blueprintCopyCost.amount
    case .grossProfit: grossProfit.amount
    case .chainGrossProfit: chainGrossProfit.amount
    }
  }
}

public struct ProductionStatisticsCharacter: Identifiable, Hashable, Sendable {
  public var id: Int64 { characterID }
  public let characterID: Int64
  public let characterName: String
}

public struct ProductionStatisticsResult: Equatable, Sendable {
  public let rows: [ProductionStatisticsRow]
  /// Delivered jobs inside the filters that made up the rows.
  public let countedJobCount: Int
  /// Delivered jobs inside the filters with an activity this app does not
  /// know; they are left out and never guessed. Only counted while every
  /// category is shown.
  public let unknownActivityJobCount: Int
  /// Sum of the known row values.
  public let totalValue: Double
  /// Rows of a category with a market value whose value is unknown; they are
  /// not part of `totalValue`.
  public let rowsWithoutValue: Int
  /// Rows valued with the ESI average price because the Main Hub has no buy
  /// order.
  public let rowsWithFallbackPrice: Int
  /// Sum of the known gross profits.
  public let totalGrossProfit: Double
  /// Manufacturing and reaction rows whose gross profit is unknown.
  public let rowsWithoutGrossProfit: Int
  /// Delivered manufacturing and reaction jobs inside the filters that have
  /// no frozen valuation yet.
  public let jobsWithoutValuation: Int
  /// Delivered manufacturing jobs inside the filters without a frozen
  /// blueprint copy cost yet (contract index not ready).
  public let jobsWithoutBlueprintCopyCost: Int
  /// Manufacturing jobs from a copy without any matching contract offer,
  /// counted with 0 ISK.
  public let jobsWithoutBlueprintCopyOffers: Int
  /// Valued jobs whose product price is the own sale price.
  public let jobsWithOwnSalePrice: Int
  /// Valued jobs without a configured structure for their facility (no
  /// structure or rig bonus).
  public let jobsWithoutStructureBonus: Int

  public init(
    rows: [ProductionStatisticsRow],
    countedJobCount: Int,
    unknownActivityJobCount: Int,
    totalValue: Double = 0,
    rowsWithoutValue: Int = 0,
    rowsWithFallbackPrice: Int = 0,
    totalGrossProfit: Double = 0,
    rowsWithoutGrossProfit: Int = 0,
    jobsWithoutValuation: Int = 0,
    jobsWithoutBlueprintCopyCost: Int = 0,
    jobsWithoutBlueprintCopyOffers: Int = 0,
    jobsWithOwnSalePrice: Int = 0,
    jobsWithoutStructureBonus: Int = 0
  ) {
    self.rows = rows
    self.countedJobCount = countedJobCount
    self.unknownActivityJobCount = unknownActivityJobCount
    self.totalValue = totalValue
    self.rowsWithoutValue = rowsWithoutValue
    self.rowsWithFallbackPrice = rowsWithFallbackPrice
    self.totalGrossProfit = totalGrossProfit
    self.rowsWithoutGrossProfit = rowsWithoutGrossProfit
    self.jobsWithoutValuation = jobsWithoutValuation
    self.jobsWithoutBlueprintCopyCost = jobsWithoutBlueprintCopyCost
    self.jobsWithoutBlueprintCopyOffers = jobsWithoutBlueprintCopyOffers
    self.jobsWithOwnSalePrice = jobsWithOwnSalePrice
    self.jobsWithoutStructureBonus = jobsWithoutStructureBonus
  }

  public static let empty = Self(
    rows: [], countedJobCount: 0, unknownActivityJobCount: 0)
}

public enum ProductionStatistics {
  /// Only delivered jobs count (owner decision 28.11.2026).
  public static let countedStatus = "delivered"

  /// Completion date used for the period filter and "last completed".
  public static func completionDate(of record: IndustryJobHistoryRecord) -> Date {
    record.completedDate ?? record.endDate
  }

  /// - Parameter categories: shown categories; `nil` or every category shows
  ///   all rows.
  public static func result(
    records: [IndustryJobHistoryRecord],
    outputTable: ProductionStatisticsOutputTable,
    names: [Int64: String],
    prices: ProductionStatisticsPriceTable = .empty,
    valuations: [Int64: IndustryJobValuation] = [:],
    blueprintCopyCosts: [Int64: IndustryJobBlueprintCopyCost] = [:],
    salePrices: ProductionStatisticsSalePrices = .empty,
    characterID: Int64? = nil,
    categories: Set<ProductionStatisticsCategory>? = nil,
    since: Date? = nil
  ) -> ProductionStatisticsResult {
    let showsEveryCategory =
      categories.map { $0.isSuperset(of: ProductionStatisticsCategory.allCases) } ?? true
    struct Accumulator {
      var runs: Int64 = 0
      var items: Int64 = 0
      var itemsUnknown = false
      var jobCount = 0
      var lastCompletedAt = Date.distantPast
      var jobCost = 0.0
      var jobCostUnknown = false
      var materialValue = 0.0
      var materialValueUnknown = false
      var grossProfit = 0.0
      var grossProfitUnknown = false
      var blueprintCopyCost = 0.0
      var blueprintCopyCostUnknown = false
      var jobsWithoutBlueprintCopyOffers = 0
      var ownMaterialValue = 0.0
      var ownMaterialValueUnknown = false
      var chainGrossProfit = 0.0
      var chainGrossProfitUnknown = false
      var jobsWithOwnSalePrice = 0
    }
    var jobsWithoutValuation = 0
    var jobsWithoutBlueprintCopyCost = 0
    var jobsWithoutBlueprintCopyOffers = 0
    var jobsWithOwnSalePrice = 0
    var jobsWithoutStructureBonus = 0
    var accumulators: [ProductionStatisticsRow.ID: Accumulator] = [:]
    var countedJobCount = 0
    var unknownActivityJobCount = 0

    for record in records where record.status == countedStatus {
      if let characterID, record.characterID != characterID { continue }
      let completedAt = completionDate(of: record)
      if let since, completedAt < since { continue }
      guard let activity = DashboardIndustryActivity(
        esiActivityID: record.activityID)
      else {
        if showsEveryCategory { unknownActivityJobCount += 1 }
        continue
      }
      let category = ProductionStatisticsCategory(activity)
      if let categories, !categories.contains(category) { continue }
      let typeID = category.producesItems
        ? (record.productTypeID ?? record.blueprintTypeID)
        : record.blueprintTypeID
      let key = ProductionStatisticsRow.ID(category: category, typeID: typeID)
      var accumulator = accumulators[key] ?? Accumulator()
      accumulator.runs = saturatedAdd(accumulator.runs, max(record.runs, 0))
      accumulator.jobCount += 1
      accumulator.lastCompletedAt = max(accumulator.lastCompletedAt, completedAt)
      let produced =
        category.producesItems
        ? producedItems(record, category: category, outputTable: outputTable) : nil
      if category.producesItems {
        if let produced {
          accumulator.items = saturatedAdd(accumulator.items, produced)
        } else {
          accumulator.itemsUnknown = true
        }
      }
      if let cost = record.cost, cost.isFinite, cost >= 0 {
        accumulator.jobCost += cost
      } else {
        accumulator.jobCostUnknown = true
      }
      if category.hasMarketValue {
        let valuation = valuations[record.jobID].flatMap {
          $0.ruleVersion == ProductionJobValuator.ruleVersion ? $0 : nil
        }
        if valuation == nil { jobsWithoutValuation += 1 }
        if valuation?.materialMultiplierSource == IndustryJobMaterialMultiplierSource.none,
          valuation != nil
        {
          jobsWithoutStructureBonus += 1
        }
        let salePrice = salePrices.averageUnitPrice(typeID: typeID, completedAt: completedAt)
        if salePrice != nil {
          jobsWithOwnSalePrice += 1
          accumulator.jobsWithOwnSalePrice += 1
        }
        let unitPrice = salePrice ?? valuation?.productUnitPrice
        if let materialValue = valuation?.materialValue {
          accumulator.materialValue += materialValue
        } else {
          accumulator.materialValueUnknown = true
        }
        let copyCost = blueprintCopyCosts[record.jobID].flatMap {
          $0.ruleVersion == ProductionBlueprintCopyCostValuator.ruleVersion ? $0 : nil
        }
        if category.usesBlueprintCopies {
          if let copyCost {
            accumulator.blueprintCopyCost += copyCost.cost
            if copyCost.lacksOffers {
              accumulator.jobsWithoutBlueprintCopyOffers += 1
              jobsWithoutBlueprintCopyOffers += 1
            }
          } else {
            accumulator.blueprintCopyCostUnknown = true
            jobsWithoutBlueprintCopyCost += 1
          }
        }
        let copyCostValue = category.usesBlueprintCopies ? copyCost.map(\.cost) : 0
        if let profit = grossProfit(
          produced: produced, unitPrice: unitPrice,
          materialValue: valuation?.materialValue, cost: record.cost,
          blueprintCopyCost: copyCostValue)
        {
          accumulator.grossProfit += profit
        } else {
          accumulator.grossProfitUnknown = true
        }
        if let ownMaterialValue = valuation?.ownMaterialValue {
          accumulator.ownMaterialValue += ownMaterialValue
        } else {
          accumulator.ownMaterialValueUnknown = true
        }
        if let profit = grossProfit(
          produced: produced, unitPrice: unitPrice,
          materialValue: valuation?.ownMaterialValue, cost: record.cost,
          blueprintCopyCost: copyCostValue)
        {
          accumulator.chainGrossProfit += profit
        } else {
          accumulator.chainGrossProfitUnknown = true
        }
      }
      accumulators[key] = accumulator
      countedJobCount += 1
    }

    let rows = accumulators.map { key, accumulator in
      let items: ProductionStatisticsItems =
        !key.category.producesItems
        ? .notApplicable
        : accumulator.itemsUnknown ? .unknown : .count(accumulator.items)
      return ProductionStatisticsRow(
        category: key.category,
        typeID: key.typeID,
        name: names[key.typeID],
        runs: accumulator.runs,
        items: items,
        jobCount: accumulator.jobCount,
        lastCompletedAt: accumulator.lastCompletedAt,
        value: value(of: items, category: key.category, typeID: key.typeID, prices: prices),
        jobCost: Self.amount(accumulator.jobCost, unknown: accumulator.jobCostUnknown),
        materialValue: key.category.hasMarketValue
          ? Self.amount(accumulator.materialValue, unknown: accumulator.materialValueUnknown)
          : .notApplicable,
        blueprintCopyCost: key.category.usesBlueprintCopies
          ? Self.amount(
            accumulator.blueprintCopyCost, unknown: accumulator.blueprintCopyCostUnknown)
          : .notApplicable,
        jobsWithoutBlueprintCopyOffers: accumulator.jobsWithoutBlueprintCopyOffers,
        grossProfit: key.category.hasMarketValue
          ? Self.amount(accumulator.grossProfit, unknown: accumulator.grossProfitUnknown)
          : .notApplicable,
        ownMaterialValue: key.category.hasMarketValue
          ? Self.amount(
            accumulator.ownMaterialValue, unknown: accumulator.ownMaterialValueUnknown)
          : .notApplicable,
        chainGrossProfit: key.category.hasMarketValue
          ? Self.amount(
            accumulator.chainGrossProfit, unknown: accumulator.chainGrossProfitUnknown)
          : .notApplicable,
        jobsWithOwnSalePrice: accumulator.jobsWithOwnSalePrice
      )
    }
    .sorted(using: defaultSortOrder)

    var totalValue = 0.0
    var rowsWithoutValue = 0
    var rowsWithFallbackPrice = 0
    var totalGrossProfit = 0.0
    var rowsWithoutGrossProfit = 0
    for row in rows where row.category.hasMarketValue {
      if let profit = row.grossProfit.amount {
        totalGrossProfit += profit
      } else {
        rowsWithoutGrossProfit += 1
      }
      switch row.value {
      case .estimated(let amount, let source):
        totalValue += amount
        if source == .esiAverage { rowsWithFallbackPrice += 1 }
      case .unknown:
        rowsWithoutValue += 1
      case .notApplicable:
        break
      }
    }

    return ProductionStatisticsResult(
      rows: rows,
      countedJobCount: countedJobCount,
      unknownActivityJobCount: unknownActivityJobCount,
      totalValue: totalValue.isFinite ? totalValue : .greatestFiniteMagnitude,
      rowsWithoutValue: rowsWithoutValue,
      rowsWithFallbackPrice: rowsWithFallbackPrice,
      totalGrossProfit: totalGrossProfit.isFinite ? totalGrossProfit : 0,
      rowsWithoutGrossProfit: rowsWithoutGrossProfit,
      jobsWithoutValuation: jobsWithoutValuation,
      jobsWithoutBlueprintCopyCost: jobsWithoutBlueprintCopyCost,
      jobsWithoutBlueprintCopyOffers: jobsWithoutBlueprintCopyOffers,
      jobsWithOwnSalePrice: jobsWithOwnSalePrice,
      jobsWithoutStructureBonus: jobsWithoutStructureBonus
    )
  }

  private static func amount(_ value: Double, unknown: Bool) -> ProductionStatisticsAmount {
    unknown || !value.isFinite ? .unknown : .known(value)
  }

  /// Produced items × frozen product price − frozen material value (market
  /// or own costs) − ESI job cost − frozen blueprint copy cost; `nil` when
  /// any part is unknown.
  static func grossProfit(
    produced: Int64?,
    unitPrice: Double?,
    materialValue: Double?,
    cost: Double?,
    blueprintCopyCost: Double?
  ) -> Double? {
    guard let produced, let unitPrice, let materialValue,
      let cost, cost.isFinite, cost >= 0,
      let blueprintCopyCost, blueprintCopyCost.isFinite, blueprintCopyCost >= 0
    else { return nil }
    let profit = Double(produced) * unitPrice - materialValue - cost - blueprintCopyCost
    return profit.isFinite ? profit : nil
  }

  /// Delivered manufacturing jobs without a frozen blueprint copy cost.
  public static func recordsNeedingBlueprintCopyCost(
    _ records: [IndustryJobHistoryRecord],
    costs: [Int64: IndustryJobBlueprintCopyCost]
  ) -> [IndustryJobHistoryRecord] {
    records.filter { record in
      guard record.status == countedStatus,
        (costs[record.jobID]?.ruleVersion ?? 0) < ProductionBlueprintCopyCostValuator.ruleVersion,
        let activity = DashboardIndustryActivity(esiActivityID: record.activityID)
      else { return false }
      return ProductionStatisticsCategory(activity).usesBlueprintCopies
    }
  }

  /// Delivered manufacturing and reaction jobs without a frozen valuation of
  /// the current rule (an older rule is valued again once).
  public static func recordsNeedingValuation(
    _ records: [IndustryJobHistoryRecord],
    valuations: [Int64: IndustryJobValuation]
  ) -> [IndustryJobHistoryRecord] {
    records.filter { record in
      guard record.status == countedStatus,
        (valuations[record.jobID]?.ruleVersion ?? 0) < ProductionJobValuator.ruleVersion,
        let activity = DashboardIndustryActivity(esiActivityID: record.activityID)
      else { return false }
      return ProductionStatisticsCategory(activity).hasMarketValue
    }
  }

  /// Produced items times the unit price; only for categories with a market
  /// value.
  static func value(
    of items: ProductionStatisticsItems,
    category: ProductionStatisticsCategory,
    typeID: Int64,
    prices: ProductionStatisticsPriceTable
  ) -> ProductionStatisticsValue {
    guard category.hasMarketValue else { return .notApplicable }
    guard let count = items.count, let price = prices.unitPrice(typeID: typeID)
    else { return .unknown }
    let amount = Double(count) * price.value
    guard amount.isFinite else { return .unknown }
    return .estimated(amount, source: price.source)
  }

  /// Start order (owner decision 28.11.2026): category rank, then item A–Z
  /// (the category column orders items by name inside each category).
  public static let defaultSortOrder: [ProductionStatisticsComparator] = [
    ProductionStatisticsComparator(column: .category)
  ]

  /// Characters of the stored jobs, including disconnected ones, ordered by
  /// name; the most recently seen name of a character wins.
  public static func characters(
    in records: [IndustryJobHistoryRecord]
  ) -> [ProductionStatisticsCharacter] {
    var latest: [Int64: IndustryJobHistoryRecord] = [:]
    for record in records {
      if let current = latest[record.characterID],
        current.lastSeenAt >= record.lastSeenAt
      {
        continue
      }
      latest[record.characterID] = record
    }
    return latest.values
      .map {
        ProductionStatisticsCharacter(
          characterID: $0.characterID, characterName: $0.characterName)
      }
      .sorted {
        let order = $0.characterName.localizedStandardCompare($1.characterName)
        if order != .orderedSame { return order == .orderedAscending }
        return $0.characterID < $1.characterID
      }
  }

  /// Items of one delivered job; `nil` when unknown.
  static func producedItems(
    _ record: IndustryJobHistoryRecord,
    category: ProductionStatisticsCategory,
    outputTable: ProductionStatisticsOutputTable
  ) -> Int64? {
    switch category {
    case .manufacturing, .reaction:
      guard let productTypeID = record.productTypeID,
        let perRun = outputTable.quantityPerRun(
          category: category,
          blueprintTypeID: record.blueprintTypeID,
          productTypeID: productTypeID)
      else { return nil }
      return saturatedMultiply(max(record.runs, 0), perRun)
    case .invention:
      return record.successfulRuns.map { max($0, 0) }
    case .copying:
      return max(record.runs, 0)
    case .materialResearch, .timeResearch:
      return nil
    }
  }

  private static func saturatedAdd(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    let (value, overflow) = lhs.addingReportingOverflow(rhs)
    return overflow ? .max : value
  }

  private static func saturatedMultiply(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    let (value, overflow) = lhs.multipliedReportingOverflow(by: rhs)
    return overflow ? .max : value
  }
}

/// Sort comparator for the native table: typed values, missing values
/// (unknown or no items, unresolved names) after known ones ascending and
/// before them descending, category rank and type ID as stable final
/// tie-breaker. Inside one category the category column keeps the items in
/// name order A–Z in both directions.
public struct ProductionStatisticsComparator: SortComparator, Hashable, Sendable {
  public var column: ProductionStatisticsRow.Column
  public var order: SortOrder

  public init(column: ProductionStatisticsRow.Column, order: SortOrder = .forward) {
    self.column = column
    self.order = order
  }

  public func compare(
    _ lhs: ProductionStatisticsRow,
    _ rhs: ProductionStatisticsRow
  ) -> ComparisonResult {
    let primary: ComparisonResult
    if column == .item {
      primary = Self.compareNames(lhs.name, rhs.name)
    } else {
      switch (lhs.value(column), rhs.value(column)) {
      case (let left?, let right?):
        primary = left < right ? .orderedAscending : left > right ? .orderedDescending : .orderedSame
      case (.some, nil): primary = .orderedAscending
      case (nil, .some): primary = .orderedDescending
      case (nil, nil): primary = .orderedSame
      }
    }
    if primary != .orderedSame {
      guard order == .reverse else { return primary }
      return primary == .orderedAscending ? .orderedDescending : .orderedAscending
    }
    if column == .category {
      let byName = Self.compareNames(lhs.name, rhs.name)
      if byName != .orderedSame { return byName }
    }
    if lhs.category.rank != rhs.category.rank {
      return lhs.category.rank < rhs.category.rank ? .orderedAscending : .orderedDescending
    }
    return lhs.typeID < rhs.typeID
      ? .orderedAscending : lhs.typeID > rhs.typeID ? .orderedDescending : .orderedSame
  }

  /// Resolved names textually, unresolved names after resolved ones.
  private static func compareNames(_ lhs: String?, _ rhs: String?) -> ComparisonResult {
    switch (lhs, rhs) {
    case (let left?, let right?): left.localizedStandardCompare(right)
    case (.some, nil): .orderedAscending
    case (nil, .some): .orderedDescending
    case (nil, nil): .orderedSame
    }
  }
}

/// Valuation of one delivered manufacturing or reaction job at production
/// time (owner decisions 28.11.2026): product at the volume-weighted ESI
/// average of the 30 days up to the completion day, materials (SDE
/// quantities with the job's ME, no structure or rig bonus) at the same
/// average up to the start day, both in the Main Hub's region. Without any
/// trade in the window the price stays unknown.
public enum ProductionJobValuator {
  /// Rule 5 (05.12.2026): own production costs with the blueprint copy costs
  /// of rule 3 (contract median); rule 4 added the structure and rig bonus
  /// of the job's facility and own costs from all earlier own jobs, rule 3
  /// used 30 days of own jobs and no bonus, rule 2 lacked own costs, rule 1
  /// used the daily average. A valuation of an older rule is valued again
  /// once.
  public static let ruleVersion = 5

  /// ME of the job's blueprint item for a valuation: the character blueprint
  /// snapshots first. A copy used up since is no longer there when the job
  /// is valued again under a new rule, so the ME an earlier valuation took
  /// from the item still counts (owner decision 05.12.2026). `nil` means the
  /// ME preset of the planner hammer.
  public static func blueprintMaterialEfficiency(
    of record: IndustryJobHistoryRecord,
    snapshots: [Int64: Int],
    previous: IndustryJobValuation?
  ) -> Int? {
    if let blueprintID = record.blueprintID, let known = snapshots[blueprintID] {
      return known
    }
    guard let previous, previous.jobID == record.jobID,
      previous.materialEfficiencySource == .blueprint
    else { return nil }
    return previous.materialEfficiency
  }

  /// Types whose daily prices the valuation of `record` needs; empty when the
  /// job cannot be valued (category, product or recipe unknown).
  public static func priceTypeIDs(
    for record: IndustryJobHistoryRecord,
    outputTable: ProductionStatisticsOutputTable
  ) -> Set<Int64> {
    guard let (_, productTypeID, materials) = recipe(record, outputTable: outputTable)
    else { return [] }
    return Set(materials.keys).union([productTypeID])
  }

  /// `nil` while the job cannot be valued yet: unknown recipe in the active
  /// SDE or a price series that could not be loaded (retried later). A
  /// series without a trade in the window is final and frozen as an unknown
  /// price.
  /// - Parameter ownUnitCosts: own production cost per unit of the materials
  ///   the characters produced themselves (`ProductionOwnCostResolver`);
  ///   the other materials count at the market price for the own material
  ///   value.
  /// - Parameter materialMultiplier: structure and rig material multiplier of
  ///   the job's facility (1 without a matching configured structure).
  public static func valuation(
    record: IndustryJobHistoryRecord,
    outputTable: ProductionStatisticsOutputTable,
    materialEfficiency: Int,
    materialEfficiencySource: IndustryJobMaterialEfficiencySource,
    prices: MarketDailyPriceSnapshot,
    ownUnitCosts: [Int64: Double] = [:],
    materialMultiplier: Double = 1,
    materialMultiplierSource: IndustryJobMaterialMultiplierSource = .none,
    valuedAt: Date
  ) -> IndustryJobValuation? {
    guard let (category, productTypeID, materials) = recipe(record, outputTable: outputTable)
    else { return nil }
    let needed = Set(materials.keys).union([productTypeID])
    guard needed.allSatisfy({ prices.pricesByType[$0] != nil }) else { return nil }

    let completion = ProductionStatistics.completionDate(of: record)
    let productPrice = prices.pricesByType[productTypeID]?.volumeWeightedAverage(
      endingOn: completion)

    let efficiency = category == .reaction ? 0 : max(0, materialEfficiency)
    let start = record.startDate ?? completion
    var materialValue = 0.0
    var missing = 0
    var ownMaterialValue = 0.0
    var ownMissing = 0
    var ownCostMaterials = 0
    let runs = Int(clamping: max(record.runs, 0))
    let multiplier =
      materialMultiplier.isFinite && materialMultiplier > 0 && materialMultiplier <= 1
      ? materialMultiplier : 1
    for (typeID, base) in materials.sorted(by: { $0.key < $1.key }) {
      let quantity = IndustryPlanner.manufacturingMaterialQuantity(
        baseQuantity: base,
        runs: runs,
        materialEfficiency: efficiency,
        facilityMultiplier: multiplier
      )
      let price = prices.pricesByType[typeID]?.volumeWeightedAverage(endingOn: start)
      if let ownCost = ownUnitCosts[typeID], ownCost.isFinite, ownCost >= 0 {
        ownMaterialValue += Double(quantity) * ownCost
        ownCostMaterials += 1
      } else if let price {
        ownMaterialValue += Double(quantity) * price
      } else {
        ownMissing += 1
      }
      guard let price else {
        missing += 1
        continue
      }
      materialValue += Double(quantity) * price
    }

    return IndustryJobValuation(
      jobID: record.jobID,
      regionID: prices.regionID,
      valuedAt: valuedAt,
      productUnitPrice: productPrice,
      productPriceDay: productPrice == nil ? nil : MarketTypeVolumeHistory.utcDay(completion),
      materialValue: missing == 0 && materialValue.isFinite ? materialValue : nil,
      materialsWithoutPrice: missing,
      materialEfficiency: efficiency,
      materialEfficiencySource: category == .reaction ? .reaction : materialEfficiencySource,
      ruleVersion: ruleVersion,
      ownMaterialValue: ownMissing == 0 && ownMaterialValue.isFinite ? ownMaterialValue : nil,
      ownCostMaterialCount: ownCostMaterials,
      materialMultiplier: multiplier,
      materialMultiplierSource: multiplier < 1 ? materialMultiplierSource : .none
    )
  }

  private static func recipe(
    _ record: IndustryJobHistoryRecord,
    outputTable: ProductionStatisticsOutputTable
  ) -> (ProductionStatisticsCategory, Int64, [Int64: Int64])? {
    guard let activity = DashboardIndustryActivity(esiActivityID: record.activityID)
    else { return nil }
    let category = ProductionStatisticsCategory(activity)
    guard category.hasMarketValue, let productTypeID = record.productTypeID,
      let materials = outputTable.materialsPerRun(
        category: category, blueprintTypeID: record.blueprintTypeID)
    else { return nil }
    return (category, productTypeID, materials)
  }
}

/// Blueprint copy cost of one delivered manufacturing job (owner decisions
/// 28.11.2026 and 05.12.2026): a job with an original costs nothing; a job
/// with a copy, or with a blueprint no longer found in the character
/// snapshots (used-up copy), costs the median price per run of the
/// attributable single-copy public contract offers of that blueprint × the
/// job's runs; without any offer 0 ISK with a warning.
public enum ProductionBlueprintCopyCostValuator {
  /// Rule 3 (05.12.2026): the contract median instead of the mean, so a
  /// single absurd offer (a 1-run Gila copy for 36 billion ISK) no longer
  /// sets the cost; rule 2 put own invention first (expected cost per run),
  /// rule 1 used the contract average only. A cost of an older rule is
  /// valued again once.
  public static let ruleVersion = 3

  /// Rule 3 changed only the contract statistic. An original or an
  /// own-invention cost of rule 2 therefore carries over unchanged with the
  /// current rule version, so a new valuation never turns an original that
  /// has left the snapshots since into a copy; `nil` for a cost that needs
  /// a new valuation.
  public static func carriedOver(
    _ cost: IndustryJobBlueprintCopyCost
  ) -> IndustryJobBlueprintCopyCost? {
    guard cost.ruleVersion == 2, cost.source != .contracts else { return nil }
    return IndustryJobBlueprintCopyCost(
      jobID: cost.jobID, valuedAt: cost.valuedAt, kind: cost.kind,
      averagePricePerRun: cost.averagePricePerRun, offerCount: cost.offerCount,
      cost: cost.cost, source: cost.source, ruleVersion: ruleVersion)
  }

  /// Expected cost of the characters' own invention: cost per run × job
  /// runs.
  public static func inventionCost(
    record: IndustryJobHistoryRecord,
    costPerRun: Double,
    valuedAt: Date
  ) -> IndustryJobBlueprintCopyCost? {
    guard costPerRun.isFinite, costPerRun >= 0 else { return nil }
    let cost = costPerRun * Double(max(record.runs, 0))
    guard cost.isFinite else { return nil }
    return IndustryJobBlueprintCopyCost(
      jobID: record.jobID, valuedAt: valuedAt, kind: .copy,
      averagePricePerRun: costPerRun, offerCount: 0, cost: cost,
      source: .invention, ruleVersion: ruleVersion)
  }

  /// Blueprint types the characters invent themselves: invention jobs with
  /// that blueprint as product, by the character of the latest one.
  public static func inventedBlueprints(
    _ records: [IndustryJobHistoryRecord]
  ) -> [Int64: Int64] {
    var latest: [Int64: IndustryJobHistoryRecord] = [:]
    for record in records where record.activityID == 8 {
      guard let product = record.productTypeID else { continue }
      if let current = latest[product],
        (current.startDate ?? current.endDate) >= (record.startDate ?? record.endDate)
      {
        continue
      }
      latest[product] = record
    }
    return latest.mapValues(\.characterID)
  }

  /// Median of contract price ÷ copy runs over the attributable single-copy
  /// item-exchange offers, one per contract; with an even count the mean of
  /// the two middle prices. `nil` without an offer.
  public static func medianPricePerRun(
    _ offers: [PublicContractSearchResult]
  ) -> (price: Double, count: Int)? {
    var perContract: [Int64: Double] = [:]
    for offer in offers {
      guard offer.isAttributableBlueprintOffer,
        offer.isBlueprintCopy == true,
        let runs = offer.runs, runs > 0,
        let price = offer.effectiveContractPrice
      else { continue }
      let value = price / Double(runs)
      guard value.isFinite, value > 0 else { continue }
      perContract[offer.contractID] = min(perContract[offer.contractID] ?? value, value)
    }
    let sorted = perContract.values.sorted()
    guard !sorted.isEmpty else { return nil }
    let middle = sorted.count / 2
    let median =
      sorted.count.isMultiple(of: 2)
      ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    return median.isFinite ? (median, sorted.count) : nil
  }

  /// - Parameter blueprintKind: kind of the job's blueprint item in the
  ///   character snapshots; `nil` when it is not found there.
  public static func cost(
    record: IndustryJobHistoryRecord,
    blueprintKind: BlueprintCopyKind?,
    offers: [PublicContractSearchResult],
    valuedAt: Date
  ) -> IndustryJobBlueprintCopyCost {
    guard blueprintKind != .original else {
      return IndustryJobBlueprintCopyCost(
        jobID: record.jobID, valuedAt: valuedAt, kind: .original,
        averagePricePerRun: nil, offerCount: 0, cost: 0,
        source: .original, ruleVersion: ruleVersion)
    }
    guard let median = medianPricePerRun(offers) else {
      return IndustryJobBlueprintCopyCost(
        jobID: record.jobID, valuedAt: valuedAt, kind: .copy,
        averagePricePerRun: nil, offerCount: 0, cost: 0,
        source: .contracts, ruleVersion: ruleVersion)
    }
    let cost = median.price * Double(max(record.runs, 0))
    return IndustryJobBlueprintCopyCost(
      jobID: record.jobID, valuedAt: valuedAt, kind: .copy,
      averagePricePerRun: median.price, offerCount: median.count,
      cost: cost.isFinite ? cost : 0, source: .contracts, ruleVersion: ruleVersion)
  }
}

/// Own production cost per unit of the materials of one job (owner decisions
/// 28.11.2026): all own delivered manufacturing and reaction jobs of that
/// material completed up to the job's start, weighted by produced units; per
/// source job (own material value + job cost + blueprint copy cost) ÷
/// produced units, so the whole own chain counts. Without such a source job
/// the material counts at the market price.
public enum ProductionOwnCostResolver {
  public enum Resolution: Equatable, Sendable {
    /// Own unit costs by material type; materials without an entry count at
    /// the market price.
    case ready([Int64: Double])
    /// A source job is not valued yet (or lacks its blueprint copy cost); the
    /// job waits so it is never frozen with a market price by mistake.
    case waiting
  }

  public static func resolve(
    for record: IndustryJobHistoryRecord,
    materialTypeIDs: Set<Int64>,
    sourcesByProduct: [Int64: [IndustryJobHistoryRecord]],
    valuations: [Int64: IndustryJobValuation],
    blueprintCopyCosts: [Int64: IndustryJobBlueprintCopyCost],
    outputTable: ProductionStatisticsOutputTable
  ) -> Resolution {
    let start = record.startDate ?? ProductionStatistics.completionDate(of: record)
    var costs: [Int64: Double] = [:]
    for typeID in materialTypeIDs.sorted() {
      var totalCost = 0.0
      var totalUnits = 0.0
      for source in sourcesByProduct[typeID] ?? [] where source.jobID != record.jobID {
        let completed = ProductionStatistics.completionDate(of: source)
        guard completed <= start else { continue }
        switch sourceCost(source, valuations: valuations,
          blueprintCopyCosts: blueprintCopyCosts, outputTable: outputTable)
        {
        case .waiting:
          return .waiting
        case .excluded:
          continue
        case .known(let cost, let units):
          totalCost += cost
          totalUnits += Double(units)
        }
      }
      if totalUnits > 0 {
        let unitCost = totalCost / totalUnits
        if unitCost.isFinite, unitCost >= 0 { costs[typeID] = unitCost }
      }
    }
    return .ready(costs)
  }

  /// Delivered manufacturing and reaction jobs by product type, the possible
  /// sources of own production costs.
  public static func sourcesByProduct(
    _ records: [IndustryJobHistoryRecord]
  ) -> [Int64: [IndustryJobHistoryRecord]] {
    var result: [Int64: [IndustryJobHistoryRecord]] = [:]
    for record in records where record.status == ProductionStatistics.countedStatus {
      guard let productTypeID = record.productTypeID,
        let activity = DashboardIndustryActivity(esiActivityID: record.activityID),
        ProductionStatisticsCategory(activity).hasMarketValue
      else { continue }
      result[productTypeID, default: []].append(record)
    }
    return result
  }

  private enum SourceCost {
    case known(Double, units: Int64)
    case waiting
    case excluded
  }

  private static func sourceCost(
    _ source: IndustryJobHistoryRecord,
    valuations: [Int64: IndustryJobValuation],
    blueprintCopyCosts: [Int64: IndustryJobBlueprintCopyCost],
    outputTable: ProductionStatisticsOutputTable
  ) -> SourceCost {
    guard let activity = DashboardIndustryActivity(esiActivityID: source.activityID)
    else { return .excluded }
    let category = ProductionStatisticsCategory(activity)
    // A source the active SDE cannot value never gets a valuation.
    guard !ProductionJobValuator.priceTypeIDs(for: source, outputTable: outputTable).isEmpty,
      let units = ProductionStatistics.producedItems(
        source, category: category, outputTable: outputTable), units > 0
    else { return .excluded }
    guard let valuation = valuations[source.jobID],
      valuation.ruleVersion == ProductionJobValuator.ruleVersion
    else { return .waiting }
    var copyCost = 0.0
    if category.usesBlueprintCopies {
      guard let frozen = blueprintCopyCosts[source.jobID],
        frozen.ruleVersion == ProductionBlueprintCopyCostValuator.ruleVersion
      else { return .waiting }
      copyCost = frozen.cost
    }
    // Missing job costs or material prices are final for this source.
    guard let materialValue = valuation.ownMaterialValue,
      let cost = source.cost, cost.isFinite, cost >= 0
    else { return .excluded }
    let total = materialValue + cost + copyCost
    return total.isFinite ? .known(total, units: units) : .excluded
  }
}

/// One own sale of an item: a market sale or the price of a contract with
/// this item type only.
public struct ProductionStatisticsSale: Equatable, Sendable {
  public let date: Date
  public let quantity: Int64
  public let unitPrice: Double

  public init(date: Date, quantity: Int64, unitPrice: Double) {
    self.date = date
    self.quantity = quantity
    self.unitPrice = unitPrice
  }
}

/// Own sale prices for the gross profit (owner decision 28.11.2026): the
/// quantity-weighted average unit price of the own market and single-type
/// contract sales of an item in the 60 days after a job's completion, before
/// fees. Not frozen: it follows new sales.
public struct ProductionStatisticsSalePrices: Equatable, Sendable {
  public static let windowDays = 60
  public let salesByType: [Int64: [ProductionStatisticsSale]]

  public static let empty = Self(salesByType: [:])

  public init(salesByType: [Int64: [ProductionStatisticsSale]]) {
    self.salesByType = salesByType
  }

  /// `nil` without an own sale in the window.
  public func averageUnitPrice(typeID: Int64, completedAt: Date) -> Double? {
    let end = completedAt.addingTimeInterval(Double(Self.windowDays) * 24 * 60 * 60)
    var value = 0.0
    var quantity = 0.0
    for sale in salesByType[typeID] ?? [] where sale.date >= completedAt && sale.date <= end {
      value += sale.unitPrice * Double(sale.quantity)
      quantity += Double(sale.quantity)
    }
    guard quantity > 0 else { return nil }
    let price = value / quantity
    return price.isFinite && price > 0 ? price : nil
  }

  /// Market sales from the wallet transactions and contract incomes
  /// (`contract_price`) of contracts whose included items are all one type.
  public static func build(
    transactions: [TradeWalletTransaction],
    journal: [TradeWalletJournalEntry],
    contractItems: [TradeWalletContractItem]
  ) -> Self {
    var sales: [Int64: [ProductionStatisticsSale]] = [:]
    for transaction in transactions
    where !transaction.isBuy && transaction.quantity > 0
      && transaction.unitPrice.isFinite && transaction.unitPrice > 0
    {
      sales[transaction.typeID, default: []].append(
        ProductionStatisticsSale(
          date: transaction.date, quantity: transaction.quantity,
          unitPrice: transaction.unitPrice))
    }
    var itemsByContract: [Int64: [TradeWalletContractItem]] = [:]
    for item in contractItems where item.isIncluded && item.quantity > 0 {
      itemsByContract[item.contractID, default: []].append(item)
    }
    var seenContracts = Set<Int64>()
    for entry in journal where entry.refType == "contract_price" {
      guard let contractID = entry.contextID, let amount = entry.amount,
        amount.isFinite, amount > 0, !seenContracts.contains(contractID),
        let items = itemsByContract[contractID], let typeID = items.first?.typeID,
        items.allSatisfy({ $0.typeID == typeID })
      else { continue }
      // One line per record ID; the same line may be stored for several
      // characters.
      var byRecord: [Int64: Int64] = [:]
      for item in items { byRecord[item.recordID] = item.quantity }
      let quantity = byRecord.values.reduce(0, +)
      guard quantity > 0 else { continue }
      seenContracts.insert(contractID)
      sales[typeID, default: []].append(
        ProductionStatisticsSale(
          date: entry.date, quantity: quantity, unitPrice: amount / Double(quantity)))
    }
    return Self(salesByType: sales)
  }
}
