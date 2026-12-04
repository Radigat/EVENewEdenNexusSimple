import CSQLite
import Foundation
import Testing

@testable import EVENexusCore

@Suite("Industry job history store")
struct IndustryJobHistoryStoreTests {
  /// 2026-11-01 00:00 UTC.
  private static let start = Date(timeIntervalSince1970: 1_793_491_200)
  private static let hour: TimeInterval = 60 * 60

  @Test
  func recordingTheSameJobTwiceKeepsOneRecord() async throws {
    try await withStore { store in
      let job = Self.job(id: 1, status: "active")
      try await store.record(
        characterID: 9, characterName: "Pilot", jobs: [job], seenAt: Self.start)
      try await store.record(
        characterID: 9, characterName: "Pilot", jobs: [job],
        seenAt: Self.start.addingTimeInterval(Self.hour))
      let jobs = try await store.jobs()
      #expect(jobs.count == 1)
      #expect(jobs.first?.firstSeenAt == Self.start)
      #expect(jobs.first?.lastSeenAt == Self.start.addingTimeInterval(Self.hour))
      #expect(jobs.first?.status == "active")
    }
  }

  @Test
  func deliveryUpdatesTheJobAndAnOlderRunningStateNeverOverwritesIt() async throws {
    try await withStore { store in
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [Self.job(id: 1, status: "active")], seenAt: Self.start)
      let completed = Self.start.addingTimeInterval(5 * Self.hour)
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [
          Self.job(
            id: 1, activityID: 8, status: "delivered", successfulRuns: 3,
            completedDate: completed)
        ],
        seenAt: Self.start.addingTimeInterval(6 * Self.hour))
      // An older snapshot taken over later still reports the job running.
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [Self.job(id: 1, activityID: 8, status: "active")],
        seenAt: Self.start.addingTimeInterval(7 * Self.hour))
      let job = try #require(try await store.jobs().first)
      #expect(job.status == "delivered")
      #expect(job.successfulRuns == 3)
      #expect(job.completedDate == completed)
    }
  }

  @Test
  func anOlderRunningSnapshotNeverReplacesANewerRunningState() async throws {
    try await withStore { store in
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [Self.job(id: 1, status: "ready")],
        seenAt: Self.start.addingTimeInterval(2 * Self.hour))
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [Self.job(id: 1, status: "active")],
        seenAt: Self.start.addingTimeInterval(Self.hour))
      let job = try #require(try await store.jobs().first)
      #expect(job.status == "ready")
      #expect(job.lastSeenAt == Self.start.addingTimeInterval(2 * Self.hour))
      // A terminal state counts even from an older observation.
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [Self.job(id: 1, status: "delivered", completedDate: Self.start)],
        seenAt: Self.start)
      #expect(try await store.jobs().first?.status == "delivered")
    }
  }

  @Test
  func missingSuccessfulRunsAndCompletionDateNeverReplaceKnownValues() async throws {
    try await withStore { store in
      let completed = Self.start.addingTimeInterval(2 * Self.hour)
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [
          Self.job(
            id: 1, status: "delivered", successfulRuns: 10, completedDate: completed)
        ],
        seenAt: Self.start)
      try await store.record(
        characterID: 9, characterName: "",
        jobs: [Self.job(id: 1, status: "delivered")],
        seenAt: Self.start.addingTimeInterval(Self.hour))
      let job = try #require(try await store.jobs().first)
      #expect(job.successfulRuns == 10)
      #expect(job.completedDate == completed)
      #expect(job.characterName == "Pilot")
    }
  }

  @Test
  func jobsSurviveReopeningAndNewerSchemasAreRefused() async throws {
    let folder = temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("industry/industry-job-history.sqlite")
    do {
      let store = try await IndustryJobHistoryStore.open(url: url)
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [Self.job(id: 1, status: "delivered"), Self.job(id: 2, status: "cancelled")],
        seenAt: Self.start)
      // A second character is kept on its own; nothing is ever deleted.
      try await store.record(
        characterID: 10, characterName: "Second",
        jobs: [Self.job(id: 3, status: "delivered")],
        seenAt: Self.start)
      await store.close()
    }
    let reopened = try await IndustryJobHistoryStore.open(url: url)
    let jobs = try await reopened.jobs()
    #expect(jobs.map(\.jobID) == [1, 2, 3])
    #expect(jobs.map(\.characterID) == [9, 9, 10])
    await reopened.close()

    var handle: OpaquePointer?
    #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
    #expect(sqlite3_exec(handle, "PRAGMA user_version = 99", nil, nil, nil) == SQLITE_OK)
    sqlite3_close(handle)
    #expect(throws: IndustryJobHistoryStoreError.unsupportedSchemaVersion(99)) {
      _ = try IndustryJobHistoryStore(url: url)
    }
  }

  @Test
  func storesTheESIFactsOfAJob() async throws {
    try await withStore { store in
      let job = Self.job(
        id: 7, activityID: 9, blueprintTypeID: 46_166, productTypeID: 16_670,
        runs: 40, status: "delivered", successfulRuns: 40,
        completedDate: Self.start.addingTimeInterval(Self.hour))
      try await store.record(
        characterID: 9, characterName: "Pilot", jobs: [job], seenAt: Self.start)
      let record = try #require(try await store.jobs().first)
      #expect(
        record
          == IndustryJobHistoryRecord(
            jobID: 7, characterID: 9, characterName: "Pilot", activityID: 9,
            blueprintTypeID: 46_166, productTypeID: 16_670, runs: 40,
            successfulRuns: 40, status: "delivered", startDate: Self.start,
            endDate: Self.start.addingTimeInterval(Self.hour),
            completedDate: Self.start.addingTimeInterval(Self.hour),
            firstSeenAt: Self.start, lastSeenAt: Self.start, blueprintID: 907,
            facilityID: 60_003_760))
    }
  }

  @Test
  func costAndBlueprintIDAreStoredAndNeverReplacedByMissingValues() async throws {
    try await withStore { store in
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [Self.job(id: 1, status: "delivered", cost: 1_234.5)],
        seenAt: Self.start)
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [Self.job(id: 1, status: "delivered")],
        seenAt: Self.start.addingTimeInterval(Self.hour))
      let job = try #require(try await store.jobs().first)
      #expect(job.cost == 1_234.5)
      #expect(job.blueprintID == 901)
    }
  }

  @Test
  func valuationsAreFrozenOnceWritten() async throws {
    try await withStore { store in
      let first = Self.valuation(jobID: 1, productUnitPrice: 100, materialValue: 50)
      try await store.recordValuations([first])
      try await store.recordValuations([
        Self.valuation(jobID: 1, productUnitPrice: 999, materialValue: 999),
        Self.valuation(jobID: 2, productUnitPrice: nil, materialValue: nil, missing: 2),
      ])
      let valuations = try await store.valuations()
      #expect(valuations[1] == first)
      #expect(valuations[2]?.productUnitPrice == nil)
      #expect(valuations[2]?.materialsWithoutPrice == 2)
      #expect(valuations.count == 2)
    }
  }

  @Test
  func aVersionOneFileIsMigratedWithoutLosingJobs() async throws {
    let folder = temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("industry/industry-job-history.sqlite")
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    var handle: OpaquePointer?
    #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
    let v1 = """
      CREATE TABLE industry_jobs (
        job_id INTEGER PRIMARY KEY, character_id INTEGER NOT NULL,
        character_name TEXT NOT NULL, activity_id INTEGER NOT NULL,
        blueprint_type_id INTEGER NOT NULL, product_type_id INTEGER,
        runs INTEGER NOT NULL, successful_runs INTEGER, status TEXT NOT NULL,
        start_date REAL, end_date REAL NOT NULL, completed_date REAL,
        first_seen_at REAL NOT NULL, last_seen_at REAL NOT NULL);
      CREATE INDEX idx_industry_jobs_character ON industry_jobs(character_id);
      INSERT INTO industry_jobs VALUES
        (5, 9, 'Pilot', 1, 1000, 2000, 3, NULL, 'delivered', 1, 2, 2, 1, 1);
      PRAGMA user_version = 1;
      """
    #expect(sqlite3_exec(handle, v1, nil, nil, nil) == SQLITE_OK)
    sqlite3_close(handle)

    let store = try await IndustryJobHistoryStore.open(url: url)
    let job = try #require(try await store.jobs().first)
    #expect(job.jobID == 5)
    #expect(job.runs == 3)
    #expect(job.cost == nil)
    #expect(job.blueprintID == nil)
    // The next sync fills the new columns of the existing job.
    try await store.record(
      characterID: 9, characterName: "Pilot",
      jobs: [Self.job(id: 5, status: "delivered", cost: 10)],
      seenAt: Date(timeIntervalSince1970: 3))
    #expect(try await store.jobs().first?.cost == 10)
    #expect(try await store.valuations().isEmpty)
    #expect(try await store.blueprintCopyCosts().isEmpty)
    await store.close()
  }

  @Test
  func blueprintCopyCostsAreFrozenOnceWritten() async throws {
    try await withStore { store in
      let first = IndustryJobBlueprintCopyCost(
        jobID: 1, valuedAt: Self.start, kind: .copy, averagePricePerRun: 1_000,
        offerCount: 3, cost: 10_000)
      try await store.recordBlueprintCopyCosts([first])
      try await store.recordBlueprintCopyCosts([
        IndustryJobBlueprintCopyCost(
          jobID: 1, valuedAt: Self.start, kind: .original, averagePricePerRun: nil,
          offerCount: 0, cost: 0),
        IndustryJobBlueprintCopyCost(
          jobID: 2, valuedAt: Self.start, kind: .copy, averagePricePerRun: nil,
          offerCount: 0, cost: 0),
      ])
      let costs = try await store.blueprintCopyCosts()
      #expect(costs[1] == first)
      #expect(costs[2]?.lacksOffers == true)
      #expect(costs.count == 2)
    }
  }

  @Test
  func aValuationOfAnOlderRuleIsReplacedOnce() async throws {
    try await withStore { store in
      try await store.recordValuations([
        Self.valuation(jobID: 1, productUnitPrice: 100, materialValue: 50, ruleVersion: 1)
      ])
      let current = IndustryJobValuation(
        jobID: 1, regionID: 10_000_002, valuedAt: Self.start, productUnitPrice: 120,
        productPriceDay: Self.start, materialValue: 60, materialsWithoutPrice: 0,
        materialEfficiency: 10, materialEfficiencySource: .blueprint,
        ruleVersion: ProductionJobValuator.ruleVersion, ownMaterialValue: 45,
        ownCostMaterialCount: 2)
      try await store.recordValuations([current])
      #expect(try await store.valuations()[1] == current)
      // The current rule is frozen again: neither a repeat nor an older rule
      // replaces it.
      try await store.recordValuations([
        Self.valuation(jobID: 1, productUnitPrice: 999, materialValue: 999),
        Self.valuation(jobID: 1, productUnitPrice: 1, materialValue: 1, ruleVersion: 1),
      ])
      #expect(try await store.valuations()[1] == current)
    }
  }

  @Test
  func facilityMultiplierAndCopyCostRulesAreStored() async throws {
    try await withStore { store in
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [Self.job(id: 1, status: "delivered")], seenAt: Self.start)
      #expect(try await store.jobs().first?.facilityID == 60_003_760)
      let valuation = IndustryJobValuation(
        jobID: 1, regionID: 10_000_002, valuedAt: Self.start, productUnitPrice: 1,
        productPriceDay: Self.start, materialValue: 1, materialsWithoutPrice: 0,
        materialEfficiency: 10, materialEfficiencySource: .blueprint,
        ruleVersion: ProductionJobValuator.ruleVersion, materialMultiplier: 0.94,
        materialMultiplierSource: .structure)
      try await store.recordValuations([valuation])
      #expect(try await store.valuations()[1] == valuation)
      // A contract cost of the first rule is replaced by the current rule once.
      try await store.recordBlueprintCopyCosts([
        IndustryJobBlueprintCopyCost(
          jobID: 1, valuedAt: Self.start, kind: .copy, averagePricePerRun: 100,
          offerCount: 3, cost: 100, source: .contracts, ruleVersion: 1)
      ])
      let invention = IndustryJobBlueprintCopyCost(
        jobID: 1, valuedAt: Self.start, kind: .copy, averagePricePerRun: 30,
        offerCount: 0, cost: 30, source: .invention, ruleVersion: 2)
      try await store.recordBlueprintCopyCosts([invention])
      #expect(try await store.blueprintCopyCosts()[1] == invention)
      try await store.recordBlueprintCopyCosts([
        IndustryJobBlueprintCopyCost(
          jobID: 1, valuedAt: Self.start, kind: .copy, averagePricePerRun: 1,
          offerCount: 1, cost: 1, source: .contracts, ruleVersion: 2)
      ])
      #expect(try await store.blueprintCopyCosts()[1] == invention)
    }
  }

  // MARK: Schema 7 (PRODUKTIONSUEBERSICHT_ESI_PLAN P2)

  @Test
  func aSchemaSixFileMigratesToSevenWithoutLoss() async throws {
    let folder = temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("industry/industry-job-history.sqlite")
    let valuation = Self.valuation(jobID: 1, productUnitPrice: 1_000, materialValue: 600)
    let copyCost = IndustryJobBlueprintCopyCost(
      jobID: 1, valuedAt: Self.start, kind: .copy, averagePricePerRun: 50, offerCount: 3,
      cost: 250)
    let before: [IndustryJobHistoryRecord]
    do {
      let store = try await IndustryJobHistoryStore.open(url: url)
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [
          Self.job(id: 1, status: "delivered", completedDate: Self.start, cost: 12),
          Self.job(id: 2, status: "active"),
        ],
        seenAt: Self.start)
      try await store.recordValuations([valuation])
      try await store.recordBlueprintCopyCosts([copyCost])
      before = try await store.jobs()
      await store.close()
    }
    var handle: OpaquePointer?
    #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
    let downgrade = """
      ALTER TABLE industry_jobs DROP COLUMN solar_system_id;
      ALTER TABLE industry_jobs DROP COLUMN facility_name;
      PRAGMA user_version = 6;
      """
    #expect(sqlite3_exec(handle, downgrade, nil, nil, nil) == SQLITE_OK)
    sqlite3_close(handle)

    let store = try await IndustryJobHistoryStore.open(url: url)
    #expect(try userVersion(url) == 7)
    #expect(try await store.jobs() == before)
    #expect(try await store.jobs().allSatisfy { $0.solarSystemID == nil && $0.facilityName == nil })
    #expect(try await store.valuations() == [1: valuation])
    #expect(try await store.blueprintCopyCosts() == [1: copyCost])
    // The next sync fills system and facility of the stored delivered job.
    try await store.record(
      characterID: 9, characterName: "Pilot",
      jobs: [Self.job(id: 1, status: "delivered", completedDate: Self.start).withPlace(Self.place)],
      seenAt: Self.start.addingTimeInterval(Self.hour))
    let filled = try #require(try await store.jobs().first)
    #expect(filled.solarSystemID == 30_000_142)
    #expect(filled.facilityName == "Fixture Station")
    #expect(filled.cost == 12)
    await store.close()
  }

  @Test
  func aNewerSchemaStaysUnchanged() async throws {
    let folder = temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("industry/industry-job-history.sqlite")
    do {
      let store = try await IndustryJobHistoryStore.open(url: url)
      try await store.record(
        characterID: 9, characterName: "Pilot", jobs: [Self.job(id: 1, status: "delivered")],
        seenAt: Self.start)
      await store.close()
    }
    var handle: OpaquePointer?
    #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
    #expect(sqlite3_exec(handle, "PRAGMA user_version = 8", nil, nil, nil) == SQLITE_OK)
    sqlite3_close(handle)
    #expect(throws: IndustryJobHistoryStoreError.unsupportedSchemaVersion(8)) {
      _ = try IndustryJobHistoryStore(url: url)
    }
    #expect(try userVersion(url) == 8)
  }

  @Test
  func knownSystemAndFacilityAreNeverReplacedByMissingValues() async throws {
    try await withStore { store in
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [Self.job(id: 1, status: "active").withPlace(Self.place)],
        seenAt: Self.start)
      // An unresolved place or an empty name in a later sync keeps them.
      for (offset, job) in [
        Self.job(id: 1, status: "active"),
        Self.job(id: 1, status: "active").withFacilityName(""),
        Self.job(id: 1, status: "delivered", completedDate: Self.start),
      ].enumerated() {
        try await store.record(
          characterID: 9, characterName: "Pilot", jobs: [job],
          seenAt: Self.start.addingTimeInterval(Self.hour * Double(offset + 1)))
        let stored = try #require(try await store.jobs().first)
        #expect(stored.solarSystemID == 30_000_142)
        #expect(stored.facilityName == "Fixture Station")
      }
      // A newly resolved name replaces the older one (renamed structure).
      try await store.record(
        characterID: 9, characterName: "Pilot",
        jobs: [
          Self.job(id: 1, status: "delivered", completedDate: Self.start).withPlace(
            MarketOrderPlace(
              name: "Renamed Station", solarSystemID: 30_000_142, solarSystemName: "Jita"))
        ],
        seenAt: Self.start.addingTimeInterval(Self.hour * 5))
      #expect(try await store.jobs().first?.facilityName == "Renamed Station")
      #expect(try await store.jobs().first?.status == "delivered")
    }
  }

  @Test
  func inventionValuationsAreStoredWithMaterialValueOnly() async throws {
    try await withStore { store in
      let invention = IndustryJobValuation(
        jobID: 7, regionID: 10_000_002, valuedAt: Self.start, productUnitPrice: nil,
        productPriceDay: nil, materialValue: 1_250_000, materialsWithoutPrice: 0,
        materialEfficiency: 0, materialEfficiencySource: .invention,
        ruleVersion: ProductionJobValuator.ruleVersion, ownMaterialValue: 1_100_000,
        ownCostMaterialCount: 1)
      try await store.recordValuations([invention])
      #expect(try await store.valuations() == [7: invention])
    }
  }

  @Test
  func theSyncTakesFacilityAndSystemFromTheResolvedPlaces() {
    let station: Int64 = 60_003_760
    let structure: Int64 = 1_000_000_000_002
    let jobs = [
      ESIIndustryJobDTO(
        activityID: 1, blueprintID: 1, blueprintTypeID: 1_000, endDate: Self.start,
        facilityID: structure, jobID: 1, runs: 1, status: "active"),
      // The facility is unknown, the job's station is resolved.
      ESIIndustryJobDTO(
        activityID: 1, blueprintID: 2, blueprintTypeID: 1_000, endDate: Self.start,
        facilityID: 1_000_000_000_009, jobID: 2, runs: 1, stationID: station,
        status: "active"),
      ESIIndustryJobDTO(
        activityID: 1, blueprintID: 3, blueprintTypeID: 1_000, endDate: Self.start,
        facilityID: 1_000_000_000_010, jobID: 3, runs: 1, status: "active"),
    ]
    #expect(
      CharacterSyncService.facilityLocationIDs(of: jobs)
        == [structure, 1_000_000_000_009, station, 1_000_000_000_010])
    let places = [
      structure: MarketOrderPlace(
        name: "Fixture Sotiyo", solarSystemID: 30_002_000, solarSystemName: nil),
      station: Self.place,
    ]
    let resolved = CharacterSyncService.jobs(jobs, withPlaces: places)
    #expect(resolved.map(\.facilityName) == ["Fixture Sotiyo", "Fixture Station", nil])
    #expect(resolved.map(\.solarSystemID) == [30_002_000, 30_000_142, nil])
    // The system travels with the stored snapshot of the job.
    let data = try? JSONEncoder().encode(resolved[0])
    let decoded = data.flatMap { try? JSONDecoder().decode(ESIIndustryJobDTO.self, from: $0) }
    #expect(decoded?.solarSystemID == 30_002_000)
    #expect(decoded?.facilityName == "Fixture Sotiyo")
  }

  // MARK: Helpers

  static func job(
    id: Int64,
    activityID: Int = 1,
    blueprintTypeID: Int64 = 1_000,
    productTypeID: Int64? = 2_000,
    runs: Int = 5,
    status: String,
    successfulRuns: Int? = nil,
    completedDate: Date? = nil,
    cost: Double? = nil
  ) -> ESIIndustryJobDTO {
    ESIIndustryJobDTO(
      activityID: activityID,
      blueprintID: 900 + id,
      blueprintTypeID: blueprintTypeID,
      completedDate: completedDate,
      endDate: start.addingTimeInterval(hour),
      facilityID: 60_003_760,
      jobID: id,
      productTypeID: productTypeID,
      runs: runs,
      startDate: start,
      status: status,
      successfulRuns: successfulRuns,
      cost: cost
    )
  }

  static func valuation(
    jobID: Int64,
    productUnitPrice: Double?,
    materialValue: Double?,
    missing: Int = 0,
    ruleVersion: Int = ProductionJobValuator.ruleVersion
  ) -> IndustryJobValuation {
    IndustryJobValuation(
      jobID: jobID,
      regionID: 10_000_002,
      valuedAt: start,
      productUnitPrice: productUnitPrice,
      productPriceDay: productUnitPrice == nil ? nil : start,
      materialValue: materialValue,
      materialsWithoutPrice: missing,
      materialEfficiency: 10,
      materialEfficiencySource: .blueprint,
      ruleVersion: ruleVersion
    )
  }

  private func withStore(
    _ body: (IndustryJobHistoryStore) async throws -> Void
  ) async throws {
    let folder = temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let store = try await IndustryJobHistoryStore.open(
      url: folder.appendingPathComponent("industry/industry-job-history.sqlite")
    )
    do {
      try await body(store)
    } catch {
      await store.close()
      throw error
    }
    await store.close()
  }

  static let place = MarketOrderPlace(
    name: "Fixture Station", solarSystemID: 30_000_142, solarSystemName: "Jita")

  private func userVersion(_ url: URL) throws -> Int64 {
    var handle: OpaquePointer?
    var statement: OpaquePointer?
    defer {
      sqlite3_finalize(statement)
      sqlite3_close(handle)
    }
    guard sqlite3_open(url.path, &handle) == SQLITE_OK,
      sqlite3_prepare_v2(handle, "PRAGMA user_version", -1, &statement, nil) == SQLITE_OK,
      sqlite3_step(statement) == SQLITE_ROW
    else { throw IndustryJobHistoryStoreError.database("fixture") }
    return sqlite3_column_int64(statement, 0)
  }

  private func temporaryFolder() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent(
      "industry-job-history-\(UUID())",
      isDirectory: true
    )
  }
}
