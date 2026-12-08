import AppKit
import EVENexusCore
import SwiftData
import SwiftUI

// Production overview from ESI jobs (PRODUKTIONSUEBERSICHT_ESI_PLAN E, P5):
// one row per ESI industry job with usage, costs, planned and real sales.
// Rows are computed in the core and only shown here; sorting and filtering
// run once per change, never per `body` (GESCHWINDIGKEIT T26).

/// The production workspace opens ESI jobs by default and recognizes saved archive selections.
enum ProductionBookMode: String, CaseIterable, Identifiable {
  case esiJobs
  case plannerArchive
  case statistics

  var id: Self { self }

  static let storageKey = "production-book.mode"
  static let defaultMode: Self = .esiJobs

  /// Only the former two-page picker wrote this preference.
  static func resolve(_ legacySelection: String?) -> Self {
    legacySelection == plannerArchive.rawValue ? .plannerArchive : defaultMode
  }

  var title: String {
    switch self {
    case .esiJobs: AppLocalization.text("ESI jobs")
    case .plannerArchive: AppLocalization.text("Planner archive")
    case .statistics: AppLocalization.text("Statistics")
    }
  }
}

enum ProductionJobOverviewText {
  static func status(_ status: ProductionJobStatus) -> String {
    switch status {
    case .running: AppLocalization.text("Running")
    case .paused: AppLocalization.text("Paused")
    case .ready: AppLocalization.text("Ready")
    case .delivered: AppLocalization.text("Delivered")
    }
  }

  static func usage(_ usage: ProductionJobUsage) -> String {
    switch usage {
    case .sale(.hub(let role)): AppLocalization.format("Sale at %@", TradeHubText.roleName(role))
    case .sale(.alliance): AppLocalization.text("Sale to alliance")
    case .furtherProduction: AppLocalization.text("Further production")
    case .consumption: AppLocalization.text("Consumption")
    case .unassigned: AppLocalization.text("Not set")
    }
  }

  static func kind(_ kind: ProductionJobKind) -> String {
    switch kind {
    case .manufacturing: AppLocalization.text("Manufacturing")
    case .reaction: AppLocalization.text("Reaction")
    case .invention: AppLocalization.text("Invention")
    case .copying: AppLocalization.text("Copying")
    }
  }

  /// Title of the job kind menu: all, none or the chosen kinds in rank order.
  static func kinds(_ kinds: Set<ProductionJobKind>) -> String {
    let all = ProductionJobKind.allCases
    if kinds.count == all.count { return AppLocalization.text("All categories") }
    if kinds.isEmpty { return AppLocalization.text("No category") }
    return all.filter(kinds.contains).map(kind).joined(separator: ", ")
  }

  static func filter(_ filter: ProductionJobOverviewFilter) -> String {
    switch filter {
    case .all: AppLocalization.text("All")
    case .sale: AppLocalization.text("Sale")
    case .furtherProduction: AppLocalization.text("Further production")
    case .consumption: AppLocalization.text("Consumption")
    case .unassigned: AppLocalization.text("Not set")
    case .running: AppLocalization.text("Running")
    }
  }

  static func period(_ period: ProductionStatisticsPeriod) -> String {
    switch period {
    case .allTime: AppLocalization.text("All time")
    case .last30Days: AppLocalization.text("Last 30 days")
    case .last90Days: AppLocalization.text("Last 90 days")
    case .last365Days: AppLocalization.text("Last 365 days")
    }
  }

  static func source(_ source: ProductionJobSaleSource) -> String {
    switch source {
    case .market: AppLocalization.text("Market")
    case .contract: AppLocalization.text("Contract")
    case .transfer: AppLocalization.text("ISK transfer")
    case .manual: AppLocalization.text("Entered by hand")
    }
  }

  static func issue(_ issue: ProductionSaleItemIssue) -> String {
    switch issue {
    case .contractItemsUnavailable: AppLocalization.text("Contract items not stored")
    case .contractHasSeveralItems: AppLocalization.text("Contract with several items")
    case .transferHasNoItem: AppLocalization.text("ISK transfer without item")
    }
  }

  static func logisticsIssue(_ issue: ProductionJobLogisticsIssue) -> String {
    switch issue {
    case .productionSystemUnknown:
      AppLocalization.text("The system of the facility is not known.")
    case .routeMissing:
      AppLocalization.text("No logistics route from the production system to the target hub.")
    case .quoteUnavailable:
      AppLocalization.text("The route lacks a volume, price or rate for this item.")
    }
  }

  /// Rounded ISK; `~` marks a provisional value of a job not delivered yet.
  static func money(_ value: Double, provisional: Bool = false) -> String {
    (provisional ? "~" : "") + compactISK(value, maximumFractionDigits: 2)
  }

  /// Sum of a card: without any known value it stays unknown, never 0.
  static func sum(_ value: Double, rows: Int, rowsWithoutValue: Int) -> String {
    rows > 0 && rowsWithoutValue >= rows
      ? "–" : compactISK(value, includesCurrency: true, maximumFractionDigits: 2)
  }

  static func exactMoney(_ value: Double) -> String {
    guard value.isFinite else { return "—" }
    return value.formatted(
      .currency(code: "ISK")
        .locale(AppLocalization.currentLanguage.locale)
        .precision(.fractionLength(0...2)))
  }

  static func count(_ value: Int64) -> String {
    value.formatted(.number.locale(AppLocalization.currentLanguage.locale))
  }

  static func percent(_ fraction: Double) -> String {
    fraction.formatted(
      .percent.precision(.fractionLength(0...2)).locale(AppLocalization.currentLanguage.locale))
  }

  // MARK: Open sell orders (SELL_ORDER_ZUORDNUNG_PLAN O5)

  /// Tooltip of „Gelistet“: the average order price and every order with
  /// its units.
  static func listedHelp(_ row: ProductionJobOverviewRow) -> String {
    switch row.listedUnits {
    case .notApplicable:
      return ""
    case .unknown:
      return AppLocalization.text(
        "Unknown: no character has usable market orders. Refresh the orders with a character sync.")
    case .known(let units):
      guard units > 0 else {
        return AppLocalization.text("No open units of this row are in an open sell order.")
      }
      let gross = row.listings.reduce(0.0) { $0 + $1.order.price * Double($1.quantity) }
      var lines = [
        AppLocalization.format("Average order price: %@", exactMoney(gross / Double(units)))
      ]
      for listing in row.listings {
        lines.append(
          AppLocalization.format(
            "%@ · %@: %@ × %@",
            listing.order.characterName.isEmpty
              ? AppLocalization.text("Unknown character") : listing.order.characterName,
            listing.order.locationName ?? AppLocalization.text("Unresolved location"),
            count(listing.quantity),
            exactMoney(listing.order.price)))
      }
      if let capturedAt = row.listings.compactMap(\.order.capturedAt).min() {
        lines.append(
          AppLocalization.format(
            "Orders retrieved: %@", capturedAt.formatted(date: .abbreviated, time: .shortened)))
      }
      return lines.joined(separator: "\n")
    }
  }

  /// Tooltip of „Prog. Gewinn“: realized, listed and planned proceeds and
  /// the production cost; `nil` while the profit is not known.
  static func projectedProfitHelp(_ row: ProductionJobOverviewRow) -> String? {
    guard let profit = row.projectedProfit.amount,
      let cost = row.productionCost.amount,
      let realized = row.realizedNet.amount
    else { return nil }
    let listed = row.listedNet.amount ?? 0
    let listedUnits = row.listedUnits.value ?? 0
    let restUnits = max(0, (row.openUnits ?? 0) - listedUnits)
    let rest = profit + cost - realized - listed
    var lines = [AppLocalization.format("Realized net: %@", exactMoney(realized))]
    if listedUnits > 0 {
      lines.append(
        AppLocalization.format(
          "Listed: %@ units at their order prices, net %@", count(listedUnits),
          exactMoney(listed)))
    }
    if restUnits > 0 {
      lines.append(
        AppLocalization.format(
          "Rest: %@ units at the planned price, net %@", count(restUnits), exactMoney(rest)))
    }
    lines.append(AppLocalization.format("Production cost: %@", exactMoney(cost)))
    return lines.joined(separator: "\n")
  }

  /// Characters whose open orders are missing or incomplete; `nil` when
  /// every character delivered its orders.
  static func missingOrdersNotice(
    _ states: [CharacterMarketOrderOverview.CharacterStatus]
  ) -> String? {
    let missing = states.filter {
      switch $0.state {
      case .fresh, .stale: false
      case .partial, .forbidden, .unavailable: true
      }
    }
    guard !missing.isEmpty else { return nil }
    let names = missing.map(\.characterName).joined(separator: ", ")
    if missing.count == states.count {
      return AppLocalization.format(
        "No usable market orders for %@: “Listed” stays unknown and every open unit counts at the planned price.",
        names)
    }
    return AppLocalization.format(
      "Market orders missing or incomplete for %@: “Listed” can be too low.", names)
  }

  /// Parts of the sale values a tooltip breaks down.
  enum SalePart {
    case gross
    case tax
    case broker
  }

  /// Tooltip of „Verkauf ges.“, „Steuer“ and „Broker“ once units are sold:
  /// the sold units as paid according to the wallet, the open units at the
  /// planned values (owner decision 05.12.2026); `nil` without a sale.
  static func saleSplitHelp(_ row: ProductionJobOverviewRow, _ part: SalePart) -> String? {
    guard let split = row.saleSplit, split.soldUnits > 0 else { return nil }
    let sold: Double?
    let planned: Double?
    switch part {
    case .gross: (sold, planned) = (split.soldGross, split.plannedGross)
    case .tax: (sold, planned) = (split.soldTax, split.plannedTax)
    case .broker: (sold, planned) = (split.soldBroker, split.plannedBroker)
    }
    var lines = [
      AppLocalization.format(
        "Sold: %@ units, %@ according to the wallet", count(split.soldUnits),
        sold.map(exactMoney) ?? "–")
    ]
    if let open = split.openUnits, open > 0 {
      lines.append(
        AppLocalization.format(
          "Open: %@ units at the planned values, %@", count(open),
          planned.map(exactMoney) ?? "–"))
    }
    return lines.joined(separator: "\n")
  }

  /// Where the fee rate of an alliance row comes from.
  static func allianceFeeHelp(_ row: ProductionJobOverviewRow) -> String? {
    guard let source = row.allianceFeeSource, let rate = row.salesTaxRate else { return nil }
    let rateText = percent(rate)
    switch source {
    case .manual:
      return AppLocalization.format("Alliance fee %@, entered by hand.", rateText)
    case .publicContract:
      return AppLocalization.format(
        "Alliance fee %@: confirmed public contract fee of the Home Hub.", rateText)
    case .assumption:
      return AppLocalization.format(
        "Alliance fee %@: the Home Hub has no confirmed public contract fee.", rateText)
    }
  }

  /// Usage text with its origin: a suggestion or a usage from an order.
  static func usageLabel(_ choice: ProductionJobUsageChoice) -> String {
    let text = usage(choice.usage)
    switch choice.source {
    case .manual: return text
    case .sellOrder: return AppLocalization.format("%@ (from order)", text)
    case .suggestion: return AppLocalization.format("%@ (suggestion)", text)
    }
  }
}

/// Start date of the overview: a day in the user's calendar stored as
/// 00:00 UTC of that day (the default 20.11.2026 is 00:00 UTC).
enum ProductionJobOverviewDates {
  static func utcDay(fromLocal date: Date) -> Date {
    let local = Calendar.current.dateComponents([.year, .month, .day], from: date)
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    return utc.date(from: local) ?? date
  }

  static func localDate(forUTCDay date: Date) -> Date {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    var components = utc.dateComponents([.year, .month, .day], from: date)
    components.hour = 12
    return Calendar.current.date(from: components) ?? date
  }
}

/// Rows a bulk action changes: selected and visible, in table order
/// (plan C2: a hidden row never changes).
enum ProductionJobOverviewBulk {
  static func targetIDs(selection: Set<Int64>, visibleRowIDs: [Int64]) -> [Int64] {
    visibleRowIDs.filter(selection.contains)
  }
}

/// A click-to-edit value of a row.
struct ProductionJobEditField: Hashable {
  enum Kind: CaseIterable, Hashable {
    case plannedPrice
    case logistics
    case allianceFee

    /// The column the field is shown in; the alliance fee sits in the tax
    /// column.
    var column: ProductionJobOverviewColumn {
      switch self {
      case .plannedPrice: .plannedPrice
      case .logistics: .logistics
      case .allianceFee: .salesTax
      }
    }
  }

  let jobID: Int64
  let kind: Kind
}

struct ProductionJobOverviewView: View {
  /// Owner decision 04.12.2026: date, newest first.
  static let defaultSort = AppTableSortDescriptor(
    column: ProductionJobOverviewColumn.date, direction: .descending)

  @Environment(RuntimeState.self) private var runtime
  @Environment(\.modelContext) private var modelContext
  @State private var characterID: Int64?
  @State private var period: ProductionStatisticsPeriod = .allTime
  @State private var filter: ProductionJobOverviewFilter = .all
  /// Shown job kinds; all at the start, like the production statistics.
  @State private var kinds = Set(ProductionJobKind.allCases)
  /// Quick item filter (owner decision 07.12.2026): narrows the jobs, the
  /// unassigned sales and the cards; empty at the start.
  @State private var itemQuery = ""
  /// Kept while the view lives, also when filters or data change.
  @State private var sort = Self.defaultSort
  @State private var displayedRows: [ProductionJobOverviewRow] = []
  /// Shown rows split into open and completed (owner decision 05.12.2026).
  @State private var openRows: [ProductionJobOverviewRow] = []
  @State private var completedRows: [ProductionJobOverviewRow] = []
  /// The group „Abgeschlossen“ starts collapsed.
  @State private var showsCompleted = false
  /// Shown column groups, kept across launches (owner decision 05.12.2026).
  @AppStorage(ProductionJobOverviewColumnGroup.storageKey)
  private var columnGroupsText = ProductionJobOverviewColumnGroup.defaultStorageValue
  /// „Nur notwendige Spalten“ (owner decision 07.12.2026): replaces the
  /// column groups while on, kept across launches.
  @AppStorage(ProductionJobOverviewLayout.necessaryColumnsStorageKey)
  private var showsNecessaryColumns = false
  @State private var summary: ProductionJobOverviewSummary?
  @State private var characters: [CharacterOption] = []
  @State private var selection = Set<Int64>()
  @State private var selectionAnchor: Int64?
  @State private var isApplying = false
  @State private var message: String?
  @State private var editing: ProductionJobEditField?
  @State private var editText = ""
  @State private var editInitialText = ""
  @State private var salesPopoverJobID: Int64?
  @State private var assigningSaleID: String?
  @State private var didTakeOverStoredSnapshots = false
  @State private var isRefreshing = false
  @State private var context: ProductionJobOverviewContext?
  /// Measured width of each table; the columns fill it (owner decision
  /// 07.12.2026). Unknown until the first layout pass.
  @State private var tableWidths: [ProductionJobOverviewTablePart: CGFloat] = [:]

  struct CharacterOption: Identifiable, Hashable {
    let id: Int64
    let name: String
  }

  var body: some View {
    ScrollView(.vertical) {
      VStack(alignment: .leading, spacing: DesignTokens.spacingLG) {
        header
        notices
        controls
        cards
        unassignedPanel
        content
        footnotes
      }
      .padding(DesignTokens.spacingLG)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .navigationTitle(AppLocalization.text("Production Overview"))
    .task { await refresh() }
    .onChange(of: runtime.productionJobOverviewRevision) { _, _ in rebuild() }
    .onChange(of: runtime.productionJobDataRevision) { _, _ in
      Task { await reload() }
    }
    .onChange(of: runtime.industryJobHistoryRevision) { _, _ in
      Task { await refresh() }
    }
    .onChange(of: characterID) { _, _ in filterChanged() }
    .onChange(of: period) { _, _ in filterChanged() }
    .onChange(of: filter) { _, _ in filterChanged() }
    .onChange(of: kinds) { _, _ in filterChanged() }
    .onChange(of: itemQuery) { _, _ in filterChanged() }
    .onChange(of: sort) { _, _ in rebuild() }
    .onChange(of: columns) { _, _ in columnsChanged() }
    .onChange(of: showsCompleted) { _, isShown in
      // Collapsed rows are hidden: a bulk action must never change them.
      if !isShown { selection.subtract(completedRows.map(\.jobID)) }
    }
  }

  // MARK: Header and notices

  private var header: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text("Production Overview")
        .appFont(.largeTitle.bold())
        .foregroundStyle(DesignTokens.textPrimary)
        .nexusPageTitle()
      Text(
        "One row per industry job of your characters according to ESI. Choose for every product whether it is for sale, further production or consumption; sales are taken over from the wallet."
      )
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  @ViewBuilder
  private var notices: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      if let error = runtime.productionJobOverviewError {
        Label(error.localizedUI, systemImage: "exclamationmark.triangle.fill")
          .foregroundStyle(DesignTokens.negative)
      }
      if let error = runtime.productionJobOverviewChangeError {
        Label(error.localizedUI, systemImage: "exclamationmark.triangle.fill")
          .foregroundStyle(DesignTokens.negative)
      }
      if let issue = runtime.productionSalesPassIssue {
        Label(issue.localizedUI, systemImage: "pause.circle")
          .foregroundStyle(DesignTokens.textSecondary)
      }
      if let notice = ProductionJobOverviewText.missingOrdersNotice(
        runtime.productionOpenOrderStates)
      {
        Label(notice, systemImage: "tray.and.arrow.up")
          .foregroundStyle(DesignTokens.caution)
      }
      if let issue = runtime.productionStatisticsValuationIssue {
        Label(issue.localizedUI, systemImage: "info.circle")
          .foregroundStyle(DesignTokens.textSecondary)
      }
      if let issue = runtime.productionStatisticsBlueprintCopyIssue {
        Label(issue.localizedUI, systemImage: "info.circle")
          .foregroundStyle(DesignTokens.textSecondary)
      }
      if isRefreshing || runtime.isValuingProductionStatistics {
        HStack(spacing: DesignTokens.spacingXS) {
          ProgressView().controlSize(.small)
          Text("Updating valuations…")
            .foregroundStyle(DesignTokens.textSecondary)
        }
      }
    }
    .appFont(.callout)
  }

  // MARK: Filters

  /// The controls wrap into as many rows as the window needs (owner request
  /// 07.12.2026), so no control forces the window wider than the screen.
  private var controls: some View {
    WrappingRowLayout {
      filterControls
      startDateControls
    }
  }

  @ViewBuilder
  private var filterControls: some View {
    itemSearchField
    HStack(spacing: DesignTokens.spacingSM) {
      Picker("Character", selection: $characterID) {
        Text("All characters").tag(Int64?.none)
        ForEach(characters) { character in
          Text(verbatim: character.name).tag(Int64?.some(character.id))
        }
      }
      .fixedSize()
      .accessibilityIdentifier("production-jobs.character")
      // The picker owns the click, so the selected name gets its own copy
      // target.
      if let selected = characters.first(where: { $0.id == characterID }) {
        EVEEntityText(value: selected.name, font: .callout, lineLimit: 1)
      }
    }
    .fixedSize()
    Picker("Period", selection: $period) {
      ForEach(ProductionStatisticsPeriod.allCases) { period in
        Text(verbatim: ProductionJobOverviewText.period(period)).tag(period)
      }
    }
    .pickerStyle(.segmented)
    .fixedSize()
    .accessibilityIdentifier("production-jobs.period")
    kindMenu
    HStack(spacing: DesignTokens.spacingMD) {
      columnMenu
      necessaryColumnsSwitch
    }
    .fixedSize()
    Picker("Show", selection: $filter) {
      ForEach(ProductionJobOverviewFilter.allCases) { filter in
        Text(verbatim: ProductionJobOverviewText.filter(filter)).tag(filter)
      }
    }
    .fixedSize()
    .accessibilityIdentifier("production-jobs.filter")
  }

  /// The start date and its reset stay together when the controls wrap.
  private var startDateControls: some View {
    HStack(spacing: DesignTokens.spacingMD) {
      DatePicker(
        "Jobs from",
        selection: Binding(
          get: {
            ProductionJobOverviewDates.localDate(forUTCDay: runtime.productionJobOverviewStartDate)
          },
          set: { date in
            setStartDate(ProductionJobOverviewDates.utcDay(fromLocal: date))
          }
        ),
        displayedComponents: .date
      )
      .fixedSize()
      .help(
        AppLocalization.text(
          "Jobs started before this day stay stored but are not shown and take no sales.")
      )
      .accessibilityIdentifier("production-jobs.start-date")
      Button("Default start") { setStartDate(nil) }
        .disabled(runtime.productionJobOverviewStartDate == ProductionJobOverview.defaultStartDate)
        .fixedSize()
    }
    .fixedSize()
  }

  /// Part of an item name; narrows the jobs, the unassigned sales and the
  /// cards.
  private var itemSearchField: some View {
    HStack(spacing: DesignTokens.spacingXS) {
      Image(systemName: "magnifyingglass")
        .foregroundStyle(DesignTokens.textSecondary)
      TextField("Filter items", text: $itemQuery)
        .textFieldStyle(.roundedBorder)
        .frame(width: 200)
        .help(
          AppLocalization.text(
            "Shows only jobs and unassigned sales whose item name contains this text. The cards follow the filter."
          )
        )
        .accessibilityIdentifier("production-jobs.item-search")
      if !itemQuery.isEmpty {
        Button {
          itemQuery = ""
        } label: {
          Image(systemName: "xmark.circle.fill")
        }
        .buttonStyle(.borderless)
        .help(AppLocalization.text("Clear item search"))
        .accessibilityIdentifier("production-jobs.item-search.clear")
      }
    }
    .fixedSize()
  }

  /// Several job kinds at once, like the categories of the production
  /// statistics; the kinds narrow the table and the cards.
  private var kindMenu: some View {
    Menu {
      ForEach(ProductionJobKind.allCases) { kind in
        Toggle(ProductionJobOverviewText.kind(kind), isOn: kindBinding(kind))
      }
      Divider()
      Button("Show all categories") { kinds = Set(ProductionJobKind.allCases) }
        .disabled(kinds.count == ProductionJobKind.allCases.count)
      Button("Manufacturing and reactions only") { kinds = [.manufacturing, .reaction] }
    } label: {
      Text(verbatim: ProductionJobOverviewText.kinds(kinds))
    }
    .fixedSize()
    .help(AppLocalization.text("Shown categories"))
    .accessibilityIdentifier("production-jobs.kinds")
  }

  // MARK: Columns

  private var columnGroups: Set<ProductionJobOverviewColumnGroup> {
    ProductionJobOverviewColumnGroup.decode(columnGroupsText)
  }

  /// Shown columns: the necessary ones for the measured width while the
  /// switch is on, otherwise the fixed ones and the chosen groups.
  private var columns: [ProductionJobOverviewColumn] {
    showsNecessaryColumns
      ? ProductionJobOverviewLayout.necessaryColumns(available: shownTableWidth)
      : ProductionJobOverviewLayout.columns(groups: columnGroups)
  }

  /// Narrowest measured width of the shown tables; both use the same
  /// columns. `nil` before the first layout pass.
  private var shownTableWidth: CGFloat? {
    var parts: [ProductionJobOverviewTablePart] = []
    if !openRows.isEmpty { parts.append(.open) }
    if showsCompleted, !completedRows.isEmpty { parts.append(.completed) }
    return parts.compactMap { tableWidths[$0] }.filter { $0 > 0 }.min()
  }

  /// Necessary columns the table width hides; empty without the switch.
  private var columnsHiddenByWidth: [ProductionJobOverviewColumn] {
    guard showsNecessaryColumns else { return [] }
    let shown = Set(columns)
    return ProductionJobOverviewLayout.necessaryColumns.filter { !shown.contains($0) }
  }

  /// Only the columns needed to set the usage, without sideways scrolling
  /// (owner request 07.12.2026).
  private var necessaryColumnsSwitch: some View {
    Toggle("Only necessary columns", isOn: $showsNecessaryColumns)
      .toggleStyle(.switch)
      .controlSize(.small)
      .fixedSize()
      .help(
        AppLocalization.text(
          "Shows only end, status, product, usage, units, sale/unit, listed, sold and projected profit, without scrolling sideways. In a narrow window projected profit, sale/unit, end, sold, listed and status give way in this order."
        )
      )
      .accessibilityIdentifier("production-jobs.necessary-columns")
  }

  /// Column groups like the categories of the production statistics; the
  /// other columns are always shown.
  private var columnMenu: some View {
    let groups = columnGroups
    return Menu {
      ForEach(ProductionJobOverviewColumnGroup.allCases) { group in
        Toggle(group.title, isOn: columnGroupBinding(group))
      }
      Divider()
      Button("Show all columns") {
        columnGroupsText = ProductionJobOverviewColumnGroup.encode(
          Set(ProductionJobOverviewColumnGroup.allCases))
      }
      .disabled(groups.count == ProductionJobOverviewColumnGroup.allCases.count)
      Button("Compact columns (default)") {
        columnGroupsText = ProductionJobOverviewColumnGroup.defaultStorageValue
      }
      .disabled(groups == ProductionJobOverviewColumnGroup.defaultGroups)
    } label: {
      Text("Columns")
    }
    .fixedSize()
    .disabled(showsNecessaryColumns)
    .help(
      AppLocalization.text(
        "Shown column groups. Start, end, status, product, units, production cost, cost per unit, sale per unit, listed, sold, profits and usage are always shown."
      ))
    .accessibilityIdentifier("production-jobs.columns")
  }

  private func columnGroupBinding(_ group: ProductionJobOverviewColumnGroup) -> Binding<Bool> {
    Binding(
      get: { columnGroups.contains(group) },
      set: { isOn in
        var groups = columnGroups
        if isOn { groups.insert(group) } else { groups.remove(group) }
        columnGroupsText = ProductionJobOverviewColumnGroup.encode(groups)
      }
    )
  }

  /// A hidden column keeps no open edit and no sort: the edit is stored,
  /// the sort returns to the default (newest first).
  private func columnsChanged() {
    let shown = columns
    if let editing, !shown.contains(editing.kind.column) { commit(editing) }
    if !shown.contains(sort.column) { sort = Self.defaultSort }
  }

  private func kindBinding(_ kind: ProductionJobKind) -> Binding<Bool> {
    Binding(
      get: { kinds.contains(kind) },
      set: { isOn in
        if isOn { kinds.insert(kind) } else { kinds.remove(kind) }
      }
    )
  }

  // MARK: Cards

  private var cards: some View {
    LazyVGrid(
      columns: [GridItem(.adaptive(minimum: 170), spacing: DesignTokens.spacingMD, alignment: .top)],
      spacing: DesignTokens.spacingMD
    ) {
      card(
        "Productions",
        value: summary.map { ProductionJobOverviewText.count(Int64($0.productionCount)) } ?? "…",
        note: summary.flatMap {
          $0.runningSaleRows > 0
            ? AppLocalization.format("+ %lld running", Int64($0.runningSaleRows)) : nil
        })
      card(
        "Units",
        value: summary.map { ProductionJobOverviewText.count($0.units) } ?? "…",
        note: summary.flatMap { withoutValue($0.rowsWithoutUnits) })
      card(
        "Projected profit",
        value: summary.map {
          ProductionJobOverviewText.sum(
            $0.projectedProfit, rows: $0.productionCount,
            rowsWithoutValue: $0.rowsWithoutProjectedProfit)
        } ?? "…",
        exact: summary?.projectedProfit,
        note: summary.flatMap { withoutValue($0.rowsWithoutProjectedProfit) })
      card(
        "Real profit",
        value: summary.map {
          ProductionJobOverviewText.sum(
            $0.realProfit, rows: $0.productionCount, rowsWithoutValue: $0.rowsWithoutRealProfit)
        } ?? "…",
        exact: summary?.realProfit,
        note: summary.flatMap { withoutValue($0.rowsWithoutRealProfit) })
    }
    .help(
      AppLocalization.text(
        "Delivered rows with a sale usage in the chosen character, period, categories and item filter, independent of “Show”."
      ))
  }

  private func withoutValue(_ count: Int) -> String? {
    count > 0 ? AppLocalization.format("%lld without value", Int64(count)) : nil
  }

  private func card(
    _ title: LocalizedStringKey, value: String, exact: Double? = nil, note: String?
  ) -> some View {
    Panel(title: title) {
      VStack(alignment: .trailing, spacing: 2) {
        Text(verbatim: value)
          .appFont(.title3.monospacedDigit())
          .foregroundStyle(DesignTokens.highlight)
          .help(exact.map(ProductionJobOverviewText.exactMoney) ?? value)
        if let note {
          Text(verbatim: note)
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      .frame(maxWidth: .infinity, alignment: .trailing)
    }
  }

  // MARK: Unassigned sales

  @ViewBuilder
  private var unassignedPanel: some View {
    let sales = runtime.productionUnassignedSales.filter {
      ProductionJobOverview.itemMatches(itemName(of: $0), query: itemQuery)
    }
    if !sales.isEmpty {
      let open = sales.filter { !$0.isExcluded }
      let excluded = sales.filter(\.isExcluded)
      Panel(title: "Unassigned sales") {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          Text(
            "Wallet sales of produced items that no production row took automatically. Assign them by hand, or mark them as no production."
          )
          .appFont(.callout)
          .foregroundStyle(DesignTokens.textSecondary)
          ForEach(open) { sale in unassignedRow(sale) }
          if !excluded.isEmpty {
            DisclosureGroup(
              AppLocalization.format(
                "Excluded from the automatic assignment: %lld", Int64(excluded.count))
            ) {
              VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
                ForEach(excluded) { sale in unassignedRow(sale) }
              }
            }
          }
        }
      }
    }
  }

  /// Three blocks that wrap in a narrow window (owner request 07.12.2026):
  /// sale, origin and actions. In a wide window they form one line with the
  /// fixed widths, so the rows stay aligned.
  private func unassignedRow(_ sale: ProductionUnassignedSale) -> some View {
    WrappingRowLayout(lineSpacing: DesignTokens.spacingXS) {
      HStack(spacing: DesignTokens.spacingMD) {
        Text(sale.date.formatted(date: .abbreviated, time: .shortened))
          .frame(width: 130, alignment: .leading)
        Group {
          if let typeID = sale.typeID, let name = runtime.productionStatisticsNames[typeID] {
            EVEItemText(value: name, typeID: typeID, font: .callout, lineLimit: 1, iconSize: 18)
          } else if let issue = sale.issue {
            Text(verbatim: ProductionJobOverviewText.issue(issue))
              .foregroundStyle(DesignTokens.textSecondary)
          } else {
            Text("Unresolved item").foregroundStyle(DesignTokens.textSecondary)
          }
        }
        .frame(width: 220, alignment: .leading)
        Text(verbatim: amountText(sale))
          .monospacedDigit()
          .frame(width: 220, alignment: .leading)
      }
      HStack(spacing: DesignTokens.spacingMD) {
        Text(verbatim: sourceText(sale))
          .foregroundStyle(DesignTokens.textSecondary)
          .frame(width: 200, alignment: .leading)
        Group {
          if let name = characterName(sale.reference.characterID) {
            EVEEntityText(value: name, font: .callout, lineLimit: 1)
          } else {
            Text(verbatim: "–").foregroundStyle(DesignTokens.textSecondary)
          }
        }
        .frame(width: 160, alignment: .leading)
      }
      unassignedActions(sale)
    }
    .appFont(.callout)
  }

  private func unassignedActions(_ sale: ProductionUnassignedSale) -> some View {
    let candidates = assignmentCandidates(for: sale)
    return HStack(spacing: DesignTokens.spacingMD) {
      Button("Assign…") { assigningSaleID = sale.id }
        .disabled(candidates.isEmpty || isApplying)
        .help(
          candidates.isEmpty
            ? AppLocalization.text("No delivered row with a sale usage and open units fits this sale.")
            : AppLocalization.text("Assign this sale to a production row by hand.")
        )
        .popover(
          isPresented: Binding(
            get: { assigningSaleID == sale.id },
            set: { if !$0 { assigningSaleID = nil } }
          )
        ) {
          ProductionSaleAssignPopover(
            sale: sale,
            candidates: candidates,
            names: runtime.productionStatisticsNames
          ) { jobID, quantity in
            assigningSaleID = nil
            perform { context in
              await runtime.assignProductionSale(
                sale, toJobID: jobID, quantity: quantity, context: context)
            }
          }
        }
      if !sale.isExcluded {
        Button("No production") {
          perform { context in
            await runtime.excludeProductionSale(sale.reference, context: context)
          }
        }
        .disabled(isApplying)
        .help(
          AppLocalization.text(
            "This sale does not belong to a production; it takes part in no automatic assignment."
          ))
      }
    }
    .fixedSize()
  }

  /// The resolved name the row shows; `nil` for an unresolved item or a
  /// contract with several items, which the item filter then hides.
  private func itemName(of sale: ProductionUnassignedSale) -> String? {
    sale.typeID.flatMap { runtime.productionStatisticsNames[$0] }
  }

  private func assignmentCandidates(for sale: ProductionUnassignedSale) -> [ProductionJobOverviewRow] {
    runtime.productionJobOverviewRows.filter { row in
      row.status.isDelivered && row.usage.usage.isSale && (row.openUnits ?? 0) > 0
        && (sale.typeID.map { $0 == row.typeID } ?? true)
    }.sorted { $0.date != $1.date ? $0.date < $1.date : $0.jobID < $1.jobID }
  }

  private func amountText(_ sale: ProductionUnassignedSale) -> String {
    if let remaining = sale.remainingQuantity, let total = sale.totalQuantity {
      let price = sale.unitPrice.map { compactISK($0) }
        ?? sale.totalAmount.map { compactISK($0 / Double(max(total, 1))) } ?? "—"
      return AppLocalization.format(
        "%@ of %@ × %@ ISK",
        ProductionJobOverviewText.count(remaining), ProductionJobOverviewText.count(total), price)
    }
    return sale.totalAmount.map { compactISK($0, includesCurrency: true) } ?? "—"
  }

  private func sourceText(_ sale: ProductionUnassignedSale) -> String {
    var text = ProductionJobOverviewText.source(sale.reference.source)
    if let role = sale.hubRoles.first {
      text = AppLocalization.format("%@ · %@", text, TradeHubText.roleName(role))
    }
    if !sale.senderKnown {
      text = AppLocalization.format("%@ · %@", text, AppLocalization.text("Sender unknown"))
    }
    return text
  }

  private func characterName(_ id: Int64) -> String? {
    runtime.tradeWalletStatuses.first { $0.characterID == id }?.characterName
      ?? characters.first { $0.id == id }?.name
  }

  // MARK: Table

  @ViewBuilder
  private var content: some View {
    let isEmpty = runtime.productionJobOverviewRows.isEmpty
    switch runtime.productionJobOverviewState {
    case .notLoaded, .loading where isEmpty:
      ProgressView("Loading production overview…")
        .frame(maxWidth: .infinity, minHeight: 160)
    case .failed where isEmpty:
      AppUnavailableView(
        "Production overview unavailable",
        systemImage: "books.vertical",
        description: Text("The industry jobs or the trade logbook could not be read.")
      )
    default:
      if kinds.isEmpty {
        Label("Choose at least one category.", systemImage: "line.3.horizontal.decrease.circle")
          .foregroundStyle(DesignTokens.textSecondary)
      } else if displayedRows.isEmpty,
        !itemQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      {
        AppUnavailableView(
          "No matching items",
          systemImage: "magnifyingglass",
          description: Text(
            AppLocalization.format(
              "No job in this selection has an item name containing “%@”.",
              itemQuery.trimmingCharacters(in: .whitespacesAndNewlines))
          )
        )
        .frame(maxWidth: .infinity, minHeight: 200)
      } else if displayedRows.isEmpty {
        AppUnavailableView(
          "No industry jobs in this selection",
          systemImage: "books.vertical",
          description: Text(
            "Jobs are recorded with every character sync. Only jobs started on or after the start date are shown."
          )
        )
        .frame(maxWidth: .infinity, minHeight: 200)
      } else {
        let columns = self.columns
        let orderedIDs = visibleRowIDs
        Panel(title: "Industry jobs") {
          VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
            selectionBar(orderedIDs)
            hiddenColumnsNote
            if openRows.isEmpty {
              Label(
                "Every job in this selection is completed.", systemImage: "checkmark.circle"
              )
              .foregroundStyle(DesignTokens.textSecondary)
            } else {
              table(openRows, part: .open, columns: columns, orderedIDs: orderedIDs)
            }
          }
        }
        if !completedRows.isEmpty {
          Panel(title: "Completed") {
            DisclosureGroup(isExpanded: $showsCompleted) {
              table(completedRows, part: .completed, columns: columns, orderedIDs: orderedIDs)
                .padding(.top, DesignTokens.spacingSM)
            } label: {
              Text(
                AppLocalization.format("%lld completed jobs", Int64(completedRows.count))
              )
              .appFont(.callout)
              .help(
                AppLocalization.text(
                  "Delivered jobs whose units are all sold, and delivered jobs for further production or consumption. Same columns and sorting as above."
                ))
            }
            .accessibilityIdentifier("production-jobs.completed")
          }
        }
      }
    }
  }

  /// Names the necessary columns a narrow window hides, so no value seems
  /// lost.
  @ViewBuilder
  private var hiddenColumnsNote: some View {
    let hidden = columnsHiddenByWidth
    if !hidden.isEmpty {
      Label(
        AppLocalization.format(
          "Window too narrow, hidden: %@",
          hidden.map(ProductionJobOverviewLayout.titleText).joined(separator: ", ")),
        systemImage: "arrow.left.and.right"
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  /// Rows the selection and a bulk action may reach: the open table and the
  /// completed group while it is expanded.
  private var visibleRowIDs: [Int64] {
    openRows.map(\.jobID) + (showsCompleted ? completedRows.map(\.jobID) : [])
  }

  private var visibleRows: [ProductionJobOverviewRow] {
    openRows + (showsCompleted ? completedRows : [])
  }

  /// The columns fill the measured width of the table; a narrower window
  /// keeps the minimum widths and scrolls only the table sideways.
  private func table(
    _ rows: [ProductionJobOverviewRow],
    part: ProductionJobOverviewTablePart,
    columns: [ProductionJobOverviewColumn],
    orderedIDs: [Int64]
  ) -> some View {
    let widths = ProductionJobOverviewLayout.widths(columns, available: tableWidths[part] ?? 0)
    return ScrollView(.horizontal) {
      VStack(alignment: .leading, spacing: 0) {
        tableHeader(rows.map(\.jobID), columns: columns, widths: widths)
        Divider()
        LazyVStack(alignment: .leading, spacing: 0) {
          ForEach(rows) { row in
            ProductionJobOverviewRowView(
              row: row,
              columns: columns,
              widths: widths,
              isSelected: selection.contains(row.jobID),
              isApplying: isApplying,
              selection: selectionBinding(row.jobID, orderedIDs: orderedIDs),
              editing: editing,
              editText: $editText,
              showsSales: Binding(
                get: { salesPopoverJobID == row.jobID },
                set: { salesPopoverJobID = $0 ? row.jobID : nil }
              ),
              beginEditing: beginEditing,
              endEditing: endEditing,
              moveFocus: moveFocus,
              onSetUsage: { usage in applyUsage(usage, toRow: row.jobID) },
              onRelease: { sale in
                perform { context in
                  await runtime.releaseProductionSale(id: sale.id, context: context)
                }
              },
              onAddManualSale: { date, quantity, unitPrice in
                perform { context in
                  await runtime.addManualProductionSale(
                    jobID: row.jobID, soldAt: date, quantity: quantity,
                    unitPrice: unitPrice, context: context)
                }
              }
            )
            Divider().opacity(0.4)
          }
        }
      }
    }
    .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded(.down) } action: {
      tableWidths[part] = $0
    }
  }

  /// Header of one table; its checkbox selects the rows of this table.
  private func tableHeader(
    _ rowIDs: [Int64], columns: [ProductionJobOverviewColumn],
    widths: [ProductionJobOverviewColumn: CGFloat]
  ) -> some View {
    HStack(spacing: DesignTokens.spacingSM) {
      selectAllToggle(rowIDs)
        .frame(width: ProductionJobOverviewLayout.selection)
      ForEach(columns, id: \.self) { column in
        let alignment = ProductionJobOverviewLayout.alignment(column)
        SortableTableHeader(
          title: ProductionJobOverviewLayout.title(column),
          column: column,
          sort: $sort,
          defaultDirection: ProductionJobOverviewLayout.isTextual(column) ? .ascending : .descending,
          alignment: alignment
        )
        .frame(width: widths[column] ?? ProductionJobOverviewLayout.width(column), alignment: alignment)
      }
    }
    .appFont(.caption.weight(.semibold))
    .padding(.vertical, DesignTokens.spacingXS)
  }

  private var footnotes: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text(
        "~ marks values of jobs not delivered yet: valued at the start-day prices and frozen only at delivery."
      )
      Text(
        "Material counts at the own costs of the chain; the market value is in the tooltip. Invention counts its inputs without a decryptor, because ESI does not name it."
      )
      Text("TE shows the current state of the blueprint, not the state at the job start.")
      Text(
        "Click Sale/unit, Logistics or the tax of an alliance row to enter a value; an empty field returns to the market price, the route estimate or the alliance fee of the Home Hub (public contract fee, otherwise 0 %)."
      )
      Text(
        "Logistics: a configured production structure outside every hub system counts as the Home Hub, like in the planner."
      )
      Text(
        "Sale total, tax and broker: sold units as paid according to the wallet, open units at the planned price and the current rates."
      )
      Text(
        "Completed: delivered jobs whose units are all sold, and delivered jobs for further production or consumption, in their own collapsed group. The column menu shows further columns."
      )
      Text(
        "Sales are assigned first-in-first-out together with the trade logbook: market sales to rows with “Sale at” the sale's hub, contracts with one item type to rows with “Sale to alliance”."
      )
      Text(
        "Listed: open units of the row in open sell orders of your characters, oldest inflows first with the trade logbook. They count at their order price in the projected profit; a row without a usage gets “Sale at” the order's hub (from order)."
      )
    }
    .appFont(.caption)
    .foregroundStyle(DesignTokens.textSecondary)
  }

  // MARK: Selection and bulk usage

  private func selectedVisibleIDs(_ orderedIDs: [Int64]) -> [Int64] {
    ProductionJobOverviewBulk.targetIDs(selection: selection, visibleRowIDs: orderedIDs)
  }

  private func selectionBar(_ orderedIDs: [Int64]) -> some View {
    let selected = selectedVisibleIDs(orderedIDs)
    let isDisabled = selected.isEmpty || isApplying
    // Wraps in a narrow window (owner request 07.12.2026); the usage
    // buttons stay together behind their label.
    return WrappingRowLayout(spacing: DesignTokens.spacingSM) {
      Group {
        if selected.isEmpty {
          Text("Select rows with the checkboxes; Shift-click selects a range.")
            .foregroundStyle(DesignTokens.textSecondary)
        } else {
          Text(AppLocalization.format("%lld selected", Int64(selected.count)))
            .monospacedDigit()
        }
      }
      .appFont(.callout)
      HStack(spacing: DesignTokens.spacingSM) {
        Text("Set usage:")
          .appFont(.callout)
          .foregroundStyle(DesignTokens.textSecondary)
        Button(ProductionJobOverviewText.usage(.furtherProduction)) {
          applyUsage(.furtherProduction, to: selected)
        }
        .disabled(isDisabled)
        .accessibilityIdentifier("production-jobs.bulk.further-production")
        Button(ProductionJobOverviewText.usage(.consumption)) {
          applyUsage(.consumption, to: selected)
        }
        .disabled(isDisabled)
        .accessibilityIdentifier("production-jobs.bulk.consumption")
        Menu(AppLocalization.text("Sale at…")) {
          ForEach(OpportunityHubRole.allCases, id: \.self) { role in
            Button(ProductionJobOverviewText.usage(.sale(.hub(role)))) {
              applyUsage(.sale(.hub(role)), to: selected)
            }
          }
          Button(ProductionJobOverviewText.usage(.sale(.alliance))) {
            applyUsage(.sale(.alliance), to: selected)
          }
        }
        .fixedSize()
        .disabled(isDisabled)
        .accessibilityIdentifier("production-jobs.bulk.sale")
        Button(ProductionJobOverviewText.usage(.unassigned)) {
          applyUsage(.unassigned, to: selected)
        }
        .disabled(isDisabled)
      }
      .fixedSize()
      HStack(spacing: DesignTokens.spacingSM) {
        Button("Restore suggestion") { applyUsage(nil, to: selected) }
          .disabled(isDisabled)
          .help(
            AppLocalization.text(
              "Deletes the manual usage; the row follows the suggestion again (further production when a later own job or an active plan uses the product)."
            ))
        Button("Clear selection") { clearSelection() }
          .disabled(selected.isEmpty || isApplying)
      }
      .fixedSize()
      if isApplying {
        ProgressView().controlSize(.small)
      } else if let message {
        Text(verbatim: message)
          .appFont(.callout)
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  private func selectionBinding(_ id: Int64, orderedIDs: [Int64]) -> Binding<Bool> {
    Binding(
      get: { selection.contains(id) },
      set: { isOn in
        selection = CheckboxRangeSelection.toggled(
          id,
          isOn: isOn,
          extendingRange: NSEvent.modifierFlags.contains(.shift),
          anchor: selectionAnchor,
          orderedIDs: orderedIDs,
          selection: selection
        )
        selectionAnchor = id
        message = nil
      }
    )
  }

  /// Header checkbox: selects or clears every visible row.
  private func selectAllToggle(_ orderedIDs: [Int64]) -> some View {
    let sources = orderedIDs.map { id in
      Binding(
        get: { selection.contains(id) },
        set: { isOn in
          if isOn { selection.insert(id) } else { selection.remove(id) }
          selectionAnchor = nil
          message = nil
        }
      )
    }
    return Toggle(sources: sources, isOn: \.self) {
      Text("Select all visible rows")
    }
    .toggleStyle(.checkbox)
    .labelsHidden()
    .disabled(orderedIDs.isEmpty || isApplying)
    .help(AppLocalization.text("Select all visible rows"))
  }

  private func clearSelection() {
    selection = []
    selectionAnchor = nil
    message = nil
  }

  private func applyUsage(_ usage: ProductionJobUsage?, to ids: [Int64]) {
    guard !ids.isEmpty else { return }
    let title =
      usage.map(ProductionJobOverviewText.usage) ?? AppLocalization.text("Restore suggestion")
    perform { context in
      await runtime.setProductionJobUsage(usage, jobIDs: ids, context: context)
      guard runtime.productionJobOverviewChangeError == nil else { return }
      clearSelection()
      message = AppLocalization.format("%@ · %lld rows", title, Int64(ids.count))
    }
  }

  /// The usage menu of one row (owner decision 07.12.2026): changes only
  /// this row and keeps the selection; the row shows the result itself.
  private func applyUsage(_ usage: ProductionJobUsage?, toRow id: Int64) {
    perform { context in
      await runtime.setProductionJobUsage(usage, jobIDs: [id], context: context)
    }
  }

  // MARK: Editing

  private func beginEditing(_ field: ProductionJobEditField, initialText: String) {
    if let editing, editing != field { commit(editing) }
    editInitialText = initialText
    editText = initialText
    editing = field
  }

  private func endEditing(_ field: ProductionJobEditField) {
    guard editing == field else { return }
    commit(field)
  }

  /// Tab moves through the fields of the visible rows in shown columns.
  private func moveFocus(_ field: ProductionJobEditField, forward: Bool) {
    let rows = visibleRows
    let shown = Set(columns)
    let fields = rows.flatMap { row in
      ProductionJobOverviewRowView.editableKinds(of: row)
        .filter { shown.contains($0.column) }
        .map { ProductionJobEditField(jobID: row.jobID, kind: $0) }
    }
    commit(field)
    guard let index = fields.firstIndex(of: field) else { return }
    let next = forward ? index + 1 : index - 1
    guard fields.indices.contains(next),
      let row = rows.first(where: { $0.jobID == fields[next].jobID })
    else { return }
    beginEditing(
      fields[next],
      initialText: ProductionJobOverviewRowView.initialEditText(
        fields[next].kind, row: row, settings: runtime.productionJobSettings[row.jobID]))
  }

  /// Stores the edited value; an empty field returns to the default, an
  /// unchanged one changes nothing.
  private func commit(_ field: ProductionJobEditField) {
    let text = editText.trimmingCharacters(in: .whitespaces)
    let initial = editInitialText
    editing = nil
    guard text != initial.trimmingCharacters(in: .whitespaces) else { return }
    let value = text.isEmpty ? nil : TradeNumberText.parse(text)
    guard text.isEmpty || (value.map { $0.isFinite && $0 >= 0 } ?? false) else {
      message = AppLocalization.text("Enter a number of 0 or more, or leave the field empty.")
      return
    }
    perform { context in
      switch field.kind {
      case .plannedPrice:
        await runtime.setProductionJobPlannedUnitPrice(value, jobID: field.jobID, context: context)
      case .logistics:
        await runtime.setProductionJobLogisticsCost(value, jobID: field.jobID, context: context)
      case .allianceFee:
        await runtime.setProductionJobAllianceFeeRate(
          value.map { $0 / 100 }, jobID: field.jobID, context: context)
      }
    }
  }

  // MARK: Loading

  private func perform(_ change: @escaping (ProductionJobOverviewContext) async -> Void) {
    guard !isApplying else { return }
    let context = self.context ?? ProductionJobOverviewContext.load(from: modelContext)
    self.context = context
    isApplying = true
    message = nil
    Task {
      defer { isApplying = false }
      await change(context)
    }
  }

  private func setStartDate(_ date: Date?) {
    perform { context in
      await runtime.setProductionOverviewStartDate(date, context: context)
    }
  }

  /// Rows from the stored data first, then the shared valuation chain.
  private func refresh() async {
    guard !isRefreshing else { return }
    isRefreshing = true
    defer { isRefreshing = false }
    let takeOver = !didTakeOverStoredSnapshots
    didTakeOverStoredSnapshots = true
    await ProductionJobDataRefresh(runtime: runtime, modelContext: modelContext)
      .refreshOverviewWithMatching(takeOverStoredSnapshots: takeOver) { context in
        self.context = context
        rebuild()
      }
  }

  private func reload() async {
    guard let context else { return }
    await runtime.loadProductionJobOverview(context: context)
  }

  /// A hidden row must never be changed by a bulk action.
  private func filterChanged() {
    clearSelection()
    rebuild()
  }

  private func rebuild() {
    let rows = runtime.productionJobOverviewRows
    var names: [Int64: String] = [:]
    for row in rows where names[row.characterID] == nil {
      names[row.characterID] = row.characterName
    }
    characters = names.map { CharacterOption(id: $0.key, name: $0.value) }.sorted {
      let order = $0.name.localizedCaseInsensitiveCompare($1.name)
      return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
    }
    let since = period.startDate(now: Date())
    displayedRows = ProductionJobOverviewSorter.sorted(
      ProductionJobOverview.filtered(
        rows, characterID: characterID, since: since, kinds: kinds, itemQuery: itemQuery,
        filter: filter),
      by: ProductionJobOverviewComparator(
        column: sort.column, order: sort.direction == .ascending ? .forward : .reverse))
    openRows = displayedRows.filter { !$0.isCompleted }
    completedRows = displayedRows.filter(\.isCompleted)
    summary = ProductionJobOverview.summary(
      rows, characterID: characterID, since: since, kinds: kinds, itemQuery: itemQuery)
  }
}

// MARK: - Layout

/// The two tables of the view; each fills its own measured width.
enum ProductionJobOverviewTablePart: Hashable {
  case open
  case completed
}

/// Items in rows that wrap like words (owner request 07.12.2026): each item
/// at its ideal width, a new row when the next one does not fit. An item
/// wider than the row gets the row width (a text wraps). The narrowest
/// layout is one item per row, so a control row never forces the window
/// wider than the screen.
struct WrappingRowLayout: Layout {
  var spacing: CGFloat = DesignTokens.spacingMD
  var lineSpacing: CGFloat = DesignTokens.spacingSM

  /// One row of items: their index range, the used width and the height.
  struct Line: Equatable {
    var range: Range<Int>
    var width: CGFloat
    var height: CGFloat
  }

  /// Breaks items of the given sizes into rows no wider than `maxWidth`,
  /// except a row holding a single wider item.
  static func lines(sizes: [CGSize], maxWidth: CGFloat, spacing: CGFloat) -> [Line] {
    var lines: [Line] = []
    var current: Line?
    for (index, size) in sizes.enumerated() {
      if var line = current, line.width + spacing + size.width <= maxWidth {
        line.range = line.range.lowerBound..<(index + 1)
        line.width += spacing + size.width
        line.height = max(line.height, size.height)
        current = line
      } else {
        if let line = current { lines.append(line) }
        current = Line(range: index..<(index + 1), width: size.width, height: size.height)
      }
    }
    if let line = current { lines.append(line) }
    return lines
  }

  /// Ideal size of every item; an item wider than the row is measured at the
  /// row width.
  private func sizes(_ subviews: Subviews, maxWidth: CGFloat) -> [CGSize] {
    subviews.map { subview in
      let ideal = subview.sizeThatFits(.unspecified)
      guard ideal.width > maxWidth, maxWidth.isFinite else { return ideal }
      return subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
    }
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let maxWidth = max(proposal.width ?? .infinity, 0)
    let lines = Self.lines(
      sizes: sizes(subviews, maxWidth: maxWidth), maxWidth: maxWidth, spacing: spacing)
    let height = lines.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(lines.count - 1, 0))
    return CGSize(width: lines.map(\.width).max() ?? 0, height: height)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let sizes = sizes(subviews, maxWidth: bounds.width)
    var y = bounds.minY
    for line in Self.lines(sizes: sizes, maxWidth: bounds.width, spacing: spacing) {
      var x = bounds.minX
      for index in line.range {
        let size = sizes[index]
        subviews[index].place(
          at: CGPoint(x: x, y: y + (line.height - size.height) / 2),
          anchor: .topLeading,
          proposal: ProposedViewSize(size))
        x += size.width + spacing
      }
      y += line.height + lineSpacing
    }
  }
}

/// Column groups of the menu „Spalten“ (owner decision 05.12.2026); every
/// other column is always shown. The choice is kept across launches.
enum ProductionJobOverviewColumnGroup: String, CaseIterable, Identifiable {
  case job
  case blueprint
  case costDetails
  case planValues

  var id: Self { self }

  static let storageKey = "production-jobs.column-groups"
  /// Compact default: character and system, and the planned values.
  static let defaultGroups: Set<Self> = [.job, .planValues]
  static let defaultStorageValue = encode(defaultGroups)

  var columns: [ProductionJobOverviewColumn] {
    switch self {
    case .job: [.character, .system]
    case .blueprint: [.runs, .materialEfficiency, .timeEfficiency]
    case .costDetails:
      [.materialCost, .installationCost, .logistics, .blueprintCost, .salesTax, .brokerFee]
    case .planValues: [.saleTotal, .minimumSalePrice, .margin]
    }
  }

  var title: String {
    switch self {
    case .job: AppLocalization.text("Job: character and system")
    case .blueprint: AppLocalization.text("Blueprint: runs, ME and TE")
    case .costDetails:
      AppLocalization.text("Cost details: material, installation, logistics, BPO/BPC, tax, broker")
    case .planValues: AppLocalization.text("Planned values: sale total, min. +10 %, margin")
    }
  }

  /// The group of a column; `nil` for a column that is always shown.
  static func group(of column: ProductionJobOverviewColumn) -> Self? {
    allCases.first { $0.columns.contains(column) }
  }

  /// Stored as raw values in table order; unknown values are ignored.
  static func encode(_ groups: Set<Self>) -> String {
    allCases.filter(groups.contains).map(\.rawValue).joined(separator: ",")
  }

  static func decode(_ text: String) -> Set<Self> {
    Set(text.split(separator: ",").compactMap { Self(rawValue: String($0)) })
  }
}

enum ProductionJobOverviewLayout {
  static let selection: CGFloat = 20

  /// Every column in table order.
  static let allColumns = ProductionJobOverviewColumn.allCases

  /// Shown columns in table order: the fixed ones and those of the shown
  /// groups.
  static func columns(
    groups: Set<ProductionJobOverviewColumnGroup>
  ) -> [ProductionJobOverviewColumn] {
    allColumns.filter { column in
      ProductionJobOverviewColumnGroup.group(of: column).map(groups.contains) ?? true
    }
  }

  /// The switch „Nur notwendige Spalten“, kept across launches (owner
  /// decision 07.12.2026).
  static let necessaryColumnsStorageKey = "production-jobs.necessary-columns"

  /// Columns of the switch „Nur notwendige Spalten“ in table order (owner
  /// decision 07.12.2026): the usage stands right after the product.
  static let necessaryColumns: [ProductionJobOverviewColumn] = [
    .date, .status, .product, .usage, .units, .plannedPrice, .listed, .soldUnits,
    .projectedProfit,
  ]

  /// Necessary columns that give way in a narrow table, the first one
  /// first. Product, usage and units always stay.
  static let necessaryColumnsDropOrder: [ProductionJobOverviewColumn] = [
    .projectedProfit, .plannedPrice, .date, .soldUnits, .listed, .status,
  ]

  /// Shown necessary columns for the measured table width: all of them while
  /// they fit or the width is still unknown, otherwise without the columns of
  /// the drop order until the table fits. Below the width of product, usage
  /// and units the table scrolls.
  static func necessaryColumns(available: CGFloat?) -> [ProductionJobOverviewColumn] {
    var shown = necessaryColumns
    guard let available, available.isFinite, available > 0 else { return shown }
    for column in necessaryColumnsDropOrder where minimumTableWidth(shown) > available {
      shown.removeAll { $0 == column }
    }
    return shown
  }

  /// Product width the extra space fills first: long names such as
  /// „Capital Construction Parts Blueprint“ stay whole.
  static let productPreferredWidth: CGFloat = 340

  /// Minimum width of a column, narrower than at first (owner request
  /// 05.12.2026). A wider table gets more, see `widths(_:available:)`.
  static func width(_ column: ProductionJobOverviewColumn) -> CGFloat {
    switch column {
    case .start, .date: 104
    case .status: 80
    case .character: 116
    case .product: 196
    case .runs: 44
    case .materialEfficiency, .timeEfficiency: 32
    case .system: 92
    case .units: 72
    case .plannedPrice, .projectedProfit, .realProfit: 100
    case .margin: 60
    case .listed: 64
    case .soldUnits: 76
    case .usage: 156
    default: 88
    }
  }

  /// Width of the checkbox, the columns and the gaps between them at the
  /// minimum widths.
  static func minimumTableWidth(_ columns: [ProductionJobOverviewColumn]) -> CGFloat {
    columns.reduce(selection) { $0 + width($1) + DesignTokens.spacingSM }
  }

  /// Shown widths that fill the table (owner decision 07.12.2026): below the
  /// minimum table width every column keeps its minimum and the table
  /// scrolls. Above it the product grows first up to
  /// `productPreferredWidth`, then every column in proportion to its minimum.
  /// Whole points; the rounding rest goes to the product, so the columns
  /// never exceed the available width.
  static func widths(
    _ columns: [ProductionJobOverviewColumn], available: CGFloat
  ) -> [ProductionJobOverviewColumn: CGFloat] {
    var widths = Dictionary(columns.map { ($0, width($0)) }, uniquingKeysWith: { first, _ in first })
    var extra = available.isFinite ? available - minimumTableWidth(columns) : 0
    guard extra >= 1 else { return widths }
    if let product = widths[.product] {
      let growth = min(extra, max(productPreferredWidth - product, 0))
      widths[.product] = product + growth
      extra -= growth
    }
    let base = columns.reduce(0) { $0 + width($1) }
    if extra >= 1, base > 0 {
      for column in columns {
        widths[column, default: 0] += (extra * width(column) / base).rounded(.down)
      }
    }
    let used = columns.reduce(selection) { $0 + (widths[$1] ?? 0) + DesignTokens.spacingSM }
    let rest = (available - used).rounded(.down)
    if rest > 0, let product = widths[.product] { widths[.product] = product + rest }
    return widths
  }

  static func alignment(_ column: ProductionJobOverviewColumn) -> Alignment {
    switch column {
    case .start, .date, .status, .character, .product, .system, .usage: .leading
    default: .trailing
    }
  }

  static func isTextual(_ column: ProductionJobOverviewColumn) -> Bool {
    switch column {
    case .character, .product, .system: true
    default: false
    }
  }

  static func title(_ column: ProductionJobOverviewColumn) -> LocalizedStringKey {
    LocalizedStringKey(titleKey(column))
  }

  /// Title in the chosen app language, for running text.
  static func titleText(_ column: ProductionJobOverviewColumn) -> String {
    AppLocalization.text(titleKey(column))
  }

  /// Key of the column title in both `Localizable.strings`.
  private static func titleKey(_ column: ProductionJobOverviewColumn) -> String {
    switch column {
    case .start: "Start"
    case .date: "End"
    case .status: "Status"
    case .character: "Character"
    case .product: "Product"
    case .runs: "Runs"
    case .materialEfficiency: "ME"
    case .timeEfficiency: "TE"
    case .system: "System"
    case .units: "Units"
    case .materialCost: "Material"
    case .installationCost: "Install."
    case .logistics: "Logistics"
    case .blueprintCost: "BPO/BPC"
    case .salesTax: "Tax"
    case .brokerFee: "Broker"
    case .productionCost: "Prod. cost"
    case .saleTotal: "Sale total"
    case .costPerUnit: "Cost/unit"
    case .minimumSalePrice: "Min. +10 %"
    case .plannedPrice: "Sale/unit"
    case .listed: "Listed"
    case .projectedProfit: "Proj. profit"
    case .margin: "Margin"
    case .soldUnits: "Sold"
    case .realProfit: "Real profit"
    case .usage: "Usage"
    }
  }
}

// MARK: - Row

/// One table row as its own view (GESCHWINDIGKEIT T19): values only shown,
/// fields only while one is edited.
struct ProductionJobOverviewRowView: View {
  let row: ProductionJobOverviewRow
  /// Shown columns in table order.
  let columns: [ProductionJobOverviewColumn]
  /// Shown widths of the table; a missing column keeps its minimum.
  let widths: [ProductionJobOverviewColumn: CGFloat]
  let isSelected: Bool
  let isApplying: Bool
  @Binding var selection: Bool
  let editing: ProductionJobEditField?
  @Binding var editText: String
  @Binding var showsSales: Bool
  let beginEditing: (ProductionJobEditField, String) -> Void
  let endEditing: (ProductionJobEditField) -> Void
  let moveFocus: (ProductionJobEditField, Bool) -> Void
  /// A usage from the menu of the usage cell; `nil` restores the suggestion.
  let onSetUsage: (ProductionJobUsage?) -> Void
  let onRelease: (ProductionJobSale) -> Void
  let onAddManualSale: (Date, Int64, Double) -> Void
  @Environment(RuntimeState.self) private var runtime

  /// Values of a row that are edited by a click: sale rows their planned
  /// price and logistics, alliance rows also their fee (in the tax column,
  /// owner decision 04.12.2026).
  static func editableKinds(for usage: ProductionJobUsage) -> [ProductionJobEditField.Kind] {
    switch usage.saleTarget {
    case .hub: [.plannedPrice, .logistics]
    case .alliance: [.plannedPrice, .logistics, .allianceFee]
    case nil: []
    }
  }

  static func editableKinds(of row: ProductionJobOverviewRow) -> [ProductionJobEditField.Kind] {
    editableKinds(for: row.usage.usage)
  }

  /// The stored manual value, or empty for the default.
  static func initialEditText(
    _ kind: ProductionJobEditField.Kind,
    row: ProductionJobOverviewRow,
    settings: ProductionJobSettings?
  ) -> String {
    switch kind {
    case .plannedPrice: TradeNumberText.format(settings?.plannedUnitPrice)
    case .logistics: TradeNumberText.format(settings?.logisticsCostTotal)
    case .allianceFee: TradeNumberText.percentText(settings?.allianceFeeRate)
    }
  }

  var body: some View {
    HStack(spacing: DesignTokens.spacingSM) {
      Toggle(isOn: $selection) { Text(verbatim: row.productName ?? "") }
        .toggleStyle(.checkbox)
        .labelsHidden()
        .disabled(isApplying)
        .help(
          AppLocalization.text("Select this row; Shift-click selects the range from the last clicked row.")
        )
        .frame(width: ProductionJobOverviewLayout.selection)
      ForEach(columns, id: \.self) { column in
        columnCell(column)
      }
    }
    .appFont(.callout)
    .padding(.vertical, DesignTokens.spacingXS)
    .background(isSelected ? DesignTokens.accentSoft : Color.clear)
  }

  /// The cell of one shown column (owner decision 05.12.2026: hidden column
  /// groups draw nothing).
  @ViewBuilder
  private func columnCell(_ column: ProductionJobOverviewColumn) -> some View {
    switch column {
    case .start: startCell
    case .date: dateCell
    case .status:
      cell(.status) { Text(verbatim: ProductionJobOverviewText.status(row.status)) }
    case .character:
      cell(.character) {
        EVEEntityText(value: row.characterName, font: .callout, lineLimit: 1)
      }
    case .product: cell(.product) { productCell }
    case .runs: cell(.runs) { Text(verbatim: ProductionJobOverviewText.count(row.runs)) }
    case .materialEfficiency:
      cell(.materialEfficiency) { efficiency(row.materialEfficiency, help: "") }
    case .timeEfficiency:
      cell(.timeEfficiency) {
        efficiency(
          row.timeEfficiency,
          help: AppLocalization.text(
            "Current state of the blueprint, not the state at the job start."))
      }
    case .system: cell(.system) { systemCell }
    case .units:
      cell(.units) {
        Text(verbatim: row.units.map(ProductionJobOverviewText.count) ?? "–")
          .help(row.units == nil ? AppLocalization.text("Unknown: no SDE output or the invention is not finished.") : "")
      }
    case .materialCost:
      cell(.materialCost) {
        amount(
          row.materialCost,
          help: row.materialMarketValue.map {
            AppLocalization.format("Market value of the material: %@", ProductionJobOverviewText.exactMoney($0))
          })
      }
    case .installationCost: cell(.installationCost) { amount(row.installationCost) }
    case .logistics: cell(.logistics) { logisticsCell }
    case .blueprintCost:
      cell(.blueprintCost) {
        HStack(spacing: 2) {
          if row.blueprintCostLacksOffers {
            Image(systemName: "exclamationmark.triangle")
              .foregroundStyle(DesignTokens.caution)
              .help(
                AppLocalization.text(
                  "Copy without any public contract offer, counted with 0 ISK."))
          }
          amount(row.blueprintCost)
        }
      }
    case .salesTax: cell(.salesTax) { taxCell }
    case .brokerFee:
      cell(.brokerFee) {
        amount(
          row.brokerFee,
          help: Self.lines(
            row.brokerFeeRate.map {
              AppLocalization.format("Broker fee rate %@", ProductionJobOverviewText.percent($0))
            },
            ProductionJobOverviewText.saleSplitHelp(row, .broker)))
      }
    case .productionCost: cell(.productionCost) { amount(row.productionCost) }
    case .saleTotal:
      cell(.saleTotal) {
        amount(row.saleTotal, help: ProductionJobOverviewText.saleSplitHelp(row, .gross))
      }
    case .costPerUnit: cell(.costPerUnit) { amount(row.costPerUnit) }
    case .minimumSalePrice: cell(.minimumSalePrice) { amount(row.minimumSalePricePerUnit) }
    case .plannedPrice: cell(.plannedPrice) { plannedPriceCell }
    case .listed: cell(.listed) { listedCell }
    case .projectedProfit:
      cell(.projectedProfit) {
        amount(
          row.projectedProfit, help: ProductionJobOverviewText.projectedProfitHelp(row),
          signed: true)
      }
    case .margin: cell(.margin) { marginCell }
    case .soldUnits: cell(.soldUnits) { soldCell }
    case .realProfit: cell(.realProfit) { amount(row.realProfit, signed: true) }
    case .usage: cell(.usage) { usageCell }
    }
  }

  /// Tooltip lines without the missing ones; `nil` without any.
  static func lines(_ parts: String?...) -> String? {
    let present = parts.compactMap { $0 }.filter { !$0.isEmpty }
    return present.isEmpty ? nil : present.joined(separator: "\n")
  }

  @ViewBuilder
  private var marginCell: some View {
    switch row.margin {
    case .known(let value):
      Text(verbatim: ProductionJobOverviewText.percent(value))
        .foregroundStyle(value < 0 ? DesignTokens.negative : DesignTokens.textPrimary)
    case .unknown: Text(verbatim: "–").foregroundStyle(DesignTokens.textSecondary)
    case .notApplicable: Text(verbatim: "—").foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func cell<Content: View>(
    _ column: ProductionJobOverviewColumn, @ViewBuilder _ content: () -> Content
  ) -> some View {
    content()
      .lineLimit(1)
      .monospacedDigit()
      .frame(width: width(column), alignment: ProductionJobOverviewLayout.alignment(column))
  }

  private func width(_ column: ProductionJobOverviewColumn) -> CGFloat {
    widths[column] ?? ProductionJobOverviewLayout.width(column)
  }

  /// The start ESI reported; a stored job without one shows „–“, never the
  /// end date in its place. Like the end it wraps instead of cutting the
  /// time off.
  private var startCell: some View {
    Group {
      if let start = row.recordedStartDate {
        Text(start.formatted(date: .abbreviated, time: .shortened))
          .help(AppLocalization.text("Start of the job according to ESI."))
      } else {
        Text(verbatim: "–")
          .foregroundStyle(DesignTokens.textSecondary)
          .help(AppLocalization.text("Unknown: the stored job names no start."))
      }
    }
    .frame(width: width(.start), alignment: .leading)
  }

  private var dateCell: some View {
    Text(row.date.formatted(date: .abbreviated, time: .shortened))
      .italic(!row.status.isDelivered)
      .help(
        row.status.isDelivered
          ? AppLocalization.text("Completion of the job.")
          : AppLocalization.text("Expected end of the job; values are provisional (~).")
      )
      .frame(width: width(.date), alignment: .leading)
  }

  @ViewBuilder
  private var productCell: some View {
    if let name = row.productName {
      EVEItemText(value: name, typeID: row.typeID, font: .callout, lineLimit: 1, iconSize: 18)
    } else {
      Text("Unresolved item").foregroundStyle(DesignTokens.textSecondary)
    }
  }

  @ViewBuilder
  private var systemCell: some View {
    if let system = row.place.systemName {
      EVEEntityText(value: system, font: .callout, lineLimit: 1)
        .help(row.place.facilityName ?? "")
    } else if let facility = row.place.facilityName {
      HStack(spacing: 2) {
        // Only an unknown system is „not assigned“; a known system whose
        // name ESI did not resolve shows the facility.
        if !row.place.isSystemKnown {
          Image(systemName: "questionmark.circle")
            .foregroundStyle(DesignTokens.caution)
            .help(AppLocalization.text("System not assigned"))
        }
        EVEEntityText(value: facility, font: .callout, lineLimit: 1)
      }
    } else {
      Text(verbatim: "–").foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func efficiency(_ value: ProductionJobEfficiency, help: String) -> some View {
    Group {
      switch value {
      case .known(let level):
        Text(verbatim: "\(level)").help(help)
      case .preset(let level):
        Text(verbatim: "\(level)")
          .italic()
          .help(AppLocalization.text("Default of the planner hammer; the blueprint was not found."))
      case .unknown:
        Text(verbatim: "–").foregroundStyle(DesignTokens.textSecondary)
      case .notApplicable:
        Text(verbatim: "—").foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  private func amount(
    _ value: ProductionJobAmount, help: String? = nil, signed: Bool = false
  ) -> some View {
    Group {
      switch value {
      case .known(let money):
        Text(verbatim: ProductionJobOverviewText.money(money, provisional: row.isProvisional))
          .foregroundStyle(
            signed
              ? (money < 0 ? DesignTokens.negative : DesignTokens.positive)
              : DesignTokens.textPrimary
          )
          .help(
            [ProductionJobOverviewText.exactMoney(money), help].compactMap { $0 }
              .joined(separator: "\n"))
      case .unknown:
        Text(verbatim: "–")
          .foregroundStyle(DesignTokens.textSecondary)
          .help(help ?? AppLocalization.text("Unknown: a part of the value is missing."))
      case .notApplicable:
        Text(verbatim: "—").foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  // MARK: Editable cells

  private func editable(
    _ kind: ProductionJobEditField.Kind, display: String, help: String
  ) -> some View {
    let field = ProductionJobEditField(jobID: row.jobID, kind: kind)
    let isEditing = editing == field
    return ClickToEditNumberField(
      title: "Value",
      text: isEditing ? $editText : .constant(display),
      isEditing: isEditing,
      beginEditing: {
        beginEditing(
          field,
          Self.initialEditText(kind, row: row, settings: runtime.productionJobSettings[row.jobID]))
      },
      endEditing: { endEditing(field) },
      moveFocus: { forward in moveFocus(field, forward) }
    )
    .help(help)
  }

  private var logisticsPresentation: (display: String, help: String) {
    switch row.logistics {
    case .manual(let value):
      return (
        ProductionJobOverviewText.money(value),
        AppLocalization.text("Entered by hand; an empty field returns to the route estimate.")
      )
    case .estimated(let value):
      let help = AppLocalization.text(
        "Route estimate from the logistics settings by volume; click to enter the actual cost.")
      guard row.place.countsAsHomeHub else {
        return (ProductionJobOverviewText.money(value), help)
      }
      // Owner decision 05.12.2026: like in the planner.
      return (
        ProductionJobOverviewText.money(value),
        [
          AppLocalization.text(
            "Produced in a configured production structure: like in the planner it counts as the Home Hub."),
          help,
        ].joined(separator: "\n")
      )
    case .allianceHandover:
      return ("0", AppLocalization.text("Hand-over at the production location."))
    case .unavailable(let issue):
      return ("—", ProductionJobOverviewText.logisticsIssue(issue))
    case .notApplicable:
      return ("—", "")
    }
  }

  @ViewBuilder
  private var logisticsCell: some View {
    let presentation = logisticsPresentation
    if row.usage.usage.isSale {
      editable(.logistics, display: presentation.display, help: presentation.help)
    } else {
      Text(verbatim: presentation.display)
        .foregroundStyle(DesignTokens.textSecondary)
        .help(presentation.help)
    }
  }

  @ViewBuilder
  private var taxCell: some View {
    let splitHelp = ProductionJobOverviewText.saleSplitHelp(row, .tax)
    if row.usage.usage == .sale(.alliance) {
      let display = row.salesTax.amount.map { ProductionJobOverviewText.money($0) } ?? "—"
      editable(
        .allianceFee,
        display: display,
        help: Self.lines(
          ProductionJobOverviewText.allianceFeeHelp(row),
          splitHelp,
          AppLocalization.text(
            "Click to enter the alliance fee in percent; an empty field returns to the public contract fee of the Home Hub, otherwise 0 %."
          )) ?? "")
    } else {
      amount(
        row.salesTax,
        help: Self.lines(
          row.salesTaxRate.map {
            AppLocalization.format("Sales tax rate %@", ProductionJobOverviewText.percent($0))
          },
          splitHelp))
    }
  }

  @ViewBuilder
  private var plannedPriceCell: some View {
    switch row.plannedPrice {
    case .notApplicable:
      Text(verbatim: "—").foregroundStyle(DesignTokens.textSecondary)
    case .manual(let price):
      editable(
        .plannedPrice, display: ProductionJobOverviewText.money(price),
        help: AppLocalization.text("Entered by hand; an empty field returns to the market price."))
    case .market(let price):
      editable(
        .plannedPrice,
        display: ProductionJobOverviewText.money(price.unitPrice),
        help: marketPriceHelp(price))
    case .unavailable:
      editable(
        .plannedPrice, display: "—",
        help: row.usage.usage == .sale(.alliance)
          ? AppLocalization.text("Alliance sales only use a price entered by hand.")
          : AppLocalization.text("No price known at the target hub; click to enter one."))
    }
  }

  private func marketPriceHelp(_ price: ProductionJobMarketPrice) -> String {
    let time = price.observedAt?.formatted(date: .abbreviated, time: .shortened) ?? "—"
    switch price.source {
    case .hubScan:
      return AppLocalization.format("Best sell at the target hub, hub scan %@.", time)
    case .marketStockPoint:
      return AppLocalization.format(
        "Best sell at the latest market stock point %@; no hub scan in this session.", time)
    }
  }

  @ViewBuilder
  private var soldCell: some View {
    if row.usage.usage.isSale || !row.sales.isEmpty {
      Button {
        showsSales = true
      } label: {
        Text(
          verbatim: row.units.map {
            "\(ProductionJobOverviewText.count(row.soldUnits)) / \(ProductionJobOverviewText.count($0))"
          } ?? ProductionJobOverviewText.count(row.soldUnits))
      }
      .buttonStyle(.link)
      .help(AppLocalization.text("Show, release or add the sales of this row."))
      .popover(isPresented: $showsSales) {
        ProductionJobSalesPopover(
          row: row, isApplying: isApplying, onRelease: onRelease, onAddManualSale: onAddManualSale)
      }
    } else {
      Text(verbatim: "—").foregroundStyle(DesignTokens.textSecondary)
    }
  }

  @ViewBuilder
  private var listedCell: some View {
    switch row.listedUnits {
    case .known(let units):
      Text(verbatim: ProductionJobOverviewText.count(units))
        .help(ProductionJobOverviewText.listedHelp(row))
    case .unknown:
      Text(verbatim: "–")
        .foregroundStyle(DesignTokens.textSecondary)
        .help(ProductionJobOverviewText.listedHelp(row))
    case .notApplicable:
      Text(verbatim: "—").foregroundStyle(DesignTokens.textSecondary)
    }
  }

  /// A click opens the usages of this row (owner decision 07.12.2026); the
  /// bulk actions stay for several rows.
  private var usageCell: some View {
    ProductionJobUsageMenu(choice: row.usage, isDisabled: isApplying, onSetUsage: onSetUsage)
  }

  static func usageHelp(_ source: ProductionJobUsageChoice.Source) -> String {
    switch source {
    case .manual:
      AppLocalization.text("Chosen by hand.")
    case .sellOrder:
      AppLocalization.text(
        "Set automatically: an open sell order at this hub holds units of this row. A choice by hand replaces it.")
    case .suggestion:
      AppLocalization.text(
        "Suggestion: further production when a later own job or an active plan uses the product.")
    }
  }
}

/// The usage of one row as a menu (owner decision 07.12.2026): every usage
/// in the order of the bulk actions and „Vorschlag wiederherstellen“.
struct ProductionJobUsageMenu: View {
  let choice: ProductionJobUsageChoice
  let isDisabled: Bool
  /// The chosen usage; `nil` restores the suggestion.
  let onSetUsage: (ProductionJobUsage?) -> Void

  /// Further production, consumption | the sales | not set.
  static let sections: [[ProductionJobUsage]] = [
    [.furtherProduction, .consumption],
    OpportunityHubRole.allCases.map { .sale(.hub($0)) } + [.sale(.alliance)],
    [.unassigned],
  ]

  var body: some View {
    // The menu is drawn by AppKit: every title in the chosen app language.
    Menu {
      ForEach(Self.sections.indices, id: \.self) { index in
        if index > 0 { Divider() }
        ForEach(Self.sections[index], id: \.self) { usage in
          Button(ProductionJobOverviewText.usage(usage)) { onSetUsage(usage) }
        }
      }
      Divider()
      // Nothing to restore while the row follows the suggestion.
      Button(AppLocalization.text("Restore suggestion")) { onSetUsage(nil) }
        .disabled(choice.source == .suggestion)
    } label: {
      Text(verbatim: ProductionJobOverviewText.usageLabel(choice))
        .foregroundStyle(choice.isManual ? DesignTokens.textPrimary : DesignTokens.textSecondary)
    }
    .menuStyle(.borderlessButton)
    .menuIndicator(.visible)
    .disabled(isDisabled)
    .help(
      ProductionJobOverviewRowView.lines(
        ProductionJobOverviewRowView.usageHelp(choice.source),
        AppLocalization.text("Click to choose the usage of this row.")) ?? "")
  }
}

// MARK: - Popovers

/// „Verkauft“: the assigned sales of a row with „Lösen“ and a sale entered
/// by hand.
struct ProductionJobSalesPopover: View {
  let row: ProductionJobOverviewRow
  let isApplying: Bool
  let onRelease: (ProductionJobSale) -> Void
  let onAddManualSale: (Date, Int64, Double) -> Void
  @State private var date = Date()
  @State private var quantityText = ""
  @State private var priceText = ""

  var body: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text("Sales of this production")
        .appFont(.headline)
      if row.sales.isEmpty {
        Text("No sales assigned yet.")
          .foregroundStyle(DesignTokens.textSecondary)
      } else {
        Grid(alignment: .leading, horizontalSpacing: DesignTokens.spacingSM, verticalSpacing: 4) {
          GridRow {
            Text("Date")
            Text("Source")
            Text("Quantity")
            Text("Gross")
            Text("Tax")
            Text("Broker")
            Text("Net")
            Text(verbatim: "")
          }
          .appFont(.caption.weight(.semibold))
          ForEach(row.sales) { sale in
            GridRow {
              Text(sale.soldAt.formatted(date: .abbreviated, time: .shortened))
              Text(verbatim: sourceText(sale))
              Text(verbatim: ProductionJobOverviewText.count(sale.quantity))
              Text(verbatim: compactISK(sale.grossAmount))
                .help(ProductionJobOverviewText.exactMoney(sale.grossAmount))
              Text(verbatim: taxText(sale))
              Text(verbatim: sale.brokerFee.map { compactISK($0) } ?? (sale.source == .market ? "–" : "—"))
              netText(sale)
              Button("Release") { onRelease(sale) }
                .disabled(isApplying)
                .help(
                  AppLocalization.text(
                    "Removes the assignment; a wallet sale then takes part in no automatic assignment and stays assignable by hand."
                  ))
            }
            .appFont(.callout.monospacedDigit())
          }
        }
      }
      Divider()
      Text("Sale entered by hand")
        .appFont(.subheadline.weight(.semibold))
      HStack(spacing: DesignTokens.spacingSM) {
        DatePicker("Sold", selection: $date)
          .fixedSize()
        TextField("Quantity", text: $quantityText)
          .groupedNumberInput($quantityText, allowsFraction: false)
          .frame(width: 80)
        TextField("Price per unit (ISK)", text: $priceText)
          .groupedNumberInput($priceText)
          .frame(width: 140)
        Button("Add sale") {
          guard let quantity = parsedQuantity, let price = TradeNumberText.parse(priceText)
          else { return }
          onAddManualSale(date, quantity, price)
          quantityText = ""
          priceText = ""
        }
        .disabled(
          isApplying || parsedQuantity == nil
            || (TradeNumberText.parse(priceText).map { !$0.isFinite || $0 < 0 } ?? true))
      }
    }
    .padding(DesignTokens.spacingMD)
    .frame(minWidth: 560)
  }

  private var parsedQuantity: Int64? {
    guard let value = TradeNumberText.parse(quantityText), value >= 1, value.isFinite,
      value < Double(Int64.max)
    else { return nil }
    return Int64(value)
  }

  private func sourceText(_ sale: ProductionJobSale) -> String {
    let source = ProductionJobOverviewText.source(sale.source)
    return sale.assignment == .fifo
      ? AppLocalization.format("%@ (automatic)", source)
      : source
  }

  private func taxText(_ sale: ProductionJobSale) -> String {
    switch sale.source {
    case .market:
      if let paid = sale.salesTaxPaid { return compactISK(paid) }
      return row.salesTaxRate.map { compactISK(sale.grossAmount * $0) } ?? "–"
    case .contract:
      if sale.contractFeeUnknown { return "–" }
      return compactISK(sale.contractFee ?? 0)
    case .transfer, .manual:
      return "—"
    }
  }

  private func netText(_ sale: ProductionJobSale) -> some View {
    let net = sale.netAmount(salesTaxRate: row.salesTaxRate)
    return Text(verbatim: net.map { compactISK($0) } ?? "–")
      .help(
        net.map(ProductionJobOverviewText.exactMoney)
          ?? (sale.contractFeeUnknown
            ? AppLocalization.text(
              "The contract fee is unknown: a combined deposit and sales tax booking hides it.")
            : AppLocalization.text("Unknown: a part of the value is missing.")))
  }
}

/// Manual assignment of an unassigned sale: the row and, for bookings
/// without item units, the units the booking pays for.
struct ProductionSaleAssignPopover: View {
  let sale: ProductionUnassignedSale
  let candidates: [ProductionJobOverviewRow]
  let names: [Int64: String]
  let onAssign: (Int64, Int64?) -> Void
  @State private var jobID: Int64?
  @State private var quantityText = ""

  var body: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text("Assign sale")
        .appFont(.headline)
      Picker("Production", selection: $jobID) {
        Text("Choose a production").tag(Int64?.none)
        ForEach(candidates) { row in
          Text(verbatim: label(row)).tag(Int64?.some(row.jobID))
        }
      }
      .fixedSize()
      TextField("Quantity", text: $quantityText)
        .groupedNumberInput($quantityText, allowsFraction: false)
        .frame(width: 120)
      Text(
        verbatim: sale.typeID == nil
          ? AppLocalization.text(
            "The booking names no item units: it goes to the chosen production as a whole with the units you enter."
          )
          : AppLocalization.text(
            "Takes as many units as the sale has left and the production has open; a quantity limits it."
          )
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      .frame(maxWidth: 420, alignment: .leading)
      HStack {
        Spacer()
        Button("Assign") {
          guard let jobID else { return }
          onAssign(jobID, quantity)
        }
        .keyboardShortcut(.defaultAction)
        .disabled(jobID == nil || (sale.typeID == nil && quantity == nil))
      }
    }
    .padding(DesignTokens.spacingMD)
    .onAppear {
      jobID = candidates.first?.jobID
      quantityText = sale.remainingQuantity.map { TradeNumberText.format(Double($0), fractionDigits: 0) } ?? ""
    }
  }

  private var quantity: Int64? {
    guard let value = TradeNumberText.parse(quantityText), value >= 1, value.isFinite,
      value < Double(Int64.max)
    else { return nil }
    return Int64(value)
  }

  private func label(_ row: ProductionJobOverviewRow) -> String {
    AppLocalization.format(
      "%@ · %@ · %@ open · %@",
      row.date.formatted(date: .abbreviated, time: .omitted),
      row.productName ?? names[row.typeID] ?? "–",
      ProductionJobOverviewText.count(row.openUnits ?? 0),
      ProductionJobOverviewText.usage(row.usage.usage))
  }
}
