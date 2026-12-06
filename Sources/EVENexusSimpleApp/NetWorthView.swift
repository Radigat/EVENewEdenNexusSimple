import EVENexusCore
import Foundation
import SwiftData
import SwiftUI

private struct NetWorthComponentDelta: Identifiable {
  let component: NetWorthComponent
  let value: Double

  var id: NetWorthComponent { component }
}

/// History range of the net-worth charts, shared by the Net Worth view and
/// the Dashboard (plan DB3).
enum NetWorthHistoryRange: Int, CaseIterable, Identifiable {
  case seven = 7
  case thirty = 30
  case ninety = 90
  case all = 0

  var id: Int { rawValue }

  var title: String {
    switch self {
    case .seven: AppLocalization.text("7D")
    case .thirty: AppLocalization.text("30D")
    case .ninety: AppLocalization.text("90D")
    case .all: AppLocalization.text("All")
    }
  }

  /// Snapshots of the range, counted back from the latest snapshot: the last
  /// `rawValue` days including the day of the latest snapshot. `history` is
  /// sorted by capture time; `.all` keeps everything.
  func filter(
    _ history: [DashboardWealthSnapshot],
    calendar: Calendar = .current
  ) -> [DashboardWealthSnapshot] {
    guard self != .all,
      let end = history.last?.capturedAt,
      let start = calendar.date(
        byAdding: .day,
        value: -(rawValue - 1),
        to: end
      )
    else { return history }
    return history.filter { $0.capturedAt >= start }
  }
}

/// Change of the known total net worth inside a range (plan DB3): the last
/// minus the first snapshot with a known total.
struct NetWorthRangeChange: Equatable {
  let absolute: Double
  /// Relative to the first known total; `nil` unless that total is positive.
  let relative: Double?
  /// The first or the last compared snapshot is not completely valued, so
  /// the change compares known components only.
  let comparesKnownComponentsOnly: Bool
  let from: Date
  let to: Date

  /// `nil` without two snapshots that both have a finite known total.
  static func change(in snapshots: [DashboardWealthSnapshot]) -> Self? {
    let known = snapshots.filter { $0.knownTotalValue?.isFinite == true }
    guard known.count > 1,
      let first = known.first, let last = known.last,
      let firstValue = first.knownTotalValue,
      let lastValue = last.knownTotalValue
    else { return nil }
    let absolute = lastValue - firstValue
    return Self(
      absolute: absolute,
      relative: firstValue > 0 ? absolute / firstValue : nil,
      comparesKnownComponentsOnly: !first.isComplete || !last.isComplete,
      from: first.capturedAt,
      to: last.capturedAt
    )
  }
}

/// ISK formats of the net-worth views, shared with the Dashboard.
enum NetWorthValueFormat {
  /// In the app language, like the market views (plan DB7, finding B5).
  static func isk(
    _ value: Double,
    locale: Locale = AppLocalization.currentLanguage.locale
  ) -> String {
    value.formatted(
      .currency(code: "ISK").precision(.fractionLength(0)).locale(locale)
    )
  }

  static func signedISK(
    _ value: Double,
    locale: Locale = AppLocalization.currentLanguage.locale
  ) -> String {
    "\(value >= 0 ? "+" : "−")\(isk(abs(value), locale: locale))"
  }

  static func signedPercent(_ value: Double) -> String {
    let formatted = abs(value).formatted(
      .percent
        .locale(AppLocalization.currentLanguage.locale)
        .precision(.fractionLength(1))
    )
    return "\(value >= 0 ? "+" : "−")\(formatted)"
  }
}

private enum NetWorthHistoryMode: String, CaseIterable, Identifiable {
  case total
  case components
  case character

  var id: Self { self }

  var title: LocalizedStringKey {
    switch self {
    case .total: "Total"
    case .components: "Components"
    case .character: "Per Character"
    }
  }
}

private enum NetWorthComponent: String, CaseIterable, Identifiable {
  case wallet
  case assets
  case orders
  case escrow
  case contracts
  case courier
  case industryInProgress
  case corporationWallet
  case corporationAssets

  var id: Self { self }

  var title: LocalizedStringKey {
    switch self {
    case .wallet: "Wallet"
    case .assets: "Assets"
    case .orders: "Sell orders"
    case .escrow: "Buy-order escrow"
    case .contracts: "Contracts"
    case .courier: "In transit"
    case .industryInProgress: "In production"
    case .corporationWallet: "Corp Wallet"
    case .corporationAssets: "Corp Assets"
    }
  }

  var icon: String {
    switch self {
    case .wallet: "creditcard.fill"
    case .assets: "shippingbox.fill"
    case .orders: "chart.bar.doc.horizontal.fill"
    case .escrow: "lock.fill"
    case .contracts: "doc.text.fill"
    case .courier: "truck.box.fill"
    case .industryInProgress: "gearshape.2.fill"
    case .corporationWallet: "building.columns.fill"
    case .corporationAssets: "building.2.fill"
    }
  }

  var color: Color {
    switch self {
    case .wallet: Color(red: 0.29, green: 0.62, blue: 1)
    case .assets: DesignTokens.positive
    case .orders: DesignTokens.highlight
    case .escrow: Color(red: 0.98, green: 0.45, blue: 0.09)
    case .contracts: Color(red: 0.91, green: 0.47, blue: 0.90)
    case .courier: Color(red: 0.18, green: 0.78, blue: 0.72)
    case .industryInProgress: Color(red: 0.95, green: 0.72, blue: 0.18)
    case .corporationWallet: Color(red: 0.65, green: 0.55, blue: 0.98)
    case .corporationAssets: Color(red: 0.55, green: 0.36, blue: 0.96)
    }
  }

  func value(in snapshot: DashboardWealthSnapshot) -> Double? {
    switch self {
    case .wallet:
      snapshot.walletTotal
        ?? componentTotal(
          snapshot.characters.map(\.walletValue)
        )
    case .assets:
      snapshot.assetTotal
        ?? componentTotal(
          snapshot.characters.map(\.assetValue)
        )
    case .orders:
      snapshot.ordersTotal
        ?? componentTotal(
          snapshot.characters.map(\.ordersValue)
        )
    case .escrow:
      snapshot.escrowTotal
        ?? componentTotal(
          snapshot.characters.map(\.escrowValue)
        )
    case .contracts: snapshot.contractsTotal
    case .courier: snapshot.courierTotal
    case .industryInProgress: snapshot.industryInProgressTotal
    case .corporationWallet: snapshot.corporationWalletTotal
    case .corporationAssets: snapshot.corporationAssetTotal
    }
  }

  func value(in character: DashboardWealthCharacterValue) -> Double? {
    switch self {
    case .wallet: character.walletValue
    case .assets: character.assetValue
    case .orders: character.ordersValue
    case .escrow: character.escrowValue
    case .contracts: character.contractsValue
    case .courier: character.courierValue
    case .industryInProgress: character.industryInProgressValue
    case .corporationWallet, .corporationAssets: nil
    }
  }

  private func componentTotal(_ values: [Double?]) -> Double? {
    let known = values.compactMap { $0 }
    return known.isEmpty ? nil : known.reduce(0, +)
  }
}

struct NetWorthView: View {
  @Environment(RuntimeState.self) private var runtime
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \StoredCharacter.characterName)
  private var characters: [StoredCharacter]
  @Query(sort: \AppSetting.key)
  private var settings: [AppSetting]

  @State private var selectedRange: NetWorthHistoryRange = .thirty
  @State private var selectedMode: NetWorthHistoryMode = .total
  @State private var selectedComponents: Set<NetWorthComponent> = [
    .assets, .industryInProgress,
  ]
  @State private var selectedSnapshotID: UUID?
  @State private var pendingDeletion: DashboardWealthSnapshot?
  @State private var isCapturing = false
  @State private var captureMessage: String?
  @State private var localError: String?
  @State private var unpricedDetails: DashboardWealthCharacterValue?
  private var wealthHistoryCache: DashboardWealthHistoryCache { .shared }
  @State private var characterSort = AppTableSortDescriptor(
    column: NetWorthCharacterSortColumn.character,
    direction: .ascending
  )

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
        header
        if characters.isEmpty {
          emptyState
        } else {
          summary
          historyPanel
          characterBreakdown
          snapshotList
          calculationBasis
        }
      }
      .frame(maxWidth: 1_440, alignment: .leading)
      .frame(maxWidth: .infinity, alignment: .top)
      .padding(DesignTokens.spacingLG)
    }
    .navigationTitle(AppLocalization.text("Net Worth"))
    .popover(item: $unpricedDetails) { character in
      unpricedDetailsPanel(character)
    }
    .task(id: wealthInputIdentity) {
      await captureCurrentSnapshot(isManual: false)
    }
    .confirmationDialog(
      "Delete net-worth snapshot?",
      isPresented: Binding(
        get: { pendingDeletion != nil },
        set: { if !$0 { pendingDeletion = nil } }
      ),
      titleVisibility: .visible
    ) {
      Button("Delete Snapshot", role: .destructive) {
        deletePendingSnapshot()
      }
      Button("Cancel", role: .cancel) {
        pendingDeletion = nil
      }
    } message: {
      Text(
        "This removes the selected local history point for all characters. Current ESI data is not deleted."
      )
    }
  }

  private var header: some View {
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .top, spacing: DesignTokens.spacingLG) {
        heading
        Spacer(minLength: DesignTokens.spacingMD)
        rangeAndCaptureControls
      }
      VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
        heading
        rangeAndCaptureControls
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }

  private var heading: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text("Net Worth History")
        .appFont(.largeTitle.bold())
        .nexusPageTitle()
      Text(
        "Daily snapshots of personal and accessible corporation value, including contracts and courier collateral."
      )
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private var rangeAndCaptureControls: some View {
    HStack(spacing: DesignTokens.spacingSM) {
      Picker("History range", selection: $selectedRange) {
        ForEach(NetWorthHistoryRange.allCases) { range in
          Text(range.title).tag(range)
        }
      }
      .pickerStyle(.segmented)
      .frame(width: 260)
      .accessibilityIdentifier("net-worth.range")

      Button {
        Task { await captureCurrentSnapshot(isManual: true) }
      } label: {
        if isCapturing {
          ProgressView().controlSize(.small)
        } else {
          Label("Take Snapshot Now", systemImage: "camera.metering.center.weighted")
        }
      }
      .buttonStyle(.borderedProminent)
      .disabled(isCapturing)
      .accessibilityIdentifier("net-worth.capture")
    }
  }

  private var emptyState: some View {
    AppUnavailableView {
      Label("No characters connected", systemImage: "person.crop.circle.badge.plus")
    } description: {
      Text("Connect and synchronize at least one character to start the net-worth history.")
    }
  }

  @ViewBuilder
  private var summary: some View {
    if let snapshot = currentSnapshot {
      VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
        HStack(alignment: .firstTextBaseline) {
          VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
            NexusPanelTitle(
              isDisplayComplete(snapshot) ? "Total net worth" : "Known net worth"
            )
            Text(
              snapshot.knownTotalValue.map(formatISK)
                ?? AppLocalization.text("Unavailable")
            )
            .appFont(.system(size: 34, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(DesignTokens.highlight)
            if let change = latestChange {
              Label(
                signedISK(change),
                systemImage: change >= 0 ? "arrow.up.right" : "arrow.down.right"
              )
              .appFont(.callout.weight(.semibold).monospacedDigit())
              .foregroundStyle(
                change >= 0 ? DesignTokens.positive : DesignTokens.negative
              )
            }
          }
          Spacer()
          freshnessPill(
            isDisplayComplete(snapshot) ? snapshot.freshness : .partial,
            text: isDisplayComplete(snapshot) ? "Complete" : "Known components"
          )
        }
        LazyVGrid(
          columns: [
            GridItem(.adaptive(minimum: 178), spacing: DesignTokens.spacingSM)
          ],
          alignment: .leading,
          spacing: DesignTokens.spacingSM
        ) {
          ForEach(NetWorthComponent.allCases) { component in
            componentCard(component, snapshot: snapshot)
          }
        }
        if !isDisplayComplete(snapshot) {
          Label(
            "The total is partial. Unavailable components are not treated as zero.",
            systemImage: "exclamationmark.triangle.fill"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
        }
        if let transit = snapshot.assetTransit {
          transitNotice(
            transit,
            showsRevaluation: snapshot.id == runtime.dashboardWealthSnapshot?.id
          )
        }
      }
      .padding(DesignTokens.spacingMD)
      .nexusPanelSurface(.flat)
    }
    if let captureMessage {
      Label(captureMessage, systemImage: "checkmark.circle.fill")
        .appFont(.caption)
        .foregroundStyle(DesignTokens.positive)
    }
    if let localError {
      Label(localError, systemImage: "exclamationmark.triangle.fill")
        .appFont(.caption)
        .foregroundStyle(DesignTokens.negative)
    }
  }

  private func componentCard(
    _ component: NetWorthComponent,
    snapshot: DashboardWealthSnapshot
  ) -> some View {
    let value = component.value(in: snapshot)
    let complete = componentIsComplete(component, snapshot: snapshot)
    return VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      HStack {
        Label {
          Text(component.title)
        } icon: {
          Image(systemName: component.icon)
            .foregroundStyle(component.color)
        }
        .appFont(.caption.weight(.semibold))
        Spacer()
        Circle()
          .fill(complete ? DesignTokens.positive : DesignTokens.caution)
          .frame(width: 6, height: 6)
          .accessibilityHidden(true)
      }
      Text(value.map(formatISK) ?? AppLocalization.text("Unavailable"))
        .appFont(.callout.weight(.semibold).monospacedDigit())
        .foregroundStyle(
          value == nil ? DesignTokens.textSecondary : DesignTokens.textPrimary
        )
      Text(componentStatus(component, snapshot: snapshot))
        .appFont(.caption2)
        .foregroundStyle(
          complete ? DesignTokens.textSecondary : DesignTokens.caution
        )
        .lineLimit(2)
      if component == .assets || component == .corporationAssets {
        let excluded =
          component == .assets
          ? snapshot.characters.reduce(0) { $0 + $1.excludedBlueprintCopyCount }
          : snapshot.corporationAssetCoverage?.excludedBlueprintCopyCount ?? 0
        if excluded > 0 {
          Text(
            AppLocalization.format(
              "%lld BPC stacks without plausible contract price", Int64(excluded)
            )
          )
            .appFont(.caption2)
            .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      if component == .assets, let transit = snapshot.assetTransit {
        Text(
          AppLocalization.format(
            "Possibly in transit, not counted: %@", transitValueText(transit)
          )
        )
        .appFont(.caption2)
        .foregroundStyle(DesignTokens.caution)
      }
    }
    .padding(DesignTokens.spacingSM)
    .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
    .accessibilityElement(children: .combine)
  }

  private var historyPanel: some View {
    Panel(title: "Net worth over time") {
      ViewThatFits(in: .horizontal) {
        HStack {
          modePicker
          Spacer()
          chartLegend
        }
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          modePicker
          chartLegend
        }
      }

      if filteredHistory.isEmpty {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          Label(
            "No net-worth snapshots have been captured yet.",
            systemImage: "chart.xyaxis.line"
          )
          .foregroundStyle(DesignTokens.textSecondary)
          Button("Take First Snapshot") {
            Task { await captureCurrentSnapshot(isManual: true) }
          }
          .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, minHeight: 240, alignment: .center)
      } else {
        NetWorthHistoryChart(
          snapshots: filteredHistory,
          mode: selectedMode,
          selectedComponents: selectedComponents,
          selectedSnapshotID: $selectedSnapshotID
        )
        .frame(minHeight: 390)
        .accessibilityIdentifier("net-worth.chart")

        if hasChangingCoverage {
          Label(
            "Component coverage changes inside this range. The total line shows the known value on each day; unavailable components remain gaps, not zero.",
            systemImage: "exclamationmark.triangle"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
        }

        if let selectedChartSnapshot {
          selectedSnapshotDetails(selectedChartSnapshot)
        }
      }
    }
  }

  private var modePicker: some View {
    Picker("Chart mode", selection: $selectedMode) {
      ForEach(NetWorthHistoryMode.allCases) { mode in
        Text(mode.title).tag(mode)
      }
    }
    .pickerStyle(.segmented)
    .frame(width: 270)
    .accessibilityIdentifier("net-worth.mode")
  }

  @ViewBuilder
  private var chartLegend: some View {
    switch selectedMode {
    case .total:
      HStack(spacing: DesignTokens.spacingSM) {
        Label("Known net worth", systemImage: "chart.line.uptrend.xyaxis")
          .foregroundStyle(DesignTokens.textSecondary)
        if filteredHistory.contains(where: { $0.assetTransit != nil }) {
          Label("Ring: provisional, possible hand-over", systemImage: "circle")
            .foregroundStyle(DesignTokens.caution)
        }
      }
      .appFont(.caption)
    case .components:
      ScrollView(.horizontal) {
        HStack(spacing: DesignTokens.spacingXS) {
          ForEach(visibleComponents) { component in
            Button {
              toggleComponent(component)
            } label: {
              Label {
                Text(component.title)
              } icon: {
                Circle().fill(component.color).frame(width: 7, height: 7)
              }
              .appFont(.caption2)
              .padding(.horizontal, DesignTokens.spacingXS)
              .padding(.vertical, 4)
              .background(
                selectedComponents.contains(component)
                  ? component.color.opacity(0.14) : Color.clear
              )
              .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .foregroundStyle(
              selectedComponents.contains(component)
                ? DesignTokens.textPrimary : DesignTokens.textSecondary
            )
            .accessibilityValue(
              selectedComponents.contains(component) ? "Shown" : "Hidden"
            )
          }
        }
      }
      .scrollIndicators(.hidden)
    case .character:
      Text("One line per character")
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func toggleComponent(_ component: NetWorthComponent) {
    if selectedComponents.contains(component) {
      guard selectedComponents.count > 1 else { return }
      selectedComponents.remove(component)
    } else {
      selectedComponents.insert(component)
    }
  }

  private func selectedSnapshotDetails(
    _ snapshot: DashboardWealthSnapshot
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Divider()
      HStack(alignment: .firstTextBaseline) {
        Text(snapshot.capturedAt.formatted(date: .long, time: .shortened))
          .appFont(.headline)
        Spacer()
        Text(
          snapshot.knownTotalValue.map(formatISK)
            ?? AppLocalization.text("Unavailable")
        )
        .appFont(.headline.monospacedDigit())
      }
      if let transit = snapshot.assetTransit {
        transitNotice(transit, showsRevaluation: false)
      }
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: 170))],
        alignment: .leading,
        spacing: DesignTokens.spacingSM
      ) {
        ForEach(NetWorthComponent.allCases) { component in
          if let value = component.value(in: snapshot) {
            HStack {
              Circle().fill(component.color).frame(width: 7, height: 7)
              Text(component.title)
                .foregroundStyle(DesignTokens.textSecondary)
              Spacer()
              Text(formatISK(value)).monospacedDigit()
            }
            .appFont(.caption)
          }
        }
      }
      let deltas = componentDeltas(for: snapshot)
      if !deltas.isEmpty {
        Text("Change by component")
          .appFont(.caption.weight(.semibold))
          .textCase(.uppercase)
          .tracking(1)
          .foregroundStyle(DesignTokens.textSecondary)
        ForEach(deltas) { delta in
          HStack {
            Text(delta.component.title)
            Spacer()
            Text(signedISK(delta.value))
              .monospacedDigit()
              .foregroundStyle(
                delta.value >= 0 ? DesignTokens.positive : DesignTokens.negative
              )
          }
          .appFont(.caption)
        }
      }
    }
  }

  private var characterBreakdown: some View {
    Panel(title: "Per character") {
      if let snapshot = currentSnapshot {
        ScrollView(.horizontal) {
          VStack(alignment: .leading, spacing: 0) {
            characterHeader
            Divider()
            let sortedCharacters = sortedCharacters(snapshot.characters)
            ForEach(sortedCharacters) { character in
              characterRow(character)
              if character.id != sortedCharacters.last?.id {
                Divider()
              }
            }
          }
          .frame(width: Self.characterTableWidth, alignment: .leading)
        }
      } else {
        Text("No current valuation is available.")
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  private var characterHeader: some View {
    HStack(spacing: DesignTokens.spacingSM) {
      characterSortHeader("Character", column: .character)
        .frame(width: Self.characterColumnWidth, alignment: .leading)
      characterSortHeader("Wallet", column: .wallet)
        .frame(width: 130, alignment: .trailing)
      characterSortHeader("Assets", column: .assets)
        .frame(width: 130, alignment: .trailing)
      characterSortHeader("Sell orders", column: .orders)
        .frame(width: 130, alignment: .trailing)
      characterSortHeader("Escrow", column: .escrow)
        .frame(width: 130, alignment: .trailing)
      characterSortHeader("Contracts", column: .contracts)
        .frame(width: 130, alignment: .trailing)
      characterSortHeader("In transit", column: .courier)
        .frame(width: 130, alignment: .trailing)
      characterSortHeader("In production", column: .industryInProgress)
        .frame(width: 140, alignment: .trailing)
      characterSortHeader("Total", column: .total)
        .frame(width: 145, alignment: .trailing)
      characterSortHeader("State", column: .state)
        .frame(width: 95, alignment: .trailing)
    }
    .appFont(.caption.weight(.semibold))
    .textCase(.uppercase)
    .tracking(0.8)
    .foregroundStyle(DesignTokens.textSecondary)
    .padding(.vertical, DesignTokens.spacingSM)
  }

  private func characterSortHeader(
    _ title: LocalizedStringKey,
    column: NetWorthCharacterSortColumn
  ) -> some View {
    SortableTableHeader(
      title: title,
      column: column,
      sort: $characterSort,
      alignment: column == .character ? .leading : .trailing
    )
  }

  private func sortedCharacters(
    _ characters: [DashboardWealthCharacterValue]
  ) -> [DashboardWealthCharacterValue] {
    characters.sorted { lhs, rhs in
      let ordered: Bool?
      switch characterSort.column {
      case .character:
        ordered = compareCharacterValues(lhs.characterName, rhs.characterName)
      case .wallet:
        ordered = compareOptionalCharacterValues(lhs.walletValue, rhs.walletValue)
      case .assets:
        ordered = compareOptionalCharacterValues(lhs.assetValue, rhs.assetValue)
      case .orders:
        ordered = compareOptionalCharacterValues(lhs.ordersValue, rhs.ordersValue)
      case .escrow:
        ordered = compareOptionalCharacterValues(lhs.escrowValue, rhs.escrowValue)
      case .contracts:
        ordered = compareOptionalCharacterValues(lhs.contractsValue, rhs.contractsValue)
      case .courier:
        ordered = compareOptionalCharacterValues(lhs.courierValue, rhs.courierValue)
      case .industryInProgress:
        ordered = compareOptionalCharacterValues(
          lhs.industryInProgressValue,
          rhs.industryInProgressValue
        )
      case .total:
        ordered = compareOptionalCharacterValues(lhs.knownValue, rhs.knownValue)
      case .state:
        ordered = compareCharacterValues(
          lhs.isComplete ? 0 : 1,
          rhs.isComplete ? 0 : 1
        )
      }
      return ordered ?? (lhs.id < rhs.id)
    }
  }

  private func compareCharacterValues<Value: Comparable>(
    _ lhs: Value,
    _ rhs: Value
  ) -> Bool? {
    guard lhs != rhs else { return nil }
    return characterSort.direction.orders(lhs, before: rhs)
  }

  private func compareOptionalCharacterValues<Value: Comparable>(
    _ lhs: Value?,
    _ rhs: Value?
  ) -> Bool? {
    switch (lhs, rhs) {
    case (let lhs?, let rhs?): return compareCharacterValues(lhs, rhs)
    case (nil, nil): return nil
    case (nil, _): return characterSort.direction == .descending
    case (_, nil): return characterSort.direction == .ascending
    }
  }

  private func characterRow(
    _ character: DashboardWealthCharacterValue
  ) -> some View {
    HStack(spacing: DesignTokens.spacingSM) {
      VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
        EVEEntityText(
          value: character.characterName,
          font: .callout.weight(.semibold),
          lineLimit: 1
        )
        if let blueprintSummary = blueprintSummary(character) {
          Text(blueprintSummary)
            .appFont(.caption2)
            .foregroundStyle(DesignTokens.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        let warnings = characterWarnings(character)
        if !warnings.isEmpty {
          HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingXS) {
            Text(warnings.joined(separator: " · "))
              .appFont(.caption2)
              .foregroundStyle(DesignTokens.caution)
              .fixedSize(horizontal: false, vertical: true)
            if character.unvaluedAssetTypeCount > 0
              || character.unvaluedContractItemTypeCount > 0
            {
              Button {
                unpricedDetails = character
              } label: {
                Image(systemName: "info.circle")
              }
              .buttonStyle(.borderless)
              .help("Show unpriced EVE types")
              .accessibilityLabel("Show unpriced EVE types")
            }
          }
        }
      }
      .frame(width: Self.characterColumnWidth, alignment: .leading)
      characterValue(character.walletValue, width: 130)
      characterValue(character.assetValue, width: 130)
      characterValue(character.ordersValue, width: 130)
      characterValue(character.escrowValue, width: 130)
      characterValue(character.contractsValue, width: 130)
      characterValue(character.courierValue, width: 130)
      characterValue(character.industryInProgressValue, width: 140)
      characterValue(character.knownValue, width: 145, emphasized: true)
      freshnessPill(
        character.isComplete ? character.freshness : .partial,
        text: character.isComplete ? "Complete" : "Partial"
      )
      .frame(width: 95, alignment: .trailing)
    }
    .padding(.vertical, DesignTokens.spacingSM)
    .frame(width: Self.characterTableWidth, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  /// Fixed column widths keep header and every row aligned regardless of the
  /// length of a character's warning line.
  private static let characterColumnWidth: CGFloat = 300
  private static let characterTableWidth: CGFloat =
    characterColumnWidth + 130 * 6 + 140 + 145 + 95 + DesignTokens.spacingSM * 9

  private func blueprintSummary(
    _ character: DashboardWealthCharacterValue
  ) -> String? {
    var parts: [String] = []
    if character.blueprintOriginalCount > 0,
      let value = character.blueprintOriginalValue
    {
      parts.append(
        AppLocalization.format(
          "%lld BPO stacks: %@",
          Int64(character.blueprintOriginalCount),
          formatISK(value)
        )
      )
    }
    if character.valuedBlueprintCopyCount > 0,
      let value = character.blueprintCopyValue
    {
      parts.append(
        AppLocalization.format(
          "%lld BPC stacks: %@",
          Int64(character.valuedBlueprintCopyCount),
          formatISK(value)
        )
      )
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  private func characterValue(
    _ value: Double?,
    width: CGFloat,
    emphasized: Bool = false
  ) -> some View {
    Text(value.map(formatISK) ?? AppLocalization.text("Unavailable"))
      .appFont(
        emphasized
          ? .callout.weight(.semibold).monospacedDigit()
          : .callout.monospacedDigit()
      )
      .foregroundStyle(
        value == nil ? DesignTokens.textSecondary : DesignTokens.textPrimary
      )
      .frame(width: width, alignment: .trailing)
  }

  private var snapshotList: some View {
    Panel(title: "Snapshots") {
      if filteredHistory.isEmpty {
        Text("No snapshots in the selected range.")
          .foregroundStyle(DesignTokens.textSecondary)
      } else {
        ForEach(Array(filteredHistory.reversed())) { snapshot in
          HStack(spacing: DesignTokens.spacingSM) {
            Button {
              selectedSnapshotID = snapshot.id
            } label: {
              HStack(spacing: DesignTokens.spacingSM) {
                Text(snapshot.capturedAt.formatted(date: .abbreviated, time: .omitted))
                  .frame(minWidth: 105, alignment: .leading)
                if !isDisplayComplete(snapshot) {
                  Text("PARTIAL")
                    .appFont(.caption2.bold())
                    .foregroundStyle(DesignTokens.caution)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(DesignTokens.caution.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                }
              }
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Spacer()
            Text(
              snapshot.knownTotalValue.map(formatISK)
                ?? AppLocalization.text("Unavailable")
            )
            .appFont(.callout.weight(.semibold).monospacedDigit())
            .frame(minWidth: 150, alignment: .trailing)
            if let delta = delta(for: snapshot) {
              Text(signedISK(delta))
                .appFont(.caption.monospacedDigit())
                .foregroundStyle(
                  delta >= 0 ? DesignTokens.positive : DesignTokens.negative
                )
                .frame(minWidth: 112, alignment: .trailing)
            } else {
              Text("—")
                .foregroundStyle(DesignTokens.textSecondary)
                .frame(minWidth: 112, alignment: .trailing)
            }
            Button {
              pendingDeletion = snapshot
            } label: {
              Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("Delete this snapshot")
            .accessibilityLabel("Delete snapshot")
          }
          if snapshot.id != filteredHistory.first?.id {
            Divider()
          }
        }
      }
    }
  }

  private var calculationBasis: some View {
    Panel(title: "Calculation basis") {
      VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
        Label(
          "Personal and corporation assets use ESI average prices, with adjusted prices as the fallback. Assets with unknown blueprint status remain unvalued until an asset or blueprint refresh resolves them.",
          systemImage: "chart.line.uptrend.xyaxis"
        )
        Label(
          "Blueprint originals (BPO) use the replacement estimate of the Blueprints screen: SDE base price plus research cost to the current ME/TE level with the Profile research facilities. Without a research facility only the SDE base price is counted and the value is marked as an estimate.",
          systemImage: "doc.text"
        )
        Label(
          "Blueprint copies (BPC) use the lowest price per run of public single-BPC Contracts for the same blueprint, multiplied by the remaining runs. Offers above the market value of one run's product are ignored as implausible. Copies without a plausible Contract offer remain unvalued and are listed separately.",
          systemImage: "doc.on.doc"
        )
        Label(
          "Reference prices are public ESI data and need no SSO scope. If ESI temporarily omits a type, its value remains unknown until a later snapshot.",
          systemImage: "network"
        )
        Label(
          "Active sell orders use remaining quantity × order price. Buy-order escrow is included only when ESI supplies the escrow amount.",
          systemImage: "list.bullet.rectangle"
        )
        Label(
          "Own outstanding item and auction contracts use included items at the same reference-price policy. Requested items and blueprint copies are excluded.",
          systemImage: "doc.text.magnifyingglass"
        )
        Label(
          "In transit is the collateral of own personal courier contracts currently in progress; it is an estimate because ESI does not expose the cargo value.",
          systemImage: "truck.box"
        )
        Label(
          "In production retains consumed Manufacturing and Reaction inputs until delivery. It uses SDE material quantities and the same ESI reference-price policy; inputs without a reference price are valued recursively from their own SDE inputs. Unavailable facility or rig modifiers remain a visible estimate instead of becoming zero.",
          systemImage: "gearshape.2"
        )
        Label(
          "Corporation assets and wallet divisions are included once per accessible corporation. Director is required for assets; Accountant or Junior Accountant is required for wallet balances.",
          systemImage: "building.2"
        )
        Label(
          "One local history point is retained per calendar day while the app runs with current data. Manual capture replaces that day's point.",
          systemImage: "clock.arrow.circlepath"
        )
      }
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private var currentSnapshot: DashboardWealthSnapshot? {
    runtime.dashboardWealthSnapshot ?? wealthHistory.last
  }

  private var wealthHistory: [DashboardWealthSnapshot] {
    wealthHistoryCache.history(
      encoded: settings.first(where: {
        $0.key == AppSettingKey.dashboardWealthHistory
      })?.value
    )
  }

  private var filteredHistory: [DashboardWealthSnapshot] {
    selectedRange.filter(wealthHistory)
  }

  private var selectedChartSnapshot: DashboardWealthSnapshot? {
    if let selectedSnapshotID,
      let selected = filteredHistory.first(where: { $0.id == selectedSnapshotID })
    {
      return selected
    }
    return filteredHistory.last
  }

  private var visibleComponents: [NetWorthComponent] {
    NetWorthComponent.allCases.filter { component in
      filteredHistory.contains { component.value(in: $0) != nil }
    }
  }

  private var hasChangingCoverage: Bool {
    let signatures = Set(
      filteredHistory.map { snapshot in
        NetWorthComponent.allCases.map {
          $0.value(in: snapshot) == nil ? "0" : "1"
        }.joined()
      })
    return signatures.count > 1
  }

  private var latestChange: Double? {
    guard wealthHistory.count > 1,
      let latest = wealthHistory.last?.knownTotalValue,
      let previous = wealthHistory.dropLast().last?.knownTotalValue
    else { return nil }
    return latest - previous
  }

  private var wealthInputs: [DashboardWealthCharacterInput] {
    characters.map { character in
      DashboardWealthCharacterInput(
        character: CharacterIdentity(
          id: character.characterID,
          name: character.characterName,
          corporationID: character.corporationID
        ),
        wallet: storedWalletBalance(character),
        assets: storedAssetSnapshot(character),
        openOrders: storedOpenOrders(character),
        privateContracts: storedPrivateContracts(character),
        corporationAssets: storedCorporationAssetSnapshot(character),
        corporationWallet: storedCorporationWallet(character),
        industryJobs: storedIndustryJobs(character),
        blueprints: storedBlueprintSnapshot(character)
      )
    }
  }

  private var wealthInputIdentity: String {
    characters.map {
      "\($0.characterID):\($0.lastSyncAt?.timeIntervalSince1970 ?? -1):\($0.walletLastSyncAt?.timeIntervalSince1970 ?? -1)"
    }.joined(separator: "|")
  }

  private func storedWalletBalance(
    _ character: StoredCharacter
  ) -> Sourced<Double> {
    if let data = character.walletBalanceSnapshot,
      let value = try? JSONDecoder().decode(Sourced<Double>.self, from: data)
    {
      return value
    }
    return unavailableSource(
      capturedAt: character.walletLastSyncAt,
      diagnostic: "wallet.not-synchronized"
    )
  }

  private func storedAssetSnapshot(
    _ character: StoredCharacter
  ) -> Sourced<AssetSnapshot> {
    if let data = character.assetSnapshot,
      let value = try? JSONDecoder().decode(
        Sourced<AssetSnapshot>.self,
        from: data
      )
    {
      return value
    }
    return unavailableSource(
      capturedAt: character.lastSyncAt,
      diagnostic: "assets.not-synchronized"
    )
  }

  private func storedOpenOrders(
    _ character: StoredCharacter
  ) -> Sourced<[ESICharacterOrderDTO]> {
    guard
      let encoded = settings.first(where: {
        $0.key == AppSettingKey.openOrders(characterID: character.characterID)
      })?.value,
      let data = Data(base64Encoded: encoded),
      let value = try? JSONDecoder().decode(
        Sourced<[ESICharacterOrderDTO]>.self,
        from: data
      )
    else {
      return unavailableSource(
        capturedAt: character.lastSyncAt,
        diagnostic: "orders.not-synchronized"
      )
    }
    return value
  }

  private func storedPrivateContracts(
    _ character: StoredCharacter
  ) -> Sourced<PrivateContractSnapshot> {
    storedSettingSnapshot(
      key: AppSettingKey.privateContracts(
        characterID: character.characterID
      ),
      capturedAt: character.lastSyncAt,
      diagnostic: "private-contracts.not-synchronized"
    )
  }

  private func storedIndustryJobs(
    _ character: StoredCharacter
  ) -> Sourced<[ESIIndustryJobDTO]> {
    storedSettingSnapshot(
      key: AppSettingKey.industryJobs(characterID: character.characterID),
      capturedAt: character.lastSyncAt,
      diagnostic: "industry-jobs.not-synchronized"
    )
  }

  private func storedBlueprintSnapshot(
    _ character: StoredCharacter
  ) -> Sourced<[OwnedBlueprintInstance]> {
    guard let data = character.blueprintSnapshot,
      let value = try? JSONDecoder().decode(
        Sourced<[OwnedBlueprintInstance]>.self,
        from: data
      )
    else {
      return unavailableSource(
        capturedAt: character.lastSyncAt,
        diagnostic: "blueprints.not-synchronized"
      )
    }
    return value
  }

  private func storedCorporationWallet(
    _ character: StoredCharacter
  ) -> Sourced<CorporationWalletSnapshot> {
    storedSettingSnapshot(
      key: AppSettingKey.corporationWallet(
        characterID: character.characterID
      ),
      capturedAt: character.lastSyncAt,
      diagnostic: "corporation-wallet.not-synchronized"
    )
  }

  private func storedCorporationAssetSnapshot(
    _ character: StoredCharacter
  ) -> Sourced<AssetSnapshot> {
    if let data = character.corporationAssetSnapshot,
      let value = try? JSONDecoder().decode(
        Sourced<AssetSnapshot>.self,
        from: data
      )
    {
      return value
    }
    return unavailableSource(
      capturedAt: character.lastSyncAt,
      diagnostic: "corporation-assets.not-synchronized"
    )
  }

  private func storedSettingSnapshot<Value: Codable & Sendable>(
    key: String,
    capturedAt: Date?,
    diagnostic: String
  ) -> Sourced<Value> {
    guard
      let encoded = settings.first(where: { $0.key == key })?.value,
      let data = Data(base64Encoded: encoded),
      let value = try? JSONDecoder().decode(Sourced<Value>.self, from: data)
    else {
      return unavailableSource(
        capturedAt: capturedAt,
        diagnostic: diagnostic
      )
    }
    return value
  }

  private func unavailableSource<Value: Codable & Sendable>(
    capturedAt: Date?,
    diagnostic: String
  ) -> Sourced<Value> {
    Sourced(
      state: .unavailable,
      value: nil,
      source: SourceIdentity(
        provider: "Local",
        version: "not-synchronized",
        capturedAt: capturedAt ?? .distantPast
      ),
      diagnostics: [diagnostic]
    )
  }

  private func captureCurrentSnapshot(isManual: Bool) async {
    guard !isCapturing, !wealthInputs.isEmpty else { return }
    isCapturing = true
    localError = nil
    if isManual { captureMessage = nil }
    defer { isCapturing = false }

    await runtime.refreshDashboardWealth(inputs: wealthInputs)
    if let error = runtime.dashboardWealthError {
      localError = AppLocalization.format(
        "%@ The previous valuation remains unchanged.",
        AppLocalization.text(error)
      )
      return
    }
    guard let snapshot = runtime.dashboardWealthSnapshot else {
      localError =
        runtime.dashboardWealthError.map(AppLocalization.text)
        ?? AppLocalization.text("The current net worth is unavailable.")
      return
    }
    do {
      try persist(snapshot)
      selectedSnapshotID = snapshot.id
      if isManual {
        captureMessage = AppLocalization.text(
          "The current values were captured for today."
        )
      }
    } catch {
      modelContext.rollback()
      localError = AppLocalization.text(
        "The net-worth history could not be saved. Existing history was not replaced."
      )
    }
  }

  private func persist(_ snapshot: DashboardWealthSnapshot) throws {
    try DashboardWealthHistoryStore.persist(
      snapshot,
      history: wealthHistory,
      in: modelContext
    )
  }

  private func deletePendingSnapshot() {
    guard let pendingDeletion else { return }
    localError = nil
    do {
      let retained = wealthHistory.filter { $0.id != pendingDeletion.id }
      let data = try JSONEncoder().encode(retained)
      try modelContext.upsertAppSetting(
        key: AppSettingKey.dashboardWealthHistory,
        value: data.base64EncodedString()
      )
      try modelContext.save()
      if selectedSnapshotID == pendingDeletion.id {
        selectedSnapshotID = retained.last?.id
      }
      self.pendingDeletion = nil
    } catch {
      modelContext.rollback()
      localError = AppLocalization.text(
        "The selected snapshot could not be deleted."
      )
    }
  }

  private func componentIsComplete(
    _ component: NetWorthComponent,
    snapshot: DashboardWealthSnapshot
  ) -> Bool {
    guard !snapshot.characters.isEmpty else { return false }
    switch component {
    case .wallet:
      return snapshot.characters.allSatisfy { component.value(in: $0) != nil }
    case .assets:
      return snapshot.assetTransit == nil
        && snapshot.characters.allSatisfy {
          $0.assetValue != nil && $0.unvaluedAssetTypeCount == 0
            && $0.unknownBlueprintStatusCount == 0
            && $0.estimatedBlueprintOriginalCount == 0
        }
    case .orders:
      return snapshot.characters.allSatisfy {
        $0.ordersValue != nil && $0.unvaluedOrderCount == 0
      }
    case .escrow:
      return snapshot.characters.allSatisfy {
        $0.escrowValue != nil && $0.missingEscrowOrderCount == 0
      }
    case .contracts, .courier:
      return snapshot.characters.allSatisfy { component.value(in: $0) != nil }
        && componentFreshness(component, snapshot: snapshot) == .fresh
    case .industryInProgress:
      return snapshot.characters.allSatisfy {
        $0.industryInProgressValue != nil
          && $0.unresolvedIndustryJobCount == 0
          && $0.unvaluedIndustryMaterialTypeCount == 0
          && $0.estimatedIndustryJobCount == 0
      } && snapshot.industryInProgressFreshness == .fresh
    case .corporationWallet, .corporationAssets:
      return component.value(in: snapshot) != nil
        && componentFreshness(component, snapshot: snapshot) == .fresh
    }
  }

  private func componentStatus(
    _ component: NetWorthComponent,
    snapshot: DashboardWealthSnapshot
  ) -> String {
    if component == .assets {
      let unknown = snapshot.characters.reduce(0) { $0 + $1.unknownBlueprintStatusCount }
      if unknown > 0 {
        return AppLocalization.format(
          "%lld asset stacks unvalued: blueprint status unknown", Int64(unknown))
      }
    }
    if componentIsComplete(component, snapshot: snapshot) {
      if component == .corporationWallet || component == .corporationAssets {
        return AppLocalization.text("Accessible corporations included")
      }
      return AppLocalization.text("All characters included")
    }
    if component == .corporationWallet,
      let coverage = snapshot.corporationWalletCoverage
    {
      return corporationCoverageStatus(
        coverage,
        requiredRole: "Accountant or Junior Accountant"
      )
    }
    if component == .corporationAssets,
      let coverage = snapshot.corporationAssetCoverage
    {
      return corporationCoverageStatus(
        coverage,
        requiredRole: "Director"
      )
    }
    if component == .industryInProgress {
      let jobs = snapshot.characters.reduce(0) {
        $0 + $1.inProgressIndustryJobCount
      }
      let unresolved = snapshot.characters.reduce(0) {
        $0 + $1.unresolvedIndustryJobCount
          + $1.unvaluedIndustryMaterialTypeCount
      }
      if jobs > 0 {
        return unresolved > 0
          ? AppLocalization.format(
            "%lld jobs estimated; %lld inputs unresolved",
            Int64(jobs),
            Int64(unresolved)
          )
          : AppLocalization.format(
            "%lld jobs at material replacement value (estimate)",
            Int64(jobs)
          )
      }
    }
    if component.value(in: snapshot) != nil {
      if component == .assets {
        let missing = snapshot.characters.reduce(0) {
          $0 + $1.unvaluedAssetTypeCount
        }
        if missing > 0 {
          return AppLocalization.format(
            "%lld unpriced asset type entries; no SSO scope required",
            Int64(missing)
          )
        }
      }
      switch componentFreshness(component, snapshot: snapshot) {
      case .stale:
        return AppLocalization.text("Last-known value; refresh required")
      case .partial:
        return AppLocalization.text("Known value; coverage incomplete")
      case .forbidden:
        return AppLocalization.text("Permission or corporation role missing")
      case .unavailable:
        return AppLocalization.text("Value currently unavailable")
      case .fresh, nil:
        break
      }
    }
    let included = snapshot.characters.filter {
      component.value(in: $0) != nil
    }.count
    if included > 0 {
      return AppLocalization.format(
        "%lld of %lld characters included",
        Int64(included),
        Int64(snapshot.characters.count)
      )
    }
    switch component {
    case .contracts, .courier:
      return AppLocalization.text("Private contracts not synchronized")
    case .industryInProgress:
      return AppLocalization.text("Industry jobs not synchronized")
    case .corporationWallet, .corporationAssets:
      return AppLocalization.text("Corporation value not synchronized")
    default:
      return AppLocalization.text("Synchronize or reauthorize characters")
    }
  }

  private func characterWarnings(
    _ character: DashboardWealthCharacterValue
  ) -> [String] {
    var warnings: [String] = []
    if character.unvaluedAssetTypeCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld asset types unpriced",
          Int64(character.unvaluedAssetTypeCount)
        )
      )
    }
    if character.unknownBlueprintStatusCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld asset stacks unvalued: blueprint status unknown",
          Int64(character.unknownBlueprintStatusCount)
        )
      )
    }
    if character.excludedBlueprintCopyCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld BPC stacks without plausible contract price",
          Int64(character.excludedBlueprintCopyCount)
        )
      )
    }
    if character.estimatedBlueprintOriginalCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld BPOs at SDE base price; research cost unavailable",
          Int64(character.estimatedBlueprintOriginalCount)
        )
      )
    }
    if character.unvaluedOrderCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld sell orders invalid",
          Int64(character.unvaluedOrderCount)
        )
      )
    }
    if character.missingEscrowOrderCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld buy orders without escrow",
          Int64(character.missingEscrowOrderCount)
        )
      )
    }
    if character.unvaluedContractItemTypeCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld contract item types unpriced",
          Int64(character.unvaluedContractItemTypeCount)
        )
      )
    }
    if character.excludedContractBlueprintCopyCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld contract BPC stacks excluded",
          Int64(character.excludedContractBlueprintCopyCount)
        )
      )
    }
    if character.unavailableContractCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld contracts not fully read",
          Int64(character.unavailableContractCount)
        )
      )
    }
    if character.invalidCourierCollateralCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld courier contracts without valid collateral",
          Int64(character.invalidCourierCollateralCount)
        )
      )
    }
    if character.inProgressIndustryJobCount > 0 {
      warnings.append(
        AppLocalization.format(
          "%lld industry jobs estimated",
          Int64(character.inProgressIndustryJobCount)
        )
      )
    }
    return warnings
  }

  private func corporationCoverageStatus(
    _ coverage: DashboardWealthCorporationCoverage,
    requiredRole: String
  ) -> String {
    if coverage.roleMissingCorporationCount > 0 {
      return AppLocalization.format(
        "%lld of %lld corporations included; %@ role missing for %lld",
        Int64(coverage.includedCorporationCount),
        Int64(coverage.corporationCount),
        AppLocalization.text(requiredRole),
        Int64(coverage.roleMissingCorporationCount)
      )
    }
    if coverage.unknownBlueprintStatusCount > 0 {
      return AppLocalization.format(
        "%lld corporation asset stacks unvalued: blueprint status unknown",
        Int64(coverage.unknownBlueprintStatusCount)
      )
    }
    if coverage.unvaluedAssetTypeCount > 0 {
      return AppLocalization.format(
        "%lld corporation asset types unpriced",
        Int64(coverage.unvaluedAssetTypeCount)
      )
    }
    return AppLocalization.format(
      "%lld of %lld corporations included",
      Int64(coverage.includedCorporationCount),
      Int64(coverage.corporationCount)
    )
  }

  private func unpricedDetailsPanel(
    _ character: DashboardWealthCharacterValue
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text("Unpriced EVE types")
        .appFont(.headline)
      Text(character.characterName)
        .appFont(.subheadline)
        .foregroundStyle(DesignTokens.textSecondary)
      Text(
        "These types were absent from the public ESI reference-price response when this snapshot was created. No additional SSO scope can provide them."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      if character.unvaluedAssetTypes.isEmpty
        && character.unvaluedContractItemTypes.isEmpty
      {
        Text(
          "Type names are not stored in this older snapshot. Take a new snapshot to capture the detailed list."
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      } else {
        ScrollView {
          VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
            if !character.unvaluedAssetTypes.isEmpty {
              Text("Assets")
                .appFont(.caption.weight(.semibold))
              ForEach(character.unvaluedAssetTypes) { type in
                EVEItemText(
                  value: type.name,
                  typeID: type.typeID,
                  font: .caption,
                  iconSize: 18
                )
              }
            }
            if !character.unvaluedContractItemTypes.isEmpty {
              Text("Contract items")
                .appFont(.caption.weight(.semibold))
                .padding(.top, DesignTokens.spacingXS)
              ForEach(character.unvaluedContractItemTypes) { type in
                EVEItemText(
                  value: type.name,
                  typeID: type.typeID,
                  font: .caption,
                  iconSize: 18
                )
              }
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 320)
      }
    }
    .padding(DesignTokens.spacingMD)
    .frame(width: 420, alignment: .leading)
  }

  private func componentFreshness(
    _ component: NetWorthComponent,
    snapshot: DashboardWealthSnapshot
  ) -> DataFreshness? {
    switch component {
    case .contracts: snapshot.contractsFreshness
    case .courier: snapshot.courierFreshness
    case .industryInProgress: snapshot.industryInProgressFreshness
    case .corporationWallet: snapshot.corporationWalletFreshness
    case .corporationAssets: snapshot.corporationAssetFreshness
    case .wallet, .assets, .orders, .escrow: nil
    }
  }

  private func componentDeltas(
    for snapshot: DashboardWealthSnapshot
  ) -> [NetWorthComponentDelta] {
    guard let index = filteredHistory.firstIndex(where: { $0.id == snapshot.id }),
      index > filteredHistory.startIndex
    else { return [] }
    let previous = filteredHistory[filteredHistory.index(before: index)]
    return NetWorthComponent.allCases.compactMap { component in
      guard let currentValue = component.value(in: snapshot),
        let previousValue = component.value(in: previous),
        currentValue != previousValue
      else { return nil }
      return NetWorthComponentDelta(
        component: component,
        value: currentValue - previousValue
      )
    }.sorted { abs($0.value) > abs($1.value) }
  }

  private func delta(for snapshot: DashboardWealthSnapshot) -> Double? {
    guard let index = wealthHistory.firstIndex(where: { $0.id == snapshot.id }),
      index > wealthHistory.startIndex,
      let current = snapshot.knownTotalValue,
      let previous = wealthHistory[
        wealthHistory.index(before: index)
      ].knownTotalValue
    else { return nil }
    return current - previous
  }

  private func freshnessPill(
    _ state: DataFreshness,
    text: LocalizedStringKey
  ) -> some View {
    let color: Color =
      switch state {
      case .fresh: DesignTokens.positive
      case .partial, .stale: DesignTokens.caution
      case .forbidden, .unavailable: DesignTokens.negative
      }
    return Text(text)
      .appFont(.caption2.bold())
      .padding(.horizontal, DesignTokens.spacingSM)
      .padding(.vertical, DesignTokens.spacingXS)
      .foregroundStyle(color)
      .background(color.opacity(0.14))
      .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
  }

  /// A possible hand-over between own characters (owner decision
  /// 2026-12-05): what left, its last known value and, for the current
  /// valuation, when the older lists are read again.
  private func transitNotice(
    _ transit: DashboardWealthTransit,
    showsRevaluation: Bool
  ) -> some View {
    var text = AppLocalization.format(
      "Provisional: %lld containers or ships with %lld items from %@ may be on their way to another own character. Last known value %@, not counted.",
      Int64(transit.groupCount),
      Int64(transit.itemCount),
      transit.sources.map(\.characterName).joined(separator: ", "),
      transitValueText(transit)
    )
    if showsRevaluation, runtime.startsBackgroundServices {
      text += " "
      text += AppLocalization.format(
        "The asset lists of %@ predate it and are read again automatically from %@.",
        transit.pendingCharacterNames.joined(separator: ", "),
        transit.revaluationDate(now: .now).formatted(
          date: .omitted,
          time: .shortened
        )
      )
    }
    return Label(text, systemImage: "arrow.left.arrow.right.circle.fill")
      .appFont(.caption)
      .foregroundStyle(DesignTokens.caution)
      .fixedSize(horizontal: false, vertical: true)
  }

  private func transitValueText(_ transit: DashboardWealthTransit) -> String {
    transit.hasUnvaluedItems
      ? AppLocalization.format("at least %@", formatISK(transit.knownValue))
      : formatISK(transit.knownValue)
  }

  private func formatISK(_ value: Double) -> String {
    NetWorthValueFormat.isk(value)
  }

  private func signedISK(_ value: Double) -> String {
    NetWorthValueFormat.signedISK(value)
  }

  private func isDisplayComplete(_ snapshot: DashboardWealthSnapshot) -> Bool {
    snapshot.isComplete
      && snapshot.freshness == .fresh
      && snapshot.contractsFreshness == .fresh
      && snapshot.courierFreshness == .fresh
      && (snapshot.industryInProgressFreshness == nil
        || snapshot.industryInProgressFreshness == .fresh)
      && (snapshot.corporationWalletFreshness == nil
        || snapshot.corporationWalletFreshness == .fresh)
      && (snapshot.corporationAssetFreshness == nil
        || snapshot.corporationAssetFreshness == .fresh)
  }
}

private enum NetWorthCharacterSortColumn: Hashable {
  case character
  case wallet
  case assets
  case orders
  case escrow
  case contracts
  case courier
  case industryInProgress
  case total
  case state
}

enum NetWorthHistoryGeometry {
  static func xFraction(date: Date, first: Date, last: Date) -> Double {
    guard last > first else { return 0.5 }
    return min(
      max(date.timeIntervalSince(first) / last.timeIntervalSince(first), 0),
      1
    )
  }

  static func valueDomain(values: [Double]) -> ClosedRange<Double> {
    let finite = values.filter(\.isFinite)
    guard let minimum = finite.min(), let maximum = finite.max()
    else { return 0...1 }
    let rawRange = maximum - minimum
    let padding = max(rawRange * 0.12, max(abs(maximum) * 0.005, 1))
    let lower = max(0, minimum - padding)
    return lower...max(lower + 1, maximum + padding)
  }
}

private struct NetWorthHistoryChart: View {
  let snapshots: [DashboardWealthSnapshot]
  let mode: NetWorthHistoryMode
  let selectedComponents: Set<NetWorthComponent>
  @Binding var selectedSnapshotID: UUID?

  private let characterColors: [Color] = [
    Color(red: 0.29, green: 0.62, blue: 1),
    DesignTokens.positive,
    DesignTokens.highlight,
    DesignTokens.negative,
    Color(red: 0.65, green: 0.55, blue: 0.98),
    Color(red: 0.18, green: 0.78, blue: 0.72),
    Color(red: 0.98, green: 0.45, blue: 0.09),
  ]

  var body: some View {
    GeometryReader { proxy in
      let plot = CGRect(
        x: 58,
        y: 14,
        width: max(1, proxy.size.width - 76),
        height: max(1, proxy.size.height - 52)
      )
      ZStack {
        Canvas { context, _ in
          drawGrid(context: &context, plot: plot)
          switch mode {
          case .total:
            drawTotal(context: &context, plot: plot)
          case .components:
            drawComponents(context: &context, plot: plot)
          case .character:
            drawCharacters(context: &context, plot: plot)
          }
          drawSelection(context: &context, plot: plot)
        }
        chartLabels(plot: plot)
      }
      .contentShape(Rectangle())
      .onContinuousHover { phase in
        switch phase {
        case .active(let location):
          selectNearest(to: location.x, plot: plot)
        case .ended:
          break
        }
      }
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { value in
            selectNearest(to: value.location.x, plot: plot)
          }
      )
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Net-worth history chart")
    .accessibilityValue(accessibilitySummary)
  }

  private func drawGrid(
    context: inout GraphicsContext,
    plot: CGRect
  ) {
    for step in 0...4 {
      let y = plot.minY + plot.height * CGFloat(step) / 4
      var line = Path()
      line.move(to: CGPoint(x: plot.minX, y: y))
      line.addLine(to: CGPoint(x: plot.maxX, y: y))
      context.stroke(
        line,
        with: .color(DesignTokens.border.opacity(0.45)),
        style: StrokeStyle(lineWidth: 1, dash: [4, 5])
      )
    }
    for index in dateLabelIndices {
      let x = xPosition(index: index, plot: plot)
      var line = Path()
      line.move(to: CGPoint(x: x, y: plot.minY))
      line.addLine(to: CGPoint(x: x, y: plot.maxY))
      context.stroke(
        line,
        with: .color(DesignTokens.border.opacity(0.28)),
        lineWidth: 1
      )
    }
  }

  private func drawTotal(
    context: inout GraphicsContext,
    plot: CGRect
  ) {
    drawLine(
      context: &context,
      values: snapshots.map(\.knownTotalValue),
      color: DesignTokens.highlight,
      width: 2.8,
      domain: valueDomain,
      plot: plot
    )
    // A ring marks a provisional day: a possible hand-over between own
    // characters is missing from its total.
    for (index, snapshot) in snapshots.enumerated()
    where snapshot.assetTransit != nil {
      guard let value = snapshot.knownTotalValue, value.isFinite else { continue }
      let center = point(index: index, value: value, domain: valueDomain, plot: plot)
      context.stroke(
        Path(ellipseIn: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12)),
        with: .color(DesignTokens.caution),
        lineWidth: 2
      )
    }
  }

  private func drawComponents(
    context: inout GraphicsContext,
    plot: CGRect
  ) {
    for component in NetWorthComponent.allCases
    where selectedComponents.contains(component) {
      drawLine(
        context: &context,
        values: snapshots.map { component.value(in: $0) },
        color: component.color,
        width: 2.2,
        domain: valueDomain,
        plot: plot
      )
    }
  }

  private func drawCharacters(
    context: inout GraphicsContext,
    plot: CGRect
  ) {
    let identities = Dictionary(
      grouping: snapshots.flatMap(\.characters),
      by: \.characterID
    ).values.compactMap(\.first).sorted {
      $0.characterName.localizedCaseInsensitiveCompare($1.characterName)
        == .orderedAscending
    }
    for (offset, identity) in identities.enumerated() {
      let values = snapshots.map { snapshot in
        snapshot.characters.first {
          $0.characterID == identity.characterID
        }?.knownValue
      }
      drawLine(
        context: &context,
        values: values,
        color: characterColors[offset % characterColors.count],
        width: 2,
        domain: valueDomain,
        plot: plot
      )
    }
  }

  private func drawLine(
    context: inout GraphicsContext,
    values: [Double?],
    color: Color,
    width: CGFloat,
    domain: ClosedRange<Double>,
    plot: CGRect
  ) {
    var path = Path()
    var hasCurrentSegment = false
    for (index, value) in values.enumerated() {
      guard let value, value.isFinite else {
        hasCurrentSegment = false
        continue
      }
      let point = point(index: index, value: value, domain: domain, plot: plot)
      if hasCurrentSegment {
        path.addLine(to: point)
      } else {
        path.move(to: point)
        hasCurrentSegment = true
      }
    }
    context.stroke(
      path,
      with: .color(color),
      style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
    )
    for (index, value) in values.enumerated() {
      guard let value, value.isFinite else { continue }
      let center = point(index: index, value: value, domain: domain, plot: plot)
      context.fill(
        Path(ellipseIn: CGRect(x: center.x - 2.5, y: center.y - 2.5, width: 5, height: 5)),
        with: .color(color)
      )
    }
  }

  private func drawSelection(
    context: inout GraphicsContext,
    plot: CGRect
  ) {
    guard let selectedSnapshotID,
      let index = snapshots.firstIndex(where: { $0.id == selectedSnapshotID })
    else { return }
    let x = xPosition(index: index, plot: plot)
    var line = Path()
    line.move(to: CGPoint(x: x, y: plot.minY))
    line.addLine(to: CGPoint(x: x, y: plot.maxY))
    context.stroke(
      line,
      with: .color(DesignTokens.accent.opacity(0.9)),
      style: StrokeStyle(lineWidth: 1, dash: [3, 3])
    )
  }

  @ViewBuilder
  private func chartLabels(plot: CGRect) -> some View {
    Text(compactISK(valueDomain.upperBound))
      .appFont(.caption2.monospacedDigit())
      .foregroundStyle(DesignTokens.textSecondary)
      .position(x: 26, y: plot.minY + 6)
    Text(compactISK(valueDomain.lowerBound))
      .appFont(.caption2.monospacedDigit())
      .foregroundStyle(DesignTokens.textSecondary)
      .position(x: 42, y: plot.maxY - 4)
    ForEach(dateLabelIndices, id: \.self) { index in
      Text(
        snapshots[index].capturedAt.formatted(
          date: .abbreviated,
          time: .omitted
        )
      )
      .appFont(.caption2)
      .foregroundStyle(DesignTokens.textSecondary)
      .position(
        x: xPosition(index: index, plot: plot),
        y: plot.maxY + 24
      )
    }
  }

  private var dateLabelIndices: [Int] {
    guard snapshots.count > 1 else { return snapshots.isEmpty ? [] : [0] }
    let maximumLabels = 5
    guard snapshots.count > maximumLabels else {
      return Array(snapshots.indices)
    }
    let last = snapshots.count - 1
    return Array(
      Set(
        (0..<maximumLabels).map { offset in
          Int((Double(last) * Double(offset) / Double(maximumLabels - 1)).rounded())
        })
    ).sorted()
  }

  private var chartValues: [Double] {
    switch mode {
    case .total:
      snapshots.compactMap(\.knownTotalValue)
    case .components:
      NetWorthComponent.allCases
        .filter { selectedComponents.contains($0) }
        .flatMap { component in
          snapshots.compactMap { component.value(in: $0) }
        }
    case .character:
      snapshots.flatMap(\.characters).compactMap(\.knownValue)
    }
  }

  private var valueDomain: ClosedRange<Double> {
    NetWorthHistoryGeometry.valueDomain(values: chartValues)
  }

  private func point(
    index: Int,
    value: Double,
    domain: ClosedRange<Double>,
    plot: CGRect
  ) -> CGPoint {
    let range = max(domain.upperBound - domain.lowerBound, 1)
    return CGPoint(
      x: xPosition(index: index, plot: plot),
      y: plot.maxY
        - plot.height * CGFloat((value - domain.lowerBound) / range)
    )
  }

  private func xPosition(index: Int, plot: CGRect) -> CGFloat {
    guard snapshots.count > 1,
      let first = snapshots.first?.capturedAt,
      let last = snapshots.last?.capturedAt,
      last > first
    else { return plot.midX }
    return plot.minX
      + plot.width
      * CGFloat(
        NetWorthHistoryGeometry.xFraction(
          date: snapshots[index].capturedAt,
          first: first,
          last: last
        )
      )
  }

  private func selectNearest(to x: CGFloat, plot: CGRect) {
    guard !snapshots.isEmpty else { return }
    let nearest = snapshots.enumerated().min { lhs, rhs in
      abs(xPosition(index: lhs.offset, plot: plot) - x)
        < abs(xPosition(index: rhs.offset, plot: plot) - x)
    }
    selectedSnapshotID = nearest?.element.id
  }

  private func compactISK(_ value: Double) -> String {
    let magnitude = abs(value)
    if magnitude >= 1_000_000_000_000 {
      return String(format: "%.1fT", value / 1_000_000_000_000)
    }
    if magnitude >= 1_000_000_000 {
      return String(format: "%.1fB", value / 1_000_000_000)
    }
    if magnitude >= 1_000_000 {
      return String(format: "%.1fM", value / 1_000_000)
    }
    return value.formatted(.number.precision(.fractionLength(0)))
  }

  private var accessibilitySummary: String {
    guard let latest = snapshots.last,
      let value = latest.knownTotalValue
    else { return AppLocalization.text("No values") }
    return AppLocalization.format(
      "%lld snapshots, latest %@",
      Int64(snapshots.count),
      value.formatted(.currency(code: "ISK").precision(.fractionLength(0)))
    )
  }
}
