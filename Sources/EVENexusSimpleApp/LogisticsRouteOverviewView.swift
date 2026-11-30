import EVENexusCore
import SwiftUI

/// Route overview at the top of the logistics settings (owner decision
/// 29.11.2026): every route with its rule, the way it is actually priced and
/// the cost of an adjustable example cargo. Works on the unsaved draft.
struct LogisticsRouteOverviewPanel: View {
  @Environment(RuntimeState.self) private var runtime
  @Binding var logistics: LogisticsConfiguration

  @State private var exampleVolume: Double? = 10_000
  @State private var exampleCollateral: Double? = 1_000_000_000
  @State private var resolution: (basis: ProductionBasis, selfJumps: [LogisticsSelfJumpEntry])?
  @State private var isResolving = false
  @State private var order = [KeyPathComparator(\LogisticsRouteOverviewRow.routeKey)]

  var body: some View {
    Panel(title: "Routes") {
      Text(
        "Each route uses the cheapest matching active Jump Freighter service route; without one the own Jump Freighter jumps along the automatic DOTLAN route. A route can be limited to one of both. The example shows what the example cargo costs on every route."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
      Toggle("Include transport costs in calculations", isOn: $logistics.isEnabled)
        .accessibilityIdentifier("settings.logistics.enabled")
      Text(
        "Applies to the Planner, Hub opportunities, Reactions and the stock sale comparison. Trade always counts transport."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      Toggle("Purchases to the Home Hub", isOn: $logistics.includeInboundMaterials)
        .disabled(!logistics.isEnabled)
      HStack(spacing: DesignTokens.spacingMD) {
        Text("Example cargo")
        numberField(value: $exampleVolume, unit: "m³")
        numberField(value: $exampleCollateral, unit: "ISK")
        if isResolving {
          ProgressView().controlSize(.small)
        }
      }
      routeTable
      Picker("Main → Coalition", selection: $logistics.hubTransport.mainToCoalitionRouting) {
        Text("Via Home Hub (two legs)").tag(HubTransportRouting.viaHome)
        Text("Direct (one leg)").tag(HubTransportRouting.direct)
      }
      Picker("Coalition → Main", selection: $logistics.hubTransport.coalitionToMainRouting) {
        Text("Via Home Hub (two legs)").tag(HubTransportRouting.viaHome)
        Text("Direct (one leg)").tag(HubTransportRouting.direct)
      }
    }
    .task(id: logistics) {
      isResolving = true
      try? await Task.sleep(for: .milliseconds(400))
      guard !Task.isCancelled else { return }
      resolution = await runtime.logisticsSelfJumps(forDraft: logistics)
      isResolving = false
    }
  }

  private var rows: [LogisticsRouteOverviewRow] {
    var basis = resolution?.basis ?? runtime.productionBasis
    basis.logistics = logistics
    let priced = basis.resolvedLogistics(selfJumps: resolution?.selfJumps ?? [])
    return basis.logisticsLegKeys.enumerated().map { index, key in
      LogisticsRouteOverviewRow(
        index: index,
        key: key,
        basis: basis,
        logistics: priced,
        resolved: resolution != nil,
        exampleVolume: exampleVolume,
        exampleCollateral: exampleCollateral
      )
    }
  }

  private var routeTable: some View {
    let lines = rows.sorted(using: order + [KeyPathComparator(\LogisticsRouteOverviewRow.index)])
    return Table(lines, sortOrder: $order) {
      TableColumn("Route", value: \LogisticsRouteOverviewRow.routeKey) { row in
        routeCell(row)
      }
      .width(min: 150, ideal: 220)
      TableColumn("Rule", value: \LogisticsRouteOverviewRow.modeRank) { row in
        Picker("Rule", selection: modeBinding(row.key)) {
          Text("Automatic").tag(HubTransportMode.automatic)
          Text("Service only").tag(HubTransportMode.serviceOnly)
          Text("Own jump only").tag(HubTransportMode.selfJumpOnly)
        }
        .labelsHidden()
      }
      .width(min: 120, ideal: 140)
      TableColumn("Rush", value: \LogisticsRouteOverviewRow.rushRank) { row in
        Toggle("Rush", isOn: rushBinding(row.key))
          .labelsHidden()
          .help("Rush delivery on a Jump Freighter service route of this route.")
      }
      .width(min: 40, ideal: 50)
      TableColumn("Priced with", value: \LogisticsRouteOverviewRow.wayRank) { row in
        Text(verbatim: row.wayText)
          .foregroundStyle(row.isAvailable ? DesignTokens.textPrimary : DesignTokens.caution)
          .lineLimit(2)
          .help(row.wayText)
      }
      .width(min: 220, ideal: 380)
      TableColumn("Example", value: \LogisticsRouteOverviewRow.exampleKey) { row in
        Text(
          verbatim: row.exampleCost.map(JumpFreighterServiceFormatting.isk)
            ?? AppLocalization.text("Unavailable")
        )
        .monospacedDigit()
        .foregroundStyle(row.exampleCost == nil ? DesignTokens.textSecondary : DesignTokens.textPrimary)
      }
      .width(min: 100, ideal: 130)
    }
    .frame(height: CGFloat(min(max(lines.count, 1), 9)) * 34 + 34)
    .accessibilityIdentifier("settings.logistics.routes")
  }

  @ViewBuilder
  private func routeCell(_ row: LogisticsRouteOverviewRow) -> some View {
    switch row.key {
    case .hub(let leg):
      Text(LogisticsRouteOverviewRow.title(leg))
    case .market:
      HStack(spacing: DesignTokens.spacingXS) {
        if let name = row.originName {
          EVEEntityText(value: name, font: .body, lineLimit: 1)
        }
        Text(verbatim: "→ Home")
      }
    }
  }

  private func modeBinding(_ key: LogisticsLegKey) -> Binding<HubTransportMode> {
    Binding(
      get: {
        switch key {
        case .hub(let leg): logistics.transportSetting(for: leg).effectiveMode
        case .market(let id): logistics.marketRoute(for: id).effectiveMode
        }
      },
      set: { mode in
        switch key {
        case .hub(let leg):
          var setting = logistics.transportSetting(for: leg)
          setting.setMode(mode)
          logistics.hubTransport.set(setting)
        case .market(let id):
          var setting = logistics.marketRoute(for: id)
          setting.setMode(mode)
          logistics.setMarketRoute(setting)
        }
      }
    )
  }

  private func rushBinding(_ key: LogisticsLegKey) -> Binding<Bool> {
    Binding(
      get: {
        switch key {
        case .hub(let leg): logistics.transportSetting(for: leg).rushRequested
        case .market(let id): logistics.marketRoute(for: id).rushRequested
        }
      },
      set: { value in
        switch key {
        case .hub(let leg):
          var setting = logistics.transportSetting(for: leg)
          setting.usesRush = value ? true : nil
          if setting.mode == nil { setting.setMode(setting.effectiveMode) }
          logistics.hubTransport.set(setting)
        case .market(let id):
          var setting = logistics.marketRoute(for: id)
          setting.usesRush = value ? true : nil
          if setting.mode == nil { setting.setMode(setting.effectiveMode) }
          logistics.setMarketRoute(setting)
        }
      }
    )
  }

  private func numberField(value: Binding<Double?>, unit: String) -> some View {
    HStack(spacing: DesignTokens.spacingXS) {
      TextField(
        "0",
        value: value,
        format: .number.locale(AppLocalization.currentLanguage.locale)
      )
      .multilineTextAlignment(.trailing)
      .frame(width: DesignTokens.compactNumberWidth * 1.3)
      Text(verbatim: unit).foregroundStyle(DesignTokens.textSecondary)
    }
  }
}

/// One route of the overview with typed sort keys; an unavailable example
/// cost follows every known one in ascending order. The fixed route order is
/// the final tie-breaker.
struct LogisticsRouteOverviewRow: Identifiable {
  let index: Int
  let key: LogisticsLegKey
  let originName: String?
  let mode: HubTransportMode
  let rushRequested: Bool
  let wayText: String
  let wayRank: Int
  let isAvailable: Bool
  let exampleCost: Double?

  var id: Int { index }
  var routeKey: String {
    switch key {
    case .hub(let leg): "0 \(Self.order(leg)) \(leg.rawValue)"
    case .market: "1 \((originName ?? "").localizedLowercase)"
    }
  }
  var modeRank: Int {
    switch mode {
    case .automatic: 0
    case .serviceOnly: 1
    case .selfJumpOnly: 2
    }
  }
  var rushRank: Int { rushRequested ? 1 : 0 }
  var exampleKey: MissingLast<Double> { MissingLast(value: exampleCost) }

  init(
    index: Int,
    key: LogisticsLegKey,
    basis: ProductionBasis,
    logistics: LogisticsConfiguration,
    resolved: Bool,
    exampleVolume: Double?,
    exampleCollateral: Double?
  ) {
    self.index = index
    self.key = key
    let endpoints = basis.logisticsEndpoints(for: key)
    if case .market = key {
      originName = endpoints?.origin.location.name
    } else {
      originName = nil
    }
    let pricing: LogisticsLegPricing
    switch key {
    case .hub(let leg):
      let setting = logistics.transportSetting(for: leg)
      mode = setting.effectiveMode
      rushRequested = setting.rushRequested
      pricing = logistics.legPricing(for: leg)
    case .market(let id):
      let setting = logistics.marketRoute(for: id)
      mode = setting.effectiveMode
      rushRequested = setting.rushRequested
      pricing = logistics.marketRoutePricing(marketID: id)
    }
    guard endpoints != nil else {
      wayText = AppLocalization.text("No transport: both ends are the same place or a hub is missing.")
      wayRank = 3
      isAvailable = false
      exampleCost = nil
      return
    }
    switch pricing {
    case .contract(let contract):
      let names = contract.candidates.compactMap(\.route).map { route in
        route.provider.isEmpty ? route.name : "\(route.provider) · \(route.name)"
      }
      wayText = AppLocalization.format("Jump Freighter service: %@", names.joined(separator: ", "))
      wayRank = 0
      isAvailable = true
      exampleCost = Self.contractExample(contract, volume: exampleVolume, collateral: exampleCollateral)
    case .selfJump(let tariff):
      let start = tariff.originJumpPoint.map { AppLocalization.format("from jump point %@", $0) }
      let end = tariff.destinationJumpPoint.map { AppLocalization.format("to jump point %@", $0) }
      let detail = [start, end].compactMap { $0 }.joined(separator: ", ")
      wayText = AppLocalization.format(
        "Own jump: %@ → %@, %@ jumps%@",
        tariff.route.request.originSystemName,
        tariff.route.request.destinationSystemName,
        "\(tariff.route.legs.count)",
        detail.isEmpty ? "" : " (\(detail))"
      )
      wayRank = 1
      isAvailable = true
      exampleCost = Self.jumpExample(tariff, volume: exampleVolume)
    case .unavailable(let warning):
      wayText =
        !resolved && warning.code == "logistics.self-jump-unresolved"
        ? AppLocalization.text("Resolving the own Jump Freighter route…")
        : warning.message.localizedUI
      wayRank = 2
      isAvailable = false
      exampleCost = nil
    }
  }

  /// The example cargo split into small units so that contracts can be
  /// packed; the cheapest matching route wins as in every calculation.
  private static func contractExample(
    _ pricing: LogisticsContractPricing,
    volume: Double?,
    collateral: Double?
  ) -> Double? {
    guard let volume, let collateral, volume > 0, collateral >= 0 else { return nil }
    let units = Int64(max(1, ceil(volume / 1_000)))
    let result = LogisticsCostCalculator.calculateLegs(
      kind: .inboundMaterials,
      origin: "",
      destination: "",
      cargo: [
        LogisticsCargoItem(
          typeID: 0,
          quantity: units,
          collateral: collateral,
          packagedVolumePerUnit: volume / Double(units)
        )
      ],
      pricing: pricing
    )
    guard !result.warnings.contains(where: { $0.severity != .information }) else { return nil }
    return result.legs.reduce(0) { $0 + $1.roundedCharge }
  }

  private static func jumpExample(_ tariff: LogisticsSelfJumpTariff, volume: Double?) -> Double? {
    guard let volume, volume > 0 else { return nil }
    let units = Int64(max(1, ceil(volume / 1_000)))
    return tariff.charge(quantity: units, unitVolume: volume / Double(units))
  }

  static func title(_ leg: HubTransportLeg) -> LocalizedStringKey {
    switch leg {
    case .mainToHome: "Main → Home"
    case .homeToMain: "Home → Main"
    case .homeToCoalition: "Home → Coalition"
    case .coalitionToHome: "Coalition → Home"
    case .mainToCoalition: "Main → Coalition (direct)"
    case .coalitionToMain: "Coalition → Main (direct)"
    }
  }

  private static func order(_ leg: HubTransportLeg) -> Int {
    HubTransportLeg.allCases.firstIndex(of: leg) ?? 0
  }
}

/// Jump points of high-security markets for the own Jump Freighter (owner
/// decision 29.11.2026).
struct LogisticsJumpPointsEditor: View {
  @Environment(RuntimeState.self) private var runtime
  @Binding var logistics: LogisticsConfiguration

  @State private var securities: [Int64: Double] = [:]
  @State private var didLoad = false

  var body: some View {
    VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
      Text("Jump points")
        .appFont(.headline)
      Text(
        "A Jump Freighter cannot jump into high security. For every high-security market enter a lowsec system nearby; DOTLAN calculates the jumps from or to it, the rest is gate travel without fuel."
      )
      .appFont(.caption)
      .foregroundStyle(DesignTokens.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
      if !didLoad {
        ProgressView().controlSize(.small)
      } else if markets.isEmpty {
        Text("No configured market is in high security.")
          .appFont(.caption)
          .foregroundStyle(DesignTokens.textSecondary)
      }
      ForEach(markets) { market in
        marketRow(market)
      }
    }
    .task(id: runtime.productionBasis.tradingLocations.map(\.id)) {
      let systemIDs = Set(
        runtime.productionBasis.tradingLocations.compactMap(\.location.solarSystemID)
      )
      securities = await runtime.logisticsSecurityStatuses(for: systemIDs)
      didLoad = true
    }
  }

  /// Configured hubs and comparison markets in high security or with a
  /// stored jump point; unknown security is listed to stay editable.
  private var markets: [TradingLocationConfiguration] {
    let basis = runtime.productionBasis
    let candidates = [basis.mainTradingLocation, basis.homeTradingLocation, basis.coalitionTradingLocation]
      .compactMap { $0 } + basis.comparisonPurchaseLocations
    var seen = Set<UUID>()
    return candidates.filter { market in
      guard seen.insert(market.id).inserted else { return false }
      if logistics.jumpPoint(for: market.id) != nil { return true }
      guard let systemID = market.location.solarSystemID else { return false }
      let band = SecurityBand.resolved(
        solarSystemID: systemID,
        securityStatus: securities[systemID],
        regionID: market.location.regionID
      )
      return band == .highSecurity || band == .unknown
    }
  }

  private func isHighSecurity(_ market: TradingLocationConfiguration) -> Bool {
    guard let systemID = market.location.solarSystemID else { return false }
    return SecurityBand.resolved(
      solarSystemID: systemID,
      securityStatus: securities[systemID],
      regionID: market.location.regionID
    ) == .highSecurity
  }

  private func marketRow(_ market: TradingLocationConfiguration) -> some View {
    let point = logistics.jumpPoint(for: market.id)
    return VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
      HStack(spacing: DesignTokens.spacingSM) {
        EVEEntityText(value: market.location.name, font: .body.weight(.semibold), lineLimit: 1)
        if let systemID = market.location.solarSystemID,
          let status = securities[systemID]
        {
          Text(
            verbatim: (MarketSecurityBand.eveDisplayStatus(status) ?? status)
              .formatted(.number.precision(.fractionLength(1)))
          )
          .monospacedDigit()
          .foregroundStyle(DesignTokens.textSecondary)
        } else {
          Text("Security unknown").foregroundStyle(DesignTokens.textSecondary)
        }
        Spacer()
        if point != nil {
          Button("Remove") {
            logistics.setJumpPoint(nil, for: market.id)
          }
        }
      }
      if point == nil {
        if isHighSecurity(market) {
          Text("No jump point: the own Jump Freighter cannot serve this market.")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.caution)
        } else {
          Text("Without a jump point the own Jump Freighter tries this market's own solar system.")
            .appFont(.caption)
            .foregroundStyle(DesignTokens.textSecondary)
        }
      }
      SolarSystemPicker(
        selectedName: point?.solarSystemName ?? "",
        selectedID: point?.solarSystemID ?? 0
      ) { option in
        logistics.setJumpPoint(
          LogisticsJumpPoint(
            tradingLocationID: market.id,
            solarSystemID: option.id,
            solarSystemName: option.name
          ),
          for: market.id
        )
      }
    }
    .padding(DesignTokens.spacingSM)
    .background(DesignTokens.elevated)
    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cardRadius))
  }
}
