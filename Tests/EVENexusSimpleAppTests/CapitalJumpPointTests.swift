@testable import EVENexusCore
import Foundation
import Testing

@testable import EVENexusSimpleApp

/// Owner decision 30.11.2026: produced capitals jump from the Home Hub to the
/// Coalition Hub with the same endpoint rule as cargo. A high-security hub
/// needs a jump point; otherwise the capital route stays unavailable with
/// its reason. DOTLAN is never reached in these cases.
@MainActor
@Suite("Capital routes use the logistics jump points", .serialized)
struct CapitalJumpPointTests {
  /// Answers the ESI universe lookups of three fixture systems; everything
  /// else is unavailable.
  private struct UniverseTransport: ESIHTTPTransporting {
    static let homeSystem: Int64 = 30_002_187
    static let coalitionSystem: Int64 = 30_000_002
    static let jumpPointSystem: Int64 = 30_002_813

    private static let systems: [Int64: (name: String, security: Double)] = [
      homeSystem: ("Amarr", 1.0),
      coalitionSystem: ("C-J6MT", -0.2),
      jumpPointSystem: ("Tama", 0.3),
    ]

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
      let url = try #require(request.url)
      let segments = url.path.split(separator: "/").map(String.init)
      let body: [String: Any]
      switch segments {
      case let path where path.count == 3 && path[0] == "universe" && path[1] == "systems":
        guard let id = Int64(path[2]), let system = Self.systems[id] else {
          return (Data("{\"error\":\"not found\"}".utf8), Self.response(url, status: 404))
        }
        body = [
          "system_id": id,
          "name": system.name,
          "security_status": system.security,
          "constellation_id": 20_000_001,
        ]
      case let path
      where path.count == 3 && path[0] == "universe" && path[1] == "constellations":
        body = ["constellation_id": 20_000_001, "name": "Fixture", "region_id": 10_000_001]
      case let path where path.count == 3 && path[0] == "universe" && path[1] == "regions":
        body = ["region_id": 10_000_001, "name": "Fixture Region"]
      default:
        return (Data("{\"error\":\"not found\"}".utf8), Self.response(url, status: 404))
      }
      let data = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
      return (data, Self.response(url, status: 200))
    }

    private static func response(_ url: URL, status: Int) -> HTTPURLResponse {
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "en_US_POSIX")
      formatter.timeZone = TimeZone(identifier: "GMT")
      formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
      return HTTPURLResponse(
        url: url,
        statusCode: status,
        httpVersion: "HTTP/1.1",
        headerFields: [
          "Content-Type": "application/json",
          "Expires": formatter.string(from: Date().addingTimeInterval(3_600)),
          "Last-Modified": "Sun, 01 Nov 2026 12:00:00 GMT",
        ]
      )!
    }
  }

  private let carrier = CapitalSelfJumpProduct(
    typeID: 23_757,
    name: "Fixture Carrier",
    groupName: "Carrier"
  )

  private func load(
    jumpPoint: Bool,
    ownJumpFreighter: Bool = true
  ) async throws -> PlannerJumpFreighterRouteLoad {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(
      "eve-capital-jump-point-\(UUID().uuidString)",
      isDirectory: true
    )
    defer { try? FileManager.default.removeItem(at: root) }
    let runtime = RuntimeState(
      dataRoot: root,
      startBackgroundServices: false,
      esiTransport: UniverseTransport()
    )
    let home = TradingLocationConfiguration(location: .amarr)
    let coalition = TradingLocationConfiguration(
      location: ProcurementLocation(
        id: "structure:1040000000001",
        name: "Coalition Keepstar",
        locationID: 1_040_000_000_001,
        kind: .playerStructure,
        solarSystemID: UniverseTransport.coalitionSystem,
        regionID: 10_000_001
      )
    )
    var logistics = LogisticsConfiguration(isEnabled: true)
    logistics.jumpFreighter.isEnabled = ownJumpFreighter
    if jumpPoint {
      logistics.setJumpPoint(
        LogisticsJumpPoint(
          tradingLocationID: home.id,
          solarSystemID: UniverseTransport.jumpPointSystem,
          solarSystemName: "Tama"
        ),
        for: home.id
      )
    }
    runtime.productionBasis = ProductionBasis(
      tradingLocations: [home, coalition],
      homeTradingLocationID: home.id,
      coalitionTradingLocationID: coalition.id,
      logistics: logistics
    )
    return await runtime.plannerJumpFreighterRouteLoad(
      configuration: runtime.productionBasis.logistics.jumpFreighter,
      homeHub: runtime.productionBasis.homeTradingLocation,
      coalitionHub: runtime.productionBasis.coalitionTradingLocation,
      capabilities: [],
      capitalProducts: [carrier]
    )
  }

  @Test
  func aHighSecurityHomeHubWithoutJumpPointKeepsTheCapitalUnavailable() async throws {
    let result = try await load(jumpPoint: false)
    #expect(result.capitalWarnings.map(\.code) == ["logistics.jump-point-missing"])
    #expect(result.capitalRoutes[carrier.typeID]?.state == .unavailable)
    #expect(result.route == nil)
  }

  /// With a jump point the endpoints resolve; the run then stops at the
  /// missing pilot, before any DOTLAN request.
  @Test
  func aJumpPointLetsTheCapitalRouteContinue() async throws {
    let result = try await load(jumpPoint: true)
    #expect(result.capitalWarnings.map(\.code) == ["capital-self-jump.pilot-unavailable"])
    #expect(result.capitalRoutes.isEmpty)
  }

  @Test
  func withoutOwnJumpFreighterNothingIsLoaded() async throws {
    let result = try await load(jumpPoint: false, ownJumpFreighter: false)
    #expect(result.capitalWarnings.isEmpty)
    #expect(result.capitalRoutes.isEmpty)
  }
}
