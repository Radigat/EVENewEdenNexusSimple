import Foundation

/// One buy order behind an immediate sale, best price first.
public struct PlannerBuyOrderLevel: Codable, Equatable, Sendable {
  public let price: Double
  public let volume: Int64
  public let minimumVolume: Int64

  public init(price: Double, volume: Int64, minimumVolume: Int64) {
    self.price = price
    self.volume = volume
    self.minimumVolume = minimumVolume
  }
}

/// The buy orders an immediate sale of one stack walks through. They reach
/// at least the stack's units, so every part of the stack can be valued
/// exactly as the market engine values the whole stack.
public struct PlannerBuyOrderDepth: Codable, Equatable, Sendable {
  public let typeID: Int64
  public let levels: [PlannerBuyOrderLevel]

  public init(typeID: Int64, levels: [PlannerBuyOrderLevel]) {
    self.typeID = typeID
    self.levels = levels
  }

  /// Gross revenue of selling `units` into the orders, skipping orders whose
  /// minimum volume is larger than what is left; `nil` when the orders do
  /// not take every unit. Same rule as `MarketPriceEngine`.
  public func grossRevenue(units: Int64) -> Double? {
    guard units >= 0 else { return nil }
    var remaining = units
    var total = 0.0
    for level in levels where remaining > 0 {
      if level.minimumVolume > 1, remaining < level.minimumVolume { continue }
      let take = min(remaining, level.volume)
      guard take > 0 else { continue }
      total += Double(take) * level.price
      remaining -= take
    }
    guard remaining == 0, total.isFinite else { return nil }
    return total
  }
}

/// A part of a stack sold another way than its main sale (owner decision
/// 02.12.2026). The main sale takes the units no portion takes.
public struct PlannerSalePortion: Identifiable, Codable, Equatable, Sendable {
  public let id: UUID
  public var market: PlannerTargetMarket
  /// The hub scenario; `nil` for the alliance sale.
  public var scenario: PriceScenario?
  public var units: Int64

  public init(
    id: UUID = UUID(),
    market: PlannerTargetMarket,
    scenario: PriceScenario?,
    units: Int64
  ) {
    self.id = id
    self.market = market
    self.scenario = market == .allianceMarket ? nil : scenario ?? .listedSale
    self.units = units
  }
}

/// All input lines of one end product, sold as one stack (owner decision
/// 02.12.2026). Costs stay per line; the sale belongs to the stack and its
/// decision is stored under the first line.
public struct PlannerSaleStack: Identifiable, Equatable, Sendable {
  /// The stack's lines in input order; never empty.
  public let requests: [ProductionRequestLine]
  public let typeID: Int64?
  public let productName: String
  /// Produced units of all lines; `nil` while a line's units are unknown.
  public let units: Int64?

  public var lead: ProductionRequestLine { requests[0] }
  public var id: UUID { lead.id }
  public var isSingleLine: Bool { requests.count == 1 }

  public func contains(_ requestID: UUID) -> Bool {
    requests.contains { $0.id == requestID }
  }
}

extension IndustryPlanSnapshot {
  /// The plan's sale stacks in input order. Lines of the same resolved end
  /// product form one stack; older snapshots and unresolved products keep
  /// one stack per line.
  public var saleStacks: [PlannerSaleStack] {
    let economics = Dictionary(
      (productEconomics ?? []).map { ($0.requestID, $0) },
      uniquingKeysWith: { first, _ in first }
    )
    func line(_ request: ProductionRequestLine) -> (typeID: Int64?, name: String, units: Int64?) {
      if let costs = economics[request.id] {
        return (costs.typeID, costs.productName, costs.units)
      }
      let node = topLevelProductNode(for: request.id)
      return (node?.typeID, node?.name ?? request.productName, node?.requiredQuantity)
    }
    var stacks: [(typeID: Int64?, lines: [ProductionRequestLine], name: String, units: Int64?)] = []
    var indexByType: [Int64: Int] = [:]
    let groups = stacksSalesByProduct == true
    for request in requests {
      let info = line(request)
      if groups, let typeID = info.typeID, let index = indexByType[typeID] {
        stacks[index].lines.append(request)
        stacks[index].units = stacks[index].units.flatMap { total in
          info.units.flatMap { units in
            let sum = total.addingReportingOverflow(units)
            return sum.overflow ? nil : sum.partialValue
          }
        }
        continue
      }
      if groups, let typeID = info.typeID { indexByType[typeID] = stacks.count }
      stacks.append((info.typeID, [request], info.name, info.units))
    }
    return stacks.map {
      PlannerSaleStack(
        requests: $0.lines,
        typeID: $0.typeID,
        productName: $0.name,
        units: $0.units
      )
    }
  }

  public func saleStack(containing requestID: UUID) -> PlannerSaleStack? {
    saleStacks.first { $0.contains(requestID) }
  }

  /// The first line of the request's stack, which carries the stack's sale.
  public func saleStackLeadID(for requestID: UUID) -> UUID {
    guard stacksSalesByProduct == true else { return requestID }
    return saleStack(containing: requestID)?.id ?? requestID
  }

  /// The stack's costs: the sum of its lines' causal shares. A single line
  /// keeps its own costs unchanged.
  public func stackCosts(_ stack: PlannerSaleStack) -> PlannerProductCosts? {
    let parts = stack.requests.map { productCosts(for: $0.id) }
    guard let first = parts.first ?? nil else { return nil }
    guard parts.count > 1 else { return first }
    let known = parts.compactMap { $0 }
    guard known.count == parts.count else { return nil }
    func sum(_ value: (PlannerProductCosts) -> Double?) -> Double? {
      var total = 0.0
      for part in known {
        guard let amount = value(part), amount.isFinite else { return nil }
        total += amount
      }
      return total.isFinite ? total : nil
    }
    return PlannerProductCosts(
      requestID: stack.id,
      typeID: first.typeID,
      productName: first.productName,
      units: stack.units ?? known.reduce(0) { $0 + $1.units },
      materialCost: sum(\.materialCost),
      installationCost: sum(\.installationCost),
      blueprintCost: sum(\.blueprintCost),
      inboundLogisticsCost: sum(\.inboundLogisticsCost),
      outboundShare: known.reduce(0) { $0 + $1.outboundShare }
    )
  }

  /// The quote of the request's product in `result`: the stack's quote,
  /// whose unit price applies to every line, or in older snapshots the line's own.
  public func saleQuote(in result: SaleScenarioResult, for requestID: UUID) -> PriceQuote? {
    guard let node = topLevelProductNode(for: requestID) else { return nil }
    let units =
      stacksSalesByProduct == true
      ? saleStack(containing: requestID)?.units ?? node.requiredQuantity
      : node.requiredQuantity
    return result.quotes.first { $0.typeID == node.typeID && $0.quantity == units }
  }

  /// `true` when the request's stack is sold in several parts.
  public func isSplitSale(for requestID: UUID) -> Bool {
    let leadID = saleStackLeadID(for: requestID)
    guard let stack = saleStack(containing: leadID) else { return false }
    return !PlannerStackSale.portions(
      productDecisions?[leadID]?.salePortions,
      units: stack.units
    ).isEmpty
  }
}

/// Splitting a stack into portions (owner decision 02.12.2026).
public enum PlannerStackSale {
  /// The portions that fit into the stack, in the owner's order. A portion
  /// beyond the stack's units is cut to what is left; an empty one is dropped.
  public static func portions(
    _ portions: [PlannerSalePortion]?,
    units: Int64?
  ) -> [PlannerSalePortion] {
    guard let units, units > 0, let portions, !portions.isEmpty else { return [] }
    var left = units
    var result: [PlannerSalePortion] = []
    for portion in portions where portion.units > 0 && left > 0 {
      var fitted = portion
      fitted.units = min(portion.units, left)
      left -= fitted.units
      result.append(fitted)
    }
    return result
  }

  /// Units the main sale keeps after the portions.
  public static func mainUnits(
    portions: [PlannerSalePortion],
    units: Int64?
  ) -> Int64? {
    units.map { max(0, $0 - portions.reduce(0) { $0 + $1.units }) }
  }

  /// The alliance sale of `units` of the stack, `sold` of them to the
  /// alliance. The units carry their share of the stack's costs and of the
  /// delivery; unsold units earn nothing.
  public static func alliance(
    plan: IndustryPlanSnapshot,
    stack: PlannerSaleStack,
    result: PlannerAllianceSaleResult,
    units: Int64,
    sold: Int64
  ) -> PlannerProfitabilityScenario {
    let input = result.input
    let feeRate = result.appliedFeeRate ?? input.feeRate ?? 0
    guard let price = input.unitPrice, price.isFinite, price > 0,
      let stackUnits = stack.units, stackUnits > 0, units > 0,
      let costs = plan.stackCosts(stack)
    else {
      return PlannerProfitabilityScenario(
        market: .allianceMarket,
        scenario: nil,
        netRevenue: nil,
        totalCost: nil,
        profit: nil,
        roi: nil,
        isProvisional: false,
        feeRate: feeRate,
        soldQuantity: sold
      )
    }
    let share = Double(units) / Double(stackUnits)
    let delivery: (cost: Double?, pending: Bool)
    switch input.deliveryHub {
    case nil, .allianceMarket:
      delivery = (0, false)
    case .mainHub:
      delivery = (
        plan.listedSale.outboundLogisticsCost,
        plan.listedSale.hasPendingManualTransportCost
      )
    case .homeHub:
      delivery = (
        plan.homeListedSale.map { $0.outboundLogisticsCost } ?? 0,
        plan.homeListedSale?.hasPendingManualTransportCost ?? false
      )
    case .coalitionHub:
      delivery = (
        plan.coalitionListedSale?.outboundLogisticsCost,
        plan.coalitionListedSale?.hasPendingManualTransportCost ?? false
      )
    }
    let deliveryCost = delivery.cost.map { $0 * costs.outboundShare * share }
    let gross = price * Double(min(sold, units))
    let fee = gross * feeRate
    var cost: Double?
    if let production = costs.totalCost, let deliveryCost {
      cost = production * share + deliveryCost
    }
    if cost?.isFinite != true { cost = nil }
    let net = gross - fee
    let profit = cost.map { net - $0 }
    let roi: Double? =
      if let profit, let cost, cost > 0 { profit / cost } else { nil }
    return PlannerProfitabilityScenario(
      market: .allianceMarket,
      scenario: nil,
      netRevenue: net.isFinite ? net : nil,
      totalCost: cost,
      profit: profit.flatMap { $0.isFinite ? $0 : nil },
      roi: roi,
      isProvisional: delivery.pending,
      feeRate: feeRate,
      soldQuantity: min(sold, units),
      transportCost: deliveryCost
    )
  }
}

extension PlannerProductDecision {
  /// The main sale the owner chose. The alliance as main sale replaces an
  /// alliance portion, so the alliance never sells twice.
  public func choosingMainSale(
    market: PlannerTargetMarket,
    scenario: PriceScenario?
  ) -> PlannerProductDecision {
    var decision = self
    decision.targetMarket = market
    decision.saleScenario = market == .allianceMarket ? nil : scenario
    if market == .allianceMarket {
      let hubPortions = salePortions?.filter { $0.market != .allianceMarket } ?? []
      decision.salePortions = hubPortions.isEmpty ? nil : hubPortions
    }
    return decision
  }

  /// A new portion of `units`, by default the sale the owner points to.
  public func addingPortion(_ portion: PlannerSalePortion) -> PlannerProductDecision {
    var decision = self
    decision.salePortions = (salePortions ?? []) + [portion]
    return decision
  }

  /// Replaces the portion with the same ID; an alliance portion keeps its market.
  public func updatingPortion(_ portion: PlannerSalePortion) -> PlannerProductDecision {
    var decision = self
    decision.salePortions = salePortions?.map { $0.id == portion.id ? portion : $0 }
    return decision
  }

  public func removingPortion(_ id: UUID) -> PlannerProductDecision {
    var decision = self
    let remaining = salePortions?.filter { $0.id != id } ?? []
    decision.salePortions = remaining.isEmpty ? nil : remaining
    return decision
  }

  /// Applies an alliance result to a stack of `stackUnits` (owner decision
  /// 02.12.2026). Without a price the sale stays as it is. Fewer units than
  /// the portions leave make the alliance a portion and the main sale keeps
  /// the rest; otherwise the alliance becomes the main sale.
  public func applyingAlliance(
    _ result: PlannerAllianceSaleResult,
    stackUnits: Int64?
  ) -> PlannerProductDecision {
    var decision = self
    decision.allianceSale = result
    guard result.input.unitPrice != nil else { return decision }
    let hubPortions = salePortions?.filter { $0.market != .allianceMarket } ?? []
    let available = stackUnits.map {
      max(0, $0 - hubPortions.reduce(0) { $0 + $1.units })
    }
    if let accepted = result.input.acceptedQuantity, let available, accepted < available {
      let existing = salePortions?.first { $0.market == .allianceMarket }
      let portion = PlannerSalePortion(
        id: existing?.id ?? UUID(),
        market: .allianceMarket,
        scenario: nil,
        units: accepted
      )
      decision.salePortions =
        existing == nil
        ? hubPortions + [portion]
        : salePortions?.map { $0.market == .allianceMarket ? portion : $0 }
      if decision.targetMarket == .allianceMarket {
        decision.targetMarket = nil
        decision.saleScenario = nil
      }
      return decision
    }
    decision.salePortions = hubPortions.isEmpty ? nil : hubPortions
    decision.targetMarket = .allianceMarket
    decision.saleScenario = nil
    return decision
  }
}
