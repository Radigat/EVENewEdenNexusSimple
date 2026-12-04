import Foundation

// Allocation of the characters' open sell orders to the open inflows of the
// trade logbook and the production overview from ESI jobs
// (SELL_ORDER_ZUORDNUNG_PLAN C1, O1). Pure: nothing here is stored. The
// candidates follow the order of the shared wallet matching, so the units of
// an order sit where its later sales will land.

/// An open own sell order of a character as the allocation needs it.
public struct OpenSellOrder: Identifiable, Hashable, Sendable {
  public struct ID: Hashable, Sendable {
    public let characterID: Int64
    public let orderID: Int64

    public init(characterID: Int64, orderID: Int64) {
      self.characterID = characterID
      self.orderID = orderID
    }
  }

  public var id: ID { ID(characterID: characterID, orderID: orderID) }
  public let characterID: Int64
  public let characterName: String
  public let orderID: Int64
  public let typeID: Int64
  /// Station or structure of the order.
  public let locationID: Int64
  /// Resolved station or structure name; `nil` when unresolved.
  public let locationName: String?
  public let price: Double
  public let volumeRemain: Int64
  /// Issue time (changes when the price is modified); `nil` for orders
  /// stored before it was recorded.
  public let issued: Date?
  /// Retrieval time of the character's stored orders.
  public let capturedAt: Date?

  public init(
    characterID: Int64,
    characterName: String = "",
    orderID: Int64,
    typeID: Int64,
    locationID: Int64,
    locationName: String? = nil,
    price: Double,
    volumeRemain: Int64,
    issued: Date?,
    capturedAt: Date? = nil
  ) {
    self.characterID = characterID
    self.characterName = characterName
    self.orderID = orderID
    self.typeID = typeID
    self.locationID = locationID
    self.locationName = locationName
    self.price = price
    self.volumeRemain = volumeRemain
    self.issued = issued
    self.capturedAt = capturedAt
  }

  /// The usable sell orders of stored character orders, with the same rule
  /// as the market order overview: fresh, partial or stale orders with a
  /// remaining quantity; forbidden or unavailable orders give none.
  public static func orders(from inputs: [CharacterMarketOrderInput]) -> [Self] {
    var result: [Self] = []
    var seen: Set<ID> = []
    for input in inputs {
      let usable: [ESICharacterOrderDTO]
      switch input.orders.state {
      case .fresh, .partial, .stale: usable = input.orders.value ?? []
      case .forbidden, .unavailable: usable = []
      }
      for order in usable where !order.isBuyOrder && order.volumeRemain > 0 {
        let candidate = Self(
          characterID: input.character.id,
          characterName: input.character.name,
          orderID: order.orderID,
          typeID: order.typeID,
          locationID: order.locationID,
          locationName: order.locationName,
          price: order.price,
          volumeRemain: order.volumeRemain,
          issued: order.issued,
          capturedAt: input.orders.source.capturedAt
        )
        guard seen.insert(candidate.id).inserted else { continue }
        result.append(candidate)
      }
    }
    return result
  }
}

/// Why units of an order stay without an inflow.
public enum OpenSellOrderIssue: String, Hashable, Sendable {
  /// The order is not at the place of a configured hub.
  case notAtHub
  /// No open purchase or production of the item at the hub has free units
  /// (for example goods from before the start date).
  case noOpenInflow
  /// The price is not a usable ISK amount.
  case invalidPrice
}

/// Inflow that takes units of an order.
public enum OpenSellOrderShareSource: Hashable, Sendable {
  case logbook(UUID)
  case production(jobID: Int64)
}

/// Units of one order at one inflow.
public struct OpenSellOrderShare: Hashable, Sendable {
  public let source: OpenSellOrderShareSource
  public let quantity: Int64
  /// Hub the units are sold at: the target hub of the inflow.
  public let role: OpportunityHubRole

  public init(source: OpenSellOrderShareSource, quantity: Int64, role: OpportunityHubRole) {
    self.source = source
    self.quantity = quantity
    self.role = role
  }
}

/// Distribution of one order over the inflows.
public struct OpenSellOrderAssignment: Hashable, Sendable {
  public let order: OpenSellOrder
  public let shares: [OpenSellOrderShare]
  /// Units without an inflow.
  public let unassignedQuantity: Int64
  /// Reason for `unassignedQuantity`; `nil` when every unit has an inflow.
  public let issue: OpenSellOrderIssue?

  public init(
    order: OpenSellOrder,
    shares: [OpenSellOrderShare],
    unassignedQuantity: Int64,
    issue: OpenSellOrderIssue?
  ) {
    self.order = order
    self.shares = shares
    self.unassignedQuantity = unassignedQuantity
    self.issue = issue
  }

  public var productionQuantity: Int64 {
    shares.reduce(0) { total, share in
      if case .production = share.source { return total + share.quantity }
      return total
    }
  }

  public var logbookQuantity: Int64 {
    shares.reduce(0) { total, share in
      if case .logbook = share.source { return total + share.quantity }
      return total
    }
  }
}

/// Units of one order at a production row (`ProductionJobOverviewRow.listings`).
public struct ProductionJobListing: Hashable, Sendable {
  public let order: OpenSellOrder
  public let quantity: Int64

  public init(order: OpenSellOrder, quantity: Int64) {
    self.order = order
    self.quantity = quantity
  }
}

public struct OpenSellOrderAllocationInput: Sendable {
  public var orders: [OpenSellOrder]
  /// Exact station or structure of each configured hub role; the same map
  /// as the wallet matching.
  public var hubLocations: [OpportunityHubRole: Int64]
  public var logbookEntries: [TradeLogbookEntry]
  public var inflows: [ProductionSaleInflow]
  /// Units each production row still has: units minus stored sales.
  public var productionOpenUnits: [Int64: Int64]
  /// Start of the production overview (job start); earlier jobs take no
  /// order units.
  public var productionStartDate: Date

  public init(
    orders: [OpenSellOrder],
    hubLocations: [OpportunityHubRole: Int64],
    logbookEntries: [TradeLogbookEntry] = [],
    inflows: [ProductionSaleInflow] = [],
    productionOpenUnits: [Int64: Int64] = [:],
    productionStartDate: Date
  ) {
    self.orders = orders
    self.hubLocations = hubLocations
    self.logbookEntries = logbookEntries
    self.inflows = inflows
    self.productionOpenUnits = productionOpenUnits
    self.productionStartDate = productionStartDate
  }
}

public struct OpenSellOrderAllocation: Equatable, Sendable {
  /// Every order, in allocation order.
  public let assignments: [OpenSellOrderAssignment]
  /// Production rows with units in orders, in allocation order per row.
  public let listingsByJob: [Int64: [ProductionJobListing]]
  /// Listed units per logbook entry.
  public let listedQuantityByLogbookEntry: [UUID: Int64]
  /// Rows without a stored usage that took units, with the hub of the first
  /// order: the matching stores "sale at this hub" for them (plan C2).
  public let orderUsages: [Int64: OpportunityHubRole]

  public static let empty = Self(
    assignments: [], listingsByJob: [:], listedQuantityByLogbookEntry: [:], orderUsages: [:])

  public init(
    assignments: [OpenSellOrderAssignment],
    listingsByJob: [Int64: [ProductionJobListing]],
    listedQuantityByLogbookEntry: [UUID: Int64],
    orderUsages: [Int64: OpportunityHubRole]
  ) {
    self.assignments = assignments
    self.listingsByJob = listingsByJob
    self.listedQuantityByLogbookEntry = listedQuantityByLogbookEntry
    self.orderUsages = orderUsages
  }

  /// The assignment of one order; `nil` for an order the input did not hold.
  public func assignment(for id: OpenSellOrder.ID) -> OpenSellOrderAssignment? {
    assignments.first { $0.order.id == id }
  }

  /// Orders in issue order (unknown first), then character and order ID;
  /// each takes the free units of the oldest matching inflows (plan C1).
  public static func allocate(_ input: OpenSellOrderAllocationInput) -> Self {
    var rolesByLocation: [Int64: [OpportunityHubRole]] = [:]
    for role in OpportunityHubRole.allCases {
      if let location = input.hubLocations[role] {
        rolesByLocation[location, default: []].append(role)
      }
    }
    var logbookFree: [UUID: Int64] = [:]
    for entry in input.logbookEntries where entry.openQuantity > 0 {
      logbookFree[entry.id] = entry.openQuantity
    }
    var jobFree: [Int64: Int64] = [:]
    for inflow in input.inflows {
      guard let units = inflow.units, units > 0 else { continue }
      jobFree[inflow.jobID] = max(
        0, min(units, input.productionOpenUnits[inflow.jobID] ?? units))
    }
    let acceptsOrderUsage = Set(input.inflows.filter(\.acceptsOrderUsage).map(\.jobID))
    // A row without a stored usage keeps the hub of its first order.
    var orderUsages: [Int64: OpportunityHubRole] = [:]
    var assignments: [OpenSellOrderAssignment] = []
    var listingsByJob: [Int64: [ProductionJobListing]] = [:]
    var listedByEntry: [UUID: Int64] = [:]

    let orders = input.orders.filter { $0.volumeRemain > 0 }.sorted(by: Self.precedes)
    for order in orders {
      guard order.price.isFinite, order.price >= 0 else {
        assignments.append(
          OpenSellOrderAssignment(
            order: order, shares: [], unassignedQuantity: order.volumeRemain,
            issue: .invalidPrice))
        continue
      }
      let roles = rolesByLocation[order.locationID] ?? []
      guard !roles.isEmpty else {
        assignments.append(
          OpenSellOrderAssignment(
            order: order, shares: [], unassignedQuantity: order.volumeRemain,
            issue: .notAtHub))
        continue
      }
      var candidates: [TradeInflowCandidate] = []
      var entryRoles: [UUID: OpportunityHubRole] = [:]
      for entry in input.logbookEntries
      where entry.typeID == order.typeID
        && roles.contains(entry.targetRole)
        && logbookFree[entry.id, default: 0] > 0
        && Self.existed(entry.purchasedAt, at: order.issued)
      {
        candidates.append(.logbook(id: entry.id, date: entry.purchasedAt))
        entryRoles[entry.id] = entry.targetRole
      }
      for inflow in input.inflows
      where inflow.typeID == order.typeID
        && inflow.startedAt >= input.productionStartDate
        && jobFree[inflow.jobID, default: 0] > 0
      {
        guard let availableAt = inflow.availableAt,
          Self.existed(availableAt, at: order.issued),
          let role = Self.role(of: inflow, roles: roles, orderUsages: orderUsages)
        else { continue }
        candidates.append(.production(jobID: inflow.jobID, date: availableAt, role: role))
      }
      candidates.sort(by: TradeInflowCandidate.precedes)

      var remaining = order.volumeRemain
      var shares: [OpenSellOrderShare] = []
      for candidate in candidates where remaining > 0 {
        switch candidate {
        case .logbook(let id, _):
          let take = min(remaining, logbookFree[id, default: 0])
          guard take > 0, let role = entryRoles[id] else { continue }
          shares.append(OpenSellOrderShare(source: .logbook(id), quantity: take, role: role))
          logbookFree[id, default: 0] -= take
          listedByEntry[id, default: 0] += take
          remaining -= take
        case .production(let jobID, _, let role):
          let take = min(remaining, jobFree[jobID, default: 0])
          guard take > 0 else { continue }
          shares.append(
            OpenSellOrderShare(source: .production(jobID: jobID), quantity: take, role: role))
          listingsByJob[jobID, default: []].append(
            ProductionJobListing(order: order, quantity: take))
          jobFree[jobID, default: 0] -= take
          if acceptsOrderUsage.contains(jobID), orderUsages[jobID] == nil {
            orderUsages[jobID] = role
          }
          remaining -= take
        }
      }
      assignments.append(
        OpenSellOrderAssignment(
          order: order, shares: shares, unassignedQuantity: remaining,
          issue: remaining > 0 ? .noOpenInflow : nil))
    }
    return Self(
      assignments: assignments,
      listingsByJob: listingsByJob,
      listedQuantityByLogbookEntry: listedByEntry,
      orderUsages: orderUsages)
  }

  /// Hub a production row sells at for an order at a place with these
  /// roles: its own hub for "sale at", the first role of the place for a row
  /// without a stored usage (or the hub an earlier order gave it); `nil`
  /// when the row does not sell there.
  private static func role(
    of inflow: ProductionSaleInflow,
    roles: [OpportunityHubRole],
    orderUsages: [Int64: OpportunityHubRole]
  ) -> OpportunityHubRole? {
    if case .sale(.hub(let role)) = inflow.usage {
      return roles.contains(role) ? role : nil
    }
    guard inflow.acceptsOrderUsage else { return nil }
    if let given = orderUsages[inflow.jobID] {
      return roles.contains(given) ? given : nil
    }
    return roles.first
  }

  /// An inflow can be in an order only if it existed when the order was
  /// issued; without an issue time the condition is skipped.
  private static func existed(_ date: Date, at issued: Date?) -> Bool {
    guard let issued else { return true }
    return date <= issued
  }

  private static func precedes(_ left: OpenSellOrder, _ right: OpenSellOrder) -> Bool {
    let leftIssued = left.issued ?? .distantPast
    let rightIssued = right.issued ?? .distantPast
    if leftIssued != rightIssued { return leftIssued < rightIssued }
    if left.characterID != right.characterID { return left.characterID < right.characterID }
    return left.orderID < right.orderID
  }
}
