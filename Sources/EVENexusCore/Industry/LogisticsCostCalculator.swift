import Foundation

public struct LogisticsCargoItem: Sendable {
  public let typeID: Int64
  public let quantity: Int64
  public let collateral: Double?
  public let packagedVolumePerUnit: Double?
  public let name: String?

  public init(
    typeID: Int64,
    quantity: Int64,
    collateral: Double?,
    packagedVolumePerUnit: Double?,
    name: String? = nil
  ) {
    self.typeID = typeID
    self.quantity = quantity
    self.collateral = collateral
    self.packagedVolumePerUnit = packagedVolumePerUnit
    self.name = name
  }
}

public enum LogisticsCostCalculator {
  /// Warnings for a single unit that no contract can take (volume or, on a
  /// Jump Freighter service route, collateral); the route then needs a
  /// manual transfer and never counts as free.
  public static let manualTransferWarningCodes: Set<String> = [
    "logistics.single-item-volume-exceeded",
    "logistics.single-item-collateral-exceeded",
    "jump-freighter.single-item-volume-exceeded",
  ]

  public static func calculateLegs(
    kind: LogisticsLegKind,
    origin: String,
    destination: String,
    cargo: [LogisticsCargoItem],
    iskPerCubicMeter: Double,
    maximumContractVolumeM3: Double,
    collateralRate: Double = LogisticsConfiguration.collateralRate,
    sumsVolumeAndCollateral: Bool = false,
    roundingIncrement: Double? = LogisticsConfiguration.roundingIncrement,
    maximumCollateral: Double? = nil,
    minimumPrice: Double? = nil,
    rushFee: Double? = nil,
    route: LogisticsServiceRouteReference? = nil
  ) -> (legs: [LogisticsCostLeg], warnings: [DomainWarning]) {
    guard !cargo.isEmpty else { return ([], []) }
    // A Jump Freighter service may price volume at 0 ISK and charge only
    // collateral; the Profile courier keeps its positive-rate requirement.
    let isService = sumsVolumeAndCollateral || route != nil
    guard iskPerCubicMeter.isFinite,
      iskPerCubicMeter > 0 || (isService && iskPerCubicMeter == 0)
    else {
      return (
        [],
        [
          DomainWarning(
            code: "logistics.missing-volume-rate",
            message:
              "Logistics is enabled, but the ISK per m³ rate is missing or invalid.",
            severity: .blocking
          )
        ]
      )
    }
    guard maximumContractVolumeM3.isFinite, maximumContractVolumeM3 > 0 else {
      return (
        [],
        [
          DomainWarning(
            code: "logistics.invalid-volume-limit",
            message:
              "Logistics is enabled, but the contract volume limit is invalid.",
            severity: .blocking
          )
        ]
      )
    }
    if let maximumCollateral,
      !(maximumCollateral.isFinite && maximumCollateral > 0)
    {
      return (
        [],
        [
          DomainWarning(
            code: "logistics.invalid-collateral-limit",
            message: "The collateral limit of the Jump Freighter service route is invalid.",
            severity: .blocking
          )
        ]
      )
    }

    struct AcceptedCargoItem {
      let typeID: Int64
      let name: String?
      let quantity: Int64
      let unitVolume: Double
      let unitCollateral: Double
    }
    struct CargoDraft {
      let typeID: Int64
      var name: String?
      var quantity: Int64
      var volume: Double
      var collateral: Double
    }
    struct ContractDraft {
      var volume: Double
      var collateral: Double
      var cargo: [Int64: CargoDraft]
    }

    var acceptedCargo: [AcceptedCargoItem] = []
    var totalVolume = 0.0
    var warnings: [DomainWarning] = []
    for item in cargo {
      guard item.quantity > 0,
        let unitVolume = item.packagedVolumePerUnit,
        unitVolume.isFinite,
        unitVolume >= 0
      else {
        warnings.append(
          DomainWarning(
            code: "logistics.missing-packaged-volume",
            format: "A packaged SDE volume required for %@ is unavailable.",
            arguments: [kind.displayName.lowercased()],
            severity: .blocking
          )
        )
        continue
      }
      let itemVolume = unitVolume * Double(item.quantity)
      guard itemVolume.isFinite, itemVolume >= 0 else {
        warnings.append(
          DomainWarning(
            code: "logistics.invalid-volume",
            message: "A logistics cargo volume exceeded safe numeric limits.",
            severity: .blocking
          )
        )
        continue
      }
      totalVolume += itemVolume
      guard let itemCollateral = item.collateral,
        itemCollateral.isFinite,
        itemCollateral >= 0
      else {
        warnings.append(
          DomainWarning(
            code: "logistics.missing-collateral",
            format: "Accurate market collateral for %@ is unavailable.",
            arguments: [kind.displayName.lowercased()],
            severity: .blocking
          )
        )
        continue
      }
      guard unitVolume <= maximumContractVolumeM3 else {
        warnings.append(
          DomainWarning(
            code: "logistics.single-item-volume-exceeded",
            format: IndustryWarningText.courierItemTooLarge,
            arguments: [item.name ?? "An unresolved item (type ID \(item.typeID))", unitVolume.formatted(), maximumContractVolumeM3.formatted()],
            severity: .warning
          )
        )
        continue
      }
      let unitCollateral = itemCollateral / Double(item.quantity)
      if let maximumCollateral, unitCollateral > maximumCollateral {
        warnings.append(
          DomainWarning(
            code: "logistics.single-item-collateral-exceeded",
            format:
              "%@ has a collateral of %@ ISK per unit and exceeds the %@ ISK collateral limit of one contract. Arrange this transport manually.",
            arguments: [
              item.name ?? "An unresolved item (type ID \(item.typeID))",
              unitCollateral.formatted(), maximumCollateral.formatted(),
            ],
            severity: .warning
          )
        )
        continue
      }
      acceptedCargo.append(
        AcceptedCargoItem(
          typeID: item.typeID,
          name: item.name,
          quantity: item.quantity,
          unitVolume: unitVolume,
          unitCollateral: unitCollateral
        )
      )
    }
    guard !warnings.contains(where: { $0.severity == .blocking }) else {
      return ([], warnings)
    }
    guard totalVolume.isFinite, totalVolume >= 0 else {
      return (
        [],
        [
          DomainWarning(
            code: "logistics.invalid-volume",
            message: "A logistics cargo volume exceeded safe numeric limits.",
            severity: .blocking
          )
        ]
      )
    }
    var minimumContractCount = ceil(
      totalVolume / maximumContractVolumeM3
    )
    if let maximumCollateral {
      let totalCollateral = acceptedCargo.reduce(0.0) {
        $0 + $1.unitCollateral * Double($1.quantity)
      }
      minimumContractCount = max(
        minimumContractCount,
        ceil(totalCollateral / maximumCollateral)
      )
    }
    guard minimumContractCount.isFinite, minimumContractCount <= 100_000 else {
      return (
        [],
        [
          DomainWarning(
            code: "logistics.contract-count-limit",
            format:
              "%@ would require more than 100,000 contracts and exceeds the planning safety limit.",
            arguments: [kind.displayName],
            severity: .blocking
          )
        ]
      )
    }

    acceptedCargo.sort {
      if $0.unitVolume != $1.unitVolume {
        return $0.unitVolume > $1.unitVolume
      }
      return $0.typeID < $1.typeID
    }
    var contracts: [ContractDraft] = []
    let tolerance = max(1, maximumContractVolumeM3) * 1e-12
    let collateralTolerance = max(1, maximumCollateral ?? 1) * 1e-12
    /// Whole units of `item` that still fit into `contract`, limited by
    /// volume and, when the route states one, by collateral.
    func capacity(
      of item: AcceptedCargoItem,
      in contract: ContractDraft,
      remaining: Int64
    ) -> Int64 {
      var units = Double(remaining)
      if item.unitVolume > 0 {
        let available = maximumContractVolumeM3 - contract.volume
        units = min(units, floor(max(0, available + tolerance) / item.unitVolume))
      }
      if let maximumCollateral, item.unitCollateral > 0 {
        let available = maximumCollateral - contract.collateral
        units = min(
          units,
          floor(max(0, available + collateralTolerance) / item.unitCollateral)
        )
      }
      return Int64(units)
    }
    for item in acceptedCargo {
      var remaining = item.quantity
      if item.unitVolume == 0, maximumCollateral == nil {
        if contracts.isEmpty {
          contracts.append(ContractDraft(volume: 0, collateral: 0, cargo: [:]))
        }
        let allocatedCollateral = item.unitCollateral * Double(remaining)
        contracts[0].collateral += allocatedCollateral
        var line = contracts[0].cargo[item.typeID] ?? CargoDraft(
          typeID: item.typeID,
          name: item.name,
          quantity: 0,
          volume: 0,
          collateral: 0
        )
        line.name = line.name ?? item.name
        line.quantity += remaining
        line.collateral += allocatedCollateral
        contracts[0].cargo[item.typeID] = line
        continue
      }
      while remaining > 0 {
        var selectedIndex: Int?
        var acceptedQuantity: Int64 = 0
        for index in contracts.indices {
          let capacity = capacity(
            of: item,
            in: contracts[index],
            remaining: remaining
          )
          if capacity > 0 {
            selectedIndex = index
            acceptedQuantity = min(remaining, capacity)
            break
          }
        }
        if selectedIndex == nil {
          guard contracts.count < 100_000 else {
            return (
              [],
              warnings + [
                DomainWarning(
                  code: "logistics.contract-count-limit",
                  format:
                    "%@ requires more than 100,000 contracts and exceeds the planning safety limit.",
                  arguments: [kind.displayName],
                  severity: .blocking
                )
              ]
            )
          }
          contracts.append(ContractDraft(volume: 0, collateral: 0, cargo: [:]))
          selectedIndex = contracts.index(before: contracts.endIndex)
          acceptedQuantity = min(
            remaining,
            max(
              1,
              capacity(
                of: item,
                in: ContractDraft(volume: 0, collateral: 0, cargo: [:]),
                remaining: remaining
              )
            )
          )
        }
        guard let selectedIndex else { continue }
        contracts[selectedIndex].volume +=
          item.unitVolume * Double(acceptedQuantity)
        contracts[selectedIndex].collateral +=
          item.unitCollateral * Double(acceptedQuantity)
        var line = contracts[selectedIndex].cargo[item.typeID] ?? CargoDraft(
          typeID: item.typeID,
          name: item.name,
          quantity: 0,
          volume: 0,
          collateral: 0
        )
        line.name = line.name ?? item.name
        line.quantity += acceptedQuantity
        line.volume += item.unitVolume * Double(acceptedQuantity)
        line.collateral += item.unitCollateral * Double(acceptedQuantity)
        contracts[selectedIndex].cargo[item.typeID] = line
        remaining -= acceptedQuantity
      }
    }

    let contractCount = contracts.count
    if contractCount > 1 {
      if let maximumCollateral {
        warnings.append(
          DomainWarning(
            code: "logistics.contracts-split",
            format:
              "%@ is automatically split into %@ contracts to stay within %@ m³ and %@ ISK collateral per contract.",
            arguments: [
              kind.displayName, "\(contractCount)", maximumContractVolumeM3.formatted(),
              maximumCollateral.formatted(),
            ],
            severity: .information
          )
        )
      } else {
        warnings.append(
          DomainWarning(
            code: "logistics.contracts-split",
            format:
              "%@ is automatically split into %@ contracts to stay within %@ m³ per contract.",
            arguments: [kind.displayName, "\(contractCount)", maximumContractVolumeM3.formatted()],
            severity: .information
          )
        )
      }
    }
    var legs: [LogisticsCostLeg] = []
    for (offset, contract) in contracts.enumerated() {
      let volumeCharge = contract.volume * iskPerCubicMeter
      let collateralCharge = contract.collateral * collateralRate
      var chargedBy: LogisticsChargeBasis =
        volumeCharge >= collateralCharge ? .volume : .collateral
      let baseCharge =
        sumsVolumeAndCollateral
        ? volumeCharge + collateralCharge
        : max(volumeCharge, collateralCharge)
      // Minimum price per single contract, then the courier rounding, then
      // the rush fee in full (owner decisions 28.11.2026).
      var unroundedCharge = baseCharge
      if let minimumPrice, minimumPrice > baseCharge {
        unroundedCharge = minimumPrice
        chargedBy = .minimumPrice
      }
      let rushCharge = rushFee ?? 0
      let roundedCharge =
        (roundingIncrement.map { ceil(unroundedCharge / $0) * $0 }
          ?? unroundedCharge) + rushCharge
      guard volumeCharge.isFinite, collateralCharge.isFinite,
        roundedCharge.isFinite, roundedCharge >= 0
      else {
        return (
          [],
          warnings + [
            DomainWarning(
              code: "logistics.invalid-charge",
              message: "A logistics charge exceeded safe numeric limits.",
              severity: .blocking
            )
          ]
        )
      }
      legs.append(
        LogisticsCostLeg(
          kind: kind,
          origin: origin,
          destination: destination,
          contractNumber: offset + 1,
          contractCount: contractCount,
          cargoVolumeM3: contract.volume,
          collateral: contract.collateral,
          volumeCharge: volumeCharge,
          collateralCharge: collateralCharge,
          chargedBy: chargedBy,
          unroundedCharge: unroundedCharge,
          roundedCharge: roundedCharge,
          minimumPrice: chargedBy == .minimumPrice ? minimumPrice : nil,
          rushCharge: rushFee,
          route: route,
          cargo: contract.cargo.values.sorted { lhs, rhs in
            if lhs.name != rhs.name {
              return (lhs.name ?? "") < (rhs.name ?? "")
            }
            return lhs.typeID < rhs.typeID
          }.map {
            LogisticsCargoLine(
              typeID: $0.typeID,
              name: $0.name,
              quantity: $0.quantity,
              volumeM3: $0.volume,
              collateral: $0.collateral
            )
          }
        )
      )
    }
    return (legs, warnings)
  }
}
