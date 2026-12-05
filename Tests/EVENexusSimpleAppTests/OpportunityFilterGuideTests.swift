import AppKit
import SwiftUI
import CoreGraphics
import EVENexusCore
import Foundation
import Testing

@testable import EVENexusSimpleApp

struct OpportunityFilterGuideTests {
  private let columns: [CGFloat] = [300, 240, 280, 240]
  private let spacing: CGFloat = 8

  @Test
  func wideWindowKeepsAllFourColumnsInOneRow() {
    let rows = OpportunityFilterRows.rows(
      minimumWidths: columns,
      availableWidth: 1_270,
      spacing: spacing
    )
    #expect(rows == [0..<4])
  }

  @Test
  func mediumWindowSplitsIntoTwoBalancedRows() {
    // Three columns would fit in the first row, but 2 + 2 keeps the rows even.
    let rows = OpportunityFilterRows.rows(
      minimumWidths: columns,
      availableWidth: 900,
      spacing: spacing
    )
    #expect(rows == [0..<2, 2..<4])
  }

  @Test
  func narrowWindowStacksTheColumns() {
    let rows = OpportunityFilterRows.rows(
      minimumWidths: columns,
      availableWidth: 400,
      spacing: spacing
    )
    #expect(rows == [0..<1, 1..<2, 2..<3, 3..<4])
  }

  @Test
  func columnWiderThanTheSpaceStillGetsItsOwnRow() {
    let rows = OpportunityFilterRows.rows(
      minimumWidths: [500, 200],
      availableWidth: 300,
      spacing: spacing
    )
    #expect(rows == [0..<1, 1..<2])
    #expect(
      OpportunityFilterRows.widths(
        minimumWidths: [500],
        availableWidth: 300,
        spacing: spacing
      ) == [300]
    )
  }

  @Test
  func rowsFillTheWholeWidthWithoutGap() {
    for available in [1_270.0, 1_100, 900] as [CGFloat] {
      let rows = OpportunityFilterRows.rows(
        minimumWidths: columns,
        availableWidth: available,
        spacing: spacing
      )
      #expect(rows.flatMap { Array($0) } == Array(columns.indices))
      for row in rows {
        let minimums = Array(columns[row])
        let widths = OpportunityFilterRows.widths(
          minimumWidths: minimums,
          availableWidth: available,
          spacing: spacing
        )
        let used = widths.reduce(0, +) + spacing * CGFloat(widths.count - 1)
        #expect(abs(used - available) < 0.001)
        for (width, minimum) in zip(widths, minimums) {
          #expect(width >= minimum)
        }
      }
    }
  }

  @Test
  func emptyAndInvalidWidthsStayFinite() {
    #expect(
      OpportunityFilterRows.rows(minimumWidths: [], availableWidth: 800, spacing: spacing)
        .isEmpty
    )
    for available in [-1, .infinity, .nan] as [CGFloat] {
      let rows = OpportunityFilterRows.rows(
        minimumWidths: columns,
        availableWidth: available,
        spacing: spacing
      )
      #expect(rows.flatMap { Array($0) } == Array(columns.indices))
    }
  }

  @Test
  func everyCardIsExplainedOnceInCardOrder() {
    let ids = OpportunityFilterGuide.sections.map(\.id)
    #expect(Set(ids).count == ids.count)
    #expect(
      ids == [
        "products", "production-class", "catalog", "result", "minimum-values",
        "costs", "favorites",
      ]
    )
  }

  @Test
  func everyTextIsTranslatedInBothLanguages() throws {
    for language in AppLanguage.allCases {
      let path = try #require(
        AppLocalization.resourceBundle.path(forResource: language.rawValue, ofType: "lproj")
      )
      let bundle = try #require(Bundle(path: path))
      for key in OpportunityFilterGuide.allLocalizationKeys {
        let missing = "\u{0}missing"
        #expect(
          bundle.localizedString(forKey: key, value: missing, table: nil) != missing,
          "\(language.rawValue): \(key)"
        )
      }
    }
  }

  @Test
  func generalScanNotesMoveToTheDataBasisWhileWarningsStayVisible() {
    func warning(_ code: String, _ severity: DomainWarningSeverity) -> DomainWarning {
      DomainWarning(code: code, message: code, severity: severity)
    }
    #expect(
      OpportunityScanNotes.isGeneralNote(
        warning("manufacturing-opportunity.observed-demand-lower-bound", .information)
      )
    )
    #expect(
      OpportunityScanNotes.isGeneralNote(
        warning(ManufacturingOpportunityAnalyzer.blueprintCostScopeWarningCode, .warning)
      )
    )
    #expect(
      !OpportunityScanNotes.isGeneralNote(
        warning("manufacturing-opportunity.logistics-snapshot-missing", .blocking)
      )
    )
    #expect(
      !OpportunityScanNotes.isGeneralNote(
        warning("manufacturing-opportunity.production-warehouse-unavailable", .warning)
      )
    )
  }

  @Test
  func dataBasisTextsAreTranslatedInBothLanguages() throws {
    for language in AppLanguage.allCases {
      let path = try #require(
        AppLocalization.resourceBundle.path(forResource: language.rawValue, ofType: "lproj")
      )
      let bundle = try #require(Bundle(path: path))
      for key in ["Data basis", "Data basis and explanations", "Scan notes", "Explanations"] {
        let missing = "\u{0}missing"
        #expect(
          bundle.localizedString(forKey: key, value: missing, table: nil) != missing,
          "\(language.rawValue): \(key)"
        )
      }
    }
  }
}

@MainActor
struct OpportunityManualScanTests {
  @Test
  func sharedScanCanBeStoppedAfterAnotherHubRequestsAnUpdate() async throws {
    let scan = OpportunityManualScan()
    let (started, signal) = AsyncStream<Void>.makeStream()
    let (work, finishWork) = AsyncStream<Void>.makeStream()
    var launches = 0
    var cancelled = false
    scan.start {
      launches += 1
      signal.finish()
      for await _ in work {}
      cancelled = Task.isCancelled
    }
    let first = try #require(scan.task)
    for await _ in started {}
    scan.start { launches += 1 }
    #expect(scan.task == first)
    #expect(!first.isCancelled)
    scan.cancel()
    finishWork.finish()
    await first.value
    #expect(cancelled)
    #expect(launches == 1)
    #expect(scan.task == nil)

    scan.start { launches += 1 }
    let next = try #require(scan.task)
    await next.value
    #expect(launches == 2)
  }

  @Test
  func changingSalesHubReplacesResultsAndKeepsTheManualScan() async throws {
    let log = HubScanVisitLog()
    let window = NSWindow(
      contentRect: NSRect(x: -2_000, y: -2_000, width: 140, height: 80),
      styleMask: [.borderless], backing: .buffered, defer: false
    )
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: HubSwitchFixture(log: log))
    window.orderBack(nil)
    defer { window.close() }

    func visit(_ role: OpportunityHubRole) async throws -> HubScanVisitLog.Visit {
      log.role = role
      let deadline = ContinuousClock.now.advanced(by: .seconds(3))
      while log.visits[role] == nil, ContinuousClock.now < deadline {
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(10))
      }
      return try #require(log.visits[role])
    }

    let main = try await visit(.main)
    let (work, finishWork) = AsyncStream<Void>.makeStream()
    defer { finishWork.finish() }
    main.scan.start { for await _ in work {} }
    let task = try #require(main.scan.task)
    let home = try await visit(.home)
    let coalition = try await visit(.coalition)
    #expect(Set([main.resultsID, home.resultsID, coalition.resultsID]).count == 3)
    #expect(home.scan === main.scan)
    #expect(coalition.scan === main.scan)
    #expect(coalition.scan.task == task)
    #expect(!task.isCancelled)

    coalition.scan.cancel()
    finishWork.finish()
    await task.value
    #expect(task.isCancelled)
    #expect(main.scan.task == nil)
  }
}

@MainActor
@Observable
private final class HubScanVisitLog {
  typealias Visit = (scan: OpportunityManualScan, resultsID: UUID)

  var role = OpportunityHubRole.main
  @ObservationIgnored var visits: [OpportunityHubRole: Visit] = [:]
}

private struct HubSwitchFixture: View {
  let log: HubScanVisitLog

  var body: some View {
    ManufacturingOpportunitiesView(hubRole: log.role) { role in
      HubResultsProbe(role: role, log: log)
    }
  }
}

private struct HubResultsProbe: View {
  let role: OpportunityHubRole
  let log: HubScanVisitLog
  @Environment(OpportunityManualScan.self) private var scan
  @State private var resultsID = UUID()

  var body: some View {
    Text(role.rawValue)
      .onAppear { log.visits[role] = (scan, resultsID) }
  }
}
