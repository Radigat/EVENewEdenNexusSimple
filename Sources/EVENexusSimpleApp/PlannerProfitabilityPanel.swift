import EVENexusCore
import SwiftUI

enum PlannerSaleChoiceSortColumn: Hashable {
  case product, units, subtotal, landedCost, costPerUnit, minimumPrice
  case sale, revenue, profit, roi, status
}

enum PlannerAllianceSortColumn: Hashable {
  case product, units, price, fee, delivery
}

enum PlannerSaleSummarySortColumn: Hashable {
  case product, units, sale, revenue, cost, profit, roi
}

/// Missing values follow known ones ascending and precede them descending.
private func plannerSaleOrder<Value: Comparable>(_ lhs: Value?, _ rhs: Value?) -> Bool? {
  switch (lhs, rhs) {
  case (nil, nil): nil
  case (nil, _): false
  case (_, nil): true
  case (let lhs?, let rhs?): lhs == rhs ? nil : lhs < rhs
  }
}

private func plannerProfitColor(_ profit: Double?) -> Color {
  guard let profit else { return DesignTokens.textSecondary }
  return profit > 0 ? DesignTokens.positive : DesignTokens.negative
}

private func plannerNameOrder(_ lhs: String, _ rhs: String) -> Bool? {
  let order = lhs.localizedCaseInsensitiveCompare(rhs)
  return order == .orderedSame ? nil : order == .orderedAscending
}

/// A Planner end product: the shared item presentation with image and stock
/// history link when the plan resolved its type ID, otherwise the copyable
/// name alone (the produced root node owns the type ID, ITEM_PRESENTATION.md).
struct PlannerProductNameText: View {
  let name: String
  let typeID: Int64?
  var font: AppFont = .body

  var body: some View {
    if let typeID, typeID > 0 {
      EVEItemText(value: name, typeID: typeID, font: font, iconSize: 18)
    } else {
      EVEEntityText(value: name, font: font)
    }
  }
}

extension IndustryPlanSnapshot {
  /// Type ID of a request's produced root item, `nil` when unresolved.
  func productTypeID(for requestID: UUID) -> Int64? {
    topLevelProductNode(for: requestID)?.typeID
  }
}

/// A change to the portions of a split stack (owner decision 02.12.2026).
enum PlannerSalePortionChange {
  case add(PlannerSalePortion)
  case update(PlannerSalePortion)
  case remove(UUID)
}

/// Step 4's answer to "Profitable?": one row per product stack with its costs
/// and the selected sale or its split, the alliance prices and the owner's
/// decision when a selected sale earns no money.
struct PlannerProfitabilityPanel: View {
  let plan: IndustryPlanSnapshot
  let confirmedKey: String?
  /// Stacks (by their first line) whose lines are still in the input and can
  /// be taken out without leaving the input empty. Removing calculates the
  /// plan again.
  let removableRequestIDs: Set<UUID>
  /// True while a calculation runs; removing waits for it.
  let isRemovalPaused: Bool
  let onConfirm: (String) -> Void
  /// Removes every line of a stack.
  let onRemove: ([ProductionRequestLine]) -> Void
  let onChoose: (ProductionRequestLine, PlannerProfitabilityScenario) -> Void
  let onAllianceInput: (ProductionRequestLine, PlannerAllianceSaleInput) -> Void
  let onPortion: (ProductionRequestLine, PlannerSalePortionChange) -> Void

  private var profitability: PlannerProfitability { PlannerProfitability(plan: plan) }

  private var isCollective: Bool { profitability.products.count > 1 }

  private var usesStock: Bool { plan.materials.contains { $0.fromStock > 0 } }

  private var flaggedProducts: [PlannerProductProfitability] {
    profitability.products.filter { $0.verdict != .profitable }
  }

  var body: some View {
    Panel(title: "Profitable?") {
      verdictLabel
      PlannerSaleChoiceTable(
        plan: plan,
        removableRequestIDs: removableRequestIDs,
        isRemovalPaused: isRemovalPaused,
        onChoose: onChoose,
        onRemove: onRemove,
        onPortion: onPortion
      )
      if isCollective, usesStock {
        Text(
          "Stock goes to the upper product line first. The total stays the same, but the split between products depends on the order."
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }
      Divider()
      PlannerAllianceSaleTable(plan: plan, onApply: onAllianceInput)
      if profitability.needsDecision {
        decisionBlock
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("planner.profitability")
  }

  @ViewBuilder
  private var verdictLabel: some View {
    switch profitability.verdict {
    case .profitable:
      Label(
        AppLocalization.format(
          "Yes. Selected sales: %@ profit.",
          PlannerProductFormat.isk(profitability.totalProfit)
        ),
        systemImage: "checkmark.circle.fill"
      )
      .foregroundStyle(DesignTokens.positive)
    case .unprofitable:
      Label(
        "No. At least one selected sale makes no profit.",
        systemImage: "exclamationmark.triangle.fill"
      )
      .foregroundStyle(DesignTokens.negative)
    case .notCheckable:
      Label(
        "Not checkable. Prices are missing or costs are still provisional.",
        systemImage: "questionmark.circle.fill"
      )
      .foregroundStyle(DesignTokens.caution)
    }
  }

  private var removeHelp: LocalizedStringKey {
    isRemovalPaused
      ? "Available again when the running calculation ends."
      : "Removes every line of this product and calculates the plan again."
  }

  @ViewBuilder
  private var decisionBlock: some View {
    let key = profitability.confirmationKey(planID: plan.id)
    Divider()
    if isCollective {
      ForEach(flaggedProducts) { product in
        HStack(spacing: DesignTokens.spacingSM) {
          Image(systemName: "exclamationmark.triangle")
            .foregroundStyle(DesignTokens.caution)
            .accessibilityHidden(true)
          PlannerProductNameText(
            name: product.request.productName,
            typeID: plan.productTypeID(for: product.request.id)
          )
          Text(PlannerSaleChoiceTable.statusText(product.verdict))
            .foregroundStyle(DesignTokens.textSecondary)
          Spacer()
          if removableRequestIDs.contains(product.id) {
            Button("Remove") {
              onRemove(plan.saleStack(containing: product.id)?.requests ?? [product.request])
            }
              .disabled(isRemovalPaused)
              .help(Text(removeHelp))
              .accessibilityLabel(
                Text(
                  AppLocalization.format("Remove %@", product.request.productName)
                )
              )
          }
        }
      }
    }
    HStack(spacing: DesignTokens.spacingSM) {
      if confirmedKey == key {
        Label("You chose to produce anyway.", systemImage: "hand.thumbsup")
          .foregroundStyle(DesignTokens.textSecondary)
      } else {
        Text("Decide whether to produce anyway. Your decision applies to this calculation and these sales only.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        Spacer()
        Button("Produce anyway") { onConfirm(key) }
          .buttonStyle(.borderedProminent)
          .accessibilityIdentifier("planner.profitability.confirm")
      }
    }
  }
}

/// One row per product stack: all lines of one end product with their costs
/// and the sale selected for them (owner decision 02.12.2026). A split stack
/// shows its main sale and every portion in rows below it; revenue minus the
/// cost column is the profit of the same row.
struct PlannerSaleChoiceTable: View {
  let plan: IndustryPlanSnapshot
  /// Rows whose input lines can be taken out; see `PlannerProfitabilityPanel`.
  let removableRequestIDs: Set<UUID>
  let isRemovalPaused: Bool
  let onChoose: (ProductionRequestLine, PlannerProfitabilityScenario) -> Void
  let onRemove: ([ProductionRequestLine]) -> Void
  let onPortion: (ProductionRequestLine, PlannerSalePortionChange) -> Void

  @State private var sort = AppTableSortDescriptor(
    column: PlannerSaleChoiceSortColumn.product,
    direction: .ascending
  )

  private struct Row: Identifiable {
    let product: PlannerProductProfitability
    let stack: PlannerSaleStack?
    let costs: PlannerProductCosts?
    let units: Int64?
    let figures: PlannerSaleFigures
    var id: UUID { product.id }
    var selected: PlannerProfitabilityScenario? { product.selected }
    var requests: [ProductionRequestLine] { stack?.requests ?? [product.request] }
  }

  private var profitability: PlannerProfitability { PlannerProfitability(plan: plan) }

  private var rows: [Row] {
    let stacks = Dictionary(plan.saleStacks.map { ($0.id, $0) }, uniquingKeysWith: { lhs, _ in lhs })
    return profitability.products.map { product in
      let stack = stacks[product.id]
      let costs = stack.flatMap { plan.stackCosts($0) } ?? plan.productCosts(for: product.id)
      let units =
        product.units ?? costs?.units
        ?? plan.topLevelProductNode(for: product.id)?.requiredQuantity
      return Row(
        product: product,
        stack: stack,
        costs: costs,
        units: units,
        figures: PlannerSaleFigures(product: product, costs: costs)
      )
    }
  }

  private var sortedRows: [Row] {
    rows.sorted { lhs, rhs in
      let ascending: Bool? =
        switch sort.column {
        case .product:
          plannerNameOrder(lhs.product.request.productName, rhs.product.request.productName)
        case .units: plannerSaleOrder(lhs.units, rhs.units)
        case .subtotal:
          plannerSaleOrder(lhs.costs?.productionSubtotal, rhs.costs?.productionSubtotal)
        case .landedCost: plannerSaleOrder(lhs.figures.cost, rhs.figures.cost)
        case .costPerUnit: plannerSaleOrder(lhs.figures.costPerItem, rhs.figures.costPerItem)
        case .minimumPrice: plannerSaleOrder(lhs.figures.minimumPrice, rhs.figures.minimumPrice)
        case .sale:
          plannerSaleOrder(Self.saleTitle(lhs.product), Self.saleTitle(rhs.product))
        case .revenue: plannerSaleOrder(lhs.product.netRevenue, rhs.product.netRevenue)
        case .profit: plannerSaleOrder(lhs.product.profit, rhs.product.profit)
        case .roi: plannerSaleOrder(lhs.product.roi, rhs.product.roi)
        case .status:
          plannerSaleOrder(lhs.product.verdict.rawValue, rhs.product.verdict.rawValue)
        }
      guard let ascending else {
        return lhs.product.request.lineNumber < rhs.product.request.lineNumber
      }
      return sort.direction == .ascending ? ascending : !ascending
    }
  }

  static func statusText(_ verdict: PlannerProfitabilityVerdict) -> String {
    switch verdict {
    case .profitable: AppLocalization.text("Profitable")
    case .unprofitable: AppLocalization.text("Not profitable")
    case .notCheckable: AppLocalization.text("Not checkable")
    }
  }

  /// Verdict of one part of a split: the same rule as for a whole product.
  static func verdict(_ sale: PlannerProfitabilityScenario?) -> PlannerProfitabilityVerdict {
    guard let profit = sale?.finalProfit else { return .notCheckable }
    return profit > 0 ? .profitable : .unprofitable
  }

  /// The alliance sale has no scenario, so its market is its whole name.
  static func title(_ sale: PlannerProfitabilityScenario) -> String {
    let market = PlannerProductFormat.market(sale.market)
    guard let scenario = sale.scenario else { return market }
    return "\(market) · \(PlannerProductFormat.scenario(scenario))"
  }

  /// "Split sale" for a split stack, otherwise the selected sale.
  static func saleTitle(_ product: PlannerProductProfitability) -> String? {
    product.isSplit ? AppLocalization.text("Split sale") : product.selected.map(title)
  }

  /// "~" marks a value that still lacks a manual transport or contract fee.
  static func money(_ value: Double?, _ sale: PlannerProfitabilityScenario?) -> String {
    money(value, isProvisional: sale?.isProvisional == true)
  }

  static func money(_ value: Double?, isProvisional: Bool) -> String {
    let text = PlannerProductFormat.isk(value)
    return isProvisional && value != nil ? "~ \(text)" : text
  }

  private static func optionTitle(
    _ option: PlannerProfitabilityScenario,
    product: PlannerProductProfitability
  ) -> String {
    let title = AppLocalization.format(
      "%@ · profit: %@",
      title(option),
      money(option.profit, option)
    )
    return option == product.best
      ? AppLocalization.format("%@ (suggestion)", title) : title
  }

  /// A sum exists only when every product's value is known.
  private func total(_ value: (Row) -> Double?) -> Double? {
    var sum = 0.0
    for row in rows {
      guard let part = value(row), part.isFinite else { return nil }
      sum += part
    }
    return sum.isFinite ? sum : nil
  }

  var body: some View {
    ScrollView(.horizontal) {
      Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 6) {
        GridRow {
          header("Product", .product, alignment: .leading)
          header("Units", .units)
          header("Subtotal", .subtotal)
            .help(Text("Material, installation and BPC/BPO of this product."))
          header("Incl. delivery", .landedCost)
            .help(Text("All costs of this product for the selected sale, including transport."))
          header("Cost per item", .costPerUnit)
          header("Minimum price", .minimumPrice)
            .help(Text("The unit price at which the sold units exactly cover all costs and fees."))
          header("Sale", .sale, alignment: .leading)
          header("Net revenue", .revenue)
            .help(Text("Price times sold units, minus taxes and fees."))
          header("Profit", .profit)
          header("ROI", .roi)
          header("Status", .status, alignment: .leading)
          // Action column without data: nothing to sort.
          Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
        }
        .appFont(.caption.weight(.semibold))
        Divider()
        ForEach(sortedRows) { row in
          productRow(row)
          // The parts of a split keep their order below their stack.
          if row.product.isSplit {
            if let mainUnits = row.product.mainUnits, mainUnits > 0 {
              mainPartRow(row, units: mainUnits)
            }
            ForEach(row.product.portions) { part in
              portionRow(row, part: part)
            }
          }
        }
        if rows.count > 1 {
          Divider()
          GridRow {
            Text("Total").gridColumnAlignment(.leading)
            Text("")
            Text(PlannerProductFormat.isk(total { $0.costs?.productionSubtotal }))
            Text(PlannerProductFormat.isk(total(\.figures.cost)))
            Text("")
            Text("")
            Text("")
            Text(PlannerProductFormat.isk(profitability.totalRevenue))
            Text(PlannerProductFormat.isk(profitability.totalProfit))
              .foregroundStyle(plannerProfitColor(profitability.totalProfit))
            Text("")
            Text("")
            Text("")
          }
          .appFont(.body.monospacedDigit().weight(.semibold))
        }
      }
      .padding(.bottom, DesignTokens.spacingXS)
    }
    .accessibilityIdentifier("planner.sale-choice.table")
  }

  private func productRow(_ row: Row) -> some View {
    GridRow {
      PlannerProductNameText(
        name: row.product.request.productName,
        typeID: plan.productTypeID(for: row.product.request.id)
      )
      .gridColumnAlignment(.leading)
      Text(row.units.map { $0.formatted() } ?? AppLocalization.text("Unavailable"))
      Text(PlannerProductFormat.isk(row.costs?.productionSubtotal))
      Text(Self.money(row.figures.cost, isProvisional: row.product.isProvisional))
      Text(PlannerProductFormat.unitISK(row.figures.costPerItem))
      Text(row.product.isSplit ? "" : PlannerProductFormat.unitISK(row.figures.minimumPrice))
      Group {
        if row.product.isSplit {
          Text("Split sale")
            .help(Text("The rows below show each part of this stack."))
        } else {
          saleMenu(row)
        }
      }
      .gridColumnAlignment(.leading)
      Text(Self.money(row.product.netRevenue, isProvisional: row.product.isProvisional))
      Text(Self.money(row.product.profit, isProvisional: row.product.isProvisional))
        .foregroundStyle(plannerProfitColor(row.product.profit))
      Text(PlannerProductFormat.percent(row.product.roi))
      Text(Self.statusText(row.product.verdict))
        .foregroundStyle(
          row.product.verdict == .profitable
            ? DesignTokens.positive : DesignTokens.caution
        )
        .gridColumnAlignment(.leading)
      HStack(spacing: DesignTokens.spacingSM) {
        splitButton(row)
        removeButton(row)
      }
      .gridColumnAlignment(.leading)
    }
    .appFont(.body.monospacedDigit())
  }

  /// The main sale of a split stack: the units no portion takes.
  private func mainPartRow(_ row: Row, units: Int64) -> some View {
    let sale = row.selected
    let figures = PlannerSaleFigures(part: sale, units: units)
    return GridRow {
      partLabel("Main sale")
      Text(units.formatted())
      Text("")
      Text(Self.money(figures.cost, sale))
      Text(PlannerProductFormat.unitISK(figures.costPerItem))
      Text(PlannerProductFormat.unitISK(figures.minimumPrice))
      saleMenu(row)
        .gridColumnAlignment(.leading)
      Text(Self.money(sale?.netRevenue, sale))
      Text(Self.money(sale?.profit, sale))
        .foregroundStyle(plannerProfitColor(sale?.profit))
      Text(PlannerProductFormat.percent(sale?.roi))
      partStatus(sale)
      Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
    }
    .appFont(.callout.monospacedDigit())
  }

  private func portionRow(_ row: Row, part: PlannerSalePart) -> some View {
    let figures = PlannerSaleFigures(part: part.sale, units: part.units)
    return GridRow {
      partLabel("Portion")
      PlannerSalePortionUnitsField(
        productName: row.product.request.productName,
        units: part.units,
        maximum: part.units + (row.product.mainUnits ?? 0),
        isEditable: part.portion.market != .allianceMarket,
        onCommit: { units in
          var portion = part.portion
          portion.units = units
          onPortion(row.product.request, .update(portion))
        }
      )
      Text("")
      Text(Self.money(figures.cost, part.sale))
      Text(PlannerProductFormat.unitISK(figures.costPerItem))
      Text(PlannerProductFormat.unitISK(figures.minimumPrice))
      portionMenu(row, part: part)
        .gridColumnAlignment(.leading)
      Text(Self.money(part.sale.netRevenue, part.sale))
      Text(Self.money(part.sale.profit, part.sale))
        .foregroundStyle(plannerProfitColor(part.sale.profit))
      Text(PlannerProductFormat.percent(part.sale.roi))
      partStatus(part.sale)
      Button("Remove") { onPortion(row.product.request, .remove(part.id)) }
        .help(Text("Returns these units to the main sale."))
        .accessibilityIdentifier("planner.sale-portion.remove.\(part.id)")
        .gridColumnAlignment(.leading)
    }
    .appFont(.callout.monospacedDigit())
  }

  private func partLabel(_ title: LocalizedStringKey) -> some View {
    HStack(spacing: DesignTokens.spacingXS) {
      Image(systemName: "arrow.turn.down.right")
        .foregroundStyle(DesignTokens.textSecondary)
      Text(title)
        .foregroundStyle(DesignTokens.textSecondary)
    }
    .padding(.leading, DesignTokens.spacingMD)
    .gridColumnAlignment(.leading)
  }

  private func partStatus(_ sale: PlannerProfitabilityScenario?) -> some View {
    let verdict = Self.verdict(sale)
    return Text(Self.statusText(verdict))
      .foregroundStyle(verdict == .profitable ? DesignTokens.positive : DesignTokens.caution)
      .gridColumnAlignment(.leading)
  }

  private func removeHelp(_ row: Row) -> LocalizedStringKey {
    if rows.count <= 1 {
      return "The last product stays. Reset the Planner or edit step 2 to empty the plan."
    }
    if !removableRequestIDs.contains(row.id) {
      return "The input changed since the calculation. Recalculate first."
    }
    if isRemovalPaused {
      return "Available again when the running calculation ends."
    }
    return "Removes every line of this product and calculates the plan again."
  }

  private func removeButton(_ row: Row) -> some View {
    Button("Remove") { onRemove(row.requests) }
      .disabled(!removableRequestIDs.contains(row.id) || isRemovalPaused)
      .help(Text(removeHelp(row)))
      .accessibilityLabel(
        Text(AppLocalization.format("Remove %@", row.product.request.productName))
      )
      .accessibilityIdentifier("planner.sale-choice.remove.\(row.product.request.lineNumber)")
  }

  /// Hub sales a portion can use: every scenario the plan calculated.
  private var hubSales: [(market: PlannerTargetMarket, scenario: PriceScenario)] {
    PlannerTargetMarketSuggestion.scenarios(of: plan).compactMap { market, result in
      result.map { (market, $0.scenario) }
    }
  }

  /// Splitting starts with half of the main sale's units at the best other hub
  /// sale; the owner then sets the units and the sale.
  private func newPortion(_ row: Row) -> PlannerSalePortion? {
    guard let mainUnits = row.product.mainUnits, mainUnits >= 1,
      let units = row.units, units >= 2
    else { return nil }
    let main = row.selected
    let options = row.product.options.filter { $0.market != .allianceMarket }
    let target =
      options.first { $0.market != main?.market || $0.scenario != main?.scenario }
      ?? options.first
    let sale =
      target.map { ($0.market, $0.scenario ?? .listedSale) }
      ?? hubSales.first
    guard let sale else { return nil }
    return PlannerSalePortion(
      market: sale.0,
      scenario: sale.1,
      units: max(1, mainUnits / 2)
    )
  }

  @ViewBuilder
  private func splitButton(_ row: Row) -> some View {
    let portion = newPortion(row)
    Button("Split") {
      if let portion { onPortion(row.product.request, .add(portion)) }
    }
    .disabled(portion == nil)
    .help(
      Text(
        portion == nil
          ? "A stack of at least two units can be split while its main sale keeps units."
          : "Sells part of this stack another way. The main sale keeps the rest."
      )
    )
    .accessibilityLabel(
      Text(AppLocalization.format("Split %@", row.product.request.productName))
    )
    .accessibilityIdentifier("planner.sale-choice.split.\(row.product.request.lineNumber)")
  }

  /// Closed it names the sale only; open it shows each option's profit.
  private func saleMenu(_ row: Row) -> some View {
    Menu {
      ForEach(row.product.options) { option in
        Button {
          onChoose(row.product.request, option)
        } label: {
          Text(Self.optionTitle(option, product: row.product))
        }
      }
    } label: {
      Text(row.selected.map(Self.title) ?? AppLocalization.text("Not chosen"))
    }
    .fixedSize()
    .accessibilityLabel(
      Text(AppLocalization.format("Sale of %@", row.product.request.productName))
    )
    .accessibilityValue(
      Text(row.selected.map(Self.title) ?? AppLocalization.text("Not chosen"))
    )
    .accessibilityIdentifier("planner.sale-choice.\(row.product.request.lineNumber)")
  }

  /// A hub portion chooses among the hub sales; the alliance portion follows
  /// the alliance table below.
  @ViewBuilder
  private func portionMenu(_ row: Row, part: PlannerSalePart) -> some View {
    if part.portion.market == .allianceMarket {
      Text(Self.title(part.sale))
        .help(Text("Units and price come from the alliance market table."))
    } else {
      Menu {
        let sales = hubSales
        ForEach(sales.indices, id: \.self) { index in
          let sale = sales[index]
          Button {
            var portion = part.portion
            portion.market = sale.market
            portion.scenario = sale.scenario
            onPortion(row.product.request, .update(portion))
          } label: {
            Text(
              "\(PlannerProductFormat.market(sale.market)) · \(PlannerProductFormat.scenario(sale.scenario))"
            )
          }
        }
      } label: {
        Text(Self.title(part.sale))
      }
      .fixedSize()
      .accessibilityLabel(
        Text(AppLocalization.format("Sale of %@", row.product.request.productName))
      )
      .accessibilityIdentifier("planner.sale-portion.\(part.id)")
    }
  }

  private func header(
    _ title: LocalizedStringKey,
    _ column: PlannerSaleChoiceSortColumn,
    alignment: Alignment = .trailing
  ) -> some View {
    SortableTableHeader(
      title: title,
      column: column,
      sort: $sort,
      alignment: alignment
    )
  }
}

/// Units of one portion: typed or stepped between 1 and what the main sale
/// can give up. The alliance portion takes its units from the alliance table.
private struct PlannerSalePortionUnitsField: View {
  let productName: String
  let units: Int64
  let maximum: Int64
  let isEditable: Bool
  let onCommit: (Int64) -> Void

  @State private var text = ""

  private var locale: Locale { AppLocalization.currentLanguage.locale }

  var body: some View {
    if isEditable, maximum >= 1 {
      HStack(spacing: DesignTokens.spacingXS) {
        TextField("Units", text: $text)
          .textFieldStyle(.roundedBorder)
          .groupedNumberInput($text, allowsFraction: false)
          .frame(width: 70)
          .labelsHidden()
          .onSubmit(commit)
          .accessibilityLabel(Text(AppLocalization.format("Units of %@", productName)))
        Stepper(
          "Units",
          value: Binding(
            get: { units },
            set: { onCommit(min(max($0, 1), maximum)) }
          ),
          in: 1...maximum
        )
        .labelsHidden()
      }
      .onAppear { text = formatted(units) }
      .onChange(of: units) { text = formatted(units) }
    } else {
      Text(units.formatted())
    }
  }

  private func formatted(_ value: Int64) -> String {
    value.formatted(.number.locale(locale).grouping(.automatic))
  }

  /// An invalid entry returns to the saved units.
  private func commit() {
    guard case .value(let value) = PlannerAllianceInputParser.number(text, locale: locale),
      value >= 1, value < Double(Int64.max)
    else {
      text = formatted(units)
      return
    }
    let clamped = min(Int64(value), maximum)
    text = formatted(clamped)
    if clamped != units { onCommit(clamped) }
  }
}

/// The owner's alliance prices: one row per product stack. Applying a row with
/// all units makes the alliance the stack's main sale; fewer units sell that
/// portion to the alliance and leave the rest to the main sale (owner decision
/// 02.12.2026).
struct PlannerAllianceSaleTable: View {
  let plan: IndustryPlanSnapshot
  let onApply: (ProductionRequestLine, PlannerAllianceSaleInput) -> Void

  @State private var sort = AppTableSortDescriptor(
    column: PlannerAllianceSortColumn.product,
    direction: .ascending
  )

  private struct Row: Identifiable {
    let request: ProductionRequestLine
    let produced: Int64?
    let result: PlannerAllianceSaleResult?
    var id: UUID { request.id }
  }

  private var rows: [Row] {
    plan.saleStacks.map { stack in
      Row(
        request: stack.lead,
        produced: stack.units
          ?? plan.topLevelProductNode(for: stack.lead.id)?.requiredQuantity,
        result: plan.allianceSale(for: stack.lead.id)
      )
    }
  }

  private var sortedRows: [Row] {
    rows.sorted { lhs, rhs in
      let ascending: Bool? =
        switch sort.column {
        case .product: plannerNameOrder(lhs.request.productName, rhs.request.productName)
        case .units: plannerSaleOrder(Self.units(lhs), Self.units(rhs))
        case .price:
          plannerSaleOrder(lhs.result?.input.unitPrice, rhs.result?.input.unitPrice)
        case .fee: plannerSaleOrder(lhs.result?.input.feeRate, rhs.result?.input.feeRate)
        case .delivery:
          plannerNameOrder(Self.deliveryName(lhs), Self.deliveryName(rhs))
        }
      guard let ascending else { return lhs.request.lineNumber < rhs.request.lineNumber }
      return sort.direction == .ascending ? ascending : !ascending
    }
  }

  private static func units(_ row: Row) -> Int64? {
    row.result?.input.acceptedQuantity ?? row.produced
  }

  private static func deliveryName(_ row: Row) -> String {
    row.result?.input.deliveryHub.map(PlannerProductFormat.market)
      ?? AppLocalization.text("Production location")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text("Alliance market (manual)")
        .appFont(.subheadline.weight(.semibold))
      Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
        GridRow {
          header("Product", .product)
          header("Units", .units)
          header("Unit price (ISK)", .price)
          header("Fee (%)", .fee)
          header("Delivery", .delivery)
          Text("")
        }
        .appFont(.caption.weight(.semibold))
        Divider()
        ForEach(sortedRows) { row in
          PlannerAllianceSaleRow(
            request: row.request,
            productTypeID: plan.productTypeID(for: row.request.id),
            produced: row.produced,
            result: row.result,
            onApply: { onApply(row.request, $0) }
          )
        }
      }
      .fixedSize(horizontal: true, vertical: false)
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("planner.alliance.table")
  }

  private func header(
    _ title: LocalizedStringKey,
    _ column: PlannerAllianceSortColumn
  ) -> some View {
    SortableTableHeader(
      title: title,
      column: column,
      sort: $sort,
      alignment: .leading
    )
  }
}

private struct PlannerAllianceSaleRow: View {
  /// A prefilled assumption the owner can overwrite; no known market fee.
  private static let defaultFeePercent = "2"

  let request: ProductionRequestLine
  let productTypeID: Int64?
  let produced: Int64?
  let result: PlannerAllianceSaleResult?
  let onApply: (PlannerAllianceSaleInput) -> Void

  @State private var unitPriceText = ""
  @State private var unitsText = ""
  @State private var feeText = PlannerAllianceSaleRow.defaultFeePercent
  @State private var deliveryHub: PlannerTargetMarket?
  @State private var inputError: String?

  private var locale: Locale { AppLocalization.currentLanguage.locale }

  private var message: String? {
    inputError ?? result?.unavailableReason?.localizedUI
  }

  var body: some View {
    GridRow {
      PlannerProductNameText(name: request.productName, typeID: productTypeID)
      unitsControl
      TextField("Required", text: $unitPriceText)
        .textFieldStyle(.roundedBorder)
        .groupedNumberInput($unitPriceText)
        .frame(width: 170)
        .onSubmit(apply)
        .accessibilityLabel(Text(AppLocalization.format("Unit price of %@", request.productName)))
        .accessibilityIdentifier("planner.alliance.\(request.lineNumber).unit-price")
      TextField("Fee (%)", text: $feeText)
        .textFieldStyle(.roundedBorder)
        .frame(width: 60)
        .labelsHidden()
        .onSubmit(apply)
        .accessibilityLabel(Text(AppLocalization.format("Fee of %@", request.productName)))
        .accessibilityIdentifier("planner.alliance.\(request.lineNumber).fee")
      Picker("Delivery", selection: $deliveryHub) {
        Text("Production location").tag(PlannerTargetMarket?.none)
        ForEach(
          PlannerTargetMarket.allCases.filter { $0 != .allianceMarket },
          id: \.self
        ) { market in
          Text(PlannerProductFormat.market(market))
            .tag(PlannerTargetMarket?.some(market))
        }
      }
      .labelsHidden()
      .fixedSize()
      .accessibilityLabel(Text(AppLocalization.format("Delivery of %@", request.productName)))
      .accessibilityIdentifier("planner.alliance.\(request.lineNumber).delivery")
      Button("Apply", action: apply)
        .buttonStyle(.bordered)
        .accessibilityLabel(
          Text(AppLocalization.format("Apply alliance sale of %@", request.productName))
        )
        .accessibilityIdentifier("planner.alliance.\(request.lineNumber).apply")
    }
    .onAppear(perform: fillFields)
    if let message {
      GridRow {
        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
        Label(message, systemImage: "exclamationmark.triangle")
          .appFont(.caption)
          .foregroundStyle(inputError == nil ? DesignTokens.caution : DesignTokens.negative)
          .gridCellColumns(5)
      }
    }
  }

  /// The field never holds more than was produced; the arrows stay within 1 and that.
  private var unitsControl: some View {
    HStack(spacing: DesignTokens.spacingXS) {
      TextField("Units", text: $unitsText)
        .textFieldStyle(.roundedBorder)
        .groupedNumberInput($unitsText, allowsFraction: false)
        .frame(width: 70)
        .labelsHidden()
        .onChange(of: unitsText) {
          let limited = PlannerAllianceInputParser.limitedUnitsText(
            unitsText,
            produced: produced,
            locale: locale
          )
          if limited != unitsText { unitsText = limited }
        }
        .onKeyPress(.upArrow) { stepUnits(by: 1) }
        .onKeyPress(.downArrow) { stepUnits(by: -1) }
        .onSubmit(apply)
        .accessibilityLabel(Text(AppLocalization.format("Units of %@", request.productName)))
        .accessibilityIdentifier("planner.alliance.\(request.lineNumber).units")
      if let produced, produced >= 1 {
        Stepper(
          "Units",
          value: Binding(
            get: { currentUnits(produced: produced) },
            set: { unitsText = formattedUnits($0) }
          ),
          in: 1...produced
        )
        .labelsHidden()
        .accessibilityLabel(Text(AppLocalization.format("Units of %@", request.productName)))
        .accessibilityIdentifier("planner.alliance.\(request.lineNumber).units.stepper")
        Text(AppLocalization.format("of %@", produced.formatted()))
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  private func formattedUnits(_ units: Int64) -> String {
    units.formatted(.number.locale(locale).grouping(.automatic))
  }

  /// An empty field means all produced units, like the saved input.
  private func currentUnits(produced: Int64) -> Int64 {
    if case .value(let value) = PlannerAllianceInputParser.number(unitsText, locale: locale),
      value >= 1, value < Double(Int64.max)
    {
      return min(Int64(value), produced)
    }
    return produced
  }

  private func stepUnits(by delta: Int64) -> KeyPress.Result {
    guard let produced, produced >= 1 else { return .ignored }
    unitsText = formattedUnits(min(max(currentUnits(produced: produced) + delta, 1), produced))
    return .handled
  }

  private func fillFields() {
    let number = FloatingPointFormatStyle<Double>.number.locale(locale)
    let units = result?.input.acceptedQuantity ?? produced
    unitsText = units?.formatted(.number.locale(locale).grouping(.automatic)) ?? ""
    guard let input = result?.input else { return }
    unitPriceText = input.unitPrice.map { $0.formatted(number.grouping(.automatic)) } ?? ""
    feeText = input.feeRate.map { ($0 * 100).formatted(number.grouping(.never)) } ?? ""
    deliveryHub = input.deliveryHub
  }

  private func apply() {
    guard
      let input = PlannerAllianceInputParser.input(
        unitPrice: unitPriceText,
        acceptedQuantity: unitsText,
        feePercent: feeText,
        deliveryHub: deliveryHub,
        producedQuantity: produced,
        locale: locale
      )
    else {
      inputError = AppLocalization.text(
        "Check the alliance fields: price and fee must be numbers, the units a whole number from 1 to the produced quantity and the fee below 100 %."
      )
      return
    }
    inputError = nil
    onApply(input)
  }
}

enum PlannerProductCharacterSortColumn: Hashable {
  case product, units, location, character
}

/// Where a product is built and which kind of job that is.
struct PlannerProductLocation: Equatable {
  let structureID: UUID
  let pool: IndustrySlotPool
}

struct PlannerProductCharacterRow: Identifiable {
  let productName: String
  let lineNumber: Int
  var units: Int64
  let structureName: String?
  let options: [CharacterIdentity]
  let selectedID: Int64?
  var id: String { productName }
  var selectedName: String? { options.first { $0.id == selectedID }?.name }
}

/// Step 3: the products to build, each with the character who builds it.
/// A product can be removed here as long as another one stays; the plan is
/// then calculated again.
struct PlannerProductCharacterTable: View {
  let rows: [PlannerProductCharacterRow]
  /// True while a calculation runs; removing waits for it.
  let isRemovalPaused: Bool
  let onChoose: (Int64, String) -> Void
  let onRemove: (String) -> Void

  @State private var sort = AppTableSortDescriptor(
    column: PlannerProductCharacterSortColumn.product,
    direction: .ascending
  )

  private var sortedRows: [PlannerProductCharacterRow] {
    rows.sorted { lhs, rhs in
      let ascending: Bool? =
        switch sort.column {
        case .product: plannerNameOrder(lhs.productName, rhs.productName)
        case .units: plannerSaleOrder(lhs.units, rhs.units)
        case .location: plannerSaleOrder(lhs.structureName, rhs.structureName)
        case .character: plannerSaleOrder(lhs.selectedName, rhs.selectedName)
        }
      guard let ascending else { return lhs.lineNumber < rhs.lineNumber }
      return sort.direction == .ascending ? ascending : !ascending
    }
  }

  var body: some View {
    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
      GridRow {
        header("Product", .product)
        header("Units", .units)
        header("Production location", .location)
        header("Character", .character)
        // Action column without data: nothing to sort.
        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
      }
      .appFont(.caption.weight(.semibold))
      Divider()
      ForEach(sortedRows) { row in
        GridRow {
          EVEEntityText(value: row.productName, font: .body)
          Text(row.units.formatted())
            .appFont(.body.monospacedDigit())
          if let structureName = row.structureName {
            EVEEntityText(value: structureName, font: .body)
          } else {
            Text("Unavailable")
              .foregroundStyle(DesignTokens.textSecondary)
          }
          characterControl(row)
          removeButton(row)
        }
      }
    }
    .fixedSize(horizontal: true, vertical: false)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("planner.product-characters.table")
  }

  private var isLastProduct: Bool { rows.count <= 1 }

  private var removeHelp: LocalizedStringKey {
    if isLastProduct {
      return "The last product stays. Reset the Planner or edit step 2 to empty the plan."
    }
    if isRemovalPaused {
      return "Available again when the running calculation ends."
    }
    return "Removes every line of this product and calculates the plan again."
  }

  private func removeButton(_ row: PlannerProductCharacterRow) -> some View {
    Button("Remove") { onRemove(row.productName) }
      .disabled(isLastProduct || isRemovalPaused)
      .help(Text(removeHelp))
      .accessibilityLabel(Text(AppLocalization.format("Remove %@", row.productName)))
      .accessibilityIdentifier("planner.product-remove.\(row.lineNumber)")
  }

  @ViewBuilder
  private func characterControl(_ row: PlannerProductCharacterRow) -> some View {
    if let selectedID = row.selectedID {
      HStack(spacing: DesignTokens.spacingSM) {
        Picker(
          "Character",
          selection: Binding(
            get: { selectedID },
            set: { onChoose($0, row.productName) }
          )
        ) {
          ForEach(row.options) { character in
            Text(character.name).tag(character.id)
          }
        }
        .labelsHidden()
        .fixedSize()
        .accessibilityLabel(Text(AppLocalization.format("Character of %@", row.productName)))
        .accessibilityIdentifier("planner.product-character.\(row.lineNumber)")
        if let name = row.selectedName {
          EVEEntityText(value: name, font: .caption)
        }
      }
    } else {
      Text("No character")
        .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func header(
    _ title: LocalizedStringKey,
    _ column: PlannerProductCharacterSortColumn
  ) -> some View {
    SortableTableHeader(
      title: title,
      column: column,
      sort: $sort,
      alignment: .leading
    )
  }
}

/// Step 8: the read-only result of the choices made in step 4.
struct PlannerSaleSummaryPanel: View {
  let plan: IndustryPlanSnapshot
  let onChangeSale: () -> Void

  @State private var sort = AppTableSortDescriptor(
    column: PlannerSaleSummarySortColumn.product,
    direction: .ascending
  )

  private struct Row: Identifiable {
    let product: PlannerProductProfitability
    let units: Int64?
    let figures: PlannerSaleFigures
    var id: UUID { product.id }
    var selected: PlannerProfitabilityScenario? { product.selected }
  }

  private var profitability: PlannerProfitability { PlannerProfitability(plan: plan) }

  private var rows: [Row] {
    let stacks = Dictionary(plan.saleStacks.map { ($0.id, $0) }, uniquingKeysWith: { lhs, _ in lhs })
    return profitability.products.map { product in
      let costs = stacks[product.id].flatMap { plan.stackCosts($0) }
        ?? plan.productCosts(for: product.id)
      let units =
        product.units ?? costs?.units
        ?? plan.topLevelProductNode(for: product.id)?.requiredQuantity
      return Row(
        product: product,
        units: units,
        figures: PlannerSaleFigures(product: product, costs: costs)
      )
    }
  }

  private var sortedRows: [Row] {
    rows.sorted { lhs, rhs in
      let ascending: Bool? =
        switch sort.column {
        case .product:
          plannerNameOrder(lhs.product.request.productName, rhs.product.request.productName)
        case .units: plannerSaleOrder(lhs.units, rhs.units)
        case .sale:
          plannerSaleOrder(
            PlannerSaleChoiceTable.saleTitle(lhs.product),
            PlannerSaleChoiceTable.saleTitle(rhs.product)
          )
        case .revenue: plannerSaleOrder(lhs.product.netRevenue, rhs.product.netRevenue)
        case .cost: plannerSaleOrder(lhs.figures.cost, rhs.figures.cost)
        case .profit: plannerSaleOrder(lhs.product.profit, rhs.product.profit)
        case .roi: plannerSaleOrder(lhs.product.roi, rhs.product.roi)
        }
      guard let ascending else {
        return lhs.product.request.lineNumber < rhs.product.request.lineNumber
      }
      return sort.direction == .ascending ? ascending : !ascending
    }
  }

  var body: some View {
    Panel(title: "Summary") {
      Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 6) {
        GridRow {
          header("Product", .product, alignment: .leading)
          header("Units", .units)
          header("Sale", .sale, alignment: .leading)
          header("Net revenue", .revenue)
          header("Costs", .cost)
          header("Profit", .profit)
          header("ROI", .roi)
        }
        .appFont(.caption.weight(.semibold))
        Divider()
        ForEach(sortedRows) { row in
          GridRow {
            PlannerProductNameText(
              name: row.product.request.productName,
              typeID: plan.productTypeID(for: row.product.request.id)
            )
            .gridColumnAlignment(.leading)
            Text(row.units.map { $0.formatted() } ?? AppLocalization.text("Unavailable"))
            Text(
              PlannerSaleChoiceTable.saleTitle(row.product) ?? AppLocalization.text("Not chosen")
            )
            .gridColumnAlignment(.leading)
            Text(money(row.product.netRevenue, row.product))
            Text(money(row.figures.cost, row.product))
            Text(money(row.product.profit, row.product))
              .foregroundStyle(plannerProfitColor(row.product.profit))
            Text(PlannerProductFormat.percent(row.product.roi))
          }
          .appFont(.body.monospacedDigit())
          // The parts of a split keep their order below their stack.
          if row.product.isSplit {
            if let units = row.product.mainUnits, units > 0 {
              partRow(units: units, sale: row.selected)
            }
            ForEach(row.product.portions) { part in
              partRow(units: part.units, sale: part.sale)
            }
          }
        }
        if rows.count > 1 {
          Divider()
          GridRow {
            Text("Total").gridColumnAlignment(.leading)
            Text("")
            Text("")
            Text(PlannerProductFormat.isk(profitability.totalRevenue))
            Text(PlannerProductFormat.isk(profitability.totalCost))
            Text(PlannerProductFormat.isk(profitability.totalProfit))
              .foregroundStyle(plannerProfitColor(profitability.totalProfit))
            Text("")
          }
          .appFont(.body.monospacedDigit().weight(.semibold))
        }
      }
      Button("Change sale", action: onChangeSale)
        .accessibilityIdentifier("planner.summary.change-sale")
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("planner.summary")
  }

  private func money(_ value: Double?, _ product: PlannerProductProfitability) -> String {
    PlannerSaleChoiceTable.money(value, isProvisional: product.isProvisional)
  }

  private func partRow(units: Int64, sale: PlannerProfitabilityScenario?) -> some View {
    GridRow {
      Image(systemName: "arrow.turn.down.right")
        .foregroundStyle(DesignTokens.textSecondary)
        .padding(.leading, DesignTokens.spacingMD)
        .gridColumnAlignment(.leading)
      Text(units.formatted())
      Text(sale.map(PlannerSaleChoiceTable.title) ?? AppLocalization.text("Not chosen"))
        .foregroundStyle(DesignTokens.textSecondary)
        .gridColumnAlignment(.leading)
      Text(PlannerSaleChoiceTable.money(sale?.netRevenue, sale))
      Text(PlannerSaleChoiceTable.money(sale?.totalCost, sale))
      Text(PlannerSaleChoiceTable.money(sale?.profit, sale))
        .foregroundStyle(plannerProfitColor(sale?.profit))
      Text(PlannerProductFormat.percent(sale?.roi))
    }
    .appFont(.callout.monospacedDigit())
  }

  private func header(
    _ title: LocalizedStringKey,
    _ column: PlannerSaleSummarySortColumn,
    alignment: Alignment = .trailing
  ) -> some View {
    SortableTableHeader(
      title: title,
      column: column,
      sort: $sort,
      alignment: alignment
    )
  }
}
