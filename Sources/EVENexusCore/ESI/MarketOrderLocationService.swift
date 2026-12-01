import Foundation

/// Station or structure of an own market order with its solar system.
public struct MarketOrderPlace: Codable, Equatable, Sendable {
  public let name: String
  public let solarSystemID: Int64
  /// `nil` when the system name could not be resolved.
  public let solarSystemName: String?

  public init(name: String, solarSystemID: Int64, solarSystemName: String?) {
    self.name = name
    self.solarSystemID = solarSystemID
    self.solarSystemName = solarSystemName
  }
}

private struct ESIOrderStationDetails: Decodable, Sendable {
  let name: String
  let solarSystemID: Int64

  private enum CodingKeys: String, CodingKey {
    case name
    case solarSystemID = "system_id"
  }
}

/// Resolves the places of own market orders for the market order overview
/// (owner request 30.11.2026): NPC stations through the public station
/// route, player structures through the docking-access structure route and
/// system names through `/universe/names`. A place that cannot be resolved
/// is missing from the result; it is never guessed.
public struct MarketOrderLocationService: Sendable {
  public static let maximumConcurrentStationRequests = 6
  private let esi: ESIClient

  public init(esi: ESIClient) {
    self.esi = esi
  }

  public func places(
    for locationIDs: Set<Int64>,
    lease: AccessTokenLease
  ) async -> [Int64: MarketOrderPlace] {
    let accepted = locationIDs.filter { $0 > 0 }
    let structureIDs = accepted.filter {
      $0 >= AssetLocationKind.minimumPlayerStructureID
    }
    let stationIDs = accepted.subtracting(structureIDs)
    async let structureSnapshot = PlayerStructureSearchService(esi: esi)
      .resolveKnownStructures(structureIDs: structureIDs, lease: lease)
    async let stationPlaces = stations(stationIDs)
    var located: [Int64: (name: String, solarSystemID: Int64)] = await stationPlaces
    for structure in await structureSnapshot.value ?? [] {
      located[structure.id] = (structure.name, structure.solarSystemID)
    }
    let systemIDs = Set(located.values.map(\.solarSystemID))
    let systemNames =
      systemIDs.isEmpty
      ? [:] : await UniverseNameService(esi: esi).names(for: systemIDs).value ?? [:]
    return located.mapValues {
      MarketOrderPlace(
        name: $0.name,
        solarSystemID: $0.solarSystemID,
        solarSystemName: systemNames[$0.solarSystemID]
      )
    }
  }

  private func stations(
    _ stationIDs: Set<Int64>
  ) async -> [Int64: (name: String, solarSystemID: Int64)] {
    let sortedIDs = stationIDs.sorted()
    var values: [Int64: (name: String, solarSystemID: Int64)] = [:]
    let esi = self.esi
    for start in stride(
      from: 0,
      to: sortedIDs.count,
      by: Self.maximumConcurrentStationRequests
    ) {
      guard !Task.isCancelled else { break }
      let batch = sortedIDs[
        start..<min(start + Self.maximumConcurrentStationRequests, sortedIDs.count)
      ]
      await withTaskGroup(of: (Int64, ESIOrderStationDetails?).self) { group in
        for stationID in batch {
          group.addTask {
            let details = try? await esi.get(
              ESIOrderStationDetails.self,
              endpoint: ESIEndpoint(path: "/universe/stations/\(stationID)/")
            ).value
            return (stationID, details)
          }
        }
        for await (stationID, details) in group {
          if let details, details.solarSystemID > 0 {
            values[stationID] = (details.name, details.solarSystemID)
          }
        }
      }
    }
    return values
  }
}
