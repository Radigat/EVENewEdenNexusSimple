import EVENexusCore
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
      "From production": "Aus Produktion",
      "From logbook": "Aus Logbuch",
      "Cost/unit": "Kosten/Einheit",
      "Pot. profit": "Pot. Gewinn",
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

  // MARK: Origin and potential profit (SELL_ORDER_ZUORDNUNG_PLAN O5)

  @Test
  func profitTextsNameTheSharesTheRestAndTheSum() throws {
    let entry = TradeLogbookEntry(
      purchasedAt: Date(timeIntervalSince1970: 1_796_000_000), typeID: 2_001, typeName: "Rhea",
      quantity: 5, buyUnitPrice: 1_000_000, buySide: .minSell, buyBrokerFeeRate: nil,
      sourceRole: .main, sourceLocationName: nil, targetRole: .home, targetLocationName: nil,
      plannedSellUnitPrice: nil, transportCostTotal: 0, salesTaxRate: 0.04,
      sellBrokerFeeRate: 0.02)
    let order = OpenSellOrder(
      characterID: 1, orderID: 1, typeID: 2_001, locationID: 1_000, price: 2_500_000,
      volumeRemain: 5, issued: nil)
    let profit = CharacterMarketOrderProfit.evaluate(
      OpenSellOrderAssignment(
        order: order,
        shares: [OpenSellOrderShare(source: .logbook(entry.id), quantity: 2, role: .home)],
        unassignedQuantity: 3, issue: .noOpenInflow),
      productionRows: [:], logbookEntries: [entry.id: entry], feeRates: [:])

    let unassigned = try #require(MarketOrderProfitText.unassigned(profit))
    #expect(
      unassigned
        == AppLocalization.format(
          "%@ units without an inflow: %@", MarketOrderProfitText.count(3),
          MarketOrderProfitText.issue(.noOpenInflow)))
    #expect(MarketOrderProfitText.productionHelp(profit, rows: [:]) == unassigned)
    #expect(MarketOrderProfitText.logbookHelp(profit).split(separator: "\n").count == 1)
    #expect(
      MarketOrderProfitText.profitHelp(profit).split(separator: "\n").map(String.init) == [
        AppLocalization.text(
          "Net of the assigned units at the hub's current sales tax and broker fee minus their cost."),
        unassigned,
      ])

    let inputs = [
      CharacterMarketOrderInput(
        character: CharacterIdentity(id: 1, name: "Alpha"),
        orders: Sourced(
          state: .fresh,
          value: [
            ESICharacterOrderDTO(
              isBuyOrder: false, locationID: 1_000, orderID: 1, price: 2_500_000,
              typeID: 2_001, volumeRemain: 5)
          ],
          source: SourceIdentity(provider: "ESI", version: "fixture")))
    ]
    let overview = CharacterMarketOrderOverview.build(inputs: inputs, typeNames: [:])
      .withProfits([order.id: profit])
    let summary = try #require(overview.profitSummary)
    // 2 × (2.5 M × 0.94 − 1 M) = 2.7 M; 3 units stay without an inflow.
    #expect(
      MarketOrderProfitText.summary(summary)
        == [
          AppLocalization.format("Potential profit ≈ %@", NetWorthValueFormat.isk(2_700_000)),
          AppLocalization.format("%lld with units without an inflow", Int64(1)),
        ].joined(separator: " · "))
    #expect(
      String(format: AppLanguage.german.localized("Potential profit ≈ %@"), "1 ISK")
        == "Pot. Gewinn ≈ 1 ISK")
  }

  @Test
  func everyTextOfTheViewIsTranslatedInBothLanguages() throws {
    let source = try String(
      contentsOf: URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/EVENexusSimpleApp/MarketOrdersView.swift"),
      encoding: .utf8)
    let calls =
      #"(?:AppLocalization\.(?:text|format)|\bText|\bLabel|\bButton|\bProgressView|\bTableColumn|\.help)\(\s*"((?:[^"\\]|\\.)*)""#
    let expression = try NSRegularExpression(pattern: calls)
    let range = NSRange(source.startIndex..., in: source)
    var keys: [String] = []
    for match in expression.matches(in: source, range: range) {
      guard let keyRange = Range(match.range(at: 1), in: source) else { continue }
      let key = String(source[keyRange])
      if !keys.contains(key) { keys.append(key) }
    }
    #expect(keys.count > 40)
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
  }
}
