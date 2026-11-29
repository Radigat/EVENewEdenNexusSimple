import EVENexusCore
import Foundation
import Testing

@testable import EVENexusSimpleApp

/// Sort rules of the Jump Freighter service route table (AGENTS.md
/// "Sortable data tables", owner request 28.11.2026).
@Suite("Jump Freighter service route table")
struct JumpFreighterServiceRouteTableTests {
  private static func route(
    _ name: String,
    id: String,
    minimumPrice: Double? = nil,
    rushFee: Double? = nil
  ) -> JumpFreighterServiceRouteLine {
    JumpFreighterServiceRouteLine(
      route: JumpFreighterServiceRoute(
        id: UUID(uuidString: id)!,
        name: name,
        minimumPrice: minimumPrice,
        rushFee: rushFee
      )
    )
  }

  private static let lines = [
    route("C", id: "00000000-0000-0000-0000-000000000003", minimumPrice: 5_000_000),
    route("A", id: "00000000-0000-0000-0000-000000000001"),
    route("", id: "00000000-0000-0000-0000-000000000004", minimumPrice: 1_000_000),
    route("B", id: "00000000-0000-0000-0000-000000000002", minimumPrice: 5_000_000),
  ]

  private static func sorted(
    _ comparator: KeyPathComparator<JumpFreighterServiceRouteLine>
  ) -> [String] {
    lines.sorted(using: [comparator, KeyPathComparator(\.idKey)])
      .map(\.route.name)
  }

  @Test
  func missingValuesFollowKnownOnesAscendingAndLeadDescending() {
    // No minimum price counts as missing.
    #expect(Self.sorted(KeyPathComparator(\.minimumKey)) == ["", "B", "C", "A"])
    #expect(
      Self.sorted(KeyPathComparator(\.minimumKey, order: .reverse)) == ["A", "B", "C", ""]
    )
    // An empty name is missing and sorts last.
    #expect(Self.sorted(KeyPathComparator(\.nameKey)) == ["A", "B", "C", ""])
  }

  @Test
  func equalValuesKeepTheRouteIdentityOrder() {
    // B and C share the 5M minimum; the route ID decides.
    let order = Self.sorted(KeyPathComparator(\.minimumKey))
    #expect(order.firstIndex(of: "B")! < order.firstIndex(of: "C")!)
    // Unavailable rush is missing for every route: identity order only.
    #expect(Self.sorted(KeyPathComparator(\.rushKey)) == ["A", "B", "C", ""])
  }
}
