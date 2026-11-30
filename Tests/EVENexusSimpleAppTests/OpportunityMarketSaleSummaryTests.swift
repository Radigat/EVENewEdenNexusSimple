import Foundation
import Testing

@testable import EVENexusCore
@testable import EVENexusSimpleApp

/// Sale section of the Hub opportunity cost popover (owner decision
/// 29.11.2026): sell order at the shown hub, both fees deducted.
struct OpportunityMarketSaleSummaryTests {
  /// Einherji I row of the owner's Home-Hub screenshot of 29.11.2026.
  private func costs(
    grossRevenue: Double? = 100_000_000,
    salesTax: Double? = 4_200_000,
    brokerFee: Double? = 5_000_000,
    netRevenue: Double? = 90_800_000,
    profit: Double? = 39_643_961
  ) -> ManufacturingOpportunityCostProjection {
    ManufacturingOpportunityCostProjection(
      materialCost: 46_657_302,
      installationCost: 4_498_737,
      blueprintAllocation: 0,
      logisticsCost: 0,
      totalCost: 51_156_039,
      grossRevenue: grossRevenue,
      salesTax: salesTax,
      brokerFee: brokerFee,
      netRevenue: netRevenue,
      profit: profit,
      returnOnInvestment: profit.map { $0 / 51_156_039 },
      iskPerHour: nil,
      iskPerCubicMeter: nil
    )
  }

  @Test
  func revenueAndProfitLinesShowTheWholeChain() {
    let sale = OpportunityMarketSaleSummary.make(costs: costs(), role: .home)
    for value in [100_000_000.0, 4_200_000, 5_000_000, 90_800_000] {
      #expect(sale.revenueLine.contains(OpportunityValueFormat.isk(value)))
    }
    #expect(sale.profitLine.contains(OpportunityValueFormat.isk(90_800_000)))
    #expect(sale.profitLine.contains(OpportunityValueFormat.isk(51_156_039)))
    #expect(sale.profitLine.contains("+" + OpportunityValueFormat.isk(39_643_961)))
  }

  @Test
  func missingFeesStayUnavailableInsteadOfZero() {
    let sale = OpportunityMarketSaleSummary.make(
      costs: costs(salesTax: nil, brokerFee: nil, netRevenue: nil, profit: nil),
      role: .main
    )
    // Sales tax, broker fee and net revenue are unavailable, never 0 ISK.
    #expect(sale.revenueLine.components(separatedBy: "—").count - 1 == 3)
    #expect(sale.revenueLine.contains(OpportunityValueFormat.isk(100_000_000)))
    #expect(sale.profitLine.components(separatedBy: "—").count - 1 == 2)
  }

  @Test
  func noteNamesTheShownHubAsTheSellOrderLocation() {
    let main = OpportunityMarketSaleSummary.make(costs: costs(), role: .main)
    let home = OpportunityMarketSaleSummary.make(costs: costs(), role: .home)
    let coalition = OpportunityMarketSaleSummary.make(costs: costs(), role: .coalition)
    #expect(main.note.contains("Main Hub"))
    #expect(home.note.contains("Home Hub") && !home.note.contains("Main Hub"))
    #expect(
      coalition.note.contains("Coalition Hub") && !coalition.note.contains("Main Hub")
    )
  }

  @Test
  func saleTextsAreTranslatedInBothLanguages() throws {
    for language in ["de", "en"] {
      let path = try #require(
        AppLocalization.resourceBundle.path(forResource: language, ofType: "lproj")
      )
      let bundle = try #require(Bundle(path: path))
      for key in [
        "Sale on the market",
        "Revenue %@ − sales tax %@ − broker fee %@ = net revenue %@",
        "Net revenue %@ − total cost %@ = profit %@",
        OpportunityMarketSaleSummary.noteKey,
      ] {
        let missing = "\u{0}missing"
        let value = bundle.localizedString(forKey: key, value: missing, table: nil)
        #expect(value != missing, "\(language): \(key)")
        // The hub name is adapted per page, so every translation keeps it.
        if key == OpportunityMarketSaleSummary.noteKey {
          #expect(value.contains("Main Hub"), "\(language)")
        }
      }
    }
  }
}
