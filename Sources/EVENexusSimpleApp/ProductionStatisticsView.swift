import EVENexusCore
import SwiftData
import SwiftUI

/// Stored industry job snapshot of one character, handed over idempotently
/// to the production statistics so jobs the last sync still knew are kept.
struct ProductionStatisticsStoredSnapshot: Sendable {
  let characterID: Int64
  let characterName: String
  let jobs: [ESIIndustryJobDTO]
  let capturedAt: Date

  /// Decodes the `dashboard.industry-jobs.<characterID>` settings of the
  /// stored characters; missing or unreadable snapshots are skipped.
  static func load(from modelContext: ModelContext) -> [Self] {
    guard let characters = try? modelContext.fetch(FetchDescriptor<StoredCharacter>())
    else { return [] }
    return characters.compactMap { character in
      guard
        let value = try? modelContext.appSettingValue(
          for: AppSettingKey.industryJobs(characterID: character.characterID)
        ),
        let data = Data(base64Encoded: value),
        let snapshot = try? JSONDecoder().decode(
          Sourced<[ESIIndustryJobDTO]>.self, from: data),
        let jobs = snapshot.value, !jobs.isEmpty
      else { return nil }
      return Self(
        characterID: character.characterID,
        characterName: character.characterName,
        jobs: jobs,
        capturedAt: snapshot.source.capturedAt
      )
    }
  }
}

/// ME and kind (original or copy) per blueprint item ID from the blueprint
/// snapshots of every stored character, for the valuation of a job.
struct ProductionStatisticsBlueprintInventory: Sendable {
  var materialEfficiency: [Int64: Int] = [:]
  var timeEfficiency: [Int64: Int] = [:]
  var kinds: [Int64: BlueprintCopyKind] = [:]
  var types: [Int64: Int64] = [:]
  /// Skills of the stored characters, for the expected invention cost.
  var capabilities: [Int64: CharacterCapabilitySnapshot] = [:]

  var efficiencies: [Int64: (materialEfficiency: Int, timeEfficiency: Int)] {
    materialEfficiency.reduce(into: [:]) { result, entry in
      result[entry.key] = (entry.value, timeEfficiency[entry.key] ?? 0)
    }
  }

  static func load(from modelContext: ModelContext) -> Self {
    var result = Self()
    guard let characters = try? modelContext.fetch(FetchDescriptor<StoredCharacter>())
    else { return result }
    for character in characters {
      if let data = character.capabilitySnapshot,
        let capability = try? JSONDecoder().decode(CharacterCapabilitySnapshot.self, from: data)
      {
        result.capabilities[character.characterID] = capability
      }
      guard let data = character.blueprintSnapshot,
        let snapshot = try? JSONDecoder().decode(
          Sourced<[OwnedBlueprintInstance]>.self, from: data)
      else { continue }
      for blueprint in snapshot.value ?? [] {
        result.materialEfficiency[blueprint.id] = blueprint.materialEfficiency
        result.timeEfficiency[blueprint.id] = blueprint.timeEfficiency
        result.kinds[blueprint.id] = blueprint.kind
        result.types[blueprint.id] = blueprint.blueprintTypeID
      }
    }
    return result
  }
}

/// "Production statistics" (owner order 28.11.2026): the items the
/// characters really produced according to ESI over all time. Only delivered
/// character industry jobs count, never planner data.
struct ProductionStatisticsView: View {
  @Environment(RuntimeState.self) private var runtime
  @Environment(\.modelContext) private var modelContext
  @Environment(\.locale) private var locale
  /// `nil`: all characters.
  @State private var characterID: Int64?
  @State private var period: ProductionStatisticsPeriod = .allTime
  /// Shown categories; all at the start (owner decision 28.11.2026).
  @State private var categories = Set(ProductionStatisticsCategory.allCases)
  /// Kept while the view lives, also when filters or data change.
  @State private var sortOrder = ProductionStatistics.defaultSortOrder
  @State private var result = ProductionStatisticsResult.empty
  @State private var characters: [ProductionStatisticsCharacter] = []
  @State private var didTakeOverStoredSnapshots = false

  private struct RebuildKey: Equatable {
    let revision: Int
    let characterID: Int64?
    let period: ProductionStatisticsPeriod
    let categories: Set<ProductionStatisticsCategory>
  }

  var body: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
      header
      controls
      status
      content
    }
    .padding(DesignTokens.spacingLG)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .navigationTitle(AppLocalization.text("Production statistics"))
    .task(id: runtime.industryJobHistoryRevision) { await load() }
    .task(
      id: RebuildKey(
        revision: runtime.productionStatisticsDataRevision,
        characterID: characterID,
        period: period,
        categories: categories
      )
    ) { rebuild() }
  }

  // MARK: Header and controls

  private var header: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text("Production statistics")
        .appFont(.largeTitle.bold())
        .nexusPageTitle()
      Text(
        "Items your characters really produced according to ESI: delivered character industry jobs only, no planner data. ESI returns completed jobs for about 90 days only; jobs completed before the first capture are missing."
      )
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private var controls: some View {
    HStack(spacing: DesignTokens.spacingMD) {
      Picker("Character", selection: $characterID) {
        Text("All characters").tag(Int64?.none)
        ForEach(characters) { character in
          Text(character.characterName).tag(Int64?.some(character.characterID))
        }
      }
      .fixedSize()
      .accessibilityIdentifier("production-statistics.character")
      // The picker owns the click, so the selected name gets its own copy
      // target.
      if let selected = characters.first(where: { $0.characterID == characterID }) {
        EVEEntityText(value: selected.characterName, font: .callout, lineLimit: 1)
      }
      Picker("Period", selection: $period) {
        ForEach(ProductionStatisticsPeriod.allCases) { period in
          Text(periodTitle(period)).tag(period)
        }
      }
      .pickerStyle(.segmented)
      // Natural width, so the label never wraps next to the segments.
      .fixedSize()
      .accessibilityIdentifier("production-statistics.period")
      categoryMenu
    }
  }

  /// Several categories at once, e.g. manufacturing and reactions together.
  private var categoryMenu: some View {
    Menu {
      ForEach(ProductionStatisticsCategory.allCases) { category in
        Toggle(categoryTitle(category), isOn: categoryBinding(category))
      }
      Divider()
      Button("Show all categories") {
        categories = Set(ProductionStatisticsCategory.allCases)
      }
      .disabled(categories.count == ProductionStatisticsCategory.allCases.count)
      Button("Manufacturing and reactions only") {
        categories = [.manufacturing, .reaction]
      }
    } label: {
      Text(categoryMenuTitle)
    }
    .fixedSize()
    .help(AppLocalization.text("Shown categories"))
    .accessibilityIdentifier("production-statistics.categories")
  }

  private var categoryMenuTitle: String {
    let all = ProductionStatisticsCategory.allCases
    if categories.count == all.count {
      return AppLocalization.text("All categories")
    }
    if categories.isEmpty {
      return AppLocalization.text("No category")
    }
    return all.filter { categories.contains($0) }.map(categoryTitle).joined(separator: ", ")
  }

  private func categoryBinding(_ category: ProductionStatisticsCategory) -> Binding<Bool> {
    Binding(
      get: { categories.contains(category) },
      set: { isOn in
        if isOn { categories.insert(category) } else { categories.remove(category) }
      }
    )
  }

  @ViewBuilder
  private var status: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      if runtime.productionStatisticsState == .ready {
        Text(
          AppLocalization.format(
            "Delivered jobs: %lld · rows: %lld",
            Int64(result.countedJobCount),
            Int64(result.rows.count)
          ) + " · "
            + AppLocalization.text("– unknown · — no product (research)")
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
        valueSummary
        grossProfitSummary
      }
      if let error = runtime.industryJobHistoryError {
        Label(AppLocalization.text(error), systemImage: "exclamationmark.triangle")
          .foregroundStyle(DesignTokens.caution)
      }
      if result.unknownActivityJobCount > 0 {
        Label(
          AppLocalization.format(
            "Delivered jobs with an unknown activity (not counted): %lld",
            Int64(result.unknownActivityJobCount)
          ),
          systemImage: "questionmark.circle"
        )
        .foregroundStyle(DesignTokens.caution)
      }
      if runtime.productionStatisticsState == .ready,
        !runtime.productionStatisticsHasOutputTable
      {
        Label(
          "The active SDE provides no output per run; manufacturing and reaction items stay unknown.",
          systemImage: "exclamationmark.triangle"
        )
        .foregroundStyle(DesignTokens.caution)
      }
    }
  }

  /// Rough total of the shown rows; only manufacturing and reactions have a
  /// value (owner decision 28.11.2026).
  @ViewBuilder
  private var valueSummary: some View {
    if result.rows.contains(where: { $0.category.hasMarketValue }) {
      VStack(alignment: .leading, spacing: 2) {
        Text(valueSummaryText)
          .appFont(.callout.weight(.semibold))
        Text(priceSourceText)
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
      if runtime.productionStatisticsMainHubPricesAt == nil,
        !runtime.isLoadingProductionStatisticsPrices
      {
        Label(
          "No market stock point for the Main Hub yet; values use the ESI average price.",
          systemImage: "exclamationmark.triangle"
        )
        .foregroundStyle(DesignTokens.caution)
      }
      if !runtime.productionStatisticsHasESIPrices,
        !runtime.isLoadingProductionStatisticsPrices
      {
        Label(
          "The ESI average prices could not be loaded; items without a Main Hub buy order stay without a value.",
          systemImage: "exclamationmark.triangle"
        )
        .foregroundStyle(DesignTokens.caution)
      }
    }
  }

  /// Rough gross profit at production time (owner decisions 28.11.2026).
  @ViewBuilder
  private var grossProfitSummary: some View {
    if result.rows.contains(where: { $0.category.hasMarketValue }) {
      Text(grossProfitSummaryText)
        .appFont(.callout.weight(.semibold))
        .foregroundStyle(result.totalGrossProfit < 0 ? DesignTokens.negative : DesignTokens.textPrimary)
      if let progress = runtime.productionStatisticsValuationProgress {
        Label(
          AppLocalization.format(
            "Valuing jobs: price series %lld of %lld", Int64(progress.done), Int64(progress.total)),
          systemImage: "hourglass"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }
      if let issue = runtime.productionStatisticsValuationIssue {
        Label(AppLocalization.text(issue), systemImage: "exclamationmark.triangle")
          .foregroundStyle(DesignTokens.caution)
      }
      if let issue = runtime.productionStatisticsBlueprintCopyIssue {
        Label(AppLocalization.text(issue), systemImage: "exclamationmark.triangle")
          .foregroundStyle(DesignTokens.caution)
      }
      if result.jobsWithoutStructureBonus > 0 {
        Label(
          AppLocalization.format(
            "Jobs without a configured structure for their facility (valued without structure or rig bonus): %lld",
            Int64(result.jobsWithoutStructureBonus)),
          systemImage: "exclamationmark.triangle"
        )
        .foregroundStyle(DesignTokens.caution)
      }
      if result.jobsWithoutBlueprintCopyOffers > 0 {
        Label(
          AppLocalization.format(
            "Jobs with a copy but no public contract offer (counted with 0 ISK): %lld",
            Int64(result.jobsWithoutBlueprintCopyOffers)),
          systemImage: "exclamationmark.triangle.fill"
        )
        .foregroundStyle(DesignTokens.caution)
      }
    }
  }

  private var grossProfitSummaryText: String {
    var parts = [
      AppLocalization.format(
        "Gross profit (market) ≈ %@ ISK",
        compactISK(result.totalGrossProfit, maximumFractionDigits: 1)
      )
    ]
    if result.rowsWithoutGrossProfit > 0 {
      parts.append(
        AppLocalization.format(
          "Rows without a gross profit: %lld", Int64(result.rowsWithoutGrossProfit)))
    }
    if result.jobsWithoutValuation > 0 {
      parts.append(
        AppLocalization.format(
          "Jobs without a valuation: %lld", Int64(result.jobsWithoutValuation)))
    }
    if result.jobsWithoutBlueprintCopyCost > 0 {
      parts.append(
        AppLocalization.format(
          "Jobs without BPC costs: %lld", Int64(result.jobsWithoutBlueprintCopyCost)))
    }
    if result.jobsWithOwnSalePrice > 0 {
      parts.append(
        AppLocalization.format(
          "Jobs with your own sale price: %lld", Int64(result.jobsWithOwnSalePrice)))
    }
    return parts.joined(separator: " · ")
  }

  private var valueSummaryText: String {
    var parts = [
      AppLocalization.format(
        "Total value ≈ %@ ISK",
        compactISK(result.totalValue, maximumFractionDigits: 1)
      )
    ]
    if result.rowsWithoutValue > 0 {
      parts.append(
        AppLocalization.format("Rows without a price: %lld", Int64(result.rowsWithoutValue)))
    }
    if result.rowsWithFallbackPrice > 0 {
      parts.append(
        AppLocalization.format(
          "Rows with the ESI average price (*): %lld", Int64(result.rowsWithFallbackPrice)))
    }
    return parts.joined(separator: " · ")
  }

  private var priceSourceText: String {
    var text = AppLocalization.text(
      "Rough order of magnitude, not a profit: produced items × highest buy price at the Main Hub today, without costs."
    )
    if let pricesAt = runtime.productionStatisticsMainHubPricesAt {
      text +=
        " "
        + AppLocalization.format(
          "Main Hub stock point %@.",
          pricesAt.formatted(date: .abbreviated, time: .shortened))
    }
    return text
  }

  @ViewBuilder
  private var content: some View {
    switch runtime.productionStatisticsState {
    case .notLoaded, .loading where runtime.productionStatisticsRecords.isEmpty:
      ProgressView("Loading production statistics…")
        .frame(maxWidth: .infinity, alignment: .center)
    case .failed:
      Label(
        AppLocalization.text(
          runtime.productionStatisticsError
            ?? "The production statistics could not be read. Stored jobs were not changed."
        ),
        systemImage: "exclamationmark.triangle"
      )
      .foregroundStyle(DesignTokens.caution)
    default:
      if categories.isEmpty {
        Label("Choose at least one category.", systemImage: "line.3.horizontal.decrease.circle")
          .foregroundStyle(DesignTokens.textSecondary)
      } else if result.rows.isEmpty {
        Label(
          "No delivered industry jobs in this selection yet. They are recorded with every character sync.",
          systemImage: "chart.bar.doc.horizontal"
        )
        .foregroundStyle(DesignTokens.textSecondary)
      } else {
        table
      }
    }
  }

  // MARK: Table

  private var table: some View {
    Table(result.rows.sorted(using: sortOrder), sortOrder: $sortOrder) {
      TableColumn(
        "Category", sortUsing: ProductionStatisticsComparator(column: .category)
      ) { row in
        Text(categoryTitle(row.category))
      }
      .width(min: 90, ideal: 105)
      TableColumn("Item", sortUsing: ProductionStatisticsComparator(column: .item)) { row in
        itemCell(row)
      }
      .width(min: 150, ideal: 180)
      numberColumn("Runs", .runs) { formatInteger($0.runs) }
      TableColumn(
        "Produced items", sortUsing: ProductionStatisticsComparator(column: .items)
      ) { row in
        itemsCell(row.items)
      }
      .width(min: 65, ideal: 78)
      TableColumn(
        "Value (approx.)", sortUsing: ProductionStatisticsComparator(column: .value)
      ) { row in
        valueCell(row.value)
      }
      .width(min: 65, ideal: 78)
      Group {
        amountColumn("Job costs", .jobCost) { $0.jobCost }
        TableColumn(
          "Material value", sortUsing: ProductionStatisticsComparator(column: .materialValue)
        ) { row in
          amountCell(row.materialValue, column: .materialValue, help: materialValueHelp(row))
        }
        .width(min: 65, ideal: 78)
        TableColumn(
          "BPC costs", sortUsing: ProductionStatisticsComparator(column: .blueprintCopyCost)
        ) { row in
          blueprintCopyCostCell(row)
        }
        .width(min: 65, ideal: 78)
        amountColumn("Gross profit (market)", .grossProfit) { $0.grossProfit }
        amountColumn("Gross profit (chain)", .chainGrossProfit) { $0.chainGrossProfit }
      }
      numberColumn("Job count", .jobs) { formatInteger(Int64($0.jobCount)) }
      TableColumn(
        "Last completed", sortUsing: ProductionStatisticsComparator(column: .lastCompleted)
      ) { row in
        // Date only so the column stays narrow; the time is in the tooltip
        // and the sort uses the exact time.
        Text(row.lastCompletedAt.formatted(date: .abbreviated, time: .omitted))
          .monospacedDigit()
          .frame(maxWidth: .infinity, alignment: .trailing)
          .help(row.lastCompletedAt.formatted(date: .complete, time: .shortened))
      }
      .width(min: 85, ideal: 95)
    }
    .accessibilityIdentifier("production-statistics.table")
  }

  private func numberColumn(
    _ title: LocalizedStringKey,
    _ column: ProductionStatisticsRow.Column,
    text: @escaping (ProductionStatisticsRow) -> String
  ) -> some TableColumnContent<ProductionStatisticsRow, ProductionStatisticsComparator> {
    TableColumn(title, sortUsing: ProductionStatisticsComparator(column: column)) { row in
      Text(text(row))
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
    .width(min: 48, ideal: 58)
  }

  @ViewBuilder
  private func itemCell(_ row: ProductionStatisticsRow) -> some View {
    if let name = row.name {
      EVEItemText(value: name, typeID: row.typeID, lineLimit: 1, iconSize: 18)
    } else {
      Text(AppLocalization.format("Unresolved type (ID %lld)", row.typeID))
        .foregroundStyle(DesignTokens.caution)
        .help(AppLocalization.text("The active SDE has no name for this type."))
    }
  }

  @ViewBuilder
  private func itemsCell(_ items: ProductionStatisticsItems) -> some View {
    switch items {
    case .count(let count):
      Text(formatInteger(count))
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .trailing)
    case .unknown:
      Text("–")
        .foregroundStyle(DesignTokens.caution)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .help(
          AppLocalization.text(
            "Unknown: the active SDE has no output per run for this blueprint, or ESI reported no successful runs."
          )
        )
    case .notApplicable:
      Text("—")
        .foregroundStyle(DesignTokens.textSecondary)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .help(AppLocalization.text("Research produces no item."))
    }
  }

  private func amountColumn(
    _ title: LocalizedStringKey,
    _ column: ProductionStatisticsRow.Column,
    amount: @escaping (ProductionStatisticsRow) -> ProductionStatisticsAmount
  ) -> some TableColumnContent<ProductionStatisticsRow, ProductionStatisticsComparator> {
    TableColumn(title, sortUsing: ProductionStatisticsComparator(column: column)) { row in
      amountCell(amount(row), column: column, help: rowAmountHelp(row, column: column))
    }
    .width(min: 65, ideal: 78)
  }

  @ViewBuilder
  private func amountCell(
    _ amount: ProductionStatisticsAmount,
    column: ProductionStatisticsRow.Column,
    help: String? = nil
  ) -> some View {
    switch amount {
    case .known(let value):
      Text((column == .jobCost ? "" : "≈ ") + compactISK(value, maximumFractionDigits: 1))
        .monospacedDigit()
        .foregroundStyle(
          (column == .grossProfit || column == .chainGrossProfit) && value < 0
            ? DesignTokens.negative : DesignTokens.textPrimary
        )
        .frame(maxWidth: .infinity, alignment: .trailing)
        .help(help ?? amountHelp(column))
    case .unknown:
      Text("–")
        .foregroundStyle(DesignTokens.caution)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .help(unknownAmountHelp(column))
    case .notApplicable:
      Text("—")
        .foregroundStyle(DesignTokens.textSecondary)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .help(
          AppLocalization.text(
            "Only manufacturing and reactions get a material value and a gross profit."
          )
        )
    }
  }

  @ViewBuilder
  private func blueprintCopyCostCell(_ row: ProductionStatisticsRow) -> some View {
    if row.jobsWithoutBlueprintCopyOffers > 0, row.blueprintCopyCost.amount != nil {
      HStack(spacing: 4) {
        Spacer(minLength: 0)
        Image(systemName: "exclamationmark.triangle.fill")
          .foregroundStyle(DesignTokens.caution)
        Text("≈ " + compactISK(row.blueprintCopyCost.amount, maximumFractionDigits: 1))
          .monospacedDigit()
      }
      .help(
        AppLocalization.format(
          "Jobs with a copy without any public contract offer, counted with 0 ISK: %lld",
          Int64(row.jobsWithoutBlueprintCopyOffers))
      )
    } else if case .notApplicable = row.blueprintCopyCost {
      Text("—")
        .foregroundStyle(DesignTokens.textSecondary)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .help(AppLocalization.text("Only manufacturing jobs use blueprint copies."))
    } else {
      amountCell(row.blueprintCopyCost, column: .blueprintCopyCost)
    }
  }

  /// Gross profits name how many jobs use the own sale price.
  private func rowAmountHelp(
    _ row: ProductionStatisticsRow,
    column: ProductionStatisticsRow.Column
  ) -> String? {
    guard column == .grossProfit || column == .chainGrossProfit,
      row.jobsWithOwnSalePrice > 0
    else { return nil }
    return amountHelp(column) + "\n"
      + AppLocalization.format(
        "Jobs with your own sale price: %lld of %lld",
        Int64(row.jobsWithOwnSalePrice), Int64(row.jobCount))
  }

  /// Market material value, plus the value at own production costs.
  private func materialValueHelp(_ row: ProductionStatisticsRow) -> String {
    var text = amountHelp(.materialValue)
    if let own = row.ownMaterialValue.amount {
      text += "\n" + AppLocalization.format(
        "With own production costs: ≈ %@ ISK", compactISK(own, maximumFractionDigits: 1))
    }
    return text
  }

  private func amountHelp(_ column: ProductionStatisticsRow.Column) -> String {
    switch column {
    case .chainGrossProfit:
      AppLocalization.text(
        "Like the market gross profit, but materials you produced yourself count at your own production costs (all your earlier own jobs of that material, including their materials, job and BPC costs). Not summed, because those materials have their own rows."
      )
    case .blueprintCopyCost:
      AppLocalization.text(
        "Jobs with a copy (or a blueprint no longer in the snapshots): expected cost per run of your own invention if you invent this blueprint, otherwise the average public contract price per run of single copies; × job runs. Originals cost nothing."
      )
    case .jobCost:
      AppLocalization.text("Installation fee plus facility tax of the jobs according to ESI.")
    case .materialValue:
      AppLocalization.text(
        "SDE materials with the blueprint's ME (otherwise the ME preset) and the structure and rig bonus of the configured structure of the job's facility, × volume-weighted ESI average of the Main Hub's region over the 30 days up to the start day."
      )
    default:
      AppLocalization.text(
        "Produced items × your own average sale price of the 60 days after completion (otherwise the frozen volume-weighted ESI average of the 30 days up to completion) − material value − job costs − BPC costs."
      )
    }
  }

  private func unknownAmountHelp(_ column: ProductionStatisticsRow.Column) -> String {
    switch column {
    case .jobCost:
      AppLocalization.text(
        "Unknown: ESI reported no job cost for at least one job (jobs stored before 28.11.2026)."
      )
    case .blueprintCopyCost:
      AppLocalization.text(
        "Unknown: the public contracts index is not complete and fresh yet."
      )
    default:
      AppLocalization.text(
        "Unknown: at least one job has no valuation yet, or a price or the job cost is missing."
      )
    }
  }

  @ViewBuilder
  private func valueCell(_ value: ProductionStatisticsValue) -> some View {
    switch value {
    case .estimated(let amount, let source):
      Text(
        "≈ " + compactISK(amount, maximumFractionDigits: 1)
          + (source == .esiAverage ? " *" : "")
      )
      .monospacedDigit()
      .foregroundStyle(
        source == .esiAverage ? DesignTokens.textSecondary : DesignTokens.textPrimary
      )
      .frame(maxWidth: .infinity, alignment: .trailing)
      .help(
        source == .esiAverage
          ? AppLocalization.text(
            "* No buy order at the Main Hub: valued with the ESI average price.")
          : AppLocalization.text("Produced items × highest buy price at the Main Hub.")
      )
    case .unknown:
      Text("–")
        .foregroundStyle(DesignTokens.caution)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .help(
          AppLocalization.text(
            "Unknown: no price at the Main Hub and from ESI, or the produced items are unknown."
          )
        )
    case .notApplicable:
      Text("—")
        .foregroundStyle(DesignTokens.textSecondary)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .help(
          AppLocalization.text(
            "Only manufacturing and reactions get a value; blueprint copies and research do not."
          )
        )
    }
  }

  // MARK: Loading

  private func load() async {
    let snapshots =
      didTakeOverStoredSnapshots
      ? [] : ProductionStatisticsStoredSnapshot.load(from: modelContext)
    didTakeOverStoredSnapshots = true
    await runtime.loadProductionStatistics(storedSnapshots: snapshots)
    await runtime.loadProductionStatisticsPrices()
    let blueprints = ProductionStatisticsBlueprintInventory.load(from: modelContext)
    // Blueprint copy costs first: own intermediate products need them before
    // a job that used them can be valued at own production costs.
    await runtime.valueProductionStatisticsBlueprintCopies(
      blueprintKinds: blueprints.kinds,
      blueprintEfficiencies: blueprints.efficiencies,
      blueprintTypes: blueprints.types,
      capabilities: blueprints.capabilities)
    await runtime.valueProductionStatisticsJobs(
      regionID: runtime.tradeLocation(for: .main)?.regionID,
      blueprintMaterialEfficiency: blueprints.materialEfficiency
    )
  }

  private func rebuild() {
    let records = runtime.productionStatisticsRecords
    characters = ProductionStatistics.characters(in: records)
    result = ProductionStatistics.result(
      records: records,
      outputTable: runtime.productionStatisticsOutputTable,
      names: runtime.productionStatisticsNames,
      prices: runtime.productionStatisticsPrices,
      valuations: runtime.productionStatisticsValuations,
      blueprintCopyCosts: runtime.productionStatisticsBlueprintCopyCosts,
      salePrices: runtime.productionStatisticsSalePrices,
      characterID: characterID,
      categories: categories,
      since: period.startDate(now: Date())
    )
  }

  // MARK: Texts

  private func categoryTitle(_ category: ProductionStatisticsCategory) -> String {
    switch category {
    case .manufacturing: AppLocalization.text("Manufacturing")
    case .reaction: AppLocalization.text("Reaction")
    case .invention: AppLocalization.text("Invention")
    case .copying: AppLocalization.text("Copying")
    case .materialResearch: AppLocalization.text("ME research")
    case .timeResearch: AppLocalization.text("TE research")
    }
  }

  private func periodTitle(_ period: ProductionStatisticsPeriod) -> String {
    switch period {
    case .allTime: AppLocalization.text("All time")
    case .last30Days: AppLocalization.text("Last 30 days")
    case .last90Days: AppLocalization.text("Last 90 days")
    case .last365Days: AppLocalization.text("Last 365 days")
    }
  }

  private func formatInteger(_ value: Int64) -> String {
    value.formatted(.number.locale(locale))
  }
}
