import Foundation
import Testing

@testable import EVENexusCore

/// Hand-overs between own characters (owner decision 2026-12-05): ESI keeps
/// every character's asset list for up to an hour, so a container that left
/// one character can be missing from the other's list for a while.
@Suite("Asset transit between own characters")
struct AssetTransitTests {
  private let base = Date(timeIntervalSince1970: 1_800_000_000)
  private let structureID: Int64 = 1_046_987_538_959

  private var source: SourceIdentity {
    SourceIdentity(
      provider: "ESI",
      version: EVEConstants.esiCompatibilityDate,
      capturedAt: base,
      snapshotID: UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    )
  }

  private func time(_ minutes: Double) -> Date {
    base.addingTimeInterval(minutes * 60)
  }

  private func container(_ id: Int64) -> AssetItem {
    AssetItem(
      id: id, typeID: 17_366, quantity: 1, locationID: structureID,
      locationKind: .structure, locationFlag: "Hangar", singleton: true)
  }

  private func stack(
    _ id: Int64, typeID: Int64 = 34, quantity: Int64 = 1_000, in parent: Int64? = nil
  ) -> AssetItem {
    AssetItem(
      id: id, typeID: typeID, quantity: quantity,
      locationID: parent ?? structureID,
      locationKind: parent == nil ? .structure : .item,
      locationFlag: parent == nil ? "Hangar" : "AutoFit", singleton: false)
  }

  private func blueprintCopy(_ id: Int64, in parent: Int64? = nil) -> AssetItem {
    AssetItem(
      id: id, typeID: 901, quantity: 1, locationID: parent ?? structureID,
      locationKind: parent == nil ? .structure : .item,
      locationFlag: parent == nil ? "Hangar" : "AutoFit", singleton: true,
      isBlueprintCopy: true)
  }

  private func snapshot(
    character: Int64,
    items: [AssetItem],
    generatedAt: Date?,
    capturedAt: Date? = nil,
    expiresAt: Date? = nil,
    departures: [AssetDeparture]? = nil
  ) -> AssetSnapshot {
    AssetSnapshot(
      characterID: character,
      capturedAt: capturedAt ?? generatedAt ?? base,
      state: .fresh,
      items: items,
      esiGeneratedAt: generatedAt,
      esiExpiresAt: expiresAt,
      departures: departures
    )
  }

  // MARK: Departures

  @Test
  func assembledContainerDepartsWithItsContents() throws {
    let previous = snapshot(
      character: 1,
      items: [
        container(100), stack(101, in: 100), container(102), stack(103, in: 102),
        blueprintCopy(104, in: 100), stack(105), blueprintCopy(106), stack(107),
      ],
      generatedAt: time(0)
    )
    let latest = snapshot(character: 1, items: [stack(107)], generatedAt: time(60))
    let departures = AssetDepartureTracker.departures(
      previous: previous, previousBlueprints: [], latest: latest)
    // Containers count with their contents; the loose stack 105 and the loose
    // blueprint copy 106 left too, but are not tracked.
    #expect(departures.map(\.rootItemID) == [100, 102])
    let first = try #require(departures.first)
    #expect(first.items.map(\.id) == [100, 101, 104])
    #expect(first.missingSince == time(60))
  }

  @Test
  func nestedContainerBelongsToItsOuterDeparture() {
    let previous = snapshot(
      character: 1,
      items: [
        container(100),
        AssetItem(
          id: 110, typeID: 17_366, quantity: 1, locationID: 100, locationKind: .item,
          locationFlag: "AutoFit", singleton: true),
        stack(111, in: 110),
      ],
      generatedAt: time(0)
    )
    let latest = snapshot(character: 1, items: [], generatedAt: time(60))
    let departures = AssetDepartureTracker.departures(
      previous: previous, previousBlueprints: [], latest: latest)
    #expect(departures.map(\.rootItemID) == [100])
    #expect(departures.first?.items.map(\.id) == [100, 110, 111])
  }

  @Test
  func blueprintRecordsMarkSingletonOriginalsAndTravelWithTheirContainer() {
    let original = AssetItem(
      id: 120, typeID: 900, quantity: 1, locationID: structureID, locationKind: .structure,
      locationFlag: "Hangar", singleton: true)
    let inside = AssetItem(
      id: 121, typeID: 900, quantity: 1, locationID: 100, locationKind: .item,
      locationFlag: "AutoFit", singleton: true)
    let records = [120, 121].map {
      OwnedBlueprintInstance(
        id: $0, blueprintTypeID: 900, locationID: structureID, quantity: -1, runs: -1,
        materialEfficiency: 10, timeEfficiency: 20, source: source)
    }
    let previous = snapshot(
      character: 1, items: [container(100), inside, original], generatedAt: time(0))
    let latest = snapshot(character: 1, items: [], generatedAt: time(60))
    let departures = AssetDepartureTracker.departures(
      previous: previous, previousBlueprints: records, latest: latest)
    #expect(departures.map(\.rootItemID) == [100])
    #expect(departures.first?.blueprints.map(\.id) == [121])
  }

  @Test
  func sameOrOlderListShowsNoNewDeparture() {
    let previous = snapshot(character: 1, items: [container(100)], generatedAt: time(60))
    for generatedAt in [time(60), time(30)] {
      let latest = snapshot(character: 1, items: [], generatedAt: generatedAt)
      #expect(
        AssetDepartureTracker.departures(
          previous: previous, previousBlueprints: [], latest: latest
        ).isEmpty)
    }
  }

  @Test
  func carriedDeparturesEndWhenTheItemReturnsOrAfterTheRetention() {
    let recent = AssetDeparture(
      rootItemID: 100, missingSince: time(0), items: [container(100)])
    let returning = AssetDeparture(
      rootItemID: 200, missingSince: time(0), items: [container(200)])
    let expired = AssetDeparture(
      rootItemID: 300, missingSince: time(-400), items: [container(300)])
    let previous = snapshot(
      character: 1, items: [], generatedAt: time(0),
      departures: [recent, returning, expired])
    let latest = snapshot(character: 1, items: [container(200)], generatedAt: time(60))
    let departures = AssetDepartureTracker.departures(
      previous: previous, previousBlueprints: [], latest: latest)
    #expect(departures.map(\.rootItemID) == [100])
  }

  @Test
  func trackingDecodesStoredListsAndKeepsUnusableResults() throws {
    let previous = Sourced(
      state: .fresh,
      value: snapshot(character: 1, items: [container(100), stack(101, in: 100)],
        generatedAt: time(0)),
      source: source)
    let latest = Sourced(
      state: .fresh, value: snapshot(character: 1, items: [], generatedAt: time(60)),
      source: source)
    let tracked = AssetDepartureTracking.tracking(
      latest, previousAssets: try JSONEncoder().encode(previous), previousBlueprints: nil)
    #expect(tracked.value?.departures?.map(\.rootItemID) == [100])
    #expect(tracked.value?.id == latest.value?.id)

    let failed = Sourced<AssetSnapshot>(state: .unavailable, value: nil, source: source)
    let untouched = AssetDepartureTracking.tracking(
      failed, previousAssets: try JSONEncoder().encode(previous), previousBlueprints: nil)
    #expect(untouched.value == nil)
    #expect(untouched.state == .unavailable)
  }

  @Test
  func storedSnapshotsWithoutTheNewFieldsStillDecode() throws {
    let legacy = Data(
      """
      {"id":"00000000-0000-0000-0000-0000000000B1","characterID":1,
      "capturedAt":0,"state":"fresh","items":[],"unresolvedLocationIDs":[]}
      """.utf8)
    let decoded = try JSONDecoder().decode(AssetSnapshot.self, from: legacy)
    #expect(decoded.esiGeneratedAt == nil)
    #expect(decoded.departures == nil)
    #expect(decoded.dataGeneratedAt == decoded.capturedAt)
  }

  @Test
  func esiLastModifiedHeaderParses() {
    #expect(
      ESIClient.httpDate("Sat, 05 Dec 2026 21:59:57 GMT")
        == Date(timeIntervalSince1970: 1_796_507_997))
  }

  // MARK: Valuation

  private var prices: ReferencePriceSnapshot {
    ReferencePriceSnapshot(
      capturedAt: time(90),
      prices: [
        34: AdjustedPrice(typeID: 34, adjustedPrice: 4, averagePrice: 5),
        17_366: AdjustedPrice(typeID: 17_366, adjustedPrice: 100, averagePrice: 100),
      ],
      source: source)
  }

  /// Containers, minerals and the unpriced fixtures are no blueprints.
  private var classifications: [Int64: IndustryItemClassification] {
    let item = IndustryItemClassification(
      categoryName: "Material", groupName: "Mineral", manufacturingCategory: .module)
    return [17_366: item, 34: item, 60: item, 999: item]
  }

  private func project(
    _ inputs: [DashboardWealthCharacterInput], now: Date
  ) -> DashboardWealthSnapshot {
    DashboardWealthProjector.project(
      inputs: inputs, prices: prices, assetClassifications: classifications, now: now)
  }

  private func input(
    _ id: Int64, _ name: String, _ snapshot: AssetSnapshot
  ) -> DashboardWealthCharacterInput {
    DashboardWealthCharacterInput(
      character: CharacterIdentity(id: id, name: name, corporationID: nil),
      wallet: Sourced(state: .fresh, value: 0, source: source),
      assets: Sourced(state: .fresh, value: snapshot, source: source))
  }

  /// Giver 1 lost container 100 (5,100 ISK with contents) in its list built
  /// at minute 60; receiver 2 has a list from minute 20, valid until 80.
  private func handOver(
    receiverItems: [AssetItem] = [],
    receiverGeneratedAt: Date? = nil,
    receiverCapturedAt: Date? = nil,
    receiverExpiresAt: Date? = nil,
    departureItems: [AssetItem]? = nil
  ) -> [DashboardWealthCharacterInput] {
    let departure = AssetDeparture(
      rootItemID: 100, missingSince: time(60),
      items: departureItems ?? [container(100), stack(101, in: 100)])
    return [
      input(
        1, "Giver",
        snapshot(
          character: 1, items: [stack(107)], generatedAt: time(60),
          departures: [departure])),
      input(
        2, "Receiver",
        snapshot(
          character: 2, items: receiverItems,
          generatedAt: receiverGeneratedAt ?? time(20),
          capturedAt: receiverCapturedAt,
          expiresAt: receiverExpiresAt ?? time(80))),
    ]
  }

  @Test
  func olderReceiverListMakesTheValuationProvisional() throws {
    let snapshot = project(handOver(), now: time(90))
    let transit = try #require(snapshot.assetTransit)
    #expect(transit.groupCount == 1)
    #expect(transit.itemCount == 2)
    #expect(transit.knownValue == 100 + 1_000 * 5)
    #expect(!transit.hasUnvaluedItems)
    #expect(transit.sources.map(\.characterName) == ["Giver"])
    #expect(transit.pendingCharacterIDs == [2])
    #expect(transit.pendingCharacterNames == ["Receiver"])
    #expect(transit.resolvableAt == time(80))
    // The last known value is shown, never counted.
    #expect(snapshot.assetTotal == 5_000)
    #expect(snapshot.knownTotalValue == 5_000)
    #expect(!snapshot.isComplete)
    let decoded = try JSONDecoder().decode(
      DashboardWealthSnapshot.self, from: JSONEncoder().encode(snapshot))
    #expect(decoded == snapshot)
  }

  @Test
  func arrivedContainerIsNoTransit() {
    let snapshot = project(
      handOver(receiverItems: [container(100), stack(101, in: 100)]), now: time(90))
    #expect(snapshot.assetTransit == nil)
  }

  @Test
  func containerInAnAccessibleCorporationHangarIsNoTransit() {
    let inputs = handOver()
    let withCorporation = [
      inputs[0],
      DashboardWealthCharacterInput(
        character: inputs[1].character,
        wallet: inputs[1].wallet,
        assets: inputs[1].assets,
        corporationAssets: Sourced(
          state: .fresh,
          value: AssetSnapshot(
            characterID: 2, corporationID: 98_000_001, state: .fresh,
            items: [container(100)]),
          source: source)),
    ]
    let snapshot = project(withCorporation, now: time(90))
    #expect(snapshot.assetTransit == nil)
  }

  @Test
  func newerListsEverywhereMeanTheItemReallyLeft() {
    let snapshot = project(handOver(receiverGeneratedAt: time(61)), now: time(90))
    #expect(snapshot.assetTransit == nil)
  }

  @Test
  func listWithoutESITimeUsesItsCaptureTimeAndAssumedLifetime() throws {
    let older = project(
      [
        handOver()[0],
        input(2, "Receiver", snapshot(character: 2, items: [], generatedAt: nil,
          capturedAt: time(30))),
      ],
      now: time(90))
    let transit = try #require(older.assetTransit)
    #expect(transit.resolvableAt == time(90))

    let newer = project(
      [
        handOver()[0],
        input(2, "Receiver", snapshot(character: 2, items: [], generatedAt: nil,
          capturedAt: time(70))),
      ],
      now: time(90))
    #expect(newer.assetTransit == nil)
  }

  @Test
  func expiredOrValuelessDeparturesAreIgnored() {
    let late = project(
      handOver(), now: time(60).addingTimeInterval(AssetDepartureTracker.retention + 1))
    #expect(late.assetTransit == nil)

    let wrap = AssetItem(
      id: 100, typeID: 60, quantity: 1, locationID: structureID, locationKind: .structure,
      locationFlag: "AssetSafety", singleton: true)
    let valueless = project(handOver(departureItems: [wrap]), now: time(90))
    #expect(valueless.assetTransit == nil)
  }

  @Test
  func unpricedContentsMarkTheValueAsLowerBound() throws {
    let snapshot = project(
      handOver(departureItems: [
        container(100), stack(101, in: 100), stack(102, typeID: 999, in: 100),
      ]),
      now: time(90))
    let transit = try #require(snapshot.assetTransit)
    #expect(transit.knownValue == 5_100)
    #expect(transit.hasUnvaluedItems)
  }

  @Test
  func revaluationWaitsForTheListsAndNeverLiesInThePast() throws {
    let transit = try #require(
      project(handOver(), now: time(90)).assetTransit)
    #expect(
      transit.revaluationDate(now: time(70))
        == time(80).addingTimeInterval(DashboardWealthTransit.revaluationDelay))
    #expect(
      transit.revaluationDate(now: time(95))
        == time(95).addingTimeInterval(DashboardWealthTransit.revaluationDelay))
  }
}
