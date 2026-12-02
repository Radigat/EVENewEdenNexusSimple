import AppKit
import EVENexusCore
import SwiftData
import SwiftUI

private struct HistoricalPlanPresentation {
  let sequenceNumber: Int
  let recordedAt: Date
  let productName: String
  let productTypeID: Int64?
  let runs: Int64
  let materialEfficiency: Int
  let timeEfficiency: Int
  let systemName: String
  let units: Int64
  let plan: IndustryPlanSnapshot
}

enum PlannerSaleHub: String, CaseIterable {
  case main
  case home
  case coalition
}

enum PlannerFinanceSection: String, CaseIterable {
  case materials
  case warehouse
  case blueprints
  case installation
  case inboundLogistics
  case productionSubtotal
  case landedProductionCost
  case costPerItem
}

enum PlannerCalculationPhase: Equatable, CaseIterable {
  case preparing
  case resolvingBlueprints
  case applyingBlueprintEfficiencies
  case calculating
  case saving
  case cancelling

  var title: LocalizedStringKey {
    switch self {
    case .preparing:
      "Preparing the Planner calculation…"
    case .resolvingBlueprints:
      "Resolving BPO/BPC sources…"
    case .applyingBlueprintEfficiencies:
      "Applying BPO/BPC efficiencies…"
    case .calculating:
      "Calculating the production plan…"
    case .saving:
      "Saving the new active plan…"
    case .cancelling:
      "Cancelling the Planner calculation…"
    }
  }
}

/// Locale-aware parsing of the manual alliance-sale fields (P11). Empty text
/// means "not entered"; invalid text is reported instead of becoming zero.
enum PlannerAllianceInputParser {
  enum Field: Equatable { case empty, value(Double), invalid }

  static func number(_ text: String, locale: Locale) -> Field {
    let grouping = locale.groupingSeparator ?? ","
    let decimal = locale.decimalSeparator ?? "."
    let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
      .replacingOccurrences(of: " ", with: "")
      .replacingOccurrences(of: "\u{00A0}", with: "")
      .replacingOccurrences(of: grouping, with: "")
      .replacingOccurrences(of: decimal, with: ".")
    guard !normalized.isEmpty else { return .empty }
    guard let value = Double(normalized), value.isFinite, value >= 0 else {
      return .invalid
    }
    return .value(value)
  }

  /// Regroups typed number text while editing (`GroupedNumberText`).
  static func groupedEditingText(
    _ text: String,
    locale: Locale,
    allowsFraction: Bool = true
  ) -> String {
    GroupedNumberText.editingText(text, locale: locale, allowsFraction: allowsFraction)
  }

  /// The units text limited to 1...produced while typing. An empty field stays
  /// empty, because it means all produced units.
  static func limitedUnitsText(
    _ text: String,
    produced: Int64?,
    locale: Locale
  ) -> String {
    guard let produced, produced >= 1,
      case .value(let value) = number(text, locale: locale)
    else { return text }
    guard value < 1 || value > Double(produced) else { return text }
    let limit = value < 1 ? 1 : produced
    return limit.formatted(.number.locale(locale).grouping(.automatic))
  }

  /// Builds the input; `nil` when a field is invalid. The fee text is a
  /// percentage (5 means 5 %).
  static func input(
    unitPrice: String,
    acceptedQuantity: String,
    feePercent: String,
    deliveryHub: PlannerTargetMarket?,
    producedQuantity: Int64? = nil,
    locale: Locale
  ) -> PlannerAllianceSaleInput? {
    var input = PlannerAllianceSaleInput(deliveryHub: deliveryHub)
    switch number(unitPrice, locale: locale) {
    case .empty: input.unitPrice = nil
    case .value(let value): input.unitPrice = value
    case .invalid: return nil
    }
    switch number(acceptedQuantity, locale: locale) {
    case .empty: input.acceptedQuantity = nil
    case .value(let value):
      guard value >= 1, value == value.rounded(), value < Double(Int64.max)
      else { return nil }
      if let producedQuantity, value > Double(producedQuantity) { return nil }
      // The complete output stays `nil`, so a recalculated plan with another
      // quantity is still sold in full.
      input.acceptedQuantity =
        Int64(value) == producedQuantity ? nil : Int64(value)
    case .invalid: return nil
    }
    switch number(feePercent, locale: locale) {
    case .empty: input.feeRate = nil
    case .value(let value):
      guard value < 100 else { return nil }
      input.feeRate = value / 100
    case .invalid: return nil
    }
    return input
  }
}

extension ProductionInputErrorReason {
  /// The parser message in the app language, with the limits in its number
  /// format.
  var localizedUI: String { localized(in: AppLocalization.currentLanguage) }

  func localized(in language: AppLanguage) -> String {
    text(format: language.localized(format), locale: language.locale)
  }
}

/// Builds its content in a body pass of its own instead of inline in the
/// parent's body. The value stores only the closure, so the parent's view
/// type stays small, and SwiftUI starts the content from a shallow stack.
///
/// The Planner needs this: a plan snapshot is about 17 KB inline, and an
/// unoptimised Debug build keeps several copies of every nested view value on
/// the main-thread stack. Built inline, opening all sale paths of a single
/// product overflowed that stack (`EXC_BAD_ACCESS` in `___chkstk_darwin`,
/// 09.11.2026). Multi-view content lays out like the inline content.
struct DeferredViewBody<Content: View>: View {
  private let content: () -> Content

  init(@ViewBuilder content: @escaping () -> Content) {
    self.content = content
  }

  var body: some View { content() }
}

struct PlannerView: View {
  @EnvironmentObject private var consolidation: ConsolidationController
  @Binding var historicalPlannerRequest: HistoricalPlannerRequest?
  @Binding var launchRequest: PlannerLaunchRequest?
  /// Build link (hammer) click from another area; preselects the product
  /// adder instead of appending a line.
  @Binding var buildRequest: PlannerBuildRequest?
  let runtime: RuntimeState
  let onOpenDataSettings: (DataSettingsSection) -> Void
  @ObservedObject private var featureState: RuntimeFeatureState
  @State private var adderPreselection: PlannerAdderPreselection?
  @Environment(\.modelContext) private var modelContext
  @Query(filter: #Predicate<StoredPlan> { $0.isActive })
  private var activePlans: [StoredPlan]
  @Query(
    filter: #Predicate<StoredPlannerDraft> {
      $0.key == "primary"
    })
  private var plannerDrafts: [StoredPlannerDraft]
  @Query
  private var productionOverviewRows: [StoredProductionOverviewRow]
  @Query(sort: \StoredCharacter.characterName)
  private var storedCharacters: [StoredCharacter]
  @Query(sort: \StoredStockTarget.typeName)
  private var stockTargets: [StoredStockTarget]
  @State private var input = ""
  @State private var manualStockInput = ""
  @AppStorage("planner.disclosure.manual-stock", store: AppDefaults.store)
  private var isManualStockExpanded = false
  @State private var parseResult = ProductionInputParser.parse("")
  @AppStorage("planner.disclosure.warnings", store: AppDefaults.store)
  private var areWarningsExpanded = false
  @State private var isJobScheduleExpanded = false
  @State private var hasRestoredState = false
  @State private var persistenceMessage: String?
  @State private var persistenceError: String?
  @State private var shoppingListCopyStatus: ShoppingListCopyStatus?
  @State private var assetWarehouse = AssetWarehouse(inventories: [])
  @State private var warehouseFactualQuantities: [Int64: Int64] = [:]
  @State private var isPreparingAssetWarehouse = false
  @AppStorage(
    "asset.inventory.include-corporation-hangars",
    store: AppDefaults.store
  )
  private var includeCorporationHangars = false
  @State private var calculationScheduler = PlannerCalculationScheduler()
  @State private var calculatedAutomaticKey: PlannerAutomaticCalculationKey?
  @State private var completedAutomaticKey: PlannerAutomaticCalculationKey?
  @State private var calculationStartedThisSession = false
  @State private var plannerStep = PlannerStep.settings
  @State private var hasChosenStartStep = false
  /// The calculation whose failed profitability check the owner accepted.
  @State private var confirmedProfitabilityKey: String?
  @State private var unknownProductNames: Set<String> = []
  @AppStorage("planner.use-stock", store: AppDefaults.store)
  private var usesStock = true
  @State private var calculationPhase: PlannerCalculationPhase?
  @State private var supersededActivePlanIDs: Set<UUID> = []
  @State private var blueprintTree: ManufacturingProductionTreeSnapshot?
  @State private var blueprintActions: [Int64: ProductionTreeBlueprintAction] = [:]
  @State private var blueprintCostTexts: [Int64: String] = [:]
  @State private var blueprintEfficiencies: [Int64: IndustryProductionEfficiency] = [:]
  @State private var handedOffBlueprintSupplyPlans: [Int64: BlueprintSupplyPlan] = [:]
  @State private var handedOffBlueprintSnapshotIDs: [UUID] = []
  @AppStorage("planner.blueprint-supply-draft.v3", store: AppDefaults.store)
  private var blueprintSupplyDraftData = Data()
  @State private var blueprintOwnedEfficiencyOptionIDs: [Int64: String] = [:]
  @State private var preferredBlueprintSources: [Int64: [BlueprintSourceReference]] = [:]
  @State private var blueprintGroupMessages: [String: String] = [:]
  @State private var blueprintResolutionError: String?
  @State private var blueprintSelectionNeedsRecalculation = false
  @AppStorage("planner.disclosure.blueprints", store: AppDefaults.store)
  private var isBlueprintPanelExpanded = true
  @AppStorage(
    "planner.disclosure.blueprint-groups",
    store: AppDefaults.store
  )
  private var expandedBlueprintGroupIDs = "[]"
  @AppStorage("planner.disclosure.sale.immediate", store: AppDefaults.store)
  private var isImmediateSaleDetailsExpanded = false
  @AppStorage("planner.disclosure.sale.listed", store: AppDefaults.store)
  private var isListedSaleDetailsExpanded = false
  @AppStorage(
    "planner.disclosure.sale.main-contract-sale",
    store: AppDefaults.store
  )
  private var isMainContractSaleDetailsExpanded = false
  @AppStorage(
    "planner.disclosure.sale.home-immediate",
    store: AppDefaults.store
  )
  private var isHomeImmediateSaleDetailsExpanded = false
  @AppStorage(
    "planner.disclosure.sale.home-listed",
    store: AppDefaults.store
  )
  private var isHomeListedSaleDetailsExpanded = false
  @AppStorage(
    "planner.disclosure.sale.home-contract-sale",
    store: AppDefaults.store
  )
  private var isHomeContractSaleDetailsExpanded = false
  @AppStorage(
    "planner.disclosure.sale.coalition-immediate",
    store: AppDefaults.store
  )
  private var isCoalitionImmediateSaleDetailsExpanded = false
  @AppStorage(
    "planner.disclosure.sale.coalition-listed",
    store: AppDefaults.store
  )
  private var isCoalitionListedSaleDetailsExpanded = false
  @AppStorage(
    "planner.disclosure.sale.coalition-contract-sale",
    store: AppDefaults.store
  )
  private var isCoalitionContractSaleDetailsExpanded = false
  @AppStorage("planner.disclosure.logistics", store: AppDefaults.store)
  private var expandedLogisticsDisclosureIDs = "[]"
  @AppStorage("planner.disclosure.finance", store: AppDefaults.store)
  private var expandedFinanceDisclosureIDs = "[]"
  @AppStorage("planner.disclosure.blueprints", store: AppDefaults.store)
  private var expandedBlueprintDisclosureIDs = "[]"
  @AppStorage(
    "planner.disclosure.material-groups",
    store: AppDefaults.store
  )
  private var expandedMaterialDisclosureIDs = "[]"
  @AppStorage(
    "planner.disclosure.shopping-list-markets",
    store: AppDefaults.store
  )
  private var expandedShoppingListMarketDisclosureIDs = "[]"
  @AppStorage(
    "planner.disclosure.production-job-list",
    store: AppDefaults.store
  )
  private var isProductionJobListExpanded = false
  @AppStorage(
    "planner.disclosure.warehouse-replenishment-list",
    store: AppDefaults.store
  )
  private var isWarehouseReplenishmentListExpanded = false
  @AppStorage(
    "planner.disclosure.shopping-list",
    store: AppDefaults.store
  )
  private var isShoppingListExpanded = false
  @AppStorage(
    "planner.disclosure.compressed-ore-refining",
    store: AppDefaults.store
  )
  private var isCompressedOreRefiningExpanded = false
  @AppStorage(
    "planner.disclosure.recent-productions",
    store: AppDefaults.store
  )
  private var isRecentProductionsExpanded = false
  @State private var procurementPreferences: [Int64: MaterialProcurementPreference] = [:]
  @State private var jobSplitting = IndustryJobSplitting()
  /// Per-plan logistics charge mode; `nil` follows the logistics settings
  /// (owner decision 28.11.2026).
  @State private var logisticsChargeMode: LogisticsContractChargeMode?
  @State private var historicalPlan: HistoricalPlanPresentation?
  /// Explicit target market of the draft; `nil` means not chosen (P10).
  @State private var storedPurchaseLocationIDs: Set<UUID>?
  @State private var targetMarketSelection: PlannerTargetMarket?
  /// Manual alliance-sale draft (P11).
  @State private var allianceInput = PlannerAllianceSaleInput()
  @State private var allianceUnitPriceText = ""
  @State private var areSaleDetailsExpanded = false
  /// The owner's last character per product, kept across calculations and resets.
  @AppStorage("planner.product-characters.v1", store: AppDefaults.store)
  private var savedProductCharactersData = Data()
  @State private var productLocations: [String: PlannerProductLocation] = [:]
  @State private var allianceAcceptedText = ""
  @State private var allianceFeeText = ""
  @State private var allianceDeliveryHub: PlannerTargetMarket?
  @State private var historicalLoadError: String?
  @State private var plannerMaterialSort = AppTableSortDescriptor(
    column: PlannerMaterialSortColumn.item,
    direction: .ascending
  )
  @State private var shoppingListSort = AppTableSortDescriptor(
    column: ShoppingListSortColumn.item,
    direction: .ascending
  )
  @State private var replenishmentSort = AppTableSortDescriptor(
    column: ReplenishmentSortColumn.item,
    direction: .ascending
  )

  init(
    historicalPlannerRequest: Binding<HistoricalPlannerRequest?>,
    launchRequest: Binding<PlannerLaunchRequest?>,
    buildRequest: Binding<PlannerBuildRequest?> = .constant(nil),
    runtime: RuntimeState,
    onOpenDataSettings: @escaping (DataSettingsSection) -> Void = { _ in }
  ) {
    _historicalPlannerRequest = historicalPlannerRequest
    _launchRequest = launchRequest
    _buildRequest = buildRequest
    self.runtime = runtime
    self.onOpenDataSettings = onOpenDataSettings
    _featureState = ObservedObject(
      wrappedValue: runtime.plannerFeatureState
    )
    _productionOverviewRows = Query(
      PlannerPersistenceController.recentProductionOverviewDescriptor()
    )
  }

  private var configuredMainHubLocation: ProcurementLocation {
    runtime.productionBasis.mainTradingLocation?.location ?? .jita
  }

  private var isPlannerCalculationActive: Bool {
    calculationPhase != nil
  }

  @State private var isFlowGuidePresented = false
  @State private var isConfirmingPlannerReset = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingMD) {
          Text("Production Planner")
            .appFont(.largeTitle.bold())
            .nexusPageTitle()
          PlannerFlowGuideButton(isPresented: $isFlowGuidePresented)
          if historicalPlannerRequest == nil, historicalPlan == nil {
            Button("Reset Planner", systemImage: "arrow.counterclockwise") {
              isConfirmingPlannerReset = true
            }
            .disabled(isPlannerCalculationActive)
            .accessibilityIdentifier("planner.reset")
            .confirmationDialog(
              "Reset Planner?",
              isPresented: $isConfirmingPlannerReset,
              titleVisibility: .visible
            ) {
              Button("Reset Planner", role: .destructive, action: resetPlanner)
              Button("Cancel", role: .cancel) {}
            } message: {
              Text(
                "Clears the products, manual stock, manual choices, handed-over Blueprints, sale decisions and the active plan. Settings, character choices, recorded productions and saved plans stay."
              )
            }
          }
        }
        if historicalPlannerRequest != nil {
          Text("Historical values from the saved production snapshot")
            .foregroundStyle(DesignTokens.textSecondary)
        }
        ConsolidationChangeStatusView()
        if let historicalPlan {
          historicalPlanPanel(historicalPlan)
        } else if historicalPlannerRequest == nil {
          PlannerStepBar(
            current: currentPlannerStep,
            access: plannerStepAccess,
            onSelect: { plannerStep = $0 }
          )
        }
        if historicalPlannerRequest == nil,
          let error = runtime.errorMessage ?? blueprintResolutionError
        {
          Panel(title: "Calculation stopped") {
            Label(error, systemImage: "xmark.octagon.fill")
              .foregroundStyle(DesignTokens.negative)
            if runtime.plan != nil {
              Text("The figures shown are from the last successful calculation.")
                .appFont(.caption)
                .foregroundStyle(DesignTokens.textSecondary)
            }
          }
          .accessibilityIdentifier("planner.calculation-stopped")
        }
        if let persistenceError {
          Panel(title: "Local storage stopped") {
            Label(persistenceError, systemImage: "externaldrive.badge.xmark")
              .foregroundStyle(DesignTokens.negative)
          }
        }
        if let historicalLoadError {
          Panel(title: "Historical plan unavailable") {
            Label(
              historicalLoadError,
              systemImage: "clock.badge.exclamationmark"
            )
            .foregroundStyle(DesignTokens.negative)
            Button("Back to current plan") {
              closeHistoricalPlan()
            }
            .buttonStyle(.borderedProminent)
          }
        }
        if historicalPlannerRequest == nil, let persistenceMessage {
          Label(persistenceMessage, systemImage: "checkmark.circle.fill")
            .appFont(.callout)
            .foregroundStyle(DesignTokens.positive)
        }
        if let historicalPlan {
          DeferredViewBody { historicalResultView(historicalPlan.plan) }
        } else if historicalPlannerRequest == nil {
          DeferredViewBody { plannerStepContent }
          PlannerStepNavigation(
            current: currentPlannerStep,
            access: plannerStepAccess,
            onSelect: { plannerStep = $0 }
          )
        }
        if historicalPlannerRequest != nil || currentPlannerStep == .settings {
          RecentProductionsView(
            rows: Array(productionOverviewRows.prefix(5)),
            isExpanded: $isRecentProductionsExpanded,
            onOpenHistoricalPlan: requestHistoricalPlan
          )
        }
      }
      .padding(DesignTokens.spacingLG)
    }
    .overlay {
      if isFlowGuidePresented {
        PlannerFlowGuideOverlay(isPresented: $isFlowGuidePresented)
      }
    }
    .navigationTitle(AppLocalization.text("Planner"))
    .onChange(of: consolidation.workspace.science.map { "\($0.id):\($0.archived)" }) {
      loadScienceSupply()
    }

    .onAppear {
      if !usesStock {
        runtime.warehouseStockEnabled = false
      }
      restoreStateIfNeeded()
      if !hasChosenStartStep {
        hasChosenStartStep = true
        plannerStep = .start(hasPlan: runtime.plan != nil)
      }
      if calculatedAutomaticKey == nil {
        calculatedAutomaticKey = automaticCalculationKey
      }
      openRequestedHistoricalPlanIfNeeded()
      applyPlannerLaunchRequestIfNeeded()
      applyPlannerBuildRequestIfNeeded()
      parseResult = ProductionInputParser.parse(input)
    }
    .onChange(of: automaticCalculationKey) { _, key in
      persistManualDecisions()
      // The basis loads after the saved plan opens; that is no owner change.
      if !runtime.isPlannerConfigurationReady {
        calculatedAutomaticKey?.basisIdentity = key.basisIdentity
      }
    }
    .onDisappear {
      calculationScheduler.cancelAll()
      persistDraft(reportErrors: false)
      consolidation.error = nil
      consolidation.preview = nil
    }
    .onChange(of: input) {
      parseResult = ProductionInputParser.parse(input)
      persistenceMessage = nil
      shoppingListCopyStatus = nil
      blueprintSelectionNeedsRecalculation = blueprintTree != nil
      blueprintResolutionError = nil
    }
    .onChange(of: historicalPlannerRequest?.id) {
      openRequestedHistoricalPlanIfNeeded()
    }
    .onChange(of: launchRequest?.id) {
      applyPlannerLaunchRequestIfNeeded()
    }
    .onChange(of: buildRequest?.id) {
      applyPlannerBuildRequestIfNeeded()
    }
    .task(id: assetProjectionIdentity) {
      await prepareAssetWarehouse()
    }
    .task(id: productStructureLookupKey) {
      let names = Set(parseResult.requests.map(\.productName))
      let locations = await runtime.plannerProductLocations(names)
      guard !Task.isCancelled else { return }
      productLocations = locations
      // Locations load after the saved plan opens; that is no owner change.
      if calculatedAutomaticKey?.input == input {
        calculatedAutomaticKey?.productCharacters = chosenProductCharacters
      }
    }
    .task(id: parseResult.requests.map(\.productName)) {
      let names = Set(parseResult.requests.map(\.productName))
      let unknown = await runtime.unknownPlannerProductNames(names)
      guard !Task.isCancelled else { return }
      unknownProductNames = unknown
    }
  }

  @ViewBuilder
  private var plannerBlueprintPanel: some View {
    Panel(title: "BPO/BPC") {
      FullWidthDisclosure(isExpanded: $isBlueprintPanelExpanded) {
        HStack(spacing: DesignTokens.spacingSM) {
          Label("Blueprint sources and efficiencies", systemImage: "doc.on.doc")
            .appFont(.headline)
          if let blueprintTree {
            Text(
              AppLocalization.format(
                "%lld build steps",
                Int64(plannerBlueprintSteps(in: blueprintTree).count)
              )
            )
            .appFont(.caption.monospacedDigit())
            .foregroundStyle(DesignTokens.textSecondary)
          }
        }
      } content: {
        VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
          Divider()
          Text(
            "The Planner checks every selected build step against owned Blueprints at its exact production location and attributable Main Hub Blueprint contracts. Missing, stale, partial or other-location evidence remains explicit. ME and TE from a selected owned Blueprint are factual and cannot be overwritten manually."
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)

          if let blueprintTree {
            let groups = plannerBlueprintGroups(in: blueprintTree)
            if groups.isEmpty {
              Label(
                "No resolved BPO/BPC build step is available for the current input.",
                systemImage: "doc.badge.questionmark"
              )
              .foregroundStyle(DesignTokens.caution)
            } else {
              ForEach(groups) { group in
                plannerBlueprintGroup(group)
              }
            }
          } else if isPlannerCalculationActive || runtime.isWorking {
            HStack(spacing: DesignTokens.spacingSM) {
              ProgressView().controlSize(.small)
              Text(
                calculationPhase?.title
                  ?? LocalizedStringKey(
                    "Resolving BPO/BPC sources for the current production graph…"
                  )
              )
              .foregroundStyle(DesignTokens.textSecondary)
            }
          } else {
            Label(
              "The next calculation resolves owned BPOs/BPCs, exact locations, required runs and attributable contract costs.",
              systemImage: "doc.on.doc"
            )
            .foregroundStyle(DesignTokens.textSecondary)
          }
        }
        .padding(.top, DesignTokens.spacingMD)
      }
    }
  }

  private func plannerBlueprintGroup(
    _ group: PlannerBlueprintGroup
  ) -> some View {
    let expansion = disclosureBinding(
      id: group.id,
      encodedIDs: $expandedBlueprintGroupIDs
    )
    return VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      HStack(spacing: DesignTokens.spacingMD) {
        FullWidthDisclosureButton(
          isExpanded: expansion.wrappedValue,
          action: { expansion.wrappedValue.toggle() }
        ) {
          HStack(spacing: DesignTokens.spacingMD) {
            Text(group.title)
              .appFont(.headline)
            Text(
              AppLocalization.format(
                "%lld items",
                Int64(group.steps.count)
              )
            )
            .appFont(.caption.monospacedDigit())
            .foregroundStyle(DesignTokens.textSecondary)
          }
        }
        Picker(
          "Group source",
          selection: plannerBlueprintGroupActionBinding(group)
        ) {
          Text("Individual / mixed").tag(
            Optional<ProductionTreeBlueprintAction>.none
          )
          ForEach(plannerBlueprintGroupActions(group), id: \.self) { action in
            Text(plannerBlueprintActionTitle(action)).tag(
              Optional(action)
            )
          }
        }
        .frame(width: 285)
        .accessibilityIdentifier("planner.blueprint-group-source.\(group.id)")
      }
      if expansion.wrappedValue {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          if let message = blueprintGroupMessages[group.id] {
            Label(message, systemImage: "checkmark.circle")
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
          }
          ForEach(group.steps) { step in
            plannerBlueprintRow(step)
          }
        }
        .padding(.top, DesignTokens.spacingSM)
      }
    }
    .padding(DesignTokens.spacingSM)
    .background(DesignTokens.canvas.opacity(0.35))
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
    .overlay {
      RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
        .stroke(DesignTokens.border)
    }
  }

  private func plannerBlueprintRow(
    _ step: PlannerBlueprintStep
  ) -> some View {
    let blueprint = step.blueprint
    let action = effectivePlannerBlueprintAction(for: step)
    return VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingMD) {
        VStack(alignment: .leading, spacing: 3) {
          EVEItemText(
            value: blueprint.blueprintName,
            typeID: blueprint.blueprintTypeID
          )
          Text(
            AppLocalization.format(
              "Required runs: %@",
              blueprint.requiredRuns.formatted()
            )
          )
          .appFont(.caption.monospacedDigit())
          .foregroundStyle(DesignTokens.textSecondary)
        }
        Spacer()
        Picker(
          "Blueprint source",
          selection: plannerBlueprintActionBinding(step)
        ) {
          ForEach(plannerBlueprintActions(for: step), id: \.self) { choice in
            Text(plannerBlueprintActionTitle(choice)).tag(choice)
          }
        }
        .frame(width: 285)
        .accessibilityIdentifier(
          "planner.blueprint-source.\(blueprint.blueprintTypeID)"
        )
      }
      PlannerBlueprintChoiceNote(
        recommendation: blueprint.recommendation,
        recommendationTitle: plannerBlueprintActionTitle(blueprint.recommendation),
        isManual: blueprintActions[blueprint.blueprintTypeID] != nil
          || preferredBlueprintSources[blueprint.blueprintTypeID] != nil,
        isHandedOff: handedOffBlueprintSupplyPlans[blueprint.blueprintTypeID] != nil,
        onReset: {
          blueprintActions.removeValue(forKey: blueprint.blueprintTypeID)
          preferredBlueprintSources.removeValue(forKey: blueprint.blueprintTypeID)
        }
      )

      if step.node.activity != .reaction {
        HStack(spacing: DesignTokens.spacingSM) {
          Button("Copying") {}
            .disabled(true)
          Button("Research") {}
            .disabled(true)
          Button("Invention") {}
            .disabled(true)
          Text(
            "Science jobs become selectable only after their concrete BPO/BPC, facility, skills, materials, duration and cost have been resolved."
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        }
        .buttonStyle(.bordered)
      }

      let concreteSources = plannerConcreteBlueprintSources(
        for: step,
        action: action
      )
      if !concreteSources.isEmpty {
        Picker(
          "Preferred concrete Blueprint",
          selection: plannerConcreteBlueprintSourceBinding(
            for: step,
            choices: concreteSources
          )
        ) {
          Text("Automatic concrete allocation").tag(
            Optional<String>.none
          )
          ForEach(concreteSources) { choice in
            Text(verbatim: choice.title).tag(Optional(choice.id))
          }
        }
        .frame(width: 420)
      }

      if let supplyPlan = blueprintTree?.selectedPlan.blueprintSupplyPlans?
        .first(where: { $0.blueprintTypeID == blueprint.blueprintTypeID })
      {
        VStack(alignment: .leading, spacing: 4) {
          ForEach(supplyPlan.manufacturingJobs) { job in
            HStack(spacing: DesignTokens.spacingSM) {
              Text(blueprintSourceLabel(job.allocation.source))
                .appFont(.caption.bold())
              Text(
                AppLocalization.format(
                  "%@ runs · ME %@ · TE %@ · %@ remaining",
                  job.runs.formatted(),
                  job.allocation.materialEfficiency.formatted(),
                  job.allocation.timeEfficiency.formatted(),
                  job.allocation.remainingRuns?.formatted() ?? "unlimited"
                )
              )
              .appFont(.caption.monospacedDigit())
              if let ownerName = job.allocation.ownerName {
                EVEEntityText(value: ownerName, font: .caption)
              }
              if let locationName = job.allocation.locationName {
                EVEEntityText(value: locationName, font: .caption)
              }
            }
          }
        }
      }

      if !blueprint.productionLocationNames.isEmpty {
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingSM) {
          Text("Production location")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
          ForEach(blueprint.productionLocationNames, id: \.self) { name in
            EVEEntityText(value: name, font: .caption)
          }
        }
      } else {
        Label(
          "The exact production location is unresolved; owned Blueprints are not treated as usable.",
          systemImage: "mappin.slash"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }

      if action == .useOwnedBPC || action == .useOwnedBPCWithContracts
        || action == .useOwnedBPO
      {
        let selectedOwnedOption = selectedPlannerOwnedEfficiencyOption(
          for: step,
          action: action
        )
        let owners =
          selectedOwnedOption?.ownerNames
          ?? (action != .useOwnedBPO
            ? blueprint.exactLocationBPCOwnerNames
            : blueprint.exactLocationBPOOwnerNames)
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingSM) {
          Text(action != .useOwnedBPO ? "BPC owner" : "BPO owner")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
          ForEach(owners, id: \.self) { owner in
            EVEEntityText(value: owner, font: .caption)
          }
        }
        let sourceStates =
          selectedOwnedOption?.sourceStates
          ?? (action != .useOwnedBPO
            ? blueprint.exactLocationBPCSourceStates
            : blueprint.exactLocationBPOSourceStates)
        if sourceStates.contains(where: { $0 != .fresh }) {
          Label(
            "Owned Blueprint evidence is retained but not fully fresh.",
            systemImage: "clock.badge.exclamationmark"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
        }
      }

      if step.node.activity == .reaction {
        Label(
          "Reaction formulas do not use manufacturing ME or TE.",
          systemImage: "atom"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      } else {
        let ownedOptions = plannerOwnedEfficiencyOptions(
          for: step,
          action: action
        )
        if !ownedOptions.isEmpty {
          HStack(spacing: DesignTokens.spacingSM) {
            Text("Owned Blueprint")
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
            Picker(
              "Owned Blueprint quality",
              selection: plannerOwnedEfficiencyOptionBinding(
                for: step,
                action: action
              )
            ) {
              ForEach(ownedOptions) { option in
                Text(plannerOwnedEfficiencyOptionTitle(option)).tag(option.id)
              }
            }
            .frame(width: 330)
            .accessibilityIdentifier(
              "planner.blueprint-owned-quality.\(blueprint.blueprintTypeID)"
            )
          }
        }

        if let automatic = automaticPlannerBlueprintEfficiency(
          for: step,
          action: action
        ) {
          Label(
            AppLocalization.format(
              "ME %@ · TE %@ from the selected Blueprint source",
              automatic.materialEfficiency.formatted(),
              automatic.timeEfficiency.formatted()
            ),
            systemImage: "checkmark.seal.fill"
          )
          .appFont(.caption.monospacedDigit())
          .foregroundStyle(DesignTokens.positive)
        } else {
          HStack(spacing: DesignTokens.spacingMD) {
            Stepper(
              value: plannerBlueprintEfficiencyBinding(
                for: step,
                field: .material
              ),
              in: 0...plannerBlueprintMaximumMaterialEfficiency(for: step)
            ) {
              Text(
                AppLocalization.format(
                  "ME %@",
                  manualPlannerBlueprintEfficiency(for: step)
                    .materialEfficiency.formatted()
                )
              )
              .appFont(.caption.monospacedDigit())
            }
            Stepper(
              value: plannerBlueprintEfficiencyBinding(
                for: step,
                field: .time
              ),
              in: 0...20
            ) {
              Text(
                AppLocalization.format(
                  "TE %@",
                  manualPlannerBlueprintEfficiency(for: step)
                    .timeEfficiency.formatted()
                )
              )
              .appFont(.caption.monospacedDigit())
            }
            Text("Manual planning value")
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
          }
        }
      }

      if blueprint.otherLocationBPCCount > 0
        || blueprint.otherLocationBPOCount > 0
      {
        Label(
          "An owned BPO/BPC exists at another location. Move it to the displayed production location, then refresh Blueprints and Assets.",
          systemImage: "shippingbox.and.arrow.backward"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }

      if action == .buyContractBPC,
        let price = blueprint.attributableBPCContractPrice
      {
        Label(
          AppLocalization.format(
            "Included BPC cost: %@ · %@ contracts · %@ runs",
            formatISK(price),
            blueprint.attributableBPCContractSelectionCount.formatted(),
            blueprint.attributableBPCContractRuns?.formatted() ?? "—"
          ),
          systemImage: "checkmark.circle.fill"
        )
        .appFont(.caption.monospacedDigit())
        .foregroundStyle(DesignTokens.positive)
      } else if plannerBlueprintActionRequiresCost(action) {
        HStack {
          Text(
            plannerBlueprintActionUsesBPO(action)
              ? "BPO allocation for this production"
              : "Consumed BPC or activity cost"
          )
          .appFont(.caption)
          TextField(
            "ISK",
            text: plannerBlueprintCostBinding(blueprint.blueprintTypeID)
          )
          .textFieldStyle(.roundedBorder)
          .groupedNumberInput(plannerBlueprintCostBinding(blueprint.blueprintTypeID))
          .frame(width: 190)
          .accessibilityIdentifier(
            "planner.blueprint-cost.\(blueprint.blueprintTypeID)"
          )
          .onSubmit { calculatePlan() }
          if plannerBlueprintCostIsInvalid(blueprint.blueprintTypeID) {
            Text("Enter a non-negative ISK amount.")
              .appFont(.caption)
              .foregroundStyle(DesignTokens.negative)
          }
        }
      } else if action == .unavailable || action == .unresolved {
        Label(
          "Blueprint source unresolved; no cost was invented.",
          systemImage: "questionmark.diamond.fill"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }
    }
    .padding(DesignTokens.spacingSM)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
  }

  @ViewBuilder
  private func historicalResultView(_ plan: IndustryPlanSnapshot) -> some View {
    financeOverviewPanel(plan)
    salePanels(plan, isHistorical: true)
    shoppingListPanel(plan)
    productionJobListPanel(plan)
    jobsPanel(plan, isHistorical: true)
    warningsPanel(plan)
    plannerResultDetails(plan, isHistorical: true)
  }

  private var currentPlannerStep: PlannerStep {
    plannerStepAccess.clamped(plannerStep)
  }

  private var isPlannerInputReady: Bool {
    parseResult.isValid && unknownProductRequests.isEmpty
  }

  private var unknownProductRequests: [ProductionRequestLine] {
    parseResult.requests.filter { unknownProductNames.contains($0.productName) }
  }

  private var plannerStepAccess: PlannerStepAccess {
    PlannerStepAccess(
      isInputReady: isPlannerInputReady,
      plan: runtime.plan,
      profitability: runtime.plan.map(PlannerProfitability.init(plan:)),
      confirmedKey: confirmedProfitabilityKey
    )
  }

  private var canCalculatePlan: Bool {
    isPlannerInputReady && !isPlannerCalculationActive
      && !runtime.isWorking
      && !isPreparingAssetWarehouse
      && runtime.isPlannerConfigurationReady
      && !effectivePurchaseLocationIDs.isEmpty
  }

  @ViewBuilder
  private var plannerStepContent: some View {
    switch currentPlannerStep {
    case .settings: plannerSettingsStep
    case .products: plannerProductsStep
    case .stock: plannerStockStep
    case .costs, .adjust, .shopping, .jobs, .sale:
      if let plan = runtime.plan {
        plannerRecalculationBanner
        warningsPanel(plan)
        plannerResultStep(plan)
      }
    }
  }

  @ViewBuilder
  private var plannerSettingsStep: some View {
    if runtime.isPlannerConfigurationReady, !plannerSetupIssues.isEmpty {
      PlannerSetupIssuesPanel(
        issues: plannerSetupIssues,
        onOpen: onOpenDataSettings
      )
    }
    purchaseLocationsPanel
    logisticsChargeModePanel
    Panel(title: "Production basis") {
      Text("Structures, rigs, taxes and transport routes. They are maintained outside the Planner.")
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      Button("Open industry settings") {
        onOpenDataSettings(.industrySettings)
      }
      .accessibilityIdentifier("planner.open-industry-settings")
    }
    if runtime.plan == nil {
      Panel(title: "Plan readiness") {
        Label(
          runtime.isPlannerConfigurationReady
            ? "Install an SDE catalog. Character assets are optional and are never included without an explicit character and location selection."
            : "Loading the saved production configuration and installation-cost inputs…",
          systemImage:
            runtime.isPlannerConfigurationReady
            ? "info.circle" : "arrow.triangle.2.circlepath"
        )
        .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  @ViewBuilder
  private var plannerProductsStep: some View {
    Panel(title: "Produce") {
      PlannerManufacturingProductAdder(
        runtime: runtime,
        preselection: $adderPreselection
      ) { line in
        appendPlannerInputLine(line)
      }
      Divider()
      Text("One job per line: Product Want ME TE [BPC|BPO BlueprintCostISK]")
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      TextEditor(text: $input)
        .appFont(.body.monospaced())
        .scrollContentBackground(.hidden)
        .frame(minHeight: DesignTokens.plannerInputMinimumHeight)
        .padding(DesignTokens.spacingSM)
        .background(DesignTokens.elevated)
        .clipShape(
          RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
        )
        .accessibilityLabel("Production jobs")
        .accessibilityIdentifier("planner.input")
      Label(
        "\(parseResult.requests.count) valid products",
        systemImage:
          parseResult.errors.isEmpty
          ? "checkmark.circle" : "exclamationmark.triangle"
      )
      .appFont(.callout.monospacedDigit())
      .help("The input is checked automatically while typing.")
      if !parseResult.errors.isEmpty || !unknownProductRequests.isEmpty {
        Panel(title: "Input errors") {
          ForEach(parseResult.errors) { error in
            Label(
              "Line \(error.lineNumber): \(error.reason.localizedUI)",
              systemImage: "exclamationmark.triangle.fill"
            )
            .foregroundStyle(DesignTokens.negative)
          }
          ForEach(unknownProductRequests) { request in
            Label(
              IndustryPlannerError.unknownProduct(
                line: request.lineNumber,
                name: request.productName
              ).localizedUI,
              systemImage: "exclamationmark.triangle.fill"
            )
            .foregroundStyle(DesignTokens.negative)
          }
        }
        .accessibilityIdentifier("planner.input-errors")
      }
    }
  }

  @ViewBuilder
  private var plannerStockStep: some View {
    Panel(title: "Use warehouse?") {
      Picker(
        "Use warehouse?",
        selection: Binding(
          get: { usesStock },
          set: {
            usesStock = $0
            runtime.warehouseStockEnabled = $0
          }
        )
      ) {
        Text("Yes").tag(true)
        Text("No").tag(false)
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .accessibilityLabel("Use warehouse?")
      .accessibilityIdentifier("planner.use-stock")
      if usesStock {
        Toggle(
          "Use combined warehouse from all synchronized characters",
          isOn: Binding(
            get: { runtime.warehouseStockEnabled },
            set: { runtime.warehouseStockEnabled = $0 }
          )
        )
        .help(
          "Makes protected, unreserved warehouse quantities available. The Planner uses them first."
        )
        .disabled(PlannerStockUse.hasManualStock(manualStockInput))
        if PlannerStockUse.hasManualStock(manualStockInput) {
          Label(
            "Manual stock is in use. It replaces the combined warehouse in this calculation.",
            systemImage: "list.clipboard"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
          .accessibilityIdentifier("planner.manual-stock.active")
        }
        if isPreparingAssetWarehouse {
          Label(
            "Preparing the combined warehouse once…",
            systemImage: "shippingbox.and.arrow.backward"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        }
        FullWidthDisclosure(isExpanded: $isManualStockExpanded) {
          Text("Manual stock")
        } content: {
          TextEditor(text: $manualStockInput)
            .appFont(.body.monospaced())
            .frame(minHeight: DesignTokens.stockInputMinimumHeight)
            .padding(DesignTokens.spacingSM)
            .background(DesignTokens.elevated)
            .clipShape(
              RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
            )
            .accessibilityIdentifier("planner.manual-stock.input")
          Text(
            "One line per source-marked quantity: Item name | Quantity. Manual stock takes precedence over the combined warehouse."
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
          .padding(.top, DesignTokens.spacingSM)
        }
      } else {
        Text("The plan is calculated without any stock. A manual list stays saved but is not used.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
    productionCharacterPanel
    Panel(title: "Calculate") {
      plannerCalculationControls(title: "Calculate")
    }
  }

  private var sortedStoredCharacters: [CharacterIdentity] {
    storedCharacters
      .map { CharacterIdentity(id: $0.characterID, name: $0.characterName) }
      .sorted {
        $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
      }
  }

  private var savedProductCharacters: [String: Int64] {
    (try? JSONDecoder().decode([String: Int64].self, from: savedProductCharactersData)) ?? [:]
  }

  private func saveProductCharacter(_ characterID: Int64, for productName: String) {
    var saved = savedProductCharacters
    saved[productName] = characterID
    if let data = try? JSONEncoder().encode(saved) {
      savedProductCharactersData = data
    }
  }

  /// One row per product of the input; the crew of its location limits the choice.
  private var productCharacterRows: [PlannerProductCharacterRow] {
    let saved = savedProductCharacters
    let characters = sortedStoredCharacters
    var rows: [PlannerProductCharacterRow] = []
    for request in parseResult.requests {
      if let index = rows.firstIndex(where: { $0.productName == request.productName }) {
        rows[index].units += Int64(request.wantedQuantity)
        continue
      }
      let location = productLocations[request.productName]
      let structure = runtime.productionBasis.structure(id: location?.structureID)
      let crew = location.flatMap { structure?.crew(for: $0.pool) } ?? IndustryLocationCrew()
      let options = characters.filter { crew.includes(characterID: $0.id) }
      rows.append(
        PlannerProductCharacterRow(
          productName: request.productName,
          lineNumber: request.lineNumber,
          units: Int64(request.wantedQuantity),
          structureName: structure?.displayName,
          options: options,
          selectedID: IndustryJobTimeProfile.effectiveCharacterID(
            saved: saved[request.productName],
            characterIDs: options.map(\.id),
            scheduling: runtime.productionBasis.scheduling
          )
        )
      )
    }
    return rows
  }

  private var chosenProductCharacters: [String: Int64] {
    Dictionary(
      productCharacterRows.compactMap { row in
        row.selectedID.map { (row.productName, $0) }
      },
      uniquingKeysWith: { current, _ in current }
    )
  }

  /// Chosen before calculating: the character's skills and implants set the job
  /// durations. Costs do not depend on it.
  @ViewBuilder
  private var productionCharacterPanel: some View {
    Panel(title: "Products and characters") {
      let rows = productCharacterRows
      if rows.isEmpty {
        Text("Enter products in step 2 first.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      } else {
        PlannerProductCharacterTable(
          rows: rows,
          isRemovalPaused: isPlannerCalculationActive,
          onChoose: saveProductCharacter,
          onRemove: removeProductInStockStep
        )
      }
      Text(
        "The skills of the character and the implants planned for that location set the job durations. Intermediates follow their end product if that character works at their location, otherwise the first character set there. Set characters and implants per location in the industry settings."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      Button("Open industry settings") {
        onOpenDataSettings(.industrySettings)
      }
      .accessibilityIdentifier("planner.characters.open-industry-settings")
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("planner.product-characters")
  }

  private var productStructureLookupKey: String {
    let names = parseResult.requests.map(\.productName).joined(separator: "|")
    return "\(names)#\(runtime.marketAnalysisContextIdentity.hashValue)"
  }

  private func plannerCalculationControls(title: LocalizedStringKey) -> some View {
    HStack {
      PlannerCalculationStatusLabel(
        status: plannerCalculationStatus,
        planDate: runtime.plan?.createdAt
      )
      Button(title) {
        calculatePlan()
      }
      .keyboardShortcut(.return, modifiers: [.command])
      .buttonStyle(.borderedProminent)
      .disabled(!canCalculatePlan)
      Spacer()
      if let calculationPhase {
        ProgressView().controlSize(.small)
        Text(calculationPhase.title)
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
          .accessibilityIdentifier("planner.calculation.phase")
        Button(
          calculationPhase == .cancelling ? "Cancelling…" : "Cancel"
        ) {
          self.calculationPhase = .cancelling
          calculationScheduler.cancelAll()
        }
        .buttonStyle(.bordered)
        .disabled(calculationPhase == .cancelling)
        .accessibilityIdentifier("planner.cancel")
      } else if runtime.isWorking {
        ProgressView().controlSize(.small)
      }
    }
  }

  /// Shown after the costs while the plan no longer matches the inputs.
  @ViewBuilder
  private var plannerRecalculationBanner: some View {
    if plannerCalculationStatus == .outdated || plannerCalculationStatus == .failed
      || isPlannerCalculationActive
    {
      Panel(title: "Plan outdated") {
        plannerCalculationControls(title: "Recalculate")
        ForEach(unknownProductRequests) { request in
          Label(
            IndustryPlannerError.unknownProduct(
              line: request.lineNumber,
              name: request.productName
            ).localizedUI,
            systemImage: "exclamationmark.triangle.fill"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.negative)
        }
      }
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("planner.outdated")
    }
  }

  @ViewBuilder
  private func plannerResultStep(_ plan: IndustryPlanSnapshot) -> some View {
    switch currentPlannerStep {
    case .settings, .products, .stock:
      EmptyView()
    case .costs:
      if usesStock {
        PlannerMaterialCheckPanel(materials: plan.materials)
      }
      financeOverviewPanel(plan)
      PlannerProfitabilityPanel(
        plan: plan,
        confirmedKey: confirmedProfitabilityKey,
        removableRequestIDs: removablePlanRequestIDs(plan),
        isRemovalPaused: isPlannerCalculationActive,
        onConfirm: { confirmedProfitabilityKey = $0 },
        onRemove: removeProductFromInput,
        onChoose: chooseSale,
        onAllianceInput: applyAllianceInput,
        onPortion: changeSalePortion
      )
      saleDetailsSection(plan)
    case .adjust:
      PlannerRouteSummaryPanel(
        summary: PlannerRouteSummary(plan: plan),
        manualChoiceCount: manualChoiceCount,
        onResetManualChoices: resetManualDecisions
      )
      plannerBlueprintPanel
      plannerResultDetails(plan, isHistorical: false)
    case .shopping:
      shoppingListPanel(plan)
      restockListPanel(plan)
      warehouseReplenishmentPanel(plan)
    case .jobs:
      productionJobListPanel(plan)
      jobsPanel(plan, isHistorical: false)
    case .sale:
      PlannerSaleSummaryPanel(
        plan: plan,
        onChangeSale: { plannerStep = .costs }
      )
      recordProductionPanel(plan)
    }
  }

  /// The cost breakdown and every sale path stay available, but closed: the
  /// choice itself is made in the table above.
  @ViewBuilder
  private func saleDetailsSection(_ plan: IndustryPlanSnapshot) -> some View {
    Panel(title: "All sale paths in detail") {
      FullWidthDisclosure(isExpanded: $areSaleDetailsExpanded) {
        Text("Cost breakdown per product and all sale paths")
      } content: {
        EmptyView()
      }
      .accessibilityIdentifier("planner.sale-details.disclosure")
    }
    if areSaleDetailsExpanded {
      salePanels(plan, isHistorical: false)
    }
  }

  /// Stacks (by their first line) whose lines are all still in the input and
  /// whose removal leaves another product.
  private func removablePlanRequestIDs(_ plan: IndustryPlanSnapshot) -> Set<UUID> {
    Set(
      plan.saleStacks.filter { stack in
        guard
          let removal = ProductionInputFormatter.requestsRemoval(stack.requests, from: input)
        else { return false }
        return !ProductionInputParser.parse(removal.input).requests.isEmpty
      }
      .map(\.id)
    )
  }

  /// Step 4: takes every line of the product's stack out of the input and
  /// calculates again.
  private func removeProductFromInput(_ requests: [ProductionRequestLine]) {
    guard let removal = ProductionInputFormatter.requestsRemoval(requests, from: input)
    else { return }
    applyInputRemoval(removal)
  }

  @ViewBuilder
  private func salePanels(
    _ plan: IndustryPlanSnapshot,
    isHistorical: Bool
  ) -> some View {
    if plan.requests.count > 1, plan.productEconomics != nil {
      PlannerProductEconomicsPanel(plan: plan, isHistorical: isHistorical)
    } else {
      if isHistorical {
        targetMarketPanel(plan)
      }
      DeferredViewBody {
        plannerSaleScenarioPanel(plan, isHistorical: isHistorical)
      }
    }
  }

  private func recordProductionPanel(_ plan: IndustryPlanSnapshot) -> some View {
    let blocker = PlannerRecordBlocker.resolve(
      plan: plan,
      status: plannerCalculationStatus
    )
    return Panel(title: "Production Overview") {
      switch blocker {
      case .planNotCurrent:
        Label("Recalculate the plan before recording it.", systemImage: "clock.badge.exclamationmark")
          .foregroundStyle(DesignTokens.caution)
      case .missingTargetMarket(let names):
        Label(
          AppLocalization.format(
            "Choose a target market first: %@",
            names.joined(separator: ", ")
          ),
          systemImage: "scope"
        )
        .foregroundStyle(DesignTokens.caution)
      case nil:
        EmptyView()
      }
      Text(
        "Every successful calculation is saved automatically as the last active plan."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      Button {
        recordProduction(plan.applyingSuggestedSales())
      } label: {
        Label("Record production", systemImage: "book.closed.fill")
      }
      .buttonStyle(.borderedProminent)
      .disabled(blocker != nil)
      .accessibilityIdentifier("planner.record-production")
    }
  }

  private func jobsPanel(
    _ plan: IndustryPlanSnapshot,
    isHistorical: Bool
  ) -> some View {
    Panel(title: "Jobs") {
      LabeledContent("Jobs", value: "\(plan.jobs.count)")
      if plan.jobs.allSatisfy({ $0.characterName == nil }) {
        Text("Durations use no character skills or implants.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
      ExplainedPlannerMetricRow(
        label: "Estimated job time",
        value: plan.estimatedMakespanSeconds.map(formatJobDuration)
          ?? AppLocalization.text("Unavailable"),
        explanation: AppLocalization.text(
          "Estimated elapsed time splits jobs by the configured day window (manufacturing) and reaction batch size, then distributes all pieces across the available manufacturing, reaction and science slots at the same time. A piece starts as soon as its share of produced inputs and its blueprint copy, research or invention jobs are finished; bought and warehouse materials are available immediately. Enabled industry characters provide the slots (skill maximum or configured limit); without enabled characters the manual slot counts apply."
        ),
        highlightsValue: true
      )
      if let slotSchedule = plan.slotSchedule {
        Text(Self.slotScheduleDescription(slotSchedule))
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        if let entries = slotSchedule.entries, !entries.isEmpty {
          FullWidthDisclosure(isExpanded: $isJobScheduleExpanded) {
            Text(
              AppLocalization.format(
                "Job schedule (%lld scheduled jobs)",
                Int64(entries.count)
              )
            )
          } content: {
            PlannerJobScheduleTable(entries: entries)
              .padding(.top, DesignTokens.spacingSM)
          }
          .accessibilityIdentifier("planner.job-schedule.disclosure")
        }
      }
      ExplainedPlannerMetricRow(
        label: "Total job workload",
        value: formatJobDuration(plan.totalJobSeconds),
        explanation: AppLocalization.text(
          "Total workload adds the effective duration of every selected job. Each duration uses SDE base time, runs, the selected facility time multiplier, manufacturing TE and the skills and implants of the production character; reactions do not use TE."
        ),
        highlightsValue: false
      )
      if isHistorical {
        Text(
          "Every successful calculation is saved automatically as the last active plan."
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  @ViewBuilder
  private func warningsPanel(_ plan: IndustryPlanSnapshot) -> some View {
    let visibleWarnings = Self.decisiveWarnings(
      PlannerWarningRelevance.relevant(plan.warnings, plan: plan)
    )
    if !visibleWarnings.isEmpty {
      Panel(title: "Warnings") {
        FullWidthDisclosure(isExpanded: $areWarningsExpanded) {
          Text(
            AppLocalization.format(
              visibleWarnings.count == 1 ? "%lld warning" : "%lld warnings",
              Int64(visibleWarnings.count)
            )
          )
        } content: {
          VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
            ForEach(visibleWarnings) { warning in
              Label(warning.localizedUI, systemImage: "exclamationmark.triangle")
                .foregroundStyle(
                  warning.severity == .blocking
                    ? DesignTokens.negative
                    : DesignTokens.caution
                )
            }
          }
          .padding(.top, DesignTokens.spacingSM)
        }
        .accessibilityIdentifier("planner.warnings.disclosure")
      }
    }
  }

  @ViewBuilder
  private func plannerSaleScenarioPanel(
    _ plan: IndustryPlanSnapshot,
    isHistorical: Bool
  ) -> some View {
    let homeLocation = runtime.productionBasis.homeTradingLocation?.location
    let homeImmediateSale =
      plan.homeImmediateSale
      ?? unavailableSaleResult(
        scenario: .immediateSale,
        location: homeLocation,
        outboundLogisticsCost: homeLocation == nil ? nil : 0
      )
    let homeListedSale =
      plan.homeListedSale
      ?? unavailableSaleResult(
        scenario: .listedSale,
        location: homeLocation,
        outboundLogisticsCost: homeLocation == nil ? nil : 0
      )
    let mainContractSale =
      plan.mainContractSale
      ?? unavailableSaleResult(
        scenario: .contractSale,
        location: runtime.productionBasis.mainTradingLocation?.location
      )
    let homeContractSale =
      plan.homeContractSale
      ?? unavailableSaleResult(
        scenario: .contractSale,
        location: homeLocation,
        outboundLogisticsCost: homeLocation == nil ? nil : 0
      )
    let coalitionLocation =
      runtime.productionBasis.coalitionTradingLocation?.location
    let coalitionImmediateSale =
      plan.coalitionImmediateSale
      ?? unavailableSaleResult(
        scenario: .immediateSale,
        location: coalitionLocation
      )
    let coalitionListedSale =
      plan.coalitionListedSale
      ?? unavailableSaleResult(
        scenario: .listedSale,
        location: coalitionLocation
      )
    let coalitionContractSale =
      plan.coalitionContractSale
      ?? unavailableSaleResult(
        scenario: .contractSale,
        location: coalitionLocation
      )
    Panel(title: "Sale scenario overview") {
      Text(
        "Shared production and Main Hub to Home Hub delivery costs are shown once above. Every preview below already includes the logistics and fees required by that sale location."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      LazyVGrid(
        columns: [
          GridItem(
            .adaptive(minimum: 420, maximum: 680),
            alignment: .top
          )
        ],
        alignment: .leading,
        spacing: DesignTokens.spacingMD
      ) {
        saleScenarioPreview(
          title: "Immediate sale · Main Hub",
          result: plan.immediateSale,
          hub: .main,
          plan: plan
        )
        saleScenarioPreview(
          title: "Listed sale · Main Hub",
          result: plan.listedSale,
          hub: .main,
          plan: plan
        )
        saleScenarioPreview(
          title: "Contract sale · Main Hub",
          result: mainContractSale,
          hub: .main,
          plan: plan
        )
        saleScenarioPreview(
          title: "Immediate sale · Home Hub",
          result: homeImmediateSale,
          hub: .home,
          plan: plan
        )
        saleScenarioPreview(
          title: "Listed sale · Home Hub",
          result: homeListedSale,
          hub: .home,
          plan: plan
        )
        saleScenarioPreview(
          title: "Contract sale · Home Hub",
          result: homeContractSale,
          hub: .home,
          plan: plan
        )
        saleScenarioPreview(
          title: "Immediate sale · Coalition Hub",
          result: coalitionImmediateSale,
          hub: .coalition,
          plan: plan
        )
        saleScenarioPreview(
          title: "Listed sale · Coalition Hub",
          result: coalitionListedSale,
          hub: .coalition,
          plan: plan
        )
        saleScenarioPreview(
          title: "Contract sale · Coalition Hub",
          result: coalitionContractSale,
          hub: .coalition,
          plan: plan
        )
        DeferredViewBody {
          allianceScenarioCard(plan, isHistorical: isHistorical)
        }
      }
    }
  }

  @ViewBuilder
  private func plannerResultDetails(
    _ plan: IndustryPlanSnapshot,
    isHistorical: Bool
  ) -> some View {
    if let refiningPlan = plan.compressedOreRefining {
      compressedOreRefiningPanel(refiningPlan, plan: plan)
    } else if runtime.productionBasis.compressedOreRefining.isEnabled
      || plan.warnings.contains(where: {
        $0.code == "refining.comparison-disabled"
      })
    {
      compressedOreRefiningStatusPanel(plan)
    }
    materialPanel(
      title: "Raw materials",
      description:
        "Every raw input is bought at the cheapest selected location unless you choose otherwise.",
      sections: materialSections(
        for: plan.materials.filter { !$0.isProducedMaterial },
        fallback: "Other raw materials"
      ),
      allowsProcurement: true
    )
    materialPanel(
      title: "Produced materials & intermediates",
      description:
        "The Planner uses the cheaper of building and buying, including logistics. A choice you make here stays until you reset it.",
      sections: materialSections(
        for: plan.materials.filter(\.isProducedMaterial),
        fallback: "Other produced materials"
      ),
      allowsProcurement: true
    )
    if isHistorical {
      warehouseReplenishmentPanel(plan)
    }
  }

  /// Only warnings that change the result or require action: informational notes are hidden,
  /// identical messages from several planner stages appear once, blocking ones come first.
  nonisolated static func decisiveWarnings(_ warnings: [DomainWarning]) -> [DomainWarning] {
    var seenMessages: Set<String> = []
    let decisive = warnings.filter {
      $0.severity != .information && seenMessages.insert($0.message).inserted
    }
    return decisive.filter { $0.severity == .blocking }
      + decisive.filter { $0.severity != .blocking }
  }

  private func financeOverviewPanel(
    _ plan: IndustryPlanSnapshot
  ) -> some View {
    let breakdown = plan.costBreakdown
    let inboundAssessment = inboundLogisticsAssessment(
      result: plan.immediateSale,
      plan: plan
    )
    return Panel(title: "Financial overview") {
      Text(
        "Open a cost block to inspect its composition. Warehouse consumption and Reprocessing fees are marked as included amounts and are never added a second time."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      if plan.materialValuationSources?.isEmpty == false {
        Label(
          "Warehouse consumption is the part of the cost of this order without warehouse that no longer has to be paid. The total stays the same with and without warehouse.",
          systemImage: "info.circle"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }
      LazyVGrid(
        columns: [
          GridItem(
            .adaptive(minimum: 360, maximum: 620),
            alignment: .top
          )
        ],
        alignment: .leading,
        spacing: DesignTokens.spacingMD
      ) {
        let mainHub = runtime.tradeLocation(for: .main)
        financeOverviewCard(
          section: .materials,
          title: PlannerMaterialCardText.title(
            materials: plan.materials,
            usesRefining: plan.compressedOreRefining != nil,
            hasValuationSources: plan.materialValuationSources?.isEmpty == false,
            mainHub: mainHub
          ),
          value: formatISK(plan.materialCost)
        ) {
          costMetric(
            "Purchased materials",
            breakdown?.purchasedMaterialCost,
            explanation: PlannerMaterialCardText.purchasedExplanation(
              materials: plan.materials,
              mainHub: mainHub
            )
          )
          costMetric(
            "Warehouse replacement value (included)",
            breakdown?.stockMaterialCost,
            explanation:
              "Warehouse materials count at their share of what this order would cost without warehouse. This amount is already part of material procurement."
          )
          if let refiningFee = breakdown?.refiningCost {
            costMetric(
              "Reprocessing fee (included)",
              refiningFee,
              explanation:
                "The confirmed facility fee is applied to the adjusted value of the mineral output and is already part of selected material procurement."
            )
          }
          Text(
            AppLocalization.text(
              plan.compressedOreRefining == nil
                ? "Purchased and warehouse quantities are valued together so the same Main Hub market depth is not reused."
                : "Compressed ore, remaining direct purchases, warehouse value and the confirmed Reprocessing fee form the selected procurement cost."
            )
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        }
        financeOverviewCard(
          section: .warehouse,
          title: "Warehouse consumption",
          value: formatISK(plan.warehouseConsumptionValue),
          annotation: "Included in material procurement"
        ) {
          costMetric(
            "Warehouse replacement value",
            plan.warehouseConsumptionValue,
            explanation:
              "The part of the cost without warehouse that the combined warehouse covers. It is shown separately for information and is not added again."
          )
          if plan.materialValuationSources?.isEmpty == false {
            costMetric(
              "Market value of warehouse consumption (information)",
              plan.warehouseMarketValue,
              explanation:
                "What the same units would cost at market prices. It is not part of the costs."
            )
          }
        }
        financeOverviewCard(
          section: .blueprints,
          title: "BPC/BPO",
          value: formatISK(breakdown?.blueprintCosts?.acceptedTotal)
        ) {
          if let blueprintCosts = breakdown?.blueprintCosts {
            blueprintCostDetails(
              blueprintCosts,
              requests: plan.requests,
              plan: plan
            )
          } else {
            Text("Blueprint cost breakdown unavailable")
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
          }
        }
        financeOverviewCard(
          section: .installation,
          title: "Installation",
          value: formatISK(plan.installationCost)
        ) {
          costMetric(
            "System cost index",
            breakdown?.systemIndexCost,
            explanation:
              "The system cost index contribution for all jobs selected for production."
          )
          costMetric(
            "Facility tax",
            breakdown?.facilityTax,
            explanation:
              "The configured facility tax contribution for all selected jobs."
          )
          costMetric(
            "SCC surcharge",
            breakdown?.sccSurcharge,
            explanation:
              "The SCC surcharge contribution for all selected jobs."
          )
          costMetric(
            "Alpha surcharge",
            breakdown?.alphaSurcharge,
            explanation:
              "The clone-state surcharge contribution. An unavailable value remains unavailable rather than being treated as zero."
          )
          Text(installationCostEquation(plan))
            .appFont(.caption.monospacedDigit())
            .foregroundStyle(DesignTokens.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        financeOverviewCard(
          section: .inboundLogistics,
          title: "Delivery · Main Hub → Home Hub",
          value: logisticsRouteValue(inboundAssessment),
          annotation: "Included in every sale scenario",
          valueColor: logisticsRouteColor(inboundAssessment.status)
        ) {
          logisticsRouteSection(
            title: "Delivery · Main Hub → Home Hub",
            assessment: inboundAssessment,
            accessibilityPrefix: "planner.shared.inbound"
          )
        }
        // Several products show these per product in the table of step 4.
        if plan.requests.count == 1 || plan.productEconomics == nil || historicalPlan != nil {
          financeOverviewCard(
            section: .productionSubtotal,
            title: "Production subtotal",
            value: formatISK(breakdown?.productionCostBeforeLogistics),
            annotation: "Before Main Hub to Home Hub delivery"
          ) {
            costMetric(
              "Material procurement",
              plan.materialCost,
              explanation:
                "The complete selected material procurement value, including separately identified warehouse and Reprocessing amounts."
            )
            costMetric(
              "BPC/BPO",
              breakdown?.blueprintCosts?.acceptedTotal,
              explanation:
                "Consumed BPC acquisition cost plus the entered allocation for reusable BPOs."
            )
            costMetric(
              "Installation",
              plan.installationCost,
              explanation:
                "System-index, facility-tax, SCC and clone-surcharge components for the selected jobs."
            )
            Text(totalCostEquation(plan))
              .appFont(.caption.monospacedDigit())
              .foregroundStyle(DesignTokens.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          financeOverviewCard(
            section: .landedProductionCost,
            title: "Production cost including delivery",
            value: formatISK(breakdown?.totalProductionCost)
          ) {
            costMetric(
              "Production subtotal",
              breakdown?.productionCostBeforeLogistics,
              explanation:
                "Material procurement plus BPC/BPO allocation and installation before logistics."
            )
            costMetric(
              "Main Hub to Home Hub delivery",
              inboundAssessment.cost,
              explanation:
                "The selected inbound route cost after compressed-ore substitution and contract splitting."
            )
            costMetric(
              "Production cost per unit",
              plan.productionCostPerOutputUnit,
              explanation:
                "The landed production cost divided by the actual top-level output units. For mixed products this is an aggregate average."
            )
            Text(
              "This landed total is the shared cost basis already included in every sale-scenario result below."
            )
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
          }
          financeOverviewCard(
            section: .costPerItem,
            title: "Cost per item",
            value: formatUnitISK(
              plan.minimumListingPricePerOutputUnit
                ?? plan.productionCostPerOutputUnit
            ),
            annotation: costPerItemAnnotation(plan)
          ) {
            costMetric(
              "Production cost including delivery",
              breakdown?.totalProductionCost,
              explanation:
                "The landed production cost, including the selected Main Hub to Home Hub delivery."
            )
            ExplainedPlannerMetricRow(
              label: "Produced units",
              value: plan.plannedOutputUnits.map { $0.formatted() }
                ?? AppLocalization.text("Unavailable"),
              explanation: AppLocalization.text(
                "The top-level output units of this plan used as the divisor."
              ),
              highlightsValue: true
            )
            ExplainedPlannerMetricRow(
              label: "Sales tax · broker fee",
              value: plan.listingFeeRates.map {
                "\(formatFeeRate($0.salesTax)) · \(formatFeeRate($0.brokerFee))"
              } ?? AppLocalization.text("Unavailable"),
              explanation: AppLocalization.text(
                "The configured sales tax and broker fee rates used by the listed-sale scenarios."
              ),
              highlightsValue: true
            )
            ExplainedPlannerMetricRow(
              label: "Minimum listing price incl. fees",
              value: formatUnitISK(plan.minimumListingPricePerOutputUnit),
              explanation: AppLocalization.text(
                "Cost per item divided by (1 − sales tax − broker fee). A sell order at this price exactly covers production, delivery, sales tax and broker fee. Relisting fees and outbound transport are not included."
              ),
              highlightsValue: true
            )
            Text(
              "Cost per item is the break-even before market fees; the minimum listing price includes sales tax and broker fee. For several products both are aggregate averages, not prices per product."
            )
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
    }
  }

  /// The card headline is the minimum listing price including fees; the
  /// annotation carries the break-even before fees. Without fee rates the
  /// headline falls back to the cost before fees and says so.
  private func costPerItemAnnotation(_ plan: IndustryPlanSnapshot) -> String {
    let average = plan.requests.count > 1
    guard plan.minimumListingPricePerOutputUnit != nil else {
      return AppLocalization.text(
        average
          ? "Average across all products · before market fees"
          : "Minimum listing price before market fees"
      )
    }
    return AppLocalization.format(
      average
        ? "Average incl. sales tax and broker fee · before fees: %@"
        : "Incl. sales tax and broker fee · before fees: %@",
      formatUnitISK(plan.productionCostPerOutputUnit)
    )
  }

  private func formatFeeRate(_ rate: Double) -> String {
    rate.formatted(.percent.precision(.fractionLength(0...2)))
  }

  /// Per-item values keep cents so cheap items are not rounded to a misleading price.
  private func formatUnitISK(_ value: Double?) -> String {
    guard let value else { return AppLocalization.text("Unavailable") }
    return value.formatted(
      .currency(code: "ISK").precision(.fractionLength(0...2))
    )
  }

  private func financeOverviewCard<Details: View>(
    section: PlannerFinanceSection,
    title: String,
    value: String,
    annotation: String? = nil,
    valueColor: Color = DesignTokens.highlight,
    @ViewBuilder details: () -> Details
  ) -> some View {
    let expansion = disclosureBinding(
      id: section.rawValue,
      encodedIDs: $expandedFinanceDisclosureIDs
    )
    return VStack(alignment: .leading, spacing: 0) {
      FullWidthDisclosure(isExpanded: expansion) {
        VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
          Text(LocalizedStringKey(title))
            .appFont(.subheadline.weight(.semibold))
          Text(value)
            .appFont(.title3.monospacedDigit().weight(.semibold))
            .foregroundStyle(valueColor)
            .minimumScaleFactor(0.75)
          if let annotation {
            Text(LocalizedStringKey(annotation))
              .appFont(.caption2)
              .foregroundStyle(DesignTokens.textSecondary)
          }
        }
      } content: {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          Divider()
          details()
        }
        .padding(.top, DesignTokens.spacingSM)
      }
      .accessibilityLabel(
        AppLocalization.format("Finance details · %@", title.localizedUI)
      )
      .accessibilityIdentifier("planner.finance.\(section.rawValue).details")
    }
    .padding(DesignTokens.spacingMD)
    .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cardRadius))
  }

  private func compressedOreRefiningPanel(
    _ refiningPlan: CompressedOreRefiningPlan,
    plan: IndustryPlanSnapshot
  ) -> some View {
    Panel(title: "Compressed ore refining") {
      FullWidthDisclosure(isExpanded: $isCompressedOreRefiningExpanded) {
        HStack(spacing: DesignTokens.spacingSM) {
          Text(
            AppLocalization.format(
              "%lld selected compressed ores",
              Int64(refiningPlan.purchases.count)
            )
          )
          Spacer(minLength: DesignTokens.spacingSM)
          Text(formatISK(refiningPlan.savings))
            .appFont(.body.monospacedDigit())
            .foregroundStyle(DesignTokens.positive)
        }
      } content: {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          costMetric(
            "Direct mineral route",
            refiningPlan.directLandedCost,
            explanation:
              "Complete direct Main Hub mineral procurement plus its inbound logistics before compressed ore substitution."
          )
          costMetric(
            "Selected ore route",
            refiningPlan.selectedLandedCost,
            explanation:
              "Selected compressed ore, remaining direct purchases, confirmed Reprocessing fees and complete inbound logistics."
          )
          costMetric(
            "Refining savings",
            refiningPlan.savings,
            explanation:
              "The selected landed cost is subtracted from the complete direct mineral route. A compressed-ore route is used only when this result is positive."
          )
          ForEach(refiningPlan.purchases) { purchase in
            VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
              HStack(
                alignment: .firstTextBaseline,
                spacing: DesignTokens.spacingSM
              ) {
                EVEItemText(
                  value: purchase.oreName,
                  typeID: purchase.oreTypeID,
                  accessibilityIdentifier:
                    "planner.refining.ore.\(purchase.oreTypeID).copy"
                )
                Spacer(minLength: DesignTokens.spacingSM)
                Text(
                  AppLocalization.format(
                    "%lld units · %lld batches",
                    purchase.quantity,
                    purchase.batches
                  )
                )
                .appFont(.caption.monospacedDigit())
              }
              LabeledContent("Reprocessing facility") {
                EVEEntityText(
                  value: purchase.facility.structureName,
                  font: .body,
                  lineLimit: 2,
                  accessibilityIdentifier:
                    "planner.refining.facility.\(purchase.facility.structureID.uuidString).copy"
                )
              }
              LabeledContent("Solar system") {
                EVEEntityText(
                  value: purchase.facility.solarSystemName,
                  font: .body,
                  lineLimit: 2,
                  accessibilityIdentifier:
                    "planner.refining.system.\(purchase.facility.solarSystemID).copy"
                )
              }
              LabeledContent("Planned refiner") {
                EVEEntityText(
                  value: purchase.character.characterName,
                  font: .body,
                  lineLimit: 2,
                  accessibilityIdentifier:
                    "planner.refining.character.\(purchase.character.characterID).copy"
                )
              }
              LabeledContent("Facility base yield") {
                Text(
                  purchase.facility.baseYieldMultiplier.formatted(
                    .percent.precision(.fractionLength(2))
                  )
                )
                .appFont(.body.monospacedDigit())
              }
              LabeledContent("Yield after skills and planned implant") {
                Text(
                  purchase.yieldMultiplier.formatted(
                    .percent.precision(.fractionLength(2))
                  )
                )
                .appFont(.body.monospacedDigit())
              }
              Text(
                "The facility base yield comes from the configured Reprocessing service or the stronger compatible Reprocessing rig, including the structure and security-space bonuses. Character skills and the planned implant are applied afterwards."
              )
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
              LabeledContent("Skills") {
                Text(
                  AppLocalization.format(
                    "Reprocessing %lld · Efficiency %lld · Ore %lld · %@",
                    Int64(purchase.character.reprocessingLevel),
                    Int64(purchase.character.reprocessingEfficiencyLevel),
                    Int64(purchase.character.oreProcessingLevel),
                    AppLocalization.text(purchase.character.skillsState.rawValue)
                  )
                )
                .appFont(.caption.monospacedDigit())
              }
              LabeledContent("Planned implant") {
                let implant = purchase.character.implant ?? .none
                if let typeID = implant.typeID {
                  VStack(
                    alignment: .trailing,
                    spacing: DesignTokens.spacingXS
                  ) {
                    EVEItemText(
                      value: implant.name,
                      typeID: typeID,
                      font: .caption,
                      lineLimit: 2,
                      accessibilityIdentifier:
                        "planner.refining.implant.\(purchase.character.characterID).copy"
                    )
                    Text(
                      AppLocalization.format(
                        "+%@ Reprocessing yield",
                        implant.yieldBonusPercent.formatted(
                          .number.precision(.fractionLength(0))
                        ) + "%"
                      )
                    )
                    .appFont(.caption.monospacedDigit())
                    .foregroundStyle(DesignTokens.positive)
                  }
                } else {
                  Text("No Reprocessing implant")
                    .foregroundStyle(DesignTokens.textSecondary)
                }
              }
              Text(
                "The implant is a planning assumption and does not describe the character's current live clone."
              )
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
              LabeledContent("Reprocessing fee") {
                Text(formatISK(purchase.refiningFee))
                  .appFont(.body.monospacedDigit())
              }
              VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
                Text("Mineral output")
                  .appFont(.caption.bold())
                  .foregroundStyle(DesignTokens.textSecondary)
                ForEach(purchase.outputs, id: \.typeID) { output in
                  HStack(spacing: DesignTokens.spacingSM) {
                    if let name = output.name {
                      EVEItemText(
                        value: name,
                        typeID: output.typeID,
                        accessibilityIdentifier:
                          "planner.refining.output.\(output.typeID).copy"
                      )
                    } else if let material = plan.materials.first(where: {
                      $0.typeID == output.typeID
                    }) {
                      EVEItemText(
                        value: material.name,
                        typeID: output.typeID,
                        accessibilityIdentifier:
                          "planner.refining.output.\(output.typeID).copy"
                      )
                    } else {
                      Text(
                        AppLocalization.format(
                          "Unresolved mineral type %lld",
                          output.typeID
                        )
                      )
                      .foregroundStyle(DesignTokens.caution)
                    }
                    Spacer(minLength: DesignTokens.spacingSM)
                    VStack(alignment: .trailing, spacing: 2) {
                      Text(output.quantity.formatted())
                        .appFont(.body.monospacedDigit())
                      if let usedInPlan = output.usedInPlan {
                        Text(
                          AppLocalization.format(
                            "Used in this plan: %lld",
                            usedInPlan
                          )
                        )
                        .appFont(.caption.monospacedDigit())
                        .foregroundStyle(DesignTokens.textSecondary)
                      }
                      if let surplus = output.surplusToWarehouse,
                        surplus > 0
                      {
                        Text(
                          AppLocalization.format(
                            "Planned warehouse surplus: %lld",
                            surplus
                          )
                        )
                        .appFont(.caption.monospacedDigit())
                        .foregroundStyle(DesignTokens.positive)
                      }
                    }
                  }
                }
                Text(
                  "Only the required share covers this plan. Any excess is planned as warehouse intake. The complete ore purchase, transport and Reprocessing fee remain assigned to this product; no surplus credit is deducted."
                )
                .appFont(.caption)
                .foregroundStyle(DesignTokens.textSecondary)
              }
            }
            .padding(DesignTokens.spacingSM)
            .background(DesignTokens.elevated)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
          }
          Text(
            "Yield combines the facility base yield, all three Reprocessing skill multipliers and the implant selected for that character."
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        }
        .padding(.top, DesignTokens.spacingSM)
      }
      .accessibilityIdentifier("planner.refining.disclosure")
    }
  }

  private func compressedOreRefiningStatusPanel(
    _ plan: IndustryPlanSnapshot
  ) -> some View {
    let reason = plan.warnings.first {
      $0.code.hasPrefix("refining.")
    }?.message
    return Panel(title: "Compressed ore comparison") {
      FullWidthDisclosure(isExpanded: $isCompressedOreRefiningExpanded) {
        Label(
          "Direct mineral route retained",
          systemImage: "shippingbox.and.arrow.backward.fill"
        )
        .foregroundStyle(DesignTokens.caution)
      } content: {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          Text(
            AppLocalization.text(
              reason ?? "The comparison was not used for this calculation."
            )
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
          Text(
            AppLocalization.format(
              "This plan was calculated on %@. Recalculate after changing logistics or Refining settings.",
              plan.createdAt.formatted(date: .abbreviated, time: .shortened)
            )
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        }
        .padding(.top, DesignTokens.spacingSM)
      }
      .accessibilityIdentifier("planner.refining.disclosure")
    }
  }

  private func totalCostEquation(_ plan: IndustryPlanSnapshot) -> String {
    AppLocalization.format(
      "%@ material procurement + %@ BPC/BPO + %@ installation = %@ production cost before logistics.",
      formatISK(plan.materialCost),
      formatISK(plan.costBreakdown?.blueprintCosts?.acceptedTotal),
      formatISK(plan.installationCost),
      formatISK(plan.costBreakdown?.productionCostBeforeLogistics)
    )
  }

  private func installationCostEquation(
    _ plan: IndustryPlanSnapshot
  ) -> String {
    AppLocalization.format(
      "%@ system cost index + %@ facility tax + %@ SCC surcharge + %@ Alpha surcharge = %@ installation.",
      formatISK(plan.costBreakdown?.systemIndexCost),
      formatISK(plan.costBreakdown?.facilityTax),
      formatISK(plan.costBreakdown?.sccSurcharge),
      formatISK(plan.costBreakdown?.alphaSurcharge),
      formatISK(plan.installationCost)
    )
  }

  private func metric(_ label: String, _ value: Double?) -> some View {
    LabeledContent {
      Text(formatISK(value))
        .appFont(.body.monospacedDigit())
        .foregroundStyle(DesignTokens.highlight)
    } label: {
      Text(LocalizedStringKey(label))
    }
  }

  private func costMetric(
    _ label: String,
    _ value: Double?,
    explanation: String
  ) -> some View {
    ExplainedPlannerMetricRow(
      label: label,
      value: formatISK(value),
      explanation: AppLocalization.text(explanation),
      highlightsValue: true
    )
  }

  /// The sale shown as selected in a single-product plan. A historical plan
  /// marks only what was decided, never a suggestion.
  private func selectedSale(
    of plan: IndustryPlanSnapshot
  ) -> PlannerProfitabilityScenario? {
    guard let product = PlannerProfitability(plan: plan).products.first,
      historicalPlan == nil || !product.isSuggestion
    else { return nil }
    return product.selected
  }

  private static func targetMarketTitle(
    _ market: PlannerTargetMarket
  ) -> String {
    switch market {
    case .mainHub: AppLocalization.text("Main Hub")
    case .homeHub: AppLocalization.text("Home Hub")
    case .coalitionHub: AppLocalization.text("Coalition Hub")
    case .allianceMarket: AppLocalization.text("Alliance market")
    }
  }

  @ViewBuilder
  private func targetMarketPanel(_ plan: IndustryPlanSnapshot) -> some View {
    let suggestion = PlannerTargetMarketSuggestion.suggest(plan)
    Panel(title: "Target market") {
      LabeledContent(
        "Target market",
        value: plan.targetMarket.map(Self.targetMarketTitle)
          ?? AppLocalization.text("Not chosen")
      )
      if let suggestion {
        Text(
          AppLocalization.format(
            "Suggestion: %@ (highest available profit %@)",
            Self.targetMarketTitle(suggestion.market),
            formatISK(suggestion.profit)
          )
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      } else {
        Text(
          "No sale scenario has an available, final profit, so no target market is suggested."
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }
      Text(
        "The target market is a decision label saved with the draft, the plan and the Production Overview. It does not change the calculation; the selected hub is outlined in the sale scenarios below."
      )
      .appFont(.caption2)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  /// Every card builds in a body pass of its own: ten cards with their
  /// details inline are too large for the Debug stack (see `DeferredViewBody`).
  private func saleScenarioPreview(
    title: String,
    result: SaleScenarioResult,
    hub: PlannerSaleHub,
    plan: IndustryPlanSnapshot
  ) -> some View {
    DeferredViewBody {
      saleScenarioCard(title: title, result: result, hub: hub, plan: plan)
    }
  }

  private func saleScenarioCard(
    title: String,
    result: SaleScenarioResult,
    hub: PlannerSaleHub,
    plan: IndustryPlanSnapshot
  ) -> some View {
    let isExpanded = isSaleDetailsExpanded(result.scenario, hub: hub)
    return VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      FullWidthDisclosureButton(
        isExpanded: isExpanded,
        action: { toggleSaleDetails(for: result.scenario, hub: hub) },
        fillsAvailableHeight: !isExpanded
      ) {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          Text(LocalizedStringKey(title))
            .appFont(.subheadline.weight(.semibold))
          HStack(alignment: .top, spacing: DesignTokens.spacingMD) {
            scenarioPreviewMetric(
              label: pendingMetricLabel(base: "Profit", result: result),
              value: formatISK(result.profit),
              isPrimary: true
            )
            Divider()
            scenarioPreviewMetric(
              label: pendingMetricLabel(base: "ROI", result: result),
              value: formatPercent(result.roi),
              isPrimary: false
            )
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .accessibilityLabel(
        AppLocalization.format(
          "%@ · %@",
          title.localizedUI,
          AppLocalization.text(
            isExpanded
              ? "Hide calculation details"
              : "Show calculation details"
          )
        )
      )
      .accessibilityIdentifier(
        "planner.sale.\(hub.rawValue).\(result.scenario.rawValue).details"
      )
      if result.hasPendingScenarioCost {
        Label(
          "Pending costs are not treated as 0 ISK.",
          systemImage: "exclamationmark.triangle.fill"
        )
        .appFont(.caption2)
        .foregroundStyle(DesignTokens.caution)
      }
      if result.hasProvisionalPublicContractReference {
        Label(
          "Provisional contract estimate from the comparable offers observed so far.",
          systemImage: "clock.badge.exclamationmark"
        )
        .appFont(.caption2)
        .foregroundStyle(DesignTokens.caution)
      }
      if isExpanded {
        Divider()
        saleScenarioDetails(result: result, plan: plan, hub: hub)
          .transition(.opacity.combined(with: .move(edge: .top)))
      }
    }
    .padding(DesignTokens.spacingMD)
    .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cardRadius))
    .overlay {
      if selectedSale(of: plan).map({
        $0.market.rawValue == hub.rawValue && $0.scenario == result.scenario
      }) == true {
        RoundedRectangle(cornerRadius: DesignTokens.cardRadius)
          .stroke(DesignTokens.accent, lineWidth: 2)
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier(
      "planner.sale.\(hub.rawValue).\(result.scenario.rawValue).preview"
    )
    .accessibilityValue(
      selectedSale(of: plan).map {
        $0.market.rawValue == hub.rawValue && $0.scenario == result.scenario
      } == true
        ? AppLocalization.text("Selected target market") : ""
    )
  }

  @ViewBuilder
  private func saleScenarioDetails(
    result: SaleScenarioResult,
    plan: IndustryPlanSnapshot,
    hub: PlannerSaleHub
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text(scenarioSummary(result.scenario, result: result, hub: hub))
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
      if let locationName = result.marketLocation?.name {
        LabeledContent("Sale location") {
          EVEEntityText(
            value: locationName,
            font: .caption,
            lineLimit: 2,
            accessibilityIdentifier:
              "planner.sale.\(hub.rawValue).\(result.scenario.rawValue).location.copy"
          )
        }
      } else {
        LabeledContent("Sale location") {
          Text("Unavailable")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      logisticsRouteSection(
        title: "Delivery · Home Hub → sale location",
        assessment: outboundLogisticsAssessment(
          result: result,
          plan: plan,
          hub: hub
        ),
        accessibilityPrefix:
          "planner.sale.\(hub.rawValue).\(result.scenario.rawValue).outbound"
      )
      costMetric(
        pendingMetricLabel(base: "Scenario total cost", result: result),
        result.totalCost,
        explanation: scenarioTotalCostExplanation(result: result)
      )
      Divider()
      Text("Revenue and fees")
        .appFont(.caption.bold())
        .foregroundStyle(DesignTokens.textSecondary)
      costMetric(
        "Gross revenue",
        result.grossRevenue,
        explanation: grossRevenueExplanation(
          for: result.scenario,
          result: result,
          hub: hub
        )
      )
      costMetric(
        "Sales tax",
        result.salesTax,
        explanation: salesTaxExplanation(for: result.scenario)
      )
      costMetric(
        "Broker fee",
        result.brokerFee,
        explanation: brokerFeeExplanation(for: result.scenario)
      )
      if result.scenario == .contractSale {
        costMetric(
          "Public-contract fee",
          result.contractFee,
          explanation:
            "The owner-entered personal fee for issuing this public Item Exchange contract. An unconfirmed fee remains unavailable and is not silently treated as 0 ISK."
        )
      }
      costMetric(
        pendingMetricLabel(base: "Net revenue", result: result),
        result.grossOrNetRevenue,
        explanation:
          "Gross revenue minus every applicable and confirmed sales or contract fee."
      )
      costMetric(
        pendingMetricLabel(base: "Profit", result: result),
        result.profit,
        explanation: profitExplanation(result)
      )
      explainedPercent(
        pendingMetricLabel(base: "Margin", result: result),
        result.margin,
        explanation: marginExplanation(result)
      )
      explainedPercent(
        pendingMetricLabel(base: "ROI", result: result),
        result.roi,
        explanation: roiExplanation(result)
      )
      if result.hasPendingScenarioCost {
        Label(
          pendingScenarioNotice(result),
          systemImage: "exclamationmark.triangle.fill"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }
      if result.hasProvisionalPublicContractReference {
        Label(
          "The Public Contracts index is still updating or incomplete. The calculation uses the lowest comparable offer observed so far, not a claimed complete-universe minimum.",
          systemImage: "clock.badge.exclamationmark"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }
      Divider()
      Text("Calculation details")
        .appFont(.caption.bold())
        .foregroundStyle(DesignTokens.textSecondary)
      calculationDetail(
        title: "Market valuation",
        text: marketValuationDetail(for: result, hub: hub)
      )
      calculationDetail(
        title: "Net revenue",
        text: netRevenueEquation(result)
      )
      calculationDetail(
        title: "Profit",
        text: profitEquation(result, totalCost: result.totalCost)
      )
      calculationDetail(
        title: "Margin",
        text: percentageEquation(
          numerator: result.profit,
          denominator: result.grossOrNetRevenue,
          result: result.margin
        )
      )
      calculationDetail(
        title: "ROI",
        text: percentageEquation(
          numerator: result.profit,
          denominator: result.totalCost,
          result: result.roi
        )
      )
      if !result.quotes.isEmpty {
        Divider()
        Text("Market inputs")
          .appFont(.caption.bold())
          .foregroundStyle(DesignTokens.textSecondary)
        ForEach(result.quotes) { quote in
          marketQuoteDetail(
            quote,
            scenario: result.scenario,
            result: result,
            typeID: quote.typeID,
            productName: productName(for: quote.typeID, in: plan)
          )
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityIdentifier(
      "planner.sale.\(hub.rawValue).\(result.scenario.rawValue).expanded"
    )
  }

  private func scenarioPreviewMetric(
    label: String,
    value: String,
    isPrimary: Bool
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text(LocalizedStringKey(label))
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
        .lineLimit(2)
      Text(value)
        .appFont(
          isPrimary
            ? .headline.monospacedDigit()
            : .title3.monospacedDigit().weight(.semibold)
        )
        .foregroundStyle(DesignTokens.highlight)
        .lineLimit(2)
        .minimumScaleFactor(0.75)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func explainedMetric(
    _ label: String,
    _ value: Double?,
    explanation: String
  ) -> some View {
    ExplainedPlannerMetricRow(
      label: label,
      value: formatISK(value),
      explanation: AppLocalization.text(explanation),
      highlightsValue: true
    )
  }

  private func explainedPercent(
    _ label: String,
    _ value: Double?,
    explanation: String
  ) -> some View {
    ExplainedPlannerMetricRow(
      label: label,
      value: formatPercent(value),
      explanation: AppLocalization.text(explanation),
      highlightsValue: false
    )
  }

  private func scenarioTotalCostExplanation(
    result: SaleScenarioResult
  ) -> String {
    if result.hasPendingManualTransportCost {
      return AppLocalization.text(
        "Production subtotal plus every calculated route. A manually planned route is shown as an explicit additional cost and is not treated as 0 ISK. Profit, margin and ROI are provisional values before that transport. Prohibited or otherwise unavailable routes still keep the calculation unavailable."
      )
    }
    return AppLocalization.text(
      "Production subtotal plus Route 1 and, where the selected sale location requires it, Route 2. A prohibited or otherwise unavailable route keeps the scenario total and profit unavailable instead of treating transport as free."
    )
  }

  private func pendingMetricLabel(
    base: String,
    result: SaleScenarioResult
  ) -> String {
    switch (
      result.hasPendingManualTransportCost,
      result.hasPendingPublicContractFee
    ) {
    case (true, true):
      return AppLocalization.format("%@ before pending costs", base)
    case (true, false):
      return AppLocalization.format("%@ before manual transport", base)
    case (false, true):
      return AppLocalization.format("%@ before public-contract fee", base)
    case (false, false):
      return base
    }
  }

  private func pendingScenarioNotice(_ result: SaleScenarioResult) -> String {
    switch (
      result.hasPendingManualTransportCost,
      result.hasPendingPublicContractFee
    ) {
    case (true, true):
      return AppLocalization.text(
        "These are provisional upper-bound profitability values before manual transport and the personal public-contract fee. Both costs must still be deducted."
      )
    case (true, false):
      return AppLocalization.text(
        "These are provisional upper-bound profitability values before manual transport. Deduct the actual transport price from profit; margin and ROI will decrease accordingly."
      )
    case (false, true):
      return AppLocalization.text(
        "These are provisional profitability values before the personal public-contract fee. Configure the fee shown by EVE to obtain final net revenue, profit, margin and ROI."
      )
    case (false, false):
      return ""
    }
  }

  private func profitExplanation(_ result: SaleScenarioResult) -> String {
    result.hasPendingScenarioCost
      ? AppLocalization.text(
        "Revenue minus every currently known scenario cost. The displayed value is provisional; pending manual transport or public-contract fees must still be deducted."
      )
      : AppLocalization.text(
        "Net revenue minus the scenario total cost, including any finished-product transport to the sale location. A negative value means the plan would make a loss."
      )
  }

  private func marginExplanation(_ result: SaleScenarioResult) -> String {
    result.hasPendingScenarioCost
      ? AppLocalization.text(
        "Provisional profit divided by the currently known revenue basis. Pending costs will reduce this margin."
      )
      : AppLocalization.text(
        "Profit divided by net revenue. It shows how much of every ISK received after fees remains as profit."
      )
  }

  private func roiExplanation(_ result: SaleScenarioResult) -> String {
    result.hasPendingScenarioCost
      ? AppLocalization.text(
        "Provisional profit divided by currently known scenario costs. Pending costs will reduce the final ROI."
      )
      : AppLocalization.text(
        "Profit divided by the scenario total cost. It shows the estimated return after the transport required by this sale location."
      )
  }

  private func salesTaxExplanation(for scenario: PriceScenario) -> String {
    switch scenario {
    case .immediateSale, .listedSale:
      return AppLocalization.text(
        "CCP sales tax for the trader configured at this exact hub. It is deducted from gross revenue after the sale and is not a production cost."
      )
    case .contractSale:
      return AppLocalization.text(
        "0 ISK: this strategy does not use an EVE market sale, so no market sales tax is applied."
      )
    case .materialBuy:
      return AppLocalization.text("Not applicable to material purchases.")
    }
  }

  private func brokerFeeExplanation(for scenario: PriceScenario) -> String {
    switch scenario {
    case .immediateSale:
      return AppLocalization.text(
        "0 ISK: selling directly into an existing buy order does not create a non-immediate market order."
      )
    case .listedSale:
      return AppLocalization.text(
        "CCP broker and non-immediate-order fees for creating the sell order, using the trader, location and fee evidence configured for this exact hub. Regional CCP surcharges are included."
      )
    case .contractSale:
      return AppLocalization.text(
        "0 ISK: this strategy does not create a market order, so no market broker fee is applied."
      )
    case .materialBuy:
      return AppLocalization.text("Not applicable to material purchases.")
    }
  }

  private func isSaleDetailsExpanded(
    _ scenario: PriceScenario,
    hub: PlannerSaleHub
  ) -> Bool {
    switch (hub, scenario) {
    case (.main, .immediateSale): isImmediateSaleDetailsExpanded
    case (.main, .listedSale): isListedSaleDetailsExpanded
    case (.main, .contractSale): isMainContractSaleDetailsExpanded
    case (.home, .immediateSale): isHomeImmediateSaleDetailsExpanded
    case (.home, .listedSale): isHomeListedSaleDetailsExpanded
    case (.home, .contractSale): isHomeContractSaleDetailsExpanded
    case (.coalition, .immediateSale):
      isCoalitionImmediateSaleDetailsExpanded
    case (.coalition, .listedSale): isCoalitionListedSaleDetailsExpanded
    case (.coalition, .contractSale):
      isCoalitionContractSaleDetailsExpanded
    case (_, .materialBuy): false
    }
  }

  private func toggleSaleDetails(
    for scenario: PriceScenario,
    hub: PlannerSaleHub
  ) {
    switch (hub, scenario) {
    case (.main, .immediateSale):
      isImmediateSaleDetailsExpanded.toggle()
    case (.main, .listedSale):
      isListedSaleDetailsExpanded.toggle()
    case (.main, .contractSale):
      isMainContractSaleDetailsExpanded.toggle()
    case (.home, .immediateSale):
      isHomeImmediateSaleDetailsExpanded.toggle()
    case (.home, .listedSale):
      isHomeListedSaleDetailsExpanded.toggle()
    case (.home, .contractSale):
      isHomeContractSaleDetailsExpanded.toggle()
    case (.coalition, .immediateSale):
      isCoalitionImmediateSaleDetailsExpanded.toggle()
    case (.coalition, .listedSale):
      isCoalitionListedSaleDetailsExpanded.toggle()
    case (.coalition, .contractSale):
      isCoalitionContractSaleDetailsExpanded.toggle()
    case (_, .materialBuy):
      break
    }
  }

  private func calculationDetail(
    title: String,
    text: String
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text(LocalizedStringKey(title))
        .appFont(.caption.bold())
      Text(text)
        .appFont(.caption.monospacedDigit())
        .foregroundStyle(DesignTokens.textSecondary)
        .textSelection(.enabled)
    }
  }

  private func marketQuoteDetail(
    _ quote: PriceQuote,
    scenario: PriceScenario,
    result: SaleScenarioResult,
    typeID: Int64,
    productName: String
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      EVEItemText(value: productName, typeID: typeID)
      Text(quoteDetail(quote, scenario: scenario, result: result))
        .appFont(.caption.monospacedDigit())
        .foregroundStyle(DesignTokens.textSecondary)
        .textSelection(.enabled)
    }
    .padding(.vertical, DesignTokens.spacingXS)
  }

  private func scenarioSummary(
    _ scenario: PriceScenario,
    result: SaleScenarioResult,
    hub: PlannerSaleHub
  ) -> String {
    let marketName = saleMarketName(result: result, hub: hub)
    return switch scenario {
    case .immediateSale:
      AppLocalization.format(
        "Sells the planned output into current %@ buy orders, starting with the highest price. The full requested quantity must be covered.",
        marketName
      )
    case .listedSale:
      AppLocalization.format(
        "Estimates a sell order at the current lowest %@ sell price. It assumes the full quantity sells at that price; competition, price changes, relisting, and time to sale are not simulated.",
        marketName
      )
    case .contractSale:
      switch (
        result.hasProvisionalPublicContractReference,
        result.hasPendingPublicContractFee
      ) {
      case (true, true):
        AppLocalization.text(
          "Estimates a public Item Exchange sale from the lowest comparable single-type public contract price observed so far while the index is incomplete. The value is provisional, and the personal creation fee must still be added. Market sales tax and market broker fee are 0 ISK."
        )
      case (true, false):
        AppLocalization.text(
          "Estimates a public Item Exchange sale from the lowest comparable single-type public contract price observed so far while the index is incomplete. The value is provisional and the configured public-contract fees are deducted; market sales tax and market broker fee are 0 ISK."
        )
      case (false, true):
        AppLocalization.text(
          "Estimates a public Item Exchange sale from the lowest comparable single-type public contract price in the entire imported universe. ESI does not provide the personal creation-fee quote, so the values remain explicitly before that fee until it is configured. Market sales tax and market broker fee are 0 ISK."
        )
      case (false, false):
        AppLocalization.text(
          "Estimates a public Item Exchange sale from the lowest comparable single-type public contract price in the entire imported universe. The configured public-contract fees are deducted; EVE market sales tax and market broker fee are 0 ISK."
        )
      }
    case .materialBuy:
      AppLocalization.format(
        "Uses current %@ sell orders to estimate a material purchase.",
        marketName
      )
    }
  }

  private func grossRevenueExplanation(
    for scenario: PriceScenario,
    result: SaleScenarioResult,
    hub: PlannerSaleHub
  ) -> String {
    let marketName = saleMarketName(result: result, hub: hub)
    return switch scenario {
    case .immediateSale:
      AppLocalization.format(
        "The sum of planned product quantities multiplied by the current %@ buy orders that can fill them, from highest price downward.",
        marketName
      )
    case .listedSale:
      AppLocalization.format(
        "The planned product quantities multiplied by the current lowest %@ sell-order price for each product.",
        marketName
      )
    case .contractSale:
      result.hasProvisionalPublicContractReference
        ? AppLocalization.text(
          "The planned product quantities multiplied by the lowest comparable public Item Exchange contract unit price observed so far for each exact product. The incomplete index makes this value provisional."
        )
        : AppLocalization.text(
          "The planned product quantities multiplied by the lowest comparable public Item Exchange contract unit price for each exact product in the entire imported universe."
        )
    case .materialBuy:
      AppLocalization.format(
        "The material quantity multiplied by the current %@ sell-order prices needed to fill it.",
        marketName
      )
    }
  }

  private func marketValuationDetail(
    for result: SaleScenarioResult,
    hub: PlannerSaleHub
  ) -> String {
    let marketName = saleMarketName(result: result, hub: hub)
    let quotedProducts = result.quotes.count
    let quotedUnits = result.quotes.reduce(Int64(0)) {
      safeAdd($0, $1.quantity)
    }
    let filledUnits = result.quotes.reduce(Int64(0)) {
      safeAdd($0, $1.filledQuantity)
    }
    let productText = AppLocalization.format(
      quotedProducts == 1 ? "%lld product" : "%lld products",
      Int64(quotedProducts)
    )
    switch result.scenario {
    case .immediateSale:
      return AppLocalization.format(
        "%@, %@ planned units, %@ units matched against %@ buy orders. Gross revenue: %@.",
        productText,
        quotedUnits.formatted(),
        filledUnits.formatted(),
        marketName,
        formatISK(result.grossRevenue)
      )
    case .listedSale:
      return AppLocalization.format(
        "%@, %@ planned units, valued at the current lowest %@ sell-order price. Gross revenue: %@.",
        productText,
        quotedUnits.formatted(),
        marketName,
        formatISK(result.grossRevenue)
      )
    case .contractSale:
      if result.hasProvisionalPublicContractReference {
        return AppLocalization.format(
          "%@, %@ planned units, provisionally valued at the lowest comparable public single-type Item Exchange contract unit price observed so far. Gross contract revenue: %@.",
          productText,
          quotedUnits.formatted(),
          formatISK(result.grossRevenue)
        )
      }
      return AppLocalization.format(
        "%@, %@ planned units, valued at the lowest comparable public single-type Item Exchange contract unit price in the entire imported universe. Gross contract revenue: %@.",
        productText,
        quotedUnits.formatted(),
        formatISK(result.grossRevenue)
      )
    case .materialBuy:
      return AppLocalization.format(
        "%@, %@ units valued against %@ sell orders.",
        productText,
        quotedUnits.formatted(),
        marketName
      )
    }
  }

  private func saleMarketName(
    result: SaleScenarioResult,
    hub: PlannerSaleHub
  ) -> String {
    _ = result
    switch hub {
    case .main:
      return AppLocalization.text("Main Hub")
    case .home:
      return AppLocalization.text("Home Hub")
    case .coalition:
      return AppLocalization.text("Coalition Hub")
    }
  }

  private func unavailableSaleResult(
    scenario: PriceScenario,
    location: ProcurementLocation?,
    outboundLogisticsCost: Double? = nil
  ) -> SaleScenarioResult {
    SaleScenarioResult(
      scenario: scenario,
      marketLocation: location,
      outboundLogisticsCost: outboundLogisticsCost,
      grossOrNetRevenue: nil,
      profit: nil,
      margin: nil,
      roi: nil,
      quotes: []
    )
  }

  private func netRevenueEquation(_ result: SaleScenarioResult) -> String {
    guard let gross = result.grossRevenue,
      let salesTax = result.salesTax,
      let brokerFee = result.brokerFee,
      let net = result.grossOrNetRevenue
    else {
      return AppLocalization.text(
        "Unavailable because at least one market or fee input is missing."
      )
    }
    if result.hasPendingPublicContractFee {
      return AppLocalization.format(
        "%@ gross − public-contract fee still to be added = %@ revenue before that fee.",
        formatISK(gross),
        formatISK(net)
      )
    }
    let effectiveContractFee = result.contractFee ?? 0
    let salesTaxRate = rate(amount: salesTax, base: gross)
    let brokerFeeRate = rate(amount: brokerFee, base: gross)
    return AppLocalization.format(
      "%@ gross − %@ sales tax (%@) − %@ broker fee (%@) − %@ contract fee = %@ net revenue.",
      formatISK(gross),
      formatISK(salesTax),
      formatPercent(salesTaxRate),
      formatISK(brokerFee),
      formatPercent(brokerFeeRate),
      formatISK(effectiveContractFee),
      formatISK(net)
    )
  }

  private func profitEquation(
    _ result: SaleScenarioResult,
    totalCost: Double?
  ) -> String {
    guard let net = result.grossOrNetRevenue,
      let totalCost,
      let profit = result.profit
    else {
      return AppLocalization.text(
        "Unavailable because net revenue or total production cost is missing."
      )
    }
    if result.hasPendingScenarioCost {
      return AppLocalization.format(
        "%@ currently known revenue − %@ currently known scenario cost = %@ provisional profit before pending costs.",
        formatISK(net),
        formatISK(totalCost),
        formatISK(profit)
      )
    }
    return AppLocalization.format(
      "%@ net revenue − %@ total production cost = %@ profit.",
      formatISK(net),
      formatISK(totalCost),
      formatISK(profit)
    )
  }

  private func percentageEquation(
    numerator: Double?,
    denominator: Double?,
    result: Double?
  ) -> String {
    guard let numerator, let denominator, let result else {
      return AppLocalization.text(
        "Unavailable because one of the required values is missing or zero."
      )
    }
    return AppLocalization.format(
      "%@ ÷ %@ × 100 = %@.",
      formatISK(numerator),
      formatISK(denominator),
      formatPercent(result)
    )
  }

  private func quoteDetail(
    _ quote: PriceQuote,
    scenario: PriceScenario,
    result: SaleScenarioResult
  ) -> String {
    let capturedAt = quote.capturedAt.formatted(
      date: .abbreviated,
      time: .shortened
    )
    guard quote.isComplete else {
      return AppLocalization.format(
        "%@ of %@ units covered · quote incomplete · price snapshot %@.",
        quote.filledQuantity.formatted(),
        quote.quantity.formatted(),
        capturedAt
      )
    }
    switch scenario {
    case .immediateSale, .materialBuy:
      return AppLocalization.format(
        "%@ units × %@ weighted market price = %@ · snapshot %@.",
        quote.quantity.formatted(),
        formatISK(quote.weightedUnitPrice),
        formatISK(quote.total),
        capturedAt
      )
    case .listedSale:
      let grossUnitPrice = listedGrossUnitPrice(
        quote: quote,
        result: result
      )
      return AppLocalization.format(
        "%@ units × %@ lowest sell-order price = %@ gross · snapshot %@.",
        quote.quantity.formatted(),
        formatISK(grossUnitPrice),
        formatISK(grossUnitPrice.map { $0 * Double(quote.quantity) }),
        capturedAt
      )
    case .contractSale:
      if quote.warnings.contains(where: {
        $0.code == "contracts.reference-provisional"
      }) {
        return AppLocalization.format(
          "%@ units × %@ lowest public contract unit price observed so far = %@ provisional gross contract-sale value · contract snapshot %@.",
          quote.quantity.formatted(),
          formatISK(quote.weightedUnitPrice),
          formatISK(quote.total),
          capturedAt
        )
      }
      return AppLocalization.format(
        "%@ units × %@ lowest universe-wide public contract unit price = %@ gross contract-sale value · contract snapshot %@.",
        quote.quantity.formatted(),
        formatISK(quote.weightedUnitPrice),
        formatISK(quote.total),
        capturedAt
      )
    }
  }

  private func listedGrossUnitPrice(
    quote: PriceQuote,
    result: SaleScenarioResult
  ) -> Double? {
    guard let weightedNetPrice = quote.weightedUnitPrice,
      let gross = result.grossRevenue,
      gross > 0,
      let salesTax = result.salesTax,
      let brokerFee = result.brokerFee
    else { return nil }
    let retainedShare = 1 - (salesTax + brokerFee) / gross
    guard retainedShare > 0 else { return nil }
    return weightedNetPrice / retainedShare
  }

  private func productName(
    for typeID: Int64,
    in plan: IndustryPlanSnapshot
  ) -> String {
    plan.nodes.first {
      $0.typeID == typeID && $0.action == .produce
        && $0.topLevelRequestID != nil
    }?.name ?? "Unknown item".localizedUI
  }

  private func rate(amount: Double, base: Double) -> Double? {
    guard base != 0 else { return nil }
    let value = amount / base
    return value.isFinite ? value : nil
  }

  private func safeAdd(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    let (sum, overflow) = lhs.addingReportingOverflow(rhs)
    return overflow ? Int64.max : sum
  }

  private func formatPercent(_ value: Double?) -> String {
    value.map {
      $0.formatted(.percent.precision(.fractionLength(2)))
    } ?? AppLocalization.text("Unavailable")
  }

  @ViewBuilder
  private func logisticsRouteSection(
    title: String,
    assessment: LogisticsRouteAssessment,
    accessibilityPrefix: String
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text(LocalizedStringKey(title))
        .appFont(.caption.bold())
        .foregroundStyle(DesignTokens.textSecondary)
      HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingSM) {
        EVEEntityText(
          value: assessment.origin,
          font: .caption,
          lineLimit: 2,
          accessibilityIdentifier: "\(accessibilityPrefix).origin.copy"
        )
        Image(systemName: "arrow.right")
          .foregroundStyle(DesignTokens.textSecondary)
          .accessibilityHidden(true)
        EVEEntityText(
          value: assessment.destination,
          font: .caption,
          lineLimit: 2,
          accessibilityIdentifier: "\(accessibilityPrefix).destination.copy"
        )
        Spacer(minLength: DesignTokens.spacingSM)
        Text(logisticsRouteValue(assessment))
          .appFont(.caption.monospacedDigit().bold())
          .foregroundStyle(logisticsRouteColor(assessment.status))
      }
      if let reason = assessment.reason, !reason.isEmpty {
        Text(reason)
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      if let jump = assessment.jumpFreighter {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          HStack(alignment: .firstTextBaseline) {
            Text("Jump Freighter fuel calculation")
              .appFont(.caption.bold())
            Spacer(minLength: DesignTokens.spacingSM)
            HStack(spacing: 4) {
              Text(jump.flights.count.formatted())
              Text(jump.flights.count == 1 ? "flight" : "flights")
            }
            .appFont(.caption.monospacedDigit())
          }
          LabeledContent("Hull") {
            EVEItemText(
              value: jump.hull.name,
              typeID: jump.hull.typeID,
              font: .caption,
              iconSize: 16,
              accessibilityIdentifier: "\(accessibilityPrefix).hull.copy"
            )
          }
          LabeledContent("Pilot") {
            EVEEntityText(
              value: jump.pilot.characterName,
              font: .caption,
              accessibilityIdentifier: "\(accessibilityPrefix).pilot.copy"
            )
          }
          jumpSkillRow(
            name: "Jump Drive Calibration",
            level: jump.pilot.jumpDriveCalibrationLevel,
            accessibilityIdentifier:
              "\(accessibilityPrefix).skill.jump-drive-calibration.copy"
          )
          jumpSkillRow(
            name: "Jump Fuel Conservation",
            level: jump.pilot.jumpFuelConservationLevel,
            accessibilityIdentifier:
              "\(accessibilityPrefix).skill.jump-fuel-conservation.copy"
          )
          jumpSkillRow(
            name: "Jump Freighters",
            level: jump.pilot.jumpFreightersLevel,
            accessibilityIdentifier:
              "\(accessibilityPrefix).skill.jump-freighters.copy"
          )
          Text(
            jump.route.routeProfile == nil
              ? "Automatic DOTLAN route" : "Fixed jump route"
          )
          .appFont(.caption.bold())
          if let profile = jump.route.routeProfile {
            LabeledContent("Route profile") {
              Text(profile.name)
                .appFont(.caption)
            }
            routeProfileWaypointEvidence(
              profile,
              accessibilityPrefix: "\(accessibilityPrefix).route-profile"
            )
          }
          ForEach(jump.route.legs) { leg in
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingSM) {
              EVEEntityText(
                value: leg.originSystemName,
                font: .caption,
                accessibilityIdentifier:
                  "\(accessibilityPrefix).route.\(leg.id).origin.copy"
              )
              Image(systemName: "arrow.right")
                .foregroundStyle(DesignTokens.textSecondary)
                .accessibilityHidden(true)
              EVEEntityText(
                value: leg.destinationSystemName,
                font: .caption,
                accessibilityIdentifier:
                  "\(accessibilityPrefix).route.\(leg.id).destination.copy"
              )
              Spacer(minLength: DesignTokens.spacingSM)
              Text(
                "\(leg.distanceLightYears.formatted(.number.precision(.fractionLength(3)))) ly · \(leg.isotopeQuantity.formatted())"
              )
              .appFont(.caption.monospacedDigit())
            }
          }
          HStack(alignment: .firstTextBaseline) {
            EVEItemText(
              value: jump.route.isotope.name,
              typeID: jump.route.isotope.typeID,
              font: .caption,
              iconSize: 16,
              accessibilityIdentifier:
                "\(accessibilityPrefix).route-isotope.copy"
            )
            Spacer(minLength: DesignTokens.spacingSM)
            jumpFuelQuantityText(jump)
              .appFont(.caption.monospacedDigit())
          }
          Text("Four-isotope Main Hub price basis")
            .appFont(.caption.bold())
          ForEach(jump.isotopePrices) { entry in
            HStack(alignment: .firstTextBaseline) {
              EVEItemText(
                value: entry.isotope.name,
                typeID: entry.isotope.typeID,
                font: .caption,
                iconSize: 16,
                accessibilityIdentifier:
                  "\(accessibilityPrefix).price.\(entry.id).copy"
              )
              Spacer(minLength: DesignTokens.spacingSM)
              (Text(formatISK(entry.unitPrice)) + Text(" / unit"))
                .appFont(.caption.monospacedDigit())
            }
          }
          LabeledContent("Arithmetic average") {
            (Text(formatISK(jump.averageIsotopeUnitPrice)) + Text(" / unit"))
              .appFont(.caption.monospacedDigit().bold())
              .foregroundStyle(DesignTokens.highlight)
          }
          Text("Flight and cargo breakdown")
            .appFont(.caption.bold())
          ForEach(jump.flights) { flight in
            FullWidthDisclosure(
              isExpanded: disclosureBinding(
                id: "\(accessibilityPrefix)|jump-flight|\(flight.number)",
                encodedIDs: $expandedLogisticsDisclosureIDs
              )
            ) {
              HStack {
                Text("Flight \(flight.number) of \(flight.count)")
                  .appFont(.caption.bold())
                Spacer(minLength: DesignTokens.spacingSM)
                Text(
                  flight.cargoVolumeM3.formatted(
                    .number.precision(.fractionLength(0...2))
                  ) + " m³"
                )
                .appFont(.caption.monospacedDigit())
              }
            } content: {
              VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
                ForEach(flight.cargo) { item in
                  HStack(alignment: .firstTextBaseline) {
                    if let name = item.name {
                      EVEItemText(
                        value: name,
                        typeID: item.typeID,
                        font: .caption,
                        iconSize: 16,
                        accessibilityIdentifier:
                          "\(accessibilityPrefix).flight.\(flight.number).cargo.\(item.typeID).copy"
                      )
                    } else {
                      Text("Unresolved item")
                        .appFont(.caption)
                        .foregroundStyle(DesignTokens.textSecondary)
                    }
                    Spacer(minLength: DesignTokens.spacingSM)
                    Text(
                      "× \(item.quantity.formatted()) · \(item.volumeM3.formatted(.number.precision(.fractionLength(0...2)))) m³"
                    )
                    .appFont(.caption.monospacedDigit())
                  }
                }
              }
              .padding(.top, DesignTokens.spacingSM)
            }
          }
          jumpRouteSourceLinks(
            urls: jump.route.segmentSourceURLs,
            fallback: jump.route.sourceURL,
            selfJump: false
          )
          jumpSourceEvidenceText(jump)
            .appFont(.caption2.monospaced())
            .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      if let capitals = assessment.selfJumpingCapitals {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          HStack(alignment: .firstTextBaseline) {
            Text("Capital self-jumps")
              .appFont(.caption.bold())
            Spacer(minLength: DesignTokens.spacingSM)
            Text(
              AppLocalization.format(
                capitals.jumps.reduce(Int64(0)) { $0 + $1.quantity } == 1
                  ? "%lld hull"
                  : "%lld hulls",
                capitals.jumps.reduce(Int64(0)) { $0 + $1.quantity }
              )
            )
            .appFont(.caption.monospacedDigit())
          }
          Text(
            "Each produced hull travels under its own jump drive and is excluded from Jump Freighter cargo. Fuel is charged once per hull."
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
          LabeledContent("Four-isotope arithmetic average") {
            (Text(formatISK(capitals.averageIsotopeUnitPrice)) + Text(" / unit"))
              .appFont(.caption.monospacedDigit().bold())
              .foregroundStyle(DesignTokens.highlight)
          }
          ForEach(capitals.jumps) { jump in
            FullWidthDisclosure(
              isExpanded: disclosureBinding(
                id: "\(accessibilityPrefix)|capital-self-jump|\(jump.id)",
                encodedIDs: $expandedLogisticsDisclosureIDs
              )
            ) {
              HStack(alignment: .firstTextBaseline) {
                EVEItemText(
                  value: jump.product.name,
                  typeID: jump.product.typeID,
                  font: .caption.bold(),
                  iconSize: 16,
                  accessibilityIdentifier:
                    "\(accessibilityPrefix).capital.\(jump.id).name.copy"
                )
                Spacer(minLength: DesignTokens.spacingSM)
                Text("× \(jump.quantity.formatted()) · \(formatISK(jump.totalCost))")
                  .appFont(.caption.monospacedDigit().bold())
                  .foregroundStyle(DesignTokens.highlight)
              }
            } content: {
              VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
                if let profile = jump.route.routeProfile {
                  LabeledContent("Route profile") {
                    Text(profile.name)
                      .appFont(.caption)
                  }
                  routeProfileWaypointEvidence(
                    profile,
                    accessibilityPrefix:
                      "\(accessibilityPrefix).capital.\(jump.id).route-profile"
                  )
                } else {
                  Text("Automatic DOTLAN route")
                    .appFont(.caption.bold())
                }
                LabeledContent("Jump pilot") {
                  EVEEntityText(
                    value: jump.route.request.pilot.characterName,
                    font: .caption,
                    accessibilityIdentifier:
                      "\(accessibilityPrefix).capital.\(jump.id).pilot.copy"
                  )
                }
                jumpSkillRow(
                  name: "Jump Drive Calibration",
                  level: jump.route.request.pilot.jumpDriveCalibrationLevel,
                  accessibilityIdentifier:
                    "\(accessibilityPrefix).capital.\(jump.id).skill.jump-drive-calibration.copy"
                )
                jumpSkillRow(
                  name: "Jump Fuel Conservation",
                  level: jump.route.request.pilot.jumpFuelConservationLevel,
                  accessibilityIdentifier:
                    "\(accessibilityPrefix).capital.\(jump.id).skill.jump-fuel-conservation.copy"
                )
                ForEach(jump.route.legs) { leg in
                  HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingSM) {
                    EVEEntityText(
                      value: leg.originSystemName,
                      font: .caption,
                      accessibilityIdentifier:
                        "\(accessibilityPrefix).capital.\(jump.id).route.\(leg.id).origin.copy"
                    )
                    Image(systemName: "arrow.right")
                      .foregroundStyle(DesignTokens.textSecondary)
                      .accessibilityHidden(true)
                    EVEEntityText(
                      value: leg.destinationSystemName,
                      font: .caption,
                      accessibilityIdentifier:
                        "\(accessibilityPrefix).capital.\(jump.id).route.\(leg.id).destination.copy"
                    )
                    Spacer(minLength: DesignTokens.spacingSM)
                    Text(
                      "\(leg.distanceLightYears.formatted(.number.precision(.fractionLength(3)))) ly · \(leg.isotopeQuantity.formatted())"
                    )
                    .appFont(.caption.monospacedDigit())
                  }
                }
                HStack(alignment: .firstTextBaseline) {
                  EVEItemText(
                    value: jump.route.isotope.name,
                    typeID: jump.route.isotope.typeID,
                    font: .caption,
                    iconSize: 16,
                    accessibilityIdentifier:
                      "\(accessibilityPrefix).capital.\(jump.id).isotope.copy"
                  )
                  Spacer(minLength: DesignTokens.spacingSM)
                  Text(
                    "\(jump.isotopeQuantityPerHull.formatted()) per hull · \(jump.totalIsotopeQuantity.formatted()) total"
                  )
                  .appFont(.caption.monospacedDigit())
                }
                jumpRouteSourceLinks(
                  urls: jump.route.segmentSourceURLs,
                  fallback: jump.route.sourceURL,
                  selfJump: true
                )
              }
              .padding(.top, DesignTokens.spacingSM)
            }
          }
          Text("\(capitals.ruleVersion) · One-way fuel only")
            .appFont(.caption2.monospaced())
            .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      if let breakdown = assessment.breakdown,
        !breakdown.legs.isEmpty
      {
        Text(
          logisticsContractSummary(breakdown)
        )
        .appFont(.caption.monospacedDigit())
        .foregroundStyle(DesignTokens.textSecondary)
        Text("Contract breakdown")
          .appFont(.caption.bold())
          .foregroundStyle(DesignTokens.textSecondary)
        ForEach(breakdown.legs) { leg in
          FullWidthDisclosure(
            isExpanded: disclosureBinding(
              id: "\(accessibilityPrefix)|\(logisticsDisclosureID(leg))",
              encodedIDs: $expandedLogisticsDisclosureIDs
            )
          ) {
            HStack(alignment: .center, spacing: DesignTokens.spacingSM) {
              Text(
                AppLocalization.format(
                  "Contract %lld of %lld",
                  Int64(leg.contractNumber ?? 1),
                  Int64(leg.contractCount ?? 1)
                )
              )
              .appFont(.caption.bold())
              Spacer(minLength: DesignTokens.spacingSM)
              Text(formatISK(leg.roundedCharge))
                .appFont(.caption.monospacedDigit().bold())
                .foregroundStyle(DesignTokens.highlight)
            }
          } content: {
            VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
              HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingSM) {
                EVEEntityText(
                  value: leg.origin,
                  font: .caption,
                  lineLimit: 2,
                  accessibilityIdentifier:
                    "\(accessibilityPrefix).\(leg.id.uuidString).origin.copy"
                )
                Image(systemName: "arrow.right")
                  .foregroundStyle(DesignTokens.textSecondary)
                  .accessibilityHidden(true)
                EVEEntityText(
                  value: leg.destination,
                  font: .caption,
                  lineLimit: 2,
                  accessibilityIdentifier:
                    "\(accessibilityPrefix).\(leg.id.uuidString).destination.copy"
                )
              }
              if let cargo = leg.cargo {
                if !cargo.isEmpty {
                  Text("Cargo contents")
                    .appFont(.caption.bold())
                  ForEach(cargo) { item in
                    logisticsCargoRow(item, legID: leg.id)
                  }
                }
              } else {
                Text(
                  "Cargo contents are unavailable for this historical plan."
                )
                .appFont(.caption)
                .foregroundStyle(DesignTokens.textSecondary)
              }
              LabeledContent("Cargo volume") {
                Text(
                  leg.cargoVolumeM3.formatted(
                    .number.precision(.fractionLength(0...2))
                  ) + " m³"
                )
                .appFont(.caption.monospacedDigit())
              }
            }
            .padding(.top, DesignTokens.spacingSM)
          }
        }
      }
    }
    .padding(DesignTokens.spacingSM)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
    .accessibilityElement(children: .contain)
  }

  private func routeProfileWaypointEvidence(
    _ profile: JumpRouteProfileReference,
    accessibilityPrefix: String
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      ForEach(profile.waypoints) { waypoint in
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingSM) {
          EVEEntityText(
            value: waypoint.solarSystemName,
            font: .caption,
            accessibilityIdentifier:
              "\(accessibilityPrefix).\(waypoint.id).system.copy"
          )
          if !waypoint.structureName.isEmpty {
            Text("·")
              .foregroundStyle(DesignTokens.textSecondary)
            EVEEntityText(
              value: waypoint.structureName,
              font: .caption,
              accessibilityIdentifier:
                "\(accessibilityPrefix).\(waypoint.id).structure.copy"
            )
          }
        }
      }
    }
  }

  @ViewBuilder
  private func jumpRouteSourceLinks(
    urls: [URL]?,
    fallback: URL,
    selfJump: Bool
  ) -> some View {
    let retainedURLs = urls?.isEmpty == false ? urls ?? [] : [fallback]
    if retainedURLs.count == 1, let url = retainedURLs.first {
      Link(
        selfJump
          ? "Open retained DOTLAN self-jump route"
          : "Open retained DOTLAN route",
        destination: url
      )
      .appFont(.caption)
    } else {
      ForEach(Array(retainedURLs.enumerated()), id: \.offset) { index, url in
        Link("Open DOTLAN route leg \(index + 1)", destination: url)
          .appFont(.caption)
      }
    }
  }

  private func jumpSkillRow(
    name: String,
    level: Int,
    accessibilityIdentifier: String
  ) -> some View {
    HStack(alignment: .firstTextBaseline) {
      EVEEntityText(
        value: name,
        font: .caption,
        accessibilityIdentifier: accessibilityIdentifier
      )
      Spacer(minLength: DesignTokens.spacingSM)
      Text(AppLocalization.format("Level %lld", Int64(level)))
        .appFont(.caption.monospacedDigit())
        .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func jumpFuelQuantityText(
    _ jump: JumpFreighterCostBreakdown
  ) -> Text {
    Text(jump.isotopeQuantityPerFlight.formatted())
      + Text(" per flight · ")
      + Text(jump.totalIsotopeQuantity.formatted())
      + Text(" total")
  }

  private func jumpSourceEvidenceText(
    _ jump: JumpFreighterCostBreakdown
  ) -> Text {
    Text("One-way fuel only")
      + Text(
        " · \(jump.ruleVersion) · \(jump.route.source.capturedAt.formatted())"
      )
  }

  /// Own Jump Freighter flights of one origin (owner decision 29.11.2026).
  private func ownJumpFlightsCard(_ jump: JumpFreighterCostBreakdown) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingSM) {
        Text("Own Jump Freighter")
          .appFont(.headline)
        Spacer(minLength: DesignTokens.spacingMD)
        Text(formatISK(jump.totalCost))
          .appFont(.headline.monospacedDigit())
          .foregroundStyle(DesignTokens.highlight)
      }
      HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingSM) {
        EVEEntityText(value: jump.route.request.originSystemName, font: .caption, lineLimit: 1)
        Image(systemName: "arrow.right")
          .foregroundStyle(DesignTokens.textSecondary)
        EVEEntityText(value: jump.route.request.destinationSystemName, font: .caption, lineLimit: 1)
      }
      Text(
        AppLocalization.format(
          "%@ flights · %@ jumps · %@ isotopes per flight at %@",
          "\(jump.flights.count)",
          "\(jump.route.legs.count)",
          jump.isotopeQuantityPerFlight.formatted(),
          formatISK(jump.averageIsotopeUnitPrice)
        )
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
    .padding(DesignTokens.spacingSM)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
  }

  private func logisticsContractSummary(
    _ breakdown: LogisticsCostBreakdown
  ) -> String {
    let count = Int64(breakdown.legs.count)
    return AppLocalization.format(
      count == 1
        ? "%lld transport contract · %@ total"
        : "%lld transport contracts · %@ total",
      count,
      formatISK(breakdown.total)
    )
  }

  private func logisticsRouteValue(
    _ assessment: LogisticsRouteAssessment
  ) -> String {
    switch assessment.status {
    case .calculated:
      return formatISK(assessment.cost)
    case .notRequired:
      return AppLocalization.format(
        "%@ · Not required",
        formatISK(assessment.cost ?? 0)
      )
    case .manualTransferRequired:
      return AppLocalization.text("Manual transfer required")
    case .prohibited:
      return AppLocalization.text("Prohibited")
    case .unavailable:
      return AppLocalization.text("Unavailable")
    }
  }

  private func logisticsRouteColor(
    _ status: LogisticsRouteStatus
  ) -> Color {
    switch status {
    case .calculated, .notRequired:
      DesignTokens.highlight
    case .manualTransferRequired:
      DesignTokens.caution
    case .prohibited:
      DesignTokens.negative
    case .unavailable:
      DesignTokens.textSecondary
    }
  }

  private func inboundLogisticsAssessment(
    result: SaleScenarioResult,
    plan: IndustryPlanSnapshot
  ) -> LogisticsRouteAssessment {
    if let assessment = result.inboundLogisticsAssessment {
      return assessment
    }
    if let logistics = plan.costBreakdown?.logistics {
      return LogisticsRouteAssessment(
        status: logistics.total == 0 ? .notRequired : .calculated,
        origin: logistics.legs.first?.origin ?? "Main Hub".localizedUI,
        destination:
          logistics.legs.last?.destination ?? "Production".localizedUI,
        breakdown: logistics,
        cost: logistics.total,
        reason:
          "Recovered from a historical plan that predates explicit route assessments."
          .localizedUI
      )
    }
    return LogisticsRouteAssessment(
      status: .unavailable,
      origin: "Main Hub".localizedUI,
      destination: "Production".localizedUI,
      reason:
        "This historical plan does not contain an explicit inbound route assessment."
        .localizedUI
    )
  }

  private func outboundLogisticsAssessment(
    result: SaleScenarioResult,
    plan: IndustryPlanSnapshot,
    hub: PlannerSaleHub
  ) -> LogisticsRouteAssessment {
    if let assessment = result.outboundLogisticsAssessment {
      return assessment
    }
    if let logistics = result.outboundLogistics {
      return LogisticsRouteAssessment(
        status: logistics.total == 0 ? .notRequired : .calculated,
        origin: logistics.legs.first?.origin ?? "Production".localizedUI,
        destination:
          logistics.legs.last?.destination
          ?? result.marketLocation?.name
          ?? saleMarketName(result: result, hub: hub),
        breakdown: logistics,
        cost: result.outboundLogisticsCost ?? logistics.total,
        reason:
          "Recovered from a historical plan that predates explicit route assessments."
          .localizedUI
      )
    }
    _ = plan
    return LogisticsRouteAssessment(
      status: .unavailable,
      origin: "Production".localizedUI,
      destination:
        result.marketLocation?.name
        ?? saleMarketName(result: result, hub: hub),
      reason:
        "This historical plan predates explicit outbound route assessment. Recalculate the plan to obtain scenario total cost and profit; missing transport is not treated as free."
        .localizedUI
    )
  }

  private func logisticsPanel(
    _ logistics: LogisticsCostBreakdown,
    title: String
  ) -> some View {
    Panel(title: LocalizedStringKey(title)) {
      ForEach(logistics.legs) { leg in
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          FullWidthDisclosure(
            isExpanded: disclosureBinding(
              id: logisticsDisclosureID(leg),
              encodedIDs: $expandedLogisticsDisclosureIDs
            )
          ) {
            HStack(alignment: .center, spacing: DesignTokens.spacingMD) {
              Text(
                AppLocalization.format(
                  "%@ · Contract %lld of %lld",
                  AppLocalization.text(leg.kind.displayName),
                  Int64(leg.contractNumber ?? 1),
                  Int64(leg.contractCount ?? 1)
                )
              )
              .appFont(.headline)
              Spacer(minLength: DesignTokens.spacingMD)
              Text(formatISK(leg.roundedCharge))
                .appFont(.headline.monospacedDigit())
                .foregroundStyle(DesignTokens.highlight)
            }
          } content: {
            VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
              if !leg.cargoItems.isEmpty {
                Text("Cargo contents")
                  .appFont(.subheadline.weight(.semibold))
                ForEach(leg.cargoItems) { item in
                  logisticsCargoRow(item, legID: leg.id)
                }
                Divider()
              }
              LabeledContent {
                Text(
                  leg.cargoVolumeM3.formatted(
                    .number.precision(.fractionLength(0...2))
                  ) + " m³"
                )
                .appFont(.body.monospacedDigit())
              } label: {
                Text("Cargo volume")
              }
              if let route = leg.route {
                LabeledContent {
                  Text(
                    verbatim: route.provider.isEmpty
                      ? route.name : "\(route.provider) · \(route.name)"
                  )
                } label: {
                  Text("Jump Freighter service route")
                }
                LabeledContent {
                  Text(LocalizedStringKey(route.formula.displayName))
                } label: {
                  Text("Formula")
                }
              }
              metric("Accurate collateral", leg.collateral)
              metric("Volume charge", leg.volumeCharge)
              metric(
                AppLocalization.format(
                  "%@ collateral charge",
                  (leg.route?.collateralRate ?? logistics.collateralRate).formatted(
                    .percent.precision(.fractionLength(0...2))
                  )
                ),
                leg.collateralCharge
              )
              LabeledContent {
                Text(Self.chargeBasisText(leg.chargedBy))
              } label: {
                Text("Charged by")
              }
              if let minimumPrice = leg.minimumPrice {
                metric("Minimum price per contract", minimumPrice)
              }
              metric("Before rounding", leg.unroundedCharge)
              if let rushCharge = leg.rushCharge {
                metric("Rush", rushCharge)
              }
              metric("Rounded contract", leg.roundedCharge)
            }
            .padding(.top, DesignTokens.spacingMD)
          }
          HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingSM) {
            EVEEntityText(
              value: leg.origin,
              font: .caption,
              lineLimit: 2,
              accessibilityIdentifier:
                "planner.logistics.\(leg.id.uuidString).origin.copy"
            )
            Image(systemName: "arrow.right")
              .foregroundStyle(DesignTokens.textSecondary)
              .accessibilityHidden(true)
            EVEEntityText(
              value: leg.destination,
              font: .caption,
              lineLimit: 2,
              accessibilityIdentifier:
                "planner.logistics.\(leg.id.uuidString).destination.copy"
            )
          }
          .accessibilityElement(children: .contain)
        }
        .padding(DesignTokens.spacingSM)
        .background(DesignTokens.elevated)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
      }
      ForEach(Array((logistics.jumpFlights ?? []).enumerated()), id: \.offset) { _, jump in
        ownJumpFlightsCard(jump)
      }
      metric("Total logistics", logistics.total)
      Text(
        logistics.chargeMode == .bundledShare
          ? AppLocalization.format(
            "Maximum %@ m³ per contract · oversized routes are split automatically · bundled freight: proportional share without minimum price or rounding",
            logistics.maximumContractVolumeM3.formatted()
          )
          : logistics.roundingIncrement > 0
            ? AppLocalization.format(
              "Maximum %@ m³ per contract · oversized routes are split automatically · each contract is rounded up in %@ steps",
              logistics.maximumContractVolumeM3.formatted(),
              formatISK(logistics.roundingIncrement)
            )
            : AppLocalization.format(
              "Maximum %@ m³ per contract · oversized routes are split automatically · Jump Freighter service without rounding",
              logistics.maximumContractVolumeM3.formatted()
            )
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  static func chargeBasisText(_ basis: LogisticsChargeBasis) -> LocalizedStringKey {
    switch basis {
    case .volume: "Cargo volume"
    case .collateral: "Collateral"
    case .minimumPrice: "Minimum price"
    }
  }

  private func logisticsCargoRow(
    _ item: LogisticsCargoLine,
    legID: UUID
  ) -> some View {
    let volumeText = item.volumeM3.formatted(
      .number.precision(.fractionLength(0...2))
    )
    return VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      HStack(alignment: .firstTextBaseline) {
        if let name = item.name {
          EVEItemText(
            value: name,
            typeID: item.typeID,
            font: .body,
            lineLimit: 2,
            iconSize: 18,
            accessibilityIdentifier:
              "planner.logistics.\(legID.uuidString).cargo.\(item.typeID).copy"
          )
        } else {
          Text("Item name unavailable")
            .foregroundStyle(DesignTokens.textSecondary)
        }
        Spacer(minLength: DesignTokens.spacingSM)
        Text(verbatim: "× \(item.quantity.formatted())")
          .appFont(.body.monospacedDigit())
      }
      HStack(spacing: DesignTokens.spacingMD) {
        Text(verbatim: "\(volumeText) m³")
        Text(formatISK(item.collateral))
      }
      .appFont(.caption.monospacedDigit())
      .foregroundStyle(DesignTokens.textSecondary)
    }
    .padding(DesignTokens.spacingSM)
    .background(DesignTokens.panel)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
  }

  private func blueprintCostDetails(
    _ blueprintCosts: BlueprintCostBreakdown,
    requests: [ProductionRequestLine],
    plan: IndustryPlanSnapshot
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      ForEach(blueprintCosts.entries) { entry in
        let productTypeID = plan.topLevelProductNode(
          for: entry.requestID
        )?.typeID
        let expansion = disclosureBinding(
          id: blueprintDisclosureID(entry),
          encodedIDs: $expandedBlueprintDisclosureIDs
        )
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: DesignTokens.spacingMD) {
            if let productTypeID {
              EVEItemText(
                value: entry.productName,
                typeID: productTypeID,
                imageKind: .render,
                accessibilityIdentifier:
                  "planner.blueprint-cost.\(entry.requestID.uuidString).copy"
              )
            } else {
              EVEEntityText(
                value: entry.productName,
                accessibilityIdentifier:
                  "planner.blueprint-cost.\(entry.requestID.uuidString).copy"
              )
            }
            Spacer(minLength: DesignTokens.spacingMD)
            VStack(alignment: .trailing, spacing: DesignTokens.spacingXS) {
              Text(formatISK(entry.amount))
                .appFont(.headline.monospacedDigit())
                .foregroundStyle(DesignTokens.highlight)
              Text(LocalizedStringKey(entry.kind.rawValue))
                .appFont(.caption.bold())
                .foregroundStyle(DesignTokens.highlight)
            }
            Button {
              withAnimation(.easeInOut(duration: 0.18)) {
                expansion.wrappedValue.toggle()
              }
            } label: {
              Image(systemName: "chevron.right")
                .appFont(.caption.bold())
                .foregroundStyle(DesignTokens.textSecondary)
                .rotationEffect(.degrees(expansion.wrappedValue ? 90 : 0))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
              expansion.wrappedValue ? "Hide details" : "Show details"
            )
            .accessibilityValue(
              expansion.wrappedValue ? "Expanded" : "Collapsed"
            )
          }
          if expansion.wrappedValue {
            Text(LocalizedStringKey(entry.treatment))
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
              .padding(.top, DesignTokens.spacingSM)
          }
        }
        .padding(DesignTokens.spacingSM)
        .background(DesignTokens.elevated)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
      }
      if !blueprintCosts.requestsWithoutEnteredCost.isEmpty {
        let names =
          requests
          .filter {
            blueprintCosts.requestsWithoutEnteredCost.contains($0.id)
          }
          .map(\.productName)
          .joined(separator: ", ")
        Label(
          AppLocalization.format(
            "No blueprint cost entered for: %@. These costs are not included.",
            names
          ),
          systemImage: "info.circle"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }
      if let unresolved = blueprintCosts.unresolvedBlueprintCount,
        unresolved > 0
      {
        Label(
          AppLocalization.format(
            "%lld produced Blueprint sources have no attributable cost. Select an owned Blueprint, Contract BPCs or enter a cost; until then the BPC/BPO total, production cost and profit remain unavailable.",
            Int64(unresolved)
          ),
          systemImage: "exclamationmark.triangle"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }
      metric("Total BPC/BPO cost", blueprintCosts.acceptedTotal)
      Text(
        "BPC is treated as a consumed copy acquisition cost. For a reusable BPO, enter only the cost share you want to allocate to this production line."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func number(_ value: Int64) -> some View {
    Text(value.formatted())
      .appFont(.body.monospacedDigit())
  }

  @ViewBuilder
  private func materialPanel(
    title: String,
    description: String,
    sections: [PlannerMaterialSection],
    allowsProcurement: Bool = false
  ) -> some View {
    if !sections.isEmpty {
      Panel(title: LocalizedStringKey(title)) {
        Text(AppLocalization.text(description))
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        ForEach(sections) { section in
          FullWidthDisclosure(
            isExpanded: disclosureBinding(
              id: "\(title):\(section.id)",
              encodedIDs: $expandedMaterialDisclosureIDs
            )
          ) {
            HStack(spacing: DesignTokens.spacingSM) {
              EVEEntityLabel(value: section.name)
              Text(
                AppLocalization.format(
                  "%lld items",
                  Int64(section.materials.count)
                )
              )
              .appFont(.caption.monospacedDigit())
              .foregroundStyle(DesignTokens.textSecondary)
            }
          } content: {
            materialGrid(
              section.materials,
              allowsProcurement: allowsProcurement
            )
            .padding(.top, DesignTokens.spacingMD)
          }
          .padding(DesignTokens.spacingSM)
          .background(DesignTokens.elevated)
          .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
        }
      }
    }
  }

  @ViewBuilder
  private func materialGrid(
    _ materials: [MaterialRequirement],
    allowsProcurement: Bool
  ) -> some View {
    if allowsProcurement {
      VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
        ForEach(materials) { material in
          VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
            HStack {
              EVEItemText(value: material.name, typeID: material.typeID)
              Spacer()
              Text("Required \(material.required.formatted())")
                .appFont(.body.monospacedDigit())
            }
            HStack(spacing: DesignTokens.spacingMD) {
              if historicalPlan == nil {
                procurementQuantity(
                  "Warehouse",
                  warehouseFactualQuantities[material.typeID, default: 0]
                )
                procurementQuantity(
                  "Protected",
                  targetQuantities[material.typeID, default: 0]
                )
              }
              procurementQuantity("Used", material.fromStock)
              procurementQuantity("To buy", material.toBuy)
              if material.canProduce {
                procurementQuantity("To produce", material.toProduce)
              }
              Spacer()
              VStack(alignment: .trailing, spacing: 1) {
                Text("Full replacement")
                Text(formatISK(material.replacementQuote?.total))
                  .appFont(.caption.monospacedDigit())
              }
              .foregroundStyle(DesignTokens.highlight)
            }
            HStack(spacing: DesignTokens.spacingSM) {
              if historicalPlan != nil {
                if let procurement = material.procurement {
                  Label(
                    LocalizedStringKey(procurement.supplyMode.displayName),
                    systemImage: "archivebox"
                  )
                  Spacer()
                  Label(
                    purchaseLocationText(
                      material,
                      fallback: procurement.purchaseLocation
                    ),
                    systemImage: "building.columns"
                  )
                  .appFont(.caption)
                  .foregroundStyle(DesignTokens.textSecondary)
                } else {
                  Label(
                    "Saved material source unavailable",
                    systemImage: "questionmark.diamond"
                  )
                  .foregroundStyle(DesignTokens.caution)
                }
              } else {
                Picker(
                  "Source",
                  selection: supplyModeBinding(for: material)
                ) {
                  ForEach(supplyModes(for: material), id: \.self) { mode in
                    Text(LocalizedStringKey(mode.displayName)).tag(mode)
                  }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: material.canProduce ? 315 : 210)
                .disabled(runtime.isWorking && !isPlannerCalculationActive)
                if procurementPreferences[material.typeID] != nil {
                  Button {
                    procurementPreferences.removeValue(forKey: material.typeID)
                  } label: {
                    Label("Back to automatic", systemImage: "hand.point.up.left")
                  }
                  .buttonStyle(.borderless)
                  .appFont(.caption)
                  .help("Set by hand. Click to let the Planner choose again.")
                }
                Label(
                  purchaseLocationText(
                    material,
                    fallback: preference(for: material).purchaseLocation
                  ),
                  systemImage: "building.columns"
                )
                .appFont(.caption)
                .foregroundStyle(DesignTokens.textSecondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
              }
            }
            if let analysis = material.makeOrBuyAnalysis {
              makeOrBuyAnalysisView(analysis)
            }
          }
          Divider()
        }
        Label(
          AppLocalization.text(
            historicalPlan == nil
              ? "A changed source takes effect with the next calculation."
              : "The saved material sources are read-only in historical view."
          ),
          systemImage:
            historicalPlan == nil
            ? "arrow.triangle.2.circlepath" : "clock.arrow.circlepath"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }
    } else {
      Grid(
        alignment: .leading,
        horizontalSpacing: 24,
        verticalSpacing: 8
      ) {
        GridRow {
          plannerMaterialHeader("Item", column: .item)
          plannerMaterialHeader("Required", column: .required)
          plannerMaterialHeader("Produced", column: .produced)
          plannerMaterialHeader("Activity", column: .activity)
        }
        .appFont(.caption.bold())
        .foregroundStyle(DesignTokens.textSecondary)
        Divider()
        ForEach(sortedPlannerMaterials(materials)) { material in
          GridRow {
            EVEItemText(value: material.name, typeID: material.typeID)
            number(material.required)
            number(material.toProduce)
            Text(material.productionActivity?.rawValue ?? "—")
              .foregroundStyle(DesignTokens.textSecondary)
          }
        }
      }
    }
  }

  private func procurementQuantity(_ label: String, _ value: Int64)
    -> some View
  {
    VStack(alignment: .leading, spacing: 1) {
      Text(AppLocalization.text(label))
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      number(value)
    }
  }

  @ViewBuilder
  private func makeOrBuyAnalysisView(
    _ analysis: MaterialMakeOrBuyAnalysis
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      HStack(spacing: DesignTokens.spacingSM) {
        Label(
          makeOrBuyRecommendationText(analysis.recommendation),
          systemImage: makeOrBuyRecommendationIcon(analysis.recommendation)
        )
        .appFont(.headline)
        .foregroundStyle(makeOrBuyRecommendationColor(analysis.recommendation))
        Spacer()
        if let savings = analysis.savings {
          Text(
            AppLocalization.format(
              "Save %@ with the recommended option",
              formatISK(savings)
            )
          )
          .appFont(.headline.monospacedDigit())
          .foregroundStyle(DesignTokens.positive)
        }
      }

      Text(
        AppLocalization.format(
          "Main Hub: %@ · available %lld of %lld",
          analysis.mainHub.name,
          analysis.purchaseQuote.filledQuantity,
          analysis.requiredQuantity
        )
      )
      .appFont(.caption)
      .foregroundStyle(
        analysis.purchaseQuote.isComplete
          ? DesignTokens.textSecondary : DesignTokens.caution
      )

      Grid(
        alignment: .leading,
        horizontalSpacing: DesignTokens.spacingLG,
        verticalSpacing: DesignTokens.spacingXS
      ) {
        GridRow {
          Text("")
          Text("Buy at Main Hub")
          Text("Build")
        }
        .appFont(.caption.bold())
        .foregroundStyle(DesignTokens.textSecondary)
        GridRow {
          Text("Market / inputs")
          Text(formatISK(analysis.purchaseQuote.total))
          Text(formatISK(analysis.buildMaterialCost))
        }
        GridRow {
          Text("Installation")
          Text(formatISK(0))
          Text(formatISK(analysis.buildInstallationCost))
        }
        GridRow {
          Text("Logistics")
          Text(formatISK(analysis.purchaseLogisticsCost))
          Text(formatISK(analysis.buildLogisticsCost))
        }
        GridRow {
          Text("Total")
            .appFont(.body.bold())
          Text(formatISK(analysis.purchaseTotalCost))
          Text(formatISK(analysis.buildTotalCost))
        }
        .appFont(.body.monospacedDigit())
      }

      Text(
        AppLocalization.format(
          "Build quantity: %lld from %lld runs for %lld required units.",
          analysis.producedQuantity,
          Int64(analysis.productionRuns),
          analysis.requiredQuantity
        )
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)

      ForEach(analysis.warnings.filter { $0.severity != .information }) {
        warning in
        Label(warning.localizedUI, systemImage: "exclamationmark.triangle.fill")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
      }
    }
    .padding(DesignTokens.spacingSM)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
  }

  private func makeOrBuyRecommendationText(
    _ recommendation: MakeOrBuyRecommendation
  ) -> String {
    switch recommendation {
    case .produce: AppLocalization.text("Recommendation: Build")
    case .buy: AppLocalization.text("Recommendation: Buy")
    case .unavailable: AppLocalization.text("Recommendation unavailable")
    }
  }

  private func makeOrBuyRecommendationIcon(
    _ recommendation: MakeOrBuyRecommendation
  ) -> String {
    switch recommendation {
    case .produce: "hammer.fill"
    case .buy: "cart.fill"
    case .unavailable: "questionmark.diamond.fill"
    }
  }

  private func makeOrBuyRecommendationColor(
    _ recommendation: MakeOrBuyRecommendation
  ) -> Color {
    switch recommendation {
    case .produce: DesignTokens.positive
    case .buy: DesignTokens.highlight
    case .unavailable: DesignTokens.caution
    }
  }

  private func materialSections(
    for materials: [MaterialRequirement],
    fallback: String
  ) -> [PlannerMaterialSection] {
    Dictionary(grouping: materials) { material in
      material.sourceGroup?.trimmingCharacters(in: .whitespacesAndNewlines)
        .nonEmpty
        ?? material.sourceCategory?.trimmingCharacters(
          in: .whitespacesAndNewlines
        ).nonEmpty
        ?? fallback
    }
    .map { name, materials in
      PlannerMaterialSection(
        name: name,
        materials: materials.sorted {
          $0.name.localizedCaseInsensitiveCompare($1.name)
            == .orderedAscending
        }
      )
    }
    .sorted {
      $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
  }

  private func shoppingListPanel(
    _ plan: IndustryPlanSnapshot
  ) -> some View {
    let mainHub =
      plan.materials.compactMap(\.procurement?.purchaseLocation).first
      ?? runtime.productionBasis.mainTradingLocation?.location
      ?? .jita
    let groups = EVEShoppingList.locationGroups(
      from: plan.materials,
      refiningPlan: plan.compressedOreRefining,
      refiningLocation: mainHub,
      fallback: .jita
    ).map {
      PlannerShoppingListGroup(
        location: $0.location,
        shoppingList: $0.shoppingList,
        export: $0.export
      )
    }
    let itemCount = groups.reduce(0) { $0 + $1.shoppingList.items.count }
    let totalQuantity = groups.reduce(Int64(0)) {
      safeAdd($0, $1.shoppingList.totalQuantity)
    }
    return Panel(title: "EVE shopping list") {
      FullWidthDisclosure(isExpanded: $isShoppingListExpanded) {
        Label {
          Text(
            AppLocalization.format(
              "%lld items · %lld units to buy",
              Int64(itemCount),
              totalQuantity
            )
          )
          .appFont(.headline.monospacedDigit())
        } icon: {
          Image(systemName: "cart")
        }
      } content: {
        VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
          if let shipments = plan.formulaShipments {
            PlannerFormulaShipmentList(shipments: shipments)
          }
          if groups.isEmpty {
            Label(
              "This plan has no materials to buy.",
              systemImage: "checkmark.circle"
            )
            .foregroundStyle(DesignTokens.textSecondary)
          } else {
            Text(
              "Each EVE Multibuy list contains the uncovered quantity to buy at that purchase location."
            )
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
            PlannerPurchaseLocationHintPanel(
              items: groups.flatMap(\.shoppingList.items),
              onCopy: copyShoppingList
            )
            ForEach(groups) { group in
              let shoppingList = group.shoppingList
              let export = group.export
              VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
                FullWidthDisclosure(
                  isExpanded: disclosureBinding(
                    id: group.location.id,
                    encodedIDs: $expandedShoppingListMarketDisclosureIDs
                  )
                ) {
                  HStack(alignment: .center, spacing: DesignTokens.spacingMD) {
                    Label("Market", systemImage: "cart")
                      .appFont(.headline)
                    VStack(alignment: .leading, spacing: 2) {
                      EVEEntityLabel(value: group.location.name)
                      Text(
                        AppLocalization.format(
                          "%lld items · %lld units to buy",
                          Int64(shoppingList.items.count),
                          shoppingList.totalQuantity
                        )
                      )
                      .appFont(.caption.monospacedDigit())
                      .foregroundStyle(DesignTokens.textSecondary)
                    }
                  }
                } content: {
                  shoppingListDetails(shoppingList)
                    .padding(.top, DesignTokens.spacingMD)
                }
                .accessibilityIdentifier(
                  "planner.shopping-list.market.\(group.location.id)"
                )
                HStack {
                  Text(
                    "Open Market to review every item before exporting it to EVE."
                  )
                  .appFont(.caption)
                  .foregroundStyle(DesignTokens.textSecondary)
                  Spacer()
                  Button {
                    copyShoppingList(export)
                  } label: {
                    Label("Copy Multibuy", systemImage: "doc.on.doc")
                  }
                  .buttonStyle(.borderedProminent)
                  .accessibilityIdentifier("planner.shopping-list.copy")
                }
              }
              .padding(DesignTokens.spacingMD)
              .background(DesignTokens.elevated)
              .clipShape(
                RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
              )
            }
          }
          if let shoppingListCopyStatus {
            Label(
              shoppingListCopyStatus.message,
              systemImage:
                shoppingListCopyStatus.isFailure
                ? "xmark.octagon.fill" : "checkmark.circle.fill"
            )
            .appFont(.callout)
            .foregroundStyle(
              shoppingListCopyStatus.isFailure
                ? DesignTokens.negative : DesignTokens.positive
            )
          }
        }
        .padding(.top, DesignTokens.spacingMD)
      }
      .accessibilityIdentifier("planner.shopping-list.disclosure")
    }
  }

  private func shoppingListDetails(
    _ shoppingList: EVEShoppingList
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Grid(
        alignment: .leading,
        horizontalSpacing: DesignTokens.spacingLG,
        verticalSpacing: DesignTokens.spacingSM
      ) {
        GridRow {
          shoppingListHeader("Item", column: .item)
          shoppingListHeader("Quantity", column: .quantity)
          shoppingListHeader("Unit price", column: .unitPrice)
          shoppingListHeader("Total", column: .total)
          shoppingListHeader("Market coverage", column: .coverage)
        }
        .appFont(.caption.bold())
        .foregroundStyle(DesignTokens.textSecondary)
        Divider()
        ForEach(sortedShoppingListItems(shoppingList.items)) { item in
          let quote = item.hasCompleteMarketCoverage ? item.marketQuote : nil
          GridRow {
            EVEItemText(value: item.name, typeID: item.typeID)
            Text(item.quantity.formatted())
              .monospacedDigit()
            Text(formatISK(quote?.weightedUnitPrice))
              .monospacedDigit()
            Text(formatISK(quote?.total))
              .monospacedDigit()
            Text(marketCoverageText(for: item))
              .foregroundStyle(
                item.hasCompleteMarketCoverage
                  ? DesignTokens.positive : DesignTokens.caution
              )
          }
        }
        Divider()
        GridRow {
          Text("Market purchase total")
            .fontWeight(.semibold)
          Text(shoppingList.totalQuantity.formatted())
            .fontWeight(.semibold)
            .monospacedDigit()
          Text("—")
            .foregroundStyle(DesignTokens.textSecondary)
          Text(formatISK(shoppingList.purchaseTotal))
            .fontWeight(.semibold)
            .monospacedDigit()
          Text(
            AppLocalization.text(
              shoppingList.purchaseTotal == nil
                ? "Incomplete market data" : "Complete"
            )
          )
          .foregroundStyle(
            shoppingList.purchaseTotal == nil
              ? DesignTokens.caution : DesignTokens.positive
          )
        }
      }
      Text(
        "Prices and totals are shown only when sell orders cover the complete quantity at the Profile Main Hub. Logistics remains separate in the logistics breakdown."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func plannerMaterialHeader(
    _ title: LocalizedStringKey,
    column: PlannerMaterialSortColumn
  ) -> some View {
    SortableTableHeader(
      title: title,
      column: column,
      sort: $plannerMaterialSort
    )
  }

  private func sortedPlannerMaterials(
    _ materials: [MaterialRequirement]
  ) -> [MaterialRequirement] {
    materials.sorted { lhs, rhs in
      let ordered: Bool?
      switch plannerMaterialSort.column {
      case .item:
        ordered = comparePlannerMaterial(lhs.name, rhs.name)
      case .required:
        ordered = comparePlannerMaterial(lhs.required, rhs.required)
      case .produced:
        ordered = comparePlannerMaterial(lhs.toProduce, rhs.toProduce)
      case .activity:
        ordered = comparePlannerMaterial(
          lhs.productionActivity?.rawValue ?? "",
          rhs.productionActivity?.rawValue ?? ""
        )
      }
      return ordered ?? (lhs.typeID < rhs.typeID)
    }
  }

  private func comparePlannerMaterial<Value: Comparable>(
    _ lhs: Value,
    _ rhs: Value
  ) -> Bool? {
    guard lhs != rhs else { return nil }
    return plannerMaterialSort.direction.orders(lhs, before: rhs)
  }

  private func shoppingListHeader(
    _ title: LocalizedStringKey,
    column: ShoppingListSortColumn
  ) -> some View {
    SortableTableHeader(
      title: title,
      column: column,
      sort: $shoppingListSort
    )
  }

  private func sortedShoppingListItems(
    _ items: [EVEShoppingListItem]
  ) -> [EVEShoppingListItem] {
    items.sorted { lhs, rhs in
      let ordered: Bool?
      switch shoppingListSort.column {
      case .item:
        ordered = compareShoppingList(lhs.name, rhs.name)
      case .quantity:
        ordered = compareShoppingList(lhs.quantity, rhs.quantity)
      case .unitPrice:
        ordered = compareOptionalShoppingList(
          lhs.hasCompleteMarketCoverage ? lhs.marketQuote?.weightedUnitPrice : nil,
          rhs.hasCompleteMarketCoverage ? rhs.marketQuote?.weightedUnitPrice : nil
        )
      case .total:
        ordered = compareOptionalShoppingList(
          lhs.hasCompleteMarketCoverage ? lhs.marketQuote?.total : nil,
          rhs.hasCompleteMarketCoverage ? rhs.marketQuote?.total : nil
        )
      case .coverage:
        ordered = compareShoppingList(
          lhs.hasCompleteMarketCoverage ? 0 : 1,
          rhs.hasCompleteMarketCoverage ? 0 : 1
        )
      }
      return ordered ?? (lhs.typeID < rhs.typeID)
    }
  }

  private func compareShoppingList<Value: Comparable>(
    _ lhs: Value,
    _ rhs: Value
  ) -> Bool? {
    guard lhs != rhs else { return nil }
    return shoppingListSort.direction.orders(lhs, before: rhs)
  }

  private func compareOptionalShoppingList<Value: Comparable>(
    _ lhs: Value?,
    _ rhs: Value?
  ) -> Bool? {
    switch (lhs, rhs) {
    case (let lhs?, let rhs?): return compareShoppingList(lhs, rhs)
    case (nil, nil): return nil
    case (nil, _): return shoppingListSort.direction == .descending
    case (_, nil): return shoppingListSort.direction == .ascending
    }
  }

  private func marketCoverageText(
    for item: EVEShoppingListItem
  ) -> String {
    guard let quote = item.marketQuote else {
      return AppLocalization.text("Unavailable")
    }
    guard item.hasCompleteMarketCoverage else {
      return AppLocalization.format(
        "%lld of %lld units",
        quote.filledQuantity,
        item.quantity
      )
    }
    return AppLocalization.text("Complete")
  }

  private func productionJobListPanel(
    _ plan: IndustryPlanSnapshot
  ) -> some View {
    let jobs = plan.jobs.sorted { lhs, rhs in
      if lhs.isTopLevel != rhs.isTopLevel {
        return lhs.isTopLevel == true
      }
      let order = (lhs.productName ?? "Unknown item".localizedUI)
        .localizedCaseInsensitiveCompare(
          rhs.productName ?? "Unknown item".localizedUI
        )
      if order != .orderedSame { return order == .orderedAscending }
      // Pieces of one split job stay in their piece order.
      if lhs.typeID != rhs.typeID { return lhs.typeID < rhs.typeID }
      return (lhs.piece ?? 1) < (rhs.piece ?? 1)
    }

    return Panel(title: "Production job list") {
      FullWidthDisclosure(isExpanded: $isProductionJobListExpanded) {
        Label {
          Text(
            AppLocalization.format(
              "%lld production jobs",
              Int64(jobs.count)
            )
          )
          .appFont(.headline.monospacedDigit())
        } icon: {
          Image(systemName: "hammer.fill")
        }
      } content: {
        VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
          jobSplittingControls(plan)
          if jobs.isEmpty {
            Label(
              "This plan has no production jobs.",
              systemImage: "checkmark.circle"
            )
            .foregroundStyle(DesignTokens.textSecondary)
          } else {
            Text(
              "These are the production jobs from the recalculated plan, already split by the job-splitting settings; materials are rounded per job. Purchased items are excluded and appear in the Main Hub shopping list instead."
            )
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)

            ForEach(jobs) { job in
              VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
                HStack(alignment: .firstTextBaseline) {
                  EVEItemText(
                    value: job.productName ?? "Unknown item".localizedUI,
                    typeID: job.typeID
                  )
                  Text(
                    LocalizedStringKey(
                      job.isTopLevel == true
                        ? "Final product" : "Intermediate"
                    )
                  )
                  .appFont(.caption.bold())
                  .foregroundStyle(
                    job.isTopLevel == true
                      ? DesignTokens.highlight : DesignTokens.textSecondary
                  )
                  Spacer()
                  VStack(alignment: .trailing, spacing: 1) {
                    Text("Installation")
                      .appFont(.caption)
                      .foregroundStyle(DesignTokens.textSecondary)
                    Text(formatISK(job.total))
                      .appFont(.body.monospacedDigit())
                      .foregroundStyle(DesignTokens.highlight)
                  }
                }

                HStack(spacing: DesignTokens.spacingLG) {
                  if let characterName = job.characterName {
                    EVEEntityText(value: characterName, font: .body)
                  }
                  Label {
                    Text(LocalizedStringKey(job.activity.rawValue.capitalized))
                  } icon: {
                    Image(
                      systemName:
                        job.activity == .reaction ? "atom" : "hammer.fill"
                    )
                  }
                  if let runs = job.runs,
                    let outputQuantity = job.outputQuantity
                  {
                    Text(
                      AppLocalization.format(
                        "%lld runs · %lld output units",
                        Int64(runs),
                        outputQuantity
                      )
                    )
                    .appFont(.body.monospacedDigit())
                  } else {
                    Text("Recalculate to resolve runs and output quantity.")
                      .foregroundStyle(DesignTokens.caution)
                  }
                  if let materialEfficiency = job.materialEfficiency,
                    let timeEfficiency = job.timeEfficiency
                  {
                    Text("ME \(materialEfficiency) · TE \(timeEfficiency)")
                      .appFont(.body.monospacedDigit())
                  }
                  if let piece = job.piece, let pieceCount = job.pieceCount,
                    pieceCount > 1
                  {
                    Text(
                      AppLocalization.format(
                        "Job %lld of %lld",
                        Int64(piece),
                        Int64(pieceCount)
                      )
                    )
                    .appFont(.body.monospacedDigit())
                  }
                  if let durationSeconds = job.durationSeconds {
                    Text(formatJobDuration(durationSeconds))
                      .appFont(.body.monospacedDigit())
                      .foregroundStyle(DesignTokens.textSecondary)
                  }
                  Spacer()
                }
                .appFont(.callout)

                if let facilityName = job.facilityName?.nonEmpty {
                  Label(facilityName, systemImage: "building.2")
                    .appFont(.caption)
                    .foregroundStyle(DesignTokens.textSecondary)
                }
              }
              .padding(.vertical, DesignTokens.spacingXS)
              Divider()
            }
          }
        }
        .padding(.top, DesignTokens.spacingMD)
      }
      .accessibilityIdentifier("planner.production-job-list.disclosure")
    }
  }

  /// Missing items plus used stock, one Multibuy per hub.
  private func restockListPanel(
    _ plan: IndustryPlanSnapshot
  ) -> some View {
    let mainHub =
      plan.materials.compactMap(\.procurement?.purchaseLocation).first
      ?? runtime.productionBasis.mainTradingLocation?.location
      ?? .jita
    let groups = EVEShoppingList.restockGroups(
      from: plan.materials,
      refiningPlan: plan.compressedOreRefining,
      refiningLocation: mainHub,
      fallback: .jita
    )
    return Panel(title: "Buy the complete list") {
      if groups.isEmpty {
        Label(
          "This plan has no materials to buy or replenish.",
          systemImage: "checkmark.circle"
        )
        .foregroundStyle(DesignTokens.textSecondary)
      } else {
        Text(
          "Missing items plus used warehouse stock, each at its cheapest selected hub. Together the lists are the full quantity."
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
        ForEach(groups) { group in
          HStack(spacing: DesignTokens.spacingMD) {
            VStack(alignment: .leading, spacing: 2) {
              EVEEntityLabel(value: group.location.name)
              Text(
                AppLocalization.format(
                  "%lld items · %lld units to buy",
                  Int64(group.shoppingList.items.count),
                  group.shoppingList.totalQuantity
                )
              )
              .appFont(.caption.monospacedDigit())
              .foregroundStyle(DesignTokens.textSecondary)
            }
            Spacer()
            Button {
              copyShoppingList(group.export)
            } label: {
              Label("Copy Multibuy", systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(
              Text(AppLocalization.format("Copy Multibuy · %@", group.location.name))
            )
            .accessibilityIdentifier("planner.restock-list.copy.\(group.location.id)")
          }
        }
        if let shoppingListCopyStatus {
          Label(
            shoppingListCopyStatus.message,
            systemImage:
              shoppingListCopyStatus.isFailure
              ? "xmark.octagon.fill" : "checkmark.circle.fill"
          )
          .appFont(.callout)
          .foregroundStyle(
            shoppingListCopyStatus.isFailure
              ? DesignTokens.negative : DesignTokens.positive
          )
        }
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("planner.restock-list")
  }

  private func warehouseReplenishmentPanel(
    _ plan: IndustryPlanSnapshot
  ) -> some View {
    let groups = warehouseReplenishmentGroups(plan.materials)
    let replenishmentMaterials = groups.flatMap(\.materials)
    let totalQuantity = replenishmentMaterials.reduce(Int64(0)) {
      safeAdd($0, $1.fromStock)
    }

    return Panel(title: "Warehouse replenishment list") {
      FullWidthDisclosure(isExpanded: $isWarehouseReplenishmentListExpanded) {
        Label {
          Text(
            AppLocalization.format(
              "%lld items · %lld units to replenish",
              Int64(replenishmentMaterials.count),
              totalQuantity
            )
          )
          .appFont(.headline.monospacedDigit())
        } icon: {
          Image(systemName: "shippingbox.and.arrow.backward")
        }
      } content: {
        VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
          if groups.isEmpty {
            Label(
              "This plan consumes no warehouse materials.",
              systemImage: "checkmark.circle"
            )
            .foregroundStyle(DesignTokens.textSecondary)
          } else {
            Text(
              "These quantities were consumed from warehouse stock and must be bought back to restore it. This is a separate future replenishment list; it is not added to the immediate shopping list or charged twice. Unit prices and values use the current Main Hub replacement quote."
            )
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)

            ForEach(groups, id: \.location.id) { group in
              let export = EVEMultibuyExport.makeWarehouseReplenishment(
                from: group.materials
              )
              HStack {
                VStack(alignment: .leading, spacing: 2) {
                  EVEEntityText(value: group.location.name)
                  Text("Planned replacement hub")
                    .appFont(.caption)
                    .foregroundStyle(DesignTokens.textSecondary)
                }
                Spacer()
                Button {
                  copyShoppingList(export)
                } label: {
                  Label(
                    "Copy replenishment Multibuy",
                    systemImage: "doc.on.doc"
                  )
                }
                .buttonStyle(.bordered)
              }

              Grid(
                alignment: .leading,
                horizontalSpacing: 20,
                verticalSpacing: 7
              ) {
                GridRow {
                  replenishmentHeader("Item", column: .item)
                  replenishmentHeader("Quantity", column: .quantity)
                  replenishmentHeader("Main Hub unit price", column: .unitPrice)
                  replenishmentHeader("Replacement value", column: .value)
                }
                .appFont(.caption.bold())
                .foregroundStyle(DesignTokens.textSecondary)
                Divider()
                ForEach(sortedReplenishmentMaterials(group.materials)) { material in
                  GridRow {
                    EVEItemText(
                      value: material.name,
                      typeID: material.typeID
                    )
                    Text(material.fromStock.formatted())
                      .appFont(.body.monospacedDigit())
                    Text(
                      formatISK(
                        material.replacementQuote?.weightedUnitPrice
                      )
                    )
                    .appFont(.body.monospacedDigit())
                    Text(formatISK(material.warehouseConsumptionValue))
                      .appFont(.body.monospacedDigit())
                      .foregroundStyle(DesignTokens.highlight)
                  }
                }
              }
            }
          }
        }
        .padding(.top, DesignTokens.spacingMD)
      }
      .accessibilityIdentifier(
        "planner.warehouse-replenishment-list.disclosure"
      )
    }
  }

  private func replenishmentHeader(
    _ title: LocalizedStringKey,
    column: ReplenishmentSortColumn
  ) -> some View {
    SortableTableHeader(
      title: title,
      column: column,
      sort: $replenishmentSort
    )
  }

  private func sortedReplenishmentMaterials(
    _ materials: [MaterialRequirement]
  ) -> [MaterialRequirement] {
    materials.sorted { lhs, rhs in
      let ordered: Bool?
      switch replenishmentSort.column {
      case .item:
        ordered = compareReplenishment(lhs.name, rhs.name)
      case .quantity:
        ordered = compareReplenishment(lhs.fromStock, rhs.fromStock)
      case .unitPrice:
        ordered = compareOptionalReplenishment(
          lhs.replacementQuote?.weightedUnitPrice,
          rhs.replacementQuote?.weightedUnitPrice
        )
      case .value:
        ordered = compareOptionalReplenishment(
          lhs.warehouseConsumptionValue,
          rhs.warehouseConsumptionValue
        )
      }
      return ordered ?? (lhs.typeID < rhs.typeID)
    }
  }

  private func compareReplenishment<Value: Comparable>(
    _ lhs: Value,
    _ rhs: Value
  ) -> Bool? {
    guard lhs != rhs else { return nil }
    return replenishmentSort.direction.orders(lhs, before: rhs)
  }

  private func compareOptionalReplenishment<Value: Comparable>(
    _ lhs: Value?,
    _ rhs: Value?
  ) -> Bool? {
    switch (lhs, rhs) {
    case (let lhs?, let rhs?): return compareReplenishment(lhs, rhs)
    case (nil, nil): return nil
    case (nil, _): return replenishmentSort.direction == .descending
    case (_, nil): return replenishmentSort.direction == .ascending
    }
  }

  private func warehouseReplenishmentGroups(
    _ materials: [MaterialRequirement]
  ) -> [PlannerWarehouseReplenishmentGroup] {
    let consumed = materials.filter { $0.fromStock > 0 }
    let grouped: [ProcurementLocation: [MaterialRequirement]] = Dictionary(
      grouping: consumed,
      by: { $0.procurement?.purchaseLocation ?? .jita }
    )
    return grouped.map { location, groupedMaterials in
      PlannerWarehouseReplenishmentGroup(
        location: location,
        materials: groupedMaterials.sorted {
          $0.name.localizedCaseInsensitiveCompare($1.name)
            == .orderedAscending
        }
      )
    }
    .sorted { $0.location.name < $1.location.name }
  }

  private func copyShoppingList(_ export: EVEMultibuyExport) {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    if pasteboard.setString(export.text, forType: .string) {
      shoppingListCopyStatus = .copied(itemCount: export.itemCount)
    } else {
      shoppingListCopyStatus = .failed
    }
  }

  private func formatISK(_ value: Double?) -> String {
    guard let value else { return AppLocalization.text("Unavailable") }
    return value.formatted(
      .currency(code: "ISK").precision(.fractionLength(0))
    )
  }

  static func slotScheduleDescription(
    _ summary: IndustrySlotScheduleSummary
  ) -> String {
    let base = slotSourceDescription(summary)
    guard let minimum = summary.doNotSplitShorterThanDays,
      let maximum = summary.maximumJobDays,
      let batch = summary.reactionRunsPerJob
    else { return base }
    let reactionRule =
      batch > 0
      ? AppLocalization.format("reactions in batches of %lld runs", Int64(batch))
      : AppLocalization.text("reactions by the day window")
    return base + " · "
      + AppLocalization.format(
        "Split: whole below %@ days, at most %@ days per job, %@",
        minimum.formatted(.number.precision(.fractionLength(0...2))),
        maximum.formatted(.number.precision(.fractionLength(0...2))),
        reactionRule
      )
  }

  static func slotSourceDescription(
    _ summary: IndustrySlotScheduleSummary
  ) -> String {
    let slots = AppLocalization.format(
      "Manufacturing %lld · Reactions %lld · Science %lld",
      Int64(summary.manufacturingSlots),
      Int64(summary.reactionSlots),
      Int64(summary.scienceSlots)
    )
    switch summary.source {
    case .characters:
      return AppLocalization.format(
        "Slots of %lld enabled characters: %@",
        Int64(summary.enabledCharacterCount),
        slots
      )
    case .manual:
      return AppLocalization.format(
        "No character enabled for industry; one slot per activity: %@",
        slots
      )
    }
  }

  private func formatJobDuration(_ seconds: Int64) -> String {
    Self.formatJobDuration(seconds)
  }

  static func formatJobDuration(_ seconds: Int64) -> String {
    guard seconds >= 0, seconds < Int64.max else {
      return AppLocalization.text("Unavailable")
    }
    let wholeMinutes = seconds / 60
    let roundedMinutes = wholeMinutes + (seconds % 60 == 0 ? 0 : 1)
    let days = roundedMinutes / (24 * 60)
    let hours = (roundedMinutes % (24 * 60)) / 60
    let minutes = roundedMinutes % 60
    if days > 0 {
      return AppLocalization.format(
        "%lld d %lld h %lld min",
        days,
        hours,
        minutes
      )
    }
    if hours > 0 {
      return AppLocalization.format("%lld h %lld min", hours, minutes)
    }
    return AppLocalization.format("%lld min", minutes)
  }

  private func disclosureBinding(
    id: String,
    encodedIDs: Binding<String>
  ) -> Binding<Bool> {
    Binding(
      get: { PlannerDisclosureStorage.contains(id, in: encodedIDs.wrappedValue) },
      set: { isExpanded in
        encodedIDs.wrappedValue = PlannerDisclosureStorage.updating(
          encodedIDs.wrappedValue,
          id: id,
          isExpanded: isExpanded
        )
      }
    )
  }

  private func logisticsDisclosureID(_ leg: LogisticsCostLeg) -> String {
    [
      leg.kind.rawValue,
      leg.origin,
      leg.destination,
      String(leg.contractNumber ?? 1),
    ].joined(separator: "|")
  }

  private func blueprintDisclosureID(_ entry: BlueprintCostEntry) -> String {
    "\(entry.productName)|\(entry.kind.rawValue)"
  }

  private func materialCost(
    for quantity: Int64,
    quote: PriceQuote?
  ) -> Double? {
    quantity == 0 ? 0 : quote?.total
  }

  private func historicalPlanPanel(
    _ presentation: HistoricalPlanPresentation
  ) -> some View {
    Panel(title: "Historical production") {
      HStack(alignment: .top, spacing: DesignTokens.spacingMD) {
        Label(
          "Saved historical snapshot",
          systemImage: "clock.arrow.circlepath"
        )
        .appFont(.headline)
        .foregroundStyle(DesignTokens.highlight)
        Spacer()
        Button("Back to current plan") {
          closeHistoricalPlan()
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier("planner.history.close")
      }

      if let productTypeID = presentation.productTypeID {
        EVEItemText(
          value: presentation.productName,
          typeID: productTypeID,
          font: .title3.bold(),
          iconSize: 28
        )
      } else {
        EVEEntityText(value: presentation.productName, font: .title3.bold())
      }

      Grid(alignment: .leading, horizontalSpacing: DesignTokens.spacingLG) {
        GridRow {
          LabeledContent(
            "Recorded",
            value: presentation.recordedAt.formatted(
              date: .abbreviated,
              time: .shortened
            )
          )
          LabeledContent(
            "Production number",
            value: presentation.sequenceNumber.formatted()
          )
        }
        GridRow {
          LabeledContent("Runs", value: presentation.runs.formatted())
          LabeledContent("Units", value: presentation.units.formatted())
        }
        GridRow {
          LabeledContent(
            "ME / TE",
            value:
              "\(presentation.materialEfficiency) / \(presentation.timeEfficiency)"
          )
          LabeledContent("System", value: presentation.systemName)
        }
      }

      Text("Saved production input")
        .appFont(.caption.bold())
        .foregroundStyle(DesignTokens.textSecondary)
      Text(ProductionInputFormatter.format(presentation.plan.requests))
        .appFont(.body.monospaced())
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DesignTokens.spacingSM)
        .background(DesignTokens.elevated)
        .clipShape(
          RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
        )

      if presentation.plan.requests.count > 1 {
        Label(
          AppLocalization.format(
            "This production was recorded as part of a plan with %lld products. The complete saved plan is shown below.",
            Int64(presentation.plan.requests.count)
          ),
          systemImage: "square.stack.3d.up"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }

      Text(
        "The values below come from the saved snapshot and are not recalculated with current SDE, ESI, market, warehouse or profile data. Your current draft and active plan remain unchanged."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func requestHistoricalPlan(_ row: StoredProductionOverviewRow) {
    historicalPlannerRequest = HistoricalPlannerRequest(
      productionOverviewRowID: row.id
    )
    openHistoricalPlan(row)
  }

  private func openRequestedHistoricalPlanIfNeeded() {
    guard let request = historicalPlannerRequest else { return }
    let row: StoredProductionOverviewRow?
    do {
      row = try PlannerPersistenceController.fetchProductionOverviewRow(
        id: request.productionOverviewRowID,
        in: modelContext
      )
    } catch {
      historicalPlan = nil
      historicalLoadError = AppLocalization.format(
        "The saved production entry could not be loaded: %@",
        error.localizedDescription
      )
      return
    }
    guard let row else {
      historicalPlan = nil
      historicalLoadError = AppLocalization.text(
        "The selected production entry no longer exists. It may have been deleted."
      )
      return
    }
    openHistoricalPlan(row)
  }

  private func openHistoricalPlan(_ row: StoredProductionOverviewRow) {
    guard let plan = PlannerPersistenceController.decodePlan(row) else {
      historicalPlan = nil
      historicalLoadError = AppLocalization.format(
        "The saved plan snapshot for %@ could not be read. No current values were substituted.",
        row.productName
      )
      return
    }
    historicalPlan = HistoricalPlanPresentation(
      sequenceNumber: row.sequenceNumber,
      recordedAt: row.recordedAt,
      productName: row.productName,
      productTypeID: plan.topLevelProductNode(for: row.requestID)?.typeID,
      runs: row.runs,
      materialEfficiency: row.materialEfficiency,
      timeEfficiency: row.timeEfficiency,
      systemName: row.systemName,
      units: row.units,
      plan: plan
    )
    historicalLoadError = nil
    persistenceMessage = nil
    shoppingListCopyStatus = nil
  }

  private func closeHistoricalPlan() {
    historicalPlan = nil
    historicalLoadError = nil
    historicalPlannerRequest = nil
  }

  private func restoreStateIfNeeded() {
    guard !hasRestoredState else { return }
    do { try consolidation.start(container: modelContext.container) } catch { persistenceError = error.localizedDescription; return }
    hasRestoredState = true
    let latestProductionRecord: StoredProductionRecord?
    do {
      latestProductionRecord =
        try PlannerPersistenceController
        .fetchLatestProductionRecord(in: modelContext)
    } catch {
      latestProductionRecord = nil
      persistenceError = error.localizedDescription
    }
    let restored = PlannerPersistenceController.restore(
      draft: plannerDrafts.first,
      activePlans: activePlans,
      latestProductionRecord: latestProductionRecord
    )
    input = restored.input
    manualStockInput = restored.manualStockInput
    if runtime.plan == nil {
      runtime.plan = restored.plan
    }
    storedPurchaseLocationIDs = PlannerPurchaseLocationSetting.decode(
      (try? modelContext.appSettingValue(
        for: AppSettingKey.plannerPurchaseLocationsDraft
      )).flatMap { $0 }
    )
    runtime.updatePlannerPurchaseLocationIDs(storedPurchaseLocationIDs)
    targetMarketSelection =
      (try? modelContext.appSettingValue(
        for: AppSettingKey.plannerTargetMarketDraft
      )).flatMap { $0 }.flatMap(PlannerTargetMarket.init(rawValue:))
      ?? runtime.plan?.targetMarket
    jobSplitting =
      (try? modelContext.appSettingValue(
        for: AppSettingKey.plannerJobSplittingDraft
      )).flatMap { $0 }.flatMap { stored in
        try? JSONDecoder().decode(
          IndustryJobSplitting.self,
          from: Data(stored.utf8)
        )
      }
      ?? runtime.plan?.jobSplitting
      ?? IndustryJobSplitting()
    logisticsChargeMode =
      (try? modelContext.appSettingValue(
        for: AppSettingKey.plannerLogisticsChargeModeDraft
      )).flatMap { $0 }.flatMap(LogisticsContractChargeMode.init(rawValue:))
      ?? runtime.plan?.logisticsChargeMode
    if let stored = try? modelContext.appSettingValue(
      for: AppSettingKey.plannerAllianceSaleDraft
    ), let data = stored.data(using: .utf8),
      let decoded = try? JSONDecoder().decode(
        PlannerAllianceSaleInput.self,
        from: data
      )
    {
      allianceInput = decoded
    } else if let fromPlan = runtime.plan?.allianceSale?.input {
      allianceInput = fromPlan
    }
    fillAllianceFields(from: allianceInput)
    if let stored = try? modelContext.appSettingValue(
      for: AppSettingKey.plannerManualDecisionsDraft
    ), let manual = try? JSONDecoder().decode(
      PlannerManualDecisions.self,
      from: Data(stored.utf8)
    ) {
      procurementPreferences = manual.procurement
      blueprintActions = manual.blueprintActions.compactMapValues(
        ProductionTreeBlueprintAction.init(rawValue:)
      )
      preferredBlueprintSources = manual.blueprintSources
    }
    let savedSupplyPlans =
      (try? JSONDecoder().decode(
        [BlueprintSupplyPlan].self,
        from: blueprintSupplyDraftData
      )) ?? []
    handedOffBlueprintSupplyPlans = Dictionary(
      uniqueKeysWithValues: savedSupplyPlans.map { ($0.blueprintTypeID, $0) }
    )
    handedOffBlueprintSnapshotIDs = Array(
      Set(savedSupplyPlans.flatMap(\.sourceSnapshotIDs))
    ).sorted { $0.uuidString < $1.uuidString }
    for plan in savedSupplyPlans {
      preferredBlueprintSources[plan.blueprintTypeID] =
        plan.manufacturingJobs.map(\.allocation.source)
      if let job = plan.manufacturingJobs.first {
        blueprintActions[plan.blueprintTypeID] = plannerAction(
          for: job.allocation.source
        )
      }
    }
    loadScienceSupply()
  }

  /// Science jobs are global: every non-archived job with a concrete blueprint supply feeds the
  /// planner in addition to the planner's own supply draft.
  private func loadScienceSupply() {
    let science = consolidation.workspace.science
    let archived = Set(science.filter(\.archived).compactMap(\.supplyPlan?.id))
    let active = science.filter { !$0.archived }.compactMap(\.supplyPlan)
    let before = handedOffBlueprintSupplyPlans.count
    handedOffBlueprintSupplyPlans = handedOffBlueprintSupplyPlans.filter {
      !archived.contains($0.value.id)
    }
    guard !active.isEmpty || handedOffBlueprintSupplyPlans.count != before else { return }
    for plan in active {
      handedOffBlueprintSupplyPlans[plan.blueprintTypeID] = plan
      if let job = plan.manufacturingJobs.first {
        blueprintEfficiencies[plan.productTypeID] = IndustryProductionEfficiency(materialEfficiency: job.allocation.materialEfficiency, timeEfficiency: job.allocation.timeEfficiency)
        blueprintActions[plan.blueprintTypeID] = plannerAction(for: job.allocation.source)
        preferredBlueprintSources[plan.blueprintTypeID] = plan.manufacturingJobs.map(\.allocation.source)
      }
    }
    handedOffBlueprintSnapshotIDs = Array(Set(handedOffBlueprintSupplyPlans.values.flatMap(\.sourceSnapshotIDs))).sorted { $0.uuidString < $1.uuidString }
    blueprintSelectionNeedsRecalculation = true
  }

  private func appendPlannerInputLine(_ line: String) {
    input = ProductionInputFormatter.appending(line, to: input)
  }

  /// A build link click (owner rule 09.11.2026): opens "Produce" with the
  /// product preselected in the adder. Input text and calculated plan stay
  /// untouched; only the user's "Add" appends the line.
  private func applyPlannerBuildRequestIfNeeded() {
    guard let request = buildRequest else { return }
    buildRequest = nil
    historicalPlan = nil
    historicalLoadError = nil
    historicalPlannerRequest = nil
    plannerStep = .products
    Task {
      let outcome: PlannerAdderPreselection.Outcome
      do {
        if let target = try await runtime.plannerBuildTarget(
          displayedTypeID: request.productTypeID
        ) {
          outcome = .target(target)
        } else {
          outcome = .notBuildable
        }
      } catch is CancellationError {
        return
      } catch {
        outcome = .unavailable
      }
      adderPreselection = PlannerAdderPreselection(outcome: outcome)
    }
  }

  private func applyPlannerLaunchRequestIfNeeded() {
    guard let request = launchRequest else { return }
    // The hub-opportunity hammer always appends to an existing draft (owner
    // decisions 24.10. and 29.11.2026); only an empty Planner starts from the
    // handed-off line.
    applyPlannerLaunchRequest(
      request,
      mode: PlannerLaunchInputPolicy.mode(
        currentInput: input,
        hasCalculatedPlan: runtime.plan != nil || blueprintTree != nil
      )
    )
  }

  private func applyPlannerLaunchRequest(
    _ request: PlannerLaunchRequest,
    mode: PlannerLaunchApplicationMode
  ) {
    historicalPlan = nil
    historicalLoadError = nil
    historicalPlannerRequest = nil
    if mode == .replace {
      resetCurrentPlannerCalculationForReplacement()
    }
    input = PlannerLaunchInputPolicy.applying(
      request,
      to: input,
      mode: mode
    )
    for plan in request.blueprintSupplyPlans {
      handedOffBlueprintSupplyPlans[plan.blueprintTypeID] = plan
      preferredBlueprintSources[plan.blueprintTypeID] =
        plan.manufacturingJobs.map(\.allocation.source)
      if let job = plan.manufacturingJobs.first {
        blueprintActions[plan.blueprintTypeID] = plannerAction(
          for: job.allocation.source
        )
      }
    }
    handedOffBlueprintSnapshotIDs = Array(
      Set(handedOffBlueprintSnapshotIDs + request.sourceSnapshotIDs)
    ).sorted { $0.uuidString < $1.uuidString }
    // A hub opportunity or Dashboard handoff preselects the target market;
    // a later manual choice in the Planner overrides it.
    if let role = request.targetMarket {
      persistTargetMarketDraft(PlannerTargetMarket(role: role))
    }
    persistenceMessage =
      switch mode {
      case .replace:
        AppLocalization.format(
          "Replaced the current Planner draft with %@ from Main Hub Opportunities: %@ runs, ME %@, TE %@.",
          request.productName,
          request.requestedRuns.formatted(),
          request.materialEfficiency.formatted(),
          request.timeEfficiency.formatted()
        )
      case .append:
        AppLocalization.format(
          "Added %@ from Main Hub Opportunities: %@ runs, ME %@, TE %@.",
          request.productName,
          request.requestedRuns.formatted(),
          request.materialEfficiency.formatted(),
          request.timeEfficiency.formatted()
        )
      }
    launchRequest = nil
    plannerStep = .products
    persistDraft()
  }

  private func resetPlanner() {
    resetCurrentPlannerCalculationForReplacement()
    input = ""
    manualStockInput = ""
    parseResult = ProductionInputParser.parse("")
    unknownProductNames = []
    confirmedProfitabilityKey = nil
    targetMarketSelection = nil
    allianceInput = PlannerAllianceSaleInput()
    fillAllianceFields(from: allianceInput)
    areSaleDetailsExpanded = false
    calculationStartedThisSession = false
    completedAutomaticKey = nil
    calculatedAutomaticKey = automaticCalculationKey
    plannerStep = .start(hasPlan: false)
    do {
      try PlannerPersistenceController.resetPlanner(
        activePlans: activePlans,
        existingDraft: plannerDrafts.first,
        in: modelContext
      )
      persistenceError = nil
      persistenceMessage = nil
    } catch {
      modelContext.rollback()
      persistenceError = error.localizedDescription
    }
  }

  private func resetCurrentPlannerCalculationForReplacement() {
    calculationScheduler.cancelAll()
    calculationPhase = nil
    supersededActivePlanIDs = Set(activePlans.map(\.id))
    runtime.plan = nil
    runtime.errorMessage = nil
    blueprintTree = nil
    blueprintActions.removeAll()
    blueprintCostTexts.removeAll()
    blueprintEfficiencies.removeAll()
    handedOffBlueprintSupplyPlans.removeAll()
    handedOffBlueprintSnapshotIDs.removeAll()
    blueprintSupplyDraftData = Data()
    blueprintOwnedEfficiencyOptionIDs.removeAll()
    preferredBlueprintSources.removeAll()
    blueprintGroupMessages.removeAll()
    blueprintResolutionError = nil
    blueprintSelectionNeedsRecalculation = false
    procurementPreferences.removeAll()
    shoppingListCopyStatus = nil
  }

  private func plannerAction(
    for source: BlueprintSourceReference
  ) -> ProductionTreeBlueprintAction {
    switch source {
    case .ownedBPO: .useOwnedBPO
    case .ownedBPC: .useOwnedBPC
    case .contractBPC: .buyContractBPC
    case .contractBPO: .buyContractBPO
    case .marketBPO: .buyMarketBPO
    case .loyaltyStoreBPC: .buyLoyaltyStoreBPC
    case .plannedCopy: .copyOwnedBPO
    case .plannedInvention: .invent
    case .manualExternalBPC: .manualExternalBPC
    }
  }

  private func blueprintSourceLabel(
    _ source: BlueprintSourceReference
  ) -> String {
    switch source {
    case .ownedBPO: "Owned BPO".localizedUI
    case .ownedBPC: "Owned BPC".localizedUI
    case .contractBPC: "Contract BPC".localizedUI
    case .contractBPO: "Contract BPO".localizedUI
    case .marketBPO: "Market BPO".localizedUI
    case .loyaltyStoreBPC: "Loyalty Store BPC".localizedUI
    case .plannedCopy: "Planned copy".localizedUI
    case .plannedInvention: "Planned invention".localizedUI
    case .manualExternalBPC: "External / manual BPC".localizedUI
    }
  }

  private func plannerConcreteBlueprintSources(
    for step: PlannerBlueprintStep,
    action: ProductionTreeBlueprintAction
  ) -> [ConcreteBlueprintSourceChoice] {
    let candidates: [ConcreteBlueprintSourceCandidate]
    switch action {
    case .useOwnedBPC, .useOwnedBPO:
      let kind: BlueprintCopyKind = action == .useOwnedBPC ? .copy : .original
      let exact = step.blueprint.exactLocationInstanceOptions.filter { $0.kind == kind }
      let other = step.blueprint.otherLocationInstanceOptions.filter { $0.kind == kind }
      candidates =
        (exact.map { ($0, true) } + other.map { ($0, false) })
        .map { option, isExact in
          ConcreteBlueprintSourceCandidate(
            source: action == .useOwnedBPC
              ? .ownedBPC(itemID: option.itemID)
              : .ownedBPO(itemID: option.itemID),
            locationName: option.locationName,
            isAtProductionLocation: isExact,
            runs: option.runs,
            materialEfficiency: option.materialEfficiency,
            timeEfficiency: option.timeEfficiency,
            priceText: nil
          )
        }
    case .buyContractBPC, .buyContractBPO:
      let kind: BlueprintCopyKind =
        action == .buyContractBPC ? .copy : .original
      candidates = step.blueprint.attributableContractOptions.filter {
        $0.kind == kind
      }.map { option in
        ConcreteBlueprintSourceCandidate(
          source: action == .buyContractBPC
            ? .contractBPC(recordID: option.recordID)
            : .contractBPO(recordID: option.recordID),
          locationName: option.locationName,
          isAtProductionLocation: true,
          runs: option.runs,
          materialEfficiency: option.materialEfficiency,
          timeEfficiency: option.timeEfficiency,
          priceText: formatISK(option.price)
        )
      }
    case .buyMarketBPO:
      candidates = step.blueprint.marketBPOOptions.map { option in
        ConcreteBlueprintSourceCandidate(
          source: .marketBPO(orderID: option.orderID),
          locationName: nil,
          isAtProductionLocation: true,
          runs: nil,
          materialEfficiency: 0,
          timeEfficiency: 0,
          priceText: formatISK(option.price)
        )
      }
    default:
      candidates = []
    }
    return ConcreteBlueprintSourceMenu.choices(candidates)
  }

  private func plannerConcreteBlueprintSourceBinding(
    for step: PlannerBlueprintStep,
    choices: [ConcreteBlueprintSourceChoice]
  ) -> Binding<String?> {
    let blueprintTypeID = step.blueprint.blueprintTypeID
    return Binding(
      get: {
        ConcreteBlueprintSourceMenu.selectedChoiceID(
          preferredSources: preferredBlueprintSources[blueprintTypeID],
          in: choices
        )
      },
      set: { choiceID in
        preferredBlueprintSources[blueprintTypeID] =
          choices.first { $0.id == choiceID }?.sources ?? []
        handedOffBlueprintSupplyPlans.removeValue(forKey: blueprintTypeID)
        blueprintSelectionNeedsRecalculation = true
      }
    )
  }

  private func plannerBlueprintSteps(
    in tree: ManufacturingProductionTreeSnapshot
  ) -> [PlannerBlueprintStep] {
    var seen = Set<Int64>()
    return tree.nodes.compactMap { node in
      guard node.selectedSupplyMode == .produce,
        let blueprint = node.blueprint,
        seen.insert(blueprint.blueprintTypeID).inserted
      else { return nil }
      return PlannerBlueprintStep(node: node, blueprint: blueprint)
    }.sorted {
      $0.blueprint.blueprintName.localizedCaseInsensitiveCompare(
        $1.blueprint.blueprintName
      ) == .orderedAscending
    }
  }

  private func plannerBlueprintGroups(
    in tree: ManufacturingProductionTreeSnapshot
  ) -> [PlannerBlueprintGroup] {
    Dictionary(grouping: plannerBlueprintSteps(in: tree)) {
      plannerBlueprintGroupIdentity(for: $0).id
    }.compactMap { id, steps in
      guard let first = steps.first else { return nil }
      let identity = plannerBlueprintGroupIdentity(for: first)
      return PlannerBlueprintGroup(
        id: id,
        title: identity.title,
        sortOrder: identity.sortOrder,
        steps: steps.sorted {
          $0.blueprint.blueprintName.localizedCaseInsensitiveCompare(
            $1.blueprint.blueprintName
          ) == .orderedAscending
        }
      )
    }.sorted {
      if $0.sortOrder != $1.sortOrder {
        return $0.sortOrder < $1.sortOrder
      }
      return $0.title.localizedCaseInsensitiveCompare($1.title)
        == .orderedAscending
    }
  }

  private func plannerBlueprintGroupIdentity(
    for step: PlannerBlueprintStep
  ) -> (id: String, title: String, sortOrder: Int) {
    if step.node.activity == .reaction {
      return ("activity:reaction", "Reactions".localizedUI, 0)
    }
    let category =
      step.node.sourceCategory?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let group =
      step.node.sourceGroup?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let search = (category + " " + group).lowercased()
    if search.contains("component") || category.lowercased().contains("material") {
      return ("family:components", "Components".localizedUI, 1)
    }
    if !category.isEmpty {
      return ("category:\(category.lowercased())", category, 10)
    }
    if !group.isEmpty {
      return ("group:\(group.lowercased())", group, 20)
    }
    return ("activity:manufacturing", "Manufacturing".localizedUI, 30)
  }

  private func plannerBlueprintGroupActions(
    _ group: PlannerBlueprintGroup
  ) -> [ProductionTreeBlueprintAction] {
    var actions = Set<ProductionTreeBlueprintAction>()
    for step in group.steps {
      actions.formUnion(plannerBlueprintActions(for: step))
    }
    actions.subtract([.unavailable, .unresolved])
    return actions.sorted {
      plannerBlueprintActionTitle($0).localizedCaseInsensitiveCompare(
        plannerBlueprintActionTitle($1)
      ) == .orderedAscending
    }
  }

  private func plannerBlueprintGroupActionBinding(
    _ group: PlannerBlueprintGroup
  ) -> Binding<ProductionTreeBlueprintAction?> {
    Binding(
      get: {
        let actions = Set(group.steps.map(effectivePlannerBlueprintAction))
        return actions.count == 1 ? actions.first : nil
      },
      set: { selected in
        guard let selected else { return }
        var applied = 0
        for step in group.steps
        where plannerBlueprintActions(for: step).contains(selected) {
          blueprintActions[step.blueprint.blueprintTypeID] = selected
          handedOffBlueprintSupplyPlans.removeValue(
            forKey: step.blueprint.blueprintTypeID
          )
          preferredBlueprintSources.removeValue(
            forKey: step.blueprint.blueprintTypeID
          )
          applied += 1
        }
        let unchanged = group.steps.count - applied
        blueprintGroupMessages[group.id] = AppLocalization.format(
          "Applied to %lld items; unavailable items left unchanged: %lld.",
          Int64(applied),
          Int64(unchanged)
        )
        blueprintSelectionNeedsRecalculation = true
      }
    )
  }

  private func effectivePlannerBlueprintAction(
    for step: PlannerBlueprintStep
  ) -> ProductionTreeBlueprintAction {
    blueprintActions[step.blueprint.blueprintTypeID]
      ?? step.blueprint.recommendation
  }

  private func plannerBlueprintActions(
    for step: PlannerBlueprintStep
  ) -> [ProductionTreeBlueprintAction] {
    var actions = step.blueprint.availableActions
    actions.insert(step.blueprint.recommendation)
    if step.node.activity == .reaction {
      actions.formUnion([.useOwnedReactionFormula, .unresolved])
    }
    return actions.sorted {
      plannerBlueprintActionTitle($0).localizedCaseInsensitiveCompare(
        plannerBlueprintActionTitle($1)
      ) == .orderedAscending
    }
  }

  private func plannerBlueprintActionBinding(
    _ step: PlannerBlueprintStep
  ) -> Binding<ProductionTreeBlueprintAction> {
    Binding(
      get: { effectivePlannerBlueprintAction(for: step) },
      set: { action in
        blueprintActions[step.blueprint.blueprintTypeID] = action
        handedOffBlueprintSupplyPlans.removeValue(
          forKey: step.blueprint.blueprintTypeID
        )
        preferredBlueprintSources.removeValue(
          forKey: step.blueprint.blueprintTypeID
        )
        blueprintSelectionNeedsRecalculation = true
      }
    )
  }

  private func plannerOwnedEfficiencyOptions(
    for step: PlannerBlueprintStep,
    action: ProductionTreeBlueprintAction
  ) -> [ProductionTreeOwnedBlueprintEfficiencyOption] {
    switch action {
    case .useOwnedBPC:
      step.blueprint.exactLocationEfficiencyOptions.filter {
        $0.kind == .copy
          && ($0.availableRuns ?? 0) >= step.blueprint.requiredRuns
      }
    case .useOwnedBPO:
      step.blueprint.exactLocationEfficiencyOptions.filter {
        $0.kind == .original
      }
    default:
      []
    }
  }

  private func selectedPlannerOwnedEfficiencyOption(
    for step: PlannerBlueprintStep,
    action: ProductionTreeBlueprintAction
  ) -> ProductionTreeOwnedBlueprintEfficiencyOption? {
    let options = plannerOwnedEfficiencyOptions(for: step, action: action)
    if let selectedID = blueprintOwnedEfficiencyOptionIDs[
      step.blueprint.blueprintTypeID
    ], let selected = options.first(where: { $0.id == selectedID }) {
      return selected
    }
    return options.first
  }

  private func plannerOwnedEfficiencyOptionBinding(
    for step: PlannerBlueprintStep,
    action: ProductionTreeBlueprintAction
  ) -> Binding<String> {
    Binding(
      get: {
        selectedPlannerOwnedEfficiencyOption(for: step, action: action)?.id
          ?? ""
      },
      set: { selectedID in
        guard
          plannerOwnedEfficiencyOptions(for: step, action: action)
            .contains(where: { $0.id == selectedID })
        else { return }
        blueprintOwnedEfficiencyOptionIDs[step.blueprint.blueprintTypeID] =
          selectedID
        blueprintSelectionNeedsRecalculation = true
      }
    )
  }

  private func plannerOwnedEfficiencyOptionTitle(
    _ option: ProductionTreeOwnedBlueprintEfficiencyOption
  ) -> String {
    let kind = option.kind == .copy ? "BPC" : "BPO"
    let runs =
      option.availableRuns.map {
        AppLocalization.format(" · %@ runs", $0.formatted())
      } ?? ""
    return AppLocalization.format(
      "%@ · ME %@ · TE %@%@ · %@ Blueprints",
      kind,
      option.materialEfficiency.formatted(),
      option.timeEfficiency.formatted(),
      runs,
      option.instanceCount.formatted()
    )
  }

  private func automaticPlannerBlueprintEfficiency(
    for step: PlannerBlueprintStep,
    action: ProductionTreeBlueprintAction
  ) -> IndustryProductionEfficiency? {
    if let supply = handedOffBlueprintSupplyPlans[step.blueprint.blueprintTypeID], !supply.scienceJobs.isEmpty,
      let job = supply.manufacturingJobs.first {
      return IndustryProductionEfficiency(materialEfficiency: job.allocation.materialEfficiency, timeEfficiency: job.allocation.timeEfficiency)
    }
    if let owned = selectedPlannerOwnedEfficiencyOption(
      for: step,
      action: action
    ) {
      return IndustryProductionEfficiency(
        materialEfficiency: owned.materialEfficiency,
        timeEfficiency: owned.timeEfficiency
      )
    }
    if action == .buyContractBPC,
      let me = step.blueprint.attributableBPCContractME,
      let te = step.blueprint.attributableBPCContractTE
    {
      return IndustryProductionEfficiency(
        materialEfficiency: me,
        timeEfficiency: te
      )
    }
    return nil
  }

  private func manualPlannerBlueprintEfficiency(
    for step: PlannerBlueprintStep
  ) -> IndustryProductionEfficiency {
    let maximumMaterialEfficiency =
      plannerBlueprintMaximumMaterialEfficiency(for: step)
    return blueprintEfficiencies[step.node.typeID]
      ?? IndustryProductionEfficiency(
        materialEfficiency: min(
          maximumMaterialEfficiency,
          max(0, step.node.materialEfficiency ?? 0)
        ),
        timeEfficiency: min(20, max(0, step.node.timeEfficiency ?? 0))
      )
  }

  private func plannerBlueprintMaximumMaterialEfficiency(
    for step: PlannerBlueprintStep
  ) -> Int {
    10
  }

  private func plannerBlueprintEfficiencyBinding(
    for step: PlannerBlueprintStep,
    field: PlannerBlueprintEfficiencyField
  ) -> Binding<Int> {
    Binding(
      get: {
        let value = manualPlannerBlueprintEfficiency(for: step)
        return field == .material
          ? value.materialEfficiency : value.timeEfficiency
      },
      set: { newValue in
        let current = manualPlannerBlueprintEfficiency(for: step)
        let maximumMaterialEfficiency =
          plannerBlueprintMaximumMaterialEfficiency(for: step)
        blueprintEfficiencies[step.node.typeID] = IndustryProductionEfficiency(
          materialEfficiency:
            field == .material
            ? min(maximumMaterialEfficiency, max(0, newValue))
            : current.materialEfficiency,
          timeEfficiency:
            field == .time
            ? min(20, max(0, newValue)) : current.timeEfficiency
        )
        handedOffBlueprintSupplyPlans.removeValue(
          forKey: step.blueprint.blueprintTypeID
        )
        blueprintSelectionNeedsRecalculation = true
      }
    )
  }

  private func plannerProductionEfficiencies(
    in tree: ManufacturingProductionTreeSnapshot
  ) -> [Int64: IndustryProductionEfficiency] {
    plannerBlueprintSteps(in: tree).reduce(into: [:]) { result, step in
      guard step.node.activity != .reaction else { return }
      result[step.node.typeID] =
        automaticPlannerBlueprintEfficiency(
          for: step,
          action: effectivePlannerBlueprintAction(for: step)
        ) ?? manualPlannerBlueprintEfficiency(for: step)
    }
  }

  private func plannerBlueprintCostBinding(
    _ blueprintTypeID: Int64
  ) -> Binding<String> {
    Binding(
      get: { blueprintCostTexts[blueprintTypeID, default: ""] },
      set: { value in
        blueprintCostTexts[blueprintTypeID] = value
        handedOffBlueprintSupplyPlans.removeValue(forKey: blueprintTypeID)
        blueprintSelectionNeedsRecalculation = true
      }
    )
  }

  private var parsedPlannerBlueprintCosts: [Int64: Double] {
    blueprintCostTexts.reduce(into: [:]) { values, entry in
      if let value = LocalizedNumberParser.parseNonnegative(
        entry.value
      ), value >= 0 {
        values[entry.key] = value
      }
    }
  }

  private func plannerBlueprintCostIsInvalid(
    _ blueprintTypeID: Int64
  ) -> Bool {
    let text = blueprintCostTexts[blueprintTypeID, default: ""]
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return !text.isEmpty && parsedPlannerBlueprintCosts[blueprintTypeID] == nil
  }

  private func plannerBlueprintActionRequiresCost(
    _ action: ProductionTreeBlueprintAction
  ) -> Bool {
    switch action {
    case .useOwnedBPC, .useOwnedBPO, .copyOwnedBPO, .invent,
      .manualExternalBPC,
      .buyContractBPO, .buyMarketBPO, .buyLoyaltyStoreBPC:
      true
    case .buyContractBPC, .useOwnedBPCWithContracts, .useOwnedReactionFormula,
      .unavailable, .unresolved:
      false
    }
  }

  private func plannerBlueprintActionUsesBPO(
    _ action: ProductionTreeBlueprintAction
  ) -> Bool {
    switch action {
    case .useOwnedBPO, .copyOwnedBPO, .buyContractBPO, .buyMarketBPO: true
    default: false
    }
  }

  private func plannerBlueprintActionTitle(
    _ action: ProductionTreeBlueprintAction
  ) -> String {
    switch action {
    case .useOwnedBPC: "Use owned BPC".localizedUI
    case .useOwnedBPCWithContracts: "Use owned BPC, rest from contracts".localizedUI
    case .useOwnedBPO: "Use owned BPO".localizedUI
    case .copyOwnedBPO: "Copy owned BPO".localizedUI
    case .invent: "Invent BPC".localizedUI
    case .manualExternalBPC: "External / manual BPC".localizedUI
    case .buyContractBPC: "Buy BPC contract".localizedUI
    case .buyContractBPO: "Buy BPO contract".localizedUI
    case .buyMarketBPO: "Buy market BPO".localizedUI
    case .buyLoyaltyStoreBPC: "Buy Loyalty Store BPC".localizedUI
    case .useOwnedReactionFormula: "Use owned reaction formula".localizedUI
    case .unavailable: "Unavailable".localizedUI
    case .unresolved: "Status unresolved".localizedUI
    }
  }

  private func plannerBlueprintAllocations(
    from tree: ManufacturingProductionTreeSnapshot,
    contractSupplyPlans: [Int64: BlueprintSupplyPlan] = [:]
  ) -> [Int64: IndustryBlueprintCostAllocation] {
    let manualRequestIDs = Set(
      tree.referencePlan.requests.compactMap { request in
        request.blueprintCostISK == nil ? nil : request.id
      }
    )
    let manuallyCoveredBlueprintTypeIDs = Set(
      tree.referencePlan.nodes.compactMap { node -> Int64? in
        guard let requestID = node.topLevelRequestID,
          manualRequestIDs.contains(requestID)
        else { return nil }
        return node.blueprintTypeID
      }
    )
    let producedBlueprintTypeIDs = Set(
      tree.selectedPlan.nodes.compactMap { node in
        node.action == .produce ? node.blueprintTypeID : nil
      }
    )
    let costs = parsedPlannerBlueprintCosts
    let choices: [ProductionTreeBlueprintCostChoice] =
      plannerBlueprintSteps(in: tree).compactMap {
        step -> ProductionTreeBlueprintCostChoice? in
        let blueprint = step.blueprint
        guard producedBlueprintTypeIDs.contains(blueprint.blueprintTypeID),
          !manuallyCoveredBlueprintTypeIDs.contains(blueprint.blueprintTypeID)
        else { return nil }
        let supplyJobs =
          contractSupplyPlans[blueprint.blueprintTypeID]?.manufacturingJobs ?? []
        return ProductionTreeBlueprintCostChoice(
          blueprintTypeID: blueprint.blueprintTypeID,
          productName: step.node.name,
          action: effectivePlannerBlueprintAction(for: step),
          manualAmount: costs[blueprint.blueprintTypeID],
          attributableBPCContractPrice:
            effectivePlannerBlueprintAction(for: step) == .useOwnedBPCWithContracts
            ? blueprint.remainderBPCContractPrice
            : blueprint.attributableBPCContractPrice,
          attributableBPCContractCount:
            blueprint.attributableBPCContractSelectionCount,
          attributableBPCContractRuns: blueprint.attributableBPCContractRuns,
          usedRuns: supplyJobs.isEmpty
            ? blueprint.requiredRuns
            : supplyJobs.reduce(0) { $0 + max(0, $1.allocation.allocatedRuns) },
          materialEfficiency:
            supplyJobs.map(\.allocation.materialEfficiency).min() ?? 0,
          timeEfficiency: supplyJobs.map(\.allocation.timeEfficiency).min() ?? 0,
          contractOptions: blueprint.attributableContractOptions,
          formulaMarketPrice: step.node.activity == .reaction
            ? blueprint.marketBPOOptions.first?.price : nil,
          marketBPOPrice: step.node.activity == .reaction
            ? nil
            : contractSupplyPlans[blueprint.blueprintTypeID]?.capitalPurchaseCost
              ?? blueprint.marketBPOOptions.first?.price,
          contractBPOPrice: effectivePlannerBlueprintAction(for: step) == .buyContractBPO
            ? contractSupplyPlans[blueprint.blueprintTypeID]?.capitalPurchaseCost
            : nil
        )
      }
    var allocations = ProductionTreeBlueprintCostProjector.allocations(
      for: choices
    )
    // The concrete Contract BPC supply decides the jobs' runs and ME/TE, so
    // its whole-Contract price replaces the cheapest-coverage estimate.
    let contractChoiceIDs = Set(
      choices.filter { $0.action == .buyContractBPC }.map(\.blueprintTypeID)
    )
    for (blueprintTypeID, allocation) in ProductionTreeBlueprintCostProjector
      .contractBPCAllocations(supplyPlans: contractSupplyPlans)
    where contractChoiceIDs.contains(blueprintTypeID) {
      allocations[blueprintTypeID] = allocation
    }
    return allocations
  }

  /// Replaces the 0 ISK of owned Blueprint copies without an entered cost by
  /// their Contract replacement value or estimated copy/invention cost.
  /// Uses that cannot be valued keep counting as 0 ISK and say so.
  private func valuingOwnedBPCs(
    _ allocations: [Int64: IndustryBlueprintCostAllocation],
    supplyPlans: [Int64: BlueprintSupplyPlan],
    tree: ManufacturingProductionTreeSnapshot,
    capabilities: [CharacterCapabilitySnapshot]
  ) async -> [Int64: IndustryBlueprintCostAllocation] {
    var uses: [RuntimeState.OwnedBPCUse] = []
    for (blueprintTypeID, allocation) in allocations
    where allocation.source
      == ProductionTreeBlueprintCostProjector.ownedWithoutEnteredCostSource
      || allocation.source
        == ProductionTreeBlueprintCostProjector.ownedBPCWithContractsSource
    {
      for job in supplyPlans[blueprintTypeID]?.manufacturingJobs ?? [] {
        guard case .ownedBPC = job.allocation.source else { continue }
        uses.append(
          RuntimeState.OwnedBPCUse(
            blueprintTypeID: blueprintTypeID,
            usedRuns: job.allocation.allocatedRuns,
            materialEfficiency: job.allocation.materialEfficiency,
            timeEfficiency: job.allocation.timeEfficiency,
            availableRuns: job.allocation.availableRuns
          )
        )
      }
    }
    guard !uses.isEmpty else { return allocations }
    var offers: [Int64: [ProductionTreeContractBlueprintOption]] = [:]
    for step in plannerBlueprintSteps(in: tree) {
      offers[step.blueprint.blueprintTypeID] =
        step.blueprint.attributableContractOptions
    }
    let values = await runtime.ownedBPCValues(
      uses: uses,
      contractOffers: offers,
      capabilities: capabilities
    )
    var result = allocations
    for blueprintTypeID in Set(uses.map(\.blueprintTypeID)) {
      guard let allocation = allocations[blueprintTypeID] else { continue }
      let typeValues = zip(uses, values).filter {
        $0.0.blueprintTypeID == blueprintTypeID
      }.map(\.1)
      let known = typeValues.compactMap { $0 }
      guard !known.isEmpty else { continue }
      let bases = Set(known.map(\.basis))
      let treatment: String
      if known.count < typeValues.count {
        treatment =
          "Owned BPC partly valued; runs without a Contract price or cost estimate count as 0 ISK"
      } else if bases == [.contractMarket] {
        treatment = "Owned BPC valued at the cheapest public BPC Contract price per run"
      } else if bases == [.copyEstimate] {
        treatment = "Owned BPC valued at the estimated copy job cost (estimate)"
      } else if bases == [.inventionEstimate] {
        treatment =
          known.contains(where: \.isAmbiguous)
          ? "Owned BPC valued at the mean expected invention cost of all decryptors matching ME, TE and runs (estimate)"
          : "Owned BPC valued at the expected invention cost with the decryptor inferred from ME, TE and runs (estimate)"
      } else {
        treatment = "Owned BPC valued by Contract price per run and production cost estimate"
      }
      result[blueprintTypeID] = IndustryBlueprintCostAllocation(
        blueprintTypeID: blueprintTypeID,
        productName: allocation.productName,
        kind: .bpc,
        amount: known.reduce(
          allocation.source
            == ProductionTreeBlueprintCostProjector.ownedBPCWithContractsSource
            ? allocation.amount : 0
        ) { $0 + $1.amount },
        source:
          allocation.source
            == ProductionTreeBlueprintCostProjector.ownedBPCWithContractsSource
          ? allocation.source : treatment
      )
    }
    return result
  }

  private var plannerBlueprintInventories: [OwnedBlueprintInventory] {
    storedCharacters.compactMap { character in
      guard let data = character.blueprintSnapshot,
        let sourced = try? JSONDecoder().decode(
          Sourced<[OwnedBlueprintInstance]>.self,
          from: data
        )
      else { return nil }
      return OwnedBlueprintInventory(
        ownerID: character.characterID,
        ownerName: character.characterName,
        blueprints: sourced
      )
    }
  }

  private var plannerWarehouseHasSnapshot: Bool {
    !runtime.productionBasis.productionWarehouseScope.locationIDs.isEmpty
      && !assetWarehouse.snapshotIDs.isEmpty
  }

  private func preference(for material: MaterialRequirement)
    -> MaterialProcurementPreference
  {
    var candidate =
      (historicalPlan == nil ? procurementPreferences[material.typeID] : nil)
      ?? material.procurement
      ?? MaterialProcurementPreference(
        supplyMode:
          material.canProduce && material.toProduce > 0 ? .produce : .buy
      )
    if candidate.supplyMode == .produce, !material.canProduce {
      candidate.supplyMode = .buy
    }
    if historicalPlan == nil {
      candidate.purchaseLocation = configuredMainHubLocation
    }
    return candidate
  }

  @ViewBuilder
  private func jobSplittingControls(
    _ plan: IndustryPlanSnapshot
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      if historicalPlan != nil {
        let limits = plan.jobSplitting ?? IndustryJobSplitting()
        Label(
          LocalizedStringKey(
            limits.splitsFinalProducts
              ? "Final products: jobs split"
              : "Final products: one job per input line"
          ),
          systemImage: "square.split.2x1"
        )
        Label(
          LocalizedStringKey(
            limits.splitsIntermediates
              ? "Intermediates: jobs split"
              : "Intermediates: one job per product"
          ),
          systemImage: "square.split.2x1"
        )
      } else {
        Toggle(
          "Split jobs for final products",
          isOn: jobSplittingBinding(\.splitsFinalProducts)
        )
        .accessibilityIdentifier("planner.job-splitting.final-products")
        Toggle(
          "Split jobs for intermediates",
          isOn: jobSplittingBinding(\.splitsIntermediates)
        )
        .accessibilityIdentifier("planner.job-splitting.intermediates")
      }
      Text(
        "When enabled, jobs follow the splitting rules from the industry settings (minimum and maximum length, free slots). When disabled, that stage is not split: final products keep one job per input line, intermediates one job per product. Each selected BPO or BPC remains its own job."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
    .disabled(runtime.isWorking)
  }

  /// The charge mode this plan calculates with: its own choice or the
  /// default of the logistics settings.
  private var effectiveLogisticsChargeMode: LogisticsContractChargeMode {
    logisticsChargeMode ?? runtime.productionBasis.logistics.contractChargeMode
  }

  /// Step 1 switch "bundled freight" (owner decision 28.11.2026).
  private var logisticsChargeModePanel: some View {
    Panel(title: "Transport costs") {
      Toggle(
        "Bundled freight: proportional costs only",
        isOn: Binding(
          get: { effectiveLogisticsChargeMode == .bundledShare },
          set: { setLogisticsChargeMode($0 ? .bundledShare : .singleContract) }
        )
      )
      .accessibilityIdentifier("planner.logistics.bundled-freight")
      Text(
        "On: this plan pays no minimum price per contract, because the goods travel with other orders. A rush fee still counts in full."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
      Text(
        runtime.productionBasis.logistics.contractChargeMode == .bundledShare
          ? "Default in the logistics settings: bundled freight."
          : "Default in the logistics settings: minimum price per contract."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
    .disabled(runtime.isWorking)
  }

  private func setLogisticsChargeMode(_ mode: LogisticsContractChargeMode) {
    guard logisticsChargeMode != mode else { return }
    logisticsChargeMode = mode
    do {
      try modelContext.upsertAppSetting(
        key: AppSettingKey.plannerLogisticsChargeModeDraft,
        value: mode.rawValue
      )
      try modelContext.save()
    } catch {
      modelContext.rollback()
      persistenceError = error.localizedDescription
    }
  }

  private func jobSplittingBinding(
    _ keyPath: WritableKeyPath<IndustryJobSplitting, Bool>
  ) -> Binding<Bool> {
    Binding(
      get: { jobSplitting[keyPath: keyPath] },
      set: { value in
        guard jobSplitting[keyPath: keyPath] != value else { return }
        jobSplitting[keyPath: keyPath] = value
        do {
          let data = try JSONEncoder().encode(jobSplitting)
          try modelContext.upsertAppSetting(
            key: AppSettingKey.plannerJobSplittingDraft,
            value: String(decoding: data, as: UTF8.self)
          )
          try modelContext.save()
        } catch {
          modelContext.rollback()
          persistenceError = error.localizedDescription
        }
      }
    )
  }

  private func supplyModeBinding(for material: MaterialRequirement)
    -> Binding<MaterialSupplyMode>
  {
    Binding(
      get: { preference(for: material).supplyMode },
      set: { value in
        var updated = preference(for: material)
        guard updated.supplyMode != value else { return }
        updated.supplyMode = value
        var requestedPreferences = procurementPreferences
        requestedPreferences[material.typeID] = updated
        procurementPreferences = requestedPreferences
      }
    )
  }

  private func supplyModes(for material: MaterialRequirement)
    -> [MaterialSupplyMode]
  {
    material.canProduce ? [.produce, .buy, .warehouse] : [.buy, .warehouse]
  }

  private var currentManualDecisions: PlannerManualDecisions {
    PlannerManualDecisions(
      procurement: procurementPreferences,
      blueprintActions: blueprintActions.mapValues(\.rawValue),
      blueprintSources: preferredBlueprintSources
    )
  }

  private func persistManualDecisions() {
    guard let data = try? JSONEncoder().encode(currentManualDecisions) else { return }
    do {
      try modelContext.upsertAppSetting(
        key: AppSettingKey.plannerManualDecisionsDraft,
        value: String(decoding: data, as: UTF8.self)
      )
      try modelContext.save()
    } catch {
      modelContext.rollback()
      persistenceError = error.localizedDescription
    }
  }

  private var manualChoiceCount: Int {
    let handedOff = Set(handedOffBlueprintSupplyPlans.keys)
    let blueprints = Set(blueprintActions.keys).union(preferredBlueprintSources.keys)
    return procurementPreferences.count + blueprints.subtracting(handedOff).count
  }

  private var plannerSetupIssues: [PlannerSetupIssue] {
    PlannerSetupIssue.issues(
      hasStaticData: runtime.activeSDEBuild != nil,
      basis: runtime.productionBasis
    )
  }

  private var plannerCalculationStatus: PlannerCalculationStatus {
    let key = automaticCalculationKey
    return PlannerCalculationStatus.resolve(
      isCalculating: isPlannerCalculationActive,
      hasError: runtime.errorMessage != nil || blueprintResolutionError != nil,
      hasPlan: runtime.plan != nil,
      startedThisSession: calculationStartedThisSession,
      matchesCompletedCalculation: key == completedAutomaticKey,
      hasChangesSinceOpening: key != calculatedAutomaticKey
    )
  }

  private func resetManualDecisions() {
    let kept = currentManualDecisions.reset(
      keepingBlueprintTypeIDs: Set(handedOffBlueprintSupplyPlans.keys)
    )
    procurementPreferences = kept.procurement
    blueprintActions = kept.blueprintActions.compactMapValues(
      ProductionTreeBlueprintAction.init(rawValue:)
    )
    preferredBlueprintSources = kept.blueprintSources
    blueprintOwnedEfficiencyOptionIDs.removeAll()
    blueprintGroupMessages.removeAll()
  }

  /// Everything that changes the result; the status line compares it with the
  /// last calculation. Opening a saved plan sets the baseline.
  private var automaticCalculationKey: PlannerAutomaticCalculationKey {
    PlannerAutomaticCalculationKey(
      input: input,
      purchaseLocationIDs: effectivePurchaseLocationIDs,
      stockIdentity: assetProjectionIdentity,
      stockSelection:
        "\(usesStock)|\(runtime.warehouseStockEnabled)|\(PlannerStockUse.manualStockInput(manualStockInput, usesStock: usesStock))",
      basisIdentity: runtime.marketAnalysisContextIdentity,
      manualDecisions: currentManualDecisions,
      blueprintCosts: blueprintCostTexts,
      blueprintEfficiencies: blueprintEfficiencies,
      ownedEfficiencyOptions: blueprintOwnedEfficiencyOptionIDs,
      handedOffBlueprintTypeIDs: Set(handedOffBlueprintSupplyPlans.keys),
      jobSplitting: jobSplitting,
      logisticsChargeMode: effectiveLogisticsChargeMode,
      productCharacters: chosenProductCharacters
    )
  }

  /// `keepsStep` stays in the current step after the calculation instead of
  /// leading to the costs.
  private func calculatePlan(keepsStep: Bool = false) {
    calculationScheduler.request {
      await performPlanCalculation(keepsStep: keepsStep)
    }
  }

  /// Step 3: takes every line of the product out of the input and calculates
  /// again.
  private func removeProductInStockStep(_ productName: String) {
    guard
      let removal = ProductionInputFormatter.productRemoval(
        named: productName,
        from: input
      )
    else { return }
    applyInputRemoval(removal)
  }

  /// Takes product lines out of the input, moves the saved sale choices of the
  /// lines below and calculates the plan again without leaving the step. The
  /// last product stays, and nothing changes while a calculation runs.
  private func applyInputRemoval(_ removal: ProductionInputLineRemoval) {
    let remaining = ProductionInputParser.parse(removal.input)
    guard !isPlannerCalculationActive, !remaining.requests.isEmpty else { return }
    input = removal.input
    // `canCalculatePlan` reads the parse result, which `onChange(of: input)`
    // would only refresh after this action.
    parseResult = remaining
    persistDraft()
    moveProductDecisionDrafts(after: removal)
    if canCalculatePlan {
      calculatePlan(keepsStep: true)
    }
  }

  /// Sale choices are saved per input line; the lines below a removed one move
  /// up, and their choices move with them.
  private func moveProductDecisionDrafts(after removal: ProductionInputLineRemoval) {
    guard
      let stored = try? modelContext.appSettingValue(
        for: AppSettingKey.plannerProductDecisionsDraft
      ),
      let drafts = try? JSONDecoder().decode(
        [String: PlannerProductDecisionDraft].self,
        from: Data(stored.utf8)
      )
    else { return }
    let moved = PlannerProductDecisionDraft.moving(drafts, after: removal)
    guard moved != drafts else { return }
    do {
      let data = try JSONEncoder().encode(moved)
      try modelContext.upsertAppSetting(
        key: AppSettingKey.plannerProductDecisionsDraft,
        value: String(decoding: data, as: UTF8.self)
      )
      try modelContext.save()
    } catch {
      modelContext.rollback()
      persistenceError = error.localizedDescription
    }
  }

  /// Sources, costs and efficiencies of the Blueprints for one set of build or
  /// buy decisions. Reports its own errors and returns `nil` after them.
  private func resolvePlannerBlueprintBasis(
    preferences: [Int64: MaterialProcurementPreference],
    automaticSupply: Bool,
    firstRequest: ProductionRequestLine,
    totalTargetQuantity: Int64,
    plannerInput: String,
    warehouse: AssetWarehouse,
    warehouseHasSnapshot: Bool,
    stockTargets: [Int64: Int64],
    availableStockOverride: [Int64: Int64]?,
    minimumBlueprintRuns: [Int64: Int],
    existingBlueprintReservations: [BlueprintRunReservation],
    capabilities: [CharacterCapabilitySnapshot],
    session: PlannerClickDataCache? = nil
  ) async -> PlannerBlueprintBasis? {
    calculationPhase = .resolvingBlueprints
    let inventories = plannerBlueprintInventories
    let costs = parsedPlannerBlueprintCosts
    let loyaltyStoreBlueprintTypeIDs = runtime.loyaltyStoreOfferedTypeIDSet
    let requestedEfficiencies =
      blueprintTree.map(plannerProductionEfficiencies) ?? blueprintEfficiencies
    func tree(
      actions: [Int64: ProductionTreeBlueprintAction],
      efficiencies: [Int64: IndustryProductionEfficiency]
    ) async throws -> ManufacturingProductionTreeSnapshot {
      try await runtime.manufacturingProductionTree(
        productName: firstRequest.productName,
        targetQuantity: totalTargetQuantity,
        materialEfficiency: firstRequest.materialEfficiency,
        timeEfficiency: firstRequest.timeEfficiency,
        assetWarehouse: warehouse,
        warehouseHasSnapshot: warehouseHasSnapshot,
        stockTargets: stockTargets,
        existingReservations: [],
        existingBlueprintReservations: existingBlueprintReservations,
        procurementPreferences: preferences,
        blueprintInventories: inventories,
        blueprintActions: actions,
        blueprintManualCosts: costs,
        productionEfficiencies: efficiencies,
        preferredBlueprintSources: preferredBlueprintSources,
        loyaltyStoreBlueprintTypeIDs: loyaltyStoreBlueprintTypeIDs,
        plannerInputOverride: plannerInput,
        requiresCompleteBlueprintCostsInSelectedPlan: false,
        availableStockOverride: availableStockOverride,
        usesExactPlannerPreferences: true,
        automaticSupply: automaticSupply,
        minimumBlueprintRuns: minimumBlueprintRuns,
        logisticsChargeMode: logisticsChargeMode,
        session: session
      )
    }
    var resolvedTree: ManufacturingProductionTreeSnapshot
    do {
      resolvedTree = try await tree(
        actions: blueprintActions,
        efficiencies: requestedEfficiencies
      )
    } catch is CancellationError {
      return nil
    } catch {
      blueprintTree = nil
      blueprintResolutionError =
        (error as? IndustryPlannerError)?.localizedUI
        ?? AppLocalization.format(
          "BPO/BPC sources could not be resolved: %@",
          error.localizedDescription
        )
      return nil
    }
    guard !Task.isCancelled else { return nil }
    blueprintTree = resolvedTree
    blueprintResolutionError = nil
    let selectedEfficiencies = plannerProductionEfficiencies(in: resolvedTree)
    if selectedEfficiencies != requestedEfficiencies {
      calculationPhase = .applyingBlueprintEfficiencies
      // The recommendation stays fixed for this run only; `blueprintActions`
      // keeps just the owner's choices.
      var actions = blueprintActions
      for step in plannerBlueprintSteps(in: resolvedTree)
      where actions[step.blueprint.blueprintTypeID] == nil {
        actions[step.blueprint.blueprintTypeID] = step.blueprint.recommendation
      }
      do {
        resolvedTree = try await tree(
          actions: actions,
          efficiencies: selectedEfficiencies
        )
      } catch is CancellationError {
        return nil
      } catch {
        blueprintTree = nil
        blueprintResolutionError =
          (error as? IndustryPlannerError)?.localizedUI
          ?? AppLocalization.format(
            "BPO/BPC efficiencies could not be applied: %@",
            error.localizedDescription
          )
        return nil
      }
    }
    guard !Task.isCancelled else { return nil }
    blueprintTree = resolvedTree
    var supplyPlans = Dictionary(
      uniqueKeysWithValues: (resolvedTree.selectedPlan.blueprintSupplyPlans ?? [])
        .map { ($0.blueprintTypeID, $0) }
    )
    for (blueprintTypeID, handedOffPlan) in handedOffBlueprintSupplyPlans
    where supplyPlans[blueprintTypeID]?.requiredRuns == handedOffPlan.requiredRuns {
      supplyPlans[blueprintTypeID] = handedOffPlan
    }
    var allocations = plannerBlueprintAllocations(
      from: resolvedTree,
      contractSupplyPlans: supplyPlans
    )
    for (type, supplied) in supplyPlans where !supplied.scienceJobs.isEmpty {
      if let cost = supplied.batchAllocationCost {
        allocations[type] = IndustryBlueprintCostAllocation(blueprintTypeID: type, productName: supplied.productName, kind: supplied.manufacturingJobs.first?.allocation.source.isOriginal == true ? .bpo : .bpc, amount: cost, source: "Konkreter Wissenschaftsauftrag")
      }
    }
    allocations = await valuingOwnedBPCs(
      allocations,
      supplyPlans: supplyPlans,
      tree: resolvedTree,
      capabilities: capabilities
    )
    guard !Task.isCancelled else { return nil }
    return PlannerBlueprintBasis(
      tree: resolvedTree,
      supplyPlans: supplyPlans,
      allocations: allocations,
      formulaShipments: plannerBlueprintSteps(in: resolvedTree).compactMap { step in
        guard step.node.activity == .reaction,
          let mainHub = runtime.productionBasis.mainTradingLocation?.location
        else { return nil }
        return PlannerFormulaShipment.shipment(
          for: step.blueprint,
          action: effectivePlannerBlueprintAction(for: step),
          preferredSources: preferredBlueprintSources[step.blueprint.blueprintTypeID] ?? [],
          mainHub: mainHub
        )
      }
    )
  }

  /// Measures one click: phase times, plan passes, market loads and ESI
  /// requests go to the performance log; the calculation itself is unchanged.
  private func performPlanCalculation(keepsStep: Bool) async {
    let metrics = PlannerCalculationMetrics()
    let stopwatch = PerformanceStopwatch("planner.click")
    let esiBefore = runtime.esiRequestSnapshot()
    await PlannerCalculationMetrics.$current.withValue(metrics) {
      await measuredPlanCalculation(keepsStep: keepsStep)
    }
    await runtime.finishPlannerClick()
    stopwatch.finish(
      metrics.summary() + " esi: "
        + runtime.esiRequestSnapshot().subtracting(esiBefore).summary()
    )
  }

  private func measuredPlanCalculation(keepsStep: Bool) async {
    let requestedKey = automaticCalculationKey
    calculatedAutomaticKey = requestedKey
    calculationStartedThisSession = true
    calculationPhase = .preparing
    blueprintResolutionError = nil
    defer { calculationPhase = nil }
    await Task.yield()
    guard runtime.isPlannerConfigurationReady else { return }
    runtime.plannerProductCharacters = chosenProductCharacters
    runtime.plannerCharacters = sortedStoredCharacters
    let interactivePreparationID =
      runtime.beginInteractivePlannerPreparation()
    defer {
      runtime.finishInteractivePlannerPreparation(
        id: interactivePreparationID
      )
    }
    let manualPreferences = procurementPreferences
    let manualTypeIDs = Set(manualPreferences.keys)
    let requestedJobSplitting = jobSplitting
    let requestedLogisticsChargeMode = logisticsChargeMode
    let authorizationPayloads = storedCharacters.map(\.authorizationSnapshot)
    let capabilityPayloads = storedCharacters.compactMap(\.capabilitySnapshot)
    consolidation.updateESIStock(assetWarehouse.availability(targetQuantities: targetQuantities).allocatableQuantities, known: !assetWarehouse.snapshotIDs.isEmpty && assetWarehouse.stockRelevantSourceStates.allSatisfy { $0 == .fresh })
    let plannerInput = input
    let plannerManualStockInput = PlannerStockUse.manualStockInput(
      manualStockInput,
      usesStock: usesStock
    )
    let plannerWarehouse = assetWarehouse
    let warehouseHasSnapshot = plannerWarehouseHasSnapshot
    let targets = targetQuantities
    let blueprintAssessmentTargets =
      runtime.warehouseStockEnabled
      ? targets : plannerWarehouse.factualQuantities
    persistDraft()
    let workspaceRevision = consolidation.workspace.revision
    let previousPlan = runtime.plan
    let scienceReservations = consolidation.workspace.scienceRunReservations()
    let preparedInputs = await Task.detached(priority: .userInitiated) {
      let authorizations = authorizationPayloads.compactMap {
        try? JSONDecoder().decode(
          AuthorizationSnapshot.self,
          from: $0
        )
      }
      let capabilities = capabilityPayloads.compactMap {
        try? JSONDecoder().decode(
          CharacterCapabilitySnapshot.self,
          from: $0
        )
      }
      return (authorizations, capabilities)
    }.value
    guard !Task.isCancelled else { return }
    let parsed = ProductionInputParser.parse(plannerInput)
    guard parsed.isValid, let firstRequest = parsed.requests.first else {
      return
    }
    let totalTargetQuantity = parsed.requests.reduce(into: Int64(0)) {
      $0 = AssetWarehouse.saturatedAdd($0, Int64($1.wantedQuantity))
    }
    guard let manualStock = await runtime.plannerManualStock(input: plannerManualStockInput)
    else { return }
    // All data of the click loads once and at once; every tree and
    // calculation of the click uses the same market state (A3/G1).
    let session = PlannerClickDataCache()
    defer { Task { await session.cancelAll() } }
    await runtime.prefetchPlannerClickData(
      session,
      input: plannerInput,
      purchaseLocationIDs: effectivePurchaseLocationIDs,
      authorizations: preparedInputs.0,
      clientID: EVEConstants.ssoClientID
    )
    func basis(_ request: PlannerBasisRequest) async -> PlannerBlueprintBasis? {
      let started = ContinuousClock.now
      defer { PlannerCalculationMetrics.current?.record("basis", since: started) }
      return await resolvePlannerBlueprintBasis(
        preferences: request.preferences,
        automaticSupply: request.automaticSupply,
        firstRequest: firstRequest,
        totalTargetQuantity: totalTargetQuantity,
        plannerInput: plannerInput,
        warehouse: plannerWarehouse,
        warehouseHasSnapshot: warehouseHasSnapshot,
        stockTargets:
          request.calculatesWithoutStock
          ? plannerWarehouse.factualQuantities : blueprintAssessmentTargets,
        availableStockOverride: PlannerStockUse.blueprintStockOverride(
          manualStock: manualStock,
          calculatesWithoutStock: request.calculatesWithoutStock
        ),
        minimumBlueprintRuns: request.minimumBlueprintRuns,
        existingBlueprintReservations: scienceReservations,
        capabilities: preparedInputs.1,
        session: session
      )
    }
    func calculate(
      _ request: PlannerCalculationRequest<PlannerBlueprintBasis>
    ) async -> PlannerCalculationStepResult {
      calculationPhase = .calculating
      let started = ContinuousClock.now
      defer {
        PlannerCalculationMetrics.current?.record(
          request.calculatesWithoutStock ? "calculate-without-stock" : "calculate",
          since: started
        )
      }
      let plan = await runtime.calculate(
        input: plannerInput,
        manualStockInput: request.calculatesWithoutStock ? "" : plannerManualStockInput,
        availableStockOverride: request.calculatesWithoutStock ? [:] : nil,
        existingReservations: [],
        assetWarehouse: plannerWarehouse,
        stockTargets: targets,
        procurementPreferences: request.preferences,
        purchaseLocationIDs: effectivePurchaseLocationIDs,
        blueprintCostAllocations: request.basis.allocations,
        requiresCompleteBlueprintCosts: true,
        productionEfficiencies: plannerProductionEfficiencies(in: request.basis.tree),
        blueprintSupplyPlans: request.basis.supplyPlans,
        blueprintSourceSnapshotIDs: handedOffBlueprintSnapshotIDs,
        authorizations: preparedInputs.0,
        capabilities: preparedInputs.1,
        clientID: EVEConstants.ssoClientID,
        jobSplitting: requestedJobSplitting,
        automaticSupply: request.automaticSupply,
        manualSupplyTypeIDs: manualTypeIDs,
        formulaShipments: request.basis.formulaShipments,
        stockReferenceProductionCost: request.stockReferenceProductionCost,
        logisticsChargeMode: requestedLogisticsChargeMode,
        session: session
      )
      return PlannerCalculationStepResult(
        plan: plan,
        failed: runtime.errorMessage != nil
      )
    }
    // Closure literals instead of the local functions themselves: Swift 6.1
    // rejects converting a local function to the pipeline's `@MainActor`
    // (implicitly `@Sendable`) function types, a closure literal formed here
    // is main-actor isolated and may capture them.
    let pipeline = PlannerCalculationPipeline<PlannerBlueprintBasis>(
      manualPreferences: manualPreferences,
      requestedProductNames: Set(parsed.requests.map(\.productName)),
      usesStock: runtime.warehouseStockEnabled
        || PlannerStockUse.hasManualStock(plannerManualStockInput),
      resolveBasis: { request in await basis(request) },
      calculate: { request in await calculate(request) }
    )
    // Only the finished plan is shown (G3); a stopped click keeps the
    // previous one.
    guard case .completed(let plan) = await pipeline.run(startingFrom: previousPlan)
    else { return }
    runtime.plan = plan
    await finishPlanCalculation(
      requestedKey: requestedKey,
      workspaceRevision: workspaceRevision,
      previousPlan: previousPlan,
      keepsStep: keepsStep
    )
  }

  private func finishPlanCalculation(
    requestedKey: PlannerAutomaticCalculationKey,
    workspaceRevision: Int64,
    previousPlan: IndustryPlanSnapshot?,
    keepsStep: Bool
  ) async {
    guard workspaceRevision == consolidation.workspace.revision else {
      persistenceError = "Wissenschaftsaufträge oder Ausgangsdaten wurden während der Berechnung geändert. Bitte erneut berechnen."
      runtime.plan = previousPlan
      return
    }
    guard runtime.errorMessage == nil, let plan = runtime.plan else { return }
    blueprintSelectionNeedsRecalculation = false
    calculationPhase = .saving
    let savingStarted = ContinuousClock.now
    defer {
      PlannerCalculationMetrics.current?.record("save", since: savingStarted)
    }
    if await saveActivePlan(plan) {
      completedAutomaticKey = requestedKey
    }
    plannerStep = plannerStepAccess.step(
      afterCalculationFrom: plannerStep,
      keepsStep: keepsStep
    )
  }

  private func persistDraft(reportErrors: Bool = true) {
    do {
      try PlannerPersistenceController.saveDraft(
        input: input,
        manualStockInput: manualStockInput,
        existingDraft: plannerDrafts.first,
        in: modelContext
      )
      // Only concrete handoffs stay fixed; the automatic sources are decided anew.
      let plans = handedOffBlueprintSupplyPlans.values.sorted {
        $0.blueprintTypeID < $1.blueprintTypeID
      }
      blueprintSupplyDraftData = try JSONEncoder().encode(plans)
    } catch {
      if reportErrors {
        persistenceError = error.localizedDescription
      }
    }
  }

  private func saveActivePlan(_ calculatedPlan: IndustryPlanSnapshot) async -> Bool {
    var labeledPlan = calculatedPlan
    if labeledPlan.targetMarket == nil, let targetMarketSelection {
      labeledPlan.targetMarket = targetMarketSelection
      if runtime.plan?.id == labeledPlan.id {
        runtime.plan?.targetMarket = targetMarketSelection
      }
    }
    // A newly calculated plan re-applies the saved alliance input to its own
    // costs; the nine market scenarios stay untouched.
    if labeledPlan.productDecisions == nil,
      let decisions = restoredProductDecisions(for: labeledPlan)
    {
      labeledPlan.productDecisions = decisions
      if runtime.plan?.id == labeledPlan.id {
        runtime.plan?.productDecisions = decisions
      }
    }
    if labeledPlan.allianceSale == nil, allianceInput != PlannerAllianceSaleInput() {
      let result = PlannerAllianceSaleCalculator.calculate(
        plan: labeledPlan,
        input: allianceInput,
        publicContractFeeRate: allianceContractFeeRate(for: allianceInput.deliveryHub)
      )
      labeledPlan.allianceSale = result
      if runtime.plan?.id == labeledPlan.id {
        runtime.plan?.allianceSale = result
      }
    }
    let plan = labeledPlan
    do {
      let encodedSnapshot = try await Task.detached(priority: .utility) {
        try PlannerPersistenceController.encodePlanSnapshot(plan)
      }.value
      try Task.checkCancellation()
      try PlannerPersistenceController.saveActivePlan(
        plan,
        encodedSnapshot: encodedSnapshot,
        input: input,
        activePlans: activePlans,
        in: modelContext
      )
      persistenceError = nil
      return true
    } catch is CancellationError {
      return false
    } catch {
      persistenceError = error.localizedDescription
      return false
    }
  }

  private var plannerPurchaseLocationOptions: [TradingLocationConfiguration] {
    runtime.productionBasis.plannerPurchaseLocations
  }

  /// Why a comparison market has no priced way to the Home Hub: neither a
  /// matching service route nor the own Jump Freighter (owner decision
  /// 29.11.2026); `nil` when it has one.
  private func missingTransportReason(_ option: TradingLocationConfiguration) -> String? {
    let basis = runtime.productionBasis
    guard basis.comparisonPurchaseLocations.contains(where: { $0.id == option.id }),
      basis.logistics.isEnabled, basis.logistics.includeInboundMaterials
    else { return nil }
    if case .unavailable(let warning) = runtime.pricingLogistics().marketRoutePricing(
      marketID: option.id
    ) {
      return warning.message
    }
    return nil
  }

  /// The saved choice among the current options; the Main Hub without a choice.
  private var effectivePurchaseLocationIDs: Set<UUID> {
    let optionIDs = Set(plannerPurchaseLocationOptions.map(\.id))
    if let storedPurchaseLocationIDs {
      return storedPurchaseLocationIDs.intersection(optionIDs)
    }
    return Set(
      [runtime.productionBasis.mainTradingLocationID].compactMap { $0 }
    ).intersection(optionIDs)
  }

  private var purchaseLocationsPanel: some View {
    Panel(title: "Purchase locations") {
      VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
        ForEach(plannerPurchaseLocationOptions) { option in
          HStack(spacing: DesignTokens.spacingSM) {
            Toggle(
              option.location.name,
              isOn: Binding(
                get: { effectivePurchaseLocationIDs.contains(option.id) },
                set: { setPurchaseLocation(option.id, isSelected: $0) }
              )
            )
            .labelsHidden()
            .disabled(runtime.isWorking && !isPlannerCalculationActive)
            EVEEntityText(value: option.location.name, font: .body)
            if let reason = missingTransportReason(option) {
              Button("No transport route") {
                onOpenDataSettings(.logistics)
              }
              .buttonStyle(.link)
              .appFont(.caption)
              .foregroundStyle(DesignTokens.caution)
              .help(reason.localizedUI)
              .accessibilityIdentifier("planner.purchase-location.route.\(option.id)")
            }
            Spacer()
          }
        }
        if effectivePurchaseLocationIDs.isEmpty {
          Label(
            "Select at least one purchase location.",
            systemImage: "exclamationmark.triangle"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
        }
      }
    }
  }

  private func setPurchaseLocation(_ id: UUID, isSelected: Bool) {
    var selection = effectivePurchaseLocationIDs
    if isSelected {
      selection.insert(id)
    } else {
      selection.remove(id)
    }
    storedPurchaseLocationIDs = selection
    do {
      let data = try JSONEncoder().encode(selection.map(\.uuidString).sorted())
      try modelContext.upsertAppSetting(
        key: AppSettingKey.plannerPurchaseLocationsDraft,
        value: String(decoding: data, as: UTF8.self)
      )
      try modelContext.save()
      // Hub opportunities price materials at the same locations from their
      // next scan on (owner decision 29.11.2026).
      runtime.updatePlannerPurchaseLocationIDs(selection)
    } catch {
      modelContext.rollback()
      persistenceError = error.localizedDescription
    }
  }

  private func purchaseLocationText(
    _ material: MaterialRequirement,
    fallback: ProcurementLocation
  ) -> String {
    guard let allocations = material.purchaseAllocations, !allocations.isEmpty
    else { return fallback.name }
    return allocations.map(\.location.name).joined(separator: ", ")
  }

  private func persistTargetMarketDraft(_ market: PlannerTargetMarket?) {
    targetMarketSelection = market
    do {
      if let market {
        try modelContext.upsertAppSetting(
          key: AppSettingKey.plannerTargetMarketDraft,
          value: market.rawValue
        )
      } else {
        let key = AppSettingKey.plannerTargetMarketDraft
        let existing = try modelContext.fetch(
          FetchDescriptor<AppSetting>(predicate: #Predicate { $0.key == key })
        )
        existing.forEach(modelContext.delete)
      }
      try modelContext.save()
    } catch {
      modelContext.rollback()
      persistenceError = error.localizedDescription
    }
  }

  /// The owner's main sale of one product stack. A single-product plan keeps
  /// its plan-wide label and draft in step. The frozen calculation itself
  /// stays unchanged.
  private func chooseSale(
    _ request: ProductionRequestLine,
    _ sale: PlannerProfitabilityScenario
  ) {
    guard let plan = runtime.plan else { return }
    if plan.requests.count == 1 {
      persistTargetMarketDraft(sale.market)
      runtime.plan?.targetMarket = sale.market
    }
    let decision = (plan.productDecisions?[request.id] ?? PlannerProductDecision())
      .choosingMainSale(market: sale.market, scenario: sale.scenario)
    updateProductDecision(request.id, decision)
  }

  /// Adds, changes or removes a portion of a split stack (owner decision
  /// 02.12.2026). Removing the alliance portion keeps the alliance price.
  private func changeSalePortion(
    _ request: ProductionRequestLine,
    _ change: PlannerSalePortionChange
  ) {
    guard let plan = runtime.plan else { return }
    let current = plan.productDecisions?[request.id] ?? PlannerProductDecision()
    let decision: PlannerProductDecision =
      switch change {
      case .add(let portion): current.addingPortion(portion)
      case .update(let portion): current.updatingPortion(portion)
      case .remove(let id): current.removingPortion(id)
      }
    updateProductDecision(request.id, decision)
  }

  /// Applying an alliance price with all units selects the alliance market as
  /// the stack's main sale; fewer units sell that portion to the alliance and
  /// leave the rest to the main sale. Without a price the selected sale stays.
  /// A single-product plan keeps its alliance sale plan-wide.
  private func applyAllianceInput(
    _ request: ProductionRequestLine,
    _ input: PlannerAllianceSaleInput
  ) {
    guard let plan = runtime.plan else { return }
    let current = plan.productDecisions?[request.id] ?? PlannerProductDecision()
    let stackUnits = plan.saleStack(containing: request.id)?.units
    if plan.requests.count == 1 {
      fillAllianceFields(from: input)
      applyAllianceInput()
      guard let result = runtime.plan?.allianceSale else { return }
      var decision = current.applyingAlliance(result, stackUnits: stackUnits)
      // The plan-wide sale stays where the single product keeps it.
      decision.allianceSale = current.allianceSale
      if input.unitPrice != nil {
        let market = decision.targetMarket
        persistTargetMarketDraft(market)
        runtime.plan?.targetMarket = market
      }
      updateProductDecision(request.id, decision)
      return
    }
    let result = PlannerAllianceSaleCalculator.calculate(
      plan: plan,
      input: input,
      publicContractFeeRate: allianceContractFeeRate(for: input.deliveryHub),
      requestID: request.id
    )
    updateProductDecision(request.id, current.applyingAlliance(result, stackUnits: stackUnits))
  }

  /// Stores one product's decision in the plan and in the per-product draft.
  private func updateProductDecision(
    _ requestID: UUID,
    _ decision: PlannerProductDecision
  ) {
    guard var plan = runtime.plan else { return }
    var decisions = plan.productDecisions ?? [:]
    decisions[requestID] = decision
    plan.productDecisions = decisions
    runtime.plan = plan
    var drafts: [String: PlannerProductDecisionDraft] = [:]
    for request in plan.requests {
      guard let stored = decisions[request.id] else { continue }
      drafts[PlannerProductDecisionDraft.key(for: request)] =
        PlannerProductDecisionDraft(
          targetMarket: stored.targetMarket,
          allianceInput: stored.allianceSale?.input,
          saleScenario: stored.saleScenario,
          salePortions: stored.salePortions
        )
    }
    do {
      let data = try JSONEncoder().encode(drafts)
      try modelContext.upsertAppSetting(
        key: AppSettingKey.plannerProductDecisionsDraft,
        value: String(decoding: data, as: UTF8.self)
      )
      try modelContext.save()
    } catch {
      modelContext.rollback()
      persistenceError = error.localizedDescription
    }
    Task { _ = await saveActivePlan(plan) }
  }

  /// Re-applies saved product decisions to a newly calculated plan.
  private func restoredProductDecisions(
    for plan: IndustryPlanSnapshot
  ) -> [UUID: PlannerProductDecision]? {
    guard
      let stored = try? modelContext.appSettingValue(
        for: AppSettingKey.plannerProductDecisionsDraft
      ),
      let drafts = try? JSONDecoder().decode(
        [String: PlannerProductDecisionDraft].self,
        from: Data(stored.utf8)
      )
    else { return nil }
    var decisions: [UUID: PlannerProductDecision] = [:]
    for request in plan.requests {
      guard let draft = drafts[PlannerProductDecisionDraft.key(for: request)]
      else { continue }
      decisions[request.id] = PlannerProductDecision(
        targetMarket: draft.targetMarket,
        allianceSale: draft.allianceInput.map { input in
          PlannerAllianceSaleCalculator.calculate(
            plan: plan,
            input: input,
            publicContractFeeRate: allianceContractFeeRate(for: input.deliveryHub),
            requestID: request.id
          )
        },
        saleScenario: draft.saleScenario,
        salePortions: draft.salePortions
      )
    }
    return decisions.isEmpty ? nil : decisions
  }

  private func fillAllianceFields(from input: PlannerAllianceSaleInput) {
    let locale = AppLocalization.currentLanguage.locale
    allianceUnitPriceText =
      input.unitPrice.map {
        $0.formatted(.number.locale(locale).grouping(.automatic))
      } ?? ""
    allianceAcceptedText =
      input.acceptedQuantity.map {
        $0.formatted(.number.locale(locale).grouping(.automatic))
      } ?? ""
    allianceFeeText =
      input.feeRate.map {
        ($0 * 100).formatted(.number.locale(locale).grouping(.never))
      } ?? ""
    allianceDeliveryHub = input.deliveryHub
  }

  /// Confirmed public-contract fee rate of the alliance delivery hub; the
  /// production location has no trading location and therefore no rate.
  private func allianceContractFeeRate(for hub: PlannerTargetMarket?) -> Double? {
    switch hub {
    case .mainHub: runtime.publicContractFeeRate(for: .main)
    case .homeHub: runtime.publicContractFeeRate(for: .home)
    case .coalitionHub: runtime.publicContractFeeRate(for: .coalition)
    case nil, .allianceMarket: nil
    }
  }

  /// Produced units of the single end product; `nil` for other plans.
  private func allianceProducedQuantity(_ plan: IndustryPlanSnapshot) -> Int64? {
    guard plan.requests.count == 1, let request = plan.requests.first,
      let node = plan.topLevelProductNode(for: request.id),
      node.requiredQuantity > 0
    else { return nil }
    return node.requiredQuantity
  }

  /// Current field values as input; `nil` while a field is invalid.
  private var allianceFieldInput: PlannerAllianceSaleInput? {
    PlannerAllianceInputParser.input(
      unitPrice: allianceUnitPriceText,
      acceptedQuantity: allianceAcceptedText,
      feePercent: allianceFeeText,
      deliveryHub: allianceDeliveryHub,
      producedQuantity: runtime.plan.flatMap(allianceProducedQuantity),
      locale: AppLocalization.currentLanguage.locale
    )
  }

  /// Applies the alliance fields to the draft and the active plan.
  private func applyAllianceInput() {
    guard let input = allianceFieldInput else { return }
    allianceInput = input
    do {
      let data = try JSONEncoder().encode(input)
      try modelContext.upsertAppSetting(
        key: AppSettingKey.plannerAllianceSaleDraft,
        value: String(decoding: data, as: UTF8.self)
      )
      try modelContext.save()
    } catch {
      modelContext.rollback()
      persistenceError = error.localizedDescription
    }
    guard var plan = runtime.plan else { return }
    plan.allianceSale = PlannerAllianceSaleCalculator.calculate(
      plan: plan,
      input: input,
      publicContractFeeRate: allianceContractFeeRate(for: input.deliveryHub)
    )
    runtime.plan = plan
    Task { _ = await saveActivePlan(plan) }
  }

  @ViewBuilder
  private func allianceScenarioCard(
    _ plan: IndustryPlanSnapshot,
    isHistorical: Bool
  ) -> some View {
    // The editable card always calculates from the current fields; only an
    // invalid field falls back to the last applied input.
    let liveInput = isHistorical ? nil : (allianceFieldInput ?? allianceInput)
    let result =
      liveInput.map { input in
        PlannerAllianceSaleCalculator.calculate(
          plan: plan,
          input: input,
          publicContractFeeRate: allianceContractFeeRate(for: input.deliveryHub)
        )
      } ?? plan.allianceSale
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text("Alliance market (manual)")
        .appFont(.subheadline.weight(.semibold))
      if let result {
        HStack(alignment: .top, spacing: DesignTokens.spacingMD) {
          scenarioPreviewMetric(
            label: result.isProvisional ? "Profit (provisional)" : "Profit",
            value: formatISK(result.profit),
            isPrimary: true
          )
          Divider()
          scenarioPreviewMetric(
            label: "ROI",
            value: formatPercent(result.roi),
            isPrimary: false
          )
        }
        if let reason = result.unavailableReason {
          Label(reason.localizedUI, systemImage: "exclamationmark.triangle")
            .appFont(.caption2)
            .foregroundStyle(DesignTokens.caution)
        } else {
          Text(
            AppLocalization.format(
              "%@ of %@ units sold · revenue %@ · fee %@ · delivery %@",
              (result.soldQuantity ?? 0).formatted(),
              (result.producedQuantity ?? 0).formatted(),
              formatISK(result.grossRevenue),
              formatISK(result.fee),
              formatISK(result.deliveryCost)
            )
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
          if let totalCost = result.totalCost, let gross = result.grossRevenue {
            Text(
              AppLocalization.format(
                "%@ revenue − %@ fee − %@ costs (production incl. materials, blueprints, installation and inbound logistics %@ + delivery %@) = %@ profit",
                formatISK(gross),
                formatISK(result.fee),
                formatISK(totalCost),
                formatISK(totalCost - (result.deliveryCost ?? 0)),
                formatISK(result.deliveryCost),
                formatISK(result.profit)
              )
            )
            .appFont(.caption2)
            .foregroundStyle(DesignTokens.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
          }
          if result.feeSource == .publicContract {
            Text(
              AppLocalization.format(
                "Fee: confirmed public-contract fee of %@ for the delivery hub",
                formatPercent(result.appliedFeeRate)
              )
            )
            .appFont(.caption2)
            .foregroundStyle(DesignTokens.textSecondary)
          } else if result.feeIsManualAssumption {
            Text("Fee: 0 % manual assumption")
              .appFont(.caption2)
              .foregroundStyle(DesignTokens.caution)
          }
          if let sold = result.soldQuantity, let produced = result.producedQuantity,
            sold < produced
          {
            Text(
              AppLocalization.format(
                "%@ units remain unsold; their production cost is still included.",
                (produced - sold).formatted()
              )
            )
            .appFont(.caption2)
            .foregroundStyle(DesignTokens.caution)
          }
          if let offer = PlannerAllianceSaleCalculator.offerText(
            for: result,
            formattedUnitPrice: formatISK(result.input.unitPrice),
            formattedTotal: formatISK(result.grossRevenue)
          ) {
            HStack(spacing: DesignTokens.spacingXS) {
              Image(systemName: "doc.on.doc")
                .foregroundStyle(DesignTokens.textSecondary)
              EVEEntityText(
                value: offer,
                font: .caption,
                lineLimit: 2,
                accessibilityIdentifier: "planner.alliance.offer-copy",
                copyAccessibilityLabel: "Copy Slack offer",
                copyAccessibilityHint:
                  "Copies the alliance offer text for Slack to the clipboard."
              )
            }
          }
        }
      } else {
        Text("No alliance sale was entered for this plan.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
    .padding(DesignTokens.spacingMD)
    .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cardRadius))
    .overlay {
      if selectedSale(of: plan)?.market == .allianceMarket {
        RoundedRectangle(cornerRadius: DesignTokens.cardRadius)
          .stroke(DesignTokens.accent, lineWidth: 2)
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("planner.sale.alliance.preview")
  }

  private func recordProduction(_ plan: IndustryPlanSnapshot) {
    do {
      persistDraft()
      let rows = try PlannerPersistenceController.recordProductionOverview(
        plan,
        productionBasis: runtime.productionBasis,
        in: modelContext
      )
      persistenceError = nil
      persistenceMessage =
        AppLocalization.format(
          rows.count == 1
            ? "%lld production row recorded in the Production Overview."
            : "%lld production rows recorded in the Production Overview.",
          Int64(rows.count)
        )
    } catch {
      persistenceMessage = nil
      persistenceError = error.localizedDescription
    }
  }

  private var targetQuantities: [Int64: Int64] {
    Dictionary(
      uniqueKeysWithValues: stockTargets.map {
        ($0.typeID, max(0, $0.targetQuantity))
      }
    )
  }

  private var assetProjectionIdentity: String {
    let characterPart = storedCharacters.map { character -> String in
      let components: [String] = [
        String(character.characterID),
        character.characterName,
        String(character.assetSnapshot?.count ?? 0),
        String(character.corporationID ?? 0),
        String(character.corporationAssetSnapshot?.count ?? 0),
        String(character.lastSyncAt?.timeIntervalSince1970 ?? 0),
      ]
      return components.joined(separator: ":")
    }
    .joined(separator: "|")
    let productionPart = runtime.productionBasis.structures.map {
      "\($0.id.uuidString):\($0.structureID ?? 0)"
    }.sorted().joined(separator: "|")
    return characterPart + "|corp:\(includeCorporationHangars)|production:" + productionPart
  }

  private func prepareAssetWarehouse() async {
    isPreparingAssetWarehouse = true
    defer { isPreparingAssetWarehouse = false }
    var payloads = storedCharacters.compactMap { character in
      character.assetSnapshot.map {
        StoredAssetSnapshotPayload(
          ownerID: character.characterID,
          ownerName: character.characterName,
          ownerKind: .character,
          encodedSnapshot: $0
        )
      }
    }
    if includeCorporationHangars {
      payloads.append(
        contentsOf: storedCharacters.compactMap { character in
          guard let corporationID = character.corporationID,
            let encodedSnapshot = character.corporationAssetSnapshot
          else { return nil }
          return StoredAssetSnapshotPayload(
            ownerID: corporationID,
            ownerName: character.corporationName
              ?? "Unknown corporation".localizedUI,
            ownerKind: .corporation,
            encodedSnapshot: encodedSnapshot
          )
        })
    }
    let prepared = await runtime.prepareAssetWarehouse(
      identity: assetProjectionIdentity,
      payloads: payloads
    )
    guard !Task.isCancelled else { return }
    let productionWarehouse = await runtime.prepareProductionWarehouse(
      from: prepared
    )
    guard !Task.isCancelled else { return }
    assetWarehouse = productionWarehouse.warehouse
    warehouseFactualQuantities = productionWarehouse.factualQuantities
    consolidation.updateESIStock(assetWarehouse.availability(targetQuantities: targetQuantities).allocatableQuantities, known: !assetWarehouse.snapshotIDs.isEmpty && assetWarehouse.stockRelevantSourceStates.allSatisfy { $0 == .fresh })
  }
}

private struct PlannerManufacturingProductAdder: View {
  let runtime: RuntimeState
  /// A build link click from another area (owner rule 09.11.2026); the
  /// adder consumes it once, so a later step change does not reapply it.
  @Binding var preselection: PlannerAdderPreselection?
  let onAppend: (String) -> Void

  @State private var query = ""
  @State private var results: [ManufacturingProductSearchResult] = []
  @State private var selection: ManufacturingProductSearchResult?
  /// Empty after a build link click: the user enters the runs.
  @State private var runs: Int? = 1
  @State private var materialEfficiency = 10
  @State private var timeEfficiency = 20
  /// Reactions use no ME/TE, so both fields are locked for them.
  @State private var efficiencyLocked = false
  @State private var preselectionMessage: String?
  @State private var preselectionFailed = false
  @FocusState private var isRunsFocused: Bool
  @State private var isSearching = false
  @State private var isShowingResults = false
  @State private var searchMessage: String?
  @State private var feedbackMessage: String?
  @State private var searchTask: Task<Void, Never>?

  var body: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text("Add producible item")
        .appFont(.headline)
      Text(
        "Search starts after 3 characters and shows only complete published manufacturing products from the active SDE. The hammer beside an item name elsewhere in the app also preselects reaction products here."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      TextField("Search producible item (3+ characters)", text: $query)
        .textFieldStyle(.roundedBorder)
        .onChange(of: query) { _, value in
          scheduleSearch(value)
        }
        .popover(isPresented: $isShowingResults, arrowEdge: .bottom) {
          searchResults
        }

      if let selection {
        HStack(spacing: DesignTokens.spacingSM) {
          Label("Selected item", systemImage: "checkmark.circle.fill")
            .foregroundStyle(DesignTokens.positive)
          EVEItemText(value: selection.name, typeID: selection.id)
          Spacer()
          Text(
            AppLocalization.format(
              "%lld units per run",
              selection.outputPerRun
            )
          )
          .appFont(.callout.monospacedDigit())
          .foregroundStyle(DesignTokens.textSecondary)
        }
      } else {
        Label(
          query.trimmingCharacters(in: .whitespacesAndNewlines).count < 3
            ? "Enter at least 3 letters"
            : "Select an exact manufacturing product from the results",
          systemImage: "magnifyingglass"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      }

      HStack(alignment: .bottom, spacing: DesignTokens.spacingMD) {
        runsField
        plannerNumberField(
          "ME",
          value: $materialEfficiency,
          range: materialEfficiencyRange
        )
        .disabled(efficiencyLocked)
        plannerNumberField(
          "TE",
          value: $timeEfficiency,
          range: 0...20
        )
        .disabled(efficiencyLocked)
        Spacer()
        Button("Add to end of planner input") {
          appendSelection()
        }
        .buttonStyle(.borderedProminent)
        .disabled(!canAppend)
        .accessibilityIdentifier("planner.product-adder.append")
      }

      if selection != nil, efficiencyLocked {
        Label("Reactions use no ME or TE.", systemImage: "info.circle")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }

      if let feedbackMessage {
        Label(feedbackMessage.localizedUI, systemImage: "checkmark.circle.fill")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.positive)
      } else if let preselectionMessage {
        Label(
          preselectionMessage,
          systemImage: preselectionFailed
            ? "exclamationmark.triangle.fill" : "hammer"
        )
        .appFont(.caption)
        .foregroundStyle(
          preselectionFailed ? DesignTokens.caution : DesignTokens.textSecondary
        )
        .accessibilityIdentifier("planner.product-adder.preselection")
      } else if selection != nil, !canAppend {
        Label(
          "Runs, ME or TE are outside the supported planner range.",
          systemImage: "exclamationmark.triangle.fill"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }
    }
    .onAppear {
      applyPreselectionIfNeeded()
    }
    .onChange(of: preselection?.id) {
      applyPreselectionIfNeeded()
    }
    .onDisappear {
      searchTask?.cancel()
    }
  }

  private var runsField: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text("Runs")
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      TextField("Runs", value: $runs, format: .number.grouping(.never))
        .textFieldStyle(.roundedBorder)
        .multilineTextAlignment(.trailing)
        .frame(width: 96)
        .focused($isRunsFocused)
        .accessibilityIdentifier("planner.product-adder.runs")
        .onChange(of: runs) { _, updated in
          if let updated {
            preselectionMessage = nil
            if !(1...1_000_000_000).contains(updated) {
              feedbackMessage = nil
            }
          }
        }
    }
  }

  /// Takes over a build link click: product, ME/TE preset and an empty runs
  /// field with focus. Input and calculated plan stay untouched until the
  /// user adds the line.
  private func applyPreselectionIfNeeded() {
    guard let preselection else { return }
    self.preselection = nil
    feedbackMessage = nil
    switch preselection.outcome {
    case .target(let target):
      apply(
        target.product,
        defaults: PlannerProductAdderSelectionDefaults.buildLink(target)
      )
      preselectionFailed = false
      preselectionMessage = AppLocalization.format(
        "Selected %@ for adding. Enter the runs, then add it to the end of the planner input.",
        target.product.name
      )
      Task { @MainActor in
        isRunsFocused = true
      }
    case .notBuildable:
      selection = nil
      preselectionFailed = true
      preselectionMessage = AppLocalization.text(
        "The active SDE offers no Planner production for this item."
      )
    case .unavailable:
      selection = nil
      preselectionFailed = true
      preselectionMessage = AppLocalization.text(
        "The item could not be loaded from the active SDE."
      )
    }
  }

  private func plannerNumberField(
    _ title: LocalizedStringKey,
    value: Binding<Int>,
    range: ClosedRange<Int>
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text(title)
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      TextField(title, value: value, format: .number.grouping(.never))
        .textFieldStyle(.roundedBorder)
        .multilineTextAlignment(.trailing)
        .frame(width: 96)
        .onChange(of: value.wrappedValue) { _, updated in
          if !range.contains(updated) {
            feedbackMessage = nil
          }
        }
    }
  }

  @ViewBuilder
  private var searchResults: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      if isSearching {
        ProgressView("Searching producible items…")
      } else if let searchMessage {
        Label(searchMessage.localizedUI, systemImage: "info.circle")
          .foregroundStyle(DesignTokens.textSecondary)
      } else {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(results) { item in
              HStack(spacing: DesignTokens.spacingMD) {
                // A search result: its row exists to be selected.
                EVEItemText(
                  value: item.name,
                  typeID: item.id,
                  showsMarketStockHistory: false,
                  showsPlannerBuild: false
                )
                Spacer()
                Text(
                  AppLocalization.format(
                    "%lld units per run",
                    item.outputPerRun
                  )
                )
                .appFont(.caption.monospacedDigit())
                .foregroundStyle(DesignTokens.textSecondary)
                Button("Select") {
                  select(item)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(
                  AppLocalization.format("Select %@", item.name)
                )
              }
              .padding(.vertical, DesignTokens.spacingSM)
              if item.id != results.last?.id {
                Divider()
              }
            }
          }
        }
      }
    }
    .padding(DesignTokens.spacingMD)
    .frame(width: 680, height: 480, alignment: .topLeading)
  }

  private var canAppend: Bool {
    guard let selection, let runs else { return false }
    return (1...1_000_000_000).contains(runs)
      && materialEfficiencyRange.contains(materialEfficiency)
      && (0...20).contains(timeEfficiency)
      && (try? ProductionInputFormatter.manufacturingLine(
        productName: selection.name,
        runs: runs,
        outputPerRun: selection.outputPerRun,
        materialEfficiency: materialEfficiency,
        timeEfficiency: timeEfficiency
      )) != nil
  }

  private var materialEfficiencyRange: ClosedRange<Int> {
    0...10
  }

  private func scheduleSearch(_ value: String) {
    searchTask?.cancel()
    results = []
    searchMessage = nil
    feedbackMessage = nil
    let accepted = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard accepted.count >= 3 else {
      isSearching = false
      isShowingResults = false
      return
    }
    isSearching = true
    isShowingResults = true
    searchTask = Task {
      do {
        try await Task.sleep(for: .milliseconds(220))
        let found = try await runtime.searchPlannerManufacturingProducts(
          matching: accepted
        )
        try Task.checkCancellation()
        results = found
        isSearching = false
        searchMessage = found.isEmpty ? "No matching producible items." : nil
      } catch is CancellationError {
        return
      } catch {
        isSearching = false
        searchMessage = "Producible-item search is currently unavailable."
      }
    }
  }

  private func select(_ item: ManufacturingProductSearchResult) {
    apply(
      item,
      defaults: PlannerProductAdderSelectionDefaults.manualSearch(
        item,
        currentRuns: runs
      )
    )
    preselectionMessage = nil
    preselectionFailed = false
  }

  /// One preset for manual search and build link (owner decision
  /// 09.11.2026).
  private func apply(
    _ item: ManufacturingProductSearchResult,
    defaults: PlannerProductAdderSelectionDefaults
  ) {
    selection = item
    runs = defaults.runs
    materialEfficiency = defaults.materialEfficiency
    timeEfficiency = defaults.timeEfficiency
    efficiencyLocked = defaults.efficiencyLocked
    searchTask?.cancel()
    query = ""
    results = []
    searchMessage = nil
    feedbackMessage = nil
    isShowingResults = false
  }

  private func appendSelection() {
    guard let selection, let runs,
      let line = try? ProductionInputFormatter.manufacturingLine(
        productName: selection.name,
        runs: runs,
        outputPerRun: selection.outputPerRun,
        materialEfficiency: materialEfficiency,
        timeEfficiency: timeEfficiency
      )
    else { return }
    onAppend(line)
    feedbackMessage = AppLocalization.format(
      "Added %@ with %lld runs to the end of the planner input.",
      selection.name,
      Int64(runs)
    )
    self.selection = nil
    query = ""
    self.runs = 1
    efficiencyLocked = false
    preselectionMessage = nil
  }
}

enum PlannerDisclosureStorage {
  static func contains(_ id: String, in encodedIDs: String) -> Bool {
    decoded(encodedIDs).contains(id)
  }

  static func updating(
    _ encodedIDs: String,
    id: String,
    isExpanded: Bool
  ) -> String {
    var ids = decoded(encodedIDs)
    if isExpanded {
      ids.insert(id)
    } else {
      ids.remove(id)
    }
    guard
      let data = try? JSONEncoder().encode(ids.sorted()),
      let encoded = String(data: data, encoding: .utf8)
    else {
      return encodedIDs
    }
    return encoded
  }

  private static func decoded(_ encodedIDs: String) -> Set<String> {
    guard let data = encodedIDs.data(using: .utf8),
      let ids = try? JSONDecoder().decode([String].self, from: data)
    else {
      return []
    }
    return Set(ids)
  }
}

private struct ExplainedPlannerMetricRow: View {
  let label: String
  let value: String
  let explanation: String
  let highlightsValue: Bool

  @State private var isExplanationPresented = false

  var body: some View {
    let localizedLabel = AppLocalization.text(label)
    Button {
      isExplanationPresented.toggle()
    } label: {
      VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
        HStack(spacing: DesignTokens.spacingXS) {
          Text(LocalizedStringKey(label))
          Image(systemName: "info.circle")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.information)
            .accessibilityHidden(true)
          Spacer(minLength: DesignTokens.spacingSM)
        }
        Text(value)
          .appFont(.body.monospacedDigit())
          .foregroundStyle(
            highlightsValue
              ? DesignTokens.highlight : DesignTokens.textPrimary
          )
          .lineLimit(1)
          .fixedSize(horizontal: true, vertical: false)
          .frame(maxWidth: .infinity, alignment: .trailing)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .contentShape(Rectangle())
    .help(
      AppLocalization.format(
        "Click for an explanation of %@.",
        localizedLabel
      )
    )
    .popover(
      isPresented: $isExplanationPresented,
      attachmentAnchor: .rect(.bounds),
      arrowEdge: .bottom
    ) {
      VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
        HStack {
          Text(LocalizedStringKey(label))
            .appFont(.headline)
          Spacer()
          Button {
            isExplanationPresented = false
          } label: {
            Image(systemName: "xmark")
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Close explanation")
        }
        Text(explanation)
          .foregroundStyle(DesignTokens.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
          .textSelection(.enabled)
      }
      .padding(DesignTokens.spacingMD)
      .frame(width: 460)
    }
    .accessibilityLabel("\(localizedLabel), \(value)")
    .accessibilityHint(
      AppLocalization.text("Shows an explanation of this value.")
    )
  }
}

private enum PlannerMaterialSortColumn: Hashable {
  case item
  case required
  case produced
  case activity
}

private enum ShoppingListSortColumn: Hashable {
  case item
  case quantity
  case unitPrice
  case total
  case coverage
}

private enum ReplenishmentSortColumn: Hashable {
  case item
  case quantity
  case unitPrice
  case value
}

private struct PlannerMaterialSection: Identifiable {
  var id: String { name }
  let name: String
  let materials: [MaterialRequirement]
}

private struct PlannerBlueprintStep: Identifiable {
  var id: Int64 { blueprint.blueprintTypeID }
  let node: ManufacturingProductionTreeNode
  let blueprint: ProductionTreeBlueprintAssessment
}

private struct PlannerBlueprintGroup: Identifiable {
  let id: String
  let title: String
  let sortOrder: Int
  let steps: [PlannerBlueprintStep]
}

private enum PlannerBlueprintEfficiencyField {
  case material
  case time
}

private struct PlannerWarehouseReplenishmentGroup: Identifiable {
  var id: String { location.id }
  let location: ProcurementLocation
  let materials: [MaterialRequirement]
}

private struct PlannerShoppingListGroup: Identifiable {
  var id: String { location.id }
  let location: ProcurementLocation
  let shoppingList: EVEShoppingList
  let export: EVEMultibuyExport
}

struct ReactionsView: View {
  @Binding var initialNegativeFilter: Bool
  @Environment(RuntimeState.self) private var runtime
  @Query private var characters: [StoredCharacter]
  @AppStorage("reactions.analysis-runs", store: AppDefaults.store)
  private var runs = 100
  @AppStorage("reactions.market-hub-id", store: AppDefaults.store)
  private var marketHubID = ""
  @State private var searchText = ""
  @State private var valueFilter = ReactionValueFilter.all
  @State private var selectedGroup = ReactionGroupFilter.all
  @State private var sortOrder = ReactionAnalysisSortOrder.valueCreationDescending
  @State private var expandedReactionIDs = Set<Int64>()
  @State private var supplyVariantSelection: [Int64: ReactionSupplyVariantKind] = [:]
  @State private var analysisTask: Task<Void, Never>?

  init(initialNegativeFilter: Binding<Bool> = .constant(false)) {
    _initialNegativeFilter = initialNegativeFilter
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: DesignTokens.spacingLG) {
        VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
          Text("Reaction profitability")
            .appFont(.largeTitle.bold())
            .nexusPageTitle()
          Text(
            "Compares every complete published SDE reaction against live order depth at the selected trade hub. Inputs are bought from sell orders; outputs are valued both as a replacement purchase and as an immediate sale to buy orders."
          )
          .foregroundStyle(DesignTokens.textSecondary)
        }

        controls

        if runtime.isAnalyzingReactions {
          Panel(title: "Market analysis") {
            HStack(spacing: DesignTokens.spacingMD) {
              ProgressView()
              VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
                Text("Analyzing all reactions…")
                  .appFont(.headline)
                Text(
                  "The app is loading every required input and output order book. The previous complete result remains visible while prices refresh."
                )
                .appFont(.caption)
                .foregroundStyle(DesignTokens.textSecondary)
              }
            }
          }
        }

        if let error = runtime.reactionAnalysisError {
          Panel(title: "Analysis unavailable") {
            Label(error, systemImage: "exclamationmark.triangle.fill")
              .foregroundStyle(DesignTokens.negative)
            Button("Try again") { startAnalysis() }
              .buttonStyle(.borderedProminent)
          }
        }

        if let snapshot = runtime.reactionAnalysis {
          basisPanel(snapshot)
          summary(snapshot)
          results(snapshot)
        } else if !runtime.isAnalyzingReactions,
          runtime.reactionAnalysisError == nil
        {
          Panel(title: "No analysis yet") {
            Text(
              "Start the analysis to evaluate all reactions from the active SDE catalog."
            )
            .foregroundStyle(DesignTokens.textSecondary)
          }
        }
      }
      .padding(DesignTokens.spacingLG)
      .frame(maxWidth: 1_500, alignment: .leading)
      // Centred column; the scroll view itself fills the detail column so
      // the grid and the scroller reach the window edges (owner 29.11.2026).
      .frame(maxWidth: .infinity, alignment: .top)
    }
    .searchable(text: $searchText, prompt: "Search reactions or materials")
    .onAppear {
      if initialNegativeFilter {
        valueFilter = .negative
        initialNegativeFilter = false
      }
    }
    .task(id: runtime.marketAnalysisContextIdentity + String(runtime.isPlannerConfigurationReady)) {
      guard runtime.isPlannerConfigurationReady else { return }
      runs = sanitizedRuns
      await runtime.analyzeReactions(
        runs: sanitizedRuns,
        marketHub: selectedMarketHub,
        authorizations: authorizationSnapshots,
        clientID: clientID
      )
    }
    .onDisappear {
      analysisTask?.cancel()
    }
  }

  private var controls: some View {
    Panel(title: "Calculation settings") {
      HStack(alignment: .bottom, spacing: DesignTokens.spacingMD) {
        VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
          Text("Trade hub")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
          Picker("Trade hub", selection: $marketHubID) {
            ForEach(runtime.productionBasis.marketHubSnapshots) { hub in
              Text(hub.location.name).tag(hub.id.uuidString)
            }
          }
          .labelsHidden()
          .frame(minWidth: 330)
          .accessibilityIdentifier("reactions.market-hub")
        }
        VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
          Text("Runs")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
          HStack(spacing: DesignTokens.spacingSM) {
            TextField("Runs", value: $runs, format: .number)
              .frame(width: 110)
              .textFieldStyle(.roundedBorder)
              .accessibilityIdentifier("reactions.runs")
            Stepper("", value: $runs, in: 1...maximumSelectableRuns)
              .labelsHidden()
          }
        }
        Button {
          startAnalysis()
        } label: {
          Label("Analyze all reactions", systemImage: "arrow.clockwise")
        }
        .buttonStyle(.borderedProminent)
        .disabled(runtime.isAnalyzingReactions)
        .accessibilityIdentifier("reactions.analyze")
        Spacer()
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(
          "100 runs are preconfigured. CCP does not define one global reaction-run maximum: the 30-day job limit is calculated per formula from its SDE duration and the current time basis. If one run already exceeds 30 days, that single run remains allowed."
        )
        HStack(spacing: 3) {
          Text("Current analysis range")
          Text(verbatim: "1–\(maximumSelectableRuns.formatted())")
          Text("runs")
          Text(
            "The per-formula job limit and required job count are shown in every result."
          )
        }
      }
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)

      if let snapshot = runtime.reactionAnalysis,
        snapshot.runs != sanitizedRuns
          || snapshot.marketLocation.id != selectedMarketHub.location.id
      {
        Label(
          "Settings changed. Analyze again to replace the displayed snapshot.",
          systemImage: "arrow.triangle.2.circlepath"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }
    }
  }

  private func basisPanel(_ snapshot: ReactionAnalysisSnapshot) -> some View {
    Panel(title: "Calculation basis") {
      HStack(alignment: .firstTextBaseline) {
        Label(
          snapshot.basis == .configuredFacility
            ? "Configured reaction facility"
            : "SDE material baseline",
          systemImage:
            snapshot.basis == .configuredFacility
            ? "building.2.fill" : "doc.text.magnifyingglass"
        )
        .appFont(.headline)
        Spacer()
        if snapshot.basis == .configuredFacility {
          Text(verbatim: snapshot.basisName)
            .foregroundStyle(DesignTokens.highlight)
        }
      }
      if snapshot.basis == .configuredFacility {
        Text(
          "Material multipliers, reaction time, system cost index, facility tax, SCC surcharge and clone surcharge are included from the verified Profile configuration."
        )
      } else {
        Text(
          "Value creation and make-or-buy use unmodified SDE material quantities only. Installation, structure, rig and clone costs are unavailable and are not treated as zero. Configure a valid reaction refinery and system in Profile for a complete facility comparison."
        )
      }
      Text(
        "Positive value creation means the produced output's direct-purchase total, including transport to the reaction facility, costs more than the cheapest evaluated supply, including transport of its bought materials. The cheapest supply can buy intermediates or build them from raw materials. The immediate-sale spread is shown separately and uses current buy orders before character-specific sales tax and outbound logistics."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      ForEach(snapshot.warnings) { warning in
        Label(
          localizedWarning(warning),
          systemImage: warning.severity == .blocking
            ? "xmark.octagon.fill" : "exclamationmark.triangle.fill"
        )
        .appFont(.caption)
        .foregroundStyle(
          warning.severity == .blocking
            ? DesignTokens.negative : DesignTokens.caution
        )
      }
      Divider()
      HStack {
        Text("Market")
        EVEEntityText(value: snapshot.marketLocation.name)
        Text("•")
        Text(
          AppLocalization.format(
            "Updated %@",
            snapshot.marketSource.capturedAt.formatted(
              date: .abbreviated,
              time: .shortened
            )
          )
        )
      }
      .appFont(.caption.monospacedDigit())
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func summary(_ snapshot: ReactionAnalysisSnapshot) -> some View {
    let rows = snapshot.rows
    let positive = rows.filter { $0.valueStatus == .positive }.count
    let negative = rows.filter { $0.valueStatus == .negative }.count
    let unavailable = rows.filter { $0.valueStatus == .unavailable }.count
    let cheaperToMake = rows.filter { $0.makeIsCheaperThanBuy == true }.count
    return LazyVGrid(
      columns: [GridItem(.adaptive(minimum: 180, maximum: 280))],
      alignment: .leading,
      spacing: DesignTokens.spacingMD
    ) {
      summaryCard("All reactions", rows.count, DesignTokens.information)
      summaryCard("Positive value", positive, DesignTokens.positive)
      summaryCard("Negative value", negative, DesignTokens.negative)
      summaryCard("Cheaper to make", cheaperToMake, DesignTokens.highlight)
      if unavailable > 0 {
        summaryCard("Price unavailable", unavailable, DesignTokens.caution)
      }
    }
  }

  private func summaryCard(
    _ title: String,
    _ value: Int,
    _ color: Color
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text(LocalizedStringKey(title))
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      Text(value.formatted())
        .appFont(.title2.bold().monospacedDigit())
        .foregroundStyle(color)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(DesignTokens.spacingMD)
    .nexusPanelSurface(.flat)
  }

  private func results(_ snapshot: ReactionAnalysisSnapshot) -> some View {
    let rows = filteredRows(snapshot.rows)
    return Panel(title: "All reaction results") {
      HStack(spacing: DesignTokens.spacingMD) {
        Picker("Value", selection: $valueFilter) {
          ForEach(ReactionValueFilter.allCases) { filter in
            Text(filter.title).tag(filter)
          }
        }
        .frame(width: 180)
        Picker("Reaction type", selection: $selectedGroup) {
          Text("All reaction types").tag(ReactionGroupFilter.all)
          ForEach(groupNames(snapshot.rows), id: \.self) { group in
            Text(group).tag(ReactionGroupFilter.named(group))
          }
        }
        .frame(minWidth: 260)
        Picker("Sort", selection: $sortOrder) {
          ForEach(ReactionAnalysisSortOrder.allCases, id: \.self) { order in
            Text(order.title).tag(order)
          }
        }
        .frame(width: 220)
        Spacer()
        Text("\(rows.count) / \(snapshot.rows.count)")
          .appFont(.caption.monospacedDigit())
          .foregroundStyle(DesignTokens.textSecondary)
      }
      if rows.isEmpty {
        Text("No reactions match the current filters.")
          .foregroundStyle(DesignTokens.textSecondary)
          .padding(.vertical, DesignTokens.spacingLG)
      } else {
        LazyVStack(spacing: DesignTokens.spacingSM) {
          ForEach(rows) { row in
            reactionRow(row)
          }
        }
      }
    }
  }

  private func reactionRow(_ row: ReactionAnalysisRow) -> some View {
    FullWidthDisclosure(isExpanded: reactionExpansionBinding(row.id)) {
      HStack(spacing: DesignTokens.spacingMD) {
        EVEItemIcon(typeID: row.productTypeID)
        VStack(alignment: .leading, spacing: 2) {
          EVEEntityLabel(value: row.productName)
          Text(row.groupName)
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
        }
        Spacer()
        VStack(alignment: .trailing, spacing: 2) {
          Text("Value creation")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
          Text(formatSignedISK(row.valueCreation))
            .appFont(.body.bold().monospacedDigit())
            .foregroundStyle(statusColor(row.valueStatus))
        }
        .frame(minWidth: 145, alignment: .trailing)
        VStack(alignment: .trailing, spacing: 2) {
          Text("Value margin")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
          Text(formatPercent(row.valueCreationMargin))
            .appFont(.body.bold().monospacedDigit())
            .foregroundStyle(statusColor(row.valueStatus))
        }
        .frame(minWidth: 105, alignment: .trailing)
        VStack(alignment: .trailing, spacing: 2) {
          Text("Make or buy")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
          Text(makeOrBuyLabel(row))
            .appFont(.body.weight(.semibold))
            .foregroundStyle(
              row.makeIsCheaperThanBuy == nil
                ? DesignTokens.textDisabled
                : row.makeIsCheaperThanBuy == true
                  ? DesignTokens.positive : DesignTokens.negative
            )
        }
        .frame(minWidth: 130, alignment: .trailing)
      }
      .padding(DesignTokens.spacingMD)
    } content: {
      VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 180, maximum: 280))],
          alignment: .leading,
          spacing: DesignTokens.spacingSM
        ) {
          reactionMetric("Input purchase", row.materialCost)
          reactionMetric("Input logistics", row.inputLogisticsCost)
          reactionMetric("Installation", row.installationCost)
          reactionMetric("Evaluated reaction cost", row.evaluatedCost)
          reactionMetric("Buy produced output", row.outputBuyCost)
          reactionMetric(
            "Direct-purchase logistics",
            row.outputPurchaseLogisticsCost
          )
          reactionMetric(
            "Direct-purchase total",
            row.outputPurchaseTotalCost
          )
          reactionMetric("Immediate-sale revenue", row.immediateSaleRevenue)
          reactionMetric("Immediate-sale spread", row.immediateSaleSpread)
          reactionMetric("Make-or-buy savings", row.makeOrBuySavings)
          reactionMetric("Value creation", row.valueCreation)
          reactionMetricPercent("Value margin", row.valueCreationMargin)
        }
        Divider()
        HStack(alignment: .top, spacing: DesignTokens.spacingLG) {
          materialList("Direct inputs at market price", row.inputs)
          materialList("Outputs", row.outputs)
        }
        if let comparison = row.supplyChain {
          Divider()
          supplyChainSection(row, comparison)
        }
        HStack {
          Label("\(row.runs.formatted()) runs", systemImage: "repeat")
          Label(formatDuration(row.durationSeconds), systemImage: "clock")
          Label(
            "Max. \(row.maximumRunsPerJob.formatted()) runs per job",
            systemImage: "calendar.badge.clock"
          )
          if row.requiredJobCount > 1 {
            Label(
              "\(row.requiredJobCount.formatted()) jobs required",
              systemImage: "square.stack.3d.up"
            )
          }
        }
        .appFont(.caption.monospacedDigit())
        .foregroundStyle(DesignTokens.textSecondary)
        if !row.warnings.isEmpty {
          Divider()
          ForEach(row.warnings) { warning in
            Label(
              localizedWarning(warning),
              systemImage: "exclamationmark.triangle"
            )
            .appFont(.caption)
            .foregroundStyle(
              warning.severity == .blocking
                ? DesignTokens.negative : DesignTokens.caution
            )
          }
        }
      }
      .padding(.horizontal, DesignTokens.spacingMD)
      .padding(.bottom, DesignTokens.spacingMD)
    }
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cardRadius))
    .overlay {
      RoundedRectangle(cornerRadius: DesignTokens.cardRadius)
        .stroke(DesignTokens.border)
    }
    .overlay(alignment: .topLeading) {
      // The disclosure owns the row click, so copy target, stock history and
      // build link all sit above the drawn name instead of inside the label.
      HStack(spacing: DesignTokens.spacingXS) {
        EVEEntityText(
          value: row.productName,
          showsTransparentLabel: true,
          accessibilityIdentifier: "reactions.copy-name.\(row.id)"
        )
        MarketStockHistoryButton(typeID: row.productTypeID, name: row.productName)
        PlannerBuildButton(typeID: row.productTypeID, name: row.productName)
      }
      .padding(.horizontal, 2)
      .padding(.vertical, 1)
      .padding(
        .leading,
        DesignTokens.spacingMD + 22 + DesignTokens.spacingMD - 2
      )
      .padding(.top, DesignTokens.spacingMD - 1)
    }
  }

  private func supplyChainSection(
    _ row: ReactionAnalysisRow,
    _ comparison: ReactionSupplyChainComparison
  ) -> some View {
    let selection = supplyVariantSelection[row.id] ?? .cheapest
    return VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
      Text("Cost analysis down to raw materials").appFont(.headline)
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: 200, maximum: 320))],
        alignment: .leading,
        spacing: DesignTokens.spacingSM
      ) {
        supplyCard(
          "Direct purchase",
          total: comparison.directPurchaseTotal,
          savings: nil,
          isBest: isDirectPurchaseBest(comparison)
        )
        supplyCard(comparison, comparison.intermediatesBought, isBest: false)
        supplyCard(comparison, comparison.fullChain, isBest: false)
        if let cheapest = comparison.cheapest {
          supplyCard(
            comparison,
            cheapest,
            isBest: !isDirectPurchaseBest(comparison)
          )
        } else {
          supplyCard(
            supplyVariantTitle(.cheapest),
            total: nil,
            savings: nil,
            isBest: false
          )
        }
      }
      Picker(
        "Show variant",
        selection: Binding(
          get: { supplyVariantSelection[row.id] ?? .cheapest },
          set: { supplyVariantSelection[row.id] = $0 }
        )
      ) {
        ForEach(ReactionSupplyVariantKind.allCases, id: \.self) { kind in
          Text(supplyVariantTitle(kind)).tag(kind)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      if let variant = comparison.variant(selection) {
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 180, maximum: 280))],
          alignment: .leading,
          spacing: DesignTokens.spacingSM
        ) {
          reactionMetric("Bought materials", variant.materialCost)
          reactionMetric("Material transport", variant.logisticsCost)
          reactionMetric("All installation costs", variant.installationCost)
          reactionMetric("Total costs", variant.totalCost)
        }
        HStack(alignment: .top, spacing: DesignTokens.spacingLG) {
          supplyTree(variant)
          materialList("Shopping list", variant.purchases)
        }
      } else {
        Text("No complete supply can be calculated for this reaction.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
      Text(
        "Built quantities are rounded up to whole runs per node, without job splits or credit for surplus output. The shopping list is priced in total against the order book, so node costs can add up to less than the bought materials. Duration and job limits above apply to the final reaction only."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private func isDirectPurchaseBest(
    _ comparison: ReactionSupplyChainComparison
  ) -> Bool {
    guard let direct = comparison.directPurchaseTotal else { return false }
    guard let total = comparison.cheapest?.totalCost else { return true }
    return direct <= total
  }

  private func supplyVariantTitle(
    _ kind: ReactionSupplyVariantKind
  ) -> LocalizedStringKey {
    switch kind {
    case .intermediatesBought: "Buy intermediates"
    case .fullChain: "From raw materials"
    case .cheapest: "Cheapest variant"
    }
  }

  private func supplyCard(
    _ comparison: ReactionSupplyChainComparison,
    _ variant: ReactionSupplyVariant,
    isBest: Bool
  ) -> some View {
    supplyCard(
      supplyVariantTitle(variant.kind),
      total: variant.totalCost,
      savings: comparison.savingsAgainstDirectPurchase(variant),
      isBest: isBest
    )
  }

  private func supplyCard(
    _ title: LocalizedStringKey,
    total: Double?,
    savings: Double?,
    isBest: Bool
  ) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 4) {
        Text(title)
        if isBest {
          Image(systemName: "checkmark.seal.fill")
            .foregroundStyle(DesignTokens.positive)
            .accessibilityLabel(Text("Cheapest option"))
        }
      }
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      Text(formatISK(total))
        .appFont(.body.bold().monospacedDigit())
        .foregroundStyle(DesignTokens.highlight)
      if let savings {
        HStack(spacing: 3) {
          Text(formatSignedISK(savings))
          Text("vs. direct purchase")
        }
        .appFont(.caption.monospacedDigit())
        .foregroundStyle(
          savings >= 0 ? DesignTokens.positive : DesignTokens.negative
        )
      }
    }
  }

  private func supplyTree(_ variant: ReactionSupplyVariant) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text("Supply chain").appFont(.headline)
      ForEach(variant.treeLines) { line in
        HStack {
          VStack(alignment: .leading, spacing: 1) {
            EVEItemText(value: line.node.name, typeID: line.node.typeID)
            HStack(spacing: 3) {
              Text(line.node.quantity.formatted())
              Text("units")
              Text("•")
              Text(line.node.isBuilt ? "Make" : "Buy")
            }
            .appFont(.caption.monospacedDigit())
            .foregroundStyle(DesignTokens.textSecondary)
          }
          .padding(.leading, CGFloat(line.depth) * DesignTokens.spacingMD)
          Spacer()
          Text(formatISK(line.node.cost))
            .appFont(.body.monospacedDigit())
            .foregroundStyle(DesignTokens.highlight)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func reactionMetric(_ title: String, _ value: Double?) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(LocalizedStringKey(title))
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      Text(formatISK(value))
        .appFont(.body.monospacedDigit())
        .foregroundStyle(DesignTokens.highlight)
    }
  }

  private func reactionMetricPercent(
    _ title: String,
    _ value: Double?
  ) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(LocalizedStringKey(title))
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      Text(value?.formatted(.percent.precision(.fractionLength(1))) ?? "—")
        .appFont(.body.monospacedDigit())
        .foregroundStyle(DesignTokens.highlight)
    }
  }

  private func materialList(
    _ title: String,
    _ materials: [ReactionMaterialValuation]
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text(LocalizedStringKey(title)).appFont(.headline)
      ForEach(materials) { material in
        HStack {
          VStack(alignment: .leading, spacing: 1) {
            EVEItemText(value: material.name, typeID: material.typeID)
            HStack(spacing: 3) {
              Text(material.quantity.formatted())
              Text("units")
            }
            .appFont(.caption.monospacedDigit())
            .foregroundStyle(DesignTokens.textSecondary)
          }
          Spacer()
          Text(formatISK(material.quote.total))
            .appFont(.body.monospacedDigit())
            .foregroundStyle(DesignTokens.highlight)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func filteredRows(
    _ rows: [ReactionAnalysisRow]
  ) -> [ReactionAnalysisRow] {
    let needle = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    let filtered = rows.filter { row in
      let matchesSearch =
        needle.isEmpty
        || row.productName.localizedCaseInsensitiveContains(needle)
        || row.groupName.localizedCaseInsensitiveContains(needle)
        || row.inputs.contains {
          $0.name.localizedCaseInsensitiveContains(needle)
        }
        || row.outputs.contains {
          $0.name.localizedCaseInsensitiveContains(needle)
        }
      let matchesValue = valueFilter.matches(row.valueStatus)
      let matchesGroup: Bool
      switch selectedGroup {
      case .all: matchesGroup = true
      case .named(let group): matchesGroup = row.groupName == group
      }
      return matchesSearch && matchesValue && matchesGroup
    }
    return sortOrder.sorted(filtered)
  }

  private func groupNames(_ rows: [ReactionAnalysisRow]) -> [String] {
    Array(Set(rows.map(\.groupName))).sorted {
      $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
    }
  }

  private var selectedMarketHub: MarketHubConfigurationSnapshot {
    let hubs = runtime.productionBasis.marketHubSnapshots
    return hubs.first { $0.id.uuidString == marketHubID }
      ?? hubs.first { $0.roles.contains(.main) }
      ?? MarketHubConfigurationSnapshot(
        id: UUID(),
        location: .jita,
        roles: [.main]
      )
  }

  private var clientID: String {
    EVEConstants.ssoClientID
  }

  private var authorizationSnapshots: [AuthorizationSnapshot] {
    characters.compactMap {
      try? JSONDecoder().decode(
        AuthorizationSnapshot.self,
        from: $0.authorizationSnapshot
      )
    }
  }

  private var sanitizedRuns: Int {
    min(max(1, runs), maximumSelectableRuns)
  }

  private var maximumSelectableRuns: Int {
    max(
      1,
      runtime.reactionAnalysis?.maximumSelectableRuns
        ?? ReactionJobRules.neutralMaximumSelectableRuns
    )
  }

  private func reactionExpansionBinding(_ id: Int64) -> Binding<Bool> {
    Binding(
      get: { expandedReactionIDs.contains(id) },
      set: { isExpanded in
        if isExpanded {
          expandedReactionIDs.insert(id)
        } else {
          expandedReactionIDs.remove(id)
        }
      }
    )
  }

  private func startAnalysis() {
    runs = sanitizedRuns
    analysisTask?.cancel()
    analysisTask = Task { @MainActor in
      defer { analysisTask = nil }
      await runtime.analyzeReactions(
        runs: sanitizedRuns,
        marketHub: selectedMarketHub,
        authorizations: authorizationSnapshots,
        clientID: clientID,
        forceRefresh: true
      )
    }
  }

  private func makeOrBuyLabel(
    _ row: ReactionAnalysisRow
  ) -> LocalizedStringKey {
    guard let make = row.makeIsCheaperThanBuy else { return "Unavailable" }
    return make ? "Make" : "Buy"
  }

  private func statusColor(_ status: ReactionValueStatus) -> Color {
    switch status {
    case .positive: DesignTokens.positive
    case .negative: DesignTokens.negative
    case .neutral: DesignTokens.textSecondary
    case .unavailable: DesignTokens.caution
    }
  }

  private func localizedWarning(
    _ warning: DomainWarning
  ) -> LocalizedStringKey {
    switch warning.code {
    case "market.insufficient-depth":
      "The selected trade hub does not have enough order-book depth for the configured runs."
    default:
      LocalizedStringKey(warning.message)
    }
  }

  private func formatISK(_ value: Double?) -> String {
    guard let value, value.isFinite else { return "—" }
    return value.formatted(
      .currency(code: "ISK")
        .precision(.fractionLength(0))
    )
  }

  private func formatSignedISK(_ value: Double?) -> String {
    guard let value, value.isFinite else { return "—" }
    let formatted = abs(value).formatted(
      .currency(code: "ISK").precision(.fractionLength(0))
    )
    if value > 0 { return "+\(formatted)" }
    if value < 0 { return "−\(formatted)" }
    return formatted
  }

  private func formatPercent(_ value: Double?) -> String {
    guard let value, value.isFinite else { return "—" }
    return value.formatted(.percent.precision(.fractionLength(1)))
  }

  private func formatDuration(_ seconds: Int64) -> String {
    guard seconds < Int64.max else { return "—" }
    return Duration.seconds(seconds).formatted(
      .units(allowed: [.days, .hours, .minutes], width: .abbreviated)
    )
  }
}

private enum ReactionValueFilter: String, CaseIterable, Identifiable {
  case all
  case positive
  case negative
  case neutral
  case unavailable

  var id: Self { self }

  var title: LocalizedStringKey {
    switch self {
    case .all: "All values"
    case .positive: "Positive"
    case .negative: "Negative"
    case .neutral: "Neutral"
    case .unavailable: "Unavailable"
    }
  }

  func matches(_ status: ReactionValueStatus) -> Bool {
    switch self {
    case .all: true
    case .positive: status == .positive
    case .negative: status == .negative
    case .neutral: status == .neutral
    case .unavailable: status == .unavailable
    }
  }
}

private enum ReactionGroupFilter: Hashable {
  case all
  case named(String)
}

extension ReactionAnalysisSortOrder {
  fileprivate var title: LocalizedStringKey {
    switch self {
    case .valueCreationDescending: "Value creation (highest first)"
    case .valueCreationAscending: "Value creation (lowest first)"
    case .makeSavingsDescending: "Make savings (highest first)"
    case .marginDescending: "Margin (highest first)"
    case .nameAscending: "Name"
    }
  }
}

private enum ShoppingListCopyStatus {
  case copied(itemCount: Int)
  case failed

  var isFailure: Bool {
    if case .failed = self { return true }
    return false
  }

  var message: String {
    switch self {
    case .copied(let itemCount):
      "\(itemCount) \(itemCount == 1 ? "item" : "items") copied for EVE Multibuy."
    case .failed:
      "The shopping list could not be copied to the clipboard."
    }
  }
}

extension String {
  fileprivate var nonEmpty: String? {
    isEmpty ? nil : self
  }
}

extension DomainWarningSeverity {
  var color: Color {
    switch self {
    case .information: DesignTokens.information
    case .warning: DesignTokens.caution
    case .blocking: DesignTokens.negative
    }
  }
}

struct CharactersView: View {
  @Environment(RuntimeState.self) private var runtime
  @Environment(\.modelContext) private var modelContext
  @Query private var characters: [StoredCharacter]
  @Query private var settings: [AppSetting]
  @Query private var esiSnapshotMetadata: [StoredESISnapshotMetadata]
  @State private var isConnecting = false
  @State private var isSyncingAll = false
  @State private var selectedScopeCharacterID: Int64?
  @State private var disconnectCharacterID: Int64?
  @State private var isShowingRequestedPermissions = false
  @State private var batchMessage: String?
  @State private var localError: String?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
        Text("ESI").appFont(.largeTitle.bold()).nexusPageTitle()
        esiConfiguration
        Panel(title: "EVE SSO") {
          if characters.isEmpty {
            AppUnavailableView(
              "No characters",
              systemImage: "person.crop.circle.badge.plus",
              description: Text(
                "Authorize each personal character with the configured EVE SSO registration."
              )
            )
          } else {
            ForEach(characters) { character in
              characterRow(character)
              Divider()
            }
          }
          Divider()
          HStack(spacing: DesignTokens.spacingSM) {
            Button("Authorize or add character") {
              Task { await connect() }
            }
            .disabled(clientID.isEmpty || isBusy)
            .help(
              "Select any EVE character. The verified EVE identity automatically updates an existing character or adds a new one."
            )
            if !characters.isEmpty {
              Button {
                Task { await syncAll() }
              } label: {
                Label("Sync all", systemImage: "arrow.triangle.2.circlepath")
              }
              .disabled(clientID.isEmpty || isBusy)
            }
            if isConnecting {
              ProgressView().controlSize(.small)
              Text(AppLocalization.text(connectionPhaseText))
                .foregroundStyle(DesignTokens.textSecondary)
            }
          }
          Button {
            isShowingRequestedPermissions = true
          } label: {
            Label(
              AppLocalization.format(
                "Show %lld requested ESI permissions and their modules",
                Int64(EVEScope.versionOne.count)
              ),
              systemImage: "info.circle"
            )
          }
          .buttonStyle(.link)
          .help(
            "Shows which ESI permissions EVE New Eden Nexus - Assets, Industry, Markets requests, why they are needed, and which modules use them."
          )
          .accessibilityIdentifier("characters.authorization.show-permissions")
          if let batchMessage {
            Text(batchMessage)
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
          }
          if let localError {
            Text(localError).foregroundStyle(DesignTokens.negative)
          }
        }
        if let sync = runtime.lastCharacterSync {
          let latestTitle: LocalizedStringKey =
            "Latest synchronization: \(sync.authorization.characterName)"
          Panel(title: latestTitle) {
            Text(
              "Scope grants, corporation roles, and data completeness are separate checks. Corporation data is only applicable to a character with the required EVE role."
            )
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
            sourceState("Skills", "skills", sync.capabilities.skills)
            sourceState("Standings", "standings", sync.capabilities.standings)
            sourceState("Blueprints", "blueprints", sync.blueprints)
            sourceState("Assets", "assets", sync.assets)
            sourceState(
              "Corporation assets",
              "corporation-assets",
              sync.corporationAssets
            )
            sourceState(
              "Private contracts",
              "private-contracts",
              sync.privateContracts
            )
            sourceState(
              "Corporation wallet",
              "corporation-wallet",
              sync.corporationWallet
            )
            sourceState("Industry jobs", "industry-jobs", sync.jobs)
            sourceState("Orders", "open-orders", sync.openOrders)
            sourceState("Wallet", "wallet-balance", sync.walletBalance)
          }
        }
      }
      .padding(DesignTokens.spacingLG)
    }
    .navigationTitle(AppLocalization.text("ESI"))
    .sheet(isPresented: $isShowingRequestedPermissions) {
      requestedPermissionsView
        .marketStockHistoryHost()
    }
    .confirmationDialog(
      disconnectDialogTitle,
      isPresented: Binding(
        get: { disconnectCharacterID != nil },
        set: { if !$0 { disconnectCharacterID = nil } }
      ),
      titleVisibility: .visible
    ) {
      Button("Disconnect and delete local data", role: .destructive) {
        guard let characterID = disconnectCharacterID else { return }
        disconnectCharacterID = nil
        Task { await disconnect(characterID: characterID) }
      }
      Button("Cancel", role: .cancel) {
        disconnectCharacterID = nil
      }
    } message: {
      Text(
        "This deletes the local refresh token, authorization, wallet/capability/asset snapshots, and ESI sync metadata for this character. It does not revoke access on the EVE Online website and does not delete production records."
      )
    }
  }

  private var esiConfiguration: some View {
    Panel(title: "ESI Configuration") {
      LabeledContent("EVE application client ID") {
        Text(verbatim: EVEConstants.ssoClientID)
          .appFont(.body.monospaced())
          .textSelection(.enabled)
      }
      LabeledContent(
        "Callback",
        value: EVEConstants.callbackURL.absoluteString
      )
      LabeledContent(
        "Compatibility date",
        value: EVEConstants.esiCompatibilityDate
      )
      Label(
        "The EVE application client ID is built into this app.",
        systemImage: "checkmark.shield.fill"
      )
      .foregroundStyle(DesignTokens.positive)
      Text(
        "EVE authorizations are stored securely in the macOS Keychain, not in the app database or plain files."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private var clientID: String {
    EVEConstants.ssoClientID
  }

  private var isBusy: Bool {
    isConnecting || isSyncingAll
  }

  private var connectionPhaseText: String {
    switch runtime.characterConnectionPhase {
    case .idle, .waitingForBrowser:
      "Waiting for secure browser callback…"
    case .completingSSO:
      "EVE SSO accepted the callback; verifying authorization…"
    case .synchronizingESI:
      "SSO connected; synchronizing character data from ESI…"
    }
  }

  private var disconnectDialogTitle: String {
    guard let characterID = disconnectCharacterID,
      let character = characters.first(where: {
        $0.characterID == characterID
      })
    else {
      return "Disconnect character?"
    }
    return "Disconnect \(character.characterName)?"
  }

  private func toggleScopeDetails(for character: StoredCharacter) {
    withAnimation(.easeInOut(duration: 0.18)) {
      selectedScopeCharacterID =
        selectedScopeCharacterID == character.characterID
        ? nil : character.characterID
    }
  }

  @ViewBuilder
  private func characterRow(_ character: StoredCharacter) -> some View {
    let dataSummary = dataStatusSummary(for: character)
    let hasDataIssues = !actionableMetadata(for: character).isEmpty
    let lastSyncText =
      character.lastSyncAt?.formatted()
      ?? AppLocalization.text("Never synced")
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      HStack {
        FullWidthDisclosureButton(
          isExpanded: selectedScopeCharacterID == character.characterID,
          action: { toggleScopeDetails(for: character) }
        ) {
          HStack(spacing: DesignTokens.spacingSM) {
            Image(systemName: "person.crop.circle.fill")
            VStack(alignment: .leading, spacing: 2) {
              Text(character.characterName)
              Text(scopeStatus(for: character))
                .appFont(.caption)
                .foregroundStyle(
                  missingScopeCount(for: character) == 0
                    ? DesignTokens.positive
                    : DesignTokens.caution
                )
              if let dataSummary {
                Text(dataSummary)
                  .appFont(.caption)
                  .foregroundStyle(
                    hasDataIssues
                      ? DesignTokens.caution
                      : DesignTokens.textSecondary
                  )
              }
            }
            Spacer()
            Text(lastSyncText)
              .appFont(.caption.monospacedDigit())
              .foregroundStyle(DesignTokens.textSecondary)
          }
        }
        .accessibilityLabel(
          "Show loaded permissions for \(character.characterName)"
        )
        .accessibilityValue(
          selectedScopeCharacterID == character.characterID
            ? "Expanded" : "Collapsed"
        )
        Button("Sync") {
          Task { await sync(character) }
        }
        .disabled(clientID.isEmpty || isBusy)
        Button(role: .destructive) {
          disconnectCharacterID = character.characterID
        } label: {
          Label("Disconnect", systemImage: "person.crop.circle.badge.minus")
            .labelStyle(.iconOnly)
        }
        .disabled(clientID.isEmpty || isBusy)
        .help(
          "Delete this character's refresh token and locally stored character snapshots."
        )
      }
      if selectedScopeCharacterID == character.characterID {
        scopeDetails(for: character)
        dataDetails(for: character)
          .transition(.opacity.combined(with: .move(edge: .top)))
      }
    }
    .padding(.vertical, DesignTokens.spacingXS)
  }

  @ViewBuilder
  private func scopeDetails(for character: StoredCharacter) -> some View {
    if let authorization = authorization(for: character) {
      VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
        HStack {
          Text("Loaded permissions")
            .appFont(.subheadline.bold())
          Spacer()
          Text("\(authorization.sortedScopes.count)")
            .appFont(.caption.monospacedDigit())
            .foregroundStyle(DesignTokens.textSecondary)
        }
        if authorization.sortedScopes.isEmpty {
          Label(
            "No permissions are stored for this character.",
            systemImage: "exclamationmark.triangle"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
        } else {
          ForEach(authorization.sortedScopes, id: \.self) { scope in
            Label {
              Text(requestedScopePurpose(scope))
                .appFont(.caption)
            } icon: {
              Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(DesignTokens.positive)
            }
          }
        }
        Text(
          "Granted by EVE SSO \(authorization.authorizedAt.formatted(date: .abbreviated, time: .shortened))."
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
        Button {
          Task { await connect(expectedCharacterID: character.characterID) }
        } label: {
          Label("Update permissions", systemImage: "key.horizontal")
        }
        .buttonStyle(.borderedProminent)
        .disabled(clientID.isEmpty || isBusy)
        .help(
          "Open EVE SSO again for this character and replace its stored authorization with the currently required permissions. Selecting another character is rejected without replacing the existing authorization."
        )
        .accessibilityIdentifier(
          "characters.update-permissions.\(character.characterID)"
        )
      }
      .padding(DesignTokens.spacingSM)
      .background(DesignTokens.elevated)
      .clipShape(
        RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
      )
      .accessibilityElement(children: .contain)
      .accessibilityLabel(
        "Loaded permissions for \(character.characterName)"
      )
    } else {
      Label(
        "The stored authorization snapshot could not be read.",
        systemImage: "xmark.octagon.fill"
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.negative)
    }
  }

  @ViewBuilder
  private func dataDetails(for character: StoredCharacter) -> some View {
    let metadata = metadata(for: character)
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text("Last ESI data status for this character")
        .appFont(.subheadline.bold())
      if metadata.isEmpty {
        Text("No synchronization result is stored for this character yet.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      } else {
        ForEach(metadata) { item in
          storedSourceState(item)
        }
      }
    }
    .padding(DesignTokens.spacingSM)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
  }

  private var requestedPermissionsView: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
      Label(
        "Requested ESI permissions",
        systemImage: "checklist"
      )
      .appFont(.title2.bold())

      Text(
        "This overview explains which permissions EVE New Eden Nexus - Assets, Industry, Markets requests, why each permission is needed, and which app modules use it. It is available here at any time and no longer interrupts authorization. EVE SSO still asks you to approve the requested permissions. The refresh token remains only in the macOS Keychain."
      )
      .foregroundStyle(DesignTokens.textSecondary)

      ScrollView {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          ForEach(EVEScope.versionOne.sorted(), id: \.self) { scope in
            VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
              Text(scope)
                .appFont(.caption.monospaced())
                .textSelection(.enabled)
              Text(requestedScopePurpose(scope))
                .appFont(.body)
              Label(
                AppLocalization.format(
                  "Used by: %@",
                  requestedScopeModules(scope)
                ),
                systemImage: "square.grid.2x2"
              )
              .appFont(.caption)
              .foregroundStyle(DesignTokens.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DesignTokens.spacingSM)
            .background(DesignTokens.elevated)
            .clipShape(
              RoundedRectangle(cornerRadius: DesignTokens.badgeRadius)
            )
          }
        }
      }

      HStack {
        Spacer()
        Button("Close") {
          isShowingRequestedPermissions = false
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
        .accessibilityIdentifier("characters.authorization.close-permissions")
      }
    }
    .padding(DesignTokens.spacingLG)
    .frame(minWidth: 680, minHeight: 620)
  }

  private func requestedScopePurpose(_ scope: String) -> String {
    switch scope {
    case "esi-assets.read_assets.v1":
      AppLocalization.text("Read the character's personal assets.")
    case CorporationAssetSyncService.assetScope:
      AppLocalization.text(
        "Read corporation assets when this character has the Director role."
      )
    case CorporationAssetSyncService.rolesScope:
      AppLocalization.text(
        "Check Director access for corporation assets and Accountant access for corporation wallets."
      )
    case CorporationAssetSyncService.divisionsScope:
      AppLocalization.text(
        "Read the names of the corporation's hangar divisions."
      )
    case PrivateContractSyncService.requiredScope:
      AppLocalization.text(
        "Read the character's own private item, auction and courier contracts for net-worth valuation."
      )
    case CorporationWalletSyncService.walletScope:
      AppLocalization.text(
        "Read corporation wallet balances when this character has an Accountant role."
      )
    case "esi-characters.read_blueprints.v1":
      AppLocalization.text("Read owned blueprint originals and copies.")
    case "esi-characters.read_standings.v1":
      AppLocalization.text("Read standings used for market fees.")
    case LoyaltyPointsSyncService.requiredScope:
      AppLocalization.text(
        "Read the character's Loyalty Points to check Loyalty Store BPC purchases."
      )
    case "esi-industry.read_character_jobs.v1":
      AppLocalization.text("Read the character's industry jobs.")
    case "esi-markets.read_character_orders.v1":
      AppLocalization.text("Read the character's active market orders.")
    case TradeHubMarketService.structureMarketScope:
      AppLocalization.text(
        "Read market orders in Player Structures accessible to this character."
      )
    case "esi-search.search_structures.v1":
      AppLocalization.text("Search structures accessible to the character.")
    case "esi-skills.read_skills.v1":
      AppLocalization.text("Read trained skills used for planning.")
    case "esi-universe.read_structures.v1":
      AppLocalization.text("Read details of accessible player structures.")
    case "esi-wallet.read_character_wallet.v1":
      AppLocalization.text("Read the character's wallet balance.")
    default:
      AppLocalization.text("Required by a current EVE New Eden Nexus - Assets, Industry, Markets feature.")
    }
  }

  private func requestedScopeModules(_ scope: String) -> String {
    let moduleKeys: [String] =
      switch scope {
      case "esi-assets.read_assets.v1":
        ["Assets & Warehouse", "Production Planner", "Net Worth", "Profile"]
      case CorporationAssetSyncService.assetScope:
        ["Assets & Warehouse", "Production Planner", "Net Worth"]
      case CorporationAssetSyncService.rolesScope:
        ["Assets & Warehouse", "Net Worth"]
      case CorporationAssetSyncService.divisionsScope:
        ["Assets & Warehouse"]
      case PrivateContractSyncService.requiredScope:
        ["Net Worth"]
      case CorporationWalletSyncService.walletScope:
        ["Net Worth"]
      case "esi-characters.read_blueprints.v1":
        ["Blueprints", "Production Planner"]
      case "esi-characters.read_standings.v1":
        ["Profile", "Production Planner"]
      case LoyaltyPointsSyncService.requiredScope:
        ["Main Hub Opportunities", "Home Hub Opportunities", "Coalition Hub Opportunities"]
      case "esi-industry.read_character_jobs.v1":
        ["Dashboard", "Net Worth", "Profile"]
      case "esi-markets.read_character_orders.v1":
        ["Net Worth", "Profile"]
      case TradeHubMarketService.structureMarketScope:
        ["Production Planner", "Moon material purchase analysis"]
      case "esi-search.search_structures.v1":
        ["Profile"]
      case "esi-skills.read_skills.v1":
        ["Profile", "Production Planner"]
      case "esi-universe.read_structures.v1":
        [
          "Profile", "Assets & Warehouse",
          "Moon material purchase analysis",
        ]
      case "esi-wallet.read_character_wallet.v1":
        ["Wallet", "Net Worth"]
      default:
        ["EVE New Eden Nexus - Assets, Industry, Markets"]
      }
    return moduleKeys.map { AppLocalization.text($0) }.joined(separator: ", ")
  }

  private func authorization(
    for character: StoredCharacter
  ) -> AuthorizationSnapshot? {
    try? JSONDecoder().decode(
      AuthorizationSnapshot.self,
      from: character.authorizationSnapshot
    )
  }

  private func connect(expectedCharacterID: Int64? = nil) async {
    isConnecting = true
    localError = nil
    defer { isConnecting = false }
    do {
      let authorization = try await runtime.connectCharacter(
        clientID: clientID,
        expectedCharacterID: expectedCharacterID
      )
      let wasStored = characters.contains {
        $0.characterID == authorization.characterID
      }
      try upsert(authorization)
      batchMessage =
        wasStored
        ? "\(authorization.characterName) was reauthorized."
        : "\(authorization.characterName) was added."
    } catch {
      if case AuthError.keychain(_) = error {
        localError = keychainSaveMessage(for: error)
      } else if case AuthError.keychainFallback = error {
        localError = keychainSaveMessage(for: error)
      } else {
        localError = userMessage(for: error)
      }
    }
  }

  private func sync(_ character: StoredCharacter) async {
    localError = nil
    do {
      try await synchronize(character)
      batchMessage = completionMessage(for: character.characterName)
    } catch {
      localError = userMessage(for: error)
    }
  }

  private func disconnect(characterID: Int64) async {
    localError = nil
    guard
      let character = characters.first(where: {
        $0.characterID == characterID
      })
    else {
      return
    }
    let characterName = character.characterName
    do {
      try await runtime.disconnectCharacter(
        characterID: characterID,
        clientID: clientID
      )
      try modelContext.deleteESISnapshotMetadata(characterID: characterID)
      try modelContext.deleteAppSetting(
        key: AppSettingKey.industryJobs(characterID: characterID)
      )
      try modelContext.deleteAppSetting(
        key: AppSettingKey.openOrders(characterID: characterID)
      )
      try modelContext.deleteAppSetting(
        key: AppSettingKey.privateContracts(characterID: characterID)
      )
      try modelContext.deleteAppSetting(
        key: AppSettingKey.corporationWallet(characterID: characterID)
      )
      modelContext.delete(character)
      try modelContext.save()
      if selectedScopeCharacterID == characterID {
        selectedScopeCharacterID = nil
      }
      batchMessage =
        "\(characterName) was disconnected and its local character data was deleted."
    } catch {
      modelContext.rollback()
      localError =
        "The character could not be disconnected. No local database records were deleted. \(userMessage(for: error))"
    }
  }

  private func syncAll() async {
    isSyncingAll = true
    localError = nil
    var failures: [String] = []
    var incompleteCharacters = 0
    let ordered = characters.sorted {
      $0.characterName.localizedCaseInsensitiveCompare($1.characterName)
        == .orderedAscending
    }
    defer {
      isSyncingAll = false
      batchMessage =
        failures.isEmpty
        ? allCharactersCompletionMessage(
          total: ordered.count,
          incomplete: incompleteCharacters
        )
        : "\(ordered.count - failures.count) of \(ordered.count) characters were synchronized."
      if !failures.isEmpty {
        localError = failures.joined(separator: "\n")
      }
    }
    for (index, character) in ordered.enumerated() {
      batchMessage =
        "Synchronizing \(character.characterName) (\(index + 1)/\(ordered.count))…"
      do {
        try await synchronize(character)
        if latestIncompleteDomainCount > 0 {
          incompleteCharacters += 1
        }
      } catch {
        failures.append(
          "\(character.characterName): \(userMessage(for: error))"
        )
      }
    }
  }

  private func synchronize(_ character: StoredCharacter) async throws {
    let authorization = try JSONDecoder().decode(
      AuthorizationSnapshot.self,
      from: character.authorizationSnapshot
    )
    try await runtime.syncCharacter(
      authorization: authorization,
      clientID: clientID
    )
    try applyLatestSync(to: character)
    try modelContext.save()
  }

  private func upsert(_ authorization: AuthorizationSnapshot) throws {
    if let existing = characters.first(where: {
      $0.characterID == authorization.characterID
    }) {
      try update(existing, authorization: authorization)
      return
    }
    let character = StoredCharacter(
      characterID: authorization.characterID,
      characterName: authorization.characterName,
      authorizationSnapshot: try JSONEncoder().encode(authorization)
    )
    modelContext.insert(character)
    try applyLatestSync(to: character)
    try modelContext.save()
  }

  private func update(
    _ character: StoredCharacter,
    authorization: AuthorizationSnapshot
  ) throws {
    character.characterName = authorization.characterName
    character.authorizationSnapshot = try JSONEncoder().encode(
      authorization
    )
    try applyLatestSync(to: character)
    try modelContext.save()
  }

  private func applyLatestSync(to character: StoredCharacter) throws {
    guard let latest = runtime.lastCharacterSync else { return }
    let previousCapabilities = character.capabilitySnapshot.flatMap {
      try? JSONDecoder().decode(CharacterCapabilitySnapshot.self, from: $0)
    }
    let retainedCapabilities = CharacterCapabilitySnapshot(
      id: latest.capabilities.id,
      character: latest.capabilities.character,
      cloneState: latest.capabilities.cloneState,
      skills: latest.capabilities.skills.retainingLastKnownValue(
        from: previousCapabilities?.skills
      ),
      standings: latest.capabilities.standings.retainingLastKnownValue(
        from: previousCapabilities?.standings
      )
    )
    character.capabilitySnapshot = try JSONEncoder().encode(
      retainedCapabilities
    )
    character.assetSnapshot = try retainedSnapshotData(
      latest.assets,
      previousData: character.assetSnapshot
    )
    let previousCorporationID = character.corporationID
    let latestCorporationID = latest.capabilities.character.corporationID
    let canRetainCorporationSnapshot =
      previousCorporationID == latestCorporationID
    character.corporationID = latestCorporationID
    character.corporationName =
      latest.corporationAssets.value?.corporationName
      ?? (canRetainCorporationSnapshot ? character.corporationName : nil)
    character.corporationAssetSnapshot = try retainedSnapshotData(
      latest.corporationAssets,
      previousData: canRetainCorporationSnapshot
        ? character.corporationAssetSnapshot : nil
    )
    character.blueprintSnapshot = try retainedSnapshotData(
      latest.blueprints,
      previousData: character.blueprintSnapshot
    )
    try persistIndustryJobs(
      latest.jobs,
      characterID: character.characterID
    )
    try persistOpenOrders(
      latest.openOrders,
      characterID: character.characterID
    )
    try persistPrivateContracts(
      latest.privateContracts,
      characterID: character.characterID
    )
    try persistCorporationWallet(
      latest.corporationWallet,
      characterID: character.characterID,
      corporationID: latestCorporationID,
      canRetainPrevious: canRetainCorporationSnapshot
    )
    character.walletBalanceSnapshot = try retainedSnapshotData(
      latest.walletBalance,
      previousData: character.walletBalanceSnapshot
    )
    character.lastSyncAt = .now
    if latest.walletBalance.value != nil {
      character.walletLastSyncAt = latest.walletBalance.source.capturedAt
    }
    try persistLatestSnapshotMetadata()
  }

  private func retainedSnapshotData<Value: Codable & Sendable>(
    _ latest: Sourced<Value>,
    previousData: Data?
  ) throws -> Data {
    let previous = previousData.flatMap {
      try? JSONDecoder().decode(Sourced<Value>.self, from: $0)
    }
    return try JSONEncoder().encode(
      latest.retainingLastKnownValue(from: previous)
    )
  }

  private func persistIndustryJobs(
    _ latest: Sourced<[ESIIndustryJobDTO]>,
    characterID: Int64
  ) throws {
    let key = AppSettingKey.industryJobs(characterID: characterID)
    let previous = try modelContext.appSettingValue(for: key).flatMap {
      Data(base64Encoded: $0)
    }.flatMap {
      try? JSONDecoder().decode(
        Sourced<[ESIIndustryJobDTO]>.self,
        from: $0
      )
    }
    let retained = latest.retainingLastKnownValue(from: previous)
    let encoded = try JSONEncoder().encode(retained)
    try modelContext.upsertAppSetting(
      key: key,
      value: encoded.base64EncodedString()
    )
  }

  private func persistOpenOrders(
    _ latest: Sourced<[ESICharacterOrderDTO]>,
    characterID: Int64
  ) throws {
    let key = AppSettingKey.openOrders(characterID: characterID)
    let previous = try modelContext.appSettingValue(for: key).flatMap {
      Data(base64Encoded: $0)
    }.flatMap {
      try? JSONDecoder().decode(
        Sourced<[ESICharacterOrderDTO]>.self,
        from: $0
      )
    }
    let retained = latest.retainingLastKnownValue(from: previous)
    let encoded = try JSONEncoder().encode(retained)
    try modelContext.upsertAppSetting(
      key: key,
      value: encoded.base64EncodedString()
    )
  }

  private func persistPrivateContracts(
    _ latest: Sourced<PrivateContractSnapshot>,
    characterID: Int64
  ) throws {
    let key = AppSettingKey.privateContracts(characterID: characterID)
    let previous = try modelContext.appSettingValue(for: key).flatMap {
      Data(base64Encoded: $0)
    }.flatMap {
      try? JSONDecoder().decode(
        Sourced<PrivateContractSnapshot>.self,
        from: $0
      )
    }
    let retained = latest.retainingLastKnownValue(from: previous)
    let encoded = try JSONEncoder().encode(retained)
    try modelContext.upsertAppSetting(
      key: key,
      value: encoded.base64EncodedString()
    )
  }

  private func persistCorporationWallet(
    _ latest: Sourced<CorporationWalletSnapshot>,
    characterID: Int64,
    corporationID: Int64?,
    canRetainPrevious: Bool
  ) throws {
    let key = AppSettingKey.corporationWallet(characterID: characterID)
    let storedPrevious = try modelContext.appSettingValue(for: key).flatMap {
      Data(base64Encoded: $0)
    }.flatMap {
      try? JSONDecoder().decode(
        Sourced<CorporationWalletSnapshot>.self,
        from: $0
      )
    }
    let previous =
      canRetainPrevious
        && storedPrevious?.value?.corporationID == corporationID
      ? storedPrevious
      : nil
    let retained = latest.retainingLastKnownValue(from: previous)
    let encoded = try JSONEncoder().encode(retained)
    try modelContext.upsertAppSetting(
      key: key,
      value: encoded.base64EncodedString()
    )
  }

  private func missingScopeCount(for character: StoredCharacter) -> Int {
    guard let authorization = authorization(for: character)
    else { return EVEScope.versionOne.count }
    return EVEScope.versionOne.subtracting(authorization.scopes).count
  }

  private func scopeStatus(for character: StoredCharacter) -> String {
    let missing = missingScopeCount(for: character)
    if missing == 0 {
      return AppLocalization.text("Permissions current")
    }
    if missing == 1 {
      return AppLocalization.text("1 permission missing")
    }
    return AppLocalization.format(
      "%lld permissions missing",
      Int64(missing)
    )
  }

  private func userMessage(for error: Error) -> String {
    EVEConnectionErrorText.message(for: error)
  }

  private func keychainSaveMessage(for error: Error) -> String {
    switch error {
    case AuthError.keychainFallback(let protected, let legacy):
      return AppLocalization.format(
        "This build has no stable code-signing identity, so the protected macOS Keychain rejected it (status %lld). The fallback login Keychain also failed (status %lld). In Xcode, select an Apple Development or Personal Team identity instead of Sign to Run Locally, rebuild, and authorize again. No token content was logged.",
        Int64(protected),
        Int64(legacy)
      )
    case AuthError.keychain(let status):
      return AppLocalization.format(
        "The new EVE authorization could not be saved in the macOS Keychain (status %lld). No token content was logged.",
        Int64(status)
      )
    default:
      return AppLocalization.text(
        "The new EVE authorization could not be saved in the macOS Keychain."
      )
    }
  }

  private var latestIncompleteDomainCount: Int {
    guard let sync = runtime.lastCharacterSync else { return 0 }
    return CharacterSyncStatusAssessment.actionableIssueCount(in: sync)
  }

  private func completionMessage(for characterName: String) -> String {
    let incomplete = latestIncompleteDomainCount
    guard incomplete > 0 else {
      return String(
        format: AppLocalization.text("%@ was synchronized completely."),
        characterName
      )
    }
    return String(
      format: AppLocalization.text(
        "%@ was synchronized; %lld data areas need attention."
      ),
      characterName,
      Int64(incomplete)
    )
  }

  private func allCharactersCompletionMessage(
    total: Int,
    incomplete: Int
  ) -> String {
    guard incomplete > 0 else {
      return String(
        format: AppLocalization.text(
          "All %lld characters were synchronized completely."
        ),
        Int64(total)
      )
    }
    return String(
      format: AppLocalization.text(
        "All %lld characters finished; %lld have incomplete or unavailable ESI data."
      ),
      Int64(total),
      Int64(incomplete)
    )
  }

  private func persistLatestSnapshotMetadata() throws {
    guard let snapshot = runtime.lastCharacterSync else { return }
    try insertMetadata(
      domain: "skills",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.capabilities.skills
    )
    try insertMetadata(
      domain: "standings",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.capabilities.standings
    )
    try insertMetadata(
      domain: "blueprints",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.blueprints
    )
    try insertMetadata(
      domain: "assets",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.assets
    )
    try insertMetadata(
      domain: "corporation-assets",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.corporationAssets
    )
    try insertMetadata(
      domain: "industry-jobs",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.jobs
    )
    try insertMetadata(
      domain: "open-orders",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.openOrders
    )
    try insertMetadata(
      domain: "order-history",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.orderHistory
    )
    try insertMetadata(
      domain: "private-contracts",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.privateContracts
    )
    try insertMetadata(
      domain: "wallet-balance",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.walletBalance
    )
    try insertMetadata(
      domain: "wallet-journal",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.walletJournal
    )
    try insertMetadata(
      domain: "wallet-transactions",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.walletTransactions
    )
    try insertMetadata(
      domain: "corporation-wallet",
      characterID: snapshot.authorization.characterID,
      sourced: snapshot.corporationWallet
    )
  }

  private func insertMetadata<Value: Codable & Sendable>(
    domain: String,
    characterID: Int64,
    sourced: Sourced<Value>
  ) throws {
    try modelContext.upsertESISnapshotMetadata(
      characterID: characterID,
      domain: domain,
      freshness: sourced.state.rawValue,
      provider: sourced.source.provider,
      sourceVersion: sourced.source.version,
      sourceSnapshotID: sourced.source.snapshotID,
      capturedAt: sourced.source.capturedAt,
      diagnostics: sourced.diagnostics
    )
  }

  private func sourceState<Value: Codable & Sendable>(
    _ title: String,
    _ domain: String,
    _ sourced: Sourced<Value>
  ) -> some View {
    statusRow(
      title: title,
      domain: domain,
      state: sourced.state,
      diagnostics: sourced.diagnostics
    )
  }

  private func storedSourceState(
    _ metadata: StoredESISnapshotMetadata
  ) -> some View {
    statusRow(
      title: domainTitle(metadata.domain),
      domain: metadata.domain,
      state: DataFreshness(rawValue: metadata.freshness) ?? .unavailable,
      diagnostics: metadata.diagnostics
    )
  }

  private func statusRow(
    title: String,
    domain: String,
    state: DataFreshness,
    diagnostics: [String]
  ) -> some View {
    let notApplicable = CharacterSyncStatusAssessment.isRoleNotApplicable(
      domain: domain,
      diagnostics: diagnostics
    )
    return VStack(alignment: .leading, spacing: 2) {
      LabeledContent(title) {
        Text(
          notApplicable
            ? AppLocalization.text("NOT APPLICABLE")
            : AppLocalization.text(state.rawValue.uppercased())
        )
        .appFont(.caption.bold())
        .foregroundStyle(
          notApplicable
            ? DesignTokens.textSecondary
            : state == .fresh
              ? DesignTokens.positive
              : state == .partial || state == .stale
                ? DesignTokens.caution
                : DesignTokens.negative
        )
      }
      if let explanation = statusExplanation(
        domain: domain,
        state: state,
        diagnostics: diagnostics
      ) {
        Text(explanation)
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  private func metadata(
    for character: StoredCharacter
  ) -> [StoredESISnapshotMetadata] {
    let order = Dictionary(
      uniqueKeysWithValues: domainOrder.enumerated().map { ($1, $0) }
    )
    return
      esiSnapshotMetadata
      .filter { $0.characterID == character.characterID }
      .sorted {
        (order[$0.domain] ?? Int.max, $0.domain)
          < (order[$1.domain] ?? Int.max, $1.domain)
      }
  }

  private func actionableMetadata(
    for character: StoredCharacter
  ) -> [StoredESISnapshotMetadata] {
    metadata(for: character).filter {
      $0.freshness != DataFreshness.fresh.rawValue
        && !CharacterSyncStatusAssessment.isRoleNotApplicable(
          domain: $0.domain,
          diagnostics: $0.diagnostics
        )
    }
  }

  private func dataStatusSummary(for character: StoredCharacter) -> String? {
    let metadata = metadata(for: character)
    guard !metadata.isEmpty else { return nil }
    let issues = actionableMetadata(for: character)
    if issues.isEmpty {
      return AppLocalization.text("Personal ESI data current")
    }
    if issues.count == 1 {
      if issues[0].domain == "assets",
        let count = diagnosticCount(
          prefix: "esi.structure-resolution.inaccessible:",
          diagnostics: issues[0].diagnostics
        )
          ?? diagnosticCount(
            prefix: "esi.character-assets.unresolved-structure-names:",
            diagnostics: issues[0].diagnostics
          )
      {
        return AppLocalization.format(
          "Assets partial: %lld Player Structure locations unavailable; assets retained",
          Int64(count)
        )
      }
      return AppLocalization.format(
        "1 data area needs attention: %@",
        domainTitle(issues[0].domain)
      )
    }
    return AppLocalization.format(
      "%lld data areas need attention",
      Int64(issues.count)
    )
  }

  private var domainOrder: [String] {
    [
      "skills", "standings", "blueprints", "assets",
      "private-contracts", "industry-jobs", "open-orders",
      "wallet-balance", "corporation-assets", "corporation-wallet",
      "order-history", "wallet-journal", "wallet-transactions",
    ]
  }

  private func domainTitle(_ domain: String) -> String {
    switch domain {
    case "skills": AppLocalization.text("Skills")
    case "standings": AppLocalization.text("Standings")
    case "blueprints": AppLocalization.text("Blueprints")
    case "assets": AppLocalization.text("Assets")
    case "corporation-assets": AppLocalization.text("Corporation assets")
    case "private-contracts": AppLocalization.text("Private contracts")
    case "corporation-wallet": AppLocalization.text("Corporation wallet")
    case "industry-jobs": AppLocalization.text("Industry jobs")
    case "open-orders", "order-history": AppLocalization.text("Orders")
    case "wallet-balance", "wallet-journal", "wallet-transactions":
      AppLocalization.text("Wallet")
    default: domain
    }
  }

  private func statusExplanation(
    domain: String,
    state: DataFreshness,
    diagnostics: [String]
  ) -> String? {
    if diagnostics.contains("esi.corporation-assets.director-required") {
      return AppLocalization.text(
        "Not applicable to this character: ESI does not report the Director role required for Corporation assets."
      )
    }
    if diagnostics.contains("esi.corporation-wallet.accountant-required") {
      return AppLocalization.text(
        "Not applicable to this character: ESI does not report an Accountant or Junior Accountant role required for the Corporation wallet."
      )
    }
    if let count = diagnosticCount(
      prefix: "esi.character-assets.unresolved-structure-names:",
      diagnostics: diagnostics
    ) {
      return AppLocalization.format(
        "The personal Assets scope is granted, but %lld Player Structure location names could not be resolved. The assets themselves remain stored.",
        Int64(count)
      )
    }
    if let count = diagnosticCount(
      prefix: "esi.structure-resolution.inaccessible:",
      diagnostics: diagnostics
    ) {
      return AppLocalization.format(
        "%lld Player Structure locations are no longer visible to this character or deny detail access. The assets themselves remain stored.",
        Int64(count)
      )
    }
    if diagnostics.contains(where: { $0.contains("scope-missing:") }) {
      return AppLocalization.text(
        "A required SSO permission is missing. Expand this character's permissions and use Update permissions."
      )
    }
    if state == .stale {
      return AppLocalization.text(
        "The last known data is retained because the newest refresh did not complete."
      )
    }
    if state == .partial {
      return AppLocalization.text(
        "Some ESI data or supporting names could not be loaded; available data was retained."
      )
    }
    if state == .forbidden {
      return AppLocalization.text(
        "EVE ESI denied this request. Check this character's permission and corporation role details."
      )
    }
    if state == .unavailable {
      return AppLocalization.text(
        "This ESI data was temporarily unavailable during the last synchronization."
      )
    }
    return nil
  }

  private func diagnosticCount(
    prefix: String,
    diagnostics: [String]
  ) -> Int? {
    diagnostics.first { $0.hasPrefix(prefix) }.flatMap {
      Int($0.dropFirst(prefix.count))
    }
  }
}

struct DataSettingsView: View {
  @Environment(RuntimeState.self) private var runtime
  @Query private var activationPointers: [StoredSDEActivationPointer]
  @Environment(\.modelContext) private var modelContext
  @State private var showInstallConfirmation = false
  @State private var showReimportConfirmation = false
  @State private var schemaReviewConfirmed = false
  @State private var settingsError: String?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
        Text("SDE").appFont(.largeTitle.bold()).nexusPageTitle()
        Panel(title: "Static Data Export") {
          LabeledContent(
            "Active catalog",
            value: runtime.activeSDEBuild.map(String.init) ?? "Not installed"
          )
          HStack {
            Button("Check for SDE update") {
              checkSDEUpdate()
            }
            .disabled(runtime.isWorking)
            if runtime.isWorking {
              ProgressView().controlSize(.small)
              Text(runtime.installationPhase ?? runtime.statusMessage)
                .appFont(.caption.monospaced())
            }
          }
          Label(
            "After a successful SDE update or reimport, completely quit and reopen the app before using SDE-dependent areas. Then run the Main Hub analysis again.",
            systemImage: "arrow.clockwise.circle"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
          if let preview = runtime.updatePreview {
            Divider()
            if let checkedAt = runtime.sdeLastCheckedAt {
              LabeledContent(
                "Checked",
                value: checkedAt.formatted()
              )
            }
            LabeledContent(
              "Released",
              value: preview.releasedAt.formatted()
            )
            Label(
              updateAvailabilityMessage(preview),
              systemImage: preview.requiresUpdate
                ? "arrow.down.circle"
                : "checkmark.circle"
            )
            Label(
              preview.requiresSchemaReview
                ? "Schema review confirmation is required."
                : "No additional schema review is required for this update.",
              systemImage: preview.requiresSchemaReview
                ? "exclamationmark.shield"
                : "checkmark.shield"
            )
            if preview.requiresSchemaReview {
              Link(
                "Open CCP schema changelog",
                destination: URL(
                  string:
                    "https://developers.eveonline.com/static-data/tranquility/schema-changelog.yaml"
                )!
              )
              Toggle(
                "I reviewed the CCP schema changelog for this update.",
                isOn: $schemaReviewConfirmed
              )
            }
            Button("Review and install…") {
              showInstallConfirmation = true
            }
            .disabled(
              !preview.requiresUpdate
                || (preview.requiresSchemaReview
                  && !schemaReviewConfirmed)
            )
            if preview.allowsSameBuildReimport {
              Button("Reimport current catalog…") {
                showReimportConfirmation = true
              }
              .disabled(runtime.isWorking)
              Text(
                "Rebuilds the same official SDE build with the current catalog adapter. Use this after catalog or classification support was added."
              )
              .appFont(.caption)
              .foregroundStyle(.secondary)
            }
          }
          if let error = runtime.errorMessage {
            Text(error).foregroundStyle(DesignTokens.negative)
          }
          if let settingsError {
            Text(settingsError).foregroundStyle(DesignTokens.negative)
          }
        }
      }
      .padding(DesignTokens.spacingLG)
    }
    .navigationTitle(AppLocalization.text("SDE"))
    .onAppear {
      Task { await reconcileSDEActivationPointer() }
    }
    .confirmationDialog(
      "Install static data update?",
      isPresented: $showInstallConfirmation,
      titleVisibility: .visible
    ) {
      Button("Confirm backup, staging and activation") {
        beginSDEInstallation()
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(
        "The active catalog remains available during download and validation. Activation occurs only after a safety backup; failures keep the previous build active."
      )
      Text(
        "After a successful SDE update or reimport, completely quit and reopen the app before using SDE-dependent areas. Then run the Main Hub analysis again."
      )
    }
    .confirmationDialog(
      "Reimport the current SDE catalog?",
      isPresented: $showReimportConfirmation,
      titleVisibility: .visible
    ) {
      Button("Confirm safe same-build reimport") {
        beginSDEReimport()
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(
        "The official build is downloaded and rebuilt with the current catalog adapter. The active catalog remains available during staging, a safety backup is created, and activation occurs only after validation."
      )
      Text(
        "After a successful SDE update or reimport, completely quit and reopen the app before using SDE-dependent areas. Then run the Main Hub analysis again."
      )
    }
  }

  private func checkSDEUpdate() {
    schemaReviewConfirmed = false
    Task { await runtime.checkSDE() }
  }

  private func updateAvailabilityMessage(
    _ preview: SDEUpdatePreview
  ) -> LocalizedStringKey {
    switch preview.availability {
    case .notInstalled:
      "No SDE catalog is installed yet."
    case .updateAvailable:
      "A newer official static data update is available."
    case .current:
      "The installed static data catalog is current."
    case .localBuildAhead:
      "The installed static data is newer than the official response. No downgrade will be offered."
    }
  }

  private func beginSDEInstallation() {
    settingsError = nil
    Task { await installSDEAndRecordActivation() }
  }

  private func beginSDEReimport() {
    settingsError = nil
    Task { await reimportSDEAndRecordActivation() }
  }

  private func installSDEAndRecordActivation() async {
    await runtime.installSDE(
      schemaReviewConfirmed: schemaReviewConfirmed
    )
    recordActivatedSDEPointer()
  }

  private func reimportSDEAndRecordActivation() async {
    await runtime.reimportCurrentSDE(
      schemaReviewConfirmed: schemaReviewConfirmed
    )
    recordActivatedSDEPointer()
  }

  private func recordActivatedSDEPointer() {
    guard runtime.errorMessage == nil,
      let build = runtime.activeSDEBuild,
      let hash = runtime.activeSDEContentSHA256
    else { return }
    if let pointer = activationPointers.first(where: { $0.key == "active" }) {
      pointer.buildNumber = build
      pointer.contentSHA256 = hash
      pointer.activatedAt = .now
    } else {
      modelContext.insert(
        StoredSDEActivationPointer(
          buildNumber: build,
          contentSHA256: hash
        )
      )
    }
    do {
      try modelContext.save()
    } catch {
      modelContext.rollback()
      runtime.errorMessage =
        "The SDE was activated, but its local activation pointer could not be recorded. Recheck the active build before continuing."
    }
  }

  private func reconcileSDEActivationPointer() async {
    await runtime.refreshActiveBuild()
    guard let build = runtime.activeSDEBuild,
      let hash = runtime.activeSDEContentSHA256
    else { return }
    if let pointer = activationPointers.first(where: { $0.key == "active" }) {
      guard pointer.buildNumber != build || pointer.contentSHA256 != hash else {
        return
      }
      pointer.buildNumber = build
      pointer.contentSHA256 = hash
      pointer.activatedAt = .now
    } else {
      modelContext.insert(
        StoredSDEActivationPointer(
          buildNumber: build,
          contentSHA256: hash
        )
      )
    }
    do {
      try modelContext.save()
    } catch {
      modelContext.rollback()
      settingsError =
        "The active SDE catalog was found, but its local database pointer could not be reconciled. The catalog files were not changed."
    }
  }
}

/// One concrete Blueprint the user may prefer, described by the facts that
/// matter for the choice instead of its item, record or contract identifier.
struct ConcreteBlueprintSourceCandidate: Hashable {
  let source: BlueprintSourceReference
  let locationName: String?
  let isAtProductionLocation: Bool
  let runs: Int?
  let materialEfficiency: Int?
  let timeEfficiency: Int?
  let priceText: String?
}

/// Picker entry for one or more interchangeable concrete Blueprints. All
/// sources of a choice are handed to the allocator as an ordered preference.
struct ConcreteBlueprintSourceChoice: Identifiable, Hashable {
  let id: String
  let sources: [BlueprintSourceReference]
  let representative: ConcreteBlueprintSourceCandidate

  var count: Int { sources.count }

  var title: String {
    var parts: [String] = []
    if count > 1 {
      parts.append("\(count.formatted())×")
    }
    let location =
      representative.locationName ?? "Location unresolved".localizedUI
    parts.append(
      representative.isAtProductionLocation
        ? location
        : AppLocalization.format("%@ (other location)", location)
    )
    if let runs = representative.runs {
      parts.append(
        runs == 1
          ? "1 run".localizedUI
          : AppLocalization.format("%@ runs", runs.formatted())
      )
    } else {
      parts.append("unlimited runs".localizedUI)
    }
    parts.append(
      "ME \(representative.materialEfficiency.map(String.init) ?? "?")"
    )
    parts.append("TE \(representative.timeEfficiency.map(String.init) ?? "?")")
    if let priceText = representative.priceText {
      parts.append(priceText)
    }
    return parts.joined(separator: " · ")
  }
}

enum ConcreteBlueprintSourceMenu {
  /// Merges candidates that agree in location, runs, ME, TE and price while
  /// keeping the incoming order (production location first) deterministic.
  static func choices(
    _ candidates: [ConcreteBlueprintSourceCandidate]
  ) -> [ConcreteBlueprintSourceChoice] {
    var order: [String] = []
    var sourcesByKey: [String: [BlueprintSourceReference]] = [:]
    var representativeByKey: [String: ConcreteBlueprintSourceCandidate] = [:]
    for candidate in candidates {
      let key = groupKey(candidate)
      if sourcesByKey[key] == nil {
        order.append(key)
        representativeByKey[key] = candidate
      }
      sourcesByKey[key, default: []].append(candidate.source)
    }
    return order.compactMap { key in
      guard let sources = sourcesByKey[key], let first = sources.first,
        let representative = representativeByKey[key]
      else { return nil }
      return ConcreteBlueprintSourceChoice(
        id: first.stableID,
        sources: sources,
        representative: representative
      )
    }
  }

  static func selectedChoiceID(
    preferredSources: [BlueprintSourceReference]?,
    in choices: [ConcreteBlueprintSourceChoice]
  ) -> String? {
    guard let preferred = preferredSources?.first else { return nil }
    return choices.first { $0.sources.contains(preferred) }?.id
  }

  private static func groupKey(
    _ candidate: ConcreteBlueprintSourceCandidate
  ) -> String {
    // Typed parts keep the expression cheap for the CI type checker.
    let kind: String = candidate.source.isOriginal ? "original" : "copy"
    let place: String = candidate.isAtProductionLocation ? "exact" : "other"
    let location: String = candidate.locationName ?? ""
    let runs: String = candidate.runs.map { String($0) } ?? "unlimited"
    let me: String = candidate.materialEfficiency.map { String($0) } ?? "?"
    let te: String = candidate.timeEfficiency.map { String($0) } ?? "?"
    let price: String = candidate.priceText ?? ""
    let parts: [String] = [kind, place, location, runs, me, te, price]
    return parts.joined(separator: "|")
  }
}

/// Sortable columns of the purchase-location hint table (P12).
enum PurchaseLocationHintColumn: Int, CaseIterable, Hashable {
  case material
  case quantity
  case location
  case unitPrice
  case mainHubUnitPrice
  case difference
}

enum PurchaseLocationHintSorting {
  /// Typed values; unknown values follow known ones ascending and precede
  /// them descending; the type ID is the stable final tie-breaker.
  static func sorted(
    _ hints: [MaterialPurchaseLocationHint],
    by sort: AppTableSortDescriptor<PurchaseLocationHintColumn>
  ) -> [MaterialPurchaseLocationHint] {
    func compare<Value: Comparable>(_ lhs: Value?, _ rhs: Value?) -> Bool? {
      switch (lhs, rhs) {
      case (let lhs?, let rhs?):
        guard lhs != rhs else { return nil }
        return sort.direction.orders(lhs, before: rhs)
      case (nil, nil): return nil
      case (nil, _): return sort.direction == .descending
      case (_, nil): return sort.direction == .ascending
      }
    }
    return hints.sorted { lhs, rhs in
      let ordered: Bool?
      switch sort.column {
      case .material:
        ordered = compare(lhs.item.name.lowercased(), rhs.item.name.lowercased())
      case .quantity:
        ordered = compare(lhs.item.quantity, rhs.item.quantity)
      case .location:
        ordered = compare(
          lhs.location?.name.lowercased(),
          rhs.location?.name.lowercased()
        )
      case .unitPrice:
        ordered = compare(lhs.unitPrice, rhs.unitPrice)
      case .mainHubUnitPrice:
        ordered = compare(lhs.mainHubUnitPrice, rhs.mainHubUnitPrice)
      case .difference:
        ordered = compare(lhs.priceDifferencePerUnit, rhs.priceDifferencePerUnit)
      }
      return ordered ?? (lhs.item.typeID < rhs.item.typeID)
    }
  }
}

/// Mineral and moon-material purchase-location hints inside the Planner
/// shopping list (HUB_CHANCEN_PLAN P12). It reads the already prepared
/// analyses, starts no ESI request and never changes the Main-Hub plan costs.
struct PlannerPurchaseLocationHintPanel: View {
  let items: [EVEShoppingListItem]
  let onCopy: (EVEMultibuyExport) -> Void
  @Environment(RuntimeState.self) private var runtime
  @State private var sort = AppTableSortDescriptor(
    column: PurchaseLocationHintColumn.material,
    direction: .ascending
  )

  var body: some View {
    let hints = MaterialPurchaseLocationHints.project(
      items: items,
      recommendations: runtime.mineralPurchaseRecommendations
        + runtime.moonMaterialRecommendations
    )
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Label("Purchase-location hint · minerals and moon materials", systemImage: "mappin.and.ellipse")
        .appFont(.headline)
      Text(
        "Decision aid from the mineral and moon-material purchase analyses. The plan costs above stay based on the Main Hub; no ESI request is started."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      analysisStatus(
        title: "Minerals",
        refreshedAt: runtime.mineralPurchaseAnalysis?.refreshedAt,
        isCurrent: runtime.hasCurrentMineralPurchaseAnalysis
      )
      analysisStatus(
        title: "Moon materials",
        refreshedAt: runtime.moonMaterialAnalysis?.refreshedAt,
        isCurrent: runtime.hasCurrentMoonMaterialAnalysis
      )
      if hints.isEmpty {
        Text(
          runtime.mineralPurchaseAnalysis == nil
            && runtime.moonMaterialAnalysis == nil
            ? "Analysis not loaded"
            : "No mineral or moon material is on this shopping list."
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      } else {
        table(PurchaseLocationHintSorting.sorted(hints, by: sort))
        HStack(spacing: DesignTokens.spacingSM) {
          ForEach(
            MaterialPurchaseLocationHints.multibuyGroups(hints),
            id: \.location.id
          ) { group in
            Button {
              onCopy(group.export)
            } label: {
              Label(
                AppLocalization.format("Copy Multibuy · %@", group.location.name),
                systemImage: "doc.on.doc"
              )
            }
            .buttonStyle(.bordered)
            .help("Copies the lines recommended for this location in the EVE Multibuy format.")
          }
        }
      }
    }
    .padding(DesignTokens.spacingMD)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.badgeRadius))
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("planner.shopping-list.purchase-location-hint")
  }

  private func analysisStatus(
    title: LocalizedStringKey,
    refreshedAt: Date?,
    isCurrent: Bool
  ) -> some View {
    HStack(spacing: DesignTokens.spacingSM) {
      Text(title).appFont(.caption.weight(.semibold))
      if let refreshedAt {
        Text(
          AppLocalization.format(
            isCurrent ? "Updated %@" : "Outdated · %@",
            refreshedAt.formatted(date: .abbreviated, time: .shortened)
          )
        )
        .appFont(.caption)
        .foregroundStyle(isCurrent ? DesignTokens.textSecondary : DesignTokens.caution)
      } else {
        Text("Analysis not loaded")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
      }
    }
  }

  private func table(_ hints: [MaterialPurchaseLocationHint]) -> some View {
    Grid(
      alignment: .leading,
      horizontalSpacing: DesignTokens.spacingLG,
      verticalSpacing: DesignTokens.spacingSM
    ) {
      GridRow {
        SortableTableHeader(title: "Material", column: .material, sort: $sort)
        SortableTableHeader(title: "Quantity", column: .quantity, sort: $sort)
        SortableTableHeader(title: "Purchase location", column: .location, sort: $sort)
        SortableTableHeader(title: "Unit price there", column: .unitPrice, sort: $sort)
        SortableTableHeader(title: "Main Hub unit price", column: .mainHubUnitPrice, sort: $sort)
        SortableTableHeader(title: "Difference per unit", column: .difference, sort: $sort)
      }
      .appFont(.caption.bold())
      .foregroundStyle(DesignTokens.textSecondary)
      Divider()
      ForEach(hints) { hint in
        GridRow {
          EVEItemText(value: hint.item.name, typeID: hint.item.typeID, font: .caption)
          Text(hint.item.quantity.formatted())
            .appFont(.caption.monospacedDigit())
          if let location = hint.location {
            EVEEntityText(value: location.name, font: .caption)
          } else {
            Text("No fresh offer")
              .appFont(.caption)
              .foregroundStyle(DesignTokens.caution)
          }
          Text(Self.formatISK(hint.unitPrice))
            .appFont(.caption.monospacedDigit())
          Text(Self.formatISK(hint.mainHubUnitPrice))
            .appFont(.caption.monospacedDigit())
          Text(Self.formatSignedISK(hint.priceDifferencePerUnit))
            .appFont(.caption.monospacedDigit())
            .foregroundStyle(
              (hint.priceDifferencePerUnit ?? 0) < 0
                ? DesignTokens.positive : DesignTokens.textSecondary
            )
        }
      }
    }
  }

  private static func formatISK(_ value: Double?) -> String {
    guard let value, value.isFinite else { return "—" }
    return value.formatted(
      .currency(code: "ISK")
        .locale(AppLocalization.currentLanguage.locale)
        .grouping(.automatic)
        .precision(.fractionLength(0...2))
    )
  }

  private static func formatSignedISK(_ value: Double?) -> String {
    guard let value, value.isFinite else { return "—" }
    let formatted = formatISK(abs(value))
    return value > 0 ? "+\(formatted)" : value < 0 ? "−\(formatted)" : formatted
  }
}

/// Sortable estimated schedule of the Planner's split job pieces.
struct PlannerJobScheduleTable: View {
  let entries: [IndustryScheduleEntry]
  @State private var order = [KeyPathComparator(\PlannerJobScheduleRow.start)]

  private var rows: [PlannerJobScheduleRow] {
    entries.map(PlannerJobScheduleRow.init)
      .sorted(using: order + [KeyPathComparator(\PlannerJobScheduleRow.id)])
  }

  var body: some View {
    Table(rows, sortOrder: $order) {
      TableColumn("Product", value: \.nameKey) { row in
        if let name = row.entry.name, let typeID = row.entry.typeID {
          EVEItemText(value: name, typeID: typeID, lineLimit: 1, iconSize: 18)
        } else if let name = row.entry.name {
          EVEEntityText(value: name, lineLimit: 1)
        } else {
          Text(
            row.entry.typeID.map {
              AppLocalization.format("Unresolved type %lld", $0)
            } ?? AppLocalization.text("Unresolved")
          )
          .foregroundStyle(DesignTokens.caution)
        }
      }
      TableColumn("Activity", value: \.activityRank) { row in
        Text(row.activityName)
      }
      TableColumn("Runs", value: \.runs) { row in
        Text(row.entry.runs.formatted()).monospacedDigit()
      }
      TableColumn("Piece", value: \.piece) { row in
        Text("\(row.entry.piece) / \(row.entry.pieceCount)").monospacedDigit()
      }
      TableColumn("Start", value: \.start) { row in
        Text(PlannerView.formatJobDuration(row.start)).monospacedDigit()
      }
      TableColumn("Finish", value: \.finish) { row in
        Text(PlannerView.formatJobDuration(row.finish)).monospacedDigit()
      }
      TableColumn("Duration", value: \.duration) { row in
        Text(PlannerView.formatJobDuration(row.duration)).monospacedDigit()
      }
    }
    .frame(minHeight: 260, idealHeight: 360)
    Text(
      "Start and finish are offsets from the start of the plan. The pieces are the jobs of the production job list."
    )
    .appFont(.caption)
    .foregroundStyle(DesignTokens.textSecondary)
  }
}

struct PlannerJobScheduleRow: Identifiable {
  /// Missing names sort after known names in ascending order.
  struct NameKey: Comparable {
    let name: String?

    static func < (lhs: NameKey, rhs: NameKey) -> Bool {
      switch (lhs.name, rhs.name) {
      case let (left?, right?):
        left.localizedStandardCompare(right) == .orderedAscending
      case (.some, .none): true
      default: false
      }
    }
  }

  let entry: IndustryScheduleEntry
  var id: Int { entry.id }
  var nameKey: NameKey { NameKey(name: entry.name) }
  /// Documented rank: manufacturing, reaction, copying, research, invention.
  var activityRank: Int {
    IndustrySlotActivity.allCases.firstIndex(of: entry.activity) ?? 0
  }
  var runs: Int { entry.runs }
  var piece: Int { entry.piece }
  var start: Int64 { entry.startSeconds }
  var finish: Int64 { entry.finishSeconds }
  var duration: Int64 { entry.durationSeconds }

  var activityName: String {
    switch entry.activity {
    case .manufacturing: AppLocalization.text("Manufacturing")
    case .reaction: AppLocalization.text("Reactions")
    case .copying: AppLocalization.text("Copying")
    case .research: AppLocalization.text("Research")
    case .invention: AppLocalization.text("Invention")
    }
  }
}

/// Owner-facing reason for a failed EVE SSO or ESI step, shared by the
/// character settings and the batch synchronization. Never contains token
/// content.
@MainActor
enum EVEConnectionErrorText {
  static func message(for error: Error) -> String {
    if case AuthError.unexpectedCharacter(
      let expected,
      let received
    ) = error {
      return
        "The wrong EVE character was selected (expected \(expected), received \(received)). No token was saved."
    }
    if let authError = error as? AuthError {
      switch authError {
      case .missingClientID, .invalidClientID:
        return AppLocalization.text(
          "The EVE client ID is missing or invalid."
        )
      case .noStoredAuthorization:
        return AppLocalization.text(
          "The local EVE authorization is missing. Authorize this character again."
        )
      case .tokenExchangeFailed(let status):
        return String(
          format: AppLocalization.text(
            "EVE SSO rejected the token request (HTTP %lld)."
          ),
          Int64(status)
        )
      case .keychain(_), .keychainFallback:
        return AppLocalization.text(
          "The EVE refresh token could not be read from the macOS Keychain. Use Update permissions for this character; Sync and Sync all cannot replace a missing or inaccessible token."
        )
      case .callbackDenied(_):
        return AppLocalization.text(
          "EVE SSO authorization was cancelled or denied."
        )
      case .invalidIdentityToken:
        return AppLocalization.text(
          "EVE SSO returned an identity token that could not be verified."
        )
      default:
        return AppLocalization.text(
          "EVE SSO authorization could not be completed."
        )
      }
    }
    if let esiError = error as? ESIError {
      switch esiError {
      case .rateLimited(_):
        return AppLocalization.text(
          "EVE ESI is rate-limiting requests. Wait briefly and try again."
        )
      case .server(_):
        return AppLocalization.text(
          "EVE ESI reported a temporary server error."
        )
      case .forbidden, .missingScope(_), .authorizationRequired:
        return AppLocalization.text(
          "EVE ESI rejected the authorization or a required permission is missing."
        )
      case .cancelled:
        return AppLocalization.text("Synchronization was cancelled.")
      default:
        return AppLocalization.text(
          "EVE ESI data could not be synchronized."
        )
      }
    }
    if let urlError = error as? URLError {
      switch urlError.code {
      case .timedOut:
        return AppLocalization.text(
          "The EVE service did not respond in time. Check the CCP status and try again."
        )
      case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost,
        .networkConnectionLost:
        return AppLocalization.text(
          "The EVE service is currently unreachable. Check the network and CCP status."
        )
      default:
        break
      }
    }
    return AppLocalization.text(
      "The EVE connection failed for an unknown reason."
    )
  }
}

private struct PlannerBlueprintBasis {
  let tree: ManufacturingProductionTreeSnapshot
  let supplyPlans: [Int64: BlueprintSupplyPlan]
  let allocations: [Int64: IndustryBlueprintCostAllocation]
  let formulaShipments: [PlannerFormulaShipment]
}

extension PlannerBlueprintBasis: PlannerCalculationBasis {
  var allocatedBlueprintTypeIDs: Set<Int64> { Set(allocations.keys) }
  var selectedPlan: IndustryPlanSnapshot { tree.selectedPlan }
}

private struct PlannerAutomaticCalculationKey: Equatable {
  var input: String
  var purchaseLocationIDs: Set<UUID>
  var stockIdentity: String
  var stockSelection: String
  var basisIdentity: String
  var manualDecisions: PlannerManualDecisions
  var blueprintCosts: [Int64: String]
  var blueprintEfficiencies: [Int64: IndustryProductionEfficiency]
  var ownedEfficiencyOptions: [Int64: String]
  var handedOffBlueprintTypeIDs: Set<Int64>
  var jobSplitting: IndustryJobSplitting
  var logisticsChargeMode: LogisticsContractChargeMode
  var productCharacters: [String: Int64]
}

/// Title and explanation of the Planner's material card. It names the Main Hub
/// only while every bought unit comes from there; purchases at the Home Hub or
/// another selected location were labelled Main Hub before (29.11.2026).
enum PlannerMaterialCardText {
  static let mainHubTitle = "Material replacement (Main Hub)"
  static let selectedTitle = "Selected material procurement"
  static let mainHubExplanation =
    "The current Main Hub purchase value of the inputs bought for this plan."
  static let selectedExplanation =
    "The current purchase value of the inputs bought for this plan at the selected purchase locations. Purchasing shows where each input is bought."

  /// `true` without any recorded purchase location (older plans, nothing
  /// bought); `false` when the Main Hub is unknown but other locations exist.
  static func boughtOnlyAtMainHub(
    materials: [MaterialRequirement],
    mainHub: ProcurementLocation?
  ) -> Bool {
    let locations = materials.flatMap { $0.purchaseAllocations ?? [] }
      .filter { $0.quantity > 0 }
      .map(\.location)
    guard !locations.isEmpty else { return true }
    guard let mainHub else { return false }
    return locations.allSatisfy { $0.representsSameLocation(as: mainHub) }
  }

  static func title(
    materials: [MaterialRequirement],
    usesRefining: Bool,
    hasValuationSources: Bool,
    mainHub: ProcurementLocation?
  ) -> String {
    !usesRefining && !hasValuationSources
      && boughtOnlyAtMainHub(materials: materials, mainHub: mainHub)
      ? mainHubTitle : selectedTitle
  }

  static func purchasedExplanation(
    materials: [MaterialRequirement],
    mainHub: ProcurementLocation?
  ) -> String {
    boughtOnlyAtMainHub(materials: materials, mainHub: mainHub)
      ? mainHubExplanation : selectedExplanation
  }
}
