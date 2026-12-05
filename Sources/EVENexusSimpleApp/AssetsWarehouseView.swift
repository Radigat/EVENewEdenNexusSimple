import EVENexusCore
import SwiftData
import SwiftUI

enum AssetInventoryViewMode: String, CaseIterable, Sendable {
  case allItems
  case productionWarehouse
}

struct AssetsWarehouseView: View {
  let mode: AssetInventoryViewMode

  var body: some View {
    switch mode {
    case .allItems:
      AssetInventoryContent(mode: mode, reservations: .stockUnavailable)
    case .productionWarehouse:
      ProductionWarehouseInventory()
    }
  }
}

private struct ProductionWarehouseInventory: View {
  @Query(filter: #Predicate<StoredPlan> { $0.isActive })
  private var activePlans: [StoredPlan]
  @State private var prepared = PreparedPlanReservations.empty

  var body: some View {
    let source = OpportunityWarehouseInputs.planPayloads(activePlans)
    AssetInventoryContent(
      mode: .productionWarehouse,
      reservations: WarehousePlanningAvailability(
        prepared: prepared, source: source, fetchFailed: _activePlans.fetchError != nil
      )
    )
    .task(id: source) {
      guard prepared.source != source else { return }
      let next = await StoredPlanReservationProjection.prepare(payloads: source)
      guard !Task.isCancelled else { return }
      prepared = next
    }
  }
}

enum WarehousePlanningAvailability {
  case loading
  case stockUnavailable
  case plansUnavailable
  case ready([Int64: Int64])

  init(prepared: PreparedPlanReservations, source: [StoredPlanSnapshotPayload], fetchFailed: Bool) {
    if fetchFailed {
      self = .plansUnavailable
    } else if prepared.source != source {
      self = .loading
    } else if prepared.invalidSnapshotCount > 0 {
      self = .plansUnavailable
    } else {
      self = .ready(prepared.quantities)
    }
  }

  func quantity(for stock: WarehouseStockLine) -> Int64? {
    guard case .ready(let reserved) = self else { return nil }
    return max(0, stock.allocatableQuantity - max(0, reserved[stock.typeID, default: 0]))
  }

  func display(_ stock: WarehouseStockLine) -> String {
    if let quantity = quantity(for: stock) { return quantity.formatted() }
    if case .loading = self { return "…" }
    return "—"
  }

  func orders(
    _ lhs: WarehouseStockLine, before rhs: WarehouseStockLine, by direction: AppTableSortDirection
  ) -> Bool? {
    guard let left = quantity(for: lhs), let right = quantity(for: rhs), left != right
    else { return nil }
    return direction.orders(left, before: right)
  }

  var notice: LocalizedStringKey? {
    switch self {
    case .loading: "Preparing plannable quantities…"
    case .stockUnavailable: "Plannable quantities require complete inventory and minimum-stock data."
    case .plansUnavailable: "Plannable quantities are unavailable because active plan reservations could not be read."
    case .ready: nil
    }
  }
}

private struct AssetInventoryContent: View {
  let mode: AssetInventoryViewMode
  let reservations: WarehousePlanningAvailability

  @Environment(RuntimeState.self) private var runtime
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \StoredCharacter.characterName)
  private var characters: [StoredCharacter]
  @Query(sort: \StoredStockTarget.typeName)
  private var stockTargets: [StoredStockTarget]

  @AppStorage("asset.inventory.organization", store: AppDefaults.store)
  private var inventoryOrganizationRawValue =
    AssetInventoryOrganization.alphabetical.rawValue
  @AppStorage(
    "asset.inventory.include-corporation-hangars",
    store: AppDefaults.store
  )
  private var includeCorporationHangars = false
  @State private var typeNames: [Int64: String] = [:]
  @State private var typeClassifications: [Int64: IndustryItemClassification] = [:]
  @State private var locationNames: [Int64: String] = [:]
  @State private var selectedTargetItem: ItemTypeSearchResult?
  @State private var inventoryFilter = ""
  @State private var targetQuantity: Int64 = 0
  @State private var targetError: String?
  @State private var isResolvingNames = false
  @State private var isPreparingWarehouse = false
  @State private var preparedAssetIdentity: String?
  @State private var hasCompleteProductionStock = false
  @State private var isStoragePositionExplanationExpanded = false
  @State private var warehouse = AssetWarehouse(inventories: [])
  @State private var inventoryCount = 0
  @State private var ownerStatuses: [PreparedAssetOwnerStatus] = []
  @State private var factualQuantities: [Int64: Int64] = [:]
  @State private var totalUnits: Int64 = 0
  @State private var expandedLocationIDs = Set<Int64>()
  @State private var expandedOwnerKeys = Set<AssetWarehouseOwnerContentKey>()
  @State private var ownerRowsByKey:
    [AssetWarehouseOwnerContentKey: [AssetWarehouseOwnerContentLine]] = [:]
  @State private var ownerSectionsByKey:
    [AssetWarehouseOwnerContentKey: [AssetWarehouseOwnerContentSection]] = [:]
  @State private var stockTargetSort = AppTableSortDescriptor(
    column: StockTargetSortColumn.item,
    direction: .ascending
  )
  @State private var ownerContentSort = AppTableSortDescriptor(
    column: OwnerContentSortColumn.item,
    direction: .ascending
  )

  var body: some View {
    let assetIdentity = assetProjectionIdentity
    let planning = planningAvailability(for: assetIdentity)
    ScrollView {
      VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
        HStack(alignment: .firstTextBaseline) {
          VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
            Text(viewTitle.localizedUI)
              .appFont(.largeTitle.bold())
              .nexusPageTitle()
            Text(viewDescription.localizedUI)
              .foregroundStyle(DesignTokens.textSecondary)
          }
          Spacer()
          if isPreparingWarehouse || isResolvingNames {
            ProgressView()
              .controlSize(.small)
          }
        }

        warehouseSummary
        inventoryFilterPanel
        if mode == .productionWarehouse {
          targetStockPanel(planning)
        }
        warehouseLocations(planning)
      }
      .padding(DesignTokens.spacingLG)
    }
    .navigationTitle(AppLocalization.text(viewTitle))
    .task(id: assetIdentity) {
      await prepareWarehouse(identity: assetIdentity)
    }
    .task(id: nameResolutionIdentity) {
      await resolveNames()
    }
    .task(id: inventoryOrganizationRawValue) {
      await organizeOwnerRows()
    }
    .onChange(of: inventoryFilter) { _, _ in
      expandFilteredResults()
    }
  }

  private var inventoryFilterPanel: some View {
    Panel(title: "Display & filter") {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .center, spacing: DesignTokens.spacingMD) {
          Text("Arrange items")
            .appFont(.subheadline.weight(.semibold))
          inventoryOrganizationPicker
            .pickerStyle(.segmented)
            .frame(maxWidth: 520)
          Spacer()
        }

        HStack(alignment: .center, spacing: DesignTokens.spacingMD) {
          Text("Arrange items")
            .appFont(.subheadline.weight(.semibold))
          Spacer(minLength: DesignTokens.spacingSM)
          inventoryOrganizationPicker
            .pickerStyle(.menu)
            .labelsHidden()
        }
      }
      .accessibilityIdentifier("warehouse.inventory-organization")

      Text(
        "Group and main group use the hierarchy from the active SDE catalog. Unresolved types remain visible under Unclassified."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)

      Divider()

      Toggle(
        "Show corporation hangars",
        isOn: $includeCorporationHangars
      )
      .toggleStyle(.switch)
      .accessibilityIdentifier("warehouse.include-corporation-hangars")
      Text(
        "When enabled, synchronized corporation assets are added to both All items and Warehouse. EVE requires a newly authorized character with the Director role."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)

      Divider()

      HStack(spacing: DesignTokens.spacingSM) {
        TextField("Filter item name", text: $inventoryFilter)
          .textFieldStyle(.roundedBorder)
          .accessibilityIdentifier("warehouse.inventory-filter")
        if !inventoryFilter.isEmpty {
          Button {
            inventoryFilter = ""
          } label: {
            Image(systemName: "xmark.circle.fill")
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Clear item filter")
        }
      }
      Text(
        "Enter at least 3 letters. Matching locations and characters open automatically."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  private var inventoryOrganizationPicker: some View {
    Picker(
      "Arrange items",
      selection: inventoryOrganizationBinding
    ) {
      ForEach(AssetInventoryOrganization.allCases) { organization in
        Text(organizationLabel(organization).localizedUI)
          .tag(organization)
      }
    }
  }

  private var warehouseSummary: some View {
    Panel(title: mode == .allItems ? "All synchronized items" : "Production warehouse") {
      if mode == .productionWarehouse {
        productionScopeSummary
        Divider()
      }
      if warehouse.locations.isEmpty {
        Label(
          emptyInventoryMessage.localizedUI,
          systemImage: "shippingbox"
        )
        .foregroundStyle(DesignTokens.caution)
      } else {
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 130, maximum: 220), alignment: .leading)],
          alignment: .leading,
          spacing: DesignTokens.spacingSM
        ) {
          summaryMetric("Locations", value: warehouse.locations.count.formatted())
          summaryMetric("Asset owners", value: inventoryCount.formatted())
          summaryMetric("Item types", value: factualQuantities.count.formatted())
          summaryMetric("Units", value: totalUnits.formatted())
        }
        if warehouse.stockRelevantSourceStates.contains(where: { $0 != .fresh }) {
          Label(
            "At least one asset-owner snapshot is partial, stale, forbidden or unavailable. Its state remains visible under the owner.",
            systemImage: "exclamationmark.triangle.fill"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
        }
        if !warehouse.unresolvedLocationIDs.isEmpty {
          Label(
            "\(warehouse.unresolvedLocationIDs.count) nested or unresolved location \(warehouse.unresolvedLocationIDs.count == 1 ? "reference is" : "references are") excluded from allocatable stock.",
            systemImage: "questionmark.diamond.fill"
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
        }
        if let nameGaps = warehouse.structureNameGaps, !nameGaps.isEmpty {
          structureNameGapNote(nameGaps)
        }
        Text(summaryExplanation.localizedUI)
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
      if !includeCorporationHangars {
        Label(
          "Corporation hangars are excluded by the switch.",
          systemImage: "building.2.crop.circle"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      } else {
        corporationAssetStatus
      }
      FullWidthDisclosure(isExpanded: $isStoragePositionExplanationExpanded) {
        Label("What does storage position mean?", systemImage: "info.circle")
      } content: {
        Text(
          "The storage position is the raw ESI location flag: it describes where EVE placed an item inside its parent inventory. It is not an access permission and does not change the counted quantity. Hangar means the personal item hangar; AutoFit normally marks an item inside a container; Unlocked or Locked describes the locking state inside an audit-log container. Other values identify cargo holds, fitting slots or specialized bays."
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
        .padding(.top, DesignTokens.spacingXS)
      }
    }
  }

  @ViewBuilder
  private var productionScopeSummary: some View {
    let scope = runtime.productionBasis.productionWarehouseScope
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Label(
        "Combined assigned production locations",
        systemImage: "point.3.connected.trianglepath.dotted"
      )
      .appFont(.subheadline.weight(.semibold))
      ForEach(scope.locations) { location in
        HStack(alignment: .firstTextBaseline) {
          EVEEntityText(value: location.structureName)
          Text(verbatim: "·")
            .foregroundStyle(DesignTokens.textSecondary)
          EVEEntityText(value: location.solarSystemName)
          Spacer()
          Text(
            location.activities.map(\.displayName).sorted()
              .map(\.localizedUI).joined(separator: " · ")
          )
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      if !scope.unresolvedActivities.isEmpty {
        Label(
          "Some configured production activities have no exact assigned station or player structure and are excluded from allocatable stock.",
          systemImage: "exclamationmark.triangle.fill"
        )
        .appFont(.caption)
        .foregroundStyle(DesignTokens.caution)
      }
      Text(
        "Manufacturing stock comes from the selected manufacturing facilities; reaction, invention, copying and research stock comes from their separately assigned facilities. Main Hub market inventory is not part of this Warehouse."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
    }
  }

  @ViewBuilder
  private var corporationAssetStatus: some View {
    let statuses = ownerStatuses.filter { $0.ownerKind == .corporation }
    if statuses.isEmpty {
      if hasCharacterWithCorporationScopes {
        Label(
          "Corporation permissions are present, but no corporation-asset snapshot is stored yet. Synchronize the authorized character in Characters.",
          systemImage: "arrow.triangle.2.circlepath"
        )
        .foregroundStyle(DesignTokens.caution)
      } else {
        Label(
          "Corporation assets need updated EVE SSO permissions. In Characters, use Update permissions for a Director and then synchronize.",
          systemImage: "key.horizontal"
        )
        .foregroundStyle(DesignTokens.caution)
      }
    } else if statuses.contains(where: {
      $0.diagnostics.contains("esi.corporation-assets.director-required")
    }) {
      Label(
        "EVE did not confirm the Director role. Corporation hangars remain unavailable and are not treated as empty.",
        systemImage: "person.badge.shield.checkmark"
      )
      .foregroundStyle(DesignTokens.caution)
    } else if statuses.contains(where: { !$0.hasSnapshot }) {
      Label(
        "At least one corporation-asset refresh is forbidden or unavailable. No empty hangar is inferred from that failure.",
        systemImage: "exclamationmark.triangle.fill"
      )
      .foregroundStyle(DesignTokens.caution)
    } else {
      Label(
        "Corporation hangars are included as separate asset owners.",
        systemImage: "building.2.fill"
      )
      .foregroundStyle(
        statuses.allSatisfy { $0.state == .fresh }
          ? DesignTokens.positive : DesignTokens.caution
      )
    }
  }

  private var hasCharacterWithCorporationScopes: Bool {
    characters.contains(where: hasCorporationScopes)
  }

  private func hasCorporationScopes(_ character: StoredCharacter) -> Bool {
    guard let authorization = try? JSONDecoder().decode(
      AuthorizationSnapshot.self, from: character.authorizationSnapshot
    ) else { return false }
    return CorporationAssetSyncService.requiredScopes.isSubset(of: authorization.scopes)
  }

  private func targetStockPanel(_ planning: WarehousePlanningAvailability) -> some View {
    Panel(title: "Minimum stock & alarms") {
      Text(
        "Set the minimum quantity that should remain across the configured production locations. The planner uses only stock above this minimum. A missing quantity is the active replenishment alarm."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)

      Text("Plannable total is the quantity of this item across all included owners and production locations after minimum stock and active plan reservations.")
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      if let notice = planning.notice {
        Text(notice)
          .appFont(.caption)
          .foregroundStyle(DesignTokens.caution)
      }

      HStack(alignment: .top, spacing: DesignTokens.spacingSM) {
        WarehouseItemSearchField(selection: $selectedTargetItem)
          .accessibilityIdentifier("warehouse.target.item-search")
        TextField(
          "Target quantity",
          value: $targetQuantity,
          format: .number.locale(AppLocalization.currentLanguage.locale)
        )
        .textFieldStyle(.roundedBorder)
        .frame(width: 150)
        .accessibilityIdentifier("warehouse.target.quantity")
        Button("Add or update") {
          saveSelectedTarget()
        }
        .buttonStyle(.borderedProminent)
        .disabled(selectedTargetItem == nil || targetQuantity < 0)
      }

      if let targetError {
        Label(targetError, systemImage: "xmark.octagon.fill")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.negative)
      }

      if stockTargets.isEmpty {
        Text("No minimum quantities or stock alarms configured.")
          .foregroundStyle(DesignTokens.textSecondary)
      } else {
        let alarmCount = stockTargets.filter {
          stockLine(typeID: $0.typeID, target: $0.targetQuantity).missingToTarget > 0
        }.count
        let alarmMessage =
          alarmCount == 0
          ? "All configured minimum quantities are covered.".localizedUI
          : AppLocalization.currentLanguage == .german
            ? "\(alarmCount) Mindestbestand-\(alarmCount == 1 ? "Alarm ist" : "Alarme sind") aktiv."
            : "\(alarmCount) minimum-stock \(alarmCount == 1 ? "alarm is" : "alarms are") active."
        Label(
          alarmMessage,
          systemImage: alarmCount == 0
            ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
        )
        .foregroundStyle(
          alarmCount == 0 ? DesignTokens.positive : DesignTokens.caution
        )
        Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
          GridRow {
            stockTargetHeader("Item", column: .item)
            stockTargetHeader("In warehouse", column: .factual)
            stockTargetHeader("Target", column: .target)
            stockTargetHeader("Free above target", column: .allocatable)
            stockTargetHeader("Missing to target", column: .missing)
            stockTargetHeader("Plannable total", column: .plannable)
            Text("")
          }
          .appFont(.caption.bold())
          .foregroundStyle(DesignTokens.textSecondary)
          Divider()
          ForEach(sortedStockTargets(planning)) { target in
            StockTargetEditorRow(
              target: target,
              stock: stockLine(typeID: target.typeID, target: target.targetQuantity),
              planning: planning,
              onCommit: { quantity in
                saveMinimum(
                  typeID: target.typeID,
                  typeName: target.typeName,
                  quantity: quantity
                )
              },
              onDelete: { deleteTarget(target) }
            )
          }
        }
        .warehouseTableScrolling(minimumWidth: 820)
      }
    }
  }

  @ViewBuilder
  private func warehouseLocations(_ planning: WarehousePlanningAvailability) -> some View {
    if !warehouse.locations.isEmpty {
      VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
        if visibleLocations.isEmpty {
          Label(
            "No stored items match this filter.",
            systemImage: "magnifyingglass"
          )
          .foregroundStyle(DesignTokens.textSecondary)
        } else {
          ForEach(visibleLocations) { location in
            warehouseLocation(location, planning: planning)
          }
        }
      }
    }
  }

  private func warehouseLocation(
    _ location: AssetWarehouseLocation, planning: WarehousePlanningAvailability
  ) -> some View {
    let isExpanded = expandedLocationIDs.contains(location.id)
    let displayedOwners = visibleOwners(in: location)
    return VStack(alignment: .leading, spacing: 0) {
      FullWidthDisclosureButton(
        isExpanded: isExpanded,
        action: {
          if isExpanded {
            expandedLocationIDs.remove(location.id)
          } else {
            expandedLocationIDs.insert(location.id)
          }
        }
      ) {
        HStack(spacing: DesignTokens.spacingSM) {
          locationIcon(location)
          EVEEntityLabel(value: locationTitle(location), lineLimit: 1)
          Spacer(minLength: DesignTokens.spacingMD)
          Text(locationSummary(location))
            .appFont(.caption.monospacedDigit())
            .foregroundStyle(DesignTokens.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DesignTokens.spacingMD)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
      }
      .accessibilityIdentifier("warehouse.location.\(location.id)")
      .accessibilityLabel(
        "\(locationTitle(location)), \(locationSummary(location))"
      )
      .accessibilityValue(
        isExpanded ? "Expanded".localizedUI : "Collapsed".localizedUI
      )
      .accessibilityHint(
        "Show owners and contents at this location".localizedUI
      )

      if isExpanded {
        Divider()
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
          ForEach(displayedOwners) { owner in
            FullWidthDisclosure(
              isExpanded: ownerExpansionBinding(
                locationID: location.id,
                ownerID: owner.ownerID
              )
            ) {
              HStack {
                Label(
                  ownerDisplayName(owner),
                  systemImage: owner.ownerKind == .corporation
                    ? "building.2.fill" : "person.fill"
                )
                .appFont(.subheadline.weight(.semibold))
                freshnessBadge(owner.state)
                Spacer()
                Text(
                  ownerSummary(
                    owner,
                    locationID: location.id
                  )
                )
                .appFont(.caption.monospacedDigit())
                .foregroundStyle(DesignTokens.textSecondary)
              }
            } content: {
              ownerContents(owner, locationID: location.id, planning: planning)
                .padding(.top, DesignTokens.spacingSM)
            }
            .accessibilityIdentifier(
              "warehouse.location.\(location.id).owner.\(owner.ownerID)"
            )
            if owner.id != displayedOwners.last?.id {
              Divider()
            }
          }
        }
        .padding(DesignTokens.spacingMD)
      }
    }
    .background(DesignTokens.panel)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cardRadius))
    .overlay {
      RoundedRectangle(cornerRadius: DesignTokens.cardRadius)
        .stroke(DesignTokens.border)
    }
    .overlay(alignment: .topLeading) {
      EVEEntityText(
        value: locationTitle(location),
        lineLimit: 1,
        showsTransparentLabel: true,
        accessibilityIdentifier: "warehouse.copy-location.\(location.id)"
      )
      .padding(.leading, 48)
      .padding(.top, 10)
    }
  }

  private func ownerExpansionBinding(
    locationID: Int64,
    ownerID: Int64
  ) -> Binding<Bool> {
    let key = ownerRowsKey(locationID: locationID, ownerID: ownerID)
    return Binding(
      get: { expandedOwnerKeys.contains(key) },
      set: { isExpanded in
        if isExpanded {
          expandedOwnerKeys.insert(key)
        } else {
          expandedOwnerKeys.remove(key)
        }
      }
    )
  }

  private func ownerContents(
    _ owner: AssetWarehouseOwner,
    locationID: Int64,
    planning: WarehousePlanningAvailability
  ) -> some View {
    let key = ownerRowsKey(
      locationID: locationID,
      ownerID: owner.ownerID
    )
    let sections = ownerSectionsByKey[key] ?? []
    let displayedSections: [AssetWarehouseOwnerContentSection] =
      sections.compactMap { section -> AssetWarehouseOwnerContentSection? in
        let rows =
          activeInventoryFilter == nil
          ? section.rows : section.rows.filter(rowMatchesInventoryFilter)
        guard !rows.isEmpty else { return nil }
        return AssetWarehouseOwnerContentSection(
          title: section.title,
          rows: rows
        )
      }
    let targets = targetQuantities
    return VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      ownerContentHeader
      ForEach(displayedSections) { section in
        if let title = section.title {
          HStack {
            Text(title.localizedUI)
              .appFont(.caption.weight(.semibold))
              .foregroundStyle(DesignTokens.accent)
            Spacer()
            Text(sectionSummary(section))
              .appFont(.caption2.monospacedDigit())
              .foregroundStyle(DesignTokens.textSecondary)
          }
          .padding(.top, DesignTokens.spacingXS)
        }
        ownerContentRows(section.rows, owner: owner, targets: targets, planning: planning)
      }
    }
    .appFont(.caption)
    .warehouseTableScrolling(minimumWidth: mode == .productionWarehouse ? 720 : nil)
  }

  private var ownerContentHeader: some View {
    LazyVGrid(
      columns: ownerContentColumns,
      alignment: .leading,
      spacing: 7
    ) {
      ownerContentHeader("Item", column: .item)
      ownerContentHeader("Quantity", column: .quantity, alignment: .trailing)
      ownerContentHeader("Storage position", column: .storage)
      if mode == .productionWarehouse {
        ownerContentHeader("Minimum", column: .minimum, alignment: .trailing)
        ownerContentHeader("Plannable total", column: .plannable, alignment: .trailing)
      }
    }
    .appFont(.caption.bold())
    .foregroundStyle(DesignTokens.textSecondary)
  }

  private func ownerContentRows(
    _ rows: [AssetWarehouseOwnerContentLine],
    owner: AssetWarehouseOwner,
    targets: [Int64: Int64],
    planning: WarehousePlanningAvailability
  ) -> some View {
    LazyVGrid(
      columns: ownerContentColumns,
      alignment: .leading,
      spacing: 7
    ) {
      ForEach(sortedOwnerRows(rows, owner: owner, targets: targets, planning: planning)) { row in
        EVEItemText(
          value: typeName(row.typeID),
          typeID: row.typeID,
          lineLimit: 2
        )
        Text(row.quantity.formatted())
          .appFont(.body.monospacedDigit())
        inventoryFlagView(
          row.locationFlag,
          corporationDivisionNames: owner.corporationDivisionNames
        )
        if mode == .productionWarehouse {
          let resolvedName = typeNames[row.typeID]
          WarehouseMinimumEditor(
            currentValue: targets[row.typeID, default: 0]
          ) { quantity in
            guard let resolvedName else {
              targetError =
                "The item name is unavailable in the active SDE catalog."
              return
            }
            saveMinimum(
              typeID: row.typeID,
              typeName: resolvedName,
              quantity: quantity
            )
          }
          .id("\(row.typeID)-\(targets[row.typeID, default: 0])")
          .disabled(resolvedName == nil)
          Text(planning.display(stockLine(typeID: row.typeID, target: targets[row.typeID, default: 0])))
            .appFont(.body.monospacedDigit())
        }
      }
    }
  }

  private var ownerContentColumns: [GridItem] {
    var columns = [
      GridItem(.flexible(minimum: 180), alignment: .leading),
      GridItem(.fixed(90), alignment: .trailing),
      GridItem(.flexible(minimum: 145), alignment: .leading),
    ]
    if mode == .productionWarehouse {
      columns.append(GridItem(.fixed(105), alignment: .trailing))
      columns.append(GridItem(.fixed(105), alignment: .trailing))
    }
    return columns
  }

  private func stockTargetHeader(
    _ title: LocalizedStringKey,
    column: StockTargetSortColumn
  ) -> some View {
    SortableTableHeader(
      title: title,
      column: column,
      sort: $stockTargetSort,
      alignment: column == .item ? .leading : .trailing
    )
  }

  private func sortedStockTargets(_ planning: WarehousePlanningAvailability) -> [StoredStockTarget] {
    stockTargets.sorted { lhs, rhs in
      let lhsStock = stockLine(typeID: lhs.typeID, target: lhs.targetQuantity)
      let rhsStock = stockLine(typeID: rhs.typeID, target: rhs.targetQuantity)
      let ordered: Bool?
      switch stockTargetSort.column {
      case .item:
        ordered = compareStockTarget(lhs.typeName, rhs.typeName)
      case .factual:
        ordered = compareStockTarget(lhsStock.factualQuantity, rhsStock.factualQuantity)
      case .target:
        ordered = compareStockTarget(lhs.targetQuantity, rhs.targetQuantity)
      case .allocatable:
        ordered = compareStockTarget(
          lhsStock.allocatableQuantity,
          rhsStock.allocatableQuantity
        )
      case .missing:
        ordered = compareStockTarget(lhsStock.missingToTarget, rhsStock.missingToTarget)
      case .plannable:
        ordered = planning.orders(lhsStock, before: rhsStock, by: stockTargetSort.direction)
      }
      return ordered ?? (lhs.typeID < rhs.typeID)
    }
  }

  private func compareStockTarget<Value: Comparable>(
    _ lhs: Value,
    _ rhs: Value
  ) -> Bool? {
    guard lhs != rhs else { return nil }
    return stockTargetSort.direction.orders(lhs, before: rhs)
  }

  private func ownerContentHeader(
    _ title: LocalizedStringKey,
    column: OwnerContentSortColumn,
    alignment: Alignment = .leading
  ) -> some View {
    SortableTableHeader(
      title: title,
      column: column,
      sort: $ownerContentSort,
      alignment: alignment
    )
  }

  private func sortedOwnerRows(
    _ rows: [AssetWarehouseOwnerContentLine],
    owner: AssetWarehouseOwner,
    targets: [Int64: Int64],
    planning: WarehousePlanningAvailability
  ) -> [AssetWarehouseOwnerContentLine] {
    rows.sorted { lhs, rhs in
      let ordered: Bool?
      switch ownerContentSort.column {
      case .item:
        ordered = compareOwnerContent(typeName(lhs.typeID), typeName(rhs.typeID))
      case .quantity:
        ordered = compareOwnerContent(lhs.quantity, rhs.quantity)
      case .storage:
        ordered = compareOwnerContent(
          inventoryFlagDisplayName(
            lhs.locationFlag,
            corporationDivisionNames: owner.corporationDivisionNames
          ),
          inventoryFlagDisplayName(
            rhs.locationFlag,
            corporationDivisionNames: owner.corporationDivisionNames
          )
        )
      case .minimum:
        ordered = compareOwnerContent(
          targets[lhs.typeID, default: 0],
          targets[rhs.typeID, default: 0]
        )
      case .plannable:
        ordered = planning.orders(
          stockLine(typeID: lhs.typeID, target: targets[lhs.typeID, default: 0]),
          before: stockLine(typeID: rhs.typeID, target: targets[rhs.typeID, default: 0]),
          by: ownerContentSort.direction
        )
      }
      return ordered ?? (lhs.id < rhs.id)
    }
  }

  private func compareOwnerContent<Value: Comparable>(
    _ lhs: Value,
    _ rhs: Value
  ) -> Bool? {
    guard lhs != rhs else { return nil }
    return ownerContentSort.direction.orders(lhs, before: rhs)
  }

  private func inventoryFlagView(
    _ flag: String,
    corporationDivisionNames: [Int: String]
  ) -> some View {
    let displayName = inventoryFlagDisplayName(
      flag,
      corporationDivisionNames: corporationDivisionNames
    )
    return VStack(alignment: .leading, spacing: 1) {
      Text(displayName)
      if displayName != flag {
        Text(flag)
          .appFont(.caption2.monospaced())
          .foregroundStyle(DesignTokens.textSecondary)
      }
    }
  }

  private func inventoryFlagDisplayName(
    _ flag: String,
    corporationDivisionNames: [Int: String]
  ) -> String {
    if flag.hasPrefix("CorpSAG"),
      let division = Int(flag.dropFirst("CorpSAG".count))
    {
      let fallback = AppLocalization.format(
        "Corporation hangar %lld",
        Int64(division)
      )
      return corporationDivisionNames[division].map {
        "\(fallback) — \($0)"
      } ?? fallback
    }
    return switch flag {
    case "Hangar": "Personal hangar".localizedUI
    case "AutoFit": "Inside a container".localizedUI
    case "Unlocked": "Unlocked container contents".localizedUI
    case "Locked": "Locked container contents".localizedUI
    case "Cargo": "Cargo hold".localizedUI
    case "DroneBay": "Drone bay".localizedUI
    case "FleetHangar": "Fleet hangar".localizedUI
    case "Deliveries": "Deliveries".localizedUI
    case "CorpDeliveries": "Corporation deliveries".localizedUI
    case "OfficeFolder": "Corporation office".localizedUI
    default: flag
    }
  }

  private var inventoryOrganization: AssetInventoryOrganization {
    AssetInventoryOrganization(rawValue: inventoryOrganizationRawValue)
      ?? .alphabetical
  }

  private var inventoryOrganizationBinding: Binding<AssetInventoryOrganization> {
    Binding(
      get: { inventoryOrganization },
      set: { inventoryOrganizationRawValue = $0.rawValue }
    )
  }

  private func organizationLabel(
    _ organization: AssetInventoryOrganization
  ) -> String {
    switch organization {
    case .alphabetical: "Alphabetical"
    case .group: "Group"
    case .mainGroup: "Main group"
    }
  }

  private func sectionSummary(
    _ section: AssetWarehouseOwnerContentSection
  ) -> String {
    let typeCount = Set(section.rows.map(\.typeID)).count
    let units = section.rows.reduce(0) {
      AssetWarehouse.saturatedAdd($0, $1.quantity)
    }
    return
      "\(typeCount) \("types".localizedUI) · \(units.formatted()) \("items".localizedUI)"
  }

  /// Missing structure names never reduce stock; they are listed per owner
  /// as a note so the owner can see which characters lack structure access.
  private func structureNameGapNote(
    _ gaps: [AssetWarehouseStructureNameGap]
  ) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Label(
        "Some player-structure names are unavailable because the character has no access. Stock quantities are complete.",
        systemImage: "info.circle"
      )
      ForEach(gaps, id: \.ownerID) { gap in
        HStack(spacing: DesignTokens.spacingXS) {
          EVEEntityText(value: gap.ownerName, font: .caption)
          Text(
            AppLocalization.format(
              "%lld structure names unavailable",
              Int64(gap.count)
            )
          )
        }
        .padding(.leading, DesignTokens.spacingMD)
      }
    }
    .appFont(.caption)
    .foregroundStyle(DesignTokens.textSecondary)
    .accessibilityIdentifier("assets.warehouse.structure-name-gaps")
  }

  private func summaryMetric(_ title: String, value: String) -> some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      Text(LocalizedStringKey(title))
        .appFont(.caption)
        .foregroundStyle(DesignTokens.textSecondary)
      Text(value)
        .appFont(.title3.bold().monospacedDigit())
    }
  }

  private var viewTitle: String {
    switch mode {
    case .allItems: "All items"
    case .productionWarehouse: "Warehouse"
    }
  }

  private var viewDescription: String {
    switch mode {
    case .allItems:
      "All synchronized personal assets and, when enabled, corporation hangars at every known location. Click a location to show owners and contents."
    case .productionWarehouse:
      "Production materials from synchronized characters and, when enabled, corporation hangars at the exact facilities assigned to manufacturing, reactions, invention, copying and research. Finished ships and everything fitted to or stored inside them are excluded."
    }
  }

  private var emptyInventoryMessage: String {
    switch mode {
    case .allItems:
      "No stored asset snapshots are available. Open Characters and synchronize the connected characters."
    case .productionWarehouse:
      if runtime.productionBasis.productionWarehouseScope.locationIDs.isEmpty {
        "No exact assigned production facility is available. Open Profile and assign the station or player structure for each configured activity."
      } else {
        "No usable production materials were found at the assigned production facilities. Synchronize the connected characters to refresh this state."
      }
    }
  }

  private var summaryExplanation: String {
    switch mode {
    case .allItems:
      "This inventory is factual and includes every synchronized item, including finished ships. It is not used directly as planner stock."
    case .productionWarehouse:
      "The planner can allocate these combined factual quantities across the assigned production facilities and displayed asset owners. Configured minimum quantities remain protected."
    }
  }

  private func freshnessBadge(_ state: DataFreshness) -> some View {
    Text(LocalizedStringKey(state.rawValue.uppercased()))
      .appFont(.caption2.bold())
      .padding(.horizontal, 6)
      .padding(.vertical, 2)
      .background(freshnessColor(state).opacity(0.18))
      .foregroundStyle(freshnessColor(state))
      .clipShape(Capsule())
  }

  private func freshnessColor(_ state: DataFreshness) -> Color {
    switch state {
    case .fresh: DesignTokens.positive
    case .partial, .stale: DesignTokens.caution
    case .forbidden, .unavailable: DesignTokens.negative
    }
  }

  private func locationTitle(_ location: AssetWarehouseLocation) -> String {
    if let resolvedName = location.resolvedName,
      !resolvedName.isEmpty
    {
      return resolvedName
    }
    if let configured = runtime.productionBasis.structures.first(where: {
      $0.structureID == location.id
    }) {
      if let eveName = configured.eveStructureName,
        !eveName.isEmpty
      {
        return eveName
      }
      if !configured.name.isEmpty { return configured.name }
      return "Unknown location".localizedUI
    }
    return locationNames[location.id]
      ?? "Unknown location".localizedUI
  }

  private func locationSummary(_ location: AssetWarehouseLocation) -> String {
    if activeInventoryFilter == nil {
      let owners =
        location.owners.count == 1
        ? "owner".localizedUI : "owners".localizedUI
      return
        "\(location.owners.count) \(owners) · \(location.totalUnits.formatted()) \("items".localizedUI)"
    }
    let displayedOwners = visibleOwners(in: location)
    let displayedRows = displayedOwners.flatMap {
      visibleRows(locationID: location.id, ownerID: $0.ownerID)
    }
    let owners =
      displayedOwners.count == 1
      ? "owner".localizedUI : "owners".localizedUI
    return
      "\(displayedOwners.count) \(owners) · \(displayedRows.reduce(0) { AssetWarehouse.saturatedAdd($0, $1.quantity) }.formatted()) \("items".localizedUI)"
  }

  private func ownerSummary(
    _ owner: AssetWarehouseOwner,
    locationID: Int64
  ) -> String {
    if activeInventoryFilter == nil {
      return
        "\(Set(owner.items.map(\.typeID)).count) \("types".localizedUI) · \(owner.totalUnits.formatted()) \("items".localizedUI)"
    }
    let rows = visibleRows(locationID: locationID, ownerID: owner.ownerID)
    let units = rows.reduce(0) {
      AssetWarehouse.saturatedAdd($0, $1.quantity)
    }
    return
      "\(Set(rows.map(\.typeID)).count) \("types".localizedUI) · \(units.formatted()) \("items".localizedUI)"
  }

  @ViewBuilder
  private func locationIcon(_ location: AssetWarehouseLocation) -> some View {
    if location.kind == .structure,
      let typeID = structureTypeID(for: location),
      let url = EVETypeImageURL.icon(typeID: typeID)
    {
      AsyncImage(url: url) { phase in
        switch phase {
        case .success(let image):
          image
            .resizable()
            .scaledToFit()
        default:
          Image(systemName: "building.2.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(DesignTokens.accent)
        }
      }
      .frame(width: 24, height: 24)
      .help(typeName(typeID))
      .accessibilityHidden(true)
    } else {
      Image(systemName: locationSystemIcon(location.kind))
        .frame(width: 24, height: 24)
        .foregroundStyle(
          location.kind == .structure
            ? DesignTokens.accent : DesignTokens.textSecondary
        )
        .accessibilityHidden(true)
    }
  }

  private func locationSystemIcon(_ kind: AssetLocationKind) -> String {
    switch kind {
    case .station: "building.columns.fill"
    case .structure: "building.2.fill"
    case .solarSystem: "sparkles"
    case .item: "shippingbox.fill"
    case .unresolved: "questionmark.diamond.fill"
    }
  }

  private func structureTypeID(
    for location: AssetWarehouseLocation
  ) -> Int64? {
    location.resolvedTypeID
      ?? runtime.productionBasis.structures.first(where: {
        $0.structureID == location.id
      })?.structureTypeID
  }

  private func typeName(_ typeID: Int64) -> String {
    typeNames[typeID] ?? "Unknown item".localizedUI
  }

  private func ownerDisplayName(_ owner: AssetWarehouseOwner) -> String {
    guard owner.ownerKind == .corporation else { return owner.ownerName }
    return locationNames[owner.ownerID] ?? owner.ownerName
  }

  private func stockLine(typeID: Int64, target: Int64) -> WarehouseStockLine {
    WarehouseStockLine(
      typeID: typeID,
      factualQuantity: factualQuantities[typeID, default: 0],
      targetQuantity: target
    )
  }

  private func ownerRowsKey(
    locationID: Int64,
    ownerID: Int64
  ) -> AssetWarehouseOwnerContentKey {
    AssetWarehouseOwnerContentKey(
      locationID: locationID,
      ownerID: ownerID
    )
  }

  private var normalizedInventoryFilter: String {
    inventoryFilter.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var activeInventoryFilter: String? {
    let accepted = normalizedInventoryFilter
    guard accepted.count >= 3 || Int64(accepted) != nil else { return nil }
    return accepted
  }

  private var visibleLocations: [AssetWarehouseLocation] {
    guard activeInventoryFilter != nil else {
      return warehouse.locations
    }
    return warehouse.locations.filter {
      !visibleOwners(in: $0).isEmpty
    }
  }

  private func visibleOwners(
    in location: AssetWarehouseLocation
  ) -> [AssetWarehouseOwner] {
    guard activeInventoryFilter != nil else {
      return location.owners
    }
    return location.owners.filter {
      !visibleRows(
        locationID: location.id,
        ownerID: $0.ownerID
      ).isEmpty
    }
  }

  private func visibleRows(
    locationID: Int64,
    ownerID: Int64
  ) -> [AssetWarehouseOwnerContentLine] {
    let rows = ownerRowsByKey[
      ownerRowsKey(locationID: locationID, ownerID: ownerID),
      default: []
    ]
    guard activeInventoryFilter != nil else { return rows }
    return rows.filter(rowMatchesInventoryFilter)
  }

  private func rowMatchesInventoryFilter(
    _ row: AssetWarehouseOwnerContentLine
  ) -> Bool {
    guard let accepted = activeInventoryFilter else { return true }
    if let typeID = Int64(accepted) {
      return row.typeID == typeID
    }
    return typeName(row.typeID).localizedCaseInsensitiveContains(accepted)
  }

  private func expandFilteredResults() {
    guard activeInventoryFilter != nil else { return }
    for location in visibleLocations {
      expandedLocationIDs.insert(location.id)
      for owner in visibleOwners(in: location) {
        expandedOwnerKeys.insert(
          ownerRowsKey(
            locationID: location.id,
            ownerID: owner.ownerID
          )
        )
      }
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
    let characterPart = characters.map { character -> String in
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
    let scope = runtime.productionBasis.productionWarehouseScope
    let productionPart =
      scope.locations.map {
        "\($0.locationID):\($0.activities.map(\.rawValue).sorted().joined(separator: ","))"
      }.sorted().joined(separator: "|")
      + "|unresolved:"
      + scope.unresolvedActivities.map(\.rawValue).sorted().joined(separator: ",")
    return "\(mode)|corp:\(includeCorporationHangars)|\(characterPart)|\(productionPart)"
  }

  private var nameResolutionIdentity: String {
    let snapshotPart = warehouse.snapshotIDs.map(\.uuidString)
      .sorted()
      .joined(separator: ",")
    let targetPart = stockTargets.map(\.typeID).sorted()
      .map(String.init).joined(separator: ",")
    let typePart = factualQuantities.keys.sorted()
      .map(String.init).joined(separator: ",")
    let ownerPart = ownerStatuses.map {
      "\($0.ownerKind.rawValue):\($0.ownerID)"
    }.sorted().joined(separator: ",")
    return snapshotPart + "|" + targetPart + "|" + typePart + "|" + ownerPart
  }

  private func planningAvailability(for identity: String) -> WarehousePlanningAvailability {
    guard mode == .productionWarehouse else { return .stockUnavailable }
    guard preparedAssetIdentity == identity else { return .loading }
    guard hasCompleteProductionStock, _characters.fetchError == nil, _stockTargets.fetchError == nil
    else { return .stockUnavailable }
    return reservations
  }

  private func prepareWarehouse(identity: String) async {
    isPreparingWarehouse = true
    defer { isPreparingWarehouse = false }
    var payloads = characters.compactMap { character in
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
        contentsOf: characters.compactMap { character in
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
      identity: identity,
      payloads: payloads
    )
    guard !Task.isCancelled else { return }
    let visible: PreparedAssetWarehouse
    switch mode {
    case .allItems:
      visible = prepared
    case .productionWarehouse:
      visible = await runtime.prepareProductionWarehouse(from: prepared)
    }
    guard !Task.isCancelled else { return }
    let visibleWarehouse = visible.warehouse
    let preparedRows = await Task.detached(priority: .userInitiated) {
      visibleWarehouse.groupedOwnerContents()
    }.value
    guard !Task.isCancelled else { return }
    warehouse = visible.warehouse
    inventoryCount = visible.inventoryCount
    ownerStatuses = visible.ownerStatuses
    factualQuantities = visible.factualQuantities
    totalUnits = visible.totalUnits
    ownerRowsByKey = preparedRows
    if mode == .productionWarehouse {
      let owners = visible.ownerStatuses.filter(\.hasSnapshot)
      let people = Set(owners.filter { $0.ownerKind == .character }.map(\.ownerID))
      let corporations = Set(owners.filter { $0.ownerKind == .corporation }.map(\.ownerID))
      // A corporation can be represented by several characters. Require a
      // source for included corporations, including an authorized first sync,
      // without requiring a hangar for an unrelated character's corporation.
      let corporationSources = includeCorporationHangars ? characters.filter {
        $0.corporationAssetSnapshot != nil || hasCorporationScopes($0)
      } : []
      hasCompleteProductionStock =
        !runtime.productionBasis.productionWarehouseScope.locationIDs.isEmpty
        && !characters.isEmpty && !visible.warehouse.hasIncompleteStock
        && characters.allSatisfy { people.contains($0.characterID) }
        && (!includeCorporationHangars || (!corporationSources.isEmpty && corporationSources.allSatisfy {
          $0.corporationID.map(corporations.contains) == true
        }))
    }
    preparedAssetIdentity = identity
    await organizeOwnerRows()
  }

  private func resolveNames() async {
    isResolvingNames = true
    defer { isResolvingNames = false }
    let typeIDs = Set(factualQuantities.keys)
      .union(stockTargets.map(\.typeID))
      .union(warehouse.locations.compactMap(\.resolvedTypeID))
      .union(
        runtime.productionBasis.structures.compactMap(\.structureTypeID)
      )
    async let resolvedTypes = runtime.resolveAssetTypeNames(typeIDs)
    async let resolvedClassifications =
      runtime.resolveAssetTypeClassifications(typeIDs)
    let publicLocationIDs = Set(
      warehouse.locations.lazy
        .filter {
          $0.kind != .structure
            && $0.id < AssetLocationKind.minimumPlayerStructureID
        }
        .map(\.id)
    ).union(
      ownerStatuses.lazy
        .filter { $0.ownerKind == .corporation }
        .map(\.ownerID)
    )
    async let resolvedLocations = runtime.resolveAssetLocationNames(
      publicLocationIDs
    )
    let acceptedTypeNames = await resolvedTypes
    typeNames = acceptedTypeNames
    typeClassifications = await resolvedClassifications
    locationNames = await resolvedLocations.value ?? [:]
    await organizeOwnerRows()
    expandFilteredResults()
  }

  private func organizeOwnerRows() async {
    let acceptedOrganization = inventoryOrganization
    let acceptedRows = ownerRowsByKey
    let acceptedMetadata = typeGroupingMetadata
    let organized = await OwnerContentRowProjection.organized(
      acceptedRows,
      metadata: acceptedMetadata,
      organization: acceptedOrganization
    )
    guard !Task.isCancelled,
      acceptedOrganization == inventoryOrganization,
      acceptedRows == ownerRowsByKey
    else { return }
    ownerSectionsByKey = organized
  }

  private var typeGroupingMetadata: [Int64: AssetTypeGroupingMetadata] {
    Dictionary(
      uniqueKeysWithValues: typeNames.map { typeID, typeName in
        let classification = typeClassifications[typeID]
        return (
          typeID,
          AssetTypeGroupingMetadata(
            typeID: typeID,
            typeName: typeName,
            categoryName: classification?.categoryName,
            groupName: classification?.groupName
          )
        )
      }
    )
  }

  private func saveSelectedTarget() {
    targetError = nil
    guard let selectedTargetItem else { return }
    guard targetQuantity >= 0 else {
      targetError = "The target quantity must not be negative."
      return
    }
    saveMinimum(
      typeID: selectedTargetItem.id,
      typeName: selectedTargetItem.name,
      quantity: targetQuantity
    )
    if targetError == nil {
      targetQuantity = 0
    }
  }

  private func saveMinimum(
    typeID: Int64,
    typeName: String,
    quantity: Int64
  ) {
    targetError = nil
    let acceptedQuantity = max(0, quantity)
    let existing = stockTargets.first { $0.typeID == typeID }
    if acceptedQuantity == 0 {
      if let existing {
        modelContext.delete(existing)
      } else {
        return
      }
    } else if let existing {
      existing.typeName = typeName
      existing.targetQuantity = acceptedQuantity
      existing.updatedAt = .now
    } else {
      modelContext.insert(
        StoredStockTarget(
          typeID: typeID,
          typeName: typeName,
          targetQuantity: acceptedQuantity
        )
      )
      typeNames[typeID] = typeName
    }
    do {
      try modelContext.save()
    } catch {
      modelContext.rollback()
      targetError = error.localizedDescription
    }
  }

  private func deleteTarget(_ target: StoredStockTarget) {
    modelContext.delete(target)
    do {
      try modelContext.save()
    } catch {
      targetError = error.localizedDescription
    }
  }
}

private extension View {
  @ViewBuilder
  func warehouseTableScrolling(minimumWidth: CGFloat?) -> some View {
    if let minimumWidth {
      ScrollView(.horizontal) {
        self.containerRelativeFrame(.horizontal, alignment: .leading) { viewportWidth, _ in
          max(viewportWidth, minimumWidth)
        }
      }
    } else {
      self
    }
  }
}

private enum OwnerContentRowProjection {
  static func organized(
    _ rowsByKey: [AssetWarehouseOwnerContentKey: [AssetWarehouseOwnerContentLine]],
    metadata: [Int64: AssetTypeGroupingMetadata],
    organization: AssetInventoryOrganization
  ) async -> [AssetWarehouseOwnerContentKey: [AssetWarehouseOwnerContentSection]] {
    await Task.detached(priority: .userInitiated) {
      rowsByKey.mapValues { rows in
        AssetWarehouseContentOrganizer.sections(
          rows: rows,
          metadata: metadata,
          organization: organization
        )
      }
    }.value
  }
}

private enum StockTargetSortColumn: Hashable {
  case item
  case factual
  case target
  case allocatable
  case missing
  case plannable
}

private enum OwnerContentSortColumn: Hashable {
  case item
  case quantity
  case storage
  case minimum
  case plannable
}

private struct StockTargetEditorRow: View {
  let target: StoredStockTarget
  let stock: WarehouseStockLine
  let planning: WarehousePlanningAvailability
  let onCommit: (Int64) -> Void
  let onDelete: () -> Void

  var body: some View {
    GridRow {
      EVEItemText(value: target.typeName, typeID: target.typeID)
      Text(stock.factualQuantity.formatted())
        .appFont(.body.monospacedDigit())
      WarehouseMinimumEditor(
        currentValue: target.targetQuantity,
        onCommit: onCommit
      )
      .id("target-\(target.typeID)-\(target.targetQuantity)")
      Text(stock.allocatableQuantity.formatted())
        .appFont(.body.monospacedDigit())
      Text(stock.missingToTarget.formatted())
        .appFont(.body.monospacedDigit())
        .foregroundStyle(
          stock.missingToTarget > 0
            ? DesignTokens.caution : DesignTokens.textSecondary
        )
      Text(planning.display(stock))
        .appFont(.body.monospacedDigit())
      Button(role: .destructive, action: onDelete) {
        Image(systemName: "trash")
      }
      .buttonStyle(.plain)
      .help("Remove target quantity")
    }
  }
}

private struct WarehouseMinimumEditor: View {
  let currentValue: Int64
  let onCommit: (Int64) -> Void

  @State private var draftValue: Int64
  @FocusState private var isFocused: Bool

  init(
    currentValue: Int64,
    onCommit: @escaping (Int64) -> Void
  ) {
    self.currentValue = max(0, currentValue)
    self.onCommit = onCommit
    _draftValue = State(initialValue: max(0, currentValue))
  }

  var body: some View {
    TextField(
      "Minimum",
      value: $draftValue,
      format: .number.locale(AppLocalization.currentLanguage.locale)
    )
      .textFieldStyle(.roundedBorder)
      .multilineTextAlignment(.trailing)
      .frame(width: 105)
      .focused($isFocused)
      .onSubmit {
        isFocused = false
      }
      .onChange(of: isFocused) { wasFocused, isFocused in
        if wasFocused, !isFocused {
          commit()
        }
      }
      .onChange(of: currentValue) { _, value in
        if !isFocused {
          draftValue = max(0, value)
        }
      }
      .accessibilityHint(
        "Saved after pressing Return or leaving the field".localizedUI
      )
  }

  private func commit() {
    let accepted = max(0, draftValue)
    draftValue = accepted
    guard accepted != currentValue else { return }
    onCommit(accepted)
  }
}

private struct WarehouseItemSearchField: View {
  @Environment(RuntimeState.self) private var runtime
  @Binding var selection: ItemTypeSearchResult?

  @State private var query = ""
  @State private var results: [ItemTypeSearchResult] = []
  @State private var isSearching = false
  @State private var isShowingResults = false
  @State private var searchMessage: String?
  @State private var searchTask: Task<Void, Never>?

  var body: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      TextField("Search item name", text: $query)
        .textFieldStyle(.roundedBorder)
        .onChange(of: query) { _, value in
          if selection?.name != value {
            selection = nil
          }
          scheduleSearch(value)
        }
        .popover(isPresented: $isShowingResults, arrowEdge: .bottom) {
          searchResults
        }
      HStack {
        if let selection {
          Image(systemName: "checkmark.circle.fill")
            .foregroundStyle(DesignTokens.positive)
          EVEItemText(
            value: selection.name,
            typeID: selection.id,
            font: .caption,
            iconSize: 18
          )
        } else {
          let hint =
            query.trimmingCharacters(in: .whitespacesAndNewlines).count < 3
            ? "Enter at least 3 letters"
            : "Select the exact item from the SDE results"
          Label(
            hint.localizedUI,
            systemImage: "magnifyingglass"
          )
          .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      .appFont(.caption)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .onDisappear {
      searchTask?.cancel()
    }
  }

  @ViewBuilder
  private var searchResults: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      if isSearching {
        ProgressView("Searching SDE…")
      } else if let searchMessage {
        Label(searchMessage.localizedUI, systemImage: "info.circle")
          .foregroundStyle(DesignTokens.textSecondary)
      } else {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(results) { item in
              Button {
                selection = item
                query = item.name
                isShowingResults = false
              } label: {
                HStack(spacing: DesignTokens.spacingXS) {
                  EVEItemIcon(typeID: item.id)
                  Text(item.name)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, DesignTokens.spacingSM)
                .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              if item.id != results.last?.id {
                Divider()
              }
            }
          }
        }
      }
    }
    .padding(DesignTokens.spacingMD)
    .frame(
      width: 640,
      height: 460,
      alignment: .topLeading
    )
  }

  private func scheduleSearch(_ value: String) {
    searchTask?.cancel()
    results = []
    searchMessage = nil
    let accepted = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard accepted.count >= 3, selection?.name != accepted else {
      isSearching = false
      isShowingResults = false
      return
    }
    isSearching = true
    isShowingResults = true
    searchTask = Task {
      do {
        try await Task.sleep(for: .milliseconds(220))
        let found = try await runtime.searchAssetTypes(matching: accepted)
        try Task.checkCancellation()
        results = found
        isSearching = false
        searchMessage = found.isEmpty ? "No matching published items." : nil
      } catch is CancellationError {
        return
      } catch {
        isSearching = false
        searchMessage = "SDE item search is currently unavailable."
      }
    }
  }
}
