import EVENexusCore
import SwiftUI
import XCTest

@testable import EVENexusSimpleApp

@MainActor
final class HUDNavigationGroupTests: XCTestCase {
  func testClassicListsFourteenWorkspacesInTheEstablishedOrder() {
    XCTAssertEqual(
      NavigationSection.establishedCases,
      [
        .dashboard, .planner, .hubOpportunities, .trade, .marketStock, .doctrineStock,
        .stockSaleComparison, .publicContracts, .purchaseAnalyses, .inventory,
        .blueprints, .production, .netWorth, .data,
      ]
    )
    XCTAssertFalse(NavigationSection.allCases.map(\.rawValue).contains("reactions"))
  }

  func testHUDListsTheSameWorkspacesUnderFiveGroups() {
    XCTAssertEqual(
      NavigationGroup.allCases,
      [.overview, .industry, .market, .assets, .system]
    )
    XCTAssertEqual(NavigationGroup.overview.sections, [.dashboard, .netWorth])
    XCTAssertEqual(
      NavigationGroup.industry.sections,
      [.planner, .blueprints, .production]
    )
    XCTAssertEqual(
      NavigationGroup.market.sections,
      [
        .hubOpportunities, .trade, .marketStock, .doctrineStock,
        .stockSaleComparison, .publicContracts, .purchaseAnalyses,
      ]
    )
    XCTAssertEqual(NavigationGroup.assets.sections, [.inventory])
    XCTAssertEqual(NavigationGroup.system.sections, [.data])
  }

  func testEverySectionAppearsInExactlyOneGroup() {
    let grouped = NavigationGroup.allCases.flatMap(\.sections)
    XCTAssertEqual(grouped.count, NavigationSection.allCases.count)
    XCTAssertEqual(Set(grouped), Set(NavigationSection.allCases))
    for section in NavigationSection.allCases {
      XCTAssertTrue(section.group.sections.contains(section), "\(section)")
    }
  }

  func testWindowRemembersEachWorkspaceSelectionAndNewWindowsStartIndependently() {
    var first = WorkspaceNavigationState(initialProductionMode: .plannerArchive)
    XCTAssertEqual(first.section, .dashboard)
    XCTAssertEqual(first.productionMode, .plannerArchive)

    first.open(.hub(.coalition))
    first.open(.purchase(.minerals))
    first.inventoryMode = .productionWarehouse
    first.tradePage = .orders
    first.open(.section(.dashboard))
    first.open(.section(.hubOpportunities))
    XCTAssertEqual(first.hubRole, .coalition)
    first.open(.section(.purchaseAnalyses))
    XCTAssertEqual(first.purchasePage, .minerals)
    first.purchasePage = .reactions
    first.open(.section(.dashboard))
    first.open(.section(.purchaseAnalyses))
    XCTAssertEqual(first.purchasePage, .reactions)
    first.open(.section(.inventory))
    XCTAssertEqual(first.inventoryMode, .productionWarehouse)
    first.open(.section(.trade))
    XCTAssertEqual(first.tradePage, .orders)
    first.open(.section(.production))
    XCTAssertEqual(first.productionMode, .plannerArchive)

    let second = WorkspaceNavigationState()
    XCTAssertEqual(second.section, .dashboard)
    XCTAssertEqual(second.hubRole, .main)
    XCTAssertEqual(second.tradePage, .routes)
    XCTAssertEqual(second.inventoryMode, .allItems)
    XCTAssertEqual(second.purchasePage, .moonMaterials)
    XCTAssertEqual(second.productionMode, .esiJobs)
  }

  func testExplicitDestinationsOverrideRememberedChoicesInsideTheSameWorkspace() {
    var navigation = WorkspaceNavigationState()
    for role in [OpportunityHubRole.home, .coalition, .main] {
      navigation.open(.hub(role))
      XCTAssertEqual(navigation.section, .hubOpportunities)
      XCTAssertEqual(navigation.hubRole, role)
    }
    for kind in [MaterialPurchaseAnalysisKind.minerals, .moonMaterials] {
      navigation.open(.purchase(kind))
      XCTAssertEqual(navigation.section, .purchaseAnalyses)
      XCTAssertEqual(navigation.purchasePage, PurchaseAnalysisPage(kind))
    }
    navigation.open(.reactions(negativeOnly: true))
    XCTAssertEqual(navigation.section, .purchaseAnalyses)
    XCTAssertEqual(navigation.purchasePage, .reactions)
    XCTAssertTrue(navigation.opensNegativeReactions)
    navigation.open(.reactions(negativeOnly: false))
    XCTAssertFalse(navigation.opensNegativeReactions)
    navigation.open(.purchase(.moonMaterials))
    XCTAssertEqual(navigation.purchasePage, .moonMaterials)
  }

  func testPurchaseAnalysesListReactionsAsTheirThirdSubpage() {
    XCTAssertEqual(PurchaseAnalysisPage.allCases, [.moonMaterials, .minerals, .reactions])
    XCTAssertEqual(PurchaseAnalysisPage(.moonMaterials), .moonMaterials)
    XCTAssertEqual(PurchaseAnalysisPage(.minerals), .minerals)
    XCTAssertEqual(
      PurchaseAnalysisPage.allCases.map(\.rawValue), ["moonMaterials", "minerals", "reactions"]
    )
    let titles: [(key: String, en: String, de: String)] = [
      ("Moon materials", "Moon materials", "Mondmaterialien"),
      ("Minerals", "Minerals", "Mineralien"),
      ("Reactions", "Reactions", "Reaktionen"),
    ]
    for title in titles {
      XCTAssertEqual(AppLanguage.english.localized(title.key), title.en)
      XCTAssertEqual(AppLanguage.german.localized(title.key), title.de)
    }
  }

  func testCancelledSettingsNavigationKeepsTheDestinationAndSubpageTogether() {
    let guardState = ProfileNavigationGuard()
    var navigation = WorkspaceNavigationState()
    navigation.open(.settings(.industrySettings))
    guardState.updateDirtyState(true)
    guardState.attemptNavigation { navigation.open(.purchase(.minerals)) }
    guardState.cancelNavigation()
    XCTAssertEqual(navigation.section, .data)
    XCTAssertEqual(navigation.dataSettingsSection, .industrySettings)
    guardState.attemptNavigation { navigation.open(.hub(.coalition)) }
    guardState.completeSave(success: false)
    XCTAssertEqual(navigation.section, .data)
    XCTAssertEqual(navigation.hubRole, .main)
    guardState.attemptNavigation { navigation.open(.hub(.home)) }
    guardState.completeDiscard()
    XCTAssertEqual(navigation.section, .hubOpportunities)
    XCTAssertEqual(navigation.hubRole, .home)
  }

  func testGroupTitlesAreLocalizedInBothLanguages() {
    let expected: [NavigationGroup: (en: String, de: String)] = [
      .overview: ("Overview", "Übersicht"),
      .industry: ("Industry", "Industrie"),
      .market: ("Market", "Markt"),
      .assets: ("Assets", "Assets"),
      .system: ("System", "System"),
    ]
    for group in NavigationGroup.allCases {
      let titles = try? XCTUnwrap(expected[group])
      XCTAssertEqual(AppLanguage.english.localized(group.titleKey), titles?.en)
      XCTAssertEqual(AppLanguage.german.localized(group.titleKey), titles?.de)
    }
  }

  func testNavigationGroupEnvironmentIsEmptyOutsideTheMainNavigation() {
    var environment = EnvironmentValues()
    XCTAssertNil(environment.navigationGroup)
    environment.navigationGroup = .market
    XCTAssertEqual(environment.navigationGroup, .market)
  }
}
