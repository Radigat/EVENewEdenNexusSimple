import Foundation
import Testing

@testable import EVENexusCore

/// Shared first-in-first-out matching of trade logbook and production
/// overview from ESI jobs (PRODUKTIONSUEBERSICHT_ESI_PLAN C5, P3). Fixtures
/// only, no productive user data.
@Suite("Shared FIFO with the production overview")
struct ProductionSaleReconciliationTests {
  private let jita: Int64 = 60_003_760
  private let home: Int64 = 1_000
  private let coalition: Int64 = 2_000
  private let seller: Int64 = 91
  private let alt: Int64 = 92
  private let rhea: Int64 = 28_844
  private let ark: Int64 = 28_850
  private let start = Date(timeIntervalSince1970: 1_800_000_000)

  private func day(_ offset: Double) -> Date {
    start.addingTimeInterval(offset * 86_400)
  }

  // MARK: Market pass

  @Test
  func mixedInflowsFollowTheInflowDateInBothOrders() {
    // Logbook purchase older than the production: the logbook first.
    var result = run(
      entries: [entry(purchased: 1, quantity: 2)],
      transactions: [sale(1, quantity: 4, day: 5)],
      production: production([inflow(10, available: 2, units: 3)]))
    #expect(result.changedEntries.map(\.soldQuantity) == [2])
    #expect(result.productionSales.map(\.jobID) == [10])
    #expect(result.productionSales.map(\.quantity) == [2])

    // Production older than the purchase: the production first.
    result = run(
      entries: [entry(purchased: 3, quantity: 2)],
      transactions: [sale(1, quantity: 4, day: 5)],
      production: production([inflow(10, available: 2, units: 3)]))
    #expect(result.productionSales.map(\.quantity) == [3])
    #expect(result.changedEntries.map(\.soldQuantity) == [1])

    // The same inflow date: the logbook first.
    result = run(
      entries: [entry(purchased: 2, quantity: 2)],
      transactions: [sale(1, quantity: 4, day: 5)],
      production: production([inflow(10, available: 2, units: 3)]))
    #expect(result.changedEntries.map(\.soldQuantity) == [2])
    #expect(result.productionSales.map(\.quantity) == [2])

    // Several rows: oldest first, then the job ID.
    result = run(
      transactions: [sale(1, quantity: 5, day: 5)],
      production: production([
        inflow(12, available: 2, units: 2), inflow(11, available: 2, units: 2),
        inflow(10, available: 3, units: 2),
      ]))
    #expect(result.productionSales.map(\.jobID) == [11, 12, 10])
    #expect(result.productionSales.map(\.quantity) == [2, 2, 1])
  }

  @Test
  func aProductionSaleKeepsTaxKindAndAFrozenBrokerFee() throws {
    let tax = TradeWalletJournalEntry(
      characterID: seller, journalID: 1, date: day(5), refType: "transaction_tax",
      amount: -144, contextID: 1, contextIDType: "market_transaction_id", tax: nil,
      description: nil)
    let result = run(
      transactions: [sale(1, quantity: 4, price: 1_000, day: 5)],
      journal: [tax],
      orders: [sellOrder()],
      production: production([inflow(10, available: 2, units: 3)]))
    let assigned = try #require(result.productionSales.first)
    #expect(assigned.source == .market && assigned.assignment == .fifo)
    #expect(assigned.characterID == seller && assigned.referenceID == 1)
    #expect(assigned.soldAt == day(5) && assigned.quantity == 3)
    #expect(assigned.grossAmount == 3_000)
    #expect(assigned.salesTaxPaid == 108)
    // Own sell order at Home: 1.5 % of the gross amount.
    #expect(assigned.brokerFee == 45)
    #expect(assigned.kind == .listedSellOrder && assigned.kindSource == .detected)
    #expect(assigned.isValid)
    // A sale into a buy order pays no broker fee.
    let direct = run(
      transactions: [sale(1, quantity: 1, day: 5)],
      production: production([inflow(10, available: 2, units: 3)]))
    #expect(direct.productionSales.first?.kind == .directToBuyOrder)
    #expect(direct.productionSales.first?.brokerFee == 0)
  }

  @Test
  func hubsAtTheSamePlaceAcceptEitherUsageButNoOtherHub() {
    let result = run(
      transactions: [sale(1, quantity: 3, day: 5)],
      context: context(coalitionAt: home),
      production: production([
        inflow(10, available: 0, units: 5, usage: .sale(.hub(.main))),
        inflow(11, available: 1, units: 2, usage: .sale(.hub(.coalition))),
        inflow(12, available: 2, units: 2, usage: .sale(.hub(.home))),
      ]))
    #expect(result.productionSales.map(\.jobID) == [11, 12])
    #expect(result.productionSales.map(\.quantity) == [2, 1])
  }

  @Test
  func onlyDeliveredRowsWithKnownUnitsAndTheRightUsageTakeSales() {
    let result = run(
      transactions: [sale(1, quantity: 3, day: 5)],
      production: production([
        // Completed after the sale.
        inflow(10, available: 6, units: 5),
        // Still running.
        inflow(11, available: nil, units: 5),
        // Unknown units.
        inflow(12, available: 1, units: nil),
        // No sale usage.
        inflow(13, available: 1, units: 5, usage: .consumption),
        inflow(14, available: 1, units: 5, usage: .unassigned),
        // Alliance rows only take contracts.
        inflow(15, available: 1, units: 5, usage: .sale(.alliance)),
      ]))
    #expect(result.productionSales.isEmpty)
    #expect(result.unassignedProductionSales.map(\.remainingQuantity) == [3])
    #expect(result.unassignedProductionSales.first?.typeID == rhea)
    #expect(result.unassignedProductionSales.first?.isExcluded == false)
  }

  @Test
  func bothStartDatesWorkSeparately() {
    // The logbook imports from day 10, the production overview from day 0.
    let early = sale(1, quantity: 2, day: 5)
    let late = sale(2, quantity: 2, day: 12)
    var result = run(
      entries: [entry(purchased: 0, quantity: 5)],
      transactions: [early, late],
      context: context(logbookStart: day(10)),
      production: production([inflow(10, started: 1, available: 1, units: 1)]))
    // Before the logbook start only the production takes units and the
    // logbook lists nothing; afterwards the older purchase goes first.
    #expect(result.productionSales.map(\.referenceID) == [1])
    #expect(result.productionSales.map(\.quantity) == [1])
    #expect(result.changedEntries.first?.sales.map(\.walletLink?.transactionID) == [2])
    #expect(result.unassignedSales.isEmpty)
    #expect(result.unassignedProductionSales.map(\.reference.referenceID) == [1])

    // A job started before the production start is no row, and an earlier
    // sale is not listed for the production.
    result = run(
      transactions: [early, late],
      production: production(
        [inflow(10, started: 1, available: 1, units: 5), inflow(11, started: 8, available: 9, units: 5)],
        start: day(8)))
    #expect(result.productionSales.map(\.jobID) == [11])
    #expect(result.productionSales.map(\.referenceID) == [2])
    #expect(result.unassignedProductionSales.isEmpty)
  }

  @Test
  func archiveReceiptsAndStoredAssignmentsAreRespected() {
    let link = TradeWalletLink(characterID: seller, transactionID: 1)
    let stored = ProductionJobSale(
      jobID: 10, source: .market, characterID: seller, referenceID: 1, soldAt: day(5),
      quantity: 1, grossAmount: 100, brokerFee: 0, assignment: .fifo)
    let result = run(
      transactions: [sale(1, quantity: 6, day: 5)],
      context: context(archive: [link: 3]),
      production: production(
        [inflow(10, available: 1, units: 2), inflow(11, available: 2, units: 5)],
        storedSales: [stored]))
    // 6 − 3 archive − 1 stored = 2 units; job 10 has one unit left.
    #expect(result.productionSales.map(\.jobID) == [10, 11])
    #expect(result.productionSales.map(\.quantity) == [1, 1])

    let contract = run(
      journal: [contractPayment(7, contract: 55, amount: 300, day: 5)],
      production: production(
        [inflow(20, available: 1, units: 5, usage: .sale(.alliance))],
        archiveJournal: [TradeWalletJournalLink(characterID: seller, journalID: 7): 2],
        items: [item(contract: 55, type: rhea, quantity: 3)]))
    #expect(contract.productionSales.map(\.quantity) == [1])
    #expect(contract.productionSales.first?.grossAmount == 100)
  }

  @Test
  func anExclusionKeepsTheBookingOutOfTheWholeFIFO() {
    let excluded: Set<ProductionSaleReference> = [
      ProductionSaleReference(source: .market, characterID: seller, referenceID: 1),
      ProductionSaleReference(source: .contract, characterID: seller, referenceID: 7),
    ]
    let result = run(
      entries: [entry(purchased: 1, quantity: 5)],
      transactions: [sale(1, quantity: 2, day: 5)],
      journal: [contractPayment(7, contract: 55, amount: 300, day: 5)],
      production: production(
        [
          inflow(10, available: 1, units: 5),
          inflow(20, available: 1, units: 5, usage: .sale(.alliance)),
        ],
        exclusions: excluded,
        items: [item(contract: 55, type: rhea, quantity: 3)]))
    #expect(result.changedEntries.isEmpty)
    #expect(result.productionSales.isEmpty)
    // Still assignable by hand in both lists.
    #expect(result.unassignedSales.map(\.remainingQuantity) == [2])
    #expect(result.unassignedProductionSales.map(\.reference.source) == [.contract, .market])
    #expect(result.unassignedProductionSales.allSatisfy { $0.isExcluded })
  }

  // MARK: Usage from open sell orders (SELL_ORDER_ZUORDNUNG_PLAN O3)

  @Test
  func withoutAMatchingOrderTheResultStaysExactlyTheSame() {
    let entries = [entry(purchased: 1, quantity: 2)]
    let transactions = [sale(1, quantity: 4, day: 5), sale(2, quantity: 2, day: 6)]
    let inflows = [
      inflow(10, available: 2, units: 3), openRow(11, available: 2, units: 5),
    ]
    let plain = run(
      entries: entries, transactions: transactions, production: production(inflows))
    // An order outside the hubs and one of another item change nothing.
    let otherItem = OpenSellOrder(
      characterID: seller, orderID: 2, typeID: ark, locationID: home, price: 1_000,
      volumeRemain: 5, issued: day(3))
    let withOrders = run(
      entries: entries, transactions: transactions,
      production: production(
        inflows, orders: [openOrder(1, remain: 5, issued: 3, location: 60_008_494), otherItem]))
    #expect(withOrders.orderUsages.isEmpty)
    // Logbook sales get a new ID in every run; their content is compared.
    #expect(withOrders.changedEntries.map(\.id) == plain.changedEntries.map(\.id))
    #expect(
      withOrders.changedEntries.flatMap { $0.sales.map { [$0.quantity, Int64($0.unitPrice)] } }
        == plain.changedEntries.flatMap { $0.sales.map { [$0.quantity, Int64($0.unitPrice)] } })
    #expect(plain.changedEntries.map(\.soldQuantity) == [2])
    #expect(
      withOrders.productionSales.map { [$0.jobID, $0.quantity] }
        == plain.productionSales.map { [$0.jobID, $0.quantity] })
    #expect(withOrders.unassignedSales == plain.unassignedSales)
    #expect(withOrders.unassignedProductionSales == plain.unassignedProductionSales)
    #expect(plain.orderUsages.isEmpty)
  }

  @Test
  func onlyRowsWithoutAStoredUsageAndTheSuggestionNotSetGetAUsage() {
    let result = run(
      production: production(
        [
          openRow(10, available: 1, units: 5),
          // A manual „Nicht festgelegt“, a suggestion and a choice by hand.
          inflow(11, available: 1, units: 5, usage: .unassigned),
          inflow(12, available: 1, units: 5, usage: .furtherProduction),
          inflow(13, available: 1, units: 5, usage: .consumption),
          // A row selling at Main takes nothing at Home.
          inflow(14, available: 1, units: 5, usage: .sale(.hub(.main))),
        ],
        orders: [openOrder(1, remain: 20, issued: 3)]))
    #expect(result.orderUsages == [10: .home])
    #expect(result.productionSales.isEmpty)
  }

  @Test
  func theSaleOfTheOrderInTheSameRunLandsAtTheNewSaleRow() throws {
    // 5 units listed on day 3, 2 sold on day 4, 3 still open in the order.
    let result = run(
      transactions: [sale(1, quantity: 2, price: 1_000, day: 4)],
      orders: [sellOrder()],
      production: production(
        [openRow(10, available: 2, units: 5)], orders: [openOrder(1, remain: 3, issued: 3)]))
    #expect(result.orderUsages == [10: .home])
    let assigned = try #require(result.productionSales.first)
    #expect(assigned.jobID == 10 && assigned.quantity == 2)
    #expect(assigned.kind == .listedSellOrder)
    // Frozen at the Home rate like every market sale.
    #expect(assigned.brokerFee == 30)
    #expect(result.unassignedProductionSales.isEmpty)
  }

  @Test
  func anEarlierUnassignedSaleFollowsButNotOneBeforeTheCompletion() {
    let early = sale(1, quantity: 1, day: 1)
    let later = sale(2, quantity: 2, day: 3)
    let inflows = [openRow(10, available: 2, units: 5)]
    // Without an order the row takes nothing; both sales wait.
    let before = run(transactions: [early, later], production: production(inflows))
    #expect(before.productionSales.isEmpty)
    #expect(before.unassignedProductionSales.map(\.remainingQuantity) == [1, 2])

    let after = run(
      transactions: [early, later],
      production: production(inflows, orders: [openOrder(1, remain: 3, issued: 4)]))
    #expect(after.orderUsages == [10: .home])
    #expect(after.productionSales.map(\.referenceID) == [2])
    #expect(after.productionSales.map(\.quantity) == [2])
    #expect(after.unassignedProductionSales.map(\.reference.referenceID) == [1])
  }

  @Test
  func aLogbookPurchaseOfTheSameDateTakesTheOrderFirst() {
    let entries = [entry(purchased: 2, quantity: 3)]
    let inflows = [openRow(10, available: 2, units: 5)]
    // The logbook purchase holds the whole order: the row stays open.
    let small = run(
      entries: entries, transactions: [sale(1, quantity: 2, day: 4)],
      production: production(inflows, orders: [openOrder(1, remain: 2, issued: 3)]))
    #expect(small.orderUsages.isEmpty)
    #expect(small.changedEntries.map(\.soldQuantity) == [2])
    #expect(small.productionSales.isEmpty)

    // A larger order reaches the row; its sale fills the logbook first.
    let large = run(
      entries: entries, transactions: [sale(1, quantity: 4, day: 4)],
      production: production(inflows, orders: [openOrder(1, remain: 5, issued: 3)]))
    #expect(large.orderUsages == [10: .home])
    #expect(large.changedEntries.map(\.soldQuantity) == [3])
    #expect(large.productionSales.map(\.quantity) == [1])
  }

  @Test
  func anExclusionHoldsForARowFromAnOrder() {
    let excluded: Set<ProductionSaleReference> = [
      ProductionSaleReference(source: .market, characterID: seller, referenceID: 1)
    ]
    let result = run(
      transactions: [sale(1, quantity: 2, day: 4)],
      production: production(
        [openRow(10, available: 2, units: 5)], exclusions: excluded,
        orders: [openOrder(1, remain: 3, issued: 3)]))
    #expect(result.orderUsages == [10: .home])
    #expect(result.productionSales.isEmpty)
    #expect(result.unassignedProductionSales.map(\.isExcluded) == [true])
  }

  @Test
  func aSecondRunWithTheStoredUsageChangesNothing() {
    let transactions = [sale(1, quantity: 2, day: 4)]
    let orders = [openOrder(1, remain: 3, issued: 3)]
    let first = run(
      transactions: transactions,
      production: production([openRow(10, available: 2, units: 5)], orders: orders))
    #expect(first.orderUsages == [10: .home])
    #expect(first.productionSales.map(\.quantity) == [2])

    // The store now holds „Verkauf in Home Hub“ from the order: no longer
    // open for an order usage.
    let second = run(
      transactions: transactions,
      production: production(
        [inflow(10, available: 2, units: 5)], storedSales: first.productionSales,
        orders: orders))
    #expect(second.orderUsages.isEmpty)
    #expect(second.productionSales.isEmpty)
    #expect(second.unassignedProductionSales.isEmpty)
  }

  @Test
  func withoutReadableJobsNoOrderSetsAUsage() {
    var input = ProductionSaleReconciliationInput.unavailable
    input.openSellOrders = [openOrder(1, remain: 3, issued: 3)]
    input.inflows = [openRow(10, available: 2, units: 5)]
    let result = run(transactions: [sale(1, quantity: 2, day: 4)], production: input)
    #expect(result.salesPassSkipped)
    #expect(result.orderUsages.isEmpty)
  }

  // MARK: Journal pass

  @Test
  func singleTypeContractsGoOnlyToAllianceRowsWithTheirFee() throws {
    let journal = [
      contractPayment(7, contract: 55, amount: 3_000_000_000, day: 4),
      fee(1, contract: 55, refType: "contract_brokers_fee", amount: -30_000),
      fee(2, contract: 55, refType: "contract_sales_tax", amount: -60_000),
      // A deposit is refunded and no fee.
      fee(3, contract: 55, refType: "contract_deposit", amount: -1_000_000),
    ]
    let result = run(
      journal: journal,
      production: production(
        [
          inflow(10, available: 1, units: 5),
          inflow(20, available: 2, units: 2, usage: .sale(.alliance)),
          inflow(21, available: 3, units: 5, usage: .sale(.alliance)),
        ],
        items: [item(contract: 55, type: rhea, quantity: 3)]))
    #expect(result.productionSales.map(\.jobID) == [20, 21])
    #expect(result.productionSales.map(\.quantity) == [2, 1])
    #expect(result.productionSales.map(\.grossAmount) == [2_000_000_000, 1_000_000_000])
    #expect(result.productionSales.map(\.contractFee) == [60_000, 30_000])
    let first = try #require(result.productionSales.first)
    #expect(first.source == .contract && first.contractID == 55 && first.referenceID == 7)
    #expect(first.assignment == .fifo && first.isValid)
    #expect(first.netAmount(salesTaxRate: nil) == 1_999_940_000)
    #expect(result.unassignedProductionSales.isEmpty)

    // A combined deposit and sales tax booking hides the fee.
    let hidden = run(
      journal: [
        contractPayment(8, contract: 56, amount: 900, day: 4),
        fee(4, contract: 56, refType: "contract_deposit_sales_tax", amount: -50),
      ],
      production: production(
        [inflow(20, available: 2, units: 2, usage: .sale(.alliance))],
        items: [item(contract: 56, type: rhea, quantity: 1)]))
    let unknown = try #require(hidden.productionSales.first)
    #expect(unknown.contractFeeUnknown && unknown.contractFee == nil)
    #expect(unknown.isValid)
    #expect(unknown.netAmount(salesTaxRate: nil) == nil)
  }

  @Test
  func contractsWithoutOneTypeAndTransfersStayUnassigned() {
    let journal = [
      contractPayment(1, contract: 57, amount: 500, day: 3),
      contractPayment(2, contract: 58, amount: 600, day: 3),
      transfer(3, sender: 777, amount: 700, day: 4),
      transfer(4, sender: alt, amount: 800, day: 4),
      transfer(5, sender: nil, amount: 900, day: 4),
      transfer(
        6, sender: nil, amount: 1_000, day: 4,
        description: "Alt Pilot deposited cash into Seller's account"),
    ]
    let result = run(
      journal: journal,
      production: production(
        [inflow(20, available: 1, units: 5, usage: .sale(.alliance))],
        items: [
          item(contract: 57, record: 1, type: rhea, quantity: 1),
          item(contract: 57, record: 2, type: ark, quantity: 2),
        ]))
    #expect(result.productionSales.isEmpty)
    let listed = result.unassignedProductionSales
    #expect(listed.map(\.reference.referenceID) == [1, 2, 3, 5])
    #expect(
      listed.map(\.issue) == [
        .contractHasSeveralItems, .contractItemsUnavailable, .transferHasNoItem,
        .transferHasNoItem,
      ])
    #expect(listed.map(\.totalQuantity) == [3, nil, nil, nil])
    #expect(listed.map(\.senderKnown) == [true, true, true, false])
    #expect(listed.allSatisfy { $0.typeID == nil && $0.remainingQuantity == nil })
  }

  @Test
  func aSecondRunChangesNothing() {
    let transactions = [sale(1, quantity: 4, day: 5), sale(2, quantity: 1, day: 6)]
    let journal = [contractPayment(7, contract: 55, amount: 300, day: 5)]
    let items = [item(contract: 55, type: rhea, quantity: 3)]
    let inflows = [
      inflow(10, available: 2, units: 2),
      inflow(20, available: 2, units: 2, usage: .sale(.alliance)),
    ]
    let first = run(
      entries: [entry(purchased: 1, quantity: 1)], transactions: transactions,
      journal: journal, production: production(inflows, items: items))
    #expect(first.productionSales.map(\.quantity) == [2, 2])
    #expect(first.changedEntries.map(\.soldQuantity) == [1])

    let second = run(
      entries: first.changedEntries, transactions: transactions, journal: journal,
      production: production(inflows, storedSales: first.productionSales, items: items))
    #expect(second.changedEntries.isEmpty)
    #expect(second.productionSales.isEmpty)
    #expect(second.unassignedSales == first.unassignedSales)
    #expect(second.unassignedProductionSales == first.unassignedProductionSales)
    #expect(second.unassignedProductionSales.map(\.remainingQuantity) == [1, 1, 1])
  }

  @Test
  func withoutReadableJobsOnlyPurchasesAreImported() {
    let purchase = TradeWalletTransaction(
      characterID: seller, transactionID: 9, date: day(1), typeID: rhea, quantity: 3,
      unitPrice: 10, isBuy: true, clientID: 1, locationID: jita, journalRefID: nil,
      isPersonal: true)
    let result = run(
      transactions: [purchase, sale(1, quantity: 2, day: 5)],
      production: .unavailable)
    #expect(result.salesPassSkipped)
    #expect(result.changedEntries.map(\.walletLink?.transactionID) == [9])
    #expect(result.changedEntries.allSatisfy { $0.sales.isEmpty })
    #expect(result.unassignedSales.isEmpty && result.productionSales.isEmpty)
    #expect(run(transactions: [purchase], production: .none).salesPassSkipped == false)
  }

  // MARK: Contract fees and manual assignment

  @Test
  func contractFeesComeFromTheSellersJournalByContractID() {
    let fees = ProductionSaleReconciliation.contractFees([
      fee(1, contract: 55, refType: "contract_brokers_fee", amount: -10),
      fee(2, contract: 55, refType: "contract_sales_tax", amount: -20),
      fee(3, contract: 55, refType: "contract_brokers_fee", amount: 5),
      fee(4, contract: 56, refType: "contract_brokers_fee", amount: -1),
      fee(5, contract: 56, refType: "contract_deposit_sales_tax", amount: -9),
      fee(6, contract: 57, refType: "contract_sales_tax", amount: nil),
      fee(7, contract: 58, refType: "contract_deposit", amount: -100),
      fee(8, contract: 59, refType: "contract_brokers_fee", amount: -3, character: alt),
    ])
    #expect(
      fees == [
        ProductionContractKey(characterID: seller, contractID: 55): .known(30),
        ProductionContractKey(characterID: seller, contractID: 56): .unknown,
        ProductionContractKey(characterID: seller, contractID: 57): .unknown,
        ProductionContractKey(characterID: alt, contractID: 59): .known(3),
      ])
  }

  @Test
  func manualAssignmentChecksTheRowAndFreezesTheBrokerFee() throws {
    let fees: [OpportunityHubRole: TradeHubFees] = [
      .home: TradeHubFees(salesTaxRate: 0.036, brokerFeeRate: 0.015)
    ]
    let market = ProductionUnassignedSale(
      reference: ProductionSaleReference(source: .market, characterID: seller, referenceID: 1),
      date: day(5), typeID: rhea, totalQuantity: 4, remainingQuantity: 3, unitPrice: 1_000,
      hubRoles: [.home], kind: .listedSellOrder, kindSource: .detected, salesTaxPaid: 144)
    let row = inflow(10, available: 2, units: 5)
    let assigned = try #require(
      ProductionSaleAssigner.assign(market, to: row, openUnits: 2, fees: fees))
    #expect(assigned.quantity == 2 && assigned.grossAmount == 2_000)
    #expect(assigned.salesTaxPaid == 72 && assigned.brokerFee == 30)
    #expect(assigned.assignment == .manual && assigned.isValid)
    #expect(
      ProductionSaleAssigner.assign(market, to: row, openUnits: 5, quantity: 1, fees: fees)?
        .quantity == 1)
    // Wrong type, a running row, a row without sale usage, no open units.
    #expect(
      ProductionSaleAssigner.assign(
        market, to: inflow(11, type: ark, available: 2, units: 5), openUnits: 5) == nil)
    #expect(
      ProductionSaleAssigner.assign(market, to: inflow(12, available: nil, units: 5), openUnits: 5)
        == nil)
    #expect(
      ProductionSaleAssigner.assign(
        market, to: inflow(13, available: 2, units: 5, usage: .consumption), openUnits: 5) == nil)
    #expect(ProductionSaleAssigner.assign(market, to: row, openUnits: 0) == nil)

    // A booking without item units goes to one row as a whole.
    let several = ProductionUnassignedSale(
      reference: ProductionSaleReference(source: .contract, characterID: seller, referenceID: 7),
      date: day(5), contractID: 57, typeID: nil, totalQuantity: 3, remainingQuantity: nil,
      totalAmount: 900, contractFee: .known(15), issue: .contractHasSeveralItems)
    let alliance = inflow(20, available: 2, units: 4, usage: .sale(.alliance))
    #expect(ProductionSaleAssigner.assign(several, to: alliance, openUnits: 4) == nil)
    #expect(ProductionSaleAssigner.assign(several, to: alliance, openUnits: 4, quantity: 5) == nil)
    let whole = try #require(
      ProductionSaleAssigner.assign(several, to: alliance, openUnits: 4, quantity: 2))
    #expect(whole.quantity == 2 && whole.grossAmount == 900 && whole.contractFee == 15)
    #expect(whole.contractID == 57 && whole.isValid)
    let donation = ProductionUnassignedSale(
      reference: ProductionSaleReference(source: .transfer, characterID: seller, referenceID: 8),
      date: day(5), typeID: nil, totalQuantity: nil, remainingQuantity: nil, totalAmount: 50,
      issue: .transferHasNoItem)
    let transferSale = try #require(
      ProductionSaleAssigner.assign(donation, to: alliance, openUnits: 4, quantity: 1))
    #expect(transferSale.source == .transfer && transferSale.grossAmount == 50)
    #expect(transferSale.isValid)
  }

  // MARK: Fixtures

  private func run(
    entries: [TradeLogbookEntry] = [],
    transactions: [TradeWalletTransaction] = [],
    journal: [TradeWalletJournalEntry] = [],
    orders: [TradeWalletOrder] = [],
    context: TradeReconciliationContext? = nil,
    production: ProductionSaleReconciliationInput
  ) -> TradeReconciliationResult {
    TradeWalletReconciler.reconcile(
      entries: entries, transactions: transactions, journal: journal, orders: orders,
      context: context ?? self.context(), production: production)
  }

  private func context(
    logbookStart: Date? = nil,
    coalitionAt: Int64? = nil,
    archive: [TradeWalletLink: Int64] = [:]
  ) -> TradeReconciliationContext {
    TradeReconciliationContext(
      startDate: logbookStart ?? start,
      hubLocations: [.main: jita, .home: home, .coalition: coalitionAt ?? coalition],
      fees: [
        .main: TradeHubFees(salesTaxRate: 0.036, brokerFeeRate: 0.01),
        .home: TradeHubFees(salesTaxRate: 0.036, brokerFeeRate: 0.015),
        .coalition: TradeHubFees(salesTaxRate: 0.04, brokerFeeRate: 0.02),
      ],
      manufacturingTypeIDs: [],
      transportBases: [:],
      packagedVolumes: [:],
      typeNames: [rhea: "Rhea", ark: "Ark"],
      charactersWithOrders: [seller],
      productionSaleQuantities: archive,
      now: day(30))
  }

  private func production(
    _ inflows: [ProductionSaleInflow],
    start: Date? = nil,
    storedSales: [ProductionJobSale] = [],
    exclusions: Set<ProductionSaleReference> = [],
    archiveJournal: [TradeWalletJournalLink: Int64] = [:],
    items: [TradeWalletContractItem] = [],
    orders: [OpenSellOrder] = []
  ) -> ProductionSaleReconciliationInput {
    ProductionSaleReconciliationInput(
      startDate: start ?? self.start, inflows: inflows, storedSales: storedSales,
      exclusions: exclusions, archiveJournalQuantities: archiveJournal, contractItems: items,
      ownCharacters: [seller: "Seller", alt: "Alt Pilot"], openSellOrders: orders)
  }

  private func inflow(
    _ jobID: Int64,
    type: Int64? = nil,
    started: Double = 0,
    available: Double?,
    units: Int64?,
    usage: ProductionJobUsage = .sale(.hub(.home)),
    accepts: Bool = false
  ) -> ProductionSaleInflow {
    ProductionSaleInflow(
      jobID: jobID, typeID: type ?? rhea, startedAt: day(started),
      availableAt: available.map(day), units: units, usage: usage, acceptsOrderUsage: accepts)
  }

  /// A row without a stored usage whose suggestion is „Nicht festgelegt“.
  private func openRow(_ jobID: Int64, available: Double, units: Int64) -> ProductionSaleInflow {
    inflow(jobID, available: available, units: units, usage: .unassigned, accepts: true)
  }

  private func openOrder(
    _ id: Int64, remain: Int64, issued: Double, location: Int64? = nil
  ) -> OpenSellOrder {
    OpenSellOrder(
      characterID: seller, characterName: "Seller", orderID: id, typeID: rhea,
      locationID: location ?? home, price: 1_000, volumeRemain: remain, issued: day(issued))
  }

  private func entry(purchased: Double, quantity: Int64) -> TradeLogbookEntry {
    TradeLogbookEntry(
      createdAt: day(purchased), updatedAt: day(purchased), purchasedAt: day(purchased),
      typeID: rhea, typeName: "Rhea", quantity: quantity, buyUnitPrice: 10,
      buySide: .minSell, buyBrokerFeeRate: nil, sourceRole: .main, sourceLocationName: nil,
      targetRole: .home, targetLocationName: nil, plannedSellUnitPrice: nil,
      transportCostTotal: nil, salesTaxRate: nil, sellBrokerFeeRate: nil)
  }

  private func sale(
    _ id: Int64, quantity: Int64, price: Double = 100, day offset: Double
  ) -> TradeWalletTransaction {
    TradeWalletTransaction(
      characterID: seller, transactionID: id, date: day(offset), typeID: rhea,
      quantity: quantity, unitPrice: price, isBuy: false, clientID: 1, locationID: home,
      journalRefID: nil, isPersonal: true)
  }

  private func sellOrder() -> TradeWalletOrder {
    TradeWalletOrder(
      characterID: seller, orderID: 1, typeID: rhea, locationID: home, isBuy: false,
      price: 1_000, issued: day(0), duration: 90)
  }

  private func contractPayment(
    _ id: Int64, contract: Int64, amount: Double, day offset: Double
  ) -> TradeWalletJournalEntry {
    TradeWalletJournalEntry(
      characterID: seller, journalID: id, date: day(offset), refType: "contract_price",
      amount: amount, contextID: contract, contextIDType: "contract_id", tax: nil,
      description: nil, firstPartyID: 500, secondPartyID: seller)
  }

  private func fee(
    _ id: Int64, contract: Int64, refType: String, amount: Double?, character: Int64? = nil
  ) -> TradeWalletJournalEntry {
    TradeWalletJournalEntry(
      characterID: character ?? seller, journalID: 1_000 + id, date: day(1), refType: refType,
      amount: amount, contextID: contract, contextIDType: "contract_id", tax: nil,
      description: nil)
  }

  private func transfer(
    _ id: Int64, sender: Int64?, amount: Double, day offset: Double, description: String? = nil
  ) -> TradeWalletJournalEntry {
    TradeWalletJournalEntry(
      characterID: seller, journalID: id, date: day(offset), refType: "player_donation",
      amount: amount, contextID: nil, contextIDType: nil, tax: nil, description: description,
      firstPartyID: sender, secondPartyID: seller)
  }

  private func item(
    contract: Int64, record: Int64 = 1, type: Int64, quantity: Int64
  ) -> TradeWalletContractItem {
    TradeWalletContractItem(
      characterID: seller, contractID: contract, recordID: record, typeID: type,
      quantity: quantity, isIncluded: true)
  }
}
