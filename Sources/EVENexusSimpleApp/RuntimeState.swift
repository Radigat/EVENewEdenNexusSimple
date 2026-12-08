import AppKit
import EVENexusCore
import Foundation
import Observation

enum CharacterConnectionPhase: Equatable {
  case idle
  case waitingForBrowser
  case completingSSO
  case synchronizingESI
}

enum PublicContractStoreState: Equatable {
  case disabled
  case preparing
  case ready
  case failed
}

enum TradeLogbookLoadState: Equatable {
  case notLoaded
  case loading
  case ready
  case failed
}

enum AutomaticBackgroundWork: Hashable, Sendable {
  case mainHubMarket
  case publicContracts
}

struct InteractivePlannerWorkCoordinator: Sendable {
  private var activePlannerCalculations: Set<Int> = []
  private var activeAutomaticWork: Set<AutomaticBackgroundWork> = []

  var hasActivePlannerCalculation: Bool {
    !activePlannerCalculations.isEmpty
  }

  func canSchedule(_ work: AutomaticBackgroundWork) -> Bool {
    activePlannerCalculations.isEmpty && !activeAutomaticWork.contains(work)
  }

  mutating func beginPlannerCalculation(
    id: Int
  ) -> Set<AutomaticBackgroundWork> {
    activePlannerCalculations.insert(id)
    return activeAutomaticWork
  }

  @discardableResult
  mutating func finishPlannerCalculation(id: Int) -> Bool {
    activePlannerCalculations.remove(id)
    return activePlannerCalculations.isEmpty
  }

  mutating func beginAutomaticWork(
    _ work: AutomaticBackgroundWork
  ) -> Bool {
    guard canSchedule(work) else { return false }
    activeAutomaticWork.insert(work)
    return true
  }

  @discardableResult
  mutating func finishAutomaticWork(
    _ work: AutomaticBackgroundWork
  ) -> Bool {
    activeAutomaticWork.remove(work)
    return activePlannerCalculations.isEmpty
  }
}

struct PlannerJumpFreighterRouteLoad: Sendable {
  let route: Sourced<JumpRouteSnapshot>?
  let warnings: [DomainWarning]
  let capitalRoutes: [Int64: Sourced<CapitalJumpRouteSnapshot>]
  let capitalWarnings: [DomainWarning]

  static let notRequired = PlannerJumpFreighterRouteLoad(
    route: nil,
    warnings: [],
    capitalRoutes: [:],
    capitalWarnings: []
  )
}

private struct PlannerInputPreparationCacheKey: Equatable {
  let sdeBuild: Int
  let sdeContentSHA256: String
  let input: String
  let includesCompressedOreOptions: Bool
  let includesJumpFuelIsotopes: Bool
}

private struct PlannerInputPreparationCacheEntry {
  let key: PlannerInputPreparationCacheKey
  let catalog: MemoizedIndustryCatalog
  let preparation: IndustryPlannerInputPreparation
}

/// A narrow observation channel for one feature. Views subscribe to this
/// channel instead of the complete runtime coordinator and still read the
/// runtime as the single source of truth.
@MainActor
final class RuntimeFeatureState: ObservableObject {
  @Published private(set) var revision: UInt64 = 0

  func invalidate() {
    revision &+= 1
  }
}

/// A caller leaving a screen does not cancel an analysis shared by other screens.
@MainActor
final class SharedAnalysisRefresh {
  private var inFlight: (identity: String, token: UUID, task: Task<Void, Never>)?

  func run(identity: String, operation: @escaping @MainActor () async -> Void) async {
    while let pending = inFlight {
      await pending.task.value
      if inFlight?.token == pending.token { inFlight = nil }
      if pending.identity == identity { return }
    }
    let task = Task { await operation() }
    let token = UUID()
    inFlight = (identity, token, task)
    await task.value
    if inFlight?.token == token { inFlight = nil }
  }
}

/// Where a Home- or Coalition-Hub opportunity scan reads its sale market.
enum HubOpportunityScanTarget: Equatable, Sendable {
  case notConfigured
  /// The hub equals the Main Hub: no second scan, the Main-Hub data applies.
  case sharesMainHub
  /// The Coalition Hub equals the Home Hub: the Home-Hub data applies.
  case sharesHomeHub
  case npcStation(regionID: Int64, locationID: Int64)
  case playerStructure(structureID: Int64, systemID: Int64, regionID: Int64?)
  /// The saved location lacks the exact identifiers a market request needs.
  case unresolved

  var requiresScan: Bool {
    switch self {
    case .npcStation, .playerStructure: true
    default: false
    }
  }

  static func resolve(
    mainHub: ProcurementLocation?,
    homeHub: ProcurementLocation?
  ) -> Self {
    resolve(saleHub: homeHub, sharedHubs: [(mainHub, .sharesMainHub)])
  }

  static func resolve(
    mainHub: ProcurementLocation?,
    homeHub: ProcurementLocation?,
    coalitionHub: ProcurementLocation?
  ) -> Self {
    resolve(
      saleHub: coalitionHub,
      sharedHubs: [(mainHub, .sharesMainHub), (homeHub, .sharesHomeHub)]
    )
  }

  private static func resolve(
    saleHub: ProcurementLocation?,
    sharedHubs: [(ProcurementLocation?, Self)]
  ) -> Self {
    guard let saleHub else { return .notConfigured }
    for (hub, shared) in sharedHubs {
      if let hub, hub.representsSameLocation(as: saleHub) { return shared }
    }
    switch saleHub.kind {
    case .npcTradeHub:
      guard let regionID = saleHub.regionID,
        let locationID = saleHub.locationID
      else { return .unresolved }
      return .npcStation(regionID: regionID, locationID: locationID)
    case .playerStructure:
      guard let structureID = saleHub.locationID,
        let systemID = saleHub.solarSystemID
      else { return .unresolved }
      return .playerStructure(
        structureID: structureID,
        systemID: systemID,
        regionID: saleHub.regionID
      )
    case .legacy:
      return .unresolved
    }
  }
}

typealias HomeHubOpportunityScanTarget = HubOpportunityScanTarget

/// Published state of one secondary (Home or Coalition) opportunity hub.
struct SecondaryHubOpportunityState: Sendable {
  var analysis: ManufacturingOpportunitySnapshot?
  var demand: ManufacturingOpportunityDemandSnapshot?
  var marketState: Sourced<MarketOrderSummarySnapshot>?
  var error: String?
  var isAnalyzing = false
  var progress = ManufacturingOpportunityScanProgress()
}

/// Inputs of a completed Main-Hub scan that the Home-Hub scan reuses, so the
/// catalog, Main-Hub material market and facility context load only once.
private struct SecondaryHubOpportunityScanContext: Sendable {
  let definitions: [BlueprintDefinition]
  let typeNames: [Int64: String]
  let classifications: [Int64: IndustryItemClassification]
  let packagedVolumes: [Int64: Double]
  let settings: ManufacturingOpportunitySettings
  let mainHub: ProcurementLocation
  let productionWarehouseScope: ProductionWarehouseScope
  let logisticsConfiguration: LogisticsConfiguration
  let mainMarket: MarketOrderSnapshot
  let adjustedPrices: [Int64: AdjustedPrice]
  let facilities: [ManufacturingCategory: ManufacturingOpportunityFacilityContext]
  let reactionFacility: ReactionFacilityCostContext?
  let intermediateMaterialEfficiency: Int
  let productionBlacklist: ProductionBlacklistConfiguration
  let isAutomatic: Bool
  let stockTrigger: MarketStockTrigger
  /// Planner purchase locations (owner decision 29.11.2026); `nil` buys at
  /// the Main Hub.
  var purchaseMarkets: [PlannerPurchaseMarket]? = nil
  var purchaseWarnings: [DomainWarning] = []
  /// Home or Coalition markets already loaded as purchase locations.
  var preloadedMarkets: [OpportunityHubRole: MarketOrderSnapshot] = [:]
}

/// Purchase-location markets of one Hub opportunity scan.
private struct OpportunityPurchaseMarketLoad: Sendable {
  var markets: [PlannerPurchaseMarket] = []
  var loaded: [OpportunityHubRole: MarketOrderSnapshot] = [:]
  var warnings: [DomainWarning] = []
}

struct CharacterBatchSyncResult: Equatable, Sendable {
  let synchronizedCount: Int
  let totalCount: Int
  let failedCharacterNames: [String]
  /// Reason per failed character, in synchronization order.
  var failures: [CharacterSyncFailure] = []

  /// Failed characters grouped by identical reason, in first-seen order.
  var failureGroups: [(reason: String, characterNames: [String])] {
    var groups: [(reason: String, characterNames: [String])] = []
    for failure in failures {
      if let index = groups.firstIndex(where: { $0.reason == failure.reason }) {
        groups[index].characterNames.append(failure.characterName)
      } else {
        groups.append((failure.reason, [failure.characterName]))
      }
    }
    return groups
  }
}

struct CharacterSyncFailure: Equatable, Sendable {
  let characterName: String
  let reason: String
}

/// Owner decision 2026-10-20: every app start loads the ESI-backed data once.
/// Characters and the planner configuration load first and in parallel; market
/// analyses and the automatic background scans start only afterwards. The load
/// is owned by the runtime, so leaving a screen does not cancel it.
@MainActor
final class StartupDataLoad: ObservableObject {
  enum Phase: Equatable {
    case idle
    case loadingCharactersAndConfiguration
    case refreshingAnalysesAndScans
    case completed
    case cancelled
  }

  struct Steps {
    var prepareConfiguration: @MainActor () async -> Void
    var synchronizeCharacters: @MainActor () async -> CharacterBatchSyncResult
    var refreshMarketAnalyses: @MainActor () async -> Void
    var releaseAutomaticScans: @MainActor () async -> Void
  }

  @Published private(set) var phase: Phase = .idle
  @Published private(set) var characterResult: CharacterBatchSyncResult?
  private var task: Task<Void, Never>?
  private var characterTask: Task<CharacterBatchSyncResult, Never>?
  private let expectsStart: Bool
  private var startWaiters: [CheckedContinuation<Void, Never>] = []

  /// `expectsStart` makes early readers wait for the root view to start the
  /// load instead of synchronizing the same characters a second time.
  init(expectsStart: Bool = false) {
    self.expectsStart = expectsStart
  }

  var hasStarted: Bool { task != nil }

  /// Starts the load once per runtime. Later calls join the first load.
  @discardableResult
  func start(_ steps: Steps) -> Bool {
    guard task == nil else { return false }
    phase = .loadingCharactersAndConfiguration
    PerformanceLog.milestone("startup.load-started")
    let synchronizeCharacters = steps.synchronizeCharacters
    let characterTask = Task {
      let result = await synchronizeCharacters()
      PerformanceLog.milestone("startup.characters-synchronized")
      return result
    }
    self.characterTask = characterTask
    let waiters = startWaiters
    startWaiters = []
    waiters.forEach { $0.resume() }
    task = Task { [weak self] in
      let configuration = Task {
        await steps.prepareConfiguration()
        PerformanceLog.milestone("startup.configuration-ready")
      }
      let result = await withTaskCancellationHandler {
        await characterTask.value
      } onCancel: {
        characterTask.cancel()
        configuration.cancel()
      }
      await configuration.value
      guard let self else { return }
      self.characterResult = result
      guard !Task.isCancelled else {
        self.phase = .cancelled
        return
      }
      self.phase = .refreshingAnalysesAndScans
      PerformanceLog.milestone("startup.analyses-started")
      let analyses = Task { await steps.refreshMarketAnalyses() }
      await steps.releaseAutomaticScans()
      await analyses.value
      self.phase = Task.isCancelled ? .cancelled : .completed
      PerformanceLog.milestone(
        "startup.finished",
        Task.isCancelled ? "cancelled" : "completed"
      )
    }
    return true
  }

  func run(_ steps: Steps) async {
    start(steps)
    await task?.value
  }

  /// The startup character result, or `nil` when no startup load was started.
  func characterSynchronizationResult() async -> CharacterBatchSyncResult? {
    if characterTask == nil, expectsStart {
      await withCheckedContinuation { startWaiters.append($0) }
    }
    guard let characterTask else { return nil }
    return await characterTask.value
  }

  func cancel() {
    characterTask?.cancel()
    task?.cancel()
  }
}

@MainActor
@Observable
final class RuntimeState {
  let plannerFeatureState = RuntimeFeatureState()

  var productionBasis = ProductionBasis() {
    didSet {
      encodedProductionBasisIdentity = nil
      plannerFeatureState.invalidate()
      if oldValue.logistics != productionBasis.logistics
        || oldValue.tradingLocations != productionBasis.tradingLocations
      {
        scheduleLogisticsSelfJumpRefresh()
      }
    }
  }
  /// Sorted-key JSON of `productionBasis`, encoded once per basis change
  /// instead of on every read of `marketAnalysisContextIdentity`.
  @ObservationIgnored private var encodedProductionBasisIdentity: String?
  var manufacturingProfile = ManufacturingProfile()
  var reactionProfile: ReactionProfile?
  var plan: IndustryPlanSnapshot? {
    didSet { plannerFeatureState.invalidate() }
  }
  private(set) var reactionAnalysis: ReactionAnalysisSnapshot?
  private(set) var isAnalyzingReactions = false
  private(set) var reactionAnalysisError: String?
  private(set) var reactionAnalysisDestinationName: String?
  private(set) var moonMaterialAnalysis: MoonMaterialPurchaseAnalysisSnapshot? {
    didSet {
      moonMaterialRecommendations = moonMaterialAnalysis.map(MaterialPurchaseRecommendationProjector.project) ?? []
    }
  }
  private(set) var moonMaterialRecommendations: [MaterialPurchaseRecommendation] = []
  private(set) var isRefreshingMoonMaterialAnalysis = false
  private(set) var moonMaterialAnalysisError: String?
  private(set) var mineralPurchaseAnalysis: MaterialPurchaseAnalysisSnapshot? {
    didSet {
      mineralPurchaseRecommendations = mineralPurchaseAnalysis.map(MaterialPurchaseRecommendationProjector.project) ?? []
      hubMineralComparison = mineralPurchaseAnalysis.map(HubMineralComparisonProjector.project)
    }
  }
  private(set) var mineralPurchaseRecommendations: [MaterialPurchaseRecommendation] = []
  /// Dashboard tile "Minerals at the Home Hub": Home Hub against Main Hub
  /// from the same analysis (owner decisions 25.11.2026).
  private(set) var hubMineralComparison: HubMineralComparison?
  private let sharedMoonRefresh = SharedAnalysisRefresh()
  private let sharedMineralRefresh = SharedAnalysisRefresh()
  private let sharedReactionRefresh = SharedAnalysisRefresh()
  private var reactionRefreshIdentity: String?
  private var reactionResultContext: String?
  private var moonMaterialResultContext: String?
  private var mineralPurchaseResultContext: String?

  var hasCurrentMoonMaterialAnalysis: Bool {
    moonMaterialAnalysis != nil && moonMaterialResultContext == marketAnalysisContextIdentity
  }

  var hasCurrentMineralPurchaseAnalysis: Bool {
    mineralPurchaseAnalysis != nil && mineralPurchaseResultContext == marketAnalysisContextIdentity
  }
  private(set) var isRefreshingMineralPurchaseAnalysis = false
  private(set) var mineralPurchaseAnalysisError: String?
  private(set) var mainHubMarketState: Sourced<MarketOrderSummarySnapshot>? {
    didSet {
      if oldValue?.value?.capturedAt != mainHubMarketState?.value?.capturedAt {
        scheduleLogisticsSelfJumpRefresh()
      }
    }
  }
  private(set) var mainHubMarketAutomaticUpdatesEnabled = true
  private(set) var mainHubMarketNextAutomaticRunAt: Date?
  private(set) var isAutomaticallyRefreshingMainHubMarket = false
  /// Market stock history (MARKTBESTAND_PLAN P3): latest stored point per
  /// hub, the next fixed term and whether that term waits for ESI.
  private(set) var marketStockLatestPointAt: [OpportunityHubRole: Date] = [:]
  private(set) var marketStockNextTermAt: Date?
  private(set) var isMarketStockWaitingForESI = false
  private(set) var marketStockError: String?
  /// Until this time the catalog-wide order books of the last hub scan are
  /// still inside CCP's cache time (`Expires`); no hub scan reloads them
  /// earlier (owner request 29.10.2026, MARKTBESTAND_PLAN C6).
  private(set) var hubScanAvailableAt: Date?
  /// Hub overviews of the stock history for the Trade area (P5), loaded only
  /// while it is shown and released afterwards.
  private(set) var marketStockOverviews: [OpportunityHubRole: MarketStockHubOverview] = [:] {
    didSet { marketStockOverviewsRevision &+= 1 }
  }
  /// Changes with every change of `marketStockOverviews`; the Trade rows key
  /// on it instead of comparing the overviews.
  private(set) var marketStockOverviewsRevision = 0
  private(set) var dashboardWealthSnapshot: DashboardWealthSnapshot?
  private(set) var dashboardWealthError: String?
  private(set) var dashboardIndustryJobValues: [DashboardIndustryJobValue] = []
  private(set) var dashboardIndustryProductNames: [Int64: String] = [:]
  private(set) var isRefreshingDashboardWealth = false
  /// Running `CharacterBatchSynchronizer` passes; the automatic net-worth
  /// revaluation waits for them.
  @ObservationIgnored var characterBatchSyncCount = 0
  var isSynchronizingCharacters: Bool { characterBatchSyncCount > 0 }
  /// Consecutive automatic revaluations after a possible hand-over between
  /// own characters; reset by a valuation without transit.
  @ObservationIgnored var wealthRevaluationAttempts = 0
  private var hasReservedDashboardStartupRefresh = false
  let startupDataLoad: StartupDataLoad
  let startsBackgroundServices: Bool
  /// Automatic Main-Hub and Public-Contracts scans wait for the startup load,
  /// so they do not compete with the first character synchronization.
  private(set) var areStartupAutomaticScansReleased = false
  private(set) var manufacturingOpportunityAnalysis: ManufacturingOpportunitySnapshot?
  private(set) var manufacturingOpportunityProgress =
    ManufacturingOpportunityScanProgress()
  private(set) var isAnalyzingManufacturingOpportunities = false
  private(set) var manufacturingOpportunityError: String?
  private(set) var manufacturingOpportunitySnapshotError: String?
  /// Home- and Coalition-Hub scan state (P4/P6); the Main Hub keeps its
  /// historical properties above.
  private(set) var secondaryHubOpportunities:
    [OpportunityHubRole: SecondaryHubOpportunityState] = [:]
  private var secondaryHubProgressThrottles:
    [OpportunityHubRole: ProgressPublicationThrottle] = [:]
  private var rememberedCapabilities: [CharacterCapabilitySnapshot] = [] {
    didSet { scheduleLogisticsSelfJumpRefresh() }
  }
  @ObservationIgnored private var logisticsSelfJumpRefreshTask: Task<Void, Never>?

  /// Coalesces refreshes of the cached own Jump Freighter routes.
  private func scheduleLogisticsSelfJumpRefresh() {
    logisticsSelfJumpRefreshTask?.cancel()
    logisticsSelfJumpRefreshTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(300))
      guard !Task.isCancelled else { return }
      await self?.refreshLogisticsSelfJumps()
    }
  }
  /// Local public-contract references for the opportunity lists (P8).
  private(set) var opportunityContractReferences: PublicContractReferenceSnapshot?
  private(set) var opportunityContractReferenceError: String?
  /// Included BPC offers of every manufacturing Blueprint of the opportunity
  /// rows, keyed by Blueprint type ID (owner decision 29.11.2026).
  private(set) var opportunityBlueprintOffers: [Int64: [PublicContractSearchResult]] = [:]
  /// Cheapest attributable BPO contract with its ME/TE per Blueprint and
  /// reaction formula of the opportunity rows; buying it is a route at its
  /// full price (owner decision 29.11.2026).
  private(set) var opportunityBlueprintOriginalContracts:
    [Int64: ManufacturingOpportunityBlueprintOriginalPrice] = [:]
  /// Blueprints and reaction formulas of the opportunity rows whose BPO
  /// purchase is priced.
  private(set) var opportunityBlueprintOriginalTypeIDs: Set<Int64> = []
  /// Changes with every load of the Blueprint contract offers.
  private(set) var opportunityBlueprintOfferRevision = UUID()
  /// Own Blueprints at the manufacturing locations of the Production
  /// Profile; `nil` while no Blueprint snapshot is known.
  private(set) var opportunityBlueprintOwnership:
    ManufacturingOpportunityBlueprintOwnershipIndex?
  /// Changes with every new ownership index.
  private(set) var opportunityBlueprintOwnershipRevision = UUID()
  private(set) var opportunityBlueprintOwnershipKey: String?
  /// Blueprint and formula types of the opportunity rows with an attributable
  /// BPC or BPO contract; `nil` while the contract index is not read.
  private(set) var opportunityBlueprintContractTypeIDs: Set<Int64>?
  /// Invention estimates per Tech II/III Blueprint type of the opportunity
  /// lists; a type without entry is not estimated yet.
  private(set) var opportunityInventionEstimates:
    [Int64: ManufacturingOpportunityInventionEstimate] = [:]
  private(set) var isEstimatingOpportunityInvention = false
  private(set) var opportunityInventionError: String?
  private var opportunityInventionEstimatesLoadedAt: Date?
  private var pendingInventionTypeIDs: Set<Int64> = []
  /// Changes with every new set of invention estimates.
  private(set) var opportunityInventionRevision = UUID()
  private var opportunityContractReferenceKey:
    (types: Set<Int64>, regions: Set<Int64>?, loadedAt: Date)?
  /// Latest authorizations handed over by the startup load or Dashboard; the
  /// Home-Hub structure market needs them outside any view.
  private var marketAuthorizations: [AuthorizationSnapshot] = []
  private var marketAuthorizationClientID = ""
  /// The Planner's purchase locations, mirrored for Hub opportunity scans
  /// (owner decision 29.11.2026); `nil` until known, which means the Main
  /// Hub alone.
  private(set) var plannerPurchaseLocationIDs: Set<UUID>?
  private(set) var manufacturingOpportunityDemand: ManufacturingOpportunityDemandSnapshot?
  private(set) var manufacturingOpportunityDemandError: String?
  /// Resolved transport legs of the Trade import routes (HANDEL_PLAN P4).
  private(set) var tradeTransportBases: [TradeRoute: TradeTransportBasis] = [:]
  /// Regions resolved for stored locations in this run, by solar system ID;
  /// the startup step writes them into the stored configuration.
  private(set) var resolvedLocationRegions: [Int64: Int64] = [:]
  /// Regional ESI market histories of the Trade area by region ID; memory
  /// only, loaded once per region, type and UTC day.
  private(set) var tradeVolumeHistories: [Int64: MarketVolumeHistorySnapshot] = [:] {
    didSet { tradeVolumeHistoriesRevision &+= 1 }
  }
  /// Changes with every change of `tradeVolumeHistories`.
  private(set) var tradeVolumeHistoriesRevision = 0
  /// Progress of running history loads by region ID. It changes with every
  /// loaded type; only the small progress view reads it.
  private(set) var tradeVolumeHistoryProgress: [Int64: TradeVolumeHistoryProgress] = [:] {
    didSet {
      let loading = Set(tradeVolumeHistoryProgress.keys)
      if loading != tradeVolumeHistoryLoadingRegions {
        tradeVolumeHistoryLoadingRegions = loading
      }
    }
  }
  /// Regions with a history load in progress: exactly the keys of
  /// `tradeVolumeHistoryProgress`, but changed only when a load starts or
  /// ends, so the Trade table does not redraw with every loaded type.
  private(set) var tradeVolumeHistoryLoadingRegions: Set<Int64> = []
  /// Types waiting for the region's running history load, by region ID.
  private var tradeVolumeHistoryPending: [Int64: Set<Int64>] = [:]
  /// At most one history load per region at a time.
  private var tradeVolumeHistoryTasks: [Int64: Task<Void, Never>] = [:]
  /// Purchase logbook of the Trade area (HANDEL_PLAN P5); opened on first use.
  private(set) var tradeLogbookEntries: [TradeLogbookEntry] = [] {
    didSet { tradeLogbookEntriesRevision &+= 1 }
  }
  /// Changes with every change of `tradeLogbookEntries`.
  private(set) var tradeLogbookEntriesRevision = 0
  private(set) var tradeLogbookState: TradeLogbookLoadState =
    .notLoaded
  private(set) var tradeLogbookError: String?
  private var tradeLogbookStore: TradeLogbookStore?
  /// Last wallet hand-over per character (HANDEL_PLAN P6).
  private(set) var tradeWalletStatuses: [TradeWalletSyncStatus] = []
  private(set) var tradeWalletError: String?
  /// Wallet reconciliation (HANDEL_PLAN P7).
  private(set) var tradeUnassignedSales: [TradeUnassignedSale] = []
  /// Market and contract sales of the stored wallet data for the sale list
  /// of the logbook (owner decision 07.12.2026); `nil` until a matching run
  /// read them.
  private(set) var tradeWalletSaleRecords: [TradeSaleRecord]?
  /// Item names of the sale list from the static data catalog; a missing
  /// name stays unresolved.
  private(set) var tradeSaleTypeNames: [Int64: String] = [:]
  /// Units of wallet sales the planner archive uses as sale receipts, from
  /// the last matching run.
  private(set) var tradeSalePlannerArchiveMarket: [TradeWalletLink: Int64] = [:]
  private(set) var tradeSalePlannerArchiveJournal: [TradeWalletJournalLink: Int64] = [:]
  /// The same archive units with their frozen cost per unit, for the net
  /// profit of the sale list (owner decision 07.12.2026).
  private(set) var tradeSalePlannerArchiveShares = TradeSaleArchiveShares()
  /// Changes when wallet data usable as production sale receipt was stored.
  private(set) var productionSaleDataRevision = 0
  /// Production statistics (28.11.2026): every ESI character industry job a
  /// sync handed over, in its own SQLite file; opened on first use.
  private(set) var productionStatisticsRecords: [IndustryJobHistoryRecord] = []
  private(set) var productionStatisticsOutputTable =
    ProductionStatisticsOutputTable.empty
  /// `false` when the active SDE could not provide the output per run.
  private(set) var productionStatisticsHasOutputTable = false
  private(set) var productionStatisticsNames: [Int64: String] = [:]
  private(set) var productionStatisticsState: TradeLogbookLoadState = .notLoaded
  private(set) var productionStatisticsError: String?
  /// Changes whenever the loaded statistics data changed.
  private(set) var productionStatisticsDataRevision = 0
  /// Error of the last hand-over from a sync; stored jobs stay unchanged.
  private(set) var industryJobHistoryError: String?
  /// Changes whenever a sync stored jobs, so an open statistics view reloads.
  private(set) var industryJobHistoryRevision = 0
  private var industryJobHistoryStore: IndustryJobHistoryStore?
  /// A load was requested while one was running; it runs right after.
  private var productionStatisticsReloadPending = false
  /// Unit prices of the value column (owner decision 28.11.2026).
  private(set) var productionStatisticsPrices = ProductionStatisticsPriceTable.empty
  /// Time of the Main Hub stock point the buy prices come from; `nil`
  /// without a Main Hub stock point.
  private(set) var productionStatisticsMainHubPricesAt: Date?
  /// `false` when the ESI average prices could not be loaded.
  private(set) var productionStatisticsHasESIPrices = false
  private(set) var isLoadingProductionStatisticsPrices = false
  /// Frozen valuations of delivered manufacturing and reaction jobs by job ID.
  private(set) var productionStatisticsValuations: [Int64: IndustryJobValuation] = [:]
  private(set) var isValuingProductionStatistics = false
  /// Loaded price series of the running valuation and their total.
  private(set) var productionStatisticsValuationProgress: (done: Int, total: Int)?
  /// Why jobs stay without a valuation; `nil` when nothing is in the way.
  private(set) var productionStatisticsValuationIssue: String?
  /// Frozen blueprint copy costs of delivered manufacturing jobs by job ID.
  private(set) var productionStatisticsBlueprintCopyCosts:
    [Int64: IndustryJobBlueprintCopyCost] = [:]
  /// Why manufacturing jobs stay without a blueprint copy cost.
  private(set) var productionStatisticsBlueprintCopyIssue: String?
  /// Own sale prices from the wallet logbook (live, not frozen).
  private(set) var productionStatisticsSalePrices = ProductionStatisticsSalePrices.empty
  /// Production overview from ESI jobs (PRODUKTIONSUEBERSICHT_ESI_PLAN P4).
  private(set) var productionJobOverviewRows: [ProductionJobOverviewRow] = []
  private(set) var productionJobOverviewState: TradeLogbookLoadState = .notLoaded
  private(set) var productionJobOverviewError: String?
  /// Jobs started before this date are kept but not shown (plan C6).
  private(set) var productionJobOverviewStartDate = ProductionJobOverview.defaultStartDate
  private(set) var productionJobSettings: [Int64: ProductionJobSettings] = [:]
  private(set) var productionJobSales: [ProductionJobSale] = []
  private(set) var productionSaleExclusions: Set<ProductionSaleReference> = []
  /// „Nicht zugeordnete Verkäufe“ of the last matching run.
  private(set) var productionUnassignedSales: [ProductionUnassignedSale] = []
  /// Why the sale pass of the shared FIFO waits; `nil` when it ran.
  private(set) var productionSalesPassIssue: String?
  /// Why the last change of the overview was not stored; `nil` after success.
  private(set) var productionJobOverviewChangeError: String?
  /// Open own sell orders distributed over logbook and production rows at
  /// the last overview load (SELL_ORDER_ZUORDNUNG_PLAN C1).
  private(set) var productionOpenSellOrderAllocation = OpenSellOrderAllocation.empty
  /// Origin and potential profit per open sell order of the same load (C4).
  private(set) var productionOpenSellOrderProfits: [OpenSellOrder.ID: CharacterMarketOrderProfit] =
    [:]
  /// Order state of every character at the last overview load; forbidden or
  /// unavailable orders are named, never treated as „no order“.
  private(set) var productionOpenOrderStates: [CharacterMarketOrderOverview.CharacterStatus] = []
  /// Changes whenever new rows were published.
  private(set) var productionJobOverviewRevision = 0
  /// Changes whenever the matching stored new production sales, so an open
  /// overview reloads.
  private(set) var productionJobDataRevision = 0
  private var productionJobOverviewReloadPending = false
  private var productionJobOverviewContext: ProductionJobOverviewContext?
  /// In-memory valuations and copy costs of jobs not delivered yet, at the
  /// start-day prices; kept for one UTC day (plan C3).
  private var productionProvisionalValuations: [Int64: IndustryJobValuation] = [:]
  private var productionProvisionalCopyCosts: [Int64: IndustryJobBlueprintCopyCost] = [:]
  private var productionProvisionalDay: Date?
  /// Names of production systems resolved through ESI in this session.
  private var productionSystemNames: [Int64: String] = [:]
  private(set) var tradeWalletImportStart: Date?
  private(set) var tradeUnresolvedPurchaseCount = 0
  private(set) var isReconcilingTradeLogbook = false
  private(set) var loyaltyStoreCatalog: LoyaltyStoreCatalogSnapshot? {
    didSet {
      loyaltyStoreOfferedTypeIDSet = Set(loyaltyStoreCatalog?.offeredTypeIDs ?? [])
    }
  }
  /// `loyaltyStoreCatalog.offeredTypeIDs` as a set, built once per catalog
  /// instead of once per opportunity row.
  private(set) var loyaltyStoreOfferedTypeIDSet: Set<Int64> = []
  private(set) var isRefreshingLoyaltyStoreCatalog = false
  private(set) var loyaltyStoreCatalogError: String?
  /// Saved Loyalty Points per character; `nil` until loaded.
  private(set) var characterLoyaltyPoints: CharacterLoyaltyPointsSnapshot?
  /// Characters whose token lacks the Loyalty Points scope.
  private(set) var loyaltyPointsMissingScopeCharacters: Set<String> =
    []
  private(set) var loyaltyPointsError: String?
  private let characterLoyaltyPointsStore: CharacterLoyaltyPointsStore
  var isWorking = false {
    didSet { plannerFeatureState.invalidate() }
  }
  var statusMessage = "Ready"
  var errorMessage: String? {
    didSet { plannerFeatureState.invalidate() }
  }
  var updatePreview: SDEUpdatePreview?
  private(set) var sdeLastCheckedAt: Date?
  var activeSDEBuild: Int?
  var activeSDEContentSHA256: String?
  /// Visible type ID → product the Planner builds, for the build link
  /// (hammer) beside item names; `nil` without an active SDE, where no link
  /// appears instead of a guessed one.
  private(set) var plannerBuildTargetIndex: [Int64: Int64]?
  var installationPhase: String?
  var lastCharacterSync: CharacterSyncSnapshot?
  var selectedAssetLocationID: Int64?
  var warehouseStockEnabled = true {
    didSet { plannerFeatureState.invalidate() }
  }
  /// The character chosen per end product name, and every connected character.
  var plannerProductCharacters: [String: Int64] = [:]
  var plannerCharacters: [CharacterIdentity] = []
  var industrySystemIndices:
    Sourced<
      [IndustrySystemCostIndexSnapshot]
    >?
  var scienceSkillDefinitions: Sourced<[ScienceSkillDefinition]>?
  var industryFacilityReferences:
    Sourced<
      IndustryFacilityReferenceSnapshot
    >?
  var isLoadingProfileReferenceData = false
  private(set) var isPlannerConfigurationReady = false {
    didSet { plannerFeatureState.invalidate() }
  }
  private(set) var eveOnlineServiceStatus: EVEOnlineServiceStatusSnapshot?
  private(set) var eveOnlineStatusCheckFailed = false
  private(set) var characterConnectionPhase: CharacterConnectionPhase = .idle
  private(set) var publicContractProgress = PublicContractSyncProgress()
  private(set) var publicContractResults: [PublicContractSearchResult] = []
  private(set) var publicContractCategories: [PublicContractFacet] = []
  private(set) var publicContractGroups: [PublicContractFacet] = []
  /// Regions of the import scope with indexed contract items, for the
  /// region filter of the contract search.
  private(set) var publicContractRegionFacets: [PublicContractFacet] = []
  private(set) var publicContractError: String?
  private(set) var isSynchronizingPublicContracts = false
  private(set) var isCancellingPublicContracts = false
  private(set) var publicContractAutomaticUpdatesEnabled = false
  private(set) var publicContractNextAutomaticRunAt: Date?
  private(set) var publicContractStoreState: PublicContractStoreState =
    .disabled
  /// Regions the contract import fetches and compares; `nil` is the entire
  /// universe. Persisted in the local Public Contracts index.
  private(set) var publicContractRegionScope: Set<Int64>?
  private(set) var publicContractKnownRegions: [PublicContractRegion] = []
  private(set) var publicContractRegionError: String?

  private let esi: ESIClient
  private let eveOnlineStatusClient = EVEOnlineStatusClient()
  private let solarSystemSearch: SolarSystemSearchService
  private let playerStructureSearch: PlayerStructureSearchService
  private let tradingLocationSearch: TradingLocationSearchService
  private let universeNameService: UniverseNameService
  private let universeTypeVolumeService: UniverseTypeVolumeService
  /// Observes ESI load and CCP guidance counters for the performance log.
  private let measuringESITransport: MeasuringESITransport
  private let dotlanJumpRouteService: DOTLANJumpRouteService
  private let catalog: SQLiteStaticCatalog
  private var publicContractIndexer: PublicContractIndexer?
  private let assetWarehouseProjectionCache =
    StoredAssetWarehouseProjectionCache()
  private let manufacturingOpportunityDemandStore: ManufacturingOpportunityDemandStore
  private let manufacturingOpportunitySnapshotStore: ManufacturingOpportunitySnapshotStore
  private let secondaryHubDemandStores:
    [OpportunityHubRole: ManufacturingOpportunityDemandStore]
  private let secondaryHubSnapshotStores:
    [OpportunityHubRole: ManufacturingOpportunitySnapshotStore]
  private let loyaltyStoreCatalogStore: LoyaltyStoreCatalogStore
  private let loyaltyStoreCatalogService: LoyaltyStoreCatalogService
  private let dataRoot: URL
  private let ccpUserAgentOwnerContact: String?
  private var authServices: [String: EVESSOService] = [:]
  private var hasLoadedProfileReferenceData = false
  private var profileReferenceRefreshTask: Task<Void, Never>?
  private var lastEVEOnlineStatusCheckAt: Date?
  private var moonMaterialRefreshIdentity: String?
  private var mineralPurchaseRefreshIdentity: String?
  private var publicContractSyncTask: Task<Void, Never>?
  private var publicContractAutomationTask: Task<Void, Never>?
  private var hasPreparedPublicContractAutomation = false
  private var hasLoadedPublicContractBrowser = false
  private var hasRequestedPublicContractBrowser = false
  private var publicContractSearchGeneration = 0
  private var plannerCalculationGeneration = 0
  private var plannerInputPreparationCache: PlannerInputPreparationCacheEntry?
  private var operationGeneration = 0
  private var activeOperationCount = 0
  private var interactivePlannerWorkCoordinator =
    InteractivePlannerWorkCoordinator()
  private var mainHubMarketAutomationTask: Task<Void, Never>?
  private var mainHubMarketAutomaticScanTask: Task<Void, Never>?
  private var automaticMainHubScanNeedsResume = false
  private var preparedMainHubMarketIdentity: String?
  private var marketStockStore: MarketStockHistoryStore?
  private var marketStockSchedulerTask: Task<Void, Never>?
  private var marketStockWakeTask: Task<Void, Never>?
  /// The term attempted in this app run; it is not repeated before the next
  /// term, a restart or a wake (no retry loop, C6).
  private var marketStockLastAttemptedTerm: Date?
  private var marketStockOverviewKeys: [OpportunityHubRole: String] = [:]
  /// Views currently showing stock overviews (Trade, Market stock); the
  /// overviews are released when the last one disappears.
  private var marketStockOverviewConsumers: Set<String> = []
  private var hubScanAvailabilityTask: Task<Void, Never>?
  private var manufacturingOpportunityProgressThrottle =
    ProgressPublicationThrottle(minimumInterval: 2)
  private var publicContractProgressThrottle =
    ProgressPublicationThrottle(minimumInterval: 2)
  private var esiMemoryPressureSource: DispatchSourceMemoryPressure?

  private static let materialPurchaseMinimumRefreshInterval: TimeInterval =
    5 * 60
  private static let plannerESICacheRetainedBytes = 32 * 1_024 * 1_024
  private static let warningESICacheRetainedBytes = 16 * 1_024 * 1_024
  /// - Parameter esiTransport: replaces the network transport below the
  ///   measuring layer; tests pass a fixture transport, the app uses the
  ///   default URL session.
  init(
    dataRoot providedDataRoot: URL? = nil,
    ccpUserAgentOwnerContact: String? = nil,
    startBackgroundServices: Bool = true,
    esiTransport: (any ESIHTTPTransporting)? = nil
  ) {
    self.startsBackgroundServices = startBackgroundServices
    self.startupDataLoad = StartupDataLoad(
      expectsStart: startBackgroundServices
    )
    self.ccpUserAgentOwnerContact =
      CCPUserAgentConfiguration.normalizedOwnerContact(
        ccpUserAgentOwnerContact
      )
    let userAgent = CCPUserAgentConfiguration.value(
      ownerContact: self.ccpUserAgentOwnerContact
    )
    let resolvedDataRoot = providedDataRoot ?? Self.fallbackDataRoot()
    dataRoot = resolvedDataRoot
    let measuringESITransport =
      esiTransport.map { MeasuringESITransport(base: $0) }
      ?? MeasuringESITransport()
    self.measuringESITransport = measuringESITransport
    // Keeps ESI responses across restarts so nothing is requested again
    // before its `Expires` (CCP ESI best practices, owner decision
    // 2026-10-23). The `caches` folder is derived data outside the backup.
    let esi = ESIClient(
      transport: measuringESITransport,
      userAgent: userAgent,
      responseStore: ESIResponseDiskCache(
        url:
          resolvedDataRoot
          .appendingPathComponent("caches", isDirectory: true)
          .appendingPathComponent("esi-responses.sqlite")
      )
    )
    self.esi = esi
    self.solarSystemSearch = SolarSystemSearchService(esi: esi)
    self.playerStructureSearch = PlayerStructureSearchService(esi: esi)
    self.tradingLocationSearch = TradingLocationSearchService(esi: esi)
    self.universeNameService = UniverseNameService(esi: esi)
    self.dotlanJumpRouteService = DOTLANJumpRouteService()
    self.loyaltyStoreCatalogService = LoyaltyStoreCatalogService(esi: esi)
    manufacturingOpportunityDemandStore = ManufacturingOpportunityDemandStore(
      fileURL: Self.opportunityDemandFileURL(
        dataRoot: resolvedDataRoot,
        role: .main
      )
    )
    manufacturingOpportunitySnapshotStore = ManufacturingOpportunitySnapshotStore(
      fileURL: Self.opportunitySnapshotFileURL(
        dataRoot: resolvedDataRoot,
        role: .main
      )
    )
    let secondaryRoles: [OpportunityHubRole] = [.home, .coalition]
    secondaryHubDemandStores = Dictionary(
      uniqueKeysWithValues: secondaryRoles.map {
        (
          $0,
          ManufacturingOpportunityDemandStore(
            fileURL: Self.opportunityDemandFileURL(
              dataRoot: resolvedDataRoot,
              role: $0
            )
          )
        )
      }
    )
    secondaryHubSnapshotStores = Dictionary(
      uniqueKeysWithValues: secondaryRoles.map {
        (
          $0,
          ManufacturingOpportunitySnapshotStore(
            fileURL: Self.opportunitySnapshotFileURL(
              dataRoot: resolvedDataRoot,
              role: $0
            )
          )
        )
      }
    )
    loyaltyStoreCatalogStore = LoyaltyStoreCatalogStore(
      fileURL:
        resolvedDataRoot
        .appendingPathComponent("market", isDirectory: true)
        .appendingPathComponent("loyalty-store-catalog.json")
    )
    characterLoyaltyPointsStore = CharacterLoyaltyPointsStore(
      fileURL:
        resolvedDataRoot
        .appendingPathComponent("market", isDirectory: true)
        .appendingPathComponent("character-loyalty-points.json")
    )
    let catalog = SQLiteStaticCatalog(
      rootURL:
        resolvedDataRoot
        .appendingPathComponent("sde", isDirectory: true)
        .appendingPathComponent("catalog-store", isDirectory: true)
    )
    self.catalog = catalog
    self.universeTypeVolumeService = UniverseTypeVolumeService(
      esi: esi,
      staticPackagedVolumes: { typeIDs in
        let volumes = try await catalog.packagedVolumes(typeIDs: typeIDs)
        let build = try await catalog.activeSDEVersion()?.buildNumber
        return Sourced(
          state: .fresh,
          value: volumes,
          source: SourceIdentity(
            provider: "CCP SDE",
            version: build.map(String.init) ?? "unknown"
          )
        )
      }
    )
    let contractStoreURL =
      resolvedDataRoot
      .appendingPathComponent("contracts", isDirectory: true)
      .appendingPathComponent("public-contracts.sqlite")
    publicContractIndexer = nil
    publicContractStoreState = startBackgroundServices ? .preparing : .disabled
    // Owner decision 2026-10-20: the Main-Hub scan always runs automatically.
    // A pause from the Dashboard menu lasts only for the current app run.
    mainHubMarketAutomaticUpdatesEnabled = startBackgroundServices
    guard startBackgroundServices else { return }
    startESIMemoryPressureMonitoring()
    Task(priority: .utility) {
      async let activeBuild: Void = refreshActiveBuild()
      async let serviceStatus: Void = refreshEVEOnlineServiceStatus()
      async let demand: Void = loadManufacturingOpportunityDemand()
      async let opportunities: Void = loadManufacturingOpportunityAnalysis()
      async let homeOpportunities: Void = loadHomeHubOpportunityData()
      async let coalitionOpportunities: Void = loadSecondaryHubOpportunityData(
        role: .coalition
      )
      async let loyaltyStores: Void = loadAndRefreshLoyaltyStoreCatalog()
      async let loyaltyPoints: Void = loadCharacterLoyaltyPoints()
      async let contracts: Void = preparePublicContractStore(
        at: contractStoreURL
      )
      _ = await (
        activeBuild,
        serviceStatus,
        demand,
        opportunities,
        homeOpportunities,
        coalitionOpportunities,
        contracts,
        loyaltyStores,
        loyaltyPoints
      )
    }
  }

  func loadManufacturingOpportunityDemand() async {
    do {
      manufacturingOpportunityDemand =
        try await manufacturingOpportunityDemandStore.currentDemand()
      manufacturingOpportunityDemandError = nil
    } catch {
      manufacturingOpportunityDemandError =
        "The stored Main Hub demand observations could not be read. Existing data was not replaced."
    }
  }

  func loadManufacturingOpportunityAnalysis() async {
    guard manufacturingOpportunityAnalysis == nil else { return }
    do {
      let stored = try await manufacturingOpportunitySnapshotStore.load()
      await manufacturingOpportunitySnapshotStore.releaseCachedSnapshot()
      guard manufacturingOpportunityAnalysis == nil else { return }
      manufacturingOpportunityAnalysis = stored
      manufacturingOpportunitySnapshotError = nil
    } catch {
      manufacturingOpportunitySnapshotError =
        "The last saved Main Hub item list could not be read. Existing data was not replaced."
    }
  }

  func loadLoyaltyStoreCatalog() async {
    do {
      loyaltyStoreCatalog = try await loyaltyStoreCatalogStore.load()
      loyaltyStoreCatalogError = nil
    } catch {
      loyaltyStoreCatalogError =
        "The saved Loyalty Store catalog could not be read. It was not treated as an empty catalog."
    }
  }

  /// Loads the saved catalog and refreshes it automatically when it is
  /// missing, lacks offer details or is older than one day.
  func loadAndRefreshLoyaltyStoreCatalog(now: Date = .now) async {
    await loadLoyaltyStoreCatalog()
    if let catalog = loyaltyStoreCatalog, catalog.hasOfferDetails,
      now.timeIntervalSince(catalog.fetchedAt) < 24 * 60 * 60
    {
      return
    }
    guard loyaltyStoreCatalogError == nil || loyaltyStoreCatalog == nil else {
      return
    }
    await refreshLoyaltyStoreCatalog()
  }

  func refreshLoyaltyStoreCatalog() async {
    guard !isRefreshingLoyaltyStoreCatalog else { return }
    isRefreshingLoyaltyStoreCatalog = true
    loyaltyStoreCatalogError = nil
    defer { isRefreshingLoyaltyStoreCatalog = false }
    do {
      let snapshot = try await loyaltyStoreCatalogService.refreshWithValuation()
      try await loyaltyStoreCatalogStore.save(snapshot)
      loyaltyStoreCatalog = snapshot
    } catch is CancellationError {
      return
    } catch {
      loyaltyStoreCatalogError =
        "The Loyalty Store catalog could not be refreshed. The previous snapshot was preserved."
    }
  }

  func shouldAutomaticallyRefreshManufacturingOpportunities(
    now: Date = .now
  ) -> Bool {
    ManufacturingOpportunityAutomaticRefreshPolicy.shouldRefresh(
      lastObservedAt: manufacturingOpportunityDemand?.lastObservedAt,
      hasSessionMarket: hasSessionMainHubMarket,
      now: now
    )
  }

  /// Whether this session already holds the configured Main Hub's order
  /// book; the Trade area reads only these in-memory order books.
  private var hasSessionMainHubMarket: Bool {
    guard let mainHub = productionBasis.mainTradingLocation?.location,
      let regionID = mainHub.regionID,
      let locationID = mainHub.locationID,
      let market = mainHubMarketState?.value
    else { return false }
    return market.regionID == regionID && market.locationID == locationID
  }

  func prepareMainHubMarketAutomation() {
    guard isPlannerConfigurationReady,
      let mainHub = productionBasis.mainTradingLocation?.location,
      mainHub.kind == .npcTradeHub,
      let regionID = mainHub.regionID,
      let locationID = mainHub.locationID
    else {
      mainHubMarketAutomationTask?.cancel()
      mainHubMarketAutomationTask = nil
      mainHubMarketAutomaticScanTask?.cancel()
      automaticMainHubScanNeedsResume = false
      mainHubMarketNextAutomaticRunAt = nil
      preparedMainHubMarketIdentity = nil
      scheduleMarketStockTerms()
      return
    }
    let identity = "\(regionID):\(locationID)"
    if preparedMainHubMarketIdentity != identity {
      mainHubMarketAutomationTask?.cancel()
      mainHubMarketAutomationTask = nil
      mainHubMarketAutomaticScanTask?.cancel()
      automaticMainHubScanNeedsResume = false
      mainHubMarketNextAutomaticRunAt = nil
      mainHubMarketState = nil
      resetManufacturingOpportunityProgress()
      manufacturingOpportunityError = nil
      preparedMainHubMarketIdentity = identity
    }
    scheduleAutomaticMainHubMarketRefresh()
    scheduleMarketStockTerms()
  }

  func setMainHubMarketAutomaticUpdatesEnabled(_ enabled: Bool) {
    mainHubMarketAutomaticUpdatesEnabled = enabled
    if enabled {
      prepareMainHubMarketAutomation()
    } else {
      mainHubMarketAutomationTask?.cancel()
      mainHubMarketAutomationTask = nil
      mainHubMarketAutomaticScanTask?.cancel()
      automaticMainHubScanNeedsResume = false
      mainHubMarketNextAutomaticRunAt = nil
      isAutomaticallyRefreshingMainHubMarket = false
      // Owner decision 29.10.2026: the pause includes the fixed terms.
      scheduleMarketStockTerms()
    }
  }

  private func scheduleAutomaticMainHubMarketRefresh(
    retryAfter: TimeInterval? = nil
  ) {
    guard mainHubMarketAutomaticUpdatesEnabled,
      areStartupAutomaticScansReleased,
      preparedMainHubMarketIdentity != nil,
      mainHubMarketAutomationTask == nil,
      mainHubMarketAutomaticScanTask == nil,
      interactivePlannerWorkCoordinator.canSchedule(.mainHubMarket)
    else { return }
    let now = Date()
    let lastObservedAt = matchingMainHubLastObservedAt
    let plannedAt =
      retryAfter.map { now.addingTimeInterval($0) }
      ?? ManufacturingOpportunityAutomaticRefreshPolicy.nextAutomaticRunAt(
        lastObservedAt: lastObservedAt,
        hasSessionMarket: hasSessionMainHubMarket,
        now: now
      )
    // Never before the order books of the last scan expire (C6).
    let scheduledAt = max(
      plannedAt,
      hubScanAvailableAt.map { $0.addingTimeInterval(1) } ?? plannedAt
    )
    mainHubMarketNextAutomaticRunAt = scheduledAt
    mainHubMarketAutomationTask = Task(priority: .utility) { [weak self] in
      do {
        try await Task.sleep(
          for: .seconds(max(0, scheduledAt.timeIntervalSinceNow))
        )
      } catch {
        return
      }
      guard let self,
        self.mainHubMarketAutomaticUpdatesEnabled
      else { return }
      self.mainHubMarketAutomationTask = nil
      if !self.shouldAutomaticallyRefreshManufacturingOpportunities() {
        self.mainHubMarketNextAutomaticRunAt = nil
        self.scheduleAutomaticMainHubMarketRefresh()
        return
      }
      if self.isAnalyzingManufacturingOpportunities {
        self.mainHubMarketNextAutomaticRunAt = nil
        self.scheduleAutomaticMainHubMarketRefresh(retryAfter: 60)
        return
      }
      guard
        self.interactivePlannerWorkCoordinator.beginAutomaticWork(
          .mainHubMarket
        )
      else {
        self.mainHubMarketNextAutomaticRunAt = nil
        return
      }
      self.mainHubMarketNextAutomaticRunAt = nil
      self.isAutomaticallyRefreshingMainHubMarket = true
      self.mainHubMarketAutomaticScanTask = Task(priority: .utility) {
        [weak self] in
        guard let self else { return }
        await self.analyzeManufacturingOpportunities(
          settings:
            self.manufacturingOpportunityAnalysis?.settings
            ?? ManufacturingOpportunitySettings(),
          isAutomatic: true
        )
        self.finishAutomaticMainHubMarketScan()
      }
    }
  }

  private func finishAutomaticMainHubMarketScan() {
    interactivePlannerWorkCoordinator.finishAutomaticWork(.mainHubMarket)
    mainHubMarketAutomaticScanTask = nil
    isAutomaticallyRefreshingMainHubMarket = false
    guard mainHubMarketAutomaticUpdatesEnabled else { return }
    if interactivePlannerWorkCoordinator.hasActivePlannerCalculation {
      return
    }
    let retryAfter: TimeInterval? =
      automaticMainHubScanNeedsResume
      ? ManufacturingOpportunityAutomaticRefreshPolicy.startupDelay
      : manufacturingOpportunityError == nil ? nil : 30 * 60
    automaticMainHubScanNeedsResume = false
    scheduleAutomaticMainHubMarketRefresh(retryAfter: retryAfter)
  }

  private var matchingMainHubLastObservedAt: Date? {
    guard let mainHub = productionBasis.mainTradingLocation?.location,
      let regionID = mainHub.regionID,
      let locationID = mainHub.locationID
    else { return nil }
    let marketObservedAt = mainHubMarketState?.value.flatMap { market in
      market.regionID == regionID && market.locationID == locationID
        ? market.capturedAt : nil
    }
    let demandObservedAt = manufacturingOpportunityDemand.flatMap { demand in
      demand.regionID == regionID && demand.locationID == locationID
        ? demand.lastObservedAt : nil
    }
    return [marketObservedAt, demandObservedAt].compactMap { $0 }.max()
  }

  func loadPublicContractBrowser() async {
    hasRequestedPublicContractBrowser = true
    guard publicContractStoreState == .ready,
      let publicContractIndexer
    else { return }
    do {
      if !isSynchronizingPublicContracts {
        publishPublicContractProgress(
          try await publicContractIndexer.localProgress(),
          force: true
        )
      }
      if !hasLoadedPublicContractBrowser {
        let facets = try await publicContractIndexer.facets()
        publicContractCategories = facets.categories
        publicContractGroups = facets.groups
        publicContractRegionFacets = facets.regions
        hasLoadedPublicContractBrowser = true
      }
      let automation = try await publicContractIndexer.automationState(
        regularRefreshInterval:
          PublicContractAutomationPolicy.regularRefreshInterval
      )
      publicContractAutomaticUpdatesEnabled = automation.isEnabled
      if automation.isEnabled,
        publicContractAutomationTask == nil,
        publicContractSyncTask == nil
      {
        await scheduleAutomaticPublicContractSynchronization(
          state: automation
        )
      }
      publicContractError = nil
    } catch {
      publicContractError =
        "The local Public Contracts index could not be read. Existing data was not replaced."
    }
  }

  func searchPublicContracts(_ filter: PublicContractSearchFilter) async {
    guard let publicContractIndexer else { return }
    publicContractSearchGeneration &+= 1
    let generation = publicContractSearchGeneration
    do {
      let results = try await publicContractIndexer.search(filter)
      guard !Task.isCancelled,
        generation == publicContractSearchGeneration
      else { return }
      publicContractResults = results
      publicContractError = nil
    } catch is CancellationError {
      return
    } catch {
      guard generation == publicContractSearchGeneration else { return }
      publicContractError =
        "Public Contracts could not be searched. Existing results were not replaced."
    }
  }

  func refreshPublicContractFacets() async {
    guard let publicContractIndexer else { return }
    do {
      let facets = try await publicContractIndexer.facets()
      publicContractCategories = facets.categories
      publicContractGroups = facets.groups
      publicContractRegionFacets = facets.regions
      hasLoadedPublicContractBrowser = true
    } catch {
      publicContractError =
        "The Public Contracts filters could not be refreshed."
    }
  }

  /// Loads the selectable regions; the ESI region list is fetched once when
  /// the local index does not know any region yet.
  func loadPublicContractRegions() async {
    guard publicContractStoreState == .ready,
      let publicContractIndexer
    else { return }
    do {
      publicContractRegionScope = try await publicContractIndexer.regionScope()
      publicContractKnownRegions =
        try await publicContractIndexer.knownRegions()
      publicContractRegionError = nil
    } catch is CancellationError {
      return
    } catch {
      publicContractRegionError =
        "The EVE region list could not be loaded. The saved contract region selection is unchanged."
    }
  }

  /// Saves the contract region scope (`nil` = entire universe). Newly
  /// selected regions without a complete import are fetched by the next
  /// automatic run, which is rescheduled immediately; a run already in
  /// progress keeps its region list until it finishes.
  func applyPublicContractRegionScope(_ regionIDs: Set<Int64>?) async {
    guard let publicContractIndexer else { return }
    let accepted = regionIDs.flatMap { $0.isEmpty ? nil : $0 }
    do {
      try await publicContractIndexer.setRegionScope(accepted)
      publicContractRegionScope = accepted
      publicContractRegionError = nil
    } catch {
      publicContractRegionError =
        "The contract region selection could not be saved. The previous selection remains active."
      return
    }
    opportunityContractReferenceKey = nil
    if !isSynchronizingPublicContracts,
      let progress = try? await publicContractIndexer.localProgress()
    {
      publishPublicContractProgress(progress, force: true)
    }
    if hasLoadedPublicContractBrowser {
      await refreshPublicContractFacets()
    }
    if publicContractSyncTask == nil, publicContractAutomaticUpdatesEnabled {
      publicContractAutomationTask?.cancel()
      publicContractAutomationTask = nil
      publicContractNextAutomaticRunAt = nil
      await scheduleAutomaticPublicContractSynchronization()
    }
  }

  func startPublicContractSynchronization() {
    guard publicContractStoreState == .ready else { return }
    beginPublicContractSynchronization(manualStart: true)
  }

  func retryPublicContractStorePreparation() {
    guard publicContractStoreState == .failed else { return }
    publicContractStoreState = .preparing
    publicContractError = nil
    Task(priority: .utility) {
      await preparePublicContractStore(at: publicContractStoreURL)
    }
  }

  func cancelPublicContractSynchronization() {
    publicContractAutomaticUpdatesEnabled = false
    publicContractNextAutomaticRunAt = nil
    publicContractAutomationTask?.cancel()
    publicContractAutomationTask = nil
    isCancellingPublicContracts = publicContractSyncTask != nil
    publicContractSyncTask?.cancel()
    guard let publicContractIndexer else { return }
    Task(priority: .utility) {
      try? await publicContractIndexer.setAutomaticUpdatesEnabled(false)
      try? await publicContractIndexer.setAutomaticSafetyNotBefore(nil)
    }
  }

  private func preparePublicContractAutomation() async {
    guard !hasPreparedPublicContractAutomation,
      let publicContractIndexer
    else { return }
    hasPreparedPublicContractAutomation = true
    do {
      publishPublicContractProgress(
        try await publicContractIndexer.localProgress(),
        force: true
      )
      var automation = try await publicContractIndexer.automationState(
        regularRefreshInterval:
          PublicContractAutomationPolicy.regularRefreshInterval
      )
      // Owner decision 2026-10-20: the import always continues at app start.
      // A manual stop pauses it only until the next start.
      if !automation.isEnabled {
        try await publicContractIndexer.setAutomaticUpdatesEnabled(true)
        automation = try await publicContractIndexer.automationState(
          regularRefreshInterval:
            PublicContractAutomationPolicy.regularRefreshInterval
        )
      }
      publicContractAutomaticUpdatesEnabled = automation.isEnabled
      if automation.isEnabled {
        await scheduleAutomaticPublicContractSynchronization(
          state: automation
        )
      }
    } catch {
      publicContractError =
        "The automatic Public Contracts schedule could not be loaded. No automatic request was started."
    }
  }

  private var publicContractStoreURL: URL {
    dataRoot
      .appendingPathComponent("contracts", isDirectory: true)
      .appendingPathComponent("public-contracts.sqlite")
  }

  private func preparePublicContractStore(at storeURL: URL) async {
    guard publicContractStoreState == .preparing,
      publicContractIndexer == nil
    else { return }
    do {
      let store = try await PublicContractStore.open(url: storeURL)
      guard !Task.isCancelled else {
        await store.close()
        return
      }
      publicContractIndexer = PublicContractIndexer(
        remote: ESIPublicContractRemote(
          esi: esi,
          universeNames: universeNameService
        ),
        catalog: catalog,
        store: store
      )
      publicContractStoreState = .ready
      publicContractError = nil
      publicContractRegionScope = try? await store.regionScope()
      await preparePublicContractAutomation()
      if hasRequestedPublicContractBrowser {
        await loadPublicContractBrowser()
      }
    } catch is CancellationError {
      return
    } catch {
      publicContractStoreState = .failed
      publicContractProgress = PublicContractSyncProgress(
        phase: .failed,
        message: "esi.public-contracts.store-unavailable"
      )
      publicContractError =
        "The local Public Contracts index could not be opened or prepared. Existing data was not replaced."
    }
  }

  private func beginPublicContractSynchronization(manualStart: Bool) {
    guard publicContractSyncTask == nil,
      let publicContractIndexer
    else { return }
    if !manualStart,
      !interactivePlannerWorkCoordinator.beginAutomaticWork(.publicContracts)
    {
      return
    }
    publicContractAutomationTask?.cancel()
    publicContractAutomationTask = nil
    publicContractNextAutomaticRunAt = nil
    if manualStart {
      publicContractAutomaticUpdatesEnabled = true
    }
    isCancellingPublicContracts = false
    isSynchronizingPublicContracts = true
    publicContractError = nil
    publicContractSyncTask = Task(priority: .background) { [weak self] in
      guard let self else { return }
      do {
        if manualStart {
          try await publicContractIndexer.setAutomaticUpdatesEnabled(true)
        }
        let automation = try await publicContractIndexer.automationState(
          regularRefreshInterval:
            PublicContractAutomationPolicy.regularRefreshInterval
        )
        self.publicContractAutomaticUpdatesEnabled = automation.isEnabled
        if PublicContractAutomationPolicy.shouldDeferStart(
          manualStart: manualStart,
          safetyNotBefore: automation.safetyNotBefore,
          now: Date()
        ) {
          await self.finishPublicContractSynchronization(
            manualStart: manualStart,
            suppliedState: automation
          )
          return
        }
        let result = try await ESIRequestContext.withPriority(.automatic) {
          try await publicContractIndexer.synchronizeAll { progress in
            self.publishPublicContractProgress(progress)
          }
        }
        self.publishPublicContractProgress(result, force: true)
        let safetyNotBefore = PublicContractAutomationPolicy.safetyNotBefore(
          after: result,
          now: Date()
        )
        try await publicContractIndexer.setAutomaticSafetyNotBefore(
          safetyNotBefore
        )
        await self.refreshPublicContractFacets()
      } catch {
        if !Task.isCancelled {
          self.publicContractError =
            "Public Contracts synchronization stopped safely. The local partial index was preserved."
          try? await publicContractIndexer.setAutomaticSafetyNotBefore(
            Date().addingTimeInterval(30 * 60)
          )
        }
      }
      await self.finishPublicContractSynchronization(
        manualStart: manualStart
      )
    }
  }

  private func finishPublicContractSynchronization(
    manualStart: Bool,
    suppliedState: PublicContractAutomationState? = nil
  ) async {
    isCancellingPublicContracts = false
    isSynchronizingPublicContracts = false
    publicContractSyncTask = nil
    if !manualStart {
      interactivePlannerWorkCoordinator.finishAutomaticWork(.publicContracts)
    }
    guard publicContractAutomaticUpdatesEnabled,
      !interactivePlannerWorkCoordinator.hasActivePlannerCalculation,
      let publicContractIndexer
    else { return }
    let nextState: PublicContractAutomationState?
    if let suppliedState {
      nextState = suppliedState
    } else {
      nextState = try? await publicContractIndexer.automationState(
        regularRefreshInterval:
          PublicContractAutomationPolicy.regularRefreshInterval
      )
    }
    await scheduleAutomaticPublicContractSynchronization(
      state: nextState
    )
  }

  private func scheduleAutomaticPublicContractSynchronization(
    state suppliedState: PublicContractAutomationState? = nil
  ) async {
    guard publicContractSyncTask == nil,
      publicContractAutomationTask == nil,
      publicContractAutomaticUpdatesEnabled,
      areStartupAutomaticScansReleased,
      interactivePlannerWorkCoordinator.canSchedule(.publicContracts),
      let publicContractIndexer
    else { return }
    let state: PublicContractAutomationState
    do {
      if let suppliedState {
        state = suppliedState
      } else {
        state = try await publicContractIndexer.automationState(
          regularRefreshInterval:
            PublicContractAutomationPolicy.regularRefreshInterval
        )
      }
    } catch {
      publicContractError =
        "The next automatic Public Contracts update could not be scheduled. Existing data remains available."
      return
    }
    guard state.isEnabled else {
      publicContractAutomaticUpdatesEnabled = false
      publicContractNextAutomaticRunAt = nil
      return
    }
    // Another caller may have scheduled or started work while the state loaded.
    guard publicContractSyncTask == nil,
      publicContractAutomationTask == nil
    else { return }
    let earliest = Date().addingTimeInterval(
      PublicContractAutomationPolicy.startupDelay
    )
    let scheduledAt = max(state.nextAutomaticRunAt ?? earliest, earliest)
    publicContractNextAutomaticRunAt = scheduledAt
    publicContractAutomationTask = Task(priority: .utility) { [weak self] in
      do {
        try await Task.sleep(
          for: .seconds(max(0, scheduledAt.timeIntervalSinceNow))
        )
      } catch {
        return
      }
      guard let self,
        self.publicContractAutomaticUpdatesEnabled
      else { return }
      self.publicContractAutomationTask = nil
      self.publicContractNextAutomaticRunAt = nil
      self.beginPublicContractSynchronization(manualStart: false)
    }
  }

  /// Each hub role keeps its own demand ledger and opportunity snapshot.
  /// The Main Hub keeps its historical `market/main-hub-*.json` files.
  static func opportunityDemandFileURL(
    dataRoot: URL,
    role: OpportunityHubRole
  ) -> URL {
    dataRoot
      .appendingPathComponent("market", isDirectory: true)
      .appendingPathComponent(role.demandFileName)
  }

  static func opportunitySnapshotFileURL(
    dataRoot: URL,
    role: OpportunityHubRole
  ) -> URL {
    dataRoot
      .appendingPathComponent("market", isDirectory: true)
      .appendingPathComponent(role.opportunitiesFileName)
  }

  private static func fallbackDataRoot() -> URL {
    let applicationSupport =
      FileManager.default.urls(
        for: .applicationSupportDirectory,
        in: .userDomainMask
      ).first
      ?? FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent(
        "Library/Application Support",
        isDirectory: true
      )
    return applicationSupport.appendingPathComponent(
      AppDataPaths.applicationIdentifier,
      isDirectory: true
    )
  }

  private func startESIMemoryPressureMonitoring() {
    guard esiMemoryPressureSource == nil else { return }
    let source = DispatchSource.makeMemoryPressureSource(
      eventMask: [.warning, .critical],
      queue: .main
    )
    source.setEventHandler { [weak self] in
      Task { @MainActor [weak self] in
        guard let self,
          let event = self.esiMemoryPressureSource?.data
        else { return }
        if event.contains(.critical) {
          await self.esi.removeAllCachedResponses()
        } else if event.contains(.warning) {
          await self.esi.trimCachedResponses(
            toMaximumBytes: Self.warningESICacheRetainedBytes
          )
        }
        await self.manufacturingOpportunitySnapshotStore
          .releaseCachedSnapshot()
      }
    }
    esiMemoryPressureSource = source
    source.activate()
  }

  func preparePlannerConfiguration(
    encodedBasis: Data?,
    capabilities: [CharacterCapabilitySnapshot] = []
  ) async {
    isPlannerConfigurationReady = false
    rememberedCapabilities = capabilities
    if let encodedBasis {
      do {
        productionBasis = try JSONDecoder().decode(
          ProductionBasis.self,
          from: encodedBasis
        )
        productionBasis.refreshResolvableMarketFees(
          capabilities: capabilities
        )
      } catch {
        errorMessage =
          "The saved production configuration could not be loaded."
      }
    }
    await resolveMissingLocationRegions()
    await migrateLogisticsLayout()
    let referenceStopwatch = PerformanceStopwatch("planner.reference-data")
    await refreshProfileReferenceData()
    referenceStopwatch.finish()
    isPlannerConfigurationReady = true
    prepareMainHubMarketAutomation()
  }

  /// Calculates one plan and returns it; the caller decides which plan is
  /// shown (ANALYSE_2026-11-02, G3). Errors go to `errorMessage` as before.
  @discardableResult
  func calculate(
    input: String,
    manualStockInput: String = "",
    availableStockOverride: [Int64: Int64]? = nil,
    existingReservations: [StockAllocation] = [],
    assetWarehouse: AssetWarehouse? = nil,
    stockTargets: [Int64: Int64] = [:],
    procurementPreferences: [Int64: MaterialProcurementPreference] = [:],
    defaultPurchaseLocation: ProcurementLocation? = nil,
    purchaseLocationIDs: Set<UUID>? = nil,
    blueprintCostAllocations: [Int64: IndustryBlueprintCostAllocation] = [:],
    requiresCompleteBlueprintCosts: Bool = false,
    productionEfficiencies: [Int64: IndustryProductionEfficiency] = [:],
    blueprintSupplyPlans: [Int64: BlueprintSupplyPlan] = [:],
    blueprintSourceSnapshotIDs: [UUID] = [],
    authorizations: [AuthorizationSnapshot] = [],
    capabilities: [CharacterCapabilitySnapshot] = [],
    clientID: String = "",
    jobSplitting: IndustryJobSplitting = .init(),
    automaticSupply: Bool = false,
    manualSupplyTypeIDs: Set<Int64>? = nil,
    formulaShipments: [PlannerFormulaShipment] = [],
    stockReferenceProductionCost: Double? = nil,
    logisticsChargeMode: LogisticsContractChargeMode? = nil,
    session providedSession: PlannerClickDataCache? = nil
  ) async -> IndustryPlanSnapshot? {
    plannerCalculationGeneration &+= 1
    let calculationGeneration = plannerCalculationGeneration
    let session = providedSession ?? PlannerClickDataCache()
    var calculated: IndustryPlanSnapshot?
    beginInteractivePlannerCalculation(id: calculationGeneration)
    defer {
      finishInteractivePlannerCalculation(id: calculationGeneration)
    }
    await ESIRequestContext.withPriority(.interactive) {
      await perform("Calculating production plan") {
        try Task.checkCancellation()
        PlannerCalculationMetrics.count(.calculations)
        var stopwatch = PerformanceStopwatch("planner.calculate")
        let esiBefore = measuringESITransport.snapshot()
        let passesBefore =
          PlannerCalculationMetrics.current?.count(of: .planPasses) ?? 0
        guard let active = try await catalog.activeSDEVersion() else {
          throw StaticCatalogError.noActiveCatalog
        }
        let planner = IndustryPlanner()
        let preparedInput = try await plannerInputPreparation(
          input: input,
          sdeBuild: active.buildNumber,
          sdeContentSHA256: active.contentSHA256,
          includeCompressedOreOptions:
            productionBasis.compressedOreRefining.isEnabled,
          // Own jumps can serve every route since 29.11.2026.
          includeJumpFuelIsotopes:
            productionBasis.logistics.jumpFreighter.isEnabled,
          calculationGeneration: calculationGeneration
        )
        let planningCatalog = preparedInput.catalog
        let preparation = preparedInput.preparation
        let typeIDs = preparation.marketTypeIDs
        let requestedProductTypeIDs = preparation.requestedProductTypeIDs
        let requestedSelfJumpCapitals = preparation.requestedSelfJumpCapitals
        stopwatch.lap("prepare-input", "types=\(typeIDs.count)")
        try Task.checkCancellation()
        guard let configuredMainHub = productionBasis.mainTradingLocation,
          configuredMainHub.location.kind == .npcTradeHub,
          let mainRegionID = configuredMainHub.location.regionID,
          let mainLocationID = configuredMainHub.location.locationID
        else {
          throw ESIError.notFound
        }
        let mainPurchaseLocation =
          defaultPurchaseLocation ?? configuredMainHub.location
        let configuredHomeHub = productionBasis.homeTradingLocation
        let configuredCoalitionHub = productionBasis.coalitionTradingLocation
        async let jumpFreighterRouteLoad = plannerJumpFreighterRouteLoad(
          configuration: productionBasis.logistics.jumpFreighter,
          homeHub: configuredHomeHub,
          coalitionHub: configuredCoalitionHub,
          capabilities: capabilities,
          capitalProducts: requestedSelfJumpCapitals
        )
        let clickLoads = try await plannerClickLoads(
          preparedInput,
          regionID: mainRegionID,
          locationID: mainLocationID
        )
        async let homeMarketLoad = plannerSecondaryValue(
          session,
          plannerSecondaryLoad(
            typeIDs: typeIDs,
            mainHub: configuredMainHub,
            targetHub: configuredHomeHub,
            authorizations: authorizations,
            clientID: clientID
          )
        )
        async let coalitionMarketLoad = plannerSecondaryValue(
          session,
          plannerSecondaryLoad(
            typeIDs: typeIDs,
            mainHub: configuredMainHub,
            targetHub: configuredCoalitionHub,
            authorizations: authorizations,
            clientID: clientID
          )
        )
        async let contractReferenceLoad = plannerContractReferenceValue(
          session,
          plannerContractReferenceClickLoad(
            typeIDs: requestedProductTypeIDs,
            targetHub: configuredMainHub
          )
        )
        async let packagedVolumeLoad = plannerVolumesValue(
          session,
          clickLoads.packagedVolumes
        )
        async let market = session.value(clickLoads.market)
        async let adjusted = session.value(clickLoads.adjustedPrices)
        async let systems = session.value(clickLoads.systemIndices)
        // Comparison markets serve purchases alone and load with the hubs.
        let comparisonMarkets = plannerComparisonMarkets(purchaseLocationIDs)
        async let comparisonMarketLoads = plannerComparisonMarketLoads(
          session,
          comparisonMarkets,
          typeIDs: typeIDs,
          mainHub: configuredMainHub,
          authorizations: authorizations,
          clientID: clientID
        )
        let values = try await (
          market,
          adjusted,
          systems,
          homeMarketLoad,
          coalitionMarketLoad,
          contractReferenceLoad,
          packagedVolumeLoad
        )
        let loadedJumpFreighterRoute = await jumpFreighterRouteLoad
        let comparisonLoads = await comparisonMarketLoads
        stopwatch.lap("load-markets-prices-routes")
        try Task.checkCancellation()
        var homeMarket: MarketOrderSnapshot?
        var homeMarketWarnings: [DomainWarning] = []
        switch values.3 {
        case .reuseMain:
          homeMarket = values.0
        case .loaded(let snapshot):
          homeMarket = snapshot
        case .unavailable:
          homeMarketWarnings.append(
            DomainWarning(
              code: "planner.home-market-unavailable",
              message:
                "The Home Hub market could not be loaded. Home Hub sale scenarios remain unavailable; the Main Hub plan was preserved.",
              severity: .warning
            )
          )
        case .notConfigured:
          homeMarketWarnings.append(
            DomainWarning(
              code: "planner.home-hub-not-configured",
              message:
                "No Home Hub is configured. Home Hub sale scenarios remain unavailable.",
              severity: .warning
            )
          )
        case .cancelled:
          throw CancellationError()
        }
        var coalitionMarket: MarketOrderSnapshot?
        var coalitionMarketWarnings: [DomainWarning] = []
        switch values.4 {
        case .reuseMain:
          coalitionMarket = values.0
        case .loaded(let snapshot):
          coalitionMarket = snapshot
        case .unavailable:
          coalitionMarketWarnings.append(
            DomainWarning(
              code: "planner.coalition-market-unavailable",
              message:
                "The Coalition Hub market could not be loaded. Coalition Hub sale strategies remain unavailable; the Main and Home Hub plan was preserved.",
              severity: .warning
            )
          )
        case .notConfigured:
          coalitionMarketWarnings.append(
            DomainWarning(
              code: "planner.coalition-hub-not-configured",
              message:
                "No Coalition Hub is configured. Coalition Hub sale strategies remain unavailable.",
              severity: .warning
            )
          )
        case .cancelled:
          throw CancellationError()
        }
        var universeContractReferences: PublicContractReferenceSnapshot?
        var contractReferenceWarnings: [DomainWarning] = []
        switch values.5 {
        case .loaded(let snapshot):
          universeContractReferences = snapshot
          if !snapshot.hasCompleteSearchCoverage {
            contractReferenceWarnings.append(
              DomainWarning(
                code: "planner.contract-reference-partial",
                message:
                  "The universe-wide Public Contracts index is incomplete. Contract Sale uses already observed comparable offers as provisional estimates; product types without an observed offer remain unavailable.",
                severity: .warning
              )
            )
          }
        case .notConfigured:
          break
        case .unavailable:
          contractReferenceWarnings.append(
            DomainWarning(
              code: "planner.contract-reference-unavailable",
              message:
                "A complete universe-wide Public Contracts reference could not be loaded. Market sale strategies remain independent.",
              severity: .warning
            )
          )
        case .cancelled:
          throw CancellationError()
        }
        var availableStock: [Int64: Int64]
        var assetSource: StockSource?
        let packagedVolumeSnapshot = values.6
        var snapshotIDs: [UUID] = [
          packagedVolumeSnapshot.source.snapshotID
        ]
        snapshotIDs.append(contentsOf: blueprintSourceSnapshotIDs)
        snapshotIDs.append(
          contentsOf: blueprintSupplyPlans.values.flatMap(\.sourceSnapshotIDs)
        )
        snapshotIDs = Array(Set(snapshotIDs)).sorted {
          $0.uuidString < $1.uuidString
        }
        var inputWarnings = packagedVolumeWarnings(packagedVolumeSnapshot)
        let manualStock = try await parseManualStock(manualStockInput)
        if !manualStock.isEmpty {
          availableStock = manualStock
          assetSource = StockSource(kind: .manual, reference: "planner-input")
        } else if warehouseStockEnabled,
          let warehouse = assetWarehouse,
          !warehouse.snapshotIDs.isEmpty
        {
          let availability = warehouse.availability(
            targetQuantities: stockTargets
          )
          availableStock = availability.allocatableQuantities
          assetSource = StockSource(
            kind: .warehouse,
            reference: "production-location-personal-assets"
          )
          snapshotIDs.append(contentsOf: warehouse.snapshotIDs)
          // Only stock-relevant gaps warn: missing structure names alone
          // leave every quantity complete and are a note, not a warning.
          let incompleteStates = Set(
            warehouse.stockRelevantSourceStates.filter { $0 != .fresh }
          )
          if !incompleteStates.isEmpty {
            inputWarnings.append(
              DomainWarning(
                code: "industry.warehouse-source-not-fresh",
                format:
                  "Some character assets in the production warehouse are not up to date (%@); stock used from the warehouse may be incomplete.",
                arguments: [incompleteStates.map(\.rawValue).sorted().joined(separator: ", ")],
                severity: .warning
              )
            )
          }
          if !warehouse.unresolvedLocationIDs.isEmpty {
            inputWarnings.append(
              DomainWarning(
                code: "industry.warehouse-unresolved-locations",
                format:
                  warehouse.unresolvedLocationIDs.count == 1
                    ? "%@ asset location reference could not be placed; the items there are not used as warehouse stock."
                    : "%@ asset location references could not be placed; the items there are not used as warehouse stock.",
                arguments: ["\(warehouse.unresolvedLocationIDs.count)"],
                severity: .warning
              )
            )
          }
          let nameGaps = warehouse.structureNameGaps ?? []
          if !nameGaps.isEmpty {
            inputWarnings.append(
              DomainWarning(
                code: "industry.warehouse-structure-names-unavailable",
                format:
                  "Structure names unavailable without access (%@); stock quantities are complete.",
                arguments: [nameGaps.map { "\($0.ownerName): \($0.count)" }.joined(separator: ", ")],
                severity: .information
              )
            )
          }
          let targetsBelowMinimum = availability.lines.filter {
            $0.missingToTarget > 0
          }
          if !targetsBelowMinimum.isEmpty {
            inputWarnings.append(
              DomainWarning(
                code: "industry.warehouse-target-shortfall",
                format:
                  targetsBelowMinimum.count == 1
                    ? "%@ warehouse target is already below the configured minimum and therefore unavailable for allocation."
                    : "%@ warehouse targets are already below the configured minimum and therefore unavailable for allocation.",
                arguments: ["\(targetsBelowMinimum.count)"],
                severity: .information
              )
            )
          }
        } else {
          availableStock = [:]
          assetSource = nil
        }
        if let assetSource, availableStockOverride == nil {
          for allocation in existingReservations
          where allocation.source == assetSource
            || assetSource.kind == .warehouse
              && allocation.source.kind == .assetSnapshot
          {
            availableStock[allocation.typeID] = max(
              0,
              availableStock[allocation.typeID, default: 0]
                - allocation.quantity
            )
          }
        }
        if let availableStockOverride, manualStock.isEmpty {
          availableStock = availableStockOverride
          if assetSource == nil && !availableStockOverride.isEmpty {
            assetSource = StockSource(kind: .manual, reference: "explicit-project-warehouses")
          }
        }
        let configuredReaction =
          productionBasis.configuredReactionProfile ?? reactionProfile
        let acceptedProcurementPreferences = procurementPreferences.mapValues {
          preference in
          MaterialProcurementPreference(
            supplyMode: preference.supplyMode,
            purchaseLocation: mainPurchaseLocation,
            usesAvailableStockFirst: preference.usesAvailableStockFirst
          )
        }
        let calculationCatalog = MemoizedIndustryCatalog(
          base: PackagedVolumeSnapshotCatalog(
            base: planningCatalog,
            packagedVolumes: packagedVolumeSnapshot.value ?? [:]
          )
        )
        var purchaseMarkets: [PlannerPurchaseMarket]?
        var purchaseWarnings: [DomainWarning] = []
        if let purchaseLocationIDs {
          var selected: [PlannerPurchaseMarket] = []
          let homeLocation = configuredHomeHub?.location
          func addMarket(
            _ hub: TradingLocationConfiguration?,
            snapshot: MarketOrderSnapshot?,
            route: PlannerPurchaseRoute
          ) {
            guard let hub, purchaseLocationIDs.contains(hub.id),
              !selected.contains(where: {
                $0.location.representsSameLocation(as: hub.location)
              })
            else { return }
            guard let snapshot else {
              purchaseWarnings.append(
                DomainWarning(
                  code: "planner.purchase-market-unavailable",
                  format: "%@ could not be loaded and is not used for purchases.",
                  arguments: [hub.location.name],
                  severity: .warning
                )
              )
              return
            }
            let isHome =
              homeLocation?.representsSameLocation(as: hub.location) == true
            selected.append(
              PlannerPurchaseMarket(
                location: hub.location,
                snapshot: snapshot,
                route: isHome ? nil : route
              )
            )
          }
          addMarket(configuredMainHub, snapshot: values.0, route: .hub(.mainToHome))
          addMarket(configuredHomeHub, snapshot: homeMarket, route: .hub(.mainToHome))
          addMarket(
            configuredCoalitionHub,
            snapshot: coalitionMarket,
            route: .hub(.coalitionToHome)
          )
          for market in comparisonMarkets {
            var snapshot: MarketOrderSnapshot?
            switch comparisonLoads[market.id] {
            case .loaded(let loaded): snapshot = loaded
            case .reuseMain: snapshot = values.0
            case .cancelled: throw CancellationError()
            case .notConfigured, .unavailable, nil: break
            }
            addMarket(
              market,
              snapshot: snapshot,
              route: .market(id: market.id)
            )
          }
          purchaseMarkets = selected
        }
        stopwatch.lap(
          "stock-and-purchase-markets",
          "purchase-markets=\(purchaseMarkets?.count ?? 0)"
        )
        var productCharacterIDs: [Int64: Int64] = [:]
        for (name, characterID) in plannerProductCharacters {
          if let typeID = try? await planningCatalog.typeID(named: name) {
            productCharacterIDs[typeID] = characterID
          }
        }
        // Own Jump Freighter routes for every route without a service
        // (owner decision 29.11.2026), fuel from this plan's Main Hub book.
        var plannerBasis = productionBasis
        plannerBasis.logistics.resolvedSelfJumps = await resolveLogisticsSelfJumps(
          basis: productionBasis,
          capabilities: capabilities,
          isotopePrices: JumpFuelPriceBasis.prices(market: values.0)
        )
        let context = IndustryPlanningContext(
          manufacturingProfile: manufacturingProfile,
          reactionProfile: configuredReaction,
          productionBasis: plannerBasis,
          catalog: calculationCatalog,
          market: values.0,
          homeMarket: homeMarket,
          coalitionMarket: coalitionMarket,
          mainContractReferences: universeContractReferences,
          homeContractReferences:
            configuredHomeHub == nil ? nil : universeContractReferences,
          coalitionContractReferences:
            configuredCoalitionHub == nil ? nil : universeContractReferences,
          adjustedPrices: values.1,
          systemIndices: values.2,
          availableStock: availableStock,
          procurementPreferences: acceptedProcurementPreferences,
          defaultPurchaseLocation: mainPurchaseLocation,
          purchaseMarkets: purchaseMarkets,
          assetSource: assetSource,
          sdeBuild: active.buildNumber,
          snapshotIDs: snapshotIDs,
          inputWarnings: inputWarnings + purchaseWarnings,
          homeMarketWarnings: homeMarketWarnings,
          coalitionMarketWarnings: coalitionMarketWarnings,
          contractReferenceWarnings: contractReferenceWarnings,
          salesTaxRate: configuredMainHub.marketTaxes.effectiveSalesTaxRate,
          brokerFeeRate: configuredMainHub.marketTaxes.effectiveBrokerFeeRate,
          homeSalesTaxRate:
            configuredHomeHub?.marketTaxes.effectiveSalesTaxRate,
          homeBrokerFeeRate:
            configuredHomeHub?.marketTaxes.effectiveBrokerFeeRate,
          coalitionSalesTaxRate:
            configuredCoalitionHub?.marketTaxes.effectiveSalesTaxRate,
          coalitionBrokerFeeRate:
            configuredCoalitionHub?.marketTaxes.effectiveBrokerFeeRate,
          blueprintCostAllocations: blueprintCostAllocations,
          requiresCompleteBlueprintCosts: requiresCompleteBlueprintCosts,
          productionEfficiencies: productionEfficiencies,
          blueprintSupplyPlans: blueprintSupplyPlans,
          planID: blueprintSupplyPlans.values.compactMap(\.planID).first,
          characterCapabilities: capabilities,
          jumpFreighterRoute: loadedJumpFreighterRoute.route,
          jumpFreighterRouteWarnings: loadedJumpFreighterRoute.warnings,
          capitalJumpRoutes: loadedJumpFreighterRoute.capitalRoutes,
          capitalJumpRouteWarnings: loadedJumpFreighterRoute.capitalWarnings,
          jobSplitting: jobSplitting,
          automaticSupply: automaticSupply,
          manualSupplyTypeIDs: manualSupplyTypeIDs,
          formulaShipments: formulaShipments,
          stockReferenceProductionCost: stockReferenceProductionCost,
          jobCharacters: plannerCharacters.isEmpty
            ? nil
            : IndustryJobCharacterAssignment(
              productCharacterIDs: productCharacterIDs,
              characters: plannerCharacters,
              capabilities: capabilities,
              structures: productionBasis.structures
            ),
          logisticsChargeMode: logisticsChargeMode
        )
        let calculatedPlan = try await planner.plan(
          preparation: preparation,
          context: context
        )
        let passes =
          (PlannerCalculationMetrics.current?.count(of: .planPasses) ?? 0)
          - passesBefore
        stopwatch.lap("plan", "passes=\(passes)")
        stopwatch.finish(
          "esi: "
            + measuringESITransport.snapshot().subtracting(esiBefore).summary()
        )
        try Task.checkCancellation()
        guard calculationGeneration == plannerCalculationGeneration else {
          return
        }
        calculated = calculatedPlan
      }
    }
    if providedSession == nil { await session.cancelAll() }
    return calculated
  }

  /// Releases cached ESI bodies once a whole Planner click has finished. The
  /// click's later trees and calculations still find the order books of its
  /// first passes in memory.
  func finishPlannerClick() async {
    await esi.trimCachedResponses(
      toMaximumBytes: Self.plannerESICacheRetainedBytes
    )
  }

  // MARK: Data of one Planner click (ANALYSE_2026-11-02, A3)

  /// Starts every load of a Planner click at once: markets and prices of the
  /// trees and calculations, the Home, Coalition and comparison markets, the
  /// contract reference and the Blueprint and formula markets of every
  /// buildable type. The trees and calculations of the click take their data
  /// from `session`; whatever is missing they load themselves.
  func prefetchPlannerClickData(
    _ session: PlannerClickDataCache,
    input: String,
    purchaseLocationIDs: Set<UUID>?,
    authorizations: [AuthorizationSnapshot],
    clientID: String
  ) async {
    guard let active = try? await catalog.activeSDEVersion(),
      let mainHub = productionBasis.mainTradingLocation,
      mainHub.location.kind == .npcTradeHub,
      let regionID = mainHub.location.regionID,
      let locationID = mainHub.location.locationID,
      let preparedInput = try? await plannerInputPreparation(
        input: input,
        sdeBuild: active.buildNumber,
        sdeContentSHA256: active.contentSHA256,
        includeCompressedOreOptions:
          productionBasis.compressedOreRefining.isEnabled,
        // Own jumps can serve every route since 29.11.2026.
        includeJumpFuelIsotopes:
          productionBasis.logistics.jumpFreighter.isEnabled,
        calculationGeneration: plannerCalculationGeneration
      ),
      let loads = try? await plannerClickLoads(
        preparedInput,
        regionID: regionID,
        locationID: locationID
      )
    else { return }
    let typeIDs = preparedInput.preparation.marketTypeIDs
    await session.prefetch(loads.market)
    await session.prefetch(loads.adjustedPrices)
    await session.prefetch(loads.systemIndices)
    await session.prefetch(loads.packagedVolumes)
    await session.prefetch(loads.blueprintMarket)
    if !loads.formulaCandidates.isEmpty {
      await session.prefetch(loads.formulaMarket)
    }
    if let contractOffers = loads.contractOffers {
      await session.prefetch(contractOffers)
    }
    let hubs =
      [productionBasis.homeTradingLocation, productionBasis.coalitionTradingLocation]
      + plannerComparisonMarkets(purchaseLocationIDs)
    for hub in hubs {
      await session.prefetch(
        plannerSecondaryLoad(
          typeIDs: typeIDs,
          mainHub: mainHub,
          targetHub: hub,
          authorizations: authorizations,
          clientID: clientID
        )
      )
    }
    await session.prefetch(
      plannerContractReferenceClickLoad(
        typeIDs: preparedInput.preparation.requestedProductTypeIDs,
        targetHub: mainHub
      )
    )
  }

  /// Comparison markets load only when chosen; they serve purchases alone.
  private func plannerComparisonMarkets(
    _ purchaseLocationIDs: Set<UUID>?
  ) -> [TradingLocationConfiguration] {
    purchaseLocationIDs.map { ids in
      productionBasis.comparisonPurchaseLocations.filter { ids.contains($0.id) }
    } ?? []
  }

  /// The loads that the trees and calculations of a click share. Each key
  /// names exactly what is loaded.
  private struct PlannerClickLoads {
    let market: PlannerClickLoad<MarketOrderSnapshot>
    let adjustedPrices: PlannerClickLoad<[Int64: AdjustedPrice]>
    let systemIndices: PlannerClickLoad<[IndustrySystemIndex]>
    let packagedVolumes: PlannerClickLoad<Sourced<[Int64: Double]>>
    /// Blueprints and formulas of every buildable type of the graph; a tree
    /// takes exactly its own types from them.
    let blueprintCandidates: Set<Int64>
    let formulaCandidates: Set<Int64>
    let blueprintMarket: PlannerClickLoad<MarketOrderSnapshot>
    let formulaMarket: PlannerClickLoad<MarketOrderSnapshot>
    let contractOffers: PlannerClickLoad<PlannerContractOffers>?
  }

  private func plannerClickLoads(
    _ preparedInput: PlannerInputPreparationCacheEntry,
    regionID: Int64,
    locationID: Int64
  ) async throws -> PlannerClickLoads {
    var blueprints = Set<Int64>()
    var formulas = Set<Int64>()
    for typeID in preparedInput.preparation.marketTypeIDs {
      guard
        let definition = try await preparedInput.catalog.productionDefinition(
          productTypeID: typeID
        ),
        definition.activity.kind != .invention
      else { continue }
      blueprints.insert(definition.blueprintTypeID)
      if definition.activity.kind == .reaction {
        formulas.insert(definition.blueprintTypeID)
      }
    }
    let typeIDs = preparedInput.preparation.marketTypeIDs
    let blueprintCandidates = blueprints
    let formulaCandidates = formulas
    let esi = esi
    let volumes = universeTypeVolumeService
    let indexer = publicContractIndexer
    let typeKey = Self.plannerClickKey(typeIDs)
    return PlannerClickLoads(
      market: plannerMarketClickLoad(
        typeIDs: typeIDs,
        regionID: regionID,
        locationID: locationID
      ),
      adjustedPrices: PlannerClickLoad(key: "adjusted-prices") {
        try await TradeHubMarketService(esi: esi).adjustedPrices()
      },
      systemIndices: PlannerClickLoad(key: "system-indices") {
        try await TradeHubMarketService(esi: esi).industrySystems()
      },
      packagedVolumes: PlannerClickLoad(key: "volumes|\(typeKey)") {
        try await volumes.volumes(for: typeIDs)
      },
      blueprintCandidates: blueprintCandidates,
      formulaCandidates: formulaCandidates,
      blueprintMarket: plannerMarketClickLoad(
        typeIDs: blueprintCandidates,
        regionID: regionID,
        locationID: locationID
      ),
      formulaMarket: PlannerClickLoad(
        key: "formula-market|\(regionID)|\(locationID)|\(Self.plannerClickKey(formulaCandidates))"
      ) {
        try await TradeHubMarketService(esi: esi).regionWideSellOrderSnapshot(
          typeIDs: formulaCandidates,
          regionID: regionID,
          referenceLocationID: locationID
        )
      },
      contractOffers: indexer.map { indexer in
        PlannerClickLoad(
          key: "contract-offers|\(locationID)|\(Self.plannerClickKey(blueprintCandidates))"
        ) {
          let snapshot = try await indexer.includedOfferSnapshot(
            typeIDs: blueprintCandidates,
            startLocationID: locationID,
            limitPerType: 500
          )
          return PlannerContractOffers(
            offers: snapshot.offers,
            progress: snapshot.progress
          )
        }
      }
    )
  }

  private func plannerMarketClickLoad(
    typeIDs: Set<Int64>,
    regionID: Int64,
    locationID: Int64
  ) -> PlannerClickLoad<MarketOrderSnapshot> {
    let esi = esi
    return PlannerClickLoad(
      key: "market|\(regionID)|\(locationID)|\(Self.plannerClickKey(typeIDs))"
    ) {
      try await TradeHubMarketService(esi: esi).orderSnapshot(
        typeIDs: typeIDs,
        regionID: regionID,
        locationID: locationID
      )
    }
  }

  private func plannerSecondaryLoad(
    typeIDs: Set<Int64>,
    mainHub: TradingLocationConfiguration,
    targetHub: TradingLocationConfiguration?,
    authorizations: [AuthorizationSnapshot],
    clientID: String
  ) -> PlannerClickLoad<PlannerSecondaryMarketLoad> {
    let target = targetHub.map { "\($0.id)|\($0.location.id)" } ?? "none"
    return PlannerClickLoad(
      key: "hub|\(mainHub.location.id)|\(target)|\(Self.plannerClickKey(typeIDs))"
    ) { [weak self] in
      guard let self else { return .cancelled }
      return await self.plannerSecondaryMarketLoad(
        typeIDs: typeIDs,
        mainHub: mainHub,
        targetHub: targetHub,
        authorizations: authorizations,
        clientID: clientID
      )
    }
  }

  /// A Home, Coalition or comparison market of the click. An unavailable or
  /// cancelled load is not kept, so the next pass asks again as before.
  private func plannerSecondaryValue(
    _ session: PlannerClickDataCache,
    _ load: PlannerClickLoad<PlannerSecondaryMarketLoad>
  ) async -> PlannerSecondaryMarketLoad {
    let value: PlannerSecondaryMarketLoad
    do {
      value = try await session.value(load)
    } catch {
      return .cancelled
    }
    switch value {
    case .unavailable, .cancelled: await session.forget(load.key)
    case .notConfigured, .reuseMain, .loaded: break
    }
    return value
  }

  private func plannerContractReferenceClickLoad(
    typeIDs: Set<Int64>,
    targetHub: TradingLocationConfiguration?
  ) -> PlannerClickLoad<PlannerContractReferenceLoad> {
    PlannerClickLoad(
      key: "contract-reference|\(targetHub != nil)|\(Self.plannerClickKey(typeIDs))"
    ) { [weak self] in
      guard let self else { return .cancelled }
      return await self.plannerContractReferenceLoad(
        typeIDs: typeIDs,
        targetHub: targetHub
      )
    }
  }

  private func plannerContractReferenceValue(
    _ session: PlannerClickDataCache,
    _ load: PlannerClickLoad<PlannerContractReferenceLoad>
  ) async -> PlannerContractReferenceLoad {
    let value: PlannerContractReferenceLoad
    do {
      value = try await session.value(load)
    } catch {
      return .cancelled
    }
    switch value {
    case .unavailable, .cancelled: await session.forget(load.key)
    case .notConfigured, .loaded: break
    }
    return value
  }

  /// Packaged volumes of the click; an incomplete result is asked for again
  /// by the next pass.
  private func plannerVolumesValue(
    _ session: PlannerClickDataCache,
    _ load: PlannerClickLoad<Sourced<[Int64: Double]>>
  ) async throws -> Sourced<[Int64: Double]> {
    let value = try await session.value(load)
    if value.state != .fresh { await session.forget(load.key) }
    return value
  }

  /// Order books of the chosen comparison markets, loaded in parallel.
  private func plannerComparisonMarketLoads(
    _ session: PlannerClickDataCache,
    _ markets: [TradingLocationConfiguration],
    typeIDs: Set<Int64>,
    mainHub: TradingLocationConfiguration,
    authorizations: [AuthorizationSnapshot],
    clientID: String
  ) async -> [UUID: PlannerSecondaryMarketLoad] {
    let loads = markets.map { market in
      (
        market.id,
        plannerSecondaryLoad(
          typeIDs: typeIDs,
          mainHub: mainHub,
          targetHub: market,
          authorizations: authorizations,
          clientID: clientID
        )
      )
    }
    return await withTaskGroup(of: (UUID, PlannerSecondaryMarketLoad).self) { group in
      for (id, load) in loads {
        group.addTask { (id, await self.plannerSecondaryValue(session, load)) }
      }
      var results: [UUID: PlannerSecondaryMarketLoad] = [:]
      for await (id, load) in group { results[id] = load }
      return results
    }
  }

  private static func plannerClickKey(_ typeIDs: Set<Int64>) -> String {
    typeIDs.sorted().map(String.init).joined(separator: ",")
  }

  private func plannerInputPreparation(
    input: String,
    sdeBuild: Int,
    sdeContentSHA256: String,
    includeCompressedOreOptions: Bool,
    includeJumpFuelIsotopes: Bool,
    calculationGeneration: Int
  ) async throws -> PlannerInputPreparationCacheEntry {
    let key = PlannerInputPreparationCacheKey(
      sdeBuild: sdeBuild,
      sdeContentSHA256: sdeContentSHA256,
      input: input,
      includesCompressedOreOptions: includeCompressedOreOptions,
      includesJumpFuelIsotopes: includeJumpFuelIsotopes
    )
    if let cached = plannerInputPreparationCache, cached.key == key {
      return cached
    }

    let memoizedCatalog = MemoizedIndustryCatalog(base: catalog)
    let preparation = try await IndustryPlanner().prepare(
      input: input,
      catalog: memoizedCatalog,
      includeCompressedOreOptions: includeCompressedOreOptions,
      includeJumpFuelIsotopes: includeJumpFuelIsotopes
    )
    let entry = PlannerInputPreparationCacheEntry(
      key: key,
      catalog: memoizedCatalog,
      preparation: preparation
    )
    if calculationGeneration == plannerCalculationGeneration {
      plannerInputPreparationCache = entry
    }
    return entry
  }

  // MARK: Logistics: service or own jump (owner decision 29.11.2026)

  /// Own Jump Freighter routes for every route that needs one: automatic
  /// DOTLAN routes between the market systems, from or to the jump point of
  /// a high-security market; fuel from the given isotope prices.
  func resolveLogisticsSelfJumps(
    basis: ProductionBasis,
    capabilities: [CharacterCapabilitySnapshot],
    isotopePrices: (prices: [JumpFuelPriceEntry], average: Double)?
  ) async -> [LogisticsSelfJumpEntry] {
    let keys = basis.selfJumpRequirements()
    guard !keys.isEmpty else { return [] }
    func all(_ warning: DomainWarning) -> [LogisticsSelfJumpEntry] {
      keys.map { LogisticsSelfJumpEntry(key: $0, resolution: .unavailable(warning)) }
    }
    let configuration = basis.logistics.jumpFreighter
    guard configuration.isEnabled,
      let capacity = configuration.effectiveUsableCargoCapacityM3
    else { return all(LogisticsSelfJumpWarning.disabled()) }
    guard
      let pilot = JumpFreighterPilotSelector.select(
        configuration: configuration,
        capabilities: capabilities
      )
    else { return all(LogisticsSelfJumpWarning.pilotUnavailable()) }
    guard let isotopePrices else {
      return all(LogisticsSelfJumpWarning.isotopePriceUnavailable())
    }
    let routes = keys.compactMap { key in
      basis.logisticsEndpoints(for: key).map { (key, $0.origin, $0.destination) }
    }
    let systemIDs = Set(
      routes.flatMap { [$0.1.location.solarSystemID, $0.2.location.solarSystemID] }
        .compactMap { $0 }
    )
    let securities = await solarSystemSearch.securityStatuses(for: systemIDs).value ?? [:]
    var entries: [LogisticsSelfJumpEntry] = []
    for (key, origin, destination) in routes {
      let resolution: LogisticsSelfJumpResolution
      switch (
        await selfJumpEndpoint(origin, basis: basis, securities: securities),
        await selfJumpEndpoint(destination, basis: basis, securities: securities)
      ) {
      case (.failure(let failure), _), (_, .failure(let failure)):
        resolution = .unavailable(failure.warning)
      case (.success(let start), .success(let end)):
        let request = JumpRouteRequest(
          originSystemName: start.name,
          destinationSystemName: end.name,
          hull: configuration.hull,
          pilot: pilot
        )
        do {
          let route = try await dotlanJumpRouteService.route(for: request)
          resolution = .tariff(
            LogisticsSelfJumpTariff(
              route: route,
              usableCargoCapacityM3: capacity,
              isotopePrices: isotopePrices.prices,
              averageIsotopeUnitPrice: isotopePrices.average,
              originJumpPoint: start.jumpPoint,
              destinationJumpPoint: end.jumpPoint
            )
          )
        } catch {
          resolution = .unavailable(LogisticsSelfJumpWarning.routeUnavailable())
        }
      }
      entries.append(LogisticsSelfJumpEntry(key: key, resolution: resolution))
    }
    return entries
  }

  private struct SelfJumpEndpointFailure: Error {
    let warning: DomainWarning
  }

  /// Where the own Jump Freighter starts or ends at `market`: its configured
  /// jump point, otherwise the market's own system unless it is in high
  /// security.
  private func selfJumpEndpoint(
    _ market: TradingLocationConfiguration,
    basis: ProductionBasis,
    securities: [Int64: Double]
  ) async -> Result<(name: String, jumpPoint: String?), SelfJumpEndpointFailure> {
    let systemID: Int64
    switch LogisticsSelfJumpEndpoint.decide(
      market: market,
      jumpPoint: basis.logistics.jumpPoint(for: market.id),
      securityStatus: market.location.solarSystemID.flatMap { securities[$0] }
    ) {
    case .jumpPoint(let name):
      return .success((name, name))
    case .unavailable(let warning):
      return .failure(SelfJumpEndpointFailure(warning: warning))
    case .ownSystem(let id):
      systemID = id
    }
    guard let details = try? await solarSystemSearch.details(systemID: systemID) else {
      return .failure(SelfJumpEndpointFailure(warning: LogisticsSelfJumpWarning.systemUnresolved()))
    }
    return .success((details.name, nil))
  }

  /// Own Jump Freighter routes of the saved settings for views that price
  /// synchronously (Reactions, Trade, scans); refreshed when the logistics
  /// settings, characters or the Main Hub market change.
  private(set) var logisticsSelfJumps: [LogisticsSelfJumpEntry] = []

  func refreshLogisticsSelfJumps() async {
    let prices = mainHubMarketState?.value.flatMap {
      JumpFuelPriceBasis.prices(summary: $0)
    }
    logisticsSelfJumps = await resolveLogisticsSelfJumps(
      basis: productionBasis,
      capabilities: rememberedCapabilities,
      isotopePrices: prices
    )
  }

  /// The saved logistics settings ready for pricing with the cached own
  /// Jump Freighter routes.
  func pricingLogistics(
    chargeMode: LogisticsContractChargeMode? = nil
  ) -> LogisticsConfiguration {
    productionBasis.resolvedLogistics(chargeMode: chargeMode, selfJumps: logisticsSelfJumps)
  }

  /// Own Jump Freighter routes of an unsaved logistics draft for the route
  /// overview of the settings.
  func logisticsSelfJumps(
    forDraft draft: LogisticsConfiguration
  ) async -> (basis: ProductionBasis, selfJumps: [LogisticsSelfJumpEntry]) {
    var basis = productionBasis
    basis.logistics = draft
    let prices = mainHubMarketState?.value.flatMap {
      JumpFuelPriceBasis.prices(summary: $0)
    }
    let entries = await resolveLogisticsSelfJumps(
      basis: basis,
      capabilities: rememberedCapabilities,
      isotopePrices: prices
    )
    return (basis, entries)
  }

  /// Security status of the given solar systems; unknown ones are missing.
  func logisticsSecurityStatuses(for systemIDs: Set<Int64>) async -> [Int64: Double] {
    await solarSystemSearch.securityStatuses(for: systemIDs).value ?? [:]
  }

  /// Solar-system names the one-time logistics layout migration used; the
  /// startup step stores the migrated settings with the same names.
  private(set) var logisticsMigrationSystemNames: [Int64: String] = [:]

  /// Moves complete per-route fallback prices into service routes and a
  /// Main-leg jump profile into the Main Hub's jump point (owner decision
  /// 29.11.2026). Names come from ESI; unnamed systems stay unmigrated.
  func migrateLogisticsLayout() async {
    let needsNames =
      productionBasis.logistics.hubTransport.legSettings.contains { $0.service.isComplete }
      || (productionBasis.logistics.marketRoutes ?? []).contains { $0.service.isComplete }
    var names: [Int64: String] = [:]
    if needsNames {
      for systemID in productionBasis.logisticsMigrationSystemIDs {
        if let details = try? await solarSystemSearch.details(systemID: systemID) {
          names[systemID] = details.name
        }
      }
    }
    logisticsMigrationSystemNames = names
    productionBasis.migrateLogisticsLayout(systemNames: names)
  }

  /// Self-jump routes of produced capitals from the Home Hub to the Coalition
  /// Hub. Cargo uses the resolved own Jump Freighter tariff since 29.11.2026;
  /// capitals start and end like it: at the configured jump point of a
  /// high-security hub, otherwise in the hub's own system (owner decision
  /// 30.11.2026). Internal for `CapitalJumpPointTests`.
  func plannerJumpFreighterRouteLoad(
    configuration: JumpFreighterLogisticsConfiguration,
    homeHub: TradingLocationConfiguration?,
    coalitionHub: TradingLocationConfiguration?,
    capabilities: [CharacterCapabilitySnapshot],
    capitalProducts: [CapitalSelfJumpProduct]
  ) async -> PlannerJumpFreighterRouteLoad {
    guard configuration.isEnabled, !capitalProducts.isEmpty,
      let homeHub, let coalitionHub,
      !homeHub.location.representsSameLocation(as: coalitionHub.location)
    else { return .notRequired }
    let systemIDs = Set(
      [homeHub.location.solarSystemID, coalitionHub.location.solarSystemID].compactMap { $0 }
    )
    let securities = await solarSystemSearch.securityStatuses(for: systemIDs).value ?? [:]
    let endpoints: (origin: String, destination: String)
    switch (
      await selfJumpEndpoint(homeHub, basis: productionBasis, securities: securities),
      await selfJumpEndpoint(coalitionHub, basis: productionBasis, securities: securities)
    ) {
    case (.failure(let failure), _), (_, .failure(let failure)):
      return capitalRoutesUnavailable(capitalProducts, warning: failure.warning)
    case (.success(let start), .success(let end)):
      endpoints = (start.name, end.name)
    }

    var capitalRoutes: [Int64: Sourced<CapitalJumpRouteSnapshot>] = [:]
    var capitalWarnings: [DomainWarning] = []
    if let capitalPilot = CapitalJumpPilotSelector.select(
      configuration: configuration,
      capabilities: capabilities
    ) {
      for product in capitalProducts {
        do {
          guard product.routeClass != nil else {
            throw DOTLANJumpRouteError.invalidFixedRoute
          }
          let request = CapitalJumpRouteRequest(
            originSystemName: endpoints.origin,
            destinationSystemName: endpoints.destination,
            capitalTypeID: product.typeID,
            capitalName: product.name,
            pilot: capitalPilot
          )
          let route = try await dotlanJumpRouteService.route(for: request)
          capitalRoutes[product.typeID] = Sourced(
            state: .fresh,
            value: route,
            source: route.source,
            diagnostics: []
          )
        } catch {
          let source = SourceIdentity(
            provider: "DOTLAN EveMaps",
            version: CapitalJumpRouteSnapshot.providerVersion
          )
          capitalRoutes[product.typeID] = Sourced(
            state: .unavailable,
            value: nil,
            source: source,
            diagnostics: ["capital-self-jump.dotlan-unavailable"]
          )
          capitalWarnings.append(
            DomainWarning(
              code:
                "capital-self-jump.dotlan-unavailable.\(product.typeID)",
              message:
                "DOTLAN did not return a verifiable self-jump route for one produced capital. The hull remains excluded from Jump Freighter cargo and its Coalition Hub transport cost remains unavailable.",
              severity: .blocking,
              source: source
            )
          )
        }
      }
    } else {
      capitalWarnings.append(
        DomainWarning(
          code: "capital-self-jump.pilot-unavailable",
          message:
            configuration.pilotCharacterID == nil
            ? "No character with fresh synchronized jump-range skills is available for the produced capital self-jumps."
            : "The selected jump pilot is missing, stale or has no synchronized jump-range skill.",
          severity: .blocking
        )
      )
    }
    return PlannerJumpFreighterRouteLoad(
      route: nil,
      warnings: [],
      capitalRoutes: capitalRoutes,
      capitalWarnings: capitalWarnings
    )
  }

  /// Every produced capital stays unavailable with the endpoint's reason,
  /// e.g. a high-security hub without a jump point.
  private func capitalRoutesUnavailable(
    _ products: [CapitalSelfJumpProduct],
    warning: DomainWarning
  ) -> PlannerJumpFreighterRouteLoad {
    let source = SourceIdentity(
      provider: "DOTLAN EveMaps",
      version: CapitalJumpRouteSnapshot.providerVersion
    )
    var routes: [Int64: Sourced<CapitalJumpRouteSnapshot>] = [:]
    for product in products {
      routes[product.typeID] = Sourced(
        state: .unavailable,
        value: nil,
        source: source,
        diagnostics: [warning.code]
      )
    }
    return PlannerJumpFreighterRouteLoad(
      route: nil,
      warnings: [],
      capitalRoutes: routes,
      capitalWarnings: [warning]
    )
  }

  private func beginInteractivePlannerCalculation(id: Int) {
    let automaticWork =
      interactivePlannerWorkCoordinator.beginPlannerCalculation(id: id)

    mainHubMarketAutomationTask?.cancel()
    mainHubMarketAutomationTask = nil
    mainHubMarketNextAutomaticRunAt = nil
    if automaticWork.contains(.mainHubMarket) {
      automaticMainHubScanNeedsResume = true
      mainHubMarketAutomaticScanTask?.cancel()
    }

    publicContractAutomationTask?.cancel()
    publicContractAutomationTask = nil
    publicContractNextAutomaticRunAt = nil
    if automaticWork.contains(.publicContracts) {
      publicContractSyncTask?.cancel()
    }
  }

  /// Covers Planner preparation that happens before `calculate` enters its
  /// own nested operation. Keeping this session active prevents automatic
  /// market and contract refreshes from competing with BPO/BPC resolution.
  func beginInteractivePlannerPreparation() -> Int {
    plannerCalculationGeneration &+= 1
    let id = plannerCalculationGeneration
    beginInteractivePlannerCalculation(id: id)
    return id
  }

  func finishInteractivePlannerPreparation(id: Int) {
    finishInteractivePlannerCalculation(id: id)
  }

  private func finishInteractivePlannerCalculation(id: Int) {
    guard
      interactivePlannerWorkCoordinator.finishPlannerCalculation(id: id)
    else { return }

    if automaticMainHubScanNeedsResume,
      interactivePlannerWorkCoordinator.canSchedule(.mainHubMarket)
    {
      automaticMainHubScanNeedsResume = false
      scheduleAutomaticMainHubMarketRefresh(
        retryAfter: ManufacturingOpportunityAutomaticRefreshPolicy.startupDelay
      )
    } else {
      scheduleAutomaticMainHubMarketRefresh()
    }

    guard publicContractAutomaticUpdatesEnabled else { return }
    Task(priority: .utility) { [weak self] in
      await self?.scheduleAutomaticPublicContractSynchronization()
    }
  }

  private func plannerMarketSnapshot(
    typeIDs: Set<Int64>,
    location: ProcurementLocation,
    preferredTraderCharacterID: Int64?,
    authorizations: [AuthorizationSnapshot],
    clientID: String
  ) async throws -> MarketOrderSnapshot {
    let marketService = TradeHubMarketService(esi: esi)
    switch location.kind {
    case .npcTradeHub:
      guard let regionID = location.regionID,
        let locationID = location.locationID
      else { throw ESIError.notFound }
      return try await marketService.orderSnapshot(
        typeIDs: typeIDs,
        regionID: regionID,
        locationID: locationID
      )
    case .playerStructure:
      guard let structureID = location.locationID,
        let systemID = location.solarSystemID
      else { throw ESIError.notFound }
      let authorization = await marketStructureAuthorization(
        authorizations: authorizations,
        clientID: clientID
      )
      guard case .available(let leasesByCharacterID) = authorization else {
        switch authorization {
        case .missingScope:
          throw ESIError.missingScope(
            TradeHubMarketService.structureMarketScope
          )
        case .authorizationRequired, .unavailable, .available:
          throw ESIError.authorizationRequired
        }
      }
      let system = try await solarSystemSearch.details(systemID: systemID)
      let leases = leasesByCharacterID.values.sorted {
        if $0.characterID == preferredTraderCharacterID { return true }
        if $1.characterID == preferredTraderCharacterID { return false }
        return $0.characterID < $1.characterID
      }
      var lastError: Error = ESIError.authorizationRequired
      for lease in leases {
        do {
          return try await marketService.structureOrderSnapshot(
            typeIDs: typeIDs,
            regionID: system.regionID,
            systemID: systemID,
            structureID: structureID,
            lease: lease
          )
        } catch is CancellationError {
          throw CancellationError()
        } catch ESIError.cancelled {
          throw CancellationError()
        } catch {
          lastError = error
        }
      }
      throw lastError
    case .legacy:
      throw ESIError.notFound
    }
  }

  private func plannerSecondaryMarketLoad(
    typeIDs: Set<Int64>,
    mainHub: TradingLocationConfiguration,
    targetHub: TradingLocationConfiguration?,
    authorizations: [AuthorizationSnapshot],
    clientID: String
  ) async -> PlannerSecondaryMarketLoad {
    guard let targetHub else { return .notConfigured }
    if mainHub.location.representsSameLocation(as: targetHub.location) {
      return .reuseMain
    }
    do {
      return .loaded(
        try await plannerMarketSnapshot(
          typeIDs: typeIDs,
          location: targetHub.location,
          preferredTraderCharacterID: targetHub.marketTaxes.traderCharacterID,
          authorizations: authorizations,
          clientID: clientID
        )
      )
    } catch is CancellationError {
      return .cancelled
    } catch ESIError.cancelled {
      return .cancelled
    } catch {
      return .unavailable
    }
  }

  private func plannerContractReferenceLoad(
    typeIDs: Set<Int64>,
    targetHub: TradingLocationConfiguration?
  ) async -> PlannerContractReferenceLoad {
    guard let targetHub else { return .notConfigured }
    guard publicContractStoreState == .ready,
      let publicContractIndexer
    else { return .unavailable }
    _ = targetHub
    do {
      let limitPerType = 500
      let snapshot = try await publicContractIndexer.includedOfferSnapshot(
        typeIDs: typeIDs,
        limitPerType: limitPerType
      )
      return .loaded(
        PublicContractReferenceSnapshot.projectUniverseWide(
          offers: snapshot.offers,
          progress: snapshot.progress,
          limitPerType: limitPerType,
          allowedRegionIDs: publicContractRegionScope
        )
      )
    } catch is CancellationError {
      return .cancelled
    } catch {
      return .unavailable
    }
  }

  func manufacturingProductionTree(
    productName: String,
    targetQuantity: Int64,
    materialEfficiency: Int,
    timeEfficiency: Int,
    assetWarehouse: AssetWarehouse,
    warehouseHasSnapshot: Bool,
    stockTargets: [Int64: Int64] = [:],
    existingReservations: [StockAllocation] = [],
    existingBlueprintReservations: [BlueprintRunReservation] = [],
    procurementPreferences: [Int64: MaterialProcurementPreference] = [:],
    blueprintInventories: [OwnedBlueprintInventory] = [],
    blueprintActions: [Int64: ProductionTreeBlueprintAction] = [:],
    blueprintManualCosts: [Int64: Double] = [:],
    productionEfficiencies: [Int64: IndustryProductionEfficiency] = [:],
    preferredBlueprintSources: [Int64: [BlueprintSourceReference]] = [:],
    loyaltyStoreBlueprintTypeIDs: Set<Int64> = [],
    plannerInputOverride: String? = nil,
    requiresCompleteBlueprintCostsInSelectedPlan: Bool = true,
    availableStockOverride: [Int64: Int64]? = nil,
    usesExactPlannerPreferences: Bool = false,
    automaticSupply: Bool = false,
    minimumBlueprintRuns: [Int64: Int] = [:],
    logisticsChargeMode: LogisticsContractChargeMode? = nil,
    session providedSession: PlannerClickDataCache? = nil
  ) async throws -> ManufacturingProductionTreeSnapshot {
    let session = providedSession ?? PlannerClickDataCache()
    defer {
      if providedSession == nil {
        Task { await session.cancelAll() }
      }
    }
    guard targetQuantity > 0,
      (0...10).contains(materialEfficiency),
      (0...20).contains(timeEfficiency)
    else { throw ManufacturingOpportunityError.invalidSettings }
    PlannerCalculationMetrics.count(.productionTrees)
    var stopwatch = PerformanceStopwatch("planner.tree")
    let esiBefore = measuringESITransport.snapshot()
    let passesBefore =
      PlannerCalculationMetrics.current?.count(of: .planPasses) ?? 0
    guard let active = try await catalog.activeSDEVersion() else {
      throw StaticCatalogError.noActiveCatalog
    }
    guard let configuredMainHub = productionBasis.mainTradingLocation,
      configuredMainHub.location.kind == .npcTradeHub,
      let mainRegionID = configuredMainHub.location.regionID,
      let mainLocationID = configuredMainHub.location.locationID
    else { throw ESIError.notFound }

    let input: String
    if let plannerInputOverride {
      let parsed = ProductionInputParser.parse(plannerInputOverride)
      guard parsed.isValid else {
        throw ManufacturingOpportunityError.invalidSettings
      }
      input = ProductionInputFormatter.format(parsed.requests)
    } else {
      guard let wantedQuantity = Int(exactly: targetQuantity) else {
        throw ManufacturingOpportunityError.invalidSettings
      }
      let request = ProductionRequestLine(
        lineNumber: 1,
        productName: productName,
        wantedQuantity: wantedQuantity,
        materialEfficiency: materialEfficiency,
        timeEfficiency: timeEfficiency
      )
      input = ProductionInputFormatter.format([request])
    }
    let planner = IndustryPlanner()
    let preparedInput = try await plannerInputPreparation(
      input: input,
      sdeBuild: active.buildNumber,
      sdeContentSHA256: active.contentSHA256,
      includeCompressedOreOptions:
        productionBasis.compressedOreRefining.isEnabled,
      // Own jumps can serve every route since 29.11.2026.
      includeJumpFuelIsotopes:
        productionBasis.logistics.jumpFreighter.isEnabled,
      calculationGeneration: plannerCalculationGeneration
    )
    let planningCatalog = preparedInput.catalog
    let preparation = preparedInput.preparation
    let typeIDs = preparation.marketTypeIDs
    stopwatch.lap("prepare-input", "types=\(typeIDs.count)")
    let clickLoads = try await plannerClickLoads(
      preparedInput,
      regionID: mainRegionID,
      locationID: mainLocationID
    )
    async let marketValue = session.value(clickLoads.market)
    async let adjustedValue = session.value(clickLoads.adjustedPrices)
    async let systemsValue = session.value(clickLoads.systemIndices)
    async let packagedVolumeValue = plannerVolumesValue(
      session,
      clickLoads.packagedVolumes
    )
    let (market, adjusted, systems, packagedVolumeSnapshot) =
      try await (
        marketValue,
        adjustedValue,
        systemsValue,
        packagedVolumeValue
      )
    stopwatch.lap("load-markets-prices")

    var allocatableStock: [Int64: Int64] = [:]
    var snapshotIDs: [UUID] = [
      packagedVolumeSnapshot.source.snapshotID
    ]
    var inputWarnings = packagedVolumeWarnings(packagedVolumeSnapshot)
    let warehouseSource: StockSource?
    if warehouseHasSnapshot {
      let availability = assetWarehouse.availability(
        targetQuantities: stockTargets
      )
      allocatableStock = availability.allocatableQuantities
      snapshotIDs = assetWarehouse.snapshotIDs
      warehouseSource = StockSource(
        kind: .warehouse,
        reference: "production-activity-locations"
      )
      if assetWarehouse.stockRelevantSourceStates.contains(where: { $0 != .fresh }) {
        inputWarnings.append(
          DomainWarning(
            code: "production-tree.warehouse-not-fresh",
            message:
              "At least one production-warehouse source is not fresh. Its retained quantities remain visible with provenance.",
            severity: .warning
          )
        )
      }
    } else {
      warehouseSource = nil
      inputWarnings.append(
        DomainWarning(
          code: "production-tree.warehouse-unavailable",
          message:
            "Production-warehouse coverage is unavailable and is not treated as zero stock.",
          severity: .warning
        )
      )
    }
    if warehouseSource != nil {
      for allocation in existingReservations
      where allocation.source.kind == .warehouse
        || allocation.source.kind == .assetSnapshot
      {
        allocatableStock[allocation.typeID] = max(
          0,
          allocatableStock[allocation.typeID, default: 0]
            - allocation.quantity
        )
      }
    }

    if let availableStockOverride { allocatableStock = availableStockOverride }

    var calculatorBasis = productionBasis
    calculatorBasis.logistics.isEnabled = true
    calculatorBasis.logistics.homeTradeHub = configuredMainHub.location
    calculatorBasis.logistics.marketLocationName =
      configuredMainHub.location.name
    calculatorBasis.logistics.includeInboundMaterials = true
    calculatorBasis.logistics.includeOutboundProducts = true
    calculatorBasis.logistics.resolvedSelfJumps = await resolveLogisticsSelfJumps(
      basis: productionBasis,
      capabilities: rememberedCapabilities,
      isotopePrices: JumpFuelPriceBasis.prices(market: market)
    )
    let configuredReaction =
      calculatorBasis.configuredReactionProfile ?? reactionProfile
    let calculationCatalog = MemoizedIndustryCatalog(
      base: PackagedVolumeSnapshotCatalog(
        base: planningCatalog,
        packagedVolumes: packagedVolumeSnapshot.value ?? [:]
      )
    )
    func context(
      availableStock: [Int64: Int64],
      preferences: [Int64: MaterialProcurementPreference],
      warnings: [DomainWarning],
      blueprintCosts: [Int64: IndustryBlueprintCostAllocation] = [:],
      requiresCompleteBlueprintCosts: Bool = false,
      blueprintSupplyPlans: [Int64: BlueprintSupplyPlan] = [:],
      planID: UUID? = nil,
      automaticSupply: Bool = false
    ) -> IndustryPlanningContext {
      IndustryPlanningContext(
        manufacturingProfile: manufacturingProfile,
        reactionProfile: configuredReaction,
        productionBasis: calculatorBasis,
        catalog: calculationCatalog,
        market: market,
        adjustedPrices: adjusted,
        systemIndices: systems,
        availableStock: availableStock,
        procurementPreferences: preferences,
        defaultPurchaseLocation: configuredMainHub.location,
        assetSource: warehouseSource,
        sdeBuild: active.buildNumber,
        snapshotIDs: snapshotIDs,
        inputWarnings: warnings,
        salesTaxRate: configuredMainHub.marketTaxes.effectiveSalesTaxRate,
        brokerFeeRate: configuredMainHub.marketTaxes.effectiveBrokerFeeRate,
        blueprintCostAllocations: blueprintCosts,
        requiresCompleteBlueprintCosts: requiresCompleteBlueprintCosts,
        productionEfficiencies: productionEfficiencies,
        blueprintSupplyPlans: blueprintSupplyPlans,
        planID: planID,
        automaticSupply: automaticSupply,
        logisticsChargeMode: logisticsChargeMode
      )
    }

    let referencePlan = try await planner.plan(
      preparation: preparation,
      context: context(
        availableStock: [:],
        preferences: [:],
        warnings: inputWarnings
      )
    )
    stopwatch.lap("reference-plan")
    let recommendations = MakeOrBuyRecommendationApplication(
      materials: referencePlan.materials,
      existingPreferences: [:],
      mainHub: configuredMainHub.location
    )
    var selectedPreferences = recommendations.preferences
    if usesExactPlannerPreferences {
      // The Planner's final calculation uses exactly its own preferences and
      // decides the rest itself or builds whatever can be built. The Blueprint
      // tree must resolve the same build steps and run counts, or Blueprint supply and
      // costs are planned for a different production graph.
      selectedPreferences = procurementPreferences.mapValues { preference in
        MaterialProcurementPreference(
          supplyMode: preference.supplyMode,
          purchaseLocation: configuredMainHub.location,
          usesAvailableStockFirst: preference.usesAvailableStockFirst
        )
      }
    } else {
    for typeID in typeIDs {
      var preference =
        procurementPreferences[typeID]
        ?? selectedPreferences[typeID]
        ?? MaterialProcurementPreference(
          supplyMode: .buy,
          purchaseLocation: configuredMainHub.location
        )
      preference.purchaseLocation = configuredMainHub.location
      preference.usesAvailableStockFirst = true
      selectedPreferences[typeID] = preference
    }
    }
    let blueprintTypeIDs = Set(
      referencePlan.nodes.compactMap(\.blueprintTypeID)
    )
    let blueprintNames = try await planningCatalog.typeNames(ids: blueprintTypeIDs)
    // The click loads the Blueprints of every buildable type at once; this
    // tree takes exactly its own types. A type outside them loads directly.
    let blueprintMarket =
      blueprintTypeIDs.isSubset(of: clickLoads.blueprintCandidates)
      ? try await session.value(clickLoads.blueprintMarket)
        .restricted(to: blueprintTypeIDs)
      : try await session.value(
        plannerMarketClickLoad(
          typeIDs: blueprintTypeIDs,
          regionID: mainRegionID,
          locationID: mainLocationID
        )
      )
    snapshotIDs.append(blueprintMarket.source.snapshotID)
    var blueprintMarketOrders = blueprintMarket.ordersByType
    let formulaTypeIDs = Set(
      referencePlan.nodes.filter { $0.activity == .reaction }
        .compactMap(\.blueprintTypeID)
    )
    if !formulaTypeIDs.isEmpty {
      do {
        let formulaMarket =
          formulaTypeIDs.isSubset(of: clickLoads.formulaCandidates)
          ? try await session.value(clickLoads.formulaMarket)
            .restricted(to: formulaTypeIDs)
          : try await TradeHubMarketService(esi: esi).regionWideSellOrderSnapshot(
            typeIDs: formulaTypeIDs,
            regionID: mainRegionID,
            referenceLocationID: mainLocationID
          )
        blueprintMarketOrders.merge(formulaMarket.ordersByType) { _, regionWide in
          regionWide
        }
      } catch is CancellationError {
        throw CancellationError()
      } catch {
        inputWarnings.append(
          DomainWarning(
            code: "planner.formula-market-unavailable",
            message:
              "NPC prices of reaction formulas could not be loaded; reactions without an owned formula are bought or stay unresolved.",
            severity: .warning
          )
        )
      }
    }
    var inventionDefinitions: [Int64: BlueprintDefinition] = [:]
    for blueprintTypeID in blueprintTypeIDs {
      if let definition = try await planningCatalog.productionDefinition(
        productTypeID: blueprintTypeID
      ), definition.activity.kind == .invention {
        inventionDefinitions[blueprintTypeID] = definition
      }
    }
    var contractOffers: [Int64: [PublicContractSearchResult]] = [:]
    var publicContractCoverageComplete = false
    if let publicContractIndexer {
      do {
        // Offers are limited per type, so the click's wider query gives each
        // type exactly its own offers.
        let snapshot =
          if blueprintTypeIDs.isSubset(of: clickLoads.blueprintCandidates),
            let load = clickLoads.contractOffers
          {
            try await session.value(load)
          } else {
            try await PlannerContractOffers(
              publicContractIndexer.includedOfferSnapshot(
                typeIDs: blueprintTypeIDs,
                startLocationID: mainLocationID,
                limitPerType: 500
              )
            )
          }
        let offers = snapshot.offers.filter { blueprintTypeIDs.contains($0.key) }
        contractOffers = offers
        publicContractCoverageComplete =
          snapshot.progress.hasCompleteSearchCoverage
          && !offers.values.contains { $0.count >= 500 }
      } catch {
        if error is CancellationError {
          throw error
        }
      }
    }
    stopwatch.lap(
      "blueprint-market-contracts",
      "blueprints=\(blueprintTypeIDs.count) formulas=\(formulaTypeIDs.count)"
    )
    var requiredRunsByBlueprintTypeID: [Int64: Int] = [:]
    var productNameByBlueprintTypeID: [Int64: String] = [:]
    for node in referencePlan.nodes where node.action == .produce {
      guard let blueprintTypeID = node.blueprintTypeID else { continue }
      requiredRunsByBlueprintTypeID[blueprintTypeID, default: 0] += max(
        0,
        node.runs ?? 0
      )
      productNameByBlueprintTypeID[blueprintTypeID] = node.name
    }
    let blueprintPortfolio = BlueprintPortfolio(
      inventories: blueprintInventories
    )
    let reservedQuantities = Dictionary(
      grouping: existingReservations,
      by: \.typeID
    ).mapValues { values in
      values.reduce(0) {
        AssetWarehouse.saturatedAdd($0, max(0, $1.quantity))
      }
    }
    let preflightContext = context(
      availableStock: allocatableStock,
      preferences: selectedPreferences,
      warnings: inputWarnings,
      automaticSupply: automaticSupply
    )
    // The reference analyses use the default ME, not the automatic basis.
    let preflightPlan =
      automaticSupply
      ? try await planner.plan(preparation: preparation, context: preflightContext)
      : try await planner.plan(
        preparation: preparation,
        context: preflightContext,
        reusingMakeOrBuyAnalysesFrom: referencePlan
      )
    stopwatch.lap("preflight-plan")
    if usesExactPlannerPreferences {
      // Types without an explicit preference follow the planner's own
      // decision, not the make-or-buy recommendation of the reference plan.
      for material in preflightPlan.materials
      where selectedPreferences[material.typeID] == nil {
        if let decided = material.procurement {
          selectedPreferences[material.typeID] = decided
        }
      }
    }
    let blueprintMaterialValuations = try await planner.blueprintMaterialValuations(
      plan: referencePlan,
      context: context(
        availableStock: [:],
        preferences: [:],
        warnings: inputWarnings
      )
    )
    stopwatch.lap("material-valuations")
    let preflightTree = ManufacturingProductionTreeProjector.project(
      targetQuantity: targetQuantity,
      mainHub: configuredMainHub.location,
      referencePlan: referencePlan,
      selectedPlan: preflightPlan,
      warehouse: assetWarehouse,
      warehouseHasSnapshot: warehouseHasSnapshot,
      protectedQuantities: stockTargets,
      reservedQuantities: reservedQuantities,
      preferences: selectedPreferences,
      blueprintPortfolio: blueprintPortfolio,
      blueprintNames: blueprintNames,
      blueprintContractOffers: contractOffers,
      blueprintMarketOrders: blueprintMarketOrders,
      blueprintMarketSource: blueprintMarket.source,
      blueprintMarketState: blueprintMarket.state,
      publicContractCoverageComplete: publicContractCoverageComplete,
      loyaltyStoreBlueprintTypeIDs: loyaltyStoreBlueprintTypeIDs,
      inventionDefinitions: inventionDefinitions,
      productionScope: calculatorBasis.productionWarehouseScope,
      blueprintMaterialValuations: blueprintMaterialValuations,
      blueprintRunReservations: existingBlueprintReservations
    )
    let selectedPlanID = UUID()
    let blueprintSupplyPlans = BlueprintSupplyPlanner.plans(
      referencePlan: preflightPlan,
      assessments: preflightTree.nodes.compactMap(\.blueprint),
      actions: blueprintActions,
      manualCosts: blueprintManualCosts,
      preferredEfficiencies: productionEfficiencies,
      planID: selectedPlanID,
      existingReservations: existingBlueprintReservations,
      preferredSources: preferredBlueprintSources,
      minimumRuns: minimumBlueprintRuns
    )
    var blueprintCosts: [Int64: IndustryBlueprintCostAllocation] = [:]
    for (blueprintTypeID, action) in blueprintActions {
      let productName =
        productNameByBlueprintTypeID[blueprintTypeID]
        ?? blueprintNames[blueprintTypeID]
        ?? "Blueprint type \(blueprintTypeID)"
      let manualAmount = blueprintManualCosts[blueprintTypeID].flatMap {
        $0.isFinite && $0 >= 0 ? $0 : nil
      }
      switch action {
      case .buyContractBPC, .useOwnedBPCWithContracts:
        if let supply = blueprintSupplyPlans[blueprintTypeID],
          let totalPrice = supply.batchAllocationCost
        {
          blueprintCosts[blueprintTypeID] = IndustryBlueprintCostAllocation(
            blueprintTypeID: blueprintTypeID,
            productName: productName,
            kind: .bpc,
            amount: totalPrice,
            source:
              action == .useOwnedBPCWithContracts
              ? ProductionTreeBlueprintCostProjector.ownedBPCWithContractsSource
              : "\(supply.manufacturingJobs.count) concrete Main Hub BPC Contract(s), \(supply.requiredRuns) allocated runs"
          )
        }
      case .useOwnedBPC, .invent, .buyLoyaltyStoreBPC, .manualExternalBPC:
        if let manualAmount {
          blueprintCosts[blueprintTypeID] = IndustryBlueprintCostAllocation(
            blueprintTypeID: blueprintTypeID,
            productName: productName,
            kind: .bpc,
            amount: manualAmount,
            source:
              action == .buyLoyaltyStoreBPC
              ? "Configured Loyalty Store BPC ISK equivalent"
              : "Explicit BPC acquisition or activity cost"
          )
        }
      case .buyContractBPO, .buyMarketBPO:
        // The same rule as the Planner: a bought BPO without an entered amount
        // is valued by the BPC runs it replaces; without such a Contract a
        // market or Contract BPO counts at its full price.
        let jobs = blueprintSupplyPlans[blueprintTypeID]?.manufacturingJobs ?? []
        let choice = ProductionTreeBlueprintCostChoice(
          blueprintTypeID: blueprintTypeID,
          productName: productName,
          action: action,
          manualAmount: manualAmount,
          usedRuns: jobs.reduce(0) { $0 + max(0, $1.allocation.allocatedRuns) },
          materialEfficiency: jobs.map(\.allocation.materialEfficiency).min() ?? 0,
          timeEfficiency: jobs.map(\.allocation.timeEfficiency).min() ?? 0,
          contractOptions: preflightTree.nodes.lazy.compactMap(\.blueprint)
            .first { $0.blueprintTypeID == blueprintTypeID }?
            .attributableContractOptions ?? [],
          formulaMarketPrice: formulaTypeIDs.contains(blueprintTypeID)
            ? preflightTree.nodes.lazy.compactMap(\.blueprint)
              .first { $0.blueprintTypeID == blueprintTypeID }?
              .marketBPOOptions.first?.price
            : nil,
          marketBPOPrice: formulaTypeIDs.contains(blueprintTypeID)
            ? nil
            : blueprintSupplyPlans[blueprintTypeID]?.capitalPurchaseCost
              ?? preflightTree.nodes.lazy.compactMap(\.blueprint)
              .first { $0.blueprintTypeID == blueprintTypeID }?
              .marketBPOOptions.first?.price,
          contractBPOPrice: action == .buyContractBPO
            ? blueprintSupplyPlans[blueprintTypeID]?.capitalPurchaseCost
            : nil
        )
        if let allocation = ProductionTreeBlueprintCostProjector.allocations(
          for: [choice]
        )[blueprintTypeID] {
          blueprintCosts[blueprintTypeID] = allocation
        }
      case .useOwnedBPO, .copyOwnedBPO:
        if let manualAmount {
          blueprintCosts[blueprintTypeID] = IndustryBlueprintCostAllocation(
            blueprintTypeID: blueprintTypeID,
            productName: productName,
            kind: .bpo,
            amount: manualAmount,
            source: "Explicit BPO allocation for this production plan"
          )
        }
      case .useOwnedReactionFormula:
        blueprintCosts[blueprintTypeID] = IndustryBlueprintCostAllocation(
          blueprintTypeID: blueprintTypeID,
          productName: productName,
          kind: .formula,
          amount: manualAmount ?? 0,
          source: "Explicitly selected owned reaction formula"
        )
      case .unavailable, .unresolved:
        blueprintCosts.removeValue(forKey: blueprintTypeID)
        break
      }
    }
    let selectedPlan = try await planner.plan(
      preparation: preparation,
      context: context(
        availableStock: allocatableStock,
        preferences: selectedPreferences,
        warnings: inputWarnings,
        blueprintCosts: blueprintCosts,
        requiresCompleteBlueprintCosts:
          requiresCompleteBlueprintCostsInSelectedPlan,
        blueprintSupplyPlans: blueprintSupplyPlans,
        planID: selectedPlanID
      ),
      reusingMakeOrBuyAnalysesFrom: referencePlan
    )
    stopwatch.lap("selected-plan")
    let tree = ManufacturingProductionTreeProjector.project(
      targetQuantity: targetQuantity,
      mainHub: configuredMainHub.location,
      referencePlan: referencePlan,
      selectedPlan: selectedPlan,
      warehouse: assetWarehouse,
      warehouseHasSnapshot: warehouseHasSnapshot,
      protectedQuantities: stockTargets,
      reservedQuantities: reservedQuantities,
      preferences: selectedPreferences,
      blueprintPortfolio: blueprintPortfolio,
      blueprintNames: blueprintNames,
      blueprintContractOffers: contractOffers,
      blueprintMarketOrders: blueprintMarketOrders,
      blueprintMarketSource: blueprintMarket.source,
      blueprintMarketState: blueprintMarket.state,
      publicContractCoverageComplete: publicContractCoverageComplete,
      loyaltyStoreBlueprintTypeIDs: loyaltyStoreBlueprintTypeIDs,
      inventionDefinitions: inventionDefinitions,
      productionScope: calculatorBasis.productionWarehouseScope,
      blueprintMaterialValuations: blueprintMaterialValuations,
      blueprintRunReservations: existingBlueprintReservations
    )
    stopwatch.lap("projection")
    let passes =
      (PlannerCalculationMetrics.current?.count(of: .planPasses) ?? 0)
      - passesBefore
    stopwatch.finish(
      "passes=\(passes) esi: "
        + measuringESITransport.snapshot().subtracting(esiBefore).summary()
    )
    return tree
  }

  /// ESI counters of this run, for the summary of one Planner click.
  func esiRequestSnapshot() -> MeasuringESITransport.Snapshot {
    measuringESITransport.snapshot()
  }

  var marketAnalysisContextIdentity: String {
    // The cache is not observed, so register the basis read explicitly:
    // views keyed by this identity must still follow basis changes.
    access(keyPath: \.productionBasis)
    let basis: String
    if let cached = encodedProductionBasisIdentity {
      basis = cached
    } else {
      let encoder = JSONEncoder()
      encoder.outputFormatting = .sortedKeys
      basis = ((try? encoder.encode(productionBasis)) ?? Data())
        .base64EncodedString()
      encodedProductionBasisIdentity = basis
    }
    return "\(activeSDEBuild ?? -1):\(basis)"
  }

  var configuredReactionMarketHub: MarketHubConfigurationSnapshot? {
    let saved = AppDefaults.store.string(forKey: "reactions.market-hub-id") ?? ""
    let hubs = productionBasis.marketHubSnapshots
    return hubs.first { $0.id.uuidString == saved }
      ?? hubs.first { $0.roles.contains(.main) }
      ?? hubs.first
  }

  var configuredReactionRuns: Int {
    let saved = AppDefaults.store.integer(forKey: "reactions.analysis-runs")
    return min(max(1, saved == 0 ? 100 : saved),
      reactionAnalysis?.maximumSelectableRuns ?? ReactionJobRules.neutralMaximumSelectableRuns)
  }

  var isReactionAnalysisCurrent: Bool {
    guard let analysis = reactionAnalysis,
      let hub = configuredReactionMarketHub
    else { return false }
    return reactionResultContext == marketAnalysisContextIdentity
      && analysis.marketLocation.id == hub.location.id
      && analysis.runs == configuredReactionRuns
  }

  func refreshConfiguredReactions(
    authorizations: [AuthorizationSnapshot], clientID: String
  ) async {
    guard let hub = configuredReactionMarketHub else {
      reactionAnalysisError = "No configured purchase market is available."
      return
    }
    await analyzeReactions(
      runs: configuredReactionRuns, marketHub: hub,
      authorizations: authorizations, clientID: clientID
    )
  }

  func analyzeReactions(
    runs requestedRuns: Int,
    marketHub: MarketHubConfigurationSnapshot,
    authorizations: [AuthorizationSnapshot] = [],
    clientID: String = "",
    forceRefresh: Bool = false
  ) async {
    let identity = materialPurchaseAnalysisRefreshIdentity(
      kind: .moonMaterials, hubs: [marketHub],
      authorizations: authorizations, clientID: clientID
    ) + "#\(requestedRuns)#" + marketAnalysisContextIdentity
    await sharedReactionRefresh.run(identity: identity) { [self] in
      if !forceRefresh, reactionRefreshIdentity == identity,
        let analysis = reactionAnalysis,
        (0..<Self.materialPurchaseMinimumRefreshInterval).contains(Date().timeIntervalSince(analysis.createdAt))
      { return }
      let previousID = reactionAnalysis?.id
      let context = marketAnalysisContextIdentity
      await performReactionAnalysis(
        runs: requestedRuns, marketHub: marketHub,
        authorizations: authorizations, clientID: clientID
      )
      if context == marketAnalysisContextIdentity,
        reactionAnalysis?.id != previousID, reactionAnalysisError == nil
      {
        reactionRefreshIdentity = identity
        reactionResultContext = context
      }
    }
  }

  private func performReactionAnalysis(
    runs requestedRuns: Int,
    marketHub: MarketHubConfigurationSnapshot,
    authorizations: [AuthorizationSnapshot] = [],
    clientID: String = ""
  ) async {
    let maximumRuns =
      reactionAnalysis?.maximumSelectableRuns
      ?? ReactionJobRules.neutralMaximumSelectableRuns
    let runs = min(max(1, requestedRuns), maximumRuns)
    isAnalyzingReactions = true
    let configurationContext = marketAnalysisContextIdentity
    reactionAnalysisError = nil
    defer { isAnalyzingReactions = false }
    do {
      guard try await catalog.activeSDEVersion() != nil else {
        throw StaticCatalogError.noActiveCatalog
      }
      async let reactionDefinitionsValue = catalog.reactionDefinitions()
      async let manufacturingDefinitionsValue = catalog.manufacturingDefinitions()
      let (definitions, manufacturingDefinitions) = try await (
        reactionDefinitionsValue,
        manufacturingDefinitionsValue
      )
      try Task.checkCancellation()
      let typeIDs = ReactionSupplyChainContext.requiredTypeIDs(
        reactions: definitions,
        manufacturing: manufacturingDefinitions
      )
      let marketService = TradeHubMarketService(esi: esi)
      async let namesValue = catalog.typeNames(ids: typeIDs)
      async let classificationsValue = catalog.industryClassifications(
        typeIDs: typeIDs
      )
      async let packagedVolumesValue = universeTypeVolumeService.volumes(
        for: typeIDs
      )
      let marketValue: MarketOrderSnapshot
      if marketHub.location.kind == .playerStructure {
        guard let structureID = marketHub.location.locationID,
          let systemID = marketHub.location.solarSystemID
        else { throw ESIError.notFound }
        let authorization = await marketStructureAuthorization(
          authorizations: authorizations,
          clientID: clientID
        )
        guard case .available(let leases) = authorization else {
          switch authorization {
          case .missingScope:
            throw ESIError.missingScope(
              TradeHubMarketService.structureMarketScope
            )
          case .authorizationRequired, .unavailable:
            throw ESIError.authorizationRequired
          case .available:
            throw ESIError.authorizationRequired
          }
        }
        let system = try await solarSystemSearch.details(systemID: systemID)
        let regionID = system.regionID
        var loaded: MarketOrderSnapshot?
        var lastError: Error = ESIError.authorizationRequired
        for lease in leases.values.sorted(by: {
          $0.characterID < $1.characterID
        }) {
          do {
            loaded = try await marketService.structureOrderSnapshot(
              typeIDs: typeIDs,
              regionID: regionID,
              systemID: systemID,
              structureID: structureID,
              lease: lease
            )
            break
          } catch { lastError = error }
        }
        guard let loaded else { throw lastError }
        marketValue = loaded
      } else {
        guard marketHub.location.kind == .npcTradeHub,
          let regionID = marketHub.location.regionID,
          let locationID = marketHub.location.locationID
        else { throw ESIError.notFound }
        marketValue = try await marketService.orderSnapshot(
          typeIDs: typeIDs,
          regionID: regionID,
          locationID: locationID
        )
      }
      async let adjustedValue = marketService.adjustedPrices()
      async let systemsValue = marketService.industrySystems()
      let (names, classifications, packagedVolumeSnapshot, adjusted, systems) = try await (
        namesValue,
        classificationsValue,
        packagedVolumesValue,
        adjustedValue,
        systemsValue
      )
      try Task.checkCancellation()
      let facility = reactionFacilityCostContext(systemIndices: systems)
      let logistics = reactionLogisticsCostContext(
        origin: marketHub.location,
        packagedVolumes: packagedVolumeSnapshot.value ?? [:]
      )
      let supplyChain = ReactionSupplyChainContext(
        manufacturing: manufacturingDefinitions,
        facilities: manufacturingOpportunityFacilities(systemIndices: systems),
        intermediateMaterialEfficiency: productionBasis.defaultIntermediateME,
        blacklist: productionBasis.blacklist
      )
      let marketLocation = marketHub.location
      let analysisTask = Task.detached(priority: .userInitiated) {
        try ReactionProfitabilityAnalyzer.analyze(
          definitions: definitions,
          typeNames: names,
          classifications: classifications,
          runs: runs,
          marketLocation: marketLocation,
          market: marketValue,
          adjustedPrices: adjusted,
          facility: facility,
          logistics: logistics,
          supplyChain: supplyChain
        )
      }
      let analysis = try await withTaskCancellationHandler {
        try await analysisTask.value
      } onCancel: {
        analysisTask.cancel()
      }
      guard configurationContext == marketAnalysisContextIdentity else { return }
      reactionAnalysis = analysis
      reactionAnalysisDestinationName = logistics.destinationName
    } catch is CancellationError {
      return
    } catch StaticCatalogError.noActiveCatalog {
      reactionAnalysisError =
        "No active SDE catalog is installed. Install or activate static data first."
    } catch ReactionAnalysisError.noReactionDefinitions {
      reactionAnalysisError =
        "The active SDE catalog contains no complete published reaction definitions."
    } catch {
      reactionAnalysisError =
        "The reaction analysis could not be completed. \(error.localizedDescription)"
    }
  }

  func analyzeManufacturingOpportunities(
    settings: ManufacturingOpportunitySettings,
    isAutomatic: Bool = false,
    stockTrigger: MarketStockTrigger? = nil
  ) async {
    await ESIRequestContext.withPriority(
      isAutomatic ? .automatic : .interactive
    ) {
      await performManufacturingOpportunityAnalysis(
        settings: settings,
        isAutomatic: isAutomatic,
        stockTrigger: stockTrigger
          ?? (isAutomatic ? .automaticScan : .manualScan)
      )
    }
  }

  private func performManufacturingOpportunityAnalysis(
    settings: ManufacturingOpportunitySettings,
    isAutomatic: Bool,
    stockTrigger: MarketStockTrigger
  ) async {
    let opportunitySettings = settings.mainHubOpportunityBaseline
    guard !isAnalyzingManufacturingOpportunities else { return }
    if let availableAt = hubScanAvailableAt, availableAt > Date() {
      // The order books of the last scan have not expired yet (C6).
      PerformanceLog.event(
        "main-hub-scan",
        "blocked-until-expires automatic=\(isAutomatic) trigger=\(stockTrigger.rawValue)"
      )
      return
    }
    // Keeps App Nap from stretching a scan while the window is hidden; idle
    // system sleep stays allowed (MARKTBESTAND_PLAN C5).
    let scanActivity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep,
      reason: "Hub market scan"
    )
    defer { ProcessInfo.processInfo.endActivity(scanActivity) }
    if !isAutomatic {
      mainHubMarketAutomationTask?.cancel()
      mainHubMarketAutomationTask = nil
      mainHubMarketNextAutomaticRunAt = nil
    }
    isAnalyzingManufacturingOpportunities = true
    manufacturingOpportunityError = nil
    resetManufacturingOpportunityProgress()
    defer {
      updateHubScanAvailability()
      isAnalyzingManufacturingOpportunities = false
      if !isAutomatic {
        scheduleAutomaticMainHubMarketRefresh(
          retryAfter: manufacturingOpportunityError == nil
            ? nil : 30 * 60
        )
      }
    }
    do {
      var scanStopwatch = PerformanceStopwatch("main-hub-scan")
      let esiBeforeScan = measuringESITransport.snapshot()
      defer {
        scanStopwatch.finish(
          "automatic=\(isAutomatic) trigger=\(stockTrigger.rawValue) esi: "
            + measuringESITransport.snapshot().subtracting(esiBeforeScan)
            .summary()
        )
      }
      guard try await catalog.activeSDEVersion() != nil else {
        throw StaticCatalogError.noActiveCatalog
      }
      guard let configuredMainHub = productionBasis.mainTradingLocation,
        configuredMainHub.location.kind == .npcTradeHub,
        let regionID = configuredMainHub.location.regionID,
        let locationID = configuredMainHub.location.locationID
      else { throw ESIError.notFound }

      let service = TradeHubMarketService(esi: esi)
      async let manufacturingDefinitionsValue = catalog.manufacturingDefinitions()
      async let reactionDefinitionsValue = catalog.reactionDefinitions()
      async let marketValue = service.locationOrderSnapshot(
        regionID: regionID,
        locationID: locationID
      ) { [weak self] completed, total in
        await MainActor.run {
          self?.publishManufacturingOpportunityProgress(
            ManufacturingOpportunityScanProgress(
              completedPages: completed,
              totalPages: total
            )
          )
        }
      }
      async let adjustedValue = service.adjustedPrices()
      async let systemsValue = service.industrySystems()
      let (manufacturingDefinitions, reactionDefinitions, market, adjusted, systems) =
        try await (
          manufacturingDefinitionsValue,
          reactionDefinitionsValue,
          marketValue,
          adjustedValue,
          systemsValue
        )
      scanStopwatch.lap(
        "definitions-orderbook-prices-systems",
        "definitions=\(manufacturingDefinitions.count + reactionDefinitions.count)"
      )
      let definitions = manufacturingDefinitions + reactionDefinitions
      try Task.checkCancellation()
      await esi.removeCachedPublicResponses(
        pathPrefix: "/markets/\(regionID)/orders/",
        sparingQueryItemNamed: "type_id"
      )
      let marketSummary = MarketOrderSummarySnapshot(snapshot: market)
      let latestMainHubMarket = Sourced(
        state: market.state,
        value: marketSummary,
        source: market.source
      )
      mainHubMarketState = latestMainHubMarket.retainingLastKnownValue(
        from: mainHubMarketState
      )
      let demand: ManufacturingOpportunityDemandSnapshot?
      do {
        demand = try await manufacturingOpportunityDemandStore.observe(market)
        manufacturingOpportunityDemand = demand
        manufacturingOpportunityDemandError = nil
      } catch is CancellationError {
        throw CancellationError()
      } catch {
        demand = nil
        manufacturingOpportunityDemandError =
          "The Main Hub scan completed, but its demand observation could not be stored. Existing observations were not replaced."
      }
      scanStopwatch.lap("demand-observation")
      await recordMarketStock(market, role: .main, trigger: stockTrigger)
      scanStopwatch.lap("market-stock")
      let productTypeIDs = Set(definitions.map(\.productTypeID))
      let allTypeIDs = Set(
        definitions.flatMap {
          [$0.productTypeID]
            + $0.activity.materials.map(\.typeID)
            + $0.activity.products.map(\.typeID)
        }
      )
      async let namesValue = catalog.typeNames(ids: allTypeIDs)
      // Material types too: the shopping list groups bought materials.
      async let classificationsValue = catalog.industryClassifications(
        typeIDs: allTypeIDs
      )
      async let volumesValue = universeTypeVolumeService.volumes(
        for: allTypeIDs
      )
      let (names, classifications, packagedVolumeSnapshot) = try await (
        namesValue, classificationsValue, volumesValue
      )
      scanStopwatch.lap(
        "names-classifications-volumes",
        "types=\(allTypeIDs.count) "
          + packagedVolumeSnapshot.diagnostics.joined(separator: ",")
      )
      let facilities = manufacturingOpportunityFacilities(
        systemIndices: systems
      )
      let reactionFacility = reactionFacilityCostContext(systemIndices: systems)
      let productionWarehouseScope = productionBasis.productionWarehouseScope
      // Resolved hub systems and own Jump Freighter routes are frozen with
      // the scan so its logistics keep their basis when it is reopened.
      let logisticsConfiguration = productionBasis.resolvedLogistics(
        selfJumps: await resolveLogisticsSelfJumps(
          basis: productionBasis,
          capabilities: rememberedCapabilities,
          isotopePrices: JumpFuelPriceBasis.prices(market: market)
        )
      )
      let mainHub = configuredMainHub.location
      let salesTaxRate = configuredMainHub.marketTaxes.effectiveSalesTaxRate
      let brokerFeeRate = configuredMainHub.marketTaxes.effectiveBrokerFeeRate
      let intermediateMaterialEfficiency = productionBasis.defaultIntermediateME
      let productionBlacklist = productionBasis.blacklist
      let purchaseLoad = try await opportunityPurchaseMarkets(
        mainHub: configuredMainHub,
        mainMarket: market,
        typeIDs: allTypeIDs
      )
      scanStopwatch.lap(
        "purchase-markets",
        "markets=\(purchaseLoad?.markets.count ?? 1)"
      )
      let purchaseMarkets = purchaseLoad?.markets
      let purchaseWarnings = purchaseLoad?.warnings ?? []
      let analysisTask = Task.detached(
        priority: isAutomatic ? .utility : .userInitiated
      ) {
        try ManufacturingOpportunityAnalyzer.analyze(
          definitions: definitions,
          typeNames: names,
          classifications: classifications,
          packagedVolumes: packagedVolumeSnapshot.value ?? [:],
          settings: opportunitySettings,
          mainHub: mainHub,
          productionWarehouseScope: productionWarehouseScope,
          logisticsConfiguration: logisticsConfiguration,
          market: market,
          demand: demand,
          adjustedPrices: adjusted,
          facilities: facilities,
          reactionFacility: reactionFacility,
          salesTaxRate: salesTaxRate,
          brokerFeeRate: brokerFeeRate,
          intermediateMaterialEfficiency: intermediateMaterialEfficiency,
          productionBlacklist: productionBlacklist,
          purchaseMarkets: purchaseMarkets,
          purchaseWarnings: purchaseWarnings
        )
      }
      let analysis = try await withTaskCancellationHandler {
        try await analysisTask.value
      } onCancel: {
        analysisTask.cancel()
      }
      scanStopwatch.lap("analysis")
      manufacturingOpportunityAnalysis = analysis
      do {
        try await manufacturingOpportunitySnapshotStore.save(analysis)
        await manufacturingOpportunitySnapshotStore.releaseCachedSnapshot()
        manufacturingOpportunitySnapshotError = nil
      } catch {
        manufacturingOpportunitySnapshotError =
          "The current Main Hub item list is visible, but it could not be saved for the next app start. Existing saved data was not replaced."
      }
      scanStopwatch.lap("save")
      let secondaryContext = SecondaryHubOpportunityScanContext(
          definitions: definitions,
          typeNames: names,
          classifications: classifications,
          packagedVolumes: packagedVolumeSnapshot.value ?? [:],
          settings: opportunitySettings,
          mainHub: mainHub,
          productionWarehouseScope: productionWarehouseScope,
          logisticsConfiguration: logisticsConfiguration,
          mainMarket: market,
          adjustedPrices: adjusted,
          facilities: facilities,
          reactionFacility: reactionFacility,
          intermediateMaterialEfficiency: intermediateMaterialEfficiency,
          productionBlacklist: productionBlacklist,
          isAutomatic: isAutomatic,
          stockTrigger: stockTrigger,
          purchaseMarkets: purchaseMarkets,
          purchaseWarnings: purchaseWarnings,
          preloadedMarkets: purchaseLoad?.loaded ?? [:]
        )
      // Home and Coalition run at once; each keeps its own state (G10).
      let secondaryDurations = try await SecondaryHubScan.run { [self] role in
        try await analyzeSecondaryHubOpportunities(
          role: role,
          context: secondaryContext
        )
      }
      scanStopwatch.lap(
        "secondary-hubs",
        "home=\(secondaryDurations[.home] ?? .zero) "
          + "coalition=\(secondaryDurations[.coalition] ?? .zero)"
      )
    } catch is CancellationError {
      return
    } catch ESIError.cancelled {
      return
    } catch StaticCatalogError.noActiveCatalog {
      manufacturingOpportunityError =
        "No active SDE catalog is installed. Install or activate static data first."
    } catch ManufacturingOpportunityError.noManufacturingDefinitions {
      manufacturingOpportunityError =
        "The active SDE catalog contains no complete published manufacturing or reaction definitions."
    } catch {
      manufacturingOpportunityError =
        "The Main Hub opportunity scan could not be completed. \(error.localizedDescription)"
    }
  }

  private func manufacturingOpportunityFacilities(
    systemIndices: [IndustrySystemIndex]
  ) -> [ManufacturingCategory: ManufacturingOpportunityFacilityContext] {
    var result: [ManufacturingCategory: ManufacturingOpportunityFacilityContext] = [:]
    for category in ManufacturingCategory.allCases {
      guard let selection = productionBasis.selection(for: category),
        let structure = productionBasis.structure(id: selection.structureID),
        let system = productionBasis.manufacturingSystem(for: structure)
      else { continue }
      guard
        let index = system.costIndexOverride
          ?? systemIndices.first(where: {
            $0.solarSystemID == system.solarSystemID
              && $0.activity == .manufacturing
          })?.costIndex
      else { continue }
      result[category] = ManufacturingOpportunityFacilityContext(
        name: "\(selection.structureName) · \(system.solarSystemName)",
        materialMultiplier: selection.materialMultiplier,
        timeMultiplier: selection.timeMultiplier,
        jobCostMultiplier: structure.jobCostMultiplier,
        facilityTaxRate: structure.facilityTaxRate,
        systemCostIndex: index,
        sccSurchargeRate: IndustryRuleSet.current.manufacturingSCCRate,
        alphaSurchargeRate:
          productionBasis.cloneState == .alpha
          ? IndustryRuleSet.current.alphaSurchargeRate : 0,
        needsReview: selection.needsReview || structure.needsReview
      )
    }
    return result
  }

  func refreshMoonMaterialAnalysis(
    authorizations: [AuthorizationSnapshot] = [],
    clientID: String = ""
  ) async {
    let identity = materialPurchaseAnalysisRefreshIdentity(
      kind: .moonMaterials, hubs: productionBasis.marketHubSnapshots,
      authorizations: authorizations, clientID: clientID
    )
    await sharedMoonRefresh.run(identity: identity) { [self] in
      await performMoonMaterialRefresh(authorizations: authorizations, clientID: clientID)
    }
  }

  private func performMoonMaterialRefresh(
    authorizations: [AuthorizationSnapshot], clientID: String
  ) async {
    guard !isRefreshingMoonMaterialAnalysis else { return }
    let hubs = productionBasis.marketHubSnapshots
    let context = marketAnalysisContextIdentity
    let refreshIdentity = materialPurchaseAnalysisRefreshIdentity(
      kind: .moonMaterials,
      hubs: hubs,
      authorizations: authorizations,
      clientID: clientID
    )
    if let analysis = moonMaterialAnalysis,
      moonMaterialRefreshIdentity == refreshIdentity
    {
      let age = Date().timeIntervalSince(analysis.refreshedAt)
      if age >= 0 && age < Self.materialPurchaseMinimumRefreshInterval {
        moonMaterialAnalysisError = nil
        return
      }
    }
    isRefreshingMoonMaterialAnalysis = true
    moonMaterialAnalysisError = nil
    defer { isRefreshingMoonMaterialAnalysis = false }

    do {
      let materialCatalog = try await catalog.materialPurchaseCatalog(
        for: .moonMaterials
      )
      let analysis = try await loadMaterialPurchaseAnalysis(
        materialCatalog: materialCatalog,
        hubs: hubs,
        authorizations: authorizations,
        clientID: clientID,
        previous: moonMaterialAnalysis
      )
      guard refreshIdentity == materialPurchaseAnalysisRefreshIdentity(
        kind: .moonMaterials, hubs: productionBasis.marketHubSnapshots,
        authorizations: authorizations, clientID: clientID
      ) else { return }
      guard context == marketAnalysisContextIdentity else { return }
      moonMaterialAnalysis = analysis
      moonMaterialResultContext = context
      moonMaterialRefreshIdentity = refreshIdentity
    } catch is CancellationError {
      return
    } catch StaticCatalogError.noActiveCatalog {
      moonMaterialAnalysisError =
        "No active SDE catalog is installed. Install or activate static data first."
    } catch {
      moonMaterialAnalysisError =
        "Moon materials could not be loaded from the active SDE catalog."
    }
  }

  func refreshMineralPurchaseAnalysis(
    authorizations: [AuthorizationSnapshot] = [],
    clientID: String = ""
  ) async {
    let identity = materialPurchaseAnalysisRefreshIdentity(
      kind: .minerals, hubs: productionBasis.marketHubSnapshots,
      authorizations: authorizations, clientID: clientID
    )
    await sharedMineralRefresh.run(identity: identity) { [self] in
      await performMineralPurchaseRefresh(authorizations: authorizations, clientID: clientID)
    }
  }

  private func performMineralPurchaseRefresh(
    authorizations: [AuthorizationSnapshot], clientID: String
  ) async {
    guard !isRefreshingMineralPurchaseAnalysis else { return }
    let hubs = productionBasis.marketHubSnapshots
    let context = marketAnalysisContextIdentity
    let refreshIdentity = materialPurchaseAnalysisRefreshIdentity(
      kind: .minerals,
      hubs: hubs,
      authorizations: authorizations,
      clientID: clientID
    )
    if let analysis = mineralPurchaseAnalysis,
      mineralPurchaseRefreshIdentity == refreshIdentity
    {
      let age = Date().timeIntervalSince(analysis.refreshedAt)
      if age >= 0 && age < Self.materialPurchaseMinimumRefreshInterval {
        mineralPurchaseAnalysisError = nil
        return
      }
    }
    isRefreshingMineralPurchaseAnalysis = true
    mineralPurchaseAnalysisError = nil
    defer { isRefreshingMineralPurchaseAnalysis = false }

    do {
      let materialCatalog = try await catalog.materialPurchaseCatalog(
        for: .minerals
      )
      let analysis = try await loadMaterialPurchaseAnalysis(
        materialCatalog: materialCatalog,
        hubs: hubs,
        authorizations: authorizations,
        clientID: clientID,
        previous: mineralPurchaseAnalysis
      )
      guard refreshIdentity == materialPurchaseAnalysisRefreshIdentity(
        kind: .minerals, hubs: productionBasis.marketHubSnapshots,
        authorizations: authorizations, clientID: clientID
      ) else { return }
      guard context == marketAnalysisContextIdentity else { return }
      mineralPurchaseAnalysis = analysis
      mineralPurchaseResultContext = context
      mineralPurchaseRefreshIdentity = refreshIdentity
    } catch is CancellationError {
      return
    } catch StaticCatalogError.noActiveCatalog {
      mineralPurchaseAnalysisError =
        "No active SDE catalog is installed. Install or activate static data first."
    } catch {
      mineralPurchaseAnalysisError =
        "Minerals could not be loaded from the active SDE catalog."
    }
  }

  private func loadMaterialPurchaseAnalysis(
    materialCatalog: MaterialPurchaseCatalogSnapshot,
    hubs: [MarketHubConfigurationSnapshot],
    authorizations: [AuthorizationSnapshot],
    clientID: String,
    previous: MaterialPurchaseAnalysisSnapshot?
  ) async throws -> MaterialPurchaseAnalysisSnapshot {
    let typeIDs = Set(materialCatalog.materials.map(\.id))
    let marketService = TradeHubMarketService(esi: esi)
    let preferredTraderIDs = Dictionary(
      uniqueKeysWithValues: productionBasis.tradingLocations.map {
        ($0.id, $0.marketTaxes.traderCharacterID)
      }
    )
    let structureAuthorization = await marketStructureAuthorization(
      authorizations: authorizations,
      clientID: clientID
    )
    try Task.checkCancellation()
    let attempts = await withTaskGroup(
      of: MaterialPurchaseMarketRefreshResult?.self,
      returning: [UUID: Sourced<MarketOrderSnapshot>].self
    ) { group in
      for hub in hubs {
        group.addTask {
          do {
            let snapshot: MarketOrderSnapshot
            if hub.location.kind == .playerStructure {
              guard let structureID = hub.location.locationID,
                let systemID = hub.location.solarSystemID
              else { throw ESIError.notFound }
              switch structureAuthorization {
              case .authorizationRequired:
                throw ESIError.authorizationRequired
              case .missingScope:
                throw ESIError.missingScope(
                  TradeHubMarketService.structureMarketScope
                )
              case .unavailable:
                throw ESIError.http(401)
              case .available(let leasesByCharacterID):
                let preferredCharacterID = preferredTraderIDs[hub.id] ?? nil
                let orderedLeases = leasesByCharacterID.values.sorted {
                  if $0.characterID == preferredCharacterID { return true }
                  if $1.characterID == preferredCharacterID { return false }
                  return $0.characterID < $1.characterID
                }
                var lastError: Error = ESIError.authorizationRequired
                var loadedSnapshot: MarketOrderSnapshot?
                let system = try await self.solarSystemSearch.details(
                  systemID: systemID
                )
                for lease in orderedLeases {
                  do {
                    loadedSnapshot =
                      try await marketService.structureOrderSnapshot(
                        typeIDs: typeIDs,
                        regionID: system.regionID,
                        systemID: systemID,
                        structureID: structureID,
                        lease: lease
                      )
                    break
                  } catch is CancellationError {
                    throw CancellationError()
                  } catch ESIError.cancelled {
                    throw CancellationError()
                  } catch {
                    lastError = error
                  }
                }
                guard let loadedSnapshot else { throw lastError }
                snapshot = loadedSnapshot
              }
            } else {
              guard hub.location.kind == .npcTradeHub,
                let regionID = hub.location.regionID,
                let locationID = hub.location.locationID
              else { throw ESIError.notFound }
              snapshot = try await marketService.sellOrderSnapshot(
                typeIDs: typeIDs,
                regionID: regionID,
                locationID: locationID
              )
            }
            return MaterialPurchaseMarketRefreshResult(
              hubID: hub.id,
              result: Sourced(
                state: .fresh,
                value: snapshot,
                source: snapshot.source
              )
            )
          } catch is CancellationError {
            return nil
          } catch ESIError.cancelled {
            return nil
          } catch {
            let failure = Self.materialPurchaseMarketFailure(error)
            return MaterialPurchaseMarketRefreshResult(
              hubID: hub.id,
              result: Sourced(
                state: failure.state,
                value: nil,
                source: SourceIdentity(
                  provider: "ESI",
                  version: EVEConstants.esiCompatibilityDate
                ),
                diagnostics: [failure.diagnostic]
              )
            )
          }
        }
      }
      var values: [UUID: Sourced<MarketOrderSnapshot>] = [:]
      for await attempt in group {
        guard let attempt else { continue }
        values[attempt.hubID] = attempt.result
      }
      return values
    }
    try Task.checkCancellation()

    let canRetainPreviousMarkets =
      previous?.materialCatalog.source.version
      == materialCatalog.source.version
    var markets: [UUID: Sourced<MarketOrderSnapshot>] = [:]
    for hub in hubs {
      guard let attempt = attempts[hub.id] else { continue }
      let previousMarket =
        canRetainPreviousMarkets ? previous?.configuredMarkets[hub.id] : nil
      let retainablePrevious: Sourced<MarketOrderSnapshot>?
      let previousMatchesLocation =
        previousMarket?.value?.locationID == hub.location.locationID
      if hub.location.kind == .playerStructure {
        retainablePrevious =
          previousMarket?.source.provider
            == TradeHubMarketService.structureMarketProvider
            && previousMatchesLocation
          ? previousMarket : nil
      } else {
        retainablePrevious =
          previousMarket?.source.provider
            != TradeHubMarketService.structureMarketProvider
            && previousMatchesLocation
          ? previousMarket : nil
      }
      markets[hub.id] = attempt.retainingLastKnownValue(
        from: retainablePrevious
      )
    }
    return MaterialPurchaseAnalysisSnapshot(
      materialCatalog: materialCatalog,
      configuredHubs: hubs,
      configuredMarkets: markets,
      refreshedAt: .now
    )
  }

  private func materialPurchaseAnalysisRefreshIdentity(
    kind: MaterialPurchaseCatalogKind,
    hubs: [MarketHubConfigurationSnapshot],
    authorizations: [AuthorizationSnapshot],
    clientID: String
  ) -> String {
    let marketIdentity = hubs.map { hub in
      let roles = hub.roles.map(\.rawValue).sorted().joined(separator: ",")
      let traderID = productionBasis.tradingLocations.first {
        $0.id == hub.id
      }?.marketTaxes.traderCharacterID
      let locationID = hub.location.locationID.map(String.init) ?? ""
      let solarSystemID = hub.location.solarSystemID.map(String.init) ?? ""
      let regionID = hub.location.regionID.map(String.init) ?? ""
      let traderCharacterID = traderID.map(String.init) ?? ""
      return [
        hub.id.uuidString,
        hub.location.id,
        hub.location.kind.rawValue,
        locationID,
        solarSystemID,
        regionID,
        roles,
        traderCharacterID,
      ].joined(separator: ":")
    }.joined(separator: "|")
    let authorizationIdentity = authorizations.map {
      [
        $0.id.uuidString,
        String($0.characterID),
        String($0.authorizedAt.timeIntervalSince1970),
        $0.scopes.sorted().joined(separator: ","),
      ].joined(separator: ":")
    }.sorted().joined(separator: "|")
    return [
      kind.rawValue,
      marketAnalysisContextIdentity,
      String(activeSDEBuild ?? -1),
      clientID.trimmingCharacters(in: .whitespacesAndNewlines),
      marketIdentity,
      authorizationIdentity,
    ].joined(separator: "#")
  }

  private func marketStructureAuthorization(
    authorizations: [AuthorizationSnapshot],
    clientID: String
  ) async -> MarketStructureAuthorization {
    let normalizedClientID = clientID.trimmingCharacters(
      in: .whitespacesAndNewlines
    )
    guard !normalizedClientID.isEmpty, !authorizations.isEmpty else {
      return .authorizationRequired
    }
    let eligibleAuthorizations = authorizations.filter {
      $0.scopes.contains(TradeHubMarketService.structureMarketScope)
    }
    guard !eligibleAuthorizations.isEmpty else { return .missingScope }

    var leasesByCharacterID: [Int64: AccessTokenLease] = [:]
    for authorization in eligibleAuthorizations.sorted(by: {
      $0.characterID < $1.characterID
    }) {
      do {
        let lease = try await authService(
          clientID: normalizedClientID
        ).accessTokenLease(characterID: authorization.characterID)
        leasesByCharacterID[lease.characterID] = lease
      } catch is CancellationError {
        return .unavailable
      } catch {
        continue
      }
    }
    return leasesByCharacterID.isEmpty
      ? .unavailable : .available(leasesByCharacterID)
  }

  nonisolated private static func materialPurchaseMarketFailure(
    _ error: Error
  ) -> (state: DataFreshness, diagnostic: String) {
    guard let esiError = error as? ESIError else {
      return (.unavailable, "esi.material-market.unavailable")
    }
    switch esiError {
    case .authorizationRequired:
      return (
        .forbidden,
        "esi.material-market.structure-authorization-required"
      )
    case .missingScope:
      return (.forbidden, "esi.material-market.structure-scope-missing")
    case .forbidden:
      return (.forbidden, "esi.material-market.structure-access-forbidden")
    case .notFound:
      return (.unavailable, "esi.material-market.structure-not-found")
    case .rateLimited:
      return (.unavailable, "esi.material-market.rate-limited")
    case .http(401):
      return (
        .forbidden,
        "esi.material-market.structure-token-unavailable"
      )
    default:
      return (.unavailable, "esi.material-market.unavailable")
    }
  }

  private func reactionFacilityCostContext(
    systemIndices: [IndustrySystemIndex]
  ) -> ReactionFacilityCostContext? {
    guard let selection = productionBasis.reactionSelection,
      !selection.needsReview,
      let profile = productionBasis.configuredReactionProfile,
      let structure = productionBasis.structure(id: selection.structureID),
      let system = productionBasis.systemConfiguration(
        for: .reaction,
        structure: structure
      )
    else { return nil }
    let systemIndex =
      system.costIndexOverride
      ?? systemIndices.first {
        $0.solarSystemID == profile.solarSystemID
          && $0.activity == .reaction
      }?.costIndex
    guard let systemIndex else { return nil }
    return ReactionFacilityCostContext(
      name: "\(profile.structureName) · \(system.solarSystemName)",
      materialMultiplier: profile.effectiveMaterialMultiplier,
      timeMultiplier: profile.effectiveTimeMultiplier,
      jobCostMultiplier: profile.effectiveJobCostMultiplier,
      facilityTaxRate: profile.facilityTaxRate,
      systemCostIndex: systemIndex,
      sccSurchargeRate: IndustryRuleSet.current.reactionSCCRate,
      alphaSurchargeRate:
        profile.cloneState == .alpha
        ? IndustryRuleSet.current.alphaSurchargeRate : 0,
      ruleVersion: profile.ruleVersion
    )
  }

  private func reactionLogisticsCostContext(
    origin: ProcurementLocation,
    packagedVolumes: [Int64: Double]
  ) -> ReactionLogisticsCostContext {
    let selectedStructure = productionBasis.structure(
      id: productionBasis.reactionStructureID
    )
    return ReactionLogisticsCostContext(
      configuration: pricingLogistics(),
      origin: origin,
      destinationName:
        selectedStructure?.name
        ?? productionBasis.configuredReactionProfile?.structureName
        ?? productionBasis.logistics.productionLocationName,
      destinationLocationID: selectedStructure?.structureID,
      packagedVolumes: packagedVolumes
    )
  }

  private func packagedVolumeWarnings(
    _ snapshot: Sourced<[Int64: Double]>
  ) -> [DomainWarning] {
    switch snapshot.state {
    case .fresh:
      return []
    case .partial:
      return [
        DomainWarning(
          code: "logistics.packaged-volume-partial",
          message:
            "Some authoritative packaged volumes could not be loaded from public ESI. Affected transport calculations remain unavailable; assembled SDE volume is not substituted.",
          severity: .warning,
          source: snapshot.source
        )
      ]
    case .stale:
      return [
        DomainWarning(
          code: "logistics.packaged-volume-stale",
          message:
            "The packaged-volume snapshot is stale. Transport calculations keep the retained value visibly sourced.",
          severity: .warning,
          source: snapshot.source
        )
      ]
    case .forbidden, .unavailable:
      return [
        DomainWarning(
          code: "logistics.packaged-volume-unavailable",
          message:
            "Authoritative packaged volumes are unavailable from public ESI. Transport calculations remain unavailable; assembled SDE volume is not substituted.",
          severity: .warning,
          source: snapshot.source
        )
      ]
    }
  }

  /// Product names the active SDE does not know; empty while no catalog can answer,
  /// so a missing catalog never blocks the input.
  func unknownPlannerProductNames(_ names: Set<String>) async -> Set<String> {
    guard (try? await catalog.activeSDEVersion()) != nil else { return [] }
    var unknown = Set<String>()
    for name in names {
      do {
        if try await catalog.typeID(named: name) == nil { unknown.insert(name) }
      } catch {
        return []
      }
    }
    return unknown
  }

  /// The location that builds each product, as the calculation will choose it.
  func plannerProductLocations(_ names: Set<String>) async -> [String: PlannerProductLocation] {
    var locations: [String: PlannerProductLocation] = [:]
    for name in names {
      guard let typeID = try? await catalog.typeID(named: name) else { continue }
      let definition = try? await catalog.productionDefinition(productTypeID: typeID)
      if definition?.activity.kind == .reaction {
        locations[name] = productionBasis.reactionSelection.map {
          PlannerProductLocation(structureID: $0.structureID, pool: .reaction)
        }
        continue
      }
      let classification = try? await catalog.industryClassification(productTypeID: typeID)
      locations[name] =
        productionBasis.selection(for: classification?.manufacturingCategory ?? .module)
        .map { PlannerProductLocation(structureID: $0.structureID, pool: .manufacturing) }
    }
    return locations
  }

  /// The Planner's manual list as quantities; `nil` after reporting an invalid line.
  func plannerManualStock(input: String) async -> [Int64: Int64]? {
    var quantities: [Int64: Int64]?
    await perform("Calculating production plan") {
      quantities = try await parseManualStock(input)
    }
    return quantities
  }

  private func parseManualStock(_ input: String) async throws
    -> [Int64: Int64]
  {
    var result: [Int64: Int64] = [:]
    guard input.utf8.count <= ProductionInputParser.maximumInputBytes else {
      throw IndustryPlannerError.invalidStock(line: 1, value: "")
    }
    var acceptedLineCount = 0
    for (offset, rawLine) in input.components(separatedBy: .newlines)
      .enumerated()
    {
      let line = rawLine.trimmingCharacters(in: .whitespaces)
      guard !line.isEmpty else { continue }
      acceptedLineCount += 1
      guard acceptedLineCount <= ProductionInputParser.maximumJobCount else {
        throw IndustryPlannerError.invalidStock(line: offset + 1, value: "")
      }
      let fields = line.split(
        separator: "|",
        omittingEmptySubsequences: false
      ).map { $0.trimmingCharacters(in: .whitespaces) }
      guard fields.count == 2,
        fields[0].utf8.count <= ProductionInputParser.maximumProductNameBytes,
        let quantity = Int64(fields[1]),
        quantity > 0,
        quantity <= Int64(ProductionInputParser.maximumWantedQuantity),
        let typeID = try await catalog.typeID(named: fields[0])
      else {
        throw IndustryPlannerError.invalidStock(
          line: offset + 1,
          value: rawLine
        )
      }
      let (sum, overflow) = result[typeID, default: 0]
        .addingReportingOverflow(quantity)
      guard !overflow,
        sum <= Int64(ProductionInputParser.maximumWantedQuantity)
      else {
        throw IndustryPlannerError.invalidStock(
          line: offset + 1,
          value: String(rawLine.prefix(512))
        )
      }
      result[typeID] = sum
    }
    return result
  }

  var availableAssetLocationIDs: [Int64] {
    guard let items = lastCharacterSync?.assets.value?.items else { return [] }
    return Array(Set(items.map(\.locationID))).sorted()
  }

  func resolveAssetTypeNames(_ typeIDs: Set<Int64>) async
    -> [Int64: String]
  {
    (try? await catalog.typeNames(ids: typeIDs)) ?? [:]
  }

  func refreshDashboardWealth(
    inputs: [DashboardWealthCharacterInput]
  ) async {
    guard !isRefreshingDashboardWealth, !inputs.isEmpty else { return }
    isRefreshingDashboardWealth = true
    dashboardWealthError = nil
    defer { isRefreshingDashboardWealth = false }
    do {
      let prices = try await JitaMarketService(esi: esi)
        .adjustedPriceSnapshot()
      let typeIDs = Set(
        inputs.flatMap { input in
          let assetTypeIDs =
            ((input.assets.value?.items ?? [])
            + (input.assets.value?.departedItems ?? [])).map(\.typeID)
          let corporationTypeIDs =
            input.corporationAssets?.value?.items.map(\.typeID) ?? []
          let contractTypeIDs =
            input.privateContracts?.value?.itemContracts.flatMap {
              $0.items.map(\.typeID)
            } ?? []
          return assetTypeIDs + corporationTypeIDs + contractTypeIDs
        }
      )
      async let typeNamesValue = catalog.typeNames(ids: typeIDs)
      async let assetClassificationsValue = catalog.industryClassifications(typeIDs: typeIDs)
      let typeNames = (try? await typeNamesValue) ?? [:]
      let assetClassifications = (try? await assetClassificationsValue) ?? [:]
      var definitionsByProductTypeID: [Int64: BlueprintDefinition] = [:]
      let inProgressProductTypeIDs = Set(
        inputs.flatMap { input in
          guard let jobs = input.industryJobs,
            [.fresh, .partial, .stale].contains(jobs.state)
          else { return [Int64]() }
          return (jobs.value ?? []).compactMap { job in
            guard let activity = job.dashboardActivity,
              activity == .manufacturing || activity == .reaction,
              !job.isDelivered,
              !job.isCancelledOrReverted
            else { return nil }
            return job.productTypeID
          }
        }
      )
      for productTypeID in inProgressProductTypeIDs.sorted() {
        guard !Task.isCancelled else { return }
        if let definition = try? await catalog.productionDefinition(
          productTypeID: productTypeID
        ) {
          definitionsByProductTypeID[productTypeID] = definition
        }
      }
      let fallbackUnitValues = await recursiveIndustryMaterialValues(
        jobDefinitions: definitionsByProductTypeID,
        prices: prices.prices
      )
      // The projections walk every asset, job and blueprint of all
      // characters; they are pure, so they run off the main actor.
      let (jobValues, inProgressIndustryValues) = await Task.detached(
        priority: .userInitiated
      ) {
        let jobValues = DashboardInProgressIndustryProjector.projectJobs(
          inputs: inputs, prices: prices.prices,
          definitionsByProductTypeID: definitionsByProductTypeID,
          fallbackUnitValues: fallbackUnitValues
        )
        let inProgressIndustryValues =
          DashboardInProgressIndustryProjector.project(
            inputs: inputs,
            prices: prices.prices,
            definitionsByProductTypeID: definitionsByProductTypeID,
            fallbackUnitValues: fallbackUnitValues,
            jobValues: jobValues
          )
        return (jobValues, inProgressIndustryValues)
      }.value
      let productIDs = Set(jobValues.compactMap { $0.ownedJob.job.productTypeID })
      dashboardIndustryProductNames = (try? await catalog.typeNames(ids: productIDs)) ?? [:]
      dashboardIndustryJobValues = jobValues
      let blueprintValuation = await dashboardBlueprintValuation(
        inputs: inputs,
        prices: prices,
        assetClassifications: assetClassifications
      )
      guard !Task.isCancelled else { return }
      let snapshot = await Task.detached(priority: .userInitiated) {
        DashboardWealthProjector.project(
          inputs: inputs,
          prices: prices,
          typeNames: typeNames,
          assetClassifications: assetClassifications,
          inProgressIndustryValues: inProgressIndustryValues,
          blueprintValuation: blueprintValuation
        )
      }.value
      guard !Task.isCancelled else { return }
      dashboardWealthSnapshot = snapshot
      if snapshot.assetTransit == nil {
        wealthRevaluationAttempts = 0
      }
    } catch {
      dashboardWealthError =
        "The current ESI reference prices could not be loaded."
    }
  }

  /// Loads SDE production definitions for job inputs without an ESI
  /// reference price, level by level, so their unit value can be derived
  /// recursively from their own inputs.
  private func recursiveIndustryMaterialValues(
    jobDefinitions: [Int64: BlueprintDefinition],
    prices: [Int64: AdjustedPrice]
  ) async -> [Int64: Double] {
    func isPriced(_ typeID: Int64) -> Bool {
      guard let reference = prices[typeID],
        let price = reference.averagePrice ?? reference.adjustedPrice
      else { return false }
      return price.isFinite && price >= 0
    }
    let unpriced = Set(
      jobDefinitions.values.flatMap(\.activity.materials).map(\.typeID)
    ).filter { !isPriced($0) }
    guard !unpriced.isEmpty else { return [:] }
    var definitions: [Int64: BlueprintDefinition] = [:]
    var frontier = unpriced
    var visited = Set<Int64>()
    for _ in 0..<DashboardRecursiveMaterialValuator.maximumDepth {
      var next = Set<Int64>()
      for typeID in frontier.sorted() where !visited.contains(typeID) {
        guard !Task.isCancelled else { return [:] }
        visited.insert(typeID)
        guard
          let definition = try? await catalog.productionDefinition(
            productTypeID: typeID
          )
        else { continue }
        definitions[typeID] = definition
        next.formUnion(
          definition.activity.materials.map(\.typeID).filter { !isPriced($0) }
        )
      }
      frontier = next.subtracting(visited)
      if frontier.isEmpty { break }
    }
    return DashboardRecursiveMaterialValuator.unitValues(
      for: unpriced,
      prices: prices,
      definitionsByProductTypeID: definitions
    )
  }

  /// Collects BPO research definitions and public BPC Contract offers for the
  /// blueprints in personal and corporation assets.
  private func dashboardBlueprintValuation(
    inputs: [DashboardWealthCharacterInput],
    prices: ReferencePriceSnapshot,
    assetClassifications: [Int64: IndustryItemClassification]
  ) async -> DashboardWealthBlueprintValuation {
    func isBlueprintType(_ typeID: Int64) -> Bool {
      assetClassifications[typeID]?.categoryName
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .caseInsensitiveCompare("Blueprint") == .orderedSame
    }
    var originalTypeIDs = Set<Int64>()
    var copyTypeIDs = Set<Int64>()
    for input in inputs {
      // Departed blueprints keep their value in the transit notice.
      let records =
        (input.blueprints.flatMap {
          [.fresh, .partial, .stale].contains($0.state) ? $0.value : nil
        } ?? []) + (input.assets.value?.departedBlueprints ?? [])
      let recordsByItemID = Dictionary(
        records.map { ($0.id, $0) },
        uniquingKeysWith: { first, _ in first }
      )
      for record in records {
        switch record.kind {
        case .original: originalTypeIDs.insert(record.blueprintTypeID)
        case .copy: copyTypeIDs.insert(record.blueprintTypeID)
        case .unknown: break
        }
      }
      let items =
        (input.assets.value?.items ?? [])
        + (input.assets.value?.departedItems ?? [])
        + (input.corporationAssets?.value?.items ?? [])
      for item in items where recordsByItemID[item.id] == nil {
        if item.isBlueprintCopy == true || item.quantity == -2 {
          copyTypeIDs.insert(item.typeID)
        } else if item.quantity == -1 || isBlueprintType(item.typeID) {
          originalTypeIDs.insert(item.typeID)
        }
      }
    }
    var definitions: [Int64: BlueprintResearchDefinition] = [:]
    for typeID in originalTypeIDs.sorted() {
      guard !Task.isCancelled else { return .empty }
      if let definition = try? await catalog.blueprintResearchDefinition(
        blueprintTypeID: typeID
      ) {
        definitions[typeID] = definition
      }
    }
    if !definitions.isEmpty, industrySystemIndices == nil {
      industrySystemIndices = await loadIndustrySystemIndices()
    }
    var copyOffers: [Int64: [PublicContractSearchResult]] = [:]
    var copyProducts: [Int64: BlueprintProduct] = [:]
    if !copyTypeIDs.isEmpty,
      publicContractStoreState == .ready,
      let publicContractIndexer
    {
      copyOffers =
        (try? await publicContractIndexer.includedOfferSnapshot(
          typeIDs: copyTypeIDs,
          limitPerType: 500
        ).offers) ?? [:]
      // The product of one run bounds a plausible copy price per run.
      copyProducts =
        (try? await catalog.manufacturingProducts(
          blueprintTypeIDs: copyTypeIDs
        )) ?? [:]
    }
    return DashboardBlueprintValuationBuilder.build(
      inputs: inputs,
      definitions: definitions,
      pricing: BlueprintResearchPricingInput(
        adjustedPrices: prices.prices,
        adjustedPriceSource: prices.source,
        materialFacility: researchFacilityContext(activity: .materialEfficiency),
        timeFacility: researchFacilityContext(activity: .timeEfficiency)
      ),
      copyOffers: copyOffers,
      copyProducts: copyProducts
    )
  }

  func resolveAssetTypeClassifications(_ typeIDs: Set<Int64>) async
    -> [Int64: IndustryItemClassification]
  {
    (try? await catalog.industryClassifications(typeIDs: typeIDs)) ?? [:]
  }

  func prepareAssetWarehouse(
    identity: String,
    payloads: [StoredAssetSnapshotPayload]
  ) async -> PreparedAssetWarehouse {
    await assetWarehouseProjectionCache.prepare(
      identity: identity,
      payloads: payloads
    )
  }

  func prepareProductionWarehouse(
    from prepared: PreparedAssetWarehouse
  ) async -> PreparedAssetWarehouse {
    let locationIDs = productionBasis.productionWarehouseScope.locationIDs
    guard !locationIDs.isEmpty else {
      return prepared.filtered(locationIDs: [], excludingTypeIDs: [])
    }
    let classifications =
      (try? await catalog.industryClassifications(
        typeIDs: Set(prepared.factualQuantities.keys)
      )) ?? [:]
    let shipTypeIDs = Set(
      classifications.compactMap { typeID, classification in
        classification.categoryName.caseInsensitiveCompare("Ship")
          == .orderedSame ? typeID : nil
      }
    )
    return prepared.filtered(
      locationIDs: locationIDs,
      excludingTypeIDs: shipTypeIDs,
      excludingContentsOfTypeIDs: shipTypeIDs
    )
  }

  func resolveAssetLocationNames(_ locationIDs: Set<Int64>) async
    -> Sourced<[Int64: String]>
  {
    await universeNameService.names(for: locationIDs)
  }

  func searchAssetTypes(matching query: String) async throws
    -> [ItemTypeSearchResult]
  {
    try await catalog.searchItemTypes(matching: query, limit: 80)
  }

  /// Exact English or German item names pasted from the EVE client.
  func resolveItemTypeNames(_ names: [String]) async throws
    -> [String: ItemTypeNameResolution]
  {
    try await catalog.resolveItemTypeNames(names)
  }

  func searchPlannerManufacturingProducts(matching query: String) async throws
    -> [ManufacturingProductSearchResult]
  {
    try await catalog.searchManufacturingProducts(
      matching: query,
      limit: 80
    )
  }

  /// The product a build link click hands to the Planner's product adder.
  func plannerBuildTarget(displayedTypeID: Int64) async throws
    -> PlannerBuildTarget?
  {
    try await catalog.plannerBuildTarget(displayedTypeID: displayedTypeID)
  }

  func consolidationScienceDefinitions(_ blueprintID: Int64) async throws -> ([BlueprintScienceActivityDefinition], [BlueprintDecryptorDefinition]) {
    async let activities = catalog.blueprintScienceActivities(blueprintTypeID: blueprintID)
    async let decryptors = catalog.decryptorDefinitions()
    return try await (activities, decryptors)
  }
  /// One owned Blueprint copy used by a planned job.
  struct OwnedBPCUse: Sendable {
    let blueprintTypeID: Int64
    let usedRuns: Int
    let materialEfficiency: Int
    let timeEfficiency: Int
    let availableRuns: Int?
  }

  /// Values owned Blueprint copies: cheapest equal-or-better public BPC
  /// Contract per run first, otherwise the estimated copy (T1) or expected
  /// invention (T2) cost per run. A use that cannot be valued is `nil`.
  func ownedBPCValues(
    uses: [OwnedBPCUse],
    contractOffers: [Int64: [ProductionTreeContractBlueprintOption]],
    capabilities: [CharacterCapabilitySnapshot]
  ) async -> [OwnedBPCValue?] {
    var results: [OwnedBPCValue?] = uses.map { use in
      OwnedBPCValuation.marketValue(
        usedRuns: use.usedRuns,
        materialEfficiency: use.materialEfficiency,
        timeEfficiency: use.timeEfficiency,
        offers: contractOffers[use.blueprintTypeID] ?? []
      ).map { OwnedBPCValue(amount: $0, basis: .contractMarket) }
    }
    guard results.contains(where: { $0 == nil }),
      let inputs = await scienceCostInputs()
    else { return results }
    var missingInventionTypeIDs: Set<Int64> = []
    for (index, use) in uses.enumerated() where results[index] == nil {
      if let definition = try? await catalog.productionDefinition(
        productTypeID: use.blueprintTypeID
      ), definition.activity.kind == .invention {
        missingInventionTypeIDs.insert(use.blueprintTypeID)
      }
    }
    await inputs.prefetchInventionMaterials(
      outputBlueprintTypeIDs: missingInventionTypeIDs,
      catalog: catalog
    )
    for (index, use) in uses.enumerated() where results[index] == nil {
      guard use.usedRuns > 0 else { continue }
      guard missingInventionTypeIDs.contains(use.blueprintTypeID) else {
        if let perRun = await copyCostPerRun(use.blueprintTypeID, inputs: inputs) {
          results[index] = OwnedBPCValue(
            amount: perRun * Double(use.usedRuns),
            basis: .copyEstimate
          )
        }
        continue
      }
      guard
        let estimate = await inventionCost(
          outputBlueprintTypeID: use.blueprintTypeID,
          inputs: inputs,
          capabilities: capabilities,
          decryptorCandidates: { baseRuns, decryptors in
            OwnedBPCValuation.decryptorCandidates(
              materialEfficiency: use.materialEfficiency,
              timeEfficiency: use.timeEfficiency,
              availableRuns: use.availableRuns,
              baseRuns: baseRuns,
              decryptors: decryptors
            )
          }
        ),
        let perRun = estimate.costPerRun
      else { continue }
      results[index] = OwnedBPCValue(
        amount: perRun * Double(use.usedRuns),
        basis: .inventionEstimate,
        decryptorTypeID: estimate.candidates.count == 1
          ? estimate.candidates[0]?.typeID : nil,
        isAmbiguous: estimate.candidates.count > 1
      )
    }
    return results
  }

  // MARK: Science cost estimates (copy and invention)

  /// Shared price inputs of copy and invention estimates: ESI adjusted
  /// prices for the job fees, decryptor definitions and Main-Hub order books
  /// for datacores and decryptors.
  @MainActor
  final class ScienceCostInputs {
    let prices: [Int64: AdjustedPrice]
    let decryptors: [BlueprintDecryptorDefinition]
    private let loadBook: (Set<Int64>) async -> PreparedMarketOrderBook?
    private var book: PreparedMarketOrderBook?
    private var bookTypeIDs: Set<Int64> = []

    init(
      prices: [Int64: AdjustedPrice],
      decryptors: [BlueprintDecryptorDefinition],
      loadBook: @escaping (Set<Int64>) async -> PreparedMarketOrderBook?
    ) {
      self.prices = prices
      self.decryptors = decryptors
      self.loadBook = loadBook
    }

    /// Loads one Main-Hub order book for every invention input at once.
    func prefetchInventionMaterials(
      outputBlueprintTypeIDs: Set<Int64>,
      catalog: SQLiteStaticCatalog
    ) async {
      let materialTypeIDs = await Self.inventionMaterialTypeIDs(
        outputBlueprintTypeIDs: outputBlueprintTypeIDs,
        catalog: catalog
      )
      await ensureBook(Set(decryptors.map(\.typeID)).union(materialTypeIDs))
    }

    /// The SDE lookups of the prefetch, off the main thread.
    nonisolated private static func inventionMaterialTypeIDs(
      outputBlueprintTypeIDs: Set<Int64>,
      catalog: SQLiteStaticCatalog
    ) async -> Set<Int64> {
      var typeIDs: Set<Int64> = []
      for outputTypeID in outputBlueprintTypeIDs {
        guard
          let invention = try? await catalog.productionDefinition(
            productTypeID: outputTypeID
          ),
          invention.activity.kind == .invention,
          let activity = (try? await catalog.blueprintScienceActivities(
            blueprintTypeID: invention.blueprintTypeID
          ))?.first(where: { $0.kind == .invention })
        else { continue }
        typeIDs.formUnion(activity.materials.map(\.typeID))
      }
      return typeIDs
    }

    /// The loaded order book and the types it covers, for estimates that
    /// run off the main thread.
    var loadedBook: (book: PreparedMarketOrderBook, typeIDs: Set<Int64>)? {
      book.map { ($0, bookTypeIDs) }
    }

    nonisolated static func buyCost(
      _ materials: [BlueprintMaterial],
      book: PreparedMarketOrderBook?
    ) -> Double? {
      var total = 0.0
      for material in materials {
        guard
          let cost = book?.quote(
            typeID: material.typeID,
            quantity: material.quantity,
            scenario: .materialBuy
          ).total
        else { return nil }
        total += cost
      }
      return total.isFinite ? total : nil
    }

    func buyCost(_ materials: [BlueprintMaterial]) async -> Double? {
      await ensureBook(Set(materials.map(\.typeID)))
      return Self.buyCost(materials, book: book)
    }

    private func ensureBook(_ typeIDs: Set<Int64>) async {
      guard !typeIDs.isSubset(of: bookTypeIDs) else { return }
      let wanted = bookTypeIDs.union(typeIDs)
      guard let loaded = await loadBook(wanted) else { return }
      book = loaded
      bookTypeIDs = wanted
    }
  }

  struct InventionCostEstimate: Sendable {
    let costPerRun: Double?
    let attemptCost: Double?
    let successProbability: Double?
    let outputRuns: Int?
    let candidates: [BlueprintDecryptorDefinition?]
  }

  /// Everything an invention or copy estimate reads besides the SDE and the
  /// order book, as values, so the estimate runs off the main thread
  /// (GESCHWINDIGKEIT T17).
  struct ScienceCostContext: Sendable {
    let prices: [Int64: AdjustedPrice]
    let decryptors: [BlueprintDecryptorDefinition]
    let copyFeeFactor: Double?
    let inventionFeeFactor: Double?
  }

  private func scienceCostContext(
    inputs: ScienceCostInputs
  ) -> ScienceCostContext {
    ScienceCostContext(
      prices: inputs.prices,
      decryptors: inputs.decryptors,
      copyFeeFactor: scienceFeeFactor(for: .copying),
      inventionFeeFactor: scienceFeeFactor(for: .invention)
    )
  }

  func scienceCostInputs() async -> ScienceCostInputs? {
    guard
      let prices = try? await JitaMarketService(esi: esi)
        .adjustedPriceSnapshot().prices
    else { return nil }
    if industrySystemIndices == nil {
      industrySystemIndices = await loadIndustrySystemIndices()
    }
    let decryptors = (try? await catalog.decryptorDefinitions()) ?? []
    let hub = productionBasis.mainTradingLocation?.location
    let marketClient = esi
    return ScienceCostInputs(
      prices: prices,
      decryptors: decryptors,
      loadBook: { typeIDs in
        guard let hub, let regionID = hub.regionID,
          let locationID = hub.locationID,
          let snapshot = try? await TradeHubMarketService(esi: marketClient)
            .orderSnapshot(
              typeIDs: typeIDs,
              regionID: regionID,
              locationID: locationID
            )
        else { return nil }
        return PreparedMarketOrderBook(snapshot: snapshot)
      }
    )
  }

  nonisolated private static func estimatedItemValue(
    _ blueprintTypeID: Int64,
    catalog: SQLiteStaticCatalog,
    prices: [Int64: AdjustedPrice]
  ) async -> Double? {
    guard
      let definition = try? await catalog
        .consolidationManufacturingDefinition(blueprintTypeID)
    else { return nil }
    return OwnedBPCValuation.estimatedItemValue(
      materials: definition.activity.materials,
      adjustedPrices: prices
    )
  }

  nonisolated private static func copyCostPerRun(
    _ blueprintTypeID: Int64,
    catalog: SQLiteStaticCatalog,
    context: ScienceCostContext
  ) async -> Double? {
    guard
      let value = await estimatedItemValue(
        blueprintTypeID,
        catalog: catalog,
        prices: context.prices
      ),
      let factor = context.copyFeeFactor
    else { return nil }
    return OwnedBPCValuation.scienceJobCostPerRun(
      estimatedItemValue: value,
      feeFactor: factor
    )
  }

  private func copyCostPerRun(
    _ blueprintTypeID: Int64,
    inputs: ScienceCostInputs
  ) async -> Double? {
    await Self.copyCostPerRun(
      blueprintTypeID,
      catalog: catalog,
      context: scienceCostContext(inputs: inputs)
    )
  }

  /// Expected invention cost per output run: T1 copy job, datacores and
  /// decryptor at the Main Hub and the invention job fee per attempt,
  /// divided by success probability (best trained skills across all
  /// characters) and output runs. An ambiguous decryptor is valued as the
  /// mean over all candidates. `nil` when the output is not invented.
  func inventionCost(
    outputBlueprintTypeID: Int64,
    inputs: ScienceCostInputs,
    capabilities: [CharacterCapabilitySnapshot],
    decryptorCandidates: @Sendable (Int, [BlueprintDecryptorDefinition])
      -> [BlueprintDecryptorDefinition?]? = { _, _ in [nil] }
  ) async -> InventionCostEstimate? {
    await Self.inventionCost(
      outputBlueprintTypeID: outputBlueprintTypeID,
      catalog: catalog,
      context: scienceCostContext(inputs: inputs),
      capabilities: capabilities,
      decryptorCandidates: decryptorCandidates,
      buyCost: { await inputs.buyCost($0) }
    )
  }

  /// The estimate itself. It runs off the main thread; `buyCost` prices the
  /// attempt's materials at the Main Hub.
  nonisolated static func inventionCost(
    outputBlueprintTypeID: Int64,
    catalog: SQLiteStaticCatalog,
    context: ScienceCostContext,
    capabilities: [CharacterCapabilitySnapshot],
    decryptorCandidates: @Sendable (Int, [BlueprintDecryptorDefinition])
      -> [BlueprintDecryptorDefinition?]?,
    buyCost: @Sendable ([BlueprintMaterial]) async -> Double?
  ) async -> InventionCostEstimate? {
    guard
      let invention = try? await catalog.productionDefinition(
        productTypeID: outputBlueprintTypeID
      ),
      invention.activity.kind == .invention
    else { return nil }
    let unavailable = InventionCostEstimate(
      costPerRun: nil,
      attemptCost: nil,
      successProbability: nil,
      outputRuns: nil,
      candidates: []
    )
    let sourceBlueprintTypeID = invention.blueprintTypeID
    guard
      let activity = (try? await catalog.blueprintScienceActivities(
        blueprintTypeID: sourceBlueprintTypeID
      ))?.first(where: { $0.kind == .invention }),
      let baseRuns = activity.products.first(where: {
        $0.typeID == outputBlueprintTypeID
      }).map({ Int(clamping: $0.quantity) }),
      let candidates = decryptorCandidates(baseRuns, context.decryptors),
      let copyCost = await copyCostPerRun(
        sourceBlueprintTypeID,
        catalog: catalog,
        context: context
      ),
      let productValue = await estimatedItemValue(
        outputBlueprintTypeID,
        catalog: catalog,
        prices: context.prices
      ),
      let inventionFactor = context.inventionFeeFactor,
      let inventionFee = OwnedBPCValuation.scienceJobCostPerRun(
        estimatedItemValue: productValue,
        feeFactor: inventionFactor
      )
    else { return unavailable }
    // Best trained level of every required skill across all characters.
    let skillLevels = Dictionary(
      uniqueKeysWithValues: activity.requiredSkills.compactMap {
        skill -> (Int64, Int)? in
        capabilities.compactMap { $0.skillLevel(skill.typeID) }.max()
          .map { (skill.typeID, $0) }
      }
    )
    var candidateCosts: [Double?] = []
    var lastAttempt: Double?
    var lastPlan: BlueprintInventionPlan?
    for decryptor in candidates {
      guard
        let materials = await buyCost(
          activity.materials
            + (decryptor.map {
              [BlueprintMaterial(typeID: $0.typeID, quantity: 1)]
            } ?? [])
        )
      else {
        candidateCosts.append(nil)
        continue
      }
      let attemptCost = copyCost + materials + inventionFee
      let plan = try? BlueprintSciencePlanner.inventionPlan(
        inputBPC: .ownedBPC(itemID: 0),
        inputBlueprintTypeID: sourceBlueprintTypeID,
        selectedOutputBlueprintTypeID: outputBlueprintTypeID,
        activity: activity,
        characterID: 0,
        characterName: "",
        trainedSkillLevels: skillLevels,
        decryptor: decryptor,
        attemptCost: attemptCost,
        requiredSuccesses: 1
      )
      lastAttempt = attemptCost
      lastPlan = plan
      candidateCosts.append(
        plan.flatMap {
          OwnedBPCValuation.inventionCostPerRun(
            attemptCost: attemptCost,
            successProbability: $0.successProbability,
            outputRuns: $0.outputRuns
          )
        }
      )
    }
    return InventionCostEstimate(
      costPerRun: OwnedBPCValuation.average(candidateCosts),
      attemptCost: candidates.count == 1 ? lastAttempt : nil,
      successProbability: candidates.count == 1
        ? lastPlan?.successProbability : nil,
      outputRuns: candidates.count == 1 ? lastPlan?.outputRuns : nil,
      candidates: candidates
    )
  }

  /// Invention estimates for the Tech II and Tech III Blueprints of the
  /// opportunity lists, without decryptor. Identical type sets are reused
  /// for one hour.
  func loadOpportunityInventionEstimates(blueprintTypeIDs: Set<Int64>) async {
    guard !blueprintTypeIDs.isEmpty else { return }
    let wanted = blueprintTypeIDs.subtracting(opportunityInventionEstimates.keys)
    if wanted.isEmpty, let loadedAt = opportunityInventionEstimatesLoadedAt,
      Date().timeIntervalSince(loadedAt) < 60 * 60
    {
      return
    }
    // A request during a running estimate is queued, never dropped.
    guard !isEstimatingOpportunityInvention else {
      pendingInventionTypeIDs.formUnion(blueprintTypeIDs)
      return
    }
    isEstimatingOpportunityInvention = true
    let inventionWatch = PerformanceStopwatch("hub.invention")
    defer { inventionWatch.finish("types=\(blueprintTypeIDs.count)") }
    await estimateOpportunityInvention(blueprintTypeIDs: blueprintTypeIDs)
    while !pendingInventionTypeIDs.isEmpty, !Task.isCancelled {
      let pending = pendingInventionTypeIDs
      pendingInventionTypeIDs = []
      await estimateOpportunityInvention(blueprintTypeIDs: pending)
    }
    isEstimatingOpportunityInvention = false
  }

  private func estimateOpportunityInvention(
    blueprintTypeIDs: Set<Int64>
  ) async {
    guard let inputs = await scienceCostInputs() else {
      opportunityInventionError =
        "Invention costs could not be estimated because ESI reference prices are unavailable."
      return
    }
    await inputs.prefetchInventionMaterials(
      outputBlueprintTypeIDs: blueprintTypeIDs,
      catalog: catalog
    )
    // The whole list is estimated off the main thread (GESCHWINDIGKEIT
    // T17); only inputs the prefetched order book does not cover fall back
    // to the main-actor lookup.
    let loadedBook = inputs.loadedBook
    guard
      let estimates = await Self.opportunityInventionEstimates(
        blueprintTypeIDs: blueprintTypeIDs.sorted(),
        catalog: catalog,
        context: scienceCostContext(inputs: inputs),
        capabilities: rememberedCapabilities,
        buyCost: { materials in
          if let loadedBook,
            materials.allSatisfy({ loadedBook.typeIDs.contains($0.typeID) })
          {
            return ScienceCostInputs.buyCost(materials, book: loadedBook.book)
          }
          return await inputs.buyCost(materials)
        }
      )
    else { return }
    let merged = opportunityInventionEstimates.merging(estimates) { $1 }
    opportunityInventionEstimatesLoadedAt = .now
    // Unchanged estimates keep the revision, so the opportunity tables do
    // not recompute after a refresh that produced the same values.
    if merged != opportunityInventionEstimates {
      opportunityInventionEstimates = merged
      opportunityInventionRevision = UUID()
    }
    opportunityInventionError = nil
  }

  /// `nil` when the task was cancelled; nothing is published then.
  nonisolated private static func opportunityInventionEstimates(
    blueprintTypeIDs: [Int64],
    catalog: SQLiteStaticCatalog,
    context: ScienceCostContext,
    capabilities: [CharacterCapabilitySnapshot],
    buyCost: @Sendable ([BlueprintMaterial]) async -> Double?
  ) async -> [Int64: ManufacturingOpportunityInventionEstimate]? {
    var estimates: [Int64: ManufacturingOpportunityInventionEstimate] = [:]
    for typeID in blueprintTypeIDs {
      if Task.isCancelled { return nil }
      guard
        let estimate = await inventionCost(
          outputBlueprintTypeID: typeID,
          catalog: catalog,
          context: context,
          capabilities: capabilities,
          decryptorCandidates: { _, _ in [nil] },
          buyCost: buyCost
        )
      else {
        estimates[typeID] = .notInvented
        continue
      }
      estimates[typeID] = ManufacturingOpportunityInventionEstimate(
        costPerRun: estimate.costPerRun,
        attemptCost: estimate.attemptCost,
        successProbability: estimate.successProbability,
        outputRuns: estimate.outputRuns
      )
    }
    return estimates
  }

  func consolidationManufacturingDefinition(_ blueprintID: Int64) async throws -> BlueprintDefinition? {
    try await catalog.consolidationManufacturingDefinition(blueprintID)
  }

  func blueprintResearchQuote(
    for instance: OwnedBlueprintInstance
  ) async throws -> BlueprintResearchCostQuote {
    async let definitionValue = catalog.blueprintResearchDefinition(
      blueprintTypeID: instance.blueprintTypeID
    )
    async let priceValue = JitaMarketService(esi: esi)
      .adjustedPriceSnapshot()
    let definition = try await definitionValue
    guard let definition else {
      throw BlueprintResearchError.definitionUnavailable(
        instance.blueprintTypeID
      )
    }
    let prices = try await priceValue
    if industrySystemIndices == nil {
      industrySystemIndices = await loadIndustrySystemIndices()
    }
    let pricing = BlueprintResearchPricingInput(
      adjustedPrices: prices.prices,
      adjustedPriceSource: prices.source,
      materialFacility: researchFacilityContext(
        activity: .materialEfficiency
      ),
      timeFacility: researchFacilityContext(
        activity: .timeEfficiency
      )
    )
    return BlueprintResearchCostCalculator.quote(
      instance: instance,
      definition: definition,
      pricing: pricing
    )
  }

  private func researchFacilityContext(
    activity: BlueprintResearchActivity
  ) -> BlueprintResearchFacilityContext? {
    scienceFacilityContext(
      industryActivity: activity.industryActivity,
      researchActivity: activity
    )
  }

  /// Fee factor (SCI × bonus + taxes) of the configured science facility for
  /// copying or invention, or `nil` when it is not configured.
  private func scienceFeeFactor(
    for industryActivity: IndustryActivitySystem
  ) -> Double? {
    scienceFacilityContext(
      industryActivity: industryActivity,
      researchActivity: .materialEfficiency
    )?.totalFeeFactor
  }

  private func scienceFacilityContext(
    industryActivity: IndustryActivitySystem,
    researchActivity activity: BlueprintResearchActivity
  ) -> BlueprintResearchFacilityContext? {
    guard
      let system = productionBasis.systemConfiguration(
        for: industryActivity
      ),
      system.solarSystemID > 0,
      let selection = productionBasis.scienceSelection(
        for: industryActivity
      ),
      let structure = productionBasis.structure(id: selection.structureID)
    else { return nil }

    let index: Double
    let source: SourceIdentity
    let indexNeedsReview: Bool
    if let override = system.costIndexOverride,
      override.isFinite,
      override >= 0
    {
      index = override
      source = SourceIdentity(
        provider: "Production Basis",
        version: productionBasis.ruleVersion
      )
      indexNeedsReview = false
    } else {
      guard
        let sourcedIndices = industrySystemIndices,
        let systems = sourcedIndices.value,
        let systemIndices = systems.first(where: {
          $0.solarSystemID == system.solarSystemID
        }),
        let activityIndex = systemIndices.indices.first(where: {
          $0.activity == industryActivity.costActivity
        }),
        activityIndex.value.isFinite,
        activityIndex.value >= 0
      else { return nil }
      index = activityIndex.value
      source = sourcedIndices.source
      indexNeedsReview = sourcedIndices.state != .fresh
    }

    let alphaRate =
      productionBasis.cloneState == .alpha
      ? IndustryRuleSet.current.alphaSurchargeRate : 0
    return BlueprintResearchFacilityContext(
      activity: activity,
      solarSystemID: system.solarSystemID,
      solarSystemName: system.solarSystemName,
      facilityName: structure.displayName,
      systemCostIndex: index,
      jobCostMultiplier: selection.jobCostMultiplier,
      facilityTaxRate: structure.facilityTaxRate,
      sccSurchargeRate: IndustryRuleSet.current.researchSCCRate,
      alphaSurchargeRate: alphaRate,
      needsReview:
        selection.needsReview
        || indexNeedsReview,
      source: source
    )
  }

  func searchSolarSystems(matching query: String) async throws
    -> [SolarSystemOption]
  {
    try await solarSystemSearch.search(
      query: query,
      limit: SolarSystemSearchService.maximumInteractiveSearchResults
    )
  }

  func prepareSolarSystemSearchIndex() async throws -> Int {
    try await solarSystemSearch.prepareSearchIndex()
  }

  func resolveSolarSystem(_ systemID: Int64) async throws
    -> SolarSystemDetails
  {
    try await solarSystemSearch.details(systemID: systemID)
  }

  func searchAccessibleStructures(
    matching query: String,
    in solarSystemID: Int64,
    authorization: AuthorizationSnapshot,
    clientID: String
  ) async throws -> Sourced<[PlayerStructureOption]> {
    let auth = authService(clientID: clientID)
    let lease = try await auth.accessTokenLease(
      characterID: authorization.characterID
    )
    return try await playerStructureSearch.search(
      query: query,
      solarSystemID: solarSystemID,
      characterID: authorization.characterID,
      lease: lease
    )
  }

  func searchAccessibleStructures(
    matching query: String,
    authorization: AuthorizationSnapshot,
    clientID: String
  ) async throws -> Sourced<[PlayerStructureOption]> {
    let auth = authService(clientID: clientID)
    let lease = try await auth.accessTokenLease(
      characterID: authorization.characterID
    )
    return try await playerStructureSearch.search(
      query: query,
      characterID: authorization.characterID,
      lease: lease
    )
  }

  func searchNPCTradingLocations(
    matching query: String
  ) async throws -> Sourced<[TradingLocationSearchOption]> {
    try await tradingLocationSearch.searchNPCStations(query: query)
  }

  func loadNPCStations(
    in solarSystemID: Int64,
    force: Bool = false
  ) async throws -> Sourced<[TradingLocationSearchOption]> {
    try await tradingLocationSearch.stations(
      inSolarSystemID: solarSystemID,
      force: force
    )
  }

  func loadAccessibleStructures(
    in solarSystemID: Int64,
    systemName: String,
    authorizations: [AuthorizationSnapshot],
    clientID: String
  ) async -> Sourced<[PlayerStructureOption]> {
    let source = SourceIdentity(
      provider: "ESI",
      version: EVEConstants.esiCompatibilityDate
    )
    guard solarSystemID > 0 else {
      return Sourced(
        state: .unavailable,
        value: nil,
        source: source,
        diagnostics: ["esi.system-structures.invalid-system"]
      )
    }
    guard !clientID.isEmpty else {
      return Sourced(
        state: .unavailable,
        value: nil,
        source: source,
        diagnostics: ["esi.system-structures.client-id-missing"]
      )
    }
    let capableAuthorizations = authorizations.filter {
      $0.scopes.contains(PlayerStructureSearchService.searchScope)
        && $0.scopes.contains(PlayerStructureSearchService.detailScope)
    }
    guard !capableAuthorizations.isEmpty else {
      return Sourced(
        state: .forbidden,
        value: nil,
        source: source,
        diagnostics: ["esi.system-structures.scopes-missing"]
      )
    }

    var optionsByID: [Int64: PlayerStructureOption] = [:]
    var diagnostics: [String] = []
    var successfulCharacters = 0
    var latestSource = source
    for authorization in capableAuthorizations {
      do {
        let auth = authService(clientID: clientID)
        let lease = try await auth.accessTokenLease(
          characterID: authorization.characterID
        )
        let snapshot = try await playerStructureSearch.search(
          query: systemName,
          solarSystemID: solarSystemID,
          characterID: authorization.characterID,
          lease: lease
        )
        successfulCharacters += 1
        if snapshot.source.capturedAt > latestSource.capturedAt {
          latestSource = snapshot.source
        }
        for option in snapshot.value ?? [] {
          optionsByID[option.id] = option
        }
        diagnostics.append(contentsOf: snapshot.diagnostics)
      } catch ESIError.missingScope {
        diagnostics.append(
          "esi.system-structures.character-scope-missing:\(authorization.characterID)"
        )
      } catch ESIError.forbidden {
        diagnostics.append(
          "esi.system-structures.character-forbidden:\(authorization.characterID)"
        )
      } catch {
        diagnostics.append(
          "esi.system-structures.character-unavailable:\(authorization.characterID)"
        )
      }
    }
    let values = optionsByID.values.sorted {
      $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
    guard successfulCharacters > 0 else {
      return Sourced(
        state: .unavailable,
        value: nil,
        source: latestSource,
        diagnostics: Array(diagnostics.prefix(32))
      )
    }
    return Sourced(
      state: diagnostics.isEmpty ? .fresh : .partial,
      value: values,
      source: latestSource,
      diagnostics: Array(diagnostics.prefix(32))
    )
  }

  func resolveNPCTradingLocation(
    _ location: ProcurementLocation
  ) async throws -> ProcurementLocation {
    guard let stationID = location.locationID else { return location }
    return try await tradingLocationSearch.resolveNPCStation(
      stationID: stationID
    ).procurementLocation
  }

  func refreshProfileReferenceData(force: Bool = false) async {
    if let profileReferenceRefreshTask {
      await profileReferenceRefreshTask.value
      return
    }
    guard force || !hasLoadedProfileReferenceData else { return }
    isLoadingProfileReferenceData = true
    let task = Task { @MainActor in
      async let indices = loadIndustrySystemIndices()
      async let skills = loadScienceSkillDefinitions()
      async let facilities = loadIndustryFacilityReferences()
      let values = await (indices, skills, facilities)
      industrySystemIndices = values.0
      scienceSkillDefinitions = values.1
      industryFacilityReferences = values.2
      if let reference = values.2.value {
        productionBasis.applyFacilityReferences(reference)
      }
      await refreshConfiguredSystemDetails()
      hasLoadedProfileReferenceData = true
      isLoadingProfileReferenceData = false
    }
    profileReferenceRefreshTask = task
    await task.value
    profileReferenceRefreshTask = nil
  }

  func syncCharacterCapabilities(
    authorization: AuthorizationSnapshot,
    clientID: String
  ) async throws -> CharacterCapabilitySnapshot {
    let auth = authService(clientID: clientID)
    let lease = try await auth.accessTokenLease(
      characterID: authorization.characterID
    )
    return await CharacterSyncService(esi: esi).synchronizeCapabilities(
      authorization: authorization,
      lease: lease
    )
  }

  func syncPublicContractFeeEvidence(
    authorization: AuthorizationSnapshot,
    clientID: String
  ) async throws -> Sourced<PublicContractFeeEvidenceSnapshot> {
    let auth = authService(clientID: clientID)
    let lease = try await auth.accessTokenLease(
      characterID: authorization.characterID
    )
    return await PublicContractFeeSyncService(esi: esi).synchronize(
      authorization: authorization,
      lease: lease
    )
  }

  private func loadIndustrySystemIndices() async
    -> Sourced<[IndustrySystemCostIndexSnapshot]>
  {
    do {
      return try await IndustrySystemIndexService(esi: esi).synchronize()
    } catch {
      return Sourced(
        state: .unavailable,
        value: nil,
        source: SourceIdentity(
          provider: "ESI",
          version: EVEConstants.esiCompatibilityDate
        ),
        diagnostics: ["esi.industry-system-indices.unavailable"]
      )
    }
  }

  private func loadScienceSkillDefinitions() async
    -> Sourced<[ScienceSkillDefinition]>
  {
    do {
      let values = try await catalog.scienceSkills()
      let active = try await catalog.activeSDEVersion()
      return Sourced(
        state: .fresh,
        value: values,
        source: SourceIdentity(
          provider: "CCP SDE",
          version: String(active?.buildNumber ?? 0)
        )
      )
    } catch {
      return Sourced(
        state: .unavailable,
        value: nil,
        source: SourceIdentity(provider: "CCP SDE", version: "unavailable"),
        diagnostics: ["sde.science-skills.unavailable"]
      )
    }
  }

  private func loadIndustryFacilityReferences() async
    -> Sourced<IndustryFacilityReferenceSnapshot>
  {
    do {
      let values = try await catalog.industryFacilityReferences()
      return Sourced(
        state: .fresh,
        value: values,
        source: values.source,
        diagnostics: [
          "sde.industry-facility-reference.thukker-rigs-needs-review"
        ]
      )
    } catch {
      return Sourced(
        state: .unavailable,
        value: nil,
        source: SourceIdentity(provider: "CCP SDE", version: "unavailable"),
        diagnostics: ["sde.industry-facility-reference.unavailable"]
      )
    }
  }

  /// Resolves the region of every stored location that knows its solar
  /// system but not its region (e.g. Player Structures saved before
  /// 24.10.2026) and applies it to `productionBasis`. Returns the applied
  /// regions so the caller can also update the stored configuration; an
  /// unresolvable system keeps its region unknown.
  @discardableResult
  func resolveMissingLocationRegions() async -> [Int64: Int64] {
    let systemIDs = productionBasis.solarSystemIDsWithoutRegion
    guard !systemIDs.isEmpty else { return [:] }
    let resolved = await withTaskGroup(
      of: (Int64, Int64?).self,
      returning: [Int64: Int64].self
    ) { group in
      for systemID in systemIDs {
        group.addTask { [solarSystemSearch] in
          (systemID, try? await solarSystemSearch.details(systemID: systemID).regionID)
        }
      }
      var values: [Int64: Int64] = [:]
      for await (systemID, regionID) in group {
        if let regionID { values[systemID] = regionID }
      }
      return values
    }
    if !resolved.isEmpty {
      productionBasis.applyLocationRegions(resolved)
    }
    resolvedLocationRegions.merge(resolved) { _, new in new }
    return resolved
  }

  private func refreshConfiguredSystemDetails() async {
    let systemIDs = Set(
      productionBasis.configuredActivitySystems.map(\.solarSystemID)
    )
    let acceptedIDs = systemIDs.filter { $0 > 0 }.sorted()
    let details = await withTaskGroup(
      of: SolarSystemDetails?.self,
      returning: [SolarSystemDetails].self
    ) { group in
      for systemID in acceptedIDs {
        group.addTask { [solarSystemSearch] in
          try? await solarSystemSearch.details(systemID: systemID)
        }
      }
      var values: [SolarSystemDetails] = []
      for await details in group {
        if let details {
          values.append(details)
        }
      }
      return values.sorted { $0.id < $1.id }
    }
    for details in details {
      productionBasis.applySystemDetails(details)
    }
  }

  func checkSDE() async {
    await perform("Checking current SDE metadata") {
      let service = try makeSDELifecycle()
      updatePreview = try await service.check()
      sdeLastCheckedAt = .now
    }
  }

  func installSDE(
    schemaReviewConfirmed: Bool
  ) async {
    guard let updatePreview else { return }
    await perform("Installing static data update") {
      let service = try makeSDELifecycle()
      let freshPreview = try await service.check()
      guard freshPreview == updatePreview else {
        throw SDELifecycleError.confirmationDoesNotMatchPreview
      }
      _ = try await service.installConfirmed(
        preview: freshPreview,
        schemaReviewConfirmed: schemaReviewConfirmed
      ) { [weak self] phase in
        Task { @MainActor in
          self?.installationPhase = phase.rawValue
        }
      }
      self.updatePreview = nil
      self.installationPhase = nil
      await refreshActiveBuild()
    }
  }

  func reimportCurrentSDE(
    schemaReviewConfirmed: Bool
  ) async {
    guard let updatePreview else { return }
    await perform("Reimporting current static data catalog") {
      let service = try makeSDELifecycle()
      let freshPreview = try await service.check()
      guard freshPreview == updatePreview else {
        throw SDELifecycleError.confirmationDoesNotMatchPreview
      }
      _ = try await service.reimportCurrentConfirmed(
        preview: freshPreview,
        schemaReviewConfirmed: schemaReviewConfirmed
      ) { [weak self] phase in
        Task { @MainActor in
          self?.installationPhase = phase.rawValue
        }
      }
      self.updatePreview = nil
      self.installationPhase = nil
      await refreshActiveBuild()
    }
  }

  func connectCharacter(
    clientID: String,
    expectedCharacterID: Int64? = nil
  ) async throws
    -> AuthorizationSnapshot
  {
    characterConnectionPhase = .waitingForBrowser
    defer { characterConnectionPhase = .idle }
    let service = authService(clientID: clientID)
    let pending = try await service.beginAuthorization()
    let server = LoopbackCallbackServer()
    guard NSWorkspace.shared.open(pending.authorizationURL) else {
      throw AuthError.invalidCallback
    }
    let callback = try await server.waitForCallback(
      expectedState: pending.state
    )
    characterConnectionPhase = .completingSSO
    let (authorization, lease) = try await service.completeAuthorization(
      callbackURL: callback,
      pending: pending,
      expectedCharacterID: expectedCharacterID
    )
    characterConnectionPhase = .synchronizingESI
    lastCharacterSync = await CharacterSyncService(esi: esi).synchronize(
      authorization: authorization,
      lease: lease
    )
    if let lastCharacterSync {
      await recordIndustryJobHistory(from: lastCharacterSync)
    }
    return authorization
  }

  func syncCharacter(
    authorization: AuthorizationSnapshot,
    clientID: String
  ) async throws {
    let service = authService(clientID: clientID)
    let lease = try await service.accessTokenLease(
      characterID: authorization.characterID
    )
    lastCharacterSync = await CharacterSyncService(esi: esi).synchronize(
      authorization: authorization,
      lease: lease
    )
    if let lastCharacterSync {
      await recordTradeWallet(from: lastCharacterSync)
      await recordIndustryJobHistory(from: lastCharacterSync)
    }
    await recordSoldContractItems(
      characterID: authorization.characterID, lease: lease)
    await syncLoyaltyPoints(authorization: authorization, lease: lease)
  }

  // MARK: Loyalty Points

  func loadCharacterLoyaltyPoints() async {
    do {
      characterLoyaltyPoints = try await characterLoyaltyPointsStore.load()
      loyaltyPointsError = nil
    } catch {
      loyaltyPointsError =
        "The saved Loyalty Points could not be read. They remain unknown, not zero."
    }
  }

  /// Character LP feed the Loyalty Store route of the opportunity lists. A
  /// failure keeps the previous balance; a missing scope is reported.
  private func syncLoyaltyPoints(
    authorization: AuthorizationSnapshot,
    lease: AccessTokenLease
  ) async {
    do {
      let points = try await LoyaltyPointsSyncService(esi: esi).synchronize(
        characterID: authorization.characterID,
        lease: lease
      )
      var snapshot = characterLoyaltyPoints ?? CharacterLoyaltyPointsSnapshot()
      snapshot.characters[authorization.characterID] =
        CharacterLoyaltyPointsSnapshot.CharacterEntry(
          characterID: authorization.characterID,
          characterName: authorization.characterName,
          capturedAt: .now,
          points: points
        )
      try await characterLoyaltyPointsStore.save(snapshot)
      characterLoyaltyPoints = snapshot
      loyaltyPointsMissingScopeCharacters.remove(authorization.characterName)
      loyaltyPointsError = nil
    } catch ESIError.missingScope {
      loyaltyPointsMissingScopeCharacters.insert(authorization.characterName)
    } catch is CancellationError {
      return
    } catch {
      loyaltyPointsError =
        "Loyalty Points could not be updated. The previous values were kept."
    }
  }

  func rememberMarketAuthorizations(
    _ authorizations: [AuthorizationSnapshot],
    clientID: String,
    capabilities: [CharacterCapabilitySnapshot]? = nil
  ) {
    marketAuthorizations = authorizations
    marketAuthorizationClientID = clientID
    if let capabilities { rememberedCapabilities = capabilities }
  }

  // MARK: Public-contract references for opportunities (HUB_CHANCEN_PLAN P8)

  /// Reads the local contract index only; it never starts ESI work. The
  /// universe-wide rule and the 500-offer bound match the Planner Contract
  /// Sale. Identical type sets are reused for five minutes.
  /// `blueprintTypeIDs` keep their full BPC offers (acquisition routes);
  /// `allocationBlueprintTypeIDs` keep only the median price per run;
  /// `availabilityBlueprintTypeIDs` only record whether any attributable BPC
  /// or BPO contract exists.
  func loadOpportunityContractReferences(
    typeIDs: Set<Int64>,
    blueprintTypeIDs: Set<Int64> = [],
    availabilityBlueprintTypeIDs: Set<Int64> = []
  ) async {
    guard !typeIDs.isEmpty else { return }
    let originalTypeIDs = blueprintTypeIDs.union(availabilityBlueprintTypeIDs)
    if opportunityBlueprintOriginalTypeIDs != originalTypeIDs {
      opportunityBlueprintOriginalTypeIDs = originalTypeIDs
    }
    let requestedTypeIDs = typeIDs.union(blueprintTypeIDs)
      .union(availabilityBlueprintTypeIDs)
    if let key = opportunityContractReferenceKey, key.types == requestedTypeIDs,
      key.regions == publicContractRegionScope,
      Date().timeIntervalSince(key.loadedAt) < 5 * 60
    {
      return
    }
    guard publicContractStoreState == .ready, let publicContractIndexer else {
      opportunityContractReferences = nil
      if !opportunityBlueprintOffers.isEmpty
        || !opportunityBlueprintOriginalContracts.isEmpty
      {
        opportunityBlueprintOffers = [:]
        opportunityBlueprintOriginalContracts = [:]
        opportunityBlueprintOfferRevision = UUID()
      }
      if opportunityBlueprintContractTypeIDs != nil {
        opportunityBlueprintContractTypeIDs = nil
      }
      opportunityContractReferenceError =
        "The local Public Contracts index is not ready. Contract prices remain unavailable."
      return
    }
    let referenceWatch = PerformanceStopwatch("hub.contract-references")
    defer { referenceWatch.finish("types=\(requestedTypeIDs.count)") }
    do {
      let limitPerType = 500
      let snapshot = try await publicContractIndexer.includedOfferSnapshot(
        typeIDs: requestedTypeIDs,
        limitPerType: limitPerType
      )
      try Task.checkCancellation()
      let regionScope = publicContractRegionScope.flatMap {
        $0.isEmpty ? nil : $0
      }
      var blueprintOffers: [Int64: [PublicContractSearchResult]] = [:]
      var originalContracts: [Int64: ManufacturingOpportunityBlueprintOriginalPrice] = [:]
      var contractTypeIDs = Set<Int64>()
      for typeID in originalTypeIDs {
        // BPC and BPO offers count for the availability. The cheapest BPO
        // or reaction formula contract is a route of every row; BPC offers
        // are kept for the manufacturing Blueprints.
        let attributable = (snapshot.offers[typeID] ?? []).filter { offer in
          offer.isAttributableBlueprintOffer
            && (regionScope?.contains(offer.regionID) ?? true)
        }
        guard !attributable.isEmpty else { continue }
        contractTypeIDs.insert(typeID)
        originalContracts[typeID] =
          ManufacturingOpportunityBlueprintOriginalPrice.lowestContract(
            offers: attributable
          )
        guard blueprintTypeIDs.contains(typeID) else { continue }
        let offers = attributable.filter { $0.isBlueprintCopy == true }
        if !offers.isEmpty { blueprintOffers[typeID] = offers }
      }
      opportunityBlueprintOffers = blueprintOffers
      opportunityBlueprintOriginalContracts = originalContracts
      opportunityBlueprintContractTypeIDs = contractTypeIDs
      opportunityBlueprintOfferRevision = UUID()
      opportunityContractReferences =
        PublicContractReferenceSnapshot.projectUniverseWide(
          offers: snapshot.offers.filter { typeIDs.contains($0.key) },
          progress: snapshot.progress,
          limitPerType: limitPerType,
          allowedRegionIDs: publicContractRegionScope
        )
      opportunityContractReferenceKey = (
        requestedTypeIDs, publicContractRegionScope, Date()
      )
      opportunityContractReferenceError = nil
    } catch is CancellationError {
      return
    } catch {
      opportunityContractReferenceError =
        "The local Public Contracts index could not be read. Contract prices remain unavailable."
    }
  }

  /// Stores a new ownership index of the opportunity Blueprints; `key`
  /// identifies its inputs so an unchanged index is not published again.
  func storeOpportunityBlueprintOwnership(
    _ ownership: ManufacturingOpportunityBlueprintOwnershipIndex?,
    key: String
  ) {
    opportunityBlueprintOwnershipKey = key
    guard ownership != opportunityBlueprintOwnership else { return }
    opportunityBlueprintOwnership = ownership
    opportunityBlueprintOwnershipRevision = UUID()
  }

  func updatePlannerPurchaseLocationIDs(_ ids: Set<UUID>?) {
    plannerPurchaseLocationIDs = ids
  }

  /// Markets of the Planner's purchase locations for a Hub opportunity scan,
  /// with the routes the Planner uses (owner decision 29.11.2026). `nil`
  /// when the Main Hub alone is selected. Loaded Home and Coalition markets
  /// are handed to their own scans; a market that cannot be loaded is left
  /// out with a warning, as in the Planner.
  private func opportunityPurchaseMarkets(
    mainHub: TradingLocationConfiguration,
    mainMarket: MarketOrderSnapshot,
    typeIDs: Set<Int64>
  ) async throws -> OpportunityPurchaseMarketLoad? {
    let selection =
      plannerPurchaseLocationIDs
      ?? Set([productionBasis.mainTradingLocationID].compactMap { $0 })
    let home = productionBasis.homeTradingLocation
    let coalition = productionBasis.coalitionTradingLocation
    let comparisons = plannerComparisonMarkets(selection)
    let needsHome = home.map {
      selection.contains($0.id) && !$0.location.representsSameLocation(as: mainHub.location)
    } ?? false
    let needsCoalition = coalition.map { coalition in
      selection.contains(coalition.id)
        && !coalition.location.representsSameLocation(as: mainHub.location)
        && !(home.map { coalition.location.representsSameLocation(as: $0.location) } ?? false)
    } ?? false
    guard needsHome || needsCoalition || !comparisons.isEmpty else { return nil }
    var load = OpportunityPurchaseMarketLoad()
    let homeIsMain = home.map { $0.location.representsSameLocation(as: mainHub.location) } ?? true
    if selection.contains(mainHub.id) {
      load.markets.append(
        PlannerPurchaseMarket(
          location: mainHub.location,
          snapshot: mainMarket,
          route: homeIsMain ? nil : .hub(.mainToHome)
        )
      )
    }
    func unavailable(_ name: String) {
      load.warnings.append(
        DomainWarning(
          code: "planner.purchase-market-unavailable",
          format: "%@ could not be loaded and is not used for purchases.",
          arguments: [name],
          severity: .warning
        )
      )
    }
    for (role, hub, needed, route) in [
      (OpportunityHubRole.home, home, needsHome, PlannerPurchaseRoute?.none),
      (.coalition, coalition, needsCoalition, .hub(.coalitionToHome)),
    ] {
      guard needed, let hub else { continue }
      let target = opportunityScanTarget(for: role)
      guard target.requiresScan else {
        unavailable(hub.location.name)
        continue
      }
      do {
        let snapshot = try await secondaryHubMarketSnapshot(
          role: role,
          target: target,
          preferredTraderID: hub.marketTaxes.traderCharacterID
        )
        load.loaded[role] = snapshot
        load.markets.append(
          PlannerPurchaseMarket(location: hub.location, snapshot: snapshot, route: route)
        )
      } catch is CancellationError {
        throw CancellationError()
      } catch {
        unavailable(hub.location.name)
      }
      try Task.checkCancellation()
    }
    for market in comparisons {
      let snapshot: MarketOrderSnapshot?
      if market.location.kind == .npcTradeHub,
        let regionID = market.location.regionID,
        let locationID = market.location.locationID
      {
        snapshot = try? await TradeHubMarketService(esi: esi).locationOrderSnapshot(
          regionID: regionID,
          locationID: locationID
        )
      } else {
        switch await plannerSecondaryMarketLoad(
          typeIDs: typeIDs,
          mainHub: mainHub,
          targetHub: market,
          authorizations: marketAuthorizations,
          clientID: marketAuthorizationClientID
        ) {
        case .loaded(let loaded): snapshot = loaded
        case .cancelled: throw CancellationError()
        case .notConfigured, .reuseMain, .unavailable: snapshot = nil
        }
      }
      try Task.checkCancellation()
      guard let snapshot else {
        unavailable(market.location.name)
        continue
      }
      load.markets.append(
        PlannerPurchaseMarket(
          location: market.location,
          snapshot: snapshot,
          route: .market(id: market.id)
        )
      )
    }
    return load
  }

  /// Confirmed non-refundable public-contract fee rate of a hub role.
  func publicContractFeeRate(for role: OpportunityHubRole) -> Double? {
    switch role {
    case .main: productionBasis.mainTradingLocation?.publicContractFeeRate
    case .home: productionBasis.homeTradingLocation?.publicContractFeeRate
    case .coalition:
      productionBasis.coalitionTradingLocation?.publicContractFeeRate
    }
  }

  // MARK: Secondary hub opportunities (HUB_CHANCEN_PLAN P4/P6)

  var homeHubOpportunityAnalysis: ManufacturingOpportunitySnapshot? {
    secondaryHubOpportunities[.home]?.analysis
  }
  var homeHubOpportunityDemand: ManufacturingOpportunityDemandSnapshot? {
    secondaryHubOpportunities[.home]?.demand
  }
  var homeHubMarketState: Sourced<MarketOrderSummarySnapshot>? {
    secondaryHubOpportunities[.home]?.marketState
  }
  var homeHubOpportunityError: String? {
    secondaryHubOpportunities[.home]?.error
  }
  var isAnalyzingHomeHubOpportunities: Bool {
    secondaryHubOpportunities[.home]?.isAnalyzing ?? false
  }
  var homeHubOpportunityProgress: ManufacturingOpportunityScanProgress {
    secondaryHubOpportunities[.home]?.progress
      ?? ManufacturingOpportunityScanProgress()
  }
  var homeHubOpportunityScanTarget: HubOpportunityScanTarget {
    opportunityScanTarget(for: .home)
  }

  func opportunityState(
    for role: OpportunityHubRole
  ) -> SecondaryHubOpportunityState {
    secondaryHubOpportunities[role] ?? SecondaryHubOpportunityState()
  }

  func opportunityScanTarget(
    for role: OpportunityHubRole
  ) -> HubOpportunityScanTarget {
    let main = productionBasis.mainTradingLocation?.location
    let home = productionBasis.homeTradingLocation?.location
    switch role {
    case .main:
      return main == nil ? .notConfigured : .sharesMainHub
    case .home:
      return .resolve(mainHub: main, homeHub: home)
    case .coalition:
      return .resolve(
        mainHub: main,
        homeHub: home,
        coalitionHub: productionBasis.coalitionTradingLocation?.location
      )
    }
  }

  private func secondaryTradingLocation(
    for role: OpportunityHubRole
  ) -> TradingLocationConfiguration? {
    switch role {
    case .main: nil
    case .home: productionBasis.homeTradingLocation
    case .coalition: productionBasis.coalitionTradingLocation
    }
  }

  private func updateSecondaryHub(
    _ role: OpportunityHubRole,
    _ change: (inout SecondaryHubOpportunityState) -> Void
  ) {
    var state = secondaryHubOpportunities[role] ?? SecondaryHubOpportunityState()
    change(&state)
    secondaryHubOpportunities[role] = state
  }

  func loadHomeHubOpportunityData() async {
    await loadSecondaryHubOpportunityData(role: .home)
  }

  func loadSecondaryHubOpportunityData(role: OpportunityHubRole) async {
    guard let demandStore = secondaryHubDemandStores[role],
      let snapshotStore = secondaryHubSnapshotStores[role]
    else { return }
    do {
      let demand = try await demandStore.currentDemand()
      updateSecondaryHub(role) { $0.demand = demand }
    } catch {
      updateSecondaryHub(role) {
        $0.error = Self.secondaryHubMessage(.demandUnreadable, role: role)
      }
    }
    guard opportunityState(for: role).analysis == nil else { return }
    do {
      let stored = try await snapshotStore.load()
      await snapshotStore.releaseCachedSnapshot()
      guard opportunityState(for: role).analysis == nil else { return }
      updateSecondaryHub(role) { $0.analysis = stored }
    } catch {
      updateSecondaryHub(role) {
        $0.error = Self.secondaryHubMessage(.snapshotUnreadable, role: role)
      }
    }
  }

  private enum SecondaryHubMessage {
    case demandUnreadable
    case snapshotUnreadable
    case locationUnresolved
    case demandNotStored
    case snapshotNotSaved
    case scanFailed
  }

  /// Fixed per-role texts so each one has its own localization entry.
  private static func secondaryHubMessage(
    _ message: SecondaryHubMessage,
    role: OpportunityHubRole
  ) -> String {
    let coalition = role == .coalition
    switch message {
    case .demandUnreadable:
      return coalition
        ? "The stored Coalition Hub demand observations could not be read. Existing data was not replaced."
        : "The stored Home Hub demand observations could not be read. Existing data was not replaced."
    case .snapshotUnreadable:
      return coalition
        ? "The last saved Coalition Hub item list could not be read. Existing data was not replaced."
        : "The last saved Home Hub item list could not be read. Existing data was not replaced."
    case .locationUnresolved:
      return coalition
        ? "The Coalition Hub has no exact station, structure or solar-system identifier. Select it again in Market Settings."
        : "The Home Hub has no exact station, structure or solar-system identifier. Select it again in Market Settings."
    case .demandNotStored:
      return coalition
        ? "The Coalition Hub scan completed, but its demand observation could not be stored. Existing observations were not replaced."
        : "The Home Hub scan completed, but its demand observation could not be stored. Existing observations were not replaced."
    case .snapshotNotSaved:
      return coalition
        ? "The current Coalition Hub item list is visible, but it could not be saved for the next app start. Existing saved data was not replaced."
        : "The current Home Hub item list is visible, but it could not be saved for the next app start. Existing saved data was not replaced."
    case .scanFailed:
      return coalition
        ? "The Coalition Hub opportunity scan could not be completed. The Main Hub and Home Hub results are unaffected."
        : "The Home Hub opportunity scan could not be completed. The Main Hub results are unaffected."
    }
  }

  /// Runs inside the Main-Hub scan and therefore follows its 6-hour reuse,
  /// startup release, request priority and Planner-first cancellation. A
  /// failure of this hub never replaces or invalidates another hub's result.
  private func analyzeSecondaryHubOpportunities(
    role: OpportunityHubRole,
    context: SecondaryHubOpportunityScanContext
  ) async throws {
    let target = opportunityScanTarget(for: role)
    guard target.requiresScan else {
      updateSecondaryHub(role) {
        $0.error =
          target == .unresolved
          ? Self.secondaryHubMessage(.locationUnresolved, role: role) : nil
      }
      return
    }
    guard let hub = secondaryTradingLocation(for: role),
      let demandStore = secondaryHubDemandStores[role],
      let snapshotStore = secondaryHubSnapshotStores[role]
    else { return }
    updateSecondaryHub(role) {
      $0.isAnalyzing = true
      $0.error = nil
      $0.progress = ManufacturingOpportunityScanProgress()
    }
    secondaryHubProgressThrottles[role] = ProgressPublicationThrottle(
      minimumInterval: 2
    )
    defer { updateSecondaryHub(role) { $0.isAnalyzing = false } }
    do {
      let productTypeIDs = Set(context.definitions.map(\.productTypeID))
      // A market already loaded as purchase location is not loaded again.
      let saleMarket: MarketOrderSnapshot
      if let preloaded = context.preloadedMarkets[role] {
        saleMarket = preloaded
      } else {
        saleMarket = try await secondaryHubMarketSnapshot(
          role: role,
          target: target,
          preferredTraderID: hub.marketTaxes.traderCharacterID
        )
      }
      try Task.checkCancellation()
      let previousMarket = opportunityState(for: role).marketState
      updateSecondaryHub(role) {
        $0.marketState = Sourced(
          state: saleMarket.state,
          value: MarketOrderSummarySnapshot(snapshot: saleMarket),
          source: saleMarket.source
        ).retainingLastKnownValue(from: previousMarket)
      }
      let demand: ManufacturingOpportunityDemandSnapshot?
      do {
        demand = try await demandStore.observe(saleMarket)
        updateSecondaryHub(role) { $0.demand = demand }
      } catch is CancellationError {
        throw CancellationError()
      } catch {
        demand = nil
        updateSecondaryHub(role) {
          $0.error = Self.secondaryHubMessage(.demandNotStored, role: role)
        }
      }
      await recordMarketStock(saleMarket, role: role, trigger: context.stockTrigger)
      let coalitionTransport =
        role == .coalition
        ? await coalitionTransportBasis(mainMarket: context.mainMarket)
        : nil
      try Task.checkCancellation()
      let salesTaxRate = hub.marketTaxes.effectiveSalesTaxRate
      let brokerFeeRate = hub.marketTaxes.effectiveBrokerFeeRate
      let saleHub = hub.location
      let analysisMarket = Self.opportunityAnalysisMarket(
        saleMarket,
        target: target,
        productTypeIDs: productTypeIDs
      )
      let analysisTask = Task.detached(
        priority: context.isAutomatic ? .utility : .userInitiated
      ) {
        try ManufacturingOpportunityAnalyzer.analyze(
          definitions: context.definitions,
          typeNames: context.typeNames,
          classifications: context.classifications,
          packagedVolumes: context.packagedVolumes,
          settings: context.settings,
          mainHub: context.mainHub,
          productionWarehouseScope: context.productionWarehouseScope,
          logisticsConfiguration: context.logisticsConfiguration,
          market: context.mainMarket,
          demand: demand,
          adjustedPrices: context.adjustedPrices,
          facilities: context.facilities,
          reactionFacility: context.reactionFacility,
          salesTaxRate: salesTaxRate,
          brokerFeeRate: brokerFeeRate,
          hubRole: role,
          saleHub: saleHub,
          saleMarket: analysisMarket,
          coalitionTransport: coalitionTransport,
          intermediateMaterialEfficiency: context.intermediateMaterialEfficiency,
          productionBlacklist: context.productionBlacklist,
          purchaseMarkets: context.purchaseMarkets,
          purchaseWarnings: context.purchaseWarnings
        )
      }
      let analysis = try await withTaskCancellationHandler {
        try await analysisTask.value
      } onCancel: {
        analysisTask.cancel()
      }
      updateSecondaryHub(role) { $0.analysis = analysis }
      do {
        try await snapshotStore.save(analysis)
        await snapshotStore.releaseCachedSnapshot()
      } catch {
        updateSecondaryHub(role) {
          $0.error = Self.secondaryHubMessage(.snapshotNotSaved, role: role)
        }
      }
    } catch is CancellationError {
      throw CancellationError()
    } catch ESIError.cancelled {
      throw CancellationError()
    } catch {
      let failure = Self.materialPurchaseMarketFailure(error)
      let previousMarket = opportunityState(for: role).marketState
      updateSecondaryHub(role) {
        $0.marketState = Sourced<MarketOrderSummarySnapshot>(
          state: failure.state,
          value: nil,
          source: SourceIdentity(
            provider: "ESI",
            version: "\(role.storageFilePrefix)-market"
          ),
          diagnostics: [failure.diagnostic]
        ).retainingLastKnownValue(from: previousMarket)
        $0.error = Self.secondaryHubMessage(.scanFailed, role: role)
      }
    }
  }

  /// Home → Coalition transport basis with the rule of the logistics
  /// settings (owner decision 29.11.2026): the cheapest matching service
  /// route or the own Jump Freighter along its resolved DOTLAN route.
  /// Missing hubs, routes, pilot or prices keep the transport unavailable.
  private func coalitionTransportBasis(
    mainMarket: MarketOrderSnapshot
  ) async -> OpportunityCoalitionTransportBasis {
    guard let home = productionBasis.homeTradingLocation?.location,
      let coalition = productionBasis.coalitionTradingLocation?.location
    else {
      return .unavailable(
        homeHub: nil,
        code: "coalition-transport.home-hub-missing",
        message:
          "A Coalition Hub scan needs a configured Home Hub as the starting point of the onward transport. Coalition Hub profit remains unavailable."
      )
    }
    guard productionBasis.logistics.isEnabled else {
      return .unavailable(
        homeHub: home,
        code: "coalition-transport.logistics-disabled",
        message:
          "Transport costs are switched off in the logistics settings, so the Home Hub to Coalition Hub transport and Coalition Hub profit remain unavailable."
      )
    }
    let resolved = productionBasis.resolvedLogistics(
      selfJumps: await resolveLogisticsSelfJumps(
        basis: productionBasis,
        capabilities: rememberedCapabilities,
        isotopePrices: JumpFuelPriceBasis.prices(market: mainMarket)
      )
    )
    switch resolved.legPricing(for: .homeToCoalition) {
    case .contract(let pricing):
      return .contract(homeHub: home, coalitionHub: coalition, pricing: pricing)
    case .selfJump(let tariff):
      return .jumpFreighter(
        homeHub: home,
        configuration: productionBasis.logistics.jumpFreighter,
        route: tariff.route,
        isotopeMarket: mainMarket.restricted(to: JumpFuelIsotope.marketTypeIDs)
      )
    case .unavailable(let warning):
      return .unavailable(homeHub: home, code: warning.code, message: warning.message)
    }
  }

  /// A player-structure book is loaded completely so the shared demand
  /// ledger and the Trade area cover every listed item (HANDEL_PLAN P3, U3).
  /// The opportunity analysis keeps its former product scope.
  nonisolated static func opportunityAnalysisMarket(
    _ market: MarketOrderSnapshot,
    target: HubOpportunityScanTarget,
    productTypeIDs: Set<Int64>
  ) -> MarketOrderSnapshot {
    guard case .playerStructure = target else { return market }
    return market.restricted(to: productTypeIDs)
  }

  private func secondaryHubMarketSnapshot(
    role: OpportunityHubRole,
    target: HubOpportunityScanTarget,
    preferredTraderID: Int64?
  ) async throws -> MarketOrderSnapshot {
    let service = TradeHubMarketService(esi: esi)
    switch target {
    case .npcStation(let regionID, let locationID):
      let snapshot = try await service.locationOrderSnapshot(
        regionID: regionID,
        locationID: locationID
      ) { [weak self] completed, total in
        await MainActor.run {
          self?.publishSecondaryHubProgress(
            role: role,
            ManufacturingOpportunityScanProgress(
              completedPages: completed,
              totalPages: total
            )
          )
        }
      }
      await esi.removeCachedPublicResponses(
        pathPrefix: "/markets/\(regionID)/orders/",
        sparingQueryItemNamed: "type_id"
      )
      return snapshot
    case .playerStructure(let structureID, let systemID, let knownRegionID):
      let authorization = await marketStructureAuthorization(
        authorizations: marketAuthorizations,
        clientID: marketAuthorizationClientID
      )
      let leasesByCharacterID: [Int64: AccessTokenLease]
      switch authorization {
      case .authorizationRequired:
        throw ESIError.authorizationRequired
      case .missingScope:
        throw ESIError.missingScope(TradeHubMarketService.structureMarketScope)
      case .unavailable:
        throw ESIError.http(401)
      case .available(let leases):
        leasesByCharacterID = leases
      }
      let regionID: Int64
      if let knownRegionID {
        regionID = knownRegionID
      } else {
        regionID = try await solarSystemSearch.details(systemID: systemID)
          .regionID
      }
      let orderedLeases = leasesByCharacterID.values.sorted {
        if $0.characterID == preferredTraderID { return true }
        if $1.characterID == preferredTraderID { return false }
        return $0.characterID < $1.characterID
      }
      var lastError: Error = ESIError.authorizationRequired
      for lease in orderedLeases {
        do {
          return try await service.structureOrderSnapshot(
            typeIDs: nil,
            regionID: regionID,
            systemID: systemID,
            structureID: structureID,
            lease: lease
          )
        } catch is CancellationError {
          throw CancellationError()
        } catch ESIError.cancelled {
          throw CancellationError()
        } catch {
          lastError = error
        }
      }
      throw lastError
    case .notConfigured, .sharesMainHub, .sharesHomeHub, .unresolved:
      throw ESIError.notFound
    }
  }

  private func publishSecondaryHubProgress(
    role: OpportunityHubRole,
    _ progress: ManufacturingOpportunityScanProgress
  ) {
    guard progress != opportunityState(for: role).progress else { return }
    let reachedBoundary =
      progress.totalPages > 0
      && progress.completedPages >= progress.totalPages
    var throttle =
      secondaryHubProgressThrottles[role]
      ?? ProgressPublicationThrottle(minimumInterval: 2)
    let publish = throttle.shouldPublish(at: .now, force: reachedBoundary)
    secondaryHubProgressThrottles[role] = throttle
    guard publish else { return }
    updateSecondaryHub(role) { $0.progress = progress }
  }

  /// Releases the automatic Main-Hub and Public-Contracts scans after the
  /// startup character load. Their 6-hour reuse windows still apply.
  func releaseStartupAutomaticScans() async {
    guard startsBackgroundServices, !areStartupAutomaticScansReleased else {
      return
    }
    areStartupAutomaticScansReleased = true
    prepareMainHubMarketAutomation()
    startMarketStockWakeObservation()
    await loadMarketStockStatus()
    if publicContractAutomaticUpdatesEnabled {
      await scheduleAutomaticPublicContractSynchronization()
    }
  }

  func reserveDashboardStartupRefresh() -> Bool {
    guard !hasReservedDashboardStartupRefresh else { return false }
    hasReservedDashboardStartupRefresh = true
    return true
  }

  func disconnectCharacter(
    characterID: Int64,
    clientID: String
  ) async throws {
    let service = authService(clientID: clientID)
    try await service.revokeLocalAuthorization(characterID: characterID)
    await esi.removeCachedResponses(forCharacterID: characterID)
    if lastCharacterSync?.authorization.characterID == characterID {
      lastCharacterSync = nil
      selectedAssetLocationID = nil
    }
  }

  func syncWallet(
    authorization: AuthorizationSnapshot,
    clientID: String
  ) async throws -> Sourced<Double> {
    let service = authService(clientID: clientID)
    let lease = try await service.accessTokenLease(
      characterID: authorization.characterID
    )
    return await CharacterWalletService(esi: esi).synchronizeBalance(
      authorization: authorization,
      lease: lease
    )
  }

  private func authService(clientID: String) -> EVESSOService {
    let normalizedClientID = clientID.trimmingCharacters(
      in: .whitespacesAndNewlines
    )
    if let existing = authServices[normalizedClientID] {
      return existing
    }
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: normalizedClientID)
    )
    authServices[normalizedClientID] = service
    return service
  }

  func refreshActiveBuild() async {
    let active = try? await catalog.activeSDEVersion()
    activeSDEBuild = active?.buildNumber
    activeSDEContentSHA256 = active?.contentSHA256
    await refreshPlannerBuildTargetIndex()
  }

  /// Reloads the build link index from the active SDE. The catalog caches it
  /// per immutable catalog file, so repeated calls are cheap.
  func refreshPlannerBuildTargetIndex() async {
    do {
      let targets = try await catalog.plannerBuildTargets()
      if targets != plannerBuildTargetIndex {
        plannerBuildTargetIndex = targets
      }
    } catch is CancellationError {
      return
    } catch {
      plannerBuildTargetIndex = nil
    }
  }

  func refreshEVEOnlineServiceStatus(force: Bool = false) async {
    let now = Date()
    if !force,
      let lastEVEOnlineStatusCheckAt,
      now.timeIntervalSince(lastEVEOnlineStatusCheckAt) < 60
    {
      return
    }
    lastEVEOnlineStatusCheckAt = now
    do {
      eveOnlineServiceStatus = try await eveOnlineStatusClient.fetch()
      eveOnlineStatusCheckFailed = false
    } catch is CancellationError {
      return
    } catch {
      eveOnlineStatusCheckFailed = true
    }
  }

  private func resetManufacturingOpportunityProgress() {
    manufacturingOpportunityProgressThrottle.reset()
    publishManufacturingOpportunityProgress(
      ManufacturingOpportunityScanProgress(),
      force: true
    )
  }

  private func publishManufacturingOpportunityProgress(
    _ progress: ManufacturingOpportunityScanProgress,
    force: Bool = false,
    now: Date = .now
  ) {
    guard progress != manufacturingOpportunityProgress else { return }
    let reachedBoundary =
      progress.totalPages > 0
      && progress.completedPages >= progress.totalPages
    guard
      manufacturingOpportunityProgressThrottle.shouldPublish(
        at: now,
        force: force || reachedBoundary
      )
    else { return }
    manufacturingOpportunityProgress = progress
  }

  private func publishPublicContractProgress(
    _ progress: PublicContractSyncProgress,
    force: Bool = false,
    now: Date = .now
  ) {
    guard progress != publicContractProgress else { return }
    let phaseChanged = progress.phase != publicContractProgress.phase
    let reachedBoundary =
      switch progress.phase {
      case .completed, .partial, .cancelled, .throttled, .failed:
        true
      case .idle, .loadingRegions, .loadingContracts, .loadingItems:
        false
      }
    guard
      publicContractProgressThrottle.shouldPublish(
        at: now,
        force: force || phaseChanged || reachedBoundary
      )
    else { return }
    publicContractProgress = progress
  }

  private func makeSDELifecycle() throws
    -> SDELifecycleService
  {
    try SDELifecycleService(
      rootURL: dataRoot.appendingPathComponent("sde", isDirectory: true),
      ownerContact: ccpUserAgentOwnerContact
    )
  }

  private func perform(
    _ status: String,
    operation: () async throws -> Void
  ) async {
    operationGeneration &+= 1
    let generation = operationGeneration
    activeOperationCount += 1
    isWorking = true
    errorMessage = nil
    statusMessage = status
    defer {
      activeOperationCount = max(0, activeOperationCount - 1)
      isWorking = activeOperationCount > 0
      if generation == operationGeneration,
        errorMessage == nil,
        statusMessage == status
      {
        statusMessage = "Ready"
      }
    }
    do {
      try await operation()
    } catch is CancellationError {
      if generation == operationGeneration {
        statusMessage = "Cancelled"
      }
    } catch ESIError.cancelled {
      if generation == operationGeneration {
        statusMessage = "Cancelled"
      }
    } catch {
      if generation == operationGeneration {
        errorMessage = operationErrorMessage(error)
        statusMessage = "Failed"
      }
    }
  }

  private func operationErrorMessage(_ error: Error) -> String {
    if error as? StaticCatalogError == .invalidPointer {
      return AppLocalization.text(
        "The active SDE catalog reference is invalid or incompatible. Existing catalog files were preserved. Restart the app and try the safe SDE reimport again."
      )
    }
    if let error = error as? IndustryPlannerError { return error.localizedUI }
    return String(describing: error)
  }
}

private struct MaterialPurchaseMarketRefreshResult: Sendable {
  let hubID: UUID
  let result: Sourced<MarketOrderSnapshot>
}

private enum PlannerSecondaryMarketLoad: Sendable {
  case notConfigured
  case reuseMain
  case loaded(MarketOrderSnapshot)
  case unavailable
  case cancelled
}

/// Included public-contract offers of Blueprint types and the index progress.
private struct PlannerContractOffers: Sendable {
  let offers: [Int64: [PublicContractSearchResult]]
  let progress: PublicContractSyncProgress

  init(
    offers: [Int64: [PublicContractSearchResult]],
    progress: PublicContractSyncProgress
  ) {
    self.offers = offers
    self.progress = progress
  }

  init(
    _ snapshot: (
      offers: [Int64: [PublicContractSearchResult]],
      progress: PublicContractSyncProgress
    )
  ) {
    self.init(offers: snapshot.offers, progress: snapshot.progress)
  }
}

private enum PlannerContractReferenceLoad: Sendable {
  case notConfigured
  case loaded(PublicContractReferenceSnapshot)
  case unavailable
  case cancelled
}

private enum MarketStructureAuthorization: Sendable {
  case available([Int64: AccessTokenLease])
  case missingScope
  case authorizationRequired
  case unavailable
}

private enum ManufacturingOpportunityDemandStoreError: Error {
  case unsupportedVersion
  case unreadable
}

private actor ManufacturingOpportunityDemandStore {
  private let fileURL: URL
  private let summaryFileURL: URL
  private var loadedLedger: ManufacturingOpportunityDemandLedger?

  init(fileURL: URL) {
    self.fileURL = fileURL
    summaryFileURL =
      fileURL
      .deletingPathExtension()
      .appendingPathExtension("summary.json")
  }

  func currentDemand() throws -> ManufacturingOpportunityDemandSnapshot? {
    if FileManager.default.fileExists(atPath: summaryFileURL.path),
      let data = try? Data(contentsOf: summaryFileURL),
      let summary = try? JSONDecoder().decode(
        ManufacturingOpportunityDemandSnapshot.self,
        from: data
      )
    {
      return summary
    }
    let current = try ledger().demand
    if let current { try? persistSummary(current) }
    loadedLedger = nil
    return current
  }

  func observe(
    _ market: MarketOrderSnapshot
  ) throws -> ManufacturingOpportunityDemandSnapshot {
    var updated = try ledger()
    let demand = try updated.observe(market) {
      try Task.checkCancellation()
    }
    let encoded: Data
    do {
      encoded = try JSONEncoder().encode(updated)
      try FileManager.default.createDirectory(
        at: fileURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      if FileManager.default.fileExists(atPath: summaryFileURL.path) {
        try FileManager.default.removeItem(at: summaryFileURL)
      }
      try encoded.write(to: fileURL, options: .atomic)
      // This derived summary keeps normal app starts from decoding the complete
      // order baseline. The ledger remains authoritative if this cache write
      // fails or is interrupted.
      try? persistSummary(demand)
    } catch is CancellationError {
      throw CancellationError()
    } catch {
      throw ManufacturingOpportunityDemandStoreError.unreadable
    }
    loadedLedger = nil
    return demand
  }

  private func ledger() throws -> ManufacturingOpportunityDemandLedger {
    if let loadedLedger { return loadedLedger }
    guard FileManager.default.fileExists(atPath: fileURL.path) else {
      let empty = ManufacturingOpportunityDemandLedger()
      loadedLedger = empty
      return empty
    }
    do {
      let data = try Data(contentsOf: fileURL)
      let decoded = try JSONDecoder().decode(
        ManufacturingOpportunityDemandLedger.self,
        from: data
      )
      guard
        decoded.version == ManufacturingOpportunityDemandLedger.schemaVersion
      else {
        throw ManufacturingOpportunityDemandStoreError.unsupportedVersion
      }
      loadedLedger = decoded
      return decoded
    } catch let error as ManufacturingOpportunityDemandStoreError {
      throw error
    } catch {
      throw ManufacturingOpportunityDemandStoreError.unreadable
    }
  }

  private func persistSummary(
    _ demand: ManufacturingOpportunityDemandSnapshot
  ) throws {
    let data = try JSONEncoder().encode(demand)
    try FileManager.default.createDirectory(
      at: summaryFileURL.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    try data.write(to: summaryFileURL, options: .atomic)
  }
}

// MARK: Doctrine stock (DOKTRIN_BEDARF_PLAN)

/// SDE category name and packaged volume of doctrine types; a type the
/// catalog does not know stays absent.
struct DoctrineItemCatalogMetadata: Equatable, Sendable {
  var categoryNames: [Int64: String] = [:]
  var packagedVolumes: [Int64: Double] = [:]
}

extension RuntimeState {
  /// `nil` when the active SDE catalog cannot be read.
  func doctrineItemCatalogMetadata(
    typeIDs: Set<Int64>
  ) async -> DoctrineItemCatalogMetadata? {
    guard !typeIDs.isEmpty else { return DoctrineItemCatalogMetadata() }
    do {
      let classifications = try await catalog.industryClassifications(typeIDs: typeIDs)
      let volumes = try await catalog.packagedVolumes(typeIDs: typeIDs)
      return DoctrineItemCatalogMetadata(
        categoryNames: classifications.mapValues(\.categoryName),
        packagedVolumes: volumes
      )
    } catch {
      return nil
    }
  }
}

// MARK: Trade (HANDEL_PLAN P4)

extension RuntimeState {
  func tradeMarketGroups() async throws -> MarketGroupCatalogSnapshot {
    try await catalog.marketGroups()
  }

  func tradeItems(
    inMarketGroupSubtree marketGroupID: Int64
  ) async throws -> TradeCatalogItemsSnapshot {
    try await catalog.tradeItems(inMarketGroupSubtree: marketGroupID)
  }

  func searchTradeItems(
    matching query: String,
    limit: Int
  ) async throws -> [TradeCatalogItem] {
    try await catalog.searchTradeItems(matching: query, limit: limit)
  }

  func tradeLocation(for role: OpportunityHubRole) -> ProcurementLocation? {
    switch role {
    case .main: productionBasis.mainTradingLocation?.location
    case .home: productionBasis.homeTradingLocation?.location
    case .coalition: productionBasis.coalitionTradingLocation?.location
    }
  }

  /// The hub whose stored scan data applies to `role`; a hub that equals the
  /// Main or Home Hub reuses that hub's data. `nil` when the role is not
  /// configured or its location is incomplete.
  func tradeDataRole(for role: OpportunityHubRole) -> OpportunityHubRole? {
    switch opportunityScanTarget(for: role) {
    case .notConfigured, .unresolved: nil
    case .sharesMainHub: .main
    case .sharesHomeHub: .home
    case .npcStation, .playerStructure: role
    }
  }

  func tradeMarketState(
    for role: OpportunityHubRole
  ) -> Sourced<MarketOrderSummarySnapshot>? {
    switch tradeDataRole(for: role) {
    case nil: nil
    case .main: mainHubMarketState
    case let dataRole?: opportunityState(for: dataRole).marketState
    }
  }

  /// Whether the owner marked the role's trading location as the only market
  /// of its region; the Trade area then uses the regional history as the
  /// hub's traded volume.
  func tradeHubIsOnlyMarketInRegion(_ role: OpportunityHubRole) -> Bool {
    let configuration: TradingLocationConfiguration? =
      switch role {
      case .main: productionBasis.mainTradingLocation
      case .home: productionBasis.homeTradingLocation
      case .coalition: productionBasis.coalitionTradingLocation
      }
    return configuration?.isOnlyMarketInRegion ?? false
  }

  /// Fees of the role's own trading-location settings; unknown stays nil.
  func tradeHubFees(for role: OpportunityHubRole) -> TradeHubFees {
    let configuration: TradingLocationConfiguration? =
      switch role {
      case .main: productionBasis.mainTradingLocation
      case .home: productionBasis.homeTradingLocation
      case .coalition: productionBasis.coalitionTradingLocation
      }
    guard let configuration else {
      return TradeHubFees(salesTaxRate: nil, brokerFeeRate: nil)
    }
    return TradeHubFees(configuration.marketTaxes)
  }

  /// Region of the role's trading location; `nil` when unknown.
  func tradeRegionID(for role: OpportunityHubRole) -> Int64? {
    tradeLocation(for: role)?.regionID
  }

  func tradeVolumeHistory(
    for role: OpportunityHubRole
  ) -> MarketVolumeHistorySnapshot? {
    tradeRegionID(for: role).flatMap { tradeVolumeHistories[$0] }
  }

  /// Queues the regional market history of `typeIDs` that this session
  /// does not hold for the current UTC day and loads it once per region.
  /// The load is not tied to the calling view: leaving the Trade area or
  /// changing the shown items keeps every loaded history. Failed types stay
  /// unavailable, never zero.
  func refreshTradeVolumeHistory(
    typeIDs: Set<Int64>,
    regionID: Int64
  ) async {
    let missing =
      (tradeVolumeHistories[regionID]
      ?? MarketVolumeHistorySnapshot(regionID: regionID))
      .typeIDsNeedingLoad(typeIDs)
    guard !missing.isEmpty else { return }
    tradeVolumeHistoryPending[regionID, default: []].formUnion(missing)
    guard tradeVolumeHistoryTasks[regionID] == nil else { return }
    tradeVolumeHistoryTasks[regionID] = Task(priority: .utility) {
      [weak self] in
      await self?.drainTradeVolumeHistory(regionID: regionID)
    }
  }

  private func drainTradeVolumeHistory(regionID: Int64) async {
    defer {
      tradeVolumeHistoryTasks[regionID] = nil
      tradeVolumeHistoryProgress[regionID] = nil
    }
    let service = TradeHubMarketService(esi: esi)
    var completedBefore = 0
    while let pending = tradeVolumeHistoryPending.removeValue(forKey: regionID) {
      let batch =
        (tradeVolumeHistories[regionID]
        ?? MarketVolumeHistorySnapshot(regionID: regionID))
        .typeIDsNeedingLoad(pending)
      guard !batch.isEmpty else { continue }
      let offset = completedBefore
      tradeVolumeHistoryProgress[regionID] = TradeVolumeHistoryProgress(
        completed: offset,
        total: offset + batch.count
      )
      do {
        let loaded = try await service.volumeHistory(
          typeIDs: batch,
          regionID: regionID
        ) { completed, total in
          await MainActor.run {
            self.tradeVolumeHistoryProgress[regionID] =
              TradeVolumeHistoryProgress(
                completed: offset + completed,
                total: offset + total
              )
          }
        }
        var merged =
          tradeVolumeHistories[regionID]
          ?? MarketVolumeHistorySnapshot(regionID: regionID)
        merged.merge(loaded)
        tradeVolumeHistories[regionID] = merged
      } catch {
        // Only cancellation throws; the types are requested again next time.
      }
      completedBefore += batch.count
    }
  }

  func refreshTradeTransportBasis(for route: TradeRoute) async {
    tradeTransportBases[route] = await tradeTransportBasis(for: route)
  }

  /// Transport legs per route: the route's directed hub legs
  /// (`HubTransportConfiguration.legs(for:)`), each priced with the rule of
  /// the logistics settings (owner decision 29.11.2026): a service route or
  /// the own Jump Freighter. Legs between identical places are skipped.
  /// Trade always counts transport, regardless of the master switch.
  private func tradeTransportBasis(
    for route: TradeRoute
  ) async -> TradeTransportBasis {
    guard route.requiresTransport else { return .none }
    if logisticsSelfJumps.isEmpty, !productionBasis.selfJumpRequirements().isEmpty {
      await refreshLogisticsSelfJumps()
    }
    let logistics = pricingLogistics()
    var legs: [TradeTransportLeg] = []
    for leg in logistics.hubTransport.legs(for: route) {
      guard let origin = tradeLocation(for: leg.origin),
        let destination = tradeLocation(for: leg.destination)
      else {
        legs.append(.unavailable(code: tradeMissingHubCode(leg)))
        continue
      }
      guard !origin.representsSameLocation(as: destination) else { continue }
      legs.append(
        TradeTransportLeg(
          pricing: logistics.legPricing(for: leg),
          origin: origin.name,
          destination: destination.name
        )
      )
    }
    return TradeTransportBasis(legs: legs)
  }

  private func tradeMissingHubCode(_ leg: HubTransportLeg) -> String {
    if tradeLocation(for: .coalition) == nil,
      leg.origin == .coalition || leg.destination == .coalition
    {
      return "trade.coalition-hub-missing"
    }
    return leg.origin == .main || leg.destination == .main
      ? "trade.home-hub-missing" : "trade.route-hub-missing"
  }

  var tradeLogbookURL: URL {
    dataRoot
      .appendingPathComponent("trade", isDirectory: true)
      .appendingPathComponent("trade-logbook.sqlite")
  }

  /// Opens the logbook file on first use and reloads all entries. A failure
  /// keeps the last loaded entries visible.
  func loadTradeLogbook() async {
    guard tradeLogbookState != .loading else { return }
    tradeLogbookState = .loading
    do {
      let store = try await openedTradeLogbookStore()
      tradeLogbookEntries = try await store.entries()
      tradeWalletStatuses = try await store.walletSyncStatuses()
      tradeWalletImportStart = try await tradeImportStart(in: store)
      tradeLogbookState = .ready
      tradeLogbookError = nil
    } catch {
      tradeLogbookState = .failed
      tradeLogbookError =
        "The trade logbook could not be read. Existing entries were not changed."
    }
  }

  private func openedTradeLogbookStore() async throws -> TradeLogbookStore {
    if let tradeLogbookStore { return tradeLogbookStore }
    let store = try await TradeLogbookStore.open(url: tradeLogbookURL)
    tradeLogbookStore = store
    return store
  }

  /// Keeps the personal wallet data of a character sync in the logbook so
  /// it outlives the ESI 30-day window. A failure never fails the sync.
  func recordTradeWallet(from snapshot: CharacterSyncSnapshot) async {
    await recordTradeWallet(
      characterID: snapshot.authorization.characterID,
      characterName: snapshot.authorization.characterName,
      transactions: snapshot.walletTransactions,
      journal: snapshot.walletJournal,
      orders: [snapshot.openOrders, snapshot.orderHistory]
    )
  }

  func recordTradeWallet(
    characterID: Int64,
    characterName: String,
    transactions: Sourced<[ESIWalletTransactionDTO]>,
    journal: Sourced<[ESIWalletJournalDTO]>,
    orders: [Sourced<[ESICharacterOrderDTO]>] = []
  ) async {
    do {
      let store = try await openedTradeLogbookStore()
      try await store.recordWallet(
        characterID: characterID,
        characterName: characterName,
        transactions: transactions,
        journal: journal,
        orders: orders
      )
      tradeWalletStatuses = try await store.walletSyncStatuses()
      productionSaleDataRevision &+= 1
      tradeWalletError = nil
    } catch {
      tradeWalletError =
        "The wallet data could not be stored in the trade logbook. Previously stored wallet data was not changed."
    }
  }

  // MARK: Production statistics

  var industryJobHistoryURL: URL {
    dataRoot
      .appendingPathComponent("industry", isDirectory: true)
      .appendingPathComponent("industry-job-history.sqlite")
  }

  private func openedIndustryJobHistoryStore() async throws
    -> IndustryJobHistoryStore
  {
    if let industryJobHistoryStore { return industryJobHistoryStore }
    let store = try await IndustryJobHistoryStore.open(url: industryJobHistoryURL)
    industryJobHistoryStore = store
    return store
  }

  /// Keeps the industry jobs of a character sync for the production
  /// statistics so they outlive the ESI window of about 90 days. A failure
  /// never fails the sync.
  func recordIndustryJobHistory(from snapshot: CharacterSyncSnapshot) async {
    guard let jobs = snapshot.jobs.value else { return }
    await recordIndustryJobHistory(
      characterID: snapshot.authorization.characterID,
      characterName: snapshot.authorization.characterName,
      jobs: jobs,
      seenAt: snapshot.jobs.source.capturedAt
    )
  }

  func recordIndustryJobHistory(
    characterID: Int64,
    characterName: String,
    jobs: [ESIIndustryJobDTO],
    seenAt: Date
  ) async {
    guard !jobs.isEmpty else { return }
    do {
      let store = try await openedIndustryJobHistoryStore()
      try await store.record(
        characterID: characterID,
        characterName: characterName,
        jobs: jobs,
        seenAt: seenAt
      )
      industryJobHistoryRevision &+= 1
      industryJobHistoryError = nil
    } catch {
      industryJobHistoryError =
        "The industry jobs could not be stored for the production statistics. Previously stored jobs were not changed."
    }
  }

  /// Takes over the stored job snapshots of the characters (idempotent, so
  /// jobs the last sync still knew are kept) and loads the statistics data:
  /// stored jobs, output per run of the active SDE and type names.
  func loadProductionStatistics(
    storedSnapshots: [ProductionStatisticsStoredSnapshot] = []
  ) async {
    guard productionStatisticsState != .loading else {
      productionStatisticsReloadPending = true
      return
    }
    productionStatisticsState = .loading
    defer {
      if productionStatisticsReloadPending {
        productionStatisticsReloadPending = false
        Task { await loadProductionStatistics() }
      }
    }
    let records: [IndustryJobHistoryRecord]
    do {
      let store = try await openedIndustryJobHistoryStore()
      for snapshot in storedSnapshots {
        try await store.record(
          characterID: snapshot.characterID,
          characterName: snapshot.characterName,
          jobs: snapshot.jobs,
          seenAt: snapshot.capturedAt
        )
      }
      records = try await store.jobs()
      productionStatisticsValuations = try await store.valuations()
      productionStatisticsBlueprintCopyCosts = try await store.blueprintCopyCosts()
    } catch {
      productionStatisticsState = .failed
      productionStatisticsError =
        "The production statistics could not be read. Stored jobs were not changed."
      return
    }
    await ensureProductionOutputTable()
    let typeIDs = Set(
      records.flatMap { [$0.blueprintTypeID] + ($0.productTypeID.map { [$0] } ?? []) }
    )
    let missingTypeIDs = typeIDs.subtracting(productionStatisticsNames.keys)
    if !missingTypeIDs.isEmpty,
      let names = try? await catalog.typeNames(ids: missingTypeIDs)
    {
      productionStatisticsNames.merge(names) { _, new in new }
    }
    productionStatisticsRecords = records
    productionStatisticsSalePrices = await loadProductionStatisticsSalePrices()
    productionStatisticsDataRevision &+= 1
    productionStatisticsError = nil
    productionStatisticsState = .ready
  }

  /// Output per run of the active SDE, built once; without a readable SDE
  /// the table stays empty and every unit count unknown.
  private func ensureProductionOutputTable() async {
    guard !productionStatisticsHasOutputTable else { return }
    do {
      async let manufacturing = catalog.manufacturingDefinitions()
      async let reactions = catalog.reactionDefinitions()
      productionStatisticsOutputTable = try await ProductionStatisticsOutputTable(
        manufacturingDefinitions: manufacturing,
        reactionDefinitions: reactions
      )
      productionStatisticsHasOutputTable = true
    } catch {
      productionStatisticsOutputTable = .empty
    }
  }

  /// Loads the unit prices of the value column for the manufactured and
  /// reacted products of the stored jobs: the highest buy price at the Main
  /// Hub's latest market stock point and the ESI average price (adjusted
  /// price without one, as on the Dashboard) as fallback. The stock overview
  /// is released right after reading.
  func loadProductionStatisticsPrices() async {
    guard !isLoadingProductionStatisticsPrices else { return }
    isLoadingProductionStatisticsPrices = true
    defer { isLoadingProductionStatisticsPrices = false }
    let typeIDs = Set(
      productionStatisticsRecords.compactMap { record -> Int64? in
        guard let activity = DashboardIndustryActivity(esiActivityID: record.activityID),
          ProductionStatisticsCategory(activity).hasMarketValue
        else { return nil }
        return record.productTypeID
      }
    )
    guard !typeIDs.isEmpty else {
      productionStatisticsPrices = .empty
      productionStatisticsDataRevision &+= 1
      return
    }
    let consumer = "production-statistics"
    await refreshMarketStockOverviews(for: [.main], consumer: consumer)
    let overview = marketStockOverview(for: .main)
    releaseMarketStockOverviews(consumer: consumer)
    var mainHubBuy: [Int64: Double] = [:]
    for typeID in typeIDs {
      if let price = overview?.itemsByType[typeID]?.current.buy.bestPrice {
        mainHubBuy[typeID] = price
      }
    }
    var esiAverage: [Int64: Double] = [:]
    if let snapshot = try? await JitaMarketService(esi: esi).adjustedPriceSnapshot() {
      for typeID in typeIDs {
        if let reference = snapshot.prices[typeID],
          let price = reference.averagePrice ?? reference.adjustedPrice
        {
          esiAverage[typeID] = price
        }
      }
      applyProductionStatisticsPrices(
        ProductionStatisticsPriceTable(mainHubBuy: mainHubBuy, esiAverage: esiAverage),
        mainHubPricesAt: overview?.latestCapturedAt,
        hasESIPrices: true
      )
    } else {
      applyProductionStatisticsPrices(
        ProductionStatisticsPriceTable(mainHubBuy: mainHubBuy, esiAverage: [:]),
        mainHubPricesAt: overview?.latestCapturedAt,
        hasESIPrices: false
      )
    }
  }

  /// Own market and single-type contract sales from the wallet logbook; an
  /// unreadable logbook leaves the market prices in place.
  private func loadProductionStatisticsSalePrices() async -> ProductionStatisticsSalePrices {
    guard let store = try? await openedTradeLogbookStore(),
      let transactions = try? await store.walletTransactions(),
      let journal = try? await store.walletJournal(),
      let contractItems = try? await store.walletContractItems()
    else { return .empty }
    return ProductionStatisticsSalePrices.build(
      transactions: transactions, journal: journal, contractItems: contractItems)
  }

  /// Structure and rig material multiplier of a job's facility from the
  /// configured structure with that EVE structure ID (owner decision
  /// 28.11.2026); `nil` without one.
  private func productionStatisticsMaterialMultiplier(
    for record: IndustryJobHistoryRecord,
    category: ManufacturingCategory?
  ) -> Double? {
    guard let facilityID = record.facilityID,
      let structure = productionBasis.structures.first(where: { $0.structureID == facilityID }),
      let activity = DashboardIndustryActivity(esiActivityID: record.activityID)
    else { return nil }
    switch activity {
    case .reaction: return structure.reactionMaterialMultiplier
    case .manufacturing:
      guard let category else { return nil }
      return structure.materialMultiplier(for: category)
    default: return nil
    }
  }

  /// Values the delivered manufacturing and reaction jobs that have no frozen
  /// valuation yet (owner decisions 28.11.2026): ESI daily averages of the
  /// Main Hub's region, ME of the job's blueprint item (`blueprintID` →
  /// ME from the character blueprint snapshots, for a copy used up since the
  /// ME of its earlier valuation), otherwise the ME preset of the planner
  /// hammer, no structure or rig bonus. Jobs whose prices could
  /// not be loaded stay open and are valued on the next call.
  func valueProductionStatisticsJobs(
    regionID: Int64?,
    blueprintMaterialEfficiency: [Int64: Int]
  ) async {
    guard !isValuingProductionStatistics, productionStatisticsState == .ready else { return }
    let table = productionStatisticsOutputTable
    let pending = ProductionStatistics.recordsNeedingValuation(
      productionStatisticsRecords, valuations: productionStatisticsValuations
    ).filter { !ProductionJobValuator.priceTypeIDs(for: $0, outputTable: table).isEmpty }
    guard !pending.isEmpty else {
      productionStatisticsValuationIssue = nil
      return
    }
    guard let regionID else {
      productionStatisticsValuationIssue =
        "Without a Main Hub there is no region for the prices at production time; gross profits stay unknown."
      return
    }
    isValuingProductionStatistics = true
    defer {
      isValuingProductionStatistics = false
      productionStatisticsValuationProgress = nil
    }
    guard
      let computed = await computeProductionJobValuations(
        pending,
        regionID: regionID,
        blueprintMaterialEfficiency: blueprintMaterialEfficiency,
        knownValuations: productionStatisticsValuations.filter {
          $0.value.ruleVersion == ProductionJobValuator.ruleVersion
        },
        reportsProgress: true)
    else { return }
    let valuations = computed.valuations
    let waitingForSources = computed.waitingForSources
    do {
      let store = try await openedIndustryJobHistoryStore()
      try await store.recordValuations(valuations)
      productionStatisticsValuations = try await store.valuations()
      productionStatisticsValuationIssue =
        computed.unavailableTypeCount > 0
        ? AppLocalization.format(
          "ESI prices could not be loaded for %lld items; the affected jobs are valued again next time.",
          Int64(computed.unavailableTypeCount)
        )
        : waitingForSources > 0
          ? AppLocalization.format(
            "Jobs waiting for the valuation or BPC costs of their own intermediate products: %lld",
            Int64(waitingForSources))
          : nil
    } catch {
      productionStatisticsValuationIssue =
        "The valuations could not be stored. Stored jobs were not changed."
    }
    productionStatisticsDataRevision &+= 1
  }

  /// Valuations of manufacturing and reaction jobs at the prices of their
  /// start and completion day, without storing them: frozen for delivered
  /// jobs, in memory for running ones (PRODUKTIONSUEBERSICHT_ESI_PLAN P4).
  /// Completion order, so an own intermediate product is valued before the
  /// job that used it (owner decision 28.11.2026: own production costs).
  /// `nil` when the price series could not be loaded.
  private func computeProductionJobValuations(
    _ records: [IndustryJobHistoryRecord],
    regionID: Int64,
    blueprintMaterialEfficiency: [Int64: Int],
    knownValuations: [Int64: IndustryJobValuation],
    reportsProgress: Bool
  ) async -> (valuations: [IndustryJobValuation], waitingForSources: Int, unavailableTypeCount: Int)? {
    let table = productionStatisticsOutputTable
    let typeIDs = records.reduce(into: Set<Int64>()) {
      $0.formUnion(ProductionJobValuator.priceTypeIDs(for: $1, outputTable: table))
    }
    guard !typeIDs.isEmpty else { return ([], 0, 0) }
    let productTypeIDs = Set(records.compactMap(\.productTypeID))
    let classifications =
      (try? await catalog.industryClassifications(typeIDs: productTypeIDs)) ?? [:]
    if reportsProgress { productionStatisticsValuationProgress = (0, typeIDs.count) }
    let snapshot: MarketDailyPriceSnapshot
    do {
      snapshot = try await JitaMarketService(esi: esi).dailyPriceHistory(
        typeIDs: typeIDs,
        regionID: regionID,
        progress: { [weak self] done, total in
          guard reportsProgress else { return }
          await self?.setProductionStatisticsValuationProgress(done: done, total: total)
        }
      )
    } catch {
      return nil
    }
    let now = Date()
    let ordered = records.sorted {
      let left = ProductionStatistics.completionDate(of: $0)
      let right = ProductionStatistics.completionDate(of: $1)
      return left != right ? left < right : $0.jobID < $1.jobID
    }
    let sources = ProductionOwnCostResolver.sourcesByProduct(productionStatisticsRecords)
    var current = knownValuations
    var waitingForSources = 0
    var valuations: [IndustryJobValuation] = []
    for record in ordered {
      let materials = Set(
        ProductionJobValuator.priceTypeIDs(for: record, outputTable: table)
          .subtracting(record.productTypeID.map { [$0] } ?? []))
      let resolution = ProductionOwnCostResolver.resolve(
        for: record,
        materialTypeIDs: materials,
        sourcesByProduct: sources,
        valuations: current,
        blueprintCopyCosts: productionStatisticsBlueprintCopyCosts,
        outputTable: table
      )
      guard case .ready(let ownUnitCosts) = resolution else {
        waitingForSources += 1
        continue
      }
      let efficiency: Int
      let source: IndustryJobMaterialEfficiencySource
      // A copy used up since keeps the ME its earlier valuation took from it.
      if let known = ProductionJobValuator.blueprintMaterialEfficiency(
        of: record,
        snapshots: blueprintMaterialEfficiency,
        previous: productionStatisticsValuations[record.jobID])
      {
        efficiency = known
        source = .blueprint
      } else {
        let classification = record.productTypeID.flatMap { classifications[$0] }
        efficiency = PlannerBuildEfficiencyPreset.resolve(
          activity: .manufacturing,
          metaGroupID: classification?.metaGroupID,
          techLevel: classification?.techLevel
        ).materialEfficiency
        source = .preset
      }
      let multiplier = productionStatisticsMaterialMultiplier(
        for: record,
        category: record.productTypeID.flatMap { classifications[$0]?.manufacturingCategory })
      if let valuation = ProductionJobValuator.valuation(
        record: record,
        outputTable: table,
        materialEfficiency: efficiency,
        materialEfficiencySource: source,
        prices: snapshot,
        ownUnitCosts: ownUnitCosts,
        materialMultiplier: multiplier ?? 1,
        materialMultiplierSource: multiplier == nil ? .none : .structure,
        valuedAt: now
      ) {
        valuations.append(valuation)
        current[record.jobID] = valuation
      }
    }
    return (valuations, waitingForSources, snapshot.unavailableTypeIDs.count)
  }

  /// Freezes the blueprint copy cost of delivered manufacturing jobs from the
  /// local public contract index (owner decisions 28.11.2026 and
  /// 05.12.2026): an original costs nothing, a copy (or a blueprint no longer
  /// in the snapshots) the median price per run of the attributable
  /// single-copy offers in the contract region scope × job runs, without an
  /// offer 0 ISK with a warning. Originals and own-invention costs of rule 2
  /// carry over unchanged. It waits while the index is not ready or not
  /// complete and fresh; it never starts ESI work.
  func valueProductionStatisticsBlueprintCopies(
    blueprintKinds: [Int64: BlueprintCopyKind],
    blueprintEfficiencies: [Int64: (materialEfficiency: Int, timeEfficiency: Int)] = [:],
    blueprintTypes: [Int64: Int64] = [:],
    capabilities: [Int64: CharacterCapabilitySnapshot] = [:]
  ) async {
    guard productionStatisticsState == .ready else { return }
    let pending = ProductionStatistics.recordsNeedingBlueprintCopyCost(
      productionStatisticsRecords, costs: productionStatisticsBlueprintCopyCosts)
    guard !pending.isEmpty else {
      productionStatisticsBlueprintCopyIssue = nil
      return
    }
    let carried = pending.compactMap { record in
      productionStatisticsBlueprintCopyCosts[record.jobID].flatMap(
        ProductionBlueprintCopyCostValuator.carriedOver)
    }
    let carriedJobIDs = Set(carried.map(\.jobID))
    let computed = await computeBlueprintCopyCosts(
      pending.filter { !carriedJobIDs.contains($0.jobID) },
      blueprintKinds: blueprintKinds,
      blueprintEfficiencies: blueprintEfficiencies,
      blueprintTypes: blueprintTypes,
      capabilities: capabilities)
    let costs = carried + computed.costs
    if !costs.isEmpty {
      do {
        let store = try await openedIndustryJobHistoryStore()
        try await store.recordBlueprintCopyCosts(costs)
        productionStatisticsBlueprintCopyCosts = try await store.blueprintCopyCosts()
      } catch {
        productionStatisticsBlueprintCopyIssue =
          "The valuations could not be stored. Stored jobs were not changed."
        productionStatisticsDataRevision &+= 1
        return
      }
    }
    productionStatisticsBlueprintCopyIssue = computed.issue
    productionStatisticsDataRevision &+= 1
  }

  /// Blueprint copy costs of manufacturing jobs from the local public
  /// contract index (owner decisions 28.11.2026), without storing them:
  /// frozen for delivered jobs, in memory for running ones (P4). An original
  /// costs nothing, a copy the characters invent themselves the expected
  /// invention cost per run, any other copy (or a blueprint no longer in the
  /// snapshots) the median price per run of the attributable single-copy
  /// offers in the contract region scope × job runs, without an offer 0 ISK
  /// with a warning. Contract prices wait while the index is not ready or not
  /// complete and fresh; the costs computed so far are returned with the
  /// reason. It never starts ESI work for the index.
  private func computeBlueprintCopyCosts(
    _ pending: [IndustryJobHistoryRecord],
    blueprintKinds: [Int64: BlueprintCopyKind],
    blueprintEfficiencies: [Int64: (materialEfficiency: Int, timeEfficiency: Int)],
    blueprintTypes: [Int64: Int64],
    capabilities: [Int64: CharacterCapabilitySnapshot]
  ) async -> (costs: [IndustryJobBlueprintCopyCost], issue: String?) {
    let now = Date()
    // Jobs with an original cost nothing and need no contract index.
    var costs = pending.filter {
      $0.blueprintID.flatMap { blueprintKinds[$0] } == .original
    }.map {
      ProductionBlueprintCopyCostValuator.cost(
        record: $0, blueprintKind: .original, offers: [], valuedAt: now)
    }
    var copies = pending.filter {
      $0.blueprintID.flatMap { blueprintKinds[$0] } != .original
    }
    // Copies the characters invent themselves: expected invention cost per
    // run (owner decision 28.11.2026), with the inventing character's skills
    // and the decryptor the copy's ME/TE reveals.
    let invented = ProductionBlueprintCopyCostValuator.inventedBlueprints(
      productionStatisticsRecords)
    let inventedCopies = copies.filter { invented[$0.blueprintTypeID] != nil }
    if !inventedCopies.isEmpty, let inputs = await scienceCostInputs() {
      var perRunCache: [String: Double?] = [:]
      var inventionCosts: [IndustryJobBlueprintCopyCost] = []
      for record in inventedCopies {
        let efficiency = record.blueprintID.flatMap { blueprintEfficiencies[$0] }
          ?? Self.commonCopyEfficiency(
            of: record.blueprintTypeID, kinds: blueprintKinds,
            efficiencies: blueprintEfficiencies, types: blueprintTypes)
        let key =
          "\(record.blueprintTypeID)|\(efficiency?.materialEfficiency ?? -1)|\(efficiency?.timeEfficiency ?? -1)"
        if perRunCache[key] == nil {
          let inventor = invented[record.blueprintTypeID].flatMap { capabilities[$0] }
          let estimate = await inventionCost(
            outputBlueprintTypeID: record.blueprintTypeID,
            inputs: inputs,
            capabilities: inventor.map { [$0] } ?? Array(capabilities.values),
            decryptorCandidates: { baseRuns, decryptors in
              guard let efficiency else { return [nil] }
              return OwnedBPCValuation.decryptorCandidates(
                materialEfficiency: efficiency.materialEfficiency,
                timeEfficiency: efficiency.timeEfficiency,
                availableRuns: nil,
                baseRuns: baseRuns,
                decryptors: decryptors)
            })
          perRunCache[key] = .some(estimate?.costPerRun)
        }
        if let perRun = perRunCache[key] ?? nil,
          let cost = ProductionBlueprintCopyCostValuator.inventionCost(
            record: record, costPerRun: perRun, valuedAt: now)
        {
          inventionCosts.append(cost)
        }
      }
      costs += inventionCosts
      let valued = Set(inventionCosts.map(\.jobID))
      copies.removeAll { valued.contains($0.jobID) }
    }
    guard !copies.isEmpty else { return (costs, nil) }
    let waiting =
      "The public contracts index is not complete and fresh yet; blueprint copy costs and gross profits of manufacturing jobs wait for it."
    guard publicContractStoreState == .ready, let publicContractIndexer else {
      return (costs, waiting)
    }
    let snapshot: (
      offers: [Int64: [PublicContractSearchResult]],
      progress: PublicContractSyncProgress
    )
    do {
      snapshot = try await publicContractIndexer.includedOfferSnapshot(
        typeIDs: Set(copies.map(\.blueprintTypeID)),
        limitPerType: 500
      )
    } catch {
      return (
        costs,
        "The local Public Contracts index could not be read. Contract prices remain unavailable."
      )
    }
    guard snapshot.progress.hasCompleteSearchCoverage else { return (costs, waiting) }
    let regionScope = publicContractRegionScope.flatMap { $0.isEmpty ? nil : $0 }
    costs += copies.map { record in
      ProductionBlueprintCopyCostValuator.cost(
        record: record,
        blueprintKind: record.blueprintID.flatMap { blueprintKinds[$0] },
        offers: (snapshot.offers[record.blueprintTypeID] ?? []).filter {
          regionScope?.contains($0.regionID) ?? true
        },
        valuedAt: now
      )
    }
    return (costs, nil)
  }

  /// Most frequent ME/TE among the characters' copies of a blueprint type, for
  /// a used-up copy that is no longer in the snapshots.
  private static func commonCopyEfficiency(
    of blueprintTypeID: Int64,
    kinds: [Int64: BlueprintCopyKind],
    efficiencies: [Int64: (materialEfficiency: Int, timeEfficiency: Int)],
    types: [Int64: Int64]
  ) -> (materialEfficiency: Int, timeEfficiency: Int)? {
    var counts: [String: (value: (materialEfficiency: Int, timeEfficiency: Int), count: Int)] = [:]
    for (itemID, typeID) in types where typeID == blueprintTypeID && kinds[itemID] == .copy {
      guard let efficiency = efficiencies[itemID] else { continue }
      let key = "\(efficiency.materialEfficiency)|\(efficiency.timeEfficiency)"
      counts[key] = (efficiency, (counts[key]?.count ?? 0) + 1)
    }
    return counts.sorted { $0.value.count != $1.value.count
      ? $0.value.count > $1.value.count : $0.key < $1.key }.first?.value.value
  }

  private func setProductionStatisticsValuationProgress(done: Int, total: Int) {
    guard isValuingProductionStatistics else { return }
    productionStatisticsValuationProgress = (done, total)
  }

  /// Publishes loaded unit prices and refreshes the statistics view.
  func applyProductionStatisticsPrices(
    _ prices: ProductionStatisticsPriceTable,
    mainHubPricesAt: Date?,
    hasESIPrices: Bool
  ) {
    productionStatisticsPrices = prices
    productionStatisticsMainHubPricesAt = mainHubPricesAt
    productionStatisticsHasESIPrices = hasESIPrices
    productionStatisticsDataRevision &+= 1
  }

  /// Loads the item lines of contracts the character was paid for during the
  /// last 30 days and whose lines are not stored yet, so a contract sale can
  /// name its item (production sale receipts). A failure never fails the sync.
  func recordSoldContractItems(characterID: Int64, lease: AccessTokenLease) async {
    do {
      let store = try await openedTradeLogbookStore()
      let contractIDs = try await store.paidContractIDsWithoutItems(
        characterID: characterID,
        since: Date.now.addingTimeInterval(-30 * 86_400)
      )
      if !contractIDs.isEmpty {
        let result = await SoldContractItemSyncService(esi: esi).load(
          characterID: characterID, contractIDs: contractIDs, lease: lease)
        for contract in result.loaded {
          try await store.recordContractItems(
            characterID: characterID, contractID: contract.contractID,
            items: contract.items)
        }
      }
    } catch {
      // The contract stays listed as "item not recognized".
    }
    productionSaleDataRevision &+= 1
  }

  /// Stored wallet data of all characters for the production sale receipts;
  /// `nil` when the logbook file cannot be read.
  func productionSaleWalletData() async -> ProductionSaleWalletData? {
    do {
      let store = try await openedTradeLogbookStore()
      let statuses = try await store.walletSyncStatuses()
      var tradeAssigned: [TradeWalletLink: Int64] = [:]
      for entry in try await store.entries() {
        for sale in entry.sales {
          if let link = sale.walletLink {
            tradeAssigned[link, default: 0] += sale.quantity
          }
        }
      }
      // Units the production overview from ESI jobs took are not offered
      // again (PRODUKTIONSUEBERSICHT_ESI_PLAN C5).
      var journalAssigned: [TradeWalletJournalLink: Int64] = [:]
      for sale in try await store.productionJobSales() {
        guard let reference = sale.reference else { continue }
        switch reference.source {
        case .market:
          tradeAssigned[
            TradeWalletLink(
              characterID: reference.characterID, transactionID: reference.referenceID),
            default: 0] += sale.quantity
        case .contract, .transfer:
          journalAssigned[
            TradeWalletJournalLink(
              characterID: reference.characterID, journalID: reference.referenceID),
            default: 0] += sale.quantity
        case .manual:
          continue
        }
      }
      return ProductionSaleWalletData(
        transactions: try await store.walletTransactions(),
        journal: try await store.walletJournal(),
        contractItems: try await store.walletContractItems(),
        tradeAssigned: tradeAssigned,
        statuses: statuses,
        journalAssigned: journalAssigned
      )
    } catch {
      return nil
    }
  }

  private static let walletImportStartKey = "wallet-import-start"

  /// Purchases before this date are never imported. The first use stores
  /// the start of the current UTC day ("day of setup", HANDEL_PLAN P7).
  private func tradeImportStart(in store: TradeLogbookStore) async throws -> Date {
    if let stored = try await store.setting(Self.walletImportStartKey)
      .flatMap(Double.init)
    {
      return Date(timeIntervalSince1970: stored)
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    let start = calendar.startOfDay(for: .now)
    try await store.setSetting(
      Self.walletImportStartKey,
      value: String(start.timeIntervalSince1970)
    )
    return start
  }

  func setTradeWalletImportStart(_ date: Date) async {
    do {
      let store = try await openedTradeLogbookStore()
      try await store.setSetting(
        Self.walletImportStartKey,
        value: String(date.timeIntervalSince1970)
      )
      tradeWalletImportStart = date
    } catch {
      tradeWalletError =
        "The import start date could not be saved. The previous date still applies."
    }
  }

  /// Matches the stored wallet data with the logbook. Only callers that know
  /// the active Planner plans run it, so manufacturing purchases are never
  /// mistaken for trade.
  func reconcileTradeLogbook(
    manufacturingTypeIDs: Set<Int64>,
    productionSaleQuantities: [TradeWalletLink: Int64] = [:]
  ) async {
    await reconcileTradeLogbook(
      inputs: TradeReconciliationInputs(
        manufacturingTypeIDs: manufacturingTypeIDs,
        archiveMarketQuantities: productionSaleQuantities))
  }

  /// Shared first-in-first-out matching of logbook and production overview
  /// from ESI jobs (PRODUKTIONSUEBERSICHT_ESI_PLAN C5, P4): purchases become
  /// entries, sales go to logbook entries and production rows together, and
  /// both are written in one transaction. While the job history cannot be
  /// read, purchases are imported and the sale pass waits with a hint, so no
  /// sale lands at the logbook for good by mistake.
  func reconcileTradeLogbook(inputs: TradeReconciliationInputs) async {
    guard !isReconcilingTradeLogbook else { return }
    isReconcilingTradeLogbook = true
    defer { isReconcilingTradeLogbook = false }
    do {
      let store = try await openedTradeLogbookStore()
      let start = try await tradeImportStart(in: store)
      tradeWalletImportStart = start
      let transactions = try await store.walletTransactions()
      let journal = try await store.walletJournal()
      let orders = try await store.walletOrders()
      let statuses = try await store.walletSyncStatuses()
      var entries = try await store.entries()
      // Stored assignments made while the journal tax could not be paired
      // get it now (owner decision 07.12.2026); filled values stay.
      let storedSales = try await store.productionJobSales()
      let backfill = await Task.detached(priority: .userInitiated) { [entries] in
        TradeWalletReconciler.missingSalesTax(
          entries: entries,
          productionSales: storedSales,
          transactions: transactions,
          journal: journal)
      }.value
      if !backfill.isEmpty {
        try await store.fillMissingSalesTax(backfill)
        entries = try await store.entries()
      }

      let hubLocations = reconciliationHubLocations()
      var hubNames: [OpportunityHubRole: String] = [:]
      var fees: [OpportunityHubRole: TradeHubFees] = [:]
      for role in hubLocations.keys {
        hubNames[role] = tradeLocation(for: role)?.name
        fees[role] = tradeHubFees(for: role)
      }
      // Every trade route (Main → Home, Main → Coalition, Home ↔ Coalition,
      // Home → Main, Coalition → Main) between configured hubs.
      await refreshMissingTradeTransportBases(hubLocations: hubLocations)
      let purchaseTypes = Set(
        transactions.filter { $0.isBuy && $0.date >= start }.map(\.typeID)
      )
      // Without a readable catalog purchases stay unimported and are counted
      // as unresolved instead of getting invented names.
      let names = (try? await catalog.typeNames(ids: purchaseTypes)) ?? [:]
      let volumes = (try? await catalog.packagedVolumes(typeIDs: purchaseTypes)) ?? [:]
      let context = TradeReconciliationContext(
        startDate: start,
        hubLocations: hubLocations,
        hubNames: hubNames,
        fees: fees,
        manufacturingTypeIDs: inputs.manufacturingTypeIDs,
        transportBases: tradeTransportBases,
        packagedVolumes: volumes,
        typeNames: names,
        charactersWithOrders: Set(
          statuses.filter { $0.ordersSyncedAt != nil }.map(\.characterID)
        ),
        productionSaleQuantities: inputs.archiveMarketQuantities
      )
      let production = try await productionReconciliationInput(
        store: store, statuses: statuses, inputs: inputs)
      let contractItems = try await store.walletContractItems()
      // The matching is pure and walks the whole wallet history, so it runs
      // off the main thread; the result is applied here as before. The sale
      // list of the logbook reads the same data in the same pass.
      let (result, saleRecords) = await Task.detached(priority: .userInitiated) { [entries] in
        (
          TradeWalletReconciler.reconcile(
            entries: entries,
            transactions: transactions,
            journal: journal,
            orders: orders,
            context: context,
            production: production
          ),
          TradeSalesLedger.walletRecords(
            transactions: transactions,
            journal: journal,
            contractItems: contractItems,
            orders: orders,
            hubLocations: hubLocations,
            charactersWithOrders: context.charactersWithOrders
          )
        )
      }.value
      try await store.applyReconciliation(
        changedEntries: result.changedEntries,
        productionSales: result.productionSales,
        archiveUsage: ProductionSaleArchiveUsage(
          market: inputs.archiveMarketQuantities,
          journal: inputs.archiveJournalQuantities),
        orderUsages: result.orderUsages
      )
      tradeLogbookEntries = try await store.entries()
      if !result.salesPassSkipped {
        tradeUnassignedSales = result.unassignedSales
        productionUnassignedSales = result.unassignedProductionSales
      }
      let saleTypes = Set(saleRecords.compactMap(\.content.typeID))
      // Without a readable catalog the names stay unresolved, never invented.
      tradeSaleTypeNames = (try? await catalog.typeNames(ids: saleTypes)) ?? [:]
      tradeSalePlannerArchiveMarket = inputs.archiveMarketQuantities
      tradeSalePlannerArchiveJournal = inputs.archiveJournalQuantities
      tradeSalePlannerArchiveShares = inputs.archiveShares
      tradeWalletSaleRecords = saleRecords
      tradeUnresolvedPurchaseCount = result.unresolvedTypePurchases
      let storedProductionSales = try await store.productionJobSales()
      if !result.productionSales.isEmpty || !backfill.productionSales.isEmpty {
        productionJobSales = storedProductionSales
        productionSaleDataRevision &+= 1
        productionJobDataRevision &+= 1
      } else {
        // The sale list of the logbook shows the stored production
        // assignments even before the production overview was loaded.
        if productionJobSales != storedProductionSales {
          productionJobSales = storedProductionSales
        }
        if !result.orderUsages.isEmpty {
          // A usage from an open sell order changes the rows as well.
          productionJobDataRevision &+= 1
        }
      }
      tradeWalletError = nil
    } catch {
      tradeWalletError =
        "The wallet data could not be matched with the trade logbook. Existing entries were not changed."
    }
  }

  private func refreshMissingTradeTransportBases(
    hubLocations: [OpportunityHubRole: Int64]
  ) async {
    for mode in TradeMode.allCases
    where hubLocations[mode.sourceRole] != nil
      && hubLocations[mode.targetRole] != nil
      && tradeTransportBases[mode.route] == nil
    {
      await refreshTradeTransportBasis(for: mode.route)
    }
  }

  /// Production side of a matching run: the inflows from the job history
  /// with their effective usage, stored assignments, exclusions and the
  /// overview start. `.unavailable` with a hint while the job history cannot
  /// be read; logbook read errors are thrown.
  private func productionReconciliationInput(
    store: TradeLogbookStore,
    statuses: [TradeWalletSyncStatus],
    inputs: TradeReconciliationInputs
  ) async throws -> ProductionSaleReconciliationInput {
    let records: [IndustryJobHistoryRecord]
    do {
      records = try await openedIndustryJobHistoryStore().jobs()
    } catch {
      productionSalesPassIssue =
        "The industry jobs could not be read, so sales were not matched; purchases were imported. Sales are matched once the jobs can be read again."
      return .unavailable
    }
    productionSalesPassIssue = nil
    await ensureProductionOutputTable()
    let settings = try await store.productionJobSettings()
    let startDate = try await store.productionOverviewStartDate()
    return ProductionSaleReconciliationInput(
      startDate: startDate,
      inflows: ProductionSaleInflow.inflows(
        records: records,
        outputTable: productionStatisticsOutputTable,
        settings: settings,
        activePlanMaterialTypeIDs: inputs.manufacturingTypeIDs,
        startDate: startDate,
        now: .now),
      storedSales: try await store.productionJobSales(),
      exclusions: try await store.productionSaleExclusions(),
      archiveJournalQuantities: inputs.archiveJournalQuantities,
      contractItems: try await store.walletContractItems(),
      ownCharacters: Dictionary(
        statuses.map { ($0.characterID, $0.characterName) },
        uniquingKeysWith: { first, _ in first }),
      openSellOrders: OpenSellOrder.orders(from: inputs.openOrders)
    )
  }

  /// Station or structure of every hub the wallet matching uses: configured
  /// hubs with scan data and a known location. The order allocation of the
  /// overview uses the same map (SELL_ORDER_ZUORDNUNG_PLAN C1).
  func reconciliationHubLocations() -> [OpportunityHubRole: Int64] {
    var result: [OpportunityHubRole: Int64] = [:]
    for role in OpportunityHubRole.allCases where tradeDataRole(for: role) != nil {
      if let id = tradeLocation(for: role)?.locationID { result[role] = id }
    }
    return result
  }

  // MARK: Production overview from ESI jobs (PRODUKTIONSUEBERSICHT_ESI_PLAN P4)

  /// Loads the overview rows: job history and valuations of the shared
  /// chain, settings and sales from the logbook file, fees, logistics and
  /// planned prices of the target hubs. The rows are computed off the main
  /// thread. A load requested while one runs follows right after.
  func loadProductionJobOverview(context: ProductionJobOverviewContext) async {
    productionJobOverviewContext = context
    guard productionJobOverviewState != .loading else {
      productionJobOverviewReloadPending = true
      return
    }
    productionJobOverviewState = .loading
    defer {
      if productionJobOverviewReloadPending {
        productionJobOverviewReloadPending = false
        let next = productionJobOverviewContext ?? context
        Task { await self.loadProductionJobOverview(context: next) }
      }
    }
    if productionStatisticsState != .ready {
      await loadProductionStatistics()
    }
    guard productionStatisticsState == .ready else {
      productionJobOverviewState = .failed
      productionJobOverviewError =
        "The production overview could not read the industry jobs. Stored jobs were not changed."
      clearOpenSellOrderValues()
      return
    }
    let settings: [Int64: ProductionJobSettings]
    let sales: [ProductionJobSale]
    let exclusions: Set<ProductionSaleReference>
    let startDate: Date
    let logbookEntries: [TradeLogbookEntry]
    do {
      let store = try await openedTradeLogbookStore()
      settings = try await store.productionJobSettings()
      sales = try await store.productionJobSales()
      exclusions = try await store.productionSaleExclusions()
      startDate = try await store.productionOverviewStartDate()
      logbookEntries = try await store.entries()
    } catch {
      productionJobOverviewState = .failed
      productionJobOverviewError =
        "The production overview could not read its settings and sales from the trade logbook. Nothing was changed."
      clearOpenSellOrderValues()
      return
    }
    let now = Date()
    let records = productionStatisticsRecords
    let visible = ProductionJobOverview.visibleRecords(records, startDate: startDate, now: now)

    var hubs: [ProductionFacilityHub] = []
    var hubLocations: [OpportunityHubRole: Int64] = [:]
    var feeRates: [OpportunityHubRole: ProductionJobFeeRates] = [:]
    for role in OpportunityHubRole.allCases {
      guard let location = tradeLocation(for: role) else { continue }
      hubs.append(
        ProductionFacilityHub(
          role: role, locationID: location.locationID, solarSystemID: location.solarSystemID))
      if let id = location.locationID { hubLocations[role] = id }
      let fees = tradeHubFees(for: role)
      feeRates[role] = ProductionJobFeeRates(
        salesTaxRate: fees.salesTaxRate, brokerFeeRate: fees.brokerFeeRate)
    }
    let structures = productionBasis.structures.compactMap { structure in
      structure.structureID.map {
        ProductionFacilityStructure(
          structureID: $0, solarSystemID: structure.solarSystemID,
          solarSystemName: structure.solarSystemName)
      }
    }
    var places: [Int64: ProductionFacilityPlace] = [:]
    for record in visible {
      places[record.jobID] = ProductionFacilityResolver.resolve(
        facilityID: record.facilityID,
        storedSolarSystemID: record.solarSystemID,
        facilityName: record.facilityName,
        structures: structures,
        hubs: hubs)
    }
    // Names of known systems the configuration does not name (stored with
    // the job or of a hub station), once per session; an unresolved name
    // stays unknown.
    let unnamedSystems = Set(
      places.values.compactMap { $0.systemName == nil ? $0.solarSystemID : nil }
    ).subtracting(productionSystemNames.keys)
    if !unnamedSystems.isEmpty,
      let resolved = await UniverseNameService(esi: esi).names(for: unnamedSystems).value
    {
      productionSystemNames.merge(resolved) { _, new in new }
    }
    for (jobID, place) in places where place.systemName == nil {
      guard let systemID = place.solarSystemID, let name = productionSystemNames[systemID]
      else { continue }
      places[jobID] = ProductionFacilityPlace(
        solarSystemID: systemID, systemName: name, facilityName: place.facilityName,
        hubRoles: place.hubRoles, source: place.source,
        isConfiguredStructure: place.isConfiguredStructure)
    }
    var productTypes: [Int64: Int64] = [:]
    var units: [Int64: Int64] = [:]
    for record in visible {
      guard let kind = ProductionJobKind(esiActivityID: record.activityID),
        let typeID = ProductionJobOverview.productTypeID(of: record, kind: kind)
      else { continue }
      productTypes[record.jobID] = typeID
      units[record.jobID] = ProductionJobOverview.units(
        of: record, kind: kind, outputTable: productionStatisticsOutputTable)
    }
    let typeIDs = Set(productTypes.values)

    // Planned price: best sell of the session's hub scan, without a scan the
    // latest market stock point (owner decision 03.12.2026).
    let roles = hubs.map(\.role)
    let unscanned = roles.filter { tradeMarketState(for: $0)?.value == nil }
    let consumer = "production-job-overview"
    if !unscanned.isEmpty {
      await refreshMarketStockOverviews(for: unscanned, consumer: consumer)
    }
    var bestSellPrices: [OpportunityHubRole: [Int64: ProductionJobMarketPrice]] = [:]
    for role in roles {
      if let scan = tradeMarketState(for: role)?.value {
        for typeID in typeIDs {
          if let price = scan.pricesByType[typeID]?.bestSellPrice, price.isFinite, price > 0 {
            bestSellPrices[role, default: [:]][typeID] = ProductionJobMarketPrice(
              unitPrice: price, source: .hubScan, observedAt: scan.capturedAt)
          }
        }
      } else if let stock = marketStockOverview(for: role) {
        for typeID in typeIDs {
          if let price = stock.itemsByType[typeID]?.current.sell.bestPrice,
            price.isFinite, price > 0
          {
            bestSellPrices[role, default: [:]][typeID] = ProductionJobMarketPrice(
              unitPrice: price, source: .marketStockPoint, observedAt: stock.latestCapturedAt)
          }
        }
      }
    }
    if !unscanned.isEmpty { releaseMarketStockOverviews(consumer: consumer) }

    // Outbound transport per job and hub from the logistics settings.
    await refreshMissingTradeTransportBases(hubLocations: hubLocations)
    let volumes = (try? await catalog.packagedVolumes(typeIDs: typeIDs)) ?? [:]
    var logistics: [ProductionJobLogisticsKey: ProductionJobLogisticsEstimate] = [:]
    for record in visible {
      guard let typeID = productTypes[record.jobID], let place = places[record.jobID]
      else { continue }
      for role in roles {
        let manualPrice = settings[record.jobID]?.plannedUnitPrice.flatMap {
          $0.isFinite && $0 >= 0 ? $0 : nil
        }
        logistics[ProductionJobLogisticsKey(jobID: record.jobID, role: role)] =
          ProductionJobLogisticsEstimator.estimate(
            place: place,
            target: role,
            typeID: typeID,
            name: productionStatisticsNames[typeID],
            units: units[record.jobID],
            packagedVolumePerUnit: volumes[typeID],
            unitCollateral: manualPrice ?? bestSellPrices[role]?[typeID]?.unitPrice,
            transportBases: tradeTransportBases)
      }
    }
    // ME preset of the planner hammer for products without a known blueprint.
    let classifications = (try? await catalog.industryClassifications(typeIDs: typeIDs)) ?? [:]
    var presets: [Int64: Int] = [:]
    for (typeID, classification) in classifications {
      presets[typeID] = PlannerBuildEfficiencyPreset.resolve(
        activity: .manufacturing,
        metaGroupID: classification.metaGroupID,
        techLevel: classification.techLevel
      ).materialEfficiency
    }

    // Open sell orders over logbook and production rows, with the same hub
    // map as the matching (SELL_ORDER_ZUORDNUNG_PLAN C1, C3). Without any
    // usable order data the listed units stay unknown.
    let orderInputs = context.reconciliation.openOrders
    let orderStates = CharacterMarketOrderOverview.build(inputs: orderInputs, typeNames: [:])
      .characters
    let hasOrderData = orderStates.contains {
      switch $0.state {
      case .fresh, .partial, .stale: true
      case .forbidden, .unavailable: false
      }
    }
    let inflows = ProductionSaleInflow.inflows(
      records: records,
      outputTable: productionStatisticsOutputTable,
      settings: settings,
      activePlanMaterialTypeIDs: context.reconciliation.manufacturingTypeIDs,
      startDate: startDate,
      now: now)
    let allocation = OpenSellOrderAllocation.allocate(
      OpenSellOrderAllocationInput(
        orders: OpenSellOrder.orders(from: orderInputs),
        hubLocations: reconciliationHubLocations(),
        logbookEntries: logbookEntries,
        inflows: inflows,
        productionOpenUnits: ProductionSaleReconciliation.openUnits(
          inflows: inflows, storedSales: sales),
        productionStartDate: startDate))

    let input = ProductionJobOverviewInput(
      records: records,
      outputTable: productionStatisticsOutputTable,
      names: productionStatisticsNames,
      valuations: productionStatisticsValuations,
      provisionalValuations: productionProvisionalValuations,
      blueprintCopyCosts: productionStatisticsBlueprintCopyCosts,
      provisionalBlueprintCopyCosts: productionProvisionalCopyCosts,
      settings: settings,
      sales: sales,
      activePlanMaterialTypeIDs: context.reconciliation.manufacturingTypeIDs,
      places: places,
      feeRates: feeRates,
      bestSellPrices: bestSellPrices,
      logisticsEstimates: logistics,
      blueprintEfficiencies: context.blueprintEfficiencies,
      materialEfficiencyPresets: presets,
      listings: hasOrderData ? allocation.listingsByJob : nil,
      allianceContractFeeRate: publicContractFeeRate(for: .home),
      startDate: startDate,
      now: now)
    let rows = await Task.detached(priority: .userInitiated) {
      ProductionJobOverview.rows(input)
    }.value
    productionJobOverviewRows = rows
    productionOpenSellOrderAllocation = allocation
    productionOpenSellOrderProfits = CharacterMarketOrderProfit.evaluate(
      allocation, productionRows: rows, logbookEntries: logbookEntries, feeRates: feeRates)
    productionOpenOrderStates = orderStates
    productionJobSettings = settings
    productionJobSales = sales
    productionSaleExclusions = exclusions
    productionJobOverviewStartDate = startDate
    productionJobOverviewError = nil
    productionJobOverviewState = .ready
    productionJobOverviewRevision &+= 1
  }

  /// A failed load shows no order allocation of an earlier load.
  private func clearOpenSellOrderValues() {
    productionOpenSellOrderAllocation = .empty
    productionOpenSellOrderProfits = [:]
    productionOpenOrderStates = []
  }

  /// Values the jobs not delivered yet from the overview start on in memory
  /// at the start-day prices (plan C3: frozen only at delivery), once per UTC
  /// day: manufacturing and reactions like the frozen valuation, invention
  /// by its inputs, and the blueprint copy cost of manufacturing.
  func valueRunningProductionJobs(
    regionID: Int64?,
    blueprints: ProductionStatisticsBlueprintInventory
  ) async {
    guard productionStatisticsState == .ready, let regionID else { return }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    let now = Date()
    let day = calendar.startOfDay(for: now)
    if productionProvisionalDay != day {
      productionProvisionalValuations = [:]
      productionProvisionalCopyCosts = [:]
      productionProvisionalDay = day
    }
    let startDate =
      (try? await openedTradeLogbookStore().productionOverviewStartDate())
      ?? productionJobOverviewStartDate
    let running = ProductionJobOverview.visibleRecords(
      productionStatisticsRecords, startDate: startDate, now: now
    ).filter { ProductionJobStatus.resolve($0, now: now)?.isDelivered == false }
    guard !running.isEmpty else { return }
    let table = productionStatisticsOutputTable
    let manufacturing = running.filter {
      productionProvisionalValuations[$0.jobID] == nil
        && !ProductionJobValuator.priceTypeIDs(for: $0, outputTable: table).isEmpty
    }
    if !manufacturing.isEmpty,
      let computed = await computeProductionJobValuations(
        manufacturing,
        regionID: regionID,
        blueprintMaterialEfficiency: blueprints.materialEfficiency,
        knownValuations: productionStatisticsValuations
          .filter { $0.value.ruleVersion == ProductionJobValuator.ruleVersion }
          .merging(productionProvisionalValuations) { frozen, _ in frozen },
        reportsProgress: false)
    {
      for valuation in computed.valuations {
        productionProvisionalValuations[valuation.jobID] = valuation
      }
    }
    let inventions = running.filter {
      ProductionJobKind(esiActivityID: $0.activityID) == .invention
        && productionProvisionalValuations[$0.jobID] == nil
    }
    for valuation in await computeInventionValuations(inventions, regionID: regionID) ?? [] {
      productionProvisionalValuations[valuation.jobID] = valuation
    }
    let copies = running.filter {
      ProductionJobKind(esiActivityID: $0.activityID) == .manufacturing
        && productionProvisionalCopyCosts[$0.jobID] == nil
    }
    if !copies.isEmpty {
      let computed = await computeBlueprintCopyCosts(
        copies,
        blueprintKinds: blueprints.kinds,
        blueprintEfficiencies: blueprints.efficiencies,
        blueprintTypes: blueprints.types,
        capabilities: blueprints.capabilities)
      for cost in computed.costs { productionProvisionalCopyCosts[cost.jobID] = cost }
    }
  }

  /// Freezes the material value of delivered invention jobs from the
  /// overview start on (plan C3); part of the shared valuation chain. Jobs
  /// whose prices could not be loaded are valued again next time.
  func valueProductionInventionJobs(regionID: Int64?) async {
    guard productionStatisticsState == .ready, let regionID else { return }
    let startDate =
      (try? await openedTradeLogbookStore().productionOverviewStartDate())
      ?? productionJobOverviewStartDate
    let pending = productionStatisticsRecords.filter { record in
      record.status == ProductionStatistics.countedStatus
        && ProductionJobKind(esiActivityID: record.activityID) == .invention
        && ProductionJobUsageSuggester.startDate(of: record) >= startDate
        && (productionStatisticsValuations[record.jobID]?.ruleVersion ?? 0)
          < ProductionJobValuator.ruleVersion
    }
    guard !pending.isEmpty,
      let valuations = await computeInventionValuations(pending, regionID: regionID),
      !valuations.isEmpty
    else { return }
    do {
      let store = try await openedIndustryJobHistoryStore()
      try await store.recordValuations(valuations)
      productionStatisticsValuations = try await store.valuations()
      productionStatisticsDataRevision &+= 1
    } catch {
      productionStatisticsValuationIssue =
        "The valuations could not be stored. Stored jobs were not changed."
    }
  }

  /// Invention inputs per attempt of the source blueprint (SDE) at the
  /// 30-day prices of the job's start day; `nil` when the prices could not
  /// be loaded.
  private func computeInventionValuations(
    _ records: [IndustryJobHistoryRecord],
    regionID: Int64
  ) async -> [IndustryJobValuation]? {
    guard !records.isEmpty else { return [] }
    var materials: [Int64: [Int64: Int64]] = [:]
    for blueprintTypeID in Set(records.map(\.blueprintTypeID)) {
      guard
        let activity = (try? await catalog.blueprintScienceActivities(
          blueprintTypeID: blueprintTypeID))?.first(where: { $0.kind == .invention })
      else { continue }
      var perAttempt: [Int64: Int64] = [:]
      for material in activity.materials {
        perAttempt[material.typeID, default: 0] += material.quantity
      }
      materials[blueprintTypeID] = perAttempt
    }
    let typeIDs = Set(materials.values.flatMap(\.keys))
    guard !typeIDs.isEmpty else { return [] }
    guard
      let snapshot = try? await JitaMarketService(esi: esi).dailyPriceHistory(
        typeIDs: typeIDs, regionID: regionID)
    else { return nil }
    let now = Date()
    return records.compactMap { record in
      materials[record.blueprintTypeID].flatMap {
        ProductionJobValuator.inventionValuation(
          record: record, materialsPerAttempt: $0, prices: snapshot, valuedAt: now)
      }
    }
  }

  // MARK: Changes of the production overview (P4); each runs a matching

  /// Usage of many jobs in one transaction (bulk assignment like the
  /// logbook); `nil` restores the suggestion.
  func setProductionJobUsage(
    _ usage: ProductionJobUsage?,
    jobIDs: [Int64],
    context: ProductionJobOverviewContext
  ) async {
    await changeProductionJobOverview(context: context) { store in
      try await store.setProductionJobUsage(usage, jobIDs: jobIDs)
    }
  }

  /// „Vorschlag wiederherstellen“: deletes the manual usage.
  func restoreProductionJobSuggestion(
    jobIDs: [Int64],
    context: ProductionJobOverviewContext
  ) async {
    await setProductionJobUsage(nil, jobIDs: jobIDs, context: context)
  }

  func setProductionJobPlannedUnitPrice(
    _ price: Double?,
    jobID: Int64,
    context: ProductionJobOverviewContext
  ) async {
    await changeProductionJobOverview(context: context) { store in
      try await store.setProductionJobPlannedUnitPrice(price, jobID: jobID)
    }
  }

  func setProductionJobLogisticsCost(
    _ cost: Double?,
    jobID: Int64,
    context: ProductionJobOverviewContext
  ) async {
    await changeProductionJobOverview(context: context) { store in
      try await store.setProductionJobLogisticsCost(cost, jobID: jobID)
    }
  }

  func setProductionJobAllianceFeeRate(
    _ rate: Double?,
    jobID: Int64,
    context: ProductionJobOverviewContext
  ) async {
    await changeProductionJobOverview(context: context) { store in
      try await store.setProductionJobAllianceFeeRate(rate, jobID: jobID)
    }
  }

  /// Assigns a sale of „Nicht zugeordnete Verkäufe“ by hand to a row.
  func assignProductionSale(
    _ sale: ProductionUnassignedSale,
    toJobID jobID: Int64,
    quantity: Int64? = nil,
    context: ProductionJobOverviewContext
  ) async {
    guard let row = productionJobOverviewRows.first(where: { $0.jobID == jobID }),
      let assigned = ProductionSaleAssigner.assign(
        sale,
        to: ProductionSaleInflow(row: row),
        openUnits: row.openUnits ?? 0,
        quantity: quantity,
        fees: Dictionary(
          uniqueKeysWithValues: OpportunityHubRole.allCases.map { ($0, tradeHubFees(for: $0)) }))
    else {
      productionJobOverviewChangeError =
        "This sale cannot be assigned to the chosen production. Nothing was changed."
      return
    }
    let archive = ProductionSaleArchiveUsage(
      market: context.reconciliation.archiveMarketQuantities,
      journal: context.reconciliation.archiveJournalQuantities)
    await changeProductionJobOverview(context: context) { store in
      try await store.saveManualProductionSale(assigned, archiveUsage: archive)
    }
  }

  /// „Manueller Verkauf“: a sale without a wallet booking, entered by hand
  /// for one row (quantity and price per unit).
  func addManualProductionSale(
    jobID: Int64,
    soldAt: Date,
    quantity: Int64,
    unitPrice: Double,
    context: ProductionJobOverviewContext
  ) async {
    let sale = ProductionJobSale(
      jobID: jobID,
      source: .manual,
      soldAt: soldAt,
      quantity: quantity,
      grossAmount: unitPrice * Double(quantity),
      assignment: .manual)
    guard quantity > 0, unitPrice.isFinite, unitPrice >= 0, sale.isValid else {
      productionJobOverviewChangeError =
        "This sale cannot be assigned to the chosen production. Nothing was changed."
      return
    }
    await changeProductionJobOverview(context: context) { store in
      try await store.saveManualProductionSale(sale, archiveUsage: ProductionSaleArchiveUsage())
    }
  }

  /// „Lösen“: removes an assignment; its wallet booking takes part in no
  /// automatic assignment any more (owner decision 04.12.2026).
  func releaseProductionSale(id: UUID, context: ProductionJobOverviewContext) async {
    await changeProductionJobOverview(context: context) { store in
      try await store.releaseProductionSale(id: id)
    }
  }

  /// „Keine Produktion“: excludes a wallet booking without assigning it.
  func excludeProductionSale(
    _ reference: ProductionSaleReference,
    context: ProductionJobOverviewContext
  ) async {
    await changeProductionJobOverview(context: context) { store in
      try await store.excludeFromProductionAssignment(reference)
    }
  }

  /// `nil` restores the default (20.11.2026).
  func setProductionOverviewStartDate(
    _ date: Date?,
    context: ProductionJobOverviewContext
  ) async {
    await changeProductionJobOverview(context: context) { store in
      try await store.setProductionOverviewStartDate(date)
    }
  }

  /// Stores one change, then matches the wallet again and reloads the rows.
  /// A rejected change keeps everything as it was and shows a hint.
  private func changeProductionJobOverview(
    context: ProductionJobOverviewContext,
    _ change: (TradeLogbookStore) async throws -> Void
  ) async {
    do {
      let store = try await openedTradeLogbookStore()
      try await change(store)
      productionJobOverviewChangeError = nil
    } catch {
      productionJobOverviewChangeError =
        "The change could not be stored. Nothing was changed."
      return
    }
    await reconcileTradeLogbook(inputs: context.reconciliation)
    await loadProductionJobOverview(context: context)
  }

  /// Assigns the rest of an unassigned sale to one entry, as far as both
  /// still have units.
  func assignTradeSale(_ sale: TradeUnassignedSale, to entryID: UUID) async {
    guard let entry = tradeLogbookEntries.first(where: { $0.id == entryID }),
      let updated = TradeWalletReconciler.assign(sale, to: entry)
    else { return }
    guard await saveTradeLogbookEntry(updated) else { return }
    tradeUnassignedSales = tradeUnassignedSales.compactMap { current in
      guard current.link == sale.link else { return current }
      let assigned = updated.sales.filter { $0.walletLink == sale.link }
        .reduce(0) { $0 + $1.quantity }
        - entry.sales.filter { $0.walletLink == sale.link }
        .reduce(0) { $0 + $1.quantity }
      let remaining = current.remainingQuantity - assigned
      guard remaining > 0 else { return nil }
      return TradeUnassignedSale(
        link: current.link,
        date: current.date,
        typeID: current.typeID,
        remainingQuantity: remaining,
        totalQuantity: current.totalQuantity,
        unitPrice: current.unitPrice,
        locationID: current.locationID,
        hubRoles: current.hubRoles,
        kind: current.kind,
        kindSource: current.kindSource,
        salesTaxPaid: current.salesTaxPaid
      )
    }
  }

  /// Saves one entry; returns false and keeps the stored data on failure.
  @discardableResult
  func saveTradeLogbookEntry(_ entry: TradeLogbookEntry) async -> Bool {
    if tradeLogbookStore == nil { await loadTradeLogbook() }
    guard let tradeLogbookStore else { return false }
    var updated = entry
    updated.updatedAt = .now
    do {
      try await tradeLogbookStore.save(updated)
      tradeLogbookEntries = try await tradeLogbookStore.entries()
      tradeLogbookError = nil
      return true
    } catch is TradeLogbookValidationError {
      tradeLogbookError =
        "The logbook entry is incomplete or inconsistent and was not saved."
      return false
    } catch {
      tradeLogbookError =
        "The logbook entry could not be saved. Existing entries were not changed."
      return false
    }
  }

  /// Sets one usage for the given entries in a single transaction (bulk
  /// assignment in the logbook table). Returns the number of changed
  /// entries, or nil when nothing was saved and the stored data stays.
  @discardableResult
  func setTradeLogbookUsage(
    _ usage: TradeLogbookUsage,
    forEntryIDs ids: Set<UUID>
  ) async -> Int? {
    if tradeLogbookStore == nil { await loadTradeLogbook() }
    guard let tradeLogbookStore else { return nil }
    var names: [OpportunityHubRole: String] = [:]
    for role in OpportunityHubRole.allCases {
      names[role] = tradeLocation(for: role)?.name
    }
    let now = Date.now
    let changed = TradeLogbookEntry.applyingUsage(
      usage,
      to: tradeLogbookEntries.filter { ids.contains($0.id) },
      targetLocationNames: names
    ).map { entry in
      var updated = entry
      updated.updatedAt = now
      return updated
    }
    guard !changed.isEmpty else { return 0 }
    do {
      try await tradeLogbookStore.save(changed)
      tradeLogbookEntries = try await tradeLogbookStore.entries()
      tradeLogbookError = nil
      return changed.count
    } catch {
      tradeLogbookError =
        "The usage could not be changed. Existing entries were not changed."
      return nil
    }
  }

  func deleteTradeLogbookEntry(id: UUID) async {
    guard let tradeLogbookStore else { return }
    do {
      try await tradeLogbookStore.delete(entryID: id)
      tradeLogbookEntries = try await tradeLogbookStore.entries()
      tradeLogbookError = nil
    } catch {
      tradeLogbookError =
        "The logbook entry could not be deleted. Existing entries were not changed."
    }
  }

  /// Item search for manual logbook entries.
  func tradeSearchItemTypes(matching query: String) async -> [ItemTypeSearchResult] {
    (try? await catalog.searchItemTypes(matching: query)) ?? []
  }
}

struct TradeVolumeHistoryProgress: Equatable, Sendable {
  let completed: Int
  let total: Int
}

// MARK: Market stock history (MARKTBESTAND_PLAN P3)

extension RuntimeState {
  var marketStockHistoryURL: URL {
    dataRoot
      .appendingPathComponent("market", isDirectory: true)
      .appendingPathComponent("market-stock-history.sqlite")
  }

  private func openedMarketStockStore() async throws -> MarketStockHistoryStore {
    if let marketStockStore { return marketStockStore }
    let store = try await MarketStockHistoryStore.open(url: marketStockHistoryURL)
    marketStockStore = store
    return store
  }

  /// Latest stored point per configured hub, shown before the first scan of
  /// this run.
  func loadMarketStockStatus() async {
    do {
      let store = try await openedMarketStockStore()
      var latest: [OpportunityHubRole: Date] = [:]
      for role in OpportunityHubRole.allCases {
        guard let locationID = tradeLocation(for: role)?.locationID else {
          continue
        }
        latest[role] = try await store.latestPointCapturedAt(
          role: role,
          locationID: locationID
        )
      }
      marketStockLatestPointAt = latest
      marketStockError = nil
    } catch is CancellationError {
      return
    } catch {
      marketStockError =
        "The market stock history could not be opened. Hub scans continue without new stock points."
    }
  }

  /// Turns one complete exact-hub order book into a stock point (C1/C2)
  /// and stores it. The calculation runs off the main actor (C7); a failure
  /// never interrupts the hub scan. No ESI request is made here (C6).
  func recordMarketStock(
    _ market: MarketOrderSnapshot,
    role: OpportunityHubRole,
    trigger: MarketStockTrigger
  ) async {
    let clock = ContinuousClock()
    let started = clock.now
    let before = PerformanceLog.memoryFootprint()
    let observeTask = Task.detached(priority: .utility) {
      MarketStockHistoryCalculator.observe(market)
    }
    guard let observation = await observeTask.value else {
      PerformanceLog.event(
        "market-stock",
        "role=\(role.rawValue) skipped=incomplete-order-book "
          + "state=\(market.state.rawValue)"
      )
      return
    }
    let observed = clock.now
    do {
      let store = try await openedMarketStockStore()
      let outcome = try await store.record(observation, role: role, trigger: trigger)
      let recorded = clock.now
      let compaction = try await store.compactIfDue(now: .now)
      let compacted = clock.now
      if case .recorded = outcome {
        marketStockLatestPointAt[role] = observation.point.capturedAt
        if !marketStockOverviewConsumers.isEmpty, marketStockOverviews[role] != nil {
          await loadMarketStockOverview(dataRole: role)
        }
      }
      marketStockError = nil
      let after = PerformanceLog.memoryFootprint()
      PerformanceLog.event(
        "market-stock",
        "role=\(role.rawValue) trigger=\(trigger.rawValue) "
          + "outcome=\(Self.marketStockOutcomeText(outcome)) "
          + "items=\(observation.point.itemsByType.count) "
          + "orders=\(observation.baseline.entries.count) "
          + "observe=\(observed - started) record=\(recorded - observed) "
          + "compaction=\(compacted - recorded) "
          + "removed=\(compaction.removedPoints)p/\(compaction.removedDays)d "
          + "footprint=\(before?.current ?? -1)->\(after?.current ?? -1) "
          + "peak=\(after?.peak ?? -1) "
          + "fileBytes=\(Self.marketStockFileBytes(marketStockHistoryURL))"
      )
    } catch is CancellationError {
      return
    } catch {
      marketStockError =
        "A market stock point could not be stored. The earlier history was kept."
      PerformanceLog.event("market-stock", "role=\(role.rawValue) failed=store")
    }
  }

  /// The stock overview whose hub data applies to `role` (a hub at the Main
  /// or Home Hub's location uses that hub's history).
  func marketStockOverview(
    for role: OpportunityHubRole
  ) -> MarketStockHubOverview? {
    guard let dataRole = tradeDataRole(for: role),
      let overview = marketStockOverviews[dataRole],
      overview.locationID == tradeLocation(for: dataRole)?.locationID
    else { return nil }
    return overview
  }

  /// Loads the overviews a view needs; unchanged history on the same UTC
  /// day is not read again.
  func refreshMarketStockOverviews(
    for roles: [OpportunityHubRole],
    consumer: String
  ) async {
    marketStockOverviewConsumers.insert(consumer)
    for dataRole in Set(roles.compactMap { tradeDataRole(for: $0) }) {
      await loadMarketStockOverview(dataRole: dataRole)
    }
  }

  /// Releases the overviews when the last showing view disappears, so no
  /// view data stays in memory (P4).
  func releaseMarketStockOverviews(consumer: String) {
    marketStockOverviewConsumers.remove(consumer)
    guard marketStockOverviewConsumers.isEmpty else { return }
    marketStockOverviews = [:]
    marketStockOverviewKeys = [:]
  }

  /// Hubs with their own stock history (a hub at another hub's place uses
  /// that hub's history and is not listed separately).
  var marketStockHubRoles: [OpportunityHubRole] {
    OpportunityHubRole.allCases.filter {
      tradeDataRole(for: $0) == $0 && tradeLocation(for: $0)?.locationID != nil
    }
  }

  /// SDE names for the Market stock view; unresolved IDs stay absent.
  func marketStockTypeNames(ids: Set<Int64>) async -> [Int64: String] {
    (try? await catalog.typeNames(ids: ids)) ?? [:]
  }

  private func loadMarketStockOverview(dataRole: OpportunityHubRole) async {
    guard let locationID = tradeLocation(for: dataRole)?.locationID else {
      marketStockOverviews[dataRole] = nil
      return
    }
    let now = Date()
    let key =
      "\(locationID)|\(MarketStockHistoryStore.utcDay(containing: now))|"
      + "\(marketStockLatestPointAt[dataRole]?.timeIntervalSince1970 ?? 0)"
    guard marketStockOverviewKeys[dataRole] != key else { return }
    do {
      let store = try await openedMarketStockStore()
      let overview = try await store.hubOverview(
        role: dataRole,
        locationID: locationID,
        windows: MarketHistoryWindow.allCases.map(\.days),
        now: now
      )
      guard !marketStockOverviewConsumers.isEmpty else { return }
      marketStockOverviews[dataRole] = overview
      marketStockOverviewKeys[dataRole] = key
    } catch is CancellationError {
      return
    } catch {
      marketStockError =
        "The market stock history could not be read. Stock values in Trade stay unavailable."
    }
  }

  /// History of one item at every configured hub for the item detail (P6):
  /// 30 daily values and the single points of the last 7 days. A hub at the
  /// Main or Home Hub's location is shown once, under the hub whose data it
  /// uses.
  func marketStockItemHistory(typeID: Int64) async -> [MarketStockItemHubHistory] {
    let now = Date()
    var result: [MarketStockItemHubHistory] = []
    var seen = Set<OpportunityHubRole>()
    for role in OpportunityHubRole.allCases {
      guard let dataRole = tradeDataRole(for: role), seen.insert(dataRole).inserted,
        let locationID = tradeLocation(for: dataRole)?.locationID
      else { continue }
      do {
        let store = try await openedMarketStockStore()
        let days = try await store.itemDays(
          role: dataRole, locationID: locationID, typeID: typeID, days: 30, now: now)
        let points = try await store.itemPoints(
          role: dataRole, locationID: locationID, typeID: typeID, days: 7, now: now)
        result.append(
          MarketStockItemHubHistory(
            role: dataRole,
            sharedRoles: OpportunityHubRole.allCases.filter {
              $0 != dataRole && tradeDataRole(for: $0) == dataRole
            },
            days: days,
            points: points
          )
        )
      } catch is CancellationError {
        return result
      } catch {
        marketStockError =
          "The market stock history could not be read. Stock values in Trade stay unavailable."
      }
    }
    return result
  }

  private static func marketStockOutcomeText(
    _ outcome: MarketStockRecordOutcome
  ) -> String {
    switch outcome {
    case .recorded(_, .compared): "recorded"
    case .recorded(_, .unavailable(let reason)): "recorded-delta-\(reason.rawValue)"
    case .skippedTooClose: "skipped-too-close"
    case .skippedOutOfOrder: "skipped-out-of-order"
    }
  }

  private static func marketStockFileBytes(_ url: URL) -> Int64 {
    ["", "-wal"].reduce(0) { total, suffix in
      let size =
        (try? FileManager.default.attributesOfItem(atPath: url.path + suffix)[.size]
          as? NSNumber)?.int64Value ?? 0
      return total + size
    }
  }

  /// Plans the next fixed term (06:00/13:00 local, C5). Paused automatic
  /// Main-Hub updates pause the terms too (owner decision 29.10.2026).
  func scheduleMarketStockTerms(after delay: TimeInterval? = nil) {
    marketStockSchedulerTask?.cancel()
    marketStockSchedulerTask = nil
    guard startsBackgroundServices,
      areStartupAutomaticScansReleased,
      mainHubMarketAutomaticUpdatesEnabled,
      preparedMainHubMarketIdentity != nil
    else {
      marketStockNextTermAt = nil
      isMarketStockWaitingForESI = false
      return
    }
    let now = Date()
    let wakeAt: Date
    if let delay {
      wakeAt = now.addingTimeInterval(delay)
    } else {
      switch MarketStockSchedule.decision(
        now: now,
        lastSuccessfulScanAt: matchingMainHubLastObservedAt,
        lastAttemptedTerm: marketStockLastAttemptedTerm
      ) {
      case .wait(let until):
        wakeAt = until
        marketStockNextTermAt = until
        isMarketStockWaitingForESI = false
      case .run(let term):
        // A missed term runs once, after the startup scans had their turn.
        wakeAt = now.addingTimeInterval(
          ManufacturingOpportunityAutomaticRefreshPolicy.startupDelay + 5
        )
        marketStockNextTermAt = term
      }
    }
    marketStockSchedulerTask = Task(priority: .utility) { [weak self] in
      do {
        try await Task.sleep(for: .seconds(max(0, wakeAt.timeIntervalSinceNow)))
      } catch {
        return
      }
      guard let self else { return }
      self.marketStockSchedulerTask = nil
      await self.runMarketStockTermIfDue()
    }
  }

  /// Starts the normal joint hub scan as automatic work when a term is due.
  /// It waits for downtime, ESI problems, running scans and Planner work,
  /// and never makes requests of its own (C6).
  private func runMarketStockTermIfDue() async {
    guard mainHubMarketAutomaticUpdatesEnabled else {
      scheduleMarketStockTerms()
      return
    }
    guard
      case .run(let term) = MarketStockSchedule.decision(
        now: .now,
        lastSuccessfulScanAt: matchingMainHubLastObservedAt,
        lastAttemptedTerm: marketStockLastAttemptedTerm
      )
    else {
      scheduleMarketStockTerms()
      return
    }
    await refreshEVEOnlineServiceStatus()
    if let until = MarketStockSchedule.serviceDelay(
      now: .now,
      status: eveOnlineServiceStatus
    ) {
      isMarketStockWaitingForESI = true
      marketStockNextTermAt = until
      scheduleMarketStockTerms(after: max(60, until.timeIntervalSinceNow))
      return
    }
    isMarketStockWaitingForESI = false
    if let availableAt = hubScanAvailableAt, availableAt > Date() {
      scheduleMarketStockTerms(after: availableAt.timeIntervalSinceNow + 1)
      return
    }
    // A running scan satisfies the term once it succeeds; look again later.
    guard !isAnalyzingManufacturingOpportunities,
      mainHubMarketAutomaticScanTask == nil,
      interactivePlannerWorkCoordinator.beginAutomaticWork(.mainHubMarket)
    else {
      scheduleMarketStockTerms(after: 60)
      return
    }
    marketStockLastAttemptedTerm = term
    marketStockNextTermAt = nil
    startAutomaticJointHubScan(trigger: .scheduled)
  }

  /// Menu bar button "Fetch market stock now" (P4): the same joint hub scan
  /// as automatic work, without waiting for a term (C6). Ignored while a
  /// scan or Planner work is running.
  func requestMarketStockScanNow() {
    guard startsBackgroundServices,
      areStartupAutomaticScansReleased,
      marketStockScanAvailableAt == nil,
      !isAnalyzingManufacturingOpportunities,
      mainHubMarketAutomaticScanTask == nil,
      interactivePlannerWorkCoordinator.beginAutomaticWork(.mainHubMarket)
    else { return }
    startAutomaticJointHubScan(trigger: .manualScan)
  }

  /// Whether a hub scan would reload order books before `Expires`.
  var isHubScanBlockedByESICache: Bool {
    hubScanAvailableAt.map { $0 > Date() } ?? false
  }

  /// Explanation for a disabled hub-scan button, or `nil` while it may run.
  var hubScanBlockedText: String? {
    guard let availableAt = hubScanAvailableAt, availableAt > Date() else {
      return nil
    }
    return AppLocalization.format(
      "The order books of the last hub scan are still inside ESI's cache time. CCP asks not to request them again before it ends; a new scan is possible from %@.",
      availableAt.formatted(date: .omitted, time: .standard)
    )
  }

  /// When "Fetch market stock now" may run again (owner request 29.10.2026):
  /// only once the order books have expired (C6) and a new point would be
  /// stored for at least one configured hub, i.e. 30 minutes after its last
  /// point. `nil` means now.
  var marketStockScanAvailableAt: Date? {
    let now = Date()
    let storable = Self.marketStockStorableAt(
      latestPoints: OpportunityHubRole.allCases.compactMap { role in
        tradeDataRole(for: role) == role && tradeLocation(for: role)?.locationID != nil
          ? .some(marketStockLatestPointAt[role]) : nil
      }
    )
    let earliest = [storable, hubScanAvailableAt].compactMap { $0 }.max()
    return earliest.flatMap { $0 > now ? $0 : nil }
  }

  /// The earliest time a new point is stored for at least one hub; `nil`
  /// when a hub has no point yet or no hub is configured.
  nonisolated static func marketStockStorableAt(latestPoints: [Date?]) -> Date? {
    guard !latestPoints.isEmpty, !latestPoints.contains(where: { $0 == nil })
    else { return nil }
    return latestPoints.compactMap { $0 }
      .map { $0.addingTimeInterval(MarketStockHistoryStore.minimumPointSpacing) }
      .min()
  }

  /// Reads the latest `Expires` of the catalog-wide order-book pages (not the
  /// per-item Planner requests) and clears the block once it has passed.
  func updateHubScanAvailability() {
    hubScanAvailabilityTask?.cancel()
    hubScanAvailabilityTask = nil
    let availableAt = measuringESITransport.latestExpiry(
      matching: Self.isHubOrderBookURL
    )
    hubScanAvailableAt = availableAt
    guard let availableAt else { return }
    hubScanAvailabilityTask = Task { [weak self] in
      do {
        try await Task.sleep(for: .seconds(max(0, availableAt.timeIntervalSinceNow) + 1))
      } catch {
        return
      }
      guard let self else { return }
      self.hubScanAvailabilityTask = nil
      self.updateHubScanAvailability()
    }
  }

  /// Catalog-wide regional order-book pages; the hub scan drops them from
  /// the response cache, so a repeat before `Expires` would reach ESI.
  nonisolated static func isHubOrderBookURL(_ url: URL) -> Bool {
    guard MeasuringESITransport.routeFamily(of: url) == "/markets/{id}/orders/"
    else { return false }
    let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    return !items.contains { $0.name == "type_id" }
  }

  /// Runs the normal joint Main-, Home- and Coalition-Hub scan as automatic
  /// work; the caller has begun the automatic work slot.
  private func startAutomaticJointHubScan(trigger: MarketStockTrigger) {
    mainHubMarketAutomationTask?.cancel()
    mainHubMarketAutomationTask = nil
    mainHubMarketNextAutomaticRunAt = nil
    isAutomaticallyRefreshingMainHubMarket = true
    mainHubMarketAutomaticScanTask = Task(priority: .utility) { [weak self] in
      guard let self else { return }
      await self.analyzeManufacturingOpportunities(
        settings:
          self.manufacturingOpportunityAnalysis?.settings
          ?? ManufacturingOpportunitySettings(),
        isAutomatic: true,
        stockTrigger: trigger
      )
      self.finishAutomaticMainHubMarketScan()
      self.scheduleMarketStockTerms()
    }
  }

  /// After a wake the latest missed or failed term may run once more.
  private func startMarketStockWakeObservation() {
    guard startsBackgroundServices, marketStockWakeTask == nil else { return }
    marketStockWakeTask = Task { [weak self] in
      // Void stream instead of `notifications(named:)`: `Notification` is not
      // Sendable, which Swift 6.1 (CI) rejects at the iterator boundary.
      let center = NSWorkspace.shared.notificationCenter
      let (wakes, continuation) = AsyncStream<Void>.makeStream()
      let observer = center.addObserver(
        forName: NSWorkspace.didWakeNotification,
        object: nil,
        queue: nil
      ) { _ in continuation.yield() }
      defer { center.removeObserver(observer) }
      for await _ in wakes {
        guard let self else { return }
        self.marketStockLastAttemptedTerm = nil
        self.scheduleMarketStockTerms()
      }
    }
  }
}


/// One hub's history of an item (MARKTBESTAND_PLAN P6).
struct MarketStockItemHubHistory: Identifiable, Equatable, Sendable {
  var id: OpportunityHubRole { role }
  let role: OpportunityHubRole
  /// Other roles configured at the same place, shown with this hub.
  let sharedRoles: [OpportunityHubRole]
  let days: [MarketStockDailyEntry]
  let points: [MarketStockPointEntry]
}
