import EVENexusCore
import SwiftData
import SwiftUI

/// Inputs of a wallet matching run that live in the SwiftData store
/// (PRODUKTIONSUEBERSICHT_ESI_PLAN P4): materials of the active Planner plans
/// (their purchases are not trade, and they suggest „Weiterproduktion“), the
/// units the planner archive receipts already use and the stored open orders
/// of the characters (SELL_ORDER_ZUORDNUNG_PLAN O4).
struct TradeReconciliationInputs: Sendable {
  var manufacturingTypeIDs: Set<Int64>
  var archiveMarketQuantities: [TradeWalletLink: Int64] = [:]
  var archiveJournalQuantities: [TradeWalletJournalLink: Int64] = [:]
  /// Shares of wallet sales the planner archive took, with the frozen cost
  /// per unit, for the net profit of the logbook's sale list.
  var archiveShares = TradeSaleArchiveShares()
  /// Open orders of every connected character with their state.
  var openOrders: [CharacterMarketOrderInput] = []

  /// The bundle every caller of the matching uses: after the sync, in the
  /// logbook and in the production overview.
  @MainActor
  static func load(from modelContext: ModelContext) -> Self {
    let archive = ProductionSaleReceipts.walletSaleUsage(in: modelContext)
    return Self(
      manufacturingTypeIDs: TradePlannerMaterials.typeIDs(in: modelContext),
      archiveMarketQuantities: archive.market,
      archiveJournalQuantities: archive.journal,
      archiveShares: archive.shares,
      openOrders: StoredOpenOrders.inputs(in: modelContext))
  }
}

/// SwiftData inputs of the production overview from ESI jobs.
struct ProductionJobOverviewContext: Sendable {
  var reconciliation: TradeReconciliationInputs
  /// Blueprint item ID → ME/TE in the character snapshots.
  var blueprintEfficiencies: [Int64: ProductionJobBlueprintEfficiency] = [:]

  @MainActor
  static func load(
    from modelContext: ModelContext,
    blueprints: ProductionStatisticsBlueprintInventory? = nil
  ) -> Self {
    let inventory = blueprints ?? ProductionStatisticsBlueprintInventory.load(from: modelContext)
    var efficiencies: [Int64: ProductionJobBlueprintEfficiency] = [:]
    for (itemID, materialEfficiency) in inventory.materialEfficiency {
      efficiencies[itemID] = ProductionJobBlueprintEfficiency(
        materialEfficiency: materialEfficiency,
        timeEfficiency: inventory.timeEfficiency[itemID] ?? 0)
    }
    return Self(
      reconciliation: .load(from: modelContext),
      blueprintEfficiencies: efficiencies)
  }
}

/// Shared refresh of the industry job data (P4), taken out of the
/// production statistics: job history (taking over the stored job snapshots
/// of the characters), then the shared valuation chain. Statistics and
/// overview start the same chain.
@MainActor
struct ProductionJobDataRefresh {
  let runtime: RuntimeState
  let modelContext: ModelContext

  /// - Parameter beforeValuation: work between loading and valuing (the
  ///   statistics' value column prices).
  /// - Returns: the blueprint inventory the chain used.
  @discardableResult
  func run(
    takeOverStoredSnapshots: Bool,
    beforeValuation: () async -> Void = {}
  ) async -> ProductionStatisticsBlueprintInventory {
    let snapshots =
      takeOverStoredSnapshots ? ProductionStatisticsStoredSnapshot.load(from: modelContext) : []
    await runtime.loadProductionStatistics(storedSnapshots: snapshots)
    await beforeValuation()
    let blueprints = ProductionStatisticsBlueprintInventory.load(from: modelContext)
    let regionID = runtime.tradeLocation(for: .main)?.regionID
    // Blueprint copy costs first: own intermediate products need them before
    // a job that used them can be valued at own production costs.
    await runtime.valueProductionStatisticsBlueprintCopies(
      blueprintKinds: blueprints.kinds,
      blueprintEfficiencies: blueprints.efficiencies,
      blueprintTypes: blueprints.types,
      capabilities: blueprints.capabilities)
    await runtime.valueProductionStatisticsJobs(
      regionID: regionID,
      blueprintMaterialEfficiency: blueprints.materialEfficiency
    )
    await runtime.valueProductionInventionJobs(regionID: regionID)
    return blueprints
  }

  /// The whole refresh of the production overview: context from SwiftData
  /// (with the stored open orders), the wallet matching, the rows from the
  /// stored data, then the shared valuation chain. The overview and the
  /// market orders use it (SELL_ORDER_ZUORDNUNG_PLAN O4).
  /// - Parameter contextLoaded: called with the loaded context before the
  ///   matching, so a view can keep it for later changes.
  func refreshOverviewWithMatching(
    takeOverStoredSnapshots: Bool,
    contextLoaded: (ProductionJobOverviewContext) -> Void = { _ in }
  ) async {
    let context = ProductionJobOverviewContext.load(from: modelContext)
    contextLoaded(context)
    await runtime.reconcileTradeLogbook(inputs: context.reconciliation)
    await runtime.loadProductionJobOverview(context: context)
    await refreshOverview(takeOverStoredSnapshots: takeOverStoredSnapshots)
  }

  /// The production overview: the shared chain, the jobs not delivered yet
  /// in memory, then the rows.
  func refreshOverview(takeOverStoredSnapshots: Bool) async {
    let blueprints = await run(takeOverStoredSnapshots: takeOverStoredSnapshots)
    await runtime.valueRunningProductionJobs(
      regionID: runtime.tradeLocation(for: .main)?.regionID,
      blueprints: blueprints)
    await runtime.loadProductionJobOverview(
      context: .load(from: modelContext, blueprints: blueprints))
  }
}
