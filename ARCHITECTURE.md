# EVE New Eden Nexus - Assets, Industry, Markets – Architektur

> Kanonische Architektur des aktiven Bestands. SwiftUI-App `EVENexusSimpleApp`,
> Fachkern `EVENexusCore`, SQLite-Brücke `CSQLite` und lokales `EVEStaticDataKit`
> bleiben unverändert geschichtet. Die in der Tabelle genannten Skills sind
> historische Verantwortungsbezeichnungen, keine zusätzlich vorhandenen Swift-Packages.
> Die alternative Legacy-Architektur mit Domain/Application/Infrastructure/Persistence
> ist vollständig archiviert und keine zweite aktive Implementierung.
> Auswahl und Grenzen: [Konsolidierungsentscheidungen](Documentation/Consolidation/DECISIONS.md).

## Fenster und Navigation

`ContentView` hält die Auswahl des Arbeitsbereichs und seiner Unterseiten je Fenster. HUD und klassische Seitenleiste verwenden dieselben übergeordneten Ziele. Dashboard-Links öffnen eine bestimmte Unterseite. **Hub-Chancen** übergibt die Hub-Rolle an die bestehende Chancenansicht. **Kaufanalysen** wählt über `PurchaseAnalysisPage` zwischen Mondmaterialien, Mineralien (beide `MaterialPurchaseAnalysisView` mit der Materialart) und Reaktionen (`ReactionsView`); **Inventar** verwendet den Bestandsmodus. **Handel** und **Produktion** binden jeweils die aktive Fachansicht ein. Die Zuordnung der Bereiche ist im [Produktüberblick](PRODUCT.md#funktionsbereiche) beschrieben.

## Additive fachliche Integration

SwiftData V3 ergänzt einen versionierten, revisionsgesicherten Arbeitsdatenverbund.
V1 und V2 bleiben eingefroren. Lager-, Preis-, Wissenschafts- und Belegdienste leben im
bestehenden Kern; Projekt-, Reservierungs- und Einkaufsdatensätze sind seit 19.10.2026 nur noch
dekodierbare Altdaten ohne Logik; die App stellt Persistenz und Bedienung bereit.
Die Details zu Schnittstellen, Wissenschaftsversorgung und Sicherung stehen im
[Funktionsvertrag](Documentation/Consolidation/FUNCTIONAL_CONSOLIDATION.md).

Fertigungsprojekte samt Projektwahl, Reservierungen und Einkaufsbudget/-fortschritt
sind entfernt; der Planner hält Eingabe und Plan ausschließlich in
`StoredPlannerDraft`/`StoredPlan`. Manuelle Preisprofile sind entfernt
(`priceProfiles` bleibt als Altdatenfeld im `ConsolidationWorkspace`); die lokale
Sicherung/Wiederherstellung und der anonymisierte Diagnoseexport sind Teil der
allgemeinen Einstellungen. Das
verbleibende `ConsolidationWorkbenchView` dient nur noch dem Dialog Verkaufsbelege.
Der Dialog für Wissenschaftsaufträge ist seit 05.12.2026 entfernt; `science` bleibt
als Altdatenfeld im `ConsolidationWorkspace`, und der Planer liest es nicht mehr.
Automatische Migrations- und SDE-Sicherungen bleiben im Kern und im
App-Lebenszyklus unabhängig von diesen Bedienflächen aktiv.

Der eng begrenzte vollständige SwiftData-Restore ergänzt diese Sicherung:
`StoreFullRestore` besitzt Snapshot, Datensperre, Vorgangsprotokoll und
Dateiaustausch; `FullStoreRecovery` besitzt die bewusste Auswahl und isolierte
SwiftData-Prüfung. Die Prüfung läuft ohne normale Startimporte in einem
kurzlebigen Prozess. Die normale App öffnet den kanonischen Store erst nach
der Prüfung ausstehender Vorgänge. Schlüsselbund, Preferences, SDE und separate
Markt-/Vertragsspeicher gehören nicht zum Austausch. Vertrag und Nachweise:
[Review-Korrekturen](Documentation/REVIEW_FIXES_2026-10-02.md).

| Module | Owning skill | Input | Output |
| --- | --- | --- | --- |
| Governance | `eve-documentation-kit` | decisions and evidence | ADRs, contracts, handoffs |
| SDE lifecycle | `eve-sde-integration` | CCP metadata/archive | validated candidate |
| Static package | `eve-static-data-kit` | accepted SDE profile | static catalog batches |
| Authentication | `eve-auth-kit` | SSO callback | authorization snapshot, token lease |
| ESI transport | `eve-esi-kit` | request and token lease | provenance-bearing response |
| Character | `eve-character-kit` | ESI character responses | character snapshot |
| Personal wallet | target composition using `eve-auth-kit`, `eve-esi-kit` and `eve-ui-kit` | character authorization and sourced balance | cross-character portfolio |
| Assets | `eve-assets-kit` | paged per-character asset responses | immutable owner snapshots and station/owner warehouse projection |
| Blueprints | `eve-blueprints-kit` | SDE definitions and ESI instances | owned portfolio and research quote |
| Market | `eve-market-kit` | ESI orders and prices | order snapshot and quote |
| Reactions | `eve-reactions-kit` | SDE reaction activities, market quotes and optional verified facility context | reaction candidates and profitability snapshot |
| Industry | `eve-industry-kit` | accepted domain snapshots | industry plan snapshot |
| Presentation | `eve-ui-kit` | view states and commands | SwiftUI presentation |
| Verification | `eve-testing-kit` | contracts and fixtures | separated evidence |
| Updates | `eve-update-kit` | version inventory and preview | confirmed orchestration |

The modules never infer missing private data. `fresh`, `partial`, `stale`,
`forbidden` and `unavailable` remain explicit. SDE base prices and ESI adjusted
prices are never market-price fallbacks.

Item presentation follows the shared
[`ITEM_PRESENTATION.md`](Documentation/ITEM_PRESENTATION.md) contract. The visible resolved
entity owns the image Type ID: products use the produced root item, Blueprints
use their Blueprint Type ID, and materials or structures use their own Type ID.
Recursive Industry plans are child-first, so all Planner and Production
Overview consumers resolve a request through
`IndustryPlanSnapshot.topLevelProductNode(for:)`; they never use the first
arbitrary request node as an end-product image.

The active catalog stores the package-derived `ReactionRuleProfile` unchanged;
the app does not derive a second set of dogma rules. SwiftData stores production
profiles, characters, each character's complete sourced personal and authorized
Corporation asset snapshots, global
stock targets, each character's complete sourced blueprint snapshot, plans, a
mirror of the active SDE pointer and the latest per-character/per-domain ESI
snapshot metadata. Updating a domain replaces its metadata and prunes older
duplicates. Build-specific SDE payloads remain in SQLite.

Application startup treats the primary SwiftData container as the availability
gate for background work. After the container opens, the root view starts the
runtime-owned `StartupDataLoad` once per process: character synchronization and
planner configuration run in parallel, then moon, mineral and reaction analyses
run while `releaseStartupAutomaticScans` opens the gate for the automatic
Main-Hub and Public-Contracts schedules. The Dashboard joins this character
result instead of synchronizing again. When that container cannot be opened, the recovery
surface is shown without opening or migrating the secondary Public Contracts
store and without starting ESI or automation tasks. On a normal launch,
independent active-SDE, service-status, demand-ledger, opportunity-snapshot and
Contract-automation loads are started together; actor isolation still owns
their state updates.

The primary store has one stable canonical location below
`com.local.EVENexusSimple/ApplicationData`, independent of whether the app is
started by Xcode or SwiftPM. Startup copies a legacy `default.store` only when
the canonical store does not yet exist, never deletes the source, creates a
pre-migration backup, and opens an explicit versioned SwiftData schema. The
current V1-to-V2 change is lightweight and adds the Corporation fields. A
one-time protected recovery import can merge newer character, ESI-metadata and
setting rows into an older, more complete store before background work starts.
App-owned `UserDefaults` keys likewise use the stable application domain and
copy missing values from the former executable-name domain once.

The version identifiers and migration-stage list are computed static metadata
rather than stored static SwiftData values. This preserves the exact V1/V2
schema and migration graph while remaining compilable on the Swift 6.1 SDK used
by the `macos-15` GitHub Actions lane. Large SwiftUI refresh fingerprints are
assembled from explicitly typed component arrays for the same compatibility
reason; their ordering, separators and domain values remain unchanged.

The public EVE status-page boundary decodes its `updated_at` timestamp with an
explicit ISO 8601 strategy that accepts both fractional and whole seconds. It
does not rely on Foundation's toolchain-dependent default `.iso8601` behavior;
invalid timestamps still make the response explicitly unavailable through the
existing decoding error.

The normalized CCP User-Agent operator contact is the intentionally public
project address `projekt-st@gmx.de`, not a user setting or authentication
credential. It is compiled into the application and can be overridden by a
development environment variable; the former local `AppSetting` is accepted
only as a hidden migration fallback. Update presentation keeps installed
build, official build and the highest CCP
`afterBuildNumber` schema boundary separate. A candidate exists only when no
catalog is installed or the official build is greater than the active build.
An older metadata response can therefore never trigger a downgrade.

`AssetWarehouse` is a read-only projection over every selected persisted personal
or Corporation asset snapshot. It resolves bounded item/container ancestry,
groups the root location first and the asset owner second, retains inventory flags and snapshot
freshness, and excludes unresolved roots or container cycles from allocatable
stock. Each projected item retains the type IDs of its container ancestry. The
production projection uses SDE category `Ship` to remove both each ship and
every descendant fitted to or stored inside it, while an ordinary hangar
container and its descendants remain eligible. SDE supplies type names. Public ESI universe names supply NPC station
names where available. Asset locations typed `other`, structure-range IDs
historically typed `station`, and structure-range `item` parents absent from the
returned asset IDs become Player Structure roots and remain allocatable. The
last case matters because ESI may use `item` both for an actual container and
for a structure-range root: a matching returned item ID stays a container,
while only the unmatched high parent becomes a structure candidate. Character
synchronization resolves candidate names and type IDs through the ACL-protected
structure-detail route and persists successful values in the immutable asset
snapshot. Missing scope, forbidden docking ACL and stale structure details
produce a partial source state but never remove the structure's assets;
unresolved names remain explicit IDs. The structure-detail endpoint sets
`ESIEndpoint.rememberedFailureDuration` (24 h): `ESIClient` remembers a 403
or 404 per character and URL in memory and in the durable store
(`esi_failures`, schema v2) and answers it locally until it expires, so a sync
does not repeat the same 4xx against CCP's error budget. A success clears the
marker; the explicit structure search passes `revalidatingRememberedFailure`
and always asks ESI. Character disconnect forgets the markers.
`ESIEndpoint.sharesResponsesAcrossCharacters` (structure details and structure
order books) additionally stores a fresh authenticated response under
`shared|url` in memory and durably; any character's request returns it until
`Expires`, before the per-character remembered-failure check. Snapshot-change
page removal also drops the shared pages.

The projection builds one item index and resolves each root once. Target
composition caches the latest projection by persisted snapshot identity so
Assets and Planner reuse it instead of decoding and rebuilding on every SwiftUI
render. SDE type names and category/group classifications are joined in chunks
of at most 500 IDs rather than one SQLite query per asset type. The shared All
items and Warehouse presentation additionally aggregates each
location/owner/type/inventory-flag row and organizes the result off the main
actor. The remembered presentation choice is either one alphabetical section,
SDE group sections, or SDE category sections exposed as main groups; unresolved
classifications remain in an explicit `Unclassified` section. Lazy grids render
only expanded owners. The name-resolution identity contains visible and target
type IDs but not target quantities or timestamps, so editing an existing
minimum does not restart the asset-name and location-name joins.

`StoredStockTarget` is an owner-entered minimum per type for the production
warehouse. The **All items** projection remains factual and covers every known
location. The **Warehouse** projection filters it to exact production-facility
IDs selected in Profile for the configured manufacturing categories, reaction
system, invention, copying and ME/TE research. Activities assigned to the same
station or Player Structure are merged, while configured but unused structures
and Main-Hub market inventory are excluded. A missing exact ESI location ID
remains visibly unresolved; the projection never infers a facility from a
solar-system name. It also removes SDE category `Ship`. A visible Warehouse row commits its local
minimum draft only on Return or focus loss; zero removes the target. The manual
add control queries published active-SDE item names only after three characters
and persists the selected type ID and exact name, never an unverified free-text
alias. Raw ESI inventory flags remain preserved and are displayed beneath a
readable storage-position label. One shared persisted switch controls whether
Corporation snapshots contribute to All items, Warehouse and Planner stock.
Corporation synchronization first verifies
`esi-characters.read_corporation_roles.v1` and the `Director` role, then pages
`/corporations/{corporation_id}/assets` with
`esi-assets.read_corporation_assets.v1`; division names come from the separately
scoped divisions endpoint. Multiple acting Directors for one Corporation are
deduplicated before quantities are projected. Missing scopes, missing Director
role and endpoint failures retain forbidden or unavailable source state and are
never converted to an empty hangar. Industry derives
`allocatable = max(factual - target, 0)`, then subtracts active plan
reservations. A target shortfall is visible but never becomes negative stock.
All current manufacturing and reaction graph steps consume this one projection;
the shared pool does not claim that assets were transported between locations.
Concrete copying, research and invention planning now uses these established
source contracts through the additive consolidation adapter. It never executes in-game jobs.

`BlueprintPortfolio` is a read-only target composition over every persisted
personal blueprint snapshot. It retains owner identity, source state and
snapshot provenance while keeping the ESI distinction between an original
(`quantity = -1`) and a copy (`quantity = -2`). The Blueprint boundary joins a
selected instance with its active SDE definition. Market supplies a
provenance-bearing current adjusted-price snapshot, while Industry supplies
the separately configured ME and TE research systems, facilities, job-cost
multipliers, taxes and surcharges. `BlueprintResearchCostCalculator` owns the
ten official level multipliers and returns separate step and cumulative ME/TE
costs. SwiftUI only presents that quote.

The displayed BPO value is deliberately named a replacement estimate: current
SDE base price plus current-cost research to the instance's present ME/TE.
It does not claim historical spend or contract-market value. BPCs are not
researchable. A missing adjusted price, facility or SDE reference prevents an
invented total. Blueprints with extra SDE research materials retain a blocking
warning and omit a replacement total until their level-scaling rule has
separate verified evidence.

Planner continuity and the Production Overview are target-composition
persistence.
`StoredPlannerDraft` retains the latest production and manual-stock text without
turning either into a calculated fact. A successful calculation replaces the
single active `StoredPlan`; reopening the Planner restores that immutable
`IndustryPlanSnapshot`. Every required material freezes its SDE category,
group, production eligibility, source preference and Main Hub provenance. Raw
materials permit buy or warehouse; eligible manufacturing and reaction
intermediates additionally permit produce and default to it. A bought or
warehouse-supplied intermediate becomes a replacement-value leaf and its own
production branch, descendant material demand and installation job are omitted.
Changing an individual source preference immediately requests the same normal
Planner recalculation used by the bulk recommendation command, so the visible
snapshot never intentionally mixes the old graph with the new preference. A warehouse shortfall
creates a purchase only for the uncovered quantity. Every producible component
and reaction intermediate also freezes a make-or-buy analysis for the complete
required quantity: exact Main Hub depth and inbound logistics for buying versus
the batch-rounded direct inputs, installation and inbound logistics for building.
`MakeOrBuyRecommendationApplication` maps only available recommendations onto a
new preference set. UI composition then requests a normal Planner recalculation;
the resulting immutable snapshot, rather than the comparison preview, owns the
final costs, production jobs and Main Hub shopping list. Raw-material choices
and unavailable recommendations are preserved. `IndustryJobCost` freezes the
displayable job identity, runs, output quantity, ME/TE, top-level marker,
facility and installation cost so the UI does not reconstruct a build list from
market or SDE data.

One Planner click is orchestrated by `PlannerCalculationPipeline` in the core
(`PlannerAutomation.swift`): first without stock when stock is used, then with
it; per run a Blueprint basis and a calculation, a control pass when the
calculated build steps differ from the Blueprint tree, and at most two
follow-up passes for missing Blueprint runs. `PlannerPassDecisions` holds the
decisions between the passes. The Blueprint basis (owned sources, costs, BPC
valuation, handed-over Blueprints) and the runtime calculation stay in the app
and are injected as steps. `RuntimeState.calculate` returns its plan; only the
finished plan of a click becomes the visible `RuntimeState.plan`. A
`PlannerClickDataCache` per click loads every market, price, index, volume,
contract and Blueprint/formula market once and starts them together; trees and
calculations of the click read the same data, and a failed or incomplete load
is asked for again by the next pass. Calls without a click session load their
data themselves as before.

`IndustryPlanner.prepare` also warms immutable names and classifications for
the bounded graph through catalog batch contracts. Logistics resolves names
and packaged volumes per cargo batch instead of once per line. A recursive
reference plan may hand matching make-or-buy analyses to its immediately
following selected scenario only when SDE build, Industry rule version and
Main-Hub market snapshot identity still match; each reused row must also match
the exact required quantity. A different market identity or quantity performs
the normal comparison again. These are query- and duplicate-work reductions;
they do not alter order-depth selection, costs, fees, logistics rules or
rounding.

Compressed-ore procurement is projected before inbound courier splitting.
Covered direct-mineral quantities are removed first; the selected compressed
ore and every remaining Main-Hub purchase then form one factual cargo manifest
for the configured Main-Hub-to-Home-Hub route. The refining structure remains
the operational facility and does not create a separate long-haul destination.
Every concrete ore output freezes its SDE type name, produced quantity,
plan-used quantity and planned warehouse surplus. Surplus does not mutate the
Assets snapshot and is not a cost credit; the full ore, transport and refining
cost stays on the product. This keeps the Assets-to-Industry handoff immutable
while making planned future inventory explicit.
Each facility profile may assign no refining implant or one official
`Reprocessing RX-801`, `RX-802` or `RX-804` selection per character. Yield
ranking and the frozen proposal apply the selected 1%, 2% or 4% multiplier
after facility and skill yield. The optional persisted mapping keeps legacy
profiles decodable as no implant. This mapping is a facility-scoped planning
assumption, not a synchronized claim about the character's currently active
clone; Character supplies skill evidence while Industry owns the hypothetical
implant scenario.

`ProductionBasis.tradingLocations` is the authoritative procurement-location
configuration. Every entry freezes a `ProcurementLocation` plus its own trader
and `MarketTaxConfiguration`. `mainTradingLocationID` is restricted to Jita,
Amarr, Dodixie, Rens or Hek; it supplies Planner market depth and is synchronized
into `LogisticsConfiguration.homeTradeHub` for the historical logistics contract.
`homeTradingLocationID` is independent and may name any configured NPC station
or ACL-visible Player Structure without changing the Planner price source.
Additional stations come from public ESI search; Player Structures use the
selected character's authenticated ESI search and detail scopes. Legacy profiles
migrate the old field named `homeTradingLocationID` into the new Main Hub and
leave the new Home Hub unconfigured. Production structures are not injected as
Trading Location choices. Selecting an authenticated ESI Player Structure whose
name matches a saved legacy Trading Location upgrades that entry in place. Its
stable configuration ID, Home-Hub role, trader and fee evidence are retained.

Accounting, Broker Relations and unmodified standings remain sourced from the
trader character. Each fee calculation also freezes its Trading Location. NPC
station refresh resolves the owner corporation and faction through ESI before
calculating the broker fee. A Player Structure's owner-defined broker fee is not
exposed by ESI and therefore remains unavailable rather than becoming zero.
The catalog exposes only an actually imported `packaged_volume`; it never
coalesces a missing value with assembled SDE `volume`. For the bounded set of
graph-relevant types, `UniverseTypeVolumeService` takes that SDE value first
(owner decision 2026-10-23) and requests public `/universe/types/{type_id}/`
records only for types without one. It freezes the result as one sourced
snapshot (`CCP SDE`, `ESI universe types` or both) and composes it with the
static catalog before Industry calculates logistics. SwiftUI never performs
type-volume joins or ESI requests.
`EVEShoppingList` derives the deterministic, sorted set of purchase rows solely
from material requirements whose frozen `toBuy` quantity is positive. It
retains the exact quantity and the matching market quote for presentation;
incomplete quote depth remains unavailable and prevents a factual purchase
total. `EVEMultibuyExport` consumes this same projection, so the expanded Market
details and clipboard payload cannot select different items. Each plan has one
Main Hub purchase group. The export emits one plain
`ItemName Quantity` line per type, without prices or presentation labels; the
app copies the payload only after the user presses its Multibuy export button.
The Main Hub row is a full-width disclosure. Its expanded table shows every
item, quantity, complete weighted unit price, line total and market coverage;
the export button remains a separate action.
`EVEMultibuyExport.make(items:)` is the single line formatter. The Planner
purchase-location hint (`MaterialPurchaseLocationHints`) joins shopping lines
with the already prepared mineral and moon-material recommendations and groups
one Multibuy export per recommended location. It never alters plan costs or
starts network work. `PlannerPurchaseLocationHintPanel` sorts it through the
shared `SortableTableHeader`.
The same formatter also creates a separate replenishment payload from positive
`fromStock` quantities. The Planner displays those warehouse-consumption lines
with quantity, weighted Main Hub unit price and replacement value; they do not alter
the immediate purchase list or add a second cost.
The planner archive of the Production Overview holds the rows the Planner's
explicit **Record production** created until 04.12.2026 (removed in
PRODUKTIONSUEBERSICHT_ESI_PLAN P6; `PlannerPersistenceController.recordProductionOverview`
stays for the archive and tests): one `StoredProductionOverviewRow` per
requested product, retaining the complete original plan as the row's source
snapshot. The row stores the spreadsheet
inputs and provenance needed for the `EVE-indu- Delve.xlsx`
`Produktionsübersicht`: date, product, runs, ME/TE, system, units, source costs,
sale price and sold units. `ProductionOverviewCalculation` owns the derived
production cost, total sale value, cost per unit, 10% minimum sale price,
projected profit, margin and real profit. Unknown source costs remain `nil`;
they never become zero.

`SaleScenarioResult` also freezes optional sales-tax and broker-fee rates plus
whether a broker fee is applicable. `ProductionOverviewProjector` therefore
keeps a known tax rate when a restricted capital has no legal Highsec Main-Hub
quote, while marking the broker fee as not applicable rather than inventing a
zero fee. The minimum price and profit omit that non-applicable fee but still
deduct known sales tax. A missing rate for an otherwise applicable listed sale
remains unavailable and blocks net profitability. Legacy snapshots may recover
tax only from their own evidenced Home/Coalition sale amounts; current Profile
state is never injected into historical rows.

The recent five-row preview and complete overview both use the same editable
`ProductionOverviewGrid` and `StoredProductionOverviewRow`. BPO/BPC cost, sale
price and sold quantity are direct text fields in both views. The sold control
also provides a quick not-sold/full-sale toggle without removing partial-sale
quantities. Every accepted edit saves through the surrounding SwiftData
composition; failed saves roll back rather than leaving an unsaved value
visible.

The planner freezes `IndustryCostBreakdown`: full source-aware material replacement,
manual top-level BPC/BPO cost, system-index cost, Facility Tax, SCC surcharge,
Alpha surcharge, installation total and inbound logistics. Procurement
logistics transports purchased quantities and make-or-buy direct inputs from
the Main Hub to their configured Home-Hub production facility and uses
the higher of public-ESI packaged-volume charge or 0.5% replacement collateral, rounded up to 1
million ISK for every generated contract. A matching hub/production location
creates no leg. Main-Hub sale scenarios add a separate finished-product route
from the Home Hub back to the Main Hub; Home-Hub sale scenarios freeze that
return route as zero. The comparison uses exact ESI location identity before
tariff validation, so identical Main and Home locations remove both directions
without requiring a transport rate. A route above the configured limit is split deterministically
into whole-item contracts; only a single packaged item above the limit is
blocking.
Missing tariff, volume, collateral, or a valid contract limit makes the total
unavailable. The default is 350,000 m³; a provider-confirmed exception is an
explicit Profile input for indivisible oversized items. Sale
scenarios separately freeze location-bound gross revenue, Sales Tax, Broker
Fee, net revenue, finished-product logistics, scenario total cost, profit,
margin and ROI. Home-Hub market or fee failure leaves only those Home-Hub
scenarios unavailable and preserves the Main-Hub plan.

`IndustryPlanSnapshot.targetMarket` (`PlannerTargetMarket`) is an optional
decision label. It is absent in legacy snapshots and never feeds a
calculation. `PlannerTargetMarketSuggestion` picks the market of the highest
finite, non-pending sale scenario. The Planner keeps the draft choice in the
`AppSetting` key `planner.target-market.draft.v1`. It labels newly saved plans
with it and re-encodes the active plan when the choice changes; the
Production Overview reads the label from each row's snapshot copy. No
SwiftData schema change is involved.

The manual alliance sale (`PlannerAllianceSaleInput` →
`PlannerAllianceSaleCalculator` → optional
`IndustryPlanSnapshot.allianceSale`) is computed from the frozen plan and
never changes the nine market scenarios. Its cost is
`totalProductionCost` plus the existing outbound logistics of the chosen
delivery hub's listed-sale scenario. Revenue covers only accepted units, the fee
defaults to an explicit 0 % assumption, and multi-product plans, missing price,
cost or route stay unavailable. `PlannerTargetMarket.allianceMarket` extends the
target-market label. The suggestion considers a complete, non-provisional
alliance result and loses ties to market scenarios.

`IndustryCostBreakdown.total` is the only current-plan total constructor:
material replacement + entered BPC/BPO allocation + complete Installation +
logistics. `Installation` is itself the sum of system-index cost, Facility Tax,
SCC surcharge and Alpha surcharge, so none of those detail lines is added a
second time. `effectiveLogisticsCost` is zero only when logistics was disabled;
an enabled but incomplete logistics calculation keeps the total unavailable.
The recorded total exposes a recomputation consistency check. Sales Tax and
Broker Fee reduce their sale scenario's revenue and are not production-cost
components.

Material valuation follows the selected production graph without double
counting. Industry quotes the complete requirement of every non-produced input
once against Jita sell depth and uses those values for material and total
production cost. The informational warehouse-consumption countervalue is the
actual stock allocation multiplied by the same quote's weighted unit price; it
is already contained in material replacement and is not added again.
Operational purchase and stock quotes remain only as backward-compatible
snapshot detail. Missing full-requirement depth keeps both the affected
aggregate and warehouse countervalue unavailable instead of valuing owned
stock at zero. This is a current replacement-value estimate, not historical
acquisition cost.

When recording a multi-product plan, the compact legacy Production Overview
allocates aggregate installation, Blueprint and logistics cost in proportion
to known material cost, or equally when no positive material cost exists. The
active/saved `IndustryPlanSnapshot` retains the authoritative complete
breakdown. Blueprint cost, sale price per unit and sold units remain editable
business inputs. `PlannerPersistenceController` owns SwiftData commands;
SwiftUI presents the draft and active plan in the Planner and the full table
in the planner archive.

Recursive reconstruction remains session-only until the user deliberately
publishes it. Its Production Overview preview is built from the same immutable
row drafts used by the persistence command. Publishing stores one row per
imported finished product and one shared route-adjusted snapshot after a
confirmation dialog. Main→Home freezes Home-Hub listed-sale prices and fees;
Main→Home→Main freezes Main-Hub listed-sale prices and adds the finished-product
return leg to logistics before allocation. The provenance timestamp identifies
the current-market reconstruction; it is never labelled as historical actual
cost. A failed SwiftData save rolls back the whole row batch.

The production basis is a target-owned `ProductionBasis` snapshot. SDE category
and group queries classify products into Capital, Medium, Large, Small,
Modules & Components, or Structures & Fuel. Industry owns deterministic
facility selection and records the selected structure on plan nodes and job
costs. SwiftUI only edits the accepted configuration and displays the resulting
selection. See `PRODUCTION_BASIS.md`.

Manufacturing systems are a list with stable IDs. Every configured structure
or station references one configured activity-system ID, so facilities in
different systems can coexist in one production basis. Reaction, invention,
blueprint copying, material research and time research retain separate system
configurations. A public ESI universe index supplies system names and IDs. Its
initial `/universe/names` batches use a bounded concurrency of four, and all
concurrent searches share the same in-flight index build so that a cancelled
debounced query cannot restart the complete fetch.
Public system, constellation and region details supply the saved region and
security band; the UI never offers `Unknown` as a selectable space type.
SwiftUI submits a debounced search command only after three characters and
never owns transport logic.

The same Profile composition refreshes the public `/industry/systems` snapshot
and displays every returned activity index beneath each selected system.
Manufacturing-system labels are persisted user annotations and are deliberately
excluded from facility-selection rules. The automatic production matrix shows
the system resolved through the selected facility assignment.

Catalog adapter 5 also stores the SDE market browser tree (`marketGroups.jsonl`,
mapped by `EVEStaticDataKit` into `StaticMarketGroupSnapshot`) in the
`market_groups` table, indexed by parent and joined through
`item_types.market_group_id`. `SQLiteStaticCatalog` exposes it through
`MarketGroupCatalogQuerying`.
- `marketGroups()` returns the tree.
- `tradeItems(inMarketGroupSubtree:)` returns the published types of a
  subtree, using a recursive CTE with `UNION`, so a malformed cycle cannot
  loop.
- Both queries check that the table exists. An older adapter file returns
  `requiresSDEReimport` instead of failing or presenting an empty tree as fact.

Catalog adapter 6 adds:
- the `type_dogma` table: the dogma attribute list of every Structure (65)
  and Structure Module (66) type, kept in the SDE's own `dogmaAttributes`
  shape;
- the `idx_product_blueprint` and `idx_skill_blueprint` indexes on
  `(blueprint_type_id, activity)`.

Catalog adapter 7 adds the `item_type_localized_names` table (German client
names from `name.de`, keyed by type and language, indexed case-insensitively
by name). `resolveItemTypeNames(_:)` matches exact English names first, then
German ones; several matches are `ambiguous`, and a catalog without the table
reports `localizedNamesUnavailable` instead of `unknown`.

`Trade/StockSaleComparison.swift` holds the stock sale comparison
([LAGERVERKAUF_PLAN.md](Documentation/LAGERVERKAUF_PLAN.md)): the paste
parser, the stored entry list, `StockSaleProductionCostProjector` (the Hub
opportunity cost chain with an empty warehouse for one quantity), the pure
`StockSaleComparisonCalculator` and `StockSaleRowSorter`. The SwiftUI view
reads hub prices, fees and scans from `RuntimeState` and shares the Hub
opportunity cost inputs through `OpportunityCostInputs`.

`Doctrine/` holds the doctrine stock
([DOKTRIN_BEDARF_PLAN.md](Documentation/DOKTRIN_BEDARF_PLAN.md)):
`DoctrineWiki.swift` parses DokuWiki raw markup (headings with the wiki's
`useslash` anchors, code blocks, links, `/* */` comments), index pages and
EFT fits; `DoctrineLibrary.swift` builds the stored library (doctrines, all
fits, import issues) and the per-doctrine targets; `DoctrineStock.swift`
aggregates the required quantity per type and computes reach, shortfall and
the build-or-import recommendation with its sorter; `DoctrineWikiImport.swift`
runs the read with an injected fetch and SDE name resolution. The app's
`DoctrineWikiSession` keeps the wiki sign-in in its own persistent
`WKWebsiteDataStore` and sends those cookies only to the wiki host;
`DoctrineAllumis.swift` adds Allumis (Brave Doctrine Market Management) as
second source: it parses the JSON doctrine table, builds the stored snapshot
(fits with the supply officer's target, item statistics, issues), runs the
import with an injected fetch, pairs Allumis fits one-to-one with wiki fits
(`DoctrineAllumisMerger`, whose merged library adds the group “Only at
Allumis”) and aggregates the Allumis figures per type. The app's
`DoctrineAllumisSession` keeps the Allumis sign-in in a persistent
`WKWebsiteDataStore` of its own and sends those cookies only to the Allumis API
host. `DoctrineStockView` combines the merged library with the Home Hub scan
(`StockSaleProductionCostProjector`), the Main → Home trade row
(`TradeCalculator`), the Home Hub stock history and the regional ESI history,
all read through `RuntimeState`.

`manufacturingDefinitions()` and `reactionDefinitions()` load all complete
definitions with three set-based queries. A product offered by more than one
qualifying blueprint keeps the per-product `productionDefinition` selection.
The result is held per activity for the active catalog file and replaced when
that file changes.

The routes page under Trade (`TradeView`) is pure
presentation. It reads hub market summaries, demand snapshots, fees and
resolved transport legs through `RuntimeState` (`tradeMarketState`,
`marketStockOverview`, `tradeHubFees`, `tradeTransportBases`, and the catalog
pass-throughs `tradeMarketGroups` / `tradeItems`). Hub-exact traded volume,
stock and net change come from the market stock history (below); the demand
ledger now serves only the Hub opportunities.

Tile formation, the Diff % indicator and sorting are tested core types in
`TradeTiles.swift`:
- `TradeTileBuilder`
- `TradeDifferenceIndicator`
- `TradeRowSorter`

Market summaries stay in memory. The view's refresh starts the shared Hub
opportunity scan instead of a second loader.

The trade logbook is a sidecar SQLite file
(`dataRoot/trade/trade-logbook.sqlite`) owned by the `TradeLogbookStore`
actor. It follows the `PublicContractStore` pattern: detached open, WAL and
foreign keys, schema migrations via `PRAGMA user_version`. A newer version is
refused untouched.
- `TradeLogbookEntry` freezes rates and computes cost, planned and realized
  profit, open quantity and the price reminder. `nil` means unknown.
- `TradeLogbookSorter` sorts typed.
- Schema 2 adds `wallet_transactions`, `wallet_journal` and
  `wallet_sync_status`, keyed by character and ESI ID.
  - `RuntimeState.syncCharacter` hands every personal wallet snapshot to
    `TradeLogbookStore.recordWallet`, which is idempotent and records the
    status even without data.
  - A wallet failure never fails the character sync.
- Schema 3 adds `wallet_orders`, the wallet links and value sources on
  purchases and sales, and `trade_settings`, which holds the import start.
  - `TradeWalletReconciler` is pure: imports, FIFO assignment, journal tax,
    own-order detection and manual assignment.
  - `RuntimeState.reconcileTradeLogbook(manufacturingTypeIDs:)` feeds it. Only
    callers with SwiftData access to the active Planner plans run it
    (`CharacterBatchSynchronizer`, `TradeLogbookView`), so manufacturing
    purchases are never imported as trade by mistake.
- Schema 4 adds the journal party IDs and `wallet_contract_items`
  (production sale receipts).
- Schema 5 (PRODUKTIONSUEBERSICHT_ESI_PLAN D1) adds new tables only:
  `production_job_settings` (manual usage, planned price, logistics and
  alliance fee per ESI job), `production_job_sales` (assignments, never
  changed once stored) and `production_sale_exclusions`, plus the setting
  `production-overview-start`. The shared FIFO with the logbook therefore
  writes in one file: `applyReconciliation` stores changed logbook entries
  and new production sales in one transaction and rolls back when an entry
  or sale is invalid, an automatic sale uses an excluded booking, or
  logbook, production and the SwiftData archive receipts
  (`ProductionSaleArchiveUsage`, handed in by the caller) together use more
  units of a market transaction or contract than it has. Transfers carry no
  units and are only checked for existence. Not used by the app yet (P4–P5).
- Schema 6 adds `production_job_sales.contract_fee_unknown` (contract with a
  combined deposit and sales tax booking); the column is only added when
  missing.
- Schema 7 (SELL_ORDER_ZUORDNUNG_PLAN D) adds
  `production_job_settings.usage_origin`: `NULL` for a manual usage (every
  row stored before), `'sell-order'` for a usage set from an open sell order
  (`ProductionJobUsageOrigin`). `setProductionJobUsage` always writes a
  manual usage and clears the origin with the usage;
  `applyReconciliation(…, orderUsages:)` upserts order usages in the same
  transaction only where `usage IS NULL`. Added only when missing. Written
  by `reconcileTradeLogbook` from `TradeReconciliationResult.orderUsages`.
- Shared FIFO (PRODUKTIONSUEBERSICHT_ESI_PLAN C5, pure core):
  `TradeWalletReconciler.reconcile` takes `production:
  ProductionSaleReconciliationInput` (default `.none`, which keeps the
  logbook matching unchanged; `.unavailable` imports purchases and skips the
  sale pass). The purchase pass is unchanged. With
  `production.openSellOrders` (SELL_ORDER_ZUORDNUNG_PLAN C2) an
  `OpenSellOrderAllocation` runs between the passes on the stand before this
  run; rows without a stored usage and the suggestion „Nicht festgelegt“
  (`ProductionSaleInflow.acceptsOrderUsage`) that take order units sell at
  the order's hub for the sale pass and come back as
  `TradeReconciliationResult.orderUsages`. Without orders the result is
  unchanged. Candidates of both use the shared `TradeInflowCandidate`
  order. The sale pass offers every
  market sale to open logbook entries (from the logbook import start) and
  delivered `ProductionSaleInflow` rows (from the production start, usage
  „Verkauf in“ a hub of the sale location) ordered by inflow date, logbook
  before production, then ID; the broker fee of a production sale is frozen
  from the hub rate. Excluded bookings take part in no automatic assignment.
  `ProductionSaleReconciliation.journalPass` then gives single-type contracts
  to alliance rows with their fee share (`contractFees`: negative
  `contract_brokers_fee` and `contract_sales_tax` with the exact contract ID;
  `contract_deposit_sales_tax` makes the fee unknown) and lists contracts
  without one type and transfers of other characters.
  `ProductionSaleAssigner` builds manual assignments. Stored assignments are
  input and never change. `ProductionSaleDetector` shares the single-type
  rule (`contractContent`), skips journal units the overview took
  (`journalAssigned`) and reports the archive's journal units
  (`walletJournalSaleQuantities`).
- Data flow of the production overview from ESI jobs: the character sync
  resolves job facilities and systems (`MarketOrderLocationService`) and
  stores every job in `industry-job-history.sqlite` (schema 7); the shared
  valuation chain (`ProductionJobDataRefresh`) freezes valuations and blueprint
  copy costs of delivered jobs there and values running ones in memory; the
  wallet hand-over stores transactions, journal and contract items in
  `trade-logbook.sqlite` (schema 7); every matching run
  (`reconcileTradeLogbook(inputs:)`) builds `ProductionSaleInflow`s from the
  job history and the stored usages, gets the stored open orders of the
  characters (`TradeReconciliationInputs.openOrders` from
  `StoredOpenOrders`, the decoder the market orders view uses too), runs the
  shared FIFO and writes logbook entries, production sales and usages from
  orders through `applyReconciliation`; the hub map of the matching is
  `RuntimeState.reconciliationHubLocations()`;
  `loadProductionJobOverview` combines job history, valuations, settings and
  sales into `ProductionJobOverview.rows` for the view. Before the rows it
  runs `OpenSellOrderAllocation` over the open orders of the context, the
  logbook entries and the inflows (same hub map as the matching) and passes
  `listingsByJob` as `input.listings` (`nil` without usable order data); it
  publishes the allocation, `CharacterMarketOrderProfit` per order and the
  order state of every character (SELL_ORDER_ZUORDNUNG_PLAN O4).
  `ProductionJobDataRefresh.refreshOverviewWithMatching` is the whole
  refresh (context, matching, rows, valuation chain) for the overview and
  the market orders. `MarketOrdersView` runs it on open and after every
  sync (its `task(id:)` stamp) and attaches
  `productionOpenSellOrderProfits` to the sell rows with
  `CharacterMarketOrderOverview.withProfits(_:)`; the sell table adds four
  sortable columns from `CharacterMarketOrderComparator` (O5).
- Data flow of the open sell order allocation (SELL_ORDER_ZUORDNUNG_PLAN):
  the character sync stores the open orders per character in SwiftData
  (`AppSettingKey.openOrders`, unchanged) → `StoredOpenOrders` decodes them
  with their state into `TradeReconciliationInputs.openOrders` → every
  matching run allocates them (`OpenSellOrderAllocation`, pure, shared
  `TradeInflowCandidate` order) before its sale pass and stores usages from
  orders (trade logbook schema 7) with its sales in one transaction →
  `loadProductionJobOverview` allocates them again on the stored state and
  feeds `input.listings` (row: `listedUnits`, `listedNet`, projected profit
  at order prices) and publishes the allocation, the profit per order and
  the order states → `ProductionJobOverviewView` („Gelistet“, tooltips,
  „aus Order“) and `MarketOrdersView` (four sell columns, summary). Nothing
  of the allocation itself is stored.
- `ProductionBookView` receives the window’s selected `ProductionBookMode` and
  presents `ProductionJobOverviewView`, `ProductionPlannerArchiveView` or
  `ProductionStatisticsView`. The previous `production-book.mode` preference
  initializes the window with ESI jobs or the planner archive. ESI jobs are the
  default. The sale receipts toolbar button lives only in the archive and opens the
  consolidation sheet of `ContentView` through a callback.
  `ProductionJobOverviewView` filters and sorts the runtime rows once per
  change (core comparator, default date descending) and renders a custom
  grid with `SortableTableHeader`, one `ProductionJobOverviewRowView` per
  row and `ClickToEditNumberField` cells. Popovers handle sales and manual
  assignment. Bulk usage uses the generic `CheckboxRangeSelection`
  (`TradeLogbookSelection` is an alias) and only visible rows
  (`ProductionJobOverviewBulk`).
- Runtime of the production overview (P4): `RuntimeState.reconcileTradeLogbook(inputs:)`
  takes a `TradeReconciliationInputs` bundle from SwiftData (active plan
  materials, archive receipt units for market and journal), builds
  `ProductionSaleInflow.inflows` from the job history and writes through
  `applyReconciliation`; an unreadable job history gives `.unavailable`
  (purchases only, `productionSalesPassIssue`). The old signature stays as a
  wrapper. `loadProductionJobOverview(context:)` collects places, fees,
  planned prices (session hub scan, otherwise the latest market stock
  point), logistics (`ProductionJobLogisticsEstimator`) and ME presets and
  computes the rows off the main thread. Setters for usage, suggestion,
  planned price, logistics, alliance fee, manual assignment, release,
  exclusion and start date store through the logbook file, match again and
  reload. Valuation and blueprint copy costs are split into compute and
  store (`computeProductionJobValuations`, `computeBlueprintCopyCosts`):
  delivered jobs are frozen, jobs not delivered yet are valued in memory per
  UTC day (`valueRunningProductionJobs`), delivered invention jobs get their
  input value (`valueProductionInventionJobs`). `ProductionJobDataRefresh`
  (taken out of `ProductionStatisticsView.load()`) runs the shared chain for
  statistics and overview. `productionSaleWalletData()` hands the overview's
  market and journal units to the sale receipts.
- `RuntimeState` opens the store lazily (`loadTradeLogbook`) and publishes
  the entries.
- `TradeLogbookView` and the Trade row action write through
  `saveTradeLogbookEntry`.

Market orders (owner request 30.11.2026, PRODUCT.md section
„Marktaufträge“):
- `CharacterSyncService` resolves the place of every open order through
  `MarketOrderLocationService` (NPC stations, docking-access structures,
  system names) and stores it with the ESI `volume_total` on
  `ESICharacterOrderDTO` (`location_name`, `solar_system_id`,
  `solar_system_name`; all optional, older snapshots decode with `nil`). An
  unresolved place only adds a diagnostic; the order state is unchanged.
- `CharacterMarketOrderOverview` (pure core) builds the rows and the
  per-character states from the stored `net-worth.open-orders.<id>` settings;
  `CharacterMarketOrderComparator` sorts typed with a stable
  character/order-ID tie-breaker.
- `MarketOrdersView` (under Trade) only reads stored
  snapshots; its refresh runs `CharacterBatchSynchronizer`. It shows the
  overview's `sellRows` and `buyRows` in two tables with their own sort
  state; `MarketOrderTableLayout.sellShare` splits the height.

Production statistics (owner order 28.11.2026, PRODUCT.md section
„Produktionsstatistik“):
- **Storage:** `IndustryJobHistoryStore` is a sidecar SQLite actor at
  `dataRoot/industry/industry-job-history.sqlite` (schema 7, `PRAGMA
  user_version`, newer versions refused untouched; schema 2 adds `cost`,
  `blueprint_id` and `job_valuations`, schema 3 the insert-only table
  `job_blueprint_copy_costs`, schema 4 `job_valuations.rule_version`, schema
  5 `own_material_value` and `own_cost_material_count`, schema 6
  `industry_jobs.facility_id`, `material_multiplier(_source)` and the
  `cost_source`/`rule_version` of blueprint copy costs, schema 7
  `industry_jobs.solar_system_id` and `facility_name`; valuations and copy
  costs are only replaced by ones of a newer rule, and a valuation may
  belong to an invention job with `material_efficiency_source = invention`).
  `CharacterSyncService` resolves every job's facility and its system
  through `MarketOrderLocationService` and passes them on
  `ESIIndustryJobDTO` (`facility_name`, `solar_system_id`, both optional in
  stored snapshots). It reuses the
  `TradeLogbookStore` SQLite access and maps its errors. One row per ESI job
  ID; `record` is an idempotent upsert that never deletes, never replaces a
  terminal state (`delivered`, `cancelled`, `reverted`) with a running one,
  never replaces a newer running state with an older observation and never
  replaces `successful_runs`, `completed_date`, `solar_system_id` or
  `facility_name` with `NULL`.
  Only ESI facts are stored.
- **Core:** `ProductionStatistics.result` is pure: delivered jobs only,
  character and period filters, one `ProductionStatisticsRow` per category and
  item, `ProductionStatisticsItems` (`count`, `unknown`, `notApplicable`).
  `ProductionStatisticsOutputTable` holds the SDE output per run of
  manufacturing blueprints and reaction formulas, built at display time from
  `manufacturingDefinitions()` and `reactionDefinitions()`.
  `ProductionStatisticsComparator` sorts typed with missing values last
  ascending and first descending. `ProductionStatisticsPriceTable` (Main Hub
  buy first, ESI average as fallback) gives manufacturing and reaction rows a
  `ProductionStatisticsValue`; the result carries the total of known values.
  The category filter is a set of `ProductionStatisticsCategory`.
  `ProductionJobValuator` values one delivered manufacturing or reaction job
  from SDE materials (`IndustryPlanner.manufacturingMaterialQuantity`,
  structure factor 1) and a `MarketDailyPriceSnapshot` (30-day
  volume-weighted ESI averages, `MarketTypeDailyPrices.volumeWeightedAverage`,
  `TradeHubMarketService.dailyPriceHistory`, same requests and cache as
  `volumeHistory`); `ProductionBlueprintCopyCostValuator` costs a
  manufacturing job's blueprint copy from attributable single-copy public
  contract offers (median price per run, one per contract, × job runs, 0
  without an offer; rule 3, `carriedOver` keeps originals and own-invention
  costs of rule 2);
  rows sum job costs, material values, blueprint copy costs and gross profits
  as `ProductionStatisticsAmount`. `ProductionOwnCostResolver` derives own
  unit costs of self-produced materials from the frozen valuations, job costs
  and blueprint copy costs of the own jobs of the 30 days before a start
  (`.waiting` while a source is not valued yet); the valuator also freezes the
  material value at own costs, and rows show a chain gross profit next to the
  market gross profit. `ProductionStatisticsSalePrices` (built from the
  trade logbook's wallet transactions, journal and contract items) overrides
  the frozen product price with the own sale price of the 60 days after
  completion at display time.
- **Runtime:** `RuntimeState.syncCharacter` and `connectCharacter` hand every
  job snapshot to `recordIndustryJobHistory`; a failure never fails the sync.
  `loadProductionStatistics` first takes over the stored
  `dashboard.industry-jobs.*` snapshots (idempotent), then loads records,
  output table and names. `loadProductionStatisticsPrices` reads the Main Hub
  stock overview as a short-lived consumer and the ESI reference prices
  (`JitaMarketService.adjustedPriceSnapshot`). `valueProductionStatisticsJobs`
  values the open jobs in the Main Hub's region with the blueprint ME from the
  character blueprint snapshots (for a used-up copy the ME of its earlier
  valuation, `ProductionJobValuator.blueprintMaterialEfficiency`; else
  `PlannerBuildEfficiencyPreset`) and
  freezes the result, in completion order with the own unit costs of the
  jobs valued before and the material multiplier of the configured structure
  matching the job's facility. `valueProductionStatisticsBlueprintCopies` runs first:
  it freezes originals at once, values copies of self-invented blueprints
  with the existing `inventionCost` estimate (decryptor from the copy's
  ME/TE via `OwnedBPCValuation.decryptorCandidates`) and, for the other
  copies, reads the local contract
  index only (`includedOfferSnapshot`), waiting unless
  `hasCompleteSearchCoverage`.
- **View:** `ProductionStatisticsView` (section `productionStatistics`,
  group Industry) with a native `Table`, `EVEItemText` names and the
  character and period filters.

Market stock history ([MARKTBESTAND_PLAN.md](Documentation/MARKTBESTAND_PLAN.md)):
- **Core:**
  - `MarketStockHistoryCalculator`: pure; builds a `MarketStockPoint` and a
    sorted compact `MarketStockOrderBaseline` from a complete exact-hub
    order book in one pass, and compares two baselines in one merge pass
    (added, partially filled, vanished; unknown beyond 72 h).
  - `MarketStockSchedule`: pure fixed-term decisions (06:00/13:00 local,
    3-hour satisfaction window, single catch-up, downtime and status wait).
- **Storage:** `MarketStockHistoryStore` is a sidecar SQLite actor at
  `dataRoot/market/market-stock-history.sqlite`, following the
  `TradeLogbookStore` pattern with its own reusable prepared statements.
  - Each point, its values, the incrementally maintained UTC daily values,
    the day counters and the new baseline (binary blob) are written in one
    transaction.
  - `compactIfDue` keeps single points 7 days and daily values 90 days.
  - The file is captured by `ConsolidationBackup` like every SQLite file of
    the data folder.
- **Runtime:**
  - `RuntimeState.recordMarketStock` runs after every Main, Home and
    Coalition order book of the joint hub scan, off the main actor, and logs
    `market-stock` to `PerformanceLog`.
  - The term scheduler starts the same joint scan as automatic work.
  - `hubScanAvailableAt` (from `MeasuringESITransport.latestExpiry` over
    catalog-wide order-book pages) blocks every hub scan before `Expires`.
  - Overviews for Trade and the Market stock view are loaded per consumer
    and released when the last one disappears.
- **Views:**
  - `MarketStockItemDetailView`: Swift Charts with
    `MarketStockChartBuilder`, sortable `MarketStockDayRow` table. It is the
    only history view; `.marketStockHistoryHost()` (main window and every
    sheet) presents it through the environment `MarketStockHistoryRouter`,
    and `EVEItemText` / `MarketStockHistoryButton` link every item to it.
  - `MarketStockView`: native `Table` with `MarketStockOverviewComparator`.
- **Background operation:** `BackgroundOperation.swift` holds
  `AppBackgroundDelegate` (keep running, Dock policy, hidden login launch
  until `StartupDataLoad` completes), the `MenuBarExtra` content and the
  `SMAppService.mainApp` settings panel.

`TradeHubMarketService.structureOrderSnapshot(typeIDs:)` accepts `nil` for a
complete structure book. Home and Coalition opportunity scans of player
structures use it, so the shared demand ledger and the stored market summary
cover every listed item.
- `RuntimeState.opportunityAnalysisMarket` hands the analyzer the book
  restricted to product types, so opportunity rows and coverage are unchanged.
- The demand ledger compares orders by ID, so the product history continues
  without a reset.

`EVENexusCore/Trade` holds the pure trade valuation for the Trade
area:
- `TradeModels` defines the routes (`TradeMode`, `TradeRoute`: Main → Home,
  Main → Coalition, Home ↔ Coalition; no station trading since 22.10.2026),
  quote sides, hub fees, transport legs and `TradeRow`.
- `TradeCalculator` turns `MarketOrderTypeSummary` pairs into rows.
- `MarketPriceTick` holds the four-significant-digit order price step.

`TradeRow` also carries the order depth at the displayed prices, taken from
the `bestSellVolume` / `bestBuyVolume` fields of `MarketOrderTypeSummary`. The
calculator owns no I/O and no persistence. Exact courier costs for a
quantity are delegated to `LogisticsCostCalculator`. Jump Freighter legs take
a resolved cost per flight and the usable capacity. That keeps route, DOTLAN
and isotope resolution in `RuntimeState`.

The target-owned catalog adapter reads the dogma of structures, Standup
service modules and rigs from the catalog's `type_dogma` table. A catalog
from adapter 5 or older has no such table and still streams the active SDE
package's `typeDogma` records instead. The adapter publishes
immutable definitions to Industry; SwiftUI cannot edit Manufacturing ME/TE,
Reaction material/time, Science job-cost/time or Reprocessing-yield
modifiers. Each structure owns one physical solar-system location, while
service-module compatibility and enabled activities make it eligible for any
number of matching Manufacturing, Reaction or Science configurations in that
location. Industry ranks the best eligible structure independently for every
activity; the UI does not require a second manual structure assignment. The
selected structure size limits the rig picker and both the SDE slot count and
the owner-specified maximum of three are enforced.
Laboratories enable Invention or Research activities while their job-cost/time
bonuses remain rig-derived. ESI does not reveal the fitted service modules, so
the owner records them explicitly and unresolved legacy/NPC capability remains
`needsReview`.

Authenticated player-structure discovery remains in ESI. The official API does
not enumerate every docking ACL for a character. The service therefore combines
two explicit paths: name search for ACL-visible structures, and automatic
candidate discovery from the character's asset locations, industry facilities,
and current or historical market-order locations. Every candidate is verified
through the ACL-protected structure-detail route and filtered to the configured
system. Asset synchronization additionally resolves the concrete structure
roots already present in the downloaded character inventory and embeds accepted
names and type IDs in that snapshot. Detail requests are bounded to six
concurrent calls. NPC stations, stale IDs and forbidden details remain
distinguishable diagnostics. ESI conditional caches are partitioned by
character identity.
Fresh cached bodies are reused until their server expiry. The in-memory cache
is least-recently-used bounded to 512 entries and 64 MiB, and disconnecting a
character purges only that character's private entries. Behind it,
`ESIResponseDiskCache` (`ESIResponseStoring`, SQLite file
`caches/esi-responses.sqlite`) keeps every cacheable GET representation with
its validators, expiry, page count and provenance across restarts, keyed like
the memory cache (`partition|url`). A memory miss consults it before the
network, so neither a restart nor a memory eviction or trim causes a request
before `Expires`; expired entries remain validators for 304 revalidation.
`ESIClient.persistsDurably` keeps the public catalog-wide regional order book
(no `type_id`) and public contracts in memory only. The store is bounded to
512 MiB (least recently used out, down to 90 %), discards entries of another
compatibility date on open, and replaces a body that no longer decodes from
the network. Character disconnect, snapshot-change page removal and bulk
release also delete the durable copies; memory trims and pressure purges do
not. Store failures disable it for the run without failing a request. The
`caches` folder is excluded from `ConsolidationBackup`. Jita order-book fan-out
is cancellable and limited to six concurrent per-type requests; it does not
create unbounded tasks for a large plan. Each regional type response discards
orders from every station except the exact configured location before it is
retained, reducing peak memory without changing location-bound depth pricing.
The Trade area's regional market history (`/markets/{region_id}/history/`,
one public request per type, at most four concurrent, a 404 remembered for 24
hours) is kept durably by the response cache until `Expires`; the projected
`MarketVolumeHistorySnapshot` per region stays in Runtime memory only.
The app's shared `ESIClient` sends through `MeasuringESITransport`, a purely
observing decorator around `URLSessionESITransport`. It passes every request,
response and error through unchanged, sends nothing itself and never retries;
limits stay with the coordinator described below, which admits a request
before it reaches the transport. Per route family (numeric path
segments as `{id}`, no query) it counts requests, bytes, status classes and
failures. As a passive check of CCP's ESI guidance it also counts:
- requests without `User-Agent` or `X-Compatibility-Date`;
- compatibility dates after the 11:00-UTC rollover date;
- GETs sent again for the same character (decoded from the bearer token's
  `sub`, in memory only) before the previous response's `Expires`, tracked in
  a bounded in-memory table;
- 420/429 responses;
- the lowest reported error and rate-limit budgets.

`PerformanceLog` and `PerformanceStopwatch` (EVENexusCore) write these
summaries, the startup milestones, the planner reference-data duration, the
SDE dogma and definition loads and every Main-Hub scan phase to the unified log
(subsystem `com.local.EVENexusSimple`, category `performance`, level notice).
Messages carry only step names, durations and counts.
Every network miss and POST additionally passes one `ESIRequestCoordinator`
owned by the app's shared `ESIClient`. The coordinator admits at most twelve
transports process-wide (`ESIRequestCoordinator.defaultMaximumConcurrent`,
owner decision 2026-11-04) and at most two requests marked as automatic work;
interactive work is selected before queued standard or automatic work while
FIFO order remains stable inside one priority. Queue cancellation removes the
waiter without consuming a permit. Each individual retry attempt releases its
permit before the existing cancellation-aware backoff, so a sleeping retry
cannot stall unrelated work. Paging order, compatibility and conditional-cache
headers, response provenance, 420/429 mapping, idempotent GET retry and the
non-retrying POST contract remain in the transport layer unchanged.

The coordinator also enforces CCP's ESI limits for every request. Each
response (success or error) is recorded: `X-ESI-Error-Limit-Remain` at or
below 20, or a 420, holds all new requests until `X-ESI-Error-Limit-Reset`
(or `Retry-After`) plus one second. Floating-window buckets are keyed like
CCP's: rate-limit group (learned per route family from `X-Ratelimit-Group`)
and partition (character for authenticated routes, `public` otherwise). A 429
holds that bucket, or the route family when the limiter sent no group, for
`Retry-After` (60 s if absent). When `X-Ratelimit-Remaining` falls to the
larger of ten tokens and a tenth of `X-Ratelimit-Limit`, requests in that
bucket are spaced by window ÷ tokens × 2, the average time to return the two
tokens of a successful request, until a later response reports more tokens.
Waiting happens before a transport permit is taken and is cancellable; a
retried 420/429 relies on these holds instead of its own sleep.

Multi-page reads (`ESIClient.getAllPages` and the catalog-wide regional
order book of `TradeHubMarketService.locationOrderSnapshot`) fetch page 1
first, then pages 2…n through `ESIOrderedLoader`: at most four pages are in
flight or completed but undelivered, and each page is consumed strictly in
page order, so concatenation, `X-Pages` consistency checks and monotonic
progress are unchanged. Every page must share page 1's `Last-Modified`. If a
page belongs to a newer snapshot, the read is repeated once after dropping
only the cached pages of the older snapshot; a second mismatch is
`invalidPagination`. When page 1 expires within five seconds, the read waits
for ESI's refresh and reloads page 1 first. Private item-exchange and auction contract items use
the same loader in contract order; cancellation still returns the recorded
contracts as partial data. The coordinator above remains the global bound.
After a Hub scan only the complete regional order book is released from the
cache; per-type quotes (`type_id`) keep their running cache window.
The Public Contracts indexer keeps its own paced, sequential paging.

Cache release follows ownership boundaries. Persisted Public Contract region
and item pages and the consumed catalog-wide Main-Hub order family discard only
their matching public response bodies. Planner completion trims the shared LRU
working set to 32 MiB only when it is larger. A macOS memory-pressure warning
trims it to 16 MiB and a critical event drops all derived HTTP bodies plus the
decoded opportunity-store copy; atomic files and Runtime last-known-good values
remain available. A later request therefore performs a normal revalidation or
reload rather than observing an invented empty response.
The catalog-wide Main-Hub opportunity scan remains a complete paginated regional
read, but its page bodies are removed from the ESI memory cache after the durable
demand observation and compact best-buy/best-sell projection have succeeded. The
large order-ID demand ledger is loaded only for that observation and released
again after the atomic write. Its V2 persistence stores each exact-hub baseline
as a compact `[order ID, type ID, location ID, side, remaining volume]` row and
still decodes the verbose V1 representation. Observation walks the incoming
orders once, compares and builds the successor baseline together, and checks
cooperative cancellation every 2,048 orders before atomically publishing the
result. Catalog analysis runs outside the main actor and checks cancellation
while walking definitions. The production tree does not
retain or reuse that catalog-wide book: it requests complete depth only for the
types required by the selected tree. Automatic Main-Hub scans are always
enabled at app start (owner decision 2026-10-20); the former persisted consent
keys are no longer read, and a Dashboard pause lasts only for the current run.
Manual refresh remains available. Interactive
Planner calculations cancel scheduled or running automatic Main-Hub and Public
Contracts work, preserve their last complete or resumable state, and restore
their schedules only after the last overlapping calculation finishes. Explicit
manual scans are not cancelled by this automatic-work rule.

`RuntimeState` is a main-actor `@Observable` coordinator. SwiftUI views
read it through `@Environment(RuntimeState.self)` and are invalidated only by
the stored runtime properties their body reads; the Planner keeps its
additional `RuntimeFeatureState` channel. Values derived from runtime state
for identities or row filters (the sorted-key Production-basis identity, the
Loyalty Store offered-type set) are computed once per source change, and an
unobserved cache registers its source read explicitly so dependent views
still follow that source.

Planner input discovery is a separate bounded preparation boundary. One pass
parses the input, resolves each repeated root name once, traverses each shared
production type once, and derives the market-type set, requested products and
self-jumping Capitals together. `RuntimeState` retains at most one such
preparation plus its memoized SDE catalog. Reuse requires an exact match of SDE
build, SDE content hash, input text, compressed-ore option and jump-fuel option.
The prepared request/type mapping is passed into calculation rather than being
parsed and resolved again. Any key change replaces the entry; market, asset,
fee, route and other mutable snapshots remain fresh inputs to every plan and
are not part of this cache.
There is no parallel structure, service-module, facility-tax or rig
implementation in the UI.

Character capability snapshots are optionally persisted with each local
character record. The SDE-backed Science skill list and those freshness-aware
snapshots feed `InventionReadinessMatrix`; unavailable skill sheets remain
unknown. See `INVENTION_SKILL_MATRIX.md`.

The standalone Industry Jobs table is removed from the navigation and build
target. Per-character sourced job snapshots remain part of character
synchronization. Dashboard owns their capacity, activity, ready and upcoming
projections; Net Worth consumes active Manufacturing and Reaction jobs for its
explicitly estimated in-production component. Missing, stale, partial or
forbidden job sources retain their prior source-state semantics and never
become an empty authoritative list.

`DashboardInProgressIndustryProjector.projectJobs` supplies the same per-job
material values to the open-job ranking and the in-production aggregate.
`MaterialPurchaseRecommendationProjector` selects one fresh configured purchase
market per material. `RuntimeState` prepares these recommendations once per
analysis snapshot for Dashboard, the purchase views and the mineral ticker.
`SharedAnalysisRefresh` joins identical in-flight refreshes and serializes changed
contexts; configuration identity and the five-minute reuse window prevent
screen-local duplicate analyses. Dashboard consumes the shared reaction snapshot
with its original runs, market and logistics destination. Navigation passes a
one-use negative-reaction filter without introducing persisted routing state.

Personal wallet balances use the authenticated
`/characters/{character_id}/wallet/` ESI route and the
`esi-wallet.read_character_wallet.v1` scope. `CharacterWalletService` owns the
scope-checked ESI-to-source-state mapping. SwiftData stores the complete
`Sourced<Double>` balance per character, including provenance and diagnostics.
`WalletPortfolioSnapshot` is target composition: it sorts characters and sums
only balances that actually contain a value. A missing or forbidden balance
makes the portfolio partial or unavailable; it is never substituted with zero.
SwiftUI issues refresh commands through `RuntimeState` and does not receive a
token or call ESI directly.

`DashboardWealthProjector` also composes the Net Worth history contract. Each
character contributes sourced wallet, personal assets, open sell orders, the
escrow value actually returned by ESI for open buy orders, own active personal
item/auction contracts and own in-progress personal courier contracts. Asset
and included contract-item reference prices use ESI average price with adjusted
price as an explicit fallback; Blueprint Copies are excluded because their runs
and ME/TE value cannot be derived from these rows. Courier value is explicitly
the contract collateral estimate because ESI does not expose the cargo value.
The reference-price route is public and therefore has no SSO-scope remedy when
ESI omits a type. New history points retain the unresolved SDE type names for a
clickable diagnosis; the value remains unknown rather than becoming zero.
Accessible Corporation asset and wallet snapshots are deduplicated by
Corporation ID before they are added. Assets require Director; wallets require
Accountant or Junior Accountant. Missing scopes, roles, item pages, types,
orders, escrow or collateral keep the snapshot partial. Per-Corporation
coverage records how many unique Corporations contributed a value and how many
failed the required role check. Asset location-name or division-label failures
do not downgrade the valuation when the complete asset inventory is present.

Each personal `AssetSnapshot` carries the ESI `Last-Modified` and `Expires`
times of its list (`esiGeneratedAt`, `esiExpiresAt`) and its recent
`departures`. `CharacterBatchSynchronizer` compares the stored list with the new
one off the main actor (`AssetDepartureTracking`, `AssetDepartureTracker`)
before `CharacterSyncPersistence.apply` replaces it: assembled non-blueprint
items that left, with their contents and blueprint records, are kept for six
hours or until they return. `DashboardWealthProjector` reports them as
`DashboardWealthTransit` when no own character or accessible Corporation holds
them and another own character's list is older; their last known value is not
counted and the snapshot is incomplete. The main window's
`DashboardWealthRevaluation` then re-synchronizes the pending characters after
their lists expire, values again and replaces the day's history point through
`DashboardWealthHistoryStore`, at most three consecutive times.
`NetWorthView` persists
at most one point per calendar day (365 points maximum), renders combined
component and per-character histories, and owns manual replacement plus
confirmed point deletion.

`RuntimeState` retains one `EVESSOService` actor per normalized client ID.
Short-lived access-token leases are therefore reused across character, wallet,
skill and structure commands instead of re-reading the refresh token for every
operation. Refresh tokens remain exclusively in macOS Keychain. The store
prefers Apple's Data Protection Keychain with
`AfterFirstUnlockThisDeviceOnly`, requests no user-presence policy and migrates
legacy file-based entries on first access by creating a new protected item and
deleting the legacy item only after that creation succeeds. Missing Data
Protection entitlement fails reads and writes closed; fresh and rotated tokens
are never written to the legacy Keychain.
Lease refresh is single-flight per character: concurrent
`accessTokenLease` callers join one unstructured refresh task, so the refresh
token is rotated once and no older response overwrites its replacement. A
cancelled caller does not abandon a token that EVE SSO already rotated. A
per-character credential generation, raised by revocation and by a new
authorization, stops an older in-flight refresh from writing its rotated token
back.

The Characters UI owns the explicit local disconnect command. It first removes
the refresh token through the Auth boundary, then deletes the character's local
authorization, wallet/capability/personal and Corporation asset snapshots, and
ESI metadata. Production
records are a separate owner-controlled business history and are not deleted by
disconnecting a character.

The Characters page keeps data synchronization separate from authorization.
Data synchronization reuses existing grants without opening a browser.
Authorization accepts whichever character the owner selects in EVE SSO. After
JWT verification, the returned character ID selects the matching local record
for reauthorization or creates a new record; the UI never asks the owner to
preselect the same local row. The refresh token is stored only under that
verified character ID, so selecting one character cannot replace another
character's credential.

`EVEOnlineStatusClient` reads CCP's public Statuspage summary through a bounded
10-second, 1-MiB transport and maps Game Server, Login and ESI independently.
`RuntimeState` refreshes this snapshot after the previous check rather than
bursting requests. SwiftUI presents one global service banner and uses the
official status as the primary source. A deterministic 11:00–11:20 UTC window
is only a fallback for the documented daily Tranquility restart; it never
asserts that SSO or ESI failed. The character authorization progress changes
from browser callback to SSO verification and then ESI synchronization, and a
completed batch reports how many characters retained incomplete or unavailable
domain states instead of calling every result complete.

Each character row also presents an exclusive scope disclosure. Expanding one
character collapses the previous selection and renders only that character's
sorted, granted scopes from the token-free `AuthorizationSnapshot`, together
with the authorization time. No credential material is exposed to SwiftUI.

The Industry Settings page and the top-level Logistics page edit separate local
drafts of one saved `ProductionBasis` baseline and publish only dirty state and
save/discard commands to the navigation composition. Leaving either page while
dirty is blocked by a three-way confirmation: save and continue, discard and
continue, or cancel. A failed save keeps the user on the current page. Logistics
route typing stays in its compact local draft and publishes the accepted basis
only after persistence succeeds.

The same basis binds market-order selling to one connected trader character.
The Character boundary supplies sourced skills and unmodified standings; the
Industry configuration derives the Jita IV-4 sales tax and NPC broker fee
under rule `ccp-market-fees-2026-08-13`. SwiftUI displays that immutable
evidence and requests a character capability refresh through `RuntimeState`;
it does not call ESI or calculate fees itself. Missing or forbidden source
data produces unavailable fees, so the Market boundary cannot create a listed
sale quote with an invented zero rate.

The top-level Logistics workspace owns presentation and editing of the
`LogisticsConfiguration`, which stores only owner decisions:
enabled inbound routing, route labels and the current ISK/m³ rate. Industry
always evaluates the finished-product return route for Main-Hub sale scenarios
when logistics is enabled and composes both directions with a frozen public-ESI packaged-volume snapshot and complete Main-Hub sell-depth
collateral. Blueprint supplies manual BPC/BPO provenance while Industry owns
the accepted line-level cost allocation. UI displays the immutable blueprint
entries and generated courier contracts, including both candidate charges,
the winning basis and million-ISK rounding; it does not calculate either
cost.

Automatic reaction-facility assignment is a Reactions-to-Industry handoff.
Only reaction-capable refineries in the configured reaction system are ranked.
The accepted selection is persisted with the basis and becomes the
`ReactionProfile` consumed by planning; manufacturing selection remains a
separate category-specific decision.

Blueprint-to-Industry composition owns the four Science-facility selections:
invention, copying, material research and time research. Each selection is
restricted to its configured solar system and ranks SDE-derived job-cost
multiplier before time multiplier and facility tax. The Profile view consumes
`ScienceFacilitySelection`; it neither interprets dogma nor claims that an
owned BPO/BPC job can already be executed by the version-1 planner.

The application composition loads the newest saved `ProductionBasis` before
the Planner enables calculation. The same preflight awaits the public industry
system indices and facility references used by installation-cost configuration,
so the first plan uses the same accepted configuration as later plans.

The Reactions page under Purchase analyses is a separate catalog-wide comparison, not a
mutable production plan. `SQLiteStaticCatalog.reactionDefinitions()` returns
one complete, published definition per SDE reaction formula. Runtime composes
those definitions with a location-bound `MarketOrderSnapshot`, adjusted prices
and, when fully verified, the Profile reaction facility and system index.
`ReactionProfitabilityAnalyzer` prices every input from sell depth, the output
replacement value from sell depth and immediate disposal from buy depth for the
selected batch. Runtime also supplies the selected market location, configured
reaction destination and packaged public-ESI volumes. The shared
`LogisticsCostCalculator` applies the Profile m³ rate, 0.5% replacement
collateral floor, whole-item contract splitting and million-ISK rounding to
both alternatives. Reaction cost is input depth plus inbound input logistics
plus installation; direct-purchase cost is output depth plus inbound output
logistics. Positive value creation is the complete direct-purchase total saved
by making rather than buying the output. Immediate-sale spread remains a
separate gross observation before character-specific sales tax and outbound
finished-product logistics. An identical exact origin/destination has zero
transport; explicitly disabled logistics contributes zero with a visible
status. Missing depth, packaged volume, collateral, enabled tariff data or an
unverified facility stays unavailable. Without a verified facility the UI
labels a material-only SDE baseline and does not treat installation, structure,
rig or clone costs as zero. Jita is the persisted default, while Amarr,
Dodixie, Rens and Hek use their own region and station order scopes.

The Moon and mineral purchase analyses are separate read-only market
comparisons backed by one shared domain and presentation contract. Their item
scopes are the complete published SDE groups `Moon Materials` and `Mineral`;
neither screen falls back to a hard-coded type list. Their market scope is the
deduplicated persisted Main, Home and Coalition role assignments plus every
explicit comparison market. There is no independent fixed-market list or Jita
fallback column. NPC role locations filter public
regional sell orders to the exact configured station. Player Structure role
orders do not come from the public regional endpoint: Runtime obtains an
in-memory lease for a connected character carrying
`esi-markets.structure_markets.v1`, then Market requests the paginated
`/markets/structures/{structure_id}/` order book once and filters the requested
material type IDs locally. The Profile trader for that Trading Location is
preferred when eligible; another eligible character may supply the lease when
the preferred character cannot. Authorization, missing scope, ACL denial,
destroyed/replaced structure and rate-limit failures remain distinct source
diagnostics. Only a successful empty structure response becomes a no-orders
state. For each material
and location, the lowest valid sell price is the band basis, the displayed
limit is exactly 110% of that price, and availability is the sum of remaining
sell-order volume priced at or below the limit. Each location remains an
independent `Sourced<MarketOrderSnapshot>`: missing, forbidden, partial and
stale markets remain visible and never become zero price or zero inventory.
Each analysis header derives Main, Home, Coalition and comparison badges from
the saved Profile roles; no location has a hard-coded role.
An unresolved legacy Home Hub is repaired directly beneath the Home-Hub picker:
the ESI structure search is prefilled with the system name and replaces the
selected configuration in place. Its configuration UUID, Home-Hub role, trader
and fee evidence survive; an already configured duplicate of the selected ESI
structure is merged away.
Among fresh locations with a valid sell price, distinct lowest prices receive
dense ranks one through three. Equal prices share a rank; stale or unavailable
observations are not ranked. UI maps rank one to green, rank two to yellow and
rank three to red, and always includes the textual rank so color is not the
only signal.
NPC material requests ask the regional endpoint for sell orders only and retain the
per-type query so a refresh never downloads an entire regional order book. The
Forge public order book measured 404 pages on 2026-08-02, making that apparent
bulk shortcut materially slower. In addition to the shared ESI response cache
and bounded request concurrency, Runtime reuses each completed analysis
snapshot during ESI's five-minute market cache window. Moon and mineral states,
errors and refresh identities remain separate. A changed SDE build, Profile
market resolution, selected trader, client ID or authorization identity
invalidates the affected reuse immediately.

The former cross-region Market Browser is removed from the code: its view,
`MarketBrowserService`, the browser order, summary, region-failure and filter
models and the `eve-tycoon-five-percent-2026-08-01` summary policy no longer
exist. The active Planner, Main-Hub opportunity and material-analysis workflows
keep using their own shared trade-hub market services. The shared
`MarketSecurityBand.eveDisplayStatus` rule remains: it applies CCP's one-decimal
security display rounding, including the `0.0 < x < 0.05` exception.

Public Contracts is an independent, local search index for active public ESI
contracts. It discovers the current region set through `/universe/regions/`,
loads every reported page from `/contracts/public/{region_id}/`, and then loads
every reported item page for each newly observed contract through
`/contracts/public/items/{contract_id}/`. No SSO scope is required. A separate
WAL-mode SQLite database retains region eligibility, contracts, item-detail
completion and failures so a cancelled or interrupted initial import resumes
without repeating completed detail requests. Regional contracts become active
only after all pages agree on `X-Pages` and `Last-Modified`; an inconsistent or
duplicate page set leaves the previous regional snapshot intact.
When every conditional page response is `304 Not Modified`, the cached page
count remains part of the response envelope even if the 304 omits `X-Pages`,
and the store advances only the region freshness metadata. A normal successful
response still compares every factual contract field, but an identical row is
not updated merely to change its observation time. This avoids rebuilding the
WAL for an unchanged all-region refresh. Full region activation checks task
cancellation every 128 incoming, existing and persisted rows; cancellation
rolls back the open region transaction before the next region is attempted.

Public-contract response fields follow the current OpenAPI requiredness.
Optional `for_corporation` remains `nil`/unknown when CCP omits it. Existing
stores migrate that column from `NOT NULL` to nullable transactionally while
retaining every contract and item. Three schema-decoding failures within one
run stop the importer with its partial data preserved instead of repeating the
same incompatible request across every region.

Public item rows also persist the official Blueprint copy flag, remaining
runs, material efficiency and time efficiency. A versioned one-time migration
requeues only previously `ready` contracts that already contain recognized
Blueprint items and records a completion marker in the same transaction.
Existing item rows remain available until the normal bounded detail importer
atomically replaces that contract's items; the migration therefore does not
turn missing legacy Blueprint facts into zero or discard searchable data.

Every app start re-enables persisted automatic continuation (owner decision
2026-10-20); a manual stop pauses it until the next start.
While the app remains open, unfinished work resumes after a persisted safety
window; after relaunch it resumes no sooner than 15 seconds after startup.
First-import completion is persisted independently from current freshness: a
region is complete once it has a successful snapshot, and a later failed
refresh does not erase that history. Regions without any successful snapshot,
including temporarily unavailable regions, remain initial-import work and run
when eligible or at their earliest persisted retry time. Only after every
region has succeeded once and no item work remains does the six-hour refresh
policy apply. Manual stop cancels the current or scheduled task and persists
automatic updates as disabled. This is in-process scheduling only: a quit app
has no launch agent and sends no ESI requests.

Each run processes regions sequentially with a minimum 250 ms spacing. Item
details use at most two concurrent requests, one globally paced start every
500 ms and batches of at most 100 contracts. Responses are persisted before
their one-shot ESI cache bodies are released, so the speedup does not create an
unbounded memory queue. Contracts that expire before their detail turn are
removed locally, while known detail-free Courier and Loan contracts retain an
explicit `not_applicable` item state instead of spending ESI error budget or
being represented as an empty successful detail response. Cache expiry
controls the earliest next regional request, while `Retry-After`, ESI
error-limit reset headers and current rate-limit headers can extend waits. The
indexer pauses before the error budget falls below its safety floor, stops the
run on a surfaced 420/429 response, and backs off unavailable regions without
turning them into empty results. A Contract-index safety wait suspends only
this import task; other app ESI commands remain available, although a shared
CCP service or rate-limit incident can affect them independently. These guards
reduce load but cannot guarantee that CCP will never change limits or block a
client; live response headers and future published ESI policy remain
authoritative.

Contract item names, groups and categories are joined locally from the active
SDE. Search and offered/requested filters therefore make `Ark` distinguishable
from `Arkonor` by selecting `Ship` and `Jump Freighter`. Missing SDE metadata or
incomplete ESI work remains visible as incomplete indexing rather than an
invented empty contract set. Industry resolves Blueprint offers in bounded bulk
queries over exact `type_id` values. An empty result can prove that no offer was
found only when every region is fresh, every region has completed its initial
import, and no region or item-detail failure is pending.

Contract start and end locations are registered with the same local index.
NPC-station IDs are resolved in bounded batches through `/universe/names` and
the stable names are retained locally; an unresolved public name is retried no
sooner than six hours later. Player-structure IDs are never sent to that
32-bit-compatible name endpoint. Without an authorized structure-detail
resolver their names remain explicitly unavailable instead of becoming an
empty string, a numeric label or an invented station. The Contracts UI presents
Region, Location, SDE category/group, contract type, expiry and amount in that
order. Results use a two-column card grid, omit the internal Contract ID, and
preserve a single column when the window is too narrow. The ESI safety
and first-import explanations use the shared full-row disclosure control and
persist their collapsed state. A critical region-error count remains visible
when those disclosures are collapsed; the detailed view separates first-import
completion, currently fresh regions, failures and the earliest failed-region
retry.

Reaction formulas are not assigned one invented global run maximum. The
30-day industry-job window is combined with each formula's active SDE duration
and the accepted facility time multiplier to derive `maximumRunsPerJob`.
The lower bound is one so a single run remains legal when it already exceeds
30 days.
Economic batches above that formula-specific value keep their requested total
but expose `requiredJobCount`; the shared input range begins with the current
neutral SDE maximum and is replaced by the analyzed catalog maximum. Sorting is
owned by the immutable reaction result contract, including lowest value
creation first with unavailable values last.

Market locations are owned by one persisted Market Settings aggregate rather
than Profile UI. Each exact ESI location can carry Main, Home and Coalition
roles simultaneously. Unassigned saved locations are role candidates, not
markets, and therefore do not produce order requests or comparison columns.
Main requires a resolved NPC station with station, system and region IDs.
Coalition requires a resolved Player Structure and never implies market ACL
success merely from its label. Home may equal Main; normalization then binds
the logistics destination to the same exact location so no hub-to-home leg is
created. Planner consumes Main, Moon and mineral purchase analyses consume the
selected role set with identical locations deduplicated, and Reactions consumes
one selected role hub at a time. Failed
private structure markets remain unavailable and are never replaced by public
regional orders.

The optional Home-to-Coalition transport is a distinct jump-logistics boundary,
not another courier tariff. Runtime resolves the configured hubs to exact solar
systems, selects fresh synchronized navigation skills and obtains an immutable
DOTLAN route for the configured cargo hull plus one hull-specific route for
every requested self-propelled Capital product. Jump Freighter, Carrier,
Dreadnought, Force Auxiliary, Supercarrier, Titan and Capital Industrial each
own an independent assignment to automatic routing or a persisted fixed-route
profile. Profiles may be shared deliberately and retain ordered ESI-resolved
systems plus optional owner-entered cyno-location labels. Fixed profiles are
not path hints: Runtime requests every consecutive pair separately and accepts
only one matching direct DOTLAN leg for the actual hull and pilot. The retained
assessment owns profile identity, waypoints and all segment URLs. An invalid
fixed assignment remains unavailable and never falls back to automatic routing.
Runtime also loads the four exact
Main-Hub isotope order books. Industry removes those Capitals before cargo
allocation, multiplies their own route fuel by completed hull quantity, and
performs the remaining deterministic flight and cost calculation without
starting network work itself. UI only edits the hull, pilot policy and usable
cargo assumption and renders the retained route, price, cargo and Capital-jump
evidence. A missing system, pilot, isotope quote, packaged volume or
unrecognized external response is propagated as unavailable; a Capital cannot
fall back to cargo, 0 ISK or the generic courier route. Historical snapshots
retain the evidence available at calculation time and do not contact DOTLAN
when reopened.

SwiftUI disclosures use `FullWidthDisclosureButton` and
`FullWidthDisclosure`. The entire visible label row is the semantic button and
reports expanded/collapsed state; the chevron is only a visual indicator.
Embedded actions such as sync or disconnect remain separate controls rather
than nested buttons.

`PlannerView` builds the content of its steps and of the historical plan
through `DeferredViewBody`, and so do the sale scenario overview and each of
its cards. The wrapper stores only the content closure, so SwiftUI evaluates
that content in a body pass of its own instead of inline in the parent's body.
An `IndustryPlanSnapshot` is about 17 KB inline, and an unoptimised Debug build
keeps several copies of every nested view value on the main-thread stack;
built inline, opening "All sale paths in detail" for a single product
overflowed that stack (09.11.2026). Large new Planner parts take the same
path or become a view type of their own instead of growing `PlannerView.body`.
`PlannerViewStackBudgetTests` keeps the body type small.

The SwiftUI theme uses the exact semantic values from `SPEC_DESIGN.md`: base
`#0B0F1A`, surface `#131A2A`, elevated `#1B2438`, border `#263149`, cyan accent
`#35C7E8`, amber highlight `#F5B942` and the specified status colors. Layout
spacing, card and badge radii, sidebar widths and input heights are centralized
beside the colors; ISK values use monospaced digits and the amber highlight.

## Version 1 boundaries

- Personal characters plus opt-in, read-only Corporation asset hangars through
  an explicitly authorized Director; other Corporation domains remain outside
  this boundary.
- Personal wallet balances and their cross-character sum; no corporation
  wallet, journal or transaction presentation.
- Manufacturing and reactions; invention configuration is visible and stored,
  but invention planning is unsupported.
- Planner valuation and purchases use the Market Settings Main Hub. Jita,
  Amarr, Rens and Hek are prepared choices, and additional resolved NPC
  stations can be selected. Reactions selects one location from the same
  configured market set.
- Local storage only; no cloud sync.
- No Corporation wallet/jobs/orders, transport optimization, multi-hub
  optimization or job installation. Main, Home and Coalition opportunity lists
  and the Planner target market compare hubs side by side but do not optimize
  a split across them.

## Main Hub opportunity scan

The opportunity scan is a read-only comparison, not a production plan. Market
owns one cancellable snapshot of the configured NPC Main Hub. It is started
manually or by the automatic schedule released after the startup load; Home
and Coalition scans follow in the same run. Industry joins both complete published SDE manufacturing definitions and
complete reaction definitions to that immutable snapshot. Manufacturing rows
use the per-category selected manufacturing facility. Reaction rows reuse the
authoritative Reactions quantity, per-job rounding, duration and EIV
installation calculation with the separately configured reaction facility and
reaction system index. UI owns filters, favorites, selection and scenario
input; it does not fetch ESI or calculate prices itself.

`OpportunityHubRole` (`main`, `home`, `coalition`) parameterizes the scan.
Materials are always quoted against the Main-Hub market. A Home or Coalition
role additionally requires its own exact `saleMarket`, which supplies product
orders, supply/demand coverage and the market source; a missing or mismatched
sale market throws `inconsistentMarketLocation`. Main-Hub snapshots leave the
new `hubRole`/`saleHub` fields `nil`, so their encoded files keep the
historical keys. `ManufacturingOpportunitySaleRoute` selects the logistics:

- `mainHubRoundTrip` keeps the historical Main → production → Main round trip.
- `homeHub` drops the return leg and adds a production → Home leg only when the
  production location differs.
- `coalitionHub` also adds an injected Home → Coalition amount; `nil` makes the
  logistics unavailable.

Role files are `market/<role>-hub-demand.json` and
`market/<role>-hub-opportunities.json`; the Main-Hub paths are unchanged.
The Home-Hub scan is a tail step of `performManufacturingOpportunityAnalysis`.
It reuses the loaded definitions, names, volumes, adjusted prices, facility
context and the full Main-Hub material market, so it inherits scheduling,
priority and cancellation.

- `HomeHubOpportunityScanTarget` resolves the configured Home Hub to an NPC
  station, a Player Structure, `sharesMainHub` (no second scan), `notConfigured`
  or `unresolved`.
- Structure markets use the authorizations most recently handed over through
  `rememberMarketAuthorizations` and the shared structure-lease selection.
- Home-Hub failures map through the material-market failure classification.
  They retain the last snapshot as stale and never alter the Main-Hub snapshot.

Secondary hubs share one implementation: `secondaryHubOpportunities`
(`SecondaryHubOpportunityState` per role), per-role demand and snapshot stores,
`HubOpportunityScanTarget` (also `sharesHomeHub` for a Coalition Hub equal to
the Home Hub) and `analyzeSecondaryHubOpportunities(role:context:)`. The
Main-Hub scan runs Home, then Coalition.

For Coalition the runtime freezes an `OpportunityCoalitionTransportBasis` in
the snapshot:

- **Jump Freighter:** the DOTLAN cargo route via
  `plannerJumpFreighterRouteLoad`, plus the Main-Hub isotope order books.
- **Courier:** the Profile courier rate and contract limit.
- **Unavailable:** carries a reason.

`ManufacturingOpportunitySnapshot.saleRoute(for:)` derives each row's onward
cost from that basis, so run edits re-price the transport. Self-jumping capitals
stay unavailable: blocked without jump logistics, and left to the Planner with
it.

`ManufacturingOpportunitiesView(hubRole:)` serves all three role selections of Hub Opportunities.
`ManufacturingOpportunityContractContext` (universe-wide
`PublicContractReferenceSnapshot`, the hub's confirmed
`publicContractFeeRate`) enters
`ManufacturingOpportunityScenarioProjector.costs(…, contract:)`. The projector
fills `ManufacturingOpportunityCostProjection.contract`, which carries price,
revenue, fee, profit, ROI and provisional/before-fee flags.
`RuntimeState.loadOpportunityContractReferences` reads only the local index in
bounded batches, reuses an identical type set for five minutes and never
contacts ESI. Sort columns `.contractPrice` and `.contractProfit` use the typed
values, with unavailable values last.
The same load keeps the attributable BPC offers of every manufacturing
Blueprint in `opportunityBlueprintOffers` and the cheapest BPO or reaction
formula contract with its ME/TE in `opportunityBlueprintOriginalContracts`;
`OpportunityAcquisitionInputs.originalPrices` adds the Main-Hub market sell
price into `ManufacturingOpportunityContractContext.originalPrices`.
`OpportunityAcquisitionInputs.loadContractReferences` builds the type sets for
the Hub opportunities, the Dashboard Top 5, the Doctrine demand and the stock
sale comparison, so all four share one runtime cache. They also share
`RuntimeState.opportunityBlueprintOwnership`, a
`ManufacturingOpportunityBlueprintOwnershipIndex` that
`OpportunityBlueprintOwnershipInputs.load` builds off the main thread from the
characters' Blueprint snapshots, the shared asset-warehouse projection (root
location of Blueprints in containers), the manufacturing and reaction
locations of the Production Profile (`blueprints`, `formulas`) and the BPC run
reservations of active plans (owner decision 2026-11-29).
`ManufacturingOpportunityBlueprintAcquisitionProjector.project` covers a
manufacturing row's runs with an own BPO or free own BPC runs at a
manufacturing location (`owned`); own BPC runs carry their replacement value
(`ownedCopyValuation`: cheapest equal-or-better BPC Contract per run, otherwise
Loyalty Store or invention per run). The remaining runs get the cheapest route
(`contract`, `loyaltyStore`, `invention`, `originalPurchase` at the full BPO
price). Without a route a BPC-only Blueprint is `unavailable` (cost `nil`) and
any other Blueprint is `costMissing` (calculated without a Blueprint share and
marked). Reactions use `reactionFormula`: own formula `owned`, otherwise
`originalPurchase` or `costMissing`. `signal` derives the traffic light of the
cost cell (`available`, `acquire`, `missing`). The cost sheet has no Blueprint
switch.
`ManufacturingOpportunityScenarioProjector.scenario` applies Runs, the
Blueprint source and ME/TE to a scanned row for every consumer: the acquisition
chooses BPC Contracts by price plus materials (`materialCostOfRuns`) and
returns `efficiencyParts`; `ManufacturingOpportunityRunProjector.project(_:parts:)`
sums materials and duration of parts with different ME/TE. Without a Blueprint
source the Planner presets apply (`ManufacturingOpportunityEfficiencyDefaults`,
based on `PlannerBuildEfficiencyPreset`). Hub scans price materials with the
Planner's `PlannerPurchaseBook` over `PlannerPurchaseMarket`s of the Planner's
purchase locations, which `RuntimeState.plannerPurchaseLocationIDs` mirrors;
materials keep `purchaseAllocations`, the snapshot keeps `purchaseSources`, and
the logistics projection splits inbound cargo per origin
(`inboundCargoByLocation`).
`ManufacturingOpportunityVisibilityFilter` also applies
`ManufacturingOpportunityMinimumResultFilter` (minimum ROI percent, ISK per
hour and profit or daily profit potential; zero disables, a positive value
requires a known value) and `ManufacturingOpportunityBlueprintAvailabilityFilter`
on `ManufacturingOpportunityBlueprintSourceIndex.availability(blueprintTypeID:)`.
The index combines Main-Hub BPO sell orders (`mainHubMarketState`), own
Blueprint types decoded off the main thread by
`OpportunityBlueprintSourceInputs.ownedBlueprintTypeIDs` and
`RuntimeState.opportunityBlueprintContractTypeIDs` (attributable BPC or BPO
contracts of every row's Blueprint or formula); a source that is `nil` makes
"not found" unknown instead of missing.
Coalition rows project logistics through `saleRoute(for:)`.
`ManufacturingOpportunityLogisticsProjection.onwardTransportCost` and
`ManufacturingOpportunityCostProjection.onwardTransportCost` expose the
Home → Coalition share, which the sortable column `.onwardTransport` uses.

- **Data:** For `home` it reads the Home-Hub snapshot, demand and progress
  instead of the Main-Hub values.
- **Logistics:** It projects logistics through
  `ManufacturingOpportunitySnapshot.defaultSaleRoute`.
- **Persisted filters:** It re-initializes the persisted filter `@AppStorage`
  keys through `OpportunityHubRole.storageKey`, so Main-Hub keys stay unchanged.
- **Texts:** `OpportunityHubText` renames only sale-side wording and the sale
  warning codes. Material purchases remain Main-Hub texts.
- **Planner handoff:** `PlannerLaunchRequest.targetMarket` carries the selected
  hub to the Planner, which preselects it as target market.

Every complete supported definition remains a candidate even when the exact
Main Hub has no active product order. Sell and buy coverage are recorded
separately; missing sell coverage keeps revenue and every dependent metric
unavailable with a blocking reason instead of removing the row. The snapshot
carries separate complete manufacturing and reaction-definition counts, all
active Main-Hub order types and the resulting candidates. It is neither the
complete SDE item count nor completed-sale history.

The persisted row activity is optional for backward compatibility: a missing
value denotes a legacy manufacturing-only scan. Current reaction rows are
classified by their SDE activity, so Molecular-Forged and other reaction
materials enter the Reactions product family regardless of category/group
wording. Reactions expose Runs but no ME/TE, use reaction rounding during local
run projection and never receive the optional manufacturing Blueprint
allocation. Missing ME/TE sort values retain deterministic unavailable-value
ordering.

The workspace follows a three-level calculator layout: one default-expanded
`Filters and scenario` disclosure above the result grid, the dense opportunity
table across the complete
available width in the center, and one full-width lower workbench split into
responsive Warehouse and Main-Hub/Shopping/Cost columns. The disclosure uses
an adaptive, vertically bounded card grid for ownership, Blueprints, products,
production class, catalog, result, Runs and costs/budget. Each card exposes a
localized hover explanation, and economic table headings expose their factual
source and formula. It replaces the
former Simple Profile, Cost Sheet and Advanced Filters tabs without changing
the navigation entry. The target quantity is persisted separately from the
legacy run setting. Older snapshots retain their decoded run value for
compatibility, while every new manual or automatic Main-Hub analysis clears the
legacy override and derives whole runs per product from target quantity and SDE
output per run.
Product-family
filters use category and group metadata already carried by the active SDE
definition. Production-class filters consume the SDE type's `metaGroupID` and
`techLevel`: Tech I, Tech II, Tech III, Faction, Storyline and
other/unclassified are multi-select values. They are OR-combined within their
filter group and AND-combined with the independently multi-selected product
families such as Ships, Modules or Components. Saved scans or legacy catalog
adapters without these fields remain explicitly unclassified; the UI does not
derive a production class from an item name. Size stays visibly unavailable
until the catalog exposes authoritative metadata.
Personal Blueprint ownership comes from the selected character's Blueprint
snapshot and Corporation ownership from the selected character's Corporation
asset snapshot. `Not owned` is available only when the relevant ownership
evidence is complete; otherwise the item remains explicitly `Unknown`.
Warehouse and the lower tab strip remain visible before a candidate is
selected. In that state Warehouse summarizes the assigned production
locations and their factual snapshot coverage; the selected lower tab keeps an
explicit item-selection placeholder. Selecting a candidate replaces those
summaries with its material, market, shopping and cost rows. Short result lists
use a top-leading scroll anchor, so unused space remains below the table.

The search field is bound directly to the result filter so input and visible
results cannot diverge. The domain search policy normalizes the query once per
filter pass and performs no name, group or category matching below three
trimmed characters. Active product-family and ownership filters are
session-local and start with every supported state enabled, so a previous
narrow view cannot hide the restored catalog on the next visit. Favorites and
scenario-cost settings remain persisted. Each filter pass decodes favorites and
ownership evidence once, projects each surviving row's Cost Sheet once, and
sorts those cached projections. The toolbar no
longer performs a second duplicate filter-and-sort pass merely to display a
count. Search and filtering remain local operations over the immutable
analysis snapshot and do not start ESI requests.

The optional material-purchase ceiling is a local view over already prepared
candidate procurement values and is intentionally excluded from the expensive
candidate-projection identity. Changing only this ceiling therefore filters the
cached list without repeating ownership decoding, logistics, fees or sorting.
Its value is the wallet cash for material shortfalls after factual Warehouse,
protected-stock and active-reservation allocation; unknown coverage becomes an
explicit exclusion while the limit is active.

The optional minimum-average-demand quick filter is likewise a local view over
the prepared rows. Zero disables it and preserves unavailable averages in the
result. A positive threshold accepts only a known multi-day average at or above
that value; unavailable history never becomes zero.

The scenario owns a positive per-product Blueprint-run count capped by the
existing one-million-run UI limit. `produced quantity = runs × SDE output per
run`; material, installation, duration, inbound and outbound logistics, listed
revenue and total scenario profit all use that complete batch. A run override
reprojects only the affected saved candidate from captured weighted unit prices
and does not rerun the catalog-wide scan. The on-demand production tree has no
second quantity control: it consumes the same runs and produced quantity and
reloads only that product after a run change.

Every successful complete opportunity scan is encoded in a versioned envelope
and atomically stored as the last-known-good list. Runtime loads that immutable
snapshot before an optional refresh, preserving its captured time, SDE and
market provenance and all candidate rows. An unreadable or unsupported saved
file remains visible as an error and is never silently replaced; the current
scan may remain visible in memory, but saving is reported as unavailable until
the stored file can be reviewed.

The Cost Sheet is an immutable scenario projection over the base opportunity.
Material replacement value remains the cost basis; installation cost, sales
tax and broker fee can be included separately, and the Blueprint share follows
own Blueprints at the manufacturing locations or the cheapest acquisition of
the remaining runs. Main-Hub opportunity profit always requires the
complete configured route: purchase at the Main Hub, inbound shortfall to the
exact Home Hub, production, outbound finished product to the Main Hub, then
listed sale with the configured tax and broker fee. Exact equal Main/Home
identities contribute zero logistics. A different hub with disabled or
incomplete logistics makes profit unavailable instead of silently contributing
zero. The projection never mutates the underlying market snapshot or a saved
production plan.
In the displayed formula, total cost is material replacement value plus
installation, the Blueprint share and required Profile logistics.
Gross revenue is the lowest active exact-Main-Hub sell price times complete
scenario output. Sales tax and broker fee use the configured trader rates and
reduce gross revenue; profit is that net revenue minus total cost. Daily profit
potential is profit per produced unit times the lower of complete batch output
and current observed daily demand, so it cannot exceed this batch's profit.

Warehouse and Shopping are first-level procurement projections, not a
recursive build graph. Only factual stock at the exact facilities currently
assigned to manufacturing, reactions, invention, copying and research is
eligible. The combined scope may span several systems and locations. Protected stock targets and active-plan reservations
are subtracted before allocation. Consumed stock retains its proportional
full-demand Main-Hub replacement value, while the Shopping List reports only
the cash required for the remaining quantity. A missing or partial Warehouse
snapshot blocks stock allocation and Shopping output rather than inventing an
empty Warehouse.

`Daily demand` is a persisted conservative lower-bound rate for the exact Main
Hub, not regional history and not an assertion that all completed trades are
known. Ledger schema v4 also retains the newest valid rate snapshot for each of
the latest 30 UTC days. The UI derives the exact previous UTC day's rate, the
current-versus-previous approximate percentage and a rounded average over known
days only. A missing day or type is omitted rather than converted to zero, and
a Main-Hub scope change clears the history. Existing v1-v3 ledgers migrate
without inventing past observations; history starts accumulating with
subsequent valid updates.

The first order-book snapshot establishes a baseline. Each later
snapshot compares the same order ID, type, side and location; only decreases on
surviving orders are counted. New, disappeared, expired or cancelled orders are
not guessed. Coverage is tracked per product type, so a globally successful
comparison cannot turn an unobserved type into zero demand. Intervals are
retained in a rolling 24-hour window across UTC midnight and normalized to one
day only after at least 30 minutes. A hub change, non-forward timestamp or gap
over 24 hours establishes a new baseline. Before a type has two suitable
snapshots and at least one comparable order, its daily demand and daily profit
potential remain unavailable.

The daily dictionaries remain only in the dedicated demand ledger and runtime
summary. Opportunity rows freeze current, previous-day, average, recorded-day
count and change percentage; the saved opportunity snapshot deliberately drops
the full history to avoid duplicating up to 30 catalog-wide dictionaries in
memory and on disk.

The persisted catalog scan keeps a neutral 0/0 research baseline because no
concrete owned or acquired Blueprint has yet been selected. The visible table
then owns session-only Runs, ME and TE as a marked screening hypothesis for
every row. No tech-level-only ME cap is applied; factual source provenance owns
the accepted values and manual assumptions use ME 0...10 and TE 0...20. New
snapshots persist the SDE base
material quantities plus facility material/time multipliers, so the item-only
projection uses the same rounding functions as `IndustryPlanner`. Older
snapshots remain decodable; changing ME without those inputs emits an explicit
approximation warning until the scan is refreshed. Runs scale output, material
rounding, installation, production duration, both transport legs and sale
revenue together. The table derives `daily profit potential` as exact
scenario profit per produced unit multiplied by `min(produced quantity,
observed daily demand)`. Demand at or above the selected batch therefore yields
the batch profit; lower demand reduces the value proportionally. This remains a
comparison metric, not a promise that every sale is realized; unavailable
demand remains unavailable and sorts after factual values.

The Main-Hub workspace formats displayed integers and ISK values with the
selected app locale. German therefore uses a point grouping separator, also
while editing Runs and purchase-budget fields. Parsing
removes only the selected locale's grouping separator, so grouped input remains
the same factual value.

Refreshing stays cancellable. The automatic schedule (always enabled since
2026-10-20, pausable for the current run) and the optional `Check when opened`
policy start at most one scan every six hours from the last observation; this is
not a daemon or continuous poll. The base calculation reports contribution before the Blueprint share and
hauling; the Cost Sheet labels the resulting scenario values and can include an
explicit hauling amount. Missing Main-Hub depth, adjusted price, selected-facility
index/context, trader fees or enabled Cost-Sheet amounts propagates as
unavailable.

The opportunities workspace owns no recursive production tree, Warehouse
workbench, depth tab, Shopping List or Cost-details tab. Clicking the product
name copies it through the shared EVE-name control. **Add to Planner** (a
bordered button) transfers the visible product, output quantity, runs, ME and
TE directly into the established Planner. `PlannerLaunchInputPolicy.mode`
appends the line to an existing draft or result and replaces only an empty
Planner; there is no replace/keep prompt any more.

The build link (hammer, owner rule 09.11.2026) is a second, lighter path into
the Planner. `SQLiteStaticCatalog.plannerBuildTargets()` maps every visible
type ID the Planner can build (manufacturing or reaction, the
`productionDefinition` filter without invention) to its product; it is cached
per immutable catalog file and mirrored into `RuntimeState`
(`plannerBuildTargetIndex`) and the main window's `PlannerBuildRouter`.
`EVEItemText` / `PlannerBuildButton` read the router from the environment;
`ContentView` removes it while the Planner is shown. A click goes through
`ProfileNavigationGuard.attemptNavigation` and hands a `PlannerBuildRequest`
(product type ID only) to `PlannerView`, which resolves a `PlannerBuildTarget`
(English SDE name, output per run, `PlannerBuildEfficiencyPreset`) and
preselects `PlannerManufacturingProductAdder`. Nothing is appended and the
calculated plan stays untouched until the user enters the runs and adds the
line; the manual adder search uses the same preset. Sheets and popovers of an
area close with the area. Only presentations that outlive the area change are
closed explicitly: `ContentView` resets its consolidation sheet, and the stock
history sheet hands its own `dismiss` through
`plannerBuildClosesPresentation`. The link never calls the environment's
`dismiss` by itself, because at window level it closes the main window.

`ManufacturingOpportunityAnalyzer.ComponentCostResolver` attaches a
`ManufacturingOpportunityComponentBuild` to every direct input with a buildable
recipe during the scan. It recurses down to bought materials, takes the cheaper
complete supply of buying or building per node and memoizes per type and
quantity. Manufacturing nodes use `IndustryPlanner.manufacturingMaterialQuantity`
with the Production Basis intermediate ME and the analyzer's EIV installation.
Reaction nodes use `ReactionProfitabilityAnalyzer.productionCostRow` (no ME/TE).
The stored row keeps its purchase values and the snapshot sets
`componentBuildsResolved`. In the view,
`ManufacturingOpportunityComponentBuildPolicy.applying` swaps cheaper or
otherwise unavailable purchase quotes for self-build quotes. It runs before
procurement, logistics and costs and recomputes the row through
`ManufacturingOpportunityRunProjector`.

Every app window sets `allowsToolTipsWhenApplicationIsInactive` through
`InactiveWindowToolTips` (EVENexusSimpleApp.swift). Without it, AppKit shows
`.help` tooltips only while the app is active.

The table keeps the last finished `PreparedManufacturingOpportunityCandidates`
visible while a newer `ManufacturingOpportunityCandidateProjectionTrigger` is
prepared and shows only a header status; the full progress pane appears only
before the first projection. The trigger carries content identities instead of
per-load UUIDs (plan reservations by payload hash; the invention revision
changes only when estimates change) and favorite IDs only while "favorites
only" filters. `ManufacturingOpportunityFavoriteOrdering.favoritesFirst`
places favorites ahead after the projection with a stable partition of the
sorted rows, so a star click does not re-project costs. The Main view reads
no secondary-hub state, so Home/Coalition progress does not re-evaluate it. Because the compact opportunities table has no concrete Blueprint
source picker, it does not fabricate a source identity or a
`BlueprintSupplyPlan`; the Planner resolves and validates that supply. Workflows
that already selected a concrete source continue to transfer its complete
supply plan and snapshot identities without silently replacing its efficiency.
Consequently an unresolved opportunity row and a Planner sale card are
like-for-like only when batch, efficiency, material sources, Blueprint costs,
market snapshot/depth and route are the same. The screen states that boundary
instead of presenting a captured direct-recipe screening result as the
authoritative recursive plan.

Opportunity logistics uses `productionLocationName` as the actual production
endpoint. `homeTradeHub` remains routing context and can no longer short-circuit
costs merely because it equals the Main Hub while the explicit production name
differs. Only an actual production-name/Main-Hub match yields zero round-trip
cost; otherwise enabled complete logistics is required.

Each producible node carries its SDE Blueprint type, requested quantity,
rounded produced quantity, runs, activity, ME/TE and assigned facility.
Retained fresh, partial or stale personal owned-instance evidence distinguishes
BPO and BPC, runs and exact location;
Corporation asset evidence can prove only that an item type is present and
therefore remains `unknown` kind. Manufacturing, reactions, copying, invention
and ME/TE research inventory are checked against their separately assigned
exact locations. A Blueprint at a research-only location is reported there but
is not treated as immediately usable for production. The local public-contract
index stores the official copy flag, remaining runs, ME and TE. A price becomes
attributable only for an active item-exchange Contract at the exact Main Hub
with a positive price, exactly one offered Blueprint line, no requested line,
quantity one and complete Blueprint details. Several retained
fresh/partial/stale owned BPCs may jointly cover the required runs regardless
of equal or different ME/TE, but each owned item remains a separate
manufacturing job with its own allocation, rounding and remaining runs. The UI
retains their character names, copy count, available runs and source state. A
source outside the manufacturing facility creates an explicit transfer;
unresolved endpoints block the plan. If owned
coverage is insufficient, a bounded deterministic selector may combine several
attributable BPC Contracts until their known runs cover the node, charging each
selected Contract's full price as acquisition cost. A BPO Contract and a
factual Main-Hub BPO sell order remain distinct capital purchases whose full
price is shown separately; only an explicitly entered batch allocation enters
profit. Market orders never create BPC sources. Bundles, zero prices and
legacy rows without Blueprint details remain visible but excluded. Incomplete,
stale or failed Contract coverage yields `unresolved`, never a false
`unavailable` recommendation. Owned BPC, owned BPO, copying, invention and
Loyalty Store selections likewise require an explicit cost. With strict tree
costing, one unresolved produced Blueprint makes total production cost and
profit unavailable rather than artificially free.

The Planner's BPO/BPC panel is persistently collapsible and groups produced
steps into reactions, components and remaining SDE categories. A group source
operation updates every compatible step and reports how many incompatible
steps stayed unchanged; each row remains independently selectable. Exact-site
owned BPO/BPC qualities are exposed as concrete ME/TE variants. Selecting one
locks its factual ME/TE into the per-product `productionEfficiencies` map used
by both the preflight tree and final `RuntimeState.calculate`. A BPC contract
with common known ME/TE behaves the same way. Manual external BPC and BPO
assumptions retain bounded per-row controls of ME 0...10 and TE 0...20.
Factual owned, Contract and Science sources retain their supplied values,
including an invented T2 BPC at ME 5 after a Process Decryptor; legacy T2 BPOs
remain distinct provenance. Reactions omit ME/TE.

The Blueprint Science catalog is schema v4. Copying, ME research, TE research
and invention activities retain their SDE materials, products, duration and
required skills; decryptors retain probability, runs, ME and TE Dogma
modifiers. `BlueprintSciencePlanner` separates copies from runs per copy,
permits research only on originals, consumes one input-BPC run per invention
attempt, computes skill/decryptor probability, and separates expected cost from
the smallest whole-attempt binomial plan reaching 95% confidence. The app binds concrete Copy/Research/Invention jobs to Planner supply after
validating facility, fresh blueprint/skill sources, costs, licensed runs and persisted project identity.
Science durations are counted once and conservatively precede manufacturing; incomplete jobs remain blocked. Tech-III reverse
engineering is explicitly unsupported.

The former standalone **Recursive calculation** workspace is removed from the
navigation and build target. Its EVE-row import, force-produce projection,
special route projection and dedicated Runtime entry point are removed. The
shared recursive production graph remains owned by Planner and Main-Hub
opportunities, including factual Warehouse allocation, Blueprint source and
ME/TE selection, reactions, market depth, installation cost and logistics.

The Loyalty Store catalog is a separate, atomically saved snapshot, refreshed
automatically at startup when missing, without offer details or older than one
day. One refresh reads the public NPC-corporation list and each public LP offer
endpoint sequentially at automatic priority, then corporation names and ESI
average prices. Filter combinations remain local set membership checks. ESI
supplies LP cost, ISK cost and required items but no BPC runs, ME or TE. Hub
opportunities price the LP route in Core (`LoyaltyPointValuation`,
`ManufacturingOpportunityBlueprintAcquisitionProjector`) with a self-calculated
LP value per corporation and only when a character holds enough LP
(`LoyaltyPointsSyncService`, own JSON store, no SwiftData schema change); run
counts are inferred from unresearched contract BPCs.

The selected tree forces complete logistics policy: purchased lines are grouped
by the facility that consumes them for Main-Hub-to-facility legs, and every
finished top-level output receives a facility-to-Main-Hub leg. Each leg retains
sourced packaged volume (SDE first, public ESI for gaps), replacement
collateral, contract splitting and rounding. A volume missing from both the
SDE and ESI never falls back to assembled SDE `volume`.
Missing tariff, volume, collateral or complete Main-Hub depth makes logistics
and dependent totals unavailable rather than zero. Cross-facility movement of
an intermediate is not inferred when the current planner graph has no explicit
transfer edge.

The Opportunity header is no longer pinned over an expanded Build tree. The
outer opportunity table and the recursive tree each retain their own column
schema and header in the same horizontal scroll coordinate space.
