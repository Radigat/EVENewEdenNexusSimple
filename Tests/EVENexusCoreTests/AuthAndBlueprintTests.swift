import Foundation
import Security
import Testing

@testable import EVENexusCore

@Suite("Authentication and blueprint boundaries")
struct AuthAndBlueprintTests {
  @Test
  func concreteBPCReservationsDoNotOverlapAcrossPlans() async {
    let ledger = BlueprintRunReservationLedger()
    let firstPlan = UUID()
    let secondPlan = UUID()

    #expect(
      await ledger.reserve(
        planID: firstPlan,
        requestedRuns: [9_001: 7],
        availableRuns: [9_001: 10]
      )
    )
    #expect(
      !(await ledger.reserve(
        planID: secondPlan,
        requestedRuns: [9_001: 4],
        availableRuns: [9_001: 10]
      ))
    )
    await ledger.release(planID: firstPlan)
    #expect(
      await ledger.reserve(
        planID: secondPlan,
        requestedRuns: [9_001: 4],
        availableRuns: [9_001: 10]
      )
    )
  }

  @Test
  func copyingSeparatesCopiesFromLicensedRunsAndInheritsQuality() throws {
    let activity = BlueprintScienceActivityDefinition(
      kind: .copying,
      durationSeconds: 100,
      materials: [BlueprintMaterial(typeID: 34, quantity: 2)],
      products: [],
      requiredSkills: [],
      source: SourceIdentity(provider: "fixture", version: "1")
    )
    let plan = try BlueprintSciencePlanner.copyPlan(
      sourceBPO: .ownedBPO(itemID: 77),
      blueprintTypeID: 100,
      activity: activity,
      copyCount: 3,
      runsPerCopy: 5,
      maximumRunsPerCopy: 10,
      materialEfficiency: 9,
      timeEfficiency: 18
    )

    #expect(plan.copyCount == 3)
    #expect(plan.runsPerCopy == 5)
    #expect(plan.totalLicensedRuns == 15)
    #expect(plan.materials == [BlueprintMaterial(typeID: 34, quantity: 6)])
    #expect(plan.durationSeconds == 1_500)
    #expect(plan.materialEfficiency == 9)
    #expect(plan.timeEfficiency == 18)
  }

  @Test
  func inventionUsesThreeSkillsConsumesAttemptsAndAllowsMEFive() throws {
    let activity = BlueprintScienceActivityDefinition(
      kind: .invention,
      durationSeconds: 1_000,
      materials: [
        BlueprintMaterial(typeID: 11, quantity: 2),
        BlueprintMaterial(typeID: 12, quantity: 2),
      ],
      products: [
        BlueprintProduct(typeID: 200, quantity: 10, probability: 0.4),
        BlueprintProduct(typeID: 201, quantity: 1, probability: 0.3),
      ],
      requiredSkills: [
        BlueprintSkillRequirement(typeID: 1, level: 1),
        BlueprintSkillRequirement(typeID: 2, level: 1),
        BlueprintSkillRequirement(typeID: 3, level: 1),
      ],
      source: SourceIdentity(provider: "fixture", version: "1")
    )
    let decryptor = BlueprintDecryptorDefinition(
      typeID: 34205,
      probabilityMultiplier: 1.1,
      runModifier: 0,
      materialEfficiencyModifier: 3,
      timeEfficiencyModifier: 6,
      source: SourceIdentity(provider: "fixture", version: "1")
    )
    let plan = try BlueprintSciencePlanner.inventionPlan(
      inputBPC: .ownedBPC(itemID: 88),
      inputBlueprintTypeID: 100,
      selectedOutputBlueprintTypeID: 200,
      activity: activity,
      characterID: 42,
      characterName: "Fixture Pilot",
      trainedSkillLevels: [1: 5, 2: 5, 3: 5],
      decryptor: decryptor,
      attemptCost: 1_000,
      requiredSuccesses: 2
    )

    #expect(plan.outputBlueprintTypeID == 200)
    #expect(plan.outputRuns == 10)
    #expect(plan.outputMaterialEfficiency == 5)
    #expect(plan.outputTimeEfficiency == 10)
    #expect(plan.forecast.expectedAttempts > 2)
    #expect(plan.confidenceInputBPCRuns == plan.forecast.attemptsForConfidence)
    #expect(plan.forecast.confidencePlanCost == Double(plan.confidenceInputBPCRuns) * 1_000)
  }

  @Test
  func binomialConfidencePlanUsesWholeAttempts() {
    let forecast = BlueprintInventionRisk.forecast(
      requiredSuccesses: 1,
      successProbability: 0.5,
      attemptCost: 100
    )

    #expect(forecast.expectedAttempts == 2)
    #expect(forecast.attemptsForConfidence == 5)
    #expect(forecast.expectedCost == 200)
    #expect(forecast.confidencePlanCost == 500)
  }

  @Test
  func pkceUsesS256SafeValues() throws {
    let value = try PKCEChallenge.generate()

    #expect(value.verifier.count >= 43)
    #expect(value.challenge.count == 43)
    #expect(!value.verifier.contains("+"))
    #expect(!value.challenge.contains("="))
  }

  @Test
  func simpleAppUsesItsOwnRegisteredLoopbackCallback() {
    #expect(
      EVEConstants.ssoClientID
        == "34c9c1fc6ae94f518e4edf4c5a98eb8c"
    )
    #expect(
      EVEConstants.callbackURL.absoluteString
        == "http://localhost:52722/callback"
    )
    #expect(EVEConstants.callbackPort == 52_722)
  }

  @Test
  func authorizationSnapshotExposesOnlyItsOwnScopesInStableOrder() {
    let snapshot = AuthorizationSnapshot(
      characterID: 42,
      characterName: "Fixture Pilot",
      scopes: [
        "esi-wallet.read_character_wallet.v1",
        "esi-assets.read_assets.v1",
        "esi-skills.read_skills.v1",
      ]
    )

    #expect(
      snapshot.sortedScopes == [
        "esi-assets.read_assets.v1",
        "esi-skills.read_skills.v1",
        "esi-wallet.read_character_wallet.v1",
      ]
    )
  }

  @Test
  func authorizationRequestContainsEveryDisplayedScope() async throws {
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: CountingRefreshTokenStore(token: nil),
      exchange: SuccessfulTokenExchange(),
      identityVerifier: FixtureIdentityVerifier()
    )

    let pending = try await service.beginAuthorization()
    let components = try #require(
      URLComponents(
        url: pending.authorizationURL,
        resolvingAgainstBaseURL: false
      )
    )
    let scopeValue = try #require(
      components.queryItems?.first(where: { $0.name == "scope" })?.value
    )

    #expect(
      Set(scopeValue.split(separator: " ").map(String.init))
        == EVEScope.versionOne
    )
  }

  @Test
  func authorizationRequestsNetWorthCorporationAndContractScopes() {
    #expect(
      CorporationAssetSyncService.requiredScopes.isSubset(
        of: EVEScope.versionOne
      )
    )
    #expect(
      CorporationWalletSyncService.requiredScopes.isSubset(
        of: EVEScope.versionOne
      )
    )
    #expect(
      EVEScope.versionOne.contains(PrivateContractSyncService.requiredScope)
    )
  }

  @Test
  func reusableSSOSessionDoesNotReloadKeychainForUsableLease() async throws {
    let store = CountingRefreshTokenStore(token: "refresh-token")
    let exchange = CountingTokenExchange()
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: store,
      exchange: exchange,
      identityVerifier: FixtureIdentityVerifier()
    )

    let first = try await service.accessTokenLease(characterID: 42)
    let second = try await service.accessTokenLease(characterID: 42)
    let refreshCount = await exchange.refreshCount

    #expect(first.accessToken == "access-token")
    #expect(second.accessToken == first.accessToken)
    #expect(store.loadCount == 1)
    #expect(refreshCount == 1)
  }

  @Test
  func concurrentLeaseRequestsForOneCharacterShareOneRefresh() async throws {
    let store = CountingRefreshTokenStore(token: "refresh-token")
    let exchange = GatedTokenExchange()
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: store,
      exchange: exchange,
      identityVerifier: FixtureIdentityVerifier()
    )

    let callers = (0..<5).map { _ in
      Task { try await service.accessTokenLease(characterID: 42) }
    }
    await exchange.waitForPendingRefresh()
    for _ in 0..<20 { await Task.yield() }
    await exchange.release()
    var tokens: [String] = []
    for caller in callers {
      tokens.append(try await caller.value.accessToken)
    }

    #expect(tokens == Array(repeating: "access-token", count: 5))
    #expect(await exchange.refreshCount == 1)
    #expect(store.loadCount == 1)
    #expect(store.saveCount == 1)
  }

  @Test
  func revokingDuringARefreshKeepsTheRotatedTokenOut() async throws {
    let store = CountingRefreshTokenStore(token: "refresh-token")
    let exchange = GatedTokenExchange()
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: store,
      exchange: exchange,
      identityVerifier: FixtureIdentityVerifier()
    )

    let caller = Task { try await service.accessTokenLease(characterID: 42) }
    await exchange.waitForPendingRefresh()
    try await service.revokeLocalAuthorization(characterID: 42)
    await exchange.release()

    await #expect(throws: AuthError.noStoredAuthorization) {
      _ = try await caller.value
    }
    #expect(store.saveCount == 0)
    #expect(try store.load(characterID: 42) == nil)
  }

  @Test
  func developmentKeychainNeverAddressesProductionCredentials() throws {
    let production = "com.local.EVENexusSimple.refresh-token"
    for identifier in [nil, "com.local.EVENexusSimple", "unrelated.test.bundle"] {
      #expect(
        KeychainRefreshTokenStore.serviceName(applicationIdentifier: identifier) == production)
    }
    let development = KeychainRefreshTokenStore.serviceName(
      applicationIdentifier: "com.local.EVENexusSimple.DEV")
    #expect(development == "com.local.EVENexusSimple.DEV.refresh-token")
    let client = ScriptedKeychainSecItemClient(
      updateStatuses: [errSecSuccess], addStatuses: [],
      deleteStatuses: [errSecSuccess, errSecSuccess])
    let store = KeychainRefreshTokenStore(service: development, client: client)
    try store.save("synthetic-token", characterID: 42)
    #expect(try store.load(characterID: 42) == nil)
    try store.delete(characterID: 42)
    #expect(client.accessedServices.count == 5)
    #expect(client.accessedServices.allSatisfy { $0 == development })
  }

  @Test
  func missingEntitlementNeverWritesFreshTokenToLegacyKeychain() {
    let client = ScriptedKeychainSecItemClient(
      updateStatuses: [errSecMissingEntitlement],
      addStatuses: [],
      deleteStatuses: []
    )
    let store = KeychainRefreshTokenStore(client: client)

    #expect(throws: AuthError.keychain(errSecMissingEntitlement)) {
      try store.save("fresh-refresh-token", characterID: 42)
    }
    #expect(client.updateUsesDataProtectionKeychain == [true])
    #expect(client.addCount == 0)
    #expect(client.deletedAccounts.isEmpty)
  }

  @Test
  func missingEntitlementNeverReadsLegacyKeychain() {
    let client = ScriptedKeychainSecItemClient(
      updateStatuses: [], addStatuses: [], deleteStatuses: [],
      copyResults: [(errSecMissingEntitlement, nil)]
    )
    let store = KeychainRefreshTokenStore(client: client)

    #expect(throws: AuthError.keychain(errSecMissingEntitlement)) {
      _ = try store.load(characterID: 42)
    }
    #expect(client.copyUsesDataProtectionKeychain == [true])
  }

  @Test
  func legacyTokenMigratesOnlyIntoProtectedKeychain() throws {
    let token = "legacy-refresh-token"
    let client = ScriptedKeychainSecItemClient(
      updateStatuses: [],
      addStatuses: [errSecSuccess],
      deleteStatuses: [errSecSuccess],
      copyResults: [
        (errSecItemNotFound, nil),
        (errSecSuccess, Data(token.utf8)),
      ]
    )
    let store = KeychainRefreshTokenStore(client: client)

    #expect(try store.load(characterID: 42) == token)
    #expect(client.copyUsesDataProtectionKeychain == [true, false])
    #expect(client.updateUsesDataProtectionKeychain.isEmpty)
    #expect(client.addUsesDataProtectionKeychain == [true])
    #expect(client.deleteUsesDataProtectionKeychain == [false])
    #expect(client.deletedAccounts == ["42"])
  }

  @Test
  func genericAuthorizationStoresTheVerifiedCharacterIdentity() async throws {
    let store = CountingRefreshTokenStore(token: nil)
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: store,
      exchange: SuccessfulTokenExchange(),
      identityVerifier: FixtureIdentityVerifier()
    )
    let pending = try await service.beginAuthorization()
    let callback = callbackURL(for: pending)

    let result = try await service.completeAuthorization(
      callbackURL: callback,
      pending: pending
    )

    #expect(result.0.characterID == 42)
    #expect(result.0.characterName == "Fixture Pilot")
    #expect(store.savedCharacterIDs == [42])
  }

  @Test
  func characterSpecificReauthorizationReplacesOnlyMatchingIdentity()
    async throws
  {
    let store = CountingRefreshTokenStore(token: "old-refresh-token")
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: store,
      exchange: SuccessfulTokenExchange(),
      identityVerifier: FixtureIdentityVerifier()
    )
    let pending = try await service.beginAuthorization()
    let callback = callbackURL(for: pending)

    let result = try await service.completeAuthorization(
      callbackURL: callback,
      pending: pending,
      expectedCharacterID: 42
    )

    #expect(result.0.characterID == 42)
    #expect(result.0.scopes == EVEScope.versionOne)
    #expect(store.savedCharacterIDs == [42])
    #expect(store.saveCount == 1)
  }

  @Test
  func batchReauthorizationRejectsWrongCharacterBeforeSavingToken()
    async throws
  {
    let store = CountingRefreshTokenStore(token: nil)
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: store,
      exchange: SuccessfulTokenExchange(),
      identityVerifier: FixtureIdentityVerifier()
    )
    let pending = try await service.beginAuthorization()
    let callback = callbackURL(for: pending)

    await #expect(
      throws: AuthError.unexpectedCharacter(expected: 7, received: 42)
    ) {
      _ = try await service.completeAuthorization(
        callbackURL: callback,
        pending: pending,
        expectedCharacterID: 7
      )
    }
    #expect(store.saveCount == 0)
  }

  @Test
  func callbackRejectsDuplicateParametersWithoutCrashing() async throws {
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: CountingRefreshTokenStore(token: nil),
      exchange: SuccessfulTokenExchange(),
      identityVerifier: FixtureIdentityVerifier()
    )
    let pending = try await service.beginAuthorization()
    var components = URLComponents(
      url: callbackURL(for: pending),
      resolvingAgainstBaseURL: false
    )!
    components.queryItems?.append(
      URLQueryItem(name: "state", value: pending.state)
    )

    await #expect(throws: AuthError.invalidCallback) {
      _ = try await service.completeAuthorization(
        callbackURL: components.url!,
        pending: pending
      )
    }
  }

  @Test
  func callbackMustMatchRegisteredLoopbackURLExactly() async throws {
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: CountingRefreshTokenStore(token: nil),
      exchange: SuccessfulTokenExchange(),
      identityVerifier: FixtureIdentityVerifier()
    )
    let pending = try await service.beginAuthorization()
    var components = URLComponents(
      url: callbackURL(for: pending),
      resolvingAgainstBaseURL: false
    )!
    components.path = "/not-the-registered-callback"

    await #expect(throws: AuthError.invalidCallback) {
      _ = try await service.completeAuthorization(
        callbackURL: components.url!,
        pending: pending
      )
    }
  }

  @Test
  func authorizationAttemptCannotBeReplayed() async throws {
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: CountingRefreshTokenStore(token: nil),
      exchange: SuccessfulTokenExchange(),
      identityVerifier: FixtureIdentityVerifier()
    )
    let pending = try await service.beginAuthorization()
    let callback = callbackURL(for: pending)

    _ = try await service.completeAuthorization(
      callbackURL: callback,
      pending: pending
    )
    await #expect(throws: AuthError.invalidAuthorizationAttempt) {
      _ = try await service.completeAuthorization(
        callbackURL: callback,
        pending: pending
      )
    }
  }

  @Test
  func revokingLocalAuthorizationDeletesTokenAndCachedLease() async throws {
    let store = CountingRefreshTokenStore(token: "refresh-token")
    let exchange = CountingTokenExchange()
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: store,
      exchange: exchange,
      identityVerifier: FixtureIdentityVerifier()
    )

    _ = try await service.accessTokenLease(characterID: 42)
    try await service.revokeLocalAuthorization(characterID: 42)

    #expect(store.deleteCount == 1)
    await #expect(throws: AuthError.noStoredAuthorization) {
      _ = try await service.accessTokenLease(characterID: 42)
    }
  }

  @Test
  func callbackRejectsUntrustedErrorText() async throws {
    let service = EVESSOService(
      configuration: SSOConfiguration(clientID: "fixture-client"),
      tokenStore: CountingRefreshTokenStore(token: nil),
      exchange: SuccessfulTokenExchange(),
      identityVerifier: FixtureIdentityVerifier()
    )
    let pending = try await service.beginAuthorization()
    var components = URLComponents(
      url: EVEConstants.callbackURL,
      resolvingAgainstBaseURL: false
    )!
    components.queryItems = [
      URLQueryItem(name: "error", value: "<script>alert(1)</script>"),
      URLQueryItem(name: "state", value: pending.state),
    ]

    await #expect(throws: AuthError.invalidCallback) {
      _ = try await service.completeAuthorization(
        callbackURL: components.url!,
        pending: pending
      )
    }
  }

  @Test
  func loopbackParserRejectsWrongStateAndAcceptsFragmentedRequestShape() {
    let valid =
      "GET /callback?code=fixture&state=expected HTTP/1.1\r\nHost: localhost\r\n\r\n"
    let wrongState =
      "GET /callback?code=fixture&state=attacker HTTP/1.1\r\nHost: localhost\r\n\r\n"
    let wrongPath =
      "GET /other?code=fixture&state=expected HTTP/1.1\r\nHost: localhost\r\n\r\n"

    #expect(
      LoopbackCallbackRequestParser.parse(
        valid,
        expectedState: "expected"
      )?.path == "/callback"
    )
    #expect(
      LoopbackCallbackRequestParser.parse(
        wrongState,
        expectedState: "expected"
      ) == nil
    )
    #expect(
      LoopbackCallbackRequestParser.parse(
        wrongPath,
        expectedState: "expected"
      ) == nil
    )
  }

  @Test
  func mixedRSAAndECKeySetDecodesWithoutDroppingAllKeys() throws {
    let fixture = Data(
      """
      {
        "keys": [
          {
            "kty": "RSA",
            "kid": "rsa",
            "use": "sig",
            "alg": "RS256",
            "n": "AQ",
            "e": "AQAB"
          },
          {
            "kty": "EC",
            "kid": "ec",
            "use": "sig",
            "alg": "ES256",
            "crv": "P-256",
            "x": "AQ",
            "y": "Ag"
          }
        ]
      }
      """.utf8
    )

    let keySet = try JSONDecoder().decode(
      JSONWebKeySet.self,
      from: fixture
    )

    #expect(keySet.keys.count == 2)
    #expect(keySet.keys.map(\.algorithm) == ["RS256", "ES256"])
  }

  @Test
  func blueprintKindComesFromBlueprintEndpointQuantity() {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let original = OwnedBlueprintInstance(
      id: 1,
      blueprintTypeID: 2,
      locationID: 3,
      quantity: -1,
      runs: -1,
      materialEfficiency: 10,
      timeEfficiency: 20,
      source: source
    )
    let copy = OwnedBlueprintInstance(
      id: 2,
      blueprintTypeID: 2,
      locationID: 3,
      quantity: -2,
      runs: 4,
      materialEfficiency: 10,
      timeEfficiency: 20,
      source: source
    )

    #expect(original.kind == .original)
    #expect(copy.kind == .copy)
    #expect(copy.runs == 4)
  }

  @Test
  func stackedUnusedOriginalsAreOriginalsIncludingStoredSnapshots() throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    // ESI reports a stack of never-used originals with a positive quantity.
    let stack = OwnedBlueprintInstance(
      id: 1,
      blueprintTypeID: 46_166,
      locationID: 3,
      quantity: 24,
      runs: -1,
      materialEfficiency: 0,
      timeEfficiency: 0,
      source: source
    )
    #expect(stack.kind == .original)
    let inconsistent = OwnedBlueprintInstance(
      id: 2,
      blueprintTypeID: 46_166,
      locationID: 3,
      quantity: 3,
      runs: 5,
      materialEfficiency: 0,
      timeEfficiency: 0,
      source: source
    )
    #expect(inconsistent.kind == .unknown)

    // A snapshot stored before this rule keeps `unknown` on disk.
    var stored = try JSONSerialization.jsonObject(
      with: JSONEncoder().encode(stack)
    ) as! [String: Any]
    stored["kind"] = "unknown"
    let decoded = try JSONDecoder().decode(
      OwnedBlueprintInstance.self,
      from: JSONSerialization.data(withJSONObject: stored)
    )
    #expect(decoded.kind == .original)
    let copy = try JSONDecoder().decode(
      OwnedBlueprintInstance.self,
      from: JSONEncoder().encode(
        OwnedBlueprintInstance(
          id: 3,
          blueprintTypeID: 2,
          locationID: 3,
          quantity: -2,
          runs: 4,
          materialEfficiency: 10,
          timeEfficiency: 20,
          source: source
        )
      )
    )
    #expect(copy.kind == .copy)
  }

  @Test
  func ownedBPCValuationUsesMarketThenInferredInventionInputs() throws {
    let source = SourceIdentity(provider: "fixture", version: "1")
    func offer(_ id: Int64, runs: Int, me: Int, te: Int, price: Double)
      -> ProductionTreeContractBlueprintOption
    {
      ProductionTreeContractBlueprintOption(
        recordID: id, contractID: id, kind: .copy, runs: runs,
        materialEfficiency: me, timeEfficiency: te, price: price,
        locationID: 60_003_760, locationName: "Jita"
      )
    }
    // Only equal-or-better copies count; 10 runs for 20 M is 2 M per run.
    let market = OwnedBPCValuation.marketValue(
      usedRuns: 3,
      materialEfficiency: 10,
      timeEfficiency: 20,
      offers: [
        offer(1, runs: 1, me: 8, te: 16, price: 500_000),
        offer(2, runs: 10, me: 10, te: 20, price: 20_000_000),
        offer(3, runs: 2, me: 10, te: 20, price: 5_000_000),
      ]
    )
    #expect(market == 6_000_000)
    #expect(
      OwnedBPCValuation.marketValue(
        usedRuns: 1, materialEfficiency: 10, timeEfficiency: 20,
        offers: [offer(1, runs: 1, me: 8, te: 16, price: 500_000)]
      ) == nil
    )

    func decryptor(_ id: Int64, _ p: Double, _ runs: Int, _ me: Int, _ te: Int)
      -> BlueprintDecryptorDefinition
    {
      BlueprintDecryptorDefinition(
        typeID: id, probabilityMultiplier: p, runModifier: runs,
        materialEfficiencyModifier: me, timeEfficiencyModifier: te,
        source: source
      )
    }
    let decryptors = [
      decryptor(34_201, 1.2, 1, 2, 10),
      decryptor(34_202, 1.8, 4, -1, 4),
      decryptor(34_203, 0.6, 9, -2, 2),
      decryptor(34_204, 1.5, 3, 1, -2),
      decryptor(34_205, 1.1, 0, 3, 6),
      decryptor(34_206, 1.0, 2, 1, 8),
      decryptor(34_207, 1.9, 2, 1, -2),
      decryptor(34_208, 0.9, 7, 2, 0),
    ]
    // Rhea BPC: 8 runs, ME 4, TE 4 = 1 base run + Optimized Augmentation.
    let rhea = try #require(
      OwnedBPCValuation.decryptorCandidates(
        materialEfficiency: 4, timeEfficiency: 4, availableRuns: 8,
        baseRuns: 1, decryptors: decryptors
      )
    )
    #expect(rhea.map { $0?.typeID } == [34_208])
    // Parity and Optimized Attainment share ME/TE; full runs decide.
    let parity = try #require(
      OwnedBPCValuation.decryptorCandidates(
        materialEfficiency: 3, timeEfficiency: 2, availableRuns: 13,
        baseRuns: 10, decryptors: decryptors
      )
    )
    #expect(parity.map { $0?.typeID } == [34_204])
    // After used runs both remain candidates and are averaged.
    let usedUp = try #require(
      OwnedBPCValuation.decryptorCandidates(
        materialEfficiency: 3, timeEfficiency: 2, availableRuns: 5,
        baseRuns: 10, decryptors: decryptors
      )
    )
    #expect(usedUp.map { $0?.typeID } == [34_204, 34_207])
    #expect(OwnedBPCValuation.average([10, 20]) == 15)
    #expect(OwnedBPCValuation.average([10, nil]) == nil)
    let plain = try #require(
      OwnedBPCValuation.decryptorCandidates(
        materialEfficiency: 2, timeEfficiency: 4, availableRuns: 10,
        baseRuns: 10, decryptors: decryptors
      )
    )
    #expect(plain.count == 1 && plain[0] == nil)
    #expect(
      OwnedBPCValuation.decryptorCandidates(
        materialEfficiency: 10, timeEfficiency: 20, availableRuns: 40,
        baseRuns: 10, decryptors: decryptors
      ) == nil
    )

    #expect(
      OwnedBPCValuation.estimatedItemValue(
        materials: [
          BlueprintMaterial(typeID: 34, quantity: 100),
          BlueprintMaterial(typeID: 35, quantity: 10),
        ],
        adjustedPrices: [
          34: AdjustedPrice(typeID: 34, adjustedPrice: 4, averagePrice: 5),
          35: AdjustedPrice(typeID: 35, adjustedPrice: 10, averagePrice: 9),
        ]
      ) == 500
    )
    #expect(
      OwnedBPCValuation.scienceJobCostPerRun(
        estimatedItemValue: 1_000_000, feeFactor: 0.1
      ) == 2_000
    )
    // 40 M per attempt, 25 % success, 8 runs per success = 20 M per run.
    #expect(
      OwnedBPCValuation.inventionCostPerRun(
        attemptCost: 40_000_000, successProbability: 0.25, outputRuns: 8
      ) == 20_000_000
    )
  }

  @Test
  func researchCostUsesLevelMultipliersAndSeparateFacilityContexts() throws {
    let source = SourceIdentity(
      provider: "fixture",
      version: "1",
      capturedAt: .distantPast
    )
    let original = OwnedBlueprintInstance(
      id: 1,
      blueprintTypeID: 100,
      locationID: 3,
      quantity: -1,
      runs: -1,
      materialEfficiency: 2,
      timeEfficiency: 4,
      source: source
    )
    let definition = BlueprintResearchDefinition(
      blueprintTypeID: 100,
      blueprintName: "Fixture Blueprint",
      basePrice: 1_000,
      manufacturingMaterials: [
        BlueprintMaterial(typeID: 2, quantity: 7)
      ],
      materialResearchTimeSeconds: 60,
      timeResearchTimeSeconds: 60,
      source: source
    )
    let materialFacility = BlueprintResearchFacilityContext(
      activity: .materialEfficiency,
      solarSystemID: 30_000_142,
      solarSystemName: "Jita",
      facilityName: "Fixture Lab",
      systemCostIndex: 0.1,
      jobCostMultiplier: 0.9,
      facilityTaxRate: 0.01,
      sccSurchargeRate: 0.02,
      alphaSurchargeRate: 0,
      needsReview: false,
      source: source
    )
    let timeFacility = BlueprintResearchFacilityContext(
      activity: .timeEfficiency,
      solarSystemID: 30_000_142,
      solarSystemName: "Jita",
      facilityName: "Fixture Lab",
      systemCostIndex: 0.2,
      jobCostMultiplier: 1,
      facilityTaxRate: 0,
      sccSurchargeRate: 0.02,
      alphaSurchargeRate: 0,
      needsReview: false,
      source: source
    )
    let pricing = BlueprintResearchPricingInput(
      adjustedPrices: [
        2: AdjustedPrice(
          typeID: 2,
          adjustedPrice: 100,
          averagePrice: nil
        )
      ],
      adjustedPriceSource: source,
      materialFacility: materialFacility,
      timeFacility: timeFacility
    )
    let quote = BlueprintResearchCostCalculator.quote(
      instance: original,
      definition: definition,
      pricing: pricing,
      calculatedAt: .distantPast
    )

    #expect(quote.manufacturingBaseCost == 700)
    #expect(abs(try #require(quote.levels[0].materialStepCost) - 1.68) < 0.000_001)
    #expect(abs(try #require(quote.currentMaterialResearchValue) - 4) < 0.000_001)
    #expect(
      abs(try #require(quote.currentTimeResearchValue) - 7.333_333_333)
        < 0.000_001
    )
    #expect(
      abs(try #require(quote.estimatedReplacementValue) - 1_011.333_333_333)
        < 0.000_001
    )
    #expect(quote.ruleVersion == "ccp-blueprint-research-2026-07-v1")

    let asymmetricQuote = BlueprintResearchCostCalculator.quote(
      instance: OwnedBlueprintInstance(
        id: 2,
        blueprintTypeID: 100,
        locationID: 3,
        quantity: -1,
        runs: -1,
        materialEfficiency: 9,
        timeEfficiency: 14,
        source: source
      ),
      definition: definition,
      pricing: pricing,
      calculatedAt: .distantPast
    )
    #expect(asymmetricQuote.isMaterialLevelResearched(9))
    #expect(!asymmetricQuote.isMaterialLevelResearched(10))
    #expect(asymmetricQuote.isTimeLevelResearched(7))
    #expect(!asymmetricQuote.isTimeLevelResearched(8))
  }

  @Test
  func copiesAndUnverifiedResearchMaterialsNeverGainInventedValue() {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let copy = OwnedBlueprintInstance(
      id: 2,
      blueprintTypeID: 100,
      locationID: 3,
      quantity: -2,
      runs: 4,
      materialEfficiency: 10,
      timeEfficiency: 20,
      source: source
    )
    let definition = BlueprintResearchDefinition(
      blueprintTypeID: 100,
      blueprintName: "Fixture Blueprint",
      basePrice: 1_000,
      manufacturingMaterials: [
        BlueprintMaterial(typeID: 2, quantity: 7)
      ],
      materialResearchMaterials: [
        BlueprintMaterial(typeID: 3, quantity: 1)
      ],
      materialResearchTimeSeconds: 60,
      timeResearchTimeSeconds: 60,
      source: source
    )
    let quote = BlueprintResearchCostCalculator.quote(
      instance: copy,
      definition: definition,
      pricing: BlueprintResearchPricingInput(
        adjustedPrices: [
          2: AdjustedPrice(
            typeID: 2,
            adjustedPrice: 100,
            averagePrice: nil
          )
        ],
        adjustedPriceSource: source,
        materialFacility: nil,
        timeFacility: nil
      )
    )

    #expect(!quote.isResearchable)
    #expect(quote.estimatedReplacementValue == nil)
    #expect(
      quote.warnings.contains {
        $0.code == "blueprint.copy-not-researchable"
      }
    )
    #expect(
      quote.warnings.contains {
        $0.code == "blueprint.research-additional-materials"
          && $0.severity == .blocking
      }
    )
  }

  @Test
  func blueprintPortfolioPreservesOwnerAndUnavailableSourceState() {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let original = OwnedBlueprintInstance(
      id: 1,
      blueprintTypeID: 100,
      locationID: 3,
      quantity: -1,
      runs: -1,
      materialEfficiency: 0,
      timeEfficiency: 0,
      source: source
    )
    let portfolio = BlueprintPortfolio(
      inventories: [
        OwnedBlueprintInventory(
          ownerID: 2,
          ownerName: "Zulu",
          blueprints: Sourced(
            state: .unavailable,
            value: nil,
            source: source
          )
        ),
        OwnedBlueprintInventory(
          ownerID: 1,
          ownerName: "Alpha",
          blueprints: Sourced(
            state: .fresh,
            value: [original],
            source: source
          )
        ),
      ]
    )

    #expect(portfolio.entries.map(\.ownerName) == ["Alpha"])
    #expect(portfolio.sourceStates == [.fresh, .unavailable])
  }

  @Test
  func missingSkillsRemainUnknown() {
    let source = SourceIdentity(provider: "fixture", version: "1")
    let snapshot = CharacterCapabilitySnapshot(
      character: CharacterIdentity(id: 1, name: "Pilot"),
      cloneState: .unknown,
      skills: Sourced(
        state: .forbidden,
        value: nil,
        source: source
      ),
      standings: Sourced(
        state: .fresh,
        value: [:],
        source: source
      )
    )

    #expect(snapshot.skillLevel(3380) == nil)
  }

  private func callbackURL(for pending: PendingAuthorization) -> URL {
    var components = URLComponents(
      url: EVEConstants.callbackURL,
      resolvingAgainstBaseURL: false
    )!
    components.queryItems = [
      URLQueryItem(name: "code", value: "fixture"),
      URLQueryItem(name: "state", value: pending.state),
    ]
    return components.url!
  }
}

private final class CountingRefreshTokenStore:
  RefreshTokenStoring, @unchecked Sendable
{
  private let lock = NSLock()
  private var token: String?
  private var recordedLoadCount = 0
  private var recordedSaveCount = 0
  private var recordedDeleteCount = 0
  private var recordedSavedCharacterIDs: [Int64] = []

  init(token: String?) {
    self.token = token
  }

  var loadCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return recordedLoadCount
  }

  var saveCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return recordedSaveCount
  }

  var savedCharacterIDs: [Int64] {
    lock.lock()
    defer { lock.unlock() }
    return recordedSavedCharacterIDs
  }

  var deleteCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return recordedDeleteCount
  }

  func save(_ token: String, characterID: Int64) throws {
    lock.lock()
    defer { lock.unlock() }
    recordedSaveCount += 1
    recordedSavedCharacterIDs.append(characterID)
    self.token = token
  }

  func load(characterID: Int64) throws -> String? {
    lock.lock()
    defer { lock.unlock() }
    recordedLoadCount += 1
    return token
  }

  func delete(characterID: Int64) throws {
    lock.lock()
    defer { lock.unlock() }
    recordedDeleteCount += 1
    token = nil
  }
}

private actor SuccessfulTokenExchange: TokenExchanging {
  func exchange(
    code: String,
    verifier: String,
    configuration: SSOConfiguration
  ) async throws -> SSOTokenResponse {
    SSOTokenResponse(
      accessToken: "access-token",
      expiresIn: 3_600,
      refreshToken: "refresh-token"
    )
  }

  func refresh(
    refreshToken: String,
    configuration: SSOConfiguration
  ) async throws -> SSOTokenResponse {
    throw AuthError.invalidTokenResponse
  }
}

/// Holds every refresh until `release()`, so tests can overlap callers.
private actor GatedTokenExchange: TokenExchanging {
  private(set) var refreshCount = 0
  private var isReleased = false
  private var gate: [CheckedContinuation<Void, Never>] = []
  private var pendingWaiters: [CheckedContinuation<Void, Never>] = []

  func exchange(
    code: String,
    verifier: String,
    configuration: SSOConfiguration
  ) async throws -> SSOTokenResponse {
    throw AuthError.invalidTokenResponse
  }

  func refresh(
    refreshToken: String,
    configuration: SSOConfiguration
  ) async throws -> SSOTokenResponse {
    refreshCount += 1
    for waiter in pendingWaiters { waiter.resume() }
    pendingWaiters.removeAll()
    if !isReleased {
      await withCheckedContinuation { gate.append($0) }
    }
    return SSOTokenResponse(
      accessToken: "access-token",
      expiresIn: 3_600,
      refreshToken: "rotated-refresh-token"
    )
  }

  func waitForPendingRefresh() async {
    guard refreshCount == 0 else { return }
    await withCheckedContinuation { pendingWaiters.append($0) }
  }

  func release() {
    isReleased = true
    for waiter in gate { waiter.resume() }
    gate.removeAll()
  }
}

private actor CountingTokenExchange: TokenExchanging {
  private(set) var refreshCount = 0

  func exchange(
    code: String,
    verifier: String,
    configuration: SSOConfiguration
  ) async throws -> SSOTokenResponse {
    throw AuthError.invalidTokenResponse
  }

  func refresh(
    refreshToken: String,
    configuration: SSOConfiguration
  ) async throws -> SSOTokenResponse {
    refreshCount += 1
    return SSOTokenResponse(
      accessToken: "access-token",
      expiresIn: 3_600,
      refreshToken: "rotated-refresh-token"
    )
  }
}

private final class ScriptedKeychainSecItemClient:
  KeychainSecItemOperating, @unchecked Sendable
{
  private let lock = NSLock()
  private var updateStatuses: [OSStatus]
  private var addStatuses: [OSStatus]
  private var deleteStatuses: [OSStatus]
  private var copyResults: [(OSStatus, Data?)]
  private var recordedAddCount = 0
  private var recordedDeletedAccounts: [String] = []
  private var recordedServices: [String] = []
  private var recordedUpdateUsesDataProtectionKeychain: [Bool] = []
  private var recordedAddUsesDataProtectionKeychain: [Bool] = []
  private var recordedCopyUsesDataProtectionKeychain: [Bool] = []
  private var recordedDeleteUsesDataProtectionKeychain: [Bool] = []

  init(
    updateStatuses: [OSStatus],
    addStatuses: [OSStatus],
    deleteStatuses: [OSStatus],
    copyResults: [(OSStatus, Data?)] = []
  ) {
    self.updateStatuses = updateStatuses
    self.addStatuses = addStatuses
    self.deleteStatuses = deleteStatuses
    self.copyResults = copyResults
  }

  var accessedServices: [String] {
    lock.lock()
    defer { lock.unlock() }
    return recordedServices
  }

  var addCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return recordedAddCount
  }

  var deletedAccounts: [String] {
    lock.lock()
    defer { lock.unlock() }
    return recordedDeletedAccounts
  }

  var updateUsesDataProtectionKeychain: [Bool] {
    lock.lock()
    defer { lock.unlock() }
    return recordedUpdateUsesDataProtectionKeychain
  }

  var addUsesDataProtectionKeychain: [Bool] {
    lock.lock()
    defer { lock.unlock() }
    return recordedAddUsesDataProtectionKeychain
  }

  var copyUsesDataProtectionKeychain: [Bool] {
    lock.lock()
    defer { lock.unlock() }
    return recordedCopyUsesDataProtectionKeychain
  }

  var deleteUsesDataProtectionKeychain: [Bool] {
    lock.lock()
    defer { lock.unlock() }
    return recordedDeleteUsesDataProtectionKeychain
  }

  func update(
    query: [String: Any],
    attributes: [String: Any]
  ) -> OSStatus {
    lock.lock()
    defer { lock.unlock() }
    recordedServices.append(query[kSecAttrService as String] as? String ?? "")
    recordedUpdateUsesDataProtectionKeychain.append(
      query[kSecUseDataProtectionKeychain as String] as? Bool == true
    )
    return updateStatuses.removeFirst()
  }

  func add(attributes: [String: Any]) -> OSStatus {
    lock.lock()
    defer { lock.unlock() }
    recordedServices.append(attributes[kSecAttrService as String] as? String ?? "")
    recordedAddUsesDataProtectionKeychain.append(
      attributes[kSecUseDataProtectionKeychain as String] as? Bool == true
    )
    recordedAddCount += 1
    return addStatuses.removeFirst()
  }

  func copy(query: [String: Any]) -> (OSStatus, Data?) {
    lock.lock()
    defer { lock.unlock() }
    recordedServices.append(query[kSecAttrService as String] as? String ?? "")
    recordedCopyUsesDataProtectionKeychain.append(
      query[kSecUseDataProtectionKeychain as String] as? Bool == true
    )
    if copyResults.isEmpty {
      return (errSecItemNotFound, nil)
    }
    return copyResults.removeFirst()
  }

  func delete(query: [String: Any]) -> OSStatus {
    lock.lock()
    defer { lock.unlock() }
    recordedServices.append(query[kSecAttrService as String] as? String ?? "")
    recordedDeleteUsesDataProtectionKeychain.append(
      query[kSecUseDataProtectionKeychain as String] as? Bool == true
    )
    recordedDeletedAccounts.append(
      query[kSecAttrAccount as String] as? String ?? ""
    )
    return deleteStatuses.removeFirst()
  }
}

private struct FixtureIdentityVerifier: EVEIdentityVerifying {
  func verify(accessToken: String) async throws -> VerifiedEVEIdentity {
    VerifiedEVEIdentity(
      characterID: 42,
      characterName: "Fixture Pilot",
      scopes: EVEScope.versionOne,
      expiresAt: Date().addingTimeInterval(3_600)
    )
  }
}
