import Foundation

// Industry job history of the production statistics (owner order
// 28.11.2026): own SQLite file `dataRoot/industry/industry-job-history.sqlite`,
// never the SwiftData store or its migration chain. ESI returns completed
// character jobs only for about 90 days; this file keeps every job seen by a
// character sync for good. It stores ESI facts only, no planner data and no
// SDE-derived quantities. Schema 2 (28.11.2026) adds the ESI job cost, the
// blueprint item ID and the frozen valuation of a delivered job
// (`job_valuations`), which is written once and never changed. Schema 3
// adds the frozen blueprint copy cost of a manufacturing job
// (`job_blueprint_copy_costs`). Schema 4 adds the rule version of a valuation:
// a valuation of an older rule is replaced once by the current rule (owner
// decision 28.11.2026), one of the current rule never. Schema 5 adds the
// material value at own production costs (chain view). Schema 6 adds the
// facility of a job, the structure and rig material multiplier of a
// valuation and the source and rule version of a blueprint copy cost. Schema 7
// (PRODUKTIONSUEBERSICHT_ESI_PLAN D2) adds the solar system and the name of a
// job's facility as resolved by the character sync; a known value is never
// replaced by a missing one. Valuations may also belong to invention jobs
// (material value only).

public enum IndustryJobHistoryStoreError: Error, Equatable, Sendable {
  case database(String)
  case invalidRow
  /// The file was written by a newer app version; it is left untouched.
  case unsupportedSchemaVersion(Int)
}

/// One stored ESI character industry job with its last known state.
public struct IndustryJobHistoryRecord: Identifiable, Equatable, Sendable {
  public var id: Int64 { jobID }
  public let jobID: Int64
  public let characterID: Int64
  public let characterName: String
  public let activityID: Int
  public let blueprintTypeID: Int64
  public let productTypeID: Int64?
  public let runs: Int64
  public let successfulRuns: Int64?
  /// Raw ESI status: active, paused, ready, delivered, cancelled or reverted.
  public let status: String
  public let startDate: Date?
  public let endDate: Date
  public let completedDate: Date?
  public let firstSeenAt: Date
  public let lastSeenAt: Date
  /// Item ID of the blueprint used; `nil` for jobs stored before schema 2
  /// and not seen again.
  public let blueprintID: Int64?
  /// ESI `cost`: installation fee plus facility tax; `nil` when unknown.
  public let cost: Double?
  /// Station or structure of the job; `nil` for jobs stored before schema 6
  /// and not seen again.
  public let facilityID: Int64?
  /// Solar system of the facility as resolved by the sync; `nil` for jobs
  /// stored before schema 7 and not seen again, or when unresolved.
  public let solarSystemID: Int64?
  /// Name of the station or structure as resolved by the sync; `nil` when
  /// unknown.
  public let facilityName: String?

  public init(
    jobID: Int64,
    characterID: Int64,
    characterName: String,
    activityID: Int,
    blueprintTypeID: Int64,
    productTypeID: Int64?,
    runs: Int64,
    successfulRuns: Int64?,
    status: String,
    startDate: Date?,
    endDate: Date,
    completedDate: Date?,
    firstSeenAt: Date,
    lastSeenAt: Date,
    blueprintID: Int64? = nil,
    cost: Double? = nil,
    facilityID: Int64? = nil,
    solarSystemID: Int64? = nil,
    facilityName: String? = nil
  ) {
    self.jobID = jobID
    self.characterID = characterID
    self.characterName = characterName
    self.activityID = activityID
    self.blueprintTypeID = blueprintTypeID
    self.productTypeID = productTypeID
    self.runs = runs
    self.successfulRuns = successfulRuns
    self.status = status
    self.startDate = startDate
    self.endDate = endDate
    self.completedDate = completedDate
    self.firstSeenAt = firstSeenAt
    self.lastSeenAt = lastSeenAt
    self.blueprintID = blueprintID
    self.cost = cost
    self.facilityID = facilityID
    self.solarSystemID = solarSystemID
    self.facilityName = facilityName
  }
}

/// Where the material efficiency of a valuation comes from.
public enum IndustryJobMaterialEfficiencySource: String, Hashable, Sendable {
  /// The blueprint item of the job in a character blueprint snapshot.
  case blueprint
  /// The ME preset of the planner hammer (blueprint not found).
  case preset
  /// Reactions use no ME.
  case reaction
  /// Invention inputs use no ME (schema 7: material value only).
  case invention
}

/// Where the material multiplier of a valuation comes from (owner decision
/// 28.11.2026: the configured structure whose EVE structure ID is the job's
/// facility).
public enum IndustryJobMaterialMultiplierSource: String, Hashable, Sendable {
  case structure
  /// No configured structure matches the facility: no bonus.
  case none
}

/// Valuation of one delivered manufacturing or reaction job at production
/// time (owner decision 28.11.2026), computed once and then frozen.
public struct IndustryJobValuation: Equatable, Sendable {
  public let jobID: Int64
  /// Region of the ESI averages (the Main Hub's region).
  public let regionID: Int64
  public let valuedAt: Date
  /// Price of the product at production time; `nil` without any trade.
  /// Rule 2: volume-weighted ESI average over the 30 days up to the
  /// completion day; rule 1: ESI daily average of that day.
  public let productUnitPrice: Double?
  /// Reference day of the product price (end of the window).
  public let productPriceDay: Date?
  /// Materials × price at the start day (same rule); `nil` when at least one
  /// material had no price.
  public let materialValue: Double?
  public let materialsWithoutPrice: Int
  /// Rule 3: materials the characters produced themselves at their own
  /// production costs, the others at the market price; `nil` when a
  /// material has neither (or for older rules).
  public let ownMaterialValue: Double?
  /// Material types valued at own production costs.
  public let ownCostMaterialCount: Int
  /// Structure and rig material multiplier of the job's facility (1 without
  /// a matching configured structure).
  public let materialMultiplier: Double
  public let materialMultiplierSource: IndustryJobMaterialMultiplierSource
  public let materialEfficiency: Int
  public let materialEfficiencySource: IndustryJobMaterialEfficiencySource
  /// Valuation rule the prices follow; 1 = daily average (stored before
  /// schema 4), 2 = 30-day volume-weighted average.
  public let ruleVersion: Int

  public init(
    jobID: Int64,
    regionID: Int64,
    valuedAt: Date,
    productUnitPrice: Double?,
    productPriceDay: Date?,
    materialValue: Double?,
    materialsWithoutPrice: Int,
    materialEfficiency: Int,
    materialEfficiencySource: IndustryJobMaterialEfficiencySource,
    ruleVersion: Int,
    ownMaterialValue: Double? = nil,
    ownCostMaterialCount: Int = 0,
    materialMultiplier: Double = 1,
    materialMultiplierSource: IndustryJobMaterialMultiplierSource = .none
  ) {
    self.jobID = jobID
    self.regionID = regionID
    self.valuedAt = valuedAt
    self.productUnitPrice = productUnitPrice
    self.productPriceDay = productPriceDay
    self.materialValue = materialValue
    self.materialsWithoutPrice = materialsWithoutPrice
    self.materialEfficiency = materialEfficiency
    self.materialEfficiencySource = materialEfficiencySource
    self.ruleVersion = ruleVersion
    self.ownMaterialValue = ownMaterialValue
    self.ownCostMaterialCount = ownCostMaterialCount
    self.materialMultiplier = materialMultiplier
    self.materialMultiplierSource = materialMultiplierSource
  }
}

/// Blueprint copy cost of one delivered manufacturing job (owner decisions
/// 28.11.2026), computed once from the public contract index and frozen. A
/// job with an original costs nothing; a copy without a matching offer is
/// set to 0 ISK with a warning.
public struct IndustryJobBlueprintCopyCost: Equatable, Sendable {
  public enum Kind: String, Hashable, Sendable {
    /// The blueprint item is an original in a character blueprint snapshot.
    case original
    /// A copy in a snapshot, or a blueprint no longer found there (used up
    /// copy).
    case copy
  }

  /// Where the price per run of a copy comes from.
  public enum Source: String, Hashable, Sendable {
    /// An original: no cost.
    case original
    /// Public contract offers: their median per run since rule 3, their
    /// mean before (0 ISK without an offer).
    case contracts
    /// Expected cost of the characters' own invention (owner decision
    /// 28.11.2026).
    case invention
  }

  public let jobID: Int64
  public let valuedAt: Date
  public let kind: Kind
  /// Price per run: contract median (rule 3; the mean before) or expected
  /// invention cost. Name and stored column predate the median. `nil` for
  /// an original or without offers.
  public let averagePricePerRun: Double?
  public let offerCount: Int
  /// Price per run × job runs; 0 for an original or without offers.
  public let cost: Double
  public let source: Source
  /// 1 = contract average only, 2 = own invention first, 3 = contract
  /// median (05.12.2026).
  public let ruleVersion: Int

  public init(
    jobID: Int64,
    valuedAt: Date,
    kind: Kind,
    averagePricePerRun: Double?,
    offerCount: Int,
    cost: Double,
    source: Source? = nil,
    ruleVersion: Int = ProductionBlueprintCopyCostValuator.ruleVersion
  ) {
    self.jobID = jobID
    self.valuedAt = valuedAt
    self.kind = kind
    self.averagePricePerRun = averagePricePerRun
    self.offerCount = offerCount
    self.cost = cost
    self.source = source ?? (kind == .original ? .original : .contracts)
    self.ruleVersion = ruleVersion
  }

  /// A copy without any matching offer: costed with 0 ISK and a warning.
  public var lacksOffers: Bool { kind == .copy && source == .contracts && offerCount == 0 }
}

public actor IndustryJobHistoryStore {
  public static let schemaVersion = 7
  /// ESI states after which a job never changes again. A later, older
  /// snapshot with a running state never overwrites them.
  public static let terminalStatuses: Set<String> = [
    "delivered", "cancelled", "reverted",
  ]

  private let database: TradeLogbookSQLiteDatabase

  public nonisolated static func open(url: URL) async throws
    -> IndustryJobHistoryStore
  {
    let task = Task.detached(priority: .utility) {
      try IndustryJobHistoryStore(url: url)
    }
    return try await withTaskCancellationHandler {
      try await task.value
    } onCancel: {
      task.cancel()
    }
  }

  public init(url: URL, fileManager: FileManager = .default) throws {
    try fileManager.createDirectory(
      at: url.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    let database = try Self.mapped { try TradeLogbookSQLiteDatabase(url: url) }
    try Self.mapped {
      try database.execute("PRAGMA journal_mode=WAL")
      try database.execute("PRAGMA synchronous=NORMAL")
    }
    try Self.migrate(database)
    self.database = database
  }

  public func close() {
    database.close()
  }

  /// Stores the jobs of one character sync. Idempotent per job ID: a job
  /// seen again is updated, nothing is ever deleted. `successful_runs` and
  /// `completed_date` are never replaced by a missing value, a terminal
  /// state is never replaced by a running state, and an older running state
  /// (`seenAt` before the stored one) never replaces a newer one.
  @discardableResult
  public func record(
    characterID: Int64,
    characterName: String,
    jobs: [ESIIndustryJobDTO],
    seenAt: Date = Date()
  ) throws -> Int {
    guard !jobs.isEmpty else { return 0 }
    let terminal = Self.terminalStatuses.sorted()
      .map { "'\($0)'" }.joined(separator: ", ")
    let sql = """
      INSERT INTO industry_jobs (
        job_id, character_id, character_name, activity_id, blueprint_type_id,
        product_type_id, runs, successful_runs, status, start_date, end_date,
        completed_date, first_seen_at, last_seen_at, blueprint_id, cost,
        facility_id, solar_system_id, facility_name
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(job_id) DO UPDATE SET
        character_id = excluded.character_id,
        character_name = COALESCE(
          NULLIF(excluded.character_name, ''), industry_jobs.character_name),
        activity_id = excluded.activity_id,
        blueprint_type_id = excluded.blueprint_type_id,
        product_type_id = COALESCE(
          excluded.product_type_id, industry_jobs.product_type_id),
        runs = excluded.runs,
        successful_runs = COALESCE(
          excluded.successful_runs, industry_jobs.successful_runs),
        status = excluded.status,
        start_date = COALESCE(excluded.start_date, industry_jobs.start_date),
        end_date = excluded.end_date,
        completed_date = COALESCE(
          excluded.completed_date, industry_jobs.completed_date),
        last_seen_at = MAX(industry_jobs.last_seen_at, excluded.last_seen_at),
        blueprint_id = COALESCE(excluded.blueprint_id, industry_jobs.blueprint_id),
        cost = COALESCE(excluded.cost, industry_jobs.cost),
        facility_id = COALESCE(excluded.facility_id, industry_jobs.facility_id),
        solar_system_id = COALESCE(
          excluded.solar_system_id, industry_jobs.solar_system_id),
        facility_name = COALESCE(
          NULLIF(excluded.facility_name, ''), industry_jobs.facility_name)
      WHERE NOT (
        industry_jobs.status IN (\(terminal))
        AND excluded.status NOT IN (\(terminal))
      )
      AND (
        excluded.status IN (\(terminal))
        OR excluded.last_seen_at >= industry_jobs.last_seen_at
      )
      """
    let seen = seenAt.timeIntervalSince1970
    try Self.mapped {
      try database.transaction {
        for job in jobs {
          try database.run(
            sql,
            [
              .integer(job.jobID),
              .integer(characterID),
              .text(characterName),
              .integer(Int64(job.activityID)),
              .integer(job.blueprintTypeID),
              job.productTypeID.map { .integer($0) } ?? .null,
              .integer(Int64(job.runs)),
              job.successfulRuns.map { .integer(Int64($0)) } ?? .null,
              .text(job.status),
              .optional(job.startDate?.timeIntervalSince1970),
              .real(job.endDate.timeIntervalSince1970),
              .optional(job.completedDate?.timeIntervalSince1970),
              .real(seen),
              .real(seen),
              .integer(job.blueprintID),
              .optional(job.cost.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }),
              .integer(job.facilityID),
              job.solarSystemID.flatMap { $0 > 0 ? .integer($0) : nil } ?? .null,
              .optionalText(
                job.facilityName.flatMap {
                  $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0
                }),
            ]
          )
        }
      }
    }
    return jobs.count
  }

  /// Every stored job, ordered by job ID.
  public func jobs() throws -> [IndustryJobHistoryRecord] {
    let rows = try Self.mapped {
      try database.query("SELECT * FROM industry_jobs ORDER BY job_id")
    }
    return try rows.map { row in
      guard let jobID = row.int64("job_id"),
        let characterID = row.int64("character_id"),
        let characterName = row.string("character_name"),
        let activityID = row.int64("activity_id"),
        let blueprintTypeID = row.int64("blueprint_type_id"),
        let runs = row.int64("runs"),
        let status = row.string("status"),
        let endDate = row.double("end_date"),
        let firstSeenAt = row.double("first_seen_at"),
        let lastSeenAt = row.double("last_seen_at")
      else { throw IndustryJobHistoryStoreError.invalidRow }
      return IndustryJobHistoryRecord(
        jobID: jobID,
        characterID: characterID,
        characterName: characterName,
        activityID: Int(activityID),
        blueprintTypeID: blueprintTypeID,
        productTypeID: row.int64("product_type_id"),
        runs: runs,
        successfulRuns: row.int64("successful_runs"),
        status: status,
        startDate: row.double("start_date").map(Date.init(timeIntervalSince1970:)),
        endDate: Date(timeIntervalSince1970: endDate),
        completedDate: row.double("completed_date")
          .map(Date.init(timeIntervalSince1970:)),
        firstSeenAt: Date(timeIntervalSince1970: firstSeenAt),
        lastSeenAt: Date(timeIntervalSince1970: lastSeenAt),
        blueprintID: row.int64("blueprint_id"),
        cost: row.double("cost"),
        facilityID: row.int64("facility_id"),
        solarSystemID: row.int64("solar_system_id"),
        facilityName: row.string("facility_name")
      )
    }
  }

  /// Freezes valuations: a job keeps its valuation unless the new one follows
  /// a newer rule.
  public func recordValuations(_ valuations: [IndustryJobValuation]) throws {
    guard !valuations.isEmpty else { return }
    try Self.mapped {
      try database.transaction {
        for valuation in valuations {
          try database.run(
            """
            INSERT INTO job_valuations (
              job_id, region_id, valued_at, product_unit_price,
              product_price_day, material_value, materials_without_price,
              material_efficiency, material_efficiency_source, rule_version,
              own_material_value, own_cost_material_count,
              material_multiplier, material_multiplier_source
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(job_id) DO UPDATE SET
              region_id = excluded.region_id,
              valued_at = excluded.valued_at,
              product_unit_price = excluded.product_unit_price,
              product_price_day = excluded.product_price_day,
              material_value = excluded.material_value,
              materials_without_price = excluded.materials_without_price,
              material_efficiency = excluded.material_efficiency,
              material_efficiency_source = excluded.material_efficiency_source,
              rule_version = excluded.rule_version,
              own_material_value = excluded.own_material_value,
              own_cost_material_count = excluded.own_cost_material_count,
              material_multiplier = excluded.material_multiplier,
              material_multiplier_source = excluded.material_multiplier_source
            WHERE job_valuations.rule_version < excluded.rule_version
            """,
            [
              .integer(valuation.jobID),
              .integer(valuation.regionID),
              .real(valuation.valuedAt.timeIntervalSince1970),
              .optional(valuation.productUnitPrice),
              .optional(valuation.productPriceDay?.timeIntervalSince1970),
              .optional(valuation.materialValue),
              .integer(Int64(valuation.materialsWithoutPrice)),
              .integer(Int64(valuation.materialEfficiency)),
              .text(valuation.materialEfficiencySource.rawValue),
              .integer(Int64(valuation.ruleVersion)),
              .optional(valuation.ownMaterialValue),
              .integer(Int64(valuation.ownCostMaterialCount)),
              .real(valuation.materialMultiplier),
              .text(valuation.materialMultiplierSource.rawValue),
            ]
          )
        }
      }
    }
  }

  /// Freezes blueprint copy costs: a job keeps its cost unless the new one
  /// follows a newer rule.
  public func recordBlueprintCopyCosts(_ costs: [IndustryJobBlueprintCopyCost]) throws {
    guard !costs.isEmpty else { return }
    try Self.mapped {
      try database.transaction {
        for cost in costs {
          try database.run(
            """
            INSERT INTO job_blueprint_copy_costs (
              job_id, valued_at, blueprint_kind, average_price_per_run,
              offer_count, cost, cost_source, rule_version
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(job_id) DO UPDATE SET
              valued_at = excluded.valued_at,
              blueprint_kind = excluded.blueprint_kind,
              average_price_per_run = excluded.average_price_per_run,
              offer_count = excluded.offer_count,
              cost = excluded.cost,
              cost_source = excluded.cost_source,
              rule_version = excluded.rule_version
            WHERE job_blueprint_copy_costs.rule_version < excluded.rule_version
            """,
            [
              .integer(cost.jobID),
              .real(cost.valuedAt.timeIntervalSince1970),
              .text(cost.kind.rawValue),
              .optional(cost.averagePricePerRun),
              .integer(Int64(cost.offerCount)),
              .real(cost.cost),
              .text(cost.source.rawValue),
              .integer(Int64(cost.ruleVersion)),
            ]
          )
        }
      }
    }
  }

  /// Every frozen blueprint copy cost by job ID.
  public func blueprintCopyCosts() throws -> [Int64: IndustryJobBlueprintCopyCost] {
    let rows = try Self.mapped {
      try database.query("SELECT * FROM job_blueprint_copy_costs ORDER BY job_id")
    }
    var result: [Int64: IndustryJobBlueprintCopyCost] = [:]
    for row in rows {
      guard let jobID = row.int64("job_id"),
        let valuedAt = row.double("valued_at"),
        let kind = row.string("blueprint_kind")
          .flatMap(IndustryJobBlueprintCopyCost.Kind.init(rawValue:)),
        let offerCount = row.int64("offer_count"),
        let cost = row.double("cost")
      else { throw IndustryJobHistoryStoreError.invalidRow }
      result[jobID] = IndustryJobBlueprintCopyCost(
        jobID: jobID,
        valuedAt: Date(timeIntervalSince1970: valuedAt),
        kind: kind,
        averagePricePerRun: row.double("average_price_per_run"),
        offerCount: Int(offerCount),
        cost: cost,
        source: row.string("cost_source")
          .flatMap(IndustryJobBlueprintCopyCost.Source.init(rawValue:)),
        ruleVersion: Int(row.int64("rule_version") ?? 1)
      )
    }
    return result
  }

  /// Every frozen valuation by job ID.
  public func valuations() throws -> [Int64: IndustryJobValuation] {
    let rows = try Self.mapped {
      try database.query("SELECT * FROM job_valuations ORDER BY job_id")
    }
    var result: [Int64: IndustryJobValuation] = [:]
    for row in rows {
      guard let jobID = row.int64("job_id"),
        let regionID = row.int64("region_id"),
        let valuedAt = row.double("valued_at"),
        let missing = row.int64("materials_without_price"),
        let efficiency = row.int64("material_efficiency"),
        let source = row.string("material_efficiency_source")
          .flatMap(IndustryJobMaterialEfficiencySource.init(rawValue:)),
        let ruleVersion = row.int64("rule_version")
      else { throw IndustryJobHistoryStoreError.invalidRow }
      result[jobID] = IndustryJobValuation(
        jobID: jobID,
        regionID: regionID,
        valuedAt: Date(timeIntervalSince1970: valuedAt),
        productUnitPrice: row.double("product_unit_price"),
        productPriceDay: row.double("product_price_day")
          .map(Date.init(timeIntervalSince1970:)),
        materialValue: row.double("material_value"),
        materialsWithoutPrice: Int(missing),
        materialEfficiency: Int(efficiency),
        materialEfficiencySource: source,
        ruleVersion: Int(ruleVersion),
        ownMaterialValue: row.double("own_material_value"),
        ownCostMaterialCount: Int(row.int64("own_cost_material_count") ?? 0),
        materialMultiplier: row.double("material_multiplier") ?? 1,
        materialMultiplierSource: row.string("material_multiplier_source")
          .flatMap(IndustryJobMaterialMultiplierSource.init(rawValue:)) ?? .none
      )
    }
    return result
  }

  static func migrate(_ database: TradeLogbookSQLiteDatabase) throws {
    let version = Int(
      try mapped {
        try database.query("PRAGMA user_version").first?.int64("user_version")
      } ?? 0
    )
    guard version <= schemaVersion else {
      throw IndustryJobHistoryStoreError.unsupportedSchemaVersion(version)
    }
    if version < 1 {
      try createVersion1(database)
    }
    if version < 2 {
      try mapped {
        try database.transaction {
          try database.execute(
            """
            ALTER TABLE industry_jobs ADD COLUMN blueprint_id INTEGER;
            ALTER TABLE industry_jobs ADD COLUMN cost REAL;
            CREATE TABLE IF NOT EXISTS job_valuations (
              job_id INTEGER PRIMARY KEY,
              region_id INTEGER NOT NULL,
              valued_at REAL NOT NULL,
              product_unit_price REAL,
              product_price_day REAL,
              material_value REAL,
              materials_without_price INTEGER NOT NULL,
              material_efficiency INTEGER NOT NULL,
              material_efficiency_source TEXT NOT NULL
            );
            PRAGMA user_version = 2;
            """
          )
        }
      }
    }
    if version < 3 {
      try mapped {
        try database.transaction {
          try database.execute(
            """
            CREATE TABLE IF NOT EXISTS job_blueprint_copy_costs (
              job_id INTEGER PRIMARY KEY,
              valued_at REAL NOT NULL,
              blueprint_kind TEXT NOT NULL,
              average_price_per_run REAL,
              offer_count INTEGER NOT NULL,
              cost REAL NOT NULL
            );
            PRAGMA user_version = 3;
            """
          )
        }
      }
    }
    if version < 4 {
      try mapped {
        try database.transaction {
          try database.execute(
            """
            ALTER TABLE job_valuations
              ADD COLUMN rule_version INTEGER NOT NULL DEFAULT 1;
            PRAGMA user_version = 4;
            """
          )
        }
      }
    }
    if version < 5 {
      try mapped {
        try database.transaction {
          try database.execute(
            """
            ALTER TABLE job_valuations ADD COLUMN own_material_value REAL;
            ALTER TABLE job_valuations
              ADD COLUMN own_cost_material_count INTEGER NOT NULL DEFAULT 0;
            PRAGMA user_version = 5;
            """
          )
        }
      }
    }
    if version < 6 {
      try mapped {
        try database.transaction {
          try database.execute(
            """
            ALTER TABLE industry_jobs ADD COLUMN facility_id INTEGER;
            ALTER TABLE job_valuations
              ADD COLUMN material_multiplier REAL NOT NULL DEFAULT 1;
            ALTER TABLE job_valuations
              ADD COLUMN material_multiplier_source TEXT NOT NULL DEFAULT 'none';
            ALTER TABLE job_blueprint_copy_costs
              ADD COLUMN cost_source TEXT NOT NULL DEFAULT 'contracts';
            ALTER TABLE job_blueprint_copy_costs
              ADD COLUMN rule_version INTEGER NOT NULL DEFAULT 1;
            UPDATE job_blueprint_copy_costs SET cost_source = 'original'
              WHERE blueprint_kind = 'original';
            PRAGMA user_version = 6;
            """
          )
        }
      }
    }
    if version < 7 {
      try mapped {
        try database.transaction {
          try database.execute(
            """
            ALTER TABLE industry_jobs ADD COLUMN solar_system_id INTEGER;
            ALTER TABLE industry_jobs ADD COLUMN facility_name TEXT;
            PRAGMA user_version = 7;
            """
          )
        }
      }
    }
  }

  private static func createVersion1(_ database: TradeLogbookSQLiteDatabase) throws {
    try mapped {
      try database.transaction {
        try database.execute(
          """
          CREATE TABLE IF NOT EXISTS industry_jobs (
            job_id INTEGER PRIMARY KEY,
            character_id INTEGER NOT NULL,
            character_name TEXT NOT NULL,
            activity_id INTEGER NOT NULL,
            blueprint_type_id INTEGER NOT NULL,
            product_type_id INTEGER,
            runs INTEGER NOT NULL,
            successful_runs INTEGER,
            status TEXT NOT NULL,
            start_date REAL,
            end_date REAL NOT NULL,
            completed_date REAL,
            first_seen_at REAL NOT NULL,
            last_seen_at REAL NOT NULL
          );
          CREATE INDEX IF NOT EXISTS idx_industry_jobs_character
            ON industry_jobs(character_id);
          PRAGMA user_version = 1;
          """
        )
      }
    }
  }

  /// The shared SQLite access reports its own error type; this store
  /// reports its own one.
  private static func mapped<T>(_ body: () throws -> T) throws -> T {
    do {
      return try body()
    } catch TradeLogbookStoreError.database(let message) {
      throw IndustryJobHistoryStoreError.database(message)
    } catch TradeLogbookStoreError.invalidRow {
      throw IndustryJobHistoryStoreError.invalidRow
    }
  }
}
