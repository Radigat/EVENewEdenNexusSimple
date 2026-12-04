import EVENexusCore
import Foundation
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
  }

  // MARK: Helpers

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
