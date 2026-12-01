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

/// "Market orders" (owner request 30.11.2026): the open buy and sell orders
/// of all connected characters from the stored ESI character sync.
struct MarketOrdersView: View {
  @Environment(RuntimeState.self) private var runtime
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \StoredCharacter.characterName)
  private var characters: [StoredCharacter]
  @Query private var orderSettings: [AppSetting]
  @State private var names: [Int64: String] = [:]
  @State private var overview = CharacterMarketOrderOverview.empty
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
    .task(id: inputStamp) { await rebuild() }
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
      if rows.isEmpty {
        Label {
          Text(AppLocalization.text(isBuy ? "No open buy orders." : "No open sell orders."))
        } icon: {
          Image(systemName: "tray")
        }
        .foregroundStyle(DesignTokens.textSecondary)
      } else {
        orderTable(rows, sortOrder: isBuy ? $buySortOrder : $sellSortOrder)
          .accessibilityIdentifier(
            isBuy ? "market-orders.buy-table" : "market-orders.sell-table")
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private func orderTable(
    _ rows: [CharacterMarketOrderRow],
    sortOrder: Binding<[CharacterMarketOrderComparator]>
  ) -> some View {
    Table(rows.sorted(using: sortOrder.wrappedValue), sortOrder: sortOrder) {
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
    let inputs = characters.map { character in
      CharacterMarketOrderInput(
        character: CharacterIdentity(
          id: character.characterID,
          name: character.characterName,
          corporationID: character.corporationID
        ),
        orders: storedOrders(character)
      )
    }
    let typeIDs = Set(inputs.flatMap { $0.orders.value?.map(\.typeID) ?? [] })
    let missing = typeIDs.subtracting(names.keys)
    if !missing.isEmpty {
      let resolved = await runtime.resolveAssetTypeNames(missing)
      guard !Task.isCancelled else { return }
      names.merge(resolved) { current, _ in current }
    }
    overview = CharacterMarketOrderOverview.build(inputs: inputs, typeNames: names)
    didBuild = true
  }

  private func storedOrders(_ character: StoredCharacter) -> Sourced<[ESICharacterOrderDTO]> {
    let key = AppSettingKey.openOrders(characterID: character.characterID)
    guard
      let encoded = orderSettings.first(where: { $0.key == key })?.value,
      let data = Data(base64Encoded: encoded),
      let value = try? JSONDecoder().decode(Sourced<[ESICharacterOrderDTO]>.self, from: data)
    else {
      return Sourced(
        state: .unavailable,
        value: nil,
        source: SourceIdentity(
          provider: "ESI",
          version: EVEConstants.esiCompatibilityDate,
          capturedAt: character.lastSyncAt ?? .distantPast
        ),
        diagnostics: ["orders.not-synchronized"]
      )
    }
    return value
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
