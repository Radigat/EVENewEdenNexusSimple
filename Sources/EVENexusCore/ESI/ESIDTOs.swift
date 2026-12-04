import Foundation

public struct ESICharacterPublicDTO: Codable, Sendable {
  public let name: String
  public let corporationID: Int64

  enum CodingKeys: String, CodingKey {
    case name
    case corporationID = "corporation_id"
  }
}

public struct ESISkillDTO: Codable, Sendable {
  public let activeSkillLevel: Int
  public let skillID: Int64
  public let skillpointsInSkill: Int64
  public let trainedSkillLevel: Int

  enum CodingKeys: String, CodingKey {
    case activeSkillLevel = "active_skill_level"
    case skillID = "skill_id"
    case skillpointsInSkill = "skillpoints_in_skill"
    case trainedSkillLevel = "trained_skill_level"
  }
}

public struct ESISkillsDTO: Codable, Sendable {
  public let skills: [ESISkillDTO]
}

public struct ESIStandingDTO: Codable, Sendable {
  public let fromID: Int64
  public let standing: Double

  enum CodingKeys: String, CodingKey {
    case fromID = "from_id"
    case standing
  }
}

public struct ESIAssetDTO: Codable, Sendable {
  public let itemID: Int64
  public let locationFlag: String
  public let locationID: Int64
  public let locationType: String
  public let quantity: Int64
  public let singleton: Bool
  public let typeID: Int64
  public let isBlueprintCopy: Bool?

  enum CodingKeys: String, CodingKey {
    case itemID = "item_id"
    case locationFlag = "location_flag"
    case locationID = "location_id"
    case locationType = "location_type"
    case quantity
    case singleton = "is_singleton"
    case typeID = "type_id"
    case isBlueprintCopy = "is_blueprint_copy"
  }
}

public struct ESICharacterRolesDTO: Codable, Sendable {
  public let roles: [String]?
}

public struct ESICorporationPublicDTO: Codable, Sendable {
  public let name: String
}

public struct ESICorporationDivisionDTO: Codable, Sendable {
  // ESI's schema does not require either field on an individual division
  // entry. Keep malformed/default-name rows optional so one incomplete label
  // cannot make an otherwise complete corporation-asset snapshot fail.
  public let division: Int?
  public let name: String?
}

public struct ESICorporationDivisionsDTO: Codable, Sendable {
  public let hangar: [ESICorporationDivisionDTO]?
}

public struct ESIBlueprintDTO: Codable, Sendable {
  public let itemID: Int64
  public let locationID: Int64
  public let materialEfficiency: Int
  public let quantity: Int64
  public let runs: Int
  public let timeEfficiency: Int
  public let typeID: Int64

  enum CodingKeys: String, CodingKey {
    case itemID = "item_id"
    case locationID = "location_id"
    case materialEfficiency = "material_efficiency"
    case quantity, runs
    case timeEfficiency = "time_efficiency"
    case typeID = "type_id"
  }
}

public struct ESIIndustryJobDTO: Codable, Identifiable, Sendable {
  public var id: Int64 { jobID }
  public let activityID: Int
  public let blueprintID: Int64
  public let blueprintLocationID: Int64?
  public let blueprintTypeID: Int64
  public let completedDate: Date?
  public let duration: Int64?
  public let endDate: Date
  public let facilityID: Int64
  public let facilityName: String?
  public let installerID: Int64?
  public let jobID: Int64
  public let outputLocationID: Int64?
  public let productTypeID: Int64?
  public let runs: Int
  public let startDate: Date?
  public let stationID: Int64?
  public let status: String
  public let successfulRuns: Int?
  /// Installation fee plus facility tax of the job (ESI `cost`); `nil` in
  /// snapshots stored before 28.11.2026 or when ESI omits it.
  public let cost: Double?
  /// Solar system of the facility, resolved by the character sync and not
  /// part of the ESI job schema; `nil` when unresolved or in snapshots
  /// stored before 03.12.2026.
  public let solarSystemID: Int64?

  enum CodingKeys: String, CodingKey {
    case activityID = "activity_id"
    case blueprintID = "blueprint_id"
    case blueprintLocationID = "blueprint_location_id"
    case blueprintTypeID = "blueprint_type_id"
    case completedDate = "completed_date"
    case duration
    case endDate = "end_date"
    case facilityID = "facility_id"
    case facilityName = "facility_name"
    case installerID = "installer_id"
    case jobID = "job_id"
    case outputLocationID = "output_location_id"
    case productTypeID = "product_type_id"
    case runs
    case startDate = "start_date"
    case stationID = "station_id"
    case status
    case successfulRuns = "successful_runs"
    case cost
    case solarSystemID = "solar_system_id"
  }

  public init(
    activityID: Int,
    blueprintID: Int64,
    blueprintLocationID: Int64? = nil,
    blueprintTypeID: Int64,
    completedDate: Date? = nil,
    duration: Int64? = nil,
    endDate: Date,
    facilityID: Int64,
    facilityName: String? = nil,
    installerID: Int64? = nil,
    jobID: Int64,
    outputLocationID: Int64? = nil,
    productTypeID: Int64? = nil,
    runs: Int,
    startDate: Date? = nil,
    stationID: Int64? = nil,
    status: String,
    successfulRuns: Int? = nil,
    cost: Double? = nil,
    solarSystemID: Int64? = nil
  ) {
    self.activityID = activityID
    self.blueprintID = blueprintID
    self.blueprintLocationID = blueprintLocationID
    self.blueprintTypeID = blueprintTypeID
    self.completedDate = completedDate
    self.duration = duration
    self.endDate = endDate
    self.facilityID = facilityID
    self.facilityName = facilityName
    self.installerID = installerID
    self.jobID = jobID
    self.outputLocationID = outputLocationID
    self.productTypeID = productTypeID
    self.runs = runs
    self.startDate = startDate
    self.stationID = stationID
    self.status = status
    self.successfulRuns = successfulRuns
    self.cost = cost
    self.solarSystemID = solarSystemID
  }

  /// The job with the resolved station or structure and its solar system;
  /// `nil` keeps both unknown.
  public func withPlace(_ place: MarketOrderPlace?) -> Self {
    with(facilityName: place?.name, solarSystemID: place?.solarSystemID)
  }

  public func withFacilityName(_ facilityName: String?) -> Self {
    with(facilityName: facilityName, solarSystemID: solarSystemID)
  }

  private func with(facilityName: String?, solarSystemID: Int64?) -> Self {
    Self(
      activityID: activityID,
      blueprintID: blueprintID,
      blueprintLocationID: blueprintLocationID,
      blueprintTypeID: blueprintTypeID,
      completedDate: completedDate,
      duration: duration,
      endDate: endDate,
      facilityID: facilityID,
      facilityName: facilityName,
      installerID: installerID,
      jobID: jobID,
      outputLocationID: outputLocationID,
      productTypeID: productTypeID,
      runs: runs,
      startDate: startDate,
      stationID: stationID,
      status: status,
      successfulRuns: successfulRuns,
      cost: cost,
      solarSystemID: solarSystemID
    )
  }
}

public struct ESIMarketHistoryDTO: Codable, Sendable {
  public let average: Double
  public let date: String
  public let highest: Double
  public let lowest: Double
  public let orderCount: Int64
  public let volume: Int64

  enum CodingKeys: String, CodingKey {
    case average, date, highest, lowest, volume
    case orderCount = "order_count"
  }
}

public struct ESICharacterOrderDTO: Codable, Identifiable, Sendable {
  public var id: Int64 { orderID }
  public let escrow: Double?
  public let isBuyOrder: Bool
  public let locationID: Int64
  public let orderID: Int64
  public let price: Double
  public let typeID: Int64
  public let volumeRemain: Int64
  /// Issue time and duration in days; optional because snapshots stored
  /// before HANDEL_PLAN P7 lack them.
  public let issued: Date?
  public let duration: Int?
  /// Quantity the order was placed with; optional because snapshots stored
  /// before the market order overview (30.11.2026) lack it.
  public let volumeTotal: Int64?
  /// Place of the order, resolved by the character sync and not part of
  /// the ESI order schema. `nil` when the station or structure could not be
  /// resolved or the snapshot predates the market order overview.
  public let locationName: String?
  public let solarSystemID: Int64?
  public let solarSystemName: String?

  enum CodingKeys: String, CodingKey {
    case escrow
    case isBuyOrder = "is_buy_order"
    case locationID = "location_id"
    case orderID = "order_id"
    case price
    case typeID = "type_id"
    case volumeRemain = "volume_remain"
    case issued
    case duration
    case volumeTotal = "volume_total"
    case locationName = "location_name"
    case solarSystemID = "solar_system_id"
    case solarSystemName = "solar_system_name"
  }

  public init(
    escrow: Double? = nil,
    isBuyOrder: Bool,
    locationID: Int64,
    orderID: Int64,
    price: Double,
    typeID: Int64,
    volumeRemain: Int64,
    issued: Date? = nil,
    duration: Int? = nil,
    volumeTotal: Int64? = nil,
    locationName: String? = nil,
    solarSystemID: Int64? = nil,
    solarSystemName: String? = nil
  ) {
    self.escrow = escrow
    self.isBuyOrder = isBuyOrder
    self.locationID = locationID
    self.orderID = orderID
    self.price = price
    self.typeID = typeID
    self.volumeRemain = volumeRemain
    self.issued = issued
    self.duration = duration
    self.volumeTotal = volumeTotal
    self.locationName = locationName
    self.solarSystemID = solarSystemID
    self.solarSystemName = solarSystemName
  }

  public init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    escrow = try values.decodeIfPresent(Double.self, forKey: .escrow)
    isBuyOrder =
      try values.decodeIfPresent(Bool.self, forKey: .isBuyOrder)
      ?? false
    locationID = try values.decode(Int64.self, forKey: .locationID)
    orderID = try values.decode(Int64.self, forKey: .orderID)
    price = try values.decode(Double.self, forKey: .price)
    typeID = try values.decode(Int64.self, forKey: .typeID)
    volumeRemain = try values.decode(Int64.self, forKey: .volumeRemain)
    issued = try values.decodeIfPresent(Date.self, forKey: .issued)
    duration = try values.decodeIfPresent(Int.self, forKey: .duration)
    volumeTotal = try values.decodeIfPresent(Int64.self, forKey: .volumeTotal)
    locationName = try values.decodeIfPresent(String.self, forKey: .locationName)
    solarSystemID = try values.decodeIfPresent(Int64.self, forKey: .solarSystemID)
    solarSystemName = try values.decodeIfPresent(
      String.self, forKey: .solarSystemName)
  }

  /// The same order with its resolved place; `nil` keeps it unresolved.
  public func withPlace(_ place: MarketOrderPlace?) -> Self {
    Self(
      escrow: escrow,
      isBuyOrder: isBuyOrder,
      locationID: locationID,
      orderID: orderID,
      price: price,
      typeID: typeID,
      volumeRemain: volumeRemain,
      issued: issued,
      duration: duration,
      volumeTotal: volumeTotal,
      locationName: place?.name,
      solarSystemID: place?.solarSystemID,
      solarSystemName: place?.solarSystemName
    )
  }
}

public struct ESIPrivateContractDTO: Codable, Identifiable, Sendable {
  public var id: Int64 { contractID }
  public let availability: String?
  public let collateral: Double?
  public let contractID: Int64
  public let dateExpired: Date
  public let dateIssued: Date?
  public let forCorporation: Bool
  public let issuerID: Int64
  public let price: Double?
  public let startLocationID: Int64?
  public let status: String
  public let type: String

  enum CodingKeys: String, CodingKey {
    case availability
    case collateral
    case contractID = "contract_id"
    case dateExpired = "date_expired"
    case dateIssued = "date_issued"
    case forCorporation = "for_corporation"
    case issuerID = "issuer_id"
    case price
    case startLocationID = "start_location_id"
    case status, type
  }

  public init(
    availability: String? = nil,
    collateral: Double?,
    contractID: Int64,
    dateExpired: Date,
    dateIssued: Date? = nil,
    forCorporation: Bool,
    issuerID: Int64,
    price: Double? = nil,
    startLocationID: Int64? = nil,
    status: String,
    type: String
  ) {
    self.availability = availability
    self.collateral = collateral
    self.contractID = contractID
    self.dateExpired = dateExpired
    self.dateIssued = dateIssued
    self.forCorporation = forCorporation
    self.issuerID = issuerID
    self.price = price
    self.startLocationID = startLocationID
    self.status = status
    self.type = type
  }
}

public struct ESIPrivateContractItemDTO: Codable, Identifiable, Sendable {
  public var id: Int64 { recordID }
  public let isIncluded: Bool
  public let quantity: Int64
  public let rawQuantity: Int64?
  public let recordID: Int64
  public let typeID: Int64

  enum CodingKeys: String, CodingKey {
    case isIncluded = "is_included"
    case quantity
    case rawQuantity = "raw_quantity"
    case recordID = "record_id"
    case typeID = "type_id"
  }

  public init(
    isIncluded: Bool,
    quantity: Int64,
    rawQuantity: Int64?,
    recordID: Int64,
    typeID: Int64
  ) {
    self.isIncluded = isIncluded
    self.quantity = quantity
    self.rawQuantity = rawQuantity
    self.recordID = recordID
    self.typeID = typeID
  }
}

public struct ESICorporationWalletDTO: Codable, Sendable {
  public let balance: Double
  public let division: Int

  public init(balance: Double, division: Int) {
    self.balance = balance
    self.division = division
  }
}

public struct ESIWalletJournalDTO: Codable, Identifiable, Sendable {
  public var id: Int64 { journalID }
  public let amount: Double?
  public let balance: Double?
  public let contextID: Int64?
  public let contextIDType: String?
  public let date: Date
  public let description: String?
  /// Sender (first party) and receiver (second party) of the booking; `nil`
  /// when ESI did not deliver them.
  public let firstPartyID: Int64?
  public let journalID: Int64
  public let reason: String?
  public let refType: String
  public let secondPartyID: Int64?
  public let tax: Double?
  public let taxReceiverID: Int64?

  enum CodingKeys: String, CodingKey {
    case amount, balance
    case contextID = "context_id"
    case contextIDType = "context_id_type"
    case date, description
    case firstPartyID = "first_party_id"
    case secondPartyID = "second_party_id"
    case journalID = "id"
    case reason
    case refType = "ref_type"
    case tax
    case taxReceiverID = "tax_receiver_id"
  }

  public init(
    amount: Double? = nil,
    balance: Double? = nil,
    contextID: Int64? = nil,
    contextIDType: String? = nil,
    date: Date,
    description: String? = nil,
    journalID: Int64,
    reason: String? = nil,
    refType: String,
    tax: Double? = nil,
    taxReceiverID: Int64? = nil,
    firstPartyID: Int64? = nil,
    secondPartyID: Int64? = nil
  ) {
    self.amount = amount
    self.balance = balance
    self.contextID = contextID
    self.contextIDType = contextIDType
    self.date = date
    self.description = description
    self.firstPartyID = firstPartyID
    self.secondPartyID = secondPartyID
    self.journalID = journalID
    self.reason = reason
    self.refType = refType
    self.tax = tax
    self.taxReceiverID = taxReceiverID
  }
}

/// A complete, observed fee outcome for one successful personal public Item
/// Exchange contract. It is evidence for a specific price and location, not a
/// CCP quote for a hypothetical future contract.
public struct PublicContractFeeEvidence: Codable, Equatable, Sendable {
  public let characterID: Int64
  public let contractID: Int64
  public let locationID: Int64
  public let contractPrice: Double
  public let brokerFee: Double
  public let salesTax: Double
  public let deposit: Double?
  public let depositRefund: Double?
  public let observedAt: Date
  public let source: SourceIdentity

  public init(
    characterID: Int64,
    contractID: Int64,
    locationID: Int64,
    contractPrice: Double,
    brokerFee: Double,
    salesTax: Double,
    deposit: Double? = nil,
    depositRefund: Double? = nil,
    observedAt: Date,
    source: SourceIdentity
  ) {
    self.characterID = characterID
    self.contractID = contractID
    self.locationID = locationID
    self.contractPrice = contractPrice
    self.brokerFee = brokerFee
    self.salesTax = salesTax
    self.deposit = deposit
    self.depositRefund = depositRefund
    self.observedAt = observedAt
    self.source = source
  }

  public var totalNonRefundableFee: Double? {
    let total = brokerFee + salesTax
    return total.isFinite && total >= 0 ? total : nil
  }

  public var effectiveRate: Double? {
    guard contractPrice.isFinite, contractPrice > 0,
      let totalNonRefundableFee
    else { return nil }
    let rate = totalNonRefundableFee / contractPrice
    return rate.isFinite && rate >= 0 && rate < 1 ? rate : nil
  }
}

public struct PublicContractFeeEvidenceSnapshot: Codable, Sendable {
  public let characterID: Int64
  public let observations: [PublicContractFeeEvidence]

  public init(
    characterID: Int64,
    observations: [PublicContractFeeEvidence]
  ) {
    self.characterID = characterID
    self.observations = observations
  }

  public func latestCompleteObservation(
    at locationID: Int64
  ) -> PublicContractFeeEvidence? {
    observations.first {
      $0.locationID == locationID && $0.effectiveRate != nil
    }
  }
}

public struct PublicContractFeeProjection: Sendable {
  public let snapshot: PublicContractFeeEvidenceSnapshot
  public let diagnostics: [String]
  public let isPartial: Bool

  public init(
    snapshot: PublicContractFeeEvidenceSnapshot,
    diagnostics: [String] = [],
    isPartial: Bool = false
  ) {
    self.snapshot = snapshot
    self.diagnostics = diagnostics
    self.isPartial = isPartial
  }
}

public enum PublicContractFeeEvidenceProjector {
  private static let completedStatuses: Set<String> = [
    "finished", "finished_contractor", "finished_issuer",
  ]

  public static func project(
    characterID: Int64,
    contracts: [ESIPrivateContractDTO],
    journal: [ESIWalletJournalDTO],
    source: SourceIdentity
  ) -> PublicContractFeeProjection {
    let entriesByContractID = Dictionary(
      grouping: journal.filter {
        $0.contextIDType == "contract_id" && $0.contextID != nil
      },
      by: { $0.contextID ?? 0 }
    )
    var observations: [PublicContractFeeEvidence] = []
    var incompleteCount = 0
    var unsupportedCompositeCount = 0

    for contract in contracts
    where
      contract.issuerID == characterID
      && !contract.forCorporation
      && contract.availability == "public"
      && contract.type == "item_exchange"
      && completedStatuses.contains(contract.status)
    {
      guard let price = contract.price, price.isFinite, price > 0,
        let locationID = contract.startLocationID,
        locationID > 0
      else {
        incompleteCount += 1
        continue
      }
      let entries = entriesByContractID[contract.contractID] ?? []
      if entries.contains(where: { $0.refType == "contract_deposit_sales_tax" }) {
        unsupportedCompositeCount += 1
        continue
      }
      guard
        let brokerFee = expense(
          in: entries,
          refType: "contract_brokers_fee"
        ),
        let salesTax = expense(
          in: entries,
          refType: "contract_sales_tax"
        )
      else {
        incompleteCount += 1
        continue
      }
      let observedAt =
        entries
        .filter {
          $0.refType == "contract_brokers_fee"
            || $0.refType == "contract_sales_tax"
        }
        .map(\.date)
        .max()
        ?? contract.dateIssued
        ?? source.capturedAt
      let evidence = PublicContractFeeEvidence(
        characterID: characterID,
        contractID: contract.contractID,
        locationID: locationID,
        contractPrice: price,
        brokerFee: brokerFee,
        salesTax: salesTax,
        deposit: expense(in: entries, refType: "contract_deposit"),
        depositRefund: income(
          in: entries,
          refType: "contract_deposit_refund"
        ),
        observedAt: observedAt,
        source: source
      )
      guard evidence.effectiveRate != nil else {
        incompleteCount += 1
        continue
      }
      observations.append(evidence)
    }

    observations.sort {
      if $0.observedAt != $1.observedAt {
        return $0.observedAt > $1.observedAt
      }
      return $0.contractID > $1.contractID
    }
    var diagnostics: [String] = []
    if incompleteCount > 0 {
      diagnostics.append(
        "esi.public-contract-fees.incomplete:\(incompleteCount)"
      )
    }
    if unsupportedCompositeCount > 0 {
      diagnostics.append(
        "esi.public-contract-fees.unsupported-composite:\(unsupportedCompositeCount)"
      )
    }
    return PublicContractFeeProjection(
      snapshot: PublicContractFeeEvidenceSnapshot(
        characterID: characterID,
        observations: observations
      ),
      diagnostics: diagnostics,
      isPartial: incompleteCount > 0 || unsupportedCompositeCount > 0
    )
  }

  private static func expense(
    in entries: [ESIWalletJournalDTO],
    refType: String
  ) -> Double? {
    let matching = entries.filter { $0.refType == refType }
    guard !matching.isEmpty else { return nil }
    var total = 0.0
    for entry in matching {
      guard let amount = entry.amount, amount.isFinite, amount < 0 else {
        return nil
      }
      total -= amount
    }
    return total.isFinite && total >= 0 ? total : nil
  }

  private static func income(
    in entries: [ESIWalletJournalDTO],
    refType: String
  ) -> Double? {
    let matching = entries.filter { $0.refType == refType }
    guard !matching.isEmpty else { return nil }
    var total = 0.0
    for entry in matching {
      guard let amount = entry.amount, amount.isFinite, amount > 0 else {
        return nil
      }
      total += amount
    }
    return total.isFinite && total >= 0 ? total : nil
  }
}

public struct ESIWalletTransactionDTO: Codable, Identifiable, Sendable {
  public var id: Int64 { transactionID }
  public let clientID: Int64
  public let date: Date
  public let isBuy: Bool
  public let quantity: Int64
  public let transactionID: Int64
  public let typeID: Int64
  public let unitPrice: Double
  /// Station or structure of the trade. Optional because snapshots stored
  /// before HANDEL_PLAN P6 lack these fields; they stay unknown, not zero.
  public let locationID: Int64?
  /// Wallet journal entry that carries the payment (and its sales tax).
  public let journalRefID: Int64?
  public let isPersonal: Bool?

  enum CodingKeys: String, CodingKey {
    case clientID = "client_id"
    case date
    case isBuy = "is_buy"
    case quantity
    case transactionID = "transaction_id"
    case typeID = "type_id"
    case unitPrice = "unit_price"
    case locationID = "location_id"
    case journalRefID = "journal_ref_id"
    case isPersonal = "is_personal"
  }
}

public struct ESIMarketOrderDTO: Codable, Sendable {
  public let duration: Int
  public let isBuyOrder: Bool
  public let issued: Date
  public let locationID: Int64
  public let minVolume: Int64
  public let orderID: Int64
  public let price: Double
  public let range: String
  public let systemID: Int64
  public let typeID: Int64
  public let volumeRemain: Int64
  public let volumeTotal: Int64

  enum CodingKeys: String, CodingKey {
    case duration
    case isBuyOrder = "is_buy_order"
    case issued
    case locationID = "location_id"
    case minVolume = "min_volume"
    case orderID = "order_id"
    case price
    case range
    case systemID = "system_id"
    case typeID = "type_id"
    case volumeRemain = "volume_remain"
    case volumeTotal = "volume_total"
  }
}

public struct ESIAdjustedPriceDTO: Codable, Sendable {
  public let adjustedPrice: Double?
  public let averagePrice: Double?
  public let typeID: Int64

  enum CodingKeys: String, CodingKey {
    case adjustedPrice = "adjusted_price"
    case averagePrice = "average_price"
    case typeID = "type_id"
  }
}

public struct ESIIndustrySystemCostIndexDTO: Codable, Sendable {
  public let activity: String
  public let costIndex: Double

  enum CodingKeys: String, CodingKey {
    case activity
    case costIndex = "cost_index"
  }
}

public struct ESIIndustrySystemDTO: Codable, Sendable {
  public let costIndices: [ESIIndustrySystemCostIndexDTO]
  public let solarSystemID: Int64

  enum CodingKeys: String, CodingKey {
    case costIndices = "cost_indices"
    case solarSystemID = "solar_system_id"
  }
}
