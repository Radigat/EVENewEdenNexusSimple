import EVENexusCore
import Foundation
import Testing

@testable import EVENexusSimpleApp

/// The Planner's material card names the Main Hub only while every bought unit
/// comes from there (29.11.2026).
struct PlannerMaterialCardTextTests {
  private let homeHub = ProcurementLocation(
    id: "structure:1046664001931",
    name: "UALX-3 - Mothership Bellicose",
    locationID: 1_046_664_001_931,
    kind: .playerStructure,
    solarSystemID: 30_004_807
  )

  private func material(
    _ allocations: [PurchaseLocationAllocation]?
  ) -> MaterialRequirement {
    MaterialRequirement(
      typeID: 38,
      name: "Nocxium",
      required: 614,
      fromStock: 0,
      toBuy: 614,
      toProduce: 0,
      quote: nil,
      purchaseAllocations: allocations
    )
  }

  @Test
  func homeHubPurchaseIsNotLabelledMainHub() {
    let materials = [
      material([PurchaseLocationAllocation(location: homeHub, quantity: 614, total: 478_920)])
    ]
    #expect(
      !PlannerMaterialCardText.boughtOnlyAtMainHub(materials: materials, mainHub: .jita)
    )
    #expect(
      PlannerMaterialCardText.title(
        materials: materials,
        usesRefining: false,
        hasValuationSources: false,
        mainHub: .jita
      ) == PlannerMaterialCardText.selectedTitle
    )
    #expect(
      PlannerMaterialCardText.purchasedExplanation(materials: materials, mainHub: .jita)
        == PlannerMaterialCardText.selectedExplanation
    )
  }

  @Test
  func mainHubPurchaseKeepsTheMainHubLabel() {
    let materials = [
      material([PurchaseLocationAllocation(location: .jita, quantity: 682, total: 610_731)]),
      // Older plans record no purchase location.
      material(nil),
    ]
    #expect(
      PlannerMaterialCardText.title(
        materials: materials,
        usesRefining: false,
        hasValuationSources: false,
        mainHub: .jita
      ) == PlannerMaterialCardText.mainHubTitle
    )
    #expect(
      PlannerMaterialCardText.purchasedExplanation(materials: materials, mainHub: .jita)
        == PlannerMaterialCardText.mainHubExplanation
    )
    // Refining or another valuation still selects the general title.
    #expect(
      PlannerMaterialCardText.title(
        materials: materials,
        usesRefining: true,
        hasValuationSources: false,
        mainHub: .jita
      ) == PlannerMaterialCardText.selectedTitle
    )
  }

  @Test
  func unknownMainHubOrMixedLocationsNeverClaimTheMainHub() {
    let mixed = [
      material([
        PurchaseLocationAllocation(location: .jita, quantity: 300, total: 268_590),
        PurchaseLocationAllocation(location: homeHub, quantity: 314, total: 244_920),
      ])
    ]
    #expect(!PlannerMaterialCardText.boughtOnlyAtMainHub(materials: mixed, mainHub: .jita))
    #expect(!PlannerMaterialCardText.boughtOnlyAtMainHub(materials: mixed, mainHub: nil))
    // A zero-quantity allocation does not count as a purchase.
    let empty = [
      material([PurchaseLocationAllocation(location: homeHub, quantity: 0, total: 0)])
    ]
    #expect(PlannerMaterialCardText.boughtOnlyAtMainHub(materials: empty, mainHub: .jita))
  }

  @Test
  func explanationIsTranslatedInBothLanguages() throws {
    for language in ["de", "en"] {
      let path = try #require(
        AppLocalization.resourceBundle.path(forResource: language, ofType: "lproj")
      )
      let bundle = try #require(Bundle(path: path))
      for key in [
        PlannerMaterialCardText.mainHubTitle,
        PlannerMaterialCardText.selectedTitle,
        PlannerMaterialCardText.mainHubExplanation,
        PlannerMaterialCardText.selectedExplanation,
      ] {
        let missing = "\u{0}missing"
        #expect(
          bundle.localizedString(forKey: key, value: missing, table: nil) != missing,
          "\(language): \(key)"
        )
      }
    }
  }
}
