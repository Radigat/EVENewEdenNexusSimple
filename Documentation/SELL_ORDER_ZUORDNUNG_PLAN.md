# Plan: Offene Sell-Orders den Produktionen zuordnen, potenzieller Gewinn

Stand: 04.12.2026 · Status: **O1 bis O6 implementiert und automatisch
geprüft**, die Reihe ist abgeschlossen. Nicht sichtgeprüft, weil die neuen
Spalten Charaktere mit gespeicherten Orders brauchen und eine isolierte
Instanz mit Charakteren den Schlüsselbund berührt; Sicht-, Live- und
Eigentümerabnahme offen (Abschnitt J). Das tatsächliche Verhalten beschreibt
[PRODUCT.md](../PRODUCT.md), Abschnitte „Produktionsübersicht“,
„Marktaufträge“ und „Handelslogbuch“.

Die Produktionsübersicht aus ESI-Jobs rechnet „Prog. Gewinn“ für offene Units
heute nur mit dem Plan-VK. Die Marktaufträge zeigen die offenen Orders aller
Charaktere brutto, ohne Bezug zur Herkunft der Ware. Nur der gemeinsame
Wallet-FIFO verknüpft abgeschlossene Verkäufe mit Logbuch und Produktion.
Der Eigentümer möchte, dass offene Sell-Orders automatisch den Produktionen
zugeordnet werden und daraus der potenzielle Gewinn entsteht.

## A. Entscheidungen des Eigentümers (04.12.2026)

Alle Punkte per Rückfrage beantwortet; Begründungen in
[DECISIONS.md](Consolidation/DECISIONS.md), Abschnitt „04.12.2026: Markt –
Offene Sell-Orders den Produktionen zuordnen“.

| Thema | Entscheidung |
|---|---|
| Anzeige | beide Ansichten: Produktionsübersicht mit Spalte „Gelistet“; Sell-Tabelle der Marktaufträge mit neuen Spalten und der Summe im Tabellenkopf |
| Gewinn in der Übersicht | „Prog. Gewinn“ verfeinern: gelistete Units mit ihrem Order-Preis, nur der ungelistete Rest mit Plan-VK; keine zusätzliche Gewinnspalte, Aufschlüsselung im Tooltip |
| Welche Zeilen | Zeilen mit „Verkauf in“ dem Hub der Order und Zeilen ohne Handwahl mit Vorschlag „Nicht festgelegt“. Letztere bekommen „Verkauf in <Hub>“ automatisch gespeichert, markiert „aus Order“ und änderbar, damit spätere Wallet-Verkäufe folgen. Handwahl und „Weiterproduktion“ bleiben unberührt. |
| Logbuch | gemeinsames FIFO: offene Logbuch-Einkäufe (gleiches Item, gleicher Ziel-Hub) konkurrieren wie im Wallet-FIFO; die Marktaufträge zeigen den Logbuch-Anteil mit seinem Gewinn aus den Logbuch-Kosten |
| Broker gelisteter Units | Order-Preis × Units × aktueller Broker-Satz des Hubs, wie die bei der Wallet-Zuordnung eingefrorene Broker-Gebühr; Relist-Gebühren nicht enthalten |
| Units ohne Zugang | „Pot. Gewinn“ bewertet nur die zugeordneten Units; der Rest steht als „ohne Zugang“ im Tooltip, der Tabellenkopf zählt solche Orders |
| Spalten Marktaufträge | „Aus Produktion“, „Aus Logbuch“ (je Units), „Kosten/Einheit“ (gewichteter Mittelwert), „Pot. Gewinn“, alle sortierbar |
| Umsetzung | Prompt-Reihe wie bei der Produktionsübersicht |

Von Claude festgelegt (zur Abnahme):

1. **Charakterunabhängig** wie der Wallet-FIFO: Die Order eines Charakters kann
   Units aus dem Job eines anderen Charakters nehmen.
2. **Nutzbare Orders:** Zustand fresh, partial oder stale wie im Nettowert und
   in den Marktaufträgen. Forbidden oder unavailable liefern keine Orders; die
   Ansichten nennen die betroffenen Charaktere mit dem Hinweis, dass
   „Gelistet“ zu niedrig sein kann.
3. **Reihenfolge:** Orders nach Ausgabezeit `issued` (unbekannt zuerst), dann
   Charakter, dann Order-ID. Kandidaten nach der bestehenden FIFO-Ordnung
   (Zugangsdatum, bei Gleichstand Logbuch vor Produktion, dann ID). Ein Zugang
   zählt nur, wenn Auslieferung bzw. Kauf nicht nach `issued` liegt; ohne
   `issued` entfällt diese Bedingung.
4. **Nur Hub-Orte:** Eine Order wird nur an einem konfigurierten Hub-Ort
   zugeordnet, mit derselben Orts-zu-Hub-Zuordnung wie im Abgleich. Andere
   Orte bleiben ohne Zuordnung, mit Grund im Tooltip.
5. **Live statt gespeichert:** Die Zuordnung der Order-Units wird bei jedem
   Laden neu berechnet und nicht gespeichert. Gespeichert wird nur die
   automatische Verwendung. Sie bleibt, wenn die Order verschwindet (verkauft,
   abgebrochen, abgelaufen), damit auch die letzten Teilverkäufe der Zeile
   zufallen. „Vorschlag wiederherstellen“ löscht sie; solange eine passende
   Order offen ist, setzt der nächste Abgleich sie wieder. Ein von Hand
   gesetztes „Nicht festgelegt“ verhindert das.
6. **Zeitpunkt:** Die automatische Verwendung entsteht im Abgleich vor dem
   Verkaufsdurchlauf. Dadurch gehen auch frühere, noch nicht zugeordnete
   Wallet-Verkäufe (Fertigstellung ≤ Verkaufsdatum) an die Zeile.
7. **Spalte „Gelistet“** zwischen „Verkauf/Einheit“ und „Prog. Gewinn“. Die
   Zelle zeigt die Units; der Tooltip zeigt den Ø Order-Preis und je Order
   Charakter, Ort, Preis, Units und Abrufzeit. Zeilen ohne Verkaufsverwendung
   und Allianzzeilen „—“, Hub-Zeilen ohne Order „0“, ganz ohne nutzbare
   Orderdaten „–“.
8. **Marktaufträge laden die Übersicht:** Beim Öffnen und nach jedem Sync
   läuft dieselbe Aktualisierung wie in der Produktionsübersicht (Abgleich,
   Bewertungskette, Übersicht laden). Bis dahin zeigen die neuen Zellen „…“,
   bei einem Fehler „–“ mit Hinweis. Nur die Sell-Tabelle ändert sich.

## B. Ist-Stand (geprüft am 04.12.2026)

- **Offene Orders:** `CharacterSyncService` liest `/characters/{id}/orders/`
  und speichert sie je Charakter als `Sourced<[ESICharacterOrderDTO]>` im
  SwiftData-`AppSetting` mit dem Schlüssel
  `AppSettingKey.openOrders(characterID:)` (`PersistenceModels.swift`), samt
  `volumeRemain`, `volumeTotal`, `price`, `issued`, `locationID` und
  aufgelöstem Ort. Gelesen werden sie in `MarketOrdersView.storedOrders` und
  über `CharacterMarketOrderOverview.build`
  (`Sources/EVENexusCore/Market/CharacterMarketOrders.swift`).
- **Orders im Logbuch:** `wallet_orders` in `trade/trade-logbook.sqlite`
  (`TradeWalletOrder`) enthält offene Orders und Orderhistorie ohne
  Restmenge; sie dient nur der Erkennung „eigene Order oder Sofortgeschäft“.
- **Wallet-FIFO:** `TradeWalletReconciler.reconcile` (Einkäufe, dann
  Marktverkäufe an Logbuch und Produktion), Produktionsseite in
  `ProductionSaleReconciliation.swift` (`ProductionSaleInflow`,
  `ProductionSaleReconciliationInput`). Hub eines Verkaufs = Orts-ID gleich
  der Hub-Orts-ID (`rolesByLocation`). Kandidatenordnung im privaten
  `SaleCandidate.precedes`. Eine Produktionszeile nimmt nur Verkäufe, wenn
  ihre wirksame Verwendung „Verkauf in <Hub>“ ist; ein Vorschlag ist nie ein
  Verkauf.
- **Produktionsübersicht:** `ProductionJobOverview.rows(input)` in
  `Sources/EVENexusCore/Industry/ProductionJobOverview.swift`;
  `projectedProfit` = realisiertes Netto + `plannedNet(openUnits, Plan-VK)` −
  Prod.-kosten. Laden in `RuntimeState.loadProductionJobOverview(context:)`,
  Aktualisierung in `ProductionJobOverviewView.refresh()` und
  `ProductionJobDataRefresh.refreshOverview`. `ProductionJobUsageChoice`
  kennt nur Handwahl oder Vorschlag.
- **Speicher der Verwendung:** `production_job_settings` in
  `trade/trade-logbook.sqlite`, Schema 6 (`TradeLogbookStore.schemaVersion`),
  Setter `setProductionJobUsage`, Abgleich `applyReconciliation`.
- **Logbuch-Kosten:** `TradeLogbookEntry.costPerUnit` (Kauf inkl. Broker bei
  Buy-Order plus Transport je Unit), eingefrorene `salesTaxRate` und
  `sellBrokerFeeRate`; der Behalte-Anteil je Verkaufsart steckt im privaten
  `keepFraction(for:)`.
- **Gebühren:** `RuntimeState.tradeHubFees(for:)` je Hub (Umsatzsteuer aus
  Accounting, Broker aus Broker Relations und Standing oder Handwert in den
  Markteinstellungen).

## C. Fachregeln

### C1. Order-Zuordnung (Allokation)

- Eingaben: nutzbare offene Sell-Orders aller Charaktere (`volumeRemain` > 0),
  Hub-Orte, offene Logbuch-Einträge (`openQuantity` > 0), Produktionszugänge
  (`ProductionSaleInflow`) mit offenen Units = Units − gespeicherte
  Verkäufe, Startdatum der Übersicht.
- Je Order in der Reihenfolge aus A3:
  - Hub-Rollen des Order-Orts; ohne Hub: keine Zuordnung, Grund „kein Hub“.
    Ein Preis, der kein gültiger ISK-Betrag ist, verteilt ebenfalls nichts
    (Grund „ungültiger Preis“, in O1 festgelegt).
  - Kandidaten gleicher Type-ID:
    - Logbuch: Ziel-Hub in den Rollen, offene Menge abzüglich schon
      gelisteter Menge > 0, Kauf ≤ `issued`.
    - Produktion: ausgeliefert, Jobstart ≥ Startdatum, Units bekannt,
      Auslieferung ≤ `issued`, offene Units abzüglich schon gelisteter > 0,
      und entweder wirksame Verwendung „Verkauf in“ einer Rolle des Orts
      oder keine Handwahl bei Vorschlag „Nicht festgelegt“.
  - Sortiert nach der gemeinsamen FIFO-Ordnung; jeder Kandidat nimmt
    höchstens seine freien Units, bis die Order verteilt ist.
  - Rest der Order = „ohne Zugang“.
- Ergebnis: Anteile je Order (Logbuch-Eintrag oder Job, Units), gelistete
  Units und Orders je Job und je Logbuch-Eintrag, sowie die Jobs ohne
  Handwahl, die Units bekommen haben, mit ihrer Hub-Rolle
  (`orderUsages`). Liegt ein Ort auf mehreren Hubs, gilt die erste Rolle in
  der Rangfolge Main, Home, Coalition.

### C2. Automatische Verwendung „aus Order“

- Läuft im Wallet-Abgleich nach dem Einkaufsdurchlauf und vor dem
  Verkaufsdurchlauf, mit der Allokation aus C1 auf dem Stand vor diesem Lauf.
- Jeder Job aus `orderUsages` bekommt „Verkauf in <Hub>“ mit Herkunft
  „aus Order“; der Verkaufsdurchlauf desselben Laufs behandelt ihn schon als
  Verkaufszeile.
- Gespeichert in derselben Transaktion wie die Verkäufe und nur, wenn die
  Zeile zu diesem Zeitpunkt keine Verwendung hat.
- Die Wallet-FIFO-Regel lautet danach: Eine Zeile nimmt Verkäufe, wenn ihre
  Verwendung von Hand oder automatisch aus einer Sell-Order auf „Verkauf in“
  steht.
- Eine Handwahl (auch „Nicht festgelegt“) ersetzt die Herkunft „aus Order“
  und wird nie automatisch geändert. „Vorschlag wiederherstellen“ löscht
  Verwendung und Herkunft.

### C3. Produktionsübersicht

- **Gelistet** = Summe der Order-Units der Zeile (≤ offene Units).
- **Netto gelistet** = Σ Order-Preis × Units × (1 − Steuer − Broker), mit den
  aktuellen Sätzen des Ziel-Hubs der Zeile.
- **Prog. Gewinn** = realisiertes Netto + Netto gelistet + Plan-VK × (offen −
  gelistet) × (1 − Steuer − Broker) − Prod.-kosten. Sind alle offenen Units
  gelistet, braucht die Zeile keinen Plan-VK.
- **Marge** = Prog. Gewinn ÷ (realisiertes Netto + Netto gelistet + Netto
  Rest).
- Tooltip „Prog. Gewinn“: realisiert, gelistet (Units zu Ø Order-Preis), Rest
  (Units zu Plan-VK), Prod.-kosten.
- Verwendung „aus Order“ wie „(Vorschlag)“ grau hinter dem Namen, Tooltip
  mit dem Grund; Sortierung nach dem bestehenden Verwendungsrang.
- „Verkauf ges.“, „Min. +10 %“ und „Verkauf/Einheit“ bleiben beim Plan-VK.
- Die Karte „Prog. Gewinn“ nutzt den neuen Zeilenwert, sonst unverändert.

### C4. Marktaufträge (Sell-Tabelle)

- **Aus Produktion / Aus Logbuch:** Units der Anteile; Tooltip nennt die Jobs
  (Datum, Charakter, Units) bzw. Einkäufe (Kaufdatum, Units) und „n ohne
  Zugang“ mit Grund.
- **Kosten/Einheit** = Σ Units × Kosten je Unit ÷ Σ Units über alle Anteile;
  Produktion: `costPerUnit` der Zeile, Logbuch: `costPerUnit` des Eintrags.
- **Pot. Gewinn** = Σ Produktionsanteile Units × (Preis × (1 − Steuer −
  Broker der Zeile) − Kosten je Unit) + Σ Logbuch-Anteile Units × (Preis ×
  Behalte-Anteil Sell-Order des Eintrags − Kosten je Unit).
- Ein unbekannter Anteil (Kosten oder Satz) macht Kosten/Einheit und Pot.
  Gewinn unbekannt („–“). Ohne Anteil „—“.
- **Kopf:** „Sell-Orders: n · Gesamtwert · Pot. Gewinn ≈ X ISK“, dazu
  „n ohne Wert“ und „n mit Units ohne Zugang“.
- Sortierung je Spalte nach dem typisierten Wert, fehlende Werte aufsteigend
  hinten und absteigend vorn, Gleichstand nach Charakter und Order-ID.
- Die Buy-Tabelle bleibt unverändert.

## D. Speicher

`trade/trade-logbook.sqlite`, **Schema 7**:

- `production_job_settings` bekommt `usage_origin TEXT NULL`: `NULL` =
  Handwahl (alle bestehenden Zeilen), `'sell-order'` = automatisch aus einer
  Sell-Order.
- `setProductionJobUsage` (Oberfläche) schreibt `NULL`; das Löschen der
  Verwendung löscht auch die Herkunft.
- `applyReconciliation(changedEntries:productionSales:archiveUsage:orderUsages:)`
  schreibt die automatischen Verwendungen in derselben Transaktion, nur wo
  `usage IS NULL`.
- Einträge, Wallet-Daten und Produktionsdaten bleiben bei der Migration
  unverändert. Ältere App-Stände öffnen die Datei danach nicht mehr.
- Die Order-Zuordnung selbst wird nicht gespeichert; offene Orders bleiben im
  bisherigen SwiftData-Speicher.

## E. Anzeige

- **Produktionsübersicht:** Spalte „Gelistet“ (A7), Tooltip „Prog. Gewinn“,
  „(aus Order)“ in der Verwendung, Hinweis über der Tabelle, wenn Orders
  einzelner Charaktere fehlen, mit Abrufzeit der ältesten genutzten Orders.
- **Marktaufträge:** Sell-Tabelle mit „Aus Produktion“, „Aus Logbuch“,
  „Kosten/Einheit“, „Pot. Gewinn“ hinter „Gesamtwert“; Kopfzeile mit der
  Summe; Lade- und Fehlerzustand nach A8.
- Alle Texte in beiden `Localizable.strings`.

## F. Checkliste

- [x] O1 Kernmodell (04.12.2026, `OpenSellOrderAllocation.swift`, 22 neue Tests)
- [x] O2 Speicher (04.12.2026, Logbuch Schema 7, 5 neue Tests)
- [x] O3 Abgleich (04.12.2026, `TradeWalletReconciler.swift`, 8 neue Tests)
- [x] O4 Laufzeit (04.12.2026, `RuntimeState`, `StoredOpenOrders.swift`, `ProductionJobDataRefresh.swift`, 5 neue Tests)
- [x] O5 Oberfläche (04.12.2026, `ProductionJobOverviewView.swift`, `MarketOrdersView.swift`, 7 neue Tests, nicht sichtgeprüft)
- [x] O6 Dokumentation und Abschluss (04.12.2026)

## G. Reihenfolge

```
O1 Kernmodell ──► O2 Speicher ──► O3 Abgleich ──► O4 Laufzeit ──► O5 Oberfläche ──► O6 Abschluss
```

Feste Reihenfolge: O1 → O2 → O3 → O4 → O5 → O6 → Ende.

Für jeden Schritt gilt: kleiner Diff mit eigenen Tests, Prüfung mit SwiftPM
und Xcode-Debug, PRODUCT.md und dev-diary.md im selben Schritt. Commits gibt
es nur auf ausdrücklichen Auftrag. Keine Planer-Quelle ist betroffen
(`Scripts/check_planner_guide.py`); `PlaceholderViews.swift` bleibt
unberührt.

## H. Prompts (einzeln kopierbar)

### Gemeinsamer Vorspann (jedem Prompt voranstellen)

> Arbeite nach AGENTS.md/CLAUDE.md. Lies vorher `git status --short --branch`,
> `git log --oneline -5` und den vorhandenen Diff; fremde Änderungen bleiben
> erhalten, stage nur eigene Pfade. Maßgeblich ist
> `Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md`. Ändere bestehende
> Rechenregeln nur, wenn der Prompt es ausdrücklich sagt. Fehlende Daten
> bleiben ausdrücklich unverfügbar und werden nie zu 0. EVE-Namen sind über
> `EVEEntityText`/`EVEItemText` kopierbar, Tabellen über den gemeinsamen Header
> oder native `Table`-Sortierung sortierbar. Neue persistente Daten nur wie in
> Abschnitt D, nie im SwiftData-Store. Keine produktiven Benutzerdaten als
> Testdaten. Neue Dateien im Xcode-Projekt eintragen. Pflege PRODUCT.md und
> dev-diary.md im selben Schritt. Prüfe mit `swift test` im Stamm und in
> `Packages/EVEStaticDataKit` sowie `xcodebuild … build` und `xcodebuild …
> test` (Debug, WORKFLOW.md). Bei Unsicherheiten oder Unklarheiten nachfragen,
> statt selbst zu entscheiden. Danach stoppen und berichten; geplant,
> implementiert, automatisch geprüft und live geprüft getrennt ausweisen. Kein
> Commit. Hake den erledigten Punkt in Abschnitt F ab und gib am Ende den
> nächsten Prompt laut Abschnitt G vollständig und kopierfertig aus,
> einschließlich dieses Vorspanns.

### O1 – Kernmodell

> Implementiere den reinen Rechenkern nach Abschnitt C1, C3 und C4, ohne
> Speicher, Abgleich, Laufzeit und UI:
>
> - Neue Datei `Sources/EVENexusCore/Trade/OpenSellOrderAllocation.swift`:
>   `OpenSellOrder` (Charakter, Order-ID, Type-ID, Ort, Preis,
>   `volumeRemain`, `issued`), Allokator nach C1 mit Ergebnis je Order
>   (Anteile Logbuch/Produktion, Rest ohne Zugang mit Grund), je Job
>   (gelistete Units und Orders), je Logbuch-Eintrag und `orderUsages`.
>   Löse die Kandidatenordnung `SaleCandidate.precedes` aus
>   `TradeWalletReconciler.swift` als gemeinsamen internen Typ heraus und
>   nutze sie in beiden; das Verhalten des Wallet-FIFO bleibt gleich.
> - `ProductionJobOverview.swift`: `ProductionJobUsageChoice` mit Herkunft
>   (Hand, aus Order, Vorschlag; `isManual` bleibt für bestehende Aufrufer
>   gleichbedeutend), `ProductionJobSettings.usageOrigin`,
>   `ProductionJobOverviewInput.listings` (Vorgabe leer), Zeilenfelder
>   `listedUnits`, `listings`, `listedNet`; Prog. Gewinn und Marge nach C3;
>   neue Spalte `.listed` in `ProductionJobOverviewColumn` mit Sortierwert.
> - `CharacterMarketOrders.swift`: Bewertung je Sell-Order nach C4
>   (`productionUnits`, `logbookUnits`, `unassignedUnits`, `costPerUnit`,
>   `potentialProfit`, Grund) und neue Komparator-Spalten mit „fehlend
>   aufsteigend hinten“.
> - `TradeLogbookEntry`: öffentlicher Netto-Anteil eines Verkaufs per eigener
>   Sell-Order (heute privates `keepFraction(for:)`), ohne Rechenänderung.
>
> Tests: neue `Tests/EVENexusCoreTests/OpenSellOrderAllocationTests.swift`
> (ältester Zugang zuerst; Logbuch vor Produktion bei gleichem Datum;
> Hub-Abgleich auch bei Hubs am selben Ort; Ort ohne Hub; Zugang nach
> `issued` zählt nicht, ohne `issued` schon; nicht ausgelieferte Jobs,
> unbekannte Units und Jobs vor dem Startdatum nehmen nicht teil; Handwahl
> anderer Hub, Weiterproduktion, Verbrauch, Allianz und Handwahl „Nicht
> festgelegt“ nehmen nicht teil, Vorschlag „Nicht festgelegt“ schon und
> erscheint in `orderUsages`; mehrere Orders teilen offene Units ohne
> Doppelnutzung; Rest ohne Zugang). `ProductionJobOverviewTests`: Prog.
> Gewinn mit gelisteten Units, ganz gelistet ohne Plan-VK, Teil gelistet,
> Marge, Sortierung `.listed`, bestehende Erwartungen ohne Listings
> unverändert. `CharacterMarketOrdersTests`: Pot. Gewinn mit Produktions- und
> Logbuch-Anteil, unbekannter Anteil macht unbekannt, Rest ohne Zugang
> bleibt außen vor, Sortierung mit fehlenden Werten. Alle bisherigen
> FIFO-Tests und der Golden Master `Tests/GoldenMaster/trade-reconciliation.json`
> bleiben grün.

→ Nächster Prompt: O2

### O2 – Speicher

> Erweitere `TradeLogbookStore` nach Abschnitt D auf Schema 7:
>
> - Migration 6 → 7 fügt `production_job_settings.usage_origin` hinzu.
> - `productionJobSettings()` liest die Herkunft; `setProductionJobUsage`
>   schreibt Handwahl (`NULL`); das Löschen der Verwendung löscht die
>   Herkunft mit.
> - `applyReconciliation` bekommt `orderUsages: [Int64: OpportunityHubRole]`
>   (Vorgabe leer) und schreibt sie in derselben Transaktion nur dort, wo
>   `usage IS NULL` ist.
>
> Tests in `ProductionJobOverviewStoreTests` und `TradeLogbookTests`: Datei
> mit Schema 6 (Einträge, Wallet, Produktionsdaten) wandert ohne Verlust auf
> 7, bestehende Verwendungen bleiben Handwahl; neuere Schemata werden
> unverändert abgelehnt; Rundlauf der Herkunft; eine inzwischen gesetzte
> Handwahl wird nie überschrieben; ein ungültiger Teil rollt die ganze
> Transaktion zurück. Dokumentiere Schema 7 in PRODUCT.md (Abschnitt
> „Handelslogbuch“) und ARCHITECTURE.md.

→ Nächster Prompt: O3

### O3 – Abgleich

> Setze Abschnitt C2 im Wallet-Abgleich um:
>
> - `ProductionSaleInflow.acceptsOrderUsage` (keine Handwahl, Vorschlag
>   „Nicht festgelegt“), gefüllt in `ProductionSaleInflow.inflows(...)`.
> - `ProductionSaleReconciliationInput.openSellOrders` (Vorgabe leer).
> - In `TradeWalletReconciler.reconcile` nach dem Einkaufsdurchlauf und vor
>   dem Verkaufsdurchlauf: Allokation aus O1, die Jobs aus `orderUsages`
>   werden für diesen Lauf Verkaufszeilen ihres Hubs.
> - `TradeReconciliationResult.orderUsages` für den Speicher aus O2.
>
> Tests in `ProductionSaleReconciliationTests`: ohne Orders ist das Ergebnis
> exakt wie bisher (Golden Master unverändert); nur Zeilen ohne Handwahl mit
> „Nicht festgelegt“ bekommen eine Verwendung; der Verkauf aus der Order im
> selben Lauf landet an der neuen Verkaufszeile; ein früherer, nicht
> zugeordneter Verkauf (Fertigstellung ≤ Verkauf) folgt; ein Logbuch-Einkauf
> gleichen Datums geht vor; Ausschlüsse halten; ein zweiter Lauf ändert
> nichts.

→ Nächster Prompt: O4

### O4 – Laufzeit

> Verdrahte den Kern in der App:
>
> - Gemeinsamer Decoder der gespeicherten offenen Orders (heute
>   `MarketOrdersView.storedOrders`), genutzt von `MarketOrdersView` und
>   `TradeReconciliationInputs.load` (`ProductionJobDataRefresh.swift`), mit
>   Zustand je Charakter.
> - `RuntimeState.reconcileTradeLogbook` reicht die Orders als
>   `openSellOrders` durch und übergibt `result.orderUsages` an
>   `applyReconciliation`.
> - Die Hub-Ortszuordnung des Abgleichs wird ein Helfer, den auch
>   `loadProductionJobOverview` nutzt. Dort: Allokation aus O1 mit den
>   Logbuch-Einträgen nach dem Abgleich, `input.listings`, neue Runtime-Werte
>   für die Allokation, die Bewertung je Order und die Order-Zustände der
>   Charaktere.
> - Die Aktualisierung aus `ProductionJobOverviewView.refresh()` (Kontext,
>   Abgleich, Laden, Bewertungskette) wandert in `ProductionJobDataRefresh`,
>   damit die Marktaufträge sie nutzen.
>
> Tests in `ProductionJobOverviewRuntimeTests` mit eigener Fixture: offene
> Order + Job ohne Handwahl → nach dem Abgleich „Verkauf in <Hub>“ aus
> Order, Zeile mit „Gelistet“ und Prog. Gewinn zum Order-Preis; Handwahl
> bleibt; Charakter ohne Orderberechtigung erscheint im Zustand; unlesbare
> Jobhistorie → keine Verwendung aus Order.

→ Nächster Prompt: O5

### O5 – Oberfläche

> Baue die Anzeige nach Abschnitt E:
>
> - `ProductionJobOverviewView.swift`: Spalte „Gelistet“ mit Tooltip,
>   Tooltip „Prog. Gewinn“, „(aus Order)“ in der Verwendung, Hinweis für
>   fehlende Orderdaten.
> - `MarketOrdersView.swift`: vier neue Spalten der Sell-Tabelle mit
>   Tooltips, Summe im Kopf mit „n ohne Wert“ und „n mit Units ohne Zugang“,
>   Lade- und Fehlerzustand; Aktualisierung über den Helfer aus O4 beim
>   Öffnen und nach jedem Sync. Beachte
>   `Documentation/GESCHWINDIGKEIT_2026-11-13.md`.
> - Alle Texte in beiden `Localizable.strings`.
>
> Tests: `ProductionJobOverviewViewTests` und `MarketOrdersViewTests` (jede
> neue Zeichenkette in beiden Sprachen, Spaltentitel, Formatierung);
> `MarketStockHistoryLinkTests` und `PlannerBuildLinkTests` bleiben grün.
> Sichtprüfung nur mit isolierter Testdatenkopie, eigene App-Instanz per PID
> beenden.

→ Nächster Prompt: O6

### O6 – Dokumentation und Abschluss

> Schließe die Reihe ab:
>
> - PRODUCT.md: Produktionsübersicht (Gelistet, Prog. Gewinn, Verwendung aus
>   Order), Marktaufträge (neue Spalten, Kopf), Handelslogbuch (Schema 7,
>   geänderte FIFO-Regel „von Hand oder aus Order“).
> - ARCHITECTURE.md (Datenfluss Sync → Orders → Abgleich → Übersicht und
>   Marktaufträge), PROJECT_STATE.md, ROADMAP.md (nach „Umgesetzt, Abnahme
>   offen“), Status oben in diesem Plan, Abschnitt F.
> - Vollständiger Testlauf und Xcode-Debug; Ergebnis im dev-diary.
> - Ergänze Abschnitt J um Prüfpunkte, die sich in O1–O5 ergeben haben.

→ Ende der Reihe.

## I. Grenzen und Risiken

- Orders und Wallet stammen aus dem letzten Sync; zwischen zwei Syncs kann
  „Gelistet“ hinter dem Spiel zurückliegen.
- Die Zuordnung ist eine FIFO-Annahme; welche Ware physisch in der Order
  liegt, verrät ESI nicht.
- Relist- und Änderungsgebühren fehlen; der Broker rechnet zum aktuellen
  Satz, nicht zum tatsächlich gezahlten Betrag.
- Orders an Orten ohne konfigurierten Hub und Corporation-Orders bleiben
  außen vor.
- Eine automatische Verwendung bleibt nach dem Ende der Order bestehen;
  ein Produkt, das danach anders genutzt wird, muss von Hand umgestellt
  werden.
- Ältere App-Stände können die Logbuchdatei ab Schema 7 nicht mehr öffnen.

## J. Owner-Testleitfaden

Live-Abnahme mit echten Orders, Jobs und Wallet-Daten in der eigenen App.
Vorher den Stand sichern (Daten & Einstellungen → Allgemein → Sicherung).
Beim ersten Start wandert das Handelslogbuch auf Schema 7. Ergebnisse je
Punkt bitte mit „i. O.“ oder Befund melden.

1. Ein ausgeliefertes Produkt ohne Handwahl („Nicht festgelegt“) am Home Hub
   per Sell-Order einstellen, Charakter-Sync. Die Zeile zeigt „Verkauf in
   Home Hub (aus Order)“, „Gelistet“ mit der Order-Menge und Prog. Gewinn zum
   Order-Preis (Tooltip prüfen).
2. Eine Zeile mit Handwahl „Weiterproduktion“ oder „Nicht festgelegt“ bleibt
   trotz passender Order unverändert.
3. Mehrere Jobs desselben Produkts: Die Order-Menge geht an die ältesten
   Jobs; ein älterer Logbuch-Einkauf desselben Items am selben Hub geht vor.
4. Nach einem Teilverkauf und Sync wandert die Menge von „Gelistet“ zu
   „Verkauft“; Real Gewinn passt.
5. Marktaufträge: Die Sell-Order zeigt „Aus Produktion“, „Aus Logbuch“,
   Kosten/Einheit und Pot. Gewinn; der Kopf summiert. Eine Order mit mehr
   Units als offen zeigt den Rest als „ohne Zugang“.
6. Eine Order an einem Ort ohne konfigurierten Hub bleibt ohne Zuordnung.
7. „Vorschlag wiederherstellen“ an einer Zeile „aus Order“: Solange die Order
   offen ist, setzt der nächste Abgleich sie wieder; ein von Hand gesetztes
   „Nicht festgelegt“ bleibt.

**Ergänzt nach O1–O5** (diese Punkte ersetzen zugleich die ausgelassene
Sichtprüfung):

8. Erster Start mit diesem Stand: Das Handelslogbuch öffnet ohne Hinweis;
   bisher gewählte Verwendungen stehen ohne „(aus Order)“ unverändert da.
9. Tooltip „Gelistet“: Ø Order-Preis, je Order Charakter, Station, Units und
   Preis sowie der Abrufzeitpunkt stimmen mit dem Spiel überein. Zeilen
   „Verkauf in“ ohne Order zeigen 0, Weiterproduktion und Verbrauch „—“.
10. Tooltip „Prog. Gewinn“: realisiertes Netto, Gelistet, Rest zum Plan-VK
    und Prod.-kosten ergeben den angezeigten Wert. Ist alles gelistet, steht
    auch ohne Hub-Scan ein Prog. Gewinn.
11. Eine Wahl von Hand an einer Zeile „(aus Order)“ (Kästchen und Leiste)
    entfernt die Kennzeichnung und bleibt nach dem nächsten Sync.
12. Ein Charakter ohne Orderberechtigung (oder vor seinem ersten Sync): Über
    der Tabelle der Produktionsübersicht steht der Hinweis mit seinem Namen.
13. Marktaufträge öffnen: Die vier neuen Zellen zeigen kurz „…“ mit
    Laufhinweis, dann Werte. Die Tooltips von „Aus Produktion“ und „Aus
    Logbuch“ nennen Fertigstellung, Charakter bzw. Kaufdatum, Units und
    Kosten. Die Buy-Tabelle ist unverändert.
14. Jede der vier neuen Spalten sortiert, erneuter Klick kehrt die Richtung
    um; fehlende Werte stehen aufsteigend hinten.
15. Reaktion der App beim Öffnen der Marktaufträge: Die Aktualisierung läuft
    wie beim Öffnen der Produktionsübersicht (Abgleich und Bewertungskette);
    bitte melden, wenn das spürbar bremst.

**Von Claude festgelegt, zur Bestätigung:** die Punkte 1–8 in Abschnitt A und
die Punkte unter „Von Claude festgelegt“ der dev-diary-Einträge O1–O5
(04.12.2026).
