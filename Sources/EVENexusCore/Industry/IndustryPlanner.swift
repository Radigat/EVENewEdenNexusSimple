import Foundation

public struct IndustryBlueprintCostAllocation: Equatable, Sendable {
  public let blueprintTypeID: Int64
  public let productName: String
  public let kind: ManualBlueprintKind
  public let amount: Double
  public let source: String

  public init(
    blueprintTypeID: Int64,
    productName: String,
    kind: ManualBlueprintKind,
    amount: Double,
    source: String
  ) {
    self.blueprintTypeID = blueprintTypeID
    self.productName = productName
    self.kind = kind
    self.amount = amount
    self.source = source
  }
}

public struct IndustryProductionEfficiency: Equatable, Sendable {
  public let materialEfficiency: Int
  public let timeEfficiency: Int

  public init(materialEfficiency: Int, timeEfficiency: Int) {
    self.materialEfficiency = materialEfficiency
    self.timeEfficiency = timeEfficiency
  }

  public var isValid: Bool {
    (0...10).contains(materialEfficiency)
      && (0...20).contains(timeEfficiency)
  }
}

public struct IndustryPlanningContext: Sendable {
  public let manufacturingProfile: ManufacturingProfile
  public let reactionProfile: ReactionProfile?
  public let productionBasis: ProductionBasis?
  public let catalog: any IndustryCatalogQuerying
  public let market: MarketOrderSnapshot
  public let homeMarket: MarketOrderSnapshot?
  public let coalitionMarket: MarketOrderSnapshot?
  public let mainContractReferences: PublicContractReferenceSnapshot?
  public let homeContractReferences: PublicContractReferenceSnapshot?
  public let coalitionContractReferences: PublicContractReferenceSnapshot?
  public let adjustedPrices: [Int64: AdjustedPrice]
  public let systemIndices: [IndustrySystemIndex]
  public let availableStock: [Int64: Int64]
  public internal(set) var procurementPreferences: [Int64: MaterialProcurementPreference]
  public let defaultPurchaseLocation: ProcurementLocation
  /// The markets materials may be bought from; `nil` buys only at the Main Hub.
  public let purchaseMarkets: [PlannerPurchaseMarket]?
  public let assetSource: StockSource?
  public let sdeBuild: Int
  public let snapshotIDs: [UUID]
  public let inputWarnings: [DomainWarning]
  public let homeMarketWarnings: [DomainWarning]
  public let coalitionMarketWarnings: [DomainWarning]
  public let contractReferenceWarnings: [DomainWarning]
  public let salesTaxRate: Double?
  public let brokerFeeRate: Double?
  public let homeSalesTaxRate: Double?
  public let homeBrokerFeeRate: Double?
  public let coalitionSalesTaxRate: Double?
  public let coalitionBrokerFeeRate: Double?
  public let blueprintCostAllocations: [Int64: IndustryBlueprintCostAllocation]
  public let requiresCompleteBlueprintCosts: Bool
  public let productionEfficiencies: [Int64: IndustryProductionEfficiency]
  public let blueprintSupplyPlans: [Int64: BlueprintSupplyPlan]
  public let planID: UUID?
  public let characterCapabilities: [CharacterCapabilitySnapshot]
  /// The characters chosen for production; `nil` calculates durations without
  /// skills and implants.
  public let jobCharacters: IndustryJobCharacterAssignment?
  public let jumpFreighterRoute: Sourced<JumpRouteSnapshot>?
  public let jumpFreighterRouteWarnings: [DomainWarning]
  public let capitalJumpRoutes: [Int64: Sourced<CapitalJumpRouteSnapshot>]
  public let capitalJumpRouteWarnings: [DomainWarning]
  /// Per-plan choice whether final products and intermediates are split.
  public let jobSplitting: IndustryJobSplitting
  /// Per-plan logistics charge mode (owner decision 28.11.2026); `nil`
  /// keeps the default of the logistics settings. Already applied to
  /// `productionBasis.logistics`.
  public let logisticsChargeMode: LogisticsContractChargeMode?
  /// The cheapest supply decides every material without a preference; the
  /// preferences then hold only the owner's manual choices (30.10.2026).
  public let automaticSupply: Bool
  /// The owner's manual choices of a Planner run. Non-`nil` also values builds
  /// with the Blueprint cost and the ME of the chosen source.
  public let manualSupplyTypeIDs: Set<Int64>?
  /// Owned formulas that travel from the Main Hub with the materials.
  public let formulaShipments: [PlannerFormulaShipment]
  /// Production cost of the same order calculated without any stock. The stock
  /// value makes this plan cost the same (owner decision 2026-10-31); `nil`
  /// values each stocked material on its own.
  public internal(set) var stockReferenceProductionCost: Double?

  public init(
    manufacturingProfile: ManufacturingProfile,
    reactionProfile: ReactionProfile? = nil,
    productionBasis: ProductionBasis? = nil,
    catalog: any IndustryCatalogQuerying,
    market: MarketOrderSnapshot,
    homeMarket: MarketOrderSnapshot? = nil,
    coalitionMarket: MarketOrderSnapshot? = nil,
    mainContractReferences: PublicContractReferenceSnapshot? = nil,
    homeContractReferences: PublicContractReferenceSnapshot? = nil,
    coalitionContractReferences: PublicContractReferenceSnapshot? = nil,
    adjustedPrices: [Int64: AdjustedPrice],
    systemIndices: [IndustrySystemIndex],
    availableStock: [Int64: Int64] = [:],
    procurementPreferences: [Int64: MaterialProcurementPreference] = [:],
    defaultPurchaseLocation: ProcurementLocation = .jita,
    purchaseMarkets: [PlannerPurchaseMarket]? = nil,
    assetSource: StockSource? = nil,
    sdeBuild: Int,
    snapshotIDs: [UUID] = [],
    inputWarnings: [DomainWarning] = [],
    homeMarketWarnings: [DomainWarning] = [],
    coalitionMarketWarnings: [DomainWarning] = [],
    contractReferenceWarnings: [DomainWarning] = [],
    salesTaxRate: Double? = nil,
    brokerFeeRate: Double? = nil,
    homeSalesTaxRate: Double? = nil,
    homeBrokerFeeRate: Double? = nil,
    coalitionSalesTaxRate: Double? = nil,
    coalitionBrokerFeeRate: Double? = nil,
    blueprintCostAllocations: [Int64: IndustryBlueprintCostAllocation] = [:],
    requiresCompleteBlueprintCosts: Bool = false,
    productionEfficiencies: [Int64: IndustryProductionEfficiency] = [:],
    blueprintSupplyPlans: [Int64: BlueprintSupplyPlan] = [:],
    planID: UUID? = nil,
    characterCapabilities: [CharacterCapabilitySnapshot] = [],
    jumpFreighterRoute: Sourced<JumpRouteSnapshot>? = nil,
    jumpFreighterRouteWarnings: [DomainWarning] = [],
    capitalJumpRoutes: [Int64: Sourced<CapitalJumpRouteSnapshot>] = [:],
    capitalJumpRouteWarnings: [DomainWarning] = [],
    jobSplitting: IndustryJobSplitting = .init(),
    automaticSupply: Bool = false,
    manualSupplyTypeIDs: Set<Int64>? = nil,
    formulaShipments: [PlannerFormulaShipment] = [],
    stockReferenceProductionCost: Double? = nil,
    jobCharacters: IndustryJobCharacterAssignment? = nil,
    logisticsChargeMode: LogisticsContractChargeMode? = nil
  ) {
    self.stockReferenceProductionCost = stockReferenceProductionCost
    self.formulaShipments = formulaShipments
    self.automaticSupply = automaticSupply
    self.manualSupplyTypeIDs = manualSupplyTypeIDs
    self.manufacturingProfile = manufacturingProfile
    self.reactionProfile = reactionProfile
    // Logistics prices with resolved hub systems for Jump Freighter service
    // routes and with the per-plan charge mode.
    self.productionBasis = productionBasis.map { basis in
      var resolved = basis
      resolved.logistics = basis.resolvedLogistics(chargeMode: logisticsChargeMode)
      return resolved
    }
    self.logisticsChargeMode = logisticsChargeMode
    self.catalog = catalog
    self.market = market
    self.homeMarket = homeMarket
    self.coalitionMarket = coalitionMarket
    self.mainContractReferences = mainContractReferences
    self.homeContractReferences = homeContractReferences
    self.coalitionContractReferences = coalitionContractReferences
    self.adjustedPrices = adjustedPrices
    self.systemIndices = systemIndices
    self.availableStock = availableStock
    self.procurementPreferences = procurementPreferences
    self.defaultPurchaseLocation = defaultPurchaseLocation
    self.purchaseMarkets = purchaseMarkets
    self.assetSource = assetSource
    self.sdeBuild = sdeBuild
    self.snapshotIDs = snapshotIDs
    self.inputWarnings = inputWarnings
    self.homeMarketWarnings = homeMarketWarnings
    self.coalitionMarketWarnings = coalitionMarketWarnings
    self.contractReferenceWarnings = contractReferenceWarnings
    self.salesTaxRate = salesTaxRate
    self.brokerFeeRate = brokerFeeRate
    self.homeSalesTaxRate = homeSalesTaxRate
    self.homeBrokerFeeRate = homeBrokerFeeRate
    self.coalitionSalesTaxRate = coalitionSalesTaxRate
    self.coalitionBrokerFeeRate = coalitionBrokerFeeRate
    self.blueprintCostAllocations = blueprintCostAllocations
    self.requiresCompleteBlueprintCosts = requiresCompleteBlueprintCosts
    self.productionEfficiencies = productionEfficiencies
    self.blueprintSupplyPlans = blueprintSupplyPlans
    self.planID = planID
    self.characterCapabilities = characterCapabilities
    self.jobCharacters = jobCharacters
    self.jumpFreighterRoute = jumpFreighterRoute
    self.jumpFreighterRouteWarnings = jumpFreighterRouteWarnings
    self.capitalJumpRoutes = capitalJumpRoutes
    self.capitalJumpRouteWarnings = capitalJumpRouteWarnings
    self.jobSplitting = jobSplitting
  }
}

public enum IndustryPlannerError: Error, Equatable, Sendable {
  case invalidInput([ProductionInputError])
  case unknownProduct(line: Int, name: String)
  case missingBlueprint(line: Int, name: String)
  case invalidStock(line: Int, value: String)
  case cycle([Int64])
  case unsupportedInvention(typeID: Int64)
  case complexityLimit
  case invalidProductionEfficiency(typeID: Int64)
}

extension IndustryPlannerError: LocalizedError {
  /// Format key shared with the app's translations, with its arguments.
  public var message: (format: String, arguments: [CVarArg]) {
    switch self {
    case .invalidInput(let errors):
      (
        "The product input is invalid: %@",
        [errors.map { "\($0.lineNumber): \($0.message)" }.joined(separator: "; ")]
      )
    case .unknownProduct(let line, let name):
      ("Line %lld: The product “%@” is unknown. Check the spelling.", [Int64(line), name])
    case .missingBlueprint(let line, let name):
      ("Line %lld: No Blueprint or reaction is known for “%@”.", [Int64(line), name])
    case .invalidStock(let line, let value):
      ("Manual stock, line %lld: “%@” is not valid. Use Item name | Quantity.", [Int64(line), value])
    case .cycle:
      ("The production chain of this plan contains a cycle.", [])
    case .unsupportedInvention(let typeID):
      ("Type %lld can only be made through invention and cannot be planned directly.", [typeID])
    case .complexityLimit:
      ("The production chain of this plan is too large to calculate.", [])
    case .invalidProductionEfficiency(let typeID):
      ("The Blueprint efficiency values of type %lld are invalid.", [typeID])
    }
  }

  public var errorDescription: String? {
    String(format: message.format, arguments: message.arguments)
  }
}

private struct OreRefiningOptimizationResult {
  let purchases: [OreRefiningPurchase]
  let coveredMinerals: [Int64: Int64]
  let remainingDirectMinerals: [Int64: Int64]
  let warnings: [DomainWarning]
}

private struct OreRefiningProposal {
  let purchase: OreRefiningPurchase
  let covered: [Int64: Int64]
  let cargo: LogisticsCargoItem
  let estimatedSavings: Double
  let isDepthLimited: Bool
}

public struct IndustryPlannerInputPreparation: Sendable {
  public let requests: [ProductionRequestLine]
  public let productTypeIDsByRequestID: [UUID: Int64]
  public let marketTypeIDs: Set<Int64>
  public let requestedProductTypeIDs: Set<Int64>
  public let requestedSelfJumpCapitals: [CapitalSelfJumpProduct]

  public init(
    requests: [ProductionRequestLine],
    productTypeIDsByRequestID: [UUID: Int64],
    marketTypeIDs: Set<Int64>,
    requestedProductTypeIDs: Set<Int64>,
    requestedSelfJumpCapitals: [CapitalSelfJumpProduct]
  ) {
    self.requests = requests
    self.productTypeIDsByRequestID = productTypeIDsByRequestID
    self.marketTypeIDs = marketTypeIDs
    self.requestedProductTypeIDs = requestedProductTypeIDs
    self.requestedSelfJumpCapitals = requestedSelfJumpCapitals
  }
}

public struct IndustryPlanner: Sendable {
  public init() {}

  /// Resolves and traverses planner input once for all data-loading decisions.
  /// The returned value can be reused by `plan(preparation:context:)` so an
  /// interactive recalculation does not parse or resolve the same roots again.
  public func prepare(
    input: String,
    catalog: any IndustryCatalogQuerying,
    includeCompressedOreOptions: Bool = false,
    includeJumpFuelIsotopes: Bool = false
  ) async throws -> IndustryPlannerInputPreparation {
    let parsed = ProductionInputParser.parse(input)
    guard parsed.errors.isEmpty else {
      throw IndustryPlannerError.invalidInput(parsed.errors)
    }

    var productTypeIDsByRequestID: [UUID: Int64] = [:]
    var productTypeIDsByName: [String: Int64] = [:]
    var requestedProductTypeIDs = Set<Int64>()
    for request in parsed.requests {
      let typeID: Int64
      if let cached = productTypeIDsByName[request.productName] {
        typeID = cached
      } else if let resolved = try await catalog.typeID(named: request.productName) {
        typeID = resolved
        productTypeIDsByName[request.productName] = resolved
      } else {
        throw IndustryPlannerError.unknownProduct(
          line: request.lineNumber,
          name: request.productName
        )
      }
      productTypeIDsByRequestID[request.id] = typeID
      requestedProductTypeIDs.insert(typeID)
    }

    var marketTypeIDs = Set<Int64>()
    var visited = Set<Int64>()
    for typeID in requestedProductTypeIDs.sorted() {
      try await collectMarketTypes(
        typeID: typeID,
        catalog: catalog,
        path: [],
        visited: &visited,
        result: &marketTypeIDs
      )
    }
    if includeCompressedOreOptions,
      let options = try? await catalog.compressedOreOptions(
        producing: marketTypeIDs
      )
    {
      marketTypeIDs.formUnion(options.map(\.typeID))
    }
    if includeJumpFuelIsotopes {
      marketTypeIDs.formUnion(JumpFuelIsotope.marketTypeIDs)
    }

    // The SQLite catalog can resolve these immutable facts in bounded batch
    // queries. Warming the calculation-scoped catalog here removes hundreds
    // of repeated actor/SQLite round trips while the same graph is expanded.
    let metadataTypeIDs = marketTypeIDs
    async let resolvedNames = catalog.typeNames(ids: metadataTypeIDs)
    async let resolvedClassifications = catalog.industryClassifications(
      typeIDs: metadataTypeIDs
    )
    _ = try await (resolvedNames, resolvedClassifications)

    var capitalProducts: [Int64: CapitalSelfJumpProduct] = [:]
    for request in parsed.requests {
      guard let typeID = productTypeIDsByRequestID[request.id],
        capitalProducts[typeID] == nil
      else { continue }
      let classification = try await catalog.industryClassification(
        productTypeID: typeID
      )
      let canonicalName =
        try await catalog.typeName(id: typeID)
        ?? request.productName
      if let product = CapitalSelfJumpPolicy.product(
        typeID: typeID,
        name: canonicalName,
        classification: classification
      ) {
        capitalProducts[typeID] = product
      }
    }

    return IndustryPlannerInputPreparation(
      requests: parsed.requests,
      productTypeIDsByRequestID: productTypeIDsByRequestID,
      marketTypeIDs: marketTypeIDs,
      requestedProductTypeIDs: requestedProductTypeIDs,
      requestedSelfJumpCapitals: capitalProducts.values.sorted {
        $0.typeID < $1.typeID
      }
    )
  }

  public func requiredMarketTypeIDs(
    input: String,
    catalog: any IndustryCatalogQuerying,
    includeCompressedOreOptions: Bool = false,
    includeJumpFuelIsotopes: Bool = false
  ) async throws -> Set<Int64> {
    let parsed = ProductionInputParser.parse(input)
    guard parsed.errors.isEmpty else {
      throw IndustryPlannerError.invalidInput(parsed.errors)
    }
    var result = Set<Int64>()
    var visited = Set<Int64>()
    for request in parsed.requests {
      guard
        let typeID = try await catalog.typeID(
          named: request.productName
        )
      else {
        throw IndustryPlannerError.unknownProduct(
          line: request.lineNumber,
          name: request.productName
        )
      }
      try await collectMarketTypes(
        typeID: typeID,
        catalog: catalog,
        path: [],
        visited: &visited,
        result: &result
      )
    }
    if includeCompressedOreOptions {
      // A legacy adapter can still produce a valid direct-mineral plan. The
      // calculation phase records the missing typeMaterials capability as an
      // explicit warning instead of failing before market data can load.
      if let options = try? await catalog.compressedOreOptions(
        producing: result
      ) {
        result.formUnion(options.map(\.typeID))
      }
    }
    if includeJumpFuelIsotopes {
      result.formUnion(JumpFuelIsotope.marketTypeIDs)
    }
    return result
  }

  public func requestedProductTypeIDs(
    input: String,
    catalog: any IndustryCatalogQuerying
  ) async throws -> Set<Int64> {
    let parsed = ProductionInputParser.parse(input)
    guard parsed.errors.isEmpty else {
      throw IndustryPlannerError.invalidInput(parsed.errors)
    }
    var result = Set<Int64>()
    for request in parsed.requests {
      guard let typeID = try await catalog.typeID(named: request.productName)
      else {
        throw IndustryPlannerError.unknownProduct(
          line: request.lineNumber,
          name: request.productName
        )
      }
      result.insert(typeID)
    }
    return result
  }

  public func requestedSelfJumpCapitals(
    input: String,
    catalog: any IndustryCatalogQuerying
  ) async throws -> [CapitalSelfJumpProduct] {
    let parsed = ProductionInputParser.parse(input)
    guard parsed.errors.isEmpty else {
      throw IndustryPlannerError.invalidInput(parsed.errors)
    }
    var products: [Int64: CapitalSelfJumpProduct] = [:]
    for request in parsed.requests {
      guard let typeID = try await catalog.typeID(named: request.productName)
      else {
        throw IndustryPlannerError.unknownProduct(
          line: request.lineNumber,
          name: request.productName
        )
      }
      let classification = try await catalog.industryClassification(
        productTypeID: typeID
      )
      let canonicalName =
        try await catalog.typeName(id: typeID)
        ?? request.productName
      if let product = CapitalSelfJumpPolicy.product(
        typeID: typeID,
        name: canonicalName,
        classification: classification
      ) {
        products[typeID] = product
      }
    }
    return products.values.sorted { $0.typeID < $1.typeID }
  }

  public func plan(
    input: String,
    context: IndustryPlanningContext
  ) async throws -> IndustryPlanSnapshot {
    let parsed = ProductionInputParser.parse(input)
    guard parsed.errors.isEmpty else {
      throw IndustryPlannerError.invalidInput(parsed.errors)
    }
    var productTypeIDsByRequestID: [UUID: Int64] = [:]
    for request in parsed.requests {
      guard let typeID = try await context.catalog.typeID(named: request.productName)
      else {
        throw IndustryPlannerError.unknownProduct(
          line: request.lineNumber,
          name: request.productName
        )
      }
      productTypeIDsByRequestID[request.id] = typeID
    }
    return try await plan(
      requests: parsed.requests,
      productTypeIDsByRequestID: productTypeIDsByRequestID,
      context: context,
      reusableMakeOrBuyAnalyses: [:]
    )
  }

  public func plan(
    preparation: IndustryPlannerInputPreparation,
    context: IndustryPlanningContext
  ) async throws -> IndustryPlanSnapshot {
    try await preloadPlanningMetadata(
      typeIDs: preparation.marketTypeIDs,
      catalog: context.catalog
    )
    return try await plan(
      requests: preparation.requests,
      productTypeIDsByRequestID: preparation.productTypeIDsByRequestID,
      context: context,
      reusableMakeOrBuyAnalyses: [:]
    )
  }

  /// Runs an immediate second scenario against the same immutable SDE,
  /// market, facility and rule inputs while reusing matching full-quantity
  /// make-or-buy comparisons from the first pass. Stock, procurement choices
  /// and Blueprint allocations may differ; a changed market/SDE/rule identity
  /// disables reuse automatically.
  public func plan(
    preparation: IndustryPlannerInputPreparation,
    context: IndustryPlanningContext,
    reusingMakeOrBuyAnalysesFrom baseline: IndustryPlanSnapshot
  ) async throws -> IndustryPlanSnapshot {
    try await preloadPlanningMetadata(
      typeIDs: preparation.marketTypeIDs,
      catalog: context.catalog
    )
    let canReuse =
      baseline.provenance.sdeBuild == context.sdeBuild
      && baseline.provenance.ruleVersion == IndustryRuleSet.current.version
      && baseline.provenance.snapshotIDs.contains(context.market.id)
    let reusableAnalyses =
      canReuse
      ? Dictionary(
        uniqueKeysWithValues: baseline.materials.compactMap { material in
          material.makeOrBuyAnalysis.map { (material.typeID, $0) }
        }
      ) : [:]
    return try await plan(
      requests: preparation.requests,
      productTypeIDsByRequestID: preparation.productTypeIDsByRequestID,
      context: context,
      reusableMakeOrBuyAnalyses: reusableAnalyses
    )
  }

  private func plan(
    requests: [ProductionRequestLine],
    productTypeIDsByRequestID: [UUID: Int64],
    context: IndustryPlanningContext,
    reusableMakeOrBuyAnalyses: [Int64: MaterialMakeOrBuyAnalysis]
  ) async throws -> IndustryPlanSnapshot {
    var passContext = context
    var reusable = reusableMakeOrBuyAnalyses
    var snapshot = try await singlePlan(
      requests: requests,
      productTypeIDsByRequestID: productTypeIDsByRequestID,
      context: passContext,
      reusableMakeOrBuyAnalyses: reusable
    )
    if context.automaticSupply {
      // Each pass applies the recommendations of the previous one. A bought
      // parent hides its inputs and changes quantities, so the graph settles
      // over a few passes; the pass limit keeps a rounding flip deterministic.
      let locked =
        context.manualSupplyTypeIDs ?? Set(context.procurementPreferences.keys)
      var settled = false
      for _ in 1..<Self.maximumAutomaticSupplyPasses {
        let decided = MakeOrBuyRecommendationApplication(
          materials: snapshot.materials,
          existingPreferences: passContext.procurementPreferences,
          mainHub: context.defaultPurchaseLocation,
          lockedTypeIDs: locked
        ).preferences.reduce(into: [Int64: MaterialProcurementPreference]()) {
          result, entry in
          var preference = entry.value
          if !locked.contains(entry.key) {
            preference.usesAvailableStockFirst = true
          }
          result[entry.key] = preference
        }
        settled = snapshot.materials.allSatisfy {
          guard let procurement = $0.procurement,
            let next = decided[$0.typeID]
          else { return true }
          return procurement.supplyMode == next.supplyMode
            && procurement.usesAvailableStockFirst == next.usesAvailableStockFirst
        }
        if settled { break }
        passContext.procurementPreferences = decided
        reusable = Dictionary(
          uniqueKeysWithValues: snapshot.materials.compactMap { material in
            material.makeOrBuyAnalysis.map { (material.typeID, $0) }
          }
        )
        snapshot = try await singlePlan(
          requests: requests,
          productTypeIDsByRequestID: productTypeIDsByRequestID,
          context: passContext,
          reusableMakeOrBuyAnalyses: reusable
        )
      }
      if !settled {
        snapshot.warnings.append(
          DomainWarning(
            code: "planner.automatic-supply-not-settled",
            message:
              "The automatic build or buy choice did not settle; the plan shows the last calculated choice.",
            severity: .information
          )
        )
      }
    }
    if let manual = context.manualSupplyTypeIDs
      ?? (context.automaticSupply
        ? Set(context.procurementPreferences.keys) : nil)
    {
      for index in snapshot.materials.indices {
        snapshot.materials[index].isManualSupply =
          manual.contains(snapshot.materials[index].typeID)
      }
    }
    return snapshot
  }

  private static let maximumAutomaticSupplyPasses = 5

  private func singlePlan(
    requests: [ProductionRequestLine],
    productTypeIDsByRequestID: [UUID: Int64],
    context: IndustryPlanningContext,
    reusableMakeOrBuyAnalyses: [Int64: MaterialMakeOrBuyAnalysis]
  ) async throws -> IndustryPlanSnapshot {
    PlannerCalculationMetrics.count(.planPasses)
    if let invalid = context.productionEfficiencies.first(where: {
      !$0.value.isValid
    }) {
      throw IndustryPlannerError.invalidProductionEfficiency(
        typeID: invalid.key
      )
    }

    var state = BuildState(
      stock: context.availableStock,
      warnings:
        context.inputWarnings + context.homeMarketWarnings
        + context.coalitionMarketWarnings + context.contractReferenceWarnings
    )
    state.installBlueprintSupplyPlans(context.blueprintSupplyPlans)
    for request in requests {
      guard let typeID = productTypeIDsByRequestID[request.id] else {
        throw IndustryPlannerError.unknownProduct(
          line: request.lineNumber,
          name: request.productName
        )
      }
      guard
        let definition = try await context.catalog
          .productionDefinition(productTypeID: typeID)
      else {
        throw IndustryPlannerError.missingBlueprint(
          line: request.lineNumber,
          name: request.productName
        )
      }
      guard definition.activity.kind != .invention else {
        throw IndustryPlannerError.unsupportedInvention(typeID: typeID)
      }
      guard
        let outputQuantity = definition.activity.products.first(where: {
          $0.typeID == definition.productTypeID
        })?.quantity,
        outputQuantity > 0
      else {
        throw IndustryPlannerError.missingBlueprint(
          line: request.lineNumber,
          name: request.productName
        )
      }
      let requestedRuns = Self.runsRequired(
        wantedQuantity: request.wantedQuantity,
        outputPerRun: outputQuantity
      )
      try await expand(
        definition: definition,
        requestedQuantity: Int64(request.wantedQuantity),
        requestedRuns: requestedRuns,
        requestedME: request.materialEfficiency,
        requestedTE: request.timeEfficiency,
        topLevelID: request.id,
        path: [],
        context: context,
        state: &state
      )
    }

    try await reconcileJobPieces(context: context, state: &state)
    return try await finish(
      requests: requests,
      context: context,
      state: state,
      reusableMakeOrBuyAnalyses: reusableMakeOrBuyAnalyses
    )
  }

  /// Rebuilds the job list and all material quantities from the final job
  /// pieces. The expansion above records demand per production-tree branch;
  /// here every produced product gets one aggregated demand, its jobs are
  /// split by the scheduling rules (`splitRuns`), and every input is rounded
  /// per piece exactly as EVE rounds per installed job. Products are
  /// processed after all of their consumers, so rounding changes propagate
  /// to intermediates. Jobs bound to a concrete supplied Blueprint (BPO or
  /// BPC) stay whole; only jobs without a concrete Blueprint are split, which
  /// assumes enough copies are available. The production tree keeps its
  /// per-branch quantities.
  private func reconcileJobPieces(
    context: IndustryPlanningContext,
    state: inout BuildState
  ) async throws {
    guard !state.jobDefinitions.isEmpty else { return }
    let scheduling = context.productionBasis?.scheduling ?? .init()
    let slotGroups = scheduling.resolvedSlotGroups(
      capabilities: context.characterCapabilities
    ).groups
    let owners = Self.ownerProductTypeIDs(of: state.nodes)
    func compatibleSlots(_ job: JobDefinition) -> Int {
      let allowed = Self.slotCharacterIDs(job, context: context)
      return slotGroups.filter { $0.serves(job.slotActivity, allowedCharacterIDs: allowed) }
        .reduce(0) { $0 + $1.count }
    }
    func splits(_ job: JobDefinition) -> Bool {
      job.isTopLevel
        ? context.jobSplitting.splitsFinalProducts
        : context.jobSplitting.splitsIntermediates
    }
    func pieces(of job: JobDefinition) -> [JobDefinition] {
      let runs =
        job.blueprintSupplyJobID == nil && splits(job)
        ? scheduling.splitRuns(
          runs: job.runs,
          durationSeconds: Self.jobDurationSeconds(job, context: context, owners: owners),
          activity: job.slotActivity,
          compatibleSlots: compatibleSlots(job)
        )
        : [job.runs]
      return runs.enumerated().map { index, pieceRuns in
        job.withRuns(pieceRuns, piece: index + 1, pieceCount: runs.count)
      }
    }
    var need: [Int64: Int64] = [:]
    func consume(_ job: JobDefinition) {
      for material in job.definition.activity.materials {
        need[material.typeID] = Self.saturatedAdd(
          need[material.typeID, default: 0],
          Self.pieceMaterialQuantity(job, material: material, context: context)
        )
      }
    }

    var supply = BuildState(stock: [:])
    supply.installBlueprintSupplyPlans(context.blueprintSupplyPlans)
    var reconciled: [JobDefinition] = []
    let topLevelJobs = state.jobDefinitions.filter(\.isTopLevel)
    // Top-level runs come from the request lines; replaying their Blueprint
    // consumption keeps the supply cursor aligned for the intermediates.
    var topLevelRuns: [Int64: (definition: BlueprintDefinition, runs: Int)] = [:]
    for job in topLevelJobs where job.definition.activity.kind != .reaction {
      let current = topLevelRuns[job.definition.blueprintTypeID]
      topLevelRuns[job.definition.blueprintTypeID] = (
        job.definition,
        (current?.runs ?? 0).addingReportingOverflow(job.runs).partialValue
      )
    }
    for (blueprintTypeID, entry) in topLevelRuns.sorted(by: { $0.key < $1.key }) {
      _ = supply.consumeBlueprintJobs(
        blueprintTypeID: blueprintTypeID,
        blueprintName: try await context.catalog.typeName(id: blueprintTypeID),
        requiredRuns: entry.runs,
        fallbackME: 0,
        fallbackTE: 0
      )
    }
    // Unsplit final products keep one job per request line.
    let finalJobs =
      context.jobSplitting.splitsFinalProducts
      ? Self.mergedTopLevelJobs(topLevelJobs) : topLevelJobs
    for job in finalJobs {
      for piece in pieces(of: job) {
        reconciled.append(piece)
        consume(piece)
      }
    }

    // Produced intermediates: the expansion's products plus every material
    // whose procurement is "produce" and that has a supported definition.
    var definitions: [Int64: BlueprintDefinition] = [:]
    for job in state.jobDefinitions where !job.isTopLevel {
      definitions[job.definition.productTypeID] = job.definition
    }
    var pending = Array(Set(topLevelJobs.map(\.definition)
      .flatMap { $0.activity.materials.map(\.typeID) })
      .union(definitions.values.flatMap { $0.activity.materials.map(\.typeID) }))
      .sorted()
    var inspected: Set<Int64> = Set(definitions.keys)
    while let typeID = pending.popLast() {
      guard inspected.insert(typeID).inserted,
        state.procurement[typeID]?.supplyMode == .produce,
        let definition = try await context.catalog.productionDefinition(
          productTypeID: typeID
        ),
        definition.activity.kind != .invention
      else { continue }
      definitions[typeID] = definition
      pending.append(contentsOf: definition.activity.materials.map(\.typeID))
    }
    var consumers: [Int64: Int] = [:]
    for (typeID, definition) in definitions {
      for input in Set(definition.activity.materials.map(\.typeID))
      where input != typeID && definitions[input] != nil {
        consumers[input, default: 0] += 1
      }
    }
    var ready = definitions.keys.filter { consumers[$0, default: 0] == 0 }.sorted()
    var stockUsed: [Int64: Int64] = [:]
    var toProduce: [Int64: Int64] = [:]
    func stockShare(_ typeID: Int64, demand: Int64) -> Int64 {
      guard let preference = state.procurement[typeID],
        preference.supplyMode == .warehouse
          || preference.usesAvailableStockFirst
      else { return 0 }
      return min(max(0, context.availableStock[typeID, default: 0]), demand)
    }
    while !ready.isEmpty {
      let typeID = ready.removeFirst()
      guard let definition = definitions[typeID] else { continue }
      let demand = need[typeID, default: 0]
      let fromStock = stockShare(typeID, demand: demand)
      if fromStock > 0 { stockUsed[typeID] = fromStock }
      let output = max(1, definition.activity.products.first?.quantity ?? 1)
      let runs = Self.runsRequired(
        wantedQuantity: demand - fromStock,
        outputPerRun: output
      )
      if runs > 0 {
        toProduce[typeID] = Self.saturatedMultiply(Int64(runs), output)
        let template = try await intermediateJobTemplate(
          definition: definition,
          context: context
        )
        let slices =
          definition.activity.kind == .reaction
          ? [BlueprintJobSlice.fallback(runs: runs, me: 0, te: 0)]
          : supply.consumeBlueprintJobs(
            blueprintTypeID: definition.blueprintTypeID,
            blueprintName: try await context.catalog.typeName(
              id: definition.blueprintTypeID
            ),
            requiredRuns: runs,
            fallbackME: template.me,
            fallbackTE: template.te
          )
        for slice in Self.mergedSlices(slices) {
          let job = JobDefinition(
            definition: definition,
            runs: slice.runs,
            me: slice.me,
            te: slice.te,
            isTopLevel: false,
            facilitySelection: template.facilitySelection,
            selectedStructure: template.selectedStructure,
            blueprintSupplyJobID: slice.supplyJobID,
            blueprintSource: slice.source
          )
          for piece in pieces(of: job) {
            reconciled.append(piece)
            consume(piece)
          }
        }
      }
      for input in Set(definition.activity.materials.map(\.typeID))
      where input != typeID && definitions[input] != nil {
        consumers[input, default: 0] -= 1
        if consumers[input] == 0 { ready.append(input) }
      }
      ready.sort()
    }

    var toBuy: [Int64: Int64] = [:]
    for (typeID, demand) in need where definitions[typeID] == nil {
      let fromStock = stockShare(typeID, demand: demand)
      if fromStock > 0 { stockUsed[typeID] = fromStock }
      if demand > fromStock { toBuy[typeID] = demand - fromStock }
      if state.procurement[typeID] == nil {
        state.procurement[typeID] = MaterialProcurementPreference(
          supplyMode: .buy,
          purchaseLocation: context.defaultPurchaseLocation
        )
      }
    }
    var stock = context.availableStock
    for (typeID, used) in stockUsed {
      stock[typeID] = max(0, stock[typeID, default: 0] - used)
    }
    state.required = need
    state.stockUsed = stockUsed
    state.toBuy = toBuy
    state.toProduce = toProduce
    state.stock = stock
    state.jobDefinitions = reconciled
    let shortfallCode = "industry.blueprint-supply-insufficient-runs"
    state.warnings.removeAll { $0.code == shortfallCode }
    state.warnings.append(
      contentsOf: supply.warnings.filter { $0.code == shortfallCode }
    )
  }

  /// Facility and fallback ME/TE of an intermediate job, as in `expand`.
  private func intermediateJobTemplate(
    definition: BlueprintDefinition,
    context: IndustryPlanningContext
  ) async throws -> (
    facilitySelection: ProductionFacilitySelection?,
    selectedStructure: ConfiguredIndustryStructure?,
    me: Int,
    te: Int
  ) {
    let isReaction = definition.activity.kind == .reaction
    let classification = try await context.catalog.industryClassification(
      productTypeID: definition.productTypeID
    )
    let manufacturingCategory =
      isReaction ? nil : classification?.manufacturingCategory ?? .module
    let facilitySelection = manufacturingCategory.flatMap {
      context.productionBasis?.selection(for: $0)
    }
    let selectedStructure = facilitySelection.flatMap {
      context.productionBasis?.structure(id: $0.structureID)
    }
    let efficiency = context.productionEfficiencies[definition.productTypeID]
    let me =
      isReaction
      ? 0
      : efficiency?.materialEfficiency
        ?? context.productionBasis?.defaultIntermediateME
        ?? context.manufacturingProfile.defaultIntermediateME
    let te =
      isReaction
      ? 0
      : efficiency?.timeEfficiency
        ?? context.productionBasis?.defaultIntermediateTE
        ?? context.manufacturingProfile.defaultIntermediateTE
    return (facilitySelection, selectedStructure, me, te)
  }

  /// Joins top-level jobs of several request lines for the same product into
  /// one job before it is split, so the scheduling rules see the whole
  /// demand instead of splitting every line separately. Only jobs without a
  /// concrete supplied Blueprint are joined, and only when Blueprint, ME, TE
  /// and facility match; jobs bound to a supplied BPO/BPC stay as they are.
  private static func mergedTopLevelJobs(
    _ jobs: [JobDefinition]
  ) -> [JobDefinition] {
    var result: [JobDefinition] = []
    for job in jobs {
      if job.blueprintSupplyJobID == nil,
        let index = result.firstIndex(where: {
          $0.blueprintSupplyJobID == nil
            && $0.definition == job.definition
            && $0.me == job.me
            && $0.te == job.te
            && $0.facilitySelection == job.facilitySelection
            && $0.selectedStructure == job.selectedStructure
            && $0.blueprintSource == job.blueprintSource
        })
      {
        let existing = result[index]
        result[index] = existing.withRuns(
          existing.runs.addingReportingOverflow(job.runs).partialValue,
          piece: 1,
          pieceCount: 1
        )
      } else {
        result.append(job)
      }
    }
    return result
  }

  /// Joins slices of the same supplied Blueprint job (an original can
  /// receive the remaining demand as a second slice).
  private static func mergedSlices(
    _ slices: [BlueprintJobSlice]
  ) -> [BlueprintJobSlice] {
    var result: [BlueprintJobSlice] = []
    for slice in slices {
      if let id = slice.supplyJobID,
        let index = result.firstIndex(where: { $0.supplyJobID == id })
      {
        let existing = result[index]
        result[index] = BlueprintJobSlice(
          supplyJobID: id,
          source: existing.source,
          runs: existing.runs.addingReportingOverflow(slice.runs).partialValue,
          me: existing.me,
          te: existing.te
        )
      } else {
        result.append(slice)
      }
    }
    return result
  }

  /// Input quantity of one installed job (per-job rounding).
  private static func pieceMaterialQuantity(
    _ job: JobDefinition,
    material: BlueprintMaterial,
    context: IndustryPlanningContext
  ) -> Int64 {
    if job.definition.activity.kind == .reaction {
      return scaledReactionQuantity(
        rawRequired: saturatedMultiply(Int64(job.runs), material.quantity),
        runs: job.runs,
        multiplier: context.reactionProfile?.effectiveMaterialMultiplier ?? 1
      )
    }
    return manufacturingMaterialQuantity(
      baseQuantity: material.quantity,
      runs: job.runs,
      materialEfficiency: job.me,
      facilityMultiplier:
        job.facilitySelection?.materialMultiplier
        ?? context.manufacturingProfile.effectiveMaterialMultiplier
    )
  }

  /// Effective job duration: SDE base time × runs × facility time multiplier
  /// × manufacturing TE (reactions have no TE).
  /// The end product each built item belongs to; the topmost input line wins for
  /// items several products share.
  private static func ownerProductTypeIDs(of nodes: [PlanNode]) -> [Int64: Int64] {
    var requestIDs: [UUID] = []
    var nodesByRequest: [UUID: [PlanNode]] = [:]
    for node in nodes {
      guard let requestID = node.topLevelRequestID else { continue }
      if nodesByRequest[requestID] == nil { requestIDs.append(requestID) }
      nodesByRequest[requestID, default: []].append(node)
    }
    var owners: [Int64: Int64] = [:]
    for requestID in requestIDs {
      let requestNodes = nodesByRequest[requestID] ?? []
      let children = Set(requestNodes.flatMap(\.children))
      guard
        let root = requestNodes.last(where: {
          $0.action == .produce && !children.contains($0.id)
        })
      else { continue }
      for node in requestNodes where node.action == .produce && owners[node.typeID] == nil {
        owners[node.typeID] = root.typeID
      }
    }
    return owners
  }

  private static func jobStructureID(
    _ job: JobDefinition,
    context: IndustryPlanningContext
  ) -> UUID? {
    job.definition.activity.kind == .reaction
      ? context.productionBasis?.reactionSelection?.structureID
      : job.facilitySelection?.structureID
  }

  private static func slotCharacterIDs(
    _ job: JobDefinition,
    context: IndustryPlanningContext
  ) -> Set<Int64>? {
    context.productionBasis?.slotCharacterIDs(
      for: job.slotActivity.pool,
      structureID: jobStructureID(job, context: context)
    )
  }

  private static func jobCharacter(
    _ job: JobDefinition,
    context: IndustryPlanningContext,
    owners: [Int64: Int64]
  ) -> IndustryJobTimeProfile? {
    context.jobCharacters?.profile(
      ownerProductTypeID: owners[job.definition.productTypeID],
      pool: job.slotActivity.pool,
      structureID: jobStructureID(job, context: context)
    )
  }

  private static func jobDurationSeconds(
    _ job: JobDefinition,
    context: IndustryPlanningContext,
    owners: [Int64: Int64]
  ) -> Int64 {
    let timeMultiplier =
      job.definition.activity.kind == .reaction
      ? (context.reactionProfile?.effectiveTimeMultiplier ?? 1)
      : job.facilitySelection?.timeMultiplier
        ?? context.manufacturingProfile.effectiveTimeMultiplier
    let runDuration =
      Double(job.definition.activity.durationSeconds) * Double(job.runs)
    let teMultiplier =
      job.definition.activity.kind == .reaction
      ? 1.0 : (1.0 - Double(job.te) / 100.0)
    let characterMultiplier =
      jobCharacter(job, context: context, owners: owners)?.multiplier(
        for: job.definition.activity.kind,
        requiredSkillTypeIDs: job.definition.activity.requiredSkillTypeIDs ?? []
      ) ?? 1
    let effectiveDuration = runDuration * timeMultiplier * teMultiplier * characterMultiplier
    if effectiveDuration <= 0 { return 0 }
    if !effectiveDuration.isFinite || effectiveDuration >= Double(Int64.max) {
      return Int64.max
    }
    return max(0, Int64(ceil(effectiveDuration)))
  }

  private func preloadPlanningMetadata(
    typeIDs: Set<Int64>,
    catalog: any IndustryCatalogQuerying
  ) async throws {
    async let resolvedNames = catalog.typeNames(ids: typeIDs)
    async let resolvedClassifications = catalog.industryClassifications(
      typeIDs: typeIDs
    )
    _ = try await (resolvedNames, resolvedClassifications)
  }

  private func expand(
    definition: BlueprintDefinition,
    requestedQuantity: Int64,
    requestedRuns: Int,
    requestedME: Int,
    requestedTE: Int,
    topLevelID: UUID,
    path: [Int64],
    context: IndustryPlanningContext,
    state: inout BuildState
  ) async throws {
    guard path.count < 128,
      state.nodes.count < 100_000,
      definition.activity.materials.count <= 10_000
    else {
      throw IndustryPlannerError.complexityLimit
    }
    let outputQuantity = max(1, definition.activity.products.first?.quantity ?? 1)
    let producedQuantity = Self.saturatedMultiply(
      Int64(requestedRuns),
      outputQuantity
    )
    if path.contains(definition.productTypeID) {
      throw IndustryPlannerError.cycle(path + [definition.productTypeID])
    }

    let nodeID = UUID()
    var childIDs: [UUID] = []
    let isReaction = definition.activity.kind == .reaction
    let efficiency = context.productionEfficiencies[definition.productTypeID]
    let fallbackME = isReaction ? 0 : efficiency?.materialEfficiency ?? requestedME
    let fallbackTE = isReaction ? 0 : efficiency?.timeEfficiency ?? requestedTE
    let blueprintName =
      isReaction
      ? nil
      : try await context.catalog.typeName(id: definition.blueprintTypeID)
    let blueprintJobSlices =
      isReaction
      ? [BlueprintJobSlice.fallback(runs: requestedRuns, me: 0, te: 0)]
      : state.consumeBlueprintJobs(
        blueprintTypeID: definition.blueprintTypeID,
        blueprintName: blueprintName,
        requiredRuns: requestedRuns,
        fallbackME: fallbackME,
        fallbackTE: fallbackTE
      )
    let jobMEs = Set(blueprintJobSlices.map(\.me))
    let jobTEs = Set(blueprintJobSlices.map(\.te))
    let nodeME = jobMEs.count == 1 ? jobMEs.first : nil
    let nodeTE = jobTEs.count == 1 ? jobTEs.first : nil
    let classification = try await context.catalog.industryClassification(
      productTypeID: definition.productTypeID
    )
    let manufacturingCategory =
      isReaction ? nil : classification?.manufacturingCategory ?? .module
    let facilitySelection = manufacturingCategory.flatMap {
      context.productionBasis?.selection(for: $0)
    }
    let selectedStructure = facilitySelection.flatMap {
      context.productionBasis?.structure(id: $0.structureID)
    }
    if facilitySelection?.needsReview == true {
      state.warnings.append(
        DomainWarning(
          code: "industry.facility-needs-review",
          format: "The selected facility for %@ contains unresolved modifiers.",
          arguments: [manufacturingCategory?.displayName ?? "manufacturing"],
          severity: .blocking
        )
      )
    }

    for material in definition.activity.materials {
      let rawRequired = Self.saturatedMultiply(
        Int64(requestedRuns),
        material.quantity
      )
      let required: Int64
      if isReaction {
        required = Self.scaledReactionQuantity(
          rawRequired: rawRequired,
          runs: requestedRuns,
          multiplier:
            context.reactionProfile?.effectiveMaterialMultiplier ?? 1
        )
      } else {
        required = blueprintJobSlices.reduce(0) { partial, slice in
          Self.saturatedAdd(
            partial,
            Self.manufacturingMaterialQuantity(
              baseQuantity: material.quantity,
              runs: slice.runs,
              materialEfficiency: slice.me,
              facilityMultiplier:
                facilitySelection?.materialMultiplier
                ?? context.manufacturingProfile.effectiveMaterialMultiplier
            )
          )
        }
      }
      state.required[material.typeID] = Self.saturatedAdd(
        state.required[material.typeID, default: 0],
        required
      )
      let childName =
        try await context.catalog.typeName(id: material.typeID)
        ?? "Type \(material.typeID)"
      let childClassification =
        try await context.catalog.industryClassification(
          productTypeID: material.typeID
        )
      let isBlacklisted =
        context.productionBasis?.blacklist.blocks(
          typeName: childName,
          classification: childClassification
        ) ?? false
      let childDefinition = try await context.catalog
        .productionDefinition(productTypeID: material.typeID)
      let hasSupportedDefinition =
        childDefinition.map { $0.activity.kind != .invention } ?? false
      let canProduce = hasSupportedDefinition && !isBlacklisted
      let defaultMode: MaterialSupplyMode = canProduce ? .produce : .buy
      var preference =
        context.procurementPreferences[material.typeID]
        ?? MaterialProcurementPreference(
          supplyMode: defaultMode,
          purchaseLocation: context.defaultPurchaseLocation,
          usesAvailableStockFirst: context.automaticSupply
        )
      if preference.supplyMode == .produce, !canProduce {
        preference.supplyMode = .buy
        if state.invalidProductionPreferenceTypeIDs.insert(material.typeID)
          .inserted
        {
          state.warnings.append(
            DomainWarning(
              code: "industry.production-unavailable",
              format: "%@ cannot be produced in this plan and remains a purchase.",
              arguments: ["\(childName)"],
              severity: .information
            )
          )
        }
      }
      state.procurement[material.typeID] = preference
      let available = state.stock[material.typeID, default: 0]
      let shouldUseStock =
        preference.supplyMode == .warehouse
        || preference.usesAvailableStockFirst
      let fromStock = shouldUseStock ? min(available, required) : 0
      if fromStock > 0 {
        state.stock[material.typeID] = available - fromStock
        state.stockUsed[material.typeID] = Self.saturatedAdd(
          state.stockUsed[material.typeID, default: 0],
          fromStock
        )
        let stockID = UUID()
        childIDs.append(stockID)
        state.nodes.append(
          PlanNode(
            id: stockID,
            typeID: material.typeID,
            name: childName,
            requestedQuantity: fromStock,
            requiredQuantity: fromStock,
            action: .useStock,
            activity: nil,
            runs: nil,
            materialEfficiency: nil,
            timeEfficiency: nil,
            children: [],
            topLevelRequestID: topLevelID
          )
        )
      }
      let remaining = required - fromStock
      if preference.supplyMode == .warehouse, remaining > 0,
        state.stockShortfallWarningTypeIDs.insert(material.typeID).inserted
      {
        state.warnings.append(
          DomainWarning(
            code: "industry.warehouse-shortfall",
            format:
              "Only %@ of %@ %@ can be supplied by the warehouse; the remainder stays on the shopping list.",
            arguments: ["\(fromStock)", "\(required)", "\(childName)"],
            severity: .information
          )
        )
      }
      guard remaining > 0 else { continue }

      if preference.supplyMode == .produce,
        let childDefinition
      {
        let childOutput = max(
          1,
          childDefinition.activity.products.first?.quantity ?? 1
        )
        let childRuns = Self.runsRequired(
          wantedQuantity: remaining,
          outputPerRun: childOutput
        )
        let before = state.nodes.count
        try await expand(
          definition: childDefinition,
          requestedQuantity: remaining,
          requestedRuns: childRuns,
          requestedME: childDefinition.activity.kind == .reaction
            ? 0
            : context.productionBasis?.defaultIntermediateME
              ?? context.manufacturingProfile.defaultIntermediateME,
          requestedTE: childDefinition.activity.kind == .reaction
            ? 0
            : context.productionBasis?.defaultIntermediateTE
              ?? context.manufacturingProfile.defaultIntermediateTE,
          topLevelID: topLevelID,
          path: path + [definition.productTypeID],
          context: context,
          state: &state
        )
        if state.nodes.count > before, let childRoot = state.nodes.last {
          childIDs.append(childRoot.id)
        }
        state.toProduce[material.typeID] = Self.saturatedAdd(
          state.toProduce[material.typeID, default: 0],
          Self.saturatedMultiply(Int64(childRuns), childOutput)
        )
      } else {
        if isBlacklisted,
          state.blacklistWarningTypeIDs.insert(material.typeID).inserted
        {
          state.warnings.append(
            DomainWarning(
              code: "industry.production-blacklist",
              format:
                "%@ cannot be produced and uses the selected purchase or warehouse source.",
              arguments: ["\(childName)"],
              severity: .information
            )
          )
        }
        state.toBuy[material.typeID] = Self.saturatedAdd(
          state.toBuy[material.typeID, default: 0], remaining
        )
        let buyID = UUID()
        childIDs.append(buyID)
        state.nodes.append(
          PlanNode(
            id: buyID,
            typeID: material.typeID,
            name: childName,
            requestedQuantity: remaining,
            requiredQuantity: remaining,
            action: .buy,
            activity: nil,
            runs: nil,
            materialEfficiency: nil,
            timeEfficiency: nil,
            children: [],
            topLevelRequestID: topLevelID
          )
        )
      }
    }

    state.nodes.append(
      PlanNode(
        id: nodeID,
        typeID: definition.productTypeID,
        name: try await context.catalog.typeName(
          id: definition.productTypeID
        ) ?? "Type \(definition.productTypeID)",
        requestedQuantity: requestedQuantity,
        requiredQuantity: producedQuantity,
        action: .produce,
        activity: definition.activity.kind,
        runs: requestedRuns,
        materialEfficiency: isReaction ? nil : nodeME,
        timeEfficiency: isReaction ? nil : nodeTE,
        blueprintTypeID: definition.blueprintTypeID,
        facilityName:
          isReaction
          ? context.reactionProfile?.structureName
          : facilitySelection?.structureName
            ?? context.manufacturingProfile.structureName,
        manufacturingCategory: manufacturingCategory,
        sourceCategory: classification?.categoryName,
        sourceGroup: classification?.groupName,
        sourceTechLevel: classification?.techLevel,
        children: childIDs,
        topLevelRequestID: topLevelID
      )
    )
    state.jobDefinitions.append(
      contentsOf: blueprintJobSlices.map {
        JobDefinition(
          definition: definition,
          runs: $0.runs,
          me: $0.me,
          te: $0.te,
          isTopLevel: path.isEmpty,
          facilitySelection: facilitySelection,
          selectedStructure: selectedStructure,
          blueprintSupplyJobID: $0.supplyJobID,
          blueprintSource: $0.source
        )
      }
    )
    for childID in childIDs {
      state.explanations.append(
        ExplanationEdge(
          id: UUID(),
          fromNodeID: nodeID,
          toNodeID: childID,
          rule: "industry.material-requirement",
          explanation:
            "This child supplies material required by \(definition.productTypeID).",
          source: definition.source
        )
      )
    }
  }

  private func finish(
    requests: [ProductionRequestLine],
    context: IndustryPlanningContext,
    state: BuildState,
    reusableMakeOrBuyAnalyses: [Int64: MaterialMakeOrBuyAnalysis]
  ) async throws -> IndustryPlanSnapshot {
    let mainMarketBook = PreparedMarketOrderBook(snapshot: context.market)
    let purchaseBook = try await PlannerPurchaseBook.make(context: context)
    var chainMemo: [MakeOrBuyChainKey: MakeOrBuyChainSupply?] = [:]
    let systemIndexLookup = IndustrySystemIndexLookup(
      indices: context.systemIndices
    )
    var purchaseQuotes: [Int64: PriceQuote] = [:]
    var stockQuotes: [Int64: PriceQuote] = [:]
    var replacementQuotes: [Int64: PriceQuote] = [:]
    var warnings = state.warnings
    var purchasedMaterialCost = 0.0
    var purchasedMaterialCostComplete = true
    for (typeID, quantity) in state.toBuy.sorted(by: { $0.key < $1.key }) {
      if purchaseBook.sources.count > 1 {
        for source in purchaseBook.sources {
          guard
            let reason = purchaseBook.exclusionReason(
              source: source,
              typeID: typeID
            )
          else { continue }
          let name = try await context.catalog.typeName(id: typeID)
          warnings.append(
            DomainWarning(
              code: "planner.purchase-location-excluded",
              format: "%@ was not used for %@: %@",
              arguments: [source.location.name, name ?? "an unresolved item", reason],
              severity: .warning
            )
          )
        }
      }
      let quote = purchaseBook.quote(
        typeID: typeID,
        quantity: quantity,
        scenario: .materialBuy
      )
      purchaseQuotes[typeID] = quote
      warnings.append(contentsOf: quote.warnings)
      if let total = quote.total {
        let updatedCost = purchasedMaterialCost + total
        if updatedCost.isFinite, updatedCost >= 0 {
          purchasedMaterialCost = updatedCost
        } else {
          purchasedMaterialCostComplete = false
        }
      } else {
        purchasedMaterialCostComplete = false
      }
    }
    for (typeID, quantity) in state.stockUsed.sorted(by: { $0.key < $1.key }) {
      let quote = purchaseBook.quote(
        typeID: typeID,
        quantity: quantity,
        scenario: .materialBuy
      )
      stockQuotes[typeID] = quote
    }
    var replacementMaterialCost = 0.0
    var materialCostComplete = true
    var replacementValuationSources: [Int64: MaterialReplacementValuationSource] = [:]
    var stockValuationBook: PlannerPurchaseBook?
    var stockUnitValues: [Int64: Double] = [:]
    var stockValuationChainMemo: [MakeOrBuyChainKey: MakeOrBuyChainSupply?] = [:]
    let replacementLeafTypeIDs = Set(state.toBuy.keys).union(
      state.stockUsed.keys
    )
    for typeID in replacementLeafTypeIDs.sorted() {
      let quantity = state.required[typeID, default: 0]
      var quote = purchaseBook.quote(
        typeID: typeID,
        quantity: quantity,
        scenario: .materialBuy
      )
      // Owner decision 2026-10-31: market depth does not limit units that come
      // from the warehouse. Their value falls back to both hubs and then to the
      // cheapest production chain. A purchase the market cannot fill stays
      // unavailable.
      if !quote.isComplete, state.stockUsed[typeID, default: 0] > 0,
        state.toBuy[typeID] == nil || purchaseQuotes[typeID]?.isComplete == true
      {
        let book =
          stockValuationBook ?? PlannerPurchaseBook.stockValuation(context: context)
        stockValuationBook = book
        if let fallback = try await stockReplacementQuote(
          typeID: typeID,
          quantity: quantity,
          book: book,
          context: context,
          systemIndexLookup: systemIndexLookup,
          memo: &stockValuationChainMemo
        ) {
          quote = fallback.quote
          replacementValuationSources[typeID] = fallback.source
        }
      }
      // Owner decision 2026-10-31: warehouse units count at the cheaper of
      // their market value and the cheapest supply chain.
      if state.stockUsed[typeID, default: 0] > 0, quote.isComplete,
        let unitPrice = quote.weightedUnitPrice
      {
        let book =
          stockValuationBook ?? PlannerPurchaseBook.stockValuation(context: context)
        stockValuationBook = book
        if let cheapest = try await cheapestStockSupply(
          typeID: typeID,
          quantity: quantity,
          book: book,
          context: context,
          systemIndexLookup: systemIndexLookup,
          memo: &stockValuationChainMemo
        ), cheapest.unitValue < unitPrice {
          stockUnitValues[typeID] = cheapest.unitValue
          replacementValuationSources[typeID] = cheapest.source
        }
      }
      replacementQuotes[typeID] = quote
      // Depth warnings of the stock quote no longer apply to a valued material.
      if !quote.isComplete {
        warnings.append(contentsOf: stockQuotes[typeID]?.warnings ?? [])
      }
      warnings.append(contentsOf: quote.warnings)
      // The full-demand quote supplies one replacement unit value for bought
      // and stocked inputs. Produced units are charged through their inputs.
      guard quote.isComplete,
        let total = quote.total, total.isFinite, total >= 0,
        let unitPrice = quote.weightedUnitPrice,
        unitPrice.isFinite, unitPrice >= 0
      else {
        materialCostComplete = false
        continue
      }
      let contribution =
        Double(state.toBuy[typeID, default: 0]) * unitPrice
        + Double(state.stockUsed[typeID, default: 0])
        * (stockUnitValues[typeID] ?? unitPrice)
      let updatedCost = replacementMaterialCost + contribution
      if contribution.isFinite, contribution >= 0,
        updatedCost.isFinite, updatedCost >= 0
      {
        replacementMaterialCost = updatedCost
      } else {
        materialCostComplete = false
      }
    }
    let directMaterialCost = replacementMaterialCost
    var stockMaterialCost = 0.0
    var stockMaterialCostComplete = true
    for (typeID, quantity) in state.stockUsed.sorted(by: { $0.key < $1.key }) {
      guard
        let unitPrice = stockUnitValues[typeID]
          ?? replacementQuotes[typeID]?.weightedUnitPrice,
        unitPrice.isFinite,
        unitPrice >= 0
      else {
        stockMaterialCostComplete = false
        continue
      }
      let updatedCost = stockMaterialCost + Double(quantity) * unitPrice
      if updatedCost.isFinite, updatedCost >= 0 {
        stockMaterialCost = updatedCost
      } else {
        stockMaterialCostComplete = false
      }
    }

    var jobs: [IndustryJobCost] = []
    var totalSeconds: Int64 = 0
    var productionScheduleEntries: [ProductionScheduleEntry] = []
    var installationCostComplete = true
    // `reconcileJobPieces` already aggregated every product into its pieces.
    let consolidatedJobs = state.jobDefinitions
    if consolidatedJobs.contains(where: {
      $0.definition.activity.kind == .reaction
    }) && context.reactionProfile == nil {
      warnings.append(
        DomainWarning(
          code: "reaction.profile-required",
          message:
            "Reaction jobs require a confirmed reaction profile; their modifiers need review.",
          severity: .blocking
        )
      )
      installationCostComplete = false
    }
    let jobOwners = Self.ownerProductTypeIDs(of: state.nodes)
    var charactersWithoutSkills: Set<String> = []
    for job in consolidatedJobs {
      let durationSeconds = Self.jobDurationSeconds(job, context: context, owners: jobOwners)
      let jobCharacter = Self.jobCharacter(job, context: context, owners: jobOwners)
      if let jobCharacter, !jobCharacter.hasSkills {
        charactersWithoutSkills.insert(jobCharacter.characterName)
      }
      totalSeconds = Self.saturatedAdd(totalSeconds, durationSeconds)
      productionScheduleEntries.append(
        ProductionScheduleEntry(
          productTypeID: job.definition.productTypeID,
          name: try await context.catalog.typeName(
            id: job.definition.productTypeID
          ),
          runs: job.runs,
          piece: job.piece,
          pieceCount: job.pieceCount,
          materialTypeIDs: Set(job.definition.activity.materials.map(\.typeID)),
          blueprintSupplyJobID: job.blueprintSupplyJobID,
          activity: job.definition.activity.kind == .reaction
            ? .reaction : .manufacturing,
          durationSeconds: durationSeconds,
          allowedCharacterIDs: Self.slotCharacterIDs(job, context: context)
        )
      )
      var missingAdjustedPrice = false
      let eiv = job.definition.activity.materials.reduce(0.0) {
        partial, material in
        guard
          let adjusted = context.adjustedPrices[material.typeID]?
            .adjustedPrice,
          adjusted.isFinite,
          adjusted >= 0,
          material.quantity >= 0,
          job.runs >= 0
        else {
          missingAdjustedPrice = true
          return partial
        }
        let updated =
          partial
          + adjusted * Double(material.quantity) * Double(job.runs)
        guard updated.isFinite, updated >= 0 else {
          missingAdjustedPrice = true
          return partial
        }
        return updated
      }
      if missingAdjustedPrice {
        installationCostComplete = false
        warnings.append(
          DomainWarning(
            code: "industry.missing-adjusted-price",
            message: "An adjusted price required for EIV is missing.",
            severity: .blocking
          )
        )
      }
      let activity = job.definition.activity.kind
      let basisSystem =
        activity == .reaction
        ? job.selectedStructure.flatMap {
          context.productionBasis?.systemConfiguration(
            for: .reaction,
            structure: $0
          )
        }
        : context.productionBasis?.manufacturingSystem(
          for: job.selectedStructure
        )
      let systemID =
        activity == .reaction
        ? context.reactionProfile?.solarSystemID
          ?? basisSystem?.solarSystemID
          ?? context.manufacturingProfile.solarSystemID
        : basisSystem?.solarSystemID
          ?? job.selectedStructure?.solarSystemID
          ?? context.manufacturingProfile.solarSystemID
      let availableSystemIndex = systemIndexLookup.costIndex(
        solarSystemID: systemID,
        activity: activity
      )
      let index =
        basisSystem?.costIndexOverride
        ?? availableSystemIndex ?? 0
      if basisSystem?.costIndexOverride == nil
        && availableSystemIndex == nil
      {
        installationCostComplete = false
        warnings.append(
          DomainWarning(
            code: "industry.missing-system-index",
            format: "The system cost index for %@ is unavailable.",
            arguments: [activity.rawValue],
            severity: .blocking
          )
        )
      }
      let facilityTax =
        activity == .reaction
        ? context.productionBasis?.structure(
          id: context.productionBasis?.reactionStructureID
        )?.facilityTaxRate
          ?? context.reactionProfile?.facilityTaxRate ?? 0
        : job.selectedStructure?.facilityTaxRate
          ?? context.manufacturingProfile.facilityTaxRate
      let bonusMultiplier =
        activity == .reaction
        ? context.reactionProfile?.effectiveJobCostMultiplier ?? 1
        : job.selectedStructure?.jobCostMultiplier
          ?? context.manufacturingProfile.effectiveJobCostMultiplier
      let scc =
        activity == .reaction
        ? IndustryRuleSet.current.reactionSCCRate
        : IndustryRuleSet.current.manufacturingSCCRate
      let alpha =
        (context.productionBasis?.cloneState
          ?? (activity == .reaction
            ? context.reactionProfile?.cloneState
            : context.manufacturingProfile.cloneState))
          == .alpha
        ? IndustryRuleSet.current.alphaSurchargeRate : 0
      let calculatedTotal =
        eiv * ((index * bonusMultiplier) + facilityTax + scc + alpha)
      let total: Double
      if calculatedTotal.isFinite, calculatedTotal >= 0 {
        total = calculatedTotal
      } else {
        total = 0
        installationCostComplete = false
        warnings.append(
          DomainWarning(
            code: "industry.invalid-installation-cost",
            message:
              "An installation cost exceeded safe numeric limits and was not accepted.",
            severity: .blocking
          )
        )
      }
      jobs.append(
        IndustryJobCost(
          id: UUID(),
          typeID: job.definition.productTypeID,
          productName:
            try await context.catalog.typeName(
              id: job.definition.productTypeID
            ),
          activity: activity,
          runs: job.runs,
          outputQuantity: Self.saturatedMultiply(
            Int64(job.runs),
            max(
              1,
              job.definition.activity.products.first(where: {
                $0.typeID == job.definition.productTypeID
              })?.quantity ?? 1
            )
          ),
          materialEfficiency: activity == .reaction ? nil : job.me,
          timeEfficiency: activity == .reaction ? nil : job.te,
          isTopLevel: job.isTopLevel,
          estimatedItemValue: eiv,
          systemCostIndex: index,
          bonusMultiplier: bonusMultiplier,
          facilityTax: facilityTax,
          sccSurcharge: scc,
          alphaSurcharge: alpha,
          total: total,
          facilityName:
            activity == .reaction
            ? context.reactionProfile?.structureName
            : job.facilitySelection?.structureName
              ?? context.manufacturingProfile.structureName,
          manufacturingCategory: job.facilitySelection?.category,
          blueprintSupplyJobID: job.blueprintSupplyJobID,
          blueprintSource: job.blueprintSource,
          durationSeconds: durationSeconds,
          piece: job.piece,
          pieceCount: job.pieceCount
        )
      )
      jobs[jobs.count - 1].characterName = jobCharacter?.characterName
    }
    var scienceSeconds: Int64 = 0
    let concreteScienceJobs = Set(context.blueprintSupplyPlans.values.flatMap(\.scienceJobs))
    var scienceStructureIDs: [IndustryActivitySystem: UUID] = [:]
    for activity in IndustryActivitySystem.allCases where activity.isScienceActivity {
      scienceStructureIDs[activity] =
        context.productionBasis?.scienceSelection(for: activity)?.structureID
    }
    var scienceProfiles: [BlueprintScienceJob: IndustryJobTimeProfile] = [:]
    for plan in context.blueprintSupplyPlans.values {
      for job in plan.scienceJobs where scienceProfiles[job] == nil {
        scienceProfiles[job] = context.jobCharacters?.profile(
          ownerProductTypeID: jobOwners[plan.productTypeID],
          pool: .science,
          structureID: scienceStructureIDs[job.facilityActivity]
        )
      }
    }
    func scienceProfile(_ job: BlueprintScienceJob) -> IndustryJobTimeProfile? {
      scienceProfiles[job]
    }
    for job in concreteScienceJobs {
      if let duration = job.durationSeconds(profile: scienceProfile(job)) { scienceSeconds = Self.saturatedAdd(scienceSeconds, duration) }
      else { warnings.append(DomainWarning(code: "science.duration-unavailable", message: "The duration of a preceding science job is unavailable.", severity: .blocking)) }
    }
    if !concreteScienceJobs.isEmpty {
      totalSeconds = Self.saturatedAdd(totalSeconds, scienceSeconds)
    }
    let schedulingConfiguration =
      context.productionBasis?.scheduling ?? .init()
    let slotResolution = schedulingConfiguration.resolvedSlotGroups(
      capabilities: context.characterCapabilities
    )
    warnings.append(contentsOf: slotResolution.warnings)
    for name in charactersWithoutSkills.sorted() {
      warnings.append(
        DomainWarning(
          code: "industry.job-time.skills-unavailable",
          format:
            "Skills of %@ are unavailable; job durations are calculated without skill bonuses.",
          arguments: [name],
          severity: .warning
        )
      )
    }
    var supplyBlueprintNames: [Int64: String?] = [:]
    for plan in context.blueprintSupplyPlans.values
    where supplyBlueprintNames[plan.blueprintTypeID] == nil {
      supplyBlueprintNames[plan.blueprintTypeID] =
        try await context.catalog.typeName(id: plan.blueprintTypeID)
    }
    let scheduleGraph = Self.scheduleGraph(
      production: productionScheduleEntries,
      supplyPlans: Array(context.blueprintSupplyPlans.values),
      blueprintNames: supplyBlueprintNames,
      scienceProfile: scienceProfile,
      scienceCharacterIDs: { job in
        context.productionBasis?.slotCharacterIDs(
          for: .science,
          structureID: scienceStructureIDs[job.facilityActivity]
        )
      }
    )
    let scheduledJobs = scheduleGraph.jobs
    let slotSchedule = IndustrySlotScheduler.schedule(
      jobs: scheduledJobs,
      groups: slotResolution.groups
    )
    let makespan = slotSchedule.makespanSeconds ?? 0
    var locationsWithoutSlots: Set<String> = []
    func noteMissingSlots(
      _ activity: IndustrySlotActivity,
      structureID: UUID?
    ) {
      guard let basis = context.productionBasis,
        let allowed = basis.slotCharacterIDs(for: activity.pool, structureID: structureID),
        !slotResolution.groups.contains(where: {
          $0.serves(activity, allowedCharacterIDs: allowed)
        }),
        let name = basis.structure(id: structureID)?.displayName
      else { return }
      locationsWithoutSlots.insert(name)
    }
    for job in consolidatedJobs {
      noteMissingSlots(job.slotActivity, structureID: Self.jobStructureID(job, context: context))
    }
    for job in concreteScienceJobs {
      noteMissingSlots(job.slotActivity, structureID: scienceStructureIDs[job.facilityActivity])
    }
    for name in locationsWithoutSlots.sorted() {
      warnings.append(
        DomainWarning(
          code: "industry.slots.location-without-slot",
          format:
            "None of the characters set for %@ has a usable slot for these jobs; enable one for industry under the slot assignment.",
          arguments: [name],
          severity: .warning
        )
      )
    }
    var slotScheduleSummary = IndustrySlotScheduleSummary(
      source: slotResolution.source,
      enabledCharacterCount: slotResolution.enabledCharacterCount,
      manufacturingSlots: slotResolution.slotCount(for: .manufacturing),
      reactionSlots: slotResolution.slotCount(for: .reaction),
      scienceSlots: slotResolution.slotCount(for: .science),
      jobCount: scheduledJobs.count,
      unschedulableActivities: slotSchedule.unschedulableActivities
    )
    slotScheduleSummary.doNotSplitShorterThanDays =
      schedulingConfiguration.doNotSplitShorterThanDays
    slotScheduleSummary.maximumJobDays = schedulingConfiguration.maximumJobDays
    slotScheduleSummary.reactionRunsPerJob =
      schedulingConfiguration.reactionRunsPerJob
    if slotSchedule.makespanSeconds != nil {
      slotScheduleSummary.entries = scheduleGraph.pieces.indices.map { index in
        let piece = scheduleGraph.pieces[index]
        return IndustryScheduleEntry(
          id: index,
          typeID: piece.typeID,
          name: piece.name,
          activity: scheduledJobs[index].activity,
          runs: piece.runs,
          piece: piece.piece,
          pieceCount: piece.pieceCount,
          startSeconds: slotSchedule.startSeconds[index],
          finishSeconds: slotSchedule.finishSeconds[index]
        )
      }
    }
    if !slotSchedule.unschedulableActivities.isEmpty {
      warnings.append(
        DomainWarning(
          code: "industry.slots.activity-without-slot",
          format:
            "No enabled character may run %@ jobs; the estimated job time is unavailable.",
          arguments: [slotSchedule.unschedulableActivities.map(\.rawValue).joined(separator: ", ")],
          severity: .warning
        )
      )
    } else if slotSchedule.hasDependencyCycle {
      warnings.append(
        DomainWarning(
          code: "industry.slots.dependency-cycle",
          message:
            "The job dependencies form a cycle; the estimated job time is unavailable.",
          severity: .warning
        )
      )
    }
    if scheduledJobs.count > 1 {
      warnings.append(
        DomainWarning(
          code: "industry.slot-estimated-makespan",
          message:
            "Estimated job time places every split job on the available manufacturing, reaction and science slots and starts a job once its share of produced inputs and its blueprint jobs are finished; actual availability can change it.",
          severity: .information
        )
      )
    }

    var materialTypeIDs = Set(state.required.keys)
    materialTypeIDs.formUnion(state.toBuy.keys)
    materialTypeIDs.formUnion(state.stockUsed.keys)
    materialTypeIDs.formUnion(state.toProduce.keys)
    var materials: [MaterialRequirement] = []
    for typeID in materialTypeIDs {
      let resolvedName = try await context.catalog.typeName(id: typeID)
      let classification =
        try await context.catalog.industryClassification(
          productTypeID: typeID
        )
      let productionActivity =
        try await context.catalog.productionDefinition(
          productTypeID: typeID
        )?.activity.kind
      let productionAllowed =
        productionActivity != nil
        && productionActivity != .invention
        && !(context.productionBasis?.blacklist.blocks(
          typeName: resolvedName ?? "Type \(typeID)",
          classification: classification
        ) ?? false)
      let analysis: MaterialMakeOrBuyAnalysis?
      if productionAllowed,
        let definition = try await context.catalog.productionDefinition(
          productTypeID: typeID
        )
      {
        let requiredQuantity = state.required[typeID, default: 0]
        if let reusable = reusableMakeOrBuyAnalyses[typeID],
          reusable.requiredQuantity == requiredQuantity
        {
          analysis = reusable
        } else {
          analysis = try await makeOrBuyAnalysis(
            definition: definition,
            requiredQuantity: requiredQuantity,
            context: context,
            marketBook: purchaseBook,
            systemIndexLookup: systemIndexLookup,
            chainMemo: &chainMemo
          )
        }
      } else {
        analysis = nil
      }
      var material =
        MaterialRequirement(
          typeID: typeID,
          name: resolvedName ?? "Type \(typeID)",
          required: state.required[typeID, default: 0],
          fromStock: state.stockUsed[typeID, default: 0],
          toBuy: state.toBuy[typeID, default: 0],
          toProduce: state.toProduce[typeID, default: 0],
          quote: purchaseQuotes[typeID],
          stockQuote: stockQuotes[typeID],
          replacementQuote: replacementQuotes[typeID],
          procurement: state.procurement[typeID],
          sourceCategory: classification?.categoryName,
          sourceGroup: classification?.groupName,
          productionActivity: productionActivity,
          productionAllowed: productionAllowed,
          makeOrBuyAnalysis: analysis,
          purchaseAllocations:
            context.purchaseMarkets == nil
            ? nil
            : purchaseBook.allocations(
              typeID: typeID,
              quantity: state.toBuy[typeID, default: 0]
            )
        )
      material.stockUnitValue = stockUnitValues[typeID]
      if context.purchaseMarkets != nil, material.fromStock > 0 {
        material.restockAllocations = purchaseBook.allocations(
          typeID: typeID,
          quantity: material.fromStock + material.toBuy
        )
      }
      materials.append(material)
    }
    materials.sort {
      $0.name.localizedCaseInsensitiveCompare($1.name)
        == .orderedAscending
    }

    let directMineralRequirements = Dictionary(
      uniqueKeysWithValues: state.toBuy.compactMap { typeID, quantity in
        replacementQuotes[typeID] == nil ? nil : (typeID, quantity)
      }
    )
    // Compressed ore is bought at the Main Hub, so it needs that location.
    var refiningOptimization: OreRefiningOptimizationResult?
    if purchaseBook.contains(context.defaultPurchaseLocation) {
      refiningOptimization = try await optimizeCompressedOreRefining(
        requirements: directMineralRequirements,
        directQuotes: replacementQuotes,
        context: context,
        marketBook: mainMarketBook,
        homeHub:
          context.productionBasis?.homeTradingLocation?.location
          ?? .legacy(
            name:
              context.productionBasis?.logistics.productionLocationName
              ?? "Home Hub"
          )
      )
    }
    if let optimization = refiningOptimization {
      warnings.append(contentsOf: optimization.warnings)
    }
    var effectivePurchasedMaterialCost = purchasedMaterialCost
    var effectiveMaterialCost = directMaterialCost
    var refiningFee = 0.0
    var remainingDirectQuotes: [Int64: PriceQuote] = purchaseQuotes
    if let optimization = refiningOptimization,
      !optimization.purchases.isEmpty,
      stockMaterialCostComplete
    {
      var selectedPurchaseCost = 0.0
      var complete = true
      var selectedDirectQuotes: [Int64: PriceQuote] = [:]
      for (typeID, originalQuantity) in state.toBuy {
        let quantity =
          optimization.coveredMinerals[typeID] == nil
          ? originalQuantity
          : optimization.remainingDirectMinerals[typeID, default: 0]
        guard quantity > 0 else { continue }
        let quote = purchaseBook.quote(
          typeID: typeID,
          quantity: quantity,
          scenario: .materialBuy
        )
        warnings.append(contentsOf: quote.warnings)
        guard let total = quote.total else {
          complete = false
          break
        }
        selectedPurchaseCost += total
        selectedDirectQuotes[typeID] = quote
      }
      if complete {
        for purchase in optimization.purchases {
          guard let total = purchase.purchaseQuote.total else {
            complete = false
            break
          }
          selectedPurchaseCost += total
          refiningFee += purchase.refiningFee
        }
      }
      let selectedMaterialCost =
        stockMaterialCost + selectedPurchaseCost
        + refiningFee
      if complete, selectedPurchaseCost.isFinite,
        selectedMaterialCost.isFinite,
        selectedPurchaseCost >= 0, selectedMaterialCost >= 0
      {
        effectivePurchasedMaterialCost = selectedPurchaseCost
        effectiveMaterialCost = selectedMaterialCost
        remainingDirectQuotes = selectedDirectQuotes
      } else {
        refiningOptimization = nil
        refiningFee = 0
      }
    }

    let installation = jobs.reduce(0) { $0 + $1.total }
    if !installation.isFinite || installation < 0 {
      installationCostComplete = false
    }
    let systemIndexCost = jobs.reduce(0) {
      $0
        + $1.estimatedItemValue * $1.systemCostIndex * $1.bonusMultiplier
    }
    let facilityTaxCost = jobs.reduce(0) {
      $0 + $1.estimatedItemValue * $1.facilityTax
    }
    let sccSurchargeCost = jobs.reduce(0) {
      $0 + $1.estimatedItemValue * $1.sccSurcharge
    }
    let alphaSurchargeCost = jobs.reduce(0) {
      $0 + $1.estimatedItemValue * $1.alphaSurcharge
    }
    if [systemIndexCost, facilityTaxCost, sccSurchargeCost, alphaSurchargeCost]
      .contains(where: { !$0.isFinite || $0 < 0 })
    {
      installationCostComplete = false
    }
    let acceptedInstallation =
      installationCostComplete ? installation : nil
    let manualBlueprintEntries: [BlueprintCostEntry] = requests.compactMap {
      request in
      guard let kind = request.blueprintKind,
        let amount = request.blueprintCostISK
      else { return nil }
      return BlueprintCostEntry(
        requestID: request.id,
        productName: request.productName,
        kind: kind,
        amount: amount,
        treatment: kind.costTreatment
      )
    }
    let producedBlueprintTypeIDs = Set(
      state.nodes.compactMap { node in
        node.action == .produce ? node.blueprintTypeID : nil
      }
    )
    let automaticallyCoveredRequestIDs = Set(
      state.nodes.compactMap { node -> UUID? in
        guard node.action == .produce,
          let requestID = node.topLevelRequestID,
          let blueprintTypeID = node.blueprintTypeID,
          context.blueprintCostAllocations[blueprintTypeID] != nil
        else { return nil }
        return requestID
      }
    )
    let automaticBlueprintEntries: [BlueprintCostEntry] =
      context.blueprintCostAllocations.values.filter {
        producedBlueprintTypeIDs.contains($0.blueprintTypeID)
      }.sorted {
        $0.blueprintTypeID < $1.blueprintTypeID
      }.map { allocation in
        BlueprintCostEntry(
          requestID: UUID(),
          productName: allocation.productName,
          kind: allocation.kind,
          amount: allocation.amount,
          treatment: allocation.source
        )
      }
    let blueprintEntries = manualBlueprintEntries + automaticBlueprintEntries
    let requestsWithoutBlueprintCost = requests.compactMap { request in
      request.blueprintCostISK == nil
        && !automaticallyCoveredRequestIDs.contains(request.id)
        ? request.id : nil
    }
    let manuallyCoveredRequestIDs = Set(
      requests.compactMap { request in
        request.blueprintCostISK == nil ? nil : request.id
      }
    )
    let manuallyCoveredBlueprintTypeIDs = Set(
      state.nodes.compactMap { node -> Int64? in
        guard node.action == .produce,
          let requestID = node.topLevelRequestID,
          manuallyCoveredRequestIDs.contains(requestID)
        else { return nil }
        return node.blueprintTypeID
      }
    )
    let resolvedBlueprintTypeIDs = Set(
      context.blueprintCostAllocations.keys
    ).union(manuallyCoveredBlueprintTypeIDs)
    let unresolvedBlueprintTypeIDs = producedBlueprintTypeIDs.subtracting(
      resolvedBlueprintTypeIDs
    )
    let knownBlueprintCost = blueprintEntries.reduce(0) { $0 + $1.amount }
    let blueprintCost: Double? =
      context.requiresCompleteBlueprintCosts
        && !unresolvedBlueprintTypeIDs.isEmpty
      ? nil : knownBlueprintCost
    let blueprintCosts = BlueprintCostBreakdown(
      entries: blueprintEntries,
      requestsWithoutEnteredCost: requestsWithoutBlueprintCost,
      total: knownBlueprintCost,
      unresolvedBlueprintCount:
        context.requiresCompleteBlueprintCosts
        ? unresolvedBlueprintTypeIDs.count : 0
    )
    let ownedWithoutEnteredCostCount = blueprintEntries.filter {
      $0.treatment == ProductionTreeBlueprintCostProjector.ownedWithoutEnteredCostSource
    }.count
    if ownedWithoutEnteredCostCount > 0 {
      warnings.append(
        DomainWarning(
          code: "industry.blueprint-owned-counted-zero",
          format:
            ownedWithoutEnteredCostCount == 1
              ? "%@ owned Blueprint source without an entered cost is counted as 0 ISK."
              : "%@ owned Blueprint sources without an entered cost are counted as 0 ISK.",
          arguments: ["\(ownedWithoutEnteredCostCount)"],
          severity: .information
        )
      )
    }
    if !requestsWithoutBlueprintCost.isEmpty {
      warnings.append(
        DomainWarning(
          code: "industry.blueprint-cost-not-included",
          format:
            requestsWithoutBlueprintCost.count == 1
              ? "%@ top-level production line has no entered BPC/BPO cost; the total excludes those blueprint costs."
              : "%@ top-level production lines have no entered BPC/BPO cost; the total excludes those blueprint costs.",
          arguments: ["\(requestsWithoutBlueprintCost.count)"],
          severity: .information
        )
      )
    }
    if context.requiresCompleteBlueprintCosts,
      !unresolvedBlueprintTypeIDs.isEmpty
    {
      warnings.append(
        DomainWarning(
          code: "industry.blueprint-cost-unresolved",
          format:
            unresolvedBlueprintTypeIDs.count == 1
              ? "%@ produced Blueprint source has no attributable acquisition or allocation cost. Total production cost and profit remain unavailable."
              : "%@ produced Blueprint sources have no attributable acquisition or allocation cost. Total production cost and profit remain unavailable.",
          arguments: ["\(unresolvedBlueprintTypeIDs.count)"],
          severity: .warning
        )
      )
    }
    let configuredHomeHub =
      context.productionBasis?.homeTradingLocation?.location
      ?? .legacy(
        name:
          context.productionBasis?.logistics.productionLocationName
          ?? "Home Hub"
      )
    let configuredCoalitionHub =
      context.productionBasis?.coalitionTradingLocation?.location
    let builtBlueprintTypeIDs = Set(
      state.nodes.compactMap { $0.action == .produce ? $0.blueprintTypeID : nil }
    )
    // Without a regional NPC order, the ESI average price values the formula.
    let formulaShipments = context.formulaShipments.filter {
      builtBlueprintTypeIDs.contains($0.blueprintTypeID)
    }.map { shipment in
      PlannerFormulaShipment(
        blueprintTypeID: shipment.blueprintTypeID,
        formulaName: shipment.formulaName,
        originName: shipment.originName,
        collateral: shipment.collateral
          ?? context.adjustedPrices[shipment.blueprintTypeID]?.averagePrice
            .flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
      )
    }
    let formulaCargo = formulaShipments.filter { $0.collateral != nil }
    for shipment in formulaShipments where shipment.collateral == nil {
      warnings.append(
        DomainWarning(
          code: "planner.formula-shipment-value-unavailable",
          format:
            "%@ has no known ESI price, so its transport is not included in the logistics cost.",
          arguments: [shipment.formulaName],
          severity: .warning
        )
      )
    }
    let directInboundLogistics = try await logisticsBreakdown(
      configuration: context.productionBasis?.logistics,
      materials: materials,
      requests: requests,
      nodes: state.nodes,
      mainHub: context.defaultPurchaseLocation,
      homeHub: configuredHomeHub,
      marketBook: mainMarketBook,
      purchaseBook: purchaseBook,
      includeInboundMaterials:
        context.productionBasis?.logistics.includeInboundMaterials == true,
      includeOutboundProducts: false,
      leg: .mainToHome,
      catalog: context.catalog,
      refiningOptimization: nil,
      formulaCargo: formulaCargo
    )
    var inboundLogistics = directInboundLogistics
    if let optimization = refiningOptimization,
      !optimization.purchases.isEmpty
    {
      let optimizedInbound = try await logisticsBreakdown(
        configuration: context.productionBasis?.logistics,
        materials: materials,
        requests: requests,
        nodes: state.nodes,
        mainHub: context.defaultPurchaseLocation,
        homeHub: configuredHomeHub,
        marketBook: mainMarketBook,
        purchaseBook: purchaseBook,
        includeInboundMaterials:
          context.productionBasis?.logistics.includeInboundMaterials == true,
        includeOutboundProducts: false,
        leg: .mainToHome,
        catalog: context.catalog,
        refiningOptimization: optimization,
        formulaCargo: formulaCargo
      )
      if let directCost = directInboundLogistics.cost,
        let optimizedCost = optimizedInbound.cost,
        materialCostComplete,
        directMaterialCost + directCost
          > effectiveMaterialCost + optimizedCost
      {
        inboundLogistics = optimizedInbound
      } else {
        refiningOptimization = nil
        refiningFee = 0
        effectivePurchasedMaterialCost = purchasedMaterialCost
        effectiveMaterialCost = directMaterialCost
        remainingDirectQuotes = purchaseQuotes
        warnings.append(
          DomainWarning(
            code: "refining.no-full-route-savings",
            message:
              "After complete courier-contract splitting and rounding, compressed ore was not cheaper than direct mineral transport. The direct mineral route was preserved.",
            severity: .information
          )
        )
      }
    }
    warnings.append(
      contentsOf: inboundLogistics.warnings.filter {
        $0.code != "logistics.contracts-split"
      }
    )
    let restrictedCapitalNames = state.nodes.filter {
      $0.action == .produce && $0.topLevelRequestID != nil
        && HighSecurityCapitalTransferPolicy.isRestrictedCapital($0)
    }.map(\.name).sorted()
    let outboundLogistics:
      (
        breakdown: LogisticsCostBreakdown?,
        cost: Double?,
        warnings: [DomainWarning]
      )
    if restrictedCapitalNames.isEmpty {
      outboundLogistics = try await logisticsBreakdown(
        configuration: context.productionBasis?.logistics,
        materials: materials,
        requests: requests,
        nodes: state.nodes,
        mainHub: context.defaultPurchaseLocation,
        homeHub: configuredHomeHub,
        marketBook: mainMarketBook,
        includeInboundMaterials: false,
        // The configured Main Hub is a standard high-security NPC hub.
        includeOutboundProducts: true,
        leg: .homeToMain,
        catalog: context.catalog
      )
    } else {
      outboundLogistics = (
        nil,
        nil,
        [
          DomainWarning(
            code: "logistics.capital-highsec-prohibited",
            format:
              "The Main Hub sale is unavailable because the following capital production cannot enter or change ownership in high-security space: %@. Home and Coalition Hub strategies remain independent.",
            arguments: [restrictedCapitalNames.joined(separator: ", ")],
            severity: .warning
          )
        ]
      )
    }
    for warning in outboundLogistics.warnings
    where warning.code != "logistics.contracts-split"
      && !warnings.contains(where: {
        $0.code == warning.code && $0.message == warning.message
      })
    {
      warnings.append(warning)
    }
    let coalitionMarketBook = context.coalitionMarket.map {
      $0.id == context.market.id
        ? mainMarketBook : PreparedMarketOrderBook(snapshot: $0)
    }
    var coalitionOutboundLogistics:
      (
        breakdown: LogisticsCostBreakdown?,
        cost: Double?,
        warnings: [DomainWarning]
      ) = (nil, nil, [])
    var coalitionJumpFreighterBreakdown: JumpFreighterCostBreakdown?
    var coalitionCapitalSelfJumpBreakdown: CapitalSelfJumpCostBreakdown?
    var coalitionJumpFreighterStatus: LogisticsRouteStatus?
    var coalitionJumpFreighterWarnings: [DomainWarning] = []
    let jumpFreighterConfiguration =
      context.productionBasis?.logistics.jumpFreighter
    let selfJumpingCapitals = selfJumpingCapitalProducts(
      requests: requests,
      nodes: state.nodes
    )
    // Home → Coalition follows the rule of the logistics settings (owner
    // decision 29.11.2026): a service route, otherwise the own Jump
    // Freighter along its resolved route.
    var coalitionJumpTariff: LogisticsSelfJumpTariff?
    if case .selfJump(let tariff) = context.productionBasis?.logistics.legPricing(
      for: .homeToCoalition
    ) {
      coalitionJumpTariff = tariff
    }
    // Produced capitals always jump on their own hull with the own pilot;
    // the remaining cargo follows the route rule (service or own flights).
    let capitalsSelfJump =
      !selfJumpingCapitals.isEmpty && jumpFreighterConfiguration?.isEnabled == true
    let coalitionUsesJumpLogistics =
      (coalitionJumpTariff != nil && jumpFreighterConfiguration?.isEnabled == true)
      || capitalsSelfJump
    if let configuredCoalitionHub,
      coalitionUsesJumpLogistics,
      !configuredHomeHub.representsSameLocation(as: configuredCoalitionHub)
    {
      let cargo = try await outboundJumpFreighterCargo(
        requests: requests,
        nodes: state.nodes,
        catalog: context.catalog
      )
      let cargoResult:
        (
          breakdown: JumpFreighterCostBreakdown?,
          status: LogisticsRouteStatus,
          warnings: [DomainWarning]
        )
      if cargo.isEmpty {
        cargoResult = (nil, .notRequired, [])
      } else if let coalitionJumpTariff {
        cargoResult = JumpFreighterLogisticsCalculator.calculate(
          tariff: coalitionJumpTariff,
          cargo: cargo
        )
      } else if let coalitionMarketBook {
        coalitionOutboundLogistics = try await logisticsBreakdown(
          configuration: context.productionBasis?.logistics,
          materials: materials,
          requests: requests,
          nodes: state.nodes,
          mainHub: configuredCoalitionHub,
          homeHub: configuredHomeHub,
          marketBook: coalitionMarketBook,
          includeInboundMaterials: false,
          includeOutboundProducts: true,
          leg: .homeToCoalition,
          catalog: context.catalog,
          excludingSelfJumpingCapitals: true
        )
        let contractWarnings = coalitionOutboundLogistics.warnings.filter {
          $0.code != "logistics.contracts-split"
        }
        let requiresManualTransfer = contractWarnings.contains {
          LogisticsCostCalculator.manualTransferWarningCodes.contains($0.code)
        }
        cargoResult = (
          nil,
          coalitionOutboundLogistics.cost == nil
            ? .unavailable
            : (requiresManualTransfer ? .manualTransferRequired : .calculated),
          contractWarnings
        )
      } else {
        cargoResult = (
          nil,
          .unavailable,
          [
            DomainWarning(
              code: "logistics.coalition-market-unavailable",
              message:
                "The Coalition Hub market is unavailable, so the collateral of the cargo to the Coalition Hub cannot be valued.",
              severity: .warning
            )
          ]
        )
      }
      let capitalResult = CapitalSelfJumpCalculator.calculate(
        products: selfJumpingCapitals,
        routes: context.capitalJumpRoutes,
        routeWarnings: context.capitalJumpRouteWarnings,
        mainHubMarket: mainMarketBook
      )
      coalitionJumpFreighterBreakdown = cargoResult.breakdown
      coalitionCapitalSelfJumpBreakdown = capitalResult.breakdown
      coalitionJumpFreighterWarnings =
        cargoResult.warnings + capitalResult.warnings
      let componentStatuses = [cargoResult.status, capitalResult.status]
      if componentStatuses.contains(.unavailable) {
        coalitionJumpFreighterStatus = .unavailable
      } else if componentStatuses.contains(.manualTransferRequired) {
        coalitionJumpFreighterStatus = .manualTransferRequired
      } else if componentStatuses.allSatisfy({ $0 == .notRequired }) {
        coalitionJumpFreighterStatus = .notRequired
      } else {
        coalitionJumpFreighterStatus = .calculated
      }
      for warning in coalitionJumpFreighterWarnings
      where !warnings.contains(where: {
        $0.code == warning.code && $0.message == warning.message
      }) {
        warnings.append(warning)
      }
    } else if let configuredCoalitionHub, let coalitionMarketBook,
      selfJumpingCapitals.isEmpty
    {
      coalitionOutboundLogistics = try await logisticsBreakdown(
        configuration: context.productionBasis?.logistics,
        materials: materials,
        requests: requests,
        nodes: state.nodes,
        mainHub: configuredCoalitionHub,
        homeHub: configuredHomeHub,
        marketBook: coalitionMarketBook,
        includeInboundMaterials: false,
        includeOutboundProducts: true,
        leg: .homeToCoalition,
        catalog: context.catalog
      )
      for warning in coalitionOutboundLogistics.warnings
      where warning.code != "logistics.contracts-split"
        && !warnings.contains(where: {
          $0.code == warning.code && $0.message == warning.message
        })
      {
        warnings.append(warning)
      }
    } else if configuredCoalitionHub != nil, !selfJumpingCapitals.isEmpty {
      coalitionOutboundLogistics = (
        nil,
        nil,
        [
          DomainWarning(
            code: "capital-self-jump.disabled",
            message:
              "At least one produced capital must self-jump from the Home Hub to the Coalition Hub. Configure the own Jump Freighter in the logistics settings so its DOTLAN route and fuel can be calculated; the hull is not treated as cargo.",
            severity: .blocking
          )
        ]
      )
      warnings.append(contentsOf: coalitionOutboundLogistics.warnings)
    }
    let inboundRequiresManualTransfer = inboundLogistics.warnings.contains {
      LogisticsCostCalculator.manualTransferWarningCodes.contains($0.code)
    }
    let logisticsCost =
      inboundRequiresManualTransfer ? nil : inboundLogistics.cost
    if purchaseBook.sources.contains(where: { $0.route == nil }),
      materials.contains(where: {
        $0.purchaseAllocations?.contains {
          $0.location.representsSameLocation(as: configuredHomeHub)
        } == true
      }),
      state.nodes.contains(where: {
        $0.action == .produce && $0.facilityName != nil
          && $0.facilityName != configuredHomeHub.name
      })
    {
      warnings.append(
        DomainWarning(
          code: "planner.home-hub-transport-assumed",
          message:
            "Materials bought at the Home Hub count without transport, although a facility is elsewhere; no route is configured for it.",
          severity: .information
        )
      )
    }
    let inboundAssessment = logisticsRouteAssessment(
      result: inboundLogistics,
      origin:
        context.purchaseMarkets == nil
        ? context.defaultPurchaseLocation.name
        : purchaseBook.sources.map(\.location.name).joined(separator: ", "),
      destination: configuredHomeHub.name
    )
    let mainOutboundAssessment = logisticsRouteAssessment(
      result: outboundLogistics,
      origin: configuredHomeHub.name,
      destination: context.defaultPurchaseLocation.name,
      prohibitedReason: restrictedCapitalNames.isEmpty
        ? nil
        : "Capital production restricted to security 0.4 or lower cannot be transferred to or sold at the high-security Main Hub."
    )
    let coalitionOutboundAssessment = configuredCoalitionHub.map { hub in
      if configuredHomeHub.representsSameLocation(as: hub) {
        return LogisticsRouteAssessment(
          status: .notRequired,
          origin: configuredHomeHub.name,
          destination: hub.name,
          cost: 0,
          reason: "Home Hub and Coalition Hub are the same location."
        )
      }
      if coalitionUsesJumpLogistics {
        let reason = coalitionJumpFreighterWarnings.map(\.message)
          .joined(separator: " ")
        let status = coalitionJumpFreighterStatus ?? .unavailable
        return LogisticsRouteAssessment(
          status: status,
          origin: configuredHomeHub.name,
          destination: hub.name,
          breakdown: coalitionOutboundLogistics.breakdown,
          jumpFreighter: coalitionJumpFreighterBreakdown,
          selfJumpingCapitals: coalitionCapitalSelfJumpBreakdown,
          cost:
            status == .unavailable
            ? nil
            : (coalitionJumpFreighterBreakdown?.totalCost ?? 0)
              + (coalitionOutboundLogistics.cost ?? 0)
              + (coalitionCapitalSelfJumpBreakdown?.totalCost ?? 0),
          reason:
            reason.isEmpty
            ? (status == .calculated
              ? "Jump Freighter cargo flights and self-propelled capital jumps are valued with the arithmetic mean of the four current Main Hub isotope sell prices."
              : "The jump-logistics route cost is unavailable.")
            : reason
        )
      }
      return logisticsRouteAssessment(
        result: coalitionOutboundLogistics,
        origin: configuredHomeHub.name,
        destination: hub.name
      )
    }
    // Stock replaces part of the plan, it does not change its cost: the stock
    // value is what the plan without stock costs beyond what is still paid here.
    if let reference = context.stockReferenceProductionCost,
      reference.isFinite, stockMaterialCost > 0,
      materialCostComplete, stockMaterialCostComplete,
      let blueprintCost, let acceptedInstallation, let logisticsCost
    {
      let stillPaid =
        effectiveMaterialCost - stockMaterialCost
        + blueprintCost + acceptedInstallation + logisticsCost
      let stockValue = max(0, reference - stillPaid)
      let factor = stockValue / stockMaterialCost
      for index in materials.indices where materials[index].fromStock > 0 {
        guard
          let unitValue = materials[index].stockUnitValue
            ?? materials[index].replacementQuote?.weightedUnitPrice
        else { continue }
        materials[index].stockUnitValue = unitValue * factor
        replacementValuationSources[materials[index].typeID] = .planWithoutStock
      }
      effectiveMaterialCost += stockValue - stockMaterialCost
      stockMaterialCost = stockValue
    }
    let acceptedMaterialCost =
      materialCostComplete ? effectiveMaterialCost : nil
    let totalCost = IndustryCostBreakdown.total(
      materialCost: acceptedMaterialCost,
      blueprintCost: blueprintCost,
      installationCost: acceptedInstallation,
      logisticsCost: logisticsCost
    )
    let costBreakdown = IndustryCostBreakdown(
      materialCost: acceptedMaterialCost,
      purchasedMaterialCost:
        purchasedMaterialCostComplete
        ? effectivePurchasedMaterialCost : nil,
      stockMaterialCost:
        stockMaterialCostComplete ? stockMaterialCost : nil,
      refiningCost:
        refiningOptimization?.purchases.isEmpty == false ? refiningFee : nil,
      blueprintCosts: blueprintCosts,
      systemIndexCost:
        installationCostComplete ? systemIndexCost : nil,
      facilityTax:
        installationCostComplete ? facilityTaxCost : nil,
      sccSurcharge:
        installationCostComplete ? sccSurchargeCost : nil,
      alphaSurcharge:
        installationCostComplete ? alphaSurchargeCost : nil,
      installationCost: acceptedInstallation,
      logistics:
        inboundRequiresManualTransfer ? nil : inboundLogistics.breakdown,
      logisticsCost: logisticsCost,
      totalProductionCost: totalCost
    )
    let productionCostBeforeLogistics =
      costBreakdown.productionCostBeforeLogistics
    let mainScenarioCost = Self.knownScenarioCost(
      productionCostBeforeLogistics: productionCostBeforeLogistics,
      routes: [inboundAssessment, mainOutboundAssessment]
    )
    var producedNodeByRequest: [UUID: PlanNode] = [:]
    producedNodeByRequest.reserveCapacity(requests.count)
    for node in state.nodes where node.action == .produce {
      guard let requestID = node.topLevelRequestID else { continue }
      producedNodeByRequest[requestID] = node
    }
    let mainSaleResults = saleScenarios(
      requests: requests,
      producedNodeByRequest: producedNodeByRequest,
      marketBook: mainMarketBook,
      marketLocation: context.defaultPurchaseLocation,
      totalCost: mainScenarioCost,
      tax: context.salesTaxRate,
      broker: context.brokerFeeRate,
      publicContractFeeRate:
        context.productionBasis?.mainTradingLocation?.publicContractFeeRate,
      contractReferences: context.mainContractReferences,
      inboundLogisticsAssessment: inboundAssessment,
      outboundLogisticsAssessment: mainOutboundAssessment,
      marketSaleProhibitedReason: restrictedCapitalNames.isEmpty
        ? nil
        : mainOutboundAssessment.reason,
      outboundLogistics: outboundLogistics.breakdown,
      outboundLogisticsCost: outboundLogistics.cost
    )
    let homeSaleResults = context.productionBasis?.homeTradingLocation.map {
      _ in
      let homeMarketBook = context.homeMarket.map { homeMarket in
        homeMarket.id == context.market.id
          ? mainMarketBook : PreparedMarketOrderBook(snapshot: homeMarket)
      }
      return saleScenarios(
        requests: requests,
        producedNodeByRequest: producedNodeByRequest,
        marketBook: homeMarketBook,
        marketLocation: configuredHomeHub,
        totalCost: Self.knownScenarioCost(
          productionCostBeforeLogistics: productionCostBeforeLogistics,
          routes: [
            inboundAssessment,
            LogisticsRouteAssessment(
              status: .notRequired,
              origin: configuredHomeHub.name,
              destination: configuredHomeHub.name,
              cost: 0,
              reason: "The finished product is sold where production is based."
            ),
          ]
        ),
        tax: context.homeSalesTaxRate,
        broker: context.homeBrokerFeeRate,
        publicContractFeeRate:
          context.productionBasis?.homeTradingLocation?.publicContractFeeRate,
        contractReferences: context.homeContractReferences,
        inboundLogisticsAssessment: inboundAssessment,
        outboundLogisticsAssessment: LogisticsRouteAssessment(
          status: .notRequired,
          origin: configuredHomeHub.name,
          destination: configuredHomeHub.name,
          cost: 0,
          reason: "The finished product is sold where production is based."
        ),
        outboundLogistics: nil,
        outboundLogisticsCost: 0
      )
    }
    let coalitionSaleResults = configuredCoalitionHub.map {
      configuredCoalitionHub in
      let marketBook = context.coalitionMarket.map { coalitionMarket in
        coalitionMarket.id == context.market.id
          ? mainMarketBook : PreparedMarketOrderBook(snapshot: coalitionMarket)
      }
      return saleScenarios(
        requests: requests,
        producedNodeByRequest: producedNodeByRequest,
        marketBook: marketBook,
        marketLocation: configuredCoalitionHub,
        totalCost: Self.knownScenarioCost(
          productionCostBeforeLogistics: productionCostBeforeLogistics,
          routes: [inboundAssessment, coalitionOutboundAssessment]
        ),
        tax: context.coalitionSalesTaxRate,
        broker: context.coalitionBrokerFeeRate,
        publicContractFeeRate:
          context.productionBasis?.coalitionTradingLocation?
          .publicContractFeeRate,
        contractReferences: context.coalitionContractReferences,
        inboundLogisticsAssessment: inboundAssessment,
        outboundLogisticsAssessment: coalitionOutboundAssessment,
        outboundLogistics:
          coalitionUsesJumpLogistics
          ? nil : coalitionOutboundLogistics.breakdown,
        outboundLogisticsCost: coalitionOutboundAssessment?.cost
      )
    }
    let source =
      context.assetSource
      ?? StockSource(
        kind: .manual,
        reference: "manual"
      )
    let allocations = state.stockUsed.map {
      StockAllocation(typeID: $0.key, quantity: $0.value, source: source)
    }
    let priceDate =
      [
        context.market.capturedAt,
        context.homeMarket?.capturedAt,
        context.coalitionMarket?.capturedAt,
        context.mainContractReferences?.capturedAt,
        context.homeContractReferences?.capturedAt,
        context.coalitionContractReferences?.capturedAt,
      ].compactMap { $0 }.max() ?? context.market.capturedAt
    var marketSnapshotIDs = [context.market.id]
    if let homeMarketID = context.homeMarket?.id,
      homeMarketID != context.market.id
    {
      marketSnapshotIDs.append(homeMarketID)
    }
    if let coalitionMarketID = context.coalitionMarket?.id,
      !marketSnapshotIDs.contains(coalitionMarketID)
    {
      marketSnapshotIDs.append(coalitionMarketID)
    }
    for contractSnapshotID in [
      context.mainContractReferences?.id,
      context.homeContractReferences?.id,
      context.coalitionContractReferences?.id,
    ].compactMap({ $0 }) where !marketSnapshotIDs.contains(contractSnapshotID) {
      marketSnapshotIDs.append(contractSnapshotID)
    }
    if let jumpRouteSnapshotID = context.jumpFreighterRoute?.source.snapshotID,
      !marketSnapshotIDs.contains(jumpRouteSnapshotID)
    {
      marketSnapshotIDs.append(jumpRouteSnapshotID)
    }
    for snapshotID in context.capitalJumpRoutes.values.compactMap(
      { $0.source.snapshotID }
    ) where !marketSnapshotIDs.contains(snapshotID) {
      marketSnapshotIDs.append(snapshotID)
    }
    var compressedOreRefiningPlan: CompressedOreRefiningPlan?
    if let optimization = refiningOptimization,
      !optimization.purchases.isEmpty,
      let directInboundCost = directInboundLogistics.cost,
      let selectedInboundCost = inboundLogistics.cost
    {
      let directLandedCost = directMaterialCost + directInboundCost
      let selectedLandedCost = effectiveMaterialCost + selectedInboundCost
      let savings = directLandedCost - selectedLandedCost
      if savings.isFinite, savings > 0 {
        compressedOreRefiningPlan = CompressedOreRefiningPlan(
          purchases: optimization.purchases,
          coveredMinerals: optimization.coveredMinerals,
          remainingDirectMinerals:
            optimization.remainingDirectMinerals,
          remainingDirectQuotes: remainingDirectQuotes,
          orePurchaseCost: optimization.purchases.compactMap {
            $0.purchaseQuote.total
          }.reduce(0, +),
          refiningFee: refiningFee,
          directLandedCost: directLandedCost,
          selectedLandedCost: selectedLandedCost,
          savings: savings
        )
        warnings.append(
          DomainWarning(
            code: "refining.compressed-ore-selected",
            format:
              "Compressed ore was selected for part of the mineral demand because complete purchase, Reprocessing fee and inbound logistics are cheaper by %@.",
            arguments: [savings.formatted(.currency(code: "ISK"))],
            severity: .information
          )
        )
      }
    }
    let calculatedJobsBySupplyID = jobs.reduce(
      into: [UUID: IndustryJobCost](),
      { result, job in
        if let id = job.blueprintSupplyJobID { result[id] = job }
      }
    )
    let definitionsBySupplyID = consolidatedJobs.reduce(
      into: [UUID: JobDefinition](),
      { result, job in
        if let id = job.blueprintSupplyJobID { result[id] = job }
      }
    )
    let persistedBlueprintSupplyPlans = context.blueprintSupplyPlans.values
      .map { supplyPlan in
        let manufacturingJobs = supplyPlan.manufacturingJobs.map { supplyJob in
          guard let definition = definitionsBySupplyID[supplyJob.id] else {
            return supplyJob
          }
          let calculated = calculatedJobsBySupplyID[supplyJob.id]
          let materialMultiplier =
            definition.facilitySelection?.materialMultiplier
            ?? context.manufacturingProfile.effectiveMaterialMultiplier
          let materials = definition.definition.activity.materials.map {
            BlueprintMaterial(
              typeID: $0.typeID,
              quantity: Self.manufacturingMaterialQuantity(
                baseQuantity: $0.quantity,
                runs: definition.runs,
                materialEfficiency: definition.me,
                facilityMultiplier: materialMultiplier
              )
            )
          }
          return BlueprintManufacturingJob(
            id: supplyJob.id,
            demandID: supplyJob.demandID,
            allocation: supplyJob.allocation,
            blueprintTypeID: supplyJob.blueprintTypeID,
            productTypeID: supplyJob.productTypeID,
            runs: definition.runs,
            outputQuantity: calculated?.outputQuantity
              ?? supplyJob.outputQuantity,
            materials: materials,
            durationSeconds: calculated?.durationSeconds,
            installationCost: calculated?.total
          )
        }
        return BlueprintSupplyPlan(
          id: supplyPlan.id,
          planID: supplyPlan.planID,
          blueprintTypeID: supplyPlan.blueprintTypeID,
          productTypeID: supplyPlan.productTypeID,
          productName: supplyPlan.productName,
          requiredRuns: supplyPlan.requiredRuns,
          manufacturingJobs: manufacturingJobs,
          scienceJobs: supplyPlan.scienceJobs,
          transfers: supplyPlan.transfers,
          reservations: supplyPlan.reservations,
          capitalPurchaseCost: supplyPlan.capitalPurchaseCost,
          batchAllocationCost: supplyPlan.batchAllocationCost,
          expectedInventionCost: supplyPlan.expectedInventionCost,
          confidencePlanCost: supplyPlan.confidencePlanCost,
          warnings: supplyPlan.warnings,
          sourceSnapshotIDs: supplyPlan.sourceSnapshotIDs,
          ruleVersion: supplyPlan.ruleVersion
        )
      }.sorted {
        if $0.blueprintTypeID != $1.blueprintTypeID {
          return $0.blueprintTypeID < $1.blueprintTypeID
        }
        return $0.id.uuidString < $1.id.uuidString
      }
    var snapshot = IndustryPlanSnapshot(
      id: context.planID ?? UUID(),
      createdAt: .now,
      requests: requests,
      nodes: state.nodes,
      materials: materials,
      stockAllocations: allocations,
      jobs: jobs,
      materialCost: acceptedMaterialCost,
      installationCost: acceptedInstallation,
      costBreakdown: costBreakdown,
      compressedOreRefining: compressedOreRefiningPlan,
      blueprintSupplyPlans:
        persistedBlueprintSupplyPlans,
      slotSchedule: slotScheduleSummary,
      immediateSale: mainSaleResults.0,
      listedSale: mainSaleResults.1,
      mainContractSale: mainSaleResults.2,
      homeImmediateSale: homeSaleResults?.0,
      homeListedSale: homeSaleResults?.1,
      homeContractSale: homeSaleResults?.2,
      coalitionImmediateSale: coalitionSaleResults?.0,
      coalitionListedSale: coalitionSaleResults?.1,
      coalitionContractSale: coalitionSaleResults?.2,
      totalJobSeconds: totalSeconds,
      makespanSeconds: makespan,
      warnings: warnings,
      explanations: state.explanations,
      provenance: PlanProvenance(
        sdeBuild: context.sdeBuild,
        esiCompatibilityDate: EVEConstants.esiCompatibilityDate,
        snapshotIDs: context.snapshotIDs + marketSnapshotIDs,
        priceTimestamp: priceDate,
        ruleVersion: IndustryRuleSet.current.version
      )
    )
    snapshot.jobSplitting = context.jobSplitting
    snapshot.stacksSalesByProduct = true
    let appliedChargeMode = context.productionBasis?.logistics.contractChargeMode
    snapshot.logisticsChargeMode =
      appliedChargeMode == LogisticsContractChargeMode.bundledShare
      ? LogisticsContractChargeMode.bundledShare : nil
    snapshot.formulaShipments = formulaShipments.isEmpty ? nil : formulaShipments
    snapshot.materialValuationSources =
      replacementValuationSources.isEmpty ? nil : replacementValuationSources
    let economicsTypeIDs = Set(state.nodes.map(\.typeID))
    snapshot.productEconomics = PlannerProductEconomics.costs(
      plan: snapshot,
      volumes: try await context.catalog.packagedVolumes(typeIDs: economicsTypeIDs)
    )
    return snapshot
  }

  private func saleScenarios(
    requests: [ProductionRequestLine],
    producedNodeByRequest: [UUID: PlanNode],
    marketBook: PreparedMarketOrderBook?,
    marketLocation: ProcurementLocation,
    totalCost: Double?,
    tax: Double?,
    broker: Double?,
    publicContractFeeRate: Double?,
    contractReferences: PublicContractReferenceSnapshot?,
    inboundLogisticsAssessment: LogisticsRouteAssessment,
    outboundLogisticsAssessment: LogisticsRouteAssessment?,
    marketSaleProhibitedReason: String? = nil,
    outboundLogistics: LogisticsCostBreakdown?,
    outboundLogisticsCost: Double?
  ) -> (SaleScenarioResult, SaleScenarioResult, SaleScenarioResult) {
    var immediateQuotes: [PriceQuote] = []
    var listedQuotes: [PriceQuote] = []
    var contractSaleQuotes: [PriceQuote] = []
    var buyOrderDepth: [PlannerBuyOrderDepth] = []
    // The lines of one end product sell as one stack, so the market sees
    // their units together (owner decision 02.12.2026).
    var stacks: [(typeID: Int64, quantity: Int64)] = []
    var stackIndexByType: [Int64: Int] = [:]
    for request in requests {
      guard let node = producedNodeByRequest[request.id] else { continue }
      if let index = stackIndexByType[node.typeID] {
        stacks[index].quantity = Self.saturatedAdd(
          stacks[index].quantity,
          node.requiredQuantity
        )
      } else {
        stackIndexByType[node.typeID] = stacks.count
        stacks.append((node.typeID, node.requiredQuantity))
      }
    }
    for stack in stacks {
      if let marketBook {
        immediateQuotes.append(
          marketBook.quote(
            typeID: stack.typeID,
            quantity: stack.quantity,
            scenario: .immediateSale
          )
        )
        buyOrderDepth.append(
          marketBook.buyOrderDepth(typeID: stack.typeID, quantity: stack.quantity)
        )
        listedQuotes.append(
          marketBook.quote(
            typeID: stack.typeID,
            quantity: stack.quantity,
            scenario: .listedSale,
            salesTaxRate: tax,
            brokerFeeRate: broker
          )
        )
      } else {
        immediateQuotes.append(
          unavailableMarketQuote(
            typeID: stack.typeID,
            quantity: stack.quantity,
            scenario: .immediateSale
          )
        )
        listedQuotes.append(
          unavailableMarketQuote(
            typeID: stack.typeID,
            quantity: stack.quantity,
            scenario: .listedSale
          )
        )
      }
      contractSaleQuotes.append(
        publicContractQuote(
          typeID: stack.typeID,
          quantity: stack.quantity,
          snapshot: contractReferences,
          scenario: .contractSale
        )
      )
    }
    let publicContractFee: Double? = publicContractFeeRate.flatMap { rate in
      guard rate.isFinite, rate >= 0, rate < 1 else { return nil }
      let gross = contractSaleQuotes.compactMap(\.total)
      guard gross.count == contractSaleQuotes.count else { return nil }
      let fee = gross.reduce(0, +) * rate
      return fee.isFinite && fee >= 0 ? fee : nil
    }
    if let marketSaleProhibitedReason {
      let unavailable = prohibitedSaleResult(
        scenario: .listedSale,
        marketLocation: marketLocation,
        reason: marketSaleProhibitedReason,
        salesTaxRate: tax,
        inboundLogisticsAssessment: inboundLogisticsAssessment,
        outboundLogisticsAssessment: outboundLogisticsAssessment
      )
      return (
        prohibitedSaleResult(
          scenario: .immediateSale,
          marketLocation: marketLocation,
          reason: marketSaleProhibitedReason,
          salesTaxRate: tax,
          inboundLogisticsAssessment: inboundLogisticsAssessment,
          outboundLogisticsAssessment: outboundLogisticsAssessment
        ),
        unavailable,
        prohibitedSaleResult(
          scenario: .contractSale,
          marketLocation: marketLocation,
          reason: marketSaleProhibitedReason,
          salesTaxRate: 0,
          inboundLogisticsAssessment: inboundLogisticsAssessment,
          outboundLogisticsAssessment: outboundLogisticsAssessment
        )
      )
    }
    var immediate = result(
      scenario: .immediateSale,
      quotes: immediateQuotes,
      marketLocation: marketLocation,
      totalCost: totalCost,
      salesTaxRate: tax,
      brokerFeeRate: 0,
      contractFee: 0,
      inboundLogisticsAssessment: inboundLogisticsAssessment,
      outboundLogisticsAssessment: outboundLogisticsAssessment,
      outboundLogistics: outboundLogistics,
      outboundLogisticsCost: outboundLogisticsCost
    )
    immediate.buyOrderDepth = buyOrderDepth.isEmpty ? nil : buyOrderDepth
    return (
      immediate,
      result(
        scenario: .listedSale,
        quotes: listedQuotes,
        marketLocation: marketLocation,
        totalCost: totalCost,
        salesTaxRate: tax,
        brokerFeeRate: broker,
        contractFee: 0,
        inboundLogisticsAssessment: inboundLogisticsAssessment,
        outboundLogisticsAssessment: outboundLogisticsAssessment,
        outboundLogistics: outboundLogistics,
        outboundLogisticsCost: outboundLogisticsCost
      ),
      result(
        scenario: .contractSale,
        quotes: contractSaleQuotes,
        marketLocation: marketLocation,
        totalCost: totalCost,
        salesTaxRate: 0,
        brokerFeeRate: 0,
        contractFee: publicContractFee,
        inboundLogisticsAssessment: inboundLogisticsAssessment,
        outboundLogisticsAssessment: outboundLogisticsAssessment,
        outboundLogistics: outboundLogistics,
        outboundLogisticsCost: outboundLogisticsCost
      )
    )
  }

  func publicContractQuote(
    typeID: Int64,
    quantity: Int64,
    snapshot: PublicContractReferenceSnapshot?,
    scenario: PriceScenario
  ) -> PriceQuote {
    let capturedAt = snapshot?.capturedAt ?? .now
    let source =
      snapshot?.source
      ?? SourceIdentity(
        provider: "ESI Public Contracts",
        version: PublicContractReferenceRule.ruleVersion,
        capturedAt: capturedAt
      )
    func unavailable(_ code: String, _ message: String) -> PriceQuote {
      PriceQuote(
        id: UUID(),
        typeID: typeID,
        quantity: quantity,
        scenario: scenario,
        total: nil,
        weightedUnitPrice: nil,
        filledQuantity: 0,
        capturedAt: capturedAt,
        source: source,
        warnings: [
          DomainWarning(code: code, message: message, severity: .warning)
        ]
      )
    }
    guard quantity > 0 else {
      return unavailable(
        "contracts.invalid-quantity",
        "The public-contract quantity is invalid."
      )
    }
    guard let snapshot else {
      return unavailable(
        "contracts.reference-unavailable",
        "A complete Public Contracts reference snapshot for the configured comparison regions is unavailable."
      )
    }
    guard let reference = snapshot.prices[typeID] else {
      if !snapshot.hasCompleteSearchCoverage {
        return unavailable(
          "contracts.reference-partial",
          "The Public Contracts index is still updating or incomplete and no comparable offer for this product has been observed."
        )
      }
      return unavailable(
        "contracts.no-comparable-offer",
        "No single-type public Item Exchange offer without requested items was found in the configured comparison regions."
      )
    }
    let total = reference.unitPrice * Double(quantity)
    guard total.isFinite, total >= 0 else {
      return unavailable(
        "contracts.invalid-reference-price",
        "The Public Contracts reference price exceeded safe numeric limits."
      )
    }
    var referenceWarnings: [DomainWarning] = []
    if !snapshot.hasCompleteSearchCoverage {
      referenceWarnings.append(
        DomainWarning(
          code: "contracts.reference-provisional",
          message:
            "The Public Contracts index is still updating or incomplete. This estimate uses the lowest comparable offer currently observed and is not claimed as the complete universe-wide minimum.",
          severity: .warning
        )
      )
    }
    let quantityWarning: [DomainWarning] =
      reference.contractQuantity == quantity
      ? []
      : [
        DomainWarning(
          code: "contracts.reference-quantity-normalized",
          format:
            "The lowest comparable public contract offers %@ units; its per-unit price is applied to the planned %@ units as a benchmark.",
          arguments: [reference.contractQuantity.formatted(), quantity.formatted()],
          severity: .information
        )
      ]
    return PriceQuote(
      id: UUID(),
      typeID: typeID,
      quantity: quantity,
      scenario: scenario,
      total: total,
      weightedUnitPrice: reference.unitPrice,
      filledQuantity: quantity,
      capturedAt: snapshot.capturedAt,
      source: snapshot.source,
      warnings: referenceWarnings + quantityWarning
    )
  }

  private func unavailableMarketQuote(
    typeID: Int64,
    quantity: Int64,
    scenario: PriceScenario
  ) -> PriceQuote {
    let capturedAt = Date.now
    return PriceQuote(
      id: UUID(),
      typeID: typeID,
      quantity: quantity,
      scenario: scenario,
      total: nil,
      weightedUnitPrice: nil,
      filledQuantity: 0,
      capturedAt: capturedAt,
      source: SourceIdentity(
        provider: "ESI Market",
        version: EVEConstants.esiCompatibilityDate,
        capturedAt: capturedAt
      ),
      warnings: [
        DomainWarning(
          code: "market.snapshot-unavailable",
          message: "The exact-hub market snapshot is unavailable.",
          severity: .warning
        )
      ]
    )
  }

  private func prohibitedSaleResult(
    scenario: PriceScenario,
    marketLocation: ProcurementLocation,
    reason: String,
    salesTaxRate: Double?,
    inboundLogisticsAssessment: LogisticsRouteAssessment,
    outboundLogisticsAssessment: LogisticsRouteAssessment?
  ) -> SaleScenarioResult {
    SaleScenarioResult(
      scenario: scenario,
      marketLocation: marketLocation,
      salesTaxRate: salesTaxRate,
      salesTax: nil,
      brokerFeeRate: nil,
      brokerFeeIsApplicable: false,
      brokerFee: nil,
      contractFee: nil,
      inboundLogisticsAssessment: inboundLogisticsAssessment,
      outboundLogisticsAssessment:
        outboundLogisticsAssessment
        ?? LogisticsRouteAssessment(
          status: .prohibited,
          origin: inboundLogisticsAssessment.destination,
          destination: marketLocation.name,
          reason: reason
        ),
      grossOrNetRevenue: nil,
      profit: nil,
      margin: nil,
      roi: nil,
      quotes: []
    )
  }

  private func logisticsRouteAssessment(
    result: (
      breakdown: LogisticsCostBreakdown?,
      cost: Double?,
      warnings: [DomainWarning]
    ),
    origin: String,
    destination: String,
    prohibitedReason: String? = nil
  ) -> LogisticsRouteAssessment {
    if let prohibitedReason {
      return LogisticsRouteAssessment(
        status: .prohibited,
        origin: origin,
        destination: destination,
        reason: prohibitedReason
      )
    }
    let reason = result.warnings.filter {
      $0.code != "logistics.contracts-split"
    }.map(\.message).joined(separator: " ")
    if result.warnings.contains(where: {
      LogisticsCostCalculator.manualTransferWarningCodes.contains($0.code)
    }) {
      return LogisticsRouteAssessment(
        status: .manualTransferRequired,
        origin: origin,
        destination: destination,
        breakdown: result.breakdown,
        cost: result.cost,
        reason:
          reason.isEmpty
          ? "The cargo does not fit into the configured courier-contract volume and requires a manual transfer plan."
          : reason
      )
    }
    guard let cost = result.cost else {
      return LogisticsRouteAssessment(
        status: .unavailable,
        origin: origin,
        destination: destination,
        reason:
          reason.isEmpty ? "The route cost is unavailable." : reason
      )
    }
    let status: LogisticsRouteStatus =
      cost == 0 && (result.breakdown?.legs.isEmpty ?? true)
      ? .notRequired : .calculated
    return LogisticsRouteAssessment(
      status: status,
      origin: origin,
      destination: destination,
      breakdown: result.breakdown,
      cost: cost,
      reason: reason.isEmpty ? nil : reason
    )
  }

  private func result(
    scenario: PriceScenario,
    quotes: [PriceQuote],
    marketLocation: ProcurementLocation,
    totalCost: Double?,
    salesTaxRate: Double?,
    brokerFeeRate: Double?,
    contractFee: Double?,
    inboundLogisticsAssessment: LogisticsRouteAssessment?,
    outboundLogisticsAssessment: LogisticsRouteAssessment?,
    outboundLogistics: LogisticsCostBreakdown?,
    outboundLogisticsCost: Double?
  ) -> SaleScenarioResult {
    let totals = quotes.compactMap(\.total)
    guard totals.count == quotes.count else {
      return SaleScenarioResult(
        scenario: scenario,
        marketLocation: marketLocation,
        grossRevenue: nil,
        salesTaxRate: salesTaxRate,
        salesTax: nil,
        brokerFeeRate: brokerFeeRate,
        brokerFeeIsApplicable: scenario == .listedSale,
        brokerFee: nil,
        contractFee: nil,
        inboundLogisticsAssessment: inboundLogisticsAssessment,
        outboundLogisticsAssessment: outboundLogisticsAssessment,
        outboundLogistics: outboundLogistics,
        outboundLogisticsCost: outboundLogisticsCost,
        totalCost: totalCost,
        grossOrNetRevenue: nil,
        profit: nil,
        margin: nil,
        roi: nil,
        quotes: quotes
      )
    }
    let quotedRevenue = totals.reduce(0, +)
    guard quotedRevenue.isFinite, quotedRevenue >= 0,
      let salesTaxRate,
      let brokerFeeRate,
      salesTaxRate.isFinite,
      brokerFeeRate.isFinite,
      salesTaxRate >= 0,
      brokerFeeRate >= 0,
      salesTaxRate + brokerFeeRate < 1,
      contractFee == nil
        || (contractFee?.isFinite == true && (contractFee ?? -1) >= 0)
    else {
      return SaleScenarioResult(
        scenario: scenario,
        marketLocation: marketLocation,
        grossRevenue:
          scenario == .immediateSale || scenario == .contractSale
          ? quotedRevenue : nil,
        salesTaxRate: salesTaxRate,
        salesTax: scenario == .contractSale ? 0 : nil,
        brokerFeeRate: brokerFeeRate,
        brokerFeeIsApplicable: scenario == .listedSale,
        brokerFee:
          scenario == .immediateSale || scenario == .contractSale ? 0 : nil,
        contractFee: nil,
        inboundLogisticsAssessment: inboundLogisticsAssessment,
        outboundLogisticsAssessment: outboundLogisticsAssessment,
        outboundLogistics: outboundLogistics,
        outboundLogisticsCost: outboundLogisticsCost,
        totalCost: totalCost,
        grossOrNetRevenue: nil,
        profit: nil,
        margin: nil,
        roi: nil,
        quotes: quotes
      )
    }
    let grossRevenue =
      scenario == .listedSale
      ? quotedRevenue / (1 - salesTaxRate - brokerFeeRate)
      : quotedRevenue
    let salesTax = grossRevenue * salesTaxRate
    let brokerFee = grossRevenue * brokerFeeRate
    let pendingContractFee = scenario == .contractSale && contractFee == nil
    guard contractFee != nil || pendingContractFee else {
      return SaleScenarioResult(
        scenario: scenario,
        marketLocation: marketLocation,
        grossRevenue: grossRevenue,
        salesTaxRate: salesTaxRate,
        salesTax: salesTax,
        brokerFeeRate: brokerFeeRate,
        brokerFeeIsApplicable: scenario == .listedSale,
        brokerFee: brokerFee,
        contractFee: nil,
        inboundLogisticsAssessment: inboundLogisticsAssessment,
        outboundLogisticsAssessment: outboundLogisticsAssessment,
        outboundLogistics: outboundLogistics,
        outboundLogisticsCost: outboundLogisticsCost,
        totalCost: totalCost,
        grossOrNetRevenue: nil,
        profit: nil,
        margin: nil,
        roi: nil,
        quotes: quotes
      )
    }
    let netRevenue =
      grossRevenue - salesTax - brokerFee - (contractFee ?? 0)
    guard grossRevenue.isFinite, salesTax.isFinite, brokerFee.isFinite,
      netRevenue.isFinite
    else {
      return SaleScenarioResult(
        scenario: scenario,
        marketLocation: marketLocation,
        grossRevenue: nil,
        salesTaxRate: salesTaxRate,
        salesTax: nil,
        brokerFeeRate: brokerFeeRate,
        brokerFeeIsApplicable: scenario == .listedSale,
        brokerFee: nil,
        contractFee: nil,
        inboundLogisticsAssessment: inboundLogisticsAssessment,
        outboundLogisticsAssessment: outboundLogisticsAssessment,
        outboundLogistics: outboundLogistics,
        outboundLogisticsCost: outboundLogisticsCost,
        totalCost: totalCost,
        grossOrNetRevenue: nil,
        profit: nil,
        margin: nil,
        roi: nil,
        quotes: quotes
      )
    }
    guard let totalCost, totalCost.isFinite, totalCost >= 0 else {
      return SaleScenarioResult(
        scenario: scenario,
        marketLocation: marketLocation,
        grossRevenue: grossRevenue,
        salesTaxRate: salesTaxRate,
        salesTax: salesTax,
        brokerFeeRate: brokerFeeRate,
        brokerFeeIsApplicable: scenario == .listedSale,
        brokerFee: brokerFee,
        contractFee: contractFee,
        inboundLogisticsAssessment: inboundLogisticsAssessment,
        outboundLogisticsAssessment: outboundLogisticsAssessment,
        outboundLogistics: outboundLogistics,
        outboundLogisticsCost: outboundLogisticsCost,
        totalCost: totalCost,
        grossOrNetRevenue: netRevenue,
        profit: nil,
        margin: nil,
        roi: nil,
        quotes: quotes
      )
    }
    let profit = netRevenue - totalCost
    return SaleScenarioResult(
      scenario: scenario,
      marketLocation: marketLocation,
      grossRevenue: grossRevenue,
      salesTaxRate: salesTaxRate,
      salesTax: salesTax,
      brokerFeeRate: brokerFeeRate,
      brokerFeeIsApplicable: scenario == .listedSale,
      brokerFee: brokerFee,
      contractFee: contractFee,
      inboundLogisticsAssessment: inboundLogisticsAssessment,
      outboundLogisticsAssessment: outboundLogisticsAssessment,
      outboundLogistics: outboundLogistics,
      outboundLogisticsCost: outboundLogisticsCost,
      totalCost: totalCost,
      grossOrNetRevenue: netRevenue,
      profit: profit,
      margin: netRevenue == 0 ? nil : profit / netRevenue,
      roi: totalCost == 0 ? nil : profit / totalCost,
      quotes: quotes
    )
  }

  /// Returns the sum of every currently known cost component. A manual route
  /// is deliberately omitted and remains visible on the scenario as pending;
  /// an unavailable or prohibited route still prevents a calculation.
  private static func knownScenarioCost(
    productionCostBeforeLogistics: Double?,
    routes: [LogisticsRouteAssessment?]
  ) -> Double? {
    guard let productionCostBeforeLogistics,
      productionCostBeforeLogistics.isFinite,
      productionCostBeforeLogistics >= 0
    else { return nil }
    var total = productionCostBeforeLogistics
    for route in routes.compactMap({ $0 }) {
      switch route.status {
      case .calculated, .notRequired:
        guard let cost = route.cost, cost.isFinite, cost >= 0 else {
          return nil
        }
        total += cost
      case .manualTransferRequired:
        if let knownPartialCost = route.cost {
          guard knownPartialCost.isFinite, knownPartialCost >= 0 else {
            return nil
          }
          total += knownPartialCost
        }
      case .prohibited, .unavailable:
        return nil
      }
      guard total.isFinite && total >= 0 else { return nil }
    }
    return total
  }

  private func outboundJumpFreighterCargo(
    requests: [ProductionRequestLine],
    nodes: [PlanNode],
    catalog: any IndustryCatalogQuerying
  ) async throws -> [LogisticsCargoItem] {
    let roots = topLevelProducedRoots(requests: requests, nodes: nodes)
    var quantityByType: [Int64: Int64] = [:]
    var nameByType: [Int64: String] = [:]
    for root in roots where CapitalSelfJumpPolicy.product(for: root) == nil {
      quantityByType[root.typeID] = Self.saturatedAdd(
        quantityByType[root.typeID, default: 0],
        root.requiredQuantity
      )
      nameByType[root.typeID] = root.name
    }
    var cargo: [LogisticsCargoItem] = []
    for typeID in quantityByType.keys.sorted() {
      cargo.append(
        LogisticsCargoItem(
          typeID: typeID,
          quantity: quantityByType[typeID, default: 0],
          collateral: nil,
          packagedVolumePerUnit: try await catalog.packagedVolume(
            typeID: typeID
          ),
          name: nameByType[typeID]
        )
      )
    }
    return cargo
  }

  private func selfJumpingCapitalProducts(
    requests: [ProductionRequestLine],
    nodes: [PlanNode]
  ) -> [(product: CapitalSelfJumpProduct, quantity: Int64)] {
    var products: [Int64: (CapitalSelfJumpProduct, Int64)] = [:]
    for root in topLevelProducedRoots(requests: requests, nodes: nodes) {
      guard let product = CapitalSelfJumpPolicy.product(for: root) else {
        continue
      }
      let current = products[product.typeID]?.1 ?? 0
      products[product.typeID] = (
        product,
        Self.saturatedAdd(current, root.requiredQuantity)
      )
    }
    return products.values.sorted { $0.0.typeID < $1.0.typeID }.map {
      (product: $0.0, quantity: $0.1)
    }
  }

  private func topLevelProducedRoots(
    requests: [ProductionRequestLine],
    nodes: [PlanNode]
  ) -> [PlanNode] {
    let referencedChildren = Set(nodes.flatMap(\.children))
    return requests.compactMap { request in
      nodes.last { node in
        node.topLevelRequestID == request.id
          && node.action == .produce
          && !referencedChildren.contains(node.id)
      }
    }
  }

  private func logisticsBreakdown(
    configuration: LogisticsConfiguration?,
    materials: [MaterialRequirement],
    requests: [ProductionRequestLine],
    nodes: [PlanNode],
    mainHub: ProcurementLocation,
    homeHub: ProcurementLocation,
    marketBook: PreparedMarketOrderBook,
    purchaseBook: PlannerPurchaseBook? = nil,
    includeInboundMaterials: Bool,
    includeOutboundProducts: Bool,
    leg: HubTransportLeg,
    catalog: any IndustryCatalogQuerying,
    refiningOptimization: OreRefiningOptimizationResult? = nil,
    formulaCargo: [PlannerFormulaShipment] = [],
    excludingSelfJumpingCapitals: Bool = false
  ) async throws -> (
    breakdown: LogisticsCostBreakdown?,
    cost: Double?,
    warnings: [DomainWarning]
  ) {
    guard let configuration, configuration.isEnabled else {
      return (nil, 0, [])
    }
    guard includeInboundMaterials || includeOutboundProducts else {
      return (nil, 0, [])
    }
    if includeInboundMaterials, let purchaseBook,
      !(purchaseBook.sources.count == 1
        && purchaseBook.sources[0].route == .hub(.mainToHome))
    {
      return try await multiOriginInboundBreakdown(
        configuration: configuration,
        nodes: nodes,
        mainHub: mainHub,
        homeHub: homeHub,
        purchaseBook: purchaseBook,
        catalog: catalog,
        refiningOptimization: refiningOptimization,
        formulaCargo: formulaCargo
      )
    }
    guard !mainHub.representsSameLocation(as: homeHub) else {
      return (nil, 0, [])
    }
    // Each call covers one direction; its leg uses a service route or the
    // own Jump Freighter (owner decision 29.11.2026).
    let pricing = configuration.legPricing(for: leg)
    if case .unavailable(let warning) = pricing {
      return (nil, nil, [warning])
    }
    var shipment = PricedShipment()
    var warnings: [DomainWarning] = []

    if includeInboundMaterials {
      struct InboundCargo {
        let typeID: Int64
        let quantity: Int64
        let collateral: Double?
      }
      var coverageRemaining = refiningOptimization?.coveredMinerals ?? [:]
      var inboundCargo: [InboundCargo] = []
      for purchase in nodes where purchase.action == .buy {
        let covered = min(
          purchase.requiredQuantity,
          coverageRemaining[purchase.typeID, default: 0]
        )
        if covered > 0 {
          coverageRemaining[purchase.typeID] = max(
            0,
            coverageRemaining[purchase.typeID, default: 0] - covered
          )
        }
        let quantity = purchase.requiredQuantity - covered
        guard quantity > 0 else { continue }
        let quote = marketBook.quote(
          typeID: purchase.typeID,
          quantity: quantity,
          scenario: .materialBuy
        )
        warnings.append(contentsOf: quote.warnings)
        inboundCargo.append(
          InboundCargo(
            typeID: purchase.typeID,
            quantity: quantity,
            collateral: quote.total
          )
        )
      }
      for purchase in refiningOptimization?.purchases ?? [] {
        inboundCargo.append(
          InboundCargo(
            typeID: purchase.oreTypeID,
            quantity: purchase.quantity,
            collateral: purchase.purchaseQuote.total
          )
        )
      }
      for shipment in formulaCargo {
        inboundCargo.append(
          InboundCargo(
            typeID: shipment.blueprintTypeID,
            quantity: 1,
            collateral: shipment.collateral
          )
        )
      }
      if !inboundCargo.isEmpty {
        shipment.append(
          try await pricedShipment(
            kind: .inboundMaterials,
            origin: mainHub.name,
            destination: homeHub.name,
            cargo: inboundCargo.map {
              ($0.typeID, $0.quantity, $0.collateral)
            },
            pricing: pricing,
            catalog: catalog
          )
        )
      }
    }

    if includeOutboundProducts {
      let referencedChildren = Set(nodes.flatMap(\.children))
      let roots = requests.compactMap { request in
        nodes.last { node in
          node.topLevelRequestID == request.id
            && node.action == .produce
            && !referencedChildren.contains(node.id)
        }
      }.filter {
        !excludingSelfJumpingCapitals || CapitalSelfJumpPolicy.product(for: $0) == nil
      }
      let grouped = Dictionary(grouping: roots) {
        acceptedLogisticsFacilityName(
          $0.facilityName,
          fallback: configuration.productionLocationName
        )
      }
      for (origin, products) in grouped.sorted(by: { $0.key < $1.key })
      where origin != mainHub.name {
        var cargo: [(Int64, Int64, Double?)] = []
        for product in products {
          let quote = marketBook.quote(
            typeID: product.typeID,
            quantity: product.requiredQuantity,
            scenario: .materialBuy
          )
          warnings.append(contentsOf: quote.warnings)
          cargo.append(
            (product.typeID, product.requiredQuantity, quote.total)
          )
        }
        shipment.append(
          try await pricedShipment(
            kind: .outboundProducts,
            origin: origin,
            destination: mainHub.name,
            cargo: cargo,
            pricing: pricing,
            catalog: catalog
          )
        )
      }
    }
    shipment.warnings.insert(contentsOf: warnings, at: 0)
    return logisticsBreakdown(of: shipment, configuration: configuration, display: pricing)
  }

  /// One shipment priced with service contracts or own Jump Freighter
  /// flights (owner decision 29.11.2026).
  private struct PricedShipment {
    var legs: [LogisticsCostLeg] = []
    var jumps: [JumpFreighterCostBreakdown] = []
    var warnings: [DomainWarning] = []

    var total: Double {
      legs.reduce(0) { $0 + $1.roundedCharge } + jumps.reduce(0) { $0 + $1.totalCost }
    }

    mutating func append(_ other: PricedShipment) {
      legs.append(contentsOf: other.legs)
      jumps.append(contentsOf: other.jumps)
      warnings.append(contentsOf: other.warnings)
    }
  }

  private func pricedShipment(
    kind: LogisticsLegKind,
    origin: String,
    destination: String,
    cargo: [(typeID: Int64, quantity: Int64, collateral: Double?)],
    pricing: LogisticsLegPricing,
    catalog: any IndustryCatalogQuerying
  ) async throws -> PricedShipment {
    switch pricing {
    case .contract(let contract):
      let result = try await logisticsLegs(
        kind: kind,
        origin: origin,
        destination: destination,
        cargo: cargo,
        pricing: contract,
        catalog: catalog
      )
      return PricedShipment(legs: result.legs, warnings: result.warnings)
    case .selfJump(let tariff):
      let items = try await logisticsCargoItems(cargo: cargo, catalog: catalog)
      let result = JumpFreighterLogisticsCalculator.calculate(tariff: tariff, cargo: items)
      return PricedShipment(
        jumps: result.breakdown.map { [$0] } ?? [],
        warnings: result.warnings
      )
    case .unavailable(let warning):
      return PricedShipment(warnings: [warning])
    }
  }

  /// The route breakdown of a priced shipment; header values come from the
  /// first contract pricing, otherwise from the own flights.
  private func logisticsBreakdown(
    of shipment: PricedShipment,
    configuration: LogisticsConfiguration,
    display: LogisticsLegPricing?
  ) -> (breakdown: LogisticsCostBreakdown?, cost: Double?, warnings: [DomainWarning]) {
    guard !shipment.warnings.contains(where: { $0.severity == .blocking }) else {
      return (nil, nil, shipment.warnings)
    }
    let total = shipment.total
    guard total.isFinite, total >= 0 else {
      return (
        nil,
        nil,
        shipment.warnings + [
          DomainWarning(
            code: "logistics.invalid-total",
            message: "The logistics total exceeded safe numeric limits.",
            severity: .blocking
          )
        ]
      )
    }
    var contract: LogisticsContractPricing?
    if case .contract(let pricing) = display { contract = pricing }
    let chargeMode = contract?.chargeMode ?? configuration.contractChargeMode
    return (
      LogisticsCostBreakdown(
        ruleVersion: configuration.effectiveRuleVersion,
        iskPerCubicMeter: contract?.iskPerCubicMeter ?? 0,
        collateralRate: contract?.collateralRate ?? 0,
        maximumContractVolumeM3: contract?.maximumContractVolumeM3
          ?? shipment.jumps.first?.usableCargoCapacityM3
          ?? LogisticsConfiguration.defaultMaximumContractVolumeM3,
        roundingIncrement: contract?.breakdownRoundingIncrement ?? 0,
        legs: shipment.legs,
        total: total,
        chargeMode: chargeMode == .bundledShare ? .bundledShare : nil,
        jumpFlights: shipment.jumps.isEmpty ? nil : shipment.jumps
      ),
      total,
      shipment.warnings
    )
  }

  /// Inbound transport when materials come from the selected purchase
  /// locations: one courier calculation per origin, over its summed cargo.
  private func multiOriginInboundBreakdown(
    configuration: LogisticsConfiguration,
    nodes: [PlanNode],
    mainHub: ProcurementLocation,
    homeHub: ProcurementLocation,
    purchaseBook: PlannerPurchaseBook,
    catalog: any IndustryCatalogQuerying,
    refiningOptimization: OreRefiningOptimizationResult?,
    formulaCargo: [PlannerFormulaShipment]
  ) async throws -> (
    breakdown: LogisticsCostBreakdown?,
    cost: Double?,
    warnings: [DomainWarning]
  ) {
    var warnings: [DomainWarning] = []
    var cargoByOrigin: [String: [(typeID: Int64, quantity: Int64, collateral: Double?)]] = [:]
    var coverageRemaining = refiningOptimization?.coveredMinerals ?? [:]
    var demand: [Int64: Int64] = [:]
    for purchase in nodes where purchase.action == .buy {
      let covered = min(
        purchase.requiredQuantity,
        coverageRemaining[purchase.typeID, default: 0]
      )
      coverageRemaining[purchase.typeID, default: 0] -= covered
      let quantity = purchase.requiredQuantity - covered
      guard quantity > 0 else { continue }
      demand[purchase.typeID, default: 0] += quantity
    }
    for (typeID, quantity) in demand.sorted(by: { $0.key < $1.key }) {
      let quote = purchaseBook.quote(
        typeID: typeID,
        quantity: quantity,
        scenario: .materialBuy
      )
      warnings.append(contentsOf: quote.warnings)
      for allocation in purchaseBook.allocations(typeID: typeID, quantity: quantity) {
        cargoByOrigin[allocation.location.id, default: []].append(
          (typeID, allocation.quantity, allocation.total)
        )
      }
    }
    for purchase in refiningOptimization?.purchases ?? [] {
      cargoByOrigin[mainHub.id, default: []].append(
        (purchase.oreTypeID, purchase.quantity, purchase.purchaseQuote.total)
      )
    }
    for shipment in formulaCargo {
      cargoByOrigin[mainHub.id, default: []].append(
        (shipment.blueprintTypeID, 1, shipment.collateral)
      )
    }
    // A formula also leaves the Main Hub when no material is bought there.
    var routes: [(location: ProcurementLocation, route: PlannerPurchaseRoute?)] =
      purchaseBook.sources.map { ($0.location, $0.route) }
    if !formulaCargo.isEmpty, !routes.contains(where: { $0.location.id == mainHub.id }) {
      routes.append((mainHub, .hub(.mainToHome)))
    }
    var shipment = PricedShipment(warnings: warnings)
    var displayPricing: LogisticsLegPricing?
    for source in routes {
      guard let cargo = cargoByOrigin[source.location.id], !cargo.isEmpty,
        let route = source.route,
        !source.location.representsSameLocation(as: homeHub)
      else { continue }
      let pricing = configuration.pricing(for: route)
      if case .unavailable(let warning) = pricing {
        return (nil, nil, shipment.warnings + [warning])
      }
      // The header shows contract values when any origin uses a contract.
      if displayPricing == nil {
        displayPricing = pricing
      } else if case .contract = pricing, case .selfJump? = displayPricing {
        displayPricing = pricing
      }
      shipment.append(
        try await pricedShipment(
          kind: .inboundMaterials,
          origin: source.location.name,
          destination: homeHub.name,
          cargo: cargo,
          pricing: pricing,
          catalog: catalog
        )
      )
    }
    guard displayPricing != nil else {
      guard !shipment.warnings.contains(where: { $0.severity == .blocking }) else {
        return (nil, nil, shipment.warnings)
      }
      return (nil, 0, shipment.warnings)
    }
    return logisticsBreakdown(of: shipment, configuration: configuration, display: displayPricing)
  }

  private func acceptedLogisticsFacilityName(
    _ name: String?,
    fallback: String
  ) -> String {
    guard let name = name?.trimmingCharacters(in: .whitespacesAndNewlines),
      !name.isEmpty,
      name != "Unconfigured structure",
      name != "Unconfigured reactor",
      name != "Unnamed structure / station"
    else { return fallback }
    return name
  }

  private func makeOrBuyAnalysis(
    definition: BlueprintDefinition,
    requiredQuantity: Int64,
    context: IndustryPlanningContext,
    marketBook: PlannerPurchaseBook,
    systemIndexLookup: IndustrySystemIndexLookup,
    chainMemo: inout [MakeOrBuyChainKey: MakeOrBuyChainSupply?]
  ) async throws -> MaterialMakeOrBuyAnalysis? {
    guard requiredQuantity > 0,
      definition.activity.kind != .invention,
      let outputQuantity = definition.activity.products.first(where: {
        $0.typeID == definition.productTypeID
      })?.quantity,
      outputQuantity > 0
    else { return nil }

    let runs = Self.runsRequired(
      wantedQuantity: requiredQuantity,
      outputPerRun: outputQuantity
    )
    let producedQuantity = Self.saturatedMultiply(
      Int64(runs),
      outputQuantity
    )
    let mainHub = context.defaultPurchaseLocation
    let marketMatchesMainHub =
      mainHub.locationID == context.market.locationID
    let purchaseQuote = marketBook.quote(
      typeID: definition.productTypeID,
      quantity: requiredQuantity,
      scenario: .materialBuy
    )
    var warnings = purchaseQuote.warnings
    if !marketMatchesMainHub {
      warnings.append(
        DomainWarning(
          code: "make-or-buy.market-location-mismatch",
          message:
            "The market snapshot does not belong to the configured Main Hub.",
          severity: .blocking
        )
      )
    }

    let facility = try await makeOrBuyFacility(
      definition: definition,
      context: context
    )
    warnings.append(contentsOf: facility.warnings)

    let inputQuantities = try await makeOrBuyInputQuantities(
      definition: definition,
      runs: runs,
      context: context
    )
    var inputQuotes: [(typeID: Int64, quantity: Int64, quote: PriceQuote)] = []
    var buildMaterialCost = 0.0
    var buildMaterialCostComplete = true
    for input in inputQuantities {
      let quote = marketBook.quote(
        typeID: input.typeID,
        quantity: input.quantity,
        scenario: .materialBuy
      )
      inputQuotes.append((input.typeID, input.quantity, quote))
      warnings.append(contentsOf: quote.warnings)
      guard let total = quote.total,
        total.isFinite,
        total >= 0,
        (buildMaterialCost + total).isFinite
      else {
        buildMaterialCostComplete = false
        continue
      }
      buildMaterialCost += total
    }

    let installation = makeOrBuyInstallationCost(
      definition: definition,
      runs: runs,
      facility: facility,
      context: context,
      systemIndexLookup: systemIndexLookup
    )
    warnings.append(contentsOf: installation.warnings)

    let purchaseLogistics = try await purchaseLogisticsCost(
      purchaseBook: marketBook,
      configuration: context.productionBasis?.logistics,
      destinationName: facility.name,
      destinationLocationID: facility.locationID,
      cargo: [
        (
          definition.productTypeID,
          requiredQuantity,
          purchaseQuote.total
        )
      ],
      catalog: context.catalog
    )
    warnings.append(contentsOf: purchaseLogistics.warnings)
    // A product whose packaged unit does not fit the transport limit cannot be bought at the
    // Main Hub and moved to the facility; it must be built there.
    let purchaseIsTransportable = !purchaseLogistics.warnings.contains {
      LogisticsCostCalculator.manualTransferWarningCodes.contains($0.code)
    }
    if !purchaseIsTransportable {
      warnings.append(
        DomainWarning(
          code: "make-or-buy.purchase-not-transportable",
          format:
            "Buying at the Main Hub is not possible because the packaged item exceeds the transport limit to %@; it must be built at the production facility.",
          arguments: [facility.name],
          severity: .warning
        )
      )
    }

    let buildLogistics = try await purchaseLogisticsCost(
      purchaseBook: marketBook,
      configuration: context.productionBasis?.logistics,
      destinationName: facility.name,
      destinationLocationID: facility.locationID,
      cargo: inputQuotes.map { ($0.typeID, $0.quantity, $0.quote.total) },
      catalog: context.catalog
    )
    warnings.append(contentsOf: buildLogistics.warnings)

    let usesPlannerBlueprintBasis =
      context.automaticSupply || context.manualSupplyTypeIDs != nil
    let buildBlueprintCost =
      usesPlannerBlueprintBasis
      ? context.blueprintCostAllocations[definition.blueprintTypeID]?.amount : nil
    let purchaseTotal =
      marketMatchesMainHub && purchaseIsTransportable
      ? Self.acceptedCostTotal([
        purchaseQuote.total,
        purchaseLogistics.cost,
      ]) : nil
    var acceptedBuildMaterialCost =
      buildMaterialCostComplete ? buildMaterialCost : nil
    var buildInstallationCost = installation.cost
    var buildLogisticsCost = buildLogistics.cost
    var buildTotal =
      marketMatchesMainHub
      ? Self.acceptedCostTotal([
        acceptedBuildMaterialCost,
        installation.cost,
        buildLogistics.cost,
        buildBlueprintCost ?? 0,
      ]) : nil
    // The cheapest chain below this material (owner decision 30.10.2026). It
    // replaces the one-level build only when its summed shopping list, priced
    // as a whole, is actually cheaper or the one-level build is incomplete.
    var chainBuiltTypeIDs: [Int64] = []
    var chainBoughtTypeIDs = inputQuantities.map(\.typeID)
    var chainBlueprintCost = 0.0
    if marketMatchesMainHub, let ownInstallation = installation.cost {
      var chain = MakeOrBuyChainSupply.empty
      var chainComplete = true
      for input in inputQuantities {
        guard
          let supply = try await cheapestChainSupply(
            typeID: input.typeID,
            quantity: input.quantity,
            depth: 1,
            path: [definition.productTypeID],
            facilityName: facility.name,
            facilityLocationID: facility.locationID,
            context: context,
            marketBook: marketBook,
            systemIndexLookup: systemIndexLookup,
            memo: &chainMemo
          )
        else {
          chainComplete = false
          break
        }
        chain.add(supply)
      }
      if chainComplete, !chain.builtTypeIDs.isEmpty {
        let cargo = chain.purchases.map { typeID, quantity in
          (
            typeID: typeID,
            quantity: quantity,
            collateral: marketBook.quote(
              typeID: typeID,
              quantity: quantity,
              scenario: .materialBuy
            ).total
          )
        }
        let quotes = chain.purchases.map { typeID, quantity in
          marketBook.quote(
            typeID: typeID,
            quantity: quantity,
            scenario: .materialBuy
          )
        }
        let chainMaterial =
          quotes.allSatisfy(\.isComplete)
          ? Self.acceptedCostTotal(quotes.map(\.total)) : nil
        let chainLogistics = try await purchaseLogisticsCost(
          purchaseBook: marketBook,
          configuration: context.productionBasis?.logistics,
          destinationName: facility.name,
          destinationLocationID: facility.locationID,
          cargo: cargo,
          catalog: context.catalog
        )
        let chainInstallation = ownInstallation + chain.installation
        if let chainTotal = Self.acceptedCostTotal([
          chainMaterial, chainInstallation, chainLogistics.cost,
          (buildBlueprintCost ?? 0) + chain.blueprintCost,
        ]), buildTotal.map({ chainTotal < $0 }) ?? true {
          acceptedBuildMaterialCost = chainMaterial
          buildInstallationCost = chainInstallation
          buildLogisticsCost = chainLogistics.cost
          chainBlueprintCost = chain.blueprintCost
          buildTotal = chainTotal
          chainBuiltTypeIDs = chain.builtTypeIDs.sorted()
          chainBoughtTypeIDs = chain.purchases.keys.sorted()
          // The market gaps of bought intermediates no longer apply.
          let boughtGaps = Set(
            inputQuotes.flatMap { $0.quote.warnings.map(\.id) }
          )
          warnings.removeAll { boughtGaps.contains($0.id) }
        }
      }
    }
    let recommendation: MakeOrBuyRecommendation
    let savings: Double?
    if !purchaseIsTransportable {
      recommendation = .produce
      savings = nil
    } else if let purchaseTotal, let buildTotal {
      if buildTotal <= purchaseTotal {
        recommendation = .produce
        savings = purchaseTotal - buildTotal
      } else {
        recommendation = .buy
        savings = buildTotal - purchaseTotal
      }
    } else {
      recommendation = .unavailable
      savings = nil
    }

    return MaterialMakeOrBuyAnalysis(
      requiredQuantity: requiredQuantity,
      productionRuns: runs,
      producedQuantity: producedQuantity,
      mainHub: mainHub,
      purchaseQuote: purchaseQuote,
      purchaseLogisticsCost: purchaseIsTransportable ? purchaseLogistics.cost : nil,
      purchaseTotalCost: purchaseTotal,
      buildMaterialCost: acceptedBuildMaterialCost,
      buildInstallationCost: buildInstallationCost,
      buildLogisticsCost: buildLogisticsCost,
      buildTotalCost: buildTotal,
      recommendation: recommendation,
      savings: savings,
      warnings: Self.deduplicatedWarnings(warnings),
      chainBuiltTypeIDs: chainBuiltTypeIDs,
      chainBoughtTypeIDs: chainBoughtTypeIDs,
      buildBlueprintCost:
        buildBlueprintCost == nil && chainBlueprintCost == 0
        ? nil : (buildBlueprintCost ?? 0) + chainBlueprintCost
    )
  }

  /// The cheaper complete supply of one chain node: buying it, including its
  /// unrounded transport share, or building it from its own cheapest inputs.
  /// Uses the Planner's quantity, facility, installation and blacklist rules.
  /// Quantities round per node, without job splits; bought materials are costed
  /// to the analysed material's facility.
  /// Replacement value of warehouse units the selected markets cannot fill:
  /// first the visible orders of both hubs; units they lack count at the unit
  /// cost of the cheapest production chain, unless building everything is even
  /// cheaper. `nil` keeps the value unavailable.
  private func stockReplacementQuote(
    typeID: Int64,
    quantity: Int64,
    book: PlannerPurchaseBook,
    context: IndustryPlanningContext,
    systemIndexLookup: IndustrySystemIndexLookup,
    memo: inout [MakeOrBuyChainKey: MakeOrBuyChainSupply?]
  ) async throws -> (quote: PriceQuote, source: MaterialReplacementValuationSource)? {
    guard quantity > 0 else { return nil }
    let combined = book.quote(
      typeID: typeID,
      quantity: quantity,
      scenario: .materialBuy
    )
    if combined.isComplete { return (combined, .combinedHubs) }
    guard
      let definition = try await context.catalog.productionDefinition(
        productTypeID: typeID
      )
    else { return nil }
    let facility = try await makeOrBuyFacility(
      definition: definition,
      context: context
    )
    guard
      let chain = try await cheapestChainSupply(
        typeID: typeID,
        quantity: quantity,
        depth: 0,
        path: [],
        facilityName: facility.name,
        facilityLocationID: facility.locationID,
        context: context,
        marketBook: book,
        systemIndexLookup: systemIndexLookup,
        memo: &memo
      )
    else { return nil }
    let visible = book.visibleFill(typeID: typeID, quantity: quantity)
    let unitBuildCost = chain.comparisonCost / Double(quantity)
    let total = min(
      chain.comparisonCost,
      visible.total + Double(quantity - visible.filled) * unitBuildCost
    )
    guard total.isFinite, total >= 0 else { return nil }
    return (
      PriceQuote(
        id: UUID(),
        typeID: typeID,
        quantity: quantity,
        scenario: .materialBuy,
        total: total,
        weightedUnitPrice: total / Double(quantity),
        filledQuantity: quantity,
        capturedAt: combined.capturedAt,
        source: combined.source,
        warnings: []
      ),
      .productionChain
    )
  }

  /// Unit value of the cheapest supply of a producible material, bought at
  /// either hub or built. `nil` when the material has no recipe or chain.
  private func cheapestStockSupply(
    typeID: Int64,
    quantity: Int64,
    book: PlannerPurchaseBook,
    context: IndustryPlanningContext,
    systemIndexLookup: IndustrySystemIndexLookup,
    memo: inout [MakeOrBuyChainKey: MakeOrBuyChainSupply?]
  ) async throws -> (unitValue: Double, source: MaterialReplacementValuationSource)? {
    guard quantity > 0,
      let definition = try await context.catalog.productionDefinition(
        productTypeID: typeID
      )
    else { return nil }
    let facility = try await makeOrBuyFacility(
      definition: definition,
      context: context
    )
    guard
      let chain = try await cheapestChainSupply(
        typeID: typeID,
        quantity: quantity,
        depth: 0,
        path: [],
        facilityName: facility.name,
        facilityLocationID: facility.locationID,
        context: context,
        marketBook: book,
        systemIndexLookup: systemIndexLookup,
        memo: &memo
      )
    else { return nil }
    let unitValue = chain.comparisonCost / Double(quantity)
    guard unitValue.isFinite, unitValue >= 0 else { return nil }
    return (unitValue, chain.builtTypeIDs.isEmpty ? .combinedHubs : .productionChain)
  }

  private func cheapestChainSupply(
    typeID: Int64,
    quantity: Int64,
    depth: Int,
    path: Set<Int64>,
    facilityName: String,
    facilityLocationID: Int64?,
    context: IndustryPlanningContext,
    marketBook: PlannerPurchaseBook,
    systemIndexLookup: IndustrySystemIndexLookup,
    memo: inout [MakeOrBuyChainKey: MakeOrBuyChainSupply?]
  ) async throws -> MakeOrBuyChainSupply? {
    let key = MakeOrBuyChainKey(
      typeID: typeID,
      quantity: quantity,
      facilityLocationID: facilityLocationID
    )
    if let cached = memo[key] { return cached }
    try Task.checkCancellation()

    var bought: MakeOrBuyChainSupply?
    let quote = marketBook.quote(
      typeID: typeID,
      quantity: quantity,
      scenario: .materialBuy
    )
    if quote.isComplete, let total = quote.total, total.isFinite, total >= 0 {
      bought = MakeOrBuyChainSupply(
        comparisonCost: total
          + (try await unroundedChainLogistics(
            purchaseBook: marketBook,
            typeID: typeID,
            quantity: quantity,
            collateral: total,
            facilityName: facilityName,
            facilityLocationID: facilityLocationID,
            context: context
          )),
        installation: 0,
        purchases: [typeID: quantity],
        builtTypeIDs: []
      )
    }

    var built: MakeOrBuyChainSupply?
    if depth <= ManufacturingOpportunityAnalyzer.ComponentCostResolver.maximumDepth,
      !path.contains(typeID),
      let definition = try await context.catalog.productionDefinition(
        productTypeID: typeID
      ),
      definition.activity.kind != .invention,
      let output = definition.activity.products.first(where: {
        $0.typeID == typeID
      })?.quantity,
      output > 0
    {
      let classification = try await context.catalog.industryClassification(
        productTypeID: typeID
      )
      let name = try await context.catalog.typeName(id: typeID)
      let blocked =
        context.productionBasis?.blacklist.blocks(
          typeName: name ?? "Type \(typeID)",
          classification: classification
        ) ?? false
      if !blocked {
        let runs = Self.runsRequired(
          wantedQuantity: quantity,
          outputPerRun: output
        )
        let nodeFacility = try await makeOrBuyFacility(
          definition: definition,
          context: context
        )
        let nodeInstallation = makeOrBuyInstallationCost(
          definition: definition,
          runs: runs,
          facility: nodeFacility,
          context: context,
          systemIndexLookup: systemIndexLookup
        )
        if let installationCost = nodeInstallation.cost {
          let nodeBlueprintCost =
            context.automaticSupply || context.manualSupplyTypeIDs != nil
            ? context.blueprintCostAllocations[definition.blueprintTypeID]?.amount
              ?? 0 : 0
          var supply = MakeOrBuyChainSupply.empty
          supply.comparisonCost = installationCost + nodeBlueprintCost
          supply.installation = installationCost
          supply.blueprintCost = nodeBlueprintCost
          supply.builtTypeIDs = [typeID]
          var complete = true
          var childPath = path
          childPath.insert(typeID)
          for input in try await makeOrBuyInputQuantities(
            definition: definition,
            runs: runs,
            context: context
          ) {
            guard
              let child = try await cheapestChainSupply(
                typeID: input.typeID,
                quantity: input.quantity,
                depth: depth + 1,
                path: childPath,
                facilityName: facilityName,
                facilityLocationID: facilityLocationID,
                context: context,
                marketBook: marketBook,
                systemIndexLookup: systemIndexLookup,
                memo: &memo
              )
            else {
              complete = false
              break
            }
            supply.add(child)
          }
          if complete { built = supply }
        }
      }
    }

    let result: MakeOrBuyChainSupply?
    switch (bought, built) {
    case (let bought?, let built?):
      result = built.comparisonCost < bought.comparisonCost ? built : bought
    case (let bought?, nil): result = bought
    case (nil, let built?): result = built
    case (nil, nil): result = nil
    }
    memo[key] = .some(result)
    return result
  }

  /// Values the direct materials of each manufactured Blueprint in `plan` for
  /// the BPC Contract comparison. A material counts at its cheaper complete
  /// supply per unit, delivered to the facility: bought or built along the
  /// cheapest chain. Otherwise it counts at its market price, or stays unknown.
  public func blueprintMaterialValuations(
    plan: IndustryPlanSnapshot,
    context: IndustryPlanningContext
  ) async throws -> [Int64: BlueprintMaterialValuation] {
    let book = PreparedMarketOrderBook(snapshot: context.market)
    let materials = Dictionary(
      plan.materials.map { ($0.typeID, $0) },
      uniquingKeysWith: { current, _ in current }
    )
    func unitValue(typeID: Int64, quantity: Int64) -> Double? {
      if let analysis = materials[typeID]?.makeOrBuyAnalysis,
        analysis.requiredQuantity > 0,
        let total = [analysis.purchaseTotalCost, analysis.buildTotalCost]
          .compactMap({ $0 }).min()
      {
        return total / Double(analysis.requiredQuantity)
      }
      let quote = book.quote(
        typeID: typeID,
        quantity: max(1, quantity),
        scenario: .materialBuy
      )
      return quote.isComplete ? quote.weightedUnitPrice : nil
    }
    var runsByBlueprint: [Int64: (productTypeID: Int64, runs: Int)] = [:]
    for node in plan.nodes
    where node.action == .produce && node.activity == .manufacturing {
      guard let blueprintTypeID = node.blueprintTypeID else { continue }
      let runs = runsByBlueprint[blueprintTypeID]?.runs ?? 0
      runsByBlueprint[blueprintTypeID] = (node.typeID, runs + max(0, node.runs ?? 0))
    }
    var result: [Int64: BlueprintMaterialValuation] = [:]
    for (blueprintTypeID, entry) in runsByBlueprint {
      guard
        let definition = try await context.catalog.productionDefinition(
          productTypeID: entry.productTypeID
        ), definition.activity.kind == .manufacturing
      else { continue }
      let classification = try await context.catalog.industryClassification(
        productTypeID: entry.productTypeID
      )
      let category = classification?.manufacturingCategory ?? .module
      result[blueprintTypeID] = BlueprintMaterialValuation(
        inputs: definition.activity.materials.map { material in
          BlueprintMaterialValuation.Input(
            typeID: material.typeID,
            quantityPerRun: material.quantity,
            unitValue: unitValue(
              typeID: material.typeID,
              quantity: Self.saturatedMultiply(
                Int64(max(1, entry.runs)),
                material.quantity
              )
            )
          )
        },
        facilityMultiplier:
          context.productionBasis?.selection(for: category)?.materialMultiplier
          ?? context.manufacturingProfile.effectiveMaterialMultiplier
      )
    }
    return result
  }

  private func unroundedChainLogistics(
    purchaseBook: PlannerPurchaseBook,
    typeID: Int64,
    quantity: Int64,
    collateral: Double,
    facilityName: String,
    facilityLocationID: Int64?,
    context: IndustryPlanningContext
  ) async throws -> Double {
    guard let configuration = context.productionBasis?.logistics,
      configuration.isEnabled,
      configuration.includeInboundMaterials
    else { return 0 }
    var shares: [(source: PlannerPurchaseBook.Source, quantity: Int64, collateral: Double)] = []
    if purchaseBook.sources.count == 1, let source = purchaseBook.sources.first {
      shares = [(source, quantity, collateral)]
    } else {
      for allocation in purchaseBook.allocations(typeID: typeID, quantity: quantity) {
        if let source = purchaseBook.sources.first(where: {
          $0.location == allocation.location
        }) {
          shares.append((source, allocation.quantity, allocation.total))
        }
      }
    }
    var charge = 0.0
    for share in shares {
      if let originID = share.source.location.locationID,
        originID == facilityLocationID
      {
        continue
      }
      guard let route = share.source.route else { continue }
      switch configuration.pricing(for: route) {
      case .contract(let pricing):
        charge += try await logisticsLegs(
          kind: .inboundMaterials,
          origin: share.source.location.name,
          destination: facilityName,
          cargo: [(typeID, share.quantity, share.collateral)],
          // Proportional share: no minimum price, rounding or rush per node.
          pricing: pricing.unitEstimate,
          catalog: context.catalog
        ).legs.reduce(0) { $0 + $1.unroundedCharge }
      case .selfJump(let tariff):
        // Full-load share of the own flights (owner decision 29.11.2026).
        if let volume = try await context.catalog.packagedVolumes(typeIDs: [typeID])[typeID],
          let unit = tariff.unitCharge(volume: volume)
        {
          charge += unit * Double(share.quantity)
        }
      case .unavailable:
        continue
      }
    }
    return charge.isFinite && charge >= 0 ? charge : 0
  }

  private func makeOrBuyInputQuantities(
    definition: BlueprintDefinition,
    runs: Int,
    context: IndustryPlanningContext
  ) async throws -> [(typeID: Int64, quantity: Int64)] {
    let isReaction = definition.activity.kind == .reaction
    let classification = try await context.catalog.industryClassification(
      productTypeID: definition.productTypeID
    )
    let category = classification?.manufacturingCategory ?? .module
    let facilitySelection =
      isReaction ? nil : context.productionBasis?.selection(for: category)
    let sourceME =
      context.automaticSupply || context.manualSupplyTypeIDs != nil
      ? context.productionEfficiencies[definition.productTypeID]?.materialEfficiency
      : nil
    let me =
      sourceME
      ?? context.productionBasis?.defaultIntermediateME
      ?? context.manufacturingProfile.defaultIntermediateME
    return definition.activity.materials.map { material in
      let rawRequired = Self.saturatedMultiply(Int64(runs), material.quantity)
      let required =
        isReaction
        ? Self.scaledReactionQuantity(
          rawRequired: rawRequired,
          runs: runs,
          multiplier: context.reactionProfile?.effectiveMaterialMultiplier ?? 1
        )
        : Self.manufacturingMaterialQuantity(
          baseQuantity: material.quantity,
          runs: runs,
          materialEfficiency: me,
          facilityMultiplier:
            facilitySelection?.materialMultiplier
            ?? context.manufacturingProfile.effectiveMaterialMultiplier
        )
      return (material.typeID, required)
    }
  }

  private func makeOrBuyFacility(
    definition: BlueprintDefinition,
    context: IndustryPlanningContext
  ) async throws -> MakeOrBuyFacility {
    if definition.activity.kind == .reaction {
      guard let reactionProfile = context.reactionProfile else {
        return MakeOrBuyFacility(
          name: context.productionBasis?.reactionSystem.solarSystemName
            ?? "Reaction facility",
          locationID: nil,
          systemID: context.productionBasis?.reactionSystem.solarSystemID,
          systemCostIndexOverride:
            context.productionBasis?.reactionSystem.costIndexOverride,
          materialMultiplier: nil,
          jobCostMultiplier: nil,
          facilityTaxRate: nil,
          needsReview: true,
          warnings: [
            DomainWarning(
              code: "make-or-buy.reaction-profile-required",
              message:
                "A verified reaction facility is required for the build comparison.",
              severity: .blocking
            )
          ]
        )
      }
      let selected = context.productionBasis?.structure(
        id: context.productionBasis?.reactionStructureID
      )
      let selectedSystem = selected.flatMap {
        context.productionBasis?.systemConfiguration(
          for: .reaction,
          structure: $0
        )
      }
      return MakeOrBuyFacility(
        name: reactionProfile.structureName,
        locationID: selected?.structureID,
        systemID: reactionProfile.solarSystemID,
        systemCostIndexOverride:
          selectedSystem?.costIndexOverride,
        materialMultiplier: reactionProfile.effectiveMaterialMultiplier,
        jobCostMultiplier: reactionProfile.effectiveJobCostMultiplier,
        facilityTaxRate:
          selected?.facilityTaxRate ?? reactionProfile.facilityTaxRate,
        needsReview: selected?.needsReview == true,
        warnings: selected?.needsReview == true
          ? [
            DomainWarning(
              code: "make-or-buy.facility-needs-review",
              message:
                "The configured reaction facility contains unresolved modifiers.",
              severity: .blocking
            )
          ] : []
      )
    }

    let classification = try await context.catalog.industryClassification(
      productTypeID: definition.productTypeID
    )
    let category = classification?.manufacturingCategory ?? .module
    let selection = context.productionBasis?.selection(for: category)
    let selected = selection.flatMap {
      context.productionBasis?.structure(id: $0.structureID)
    }
    let system = context.productionBasis?.manufacturingSystem(for: selected)
    let needsReview = selection?.needsReview == true
    return MakeOrBuyFacility(
      name:
        selection?.structureName
        ?? context.manufacturingProfile.structureName,
      locationID: selected?.structureID,
      systemID:
        system?.solarSystemID
        ?? selected?.solarSystemID
        ?? context.manufacturingProfile.solarSystemID,
      systemCostIndexOverride: system?.costIndexOverride,
      materialMultiplier:
        selection?.materialMultiplier
        ?? context.manufacturingProfile.effectiveMaterialMultiplier,
      jobCostMultiplier:
        selected?.jobCostMultiplier
        ?? context.manufacturingProfile.effectiveJobCostMultiplier,
      facilityTaxRate:
        selected?.facilityTaxRate
        ?? context.manufacturingProfile.facilityTaxRate,
      needsReview: needsReview,
      warnings: needsReview
        ? [
          DomainWarning(
            code: "make-or-buy.facility-needs-review",
            message:
              "The configured manufacturing facility contains unresolved modifiers.",
            severity: .blocking
          )
        ] : []
    )
  }

  private func makeOrBuyInstallationCost(
    definition: BlueprintDefinition,
    runs: Int,
    facility: MakeOrBuyFacility,
    context: IndustryPlanningContext,
    systemIndexLookup: IndustrySystemIndexLookup
  ) -> (cost: Double?, warnings: [DomainWarning]) {
    guard !facility.needsReview,
      let systemID = facility.systemID,
      let bonusMultiplier = facility.jobCostMultiplier,
      let facilityTax = facility.facilityTaxRate
    else { return (nil, facility.warnings) }
    guard
      let index = facility.systemCostIndexOverride
        ?? systemIndexLookup.costIndex(
          solarSystemID: systemID,
          activity: definition.activity.kind
        )
    else {
      return (
        nil,
        [
          DomainWarning(
            code: "make-or-buy.missing-system-index",
            message:
              "The system cost index required for the build comparison is unavailable.",
            severity: .blocking
          )
        ]
      )
    }
    var eiv = 0.0
    for material in definition.activity.materials {
      guard let adjusted = context.adjustedPrices[material.typeID]?.adjustedPrice,
        adjusted.isFinite,
        adjusted >= 0
      else {
        return (
          nil,
          [
            DomainWarning(
              code: "make-or-buy.missing-adjusted-price",
              message:
                "An adjusted price required for the build installation cost is unavailable.",
              severity: .blocking
            )
          ]
        )
      }
      eiv += adjusted * Double(material.quantity) * Double(runs)
      guard eiv.isFinite, eiv >= 0 else { return (nil, []) }
    }
    let scc =
      definition.activity.kind == .reaction
      ? IndustryRuleSet.current.reactionSCCRate
      : IndustryRuleSet.current.manufacturingSCCRate
    let alpha =
      (context.productionBasis?.cloneState
        ?? (definition.activity.kind == .reaction
          ? context.reactionProfile?.cloneState
          : context.manufacturingProfile.cloneState))
        == .alpha
      ? IndustryRuleSet.current.alphaSurchargeRate : 0
    let cost = eiv * ((index * bonusMultiplier) + facilityTax + scc + alpha)
    guard cost.isFinite, cost >= 0 else { return (nil, []) }
    return (cost, [])
  }

  /// Comparison logistics of a cargo as `purchaseBook` would buy it: per
  /// origin, each with its own leg. A Home Hub origin has no transport.
  private func purchaseLogisticsCost(
    purchaseBook: PlannerPurchaseBook,
    configuration: LogisticsConfiguration?,
    destinationName: String,
    destinationLocationID: Int64?,
    cargo: [(typeID: Int64, quantity: Int64, collateral: Double?)],
    catalog: any IndustryCatalogQuerying
  ) async throws -> (cost: Double?, warnings: [DomainWarning]) {
    var cargoBySource: [(
      source: PlannerPurchaseBook.Source,
      cargo: [(typeID: Int64, quantity: Int64, collateral: Double?)]
    )] = []
    if purchaseBook.sources.count == 1, let source = purchaseBook.sources.first {
      cargoBySource = [(source, cargo)]
    } else {
      cargoBySource = purchaseBook.sources.map { ($0, []) }
      for item in cargo {
        for allocation in purchaseBook.allocations(
          typeID: item.typeID,
          quantity: item.quantity
        ) {
          if let index = cargoBySource.firstIndex(where: {
            $0.source.location == allocation.location
          }) {
            cargoBySource[index].cargo.append(
              (item.typeID, allocation.quantity, allocation.total)
            )
          }
        }
      }
    }
    var total = 0.0
    var warnings: [DomainWarning] = []
    for entry in cargoBySource where !entry.cargo.isEmpty {
      guard let route = entry.source.route else { continue }
      let result = try await makeOrBuyLogisticsCost(
        configuration: configuration,
        origin: entry.source.location,
        route: route,
        destinationName: destinationName,
        destinationLocationID: destinationLocationID,
        cargo: entry.cargo,
        catalog: catalog
      )
      warnings.append(contentsOf: result.warnings)
      guard let cost = result.cost else { return (nil, warnings) }
      total += cost
    }
    return (total, warnings)
  }

  private func makeOrBuyLogisticsCost(
    configuration: LogisticsConfiguration?,
    origin: ProcurementLocation,
    route: PlannerPurchaseRoute = .hub(.mainToHome),
    destinationName: String,
    destinationLocationID: Int64?,
    cargo: [(typeID: Int64, quantity: Int64, collateral: Double?)],
    catalog: any IndustryCatalogQuerying
  ) async throws -> (cost: Double?, warnings: [DomainWarning]) {
    if let originID = origin.locationID,
      originID == destinationLocationID
    {
      return (0, [])
    }
    guard let configuration,
      configuration.isEnabled,
      configuration.includeInboundMaterials
    else {
      return (
        nil,
        [
          DomainWarning(
            code: "make-or-buy.logistics-unavailable",
            message:
              "Enable transport costs and purchases to the Home Hub in the logistics settings to compare build and purchase costs.",
            severity: .blocking
          )
        ]
      )
    }
    // A service route or the own Jump Freighter (owner decision 29.11.2026).
    let pricing = configuration.pricing(for: route)
    if case .unavailable(let warning) = pricing {
      return (nil, [warning])
    }
    let result = try await pricedShipment(
      kind: .inboundMaterials,
      origin: origin.name,
      destination: destinationName,
      cargo: cargo,
      pricing: pricing,
      catalog: catalog
    )
    guard !result.warnings.contains(where: { $0.severity == .blocking }) else {
      return (nil, result.warnings)
    }
    let total = result.total
    return total.isFinite && total >= 0
      ? (total, result.warnings)
      : (
        nil,
        result.warnings + [
          DomainWarning(
            code: "make-or-buy.invalid-logistics-cost",
            message: "The comparison logistics cost exceeded safe limits.",
            severity: .blocking
          )
        ]
      )
  }

  private static func acceptedCostTotal(_ values: [Double?]) -> Double? {
    guard values.allSatisfy({ $0?.isFinite == true && ($0 ?? -1) >= 0 }) else {
      return nil
    }
    let total = values.compactMap { $0 }.reduce(0, +)
    return total.isFinite && total >= 0 ? total : nil
  }

  private static func deduplicatedWarnings(
    _ warnings: [DomainWarning]
  ) -> [DomainWarning] {
    var seen = Set<String>()
    return warnings.filter { seen.insert($0.code + "|" + $0.message).inserted }
  }

  private func logisticsLegs(
    kind: LogisticsLegKind,
    origin: String,
    destination: String,
    cargo: [(typeID: Int64, quantity: Int64, collateral: Double?)],
    pricing: LogisticsContractPricing,
    catalog: any IndustryCatalogQuerying
  ) async throws -> (
    legs: [LogisticsCostLeg],
    warnings: [DomainWarning]
  ) {
    return LogisticsCostCalculator.calculateLegs(
      kind: kind,
      origin: origin,
      destination: destination,
      cargo: try await logisticsCargoItems(cargo: cargo, catalog: catalog),
      pricing: pricing
    )
  }

  /// Cargo lines with their packaged SDE volume and resolved name.
  private func logisticsCargoItems(
    cargo: [(typeID: Int64, quantity: Int64, collateral: Double?)],
    catalog: any IndustryCatalogQuerying
  ) async throws -> [LogisticsCargoItem] {
    let typeIDs = Set(cargo.map(\.typeID))
    async let packagedVolumes = catalog.packagedVolumes(typeIDs: typeIDs)
    async let typeNames = catalog.typeNames(ids: typeIDs)
    let metadata = try await (packagedVolumes, typeNames)
    return cargo.map { item in
      LogisticsCargoItem(
        typeID: item.typeID,
        quantity: item.quantity,
        collateral: item.collateral,
        packagedVolumePerUnit: metadata.0[item.typeID],
        name: metadata.1[item.typeID]
      )
    }
  }

  private func optimizeCompressedOreRefining(
    requirements: [Int64: Int64],
    directQuotes: [Int64: PriceQuote],
    context: IndustryPlanningContext,
    marketBook: PreparedMarketOrderBook,
    homeHub: ProcurementLocation
  ) async throws -> OreRefiningOptimizationResult? {
    guard !requirements.isEmpty,
      let basis = context.productionBasis
    else { return nil }
    guard basis.compressedOreRefining.isEnabled else {
      // Shipped minerals are bulky compared with compressed ore. Make the
      // disabled comparison visible whenever it could have changed the
      // inbound Main Hub → Home Hub cargo; the direct route stays unchanged.
      guard basis.logistics.isEnabled,
        basis.logistics.includeInboundMaterials,
        !context.defaultPurchaseLocation.representsSameLocation(as: homeHub),
        let options = try? await context.catalog.compressedOreOptions(
          producing: Set(requirements.keys)
        ),
        !options.isEmpty
      else { return nil }
      return OreRefiningOptimizationResult(
        purchases: [],
        coveredMinerals: [:],
        remainingDirectMinerals: requirements,
        warnings: [
          DomainWarning(
            code: "refining.comparison-disabled",
            message:
              "Compressed ore was not compared because the comparison is disabled in Data & Settings → Industry. Minerals are shipped directly from the Main Hub.",
            severity: .information
          )
        ]
      )
    }

    let options: [CompressedOreOption]
    do {
      options = try await context.catalog.compressedOreOptions(
        producing: Set(requirements.keys)
      )
    } catch {
      return OreRefiningOptimizationResult(
        purchases: [],
        coveredMinerals: [:],
        remainingDirectMinerals: requirements,
        warnings: [
          DomainWarning(
            code: "refining.sde-type-materials-unavailable",
            message:
              "Compressed-ore optimization requires an SDE catalog imported with typeMaterials. The direct mineral route was preserved.",
            severity: .warning
          )
        ]
      )
    }
    guard !options.isEmpty else {
      return OreRefiningOptimizationResult(
        purchases: [],
        coveredMinerals: [:],
        remainingDirectMinerals: requirements,
        warnings: [
          DomainWarning(
            code: "refining.no-compressed-ore-options",
            message:
              "No resolved compressed ore in the active SDE produces the required mineral purchases. The direct mineral route was preserved.",
            severity: .information
          )
        ]
      )
    }
    let outputTypeIDs = Set(
      options.flatMap { option in option.outputs.map(\.typeID) }
    )
    let outputTypeNames =
      (try? await context.catalog.typeNames(ids: outputTypeIDs)) ?? [:]
    let facilities = basis.structures.filter(\.isReprocessingCapable)
    guard !facilities.isEmpty else {
      return OreRefiningOptimizationResult(
        purchases: [],
        coveredMinerals: [:],
        remainingDirectMinerals: requirements,
        warnings: [
          DomainWarning(
            code: "refining.facility-not-configured",
            message:
              "Enable a resolved Reprocessing service, its ore rig or base yield, and a confirmed Reprocessing tax on at least one structure. The direct mineral route was preserved.",
            severity: .warning
          )
        ]
      )
    }
    guard !context.characterCapabilities.isEmpty else {
      return OreRefiningOptimizationResult(
        purchases: [],
        coveredMinerals: [:],
        remainingDirectMinerals: requirements,
        warnings: [
          DomainWarning(
            code: "refining.character-skills-unavailable",
            message:
              "No connected character skill snapshot is available for Reprocessing. The direct mineral route was preserved.",
            severity: .warning
          )
        ]
      )
    }
    let logistics = basis.logistics
    if !context.defaultPurchaseLocation.representsSameLocation(as: homeHub) {
      let mainToHomeIsPriced: Bool = {
        switch logistics.legPricing(for: .mainToHome) {
        case .contract, .selfJump: return true
        case .unavailable: return false
        }
      }()
      guard logistics.isEnabled, mainToHomeIsPriced else {
        return OreRefiningOptimizationResult(
          purchases: [],
          coveredMinerals: [:],
          remainingDirectMinerals: requirements,
          warnings: [
            DomainWarning(
              code: "refining.logistics-unavailable",
              message:
                "Compressed ore cannot be compared without a priced Main Hub → Home Hub transport in the logistics settings. The direct mineral route was preserved.",
              severity: .warning
            )
          ]
        )
      }
    }

    let directVolumes = try await context.catalog.packagedVolumes(
      typeIDs: Set(requirements.keys)
    )
    var remaining = requirements
    var purchases: [OreRefiningPurchase] = []
    var selectedOreTypeIDs = Set<Int64>()
    var selectedOreCargo: [LogisticsCargoItem] = []
    var warnings: [DomainWarning] = []
    var depthLimitedOreNames = Set<String>()
    // Direct purchases and compressed ore travel in the same courier
    // contracts. A proposal is therefore valued by the change of that combined
    // inbound cargo after contract splitting and rounding, not by a separately
    // rounded ore-only shipment. Purchases without a usable price or packaged
    // volume stay outside this comparison because they are shipped either way.
    var directUnitCargo: [Int64: (unitPrice: Double, volume: Double)] = [:]
    for typeID in requirements.keys {
      guard let unitPrice = directQuotes[typeID]?.weightedUnitPrice,
        unitPrice.isFinite, unitPrice >= 0,
        let volume = directVolumes[typeID], volume.isFinite, volume >= 0
      else { continue }
      directUnitCargo[typeID] = (unitPrice, volume)
    }
    func inboundCost(
      direct: [Int64: Int64],
      ore: [LogisticsCargoItem]
    ) -> Double? {
      let directCargo = direct.sorted { $0.key < $1.key }.compactMap {
        typeID, quantity -> LogisticsCargoItem? in
        guard quantity > 0, let unit = directUnitCargo[typeID] else {
          return nil
        }
        return LogisticsCargoItem(
          typeID: typeID,
          quantity: quantity,
          collateral: unit.unitPrice * Double(quantity),
          packagedVolumePerUnit: unit.volume
        )
      }
      return inboundTransportCost(
        cargo: directCargo + ore,
        origin: context.defaultPurchaseLocation,
        homeHub: homeHub,
        configuration: logistics
      )
    }
    let unresolvedOutputTypeIDs = outputTypeIDs.filter {
      outputTypeNames[$0] == nil
    }
    if !unresolvedOutputTypeIDs.isEmpty {
      warnings.append(
        DomainWarning(
          code: "refining.output-type-name-unresolved",
          message:
            "The active SDE did not resolve names for one or more factual Reprocessing outputs. Their Type IDs and quantities remain explicit.",
          severity: .warning
        )
      )
    }

    for _ in 0..<min(options.count, 64) {
      guard
        let currentInbound = inboundCost(
          direct: remaining,
          ore: selectedOreCargo
        )
      else { break }
      var best: OreRefiningProposal?
      for option in options where !selectedOreTypeIDs.contains(option.typeID) {
        guard let skillTypeID = option.reprocessingSkillTypeID else { continue }
        let relevantOutputs = option.outputs.filter {
          remaining[$0.typeID, default: 0] > 0
        }
        guard !relevantOutputs.isEmpty else { continue }
        for facility in facilities {
          guard
            let baseYield = facility.effectiveReprocessingYieldMultiplier(
              for: option.kind
            ), let taxRate = facility.effectiveReprocessingTaxRate,
            let character = bestReprocessingCharacter(
              capabilities: context.characterCapabilities,
              preferredCharacterID: facility.reprocessingCharacterID,
              implantsByCharacterID:
                facility.reprocessingImplantsByCharacterID,
              oreSkillTypeID: skillTypeID,
              baseYieldMultiplier: baseYield
            ),
            let yield = ReprocessingYieldCalculator.yieldMultiplier(
              baseYieldMultiplier: baseYield,
              reprocessingLevel: character.reprocessingLevel,
              reprocessingEfficiencyLevel:
                character.reprocessingEfficiencyLevel,
              oreProcessingLevel: character.oreProcessingLevel,
              implantYieldBonusPercent: (character.implant ?? .none).yieldBonusPercent
            )
          else { continue }
          for target in relevantOutputs {
            guard
              var batches = ReprocessingYieldCalculator.minimumBatches(
                requiredQuantity: remaining[target.typeID, default: 0],
                baseQuantity: target.quantity,
                yieldMultiplier: yield
              ),
              var quantity = Self.safeMultiply(
                batches,
                option.portionSize
              )
            else { continue }
            let targetBatches = batches
            var quote = marketBook.quote(
              typeID: option.typeID,
              quantity: quantity,
              scenario: .materialBuy
            )
            if quote.total == nil, option.portionSize > 0,
              quote.filledQuantity >= option.portionSize
            {
              // The Main Hub cannot fill the whole target with this ore. Buy
              // the complete batches it does offer and leave the rest to
              // other ores or the direct mineral route.
              batches = min(batches, quote.filledQuantity / option.portionSize)
              guard
                let limitedQuantity = Self.safeMultiply(
                  batches,
                  option.portionSize
                )
              else { continue }
              quantity = limitedQuantity
              quote = marketBook.quote(
                typeID: option.typeID,
                quantity: quantity,
                scenario: .materialBuy
              )
            }
            guard let purchaseCost = quote.total else { continue }
            var produced: [ReprocessingMaterialOutput] = []
            var covered: [Int64: Int64] = [:]
            var feeBase = 0.0
            var complete = true
            for output in option.outputs {
              guard
                let amount = ReprocessingYieldCalculator.outputQuantity(
                  baseQuantity: output.quantity,
                  batches: batches,
                  yieldMultiplier: yield
                )
              else {
                complete = false
                break
              }
              let coveredAmount = min(
                amount,
                remaining[output.typeID, default: 0]
              )
              produced.append(
                ReprocessingMaterialOutput(
                  typeID: output.typeID,
                  quantity: amount,
                  name: outputTypeNames[output.typeID],
                  usedInPlan: coveredAmount,
                  surplusToWarehouse: amount - coveredAmount
                )
              )
              if coveredAmount > 0 { covered[output.typeID] = coveredAmount }
              guard
                let adjusted = context.adjustedPrices[output.typeID]?
                  .adjustedPrice,
                adjusted.isFinite, adjusted >= 0
              else {
                complete = false
                break
              }
              feeBase += adjusted * Double(amount)
            }
            guard complete, !covered.isEmpty,
              feeBase.isFinite, feeBase >= 0
            else { continue }
            let refiningFee = feeBase * taxRate
            guard refiningFee.isFinite, refiningFee >= 0 else { continue }
            var avoidedPurchaseCost = 0.0
            var proposedDirect = remaining
            for (mineralTypeID, amount) in covered {
              guard let unit = directUnitCargo[mineralTypeID] else {
                complete = false
                break
              }
              avoidedPurchaseCost += unit.unitPrice * Double(amount)
              proposedDirect[mineralTypeID] = max(
                0,
                proposedDirect[mineralTypeID, default: 0] - amount
              )
            }
            guard complete else { continue }
            let oreCargo = LogisticsCargoItem(
              typeID: option.typeID,
              quantity: quantity,
              collateral: purchaseCost,
              packagedVolumePerUnit: option.packagedVolume
            )
            guard
              let proposedInbound = inboundCost(
                direct: proposedDirect,
                ore: selectedOreCargo + [oreCargo]
              )
            else { continue }
            let estimatedSavings =
              avoidedPurchaseCost + currentInbound - proposedInbound
              - purchaseCost - refiningFee
            guard estimatedSavings.isFinite, estimatedSavings > 0 else {
              continue
            }
            let proposal = OreRefiningProposal(
              purchase: OreRefiningPurchase(
                oreTypeID: option.typeID,
                oreName: option.name,
                quantity: quantity,
                batches: batches,
                purchaseQuote: quote,
                outputs: produced,
                yieldMultiplier: yield,
                facility: OreRefiningFacilitySelection(
                  structureID: facility.id,
                  structureName: facility.displayName,
                  solarSystemID: facility.solarSystemID,
                  solarSystemName: facility.solarSystemName,
                  baseYieldMultiplier: baseYield,
                  taxRate: taxRate
                ),
                character: character,
                refiningFee: refiningFee
              ),
              covered: covered,
              cargo: oreCargo,
              estimatedSavings: estimatedSavings,
              isDepthLimited: batches < targetBatches
            )
            if isBetterRefiningProposal(proposal, than: best) {
              best = proposal
            }
          }
        }
      }
      guard let best else { break }
      purchases.append(best.purchase)
      selectedOreTypeIDs.insert(best.purchase.oreTypeID)
      selectedOreCargo.append(best.cargo)
      if best.isDepthLimited {
        depthLimitedOreNames.insert(best.purchase.oreName)
      }
      for (typeID, amount) in best.covered {
        remaining[typeID] = max(0, remaining[typeID, default: 0] - amount)
      }
    }

    guard !purchases.isEmpty else {
      warnings.append(
        DomainWarning(
          code: "refining.no-cheaper-compressed-ore",
          message:
            "Complete Main Hub ore purchase, transport and Reprocessing fees were not cheaper than the direct mineral route. The direct mineral route was preserved.",
          severity: .information
        )
      )
      return OreRefiningOptimizationResult(
        purchases: [],
        coveredMinerals: [:],
        remainingDirectMinerals: requirements,
        warnings: warnings
      )
    }
    let covered = requirements.reduce(into: [Int64: Int64]()) {
      result, entry in
      let amount = entry.value - remaining[entry.key, default: 0]
      if amount > 0 { result[entry.key] = amount }
    }
    if !depthLimitedOreNames.isEmpty {
      warnings.append(
        DomainWarning(
          code: "refining.ore-depth-limited",
          format:
            "The Main Hub order book could not fill the full ore quantity for %@. The available ore was used and the remaining minerals are covered by other ore or the direct mineral route.",
          arguments: [depthLimitedOreNames.sorted().joined(separator: ", ")],
          severity: .information
        )
      )
    }
    if purchases.contains(where: { $0.character.skillsState != .fresh }) {
      warnings.append(
        DomainWarning(
          code: "refining.character-skills-not-fresh",
          message:
            "At least one selected Reprocessing character uses a retained partial or stale skill snapshot. The state remains visible in the Refining breakdown.",
          severity: .warning
        )
      )
    }
    return OreRefiningOptimizationResult(
      purchases: purchases,
      coveredMinerals: covered,
      remainingDirectMinerals: remaining.filter { $0.value > 0 },
      warnings: warnings
    )
  }

  private func bestReprocessingCharacter(
    capabilities: [CharacterCapabilitySnapshot],
    preferredCharacterID: Int64?,
    implantsByCharacterID: [Int64: OreRefiningImplant]?,
    oreSkillTypeID: Int64,
    baseYieldMultiplier: Double
  ) -> OreRefiningCharacterSelection? {
    let acceptedStates: Set<DataFreshness> = [.fresh, .partial, .stale]
    let candidates = capabilities.compactMap {
      capability -> (
        OreRefiningCharacterSelection, Double
      )? in
      if let preferredCharacterID,
        capability.character.id != preferredCharacterID
      {
        return nil
      }
      guard acceptedStates.contains(capability.skills.state),
        let skills = capability.skills.value
      else { return nil }
      let levels = Dictionary(
        uniqueKeysWithValues: skills.map { ($0.skillID, $0.activeLevel) }
      )
      let reprocessing = levels[
        ReprocessingYieldCalculator.reprocessingSkillTypeID,
        default: 0
      ]
      let efficiency = levels[
        ReprocessingYieldCalculator.reprocessingEfficiencySkillTypeID,
        default: 0
      ]
      let ore = levels[oreSkillTypeID, default: 0]
      let implant = implantsByCharacterID?[capability.character.id] ?? .none
      guard
        let yield = ReprocessingYieldCalculator.yieldMultiplier(
          baseYieldMultiplier: baseYieldMultiplier,
          reprocessingLevel: reprocessing,
          reprocessingEfficiencyLevel: efficiency,
          oreProcessingLevel: ore,
          implantYieldBonusPercent: implant.yieldBonusPercent
        )
      else { return nil }
      return (
        OreRefiningCharacterSelection(
          characterID: capability.character.id,
          characterName: capability.character.name,
          reprocessingLevel: reprocessing,
          reprocessingEfficiencyLevel: efficiency,
          oreProcessingLevel: ore,
          implant: implant,
          skillsState: capability.skills.state,
          skillsSource: capability.skills.source
        ),
        yield
      )
    }
    return candidates.sorted {
      if $0.1 != $1.1 { return $0.1 > $1.1 }
      if $0.0.skillsState != $1.0.skillsState {
        return refinementFreshnessRank($0.0.skillsState)
          > refinementFreshnessRank($1.0.skillsState)
      }
      if $0.0.characterName != $1.0.characterName {
        return $0.0.characterName.localizedCaseInsensitiveCompare(
          $1.0.characterName
        ) == .orderedAscending
      }
      return $0.0.characterID < $1.0.characterID
    }.first?.0
  }

  private func inboundTransportCost(
    cargo: [LogisticsCargoItem],
    origin: ProcurementLocation,
    homeHub: ProcurementLocation,
    configuration: LogisticsConfiguration
  ) -> Double? {
    if origin.representsSameLocation(as: homeHub) { return 0 }
    switch configuration.legPricing(for: .mainToHome) {
    case .contract(let pricing):
      let result = LogisticsCostCalculator.calculateLegs(
        kind: .inboundMaterials,
        origin: origin.name,
        destination: homeHub.name,
        cargo: cargo,
        pricing: pricing
      )
      guard !result.warnings.contains(where: { $0.severity == .blocking })
      else { return nil }
      return result.legs.reduce(0) { $0 + $1.roundedCharge }
    case .selfJump(let tariff):
      // Own flights for the combined cargo (owner decision 29.11.2026).
      let result = JumpFreighterLogisticsCalculator.calculate(tariff: tariff, cargo: cargo)
      switch result.status {
      case .notRequired: return 0
      case .calculated: return result.breakdown?.totalCost
      default: return nil
      }
    case .unavailable:
      return nil
    }
  }

  private func isBetterRefiningProposal(
    _ candidate: OreRefiningProposal,
    than current: OreRefiningProposal?
  ) -> Bool {
    guard let current else { return true }
    if candidate.estimatedSavings != current.estimatedSavings {
      return candidate.estimatedSavings > current.estimatedSavings
    }
    if candidate.purchase.oreTypeID != current.purchase.oreTypeID {
      return candidate.purchase.oreTypeID < current.purchase.oreTypeID
    }
    if candidate.purchase.facility.structureName
      != current.purchase.facility.structureName
    {
      return candidate.purchase.facility.structureName
        .localizedCaseInsensitiveCompare(
          current.purchase.facility.structureName
        ) == .orderedAscending
    }
    return candidate.purchase.character.characterID
      < current.purchase.character.characterID
  }

  private func refinementFreshnessRank(_ state: DataFreshness) -> Int {
    switch state {
    case .fresh: 3
    case .stale: 2
    case .partial: 1
    case .forbidden, .unavailable: 0
    }
  }

  private static func ceilingDivide(_ value: Int64, by divisor: Int64)
    -> Int64
  {
    guard value > 0, divisor > 0 else { return 0 }
    return 1 + (value - 1) / divisor
  }

  private static func safeMultiply(_ lhs: Int64, _ rhs: Int64) -> Int64? {
    let result = lhs.multipliedReportingOverflow(by: rhs)
    return result.overflow ? nil : result.partialValue
  }

  public static func manufacturingMaterialQuantity(
    baseQuantity: Int64,
    runs: Int,
    materialEfficiency: Int,
    facilityMultiplier: Double
  ) -> Int64 {
    guard baseQuantity > 0, runs > 0 else { return 0 }
    let value =
      Double(baseQuantity) * Double(runs)
      * (1 - Double(materialEfficiency) / 100)
      * facilityMultiplier
    guard value.isFinite, value > 0 else {
      return value > 0 ? Int64.max : Int64(runs)
    }
    let rounded = ceil(value)
    guard rounded < Double(Int64.max) else { return Int64.max }
    return max(Int64(runs), Int64(rounded))
  }

  public static func runsRequired(
    wantedQuantity: Int,
    outputPerRun: Int64
  ) -> Int {
    guard wantedQuantity > 0, outputPerRun > 0 else { return 0 }
    let wanted = Int64(wantedQuantity)
    let completeRuns = wanted / outputPerRun
    let remainderRun = wanted % outputPerRun == 0 ? 0 : 1
    return Int(completeRuns + Int64(remainderRun))
  }

  private static func runsRequired(
    wantedQuantity: Int64,
    outputPerRun: Int64
  ) -> Int {
    guard wantedQuantity > 0, outputPerRun > 0 else { return 0 }
    let completeRuns = wantedQuantity / outputPerRun
    let extraRun: Int64 = wantedQuantity % outputPerRun == 0 ? 0 : 1
    let (runs, overflow) = completeRuns.addingReportingOverflow(extraRun)
    guard !overflow, runs < Int64(Int.max) else { return Int.max }
    return Int(runs)
  }

  private static func scaledReactionQuantity(
    rawRequired: Int64,
    runs: Int,
    multiplier: Double
  ) -> Int64 {
    guard rawRequired > 0, runs > 0 else { return 0 }
    let value = Double(rawRequired) * multiplier
    guard value.isFinite, value > 0 else {
      return value > 0 ? Int64.max : Int64(runs)
    }
    let rounded = ceil(value)
    guard rounded < Double(Int64.max) else { return Int64.max }
    return max(Int64(runs), Int64(rounded))
  }

  private static func saturatedAdd(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    let (result, overflow) = lhs.addingReportingOverflow(rhs)
    return overflow ? (rhs >= 0 ? Int64.max : Int64.min) : result
  }

  private static func saturatedMultiply(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    let (result, overflow) = lhs.multipliedReportingOverflow(by: rhs)
    if !overflow { return result }
    return (lhs >= 0) == (rhs >= 0) ? Int64.max : Int64.min
  }

  /// Builds the job graph of the elapsed-time schedule.
  ///
  /// The production entries are the installed (already split) jobs. Inputs
  /// are consumed at job start, and a producer's output is shared
  /// proportionally by its consumers: a job that completes the fraction `f`
  /// of its product's runs waits for the producer jobs up to fraction `f` of
  /// the producer's runs. Production of different products therefore overlaps as soon as the
  /// first batches are finished. Science jobs run in their listed order, and
  /// every piece of a supplied manufacturing job waits for all of them.
  static func scheduleGraph(
    production: [ProductionScheduleEntry],
    supplyPlans: [BlueprintSupplyPlan],
    blueprintNames: [Int64: String?],
    scienceProfile: (BlueprintScienceJob) -> IndustryJobTimeProfile? = { _ in nil },
    scienceCharacterIDs: (BlueprintScienceJob) -> Set<Int64>? = { _ in nil }
  ) -> ScheduleGraph {
    var scienceIndices: [BlueprintScienceJob: Int] = [:]
    var scienceJobs: [(job: BlueprintScienceJob, blueprintTypeID: Int64)] = []
    var scienceDependencies: [Int: Set<Int>] = [:]
    var lastScienceBySupplyJobID: [UUID: Int] = [:]
    let orderedPlans = supplyPlans.sorted { $0.id.uuidString < $1.id.uuidString }
    for plan in orderedPlans {
      var previous: Int?
      for job in plan.scienceJobs {
        let index: Int
        if let existing = scienceIndices[job] {
          index = existing
        } else {
          index = scienceJobs.count
          scienceIndices[job] = index
          scienceJobs.append((job, plan.blueprintTypeID))
        }
        if let previous, previous != index {
          scienceDependencies[index, default: []].insert(previous)
        }
        previous = index
      }
      if let previous {
        for manufacturingJob in plan.manufacturingJobs {
          lastScienceBySupplyJobID[manufacturingJob.id] = previous
        }
      }
    }
    var jobs: [IndustryScheduledJob] = []
    var pieces: [ScheduleGraph.Piece] = []
    for (index, science) in scienceJobs.enumerated() {
      jobs.append(
        IndustryScheduledJob(
          activity: science.job.slotActivity,
          durationSeconds: science.job.durationSeconds(profile: scienceProfile(science.job)) ?? 0,
          dependencies: Array(scienceDependencies[index] ?? []).sorted(),
          allowedCharacterIDs: scienceCharacterIDs(science.job)
        )
      )
      pieces.append(
        ScheduleGraph.Piece(
          typeID: science.blueprintTypeID,
          name: blueprintNames[science.blueprintTypeID] ?? nil,
          runs: science.job.scheduledRuns,
          piece: 1,
          pieceCount: 1
        )
      )
    }
    // The entries are the installed jobs (already split). All jobs of one
    // product form its supply in entry order; cumulative runs give each job
    // its share for the proportional dependencies.
    var jobsByProduct: [Int64: [Int]] = [:]
    for (index, entry) in production.enumerated() {
      jobsByProduct[entry.productTypeID, default: []].append(index)
    }
    var cumulativeShare: [Int64] = Array(repeating: 0, count: production.count)
    var productRuns: [Int64: Int64] = [:]
    for (typeID, indices) in jobsByProduct {
      var total: Int64 = 0
      for index in indices {
        total = total.addingReportingOverflow(Int64(max(0, production[index].runs)))
          .partialValue
        cumulativeShare[index] = total
      }
      productRuns[typeID] = max(1, total)
    }
    let offset = jobs.count
    for (index, entry) in production.enumerated() {
      var dependencies: Set<Int> = []
      let consumedRuns = cumulativeShare[index]
      let consumerTotal = productRuns[entry.productTypeID] ?? 1
      for input in entry.materialTypeIDs.sorted()
      where input != entry.productTypeID {
        guard let producerJobs = jobsByProduct[input],
          let producerTotal = productRuns[input]
        else { continue }
        // First producer job whose cumulative share covers this job's share.
        let needed =
          producerJobs.firstIndex {
            cumulativeShare[$0].multipliedReportingOverflow(by: consumerTotal)
              .partialValue
              >= consumedRuns.multipliedReportingOverflow(by: producerTotal)
                .partialValue
          } ?? (producerJobs.count - 1)
        for producer in producerJobs[0...max(0, needed)] {
          dependencies.insert(offset + producer)
        }
      }
      if let supplyJobID = entry.blueprintSupplyJobID,
        let science = lastScienceBySupplyJobID[supplyJobID]
      {
        dependencies.insert(science)
      }
      jobs.append(
        IndustryScheduledJob(
          activity: entry.activity,
          durationSeconds: entry.durationSeconds,
          dependencies: dependencies.sorted(),
          allowedCharacterIDs: entry.allowedCharacterIDs
        )
      )
      pieces.append(
        ScheduleGraph.Piece(
          typeID: entry.productTypeID,
          name: entry.name,
          runs: entry.runs,
          piece: entry.piece,
          pieceCount: entry.pieceCount
        )
      )
    }
    return ScheduleGraph(jobs: jobs, pieces: pieces)
  }

  public static func slotMakespan(
    durations: [Int64],
    slots: Int
  ) -> Int64 {
    guard !durations.isEmpty else { return 0 }
    // More configured account slots than jobs cannot shorten the schedule
    // further. Capping the working array at the job count keeps very large,
    // valid account-wide slot values cheap and deterministic.
    let effectiveSlots = min(max(1, slots), durations.count)
    var loads = Array(repeating: Int64(0), count: effectiveSlots)
    for duration in durations.map({ max(0, $0) }).sorted(by: >) {
      let target =
        loads.indices.min {
          if loads[$0] == loads[$1] { return $0 < $1 }
          return loads[$0] < loads[$1]
        } ?? 0
      let (sum, overflow) = loads[target].addingReportingOverflow(duration)
      loads[target] = overflow ? Int64.max : sum
    }
    return loads.max() ?? 0
  }

  private func collectMarketTypes(
    typeID: Int64,
    catalog: any IndustryCatalogQuerying,
    path: [Int64],
    visited: inout Set<Int64>,
    result: inout Set<Int64>
  ) async throws {
    guard !path.contains(typeID) else {
      throw IndustryPlannerError.cycle(path + [typeID])
    }
    guard visited.insert(typeID).inserted else { return }
    result.insert(typeID)
    guard
      let definition = try await catalog.productionDefinition(
        productTypeID: typeID
      )
    else { return }
    for material in definition.activity.materials {
      result.insert(material.typeID)
      try await collectMarketTypes(
        typeID: material.typeID,
        catalog: catalog,
        path: path + [typeID],
        visited: &visited,
        result: &result
      )
    }
  }

  private static func addingCosts(
    _ base: Double?,
    _ additional: Double?
  ) -> Double? {
    guard let base, let additional,
      base.isFinite, additional.isFinite,
      base >= 0, additional >= 0
    else { return nil }
    let total = base + additional
    return total.isFinite && total >= 0 ? total : nil
  }
}

struct ScheduleGraph: Sendable {
  struct Piece: Sendable {
    let typeID: Int64?
    let name: String?
    let runs: Int
    let piece: Int
    let pieceCount: Int
  }

  let jobs: [IndustryScheduledJob]
  let pieces: [Piece]
}

struct ProductionScheduleEntry: Sendable {
  let productTypeID: Int64
  let name: String?
  let runs: Int
  var piece: Int = 1
  var pieceCount: Int = 1
  let materialTypeIDs: Set<Int64>
  let blueprintSupplyJobID: UUID?
  let activity: IndustrySlotActivity
  let durationSeconds: Int64
  var allowedCharacterIDs: Set<Int64>? = nil
}

extension BlueprintScienceJob {
  var facilityActivity: IndustryActivitySystem {
    switch self {
    case .copying: .copying
    case .research(let value):
      value.activity == .materialEfficiency ? .materialResearch : .timeResearch
    case .invention: .invention
    }
  }

  /// The duration with the skills and implants of the chosen character.
  func durationSeconds(profile: IndustryJobTimeProfile?) -> Int64? {
    guard let durationSeconds, let profile else { return durationSeconds }
    let kind: BlueprintActivityDefinition.Kind =
      switch self {
      case .copying: .copying
      case .research(let value): value.activity == .materialEfficiency ? .materialResearch : .timeResearch
      case .invention: .invention
      }
    let scaled = Double(durationSeconds) * profile.multiplier(for: kind)
    guard scaled.isFinite, scaled < Double(Int64.max) else { return Int64.max }
    return max(0, Int64(scaled.rounded(.up)))
  }

  var durationSeconds: Int64? {
    switch self {
    case .copying(let value): value.durationSeconds
    case .research(let value): value.durationSeconds
    case .invention(let value): value.durationSeconds
    }
  }

  /// Runs shown in the schedule: copies × runs, research levels, attempts.
  var scheduledRuns: Int {
    switch self {
    case .copying(let value): value.totalLicensedRuns
    case .research(let value): max(0, value.targetLevel - value.currentLevel)
    case .invention(let value): value.confidenceInputBPCRuns
    }
  }

  var slotActivity: IndustrySlotActivity {
    switch self {
    case .copying: .copying
    case .research: .research
    case .invention: .invention
    }
  }
}

private struct JobDefinition: Sendable {
  let definition: BlueprintDefinition
  let runs: Int
  let me: Int
  let te: Int
  let isTopLevel: Bool
  let facilitySelection: ProductionFacilitySelection?
  let selectedStructure: ConfiguredIndustryStructure?
  let blueprintSupplyJobID: UUID?
  let blueprintSource: BlueprintSourceReference?
  /// 1-based piece of the split job and the number of pieces.
  let piece: Int
  let pieceCount: Int

  init(
    definition: BlueprintDefinition,
    runs: Int,
    me: Int,
    te: Int,
    isTopLevel: Bool,
    facilitySelection: ProductionFacilitySelection?,
    selectedStructure: ConfiguredIndustryStructure?,
    blueprintSupplyJobID: UUID? = nil,
    blueprintSource: BlueprintSourceReference? = nil,
    piece: Int = 1,
    pieceCount: Int = 1
  ) {
    self.definition = definition
    self.runs = runs
    self.me = me
    self.te = te
    self.isTopLevel = isTopLevel
    self.facilitySelection = facilitySelection
    self.selectedStructure = selectedStructure
    self.blueprintSupplyJobID = blueprintSupplyJobID
    self.blueprintSource = blueprintSource
    self.piece = piece
    self.pieceCount = pieceCount
  }

  var slotActivity: IndustrySlotActivity {
    definition.activity.kind == .reaction ? .reaction : .manufacturing
  }

  func withRuns(_ runs: Int, piece: Int, pieceCount: Int) -> JobDefinition {
    JobDefinition(
      definition: definition,
      runs: runs,
      me: me,
      te: te,
      isTopLevel: isTopLevel,
      facilitySelection: facilitySelection,
      selectedStructure: selectedStructure,
      blueprintSupplyJobID: blueprintSupplyJobID,
      blueprintSource: blueprintSource,
      piece: piece,
      pieceCount: pieceCount
    )
  }
}

private struct MakeOrBuyFacility: Sendable {
  let name: String
  let locationID: Int64?
  let systemID: Int64?
  let systemCostIndexOverride: Double?
  let materialMultiplier: Double?
  let jobCostMultiplier: Double?
  let facilityTaxRate: Double?
  let needsReview: Bool
  let warnings: [DomainWarning]
}

private struct BlueprintJobSlice: Sendable {
  let supplyJobID: UUID?
  let source: BlueprintSourceReference?
  let runs: Int
  let me: Int
  let te: Int

  static func fallback(runs: Int, me: Int, te: Int) -> BlueprintJobSlice {
    BlueprintJobSlice(
      supplyJobID: nil,
      source: nil,
      runs: max(0, runs),
      me: me,
      te: te
    )
  }
}

private struct PendingBlueprintJob: Sendable {
  let job: BlueprintManufacturingJob
  var remainingRuns: Int
}

private struct IndustrySystemIndexLookup: Sendable {
  private struct Key: Hashable, Sendable {
    let solarSystemID: Int64
    let activity: BlueprintActivityDefinition.Kind
  }

  private let values: [Key: Double]

  init(indices: [IndustrySystemIndex]) {
    var indexed: [Key: Double] = [:]
    indexed.reserveCapacity(indices.count)
    for index in indices {
      let key = Key(
        solarSystemID: index.solarSystemID,
        activity: index.activity
      )
      if indexed[key] == nil {
        indexed[key] = index.costIndex
      }
    }
    values = indexed
  }

  func costIndex(
    solarSystemID: Int64,
    activity: BlueprintActivityDefinition.Kind
  ) -> Double? {
    values[Key(solarSystemID: solarSystemID, activity: activity)]
  }
}

private struct BuildState: Sendable {
  var stock: [Int64: Int64]
  var required: [Int64: Int64] = [:]
  var stockUsed: [Int64: Int64] = [:]
  var toBuy: [Int64: Int64] = [:]
  var toProduce: [Int64: Int64] = [:]
  var procurement: [Int64: MaterialProcurementPreference] = [:]
  var nodes: [PlanNode] = []
  var jobDefinitions: [JobDefinition] = []
  var warnings: [DomainWarning] = []
  var blacklistWarningTypeIDs: Set<Int64> = []
  var stockShortfallWarningTypeIDs: Set<Int64> = []
  var invalidProductionPreferenceTypeIDs: Set<Int64> = []
  var explanations: [ExplanationEdge] = []
  var blueprintSupplyTypeIDs: Set<Int64> = []
  var pendingBlueprintJobs: [Int64: [PendingBlueprintJob]] = [:]
  var blueprintJobCursors: [Int64: Int] = [:]

  mutating func installBlueprintSupplyPlans(
    _ plans: [Int64: BlueprintSupplyPlan]
  ) {
    blueprintSupplyTypeIDs = Set(plans.keys)
    pendingBlueprintJobs = plans.mapValues { plan in
      plan.manufacturingJobs.map {
        PendingBlueprintJob(job: $0, remainingRuns: max(0, $0.runs))
      }
    }
    warnings.append(contentsOf: plans.values.flatMap(\.warnings))
  }

  mutating func consumeBlueprintJobs(
    blueprintTypeID: Int64,
    blueprintName: String?,
    requiredRuns: Int,
    fallbackME: Int,
    fallbackTE: Int
  ) -> [BlueprintJobSlice] {
    guard blueprintSupplyTypeIDs.contains(blueprintTypeID) else {
      return [.fallback(runs: requiredRuns, me: fallbackME, te: fallbackTE)]
    }
    var remaining = max(0, requiredRuns)
    var slices: [BlueprintJobSlice] = []
    var jobs = pendingBlueprintJobs[blueprintTypeID, default: []]
    var cursor = blueprintJobCursors[blueprintTypeID, default: 0]
    while remaining > 0, cursor < jobs.count {
      let used = min(remaining, max(0, jobs[cursor].remainingRuns))
      if used > 0 {
        let job = jobs[cursor].job
        slices.append(
          BlueprintJobSlice(
            supplyJobID: job.id,
            source: job.allocation.source,
            runs: used,
            me: job.allocation.materialEfficiency,
            te: job.allocation.timeEfficiency
          )
        )
        jobs[cursor].remainingRuns -= used
        remaining -= used
      }
      if jobs[cursor].remainingRuns == 0 { cursor += 1 }
    }
    // A Blueprint original has unlimited runs: extra demand stays on the
    // same original instead of becoming a run shortfall.
    if remaining > 0,
      let original = jobs.last(where: { $0.job.allocation.source.isOriginal })?
        .job
    {
      slices.append(
        BlueprintJobSlice(
          supplyJobID: original.id,
          source: original.allocation.source,
          runs: remaining,
          me: original.allocation.materialEfficiency,
          te: original.allocation.timeEfficiency
        )
      )
      remaining = 0
    }
    pendingBlueprintJobs[blueprintTypeID] = jobs
    blueprintJobCursors[blueprintTypeID] = cursor
    if remaining > 0 {
      warnings.append(
        DomainWarning(
          code: "industry.blueprint-supply-insufficient-runs",
          format: IndustryWarningText.blueprintRunsShortFormat(missingRuns: remaining),
            arguments: [blueprintName
              ?? "an unresolved Blueprint (type ID \(blueprintTypeID))", "\(remaining)"],
          severity: .blocking
        )
      )
      slices.append(
        .fallback(runs: remaining, me: fallbackME, te: fallbackTE)
      )
    }
    return slices
  }
}

extension Sequence {
  fileprivate func asyncMap<T>(
    _ transform: (Element) async throws -> T
  ) async rethrows -> [T] {
    var values: [T] = []
    for element in self {
      values.append(try await transform(element))
    }
    return values
  }
}

private struct MakeOrBuyChainKey: Hashable {
  let typeID: Int64
  let quantity: Int64
  let facilityLocationID: Int64?
}

private struct MakeOrBuyChainSupply {
  var comparisonCost: Double
  var installation: Double
  var blueprintCost = 0.0
  var purchases: [Int64: Int64]
  var builtTypeIDs: Set<Int64>

  static let empty = MakeOrBuyChainSupply(
    comparisonCost: 0,
    installation: 0,
    purchases: [:],
    builtTypeIDs: []
  )

  mutating func add(_ other: MakeOrBuyChainSupply) {
    comparisonCost += other.comparisonCost
    installation += other.installation
    blueprintCost += other.blueprintCost
    builtTypeIDs.formUnion(other.builtTypeIDs)
    purchases.merge(other.purchases) { lhs, rhs in
      let (sum, overflow) = lhs.addingReportingOverflow(rhs)
      return overflow ? Int64.max : sum
    }
  }
}
