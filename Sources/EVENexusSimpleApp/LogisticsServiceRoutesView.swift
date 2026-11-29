import EVENexusCore
import SwiftUI

/// Published Jump Freighter service routes in the logistics settings (owner
/// request 28.11.2026): the default charge mode, a sortable route table and
/// the route editor. Changes stay in the draft until the settings are saved.
struct JumpFreighterServiceRoutesPanel: View {
  @Binding var logistics: LogisticsConfiguration

  @State private var order = [KeyPathComparator(\JumpFreighterServiceRouteLine.groupKey)]
  @State private var selection: UUID?
  @State private var editorRequest: JumpFreighterServiceRouteEditorRequest?
  @State private var pendingDeletion: JumpFreighterServiceRoute?

  var body: some View {
    Panel(title: "Jump Freighter service routes") {
      Text(
        "Enter the routes of your hauling providers. A leg or comparison market set to Jump Freighter service uses the cheapest matching active route for its cargo: the start hub's solar system must be a pickup system and the destination hub's solar system a delivery system. Without a matching route the leg's own prices apply as a fallback."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
      Toggle("Charge the minimum price per contract", isOn: chargesMinimumBinding)
        .accessibilityIdentifier("settings.logistics.charge-minimum")
      Text(
        logistics.contractChargeMode == .singleContract
          ? "Every shipment pays at least the route's minimum price per contract, and the Profile courier rounds each contract up to 1,000,000 ISK. Trade, Hub opportunities, stock sale comparison and Reactions use this default; the Planner can change it per plan in step 1."
          : "Bundled freight: shipments pay only their proportional share, without minimum price and without the courier's 1,000,000 ISK rounding. A rush fee still counts in full per contract. The Planner can change it per plan in step 1."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
      HStack(spacing: DesignTokens.spacingSM) {
        Button("New route") {
          editorRequest = JumpFreighterServiceRouteEditorRequest(
            route: JumpFreighterServiceRoute(),
            isNew: true
          )
        }
        .accessibilityIdentifier("settings.logistics.service-route.new")
        Button("Edit") {
          if let route = selectedRoute {
            editorRequest = JumpFreighterServiceRouteEditorRequest(route: route, isNew: false)
          }
        }
        .disabled(selectedRoute == nil)
        Button("Duplicate") {
          if let route = selectedRoute {
            var copy = route
            copy.id = UUID()
            copy.name = AppLocalization.format("%@ (copy)", route.name)
            editorRequest = JumpFreighterServiceRouteEditorRequest(route: copy, isNew: true)
          }
        }
        .disabled(selectedRoute == nil)
        Button("Delete", role: .destructive) {
          pendingDeletion = selectedRoute
        }
        .disabled(selectedRoute == nil)
      }
      if logistics.serviceRoutes.isEmpty {
        Text("No routes yet. Add the routes of your providers with “New route”.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      } else {
        routeTable
      }
    }
    .sheet(item: $editorRequest) { request in
      JumpFreighterServiceRouteEditor(request: request) { saved in
        upsert(saved)
      }
      .marketStockHistoryHost()
    }
    .confirmationDialog(
      AppLocalization.format(
        "Delete the route %@?",
        pendingDeletion.map(JumpFreighterServiceRouteLine.displayName) ?? ""
      ),
      isPresented: Binding(
        get: { pendingDeletion != nil },
        set: { if !$0 { pendingDeletion = nil } }
      )
    ) {
      Button("Delete", role: .destructive) {
        if let pendingDeletion {
          logistics.serviceRoutes.removeAll { $0.id == pendingDeletion.id }
          if selection == pendingDeletion.id { selection = nil }
        }
        pendingDeletion = nil
      }
      Button("Cancel", role: .cancel) { pendingDeletion = nil }
    } message: {
      Text("The route leaves the draft; the saved configuration changes only when you save.")
    }
  }

  private var routeTable: some View {
    let lines = logistics.serviceRoutes.map(JumpFreighterServiceRouteLine.init)
      .sorted(using: order + [KeyPathComparator(\JumpFreighterServiceRouteLine.idKey)])
    return Table(lines, selection: $selection, sortOrder: $order) {
      Group {
        TableColumn("Status", value: \JumpFreighterServiceRouteLine.statusRank) { line in
          Text(JumpFreighterServiceRouteLine.statusText(line.route))
            .foregroundStyle(
              !line.route.isComplete
                ? DesignTokens.caution
                : line.route.isActive ? DesignTokens.positive : DesignTokens.textSecondary
            )
        }
        .width(min: 60, ideal: 75)
        TableColumn("Group", value: \JumpFreighterServiceRouteLine.groupKey) { line in
          Text(verbatim: line.route.group)
        }
        .width(min: 55, ideal: 75)
        TableColumn("Provider", value: \JumpFreighterServiceRouteLine.providerKey) { line in
          Text(verbatim: line.route.provider)
        }
        .width(min: 45, ideal: 50)
        TableColumn("Route", value: \JumpFreighterServiceRouteLine.nameKey) { line in
          Text(verbatim: JumpFreighterServiceRouteLine.displayName(line.route))
            .help(JumpFreighterServiceRouteLine.displayName(line.route))
        }
        .width(min: 80, ideal: 100)
        TableColumn("Pickup", value: \JumpFreighterServiceRouteLine.pickupKey) { line in
          systemsCell(line.route.pickupSystems, routeID: line.id, role: "pickup")
        }
        .width(min: 75, ideal: 95)
        TableColumn("Delivery", value: \JumpFreighterServiceRouteLine.deliveryKey) { line in
          systemsCell(line.route.deliverySystems, routeID: line.id, role: "delivery")
        }
        .width(min: 75, ideal: 95)
        TableColumn("ISK / m³", value: \JumpFreighterServiceRouteLine.rateKey) { line in
          numberCell(line.route.effectiveISKPerCubicMeter)
        }
        .width(min: 45, ideal: 50)
      }
      Group {
        TableColumn("Tax", value: \JumpFreighterServiceRouteLine.taxKey) { line in
          Text(
            line.route.effectiveCollateralRate.map {
              $0.formatted(.percent.precision(.fractionLength(0...2)))
            } ?? AppLocalization.text("Missing")
          )
          .monospacedDigit()
        }
        .width(min: 40, ideal: 45)
        TableColumn("Formula", value: \JumpFreighterServiceRouteLine.formulaRank) { line in
          Text(line.route.formula == .higherOfVolumeOrCollateral ? "Max" : "Sum")
            .help(Text(LocalizedStringKey(line.route.formula.displayName)))
        }
        .width(min: 40, ideal: 45)
        TableColumn("Max m³", value: \JumpFreighterServiceRouteLine.maximumVolumeKey) { line in
          numberCell(line.route.effectiveMaximumContractVolumeM3)
        }
        .width(min: 55, ideal: 60)
        TableColumn("Max collateral", value: \JumpFreighterServiceRouteLine.maximumCollateralKey) { line in
          optionalISKCell(line.route.maximumCollateral, missing: "No limit")
        }
        .width(min: 65, ideal: 85)
        TableColumn("Minimum price", value: \JumpFreighterServiceRouteLine.minimumKey) { line in
          optionalISKCell(line.route.minimumPrice, missing: "None")
        }
        .width(min: 65, ideal: 85)
        TableColumn("Rush", value: \JumpFreighterServiceRouteLine.rushKey) { line in
          optionalISKCell(line.route.rushFee, missing: "Unavailable")
        }
        .width(min: 65, ideal: 90)
      }
    }
    .frame(height: CGFloat(min(max(lines.count, 1), 8)) * 30 + 34)
    .accessibilityIdentifier("settings.logistics.service-routes")
  }

  @ViewBuilder
  private func systemsCell(
    _ systems: [JumpFreighterServiceRouteSystem],
    routeID: UUID,
    role: String
  ) -> some View {
    if systems.isEmpty {
      Text("Missing").foregroundStyle(DesignTokens.caution)
    } else {
      HStack(spacing: DesignTokens.spacingXS) {
        ForEach(systems.prefix(2)) { system in
          EVEEntityText(
            value: system.solarSystemName,
            font: .body,
            lineLimit: 1,
            accessibilityIdentifier:
              "settings.logistics.service-route.\(routeID).\(role).\(system.solarSystemID)"
          )
        }
        if systems.count > 2 {
          Text(verbatim: "+\(systems.count - 2)")
            .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      .help(systems.map(\.solarSystemName).joined(separator: ", "))
    }
  }

  private func numberCell(_ value: Double?, suffix: String = "") -> some View {
    Text(
      value.map { $0.formatted(.number.locale(AppLocalization.currentLanguage.locale)) + suffix }
        ?? AppLocalization.text("Missing")
    )
    .monospacedDigit()
  }

  /// Compact amount (e.g. "100 Mrd.") with the exact value as tooltip, so
  /// every column fits the settings width.
  private func optionalISKCell(_ value: Double?, missing: LocalizedStringKey) -> some View {
    Group {
      if let value {
        Text(verbatim: compactISK(value, maximumFractionDigits: 2))
          .monospacedDigit()
          .help(JumpFreighterServiceFormatting.isk(value))
      } else {
        Text(missing).foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  private var selectedRoute: JumpFreighterServiceRoute? {
    guard let selection else { return nil }
    return logistics.serviceRoutes.first { $0.id == selection }
  }

  private var chargesMinimumBinding: Binding<Bool> {
    Binding(
      get: { logistics.contractChargeMode == .singleContract },
      set: { logistics.contractChargeMode = $0 ? .singleContract : .bundledShare }
    )
  }

  private func upsert(_ route: JumpFreighterServiceRoute) {
    if let index = logistics.serviceRoutes.firstIndex(where: { $0.id == route.id }) {
      logistics.serviceRoutes[index] = route
    } else {
      logistics.serviceRoutes.append(route)
    }
    selection = route.id
  }
}

/// One table row with typed sort keys: missing values follow every known
/// value in ascending order; "no limit", "no minimum" and "rush unavailable"
/// count as missing. The route ID is the final tie-breaker.
struct JumpFreighterServiceRouteLine: Identifiable {
  let route: JumpFreighterServiceRoute

  var id: UUID { route.id }
  var idKey: String { route.id.uuidString }
  var groupKey: MissingLast<String> { Self.text(route.group) }
  var providerKey: MissingLast<String> { Self.text(route.provider) }
  var nameKey: MissingLast<String> { Self.text(route.name) }
  var pickupKey: MissingLast<String> {
    Self.text(route.pickupSystems.map(\.solarSystemName).joined(separator: ", "))
  }
  var deliveryKey: MissingLast<String> {
    Self.text(route.deliverySystems.map(\.solarSystemName).joined(separator: ", "))
  }
  var rateKey: MissingLast<Double> { MissingLast(value: route.effectiveISKPerCubicMeter) }
  var taxKey: MissingLast<Double> { MissingLast(value: route.effectiveCollateralRate) }
  var formulaRank: Int { route.formula == .higherOfVolumeOrCollateral ? 0 : 1 }
  var maximumVolumeKey: MissingLast<Double> {
    MissingLast(value: route.effectiveMaximumContractVolumeM3)
  }
  var maximumCollateralKey: MissingLast<Double> { MissingLast(value: route.maximumCollateral) }
  var minimumKey: MissingLast<Double> { MissingLast(value: route.minimumPrice) }
  var rushKey: MissingLast<Double> { MissingLast(value: route.rushFee) }
  /// Active and complete, inactive, incomplete.
  var statusRank: Int { !route.isComplete ? 2 : route.isActive ? 0 : 1 }

  private static func text(_ value: String) -> MissingLast<String> {
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    return MissingLast(value: trimmed.isEmpty ? nil : trimmed.localizedLowercase)
  }

  static func statusText(_ route: JumpFreighterServiceRoute) -> LocalizedStringKey {
    !route.isComplete ? "Incomplete" : route.isActive ? "Active" : "Inactive"
  }

  static func displayName(_ route: JumpFreighterServiceRoute) -> String {
    let trimmed = route.name.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? AppLocalization.text("Unnamed route") : trimmed
  }
}

enum JumpFreighterServiceFormatting {
  static func isk(_ value: Double) -> String {
    value.formatted(
      .number.precision(.fractionLength(0)).locale(AppLocalization.currentLanguage.locale)
    ) + " ISK"
  }
}

struct JumpFreighterServiceRouteEditorRequest: Identifiable {
  let route: JumpFreighterServiceRoute
  let isNew: Bool
  var id: UUID { route.id }
}

/// Sheet that edits one route of the draft.
struct JumpFreighterServiceRouteEditor: View {
  @Environment(\.dismiss) private var dismiss
  let request: JumpFreighterServiceRouteEditorRequest
  let onApply: (JumpFreighterServiceRoute) -> Void

  @State private var route: JumpFreighterServiceRoute
  @State private var rushAvailable: Bool
  @State private var rushFeeInput: Double?

  init(
    request: JumpFreighterServiceRouteEditorRequest,
    onApply: @escaping (JumpFreighterServiceRoute) -> Void
  ) {
    self.request = request
    self.onApply = onApply
    _route = State(initialValue: request.route)
    _rushAvailable = State(initialValue: request.route.rushFee != nil)
    _rushFeeInput = State(initialValue: request.route.rushFee)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
      Text(request.isNew ? "New route" : "Edit route")
        .appFont(.title2.bold())
      ScrollView {
        Form {
          Section {
            TextField("Provider", text: $route.provider)
            TextField("Group", text: $route.group)
            TextField("Route name", text: $route.name)
            Toggle("Active", isOn: $route.isActive)
          }
          Section("Pickup systems") {
            systemList(\.pickupSystems, role: "pickup")
          }
          Section("Delivery systems") {
            systemList(\.deliverySystems, role: "delivery")
            Button("Delivery = Pickup (both directions)") {
              route.deliverySystems = route.pickupSystems
            }
            .disabled(route.pickupSystems.isEmpty)
          }
          Section("Prices") {
            numberField("Rate", value: $route.iskPerCubicMeter, unit: "ISK / m³")
            numberField("Collateral tax", value: percentBinding($route.collateralRate), unit: "%")
            Picker("Formula", selection: $route.formula) {
              ForEach(JumpFreighterServiceFormula.allCases) { formula in
                Text(LocalizedStringKey(formula.displayName)).tag(formula)
              }
            }
            numberField(
              "Contract volume limit",
              value: Binding(
                get: { route.maximumContractVolumeM3 },
                set: {
                  route.maximumContractVolumeM3 =
                    $0 ?? LogisticsConfiguration.defaultMaximumContractVolumeM3
                }
              ),
              unit: "m³"
            )
            numberField(
              "Collateral limit per contract",
              value: $route.maximumCollateral,
              unit: "ISK"
            )
            numberField("Minimum price per contract", value: $route.minimumPrice, unit: "ISK")
            Toggle("Rush available", isOn: $rushAvailable)
            if rushAvailable {
              numberField("Rush fee per contract", value: $rushFeeInput, unit: "ISK")
            }
            Text(
              "Leave collateral limit and minimum price empty when the provider states none. The rush fee is added in full to every contract of a leg that uses rush."
            )
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
          }
        }
        .formStyle(.grouped)
      }
      if !applied.isComplete {
        Label(
          "Enter rate, collateral tax and at least one pickup and one delivery system; until then the route is not used.",
          systemImage: "exclamationmark.triangle.fill"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }
      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button("Apply") {
          onApply(applied)
          dismiss()
        }
        .keyboardShortcut(.defaultAction)
        .disabled(rushAvailable && rushFeeInput == nil)
        .accessibilityIdentifier("settings.logistics.service-route.apply")
      }
    }
    .padding(DesignTokens.spacingLG)
    .frame(minWidth: 620, minHeight: 640)
  }

  private var applied: JumpFreighterServiceRoute {
    var result = route
    result.rushFee = rushAvailable ? rushFeeInput : nil
    return result
  }

  @ViewBuilder
  private func systemList(
    _ keyPath: WritableKeyPath<JumpFreighterServiceRoute, [JumpFreighterServiceRouteSystem]>,
    role: String
  ) -> some View {
    ForEach(route[keyPath: keyPath]) { system in
      HStack {
        EVEEntityText(
          value: system.solarSystemName,
          accessibilityIdentifier:
            "settings.logistics.service-route.editor.\(role).\(system.solarSystemID)"
        )
        Spacer()
        Button("Remove") {
          route[keyPath: keyPath].removeAll { $0.solarSystemID == system.solarSystemID }
        }
      }
    }
    SolarSystemPicker(selectedName: "", selectedID: 0) { option in
      guard !route[keyPath: keyPath].contains(where: { $0.solarSystemID == option.id })
      else { return }
      route[keyPath: keyPath].append(
        JumpFreighterServiceRouteSystem(solarSystemID: option.id, solarSystemName: option.name)
      )
    }
  }

  private func numberField(
    _ title: LocalizedStringKey,
    value: Binding<Double?>,
    unit: String
  ) -> some View {
    LabeledContent(title) {
      HStack(spacing: DesignTokens.spacingSM) {
        TextField(
          title,
          value: value,
          format: .number.locale(AppLocalization.currentLanguage.locale)
        )
        .labelsHidden()
        .multilineTextAlignment(.trailing)
        .frame(width: DesignTokens.compactNumberWidth * 1.4)
        Text(verbatim: unit)
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  private func percentBinding(_ fraction: Binding<Double?>) -> Binding<Double?> {
    Binding(
      get: { fraction.wrappedValue.map { $0 * 100 } },
      set: { fraction.wrappedValue = $0.map { $0 / 100 } }
    )
  }
}

/// Simulates the price of one route like a provider's calculator.
struct JumpFreighterServiceCalculatorPanel: View {
  let logistics: LogisticsConfiguration

  @State private var routeID: UUID?
  @State private var volume: Double?
  @State private var collateral: Double?
  @State private var usesRush = false
  @State private var chargeModeOverride: LogisticsContractChargeMode?

  init(
    logistics: LogisticsConfiguration,
    routeID: UUID? = nil,
    volume: Double? = nil,
    collateral: Double? = nil,
    usesRush: Bool = false
  ) {
    self.logistics = logistics
    _routeID = State(initialValue: routeID)
    _volume = State(initialValue: volume)
    _collateral = State(initialValue: collateral)
    _usesRush = State(initialValue: usesRush)
  }

  var body: some View {
    Panel(title: "Route calculator") {
      Text(
        "Simulate a contract price like the provider's calculator. Inactive routes can be selected too; cargo above a route limit is split evenly into several contracts."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
      if routes.isEmpty {
        Text("Add a route above to use the calculator.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      } else {
        Picker("Route", selection: $routeID) {
          Text("Select a route").tag(UUID?.none)
          ForEach(routes) { route in
            Text(verbatim: label(route)).tag(Optional(route.id))
          }
        }
        .accessibilityIdentifier("settings.logistics.calculator.route")
        LabeledContent("Volume") {
          inputField(value: $volume, unit: "m³")
        }
        LabeledContent("Collateral") {
          inputField(value: $collateral, unit: "ISK")
        }
        HStack {
          Toggle("Rush delivery", isOn: $usesRush)
            .disabled(selectedRoute?.offersRush != true)
          if let selectedRoute, !selectedRoute.offersRush {
            Text("(unavailable for this route)")
              .foregroundStyle(DesignTokens.textSecondary)
          }
        }
        Toggle("Charge the minimum price per contract", isOn: chargesMinimumBinding)
        if let quote {
          result(quote)
        }
      }
    }
    .onChange(of: routeID) {
      if selectedRoute?.offersRush != true { usesRush = false }
    }
  }

  private var routes: [JumpFreighterServiceRoute] {
    logistics.serviceRoutes.sorted(by: JumpFreighterServiceRoute.displayOrder)
  }

  private var selectedRoute: JumpFreighterServiceRoute? {
    guard let routeID else { return nil }
    return logistics.serviceRoutes.first { $0.id == routeID }
  }

  private var chargeMode: LogisticsContractChargeMode {
    chargeModeOverride ?? logistics.contractChargeMode
  }

  private var chargesMinimumBinding: Binding<Bool> {
    Binding(
      get: { chargeMode == .singleContract },
      set: { chargeModeOverride = $0 ? .singleContract : .bundledShare }
    )
  }

  private var quote: JumpFreighterServiceQuote? {
    guard let selectedRoute else { return nil }
    return JumpFreighterServiceQuote.quote(
      route: selectedRoute,
      volumeM3: volume ?? 0,
      collateral: collateral ?? 0,
      usesRush: usesRush,
      chargeMode: chargeMode
    )
  }

  private func label(_ route: JumpFreighterServiceRoute) -> String {
    let name = JumpFreighterServiceRouteLine.displayName(route)
    let provider = route.provider.trimmingCharacters(in: .whitespacesAndNewlines)
    let base = provider.isEmpty ? name : "\(provider) · \(name)"
    return route.isActive ? base : AppLocalization.format("%@ (inactive)", base)
  }

  private func inputField(value: Binding<Double?>, unit: String) -> some View {
    HStack(spacing: DesignTokens.spacingSM) {
      TextField(
        "0",
        value: value,
        format: .number.locale(AppLocalization.currentLanguage.locale)
      )
      .multilineTextAlignment(.trailing)
      .frame(width: DesignTokens.compactNumberWidth * 1.4)
      Text(verbatim: unit)
        .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  @ViewBuilder
  private func result(_ quote: JumpFreighterServiceQuote) -> some View {
    ForEach(Array(quote.issues.enumerated()), id: \.offset) { _, issue in
      Label(issueText(issue, contracts: quote.contracts.count), systemImage: "info.circle")
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
    }
    if let contract = quote.contracts.first, let total = quote.total {
      Divider()
      LabeledContent("Contracts") {
        Text(verbatim: "\(quote.contracts.count)").monospacedDigit()
      }
      LabeledContent("Volume charge per contract") {
        Text(verbatim: JumpFreighterServiceFormatting.isk(contract.volumeCharge)).monospacedDigit()
      }
      LabeledContent("Collateral charge per contract") {
        Text(verbatim: JumpFreighterServiceFormatting.isk(contract.collateralCharge))
          .monospacedDigit()
      }
      if contract.minimumApplied {
        LabeledContent("Minimum price applied") {
          Text(verbatim: JumpFreighterServiceFormatting.isk(contract.price - contract.rushCharge))
            .monospacedDigit()
        }
      }
      if contract.rushCharge > 0 {
        LabeledContent("Rush per contract") {
          Text(verbatim: JumpFreighterServiceFormatting.isk(contract.rushCharge)).monospacedDigit()
        }
      }
      LabeledContent("Price per contract") {
        Text(verbatim: JumpFreighterServiceFormatting.isk(contract.price)).monospacedDigit()
      }
      LabeledContent("Total") {
        Text(verbatim: JumpFreighterServiceFormatting.isk(total))
          .appFont(.headline.monospacedDigit())
      }
      .accessibilityIdentifier("settings.logistics.calculator.total")
    }
  }

  private func issueText(_ issue: JumpFreighterServiceQuote.Issue, contracts: Int) -> String {
    switch issue {
    case .incompleteRoute:
      AppLocalization.text("The route is incomplete.")
    case .rushUnavailable:
      AppLocalization.text("Rush is unavailable on this route.")
    case .invalidInput:
      AppLocalization.text("Enter a valid volume and collateral.")
    case .exceedsMaximumVolume(let limit):
      AppLocalization.format(
        "Above the volume limit of %@ m³; split into %@ contracts.",
        limit.formatted(.number.locale(AppLocalization.currentLanguage.locale)),
        "\(contracts)"
      )
    case .exceedsMaximumCollateral(let limit):
      AppLocalization.format(
        "Above the collateral limit of %@; split into %@ contracts.",
        JumpFreighterServiceFormatting.isk(limit),
        "\(contracts)"
      )
    }
  }
}

/// Which service routes currently match a leg or comparison market.
struct JumpFreighterServiceMatchSummary: View {
  let logistics: LogisticsConfiguration
  let originSystemID: Int64?
  let destinationSystemID: Int64?
  let usesRush: Bool

  var body: some View {
    let matching = logistics.matchingServiceRoutes(
      originSystemID: originSystemID,
      destinationSystemID: destinationSystemID
    )
    let usable = matching.filter { !usesRush || $0.offersRush }
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      if originSystemID == nil || destinationSystemID == nil {
        Label(
          "The solar system of a hub on this leg is unknown; no route can match.",
          systemImage: "exclamationmark.triangle.fill"
        )
        .foregroundStyle(DesignTokens.caution)
      } else if !usable.isEmpty {
        Label(
          AppLocalization.format(
            "Matching routes: %@",
            usable.map(JumpFreighterServiceRouteLine.displayName).joined(separator: ", ")
          ),
          systemImage: "checkmark.circle.fill"
        )
        .foregroundStyle(DesignTokens.positive)
        Text("The cheapest route for the actual cargo is used.")
          .foregroundStyle(DesignTokens.textSecondary)
      } else if usesRush, !matching.isEmpty {
        Label(
          "No matching route offers rush; the fallback prices apply without rush.",
          systemImage: "exclamationmark.triangle.fill"
        )
        .foregroundStyle(DesignTokens.caution)
      } else {
        Label(
          "No matching active route; the fallback prices below apply.",
          systemImage: "info.circle"
        )
        .foregroundStyle(DesignTokens.textSecondary)
      }
    }
    .appFont(.caption)
  }
}
