import AppKit
import EVENexusCore
import Foundation
import SwiftData
import SwiftUI
import Testing

@testable import EVENexusSimpleApp

/// View of the production overview from ESI jobs
/// (PRODUKTIONSUEBERSICHT_ESI_PLAN P5).
@MainActor
@Suite("Production overview view")
struct ProductionJobOverviewViewTests {
  private let ids: [Int64] = [7_001, 7_002, 7_003, 7_004, 7_005]

  @Test
  func theSharedSelectionWorksWithJobIDs() {
    let single = CheckboxRangeSelection.toggled(
      ids[1], isOn: true, extendingRange: false, anchor: ids[4], orderedIDs: ids, selection: [])
    #expect(single == [ids[1]])
    let range = CheckboxRangeSelection.toggled(
      ids[3], isOn: true, extendingRange: true, anchor: ids[1], orderedIDs: ids,
      selection: single)
    #expect(range == Set(ids[1...3]))
    let cleared = CheckboxRangeSelection.toggled(
      ids[2], isOn: false, extendingRange: true, anchor: ids[3], orderedIDs: ids,
      selection: range)
    #expect(cleared == [ids[1]])
    // A hidden anchor gives no range.
    let hidden = CheckboxRangeSelection.toggled(
      ids[0], isOn: true, extendingRange: true, anchor: 9_999, orderedIDs: ids,
      selection: [])
    #expect(hidden == [ids[0]])
  }

  @Test
  func aBulkUsageNeverChangesHiddenRows() {
    // Rows 7_002 and 7_004 are selected, but a filter hides 7_004.
    let visible = [ids[0], ids[1], ids[2]]
    #expect(
      ProductionJobOverviewBulk.targetIDs(selection: [ids[1], ids[3]], visibleRowIDs: visible)
        == [ids[1]])
    #expect(ProductionJobOverviewBulk.targetIDs(selection: [ids[3]], visibleRowIDs: visible).isEmpty)
    // Table order, not selection order.
    #expect(
      ProductionJobOverviewBulk.targetIDs(selection: [ids[2], ids[0]], visibleRowIDs: visible)
        == [ids[0], ids[2]])
  }

  @Test
  func theSwitchStartsWithTheESIJobsAndTheTableWithTheNewestDate() {
    #expect(ProductionBookMode.defaultMode == .esiJobs)
    #expect(ProductionBookMode.resolve("") == .esiJobs)
    #expect(ProductionBookMode.resolve("plannerArchive") == .plannerArchive)
    #expect(ProductionBookMode.storageKey == "production-book.mode")
    // Owner decision 04.12.2026.
    #expect(ProductionJobOverviewView.defaultSort.column == .date)
    #expect(ProductionJobOverviewView.defaultSort.direction == .descending)
  }

  @Test
  func onlyThePlannerArchiveOffersTheWorkingSaleReceiptsToolbarAction() async throws {
    let schema = Schema(versionedSchema: EVENexusSchemaV3.self)
    let container = try ModelContainer(
      for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("production-archive-action-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let runtime = RuntimeState(
      dataRoot: root, startBackgroundServices: false, esiTransport: OfflineNavigationTransport())
    let selection = ArchiveToolbarSelection()
    let controller = NSHostingController(rootView:
      ArchiveToolbarFixture(selection: selection)
        .modelContainer(container)
        .environment(runtime)
        .environmentObject(ConsolidationController())
    )
    let window = NSWindow(contentViewController: controller)
    window.isReleasedWhenClosed = false
    window.setContentSize(NSSize(width: 920, height: 640))
    window.setFrameOrigin(NSPoint(x: -2_000, y: -2_000))
    window.orderBack(nil)
    defer { window.close() }

    // AppKit sends the same SwiftUI button action through its toolbar overflow menu.
    func receiptAction() -> NSMenuItem? {
      window.toolbar?.items.compactMap(\.menuFormRepresentation)
        .first { $0.title == "Verkaufsbelege" }
    }
    func waitUntil(_ condition: () -> Bool) async throws {
      let deadline = ContinuousClock.now.advanced(by: .seconds(15))
      while !condition(), ContinuousClock.now < deadline {
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(10))
      }
      try #require(condition())
    }
    func openReceipts() async throws {
      selection.mode = .plannerArchive
      try await waitUntil { receiptAction() != nil }
      let item = try #require(receiptAction())
      let action = try #require(item.action)
      let before = selection.receiptRequests
      #expect(item.isEnabled)
      #expect(NSApp.sendAction(action, to: item.target, from: item))
      #expect(selection.receiptRequests == before + 1)
    }

    try await openReceipts()
    selection.mode = .statistics
    try await waitUntil { receiptAction() == nil && runtime.productionStatisticsState == .ready }

    try await openReceipts()
    selection.mode = .esiJobs
    // refreshOverviewWithMatching publishes the rows before and after the
    // valuation. Its second publication follows the final SwiftData fetch.
    try await waitUntil { receiptAction() == nil && runtime.productionJobOverviewRevision >= 2 }
    selection.mode = nil
    try await waitUntil { selection.hasRemovedPage }
    withExtendedLifetime(container) {}
  }

  @Test
  func theStartDateIsTheChosenDayAtMidnightUTC() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    let shown = ProductionJobOverviewDates.localDate(forUTCDay: ProductionJobOverview.defaultStartDate)
    let local = Calendar.current.dateComponents([.year, .month, .day], from: shown)
    #expect(local.year == 2026 && local.month == 11 && local.day == 20)
    #expect(ProductionJobOverviewDates.utcDay(fromLocal: shown) == ProductionJobOverview.defaultStartDate)
  }

  @Test
  func onlySaleRowsHaveEditableValuesAndOnlyAllianceRowsAFee() {
    #expect(ProductionJobEditField.Kind.allCases.count == 3)
    #expect(Self.kinds(.sale(.hub(.home))) == [.plannedPrice, .logistics])
    #expect(Self.kinds(.sale(.alliance)) == [.plannedPrice, .logistics, .allianceFee])
    #expect(Self.kinds(.consumption).isEmpty)
    #expect(Self.kinds(.furtherProduction).isEmpty)
    #expect(Self.kinds(.unassigned).isEmpty)
  }

  @Test
  func theKindMenuNamesAllNoneOrTheChosenKindsInRankOrder() {
    #expect(
      ProductionJobOverviewText.kinds(Set(ProductionJobKind.allCases))
        == AppLocalization.text("All categories"))
    #expect(ProductionJobOverviewText.kinds([]) == AppLocalization.text("No category"))
    #expect(
      ProductionJobOverviewText.kinds([.reaction, .manufacturing])
        == AppLocalization.text("Manufacturing") + ", " + AppLocalization.text("Reaction"))
    #expect(
      ProductionJobOverviewText.kinds([.copying, .invention])
        == AppLocalization.text("Invention") + ", " + AppLocalization.text("Copying"))
    #expect(AppLanguage.german.localized("Manufacturing") == "Fertigung")
    #expect(AppLanguage.german.localized("Reaction") == "Reaktion")
    #expect(AppLanguage.german.localized("Invention") == "Erfindung")
    #expect(AppLanguage.german.localized("Copying") == "Kopieren")
  }

  @Test
  func everyTextOfTheViewIsTranslatedInBothLanguages() throws {
    let source = try String(
      contentsOf: URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/EVENexusSimpleApp/ProductionJobOverviewView.swift"),
      encoding: .utf8)
    let keys = Self.localizedKeys(in: source)
    #expect(keys.count > 100)
    #expect(keys.allSatisfy { !$0.contains("\\(") }, "interpolation in a localized literal")
    for language in AppLanguage.allCases {
      let path = try #require(
        AppLocalization.resourceBundle.path(forResource: language.rawValue, ofType: "lproj"))
      let bundle = try #require(Bundle(path: path))
      for key in keys {
        let missing = "\u{0}missing"
        #expect(
          bundle.localizedString(forKey: key, value: missing, table: nil) != missing,
          "\(language.rawValue): \(key)")
      }
    }
    #expect(AppLanguage.german.localized("ESI jobs") == "ESI-Jobs")
    #expect(AppLanguage.german.localized("Planner archive") == "Planer-Archiv")
    #expect(AppLanguage.german.localized("Further production") == "Weiterproduktion")
    #expect(AppLanguage.german.localized("Sale to alliance") == "Verkauf an Allianz")
    #expect(AppLanguage.german.localized("Restore suggestion") == "Vorschlag wiederherstellen")
    #expect(AppLanguage.german.localized("No production") == "Keine Produktion")
    #expect(AppLanguage.german.localized("Release") == "Lösen")
    #expect(AppLanguage.german.localized("Filter items") == "Items filtern")
  }

  // MARK: Open sell orders (SELL_ORDER_ZUORDNUNG_PLAN O5)

  @Test
  func theListedColumnFollowsTheSalePrice() {
    let columns = ProductionJobOverviewLayout.allColumns
    #expect(columns == ProductionJobOverviewColumn.allCases)
    #expect(
      columns.firstIndex(of: .listed) == columns.firstIndex(of: .plannedPrice).map { $0 + 1 })
    #expect(AppLanguage.german.localized("Listed") == "Gelistet")
  }

  // MARK: Column groups and completed rows (owner decision 05.12.2026)

  @Test
  func theCompactDefaultShowsCharacterSystemAndPlannedValues() {
    let groups = ProductionJobOverviewColumnGroup.defaultGroups
    #expect(groups == [.job, .planValues])
    #expect(
      ProductionJobOverviewColumnGroup.decode(ProductionJobOverviewColumnGroup.defaultStorageValue)
        == groups)
    let compact = ProductionJobOverviewLayout.columns(groups: groups)
    #expect(
      compact == [
        .start, .date, .status, .character, .product, .system, .units, .productionCost, .saleTotal,
        .costPerUnit, .minimumSalePrice, .plannedPrice, .listed, .projectedProfit, .margin,
        .soldUnits, .realProfit, .usage,
      ])
    // Every group shows every column in table order; no group hides the
    // always shown ones.
    let all = Set(ProductionJobOverviewColumnGroup.allCases)
    #expect(ProductionJobOverviewLayout.columns(groups: all) == ProductionJobOverviewColumn.allCases)
    let fixed = ProductionJobOverviewLayout.columns(groups: [])
    #expect(
      fixed == [
        .start, .date, .status, .product, .units, .productionCost, .costPerUnit, .plannedPrice, .listed,
        .projectedProfit, .soldUnits, .realProfit, .usage,
      ])
    // Each column belongs to at most one group.
    let grouped = ProductionJobOverviewColumnGroup.allCases.flatMap(\.columns)
    #expect(grouped.count == Set(grouped).count)
    #expect(
      ProductionJobOverviewColumnGroup.group(of: .logistics) == .costDetails
        && ProductionJobOverviewColumnGroup.group(of: .salesTax) == .costDetails)
  }

  // MARK: Start column and window width (owner decision 07.12.2026)

  @Test
  func theStartLeadsTheTableAndTheDateIsTitledEnd() {
    #expect(ProductionJobOverviewLayout.allColumns.prefix(2) == [.start, .date])
    #expect(ProductionJobOverviewColumnGroup.group(of: .start) == nil)
    #expect(ProductionJobOverviewLayout.alignment(.start) == .leading)
    #expect(ProductionJobOverviewView.defaultSort.column == .date)
    #expect(ProductionJobOverviewView.defaultSort.direction == .descending)
    #expect(AppLanguage.german.localized("Start") == "Start")
    #expect(AppLanguage.german.localized("End") == "Ende")
  }

  @Test
  func theColumnsFillAWiderTableAndKeepTheirMinimumInANarrowerOne() {
    let columns = ProductionJobOverviewLayout.columns(
      groups: ProductionJobOverviewColumnGroup.defaultGroups)
    let minimum = ProductionJobOverviewLayout.minimumTableWidth(columns)
    func total(_ widths: [ProductionJobOverviewColumn: CGFloat]) -> CGFloat {
      columns.reduce(ProductionJobOverviewLayout.selection) {
        $0 + (widths[$1] ?? 0) + DesignTokens.spacingSM
      }
    }
    func isMinimum(_ widths: [ProductionJobOverviewColumn: CGFloat]) -> Bool {
      columns.allSatisfy { widths[$0] == ProductionJobOverviewLayout.width($0) }
    }
    // Not measured yet, or narrower than the minimum: minimum widths, the
    // table scrolls.
    #expect(isMinimum(ProductionJobOverviewLayout.widths(columns, available: 0)))
    #expect(isMinimum(ProductionJobOverviewLayout.widths(columns, available: minimum - 300)))
    #expect(isMinimum(ProductionJobOverviewLayout.widths(columns, available: .infinity)))
    // A little more room goes to the product only.
    let little = ProductionJobOverviewLayout.widths(columns, available: minimum + 80)
    #expect(little[.product] == ProductionJobOverviewLayout.width(.product) + 80)
    #expect(columns.filter { $0 != .product }.allSatisfy {
      little[$0] == ProductionJobOverviewLayout.width($0)
    })
    // Much more room: the product reaches its preferred width, every column
    // grows, and the columns fill the table exactly.
    let wide = ProductionJobOverviewLayout.widths(columns, available: minimum + 900.5)
    #expect((wide[.product] ?? 0) >= ProductionJobOverviewLayout.productPreferredWidth)
    #expect(columns.allSatisfy { (wide[$0] ?? 0) > ProductionJobOverviewLayout.width($0) })
    #expect(columns.allSatisfy { (wide[$0] ?? 0) == (wide[$0] ?? 0).rounded() })
    #expect(total(wide) == minimum + 900)
  }

  // MARK: Necessary columns and the usage menu (owner decision 07.12.2026)

  @Test
  func theNecessaryColumnsPutTheUsageBehindTheProductAndFitWithoutScrolling() {
    let necessary = ProductionJobOverviewLayout.necessaryColumns
    #expect(
      necessary == [
        .date, .status, .product, .usage, .units, .plannedPrice, .listed, .soldUnits,
        .projectedProfit,
      ])
    #expect(ProductionJobOverviewLayout.necessaryColumnsStorageKey == "production-jobs.necessary-columns")
    // The full set needs a table of 1.040 pt.
    let minimum = ProductionJobOverviewLayout.minimumTableWidth(necessary)
    #expect(minimum == 1_040)
    // Unknown width or room enough: every necessary column.
    for available in [nil, 0, .infinity, minimum, minimum + 500] as [CGFloat?] {
      #expect(ProductionJobOverviewLayout.necessaryColumns(available: available) == necessary)
    }
    // One point less: projected profit gives way first.
    #expect(
      ProductionJobOverviewLayout.necessaryColumns(available: minimum - 1)
        == necessary.filter { $0 != .projectedProfit })
    // Every narrower width drops in the fixed order, keeps the table order
    // and fits, until only product, usage and units remain.
    let kept: [ProductionJobOverviewColumn] = [.product, .usage, .units]
    var previous = necessary
    for available in stride(from: minimum, through: 300, by: -10) {
      let shown = ProductionJobOverviewLayout.necessaryColumns(available: available)
      #expect(shown == necessary.filter(shown.contains))
      #expect(Set(previous).isSuperset(of: shown))
      let dropped = necessary.filter { !shown.contains($0) }
      #expect(
        Set(dropped)
          == Set(ProductionJobOverviewLayout.necessaryColumnsDropOrder.prefix(dropped.count)))
      #expect(
        ProductionJobOverviewLayout.minimumTableWidth(shown) <= available || shown == kept)
      previous = shown
    }
    #expect(ProductionJobOverviewLayout.necessaryColumns(available: 100) == kept)
    // The drop order names every other necessary column once.
    let order = ProductionJobOverviewLayout.necessaryColumnsDropOrder
    #expect(order.count == Set(order).count)
    #expect(Set(order) == Set(necessary).subtracting(kept))
    #expect(AppLanguage.german.localized("Only necessary columns") == "Nur notwendige Spalten")
    #expect(ProductionJobOverviewLayout.titleText(.usage) == AppLocalization.text("Usage"))
  }

  @Test
  func theUsageMenuOffersEveryUsageOnceInTheOrderOfTheBulkActions() {
    let sections = ProductionJobUsageMenu.sections
    let usages = sections.flatMap { $0 }
    #expect(usages.count == ProductionJobUsage.allCases.count)
    #expect(Set(usages) == Set(ProductionJobUsage.allCases))
    #expect(sections.first == [.furtherProduction, .consumption])
    #expect(sections.last == [.unassigned])
    #expect(
      sections[1] == OpportunityHubRole.allCases.map { .sale(.hub($0)) } + [.sale(.alliance)])
    #expect(
      AppLanguage.german.localized("Click to choose the usage of this row.")
        == "Klicken, um die Verwendung dieser Zeile zu wählen.")
  }

  @Test
  func wrappingRowsBreakBeforeTheItemThatDoesNotFit() {
    func lines(_ widths: [CGFloat], max: CGFloat) -> [Range<Int>] {
      WrappingRowLayout.lines(
        sizes: widths.map { CGSize(width: $0, height: 20) }, maxWidth: max, spacing: 10
      ).map(\.range)
    }
    #expect(lines([], max: 100).isEmpty)
    #expect(lines([40, 40, 40], max: .infinity) == [0..<3])
    // 40 + 10 + 40 = 90 fits 100, the third item does not.
    #expect(lines([40, 40, 40], max: 100) == [0..<2, 2..<3])
    #expect(lines([40, 40, 40], max: 90) == [0..<2, 2..<3])
    // An item wider than the row gets a row of its own; at width 0 every
    // item does, which keeps the minimum width at the widest item.
    #expect(lines([40, 300, 40], max: 100) == [0..<1, 1..<2, 2..<3])
    #expect(lines([40, 40], max: 0) == [0..<1, 1..<2])
    let measured = WrappingRowLayout.lines(
      sizes: [CGSize(width: 40, height: 20), CGSize(width: 40, height: 32)], maxWidth: 100,
      spacing: 10)
    #expect(measured == [WrappingRowLayout.Line(range: 0..<2, width: 90, height: 32)])
  }

  @Test
  func columnGroupsAreStoredInTableOrderAndUnknownValuesAreIgnored() {
    #expect(ProductionJobOverviewColumnGroup.encode([.planValues, .job]) == "job,planValues")
    #expect(ProductionJobOverviewColumnGroup.encode([]) == "")
    #expect(ProductionJobOverviewColumnGroup.decode("") == [])
    #expect(
      ProductionJobOverviewColumnGroup.decode("costDetails,unknown,blueprint")
        == [.costDetails, .blueprint])
    #expect(ProductionJobOverviewColumnGroup.storageKey == "production-jobs.column-groups")
  }

  @Test
  func theSaleTooltipsSplitSoldAndOpenUnits() throws {
    // 1 of 4 sold (2.1 M, 84 k tax, 42 k broker), 3 open at 2 M.
    let row = try #require(Self.row())
    let gross = try #require(ProductionJobOverviewText.saleSplitHelp(row, .gross))
    #expect(
      gross
        == [
          AppLocalization.format(
            "Sold: %@ units, %@ according to the wallet", ProductionJobOverviewText.count(1),
            ProductionJobOverviewText.exactMoney(2_100_000)),
          AppLocalization.format(
            "Open: %@ units at the planned values, %@", ProductionJobOverviewText.count(3),
            ProductionJobOverviewText.exactMoney(6_000_000)),
        ].joined(separator: "\n"))
    let tax = try #require(ProductionJobOverviewText.saleSplitHelp(row, .tax))
    #expect(tax.contains(ProductionJobOverviewText.exactMoney(84_000)))
    let broker = try #require(ProductionJobOverviewText.saleSplitHelp(row, .broker))
    #expect(broker.contains(ProductionJobOverviewText.exactMoney(42_000)))
    // Rows without a sale and rows not for sale have no split tooltip.
    #expect(ProductionJobOverviewText.saleSplitHelp(try #require(Self.row(usage: .consumption)), .gross) == nil)
    #expect(ProductionJobOverviewText.allianceFeeHelp(row) == nil)
    #expect(
      AppLanguage.german.localized("Sold: %@ units, %@ according to the wallet")
        == "Verkauft: %@ Einheiten, %@ laut Wallet")
  }

  @Test
  func editableFieldsNameTheirColumn() {
    #expect(ProductionJobEditField.Kind.plannedPrice.column == .plannedPrice)
    #expect(ProductionJobEditField.Kind.logistics.column == .logistics)
    // The alliance fee sits in the tax column (owner decision 04.12.2026).
    #expect(ProductionJobEditField.Kind.allianceFee.column == .salesTax)
    #expect(AppLanguage.german.localized("Columns") == "Spalten")
    #expect(AppLanguage.german.localized("Completed") == "Abgeschlossen")
  }

  @Test
  func theListedTooltipNamesTheAveragePriceAndEveryOrder() throws {
    let row = try #require(
      Self.row(listings: [
        Self.listing(1, character: "Alpha", price: 2_400_000, quantity: 2),
        Self.listing(2, character: "Bravo", price: 2_700_000, quantity: 1),
      ]))
    #expect(row.listedUnits == .known(3))
    let help = ProductionJobOverviewText.listedHelp(row)
    let lines = help.split(separator: "\n").map(String.init)
    #expect(lines.count == 4)
    #expect(
      lines.first
        == AppLocalization.format(
          "Average order price: %@", ProductionJobOverviewText.exactMoney(2_500_000)))
    #expect(lines[1].hasPrefix("Alpha · Home Station"))
    #expect(lines[2].hasPrefix("Bravo · Home Station"))
    #expect(lines[3].hasPrefix(AppLocalization.format("Orders retrieved: %@", "")))

    let none = try #require(Self.row(listings: []))
    #expect(
      ProductionJobOverviewText.listedHelp(none)
        == AppLocalization.text("No open units of this row are in an open sell order."))
    let unknown = try #require(Self.row(listings: nil))
    #expect(unknown.listedUnits == .unknown)
    #expect(ProductionJobOverviewText.listedHelp(unknown).isEmpty == false)
    let consumption = try #require(Self.row(usage: .consumption))
    #expect(ProductionJobOverviewText.listedHelp(consumption).isEmpty)
  }

  @Test
  func theProjectedProfitTooltipBreaksTheProceedsDown() throws {
    // 4 units: 1 sold (net 1.974 M), 2 listed at 2.5 M, 1 at the plan price
    // of 2 M; Home 4 % tax and 2 % broker; production cost 5 M.
    let row = try #require(
      Self.row(listings: [Self.listing(1, character: "Alpha", price: 2_500_000, quantity: 2)]))
    let help = try #require(ProductionJobOverviewText.projectedProfitHelp(row))
    #expect(
      help.split(separator: "\n").map(String.init) == [
        AppLocalization.format(
          "Realized net: %@", ProductionJobOverviewText.exactMoney(1_974_000)),
        AppLocalization.format(
          "Listed: %@ units at their order prices, net %@", ProductionJobOverviewText.count(2),
          ProductionJobOverviewText.exactMoney(4_700_000)),
        AppLocalization.format(
          "Rest: %@ units at the planned price, net %@", ProductionJobOverviewText.count(1),
          ProductionJobOverviewText.exactMoney(1_880_000)),
        AppLocalization.format(
          "Production cost: %@", ProductionJobOverviewText.exactMoney(5_000_000)),
      ])
    // Without a known profit there is no breakdown.
    let consumption = try #require(Self.row(usage: .consumption))
    #expect(ProductionJobOverviewText.projectedProfitHelp(consumption) == nil)
  }

  @Test
  func aUsageFromAnOrderHasItsOwnLabelAndHelp() {
    let home = ProductionJobUsage.sale(.hub(.home))
    let fromOrder = ProductionJobUsageChoice(
      manual: home, origin: .sellOrder, suggestsFurtherProduction: false)
    #expect(
      ProductionJobOverviewText.usageLabel(fromOrder)
        == AppLocalization.format("%@ (from order)", ProductionJobOverviewText.usage(home)))
    let manual = ProductionJobUsageChoice(manual: home, suggestsFurtherProduction: false)
    #expect(ProductionJobOverviewText.usageLabel(manual) == ProductionJobOverviewText.usage(home))
    let suggestion = ProductionJobUsageChoice(manual: nil, suggestsFurtherProduction: true)
    #expect(
      ProductionJobOverviewText.usageLabel(suggestion)
        == AppLocalization.format(
          "%@ (suggestion)", ProductionJobOverviewText.usage(.furtherProduction)))
    #expect(
      ProductionJobOverviewRowView.usageHelp(.sellOrder)
        != ProductionJobOverviewRowView.usageHelp(.suggestion))
    #expect(AppLanguage.german.localized("%@ (from order)") == "%@ (aus Order)")
  }

  @Test
  func missingOrderDataIsNamedPerCharacter() {
    func states(_ values: [(String, DataFreshness)]) -> [CharacterMarketOrderOverview.CharacterStatus] {
      CharacterMarketOrderOverview.build(
        inputs: values.enumerated().map { index, value in
          CharacterMarketOrderInput(
            character: CharacterIdentity(id: Int64(index + 1), name: value.0),
            orders: Sourced(
              state: value.1, value: value.1 == .forbidden ? nil : [],
              source: SourceIdentity(provider: "ESI", version: "fixture")))
        },
        typeNames: [:]
      ).characters
    }
    #expect(ProductionJobOverviewText.missingOrdersNotice([]) == nil)
    #expect(ProductionJobOverviewText.missingOrdersNotice(states([("Alpha", .fresh)])) == nil)
    #expect(ProductionJobOverviewText.missingOrdersNotice(states([("Alpha", .stale)])) == nil)
    #expect(
      ProductionJobOverviewText.missingOrdersNotice(
        states([("Alpha", .fresh), ("Bravo", .forbidden)]))
        == AppLocalization.format(
          "Market orders missing or incomplete for %@: “Listed” can be too low.", "Bravo"))
    #expect(
      ProductionJobOverviewText.missingOrdersNotice(
        states([("Alpha", .unavailable), ("Bravo", .forbidden)]))
        == AppLocalization.format(
          "No usable market orders for %@: “Listed” stays unknown and every open unit counts at the planned price.",
          "Alpha, Bravo"))
  }

  // MARK: Helpers

  /// A delivered job of 4 units for sale at the Home Hub: production cost
  /// 5 M (material 4 M, installation 0.2 M, copy 0.3 M, logistics 0.5 M),
  /// one unit sold for 2.1 M, plan price 2 M.
  private static func row(
    usage: ProductionJobUsage = .sale(.hub(.home)),
    listings: [ProductionJobListing]? = []
  ) -> ProductionJobOverviewRow? {
    let start = ProductionJobOverview.defaultStartDate.addingTimeInterval(86_400)
    let end = start.addingTimeInterval(86_400)
    let record = IndustryJobHistoryRecord(
      jobID: 1, characterID: 1, characterName: "Alpha", activityID: 1,
      blueprintTypeID: 1_001, productTypeID: 2_001, runs: 4, successfulRuns: nil,
      status: "delivered", startDate: start, endDate: end, completedDate: end,
      firstSeenAt: start, lastSeenAt: end, blueprintID: 500, cost: 200_000)
    var input = ProductionJobOverviewInput(
      records: [record],
      outputTable: ProductionStatisticsOutputTable(
        manufacturing: [1_001: [2_001: 1]], reaction: [:]),
      valuations: [
        1: IndustryJobValuation(
          jobID: 1, regionID: 10_000_002, valuedAt: end, productUnitPrice: nil,
          productPriceDay: nil, materialValue: 4_400_000, materialsWithoutPrice: 0,
          materialEfficiency: 10, materialEfficiencySource: .blueprint,
          ruleVersion: ProductionJobValuator.ruleVersion, ownMaterialValue: 4_000_000)
      ],
      blueprintCopyCosts: [
        1: IndustryJobBlueprintCopyCost(
          jobID: 1, valuedAt: end, kind: .copy, averagePricePerRun: 75_000, offerCount: 3,
          cost: 300_000)
      ],
      settings: [1: ProductionJobSettings(jobID: 1, usage: usage)],
      sales: [
        ProductionJobSale(
          jobID: 1, source: .market, characterID: 1, referenceID: 77, soldAt: end, quantity: 1,
          grossAmount: 2_100_000, salesTaxPaid: 84_000, brokerFee: 42_000, assignment: .fifo)
      ],
      feeRates: [.home: ProductionJobFeeRates(salesTaxRate: 0.04, brokerFeeRate: 0.02)],
      bestSellPrices: [
        .home: [2_001: ProductionJobMarketPrice(unitPrice: 2_000_000, source: .hubScan)]
      ],
      logisticsEstimates: [ProductionJobLogisticsKey(jobID: 1, role: .home): .cost(500_000)],
      startDate: ProductionJobOverview.defaultStartDate,
      now: end.addingTimeInterval(86_400))
    input.listings = listings.map { [1: $0] }
    return ProductionJobOverview.rows(input).first
  }

  private static func listing(
    _ orderID: Int64, character: String, price: Double, quantity: Int64
  ) -> ProductionJobListing {
    ProductionJobListing(
      order: OpenSellOrder(
        characterID: orderID, characterName: character, orderID: orderID, typeID: 2_001,
        locationID: 1_000, locationName: "Home Station", price: price, volumeRemain: quantity,
        issued: nil, capturedAt: Date(timeIntervalSince1970: 1_796_256_000)),
      quantity: quantity)
  }

  private static func kinds(_ usage: ProductionJobUsage) -> [ProductionJobEditField.Kind] {
    ProductionJobOverviewRowView.editableKinds(for: usage)
  }

  /// String literals the view hands to localizing initializers and helpers.
  private static func localizedKeys(in source: String) -> [String] {
    let calls =
      #"(?:AppLocalization\.(?:text|format)|\bText|\bLabel|\bButton|\bPicker|\bDatePicker|\bMenu|\bToggle|\bProgressView|\bAppUnavailableView|\bLocalizedStringKey|\.help|\bTextField|\bPanel|\bDisclosureGroup|\bcard)\(\s*(?:title:\s*)?"((?:[^"\\]|\\.)*)""#
    let titles = #"(?m)^\s*case \.[A-Za-z]+(?:, \.[A-Za-z]+)*: "((?:[^"\\]|\\.)*)"\s*$"#
    var keys: [String] = []
    for pattern in [calls, titles] {
      let expression = try? NSRegularExpression(pattern: pattern)
      let range = NSRange(source.startIndex..., in: source)
      for match in expression?.matches(in: source, range: range) ?? [] {
        guard let keyRange = Range(match.range(at: 1), in: source) else { continue }
        let key = String(source[keyRange])
        if !keys.contains(key) { keys.append(key) }
      }
    }
    return keys
  }
}

@MainActor
@Observable
private final class ArchiveToolbarSelection {
  var mode: ProductionBookMode? = .plannerArchive
  @ObservationIgnored var receiptRequests = 0
  @ObservationIgnored var hasRemovedPage = false
}

private struct ArchiveToolbarFixture: View {
  let selection: ArchiveToolbarSelection

  var body: some View {
    NavigationStack {
      if let mode = selection.mode {
        ProductionBookView(mode: mode, onOpenHistoricalPlan: { _ in },
          onOpenSaleReceipts: { selection.receiptRequests += 1 })
      } else {
        Color.clear.onAppear { selection.hasRemovedPage = true }
      }
    }
  }
}
