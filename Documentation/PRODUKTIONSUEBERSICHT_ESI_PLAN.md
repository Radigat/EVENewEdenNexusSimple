# Plan: Produktionsübersicht aus ESI-Industriejobs

Stand: 04.12.2026 · Status: **P1 bis P7 implementiert und automatisch
geprüft**, die Reihe ist abgeschlossen. Sichtprüfung nur mit isolierten
Testdaten; Live- und Eigentümerabnahme offen (Abschnitt J). Das tatsächliche
Verhalten beschreibt [PRODUCT.md](../PRODUCT.md), Abschnitt
„Produktionsübersicht“.

Nachtrag 05.12.2026: Die Überarbeitung der Industriejobs ändert die Regeln
zu Logistik (konfigurierte Produktionsstruktur zählt als Home Hub),
Allianzgebühr (öffentliche Vertragsgebühr des Home Hubs, sonst 0 %) und
Verkauf ges./Steuer/Broker (verkaufte Einheiten laut Wallet). Neu sind die
Gruppe „Abgeschlossen“ und das Menü „Spalten“. Maßgeblich ist
[DECISIONS.md](Consolidation/DECISIONS.md), Eintrag vom 05.12.2026.

Die Produktionsübersicht zeigt heute nur Zeilen, die „Produktion erfassen“ im
Planer schreibt. Der Eigentümer möchte dort stattdessen die echten
Produktionen aus der ESI sehen. Damit die Übersicht stimmt, wird jedes Produkt
wie ein Einkauf im Handelslogbuch einer Verwendung zugeordnet: Verkauf,
Weiterproduktion oder Verbrauch. Verkäufe kommen automatisch aus der Wallet.

## A. Entscheidungen des Eigentümers (03.12.2026)

Alle Punkte per Rückfrage beantwortet; die Begründungen stehen in
[DECISIONS.md](Consolidation/DECISIONS.md), Abschnitt „03.12.2026: Industrie –
Produktionsübersicht aus ESI-Jobs“.

| Thema | Entscheidung |
|---|---|
| Bisherige Planerzeilen | bleiben unverändert in der umschaltbaren Ansicht „Planer-Archiv“ (Bearbeiten, Verkaufsbelege, Doppelklick in den historischen Plan). „Produktion erfassen“ und die Tafel „Letzte fünf Produktionen“ im Planer entfallen. |
| Zeilen | eine Zeile je ESI-Job |
| Umfang | Fertigung und Reaktion (ausgeliefert, laufend, pausiert, fertig) sowie Erfindung und Kopieren als eigene Zeilen. Keine Corporation-Jobs, keine ME/TE-Forschung, keine abgebrochenen oder zurückgesetzten Jobs. |
| Verwendungen | Verkauf in Main Hub, Home Hub, Coalition Hub; Verkauf an Allianz; Weiterproduktion; Verbrauch; Nicht festgelegt |
| Vorbelegung | Vorschlag „Weiterproduktion“, wenn das Produkt laut SDE Material oder Blaupause eines später gestarteten eigenen Jobs oder Material eines aktiven Plans ist, sonst „Nicht festgelegt“. Eine Handwahl wird nie automatisch überschrieben. |
| Handwahl „Nicht festgelegt“ | ist eine feste Handwahl; „Vorschlag wiederherstellen“ löscht die Handwahl |
| Materialkosten | Eigenkosten der Kette (eingefrorene Bewertung `ownMaterialValue`); Marktwert im Tooltip |
| Laufende Jobs | vorläufig zum Starttag-Preis bewertet und mit „~“ markiert; eingefroren wird wie heute erst bei Auslieferung |
| Erfindung und Kopieren | Erfindung: Erfindungsinputs laut SDE zum 30-Tage-Preis am Starttag; Kopieren: nur Jobkosten |
| Plan-VK | aktueller bester Sell am Ziel-Hub (live); ohne Hub-Scan in der Sitzung der letzte Marktbestand-Punkt (Hinweis und Zeit im Tooltip); ein Handpreis hat Vorrang und bleibt; Allianz nur von Hand |
| Logistik | Ausgangstransport vom Produktionssystem zum Ziel-Hub nach Volumen aus den Logistik-Einstellungen; ohne Strecke „—“ mit Hinweis; Handwert möglich |
| Allianzgebühr | 0 % wie die Planer-Annahme, je Zeile änderbar; echte Vertragsgebühren aus dem Journal mindern den realen Erlös, wenn sie dem Vertrag zuordenbar sind |
| Verkäufe | automatisch aus der Wallet, von Hand korrigierbar |
| Vorrang Logbuch/Produktion | gemeinsames FIFO: ein neuer Verkauf geht an den ältesten offenen Zugang (Kaufdatum bzw. Fertigstellung) des passenden Ziel-Hubs |
| Verträge | Verträge mit genau einer Item-Sorte gehen automatisch nur an Zeilen mit Verwendung „Verkauf an Allianz“; sonst „Nicht zugeordnete Verkäufe“ |
| Lösen einer Zuordnung | der Verkauf wird von der Automatik für Produktionen ausgeschlossen und wartet auf Handzuordnung |
| Real Gewinn | Nettoerlös der zugeordneten Verkäufe minus **volle** Prod.-kosten (wie die heutige Übersicht) |
| Startdatum | einstellbar wie der Logbuch-Importbeginn, Vorgabe 20.11.2026, bezogen auf den **Jobstart** |
| System | die Jobhistorie speichert ab Schema 7 System und Anlagenname aus dem Sync; ältere Jobs zeigen den Anlagennamen, Logistik „—“ mit Hinweis |
| Ansicht | wie die Produktionsstatistik: Filter Charakter, Zeitraum, „Anzeigen“; alle Zeilen auf einer Seite, über alles sortierbar |
| Summenkarten | nur ausgelieferte Verkaufszeilen innerhalb von Charakter und Zeitraum; Zusatz „+ n laufend“ |
| Umsetzung | als Prompt-Reihe P1–P7 |

Von Claude festgelegt (zur Abnahme):

- Speicher der Benutzerdaten in `trade/trade-logbook.sqlite` (Schema 5) statt
  in der Jobhistorie, weil das gemeinsame FIFO Logbuch- und
  Produktionsverkäufe in einer Transaktion schreiben muss (beide Dateien laufen
  im WAL-Modus; eine Transaktion über zwei Dateien ist dann nicht atomar). Die
  Jobhistorie bleibt „ESI-Fakten plus eingefrorene Bewertungen“.
- Der Vorschlag wird live berechnet und nicht gespeichert; gespeichert wird
  nur die Handwahl. Ein Vorschlag ist nie „Verkauf“ und berührt das FIFO nicht.
- Bei gleichem Zugangsdatum geht ein Logbuch-Eintrag vor einer Produktion,
  danach entscheidet die ID. Ohne Produktionszeilen bleibt die heutige
  Reihenfolge des Logbuchs exakt erhalten.
- Die Broker-Gebühr eines zugeordneten Marktverkaufs wird bei der Zuordnung
  eingefroren (folgt aus „gespeicherte Zuordnungen ändern sich nie“).
- Eigenes Raster wie im Handelslogbuch statt nativer `Table`, weil Kontrollkästchen
  mit Umschalt-Bereichsauswahl und etwa 27 Spalten nötig sind.
- Statusrang Läuft < Pausiert < Fertig < Ausgeliefert; ein `active`-Job nach
  seinem Ende zählt als Fertig.
- Verwendungsrang Main, Home, Coalition, Allianz, Weiterproduktion, Verbrauch,
  Nicht festgelegt.

## B. Ist-Stand (geprüft am 03.12.2026)

- **ESI-Jobs:** Jeder Charakter-Sync liest
  `/characters/{id}/industry/jobs/?include_completed=true`
  (`CharacterSyncService.swift`, `resolvedIndustryJobs`). Anlagen werden nur
  mit Namen aufgelöst (`UniverseNameService` für Stationen,
  `PlayerStructureSearchService` für Strukturen); das System wird verworfen.
- **Jobhistorie:** `IndustryJobHistoryStore`, eigene Datei
  `industry/industry-job-history.sqlite`, Schema 6 (`industry_jobs`,
  `job_valuations`, `job_blueprint_copy_costs`). Ein Job wird über die Job-ID
  einmal geführt und nie gelöscht. Bewertet werden nur ausgelieferte
  Fertigungs- und Reaktionsjobs, und nur beim Öffnen der Produktionsstatistik
  (`ProductionStatisticsView.load()`).
- **Bewertung:** `ProductionJobValuator`, `ProductionOwnCostResolver`,
  `ProductionBlueprintCopyCostValuator` in `ProductionStatistics.swift`;
  Laufzeit in `RuntimeState.valueProductionStatisticsJobs` und
  `valueProductionStatisticsBlueprintCopies`.
- **Heutige Übersicht:** `ProductionBookViews.swift` (`ProductionBookView`,
  `ProductionOverviewGrid`, 100 Zeilen je Seite), Rechnung
  `ProductionOverviewCalculation` in `ProductionOverview.swift`, Zeilen aus
  `PlannerPersistenceController.recordProductionOverview` (SwiftData
  `StoredProductionOverviewRow`).
- **Handelslogbuch:** `TradeLogbookStore` (Schema 4, mit Wallet-Transaktionen,
  Journal, Orders und Vertragspositionen), FIFO in `TradeWalletReconciler`
  (nur Marktverkäufe), Sammelzuordnung in `TradeLogbookView`
  (`TradeLogbookSelection`, nur `UUID`).
- **Verkaufsbelege:** `ProductionSaleDetector` schlägt Markt-, Vertrags- und
  Überweisungsbelege für Planerzeilen vor; Zuordnungen liegen im
  `StoredConsolidationWorkspace`. Das Logbuch überspringt bereits belegte
  Units (`productionSaleQuantities`), der Detektor kennt umgekehrt nur
  Markt-Zuordnungen des Logbuchs.
- **Logistik:** `RuntimeState.tradeTransportBasis(for:)` und
  `TradeCalculator.transportQuote` (genutzt vom Logbuch).
- **Allianzgebühr im Planer:** Handrate, sonst bestätigter öffentlicher
  Vertragsgebührensatz des Übergabe-Hubs, sonst 0 %
  (`PlannerAllianceSaleInput.feeRate`). PRODUCT.md nennt dort fälschlich
  2 %; P7 korrigiert die Doku.

## C. Fachregeln

### C1. Zeilen und Einheiten

- Eine Zeile je Job aus der Jobhistorie mit Aktivität Fertigung, Reaktion,
  Erfindung oder Kopieren, Status `active`, `paused`, `ready` oder
  `delivered`, Jobstart am oder nach dem Startdatum.
- Einheiten:
  - Fertigung und Reaktion: Runs × Ausbringung je Run laut aktivem SDE
    (`ProductionStatisticsOutputTable`).
  - Erfindung: erfolgreiche Runs (erfundene Kopien); bei laufender Erfindung
    unbekannt.
  - Kopieren: Runs (Anzahl Kopien).
  - Unbekannt bleibt „–“, nie 0. Zeilen mit unbekannten Einheiten nehmen nicht
    am FIFO teil.
- ME: bei ausgelieferter Fertigung aus der Bewertung (Quelle im Tooltip), bei
  laufender aus dem Blueprint-Snapshot, sonst die Hammer-Vorgabe als Vorgabe
  markiert; Reaktion und Erfindung „—“; Kopieren die ME des Originals.
- TE: aus dem aktuellen Blueprint-Snapshot (Tooltip: „aktueller Stand“), sonst
  „–“; Reaktion und Erfindung „—“.
- System: gespeichertes System der Jobhistorie, sonst konfigurierte Struktur
  mit dieser Struktur-ID, sonst Hub-Station, sonst Anlagenname mit Hinweis
  „System nicht zugeordnet“.

### C2. Verwendung und Vorschlag

- Wirksame Verwendung = Handwahl ?? Vorschlag.
- Vorschlag (rein, live): Ein Job J mit Produkt P wird „Weiterproduktion“,
  wenn ein anderer eigener, nicht abgebrochener Job K später startet und P als
  Material (Fertigung/Reaktion laut SDE) oder als Blaupause (Fertigung,
  Erfindung, Kopieren) nutzt, oder wenn P Material eines aktiven Plans ist
  (`TradePlannerMaterials.typeIDs`). Sonst „Nicht festgelegt“.
- Sammelzuordnung wie im Logbuch: nur ausgewählte, sichtbare Zeilen ändern
  sich; ein Filterwechsel leert die Auswahl; alles in einer Transaktion.
- Wechselt eine Zeile mit zugeordneten Verkäufen von „Verkauf“ weg, bleiben
  die Zuordnungen erhalten, die offenen Units werden 0, und die Zeile zeigt
  einen Hinweis.

### C3. Kosten

| Spalte | Regel |
|---|---|
| Material | eingefrorener `ownMaterialValue` der aktuellen Regelversion; Tooltip `materialValue`. Laufend: vorläufig im Speicher berechnet, „~“. Erfindung: Erfindungsinputs laut SDE × Versuche zum 30-Tage-Preis am Starttag, ohne Decryptor (ESI nennt ihn nicht; Hinweis). Kopieren: „—“. |
| Install. | ESI-Feld `cost` des Jobs |
| BPO/BPC | Fertigung: eingefrorene `job_blueprint_copy_costs` (bei fehlendem Angebot Warnsymbol); laufend vorläufig; sonst „—“ |
| Logistik | Ausgangstransport vom Produktionssystem zum Ziel-Hub nach Volumen und Plan-VK als Sicherheit (`TradeCalculator.transportQuote` mit `tradeTransportBases`). Gleicher Ort = 0. Ohne System oder Strecke „—“ mit Hinweis. Allianz 0. Handwert hat Vorrang. Weiterproduktion und Verbrauch „—“. |
| Steuer, Broker | aktuelle effektive Sätze des Ziel-Hubs (`tradeHubFees`). Allianz: Steuerspalte = Allianzgebühr der Zeile (Vorgabe 0 %), Broker nicht anwendbar. |
| Prod.-kosten, Kosten/Unit, Verkauf ges., Min. +10 % | `ProductionOverviewCalculation` unverändert |

Fehlt ein Kostenbestandteil, bleibt die Summe unbekannt („–“), nie eine
Teilsumme.

### C4. Verkauf und Gewinn

- **Verkauf/Unit (Plan-VK):** Handpreis, sonst bester Sell am Ziel-Hub aus dem
  Hub-Scan der Sitzung, sonst vom letzten Marktbestand-Punkt (kursiv, Tooltip
  mit Zeit). Allianz nur von Hand.
- **Verkauft:** Summe der zugeordneten Mengen.
- **Nettoerlös eines Verkaufs:** Markt = Brutto − gezahlte Steuer (Anteil aus
  dem Journal, sonst Satz) − eingefrorener Broker; Vertrag = Vertragsbetrag
  anteilig − zuordenbare Vertragsgebühr; Überweisung = Betrag.
- **Real Gewinn** = Σ Nettoerlös − volle Prod.-kosten.
- **Prog. Gewinn** = Σ Nettoerlös + Plan-VK × offene Units × (1 − Steuer −
  Broker) − Prod.-kosten. **Marge** = Prog. Gewinn ÷ (realisierter +
  geplanter Nettoerlös).
- Zeilen ohne Verkaufsverwendung zeigen in allen Verkaufs- und Gewinnspalten
  „—“. Laufende Zeilen zeigen ihre Werte vorläufig mit „~“.

### C5. Gemeinsames FIFO

- Läuft in jedem Logbuch-Abgleich (nach dem Charakter-Sync, im Logbuch und in
  der neuen Ansicht).
- **Marktverkäufe**, in der Reihenfolge Datum, Charakter, Transaktion:
  - Restmenge = Menge − Archivbelege − Logbuch-Verkäufe − gespeicherte
    Produktionsverkäufe.
  - Kandidaten: offene Logbuch-Einträge (wie heute, ab Logbuch-Importbeginn) und
    offene Produktionszeilen (ab Produktionsstart, nicht ausgeschlossen) mit
    gleicher Type-ID, Verwendung „Verkauf in Hub“ passend zum Verkaufsort und
    Fertigstellung ≤ Verkaufsdatum.
  - Sortierung: Zugangsdatum, dann Logbuch vor Produktion, dann ID.
- **Verträge mit genau einer Item-Sorte** (nach Produktionsstart): FIFO nur an
  Zeilen mit Verwendung Allianz.
- **Mehrsorten-Verträge, Verträge ohne gespeicherte Positionen, Überweisungen
  fremder Charaktere:** nie automatisch; Liste „Nicht zugeordnete Verkäufe“.
- Gespeicherte Zuordnungen ändern sich nie; ein zweiter Lauf fügt nichts
  hinzu. „Lösen“ trägt den Verkauf in die Ausschlussliste ein.
- Eine ausgeschlossene Buchung („Lösen“, „Keine Produktion“) nimmt am ganzen
  gemeinsamen FIFO nicht teil, auch nicht am Logbuch. Sie bleibt in „Nicht
  zugeordnete Verkäufe“ als ausgeschlossen markiert und ist von Hand
  zuordenbar (Eigentümerentscheid 04.12.2026).
- Vertragsgebühr: negative `contract_brokers_fee` und `contract_sales_tax`
  des Verkäufers mit derselben Vertrags-ID (ESI-Ref-Typen 72 und 73 tragen
  die Vertrags-ID), anteilig je Unit; Kaution und Erstattung zählen nicht.
  Eine Sammelbuchung `contract_deposit_sales_tax` macht die Gebühr unbekannt,
  Netto und Real Gewinn zeigen dann „—“ (Eigentümerentscheid 04.12.2026).
- Buchungen ohne Units je Sorte (Mehrsorten-Vertrag, Vertrag ohne
  Positionen, Überweisung) gehen von Hand als Ganzes an eine Zeile; danach
  erscheinen sie nicht mehr in der Liste.
- Gegenrichtung: Die Verkaufsbelege des Archivs bieten keine Units an, die
  ESI-Zeilen genommen haben (Markt und Journal).
- Ist die Jobhistorie nicht lesbar, werden Einkäufe trotzdem importiert; der
  Verkaufsdurchlauf wartet mit Hinweis, damit keine Verkäufe dauerhaft falsch
  beim Logbuch landen.

### C6. Startdatum, Filter, Karten, Sortierung

- Startdatum in `trade_settings` (`production-overview-start`), Vorgabe
  20.11.2026 00:00 UTC; Bezug ist der Jobstart.
- Filter Charakter und Zeitraum wie in der Produktionsstatistik; „Anzeigen“:
  Alle (Vorgabe), Verkauf (alle Hubs und Allianz), Weiterproduktion, Verbrauch,
  Nicht festgelegt, Laufend (nach Status).
- Karten: Produktionen, Einheiten, Prog. Gewinn, Realer Gewinn über
  ausgelieferte Verkaufszeilen in Charakter und Zeitraum, unabhängig von
  „Anzeigen“; bekannte Werte summiert, mit Zusatz „n ohne Wert“ und
  „+ n laufend“.
- Sortierung nach typisiertem Wert, Fehlendes aufsteigend zuletzt,
  Job-ID als letzter Schlüssel; Status und Verwendung nach Rang (Abschnitt A).

## D. Speicher

### D1. `trade/trade-logbook.sqlite`, Schema 5

Nur neue Tabellen, kein `ALTER` an bestehenden:

```sql
CREATE TABLE IF NOT EXISTS production_job_settings (
  job_id INTEGER PRIMARY KEY,
  usage TEXT,                 -- NULL = keine Handwahl
  planned_unit_price REAL,    -- NULL = bester Sell
  logistics_cost_total REAL,  -- NULL = Streckenschätzung
  alliance_fee_rate REAL,     -- NULL = 0 %-Annahme
  updated_at REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS production_job_sales (
  id TEXT PRIMARY KEY,
  job_id INTEGER NOT NULL,
  source TEXT NOT NULL,       -- market | contract | transfer | manual
  character_id INTEGER, reference_id INTEGER, contract_id INTEGER,
  sold_at REAL NOT NULL,
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  gross_amount REAL NOT NULL,
  sales_tax_paid REAL, broker_fee REAL, contract_fee REAL,
  kind TEXT, kind_source TEXT,
  assignment TEXT NOT NULL,   -- fifo | manual
  created_at REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS production_sale_exclusions (
  source TEXT NOT NULL, character_id INTEGER NOT NULL,
  reference_id INTEGER NOT NULL, created_at REAL NOT NULL,
  PRIMARY KEY (source, character_id, reference_id)
);
```

Dazu Indizes auf `production_job_sales(job_id)` und
`(source, character_id, reference_id)`. `applyReconciliation` schreibt
Logbuch-Einträge und Produktionsverkäufe in einer Transaktion und prüft je
Wallet-Referenz, dass Logbuch, Produktion und Archiv zusammen höchstens die
Transaktionsmenge nutzen. Eine neuere Schema-Version wird unverändert
abgelehnt (vorhandene Regel). Hinweis: Ältere App-Stände können die Datei ab
Schema 5 nicht mehr öffnen. Schema 6 (P3, 04.12.2026) ergänzt
`production_job_sales.contract_fee_unknown INTEGER NOT NULL DEFAULT 0` für
Vertragsverkäufe mit unbekannter Gebühr.

### D2. `industry/industry-job-history.sqlite`, Schema 7

- `industry_jobs` bekommt `solar_system_id` und `facility_name` (ESI-Fakten,
  Upsert mit `COALESCE`, ein bekannter Wert wird nie durch `NULL` ersetzt).
- `job_valuations` nimmt auch Erfindungsjobs auf (nur Materialwert).
- Der Sync löst Anlagen über `MarketOrderLocationService` auf (Name und System
  für Stationen und Strukturen) statt nur über Namen.

## E. Anzeige

- Seite „Produktionsübersicht“ mit Umschalter „ESI-Jobs | Planer-Archiv“
  (Vorgabe ESI). Das Archiv ist die heutige Ansicht unverändert; die
  Schaltfläche „Verkaufsbelege“ erscheint nur dort.
- Kopf: Filter, Startdatum („Jobs ab“), vier Karten.
- Raster mit Spalten: ☐, Datum (Fertigstellung; laufend das erwartete Ende
  kursiv), Status, Charakter, Produkt, Runs, ME, TE, System, Einheiten,
  Material, Install., Logistik, BPO/BPC, Steuer, Broker, Prod.-kosten, Verkauf
  ges., Kosten/Unit, Min. +10 %, Verkauf/Unit, Prog. Gewinn, Marge, Verkauft,
  Real Gewinn, Verwendung.
- Produkt über `EVEItemText` (Kurve und Hammer automatisch), Charakter und
  System über `EVEEntityText`.
- Auswahlleiste: „n ausgewählt · Verwendung festlegen:“ Weiterproduktion,
  Verbrauch, Menü „Verkauf in …“ (Main, Home, Coalition, Allianz), Nicht
  festgelegt, Vorschlag wiederherstellen, Auswahl leeren.
- Bearbeitbar per Klick: Plan-VK, Logistik, Allianzgebühr (in der
  Steuerspalte der Allianzzeilen, Eigentümerentscheid 04.12.2026).
- Startsortierung: Datum, neueste zuerst (Eigentümerentscheid 04.12.2026).
- „Verkauft“-Popover: Zuordnungen (Datum, Quelle, Charakter, Menge, Brutto,
  Steuer, Broker, Netto, fifo/manuell), „Lösen“, „Manueller Verkauf“.
- Panel „Nicht zugeordnete Verkäufe“ mit „Zuordnen“ und „Keine Produktion“.
- Planer: „Produktion erfassen“ und „Letzte fünf Produktionen“ entfallen;
  Info-Panel nachgeführt.

## F. Checkliste

- [x] P1 Kernmodell (03.12.2026, `ProductionJobOverview.swift`, 22 Tests)
- [x] P2 Speicher (04.12.2026, Logbuch Schema 5, Jobhistorie Schema 7, 17 Tests)
- [x] P3 Gemeinsames FIFO und Verkaufsbelege (04.12.2026, `ProductionSaleReconciliation.swift`, Logbuch Schema 6, 16 Tests)
- [x] P4 Laufzeit (04.12.2026, `RuntimeState`, `ProductionJobDataRefresh.swift`, 8 Tests)
- [x] P5 Oberfläche (04.12.2026, `ProductionJobOverviewView.swift`, `CheckboxRangeSelection.swift`, 6 Tests, Sichtprüfung isoliert)
- [x] P6 Planer aufräumen (04.12.2026, Info-Panel nachgeführt)
- [x] P7 Dokumentation und Abschluss (04.12.2026)

## G. Reihenfolge

```
P1 Kernmodell ──► P2 Speicher ──► P3 FIFO ──► P4 Laufzeit ──► P5 Oberfläche
                                                         └──► P6 Planer
P5 + P6 ──► P7 Abschluss
```

Feste Reihenfolge: P1 → P2 → P3 → P4 → P5 → P6 → P7 → Ende.

Für jeden Schritt gilt: kleiner Diff mit eigenen Tests, Prüfung mit SwiftPM
und Xcode-Debug, PRODUCT.md und dev-diary.md im selben Schritt. Commits gibt
es nur auf ausdrücklichen Auftrag.

## H. Prompts (einzeln kopierbar)

### Gemeinsamer Vorspann (jedem Prompt voranstellen)

> Arbeite nach AGENTS.md/CLAUDE.md. Lies vorher `git status --short --branch`,
> `git log --oneline -5` und den vorhandenen Diff; fremde Änderungen bleiben
> erhalten, stage nur eigene Pfade. Maßgeblich ist
> `Documentation/PRODUKTIONSUEBERSICHT_ESI_PLAN.md`. Ändere bestehende
> Rechenregeln nur, wenn der Prompt es ausdrücklich sagt. Fehlende Daten
> bleiben ausdrücklich unverfügbar und werden nie zu 0. EVE-Namen sind über
> `EVEEntityText`/`EVEItemText` kopierbar, Tabellen über den gemeinsamen Header
> sortierbar. Neue persistente Daten nur in den in Abschnitt D genannten
> SQLite-Dateien, nie im SwiftData-Store. Keine produktiven Benutzerdaten als
> Testdaten. Neue Dateien im Xcode-Projekt eintragen. Pflege PRODUCT.md und
> dev-diary.md im selben Schritt. Prüfe mit `swift test` im Stamm und in
> `Packages/EVEStaticDataKit` sowie `xcodebuild … build` und `xcodebuild …
> test` (Debug, WORKFLOW.md). Bei Unsicherheiten oder Unklarheiten nachfragen,
> statt selbst zu entscheiden. Danach stoppen und berichten; geplant,
> implementiert, automatisch geprüft und live geprüft getrennt ausweisen. Kein
> Commit. Hake den erledigten Punkt in Abschnitt F ab und gib am Ende den
> nächsten Prompt laut Abschnitt G vollständig und kopierfertig aus,
> einschließlich dieses Vorspanns.

### P1 – Kernmodell

> Implementiere in `EVENexusCore` die neue Datei
> `Sources/EVENexusCore/Industry/ProductionJobOverview.swift` als reinen
> Rechenkern nach Abschnitt C1 bis C4 und C6, ohne Speicher, Laufzeit und UI:
>
> - `ProductionJobUsage` (Fälle aus Abschnitt A, `storageValue`, `sortRank`,
>   `isSale`), `ProductionJobKind`, `ProductionJobStatus.resolve(_:now:)`.
> - `ProductionJobOverview.units` über `ProductionStatisticsOutputTable`.
> - `ProductionJobUsageSuggester` nach C2 (Eingabe: Jobs, Ausgabetabelle,
>   Materialien aktiver Pläne).
> - `ProductionFacilityResolver` nach C1 (gespeichertes System, konfigurierte
>   Struktur aus `ProductionBasis`, Hub-Station, Anlagenname).
> - `ProductionJobOverview.rows(input)`: Zeile mit Kennzahlen; Prod.-kosten,
>   Kosten/Unit, Verkauf ges. und Min. +10 % über das unveränderte
>   `ProductionOverviewCalculation`; Real Gewinn, Prog. Gewinn und Marge
>   walletbasiert nach C4; „—“ ohne Verkaufsverwendung; „~“ für vorläufige
>   Werte.
> - Filter nach C6, Karten-Summary und `ProductionJobOverviewSorter`.
>
> Tests in der neuen `Tests/EVENexusCoreTests/ProductionJobOverviewTests.swift`:
> Einheiten je Art und unbekannt bleibt unbekannt; Statusrang und `active`
> nach Ende; Vorschlag (späterer Job, Blaupause, aktiver Plan, Handwahl
> gewinnt, auch „Nicht festgelegt“ von Hand); Start-, Zeitraum- und
> Anzeigenfilter; Kennzahlen mit Teilverkauf, Vollverkauf, ohne Verkauf,
> Allianz und laufend; Sortierung mit Fehlendem und Gleichstand;
> Anlagenauflösung.

→ Nächster Prompt: P2

### P2 – Speicher

> Erweitere den Speicher nach Abschnitt D:
>
> - `TradeLogbookStore` auf Schema 5 mit den Tabellen aus D1 und der API:
>   Einstellungen lesen, Verwendung für viele Jobs in einer Transaktion setzen
>   und löschen („Vorschlag wiederherstellen“), Plan-VK, Logistik und
>   Allianzgebühr je Job, Produktionsverkäufe lesen, manuell speichern und
>   lösen (mit Ausschluss), Ausschlüsse lesen, Startdatum lesen/schreiben
>   (Vorgabe 20.11.2026) und `applyReconciliation` (alles oder nichts, Prüfung
>   gegen Doppelnutzung).
> - `IndustryJobHistoryStore` auf Schema 7 nach D2; `ESIIndustryJobDTO`,
>   `resolvedIndustryJobs` in `CharacterSyncService` (Auflösung über
>   `MarketOrderLocationService`) und `RuntimeState.recordIndustryJobHistory`
>   übergeben System und Anlagenname. Bewertungen für Erfindungsjobs
>   speicherbar.
>
> Tests: Datei mit Schema 4 (Einträge, Wallet, Vertragspositionen) wandert
> ohne Verlust auf 5; Jobhistorie mit Schema 6 wandert ohne Verlust auf 7;
> neuere Schemata werden unverändert abgelehnt; Rundlauf aller neuen Werte;
> Sammel-Setzen in einer Transaktion; `applyReconciliation` rollt bei einem
> ungültigen Eintrag oder einer doppelt genutzten Unit vollständig zurück;
> bekannter System- oder Anlagenwert wird nie durch `NULL` ersetzt.
> Dokumentiere die Schemata in PRODUCT.md und ARCHITECTURE.md.

→ Nächster Prompt: P3

### P3 – Gemeinsames FIFO und Verkaufsbelege

> Setze Abschnitt C5 um:
>
> - Teile `TradeWalletReconciler` in einen unveränderten Einkaufsdurchlauf und
>   einen Verkaufsdurchlauf mit gemeinsamen Kandidaten aus Logbuch und
>   Produktion (`ProductionSaleInflow`); `reconcile(...)` behält seine Signatur
>   und bekommt einen Parameter mit Vorgabe „keine Produktion“.
> - Neue Datei `Sources/EVENexusCore/Trade/ProductionSaleReconciliation.swift`
>   mit Eingabe, Vertragsdurchlauf (nur Allianzzeilen), Liste nicht
>   zugeordneter Verkäufe und `ProductionSaleAssigner` für Handzuordnung.
>   Nutze `paidTax`, `ownOrder` und die Einzeltyp-Regel aus
>   `ProductionSaleDetector`/`ProductionStatisticsSalePrices.build`.
> - Prüfe vor der Umsetzung die Ref-Typen der Vertragsgebühren im Journal
>   gegen die ESI-Dokumentation; ist die Zuordnung zum Vertrag nicht eindeutig,
>   nachfragen.
> - Gegenrichtung: `ProductionSaleDetector.Input` bekommt `journalAssigned`;
>   neue `walletJournalSaleQuantities`; `TradeWalletJournalLink` in
>   `TradeLogbook.swift`.
>
> Tests (`TradeLogbookTests`, `ProductionSaleDetectorTests`): alle bisherigen
> FIFO-Tests grün; Golden Master `Tests/GoldenMaster/trade-reconciliation.json`
> unverändert; gemischte Zugänge in beiden Reihenfolgen; Hub-Abgleich auch bei
> Hubs am selben Ort; Verkauf vor Fertigstellung wird nicht genommen; beide
> Startdaten getrennt; Archivbelege (Markt und Journal) werden respektiert;
> Ausschluss hält; Vertrag nur an Allianz; Mehrsorten-Vertrag und Überweisung
> bleiben nicht zugeordnet; zweiter Lauf ändert nichts; unbekannte Einheiten
> nehmen nicht teil; der Detektor bietet von ESI-Zeilen genommene Units nicht
> an.

→ Nächster Prompt: P4

### P4 – Laufzeit

> Verdrahte den Kern in `RuntimeState`:
>
> - Neuer gemeinsamer Helfer `ProductionJobDataRefresh`, herausgelöst aus
>   `ProductionStatisticsView.load()`; Statistik und Übersicht nutzen ihn.
> - Teile `valueProductionStatisticsJobs` und
>   `valueProductionStatisticsBlueprintCopies` in „berechnen“ und
>   „speichern“: Ausgelieferte Jobs werden gespeichert, laufende nur im Speicher
>   bewertet (Cache je UTC-Tag); neu die Bewertung der Erfindungsinputs nach C3.
> - `loadProductionJobOverview` abseits des Hauptthreads nach dem Muster von
>   `loadProductionStatistics`; Eingaben: Jobhistorie, Einstellungen und
>   Verkäufe aus dem Logbuch-Speicher, `tradeHubFees`, `tradeTransportBases`,
>   Plan-VK aus `tradeMarketState`, ersatzweise `marketStockOverview(for:)`.
> - Setter für Verwendung, Vorschlag wiederherstellen, Plan-VK, Logistik,
>   Allianzgebühr, Zuordnen, Lösen und Startdatum; nach jedem ein Abgleich.
> - `reconcileTradeLogbook` bekommt die Produktionseingaben; die drei Aufrufer
>   (`ContentView` nach dem Sync, `TradeLogbookView`, neue Ansicht) bündeln sie
>   in einem Helfer. Ist die Jobhistorie nicht lesbar: Einkäufe importieren,
>   Verkaufsdurchlauf warten lassen, Hinweis zeigen.
> - `productionSaleWalletData()` reicht Markt- und Journalzuordnungen der
>   ESI-Zeilen an die Verkaufsbelege.
>
> Tests: neue `Tests/EVENexusSimpleAppTests/ProductionJobOverviewRuntimeTests.swift`
> mit eigener Fixture (Jobs + Wallet → Zeile übernimmt den Verkauf;
> Verwendungswechsel löst einen Abgleich aus; Startdatum; unlesbare
> Jobhistorie → kein Verkaufsdurchlauf). Golden Master und
> `ProductionStatisticsViewTests` bleiben grün.

→ Nächster Prompt: P5

### P5 – Oberfläche

> Baue die Ansicht nach Abschnitt E:
>
> - Neue Datei `Sources/EVENexusSimpleApp/ProductionJobOverviewView.swift`
>   (Ansicht, Zeilen-View, „Verkauft“-Popover, Panel „Nicht zugeordnete
>   Verkäufe“).
> - `ProductionBookViews.swift`: Umschalter „ESI-Jobs | Planer-Archiv“
>   (`@AppStorage`, Vorgabe ESI); das Archiv bleibt die heutige Ansicht. Die
>   Toolbar-Schaltfläche „Verkaufsbelege“ wandert aus `ContentView` in die
>   Ansicht und erscheint nur im Archiv.
> - `TradeLogbookSelection` wird generisch und wandert nach
>   `Sources/EVENexusSimpleApp/CheckboxRangeSelection.swift`; ein Typalias hält
>   `TradeLogbookBulkUsageTests` unverändert lauffähig.
> - Raster mit eigenen Zeilen-Views, `SortableTableHeader`, im Kern sortiert und
>   in `@State` gemerkt; `ClickToEditNumberField` für Plan-VK, Logistik und
>   Allianzgebühr. Beachte `Documentation/GESCHWINDIGKEIT_2026-11-13.md`.
> - Jedes neue Sheet installiert `.marketStockHistoryHost()`.
> - Alle Texte in beiden `Localizable.strings`.
>
> Tests: Auswahl mit Int64-IDs; jede neue Zeichenkette in beiden Sprachen;
> Vorgabe des Umschalters; verborgene Zeilen ändern sich bei einer
> Sammelzuordnung nie; `MarketStockHistoryLinkTests` und
> `PlannerBuildLinkTests` bleiben grün. Sichtprüfung nur mit isolierter
> Testdatenkopie, eigene App-Instanz per PID beenden.

→ Nächster Prompt: P6

### P6 – Planer aufräumen

> Entferne im Planer „Produktion erfassen“ (`recordProductionPanel`,
> `recordProduction` in `PlaceholderViews.swift`), `PlannerRecordBlocker`
> (`PlannerProfitability.swift`) samt seinen Tests und die Tafel „Letzte fünf
> Produktionen“ (`RecentProductionsView` und ihre Einbindung).
> `PlannerPersistenceController.recordProductionOverview` bleibt, weil Archiv
> und Tests es nutzen. Führe das Info-Panel nach (`PlannerFlowGuide.swift`,
> Schritt 8 und der Pfeil zur Verkaufswahl, je höchstens drei kurze Sätze) und
> beide `Localizable.strings`; entferne ungenutzte Texte. Prüfe zusätzlich mit
> `python3 Scripts/check_planner_guide.py <Basis> HEAD` und
> `PlannerFlowGuideTests`.

→ Nächster Prompt: P7

### P7 – Dokumentation und Abschluss

> Schließe die Reihe ab:
>
> - PRODUCT.md: neuer Abschnitt „Produktionsübersicht“ mit dem tatsächlichen
>   Verhalten (Zeilen, Verwendungen, Vorschlag, Kosten, FIFO, Karten, Archiv);
>   Handelslogbuch (gemeinsames FIFO) und Verkaufsbelege nachführen; überholte
>   Absätze zur alten Übersicht ins dev-diary verschieben; Allianzgebühr im
>   Planer auf die 0 %-Annahme des Codes korrigieren.
> - ARCHITECTURE.md (Schemata beider Dateien, Datenfluss Sync → Jobhistorie →
>   Übersicht → FIFO), PROJECT_STATE.md, ROADMAP.md (nach „Umgesetzt,
>   Abnahme offen“), Status oben in diesem Plan, Abschnitt F.
> - Vollständiger Testlauf und Xcode-Debug; Ergebnis im dev-diary.
> - Ergänze Abschnitt J um die Prüfpunkte für die Live-Abnahme.

→ Ende der Reihe.

## I. Grenzen und Risiken

- ESI liefert abgeschlossene Jobs nur etwa 90 Tage rückwirkend; was davor
  lag oder in einer längeren Lücke ohne Sync, fehlt.
- ESI nennt keinen verwendeten Decryptor; der Materialwert einer Erfindung
  enthält ihn nicht (Hinweis an der Zeile).
- Ein Verkauf zwischen der Fertigstellung im Spiel und dem nächsten Sync kann
  einem anderen Zugang zufallen oder unzugeordnet bleiben; von Hand
  korrigierbar.
- Ältere App-Stände können die Logbuchdatei ab Schema 5 nicht mehr öffnen.
- TE stammt aus dem aktuellen Blueprint-Stand, nicht aus dem beim Jobstart.
- Plan-VK und Logistik folgen den aktuellen Preisen und Einstellungen, sie
  werden nicht eingefroren.
- Archivzeilen mit freien Units können in den Verkaufsbelegen weiter Vorschläge
  bekommen, während das FIFO schon automatisch zugeordnet hat. Doppelnutzung
  ist ausgeschlossen, das Ergebnis hängt aber von der Reihenfolge ab.

## J. Owner-Testleitfaden

Live-Abnahme mit echten Jobs und Wallet-Daten in der eigenen App. Vorher den
Stand sichern (Daten & Einstellungen → Allgemein → Sicherung). Beim ersten
Start mit diesem Stand wandern das Handelslogbuch auf Schema 6 und die
Jobhistorie auf Schema 7; ältere App-Stände öffnen die Dateien danach nicht
mehr. Ergebnisse je Punkt bitte mit „i. O.“ oder Befund melden.

**Daten und Zeilen**

1. Charakter-Sync aller Charaktere. Die Produktionsübersicht steht auf
   „ESI-Jobs“ und zeigt jeden Job ab 20.11.2026 als eigene Zeile: Fertigung,
   Reaktion, Erfindung, Kopieren. Corporation-Jobs, ME/TE-Forschung,
   abgebrochene und zurückgesetzte Jobs fehlen.
2. Laufende, pausierte und fertige Jobs: Status stimmt, Datum kursiv
   (erwartetes Ende), Werte mit „~“. Nach Auslieferung und Sync wird die
   Zeile „Ausgeliefert“ ohne „~“.
3. Einheiten je Zeile gegen das Spiel: Fertigung und Reaktion Runs ×
   Ausbringung, Erfindung erfolgreiche Runs, Kopieren Runs.
4. System: Jobs in einer konfigurierten Struktur oder an einem Hub zeigen das
   richtige System; nach dem nächsten Sync auch die übrigen (Anlagenname und
   System aus ESI). „System nicht zugeordnet“ nur, wo das System wirklich
   fehlt.
5. „Jobs ab“ auf ein späteres Datum setzen: frühere Zeilen verschwinden;
   „Startdatum zurücksetzen“ holt sie zurück.

**Verwendung**

6. Komponenten, Reaktionsprodukte und erfundene Blaupausen, die ein späterer
   eigener Job verbraucht, tragen „Weiterproduktion (Vorschlag)“.
7. Mehrere Endprodukte per Kästchen und Umschalt-Klick auswählen, „Verkauf
   in …“ Home Hub setzen. Nur sichtbare Zeilen ändern sich; ein
   Filterwechsel leert die Auswahl. „Vorschlag wiederherstellen“ setzt eine
   Zeile zurück.
8. Filter „Anzeigen“ (Verkauf, Weiterproduktion, Verbrauch, Nicht
   festgelegt, Laufend), Charakter und Zeitraum; die Karten bleiben
   unabhängig von „Anzeigen“.

**Kosten und Preise**

9. Material einer ausgelieferten Fertigung gegen die eigenen Kosten der
   Vorprodukte (Tooltip: Marktwert); Install. gegen die Jobkosten im Spiel;
   BPO/BPC wie in der Produktionsstatistik.
10. Verkauf/Einheit: bester Sell am Ziel-Hub nach einem Hub-Scan; ohne Scan
    der letzte Marktbestand-Punkt mit Zeit im Tooltip. Ein Handpreis bleibt
    nach Neustart; ein leeres Feld kehrt zum Marktpreis zurück.
11. Logistik: bei Produktion im Home-System 0, sonst die Streckenschätzung
    oder „—“ mit Grund. Ein Handwert bleibt.
12. Steuer und Broker: Sätze des Ziel-Hubs. Eine Allianzzeile zeigt in der
    Steuerspalte die Gebühr (Vorgabe 0 %); ein Klick setzt den Satz.

**Verkäufe**

13. Ein Marktverkauf eines Endprodukts am Home Hub: nach dem nächsten Sync
    steht er an der ältesten offenen Zeile mit „Verkauf in Home Hub“ oder an
    einem älteren Logbuch-Einkauf desselben Items, nie an beiden. „Verkauft“
    und Real Gewinn passen; das Popover zeigt Brutto, Steuer (aus dem
    Journal), Broker und Netto.
14. Ein Verkauf vor der Fertigstellung des Jobs bleibt dort, wo er war.
15. „Lösen“ im Popover: Die Zuordnung verschwindet, der Verkauf steht unter
    „Nicht zugeordnete Verkäufe“ als ausgeschlossen und wird auch vom Logbuch
    nicht mehr automatisch genommen. „Zuordnen …“ ordnet ihn von Hand zu.
16. Ein Vertrag an die Allianz mit genau einer Item-Sorte landet an der
    Allianzzeile, abzüglich Maklergebühr und Vertragssteuer, wenn das Journal
    sie zum Vertrag nennt. Ein Vertrag mit mehreren Sorten und eine
    ISK-Überweisung stehen unter „Nicht zugeordnete Verkäufe“.
17. „Keine Produktion“ bei einem fremden Verkauf: Er wandert zu den
    Ausgeschlossenen.
18. Im Planer-Archiv bieten die „Verkaufsbelege“ keine Units an, die eine
    ESI-Zeile genommen hat; die Archivzeilen sind unverändert.

**Planer und Statistik**

19. Planer Schritt 8 zeigt nur noch die Zusammenfassung, ohne „Produktion
    erfassen“; Schritt 1 ohne „Letzte fünf Produktionen“. Das Info-Panel
    beschreibt das.
20. Die Produktionsstatistik zeigt dieselben Zahlen wie vorher; nach dem
    Öffnen kann sie Preisreihen für Erfindungsinputs laden.

**Von Claude festgelegt, zur Bestätigung:** die Punkte in
[dev-diary.md](../dev-diary.md) unter „Von Claude festgelegt“ der Einträge
P1–P7 vom 03./04.12.2026.
