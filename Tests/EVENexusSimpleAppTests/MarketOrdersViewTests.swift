import Foundation
import Testing

@testable import EVENexusSimpleApp

@Suite("Market orders view")
@MainActor
struct MarketOrdersViewTests {
  @Test
  func theSectionFollowsTheStockSaleComparisonInTheMarketGroup() {
    #expect(NavigationSection.marketOrders.group == .market)
    let sections = NavigationGroup.market.sections
    #expect(
      sections.firstIndex(of: .marketOrders)
        == sections.firstIndex(of: .stockSaleComparison).map { $0 + 1 })
  }

  @Test
  func quantityShowsRemainingAndOriginalAndKeepsAMissingOriginalExplicit() {
    let english = Locale(identifier: "en_US")
    #expect(
      MarketOrderValueFormat.quantity(remaining: 40, total: 1_000, locale: english)
        == "40 / 1,000")
    #expect(MarketOrderValueFormat.quantity(remaining: 40, total: nil, locale: english) == "40 / —")
  }

  @Test
  func unitPricesKeepTwoDecimals() {
    let english = Locale(identifier: "en_US")
    #expect(MarketOrderValueFormat.price(4.5, locale: english).contains("4.50"))
    #expect(MarketOrderValueFormat.price(.nan, locale: english) == "—")
  }

  @Test
  func textsAreTranslated() {
    let german: [String: String] = [
      "Market orders": "Marktaufträge",
      "Station/structure": "Station/Struktur",
      "Quantity (remaining / original)": "Anzahl (verbleibend / ursprünglich)",
      "Price": "Preis",
      "Total value": "Gesamtwert",
      "Refresh orders": "Aufträge aktualisieren",
      "No open sell orders.": "Keine offenen Sell-Orders.",
      "No open buy orders.": "Keine offenen Buy-Orders.",
      "Unresolved location (ID %lld)": "Ungelöster Ort (ID %lld)",
    ]
    for (key, value) in german {
      #expect(AppLanguage.german.localized(key) == value, "\(key)")
      #expect(AppLanguage.english.localized(key) == key, "\(key)")
    }
    #expect(
      String(format: AppLanguage.german.localized("Sell orders: %lld · %@"), Int64(2), "10 ISK")
        == "Sell-Orders: 2 · 10 ISK")
    #expect(
      String(format: AppLanguage.german.localized("Buy orders: %lld · %@"), Int64(1), "5 ISK")
        == "Buy-Orders: 1 · 5 ISK")
  }

  @Test
  func tablesShareTheHeightByOrderCountWithAQuarterEach() {
    #expect(MarketOrderTableLayout.sellShare(sellCount: 0, buyCount: 0) == 0.5)
    #expect(MarketOrderTableLayout.sellShare(sellCount: 30, buyCount: 30) == 0.5)
    #expect(MarketOrderTableLayout.sellShare(sellCount: 60, buyCount: 40) == 0.6)
    // Never less than a quarter for either table, also when one is empty.
    #expect(MarketOrderTableLayout.sellShare(sellCount: 99, buyCount: 1) == 0.75)
    #expect(MarketOrderTableLayout.sellShare(sellCount: 0, buyCount: 12) == 0.25)
  }

  @Test
  func eachTableStartsSortedBySystemThenItem() {
    #expect(MarketOrdersView.defaultSortOrder.map(\.column) == [.system, .item])
  }
}
