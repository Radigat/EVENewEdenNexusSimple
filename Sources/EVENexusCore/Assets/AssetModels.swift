import Foundation

public enum AssetLocationKind: String, Codable, Sendable {
  public static let minimumPlayerStructureID: Int64 = 1_000_000_000_000

  case station
  case structure
  case solarSystem
  case item
  case unresolved

  public init(esiValue: String) {
    switch esiValue {
    case "station": self = .station
    case "other", "structure": self = .structure
    case "solar_system": self = .solarSystem
    case "item": self = .item
    default: self = .unresolved
    }
  }

  public init(esiValue: String, locationID: Int64) {
    if esiValue == "other"
      || (esiValue == "station"
        && locationID >= Self.minimumPlayerStructureID)
    {
      self = .structure
    } else {
      self.init(esiValue: esiValue)
    }
  }
}

public struct AssetItem: Identifiable, Codable, Hashable, Sendable {
  public let id: Int64
  public let typeID: Int64
  public let quantity: Int64
  public let locationID: Int64
  public let locationKind: AssetLocationKind
  public let locationFlag: String
  public let singleton: Bool
  public let isBlueprintCopy: Bool?

  public init(
    id: Int64,
    typeID: Int64,
    quantity: Int64,
    locationID: Int64,
    locationKind: AssetLocationKind,
    locationFlag: String,
    singleton: Bool,
    isBlueprintCopy: Bool? = nil
  ) {
    self.id = id
    self.typeID = typeID
    self.quantity = quantity
    self.locationID = locationID
    self.locationKind = locationKind
    self.locationFlag = locationFlag
    self.singleton = singleton
    self.isBlueprintCopy = isBlueprintCopy
  }
}

public enum AssetLocationClassifier {
  /// ESI may label an asset located directly in an Upwell structure as
  /// `item`, even though the large location ID is not another asset record.
  /// Such an orphan parent is a structure-location candidate, while a matching
  /// item ID remains an ordinary container.
  public static func structureCandidateIDs(
    in items: [AssetItem]
  ) -> Set<Int64> {
    let itemIDs = Set(items.map(\.id))
    return Set(
      items.compactMap { item in
        if item.locationKind == .structure {
          return item.locationID
        }
        guard item.locationKind == .item,
          item.locationID >= AssetLocationKind.minimumPlayerStructureID,
          !itemIDs.contains(item.locationID)
        else { return nil }
        return item.locationID
      }
    )
  }

  public static func applyingStructureRoots(
    to items: [AssetItem],
    candidateIDs: Set<Int64>
  ) -> [AssetItem] {
    guard !candidateIDs.isEmpty else { return items }
    return items.map { item in
      guard item.locationKind == .item,
        candidateIDs.contains(item.locationID)
      else { return item }
      return AssetItem(
        id: item.id,
        typeID: item.typeID,
        quantity: item.quantity,
        locationID: item.locationID,
        locationKind: .structure,
        locationFlag: item.locationFlag,
        singleton: item.singleton,
        isBlueprintCopy: item.isBlueprintCopy
      )
    }
  }
}

public struct AssetRootLocation: Codable, Hashable, Sendable {
  public let id: Int64
  public let kind: AssetLocationKind

  public init(id: Int64, kind: AssetLocationKind) {
    self.id = id
    self.kind = kind
  }
}

private enum CachedAssetRootLocation {
  case resolved(AssetRootLocation)
  case unresolved

  var value: AssetRootLocation? {
    switch self {
    case .resolved(let location): location
    case .unresolved: nil
    }
  }
}

private struct AssetRootLocationResolver {
  private let itemsByID: [Int64: AssetItem]
  private var cache: [Int64: CachedAssetRootLocation] = [:]

  init(items: [AssetItem]) {
    itemsByID = items.reduce(into: [Int64: AssetItem]()) {
      $0[$1.id] = $0[$1.id] ?? $1
    }
  }

  mutating func rootLocation(for item: AssetItem) -> AssetRootLocation? {
    var locationID = item.locationID
    var kind = item.locationKind
    guard kind == .item else {
      return kind == .unresolved
        ? nil
        : AssetRootLocation(id: locationID, kind: kind)
    }
    if let cached = cache[locationID] {
      return cached.value
    }
    var path: [Int64] = []
    var visited = Set<Int64>()

    while kind == .item {
      if let cached = cache[locationID] {
        cache(cached, for: path)
        return cached.value
      }
      guard visited.insert(locationID).inserted,
        let container = itemsByID[locationID]
      else {
        cache(.unresolved, for: path)
        return nil
      }
      path.append(locationID)
      locationID = container.locationID
      kind = container.locationKind
    }

    let result: CachedAssetRootLocation =
      kind == .unresolved
      ? .unresolved
      : .resolved(AssetRootLocation(id: locationID, kind: kind))
    cache(result, for: path)
    return result.value
  }

  private mutating func cache(
    _ result: CachedAssetRootLocation,
    for itemIDs: [Int64]
  ) {
    for itemID in itemIDs {
      cache[itemID] = result
    }
  }
}

private struct AssetAncestorTypeResolver {
  private let itemsByID: [Int64: AssetItem]
  private var cache: [Int64: [Int64]] = [:]

  init(items: [AssetItem]) {
    itemsByID = items.reduce(into: [Int64: AssetItem]()) {
      $0[$1.id] = $0[$1.id] ?? $1
    }
  }

  mutating func ancestorTypeIDs(for item: AssetItem) -> [Int64] {
    guard item.locationKind == .item else { return [] }
    if let cached = cache[item.locationID] { return cached }

    var locationID = item.locationID
    var path: [AssetItem] = []
    var visited = Set<Int64>()
    var suffix: [Int64] = []
    while let container = itemsByID[locationID] {
      if let cached = cache[locationID] {
        suffix = cached
        break
      }
      guard visited.insert(locationID).inserted else { return [] }
      path.append(container)
      guard container.locationKind == .item else { break }
      locationID = container.locationID
    }

    let result = path.map(\.typeID) + suffix
    for index in path.indices {
      cache[path[index].id] = Array(result.dropFirst(index))
    }
    return result
  }
}

public struct AssetSnapshot: Identifiable, Codable, Sendable {
  public let id: UUID
  public let characterID: Int64
  public let corporationID: Int64?
  public let corporationName: String?
  public let corporationDivisionNames: [Int: String]?
  public let capturedAt: Date
  public let state: DataFreshness
  public let items: [AssetItem]
  public let unresolvedLocationIDs: Set<Int64>
  public let resolvedLocationNames: [Int64: String]?
  public let unresolvedLocationNameIDs: Set<Int64>?
  public let resolvedStructureTypeIDs: [Int64: Int64]?
  /// ESI `Last-Modified` of the asset list: when ESI built it. ESI keeps a
  /// list for up to an hour, so two characters read seconds apart can show
  /// different moments. Snapshots stored before 2026-12-05 carry `nil`.
  public let esiGeneratedAt: Date?
  /// ESI `Expires` of the asset list: from then on ESI builds a newer one.
  public let esiExpiresAt: Date?
  /// Assembled items that left this list during the last hours and have not
  /// come back (see `AssetDepartureTracker`).
  public let departures: [AssetDeparture]?

  public init(
    id: UUID = UUID(),
    characterID: Int64,
    corporationID: Int64? = nil,
    corporationName: String? = nil,
    corporationDivisionNames: [Int: String]? = nil,
    capturedAt: Date = .now,
    state: DataFreshness,
    items: [AssetItem],
    unresolvedLocationIDs: Set<Int64> = [],
    resolvedLocationNames: [Int64: String]? = nil,
    unresolvedLocationNameIDs: Set<Int64>? = nil,
    resolvedStructureTypeIDs: [Int64: Int64]? = nil,
    esiGeneratedAt: Date? = nil,
    esiExpiresAt: Date? = nil,
    departures: [AssetDeparture]? = nil
  ) {
    self.id = id
    self.characterID = characterID
    self.corporationID = corporationID
    self.corporationName = corporationName
    self.corporationDivisionNames = corporationDivisionNames
    self.capturedAt = capturedAt
    self.state = state
    self.items = items
    self.unresolvedLocationIDs = unresolvedLocationIDs
    self.resolvedLocationNames = resolvedLocationNames
    self.unresolvedLocationNameIDs = unresolvedLocationNameIDs
    self.resolvedStructureTypeIDs = resolvedStructureTypeIDs
    self.esiGeneratedAt = esiGeneratedAt
    self.esiExpiresAt = esiExpiresAt
    self.departures = departures
  }

  public var ownerID: Int64 {
    corporationID ?? characterID
  }

  /// The moment this list shows: the ESI build time, otherwise the capture
  /// time, which is never earlier than the build time.
  public var dataGeneratedAt: Date {
    esiGeneratedAt ?? capturedAt
  }

  /// Items of all departures, contents included.
  public var departedItems: [AssetItem] {
    (departures ?? []).flatMap(\.items)
  }

  public var departedBlueprints: [OwnedBlueprintInstance] {
    (departures ?? []).flatMap(\.blueprints)
  }

  public func replacingDepartures(_ departures: [AssetDeparture]) -> AssetSnapshot {
    AssetSnapshot(
      id: id,
      characterID: characterID,
      corporationID: corporationID,
      corporationName: corporationName,
      corporationDivisionNames: corporationDivisionNames,
      capturedAt: capturedAt,
      state: state,
      items: items,
      unresolvedLocationIDs: unresolvedLocationIDs,
      resolvedLocationNames: resolvedLocationNames,
      unresolvedLocationNameIDs: unresolvedLocationNameIDs,
      resolvedStructureTypeIDs: resolvedStructureTypeIDs,
      esiGeneratedAt: esiGeneratedAt,
      esiExpiresAt: esiExpiresAt,
      departures: departures.isEmpty ? nil : departures
    )
  }

  public func quantities(at locationID: Int64) -> [Int64: Int64] {
    var resolver = AssetRootLocationResolver(items: items)
    return
      items.lazy
      .filter {
        resolver.rootLocation(for: $0)?.id == locationID
      }
      .reduce(into: [:]) { result, item in
        result[item.typeID] = Self.saturatedAdd(
          result[item.typeID, default: 0],
          item.quantity
        )
      }
  }

  public func rootLocation(for item: AssetItem) -> AssetRootLocation? {
    var resolver = AssetRootLocationResolver(items: items)
    return resolver.rootLocation(for: item)
  }

  func itemsWithWarehouseContexts() -> [(
    item: AssetItem,
    location: AssetRootLocation?,
    ancestorTypeIDs: [Int64]
  )] {
    var rootResolver = AssetRootLocationResolver(items: items)
    var ancestorResolver = AssetAncestorTypeResolver(items: items)
    return items.map { item in
      (
        item,
        rootResolver.rootLocation(for: item),
        ancestorResolver.ancestorTypeIDs(for: item)
      )
    }
  }

  private static func saturatedAdd(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    let (result, overflow) = lhs.addingReportingOverflow(rhs)
    if overflow { return rhs >= 0 ? Int64.max : Int64.min }
    return result
  }
}

public struct StockSource: Codable, Hashable, Sendable {
  public enum Kind: String, Codable, Sendable {
    case assetSnapshot
    case warehouse
    case manual
  }

  public let kind: Kind
  public let reference: String

  public init(kind: Kind, reference: String) {
    self.kind = kind
    self.reference = reference
  }
}

public struct StockAllocation: Identifiable, Codable, Equatable, Sendable {
  public let id: UUID
  public let typeID: Int64
  public let quantity: Int64
  public let source: StockSource

  public init(
    id: UUID = UUID(),
    typeID: Int64,
    quantity: Int64,
    source: StockSource
  ) {
    self.id = id
    self.typeID = typeID
    self.quantity = quantity
    self.source = source
  }
}

/// An assembled item (container, ship and the like) that left a character's
/// asset list between two ESI reads, together with everything it contained.
/// It can be a hand-over to another own character whose asset list ESI has
/// not rebuilt yet (owner decision 2026-12-05).
public struct AssetDeparture: Codable, Equatable, Sendable {
  public let rootItemID: Int64
  /// Build time of the first asset list without the item.
  public let missingSince: Date
  /// The departed assembled item first, then its departed contents.
  public let items: [AssetItem]
  /// ESI blueprint records of departed blueprints, for their last known value.
  public let blueprints: [OwnedBlueprintInstance]

  public init(
    rootItemID: Int64,
    missingSince: Date,
    items: [AssetItem],
    blueprints: [OwnedBlueprintInstance] = []
  ) {
    self.rootItemID = rootItemID
    self.missingSince = missingSince
    self.items = items
    self.blueprints = blueprints
  }
}

/// Finds assembled items that left an asset list between two reads.
///
/// Only assembled, non-blueprint items count as a departure, with all their
/// departed contents. Loose stacks and blueprints leave lists all the time
/// (merged stacks, sell orders, job materials and installed blueprints) and
/// would bury real hand-overs; they are not tracked.
public enum AssetDepartureTracker {
  /// Departures older than this are dropped. ESI rebuilds an asset list at
  /// least hourly, so an own character that has not shown the item by then is
  /// no plausible receiver any more.
  public static let retention: TimeInterval = 6 * 3_600

  /// The departures of `latest`: those carried over from `previous` that have
  /// not come back and are not older than `retention`, plus the assembled
  /// items that `previous` held and `latest` no longer holds.
  public static func departures(
    previous: AssetSnapshot?,
    previousBlueprints: [OwnedBlueprintInstance],
    latest: AssetSnapshot
  ) -> [AssetDeparture] {
    let latestIDs = Set(latest.items.map(\.id))
    let missingSince = latest.dataGeneratedAt
    let oldest = missingSince.addingTimeInterval(-retention)
    let carried = (previous?.departures ?? []).filter {
      !latestIDs.contains($0.rootItemID) && $0.missingSince >= oldest
    }
    // Only a newer list can show that something left; the same list served
    // again, or an older one, says nothing about departures.
    guard let previous,
      previous.characterID == latest.characterID,
      previous.dataGeneratedAt < missingSince
    else { return carried }

    var itemsByID: [Int64: AssetItem] = [:]
    for item in previous.items where itemsByID[item.id] == nil {
      itemsByID[item.id] = item
    }
    let departedIDs = Set(itemsByID.keys).subtracting(latestIDs)
    guard !departedIDs.isEmpty else { return carried }
    let carriedRootIDs = Set(carried.map(\.rootItemID))
    let blueprintIDs = Set(previousBlueprints.map(\.id))

    var children: [Int64: [AssetItem]] = [:]
    for id in departedIDs {
      guard let item = itemsByID[id], item.locationKind == .item,
        departedIDs.contains(item.locationID)
      else { continue }
      children[item.locationID, default: []].append(item)
    }
    let roots = departedIDs.compactMap { id -> AssetItem? in
      guard let item = itemsByID[id],
        item.singleton,
        !isBlueprint(item, blueprintIDs: blueprintIDs),
        !(item.locationKind == .item && departedIDs.contains(item.locationID)),
        !carriedRootIDs.contains(id)
      else { return nil }
      return item
    }.sorted { $0.id < $1.id }

    var result = carried
    for root in roots {
      var group = [root]
      var pending = [root.id]
      var visited: Set<Int64> = [root.id]
      while let parentID = pending.popLast() {
        for child in (children[parentID] ?? []).sorted(by: { $0.id < $1.id })
        where visited.insert(child.id).inserted {
          group.append(child)
          pending.append(child.id)
        }
      }
      result.append(
        AssetDeparture(
          rootItemID: root.id,
          missingSince: missingSince,
          items: group,
          blueprints: previousBlueprints
            .filter { visited.contains($0.id) }
            .sorted { $0.id < $1.id }
        )
      )
    }
    return result
  }

  private static func isBlueprint(
    _ item: AssetItem,
    blueprintIDs: Set<Int64>
  ) -> Bool {
    blueprintIDs.contains(item.id) || item.isBlueprintCopy != nil
      || item.quantity < 0
  }
}
