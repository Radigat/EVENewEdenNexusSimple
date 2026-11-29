import EVENexusCore
import Foundation
import SwiftData
import Testing

@testable import EVENexusSimpleApp

/// Owner order 28.11.2026: an all-time production statistics from the ESI
/// industry jobs of the characters, never from the planner.
@MainActor
@Suite("Production statistics view")
struct ProductionStatisticsViewTests {
  private static let capturedAt = Date(timeIntervalSince1970: 1_793_491_200)

  @Test
  func syncHandOverAndStoredSnapshotsEndUpInTheOwnFile() async throws {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("production-statistics-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let runtime = RuntimeState(dataRoot: root, startBackgroundServices: false)

    await runtime.recordIndustryJobHistory(
      characterID: 9,
      characterName: "Pilot",
      jobs: [Self.job(id: 1, status: "delivered"), Self.job(id: 2, status: "active")],
      seenAt: Self.capturedAt
    )
    #expect(runtime.industryJobHistoryRevision == 1)
    #expect(runtime.industryJobHistoryError == nil)

    // The stored snapshot of the last sync is taken over idempotently: job 1
    // is not doubled, job 3 of another character is added.
    await runtime.loadProductionStatistics(
      storedSnapshots: [
        ProductionStatisticsStoredSnapshot(
          characterID: 9, characterName: "Pilot",
          jobs: [Self.job(id: 1, status: "delivered")], capturedAt: Self.capturedAt),
        ProductionStatisticsStoredSnapshot(
          characterID: 10, characterName: "Second",
          jobs: [Self.job(id: 3, status: "delivered")], capturedAt: Self.capturedAt),
      ]
    )
    #expect(runtime.productionStatisticsState == .ready)
    #expect(runtime.productionStatisticsRecords.map(\.jobID) == [1, 2, 3])
    #expect(
      FileManager.default.fileExists(
        atPath: root.appendingPathComponent("industry/industry-job-history.sqlite").path)
    )

    let result = ProductionStatistics.result(
      records: runtime.productionStatisticsRecords,
      outputTable: ProductionStatisticsOutputTable(
        manufacturing: [1_000: [2_000: 10]], reaction: [:]),
      names: [:]
    )
    #expect(result.countedJobCount == 2)
    #expect(result.rows.first?.runs == 10)
    #expect(result.rows.first?.items == .count(100))
  }

  @Test
  func storedSnapshotsAreDecodedFromTheCharacterSettings() throws {
    let schema = Schema(versionedSchema: EVENexusSchemaV3.self)
    let container = try ModelContainer(
      for: schema,
      configurations: [
        ModelConfiguration(
          "ProductionStatisticsViewTests", schema: schema, isStoredInMemoryOnly: true)
      ]
    )
    let context = ModelContext(container)
    for (id, name) in [(Int64(9), "Pilot"), (10, "Without jobs")] {
      context.insert(
        StoredCharacter(
          characterID: id,
          characterName: name,
          authorizationSnapshot: try JSONEncoder().encode(
            AuthorizationSnapshot(characterID: id, characterName: name, scopes: []))
        )
      )
    }
    let snapshot = Sourced(
      state: .fresh,
      value: [Self.job(id: 1, status: "delivered")],
      source: SourceIdentity(provider: "ESI", version: "test", capturedAt: Self.capturedAt)
    )
    context.insert(
      AppSetting(
        key: AppSettingKey.industryJobs(characterID: 9),
        value: try JSONEncoder().encode(snapshot).base64EncodedString()
      )
    )
    context.insert(
      AppSetting(key: AppSettingKey.industryJobs(characterID: 10), value: "not base64")
    )
    try context.save()

    let snapshots = ProductionStatisticsStoredSnapshot.load(from: context)
    #expect(snapshots.count == 1)
    #expect(snapshots.first?.characterID == 9)
    #expect(snapshots.first?.characterName == "Pilot")
    #expect(snapshots.first?.jobs.map(\.jobID) == [1])
    #expect(snapshots.first?.capturedAt == Self.capturedAt)
  }

  @Test
  func everyStatisticsTextIsTranslatedInBothLanguages() throws {
    let keys = [
      "Production statistics",
      "Items your characters really produced according to ESI: delivered character industry jobs only, no planner data. ESI returns completed jobs for about 90 days only; jobs completed before the first capture are missing.",
      "All characters",
      "Period",
      "All time",
      "Last 30 days",
      "Last 90 days",
      "Last 365 days",
      "Delivered jobs: %lld · rows: %lld",
      "– unknown · — no product (research)",
      "The industry jobs could not be stored for the production statistics. Previously stored jobs were not changed.",
      "Delivered jobs with an unknown activity (not counted): %lld",
      "The active SDE provides no output per run; manufacturing and reaction items stay unknown.",
      "Loading production statistics…",
      "The production statistics could not be read. Stored jobs were not changed.",
      "No delivered industry jobs in this selection yet. They are recorded with every character sync.",
      "Produced items",
      "Job count",
      "Last completed",
      "Unknown: the active SDE has no output per run for this blueprint, or ESI reported no successful runs.",
      "Research produces no item.",
      "No category",
      "Show all categories",
      "Manufacturing and reactions only",
      "Shown categories",
      "Choose at least one category.",
      "Value (approx.)",
      "Total value ≈ %@ ISK",
      "Rows without a price: %lld",
      "Rows with the ESI average price (*): %lld",
      "Rough order of magnitude, not a profit: produced items × highest buy price at the Main Hub today, without costs.",
      "Main Hub stock point %@.",
      "No market stock point for the Main Hub yet; values use the ESI average price.",
      "The ESI average prices could not be loaded; items without a Main Hub buy order stay without a value.",
      "* No buy order at the Main Hub: valued with the ESI average price.",
      "Produced items × highest buy price at the Main Hub.",
      "Unknown: no price at the Main Hub and from ESI, or the produced items are unknown.",
      "Only manufacturing and reactions get a value; blueprint copies and research do not.",
      "Job costs",
      "Material value",
      "Gross profit (market)",
      "Only manufacturing and reactions get a material value and a gross profit.",
      "Installation fee plus facility tax of the jobs according to ESI.",
      "SDE materials with the blueprint's ME (otherwise the ME preset) and the structure and rig bonus of the configured structure of the job's facility, × volume-weighted ESI average of the Main Hub's region over the 30 days up to the start day.",
      "Produced items × your own average sale price of the 60 days after completion (otherwise the frozen volume-weighted ESI average of the 30 days up to completion) − material value − job costs − BPC costs.",
      "Unknown: ESI reported no job cost for at least one job (jobs stored before 28.11.2026).",
      "Unknown: at least one job has no valuation yet, or a price or the job cost is missing.",
      "Valuing jobs: price series %lld of %lld",
      "Gross profit (market) ≈ %@ ISK",
      "Rows without a gross profit: %lld",
      "Jobs without a valuation: %lld",
      "Without a Main Hub there is no region for the prices at production time; gross profits stay unknown.",
      "ESI prices could not be loaded for %lld items; the affected jobs are valued again next time.",
      "The valuations could not be stored. Stored jobs were not changed.",
      "BPC costs",
      "Jobs with your own sale price: %lld of %lld",
      "Jobs with your own sale price: %lld",
      "Jobs without a configured structure for their facility (valued without structure or rig bonus): %lld",
      "Gross profit (chain)",
      "With own production costs: ≈ %@ ISK",
      "Like the market gross profit, but materials you produced yourself count at your own production costs (all your earlier own jobs of that material, including their materials, job and BPC costs). Not summed, because those materials have their own rows.",
      "Jobs waiting for the valuation or BPC costs of their own intermediate products: %lld",
      "Jobs with a copy without any public contract offer, counted with 0 ISK: %lld",
      "Only manufacturing jobs use blueprint copies.",
      "Jobs with a copy (or a blueprint no longer in the snapshots): expected cost per run of your own invention if you invent this blueprint, otherwise the average public contract price per run of single copies; × job runs. Originals cost nothing.",
      "Unknown: the public contracts index is not complete and fresh yet.",
      "Jobs without BPC costs: %lld",
      "Jobs with a copy but no public contract offer (counted with 0 ISK): %lld",
      "The public contracts index is not complete and fresh yet; blueprint copy costs and gross profits of manufacturing jobs wait for it.",
    ]
    for language in AppLanguage.allCases {
      let path = try #require(
        AppLocalization.resourceBundle.path(forResource: language.rawValue, ofType: "lproj")
      )
      let bundle = try #require(Bundle(path: path))
      for key in keys {
        let missing = "\u{0}missing"
        let value = bundle.localizedString(forKey: key, value: missing, table: nil)
        #expect(value != missing, "\(language.rawValue): \(key)")
      }
    }
    #expect(AppLanguage.german.localized("Production statistics") == "Produktionsstatistik")
    #expect(AppLanguage.german.localized("Job count") == "Jobs")
    #expect(AppLanguage.german.localized("Last completed") == "Zuletzt")
    #expect(AppLanguage.german.localized("Produced items") == "Produzierte Items")
    #expect(AppLanguage.german.localized("Value (approx.)") == "Wert (ca.)")
    #expect(AppLanguage.german.localized("Gross profit (market)") == "Rohertrag (Markt)")
    #expect(AppLanguage.german.localized("BPC costs") == "BPC-Kosten")
  }

  @Test
  func theSectionSitsInTheIndustryGroupAfterTheProductionOverview() {
    #expect(NavigationSection.productionStatistics.group == .industry)
    let sections = NavigationGroup.industry.sections
    #expect(
      sections.firstIndex(of: .productionStatistics)
        == sections.firstIndex(of: .productionBook).map { $0 + 1 })
  }

  private static func job(id: Int64, status: String) -> ESIIndustryJobDTO {
    ESIIndustryJobDTO(
      activityID: 1,
      blueprintID: 900 + id,
      blueprintTypeID: 1_000,
      completedDate: status == "delivered" ? capturedAt : nil,
      endDate: capturedAt,
      facilityID: 60_003_760,
      jobID: id,
      productTypeID: 2_000,
      runs: 5,
      status: status
    )
  }
}
