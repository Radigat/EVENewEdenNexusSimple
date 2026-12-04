import EVENexusCore
import SwiftData
import SwiftUI

/// Value formats of the market order overview.
enum MarketOrderValueFormat {
  /// Unit prices keep two decimals; cheap materials cost fractions of ISK.
  static func price(
    _ value: Double,
    locale: Locale = AppLocalization.currentLanguage.locale
  ) -> String {
    guard value.isFinite else { return "—" }
    return value.formatted(
      .currency(code: "ISK").precision(.fractionLength(2)).locale(locale)
    )
  }

  /// "remaining / original"; a missing original quantity stays "—".
  static func quantity(
    remaining: Int64,
    total: Int64?,
    locale: Locale = AppLocalization.currentLanguage.locale
  ) -> String {
    let remainingText = remaining.formatted(.number.locale(locale))
    let totalText = total.map { $0.formatted(.number.locale(locale)) } ?? "—"
    return "\(remainingText) / \(totalText)"
  }
}

/// Height split of the sell table (top) and the buy table (bottom; owner
/// decision 01.12.2026): by order count, each at least a quarter of the
/// space; equal halves without orders.
enum MarketOrderTableLayout {
  static let minimumShare = 0.25

  static func sellShare(sellCount: Int, buyCount: Int) -> Double {
    let total = sellCount + buyCount
    guard total > 0 else { return 0.5 }
    let share = Double(sellCount) / Double(total)
    return min(max(share, minimumShare), 1 - minimumShare)
  }
}

/// Texts of the origin and potential profit of sell orders
/// (SELL_ORDER_ZUORDNUNG_PLAN C4, O5).
enum MarketOrderProfitText {
  static func issue(_ issue: OpenSellOrderIssue) -> String {
    switch issue {
    case .notAtHub:
      AppLocalization.text("the order is not at a configured hub")
    case .noOpenInflow:
      AppLocalization.text("no open purchase or production of the item at this hub")
    case .invalidPrice:
      AppLocalization.text("the price is no valid amount")
    }
  }

  /// "n units without an inflow: reason"; `nil` when every unit has one.
  static func unassigned(_ profit: CharacterMarketOrderProfit) -> String? {
    guard profit.unassignedUnits > 0 else { return nil }
    let reason = profit.issue.map(issue) ?? ""
    return AppLocalization.format(
      "%@ units without an inflow: %@", count(profit.unassignedUnits), reason)
  }

  static func productionHelp(
    _ profit: CharacterMarketOrderProfit,
    rows: [Int64: ProductionJobOverviewRow]
  ) -> String {
    var lines = profit.productionShares.map { share in
      let row = rows[share.jobID]
      return AppLocalization.format(
        "%@ · %@: %@ units at %@ per unit",
        row?.date.formatted(date: .abbreviated, time: .omitted)
          ?? AppLocalization.text("Unknown job"),
        row?.characterName ?? "—",
        count(share.quantity),
        cost(share.costPerUnit))
    }
    if let unassigned = unassigned(profit) { lines.append(unassigned) }
    return lines.isEmpty
      ? AppLocalization.text("No units of this order come from a production.")
      : lines.joined(separator: "\n")
  }

  static func logbookHelp(_ profit: CharacterMarketOrderProfit) -> String {
    let lines = profit.logbookShares.map { share in
      AppLocalization.format(
        "Bought %@: %@ units at %@ per unit",
        share.purchasedAt?.formatted(date: .abbreviated, time: .omitted) ?? "—",
        count(share.quantity),
        cost(share.costPerUnit))
    }
    return lines.isEmpty
      ? AppLocalization.text("No units of this order come from a logbook purchase.")
      : lines.joined(separator: "\n")
  }

  static func profitHelp(_ profit: CharacterMarketOrderProfit) -> String {
    var lines: [String]
    switch profit.potentialProfit {
    case .known:
      lines = [
        AppLocalization.text(
          "Net of the assigned units at the hub's current sales tax and broker fee minus their cost.")
      ]
    case .unknown:
      lines = [AppLocalization.text("Unknown: a share has no known cost or fee rate.")]
    case .notApplicable:
      lines = [AppLocalization.text("No unit of this order has an inflow.")]
    }
    if let unassigned = unassigned(profit) { lines.append(unassigned) }
    return lines.joined(separator: "\n")
  }

  /// "Potential profit ≈ X · n without value · n with units without an inflow".
  static func summary(_ summary: CharacterMarketOrderProfitSummary) -> String {
    var parts = [
      AppLocalization.format(
        "Potential profit ≈ %@", NetWorthValueFormat.isk(summary.potentialProfit))
    ]
    if summary.ordersWithoutValue > 0 {
      parts.append(
        AppLocalization.format("%lld without value", Int64(summary.ordersWithoutValue)))
    }
    if summary.ordersWithUnassignedUnits > 0 {
      parts.append(
        AppLocalization.format(
          "%lld with units without an inflow", Int64(summary.ordersWithUnassignedUnits)))
    }
    return parts.joined(separator: " · ")
  }

  static func count(_ value: Int64) -> String {
    value.formatted(.number.locale(AppLocalization.currentLanguage.locale))
  }

  static func cost(_ value: Double?) -> String {
    value.map { MarketOrderValueFormat.price($0) } ?? AppLocalization.text("unknown cost")
  }
}

/// "Market orders" (owner request 30.11.2026): the open buy and sell orders
/// of all connected characters from the stored ESI character sync.
struct MarketOrdersView: View {
  @Environment(RuntimeState.self) private var runtime
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \StoredCharacter.characterName)
  private var characters: [StoredCharacter]
  @Query private var orderSettings: [AppSetting]
  @State private var names: [Int64: String] = [:]
  /// Orders as stored; `overview` adds the evaluated origin and profit.
  @State private var storedOverview = CharacterMarketOrderOverview.empty
  @State private var overview = CharacterMarketOrderOverview.empty
  /// Production rows by job of the same load, for the tooltips; built once
  /// per load, not per cell.
  @State private var productionRowsByJob: [Int64: ProductionJobOverviewRow] = [:]
  /// The shared refresh of the production overview runs (O4 helper).
  @State private var isAssigning = false
  @State private var assignPending = false
  @State private var didTakeOverStoredSnapshots = false
  @State private var didBuild = false
  @State private var isSyncing = false
  @State private var syncMessage: String?
  /// Each table sorts on its own; kept while the view lives, also when a
  /// sync brings new orders.
  @State private var sellSortOrder = MarketOrdersView.defaultSortOrder
  @State private var buySortOrder = MarketOrdersView.defaultSortOrder

  static let defaultSortOrder = [
    CharacterMarketOrderComparator(column: .system),
    CharacterMarketOrderComparator(column: .item),
  ]

  init() {
    let prefix = AppSettingKey.openOrdersPrefix
    _orderSettings = Query(
      filter: #Predicate<AppSetting> { $0.key.starts(with: prefix) }
    )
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
    .navigationTitle(AppLocalization.text("Market orders"))
    .task(id: inputStamp) {
      await rebuild()
      await assignOrders()
    }
    .onChange(of: runtime.productionJobOverviewRevision) { _, _ in applyProfits() }
  }

  // MARK: Header and controls

  private var header: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text("Market orders")
        .appFont(.largeTitle.bold())
        .nexusPageTitle()
      Text(
        "Open buy and sell orders of all connected characters from the last ESI character sync. Total value is the remaining quantity times the price."
      )
      .foregroundStyle(DesignTokens.textSecondary)
      Text(
        "Sell orders show which productions and logbook purchases their units come from (oldest first) and what they would earn."
      )
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private var controls: some View {
    HStack(spacing: DesignTokens.spacingMD) {
      Button {
        Task { await synchronize() }
      } label: {
        Label("Refresh orders", systemImage: "arrow.clockwise")
      }
      .disabled(isSyncing || characters.isEmpty)
      .help(AppLocalization.text("Runs the character sync of all connected characters."))
      .accessibilityIdentifier("market-orders.refresh")
      if isSyncing {
        ProgressView().controlSize(.small)
      }
      if let syncMessage {
        Text(syncMessage)
          .appFont(.callout)
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  @ViewBuilder
  private var status: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      if let capturedAt = overview.oldestCapturedAt {
        Text(
          AppLocalization.format(
            "Retrieved: %@",
            capturedAt.formatted(date: .abbreviated, time: .shortened)
          )
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }
      ForEach(overview.characters.filter { $0.state != .fresh }) { character in
        Label(characterStateText(character), systemImage: "exclamationmark.triangle")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
      }
      if overview.unresolvedPlaceCount > 0 {
        Label(
          AppLocalization.format(
            "Orders without a resolved place: %lld. Structures without docking access stay unresolved; older data is completed by the next sync.",
            Int64(overview.unresolvedPlaceCount)
          ),
          systemImage: "mappin.slash"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }
      if overview.missingTotalQuantityCount > 0 {
        Label(
          AppLocalization.format(
            "Orders without an original quantity: %lld. The next sync records it.",
            Int64(overview.missingTotalQuantityCount)
          ),
          systemImage: "info.circle"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  private func characterStateText(
    _ character: CharacterMarketOrderOverview.CharacterStatus
  ) -> String {
    let reason: String
    switch character.state {
    case .fresh, .partial:
      reason = AppLocalization.text("orders only partly loaded")
    case .stale:
      reason = AppLocalization.text("latest sync failed, last known orders shown")
    case .forbidden:
      reason = AppLocalization.text("permission to read market orders missing")
    case .unavailable:
      reason = AppLocalization.text("no orders loaded yet")
    }
    return "\(character.characterName): \(reason)"
  }

  // MARK: Content

  @ViewBuilder
  private var content: some View {
    if characters.isEmpty {
      Label(
        "No character connected. Connect a character under Data & Settings → ESI.",
        systemImage: "person.crop.circle.badge.questionmark"
      )
      .foregroundStyle(DesignTokens.textSecondary)
    } else if !didBuild {
      ProgressView("Loading market orders…")
        .frame(maxWidth: .infinity, alignment: .center)
    } else {
      tables
    }
  }

  /// Sell orders on top, buy orders below; both fit the page and scroll on
  /// their own.
  private var tables: some View {
    GeometryReader { geometry in
      let spacing = DesignTokens.spacingMD
      let available = max(0, geometry.size.height - spacing)
      let sellHeight =
        available
        * MarketOrderTableLayout.sellShare(
          sellCount: overview.sellCount,
          buyCount: overview.buyCount
        )
      VStack(alignment: .leading, spacing: spacing) {
        orderSection(isBuy: false)
          .frame(height: sellHeight)
        orderSection(isBuy: true)
          .frame(height: available - sellHeight)
      }
    }
  }

  private func orderSection(isBuy: Bool) -> some View {
    let rows = isBuy ? overview.buyRows : overview.sellRows
    return VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text(
        AppLocalization.format(
          isBuy ? "Buy orders: %lld · %@" : "Sell orders: %lld · %@",
          Int64(rows.count),
          NetWorthValueFormat.isk(isBuy ? overview.buyTotal : overview.sellTotal)
        )
      )
      .appFont(.headline)
      .monospacedDigit()
      if !isBuy {
        profitStatus
      }
      if rows.isEmpty {
        Label {
          Text(AppLocalization.text(isBuy ? "No open buy orders." : "No open sell orders."))
        } icon: {
          Image(systemName: "tray")
        }
        .foregroundStyle(DesignTokens.textSecondary)
      } else {
        Group {
          if isBuy {
            Table(rows.sorted(using: buySortOrder), sortOrder: $buySortOrder) {
              orderColumns
            }
          } else {
            Table(rows.sorted(using: sellSortOrder), sortOrder: $sellSortOrder) {
              orderColumns
              originColumns
            }
          }
        }
        .accessibilityIdentifier(isBuy ? "market-orders.buy-table" : "market-orders.sell-table")
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  /// Origin and potential profit of the sell orders.
  @ViewBuilder
  private var profitStatus: some View {
    if isAssigning {
      HStack(spacing: DesignTokens.spacingXS) {
        ProgressView().controlSize(.small)
        Text("Assigning the orders to productions and logbook purchases…")
      }
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
    if runtime.productionJobOverviewState == .failed {
      Label(
        AppLocalization.text(
          "The production overview could not be loaded, so the origin and profit of the orders are unknown."),
        systemImage: "exclamationmark.triangle"
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.caution)
    } else if let summary = overview.profitSummary {
      Text(verbatim: MarketOrderProfitText.summary(summary))
        .appFont(.callout)
        .monospacedDigit()
        .foregroundStyle(
          summary.potentialProfit < 0 ? DesignTokens.negative : DesignTokens.textPrimary)
        .help(
          AppLocalization.text(
            "Sum of the known potential profits of the sell orders; units without an inflow are not valued."))
    }
  }

  @TableColumnBuilder<CharacterMarketOrderRow, CharacterMarketOrderComparator>
  private var orderColumns:
    some TableColumnContent<CharacterMarketOrderRow, CharacterMarketOrderComparator>
  {
    TableColumn(
      "Character", sortUsing: CharacterMarketOrderComparator(column: .character)
    ) { row in
      EVEEntityText(value: row.characterName, font: .callout, lineLimit: 1)
    }
    .width(min: 90, ideal: 130)
    TableColumn("System", sortUsing: CharacterMarketOrderComparator(column: .system)) { row in
      systemCell(row)
    }
    .width(min: 70, ideal: 100)
    TableColumn(
      "Station/structure", sortUsing: CharacterMarketOrderComparator(column: .location)
    ) { row in
      locationCell(row)
    }
    .width(min: 140, ideal: 220)
    TableColumn("Item", sortUsing: CharacterMarketOrderComparator(column: .item)) { row in
      itemCell(row)
    }
    .width(min: 160, ideal: 220)
    TableColumn(
      "Quantity (remaining / original)",
      sortUsing: CharacterMarketOrderComparator(column: .quantity)
    ) { row in
      Text(MarketOrderValueFormat.quantity(remaining: row.volumeRemain, total: row.volumeTotal))
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
    .width(min: 150, ideal: 210)
    TableColumn("Price", sortUsing: CharacterMarketOrderComparator(column: .price)) { row in
      Text(MarketOrderValueFormat.price(row.price))
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
    .width(min: 100, ideal: 130)
    TableColumn(
      "Total value", sortUsing: CharacterMarketOrderComparator(column: .totalValue)
    ) { row in
      Text(NetWorthValueFormat.isk(row.totalValue))
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
    .width(min: 100, ideal: 140)
  }

  @TableColumnBuilder<CharacterMarketOrderRow, CharacterMarketOrderComparator>
  private var originColumns:
    some TableColumnContent<CharacterMarketOrderRow, CharacterMarketOrderComparator>
  {
    TableColumn(
      "From production", sortUsing: CharacterMarketOrderComparator(column: .productionUnits)
    ) { row in
      profitCell(row) { profit in
        Text(verbatim: MarketOrderProfitText.count(profit.productionUnits))
          .help(MarketOrderProfitText.productionHelp(profit, rows: productionRowsByJob))
      }
    }
    .width(min: 90, ideal: 110)
    TableColumn(
      "From logbook", sortUsing: CharacterMarketOrderComparator(column: .logbookUnits)
    ) { row in
      profitCell(row) { profit in
        Text(verbatim: MarketOrderProfitText.count(profit.logbookUnits))
          .help(MarketOrderProfitText.logbookHelp(profit))
      }
    }
    .width(min: 80, ideal: 100)
    TableColumn("Cost/unit", sortUsing: CharacterMarketOrderComparator(column: .costPerUnit)) {
      row in
      profitCell(row) { profit in
        switch profit.costPerUnit {
        case .known(let value):
          Text(verbatim: MarketOrderValueFormat.price(value))
        case .unknown:
          Text(verbatim: "–")
            .foregroundStyle(DesignTokens.textSecondary)
            .help(AppLocalization.text("Unknown: a share has no known cost."))
        case .notApplicable:
          Text(verbatim: "—").foregroundStyle(DesignTokens.textSecondary)
        }
      }
    }
    .width(min: 100, ideal: 130)
    TableColumn(
      "Pot. profit", sortUsing: CharacterMarketOrderComparator(column: .potentialProfit)
    ) { row in
      profitCell(row) { profit in
        Group {
          switch profit.potentialProfit {
          case .known(let value):
            Text(verbatim: NetWorthValueFormat.isk(value))
              .foregroundStyle(value < 0 ? DesignTokens.negative : DesignTokens.positive)
          case .unknown:
            Text(verbatim: "–").foregroundStyle(DesignTokens.textSecondary)
          case .notApplicable:
            Text(verbatim: "—").foregroundStyle(DesignTokens.textSecondary)
          }
        }
        .help(MarketOrderProfitText.profitHelp(profit))
      }
    }
    .width(min: 110, ideal: 140)
  }

  /// A cell of an evaluated sell order; „…“ while the orders are assigned,
  /// „–“ when the origin is unknown.
  @ViewBuilder
  private func profitCell<Content: View>(
    _ row: CharacterMarketOrderRow,
    @ViewBuilder content: (CharacterMarketOrderProfit) -> Content
  ) -> some View {
    Group {
      if let profit = row.profit {
        content(profit)
      } else if isAssigning {
        Text(verbatim: "…").foregroundStyle(DesignTokens.textSecondary)
      } else {
        Text(verbatim: "–")
          .foregroundStyle(DesignTokens.textSecondary)
          .help(
            AppLocalization.text(
              "Not assigned yet: the order is newer than the last assignment or the production overview could not be loaded."))
      }
    }
    .monospacedDigit()
    .frame(maxWidth: .infinity, alignment: .trailing)
  }


  @ViewBuilder
  private func systemCell(_ row: CharacterMarketOrderRow) -> some View {
    if let name = row.solarSystemName {
      EVEEntityText(value: name, font: .callout, lineLimit: 1)
    } else {
      Text(verbatim: "—")
        .foregroundStyle(DesignTokens.textSecondary)
        .help(AppLocalization.text("The solar system of this order is not resolved."))
    }
  }

  @ViewBuilder
  private func locationCell(_ row: CharacterMarketOrderRow) -> some View {
    if let name = row.locationName {
      EVEEntityText(value: name, font: .callout, lineLimit: 1)
    } else {
      Text(AppLocalization.format("Unresolved location (ID %lld)", row.locationID))
        .foregroundStyle(DesignTokens.textSecondary)
        .lineLimit(1)
        .help(
          AppLocalization.text(
            "The station or structure is not resolved, for example without docking access."
          )
        )
    }
  }

  @ViewBuilder
  private func itemCell(_ row: CharacterMarketOrderRow) -> some View {
    if let name = row.typeName {
      EVEItemText(
        value: name,
        typeID: row.typeID,
        font: .callout,
        lineLimit: 1,
        iconSize: 18
      )
    } else {
      Text(AppLocalization.format("Unresolved type (ID %lld)", row.typeID))
        .foregroundStyle(DesignTokens.textSecondary)
        .lineLimit(1)
        .help(AppLocalization.text("The active SDE has no name for this type."))
    }
  }

  // MARK: Loading

  /// Changes whenever a sync stores new orders or the characters change.
  private var inputStamp: String {
    let characterStamp = characters.map {
      "\($0.characterID):\($0.characterName):\($0.lastSyncAt?.timeIntervalSince1970 ?? -1)"
    }
    let orderStamp = orderSettings.map { "\($0.key):\($0.value.count)" }.sorted()
    return (characterStamp + orderStamp).joined(separator: "|")
  }

  private func rebuild() async {
    let inputs = StoredOpenOrders.inputs(characters: characters, settings: orderSettings)
    let typeIDs = Set(inputs.flatMap { $0.orders.value?.map(\.typeID) ?? [] })
    let missing = typeIDs.subtracting(names.keys)
    if !missing.isEmpty {
      let resolved = await runtime.resolveAssetTypeNames(missing)
      guard !Task.isCancelled else { return }
      names.merge(resolved) { current, _ in current }
    }
    storedOverview = CharacterMarketOrderOverview.build(inputs: inputs, typeNames: names)
    applyProfits()
    didBuild = true
  }

  /// The evaluated origin and profit of the last overview load.
  private func applyProfits() {
    overview = storedOverview.withProfits(runtime.productionOpenSellOrderProfits)
    productionRowsByJob = Dictionary(
      runtime.productionJobOverviewRows.map { ($0.jobID, $0) },
      uniquingKeysWith: { first, _ in first })
  }

  /// The shared refresh of the production overview (matching, rows,
  /// valuation chain) gives the origin and profit of the sell orders. A
  /// request while it runs follows right after.
  private func assignOrders() async {
    guard !characters.isEmpty else { return }
    guard !isAssigning else {
      assignPending = true
      return
    }
    isAssigning = true
    repeat {
      assignPending = false
      let takeOver = !didTakeOverStoredSnapshots
      didTakeOverStoredSnapshots = true
      await ProductionJobDataRefresh(runtime: runtime, modelContext: modelContext)
        .refreshOverviewWithMatching(takeOverStoredSnapshots: takeOver)
    } while assignPending
    isAssigning = false
    applyProfits()
  }

  private func synchronize() async {
    guard !isSyncing else { return }
    isSyncing = true
    syncMessage = nil
    defer { isSyncing = false }
    let result = await CharacterBatchSynchronizer.synchronize(
      characters: characters,
      runtime: runtime,
      modelContext: modelContext
    )
    syncMessage = AppLocalization.format(
      "%lld of %lld characters synchronized.",
      Int64(result.synchronizedCount),
      Int64(result.totalCount)
    )
  }
}
