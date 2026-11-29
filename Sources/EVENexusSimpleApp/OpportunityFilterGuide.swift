import EVENexusCore
import SwiftUI

/// Explanations of the hub opportunity filter cards (owner decision
/// 28.11.2026). The cards keep only their controls and warnings about the
/// current data; every explanation opens in one overlay from the button
/// beside Update.
enum OpportunityFilterGuide {
  /// One explained control. `label` names the control as the card shows it.
  struct Entry: Hashable, Sendable {
    let label: String?
    let text: String
  }

  /// One filter card: its title, the explanation that is also the card's
  /// tooltip, and explanations of single controls.
  struct Section: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let summary: String
    let details: [Entry]
  }

  static let panelTitle = "How the filters work"
  static let panelSummary =
    "Explanations of the filter cards. Warnings about missing or outdated data stay in the card."

  static let products = Section(
    id: "products",
    title: "Products",
    summary:
      "Select broad product families. Multiple choices within this card are combined with OR; this card is combined with Production class, Catalog and Result by AND. Changes filter the saved scan locally and do not start ESI or SDE work. Other preserves complete recipes that cannot be classified into one listed family.",
    details: []
  )

  static let productionClass = Section(
    id: "production-class",
    title: "Production class",
    summary:
      "Uses factual SDE meta-group and tech-level metadata to limit results to Tech I, Tech II, Tech III, faction, storyline or other. Multiple choices inside this card use OR; other active filter cards use AND. Missing metadata stays Other or unclassified and is never guessed from the item name. If the warning appears, update the SDE and run the Main Hub scan again before expecting exact class filtering.",
    details: []
  )

  static let catalog = Section(
    id: "catalog",
    title: "Catalog",
    summary:
      "Select one exact SDE category and group from the saved Main Hub scan. Category and group use AND with each other and with Product, Production class and Result. Changing them is a local list filter and does not refresh market or SDE data. All categories or All groups disables only that respective restriction.",
    details: []
  )

  static let result = Section(
    id: "result",
    title: "Result",
    summary:
      "Value limits rows by their already calculated profit state. Blueprint keeps rows whose Blueprint is offered at the Main Hub market, owned or on a public contract, or only rows where it is missing in all three; rows whose sources are not loaded appear only under All blueprints. Sorting remains controlled by the clickable table headings and missing values stay distinct from zero.",
    details: [
      Entry(
        label: "Blueprint",
        text:
          "Available: a BPO sell order at the Main Hub, an own BPO or BPC of any character, or a BPC or BPO contract in the selected contract regions. Missing: none of the three. Invention and Loyalty Store do not count."
      ),
      Entry(
        label: "Sort via a table heading",
        text: "Unavailable values stay after factual values in both directions."
      ),
    ]
  )

  static let minimumValues = Section(
    id: "minimum-values",
    title: "Minimum values",
    summary:
      "Minimum ROI, ISK per hour and profit use the market figures of the visible table, including the row's Runs, ME and TE. The switch chooses whether the profit slider compares the profit of the row or its daily profit potential. Drag a slider for steps or type an exact value. 0 disables a filter and keeps unavailable values visible; a positive value shows only rows whose known value reaches it.",
    details: [
      Entry(
        label: "Minimum average daily demand",
        text:
          "Uses the known multi-day average: zero disables the threshold and keeps unavailable averages; a positive number accepts only known averages at or above it."
      )
    ]
  )

  static let costs = Section(
    id: "costs",
    title: "Costs and budget",
    summary:
      "Market material replacement value, installation, Profile logistics, sales tax and broker fee are applied automatically from the saved scan and Profile. Blueprint allocation is optional: when enabled, every manufacturing row without its own BPC route is charged the median price per run of the BPC contracts in the selected contract regions; without such a contract the row is calculated without a Blueprint share and marked as BPC cost missing. Reactions have no Blueprint allocation. Maximum material purchases limits only new wallet cash for material shortfalls; Warehouse stock keeps its replacement value but does not consume this limit. Missing market, Warehouse, volume, fee or logistics data remains unavailable and is never replaced by zero.",
    details: [
      Entry(
        label: "Automatic calculation",
        text:
          "Material replacement value, installation, sales tax, broker fee and Profile logistics are applied automatically."
      ),
      Entry(
        label: "Own BPCs available",
        text:
          "Tech II/III, Loyalty Store, Faction and Storyline Blueprints exist only as BPCs. Their acquisition is priced with the cheapest available route: expected invention cost (Tech II/III), the cheapest attributable BPC contracts in the selected contract regions, or the Loyalty Store when a character has enough LP (ISK cost, required items and LP at the self-calculated LP value). Enable this when you already own the BPCs; the acquisition is then not priced and the optional Blueprint allocation (median of the BPC contracts) applies instead."
      ),
      Entry(
        label: "Build intermediates yourself",
        text:
          "Components, reaction products and other buildable inputs are costed from their materials down to bought raw materials, including the exact installation or reaction cost of each intermediate job. Each intermediate uses the cheaper of building and buying at the Main Hub. Intermediates use the Planner's default intermediate ME; reactions have no ME or TE. This remains an estimate: the Planner stays authoritative."
      ),
      Entry(
        label: "Include blueprint allocation",
        text:
          "Charges every manufacturing row without its own BPC route the median price per run of the BPC contracts in the selected contract regions, times the row's runs. Tech II/III, Loyalty Store, Faction and Storyline Blueprints keep their cheapest route. Without a BPC contract the row is calculated without a Blueprint share and marked as BPC cost missing."
      ),
      Entry(
        label: "Maximum material purchases (ISK)",
        text:
          "Limits new wallet cash for material shortfalls; Warehouse stock keeps its replacement value but does not consume this budget."
      ),
      Entry(
        label: nil,
        text: "Rows with unknown purchase coverage are excluded while the budget is active."
      ),
    ]
  )

  static let favorites = Section(
    id: "favorites",
    title: "Favorites",
    summary:
      "Favorites only keeps products that are marked with a star. The filter uses the saved candidate list locally and does not start a new Main Hub calculation.",
    details: [
      Entry(
        label: nil,
        text: "Starred products remain available across local filter changes."
      )
    ]
  )

  /// Same order as the cards: left to right, top to bottom.
  static let sections: [Section] = [
    products, productionClass, catalog, result, minimumValues, costs, favorites,
  ]

  static var allLocalizationKeys: [String] {
    [panelTitle, panelSummary]
      + sections.flatMap { section in
        [section.title, section.summary]
          + section.details.flatMap { [$0.label, $0.text].compactMap { $0 } }
      }
  }
}

/// Minimum width a filter column asks for before the row is stretched.
struct OpportunityFilterMinimumWidth: LayoutValueKey {
  static let defaultValue: CGFloat = 240
}

/// Splits the filter columns into rows (owner decision 28.11.2026): as few
/// rows as the width allows, the original order, the widest row as narrow as
/// possible, and every row stretched to the full width so no gap remains.
enum OpportunityFilterRows {
  static func rows(
    minimumWidths: [CGFloat],
    availableWidth: CGFloat,
    spacing: CGFloat
  ) -> [Range<Int>] {
    let count = minimumWidths.count
    guard count > 0 else { return [] }
    let available = max(0, availableWidth.isFinite ? availableWidth : .greatestFiniteMagnitude)
    func need(_ row: Range<Int>) -> CGFloat {
      minimumWidths[row].reduce(0, +) + spacing * CGFloat(row.count - 1)
    }
    // A single column always forms a row, even when it is wider than the space.
    func fits(_ row: Range<Int>) -> Bool {
      row.count == 1 || need(row) <= available
    }
    for rowCount in 1...count {
      var best: [Range<Int>]?
      var bestWidest = CGFloat.greatestFiniteMagnitude
      func split(from start: Int, remaining: Int, chosen: [Range<Int>]) {
        if remaining == 1 {
          let row = start..<count
          guard fits(row) else { return }
          let candidate = chosen + [row]
          let widest = candidate.map(need).max() ?? 0
          if widest < bestWidest {
            bestWidest = widest
            best = candidate
          }
          return
        }
        // Fuller earlier rows first, so on a tie the last row is the short one.
        for end in stride(from: count - remaining + 1, through: start + 1, by: -1) {
          let row = start..<end
          guard fits(row) else { continue }
          split(from: end, remaining: remaining - 1, chosen: chosen + [row])
        }
      }
      split(from: 0, remaining: rowCount, chosen: [])
      if let best { return best }
    }
    return (0..<count).map { $0..<($0 + 1) }
  }

  /// Widths of one row: the free space is shared in proportion to the
  /// minimum widths. A column wider than the space gets the whole width.
  static func widths(
    minimumWidths: [CGFloat],
    availableWidth: CGFloat,
    spacing: CGFloat
  ) -> [CGFloat] {
    guard !minimumWidths.isEmpty else { return [] }
    let available = max(0, availableWidth)
    let usable = max(0, available - spacing * CGFloat(minimumWidths.count - 1))
    let total = minimumWidths.reduce(0, +)
    guard total > 0, total <= usable else {
      return minimumWidths.count == 1
        ? [available]
        : minimumWidths.map { _ in usable / CGFloat(minimumWidths.count) }
    }
    return minimumWidths.map { $0 + (usable - total) * $0 / total }
  }
}

/// Places the filter columns side by side or below each other without gaps;
/// all columns of a row get the height of the tallest one.
struct OpportunityFilterColumnsLayout: Layout {
  var spacing: CGFloat

  func sizeThatFits(
    proposal: ProposedViewSize,
    subviews: Subviews,
    cache: inout ()
  ) -> CGSize {
    let minimums = minimumWidths(subviews)
    let width = proposedWidth(proposal, minimums: minimums)
    let rows = arrangement(subviews: subviews, minimums: minimums, width: width)
    let height =
      rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
    return CGSize(width: width, height: height)
  }

  func placeSubviews(
    in bounds: CGRect,
    proposal: ProposedViewSize,
    subviews: Subviews,
    cache: inout ()
  ) {
    let minimums = minimumWidths(subviews)
    var y = bounds.minY
    for row in arrangement(subviews: subviews, minimums: minimums, width: bounds.width) {
      var x = bounds.minX
      for (index, width) in zip(row.indices, row.widths) {
        subviews[index].place(
          at: CGPoint(x: x, y: y),
          anchor: .topLeading,
          proposal: ProposedViewSize(width: width, height: row.height)
        )
        x += width + spacing
      }
      y += row.height + spacing
    }
  }

  private struct Row {
    let indices: Range<Int>
    let widths: [CGFloat]
    let height: CGFloat
  }

  /// The declared minimum, raised to the column's own width (larger text),
  /// but never above one and a half times the minimum, so a long warning
  /// wraps instead of widening its column.
  private func minimumWidths(_ subviews: Subviews) -> [CGFloat] {
    subviews.map { subview in
      let declared = subview[OpportunityFilterMinimumWidth.self]
      let ideal = subview.sizeThatFits(.unspecified).width
      guard ideal.isFinite else { return declared }
      return max(declared, min(ideal, declared * 1.5))
    }
  }

  private func proposedWidth(_ proposal: ProposedViewSize, minimums: [CGFloat]) -> CGFloat {
    if let width = proposal.width, width.isFinite { return max(0, width) }
    return minimums.reduce(0, +) + spacing * CGFloat(max(0, minimums.count - 1))
  }

  private func arrangement(
    subviews: Subviews,
    minimums: [CGFloat],
    width: CGFloat
  ) -> [Row] {
    OpportunityFilterRows.rows(
      minimumWidths: minimums,
      availableWidth: width,
      spacing: spacing
    ).map { indices in
      let widths = OpportunityFilterRows.widths(
        minimumWidths: Array(minimums[indices]),
        availableWidth: width,
        spacing: spacing
      )
      let height =
        zip(indices, widths).map { index, columnWidth in
          subviews[index].sizeThatFits(
            ProposedViewSize(width: columnWidth, height: nil)
          ).height
        }.max() ?? 0
      return Row(indices: indices, widths: widths, height: height)
    }
  }
}

/// Which scan warnings are general notes for the data basis overlay (owner
/// decision 29.11.2026): information-level notes and the fixed Blueprint
/// cost rule. Every other warning stays visible above the calculator.
enum OpportunityScanNotes {
  static func isGeneralNote(_ warning: DomainWarning) -> Bool {
    warning.severity == .information
      || warning.code == ManufacturingOpportunityAnalyzer.blueprintCostScopeWarningCode
  }
}

/// Dims the opportunity workspace and shows one info panel, like the
/// Planner's info panel. ✕, Esc or a click beside the panel closes it. The
/// panel is as tall as its content and scrolls above 85 % of the area.
struct OpportunityInfoOverlay<Content: View>: View {
  @Binding var isPresented: Bool
  let title: String
  let subtitle: String
  let identifier: String
  @ViewBuilder let content: Content

  var body: some View {
    GeometryReader { proxy in
      ZStack {
        Color.black.opacity(0.45)
          .contentShape(Rectangle())
          .onTapGesture { isPresented = false }
          .accessibilityHidden(true)
        panel
          .frame(width: min(proxy.size.width * 0.8, 760))
          .frame(maxHeight: proxy.size.height * 0.85)
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
  }

  private var panel: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingMD) {
        Label(title, systemImage: "info.circle")
          .appFont(.title2.bold())
        Spacer(minLength: DesignTokens.spacingSM)
        Button {
          isPresented = false
        } label: {
          Image(systemName: "xmark")
        }
        .buttonStyle(.plain)
        .help(AppLocalization.text("Close"))
        .accessibilityLabel(AppLocalization.text("Close"))
      }
      Text(subtitle)
        .foregroundStyle(DesignTokens.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
      ViewThatFits(in: .vertical) {
        content
        ScrollView(.vertical) {
          content
            .padding(.trailing, DesignTokens.spacingSM)
        }
      }
    }
    .padding(DesignTokens.spacingMD)
    .background(
      RoundedRectangle(cornerRadius: DesignTokens.cardRadius).fill(DesignTokens.panel)
    )
    .overlay(
      RoundedRectangle(cornerRadius: DesignTokens.cardRadius)
        .stroke(DesignTokens.border)
    )
    .shadow(color: DesignTokens.panelShadow, radius: 18)
    .hudCornerBrackets()
    .background {
      Button("") { isPresented = false }
        .keyboardShortcut(.cancelAction)
        .opacity(0)
        .accessibilityHidden(true)
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier(identifier)
  }
}

/// One titled card inside an opportunity info panel; its text is selectable.
struct OpportunityInfoCard<Content: View>: View {
  let title: String
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title)
        .appFont(.headline)
        .foregroundStyle(DesignTokens.accent)
      content
    }
    .textSelection(.enabled)
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(DesignTokens.spacingSM)
    .background(DesignTokens.elevated)
    .overlay {
      RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
        .stroke(DesignTokens.border)
    }
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
  }
}

/// The filter explanations in the shared info panel.
struct OpportunityFilterGuideOverlay: View {
  @Binding var isPresented: Bool

  var body: some View {
    OpportunityInfoOverlay(
      isPresented: $isPresented,
      title: AppLocalization.text(OpportunityFilterGuide.panelTitle),
      subtitle: AppLocalization.text(OpportunityFilterGuide.panelSummary),
      identifier: "market-opportunities.filter-guide.panel"
    ) {
      VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
        ForEach(OpportunityFilterGuide.sections) { section in
          OpportunityInfoCard(title: AppLocalization.text(section.title)) {
            Text(AppLocalization.text(section.summary))
              .foregroundStyle(DesignTokens.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
            ForEach(section.details, id: \.self) { entry in
              VStack(alignment: .leading, spacing: 2) {
                if let label = entry.label {
                  Text(AppLocalization.text(label))
                    .appFont(.callout.bold())
                }
                Text(AppLocalization.text(entry.text))
                  .foregroundStyle(DesignTokens.textSecondary)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
          }
        }
      }
    }
  }
}
