import Foundation

/// Answer to the Planner's question "Profitable?" for the selected sale (owner
/// decision 2026-10-31).
public enum PlannerProfitabilityVerdict: Int, Equatable, Sendable {
  /// The selected sale earns more than it costs.
  case profitable
  /// The selected sale has a final value and earns no more than it costs.
  case unprofitable
  /// No final value exists: prices are missing or costs are still provisional.
  case notCheckable
}

/// The owner's choice of a sale; `scenario` is `nil` for the alliance sale and
/// for a hub chosen before scenarios could be chosen, which means its listed sale.
public struct PlannerSaleChoice: Equatable, Sendable {
  public let market: PlannerTargetMarket
  public let scenario: PriceScenario?

  public init(market: PlannerTargetMarket, scenario: PriceScenario?) {
    self.market = market
    self.scenario = scenario
  }
}

/// One sale option of one product, as the sale scenarios calculate it.
public struct PlannerProfitabilityScenario: Identifiable, Equatable, Sendable {
  public var id: String { "\(market.rawValue).\(scenario?.rawValue ?? "alliance")" }
  public let market: PlannerTargetMarket
  /// `nil` for the alliance sale, which has no market scenario.
  public let scenario: PriceScenario?
  public let netRevenue: Double?
  public let totalCost: Double?
  public let profit: Double?
  public let roi: Double?
  public let isProvisional: Bool
  /// Share of the gross revenue that this sale's fees take.
  public let feeRate: Double?
  /// Units the alliance takes; `nil` means all produced units.
  public let soldQuantity: Int64?
  /// Transport to the sale within `totalCost`; `nil` when not known apart.
  public let transportCost: Double?

  public init(
    market: PlannerTargetMarket,
    scenario: PriceScenario?,
    netRevenue: Double?,
    totalCost: Double?,
    profit: Double?,
    roi: Double?,
    isProvisional: Bool,
    feeRate: Double? = nil,
    soldQuantity: Int64? = nil,
    transportCost: Double? = nil
  ) {
    self.market = market
    self.scenario = scenario
    self.netRevenue = netRevenue
    self.totalCost = totalCost
    self.profit = profit
    self.roi = roi
    self.isProvisional = isProvisional
    self.feeRate = feeRate
    self.soldQuantity = soldQuantity
    self.transportCost = transportCost
  }

  /// Revenue before fees: the net revenue grossed up by the fee rate.
  public var grossRevenue: Double? {
    guard let netRevenue else { return nil }
    guard let feeRate, feeRate.isFinite, feeRate >= 0, feeRate < 1 else {
      return netRevenue
    }
    let gross = netRevenue / (1 - feeRate)
    return gross.isFinite ? gross : nil
  }

  public var finalProfit: Double? {
    guard !isProvisional, let profit, profit.isFinite else { return nil }
    return profit
  }

  /// The alliance sale before a price was entered: selectable, without values.
  static let allianceWithoutInput = PlannerProfitabilityScenario(
    market: .allianceMarket,
    scenario: nil,
    netRevenue: nil,
    totalCost: nil,
    profit: nil,
    roi: nil,
    isProvisional: false
  )
}

/// One portion of a split stack with its valued sale.
public struct PlannerSalePart: Identifiable, Equatable, Sendable {
  public let portion: PlannerSalePortion
  public let sale: PlannerProfitabilityScenario
  public var id: UUID { portion.id }
  public var units: Int64 { portion.units }

  public init(portion: PlannerSalePortion, sale: PlannerProfitabilityScenario) {
    self.portion = portion
    self.sale = sale
  }
}

/// The sale of one stack: all lines of one end product (owner decision
/// 02.12.2026). `request` is the stack's first line, which carries its decision.
public struct PlannerProductProfitability: Identifiable, Equatable, Sendable {
  public var id: UUID { request.id }
  public let request: ProductionRequestLine
  /// Produced units of the whole stack; `nil` when unknown.
  public let units: Int64?
  /// Options of the main sale, valued for the units it keeps.
  public let scenarios: [PlannerProfitabilityScenario]
  /// Option with the highest final profit; a tie keeps the earlier option.
  public let best: PlannerProfitabilityScenario?
  /// The owner's choice, otherwise the best option as a suggestion.
  public let selected: PlannerProfitabilityScenario?
  /// `true` while `selected` is the suggestion and not the owner's choice.
  public let isSuggestion: Bool
  /// Portions sold apart from the main sale; empty without a split.
  public let portions: [PlannerSalePart]
  /// Units the main sale keeps; all units without a split.
  public let mainUnits: Int64?
  public let verdict: PlannerProfitabilityVerdict
  /// Revenue, costs and profit of everything the stack sells: the selected
  /// sale alone, or the main sale and all portions of a split. A sum exists
  /// only when every part is known.
  public let netRevenue: Double?
  public let totalCost: Double?
  public let profit: Double?
  public let isProvisional: Bool

  public init(
    request: ProductionRequestLine,
    scenarios: [PlannerProfitabilityScenario],
    choice: PlannerSaleChoice? = nil,
    units: Int64? = nil,
    portions: [PlannerSalePart] = [],
    mainUnits: Int64? = nil
  ) {
    self.request = request
    self.units = units
    self.scenarios = scenarios
    self.portions = portions
    self.mainUnits = portions.isEmpty ? units : mainUnits
    var best: PlannerProfitabilityScenario?
    for scenario in scenarios {
      guard let profit = scenario.finalProfit else { continue }
      if best?.finalProfit.map({ profit > $0 }) ?? true { best = scenario }
    }
    self.best = best
    // A chosen scenario the new calculation no longer has falls back to the suggestion.
    let chosen = choice.flatMap { Self.match($0, in: scenarios) }
    let selected = chosen ?? best
    self.selected = selected
    isSuggestion = chosen == nil
    let sales: [PlannerProfitabilityScenario?] =
      portions.isEmpty
      ? [selected]
      : (mainUnits == 0 ? [] : [selected]) + portions.map { Optional($0.sale) }
    let finalProfits = sales.map { $0?.finalProfit }
    if finalProfits.contains(where: { ($0 ?? 1) <= 0 }) {
      verdict = .unprofitable
    } else if finalProfits.contains(where: { $0 == nil }) || sales.isEmpty {
      verdict = .notCheckable
    } else {
      verdict = .profitable
    }
    func sum(_ value: (PlannerProfitabilityScenario) -> Double?) -> Double? {
      var total = 0.0
      for sale in sales {
        guard let part = sale.flatMap(value), part.isFinite else { return nil }
        total += part
      }
      return sales.isEmpty || !total.isFinite ? nil : total
    }
    netRevenue = sum(\.netRevenue)
    totalCost = sum(\.totalCost)
    profit = sum(\.profit)
    isProvisional = sales.contains { $0?.isProvisional == true }
  }

  public var isSplit: Bool { !portions.isEmpty }

  /// `true` while the main sale keeps units but has no sale yet.
  public var needsMainSale: Bool {
    selected == nil && mainUnits != 0
  }

  public var roi: Double? {
    guard let profit, let totalCost, totalCost > 0 else { return nil }
    let value = profit / totalCost
    return value.isFinite ? value : nil
  }

  /// Every sale of the stack: the main sale while it keeps units, then the portions.
  public var sales: [PlannerProfitabilityScenario?] {
    (isSplit && mainUnits == 0 ? [] : [selected]) + portions.map { Optional($0.sale) }
  }

  /// Every sale to choose from, highest final profit first and values without a
  /// final profit last. The alliance sale can always be chosen to enter a price.
  public var options: [PlannerProfitabilityScenario] {
    var options = scenarios
    if !options.contains(where: { $0.market == .allianceMarket }) {
      options.append(.allianceWithoutInput)
    }
    return options.enumerated().sorted { lhs, rhs in
      switch (lhs.element.profit, rhs.element.profit) {
      case (let left?, let right?) where left != right: left > right
      case (.some, nil): true
      case (nil, .some): false
      default: lhs.offset < rhs.offset
      }
    }
    .map(\.element)
  }

  private static func match(
    _ choice: PlannerSaleChoice,
    in scenarios: [PlannerProfitabilityScenario]
  ) -> PlannerProfitabilityScenario? {
    if choice.market == .allianceMarket {
      return scenarios.first { $0.market == .allianceMarket } ?? .allianceWithoutInput
    }
    let scenario = choice.scenario ?? .listedSale
    return scenarios.first { $0.market == choice.market && $0.scenario == scenario }
  }
}

/// The cost columns of one product's selected sale. They include the transport
/// of that sale, so revenue minus `cost` is the profit of the same row.
public struct PlannerSaleFigures: Equatable, Sendable {
  public let cost: Double?
  public let costPerItem: Double?
  /// The unit price at which the sold units exactly cover the costs and fees.
  public let minimumPrice: Double?

  public init(
    costs: PlannerProductCosts?,
    units: Int64?,
    sale: PlannerProfitabilityScenario?
  ) {
    let cost = sale?.totalCost ?? costs?.totalCost
    self.cost = cost
    costPerItem = Self.perUnit(cost, units)
    let soldUnits = sale?.soldQuantity ?? units
    if let feeRate = sale?.feeRate, feeRate >= 0, feeRate < 1,
      let costPerSoldUnit = Self.perUnit(cost, soldUnits)
    {
      let price = costPerSoldUnit / (1 - feeRate)
      minimumPrice = price.isFinite ? price : nil
    } else {
      minimumPrice = nil
    }
  }

  /// A stack's figures: a split stack sums the costs of all its parts and
  /// has no single minimum price, since every part pays its own fees.
  public init(
    product: PlannerProductProfitability,
    costs: PlannerProductCosts?
  ) {
    guard product.isSplit else {
      self.init(costs: costs, units: product.units ?? costs?.units, sale: product.selected)
      return
    }
    self.init(
      cost: product.totalCost,
      costPerItem: Self.perUnit(product.totalCost, product.units ?? costs?.units),
      minimumPrice: nil
    )
  }

  private init(cost: Double?, costPerItem: Double?, minimumPrice: Double?) {
    self.cost = cost
    self.costPerItem = costPerItem
    self.minimumPrice = minimumPrice
  }

  /// The figures of one part of a split stack.
  public init(part sale: PlannerProfitabilityScenario?, units: Int64?) {
    self.init(costs: nil, units: units, sale: sale)
  }

  private static func perUnit(_ cost: Double?, _ units: Int64?) -> Double? {
    guard let cost, let units, units > 0 else { return nil }
    let value = cost / Double(units)
    return value.isFinite ? value : nil
  }
}

/// Which warnings concern the sales the owner selected. Warnings about a sale
/// path that is not selected do not change the numbers and stay out of the way.
public enum PlannerWarningRelevance {
  private static let contractCodes: Set<String> = [
    "planner.contract-reference-partial",
    "contracts.reference-provisional",
  ]
  private static let courierCodes = LogisticsCostCalculator.manualTransferWarningCodes

  public static func relevant(
    _ warnings: [DomainWarning],
    plan: IndustryPlanSnapshot
  ) -> [DomainWarning] {
    let products = PlannerProfitability(plan: plan).products
    return warnings.filter { warning in
      if contractCodes.contains(warning.code) {
        return products.contains { product in
          product.needsMainSale
            || product.sales.contains { $0?.scenario == .contractSale }
        }
      }
      guard courierCodes.contains(warning.code),
        let name = warning.text?.arguments.first
      else { return true }
      let concerned = products.filter { product in
        plan.saleStack(containing: product.id)?.requests.contains {
          $0.productName == name || plan.topLevelProductNode(for: $0.id)?.name == name
        } ?? (product.request.productName == name)
      }
      // An item that is no end product is a material on its way to production.
      return concerned.isEmpty
        || concerned.contains { needsManualTransport($0, plan: plan) }
    }
  }

  private static func needsManualTransport(
    _ product: PlannerProductProfitability,
    plan: IndustryPlanSnapshot
  ) -> Bool {
    if product.needsMainSale { return true }
    let results = PlannerTargetMarketSuggestion.scenarios(of: plan)
    return product.sales.contains { sale in
      guard let sale else { return true }
      if sale.market == .allianceMarket {
        guard let hub = plan.allianceSale(for: product.id)?.input.deliveryHub else {
          return false
        }
        return results.contains {
          $0.market == hub && $0.result?.hasPendingManualTransportCost == true
        }
      }
      return results.contains {
        $0.market == sale.market && $0.result?.scenario == sale.scenario
          && $0.result?.hasPendingManualTransportCost == true
      }
    }
  }
}

/// Compares a plan's costs with its sale scenarios. It reads the calculated
/// scenarios and calculates nothing of its own.
public struct PlannerProfitability: Equatable, Sendable {
  public let products: [PlannerProductProfitability]

  init(products: [PlannerProductProfitability]) {
    self.products = products
  }

  /// One product per sale stack: the lines of one end product sell together
  /// (owner decision 02.12.2026).
  public init(plan: IndustryPlanSnapshot) {
    products = plan.saleStacks.map { Self.product($0, plan: plan) }
  }

  private static func product(
    _ stack: PlannerSaleStack,
    plan: IndustryPlanSnapshot
  ) -> PlannerProductProfitability {
    let request = stack.lead
    let decision = plan.productDecisions?[request.id]
    let choice = plan.targetMarket(for: request.id).map {
      PlannerSaleChoice(market: $0, scenario: decision?.saleScenario)
    }
    let portions = PlannerStackSale.portions(decision?.salePortions, units: stack.units)
    let alliance = plan.allianceSale(for: request.id)
    guard !portions.isEmpty, let units = stack.units,
      let mainUnits = PlannerStackSale.mainUnits(portions: portions, units: units)
    else {
      var scenarios: [PlannerProfitabilityScenario]
      if plan.requests.count == 1 {
        scenarios = PlannerTargetMarketSuggestion.scenarios(of: plan).compactMap {
          market, result in
          result.map { Self.scenario(market: market, result: $0) }
        }
      } else {
        scenarios = PlannerProductEconomics.outcomes(plan: plan, stack: stack)
          .map(Self.scenario(outcome:))
      }
      if let alliance {
        scenarios.append(Self.scenario(alliance: alliance))
      }
      return PlannerProductProfitability(
        request: request,
        scenarios: scenarios,
        choice: choice,
        units: stack.units
      )
    }
    // The main sale goes first; the portions follow in the owner's order and
    // share a hub's buy orders with the parts before them.
    var scenarios: [PlannerProfitabilityScenario] = []
    if mainUnits > 0 {
      scenarios = PlannerProductEconomics.outcomes(plan: plan, stack: stack, units: mainUnits)
        .map(Self.scenario(outcome:))
      if let alliance {
        scenarios.append(
          PlannerStackSale.alliance(
            plan: plan,
            stack: stack,
            result: alliance,
            units: mainUnits,
            sold: min(mainUnits, alliance.input.acceptedQuantity ?? mainUnits)
          )
        )
      }
    }
    let main = PlannerProductProfitability(request: request, scenarios: scenarios, choice: choice)
    var immediatelySold: [PlannerTargetMarket: Int64] = [:]
    if mainUnits > 0, let selected = main.selected, selected.scenario == .immediateSale {
      immediatelySold[selected.market, default: 0] += mainUnits
    }
    var parts: [PlannerSalePart] = []
    for portion in portions {
      let sale: PlannerProfitabilityScenario
      if portion.market == .allianceMarket {
        sale =
          alliance.map {
            PlannerStackSale.alliance(
              plan: plan,
              stack: stack,
              result: $0,
              units: portion.units,
              sold: portion.units
            )
          } ?? .allianceWithoutInput
      } else {
        let scenario = portion.scenario ?? .listedSale
        sale =
          PlannerProductEconomics.outcomes(
            plan: plan,
            stack: stack,
            units: portion.units,
            immediatelySold: immediatelySold
          )
          .first { $0.market == portion.market && $0.scenario == scenario }
          .map(Self.scenario(outcome:))
          ?? PlannerProfitabilityScenario(
            market: portion.market,
            scenario: scenario,
            netRevenue: nil,
            totalCost: nil,
            profit: nil,
            roi: nil,
            isProvisional: false
          )
        if scenario == .immediateSale {
          immediatelySold[portion.market, default: 0] += portion.units
        }
      }
      parts.append(PlannerSalePart(portion: portion, sale: sale))
    }
    return PlannerProductProfitability(
      request: request,
      scenarios: scenarios,
      choice: choice,
      units: units,
      portions: parts,
      mainUnits: mainUnits
    )
  }

  /// Ties a "produce anyway" to this calculation and the sales the owner saw.
  public func confirmationKey(planID: UUID) -> String {
    let sales = products.map { product in
      let main =
        "\(product.id):\(product.selected?.id ?? "none"):\(product.selected?.profit ?? .nan)"
      let portions = product.portions.map {
        "\($0.id):\($0.sale.id):\($0.units):\($0.sale.profit ?? .nan)"
      }
      return ([main] + portions).joined(separator: ",")
    }
    return ([planID.uuidString] + sales.sorted()).joined(separator: "|")
  }

  /// Whether the owner has to decide before the plan continues.
  public var needsDecision: Bool {
    verdict != .profitable
  }

  public var verdict: PlannerProfitabilityVerdict {
    if products.contains(where: { $0.verdict == .unprofitable }) { return .unprofitable }
    if products.isEmpty || products.contains(where: { $0.verdict == .notCheckable }) {
      return .notCheckable
    }
    return .profitable
  }

  public var totalRevenue: Double? { total(\.netRevenue) }
  public var totalCost: Double? { total(\.totalCost) }
  public var totalProfit: Double? { total(\.profit) }

  /// A sum over the selected sales exists only when every product's value is known.
  private func total(_ value: KeyPath<PlannerProductProfitability, Double?>) -> Double? {
    guard !products.isEmpty else { return nil }
    var sum = 0.0
    for product in products {
      guard let part = product[keyPath: value], part.isFinite else { return nil }
      sum += part
    }
    return sum.isFinite ? sum : nil
  }

  private static func scenario(outcome: PlannerProductSaleOutcome) -> PlannerProfitabilityScenario {
    PlannerProfitabilityScenario(
      market: outcome.market,
      scenario: outcome.scenario,
      netRevenue: outcome.netRevenue,
      totalCost: outcome.totalCost,
      profit: outcome.profit,
      roi: outcome.roi,
      isProvisional: outcome.hasPendingCost,
      feeRate: outcome.feeRate,
      transportCost: outcome.outboundLogisticsCost
    )
  }

  private static func scenario(
    market: PlannerTargetMarket,
    result: SaleScenarioResult
  ) -> PlannerProfitabilityScenario {
    PlannerProfitabilityScenario(
      market: market,
      scenario: result.scenario,
      netRevenue: result.grossOrNetRevenue,
      totalCost: result.totalCost,
      profit: result.profit,
      roi: result.roi,
      isProvisional: result.hasPendingScenarioCost,
      feeRate: PlannerProductEconomics.feeRate(of: result)
    )
  }

  private static func scenario(
    alliance: PlannerAllianceSaleResult
  ) -> PlannerProfitabilityScenario {
    PlannerProfitabilityScenario(
      market: .allianceMarket,
      scenario: nil,
      netRevenue: alliance.grossRevenue.flatMap { gross in
        alliance.fee.map { gross - $0 }
      },
      totalCost: alliance.totalCost,
      profit: alliance.profit,
      roi: alliance.roi,
      isProvisional: alliance.isProvisional,
      feeRate: alliance.appliedFeeRate,
      soldQuantity: alliance.soldQuantity,
      transportCost: alliance.deliveryCost
    )
  }
}

/// The Planner's steps in the owner's order (decision 2026-10-31).
public enum PlannerStep: Int, CaseIterable, Comparable, Identifiable, Sendable {
  case settings = 1
  case products
  case stock
  case costs
  case adjust
  case shopping
  case jobs
  case sale

  public var id: Int { rawValue }

  public static func < (lhs: PlannerStep, rhs: PlannerStep) -> Bool {
    lhs.rawValue < rhs.rawValue
  }

  /// Without a plan the Planner starts at the beginning, with one at its costs.
  public static func start(hasPlan: Bool) -> PlannerStep {
    hasPlan ? .costs : .settings
  }
}

/// The owner's answer to "Use warehouse?". "No" calculates without any stock;
/// a manual list stays saved but does not count.
public enum PlannerStockUse {
  public static func manualStockInput(_ text: String, usesStock: Bool) -> String {
    usesStock ? text : ""
  }

  public static func hasManualStock(_ text: String) -> Bool {
    !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  /// Stock for the Blueprint resolution of one calculation pass. A manual list
  /// replaces the warehouse there too, so both passes plan the same build steps
  /// and runs (owner decision 2026-10-31). `nil` keeps the warehouse.
  public static func blueprintStockOverride(
    manualStock: [Int64: Int64],
    calculatesWithoutStock: Bool
  ) -> [Int64: Int64]? {
    guard !manualStock.isEmpty else { return nil }
    return calculatesWithoutStock ? [:] : manualStock
  }
}

/// Which steps can be opened. Costs need a plan; everything after them also
/// needs a passed or confirmed profitability check.
public struct PlannerStepAccess: Equatable, Sendable {
  public let isInputReady: Bool
  public let hasPlan: Bool
  public let isProfitabilityCleared: Bool

  public init(isInputReady: Bool, hasPlan: Bool, isProfitabilityCleared: Bool) {
    self.isInputReady = isInputReady
    self.hasPlan = hasPlan
    self.isProfitabilityCleared = isProfitabilityCleared
  }

  /// A confirmation counts only for the calculation and sales it was given for.
  public init(
    isInputReady: Bool,
    plan: IndustryPlanSnapshot?,
    profitability: PlannerProfitability?,
    confirmedKey: String?
  ) {
    self.init(
      isInputReady: isInputReady,
      hasPlan: plan != nil,
      isProfitabilityCleared: plan.map { plan in
        guard let profitability else { return false }
        return !profitability.needsDecision
          || confirmedKey == profitability.confirmationKey(planID: plan.id)
      } ?? false
    )
  }

  public func isReachable(_ step: PlannerStep) -> Bool {
    switch step {
    case .settings, .products: true
    case .stock: isInputReady
    case .costs: hasPlan
    case .adjust, .shopping, .jobs, .sale: hasPlan && isProfitabilityCleared
    }
  }

  /// The wanted step, or the nearest earlier one that can be opened.
  public func clamped(_ step: PlannerStep) -> PlannerStep {
    PlannerStep.allCases.last { $0 <= step && isReachable($0) } ?? .settings
  }

  public func next(after step: PlannerStep) -> PlannerStep? {
    PlannerStep(rawValue: step.rawValue + 1).flatMap { isReachable($0) ? $0 : nil }
  }

  public func previous(before step: PlannerStep) -> PlannerStep? {
    PlannerStep.allCases.last { $0 < step && isReachable($0) }
  }

  /// A calculation leads to the costs unless it started after them and needs
  /// no new decision. With `keepsStep`, for example after removing a product
  /// in the stock step, it stays in a step that can still be opened.
  public func step(
    afterCalculationFrom step: PlannerStep,
    keepsStep: Bool = false
  ) -> PlannerStep {
    if keepsStep, isReachable(step) { return step }
    return step > .costs && isReachable(step) ? step : .costs
  }
}

/// Why a plan cannot be recorded in the Production Overview yet.
public enum PlannerRecordBlocker: Equatable, Sendable {
  case planNotCurrent
  case missingTargetMarket(productNames: [String])

  public static func resolve(
    plan: IndustryPlanSnapshot,
    status: PlannerCalculationStatus
  ) -> PlannerRecordBlocker? {
    guard status == .current || status == .saved else { return .planNotCurrent }
    let missing = PlannerProfitability(plan: plan).products
      .filter(\.needsMainSale)
      .map(\.request.productName)
    return missing.isEmpty ? nil : .missingTargetMarket(productNames: missing)
  }
}
