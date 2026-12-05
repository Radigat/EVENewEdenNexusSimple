import AppKit
import EVENexusCore
import SwiftData
import SwiftUI

/// Storage keys of the opportunity filters and cost settings. The view's
/// `@AppStorage` declarations and the Dashboard Top 5 (plan DB2) read the
/// same keys through these constants. Home and Coalition prefix the filter
/// keys with `OpportunityHubRole.storageKey(_:)`.
enum ManufacturingOpportunitySettingKey {
  static let minimumAverageDailyDemand =
    "market-opportunities.minimum-average-daily-demand"
  static let favoriteTypeIDs = "market-opportunities.favorite-type-ids"
  static let productFamilies = "market-opportunities.filter.product-families"
  static let productionClasses = "market-opportunities.filter.production-classes"
  static let includeCorporationHangars = "asset.inventory.include-corporation-hangars"
  static let buildsIntermediates = "market-opportunities.cost.builds-intermediates"
  static let maximumMaterialPurchaseISK =
    "manufacturing-opportunity.maximum-material-purchase-isk"
  static let searchText = "market-opportunities.filter.search-text"
  static let category = "market-opportunities.filter.category"
  static let group = "market-opportunities.filter.group"
  static let favoritesOnly = "market-opportunities.filter.favorites-only"
  static let valueFilter = "market-opportunities.filter.value"
  static let minimumReturnOnInvestmentPercent =
    "market-opportunities.filter.minimum-roi-percent"
  static let minimumISKPerHour = "market-opportunities.filter.minimum-isk-per-hour"
  static let profitThresholdMetric = "market-opportunities.filter.profit-metric"
  static let minimumProfit = "market-opportunities.filter.minimum-profit"
  static let blueprintAvailability = "market-opportunities.filter.blueprint-availability"
}

/// One manual scan serves every sales hub. A repeated click while an earlier
/// scan is finishing must not replace the only task that can stop it.
@MainActor
@Observable
final class OpportunityManualScan {
  private(set) var task: Task<Void, Never>?

  func start(_ operation: @escaping @MainActor () async -> Void) {
    guard task == nil else { return }
    task = Task {
      if !Task.isCancelled {
        await operation()
      }
      task = nil
    }
  }

  func cancel() {
    task?.cancel()
  }
}

struct ManufacturingOpportunitiesView<Results: View>: View {
  let hubRole: OpportunityHubRole
  @State private var manualScan = OpportunityManualScan()
  private let results: Results

  init(hubRole: OpportunityHubRole, @ViewBuilder results: (OpportunityHubRole) -> Results) {
    self.hubRole = hubRole
    self.results = results(hubRole)
  }

  var body: some View {
    VStack(spacing: 0) {
      results.id(hubRole)
    }
    .environment(manualScan)
    .onDisappear { manualScan.cancel() }
  }
}

extension ManufacturingOpportunitiesView where Results == HubOpportunityResultsView {
  init(
    hubRole: OpportunityHubRole = .main,
    onOpenMarketSettings: @escaping () -> Void = {},
    onOpenMainHubOpportunities: @escaping () -> Void = {},
    onOpenHomeHubOpportunities: @escaping () -> Void = {},
    onBuildInPlanner: @escaping (PlannerLaunchRequest) -> Void
  ) {
    self.init(hubRole: hubRole) { role in
      HubOpportunityResultsView(
        hubRole: role,
        onOpenMarketSettings: onOpenMarketSettings,
        onOpenMainHubOpportunities: onOpenMainHubOpportunities,
        onOpenHomeHubOpportunities: onOpenHomeHubOpportunities,
        onBuildInPlanner: onBuildInPlanner
      )
    }
  }
}

struct HubOpportunityResultsView: View {
  let onBuildInPlanner: (PlannerLaunchRequest) -> Void
  /// `main` keeps the historical Main-Hub workspace; `home` shows the
  /// Home-Hub scan with its own persisted filters (HUB_CHANCEN_PLAN P5).
  let hubRole: OpportunityHubRole
  var onOpenMarketSettings: () -> Void = {}
  var onOpenMainHubOpportunities: () -> Void = {}
  var onOpenHomeHubOpportunities: () -> Void = {}

  @Environment(RuntimeState.self) private var runtime
  @Query(sort: \StoredCharacter.characterName)
  private var characters: [StoredCharacter]
  @Query(sort: \StoredStockTarget.typeName)
  private var stockTargets: [StoredStockTarget]
  @Query(filter: #Predicate<StoredPlan> { $0.isActive })
  private var activePlans: [StoredPlan]

  @AppStorage(
    ManufacturingOpportunitySettingKey.minimumAverageDailyDemand,
    store: AppDefaults.store
  )
  private var minimumAverageDailyDemand = 0
  @AppStorage(
    ManufacturingOpportunitySettingKey.favoriteTypeIDs,
    store: AppDefaults.store
  )
  private var encodedFavoriteIDs = "[]"
  @AppStorage(
    ManufacturingOpportunitySettingKey.productFamilies,
    store: AppDefaults.store
  )
  private var encodedProductFamilies = ""
  @AppStorage(
    ManufacturingOpportunitySettingKey.productionClasses,
    store: AppDefaults.store
  )
  private var encodedProductionClasses = ""
  @State private var selectedProductFamilies = Set(
    ManufacturingOpportunityProductFamily.allCases
  )
  @State private var selectedProductionClasses = Set(
    ManufacturingOpportunityProductionClass.allCases
  )
  @AppStorage(
    ManufacturingOpportunitySettingKey.includeCorporationHangars,
    store: AppDefaults.store
  )
  private var includeCorporationHangars = false
  /// Inputs such as components are costed from their own materials when that
  /// is cheaper than buying them (owner decision 24.10.2026).
  @AppStorage(
    ManufacturingOpportunitySettingKey.buildsIntermediates,
    store: AppDefaults.store
  )
  private var buildsIntermediates = true
  @AppStorage(
    ManufacturingOpportunitySettingKey.maximumMaterialPurchaseISK,
    store: AppDefaults.store
  )
  private var maximumMaterialPurchaseISKText = ""
  @AppStorage(
    "market-opportunities.filter.expanded",
    store: AppDefaults.store
  )
  private var filterDeckExpanded = true
  @State private var isFilterGuidePresented = false
  @State private var isDataBasisPresented = false
  /// Measured height of header, filters and notices above the calculator.
  @State private var upperControlsContentHeight: CGFloat?
  @State private var lowerTab = OpportunityLowerTab.shopping
  @AppStorage(
    ManufacturingOpportunitySettingKey.searchText,
    store: AppDefaults.store
  )
  private var searchText = ""
  @AppStorage(
    ManufacturingOpportunitySettingKey.category,
    store: AppDefaults.store
  )
  private var selectedCategory = ""
  @AppStorage(
    ManufacturingOpportunitySettingKey.group,
    store: AppDefaults.store
  )
  private var selectedGroup = ""
  @AppStorage(
    ManufacturingOpportunitySettingKey.favoritesOnly,
    store: AppDefaults.store
  )
  private var favoritesOnly = false
  @AppStorage(
    ManufacturingOpportunitySettingKey.valueFilter,
    store: AppDefaults.store
  )
  private var valueFilter = ManufacturingOpportunityValueFilter.all
  @AppStorage(
    ManufacturingOpportunitySettingKey.minimumReturnOnInvestmentPercent,
    store: AppDefaults.store
  )
  private var minimumReturnOnInvestmentPercent = 0.0
  @AppStorage(
    ManufacturingOpportunitySettingKey.minimumISKPerHour,
    store: AppDefaults.store
  )
  private var minimumISKPerHour = 0.0
  @AppStorage(
    ManufacturingOpportunitySettingKey.profitThresholdMetric,
    store: AppDefaults.store
  )
  private var profitThresholdMetric = ManufacturingOpportunityProfitThresholdMetric.profit
  @AppStorage(
    ManufacturingOpportunitySettingKey.minimumProfit,
    store: AppDefaults.store
  )
  private var minimumProfit = 0.0
  @AppStorage(
    ManufacturingOpportunitySettingKey.blueprintAvailability,
    store: AppDefaults.store
  )
  private var blueprintAvailabilityFilter =
    ManufacturingOpportunityBlueprintAvailabilityFilter.all
  /// Blueprint types of every own BPO or BPC; `nil` before the first read or
  /// without any Blueprint sync.
  @State private var ownedBlueprintTypeIDs: Set<Int64>?
  @State private var tableSort: ManufacturingOpportunitySortDescriptor?
  @State private var selectedTypeID: Int64?
  @Environment(OpportunityManualScan.self) private var manualScan
  @State private var preparedWarehouse = PreparedAssetWarehouse.empty
  @State private var preparedWarehouseIdentity: String?
  @State private var isPreparingWarehouse = false
  @State private var preparedPlanReservations = PreparedPlanReservations.empty
  /// Content identity of the prepared reservations; an unchanged plan set
  /// keeps it, so re-preparing the same plans does not recompute the table.
  @State private var preparedPlanReservationRevision = 0
  @State private var preparedCandidateProjection: PreparedManufacturingOpportunityCandidates?
  @State private var requestedRunsByTypeID: [Int64: Int] = [:]
  @State private var loyaltyStoreBlueprintOffers:
    [Int64: [LoyaltyStoreBlueprintOffer]] = [:]
  @State private var requestedRunTextsByTypeID: [Int64: String] = [:]
  @State private var requestedMEByTypeID: [Int64: Int] = [:]
  @State private var requestedMETextsByTypeID: [Int64: String] = [:]
  @State private var requestedTEByTypeID: [Int64: Int] = [:]
  @State private var requestedTETextsByTypeID: [Int64: String] = [:]
  /// The one Runs, ME or TE cell that currently is a real text field; every
  /// other cell shows its value as text until clicked (GESCHWINDIGKEIT T19).
  @State private var editingField: HubTableFieldID?
  @State private var shoppingCopyStatus: String?
  @State private var expandedOpportunityTypeID: Int64?
  @State private var productionTree: ManufacturingProductionTreeSnapshot?
  @State private var productionTreeError: String?
  @State private var isLoadingProductionTree = false
  @State private var productionTreeTask: Task<Void, Never>?
  @State private var productionTreeRunSyncTask: Task<Void, Never>?
  @State private var expandedProductionNodeIDs = Set<UUID>()
  @State private var treeProcurementPreferences: [Int64: MaterialProcurementPreference] = [:]
  @State private var treeBlueprintActions: [Int64: ProductionTreeBlueprintAction] = [:]
  @State private var treePreferredBlueprintSources: [Int64: [BlueprintSourceReference]] = [:]
  @State private var treeBlueprintCostTexts: [Int64: String] = [:]
  /// Performance log only (GESCHWINDIGKEIT O1).
  @State private var openMetrics = HubOpenMetrics()
  private static let visibleCandidateMetrics = PerformanceAccumulator(
    "hub.visible-candidates"
  )

  init(
    hubRole: OpportunityHubRole = .main,
    onOpenMarketSettings: @escaping () -> Void = {},
    onOpenMainHubOpportunities: @escaping () -> Void = {},
    onOpenHomeHubOpportunities: @escaping () -> Void = {},
    onBuildInPlanner: @escaping (PlannerLaunchRequest) -> Void
  ) {
    self.hubRole = hubRole
    self.onOpenMarketSettings = onOpenMarketSettings
    self.onOpenMainHubOpportunities = onOpenMainHubOpportunities
    self.onOpenHomeHubOpportunities = onOpenHomeHubOpportunities
    self.onBuildInPlanner = onBuildInPlanner
    guard hubRole != .main else { return }
    // Filters are persisted per hub. Favorites, Blueprint cost and the
    // Corporation-hangar switch stay shared because they describe items.
    let store = AppDefaults.store
    func key(_ mainKey: String) -> String { hubRole.storageKey(mainKey) }
    _minimumAverageDailyDemand = AppStorage(
      wrappedValue: 0,
      key(ManufacturingOpportunitySettingKey.minimumAverageDailyDemand),
      store: store
    )
    _encodedProductFamilies = AppStorage(
      wrappedValue: "",
      key(ManufacturingOpportunitySettingKey.productFamilies),
      store: store
    )
    _encodedProductionClasses = AppStorage(
      wrappedValue: "",
      key(ManufacturingOpportunitySettingKey.productionClasses),
      store: store
    )
    _maximumMaterialPurchaseISKText = AppStorage(
      wrappedValue: "",
      key(ManufacturingOpportunitySettingKey.maximumMaterialPurchaseISK),
      store: store
    )
    _filterDeckExpanded = AppStorage(
      wrappedValue: true,
      key("market-opportunities.filter.expanded"),
      store: store
    )
    _searchText = AppStorage(
      wrappedValue: "",
      key(ManufacturingOpportunitySettingKey.searchText),
      store: store
    )
    _selectedCategory = AppStorage(
      wrappedValue: "",
      key(ManufacturingOpportunitySettingKey.category),
      store: store
    )
    _selectedGroup = AppStorage(
      wrappedValue: "",
      key(ManufacturingOpportunitySettingKey.group),
      store: store
    )
    _favoritesOnly = AppStorage(
      wrappedValue: false,
      key(ManufacturingOpportunitySettingKey.favoritesOnly),
      store: store
    )
    _valueFilter = AppStorage(
      wrappedValue: ManufacturingOpportunityValueFilter.all,
      key(ManufacturingOpportunitySettingKey.valueFilter),
      store: store
    )
    _minimumReturnOnInvestmentPercent = AppStorage(
      wrappedValue: 0,
      key(ManufacturingOpportunitySettingKey.minimumReturnOnInvestmentPercent),
      store: store
    )
    _minimumISKPerHour = AppStorage(
      wrappedValue: 0,
      key(ManufacturingOpportunitySettingKey.minimumISKPerHour),
      store: store
    )
    _profitThresholdMetric = AppStorage(
      wrappedValue: ManufacturingOpportunityProfitThresholdMetric.profit,
      key(ManufacturingOpportunitySettingKey.profitThresholdMetric),
      store: store
    )
    _minimumProfit = AppStorage(
      wrappedValue: 0,
      key(ManufacturingOpportunitySettingKey.minimumProfit),
      store: store
    )
    _blueprintAvailabilityFilter = AppStorage(
      wrappedValue: ManufacturingOpportunityBlueprintAvailabilityFilter.all,
      key(ManufacturingOpportunitySettingKey.blueprintAvailability),
      store: store
    )
  }

  // MARK: Role-dependent runtime state

  private var analysis: ManufacturingOpportunitySnapshot? {
    hubRole == .main
      ? runtime.manufacturingOpportunityAnalysis
      : runtime.opportunityState(for: hubRole).analysis
  }

  private var opportunityDemand: ManufacturingOpportunityDemandSnapshot? {
    hubRole == .main
      ? runtime.manufacturingOpportunityDemand
      : runtime.opportunityState(for: hubRole).demand
  }

  /// Home and Coalition scans depend on the Main-Hub scan, so both errors apply.
  private var opportunityError: String? {
    hubRole == .main
      ? runtime.manufacturingOpportunityError
      : runtime.opportunityState(for: hubRole).error
        ?? runtime.manufacturingOpportunityError
  }

  private var opportunitySnapshotError: String? {
    hubRole == .main ? runtime.manufacturingOpportunitySnapshotError : nil
  }

  private var opportunityDemandError: String? {
    hubRole == .main ? runtime.manufacturingOpportunityDemandError : nil
  }

  private var scanProgressValue: ManufacturingOpportunityScanProgress {
    // The Main view never reads the shared Home/Coalition state, so their
    // progress publications do not re-evaluate it.
    guard hubRole != .main else { return runtime.manufacturingOpportunityProgress }
    let state = runtime.opportunityState(for: hubRole)
    return state.isAnalyzing
      ? state.progress
      : runtime.manufacturingOpportunityProgress
  }

  private var contractContext: ManufacturingOpportunityContractContext {
    OpportunityAcquisitionInputs.contractContext(
      runtime: runtime,
      role: hubRole,
      loyaltyStoreBlueprintOffers: loyaltyStoreBlueprintOffers
    )
  }

  /// Wallet balances by character name for the Loyalty Store affordability.
  private var walletISKByCharacterName: [String: Double] {
    OpportunityCostInputs.walletISKByCharacterName(characters)
  }

  private var loyaltyStoreOfferTrigger: LoyaltyStoreOfferTrigger {
    LoyaltyStoreOfferTrigger(
      analysisID: analysis?.id,
      catalogID: runtime.loyaltyStoreCatalog?.id,
      loyaltyPoints: runtime.characterLoyaltyPoints,
      wallets: walletISKByCharacterName
    )
  }

  /// Rows that pass the user's value, budget and demand filters, with the
  /// row-level Runs, ME and TE applied — exactly the visible table.
  private func visibleCandidates(
    _ candidates: [ManufacturingOpportunityCandidate]?
  ) -> [ManufacturingOpportunityCandidate]? {
    // Stored settings and the parsed budget are read once per pass instead
    // of once per row.
    let valueFilter = valueFilter
    let maximumMaterialPurchaseISK = parsedMaximumMaterialPurchaseISK
    let minimumAverageDailyDemand = Int64(minimumAverageDailyDemand)
    let minimumResult = minimumResultFilter
    let blueprintFilter = blueprintAvailabilityFilter
    let blueprintSources = blueprintFilter == .all ? .unloaded : blueprintSourceIndex
    let started = ContinuousClock.now
    defer {
      Self.visibleCandidateMetrics.record(
        units: candidates?.count ?? 0,
        since: started
      )
    }
    return candidates.map { candidates in
      candidates
        .map(candidateApplyingRequestedParameters)
        .filter { candidate in
          ManufacturingOpportunityVisibilityFilter.accepts(
            costs: candidate.costs,
            purchaseCashRequirement: candidate.purchaseCashRequirement,
            averageDailyDemand: candidate.row.averageDailyDemand,
            valueFilter: valueFilter,
            maximumMaterialPurchaseISK: maximumMaterialPurchaseISK,
            minimumAverageDailyDemand: minimumAverageDailyDemand,
            minimumResult: minimumResult,
            dailyProfitPotential:
              ManufacturingOpportunityScenarioProjector.dailyProfitPotential(
                for: candidate.row,
                costs: candidate.costs
              ),
            blueprintFilter: blueprintFilter,
            blueprintAvailability: blueprintSources.availability(
              blueprintTypeID: candidate.row.blueprintTypeID
            )
          )
        }
    }
  }

  /// Market, own and contract Blueprint sources of the shown scan.
  private var blueprintSourceIndex: ManufacturingOpportunityBlueprintSourceIndex {
    OpportunityBlueprintSourceInputs.index(
      runtime: runtime,
      analysis: analysis,
      ownedBlueprintTypeIDs: ownedBlueprintTypeIDs
    )
  }

  private var minimumResultFilter: ManufacturingOpportunityMinimumResultFilter {
    ManufacturingOpportunityMinimumResultFilter(
      minimumReturnOnInvestmentPercent: minimumReturnOnInvestmentPercent,
      minimumISKPerHour: minimumISKPerHour,
      profitMetric: profitThresholdMetric,
      minimumProfit: minimumProfit
    )
  }

  private var loyaltyStoreBlueprintTypeIDs: Set<Int64> {
    runtime.loyaltyStoreOfferedTypeIDSet
  }

  /// Localizes a Main-Hub text and names the shown hub instead.
  private func hubText(_ key: String) -> String {
    OpportunityHubText.adapt(AppLocalization.text(key), for: hubRole)
  }

  /// Sale-side warnings name the shown hub; material warnings keep "Main Hub"
  /// because materials are always bought there.
  private func presentedWarning(_ warning: DomainWarning) -> String {
    // Saved scans keep the wording of their scan time; the Blueprint cost
    // scope always describes the current rule.
    if warning.code == ManufacturingOpportunityAnalyzer.blueprintCostScopeWarningCode {
      return AppLocalization.text(
        ManufacturingOpportunityAnalyzer.blueprintCostScopeMessage
      )
    }
    return OpportunityHubText.saleWarningCodes.contains(warning.code)
      ? hubText(warning.message) : AppLocalization.text(warning.message)
  }

  var body: some View {
    if let unavailable = homeHubUnavailableState {
      VStack(alignment: .trailing, spacing: 0) {
        if manualScan.task != nil {
          stopScanButton.padding(DesignTokens.spacingMD)
        }
        unavailable
      }
    } else {
      workspaceBody
    }
  }

  /// Hub missing, equal to another hub or incomplete: explain instead of
  /// scanning.
  private var homeHubUnavailableState: AnyView? {
    guard hubRole != .main else { return nil }
    let coalition = hubRole == .coalition
    switch runtime.opportunityScanTarget(for: hubRole) {
    case .notConfigured:
      return AnyView(
        AppUnavailableView {
          Label(
            coalition ? "No Coalition Hub configured" : "No Home Hub configured",
            systemImage: coalition ? "flag" : "house"
          )
        } description: {
          Text(
            coalition
              ? "Select a Coalition Hub under Data & Settings → Market Settings. Its opportunities are scanned together with the Main Hub."
              : "Select a Home Hub under Data & Settings → Market Settings. Its opportunities are scanned together with the Main Hub."
          )
        } actions: {
          Button("Open Market Settings") { onOpenMarketSettings() }
        }
      )
    case .sharesMainHub:
      return AnyView(
        AppUnavailableView {
          Label(
            coalition
              ? "Coalition Hub equals the Main Hub" : "Home Hub equals the Main Hub",
            systemImage: coalition ? "flag" : "house"
          )
        } description: {
          Text(
            coalition
              ? "No separate Coalition Hub scan runs. Use Main Hub Opportunities for this location."
              : "No separate Home Hub scan runs. Use Main Hub Opportunities for this location."
          )
        } actions: {
          Button("Open Main Hub Opportunities") { onOpenMainHubOpportunities() }
        }
      )
    case .sharesHomeHub:
      return AnyView(
        AppUnavailableView {
          Label("Coalition Hub equals the Home Hub", systemImage: "flag")
        } description: {
          Text(
            "No separate Coalition Hub scan runs. Use Home Hub Opportunities for this location."
          )
        } actions: {
          Button("Open Home Hub Opportunities") { onOpenHomeHubOpportunities() }
        }
      )
    case .unresolved:
      return AnyView(
        AppUnavailableView {
          Label(
            coalition
              ? "Coalition Hub location incomplete" : "Home Hub location incomplete",
            systemImage: coalition ? "flag" : "house"
          )
        } description: {
          Text(
            coalition
              ? "The Coalition Hub has no exact station, structure or solar-system identifier. Select it again in Market Settings."
              : "The Home Hub has no exact station, structure or solar-system identifier. Select it again in Market Settings."
          )
        } actions: {
          Button("Open Market Settings") { onOpenMarketSettings() }
        }
      )
    case .npcStation, .playerStructure:
      return nil
    }
  }

  /// Shown while a configured Home or Coalition Hub has no saved scan yet.
  private var homeHubPendingScanText: String {
    let coalition = hubRole == .coalition
    if let next = runtime.mainHubMarketNextAutomaticRunAt {
      return AppLocalization.format(
        coalition
          ? "The Coalition Hub is scanned together with the next Main Hub scan at %@. Update starts all scans now."
          : "The Home Hub is scanned together with the next Main Hub scan at %@. Update starts both now.",
        next.formatted(date: .omitted, time: .shortened)
      )
    }
    return AppLocalization.text(
      coalition
        ? "The Coalition Hub is scanned together with the Main Hub. Update starts all scans now."
        : "The Home Hub is scanned together with the Main Hub. Update starts both now."
    )
  }

  @ViewBuilder
  private var workspaceBody: some View {
    let planPayloads = activePlanSnapshotPayloads
    let planReservationsAreCurrent =
      preparedPlanReservations.source == planPayloads
    let candidateTrigger = candidateProjectionTrigger
    let candidatesAreCurrent =
      preparedCandidateProjection?.trigger == candidateTrigger
    // The last finished table stays visible while a newer projection is
    // prepared; only the very first projection shows the full progress pane.
    let allPreparedCandidates = preparedCandidateProjection?.candidates
    let preparedCandidates = visibleCandidates(allPreparedCandidates)
    let _ = openMetrics.markFirstTable(
      role: hubRole,
      rows: analysis == nil ? nil : preparedCandidates?.count
    )
    GeometryReader { geometry in
      let upperControlsHeight =
        ManufacturingOpportunityPageLayout.upperControlsHeight(
          viewportHeight: geometry.size.height,
          contentHeight: upperControlsContentHeight,
          filtersAreExpanded: filterDeckExpanded
        )
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(.vertical) {
          VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
            header
            filterDeck
            if let error = opportunityError {
              Label(error.localizedUI, systemImage: "exclamationmark.triangle.fill")
                .appFont(.caption)
                .foregroundStyle(DesignTokens.negative)
            }
            if runtime.isAnalyzingManufacturingOpportunities { scanProgress }
            if let snapshot = analysis {
              scanNotices(snapshot)
            }
            if let snapshotError = opportunitySnapshotError {
              Label(
                snapshotError.localizedUI,
                systemImage: "externaldrive.badge.exclamationmark"
              )
              .appFont(.caption)
              .foregroundStyle(DesignTokens.caution)
            }
            if planReservationsAreCurrent,
              preparedPlanReservations.invalidSnapshotCount > 0
            {
              Label(
                "One or more active production plans could not be read. Their Warehouse reservations remain unavailable.",
                systemImage: "externaldrive.badge.exclamationmark"
              )
              .appFont(.caption)
              .foregroundStyle(DesignTokens.caution)
            }
          }
          .padding(.bottom, DesignTokens.spacingSM)
          .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
            upperControlsContentHeight = $0
          }
        }
        .frame(height: upperControlsHeight)

        // With a scan present, preparing reservations shares the single
        // candidate progress pane instead of showing a second spinner first.
        if planReservationsAreCurrent || analysis != nil {
          calculatorWorkspace(
            analysis,
            candidates: preparedCandidates,
            isRefreshing: !candidatesAreCurrent
          )
        } else {
          ProgressView("Preparing active plan reservations…")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
    }
    .padding(DesignTokens.spacingMD)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .overlay {
      if isFilterGuidePresented {
        OpportunityFilterGuideOverlay(isPresented: $isFilterGuidePresented)
      } else if isDataBasisPresented, let snapshot = analysis {
        OpportunityInfoOverlay(
          isPresented: $isDataBasisPresented,
          title: AppLocalization.text("Data basis and explanations"),
          subtitle: updatedText(snapshot),
          identifier: "market-opportunities.data-basis.panel"
        ) {
          dataBasisDetails(snapshot)
        }
      }
    }
    .task(id: warehouseIdentity) {
      await prepareWarehouse(identity: warehouseIdentity)
    }
    .task(id: OpportunityBlueprintSourceInputs.ownedIdentity(characters)) {
      let owned = await OpportunityBlueprintSourceInputs.ownedBlueprintTypeIDs(
        characters
      )
      guard !Task.isCancelled else { return }
      ownedBlueprintTypeIDs = owned
    }
    // Own Blueprints at the production location make the Blueprint share
    // free (owner decision 29.11.2026).
    .task(
      id: OpportunityBlueprintOwnershipInputs.trigger(
        runtime: runtime,
        characters: characters,
        activePlans: activePlans
      )
    ) {
      await OpportunityBlueprintOwnershipInputs.load(
        runtime: runtime,
        characters: characters,
        activePlans: activePlans
      )
    }
    .task(id: loyaltyStoreOfferTrigger) {
      let trigger = loyaltyStoreOfferTrigger
      guard let analysis else {
        loyaltyStoreBlueprintOffers = [:]
        return
      }
      let offers = await OpportunityAcquisitionInputs.loyaltyStoreBlueprintOffers(
        runtime: runtime,
        analysis: analysis,
        loyaltyPoints: trigger.loyaltyPoints,
        wallets: trigger.wallets
      )
      guard !Task.isCancelled else { return }
      loyaltyStoreBlueprintOffers = offers
    }
    .task(id: planPayloads) {
      let prepared = await StoredPlanReservationProjection.prepare(
        payloads: planPayloads
      )
      guard !Task.isCancelled else { return }
      preparedPlanReservations = prepared
      preparedPlanReservationRevision = planPayloads.hashValue
      openMetrics.mark(
        role: hubRole,
        phase: "reservations",
        details: "plans=\(planPayloads.count)"
      )
    }
    .task(id: candidateTrigger) {
      await prepareCandidates(trigger: candidateTrigger)
    }
    .task(id: ContractReferenceTrigger(
      analysisID: analysis?.id,
      regionScope: runtime.publicContractRegionScope,
      loyaltyStoreCatalogID: runtime.loyaltyStoreCatalog?.id
    )) {
      guard let analysis else { return }
      await OpportunityAcquisitionInputs.loadContractReferences(
        runtime: runtime,
        analysis: analysis
      )
    }
    .task(id: analysis?.id) {
      guard let analysis else { return }
      await OpportunityAcquisitionInputs.loadInventionEstimates(
        runtime: runtime,
        analysis: analysis
      )
    }
    .onAppear {
      restoreCatalogFilters()
      minimumAverageDailyDemand = max(0, minimumAverageDailyDemand)
      normalizeStoredISKFields()
    }
    .task {
      await runtime.loadManufacturingOpportunityAnalysis()
      await runtime.loadManufacturingOpportunityDemand()
      if hubRole != .main {
        await runtime.loadSecondaryHubOpportunityData(role: hubRole)
      }
      openMetrics.mark(
        role: hubRole,
        phase: "analysis-demand",
        details: "rows=\(analysis?.rows.count ?? 0)"
      )
      runtime.prepareMainHubMarketAutomation()
    }
    .onChange(of: analysis?.id) { _, _ in
      discardUnavailableStoredCatalogChoices()
      shoppingCopyStatus = nil
      requestedRunsByTypeID = [:]
      requestedRunTextsByTypeID = [:]
      requestedMEByTypeID = [:]
      requestedMETextsByTypeID = [:]
      requestedTEByTypeID = [:]
      requestedTETextsByTypeID = [:]
      collapseProductionTree()
    }
    .onChange(of: requestedRunsByTypeID) { _, _ in
      scheduleExpandedProductionTreeReload()
    }
    .onChange(of: requestedMEByTypeID) { _, _ in
      scheduleExpandedProductionTreeReload()
    }
    .onChange(of: requestedTEByTypeID) { _, _ in
      scheduleExpandedProductionTreeReload()
    }
    .onDisappear {
      productionTreeTask?.cancel()
      productionTreeRunSyncTask?.cancel()
    }
  }

  private func calculatorWorkspace(
    _ snapshot: ManufacturingOpportunitySnapshot?,
    candidates: [ManufacturingOpportunityCandidate]?,
    isRefreshing: Bool
  ) -> some View {
    Group {
      if let snapshot, let candidates {
        candidatePane(
          snapshot,
          candidates: candidates,
          isRefreshing: isRefreshing
        )
      } else if let snapshot {
        preparingCandidatePane(snapshot)
      } else {
        emptyCandidatePane
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private var emptyCandidatePane: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("CALCULATOR")
          .appFont(.caption.bold())
          .tracking(1.1)
        Spacer()
        Text("No saved item list")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
      .padding(.horizontal, DesignTokens.spacingSM)
      .padding(.vertical, 6)
      .background(DesignTokens.elevated)
      .overlay(alignment: .bottom) {
        Rectangle().fill(DesignTokens.accent).frame(height: 2)
      }
      AppUnavailableView(
        hubText("No Main Hub scan yet"),
        systemImage: "chart.line.uptrend.xyaxis",
        description: Text(
          hubRole == .main
            ? AppLocalization.text(
              "Start the explicit scan to compare published manufacturing recipes against one current Main Hub order-book snapshot."
            )
            : homeHubPendingScanText
        )
      )
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(DesignTokens.canvas)
    .overlay {
      RoundedRectangle(cornerRadius: 2).stroke(DesignTokens.border)
    }
    .hudCornerBrackets(cornerRadius: 2)
  }

  private var header: some View {
    HStack(spacing: DesignTokens.spacingMD) {
      VStack(alignment: .leading, spacing: 2) {
        Text(hubText("Market Opportunities · Main Hub"))
          .appFont(.title2.bold())
          .nexusPageTitle()
        Text(
          hubText(
            "Main Hub market · Production candidates · Ranking · Planner handoff"
          )
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }
      Spacer()
      VStack(alignment: .trailing, spacing: 2) {
        Button {
          runtime.setMainHubMarketAutomaticUpdatesEnabled(
            !runtime.mainHubMarketAutomaticUpdatesEnabled
          )
        } label: {
          Label(
            runtime.mainHubMarketAutomaticUpdatesEnabled
              ? "Automatic updates active" : "Automatic updates paused",
            systemImage: runtime.mainHubMarketAutomaticUpdatesEnabled
              ? "clock.arrow.circlepath" : "pause.circle"
          )
        }
        .buttonStyle(.borderless)
        .appFont(.caption)
        .foregroundStyle(
          runtime.mainHubMarketAutomaticUpdatesEnabled
            ? DesignTokens.positive : DesignTokens.textSecondary
        )
        .help(
          runtime.mainHubMarketAutomaticUpdatesEnabled
            ? "Pause Main Hub updates" : "Resume Main Hub updates"
        )
        // Scan time stays visible; the data basis itself sits in the
        // overlay (owner decision 29.11.2026).
        if let analysis {
          Text(updatedText(analysis))
            .appFont(.caption.monospacedDigit())
            .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      Button {
        isDataBasisPresented = false
        isFilterGuidePresented = true
      } label: {
        Label(
          AppLocalization.text(OpportunityFilterGuide.panelTitle),
          systemImage: "info.circle"
        )
      }
      .buttonStyle(.bordered)
      .accessibilityIdentifier("market-opportunities.filter-guide.open")
      Button {
        isFilterGuidePresented = false
        isDataBasisPresented = true
      } label: {
        Label(
          AppLocalization.text("Data basis"),
          systemImage: "chart.bar.doc.horizontal"
        )
      }
      .buttonStyle(.bordered)
      .disabled(analysis == nil)
      .help(
        analysis == nil
          ? hubText("No Main Hub scan yet")
          : AppLocalization.text("Data basis and explanations")
      )
      .accessibilityIdentifier("market-opportunities.data-basis.open")
      if runtime.isAnalyzingManufacturingOpportunities || manualScan.task != nil {
        stopScanButton
      } else {
        Button {
          startAnalysis()
        } label: {
          Label("Update", systemImage: "arrow.clockwise")
        }
        .buttonStyle(.borderedProminent)
        .disabled(runtime.isHubScanBlockedByESICache)
        .help(runtime.hubScanBlockedText ?? "")
        .accessibilityIdentifier("market-opportunities.scan")
      }
    }
  }

  private var stopScanButton: some View {
    Button("Stop safely", role: .cancel) { manualScan.cancel() }
      .buttonStyle(.bordered)
      .disabled(manualScan.task == nil)
      .accessibilityIdentifier("market-opportunities.cancel")
  }

  private var filterDeck: some View {
    VStack(alignment: .leading, spacing: 0) {
      FullWidthDisclosure(isExpanded: $filterDeckExpanded) {
        HStack(spacing: DesignTokens.spacingSM) {
          Label("Filters", systemImage: "line.3.horizontal.decrease.circle")
            .appFont(.headline)
          Spacer()
        }
        .padding(DesignTokens.spacingSM)
      } content: {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          // Four columns side by side, below each other when narrower
          // (owner decision 28.11.2026); explanations sit in the info overlay.
          OpportunityFilterColumnsLayout(spacing: DesignTokens.spacingSM) {
            unifiedFilters
          }

          Divider()
          searchToolbar
        }
        .padding(.horizontal, DesignTokens.spacingSM)
        .padding(.bottom, DesignTokens.spacingSM)
      }
      .accessibilityIdentifier("market-opportunities.filters")
    }
    .background(DesignTokens.panel)
    .overlay {
      RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
        .stroke(DesignTokens.border)
    }
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
    .hudCornerBrackets(cornerRadius: DesignTokens.badgeRadius)
  }

  /// Four filter columns (owner decision 28.11.2026): Products with
  /// Production class, Catalog with Result, Minimum values, Costs and budget
  /// with Favorites. Explanations live in `OpportunityFilterGuide`; the cards
  /// keep only their controls and warnings about the current data.
  @ViewBuilder
  private var unifiedFilters: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      filterColumn(OpportunityFilterGuide.products) {
        Grid(
          alignment: .leading,
          horizontalSpacing: DesignTokens.spacingMD,
          verticalSpacing: 3
        ) {
          GridRow {
            familyToggle(.ships)
            familyToggle(.modules)
            familyToggle(.charges)
          }
          GridRow {
            familyToggle(.drones)
            familyToggle(.rigs)
            familyToggle(.structures)
          }
          GridRow {
            familyToggle(.reactions)
            familyToggle(.boosters)
            familyToggle(.implants)
          }
          GridRow {
            familyToggle(.components)
            familyToggle(.deployables)
            familyToggle(.other)
          }
        }
      }

      filterColumn(OpportunityFilterGuide.productionClass, fillsHeight: true) {
        HStack(alignment: .top, spacing: DesignTokens.spacingMD) {
          VStack(alignment: .leading, spacing: 3) {
            productionClassToggle(.techI)
            productionClassToggle(.techII)
            productionClassToggle(.techIII)
          }
          VStack(alignment: .leading, spacing: 3) {
            productionClassToggle(.faction)
            productionClassToggle(.storyline)
            productionClassToggle(.other)
          }
        }
        if !hasProductionClassMetadata {
          OpportunityExplanationButton(
            title: "Production-class filter is incomplete",
            explanation:
              "This saved scan does not contain the required SDE meta-group or tech-level fields for every candidate. The app keeps those rows under Other or unclassified instead of guessing from names. Update the SDE catalog and run the Main Hub analysis again to populate the factual classification.",
            systemImage: "exclamationmark.triangle",
            color: DesignTokens.caution,
            font: .caption
          )
          .frame(maxWidth: 300, alignment: .leading)
        }
      }
    }
    .layoutValue(key: OpportunityFilterMinimumWidth.self, value: 300)

    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      filterColumn(OpportunityFilterGuide.catalog) {
        Picker("Category", selection: $selectedCategory) {
          Text("All categories").tag("")
          ForEach(categories, id: \.self) { Text($0).tag($0) }
        }
        .frame(maxWidth: .infinity)
        Picker("Group", selection: $selectedGroup) {
          Text("All groups").tag("")
          ForEach(groups, id: \.self) { Text($0).tag($0) }
        }
        .frame(maxWidth: .infinity)
      }

      filterColumn(OpportunityFilterGuide.result, fillsHeight: true) {
        Picker("Value", selection: $valueFilter) {
          ForEach(ManufacturingOpportunityValueFilter.allCases) {
            Text($0.title).tag($0)
          }
        }
        .frame(maxWidth: .infinity)
        Picker("Blueprint", selection: $blueprintAvailabilityFilter) {
          ForEach(ManufacturingOpportunityBlueprintAvailabilityFilter.allCases) {
            Text($0.title).tag($0)
          }
        }
        .frame(maxWidth: .infinity)
        .help(
          "Available: a BPO sell order at the Main Hub, an own BPO or BPC of any character, or a BPC or BPO contract in the selected contract regions. Missing: none of the three. Invention and Loyalty Store do not count."
        )
        if blueprintAvailabilityFilter != .all,
          let notLoaded = blueprintSourceNotLoadedText
        {
          Label(notLoaded, systemImage: "exclamationmark.triangle")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.caution)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .layoutValue(key: OpportunityFilterMinimumWidth.self, value: 240)

    filterColumn(OpportunityFilterGuide.minimumValues, fillsHeight: true) {
      HStack(spacing: 4) {
        Text("Minimum average daily demand")
          .appFont(.caption)
          .lineLimit(1)
        Spacer(minLength: DesignTokens.spacingXS)
        TextField(
          "Minimum average daily demand",
          value: minimumAverageDailyDemandBinding,
          format: groupedIntegerFormat
        )
        .textFieldStyle(.roundedBorder)
        .multilineTextAlignment(.trailing)
        .frame(width: 80)
        Stepper(
          "Minimum average daily demand",
          value: minimumAverageDailyDemandBinding,
          in: 0...1_000_000
        )
        .labelsHidden()
        .controlSize(.small)
      }
      .help(
        "Zero disables this filter. A positive value shows only rows whose known multi-day average daily demand reaches the threshold."
      )
      .accessibilityHint(
        "Zero disables this filter. A positive value shows only rows whose known multi-day average daily demand reaches the threshold."
      )
      OpportunityThresholdControl(
        title: "Minimum ROI",
        steps: OpportunityThresholdSteps.returnOnInvestmentPercent,
        kind: .percent,
        value: $minimumReturnOnInvestmentPercent
      )
      OpportunityThresholdControl(
        title: "Minimum ISK / h",
        steps: OpportunityThresholdSteps.isk,
        kind: .isk,
        value: $minimumISKPerHour
      )
      Picker("Profit filter", selection: $profitThresholdMetric) {
        Text("Profit").tag(ManufacturingOpportunityProfitThresholdMetric.profit)
        Text("Daily profit potential")
          .tag(ManufacturingOpportunityProfitThresholdMetric.dailyProfitPotential)
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .controlSize(.small)
      .help(
        "Choose which figure the profit slider compares: the profit of the row or its daily profit potential."
      )
      OpportunityThresholdControl(
        title: profitThresholdMetric == .profit
          ? "Minimum profit" : "Minimum daily profit potential",
        steps: OpportunityThresholdSteps.isk,
        kind: .isk,
        value: $minimumProfit
      )
    }
    .layoutValue(key: OpportunityFilterMinimumWidth.self, value: 280)

    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      filterColumn(OpportunityFilterGuide.costs) {
        compactToggle("Build intermediates yourself", isOn: $buildsIntermediates)
          .help(
            Text(
              AppLocalization.text(
                "Components, reaction products and other buildable inputs are costed from their materials down to bought raw materials, including the exact installation or reaction cost of each intermediate job. Each intermediate uses the cheaper of building and buying at the Planner's purchase locations. Intermediates use the Planner's default intermediate ME; reactions have no ME or TE. This remains an estimate: the Planner stays authoritative."
              )
            )
          )
        if buildsIntermediates, analysis.map({ $0.componentBuildsResolved != true }) == true {
          Label(
            "Update the scan to cost intermediates from their materials.",
            systemImage: "arrow.clockwise"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
          .fixedSize(horizontal: false, vertical: true)
        }
        Label("Blueprint cost automatic", systemImage: "doc.text.magnifyingglass")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
          .help(Text(AppLocalization.text(OpportunityBlueprintCostText.rule)))
        TextField(
          "Maximum material purchases (ISK)",
          text: $maximumMaterialPurchaseISKText
        )
        .textFieldStyle(.roundedBorder)
        .groupedNumberInput($maximumMaterialPurchaseISKText)
        .help(
          "Limits new wallet cash for material shortfalls; Warehouse stock keeps its replacement value but does not consume this budget."
        )
        .accessibilityHint(
          "Limits new wallet cash for material shortfalls; Warehouse stock keeps its replacement value but does not consume this budget."
        )
        if maximumMaterialPurchaseISKIsInvalid {
          OpportunityExplanationButton(
            title: "Enter a valid ISK amount",
            explanation:
              "The material-purchase limit must be empty or a non-negative ISK amount. It limits only new wallet cash for material shortfalls. Invalid input does not become zero and cannot silently exclude every candidate.",
            systemImage: "exclamationmark.triangle",
            color: DesignTokens.caution,
            font: .caption
          )
        }
      }

      filterColumn(OpportunityFilterGuide.favorites, fillsHeight: true) {
        compactToggle("Favorites only", isOn: $favoritesOnly)
      }
    }
    .layoutValue(key: OpportunityFilterMinimumWidth.self, value: 240)
  }

  private var searchToolbar: some View {
    HStack(spacing: DesignTokens.spacingSM) {
      TextField("Search item name (3+ characters)", text: $searchText)
        .textFieldStyle(.roundedBorder)
        .accessibilityHint("Search starts after at least three characters.")
        .frame(minWidth: 260, idealWidth: 420, maxWidth: 540)
      Button("Clear filters") { resetFilters() }
        .buttonStyle(.bordered)
      Button("Select all") { selectAllCatalogFilters() }
        .buttonStyle(.bordered)
      Button("Uncheck all") { uncheckAllCatalogFilters() }
        .buttonStyle(.bordered)
      Spacer()
    }
  }

  private var scanProgress: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      if let fraction = scanProgressValue.fractionCompleted {
        ProgressView(value: fraction)
      } else {
        ProgressView()
      }
      HStack {
        Text(hubText("Loading the configured Main Hub order book"))
        Spacer()
        if scanProgressValue.totalPages > 0 {
          Text(
            AppLocalization.format(
              "%@ / %@ pages",
              formatInteger(
                scanProgressValue.completedPages
              ),
              formatInteger(scanProgressValue.totalPages)
            )
          )
          .monospacedDigit()
        }
      }
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func updatedText(_ snapshot: ManufacturingOpportunitySnapshot) -> String {
    AppLocalization.format(
      "Updated %@",
      snapshot.marketSource.capturedAt.formatted(
        date: .abbreviated,
        time: .shortened
      )
    )
  }

  /// Warnings about this scan that stay above the calculator. General notes
  /// and explanations sit in the data basis overlay (owner decision
  /// 29.11.2026).
  @ViewBuilder
  private func scanNotices(_ snapshot: ManufacturingOpportunitySnapshot) -> some View {
    let warnings = snapshot.warnings.filter { !OpportunityScanNotes.isGeneralNote($0) }
    let hasUnresolvedActivities =
      !snapshot.productionWarehouseScope.unresolvedActivities.isEmpty
    if hasUnresolvedActivities || opportunityDemandError != nil || !warnings.isEmpty {
      VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
        if hasUnresolvedActivities {
          Label(
            "Some production activities do not have an exact assigned asset location and are excluded from Warehouse allocation.",
            systemImage: "shippingbox.and.arrow.backward.fill"
          )
          .foregroundStyle(DesignTokens.caution)
        }
        if let demandError = opportunityDemandError {
          Label(demandError.localizedUI, systemImage: "externaldrive.badge.exclamationmark")
            .foregroundStyle(DesignTokens.caution)
        }
        ForEach(warnings) { warning in
          scanWarningLabel(warning)
        }
      }
      .appFont(.caption)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(DesignTokens.spacingSM)
      .background(DesignTokens.panel)
      .overlay {
        RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
          .stroke(DesignTokens.border)
      }
      .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
      .hudCornerBrackets(cornerRadius: DesignTokens.badgeRadius)
      .accessibilityIdentifier("market-opportunities.scan-notices")
    }
  }

  private func scanWarningLabel(_ warning: DomainWarning) -> some View {
    Label(
      presentedWarning(warning),
      systemImage: warning.severity == .blocking
        ? "xmark.octagon.fill" : "info.circle"
    )
    .foregroundStyle(
      warning.severity == .blocking
        ? DesignTokens.negative : DesignTokens.caution
    )
    .fixedSize(horizontal: false, vertical: true)
  }

  /// Content of the data basis overlay: scan route and coverage, general
  /// notes of the scan and the explanations of the table.
  private func dataBasisDetails(_ snapshot: ManufacturingOpportunitySnapshot) -> some View {
    let notes = snapshot.warnings.filter(OpportunityScanNotes.isGeneralNote)
    return VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      OpportunityInfoCard(title: AppLocalization.text("Data basis")) {
        HStack(spacing: DesignTokens.spacingXS) {
          Image(systemName: "building.columns")
            .foregroundStyle(DesignTokens.textSecondary)
          EVEEntityText(value: snapshot.mainHub.name, font: .callout)
          Text("→")
          Image(systemName: "hammer.fill")
            .foregroundStyle(DesignTokens.textSecondary)
          if snapshot.productionWarehouseScope.locations.count == 1,
            let location = snapshot.productionWarehouseScope.locations.first
          {
            EVEEntityText(value: location.structureName, font: .callout)
          } else {
            Text(
              verbatim: productionScopeLabel(
                snapshot.productionWarehouseScope
              )
            )
          }
        }
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 220, maximum: 340), alignment: .leading)],
          alignment: .leading,
          spacing: DesignTokens.spacingXS
        ) {
          Label(
            AppLocalization.format(
              "Production candidates: %@",
              formatInteger(snapshot.coverage.candidateCount)
            ),
            systemImage: "shippingbox.and.arrow.backward"
          )
          Text(
            AppLocalization.format(
              "Complete manufacturing definitions: %@",
              formatInteger(
                snapshot.coverage.completeManufacturingDefinitionCount
              )
            )
          )
          if let reactionCount =
            snapshot.coverage.completeReactionDefinitionCount
          {
            Text(
              AppLocalization.format(
                "Complete reaction definitions: %@",
                formatInteger(reactionCount)
              )
            )
          }
          Text(
            AppLocalization.format(
              "With sell orders: %@",
              formatInteger(snapshot.coverage.candidatesWithSellOrders)
            )
          )
          Text(
            AppLocalization.format(
              "With buy orders: %@",
              formatInteger(snapshot.coverage.candidatesWithBuyOrders)
            )
          )
          Text(
            OpportunityHubText.adapt(
              AppLocalization.format(
                "Main Hub active order types: %@",
                formatInteger(snapshot.coverage.mainHubActiveOrderTypeCount)
              ),
              for: hubRole
            )
          )
          if let demand = snapshot.demand {
            Text(
              AppLocalization.format(
                "Rolling demand samples: %@",
                formatInteger(demand.sampleCount)
              )
            )
            if let history = opportunityDemand,
              history.regionID == demand.regionID,
              history.locationID == demand.locationID
            {
              Text(
                AppLocalization.format(
                  "Demand history: %@ UTC days",
                  formatInteger(history.dailyHistory?.count ?? 0)
                )
              )
            } else {
              Text("Demand history unavailable")
            }
          } else {
            Text(
              AppLocalization.format(
                "Rolling demand samples: %@",
                formatInteger(0)
              )
            )
            Text("Demand history unavailable")
          }
        }
        .monospacedDigit()
      }

      if !notes.isEmpty {
        OpportunityInfoCard(title: AppLocalization.text("Scan notes")) {
          ForEach(notes) { warning in
            scanWarningLabel(warning)
          }
        }
      }

      OpportunityInfoCard(title: AppLocalization.text("Explanations")) {
        Text(
          "A candidate is a complete published manufacturing or reaction product. Products without an active Main-Hub sell order remain visible with unavailable revenue and profitability instead of disappearing. Active orders are not completed sales."
        )
        .fixedSize(horizontal: false, vertical: true)
        Text(
          "Build transfers this row's complete output and Runs to the Planner. Manufacturing rows also transfer ME and TE; reactions have neither. A like-for-like Main-Hub comparison also requires the same material sources, applicable Blueprint costs and market depth: this table screens the direct published recipe with captured prices, while the Planner can recursively build intermediates and refresh deeper order-book quantities."
        )
        .fixedSize(horizontal: false, vertical: true)
        if let demand = snapshot.demand,
          demand.sampleCount >= 2,
          demand.comparedOrderCountByType != nil,
          demand.observationDuration
            >= ManufacturingOpportunityDemandSnapshot
            .minimumRateObservationDuration
        {
          Text(
            OpportunityHubText.adapt(
              AppLocalization.format(
                "Daily demand is normalized from the exact Main Hub lower bound observed between %@ and %@. Each item needs a surviving comparable order and at least 30 minutes of observation.",
                formatUTCTime(demand.firstObservedAt),
                formatUTCTime(demand.lastObservedAt)
              ),
              for: hubRole
            )
          )
          .fixedSize(horizontal: false, vertical: true)
        } else {
          Text(
            hubText(
              "A second exact Main Hub scan at least 30 minutes after the baseline is required before a daily demand rate can be calculated."
            )
          )
          .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .accessibilityIdentifier("market-opportunities.analysis-basis")
  }

  private func candidatePane(
    _ snapshot: ManufacturingOpportunitySnapshot,
    candidates unorderedCandidates: [ManufacturingOpportunityCandidate],
    isRefreshing: Bool
  ) -> some View {
    let favorites = favoriteIDs
    // Favorites lead without a new projection, so a star click reorders
    // the table immediately.
    let candidates = ManufacturingOpportunityFavoriteOrdering.favoritesFirst(
      unorderedCandidates,
      favorites: favorites,
      typeID: \.row.productTypeID
    )
    return VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("CALCULATOR")
          .appFont(.caption.bold())
          .tracking(1.1)
        Spacer()
        if isRefreshing {
          HStack(spacing: 4) {
            ProgressView().controlSize(.mini)
            Text("Updating")
          }
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
          .accessibilityElement(children: .combine)
        }
        Text(
          verbatim:
            "\(formatInteger(candidates.count)) / \(formatInteger(snapshot.rows.count))"
        )
        .appFont(.caption.monospacedDigit())
        .foregroundStyle(DesignTokens.textSecondary)
      }
      .padding(.horizontal, DesignTokens.spacingSM)
      .padding(.vertical, 6)
      .background(DesignTokens.elevated)
      .overlay(alignment: .bottom) {
        Rectangle().fill(DesignTokens.accent).frame(height: 2)
      }
      GeometryReader { geometry in
        ScrollView(.horizontal) {
          VStack(alignment: .leading, spacing: 0) {
            opportunityHeader
            ScrollView(.vertical) {
              LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(candidates) { candidate in
                  opportunityRow(
                    candidate.row,
                    costs: candidate.costs,
                    isFavorite: favorites.contains(candidate.row.productTypeID),
                    fieldOrder: candidates
                  )
                }
              }
            }
            .defaultScrollAnchor(.top)
          }
          .frame(
            height: ManufacturingOpportunityTableLayout.clampedViewportLength(
              geometry.size.height
            ),
            alignment: .topLeading
          )
          .fixedSize(horizontal: true, vertical: false)
        }
        .defaultScrollAnchor(.leading)
        .accessibilityIdentifier("market-opportunities.table")
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(DesignTokens.canvas)
    .overlay {
      RoundedRectangle(cornerRadius: 2).stroke(DesignTokens.border)
    }
    .hudCornerBrackets(cornerRadius: 2)
  }

  private func preparingCandidatePane(
    _ snapshot: ManufacturingOpportunitySnapshot
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("CALCULATOR")
          .appFont(.caption.bold())
          .tracking(1.1)
        Spacer()
        Text(verbatim: "— / \(formatInteger(snapshot.rows.count))")
          .appFont(.caption.monospacedDigit())
          .foregroundStyle(DesignTokens.textSecondary)
      }
      .padding(.horizontal, DesignTokens.spacingSM)
      .padding(.vertical, 6)
      .background(DesignTokens.elevated)
      .overlay(alignment: .bottom) {
        Rectangle().fill(DesignTokens.accent).frame(height: 2)
      }
      ProgressView("Preparing Market opportunities…")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(DesignTokens.canvas)
    .overlay {
      RoundedRectangle(cornerRadius: 2).stroke(DesignTokens.border)
    }
    .hudCornerBrackets(cornerRadius: 2)
  }

  private var opportunityHeader: some View {
    HStack(spacing: 0) {
      headerCell("", width: 32)
      sortableHeaderCell("Item", column: .item, width: 210, alignment: .leading)
      sortableHeaderCell("Daily demand", column: .demand, width: 155)
      sortableHeaderCell("Quantity", column: .quantity, width: 70)
      sortableHeaderCell("Runs", column: .runs, width: 68)
      sortableHeaderCell("ME", column: .materialEfficiency, width: 58)
      sortableHeaderCell("TE", column: .timeEfficiency, width: 58)
      sortableHeaderCell("Duration", column: .duration, width: 80)
      sortableHeaderCell("Cost", column: .cost, width: 100)
      sortableHeaderCell("Revenue", column: .revenue, width: 100)
      sortableHeaderCell("Sales tax", column: .salesTax, width: 85)
      sortableHeaderCell("Broker fee", column: .brokerFee, width: 85)
      sortableHeaderCell("Profit", column: .profit, width: 105)
      sortableHeaderCell(
        "Daily profit potential",
        column: .dailyProfitPotential,
        width: 125
      )
      sortableHeaderCell("Contract price", column: .contractPrice, width: 115)
      sortableHeaderCell("Contract profit", column: .contractProfit, width: 120)
      sortableHeaderCell("ROI", column: .roi, width: 65)
      sortableHeaderCell("ISK / h", column: .iskPerHour, width: 95)
      sortableHeaderCell("ISK / m³", column: .iskPerCubicMeter, width: 95)
        .padding(.leading, DesignTokens.spacingSM)
      if hubRole == .coalition {
        sortableHeaderCell(
          "Home → Coalition",
          column: .onwardTransport,
          width: 120
        )
        .padding(.leading, DesignTokens.spacingSM)
      }
      sortableHeaderCell("Group", column: .group, width: 145, alignment: .leading)
        .padding(.leading, DesignTokens.spacingSM)
      sortableHeaderCell("Category", column: .category, width: 125, alignment: .leading)
    }
    .background(DesignTokens.panel)
    .overlay(alignment: .bottom) {
      Rectangle().fill(DesignTokens.border).frame(height: 1)
    }
  }

  private func opportunityRow(
    _ row: ManufacturingOpportunityRow,
    costs: ManufacturingOpportunityCostProjection,
    isFavorite: Bool,
    fieldOrder: [ManufacturingOpportunityCandidate]
  ) -> some View {
    HStack(spacing: 0) {
      Button {
        toggleFavorite(row.productTypeID)
      } label: {
        Image(
          systemName: isFavorite ? "star.fill" : "star"
        )
        .foregroundStyle(
          isFavorite ? DesignTokens.highlight : DesignTokens.textSecondary
        )
        .frame(width: 32)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Toggle favorite")
      // The hammer hands the row over (owner decision 29.11.2026); the former
      // "Add to Planner" column is gone.
      EVEItemText(
        value: row.productName,
        typeID: row.productTypeID,
        font: .caption.monospacedDigit(),
        lineLimit: 1,
        accessibilityIdentifier:
          "market-opportunities.product.copy.\(row.productTypeID)",
        showsMarketStockHistory: !PerformanceDebugSwitch.rowlinks.isDisabled,
        showsPlannerBuild: !PerformanceDebugSwitch.rowlinks.isDisabled,
        plannerBuildRowHandoff: {
          onBuildInPlanner(
            MainHubOpportunityPlannerHandoff.request(
              productTypeID: row.productTypeID,
              productName: row.productName,
              requestedRuns: row.runs,
              wantedQuantity: Int(clamping: row.producedQuantity),
              materialEfficiency: row.displayedMaterialEfficiency ?? 0,
              timeEfficiency: row.displayedTimeEfficiency ?? 0,
              targetMarket: hubRole
            )
          )
        }
      )
      .help(row.productName)
      .frame(width: 210, alignment: .leading)
      dailyDemandCell(row)
      textCell(formatInteger(row.producedQuantity), width: 70)
      requestedRunsCell(row, fieldOrder: fieldOrder)
      requestedEfficiencyCell(row, kind: .material, fieldOrder: fieldOrder)
      requestedEfficiencyCell(row, kind: .time, fieldOrder: fieldOrder)
      textCell(formatDuration(row.durationSeconds), width: 80)
      ExplainedTableCell(title: "Cost", width: 100, alignment: .trailing) {
        let signal = costs.blueprintAcquisition.flatMap(blueprintSignal)
        VStack(alignment: .trailing, spacing: 0) {
          Text(verbatim: formatISK(costs.totalCost))
            .appFont(.caption.monospacedDigit())
            .lineLimit(1)
            .foregroundStyle(
              costs.blueprintAcquisition?.signal == .missing
                ? DesignTokens.negative : DesignTokens.textPrimary
            )
          if let signal {
            HStack(spacing: 3) {
              Circle()
                .fill(signal.color)
                .frame(width: 6, height: 6)
              Text(verbatim: signal.text)
                .appFont(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(signal.color)
            }
          }
        }
      } detail: {
        costBreakdown(row, costs: costs)
      }
      textCell(formatISK(costs.grossRevenue), width: 100)
      textCell(formatISK(costs.salesTax), width: 85)
      textCell(formatISK(costs.brokerFee), width: 85)
      textCell(
        formatSignedISK(costs.profit),
        width: 105,
        color: costs.profit.map {
          $0 >= 0 ? DesignTokens.positive : DesignTokens.negative
        } ?? DesignTokens.caution
      )
      textCell(
        formatSignedISK(
          ManufacturingOpportunityScenarioProjector.dailyProfitPotential(
            for: row,
            costs: costs
          )
        ),
        width: 125,
        color: costs.profit.map {
          $0 >= 0 ? DesignTokens.positive : DesignTokens.negative
        } ?? DesignTokens.caution
      )
      textCell(
        contractCellText(formatISK(costs.contract?.unitPrice), costs.contract),
        width: 115,
        color: contractCellColor(costs.contract, value: nil),
        explanationTitle: "Contract price",
        help: contractCellHelp(costs.contract, isProfit: false)
      )
      textCell(
        contractCellText(
          formatSignedISK(costs.contract?.profit),
          costs.contract
        ),
        width: 120,
        color: contractCellColor(costs.contract, value: costs.contract?.profit),
        explanationTitle: "Contract profit",
        help: contractCellHelp(costs.contract, isProfit: true)
      )
      textCell(formatPercent(costs.returnOnInvestment), width: 65)
      textCell(formatISK(costs.iskPerHour), width: 95)
      textCell(formatISK(costs.iskPerCubicMeter), width: 95)
        .padding(.leading, DesignTokens.spacingSM)
      if hubRole == .coalition {
        textCell(
          formatISK(costs.onwardTransportCost),
          width: 120,
          color: costs.onwardTransportCost == nil
            ? DesignTokens.caution : DesignTokens.textPrimary
        )
        .padding(.leading, DesignTokens.spacingSM)
      }
      textCell(row.groupName, width: 145, alignment: .leading)
        .padding(.leading, DesignTokens.spacingSM)
      textCell(row.categoryName, width: 125, alignment: .leading)
    }
    .padding(.vertical, 5)
    .overlay(alignment: .bottom) { Divider() }
    .accessibilityElement(children: .contain)
  }

  private func headerCell(
    _ title: LocalizedStringKey,
    width: CGFloat,
    alignment: Alignment = .trailing
  ) -> some View {
    Text(title)
      .appFont(.caption.bold())
      .foregroundStyle(DesignTokens.textSecondary)
      .frame(width: width, alignment: alignment)
      .padding(.vertical, 6)
  }

  private func sortableHeaderCell(
    _ title: LocalizedStringKey,
    column: ManufacturingOpportunitySortColumn,
    width: CGFloat,
    alignment: Alignment = .trailing
  ) -> some View {
    Button {
      if tableSort?.column == column {
        tableSort = ManufacturingOpportunitySortDescriptor(
          column: column,
          direction: tableSort?.direction.toggled ?? .ascending
        )
      } else {
        tableSort = ManufacturingOpportunitySortDescriptor(
          column: column,
          direction: .ascending
        )
      }
    } label: {
      HStack(spacing: 3) {
        Text(title)
          .lineLimit(1)
        if tableSort?.column == column {
          Image(
            systemName: tableSort?.direction == .ascending
              ? "chevron.up" : "chevron.down"
          )
          .appFont(.caption2)
        }
      }
      .appFont(.caption.bold())
      .foregroundStyle(DesignTokens.textSecondary)
      .frame(width: width, alignment: alignment)
      .padding(.vertical, 6)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .help(Text(sortableColumnHelpText(column)))
    .accessibilityLabel(title)
    .accessibilityValue(
      tableSort?.column == column
        ? (tableSort?.direction == .ascending ? "Ascending" : "Descending")
        : "Not sorted"
    )
  }

  private func sortableColumnHelpText(
    _ column: ManufacturingOpportunitySortColumn
  ) -> String {
    if column == .contractPrice {
      return AppLocalization.text(
        "Contract price: lowest unit price of a comparable public Item Exchange contract in the local index for exactly this product, one offered line, no requested line and a positive price; bundles are excluded. The search covers the whole imported universe, as in the Planner. ≈ marks a provisional value while the index is incomplete. No offer stays unavailable. Click to sort."
      )
    }
    if column == .contractProfit {
      return AppLocalization.text(
        "Contract profit: contract price × produced units, minus the confirmed public-contract fee rate of this hub and the total cost. Market sales tax and broker fee do not apply. Green with + is a gain, red with − is a loss. ≈ marks a provisional value while the index is incomplete. Without a confirmed rate the value is shown before the contract fee. Click to sort."
      )
    }
    if column == .onwardTransport {
      return AppLocalization.text(
        "Home → Coalition: onward transport of the complete output from the Home Hub to the Coalition Hub, by a matching Jump Freighter service route or otherwise by the own Jump Freighter. It is part of Cost. Missing route, pilot or tariff keeps it unavailable. Click to sort."
      )
    }
    if hubRole == .coalition, column == .cost {
      return AppLocalization.text(
        "Total cost: material replacement value plus installation, the Blueprint share (an own BPO or formula at the production location is free, own BPC runs count at their replacement value, the remaining runs at the cheapest acquisition), the inbound transport from the purchase locations and the Home → Coalition transport. No return leg to the Main Hub is included. Warehouse stock keeps its replacement value; only the shortfall consumes purchase cash. Click to sort."
      )
    }
    if hubRole != .main, column == .cost {
      return AppLocalization.text(
        "Total cost: material replacement value plus installation, the Blueprint share (an own BPO or formula at the production location is free, own BPC runs count at their replacement value, the remaining runs at the cheapest acquisition) and the required inbound transport from the purchase locations. Products are sold at this hub, so no return leg to the Main Hub is included. Warehouse stock keeps its replacement value; only the shortfall consumes purchase cash. Click to sort."
      )
    }
    switch column {
    case .revenue, .salesTax, .brokerFee:
      return hubText(sortableColumnHelp(column))
    default:
      return AppLocalization.text(sortableColumnHelp(column))
    }
  }

  private func sortableColumnHelp(
    _ column: ManufacturingOpportunitySortColumn
  ) -> String {
    switch column {
    case .item:
      "Item: the manufactured or reacted product. Click the name to copy it; the hammer hands the row with its quantity, Runs, ME and TE to the Planner. Click to sort."
    case .quantity:
      "Quantity: units produced by the row's Runs, using the SDE output per run. Click to sort."
    case .duration:
      "Duration: production time of all Runs with the row's TE and the facility time bonus, without skills or slot planning. Click to sort."
    case .group:
      "Group: SDE item group of the product. Click to sort."
    case .category:
      "Category: SDE item category of the product. Click to sort."
    case .cost:
      "Total cost: material replacement value plus installation, the Blueprint share and both required transport legs. An own BPO or reaction formula at the production location costs nothing; own BPC runs there count at their replacement value. The remaining runs are charged with the cheapest route: BPC contracts in the selected contract regions, the Loyalty Store with own LP, the expected invention cost or a BPO or formula at its full price. The line below shows the Blueprint source: green own, yellow acquired, red no source or no value. Without a route, Tech II/III, Loyalty Store, Faction and Storyline Blueprints keep the cost unavailable. Warehouse stock keeps its replacement value; only the shortfall consumes purchase cash. Click to sort."
    case .revenue:
      "Gross revenue: lowest active sell-order price at the exact Main Hub multiplied by the complete scenario output. No tax or fee has been deducted yet. Click to sort."
    case .salesTax:
      "Sales tax: gross revenue multiplied by the effective trader sales-tax rate from the configured Main-Hub Profile. It is deducted from revenue. Click to sort."
    case .brokerFee:
      "Broker fee: gross revenue multiplied by the effective broker-fee rate from the configured Main-Hub Profile. It is deducted from revenue. Click to sort."
    case .profit:
      "Profit: gross revenue minus sales tax and broker fee, then minus total cost. If any required market, fee, Warehouse or logistics value is unavailable, profit remains unavailable. Click to sort."
    case .dailyProfitPotential:
      "Daily profit potential: scenario profit divided by produced units, multiplied by the lower of the selected batch quantity and currently observed daily demand. It cannot exceed this batch's profit and is not a sales guarantee. Click to sort."
    case .demand:
      "Daily demand shows the conservative current exact-hub rate, plus the previous UTC day and the average of known recorded days where available. Missing observations remain unavailable. Click to sort by current demand."
    case .runs:
      "Runs is editable for each item. A change recalculates only that row from the saved Main Hub scenario and captured weighted unit prices; use Update for fresh market depth. Click the heading to sort."
    case .materialEfficiency:
      "ME is editable for manufacturing items and changes material quantities with EVE rounding. Reactions have no ME and remain unavailable in this column. Tech I modules start at ME 10, Loyalty Store BPC products at ME 0 and Tech II candidates at ME 3 until a concrete Blueprint is selected in the Planner. Click the heading to sort."
    case .timeEfficiency:
      "TE is editable for manufacturing items and changes production duration. Reactions have no TE and remain unavailable in this column. Tech I modules start at TE 20, Loyalty Store BPC products at TE 0 and Tech II candidates at TE 2 until a concrete Blueprint is selected in the Planner. Click the heading to sort."
    case .roi:
      "ROI: profit divided by total scenario cost. Missing profit or cost remains unavailable. Click to sort."
    case .iskPerHour:
      "ISK per hour: scenario profit divided by the calculated production duration for the row's selected ME and TE. Click to sort."
    case .iskPerCubicMeter:
      "ISK per cubic metre: scenario profit divided by the packaged volume of the complete output. Missing volume remains unavailable. Click to sort."
    default:
      "Click to sort ascending; click again to sort descending."
    }
  }

  /// Provisional contract values carry a leading "≈".
  private func contractCellText(
    _ value: String,
    _ contract: ManufacturingOpportunityContractProjection?
  ) -> String {
    guard let contract, contract.unitPrice != nil else { return value }
    return contract.isProvisional ? "≈ \(value)" : value
  }

  /// The colour carries only the sign of a contract profit; provisional or
  /// before-fee states are marked by "≈" and explained in the cell help.
  private func contractCellColor(
    _ contract: ManufacturingOpportunityContractProjection?,
    value: Double?
  ) -> Color {
    guard let contract, contract.unitPrice != nil else {
      return DesignTokens.textSecondary
    }
    guard let value else { return DesignTokens.textPrimary }
    return value >= 0 ? DesignTokens.positive : DesignTokens.negative
  }

  private func contractCellHelp(
    _ contract: ManufacturingOpportunityContractProjection?,
    isProfit: Bool
  ) -> String {
    guard let contract, contract.unitPrice != nil else {
      return AppLocalization.text(
        "No comparable public contract offer exists in the selected contract regions."
      )
    }
    var parts: [String] = []
    if isProfit, let profit = contract.profit {
      parts.append(
        AppLocalization.text(
          profit >= 0
            ? "Positive: selling by contract earns this amount after all costs."
            : "Negative: selling by contract loses this amount after all costs."
        )
      )
    }
    if contract.isProvisional {
      parts.append(
        AppLocalization.text(
          "≈ Provisional: the Public Contracts index is still incomplete, so a cheaper offer may exist."
        )
      )
    }
    if isProfit, contract.isBeforeContractFee {
      parts.append(
        AppLocalization.text(
          "Before contract fee: no confirmed public-contract fee rate exists for this hub."
        )
      )
    }
    return parts.isEmpty
      ? AppLocalization.text("Confirmed from a complete contract index.")
      : parts.joined(separator: " ")
  }

  private func costBreakdown(
    _ row: ManufacturingOpportunityRow,
    costs: ManufacturingOpportunityCostProjection
  ) -> OpportunityCostBreakdown {
    let summary = AppLocalization.format(
      "Total cost %@ · Materials %@ · Installation %@",
      formatISK(costs.totalCost),
      formatISK(costs.materialCost),
      formatISK(costs.installationCost)
    )
    let secondary = AppLocalization.format(
      "Blueprint %@ · Logistics %@",
      formatISK(costs.blueprintAllocation),
      formatISK(costs.logisticsCost)
    )
    let build = ManufacturingOpportunityComponentBuildPolicy.summary(of: row)
    let buildText: String
    if !buildsIntermediates {
      buildText = AppLocalization.text(
        "Build intermediates yourself is off: every input is bought at the Planner's purchase locations."
      )
    } else if analysis?.componentBuildsResolved != true {
      buildText = AppLocalization.text(
        "This scan has no self-build estimate yet; update the scan to cost intermediates from their materials."
      )
    } else if build.builtInputs > 0 {
      buildText = AppLocalization.format(
        "%lld input(s) costed as built from their materials, including %@ installation or reaction cost of the intermediate jobs.",
        Int64(build.builtInputs),
        formatISK(build.installationCost)
      )
    } else {
      buildText = AppLocalization.text(
        "Every input is bought: building it is not cheaper or not possible."
      )
    }
    let shoppingList = ManufacturingOpportunityMultibuy.shoppingList(
      for: row,
      purchaseNames: analysis?.componentPurchaseNames ?? [:]
    )
    return OpportunityCostBreakdown(
      summary: summary,
      secondarySummary: secondary,
      sale: OpportunityMarketSaleSummary.make(costs: costs, role: hubRole),
      lines: ManufacturingOpportunityMaterialCostLine.lines(for: row),
      notes: [buildText] + [costCellHelp(row, costs)].compactMap { $0 },
      shoppingList: shoppingList,
      materialGroups: analysis?.materialGroupNames ?? [:],
      stockCoverage: ManufacturingOpportunityMultibuy.stockCoverage(
        for: shoppingList.items,
        factualWarehouseQuantities: preparedWarehouse.factualQuantities,
        protectedQuantities: protectedQuantities,
        reservedQuantities: reservedQuantities
      ),
      formatISK: { formatISK($0) },
      formatInteger: { formatInteger($0) }
    )
  }

  private func costCellHelp(
    _ row: ManufacturingOpportunityRow,
    _ costs: ManufacturingOpportunityCostProjection
  ) -> String? {
    guard let acquisition = costs.blueprintAcquisition,
      acquisition.isRequired
    else { return nil }
    let route: String?
    switch acquisition.state {
    case .contract:
      let text = AppLocalization.format(
        "Includes %@ for the BPC purchase: %lld of %lld bought runs from %lld contract(s), purchase price %@.",
        formatISK(acquisition.cost),
        Int64(acquisition.requiredRuns),
        Int64(acquisition.coveredRuns),
        Int64(acquisition.contractCount),
        formatISK(acquisition.purchasePrice)
      )
      route =
        acquisition.isProvisional
        ? text + " "
          + AppLocalization.text(
            "≈ Provisional: the Public Contracts index is still incomplete, so a cheaper offer may exist."
          )
        : text
    case .loyaltyStore:
      route = acquisition.loyaltyStore.map { route in
        AppLocalization.format(
          "Includes %@ for the Loyalty Store BPC from %@: %@ LP at %@ per LP, store cost %@ and required items %@, charged for the used runs. Details are in the row details.",
          formatISK(acquisition.cost),
          route.corporationName
            ?? AppLocalization.text("Unresolved corporation"),
          formatInteger(route.totalLP),
          formatISK(route.iskPerLP),
          formatISK(route.totalISK),
          formatISK(route.requiredItemsValue)
        )
      }
    case .invention:
      route = AppLocalization.format(
        "Includes %@ expected invention cost for %lld runs (T1 copy, datacores at the Main Hub and invention fee per attempt, divided by success chance and output runs; no decryptor).",
        formatISK(acquisition.cost),
        Int64(acquisition.requiredRuns)
      )
    case .originalPurchase:
      route = originalPurchaseText(acquisition)
    case .costMissing:
      route =
        acquisition.isReaction
        ? AppLocalization.text(
          "Formula cost missing: no own formula at a reaction location of the Production Profile and no formula at the Main-Hub market or in the selected contract regions. The row is calculated without a formula share, so cost is too low and profit, ROI and ISK rates are too high."
        )
        : AppLocalization.format(
          "Blueprint cost missing: no attributable BPC contract covers the %lld runs to acquire and no BPO is offered at the Main-Hub market or in the selected contract regions. The row is calculated without a Blueprint share, so cost is too low and profit, ROI and ISK rates are too high.",
          Int64(acquisition.requiredRuns)
        )
    case .unavailable:
      route = AppLocalization.text(
        acquisition.requiresInvention
          ? "Tech II/III BPC: no invention estimate and no covering BPC contract is available. Cost and profit stay unavailable until the estimate is calculated, an offer exists or an own BPC lies at the production location."
          : "Loyalty Store, Faction or Storyline BPC: no attributable BPC contract in the selected contract regions covers the runs, and no character has enough Loyalty Points. Cost and profit stay unavailable until an offer exists, the LP suffice or an own BPC lies at the production location."
      )
    case .owned, .notRequired:
      route = nil
    }
    return [
      blueprintOwnershipText(acquisition),
      route,
      blueprintOriginalComparisonText(acquisition),
    ].compactMap { $0 }.joined(separator: " ")
  }

  /// Traffic light of the Blueprint source (owner decision 29.11.2026):
  /// green own Blueprint, yellow acquired, red no source or no value.
  private func blueprintSignal(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> (text: String, color: Color)? {
    guard let signal = acquisition.signal else { return nil }
    switch signal {
    case .available:
      let key =
        acquisition.isReaction
        ? "Formula owned"
        : (acquisition.owned?.originalCount ?? 0) > 0 ? "BPO owned" : "BPC owned"
      return (AppLocalization.text(key), DesignTokens.positive)
    case .acquire:
      let key: String =
        switch acquisition.state {
        case .loyaltyStore: "LP Store BPC"
        case .invention: "Invent BPC"
        case .originalPurchase: acquisition.isReaction ? "Buy formula" : "Buy BPO"
        case .contract, .owned, .notRequired, .costMissing, .unavailable: "Buy BPC"
        }
      return (AppLocalization.text(key), DesignTokens.signalYellow)
    case .missing:
      let key =
        acquisition.state == .costMissing || acquisition.state == .unavailable
        ? "No source" : "BPC value missing"
      return (AppLocalization.text(key), DesignTokens.negative)
    }
  }

  private func originalSourceText(
    _ offer: ManufacturingOpportunityBlueprintOriginalPurchase
  ) -> String {
    switch offer.source {
    case .market: AppLocalization.text("Main-Hub market")
    case .contract: AppLocalization.text("public contract")
    }
  }

  /// The bought BPO or reaction formula at its full price.
  private func originalPurchaseText(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> String? {
    guard let offer = acquisition.originalOffer else { return nil }
    let text =
      acquisition.isReaction
      ? AppLocalization.format(
        "Includes %@ for buying the reaction formula at its full price (%@).",
        formatISK(offer.price),
        originalSourceText(offer)
      )
      : AppLocalization.format(
        "Includes %@ for buying the BPO at its full price (%@, ME %lld / TE %lld); it builds the %lld runs to acquire.",
        formatISK(offer.price),
        originalSourceText(offer),
        Int64(offer.efficiency.materialEfficiency),
        Int64(offer.efficiency.timeEfficiency),
        Int64(acquisition.requiredRuns)
      )
    return acquisition.isProvisional
      ? text + " "
        + AppLocalization.text(
          "≈ Provisional: the Public Contracts index is still incomplete, so a cheaper offer may exist."
        )
      : text
  }

  /// A BPO that another route undercuts.
  private func blueprintOriginalComparisonText(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> String? {
    guard !acquisition.isReaction, acquisition.requiredRuns > 0,
      acquisition.state != .originalPurchase,
      let offer = acquisition.originalOffer
    else { return nil }
    return AppLocalization.format(
      "A BPO would cost %@ (%@) and is more expensive than the chosen route.",
      formatISK(offer.price),
      originalSourceText(offer)
    )
  }

  /// Replacement value of the own BPC runs (owner decision 29.11.2026).
  private func ownedCopyValueText(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> String? {
    guard !acquisition.isReaction, acquisition.ownedRuns > 0,
      (acquisition.owned?.originalCount ?? 0) == 0
    else { return nil }
    var parts: [String] = []
    if acquisition.ownedCopyRunsWithoutValue < acquisition.ownedRuns {
      let bases = [
        acquisition.ownedCopyValueBases.contains(.contract)
          ? AppLocalization.text("cheapest BPC contract per run with at least the same ME/TE")
          : nil,
        acquisition.ownedCopyValueBases.contains(.loyaltyStore)
          ? AppLocalization.text("Loyalty Store value per run") : nil,
        acquisition.ownedCopyValueBases.contains(.invention)
          ? AppLocalization.text("expected invention cost per run") : nil,
      ].compactMap { $0 }
      parts.append(
        AppLocalization.format(
          "Their replacement value %@ is included (%@).",
          formatISK(acquisition.ownedCopyValue),
          bases.joined(separator: ", ")
        )
      )
    }
    if acquisition.ownedCopyRunsWithoutValue > 0 {
      parts.append(
        AppLocalization.format(
          "%lld own BPC runs have no replacement value: no BPC contract with at least the same ME/TE, no Loyalty Store offer and no invention estimate. They are calculated without a Blueprint share, so cost is too low.",
          Int64(acquisition.ownedCopyRunsWithoutValue)
        )
      )
    }
    return parts.joined(separator: " ")
  }

  /// Own Blueprints at the production location (owner decision 29.11.2026).
  private func blueprintOwnershipText(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> String? {
    guard let owned = acquisition.owned else {
      return AppLocalization.text(
        "Own Blueprints unknown: no Blueprint snapshot is synchronized, so the Blueprint is acquired."
      )
    }
    var parts: [String] = []
    if acquisition.isReaction {
      if owned.originalCount > 0 {
        parts.append(
          AppLocalization.text(
            "Own reaction formula at a reaction location: no formula cost."
          )
        )
      }
    } else if owned.originalCount > 0 {
      parts.append(
        AppLocalization.text("Own BPO at the production location: no Blueprint cost.")
      )
    } else if acquisition.ownedRuns > 0, acquisition.requiredRuns == 0 {
      parts.append(
        AppLocalization.format(
          "Own BPCs at the production location cover all %lld runs.",
          Int64(acquisition.totalRuns)
        )
      )
    } else if acquisition.ownedRuns > 0 {
      parts.append(
        AppLocalization.format(
          "Own BPCs at the production location cover %lld of %lld runs; the remaining %lld runs are acquired.",
          Int64(acquisition.ownedRuns),
          Int64(acquisition.totalRuns),
          Int64(acquisition.requiredRuns)
        )
      )
    }
    if let value = ownedCopyValueText(acquisition) {
      parts.append(value)
    }
    if owned.elsewhereCount > 0, acquisition.requiredRuns > 0 {
      parts.append(
        AppLocalization.text(
          "An own BPO or BPC of this Blueprint lies at another location and is not counted."
        )
      )
    }
    return parts.isEmpty ? nil : parts.joined(separator: " ")
  }

  /// ME/TE the row's runs use and where they come from (owner decision
  /// 29.11.2026); an entered ME/TE replaces them for every run.
  private func efficiencyPartsText(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> String? {
    guard !acquisition.efficiencyParts.isEmpty else { return nil }
    let parts = acquisition.efficiencyParts.map { part in
      let source: String =
        switch part.source {
        case .ownOriginal: AppLocalization.text("own BPO")
        case .ownCopy: AppLocalization.text("own BPC")
        case .contract: AppLocalization.text("BPC contract")
        case .purchasedOriginal: AppLocalization.text("bought BPO")
        case .preset: AppLocalization.text("Planner preset")
        }
      return AppLocalization.format(
        "ME %lld / TE %lld for %lld runs (%@)",
        Int64(part.efficiency.materialEfficiency),
        Int64(part.efficiency.timeEfficiency),
        Int64(part.runs),
        source
      )
    }
    return AppLocalization.format(
      "ME/TE without entered values: %@.",
      parts.joined(separator: " · ")
    )
  }

  /// Names the Blueprint sources that are not loaded; `nil` when all are.
  private var blueprintSourceNotLoadedText: String? {
    let index = blueprintSourceIndex
    let names = [
      index.marketBlueprintTypeIDs == nil
        ? AppLocalization.text("Main Hub scan") : nil,
      index.ownedBlueprintTypeIDs == nil
        ? AppLocalization.text("Blueprint sync") : nil,
      index.contractBlueprintTypeIDs == nil
        ? AppLocalization.text("contract index") : nil,
    ].compactMap { $0 }
    guard !names.isEmpty else { return nil }
    return AppLocalization.format(
      "Not loaded: %@. Affected rows appear only under All blueprints.",
      names.joined(separator: ", ")
    )
  }

  private func blueprintAvailabilityText(
    _ availability: ManufacturingOpportunityBlueprintAvailability
  ) -> String {
    switch availability {
    case .available(let sources):
      let names = [
        sources.contains(.market) ? AppLocalization.text("Main Hub market (BPO)") : nil,
        sources.contains(.ownAssets) ? AppLocalization.text("own Blueprints") : nil,
        sources.contains(.contracts) ? AppLocalization.text("public contracts") : nil,
      ].compactMap { $0 }
      return AppLocalization.format(
        "Blueprint available: %@.",
        names.joined(separator: ", ")
      )
    case .missing:
      return AppLocalization.text(
        "Blueprint missing: no BPO at the Main Hub market, no own BPO or BPC and no BPC or BPO contract in the selected contract regions."
      )
    case .unknown:
      return AppLocalization.text(
        "Blueprint availability unknown: not every source is loaded."
      )
    }
  }

  /// Own Blueprints and the acquisition routes side by side, with LP and
  /// wallet coverage of the character who holds the most LP at the offering
  /// corporation and the BPO or formula purchase.
  private func blueprintAcquisitionDetails(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("Blueprint acquisition")
        .appFont(.caption.bold())
        .foregroundStyle(DesignTokens.textSecondary)
      Text(verbatim: blueprintAcquisitionStateText(acquisition))
        .appFont(.caption)
        .foregroundStyle(
          acquisition.signal == .missing
            ? DesignTokens.negative : DesignTokens.textPrimary
        )
      if let ownership = blueprintOwnershipText(acquisition) {
        Text(verbatim: ownership)
          .appFont(.caption)
          .foregroundStyle(
            acquisition.owned == nil ? DesignTokens.caution : DesignTokens.textSecondary
          )
      }
      if let efficiency = efficiencyPartsText(acquisition) {
        Text(verbatim: efficiency)
          .appFont(.caption.monospacedDigit())
          .foregroundStyle(DesignTokens.textSecondary)
      }
      if acquisition.requiredRuns > 0 {
        blueprintAcquisitionRoutes(acquisition)
      }
    }
    .padding(.vertical, 4)
  }

  /// Invention, contract, Loyalty Store and BPO routes for the runs to
  /// acquire; a reaction formula has only its purchase.
  @ViewBuilder
  private func blueprintAcquisitionRoutes(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> some View {
    if acquisition.isReaction {
      Text(verbatim: originalOfferText(acquisition))
        .appFont(.caption.monospacedDigit())
    } else {
      blueprintCopyRoutes(acquisition)
      Text(verbatim: originalOfferText(acquisition))
        .appFont(.caption.monospacedDigit())
    }
  }

  private func originalOfferText(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> String {
    guard let offer = acquisition.originalOffer else {
      return AppLocalization.text(
        acquisition.isReaction
          ? "Formula purchase: none at the Main-Hub market or in the selected contract regions."
          : "BPO purchase: none at the Main-Hub market or in the selected contract regions."
      )
    }
    return acquisition.isReaction
      ? AppLocalization.format(
        "Formula purchase: %@ (%@), full price.",
        formatISK(offer.price),
        originalSourceText(offer)
      )
      : AppLocalization.format(
        "BPO purchase: %@ (%@, ME %lld / TE %lld), full price.",
        formatISK(offer.price),
        originalSourceText(offer),
        Int64(offer.efficiency.materialEfficiency),
        Int64(offer.efficiency.timeEfficiency)
      )
  }

  @ViewBuilder
  private func blueprintCopyRoutes(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> some View {
    if acquisition.requiresInvention {
      Text(verbatim: inventionDetailText(acquisition))
        .appFont(.caption.monospacedDigit())
        .foregroundStyle(
          acquisition.inventionCost == nil
            ? DesignTokens.caution : DesignTokens.textPrimary
        )
    }
    Text(
      verbatim: acquisition.contractCost == nil
        ? AppLocalization.text(
          "Contract: no attributable BPC contract covers the runs in the selected contract regions."
        )
        : AppLocalization.format(
          "Contract: %@ for %lld of %lld bought runs from %lld contract(s), purchase price %@.",
          formatISK(acquisition.contractCost),
          Int64(acquisition.requiredRuns),
          Int64(acquisition.coveredRuns),
          Int64(acquisition.contractCount),
          formatISK(acquisition.purchasePrice)
        )
          + (acquisition.isProvisional ? " ≈" : "")
    )
    .appFont(.caption.monospacedDigit())
    if let route = acquisition.loyaltyStore {
      Text(
        verbatim: AppLocalization.format(
          "Loyalty Store %@: %lld × purchase (%lld runs each), %@ LP, store cost %@, required items %@, LP value %@ per LP, total %@ for the used runs.",
          route.corporationName
            ?? AppLocalization.text("Unresolved corporation"),
          Int64(route.purchases),
          Int64(route.runsPerPurchase),
          formatInteger(route.totalLP),
          formatISK(route.totalISK),
          formatISK(route.requiredItemsValue),
          formatISK(route.iskPerLP),
          formatISK(route.allocatedCost)
        )
      )
      .appFont(.caption.monospacedDigit())
      Label {
        Text(verbatim: loyaltyPointCoverageText(route))
      } icon: {
        Image(
          systemName: route.hasEnoughLP == true
            ? "checkmark.circle.fill" : "exclamationmark.triangle"
        )
      }
      .appFont(.caption)
      .foregroundStyle(
        route.hasEnoughLP == true ? DesignTokens.positive : DesignTokens.caution
      )
      Label {
        Text(verbatim: walletCoverageText(route))
      } icon: {
        Image(
          systemName: route.hasEnoughISK == true
            ? "checkmark.circle.fill" : "exclamationmark.triangle"
        )
      }
      .appFont(.caption)
      .foregroundStyle(
        route.hasEnoughISK == true ? DesignTokens.positive : DesignTokens.caution
      )
    } else if acquisition.requiresBlueprintCopy {
      if runtime.loyaltyStoreCatalog?.hasOfferDetails != true {
        Text(
          runtime.isRefreshingLoyaltyStoreCatalog
            ? "The Loyalty Store catalog is being loaded."
            : "No Loyalty Store catalog with offer details is available yet."
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      } else {
        Text("No Loyalty Store offers this Blueprint.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  private func inventionDetailText(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> String {
    guard let estimate = acquisition.invention else {
      return AppLocalization.text(
        runtime.isEstimatingOpportunityInvention
          ? "Invention: the estimate is being calculated."
          : "Invention: no estimate is available yet."
      )
    }
    guard let perRun = estimate.costPerRun else {
      return AppLocalization.text(
        "Invention: unavailable. A reference price, a datacore at the Main Hub, the copy or invention facility, or reverse engineering (Tech III) is missing."
      )
    }
    return AppLocalization.format(
      "Invention: %@ per attempt, success chance %@, %lld runs per success → %@ per run, %@ for %lld runs.",
      formatISK(estimate.attemptCost),
      formatPercent(estimate.successProbability),
      Int64(estimate.outputRuns ?? 0),
      formatISK(perRun),
      formatISK(acquisition.inventionCost),
      Int64(acquisition.requiredRuns)
    )
  }

  private func blueprintAcquisitionStateText(
    _ acquisition: ManufacturingOpportunityBlueprintAcquisition
  ) -> String {
    switch acquisition.state {
    case .notRequired: ""
    case .owned:
      AppLocalization.text(
        acquisition.isReaction || (acquisition.owned?.originalCount ?? 0) > 0
          ? "Own Blueprint at the production location: no Blueprint cost."
          : "Own BPCs at the production location: counted at their replacement value."
      )
    case .originalPurchase:
      AppLocalization.text(
        acquisition.isReaction
          ? "Reaction formula bought at its full price."
          : "Priced with the cheaper available route: buying the BPO at its full price."
      )
    case .costMissing:
      AppLocalization.text(
        acquisition.isReaction
          ? "Formula cost missing: calculated without a formula share."
          : "Blueprint cost missing: calculated without a Blueprint share."
      )
    case .contract:
      AppLocalization.text("Priced with the cheaper available route: contract.")
    case .loyaltyStore:
      AppLocalization.text(
        "Priced with the cheaper available route: Loyalty Store with own LP."
      )
    case .invention:
      AppLocalization.text(
        "Priced with the cheaper available route: invention."
      )
    case .unavailable:
      AppLocalization.text(
        "No usable route: cost and profit remain unavailable."
      )
    }
  }

  private func loyaltyPointCoverageText(
    _ route: ManufacturingOpportunityLoyaltyStoreRoute
  ) -> String {
    guard let available = route.availableLP else {
      return AppLocalization.text(
        "Character LP unknown: synchronize the characters and grant the Loyalty Points scope."
      )
    }
    guard let name = route.bestCharacterName else {
      return AppLocalization.format(
        "No character has LP at this corporation; %@ LP are needed.",
        formatInteger(route.totalLP)
      )
    }
    return AppLocalization.format(
      "%@ has %@ of %@ needed LP.",
      name,
      formatInteger(available),
      formatInteger(route.totalLP)
    )
  }

  private func walletCoverageText(
    _ route: ManufacturingOpportunityLoyaltyStoreRoute
  ) -> String {
    guard let name = route.bestCharacterName, let wallet = route.availableISK
    else {
      return AppLocalization.format(
        "Wallet unknown; %@ are needed for the store cost and the required items.",
        formatISK(route.cashRequirement)
      )
    }
    return AppLocalization.format(
      "%@ has %@ of %@ needed for the store cost and the required items.",
      name,
      formatISK(wallet),
      formatISK(route.cashRequirement)
    )
  }

  @ViewBuilder
  private func textCell(
    _ value: String,
    width: CGFloat,
    alignment: Alignment = .trailing,
    color: Color = DesignTokens.textPrimary,
    explanationTitle: LocalizedStringKey? = nil,
    help: String? = nil
  ) -> some View {
    let text = Text(verbatim: value)
      .appFont(.caption.monospacedDigit())
      .lineLimit(1)
      .foregroundStyle(color)
    if let explanationTitle, let help {
      ExplainedTableCell(
        title: explanationTitle,
        explanation: help,
        width: width,
        alignment: alignment
      ) {
        text
      }
    } else {
      text
        .frame(width: width, alignment: alignment)
        .contentShape(Rectangle())
        .help(help ?? value)
    }
  }

  /// The row's number field. It is text until clicked and only then a real
  /// text field, because three text fields per row made rows expensive to
  /// create while scrolling (GESCHWINDIGKEIT T19). Tab and Shift-Tab move
  /// to the neighbouring field of the visible table. The measurement switch
  /// `rowfields` shows plain text without the click.
  @ViewBuilder
  private func measuredField(
    _ title: LocalizedStringKey,
    text: Binding<String>,
    id: HubTableFieldID,
    fieldOrder: [ManufacturingOpportunityCandidate]
  ) -> some View {
    if PerformanceDebugSwitch.rowfields.isDisabled {
      Text(verbatim: text.wrappedValue)
        .appFont(.caption.monospacedDigit())
        .frame(maxWidth: .infinity, alignment: .trailing)
    } else {
      ClickToEditNumberField(
        title: title,
        text: text,
        isEditing: editingField == id,
        beginEditing: { editingField = id },
        endEditing: { if editingField == id { editingField = nil } },
        moveFocus: { forward in
          editingField = HubTableFieldNavigation.neighbor(
            of: id,
            forward: forward,
            rows: fieldOrder.map {
              HubTableFieldNavigation.Row(
                typeID: $0.row.productTypeID,
                supportsEfficiency: $0.row.supportsBlueprintEfficiency
              )
            }
          )
        }
      )
    }
  }

  private func requestedRunsCell(
    _ row: ManufacturingOpportunityRow,
    fieldOrder: [ManufacturingOpportunityCandidate]
  ) -> some View {
    let text =
      requestedRunTextsByTypeID[row.productTypeID]
      ?? String(requestedRunsByTypeID[row.productTypeID] ?? row.runs)
    let isValid = requestedRuns(from: text) != nil
    let hasOverride = requestedRunsByTypeID[row.productTypeID] != nil
    return HStack(spacing: 3) {
      measuredField(
        "Runs",
        text: requestedRunsBinding(for: row),
        id: HubTableFieldID(typeID: row.productTypeID, column: .runs),
        fieldOrder: fieldOrder
      )
      .frame(width: hasOverride ? 50 : 68)
      .overlay {
        if !isValid {
          RoundedRectangle(cornerRadius: 4).stroke(DesignTokens.negative)
        }
      }
      .onSubmit { normalizeRequestedRuns(for: row) }
      .accessibilityLabel(
        AppLocalization.format("Runs for %@", row.productName)
      )
      .accessibilityHint(
        "Changing this value recalculates only this item from the saved Main Hub scenario."
      )
      if hasOverride {
        Image(systemName: "info.circle")
          .appFont(.caption2)
          .foregroundStyle(DesignTokens.caution)
          .help(
            "This item-only estimate reuses the captured weighted Main Hub unit prices. Use Update for fresh market depth."
          )
          .accessibilityLabel("Item-only estimate")
          .accessibilityHint(
            "Uses captured weighted Main Hub unit prices; Update fetches fresh market depth."
          )
      }
    }
    .frame(width: 68, alignment: .trailing)
  }

  @ViewBuilder
  private func requestedEfficiencyCell(
    _ row: ManufacturingOpportunityRow,
    kind: OpportunityEfficiencyKind,
    fieldOrder: [ManufacturingOpportunityCandidate]
  ) -> some View {
    if !row.supportsBlueprintEfficiency {
      textCell("—", width: 58)
        .help("Reactions use formula runs. ME and TE do not apply.")
        .accessibilityLabel(
          kind == .material
            ? "Material efficiency does not apply"
            : "Time efficiency does not apply"
        )
    } else {
      let text = requestedEfficiencyText(for: row, kind: kind)
      let isValid =
        requestedEfficiency(from: text, kind: kind, row: row) != nil
      measuredField(
        kind == .material ? "ME" : "TE",
        text: requestedEfficiencyBinding(for: row, kind: kind),
        id: HubTableFieldID(
          typeID: row.productTypeID,
          column: kind == .material ? .material : .time
        ),
        fieldOrder: fieldOrder
      )
      .frame(width: 58)
      .overlay {
        if !isValid {
          RoundedRectangle(cornerRadius: 4).stroke(DesignTokens.negative)
        }
      }
      .onSubmit { normalizeRequestedEfficiency(for: row, kind: kind) }
      .help(
        kind == .material
          ? "Material efficiency for this candidate. Tech I modules start at ME 10, Loyalty Store BPC products at ME 0 and Tech II candidates at ME 3. The Planner verifies the concrete Blueprint value."
          : "Time efficiency for this candidate. Tech I modules start at TE 20, Loyalty Store BPC products at TE 0 and Tech II candidates at TE 2. The Planner verifies the concrete Blueprint value."
      )
      .accessibilityLabel(
        AppLocalization.format(
          "%@ for %@",
          kind == .material ? "ME" : "TE",
          row.productName
        )
      )
    }
  }

  private func dailyDemandCell(
    _ row: ManufacturingOpportunityRow
  ) -> some View {
    let previousAndAverage: String?
    if let previous = row.previousDayDemand,
      let average = row.averageDailyDemand
    {
      previousAndAverage = AppLocalization.format(
        "Previous day %@ · average %@ (%@ days)",
        formatInteger(previous),
        formatInteger(average),
        formatInteger(row.recordedDemandDayCount ?? 0)
      )
    } else if let previous = row.previousDayDemand {
      previousAndAverage = AppLocalization.format(
        "Previous day %@",
        formatInteger(previous)
      )
    } else if let average = row.averageDailyDemand {
      previousAndAverage = AppLocalization.format(
        "Average %@ (%@ days)",
        formatInteger(average),
        formatInteger(row.recordedDemandDayCount ?? 0)
      )
    } else {
      previousAndAverage = nil
    }
    let changeText = row.demandChangeFromPreviousDayPercent.map { change in
      let number = abs(change).formatted(
        .number
          .locale(AppLocalization.currentLanguage.locale)
          .grouping(.automatic)
          .precision(.fractionLength(1))
      )
      let signed = change > 0 ? "+\(number)%" : change < 0 ? "−\(number)%" : "0%"
      return AppLocalization.format("≈ %@ vs previous day", signed)
    }
    let help = [
      row.observedDailyDemand.map {
        AppLocalization.format("Current daily demand: %@", formatInteger($0))
      },
      previousAndAverage,
      changeText,
    ].compactMap { $0 }.joined(separator: "\n")

    return ExplainedTableCell(
      title: "Daily demand",
      explanation: help,
      width: 155,
      alignment: .trailing
    ) {
      dailyDemandLines(row, previousAndAverage: previousAndAverage, changeText: changeText)
    }
  }

  private func dailyDemandLines(
    _ row: ManufacturingOpportunityRow,
    previousAndAverage: String?,
    changeText: String?
  ) -> some View {
    VStack(alignment: .trailing, spacing: 1) {
      Text(verbatim: row.observedDailyDemand.map(formatInteger) ?? "—")
        .appFont(.caption.monospacedDigit())
      if let previousAndAverage {
        Text(verbatim: previousAndAverage)
          .appFont(.caption2.monospacedDigit())
          .foregroundStyle(DesignTokens.textSecondary)
          .lineLimit(1)
      }
      if let changeText {
        Text(verbatim: changeText)
          .appFont(.caption2.monospacedDigit())
          .foregroundStyle(
            (row.demandChangeFromPreviousDayPercent ?? 0) >= 0
              ? DesignTokens.positive : DesignTokens.negative
          )
          .lineLimit(1)
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func productionTreePane(
    _ opportunity: ManufacturingOpportunityRow
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: DesignTokens.spacingSM) {
        Label("Production tree", systemImage: "point.3.connected.trianglepath.dotted")
          .appFont(.caption.bold())
        Text(
          AppLocalization.format(
            "%@ runs · produces %@ units",
            formatInteger(opportunity.runs),
            formatInteger(opportunity.producedQuantity)
          )
        )
        .appFont(.caption.monospacedDigit())
        .foregroundStyle(DesignTokens.textSecondary)
        Spacer()
        if let plan = productionTree?.selectedPlan {
          treeSummaryMetric(
            "Production cost",
            formatISK(plan.costBreakdown?.totalProductionCost)
          )
          treeSummaryMetric(
            "Listed profit",
            formatSignedISK(plan.listedSale.profit)
          )
          treeSummaryMetric(
            "Logistics",
            formatISK(plan.costBreakdown?.effectiveLogisticsCost)
          )
        }
      }
      .padding(DesignTokens.spacingSM)
      .background(DesignTokens.elevated)

      HStack(spacing: 0) {
        treeHeaderCell("Step / item", width: 420, alignment: .leading)
        treeHeaderCell("Recommendation", width: 180, alignment: .leading)
        treeHeaderCell("Source", width: 120, alignment: .leading)
        treeHeaderCell("Required", width: 90)
        treeHeaderCell("Produced", width: 90)
        treeHeaderCell("Runs", width: 65)
        treeHeaderCell("Production stock", width: 175, alignment: .leading)
        treeHeaderCell("Blueprint / formula", width: 360, alignment: .leading)
      }
      .background(DesignTokens.panel)

      if isLoadingProductionTree {
        HStack(spacing: DesignTokens.spacingSM) {
          ProgressView().controlSize(.small)
          Text(
            "Calculating the complete recipe, Main Hub recommendation, exact-location stock and blueprint availability…"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        }
        .padding(DesignTokens.spacingMD)
      } else if let productionTreeError {
        Label(
          productionTreeError.localizedUI,
          systemImage: "exclamationmark.triangle.fill"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.negative)
        .padding(DesignTokens.spacingMD)
      } else if let tree = productionTree {
        let nodes = tree.nodesByID
        VStack(alignment: .leading, spacing: 0) {
          ForEach(tree.rootIDs, id: \.self) { rootID in
            if let root = nodes[rootID] {
              productionTreeNode(
                root,
                depth: 0,
                isRoot: true,
                nodes: nodes,
                opportunity: opportunity
              )
            }
          }
        }
        if tree.selectedPlan.costBreakdown?.logistics == nil {
          Label(
            "Round-trip logistics could not be priced completely. Missing rates, volume, collateral or market depth remain unavailable rather than zero.",
            systemImage: "shippingbox.and.arrow.backward"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
          .padding(DesignTokens.spacingSM)
        }
        Label(
          "Blueprint source selections are recorded as concrete jobs in this open tree. Copying, research and invention remain disabled until their complete Science jobs are available.",
          systemImage: "doc.on.doc"
        )
        .appFont(.caption)
        if let supplyPlans = tree.selectedPlan.blueprintSupplyPlans,
          !supplyPlans.isEmpty
        {
          VStack(alignment: .leading, spacing: 4) {
            ForEach(supplyPlans) { supply in
              HStack(spacing: DesignTokens.spacingSM) {
                EVEItemText(
                  value: supply.productName,
                  typeID: supply.productTypeID,
                  font: .caption
                )
                Text(
                  AppLocalization.format(
                    "%@ concrete Blueprint job(s) · %@ required runs",
                    supply.manufacturingJobs.count.formatted(),
                    supply.requiredRuns.formatted()
                  )
                )
                .appFont(.caption.monospacedDigit())
              }
              ForEach(supply.manufacturingJobs) { job in
                HStack(spacing: DesignTokens.spacingSM) {
                  Text(
                    AppLocalization.format(
                      "%@ runs · ME %@ · TE %@ · %@ remaining",
                      job.runs.formatted(),
                      job.allocation.materialEfficiency.formatted(),
                      job.allocation.timeEfficiency.formatted(),
                      job.allocation.remainingRuns?.formatted() ?? "unlimited"
                    )
                  )
                  .appFont(.caption.monospacedDigit())
                  if let owner = job.allocation.ownerName {
                    EVEEntityText(value: owner, font: .caption)
                  }
                  if let location = job.allocation.locationName {
                    EVEEntityText(value: location, font: .caption)
                  }
                }
                .padding(.leading, DesignTokens.spacingMD)
              }
            }
          }
          .padding(DesignTokens.spacingSM)
          .foregroundStyle(DesignTokens.textSecondary)
        }
      }
    }
    .frame(minWidth: 1_600, alignment: .leading)
    .background(DesignTokens.canvas)
    .overlay(alignment: .top) {
      Rectangle().fill(DesignTokens.accent).frame(height: 2)
    }
  }

  private func productionTreeNode(
    _ node: ManufacturingProductionTreeNode,
    depth: Int,
    isRoot: Bool,
    nodes: [UUID: ManufacturingProductionTreeNode],
    opportunity: ManufacturingOpportunityRow
  ) -> AnyView {
    let isExpanded = expandedProductionNodeIDs.contains(node.id)
    return AnyView(
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 0) {
          HStack(spacing: 5) {
            if !node.children.isEmpty {
              Button {
                toggleProductionNode(node.id)
              } label: {
                Image(systemName: "chevron.right")
                  .appFont(.caption2)
                  .rotationEffect(.degrees(isExpanded ? 90 : 0))
                  .frame(width: 16, height: 18)
              }
              .buttonStyle(.plain)
            } else {
              Color.clear.frame(width: 16, height: 18)
            }
            Image(systemName: productionTreeIcon(node))
              .foregroundStyle(productionTreeActionColor(node.action))
              .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
              EVEItemText(
                value: node.name,
                typeID: node.typeID,
                lineLimit: 1,
                iconSize: 20
              )
              Text(verbatim: productionTreeSubtitle(node))
                .appFont(.caption2)
                .foregroundStyle(DesignTokens.textSecondary)
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(.leading, CGFloat(depth) * 18 + 6)
          .frame(width: 420, alignment: .leading)

          recommendationView(node)
            .frame(width: 180, alignment: .leading)

          if node.canBuild && !isRoot {
            Picker(
              "Source",
              selection: treeSupplyBinding(
                for: node,
                opportunity: opportunity
              )
            ) {
              Text("Build").tag(MaterialSupplyMode.produce)
              Text("Buy").tag(MaterialSupplyMode.buy)
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .frame(width: 120, alignment: .leading)
          } else {
            Text(isRoot ? "Build" : productionTreeActionTitle(node.action))
              .appFont(.caption)
              .frame(width: 120, alignment: .leading)
          }

          treeNumberCell(node.requestedQuantity, width: 90)
          treeNumberCell(node.producedQuantity, width: 90)
          treeNumberCell(Int64(node.runs ?? 0), width: 65, dashForZero: true)

          if isRoot {
            Text("—")
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
              .frame(width: 175, alignment: .leading)
          } else {
            stockCoverageView(node)
              .frame(width: 175, alignment: .leading)
          }

          if let blueprint = node.blueprint {
            blueprintSourceView(
              blueprint,
              node: node,
              opportunity: opportunity
            )
            .frame(width: 360, alignment: .leading)
          } else {
            Text("—")
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
              .frame(width: 360, alignment: .leading)
          }
        }
        .padding(.vertical, 5)
        .background(depth.isMultiple(of: 2) ? Color.clear : DesignTokens.elevated.opacity(0.35))
        .overlay(alignment: .bottom) { Divider() }

        if isExpanded {
          ForEach(node.children, id: \.self) { childID in
            if let child = nodes[childID] {
              productionTreeNode(
                child,
                depth: depth + 1,
                isRoot: false,
                nodes: nodes,
                opportunity: opportunity
              )
            }
          }
        }
      }
    )
  }

  private func recommendationView(
    _ node: ManufacturingProductionTreeNode
  ) -> some View {
    let text: String
    let color: Color
    switch node.recommendation {
    case .produce:
      text = "Build".localizedUI + savingsSuffix(node.recommendationSavings)
      color = DesignTokens.positive
    case .buy:
      text = "Buy".localizedUI + savingsSuffix(node.recommendationSavings)
      color = DesignTokens.highlight
    case .unavailable:
      text = "Comparison unavailable".localizedUI
      color = DesignTokens.caution
    case nil:
      text =
        node.canBuild
        ? "Top-level build".localizedUI
        : "Raw material".localizedUI
      color = DesignTokens.textSecondary
    }
    return Text(verbatim: text)
      .appFont(.caption.bold())
      .foregroundStyle(color)
      .lineLimit(1)
      .help(
        "The recommendation compares the complete required quantity at the configured Main Hub, including configured inbound logistics and the production job."
      )
  }

  private func stockCoverageView(
    _ node: ManufacturingProductionTreeNode
  ) -> some View {
    let text: String
    if let usable = node.usableWarehouseQuantity {
      text =
        "\(formatInteger(usable)) / \(formatInteger(node.totalRequiredQuantity))"
    } else {
      text = "Stock unavailable".localizedUI
    }
    return Text(verbatim: text)
      .appFont(.caption.monospacedDigit().bold())
      .foregroundStyle(stockCoverageColor(node.stockCoverage))
      .padding(.horizontal, 6)
      .padding(.vertical, 3)
      .background(stockCoverageColor(node.stockCoverage).opacity(0.14))
      .clipShape(RoundedRectangle(cornerRadius: 4))
      .help(stockCoverageHelp(node))
  }

  private func blueprintSourceView(
    _ blueprint: ProductionTreeBlueprintAssessment,
    node: ManufacturingProductionTreeNode,
    opportunity: ManufacturingOpportunityRow
  ) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      EVEItemText(
        value: blueprint.blueprintName,
        typeID: blueprint.blueprintTypeID,
        font: .caption2,
        lineLimit: 1,
        iconSize: 14
      )
      HStack(spacing: 4) {
        Picker(
          "Blueprint source",
          selection: treeBlueprintBinding(
            blueprint,
            opportunity: opportunity
          )
        ) {
          ForEach(
            blueprint.availableActions.sorted { $0.rawValue < $1.rawValue },
            id: \.self
          ) { action in
            Text(blueprintActionTitle(action, assessment: blueprint)).tag(action)
          }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .frame(maxWidth: 225, alignment: .leading)
        Text(
          verbatim: blueprintRecommendationLabel(
            blueprint.recommendation,
            assessment: blueprint
          )
        )
        .appFont(.caption2.bold())
        .foregroundStyle(blueprintActionColor(blueprint.recommendation))
        .lineLimit(1)
      }
      let action =
        treeBlueprintActions[blueprint.blueprintTypeID]
        ?? blueprint.recommendation
      let concreteSources = treeConcreteBlueprintSources(
        blueprint,
        action: action
      )
      if !concreteSources.isEmpty {
        Picker(
          "Concrete Blueprint",
          selection: treeConcreteBlueprintSourceBinding(
            blueprint,
            opportunity: opportunity,
            choices: concreteSources
          )
        ) {
          Text("Automatic concrete allocation").tag(
            Optional<String>.none
          )
          ForEach(concreteSources) { choice in
            Text(verbatim: choice.title).tag(Optional(choice.id))
          }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .frame(maxWidth: 225, alignment: .leading)
      }
      if action == .useOwnedBPC || action == .useOwnedBPCWithContracts
        || action == .useOwnedBPO
      {
        ForEach(blueprint.productionLocationNames, id: \.self) { name in
          EVEEntityText(value: name, font: .caption2, lineLimit: 1)
        }
        let owners =
          action != .useOwnedBPO
          ? blueprint.exactLocationBPCOwnerNames
          : blueprint.exactLocationBPOOwnerNames
        ForEach(owners, id: \.self) { owner in
          EVEEntityText(value: owner, font: .caption2, lineLimit: 1)
        }
        let sourceStates =
          action != .useOwnedBPO
          ? blueprint.exactLocationBPCSourceStates
          : blueprint.exactLocationBPOSourceStates
        if sourceStates.contains(where: { $0 != .fresh }) {
          Label(
            "Owned Blueprint evidence is retained but not fully fresh.",
            systemImage: "clock.badge.exclamationmark"
          )
          .appFont(.caption2)
          .foregroundStyle(DesignTokens.caution)
        }
      } else if blueprint.otherLocationBPOCount > 0
        || blueprint.otherLocationBPCCount > 0
      {
        Label(
          "An owned Blueprint exists at another location. Move it to the displayed production location and refresh Blueprints and Assets before selecting it.",
          systemImage: "shippingbox.and.arrow.backward"
        )
        .appFont(.caption2)
        .foregroundStyle(DesignTokens.caution)
      }
      if action == .buyContractBPC,
        let price = blueprint.attributableBPCContractPrice
      {
        Text(
          AppLocalization.format(
            "Included BPC cost: %@ · %@ contracts · %@ runs",
            formatISK(price),
            formatInteger(blueprint.attributableBPCContractSelectionCount),
            blueprint.attributableBPCContractRuns.map(formatInteger) ?? "—"
          )
        )
        .appFont(.caption2.monospacedDigit())
        .foregroundStyle(DesignTokens.positive)
      } else if action.requiresExplicitCost {
        TextField(
          "Allocated ISK",
          text: treeBlueprintCostBinding(
            blueprintTypeID: blueprint.blueprintTypeID
          )
        )
        .textFieldStyle(.roundedBorder)
        .groupedNumberInput(
          treeBlueprintCostBinding(blueprintTypeID: blueprint.blueprintTypeID)
        )
        .frame(width: 150)
        .onSubmit { reloadProductionTree(opportunity) }
      }
    }
    .help(blueprintAssessmentHelp(blueprint, node: node))
  }

  private func treeSummaryMetric(
    _ label: LocalizedStringKey,
    _ value: String
  ) -> some View {
    VStack(alignment: .trailing, spacing: 1) {
      Text(label)
        .appFont(.caption2)
        .foregroundStyle(DesignTokens.textSecondary)
      Text(verbatim: value)
        .appFont(.caption.bold().monospacedDigit())
    }
  }

  private func treeHeaderCell(
    _ title: LocalizedStringKey,
    width: CGFloat,
    alignment: Alignment = .trailing
  ) -> some View {
    Text(title)
      .appFont(.caption2.bold())
      .foregroundStyle(DesignTokens.textSecondary)
      .frame(width: width, alignment: alignment)
      .padding(.vertical, 5)
  }

  private func treeNumberCell(
    _ value: Int64,
    width: CGFloat,
    dashForZero: Bool = false
  ) -> some View {
    Text(verbatim: dashForZero && value == 0 ? "—" : formatInteger(value))
      .appFont(.caption.monospacedDigit())
      .frame(width: width, alignment: .trailing)
  }

  private func workbench(_ snapshot: ManufacturingOpportunitySnapshot?) -> some View {
    let row = snapshot.flatMap { selectedRow(in: $0) }
    let procurement = row.map(procurementProjection(for:))
    let productionScope = runtime.productionBasis.productionWarehouseScope
    let mainHubName =
      snapshot?.mainHub.name
      ?? runtime.productionBasis.mainTradingLocation?.location.name
      ?? "Main Hub"

    return GeometryReader { geometry in
      let layout = ManufacturingOpportunityWorkbenchLayout(
        viewportSize: geometry.size
      )
      HStack(spacing: 0) {
        Group {
          if let row, let procurement {
            warehousePane(
              row,
              procurement: procurement,
              productionScope: productionScope
            )
          } else {
            warehouseOverviewPane(productionScope: productionScope)
          }
        }
        .frame(
          width: layout.columnWidth,
          height: layout.viewportHeight,
          alignment: .topLeading
        )
        if layout.dividerWidth > 0 {
          Divider().frame(width: layout.dividerWidth)
        }
        VStack(alignment: .leading, spacing: 0) {
          Picker("Details", selection: $lowerTab) {
            ForEach(OpportunityLowerTab.allCases) { tab in
              Text(tab.title).tag(tab)
            }
          }
          .pickerStyle(.segmented)
          .labelsHidden()
          .frame(maxWidth: .infinity)
          .padding(DesignTokens.spacingSM)
          .background(DesignTokens.elevated)
          Rectangle().fill(DesignTokens.accent).frame(height: 2)
          if let row, let procurement, let snapshot {
            switch lowerTab {
            case .mainHub:
              mainHubPane(
                row,
                procurement: procurement,
                name: snapshot.mainHub.name
              )
            case .shopping:
              shoppingPane(procurement, mainHubName: snapshot.mainHub.name)
            case .costs:
              costDetailPane(row)
            }
          } else {
            unselectedDetailPane(mainHubName: mainHubName)
          }
        }
        .frame(
          width: layout.columnWidth,
          height: layout.viewportHeight,
          alignment: .topLeading
        )
        .background(DesignTokens.canvas)
      }
      .frame(
        width: layout.viewportWidth,
        height: layout.viewportHeight,
        alignment: .topLeading
      )
    }
  }

  private func warehouseOverviewPane(
    productionScope: ProductionWarehouseScope
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("WAREHOUSE").appFont(.caption.bold()).tracking(1.1)
        Text(verbatim: productionScopeLabel(productionScope))
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        Spacer()
        if isPreparingWarehouse {
          ProgressView().controlSize(.small)
        } else if warehouseHasSnapshot {
          Text(
            verbatim:
              String(
                format: "%@ owners · %@ units".localizedUI,
                formatInteger(preparedWarehouse.inventoryCount),
                formatInteger(preparedWarehouse.totalUnits)
              )
          )
          .appFont(.caption.monospacedDigit())
          .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      .padding(DesignTokens.spacingSM)
      .background(DesignTokens.elevated)
      Rectangle().fill(DesignTokens.accent).frame(height: 2)

      if productionScope.locations.isEmpty {
        AppUnavailableView(
          "Production locations unresolved",
          systemImage: "shippingbox.and.arrow.backward",
          description: Text(
            "Assign production, reaction, invention and copying locations before their stock can be combined here."
          )
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      } else if warehouseHasSnapshot {
        ScrollView(.vertical) {
          LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(productionScope.locations) { location in
              let warehouseLocation = preparedWarehouse.warehouse.locations.first {
                $0.id == location.locationID
              }
              VStack(alignment: .leading, spacing: 3) {
                HStack {
                  VStack(alignment: .leading, spacing: 2) {
                    EVEEntityText(value: location.structureName)
                    EVEEntityText(value: location.solarSystemName)
                  }
                  Spacer()
                  if let warehouseLocation {
                    Text(
                      verbatim:
                        String(
                          format: "%@ types · %@ units".localizedUI,
                          formatInteger(warehouseLocation.distinctTypeCount),
                          formatInteger(warehouseLocation.totalUnits)
                        )
                    )
                    .appFont(.caption.monospacedDigit())
                    .foregroundStyle(DesignTokens.textSecondary)
                  } else {
                    Text("No location data in current snapshot")
                      .appFont(.caption)
                      .foregroundStyle(DesignTokens.caution)
                  }
                }
                Text(
                  verbatim: location.activities.map(\.displayName).sorted()
                    .joined(separator: " · ")
                )
                .appFont(.caption2)
                .foregroundStyle(DesignTokens.textSecondary)
              }
              .padding(DesignTokens.spacingSM)
              .overlay(alignment: .bottom) { Divider() }
            }
          }
        }
        .defaultScrollAnchor(.topLeading)
        HStack {
          if preparedWarehouse.ownerStatuses.contains(where: {
            $0.state != .fresh
          }) {
            Label(
              "Warehouse snapshot is not fully fresh",
              systemImage: "clock.badge.exclamationmark"
            )
            .foregroundStyle(DesignTokens.caution)
          } else {
            Text(
              "Select an item to compare its required materials with this stock."
            )
          }
        }
        .appFont(.caption)
        .padding(DesignTokens.spacingSM)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DesignTokens.elevated)
      } else {
        AppUnavailableView(
          "Warehouse unavailable",
          systemImage: "shippingbox",
          description: Text(
            "Synchronize character assets before stock can reduce the shopping list. Missing inventory is not treated as zero."
          )
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(DesignTokens.canvas)
  }

  private func unselectedDetailPane(mainHubName: String) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text(lowerTab.title)
          .appFont(.caption.bold())
        if lowerTab == .mainHub {
          EVEEntityText(value: mainHubName)
        }
        Spacer()
      }
      .padding(DesignTokens.spacingSM)
      AppUnavailableView(
        "Select an item",
        systemImage: "list.bullet.rectangle",
        description: Text(
          "The Warehouse and this menu stay available; item-specific values appear after you select a candidate above."
        )
      )
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private func warehousePane(
    _ row: ManufacturingOpportunityRow,
    procurement: ManufacturingOpportunityProcurementProjection,
    productionScope: ProductionWarehouseScope
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("WAREHOUSE").appFont(.caption.bold()).tracking(1.1)
        Text(verbatim: productionScopeLabel(productionScope))
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        Spacer()
        if isPreparingWarehouse {
          ProgressView().controlSize(.small)
        } else {
          Text(
            verbatim:
              String(
                format: "%@ owners · %@ units".localizedUI,
                formatInteger(preparedWarehouse.inventoryCount),
                formatInteger(preparedWarehouse.totalUnits)
              )
          )
          .appFont(.caption.monospacedDigit())
          .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      .padding(DesignTokens.spacingSM)
      .background(DesignTokens.elevated)
      Rectangle().fill(DesignTokens.accent).frame(height: 2)
      if warehouseHasSnapshot {
        ScrollView([.horizontal, .vertical]) {
          LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
            Section {
              ForEach(procurement.lines) { line in
                HStack(spacing: 0) {
                  entityLowerCell(
                    line.name,
                    typeID: line.typeID,
                    width: 190
                  )
                  lowerCell(formatInteger(line.requiredQuantity), width: 76)
                  lowerCell(
                    formatInteger(line.factualWarehouseQuantity),
                    width: 76
                  )
                  lowerCell(formatInteger(line.protectedQuantity), width: 70)
                  lowerCell(formatInteger(line.reservedQuantity), width: 70)
                  lowerCell(
                    formatInteger(line.usableWarehouseQuantity),
                    width: 76
                  )
                  lowerCell(
                    formatInteger(line.fromWarehouse),
                    width: 76,
                    color: line.fromWarehouse > 0
                      ? DesignTokens.positive : DesignTokens.textSecondary
                  )
                }
                .padding(.vertical, 5)
                .overlay(alignment: .bottom) { Divider() }
              }
            } header: {
              HStack(spacing: 0) {
                lowerHeader("Material", width: 190, alignment: .leading)
                lowerHeader("Required", width: 76)
                lowerHeader("Factual", width: 76)
                lowerHeader("Target", width: 70)
                lowerHeader("Reserved", width: 70)
                lowerHeader("Usable", width: 76)
                lowerHeader("Use", width: 76)
              }
            }
          }
        }
        HStack {
          if preparedWarehouse.ownerStatuses.contains(where: {
            $0.state != .fresh
          }) {
            Label(
              "Warehouse snapshot is not fully fresh",
              systemImage: "clock.badge.exclamationmark"
            )
            .foregroundStyle(DesignTokens.caution)
          } else {
            Text("Warehouse replacement value")
          }
          Spacer()
          Text(formatISK(procurement.warehouseReplacementValue))
            .monospacedDigit()
        }
        .appFont(.caption.bold())
        .padding(DesignTokens.spacingSM)
        .background(DesignTokens.elevated)
      } else {
        AppUnavailableView(
          "Warehouse unavailable",
          systemImage: "shippingbox",
          description: Text(
            "Synchronize character assets before stock can reduce the shopping list. Missing inventory is not treated as zero."
          )
        )
      }
    }
    .background(DesignTokens.canvas)
  }

  private func mainHubPane(
    _ row: ManufacturingOpportunityRow,
    procurement: ManufacturingOpportunityProcurementProjection,
    name: String
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Label(name, systemImage: "building.columns")
        Spacer()
        Text("Complete required depth")
          .foregroundStyle(DesignTokens.textSecondary)
      }
      .appFont(.caption)
      .padding(DesignTokens.spacingSM)
      ScrollView([.horizontal, .vertical]) {
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 0) {
            lowerHeader("Material", width: 220, alignment: .leading)
            lowerHeader("Required", width: 85)
            lowerHeader("Covered", width: 85)
            lowerHeader("Unit price", width: 115)
            lowerHeader("Full value", width: 125)
          }
          ForEach(Array(zip(row.materials, procurement.lines)), id: \.0.id) {
            material, line in
            HStack(spacing: 0) {
              entityLowerCell(
                material.name,
                typeID: material.typeID,
                width: 220
              )
              lowerCell(formatInteger(material.quantity), width: 85)
              lowerCell(
                "\(formatInteger(line.marketFilledQuantity)) / \(formatInteger(material.quantity))",
                width: 85,
                color: line.hasCompleteMarketCoverage
                  ? DesignTokens.positive : DesignTokens.caution
              )
              lowerCell(formatISK(line.weightedUnitPrice), width: 115)
              lowerCell(formatISK(material.quote.total), width: 125)
            }
            .padding(.vertical, 5)
            .overlay(alignment: .bottom) { Divider() }
          }
        }
      }
    }
  }

  private func shoppingPane(
    _ procurement: ManufacturingOpportunityProcurementProjection,
    mainHubName: String
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Label("Shopping List", systemImage: "cart.fill")
          .appFont(.headline)
        EVEEntityText(value: mainHubName)
        Spacer()
        Button {
          copyShoppingList(procurement)
        } label: {
          Label("Copy Multibuy", systemImage: "doc.on.doc")
        }
        .buttonStyle(.borderedProminent)
        .disabled(!warehouseHasSnapshot || procurement.multibuyText.isEmpty)
      }
      .padding(DesignTokens.spacingSM)
      if warehouseHasSnapshot {
        ScrollView([.horizontal, .vertical]) {
          VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
              lowerHeader("Item", width: 220, alignment: .leading)
              lowerHeader("From stock", width: 90)
              lowerHeader("To buy", width: 85)
              lowerHeader("Unit price", width: 115)
              lowerHeader("Cash needed", width: 125)
            }
            ForEach(procurement.lines.filter { $0.toBuy > 0 }) { line in
              HStack(spacing: 0) {
                entityLowerCell(
                  line.name,
                  typeID: line.typeID,
                  width: 220
                )
                lowerCell(formatInteger(line.fromWarehouse), width: 90)
                lowerCell(formatInteger(line.toBuy), width: 85)
                lowerCell(formatISK(line.weightedUnitPrice), width: 115)
                lowerCell(formatISK(line.purchaseCashRequirement), width: 125)
              }
              .padding(.vertical, 5)
              .overlay(alignment: .bottom) { Divider() }
            }
          }
        }
        HStack {
          if let shoppingCopyStatus {
            Label(shoppingCopyStatus, systemImage: "checkmark.circle.fill")
              .foregroundStyle(DesignTokens.positive)
          }
          Spacer()
          Text(
            AppLocalization.format(
              "%@ units",
              formatInteger(procurement.totalQuantityToBuy)
            )
          )
          .foregroundStyle(DesignTokens.textSecondary)
          Text(formatISK(procurement.purchaseCashRequirement))
            .fontWeight(.semibold)
            .monospacedDigit()
        }
        .appFont(.caption)
        .padding(DesignTokens.spacingSM)
        .background(DesignTokens.elevated)
      } else {
        AppUnavailableView(
          "Shopping list unavailable",
          systemImage: "cart.badge.questionmark",
          description: Text(
            "A factual snapshot at the assigned production locations is required before purchase quantities can be calculated."
          )
        )
      }
    }
  }

  private func costDetailPane(_ row: ManufacturingOpportunityRow) -> some View {
    let procurement = procurementProjection(for: row)
    let logistics = logisticsProjection(for: row)
    let costs = ManufacturingOpportunityScenarioProjector.costs(
      for: row,
      sheet: costSheet,
      logistics: logistics,
      contract: contractContext
    )
    return ScrollView {
      VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
        HStack(alignment: .firstTextBaseline) {
          EVEItemText(value: row.productName, typeID: row.productTypeID)
          Spacer()
          Text(verbatim: "\(row.groupName) · \(row.categoryName)")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
        }
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 135, maximum: 210))],
          alignment: .leading,
          spacing: DesignTokens.spacingSM
        ) {
          detailMetric("Material cost", formatISK(costs.materialCost))
          detailMetric(
            "Material purchase cash",
            formatISK(procurement.purchaseCashRequirement)
          )
          detailMetric("Installation", formatISK(costs.installationCost))
          detailMetric(
            "Blueprint cost",
            costs.blueprintAcquisition.flatMap { acquisition in
              acquisition.isCostMissing
                ? blueprintSignal(acquisition).map {
                  "\(formatISK(costs.blueprintAllocation)) · \($0.text)"
                } : nil
            } ?? formatISK(costs.blueprintAllocation)
          )
          detailMetric("Logistics", formatISK(costs.logisticsCost))
          detailMetric("Total cost", formatISK(costs.totalCost))
          detailMetric("Gross revenue", formatISK(costs.grossRevenue))
          detailMetric("Sales tax", formatISK(costs.salesTax))
          detailMetric("Broker fee", formatISK(costs.brokerFee))
          detailMetric("Profit", formatSignedISK(costs.profit))
          detailMetric(
            "Daily profit potential",
            formatSignedISK(
              ManufacturingOpportunityScenarioProjector.dailyProfitPotential(
                for: row,
                costs: costs
              )
            )
          )
          detailMetric(
            "Estimated sell-through",
            formatDays(
              ManufacturingOpportunityScenarioProjector
                .estimatedSellThroughDays(for: row)
            )
          )
          detailMetric("ROI", formatPercent(costs.returnOnInvestment))
          detailMetric("ISK / h", formatISK(costs.iskPerHour))
          detailMetric("ISK / m³", formatISK(costs.iskPerCubicMeter))
          detailMetric(
            "Contract price",
            contractCellText(formatISK(costs.contract?.unitPrice), costs.contract)
          )
          detailMetric(
            "Contract revenue",
            contractCellText(
              formatISK(costs.contract?.grossRevenue),
              costs.contract
            )
          )
          detailMetric(
            "Contract fee",
            costs.contract?.isBeforeContractFee == true
              ? AppLocalization.text("Before contract fee")
              : formatISK(costs.contract?.contractFee)
          )
          detailMetric(
            "Contract profit",
            contractCellText(
              formatSignedISK(costs.contract?.profit),
              costs.contract
            )
          )
          detailMetric(
            "Contract ROI",
            formatPercent(costs.contract?.returnOnInvestment)
          )
          if hubRole == .coalition {
            detailMetric(
              "Home → Coalition",
              formatISK(costs.onwardTransportCost)
            )
          }
        }
        if let acquisition = costs.blueprintAcquisition, acquisition.isRequired {
          blueprintAcquisitionDetails(acquisition)
        }
        let availability = blueprintSourceIndex.availability(
          blueprintTypeID: row.blueprintTypeID
        )
        Label {
          Text(verbatim: blueprintAvailabilityText(availability))
        } icon: {
          Image(
            systemName: availability == .missing
              ? "exclamationmark.triangle" : "doc.text.magnifyingglass"
          )
        }
        .appFont(.caption)
        .foregroundStyle(
          availability == .missing ? DesignTokens.caution : DesignTokens.textSecondary
        )
        if let facilityName = row.facilityName {
          Label(facilityName, systemImage: "hammer.fill")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
        }
        ForEach(logistics.legs) { leg in
          HStack(spacing: DesignTokens.spacingSM) {
            EVEEntityText(value: leg.origin, font: .caption)
            Image(systemName: "arrow.right")
              .foregroundStyle(DesignTokens.textSecondary)
            EVEEntityText(value: leg.destination, font: .caption)
            Spacer()
            Text(formatISK(leg.roundedCharge))
              .appFont(.caption.monospacedDigit())
          }
        }
        if let referenceError = runtime.opportunityContractReferenceError {
          Label(referenceError.localizedUI, systemImage: "doc.text.magnifyingglass")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.caution)
        } else if let contract = costs.contract {
          if contract.unitPrice == nil {
            Label(
              "No comparable public contract offer was observed for this product. Contract values remain unavailable.",
              systemImage: "doc.text.magnifyingglass"
            )
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
          } else if contract.isProvisional {
            Label(
              "The Public Contracts index is incomplete. The contract price is a provisional estimate from offers observed so far.",
              systemImage: "doc.text.magnifyingglass"
            )
            .appFont(.caption)
            .foregroundStyle(DesignTokens.caution)
          }
          if contract.unitPrice != nil, contract.isBeforeContractFee {
            Label(
              "No confirmed public-contract fee rate exists for this hub. Contract profit and ROI are shown before the contract fee; enter the rate in Market Settings.",
              systemImage: "exclamationmark.triangle"
            )
            .appFont(.caption)
            .foregroundStyle(DesignTokens.caution)
          }
        }
        // The concrete reason behind an unavailable Home → Coalition transport.
        ForEach(
          analysis?.coalitionTransport?.transport(for: row).warnings ?? []
        ) { warning in
          Label(
            AppLocalization.text(warning.message),
            systemImage: "flag"
          )
          .appFont(.caption)
          .foregroundStyle(
            warning.severity == .blocking
              ? DesignTokens.negative : DesignTokens.caution
          )
        }
        ForEach(logistics.warnings) { warning in
          Label(
            presentedWarning(warning),
            systemImage: "exclamationmark.triangle"
          )
          .appFont(.caption)
          .foregroundStyle(
            warning.severity == .blocking
              ? DesignTokens.negative : DesignTokens.caution
          )
        }
        ForEach(row.warnings) { warning in
          Label(
            presentedWarning(warning),
            systemImage: "exclamationmark.triangle"
          )
          .appFont(.caption)
          .foregroundStyle(
            warning.severity == .blocking
              ? DesignTokens.negative : DesignTokens.caution
          )
        }
      }
      .padding(DesignTokens.spacingSM)
    }
  }

  private func lowerHeader(
    _ title: LocalizedStringKey,
    width: CGFloat,
    alignment: Alignment = .trailing
  ) -> some View {
    Text(title)
      .appFont(.caption2.bold())
      .foregroundStyle(DesignTokens.textSecondary)
      .frame(width: width, alignment: alignment)
      .padding(.vertical, 5)
      .background(DesignTokens.elevated)
  }

  private func lowerCell(
    _ value: String,
    width: CGFloat,
    alignment: Alignment = .trailing,
    color: Color = DesignTokens.textPrimary
  ) -> some View {
    Text(verbatim: value)
      .appFont(.caption.monospacedDigit())
      .lineLimit(1)
      .help(value)
      .foregroundStyle(color)
      .frame(width: width, alignment: alignment)
  }

  private func entityLowerCell(
    _ value: String,
    typeID: Int64,
    width: CGFloat
  ) -> some View {
    EVEItemText(
      value: value,
      typeID: typeID,
      lineLimit: 1,
      iconSize: 18
    )
    .help(value)
    .frame(width: width, alignment: .leading)
  }

  /// One filter card. `fillsHeight` lets the lowest card of a column take
  /// the remaining row height, so the cards of a row end on one line.
  private func filterColumn<Content: View>(
    _ section: OpportunityFilterGuide.Section,
    fillsHeight: Bool = false,
    @ViewBuilder content: () -> Content
  ) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(AppLocalization.text(section.title))
        .appFont(.caption.bold())
        .foregroundStyle(DesignTokens.accent)
      content()
    }
    .help(AppLocalization.text(section.summary))
    .frame(
      maxWidth: .infinity,
      maxHeight: fillsHeight ? .infinity : nil,
      alignment: .topLeading
    )
    .padding(DesignTokens.spacingSM)
    .background(DesignTokens.elevated)
    .overlay {
      RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
        .stroke(DesignTokens.border)
    }
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
  }

  private func compactToggle(
    _ title: LocalizedStringKey,
    isOn: Binding<Bool>
  ) -> some View {
    Toggle(title, isOn: isOn)
      .toggleStyle(.checkbox)
      .controlSize(.small)
      .appFont(.caption)
  }

  private func familyToggle(
    _ family: ManufacturingOpportunityProductFamily
  ) -> some View {
    compactToggle(family.title, isOn: familyBinding(family))
  }

  private func familyBinding(
    _ family: ManufacturingOpportunityProductFamily
  ) -> Binding<Bool> {
    Binding(
      get: { selectedProductFamilies.contains(family) },
      set: { isSelected in
        var values = selectedProductFamilies
        if isSelected { values.insert(family) } else { values.remove(family) }
        persistProductFamilies(values)
      }
    )
  }

  private func productionClassToggle(
    _ productionClass: ManufacturingOpportunityProductionClass
  ) -> some View {
    compactToggle(
      productionClass.title,
      isOn: productionClassBinding(productionClass)
    )
  }

  private func productionClassBinding(
    _ productionClass: ManufacturingOpportunityProductionClass
  ) -> Binding<Bool> {
    Binding(
      get: { selectedProductionClasses.contains(productionClass) },
      set: { isSelected in
        var values = selectedProductionClasses
        if isSelected {
          values.insert(productionClass)
        } else {
          values.remove(productionClass)
        }
        persistProductionClasses(values)
      }
    )
  }

  private func logisticsProjection(
    for row: ManufacturingOpportunityRow
  ) -> ManufacturingOpportunityLogisticsProjection {
    let snapshot = analysis
    return ManufacturingOpportunityScenarioProjector.logistics(
      for: row,
      procurement: procurementProjection(for: row),
      configuration: snapshot?.logisticsConfiguration,
      mainHub: snapshot?.mainHub
        ?? runtime.productionBasis.mainTradingLocation?.location
        ?? .jita,
      warehouseIsAvailable: warehouseHasSnapshot,
      route: snapshot?.saleRoute(for: row) ?? .mainHubRoundTrip,
      purchaseSources: snapshot?.purchaseSources
    )
  }

  private func procurementProjection(
    for row: ManufacturingOpportunityRow
  ) -> ManufacturingOpportunityProcurementProjection {
    ManufacturingOpportunityScenarioProjector.procurement(
      for: row,
      factualWarehouseQuantities: preparedWarehouse.factualQuantities,
      protectedQuantities: protectedQuantities,
      reservedQuantities: reservedQuantities
    )
  }

  private func selectedRow(
    in snapshot: ManufacturingOpportunitySnapshot
  ) -> ManufacturingOpportunityRow? {
    snapshot.rows.first { $0.id == selectedTypeID }
  }

  private var categories: [String] {
    Array(Set(analysis?.rows.map(\.categoryName) ?? []))
      .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
  }

  private var groups: [String] {
    Array(Set(analysis?.rows.map(\.groupName) ?? []))
      .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
  }

  private var hasProductionClassMetadata: Bool {
    analysis?.rows.contains {
      $0.metaGroupID != nil || $0.techLevel != nil
    } == true
  }

  private var favoriteIDs: Set<Int64> {
    ManufacturingOpportunityStoredSettings.decodeFavoriteIDs(encodedFavoriteIDs)
  }

  private var costSheet: ManufacturingOpportunityCostSheet {
    OpportunityCostInputs.costSheet
  }

  private var parsedMaximumMaterialPurchaseISK: Double? {
    parseNonnegativeISK(maximumMaterialPurchaseISKText)
  }

  private var maximumMaterialPurchaseISKIsInvalid: Bool {
    !maximumMaterialPurchaseISKText.trimmingCharacters(
      in: .whitespacesAndNewlines
    ).isEmpty && parsedMaximumMaterialPurchaseISK == nil
  }

  private var protectedQuantities: [Int64: Int64] {
    OpportunityWarehouseInputs.protectedQuantities(stockTargets)
  }

  private var reservedQuantities: [Int64: Int64] {
    preparedPlanReservations.quantities
  }

  private var activePlanSnapshotPayloads: [StoredPlanSnapshotPayload] {
    OpportunityWarehouseInputs.planPayloads(activePlans)
  }

  private var activeCandidateSort: ManufacturingOpportunitySortDescriptor {
    tableSort
      ?? ManufacturingOpportunitySortDescriptor(
        column: .dailyProfitPotential,
        direction: .descending
      )
  }

  private var candidateProjectionTrigger: ManufacturingOpportunityCandidateProjectionTrigger {
    let stockTargetIdentity = OpportunityWarehouseInputs.stockTargetIdentity(
      stockTargets
    )
    // Favorites only filter while "favorites only" is active; their order
    // is applied after the projection, so a star click alone keeps the trigger.
    let sortedFavoriteIDs: [Int64] = favoritesOnly ? favoriteIDs.sorted() : []
    let productFamilies: [String] =
      selectedProductFamilies.map(\.rawValue).sorted()
    let productionClasses: [String] =
      selectedProductionClasses.map(\.rawValue).sorted()
    let activeSort = activeCandidateSort

    return ManufacturingOpportunityCandidateProjectionTrigger(
      snapshotID: analysis?.id,
      requestedWarehouseIdentity: warehouseIdentity,
      preparedWarehouseIdentity: preparedWarehouseIdentity,
      reservationRevision: preparedPlanReservationRevision,
      stockTargetIdentity: stockTargetIdentity,
      searchText: searchText,
      selectedCategory: selectedCategory,
      selectedGroup: selectedGroup,
      favoritesOnly: favoritesOnly,
      favoriteIDs: sortedFavoriteIDs,
      productFamilies: productFamilies,
      productionClasses: productionClasses,
      valueFilter: valueFilter.rawValue,
      includesCorporationHangars: includeCorporationHangars,
      buildsIntermediates: buildsIntermediates,
      blueprintOfferRevision: runtime.opportunityBlueprintOfferRevision,
      blueprintOwnershipRevision: runtime.opportunityBlueprintOwnershipRevision,
      sortColumn: activeSort.column.rawValue,
      sortDirection: activeSort.direction.rawValue,
      contractReferenceID: runtime.opportunityContractReferences?.id,
      contractFeeRate: runtime.publicContractFeeRate(for: hubRole),
      loyaltyStoreCatalogID: runtime.loyaltyStoreCatalog?.id,
      inventionRevision: runtime.opportunityInventionRevision,
      loyaltyStoreOfferIdentity: loyaltyStoreBlueprintOffers.keys.sorted().map {
        key in
        let offers = loyaltyStoreBlueprintOffers[key] ?? []
        return "\(key):"
          + offers.map {
            "\($0.corporationID)/\($0.availableLP ?? -1)/\($0.availableISK ?? -1)"
          }.joined(separator: ",")
      }
    )
  }

  private var warehouseHasSnapshot: Bool {
    OpportunityWarehouseInputs.hasSnapshot(
      scope: runtime.productionBasis.productionWarehouseScope,
      prepared: preparedWarehouse
    )
  }

  private var warehouseIdentity: String {
    OpportunityWarehouseInputs.identity(
      characters: characters,
      includeCorporationHangars: includeCorporationHangars,
      scope: runtime.productionBasis.productionWarehouseScope
    )
  }

  private func toggleProductionTree(
    _ opportunity: ManufacturingOpportunityRow
  ) {
    selectedTypeID = opportunity.productTypeID
    if expandedOpportunityTypeID == opportunity.productTypeID {
      collapseProductionTree()
      return
    }
    productionTreeTask?.cancel()
    expandedOpportunityTypeID = opportunity.productTypeID
    productionTree = nil
    productionTreeError = nil
    expandedProductionNodeIDs = []
    reloadProductionTree(opportunity)
  }

  private func collapseProductionTree() {
    productionTreeTask?.cancel()
    productionTreeRunSyncTask?.cancel()
    productionTreeTask = nil
    productionTreeRunSyncTask = nil
    expandedOpportunityTypeID = nil
    productionTree = nil
    productionTreeError = nil
    isLoadingProductionTree = false
    expandedProductionNodeIDs = []
  }

  private func reloadProductionTree(
    _ opportunity: ManufacturingOpportunityRow
  ) {
    let requestedQuantity = min(
      ManufacturingOpportunitySettings.maximumTargetQuantity,
      max(1, opportunity.producedQuantity)
    )
    let warehouse = preparedWarehouse.warehouse
    let hasWarehouseSnapshot = warehouseHasSnapshot
    let targets = protectedQuantities
    let reservations = activeStockAllocations
    let preferences = treeProcurementPreferences
    let inventories = blueprintInventories
    productionTreeTask?.cancel()
    isLoadingProductionTree = true
    productionTreeError = nil
    productionTreeTask = Task { @MainActor in
      do {
        let tree = try await runtime.manufacturingProductionTree(
          productName: opportunity.productName,
          targetQuantity: requestedQuantity,
          materialEfficiency: opportunity.materialEfficiency,
          timeEfficiency: opportunity.timeEfficiency,
          assetWarehouse: warehouse,
          warehouseHasSnapshot: hasWarehouseSnapshot,
          stockTargets: targets,
          existingReservations: reservations,
          existingBlueprintReservations: activeBlueprintReservations,
          procurementPreferences: preferences,
          blueprintInventories: inventories,
          blueprintActions: treeBlueprintActions,
          blueprintManualCosts: parsedTreeBlueprintCosts,
          preferredBlueprintSources: treePreferredBlueprintSources,
          loyaltyStoreBlueprintTypeIDs: runtime.loyaltyStoreOfferedTypeIDSet
        )
        try Task.checkCancellation()
        guard expandedOpportunityTypeID == opportunity.productTypeID else {
          return
        }
        productionTree = tree
        expandedProductionNodeIDs.formUnion(tree.rootIDs)
        var changedAutomaticSelection = false
        for node in tree.nodes {
          guard let blueprint = node.blueprint else { continue }
          let selected = treeBlueprintActions[blueprint.blueprintTypeID]
          if selected == nil
            || selected.map(blueprint.availableActions.contains) == false
          {
            treeBlueprintActions[blueprint.blueprintTypeID] =
              blueprint.recommendation
            changedAutomaticSelection = true
          }
        }
        productionTreeError = nil
        if changedAutomaticSelection {
          reloadProductionTree(opportunity)
          return
        }
      } catch is CancellationError {
        return
      } catch {
        productionTree = nil
        productionTreeError = productionTreeErrorMessage(error)
      }
      isLoadingProductionTree = false
      productionTreeTask = nil
    }
  }

  private func scheduleExpandedProductionTreeReload() {
    productionTreeRunSyncTask?.cancel()
    guard let typeID = expandedOpportunityTypeID,
      let base = preparedCandidateProjection?.candidates.first(where: {
        $0.row.productTypeID == typeID
      })
    else { return }
    let opportunity = candidateApplyingRequestedParameters(base).row
    productionTreeRunSyncTask = Task { @MainActor in
      do {
        try await Task.sleep(for: .milliseconds(250))
        try Task.checkCancellation()
        guard expandedOpportunityTypeID == typeID else { return }
        reloadProductionTree(opportunity)
      } catch {
        return
      }
      productionTreeRunSyncTask = nil
    }
  }

  private func productionTreeErrorMessage(_ error: Error) -> String {
    switch error {
    case StaticCatalogError.noActiveCatalog:
      "No active SDE catalog is installed.".localizedUI
    case ESIError.notFound:
      "The configured Main Hub or a required production location is unresolved."
        .localizedUI
    case ManufacturingOpportunityError.invalidSettings:
      "Enter valid Runs with valid ME and TE values."
        .localizedUI
    default:
      AppLocalization.format(
        "The production tree could not be calculated. %@",
        error.localizedDescription
      )
    }
  }

  private func toggleProductionNode(_ id: UUID) {
    if expandedProductionNodeIDs.contains(id) {
      expandedProductionNodeIDs.remove(id)
    } else {
      expandedProductionNodeIDs.insert(id)
    }
  }

  private func treeSupplyBinding(
    for node: ManufacturingProductionTreeNode,
    opportunity: ManufacturingOpportunityRow
  ) -> Binding<MaterialSupplyMode> {
    Binding(
      get: {
        treeProcurementPreferences[node.typeID]?.supplyMode
          ?? node.selectedSupplyMode
      },
      set: { mode in
        guard mode == .produce || mode == .buy else { return }
        let hub =
          productionTree?.mainHub
          ?? runtime.productionBasis.mainTradingLocation?.location
          ?? .jita
        treeProcurementPreferences[node.typeID] =
          MaterialProcurementPreference(
            supplyMode: mode,
            purchaseLocation: hub,
            usesAvailableStockFirst: true
          )
        Task { @MainActor in reloadProductionTree(opportunity) }
      }
    )
  }

  private func treeBlueprintBinding(
    _ blueprint: ProductionTreeBlueprintAssessment,
    opportunity: ManufacturingOpportunityRow
  ) -> Binding<ProductionTreeBlueprintAction> {
    Binding(
      get: {
        treeBlueprintActions[blueprint.blueprintTypeID]
          ?? blueprint.recommendation
      },
      set: {
        treeBlueprintActions[blueprint.blueprintTypeID] = $0
        treePreferredBlueprintSources.removeValue(
          forKey: blueprint.blueprintTypeID
        )
        reloadProductionTree(opportunity)
      }
    )
  }

  private func treeConcreteBlueprintSources(
    _ blueprint: ProductionTreeBlueprintAssessment,
    action: ProductionTreeBlueprintAction
  ) -> [ConcreteBlueprintSourceChoice] {
    let candidates: [ConcreteBlueprintSourceCandidate]
    switch action {
    case .useOwnedBPC, .useOwnedBPO:
      let kind: BlueprintCopyKind = action == .useOwnedBPC ? .copy : .original
      let exact = blueprint.exactLocationInstanceOptions.filter { $0.kind == kind }
      let other = blueprint.otherLocationInstanceOptions.filter { $0.kind == kind }
      candidates =
        (exact.map { ($0, true) } + other.map { ($0, false) })
        .map { option, isExact in
          ConcreteBlueprintSourceCandidate(
            source: action == .useOwnedBPC
              ? .ownedBPC(itemID: option.itemID)
              : .ownedBPO(itemID: option.itemID),
            locationName: option.locationName,
            isAtProductionLocation: isExact,
            runs: option.runs,
            materialEfficiency: option.materialEfficiency,
            timeEfficiency: option.timeEfficiency,
            priceText: nil
          )
        }
    case .buyContractBPC, .buyContractBPO:
      let kind: BlueprintCopyKind =
        action == .buyContractBPC ? .copy : .original
      candidates = blueprint.attributableContractOptions.filter {
        $0.kind == kind
      }.map { option in
        ConcreteBlueprintSourceCandidate(
          source: action == .buyContractBPC
            ? .contractBPC(recordID: option.recordID)
            : .contractBPO(recordID: option.recordID),
          locationName: option.locationName,
          isAtProductionLocation: true,
          runs: option.runs,
          materialEfficiency: option.materialEfficiency,
          timeEfficiency: option.timeEfficiency,
          priceText: formatISK(option.price)
        )
      }
    case .buyMarketBPO:
      candidates = blueprint.marketBPOOptions.map { option in
        ConcreteBlueprintSourceCandidate(
          source: .marketBPO(orderID: option.orderID),
          locationName: nil,
          isAtProductionLocation: true,
          runs: nil,
          materialEfficiency: 0,
          timeEfficiency: 0,
          priceText: formatISK(option.price)
        )
      }
    default:
      candidates = []
    }
    return ConcreteBlueprintSourceMenu.choices(candidates)
  }

  private func treeConcreteBlueprintSourceBinding(
    _ blueprint: ProductionTreeBlueprintAssessment,
    opportunity: ManufacturingOpportunityRow,
    choices: [ConcreteBlueprintSourceChoice]
  ) -> Binding<String?> {
    let blueprintTypeID = blueprint.blueprintTypeID
    return Binding(
      get: {
        ConcreteBlueprintSourceMenu.selectedChoiceID(
          preferredSources: treePreferredBlueprintSources[blueprintTypeID],
          in: choices
        )
      },
      set: { choiceID in
        treePreferredBlueprintSources[blueprintTypeID] =
          choices.first { $0.id == choiceID }?.sources ?? []
        reloadProductionTree(opportunity)
      }
    )
  }

  private func treeBlueprintCostBinding(
    blueprintTypeID: Int64
  ) -> Binding<String> {
    Binding(
      get: { treeBlueprintCostTexts[blueprintTypeID, default: ""] },
      set: { treeBlueprintCostTexts[blueprintTypeID] = $0 }
    )
  }

  private var parsedTreeBlueprintCosts: [Int64: Double] {
    treeBlueprintCostTexts.reduce(into: [:]) { result, entry in
      if let value = parseNonnegativeISK(entry.value) {
        result[entry.key] = value
      }
    }
  }

  private var blueprintInventories: [OwnedBlueprintInventory] {
    characters.compactMap { character in
      guard let data = character.blueprintSnapshot,
        let sourced = try? JSONDecoder().decode(
          Sourced<[OwnedBlueprintInstance]>.self,
          from: data
        )
      else { return nil }
      return OwnedBlueprintInventory(
        ownerID: character.characterID,
        ownerName: character.characterName,
        blueprints: sourced
      )
    }
  }

  private var activeStockAllocations: [StockAllocation] {
    preparedPlanReservations.allocations
  }

  private var activeBlueprintReservations: [BlueprintRunReservation] {
    preparedPlanReservations.blueprintReservations
  }

  private func productionTreeIcon(
    _ node: ManufacturingProductionTreeNode
  ) -> String {
    switch node.action {
    case .produce:
      node.activity == .reaction ? "atom" : "hammer.fill"
    case .buy: "cart.fill"
    case .useStock: "shippingbox.fill"
    }
  }

  private func productionTreeActionColor(_ action: PlanAction) -> Color {
    switch action {
    case .produce: DesignTokens.positive
    case .buy: DesignTokens.highlight
    case .useStock: DesignTokens.information
    }
  }

  private func productionTreeActionTitle(_ action: PlanAction) -> String {
    switch action {
    case .produce: "Build".localizedUI
    case .buy: "Buy".localizedUI
    case .useStock: "Stock".localizedUI
    }
  }

  private func productionTreeSubtitle(
    _ node: ManufacturingProductionTreeNode
  ) -> String {
    let activity: String =
      switch node.activity {
      case .copying: "Copying".localizedUI
      case .manufacturing: "Manufacturing".localizedUI
      case .reaction: "Reaction".localizedUI
      case .invention: "Invention".localizedUI
      case .materialResearch: "ME Research".localizedUI
      case .timeResearch: "TE Research".localizedUI
      case nil: productionTreeActionTitle(node.action)
      }
    return [activity, node.facilityName]
      .compactMap { $0 }
      .joined(separator: " · ")
  }

  private func savingsSuffix(_ value: Double?) -> String {
    guard let value, value.isFinite, value > 0 else { return "" }
    return AppLocalization.format(" · saves %@", formatISK(value))
  }

  private func stockCoverageColor(
    _ coverage: ProductionTreeStockCoverage
  ) -> Color {
    switch coverage {
    case .full: DesignTokens.positive
    case .partial: DesignTokens.caution
    case .none: DesignTokens.negative
    case .unavailable: DesignTokens.textSecondary
    }
  }

  private func stockCoverageHelp(
    _ node: ManufacturingProductionTreeNode
  ) -> String {
    guard let factual = node.factualWarehouseQuantity,
      let protected = node.protectedWarehouseQuantity,
      let reserved = node.reservedWarehouseQuantity,
      let usable = node.usableWarehouseQuantity
    else {
      return
        "No factual asset snapshot is available for the exact configured production, reaction and science locations."
    }
    return
      "Factual \(formatInteger(factual)) · protected target \(formatInteger(protected)) · reserved \(formatInteger(reserved)) · usable \(formatInteger(usable)) · total required \(formatInteger(node.totalRequiredQuantity))."
  }

  private func blueprintActionTitle(
    _ action: ProductionTreeBlueprintAction,
    assessment: ProductionTreeBlueprintAssessment? = nil
  ) -> String {
    switch action {
    case .useOwnedBPCWithContracts:
      return "Use owned BPC, rest from contracts".localizedUI
    case .useOwnedBPC:
      if let assessment,
        let count = assessment.exactLocationBPCRequiredCount
      {
        return AppLocalization.format(
          "Use %@ owned BPCs (%@ runs available)",
          formatInteger(count),
          formatInteger(assessment.exactLocationBPCRuns)
        )
      }
      return "Use owned BPC".localizedUI
    case .useOwnedBPO:
      if let assessment {
        return AppLocalization.format(
          "Use owned BPO (%@ available)",
          formatInteger(assessment.exactLocationBPOCount)
        )
      }
      return "Use owned BPO".localizedUI
    case .copyOwnedBPO: return "Copy owned BPO".localizedUI
    case .invent: return "Invent BPC".localizedUI
    case .manualExternalBPC: return "External / manual BPC".localizedUI
    case .buyContractBPC:
      if let assessment {
        return AppLocalization.format(
          "Buy %@ BPC contracts (%@ runs)",
          formatInteger(assessment.attributableBPCContractSelectionCount),
          assessment.attributableBPCContractRuns.map(formatInteger) ?? "—"
        )
      }
      return "Buy BPC contract".localizedUI
    case .buyContractBPO: return "Buy BPO contract".localizedUI
    case .buyMarketBPO: return "Buy market BPO".localizedUI
    case .buyLoyaltyStoreBPC: return "Buy Loyalty Store BPC".localizedUI
    case .useOwnedReactionFormula:
      return "Use owned reaction formula".localizedUI
    case .unavailable, .unresolved:
      if let assessment, assessment.otherLocationBPOCount > 0 {
        return "Owned BPO at another location".localizedUI
      }
      if let assessment, assessment.otherLocationBPCCount > 0 {
        return "Owned BPC at another location".localizedUI
      }
      return
        action == .unavailable
        ? "Unavailable".localizedUI : "Status unresolved".localizedUI
    }
  }

  private func blueprintRecommendationLabel(
    _ action: ProductionTreeBlueprintAction,
    assessment: ProductionTreeBlueprintAssessment? = nil
  ) -> String {
    AppLocalization.format(
      "Recommended: %@",
      blueprintActionTitle(action, assessment: assessment)
    )
  }

  private func blueprintActionColor(
    _ action: ProductionTreeBlueprintAction
  ) -> Color {
    switch action {
    case .useOwnedBPC, .useOwnedBPCWithContracts, .useOwnedBPO,
      .useOwnedReactionFormula:
      DesignTokens.positive
    case .copyOwnedBPO, .invent:
      DesignTokens.information
    case .buyContractBPC, .buyContractBPO, .buyMarketBPO, .buyLoyaltyStoreBPC,
      .manualExternalBPC:
      DesignTokens.highlight
    case .unavailable:
      DesignTokens.negative
    case .unresolved:
      DesignTokens.caution
    }
  }

  private func blueprintAssessmentHelp(
    _ blueprint: ProductionTreeBlueprintAssessment,
    node: ManufacturingProductionTreeNode
  ) -> String {
    var parts = [
      blueprint.blueprintName,
      AppLocalization.format(
        "Required runs: %@",
        formatInteger(blueprint.requiredRuns)
      ),
      AppLocalization.format(
        "At production location: %@ BPC with %@ runs, %@ BPO, %@ unknown",
        formatInteger(blueprint.exactLocationBPCCount),
        formatInteger(blueprint.exactLocationBPCRuns),
        formatInteger(blueprint.exactLocationBPOCount),
        formatInteger(blueprint.exactLocationUnknownCount)
      ),
      AppLocalization.format(
        "At copying location: %@ BPO",
        formatInteger(blueprint.copyingLocationBPOCount)
      ),
      AppLocalization.format(
        "Usable invention sources: %@",
        formatInteger(blueprint.inventionSourceCount)
      ),
      AppLocalization.format(
        "At ME/TE research locations: %@ BPC, %@ BPO",
        formatInteger(blueprint.researchLocationBPCCount),
        formatInteger(blueprint.researchLocationBPOCount)
      ),
      AppLocalization.format(
        "Other locations: %@ (%@ BPC, %@ BPO)",
        formatInteger(blueprint.otherLocationCount),
        formatInteger(blueprint.otherLocationBPCCount),
        formatInteger(blueprint.otherLocationBPOCount)
      ),
      AppLocalization.format(
        "Indexed public-contract offers: %@",
        formatInteger(blueprint.indexedContractOfferCount)
      ),
    ]
    if !blueprint.productionLocationNames.isEmpty {
      parts.insert(
        AppLocalization.format(
          "Production location: %@",
          blueprint.productionLocationNames.joined(separator: ", ")
        ),
        at: 1
      )
    } else {
      parts.insert(
        "The exact production location could not be matched unambiguously; owned Blueprints are not offered as available."
          .localizedUI,
        at: 1
      )
    }
    if !blueprint.exactLocationBPCOwnerNames.isEmpty {
      parts.append(
        AppLocalization.format(
          "Owned BPC characters: %@",
          blueprint.exactLocationBPCOwnerNames.joined(separator: ", ")
        )
      )
    }
    if !blueprint.exactLocationBPOOwnerNames.isEmpty {
      parts.append(
        AppLocalization.format(
          "Owned BPO characters: %@",
          blueprint.exactLocationBPOOwnerNames.joined(separator: ", ")
        )
      )
    }
    let nonFreshExactStates = Set(
      blueprint.exactLocationBPCSourceStates
        + blueprint.exactLocationBPOSourceStates
    ).filter { $0 != .fresh }
    if !nonFreshExactStates.isEmpty {
      parts.append(
        AppLocalization.format(
          "Owned Blueprint evidence at the production location is retained with source state: %@. It remains selectable, but the inventory is not reported as complete.",
          nonFreshExactStates.map(\.rawValue).sorted().joined(separator: ", ")
        )
      )
    }
    if blueprint.otherLocationBPOCount > 0
      || blueprint.otherLocationBPCCount > 0
    {
      parts.append(
        "Owned Blueprints at other locations cannot start this job. Move them to the displayed production location, then refresh Blueprints and Assets."
          .localizedUI
      )
    }
    if let price = blueprint.lowestWholeContractPrice {
      parts.append(
        AppLocalization.format(
          "Lowest whole-contract price: %@",
          formatISK(price)
        )
      )
    }
    if let price = blueprint.attributableBPCContractPrice {
      parts.append(
        AppLocalization.format(
          "Attributable Main Hub BPC coverage: %@ · %@ contracts · %@ runs · common ME %@ · common TE %@",
          formatISK(price),
          formatInteger(blueprint.attributableBPCContractSelectionCount),
          blueprint.attributableBPCContractRuns.map(formatInteger) ?? "—",
          blueprint.attributableBPCContractME.map(formatInteger) ?? "—",
          blueprint.attributableBPCContractTE.map(formatInteger) ?? "—"
        )
      )
    }
    if let price = blueprint.attributableBPOContractPrice {
      parts.append(
        AppLocalization.format(
          "Attributable Main Hub BPO purchase: %@; enter the allocation for this plan separately.",
          formatISK(price)
        )
      )
    }
    if !blueprint.inventoryIsComplete {
      parts.append(
        "At least one blueprint or asset source is unavailable, stale or partial."
          .localizedUI
      )
    }
    parts.append(
      "A whole contract can contain bundles; its price is not silently converted into a per-run blueprint cost."
        .localizedUI
    )
    if node.activity == .reaction {
      parts.append(
        "Reaction formula availability is checked at the configured reaction location."
          .localizedUI
      )
    }
    return parts.joined(separator: "\n")
  }

  private var currentSettings: ManufacturingOpportunitySettings {
    ManufacturingOpportunitySettings(
      targetQuantity: 1,
      requestedRuns: nil,
      materialEfficiency: 0,
      timeEfficiency: 0
    )
  }

  private func startAnalysis() {
    shoppingCopyStatus = nil
    manualScan.start { [runtime, settings = currentSettings] in
      await runtime.analyzeManufacturingOpportunities(settings: settings)
    }
  }

  private func toggleFavorite(_ typeID: Int64) {
    var values = favoriteIDs
    if values.contains(typeID) { values.remove(typeID) } else { values.insert(typeID) }
    let sorted = values.sorted()
    guard let data = try? JSONEncoder().encode(sorted),
      let encoded = String(data: data, encoding: .utf8)
    else { return }
    encodedFavoriteIDs = encoded
  }

  private func persistProductFamilies(
    _ values: Set<ManufacturingOpportunityProductFamily>
  ) {
    selectedProductFamilies = values
    encodedProductFamilies = encodeRawValues(values.map(\.rawValue))
  }

  private func persistProductionClasses(
    _ values: Set<ManufacturingOpportunityProductionClass>
  ) {
    selectedProductionClasses = values
    encodedProductionClasses = encodeRawValues(values.map(\.rawValue))
  }

  private func restoreCatalogFilters() {
    if let rawValues = decodeRawValues(encodedProductFamilies) {
      selectedProductFamilies = Set(
        rawValues.compactMap(ManufacturingOpportunityProductFamily.init)
      )
    }
    if let rawValues = decodeRawValues(encodedProductionClasses) {
      selectedProductionClasses = Set(
        rawValues.compactMap(ManufacturingOpportunityProductionClass.init)
      )
    }
    discardUnavailableStoredCatalogChoices()
  }

  private func encodeRawValues(_ values: [String]) -> String {
    guard let data = try? JSONEncoder().encode(values.sorted()),
      let encoded = String(data: data, encoding: .utf8)
    else { return "" }
    return encoded
  }

  private func decodeRawValues(_ encoded: String) -> [String]? {
    ManufacturingOpportunityStoredSettings.decodeRawValues(encoded)
  }

  private func discardUnavailableStoredCatalogChoices() {
    guard analysis != nil else { return }
    let category = ManufacturingOpportunityStoredSettings.effectiveCatalogChoice(
      selectedCategory,
      available: Set(categories)
    )
    if category != selectedCategory { selectedCategory = category }
    let group = ManufacturingOpportunityStoredSettings.effectiveCatalogChoice(
      selectedGroup,
      available: Set(groups)
    )
    if group != selectedGroup { selectedGroup = group }
  }

  private func selectAllFamilies() {
    persistProductFamilies(Set(ManufacturingOpportunityProductFamily.allCases))
  }

  private func selectAllCatalogFilters() {
    selectAllFamilies()
    persistProductionClasses(
      Set(
        ManufacturingOpportunityProductionClass.allCases
      )
    )
  }

  private func uncheckAllCatalogFilters() {
    persistProductFamilies([])
    persistProductionClasses([])
  }

  private func resetFilters() {
    searchText = ""
    selectedCategory = ""
    selectedGroup = ""
    favoritesOnly = false
    valueFilter = .all
    minimumAverageDailyDemand = 0
    minimumReturnOnInvestmentPercent = 0
    minimumISKPerHour = 0
    minimumProfit = 0
    blueprintAvailabilityFilter = .all
    maximumMaterialPurchaseISKText = ""
    selectAllCatalogFilters()
  }

  private func parseNonnegativeISK(_ text: String) -> Double? {
    OpportunityCostInputs.parseNonnegativeISK(text)
  }

  private func normalizeStoredISKFields() {
    if let value = parseNonnegativeISK(maximumMaterialPurchaseISKText) {
      maximumMaterialPurchaseISKText = formatEditableISK(value)
    }
  }

  private func copyShoppingList(
    _ procurement: ManufacturingOpportunityProcurementProjection
  ) {
    guard !procurement.multibuyText.isEmpty else { return }
    NSPasteboard.general.clearContents()
    guard
      NSPasteboard.general.setString(
        procurement.multibuyText,
        forType: .string
      )
    else {
      shoppingCopyStatus = "Copy failed"
      return
    }
    shoppingCopyStatus = "Multibuy copied"
  }

  /// Only rows with entered Runs, ME or TE are projected again; every other
  /// row already carries its scenario from the background projection.
  private func candidateApplyingRequestedParameters(
    _ candidate: ManufacturingOpportunityCandidate
  ) -> ManufacturingOpportunityCandidate {
    let typeID = candidate.row.productTypeID
    let requestedRuns = requestedRunsByTypeID[typeID]
    let requestedME =
      candidate.row.supportsBlueprintEfficiency ? requestedMEByTypeID[typeID] : nil
    let requestedTE =
      candidate.row.supportsBlueprintEfficiency ? requestedTEByTypeID[typeID] : nil
    guard requestedRuns != nil || requestedME != nil || requestedTE != nil,
      let snapshot = analysis,
      let scannedRow = snapshot.rows.first(where: { $0.productTypeID == typeID }),
      let scenario = ManufacturingOpportunityScenarioProjector.scenario(
        for: ManufacturingOpportunityComponentBuildPolicy.applying(
          scannedRow,
          buildsIntermediates: buildsIntermediates
        ),
        requestedRuns: requestedRuns,
        materialEfficiency: requestedME,
        timeEfficiency: requestedTE,
        contract: contractContext
      )
    else { return candidate }
    let projectedRow = scenario.row
    let procurement = ManufacturingOpportunityScenarioProjector.procurement(
      for: projectedRow,
      factualWarehouseQuantities: preparedWarehouse.factualQuantities,
      protectedQuantities: protectedQuantities,
      reservedQuantities: reservedQuantities
    )
    let logistics = ManufacturingOpportunityScenarioProjector.logistics(
      for: projectedRow,
      procurement: procurement,
      configuration: snapshot.logisticsConfiguration,
      mainHub: snapshot.mainHub,
      warehouseIsAvailable: warehouseHasSnapshot,
      route: snapshot.saleRoute(for: projectedRow),
      purchaseSources: snapshot.purchaseSources
    )
    let costs = ManufacturingOpportunityScenarioProjector.costs(
      for: projectedRow,
      sheet: costSheet,
      logistics: logistics,
      contract: contractContext,
      acquisition: scenario.acquisition
    )
    return ManufacturingOpportunityCandidate(
      row: projectedRow,
      costs: costs,
      purchaseCashRequirement: procurement.purchaseCashRequirement
    )
  }

  @MainActor
  private func prepareCandidates(
    trigger: ManufacturingOpportunityCandidateProjectionTrigger
  ) async {
    guard
      let snapshot = analysis,
      preparedWarehouseIdentity == warehouseIdentity,
      preparedPlanReservations.source == activePlanSnapshotPayloads
    else { return }
    let input = ManufacturingOpportunityCandidateProjectionInput(
      snapshot: snapshot,
      factualWarehouseQuantities: preparedWarehouse.factualQuantities,
      protectedQuantities: protectedQuantities,
      reservedQuantities: reservedQuantities,
      warehouseIsAvailable: warehouseHasSnapshot,
      favorites: favoriteIDs,
      productFamilies: selectedProductFamilies,
      productionClasses: selectedProductionClasses,
      searchText: searchText,
      selectedCategory: selectedCategory,
      selectedGroup: selectedGroup,
      favoritesOnly: favoritesOnly,
      buildsIntermediates: buildsIntermediates,
      valueFilter: valueFilter,
      costSheet: costSheet,
      sort: activeCandidateSort,
      contract: contractContext
    )
    let projectionStarted = ContinuousClock.now
    let candidates = await ManufacturingOpportunityCandidateProjection.prepare(
      input: input
    )
    let backgroundDuration = ContinuousClock.now - projectionStarted
    guard
      !Task.isCancelled,
      trigger == candidateProjectionTrigger
    else {
      openMetrics.markProjection(
        role: hubRole,
        rows: candidates.count,
        background: backgroundDuration,
        main: nil
      )
      return
    }
    let mainStarted = ContinuousClock.now
    // Project every row once before sorting; projecting inside the
    // comparator repeated it for each of the n·log n comparisons.
    let sort = activeCandidateSort
    let sortedCandidates =
      candidates
      .map { candidate in
        (candidate: candidate, projected: candidateApplyingRequestedParameters(candidate))
      }
      .sorted { lhs, rhs in
        sort.orderedBefore(
          lhs: lhs.projected.row,
          lhsCosts: lhs.projected.costs,
          rhs: rhs.projected.row,
          rhsCosts: rhs.projected.costs
        )
      }
      .map(\.candidate)
    preparedCandidateProjection = PreparedManufacturingOpportunityCandidates(
      trigger: trigger,
      candidates: sortedCandidates
    )
    openMetrics.markProjection(
      role: hubRole,
      rows: sortedCandidates.count,
      background: backgroundDuration,
      main: ContinuousClock.now - mainStarted
    )
  }

  @MainActor
  private func prepareWarehouse(identity: String) async {
    isPreparingWarehouse = true
    defer { isPreparingWarehouse = false }
    let payloads = OpportunityWarehouseInputs.payloads(
      characters: characters,
      includeCorporationHangars: includeCorporationHangars
    )
    let prepared = await runtime.prepareAssetWarehouse(
      identity: identity,
      payloads: payloads
    )
    guard !Task.isCancelled else { return }
    let productionWarehouse = await runtime.prepareProductionWarehouse(
      from: prepared
    )
    guard !Task.isCancelled else { return }
    preparedWarehouse = productionWarehouse
    preparedWarehouseIdentity = identity
    openMetrics.mark(
      role: hubRole,
      phase: "warehouse",
      details: "types=\(productionWarehouse.factualQuantities.count)"
    )
  }

  private func detailMetric(_ title: LocalizedStringKey, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(title).appFont(.caption).foregroundStyle(DesignTokens.textSecondary)
      Text(verbatim: value).monospacedDigit()
    }
  }

  private var groupedIntegerFormat: IntegerFormatStyle<Int> {
    .number
      .locale(AppLocalization.currentLanguage.locale)
      .grouping(.automatic)
  }

  private func requestedRunsBinding(
    for row: ManufacturingOpportunityRow
  ) -> Binding<String> {
    Binding(
      get: {
        requestedRunTextsByTypeID[row.productTypeID]
          ?? String(requestedRunsByTypeID[row.productTypeID] ?? row.runs)
      },
      set: { proposed in
        guard proposed.isEmpty || proposed.allSatisfy(\.isNumber),
          proposed.count <= 7
        else { return }
        requestedRunTextsByTypeID[row.productTypeID] = proposed
        guard let runs = requestedRuns(from: proposed) else { return }
        requestedRunsByTypeID[row.productTypeID] = runs
      }
    )
  }

  private func requestedRuns(from text: String) -> Int? {
    guard let runs = Int(text),
      (1...ManufacturingOpportunitySettings.maximumRequestedRuns).contains(runs)
    else { return nil }
    return runs
  }

  private func normalizeRequestedRuns(for row: ManufacturingOpportunityRow) {
    let typeID = row.productTypeID
    guard let text = requestedRunTextsByTypeID[typeID],
      let runs = requestedRuns(from: text)
    else {
      requestedRunTextsByTypeID[typeID] = String(
        requestedRunsByTypeID[typeID] ?? row.runs
      )
      return
    }
    requestedRunsByTypeID[typeID] = runs
    requestedRunTextsByTypeID[typeID] = String(runs)
  }

  /// The row already carries the ME/TE of its Blueprint source or the
  /// Planner preset (owner decision 29.11.2026); an entered value wins.
  private func requestedMEValue(for row: ManufacturingOpportunityRow) -> Int {
    guard row.supportsBlueprintEfficiency else { return 0 }
    return requestedMEByTypeID[row.productTypeID] ?? row.materialEfficiency
  }

  private func requestedTEValue(for row: ManufacturingOpportunityRow) -> Int {
    guard row.supportsBlueprintEfficiency else { return 0 }
    return requestedTEByTypeID[row.productTypeID] ?? row.timeEfficiency
  }

  private func requestedEfficiencyText(
    for row: ManufacturingOpportunityRow,
    kind: OpportunityEfficiencyKind
  ) -> String {
    switch kind {
    case .material:
      requestedMETextsByTypeID[row.productTypeID]
        ?? String(requestedMEValue(for: row))
    case .time:
      requestedTETextsByTypeID[row.productTypeID]
        ?? String(requestedTEValue(for: row))
    }
  }

  private func requestedEfficiencyBinding(
    for row: ManufacturingOpportunityRow,
    kind: OpportunityEfficiencyKind
  ) -> Binding<String> {
    Binding(
      get: { requestedEfficiencyText(for: row, kind: kind) },
      set: { proposed in
        guard proposed.isEmpty || proposed.allSatisfy(\.isNumber),
          proposed.count <= 2
        else { return }
        switch kind {
        case .material:
          requestedMETextsByTypeID[row.productTypeID] = proposed
        case .time:
          requestedTETextsByTypeID[row.productTypeID] = proposed
        }
        guard
          let value = requestedEfficiency(
            from: proposed,
            kind: kind,
            row: row
          )
        else { return }
        switch kind {
        case .material:
          requestedMEByTypeID[row.productTypeID] = value
        case .time:
          requestedTEByTypeID[row.productTypeID] = value
        }
      }
    )
  }

  private func requestedEfficiency(
    from text: String,
    kind: OpportunityEfficiencyKind,
    row: ManufacturingOpportunityRow
  ) -> Int? {
    guard let value = Int(text) else { return nil }
    let range =
      kind == .material
      ? 0...10
      : 0...20
    return range.contains(value) ? value : nil
  }

  private func normalizeRequestedEfficiency(
    for row: ManufacturingOpportunityRow,
    kind: OpportunityEfficiencyKind
  ) {
    let typeID = row.productTypeID
    let text = requestedEfficiencyText(for: row, kind: kind)
    guard
      let value = requestedEfficiency(
        from: text,
        kind: kind,
        row: row
      )
    else {
      switch kind {
      case .material:
        requestedMETextsByTypeID[typeID] = String(requestedMEValue(for: row))
      case .time:
        requestedTETextsByTypeID[typeID] = String(requestedTEValue(for: row))
      }
      return
    }
    switch kind {
    case .material:
      requestedMEByTypeID[typeID] = value
      requestedMETextsByTypeID[typeID] = String(value)
    case .time:
      requestedTEByTypeID[typeID] = value
      requestedTETextsByTypeID[typeID] = String(value)
    }
  }

  private var minimumAverageDailyDemandBinding: Binding<Int> {
    Binding(
      get: { minimumAverageDailyDemand },
      set: {
        minimumAverageDailyDemand = min(1_000_000, max(0, $0))
      }
    )
  }

  private func formatInteger(_ value: Int) -> String {
    value.formatted(groupedIntegerFormat)
  }

  private func formatInteger(_ value: Int64) -> String {
    value.formatted(
      .number
        .locale(AppLocalization.currentLanguage.locale)
        .grouping(.automatic)
    )
  }

  private func formatEditableISK(_ value: Double) -> String {
    value.formatted(
      .number
        .locale(AppLocalization.currentLanguage.locale)
        .grouping(.automatic)
        .precision(.fractionLength(0...2))
    )
  }

  private func formatISK(_ value: Double?) -> String {
    OpportunityValueFormat.isk(value)
  }

  private func formatSignedISK(_ value: Double?) -> String {
    OpportunityValueFormat.signedISK(value)
  }

  private func formatPercent(_ value: Double?) -> String {
    OpportunityValueFormat.percent(value)
  }

  private func formatDays(_ value: Double?) -> String {
    guard let value, value.isFinite, value >= 0 else { return "—" }
    return AppLocalization.format(
      "%@ days",
      value.formatted(
        .number
          .locale(AppLocalization.currentLanguage.locale)
          .grouping(.automatic)
          .precision(.fractionLength(1))
      )
    )
  }

  private func formatDuration(_ seconds: Int64) -> String {
    guard seconds > 0 else { return "—" }
    return Duration.seconds(seconds).formatted(
      .units(allowed: [.days, .hours, .minutes], width: .abbreviated)
    )
  }

  private func formatUTCTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "HH:mm 'UTC'"
    return formatter.string(from: date)
  }

  private func productionScopeLabel(
    _ scope: ProductionWarehouseScope
  ) -> String {
    switch scope.locations.count {
    case 0:
      return "Production locations unresolved".localizedUI
    case 1:
      return scope.locations[0].structureName
    default:
      return String(
        format: "%lld production locations".localizedUI,
        Int64(scope.locations.count)
      )
    }
  }
}

enum ManufacturingOpportunityPageLayout {
  /// Height of the scrollable area above the calculator: the measured
  /// height of header, filters and notices, so no gap remains (29.11.2026);
  /// before the first measurement an estimate. At most 420 pt and 48 % of
  /// the viewport, so the calculator keeps its room; more content scrolls.
  static func upperControlsHeight(
    viewportHeight proposedHeight: CGFloat,
    contentHeight: CGFloat?,
    filtersAreExpanded: Bool
  ) -> CGFloat {
    let viewportHeight =
      ManufacturingOpportunityTableLayout.clampedViewportLength(proposedHeight)
    let requestedHeight: CGFloat
    if let contentHeight, contentHeight.isFinite, contentHeight > 0 {
      requestedHeight = contentHeight
    } else {
      requestedHeight = 100 + (filtersAreExpanded ? 300 : 0)
    }
    return min(requestedHeight, min(420, viewportHeight * 0.48))
  }
}

/// One Runs, ME or TE cell of the hub opportunity table.
struct HubTableFieldID: Hashable, Sendable {
  enum Column: Int, CaseIterable, Sendable {
    case runs
    case material
    case time
  }

  let typeID: Int64
  let column: Column
}

/// Tab order of the hub table's number fields: Runs, ME, TE, then the next
/// visible row. Rows without blueprint efficiency (reactions) only have Runs.
enum HubTableFieldNavigation {
  struct Row: Equatable, Sendable {
    let typeID: Int64
    let supportsEfficiency: Bool
  }

  /// The field before or after `field`, or nil at either end of the table
  /// and for a field that is not part of `rows`.
  static func neighbor(
    of field: HubTableFieldID,
    forward: Bool,
    rows: [Row]
  ) -> HubTableFieldID? {
    let fields = rows.flatMap { row in
      (row.supportsEfficiency ? HubTableFieldID.Column.allCases : [.runs]).map {
        HubTableFieldID(typeID: row.typeID, column: $0)
      }
    }
    guard let index = fields.firstIndex(of: field) else { return nil }
    let target = index + (forward ? 1 : -1)
    return fields.indices.contains(target) ? fields[target] : nil
  }
}

/// A number cell that looks like a bordered text field but only becomes one
/// while it is edited. The owner of `isEditing` keeps at most one cell in
/// edit mode. Modifiers such as `onSubmit`, `help` and the accessibility
/// label are applied by the caller and work in both states.
struct ClickToEditNumberField: View {
  let title: LocalizedStringKey
  @Binding var text: String
  let isEditing: Bool
  let beginEditing: () -> Void
  let endEditing: () -> Void
  /// Called for Tab (true) and Shift-Tab (false).
  let moveFocus: (Bool) -> Void

  @FocusState private var isFocused: Bool

  static let tabKeyCode: UInt16 = 48
  static let backtab = KeyEquivalent("\u{19}")

  var body: some View {
    if isEditing {
      // The hidden stand-in sizes the cell, so the row keeps its height
      // on every macOS version: on macOS 15 the native field keeps one
      // height for all text sizes.
      standIn(Self.sizingSample)
        .hidden()
        .overlay {
          TextField(title, text: $text)
            .textFieldStyle(.roundedBorder)
            .appFont(.caption.monospacedDigit())
            .multilineTextAlignment(.trailing)
            .focused($isFocused)
            .onAppear { isFocused = true }
            .onKeyPress(keys: [.tab, Self.backtab]) { press in
              moveFocus(press.key == .tab && !press.modifiers.contains(.shift))
              return .handled
            }
            .onChange(of: isFocused) { _, focused in
              guard !focused else { return }
              // Tab that AppKit handled itself still moves to the neighbour.
              if let event = NSApp.currentEvent, event.type == .keyDown,
                event.keyCode == Self.tabKeyCode
              {
                moveFocus(!event.modifierFlags.contains(.shift))
              } else {
                endEditing()
              }
            }
        }
    } else {
      standIn(text)
        .contentShape(Rectangle())
        .onTapGesture(perform: beginEditing)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, beginEditing)
    }
  }

  private func standIn(_ value: String) -> some View {
    Text(verbatim: value)
      .appFont(.caption.monospacedDigit())
      .lineLimit(1)
      .frame(maxWidth: .infinity, alignment: .trailing)
      .padding(.horizontal, Self.horizontalInset)
      .padding(.vertical, Self.verticalInset)
      .background {
        RoundedRectangle(cornerRadius: Self.cornerRadius)
          .fill(Color(nsColor: .textBackgroundColor))
      }
      .overlay {
        RoundedRectangle(cornerRadius: Self.cornerRadius)
          .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
      }
  }

  /// One line of digits; sizes the editing cell independently of the
  /// typed text, which may be empty.
  static let sizingSample = "0"

  static let horizontalInset: CGFloat = 4
  static let verticalInset: CGFloat = 4
  static let cornerRadius: CGFloat = 5
}

enum ManufacturingOpportunityTableLayout {
  static func clampedViewportLength(_ proposedLength: CGFloat) -> CGFloat {
    guard proposedLength.isFinite, proposedLength > 0 else { return 0 }
    return proposedLength
  }
}

struct ManufacturingOpportunityWorkspaceLayout: Equatable {
  let viewportHeight: CGFloat
  let candidateHeight: CGFloat
  let dividerHeight: CGFloat
  let workbenchHeight: CGFloat

  init(viewportHeight proposedHeight: CGFloat) {
    viewportHeight =
      ManufacturingOpportunityTableLayout.clampedViewportLength(proposedHeight)
    dividerHeight = viewportHeight > 0 ? 1 : 0
    let usableHeight = max(0, viewportHeight - dividerHeight)
    if usableHeight >= 520 {
      workbenchHeight = min(270, max(220, usableHeight * 0.35))
    } else {
      workbenchHeight = usableHeight * 0.4
    }
    candidateHeight = max(0, usableHeight - workbenchHeight)
  }
}

struct ManufacturingOpportunityWorkbenchLayout: Equatable {
  let viewportWidth: CGFloat
  let viewportHeight: CGFloat
  let columnWidth: CGFloat
  let dividerWidth: CGFloat

  init(viewportSize proposedSize: CGSize) {
    viewportWidth =
      ManufacturingOpportunityTableLayout.clampedViewportLength(
        proposedSize.width
      )
    viewportHeight =
      ManufacturingOpportunityTableLayout.clampedViewportLength(
        proposedSize.height
      )
    dividerWidth = viewportWidth > 0 ? 1 : 0
    columnWidth = max(0, (viewportWidth - dividerWidth) / 2)
  }
}

/// A table cell whose explanation opens on click (owner decision
/// 25.10.2026). A soft accent glow marks it as clickable and brightens on
/// hover; the popover text is selectable.
/// Slider steps of the minimum-value filters (owner decision 28.11.2026):
/// ROI in 1 % steps up to 100 %, ISK amounts in 1-2.5-5 steps up to 1 billion.
/// The number field next to the slider also accepts values in between and
/// above the last step.
enum OpportunityThresholdSteps {
  static let returnOnInvestmentPercent: [Double] = (0...100).map(Double.init)
  static let isk: [Double] = [
    0, 100_000, 250_000, 500_000,
    1_000_000, 2_500_000, 5_000_000,
    10_000_000, 25_000_000, 50_000_000,
    100_000_000, 250_000_000, 500_000_000,
    1_000_000_000,
  ]

  /// Highest step at or below `value`, so a typed value between two steps
  /// keeps the slider on the lower step.
  static func index(of value: Double, in steps: [Double]) -> Int {
    guard !steps.isEmpty else { return 0 }
    return steps.lastIndex { $0 <= value } ?? 0
  }
}

/// Minimum-value filter with a stepped slider and an exact number field.
/// The slider commits when it is released, so a drag filters the large
/// table once; the field commits on Return or when it loses focus.
private struct OpportunityThresholdControl: View {
  enum Kind {
    case percent
    case isk
  }

  let title: LocalizedStringKey
  let steps: [Double]
  let kind: Kind
  @Binding var value: Double

  @State private var draftIndex: Double?
  @State private var isDragging = false
  @State private var text = ""
  @FocusState private var isFieldFocused: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: DesignTokens.spacingXS) {
        Text(title)
          .appFont(.caption)
        Spacer(minLength: 0)
        Text(verbatim: summary(shownValue))
          .appFont(.caption.monospacedDigit())
          .foregroundStyle(
            shownValue > 0 ? DesignTokens.accent : DesignTokens.textSecondary
          )
      }
      HStack(spacing: 6) {
        Slider(
          value: sliderBinding,
          in: 0...Double(max(1, steps.count - 1)),
          step: 1
        ) {
          Text(title)
        } onEditingChanged: { editing in
          isDragging = editing
          guard !editing, let draftIndex else { return }
          self.draftIndex = nil
          commit(step(at: draftIndex))
        }
        .labelsHidden()
        .controlSize(.small)
        TextField(text: $text) {
          Text(title)
        }
        .textFieldStyle(.roundedBorder)
        .groupedNumberInput($text, allowsFraction: kind == .percent)
        .focused($isFieldFocused)
        .multilineTextAlignment(.trailing)
        .frame(width: kind == .percent ? 56 : 116)
        .onSubmit(commitText)
        Text(verbatim: kind == .percent ? "%" : "ISK")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
    .onAppear { text = editableText(value) }
    .onChange(of: value) { _, newValue in
      if !isFieldFocused { text = editableText(newValue) }
    }
    .onChange(of: isFieldFocused) { _, focused in
      if !focused { commitText() }
    }
  }

  private var shownValue: Double {
    draftIndex.map(step(at:)) ?? value
  }

  private var sliderBinding: Binding<Double> {
    Binding(
      get: {
        draftIndex
          ?? Double(OpportunityThresholdSteps.index(of: value, in: steps))
      },
      set: { newIndex in
        // Keyboard and track clicks arrive without a drag; they commit at once.
        if isDragging {
          draftIndex = newIndex
        } else {
          commit(step(at: newIndex))
        }
      }
    )
  }

  private func step(at index: Double) -> Double {
    guard !steps.isEmpty else { return 0 }
    let position = min(steps.count - 1, max(0, Int(index.rounded())))
    return steps[position]
  }

  private func commit(_ newValue: Double) {
    let sanitized = ManufacturingOpportunityMinimumResultFilter.sanitized(newValue)
    if sanitized != value { value = sanitized }
    if !isFieldFocused { text = editableText(sanitized) }
  }

  /// Empty or invalid input disables the filter instead of guessing a value.
  private func commitText() {
    commit(OpportunityCostInputs.parseNonnegativeISK(text) ?? 0)
    text = editableText(value)
  }

  private func editableText(_ value: Double) -> String {
    guard value > 0 else { return "0" }
    return value.formatted(
      .number
        .locale(AppLocalization.currentLanguage.locale)
        .grouping(.automatic)
        .precision(.fractionLength(0...(kind == .percent ? 1 : 0)))
    )
  }

  private func summary(_ value: Double) -> String {
    guard value > 0 else { return AppLocalization.text("off") }
    let locale = AppLocalization.currentLanguage.locale
    switch kind {
    case .percent:
      return "≥ "
        + value.formatted(
          .number.locale(locale).precision(.fractionLength(0...1))
        ) + " %"
    case .isk:
      return "≥ "
        + value.formatted(
          .number.locale(locale).notation(.compactName)
            .precision(.fractionLength(0...1))
        ) + " ISK"
    }
  }
}

private struct ExplainedTableCell<Content: View, Detail: View>: View {
  let title: LocalizedStringKey
  let width: CGFloat
  let alignment: Alignment
  let content: () -> Content
  let detail: () -> Detail

  @State private var isExplanationPresented = false
  @State private var isHovered = false

  init(
    title: LocalizedStringKey,
    width: CGFloat,
    alignment: Alignment,
    @ViewBuilder content: @escaping () -> Content,
    @ViewBuilder detail: @escaping () -> Detail
  ) {
    self.title = title
    self.width = width
    self.alignment = alignment
    self.content = content
    self.detail = detail
  }

  var body: some View {
    if PerformanceDebugSwitch.rowexplain.isDisabled {
      content()
        .padding(.horizontal, 6)
        .frame(width: width, alignment: alignment)
    } else {
      explainedBody
    }
  }

  private var explainedBody: some View {
    Button {
      isExplanationPresented.toggle()
    } label: {
      content()
        .frame(maxWidth: .infinity, alignment: alignment)
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .background(
      RoundedRectangle(cornerRadius: 4)
        .fill(DesignTokens.accent.opacity(isHovered ? 0.16 : 0.06))
    )
    .overlay(
      RoundedRectangle(cornerRadius: 4)
        .stroke(DesignTokens.accent.opacity(isHovered ? 0.9 : 0.45), lineWidth: 1)
    )
    .shadow(
      color: DesignTokens.accent.opacity(isHovered ? 0.85 : 0.55),
      radius: isHovered ? 6 : 3
    )
    .onHover { isHovered = $0 }
    .padding(.horizontal, 2)
    .frame(width: width, alignment: alignment)
    .popover(
      isPresented: $isExplanationPresented,
      attachmentAnchor: .rect(.bounds),
      arrowEdge: .bottom
    ) {
      VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
        HStack {
          Text(title)
            .appFont(.headline)
          Spacer()
          Button {
            isExplanationPresented = false
          } label: {
            Image(systemName: "xmark")
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Close explanation")
        }
        detail()
      }
      .padding(DesignTokens.spacingMD)
      .frame(minWidth: 420, alignment: .leading)
    }
    .accessibilityHint("Shows explanatory details.")
  }
}

extension ExplainedTableCell where Detail == ExplainedTableText {
  init(
    title: LocalizedStringKey,
    explanation: String,
    width: CGFloat,
    alignment: Alignment,
    @ViewBuilder content: @escaping () -> Content
  ) {
    self.init(
      title: title,
      width: width,
      alignment: alignment,
      content: content,
      detail: { ExplainedTableText(text: explanation) }
    )
  }
}

private struct ExplainedTableText: View {
  let text: String

  var body: some View {
    Text(verbatim: text)
      .foregroundStyle(DesignTokens.textPrimary)
      .fixedSize(horizontal: false, vertical: true)
      .textSelection(.enabled)
      .frame(width: 420, alignment: .leading)
  }
}

/// Cost explanation: totals first, then every input with quantity, unit
/// price, total and whether it is bought or built.
private struct OpportunityCostBreakdown: View {
  let summary: String
  let secondarySummary: String?
  let sale: OpportunityMarketSaleSummary
  let lines: [ManufacturingOpportunityMaterialCostLine]
  let notes: [String]
  let shoppingList: ManufacturingOpportunityMultibuy.ShoppingList
  let materialGroups: [Int64: String]
  let stockCoverage: [ManufacturingOpportunityMultibuy.StockCoverage]
  let formatISK: (Double?) -> String
  let formatInteger: (Int64) -> String

  @State private var copyStatus: (message: String, succeeded: Bool)?

  @State private var sort = AppTableSortDescriptor<ManufacturingOpportunityMaterialCostColumn>(
    column: .total,
    direction: .descending
  )
  @State private var shoppingSort = AppTableSortDescriptor<ManufacturingOpportunityMultibuy.Column>(
    column: .group,
    direction: .ascending
  )

  private var multibuyItems: [EVEShoppingListItem] { shoppingList.items }

  /// The shopping list exactly as shown; Multibuy copies this order so
  /// unwanted groups can be removed in one block.
  private var sortedShoppingItems: [EVEShoppingListItem] {
    ManufacturingOpportunityMultibuy.sorted(
      multibuyItems,
      coverage: stockCoverage,
      groups: materialGroups,
      by: shoppingSort.column,
      ascending: shoppingSort.direction == .ascending
    )
  }

  private var coveredQuantities: [Int64: Int64] {
    Dictionary(
      stockCoverage.map { ($0.typeID, $0.covered) },
      uniquingKeysWith: { first, _ in first }
    )
  }

  var body: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text(verbatim: summary)
        .appFont(.callout.weight(.semibold).monospacedDigit())
        .textSelection(.enabled)
      if let secondarySummary {
        Text(verbatim: secondarySummary)
          .appFont(.caption.monospacedDigit())
          .foregroundStyle(DesignTokens.textSecondary)
          .textSelection(.enabled)
      }
      Divider()
      // Sale side next to the production cost (owner decision 29.11.2026):
      // the products go to the market as a sell order, so both fees count.
      VStack(alignment: .leading, spacing: 2) {
        Text("Sale on the market")
          .appFont(.callout.weight(.semibold))
        Text(verbatim: sale.revenueLine)
          .appFont(.caption.monospacedDigit())
        Text(verbatim: sale.profitLine)
          .appFont(.caption.weight(.semibold).monospacedDigit())
        Text(verbatim: sale.note)
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .textSelection(.enabled)
      Divider()
      HStack(spacing: DesignTokens.spacingSM) {
        SortableTableHeader(title: "Material", column: .material, sort: $sort)
          .frame(width: 230, alignment: .leading)
        SortableTableHeader(title: "Quantity", column: .quantity, sort: $sort, alignment: .trailing)
          .frame(width: 80, alignment: .trailing)
        SortableTableHeader(title: "Unit price", column: .unitPrice, sort: $sort, alignment: .trailing)
          .frame(width: 110, alignment: .trailing)
        SortableTableHeader(title: "Total", column: .total, sort: $sort, defaultDirection: .descending, alignment: .trailing)
          .frame(width: 120, alignment: .trailing)
        SortableTableHeader(title: "Source", column: .source, sort: $sort)
          .frame(width: 80, alignment: .leading)
      }
      .appFont(.caption.bold())
      .foregroundStyle(DesignTokens.textSecondary)
      ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 4) {
          ForEach(
            ManufacturingOpportunityMaterialCostSort.sorted(
              lines,
              by: sort.column,
              ascending: sort.direction == .ascending
            )
          ) { line in
            HStack(spacing: DesignTokens.spacingSM) {
              EVEItemText(
                value: line.name,
                typeID: line.typeID,
                font: .caption,
                lineLimit: 1,
                iconSize: 16
              )
              .frame(width: 230, alignment: .leading)
              Text(verbatim: formatInteger(line.quantity))
                .frame(width: 80, alignment: .trailing)
              Text(verbatim: formatISK(line.unitPrice))
                .frame(width: 110, alignment: .trailing)
              Text(verbatim: formatISK(line.total))
                .frame(width: 120, alignment: .trailing)
              Group {
                if line.purchaseLocationNames.isEmpty {
                  Text(line.isBuilt ? "Built" : "Bought")
                } else {
                  // Purchase locations of the Planner (29.11.2026): the
                  // short name, the full names in the tooltip.
                  Text(
                    verbatim: line.purchaseLocationNames
                      .map(OpportunityPurchaseLocationText.shortName)
                      .joined(separator: ", ")
                  )
                  .help(
                    AppLocalization.format(
                      "Bought at %@",
                      line.purchaseLocationNames.joined(separator: ", ")
                    )
                  )
                }
              }
              .lineLimit(1)
              .foregroundStyle(line.isBuilt ? DesignTokens.accent : DesignTokens.textSecondary)
              .frame(width: 80, alignment: .leading)
            }
            .appFont(.caption.monospacedDigit())
          }
        }
      }
      // Explicit height: inside the popover a flexible scroll view would
      // otherwise collapse when other content competes for space.
      .frame(height: min(CGFloat(max(lines.count, 1)) * 24, 240))
      Divider()
      Text("Shopping list")
        .appFont(.callout.weight(.semibold))
      HStack(spacing: DesignTokens.spacingSM) {
        SortableTableHeader(title: "Group", column: .group, sort: $shoppingSort)
          .frame(width: 170, alignment: .leading)
        SortableTableHeader(title: "Material", column: .material, sort: $shoppingSort)
          .frame(width: 230, alignment: .leading)
        SortableTableHeader(
          title: "Quantity", column: .quantity, sort: $shoppingSort,
          defaultDirection: .descending, alignment: .trailing
        )
        .frame(width: 100, alignment: .trailing)
        SortableTableHeader(
          title: "In stock", column: .inStock, sort: $shoppingSort,
          defaultDirection: .descending, alignment: .trailing
        )
        .frame(width: 100, alignment: .trailing)
      }
      .appFont(.caption.bold())
      .foregroundStyle(DesignTokens.textSecondary)
      ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 4) {
          ForEach(sortedShoppingItems) { item in
            let covered = coveredQuantities[item.typeID, default: 0]
            HStack(spacing: DesignTokens.spacingSM) {
              Text(verbatim: materialGroups[item.typeID] ?? AppLocalization.text("Unclassified"))
                .foregroundStyle(DesignTokens.textSecondary)
                .lineLimit(1)
                .frame(width: 170, alignment: .leading)
              EVEItemText(
                value: item.name,
                typeID: item.typeID,
                font: .caption,
                lineLimit: 1,
                iconSize: 16
              )
              .frame(width: 230, alignment: .leading)
              Text(verbatim: formatInteger(item.quantity))
                .frame(width: 100, alignment: .trailing)
              Text(verbatim: covered > 0 ? formatInteger(covered) : "—")
                .foregroundStyle(covered > 0 ? DesignTokens.negative : DesignTokens.textSecondary)
                .frame(width: 100, alignment: .trailing)
            }
            .appFont(.caption.monospacedDigit())
          }
        }
      }
      .frame(height: min(CGFloat(max(multibuyItems.count, 1)) * 24, 240))
      Divider()
      HStack(alignment: .center, spacing: DesignTokens.spacingSM) {
        VStack(alignment: .leading, spacing: 2) {
          if multibuyItems.isEmpty {
            Text("No material to copy.")
          } else {
            Text(
              verbatim: AppLocalization.format(
                "Multibuy contains the full quantity of %lld material(s), self-built inputs as their raw materials.",
                Int64(multibuyItems.count)
              )
            )
          }
          if !stockCoverage.isEmpty {
            // Red so it is read together with the copy button: the copied
            // list ignores this stock on purpose.
            Text(
              verbatim: AppLocalization.format(
                stockCoverage.count == multibuyItems.count
                  && stockCoverage.allSatisfy(\.isComplete)
                  ? "Your Warehouse already covers all %lld materials (column In stock)."
                  : "Your Warehouse already covers %lld of these materials in part or full (column In stock).",
                Int64(stockCoverage.count)
              )
            )
            .foregroundStyle(DesignTokens.negative)
            .fontWeight(.semibold)
          }
          if shoppingList.unexpandedBuiltInputCount > 0 {
            Text(
              verbatim: AppLocalization.format(
                "%lld self-built input(s) are missing: this scan has no raw materials for them; update the scan.",
                Int64(shoppingList.unexpandedBuiltInputCount)
              )
            )
            .foregroundStyle(DesignTokens.caution)
          }
          if let copyStatus {
            Label(
              copyStatus.message,
              systemImage: copyStatus.succeeded
                ? "checkmark.circle.fill" : "xmark.octagon.fill"
            )
            .foregroundStyle(
              copyStatus.succeeded ? DesignTokens.positive : DesignTokens.negative
            )
          }
        }
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
        Spacer()
        Button {
          copyMultibuy()
        } label: {
          Label("Copy Multibuy", systemImage: "doc.on.doc")
        }
        .buttonStyle(.borderedProminent)
        .disabled(multibuyItems.isEmpty)
        .accessibilityIdentifier("market-opportunities.cost.copy-multibuy")
      }
      if !notes.isEmpty {
        Divider()
        ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
          Text(verbatim: note)
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
        }
      }
    }
    .frame(width: 660, alignment: .leading)
  }

  private func copyMultibuy() {
    let export = EVEMultibuyExport.make(items: sortedShoppingItems)
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    if pasteboard.setString(export.text, forType: .string) {
      copyStatus = (
        AppLocalization.format(
          "%lld item(s) copied for EVE Multibuy.",
          Int64(export.itemCount)
        ),
        true
      )
    } else {
      copyStatus = (
        AppLocalization.text("The shopping list could not be copied to the clipboard."),
        false
      )
    }
  }
}

private struct OpportunityExplanationButton: View {
  let title: LocalizedStringKey
  let explanation: LocalizedStringKey
  let systemImage: String
  let color: Color
  let font: AppFont

  @State private var isExplanationPresented = false

  var body: some View {
    Button {
      isExplanationPresented.toggle()
    } label: {
      HStack(spacing: 4) {
        Text(title)
        Spacer(minLength: DesignTokens.spacingSM)
        Image(systemName: systemImage)
          .accessibilityHidden(true)
      }
      .appFont(font)
      .foregroundStyle(color)
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .help("Click for details")
    .popover(
      isPresented: $isExplanationPresented,
      attachmentAnchor: .rect(.bounds),
      arrowEdge: .bottom
    ) {
      VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
        HStack {
          Text(title)
            .appFont(.headline)
          Spacer()
          Button {
            isExplanationPresented = false
          } label: {
            Image(systemName: "xmark")
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Close explanation")
        }
        Text(explanation)
          .foregroundStyle(DesignTokens.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
          .textSelection(.enabled)
      }
      .padding(DesignTokens.spacingMD)
      .frame(width: 480)
    }
    .accessibilityLabel(Text(title))
    .accessibilityHint("Shows explanatory details.")
  }
}

/// Timeline of one visit of a hub opportunity view for the performance log
/// (GESCHWINDIGKEIT O1): each phase with the time since the view was opened.
/// It only measures and never changes what the view shows.
@MainActor
final class HubOpenMetrics {
  private let started = ContinuousClock.now
  private var projections = 0
  private var loggedFirstTable = false

  static func milliseconds(_ duration: Duration) -> String {
    let components = duration.components
    let value =
      Double(components.seconds) * 1_000
      + Double(components.attoseconds) / 1_000_000_000_000_000
    return String(format: "%.1f ms", value)
  }

  func mark(role: OpportunityHubRole, phase: String, details: String = "") {
    PerformanceLog.event(
      "hub.open",
      "role=\(role.rawValue) phase=\(phase)"
        + " at +\(Self.milliseconds(ContinuousClock.now - started))"
        + (details.isEmpty ? "" : " \(details)")
    )
  }

  /// `main` is `nil` for a projection that was discarded as outdated.
  func markProjection(
    role: OpportunityHubRole,
    rows: Int,
    background: Duration,
    main: Duration?
  ) {
    projections += 1
    mark(
      role: role,
      phase: "projection",
      details: "n=\(projections) rows=\(rows)"
        + " background=\(Self.milliseconds(background))"
        + " main=\(main.map(Self.milliseconds) ?? "discarded")"
    )
  }

  /// Logs once, at the first evaluation that has a table to show.
  func markFirstTable(role: OpportunityHubRole, rows: Int?) {
    guard !loggedFirstTable, let rows else { return }
    loggedFirstTable = true
    mark(
      role: role,
      phase: "first-table",
      details: "rows=\(rows) projections=\(projections)"
    )
  }
}

struct StoredPlanSnapshotPayload: Hashable, Sendable {
  let id: UUID
  let encodedSnapshot: Data
}

struct PreparedPlanReservations: Sendable {
  let source: [StoredPlanSnapshotPayload]
  let allocations: [StockAllocation]
  let blueprintReservations: [BlueprintRunReservation]
  let quantities: [Int64: Int64]
  let invalidSnapshotCount: Int

  static let empty = PreparedPlanReservations(
    source: [],
    allocations: [],
    blueprintReservations: [],
    quantities: [:],
    invalidSnapshotCount: 0
  )
}

enum StoredPlanReservationProjection {
  static func prepare(
    payloads: [StoredPlanSnapshotPayload]
  ) async -> PreparedPlanReservations {
    await Task.detached(priority: .userInitiated) {
      var allocations: [StockAllocation] = []
      var blueprintReservations: [BlueprintRunReservation] = []
      var invalidSnapshotCount = 0
      for payload in payloads {
        guard
          let plan = try? JSONDecoder().decode(
            IndustryPlanSnapshot.self,
            from: payload.encodedSnapshot
          )
        else {
          invalidSnapshotCount += 1
          continue
        }
        allocations.append(
          contentsOf: plan.stockAllocations.filter {
            $0.source.kind == .warehouse || $0.source.kind == .assetSnapshot
          }
        )
        blueprintReservations.append(
          contentsOf: plan.blueprintSupplyPlans?.flatMap(\.reservations) ?? []
        )
      }
      let quantities = allocations.reduce(into: [Int64: Int64]()) {
        result, allocation in
        result[allocation.typeID] = AssetWarehouse.saturatedAdd(
          result[allocation.typeID, default: 0],
          max(0, allocation.quantity)
        )
      }
      return PreparedPlanReservations(
        source: payloads,
        allocations: allocations,
        blueprintReservations: blueprintReservations,
        quantities: quantities,
        invalidSnapshotCount: invalidSnapshotCount
      )
    }.value
  }
}

private struct ManufacturingOpportunityCandidateProjectionTrigger: Hashable {
  let snapshotID: UUID?
  let requestedWarehouseIdentity: String
  let preparedWarehouseIdentity: String?
  let reservationRevision: Int
  let stockTargetIdentity: [String]
  let searchText: String
  let selectedCategory: String
  let selectedGroup: String
  let favoritesOnly: Bool
  let favoriteIDs: [Int64]
  let productFamilies: [String]
  let productionClasses: [String]
  let valueFilter: String
  let includesCorporationHangars: Bool
  let buildsIntermediates: Bool
  let blueprintOfferRevision: UUID
  let blueprintOwnershipRevision: UUID
  let sortColumn: String
  let sortDirection: String
  let contractReferenceID: UUID?
  let contractFeeRate: Double?
  let loyaltyStoreCatalogID: UUID?
  let inventionRevision: UUID
  let loyaltyStoreOfferIdentity: [String]
}

private struct ManufacturingOpportunityCandidateProjectionInput: Sendable {
  let snapshot: ManufacturingOpportunitySnapshot
  let factualWarehouseQuantities: [Int64: Int64]
  let protectedQuantities: [Int64: Int64]
  let reservedQuantities: [Int64: Int64]
  let warehouseIsAvailable: Bool
  let favorites: Set<Int64>
  let productFamilies: Set<ManufacturingOpportunityProductFamily>
  let productionClasses: Set<ManufacturingOpportunityProductionClass>
  let searchText: String
  let selectedCategory: String
  let selectedGroup: String
  let favoritesOnly: Bool
  let buildsIntermediates: Bool
  let valueFilter: ManufacturingOpportunityValueFilter
  let costSheet: ManufacturingOpportunityCostSheet
  let sort: ManufacturingOpportunitySortDescriptor
  let contract: ManufacturingOpportunityContractContext
}

private struct PreparedManufacturingOpportunityCandidates {
  let trigger: ManufacturingOpportunityCandidateProjectionTrigger
  let candidates: [ManufacturingOpportunityCandidate]
}

private enum ManufacturingOpportunityCandidateProjection {
  static func prepare(
    input: ManufacturingOpportunityCandidateProjectionInput
  ) async -> [ManufacturingOpportunityCandidate] {
    let task: Task<[ManufacturingOpportunityCandidate], Never> = Task.detached(
      priority: .userInitiated
    ) {
      let searchQuery = ManufacturingOpportunitySearchPolicy.effectiveQuery(
        input.searchText
      )
      var candidates: [ManufacturingOpportunityCandidate] = []
      candidates.reserveCapacity(input.snapshot.rows.count)
      for scannedRow in input.snapshot.rows {
        guard !Task.isCancelled else { return [] }
        guard
          ManufacturingOpportunitySearchPolicy.accepts(
            effectiveQuery: searchQuery,
            productName: scannedRow.productName,
            groupName: scannedRow.groupName,
            categoryName: scannedRow.categoryName
          ),
          input.selectedCategory.isEmpty
            || scannedRow.categoryName == input.selectedCategory,
          input.selectedGroup.isEmpty || scannedRow.groupName == input.selectedGroup,
          !input.favoritesOnly || input.favorites.contains(scannedRow.productTypeID),
          ManufacturingOpportunityCatalogFilter.accepts(
            activityKind: scannedRow.effectiveActivityKind,
            categoryName: scannedRow.categoryName,
            groupName: scannedRow.groupName,
            metaGroupID: scannedRow.metaGroupID,
            techLevel: scannedRow.techLevel,
            productFamilies: input.productFamilies,
            productionClasses: input.productionClasses
          )
        else { continue }
        // Self-built inputs replace their purchase quotes before the Blueprint
        // source sets ME/TE and stock, logistics and costs are projected.
        guard
          let scenario = ManufacturingOpportunityScenarioProjector.scenario(
            for: ManufacturingOpportunityComponentBuildPolicy.applying(
              scannedRow,
              buildsIntermediates: input.buildsIntermediates
            ),
            contract: input.contract
          )
        else { continue }
        let row = scenario.row
        let procurement = ManufacturingOpportunityScenarioProjector.procurement(
          for: row,
          factualWarehouseQuantities: input.factualWarehouseQuantities,
          protectedQuantities: input.protectedQuantities,
          reservedQuantities: input.reservedQuantities
        )
        let logistics = ManufacturingOpportunityScenarioProjector.logistics(
          for: row,
          procurement: procurement,
          configuration: input.snapshot.logisticsConfiguration,
          mainHub: input.snapshot.mainHub,
          warehouseIsAvailable: input.warehouseIsAvailable,
          route: input.snapshot.saleRoute(for: row),
          purchaseSources: input.snapshot.purchaseSources
        )
        let costs = ManufacturingOpportunityScenarioProjector.costs(
          for: row,
          sheet: input.costSheet,
          logistics: logistics,
          contract: input.contract,
          acquisition: scenario.acquisition
        )
        guard input.valueFilter.accepts(costs) else { continue }
        candidates.append(
          ManufacturingOpportunityCandidate(
            row: row,
            costs: costs,
            purchaseCashRequirement: procurement.purchaseCashRequirement
          )
        )
      }
      return candidates.sorted {
        input.sort.orderedBefore(
          lhs: $0.row,
          lhsCosts: $0.costs,
          rhs: $1.row,
          rhsCosts: $1.costs
        )
      }
    }
    return await withTaskCancellationHandler {
      await task.value
    } onCancel: {
      task.cancel()
    }
  }

}

private struct ManufacturingOpportunityCandidate: Identifiable, Sendable {
  var id: Int64 { row.id }
  let row: ManufacturingOpportunityRow
  let costs: ManufacturingOpportunityCostProjection
  let purchaseCashRequirement: Double?
}

private enum OpportunityEfficiencyKind {
  case material
  case time
}

private enum OpportunityLowerTab: String, CaseIterable, Identifiable {
  case mainHub
  case shopping
  case costs

  var id: Self { self }

  var title: LocalizedStringKey {
    switch self {
    case .mainHub: "Main Hub"
    case .shopping: "Shopping List"
    case .costs: "Cost details"
    }
  }
}

extension ManufacturingOpportunityProductFamily {
  var title: LocalizedStringKey {
    switch self {
    case .ships: "Ships"
    case .modules: "Modules"
    case .charges: "Charges"
    case .drones: "Drones"
    case .rigs: "Rigs"
    case .structures: "Structures"
    case .reactions: "Reactions"
    case .boosters: "Boosters"
    case .implants: "Implants"
    case .components: "Components"
    case .deployables: "Deployables"
    case .other: "Other"
    }
  }
}

extension ManufacturingOpportunityProductionClass {
  var title: LocalizedStringKey {
    switch self {
    case .techI: "Tech I"
    case .techII: "Tech II"
    case .techIII: "Tech III"
    case .faction: "Faction"
    case .storyline: "Storyline"
    case .other: "Other / unclassified"
    }
  }
}

extension ProductionTreeBlueprintAction {
  fileprivate var requiresExplicitCost: Bool {
    switch self {
    case .useOwnedBPC, .useOwnedBPO, .copyOwnedBPO, .invent,
      .manualExternalBPC,
      .buyContractBPO, .buyMarketBPO, .buyLoyaltyStoreBPC:
      true
    case .buyContractBPC, .useOwnedBPCWithContracts, .useOwnedReactionFormula,
      .unavailable, .unresolved:
      false
    }
  }
}

enum ManufacturingOpportunityValueFilter: String, CaseIterable,
  Identifiable, Sendable
{
  case all, positive, negative, unavailable
  var id: Self { self }
  var title: LocalizedStringKey {
    switch self {
    case .all: "All values"
    case .positive: "Positive"
    case .negative: "Negative"
    case .unavailable: "Unavailable"
    }
  }
  func accepts(_ costs: ManufacturingOpportunityCostProjection) -> Bool {
    switch self {
    case .all: true
    case .positive: costs.profit.map { $0 > 0 } == true
    case .negative: costs.profit.map { $0 < 0 } == true
    case .unavailable: costs.profit == nil
    }
  }
}

/// Presents Main-Hub wording for another opportunity hub (P5). Only texts
/// about the sale market are adapted; material purchases stay at the Main Hub.
enum OpportunityHubText {
  static let saleWarningCodes: Set<String> = [
    "manufacturing-opportunity.product-sell-order-unavailable",
    "manufacturing-opportunity.observed-demand-lower-bound",
    "manufacturing-opportunity.observed-demand-needs-baseline",
  ]

  static func adapt(_ text: String, for role: OpportunityHubRole) -> String {
    let replacement: (spaced: String, hyphenated: String)
    switch role {
    case .main: return text
    case .home: replacement = ("Home Hub", "Home-Hub")
    case .coalition: replacement = ("Coalition Hub", "Coalition-Hub")
    }
    return
      text
      .replacingOccurrences(of: "Main Hub", with: replacement.spaced)
      .replacingOccurrences(of: "Main-Hub", with: replacement.hyphenated)
  }
}

/// Sale side of a Hub opportunity row for the cost popover (owner decision
/// 29.11.2026): every product is listed as a sell order at the shown hub, so
/// sales tax and broker fee are deducted from the gross revenue before the
/// total cost. Price changes of the order are named but not charged.
struct OpportunityMarketSaleSummary: Equatable {
  static let noteKey =
    "Every product is listed as a sell order at the Main Hub at the current lowest sell price; there is no direct sale to buy orders. Sales tax and broker fee are charged once at the rates of this hub's Profile. Price changes, which charge a fee again, competition and time to sale are not included."

  let revenueLine: String
  let profitLine: String
  let note: String

  static func make(
    costs: ManufacturingOpportunityCostProjection,
    role: OpportunityHubRole
  ) -> OpportunityMarketSaleSummary {
    OpportunityMarketSaleSummary(
      revenueLine: AppLocalization.format(
        "Revenue %@ − sales tax %@ − broker fee %@ = net revenue %@",
        OpportunityValueFormat.isk(costs.grossRevenue),
        OpportunityValueFormat.isk(costs.salesTax),
        OpportunityValueFormat.isk(costs.brokerFee),
        OpportunityValueFormat.isk(costs.netRevenue)
      ),
      profitLine: AppLocalization.format(
        "Net revenue %@ − total cost %@ = profit %@",
        OpportunityValueFormat.isk(costs.netRevenue),
        OpportunityValueFormat.isk(costs.totalCost),
        OpportunityValueFormat.signedISK(costs.profit)
      ),
      note: OpportunityHubText.adapt(AppLocalization.text(noteKey), for: role)
    )
  }
}

/// Cost inputs shared by the Hub opportunities and the stock sale
/// comparison, so both price new production identically.
enum OpportunityCostInputs {
  /// The Blueprint share follows own Blueprints at the production location
  /// and otherwise the cheapest acquisition; it has no switch
  /// (owner decision 29.11.2026).
  static let costSheet = ManufacturingOpportunityCostSheet(
    includesInstallation: true,
    includesSalesTax: true,
    includesBrokerFee: true,
    includesHauling: false,
    haulingCostPerBatch: nil
  )

  /// Wallet balances by character name for the Loyalty Store affordability.
  static func walletISKByCharacterName(
    _ characters: [StoredCharacter]
  ) -> [String: Double] {
    var result: [String: Double] = [:]
    for character in characters {
      guard let data = character.walletBalanceSnapshot,
        let balance = try? JSONDecoder().decode(Sourced<Double>.self, from: data),
        let value = balance.value, value.isFinite
      else { continue }
      result[character.characterName] = value
    }
    return result
  }

  static func parseNonnegativeISK(_ text: String) -> Double? {
    let locale = AppLocalization.currentLanguage.locale
    let groupingSeparator = locale.groupingSeparator ?? ","
    let decimalSeparator = locale.decimalSeparator ?? "."
    let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
      .replacingOccurrences(of: " ", with: "")
      .replacingOccurrences(of: "\u{00A0}", with: "")
      .replacingOccurrences(of: groupingSeparator, with: "")
      .replacingOccurrences(of: decimalSeparator, with: ".")
    guard !normalized.isEmpty,
      let value = Double(normalized),
      value.isFinite,
      value >= 0
    else { return nil }
    return value
  }
}

/// Reloads opportunity contract prices for a new analysis or region scope.
private struct LoyaltyStoreOfferTrigger: Equatable {
  let analysisID: UUID?
  let catalogID: UUID?
  let loyaltyPoints: CharacterLoyaltyPointsSnapshot?
  let wallets: [String: Double]
}

private struct ContractReferenceTrigger: Equatable {
  let analysisID: UUID?
  let regionScope: Set<Int64>?
  let loyaltyStoreCatalogID: UUID?
}

// MARK: - Shared Main-Hub opportunity inputs (view and Dashboard Top 5, plan DB2)

/// Persisted filter and cost settings of the Main-Hub opportunity view, read
/// with the same keys, defaults and decoding as its `@AppStorage` values.
struct ManufacturingOpportunityStoredSettings: Hashable, Sendable {
  var minimumAverageDailyDemand = 0
  var favoriteIDs: Set<Int64> = []
  var productFamilies = Set(ManufacturingOpportunityProductFamily.allCases)
  var productionClasses = Set(ManufacturingOpportunityProductionClass.allCases)
  var includeCorporationHangars = false
  var buildsIntermediates = true
  var maximumMaterialPurchaseISKText = ""
  var searchText = ""
  var selectedCategory = ""
  var selectedGroup = ""
  var favoritesOnly = false
  var valueFilter = ManufacturingOpportunityValueFilter.all
  var minimumResult = ManufacturingOpportunityMinimumResultFilter.disabled
  var blueprintAvailability = ManufacturingOpportunityBlueprintAvailabilityFilter.all

  /// Main-Hub values; a missing or unreadable key keeps the view's default.
  static func mainHub(from store: UserDefaults) -> Self {
    typealias Key = ManufacturingOpportunitySettingKey
    var settings = Self()
    if let value = store.object(forKey: Key.minimumAverageDailyDemand) as? Int {
      settings.minimumAverageDailyDemand = max(0, value)
    }
    settings.favoriteIDs = decodeFavoriteIDs(
      store.string(forKey: Key.favoriteTypeIDs) ?? "[]"
    )
    if let rawValues = decodeRawValues(store.string(forKey: Key.productFamilies) ?? "") {
      settings.productFamilies = Set(
        rawValues.compactMap(ManufacturingOpportunityProductFamily.init)
      )
    }
    if let rawValues = decodeRawValues(
      store.string(forKey: Key.productionClasses) ?? ""
    ) {
      settings.productionClasses = Set(
        rawValues.compactMap(ManufacturingOpportunityProductionClass.init)
      )
    }
    func bool(_ key: String, _ fallback: Bool) -> Bool {
      store.object(forKey: key) as? Bool ?? fallback
    }
    func string(_ key: String) -> String { store.string(forKey: key) ?? "" }
    settings.includeCorporationHangars = bool(Key.includeCorporationHangars, false)
    settings.buildsIntermediates = bool(Key.buildsIntermediates, true)
    settings.maximumMaterialPurchaseISKText = string(Key.maximumMaterialPurchaseISK)
    settings.searchText = string(Key.searchText)
    settings.selectedCategory = string(Key.category)
    settings.selectedGroup = string(Key.group)
    settings.favoritesOnly = bool(Key.favoritesOnly, false)
    settings.valueFilter =
      store.string(forKey: Key.valueFilter)
      .flatMap(ManufacturingOpportunityValueFilter.init(rawValue:)) ?? .all
    func number(_ key: String) -> Double {
      (store.object(forKey: key) as? NSNumber)?.doubleValue ?? 0
    }
    settings.minimumResult = ManufacturingOpportunityMinimumResultFilter(
      minimumReturnOnInvestmentPercent: number(Key.minimumReturnOnInvestmentPercent),
      minimumISKPerHour: number(Key.minimumISKPerHour),
      profitMetric: store.string(forKey: Key.profitThresholdMetric)
        .flatMap(ManufacturingOpportunityProfitThresholdMetric.init(rawValue:))
        ?? .profit,
      minimumProfit: number(Key.minimumProfit)
    )
    settings.blueprintAvailability =
      store.string(forKey: Key.blueprintAvailability)
      .flatMap(ManufacturingOpportunityBlueprintAvailabilityFilter.init(rawValue:))
      ?? .all
    return settings
  }

  static func decodeFavoriteIDs(_ encoded: String) -> Set<Int64> {
    guard let data = encoded.data(using: .utf8),
      let values = try? JSONDecoder().decode([Int64].self, from: data)
    else { return [] }
    return Set(values)
  }

  /// `nil` keeps the default selection (nothing stored yet).
  static func decodeRawValues(_ encoded: String) -> [String]? {
    guard !encoded.isEmpty, let data = encoded.data(using: .utf8) else {
      return nil
    }
    return try? JSONDecoder().decode([String].self, from: data)
  }

  /// A stored category or group that the shown scan no longer contains
  /// filters nothing; the view discards it in the same case.
  static func effectiveCatalogChoice(_ stored: String, available: Set<String>) -> String {
    stored.isEmpty || available.contains(stored) ? stored : ""
  }

  var costSheet: ManufacturingOpportunityCostSheet {
    OpportunityCostInputs.costSheet
  }

  var maximumMaterialPurchaseISK: Double? {
    OpportunityCostInputs.parseNonnegativeISK(maximumMaterialPurchaseISKText)
  }
}

/// Warehouse, stock-target and plan inputs of the opportunity projection.
@MainActor
enum OpportunityWarehouseInputs {
  static func payloads(
    characters: [StoredCharacter],
    includeCorporationHangars: Bool
  ) -> [StoredAssetSnapshotPayload] {
    var payloads = characters.compactMap { character in
      character.assetSnapshot.map {
        StoredAssetSnapshotPayload(
          ownerID: character.characterID,
          ownerName: character.characterName,
          ownerKind: .character,
          encodedSnapshot: $0
        )
      }
    }
    if includeCorporationHangars {
      payloads.append(
        contentsOf: characters.compactMap { character in
          guard let corporationID = character.corporationID,
            let snapshot = character.corporationAssetSnapshot
          else { return nil }
          return StoredAssetSnapshotPayload(
            ownerID: corporationID,
            ownerName: character.corporationName
              ?? "Unknown corporation".localizedUI,
            ownerKind: .corporation,
            encodedSnapshot: snapshot
          )
        }
      )
    }
    return payloads
  }

  static func identity(
    characters: [StoredCharacter],
    includeCorporationHangars: Bool,
    scope: ProductionWarehouseScope
  ) -> String {
    let charactersIdentity = characters.map { character -> String in
      let components: [String] = [
        String(character.characterID),
        character.characterName,
        String(character.assetSnapshot?.count ?? 0),
        String(character.corporationID ?? 0),
        String(character.corporationAssetSnapshot?.count ?? 0),
        String(character.lastSyncAt?.timeIntervalSince1970 ?? 0),
      ]
      return components.joined(separator: ":")
    }.joined(separator: "|")
    let productionIdentity =
      scope.locations.map {
        "\($0.locationID):\($0.activities.map(\.rawValue).sorted().joined(separator: ","))"
      }.sorted().joined(separator: "|")
      + "|unresolved:"
      + scope.unresolvedActivities.map(\.rawValue).sorted().joined(separator: ",")
    return "\(includeCorporationHangars)|\(charactersIdentity)|\(productionIdentity)"
  }

  static func hasSnapshot(
    scope: ProductionWarehouseScope,
    prepared: PreparedAssetWarehouse
  ) -> Bool {
    !scope.locationIDs.isEmpty
      && prepared.ownerStatuses.contains(where: \.hasSnapshot)
  }

  static func protectedQuantities(
    _ stockTargets: [StoredStockTarget]
  ) -> [Int64: Int64] {
    Dictionary(
      uniqueKeysWithValues: stockTargets.map {
        ($0.typeID, max(0, $0.targetQuantity))
      }
    )
  }

  static func stockTargetIdentity(_ stockTargets: [StoredStockTarget]) -> [String] {
    stockTargets.map { target in
      "\(target.typeID):\(target.targetQuantity):\(target.updatedAt.timeIntervalSince1970)"
    }.sorted()
  }

  static func planPayloads(
    _ activePlans: [StoredPlan]
  ) -> [StoredPlanSnapshotPayload] {
    activePlans
      .map {
        StoredPlanSnapshotPayload(
          id: $0.id,
          encodedSnapshot: $0.snapshot
        )
      }
      .sorted { $0.id.uuidString < $1.id.uuidString }
  }

  /// Content identity of the active plans for change detection.
  static func planIdentity(_ activePlans: [StoredPlan]) -> Int {
    planPayloads(activePlans).hashValue
  }
}

/// Short label of a purchase location: the part before the first " - ", e.g.
/// "Jita IV" or "UALX-3".
enum OpportunityPurchaseLocationText {
  static func shortName(_ name: String) -> String {
    name.components(separatedBy: " - ").first.map {
      $0.trimmingCharacters(in: .whitespaces)
    }.flatMap { $0.isEmpty ? nil : $0 } ?? name
  }
}

/// The Blueprint cost rule of the opportunity costs, shared by the filter
/// panel and the explanations (owner decision 29.11.2026).
enum OpportunityBlueprintCostText {
  static let missing =
    "Blueprint cost missing: no route covers the runs to acquire, or own BPC runs have no replacement value, so the cost lacks that Blueprint share."
  static let rule =
    "Blueprint cost is automatic: an own BPO or reaction formula at a production location of the Production Profile costs nothing; own BPC runs there count at their replacement value (cheapest BPC contract per run with at least the same ME/TE, otherwise Loyalty Store or invention per run). Blueprints at other locations do not count. The remaining runs are priced with the cheapest route: BPC contracts in the selected contract regions, the Loyalty Store with own LP, the expected invention cost (Tech II/III) or buying a BPO or formula at its full price. The cost cell shows green for an own Blueprint, yellow for an acquired one and red without a source or value. Without a route, Tech II/III, Loyalty Store, Faction and Storyline Blueprints keep cost and profit unavailable; other rows are calculated without a Blueprint share."
}

/// Own Blueprints at the manufacturing locations of the Production Profile
/// for the opportunity costs (owner decision 29.11.2026). The Hub
/// opportunities, the Dashboard Top 5, the Doctrine demand and the stock sale
/// comparison share the index through the runtime.
@MainActor
enum OpportunityBlueprintOwnershipInputs {
  /// Changes whenever an input of the ownership index may have changed:
  /// assets, Blueprint snapshots, production locations or active plans.
  static func trigger(
    runtime: RuntimeState,
    characters: [StoredCharacter],
    activePlans: [StoredPlan]
  ) -> String {
    [
      OpportunityWarehouseInputs.identity(
        characters: characters,
        includeCorporationHangars: storedIncludeCorporationHangars,
        scope: runtime.productionBasis.productionWarehouseScope
      ),
      OpportunityBlueprintSourceInputs.ownedIdentity(characters)
        .joined(separator: "|"),
      activePlans.map {
        "\($0.id.uuidString):\($0.snapshot.count):\($0.priceTimestamp.timeIntervalSince1970)"
      }.sorted().joined(separator: "|"),
    ].joined(separator: "#")
  }

  private static var storedIncludeCorporationHangars: Bool {
    AppDefaults.store.object(
      forKey: ManufacturingOpportunitySettingKey.includeCorporationHangars
    ) as? Bool ?? false
  }

  static func load(
    runtime: RuntimeState,
    characters: [StoredCharacter],
    activePlans: [StoredPlan]
  ) async {
    let includeCorporationHangars = storedIncludeCorporationHangars
    let scope = runtime.productionBasis.productionWarehouseScope
    // The same identity as the Hub view keeps the shared warehouse cache.
    let warehouseIdentity = OpportunityWarehouseInputs.identity(
      characters: characters,
      includeCorporationHangars: includeCorporationHangars,
      scope: scope
    )
    let planPayloads = OpportunityWarehouseInputs.planPayloads(activePlans)
    let key = [
      warehouseIdentity,
      OpportunityBlueprintSourceInputs.ownedIdentity(characters)
        .joined(separator: "|"),
      String(planPayloads.hashValue),
    ].joined(separator: "#")
    guard runtime.opportunityBlueprintOwnershipKey != key else { return }
    let blueprintPayloads = characters.compactMap(\.blueprintSnapshot)
    guard !blueprintPayloads.isEmpty else {
      runtime.storeOpportunityBlueprintOwnership(nil, key: key)
      return
    }
    let prepared = await runtime.prepareAssetWarehouse(
      identity: warehouseIdentity,
      payloads: OpportunityWarehouseInputs.payloads(
        characters: characters,
        includeCorporationHangars: includeCorporationHangars
      )
    )
    guard !Task.isCancelled else { return }
    let reservations = await StoredPlanReservationProjection.prepare(
      payloads: planPayloads
    )
    guard !Task.isCancelled else { return }
    let productionLocationIDs = Set(
      scope.locations.filter { $0.activities.contains(.manufacturing) }
        .map(\.locationID)
    )
    let reactionLocationIDs = Set(
      scope.locations.filter { $0.activities.contains(.reaction) }
        .map(\.locationID)
    )
    let warehouse = prepared.warehouse
    let blueprintReservations = reservations.blueprintReservations
    let ownership = await Task.detached(priority: .utility) {
      let decoder = JSONDecoder()
      let snapshots = blueprintPayloads.compactMap {
        try? decoder.decode(Sourced<[OwnedBlueprintInstance]>.self, from: $0).value
      }
      return ManufacturingOpportunityBlueprintOwnershipIndex.build(
        snapshots: snapshots,
        rootLocationIDByItemID: warehouse.rootLocationsByItemID().mapValues(\.id),
        productionLocationIDs: productionLocationIDs,
        reactionLocationIDs: reactionLocationIDs,
        reservations: blueprintReservations
      )
    }.value
    guard !Task.isCancelled else { return }
    runtime.storeOpportunityBlueprintOwnership(ownership, key: key)
  }
}

/// Contract, Loyalty Store and invention inputs of the opportunity costs.
@MainActor
enum OpportunityAcquisitionInputs {
  static func contractContext(
    runtime: RuntimeState,
    role: OpportunityHubRole,
    loyaltyStoreBlueprintOffers: [Int64: [LoyaltyStoreBlueprintOffer]]
  ) -> ManufacturingOpportunityContractContext {
    ManufacturingOpportunityContractContext(
      references: runtime.opportunityContractReferences,
      contractFeeRate: runtime.publicContractFeeRate(for: role),
      blueprintOffers: runtime.opportunityBlueprintOffers,
      loyaltyStoreBlueprintTypeIDs: runtime.loyaltyStoreOfferedTypeIDSet,
      loyaltyStoreBlueprintOffers: loyaltyStoreBlueprintOffers,
      inventionEstimates: runtime.opportunityInventionEstimates,
      ownedBlueprints: runtime.opportunityBlueprintOwnership,
      originalPrices: originalPrices(runtime: runtime)
    )
  }

  /// Cheapest BPO or reaction formula of every opportunity row at the
  /// Main-Hub market and in the contract regions; buying it is a route at its
  /// full price (owner decision 29.11.2026).
  static func originalPrices(
    runtime: RuntimeState
  ) -> [Int64: ManufacturingOpportunityBlueprintOriginalPrice] {
    let marketPrices = runtime.mainHubMarketState?.value?.pricesByType
    var result: [Int64: ManufacturingOpportunityBlueprintOriginalPrice] = [:]
    for typeID in runtime.opportunityBlueprintOriginalTypeIDs {
      if let price = originalPrice(
        runtime: runtime,
        blueprintTypeID: typeID,
        marketPrice: marketPrices?[typeID]?.bestSellPrice
      ) {
        result[typeID] = price
      }
    }
    return result
  }

  private static func originalPrice(
    runtime: RuntimeState,
    blueprintTypeID: Int64,
    marketPrice: Double?
  ) -> ManufacturingOpportunityBlueprintOriginalPrice? {
    let contract = runtime.opportunityBlueprintOriginalContracts[blueprintTypeID]
    let price = ManufacturingOpportunityBlueprintOriginalPrice(
      marketPrice: marketPrice,
      contractPrice: contract?.contractPrice,
      contractEfficiency: contract?.contractEfficiency
    )
    return price.lowestPrice == nil ? nil : price
  }

  static func loyaltyStoreBlueprintOffers(
    runtime: RuntimeState,
    analysis: ManufacturingOpportunitySnapshot,
    loyaltyPoints: CharacterLoyaltyPointsSnapshot?,
    wallets: [String: Double]
  ) async -> [Int64: [LoyaltyStoreBlueprintOffer]] {
    let catalog = runtime.loyaltyStoreCatalog
    let loyaltyStoreBlueprints = runtime.loyaltyStoreOfferedTypeIDSet
    return await Task.detached(priority: .utility) {
      LoyaltyStoreBlueprintOfferBuilder.build(
        catalog: catalog,
        blueprintTypeIDs: Set(
          analysis.rows.filter {
            ManufacturingOpportunityBlueprintAcquisitionProjector
              .requiresBlueprintCopy(
                row: $0,
                loyaltyStoreBlueprintTypeIDs: loyaltyStoreBlueprints
              )
          }.map(\.blueprintTypeID)
        ),
        characterPoints: loyaltyPoints?.flattened,
        walletISKByCharacterName: wallets
      )
    }.value
  }

  /// Shared by the Hub opportunities, the Dashboard Top 5, the Doctrine
  /// demand and the stock sale comparison, so all request the same type sets
  /// and reuse the runtime cache instead of replacing it.
  static func loadContractReferences(
    runtime: RuntimeState,
    analysis: ManufacturingOpportunitySnapshot
  ) async {
    await runtime.loadOpportunityContractReferences(
      typeIDs: Set(analysis.rows.map(\.productTypeID)),
      // Every manufacturing row acquires the runs its own Blueprints at the
      // production location do not cover (owner decision 29.11.2026).
      blueprintTypeIDs: Set(
        analysis.rows.filter(\.supportsBlueprintEfficiency)
          .map(\.blueprintTypeID)
      ),
      // Blueprint filter: any BPC or BPO contract, reaction formulas included.
      availabilityBlueprintTypeIDs: Set(analysis.rows.map(\.blueprintTypeID))
    )
  }

  static func loadInventionEstimates(
    runtime: RuntimeState,
    analysis: ManufacturingOpportunitySnapshot
  ) async {
    await runtime.loadOpportunityInventionEstimates(
      blueprintTypeIDs: Set(
        analysis.rows.filter(
          ManufacturingOpportunityBlueprintAcquisitionProjector
            .requiresInvention(row:)
        ).map(\.blueprintTypeID)
      )
    )
  }
}

/// Inputs of the Blueprint filter (owner decision 28.11.2026): BPO sell
/// orders of the last Main-Hub scan, own BPOs and BPCs of every character
/// and attributable BPC or BPO contracts.
@MainActor
enum OpportunityBlueprintSourceInputs {
  static func index(
    runtime: RuntimeState,
    analysis: ManufacturingOpportunitySnapshot?,
    ownedBlueprintTypeIDs: Set<Int64>?
  ) -> ManufacturingOpportunityBlueprintSourceIndex {
    let blueprintTypeIDs = Set(analysis?.rows.map(\.blueprintTypeID) ?? [])
    return ManufacturingOpportunityBlueprintSourceIndex(
      marketBlueprintTypeIDs: runtime.mainHubMarketState?.value.map {
        ManufacturingOpportunityBlueprintSourceIndex.marketBlueprintTypeIDs(
          summary: $0,
          blueprintTypeIDs: blueprintTypeIDs
        )
      },
      ownedBlueprintTypeIDs: ownedBlueprintTypeIDs,
      contractBlueprintTypeIDs: runtime.opportunityBlueprintContractTypeIDs
    )
  }

  /// Changes whenever a character's Blueprint snapshot may have changed.
  static func ownedIdentity(_ characters: [StoredCharacter]) -> [String] {
    characters.map {
      "\($0.characterID):\($0.lastSyncAt?.timeIntervalSince1970 ?? 0):\($0.blueprintSnapshot?.count ?? -1)"
    }.sorted()
  }

  /// Decodes the Blueprint snapshots off the main thread; `nil` without any
  /// readable snapshot.
  static func ownedBlueprintTypeIDs(
    _ characters: [StoredCharacter]
  ) async -> Set<Int64>? {
    let payloads = characters.compactMap(\.blueprintSnapshot)
    return await Task.detached(priority: .utility) {
      let decoder = JSONDecoder()
      let snapshots = payloads.compactMap {
        try? decoder.decode(Sourced<[OwnedBlueprintInstance]>.self, from: $0).value
      }
      return ManufacturingOpportunityBlueprintSourceIndex.ownedBlueprintTypeIDs(
        snapshots: snapshots
      )
    }.value
  }
}

extension ManufacturingOpportunityBlueprintAvailabilityFilter {
  var title: LocalizedStringKey {
    switch self {
    case .all: "All blueprints"
    case .available: "Blueprint available"
    case .missing: "Blueprint missing"
    }
  }
}

/// Filters applied after the candidate projection: the value filter, the
/// material budget, the minimum average daily demand, the minimum ROI,
/// ISK per hour and profit, and the Blueprint availability. Shared by the
/// visible opportunity table and the Dashboard Top 5.
enum ManufacturingOpportunityVisibilityFilter {
  static func accepts(
    costs: ManufacturingOpportunityCostProjection,
    purchaseCashRequirement: Double?,
    averageDailyDemand: Int64?,
    valueFilter: ManufacturingOpportunityValueFilter,
    maximumMaterialPurchaseISK: Double?,
    minimumAverageDailyDemand: Int64,
    minimumResult: ManufacturingOpportunityMinimumResultFilter = .disabled,
    dailyProfitPotential: @autoclosure () -> Double? = nil,
    blueprintFilter: ManufacturingOpportunityBlueprintAvailabilityFilter = .all,
    blueprintAvailability: @autoclosure () -> ManufacturingOpportunityBlueprintAvailability =
      .unknown(notLoaded: .all)
  ) -> Bool {
    (blueprintFilter == .all || blueprintFilter.accepts(blueprintAvailability()))
      && valueFilter.accepts(costs)
      && ManufacturingOpportunityBudgetFilter.accepts(
        maximumMaterialPurchaseISK: maximumMaterialPurchaseISK,
        purchaseCashRequirement: purchaseCashRequirement
      )
      && ManufacturingOpportunityAverageDemandFilter.accepts(
        minimumAverageDailyDemand: minimumAverageDailyDemand,
        averageDailyDemand: averageDailyDemand
      )
      && minimumResult.accepts(
        costs: costs,
        dailyProfitPotential: dailyProfitPotential()
      )
  }
}

/// One row of the Dashboard panel "Main Hub opportunities · Top 5".
struct MainHubOpportunityTopRow: Identifiable, Equatable, Sendable {
  let productTypeID: Int64
  let productName: String
  let returnOnInvestment: Double?
  /// Market profit of the row ("Profit" column of the view).
  let profit: Double?

  var id: Int64 { productTypeID }
}

enum MainHubOpportunityTopColumn: Hashable, Sendable {
  case product
  case returnOnInvestment
  case profit
}

/// Selection and ordering of the Dashboard Top 5 (plan DB2).
enum MainHubOpportunityTopSelection {
  static let limit = 5

  /// The visible rows with the highest finite ROI; rows without ROI are left
  /// out, equal ROI keeps the lower product type ID first.
  static func top(
    _ rows: [MainHubOpportunityTopRow],
    limit: Int = limit
  ) -> [MainHubOpportunityTopRow] {
    Array(
      rows
        .filter { $0.returnOnInvestment?.isFinite == true }
        .sorted {
          let lhs = $0.returnOnInvestment ?? 0
          let rhs = $1.returnOnInvestment ?? 0
          if lhs != rhs { return lhs > rhs }
          return $0.productTypeID < $1.productTypeID
        }
        .prefix(max(0, limit))
    )
  }

  /// Header sorting of the five selected rows. Missing values follow known
  /// values ascending and precede them descending; the product type ID is
  /// the final tie-breaker.
  static func sorted(
    _ rows: [MainHubOpportunityTopRow],
    by sort: AppTableSortDescriptor<MainHubOpportunityTopColumn>
  ) -> [MainHubOpportunityTopRow] {
    func optional(_ lhs: Double?, _ rhs: Double?) -> Bool? {
      switch (lhs, rhs) {
      case (let l?, let r?): l == r ? nil : sort.direction.orders(l, before: r)
      case (.some, nil): sort.direction == .ascending
      case (nil, .some): sort.direction == .descending
      case (nil, nil): nil
      }
    }
    return rows.sorted { lhs, rhs in
      let ordered: Bool?
      switch sort.column {
      case .product:
        let comparison = lhs.productName.localizedCaseInsensitiveCompare(
          rhs.productName
        )
        ordered =
          comparison == .orderedSame
          ? nil
          : (sort.direction == .ascending) == (comparison == .orderedAscending)
      case .returnOnInvestment:
        ordered = optional(lhs.returnOnInvestment, rhs.returnOnInvestment)
      case .profit:
        ordered = optional(lhs.profit, rhs.profit)
      }
      return ordered ?? (lhs.productTypeID < rhs.productTypeID)
    }
  }
}

/// Result of the Dashboard Top 5 for one Main-Hub scan.
struct MainHubOpportunityTopFive: Equatable, Sendable {
  let analysisID: UUID
  let hubName: String
  let marketCapturedAt: Date
  /// Rows that pass every filter of the view, with or without ROI.
  let visibleCount: Int
  let rows: [MainHubOpportunityTopRow]
}

/// Runs the opportunity view's projection with its stored Main-Hub settings
/// and returns the Top 5 by ROI. Row-level Runs, ME and TE changed in the view
/// for one session are not stored and therefore not applied here.
@MainActor
enum MainHubOpportunityTopFiveProjection {
  static func prepare(
    runtime: RuntimeState,
    snapshot: ManufacturingOpportunitySnapshot,
    characters: [StoredCharacter],
    stockTargets: [StoredStockTarget],
    activePlans: [StoredPlan],
    settings: ManufacturingOpportunityStoredSettings
  ) async -> MainHubOpportunityTopFive? {
    let scope = runtime.productionBasis.productionWarehouseScope
    let identity = OpportunityWarehouseInputs.identity(
      characters: characters,
      includeCorporationHangars: settings.includeCorporationHangars,
      scope: scope
    )
    let preparedAssets = await runtime.prepareAssetWarehouse(
      identity: identity,
      payloads: OpportunityWarehouseInputs.payloads(
        characters: characters,
        includeCorporationHangars: settings.includeCorporationHangars
      )
    )
    guard !Task.isCancelled else { return nil }
    let warehouse = await runtime.prepareProductionWarehouse(from: preparedAssets)
    guard !Task.isCancelled else { return nil }
    let reservations = await StoredPlanReservationProjection.prepare(
      payloads: OpportunityWarehouseInputs.planPayloads(activePlans)
    )
    guard !Task.isCancelled else { return nil }
    await OpportunityBlueprintOwnershipInputs.load(
      runtime: runtime,
      characters: characters,
      activePlans: activePlans
    )
    guard !Task.isCancelled else { return nil }
    let loyaltyOffers = await OpportunityAcquisitionInputs
      .loyaltyStoreBlueprintOffers(
        runtime: runtime,
        analysis: snapshot,
        loyaltyPoints: runtime.characterLoyaltyPoints,
        wallets: OpportunityCostInputs.walletISKByCharacterName(characters)
      )
    guard !Task.isCancelled else { return nil }
    let input = ManufacturingOpportunityCandidateProjectionInput(
      snapshot: snapshot,
      factualWarehouseQuantities: warehouse.factualQuantities,
      protectedQuantities: OpportunityWarehouseInputs.protectedQuantities(stockTargets),
      reservedQuantities: reservations.quantities,
      warehouseIsAvailable: OpportunityWarehouseInputs.hasSnapshot(
        scope: scope,
        prepared: warehouse
      ),
      favorites: settings.favoriteIDs,
      productFamilies: settings.productFamilies,
      productionClasses: settings.productionClasses,
      searchText: settings.searchText,
      selectedCategory: ManufacturingOpportunityStoredSettings.effectiveCatalogChoice(
        settings.selectedCategory,
        available: Set(snapshot.rows.map(\.categoryName))
      ),
      selectedGroup: ManufacturingOpportunityStoredSettings.effectiveCatalogChoice(
        settings.selectedGroup,
        available: Set(snapshot.rows.map(\.groupName))
      ),
      favoritesOnly: settings.favoritesOnly,
      buildsIntermediates: settings.buildsIntermediates,
      valueFilter: settings.valueFilter,
      costSheet: settings.costSheet,
      sort: ManufacturingOpportunitySortDescriptor(
        column: .roi,
        direction: .descending
      ),
      contract: OpportunityAcquisitionInputs.contractContext(
        runtime: runtime,
        role: .main,
        loyaltyStoreBlueprintOffers: loyaltyOffers
      )
    )
    let candidates = await ManufacturingOpportunityCandidateProjection.prepare(
      input: input
    )
    guard !Task.isCancelled else { return nil }
    let maximumPurchase = settings.maximumMaterialPurchaseISK
    let minimumDemand = Int64(settings.minimumAverageDailyDemand)
    let blueprintSources: ManufacturingOpportunityBlueprintSourceIndex
    if settings.blueprintAvailability == .all {
      blueprintSources = .unloaded
    } else {
      let owned = await OpportunityBlueprintSourceInputs.ownedBlueprintTypeIDs(
        characters
      )
      guard !Task.isCancelled else { return nil }
      blueprintSources = OpportunityBlueprintSourceInputs.index(
        runtime: runtime,
        analysis: snapshot,
        ownedBlueprintTypeIDs: owned
      )
    }
    let visible = candidates.filter {
      ManufacturingOpportunityVisibilityFilter.accepts(
        costs: $0.costs,
        purchaseCashRequirement: $0.purchaseCashRequirement,
        averageDailyDemand: $0.row.averageDailyDemand,
        valueFilter: settings.valueFilter,
        maximumMaterialPurchaseISK: maximumPurchase,
        minimumAverageDailyDemand: minimumDemand,
        minimumResult: settings.minimumResult,
        dailyProfitPotential:
          ManufacturingOpportunityScenarioProjector.dailyProfitPotential(
            for: $0.row,
            costs: $0.costs
          ),
        blueprintFilter: settings.blueprintAvailability,
        blueprintAvailability: blueprintSources.availability(
          blueprintTypeID: $0.row.blueprintTypeID
        )
      )
    }
    return MainHubOpportunityTopFive(
      analysisID: snapshot.id,
      hubName: snapshot.mainHub.name,
      marketCapturedAt: snapshot.marketSource.capturedAt,
      visibleCount: visible.count,
      rows: MainHubOpportunityTopSelection.top(
        visible.map {
          MainHubOpportunityTopRow(
            productTypeID: $0.row.productTypeID,
            productName: $0.row.productName,
            returnOnInvestment: $0.costs.returnOnInvestment,
            profit: $0.costs.profit
          )
        }
      )
    )
  }
}

/// Value formats of the opportunity table, shared with the Dashboard Top 5.
enum OpportunityValueFormat {
  static func isk(_ value: Double?) -> String {
    guard let value, value.isFinite else { return "—" }
    return value.formatted(
      .currency(code: "ISK")
        .locale(AppLocalization.currentLanguage.locale)
        .grouping(.automatic)
        .precision(.fractionLength(0))
    )
  }

  static func signedISK(_ value: Double?) -> String {
    guard let value, value.isFinite else { return "—" }
    let formatted = isk(abs(value))
    return value > 0 ? "+\(formatted)" : value < 0 ? "−\(formatted)" : formatted
  }

  static func percent(_ value: Double?) -> String {
    value?.formatted(
      .percent
        .locale(AppLocalization.currentLanguage.locale)
        .grouping(.automatic)
        .precision(.fractionLength(1))
    ) ?? "—"
  }
}

/// Inputs whose change makes the Dashboard Top 5 recompute; mirrors the
/// candidate trigger of the opportunity view.
struct MainHubOpportunityTopFiveTrigger: Equatable {
  let analysisID: UUID?
  let settings: ManufacturingOpportunityStoredSettings
  let warehouseIdentity: String
  let stockTargetIdentity: [String]
  let planIdentity: [String]
  let contractReferenceID: UUID?
  let contractFeeRate: Double?
  let blueprintOfferRevision: UUID
  let loyaltyStoreCatalogID: UUID?
  let loyaltyPoints: CharacterLoyaltyPointsSnapshot?
  let wallets: [String: Double]
  let inventionRevision: UUID
  /// Own Blueprints for the Blueprint cost (owner decision 29.11.2026).
  let blueprintOwnershipIdentity: [String]
  /// Own Blueprints and Main-Hub market for the Blueprint filter.
  let blueprintSourceIdentity: [String]
  let mainHubMarketCapturedAt: Date?

  @MainActor
  static func current(
    runtime: RuntimeState,
    characters: [StoredCharacter],
    stockTargets: [StoredStockTarget],
    activePlans: [StoredPlan],
    settings: ManufacturingOpportunityStoredSettings
  ) -> Self {
    Self(
      analysisID: runtime.manufacturingOpportunityAnalysis?.id,
      settings: settings,
      warehouseIdentity: OpportunityWarehouseInputs.identity(
        characters: characters,
        includeCorporationHangars: settings.includeCorporationHangars,
        scope: runtime.productionBasis.productionWarehouseScope
      ),
      stockTargetIdentity: OpportunityWarehouseInputs.stockTargetIdentity(
        stockTargets
      ),
      planIdentity: activePlans.map {
        "\($0.id.uuidString):\($0.snapshot.count):\($0.priceTimestamp.timeIntervalSince1970)"
      }.sorted(),
      contractReferenceID: runtime.opportunityContractReferences?.id,
      contractFeeRate: runtime.publicContractFeeRate(for: .main),
      blueprintOfferRevision: runtime.opportunityBlueprintOfferRevision,
      loyaltyStoreCatalogID: runtime.loyaltyStoreCatalog?.id,
      loyaltyPoints: runtime.characterLoyaltyPoints,
      wallets: OpportunityCostInputs.walletISKByCharacterName(characters),
      inventionRevision: runtime.opportunityInventionRevision,
      blueprintOwnershipIdentity: OpportunityBlueprintSourceInputs.ownedIdentity(characters),
      blueprintSourceIdentity: settings.blueprintAvailability == .all
        ? [] : OpportunityBlueprintSourceInputs.ownedIdentity(characters),
      mainHubMarketCapturedAt: settings.blueprintAvailability == .all
        ? nil : runtime.mainHubMarketState?.value?.capturedAt
    )
  }
}

/// Keeps the last Top 5 so returning to the Dashboard with unchanged inputs
/// does not run the projection again.
@MainActor
final class MainHubOpportunityTopFiveCache {
  static let shared = MainHubOpportunityTopFiveCache()
  private var entry: (trigger: MainHubOpportunityTopFiveTrigger, result: MainHubOpportunityTopFive)?

  func result(for trigger: MainHubOpportunityTopFiveTrigger) -> MainHubOpportunityTopFive? {
    guard let entry, entry.trigger == trigger else { return nil }
    return entry.result
  }

  func store(_ result: MainHubOpportunityTopFive, for trigger: MainHubOpportunityTopFiveTrigger) {
    entry = (trigger, result)
  }
}
