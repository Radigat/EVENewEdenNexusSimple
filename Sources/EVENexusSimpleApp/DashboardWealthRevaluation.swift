import EVENexusCore
import Foundation
import SwiftData

/// Loads the stored portfolio inputs of a valuation. The large asset,
/// blueprint and job snapshots are decoded on a background task.
@MainActor
enum DashboardWealthInputLoader {
  static func load(
    characters: [StoredCharacter],
    settingValue: (String) -> String?
  ) async -> [DashboardWealthCharacterInput] {
    let rawInputs = characters.map { character in
      DashboardWealthRawInput(
        character: CharacterIdentity(
          id: character.characterID,
          name: character.characterName,
          corporationID: character.corporationID
        ),
        lastSyncAt: character.lastSyncAt,
        walletLastSyncAt: character.walletLastSyncAt,
        wallet: character.walletBalanceSnapshot,
        assets: character.assetSnapshot,
        corporationAssets: character.corporationAssetSnapshot,
        blueprints: character.blueprintSnapshot,
        openOrders: settingValue(
          AppSettingKey.openOrders(characterID: character.characterID)
        ),
        privateContracts: settingValue(
          AppSettingKey.privateContracts(characterID: character.characterID)
        ),
        corporationWallet: settingValue(
          AppSettingKey.corporationWallet(characterID: character.characterID)
        ),
        industryJobs: settingValue(
          AppSettingKey.industryJobs(characterID: character.characterID)
        )
      )
    }
    return await Task.detached(priority: .userInitiated) {
      rawInputs.map(\.decoded)
    }.value
  }
}

/// The daily net-worth history: one point per day, a later valuation of the
/// same day replaces the earlier one, at most 365 days.
@MainActor
enum DashboardWealthHistoryStore {
  static func merged(
    _ snapshot: DashboardWealthSnapshot,
    into history: [DashboardWealthSnapshot]
  ) -> [DashboardWealthSnapshot] {
    var history = history
    let calendar = Calendar(identifier: .gregorian)
    if let index = history.lastIndex(where: {
      calendar.isDate($0.capturedAt, inSameDayAs: snapshot.capturedAt)
    }) {
      history[index] = snapshot
    } else {
      history.append(snapshot)
    }
    return Array(
      history.sorted { $0.capturedAt < $1.capturedAt }.suffix(365)
    )
  }

  /// Stores `snapshot` as the point of its day and saves the context.
  static func persist(
    _ snapshot: DashboardWealthSnapshot,
    history: [DashboardWealthSnapshot],
    in modelContext: ModelContext
  ) throws {
    let data = try JSONEncoder().encode(merged(snapshot, into: history))
    try modelContext.upsertAppSetting(
      key: AppSettingKey.dashboardWealthHistory,
      value: data.base64EncodedString()
    )
    try modelContext.save()
  }
}

/// After a valuation found assembled items possibly on their way between own
/// characters, reads those characters again once ESI serves newer asset
/// lists, then values and stores the portfolio anew. A hand-over then does
/// not stay as a false drop in the day's history point (owner decision
/// 2026-12-05).
@MainActor
enum DashboardWealthRevaluation {
  /// Consecutive automatic attempts; a valuation without transit resets
  /// the count, so a failing synchronization cannot loop.
  static let maximumAttempts = 3

  static func run(
    transit: DashboardWealthTransit,
    characters: [StoredCharacter],
    runtime: RuntimeState,
    modelContext: ModelContext
  ) async {
    guard runtime.wealthRevaluationAttempts < maximumAttempts else { return }
    let delay = transit.revaluationDate(now: .now).timeIntervalSinceNow
    do {
      if delay > 0 {
        try await Task.sleep(for: .seconds(delay))
      }
      // A running synchronization or valuation finishes first.
      while runtime.isSynchronizingCharacters
        || runtime.isRefreshingDashboardWealth
      {
        try await Task.sleep(for: .seconds(2))
      }
    } catch {
      return
    }
    let pendingIDs = Set(transit.pendingCharacterIDs)
    let pending = characters.filter { pendingIDs.contains($0.characterID) }
    guard !pending.isEmpty else { return }
    runtime.wealthRevaluationAttempts += 1
    _ = await CharacterBatchSynchronizer.synchronize(
      characters: pending,
      runtime: runtime,
      modelContext: modelContext
    )
    guard !Task.isCancelled else { return }
    let inputs = await DashboardWealthInputLoader.load(
      characters: characters,
      settingValue: { key in
        try? modelContext.appSettingValue(for: key)
      }
    )
    // An open Dashboard or Net Worth view may already value the new data.
    do {
      while runtime.isRefreshingDashboardWealth {
        try await Task.sleep(for: .seconds(1))
      }
    } catch {
      return
    }
    await runtime.refreshDashboardWealth(inputs: inputs)
    guard runtime.dashboardWealthError == nil,
      let snapshot = runtime.dashboardWealthSnapshot
    else { return }
    let history = DashboardWealthHistoryCache.shared.history(
      encoded: try? modelContext.appSettingValue(
        for: AppSettingKey.dashboardWealthHistory
      )
    )
    do {
      try DashboardWealthHistoryStore.persist(
        snapshot,
        history: history,
        in: modelContext
      )
    } catch {
      modelContext.rollback()
    }
  }
}
