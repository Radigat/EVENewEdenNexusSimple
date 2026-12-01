import CSQLite
import EVEStaticDataKit
import Foundation

public enum StaticCatalogError: Error, Equatable, Sendable {
  case database(String)
  case noActiveCatalog
  case missingBuild(Int)
  case invalidPointer
}

public struct ItemTypeSearchResult: Identifiable, Equatable, Sendable {
  public let id: Int64
  public let name: String

  public init(id: Int64, name: String) {
    self.id = id
    self.name = name
  }
}

public enum ItemTypeNameLanguage: String, Codable, Equatable, Sendable {
  case english
  case german
}

/// Exact lookup of a pasted item name. English SDE names win over German
/// client names; a German match always reports the English SDE name.
public enum ItemTypeNameResolution: Equatable, Sendable {
  case resolved(typeID: Int64, name: String, language: ItemTypeNameLanguage)
  case ambiguous([Int64])
  case unknown
  /// No English match and the active catalog (adapter 6 or older) has no
  /// German names; a same-build SDE reimport adds them.
  case localizedNamesUnavailable
}

public struct ManufacturingProductSearchResult: Identifiable, Equatable,
  Sendable
{
  public let id: Int64
  public let name: String
  public let outputPerRun: Int64
  public let blueprintTypeID: Int64?
  public let categoryName: String?
  public let groupName: String?
  public let metaGroupID: Int64?
  public let techLevel: Int?

  public init(
    id: Int64,
    name: String,
    outputPerRun: Int64,
    blueprintTypeID: Int64? = nil,
    categoryName: String? = nil,
    groupName: String? = nil,
    metaGroupID: Int64? = nil,
    techLevel: Int? = nil
  ) {
    self.id = id
    self.name = name
    self.outputPerRun = outputPerRun
    self.blueprintTypeID = blueprintTypeID
    self.categoryName = categoryName
    self.groupName = groupName
    self.metaGroupID = metaGroupID
    self.techLevel = techLevel
  }
}

/// Catalogs built before adapter v5 carry no market tree. They remain fully
/// usable for industry; only the market groups need a same-build reimport.
public enum MarketGroupCatalogAvailability: String, Equatable, Sendable {
  case available
  case requiresSDEReimport
}

/// One node of the SDE market browser tree.
public struct MarketGroupDefinition: Identifiable, Equatable, Sendable {
  public let id: Int64
  public let parentID: Int64?
  public let name: String
  public let hasTypes: Bool

  public init(id: Int64, parentID: Int64?, name: String, hasTypes: Bool) {
    self.id = id
    self.parentID = parentID
    self.name = name
    self.hasTypes = hasTypes
  }
}

public struct MarketGroupCatalogSnapshot: Equatable, Sendable {
  public let availability: MarketGroupCatalogAvailability
  public let groups: [MarketGroupDefinition]
  public let source: SourceIdentity

  public init(
    availability: MarketGroupCatalogAvailability,
    groups: [MarketGroupDefinition],
    source: SourceIdentity
  ) {
    self.availability = availability
    self.groups = groups
    self.source = source
  }
}

/// A published, market-listed item type. `packagedVolume` stays nil when the
/// SDE has no packaged volume; the assembled volume is never substituted.
public struct TradeCatalogItem: Identifiable, Equatable, Sendable {
  public let id: Int64
  public let name: String
  public let marketGroupID: Int64
  public let packagedVolume: Double?

  public init(
    id: Int64,
    name: String,
    marketGroupID: Int64,
    packagedVolume: Double?
  ) {
    self.id = id
    self.name = name
    self.marketGroupID = marketGroupID
    self.packagedVolume = packagedVolume
  }
}

public struct TradeCatalogItemsSnapshot: Equatable, Sendable {
  public let availability: MarketGroupCatalogAvailability
  public let rootMarketGroupID: Int64
  public let items: [TradeCatalogItem]
  public let source: SourceIdentity

  public init(
    availability: MarketGroupCatalogAvailability,
    rootMarketGroupID: Int64,
    items: [TradeCatalogItem],
    source: SourceIdentity
  ) {
    self.availability = availability
    self.rootMarketGroupID = rootMarketGroupID
    self.items = items
    self.source = source
  }
}

public protocol MarketGroupCatalogQuerying: Sendable {
  func marketGroups() async throws -> MarketGroupCatalogSnapshot
  func tradeItems(inMarketGroupSubtree rootID: Int64) async throws
    -> TradeCatalogItemsSnapshot
  func searchTradeItems(matching query: String, limit: Int) async throws
    -> [TradeCatalogItem]
}

public actor SQLiteStaticCatalog: IndustryCatalogQuerying,
  MaterialPurchaseCatalogQuerying, MoonMaterialCatalogQuerying,
  MineralMaterialCatalogQuerying, MarketGroupCatalogQuerying,
  StaticDataCatalogStoring, StaticDataCatalogStaging,
  StaticDataCatalogStreamingStaging, StaticDataCatalogStreamingStoring,
  ActiveSDEVersionReading, StaticDataCatalogRollingBack,
  SDEPromotionSafetyBackingUp
{
  private static let catalogAdapterVersion = 7

  private struct ActivePointer: Codable, Sendable {
    let buildNumber: Int
    let contentSHA256: String
    let fileName: String
  }

  private let rootURL: URL
  private let fileManager: FileManager
  private var activePointerCache: ActivePointer?
  private var activeDatabaseCache:
    (
      fileName: String, database: SQLiteDatabase
    )?
  private var rollbackPointerCache: ActivePointer?
  /// Complete manufacturing/reaction definitions of one immutable catalog
  /// file; a different active file replaces the entry.
  private var completeDefinitionsCache:
    [BlueprintActivityDefinition.Kind: (
      fileName: String, definitions: [BlueprintDefinition]
    )] = [:]
  /// Planner build link index of one immutable catalog file.
  private var plannerBuildTargetsCache:
    (
      fileName: String, targets: [Int64: Int64]
    )?

  public init(
    rootURL: URL,
    fileManager: FileManager = .default
  ) {
    self.rootURL = rootURL
    self.fileManager = fileManager
  }

  public func activate(_ snapshot: StaticDataCatalogSnapshot) async throws
    -> StaticDataActivationResult
  {
    try ensureDirectories()
    let fileName = Self.currentCatalogFileName(
      buildNumber: snapshot.buildNumber,
      contentSHA256: snapshot.contentSHA256
    )
    let destination = catalogsURL.appendingPathComponent(fileName)
    let reused = fileManager.fileExists(atPath: destination.path)
    if !reused {
      let temporary = stagingURL.appendingPathComponent(
        "activation-\(UUID().uuidString).sqlite"
      )
      try write(snapshot: snapshot, to: temporary)
      try validateDatabase(at: temporary)
      try fileManager.moveItem(at: temporary, to: destination)
    }
    try writePointer(
      ActivePointer(
        buildNumber: snapshot.buildNumber,
        contentSHA256: snapshot.contentSHA256,
        fileName: fileName
      )
    )
    return StaticDataActivationResult(
      buildNumber: snapshot.buildNumber,
      contentSHA256: snapshot.contentSHA256,
      counts: snapshot.counts,
      reusedExistingVersion: reused
    )
  }

  public func validateInIsolatedStore(
    _ snapshot: StaticDataCatalogSnapshot,
    operationID: UUID
  ) async throws -> SDEStagingValidationResult {
    try ensureDirectories()
    let url = stagingURL.appendingPathComponent(
      "\(operationID.uuidString).sqlite"
    )
    if fileManager.fileExists(atPath: url.path) {
      try fileManager.removeItem(at: url)
    }
    try write(snapshot: snapshot, to: url)
    try validateDatabase(at: url)
    return SDEStagingValidationResult(
      buildNumber: snapshot.buildNumber,
      counts: snapshot.counts,
      reopenedSuccessfully: true
    )
  }

  public func cleanup(operationID: UUID) async throws {
    let url = stagingURL.appendingPathComponent(
      "\(operationID.uuidString).sqlite"
    )
    if fileManager.fileExists(atPath: url.path) {
      try fileManager.removeItem(at: url)
    }
  }

  public func validateStreamingInIsolatedStore(
    packageURL: URL,
    mapper: any StaticDataCatalogStreamingMapping,
    batchSize: Int,
    operationID: UUID
  ) async throws -> SDEStagingValidationResult {
    try ensureDirectories()
    let url = stagingURL.appendingPathComponent(
      "\(operationID.uuidString).sqlite"
    )
    if fileManager.fileExists(atPath: url.path) {
      try fileManager.removeItem(at: url)
    }
    let metadata = try await mapper.packageMetadata(at: packageURL)
    let writer = try SQLiteBatchWriter(url: url)
    let result = try await mapper.streamStagingPackage(
      at: packageURL,
      batchSize: batchSize
    ) { batch in
      try await writer.append(batch)
    }
    guard result.metadata == metadata else {
      throw StaticCatalogError.database("stream-metadata-mismatch")
    }
    try await writer.finalize(metadata: metadata, counts: result.counts)
    await writer.close()
    try validateDatabase(at: url)
    return SDEStagingValidationResult(
      buildNumber: metadata.buildNumber,
      counts: result.counts,
      reopenedSuccessfully: true
    )
  }

  public func activateStreaming(
    packageURL: URL,
    mapper: any StaticDataCatalogStreamingMapping,
    batchSize: Int
  ) async throws -> StaticDataActivationResult {
    try ensureDirectories()
    let metadata = try await mapper.packageMetadata(at: packageURL)
    let fileName = Self.currentCatalogFileName(
      buildNumber: metadata.buildNumber,
      contentSHA256: metadata.contentSHA256
    )
    let destination = catalogsURL.appendingPathComponent(fileName)
    if fileManager.fileExists(atPath: destination.path) {
      let counts = try readCounts(at: destination)
      try writePointer(
        ActivePointer(
          buildNumber: metadata.buildNumber,
          contentSHA256: metadata.contentSHA256,
          fileName: fileName
        )
      )
      return StaticDataActivationResult(
        buildNumber: metadata.buildNumber,
        contentSHA256: metadata.contentSHA256,
        counts: counts,
        reusedExistingVersion: true
      )
    }

    let temporary = stagingURL.appendingPathComponent(
      "promotion-\(metadata.contentSHA256).sqlite"
    )
    if fileManager.fileExists(atPath: temporary.path) {
      try fileManager.removeItem(at: temporary)
    }
    let writer = try SQLiteBatchWriter(url: temporary)
    do {
      let result = try await mapper.streamStagingPackage(
        at: packageURL,
        batchSize: batchSize
      ) { batch in
        try await writer.append(batch)
      }
      guard result.metadata == metadata else {
        throw StaticCatalogError.database("stream-metadata-mismatch")
      }
      try await writer.finalize(metadata: metadata, counts: result.counts)
      await writer.close()
      try validateDatabase(at: temporary)
      try fileManager.moveItem(at: temporary, to: destination)
      try writePointer(
        ActivePointer(
          buildNumber: metadata.buildNumber,
          contentSHA256: metadata.contentSHA256,
          fileName: fileName
        )
      )
      return StaticDataActivationResult(
        buildNumber: metadata.buildNumber,
        contentSHA256: metadata.contentSHA256,
        counts: result.counts,
        reusedExistingVersion: false
      )
    } catch {
      await writer.close()
      if fileManager.fileExists(atPath: temporary.path) {
        try? fileManager.removeItem(at: temporary)
      }
      throw error
    }
  }

  public func discardStreamingImport(contentSHA256: String) async throws {
    guard Self.isValidContentSHA256(contentSHA256) else {
      throw StaticCatalogError.invalidPointer
    }
    try ensureDirectories()
    let candidates = try fileManager.contentsOfDirectory(
      at: stagingURL,
      includingPropertiesForKeys: nil
    ).filter {
      $0.lastPathComponent.contains(contentSHA256)
        && $0.pathExtension == "sqlite"
    }
    for candidate in candidates {
      try fileManager.removeItem(at: candidate)
    }
  }

  public func activeSDEVersion() async throws -> ActiveSDEVersion? {
    guard let pointer = try loadPointer() else { return nil }
    return try ActiveSDEVersion(
      buildNumber: pointer.buildNumber,
      contentSHA256: pointer.contentSHA256
    )
  }

  public func createSafetyBackup(operationID: UUID) async throws -> Bool {
    guard let pointer = try loadPointer() else { return false }
    try ensureDirectories()
    let source = catalogsURL.appendingPathComponent(pointer.fileName)
    guard fileManager.fileExists(atPath: source.path) else {
      throw StaticCatalogError.missingBuild(pointer.buildNumber)
    }
    let destination = backupsURL.appendingPathComponent(
      "\(operationID.uuidString)-\(pointer.fileName)"
    )
    try fileManager.copyItem(at: source, to: destination)
    rollbackPointerCache = pointer
    return true
  }

  public func rollback(toBuildNumber buildNumber: Int) async throws
    -> StaticDataActivationResult
  {
    try ensureDirectories()
    if let rollbackPointerCache,
      rollbackPointerCache.buildNumber == buildNumber
    {
      let rollbackURL = catalogsURL.appendingPathComponent(
        rollbackPointerCache.fileName
      )
      guard fileManager.fileExists(atPath: rollbackURL.path) else {
        throw StaticCatalogError.missingBuild(buildNumber)
      }
      let result = try activationResult(
        buildNumber: buildNumber,
        url: rollbackURL
      )
      try writePointer(rollbackPointerCache)
      self.rollbackPointerCache = nil
      return result
    }
    let candidates = try fileManager.contentsOfDirectory(
      at: catalogsURL,
      includingPropertiesForKeys: nil
    ).filter {
      $0.lastPathComponent.hasPrefix("sde-\(buildNumber)-")
        && $0.pathExtension == "sqlite"
    }
    guard
      let url = candidates.sorted(by: Self.catalogRollbackOrder).last
    else {
      throw StaticCatalogError.missingBuild(buildNumber)
    }
    let result = try activationResult(buildNumber: buildNumber, url: url)
    try writePointer(
      ActivePointer(
        buildNumber: buildNumber,
        contentSHA256: result.contentSHA256,
        fileName: url.lastPathComponent
      )
    )
    return result
  }

  private func activationResult(
    buildNumber: Int,
    url: URL
  ) throws -> StaticDataActivationResult {
    let database = try SQLiteDatabase(url: url)
    let metadata = try database.singleRow(
      "SELECT content_hash, categories, groups_count, item_types, blueprints, activities, materials, products, unresolved FROM metadata LIMIT 1"
    )
    guard metadata.count == 9,
      let hash = metadata[0],
      let categories = Int(metadata[1] ?? ""),
      let groups = Int(metadata[2] ?? ""),
      let types = Int(metadata[3] ?? ""),
      let blueprints = Int(metadata[4] ?? ""),
      let activities = Int(metadata[5] ?? ""),
      let materials = Int(metadata[6] ?? ""),
      let products = Int(metadata[7] ?? ""),
      let unresolved = Int(metadata[8] ?? "")
    else { throw StaticCatalogError.invalidPointer }
    return StaticDataActivationResult(
      buildNumber: buildNumber,
      contentSHA256: hash,
      counts: StaticDataCatalogCounts(
        categories: categories,
        groups: groups,
        itemTypes: types,
        blueprints: blueprints,
        activities: activities,
        materials: materials,
        products: products,
        unresolvedTypeReferences: unresolved
      ),
      reusedExistingVersion: true
    )
  }

  public func consolidationManufacturingDefinition(_ blueprintID: Int64) async throws -> BlueprintDefinition? {
    let database = try activeDatabase()
    guard blueprintID > 0, let product = try database.scalarInt64("SELECT item_type_id FROM blueprint_products WHERE blueprint_type_id = \(blueprintID) AND activity = 'manufacturing' AND resolved = 1 ORDER BY sort_order LIMIT 1") else { return nil }
    return try await productionDefinition(productTypeID: product)
  }

  public func typeID(named name: String) async throws -> Int64? {
    let database = try activeDatabase()
    return try database.scalarInt64(
      "SELECT id FROM item_types WHERE name = \(sql(name)) COLLATE NOCASE AND published = 1 LIMIT 1"
    )
  }

  /// Resolves exact item names, case-insensitive, among published types.
  public func resolveItemTypeNames(
    _ names: [String]
  ) async throws -> [String: ItemTypeNameResolution] {
    let database = try activeDatabase()
    let hasLocalizedNames = try !database.rows(
      """
      SELECT name FROM sqlite_master
      WHERE type = 'table' AND name = 'item_type_localized_names'
      LIMIT 1
      """
    ).isEmpty
    var result: [String: ItemTypeNameResolution] = [:]
    for name in Set(names) {
      let accepted = name.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !accepted.isEmpty else {
        result[name] = .unknown
        continue
      }
      let english = try database.rows(
        """
        SELECT id, name FROM item_types
        WHERE name = \(sql(accepted)) COLLATE NOCASE AND published = 1
        ORDER BY id LIMIT 5
        """
      )
      if let resolution = Self.nameResolution(english, language: .english) {
        result[name] = resolution
        continue
      }
      guard hasLocalizedNames else {
        result[name] = .localizedNamesUnavailable
        continue
      }
      let german = try database.rows(
        """
        SELECT item_types.id, item_types.name
        FROM item_type_localized_names
        JOIN item_types ON item_types.id = item_type_localized_names.type_id
        WHERE item_type_localized_names.language = 'de'
          AND item_type_localized_names.name = \(sql(accepted)) COLLATE NOCASE
          AND item_types.published = 1
        ORDER BY item_types.id LIMIT 5
        """
      )
      result[name] = Self.nameResolution(german, language: .german) ?? .unknown
    }
    return result
  }

  private static func nameResolution(
    _ rows: [[String?]],
    language: ItemTypeNameLanguage
  ) -> ItemTypeNameResolution? {
    let matches: [(Int64, String)] = rows.compactMap { row in
      guard row.count == 2, let id = Int64(row[0] ?? ""), let name = row[1]
      else { return nil }
      return (id, name)
    }
    guard let first = matches.first else { return nil }
    guard matches.count == 1 else { return .ambiguous(matches.map(\.0)) }
    return .resolved(typeID: first.0, name: first.1, language: language)
  }

  public func searchItemTypes(
    matching query: String,
    limit: Int = 30
  ) async throws -> [ItemTypeSearchResult] {
    let accepted = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard accepted.count >= 3 else { return [] }
    let boundedLimit = min(max(1, limit), 100)
    let escaped =
      accepted
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "%", with: "\\%")
      .replacingOccurrences(of: "_", with: "\\_")
    let containsPattern = "%\(escaped)%"
    let prefixPattern = "\(escaped)%"
    let database = try activeDatabase()
    let rows = try database.rows(
      """
      SELECT id, name
      FROM item_types
      WHERE published = 1
        AND name LIKE \(sql(containsPattern)) ESCAPE '\\'
      ORDER BY
        CASE
          WHEN name = \(sql(accepted)) COLLATE NOCASE THEN 0
          WHEN name LIKE \(sql(prefixPattern)) ESCAPE '\\' THEN 1
          ELSE 2
        END,
        length(name),
        name COLLATE NOCASE
      LIMIT \(boundedLimit)
      """
    )
    return rows.compactMap { row in
      guard row.count == 2,
        let id = Int64(row[0] ?? ""),
        let name = row[1]
      else { return nil }
      return ItemTypeSearchResult(id: id, name: name)
    }
  }

  public func searchManufacturingProducts(
    matching query: String,
    limit: Int = 50
  ) async throws -> [ManufacturingProductSearchResult] {
    let accepted = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard accepted.count >= 3 else { return [] }
    let boundedLimit = min(max(1, limit), 100)
    let escaped =
      accepted
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "%", with: "\\%")
      .replacingOccurrences(of: "_", with: "\\_")
    let containsPattern = "%\(escaped)%"
    let prefixPattern = "\(escaped)%"
    let database = try activeDatabase()
    let rows = try database.rows(
      """
      SELECT DISTINCT product_type.id, product_type.name,
             product_category.name, product_group.name,
             product_type.meta_group_id, product_type.tech_level
      FROM blueprint_products p
      JOIN blueprint_activities a
        ON a.blueprint_type_id = p.blueprint_type_id
       AND a.activity = p.activity
      JOIN blueprints b
        ON b.blueprint_type_id = a.blueprint_type_id
      JOIN item_types blueprint_type
        ON blueprint_type.id = b.blueprint_type_id
      JOIN item_types product_type
        ON product_type.id = p.item_type_id
      JOIN groups_table product_group
        ON product_group.id = product_type.group_id
      JOIN categories product_category
        ON product_category.id = product_type.category_id
      WHERE a.activity = 'manufacturing'
        AND p.resolved = 1
        AND p.quantity > 0
        AND blueprint_type.published = 1
        AND product_type.published = 1
        AND product_type.name LIKE \(sql(containsPattern)) ESCAPE '\\'
        AND NOT EXISTS (
          SELECT 1
          FROM blueprint_materials unresolved_material
          WHERE unresolved_material.blueprint_type_id = b.blueprint_type_id
            AND unresolved_material.activity = a.activity
            AND unresolved_material.resolved = 0
        )
      ORDER BY
        CASE
          WHEN product_type.name = \(sql(accepted)) COLLATE NOCASE THEN 0
          WHEN product_type.name LIKE \(sql(prefixPattern)) ESCAPE '\\' THEN 1
          ELSE 2
        END,
        length(product_type.name),
        product_type.name COLLATE NOCASE
      LIMIT \(boundedLimit)
      """
    )
    var results: [ManufacturingProductSearchResult] = []
    results.reserveCapacity(rows.count)
    for row in rows {
      try Task.checkCancellation()
      guard row.count == 6,
        let id = Int64(row[0] ?? ""),
        let name = row[1],
        let definition = try await productionDefinition(
          productTypeID: id,
          requiredActivity: .manufacturing
        ),
        let outputPerRun = definition.activity.products.first(where: {
          $0.typeID == id
        })?.quantity,
        outputPerRun > 0
      else { continue }
      results.append(
        ManufacturingProductSearchResult(
          id: id,
          name: name,
          outputPerRun: outputPerRun,
          blueprintTypeID: definition.blueprintTypeID,
          categoryName: row[2],
          groupName: row[3],
          metaGroupID: row[4].flatMap(Int64.init),
          techLevel: row[5].flatMap(Int.init)
        )
      )
    }
    return results
  }

  /// Every visible type ID that gets the Planner build link, mapped to the
  /// product the Planner builds: a product maps to itself, a manufacturing
  /// blueprint or reaction formula to its product. It uses the filter of
  /// `productionDefinition` restricted to manufacturing and reactions, so a
  /// link appears exactly where the Planner can calculate the product; an
  /// invention result alone (a T2 BPC as product) never qualifies.
  public func plannerBuildTargets() async throws -> [Int64: Int64] {
    guard let pointer = try loadPointer() else {
      throw StaticCatalogError.noActiveCatalog
    }
    if let cached = plannerBuildTargetsCache,
      cached.fileName == pointer.fileName
    {
      return cached.targets
    }
    let database = try activeDatabase()
    let rows = try database.rows(
      """
      SELECT DISTINCT p.blueprint_type_id, p.item_type_id
      FROM blueprint_products p
      JOIN blueprint_activities a
        ON a.blueprint_type_id = p.blueprint_type_id
       AND a.activity = p.activity
      JOIN blueprints b
        ON b.blueprint_type_id = a.blueprint_type_id
      JOIN item_types blueprint_type
        ON blueprint_type.id = b.blueprint_type_id
      JOIN item_types product_type
        ON product_type.id = p.item_type_id
      WHERE a.activity IN ('manufacturing','reaction')
        AND p.resolved = 1
        AND p.quantity > 0
        AND blueprint_type.published = 1
        AND product_type.published = 1
        AND NOT EXISTS (
          SELECT 1
          FROM blueprint_materials unresolved_material
          WHERE unresolved_material.blueprint_type_id = b.blueprint_type_id
            AND unresolved_material.activity = a.activity
            AND unresolved_material.resolved = 0
        )
      ORDER BY p.item_type_id, p.blueprint_type_id
      """
    )
    let pairs = rows.compactMap { row -> (blueprint: Int64, product: Int64)? in
      guard row.count == 2,
        let blueprint = Int64(row[0] ?? ""),
        let product = Int64(row[1] ?? "")
      else { return nil }
      return (blueprint, product)
    }
    var targets: [Int64: Int64] = [:]
    targets.reserveCapacity(pairs.count * 2)
    // Products first, so a product always links to itself.
    for pair in pairs {
      targets[pair.product] = pair.product
    }
    for pair in pairs where targets[pair.blueprint] == nil {
      targets[pair.blueprint] = pair.product
    }
    plannerBuildTargetsCache = (pointer.fileName, targets)
    return targets
  }

  /// The product the build link hands to the Planner for a visible type ID,
  /// or `nil` when the Planner cannot build it from the active SDE.
  public func plannerBuildTarget(displayedTypeID: Int64) async throws
    -> PlannerBuildTarget?
  {
    guard let productTypeID = try await plannerBuildTargets()[displayedTypeID],
      let definition = try await productionDefinition(
        productTypeID: productTypeID
      ),
      definition.activity.kind != .invention,
      let outputPerRun = definition.activity.products.first(where: {
        $0.typeID == productTypeID
      })?.quantity,
      outputPerRun > 0,
      let name = try await typeName(id: productTypeID)
    else { return nil }
    let classification = try await industryClassification(
      productTypeID: productTypeID
    )
    return PlannerBuildTarget(
      product: ManufacturingProductSearchResult(
        id: productTypeID,
        name: name,
        outputPerRun: outputPerRun,
        blueprintTypeID: definition.blueprintTypeID,
        categoryName: classification?.categoryName,
        groupName: classification?.groupName,
        metaGroupID: classification?.metaGroupID,
        techLevel: classification?.techLevel
      ),
      activity: definition.activity.kind
    )
  }

  public func materialPurchaseCatalog(
    for kind: MaterialPurchaseCatalogKind
  ) async throws -> MaterialPurchaseCatalogSnapshot {
    guard let pointer = try loadPointer() else {
      throw StaticCatalogError.noActiveCatalog
    }
    let database = try activeDatabase()
    let typeFilter = kind.includedTypeIDs.map { typeIDs in
      "AND t.id IN (\(typeIDs.sorted().map(String.init).joined(separator: ",")))"
    } ?? ""
    let rows = try database.rows(
      """
      SELECT t.id, t.name
      FROM item_types t
      JOIN groups_table g ON g.id = t.group_id
      WHERE g.name = '\(kind.rawValue)'
        AND t.published = 1
        \(typeFilter)
      ORDER BY t.name COLLATE NOCASE
      """
    )
    let materials: [MaterialPurchaseItem] = rows.compactMap { row in
      guard row.count == 2,
        let typeID = Int64(row[0] ?? ""),
        let name = row[1]
      else { return nil }
      return MaterialPurchaseItem(id: typeID, name: name)
    }
    guard !materials.isEmpty else {
      throw StaticCatalogError.database(kind.missingCatalogDiagnostic)
    }
    return MaterialPurchaseCatalogSnapshot(
      materials: materials,
      source: SourceIdentity(
        provider: "CCP SDE",
        version: String(pointer.buildNumber)
      )
    )
  }

  public func moonMaterials() async throws -> MoonMaterialCatalogSnapshot {
    try await materialPurchaseCatalog(for: .moonMaterials)
  }

  public func minerals() async throws -> MaterialPurchaseCatalogSnapshot {
    try await materialPurchaseCatalog(for: .minerals)
  }

  public func reactionRuleProfile() async throws -> ReactionRuleProfile? {
    let database = try activeDatabase()
    guard
      let json = try database.scalarString(
        "SELECT profile_json FROM reaction_rule_profile LIMIT 1"
      ),
      let data = json.data(using: .utf8)
    else { return nil }
    do {
      return try JSONDecoder().decode(ReactionRuleProfile.self, from: data)
    } catch {
      throw StaticCatalogError.database("invalid-reaction-rule-profile")
    }
  }

  public func typeName(id: Int64) async throws -> String? {
    let database = try activeDatabase()
    return try database.scalarString(
      "SELECT name FROM item_types WHERE id = \(id) LIMIT 1"
    )
  }

  public func typeNames(ids: Set<Int64>) async throws -> [Int64: String] {
    let orderedIDs = ids.filter { $0 > 0 }.sorted()
    guard !orderedIDs.isEmpty else { return [:] }
    let database = try activeDatabase()
    var result: [Int64: String] = [:]
    result.reserveCapacity(orderedIDs.count)
    for start in stride(from: 0, to: orderedIDs.count, by: 500) {
      try Task.checkCancellation()
      let end = min(start + 500, orderedIDs.count)
      let acceptedIDs = orderedIDs[start..<end]
        .map(String.init)
        .joined(separator: ",")
      let rows = try database.rows(
        """
        SELECT id, name
        FROM item_types
        WHERE id IN (\(acceptedIDs))
        """
      )
      for row in rows {
        guard row.count == 2,
          let id = Int64(row[0] ?? ""),
          let name = row[1]
        else { continue }
        result[id] = name
      }
    }
    return result
  }

  public func publicContractItemMetadata(
    typeIDs: Set<Int64>
  ) async throws -> [Int64: PublicContractItemTypeMetadata] {
    guard !typeIDs.isEmpty else { return [:] }
    let database = try activeDatabase()
    var result: [Int64: PublicContractItemTypeMetadata] = [:]
    let sortedTypeIDs = typeIDs.sorted()
    for start in stride(from: 0, to: sortedTypeIDs.count, by: 500) {
      let end = min(start + 500, sortedTypeIDs.count)
      let chunk = sortedTypeIDs[start..<end]
      let acceptedIDs = chunk.map(String.init).joined(separator: ",")
      let rows = try database.rows(
        """
        SELECT t.id, t.name, g.id, g.name, c.id, c.name
        FROM item_types t
        JOIN groups_table g ON g.id = t.group_id
        JOIN categories c ON c.id = t.category_id
        WHERE t.id IN (\(acceptedIDs))
          AND t.published = 1
        """
      )
      for row in rows {
        guard row.count == 6,
          let typeID = Int64(row[0] ?? ""),
          let typeName = row[1],
          let groupID = Int64(row[2] ?? ""),
          let groupName = row[3],
          let categoryID = Int64(row[4] ?? ""),
          let categoryName = row[5]
        else { continue }
        result[typeID] = PublicContractItemTypeMetadata(
          typeID: typeID,
          typeName: typeName,
          groupID: groupID,
          groupName: groupName,
          categoryID: categoryID,
          categoryName: categoryName
        )
      }
    }
    return result
  }

  public func industryClassifications(
    typeIDs: Set<Int64>
  ) async throws -> [Int64: IndustryItemClassification] {
    let orderedIDs = typeIDs.filter { $0 > 0 }.sorted()
    guard !orderedIDs.isEmpty else { return [:] }
    let database = try activeDatabase()
    let hasProductionClassMetadata = try Self.itemTypesHasProductionClassMetadata(
      database
    )
    let productionClassColumns =
      hasProductionClassMetadata ? "t.meta_group_id, t.tech_level" : "NULL, NULL"
    var result: [Int64: IndustryItemClassification] = [:]
    result.reserveCapacity(orderedIDs.count)
    for start in stride(from: 0, to: orderedIDs.count, by: 500) {
      try Task.checkCancellation()
      let end = min(start + 500, orderedIDs.count)
      let acceptedIDs = orderedIDs[start..<end]
        .map(String.init)
        .joined(separator: ",")
      let rows = try database.rows(
        """
        SELECT t.id, c.name, g.name, \(productionClassColumns)
        FROM item_types t
        JOIN groups_table g ON g.id = t.group_id
        JOIN categories c ON c.id = t.category_id
        WHERE t.id IN (\(acceptedIDs))
        """
      )
      for row in rows {
        guard row.count == 5,
          let typeID = Int64(row[0] ?? ""),
          let categoryName = row[1],
          let groupName = row[2]
        else { continue }
        result[typeID] = IndustryItemClassification(
          categoryName: categoryName,
          groupName: groupName,
          manufacturingCategory: Self.manufacturingCategory(
            categoryName: categoryName,
            groupName: groupName
          ),
          metaGroupID: row[3].flatMap(Int64.init),
          techLevel: row[4].flatMap(Int.init)
        )
      }
    }
    return result
  }

  /// First resolved manufacturing product of each blueprint type, in SDE
  /// order, with its output quantity per run. Blueprints without a resolved
  /// manufacturing product (for example reaction formulas) are omitted.
  public func manufacturingProducts(
    blueprintTypeIDs: Set<Int64>
  ) async throws -> [Int64: BlueprintProduct] {
    let orderedIDs = blueprintTypeIDs.filter { $0 > 0 }.sorted()
    guard !orderedIDs.isEmpty else { return [:] }
    let database = try activeDatabase()
    var result: [Int64: BlueprintProduct] = [:]
    result.reserveCapacity(orderedIDs.count)
    for start in stride(from: 0, to: orderedIDs.count, by: 500) {
      try Task.checkCancellation()
      let end = min(start + 500, orderedIDs.count)
      let acceptedIDs = orderedIDs[start..<end]
        .map(String.init)
        .joined(separator: ",")
      let rows = try database.rows(
        """
        SELECT blueprint_type_id, item_type_id, quantity
        FROM blueprint_products
        WHERE blueprint_type_id IN (\(acceptedIDs))
          AND activity = 'manufacturing' AND resolved = 1 AND quantity > 0
        ORDER BY blueprint_type_id, sort_order
        """
      )
      for row in rows {
        guard row.count == 3,
          let blueprintTypeID = Int64(row[0] ?? ""),
          let productTypeID = Int64(row[1] ?? ""),
          let quantity = Int64(row[2] ?? ""),
          result[blueprintTypeID] == nil
        else { continue }
        result[blueprintTypeID] = BlueprintProduct(
          typeID: productTypeID,
          quantity: quantity,
          probability: nil
        )
      }
    }
    return result
  }

  public func packagedVolume(typeID: Int64) async throws -> Double? {
    let database = try activeDatabase()
    let row = try database.singleRow(
      """
      SELECT packaged_volume
      FROM item_types
      WHERE id = \(typeID) AND published = 1
      LIMIT 1
      """
    )
    guard let raw = row.first ?? nil,
      let volume = Double(raw),
      volume.isFinite,
      volume >= 0
    else { return nil }
    return volume
  }

  public func packagedVolumes(typeIDs: Set<Int64>) async throws
    -> [Int64: Double]
  {
    let accepted = typeIDs.filter { $0 > 0 }.sorted()
    guard !accepted.isEmpty else { return [:] }
    let database = try activeDatabase()
    var result: [Int64: Double] = [:]
    for start in stride(from: 0, to: accepted.count, by: 500) {
      let ids = accepted[start..<min(start + 500, accepted.count)]
        .map(String.init).joined(separator: ",")
      for row in try database.rows(
        "SELECT id, packaged_volume FROM item_types WHERE published = 1 AND id IN (\(ids))"
      ) {
        guard row.count == 2, let id = Int64(row[0] ?? ""),
          let volume = Double(row[1] ?? ""), volume.isFinite, volume >= 0
        else { continue }
        result[id] = volume
      }
    }
    return result
  }

  public func compressedOreOptions(
    producing materialTypeIDs: Set<Int64>
  ) async throws -> [CompressedOreOption] {
    let accepted = materialTypeIDs.filter { $0 > 0 }.sorted()
    guard !accepted.isEmpty else { return [] }
    let database = try activeDatabase()
    let ids = accepted.map(String.init).joined(separator: ",")
    let rows = try database.rows(
      """
      SELECT source.id, source.name, source.portion_size,
             source.packaged_volume, tm.reprocessing_skill_type_id,
             tm.material_type_id, tm.quantity
      FROM type_materials tm
      JOIN item_types source ON source.id = tm.source_type_id
      WHERE source.published = 1
        AND source.name LIKE 'Compressed %'
        AND EXISTS (
          SELECT 1 FROM type_materials relevant
          WHERE relevant.source_type_id = tm.source_type_id
            AND relevant.material_type_id IN (\(ids))
        )
      ORDER BY source.id, tm.sort_order, tm.material_type_id
      """
    )
    let active = try await activeSDEVersion()
    let sourceIdentity = SourceIdentity(
      provider: "CCP SDE typeMaterials",
      version: String(active?.buildNumber ?? 0)
    )
    struct Pending {
      let name: String
      let portionSize: Int64
      let packagedVolume: Double?
      let skillTypeID: Int64?
      var outputs: [ReprocessingMaterialOutput]
    }
    var pending: [Int64: Pending] = [:]
    for row in rows {
      guard row.count == 7,
        let typeID = Int64(row[0] ?? ""),
        let name = row[1],
        let portionSize = Int64(row[2] ?? ""), portionSize > 0,
        let materialTypeID = Int64(row[5] ?? ""),
        let quantity = Int64(row[6] ?? ""), quantity > 0
      else { continue }
      let output = ReprocessingMaterialOutput(
        typeID: materialTypeID,
        quantity: quantity
      )
      if var existing = pending[typeID] {
        existing.outputs.append(output)
        pending[typeID] = existing
      } else {
        let volume = row[3].flatMap(Double.init)
        pending[typeID] = Pending(
          name: name,
          portionSize: portionSize,
          packagedVolume:
            volume?.isFinite == true && (volume ?? -1) >= 0 ? volume : nil,
          skillTypeID: row[4].flatMap(Int64.init),
          outputs: [output]
        )
      }
    }
    return pending.map { typeID, value in
      CompressedOreOption(
        typeID: typeID,
        name: value.name,
        portionSize: value.portionSize,
        packagedVolume: value.packagedVolume,
        reprocessingSkillTypeID: value.skillTypeID,
        kind: Self.reprocessableMaterialKind(
          skillTypeID: value.skillTypeID
        ),
        outputs: value.outputs,
        source: sourceIdentity
      )
    }.sorted {
      $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
  }

  public func scienceSkills() async throws -> [ScienceSkillDefinition] {
    let database = try activeDatabase()
    let active = try await activeSDEVersion()
    let source = SourceIdentity(
      provider: "CCP SDE",
      version: String(active?.buildNumber ?? 0)
    )
    return try database.rows(
      """
      SELECT t.id, t.name
      FROM item_types t
      JOIN groups_table g ON g.id = t.group_id
      JOIN categories c ON c.id = t.category_id
      WHERE c.name = 'Skill'
        AND g.name = 'Science'
        AND t.published = 1
      ORDER BY t.name COLLATE NOCASE
      """
    ).compactMap { row in
      guard row.count == 2,
        let typeID = Int64(row[0] ?? ""),
        let name = row[1]
      else { return nil }
      return ScienceSkillDefinition(
        typeID: typeID,
        name: name,
        source: source
      )
    }
  }

  public func industryFacilityReferences() async throws
    -> IndustryFacilityReferenceSnapshot
  {
    guard let pointer = try loadPointer() else {
      throw StaticCatalogError.noActiveCatalog
    }
    let database = try activeDatabase()
    let source = SourceIdentity(
      provider: "CCP SDE",
      version: String(pointer.buildNumber)
    )
    let structureRows = try database.rows(
      """
      SELECT id, name, group_id
      FROM item_types
      WHERE published = 1
        AND group_id IN (1404, 1406, 1657)
      ORDER BY name COLLATE NOCASE
      """
    )
    let rigRows = try database.rows(
      """
      SELECT id, name
      FROM item_types
      WHERE published = 1
        AND name LIKE 'Standup %-Set %'
        AND name NOT LIKE '% Blueprint'
        AND (
          name LIKE '% Manufacturing %'
          OR name LIKE '% Reactor %'
          OR name LIKE '% Invention %'
          OR name LIKE '% Blueprint Copy %'
          OR name LIKE '% ME Research %'
          OR name LIKE '% TE Research %'
          OR name LIKE '% Asteroid Ore Grading Processor %'
          OR name LIKE '% Ice Grading Processor %'
          OR name LIKE '% Moon Ore Grading Processor %'
          OR name LIKE '% Reprocessing Monitor %'
        )
        AND name NOT LIKE '% Thukker %'
      ORDER BY name COLLATE NOCASE
      """
    )
    let serviceRows = try database.rows(
      """
      SELECT id, name
      FROM item_types
      WHERE published = 1
        AND group_id IN (1322, 1415)
      ORDER BY name COLLATE NOCASE
      """
    )
    let namedStructures = Self.namedTypes(from: structureRows)
    let namedRigs = Self.namedTypes(from: rigRows)
    let namedServices = Self.namedTypes(from: serviceRows)
    let structureGroupIDs: [Int64: Int64] = Dictionary(
      uniqueKeysWithValues: structureRows.compactMap { row in
        guard row.count >= 3,
          let typeID = Int64(row[0] ?? ""),
          let groupID = Int64(row[2] ?? "")
        else { return nil }
        return (typeID, groupID)
      }
    )
    let requestedTypeIDs = Set(namedStructures.keys)
      .union(namedRigs.keys)
      .union(namedServices.keys)
    let dogma = try await loadTypeDogma(
      typeIDs: requestedTypeIDs,
      pointer: pointer
    )

    let structures = namedStructures.compactMap {
      typeID,
      name -> IndustryStructureDefinition? in
      guard
        let attributes = dogma[typeID],
        let rawSize = attributes[1_547],
        let size = IndustryStructureSize(rawValue: Int(rawSize)),
        let rawSlots = attributes[1_137]
      else { return nil }
      return IndustryStructureDefinition(
        typeID: typeID,
        name: name,
        size: size,
        rigSlots: max(0, Int(rawSlots)),
        manufacturingMaterialBonusPercent:
          Self.percentReduction(attributes[2_600]),
        manufacturingTimeBonusPercent:
          Self.percentReduction(attributes[2_602]),
        jobCostMultiplier: attributes[2_601] ?? 1,
        source: source,
        groupID: structureGroupIDs[typeID],
        reprocessingEfficiencyBonusPercent: attributes[2_722]
      )
    }.sorted {
      $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }

    let rigs = namedRigs.compactMap {
      typeID,
      name -> IndustryRigDefinition? in
      guard
        let attributes = dogma[typeID],
        let rawSize = attributes[1_547],
        let size = IndustryStructureSize(rawValue: Int(rawSize)),
        let lowSecurityMultiplier = attributes[2_356],
        let nullSecurityMultiplier = attributes[2_357]
      else { return nil }
      let isReaction = name.localizedCaseInsensitiveContains("Reactor")
      let isAsteroidReprocessing =
        name.localizedCaseInsensitiveContains(
          "Asteroid Ore Grading Processor"
        )
      let isMoonReprocessing =
        name.localizedCaseInsensitiveContains("Moon Ore Grading Processor")
      let isIceReprocessing =
        name.localizedCaseInsensitiveContains("Ice Grading Processor")
      let isGeneralReprocessing =
        name.localizedCaseInsensitiveContains("Reprocessing Monitor")
      let scienceActivities = Self.scienceActivities(forRigName: name)
      let isScience = !scienceActivities.isEmpty
      let isReprocessing =
        isAsteroidReprocessing || isMoonReprocessing
        || isIceReprocessing || isGeneralReprocessing
      let materialAttribute =
        isReaction ? 2_714 : (isScience || isReprocessing ? 0 : 2_594)
      let timeAttribute =
        isReaction ? 2_713 : (isReprocessing ? 0 : 2_593)
      let rawMaterial = attributes[Int64(materialAttribute)] ?? 0
      let rawTime = attributes[Int64(timeAttribute)] ?? 0
      let rawJobCost = isScience ? (attributes[2_595] ?? 0) : 0
      return IndustryRigDefinition(
        typeID: typeID,
        name: name,
        size: size,
        manufacturingCategories:
          isReaction || isScience
          ? [] : Self.manufacturingCategories(forRigName: name),
        isReactionRig: isReaction,
        materialBonusPercent: abs(rawMaterial),
        timeBonusPercent: abs(rawTime),
        lowSecurityMultiplier: lowSecurityMultiplier,
        nullSecurityMultiplier: nullSecurityMultiplier,
        source: source,
        scienceActivities: scienceActivities,
        jobCostBonusPercent: abs(rawJobCost),
        normalOreYieldMultiplier:
          isAsteroidReprocessing || isGeneralReprocessing
          ? attributes[717] : nil,
        moonOreYieldMultiplier:
          isMoonReprocessing || isGeneralReprocessing
          ? attributes[717] : nil,
        iceYieldMultiplier:
          isIceReprocessing || isGeneralReprocessing
          ? attributes[717] : nil
      )
    }.sorted {
      $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
    let knownStructureTypeIDs = Set(namedStructures.keys)
    let services = namedServices.compactMap {
      typeID,
      name -> IndustryServiceModuleDefinition? in
      guard let attributes = dogma[typeID] else { return nil }
      let activities = Self.serviceActivities(forModuleName: name)
      guard !activities.isEmpty else { return nil }
      let compatibleGroupIDs = [1_298, 1_299, 1_300].compactMap {
        attributeID -> Int64? in
        guard let value = attributes[Int64(attributeID)] else { return nil }
        let accepted = Int64(value)
        return [1_404, 1_406, 1_657].contains(accepted)
          ? accepted : nil
      }
      let compatibleTypeIDs = [1_302, 1_303, 1_304, 1_305].compactMap {
        attributeID -> Int64? in
        guard let value = attributes[Int64(attributeID)] else { return nil }
        let accepted = Int64(value)
        return knownStructureTypeIDs.contains(accepted) ? accepted : nil
      }
      return IndustryServiceModuleDefinition(
        typeID: typeID,
        name: name,
        activities: activities,
        compatibleStructureGroupIDs: compatibleGroupIDs,
        compatibleStructureTypeIDs: compatibleTypeIDs,
        normalOreYieldMultiplier:
          attributes[2_444] ?? attributes[717],
        moonOreYieldMultiplier:
          attributes[2_445] ?? attributes[717],
        iceYieldMultiplier:
          attributes[2_448] ?? attributes[717],
        gasYieldMultiplier: attributes[3_262],
        source: source
      )
    }.sorted {
      $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
    return IndustryFacilityReferenceSnapshot(
      structures: structures,
      rigs: rigs,
      source: source,
      serviceModules: services
    )
  }

  public func industryClassification(productTypeID: Int64) async throws
    -> IndustryItemClassification?
  {
    let database = try activeDatabase()
    let hasProductionClassMetadata = try Self.itemTypesHasProductionClassMetadata(
      database
    )
    let productionClassColumns =
      hasProductionClassMetadata ? "t.meta_group_id, t.tech_level" : "NULL, NULL"
    let rows = try database.rows(
      """
      SELECT c.name, g.name, \(productionClassColumns)
      FROM item_types t
      JOIN groups_table g ON g.id = t.group_id
      JOIN categories c ON c.id = t.category_id
      WHERE t.id = \(productTypeID)
      LIMIT 1
      """
    )
    guard let row = rows.first, row.count == 4,
      let categoryName = row[0], let groupName = row[1]
    else { return nil }
    return IndustryItemClassification(
      categoryName: categoryName,
      groupName: groupName,
      manufacturingCategory: Self.manufacturingCategory(
        categoryName: categoryName,
        groupName: groupName
      ),
      metaGroupID: row[2].flatMap(Int64.init),
      techLevel: row[3].flatMap(Int.init)
    )
  }

  private static func itemTypesHasProductionClassMetadata(
    _ database: SQLiteDatabase
  ) throws -> Bool {
    let columns = Set(
      try database.rows("PRAGMA table_info(item_types)").compactMap { row in
        row.count > 1 ? row[1] : nil
      }
    )
    return columns.contains("meta_group_id") && columns.contains("tech_level")
  }

  static func manufacturingCategory(
    categoryName: String,
    groupName: String
  ) -> ManufacturingCategory {
    let category = categoryName.lowercased()
    let group = groupName.lowercased()
    if category.contains("structure") || group.contains("fuel block") {
      return .structures
    }
    guard category == "ship" else { return .module }
    // Freighters and jump freighters are capital hulls, but EVE builds and rigs them as large
    // ships, so they follow the large-ship facility assignment (owner decision 2026-10-19).
    let capitalTerms = [
      "carrier", "dreadnought", "force auxiliary", "supercarrier", "titan",
      "capital industrial",
    ]
    if capitalTerms.contains(where: group.contains) { return .capital }
    let largeTerms = ["battleship", "black ops", "marauder", "freighter"]
    if largeTerms.contains(where: group.contains) { return .large }
    let mediumTerms = [
      "cruiser", "battlecruiser", "industrial command", "logistics",
      "recon ship",
    ]
    if mediumTerms.contains(where: group.contains) { return .medium }
    return .small
  }

  private static func reprocessableMaterialKind(
    skillTypeID: Int64?
  ) -> ReprocessableMaterialKind {
    switch skillTypeID {
    case .some(46_152...46_156):
      return .moonOre
    case .some(18_025):
      return .ice
    case .some:
      return .asteroidOre
    case .none:
      return .unknown
    }
  }

  private static func namedTypes(
    from rows: [[String?]]
  ) -> [Int64: String] {
    Dictionary(
      uniqueKeysWithValues: rows.compactMap { row in
        guard row.count >= 2,
          let typeID = Int64(row[0] ?? ""),
          let name = row[1]
        else { return nil }
        return (typeID, name)
      }
    )
  }

  private static func manufacturingCategories(
    forRigName name: String
  ) -> [ManufacturingCategory] {
    let accepted = name.lowercased()
    if accepted.contains("ship manufacturing")
      && !accepted.contains("small")
      && !accepted.contains("medium")
      && !accepted.contains("large")
    {
      return [.small, .medium, .large, .capital]
    }
    if accepted.contains("small ship") { return [.small] }
    if accepted.contains("medium ship") { return [.medium] }
    if accepted.contains("large ship") { return [.large] }
    if accepted.contains("capital ship") { return [.capital] }
    if accepted.contains("structure and component") {
      return [.structures, .module]
    }
    if accepted.contains("structure manufacturing") {
      return [.structures]
    }
    return [.module]
  }

  private static func scienceActivities(
    forRigName name: String
  ) -> [IndustryActivitySystem] {
    let accepted = name.lowercased()
    if accepted.contains("invention") { return [.invention] }
    if accepted.contains("blueprint copy") { return [.copying] }
    if accepted.contains("me research") { return [.materialResearch] }
    if accepted.contains("te research") { return [.timeResearch] }
    return []
  }

  private static func serviceActivities(
    forModuleName name: String
  ) -> [IndustryFacilityServiceActivity] {
    let accepted = name.lowercased()
    if accepted.contains("invention lab") {
      return [.invention]
    }
    if accepted.contains("research lab") {
      return [.copying, .materialResearch, .timeResearch]
    }
    if accepted.contains("reprocessing facility") {
      return [.reprocessing]
    }
    if accepted.contains("reactor") {
      return [.reaction]
    }
    if accepted.contains("manufacturing plant")
      || accepted.contains("shipyard")
    {
      return [.manufacturing]
    }
    return []
  }

  private static func percentReduction(_ multiplier: Double?) -> Double {
    guard let multiplier else { return 0 }
    return max(0, (1 - multiplier) * 100)
  }

  private func loadTypeDogma(
    typeIDs: Set<Int64>,
    pointer: ActivePointer
  ) async throws -> [Int64: [Int64: Double]] {
    let stopwatch = PerformanceStopwatch("sde.type-dogma")
    let database = try activeDatabase()
    let hasTypeDogmaTable = try !database.rows(
      """
      SELECT name FROM sqlite_master
      WHERE type = 'table' AND name = 'type_dogma'
      LIMIT 1
      """
    ).isEmpty
    guard hasTypeDogmaTable else {
      // Catalog adapters before 6 keep reading the package's typeDogma file.
      let result = try await streamTypeDogma(typeIDs: typeIDs, pointer: pointer)
      stopwatch.finish("source=package types=\(result.count)")
      return result
    }
    let accepted = typeIDs.sorted()
    let decoder = JSONDecoder()
    var result: [Int64: [Int64: Double]] = [:]
    for start in stride(from: 0, to: accepted.count, by: 500) {
      let ids = accepted[start..<min(start + 500, accepted.count)]
        .map(String.init).joined(separator: ",")
      for row in try database.rows(
        "SELECT type_id, attributes_json FROM type_dogma WHERE type_id IN (\(ids))"
      ) {
        guard row.count == 2, let typeID = Int64(row[0] ?? ""),
          let json = row[1]
        else { continue }
        let attributes = try decoder.decode(
          [TypeDogmaRecord.Attribute].self,
          from: Data(json.utf8)
        )
        result[typeID] = Dictionary(
          uniqueKeysWithValues: attributes.map {
            ($0.attributeID, $0.value)
          }
        )
      }
    }
    stopwatch.finish("source=table types=\(result.count)")
    return result
  }

  private func streamTypeDogma(
    typeIDs: Set<Int64>,
    pointer: ActivePointer
  ) async throws -> [Int64: [Int64: Double]] {
    let packageURL = try activePackageURL(pointer: pointer)
    let typeDogmaURL = packageURL.appendingPathComponent("typeDogma.jsonl")
    let handle = try FileHandle(forReadingFrom: typeDogmaURL)
    defer { try? handle.close() }
    let decoder = JSONDecoder()
    var result: [Int64: [Int64: Double]] = [:]
    for try await line in handle.bytes.lines {
      try Task.checkCancellation()
      let record = try decoder.decode(
        TypeDogmaRecord.self,
        from: Data(line.utf8)
      )
      guard typeIDs.contains(record.typeID) else { continue }
      result[record.typeID] = Dictionary(
        uniqueKeysWithValues: record.attributes.map {
          ($0.attributeID, $0.value)
        }
      )
      if result.count == typeIDs.count { break }
    }
    return result
  }

  private func activePackageURL(pointer: ActivePointer) throws -> URL {
    let packagesURL =
      rootURL.deletingLastPathComponent()
      .appendingPathComponent("packages", isDirectory: true)
    let candidates = try fileManager.contentsOfDirectory(
      at: packagesURL,
      includingPropertiesForKeys: [.isDirectoryKey],
      options: [.skipsHiddenFiles]
    )
    for candidate in candidates
    where candidate.pathExtension == "evesde" {
      let manifestURL = candidate.appendingPathComponent("manifest.json")
      guard
        let data = try? Data(contentsOf: manifestURL),
        let manifest = try? JSONDecoder().decode(
          MinimalPackageManifest.self,
          from: data
        ),
        manifest.snapshot.buildNumber == pointer.buildNumber,
        manifest.snapshot.contentSHA256 == pointer.contentSHA256
      else { continue }
      return candidate
    }
    throw StaticCatalogError.missingBuild(pointer.buildNumber)
  }

  public func blueprintResearchDefinition(blueprintTypeID: Int64) async throws
    -> BlueprintResearchDefinition?
  {
    let database = try activeDatabase()
    let header = try database.singleRow(
      """
      SELECT t.name, t.base_price
      FROM blueprints b
      JOIN item_types t ON t.id = b.blueprint_type_id
      WHERE b.blueprint_type_id = \(blueprintTypeID)
        AND t.published = 1
      LIMIT 1
      """
    )
    guard
      header.count == 2,
      let blueprintName = header[0]
    else { return nil }

    func materials(activity: String) throws -> [BlueprintMaterial] {
      try database.rows(
        """
        SELECT item_type_id, quantity
        FROM blueprint_materials
        WHERE blueprint_type_id = \(blueprintTypeID)
          AND activity = \(sql(activity))
          AND resolved = 1
        ORDER BY sort_order
        """
      ).compactMap { row in
        guard row.count == 2,
          let typeID = Int64(row[0] ?? ""),
          let quantity = Int64(row[1] ?? "")
        else { return nil }
        return BlueprintMaterial(typeID: typeID, quantity: quantity)
      }
    }

    let activityRows = try database.rows(
      """
      SELECT activity, time_seconds
      FROM blueprint_activities
      WHERE blueprint_type_id = \(blueprintTypeID)
        AND activity IN ('manufacturing', 'research_material', 'research_time')
      """
    )
    let times = Dictionary(
      uniqueKeysWithValues: activityRows.compactMap {
        row -> (String, Int64)? in
        guard row.count == 2,
          let activity = row[0],
          let seconds = Int64(row[1] ?? "")
        else { return nil }
        return (activity, seconds)
      }
    )
    let unresolvedCount =
      try database.scalarInt64(
        """
        SELECT COUNT(*)
        FROM blueprint_materials
        WHERE blueprint_type_id = \(blueprintTypeID)
          AND activity IN ('manufacturing', 'research_material', 'research_time')
          AND resolved = 0
        """
      ) ?? 0
    let active = try await activeSDEVersion()
    return BlueprintResearchDefinition(
      blueprintTypeID: blueprintTypeID,
      blueprintName: blueprintName,
      basePrice: header[1].flatMap(Double.init),
      manufacturingMaterials: try materials(activity: "manufacturing"),
      materialResearchMaterials: try materials(
        activity: "research_material"
      ),
      timeResearchMaterials: try materials(activity: "research_time"),
      materialResearchTimeSeconds: times["research_material"],
      timeResearchTimeSeconds: times["research_time"],
      hasUnresolvedReferences:
        unresolvedCount > 0
        || times["research_material"] == nil
        || times["research_time"] == nil,
      source: SourceIdentity(
        provider: "CCP SDE",
        version: String(active?.buildNumber ?? 0)
      )
    )
  }

  public func productionDefinition(productTypeID: Int64) async throws
    -> BlueprintDefinition?
  {
    try await productionDefinition(
      productTypeID: productTypeID,
      requiredActivity: nil
    )
  }

  public func blueprintScienceActivities(blueprintTypeID: Int64) async throws
    -> [BlueprintScienceActivityDefinition]
  {
    let database = try activeDatabase()
    let activityRows = try database.rows(
      """
      SELECT activity, time_seconds
      FROM blueprint_activities
      WHERE blueprint_type_id = \(blueprintTypeID)
        AND activity IN ('copying', 'invention', 'research_material', 'research_time')
      ORDER BY CASE activity
        WHEN 'copying' THEN 0
        WHEN 'research_material' THEN 1
        WHEN 'research_time' THEN 2
        ELSE 3 END
      """
    )
    let hasSkillsTable = try !database.rows(
      """
      SELECT name FROM sqlite_master
      WHERE type = 'table' AND name = 'blueprint_skills'
      LIMIT 1
      """
    ).isEmpty
    let active = try await activeSDEVersion()
    let source = SourceIdentity(
      provider: "CCP SDE",
      version: String(active?.buildNumber ?? 0)
    )
    var result: [BlueprintScienceActivityDefinition] = []
    for row in activityRows {
      guard row.count == 2,
        let rawActivity = row[0],
        let duration = Int64(row[1] ?? ""),
        let kind = scienceActivityKind(rawActivity)
      else { continue }
      let materials = try database.rows(
        """
        SELECT item_type_id, quantity
        FROM blueprint_materials
        WHERE blueprint_type_id = \(blueprintTypeID)
          AND activity = \(sql(rawActivity)) AND resolved = 1
        ORDER BY sort_order
        """
      ).compactMap { values -> BlueprintMaterial? in
        guard values.count == 2,
          let typeID = Int64(values[0] ?? ""),
          let quantity = Int64(values[1] ?? "")
        else { return nil }
        return BlueprintMaterial(typeID: typeID, quantity: quantity)
      }
      let products = try database.rows(
        """
        SELECT item_type_id, quantity, probability
        FROM blueprint_products
        WHERE blueprint_type_id = \(blueprintTypeID)
          AND activity = \(sql(rawActivity)) AND resolved = 1
        ORDER BY sort_order
        """
      ).compactMap { values -> BlueprintProduct? in
        guard values.count == 3,
          let typeID = Int64(values[0] ?? ""),
          let quantity = Int64(values[1] ?? "")
        else { return nil }
        return BlueprintProduct(
          typeID: typeID,
          quantity: quantity,
          probability: values[2].flatMap(Double.init)
        )
      }
      let skills: [BlueprintSkillRequirement]
      if hasSkillsTable {
        skills = try database.rows(
          """
          SELECT item_type_id, level
          FROM blueprint_skills
          WHERE blueprint_type_id = \(blueprintTypeID)
            AND activity = \(sql(rawActivity)) AND resolved = 1
          ORDER BY sort_order
          """
        ).compactMap { values in
          guard values.count == 2,
            let typeID = Int64(values[0] ?? ""),
            let level = Int(values[1] ?? "")
          else { return nil }
          return BlueprintSkillRequirement(typeID: typeID, level: level)
        }
      } else {
        skills = []
      }
      result.append(
        BlueprintScienceActivityDefinition(
          kind: kind,
          durationSeconds: duration,
          materials: materials,
          products: products,
          requiredSkills: skills,
          source: source
        )
      )
    }
    return result
  }

  public func decryptorDefinitions() async throws
    -> [BlueprintDecryptorDefinition]
  {
    let database = try activeDatabase()
    let hasTable = try !database.rows(
      """
      SELECT name FROM sqlite_master
      WHERE type = 'table' AND name = 'decryptors'
      LIMIT 1
      """
    ).isEmpty
    guard hasTable else { return [] }
    let active = try await activeSDEVersion()
    let source = SourceIdentity(
      provider: "CCP SDE",
      version: String(active?.buildNumber ?? 0)
    )
    return try database.rows(
      """
      SELECT d.item_type_id, d.probability_multiplier, d.run_modifier,
             d.material_efficiency_modifier, d.time_efficiency_modifier
      FROM decryptors d
      JOIN item_types t ON t.id = d.item_type_id
      WHERE t.published = 1
      ORDER BY t.name COLLATE NOCASE, d.item_type_id
      """
    ).compactMap { values in
      guard values.count == 5,
        let typeID = Int64(values[0] ?? ""),
        let probability = Double(values[1] ?? ""),
        let runs = Int(values[2] ?? ""),
        let me = Int(values[3] ?? ""),
        let te = Int(values[4] ?? "")
      else { return nil }
      return BlueprintDecryptorDefinition(
        typeID: typeID,
        probabilityMultiplier: probability,
        runModifier: runs,
        materialEfficiencyModifier: me,
        timeEfficiencyModifier: te,
        source: source
      )
    }
  }

  public func marketGroups() async throws -> MarketGroupCatalogSnapshot {
    let database = try activeDatabase()
    let source = try await catalogSource()
    guard try Self.hasTable("market_groups", in: database) else {
      return MarketGroupCatalogSnapshot(
        availability: .requiresSDEReimport,
        groups: [],
        source: source
      )
    }
    let groups = try database.rows(
      """
      SELECT id, parent_id, name, has_types
      FROM market_groups
      ORDER BY name COLLATE NOCASE, id
      """
    ).compactMap { values -> MarketGroupDefinition? in
      guard values.count == 4,
        let id = Int64(values[0] ?? ""),
        let name = values[2], !name.isEmpty,
        let hasTypes = Int(values[3] ?? "")
      else { return nil }
      return MarketGroupDefinition(
        id: id,
        parentID: values[1].flatMap { Int64($0) },
        name: name,
        hasTypes: hasTypes != 0
      )
    }
    return MarketGroupCatalogSnapshot(
      availability: .available,
      groups: groups,
      source: source
    )
  }

  /// Published item types in the market group `rootID` and all of its
  /// descendants. `UNION` keeps a malformed cyclic tree from looping.
  public func tradeItems(inMarketGroupSubtree rootID: Int64) async throws
    -> TradeCatalogItemsSnapshot
  {
    let database = try activeDatabase()
    let source = try await catalogSource()
    guard try Self.hasTable("market_groups", in: database) else {
      return TradeCatalogItemsSnapshot(
        availability: .requiresSDEReimport,
        rootMarketGroupID: rootID,
        items: [],
        source: source
      )
    }
    let items = try database.rows(
      """
      WITH RECURSIVE subtree(id) AS (
        SELECT id FROM market_groups WHERE id = \(rootID)
        UNION
        SELECT g.id FROM market_groups g JOIN subtree s ON g.parent_id = s.id
      )
      SELECT t.id, t.name, t.market_group_id, t.packaged_volume
      FROM item_types t
      JOIN subtree s ON t.market_group_id = s.id
      WHERE t.published = 1
      ORDER BY t.name COLLATE NOCASE, t.id
      """
    ).compactMap(Self.tradeCatalogItem)
    return TradeCatalogItemsSnapshot(
      availability: .available,
      rootMarketGroupID: rootID,
      items: items,
      source: source
    )
  }

  /// Published market items whose English or German name contains `query`,
  /// independent of the market-group selection: exact matches first, then
  /// prefix matches, then the shortest name. A query below two characters or
  /// a catalog without market groups returns nothing.
  public func searchTradeItems(
    matching query: String,
    limit: Int = 50
  ) async throws -> [TradeCatalogItem] {
    let accepted = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard accepted.count >= 2 else { return [] }
    let database = try activeDatabase()
    guard try Self.hasTable("market_groups", in: database) else { return [] }
    let boundedLimit = min(max(1, limit), 200)
    let escaped =
      accepted
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "%", with: "\\%")
      .replacingOccurrences(of: "_", with: "\\_")
    let contains = sql("%\(escaped)%")
    let prefix = sql("\(escaped)%")
    let exact = sql(accepted)
    // A catalog before adapter 7 has no German names and searches English only.
    let hasGermanNames = try Self.hasTable("item_type_localized_names", in: database)
    let germanJoin =
      hasGermanNames
      ? "LEFT JOIN item_type_localized_names l ON l.type_id = t.id AND l.language = 'de'" : ""
    let germanContains = hasGermanNames ? "OR l.name LIKE \(contains) ESCAPE '\\'" : ""
    let germanExact = hasGermanNames ? "OR l.name = \(exact) COLLATE NOCASE" : ""
    let germanPrefix = hasGermanNames ? "OR l.name LIKE \(prefix) ESCAPE '\\'" : ""
    return try database.rows(
      """
      SELECT t.id, t.name, t.market_group_id, t.packaged_volume
      FROM item_types t
      JOIN market_groups g ON g.id = t.market_group_id
      \(germanJoin)
      WHERE t.published = 1
        AND (t.name LIKE \(contains) ESCAPE '\\' \(germanContains))
      ORDER BY
        CASE
          WHEN t.name = \(exact) COLLATE NOCASE \(germanExact) THEN 0
          WHEN t.name LIKE \(prefix) ESCAPE '\\' \(germanPrefix) THEN 1
          ELSE 2
        END,
        length(t.name),
        t.name COLLATE NOCASE,
        t.id
      LIMIT \(boundedLimit)
      """
    ).compactMap(Self.tradeCatalogItem)
  }

  private static func tradeCatalogItem(_ values: [String?]) -> TradeCatalogItem? {
    guard values.count == 4,
      let id = Int64(values[0] ?? ""),
      let name = values[1], !name.isEmpty,
      let marketGroupID = Int64(values[2] ?? "")
    else { return nil }
    let volume = values[3].flatMap(Double.init).flatMap {
      $0.isFinite && $0 >= 0 ? $0 : nil
    }
    return TradeCatalogItem(
      id: id,
      name: name,
      marketGroupID: marketGroupID,
      packagedVolume: volume
    )
  }

  private func catalogSource() async throws -> SourceIdentity {
    let active = try await activeSDEVersion()
    return SourceIdentity(
      provider: "CCP SDE",
      version: String(active?.buildNumber ?? 0)
    )
  }

  private static func hasTable(
    _ name: String,
    in database: SQLiteDatabase
  ) throws -> Bool {
    try !database.rows(
      """
      SELECT name FROM sqlite_master
      WHERE type = 'table' AND name = \(sql(name))
      LIMIT 1
      """
    ).isEmpty
  }

  private func scienceActivityKind(
    _ rawValue: String
  ) -> BlueprintActivityDefinition.Kind? {
    switch rawValue {
    case "copying": .copying
    case "invention": .invention
    case "research_material": .materialResearch
    case "research_time": .timeResearch
    default: nil
    }
  }

  private func productionDefinition(
    productTypeID: Int64,
    requiredActivity: BlueprintActivityDefinition.Kind?
  ) async throws -> BlueprintDefinition? {
    let database = try activeDatabase()
    let rows = try database.rows(
      """
      SELECT b.blueprint_type_id, b.max_production_limit, a.activity,
             a.time_seconds
      FROM blueprint_products p
      JOIN blueprint_activities a
        ON a.blueprint_type_id = p.blueprint_type_id
       AND a.activity = p.activity
      JOIN blueprints b
        ON b.blueprint_type_id = a.blueprint_type_id
      JOIN item_types blueprint_type
        ON blueprint_type.id = b.blueprint_type_id
      JOIN item_types product_type
        ON product_type.id = p.item_type_id
      WHERE p.item_type_id = \(productTypeID)
        AND p.resolved = 1
        AND blueprint_type.published = 1
        AND product_type.published = 1
        AND a.activity IN ('manufacturing','reaction','invention')
        AND \(requiredActivity.map { "a.activity = \(sql($0.rawValue))" } ?? "1 = 1")
        AND NOT EXISTS (
          SELECT 1
          FROM blueprint_materials unresolved_material
          WHERE unresolved_material.blueprint_type_id = b.blueprint_type_id
            AND unresolved_material.activity = a.activity
            AND unresolved_material.resolved = 0
        )
      ORDER BY CASE a.activity
        WHEN 'manufacturing' THEN 0
        WHEN 'reaction' THEN 1
        ELSE 2 END
      LIMIT 1
      """
    )
    guard let row = rows.first,
      row.count == 4,
      let blueprintID = Int64(row[0] ?? ""),
      let activityRaw = row[2],
      let duration = Int64(row[3] ?? ""),
      let kind = BlueprintActivityDefinition.Kind(
        rawValue: activityRaw
      )
    else { return nil }
    let maximum = row[1].flatMap(Int64.init)
    let materials = try database.rows(
      """
      SELECT item_type_id, quantity
      FROM blueprint_materials
      WHERE blueprint_type_id = \(blueprintID)
        AND activity = \(sql(activityRaw))
        AND resolved = 1
      ORDER BY sort_order
      """
    ).compactMap { values -> BlueprintMaterial? in
      guard values.count == 2,
        let typeID = Int64(values[0] ?? ""),
        let quantity = Int64(values[1] ?? "")
      else { return nil }
      return BlueprintMaterial(typeID: typeID, quantity: quantity)
    }
    let products = try database.rows(
      """
      SELECT item_type_id, quantity, probability
      FROM blueprint_products
      WHERE blueprint_type_id = \(blueprintID)
        AND activity = \(sql(activityRaw))
        AND resolved = 1
      ORDER BY sort_order
      """
    ).compactMap { values -> BlueprintProduct? in
      guard values.count == 3,
        let typeID = Int64(values[0] ?? ""),
        let quantity = Int64(values[1] ?? "")
      else { return nil }
      return BlueprintProduct(
        typeID: typeID,
        quantity: quantity,
        probability: values[2].flatMap(Double.init)
      )
    }
    let hasSkillsTable = try !database.rows(
      """
      SELECT name FROM sqlite_master
      WHERE type = 'table' AND name = 'blueprint_skills'
      LIMIT 1
      """
    ).isEmpty
    let skills: [Int64]? =
      hasSkillsTable
      ? try database.rows(
        """
        SELECT item_type_id
        FROM blueprint_skills
        WHERE blueprint_type_id = \(blueprintID)
          AND activity = \(sql(activityRaw)) AND resolved = 1
        ORDER BY sort_order
        """
      ).compactMap { values in values.first.flatMap { $0 }.flatMap(Int64.init) }
      : nil
    let active = try await activeSDEVersion()
    return BlueprintDefinition(
      blueprintTypeID: blueprintID,
      productTypeID: productTypeID,
      maxProductionLimit: maximum,
      activity: BlueprintActivityDefinition(
        kind: kind,
        durationSeconds: duration,
        materials: materials,
        products: products,
        requiredSkillTypeIDs: skills
      ),
      source: SourceIdentity(
        provider: "CCP SDE",
        version: String(active?.buildNumber ?? 0)
      )
    )
  }

  public func reactionDefinitions() async throws -> [BlueprintDefinition] {
    try await completeDefinitions(activity: .reaction)
  }

  public func manufacturingDefinitions() async throws -> [BlueprintDefinition] {
    try await completeDefinitions(activity: .manufacturing)
  }

  private func completeDefinitions(
    activity: BlueprintActivityDefinition.Kind
  ) async throws -> [BlueprintDefinition] {
    guard let pointer = try loadPointer() else {
      throw StaticCatalogError.noActiveCatalog
    }
    if let cached = completeDefinitionsCache[activity],
      cached.fileName == pointer.fileName
    {
      PerformanceLog.event(
        "sde.definitions",
        "activity=\(activity.rawValue) cache=hit count=\(cached.definitions.count)"
      )
      return cached.definitions
    }
    let stopwatch = PerformanceStopwatch("sde.definitions")
    let definitions = try await loadCompleteDefinitions(activity: activity)
    completeDefinitionsCache[activity] = (pointer.fileName, definitions)
    stopwatch.finish(
      "activity=\(activity.rawValue) cache=miss count=\(definitions.count)"
    )
    return definitions
  }

  /// Loads every complete definition of one activity with three set-based
  /// queries instead of one `productionDefinition` lookup per product. A
  /// product offered by more than one qualifying blueprint keeps the
  /// per-product selection, so both paths choose the same blueprint.
  private func loadCompleteDefinitions(
    activity: BlueprintActivityDefinition.Kind
  ) async throws -> [BlueprintDefinition] {
    let database = try activeDatabase()
    let activitySQL = sql(activity.rawValue)
    let headerRows = try database.rows(
      """
      SELECT p.item_type_id, b.blueprint_type_id, b.max_production_limit,
             a.time_seconds
      FROM blueprint_activities a
      JOIN blueprints b
        ON b.blueprint_type_id = a.blueprint_type_id
      JOIN blueprint_products p
        ON p.blueprint_type_id = a.blueprint_type_id
       AND p.activity = a.activity
      JOIN item_types blueprint_type
        ON blueprint_type.id = b.blueprint_type_id
      JOIN item_types product_type
        ON product_type.id = p.item_type_id
      WHERE a.activity = \(activitySQL)
        AND p.resolved = 1
        AND blueprint_type.published = 1
        AND product_type.published = 1
        AND NOT EXISTS (
          SELECT 1
          FROM blueprint_materials unresolved_material
          WHERE unresolved_material.blueprint_type_id = b.blueprint_type_id
            AND unresolved_material.activity = a.activity
            AND unresolved_material.resolved = 0
        )
      ORDER BY product_type.name COLLATE NOCASE, p.item_type_id,
               b.blueprint_type_id
      """
    )
    struct Header {
      let productTypeID: Int64
      var blueprintTypeIDs: Set<Int64>
      let blueprintTypeID: Int64
      let maxProductionLimit: Int64?
      let durationSeconds: Int64
    }
    var headers: [Header] = []
    for row in headerRows {
      guard row.count == 4,
        let productTypeID = Int64(row[0] ?? ""),
        let blueprintTypeID = Int64(row[1] ?? ""),
        let duration = Int64(row[3] ?? "")
      else { continue }
      if headers.last?.productTypeID == productTypeID {
        headers[headers.count - 1].blueprintTypeIDs.insert(blueprintTypeID)
        continue
      }
      headers.append(
        Header(
          productTypeID: productTypeID,
          blueprintTypeIDs: [blueprintTypeID],
          blueprintTypeID: blueprintTypeID,
          maxProductionLimit: row[2].flatMap(Int64.init),
          durationSeconds: duration
        )
      )
    }

    let hasSkillsTable = try !database.rows(
      """
      SELECT name FROM sqlite_master
      WHERE type = 'table' AND name = 'blueprint_skills'
      LIMIT 1
      """
    ).isEmpty
    var skillsByBlueprint: [Int64: [Int64]] = [:]
    if hasSkillsTable {
      for values in try database.rows(
        """
        SELECT blueprint_type_id, item_type_id
        FROM blueprint_skills
        WHERE activity = \(activitySQL)
          AND resolved = 1
        ORDER BY blueprint_type_id, sort_order
        """
      ) {
        guard values.count == 2,
          let blueprintTypeID = Int64(values[0] ?? ""),
          let typeID = Int64(values[1] ?? "")
        else { continue }
        skillsByBlueprint[blueprintTypeID, default: []].append(typeID)
      }
    }
    var materialsByBlueprint: [Int64: [BlueprintMaterial]] = [:]
    for values in try database.rows(
      """
      SELECT blueprint_type_id, item_type_id, quantity
      FROM blueprint_materials
      WHERE activity = \(activitySQL)
        AND resolved = 1
      ORDER BY blueprint_type_id, sort_order
      """
    ) {
      guard values.count == 3,
        let blueprintTypeID = Int64(values[0] ?? ""),
        let typeID = Int64(values[1] ?? ""),
        let quantity = Int64(values[2] ?? "")
      else { continue }
      materialsByBlueprint[blueprintTypeID, default: []].append(
        BlueprintMaterial(typeID: typeID, quantity: quantity)
      )
    }
    var productsByBlueprint: [Int64: [BlueprintProduct]] = [:]
    for values in try database.rows(
      """
      SELECT blueprint_type_id, item_type_id, quantity, probability
      FROM blueprint_products
      WHERE activity = \(activitySQL)
        AND resolved = 1
      ORDER BY blueprint_type_id, sort_order
      """
    ) {
      guard values.count == 4,
        let blueprintTypeID = Int64(values[0] ?? ""),
        let typeID = Int64(values[1] ?? ""),
        let quantity = Int64(values[2] ?? "")
      else { continue }
      productsByBlueprint[blueprintTypeID, default: []].append(
        BlueprintProduct(
          typeID: typeID,
          quantity: quantity,
          probability: values[3].flatMap(Double.init)
        )
      )
    }

    let version = String(try await activeSDEVersion()?.buildNumber ?? 0)
    var definitions: [BlueprintDefinition] = []
    definitions.reserveCapacity(headers.count)
    for header in headers {
      try Task.checkCancellation()
      guard header.blueprintTypeIDs.count == 1 else {
        if let definition = try await productionDefinition(
          productTypeID: header.productTypeID,
          requiredActivity: activity
        ), definition.activity.kind == activity {
          definitions.append(definition)
        }
        continue
      }
      definitions.append(
        BlueprintDefinition(
          blueprintTypeID: header.blueprintTypeID,
          productTypeID: header.productTypeID,
          maxProductionLimit: header.maxProductionLimit,
          activity: BlueprintActivityDefinition(
            kind: activity,
            durationSeconds: header.durationSeconds,
            materials: materialsByBlueprint[header.blueprintTypeID] ?? [],
            products: productsByBlueprint[header.blueprintTypeID] ?? [],
            requiredSkillTypeIDs:
              hasSkillsTable ? skillsByBlueprint[header.blueprintTypeID] ?? [] : nil
          ),
          source: SourceIdentity(provider: "CCP SDE", version: version)
        )
      )
    }
    return definitions
  }

  private var catalogsURL: URL {
    rootURL.appendingPathComponent("catalogs", isDirectory: true)
  }

  private var stagingURL: URL {
    rootURL.appendingPathComponent("staging", isDirectory: true)
  }

  private var backupsURL: URL {
    rootURL.appendingPathComponent("backups", isDirectory: true)
  }

  private var pointerURL: URL {
    rootURL.appendingPathComponent("active-sde.json")
  }

  private func ensureDirectories() throws {
    for url in [rootURL, catalogsURL, stagingURL, backupsURL] {
      try fileManager.createDirectory(
        at: url,
        withIntermediateDirectories: true
      )
    }
  }

  private func loadPointer() throws -> ActivePointer? {
    if let activePointerCache {
      return activePointerCache
    }
    guard fileManager.fileExists(atPath: pointerURL.path) else {
      return nil
    }
    let pointer = try JSONDecoder().decode(
      ActivePointer.self,
      from: Data(contentsOf: pointerURL)
    )
    try validate(pointer)
    activePointerCache = pointer
    return pointer
  }

  private func writePointer(_ pointer: ActivePointer) throws {
    try validate(pointer)
    try ensureDirectories()
    let data = try JSONEncoder().encode(pointer)
    try data.write(to: pointerURL, options: .atomic)
    activePointerCache = pointer
    if activeDatabaseCache?.fileName != pointer.fileName {
      activeDatabaseCache = nil
    }
  }

  private func activeDatabase() throws -> SQLiteDatabase {
    if let activeDatabaseCache {
      return activeDatabaseCache.database
    }
    guard let pointer = try loadPointer() else {
      throw StaticCatalogError.noActiveCatalog
    }
    let url = catalogsURL.appendingPathComponent(pointer.fileName)
    guard fileManager.fileExists(atPath: url.path) else {
      throw StaticCatalogError.missingBuild(pointer.buildNumber)
    }
    let database = try SQLiteDatabase(url: url, readOnly: true)
    activeDatabaseCache = (pointer.fileName, database)
    return database
  }

  private func validate(_ pointer: ActivePointer) throws {
    guard pointer.buildNumber > 0,
      Self.isValidContentSHA256(pointer.contentSHA256),
      Self.isAcceptedCatalogFileName(
        pointer.fileName,
        buildNumber: pointer.buildNumber,
        contentSHA256: pointer.contentSHA256
      ),
      pointer.fileName == URL(fileURLWithPath: pointer.fileName).lastPathComponent
    else {
      throw StaticCatalogError.invalidPointer
    }
  }

  private static func legacyCatalogFileName(
    buildNumber: Int,
    contentSHA256: String
  ) -> String {
    "sde-\(buildNumber)-\(contentSHA256.prefix(12)).sqlite"
  }

  private static func currentCatalogFileName(
    buildNumber: Int,
    contentSHA256: String
  ) -> String {
    "sde-\(buildNumber)-\(contentSHA256.prefix(12))-catalog-v\(catalogAdapterVersion).sqlite"
  }

  private static func isAcceptedCatalogFileName(
    _ fileName: String,
    buildNumber: Int,
    contentSHA256: String
  ) -> Bool {
    if fileName
      == legacyCatalogFileName(
        buildNumber: buildNumber,
        contentSHA256: contentSHA256
      )
    {
      return true
    }
    let prefix = "sde-\(buildNumber)-\(contentSHA256.prefix(12))-catalog-v"
    let suffix = ".sqlite"
    guard fileName.hasPrefix(prefix), fileName.hasSuffix(suffix) else {
      return false
    }
    let versionStart = fileName.index(
      fileName.startIndex,
      offsetBy: prefix.count
    )
    let versionEnd = fileName.index(
      fileName.endIndex,
      offsetBy: -suffix.count
    )
    let versionText = fileName[versionStart..<versionEnd]
    guard versionStart < versionEnd,
      let version = Int(versionText),
      versionText == String(version)
    else { return false }
    return (1...catalogAdapterVersion).contains(version)
  }

  private static func catalogRollbackOrder(_ lhs: URL, _ rhs: URL) -> Bool {
    let currentSuffix = "-catalog-v\(catalogAdapterVersion).sqlite"
    let lhsIsCurrent = lhs.lastPathComponent.hasSuffix(currentSuffix)
    let rhsIsCurrent = rhs.lastPathComponent.hasSuffix(currentSuffix)
    if lhsIsCurrent != rhsIsCurrent {
      return !lhsIsCurrent
    }
    return lhs.lastPathComponent < rhs.lastPathComponent
  }

  private static func isValidContentSHA256(_ value: String) -> Bool {
    value.count == 64
      && value.allSatisfy { $0.isHexDigit && !$0.isUppercase }
  }

  private func validateDatabase(at url: URL) throws {
    let reopened = try SQLiteDatabase(url: url, readOnly: true)
    guard try reopened.scalarString("PRAGMA integrity_check") == "ok" else {
      throw StaticCatalogError.database("integrity-check")
    }
    guard
      (try reopened.scalarInt64(
        "SELECT COUNT(*) FROM item_types"
      ) ?? 0) > 0
    else {
      throw StaticCatalogError.database("empty-types")
    }
  }

  private func readCounts(at url: URL) throws -> StaticDataCatalogCounts {
    let db = try SQLiteDatabase(url: url, readOnly: true)
    let values = try db.singleRow(
      "SELECT categories, groups_count, item_types, blueprints, activities, materials, products, unresolved FROM metadata LIMIT 1"
    )
    guard values.count == 8,
      let categories = Int(values[0] ?? ""),
      let groups = Int(values[1] ?? ""),
      let types = Int(values[2] ?? ""),
      let blueprints = Int(values[3] ?? ""),
      let activities = Int(values[4] ?? ""),
      let materials = Int(values[5] ?? ""),
      let products = Int(values[6] ?? ""),
      let unresolved = Int(values[7] ?? "")
    else {
      throw StaticCatalogError.database("invalid-counts")
    }
    return StaticDataCatalogCounts(
      categories: categories,
      groups: groups,
      itemTypes: types,
      blueprints: blueprints,
      activities: activities,
      materials: materials,
      products: products,
      unresolvedTypeReferences: unresolved
    )
  }

  private func write(
    snapshot: StaticDataCatalogSnapshot,
    to url: URL
  ) throws {
    if fileManager.fileExists(atPath: url.path) {
      try fileManager.removeItem(at: url)
    }
    let db = try SQLiteDatabase(url: url)
    try db.execute("PRAGMA journal_mode=DELETE")
    try db.execute("PRAGMA synchronous=FULL")
    try db.execute(
      """
      CREATE TABLE metadata (
        build_number INTEGER NOT NULL,
        content_hash TEXT NOT NULL,
        official_url TEXT NOT NULL,
        categories INTEGER NOT NULL,
        groups_count INTEGER NOT NULL,
        item_types INTEGER NOT NULL,
        blueprints INTEGER NOT NULL,
        activities INTEGER NOT NULL,
        materials INTEGER NOT NULL,
        products INTEGER NOT NULL,
        unresolved INTEGER NOT NULL
      );
      CREATE TABLE reaction_rule_profile (
        profile_json TEXT NOT NULL
      );
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY, name TEXT NOT NULL, published INTEGER NOT NULL
      );
      CREATE TABLE groups_table (
        id INTEGER PRIMARY KEY, category_id INTEGER NOT NULL,
        name TEXT NOT NULL, published INTEGER NOT NULL
      );
      CREATE TABLE item_types (
        id INTEGER PRIMARY KEY, group_id INTEGER NOT NULL,
        category_id INTEGER NOT NULL, market_group_id INTEGER,
        meta_group_id INTEGER, tech_level INTEGER,
        name TEXT NOT NULL, description TEXT, volume REAL,
        packaged_volume REAL, base_price REAL, portion_size INTEGER NOT NULL,
        published INTEGER NOT NULL, icon_id INTEGER
      );
      CREATE TABLE blueprints (
        blueprint_type_id INTEGER PRIMARY KEY, max_production_limit INTEGER
      );
      CREATE TABLE blueprint_activities (
        blueprint_type_id INTEGER NOT NULL, activity TEXT NOT NULL,
        time_seconds INTEGER NOT NULL,
        PRIMARY KEY (blueprint_type_id, activity)
      );
      CREATE TABLE blueprint_materials (
        blueprint_type_id INTEGER NOT NULL, activity TEXT NOT NULL,
        item_type_id INTEGER NOT NULL, resolved INTEGER NOT NULL,
        quantity INTEGER NOT NULL, sort_order INTEGER NOT NULL
      );
      CREATE TABLE blueprint_products (
        blueprint_type_id INTEGER NOT NULL, activity TEXT NOT NULL,
        item_type_id INTEGER NOT NULL, resolved INTEGER NOT NULL,
        quantity INTEGER NOT NULL, probability REAL, sort_order INTEGER NOT NULL
      );
      CREATE TABLE blueprint_skills (
        blueprint_type_id INTEGER NOT NULL, activity TEXT NOT NULL,
        item_type_id INTEGER NOT NULL, resolved INTEGER NOT NULL,
        level INTEGER NOT NULL, sort_order INTEGER NOT NULL
      );
      CREATE TABLE decryptors (
        item_type_id INTEGER PRIMARY KEY,
        probability_multiplier REAL NOT NULL,
        run_modifier INTEGER NOT NULL,
        material_efficiency_modifier INTEGER NOT NULL,
        time_efficiency_modifier INTEGER NOT NULL
      );
      CREATE TABLE type_materials (
        source_type_id INTEGER NOT NULL,
        material_type_id INTEGER NOT NULL,
        quantity INTEGER NOT NULL,
        sort_order INTEGER NOT NULL,
        reprocessing_skill_type_id INTEGER,
        PRIMARY KEY (source_type_id, material_type_id)
      );
      CREATE INDEX idx_item_type_name ON item_types(name COLLATE NOCASE);
      CREATE INDEX idx_product_type ON blueprint_products(item_type_id);
      CREATE INDEX idx_material_blueprint
        ON blueprint_materials(blueprint_type_id, activity);
      CREATE INDEX idx_type_material_output
        ON type_materials(material_type_id, source_type_id);
      CREATE TABLE market_groups (
        id INTEGER PRIMARY KEY, parent_id INTEGER,
        name TEXT NOT NULL, has_types INTEGER NOT NULL
      );
      CREATE INDEX idx_market_group_parent ON market_groups(parent_id);
      CREATE INDEX idx_item_type_market_group ON item_types(market_group_id);
      CREATE INDEX idx_product_blueprint
        ON blueprint_products(blueprint_type_id, activity);
      CREATE INDEX idx_skill_blueprint
        ON blueprint_skills(blueprint_type_id, activity);
      CREATE TABLE type_dogma (
        type_id INTEGER PRIMARY KEY, attributes_json TEXT NOT NULL
      );
      CREATE TABLE item_type_localized_names (
        type_id INTEGER NOT NULL, language TEXT NOT NULL,
        name TEXT NOT NULL, PRIMARY KEY (type_id, language)
      );
      CREATE INDEX idx_item_type_localized_name
        ON item_type_localized_names(language, name COLLATE NOCASE);
      """
    )
    try db.execute("BEGIN IMMEDIATE")
    do {
      let counts = snapshot.counts
      try db.execute(
        """
        INSERT INTO metadata VALUES (
          \(snapshot.buildNumber), \(sql(snapshot.contentSHA256)),
          \(sql(snapshot.officialArchiveURL)), \(counts.categories),
          \(counts.groups), \(counts.itemTypes), \(counts.blueprints),
          \(counts.activities), \(counts.materials), \(counts.products),
          \(counts.unresolvedTypeReferences)
        )
        """
      )
      if let profile = snapshot.reactionRuleProfile {
        let data = try JSONEncoder().encode(profile)
        guard let json = String(data: data, encoding: .utf8) else {
          throw StaticCatalogError.database("reaction-profile-encoding")
        }
        try db.execute(
          "INSERT INTO reaction_rule_profile VALUES (\(sql(json)))"
        )
      }
      for category in snapshot.categories {
        try db.execute(
          "INSERT INTO categories VALUES (\(category.externalID), \(sql(category.name)), \(category.published ? 1 : 0))"
        )
      }
      for group in snapshot.groups {
        try db.execute(
          "INSERT INTO groups_table VALUES (\(group.externalID), \(group.categoryExternalID), \(sql(group.name)), \(group.published ? 1 : 0))"
        )
      }
      for type in snapshot.itemTypes {
        try db.execute(
          """
          INSERT INTO item_types VALUES (
            \(type.externalID), \(type.groupExternalID),
            \(type.categoryExternalID), \(sql(type.marketGroupExternalID)),
            \(sql(type.metaGroupExternalID)), \(sql(type.techLevel)),
            \(sql(type.name)), \(sql(type.description)),
            \(sql(type.volume)), \(sql(type.packagedVolume)),
            \(sql(type.basePrice)), \(type.portionSize),
            \(type.published ? 1 : 0), \(sql(type.iconExternalID))
          )
          """
        )
        if let insert = localizedNameInsert(type) {
          try db.execute(insert)
        }
      }
      for record in snapshot.typeMaterials {
        for (sortOrder, material) in record.materials.enumerated() {
          try db.execute(
            """
            INSERT INTO type_materials VALUES (
              \(record.sourceTypeID), \(material.materialTypeID),
              \(material.quantity), \(sortOrder),
              \(sql(record.reprocessingSkillTypeID))
            )
            """
          )
        }
      }
      for blueprint in snapshot.blueprints {
        try db.execute(
          "INSERT INTO blueprints VALUES (\(blueprint.blueprintTypeID), \(sql(blueprint.maxProductionLimit)))"
        )
        for activity in blueprint.activities {
          try db.execute(
            "INSERT INTO blueprint_activities VALUES (\(blueprint.blueprintTypeID), \(sql(activity.activity.rawValue)), \(activity.timeSeconds))"
          )
          for material in activity.materials {
            try db.execute(
              """
              INSERT INTO blueprint_materials VALUES (
                \(blueprint.blueprintTypeID),
                \(sql(activity.activity.rawValue)),
                \(material.itemTypeID),
                \(material.typeIsResolved ? 1 : 0),
                \(material.quantity), \(material.sortOrder)
              )
              """
            )
          }
          for product in activity.products {
            try db.execute(
              """
              INSERT INTO blueprint_products VALUES (
                \(blueprint.blueprintTypeID),
                \(sql(activity.activity.rawValue)),
                \(product.itemTypeID),
                \(product.typeIsResolved ? 1 : 0),
                \(product.quantity), \(sql(product.probability)),
                \(product.sortOrder)
              )
              """
            )
          }
          for skill in activity.skills {
            try db.execute(
              """
              INSERT INTO blueprint_skills VALUES (
                \(blueprint.blueprintTypeID),
                \(sql(activity.activity.rawValue)),
                \(skill.itemTypeID),
                \(skill.typeIsResolved ? 1 : 0),
                \(skill.level), \(skill.sortOrder)
              )
              """
            )
          }
        }
      }
      for marketGroup in snapshot.marketGroups {
        try db.execute(marketGroupInsert(marketGroup))
      }
      for decryptor in snapshot.decryptors {
        try db.execute(
          """
          INSERT INTO decryptors VALUES (
            \(decryptor.itemTypeID), \(decryptor.probabilityMultiplier),
            \(decryptor.runModifier),
            \(decryptor.materialEfficiencyModifier),
            \(decryptor.timeEfficiencyModifier)
          )
          """
        )
      }
      for record in snapshot.typeDogma {
        try db.execute(typeDogmaInsert(record))
      }
      try db.execute("COMMIT")
    } catch {
      try? db.execute("ROLLBACK")
      throw error
    }
  }
}

private struct MinimalPackageManifest: Decodable {
  let snapshot: Snapshot

  struct Snapshot: Decodable {
    let buildNumber: Int
    let contentSHA256: String
  }
}

private struct TypeDogmaRecord: Decodable {
  let typeID: Int64
  let attributes: [Attribute]

  struct Attribute: Codable {
    let attributeID: Int64
    let value: Double
  }

  private enum CodingKeys: String, CodingKey {
    case typeID = "_key"
    case attributes = "dogmaAttributes"
  }
}

private final class SQLiteDatabase {
  private var handle: OpaquePointer?

  init(url: URL, readOnly: Bool = false) throws {
    let flags =
      readOnly
      ? SQLITE_OPEN_READONLY
      : SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE
    let status = sqlite3_open_v2(url.path, &handle, flags, nil)
    guard status == SQLITE_OK else {
      let message =
        handle.map { String(cString: sqlite3_errmsg($0)) }
        ?? "open"
      sqlite3_close(handle)
      throw StaticCatalogError.database("\(message) [\(url.path)]")
    }
    sqlite3_busy_timeout(handle, 5_000)
  }

  deinit {
    sqlite3_close(handle)
  }

  func execute(_ sql: String) throws {
    var errorPointer: UnsafeMutablePointer<CChar>?
    let status = sqlite3_exec(handle, sql, nil, nil, &errorPointer)
    guard status == SQLITE_OK else {
      let message =
        errorPointer.map { String(cString: $0) }
        ?? handle.map { String(cString: sqlite3_errmsg($0)) }
        ?? "execute"
      sqlite3_free(errorPointer)
      throw StaticCatalogError.database(message)
    }
  }

  func rows(_ sql: String) throws -> [[String?]] {
    var statement: OpaquePointer?
    guard
      sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        == SQLITE_OK
    else {
      throw StaticCatalogError.database(
        handle.map { String(cString: sqlite3_errmsg($0)) }
          ?? "prepare"
      )
    }
    defer { sqlite3_finalize(statement) }
    var result: [[String?]] = []
    while sqlite3_step(statement) == SQLITE_ROW {
      result.append(
        (0..<sqlite3_column_count(statement)).map { index in
          guard let text = sqlite3_column_text(statement, index)
          else { return nil }
          return String(cString: text)
        }
      )
    }
    return result
  }

  func singleRow(_ sql: String) throws -> [String?] {
    try rows(sql).first ?? []
  }

  func scalarString(_ sql: String) throws -> String? {
    try singleRow(sql).first ?? nil
  }

  func scalarInt64(_ sql: String) throws -> Int64? {
    try scalarString(sql).flatMap(Int64.init)
  }
}

private actor SQLiteBatchWriter {
  private var database: SQLiteDatabase?

  init(url: URL) throws {
    let database = try SQLiteDatabase(url: url)
    try database.execute("PRAGMA journal_mode=DELETE")
    try database.execute("PRAGMA synchronous=FULL")
    try database.execute(Self.schema)
    self.database = database
  }

  func append(_ batch: StaticDataCatalogBatch) throws {
    guard let database else {
      throw StaticCatalogError.database("writer-closed")
    }
    try database.execute("BEGIN IMMEDIATE")
    do {
      switch batch {
      case .categories(let records):
        for category in records {
          try database.execute(
            "INSERT INTO categories VALUES (\(category.externalID), \(sql(category.name)), \(category.published ? 1 : 0))"
          )
        }
      case .groups(let records):
        for group in records {
          try database.execute(
            "INSERT INTO groups_table VALUES (\(group.externalID), \(group.categoryExternalID), \(sql(group.name)), \(group.published ? 1 : 0))"
          )
        }
      case .itemTypes(let records):
        for type in records {
          try database.execute(
            """
            INSERT INTO item_types VALUES (
              \(type.externalID), \(type.groupExternalID),
              \(type.categoryExternalID), \(sql(type.marketGroupExternalID)),
              \(sql(type.metaGroupExternalID)), \(sql(type.techLevel)),
              \(sql(type.name)), \(sql(type.description)),
              \(sql(type.volume)), \(sql(type.packagedVolume)),
              \(sql(type.basePrice)), \(type.portionSize),
              \(type.published ? 1 : 0), \(sql(type.iconExternalID))
            )
            """
          )
          if let insert = localizedNameInsert(type) {
            try database.execute(insert)
          }
        }
      case .typeMaterials(let records):
        for record in records {
          for (sortOrder, material) in record.materials.enumerated() {
            try database.execute(
              """
              INSERT INTO type_materials VALUES (
                \(record.sourceTypeID), \(material.materialTypeID),
                \(material.quantity), \(sortOrder),
                \(sql(record.reprocessingSkillTypeID))
              )
              """
            )
          }
        }
      case .blueprints(let records):
        for blueprint in records {
          try database.execute(
            "INSERT INTO blueprints VALUES (\(blueprint.blueprintTypeID), \(sql(blueprint.maxProductionLimit)))"
          )
          for activity in blueprint.activities {
            try database.execute(
              "INSERT INTO blueprint_activities VALUES (\(blueprint.blueprintTypeID), \(sql(activity.activity.rawValue)), \(activity.timeSeconds))"
            )
            for material in activity.materials {
              try database.execute(
                """
                INSERT INTO blueprint_materials VALUES (
                  \(blueprint.blueprintTypeID),
                  \(sql(activity.activity.rawValue)),
                  \(material.itemTypeID),
                  \(material.typeIsResolved ? 1 : 0),
                  \(material.quantity), \(material.sortOrder)
                )
                """
              )
            }
            for product in activity.products {
              try database.execute(
                """
                INSERT INTO blueprint_products VALUES (
                  \(blueprint.blueprintTypeID),
                  \(sql(activity.activity.rawValue)),
                  \(product.itemTypeID),
                  \(product.typeIsResolved ? 1 : 0),
                  \(product.quantity), \(sql(product.probability)),
                  \(product.sortOrder)
                )
                """
              )
            }
            for skill in activity.skills {
              try database.execute(
                """
                INSERT INTO blueprint_skills VALUES (
                  \(blueprint.blueprintTypeID),
                  \(sql(activity.activity.rawValue)),
                  \(skill.itemTypeID),
                  \(skill.typeIsResolved ? 1 : 0),
                  \(skill.level), \(skill.sortOrder)
                )
                """
              )
            }
          }
        }
      case .marketGroups(let records):
        for marketGroup in records {
          try database.execute(marketGroupInsert(marketGroup))
        }
      case .decryptors(let records):
        for decryptor in records {
          try database.execute(
            """
            INSERT INTO decryptors VALUES (
              \(decryptor.itemTypeID), \(decryptor.probabilityMultiplier),
              \(decryptor.runModifier),
              \(decryptor.materialEfficiencyModifier),
              \(decryptor.timeEfficiencyModifier)
            )
            """
          )
        }
      case .typeDogma(let records):
        for record in records {
          try database.execute(typeDogmaInsert(record))
        }
      case .reactionRuleProfile(let profile):
        let data = try JSONEncoder().encode(profile)
        guard let json = String(data: data, encoding: .utf8) else {
          throw StaticCatalogError.database("reaction-profile-encoding")
        }
        try database.execute(
          "DELETE FROM reaction_rule_profile"
        )
        try database.execute(
          "INSERT INTO reaction_rule_profile VALUES (\(sql(json)))"
        )
      }
      try database.execute("COMMIT")
    } catch {
      try? database.execute("ROLLBACK")
      throw error
    }
  }

  func finalize(
    metadata: StaticDataCatalogPackageMetadata,
    counts: StaticDataCatalogCounts
  ) throws {
    guard let database else {
      throw StaticCatalogError.database("writer-closed")
    }
    try database.execute(
      """
      INSERT INTO metadata VALUES (
        \(metadata.buildNumber), \(sql(metadata.contentSHA256)),
        \(sql(metadata.officialArchiveURL)), \(counts.categories),
        \(counts.groups), \(counts.itemTypes), \(counts.blueprints),
        \(counts.activities), \(counts.materials), \(counts.products),
        \(counts.unresolvedTypeReferences)
      )
      """
    )
  }

  func close() {
    database = nil
  }

  private static let schema = """
    CREATE TABLE metadata (
      build_number INTEGER NOT NULL,
      content_hash TEXT NOT NULL,
      official_url TEXT NOT NULL,
      categories INTEGER NOT NULL,
      groups_count INTEGER NOT NULL,
      item_types INTEGER NOT NULL,
      blueprints INTEGER NOT NULL,
      activities INTEGER NOT NULL,
      materials INTEGER NOT NULL,
      products INTEGER NOT NULL,
      unresolved INTEGER NOT NULL
    );
    CREATE TABLE reaction_rule_profile (
      profile_json TEXT NOT NULL
    );
    CREATE TABLE categories (
      id INTEGER PRIMARY KEY, name TEXT NOT NULL, published INTEGER NOT NULL
    );
    CREATE TABLE groups_table (
      id INTEGER PRIMARY KEY, category_id INTEGER NOT NULL,
      name TEXT NOT NULL, published INTEGER NOT NULL
    );
    CREATE TABLE item_types (
      id INTEGER PRIMARY KEY, group_id INTEGER NOT NULL,
      category_id INTEGER NOT NULL, market_group_id INTEGER,
      meta_group_id INTEGER, tech_level INTEGER,
      name TEXT NOT NULL, description TEXT, volume REAL,
      packaged_volume REAL, base_price REAL, portion_size INTEGER NOT NULL,
      published INTEGER NOT NULL, icon_id INTEGER
    );
    CREATE TABLE blueprints (
      blueprint_type_id INTEGER PRIMARY KEY, max_production_limit INTEGER
    );
    CREATE TABLE blueprint_activities (
      blueprint_type_id INTEGER NOT NULL, activity TEXT NOT NULL,
      time_seconds INTEGER NOT NULL,
      PRIMARY KEY (blueprint_type_id, activity)
    );
    CREATE TABLE blueprint_materials (
      blueprint_type_id INTEGER NOT NULL, activity TEXT NOT NULL,
      item_type_id INTEGER NOT NULL, resolved INTEGER NOT NULL,
      quantity INTEGER NOT NULL, sort_order INTEGER NOT NULL
    );
    CREATE TABLE blueprint_products (
      blueprint_type_id INTEGER NOT NULL, activity TEXT NOT NULL,
      item_type_id INTEGER NOT NULL, resolved INTEGER NOT NULL,
      quantity INTEGER NOT NULL, probability REAL, sort_order INTEGER NOT NULL
    );
    CREATE TABLE blueprint_skills (
      blueprint_type_id INTEGER NOT NULL, activity TEXT NOT NULL,
      item_type_id INTEGER NOT NULL, resolved INTEGER NOT NULL,
      level INTEGER NOT NULL, sort_order INTEGER NOT NULL
    );
    CREATE TABLE decryptors (
      item_type_id INTEGER PRIMARY KEY,
      probability_multiplier REAL NOT NULL,
      run_modifier INTEGER NOT NULL,
      material_efficiency_modifier INTEGER NOT NULL,
      time_efficiency_modifier INTEGER NOT NULL
    );
    CREATE TABLE type_materials (
      source_type_id INTEGER NOT NULL,
      material_type_id INTEGER NOT NULL,
      quantity INTEGER NOT NULL,
      sort_order INTEGER NOT NULL,
      reprocessing_skill_type_id INTEGER,
      PRIMARY KEY (source_type_id, material_type_id)
    );
    CREATE INDEX idx_item_type_name ON item_types(name COLLATE NOCASE);
    CREATE INDEX idx_product_type ON blueprint_products(item_type_id);
    CREATE INDEX idx_material_blueprint
      ON blueprint_materials(blueprint_type_id, activity);
    CREATE INDEX idx_type_material_output
      ON type_materials(material_type_id, source_type_id);
    CREATE TABLE market_groups (
      id INTEGER PRIMARY KEY, parent_id INTEGER,
      name TEXT NOT NULL, has_types INTEGER NOT NULL
    );
    CREATE INDEX idx_market_group_parent ON market_groups(parent_id);
    CREATE INDEX idx_item_type_market_group ON item_types(market_group_id);
    CREATE INDEX idx_product_blueprint
      ON blueprint_products(blueprint_type_id, activity);
    CREATE INDEX idx_skill_blueprint
      ON blueprint_skills(blueprint_type_id, activity);
    CREATE TABLE type_dogma (
      type_id INTEGER PRIMARY KEY, attributes_json TEXT NOT NULL
    );
    CREATE TABLE item_type_localized_names (
      type_id INTEGER NOT NULL, language TEXT NOT NULL,
      name TEXT NOT NULL, PRIMARY KEY (type_id, language)
    );
    CREATE INDEX idx_item_type_localized_name
      ON item_type_localized_names(language, name COLLATE NOCASE);
    """
}

/// Stores the attribute list in the SDE's own `dogmaAttributes` shape so the
/// reader decodes exactly the values the package's typeDogma file carried.
private func typeDogmaInsert(_ record: StaticTypeDogmaSnapshot) throws
  -> String
{
  let attributes = record.attributeValues
    .sorted { $0.key < $1.key }
    .map { TypeDogmaRecord.Attribute(attributeID: $0.key, value: $0.value) }
  let encoder = JSONEncoder()
  encoder.outputFormatting = .sortedKeys
  guard
    let json = String(
      data: try encoder.encode(attributes),
      encoding: .utf8
    )
  else {
    throw StaticCatalogError.database("type-dogma-encoding")
  }
  return
    "INSERT INTO type_dogma VALUES (\(record.itemTypeID), \(sql(json)))"
}

/// German client name of a type (catalog adapter 7); English stays in
/// `item_types.name`.
private func localizedNameInsert(_ type: StaticItemTypeSnapshot) -> String? {
  guard let germanName = type.germanName, !germanName.isEmpty else { return nil }
  return
    "INSERT INTO item_type_localized_names VALUES (\(type.externalID), 'de', \(sql(germanName)))"
}

private func marketGroupInsert(_ group: StaticMarketGroupSnapshot) -> String {
  "INSERT INTO market_groups VALUES (\(group.externalID), \(sql(group.parentExternalID)), \(sql(group.name)), \(group.hasTypes ? 1 : 0))"
}

private func sql(_ value: String?) -> String {
  guard let value else { return "NULL" }
  return "'\(value.replacingOccurrences(of: "'", with: "''"))'"
}

private func sql<T: CustomStringConvertible>(_ value: T?) -> String {
  value.map { String(describing: $0) } ?? "NULL"
}
