import Foundation
import Testing

@testable import EVENexusCore

@Suite("Industry planner")
struct IndustryPlannerTests {
  @Test
  func separateBPCJobsRoundMaterialsPerInstance() {
    let oneRunJob = IndustryPlanner.manufacturingMaterialQuantity(
      baseQuantity: 5,
      runs: 1,
      materialEfficiency: 10,
      facilityMultiplier: 0.99
    )
    let separateJobs = oneRunJob * 2
    let incorrectlyMergedJob = IndustryPlanner.manufacturingMaterialQuantity(
      baseQuantity: 5,
      runs: 2,
      materialEfficiency: 10,
      facilityMultiplier: 0.99
    )

    #expect(separateJobs == 10)
    #expect(incorrectlyMergedJob == 9)
  }

  @Test
  func buildsIntermediateAndBuysRawMaterials() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let component = BlueprintDefinition(
      blueprintTypeID: 101,
      productTypeID: 2,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 3, quantity: 4)],
        products: [BlueprintProduct(typeID: 2, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let ship = BlueprintDefinition(
      blueprintTypeID: 100,
      productTypeID: 1,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 100,
        materials: [BlueprintMaterial(typeID: 2, quantity: 2)],
        products: [BlueprintProduct(typeID: 1, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let catalog = FixtureCatalog(
      names: [1: "Ship", 2: "Component", 3: "Mineral"],
      definitions: [1: ship, 2: component],
      classifications: [
        2: IndustryItemClassification(
          categoryName: "Commodity",
          groupName: "Construction Components",
          manufacturingCategory: .module
        ),
        3: IndustryItemClassification(
          categoryName: "Material",
          groupName: "Mineral",
          manufacturingCategory: .module
        ),
      ]
    )
    let market = MarketOrderSnapshot(
      id: UUID(),
      regionID: EVEConstants.theForgeRegionID,
      locationID: EVEConstants.jitaIV4StationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [
        1: [
          makeOrder(typeID: 1, side: .buy, price: 1000),
          makeOrder(typeID: 1, side: .sell, price: 1200),
        ],
        3: [makeOrder(typeID: 3, side: .sell, price: 5)],
      ],
      source: source
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      catalog: catalog,
      market: market,
      adjustedPrices: [
        2: AdjustedPrice(typeID: 2, adjustedPrice: 10, averagePrice: 10),
        3: AdjustedPrice(typeID: 3, adjustedPrice: 2, averagePrice: 2),
      ],
      systemIndices: [],
      availableStock: [2: 100],
      sdeBuild: 1
    )

    let plan = try await IndustryPlanner().plan(
      input: "Ship 1 10 20",
      context: context
    )

    #expect(plan.nodes.contains { $0.typeID == 2 && $0.action == .produce })
    #expect(plan.materials.contains { $0.typeID == 3 && $0.toBuy > 0 })
    let intermediate = try #require(
      plan.materials.first { $0.typeID == 2 }
    )
    let rawMaterial = try #require(
      plan.materials.first { $0.typeID == 3 }
    )
    #expect(intermediate.isProducedMaterial)
    #expect(intermediate.fromStock == 0)
    #expect(intermediate.toProduce == 2)
    #expect(intermediate.procurement?.supplyMode == .produce)
    #expect(intermediate.canProduce)
    #expect(intermediate.productionActivity == .manufacturing)
    #expect(intermediate.sourceGroup == "Construction Components")
    #expect(!rawMaterial.isProducedMaterial)
    #expect(rawMaterial.productionActivity == nil)
    #expect(rawMaterial.sourceCategory == "Material")
    #expect(rawMaterial.sourceGroup == "Mineral")
    #expect(plan.provenance.sdeBuild == 1)
    #expect(plan.installationCost == nil)
    #expect(plan.immediateSale.profit == nil)
    #expect(
      plan.warnings.contains {
        $0.code == "industry.missing-system-index"
          && $0.severity == .blocking
      }
    )
  }

  @Test
  func makespanWaitsForComponentJobsEvenWithFreeSlots() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    func definition(
      blueprint: Int64,
      product: Int64,
      seconds: Int64,
      materials: [BlueprintMaterial]
    ) -> BlueprintDefinition {
      BlueprintDefinition(
        blueprintTypeID: blueprint,
        productTypeID: product,
        maxProductionLimit: nil,
        activity: BlueprintActivityDefinition(
          kind: .manufacturing,
          durationSeconds: seconds,
          materials: materials,
          products: [
            BlueprintProduct(typeID: product, quantity: 1, probability: nil)
          ]
        ),
        source: source
      )
    }
    let catalog = FixtureCatalog(
      names: [1: "Ship", 2: "Component A", 4: "Component B", 3: "Mineral"],
      definitions: [
        1: definition(
          blueprint: 100,
          product: 1,
          seconds: 100,
          materials: [
            BlueprintMaterial(typeID: 2, quantity: 1),
            BlueprintMaterial(typeID: 4, quantity: 1),
          ]
        ),
        2: definition(
          blueprint: 101,
          product: 2,
          seconds: 50,
          materials: [BlueprintMaterial(typeID: 3, quantity: 1)]
        ),
        4: definition(
          blueprint: 102,
          product: 4,
          seconds: 50,
          materials: [BlueprintMaterial(typeID: 3, quantity: 1)]
        ),
      ]
    )
    let market = MarketOrderSnapshot(
      id: UUID(),
      regionID: EVEConstants.theForgeRegionID,
      locationID: EVEConstants.jitaIV4StationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [3: [makeOrder(typeID: 3, side: .sell, price: 5)]],
      source: source
    )
    func plan(slots: Int) async throws -> IndustryPlanSnapshot {
      try await IndustryPlanner().plan(
        input: "Ship 1 0 0",
        context: IndustryPlanningContext(
          manufacturingProfile: ManufacturingProfile(),
          productionBasis: LogisticsTestSupport.withCourierEquivalent(ProductionBasis(
            scheduling: .withManufacturingSlots(slots)
          )),
          catalog: catalog,
          market: market,
          adjustedPrices: [:],
          systemIndices: [],
          sdeBuild: 1
        )
      )
    }
    let single = try await plan(slots: 1)
    let parallel = try await plan(slots: 5)
    #expect(single.jobs.count == 3)
    #expect(single.makespanSeconds == single.totalJobSeconds)
    // Both components run in parallel, the ship starts after the longer one.
    let ship = try #require(
      parallel.jobs.first { $0.typeID == 1 }?.durationSeconds
    )
    let component = try #require(
      parallel.jobs.first { $0.typeID == 2 }?.durationSeconds
    )
    #expect(parallel.makespanSeconds == ship + component)
    #expect(parallel.makespanSeconds < parallel.totalJobSeconds)
    #expect(parallel.slotSchedule?.source == .characters)
    #expect(parallel.slotSchedule?.manufacturingSlots == 5)
    #expect(parallel.estimatedMakespanSeconds == parallel.makespanSeconds)
  }

  @Test
  func splitIntermediateJobsRoundMaterialsPerInstalledJob() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let part = BlueprintDefinition(
      blueprintTypeID: 201,
      productTypeID: 2,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 86_400,
        materials: [BlueprintMaterial(typeID: 3, quantity: 7)],
        products: [BlueprintProduct(typeID: 2, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let module = BlueprintDefinition(
      blueprintTypeID: 200,
      productTypeID: 1,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 60,
        materials: [BlueprintMaterial(typeID: 2, quantity: 10)],
        products: [BlueprintProduct(typeID: 1, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let market = MarketOrderSnapshot(
      id: UUID(),
      regionID: EVEConstants.theForgeRegionID,
      locationID: EVEConstants.jitaIV4StationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [3: [makeOrder(typeID: 3, side: .sell, price: 5)]],
      source: source
    )
    var basis = ProductionBasis(
      scheduling: .withManufacturingSlots(5)
    )
    basis.defaultIntermediateME = 10
    basis.defaultIntermediateTE = 0
    let plan = try await IndustryPlanner().plan(
      input: "Module 1 0 0",
      context: IndustryPlanningContext(
        manufacturingProfile: ManufacturingProfile(),
        productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
        catalog: FixtureCatalog(
          names: [1: "Module", 2: "Part", 3: "Mineral"],
          definitions: [1: module, 2: part]
        ),
        market: market,
        adjustedPrices: [:],
        systemIndices: [],
        sdeBuild: 1
      )
    )
    let partJobs = plan.jobs.filter { $0.typeID == 2 }
    // 10 runs × 1 day: no job above 3 days, and the five free slots are
    // filled while every piece keeps at least one day.
    #expect(partJobs.map(\.runs) == [2, 2, 2, 2, 2])
    #expect(partJobs.map(\.piece) == [1, 2, 3, 4, 5])
    #expect(partJobs.allSatisfy { $0.pieceCount == 5 })
    let perJob = IndustryPlanner.manufacturingMaterialQuantity(
      baseQuantity: 7,
      runs: 2,
      materialEfficiency: 10,
      facilityMultiplier:
        ManufacturingProfile().effectiveMaterialMultiplier
    )
    let mineral = try #require(plan.materials.first { $0.typeID == 3 })
    #expect(mineral.required == 5 * perJob)
    #expect(mineral.toBuy == 5 * perJob)
    let part2 = try #require(plan.materials.first { $0.typeID == 2 })
    #expect(part2.toProduce == 10)
    // Five parallel 2-day pieces, then the 1-minute module.
    let moduleSeconds = try #require(
      plan.jobs.first { $0.typeID == 1 }?.durationSeconds
    )
    let pieceSeconds = try #require(partJobs.first?.durationSeconds)
    #expect(plan.makespanSeconds == pieceSeconds + moduleSeconds)
    #expect(plan.slotSchedule?.entries?.count == 6)

    // Intermediates not split: one 10-run job for the part.
    let unsplit = try await IndustryPlanner().plan(
      input: "Module 1 0 0",
      context: IndustryPlanningContext(
        manufacturingProfile: ManufacturingProfile(),
        productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
        catalog: FixtureCatalog(
          names: [1: "Module", 2: "Part", 3: "Mineral"],
          definitions: [1: module, 2: part]
        ),
        market: market,
        adjustedPrices: [:],
        systemIndices: [],
        sdeBuild: 1,
        jobSplitting: IndustryJobSplitting(splitsIntermediates: false)
      )
    )
    #expect(unsplit.jobs.filter { $0.typeID == 2 }.compactMap(\.runs) == [10])
  }

  @Test
  func unsplitFinalProductsKeepOneJobPerInputLine() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let ship = BlueprintDefinition(
      blueprintTypeID: 300,
      productTypeID: 1,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 72_000,
        materials: [BlueprintMaterial(typeID: 3, quantity: 7)],
        products: [BlueprintProduct(typeID: 1, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let market = MarketOrderSnapshot(
      id: UUID(),
      regionID: EVEConstants.theForgeRegionID,
      locationID: EVEConstants.jitaIV4StationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [3: [makeOrder(typeID: 3, side: .sell, price: 5)]],
      source: source
    )
    let scheduling = ProductionSchedulingConfiguration
      .withManufacturingSlots(4)
    let plan = try await IndustryPlanner().plan(
      input: "Ship 12 0 0\nShip 6 0 0\nShip 6 0 0",
      context: IndustryPlanningContext(
        manufacturingProfile: ManufacturingProfile(),
        productionBasis: LogisticsTestSupport.withCourierEquivalent(ProductionBasis(scheduling: scheduling)),
        catalog: FixtureCatalog(
          names: [1: "Ship", 3: "Mineral"],
          definitions: [1: ship]
        ),
        market: market,
        adjustedPrices: [:],
        systemIndices: [],
        sdeBuild: 1,
        jobSplitting: IndustryJobSplitting(splitsFinalProducts: false)
      )
    )
    let shipJobs = plan.jobs.filter { $0.typeID == 1 }
    // Not split: one job per request line, exactly as entered.
    #expect(shipJobs.compactMap(\.runs).sorted() == [6, 6, 12])
    #expect(shipJobs.allSatisfy { $0.pieceCount == 1 })
    #expect(plan.jobSplitting?.splitsFinalProducts == false)
    #expect(plan.jobSplitting?.splitsIntermediates == true)
  }

  @Test
  func requestLinesOfTheSameProductAreSplitAsOneJob() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let ship = BlueprintDefinition(
      blueprintTypeID: 300,
      productTypeID: 1,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 72_000,
        materials: [BlueprintMaterial(typeID: 3, quantity: 7)],
        products: [BlueprintProduct(typeID: 1, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let market = MarketOrderSnapshot(
      id: UUID(),
      regionID: EVEConstants.theForgeRegionID,
      locationID: EVEConstants.jitaIV4StationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [3: [makeOrder(typeID: 3, side: .sell, price: 5)]],
      source: source
    )
    let scheduling = ProductionSchedulingConfiguration
      .withManufacturingSlots(4)
    let plan = try await IndustryPlanner().plan(
      input: "Ship 12 0 0\nShip 6 0 0\nShip 6 0 0",
      context: IndustryPlanningContext(
        manufacturingProfile: ManufacturingProfile(),
        productionBasis: LogisticsTestSupport.withCourierEquivalent(ProductionBasis(scheduling: scheduling)),
        catalog: FixtureCatalog(
          names: [1: "Ship", 3: "Mineral"],
          definitions: [1: ship]
        ),
        market: market,
        adjustedPrices: [:],
        systemIndices: [],
        sdeBuild: 1
      )
    )
    let shipJobs = plan.jobs.filter { $0.typeID == 1 }
    // One aggregated demand of 24 runs, split once: every piece belongs to
    // the same series and no piece number appears twice.
    #expect(shipJobs.reduce(0) { $0 + ($1.runs ?? 0) } == 24)
    let pieceCount = try #require(shipJobs.first?.pieceCount)
    #expect(shipJobs.count == pieceCount)
    #expect(shipJobs.allSatisfy { $0.pieceCount == pieceCount })
    #expect(Set(shipJobs.compactMap(\.piece)).count == shipJobs.count)
    // Each piece stays inside the 1–3 day window.
    for job in shipJobs {
      let seconds = try #require(job.durationSeconds)
      #expect(seconds >= 86_400)
      #expect(seconds <= 3 * 86_400)
    }
  }

  @Test
  func buysIntermediateInsteadOfCreatingItsProductionJob() async throws {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .buy,
        purchaseLocation: .amarr
      )
    )

    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )

    let intermediate = try #require(
      plan.materials.first { $0.typeID == 82 }
    )
    #expect(intermediate.canProduce)
    #expect(intermediate.procurement?.supplyMode == .buy)
    #expect(intermediate.procurement?.purchaseLocation == .amarr)
    #expect(intermediate.toBuy == 2)
    #expect(intermediate.toProduce == 0)
    #expect(!plan.nodes.contains { $0.typeID == 82 && $0.action == .produce })
    #expect(!plan.materials.contains { $0.typeID == 83 })
    #expect(plan.materialCost == 30)
  }

  @Test
  func buyingReactionIntermediateDoesNotBuyItsReactionInputs() async throws {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .buy,
        purchaseLocation: .jita
      ),
      intermediateActivity: .reaction,
      directRawQuantity: 3
    )

    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )

    let intermediate = try #require(
      plan.materials.first { $0.typeID == 82 }
    )
    let directlyRequiredRawMaterial = try #require(
      plan.materials.first { $0.typeID == 83 }
    )
    #expect(intermediate.productionActivity == .reaction)
    #expect(intermediate.toBuy == 2)
    #expect(intermediate.toProduce == 0)
    #expect(directlyRequiredRawMaterial.required == 3)
    #expect(directlyRequiredRawMaterial.toBuy == 3)
    #expect(!plan.nodes.contains { $0.typeID == 82 && $0.action == .produce })
    #expect(!plan.jobs.contains { $0.typeID == 82 })
    #expect(plan.materialCost == 36)
  }

  @Test
  func usesIntermediateWarehouseStockAndValuesItAtTheFullQuoteUnitPrice()
    async throws
  {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .warehouse,
        purchaseLocation: .amarr
      ),
      availableStock: 1
    )

    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )

    let intermediate = try #require(
      plan.materials.first { $0.typeID == 82 }
    )
    #expect(intermediate.fromStock == 1)
    #expect(intermediate.toBuy == 1)
    #expect(intermediate.toProduce == 0)
    #expect(intermediate.stockQuote?.total == 10)
    #expect(intermediate.replacementQuote?.total == 30)
    #expect(intermediate.replacementQuote?.weightedUnitPrice == 15)
    // The stocked unit counts at the cheaper chain (8.16), the bought one at 15.
    #expect(abs((intermediate.warehouseConsumptionValue ?? -1) - 8.16) < 1e-9)
    #expect(abs((plan.warehouseConsumptionValue ?? -1) - 8.16) < 1e-9)
    #expect(abs((plan.costBreakdown?.stockMaterialCost ?? -1) - 8.16) < 1e-9)
    #expect(abs((plan.materialCost ?? -1) - 23.16) < 1e-9)
    #expect(plan.warehouseMarketValue == 10)
    #expect(!plan.nodes.contains { $0.typeID == 82 && $0.action == .produce })
    #expect(!plan.materials.contains { $0.typeID == 83 })
  }

  @Test
  func productionTreeLinksTheParentToTheRecursiveIntermediateRoot()
    async throws
  {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: .jita
      )
    )

    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )
    let referenced = Set(plan.nodes.flatMap(\.children))
    let root = try #require(
      plan.nodes.first { $0.typeID == 81 && !referenced.contains($0.id) }
    )
    let childID = try #require(root.children.first)
    let child = try #require(plan.nodes.first { $0.id == childID })

    #expect(root.requestedQuantity == 1)
    #expect(root.blueprintTypeID == 801)
    #expect(child.typeID == 82)
    #expect(child.action == .produce)
    #expect(child.requestedQuantity == 2)
    #expect(child.blueprintTypeID == 802)
    #expect(
      child.children.contains { childID in
        plan.nodes.first { $0.id == childID }?.typeID == 83
      })
  }

  @Test
  func stockFirstBuildUsesStockThenProducesOnlyTheShortfall()
    async throws
  {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: .jita,
        usesAvailableStockFirst: true
      ),
      availableStock: 1
    )

    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )
    let intermediate = try #require(
      plan.materials.first { $0.typeID == 82 }
    )

    #expect(intermediate.required == 2)
    #expect(intermediate.fromStock == 1)
    #expect(intermediate.toProduce == 1)
    #expect(intermediate.toBuy == 0)
    #expect(intermediate.replacementQuote?.quantity == 2)
    #expect(intermediate.replacementQuote?.total == 30)
    #expect(intermediate.replacementQuote?.weightedUnitPrice == 15)
    #expect(abs((intermediate.warehouseConsumptionValue ?? -1) - 8.16) < 1e-9)
    #expect(plan.materials.first { $0.typeID == 83 }?.required == 4)
    #expect(plan.costBreakdown?.purchasedMaterialCost == 8)
    #expect(abs((plan.costBreakdown?.stockMaterialCost ?? -1) - 8.16) < 1e-9)
    #expect(abs((plan.materialCost ?? -1) - 16.16) < 1e-9)
    #expect(abs((plan.costBreakdown?.materialCost ?? -1) - 16.16) < 1e-9)
    let request = try #require(plan.requests.first)
    #expect(
      abs(
        (ProductionOverviewProjector.projection(for: request.id, in: plan)?
          .materialCost ?? -1) - 16.16
      ) < 1e-9
    )
    let restored = try JSONDecoder().decode(
      IndustryPlanSnapshot.self, from: JSONEncoder().encode(plan)
    )
    #expect(abs((restored.materialCost ?? -1) - 16.16) < 1e-9)
    #expect(
      abs(
        (ProductionOverviewProjector.projection(for: request.id, in: restored)?
          .materialCost ?? -1) - 16.16
      ) < 1e-9
    )
    #expect(
      plan.nodes.contains {
        $0.typeID == 82 && $0.action == .useStock
          && $0.requiredQuantity == 1
      })
    #expect(
      plan.nodes.contains {
        $0.typeID == 82 && $0.action == .produce
          && $0.requestedQuantity == 1
      })
  }

  @Test(arguments: [Int64(0), 1, 2])
  func stockFirstCostsOnlyStockAndRecursiveInputs(availableStock: Int64)
    async throws
  {
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: intermediateChoiceContext(
        preference: MaterialProcurementPreference(
          supplyMode: .produce,
          purchaseLocation: .jita,
          usesAvailableStockFirst: true
        ),
        availableStock: availableStock
      )
    )
    let intermediate = try #require(plan.materials.first { $0.typeID == 82 })
    // Building is cheaper than the market's 15 per unit.
    let stockCost = Double(availableStock) * 8.16
    let rawCost = Double(2 - availableStock) * 8
    #expect(intermediate.fromStock == availableStock)
    #expect(intermediate.toProduce == 2 - availableStock)
    #expect(abs((plan.materialCost ?? -1) - (stockCost + rawCost)) < 1e-9)
    #expect(plan.costBreakdown?.purchasedMaterialCost == rawCost)
    #expect(abs((plan.costBreakdown?.stockMaterialCost ?? -1) - stockCost) < 1e-9)
    if availableStock == 0 {
      #expect(intermediate.replacementQuote == nil)
    } else {
      #expect(intermediate.replacementQuote?.total == 30)
      #expect(intermediate.replacementQuote?.weightedUnitPrice == 15)
    }
    if availableStock == 2 {
      #expect(!plan.materials.contains { $0.typeID == 83 })
      #expect(!plan.nodes.contains { $0.typeID == 82 && $0.action == .produce })
    }
    let request = try #require(plan.requests.first)
    #expect(
      ProductionOverviewProjector.projection(for: request.id, in: plan)?
        .materialCost == plan.materialCost
    )
  }

  @Test
  func stockFirstSharedDemandAgreesWithEveryRequestProjection() async throws {
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0\nChoice Product 1 0 0",
      context: intermediateChoiceContext(
        preference: MaterialProcurementPreference(
          supplyMode: .produce,
          purchaseLocation: .jita,
          usesAvailableStockFirst: true
        ),
        availableStock: 1
      )
    )
    let intermediate = try #require(plan.materials.first { $0.typeID == 82 })
    #expect(intermediate.required == 4)
    #expect(intermediate.fromStock == 1)
    #expect(intermediate.toProduce == 3)
    #expect(intermediate.replacementQuote?.total == 70)
    #expect(intermediate.replacementQuote?.weightedUnitPrice == 17.5)
    // One aggregated 3-run job at ME 10 rounds 4 × 3 × 0.9 = 10.8 to 11 raw
    // units (2 ISK each); separate branch jobs would need 4 + 8 = 12.
    #expect(plan.materials.first { $0.typeID == 83 }?.required == 11)
    #expect(plan.costBreakdown?.purchasedMaterialCost == 22)
    #expect(abs((plan.costBreakdown?.stockMaterialCost ?? -1) - 7.66) < 1e-9)
    #expect(abs((plan.materialCost ?? -1) - 29.66) < 1e-9)
    let costs = try plan.requests.map { request in
      try #require(
        ProductionOverviewProjector.projection(for: request.id, in: plan)?
          .materialCost
      )
    }
    // Branch values 15.66 and 16 weight the requests; the shares are scaled
    // to the plan's material cost.
    #expect(abs(costs[0] - 29.66 * 15.66 / 31.66) < 1e-9)
    #expect(costs.reduce(0, +) == plan.materialCost)
  }

  private func twoProductPlan(
    input: String = "Small Product 1 0 0\nLarge Product 1 0 0",
    blueprintCosts: [Int64: IndustryBlueprintCostAllocation] = [:],
    jobCharacters: IndustryJobCharacterAssignment? = nil,
    productionBasis: ProductionBasis? = nil
  ) async throws -> IndustryPlanSnapshot {
    let source = SourceIdentity(provider: "fixture", version: "1")
    func definition(_ product: Int64, rawQuantity: Int64) -> BlueprintDefinition {
      BlueprintDefinition(
        blueprintTypeID: product + 800,
        productTypeID: product,
        maxProductionLimit: nil,
        activity: BlueprintActivityDefinition(
          kind: .manufacturing,
          durationSeconds: 10,
          materials: [BlueprintMaterial(typeID: 73, quantity: rawQuantity)],
          products: [BlueprintProduct(typeID: product, quantity: 1, probability: nil)]
        ),
        source: source
      )
    }
    return try await IndustryPlanner().plan(
      input: input,
      context: IndustryPlanningContext(
        manufacturingProfile: ManufacturingProfile(),
        productionBasis: LogisticsTestSupport.withCourierEquivalent(productionBasis),
        catalog: FixtureCatalog(
          names: [71: "Small Product", 72: "Large Product", 73: "Shared Raw"],
          definitions: [
            71: definition(71, rawQuantity: 10),
            72: definition(72, rawQuantity: 30),
          ],
          packagedVolumes: [71: 1, 72: 3, 73: 1]
        ),
        market: MarketOrderSnapshot(
          id: UUID(),
          regionID: EVEConstants.theForgeRegionID,
          locationID: EVEConstants.jitaIV4StationID,
          capturedAt: .now,
          state: .fresh,
          ordersByType: [
            71: [
              makeOrder(typeID: 71, side: .buy, price: 200),
              makeOrder(typeID: 71, side: .sell, price: 220),
            ],
            72: [
              makeOrder(typeID: 72, side: .buy, price: 900),
              makeOrder(typeID: 72, side: .sell, price: 950),
            ],
            73: [makeOrder(typeID: 73, side: .sell, price: 5)],
          ],
          source: source
        ),
        adjustedPrices: [
          73: AdjustedPrice(typeID: 73, adjustedPrice: 5, averagePrice: 5)
        ],
        systemIndices: [
          IndustrySystemIndex(
            solarSystemID: EVEConstants.jitaSystemID,
            activity: .manufacturing,
            costIndex: 0.1
          )
        ],
        sdeBuild: 1,
        salesTaxRate: 0.05,
        brokerFeeRate: 0.01,
        blueprintCostAllocations: blueprintCosts,
        jobCharacters: jobCharacters
      )
    )
  }

  /// Changes a saved plan the way only a real route calculation could.
  private func editedPlan(
    _ plan: IndustryPlanSnapshot,
    _ edit: (inout [String: Any]) throws -> Void
  ) throws -> IndustryPlanSnapshot {
    var object = try #require(
      JSONSerialization.jsonObject(with: JSONEncoder().encode(plan)) as? [String: Any]
    )
    try edit(&object)
    return try JSONDecoder().decode(
      IndustryPlanSnapshot.self,
      from: JSONSerialization.data(withJSONObject: object)
    )
  }

  private func courierWarning(_ name: String) -> DomainWarning {
    DomainWarning(
      code: "logistics.single-item-volume-exceeded",
      format: IndustryWarningText.courierItemTooLarge,
      arguments: [name, "1", "1"],
      severity: .warning
    )
  }

  @Test
  func productCharacterShortensItsJobsWithoutChangingCosts() async throws {
    let base = try await twoProductPlan()
    let source = SourceIdentity(provider: "fixture", version: "1")
    let skilled = CharacterCapabilitySnapshot(
      character: CharacterIdentity(id: 7, name: "Pilot"),
      cloneState: .omega,
      skills: Sourced(
        state: .fresh,
        value: [TrainedSkill(skillID: 3380, trainedLevel: 5, activeLevel: 5, skillpoints: 0)],
        source: source
      ),
      standings: Sourced(state: .fresh, value: [:], source: source)
    )
    let plan = try await twoProductPlan(
      jobCharacters: IndustryJobCharacterAssignment(
        productCharacterIDs: [71: 7, 72: 8],
        characters: [
          CharacterIdentity(id: 7, name: "Pilot"),
          CharacterIdentity(id: 8, name: "Unsynced"),
        ],
        capabilities: [skilled],
        structures: []
      )
    )
    let small = try #require(plan.jobs.first { $0.typeID == 71 })
    let large = try #require(plan.jobs.first { $0.typeID == 72 })
    #expect(small.characterName == "Pilot")
    #expect(small.durationSeconds == 8)
    #expect(large.characterName == "Unsynced")
    #expect(large.durationSeconds == 10)
    #expect(base.jobs.allSatisfy { $0.characterName == nil })
    #expect(base.jobs.first?.durationSeconds == 10)
    #expect(plan.costBreakdown?.totalProductionCost == base.costBreakdown?.totalProductionCost)
    let warnings = plan.warnings.filter { $0.code == "industry.job-time.skills-unavailable" }
    #expect(warnings.map(\.text?.arguments) == [["Unsynced"]])
  }

  @Test
  func scheduleUsesOnlyTheSlotsOfTheCrewAtTheJobsLocation() async throws {
    var scheduling = ProductionSchedulingConfiguration()
    scheduling.setAssignment(
      CharacterIndustryAssignment(
        characterID: 1,
        characterName: "Many",
        isEnabled: true,
        allowedActivities: [.manufacturing],
        manufacturingSlotLimit: 5
      )
    )
    scheduling.setAssignment(
      CharacterIndustryAssignment(
        characterID: 2,
        characterName: "One",
        isEnabled: true,
        allowedActivities: [.manufacturing],
        manufacturingSlotLimit: 1
      )
    )
    func plan(crew: [Int64]) async throws -> IndustryPlanSnapshot {
      var basis = ProductionBasis(scheduling: scheduling)
      for characterID in crew {
        basis.structures[0].setCrewMember(true, characterID: characterID, pool: .manufacturing)
      }
      return try await twoProductPlan(productionBasis: LogisticsTestSupport.withCourierEquivalent(basis))
    }
    func finish(_ plan: IndustryPlanSnapshot) -> Int64? {
      plan.slotSchedule?.entries?.map(\.finishSeconds).max()
    }
    let everyone = try await plan(crew: [])
    #expect(finish(everyone) == 10)
    let oneSlot = try await plan(crew: [2])
    #expect(finish(oneSlot) == 20)
    #expect(!oneSlot.warnings.contains { $0.code == "industry.slots.location-without-slot" })
    // Ticked but not enabled: the time is unavailable and the warning names the location.
    let withoutSlots = try await plan(crew: [3])
    #expect(withoutSlots.slotSchedule?.entries == nil)
    #expect(withoutSlots.warnings.contains { $0.code == "industry.slots.location-without-slot" })
    #expect(withoutSlots.warnings.contains { $0.code == "industry.slots.activity-without-slot" })
    #expect(withoutSlots.costBreakdown?.totalProductionCost == everyone.costBreakdown?.totalProductionCost)
  }

  @Test
  func automaticBlueprintCostsFollowTheProductBuildingThem() async throws {
    func allocation(_ type: Int64, _ name: String, _ amount: Double)
      -> IndustryBlueprintCostAllocation
    {
      IndustryBlueprintCostAllocation(
        blueprintTypeID: type,
        productName: name,
        kind: .bpc,
        amount: amount,
        source: "fixture"
      )
    }
    let plan = try await twoProductPlan(
      blueprintCosts: [
        871: allocation(871, "Small Product", 100),
        872: allocation(872, "Large Product", 20),
      ]
    )
    let costs = try #require(plan.productEconomics)
    let small = try #require(costs.first { $0.productName == "Small Product" })
    let large = try #require(costs.first { $0.productName == "Large Product" })
    #expect(abs((small.blueprintCost ?? 0) - 100) < 1e-6)
    #expect(abs((large.blueprintCost ?? 0) - 20) < 1e-6)

    // Two lines building the same item share its cost by built quantity.
    let shared = try await twoProductPlan(
      input: "Small Product 1 0 0\nSmall Product 3 0 0",
      blueprintCosts: [871: allocation(871, "Small Product", 100)]
    )
    let parts = try #require(shared.productEconomics).compactMap(\.blueprintCost)
    #expect(parts.count == 2)
    #expect(abs(parts.reduce(0, +) - 100) < 1e-6)
    #expect(abs(parts[1] - 3 * parts[0]) < 1e-6)
  }

  @Test
  func deliveryIsSplitByTheFreightAndNotByItemsBoughtAtTheHome() async throws {
    let base = try await twoProductPlan()
    let requestID = try #require(
      base.requests.first { $0.productName == "Small Product" }
    ).id
    let plan = try editedPlan(base) { object in
      var costs = try #require(object["costBreakdown"] as? [String: Any])
      let breakdown = LogisticsCostBreakdown(
        ruleVersion: "fixture",
        iskPerCubicMeter: 1,
        collateralRate: 0,
        maximumContractVolumeM3: 1000,
        roundingIncrement: 1,
        legs: [
          LogisticsCostLeg(
            kind: .inboundMaterials,
            origin: "Main",
            destination: "Home",
            cargoVolumeM3: 40,
            collateral: 0,
            volumeCharge: 40,
            collateralCharge: 0,
            chargedBy: .volume,
            unroundedCharge: 40,
            roundedCharge: 40,
            cargo: [
              LogisticsCargoLine(
                typeID: 73,
                name: "Shared Raw",
                quantity: 40,
                volumeM3: 40,
                collateral: 0
              )
            ]
          )
        ],
        total: 40
      )
      costs["logistics"] = try JSONSerialization.jsonObject(
        with: JSONEncoder().encode(breakdown)
      )
      costs["logisticsCost"] = 40
      object["costBreakdown"] = costs
      // A large purchase at the Home Hub travels in no contract.
      var nodes = try #require(object["nodes"] as? [[String: Any]])
      var homePurchase = try #require(nodes.first { $0["action"] as? String == "buy" })
      homePurchase["id"] = UUID().uuidString
      homePurchase["typeID"] = 99
      homePurchase["requiredQuantity"] = 1000
      homePurchase["topLevelRequestID"] = requestID.uuidString
      nodes.append(homePurchase)
      object["nodes"] = nodes
    }
    let costs = PlannerProductEconomics.costs(plan: plan, volumes: [73: 1, 99: 1000])
    let small = try #require(costs.first { $0.productName == "Small Product" })
    let large = try #require(costs.first { $0.productName == "Large Product" })
    #expect(abs((small.inboundLogisticsCost ?? 0) - 10) < 1e-6)
    #expect(abs((large.inboundLogisticsCost ?? 0) - 30) < 1e-6)
  }

  @Test
  func contractWarningConcernsOnlyASelectedContractSale() async throws {
    let base = try await twoProductPlan()
    let plan = try editedPlan(base) { object in
      var contract = try #require(object["listedSale"] as? [String: Any])
      contract["scenario"] = "contractSale"
      object["mainContractSale"] = contract
    }
    let warning = DomainWarning(
      code: "planner.contract-reference-partial",
      message: "partial",
      severity: .warning
    )
    var chosen = plan
    let small = try #require(plan.requests.first { $0.productName == "Small Product" })
    chosen.productDecisions = [
      small.id: PlannerProductDecision(targetMarket: .mainHub, saleScenario: .listedSale)
    ]
    #expect(PlannerWarningRelevance.relevant([warning], plan: chosen).isEmpty)
    chosen.productDecisions = [
      small.id: PlannerProductDecision(targetMarket: .mainHub, saleScenario: .contractSale)
    ]
    #expect(PlannerWarningRelevance.relevant([warning], plan: chosen).count == 1)
  }

  @Test
  func courierWarningConcernsOnlyASaleNeedingThatTransport() async throws {
    let base = try await twoProductPlan()
    let plan = try editedPlan(base) { object in
      var listed = try #require(object["listedSale"] as? [String: Any])
      listed["outboundLogisticsAssessment"] = [
        "status": "manualTransferRequired",
        "origin": "Home",
        "destination": "Main",
      ]
      object["listedSale"] = listed
    }
    let large = try #require(plan.requests.first { $0.productName == "Large Product" })
    var chosen = plan
    func visible(_ warning: DomainWarning) -> Bool {
      !PlannerWarningRelevance.relevant([warning], plan: chosen).isEmpty
    }
    func alliance(_ hub: PlannerTargetMarket?) -> PlannerProductDecision {
      PlannerProductDecision(
        targetMarket: .allianceMarket,
        allianceSale: PlannerAllianceSaleCalculator.calculate(
          plan: plan,
          input: PlannerAllianceSaleInput(unitPrice: 1000, deliveryHub: hub, feeRate: 0.02),
          requestID: large.id
        )
      )
    }
    chosen.productDecisions = [
      large.id: PlannerProductDecision(targetMarket: .mainHub, saleScenario: .listedSale)
    ]
    #expect(visible(courierWarning("Large Product")))

    chosen.productDecisions = [large.id: alliance(nil)]
    #expect(!visible(courierWarning("Large Product")))
    chosen.productDecisions = [large.id: alliance(.mainHub)]
    #expect(visible(courierWarning("Large Product")))

    // A material on its way to production and older warnings always stay visible.
    chosen.productDecisions = [large.id: alliance(nil)]
    #expect(visible(courierWarning("Shared Raw")))
    #expect(
      visible(
        DomainWarning(
          code: "logistics.single-item-volume-exceeded",
          message: "Large Product is too large",
          severity: .warning
        )
      )
    )
  }

  @Test
  func productCostsAddUpToThePlanAndFollowTheirCause() async throws {
    let plan = try await twoProductPlan()
    let costs = try #require(plan.productEconomics)
    #expect(costs.count == 2)
    let small = try #require(costs.first { $0.productName == "Small Product" })
    let large = try #require(costs.first { $0.productName == "Large Product" })
    let material = try #require(plan.materialCost)
    let installation = try #require(plan.installationCost)
    #expect(abs((small.materialCost ?? 0) + (large.materialCost ?? 0) - material) < 1e-6)
    #expect(
      abs((small.installationCost ?? 0) + (large.installationCost ?? 0) - installation) < 1e-6
    )
    #expect(abs((large.materialCost ?? 0) - 3 * (small.materialCost ?? 0)) < 1e-6)
    #expect(abs(small.outboundShare - 0.25) < 1e-9)
    #expect(abs(large.outboundShare - 0.75) < 1e-9)
    let total = try #require(plan.costBreakdown?.totalProductionCost)
    #expect(abs((small.totalCost ?? 0) + (large.totalCost ?? 0) - total) < 1e-6)
    // Product profits add up to the plan's scenario profit.
    let planProfit = try #require(plan.listedSale.profit)
    let profits = plan.requests.compactMap { request in
      PlannerProductEconomics.outcomes(plan: plan, requestID: request.id)
        .first { $0.market == .mainHub && $0.scenario == .listedSale }?.profit
    }
    #expect(profits.count == 2)
    #expect(abs(profits.reduce(0, +) - planProfit) < 1e-6)
  }

  @Test
  func productDecisionsDriveTheProductionOverview() async throws {
    var plan = try await twoProductPlan()
    let small = try #require(plan.requests.first { $0.productName == "Small Product" })
    let large = try #require(plan.requests.first { $0.productName == "Large Product" })
    let alliance = PlannerAllianceSaleCalculator.calculate(
      plan: plan,
      input: PlannerAllianceSaleInput(unitPrice: 1000, feeRate: 0.02),
      requestID: large.id
    )
    let largeCost = try #require(plan.productCosts(for: large.id)?.totalCost)
    #expect(alliance.soldQuantity == 1)
    #expect(abs((alliance.profit ?? 0) - (1000 - 20 - largeCost)) < 1e-6)
    plan.productDecisions = [
      small.id: PlannerProductDecision(targetMarket: .mainHub),
      large.id: PlannerProductDecision(targetMarket: .allianceMarket, allianceSale: alliance),
    ]
    #expect(plan.targetMarket(for: small.id) == .mainHub)
    #expect(plan.targetMarket(for: large.id) == .allianceMarket)

    let row = try #require(ProductionOverviewProjector.projection(for: large.id, in: plan))
    #expect(row.salesTaxRate == 0.02)
    #expect(!row.brokerFeeIsApplicable)
    #expect(row.suggestedSalePricePerUnit == 1000)
    let calculation = ProductionOverviewCalculation(
      units: 1,
      materialCost: row.materialCost,
      installationCost: row.installationCost,
      blueprintCost: row.blueprintCost,
      logisticsCost: row.logisticsCost,
      salesTaxRate: row.salesTaxRate,
      brokerFeeRate: row.brokerFeeRate,
      brokerFeeIsApplicable: row.brokerFeeIsApplicable,
      salePricePerUnit: row.suggestedSalePricePerUnit,
      soldUnits: 0,
      saleUnits: row.saleUnits
    )
    let projected = try #require(calculation.projectedProfit)
    #expect(abs(projected - (alliance.profit ?? 0)) < 1e-6)

    // A row recorded before product economics keeps its stored market values.
    plan.productEconomics = nil
    let legacy = try #require(ProductionOverviewProjector.projection(for: large.id, in: plan))
    #expect(legacy.salesTaxRate == 0.05)
    #expect(legacy.brokerFeeIsApplicable)
  }

  @Test
  func partialAllianceSaleOnlyEarnsTheAcceptedUnits() {
    let calculation = ProductionOverviewCalculation(
      units: 10,
      materialCost: 100,
      installationCost: 0,
      blueprintCost: 0,
      logisticsCost: 0,
      salesTaxRate: 0.02,
      brokerFeeRate: nil,
      brokerFeeIsApplicable: false,
      salePricePerUnit: 50,
      soldUnits: 0,
      saleUnits: 4
    )
    #expect(calculation.saleTotal == 200)
    #expect(calculation.projectedProfit == 96)
  }

  private func overviewCalculation(
    _ row: ProductionOverviewRequestProjection,
    units: Int64
  ) -> ProductionOverviewCalculation {
    ProductionOverviewCalculation(
      units: units,
      materialCost: row.materialCost,
      installationCost: row.installationCost,
      blueprintCost: row.blueprintCost,
      logisticsCost: row.logisticsCost,
      salesTaxRate: row.salesTaxRate,
      brokerFeeRate: row.brokerFeeRate,
      brokerFeeIsApplicable: row.brokerFeeIsApplicable,
      salePricePerUnit: row.suggestedSalePricePerUnit,
      soldUnits: 0,
      saleUnits: row.saleUnits
    )
  }

  @Test
  func profitabilityReadsEveryProductOfTheCalculatedPlan() async throws {
    var plan = try await twoProductPlan()
    let large = try #require(plan.requests.first { $0.productName == "Large Product" })
    let before = PlannerProfitability(plan: plan)
    #expect(before.verdict == .profitable)
    #expect(!before.needsDecision)
    for product in before.products {
      let outcomes = PlannerProductEconomics.outcomes(plan: plan, requestID: product.id)
      #expect(product.scenarios.count == outcomes.count)
      #expect(
        product.best?.profit
          == PlannerProductEconomics.suggestion(plan: plan, requestID: product.id)?.profit
      )
    }

    let alliance = PlannerAllianceSaleCalculator.calculate(
      plan: plan,
      input: PlannerAllianceSaleInput(unitPrice: 50_000, feeRate: 0.02),
      requestID: large.id
    )
    plan.productDecisions = [large.id: PlannerProductDecision(allianceSale: alliance)]
    let after = PlannerProfitability(plan: plan)
    let product = try #require(after.products.first { $0.id == large.id })
    #expect(product.best?.market == .allianceMarket)
    #expect(product.best?.profit == alliance.profit)
  }

  @Test
  func singleProductCheckUsesThePlanWideScenarios() async throws {
    let plan = try await twoProductPlan(input: "Small Product 1 0 0")
    let product = try #require(PlannerProfitability(plan: plan).products.first)
    #expect(product.scenarios.count == PlannerTargetMarketSuggestion.scenarios(of: plan).compactMap(\.result).count)
    #expect(product.best?.profit == PlannerTargetMarketSuggestion.suggest(plan)?.profit)
    #expect(product.verdict == .profitable)
  }

  @Test
  func recordingFixesTheSuggestionAndKeepsTheOwnersChoice() async throws {
    var plan = try await twoProductPlan()
    let small = try #require(plan.requests.first { $0.productName == "Small Product" })
    let large = try #require(plan.requests.first { $0.productName == "Large Product" })
    plan.productDecisions = [
      small.id: PlannerProductDecision(targetMarket: .mainHub, saleScenario: .immediateSale)
    ]
    let recorded = plan.applyingSuggestedSales()
    #expect(recorded.productDecisions?[small.id]?.saleScenario == .immediateSale)
    let suggestion = try #require(
      PlannerProfitability(plan: plan).products.first { $0.id == large.id }?.best
    )
    #expect(recorded.productDecisions?[large.id]?.targetMarket == suggestion.market)
    #expect(recorded.productDecisions?[large.id]?.saleScenario == suggestion.scenario)
    #expect(PlannerProfitability(plan: recorded).products.allSatisfy { !$0.isSuggestion })
  }

  @Test
  func aConfirmationCountsOnlyForTheSalesItWasGivenFor() async throws {
    let base = try await twoProductPlan()
    let small = try #require(base.requests.first { $0.productName == "Small Product" })
    func selling(atUnitPrice price: Double) -> IndustryPlanSnapshot {
      var plan = base
      plan.productDecisions = [
        small.id: PlannerProductDecision(
          targetMarket: .allianceMarket,
          allianceSale: PlannerAllianceSaleCalculator.calculate(
            plan: base,
            input: PlannerAllianceSaleInput(unitPrice: price),
            requestID: small.id
          )
        )
      ]
      return plan
    }
    let loss = selling(atUnitPrice: 1)
    let profitability = PlannerProfitability(plan: loss)
    #expect(profitability.verdict == .unprofitable)
    let key = profitability.confirmationKey(planID: loss.id)
    func isCleared(_ plan: IndustryPlanSnapshot) -> Bool {
      PlannerStepAccess(
        isInputReady: true,
        plan: plan,
        profitability: PlannerProfitability(plan: plan),
        confirmedKey: key
      ).isProfitabilityCleared
    }
    #expect(isCleared(loss))
    // Another loss asks again, a profitable sale needs no decision at all.
    let otherLoss = selling(atUnitPrice: 2)
    #expect(PlannerProfitability(plan: otherLoss).needsDecision)
    #expect(!isCleared(otherLoss))
    #expect(isCleared(base))
  }

  @Test
  func productionRowTakesThePriceOfTheChosenScenario() async throws {
    var plan = try await twoProductPlan()
    let small = try #require(plan.requests.first { $0.productName == "Small Product" })
    let listed = try #require(ProductionOverviewProjector.projection(for: small.id, in: {
      var labeled = plan
      labeled.productDecisions = [small.id: PlannerProductDecision(targetMarket: .mainHub)]
      return labeled
    }()))
    #expect(listed.brokerFeeIsApplicable)

    plan.productDecisions = [
      small.id: PlannerProductDecision(targetMarket: .mainHub, saleScenario: .immediateSale)
    ]
    let row = try #require(ProductionOverviewProjector.projection(for: small.id, in: plan))
    let quote = try #require(
      plan.immediateSale.quotes.first { $0.typeID == plan.productCosts(for: small.id)?.typeID }
    )
    #expect(row.suggestedSalePricePerUnit == quote.weightedUnitPrice)
    #expect(!row.brokerFeeIsApplicable)
    #expect(row.brokerFeeRate == nil)
    let profit = try #require(overviewCalculation(row, units: 1).projectedProfit)
    let outcome = try #require(
      PlannerProductEconomics.chosenOutcome(plan: plan, requestID: small.id)?.profit
    )
    #expect(abs(profit - outcome) < 1e-6)
  }

  @Test
  func productShareOfTheSubtotalAddsUpToThePlan() async throws {
    let plan = try await twoProductPlan()
    let shares = try #require(plan.productEconomics).compactMap(\.productionSubtotal)
    #expect(shares.count == 2)
    let total = try #require(plan.costBreakdown?.productionCostBeforeLogistics)
    #expect(abs(shares.reduce(0, +) - total) < 1e-6)
  }

  @Test
  func productionRowsAddUpToTheChosenSaleOfEachProduct() async throws {
    var plan = try await twoProductPlan()
    let small = try #require(plan.requests.first { $0.productName == "Small Product" })
    let large = try #require(plan.requests.first { $0.productName == "Large Product" })
    let alliance = PlannerAllianceSaleCalculator.calculate(
      plan: plan,
      input: PlannerAllianceSaleInput(unitPrice: 1000, feeRate: 0.02),
      requestID: large.id
    )
    plan.productDecisions = [
      small.id: PlannerProductDecision(targetMarket: .mainHub),
      large.id: PlannerProductDecision(targetMarket: .allianceMarket, allianceSale: alliance),
    ]

    let hubRow = try #require(ProductionOverviewProjector.projection(for: small.id, in: plan))
    let hubProfit = try #require(overviewCalculation(hubRow, units: 1).projectedProfit)
    let hubOutcome = try #require(
      PlannerProductEconomics.chosenOutcome(plan: plan, requestID: small.id)?.profit
    )
    #expect(abs(hubProfit - hubOutcome) < 1e-6)

    let allianceRow = try #require(ProductionOverviewProjector.projection(for: large.id, in: plan))
    let allianceProfit = try #require(overviewCalculation(allianceRow, units: 1).projectedProfit)
    #expect(abs(hubProfit + allianceProfit - (hubOutcome + (alliance.profit ?? 0))) < 1e-6)
  }

  @Test
  func productionRowWithoutASaleKeepsItsCostsButHasNoPrice() async throws {
    var plan = try await twoProductPlan()
    let small = try #require(plan.requests.first { $0.productName == "Small Product" })
    let large = try #require(plan.requests.first { $0.productName == "Large Product" })
    plan.productDecisions = [large.id: PlannerProductDecision(targetMarket: .allianceMarket)]

    for requestID in [small.id, large.id] {
      let row = try #require(ProductionOverviewProjector.projection(for: requestID, in: plan))
      #expect(row.suggestedSalePricePerUnit == nil)
      #expect(row.materialCost != nil)
      #expect(overviewCalculation(row, units: 1).projectedProfit == nil)
    }
    let allianceRow = try #require(ProductionOverviewProjector.projection(for: large.id, in: plan))
    #expect(!allianceRow.brokerFeeIsApplicable)
  }

  @Test
  func singleProductWithoutTargetMarketKeepsTheMainHubSuggestion() async throws {
    var plan = try await twoProductPlan(input: "Small Product 1 0 0")
    let request = try #require(plan.requests.first)
    let row = try #require(ProductionOverviewProjector.projection(for: request.id, in: plan))
    #expect(row.suggestedSalePricePerUnit != nil)

    // Choosing the alliance market without a price must not borrow that price.
    plan.targetMarket = .allianceMarket
    let alliance = try #require(ProductionOverviewProjector.projection(for: request.id, in: plan))
    #expect(alliance.suggestedSalePricePerUnit == nil)
  }

  @Test
  func fullySoldUnitsFollowThePartialAllianceSale() {
    func projection(saleUnits: Int64?) -> ProductionOverviewRequestProjection {
      ProductionOverviewRequestProjection(
        materialCost: nil,
        installationCost: nil,
        logisticsCost: nil,
        salesTaxRate: nil,
        brokerFeeRate: nil,
        suggestedSalePricePerUnit: nil,
        saleUnits: saleUnits
      )
    }
    #expect(projection(saleUnits: 4).fullySoldUnits(of: 10) == 4)
    #expect(projection(saleUnits: nil).fullySoldUnits(of: 10) == 10)
    #expect(projection(saleUnits: 20).fullySoldUnits(of: 10) == 10)
  }

  @Test
  func stockValueFallsBackToBothHubsThenToTheProductionChain() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let component = BlueprintDefinition(
      blueprintTypeID: 902,
      productTypeID: 92,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 93, quantity: 1)],
        products: [BlueprintProduct(typeID: 92, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let product = BlueprintDefinition(
      blueprintTypeID: 901,
      productTypeID: 91,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 92, quantity: 10)],
        products: [BlueprintProduct(typeID: 91, quantity: 1, probability: nil)]
      ),
      source: source
    )
    func order(_ id: Int64, _ typeID: Int64, _ location: Int64, _ price: Double, _ volume: Int64)
      -> MarketOrder
    {
      MarketOrder(
        id: id,
        typeID: typeID,
        locationID: location,
        systemID: EVEConstants.jitaSystemID,
        side: .sell,
        price: price,
        volumeRemaining: volume,
        minimumVolume: 1,
        issued: .now
      )
    }
    let homeLocationID: Int64 = 60_008_494
    let home = TradingLocationConfiguration(
      location: ProcurementLocation(
        id: "home-fixture",
        name: "Home Fixture",
        locationID: homeLocationID,
        kind: .npcTradeHub,
        solarSystemID: EVEConstants.jitaSystemID,
        regionID: EVEConstants.theForgeRegionID
      )
    )
    func snapshot(_ location: Int64, _ orders: [MarketOrder]) -> MarketOrderSnapshot {
      MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: location,
        capturedAt: .now,
        state: .fresh,
        ordersByType: Dictionary(grouping: orders, by: \.typeID),
        source: source
      )
    }
    func run(homeVolume: Int64?, rawPrice: Double?) async throws -> IndustryPlanSnapshot {
      var mainOrders = [order(1, 92, EVEConstants.jitaIV4StationID, 100, 6)]
      if let rawPrice {
        mainOrders.append(order(2, 93, EVEConstants.jitaIV4StationID, rawPrice, 100))
      }
      // Without a basis the manufacturing profile supplies the chain's facility.
      let basis = homeVolume.map { _ in
        ProductionBasis(
          tradingLocations: [home],
          homeTradingLocationID: home.id
        )
      }
      return try await IndustryPlanner().plan(
        input: "Stock Product 1 0 0",
        context: IndustryPlanningContext(
          manufacturingProfile: ManufacturingProfile(),
          productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
          catalog: FixtureCatalog(
            names: [91: "Stock Product", 92: "Stock Component", 93: "Stock Raw"],
            definitions: [91: product, 92: component]
          ),
          market: snapshot(EVEConstants.jitaIV4StationID, mainOrders),
          homeMarket: homeVolume.map {
            snapshot(homeLocationID, [order(3, 92, homeLocationID, 50, $0)])
          },
          adjustedPrices: [
            92: AdjustedPrice(typeID: 92, adjustedPrice: 5, averagePrice: 5),
            93: AdjustedPrice(typeID: 93, adjustedPrice: 1, averagePrice: 1),
          ],
          systemIndices: [
            IndustrySystemIndex(
              solarSystemID: EVEConstants.jitaSystemID,
              activity: .manufacturing,
              costIndex: 0
            )
          ],
          availableStock: [92: 10],
          procurementPreferences: [
            92: MaterialProcurementPreference(
              supplyMode: .warehouse,
              purchaseLocation: .jita
            )
          ],
          sdeBuild: 1
        )
      )
    }

    let combined = try await run(homeVolume: 4, rawPrice: nil)
    let hubs = try #require(combined.materials.first { $0.typeID == 92 })
    #expect(hubs.fromStock == 10)
    #expect(hubs.toBuy == 0)
    // The cheaper Home Hub fills 4 units at 50, the Main Hub 6 at 100.
    #expect(combined.costBreakdown?.stockMaterialCost == 800)
    #expect(combined.materialValuationSources?[92] == .combinedHubs)

    let unavailable = try await run(homeVolume: 1, rawPrice: nil)
    #expect(unavailable.materialCost == nil)
    #expect(unavailable.materialValuationSources == nil)
    #expect(unavailable.warnings.contains { $0.code == "market.insufficient-depth" })

    let chain = try await run(homeVolume: nil, rawPrice: 20)
    #expect(chain.materialValuationSources?[92] == .productionChain)
    #expect((chain.costBreakdown?.stockMaterialCost ?? 0) > 0)
  }

  @Test
  func stockDoesNotChangeTheCostOfTheOrder() async throws {
    let preference = MaterialProcurementPreference(
      supplyMode: .produce,
      purchaseLocation: .jita,
      usesAvailableStockFirst: true
    )
    let withoutStock = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: intermediateChoiceContext(preference: preference)
    )
    let reference = try #require(withoutStock.costBreakdown?.totalProductionCost)
    for stock in [Int64(1), 2] {
      var context = intermediateChoiceContext(
        preference: preference,
        availableStock: stock
      )
      context.stockReferenceProductionCost = reference
      let plan = try await IndustryPlanner().plan(
        input: "Choice Product 1 0 0",
        context: context
      )
      let total = try #require(plan.costBreakdown?.totalProductionCost)
      #expect(abs(total - reference) < 1e-6)
      #expect(plan.materialValuationSources?[82] == .planWithoutStock)
      let stockValue = try #require(plan.warehouseConsumptionValue)
      #expect(abs((plan.costBreakdown?.stockMaterialCost ?? -1) - stockValue) < 1e-6)
      let request = try #require(plan.requests.first)
      let projected = try #require(
        ProductionOverviewProjector.projection(for: request.id, in: plan)?.materialCost
      )
      #expect(abs(projected - (plan.materialCost ?? -1)) < 1e-6)
    }
    // A reference below the remaining costs never makes the stock negative.
    var low = intermediateChoiceContext(preference: preference, availableStock: 1)
    low.stockReferenceProductionCost = 0
    let floored = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: low
    )
    #expect(floored.costBreakdown?.stockMaterialCost == 0)
  }

  @Test
  func stockCountsAtTheCheaperOfMarketAndProductionChain() async throws {
    // The market offers enough at 10 and 20; building costs 4 units of raw.
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: intermediateChoiceContext(
        preference: MaterialProcurementPreference(
          supplyMode: .warehouse,
          purchaseLocation: .jita
        ),
        availableStock: 2
      )
    )
    let material = try #require(plan.materials.first { $0.typeID == 82 })
    #expect(material.fromStock == 2)
    let market = try #require(material.replacementQuote?.weightedUnitPrice)
    let stockValue = try #require(material.warehouseConsumptionValue)
    #expect(plan.materialValuationSources?[82] == .productionChain)
    #expect(plan.warehouseMarketValue == market * 2)
    #expect(stockValue < market * 2)
    #expect(plan.costBreakdown?.stockMaterialCost == stockValue)
  }

  @Test
  func stockFirstValuesThinIntermediatesThroughTheProductionChain()
    async throws
  {
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: intermediateChoiceContext(
        preference: MaterialProcurementPreference(
          supplyMode: .produce,
          purchaseLocation: .jita,
          usesAvailableStockFirst: true
        ),
        availableStock: 1,
        intermediateSecondDepth: 0
      )
    )
    let intermediate = try #require(plan.materials.first { $0.typeID == 82 })
    #expect(intermediate.stockQuote?.total == 10)
    #expect(intermediate.replacementQuote?.quantity == 2)
    #expect(plan.materialValuationSources?[82] == .productionChain)
    #expect(plan.materialCost != nil)
    #expect(plan.costBreakdown?.stockMaterialCost != nil)
    #expect(plan.costBreakdown?.purchasedMaterialCost == 8)
  }

  @Test
  func appliesProductSpecificEfficienciesToRecursiveManufacturingSteps()
    async throws
  {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: .jita
      ),
      productionEfficiencies: [
        81: IndustryProductionEfficiency(
          materialEfficiency: 5,
          timeEfficiency: 10
        ),
        82: IndustryProductionEfficiency(
          materialEfficiency: 7,
          timeEfficiency: 14
        ),
      ]
    )

    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )

    let root = try #require(
      plan.nodes.first { $0.typeID == 81 && $0.action == .produce }
    )
    let intermediate = try #require(
      plan.nodes.first { $0.typeID == 82 && $0.action == .produce }
    )
    #expect(root.materialEfficiency == 5)
    #expect(root.timeEfficiency == 10)
    #expect(intermediate.materialEfficiency == 7)
    #expect(intermediate.timeEfficiency == 14)
    #expect(plan.jobs.first { $0.typeID == 82 }?.materialEfficiency == 7)
    #expect(plan.jobs.first { $0.typeID == 82 }?.timeEfficiency == 14)
  }

  @Test
  func rejectsInvalidProductSpecificEfficiency() async throws {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: .jita
      ),
      productionEfficiencies: [
        82: IndustryProductionEfficiency(
          materialEfficiency: 11,
          timeEfficiency: 20
        )
      ]
    )

    await #expect(
      throws: IndustryPlannerError.invalidProductionEfficiency(typeID: 82)
    ) {
      try await IndustryPlanner().plan(
        input: "Choice Product 1 0 0",
        context: context
      )
    }
  }

  @Test
  func productionTreeProjectsFullPartialAndMissingWarehouseCoverage()
    async throws
  {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: .jita
      )
    )
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )
    let locationID: Int64 = 1_000_000_000_101
    let warehouse = AssetWarehouse(
      inventories: [
        AssetOwnerInventory(
          ownerID: 7,
          ownerName: "Builder",
          assets: Sourced(
            state: .fresh,
            value: AssetSnapshot(
              characterID: 7,
              state: .fresh,
              items: [
                AssetItem(
                  id: 7001,
                  typeID: 83,
                  quantity: 4,
                  locationID: locationID,
                  locationKind: .structure,
                  locationFlag: "Hangar",
                  singleton: false
                ),
                AssetItem(
                  id: 7002,
                  typeID: 82,
                  quantity: 2,
                  locationID: locationID,
                  locationKind: .structure,
                  locationFlag: "Hangar",
                  singleton: false
                ),
              ],
              resolvedLocationNames: [locationID: "Production"]
            ),
            source: SourceIdentity(provider: "ESI", version: "fixture")
          )
        )
      ]
    )
    let tree = ManufacturingProductionTreeProjector.project(
      targetQuantity: 1,
      mainHub: .jita,
      referencePlan: plan,
      selectedPlan: plan,
      warehouse: warehouse,
      warehouseHasSnapshot: true,
      protectedQuantities: [82: 1],
      reservedQuantities: [:],
      preferences: [:],
      blueprintPortfolio: BlueprintPortfolio(
        inventories: [
          OwnedBlueprintInventory(
            ownerID: 7,
            ownerName: "Builder",
            blueprints: Sourced(
              state: .fresh,
              value: [
                OwnedBlueprintInstance(
                  id: 8_002,
                  blueprintTypeID: 802,
                  locationID: locationID,
                  quantity: -2,
                  runs: 1,
                  materialEfficiency: 10,
                  timeEfficiency: 20,
                  source: SourceIdentity(
                    provider: "ESI",
                    version: "fixture"
                  )
                ),
                OwnedBlueprintInstance(
                  id: 8_004,
                  blueprintTypeID: 802,
                  locationID: locationID,
                  quantity: -2,
                  runs: 1,
                  materialEfficiency: 10,
                  timeEfficiency: 20,
                  source: SourceIdentity(
                    provider: "ESI",
                    version: "fixture"
                  )
                ),
                OwnedBlueprintInstance(
                  id: 8_005,
                  blueprintTypeID: 802,
                  locationID: locationID + 2,
                  quantity: -2,
                  runs: 10,
                  materialEfficiency: 10,
                  timeEfficiency: 20,
                  source: SourceIdentity(
                    provider: "ESI",
                    version: "fixture"
                  )
                ),
                OwnedBlueprintInstance(
                  id: 8_003,
                  blueprintTypeID: 802,
                  locationID: locationID + 1,
                  quantity: -1,
                  runs: 0,
                  materialEfficiency: 8,
                  timeEfficiency: 16,
                  source: SourceIdentity(
                    provider: "ESI",
                    version: "fixture"
                  )
                ),
              ],
              source: SourceIdentity(provider: "ESI", version: "fixture")
            )
          )
        ]
      ),
      blueprintNames: [801: "Product Blueprint", 802: "Component Blueprint"],
      blueprintContractOffers: [:],
      publicContractCoverageComplete: false,
      inventionDefinitions: [:],
      productionScope: ProductionWarehouseScope(
        locations: [
          ProductionWarehouseLocation(
            locationID: locationID,
            structureName: "Unconfigured structure",
            solarSystemID: 30_000_001,
            solarSystemName: "Test",
            activities: [.manufacturing]
          ),
          ProductionWarehouseLocation(
            locationID: locationID + 2,
            structureName: "Other Production",
            solarSystemID: 30_000_001,
            solarSystemName: "Test",
            activities: [.manufacturing]
          ),
          ProductionWarehouseLocation(
            locationID: locationID + 1,
            structureName: "Research",
            solarSystemID: 30_000_001,
            solarSystemName: "Test",
            activities: [.materialResearch, .timeResearch]
          ),
        ]
      )
    )
    let raw = try #require(tree.nodes.first { $0.typeID == 83 })
    let root = try #require(tree.nodes.first { $0.typeID == 81 })
    let intermediate = try #require(
      tree.nodes.first { $0.typeID == 82 && $0.action == .produce }
    )

    #expect(raw.totalRequiredQuantity == 8)
    #expect(raw.usableWarehouseQuantity == 4)
    #expect(raw.stockCoverage == .partial)
    #expect(root.blueprint?.recommendation == .manualExternalBPC)
    #expect(
      tree.warnings.contains {
        $0.code == "production-tree.public-contract-coverage-incomplete"
      }
    )
    #expect(intermediate.totalRequiredQuantity == 2)
    #expect(intermediate.factualWarehouseQuantity == 2)
    #expect(intermediate.protectedWarehouseQuantity == 1)
    #expect(intermediate.usableWarehouseQuantity == 1)
    #expect(intermediate.stockCoverage == .partial)
    #expect(intermediate.sourceCategory == "Material")
    #expect(intermediate.sourceGroup == "Construction Components")
    #expect(intermediate.sourceTechLevel == 2)
    #expect(intermediate.blueprint?.recommendation == .useOwnedBPC)
    #expect(intermediate.blueprint?.exactLocationBPCCount == 2)
    #expect(intermediate.blueprint?.exactLocationBPCRuns == 2)
    #expect(intermediate.blueprint?.exactLocationBPCRequiredCount == 2)
    let bpcQuality = try #require(
      intermediate.blueprint?.exactLocationEfficiencyOptions.first {
        $0.kind == .copy
      }
    )
    #expect(bpcQuality.materialEfficiency == 10)
    #expect(bpcQuality.timeEfficiency == 20)
    #expect(bpcQuality.availableRuns == 2)
    #expect(bpcQuality.instanceCount == 2)
    #expect(bpcQuality.ownerNames == ["Builder"])
    let repeatedAssessment = try #require(intermediate.blueprint)
    let supplyPlans = BlueprintSupplyPlanner.plans(
      referencePlan: plan,
      assessments: tree.nodes.compactMap(\.blueprint) + [repeatedAssessment],
      actions: [802: .useOwnedBPC],
      manualCosts: [:],
      preferredEfficiencies: [:],
      planID: UUID(),
      existingReservations: []
    )
    let concreteBPCSupply = try #require(supplyPlans[802])
    #expect(concreteBPCSupply.manufacturingJobs.count == 2)
    #expect(concreteBPCSupply.manufacturingJobs.map(\.runs) == [1, 1])
    #expect(concreteBPCSupply.reservations.count == 2)
    #expect(intermediate.blueprint?.otherLocationCount == 2)
    #expect(intermediate.blueprint?.otherLocationBPCCount == 1)
    #expect(intermediate.blueprint?.otherLocationBPOCount == 1)
    #expect(intermediate.blueprint?.researchLocationBPOCount == 1)
    #expect(
      intermediate.blueprint?.availableActions.contains(.buyContractBPC) == false
    )
    let transferPlan = try #require(
      BlueprintSupplyPlanner.plans(
        referencePlan: plan,
        assessments: tree.nodes.compactMap(\.blueprint),
        actions: [802: .useOwnedBPO],
        manualCosts: [802: 0],
        preferredEfficiencies: [:],
        planID: UUID(),
        existingReservations: [],
        preferredSources: [802: [.ownedBPO(itemID: 8_003)]]
      )[802]
    )
    let transfer = try #require(transferPlan.transfers.first)
    #expect(transfer.originLocationID == locationID + 1)
    #expect(transfer.destinationLocationID == locationID)
    #expect(transfer.isResolved)
  }

  @Test
  func requestedRootStaysABlueprintStepDespiteBuyPreference() async throws {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: .jita
      )
    )
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )
    let rootTypeID = try #require(
      plan.nodes.first { $0.action == .produce && $0.blueprintTypeID == 801 }
    ).typeID
    // The planner's market-type preferences default every type without a
    // make-or-buy recommendation to "buy", including the requested product.
    let tree = ManufacturingProductionTreeProjector.project(
      targetQuantity: 1,
      mainHub: .jita,
      referencePlan: plan,
      selectedPlan: plan,
      warehouse: AssetWarehouse(inventories: []),
      warehouseHasSnapshot: false,
      protectedQuantities: [:],
      reservedQuantities: [:],
      preferences: [
        rootTypeID: MaterialProcurementPreference(
          supplyMode: .buy,
          purchaseLocation: .jita
        )
      ],
      blueprintPortfolio: BlueprintPortfolio(inventories: []),
      blueprintNames: [801: "Product Blueprint", 802: "Component Blueprint"],
      blueprintContractOffers: [:],
      publicContractCoverageComplete: true,
      inventionDefinitions: [:],
      productionScope: ProductionWarehouseScope(locations: [])
    )
    let root = try #require(tree.nodes.first { tree.rootIDs.contains($0.id) })
    #expect(root.selectedSupplyMode == .produce)
    #expect(root.blueprint?.blueprintTypeID == 801)
  }

  @Test
  func marketOriginalIsSeparateFromContractsAndNeverBecomesMarketCopy()
    async throws
  {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: .jita
      )
    )
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )
    let marketSource = SourceIdentity(
      provider: "ESI market",
      version: "fixture"
    )
    let order = MarketOrder(
      id: 44_002,
      typeID: 802,
      locationID: EVEConstants.jitaIV4StationID,
      systemID: EVEConstants.jitaSystemID,
      side: .sell,
      price: 12_500_000,
      volumeRemaining: 1,
      minimumVolume: 1,
      issued: .now
    )
    let tree = ManufacturingProductionTreeProjector.project(
      targetQuantity: 1,
      mainHub: .jita,
      referencePlan: plan,
      selectedPlan: plan,
      warehouse: AssetWarehouse(inventories: []),
      warehouseHasSnapshot: false,
      protectedQuantities: [:],
      reservedQuantities: [:],
      preferences: [:],
      blueprintPortfolio: BlueprintPortfolio(inventories: []),
      blueprintNames: [801: "Product Blueprint", 802: "Component Blueprint"],
      blueprintContractOffers: [:],
      blueprintMarketOrders: [802: [order]],
      blueprintMarketSource: marketSource,
      blueprintMarketState: .fresh,
      publicContractCoverageComplete: true,
      inventionDefinitions: [:],
      productionScope: ProductionWarehouseScope(locations: [])
    )
    let assessment = try #require(
      tree.nodes.first { $0.blueprint?.blueprintTypeID == 802 }?.blueprint
    )

    #expect(assessment.availableActions.contains(.buyMarketBPO))
    #expect(!assessment.availableActions.contains(.buyContractBPO))
    #expect(!assessment.availableActions.contains(.buyContractBPC))
    #expect(assessment.marketBPOOptions.map(\.orderID) == [44_002])

    let supply = try #require(
      BlueprintSupplyPlanner.plans(
        referencePlan: plan,
        assessments: tree.nodes.compactMap(\.blueprint),
        actions: [802: .buyMarketBPO],
        manualCosts: [802: 250_000],
        preferredEfficiencies: [:],
        planID: UUID(),
        existingReservations: []
      )[802]
    )
    let job = try #require(supply.manufacturingJobs.first)
    #expect(job.allocation.source == .marketBPO(orderID: 44_002))
    #expect(job.allocation.provenance == .marketOriginal)
    #expect(job.allocation.availableRuns == nil)
    #expect(supply.capitalPurchaseCost == 12_500_000)
    #expect(supply.batchAllocationCost == 250_000)
    #expect(supply.reservations.isEmpty)
  }

  @Test
  func contractOriginalWithoutRunsFieldIsOfferedAsContractBPO() async throws {
    // ESI sends an original without copy flag and runs but with ME/TE; the
    // Planner must see it as a Contract BPO, not as a copy (29.11.2026).
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: .jita
      )
    )
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )
    let original = PublicContractSearchResult(
      contractID: 55_001,
      recordID: 55_002,
      regionID: 10_000_002,
      regionName: "The Forge",
      contractType: "item_exchange",
      price: 34_000_000,
      dateIssued: Date(timeIntervalSince1970: 1_800_000_000),
      dateExpired: Date(timeIntervalSince1970: 1_900_000_000),
      startLocationID: EVEConstants.jitaIV4StationID,
      typeID: 802,
      isIncluded: true,
      quantity: 1,
      isBlueprintCopy: nil,
      materialEfficiency: 10,
      timeEfficiency: 20,
      runs: nil,
      offeredLineCount: 1,
      requestedLineCount: 0
    )
    let tree = ManufacturingProductionTreeProjector.project(
      targetQuantity: 1,
      mainHub: .jita,
      referencePlan: plan,
      selectedPlan: plan,
      warehouse: AssetWarehouse(inventories: []),
      warehouseHasSnapshot: false,
      protectedQuantities: [:],
      reservedQuantities: [:],
      preferences: [:],
      blueprintPortfolio: BlueprintPortfolio(inventories: []),
      blueprintNames: [801: "Product Blueprint", 802: "Component Blueprint"],
      blueprintContractOffers: [802: [original]],
      publicContractCoverageComplete: true,
      inventionDefinitions: [:],
      productionScope: ProductionWarehouseScope(locations: [])
    )
    let assessment = try #require(
      tree.nodes.first { $0.blueprint?.blueprintTypeID == 802 }?.blueprint
    )
    #expect(assessment.attributableBPOContractCount == 1)
    #expect(assessment.attributableBPCContractCount == 0)
    #expect(assessment.attributableContractOptions.map(\.kind) == [.original])
    #expect(assessment.availableActions.contains(.buyContractBPO))
    #expect(assessment.recommendation == .buyContractBPO)

    let supply = try #require(
      BlueprintSupplyPlanner.plans(
        referencePlan: plan,
        assessments: tree.nodes.compactMap(\.blueprint),
        actions: [802: .buyContractBPO],
        manualCosts: [:],
        preferredEfficiencies: [:],
        planID: UUID(),
        existingReservations: []
      )[802]
    )
    #expect(supply.capitalPurchaseCost == 34_000_000)
    // Without BPC Contracts the bought BPO counts once at its full price.
    let allocation = try #require(
      ProductionTreeBlueprintCostProjector.allocations(for: [
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 802,
          productName: "Component",
          action: .buyContractBPO,
          usedRuns: 1,
          contractOptions: assessment.attributableContractOptions,
          contractBPOPrice: supply.capitalPurchaseCost
        )
      ])[802]
    )
    #expect(allocation.amount == 34_000_000)
    #expect(
      allocation.source
        == ProductionTreeBlueprintCostProjector.purchasedContractBPOFullPriceSource)
  }

  @Test
  func productionTreeOffersRetainedBPOInsideContainerAtExactLocation()
    async throws
  {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: .jita
      )
    )
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: context
    )
    let locationID: Int64 = 1_000_000_000_101
    let containerID: Int64 = 9_001
    let blueprintItemID: Int64 = 9_002
    let warehouse = AssetWarehouse(
      inventories: [
        AssetOwnerInventory(
          ownerID: 7,
          ownerName: "Builder",
          assets: Sourced(
            state: .fresh,
            value: AssetSnapshot(
              characterID: 7,
              state: .fresh,
              items: [
                AssetItem(
                  id: containerID,
                  typeID: 1_000,
                  quantity: 1,
                  locationID: locationID,
                  locationKind: .structure,
                  locationFlag: "Hangar",
                  singleton: true
                ),
                AssetItem(
                  id: blueprintItemID,
                  typeID: 802,
                  quantity: -1,
                  locationID: containerID,
                  locationKind: .item,
                  locationFlag: "Unlocked",
                  singleton: true
                ),
              ],
              resolvedLocationNames: [locationID: "Production"]
            ),
            source: SourceIdentity(provider: "ESI", version: "fixture")
          )
        )
      ]
    )
    let tree = ManufacturingProductionTreeProjector.project(
      targetQuantity: 1,
      mainHub: .jita,
      referencePlan: plan,
      selectedPlan: plan,
      warehouse: warehouse,
      warehouseHasSnapshot: true,
      protectedQuantities: [:],
      reservedQuantities: [:],
      preferences: [:],
      blueprintPortfolio: BlueprintPortfolio(
        inventories: [
          OwnedBlueprintInventory(
            ownerID: 7,
            ownerName: "Builder",
            blueprints: Sourced(
              state: .stale,
              value: [
                OwnedBlueprintInstance(
                  id: blueprintItemID,
                  blueprintTypeID: 802,
                  locationID: containerID,
                  quantity: -1,
                  runs: -1,
                  materialEfficiency: 10,
                  timeEfficiency: 20,
                  source: SourceIdentity(
                    provider: "ESI",
                    version: "retained-fixture"
                  )
                )
              ],
              source: SourceIdentity(
                provider: "ESI",
                version: "retained-fixture"
              ),
              diagnostics: ["latest-refresh-state:unavailable"]
            )
          )
        ]
      ),
      blueprintNames: [801: "Product Blueprint", 802: "Component Blueprint"],
      blueprintContractOffers: [:],
      publicContractCoverageComplete: false,
      inventionDefinitions: [:],
      productionScope: ProductionWarehouseScope(
        locations: [
          ProductionWarehouseLocation(
            locationID: locationID,
            structureName: "Unconfigured structure",
            solarSystemID: 30_000_001,
            solarSystemName: "Test",
            activities: [.manufacturing]
          )
        ]
      )
    )
    let intermediate = try #require(
      tree.nodes.first { $0.typeID == 82 && $0.action == .produce }
    )
    let assessment = try #require(intermediate.blueprint)

    #expect(assessment.recommendation == .useOwnedBPO)
    #expect(assessment.availableActions.contains(.useOwnedBPO))
    #expect(assessment.exactLocationBPOCount == 1)
    #expect(assessment.exactLocationBPOSourceStates == [.stale])
    #expect(assessment.inventoryIsComplete == false)
  }

  // MARK: Purchase locations (owner decision 30.10.2026)

  private func purchaseSnapshot(
    _ location: ProcurementLocation,
    orders: [(price: Double, volume: Int64)],
    typeID: Int64 = 62
  ) -> MarketOrderSnapshot {
    let locationID = location.locationID ?? 0
    return MarketOrderSnapshot(
      id: UUID(),
      regionID: location.regionID ?? 0,
      locationID: locationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [
        typeID: orders.enumerated().map { index, order in
          MarketOrder(
            id: locationID + Int64(index),
            typeID: typeID,
            locationID: locationID,
            systemID: location.solarSystemID ?? 0,
            side: .sell,
            price: order.price,
            volumeRemaining: order.volume,
            minimumVolume: 1,
            issued: .now
          )
        }
      ],
      source: SourceIdentity(provider: "fixture", version: "1")
    )
  }

  private func purchaseBook(
    _ sources: [(
      location: ProcurementLocation,
      orders: [(price: Double, volume: Int64)],
      transport: PlannerPurchaseBook.Transport
    )],
    volume: Double = 1
  ) -> PlannerPurchaseBook {
    PlannerPurchaseBook(
      sources: sources.map {
        PlannerPurchaseBook.Source(
          location: $0.location,
          book: PreparedMarketOrderBook(
            snapshot: purchaseSnapshot($0.location, orders: $0.orders)
          ),
          route: nil,
          transport: $0.transport
        )
      },
      fallbackSnapshot: purchaseSnapshot(.jita, orders: []),
      packagedVolumes: [62: volume]
    )
  }

  @Test
  func purchaseBookBuysAtTheCheapestLocationAndSplitsOnDepth() throws {
    let book = purchaseBook([
      (.jita, [(10, 100)], .free),
      (.amarr, [(8, 30), (12, 100)], .free),
    ])
    let quote = book.quote(typeID: 62, quantity: 50, scenario: .materialBuy)
    #expect(quote.isComplete)
    #expect(quote.total == 440)
    let allocations = book.allocations(typeID: 62, quantity: 50)
    #expect(allocations.map(\.location) == [.jita, .amarr])
    #expect(allocations.map(\.quantity) == [20, 30])
  }

  @Test
  func transportCanFlipTheCheapestPurchaseLocation() throws {
    let pricing = LogisticsContractPricing(
      iskPerCubicMeter: 5,
      maximumContractVolumeM3: 1_000,
      collateralRate: 0
    )
    let book = purchaseBook([
      (.jita, [(10, 100)], .contract(pricing)),
      (.amarr, [(12, 100)], .free),
    ])
    let allocations = book.allocations(typeID: 62, quantity: 10)
    #expect(allocations.map(\.location) == [.amarr])
    // The transport decides the location but is not part of the market price.
    #expect(allocations.first?.total == 120)
  }

  @Test
  func locationsWithoutARouteOrTooLargeItemsAreExcluded() throws {
    let warning = DomainWarning(
      code: "logistics.fixture",
      message: "No route.",
      severity: .blocking
    )
    let noRoute = purchaseBook([
      (.jita, [(1, 100)], .unavailable(warning)),
      (.amarr, [(50, 100)], .free),
    ])
    #expect(
      noRoute.allocations(typeID: 62, quantity: 1).map(\.location) == [.amarr]
    )
    #expect(
      noRoute.exclusionReason(source: noRoute.sources[0], typeID: 62)
        == "No route."
    )
    let tooLarge = purchaseBook(
      [
        (
          .jita,
          [(1, 100)],
          .contract(
            LogisticsContractPricing(
              iskPerCubicMeter: 0,
              maximumContractVolumeM3: 10
            )
          )
        ),
        (.amarr, [(50, 100)], .free),
      ],
      volume: 11
    )
    #expect(
      tooLarge.allocations(typeID: 62, quantity: 1).map(\.location) == [.amarr]
    )
  }

  @Test
  func noPurchaseLocationOrTooLittleDepthStaysMissing() throws {
    let empty = purchaseBook([])
    let none = empty.quote(typeID: 62, quantity: 1, scenario: .materialBuy)
    #expect(none.total == nil)
    #expect(none.warnings.map(\.code) == ["planner.no-purchase-location"])

    let shallow = purchaseBook([
      (.jita, [(1, 1)], .free),
      (.amarr, [(1, 1)], .free),
    ]).quote(typeID: 62, quantity: 5, scenario: .materialBuy)
    #expect(shallow.total == nil)
    #expect(shallow.filledQuantity == 2)
    #expect(shallow.warnings.map(\.code) == ["market.insufficient-depth"])
  }

  private func purchasePlan(
    markets: [PlannerPurchaseMarket]?,
    productionBasis: ProductionBasis? = nil
  ) async throws -> IndustryPlanSnapshot {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 601,
      productTypeID: 61,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 1,
        materials: [BlueprintMaterial(typeID: 62, quantity: 100)],
        products: [
          BlueprintProduct(typeID: 61, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    return try await IndustryPlanner().plan(
      input: "Purchase Product 1 0 0",
      context: IndustryPlanningContext(
        manufacturingProfile: ManufacturingProfile(),
        productionBasis: LogisticsTestSupport.withCourierEquivalent(productionBasis),
        catalog: FixtureCatalog(
          names: [61: "Purchase Product", 62: "Purchase Material"],
          definitions: [61: product],
          packagedVolumes: [61: 1, 62: 1]
        ),
        market: purchaseSnapshot(.jita, orders: [(10, 1_000)]),
        adjustedPrices: [
          62: AdjustedPrice(typeID: 62, adjustedPrice: 1, averagePrice: 1)
        ],
        systemIndices: [
          IndustrySystemIndex(
            solarSystemID: EVEConstants.jitaSystemID,
            activity: .manufacturing,
            costIndex: 0
          )
        ],
        purchaseMarkets: markets,
        sdeBuild: 1
      )
    )
  }

  @Test
  func plannerPricesMaterialsAcrossTheSelectedLocations() async throws {
    let legacy = try await purchasePlan(markets: nil)
    #expect(legacy.materials.first { $0.typeID == 62 }?.quote?.total == 1_000)
    #expect(legacy.materials.first { $0.typeID == 62 }?.purchaseAllocations == nil)

    let split = try await purchasePlan(
      markets: [
        PlannerPurchaseMarket(
          location: .jita,
          snapshot: purchaseSnapshot(.jita, orders: [(10, 1_000)]),
          leg: .mainToHome
        ),
        PlannerPurchaseMarket(
          location: .amarr,
          snapshot: purchaseSnapshot(.amarr, orders: [(5, 60)]),
          leg: nil
        ),
      ]
    )
    let material = try #require(split.materials.first { $0.typeID == 62 })
    #expect(material.quote?.total == 700)
    #expect(material.purchaseAllocations?.map(\.quantity) == [40, 60])

    let groups = EVEShoppingList.locationGroups(
      from: split.materials,
      refiningPlan: nil,
      refiningLocation: .jita,
      fallback: .jita
    )
    #expect(groups.map(\.location.name) == [
      ProcurementLocation.amarr.name, ProcurementLocation.jita.name,
    ])
    #expect(groups.map(\.export.text) == [
      "Purchase Material 60", "Purchase Material 40",
    ])
    #expect(groups.compactMap(\.shoppingList.purchaseTotal) == [300, 400])

    let none = try await purchasePlan(markets: [])
    let missing = try #require(none.materials.first { $0.typeID == 62 })
    #expect(missing.quote?.total == nil)
    #expect(none.costBreakdown?.materialCost == nil)
    #expect(none.warnings.contains { $0.code == "planner.no-purchase-location" })
  }

  @Test
  func comparisonMarketsCountWithTheirOwnTransportRoute() async throws {
    let compared = TradingLocationConfiguration(location: .amarr)
    let marketID = compared.id
    let amarrSystem = try #require(ProcurementLocation.amarr.solarSystemID)
    func plan(amarrRate: Double?) async throws -> IndustryPlanSnapshot {
      var basis = LogisticsTestSupport.withCourierEquivalent(
        ProductionBasis(
          logistics: LogisticsConfiguration(isEnabled: true, iskPerCubicMeter: 1)
        )
      )
      basis.tradingLocations.append(compared)
      basis.comparisonTradingLocationIDs = [marketID]
      // No further routes from the shared helper inside `purchasePlan`.
      basis.logistics.iskPerCubicMeter = nil
      if let amarrRate {
        basis.logistics.serviceRoutes.append(
          LogisticsTestSupport.courierRoute(
            rate: amarrRate,
            from: amarrSystem,
            "Amarr",
            to: LogisticsTestSupport.homeSystemID,
            "Home"
          )
        )
      }
      // As resolved by the runtime: no own Jump Freighter configured.
      basis.logistics.resolvedSelfJumps = [
        LogisticsSelfJumpEntry(
          key: .market(marketID),
          resolution: .unavailable(LogisticsSelfJumpWarning.disabled())
        )
      ]
      return try await purchasePlan(
        markets: [
          PlannerPurchaseMarket(
            location: .jita,
            snapshot: purchaseSnapshot(.jita, orders: [(10, 1_000)]),
            route: .hub(.mainToHome)
          ),
          PlannerPurchaseMarket(
            location: .amarr,
            snapshot: purchaseSnapshot(.amarr, orders: [(5, 1_000)]),
            route: .market(id: marketID)
          ),
        ],
        productionBasis: basis
      )
    }
    func locations(_ plan: IndustryPlanSnapshot) -> [String]? {
      plan.materials.first { $0.typeID == 62 }?.purchaseAllocations?.map(\.location.name)
    }
    // Without a service route or own Jump Freighter the market drops out
    // visibly instead of counting as free.
    let missing = try await plan(amarrRate: nil)
    #expect(locations(missing) == [ProcurementLocation.jita.name])
    let excluded = try #require(
      missing.warnings.first { $0.code == "planner.purchase-location-excluded" }
    )
    // The reason stays a whole sentence the app can translate.
    #expect(
      excluded.text?.arguments.last
        == LogisticsSelfJumpWarning.disabled().message
    )

    // The route's volume price decides: cheap enough, then too expensive.
    let cheap = try await plan(amarrRate: 1)
    #expect(locations(cheap) == [ProcurementLocation.amarr.name])
    #expect(!cheap.warnings.contains { $0.code == "planner.purchase-location-excluded" })
    let legs = cheap.costBreakdown?.logistics?.legs ?? []
    #expect(legs.contains { $0.origin == ProcurementLocation.amarr.name && $0.kind == .inboundMaterials })
    #expect(try await locations(plan(amarrRate: 100)) == [ProcurementLocation.jita.name])
  }

  @Test
  func purchaseLocationsAreTheHubsThenTheComparisonMarkets() throws {
    let main = TradingLocationConfiguration(location: .jita)
    let compared = TradingLocationConfiguration(location: .amarr)
    let samePlace = TradingLocationConfiguration(location: .jita)
    let unticked = TradingLocationConfiguration(location: .dodixie)
    var basis = ProductionBasis()
    basis.tradingLocations = [main, compared, samePlace, unticked]
    basis.mainTradingLocationID = main.id
    basis.homeTradingLocationID = nil
    basis.coalitionTradingLocationID = nil
    basis.comparisonTradingLocationIDs = [compared.id, samePlace.id]
    #expect(basis.plannerPurchaseLocations.map(\.id) == [main.id, compared.id])
    #expect(basis.comparisonPurchaseLocations.map(\.id) == [compared.id])
  }

  @Test
  func marketRoutesPriceExplicitlyAndOlderLogisticsStillLoad() throws {
    let id = UUID()
    let amarrSystem = try #require(ProcurementLocation.amarr.solarSystemID)
    var logistics = LogisticsConfiguration(isEnabled: true, iskPerCubicMeter: 900)
    logistics.resolvedHubSystems = LogisticsHubSystems(
      home: LogisticsTestSupport.homeSystemID,
      markets: [id: amarrSystem]
    )
    func pricing() -> LogisticsLegPricing {
      logistics.marketRoutePricing(marketID: id)
    }
    // The former Profile courier rate no longer prices anything (29.11.2026).
    guard case .unavailable(let warning) = pricing() else {
      Issue.record("A market without a service route or own jump must stay unavailable")
      return
    }
    #expect(warning.code == "logistics.self-jump-unresolved")
    logistics.serviceRoutes = [
      LogisticsTestSupport.courierRoute(
        rate: 900,
        from: amarrSystem,
        "Amarr",
        to: LogisticsTestSupport.homeSystemID,
        "Home"
      )
    ]
    guard case .contract(let contract) = pricing() else {
      Issue.record("A matching service route must price automatically")
      return
    }
    #expect(contract.candidates.first?.iskPerCubicMeter == 900)
    // A stored Profile courier follows the automatic rule.
    logistics.setMarketRoute(MarketTransportSetting(marketID: id, method: .profileCourier))
    guard case .contract = pricing() else {
      Issue.record("A former Profile courier route must use the service route")
      return
    }
    logistics.setMarketRoute(MarketTransportSetting(marketID: id, method: .selfJump))
    guard case .unavailable = pricing() else {
      Issue.record("Only the own Jump Freighter stays unavailable until it is resolved")
      return
    }
    #expect(logistics.marketRoutes?.count == 1)

    let decoded = try JSONDecoder().decode(
      LogisticsConfiguration.self,
      from: JSONEncoder().encode(logistics)
    )
    #expect(decoded == logistics)
    var object = try #require(
      JSONSerialization.jsonObject(with: JSONEncoder().encode(logistics)) as? [String: Any]
    )
    object.removeValue(forKey: "marketRoutes")
    let older = try JSONDecoder().decode(
      LogisticsConfiguration.self,
      from: JSONSerialization.data(withJSONObject: object)
    )
    #expect(older.marketRoutes == nil)
  }

  @Test
  func savedMaterialsWithoutAllocationsKeepTheirLocation() throws {
    let material = MaterialRequirement(
      typeID: 62,
      name: "Purchase Material",
      required: 5,
      fromStock: 0,
      toBuy: 5,
      toProduce: 0,
      quote: nil,
      procurement: MaterialProcurementPreference(
        supplyMode: .buy,
        purchaseLocation: .amarr
      )
    )
    let decoded = try JSONDecoder().decode(
      MaterialRequirement.self,
      from: JSONEncoder().encode(material)
    )
    #expect(decoded.purchaseAllocations == nil)
    let groups = EVEShoppingList.locationGroups(
      from: [decoded],
      refiningPlan: nil,
      refiningLocation: .jita,
      fallback: .jita
    )
    #expect(groups.map(\.location) == [.amarr])
    #expect(groups.first?.export.text == "Purchase Material 5")
  }

  // MARK: Blueprint runs of the finished plan (owner report 31.10.2026)

  private func requiredRuns(in plan: IndustryPlanSnapshot) -> Int {
    plan.nodes.filter { $0.blueprintTypeID == 802 && $0.action == .produce }
      .reduce(0) { $0 + ($1.runs ?? 0) }
  }

  private func supply(
    _ result: (assessment: ProductionTreeBlueprintAssessment, plan: IndustryPlanSnapshot),
    minimumRuns: [Int64: Int]
  ) throws -> BlueprintSupplyPlan {
    try #require(
      BlueprintSupplyPlanner.plans(
        referencePlan: result.plan,
        assessments: [result.assessment],
        actions: [:],
        manualCosts: [:],
        preferredEfficiencies: [:],
        planID: UUID(),
        existingReservations: [],
        minimumRuns: minimumRuns
      )[802]
    )
  }

  @Test
  func extraRunsUseTheFreeRunsOfTheSameBPC() async throws {
    let result = try await sourceRuleAssessment(owned: [(2, 1_000, true)])
    let required = requiredRuns(in: result.plan)
    let raised = try supply(result, minimumRuns: [802: required + 1])
    #expect(raised.requiredRuns == required + 1)
    #expect(raised.manufacturingJobs.map(\.runs) == [required + 1])
    #expect(raised.warnings.isEmpty)
  }

  @Test
  func extraRunsMoveOnToTheNextBPC() async throws {
    let required = requiredRuns(in: try await sourceRuleAssessment(owned: [(2, 1, true)]).plan)
    let result = try await sourceRuleAssessment(owned: [(2, required, true), (3, 5, true)])
    let raised = try supply(result, minimumRuns: [802: required + 1])
    #expect(raised.manufacturingJobs.reduce(0) { $0 + $1.runs } == required + 1)
    #expect(raised.manufacturingJobs.count == 2)
    #expect(raised.warnings.isEmpty)
  }

  @Test
  func aMinimumBelowTheDemandChangesNothing() async throws {
    let result = try await sourceRuleAssessment(owned: [(2, 1_000, true)])
    let required = requiredRuns(in: result.plan)
    #expect(try supply(result, minimumRuns: [802: 1]).requiredRuns == required)
    #expect(try supply(result, minimumRuns: [:]).requiredRuns == required)
  }

  @Test
  func theFinishedPlanReportsRunsBeyondItsReservation() async throws {
    let result = try await sourceRuleAssessment(owned: [(2, 1_000, true)])
    let reserved = try supply(result, minimumRuns: [:])

    var covered = result.plan
    covered.blueprintSupplyPlans = [reserved]
    #expect(BlueprintSupplyPlanner.uncoveredRuns(in: covered).isEmpty)

    var larger = try await IndustryPlanner().plan(
      input: "Choice Product 80 0 0",
      context: intermediateChoiceContext(
        preference: MaterialProcurementPreference(
          supplyMode: .produce,
          purchaseLocation: .jita
        )
      )
    )
    larger.blueprintSupplyPlans = [reserved]
    let demand = requiredRuns(in: larger)
    #expect(demand > reserved.requiredRuns)
    #expect(BlueprintSupplyPlanner.uncoveredRuns(in: larger) == [802: demand])
  }

  // MARK: Blueprint source order (owner decision 30.10.2026)

  private func sourceRuleAssessment(
    owned: [(id: Int64, runs: Int, atProduction: Bool)] = [],
    offers: [PublicContractSearchResult] = [],
    valuation: BlueprintMaterialValuation? = nil,
    reservations: [BlueprintRunReservation] = [],
    selectedInput: String? = nil,
    activity: BlueprintActivityDefinition.Kind = .manufacturing,
    ownedAtMainHub: Set<Int64> = []
  ) async throws -> (
    assessment: ProductionTreeBlueprintAssessment,
    plan: IndustryPlanSnapshot
  ) {
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 40 0 0",
      context: intermediateChoiceContext(
        preference: MaterialProcurementPreference(
          supplyMode: .produce,
          purchaseLocation: .jita
        ),
        intermediateActivity: activity
      )
    )
    let selectedPlan: IndustryPlanSnapshot
    if let selectedInput {
      selectedPlan = try await IndustryPlanner().plan(
        input: selectedInput,
        context: intermediateChoiceContext(
          preference: MaterialProcurementPreference(
            supplyMode: .produce,
            purchaseLocation: .jita
          )
        )
      )
    } else {
      selectedPlan = plan
    }
    let production: Int64 = 1_000_000_000_101
    let source = SourceIdentity(provider: "ESI", version: "fixture")
    let tree = ManufacturingProductionTreeProjector.project(
      targetQuantity: 40,
      mainHub: .jita,
      referencePlan: plan,
      selectedPlan: selectedPlan,
      warehouse: AssetWarehouse(inventories: []),
      warehouseHasSnapshot: true,
      protectedQuantities: [:],
      reservedQuantities: [:],
      preferences: [:],
      blueprintPortfolio: BlueprintPortfolio(
        inventories: [
          OwnedBlueprintInventory(
            ownerID: 7,
            ownerName: "Builder",
            blueprints: Sourced(
              state: .fresh,
              value: owned.map {
                OwnedBlueprintInstance(
                  id: $0.id,
                  blueprintTypeID: 802,
                  locationID: ownedAtMainHub.contains($0.id)
                    ? EVEConstants.jitaIV4StationID
                    : $0.atProduction ? production : production + 1,
                  quantity: $0.runs < 0 ? -1 : -2,
                  runs: $0.runs,
                  materialEfficiency: 5,
                  timeEfficiency: 10,
                  source: source
                )
              },
              source: source
            )
          )
        ]
      ),
      blueprintNames: [801: "Product Blueprint", 802: "Component Blueprint"],
      blueprintContractOffers: [802: offers],
      publicContractCoverageComplete: true,
      inventionDefinitions: [:],
      productionScope: ProductionWarehouseScope(
        locations: [
          ProductionWarehouseLocation(
            locationID: production,
            structureName: "Production",
            solarSystemID: 30_000_001,
            solarSystemName: "Test",
            activities: activity == .reaction ? [.reaction] : [.manufacturing]
          )
        ]
      ),
      blueprintMaterialValuations: valuation.map { [802: $0] } ?? [:],
      blueprintRunReservations: reservations
    )
    let node = try #require(
      tree.nodes.first { $0.typeID == 82 && $0.action == .produce }
    )
    return (try #require(node.blueprint), plan)
  }

  /// One material per run at the given value, without a facility bonus.
  private func unitValuation(_ unitValue: Double?) -> BlueprintMaterialValuation {
    BlueprintMaterialValuation(
      inputs: [
        .init(typeID: 83, quantityPerRun: 1_000, unitValue: unitValue)
      ],
      facilityMultiplier: 1
    )
  }

  @Test
  func ownedBPOAtProductionBeatsOwnedBPCAndContracts() async throws {
    let result = try await sourceRuleAssessment(
      owned: [(1, -1, true), (2, 1_000, true)],
      offers: [bpcContract(contractID: 1, runs: 1_000, price: 1)]
    )
    #expect(result.assessment.recommendation == .useOwnedBPO)
  }

  @Test
  func reactionFormulaAtMainHubCountsAsAvailable() async throws {
    let result = try await sourceRuleAssessment(
      owned: [(1, -1, false)],
      activity: .reaction,
      ownedAtMainHub: [1]
    )
    #expect(result.assessment.recommendation == .useOwnedBPO)
    #expect(result.assessment.exactLocationInstanceOptions.map(\.itemID) == [1])
  }

  @Test
  func onlyAChosenFormulaAtTheMainHubIsShipped() async throws {
    let atHub = try await sourceRuleAssessment(
      owned: [(1, -1, false)],
      activity: .reaction,
      ownedAtMainHub: [1]
    ).assessment
    let shipment = PlannerFormulaShipment.shipment(
      for: atHub, action: .useOwnedBPO, preferredSources: [], mainHub: .jita
    )
    #expect(shipment?.blueprintTypeID == 802)
    #expect(shipment?.originName == ProcurementLocation.jita.name)
    #expect(
      PlannerFormulaShipment.shipment(
        for: atHub, action: .buyMarketBPO, preferredSources: [], mainHub: .jita
      ) == nil
    )
    let atFacility = try await sourceRuleAssessment(
      owned: [(1, -1, false), (2, -1, true)],
      activity: .reaction,
      ownedAtMainHub: [1]
    ).assessment
    #expect(
      PlannerFormulaShipment.shipment(
        for: atFacility, action: .useOwnedBPO, preferredSources: [], mainHub: .jita
      ) == nil
    )
    #expect(
      PlannerFormulaShipment.shipment(
        for: atFacility,
        action: .useOwnedBPO,
        preferredSources: [.ownedBPO(itemID: 1)],
        mainHub: .jita
      )?.blueprintTypeID == 802
    )
  }

  @Test
  func reactionFormulaAtFacilityIsPreferredOverOneAtMainHub() async throws {
    let result = try await sourceRuleAssessment(
      owned: [(1, -1, false), (2, -1, true)],
      activity: .reaction,
      ownedAtMainHub: [1]
    )
    #expect(result.assessment.recommendation == .useOwnedBPO)
    #expect(result.assessment.exactLocationInstanceOptions.map(\.itemID) == [2])
  }

  @Test
  func reactionFormulaElsewhereDoesNotCountAsAvailable() async throws {
    let result = try await sourceRuleAssessment(
      owned: [(1, -1, false)],
      activity: .reaction
    )
    #expect(result.assessment.exactLocationInstanceOptions.isEmpty)
    #expect(result.assessment.availableActions.contains(.useOwnedBPO))
    #expect(result.assessment.recommendation != .useOwnedBPO)
  }

  @Test
  func manufacturingBPOAtMainHubStaysAManualChoice() async throws {
    let result = try await sourceRuleAssessment(
      owned: [(1, -1, false)],
      ownedAtMainHub: [1]
    )
    #expect(result.assessment.exactLocationInstanceOptions.isEmpty)
    #expect(result.assessment.recommendation != .useOwnedBPO)
  }

  @Test
  func ownedBlueprintsElsewhereStayManualAndContractsWin() async throws {
    let result = try await sourceRuleAssessment(
      owned: [(1, -1, false), (2, 1_000, false)],
      offers: [bpcContract(contractID: 1, runs: 1_000, price: 1)]
    )
    #expect(result.assessment.recommendation == .buyContractBPC)
    #expect(result.assessment.availableActions.contains(.useOwnedBPO))
    #expect(result.assessment.availableActions.contains(.useOwnedBPC))
  }

  @Test
  func ownedBPCAtProductionCoveringAllRunsBeatsContracts() async throws {
    let result = try await sourceRuleAssessment(
      owned: [(2, 1_000, true)],
      offers: [bpcContract(contractID: 1, runs: 1_000, price: 1)]
    )
    #expect(result.assessment.recommendation == .useOwnedBPC)
  }

  @Test
  func partialOwnedBPCTakesTheRestFromContracts() async throws {
    let probe = try await sourceRuleAssessment()
    let required = probe.assessment.requiredRuns
    #expect(required > 1)
    let result = try await sourceRuleAssessment(
      owned: [(2, 1, true)],
      offers: [bpcContract(contractID: 1, runs: required, price: 500)]
    )
    let assessment = result.assessment
    #expect(assessment.recommendation == .useOwnedBPCWithContracts)
    #expect(assessment.remainderBPCContractPrice == 500)

    let supply = try #require(
      BlueprintSupplyPlanner.plans(
        referencePlan: result.plan,
        assessments: [assessment],
        actions: [:],
        manualCosts: [:],
        preferredEfficiencies: [:],
        planID: UUID(),
        existingReservations: []
      )[802]
    )
    #expect(supply.manufacturingJobs.map(\.runs) == [1, required - 1])
    #expect(supply.batchAllocationCost == 500)
    #expect(supply.reservations.map(\.runs) == [1])
    #expect(supply.warnings.isEmpty)
    #expect(
      supply.manufacturingJobs.reduce(0) { $0 + $1.allocation.allocatedRuns }
        == required
    )
    let allocation = ProductionTreeBlueprintCostProjector.allocations(
      for: [
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 802,
          productName: "Component",
          action: .useOwnedBPCWithContracts,
          attributableBPCContractPrice: assessment.remainderBPCContractPrice
        )
      ]
    )[802]
    #expect(allocation?.amount == 500)
  }

  @Test
  func partialOwnedBPCWithoutContractsFallsThroughWithoutShortfall() async throws {
    let result = try await sourceRuleAssessment(owned: [(2, 1, true)])
    #expect(result.assessment.recommendation == .manualExternalBPC)
  }

  @Test
  func reservedOwnedBPCRunsDoNotCountAsCovered() async throws {
    let probe = try await sourceRuleAssessment()
    let required = probe.assessment.requiredRuns
    let result = try await sourceRuleAssessment(
      owned: [(2, required, true)],
      offers: [bpcContract(contractID: 1, runs: required, price: 500)],
      reservations: [
        BlueprintRunReservation(
          planID: UUID(),
          blueprintItemID: 2,
          runs: required
        )
      ]
    )
    #expect(result.assessment.recommendation == .buyContractBPC)
    #expect(result.assessment.exactLocationBPCRuns == 0)
  }

  @Test
  func dearerContractWithBetterMEWinsOnMaterialPlusContractCost() async throws {
    let probe = try await sourceRuleAssessment()
    let required = probe.assessment.requiredRuns
    let cheap = bpcContract(
      contractID: 1,
      runs: required,
      price: 100,
      materialEfficiency: 0
    )
    let researched = bpcContract(
      contractID: 2,
      runs: required,
      price: 1_000,
      materialEfficiency: 10
    )
    let byPrice = try await sourceRuleAssessment(offers: [cheap, researched])
    #expect(byPrice.assessment.selectedBPCContractRecordIDs == [10])

    let byTotal = try await sourceRuleAssessment(
      offers: [cheap, researched],
      valuation: unitValuation(1)
    )
    #expect(byTotal.assessment.recommendation == .buyContractBPC)
    #expect(byTotal.assessment.selectedBPCContractRecordIDs == [20])
    let supply = try #require(
      BlueprintSupplyPlanner.plans(
        referencePlan: byTotal.plan,
        assessments: [byTotal.assessment],
        actions: [:],
        manualCosts: [:],
        preferredEfficiencies: [:],
        planID: UUID(),
        existingReservations: []
      )[802]
    )
    #expect(supply.manufacturingJobs.map(\.allocation.materialEfficiency) == [10])
    #expect(supply.batchAllocationCost == 1_000)
  }

  @Test
  func expensiveContractStaysLosingWhenMaterialsAreCheap() async throws {
    let required = try await sourceRuleAssessment().assessment.requiredRuns
    let result = try await sourceRuleAssessment(
      offers: [
        bpcContract(
          contractID: 1,
          runs: required,
          price: 100,
          materialEfficiency: 0
        ),
        bpcContract(
          contractID: 2,
          runs: required,
          price: 1_000_000_000,
          materialEfficiency: 10
        ),
      ],
      valuation: unitValuation(0.001)
    )
    #expect(result.assessment.selectedBPCContractRecordIDs == [10])
  }

  @Test
  func missingMaterialPriceKeepsTheContractChoiceUnresolved() async throws {
    let required = try await sourceRuleAssessment().assessment.requiredRuns
    let result = try await sourceRuleAssessment(
      offers: [bpcContract(contractID: 1, runs: required, price: 100)],
      valuation: unitValuation(nil)
    )
    #expect(result.assessment.recommendation == .unresolved)
    #expect(result.assessment.bpcContractMaterialCostUnresolved)
    #expect(result.assessment.selectedBPCContractRecordIDs.isEmpty)
  }

  @Test
  func requiredRunsFollowTheSelectedPlan() async throws {
    let reference = try await sourceRuleAssessment()
    let smallerRuns = try await sourceRuleAssessment(
      selectedInput: "Choice Product 1 0 0"
    ).assessment.requiredRuns
    #expect(smallerRuns < reference.assessment.requiredRuns)
    // A copy that only covers the selected plan's smaller demand is enough.
    let selected = try await sourceRuleAssessment(
      owned: [(2, smallerRuns, true)],
      selectedInput: "Choice Product 1 0 0"
    )
    #expect(selected.assessment.recommendation == .useOwnedBPC)
  }

  @Test
  func materialValuationsFollowMEAndKeepMissingPricesUnknown() async throws {
    let context = intermediateChoiceContext(
      preference: MaterialProcurementPreference(
        supplyMode: .produce,
        purchaseLocation: .jita
      )
    )
    let planner = IndustryPlanner()
    let plan = try await planner.plan(
      input: "Choice Product 40 0 0",
      context: context
    )
    let valuation = try #require(
      try await planner.blueprintMaterialValuations(
        plan: plan,
        context: context
      )[802]
    )
    #expect(!valuation.inputs.isEmpty)
    let atME0 = try #require(valuation.cost(runs: 10, materialEfficiency: 0))
    let atME10 = try #require(valuation.cost(runs: 10, materialEfficiency: 10))
    #expect(atME10 < atME0)
    #expect(
      BlueprintMaterialValuation(
        inputs: [.init(typeID: 1, quantityPerRun: 1, unitValue: nil)],
        facilityMultiplier: 1
      ).cost(runs: 1, materialEfficiency: 0) == nil
    )
  }

  @Test
  func bpcContractSelectionCombinesAttributableContractsForRequiredRuns() throws {
    let offers = [
      bpcContract(contractID: 1, runs: 20, price: 100),
      bpcContract(contractID: 2, runs: 20, price: 100),
      bpcContract(contractID: 3, runs: 50, price: 260),
      bpcContract(
        contractID: 4,
        runs: 100,
        price: 1,
        offeredLineCount: 2
      ),
    ]

    let selection = try #require(
      ProductionTreeBPCContractSelector.select(
        requiredRuns: 40,
        from: offers
      )
    )

    #expect(selection.contractCount == 2)
    #expect(selection.coveredRuns == 40)
    #expect(selection.totalPrice == 200)
    #expect(selection.offers.map(\.contractID) == [1, 2])
  }

  @Test
  func keepsWarehouseMaterialsInTotalCostAndSeparatesTheirValue()
    async throws
  {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 150,
      productTypeID: 15,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 16, quantity: 10)],
        products: [
          BlueprintProduct(typeID: 15, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      catalog: FixtureCatalog(
        names: [15: "Stocked Product", 16: "Stocked Material"],
        definitions: [15: product]
      ),
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          15: [
            makeOrder(typeID: 15, side: .buy, price: 1_000),
            makeOrder(typeID: 15, side: .sell, price: 1_200),
          ],
          16: [makeOrder(typeID: 16, side: .sell, price: 10)],
        ],
        source: source
      ),
      adjustedPrices: [
        16: AdjustedPrice(typeID: 16, adjustedPrice: 5, averagePrice: 5)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0.01
        )
      ],
      availableStock: [16: 4],
      procurementPreferences: [
        16: MaterialProcurementPreference(
          supplyMode: .warehouse,
          purchaseLocation: .amarr
        )
      ],
      assetSource: StockSource(
        kind: .warehouse,
        reference: "all-character-assets"
      ),
      sdeBuild: 1
    )

    let plan = try await IndustryPlanner().plan(
      input: "Stocked Product 1 0 0",
      context: context
    )

    let material = try #require(
      plan.materials.first { $0.typeID == 16 }
    )
    let costs = try #require(plan.costBreakdown)
    #expect(material.fromStock == 4)
    #expect(material.toBuy == 6)
    #expect(material.quote?.quantity == 6)
    #expect(material.stockQuote?.quantity == 4)
    #expect(material.replacementQuote?.quantity == 10)
    #expect(material.procurement?.purchaseLocation == .amarr)
    #expect(costs.purchasedMaterialCost == 60)
    #expect(costs.stockMaterialCost == 40)
    #expect(costs.materialCost == 100)
    #expect(plan.materialCost == 100)
    #expect(
      costs.totalProductionCost
        == plan.materialCost! + plan.installationCost!
    )
  }

  @Test
  func strictProductionTreeCostsRequireEveryProducedBlueprintAllocation()
    async throws
  {
    let preference = MaterialProcurementPreference(
      supplyMode: .produce,
      purchaseLocation: .jita
    )
    let unresolved = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: intermediateChoiceContext(
        preference: preference,
        requiresCompleteBlueprintCosts: true
      )
    )
    #expect(unresolved.costBreakdown?.totalProductionCost == nil)
    #expect(
      unresolved.warnings.contains {
        $0.code == "industry.blueprint-cost-unresolved"
      }
    )
    // An unresolved Blueprint is never shown or summed as 0 ISK: the
    // Blueprint total, the subtotal and every sale scenario stay unavailable.
    #expect(unresolved.costBreakdown?.blueprintCosts?.unresolvedBlueprintCount == 2)
    #expect(unresolved.costBreakdown?.blueprintCosts?.acceptedTotal == nil)
    #expect(unresolved.costBreakdown?.productionCostBeforeLogistics == nil)
    #expect(unresolved.costBreakdown?.hasConsistentTotal == true)
    #expect(unresolved.productionCostPerOutputUnit == nil)
    #expect(unresolved.minimumListingPricePerOutputUnit == nil)
    #expect(unresolved.immediateSale.totalCost == nil)
    #expect(unresolved.immediateSale.profit == nil)

    let allocations: [Int64: IndustryBlueprintCostAllocation] = [
      801: IndustryBlueprintCostAllocation(
        blueprintTypeID: 801,
        productName: "Choice Product",
        kind: .bpc,
        amount: 10,
        source: "fixture contract"
      ),
      802: IndustryBlueprintCostAllocation(
        blueprintTypeID: 802,
        productName: "Choice Intermediate",
        kind: .bpo,
        amount: 2,
        source: "fixture allocation"
      ),
    ]
    let complete = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: intermediateChoiceContext(
        preference: preference,
        blueprintCostAllocations: allocations,
        requiresCompleteBlueprintCosts: true
      )
    )
    #expect(complete.costBreakdown?.blueprintCosts?.total == 12)
    #expect(complete.costBreakdown?.blueprintCosts?.acceptedTotal == 12)
    #expect(complete.costBreakdown?.totalProductionCost != nil)

    let ownedFormula = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0",
      context: intermediateChoiceContext(
        preference: preference,
        intermediateActivity: .reaction,
        blueprintCostAllocations: [
          801: IndustryBlueprintCostAllocation(
            blueprintTypeID: 801,
            productName: "Choice Product",
            kind: .bpo,
            amount: 0,
            source: "fixture owned BPO"
          ),
          802: IndustryBlueprintCostAllocation(
            blueprintTypeID: 802,
            productName: "Choice Intermediate",
            kind: .formula,
            amount: 0,
            source: "fixture owned reaction formula"
          ),
        ],
        requiresCompleteBlueprintCosts: true
      )
    )
    #expect(ownedFormula.costBreakdown?.blueprintCosts?.total == 0)
    #expect(
      ownedFormula.costBreakdown?.blueprintCosts?.entries.contains {
        $0.kind == .formula
      } == true
    )
    #expect(ownedFormula.costBreakdown?.totalProductionCost != nil)
  }

  @Test
  func ownedOriginalCoversRunsBeyondItsPlannedSupply() async throws {
    let preference = MaterialProcurementPreference(
      supplyMode: .produce,
      purchaseLocation: .jita
    )
    // The supply plan was prepared for 2 intermediate runs, the final plan
    // needs 6. An original has unlimited runs, so nothing is short.
    let supplyJob = BlueprintManufacturingJob(
      demandID: BlueprintDemandID(
        requestID: UUID(),
        blueprintTypeID: 802,
        productTypeID: 82,
        nodePath: [81, 82]
      ),
      allocation: BlueprintRunAllocation(
        source: .ownedBPO(itemID: 9_802),
        provenance: .researchedOriginal,
        availableRuns: nil,
        allocatedRuns: 2,
        remainingRuns: nil,
        materialEfficiency: 10,
        timeEfficiency: 20,
        sourceState: .fresh
      ),
      blueprintTypeID: 802,
      productTypeID: 82,
      runs: 2,
      outputQuantity: 2
    )
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 3 0 0",
      context: intermediateChoiceContext(
        preference: preference,
        blueprintSupplyPlans: [
          802: BlueprintSupplyPlan(
            blueprintTypeID: 802,
            productTypeID: 82,
            productName: "Choice Intermediate",
            requiredRuns: 2,
            manufacturingJobs: [supplyJob]
          )
        ]
      )
    )
    #expect(
      !plan.warnings.contains {
        $0.code == "industry.blueprint-supply-insufficient-runs"
      }
    )
    let intermediateJobs = plan.jobs.filter { $0.typeID == 82 }
    #expect(intermediateJobs.reduce(0) { $0 + ($1.runs ?? 0) } == 6)
    #expect(intermediateJobs.allSatisfy { $0.materialEfficiency == 10 })
  }

  @Test
  func contractBPCSupplyChargesWholeContractsCoveringRequiredRuns() throws {
    let requestID = UUID()
    func job(
      _ source: BlueprintSourceReference,
      available: Int,
      allocated: Int,
      price: Double,
      me: Int
    ) -> BlueprintManufacturingJob {
      BlueprintManufacturingJob(
        demandID: BlueprintDemandID(
          requestID: requestID,
          blueprintTypeID: 20_281,
          productTypeID: 20_280,
          nodePath: [20_280]
        ),
        allocation: BlueprintRunAllocation(
          source: source,
          provenance: .contractCopy,
          availableRuns: available,
          allocatedRuns: allocated,
          remainingRuns: available - allocated,
          materialEfficiency: me,
          timeEfficiency: 20,
          sourceState: .fresh,
          acquisitionCost: price
        ),
        blueprintTypeID: 20_281,
        productTypeID: 20_280,
        runs: allocated,
        outputQuantity: Int64(allocated)
      )
    }
    func plan(
      _ jobs: [BlueprintManufacturingJob],
      cost: Double?
    ) -> BlueprintSupplyPlan {
      BlueprintSupplyPlan(
        blueprintTypeID: 20_281,
        productTypeID: 20_280,
        productName: "Siege Module I",
        requiredRuns: 5,
        manufacturingJobs: jobs,
        batchAllocationCost: cost
      )
    }
    // 5 runs: a 3-run BPC fully used plus a 3-run BPC with 2 used runs.
    // Both Contracts are bought whole, so the unused run is still paid.
    let covered = plan(
      [
        job(.contractBPC(recordID: 1), available: 3, allocated: 3,
          price: 3_500_000, me: 8),
        job(.contractBPC(recordID: 2), available: 3, allocated: 2,
          price: 3_980_000, me: 10),
      ],
      cost: 7_480_000
    )
    let allocation = try #require(
      ProductionTreeBlueprintCostProjector.contractBPCAllocations(
        supplyPlans: [20_281: covered]
      )[20_281]
    )
    #expect(allocation.kind == .bpc)
    #expect(allocation.amount == 7_480_000)

    let shortfall = plan(
      [job(.contractBPC(recordID: 1), available: 3, allocated: 3,
        price: 3_500_000, me: 8)],
      cost: 3_500_000
    )
    let mixed = plan(
      [
        job(.contractBPC(recordID: 1), available: 3, allocated: 3,
          price: 3_500_000, me: 8),
        job(.ownedBPC(itemID: 9), available: 2, allocated: 2,
          price: 0, me: 10),
      ],
      cost: 3_500_000
    )
    let unpriced = plan(covered.manufacturingJobs, cost: nil)
    for unresolved in [shortfall, mixed, unpriced] {
      #expect(
        ProductionTreeBlueprintCostProjector.contractBPCAllocations(
          supplyPlans: [20_281: unresolved]
        ).isEmpty
      )
    }
  }

  @Test
  func blueprintCostProjectorPreservesBPCAndBPOTreatment() throws {
    let allocations = ProductionTreeBlueprintCostProjector.allocations(
      for: [
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 900,
          productName: "Contract Product",
          action: .buyContractBPC,
          attributableBPCContractPrice: 7_000_000,
          attributableBPCContractCount: 2,
          attributableBPCContractRuns: 14
        ),
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 901,
          productName: "Owned Product",
          action: .useOwnedBPO,
          manualAmount: 250_000
        ),
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 902,
          productName: "Missing BPC Cost",
          action: .useOwnedBPC
        ),
      ]
    )

    let contract = try #require(allocations[900])
    #expect(contract.kind == .bpc)
    #expect(contract.amount == 7_000_000)
    #expect(contract.source.contains("2 exact Main Hub"))
    let owned = try #require(allocations[901])
    #expect(owned.kind == .bpo)
    #expect(owned.amount == 250_000)
    let ownedBPCWithoutCost = try #require(allocations[902])
    #expect(ownedBPCWithoutCost.kind == .bpc)
    #expect(ownedBPCWithoutCost.amount == 0)
    #expect(
      ownedBPCWithoutCost.source
        == ProductionTreeBlueprintCostProjector.ownedWithoutEnteredCostSource)
    let notOwned = ProductionTreeBlueprintCostProjector.allocations(
      for: [
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 903, productName: "Owned BPO", action: .useOwnedBPO),
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 904, productName: "Invented", action: .invent),
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 905, productName: "Copied", action: .copyOwnedBPO),
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 906, productName: "Missing", action: .unavailable),
      ]
    )
    #expect(notOwned[903]?.amount == 0 && notOwned[903]?.kind == .bpo)
    #expect(notOwned[904] == nil)
    #expect(notOwned[905] == nil)
    #expect(notOwned[906] == nil)
  }

  @Test
  func boughtBPOWithoutAllocationIsValuedByBPCContractsPerRun() throws {
    func offer(_ id: Int64, runs: Int, me: Int, te: Int, price: Double)
      -> ProductionTreeContractBlueprintOption
    {
      ProductionTreeContractBlueprintOption(
        recordID: id, contractID: id, kind: .copy, runs: runs,
        materialEfficiency: me, timeEfficiency: te, price: price,
        locationID: 60_003_760, locationName: "Jita"
      )
    }
    let offers = [
      offer(1, runs: 2, me: 10, te: 20, price: 30_000_000),
      offer(2, runs: 40, me: 10, te: 20, price: 400_000_000),
    ]
    let allocations = ProductionTreeBlueprintCostProjector.allocations(
      for: [
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 57_511, productName: "Market BPO",
          action: .buyMarketBPO, usedRuns: 1, contractOptions: offers),
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 57_524, productName: "Contract BPO",
          action: .buyContractBPO, usedRuns: 3, materialEfficiency: 10,
          timeEfficiency: 20, contractOptions: offers),
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 57_525, productName: "No BPC Contract",
          action: .buyMarketBPO, usedRuns: 1),
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 57_526, productName: "Entered allocation",
          action: .buyMarketBPO, manualAmount: 5_000, usedRuns: 1,
          contractOptions: offers),
        ProductionTreeBlueprintCostChoice(
          blueprintTypeID: 57_527, productName: "Owned BPO",
          action: .useOwnedBPO, usedRuns: 1, contractOptions: offers),
      ]
    )

    // Cheapest equal-or-better copy is 10 M per run.
    let market = try #require(allocations[57_511])
    #expect(market.kind == .bpo)
    #expect(market.amount == 10_000_000)
    #expect(
      market.source
        == ProductionTreeBlueprintCostProjector
        .purchasedBPOValuedByBPCContractsSource)
    #expect(allocations[57_524]?.amount == 30_000_000)
    #expect(allocations[57_525] == nil)
    #expect(allocations[57_526]?.amount == 5_000)
    #expect(allocations[57_527]?.amount == 0)
    #expect(
      allocations[57_527]?.source
        == ProductionTreeBlueprintCostProjector.ownedWithoutEnteredCostSource)
  }

  @Test
  func strictBlueprintCostsAcceptManualTopLevelInput() async throws {
    let plan = try await IndustryPlanner().plan(
      input: "Choice Product 1 0 0 BPC 42",
      context: intermediateChoiceContext(
        preference: MaterialProcurementPreference(
          supplyMode: .buy,
          purchaseLocation: .jita
        ),
        blueprintCostAllocations: [
          802: IndustryBlueprintCostAllocation(
            blueprintTypeID: 802,
            productName: "Unused Intermediate",
            kind: .bpo,
            amount: 1_000,
            source: "unused fixture allocation"
          )
        ],
        requiresCompleteBlueprintCosts: true
      )
    )

    #expect(plan.costBreakdown?.blueprintCosts?.total == 42)
    #expect(plan.costBreakdown?.totalProductionCost != nil)
    #expect(
      !plan.warnings.contains {
        $0.code == "industry.blueprint-cost-unresolved"
      }
    )
  }

  @Test
  func convertsWantToRunsAndAppliesBlueprintAndFacilityEfficiencies()
    async throws
  {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let batch = BlueprintDefinition(
      blueprintTypeID: 200,
      productTypeID: 10,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 60,
        materials: [BlueprintMaterial(typeID: 11, quantity: 4)],
        products: [
          BlueprintProduct(typeID: 10, quantity: 100, probability: nil)
        ]
      ),
      source: source
    )
    let catalog = FixtureCatalog(
      names: [10: "Batch Product", 11: "Raw Material"],
      definitions: [10: batch]
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(ProductionBasis(
        structures: [
          ConfiguredIndustryStructure(
            name: "Fixture Station",
            kind: .custom,
            securityBand: .highSecurity,
            structureMaterialBonusPercent: 10,
            structureTimeBonusPercent: 50,
            source: .manual
          )
        ]
      )),
      catalog: catalog,
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          10: [
            makeOrder(typeID: 10, side: .buy, price: 10),
            makeOrder(typeID: 10, side: .sell, price: 12),
          ],
          11: [makeOrder(typeID: 11, side: .sell, price: 1)],
        ],
        source: source
      ),
      adjustedPrices: [
        11: AdjustedPrice(typeID: 11, adjustedPrice: 1, averagePrice: 1)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0.01
        )
      ],
      sdeBuild: 1
    )

    let plan = try await IndustryPlanner().plan(
      input: "Batch Product 250 10 20",
      context: context
    )

    let job = try #require(
      plan.nodes.first { $0.typeID == 10 && $0.action == .produce }
    )
    let rawMaterial = try #require(
      plan.materials.first { $0.typeID == 11 }
    )
    #expect(job.runs == 3)
    #expect(job.requiredQuantity == 300)
    #expect(job.materialEfficiency == 10)
    #expect(job.timeEfficiency == 20)
    #expect(job.facilityName == "Fixture Station")
    let listedJob = try #require(plan.jobs.first { $0.typeID == 10 })
    #expect(listedJob.productName == "Batch Product")
    #expect(listedJob.runs == 3)
    #expect(listedJob.outputQuantity == 300)
    #expect(listedJob.materialEfficiency == 10)
    #expect(listedJob.timeEfficiency == 20)
    #expect(listedJob.isTopLevel == true)
    #expect(listedJob.facilityName == "Fixture Station")
    #expect(rawMaterial.required == 10)
    #expect(rawMaterial.toBuy == 10)
    #expect(plan.totalJobSeconds == 72)
    #expect(plan.journalMetrics.requestedUnits == 250)
    #expect(plan.journalMetrics.purchasedUnits == 10)
    #expect(plan.journalMetrics.stockUnits == 0)
    #expect(plan.journalMetrics.intermediateUnits == 0)
    #expect(plan.journalMetrics.totalCost != nil)
    #expect(
      plan.journalMetrics.totalCost
        == plan.materialCost! + plan.installationCost!
    )
  }

  @Test
  func reportsBlacklistedPurchaseOnlyOnceAcrossProductionSteps() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let firstProduct = BlueprintDefinition(
      blueprintTypeID: 301,
      productTypeID: 31,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 33, quantity: 2)],
        products: [
          BlueprintProduct(typeID: 31, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let secondProduct = BlueprintDefinition(
      blueprintTypeID: 302,
      productTypeID: 32,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 33, quantity: 3)],
        products: [
          BlueprintProduct(typeID: 32, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let catalog = FixtureCatalog(
      names: [
        31: "First Product",
        32: "Second Product",
        33: "Helium Fuel Block",
      ],
      definitions: [
        31: firstProduct,
        32: secondProduct,
      ]
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(ProductionBasis(
        blacklist: ProductionBlacklistConfiguration(
          typeNames: ["Helium Fuel Block"]
        )
      )),
      catalog: catalog,
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          31: [
            makeOrder(typeID: 31, side: .buy, price: 100),
            makeOrder(typeID: 31, side: .sell, price: 120),
          ],
          32: [
            makeOrder(typeID: 32, side: .buy, price: 100),
            makeOrder(typeID: 32, side: .sell, price: 120),
          ],
          33: [makeOrder(typeID: 33, side: .sell, price: 10)],
        ],
        source: source
      ),
      adjustedPrices: [
        33: AdjustedPrice(typeID: 33, adjustedPrice: 5, averagePrice: 5)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0.01
        )
      ],
      sdeBuild: 1
    )

    let plan = try await IndustryPlanner().plan(
      input: "First Product 1 10 20\nSecond Product 1 10 20",
      context: context
    )

    let blacklistWarnings = plan.warnings.filter {
      $0.code == "industry.production-blacklist"
    }
    #expect(blacklistWarnings.count == 1)
    #expect(
      blacklistWarnings.first?.message
        == "Helium Fuel Block cannot be produced and uses the selected purchase or warehouse source."
    )
    #expect(
      plan.materials.first { $0.typeID == 33 }?.toBuy == 5
    )
  }

  @Test
  func shippedFormulaAddsVolumeAndCollateralToTheInboundCargo() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 401,
      productTypeID: 41,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 42, quantity: 10)],
        products: [BlueprintProduct(typeID: 41, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let catalog = FixtureCatalog(
      names: [41: "Finished Product", 42: "Purchased Material", 401: "Formula"],
      definitions: [41: product],
      packagedVolumes: [41: 100, 42: 20, 401: 0.01]
    )
    var logistics = LogisticsConfiguration(
      isEnabled: true,
      productionLocationName: "Production",
      marketLocationName: "Jita",
      iskPerCubicMeter: 2_000
    )
    // Main → Home only uses the matching service route: 500 ISK/m³ plus 1 %
    // of the collateral (formula "sum"), as the migrated fallback price.
    logistics.hubTransport.set(HubTransportLegSetting(leg: .mainToHome, mode: .serviceOnly))
    let basis = ProductionBasis(
      marketTaxes: MarketTaxConfiguration(
        traderCharacterID: 1,
        salesTaxRate: 0.05,
        brokerFeeRate: 0.01,
        calculation: feeCalculation(source: source)
      ),
      logistics: logistics
    )
    func plan(
      _ shipments: [PlannerFormulaShipment],
      formulaAveragePrice: Double? = nil
    ) async throws -> IndustryPlanSnapshot {
      try await IndustryPlanner().plan(
        input: "Finished Product 1 0 0 BPC 7000000",
        context: IndustryPlanningContext(
          manufacturingProfile: ManufacturingProfile(),
          productionBasis: LogisticsTestSupport.withCourierEquivalent(
            basis,
            rate: 500,
            collateralRate: 0.01,
            formula: .sumOfVolumeAndCollateral
          ),
          catalog: catalog,
          market: MarketOrderSnapshot(
            id: UUID(),
            regionID: EVEConstants.theForgeRegionID,
            locationID: EVEConstants.jitaIV4StationID,
            capturedAt: .now,
            state: .fresh,
            ordersByType: [
              41: [makeOrder(typeID: 41, side: .sell, price: 300_000_000)],
              42: [makeOrder(typeID: 42, side: .sell, price: 100)],
            ],
            source: source
          ),
          adjustedPrices: [
            42: AdjustedPrice(typeID: 42, adjustedPrice: 50, averagePrice: 50),
            401: AdjustedPrice(typeID: 401, adjustedPrice: 0, averagePrice: formulaAveragePrice),
          ],
          systemIndices: [
            IndustrySystemIndex(
              solarSystemID: EVEConstants.jitaSystemID,
              activity: .manufacturing,
              costIndex: 0.01
            )
          ],
          sdeBuild: 1,
          salesTaxRate: basis.marketTaxes.effectiveSalesTaxRate,
          brokerFeeRate: basis.marketTaxes.effectiveBrokerFeeRate,
          formulaShipments: shipments
        )
      )
    }
    func shipment(typeID: Int64, collateral: Double?) -> PlannerFormulaShipment {
      PlannerFormulaShipment(
        blueprintTypeID: typeID,
        formulaName: "Formula",
        originName: "Jita",
        collateral: collateral
      )
    }

    // 200.01 m³ × 500 ISK plus 1 % of 15,001,000 ISK collateral.
    let shipped = try await plan([shipment(typeID: 401, collateral: 15_000_000)])
    let cost = try #require(shipped.costBreakdown?.logisticsCost)
    #expect(abs(cost - 250_015) < 0.01)
    #expect(shipped.formulaShipments?.count == 1)

    // Without a regional NPC order, the ESI average price is the value.
    let averaged = try await plan(
      [shipment(typeID: 401, collateral: nil)],
      formulaAveragePrice: 15_000_000
    )
    #expect(abs((averaged.costBreakdown?.logisticsCost ?? 0) - 250_015) < 0.01)
    #expect(!averaged.warnings.contains { $0.code == "planner.formula-shipment-value-unavailable" })

    // Without any known value the transport stays out and says so.
    let unknown = try await plan([shipment(typeID: 401, collateral: nil)])
    #expect(unknown.costBreakdown?.logisticsCost == 100_010)
    #expect(unknown.formulaShipments?.count == 1)
    #expect(unknown.warnings.contains { $0.code == "planner.formula-shipment-value-unavailable" })

    // A formula whose reaction is not built does not travel.
    let notBuilt = try await plan([shipment(typeID: 999, collateral: 15_000_000)])
    #expect(notBuilt.costBreakdown?.logisticsCost == 100_010)
    #expect(notBuilt.formulaShipments == nil)
  }

  @Test
  func inboundLegUsesTheChosenJumpFreighterServiceWithoutRounding()
    async throws
  {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 401,
      productTypeID: 41,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 42, quantity: 10)],
        products: [
          BlueprintProduct(typeID: 41, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let catalog = FixtureCatalog(
      names: [41: "Finished Product", 42: "Purchased Material"],
      definitions: [41: product],
      packagedVolumes: [41: 100, 42: 20]
    )
    var logisticsConfiguration = LogisticsConfiguration(
      isEnabled: true,
      productionLocationName: "Production",
      marketLocationName: "Jita",
      iskPerCubicMeter: 2_000
    )
    // Main → Home only uses the matching service route: 500 ISK/m³ plus 1 %
    // of the collateral (formula "sum"), as the migrated fallback price.
    logisticsConfiguration.hubTransport.set(HubTransportLegSetting(leg: .mainToHome, mode: .serviceOnly))
    let basis = ProductionBasis(
      marketTaxes: MarketTaxConfiguration(
        traderCharacterID: 1,
        salesTaxRate: 0.05,
        brokerFeeRate: 0.01,
        calculation: feeCalculation(source: source)
      ),
      logistics: logisticsConfiguration
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(
            basis,
            rate: 500,
            collateralRate: 0.01,
            formula: .sumOfVolumeAndCollateral
          ),
      catalog: catalog,
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          41: [
            makeOrder(typeID: 41, side: .buy, price: 250_000_000),
            makeOrder(typeID: 41, side: .sell, price: 300_000_000),
          ],
          42: [makeOrder(typeID: 42, side: .sell, price: 100)],
        ],
        source: source
      ),
      adjustedPrices: [
        42: AdjustedPrice(typeID: 42, adjustedPrice: 50, averagePrice: 50)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0.01
        )
      ],
      sdeBuild: 1,
      salesTaxRate: basis.marketTaxes.effectiveSalesTaxRate,
      brokerFeeRate: basis.marketTaxes.effectiveBrokerFeeRate
    )

    let plan = try await IndustryPlanner().plan(
      input: "Finished Product 1 0 0 BPC 7000000",
      context: context
    )

    // 200 m³ × 500 ISK plus 1 % of 1,000 ISK collateral, not rounded to 1M.
    let logistics = try #require(plan.costBreakdown?.logistics)
    #expect(logistics.legs.count == 1)
    #expect(logistics.legs.first?.roundedCharge == 100_010)
    #expect(logistics.roundingIncrement == 0)
    #expect(logistics.collateralRate == 0.01)
    #expect(plan.costBreakdown?.logisticsCost == 100_010)

  }

  @Test
  func includesRoundedLogisticsAndSeparatesEveryFee() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 401,
      productTypeID: 41,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 42, quantity: 10)],
        products: [
          BlueprintProduct(typeID: 41, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let catalog = FixtureCatalog(
      names: [41: "Finished Product", 42: "Purchased Material"],
      definitions: [41: product],
      packagedVolumes: [41: 100, 42: 20]
    )
    let basis = ProductionBasis(
      marketTaxes: MarketTaxConfiguration(
        traderCharacterID: 1,
        salesTaxRate: 0.05,
        brokerFeeRate: 0.01,
        calculation: feeCalculation(source: source)
      ),
      logistics: LogisticsConfiguration(
        isEnabled: true,
        productionLocationName: "Production",
        marketLocationName: "Jita",
        iskPerCubicMeter: 2_000
      )
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: catalog,
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          41: [
            makeOrder(typeID: 41, side: .buy, price: 250_000_000),
            makeOrder(typeID: 41, side: .sell, price: 300_000_000),
          ],
          42: [makeOrder(typeID: 42, side: .sell, price: 100)],
        ],
        source: source
      ),
      adjustedPrices: [
        42: AdjustedPrice(typeID: 42, adjustedPrice: 50, averagePrice: 50)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0.01
        )
      ],
      sdeBuild: 1,
      salesTaxRate: basis.marketTaxes.effectiveSalesTaxRate,
      brokerFeeRate: basis.marketTaxes.effectiveBrokerFeeRate
    )

    let plan = try await IndustryPlanner().plan(
      input: "Finished Product 1 0 0 BPC 7000000",
      context: context
    )

    let costs = try #require(plan.costBreakdown)
    let blueprintCosts = try #require(costs.blueprintCosts)
    let logistics = try #require(costs.logistics)
    #expect(logistics.legs.count == 1)
    #expect(
      logistics.legs.first { $0.kind == .inboundMaterials }?.chargedBy
        == .volume
    )
    #expect(
      logistics.legs.first { $0.kind == .inboundMaterials }?.roundedCharge
        == 400_000
    )
    #expect(logistics.legs[0].origin == ProcurementLocation.jita.name)
    #expect(logistics.legs[0].destination == "Production")
    // 200 m³ × 2,000 ISK; the former 1M courier rounding is gone (29.11.2026).
    #expect(logistics.total == 400_000)
    #expect(costs.materialCost == 1_000)
    #expect(blueprintCosts.total == 7_000_000)
    #expect(blueprintCosts.entries.first?.kind == .bpc)
    #expect(blueprintCosts.entries.first?.treatment.contains("Consumed") == true)
    #expect(blueprintCosts.requestsWithoutEnteredCost.isEmpty)
    #expect(costs.systemIndexCost == 5)
    #expect(costs.facilityTax == 0)
    #expect(costs.sccSurcharge == 20)
    #expect(costs.alphaSurcharge == 0)
    #expect(costs.installationCost == 25)
    #expect(
      costs.installationCost
        == costs.systemIndexCost! + costs.facilityTax!
        + costs.sccSurcharge! + costs.alphaSurcharge!
    )
    #expect(costs.logisticsCost == 400_000)
    #expect(costs.totalProductionCost == 7_401_025)
    #expect(costs.recomputedTotalProductionCost == 7_401_025)
    #expect(costs.hasConsistentTotal)
    #expect(plan.plannedOutputUnits == 1)
    #expect(plan.productionCostPerOutputUnit == 7_401_025)
    let feeRates = try #require(plan.listingFeeRates)
    #expect(abs(feeRates.salesTax - 0.05) < 0.000_001)
    #expect(abs(feeRates.brokerFee - 0.01) < 0.000_001)
    let minimumListingPrice = try #require(
      plan.minimumListingPricePerOutputUnit
    )
    #expect(abs(minimumListingPrice - 7_401_025 / 0.94) < 0.000_1)
    #expect(
      abs(minimumListingPrice * (1 - 0.05 - 0.01) - 7_401_025) < 0.000_1
    )
    #expect(plan.immediateSale.grossRevenue == 250_000_000)
    #expect(plan.immediateSale.salesTax == 12_500_000)
    #expect(plan.immediateSale.brokerFee == 0)
    #expect(plan.immediateSale.grossOrNetRevenue == 237_500_000)
    #expect(plan.listedSale.grossRevenue == 300_000_000)
    #expect(plan.listedSale.salesTax == 15_000_000)
    #expect(plan.listedSale.brokerFee == 3_000_000)
    #expect(plan.listedSale.grossOrNetRevenue == 282_000_000)

    let multiUnitPlan = try await IndustryPlanner().plan(
      input: "Finished Product 8 0 0 BPC 7000000",
      context: context
    )
    let multiUnitLandedTotal = try #require(
      multiUnitPlan.costBreakdown?.totalProductionCost
    )
    let multiUnitCost = try #require(
      multiUnitPlan.productionCostPerOutputUnit
    )
    #expect(multiUnitPlan.plannedOutputUnits == 8)
    #expect(
      abs(multiUnitCost - multiUnitLandedTotal / 8) < 0.000_001
    )
  }

  /// Owner decisions 28.11.2026: a plan may pay only the proportional
  /// freight share, and a matching Jump Freighter service route prices the
  /// inbound leg with its minimum price.
  @Test(arguments: [
    (LogisticsContractChargeMode?.none, false, 400_000.0),
    (LogisticsContractChargeMode.bundledShare, false, 400_000.0),
    (LogisticsContractChargeMode?.none, true, 5_000_000.0),
    (LogisticsContractChargeMode.bundledShare, true, 160_000.0),
  ])
  func plannerLogisticsFollowsChargeModeAndServiceRoutes(
    chargeMode: LogisticsContractChargeMode?,
    usesRoute: Bool,
    expectedCharge: Double
  ) async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 401,
      productTypeID: 41,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 42, quantity: 10)],
        products: [
          BlueprintProduct(typeID: 41, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let catalog = FixtureCatalog(
      names: [41: "Finished Product", 42: "Purchased Material"],
      definitions: [41: product],
      packagedVolumes: [41: 100, 42: 20]
    )
    var logistics = LogisticsConfiguration(
      isEnabled: true,
      productionLocationName: "Production",
      marketLocationName: "Jita",
      iskPerCubicMeter: 2_000
    )
    let main = TradingLocationConfiguration(location: .jita)
    let home = TradingLocationConfiguration(location: .amarr)
    if usesRoute {
      // Only the GDSO route; no courier-equivalent route from the helper.
      logistics.iskPerCubicMeter = nil
      logistics.hubTransport.set(
        HubTransportLegSetting(leg: .mainToHome, method: .jumpFreighterService)
      )
      logistics.serviceRoutes = [
        JumpFreighterServiceRoute(
          provider: "GDSO",
          name: "Jita -> Amarr",
          pickupSystems: [
            JumpFreighterServiceRouteSystem(
              solarSystemID: try #require(ProcurementLocation.jita.solarSystemID),
              solarSystemName: "Jita"
            )
          ],
          deliverySystems: [
            JumpFreighterServiceRouteSystem(
              solarSystemID: try #require(ProcurementLocation.amarr.solarSystemID),
              solarSystemName: "Amarr"
            )
          ],
          iskPerCubicMeter: 800,
          collateralRate: 0.005,
          minimumPrice: 5_000_000
        )
      ]
    }
    let basis = ProductionBasis(
      marketTaxes: MarketTaxConfiguration(
        traderCharacterID: 1,
        salesTaxRate: 0.05,
        brokerFeeRate: 0.01,
        calculation: feeCalculation(source: source)
      ),
      tradingLocations: usesRoute ? [main, home] : [],
      mainTradingLocationID: usesRoute ? main.id : nil,
      homeTradingLocationID: usesRoute ? home.id : nil,
      logistics: logistics
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: catalog,
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          41: [
            makeOrder(typeID: 41, side: .buy, price: 250_000_000),
            makeOrder(typeID: 41, side: .sell, price: 300_000_000),
          ],
          42: [makeOrder(typeID: 42, side: .sell, price: 100)],
        ],
        source: source
      ),
      adjustedPrices: [
        42: AdjustedPrice(typeID: 42, adjustedPrice: 50, averagePrice: 50)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0.01
        )
      ],
      sdeBuild: 1,
      salesTaxRate: basis.marketTaxes.effectiveSalesTaxRate,
      brokerFeeRate: basis.marketTaxes.effectiveBrokerFeeRate,
      logisticsChargeMode: chargeMode
    )

    let plan = try await IndustryPlanner().plan(
      input: "Finished Product 1 0 0 BPC 7000000",
      context: context
    )

    // 10 units × 20 m³ = 200 m³: courier-equivalent route 200 × 2,000 =
    // 400,000 without the former 1M rounding (29.11.2026); GDSO route
    // 200 × 800 = 160,000 (minimum 5M per single contract).
    let breakdown = try #require(plan.costBreakdown?.logistics)
    #expect(breakdown.legs.map(\.roundedCharge) == [expectedCharge])
    #expect(breakdown.total == expectedCharge)
    #expect(plan.logisticsChargeMode == chargeMode)
    #expect(breakdown.chargeMode == chargeMode)
    #expect(breakdown.roundingIncrement == 0)
    #expect((breakdown.legs.first?.route?.name) == (usesRoute ? "Jita -> Amarr" : "Main <-> Home"))
    #expect(
      (breakdown.legs.first?.chargedBy == LogisticsChargeBasis.minimumPrice)
        == (usesRoute && chargeMode == nil)
    )
  }

  @Test
  func roundTripLogisticsReturnsFinishedProductsToTheMainHub()
    async throws
  {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 601,
      productTypeID: 61,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 1,
        materials: [BlueprintMaterial(typeID: 62, quantity: 2)],
        products: [
          BlueprintProduct(typeID: 61, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let mainConfiguration = TradingLocationConfiguration(
      location: .jita,
      publicContractFeeRate: 0.03
    )
    let homeConfiguration = TradingLocationConfiguration(
      location: .amarr,
      publicContractFeeRate: 0.01
    )
    let coalitionLocation = ProcurementLocation(
      id: "structure:1040000000001",
      name: "Coalition Keepstar",
      locationID: 1_040_000_000_001,
      kind: .playerStructure,
      solarSystemID: 30_000_002,
      regionID: 10_000_001,
      ownerCorporationID: 98_000_001
    )
    let coalitionConfiguration = TradingLocationConfiguration(
      location: coalitionLocation,
      publicContractFeeRate: 0.02
    )
    let basis = ProductionBasis(
      tradingLocations: [
        mainConfiguration,
        homeConfiguration,
        coalitionConfiguration,
      ],
      mainTradingLocationID: mainConfiguration.id,
      homeTradingLocationID: homeConfiguration.id,
      coalitionTradingLocationID: coalitionConfiguration.id,
      logistics: LogisticsConfiguration(
        isEnabled: true,
        includeInboundMaterials: true,
        includeOutboundProducts: false,
        productionLocationName: ProcurementLocation.amarr.name,
        homeTradeHub: .jita,
        iskPerCubicMeter: 1
      )
    )
    let mainMarket = MarketOrderSnapshot(
      id: UUID(),
      regionID: EVEConstants.theForgeRegionID,
      locationID: EVEConstants.jitaIV4StationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [
        61: [
          makeOrder(typeID: 61, side: .buy, price: 100),
          makeOrder(typeID: 61, side: .sell, price: 110),
        ],
        62: [makeOrder(typeID: 62, side: .sell, price: 2)],
      ],
      source: source
    )
    let homeMarket = MarketOrderSnapshot(
      id: UUID(),
      regionID: ProcurementLocation.amarr.regionID ?? 0,
      locationID: ProcurementLocation.amarr.locationID ?? 0,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [
        61: [
          makeOrder(
            typeID: 61,
            side: .buy,
            price: 80,
            locationID: ProcurementLocation.amarr.locationID ?? 0,
            systemID: ProcurementLocation.amarr.solarSystemID ?? 0
          ),
          makeOrder(
            typeID: 61,
            side: .sell,
            price: 120,
            locationID: ProcurementLocation.amarr.locationID ?? 0,
            systemID: ProcurementLocation.amarr.solarSystemID ?? 0
          ),
        ]
      ],
      source: source
    )
    let coalitionMarket = MarketOrderSnapshot(
      id: UUID(),
      regionID: coalitionLocation.regionID ?? 0,
      locationID: coalitionLocation.locationID ?? 0,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [
        61: [
          makeOrder(
            typeID: 61,
            side: .buy,
            price: 70,
            locationID: coalitionLocation.locationID ?? 0,
            systemID: coalitionLocation.solarSystemID ?? 0
          ),
          makeOrder(
            typeID: 61,
            side: .sell,
            price: 130,
            locationID: coalitionLocation.locationID ?? 0,
            systemID: coalitionLocation.solarSystemID ?? 0
          ),
        ]
      ],
      source: source
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: FixtureCatalog(
        names: [61: "Round Trip Product", 62: "Round Trip Raw"],
        definitions: [61: product],
        packagedVolumes: [61: 10, 62: 5]
      ),
      market: mainMarket,
      homeMarket: homeMarket,
      coalitionMarket: coalitionMarket,
      mainContractReferences: publicContractReference(
        typeID: 61,
        unitPrice: 10_000,
        location: .jita
      ),
      homeContractReferences: publicContractReference(
        typeID: 61,
        unitPrice: 20_000,
        location: .amarr
      ),
      coalitionContractReferences: publicContractReference(
        typeID: 61,
        unitPrice: 30_000,
        location: coalitionLocation
      ),
      adjustedPrices: [
        62: AdjustedPrice(typeID: 62, adjustedPrice: 1, averagePrice: 1)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      defaultPurchaseLocation: .jita,
      sdeBuild: 1,
      salesTaxRate: 0.05,
      brokerFeeRate: 0.01,
      homeSalesTaxRate: 0.02,
      homeBrokerFeeRate: 0.03,
      coalitionSalesTaxRate: 0.04,
      coalitionBrokerFeeRate: 0.02
    )

    let plan = try await IndustryPlanner().plan(
      input: "Round Trip Product 1 0 0",
      context: context
    )
    let inboundLogistics = try #require(plan.costBreakdown?.logistics)
    let inbound = try #require(
      inboundLogistics.legs.first { $0.kind == .inboundMaterials }
    )
    let outboundLogistics = try #require(
      plan.immediateSale.outboundLogistics
    )
    let outbound = try #require(
      outboundLogistics.legs.first { $0.kind == .outboundProducts }
    )
    let homeImmediateSale = try #require(plan.homeImmediateSale)
    let homeListedSale = try #require(plan.homeListedSale)
    let homeContractSale = try #require(plan.homeContractSale)
    let mainContractSale = try #require(plan.mainContractSale)
    let coalitionImmediateSale = try #require(plan.coalitionImmediateSale)
    let coalitionListedSale = try #require(plan.coalitionListedSale)
    let coalitionContractSale = try #require(plan.coalitionContractSale)

    #expect(inboundLogistics.legs.count == 1)
    #expect(outboundLogistics.legs.count == 1)
    #expect(inbound.origin == ProcurementLocation.jita.name)
    #expect(inbound.destination == ProcurementLocation.amarr.name)
    #expect(outbound.origin == ProcurementLocation.amarr.name)
    #expect(outbound.destination == ProcurementLocation.jita.name)
    // 10 m³ × 1 ISK/m³ without the former 1M courier rounding (29.11.2026).
    #expect(inboundLogistics.total == 10)
    #expect(outboundLogistics.total == 10)
    #expect(plan.costBreakdown?.logisticsCost == 10)
    #expect(plan.immediateSale.outboundLogisticsCost == 10)
    #expect(plan.listedSale.outboundLogisticsCost == 10)
    #expect(homeImmediateSale.outboundLogisticsCost == 0)
    #expect(homeListedSale.outboundLogisticsCost == 0)
    #expect(homeContractSale.outboundLogisticsCost == 0)
    #expect(coalitionImmediateSale.outboundLogisticsCost == 10)
    #expect(coalitionListedSale.outboundLogisticsCost == 10)
    #expect(coalitionContractSale.outboundLogisticsCost == 10)
    #expect(
      plan.immediateSale.inboundLogisticsAssessment?.status == .calculated
    )
    #expect(
      plan.immediateSale.outboundLogisticsAssessment?.status == .calculated
    )
    #expect(
      homeContractSale.outboundLogisticsAssessment?.status == .notRequired
    )
    #expect(
      coalitionContractSale.outboundLogisticsAssessment?.status == .calculated
    )
    #expect(
      plan.immediateSale.totalCost
        == (plan.costBreakdown?.totalProductionCost ?? 0) + 10
    )
    #expect(homeImmediateSale.totalCost == plan.costBreakdown?.totalProductionCost)
    #expect(plan.immediateSale.grossRevenue == 100)
    #expect(homeImmediateSale.grossRevenue == 80)
    #expect(homeImmediateSale.salesTax == 1.6)
    #expect(homeListedSale.grossRevenue == 120)
    #expect(homeListedSale.salesTax == 2.4)
    #expect(abs((homeListedSale.brokerFee ?? 0) - 3.6) < 0.000_001)
    #expect(mainContractSale.grossRevenue == 10_000)
    #expect(mainContractSale.salesTax == 0)
    #expect(mainContractSale.brokerFee == 0)
    #expect(mainContractSale.contractFee == 300)
    #expect(mainContractSale.grossOrNetRevenue == 9_700)
    #expect(homeContractSale.grossRevenue == 20_000)
    #expect(homeContractSale.salesTax == 0)
    #expect(homeContractSale.brokerFee == 0)
    #expect(homeContractSale.contractFee == 200)
    #expect(homeContractSale.grossOrNetRevenue == 19_800)
    #expect(homeContractSale.totalCost == plan.costBreakdown?.totalProductionCost)
    #expect(coalitionImmediateSale.grossRevenue == 70)
    #expect(abs((coalitionImmediateSale.salesTax ?? 0) - 2.8) < 0.000_001)
    #expect(coalitionImmediateSale.brokerFee == 0)
    #expect(coalitionListedSale.grossRevenue == 130)
    #expect(abs((coalitionListedSale.salesTax ?? 0) - 5.2) < 0.000_001)
    #expect(abs((coalitionListedSale.brokerFee ?? 0) - 2.6) < 0.000_001)
    #expect(coalitionContractSale.grossRevenue == 30_000)
    #expect(coalitionContractSale.salesTax == 0)
    #expect(coalitionContractSale.brokerFee == 0)
    #expect(coalitionContractSale.contractFee == 600)
    #expect(coalitionContractSale.grossOrNetRevenue == 29_400)
    #expect(
      coalitionContractSale.totalCost
        == (plan.costBreakdown?.totalProductionCost ?? 0) + 10
    )

    var jumpBasis = basis
    jumpBasis.logistics.jumpFreighter = JumpFreighterLogisticsConfiguration(
      isEnabled: true,
      hull: .ark,
      usableCargoCapacityM3: 350_000
    )
    var jumpOrders = mainMarket.ordersByType
    for (index, isotope) in JumpFuelIsotope.allCases.enumerated() {
      jumpOrders[isotope.typeID] = [
        makeOrder(
          typeID: isotope.typeID,
          side: .sell,
          price: Double(index + 1)
        )
      ]
    }
    let jumpMarket = MarketOrderSnapshot(
      id: UUID(),
      regionID: mainMarket.regionID,
      locationID: mainMarket.locationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: jumpOrders,
      source: source
    )
    let pilot = JumpFreighterPilot(
      characterID: 42,
      characterName: "Xanira",
      jumpDriveCalibrationLevel: 5,
      jumpFuelConservationLevel: 5,
      jumpFreightersLevel: 5,
      skillSource: source
    )
    let routeURL = try #require(
      URL(string: "https://evemaps.dotlan.net/jump/Ark,555/Amarr:C-J6MT")
    )
    let route = JumpRouteSnapshot(
      request: JumpRouteRequest(
        originSystemName: "Amarr",
        destinationSystemName: "C-J6MT",
        hull: .ark,
        pilot: pilot
      ),
      legs: [
        JumpRouteLeg(
          originSystemName: "Amarr",
          destinationSystemName: "C-J6MT",
          distanceLightYears: 20.314,
          isotopeQuantity: 44_690
        )
      ],
      totalDistanceLightYears: 20.314,
      isotope: .helium,
      isotopeQuantityPerFlight: 44_690,
      isotopeVolumePerFlightM3: 1_341,
      sourceURL: routeURL,
      source: SourceIdentity(provider: "DOTLAN", version: "fixture")
    )
    // Home → Coalition jumps with the own Jump Freighter along the resolved
    // route; the average of the four Main Hub isotope prices is 2.5 ISK.
    let selfJumpBasis = LogisticsTestSupport.withSelfJump(
      LogisticsTestSupport.withCourierEquivalent(jumpBasis),
      leg: .homeToCoalition,
      tariff: LogisticsTestSupport.selfJumpTariff(
        route: route,
        usableCargoCapacityM3: 350_000,
        isotopePrices: [1, 2, 3, 4]
      )
    )
    let jumpContext = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: selfJumpBasis,
      catalog: FixtureCatalog(
        names: [61: "Round Trip Product", 62: "Round Trip Raw"],
        definitions: [61: product],
        packagedVolumes: [61: 10, 62: 5]
      ),
      market: jumpMarket,
      homeMarket: homeMarket,
      coalitionMarket: coalitionMarket,
      adjustedPrices: [
        62: AdjustedPrice(typeID: 62, adjustedPrice: 1, averagePrice: 1)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      defaultPurchaseLocation: .jita,
      sdeBuild: 1,
      salesTaxRate: 0.05,
      brokerFeeRate: 0.01,
      homeSalesTaxRate: 0.02,
      homeBrokerFeeRate: 0.03,
      coalitionSalesTaxRate: 0.04,
      coalitionBrokerFeeRate: 0.02,
      jumpFreighterRoute: Sourced(
        state: .fresh,
        value: route,
        source: route.source
      )
    )
    let jumpPlan = try await IndustryPlanner().plan(
      input: "Round Trip Product 1 0 0",
      context: jumpContext
    )
    let jumpAssessment = try #require(
      jumpPlan.coalitionImmediateSale?.outboundLogisticsAssessment
    )
    #expect(jumpAssessment.status == .calculated)
    #expect(jumpAssessment.jumpFreighter?.flights.count == 1)
    #expect(jumpAssessment.jumpFreighter?.averageIsotopeUnitPrice == 2.5)
    #expect(jumpAssessment.cost == 111_725)
    #expect(jumpPlan.coalitionImmediateSale?.outboundLogisticsCost == 111_725)

    let capitalProduct = CapitalSelfJumpProduct(
      typeID: 61,
      name: "Rorqual",
      groupName: "Capital Industrial Ship"
    )
    let capitalRequest = CapitalJumpRouteRequest(
      originSystemName: "Amarr",
      destinationSystemName: "C-J6MT",
      capitalTypeID: capitalProduct.typeID,
      capitalName: capitalProduct.name,
      pilot: pilot
    )
    let capitalRoute = CapitalJumpRouteSnapshot(
      request: capitalRequest,
      legs: [
        JumpRouteLeg(
          originSystemName: "Amarr",
          destinationSystemName: "C-J6MT",
          distanceLightYears: 20.314,
          isotopeQuantity: 100
        )
      ],
      totalDistanceLightYears: 20.314,
      isotope: .oxygen,
      isotopeQuantityPerHull: 100,
      isotopeVolumePerHullM3: 3,
      sourceURL: try #require(
        URL(string: "https://evemaps.dotlan.net/jump/Rorqual,550/Amarr:C-J6MT")
      ),
      source: SourceIdentity(provider: "DOTLAN", version: "fixture")
    )
    let capitalContext = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(jumpBasis),
      catalog: FixtureCatalog(
        names: [61: "Rorqual", 62: "Round Trip Raw"],
        definitions: [61: product],
        classifications: [
          61: IndustryItemClassification(
            categoryName: "Ship",
            groupName: "Capital Industrial Ship",
            manufacturingCategory: .capital
          )
        ],
        packagedVolumes: [61: 1_300_000, 62: 5]
      ),
      market: jumpMarket,
      homeMarket: homeMarket,
      coalitionMarket: coalitionMarket,
      adjustedPrices: [
        62: AdjustedPrice(typeID: 62, adjustedPrice: 1, averagePrice: 1)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      defaultPurchaseLocation: .jita,
      sdeBuild: 1,
      salesTaxRate: 0.05,
      brokerFeeRate: 0.01,
      homeSalesTaxRate: 0.02,
      homeBrokerFeeRate: 0.03,
      coalitionSalesTaxRate: 0.04,
      coalitionBrokerFeeRate: 0.02,
      // Cargo to the Coalition Hub uses the service route; the produced
      // capital still jumps on its own hull (owner decision 29.11.2026).
      capitalJumpRoutes: [
        capitalProduct.typeID: Sourced(
          state: .fresh,
          value: capitalRoute,
          source: capitalRoute.source
        )
      ]
    )
    let capitalPlan = try await IndustryPlanner().plan(
      input: "Rorqual 1 0 0",
      context: capitalContext
    )
    let capitalAssessment = try #require(
      capitalPlan.coalitionImmediateSale?.outboundLogisticsAssessment
    )
    #expect(capitalAssessment.status == .calculated)
    #expect(capitalAssessment.jumpFreighter == nil)
    #expect(capitalAssessment.selfJumpingCapitals?.jumps.count == 1)
    #expect(capitalAssessment.selfJumpingCapitals?.jumps.first?.quantity == 1)
    #expect(capitalAssessment.cost == 250)
  }

  @Test
  func identicalMainAndHomeHubRemoveAllTransportWithoutRequiringARate()
    async throws
  {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 611,
      productTypeID: 63,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 1,
        materials: [BlueprintMaterial(typeID: 64, quantity: 1)],
        products: [BlueprintProduct(typeID: 63, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let sharedConfiguration = TradingLocationConfiguration(location: .jita)
    let basis = ProductionBasis(
      tradingLocations: [sharedConfiguration],
      mainTradingLocationID: sharedConfiguration.id,
      homeTradingLocationID: sharedConfiguration.id,
      logistics: LogisticsConfiguration(
        isEnabled: true,
        includeInboundMaterials: true,
        iskPerCubicMeter: nil
      )
    )
    let market = MarketOrderSnapshot(
      id: UUID(),
      regionID: EVEConstants.theForgeRegionID,
      locationID: EVEConstants.jitaIV4StationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [
        63: [
          makeOrder(typeID: 63, side: .buy, price: 10),
          makeOrder(typeID: 63, side: .sell, price: 11),
        ],
        64: [makeOrder(typeID: 64, side: .sell, price: 1)],
      ],
      source: source
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: FixtureCatalog(
        names: [63: "Local Product", 64: "Local Raw"],
        definitions: [63: product],
        packagedVolumes: [63: 1, 64: 1]
      ),
      market: market,
      homeMarket: market,
      adjustedPrices: [
        64: AdjustedPrice(typeID: 64, adjustedPrice: 1, averagePrice: 1)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      sdeBuild: 1,
      salesTaxRate: 0,
      brokerFeeRate: 0,
      homeSalesTaxRate: 0,
      homeBrokerFeeRate: 0
    )

    let plan = try await IndustryPlanner().plan(
      input: "Local Product 1 0 0",
      context: context
    )

    #expect(basis.mainAndHomeAreIdentical)
    #expect(plan.costBreakdown?.logistics == nil)
    #expect(plan.costBreakdown?.logisticsCost == 0)
    #expect(plan.immediateSale.outboundLogistics == nil)
    #expect(plan.immediateSale.outboundLogisticsCost == 0)
    #expect(plan.homeImmediateSale?.outboundLogisticsCost == 0)
    #expect(plan.immediateSale.totalCost == plan.homeImmediateSale?.totalCost)
    #expect(
      !plan.warnings.contains { $0.code == "logistics.missing-volume-rate" }
    )
  }

  @Test
  func restrictedCapitalCannotReturnToMainButRemainsSellableAtHome()
    async throws
  {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 701,
      productTypeID: 71,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 1,
        materials: [BlueprintMaterial(typeID: 72, quantity: 1)],
        products: [BlueprintProduct(typeID: 71, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let mainConfiguration = TradingLocationConfiguration(location: .jita)
    let homeLocation = ProcurementLocation(
      id: "structure:1040000000071",
      name: "Nullsec Home Keepstar",
      locationID: 1_040_000_000_071,
      kind: .playerStructure,
      solarSystemID: 30_000_071,
      regionID: 10_000_071
    )
    let homeConfiguration = TradingLocationConfiguration(
      location: homeLocation
    )
    let basis = ProductionBasis(
      tradingLocations: [mainConfiguration, homeConfiguration],
      mainTradingLocationID: mainConfiguration.id,
      homeTradingLocationID: homeConfiguration.id,
      logistics: LogisticsConfiguration(
        isEnabled: true,
        productionLocationName: homeLocation.name,
        homeTradeHub: .jita,
        iskPerCubicMeter: 1
      )
    )
    let mainMarket = MarketOrderSnapshot(
      id: UUID(),
      regionID: EVEConstants.theForgeRegionID,
      locationID: EVEConstants.jitaIV4StationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [
        71: [makeOrder(typeID: 71, side: .buy, price: 1_000_000)],
        72: [makeOrder(typeID: 72, side: .sell, price: 1)],
      ],
      source: source
    )
    let homeMarket = MarketOrderSnapshot(
      id: UUID(),
      regionID: homeLocation.regionID ?? 0,
      locationID: homeLocation.locationID ?? 0,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [
        71: [
          makeOrder(
            typeID: 71,
            side: .buy,
            price: 2_000_000,
            locationID: homeLocation.locationID ?? 0,
            systemID: homeLocation.solarSystemID ?? 0
          ),
          makeOrder(
            typeID: 71,
            side: .sell,
            price: 2_100_000,
            locationID: homeLocation.locationID ?? 0,
            systemID: homeLocation.solarSystemID ?? 0
          ),
        ]
      ],
      source: source
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: FixtureCatalog(
        names: [71: "Fixture Dreadnought", 72: "Capital Material"],
        definitions: [71: product],
        classifications: [
          71: IndustryItemClassification(
            categoryName: "Ship",
            groupName: "Dreadnought",
            manufacturingCategory: .capital
          )
        ],
        packagedVolumes: [71: 100_000, 72: 1]
      ),
      market: mainMarket,
      homeMarket: homeMarket,
      homeContractReferences: publicContractReference(
        typeID: 71,
        unitPrice: 2_200_000,
        location: homeLocation
      ),
      adjustedPrices: [
        72: AdjustedPrice(typeID: 72, adjustedPrice: 1, averagePrice: 1)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      sdeBuild: 1,
      salesTaxRate: 0.05,
      brokerFeeRate: 0.01,
      homeSalesTaxRate: 0.05,
      homeBrokerFeeRate: 0.01
    )

    let plan = try await IndustryPlanner().plan(
      input: "Fixture Dreadnought 1 0 0",
      context: context
    )
    let homeImmediate = try #require(plan.homeImmediateSale)
    let homeContract = try #require(plan.homeContractSale)

    #expect(plan.immediateSale.grossRevenue == nil)
    #expect(plan.listedSale.grossRevenue == nil)
    #expect(plan.listedSale.salesTaxRate == 0.05)
    #expect(plan.listedSale.brokerFeeRate == nil)
    #expect(plan.listedSale.brokerFeeIsApplicable == false)
    #expect(
      plan.immediateSale.outboundLogisticsAssessment?.status == .prohibited
    )
    #expect(plan.immediateSale.totalCost == nil)
    #expect(plan.immediateSale.profit == nil)
    #expect(homeImmediate.grossRevenue == 2_000_000)
    #expect(homeImmediate.outboundLogisticsAssessment?.status == .notRequired)
    #expect(homeContract.grossRevenue == 2_200_000)
    #expect(homeContract.salesTax == 0)
    #expect(homeContract.brokerFee == 0)
    #expect(homeContract.contractFee == nil)
    #expect(homeContract.grossOrNetRevenue == 2_200_000)
    #expect(homeContract.profit != nil)
    #expect(homeContract.hasPendingPublicContractFee)
    let overviewProjection = try #require(
      ProductionOverviewProjector.projection(
        for: plan.requests[0].id,
        in: plan
      )
    )
    #expect(overviewProjection.salesTaxRate == 0.05)
    #expect(overviewProjection.brokerFeeRate == nil)
    #expect(!overviewProjection.brokerFeeIsApplicable)
    var legacyObject = try #require(
      JSONSerialization.jsonObject(
        with: JSONEncoder().encode(plan)
      ) as? [String: Any]
    )
    for scenarioKey in [
      "immediateSale",
      "listedSale",
      "homeImmediateSale",
      "homeListedSale",
    ] {
      guard var scenario = legacyObject[scenarioKey] as? [String: Any] else {
        continue
      }
      scenario.removeValue(forKey: "salesTaxRate")
      scenario.removeValue(forKey: "brokerFeeRate")
      scenario.removeValue(forKey: "brokerFeeIsApplicable")
      legacyObject[scenarioKey] = scenario
    }
    let legacyPlan = try JSONDecoder().decode(
      IndustryPlanSnapshot.self,
      from: JSONSerialization.data(withJSONObject: legacyObject)
    )
    let legacyProjection = try #require(
      ProductionOverviewProjector.projection(
        for: legacyPlan.requests[0].id,
        in: legacyPlan
      )
    )
    #expect(legacyProjection.salesTaxRate == 0.05)
    #expect(legacyProjection.brokerFeeRate == nil)
    #expect(!legacyProjection.brokerFeeIsApplicable)
    #expect(
      plan.warnings.contains { $0.code == "logistics.capital-highsec-prohibited" }
    )
  }

  @Test
  func freightersRemainHighSecurityTransferExceptions() {
    let restricted = PlanNode(
      id: UUID(),
      typeID: 1,
      name: "Fixture Dreadnought",
      requestedQuantity: 1,
      requiredQuantity: 1,
      action: .produce,
      activity: .manufacturing,
      runs: 1,
      materialEfficiency: 0,
      timeEfficiency: 0,
      manufacturingCategory: .capital,
      sourceCategory: "Ship",
      sourceGroup: "Dreadnought",
      children: [],
      topLevelRequestID: UUID()
    )
    let freighter = PlanNode(
      id: UUID(),
      typeID: 2,
      name: "Fixture Freighter",
      requestedQuantity: 1,
      requiredQuantity: 1,
      action: .produce,
      activity: .manufacturing,
      runs: 1,
      materialEfficiency: 0,
      timeEfficiency: 0,
      manufacturingCategory: .capital,
      sourceCategory: "Ship",
      sourceGroup: "Freighter",
      children: [],
      topLevelRequestID: UUID()
    )
    let jumpFreighter = PlanNode(
      id: UUID(),
      typeID: 3,
      name: "Fixture Jump Freighter",
      requestedQuantity: 1,
      requiredQuantity: 1,
      action: .produce,
      activity: .manufacturing,
      runs: 1,
      materialEfficiency: 0,
      timeEfficiency: 0,
      manufacturingCategory: .capital,
      sourceCategory: "Ship",
      sourceGroup: "Jump Freighter",
      children: [],
      topLevelRequestID: UUID()
    )

    #expect(HighSecurityCapitalTransferPolicy.isRestrictedCapital(restricted))
    #expect(!HighSecurityCapitalTransferPolicy.isRestrictedCapital(freighter))
    #expect(!HighSecurityCapitalTransferPolicy.isRestrictedCapital(jumpFreighter))
  }

  @Test
  func transportsAllPurchasedRawMaterialsFromMainHubToProduction()
    async throws
  {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 701,
      productTypeID: 71,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 1,
        materials: [
          BlueprintMaterial(typeID: 72, quantity: 2),
          BlueprintMaterial(typeID: 73, quantity: 3),
        ],
        products: [
          BlueprintProduct(typeID: 71, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let basis = ProductionBasis(
      logistics: LogisticsConfiguration(
        isEnabled: true,
        productionLocationName: "UALX Production",
        homeTradeHub: .jita,
        iskPerCubicMeter: 10
      )
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: FixtureCatalog(
        names: [71: "Product", 72: "Amarr Raw", 73: "Local Raw"],
        definitions: [71: product],
        packagedVolumes: [72: 10, 73: 20]
      ),
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          71: [
            makeOrder(typeID: 71, side: .buy, price: 100),
            makeOrder(typeID: 71, side: .sell, price: 110),
          ],
          72: [makeOrder(typeID: 72, side: .sell, price: 4)],
          73: [makeOrder(typeID: 73, side: .sell, price: 5)],
        ],
        source: source
      ),
      adjustedPrices: [
        72: AdjustedPrice(typeID: 72, adjustedPrice: 1, averagePrice: 1),
        73: AdjustedPrice(typeID: 73, adjustedPrice: 1, averagePrice: 1),
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      procurementPreferences: [
        72: MaterialProcurementPreference(
          supplyMode: .buy,
          purchaseLocation: .amarr
        ),
        73: MaterialProcurementPreference(
          supplyMode: .buy,
          purchaseLocation: .jita
        ),
      ],
      sdeBuild: 1
    )

    let plan = try await IndustryPlanner().plan(
      input: "Product 1 0 0",
      context: context
    )

    let logistics = try #require(plan.costBreakdown?.logistics)
    #expect(logistics.legs.count == 1)
    #expect(logistics.legs[0].origin == ProcurementLocation.jita.name)
    #expect(logistics.legs[0].destination == "UALX Production")
    #expect(plan.materialCost == 23)
  }

  @Test
  func recommendsBuildAndShowsSavingsForTheCompleteRequiredQuantity()
    async throws
  {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let component = BlueprintDefinition(
      blueprintTypeID: 902,
      productTypeID: 92,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 93, quantity: 3)],
        products: [BlueprintProduct(typeID: 92, quantity: 2, probability: nil)]
      ),
      source: source
    )
    let product = BlueprintDefinition(
      blueprintTypeID: 901,
      productTypeID: 91,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 92, quantity: 5)],
        products: [BlueprintProduct(typeID: 91, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let manufacturingService = IndustryServiceModuleConfiguration(
      definition: IndustryServiceModuleDefinition(
        typeID: 9_001,
        name: "Fixture Manufacturing Service",
        activities: [.manufacturing],
        source: source
      )
    )
    let manufacturingSystem = ActivitySystemConfiguration(
      activity: .manufacturing,
      solarSystemID: EVEConstants.jitaSystemID,
      solarSystemName: "Jita",
      regionID: EVEConstants.theForgeRegionID,
      securityStatus: 0.9,
      securityClass: "highsec"
    )
    let basis = ProductionBasis(
      manufacturingSystems: [manufacturingSystem],
      logistics: LogisticsConfiguration(
        isEnabled: true,
        productionLocationName: "Production",
        homeTradeHub: .jita,
        iskPerCubicMeter: 1
      ),
      structures: [
        ConfiguredIndustryStructure(
          name: "Production",
          kind: .custom,
          manufacturingSystemID: manufacturingSystem.id,
          securityBand: .highSecurity,
          facilityTaxRate: 0,
          serviceModules: [manufacturingService],
          source: .manual
        )
      ]
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: FixtureCatalog(
        names: [91: "Product", 92: "Component", 93: "Raw"],
        definitions: [91: product, 92: component],
        packagedVolumes: [92: 1, 93: 1]
      ),
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          91: [
            makeOrder(typeID: 91, side: .buy, price: 5_000_000),
            makeOrder(typeID: 91, side: .sell, price: 6_000_000),
          ],
          92: [makeOrder(typeID: 92, side: .sell, price: 500_000)],
          93: [makeOrder(typeID: 93, side: .sell, price: 10)],
        ],
        source: source
      ),
      adjustedPrices: [
        92: AdjustedPrice(typeID: 92, adjustedPrice: 1, averagePrice: 1),
        93: AdjustedPrice(typeID: 93, adjustedPrice: 1, averagePrice: 1),
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      defaultPurchaseLocation: .jita,
      sdeBuild: 1
    )

    let plan = try await IndustryPlanner().plan(
      input: "Product 1 0 0",
      context: context
    )

    let componentMaterial = try #require(
      plan.materials.first { $0.typeID == 92 }
    )
    let analysis = try #require(componentMaterial.makeOrBuyAnalysis)
    #expect(analysis.requiredQuantity == 5)
    #expect(analysis.productionRuns == 3)
    #expect(analysis.producedQuantity == 6)
    #expect(analysis.purchaseQuote.filledQuantity == 5)
    #expect(analysis.purchaseQuote.isComplete)
    // Courier-equivalent service route without the former 1M rounding
    // (29.11.2026): purchase 2.5M + 0.5 % collateral; build 9 m³ × 1 ISK.
    #expect(analysis.purchaseTotalCost == 2_512_500)
    #expect(analysis.buildMaterialCost == 90)
    #expect(analysis.buildLogisticsCost == 9)
    #expect(analysis.buildInstallationCost == 0.36)
    #expect(analysis.buildTotalCost == 99.36)
    #expect(analysis.recommendation == .produce)
    #expect(analysis.savings == 2_512_400.64)

    let produceApplication = MakeOrBuyRecommendationApplication(
      materials: plan.materials,
      existingPreferences: [
        92: MaterialProcurementPreference(
          supplyMode: .warehouse,
          purchaseLocation: .amarr
        )
      ],
      mainHub: .jita
    )
    #expect(produceApplication.appliedCount == 1)
    #expect(produceApplication.produceCount == 1)
    #expect(produceApplication.buyCount == 0)
    #expect(produceApplication.unavailableCount == 0)
    #expect(produceApplication.preferences[92]?.supplyMode == .produce)
    #expect(produceApplication.preferences[92]?.purchaseLocation == .jita)

    let buyContext = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: FixtureCatalog(
        names: [91: "Product", 92: "Component", 93: "Raw"],
        definitions: [91: product, 92: component],
        packagedVolumes: [92: 1, 93: 1]
      ),
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          91: [makeOrder(typeID: 91, side: .sell, price: 6_000_000)],
          92: [makeOrder(typeID: 92, side: .sell, price: 500_000)],
          93: [makeOrder(typeID: 93, side: .sell, price: 500_000)],
        ],
        source: source
      ),
      adjustedPrices: [
        92: AdjustedPrice(typeID: 92, adjustedPrice: 1, averagePrice: 1),
        93: AdjustedPrice(typeID: 93, adjustedPrice: 1, averagePrice: 1),
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      defaultPurchaseLocation: .jita,
      sdeBuild: 1
    )
    let buyPlan = try await IndustryPlanner().plan(
      input: "Product 1 0 0",
      context: buyContext
    )
    let buyAnalysis = try #require(
      buyPlan.materials.first { $0.typeID == 92 }?.makeOrBuyAnalysis
    )
    #expect(buyAnalysis.recommendation == .buy)
    // Build: 4.5M material + 0.5 % collateral (22,500) + 0.36 installation.
    #expect(buyAnalysis.buildTotalCost == 4_522_500.36)
    #expect(buyAnalysis.purchaseTotalCost == 2_512_500)
    #expect(abs((buyAnalysis.savings ?? 0) - 2_010_000.36) < 0.001)

    let buyApplication = MakeOrBuyRecommendationApplication(
      materials: buyPlan.materials,
      existingPreferences: [
        92: MaterialProcurementPreference(
          supplyMode: .warehouse,
          purchaseLocation: .amarr
        ),
        999: MaterialProcurementPreference(
          supplyMode: .warehouse,
          purchaseLocation: .amarr
        ),
      ],
      mainHub: .jita
    )
    #expect(buyApplication.appliedCount == 1)
    #expect(buyApplication.produceCount == 0)
    #expect(buyApplication.buyCount == 1)
    #expect(buyApplication.preferences[92]?.supplyMode == .buy)
    #expect(buyApplication.preferences[92]?.purchaseLocation == .jita)
    #expect(buyApplication.preferences[999]?.supplyMode == .warehouse)
    #expect(buyApplication.preferences[999]?.purchaseLocation == .amarr)

    // The same cheaper purchase is impossible once the packaged item exceeds the 350,000 m³
    // transport limit (e.g. a freighter hull): the component must be built at the facility.
    let oversizedContext = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: FixtureCatalog(
        names: [91: "Product", 92: "Component", 93: "Raw"],
        definitions: [91: product, 92: component],
        packagedVolumes: [92: 400_000, 93: 1]
      ),
      market: buyContext.market,
      adjustedPrices: buyContext.adjustedPrices,
      systemIndices: buyContext.systemIndices,
      defaultPurchaseLocation: .jita,
      sdeBuild: 1
    )
    let oversizedPlan = try await IndustryPlanner().plan(
      input: "Product 1 0 0",
      context: oversizedContext
    )
    let oversizedAnalysis = try #require(
      oversizedPlan.materials.first { $0.typeID == 92 }?.makeOrBuyAnalysis
    )
    #expect(oversizedAnalysis.recommendation == .produce)
    #expect(oversizedAnalysis.purchaseTotalCost == nil)
    #expect(oversizedAnalysis.purchaseLogisticsCost == nil)
    #expect(oversizedAnalysis.savings == nil)
    #expect(oversizedAnalysis.buildTotalCost == 4_522_500.36)
    #expect(
      oversizedAnalysis.warnings.contains { $0.code == "make-or-buy.purchase-not-transportable" })
    let oversizedApplication = MakeOrBuyRecommendationApplication(
      materials: oversizedPlan.materials,
      existingPreferences: [:],
      mainHub: .jita
    )
    #expect(oversizedApplication.preferences[92]?.supplyMode == .produce)
  }

  @Test
  func neverRecommendsBuyingWhenMainHubDepthCannotFillTheQuantity()
    async throws
  {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let component = BlueprintDefinition(
      blueprintTypeID: 912,
      productTypeID: 112,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .reaction,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 113, quantity: 1)],
        products: [BlueprintProduct(typeID: 112, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let product = BlueprintDefinition(
      blueprintTypeID: 911,
      productTypeID: 111,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 112, quantity: 5)],
        products: [BlueprintProduct(typeID: 111, quantity: 1, probability: nil)]
      ),
      source: source
    )
    let limitedOrder = MarketOrder(
      id: 9_120,
      typeID: 112,
      locationID: EVEConstants.jitaIV4StationID,
      systemID: EVEConstants.jitaSystemID,
      side: .sell,
      price: 100,
      volumeRemaining: 4,
      minimumVolume: 1,
      issued: .now
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      reactionProfile: ReactionProfile(
        structureName: "Reaction Facility",
        manualEffectiveMaterialMultiplier: 1,
        manualEffectiveTimeMultiplier: 1,
        manualEffectiveJobCostMultiplier: 1
      ),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(ProductionBasis(
        logistics: LogisticsConfiguration(
          isEnabled: true,
          productionLocationName: "Production",
          homeTradeHub: .jita,
          iskPerCubicMeter: 1
        )
      )),
      catalog: FixtureCatalog(
        names: [111: "Product", 112: "Reaction Intermediate", 113: "Moon Input"],
        definitions: [111: product, 112: component],
        packagedVolumes: [112: 1, 113: 1]
      ),
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          111: [makeOrder(typeID: 111, side: .sell, price: 1_000)],
          112: [limitedOrder],
          113: [makeOrder(typeID: 113, side: .sell, price: 1)],
        ],
        source: source
      ),
      adjustedPrices: [
        112: AdjustedPrice(typeID: 112, adjustedPrice: 1, averagePrice: 1),
        113: AdjustedPrice(typeID: 113, adjustedPrice: 1, averagePrice: 1),
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        ),
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .reaction,
          costIndex: 0
        ),
      ],
      sdeBuild: 1
    )

    let plan = try await IndustryPlanner().plan(
      input: "Product 1 0 0",
      context: context
    )
    let analysis = try #require(
      plan.materials.first { $0.typeID == 112 }?.makeOrBuyAnalysis
    )
    #expect(analysis.purchaseQuote.filledQuantity == 4)
    #expect(analysis.purchaseQuote.total == nil)
    #expect(analysis.purchaseTotalCost == nil)
    #expect(analysis.recommendation == .unavailable)
    #expect(
      analysis.warnings.contains { $0.code == "market.insufficient-depth" }
    )

    let application = MakeOrBuyRecommendationApplication(
      materials: plan.materials,
      existingPreferences: [
        112: MaterialProcurementPreference(
          supplyMode: .warehouse,
          purchaseLocation: .amarr
        )
      ],
      mainHub: .jita
    )
    #expect(!application.hasApplicableRecommendations)
    #expect(application.unavailableCount == 1)
    #expect(application.preferences[112]?.supplyMode == .warehouse)
    #expect(application.preferences[112]?.purchaseLocation == .amarr)
  }

  @Test
  func tenRepackagedHulksUseOne37500CubicMeterContract() throws {
    let result = LogisticsCostCalculator.calculateLegs(
      kind: .outboundProducts,
      origin: "Production",
      destination: "Main Hub",
      cargo: [
        LogisticsCargoItem(
          typeID: 22_544,
          quantity: 10,
          collateral: 100_000_000,
          packagedVolumePerUnit: 3_750
        )
      ],
      iskPerCubicMeter: 100,
      maximumContractVolumeM3: 350_000
    )

    #expect(result.legs.count == 1)
    let leg = try #require(result.legs.first)
    #expect(leg.contractCount == 1)
    #expect(leg.cargoVolumeM3 == 37_500)
    #expect(leg.volumeCharge == 3_750_000)
    #expect(leg.roundedCharge == 4_000_000)
    #expect(result.warnings.isEmpty)
  }

  @Test
  func automaticallySplitsOversizedCargoIntoMultipleContracts() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 501,
      productTypeID: 51,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 1,
        materials: [BlueprintMaterial(typeID: 52, quantity: 383)],
        products: [
          BlueprintProduct(typeID: 51, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let catalog = FixtureCatalog(
      names: [51: "Finished Product", 52: "Bulky Material"],
      definitions: [51: product],
      packagedVolumes: [52: 1_000]
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(ProductionBasis(
        logistics: LogisticsConfiguration(
          isEnabled: true,
          includeInboundMaterials: true,
          includeOutboundProducts: false,
          iskPerCubicMeter: 10
        )
      )),
      catalog: catalog,
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          51: [
            makeOrder(typeID: 51, side: .buy, price: 10),
            makeOrder(typeID: 51, side: .sell, price: 11),
          ],
          52: [makeOrder(typeID: 52, side: .sell, price: 1_000)],
        ],
        source: source
      ),
      adjustedPrices: [
        52: AdjustedPrice(typeID: 52, adjustedPrice: 1, averagePrice: 1)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      sdeBuild: 1
    )

    let plan = try await IndustryPlanner().plan(
      input: "Finished Product 1 0 0",
      context: context
    )

    let logistics = try #require(plan.costBreakdown?.logistics)
    #expect(logistics.legs.count == 2)
    #expect(logistics.legs.map(\.cargoVolumeM3) == [350_000, 33_000])
    #expect(logistics.legs.map(\.contractNumber) == [1, 2])
    #expect(logistics.legs.allSatisfy { $0.contractCount == 2 })
    // 350,000 m³ and 33,000 m³ × 10 ISK without the former 1M rounding.
    #expect(logistics.legs.map(\.roundedCharge) == [3_500_000, 330_000])
    #expect(
      logistics.legs.flatMap(\.cargoItems).map(\.name)
        == ["Bulky Material", "Bulky Material"]
    )
    #expect(
      logistics.legs.flatMap(\.cargoItems).reduce(0) { $0 + $1.quantity }
        == 383
    )
    #expect(
      zip(logistics.legs, logistics.legs.flatMap(\.cargoItems)).allSatisfy {
        pair in
        abs(pair.0.cargoVolumeM3 - pair.1.volumeM3) < 0.000_001
      }
    )
    #expect(logistics.total == 3_830_000)
    #expect(
      !plan.warnings.contains { $0.code == "logistics.contracts-split" }
    )
    #expect(plan.immediateSale.inboundLogisticsAssessment?.reason == nil)
  }

  @Test
  func decodesHistoricalLogisticsLegWithoutCargoLines() throws {
    let leg = LogisticsCostLeg(
      kind: .inboundMaterials,
      origin: "Jita IV - Moon 4",
      destination: "Darfnor",
      cargoVolumeM3: 1_000,
      collateral: 10_000,
      volumeCharge: 2_000,
      collateralCharge: 50,
      chargedBy: .volume,
      unroundedCharge: 2_000,
      roundedCharge: 1_000_000,
      cargo: [
        LogisticsCargoLine(
          typeID: 34,
          name: "Tritanium",
          quantity: 10_000,
          volumeM3: 1_000,
          collateral: 10_000
        )
      ]
    )
    let encoded = try JSONEncoder().encode(leg)
    var object = try #require(
      JSONSerialization.jsonObject(with: encoded) as? [String: Any]
    )
    object.removeValue(forKey: "cargo")

    let historical = try JSONDecoder().decode(
      LogisticsCostLeg.self,
      from: JSONSerialization.data(withJSONObject: object)
    )

    #expect(historical.cargo == nil)
    #expect(historical.cargoItems.isEmpty)
  }

  @Test
  func rejectsOneItemThatCannotFitInsideAContract() async throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let product = BlueprintDefinition(
      blueprintTypeID: 601,
      productTypeID: 61,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 1,
        materials: [BlueprintMaterial(typeID: 62, quantity: 1)],
        products: [
          BlueprintProduct(typeID: 61, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let catalog = FixtureCatalog(
      names: [61: "Oversized Product", 62: "Oversized Material"],
      definitions: [61: product],
      packagedVolumes: [61: 350_001, 62: 350_001]
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(ProductionBasis(
        logistics: LogisticsConfiguration(
          isEnabled: true,
          includeInboundMaterials: true,
          includeOutboundProducts: false,
          iskPerCubicMeter: 1
        )
      )),
      catalog: catalog,
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          61: [
            makeOrder(typeID: 61, side: .buy, price: 10),
            makeOrder(typeID: 61, side: .sell, price: 11),
          ],
          62: [makeOrder(typeID: 62, side: .sell, price: 1)],
        ],
        source: source
      ),
      adjustedPrices: [
        62: AdjustedPrice(typeID: 62, adjustedPrice: 1, averagePrice: 1)
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      sdeBuild: 1,
      salesTaxRate: 0,
      brokerFeeRate: 0
    )

    let plan = try await IndustryPlanner().plan(
      input: "Oversized Product 1 0 0",
      context: context
    )

    #expect(plan.costBreakdown?.logistics == nil)
    #expect(plan.costBreakdown?.totalProductionCost == nil)
    #expect(plan.productionCostPerOutputUnit == nil)
    #expect(
      plan.immediateSale.inboundLogisticsAssessment?.status
        == .manualTransferRequired
    )
    #expect(
      plan.immediateSale.outboundLogisticsAssessment?.status
        == .manualTransferRequired
    )
    #expect(
      plan.immediateSale.totalCost
        == plan.costBreakdown?.productionCostBeforeLogistics
    )
    #expect(plan.immediateSale.profit != nil)
    #expect(plan.immediateSale.margin != nil)
    #expect(plan.immediateSale.roi != nil)
    #expect(plan.immediateSale.hasPendingManualTransportCost)
    #expect(
      plan.warnings.contains {
        $0.code == "logistics.single-item-volume-exceeded"
          && $0.severity == .warning
          && $0.message.contains("too large for a courier contract")
          && !$0.message.hasPrefix("Type ")
      }
    )
  }

  private func feeCalculation(
    source: SourceIdentity
  ) -> MarketFeeCalculation {
    MarketFeeCalculation(
      characterID: 1,
      accountingLevel: 5,
      brokerRelationsLevel: 5,
      factionStanding: 0,
      corporationStanding: 0,
      skillsState: .fresh,
      standingsState: .fresh,
      skillsSource: source,
      standingsSource: source,
      calculatedAt: .now,
      ruleVersion: MarketTaxConfiguration.ruleVersion,
      warnings: []
    )
  }

  private func intermediateChoiceContext(
    preference: MaterialProcurementPreference,
    availableStock: Int64 = 0,
    intermediateSecondDepth: Int64 = 100,
    intermediateActivity: BlueprintActivityDefinition.Kind = .manufacturing,
    directRawQuantity: Int64 = 0,
    blueprintCostAllocations: [Int64: IndustryBlueprintCostAllocation] = [:],
    requiresCompleteBlueprintCosts: Bool = false,
    productionEfficiencies: [Int64: IndustryProductionEfficiency] = [:],
    blueprintSupplyPlans: [Int64: BlueprintSupplyPlan] = [:]
  ) -> IndustryPlanningContext {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let intermediate = BlueprintDefinition(
      blueprintTypeID: 802,
      productTypeID: 82,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: intermediateActivity,
        durationSeconds: 10,
        materials: [BlueprintMaterial(typeID: 83, quantity: 4)],
        products: [
          BlueprintProduct(typeID: 82, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    var productMaterials = [BlueprintMaterial(typeID: 82, quantity: 2)]
    if directRawQuantity > 0 {
      productMaterials.append(
        BlueprintMaterial(typeID: 83, quantity: directRawQuantity)
      )
    }
    let product = BlueprintDefinition(
      blueprintTypeID: 801,
      productTypeID: 81,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: productMaterials,
        products: [
          BlueprintProduct(typeID: 81, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let firstDepth = MarketOrder(
      id: 8201,
      typeID: 82,
      locationID: EVEConstants.jitaIV4StationID,
      systemID: EVEConstants.jitaSystemID,
      side: .sell,
      price: 10,
      volumeRemaining: 1,
      minimumVolume: 1,
      issued: .now
    )
    let secondDepth = MarketOrder(
      id: 8202,
      typeID: 82,
      locationID: EVEConstants.jitaIV4StationID,
      systemID: EVEConstants.jitaSystemID,
      side: .sell,
      price: 20,
      volumeRemaining: intermediateSecondDepth,
      minimumVolume: 1,
      issued: .now
    )
    return IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      reactionProfile:
        intermediateActivity == .reaction
        ? ReactionProfile(
          structureName: "Reaction Facility",
          manualEffectiveMaterialMultiplier: 1,
          manualEffectiveTimeMultiplier: 1,
          manualEffectiveJobCostMultiplier: 1
        ) : nil,
      catalog: FixtureCatalog(
        names: [
          81: "Choice Product",
          82: "Choice Intermediate",
          83: "Choice Raw",
        ],
        definitions: [81: product, 82: intermediate],
        classifications: [
          81: IndustryItemClassification(
            categoryName: "Ship",
            groupName: "Cruiser",
            manufacturingCategory: .small
          ),
          82: IndustryItemClassification(
            categoryName: "Material",
            groupName: "Construction Components",
            manufacturingCategory: .module,
            techLevel: 2
          ),
        ]
      ),
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          81: [
            makeOrder(typeID: 81, side: .buy, price: 100),
            makeOrder(typeID: 81, side: .sell, price: 110),
          ],
          82: [firstDepth, secondDepth],
          83: [makeOrder(typeID: 83, side: .sell, price: 2)],
        ],
        source: source
      ),
      adjustedPrices: [
        82: AdjustedPrice(typeID: 82, adjustedPrice: 5, averagePrice: 5),
        83: AdjustedPrice(typeID: 83, adjustedPrice: 1, averagePrice: 1),
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        ),
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .reaction,
          costIndex: 0
        ),
      ],
      availableStock: availableStock > 0 ? [82: availableStock] : [:],
      procurementPreferences: [82: preference],
      sdeBuild: 1,
      blueprintCostAllocations: blueprintCostAllocations,
      requiresCompleteBlueprintCosts: requiresCompleteBlueprintCosts,
      productionEfficiencies: productionEfficiencies,
      blueprintSupplyPlans: blueprintSupplyPlans
    )
  }

  private func chainPlan(
    componentPrice: Double,
    productPrice: Double,
    intermediatePrice: Double,
    rawPrice: Double,
    preferences: [Int64: MaterialProcurementPreference] = [:],
    automaticSupply: Bool = false,
    blueprintCosts: [Int64: IndustryBlueprintCostAllocation] = [:],
    efficiencies: [Int64: IndustryProductionEfficiency] = [:]
  ) async throws -> IndustryPlanSnapshot {
    let source = SourceIdentity(provider: "fixture", version: "1")
    func definition(
      _ blueprint: Int64,
      _ product: Int64,
      _ material: Int64,
      _ kind: BlueprintActivityDefinition.Kind = .manufacturing
    ) -> BlueprintDefinition {
      BlueprintDefinition(
        blueprintTypeID: blueprint,
        productTypeID: product,
        maxProductionLimit: nil,
        activity: BlueprintActivityDefinition(
          kind: kind,
          durationSeconds: 60,
          materials: [BlueprintMaterial(typeID: material, quantity: 10)],
          products: [BlueprintProduct(typeID: product, quantity: 1, probability: nil)]
        ),
        source: source
      )
    }
    let manufacturingService = IndustryServiceModuleConfiguration(
      definition: IndustryServiceModuleDefinition(
        typeID: 9_001,
        name: "Fixture Manufacturing Service",
        activities: [.manufacturing],
        source: source
      )
    )
    let manufacturingSystem = ActivitySystemConfiguration(
      activity: .manufacturing,
      solarSystemID: EVEConstants.jitaSystemID,
      solarSystemName: "Jita",
      regionID: EVEConstants.theForgeRegionID,
      securityStatus: 0.9,
      securityClass: "highsec"
    )
    let basis = ProductionBasis(
      manufacturingSystems: [manufacturingSystem],
      logistics: LogisticsConfiguration(
        isEnabled: true,
        productionLocationName: "Production",
        homeTradeHub: .jita,
        iskPerCubicMeter: 1
      ),
      structures: [
        ConfiguredIndustryStructure(
          name: "Production",
          kind: .custom,
          manufacturingSystemID: manufacturingSystem.id,
          securityBand: .highSecurity,
          facilityTaxRate: 0,
          serviceModules: [manufacturingService],
          source: .manual
        )
      ]
    )
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: FixtureCatalog(
        names: [191: "Chain Product", 192: "Component", 193: "Intermediate", 194: "Raw"],
        definitions: [
          191: definition(291, 191, 192),
          192: definition(292, 192, 193),
          193: definition(293, 193, 194),
        ],
        packagedVolumes: [192: 0, 193: 0, 194: 0]
      ),
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          191: [makeOrder(typeID: 191, side: .sell, price: productPrice)],
          192: [makeOrder(typeID: 192, side: .sell, price: componentPrice)],
          193: [makeOrder(typeID: 193, side: .sell, price: intermediatePrice)],
          194: [makeOrder(typeID: 194, side: .sell, price: rawPrice)],
        ],
        source: source
      ),
      adjustedPrices: [
        192: AdjustedPrice(typeID: 192, adjustedPrice: 0, averagePrice: 0),
        193: AdjustedPrice(typeID: 193, adjustedPrice: 0, averagePrice: 0),
        194: AdjustedPrice(typeID: 194, adjustedPrice: 0, averagePrice: 0),
      ],
      systemIndices: [
        IndustrySystemIndex(
          solarSystemID: EVEConstants.jitaSystemID,
          activity: .manufacturing,
          costIndex: 0
        )
      ],
      procurementPreferences: preferences,
      defaultPurchaseLocation: .jita,
      sdeBuild: 1,
      blueprintCostAllocations: blueprintCosts,
      productionEfficiencies: efficiencies,
      automaticSupply: automaticSupply
    )
    return try await IndustryPlanner().plan(
      input: "Chain Product 1 0 0",
      context: context
    )
  }

  @Test
  func makeOrBuyRecommendsCheapestChainAgainstDirectPurchase() async throws {
    // 10 Components: buying costs 6_000, one level 100 Intermediates 10_000,
    // the chain 1_000 Raw only 1_000. Only the chain beats the purchase.
    let plan = try await chainPlan(
      componentPrice: 600,
      productPrice: 100_000,
      intermediatePrice: 100,
      rawPrice: 1
    )
    let analysis = try #require(
      plan.materials.first { $0.typeID == 192 }?.makeOrBuyAnalysis
    )
    #expect(analysis.buildMaterialCost != nil)
    #expect((analysis.buildTotalCost ?? .infinity) < (analysis.purchaseTotalCost ?? 0))
    #expect(analysis.chainBuiltTypeIDs?.contains(193) == true)
    #expect(analysis.recommendation == .produce)

    let application = MakeOrBuyRecommendationApplication(
      materials: plan.materials,
      existingPreferences: [:],
      mainHub: .jita
    )
    #expect(application.preferences[192]?.supplyMode == .produce)
    #expect(application.preferences[193]?.supplyMode == .produce)
  }

  @Test
  func applyingRecommendationSetsHiddenChainMaterialsInOneStep() async throws {
    // Component is bought, so Intermediate and Raw have no own recommendation.
    let bought = [
      Int64(192): MaterialProcurementPreference(
        supplyMode: .buy,
        purchaseLocation: .jita
      )
    ]
    let builtChain = try await chainPlan(
      componentPrice: 600,
      productPrice: 100_000,
      intermediatePrice: 100,
      rawPrice: 1,
      preferences: bought
    )
    #expect(!builtChain.materials.contains { $0.typeID == 193 })
    let builtApplication = MakeOrBuyRecommendationApplication(
      materials: builtChain.materials,
      existingPreferences: bought,
      mainHub: .jita
    )
    #expect(builtApplication.preferences[192]?.supplyMode == .produce)
    #expect(builtApplication.preferences[193]?.supplyMode == .produce)

    // Intermediate is cheap: build Component, but buy Intermediate, although an
    // unset material would default to building.
    let boughtInput = try await chainPlan(
      componentPrice: 600,
      productPrice: 100_000,
      intermediatePrice: 1,
      rawPrice: 50,
      preferences: bought
    )
    let boughtApplication = MakeOrBuyRecommendationApplication(
      materials: boughtInput.materials,
      existingPreferences: bought,
      mainHub: .jita
    )
    #expect(boughtApplication.preferences[192]?.supplyMode == .produce)
    #expect(boughtApplication.preferences[193]?.supplyMode == .buy)
  }

  @Test
  func makeOrBuyKeepsDirectPurchaseWhenCheaperThanChain() async throws {
    let plan = try await chainPlan(
      componentPrice: 1,
      productPrice: 100_000,
      intermediatePrice: 100,
      rawPrice: 1
    )
    let analysis = try #require(
      plan.materials.first { $0.typeID == 192 }?.makeOrBuyAnalysis
    )
    #expect(analysis.recommendation == .buy)
    let application = MakeOrBuyRecommendationApplication(
      materials: plan.materials,
      existingPreferences: [:],
      mainHub: .jita
    )
    #expect(application.preferences[192]?.supplyMode == .buy)
  }

  @Test
  func automaticSupplyBuysCheaperMaterialWithoutAnyChoice() async throws {
    let plan = try await chainPlan(
      componentPrice: 1,
      productPrice: 100_000,
      intermediatePrice: 100,
      rawPrice: 1,
      automaticSupply: true
    )
    let component = try #require(plan.materials.first { $0.typeID == 192 })
    #expect(component.toBuy == 10)
    #expect(component.toProduce == 0)
    #expect(component.isManualSupply == false)
    #expect(!plan.materials.contains { $0.typeID == 193 })
  }

  @Test
  func automaticSupplyFollowsCheapestChainDownToRawMaterial() async throws {
    let plan = try await chainPlan(
      componentPrice: 600,
      productPrice: 100_000,
      intermediatePrice: 100,
      rawPrice: 1,
      automaticSupply: true
    )
    #expect(plan.materials.first { $0.typeID == 192 }?.toProduce == 10)
    // The quantities follow the default intermediate ME of the fixture.
    #expect((plan.materials.first { $0.typeID == 193 }?.toProduce ?? 0) > 0)
    #expect((plan.materials.first { $0.typeID == 194 }?.toBuy ?? 0) > 0)
  }

  @Test
  func manualChoiceSurvivesAutomaticCalculationUntilReset() async throws {
    var manual = PlannerManualDecisions(
      procurement: [
        192: MaterialProcurementPreference(supplyMode: .produce, purchaseLocation: .jita)
      ]
    )
    let pinned = try await chainPlan(
      componentPrice: 1,
      productPrice: 100_000,
      intermediatePrice: 1,
      rawPrice: 100,
      preferences: manual.procurement,
      automaticSupply: true
    )
    let component = try #require(pinned.materials.first { $0.typeID == 192 })
    #expect(component.toProduce == 10)
    #expect(component.isManualSupply == true)
    // Below the pinned material the Planner still decides itself.
    let intermediate = try #require(pinned.materials.first { $0.typeID == 193 })
    #expect(intermediate.toBuy > 0)
    #expect(intermediate.toProduce == 0)
    #expect(intermediate.isManualSupply == false)

    manual = manual.reset(keepingBlueprintTypeIDs: [])
    #expect(manual.isEmpty)
    let automatic = try await chainPlan(
      componentPrice: 1,
      productPrice: 100_000,
      intermediatePrice: 1,
      rawPrice: 100,
      preferences: manual.procurement,
      automaticSupply: true
    )
    #expect(automatic.materials.first { $0.typeID == 192 }?.toBuy == 10)
  }

  @Test
  func manualResetKeepsHandedOffBlueprints() {
    let decisions = PlannerManualDecisions(
      blueprintActions: [1: "useOwnedBPO", 2: "buyMarketBPO"]
    )
    #expect(decisions.reset(keepingBlueprintTypeIDs: [2]).blueprintActions == [2: "buyMarketBPO"])
  }

  @Test
  func draftDropsLegacyScienceSupplyAndItsBlueprintChoices() {
    let copy = BlueprintCopyPlan(
      sourceBPO: .ownedBPO(itemID: 99), blueprintTypeID: 1, copyCount: 1,
      runsPerCopy: 2, maximumRunsPerCopy: 10, materialEfficiency: 0, timeEfficiency: 0,
      materials: [], durationSeconds: 40, installationCost: 10)
    let science = BlueprintSupplyPlan(
      blueprintTypeID: 1, productTypeID: 11, productName: "Science", requiredRuns: 2,
      manufacturingJobs: [], scienceJobs: [.copying(copy)])
    let handoff = BlueprintSupplyPlan(
      blueprintTypeID: 2, productTypeID: 12, productName: "Handoff", requiredRuns: 2,
      manufacturingJobs: [])
    let decisions = PlannerManualDecisions(
      procurement: [34: MaterialProcurementPreference()],
      blueprintActions: [1: "copyOwnedBPO", 2: "buyMarketBPO", 3: "useOwnedBPO"],
      blueprintSources: [1: [.plannedCopy(jobID: copy.id)], 3: [.ownedBPO(itemID: 7)]]
    )
    let cleaned = PlannerManualDecisions.removingLegacyScienceSupply(
      [science, handoff], decisions: decisions)
    #expect(cleaned.plans.map(\.blueprintTypeID) == [2])
    #expect(cleaned.decisions.procurement == decisions.procurement)
    #expect(cleaned.decisions.blueprintActions == [2: "buyMarketBPO", 3: "useOwnedBPO"])
    #expect(cleaned.decisions.blueprintSources == [3: [.ownedBPO(itemID: 7)]])
    let untouched = PlannerManualDecisions.removingLegacyScienceSupply(
      [handoff], decisions: decisions)
    #expect(untouched.plans.map(\.blueprintTypeID) == [2])
    #expect(untouched.decisions == decisions)
  }

  @Test
  func blueprintCostCountsInAutomaticBuildComparison() async throws {
    // Building costs 100, buying 10 * 20 = 200, until the BPC adds 500.
    func plan(_ costs: [Int64: IndustryBlueprintCostAllocation]) async throws
      -> IndustryPlanSnapshot
    {
      try await chainPlan(
        componentPrice: 20,
        productPrice: 100_000,
        intermediatePrice: 1,
        rawPrice: 100,
        automaticSupply: true,
        blueprintCosts: costs,
        efficiencies: [192: IndustryProductionEfficiency(materialEfficiency: 0, timeEfficiency: 0)]
      )
    }
    let free = try await plan([:])
    #expect(free.materials.first { $0.typeID == 192 }?.toProduce == 10)
    let costly = try await plan([
      292: IndustryBlueprintCostAllocation(
        blueprintTypeID: 292,
        productName: "Component",
        kind: .bpc,
        amount: 500,
        source: "fixture"
      )
    ])
    let component = try #require(costly.materials.first { $0.typeID == 192 })
    #expect(component.toBuy == 10)
    #expect(component.makeOrBuyAnalysis?.buildBlueprintCost == 500)
    #expect((component.makeOrBuyAnalysis?.buildTotalCost ?? 0) >= 600)
  }

  @Test
  func sourceMaterialEfficiencyDecidesAutomaticBuild() async throws {
    // Buying costs 95; building needs 100 at ME 0 and 90 at ME 10.
    func plan(me: Int) async throws -> IndustryPlanSnapshot {
      try await chainPlan(
        componentPrice: 9.5,
        productPrice: 100_000,
        intermediatePrice: 1,
        rawPrice: 100,
        automaticSupply: true,
        efficiencies: [192: IndustryProductionEfficiency(materialEfficiency: me, timeEfficiency: 0)]
      )
    }
    #expect(try await plan(me: 0).materials.first { $0.typeID == 192 }?.toBuy == 10)
    #expect(try await plan(me: 10).materials.first { $0.typeID == 192 }?.toProduce == 10)
  }

  private func makeOrder(
    typeID: Int64,
    side: MarketOrderSide,
    price: Double,
    locationID: Int64 = EVEConstants.jitaIV4StationID,
    systemID: Int64 = EVEConstants.jitaSystemID
  ) -> MarketOrder {
    MarketOrder(
      id: Int64.random(in: 1...Int64.max),
      typeID: typeID,
      locationID: locationID,
      systemID: systemID,
      side: side,
      price: price,
      volumeRemaining: 1_000_000,
      minimumVolume: 1,
      issued: .now
    )
  }

  @Test
  func compressedOreUsesTheBestCharacterAndCheaperCompleteRoute()
    async throws
  {
    let source = SourceIdentity(provider: "fixture", version: "refining")
    let oreSkillTypeID: Int64 = 12_104
    let mineralTypeID: Int64 = 34
    let surplusMineralTypeID: Int64 = 16_001
    let oreTypeID: Int64 = 28_417
    let product = BlueprintDefinition(
      blueprintTypeID: 9_001,
      productTypeID: 9_000,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [
          BlueprintMaterial(typeID: mineralTypeID, quantity: 1_000)
        ],
        products: [
          BlueprintProduct(typeID: 9_000, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let compressedOre = CompressedOreOption(
      typeID: oreTypeID,
      name: "Compressed Veldspar",
      portionSize: 1,
      packagedVolume: nil,
      reprocessingSkillTypeID: oreSkillTypeID,
      kind: .asteroidOre,
      outputs: [
        ReprocessingMaterialOutput(typeID: mineralTypeID, quantity: 100),
        ReprocessingMaterialOutput(
          typeID: surplusMineralTypeID,
          quantity: 25
        ),
      ],
      source: source
    )
    let catalog = FixtureCatalog(
      names: [
        9_000: "Refining Test Product",
        mineralTypeID: "Tritanium",
        surplusMineralTypeID: "Fixture Surplus Mineral",
        oreTypeID: "Compressed Veldspar",
      ],
      definitions: [9_000: product],
      packagedVolumes: [mineralTypeID: 1_000, oreTypeID: 0.15],
      compressedOre: [compressedOre]
    )
    let volumeCatalog = PackagedVolumeSnapshotCatalog(
      base: catalog,
      packagedVolumes: [mineralTypeID: 1_000, oreTypeID: 0.15]
    )
    var service = IndustryServiceModuleConfiguration()
    service.name = "Standup Reprocessing Facility I"
    service.activities = [.reprocessing]
    service.normalOreYieldMultiplier = 0.5
    service.source = .staticData
    var facility = ConfiguredIndustryStructure(
      name: "Darfnor Refining Tatara",
      kind: .tatara,
      solarSystemID: 30_045_364,
      solarSystemName: "Darfnor",
      securityBand: .lowSecurity,
      reprocessingTaxRate: 0.01,
      serviceModules: [service]
    )
    facility.setReprocessingImplant(.rx804, for: 2)
    let basis = ProductionBasis(
      logistics: LogisticsConfiguration(
        isEnabled: true,
        includeInboundMaterials: true,
        productionLocationName: "Darfnor",
        marketLocationName: "Jita IV - Moon 4",
        iskPerCubicMeter: 2_000
      ),
      compressedOreRefining: CompressedOreRefiningConfiguration(
        isEnabled: true
      ),
      structures: [facility]
    )
    func capability(
      id: Int64,
      name: String,
      level: Int
    ) -> CharacterCapabilitySnapshot {
      CharacterCapabilitySnapshot(
        character: CharacterIdentity(id: id, name: name),
        cloneState: .omega,
        skills: Sourced(
          state: .fresh,
          value: [
            TrainedSkill(
              skillID: ReprocessingYieldCalculator.reprocessingSkillTypeID,
              trainedLevel: level,
              activeLevel: level,
              skillpoints: 0
            ),
            TrainedSkill(
              skillID:
                ReprocessingYieldCalculator.reprocessingEfficiencySkillTypeID,
              trainedLevel: level,
              activeLevel: level,
              skillpoints: 0
            ),
            TrainedSkill(
              skillID: oreSkillTypeID,
              trainedLevel: level,
              activeLevel: level,
              skillpoints: 0
            ),
          ],
          source: source
        ),
        standings: Sourced(
          state: .unavailable,
          value: nil,
          source: source
        )
      )
    }
    func market(orePrice: Double) -> MarketOrderSnapshot {
      MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          mineralTypeID: [
            makeOrder(typeID: mineralTypeID, side: .sell, price: 10)
          ],
          oreTypeID: [
            makeOrder(typeID: oreTypeID, side: .sell, price: orePrice)
          ],
        ],
        source: source
      )
    }
    let capabilities = [
      capability(id: 1, name: "Lower Refiner", level: 3),
      capability(id: 2, name: "Best Refiner", level: 5),
    ]
    let context = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: volumeCatalog,
      market: market(orePrice: 100),
      adjustedPrices: [
        mineralTypeID: AdjustedPrice(
          typeID: mineralTypeID,
          adjustedPrice: 5,
          averagePrice: 5
        ),
        surplusMineralTypeID: AdjustedPrice(
          typeID: surplusMineralTypeID,
          adjustedPrice: 1,
          averagePrice: 1
        ),
      ],
      systemIndices: [],
      sdeBuild: 1,
      characterCapabilities: capabilities
    )

    let plan = try await IndustryPlanner().plan(
      input: "Refining Test Product 1 0 0",
      context: context
    )

    let refining = try #require(plan.compressedOreRefining)
    let purchase = try #require(refining.purchases.first)
    #expect(purchase.oreTypeID == oreTypeID)
    #expect(purchase.character.characterID == 2)
    #expect(purchase.character.oreProcessingLevel == 5)
    #expect(purchase.character.implant == .rx804)
    #expect(
      abs(purchase.facility.baseYieldMultiplier - (0.5 * 1.055))
        < 0.000_001
    )
    #expect(
      abs(
        purchase.yieldMultiplier
          - (0.5 * 1.055 * 1.15 * 1.10 * 1.10 * 1.04)
      ) < 0.000_001
    )
    #expect(refining.savings > 0)
    #expect(refining.selectedLandedCost < refining.directLandedCost)
    #expect(plan.costBreakdown?.refiningCost == refining.refiningFee)
    let demandedOutput = try #require(
      purchase.outputs.first { $0.typeID == mineralTypeID }
    )
    #expect(demandedOutput.name == "Tritanium")
    #expect(demandedOutput.usedInPlan == 1_000)
    #expect(
      demandedOutput.surplusToWarehouse
        == demandedOutput.quantity - 1_000
    )
    let warehouseOutput = try #require(
      purchase.outputs.first { $0.typeID == surplusMineralTypeID }
    )
    #expect(warehouseOutput.name == "Fixture Surplus Mineral")
    #expect(warehouseOutput.usedInPlan == 0)
    #expect(warehouseOutput.surplusToWarehouse == warehouseOutput.quantity)
    let optimizedLogistics = try #require(plan.costBreakdown?.logistics)
    #expect(optimizedLogistics.legs.count == 1)
    #expect(optimizedLogistics.legs.first?.contractCount == 1)
    #expect(optimizedLogistics.legs.first?.destination == "Darfnor")
    #expect(
      optimizedLogistics.legs.first?.cargo?.map(\.typeID) == [oreTypeID]
    )
    #expect(
      abs(
        refining.selectedLandedCost
          - (refining.orePurchaseCost + refining.refiningFee
            + optimizedLogistics.total)
      ) < 0.000_001
    )
    let shoppingList = EVEShoppingList.make(
      from: plan.materials,
      refiningPlan: refining
    )
    #expect(shoppingList.items.contains { $0.typeID == oreTypeID })
    #expect(!shoppingList.items.contains { $0.typeID == mineralTypeID })

    let expensiveContext = IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: volumeCatalog,
      market: market(orePrice: 1_000_000_000),
      adjustedPrices: [
        mineralTypeID: AdjustedPrice(
          typeID: mineralTypeID,
          adjustedPrice: 5,
          averagePrice: 5
        )
      ],
      systemIndices: [],
      sdeBuild: 1,
      characterCapabilities: capabilities
    )
    let directPlan = try await IndustryPlanner().plan(
      input: "Refining Test Product 1 0 0",
      context: expensiveContext
    )
    #expect(directPlan.compressedOreRefining == nil)
    let directLogistics = try #require(directPlan.costBreakdown?.logistics)
    #expect(directLogistics.legs.count == 3)
    #expect(directLogistics.legs.allSatisfy { $0.contractCount == 3 })
    #expect(
      directPlan.warnings.contains {
        $0.code == "refining.no-cheaper-compressed-ore"
      }
    )
    #expect(
      EVEShoppingList.make(from: directPlan.materials).items.contains {
        $0.typeID == mineralTypeID
      }
    )
  }

  /// Main Hub → Home Hub fixture with one mineral, one bulky purchased
  /// material that is shipped either way, and one compressed ore.
  private func compressedOreRouteContext(
    comparisonEnabled: Bool = true,
    oreUnitPrice: Double,
    oreVolumeRemaining: Int64 = 1_000_000
  ) -> IndustryPlanningContext {
    let source = SourceIdentity(provider: "fixture", version: "refining-route")
    let oreSkillTypeID: Int64 = 12_104
    let mineralTypeID: Int64 = 34
    let fillerTypeID: Int64 = 9_100
    let oreTypeID: Int64 = 28_417
    let product = BlueprintDefinition(
      blueprintTypeID: 9_001,
      productTypeID: 9_000,
      maxProductionLimit: nil,
      activity: BlueprintActivityDefinition(
        kind: .manufacturing,
        durationSeconds: 10,
        materials: [
          BlueprintMaterial(typeID: mineralTypeID, quantity: 1_000),
          BlueprintMaterial(typeID: fillerTypeID, quantity: 1),
        ],
        products: [
          BlueprintProduct(typeID: 9_000, quantity: 1, probability: nil)
        ]
      ),
      source: source
    )
    let compressedOre = CompressedOreOption(
      typeID: oreTypeID,
      name: "Compressed Veldspar",
      portionSize: 1,
      packagedVolume: 0.15,
      reprocessingSkillTypeID: oreSkillTypeID,
      kind: .asteroidOre,
      outputs: [
        ReprocessingMaterialOutput(typeID: mineralTypeID, quantity: 100)
      ],
      source: source
    )
    let volumes: [Int64: Double] = [
      mineralTypeID: 1,
      fillerTypeID: 1_900,
      oreTypeID: 0.15,
    ]
    let catalog = PackagedVolumeSnapshotCatalog(
      base: FixtureCatalog(
        names: [
          9_000: "Refining Route Product",
          mineralTypeID: "Tritanium",
          fillerTypeID: "Fixture Bulky Material",
          oreTypeID: "Compressed Veldspar",
        ],
        definitions: [9_000: product],
        packagedVolumes: volumes,
        compressedOre: [compressedOre]
      ),
      packagedVolumes: volumes
    )
    var service = IndustryServiceModuleConfiguration()
    service.name = "Standup Reprocessing Facility I"
    service.activities = [.reprocessing]
    service.normalOreYieldMultiplier = 0.5
    service.source = .staticData
    let facility = ConfiguredIndustryStructure(
      name: "Darfnor Refining Tatara",
      kind: .tatara,
      solarSystemID: 30_045_364,
      solarSystemName: "Darfnor",
      securityBand: .lowSecurity,
      reprocessingTaxRate: 0.01,
      serviceModules: [service]
    )
    let basis = ProductionBasis(
      logistics: LogisticsConfiguration(
        isEnabled: true,
        includeInboundMaterials: true,
        productionLocationName: "Darfnor",
        marketLocationName: "Jita IV - Moon 4",
        iskPerCubicMeter: 1_000
      ),
      compressedOreRefining: CompressedOreRefiningConfiguration(
        isEnabled: comparisonEnabled
      ),
      structures: [facility]
    )
    let skills = [
      ReprocessingYieldCalculator.reprocessingSkillTypeID,
      ReprocessingYieldCalculator.reprocessingEfficiencySkillTypeID,
      oreSkillTypeID,
    ].map {
      TrainedSkill(skillID: $0, trainedLevel: 5, activeLevel: 5, skillpoints: 0)
    }
    let refiner = CharacterCapabilitySnapshot(
      character: CharacterIdentity(id: 1, name: "Fixture Refiner"),
      cloneState: .omega,
      skills: Sourced(state: .fresh, value: skills, source: source),
      standings: Sourced(state: .unavailable, value: nil, source: source)
    )
    func sellOrder(
      typeID: Int64,
      price: Double,
      volume: Int64 = 1_000_000
    ) -> MarketOrder {
      MarketOrder(
        id: Int64.random(in: 1...Int64.max),
        typeID: typeID,
        locationID: EVEConstants.jitaIV4StationID,
        systemID: EVEConstants.jitaSystemID,
        side: .sell,
        price: price,
        volumeRemaining: volume,
        minimumVolume: 1,
        issued: .now
      )
    }
    return IndustryPlanningContext(
      manufacturingProfile: ManufacturingProfile(),
      productionBasis: LogisticsTestSupport.withCourierEquivalent(basis),
      catalog: catalog,
      market: MarketOrderSnapshot(
        id: UUID(),
        regionID: EVEConstants.theForgeRegionID,
        locationID: EVEConstants.jitaIV4StationID,
        capturedAt: .now,
        state: .fresh,
        ordersByType: [
          mineralTypeID: [sellOrder(typeID: mineralTypeID, price: 10)],
          fillerTypeID: [sellOrder(typeID: fillerTypeID, price: 100)],
          oreTypeID: [
            sellOrder(
              typeID: oreTypeID,
              price: oreUnitPrice,
              volume: oreVolumeRemaining
            )
          ],
        ],
        source: source
      ),
      adjustedPrices: [
        mineralTypeID: AdjustedPrice(
          typeID: mineralTypeID,
          adjustedPrice: 5,
          averagePrice: 5
        )
      ],
      systemIndices: [],
      sdeBuild: 1,
      characterCapabilities: [refiner]
    )
  }

  @Test
  func compressedOreIsValuedInsideTheSharedInboundCourierCargo()
    async throws
  {
    // Inside the shared cargo, removing the minerals drops the inbound
    // shipment from 2,900 m³ (2.9 M ISK) to about 1,902 m³ (1.9 M ISK), which
    // outweighs the 480,000 ISK ore premium. No courier rounding applies
    // since 29.11.2026.
    let plan = try await IndustryPlanner().plan(
      input: "Refining Route Product 1 0 0",
      context: compressedOreRouteContext(oreUnitPrice: 35_000)
    )

    let refining = try #require(plan.compressedOreRefining)
    let purchase = try #require(refining.purchases.first)
    #expect(purchase.oreTypeID == 28_417)
    #expect(purchase.quantity == 14)
    #expect(refining.coveredMinerals[34] == 1_000)
    #expect(refining.savings > 0)
    let logistics = try #require(plan.costBreakdown?.logistics)
    #expect(abs(logistics.total - 1_902_100) < 0.01)
    #expect(
      plan.warnings.contains { $0.code == "refining.compressed-ore-selected" }
    )
  }

  @Test
  func compressedOreUsesAvailableDepthAndKeepsTheRestDirect() async throws {
    let plan = try await IndustryPlanner().plan(
      input: "Refining Route Product 1 0 0",
      context: compressedOreRouteContext(
        oreUnitPrice: 100,
        oreVolumeRemaining: 5
      )
    )

    let refining = try #require(plan.compressedOreRefining)
    let purchase = try #require(refining.purchases.first)
    #expect(purchase.quantity == 5)
    #expect(purchase.batches == 5)
    let covered = try #require(refining.coveredMinerals[34])
    #expect(covered > 0 && covered < 1_000)
    #expect(refining.remainingDirectMinerals[34] == 1_000 - covered)
    #expect(
      plan.warnings.contains { $0.code == "refining.ore-depth-limited" }
    )
  }

  @Test
  func disabledCompressedOreComparisonIsReportedForShippedMinerals()
    async throws
  {
    let plan = try await IndustryPlanner().plan(
      input: "Refining Route Product 1 0 0",
      context: compressedOreRouteContext(
        comparisonEnabled: false,
        oreUnitPrice: 100
      )
    )

    #expect(plan.compressedOreRefining == nil)
    #expect(
      plan.warnings.contains { $0.code == "refining.comparison-disabled" }
    )
    #expect(
      EVEShoppingList.make(from: plan.materials).items.contains {
        $0.typeID == 34
      }
    )
  }

  @Test
  func reprocessingYieldUsesSkillsAndFloorsEachBatchTotal() {
    let yield = ReprocessingYieldCalculator.yieldMultiplier(
      baseYieldMultiplier: 0.5,
      reprocessingLevel: 5,
      reprocessingEfficiencyLevel: 5,
      oreProcessingLevel: 5,
      implantYieldBonusPercent: 4
    )
    let expectedYield: Double = 0.5 * 1.15 * 1.10 * 1.10 * 1.04
    let actualYield = yield ?? 0
    #expect(abs(actualYield - expectedYield) < 0.000_001)
    #expect(
      ReprocessingYieldCalculator.outputQuantity(
        baseQuantity: 100,
        batches: 3,
        yieldMultiplier: 0.726
      ) == 217
    )
  }

  @Test
  func historicalReprocessingOutputDecodesWithoutAllocationDetails() throws {
    let historical = try JSONDecoder().decode(
      ReprocessingMaterialOutput.self,
      from: Data(#"{"typeID":16001,"quantity":42}"#.utf8)
    )

    #expect(historical.typeID == 16_001)
    #expect(historical.quantity == 42)
    #expect(historical.name == nil)
    #expect(historical.usedInPlan == nil)
    #expect(historical.surplusToWarehouse == nil)
  }

  @Test
  func incompleteContractIndexUsesOnlyObservedOffersAsProvisionalEvidence()
    throws
  {
    let complete = publicContractReference(
      typeID: 61,
      unitPrice: 2_500,
      location: .jita
    )
    let incomplete = PublicContractReferenceSnapshot(
      id: complete.id,
      capturedAt: complete.capturedAt,
      locationID: complete.locationID,
      locationName: complete.locationName,
      prices: complete.prices,
      hasCompleteSearchCoverage: false,
      source: complete.source,
      allowedRegionIDs: complete.allowedRegionIDs
    )

    let quote = IndustryPlanner().publicContractQuote(
      typeID: 61,
      quantity: 3,
      snapshot: incomplete,
      scenario: .contractSale
    )
    #expect(quote.total == 7_500)
    #expect(quote.filledQuantity == 3)
    #expect(
      quote.warnings.contains {
        $0.code == "contracts.reference-provisional"
      }
    )
    let result = SaleScenarioResult(
      scenario: .contractSale,
      grossOrNetRevenue: quote.total,
      profit: nil,
      margin: nil,
      roi: nil,
      quotes: [quote]
    )
    #expect(result.hasProvisionalPublicContractReference)

    let noObservedOffer = PublicContractReferenceSnapshot(
      capturedAt: incomplete.capturedAt,
      locationID: incomplete.locationID,
      locationName: incomplete.locationName,
      prices: [:],
      hasCompleteSearchCoverage: false,
      source: incomplete.source
    )
    let unavailable = IndustryPlanner().publicContractQuote(
      typeID: 61,
      quantity: 3,
      snapshot: noObservedOffer,
      scenario: .contractSale
    )
    #expect(unavailable.total == nil)
    #expect(unavailable.filledQuantity == 0)
    #expect(
      unavailable.warnings.contains {
        $0.code == "contracts.reference-partial"
      }
    )
  }

  private func publicContractReference(
    typeID: Int64,
    unitPrice: Double,
    location: ProcurementLocation
  ) -> PublicContractReferenceSnapshot {
    let capturedAt = Date(timeIntervalSince1970: 25_000)
    let locationID = location.locationID ?? 0
    let offer = PublicContractSearchResult(
      contractID: typeID * 100,
      recordID: typeID * 1_000,
      regionID: location.regionID ?? 0,
      regionName: "Fixture Region",
      contractType: "item_exchange",
      price: unitPrice,
      dateIssued: capturedAt,
      dateExpired: capturedAt.addingTimeInterval(86_400),
      startLocationID: locationID,
      startLocationName: location.name,
      typeID: typeID,
      typeName: "Fixture Product",
      isIncluded: true,
      quantity: 1,
      offeredLineCount: 1,
      requestedLineCount: 0
    )
    return PublicContractReferenceSnapshot.project(
      locationID: locationID,
      locationName: location.name,
      offers: [typeID: [offer]],
      progress: PublicContractSyncProgress(
        phase: .completed,
        regionCount: 1,
        completedRegions: 1,
        freshRegions: 1,
        remainingInitialRegions: 0,
        lastCompletedAt: capturedAt
      ),
      limitPerType: 500,
      capturedAt: capturedAt
    )
  }

  private func bpcContract(
    contractID: Int64,
    runs: Int,
    price: Double,
    offeredLineCount: Int = 1,
    materialEfficiency: Int = 10,
    timeEfficiency: Int = 20
  ) -> PublicContractSearchResult {
    PublicContractSearchResult(
      contractID: contractID,
      recordID: contractID * 10,
      regionID: EVEConstants.theForgeRegionID,
      regionName: "The Forge",
      contractType: "item_exchange",
      price: price,
      dateIssued: .now,
      dateExpired: .now.addingTimeInterval(86_400),
      startLocationID: EVEConstants.jitaIV4StationID,
      startLocationName: "Jita IV - Moon 4",
      typeID: 802,
      typeName: "Choice Intermediate Blueprint",
      isIncluded: true,
      quantity: 1,
      isBlueprintCopy: true,
      materialEfficiency: materialEfficiency,
      timeEfficiency: timeEfficiency,
      runs: runs,
      offeredLineCount: offeredLineCount,
      requestedLineCount: 0
    )
  }
}

private struct FixtureCatalog: IndustryCatalogQuerying {
  let names: [Int64: String]
  let definitions: [Int64: BlueprintDefinition]
  let classifications: [Int64: IndustryItemClassification]
  let packagedVolumes: [Int64: Double]
  let compressedOre: [CompressedOreOption]

  init(
    names: [Int64: String],
    definitions: [Int64: BlueprintDefinition],
    classifications: [Int64: IndustryItemClassification] = [:],
    packagedVolumes: [Int64: Double] = [:],
    compressedOre: [CompressedOreOption] = []
  ) {
    self.names = names
    self.definitions = definitions
    self.classifications = classifications
    self.packagedVolumes = packagedVolumes
    self.compressedOre = compressedOre
  }

  func typeID(named name: String) async throws -> Int64? {
    names.first {
      $0.value.caseInsensitiveCompare(name) == .orderedSame
    }?.key
  }

  func typeName(id: Int64) async throws -> String? {
    names[id]
  }

  func productionDefinition(productTypeID: Int64) async throws
    -> BlueprintDefinition?
  {
    definitions[productTypeID]
  }

  func industryClassification(productTypeID: Int64) async throws
    -> IndustryItemClassification?
  {
    classifications[productTypeID]
  }

  func packagedVolume(typeID: Int64) async throws -> Double? {
    packagedVolumes[typeID]
  }

  func compressedOreOptions(
    producing materialTypeIDs: Set<Int64>
  ) async throws -> [CompressedOreOption] {
    compressedOre.filter { option in
      option.outputs.contains { materialTypeIDs.contains($0.typeID) }
    }
  }
}

extension ProductionSchedulingConfiguration {
  /// Day window 1–3 days and one enabled character whose manufacturing slot
  /// limit supplies `slots` (skills unavailable, so the limit is used).
  fileprivate static func withManufacturingSlots(
    _ slots: Int
  ) -> ProductionSchedulingConfiguration {
    var scheduling = ProductionSchedulingConfiguration(
      doNotSplitShorterThanDays: 1,
      maximumJobDays: 3
    )
    scheduling.setAssignment(
      CharacterIndustryAssignment(
        characterID: 1,
        characterName: "Builder",
        isEnabled: true,
        allowedActivities: [.manufacturing],
        manufacturingSlotLimit: slots
      )
    )
    return scheduling
  }
}

@MainActor
@Suite
struct PlannerCalculationSchedulerTests {
  @Test
  func severalChangesWithinTheWaitingTimeGiveOneRun() async {
    let scheduler = PlannerCalculationScheduler()
    var runs: [Int] = []
    for number in 1...5 {
      scheduler.request(after: .milliseconds(30)) { runs.append(number) }
    }
    for _ in 0..<500 where runs.isEmpty {
      try? await Task.sleep(for: .milliseconds(20))
    }
    try? await Task.sleep(for: .milliseconds(100))
    #expect(runs == [5])
  }

  @Test
  func newWishCancelsRunningCalculationAndFollowsIt() async {
    let scheduler = PlannerCalculationScheduler()
    var events: [String] = []
    scheduler.request {
      events.append("first started")
      try? await Task.sleep(for: .seconds(30))
      events.append(Task.isCancelled ? "first cancelled" : "first finished")
    }
    for _ in 0..<500 where events.isEmpty {
      try? await Task.sleep(for: .milliseconds(20))
    }
    scheduler.request { events.append("second") }
    scheduler.request { events.append("latest") }
    for _ in 0..<500 where events.last != "latest" {
      try? await Task.sleep(for: .milliseconds(20))
    }
    #expect(events == ["first started", "first cancelled", "latest"])
    #expect(!scheduler.isRunning)
  }

  @Test
  func cancelAllLeavesNoFollowUp() async {
    let scheduler = PlannerCalculationScheduler()
    var runs = 0
    scheduler.request(after: .milliseconds(20)) { runs += 1 }
    scheduler.cancelAll()
    try? await Task.sleep(for: .milliseconds(80))
    #expect(runs == 0)
  }
}

@Suite
struct PlannerStatusTests {
  private func status(
    calculating: Bool = false,
    error: Bool = false,
    plan: Bool = true,
    started: Bool = false,
    completed: Bool = false,
    changed: Bool = false
  ) -> PlannerCalculationStatus {
    .resolve(
      isCalculating: calculating,
      hasError: error,
      hasPlan: plan,
      startedThisSession: started,
      matchesCompletedCalculation: completed,
      hasChangesSinceOpening: changed
    )
  }

  @Test
  func statusSeparatesSavedCurrentAndOutdatedPlans() {
    #expect(status() == .saved)
    #expect(status(changed: true) == .outdated)
    #expect(status(started: true, completed: true) == .current)
    #expect(status(started: true) == .outdated)
    #expect(status(calculating: true, error: true) == .calculating)
    #expect(status(error: true) == .failed)
    #expect(status(plan: false) == .noPlan)
  }

  @Test
  func blueprintStagesFollowTheFixedOrder() {
    #expect(BlueprintSourceStage(action: .useOwnedBPO).rawValue == 1)
    #expect(BlueprintSourceStage(action: .useOwnedBPCWithContracts).rawValue == 2)
    #expect(BlueprintSourceStage(action: .buyContractBPC).rawValue == 3)
    #expect(BlueprintSourceStage(action: .buyMarketBPO).rawValue == 4)
    #expect(BlueprintSourceStage(action: .unresolved) == .none)
  }

  @Test
  func missingCatalogAndMainHubAreReported() {
    var basis = ProductionBasis()
    basis.mainTradingLocationID = nil
    #expect(
      PlannerSetupIssue.issues(hasStaticData: false, basis: basis)
        == [.staticDataMissing, .mainHubMissing]
    )
    #expect(PlannerSetupIssue.issues(hasStaticData: true, basis: basis) == [.mainHubMissing])
  }
}

@Suite
struct ReactionFormulaCostTests {
  @Test
  func boughtFormulaCountsAtItsFullMarketPrice() {
    let allocations = ProductionTreeBlueprintCostProjector.allocations(for: [
      ProductionTreeBlueprintCostChoice(
        blueprintTypeID: 46160,
        productName: "Fullerene Intercalated Graphite",
        action: .buyMarketBPO,
        formulaMarketPrice: 15_000_000
      )
    ])
    #expect(allocations[46160]?.amount == 15_000_000)
    #expect(allocations[46160]?.kind == .formula)
  }

  @Test
  func onlyYearLongOrdersCountAsNPCSeeded() {
    func order(_ days: Int?) -> MarketOrder {
      MarketOrder(
        id: 1, typeID: 46160, locationID: 1, systemID: 1, side: .sell,
        price: 15_000_000, volumeRemaining: 1, minimumVolume: 1, issued: .now,
        durationDays: days
      )
    }
    #expect(order(365).isNPCSeeded)
    #expect(!order(90).isNPCSeeded)
    #expect(!order(nil).isNPCSeeded)
  }

  @Test
  func ownedFormulaAddsNoFurtherCost() {
    let allocations = ProductionTreeBlueprintCostProjector.allocations(for: [
      ProductionTreeBlueprintCostChoice(
        blueprintTypeID: 46160,
        productName: "Fullerene Intercalated Graphite",
        action: .useOwnedBPO,
        formulaMarketPrice: 15_000_000
      )
    ])
    #expect(allocations[46160]?.amount == 0)
  }

  @Test
  func marketBPOWithoutBPCContractsCountsAtFullMarketPrice() throws {
    let offer = ProductionTreeContractBlueprintOption(
      recordID: 1, contractID: 1, kind: .copy, runs: 10,
      materialEfficiency: 10, timeEfficiency: 20, price: 10_000_000,
      locationID: 60_003_760, locationName: "Jita"
    )
    let cheapOriginal = ProductionTreeContractBlueprintOption(
      recordID: 2, contractID: 2, kind: .original, runs: nil,
      materialEfficiency: 10, timeEfficiency: 20, price: 170_000_000,
      locationID: 60_003_760, locationName: "Jita"
    )
    let expensiveOriginal = ProductionTreeContractBlueprintOption(
      recordID: 3, contractID: 3, kind: .original, runs: nil,
      materialEfficiency: 10, timeEfficiency: 20, price: 300_000_000,
      locationID: 60_003_760, locationName: "Jita"
    )
    let allocations = ProductionTreeBlueprintCostProjector.allocations(for: [
      ProductionTreeBlueprintCostChoice(
        blueprintTypeID: 1, productName: "T3 Component",
        action: .buyMarketBPO, usedRuns: 4, marketBPOPrice: 250_000_000),
      ProductionTreeBlueprintCostChoice(
        blueprintTypeID: 2, productName: "Contract BPO",
        action: .buyContractBPO, usedRuns: 4, marketBPOPrice: 250_000_000),
      ProductionTreeBlueprintCostChoice(
        blueprintTypeID: 3, productName: "Valued by BPC",
        action: .buyMarketBPO, usedRuns: 1, contractOptions: [offer],
        marketBPOPrice: 250_000_000),
      ProductionTreeBlueprintCostChoice(
        blueprintTypeID: 4, productName: "Entered allocation",
        action: .buyMarketBPO, manualAmount: 5_000, usedRuns: 4,
        marketBPOPrice: 250_000_000),
      // Owner decision 2026-11-29: a Contract BPO counts at its full price.
      ProductionTreeBlueprintCostChoice(
        blueprintTypeID: 5, productName: "Chosen Contract BPO",
        action: .buyContractBPO, usedRuns: 4, contractOptions: [cheapOriginal],
        marketBPOPrice: 250_000_000, contractBPOPrice: 180_000_000),
      ProductionTreeBlueprintCostChoice(
        blueprintTypeID: 6, productName: "Cheapest Contract BPO",
        action: .buyContractBPO, usedRuns: 4,
        contractOptions: [expensiveOriginal, cheapOriginal]),
      ProductionTreeBlueprintCostChoice(
        blueprintTypeID: 7, productName: "Contract BPO valued by BPC",
        action: .buyContractBPO, usedRuns: 1,
        contractOptions: [offer, cheapOriginal], contractBPOPrice: 180_000_000),
    ])
    let market = try #require(allocations[1])
    #expect(market.kind == .bpo)
    #expect(market.amount == 250_000_000)
    #expect(
      market.source
        == ProductionTreeBlueprintCostProjector.purchasedMarketBPOFullPriceSource)
    // Without a Contract price a Contract BPO stays unresolved.
    #expect(allocations[2] == nil)
    #expect(allocations[3]?.amount == 1_000_000)
    #expect(
      allocations[3]?.source
        == ProductionTreeBlueprintCostProjector.purchasedBPOValuedByBPCContractsSource)
    #expect(allocations[4]?.amount == 5_000)
    let chosen = try #require(allocations[5])
    #expect(chosen.kind == .bpo)
    #expect(chosen.amount == 180_000_000)
    #expect(
      chosen.source
        == ProductionTreeBlueprintCostProjector.purchasedContractBPOFullPriceSource)
    #expect(allocations[6]?.amount == 170_000_000)
    // BPC Contracts that value the runs still win over the full price.
    #expect(allocations[7]?.amount == 1_000_000)
    #expect(
      allocations[7]?.source
        == ProductionTreeBlueprintCostProjector.purchasedBPOValuedByBPCContractsSource)
  }

  @Test
  func manufacturingBPOWithoutContractsStaysUnresolved() {
    let allocations = ProductionTreeBlueprintCostProjector.allocations(for: [
      ProductionTreeBlueprintCostChoice(
        blueprintTypeID: 1,
        productName: "Module",
        action: .buyMarketBPO
      )
    ])
    #expect(allocations[1] == nil)
  }
}

// MARK: - Sale stacks (owner decision 02.12.2026)

extension IndustryPlannerTests {
  private func stackPlan() async throws -> IndustryPlanSnapshot {
    try await twoProductPlan(
      input: "Small Product 2 0 0\nLarge Product 1 0 0\nSmall Product 2 0 0"
    )
  }

  @Test
  func linesOfOneProductSellAsOneStack() async throws {
    var plan = try await stackPlan()
    #expect(plan.stacksSalesByProduct == true)
    let stacks = plan.saleStacks
    #expect(stacks.count == 2)
    let small = try #require(stacks.first)
    #expect(small.requests.count == 2)
    #expect(small.units == 4)
    #expect(small.lead.lineNumber == 1)
    // The market sees the stack as one sale.
    let quotes = plan.listedSale.quotes.filter { $0.typeID == 71 }
    #expect(quotes.map(\.quantity) == [4])
    #expect(plan.immediateSale.buyOrderDepth?.contains { $0.typeID == 71 } == true)

    let products = PlannerProfitability(plan: plan).products
    #expect(products.count == 2)
    let product = try #require(products.first { $0.id == small.id })
    #expect(product.units == 4)
    let costs = try #require(plan.stackCosts(small))
    let lineCosts = small.requests.compactMap { plan.productCosts(for: $0.id)?.totalCost }
    #expect(abs((costs.totalCost ?? 0) - lineCosts.reduce(0, +)) < 1e-6)

    // Every line takes its unit share of the stack's sale in the overview.
    plan.productDecisions = [
      small.id: PlannerProductDecision(targetMarket: .mainHub, saleScenario: .listedSale)
    ]
    let stackProfit = try #require(
      PlannerProfitability(plan: plan).products.first { $0.id == small.id }?.profit
    )
    var rowProfits = 0.0
    for request in small.requests {
      let row = try #require(ProductionOverviewProjector.projection(for: request.id, in: plan))
      rowProfits += try #require(overviewCalculation(row, units: 2).projectedProfit)
    }
    #expect(abs(rowProfits - stackProfit) < 1e-6)
    #expect(!plan.isSplitSale(for: small.requests[1].id))
    // The plan's scenario profit is still the sum of its stacks.
    let planProfit = try #require(plan.listedSale.profit)
    let stackProfits = PlannerProfitability(plan: plan).products.compactMap { product in
      PlannerProductEconomics.outcomes(plan: plan, requestID: product.id)
        .first { $0.market == .mainHub && $0.scenario == .listedSale }?.profit
    }
    #expect(abs(stackProfits.reduce(0, +) - planProfit) < 1e-6)
  }

  @Test
  func olderSnapshotsKeepOneSalePerLine() async throws {
    let plan = try editedPlan(try await stackPlan()) { object in
      object.removeValue(forKey: "stacksSalesByProduct")
    }
    #expect(plan.stacksSalesByProduct == nil)
    #expect(plan.saleStacks.count == 3)
    #expect(PlannerProfitability(plan: plan).products.count == 3)
  }

  @Test
  func aSplitStackSellsEveryPortionAtItsOwnSale() async throws {
    var plan = try await stackPlan()
    let small = try #require(plan.saleStacks.first)
    let portion = PlannerSalePortion(market: .mainHub, scenario: .immediateSale, units: 1)
    plan.productDecisions = [
      small.id: PlannerProductDecision(targetMarket: .mainHub, saleScenario: .listedSale)
        .addingPortion(portion)
    ]
    let product = try #require(
      PlannerProfitability(plan: plan).products.first { $0.id == small.id }
    )
    #expect(product.isSplit)
    #expect(product.mainUnits == 3)
    #expect(product.portions.map(\.units) == [1])

    let whole = PlannerProductEconomics.outcomes(plan: plan, stack: small)
    let listed = try #require(
      whole.first { $0.market == .mainHub && $0.scenario == .listedSale }
    )
    let main = try #require(product.selected)
    #expect(abs((main.netRevenue ?? 0) - (listed.netRevenue ?? 0) * 3 / 4) < 1e-6)
    // One unit into the 200 ISK buy order, minus 5 % sales tax.
    let sold = try #require(product.portions.first?.sale)
    #expect(abs((sold.netRevenue ?? 0) - 190) < 1e-6)
    // The parts carry the whole stack's costs exactly once.
    #expect(abs((product.totalCost ?? 0) - (listed.totalCost ?? 0)) < 1e-6)
    #expect(
      abs((product.profit ?? 0) - ((main.profit ?? 0) + (sold.profit ?? 0))) < 1e-6
    )

    // The overview rows add up to the split stack's profit.
    #expect(plan.isSplitSale(for: small.requests[1].id))
    var rowProfits = 0.0
    for request in small.requests {
      let row = try #require(ProductionOverviewProjector.projection(for: request.id, in: plan))
      #expect(!row.brokerFeeIsApplicable)
      rowProfits += try #require(overviewCalculation(row, units: 2).projectedProfit)
    }
    #expect(abs(rowProfits - (product.profit ?? 0)) < 1e-6)

    // A changed calculation ties a "produce anyway" to the split.
    let key = PlannerProfitability(plan: plan).confirmationKey(planID: plan.id)
    var moved = portion
    moved.units = 2
    let updated = plan.productDecisions?[small.id]?.updatingPortion(moved)
    plan.productDecisions?[small.id] = updated
    #expect(PlannerProfitability(plan: plan).confirmationKey(planID: plan.id) != key)
  }

  @Test
  func theAllianceTakesItsUnitsAndTheMainSaleKeepsTheRest() async throws {
    var plan = try await stackPlan()
    let small = try #require(plan.saleStacks.first)
    let result = PlannerAllianceSaleCalculator.calculate(
      plan: plan,
      input: PlannerAllianceSaleInput(unitPrice: 1000, acceptedQuantity: 1, feeRate: 0.02),
      requestID: small.id
    )
    #expect(result.producedQuantity == 4)
    let decision = PlannerProductDecision(targetMarket: .mainHub, saleScenario: .listedSale)
      .applyingAlliance(result, stackUnits: small.units)
    #expect(decision.targetMarket == .mainHub)
    #expect(decision.salePortions?.map(\.market) == [.allianceMarket])
    #expect(decision.salePortions?.map(\.units) == [1])
    plan.productDecisions = [small.id: decision]
    let product = try #require(
      PlannerProfitability(plan: plan).products.first { $0.id == small.id }
    )
    #expect(product.mainUnits == 3)
    let alliance = try #require(product.portions.first?.sale)
    let costs = try #require(plan.stackCosts(small).flatMap(\.totalCost))
    #expect(abs((alliance.netRevenue ?? 0) - 980) < 1e-6)
    #expect(abs((alliance.profit ?? 0) - (980 - costs / 4)) < 1e-6)

    // All units make the alliance the main sale; fewer units from an
    // alliance main sale hand the rest back to the suggestion.
    let all = PlannerAllianceSaleCalculator.calculate(
      plan: plan,
      input: PlannerAllianceSaleInput(unitPrice: 1000, acceptedQuantity: 4, feeRate: 0.02),
      requestID: small.id
    )
    let whole = decision.applyingAlliance(all, stackUnits: 4)
    #expect(whole.targetMarket == .allianceMarket)
    #expect(whole.salePortions == nil)
    let back = whole.applyingAlliance(result, stackUnits: 4)
    #expect(back.targetMarket == nil)
    #expect(back.salePortions?.map(\.units) == [1])
    // Choosing the alliance as main sale ends the alliance portion.
    #expect(back.choosingMainSale(market: .allianceMarket, scenario: nil).salePortions == nil)
  }

  @Test
  func portionsStayWithinTheStack() {
    let first = PlannerSalePortion(market: .homeHub, scenario: .listedSale, units: 5)
    let second = PlannerSalePortion(market: .coalitionHub, scenario: .listedSale, units: 10)
    let empty = PlannerSalePortion(market: .mainHub, scenario: .immediateSale, units: 0)
    let fitted = PlannerStackSale.portions([first, empty, second], units: 12)
    #expect(fitted.map(\.units) == [5, 7])
    #expect(PlannerStackSale.mainUnits(portions: fitted, units: 12) == 0)
    #expect(PlannerStackSale.portions([first], units: nil).isEmpty)
    #expect(PlannerSalePortion(market: .allianceMarket, scenario: .listedSale, units: 1).scenario == nil)
  }

  @Test
  func buyOrderDepthValuesEveryPartLikeTheMarketEngine() {
    let depth = PlannerBuyOrderDepth(
      typeID: 1,
      levels: [
        PlannerBuyOrderLevel(price: 100, volume: 2, minimumVolume: 1),
        PlannerBuyOrderLevel(price: 90, volume: 5, minimumVolume: 3),
        PlannerBuyOrderLevel(price: 80, volume: 10, minimumVolume: 1),
      ]
    )
    #expect(depth.grossRevenue(units: 1) == 100)
    // One unit is left for the 90 ISK order, below its minimum volume.
    #expect(depth.grossRevenue(units: 3) == 280)
    #expect(depth.grossRevenue(units: 5) == 470)
    #expect(depth.grossRevenue(units: 100) == nil)

    let snapshot = MarketOrderSnapshot(
      id: UUID(),
      regionID: EVEConstants.theForgeRegionID,
      locationID: EVEConstants.jitaIV4StationID,
      capturedAt: .now,
      state: .fresh,
      ordersByType: [
        1: [100.0, 90, 80, 70].map { makeOrder(typeID: 1, side: .buy, price: $0) }
      ],
      source: SourceIdentity(provider: "fixture", version: "1")
    )
    let book = PreparedMarketOrderBook(snapshot: snapshot)
    // A million units in the best order already cover the stack.
    let stored = book.buyOrderDepth(typeID: 1, quantity: 10)
    #expect(stored.levels.map(\.price) == [100])
    let quote = book.quote(typeID: 1, quantity: 10, scenario: .immediateSale)
    #expect(stored.grossRevenue(units: 10) == quote.total)
  }
}
