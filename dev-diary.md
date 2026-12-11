# EVE New Eden Nexus - Assets, Industry, Markets – Entwicklungstagebuch

## 31. Oktober 2026 – Planer: Info-Panel „So rechnet der Planer“

Auftrag: großes Overlay (80 % des Arbeitsbereichs) mit Ablaufschaubild, Eingaben,
Berechnung und Eingriffen; Mouse-over auf Schritten und Pfeilen mit großer, an die
Breite angepasster Karte und knappen Texten. Das Panel ist bei jeder Planer-Änderung
mitzupflegen. Ergebnis: Button neben dem Planer-Titel, Inhalt in
`PlannerFlowGuide.swift`, Pflegeregel in `AGENTS.md`, Prüfung
`Scripts/check_planner_guide.py` lokal und in der CI. `PRODUCT.md` nannte für die
Auftragsaufteilung noch sofortiges Neurechnen und ist korrigiert. Rechenregeln
bleiben unverändert. Geprüft: `swift test` (701 Tests), `EVEStaticDataKit` (13
Tests) grün; `xcodebuild test` grün, nach einer letzten Korrektur an Klick und
Schriftgröße erneut `xcodebuild build`. Sichtprüfung in der isolierten App ohne
Nutzerdaten: 80 %-Größe, Hover auf Schritt und Pfeil, Karte am Rand, Fixieren, Esc,
kleines Fenster mit Scrollen, Deutsch hell, Englisch dunkel. Offen: Tastaturfokus,
VoiceOver und historischer Modus nicht in der App geprüft; Abnahme durch den Eigentümer.

## 30. Oktober 2026 – Handel: Item-Suche über alle Marktgruppen

Auftrag (Eigentümer-Screenshot): gezielt nach einem Gegenstand suchen, ohne sich
durch den Marktgruppenbaum zu klicken. Ergebnis: Feld „Item suchen“ neben der
Marktgruppensuche und Kachel „Item-Suche“ mit der bestehenden Tabelle plus ROI;
neue Katalogabfrage `searchTradeItems` (englische und deutsche Namen, ab zwei
Zeichen, höchstens 50 Treffer). Rechenregeln bleiben unverändert. Geprüft:
`swift test` und Xcode-Tests (je 658 Tests), `EVEStaticDataKit` (13 Tests) grün,
`git diff --check` fehlerfrei. Offen: Sichtprüfung in der App und Abnahme; die
Ansicht selbst ist nicht automatisch getestet.

## 30. Oktober 2026 – Item-Verlauf: Y-Achse ohne wissenschaftliche Schreibweise

Auftrag (Eigentümer-Screenshot): Die Skala im Bestandsverlauf zeigte „3,0E9“.
Ergebnis: Die Y-Achse nutzt jetzt `MarketStockAxisFormat` mit Tsd., Mio., B
(10⁹) und T (10¹²), z. B. „3 B“ und „500 Mio.“. Daten und Rechenregeln bleiben
unverändert. Geprüft: `swift test` und Xcode-Tests (je 657 Tests),
`EVEStaticDataKit` (13 Tests) grün. Sichtprüfung in der App und Abnahme offen.

## 30. Oktober 2026 – Planer: Finanzübersicht bei gekaufter BPO

Fehler (Eigentümer-Screenshots, Plan „Ark 1 3 2“): BPC/BPO,
Produktionszwischensumme, Produktionskosten inkl. Lieferung und Kosten pro
Item „Nicht verfügbar“; Warnung „2 produced Blueprint source have no
attributable acquisition or allocation cost“.

Ursache (aus dem gespeicherten aktiven Plan): Radar-FTL Interlink Communicator
und Capital Core Temperature Regulator wurden über eine Markt-BPO versorgt
(Kapitalbedarf 1,59 bzw. 1,50 Mrd. ISK). Ein BPO-Kauf ohne eingetragene Umlage
erhielt keine Kostenzuordnung, also blieb die Gesamtkostenkette ungeklärt.

Änderung nach Eigentümerentscheidung (siehe
`Documentation/Consolidation/DECISIONS.md`):
`ProductionTreeBlueprintCostProjector` bewertet eine noch zu kaufende BPO
(Markt/Vertrag) ohne Umlage mit genutzten Runs × günstigstem BPC-Vertragspreis
pro Run (gleich- oder besserwertige ME/TE, `OwnedBPCValuation.marketValue`).
Der Planer übergibt Runs und ME/TE aus dem Versorgungsplan sowie die
Main-Hub-Vertragsoptionen. Eigene BPO bleibt 0 ISK, eingetragene Umlage hat
Vorrang, ohne Vertrag bleibt die Quelle ungeklärt. PRODUCT.md angepasst.

Prüfung: neuer Test `boughtBPOWithoutAllocationIsValuedByBPCContractsPerRun`;
`swift test` (657 Tests), EVEStaticDataKit `swift test` (13), `xcodebuild`
Debug-Test erfolgreich. Nicht in der laufenden App mit dem Ark-Plan
nachgerechnet; Abnahme durch den Eigentümer offen. Offen: Ob für die zwei
Komponenten am Main Hub tatsächlich ein passender Einzel-BPC-Vertrag im Index
liegt, zeigt erst die Neuberechnung.

## 30. Oktober 2026 – CI: Weckbeobachtung für Swift 6.1

Fehler: CI-Lauf zu `1b23ba5` (macOS 15, Swift 6.1) brach in
`RuntimeState.startMarketStockWakeObservation` ab: `notifications(named:)`
liefert nicht-`Sendable` `Notification`-Werte über die Iterator-Grenze. Der
lokale Compiler (Swift 6.4) meldet das nicht.

Änderung: Beobachtung von `NSWorkspace.didWakeNotification` über
`addObserver` und einen `AsyncStream<Void>`; Beobachter wird beim Ende der
Aufgabe entfernt. Verhalten unverändert.

Prüfung lokal: `swift test` (656 Swift-Testing-Tests, XCTest ohne Fehler),
EVEStaticDataKit `swift test` (13), `xcodebuild` Debug erfolgreich. Swift 6.1
nur in CI prüfbar.

## 30. Oktober 2026 – Marktbestand: Layoutsprung im Bestandsverlauf

Fehler (Eigentümer-Screenshot): Im Detailfenster „Bestandsverlauf“ brach
beim Umschalten auf „Niedrigster Sell-Preis“ das Label „Anzeigen“ zeichenweise
senkrecht um; Auswahl, Graph und Text rutschten nach unten.

Ursache: Der segmentierte Picker mit eingebautem Label war auf
`maxWidth` begrenzt; der breitere fett gesetzte Segmenttext drückte das Label
zusammen.

Änderung (`MarketStockItemDetailView`): Label als eigener Text in
Idealbreite, Picker mit `labelsHidden()` und `fixedSize()`; gleiche Anordnung
für „Tagestabelle“. Accessibility-Label und -Bezeichner bleiben. Kein
fachliches Verhalten geändert, daher keine PRODUCT.md-Änderung.

Prüfung: `swift build` und `xcodebuild` Debug erfolgreich. Optische Prüfung in
der App durch den Eigentümer offen.

## 30. Oktober 2026 – Marktbestand P8: Abschluss

Ziel: Prompt P8 aus `Documentation/MARKTBESTAND_PLAN.md`.

Umfang (nur Dokumentation, keine Codeänderung):
- ARCHITECTURE.md: Abschnitt Marktbestand-Historie (Kern, Speicher, Runtime,
  Ansichten, Hintergrundbetrieb).
- ROADMAP.md: Vorhaben von „Geplant“ nach „Umgesetzt, Abnahme offen“.
- Documentation/ACCEPTANCE.md: Nachweistabelle Marktbestand P1–P8
  (automatisch, lokale und Live-Daten, Eigentümerabnahme).
- Marktbestand-Plan: Status, Checkliste, Owner-Testleitfaden (Abschnitt I,
  zehn Schritte).
- PRODUCT.md war durch P1–P7 bereits aktuell.

Prüfung: `git diff --check` sauber. Tests nicht erneut ausgeführt, weil sich
kein Code geändert hat; letzter Lauf in P7: `swift test` 656 + 81 grün,
`xcodebuild … test` TEST SUCCEEDED.

Offen (Live und Eigentümer):
- erster gespeicherter Punkt und echte Schreibdauer,
- ESI-Sperre live,
- Login-Start, Fenster schließen, Ruhezustand,
- Struktur-Märkte ohne Zugang,
- Handel-Spalten, Graph und Ansicht Marktbestand mit echten Daten,
- Dateigröße nach 7 Tagen.

## 29. Oktober 2026 – Marktbestand P7: Ansicht „Marktbestand“

Ziel: Prompt P7 aus `Documentation/MARKTBESTAND_PLAN.md`, nach P6. Rückfrage
geklärt: Position nach dem Handelslogbuch.

Umfang (implementiert):
- Core: `MarketStockOverviewRow` (Zeilen aus der Hub-Übersicht, Netto und
  Abgang nur für Zeiträume mit bekanntem Delta) und
  `MarketStockOverviewComparator`. Der Sortierer ist ein `SortComparator`
  für die native Tabelle: typisiert, unbekannte Werte und ungelöste Namen
  aufsteigend am Ende, Type-ID als stabiler Gleichstandsbrecher.
- `NavigationSection.marketStock` zwischen Handelslogbuch und
  Lagerverkauf-Abgleich. Der bestehende Reihenfolge-Test wurde nach dem
  Eigentümerentscheid angepasst.
- Neue Datei `MarketStockView.swift` (im Xcode-Projekt):
  - Hub-Auswahl (gespeichert), Suche, Marktgruppen-Filter (oberste Ebene),
  - Statuszeile mit erfassten Tagen,
  - native `Table` mit 13 Spalten und erhaltener Sortierung,
  - Warnfarbe bei unvollständigen Zeiträumen,
  - Verlaufssymbol öffnet das Item-Detail aus P6.
- `RuntimeState`: Hub-Übersichten mit Verbrauchern (Handel, Marktbestand),
  freigegeben erst nach dem letzten; `marketStockHubRoles`,
  `marketStockTypeNames`.
- PRODUCT.md, Plan, Texte de/en.
- Test `overviewRowsSortTypedWithUnknownValuesAndNamesLast`.

Prüfung (automatisch): `swift test` 656 + 81 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED, `git diff --check` sauber. Nicht in der App
bedient; Darstellung und Tempo der Tabelle mit rund 19.000 Main-Hub-Items
sind live offen; keine Eigentümerabnahme.

Offen: P8 (Abschluss); Live-Prüfungen P3–P7.

## 29. Oktober 2026 – Marktbestand P6: Item-Verlauf mit Graph

Ziel: Eigentümerauftrag „P7 umsetzen“. Rückfrage geklärt: erst P6, dann P7;
„Marktbestand“ steht nach dem Handelslogbuch.

Umfang (implementiert):
- Core:
  - `MarketStockDailyValue.lastPointAt`,
  - `MarketStockChartMetric`, `MarketStockChartBuilder` (Tageswerte vor dem
    7-Tage-Fenster, Einzelpunkte darin; ein Tag ohne Punkt oder ein
    fehlender Wert beginnt ein neues Segment),
  - `MarketStockDayRow` mit typisierter Sortierung (Unbekannt am Ende) und
    Kennzeichen „teilweise erfasst“.
- `RuntimeState.marketStockItemHistory`: 30 Tage und 7 Tage Einzelpunkte je
  eigenem Hub; ein Hub am selben Ort erscheint einmal.
- Neue Datei `MarketStockItemDetailView.swift` (im Xcode-Projekt):
  - Swift-Charts-Graph mit Umschalter Sell-Bestand, Buy-Nachfrage und
    niedrigster Sell-Preis,
  - Hub-Auswahl für die Tagestabelle,
  - sortierbare Tabelle über die gemeinsame Kopfzeile,
  - kopierbarer Itemname.
- Handel: Verlaufssymbol je Item, getrennt von Kopier-Klick und
  Logbuch-Plus.
- PRODUCT.md, Plan, Texte de/en.
- Test `itemChartKeepsGapsAndSwitchesFromDailyValuesToPoints`.

Prüfung (automatisch): `swift test` 655 + 81 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED. Nicht in der App bedient, keine
Eigentümerabnahme.

## 29. Oktober 2026 – Hub-Scans warten auf die ESI-Cachezeit

Ziel: Eigentümerauftrag nach dem Live-Protokoll. Kein neuer Abruf vor Ablauf
der ESI-Cachezeit; der Menüleisten-Knopf erst, wenn ein Bestandspunkt
wirklich gespeichert würde.

Befund (Live-Protokoll 21:20–21:31):
- Manuelle Scans um 21:23:38, 21:23:53 und 21:24:33 sowie der
  Menüleisten-Abruf um 21:31 luden je 388–404 Orderbuch-Seiten vor ihrem
  `Expires` (`early`). Der Menüleisten-Abruf allein brauchte 865 Anfragen
  und 198 MB.
- Ursache: Der Hub-Scan entfernt die regionalen Orderbuch-Seiten aus dem
  Zwischenspeicher, und kein Knopf prüfte die Cachezeit.
- Alle Punkte dieses Laufs wurden wegen des 30-Minuten-Abstands verworfen.

Umfang (implementiert):
- `MeasuringESITransport.latestExpiry(matching:)`: reine Leseabfrage des
  spätesten noch gültigen `Expires`.
- `RuntimeState`:
  - `hubScanAvailableAt` nach jedem Hub-Scan aus den regionalen
    Orderbuch-Seiten ohne `type_id` (`isHubOrderBookURL`); wird bei Ablauf
    selbst gelöscht,
  - Sperre am Anfang jedes Hub-Scans,
  - 6-Stunden-Automatik und Termine planen frühestens danach,
  - `marketStockScanAvailableAt` für den Menüleisten-Knopf (Cachezeit und
    30 Minuten nach dem letzten Punkt jedes eigenen Hubs).
- Knöpfe gesperrt mit Tooltip-Uhrzeit:
  - Handel „Hub-Märkte aktualisieren“,
  - Lagerverkauf-Abgleich,
  - Hub-Chancen „Aktualisieren“,
  - Menüleiste mit „Abruf möglich ab …“.
- PRODUCT.md, Marktbestand-Plan (C6-Nachtrag, Live-Messwerte), Texte de/en.
- Tests:
  - `reportsTheLatestUnexpiredExpiresOfMatchingURLs`,
  - `onlyCatalogWideOrderBookPagesBlockAHubScan`,
  - `fetchNowWaitsUntilAPointWouldBeStored`,
  - `noHubScanIsBlockedBeforeAnyOrderBookWasLoaded`.

Prüfung (automatisch): `swift test` 654 + 81 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED, `git diff --check` sauber.

Nicht geprüft:
- Live nicht erneut geprüft.
- Die Ablaufzeit gilt nur für den laufenden Programmstart; ein Neustart
  innerhalb von 5 Minuten nach einem Scan kann noch einmal früh laden.

## 29. Oktober 2026 – Marktbestand P5: Handel-Spalten aus der Bestandshistorie

Ziel: Prompt P5 aus `Documentation/MARKTBESTAND_PLAN.md`. Rückfragen geklärt:
- Ø Bedarf/Tag bezieht sich auf den gewählten Zeitraum je erfasstem Tag.
- Nachfrage heute ist der laufende UTC-Tag.
- Bestand Ziel und Netto Ziel sind immer sichtbar, Bestand Quelle nur in
  den Details.
- Der Bestand zeigt Sell-Stück, Buy-Angaben im Tooltip.
- Die festen Termine bleiben 06:00/13:00; der Eigentümer hat den Auftrag
  auf P5 beschränkt.

Umfang (implementiert):
- Core:
  - `HubTradedVolume` mit Obergrenze und teilweise erfassten Tagen;
    vollständig nur ohne Teil-Tage.
  - `MarketStockNetChange`.
  - Erweiterung von `MarketStockHubOverview`: `hubTradedVolume`
    (Teilverkäufe), `netChange`, `currentStock`. Bekannte 0, sobald ein
    Delta bekannt ist; sonst unbekannt.
- `TradeDisplayRow`: Quell- und Zielbestand sowie Netto je Zeitraum; neue
  Sortierspalten `sourceStock`, `targetStock`, `targetNetChange`.
- `RuntimeState`: Hub-Übersichten nur bei angezeigtem Handel laden (nach
  `tradeDataRole`), nach neuen Punkten auffrischen, beim Verlassen
  freigeben; `tradeDemand` entfernt.
- Handel:
  - „Zielhub N T“, „Gewinnpot. Zielhub N T“, „Ø Bedarf/Tag“ und „Nachfrage
    heute“ aus der Bestandshistorie,
  - neue Spalten mit Tooltips und Warnfarbe bei unvollständigem Zeitraum,
  - „Einziger Markt der Region“ und Region N T unverändert,
  - die Hub-Chancen behalten den Bedarfsledger.
- HANDEL_PLAN Abschnitte M bis O, PRODUCT.md (Handel, Marktbestand), Texte
  de/en.
- Tests `overviewFeedsTradeVolumesNetChangesAndStock` und
  `stockColumnsSortByTypedValueWithUnknownLast`.

Prüfung (automatisch): `swift test` 653 + 78 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED, `git diff --check` sauber. Nicht in der App
bedient; mit echten Bestandspunkten nicht geprüft, keine Eigentümerabnahme.

Offen: P6–P8; Live-Prüfungen P3–P5.

## 29. Oktober 2026 – Marktbestand P4: Hintergrundbetrieb

Ziel: Prompt P4 aus `Documentation/MARKTBESTAND_PLAN.md`. Rückfragen geklärt:
- Weiterlaufen ist standardmäßig an, Login-Start aus.
- Ohne Fenster wird das Dock-Symbol ausgeblendet.
- Das Menüleisten-Symbol erscheint nur, solange „Weiterlaufen“ an ist.

Befund: Der Startablauf (Konfiguration, Charakter-Sync,
Markt-Zugänge, Freigabe der automatischen Scans) wird von `ContentView`
gestartet. Er läuft danach in einer Task von `StartupDataLoad` weiter und
übersteht das Schließen des Fensters. Ein wieder geöffnetes Fenster startet
ihn nicht doppelt.

Umfang (implementiert):
- Neue Datei `Sources/EVENexusSimpleApp/BackgroundOperation.swift` (im
  Xcode-Projekt eingetragen):
  - `AppBackgroundDelegate`: Beenden nach dem letzten Fenster nur ohne
    „Weiterlaufen“; Dock-Symbol ein und aus je nach sichtbarem Fenster;
    Login-Start an `keyAELaunchedAsLogInItem` erkannt. Beim Login-Start
    bleibt das Fenster verborgen und wird nach dem Startablauf geschlossen.
  - Menüleisten-Inhalt: Fenster öffnen, Stand und nächster Termin,
    „Marktbestand jetzt abrufen“, Beenden.
  - Panel „Hintergrundbetrieb“ mit `SMAppService.mainApp` und Status inkl.
    Freigabe-Hinweis.
- `EVENexusSimpleApp`: Delegate-Adapter, `WindowGroup(id: "main")`,
  `MenuBarExtra` mit `isInserted` am Schalter.
- `RuntimeState`: gemeinsamer Startweg `startAutomaticJointHubScan` für
  Termine und den Menüleisten-Knopf (`requestMarketStockScanNow`, Auslöser
  manuell, automatische Arbeit).
- Bundle-ID, Keychain-Dienste und Datenbankpfade unverändert.
- PRODUCT.md (Hintergrundbetrieb), Texte de/en.
- Tests `BackgroundOperationTests` (4): Dock-Regel, Login-Start-Erkennung,
  Login-Status, Abruf-Knopf ohne Hintergrunddienste.

Prüfung (automatisch): `swift test` 651 + 78 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED, `git diff --check` sauber.

Nicht geprüft:
- Eine isolierte GUI-Prüfung der Debug-App war aus der Sandbox dieser
  Sitzung nicht möglich: Die App bekam keine Fenster. Der Prozess wurde
  beendet.
- Offen sind:
  - Fenster schließen und weiterlaufen, Dock-Symbol, Menüleiste,
  - Login-Start (verborgenes Fenster, Startablauf, Schließen),
  - Freigabe in den Systemeinstellungen,
  - Ruhezustand.
- `SMAppService` setzt in der Regel eine signierte App im Programme-Ordner
  voraus; für die Debug-Kopie ist das nicht geprüft.
- Keine Eigentümerabnahme.

Offen: P5–P8; Live-Prüfungen P3 und P4.

## 29. Oktober 2026 – Marktbestand P3: Erfassung, feste Termine und Status

Ziel: Prompt P3 aus `Documentation/MARKTBESTAND_PLAN.md`. Rückfragen geklärt:
Ein Termin entfällt bei einem erfolgreichen Scan höchstens 3 Stunden vorher;
die Pause der Main-Hub-Updates gilt auch für die Termine.

Umfang (implementiert):
- `MarketStockSchedule` (Core, neue Datei), reine Entscheidungen:
  - Termine 06:00 und 13:00 Ortszeit,
  - „erfüllt“ bei Scan ≤ 3 h vorher,
  - nur der jüngste verpasste Termin, einmal; kein Wiederholen vor dem
    nächsten Termin, Neustart oder Aufwachen,
  - Warten in der Downtime 11:00–11:20 UTC und bei gestörter ESI oder
    Wartung laut Statusseite (Prüfung alle 5 Minuten).
- `PerformanceLog.memoryFootprint()` (aktueller und Spitzen-Footprint).
- `RuntimeState`:
  - nach jedem erfolgreichen Main-, Home- und Coalition-Scan
    `recordMarketStock` (Auswertung abseits des Main Actors, Speichern,
    `compactIfDue`, Ereignis `market-stock` im Leistungsprotokoll mit
    Dauer, Footprint und Dateigröße); Fehler unterbrechen den Scan nicht,
  - Auslöser (Termin, Automatik, manuell) wird durchgereicht,
  - Terminplaner startet den normalen gemeinsamen Scan als automatische
    Arbeit; er wartet auf laufende Scans und Planner-Vorrang,
  - Aufwachen über `NSWorkspace.didWakeNotification`,
  - App Nap während jedes Hub-Scans angehalten (Ruhezustand erlaubt).
  - Bedarfsledger, 6-Stunden-Regel, Transportlimits und Recovery-Modus
    unverändert.
- Seitenleiste **Automatic data**: Zeile **Marktbestand** (Stand, nächster
  Termin, „Wartet auf ESI“, „Pausiert“, „Speichern fehlgeschlagen“;
  Tooltip je Hub); Texte de/en.
- PRODUCT.md: neuer Abschnitt „Marktbestand-Historie (Erfassung)“.
- Tests: `MarketStockScheduleTests` (4: Termine inkl. Sommerzeit-Ende,
  3-Stunden-Regel, Nachholen ohne Stapel und ohne Schleife, Downtime und
  Störung), `hubScansRecordMarketStockPointsInTheirOwnFile` (App-Test:
  Punkte über `RuntimeState`, unvollständiges Buch ohne Punkt, kein Termin
  ohne Hintergrunddienste).

Prüfung (automatisch): `swift test` 651 + 74 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED, `git diff --check` sauber.

Nicht geprüft:
- Live nicht ausgeführt, weil Live-Abnahmen opt-in sind und echte
  ESI-Abrufe erfordern.
- Damit fehlen noch:
  - die Messung von Spitzenspeicher und Schreibdauer je echtem Hub,
  - der Protokollnachweis, dass ein Termin nicht mehr ESI-Anfragen erzeugt
    als ein normaler Scan,
  - die echte Dateigröße.
- Nicht in der App bedient; keine Eigentümerabnahme.

Offen: P4–P8; Live-Messung P3.

## 29. Oktober 2026 – Marktbestand P2: SQLite-Speicher mit Verdichtung

Ziel: Prompt P2 aus `Documentation/MARKTBESTAND_PLAN.md`. Rückfragen geklärt:
- Tagesgrenze UTC.
- Ein Punkt unter 30 Minuten nach dem letzten wird verworfen.
- Die gemessene Dateigröße wird akzeptiert und live geprüft.

Umfang (implementiert, noch nicht an die Scans angebunden):
- `Sources/EVENexusCore/Market/MarketStockHistoryStore.swift`, im
  Xcode-Projekt eingetragen. Eigene SQLite-Datei (WAL, keine
  SwiftData-Änderung), eigene kleine SQLite-Schicht mit wiederverwendbaren
  vorbereiteten Statements und Binärblock-Bindung ohne Kopie.
- `record`:
  - liest die vorige Baseline aus der Datei, vergleicht und schreibt Punkt,
    Werte, Deltas, Tageswerte, Tageszähler und neue Baseline in einer
    Transaktion,
  - verwirft Punkte unter 30 Minuten Abstand und nicht neuere Punkte.
- Tageswerte nach UTC-Tag:
  - letzter Stand, Minimum und Maximum des Sell-Bestands, Summen nur
    bekannter Deltas,
  - ein im Tagesverlauf verschwundenes Item ist bekannt 0, ein neu
    erschienenes hat Minimum 0.
- `compactIfDue`: Einzelpunkte nach 7 Tagen, Tage nach 90 Tagen; höchstens
  einmal je UTC-Tag, kleine Transaktionen.
- Abfragen:
  - `itemDays`: Tage ohne Punkt unbekannt, sonst bekannte 0,
  - `itemPoints`,
  - `hubOverview`: letzter Stand, Summen je Fenster, Abdeckung je Fenster,
  - `latestPointCapturedAt`.
- Sicherung: Die vorhandene Sicherung nimmt die Datei automatisch über die
  SQLite-Online-Backup-API auf (Test mit offenem WAL).
- Keine ESI-Anfrage, keine Oberfläche, keine Änderung bestehender
  Rechenregeln; PRODUCT.md bleibt unverändert (kein sichtbares Verhalten).
- Tests `MarketStockHistoryStoreTests`:
  - 9 im normalen Lauf,
  - dazu die Messung `measureNinetyDays` nur mit `MARKET_STOCK_MEASURE=1`.

Messung (synthetisch, Debug, ungünstigster Fall mit 3 Hubs in Jita-Größe):
- Dateigröße: 151 MB nach 7 Tagen, 423 MB nach 90 Tagen (Tageswerte 292 MB,
  Einzelpunkte 114 MB, Baselines 14 MB).
- Schreiben je Punkt: Mittel 0,20 s, höchstens 0,23 s.
- Spitzenspeicher: 53 MB Zuwachs, davon 42 MB für die künstlichen
  Testmärkte; dem Speicher zuzurechnen sind etwa 11 MB.
- Realistische Schätzung: etwa 180 MB nach 90 Tagen.
- Die Größe liegt im ungünstigsten Fall über der Plangrenze von 300 MB; der
  Eigentümer hat sie mit Live-Prüfung akzeptiert.

Prüfung (automatisch): `swift test` 647 + 73 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED, `git diff --check` sauber. Keine
Live-Prüfung, keine Eigentümerabnahme.

Offen: P3–P8; echte Dateigröße nach 7 Tagen Live-Betrieb.

## 29. Oktober 2026 – Marktbestand P1: Rechenkern Bestandspunkt und Delta

Ziel: Prompt P1 aus `Documentation/MARKTBESTAND_PLAN.md`. Rückfrage geklärt:
Lückengrenze 72 Stunden (statt vorgeschlagener 36).

Umfang (implementiert, noch nicht angebunden):
- Neue Datei `Sources/EVENexusCore/Market/MarketStockHistory.swift`, im
  Xcode-Projekt eingetragen.
- `MarketStockHistoryCalculator.observe` erzeugt aus einem vollständigen
  (`fresh`) Orderbuch in einem Durchlauf:
  - einen `MarketStockPoint` (je Item Sell/Buy: Stück, Anzahl Orders,
    bester Preis),
  - eine sortierte, kompakte `MarketStockOrderBaseline` aus festen
    Ganzzahlen.
  - Andere Orte, ungültige Preise und leere Orders werden wie im
    Bedarfsledger ignoriert. Doppelte Order-IDs zählen einmal. Ein nicht
    vollständiges Orderbuch erzeugt keinen Punkt.
- `MarketStockHistoryCalculator.compare` vergleicht zwei Baselines in einem
  Durchlauf über beide sortierten Listen:
  - je Item und Seite Zugang, Teilverkauf und Verschwunden; Abgang und
    Netto sind berechnet,
  - Gründe für ein unbekanntes Delta: kein voriger Punkt, Ortswechsel,
    nicht chronologisch, über 72 Stunden,
  - eine geänderte Item- oder Seitenangabe derselben Order-ID gilt als
    Ersatz.
- Keine ESI-Anfrage, kein Speicher, keine Oberfläche, keine Änderung
  bestehender Rechenregeln. PRODUCT.md bleibt unverändert, weil sich das
  sichtbare Verhalten nicht ändert.
- Tests in `MarketStockHistoryTests` (7): Summen und Filter, unvollständige
  Bücher, Aufschlüsselung, Ersatz, unbekannte Deltas mit 72-Stunden-Grenze,
  Zufallstest Netto = Zugang − Abgang über fünf Runden, Jita-Größe.

Prüfung (automatisch): `swift test` 638 + 73 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED, `git diff --check` sauber. Messung (Debug,
synthetisch, 180.000 Orders): zwei Auswertungen plus Vergleich 0,42–0,47 s,
rechnerischer Arbeitsspeicher 14,4 MB je Auswertung, Baseline 5,8 MB. Der
echte Prozess-Spitzenspeicher ist noch nicht gemessen (P3). Keine
Eigentümerabnahme.

Offen: P2–P8.

## 29. Oktober 2026 – Plan: Marktbestand und Bestandshistorie

Ziel: Eigentümerauftrag. Die Bestandsableitung im Handel (Bedarfsledger) ist
zu ungenau. Gewünscht ist ein Abbild der Märkte an Main, Home und Coalition
Hub mit Bestand je Item, täglicher Historie, Deltas und Verlauf über 30 Tage,
auch ohne geöffnete App. ESI-Regeln von CCP einhalten, Speicherlast während
der Abrufe gering halten.

Ergebnis (nur Planung): `Documentation/MARKTBESTAND_PLAN.md` mit allen
Eigentümerentscheidungen aus drei Rückfragerunden, Ist-Stand, Fachregeln
(Bestandspunkt, Order-Delta, Tageswert, Handelswerte, Termine, ESI-Regeln,
Ressourcen), SQLite-Speicher, Anzeige, Checkliste und Prompt-Reihe P1–P8.
ROADMAP ergänzt.

Prüfung: keine Codeänderung, keine Tests nötig. Offen: Umsetzung P1–P8.
Bewusst als Vorschlag markiert und im jeweiligen Prompt zu klären:
Lückengrenze 36 Stunden, 30-Minuten-Ersetzung, Ortszeit- oder UTC-Tag,
Position der Ansicht in der Seitenleiste, Speicherzielwert.

## 27. Oktober 2026 – Transportart je Etappe in Planer, Hub-Chancen und Reaktionen

Ziel: Eigentümerauftrag (Folgeschritt): Planer und Hub-Chancen auf die
Etappenwahl umstellen. Rückfragen geklärt: Selbst springen auf Main-Etappen
bleibt außerhalb des Handels vorerst unverfügbar; Reaktionen werden mit
umgestellt.

Umfang (implementiert):
- Core: `LogisticsConfiguration.legPricing(for:)` liefert je Etappe
  Vertragspreise (Profil-Kurier oder JF-Service), `selfJump` oder eine
  blockierende Warnung (`logistics.jf-service-rate-missing`,
  `logistics.main-self-jump-unsupported`); `LogisticsContractPricing` und
  `LogisticsCostCalculator.calculateLegs(…, pricing:)`.
- Planer: Einkauf und Make-or-Buy (Main → Home), Erzvergleich, Verkauf zum
  Main Hub (Home → Main) und Home → Coalition nutzen die Etappenwahl;
  Home → Coalition „selbst springen“ bei ausgeschalteter Sprunglogistik
  meldet `jump-freighter.leg-disabled`. Die Kostenkarte nennt „ohne Rundung“
  bei JF-Service.
- Hub-Chancen: Main → Home und Home → Main der Logistikprojektion;
  `OpportunityCoalitionTransportBasis.jumpFreighterService` für Home →
  Coalition (Capitals bleiben dabei blockiert).
- Reaktionen: Main → Home über die Etappenwahl.
- Profil-Logistik: Paneltext nennt alle Nutzer der Auswahl.
- Unverändert: Ohne gespeicherte Auswahl rechnen alle Bereiche wie bisher
  (bestehende Tests unverändert grün); der Profil-Logistikschalter bleibt
  außerhalb des Handels Hauptschalter, auch für JF-Services.
- Tests `legPricingResolvesEveryMethod`,
  `inboundLegUsesTheChosenJumpFreighterServiceWithoutRounding`,
  `opportunityLogisticsFollowsTheChosenMainLegs`,
  `coalitionTransportBasisPricesJumpFreighterService`.

Prüfung (automatisch): `swift test` 631 + 73 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED. Nicht in der App bedient,
keine Eigentümerabnahme.

Offen: Selbst springen zum oder vom Main Hub in Planer, Hub-Chancen und
Reaktionen; selbstspringende Capitals bei Kurier oder JF-Service auf Home →
Coalition.

## 27. Oktober 2026 – Handel: Transportart je Etappe

Ziel: Eigentümerauftrag als Folge der Routen nach Main. Je Teilstrecke soll
man selbst springen oder einen JF-Service nutzen können, Coalition ↔ Main
auch direkt; für JF-Services gibt der Nutzer alle Preise ein.

Rückfragen geklärt: alle Handelsrouten; JF-Service mit ISK/m³,
Collateral-Prozentsatz und Vertragsgrenze, berechnet als Summe ohne Rundung;
selbst springen mit Main über ein eigenes Routenprofil (Jita ist Highsec);
Auswahl in der Profil-Logistik; Direktsprung in beiden Richtungen.
Zuschnitt: zuerst Profil-Logistik und Handel, Planer und Hub-Chancen folgen
in einem eigenen Schritt.

Umfang (implementiert):
- Core: `HubTransportLeg` (sechs gerichtete Etappen), `HubTransportMethod`,
  `JumpFreighterServiceRate`, `HubTransportLegSetting`,
  `HubTransportRouting`, `HubTransportConfiguration` als neues Feld
  `LogisticsConfiguration.hubTransport` (fehlt es beim Laden, gilt der
  Standard; keine Schema-Migration). Ohne gespeicherte Auswahl gilt die
  bisherige Regel.
- `TradeCourierLeg.provider` (Profil-Kurier / JF-Service);
  `LogisticsCostCalculator.calculateLegs` mit optionalem Collateral-Satz,
  Summenregel und Rundung (Standard unverändert).
- `RuntimeState.tradeTransportBasis` baut die Etappen je Route aus der
  Konfiguration; neue Funktion `tradeSelfJumpLeg` (ersetzt
  `homeCoalitionLeg`) für eigene Sprünge, Main-Etappen nur mit Profil.
- Profil-Logistik: neues Panel „Handelstransport je Etappe“; Handel zeigt
  JF-Service-Etappen und neue Fehlertexte.
- Tests `hubTransportKeepsEarlierLegsUntilALegIsChosen`,
  `jumpFreighterServiceAddsVolumeAndCollateralWithoutRounding`.

Prüfung (automatisch): `swift test` 627 + 73 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED. `EVEStaticDataKit` nicht berührt. Nicht in
der App bedient; Sprungrouten mit Main nicht live gegen DOTLAN geprüft;
keine Eigentümerabnahme.

Offen: Planer (Einkaufslogistik Main → Home) und Hub-Chancen
(Home → Coalition) auf die Etappenwahl umstellen. Routenprofile lassen sich
nur bei eingeschalteter Sprunglogistik bearbeiten.

## 27. Oktober 2026 – Handel: Routen Home → Main und Coalition → Main

Ziel: Eigentümerauftrag (Screenshot Handel). Die Handelsrichtungen
Home → Main und Coalition → Main ergänzen.

Umfang (implementiert):
- `TradeMode.homeToMain` und `.coalitionToMain` hinten angefügt (gespeicherte
  Rohwerte behalten ihre Bedeutung); `TradeModeOption` mit zwei neuen
  Reitern, Lokalisierung de/en.
- Transport (`RuntimeState.tradeTransportBasis`): Home → Main ist der
  Profil-Kurier in umgekehrter Richtung; Coalition → Main ist die Etappe
  Coalition → Home (Jump Freighter oder Kurier) plus dieser Kurier. Annahme:
  Der Profil-Kuriersatz gilt richtungsunabhängig.
- Der Wallet-Abgleich des Handelslogbuchs bleibt unverändert (Käufe im Home
  bzw. Coalition Hub behalten ihr bisheriges Ziel); er lädt die Transportbasis
  aber für alle Routen.
- Test `modesDescribeTheirHubsAndTransport` erweitert; PRODUCT (Handel,
  Routen und Transport) ergänzt.

Prüfung (automatisch): `swift test` 625 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED. `EVEStaticDataKit` nicht berührt und nicht
erneut getestet. Nicht in der App bedient, keine Eigentümerabnahme.

## 26. Oktober 2026 – Zahleneingaben appweit mit Tausenderpunkten

Ziel: Eigentümerauftrag (Screenshot Logbuch, Eingabe `100000000`). Alle Preise
und Beträge sollen Tausenderpunkte und Dezimalkomma zeigen, auch selbst
getippte Werte. Rückfrage geklärt: ganze App.

Befund: Anzeigen waren bereits gruppiert; Text-Eingaben blieben roh. Es gab
zwei getrennte Gruppierungen (Planer-Allianzfelder beim Tippen,
`groupedISKBinding` in den Industrie-Chancen, die getippte Nachkommanullen wie
`12,0` verschluckte). Mehrere Parser (`Int64(text)`, `ISKAmount.parse`) lasen
gruppierten Text nicht.

Umfang (implementiert):
- Neue gemeinsame Komponente `GroupedNumberInput.swift`
  (`GroupedNumberText.editingText`/`ungrouped`, Modifier `groupedNumberInput`);
  Planer-Logik dorthin verschoben, `groupedISKBinding` entfernt.
- Gruppierung beim Tippen in Logbuch, Marktfiltern, Industrie-Chancen,
  Planer und Konsolidierung; deren Parser lesen über `ungrouped`.
- Formatierte Wertfelder in Profilen, Warehouse und Produktionsbuch nutzen
  die App-Sprache.
- Test `groupedNumberInputKeepsTypedFractionsAndFeedsPlainParsers`; PRODUCT
  (Abschnitt Zahleneingaben) ergänzt.

Prüfung (automatisch): `swift test` 625 + 73 Tests grün, `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED, `git diff --check` sauber. Nicht in der App
bedient, keine Eigentümerabnahme.

## 26. Oktober 2026 – Handelslogbuch: Verwendung Produktion und Verbrauch

Ziel: Eigentümerauftrag (Screenshot Logbuch-Eintrag). Ein Einkauf soll statt
eines Verkaufs auch als Produktion oder Verbrauch gekennzeichnet werden können.
Rückfragen geklärt: Auswahl im Feld „Verkaufen in“, Verwendung gilt für den
ganzen Eintrag, „Fertigung, ignoriert“ wird zu „Produktion“.

Umfang (implementiert):
- `TradeLogbookStatus.consumed` neu; `manufacturingIgnored` heißt in der
  Oberfläche „Produktion“ (Rohwert unverändert, keine Schema-Änderung).
- `TradeLogbookUsage` (Verkauf je Hub, Produktion, Verbrauch) mit
  `TradeLogbookEntry.usage`/`setUsage`; Zielspalte sortiert nach Verwendung.
- Editor: Picker „Verwendung“ ersetzt „Verkaufen in“; bei Produktion/Verbrauch
  sind Verkaufsplan-Felder, Status und Verkäufe (sofern leer) ausgeblendet.
- Test `usageClosesTheWholeEntryAndReturnsToASale`; PRODUCT ergänzt.

Prüfung (automatisch): `swift test` 625 + 72 Tests grün, `EVEStaticDataKit`
grün, `xcodebuild … test` (Debug, arm64) TEST SUCCEEDED. Nicht in der App
bedient, keine Eigentümerabnahme. Offen: `Documentation/HANDEL_PLAN.md` nennt
historisch noch „Fertigung, ignoriert“.

## 26. Oktober 2026 – Handel: Kachelbreite an Fensterbreite angepasst

Ziel: Eigentümerauftrag (Screenshot). Die Gruppentabellen im Handel ragten
nebeneinander über den Bildschirmrand; sie sollen sich an die Breite anpassen
und sonst untereinander stehen.

Befund: Das Kachelraster nutzte noch `GridItem(.adaptive(minimum: 660))` aus
der Zeit mit vier Zahlenspalten; die kompakte Tabelle hat inzwischen neun
(Name 200 + 9 × (96 + 4) + Kachelrand 32 ≈ 1.132 pt), daher wurden rechte
Spalten abgeschnitten.

Umfang (implementiert): `TradeView.compactTileMinimumWidth` berechnet die
Mindestbreite aus den Spaltenkonstanten und steuert das adaptive Raster.
Die kompakte Tabelle liegt in `ViewThatFits`; passt sie nicht, scrollt sie
innerhalb der Kachel horizontal. Rechenregeln unverändert. PRODUCT ergänzt.

Prüfung (automatisch): `swift build` grün, `swift test` (Root und
`EVEStaticDataKit`) grün, `xcodebuild … test` (Debug, arm64) TEST SUCCEEDED.
Nicht in der App sichtgeprüft, keine Eigentümerabnahme.

## 26. Oktober 2026 – Handel: Pfeilschwellen gekoppelt

Ziel: Eigentümerauftrag. Pfeil- und Doppelpfeilschwelle sollen sich bedingen;
der Doppelpfeil muss mindestens 1 % über dem Pfeil liegen.

Umfang (implementiert):
- `TradeDifferenceIndicator.coupledPercents` normalisiert beide Werte
  (Bereich 1–1.000 %, Doppelpfeil ≥ Pfeil + 1 %); `classify` hebt eine zu
  niedrige Doppelpfeilschwelle ebenso auf Pfeil + 1 % an.
- `TradeView`: Stepper über gekoppelte Bindings; Erhöhen des Pfeils schiebt
  den Doppelpfeil mit, die Untergrenze des Doppelpfeil-Steppers ist Pfeil + 1.
  Gespeicherte Altwerte werden beim Lesen normalisiert.
- Tests in `TradeCalculatorTests`; PRODUCT ergänzt.

Prüfung (automatisch): `swift build` grün, `swift test` 624 + 72 Tests grün,
`xcodebuild … test` (Debug, arm64) TEST SUCCEEDED. Nicht in der App bedient,
keine Eigentümerabnahme.

## 26. Oktober 2026 – Dashboard: Leistung und Ressourcenverbrauch

Ziel: Eigentümerauftrag. Das Dashboard ist sehr langsam; es soll schneller und
ressourcenschonender werden, ohne Funktionen einzuschränken.

Befund (Codeanalyse, gemessene Blobgrößen des lokalen Stores nur lesend):
rund 15 Charaktere mit zusammen etwa 3,5 MB Asset-, 2,2 MB Blueprint- und
1,3 MB Job-Snapshots. `wealthInputs` dekodierte all das auf dem Main-Thread,
und zwar bei jeder Änderung eines `lastSyncAt` – während eines Abgleichs also
je synchronisiertem Charakter, auch wenn die Bewertung danach wegen einer
laufenden Bewertung sofort verworfen wurde. Die Bewertungsprojektionen liefen
ebenfalls auf dem Main-Actor. Der `@Query` lud alle `AppSetting`-Werte
(≈1,35 MB), jede fremde Einstellungsänderung renderte das Dashboard neu; der
minütliche `TimelineView` renderte das ganze Dashboard; Autorisierungen,
Wallet-Portfolio und negative Reaktionen wurden pro Auswertung mehrfach
dekodiert bzw. sortiert; Charakter-Sparklines suchten quadratisch im Verlauf.

Umfang (implementiert):
- `DashboardWealthRawInput`: Rohdaten werden auf dem Main-Actor gelesen und
  per `Task.detached` dekodiert; Nichtverfügbar-Zustände und Diagnosen wie
  bisher.
- Bewertungs-Task überspringt das Dekodieren während eines vollständigen
  Abgleichs (dieser bewertet am Ende selbst) und während einer laufenden
  Bewertung (die Eingaben wären ohnehin verworfen worden).
- `RuntimeState.refreshDashboardWealth`: Job-, In-Produktion- und
  Vermögensprojektion laufen außerhalb des Main-Actors.
- `@Query` auf `dashboard.*` begrenzt; `TimelineView` nur um die Jobkarten.
- Caches ohne Beobachtung: Autorisierungen, gemeinsamer Vermögensverlauf
  (Dashboard und Nettowert), vorbereiteter Jobsnapshot je Eingabeidentität.
- Wallet-Portfolio und negative Reaktionen einmal je Auswertung,
  Charakter-Sparklines in einem Durchlauf.
- Tests `DashboardWealthRawInputTests`; PRODUCT ergänzt.

Prüfung (automatisch): `swift build` grün, `swift test` 623 Tests grün (vor
Hinzufügen der neuen Testdatei), danach `DashboardWealthRawInputTests` 2 Tests
grün; `EVEStaticDataKit` 13 Tests grün; `xcodebuild … test` (Debug, arm64)
TEST SUCCEEDED. Keine Laufzeitmessung in der App, nicht live geprüft, keine
Eigentümerabnahme.

Offen: Sichtprüfung und Geschwindigkeitseindruck durch den Eigentümer; bei
weiterhin spürbaren Hängern gezielte Messung (Instruments/`sample`) während
eines Dashboard-Abgleichs.

## 26. Oktober 2026 – Lagerverkauf-Abgleich: nur aktuelle Fehler anzeigen

Ziel: Eigentümerauftrag. Hinweise und nicht erkannte Zeilen sollen bei einer
neuen Eingabe verschwinden; es sollen immer nur aktuelle Fehler zu sehen sein.

Umfang (implementiert):
- `StockSaleEntryList.removingUnresolved` entfernt nicht erkannte Einträge
  und behält erkannte in Reihenfolge.
- `StockSaleComparisonView`: Nicht leere Änderung der Eingabebox leert
  Einfügehinweise und nicht erkannte Zeilen (gespeicherte Liste wird
  aktualisiert). „Liste ersetzen“/„Zur Liste hinzufügen“ verwerfen alte
  nicht erkannte Zeilen vor dem Zusammenführen, auch wenn die neue Eingabe
  keine Einträge ergibt oder die SDE-Prüfung scheitert.
- Test in `StockSaleComparisonTests` ergänzt; PRODUCT aktualisiert.

Prüfung (automatisch): `swift test` 623 Tests grün,
`EVEStaticDataKit` 13 Tests grün, `xcodebuild … test` (Debug, arm64)
TEST SUCCEEDED. Nicht live in der App geprüft, keine Eigentümerabnahme.

Offen: Sichtprüfung in der App durch den Eigentümer.

## 26. Oktober 2026 – Lagerverkauf-Abgleich: Tabellenbreite und Detailschalter

Ziel: Eigentümerauftrag. Die Abgleichstabelle soll die Fensterbreite nutzen
und per Kippschalter auf die wesentlichen Spalten reduziert werden können.

Umfang (implementiert):
- `StockSaleComparisonView`: Name- und Zahlenspalten sind flexibel und
  dehnen sich auf die gemessene sichtbare Breite; unter der Mindestbreite
  bleibt die Tabelle horizontal scrollbar. ME, TE, Entfernen und Empfehlung
  behalten feste Breiten.
- Schalter „Kosten- und Marktdetails anzeigen“ (`stock-sale.shows-cost-details`,
  Standard an) blendet Material-, Installations-, Blueprint-, Logistikkosten,
  Neuproduktion/Stück, bester Sell, bester Buy und Buy-Tiefe aus. Die
  Kostenerklärung wandert bei ausgeblendeten Details als Hilfetext auf den
  Mindestpreis Sell-Order. Rechenregeln und Sortierung unverändert.
- Lokalisierung de/en, PRODUCT, Lagerverkauf-Plan.

Prüfung (automatisch): `swift build` und `swift test` 623 Tests grün;
`xcodebuild … test` (Debug, arm64) TEST SUCCEEDED. `EVEStaticDataKit`
unverändert, nicht erneut getestet. Nicht live in der App geprüft, keine
Eigentümerabnahme.

- War eine der ausgeblendeten Spalten die aktive Sortierung, fällt die
  Sortierung beim Ausblenden auf Empfehlung absteigend zurück.

Offen: Sichtprüfung in der App durch den Eigentümer.

## 26. Oktober 2026 – Dashboard: Karte „Top-Chancen“ entfernt

Ziel: Eigentümerauftrag. Die Karte „Top-Chancen“ (P9 des Hub-Chancen-Plans)
vom Dashboard entfernen, einschließlich aller nicht mehr benötigten Codereste.

Umfang (implementiert):
- Dashboard: `DashboardTopOpportunitiesPanel` und
  `DashboardNavigationRequest.plannerLaunch` samt Übergabe in `ContentView`
  entfernt.
- Hub-Chancenansicht: Meldung der sichtbaren Zeilen (`HubTopPublishTrigger`,
  `publishHubTopOpportunities`) entfernt.
- `RuntimeState`: `hubTopOpportunities`, Laden beim Start und
  `HubTopOpportunityStore` entfernt.
- Core: `HubTopOpportunityEntry`, `HubTopOpportunityResult` und
  `HubTopOpportunityStore` entfernt.
- Nur von der Karte genutzte Lokalisierungen (de/en) und die beiden
  zugehörigen Tests entfernt.
- Doku: PRODUCT, ARCHITECTURE, PROJECT_STATE, ACCEPTANCE, Hub-Chancen-Plan.

Prüfung (automatisch): `swift test` 623 Tests grün; `xcodebuild … test`
(Debug, arm64) TEST SUCCEEDED. `EVEStaticDataKit` unverändert, nicht erneut
getestet. Nicht live in der App geprüft, keine Eigentümerabnahme.

Offen: Eine früher geschriebene Datei `market/hub-top-opportunities.json` im
Datenordner wird nicht mehr gelesen und wurde nicht gelöscht.

## 26. Oktober 2026 – Lagerverkauf-Abgleich: Einfügen aus der Asset-Liste

Ziel: Eigentümerauftrag. Kopien aus der EVE-Asset-Liste im Format
`Item ⇥ Typ ⇥ Anzahl` direkt einfügen können; weitere im Client
eingeblendete Spalten ignorieren; Eingabehinweis über dem Eingabefeld.

Umfang (implementiert):
- `StockSalePasteParser`: Bei Tab-Zeilen ist die Anzahl nicht mehr fest
  Spalte 2, sondern die erste weitere Spalte aus nur Ziffern und
  Tausendertrennern. Text- und Einheitenspalten werden übersprungen; ohne
  numerische Spalte gilt 1, 0/Überlauf bleibt `invalidQuantity`.
  Folge: `Name ⇥ abc` ist kein Fehler mehr, sondern Menge 1.
- `StockSaleComparisonView`: Hinweis über dem Feld mit Formatbeschreibung
  und Beispielzeile (de/en).
- Doku: PRODUCT (Lagerverkauf-Abgleich, Einfügen), Lagerverkauf-Plan B.

Bekannte Grenze: Steht eine rein numerische Zusatzspalte (z. B. Meta-Stufe)
vor einer leeren Anzahl, wird deren Wert als Menge gelesen.

Prüfung (automatisch): `swift test` 624 Tests grün, darunter neuer Test mit
den Zeilen aus der Eigentümer-Kopie und Zusatzspalten;
`xcodebuild … test` (Debug, arm64) TEST SUCCEEDED. Nicht live in der App
geprüft, keine Eigentümerabnahme.

## 25. Oktober 2026 – Lagerverkauf-Abgleich

Ziel: Eigentümerauftrag. Vorrätige oder produzierte Items je Hub gegen eine
Neuproduktion bewerten: Welchen Preis muss ich je Stück mindestens verlangen,
inklusive aller Produktionskosten und Marktgebühren?

Entscheidungen des Eigentümers: siehe
[Lagerverkauf-Plan, Abschnitt A](Documentation/LAGERVERKAUF_PLAN.md) (Kosten aus
der Hub-Chancen-Rechnung, Einfügen aus dem Spiel mit englischen und deutschen
Namen, Gewinnschwelle für Sell-Order und Direktverkauf, alle Spalten sichtbar,
unbekannte Werte immer am Ende, Gleichstand → Direktverkauf).

Umfang (implementiert):
- P1 SDE: `StaticItemTypeSnapshot.germanName` aus `name.de` (Kit-Mapper,
  optional, kein neuer Fehlerpfad). Katalogadapter 7 mit Tabelle
  `item_type_localized_names` in beiden Schreibwegen; neue Abfrage
  `resolveItemTypeNames(_:)` (englisch vor deutsch, mehrdeutig, Altkatalog →
  `localizedNamesUnavailable`).
- P2 Core `Trade/StockSaleComparison.swift`: Einfügeparser, gespeicherte
  Liste mit Summierung, `StockSaleProductionCostProjector` (Hub-Chancen-
  Kostenkette mit leerem Lager), `StockSaleComparisonCalculator`,
  `StockSaleRowSorter`.
- P3 App: Seitenleisten-Eintrag `stockSaleComparison` nach dem
  Handelslogbuch, `StockSaleComparisonView` mit Hub-Wahl, Einfügen,
  nicht erkannten Zeilen, Tabelle mit 21 Spalten, ME/TE je Zeile, Speicherung
  unter `stock-sale.items.v1`. Kostenblatt, Wallets und ISK-Parser der
  Hub-Chancen in `OpportunityCostInputs` zusammengeführt (ohne
  Verhaltensänderung). Lokalisierung de/en, Xcode-Projekt um drei Dateien
  ergänzt.
- P4 Dokumentation: `Documentation/LAGERVERKAUF_PLAN.md`, `PRODUCT.md`,
  `ARCHITECTURE.md`, `ROADMAP.md`, `Documentation/ACCEPTANCE.md`.

Prüfung (automatisch):
- Neue Tests: `StockSaleComparisonTests` (10), Katalog-Namensauflösung,
  Kit-Mapper `name.de`, App-Test Navigation und Speicherung. Bestehende
  Katalogtests auf `catalog-v7` angepasst.
- `swift build` erfolgreich; `swift test` 623 Swift-Testing-Tests in 44
  Suites und 71 Tests in 3 Suites bestanden; `swift test --package-path
  Packages/EVEStaticDataKit` 13 Tests bestanden; `xcodebuild … test`
  unsigniert `TEST SUCCEEDED`.

Nicht geprüft: Start der App und Sichtprüfung der Ansicht; echter SDE-Import
mit deutschen Namen; Einfügen echter Zwischenablage-Inhalte aus dem Spiel.

Offen: einmaliger „Neuimport des aktuellen Katalogs“ durch den Eigentümer für
deutsche Namen; Live- und Eigentümerabnahme nach Abschnitt E des Plans.

## 25. Oktober 2026 – Planner: Kachel „Kosten pro Item“ in der Finanzübersicht

Ziel: Eigentümerauftrag. Am Ende der Finanzübersicht eine Kachel, die zeigt, zu
welchem Preis Items mindestens in den Markt gestellt werden müssen.

Umfang (implementiert):
- Neuer Abschnitt `PlannerFinanceSection.costPerItem` als letzte Karte. Wert ist
  das bestehende `productionCostPerOutputUnit` (Produktionskosten inklusive
  Lieferung ÷ erzeugte Endprodukteinheiten); keine neue Rechenregel.
- Anzeige mit bis zu zwei Nachkommastellen, damit günstige Items nicht
  irreführend gerundet werden. Hinweis „vor Marktgebühren“; bei mehreren
  Produkten als Durchschnitt gekennzeichnet. Details: Gesamtkosten inklusive
  Lieferung und erzeugte Einheiten.
- Lokalisierung de/en ergänzt, PRODUCT.md aktualisiert.

- Nachauftrag des Eigentümers: zusätzlich Mindestverkaufspreis inklusive
  Maklergebühr und Verkaufssteuer. Core: `listingFeeRates` (Sätze aus den
  Szenarien „Eingestellter Verkauf“) und `minimumListingPricePerOutputUnit`
  = Kosten pro Item ÷ (1 − Steuer − Makler), Umkehrung der bestehenden
  Nettoerlösregel. Karte zeigt den Wert im Hinweis, Details zeigen Sätze und
  Formel. Test in `IndustryPlannerTests` (5 % / 1 % → Kosten ÷ 0,94; unbekannte
  Kosten → nicht verfügbar).
- Zweiter Nachauftrag nach Sichtprüfung: Werte getauscht. Groß steht der
  Mindestpreis inklusive Verkaufssteuer und Maklergebühr, darunter der Wert ohne
  Gebühren; ohne bekannte Sätze bleibt groß der Wert ohne Gebühren mit Hinweis.

Prüfung (automatisch): `swift build` erfolgreich, `swift test` grün (612 Swift-
Testing- und 70 XCTest-Tests), natives Xcode-Debug-Build erfolgreich.
`EVEStaticDataKit` unverändert, nicht erneut getestet.
Offen: Sichtprüfung in der App durch den Eigentümer; Gebühren für
Preisänderungen und Weitertransport sind nicht enthalten.

## 25. Oktober 2026 – Planner: Aufteilung je Stufe abschaltbar, Slots nur aus Charakteren

Ziel: Eigentümerauftrag. Im Planner einzeln steuern, ob die Aufträge von
Zielprodukt und Zwischenprodukten aufgeteilt werden; manuelle Slot-Zahlen
entfallen, weil die Slots aus den Industrie-Charakteren und ihren Skills kommen.

Entscheidungen des Eigentümers:
- zunächst „Schalter aus = nur die Höchstdauer entfällt“; nach der ersten
  Prüfung in der App (18 Runs wurden weiter auf 19 Slots zu 9 × 2 verteilt)
  geändert in „Schalter aus = gar nicht teilen, Planzeilen behalten“,
- BPC-gedeckte Runs bleiben eigene Aufträge,
- Standard beide an, je Plan gespeichert,
- manuelle Slot-Felder entfernen, ohne freigegebenen Charakter 1 Slot je Bereich.

Umfang (implementiert):
- `IndustryJobSplitting` (Core) im `IndustryPlanningContext` und als
  optionales Feld im `IndustryPlanSnapshot`. Ausgeschaltet überspringt
  `reconcileJobPieces` für diese Stufe `splitRuns` und beim Zielprodukt das
  Zusammenfassen der Planzeilen.
- Planner: zwei Schalter in der Bauauftragsliste, Entwurf unter
  `planner.job-splitting.draft.v1`, sofortige Neuberechnung; historische Pläne
  zeigen die Wahl schreibgeschützt. Die Zwischenstufe mit dem Schlüssel
  `planner.job-length-limits.draft.v1` war nur lokal im Einsatz; dort
  gespeicherte Wahl wird nicht übernommen (Standard wieder an).
- `resolvedSlotGroups` nutzt ohne freigegebenen Charakter
  `fallbackSlotsPerPool = 1`; die drei Slot-Felder und `SlotCountField` sind
  aus den Industrieeinstellungen entfernt. Gespeicherte Felder bleiben im
  Codable-Format.

Prüfung (automatisch): Tests für ungeteiltes Zielprodukt (12, 6, 6) samt
Snapshot, ungeteilte Zwischenprodukte und 1-Slot-Fallback; Planner-Tests mit
mehreren Slots nutzen einen freigegebenen Charakter. `swift test` (607 + 70
Tests) und natives `xcodebuild … test` (Debug) grün. In der laufenden App noch
nicht erneut geprüft.

## 25. Oktober 2026 – Bauauftragsliste: keine zersplitterten Endproduktaufträge

Ziel: Eigentümermeldung. Ein Plan mit Confessor 12 + 6 + 6 Runs erzeugte
viele kleine Aufträge; dieselbe Stücknummer („Auftrag 1 von 4“) erschien
mehrfach.

Ursache:
- `reconcileJobPieces` teilte jeden Endprodukt-Auftrag je Planzeile getrennt;
  jede Zeile füllte für sich alle Slots.
- `splitRuns` rechnete Mindest- und Höchstdauer nur über die Gesamtdauer. Bei
  ganzen Runs entstanden Teile unter der Mindestdauer (6 × 20 Std. →
  2, 2, 1, 1) oder über der Höchstdauer.

Umfang (implementiert):
- Endprodukt-Aufträge ohne konkrete BPO/BPC werden bei gleichem Bauplan, ME, TE
  und gleicher Anlage vor dem Teilen zusammengefasst.
- `splitRuns` begrenzt die Stückzahl über Mindest- und Höchst-Runs je Teil.

Prüfung (automatisch): neuer Planner-Test für drei Zeilen desselben Produkts,
erweiterter Aufteilungstest; `swift test` (606 Tests) und natives
`xcodebuild … test` (Debug) grün. Nicht in der laufenden App geprüft.

Ebenfalls gemeldet: Der Kaufen/Lager-Umschalter beeinflusse andere Items. Der
Eigentümer hat das am 25.10.2026 als Fehlbeobachtung zurückgezogen; keine
Änderung.

## 24. Oktober 2026 – Hub-Chancen: Zwischenprodukte als Eigenbau

Ziel: Eigentümerauftrag. Die Chancenzeile soll Bauteile wie Komponenten nicht
nur kaufen, sondern aus ihren Materialien rechnen, als würde man sie
produzieren.

Entscheidungen des Eigentümers:
- rekursiv bis zu den Rohstoffen,
- Installation und Reaktion der Zwischenaufträge genau gerechnet,
- je Knoten das Günstigere aus Eigenbau und Kauf,
- umschaltbar, Standard an,
- Reaktionen ohne ME und TE.

Umfang (implementiert):
- `ComponentCostResolver` im Analyzer und `ManufacturingOpportunityComponentBuild`
  je Eingangsstoff. `componentBuildsResolved` steht im Snapshot.
  `MarketPriceEngine.sortedOrders` wird je Typ einmal vorbereitet.
- `ManufacturingOpportunityComponentBuildPolicy` wird in der
  Kandidatenprojektion vor Lager, Logistik und Kosten angewendet.
- Die Scans übergeben die Zwischenprodukt-ME und die Produktionssperrliste der
  Production Basis an den Analyzer.
- Der Schalter „Zwischenprodukte selbst bauen“, der Hinweis für alte Scans und
  der Mouse-Over der Gesamtkosten sind eingebaut.

Prüfung (automatisch):
- 8 neue Tests decken ab:
  - Eigenbau ist günstiger, Kauf ist günstiger,
  - fehlende Sell-Order samt entfernter Warnung,
  - Sperrliste, fehlender Adjusted Price, zu prüfende Anlage,
  - Reaktionszwischenstufe ohne ME-Einfluss und ohne Reaktionsanlage,
  - Zwischenprodukt-ME,
  - Rezeptzyklus,
  - Dekodierung alter Materialien.
- `swift test`: 605 Tests in 43 Suites plus 70 in 3 Suites bestanden.
- `xcodebuild … test`: `** TEST SUCCEEDED **`.
- `EVEStaticDataKit` separat: 12 Tests bestanden.

Nachtrag 25.10.2026: Der Eigentümer sah keinen Mouse-Over an den
Gesamtkosten. Mögliche Ursachen waren, dass die Hover-Fläche nur die Ziffern
abdeckte und dass ein älterer Scan nur den Betrag zeigte. Jetzt gilt die
Hilfe für die ganze Zelle (alle Tabellenzellen). Sie nennt immer Material,
Installation, Bauplan und Logistik sowie den Eigenbau-Stand. `swift test`
(606 + 70) und `xcodebuild … build` sind bestanden. Zwei vorherige volle Läufe
scheiterten in `Full-store recovery` mit Sperrdatei-Fehlern, die mit dieser
Änderung nichts zu tun haben. Diese Suite lief isoliert zweimal und im
nächsten vollen Lauf durch. GUI nicht geprüft.

Nachtrag 25.10.2026 (Ursache Tooltips): Der Eigentümer meldete, dass
nirgends im Programm Tooltips erscheinen. Gemessen wurde per Prozess-ID mit
einem Werkzeug, das sichtbare Tooltip-Fenster zählt, sowohl an einer
isolierten Instanz mit erfundenem Fixture-Scan als auch, mit Freigabe, an der
laufenden App, dort nur Mausbewegung und eine Navigation. Ergebnis: Ist die
App aktiv, erscheinen Tooltips (4/4); ist ein anderes Programm aktiv, nie
(0/3). Ursache ist das AppKit-Standardverhalten, nicht der Ansichtscode.
Korrektur: `InactiveWindowToolTips` setzt für jedes App-Fenster
`allowsToolTipsWhenApplicationIsInactive`. Danach erscheinen Tooltips auch bei
inaktiver App (3/3) und weiterhin bei aktiver App (2/2). `swift test`
(607 + 70) und `xcodebuild … build` sind bestanden. Die Abnahme durch den
Eigentümer steht aus.

Nachtrag 25.10.2026 (Klick-Erklärung): Der Eigentümer meldete, dass die
Tooltips weiterhin nicht erscheinen, und wählte die Klickvariante.
`ExplainedTableCell` ersetzt den Tooltip an Kosten, Tagesbedarf,
Vertragspreis und Vertragsgewinn: Akzent-Leuchtrahmen, beim Überfahren
verstärkt, Popover per Klick. Die Prüfung lief in der isolierten Instanz mit
erfundenem Fixture-Scan: Der Rahmen ist sichtbar, und der Klick auf die
Kosten-Zelle öffnet das Popover mit Aufteilung und Eigenbau-Stand
(Bildschirmfoto). `InactiveWindowToolTips` bleibt erhalten; die Ursache für die
fehlenden Tooltips beim Eigentümer ist damit nicht bestätigt.

Nachtrag 25.10.2026 (Kosten-Erklärung): Auf Wunsch des Eigentümers zeigt
die Kosten-Erklärung oben Gesamtkosten, Material und Installation und darunter
die Liste der Eingangsstoffe mit Menge, Stückpreis, Gesamtpreis und Bezug.
Die Kopfzeilen nutzen den gemeinsamen sortierbaren Tabellenkopf
(`SortableTableHeader`). Die Logik steckt in
`ManufacturingOpportunityMaterialCostLine` und
`ManufacturingOpportunityMaterialCostSort` und ist mit 2 neuen Tests
abgedeckt. Die isolierte Fixture-Instanz zeigt das Popover korrekt
(Bildschirmfoto).

Nachtrag 25.10.2026 (Multibuy): Die Kosten-Erklärung hat jetzt den Knopf
„Für EVE Multibuy kopieren“. `ManufacturingOpportunityMultibuy` liefert die
gekauften Eingangsstoffe abzüglich des nutzbaren Lagerbestands und lässt
Eigenbau-Eingangsstoffe aus; der Text entsteht über `EVEMultibuyExport` wie im
Planner. Ein neuer Test prüft Lagerabzug und den Ausschluss von Eigenbau. In
der isolierten Fixture-Instanz stand nach dem Klick „Fixture Mineral 101“ in
der Zwischenablage. Dabei wurde die Zwischenablage des Eigentümers
überschrieben. Die Materialliste im Popover bekommt eine feste Höhe, weil sie
sonst neben dem neuen Bereich auf Höhe 0 zusammenfiel.

Nachtrag 25.10.2026 (Multibuy volle Menge): Auf Wunsch des Eigentümers
kopiert Multibuy immer die volle Menge der gekauften Eingangsstoffe.
`ManufacturingOpportunityMultibuy.stockCoverage` liefert, was das Lager davon
schon deckt. Das steht in roter Schrift neben dem Knopf. Der Test ist
angepasst; in der isolierten Instanz stand „Fixture Mineral 100“ in der
Zwischenablage. Die Zwischenablage des Eigentümers wurde danach
wiederhergestellt. Der rote Hinweis wurde nur per Test geprüft, nicht
sichtbar, weil die isolierte Instanz kein Lager hat.

Nachtrag 25.10.2026 (Einkaufsliste mit Rohstoffen): Am Beispiel Charon zeigte
der Eigentümer, dass Multibuy die gebauten Komponenten statt der zu kaufenden
Rohstoffe brauchte. Jetzt gilt:
- `ComponentCostResolver` führt die gekauften Rohstoffe je Knoten mit.
- `ManufacturingOpportunityComponentBuild.purchases` speichert sie, die Namen
  stehen einmal je Scan in `componentPurchaseNames`.
- `ManufacturingOpportunityMultibuy.shoppingList` fasst Direktkäufe und die
  Rohstoffe der Eigenbau-Bauteile zusammen und skaliert sie bei geänderten
  Runs oder ME.
- Das Popover hat den Abschnitt „Einkaufsliste“ mit Lagerspalte; der rote
  Hinweis steht neben dem Knopf.

Tests: 2 neue bzw. angepasste Tests. Die isolierte Fixture-Instanz mit einem
baubaren Bauteil kopierte „Fixture Isogen 27 / Fixture Mineral 235“, wie
erwartet: 100 direkt plus 3 × 50 × 0,9 bzw. 3 × 10 × 0,9 aus dem Eigenbau.
Die Zwischenablage des Eigentümers wurde wiederhergestellt.

Nachtrag 25.10.2026 (Gruppen): Die Einkaufsliste ist nach SDE-Gruppen
sortiert und hat eine Spalte „Gruppe“; Multibuy kopiert in der angezeigten
Reihenfolge. Der Scan lädt dafür die Klassifikationen aller beteiligten
Typen, also auch der Materialien, und speichert `materialGroupNames` einmal
je Scan. Ein neuer Test prüft Gruppenreihenfolge, unbekannte Gruppen und den
Kopiertext. `swift test` (612 + 70) ist bestanden. Die Fixture-Instanz zeigt
die Gruppenspalte (Bildschirmfoto). Ein neuer Scan ist nötig, damit Gruppen
erscheinen.

Offen:
- Wie stark der gespeicherte Scan durch die Rohstofflisten wächst, ist mit
  echten Daten nicht gemessen.
- Die Dauer eines echten Scans ist mit der Rekursion nicht gemessen. Die
  Stopwatch-Phase `analysis` im Protokoll zeigt sie beim nächsten Scan.
- Die Abnahme der Zahlen mit echtem Scan durch den Eigentümer steht aus.

## 24. Oktober 2026 – Hub-Chancen: ruhiges Laden, Favoriten oben, „Zum Planner hinzufügen“

Ziel: Eigentümerauftrag. Main-, Home- und Coalition-Hub-Chancen sprangen beim
Öffnen mehrfach auf den Spinner, ein Stern-Klick verzögerte die Ansicht,
Favoriten standen nicht oben, und „Bauen“ war nur Text.

Befund:
- Jede Abweichung des `ManufacturingOpportunityCandidateProjectionTrigger`
  setzte die Tabelle auf den Spinner. Beim Öffnen änderten Analyse, Lager,
  Planreservierungen (neue UUID je Vorbereitung), Vertragsreferenzen,
  Inventionsschätzungen (neue UUID je Lauf) und LP-Angebote den Trigger
  nacheinander.
- Die Favoriten-IDs standen immer im Trigger, deshalb rechnete jeder Stern-Klick
  alle Zeilen neu.
- Die Main-Ansicht las den Zustand von Home und Coalition mit und wurde daher
  bei deren Scan-Fortschritt neu ausgewertet.

Umfang (implementiert):
- Die zuletzt fertige Tabelle bleibt sichtbar, im Kopf steht „Wird
  aktualisiert“. Es gibt nur noch einen Ladezustand vor der ersten Projektion,
  und das gilt auch während der Reservierungsvorbereitung.
- Inhaltsbasierte Revisionen: Planreservierungen über den Payload-Hash, die
  Inventionsrevision nur bei geänderten Schätzungen.
- Favoriten stehen nur bei „Nur Favoriten“ im Trigger.
  `ManufacturingOpportunityFavoriteOrdering.favoritesFirst` stellt sie nach der
  Projektion stabil voran.
- Der umrandete Button „Zum Planner hinzufügen“ ersetzt in den Chancenzeilen
  und in der Dashboard-Karte „Bauen“. Die Übergabe hängt an einen vorhandenen
  Entwurf an (`PlannerLaunchInputPolicy.mode`). Die Rückfrage
  „Ersetzen/Hinzufügen/Behalten“ ist entfernt.

Prüfung (automatisch):
- `swift test`: 597 Tests in 42 Suites bestanden, davon 3 neue Tests zur
  Favoritenreihenfolge. Den Übergabetest auf Anhängen umgestellt.
- `xcodebuild … test` (Debug, arm64, eigene DerivedData): `** TEST SUCCEEDED **`.
- `EVEStaticDataKit` separat: 12 Tests bestanden.
- Die GUI-Abnahme durch den Eigentümer steht aus.

Offen:
- Planner-Kosten auf Abruf in der Chancenansicht sind noch nicht umgesetzt.
  Die Planner-Endrechnung (Bauplankosten-Zuordnung, BPC-Bewertung,
  `RuntimeState.calculate`) steckt im Planner-Fenster und setzt globalen
  Zustand (`runtime.plan`). Eine saubere Wiederverwendung braucht eine
  Herauslösung, die der Eigentümer zuerst entscheiden muss.

## 24. Oktober 2026 – CI-Build mit Swift 6.1 repariert

Ziel: Eigentümerauftrag. Die CI (`macos-15`, Swift 6.1.2) scheitert seit
`008cd7b` beim Kompilieren: `closure captures 'esi' before it is declared` in
`CharacterSyncService.swift`. Ursache: Eine spätere lokale Kopie `let esi = esi`
verschattet die Eigenschaft für die ganze Funktion; Swift 6.4 (lokal) toleriert
das, Swift 6.1 nicht.

Umfang:
- `PrivateContractSyncService.synchronize`: lokale Kopie heißt `itemClient`.
- `RuntimeState.scienceCostInputs`: gleiche Fehlerklasse (Verwendung von
  `esi` vor `let esi = esi`), lokale Kopie heißt `marketClient`.
- Übrige `let x = x`/`let x = self.x`-Kopien geprüft: keine Verwendung vor der
  Deklaration. Keine Verhaltensänderung.

Prüfung (automatisch, lokal Swift 6.4):
- `swift test`: 594 Tests in 41 Suites plus 70 in 3 Suites bestanden.
- `xcodebuild … test`: `** TEST SUCCEEDED **`.

Nachtrag: Der CI-Lauf zu `cf9b060` kompilierte die Quellen, scheiterte aber
im Test `hubTopListRanksTheHubProjectionAndSkipsRowsWithoutPotential` an der
Typprüfung von Swift 6.1 (Zeitlimit beim `map` der Zeilen, Key-Path ohne
Kontext). Die Zeilen, Kandidaten und Einträge sind jetzt explizit typisiert,
die Kostenprojektion steht in einer lokalen Hilfsfunktion. Lokal erneut
`swift test` (594 + 70) und `xcodebuild … test` bestanden.

Offen:
- Mit Swift 6.1 nur über die CI prüfbar; der nächste CI-Lauf nach dem Push
  belegt die Korrektur.

## 24. Oktober 2026 – Gewinnpotenzial je Zeitraum (Zielhub und Region)

Ziel: Eigentümerauftrag. Zwei Spalten im Handel, die den Gewinn je Stück mit
der Stückzahl von „Zielhub N T“ bzw. „Region N T“ multiplizieren. Regeln:
[Handel-Plan, Abschnitt O](Documentation/HANDEL_PLAN.md).

Umfang:
- `TradeDisplayRow.hubProfitPotential`/`regionProfitPotential`,
  `TradeSortColumn.hubProfitPotential`/`regionProfitPotential` mit Sortierung.
- Handel: Spalten „Gewinnpot. Zielhub N T“ (bei einzigem Markt „(Region)“) und
  „Gewinnpot. Region N T“ nach „Gewinn/Tag (Region)“, ganze ISK, Tooltips,
  Warnfarbe bei unvollständigem Zielhub-Zeitraum. Texte en/de.

Prüfung (automatisch):
- `swift test`: 594 Tests in 41 Suites bestanden, neu
  `profitPotentialsMultiplyProfitWithWindowVolume`.
- `xcodebuild … test`: `** TEST SUCCEEDED **`; `EVEStaticDataKit`: 12 Tests.

Offen:
- Nicht in der laufenden App geprüft (Spaltenbreite bei Milliardenwerten);
  Eigentümerabnahme.

## 24. Oktober 2026 – Einstellung „Einziger Markt der Region“

Ziel: Eigentümerauftrag. In Tenerifis gibt es nur den Markt in UALX-3, die
Zielhub-Spalte (Ledger) zeigt aber weniger als die Region, weil komplett
gekaufte Orders nicht zählen. Die Einstellung erlaubt, für solche Hubs die
Regionshistorie als Zielhub-Volumen zu verwenden. Regeln:
[Handel-Plan, Abschnitt N](Documentation/HANDEL_PLAN.md).

Umfang:
- `TradingLocationConfiguration.isOnlyMarketInRegion` (Codable mit
  `decodeIfPresent`, nur geschrieben wenn gesetzt),
  `ProductionBasis.setOnlyMarketInRegion`, Zurücksetzen beim Ortswechsel.
- Markteinstellungen: Schalter „Einziger Markt der Region“ je Handelsort mit
  Erklärung.
- `HubTradedVolume.regionHistory`; `RuntimeState.tradeHubIsOnlyMarketInRegion`.
- Handel: Bei gesetztem Schalter am Zielhub zeigt „Zielhub N T (Region)“ die
  Regionshistorie, mit eigenem Tooltip. Texte en/de.

Prüfung (automatisch):
- `swift test`: 593 Tests in 41 Suites plus 70 in 3 Suites bestanden, neu
  `onlyMarketInRegionIsStoredPerLocationAndResetWhenTheLocationChanges` und
  `regionHistoryAsHubVolumeIsCompleteAndKeepsKnownZeros`.
- `xcodebuild … test`: `** TEST SUCCEEDED **`; `EVEStaticDataKit`: 12 Tests;
  `git diff --check` fehlerfrei.

Offen:
- Nicht in der laufenden App geprüft; Eigentümerabnahme (Schalter beim Home
  Hub UALX-3 setzen, speichern, Handel prüfen).
- Auf Auftrag des Eigentümers lokal auf `main` committet, nicht gepusht.

## 24. Oktober 2026 – Handel: Volumen am Zielhub und Beschriftung „Region“

Ziel: Eigentümerauftrag, das Handelsvolumen am Zielort zu zeigen. Prüfung
ergab: Die Spalte nutzte die Zielseite der Route, aber die ESI-Historie gilt
für die ganze Region; eine Historie je Station oder Struktur bietet ESI nicht.
Regeln: [Handel-Plan, Abschnitt M](Documentation/HANDEL_PLAN.md).

Umfang:
- `HubTradedVolume` und `ManufacturingOpportunityDemandSnapshot.hubTradedVolume`
  (in `MarketHistory.swift`): Summe der Ledger-Tageswerte des Zielhubs je
  Zeitraum mit Zahl der erfassten Tage.
- `TradeDisplayRow.hubTradedVolumes`, Sortierspalte `hubTradedVolume`.
- `TradeView`: neue Spalte „Zielhub N T“ (Warnfarbe bei fehlenden Tagen,
  Tooltip mit allen Zeiträumen); Umbenennung in „Region N T“,
  „Gewinn/Tag (Region)“ und „Ø Region/Tag“. Texte en/de.
- Begonnen erst nach dem Commit `9c7170a` der parallelen Sitzung.

Prüfung (automatisch):
- `swift test`: 591 Tests in 41 Suites plus 70 in 3 Suites bestanden, neu die
  Suite „Hub-exact traded volume“ (Fenstersummen, Abdeckung, unbekannte Tage,
  Sortierung).
- `xcodebuild … test`: `** TEST SUCCEEDED **`; `EVEStaticDataKit`: 12 Tests;
  `git diff --check` fehlerfrei.

Offen:
- Nicht in der laufenden App geprüft; Eigentümerabnahme.
- Auf Auftrag des Eigentümers lokal auf `main` committet, nicht gepusht.

## 24. Oktober 2026 – Hub-Märkte beim Start, Markthistorie einmal je Hub

Ziel: Eigentümerauftrag: Nach dem Programmstart musste der Handel die
Hub-Märkte erneut abrufen, obwohl der Startstatus Marktabrufe zeigte. Der
Abruf soll beim Start mit erfolgen. Ebenso soll die Markthistorie je Hub nur
einmal geladen werden.

Ursache:
- Die Startzeilen „Reaktionen“, „Mondmaterialien“ und „Mineralien“ laden
  eigene Marktsnapshots. Der Handel liest dagegen die Orderbücher der
  Hub-Scans, die nur im Arbeitsspeicher liegen. Der automatische Hub-Scan
  übersprang den Start, solange der gespeicherte Scan jünger als 6 Stunden
  war; der Handel hatte dann keine Orderbücher.
- Markthistorie: Vor dem täglichen ESI-Update reicht eine Historie nur bis
  vorgestern und galt deshalb bei jedem Aufruf als veraltet. Außerdem hing der
  Abruf an der Ansicht; Verlassen des Handels oder ein Marktgruppenwechsel
  brach ihn ab und verwarf alle bereits geladenen Items. Unverfügbare Items
  wurden jedes Mal neu angefragt.

Umfang:
- `ManufacturingOpportunityAutomaticRefreshPolicy.shouldRefresh` und
  `nextAutomaticRunAt` erhalten `hasSessionMarket`. Ohne Main-Hub-Orderbuch
  dieser Sitzung ist der Scan nach der Startverzögerung fällig.
  `RuntimeState.hasSessionMainHubMarket` prüft das Orderbuch des konfigurierten
  Main Hub. Abschalter und Planner-Vorrang gelten unverändert.
- `MarketVolumeHistorySnapshot.typeIDsNeedingLoad`: eine Historie ist aktuell,
  wenn sie bis gestern reicht oder heute (UTC) abgerufen wurde; unverfügbare
  Items werden nicht erneut angefragt.
- `RuntimeState.refreshTradeVolumeHistory` sammelt fehlende Items je Region
  und lädt sie in höchstens einer eigenen Task je Region, unabhängig von der
  Ansicht.

Prüfung (automatisch):
- `swift test`: 589 Tests in 40 Suites plus 70 in 3 Suites bestanden. Neu:
  `automaticOpportunityRefreshRunsAtStartupWithoutASessionOrderBook` und
  `historiesLoadedTodayAreNotRequestedAgain`.
- `swift test --package-path Packages/EVEStaticDataKit`: 12 Tests bestanden.
- `xcodebuild … test`: `** TEST SUCCEEDED **`.

Offen:
- Nicht in der laufenden App geprüft. Nach dem nächsten Start sollte der
  Handel nach dem automatischen Hub-Scan ohne manuellen Abruf Daten zeigen,
  und die Markthistorie sollte beim erneuten Öffnen keinen Fortschritt mehr
  zeigen.
- Der Hub-Scan läuft jetzt bei jedem Start einmal (vollständige Orderbücher
  aller drei Hubs) statt höchstens alle 6 Stunden.
- Eine Historie, die vor dem täglichen ESI-Update geladen wurde, bleibt bis
  zum nächsten UTC-Tag beim Stand von vorgestern.

## 24. Oktober 2026 – Region für alle gespeicherten Handelsorte

Ziel: Eigentümerauftrag nach dem Screenshot des Handels: „Die Region des Home
Hub ist unbekannt“. Die Region soll für alle Orte mitgespeichert und überall
verfügbar sein.

Ursache: Die Strukturdetails von ESI (`/universe/structures/{id}`) nennen nur
das Sonnensystem. `PlayerStructureOption` wurde deshalb ohne `regionID`
erzeugt, und ein als Hub gewählter Ort wurde ohne Region gespeichert.
NPC-Stationen hatten die Region bereits.

Umfang:
- `PlayerStructureSearchService`: Suche und Auflösung bekannter Strukturen
  ergänzen die Region über `SolarSystemSearchService.details`, einmal je
  System und Dienstinstanz. Ein nicht auflösbares System bleibt ohne Region.
- `ProcurementLocation.withRegionID` und `PlayerStructureOption.withRegionID`:
  ergänzen nur eine fehlende Region.
- `ProductionBasis.solarSystemIDsWithoutRegion` und `applyLocationRegions`
  für Handelsorte und `logistics.homeTradeHub`.
- `RuntimeState.resolveMissingLocationRegions()` läuft in
  `preparePlannerConfiguration`. Der Startschritt in `ContentView` schreibt nur
  die ermittelten Regionen in den gespeicherten Datensatz zurück; alle anderen
  Felder bleiben wie gespeichert. Kein Schema- oder Migrationswechsel, da
  `regionID` schon Teil des gespeicherten Orts war.

Prüfung (automatisch):
- `swift test`: 587 Tests in 40 Suites plus 70 in 3 Suites bestanden. Neu sind
  `storedLocationsWithoutRegionAreFilledFromTheirSolarSystem` und die erweiterte
  Erwartung `regionID` in
  `accessibleStructureSearchUsesBothScopesAndFiltersBySystem`.
  `StatusTransport` in `ESIRememberedFailureTests` beantwortet die
  Regionsabfragen jetzt getrennt und zählt nur Strukturabrufe, damit die
  bisherigen Zählerwartungen unverändert gelten.
- `xcodebuild … test`: `** TEST SUCCEEDED **`; `EVEStaticDataKit`: 12 Tests;
  `git diff --check` fehlerfrei.

Offen:
- Nicht in der laufenden App geprüft. Nach dem nächsten Programmstart sollte
  der Handel für den Home Hub UALX-3 keine unbekannte Region mehr melden und
  das Handelsvolumen laden. Das bestätigt der Eigentümer.
- Nicht committet.

## 24. Oktober 2026 – Handel: Handelsvolumen aus der ESI-Markthistorie

Ziel: Eigentümerauftrag, im Handel je Item zu zeigen, wie viel in den letzten
1, 2, 5, 7 und 30 Tagen gehandelt wurde, damit ein Item mit hoher Marge, aber
kaum Absatz erkennbar ist. Regeln und Rückfrage-Entscheidungen:
[Handel-Plan, Abschnitt L](Documentation/HANDEL_PLAN.md).

Umfang:
- Neu `Sources/EVENexusCore/Market/MarketHistory.swift`:
  `MarketHistoryWindow`, `MarketTypeVolumeHistory` (Ankertag, Fenstersummen,
  Ø/Tag) und `MarketVolumeHistorySnapshot` mit `merge`.
- `TradeHubMarketService.volumeHistory(typeIDs:regionID:progress:)`: ein Abruf
  je Item, höchstens vier parallel, Fehler je Item als „nicht verfügbar“.
- `TradeDisplayRow.volumeHistory` mit `tradedVolume`, `averageDailyVolume`
  und `dailyProfitPotential`; `TradeSortColumn` um drei Spalten erweitert,
  `TradeRowSorter` sortiert nach dem gewählten Zeitraum.
- `RuntimeState`: Historien je Region im Arbeitsspeicher, Fortschritt je
  Region, Nachladen nur fehlender oder veralteter Items.
- `TradeView`: Umschalter 1/2/5/7/30 T (`trade.volume-window`, Standard 7),
  Spalten „Gehandelt N T“ und „Gewinn/Tag“, in den Details „Ø gehandelt/Tag“,
  Tooltip mit allen Zeiträumen, Statuszeile für Laden, unbekannte Region und
  Items ohne Historie. Texte en/de.
- Xcode-Projekt: beide neuen Dateien eingetragen.
- Hinweis: Der bisher ungenutzte `MineralPriceTrendProjector` bleibt
  unverändert; der Mineral-Ticker nutzt weiterhin Orderbuchdaten.

Prüfung (automatisch):
- `swift test`: 586 Tests in 40 Suites plus 70 Tests in 3 Suites bestanden,
  darunter die neue Suite „Regional market history volume“ mit 9 Tests
  (Fenster, fehlende Tage, leere Antwort, Ankerregel, ungültige Zeilen,
  Gewinn/Tag, Merge, Service mit 404 und begrenzter Parallelität, dauerhafte
  Cache-Speicherung, Sortierung je Zeitraum).
- `xcodebuild … -configuration Debug -destination 'platform=macOS,arch=arm64'
  CODE_SIGNING_ALLOWED=NO test`: `** TEST SUCCEEDED **`.
- `swift test --package-path Packages/EVEStaticDataKit`: 12 Tests bestanden.
- `git diff --check` fehlerfrei.

Offen:
- Keine GUI-Sichtprüfung: Die isolierte Debug-Instanz (eigener Datenordner,
  eigene Preferences-Suite, Hintergrunddienste aus) öffnete aus der
  Agentenumgebung kein Fenster, weder direkt noch über `open -n`. Die echte
  App wurde nicht bedient.
- Live-Abruf gegen ESI (opt-in): Ankerregel mit echtem `Last-Modified`,
  Antwortzeiten und Rate-Limit-Gruppe des Endpunkts.
- Eigentümerabnahme. Nicht committet.

## 23. Oktober 2026 – Handel: Top-20 nach Gewinn/m³ oder ROI statt Diff %

Ziel: Eigentümerauftrag, die Rangfolge nach Diff % aus der Top-20-Kachel zu
entfernen. Eine hohe Preisdifferenz allein sagt nichts über den Gewinn. Regeln
und Rückfrage-Entscheidungen: [Handel-Plan, Abschnitt K](Documentation/HANDEL_PLAN.md).

Umfang:
- `TradeTopRankingMetric`: `profitPerCubicMeter` und neu `returnOnInvestment`;
  `difference` entfernt. Ein gespeicherter Altwert fällt auf Gewinn/m³ zurück.
- `TradeTopRanking`: gerankt wird nur bei bekanntem Gewinn > 0 und bekanntem
  Kennzahlwert > 0; die Zählung „ohne bekannten Wert“ bzw. „ohne positiven
  Gewinn oder Wert“ bleibt getrennt.
- `TradeView`: Umschalter Gewinn/m³ | ROI; bei ROI eine immer sichtbare,
  sortierbare ROI-Spalte nach Gewinn/m³ (nicht doppelt in den Details). Die
  Spalte Diff % bleibt in allen Kacheln. Hinweistexte en/de angepasst.
- Rechenregeln für Gewinn, ROI und Gewinn/m³ unverändert.

Prüfung (automatisch, isoliert unter `/private/tmp/claude-501/…/scratchpad/full-check`
mit eigenem Datenordner, Preferences-Suite, Modulcaches und
`EVE_NEXUS_DISABLE_BACKGROUND_SERVICES=1`):
- `swift test --disable-sandbox`: 573 Tests in 39 Suites plus 70 Tests in 3
  Suites bestanden, darunter die neuen Tests
  `topRankingByReturnOnInvestmentRanksOnlyKnownPositiveValues` und
  `topRankingNeverRanksAHighDifferenceWithoutPositiveProfit`.
- `swift test --package-path Packages/EVEStaticDataKit`: 12 Tests bestanden.
- `xcodebuild … -configuration Debug -destination 'platform=macOS,arch=arm64'
  CODE_SIGNING_ALLOWED=NO test`: `** TEST SUCCEEDED **`, 573 Tests.
- `git diff --check` für die geänderten Pfade fehlerfrei.
- Die Testzahlen enthalten die ESI-/Auth-Änderungen einer parallelen Sitzung,
  die inzwischen als `f0b5343` und `440b6fd` committet sind.

Offen:
- Keine GUI-Sichtprüfung: Mit isolierten Daten gibt es keine Marktdaten und
  damit keine Top-20-Kachel. Sichtabnahme mit echten Daten durch den Eigentümer.
- Auf Auftrag des Eigentümers lokal auf `main` committet, nicht gepusht.

## 23. Oktober 2026 – Handel: Top-20-Kachel, Teil 4 (Gesamtprüfung)

Ziel: Gesamtprüfung der Teile 1–3 gegen die sechs Eigentümerentscheidungen in
[Handel-Plan, Abschnitt J](Documentation/HANDEL_PLAN.md) und gegen AGENTS.md.
Keine neuen Funktionen.

Durchsicht des Diffs (Core, Tests, `TradeView`, Lokalisierung, Dokumente):
- Gewinn/m³ = `P ÷ v`. Ohne Gewinn oder ohne positives, endliches Volumen ist
  der Wert `nil`, nie 0 oder unendlich.
- Gerankt werden nur positive Werte. Unbekannte Werte und Werte ≤ 0 werden
  getrennt gezählt und ausgewiesen.
- Die Top-Kachel hat eine eigene Sortierung:
  - Beim Start und beim Wechsel der Kennzahl gilt Kennzahl absteigend.
  - Sonst bleibt die gewählte Sortierung erhalten.
  - Die übrigen Kacheln teilen weiter `sort`.
- Die Spalte Gewinn/m³ ist in allen Kacheln immer sichtbar.
- Die Kachel erscheint nur bei mehr als einer Kachel oder mehr als 20 Items.
- Alle Spalten sind sortierbar. Unbekannte Werte stehen deterministisch, der
  Tie-Breaker ist die Type-ID.
- Item-Namen werden über `EVEItemText` kopiert, Hub-Namen über
  `EVEEntityText`. „Ins Logbuch“ bleibt ein getrenntes Bedienelement.
- Befund: keine Abweichung, keine Korrektur nötig.

Prüfung (automatisch, isoliert unter `/private/tmp/claude-501/…/scratchpad/full-check`):
- `swift test --disable-sandbox --scratch-path …/build` mit
  `EVE_NEXUS_APPLICATION_SUPPORT_ROOT`, eigener Preferences-Suite und
  `EVE_NEXUS_DISABLE_BACKGROUND_SERVICES=1`:
  - Ergebnis: 548 Tests in 35 Suites plus 70 Tests in 3 Suites bestanden.
  - Der erste Lauf meldete 4 Fehler in „Build-specific SQLite SDE catalog“.
    Ursache: Eine parallele Sitzung änderte während des Laufs
    `SQLiteStaticCatalogTests.swift` (08:41:52, Laufbeginn 08:40:48).
  - Die Wiederholung auf dem aktuellen Stand war grün.
  - Die Handel-Dateien sind davon nicht betroffen.
- `swift test --package-path Packages/EVEStaticDataKit`: 11 Tests bestanden.
- `xcodebuild … -configuration Debug -destination 'platform=macOS,arch=arm64'
  CODE_SIGNING_ALLOWED=NO test`:
  - mit isolierten Daten, DerivedData und Modulcaches;
  - Ergebnis `** TEST SUCCEEDED **`, 548 Tests.
- `git diff --check` fehlerfrei. Die lokalen Dokumentlinks in PRODUCT.md,
  dev-diary.md und HANDEL_PLAN.md sind vorhanden.

Prüfung (visuell, isoliert):
- Aufbau: Debug-App aus dem Xcode-Testlauf mit eigenem Datenordner und eigener
  Preferences-Suite, ohne Hintergrunddienste.
- Datenbasis: nur der aktive SDE-Katalog (statische CCP-Daten) als Kopie, keine
  Nutzerdaten und keine Marktpreise.
- Bedienung ausschließlich über die PID der Debug-App:
  - Fenster über `CGWindowListCopyWindowInfo`, Aufnahme mit
    `screencapture -l`;
  - Bedienung über `AXUIElementCreateApplication(pid)`.
  - Eine parallel laufende andere Instanz blieb unberührt.
- Handel → Ships:
  - Die Kachel „Top 20“ steht vor Battlecruisers.
  - „Rangfolge nach“ schaltet zwischen Diff % und Gewinn/m³; gespeichert wird
    `profitPerCubicMeter`.
  - Leerzustand mit Hinweis und, bei Gewinn/m³, den nötigen Daten.
  - Fußzeile „Nicht gerankt: 421 Items ohne bekannten Wert“.
  - Die Spalte Gewinn/m³ steht in allen Kacheln.
  - Ein Klick auf „Gewinn/m³“ sortiert die Untergruppen-Kacheln gemeinsam
    absteigend; unbekannte Werte stehen nach Type-ID.
- Nicht prüfbar ohne Live-Marktdaten:
  - gerankte Zeilen, Werte und Farben;
  - die Spaltensortierung innerhalb der Top-Kachel.

Hinweis zur Darstellung: Ohne positive Werte zeigt der Chip „Top 0 von 421
Items“.

Offen:
- Prüfung mit echten Hub-Marktdaten.
- Eigentümerabnahme.

Commit:
- Auf Auftrag des Eigentümers ist die Reihe (Teile 1–4) als `9b4462f` auf
  `main` lokal committet, nicht gepusht.
- Gestagt wurden nur die eigenen Änderungen; Änderungen paralleler Sitzungen
  in denselben Dateien blieben ungestagt.
- Der gestagte Stand bestand für sich `swift test` mit 527 Tests in 35 Suites
  plus 66 App-Tests.

## 23. Oktober 2026 – Handel: Top-20-Kachel, Teil 3 (Kachel)

Ziel (Eigentümerentscheide 1, 2 und 4–6, [Handel-Plan, Abschnitt J](Documentation/HANDEL_PLAN.md)):
In einer gewählten Marktgruppe steht vor den Untergruppen-Kacheln die Kachel
„Top 20“ über alle Items des Teilbaums.

Änderung (`TradeView`):
- Zustand:
  - `trade.top-ranking` (AppStorage) speichert die Kennzahl; ein unbekannter
    Wert fällt auf Diff % zurück.
  - Eigene Umschalter für Quelle und Ziel (Standard Min-Sell).
  - Eigene Sortierung `topSort`. `nil` bedeutet: Kennzahl absteigend.
    - Der Wechsel der Kennzahl im Picker setzt sie zurück.
    - Andere Änderungen, etwa an den Seiten oder an den Marktdaten, erhalten
      sie.
- `displayRows` ist geteilt in `calculatedRows` (unsortiert) und die
  Sortierung. Die Untergruppen-Kacheln verhalten sich unverändert und teilen
  weiter `sort`.
- Gemeinsame Bausteine `tileFrame`, `countChip`, `sidePickers` und `tileTable`.
  Tabellenkopf und Zahlenköpfe bekommen die Sortierung als Binding.
- Die Zeilenkennung für „Ins Logbuch“ hat ein Präfix, damit Items in der
  Top-Kachel und in ihrer Untergruppe eindeutige Kennungen haben:
  `trade.row.<id>.add-to-logbook` bzw. `trade.top-tile.row.<id>.add-to-logbook`.
- Top-Kachel in voller Breite vor dem Kachelraster:
  - Bedingung: mehr als eine Kachel oder mehr als 20 Items;
  - Picker „Rangfolge nach“ (Diff % | Gewinn/m³);
  - Chips für Quelle und Ziel, Chip „Top N von M Items“;
  - Hinweis „Nur Items mit positivem Wert werden gerankt.“;
  - Leerzustand, bei Gewinn/m³ mit den nötigen Daten;
  - Fußzeile „Nicht gerankt: …“ mit getrennten Anzahlen;
  - Accessibility-IDs `trade.top-tile`, `.ranking`, `.source-side`,
    `.target-side`.
- Lokalisierung en/de für die neun neuen Texte.
- PRODUCT.md, Abschnitt Handel: Top-20-Kachel beschrieben.

Auslegung im Rahmen des Prompts:
- Der Chip nennt die tatsächlich gerankte Anzahl, also „Top 7 von 412 Items“,
  wenn nur 7 Items positiv sind. Im Normalfall lautet er „Top 20 von N Items“.
- Der Titel bleibt „Top 20“.

Rechenregeln unverändert.

Prüfung (automatisch):
- `swift build`: erfolgreich, keine Warnungen oder Fehler in `TradeView.swift`.
- `swift test --filter TradeTileTests`: 9 Tests in 1 Suite bestanden.
- Nativer Debug-Build (`xcodebuild … -configuration Debug -destination
  'platform=macOS,arch=arm64' build`) mit isoliertem DerivedData und
  Modulcaches unter `/private/tmp`: `** BUILD SUCCEEDED **`.
- `plutil -lint` für beide `Localizable.strings` in Ordnung.
- `git diff --check` fehlerfrei.
- Für die Ansicht gibt es keine eigenen Tests. Die Rangfolge selbst ist durch
  die Core-Tests aus Teil 1 abgedeckt.
- Nicht geprüft:
  - Sichtkontrolle in der laufenden App (Teil 4);
  - volles `swift test` und `xcodebuild … test`.

Offen:
- Teil 4: Gesamtprüfung mit Sichtprüfung.
- Eigentümerabnahme offen. Nicht committet.

## 23. Oktober 2026 – Handel: Top-20-Kachel, Teil 2 (Spalte Gewinn/m³)

Ziel (Eigentümerentscheid 3, [Handel-Plan, Abschnitt J](Documentation/HANDEL_PLAN.md)):
Die Spalte Gewinn/m³ steht in allen Kacheln, immer sichtbar, direkt nach
Diff %.

Änderung:
- `TradeView`:
  - Neue sortierbare Spalte „Gewinn/m³“ nach Diff %, in der kompakten Ansicht
    und mit Details.
  - Sie sortiert über die gemeinsame Sortierung aller Kacheln
    (`.profitPerCubicMeter`).
  - Die Zelle ist bei Gewinn grün, bei Verlust rot und zeigt „—“, wenn der Wert
    unbekannt ist.
- Kompakte Kachel-Mindestbreite von 560 auf 660 pt:
  - Name (200) + vier Zahlenspalten (4 × 96 + Abstände) + Innenabstand ergeben
    etwa 632 pt.
  - Damit bleibt die bisherige Reserve von rund 28 pt erhalten.
- Lokalisierung: „Profit/m³“ / „Gewinn/m³“.
- PRODUCT.md, Abschnitt Handel → Kachel: Spalte beschrieben, Formel per Link
  auf Abschnitt C.

Bestehende Rechenregeln und die übrigen Spalten sind unverändert.

Prüfung (automatisch):
- `swift build` erfolgreich, keine Warnungen oder Fehler in `TradeView.swift`.
- `swift test --filter TradeTileTests`: 9 Tests in 1 Suite bestanden.
- Nativer Debug-Build: `xcodebuild -project EVENexusSimple.xcodeproj -scheme
  EVENexusSimple -configuration Debug -destination 'platform=macOS,arch=arm64'
  build`. DerivedData und Modulcaches lagen isoliert unter `/private/tmp`;
  Ergebnis `** BUILD SUCCEEDED **`.
- `plutil -lint` für beide `Localizable.strings` in Ordnung.
- `git diff --check` fehlerfrei.
- Nicht geprüft:
  - Sichtkontrolle in der laufenden App, vorgesehen für Teil 4;
  - volles `swift test` und `xcodebuild … test`.

Offen:
- Teil 3: Top-20-Kachel.
- Teil 4: Gesamtprüfung mit Sichtprüfung.
- Eigentümerabnahme offen. Nicht committet.

## 23. Oktober 2026 – Handel: Top-20-Kachel, Teil 1 (Rechenkern)

Ziel (Eigentümerauftrag, [Handel-Plan, Abschnitt J](Documentation/HANDEL_PLAN.md)):
- In einer gewählten Marktgruppe steht vor den Untergruppen-Kacheln eine
  Kachel „Top 20“.
- Die Rangfolge ist umschaltbar zwischen Diff % und Gewinn/m³.
- Die Umsetzung ist in vier Teile geteilt. Teil 1 umfasst nur Rechenkern und
  Tests, ohne Änderung an der Oberfläche.

Entscheidungen auf Rückfrage: Abschnitt J, Punkte 1–6. Dazu gehören
Gewinn/m³ statt Rohdifferenz und das Ranken nur positiver Werte.

Änderung:
- `TradeModels`: berechnete Eigenschaft `TradeRow.profitPerCubicMeter`
  (`P ÷ v`). Ohne Gewinn oder ohne positives, endliches Packvolumen ist sie
  `nil`; ein nicht endliches Ergebnis ist ebenfalls `nil`.
- `TradeTiles`:
  - `TradeSortColumn.profitPerCubicMeter` mit Zuordnung im Sortierer.
  - `TradeTopRankingMetric` mit `difference` und `profitPerCubicMeter`; die
    Raw-Werte sind zum Speichern bestimmt.
  - `TradeTopRanking.ranked(_:by:limit:)` mit der Grenze 20. Gerankt werden nur
    bekannte Werte > 0, absteigend, bei Gleichstand nach Type-ID.
  - Unbekannte Werte und Werte ≤ 0 werden getrennt gezählt
    (`TradeTopRankingResult`).
  - `TradeRowSorter.value` ist dafür modulintern statt privat.
- Handel-Plan: Formelzeile Gewinn/m³ in Abschnitt C, neuer Abschnitt J.

Bestehende Rechenregeln, Kacheln und Ansicht sind unverändert. PRODUCT.md
bleibt unverändert, weil es noch kein sichtbares Verhalten gibt.

Prüfung (automatisch):
- `swift build`: erfolgreich, keine Warnungen in `TradeModels.swift` und
  `TradeTiles.swift`.
- `swift test --filter TradeTileTests`: 9 Tests in 1 Suite bestanden, davon 5
  neu:
  - Gewinn/m³ mit fehlendem Gewinn und mit fehlendem, 0, negativem oder
    unendlichem Volumen;
  - Rangfolge nach Diff % und nach Gewinn/m³ mit getrennten Zählern;
  - Grenze 20 und frei gewählte Grenze;
  - Sortierung nach Gewinn/m³ mit unbekannten Werten.
- `git diff --check` für die geänderten Dateien fehlerfrei.
- Nicht ausgeführt: volles `swift test`, `EVEStaticDataKit` und `xcodebuild`.
  Sie gehören zu Teil 4.

Offen:
- Teil 2: Spalte Gewinn/m³ in allen Kacheln.
- Teil 3: Top-20-Kachel.
- Teil 4: Gesamtprüfung mit Sichtprüfung.
- Eigentümerabnahme offen. Nicht committet.

## 22. Oktober 2026 – Handel: Routen statt Station Trading

Ziel (Eigentümerauftrag):
- Station Trading Main, Home und Coalition entfernen. Auf Rückfrage: alle drei.
- Handel zwischen Home und Coalition Hub in beide Richtungen ergänzen.

Entscheidung auf Rückfrage: Wallet-Käufe im Home bzw. Coalition Hub bekommen
den jeweils anderen Hub als Ziel.

Änderung:
- `TradeModels`:
  - `TradeMode` mit den Fällen `mainToHome`, `mainToCoalition`,
    `homeToCoalition` und `coalitionToHome`.
  - Neu `TradeRoute` (Quelle/Ziel).
  - `TradeImportTarget` entfällt.
- `RuntimeState`: Transportbasis je `TradeRoute`. Die Home-↔-Coalition-Etappe
  ist als `homeCoalitionLeg` herausgelöst; für Coalition → Home werden Start
  und Ziel getauscht. Der Abgleich löst alle Routen zwischen eingerichteten
  Hubs auf.
- `TradeWalletReconciler`:
  - Ziel Main → Home, Home → Coalition, Coalition → Home, sofern der andere Hub
    ein eigener Ort ist, sonst der Kauf-Hub.
  - Transport je Route.
- `TradeView`: Modusleiste mit vier Routen. Der generelle Hinweis „derselbe Ort,
  keine Handelsroute“ ersetzt den bisherigen Import-Hinweis.
- Lokalisierung: Station-Trading-Texte entfernt, neue Routen und Meldungen
  ergänzt.

Prüfung (automatisch):
- `swift test`: 522 Tests in 35 Suites plus 66 App-Tests bestanden.
- Neu bzw. angepasst:
  - Rechnertest Home → Coalition und Coalition → Home mit Etappe und ohne
    Etappe.
  - Abgleich: Home-Kauf mit Ziel Coalition, FIFO am Coalition Hub,
    nicht zugeordneter Rest am Home Hub, geteilter Ort bleibt im Kauf-Hub.
  - Moduszusammensetzung.
- `swift test --package-path Packages/EVEStaticDataKit`: 11 Tests bestanden.
- Natives `xcodebuild … test` mit `** TEST SUCCEEDED **`.
- `git diff --check` fehlerfrei.

Prüfung (visuell, isoliert): Die Modusleiste zeigt die vier Routen, Home →
Coalition mit Chips und Hinweisen.

Offen:
- Die Annahme symmetrischer Jump-Freighter-Kosten ist nicht live geprüft.
- Eigentümerabnahme offen.
- Nicht committet.

## 22. Oktober 2026 – Handel P8: Gesamtprüfung und Abnahme-Checkliste

Ziel (Eigentümerauftrag, [Handel-Plan](Documentation/HANDEL_PLAN.md) P8):
- Gesamtprüfung.
- Abgleich der Steuerdateien.
- Abnahme-Checkliste; die Live-Prüfung mit ESI bleibt opt-in.

Prüfung (automatisch):
- `git diff --check` fehlerfrei.
- `swift build` ohne Warnungen in den Handelsdateien. Dabei behoben: eine
  `where`-Warnung in `TradeLogbookView`.
- `swift test`: 521 Swift-Testing-Tests in 35 Suites plus 66 Tests in 3
  Suites bestanden.
- `swift test --package-path Packages/EVEStaticDataKit`: 11 Tests bestanden.
- `xcodebuild … -configuration Debug … build`: `BUILD SUCCEEDED`.
- `xcodebuild … test`: `TEST SUCCEEDED`, 521 Swift-Testing-Tests (darunter
  die Handels-Suites) und 8 XCTest-Fälle.
- Alle 11 neuen Quell- und Testdateien haben genau eine Datei- und eine
  Build-Referenz im Xcode-Projekt.
- Lokale Dokumentlinks in den geänderten Dateien sind gültig.

Dokumentation:
- `PROJECT_STATE.md` (Stand, neuer Abschnitt Handel).
- `DECISIONS.md` (Regeländerungen und Annahmen).
- `FEATURE_COVERAGE.md` (WAL-001, Ergänzungen der Weiterentwicklung).
- `ACCEPTANCE.md` (Nachweistabelle P1–P8).
- `ROADMAP.md`: von „Geplant“ nach „Umgesetzt, Abnahme offen“.
- `PRODUCT.md` und `ARCHITECTURE.md`: veraltete „geplant“-Formulierungen
  bereinigt.
- Handel-Plan Abschnitt H: Abnahme-Checkliste.

Live-Prüfung: nicht ausgeführt (opt-in, Eigentümer).

Offen:
- SDE-Neuimport mit dem echten Archiv; die Annahme `marketGroups.jsonl` im
  Archiv ist nur über das Community-Schema belegt.
- Live-Prüfung mit Märkten, Strukturen, DOTLAN, Wallets und Orders.
- 4-Stellen-Preisschritt ingame bestätigen.
- Eigentümerabnahme.
- Nichts committet.

## 22. Oktober 2026 – Handel P7: Automatischer Wallet-Abgleich

Ziel (Eigentümerauftrag, [Handel-Plan](Documentation/HANDEL_PLAN.md) P7):
Käufe aus den Wallets automatisch ins Logbuch übernehmen, Verkäufe nach FIFO
zuordnen, Steuer belegen und Broker berechnen, die Orderart erkennen, Ist- und
Planwerte gegenüberstellen.

Änderung:
- `ESICharacterOrderDTO`: optional `issued` und `duration` (additiv).
- `TradeLogbookStore` Schema 3:
  - Neu sind `wallet_orders` und `trade_settings` (Startdatum).
  - Einkäufe und Verkäufe bekommen Wallet-Verknüpfung und Herkunft
    (manuell, erkannt, angenommen); Einkäufe zusätzlich „Transport geschätzt“,
    Verkäufe die belegte Steuer.
  - Ein eindeutiger Index verhindert doppelte Übernahmen.
  - Neu `save([...])` als Stapel in einer Transaktion.
- `TradeLogbookEntry` und `TradeLogbookSale` um diese Felder erweitert. Der
  realisierte Gewinn nutzt die belegte Steuer vor dem Satz; neu sind Ø Ist-VK
  und Abweichung vom Plan.
- Neu `TradeWalletReconciler.swift`, eine reine Funktion für:
  - Import ab Startdatum, je Transaktion,
  - Ziel Main → Home,
  - Fertigung aus aktiven Plänen,
  - geschätzten Transport,
  - FIFO je Item und Ziel-Hub,
  - Journal-Steuer anteilig,
  - Orderart aus Orders,
  - nicht zugeordnete Verkäufe und manuelle Zuordnung.
- `RuntimeState`:
  - `reconcileTradeLogbook`, `setTradeWalletImportStart`, `assignTradeSale`.
  - Wallet-Übergabe inklusive offener Orders und Orderhistorie.
  - Ohne lesbaren Katalog werden Käufe gezählt statt benannt.
- `CharacterBatchSynchronizer` gleicht nach jeder Sammel-Synchronisierung mit
  den Materialien aktiver Pläne ab (`TradePlannerMaterials`).
- `TradeLogbookView`:
  - Startdatum und Erklärung, Abschnitt „Nicht zugeordnete Verkäufe“ mit
    „Zuordnen“.
  - Spalten Ø Ist-VK (mit Hervorhebung unter Plan) und Plan-Gewinn,
    Hinweis-Symbole.
  - Der Editor zeigt die Herkunft; eigene Änderungen setzen sie auf manuell.
- Lokalisierung en/de; `TradeWalletReconciler.swift` im Xcode-Projekt.

Prüfung (automatisch):
- `swift test`: 521 Tests in 35 Suites plus 66 App-Tests bestanden.
- Neue Abgleich-Tests:
  - Importregeln: Startdatum, Hub, unbenannter Typ, Fertigung, Station
    Trading.
  - Orderart erkannt bzw. angenommen.
  - FIFO über zwei Einkäufe mit anteiliger Steuer und Gewinnrechnung.
  - Nicht zugeordnet nur für erfasste Gegenstände.
  - Zweiter Lauf ohne Änderungen, manuelle Zuordnung.
- Neue Store-Tests:
  - Verknüpfungen, Herkunft und Steuer bleiben erhalten.
  - Doppelte Wallet-Verknüpfung wird abgewiesen.
  - Einstellungen und Orders werden gespeichert.
  - Echte Schema-1-Datei migriert auf Schema 3.
- App-Test: kein erfundener Name ohne Katalog, Startdatum bleibt erhalten.
- `swift test --package-path Packages/EVEStaticDataKit` bestanden.
- Natives `xcodebuild … -configuration Debug … test` mit `** TEST SUCCEEDED **`.

Prüfung (visuell, isoliert): Das Logbuch zeigt Startdatum, Erklärung und die
neuen Spalten. Ein veralteter Satz („Zuordnung folgt später“) wurde ersetzt.

Offen:
- Live-Abgleich mit echten Wallets, Orders und Journal ist nicht ausgeführt.
- Die Erkennung der Orderart vergleicht nur Charakter, Gegenstand, Ort, Seite
  und Laufzeitfenster, nicht den Preis (Orders können umgepreist werden).
- Transport und Broker bleiben Schätzung bzw. Berechnung.
- Eigentümerabnahme offen.

## 22. Oktober 2026 – Handel P6: Wallet-Daten aller Charaktere

Ziel (Eigentümerauftrag, [Handel-Plan](Documentation/HANDEL_PLAN.md) P6, U5
entschieden):
- Persönliche Wallet-Transaktionen und Journal aller Charaktere dauerhaft im
  Logbuch speichern.
- Knopf „Wallets abgleichen“ und Statuszeile je Charakter.
- Keine Corporation-Wallet.

Änderung:
- `ESIWalletTransactionDTO`: optional `locationID`, `journalRefID`,
  `isPersonal`. Ältere gespeicherte Snapshots dekodieren weiter.
- Neu `Sources/EVENexusCore/Trade/TradeWallet.swift`: Transaktion,
  Journal-Eintrag, Abgleichsstatus, Ergebnis eines Abgleichs.
- `TradeLogbookStore` Schema 2:
  - Tabellen `wallet_transactions`, `wallet_journal` und `wallet_sync_status`.
  - `recordWallet` ist idempotent über Charakter und ESI-ID, ergänzt fehlende
    Felder per COALESCE und überspringt ungültige Transaktionen.
  - Der Status wird auch ohne Daten gespeichert; die letzte erfolgreiche Zeit
    bleibt erhalten.
  - Lesemethoden: `walletSyncStatuses`, `walletTransactions`, `walletJournal`.
- `RuntimeState.syncCharacter` übergibt jede Synchronisierung an
  `recordTradeWallet`; ein Fehler bricht die Synchronisierung nicht ab.
- `TradeLogbookView`: Abschnitt „Wallet-Daten“ mit Knopf (über
  `CharacterBatchSynchronizer`) und Statuszeile je Charakter, auch für noch
  nicht abgeglichene Charaktere.
- Lokalisierung en/de; `TradeWallet.swift` im Xcode-Projekt eingetragen.

Prüfung (automatisch):
- `swift test`: 515 Tests in 34 Suites plus 65 App-Tests bestanden.
- Neue Store-Tests:
  - Idempotenz, ältere Zeilen bleiben, ungültige werden übersprungen.
  - Fehlender Scope ohne Verlust des letzten Erfolgs; unbekannte Felder
    bleiben `nil`.
  - Migration einer Schema-1-Datei ohne Datenverlust.
  - DTO-Dekodierung mit und ohne neue Felder.
- App-Test: Übernahme für zwei Charaktere (frisch und verboten); Status
  sortiert und nach dem Wiederöffnen lesbar.
- `swift test --package-path Packages/EVEStaticDataKit` bestanden.
- Natives `xcodebuild … -configuration Debug … test` mit `** TEST SUCCEEDED **`.

Prüfung (visuell, isoliert):
- Die Logbuch-Datei aus P5 wurde beim Start auf Schema 2 migriert; der
  Eintrag blieb erhalten.
- Ohne Charaktere ist „Wallets abgleichen“ deaktiviert und ein Hinweis
  erscheint.

Offen:
- Live-Abgleich mit echten Charakteren und ESI: nicht ausgeführt, weil dafür
  keine produktiven Daten genutzt werden.
- Zuordnung zum Logbuch folgt mit P7.
- Eigentümerabnahme offen.

## 22. Oktober 2026 – Handel P5: Handelslogbuch

Ziel (Eigentümerauftrag, [Handel-Plan](Documentation/HANDEL_PLAN.md) P5):
- Einkaufs-Logbuch in einer eigenen SQLite-Datei mit eigenem
  Seitenleisteneintrag.
- Erinnerung in der App (geplanter VK gegen aktuellen Zielpreis).
- „Ins Logbuch“ aus Kachelzeilen sowie manuelle Einträge.
- Spalte für die offene Logbuch-Menge im Handel.

Entscheidungen vor dem Start: Erinnerung nur in der App, keine
macOS-Mitteilung; eigener Seitenleisteneintrag „Handelslogbuch“.

Änderung:
- Neu `Sources/EVENexusCore/Trade/TradeLogbook.swift`:
  - Status mit Rang und `isOpen`, Verkaufsarten, `TradeLogbookEntry` mit
    eingefrorenen Sätzen.
  - Kosten, geplanter und realisierter Gewinn, offene Menge, Erinnerung und
    Validierung.
  - `TradeLogbookSummary.openQuantities` und `TradeLogbookSorter`.
- Neu `TradeLogbookStore.swift`:
  - Actor nach dem Muster von `PublicContractStore`, Tabellen
    `trade_purchases` und `trade_sales` (CASCADE).
  - `user_version` 1; eine neuere Version wird abgewiesen und nicht verändert.
- `RuntimeState`: `loadTradeLogbook`, `saveTradeLogbookEntry`,
  `deleteTradeLogbookEntry`, `tradeSearchItemTypes`; die Datei wird erst bei
  Bedarf geöffnet.
- Neu `TradeLogbookView.swift`:
  - Logbuch-Tabelle mit Filter, Sortierung, Erinnerung und Hervorhebung.
  - Bearbeiten- und Löschknöpfe vorn; Löschen nur nach Bestätigung.
  - Editor mit Gegenstandssuche, Verkäufen und Prozentfeldern für Sätze.
    Leere Felder bleiben unbekannt.
- `NavigationSection.tradeLogbook` nach `.trade`.
- Im Handel:
  - Plus-Knopf „Ins Logbuch“ je Zeile, vorbefüllt; der exakte Transport
    folgt der eingegebenen Menge.
  - Detailspalte „Offen (Logbuch)“ und Buch-Symbol in der Kompaktansicht.
- Lokalisierung en/de; Dateien im Xcode-Projekt eingetragen.

Prüfung (automatisch):
- `swift test`: 511 Tests in 34 Suites plus 64 App-Tests bestanden.
- Neu `TradeLogbookTests` (8 Tests):
  - Roundtrip mit Wiederöffnen; NULL bleibt unbekannt.
  - Upsert ersetzt Verkäufe, Löschen entfernt Einträge.
  - Validierung, Abweisung einer neueren Schemaversion.
  - Gewinnrechnung, Erinnerung, offene Mengen je Ziel-Hub, Sortierung.
- App-Test: Navigationsreihenfolge sowie Laden, Speichern, Abweisen und
  Löschen über RuntimeState in einem temporären Datenordner.
- Natives `xcodebuild … -configuration Debug … test` mit `** TEST SUCCEEDED **`.
- `git diff --check` ohne Befund.

Prüfung (visuell, isoliert):
- Debug-App mit eigenem Datenordner, eigener Defaults-Suite und synthetischem
  Katalog.
- Geprüft: Editor aus der Zeile „Miner I“ geöffnet, Menge und Preis gesetzt,
  gespeichert. Der Eintrag erscheint im Handelslogbuch und überlebt einen
  Neustart; der Handel zeigt „Offen (Logbuch) 25“.
- Dabei korrigiert:
  - Logbuch-Tabelle zu breit (Aktionen außer Sicht, jetzt vorn).
  - Detailtabelle des Handels schob die Kachel unter die Seitenleiste (P4),
    jetzt scrollt sie innerhalb der Kachel.

Offen:
- Wallet-Abgleich folgt mit P6 und P7.
- Erinnerung nur mit Marktdaten der laufenden Sitzung.
- Eigentümerabnahme offen.

## 22. Oktober 2026 – Handel P4: Handelsbereich in der App

Ziel (Eigentümerauftrag, [Handel-Plan](Documentation/HANDEL_PLAN.md) P4, U4
entschieden): ein Bereich Handel nach dem Referenzbild mit Modusleiste,
Knoten-Kacheln, einstellbaren Pfeilschwellen, Detailspalten, Tagesbedarf,
Tiefe und Transportbasis aus RuntimeState.

Änderung:
- Neu `Sources/EVENexusCore/Trade/TradeTiles.swift`:
  - `TradeTileBuilder` mit Kinder-Kacheln, Zusatzkachel für eigene Items und
    zyklenfestem Pfad.
  - `TradeDifferenceIndicator` mit den Schwellen 25 %/30 % und Abwärtspfeil.
  - `TradeDisplayRow` und `TradeRowSorter` mit typisierter Sortierung,
    unbekannten Werten nach der Regel und `typeID` als Tie-Breaker.
- `RuntimeState`, Abschnitt Trade:
  - Katalog-Durchreichungen sowie Marktdaten, Bedarf und Gebühren je Rolle.
    Geteilte Hubs nutzen die Daten des Haupt-Hubs.
  - `refreshTradeTransportBasis`: Kurier Main→Home, für Coalition zusätzlich
    Home→Coalition per Jump Freighter (Flugkosten = Isotope je Flug × Ø
    Isotopenpreis) oder Kurier.
- Neu `Sources/EVENexusSimpleApp/TradeView.swift` und
  `NavigationSection.trade` („Handel“, nach Coalition-Hub-Chancen). Die
  Einstellungen liegen in `AppDefaults.store` (`trade.*`).
  - Leerzustände: kein Katalog, SDE-Neuimport nötig, Hub fehlt oder ist
    identisch, keine Marktdaten, Gebühren oder Transport fehlen.
  - Der Knopf **Hub-Märkte aktualisieren** startet den bestehenden Hub-Scan.
    Grund: Marktübersichten liegen nur im Speicher und fehlen nach einem
    Neustart bis zum nächsten Scan, der innerhalb der 6-Stunden-Sperre nicht
    automatisch läuft.
- Lokalisierung en/de; neue Dateien im Xcode-Projekt eingetragen.

Prüfung (automatisch):
- `swift build` erfolgreich.
- `swift test`: 503 Tests in 33 Suites plus 63 App-Tests bestanden.
- Neue Tests:
  - Kachelbildung mit Untergruppen, eigenen Items und ohne leere Kacheln.
  - Pfad mit Zyklus.
  - Pfeilschwellen inklusive Grenzwerten.
  - Sortierung mit unbekannten Werten in beiden Richtungen.
  - Navigationsreihenfolge, die fünf Modi und keine erfundenen Daten ohne
    Hubs.
- Natives `xcodebuild … -configuration Debug … test` mit `** TEST SUCCEEDED **`.
- `git diff --check` ohne Befund.

Prüfung (visuell, isoliert):
- Debug-App mit `EVE_NEXUS_APPLICATION_SUPPORT_ROOT`, eigener Defaults-Suite
  und `EVE_NEXUS_DISABLE_BACKGROUND_SERVICES=1` gestartet.
- Synthetischer v5-Katalog mit Marktgruppen, keine Nutzerdaten.
- Geprüft wurden Seitenleiste, Modusleiste, Warnungen, Pfadleiste,
  Wurzelliste, Kachel „Harvest Equipment“ und Detailspalten.
- Ohne Marktdaten zeigt die Kachel durchgehend „—“.
- Dabei korrigiert:
  - Endloser Ladezustand ohne Katalog, jetzt „Kein SDE-Katalog“.
  - Doppelt belegte Übersetzungen der Umschalter („Bezug“, „Zielbestand“ →
    „Quelle“, „Ziel“).

Offen:
- Anzeige mit echten Hub-Preisen (Live-Scan) ist nicht geprüft; die
  Preisrechnung ist nur durch Unit-Tests belegt.
- Logbuch folgt mit P5 bis P7.
- Eigentümerabnahme offen.

## 22. Oktober 2026 – Handel P3: Volles Strukturorderbuch, Bedarf und Ordertiefe

Ziel (Eigentümerauftrag, [Handel-Plan](Documentation/HANDEL_PLAN.md) P3, U3
entschieden):
- Home- und Coalition-Scans laden bei Spielerstrukturen immer das volle
  Orderbuch.
- Der Bedarfsledger wird damit weitergeführt.
- Die Marktübersicht erhält die Ordertiefe am Bestpreis.
- Die Hub-Chancen bleiben unverändert.

Änderung:
- `TradeHubMarketService.structureOrderSnapshot(typeIDs:)`: Der Parameter ist
  jetzt optional. `nil` behält alle Typen der Struktur; mit Typmenge bleibt das
  Verhalten unverändert (angefragte Typen ohne Orders als leere Liste).
- `RuntimeState`:
  - Der Home-/Coalition-Strukturscan lädt mit `typeIDs: nil`.
  - Bedarfsledger und `marketState` erhalten das volle Buch.
  - Die Analyse bekommt über `opportunityAnalysisMarket` das auf
    Produkttypen beschränkte Buch (NPC-Stationen unverändert, sie lieferten
    schon immer das volle Buch).
- `MarketOrderTypeSummary`: optional `bestSellVolume` / `bestBuyVolume`
  (Stückzahl genau zum Bestpreis). Ältere JSON-Daten bleiben dekodierbar.
- `TradeRow`: `sourceVolumeAtPrice` / `targetVolumeAtPrice` passend zu den
  Umschaltern.

Prüfung (automatisch):
- `swift build` erfolgreich.
- `swift test`: 499 Tests in 32 Suites plus 62 App-Tests bestanden.
- Neu:
  - Der Strukturabruf ohne Typfilter behält das ganze Buch.
  - Die Summary-Tiefe wird summiert, ungültige Orders sind ausgeschlossen,
    alte JSON-Daten bleiben lesbar.
  - Regressionstest: Chancenzeilen und Abdeckung sind mit dem eingeschränkten
    vollen Buch identisch zum bisherigen Produktbuch.
  - Der Produktbedarf im Ledger ist mit dem vollen Buch unverändert, und neue
    Items messen eigenen Bedarf.
  - Die Tiefe in `TradeRow` folgt den Umschaltern.
  - App-Test: Produkt-Scope nur bei Strukturen.
- `swift test --package-path Packages/EVEStaticDataKit`: 11 Tests bestanden.
- Natives `xcodebuild … -configuration Debug … test` mit `** TEST SUCCEEDED **`.
- In `RuntimeFeatureStateTests` ist der Import von `EVENexusCore` jetzt
  `@testable`, damit der Test `MarketOrder`-Fixtures bauen kann.

Offen:
- Live-Scan einer echten Struktur: Dauer und Größe der Bedarfsdatei sind noch
  nicht gemessen.
- Anzeige im Handel folgt mit P4.
- Eigentümerabnahme offen.

## 22. Oktober 2026 – Handel P2: Handelsrechner

Ziel (Eigentümerauftrag, [Handel-Plan](Documentation/HANDEL_PLAN.md) P2): Ein
reiner Rechner mit allen Formeln aus Abschnitt C.

Entscheidungen vor dem Start:
- U1: Max-Regel, Collateral auf Basis des Einkaufswerts.
- U2: Eigene Orders liegen einen zulässigen Preisschritt nach der
  4-Stellen-Regel besser. Relist-Gebühren sind nicht enthalten.
- Nachfrage: Main→Coalition besteht aus zwei Etappen (Kurier Main→Home plus
  Home→Coalition wie bei den Hub-Chancen).
- Nachfrage: Der Jump Freighter je Einheit wird bei voller Ladung angesetzt.

Änderung:
- Neu `Sources/EVENexusCore/Trade/TradeModels.swift`:
  - `TradeMode` mit fünf Modi und `TradeQuoteSide` (Min-Sell/Max-Buy).
  - `TradeHubFees` (direkt aus `MarketTaxConfiguration`).
  - Transport-Etappen (Kurier, Jump Freighter, nicht verfügbar).
  - `TradeItemInput`, `TradeRow`, `TradeRowIssue`, `TradeTransportQuote`.
- Neu `TradeCalculator.swift`:
  - `MarketPriceTick` (`nextBelow` / `nextAbove`).
  - `TradeCalculator.row/rows` mit Diff %, Einkauf, Transport, Netto, Gewinn,
    Marge, ROI und Ziel-Spread.
  - `transportPerUnit` (Kachel-Richtwert) und `transportQuote` (Menge;
    Kurier über `LogisticsCostCalculator`).
- Neue Dateien und Tests in `EVENexusSimple.xcodeproj` eingetragen
  (Gruppe `Trade`).

Prüfung (automatisch):
- `swift build` erfolgreich; `swift test` mit 495 Tests in 32 Suites plus 61
  App-Tests bestanden.
- Neue `TradeCalculatorTests` (9 Tests) decken ab:
  - Preisschritte und Grenzfälle (Zehnerpotenzen, 0,01-Untergrenze).
  - Importroute mit Sofortkauf und Sell-Order.
  - Buy-Order und Direktverkauf.
  - Übereinstimmung mit `MarketPriceEngine` bei listedSale.
  - Station Trading.
  - Fehlende Werte: unbekannt statt 0.
  - Zwei-Etappen-Transport sowie Jump-Freighter- und Vertragslimit.
  - Mengenrechnung mit Vertragsrundung und angefangenen Flügen.
- `swift test --package-path Packages/EVEStaticDataKit`: 11 Tests bestanden.
- Natives `xcodebuild … -configuration Debug … test` mit `** TEST SUCCEEDED **`.

Offen:
- Die 4-Stellen-Preisregel ist nicht gegen eine CCP-Quelle belegt; die
  Live-Prüfung steht aus.
- Ordertiefe kommt mit P3.
- RuntimeState-Anbindung und Oberfläche kommen mit P4.
- Eigentümerabnahme offen.

## 22. Oktober 2026 – Handel P1: SDE-Marktgruppen

Ziel (Eigentümerauftrag, [Handel-Plan](Documentation/HANDEL_PLAN.md) P1): Die
Marktgruppen aus dem SDE importieren. Sie sind die Grundlage für die
Handelskacheln nach dem Referenzbild.

Änderung:

- EVEStaticDataKit:
  - Neuer Datensatz `SDEDatasetKind.marketGroups` (`marketGroups.jsonl`, als
    letzter Fall angehängt, damit die Hash-Reihenfolge stabil bleibt).
  - Neuer Typ `StaticMarketGroupSnapshot`, Batch `.marketGroups` und Collector.
  - Mapper `mapMarketGroup`: `_key`, `name.en` und `hasTypes` sind Pflicht,
    `parentGroupID` ist optional.
  - Die Snapshot-Validierung weist doppelte Marktgruppen-IDs ab. Unbekannte
    Elterngruppen werden dagegen nicht erzwungen.
  - Feldnamen geprüft gegen das Community-Schema `sde.riftforeve.online`
    (Build 3632936). CCP veröffentlicht kein offizielles Schema;
    `types.marketGroupID` ist in der lokal vorhandenen `types.jsonl` belegt.
- `SQLiteStaticCatalog`:
  - Katalogadapter 5 mit der Tabelle `market_groups`, einem Index auf
    `parent_id` und `item_types.market_group_id`, in beiden Writern
    (Snapshot und Streaming).
  - Neues Protokoll `MarketGroupCatalogQuerying` mit `marketGroups()` und
    `tradeItems(inMarketGroupSubtree:)` (rekursives CTE). Beide prüfen, ob die
    Tabelle existiert, und melden sonst `requiresSDEReimport`.

Prüfung (automatisch):
- `swift build` erfolgreich; `swift test` bestanden (486 Tests in 31 Suites
  plus 61 App-Tests in 3 Suites).
- Neue Katalogtests: Baum und Teilbaum aus beiden Writern, unveröffentlichte
  Items ausgeschlossen, fehlendes Packvolumen bleibt `nil`, Altkatalog ohne
  Tabelle meldet Neuimport, doppelte IDs werden abgewiesen.
- `swift test --package-path Packages/EVEStaticDataKit`: 11 Tests bestanden
  (neu: Mapper-Pflicht- und Optionalfelder).
- Natives `xcodebuild … -configuration Debug … test` mit `** TEST SUCCEEDED **`.

Hinweise:
- Der installierte Katalog bleibt bis zum ausdrücklichen Neuimport ein
  v4-Katalog.
- Ältere bereitgestellte SDE-Pakete mit acht Dateien lassen sich nicht erneut
  mappen. Der Neuimport lädt das offizielle Archiv ohnehin neu.

Offen:
- Neuimport mit dem echten Archiv; die Live-Prüfung, dass `marketGroups.jsonl`
  im offiziellen ZIP enthalten ist, steht noch aus.
- Keine Oberfläche (folgt mit P4).
- Eigentümerabnahme offen.

## 22. Oktober 2026 – Plan für den Bereich Handel (P0)

Ziel (Eigentümerauftrag): Ein Handelsbereich nach dem Referenzbild. Er vergleicht
Marktgruppen-Kacheln Main-Hub gegen Ziel-Hub, bietet Import Main→Home und
Main→Coalition sowie Station Trading getrennt je Hub. Steuern, Logistik und
Tagesbedarf fließen ein. Dazu kommt ein Einkaufs-Logbuch, das mit den
Wallet-Transaktionen der Charaktere abgeglichen wird.

Ergebnis: [Documentation/HANDEL_PLAN.md](Documentation/HANDEL_PLAN.md) enthält
die Entscheidungen, Code-Befunde, Formeln und die Prompts P1–P8. Die offenen
Punkte U1–U8 werden im jeweiligen Prompt erfragt. Ein Verweis steht in
`ROADMAP.md`.

Prüfung: nur Dokumentation, kein Code geändert. Deshalb kein Build und kein
Testlauf.

Offen: P1–P8 sind nicht implementiert. `PRODUCT.md` bleibt unverändert, weil
sich das Verhalten der App nicht geändert hat.

## 22. Oktober 2026 – Erfindungskosten in den Hub-Chancen

Ziel (Eigentümerauftrag): Prüfen, ob Erfindungskosten für T2-Gegenstände in
Main-, Home- und Coalition-Hub-Chancen enthalten sind, und sie andernfalls
einbeziehen.

Befund: Nicht enthalten. T2-Zeilen trugen nur die optionale, standardmäßig
ausgeschaltete manuelle Blueprint-Umlage; eine Erfindungsrechnung gab es nur
für die Bewertung eigener BPCs im Planner.

Änderung:

- `RuntimeState`: Erfindungsrechnung aus `ownedBPCValues` in
  `inventionCost(outputBlueprintTypeID:…)` mit `ScienceCostInputs`
  herausgelöst; beide Stellen nutzen dieselbe Rechnung. Das Main-Hub-Orderbuch
  wird jetzt einmal für alle Datacores und Decryptoren vorab geladen (vorher nur
  mit den Materialien des ersten Aufrufs).
- Neu `loadOpportunityInventionEstimates`: Schätzung ohne Decryptor je
  T2/T3-Blaupause eines Hubs, eine Stunde wiederverwendet; parallele
  Anforderungen werden gesammelt statt verworfen.
- Core: `ManufacturingOpportunityInventionEstimate`, Route `.invention` in der
  BPC-Beschaffung; die günstigste nutzbare Route aus Erfindung, Vertrag und
  LP-Store wird eingepreist. T2-BPC-Verträge werden dafür mitgeladen.
- Hub-Ansicht: Erfindungszeile in **Blaupausenbeschaffung**, Kosten-Tooltip,
  Spalten- und Schalterhilfe ergänzt.

Prüfung (automatisch): `swift build` erfolgreich; `swift test` 483 Tests in
31 Suites bestanden (neu `techIIRowsPriceTheExpectedInventionCostOrACheaperContract`).
Natives `xcodebuild … -configuration Debug … test` mit `** TEST SUCCEEDED **`;
`swift test --package-path Packages/EVEStaticDataKit` 8 Tests bestanden.

Offen: Decryptoren werden für Chancen nicht optimiert (Basis ohne Decryptor).
Reverse Engineering (T3) bleibt unverfügbar, solange keine BPC-Verträge
vorliegen. Live-Prüfung und visuelle Eigentümerabnahme stehen aus.

## 22. Oktober 2026 – LP-Store-Route, Charakter-LP und Dashboard aus den Hubs

Ziel (Eigentümerauftrag, Fortsetzung): LP-Store-Kosten (LP, ISK,
Pflichtgegenstände) selbst einpreisen, LP und ISK der Charaktere abrufen und
die Bezahlbarkeit zeigen; die Dashboard-Topliste muss die Werte der drei
Hub-Chancenansichten verwenden statt eigener Annahmen.

Befund: Der LP-Store-Katalog wurde nie abgerufen (`refreshLoyaltyStoreCatalog`
ohne Aufrufer, keine Katalogdatei vorhanden). Damit wurden LP-Store-Blaupausen
bisher nur über die Fraktions-/Storyline-Klasse erkannt.

Änderung:

- `LoyaltyStoreCatalog`: speichert vollständige Angebote (`LoyaltyStoreOffer`),
  Corporation-Namen und ESI-Durchschnittspreise; Altkataloge ohne Angebote
  bleiben lesbar und lösen eine Aktualisierung aus. Automatisches Laden beim
  Start bei fehlendem, unvollständigem oder über einen Tag altem Katalog.
- Neu `LoyaltyStoreValuation.swift`: `LoyaltyPointValuation` (LP-Wert =
  Median der fünf besten Angebote je Corporation), `CharacterLoyaltyPoints`,
  `LoyaltyStoreBlueprintOffer(Builder)`.
- Neu `LoyaltyPointsSyncService.swift`: Scope `esi-characters.read_loyalty.v1`
  (in `EVEScope.versionOne`, Scope-Erklärung in den Einstellungen), Abruf bei
  jeder Charaktersynchronisierung, eigene JSON-Datei statt SwiftData-Schema.
- BPC-Beschaffung: zweite Route `loyaltyStore`; gewählt wird die günstigere
  nutzbare Route, die LP-Route nur mit genug LP eines bekannten Charakters.
  LP-BPC-Runs aus unerforschten Vertrags-BPCs, sonst 1 Run.
- Hub-Ansicht: Abschnitt **Blaupausenbeschaffung** in den Zeilendetails mit
  LP- und Wallet-Deckung; Schalter heißt jetzt **Eigene BPCs vorhanden**.
- Dashboard: `ManufacturingOpportunityTopRanking` (eigene Standardannahmen)
  entfernt. Die Hub-Ansichten melden ihre sichtbaren Zeilen als
  `HubTopOpportunityResult`; das Dashboard zeigt diese mit Stand und Hinweis
  auf neuere Scans.
- Seitenleiste: Zeile **LP-Stores** unter Automatische Daten.

Prüfung (automatisch): `swift build` erfolgreich; `swift test` 482 Tests in
31 Suites bestanden (neu u. a. `lpValueIsTheMedianOfTheFiveBestPricedOffers`,
`blueprintOffersDistinguishUnknownFromZeroLoyaltyPoints`,
`cheaperLoyaltyStoreRouteIsUsedOnlyWithEnoughLoyaltyPoints`,
`hubTopListRanksTheHubProjectionAndSkipsRowsWithoutPotential`).
Natives `xcodebuild … -configuration Debug … test` mit `** TEST SUCCEEDED **`;
`swift test --package-path Packages/EVEStaticDataKit` 8 Tests bestanden.

Offen: Der neue LP-Scope erfordert eine erneute Anmeldung der Charaktere. Der
erste Katalogabruf (rund 500 NPC-Corporations) läuft einige Minuten im
Hintergrund. Die Dashboard-Spalte eines Hubs aktualisiert sich erst beim
Öffnen des Hubs. Der LP-Wert beruht auf ESI-Durchschnittspreisen, nicht auf
Hub-Orderbüchern. Live-Abruf und visuelle Eigentümerabnahme stehen aus.

## 22. Oktober 2026 – Hub-Chancen: Vertragsspalten, Tooltips, BPC-Kauf

Ziel (Eigentümerauftrag): In Main-, Home- und Coalition-Hub-Chancen das
Vorzeichen von Vertragspreis/-gewinn eindeutig machen, alle Spalten per
Mouse-Over erklären und den Kauf von LP-, Fraktions- und Storyline-BPCs in die
Kosten einrechnen.

Änderung:

- Vertragsspalten: Die Farbe zeigt nur noch das Vorzeichen (grün +, rot −).
  Vorher war ein vorläufiger Index orange wie eine Warnung. „≈“ bleibt, und ein
  Zell-Tooltip erklärt Vorzeichen, vorläufigen Index und fehlenden Gebührensatz.
- Spaltenköpfe Aufgabe, Gegenstand, Menge, Dauer, Gruppe und Kategorie
  erklären jetzt ihre Berechnung; der Kosten- und Vertragsgewinn-Tooltip wurde
  ergänzt.
- Core: `ManufacturingOpportunityBlueprintAcquisitionProjector` erkennt
  BPC-pflichtige Zeilen (LP-Store-Blaupause, Fraktion, Storyline) und bewertet
  den Kauf über `ProductionTreeBPCContractSelector`, anteilig je genutztem Run.
  `ManufacturingOpportunityContractContext` trägt BPC-Angebote,
  LP-Store-Blaupausen und den Schalter „Eigene LP oder BPCs vorhanden“.
- `RuntimeState.loadOpportunityContractReferences` liest die BPC-Angebote
  gebündelt mit den Produktpreisen aus dem lokalen Index, begrenzt auf die
  Vertragsregionen.
- Neuer Schalter unter Kosten und Budget (`market-opportunities.cost.blueprint.own-rights`).

Prüfung (automatisch): `swift build` erfolgreich; `swift test` 476 Tests in
31 Suites bestanden (neu:
`loyaltyStoreAndFactionBlueprintsPriceTheBPCPurchaseIntoTheCost`).
Natives `xcodebuild … -configuration Debug … test` mit `** TEST SUCCEEDED **`;
`swift test --package-path Packages/EVEStaticDataKit` 8 Tests bestanden.

Offen: LP-Store-Preise (LP + ISK + Pflichtgegenstände) werden nicht bewertet;
mit eigenen LP gilt die manuelle Blueprint-Umlage. Die Dashboard-Top-Liste
rechnet weiterhin ohne BPC-Kauf (am selben Tag behoben, siehe oben).
Visuelle Eigentümerabnahme.

## 22. Oktober 2026 – Manuelle Preisprofile entfernt

Ziel (Eigentümerauftrag): Prüfen, ob die Preisprofile in den Markteinstellungen
irgendwo verwendet werden, und sie andernfalls entfernen.

Befund: Keine Verwendung. Profile wurden nur geschrieben (Einzelpreis, CSV,
Planpreise), angezeigt, gesichert und in der Diagnose gezählt.
`ManualPriceProfile.price(_:at:)` rief nur ein Test auf;
`ConsolidatedProject.priceProfileID` wurde nie gesetzt.

Änderung:

- Markteinstellungen: Panel **Preisprofile** (`ConsolidationPricesView`,
  `ConsolidationPriceTable`) entfernt.
- `ConsolidationImports`: Importart `prices` entfernt; Wertspalte ohne Angabe
  ist `quantity`.
- `ConsolidationWorkspace`: `createPriceProfile`, Profil-Vorschauzeilen und
  ID-Prüfung entfernt; `priceProfiles` als Altdatenfeld dokumentiert.
  `ManualPriceProfile.price(_:at:)` entfernt, die Struktur bleibt für das
  unveränderte Dekodieren.
- Diagnoseexport zählt Preisprofile unter den Altdaten.
- Test `moneyIsExactAndValidityEndIsExclusive` → `moneyIsExact` (Gültigkeitsteil
  entfällt mit der Funktion).
- Doku: PRODUCT, ARCHITECTURE, PROJECT_STATE, DECISIONS, FEATURE_COVERAGE,
  FUNCTIONAL_CONSOLIDATION, FUNCTIONAL_VALIDATION, COMPONENTS.

Daten: Format, SwiftData-Schema, Migrationen und Sicherungen unverändert;
gespeicherte Profile bleiben erhalten.

Prüfung (automatisch): `swift build` erfolgreich; `swift test` 474 Tests in
31 Suites bestanden; natives `xcodebuild … -configuration Debug … test` mit
`** TEST SUCCEEDED **`. `EVEStaticDataKit` nicht berührt.

Offen: visuelle Eigentümerabnahme der Markteinstellungen.

## 22. Oktober 2026 – Regionsauswahl für den Vertragsimport

Ziel (Eigentümerauftrag): In den Einstellungen wählen, ob der Import
öffentlicher Verträge das gesamte Universum oder nur ausgewählte Regionen
abruft; Trade-Hub-, Hub-Rollen- und Produktionsregionen markiert und oben;
Hub-Chancen rechnen nur mit dem gewählten Umfang.

Änderung:

- `PublicContractStore`: neue Einstellung `region_scope` in
  `contract_settings` (fehlend = Universum, kein Schemawechsel).
  `regionSchedule`, `pendingContractIDs`, `automationState`, `progress`,
  `search`, `includedOffers` und `facets` filtern auf den Umfang. Zeilen
  abgewählter Regionen bleiben erhalten.
- `PublicContractIndexer`: `regionScope`, `setRegionScope`, `knownRegions`
  (lädt die ESI-Regionsliste einmalig, falls noch keine bekannt ist).
- Neu `PublicContractRegion`, `PublicContractRegionRole`,
  `PublicContractRegionOption`, `PublicContractRegionCatalog` in
  `PublicContractModels.swift` (Hinweise und Sortierung).
- `RuntimeState`: veröffentlichter Umfang, `loadPublicContractRegions`,
  `applyPublicContractRegionScope` (Cache der Chancen-Vertragspreise
  verworfen, Fortschritt/Facetten neu, Automatik neu geplant);
  `projectUniverseWide` erhält den Umfang als `allowedRegionIDs`.
- Markteinstellungen: neues Panel **Vertragsregionen**
  (`PublicContractRegionSettingsPanel` in `PublicContractsView.swift`) mit
  kopierbaren Regionsnamen (`EVEEntityText`), getrennter Checkbox, Filter,
  Schnellauswahl Hub-/Produktionsregionen. Hub-Chancen laden Vertragspreise
  bei Umfangsänderung neu.
- Neue Dateien bewusst vermieden, damit `project.pbxproj` unverändert bleibt.
- Nachbesserung nach Sichtprüfung: Der Coalition Hub (Spielerstruktur in
  C-J6MT) wurde keiner Region zugeordnet, weil der gespeicherte Ort nur das
  Sonnensystem kennt. `PublicContractRegionCatalog` nimmt jetzt eine
  Zuordnung System → Region entgegen (`unresolvedSolarSystemIDs`,
  `systemRegions`); das Panel löst sie über `resolveSolarSystem` (ESI,
  zwischengespeichert) auf. Dadurch steht Insmother als Koalitions-Hub oben.

Prüfung:

- `swift build`; vier neue Tests in `PublicContractTests` (Abruf nur
  gewählter Regionen, Filterung von Angeboten/Suche/Fortschritt/Facetten,
  Hinweise und Reihenfolge der Regionsoptionen, Coalition-Hub-Region über
  das Sonnensystem).
- `swift test`: 475 Swift-Testing-Tests in 31 Suites, 61 Tests in 3 Suites
  und 8 XCTest-Tests bestanden.
- `xcodebuild test` unsigniert: `TEST SUCCEEDED`.
- `EVEStaticDataKit` nicht berührt, nicht erneut getestet.

Offen: Sichtprüfung des Panels und Live-Abruf mit Regionsauswahl durch den
Eigentümer.

## 22. Oktober 2026 – „Automatische Daten“ in die Seitenleiste verlegt

Ziel (Eigentümerauftrag): Dashboard grafisch entlasten; die Karte
„Automatische Daten“ links unten in der Navigation oberhalb des
Vertragsimports einordnen.

Änderung:

- Neue View `SidebarAutomaticDataStatus` in `ContentView.swift` mit den
  bisherigen Zeilen (Programmstart, Verträge, Main-/Home-/Coalition-Hub-Markt)
  und dem Menü zum Pausieren/Fortsetzen der Main-Hub-Aktualisierungen.
  Statusberechnung unverändert aus `DashboardView` übernommen.
- Einklappbar über die Kopfzeile (`sidebar.automatic-data-expanded`,
  Standard ausgeklappt); Mini-Fortschritt bei laufenden Abrufen.
- `AutomaticStatusRow` setzt den Status bei zu geringer Breite unter den
  Titel. Die bisherige Fußzeile „Marktanalysen“ entfällt.
- Dashboard-Kopf zeigt nur noch Titel und Untertitel; dadurch entfällt die
  große Leerfläche über „Industrie & Jobs“.

Prüfung:

- `swift build`, `swift test`: 471 Swift-Testing-Tests in 31 Suites, 61 Tests in 3 Suites und 8 XCTest-Tests bestanden.
- `xcodebuild test` unsigniert: `TEST SUCCEEDED`.
- `EVEStaticDataKit` nicht berührt, nicht erneut getestet.

Offen: Sichtprüfung in der laufenden App (Höhe der Seitenleiste bei kleinen
Fenstern) durch den Eigentümer.

## 22. Oktober 2026 – Fehlergrund je Charakter im Startablauf

Anlass: Am 21.10. scheiterte beim Programmstart der Abgleich aller Charaktere
(„Charaktere: Nicht verfügbar“, authentifizierte Analysen „Unvollständig“),
ohne dass ein Grund sichtbar war; der Batch-Abgleich verwarf die Fehlermeldung.
Nach einem manuellen Abgleich lief wieder alles. Die Ursache ist nicht mehr
feststellbar; die Planner-Änderungen berühren diesen Ablauf nicht.

Änderung:

- `CharacterBatchSyncResult.failures` hält den Grund je Charakter;
  `failureGroups` fasst gleiche Gründe zusammen.
- `CharacterBatchSynchronizer` trennt die Schritte: Autorisierung lesen,
  SSO/ESI-Abgleich, Zuordnung des Ergebnisses, lokales Speichern.
- Die bisherigen Fehlertexte der Charakterverwaltung liegen gemeinsam in
  `EVEConnectionErrorText`.
- Dashboard „Automatische Daten“ zeigt die Gründe unter der Zeile
  Charaktere; der manuelle Dashboard-Abgleich nennt sie in der Fehlermeldung.

Prüfung (isolierte Pfade unter `/private/tmp/eve-functional/sync-reasons-20261022`):

- `swift test`: 471 Swift-Testing-Tests in 31 Suites, 61 Tests in 3 Suites
  (neu: `characterSyncFailuresAreGroupedByReasonWithReadableTexts`).
- `swift test` in `Packages/EVEStaticDataKit`: 8 Tests.
- `xcodebuild test` unsigniert: `TEST SUCCEEDED`.

Offen: Sichtprüfung beim nächsten echten Fehlerfall.

## 21. Oktober 2026 – Teilaufträge in der Bauauftragsliste mit Rundung je Auftrag

Ziel (Eigentümerauftrag): Die Teilaufträge nicht nur für die Zeitschätzung,
sondern als echte Aufträge der Bauauftragsliste verwenden, mit korrekter
Materialrundung je Auftrag.

Änderung:

- **Planner:** Neuer Abgleich `reconcileJobPieces` nach dem Aufbau des
  Produktionsbaums. Je hergestelltem Produkt Gesamtbedarf über alle Zweige,
  Lageranteil, Runs, Bauplan-Zuordnung (`consumeBlueprintJobs`), Aufteilung
  nach `splitRuns` und Rundung jedes Inputs je Teilauftrag; Verarbeitung nach
  allen Verbrauchern (topologisch), damit Rundungsänderungen an Vorprodukte
  weitergehen. Bedarf, Lager, Einkauf, Herstellungsmengen und Aufträge kommen
  aus diesem Abgleich; die frühere Zusammenfassung gleicher Zwischenprodukte
  (`consolidateIntermediateJobs`) entfällt. An eine ausgewählte BPO/BPC
  gebundene Aufträge bleiben ganz. Der Produktionsbaum zeigt weiter den
  Zweigbedarf.
- **Modell:** `IndustryJobCost.piece`/`pieceCount` (optional, alte Pläne ohne).
- **Zeitplan:** arbeitet auf den echten Teilaufträgen (keine zweite
  Aufteilung); anteilige Abhängigkeiten je Produkt.
- **Produktionsübersicht:** Materialkosten je Planzeile werden nach Zweigwerten
  gewichtet und auf den Planwert skaliert (Summe exakt gleich).
- **UI:** Bauauftragsliste mit „Auftrag k von n“ und Dauer, Texte angepasst.

Geänderte Erwartungen: Zwei Planzeilen mit gemeinsamem Zwischenprodukt rechnen
jetzt einen 3-Run-Auftrag (ME 10: 11 statt 4 + 8 = 12 Rohstoffe); die Tests
`stockFirstSharedDemandAgreesWithEveryRequestProjection` und
`recordingStockFirstPlanPreservesPlannerAndRequestCosts` sind entsprechend
angepasst. Neu: `splitIntermediateJobsRoundMaterialsPerInstalledJob`.

Prüfung (isolierte Pfade unter `/private/tmp/eve-functional/job-pieces-20261021`):

- `swift test`: 471 Swift-Testing-Tests in 31 Suites, 60 Tests in 3 Suites.
- `swift test` in `Packages/EVEStaticDataKit`: 8 Tests.
- `xcodebuild test` unsigniert: `TEST SUCCEEDED`.

Offen:

- Ein Produkt, das erst durch die Neurundung über den Lagerbestand hinaus
  benötigt wird und dessen Inputs im Baum nie besucht wurden, kauft diese
  Inputs ohne eigene Bezugswahl.
- Eigentümerabnahme mit der Rhea offen.

## 21. Oktober 2026 – Auftragsaufteilung, Reaktionsstapel und Zeitplan

Ziel: Die vorhandenen Einstellungen „Don't split jobs shorter than“ und „No jobs
longer than“ in der Auftragsdauer nutzen, Reaktionen standardmäßig in Stapeln zu
100 Runs rechnen und die Zeitlogik nachvollziehbar machen. Alles, was nicht
aufeinander wartet, soll gleichzeitig laufen.

Änderung:

- **Core:** `ProductionSchedulingConfiguration.reactionRunsPerJob` (Standard 100,
  alte Daten ebenfalls 100) und `splitRuns(...)`: Fertigung nach Tage-Fenster
  plus Verteilung auf freie Slots, Reaktionen in Stapeln von mindestens der
  Stapelgröße (ein Rest verlängert die Stapel), Wissenschaft ungeteilt.
- **Scheduler:** Der Planer baut Teilaufträge mit anteiligen Abhängigkeiten
  (ein Teil wartet nur auf seinen Anteil am Vorprodukt) und liefert Start/Ende
  je Teil. Der Plan speichert die Aufteilung und die Einträge im
  `slotSchedule`.
- **UI:** Feld „Reaktions-Runs je Auftrag“ mit Erklärung der Aufteilung; im
  Planner die Aufteilungsangabe unter der Dauer und die sortierbare
  Aufklappliste „Zeitplan“.
- Die Teilaufträge betreffen nur die Zeitschätzung; Materialien, Kosten und die
  Bauauftragsliste bleiben ungeteilt.

Prüfung (isolierte Pfade unter `/private/tmp/eve-functional/slots-split-20261021`):

- `swift test`: 470 Swift-Testing-Tests in 31 Suites, 60 Tests in 3 Suites
  (neu: 3 Tests zu Reaktionsstapeln, Tage-Fenster und anteiligen Abhängigkeiten).
- `swift test` in `Packages/EVEStaticDataKit`: 8 Tests.
- `xcodebuild test` unsigniert: `TEST SUCCEEDED`.

Offen:

- Materialrundung je geteiltem Auftrag: im folgenden Eintrag umgesetzt.
- Eigentümerabnahme mit der Rhea und echten Charakteren offen.

## 21. Oktober 2026 – Slot-basierte Auftragsdauer und Industrie-Charaktere

Ziel: Die voraussichtliche Auftragsdauer des Planners aus den tatsächlich
verfügbaren Slots der Charaktere berechnen, statt aus einer pauschalen Slot-Zahl
ohne Abhängigkeiten; je Charakter festlegen, ob, wofür und mit wie vielen Slots
er eingesetzt wird.

Änderung:

- **Core:** `ProductionSchedulingConfiguration` um `scienceSlots` und
  `characterAssignments` (`CharacterIndustryAssignment`: Freigabe, erlaubte
  Tätigkeiten, optionale Grenze je Slot-Art) erweitert; ältere gespeicherte
  Konfigurationen dekodieren mit Standardwerten. `IndustrySkillSlotLimits`
  leitet das Skill-Maximum aus den aktiven Skillstufen ab (SDE-geprüfte IDs
  3387/24625, 45746/45748/45749, 3406/24624). `IndustrySlotScheduler` plant
  alle Aufträge deterministisch mit Abhängigkeiten (Vorprodukt vor Verbraucher,
  Kopie/Forschung/Invention vor dem versorgten Fertigungsauftrag).
  Wissenschaftsaufträge laufen nicht mehr pauschal nacheinander vor der
  gesamten Fertigung.
- **Plan:** `IndustryPlanSnapshot.slotSchedule` speichert Quelle und Slot-Zahlen;
  fehlt für eine benötigte Tätigkeit jeder Slot, ist die Dauer „Nicht
  verfügbar“ statt 0. Alte Pläne bleiben unverändert.
- **UI:** Neuer Bereich „Industrie-Charaktere“ in den Industrieeinstellungen;
  manuelles Feld „Wissenschafts-Slots“; der Planner nennt unter der Dauer Quelle
  und Slot-Zahlen.

Prüfung:

- `swift test`: 466 Swift-Testing-Tests in 30 Suites (5 neue Tests für
  Skill-Maxima, Slot-Auflösung, Scheduler, Legacy-Dekodierung und
  Planner-Abhängigkeit).
- `swift test` in `Packages/EVEStaticDataKit`: 8 Tests.
- `xcodebuild test` unsigniert, isolierte Pfade: `TEST SUCCEEDED`
  (466 Swift-Testing-Tests, 8 XCTest-Fälle).

Offen:

- Aufteilen langer Aufträge: im folgenden Eintrag umgesetzt.
- Industry-/Advanced-Industry-Zeitboni der Charaktere fließen weiterhin nicht
  in die Auftragsdauer ein.
- Visuelle und fachliche Eigentümerabnahme mit echten Charakteren offen.

## 21. Oktober 2026 – Commit und Push des Hub-Chancen-Ausbaus

Auf Auftrag des Eigentümers ist der Stand P0–P13 als `9000f3f` auf `main`
committet und nach `origin/main` gepusht (Fast-Forward von `b6e2547`, kein
Tag). Vorab geprüft: `origin/main` war unverändert, `git diff --check` war
fehlerfrei und der Diff enthielt keine Tokens. Dieser Nachtrag korrigiert die
Aussage in PROJECT_STATE.md, der Stand sei nicht committet.

## 21. Oktober 2026 – P13: Abschluss Hub-Chancen-Ausbau

Ziel: Die Dokumentation auf den Stand P0–P12 bringen, die Nachweise eintragen
und einen Owner-Testleitfaden bereitstellen. Keine neuen Funktionen.

Änderung:

- **ARCHITECTURE.md:** Version-1-Grenzen um den Hub-Vergleich ohne
  Aufteilungsoptimierung ergänzt; Scan-Auslösung und Wiederverwendung an die
  automatische Planung angepasst.
- **PRODUCT.md:** Typischer Arbeitsablauf um Startablauf, Top-Chancen,
  Hub-Chancen, Zielmarkt, Allianzmarkt und Kaufort-Hinweis ergänzt.
- **ACCEPTANCE.md:** Neuer Abschnitt mit den automatischen Nachweisen je
  Schritt; Live- und Owner-Abnahme getrennt als offen ausgewiesen.
- **HANDOFFS.md:** Neue Übergaben; die überholten Opt-in-Teile alter Zeilen sind
  als ersetzt markiert.
- **PROJECT_STATE, README, ROADMAP:** aktualisiert.
- **HUB_CHANCEN_PLAN.md:** Status „implementiert, automatisch geprüft“,
  Checkliste mit offenem Live-/Owner-Teil und Owner-Testleitfaden
  (Abschnitt E).
- **Leerzeichen:** Zwei Zeilen mit Leerzeichen am Zeilenende entfernt.

Prüfung:

- `swift test`: 461 Swift-Testing-Tests in 29 Suites plus 59 Tests in 3 Suites.
- `xcodebuild test` unsigniert: `TEST SUCCEEDED` (461 Swift-Testing-Tests,
  8 XCTest-Fälle).
- `swift test --package-path Packages/EVEStaticDataKit`: 8 Tests, ein
  vorgesehener Real-SDE-Skip.
- `git diff --check` fehlerfrei.

Offen:

- Live-Prüfung (Charaktere, Structure-Märkte, DOTLAN, vollständiger
  Vertragsindex).
- Visuelle und fachliche Eigentümerabnahme nach Leitfaden.

## 21. Oktober 2026 – P12: Kaufort-Hinweis für Mineralien und Mondmaterialien

Ziel: In der Planner-Einkaufsliste den günstigsten Kaufort je Mineral und
Mondmaterial aus den vorhandenen Analysen zeigen, mit Multibuy je Kaufort und
ohne Änderung der Plankosten.

Änderung:

- **Core:**
  - `EVEMultibuyExport.make(items:)` ist jetzt der gemeinsame Formatierer; die
    bestehenden Exporte nutzen ihn unverändert.
  - `MaterialPurchaseLocationHint` enthält die Main-Hub-Differenz nur bei
    vollständiger Markttiefe.
  - `MaterialPurchaseLocationHints` mit `project` und `multibuyGroups`.
- **Planner:** `PlannerPurchaseLocationHintPanel` in der Einkaufsliste mit
  Analyse-Stand (aktuell/veraltet/nicht geladen), sortierbarer Tabelle
  (`PurchaseLocationHintSorting`, gemeinsamer Header), kopierbaren Namen und
  Multibuy-Knöpfen je Kaufort.
- **Texte:** Neue Texte sind deutsch und englisch lokalisiert.
- **Testdatei:** Die neue Test-Suite liegt in der bereits im Xcode-Projekt
  registrierten `MarketPricingTests.swift`; das Projekt selbst ist unverändert.

Prüfung:

- Zwei neue Tests: Zuordnung (nur analysierte Materialien, fehlendes Angebot,
  unvollständige Main-Hub-Tiefe), Gruppierung und gemeinsamer Formatierer;
  Sortierung mit unbekannten Werten am Ende.
- `swift test`: 461 Tests in 29 Suites und 59 Tests in 3 Suites erfolgreich.
- Xcode-Debug-Build erfolgreich.

Offen: Visuelle Owner-Abnahme. Als Nächstes folgt P13 (Abschluss).

## 21. Oktober 2026 – P11: Allianzmarkt als manuelles Verkaufsziel

Ziel: Ein zehntes Planner-Szenario „Allianzmarkt (manuell)“ mit eigenem
Zielmarkt und kopierbarem Slack-Angebot einführen.

Änderung:

- **Core:**
  - Neu sind `PlannerAllianceSaleInput`, `PlannerAllianceSaleResult` und
    `PlannerAllianceSaleCalculator` (mit Angebotstext).
  - Die Kosten sind `totalProductionCost` plus der Ausgangstransport des
    Lieferhubs. Verkauft wird nur die abgenommene Menge; die Gebühr ist
    standardmäßig 0 % als Annahme.
  - Unverfügbar ohne Preis, Route, Kosten oder bei mehreren Produkten.
  - `PlannerTargetMarket.allianceMarket`, das optionale Feld
    `IndustryPlanSnapshot.allianceSale` und ein Vorschlag inklusive Allianz.
- **Planner:**
  - Karte mit Ergebnis, Hinweisen (manuelle Gebühr, unverkaufter Rest, Grund
    bei Unverfügbarkeit) und Eingabefeldern.
  - Der ortsabhängige Parser `PlannerAllianceInputParser` prüft die Eingaben.
  - Entwurf in `planner.alliance-sale.draft.v1`; neue Pläne übernehmen die
    Eingaben.
  - Die Karte ist umrandet, wenn der Allianzmarkt als Zielmarkt gewählt ist.
- **Kopieren:** `EVEEntityText` hat eine optionale eigene
  Barrierefreiheitsbeschriftung für den Slack-Text bekommen, mit derselben
  Kopierrückmeldung.
- **Produktionsübersicht:** Die Spalte „Ziel“ kennt den Rang 3 für
  Allianzmarkt.
- **Texte:** Neue Texte sind deutsch und englisch lokalisiert.

Prüfung:

- Vier neue Tests:
  - volle Kosten bei Teilabnahme, Standardgebühr, Angebotstext;
  - Unverfügbarkeit ohne Preis, Route, Coalition-Szenario, Einzelprodukt oder
    Kosten sowie bei ungültiger Gebühr;
  - Vorschlag Allianz und Lesbarkeit älterer Snapshots;
  - Parser.
- `swift test`: 460 Tests in 28 Suites und 58 Tests in 3 Suites erfolgreich.
  Der eine längere Parallellauf trat wieder direkt nach dem Neubau auf.
- Xcode-Debug-Build erfolgreich.

Offen: Visuelle und fachliche Owner-Abnahme. Die Produktionsübersicht übernimmt
den Allianzpreis nicht automatisch als Verkaufspreis; der bleibt eine manuelle
Eingabe. Als Nächstes folgt P12.

## 21. Oktober 2026 – P10: Zielmarkt im Planner

Ziel: Im Planner einen Zielmarkt ausdrücklich wählen, vorschlagen, hervorheben
und speichern, ohne die Rechnung zu ändern.

Änderung:

- **Core:** `PlannerTargetMarket` mit Abbildung von `OpportunityHubRole`,
  `PlannerTargetMarketSuggestion` (höchster endgültiger Gewinn, vorläufige oder
  unverfügbare Szenarien ausgeschlossen, Gleichstand Main → Home → Coalition)
  und das optionale Feld `IndustryPlanSnapshot.targetMarket`.
- **Planner:**
  - Zielmarkt-Fläche mit Segmentauswahl, Vorschlag und „Vorschlag übernehmen“.
  - Die Karten des gewählten Hubs sind umrandet.
  - Die Entwurfswahl liegt in `AppSetting` (`planner.target-market.draft.v1`).
  - Eine Übergabe mit `targetMarket` setzt vor; die manuelle Wahl hat Vorrang.
  - Neue Pläne übernehmen die Wahl; eine Änderung beschriftet den aktiven Plan
    neu.
- **Produktionsübersicht:** Die sortierbare Spalte „Ziel“ ist hinten angehängt.
  Rang Main/Home/Coalition, „Nicht gewählt“ unbekannt.
- **Schema:** Keine SwiftData-Schemaänderung.
- **Texte:** Neue Texte sind deutsch und englisch lokalisiert.

Prüfung:

- Drei neue Tests: Vorschlag (Maximum, vorläufig ausgeschlossen, Gleichstand,
  keiner), Speicherformat (alt ohne Feld lesbar, neu mit Feld, Rechnung
  unverändert) und Spaltenrang/Text.
- `swift test`: 457 Tests in 28 Suites und 57 Tests in 3 Suites erfolgreich.
- Xcode-Debug-Build erfolgreich.

Offen: Visuelle Owner-Abnahme. Als Nächstes folgt P11 (Allianzmarkt als
manuelles Verkaufsziel); er erweitert `PlannerTargetMarket`.

## 21. Oktober 2026 – P9: Dashboard-Karte „Top-Chancen“

Ziel: Auf dem Dashboard je Hub die besten gespeicherten Chancen zeigen, mit
Sprung in die Chancenansicht und Übergabe an den Planner.

Änderung:

- **Rangfolge im Core:** `ManufacturingOpportunityTopRanking` bewertet nach
  täglichem Gewinnpotenzial mit Standardannahmen (`standardCostSheet`, kein
  Lager, Hub-Route). Zeilen ohne Wert fallen weg; die Reihenfolge ist stabil.
- **Dashboard:** `DashboardTopOpportunitiesPanel` zeigt bis zu 5 Einträge je
  Hub und berechnet die Rangfolge abseits des Main Actors. Hub-Titel springen in
  die Chancenansicht, „Bauen“ übergibt Charge und Zielmarkt über
  `DashboardNavigationRequest.plannerLaunch`.
- **Hinweise:** nicht konfiguriert, gleich anderem Hub, unvollständig, kein
  Scan.
- **Texte:** Neue Texte sind deutsch und englisch lokalisiert.

Prüfung:

- Zwei neue Tests: Rangfolge (Grenze, ohne Wert ausgeschlossen, absteigend,
  Werte gleich der Standardprojektion, stabile Reihenfolge) und Übergabe der
  Charge mit Zielmarkt.
- `swift test`: 455 Tests in 28 Suites und 56 Tests in 3 Suites erfolgreich.
- Xcode-Debug-Build erfolgreich.

Offen: Visuelle Owner-Abnahme der Karte. Als Nächstes folgt P10 (Zielmarkt im
Planner).

## 21. Oktober 2026 – P8: Öffentliche Verträge als Erlösquelle in den Hub-Chancen

Ziel: In allen Chancenansichten zusätzlich den Verkauf über einen öffentlichen
Vertrag zeigen, mit Vertragspreis, Gewinn und ROI.

Änderung:

- **Core:** Neu sind `ManufacturingOpportunityContractContext`,
  `ManufacturingOpportunityContractProjection` und
  `ManufacturingOpportunityContractProjector`. Die Projektion nutzt die
  universumsweite Referenz wie der Planner und zieht den bestätigten
  Vertragsgebührensatz ab. Ohne Satz wird „vor Vertragsgebühr“ markiert; ist der
  Index unvollständig, gilt der Wert als vorläufig.
- **Kosten und Sortierung:** `costs(…, contract:)` und die Sortierspalten
  `.contractPrice`/`.contractProfit`.
- **Runtime:** `loadOpportunityContractReferences` liest gebündelt nur den
  lokalen Index und nutzt einen gleichen Typsatz fünf Minuten wieder.
  `publicContractFeeRate(for:)` liefert den Satz je Rolle.
- **Ansicht:**
  - Spalten „Vertragspreis“ und „Vertragsgewinn“; „≈“ markiert vorläufige
    Werte.
  - Detailwerte mit Hinweisen.
  - Die Kandidatenprojektion rechnet neu, sobald Referenzen oder Satz
    wechseln.
- **Texte:** Neue Texte sind deutsch und englisch lokalisiert.

Prüfung:

- Zwei neue Tests: bestätigte Gebühr, vor Gebühr, ungültiger Satz, vorläufig,
  kein Angebot, fehlende Kosten; Sortierung beider Spalten mit unbekannten
  Werten am Ende.
- `swift test`: 454 Tests in 28 Suites und 55 Tests in 3 Suites erfolgreich.
- Xcode-Debug-Build erfolgreich.

Abweichung vom Prompt: Gelesen wird gebündelt für alle Typen des angezeigten
Scans, nicht nur für die gerade sichtbaren Zeilen. Wert- und Sortierfilter
brauchen die Vertragswerte vor der Sichtbarkeitsfilterung. Die
Fünf-Minuten-Wiederverwendung begrenzt die Last.

Offen: Laufzeitmessung der Indexabfrage mit vollständigem echtem Index,
Owner-Abnahme. Als Nächstes folgt P9.

## 20. Oktober 2026 – P7: Ansicht „Coalition-Hub-Chancen“

Ziel: Die Coalition-Hub-Chancen mit derselben Oberfläche zeigen, ergänzt um den
Transport Home → Coalition.

Änderung:

- **Navigation:** Neuer Bereich `coalitionHubOpportunities` nach den
  Home-Hub-Chancen.
- **Ansicht:** Daten, Fehler und Fortschritt kommen je Rolle aus
  `opportunityState(for:)`. Die Logistik läuft je Zeile über
  `saleRoute(for:)`, damit Runs-Änderungen den Weitertransport neu bepreisen.
- **Core:** `onwardTransportCost` in Logistik- und Kostenprojektion, neue
  Sortierspalte `.onwardTransport`.
- **Spalte und Details:** Neue Tabellenspalte „Home → Coalition“ mit Tooltip.
  Die Details zeigen Betrag und konkreten Unverfügbarkeitsgrund.
- **Leerzustände:** gleich Main, gleich Home (Sprung zu den Home-Hub-Chancen),
  unvollständig, kein Scan.
- **Texte:** Neue Texte deutsch und englisch, dazu die bisher unübersetzte
  Capital-Selbstsprung-Meldung.

Prüfung:

- Zwei neue Tests: aufgezeichneter Weitertransport mit sortierter Reihenfolge
  (unbekannt aufsteigend am Ende, absteigend am Anfang); Navigation, Texte und
  Schlüssel.
- `swift test`: 452 Tests in 28 Suites und 55 Tests in 3 Suites erfolgreich.
- Xcode-Debug-Build erfolgreich.
- Einzelne langsame Parallelläufe direkt nach Neubauten waren nicht
  reproduzierbar; seriell und wiederholt dauert die Suite etwa 2,2 s.

Offen: Visuelle und fachliche Owner-Abnahme mit echtem Coalition Hub. Als
Nächstes folgt P8.

## 20. Oktober 2026 – P6: Coalition-Hub-Markt-Snapshot, Bedarf und Transport

Ziel: Für den Coalition Hub einen eigenen Markt-Snapshot, Bedarfsledger und eine
Chancenanalyse mit Transport Home → Coalition erzeugen. Der Eigentümer hat auf
Rückfrage entschieden: erst P6, danach P7.

Änderung:

- **Gemeinsamer Ablauf:** Der Home-Hub-Code aus P4 ist auf Rollen
  verallgemeinert. Neu sind `SecondaryHubOpportunityState`, die Stores je
  Rolle, `HubOpportunityScanTarget` (mit `sharesHomeHub`) und
  `analyzeSecondaryHubOpportunities`. Die bisherigen Home-Zugriffe bleiben als
  berechnete Properties.
- **Reihenfolge:** Der Main-Hub-Scan rechnet danach Home und dann Coalition.
- **Core:** `OpportunityCoalitionTransportBasis` (Kurier, Jump Freighter,
  unverfügbar) mit `transport(for:)`. Der Snapshot hat das Feld
  `coalitionTransport`, dazu kommen `saleRoute(for:)` und
  `MarketOrderSnapshot.restricted(to:)`.
- **Charakterdaten:** Die Charakter-Fähigkeiten für die Pilotenwahl übergeben
  Startablauf und Planner-Konfiguration.
- **Dashboard:** Neue Zeile „Coalition-Hub-Markt“; die Home-/Coalition-Zeilen
  nutzen jetzt eine gemeinsame Rollenfunktion.
- **Lokalisierung:** Neue Texte deutsch und englisch.

Prüfung:

- Zwei neue Tests:
  - Kurierpreis, blockiertes Capital, unverfügbare Grundlage, Zeilenroute mit
    Gesamtlogistik 2 Mio. ISK und Speicherformat;
  - Coalition-Zielauflösung inklusive gleich Main/Home.
- Die P4-/P5-Tests sind unverändert grün.
- `swift test`: 451 Tests in 28 Suites und 54 Tests in 3 Suites erfolgreich.
- Xcode-Debug-Build erfolgreich.

Offen:

- Live-Prüfung mit echtem Coalition Hub (Structure-ACL, DOTLAN) und
  Owner-Abnahme.
- Selbstspringende Capitals bleiben in der Chancenliste bewusst unverfügbar.
- P7 (Ansicht).

## 20. Oktober 2026 – P5: Ansicht „Home-Hub-Chancen“

Ziel: Die Home-Hub-Chancen mit derselben Oberfläche wie die Main-Hub-Chancen
zeigen.

Änderung:

- **Navigation:** Neuer Bereich `homeHubOpportunities` direkt nach den
  Main-Hub-Chancen.
- **Rolle in der Ansicht:** `ManufacturingOpportunitiesView` hat die Rolle
  `hubRole`. Daten, Fehler, Bedarf und Fortschritt kommen je Rolle aus der
  Runtime.
- **Logistik:** über `defaultSaleRoute`. Für Home gibt es keinen Rückweg zum
  Main Hub.
- **Filter:** Persistierte Filter haben eigene Schlüssel über
  `OpportunityHubRole.storageKey`; die Main-Schlüssel sind unverändert.
  Favoriten, Blueprint-Umlage und der Corporation-Hangar-Schalter bleiben
  gemeinsam.
- **Texte:** `OpportunityHubText` passt Kopf, Leerzustand, Fortschritt,
  Grundlage, Gesamtkosten-, Erlös- und Gebühren-Tooltips sowie
  Verkaufswarnungen an. Materialwarnungen bleiben „Main Hub“.
- **Leerzustände:** kein Home Hub, Home = Main, unvollständiger Ort, noch kein
  Scan.
- **Übergabe:** `PlannerLaunchRequest.targetMarket` übergibt „Home Hub“ beim
  Bauen.
- **Lokalisierung:** Neue Texte deutsch und englisch, darunter auch die
  P3-Logistikmeldungen.

Prüfung:

- Drei neue Tests: Schlüssel und Route, Textanpassung, Navigation und
  Zielmarkt-Übergabe.
- `swift test`: 450 Tests in 28 Suites und 53 Tests in 3 Suites erfolgreich.
- Xcode-Debug-Build erfolgreich; `plutil` OK.
- Visuelle Prüfung in der laufenden App steht aus.

Offen:

- Visuelle und fachliche Owner-Abnahme mit echtem Home Hub.
- Die Detail-Tooltips zu Runs/ME/TE nennen bewusst weiter die gewichteten
  Main-Hub-Materialpreise.
- P6.

## 20. Oktober 2026 – P4: Home-Hub-Markt-Snapshot und Bedarf

Ziel: Für den Home Hub einen eigenen Markt-Snapshot, einen eigenen
Bedarfsledger und eine Chancenanalyse erzeugen und speichern; noch ohne eigene
Ansicht.

Änderung:

- **Ablauf:** Der Home-Hub-Scan läuft am Ende jedes Main-Hub-Scans. Er nutzt
  dessen Katalog-, Material- und Anlagenkontext wieder und übernimmt damit die
  6-Stunden-Wiederverwendung, die Startfreigabe, die Priorität und den
  Planner-Vorrang.
- **Ziel und Marktdaten:** `HomeHubOpportunityScanTarget` bestimmt, woher der
  Markt kommt: NPC-Station (Regionsbuch) oder Player Structure (Structure-Markt
  mit Charakter-Lease, Home-Händler bevorzugt). Bei `sharesMainHub` läuft kein
  zweiter Scan; ein unvollständiger Ort wird gemeldet.
- **Speicher:** Eigene Stores unter `market/home-hub-*.json`. Gespeicherte
  Home-Daten werden beim Start geladen.
- **Autorisierungen:** Startablauf und Dashboard übergeben die
  Charakter-Autorisierungen mit `rememberMarketAuthorizations`.
- **Dashboard:** Neue Zeile „Home-Hub-Markt“ in der Karte „Automatic data“.
- **Texte:** Neue Texte sind deutsch und englisch lokalisiert.

Prüfung:

- Zwei neue Tests: Zielauflösung (nicht konfiguriert, gleich Main, NPC,
  Struktur, unvollständig, Legacy) und leerer Grundzustand.
- Die Rollenrechnung selbst ist durch die P3-Tests abgedeckt.
- `swift test`: 449 Tests in 28 Suites und 51 Tests in 3 Suites erfolgreich.
- Xcode-Debug-Build erfolgreich; `plutil` für beide Sprachdateien OK.
- Ein echter ESI-Abruf (NPC-Region bzw. Structure-Markt) ist nicht live geprüft.

Offen:

- Live-Prüfung mit echtem Home Hub und Owner-Abnahme.
- Liegt ein Home Hub als NPC-Station in derselben Region wie der Main Hub, wird
  das Regionsbuch ein zweites Mal geladen.
- P5 (Ansicht).

## 20. Oktober 2026 – P2: Ladestatus des Startablaufs auf dem Dashboard

Ziel: Den Stand des P1-Startablaufs je Bereich mit Zustand und Zeitpunkt auf dem
Dashboard zeigen. Der Eigentümer hatte P2 zunächst übersprungen und es nach P3
ausdrücklich nachbeauftragt.

Änderung:

- **Startablauf beobachtbar:** `StartupDataLoad` ist jetzt ein
  `ObservableObject` (`phase`, `characterResult`).
- **Status-Projektor:** Der reine `StartupDataStatusProjector`
  (`ContentView.swift`) leitet die Zeilen für Charaktere, Lager & Baupläne,
  Reaktionen, Mondmaterialien und Mineralien ab. Die Quellen sind das
  Sync-Ergebnis, die ESI-Metadaten `assets`/`blueprints` und die
  Analyse-Snapshots samt Fehlerzuständen.
- **Anzeige:** `StartupDataStatusSection` steht in der vorhandenen Karte
  „Automatic data“ über den Zeilen für Verträge und Main-Hub-Markt. Die
  Zeilendarstellung ist als gemeinsame `AutomaticStatusRow` ausgelagert.
- **Texte:** Neue Texte sind deutsch und englisch lokalisiert.

Prüfung: Vier neue Tests decken ab:

- die Zusammenfassung der Zustände,
- Charaktere/Lager je Phase inklusive fehlender Bauplan-Metadaten,
- Analysefehler und Wartezustand,
- die Phasen-Veröffentlichung.

`swift test`: 449 Tests in 28 Suites und 49 Tests in 3 Suites erfolgreich.
Xcode-Debug-Build erfolgreich. Beide `Localizable.strings` sind mit `plutil`
geprüft.

Offen: Visuelle Prüfung in der laufenden App und Owner-Abnahme. Als Nächstes
folgt P4.

## 20. Oktober 2026 – P3: Chancen-Kern je Hub-Rolle

Ziel: Den Main-Hub-Chancen-Kern für Home- und Coalition-Hub nutzbar machen,
ohne das Main-Hub-Verhalten zu ändern. Umfang: nur Kern und Tests, keine UI.
P2 (Ladestatus) hat der Eigentümer übersprungen; es bleibt offen.

Änderung:

- **Hub-Rolle:** `OpportunityHubRole` (main/home/coalition) mit Dateinamen je
  Rolle. Die Main-Hub-Dateien heißen weiter `market/main-hub-*.json`.
- **Analyzer:** `ManufacturingOpportunityAnalyzer.analyze` hat optional
  `hubRole`, `saleHub` und `saleMarket`. Material wird weiter am Main-Hub-Markt
  bewertet, das Produkt am Verkaufsmarkt.
- **Snapshot:** `ManufacturingOpportunitySnapshot` hat die optionalen Felder
  `hubRole`/`saleHub`. Bei Main-Hub-Scans bleiben sie leer und werden nicht
  geschrieben.
- **Logistik:** `ManufacturingOpportunitySaleRoute` steuert die Route (Main
  Hin- und Rücktransport, Home ohne Rücktransport, Coalition mit
  eingespeisten Kosten Home → Coalition). Der Main-Pfad ist unverändert; neu
  ist nur `saleHubLogistics`.
- **Speicherpfade:** `RuntimeState` erzeugt sie über
  `opportunityDemandFileURL`/`opportunitySnapshotFileURL`.

Prüfung: Sechs neue Tests decken ab:

- identische Main-Hub-Ergebnisse und Dateischlüssel,
- Home-Verkauf mit Materialkauf am Main Hub,
- Abweisung fehlender oder falscher Verkaufsmärkte,
- die Routen,
- die Dateinamen,
- die Main-Hub-Pfade in der App.

Die bestehenden Main-Hub-Tests sind unverändert grün. `swift test`: 449 Tests
in 28 Suites und 45 Tests in 3 Suites erfolgreich. Xcode-Debug-Build erfolgreich.

Offen:

- P2 (vom Eigentümer übersprungen).
- P4 lädt Home-Hub-Marktdaten und speist sie ein.
- Die Warntexte nennen noch wörtlich „Main Hub“ und werden mit den Ansichten
  P5/P7 angepasst.
- Keine Live- oder Owner-Prüfung.

## 20. Oktober 2026 – P1: Zentraler Startablauf „ESI laden“

Ziel: Beim Programmstart alle Daten automatisch laden (Eigentümerentscheid,
[HUB_CHANCEN_PLAN.md](Documentation/HUB_CHANCEN_PLAN.md)).

Änderung:

- **Startablauf:** `StartupDataLoad` in `RuntimeState.swift` läuft einmal je
  Prozess. Er synchronisiert Charaktere und lädt die Planner-Konfiguration
  parallel. Danach startet er Mond-, Mineral- und Reaktionsanalyse und gibt mit
  `releaseStartupAutomaticScans` die automatischen Main-Hub- und
  Public-Contracts-Scans frei.
- **Sync-Logik:** Die Charakter-Synchronisierung aus dem Dashboard ist in
  `CharacterBatchSynchronizer` (`ContentView.swift`) ausgelagert. Das Dashboard
  übernimmt beim Start dieses Ergebnis und wartet bei Bedarf, bis der Ablauf
  gestartet ist.
- **Main-Hub-Einwilligung:** Die Einwilligung und ihre Versionsprüfung sind
  entfernt. Die Pause im Dashboard gilt nur noch für den laufenden App-Prozess.
- **Vertragsimport:** Der Automatikschalter des Vertragsindex wird beim Start
  wieder eingeschaltet.
- **Doppelte Planung:** Eine zusätzliche Prüfung nach dem Laden des Zustands
  verhindert, dass der Vertragsimport doppelt eingeplant wird.

Begründung in [DECISIONS.md](Documentation/Consolidation/DECISIONS.md); PRODUCT.md
und ARCHITECTURE.md sind angepasst.

Prüfung: Fünf neue Tests in `RuntimeFeatureStateTests` decken ab:

- Reihenfolge (Analysen und Scans erst nach Charakteren und Konfiguration),
- einmaliger Lauf mit Mitnutzung des Ergebnisses,
- frühes Warten des Dashboards,
- Abbruch ohne Folgeschritte,
- keine Scans ohne Hintergrunddienste.

`swift test`: 444 Tests in 28 Suites und 44 Tests in 3 Suites erfolgreich.
Xcode-Debug-Build (`CODE_SIGNING_ALLOWED=NO`) erfolgreich. `EVEStaticDataKit`
wurde nicht berührt und nicht separat getestet.

Offen: Live-Prüfung des Startablaufs mit echten Charakteren und die
Owner-Abnahme stehen aus. Als Nächstes folgt P2 (Ladestatus auf dem Dashboard).

## 20. Oktober 2026 – P0: Abgleichstabelle gegen den Code geprüft

Ziel: Die dokumentbasierte Abgleichstabelle in
[HUB_CHANCEN_PLAN.md](Documentation/HUB_CHANCEN_PLAN.md) gegen den Quellcode
prüfen (nur lesen).

Ergebnis: Alle 19 Statuswerte sind bestätigt, keiner musste korrigiert werden.
Belege:

- **Startpfad** (`EVENexusSimpleApp.swift`, `RuntimeState.init`): lädt SDE,
  Dienststatus, Bedarfsledger, Chancen-Snapshot, LP-Katalog und den
  Vertragsspeicher.
- **Main-Hub-Automatik und Vertragsautomatik**: beide nur nach Opt-in.
- **Charakter-Sync, Reaktionen, Mond und Mineral**: werden erst über `.task` des
  Dashboards angestoßen.
- **Chancen**: Speicherung fest in `market/main-hub-*.json`, ohne öffentliche
  Verträge.
- **Planner**: neun `SaleScenarioResult`-Felder, aber kein gespeicherter
  Zielmarkt und kein Allianzmarkt.
- **Kaufort-Empfehlung**: `MaterialPurchaseRecommendationProjector` ist nicht an
  den Planner angebunden.

Zusätzlich gefunden: Das Dashboard hat bereits eine Karte „Automatic data“; das
ist im Plan als Hinweis für P2 vermerkt.

Prüfung: Code nur gelesen, keine Codeänderung, deshalb kein Build und kein
Testlauf. PRODUCT.md ist unverändert.

Offen: P1–P13.

## 20. Oktober 2026 – Abgleich Ablaufdiagramm, Plan Home-/Coalition-Hub-Chancen

Ziel: Das Ablaufdiagramm des Eigentümers (Programmstart → ESI laden → Analysen,
Dashboard, Verträge und Hub-Chancen → Planer → Produktionsentscheidung) mit dem
aktuellen Stand abgleichen. Fehlende Punkte als Checkliste und in kleinen Prompts
planen.

Änderung: Neu ist [Documentation/HUB_CHANCEN_PLAN.md](Documentation/HUB_CHANCEN_PLAN.md)
mit Abgleichstabelle, Checkliste, Abhängigkeitsplan und den Prompts P0–P13. Jeder
Prompt nennt seinen Nachfolger. ROADMAP.md verweist unter „Geplant“ darauf.
Eigentümerentscheide: Allianzmarkt ist ein manuelles Verkaufsziel; beim
Programmstart wird alles automatisch geladen (ersetzt die bisherigen Opt-ins; die
Regeländerung wird erst in P1 umgesetzt und begründet).

Ergebnis und Prüfung: Es ist nur Dokumentation entstanden; Code und Verhalten
sind unverändert, ein Build war nicht nötig. Die Bewertung beruht auf PRODUCT.md
und ARCHITECTURE.md; eine Codeprüfung fand in diesem Schritt nicht statt.

Offen: P0 (Codeverifikation der Abgleichstabelle) bis P13.

## 29. September 2026 – Projektweite Modellvorgabe

Ziel: Alle neuen Codex-Aufgaben des Projekts standardmäßig mit GPT-5.6 Sol und
Reasoning-Stufe High ausführen, sofern der Benutzer für eine Aufgabe nichts
anderes vorgibt.

Änderung: Die lokale Projektkonfiguration setzt `model = "gpt-5.6-sol"` und
`model_reasoning_effort = "high"`. AGENTS, MODEL_POLICY und die aktiven
Steuerdokumente nennen denselben Standard. Ein automatischer Modellwechsel ist
ausgeschlossen. Wenn der Standard nicht ausreicht, muss der Agent vor einem
Wechsel zwei oder drei konkrete Optionen mit exaktem Modell, Reasoning-Stufe,
Empfehlung und kurzem Trade-off zur Auswahl vorlegen.

Ergebnis und Prüfung: Die TOML-Konfiguration ist syntaktisch geprüft; die aktiven
Steuerdateien enthalten keine widersprechende Standardmodell-Angabe. Bereits
laufende Sitzungen können ihre Startkonfiguration beibehalten; globale
App-Einstellungen wurden nicht verändert.

## 25. September 2026 – Projektkonsolidierung

Ein aktiver Projektstamm; Astra Medium als Standardmodell. Vollständiger lokaler
Arbeitsstand einschließlich Fensterkorrektur übernommen. Zwei Entwicklungslinien
und das Backup über Hashinventare verglichen, Altstände recoverbar erhalten.
Produktname und Dokumentationskanon vereinheitlicht; Fachlogik und Datenidentitäten
unverändert. Abweichende Legacy-Funktionen nicht heimlich integriert oder gelöscht.
Konkrete Auswahl, Prüfungen und Grenzen: [Konsolidierungsbericht](Documentation/Consolidation/VALIDATION.md).
Alle folgenden Einträge sind historische Nachweise mit ihren damaligen Namen.

Dieses Tagebuch dokumentiert die Entwicklungsschritte in zeitlicher Reihenfolge.
Es ist keine zweite Spezifikation: Das aktuell gültige Verhalten steht in
[`dokumentation.md`](dokumentation.md), die detaillierten Prüfbelege in
[`Documentation/ACCEPTANCE.md`](Documentation/ACCEPTANCE.md).

Die Einträge bis zum 1. August stützen sich auf die Git-Historie. Die danach
aufgeführten Schritte sind aus den datierten Architektur-, Handoff- und
Acceptance-Nachweisen des aktuellen lokalen Arbeitsstands rekonstruiert. Da
dieser Arbeitsstand noch nicht vollständig eingecheckt ist, beschreibt die
Reihenfolge Themenblöcke und nicht zwingend einzelne Commits.

## 29. August 2026 – Mineralien-Kaufanalyse

Ziel: Neben der bestehenden Mond-Kaufanalyse einen gleichartigen, rein
lesenden Preis- und Mengenvergleich für alle veröffentlichten Mitglieder der
aktiven SDE-Gruppe `Mineral` bereitstellen. Main Hub, Home Hub, Coalition Hub
und ausdrücklich gewählte Vergleichsmärkte sollen den niedrigsten Sell-Preis,
die exakte 110-%-Grenze, die bis einschließlich dieser Grenze verfügbare Menge
und die drei günstigsten frischen Märkte zeigen.

Sicherung: Der umfangreich veränderte Arbeitsstand wurde vor dem ersten
Quellcodeeingriff als
`/private/tmp/EVE-NEXUS-SIMPLE-before-mineral-analysis-20260829-193854.tar.gz`
archiviert. `gzip -t` bestand, zentrale Quell-, Projekt- und
Dokumentationspfade waren im Archiv vorhanden. Die SHA-256-Prüfsumme lautet
`10773fc80f4ae8909c7923f94d84475e266aa1ba9065436aef9b1cf720ed6701`.
Vorhandene unabhängige Änderungen im Checkout blieben unangetastet.

Entwicklung:

- die mondspezifischen Katalog-, Preisband-, Ranking- und Snapshot-Verträge zu
  gemeinsam verwendbaren `MaterialPurchaseAnalysis`-Typen verallgemeinert;
  bestehende Moon-Namen bleiben als kompatible Typaliase erhalten;
- den aktiven SQLite-SDE-Katalog um die veröffentlichte Gruppe `Mineral`
  erweitert. Eine fehlende Gruppe bleibt ein ausdrücklicher Fehler; es gibt
  keine fest codierte Ersatzliste und keine erfundenen Namen oder Werte;
- den vorhandenen NPC-/Structure-Marktpfad in einen gemeinsamen Materiallader
  überführt. Mond und Mineralien behalten getrennte Snapshots, Fehler,
  Aktualisierungszustände und Cache-Identitäten; Main, Home, Coalition und
  Vergleichsmärkte stammen weiter aus dem zentralen gespeicherten Rollenmodell;
- eine gemeinsame SwiftUI-Analyseoberfläche für beide Katalogarten gebaut und
  die Mineralienseite direkt neben der Mondseite in die Navigation gesetzt.
  Gegenstands- und Ortsnamen verwenden die gemeinsamen kopierbaren
  EVE-Komponenten. Preisbasierte Hubsortierung, Freshness-Ranking, Diagnosen und
  der vollständige PNG-Export bleiben gemeinsam; Mineralexporte beginnen mit
  `Mineralien-Kaufanalyse_`;
- deutsche und englische Texte, Hauptdokumentation, Architektur und
  Acceptance-Nachweis auf den gemeinsamen Vertrag aktualisiert. Die Anzeige
  bleibt sitzungsgebunden; eine Datenbank- oder SwiftData-Migration war nicht
  erforderlich.

Prüfung: Die fokussierten Katalog-, Markt- und Runtime/App-Suiten bestehen. Der
vollständige isolierte SwiftPM-Lauf baut Core und App und besteht mit 406
Swift-Testing-Tests in 26 Suiten plus 11 App-XCTest-Fällen, insgesamt 417
Tests. Der unsignierte native Xcode-Debug-Build aus einer temporären Kopie des
aktuellen Arbeitsstands endet mit `BUILD SUCCEEDED`; die native Xcode-Testaktion
besteht mit 384 Tests in 23 Suiten und `TEST SUCCEEDED`. Der ausdrücklich
optionale Real-SDE-Test bleibt mangels vorbereitetem Paket in beiden Läufen
wie vorgesehen übersprungen. Striktes Swift-Formatting, beide
Lokalisierungskataloge, Dublettenprüfung und `git diff --check` bestehen.

Sichtprüfung: Die befüllte deutsche Debug-App wurde bei 1280 × 768 im
Dunkelmodus geöffnet. Sie zeigte 15 Mineralien aus dem aktiven SDE und vier
frische konfigurierte Märkte: Jita als Main Hub, UALX als Home-Structure,
C-J6MT als Coalition-Structure und Amarr als Vergleichsmarkt. Preis,
110-%-Grenze, aufsummierte Menge, Rang und ausdrückliche
„keine Sell Orders“-Zustände waren sichtbar; die vier Hubspalten passten in
das Standardfenster. Sortier- und Copy-Steuerungen waren im Accessibility-Baum
vorhanden. Die Prüfung deckte dort zugleich auf, dass eine Markt-Zelle zunächst
nur Mineral und Hub benannte. Ihr gemeinsames Accessibility-Label enthält nach
der Korrektur zusätzlich Preis, Grenze, Menge, Rang und Frische-/Fehlerzustand;
dieser letzte reine Accessibility-Schritt wurde erneut gebaut und automatisiert
getestet.

Offen: Mindestfenster, horizontaler Tabellenlauf, Hellmodus, tatsächliche
Tastatur-/VoiceOver-Bedienung, Kopierfeedback und ein gespeicherter,
vollständiger ungeclippter Mineral-PNG-Export bleiben Sicht-/Owner-Abnahme.
Ebenso offen ist der unabhängige Vergleich mindestens eines Minerals je
eingerichtetem Hub mit dem aktuellen EVE-Orderbuch; der erfolgreiche Live-Abruf
in der App und die automatisierten Fixtures sind dafür kein Ersatz.

## 16. August 2026 – Planner-Start, Vertragsreferenzen und Dropdown-Flächen

Ziel: Einen einzelnen Klick auf **Berechnen** sofort sichtbar bestätigen,
unbemerkte Mehrfachstarts verhindern, während einer laufenden
Public-Contracts-Aktualisierung bereits belegte Vertragsangebote wieder
nutzbar machen und aufklappbare Flächen vollständig anklickbar machen.

Diagnose: Der Planner setzte `isWorking` erst in der abschließenden
Kalkulation. Davor liefen bereits Eingabevorbereitung, Marktgrundlagen und bis
zu zwei Produktionsbaum-/BPO-/BPC-Auflösungen. Der Button blieb in dieser Zeit
aktiv; ein weiterer Klick stornierte die laufende Task und begann wieder von
vorn. Die Abschlussberechnung bereitete außerdem denselben Eingabegraphen noch
einmal vor. Bei Vertragsszenarien machte bereits ein einziger noch ausstehender
Vertragsdetailabruf den gesamten universumsweiten Index unvollständig und
verwarf dadurch auch vorhandene, positive, passende Einzelangebote. Die
adaptiven Verkaufskarten übernahmen die Höhe der größten Karte einer Gridzeile,
aber nur ihre kurze Kopfzeile war anklickbar. Drei verbliebene native
`DisclosureGroup`-Kontrollen verwendeten ebenfalls nicht die gemeinsame
vollbreite Steuerung.

Entwicklung:

- den vollständigen Quell-, Projekt-, Paket- und Git-Arbeitsstand vor der
  Änderung unter
  `/private/tmp/EVE-NEXUS-SIMPLE-source-backup-2026-08-16_18-24-15_CEST`
  gesichert. HEAD und SHA-256 des vollständigen Git-Status stimmen mit dem
  Checkout überein; beide enthalten 4.759 Dateien außerhalb der bewusst
  ausgelassenen, neu erzeugbaren `.build`-/DerivedData-Verzeichnisse;
- den lokalen Planner-Phasenstatus vor jede teure Arbeit gesetzt. Vorbereitung,
  BPO-/BPC-Auflösung, Effizienzanwendung, Kalkulation und Speicherung werden
  getrennt angezeigt. Weitere Starts sind bis zum Ende blockiert; Abbrechen
  bleibt ausdrücklich verfügbar;
- die komplette Planner-Vorbereitung als interaktive Sitzung gekennzeichnet,
  damit automatische Main-Hub- und Public-Contracts-Aktualisierungen nicht mit
  der Berechnung konkurrieren. Die abschließende Kalkulation verwendet den
  bereits passend vorbereiteten Eingabegraphen erneut;
- vorhandene passende öffentliche Item-Exchange-Einzelangebote bei
  unvollständigem Index als ausdrücklich vorläufige Referenz zugelassen. Diese
  Referenz behauptet kein universumsweites Minimum. Ohne beobachtetes Angebot
  bleibt der Vertragserlös unverfügbar; 0 ISK wird weiterhin nicht erfunden;
- die Vorläufigkeit in kompakter und aufgeklappter Verkaufskarte sichtbar
  gemacht. Marktsteuer und Brokergebühr bleiben beim Vertragshandel 0; eine
  unbekannte persönliche Vertragsgebühr bleibt weiterhin ein eigener
  ausstehender Wert;
- die gemeinsame Offenlegungssteuerung bis an die volle angebotene Breite und
  bei geschlossenen Verkaufskarten an die gesamte adaptive Kartenhöhe
  ausgedehnt. Die verbliebenen nativen Offenlegungen in Market-Chancen und
  Warehouse wurden migriert; sichtbare EVE-Namens-Kopieraktionen bleiben
  getrennt;
- deutsche und englische Texte, `dokumentation.md` sowie die Acceptance-Matrix
  an das aktuelle Verhalten angepasst.

Prüfung: 35 fokussierte Industry-Tests einschließlich des neuen
Teilindex-Vertragsfalls, 11 Runtime-Status-Tests und 6
Planner-Query-Effizienztests bestehen. Der vollständige isolierte SwiftPM-Lauf
baut Core und App und besteht mit 402 Swift-Testing-Tests in 26 Suiten plus 11
App-XCTest-Fällen, insgesamt 413 Tests; ein opt-in Test mit einem extern
vorbereiteten realen SDE-Paket bleibt erwartungsgemäß übersprungen. Das
verschachtelte EVEStaticDataKit besteht mit 8 Tests, davon derselbe opt-in
Real-SDE-Test übersprungen. Der unsignierte native Xcode-Debug-Build ist
erfolgreich. Striktes Swift-Formatting, beide Lokalisierungskataloge,
Dublettenprüfung, vollständige Entfernung nativer `DisclosureGroup`-Aufrufe im
App-Target und `git diff --check` bestehen.

Offen: Der betroffene große Plan muss im laufenden aktuellen Build einmal mit
einem einzelnen Klick, Abbruch, Tastatur und VoiceOver geprüft werden. Während
einer echten laufenden Public-Contracts-Aktualisierung ist ein angezeigtes
vorläufiges Angebot mit dem Ingame-Vertrag und nach Abschluss erneut zu
vergleichen. Layout, wahrgenommene Dauer, CPU/RSS und Owner-Abnahme sind durch
die automatischen Prüfungen nicht belegt.

## 16. August 2026 – Main-Hub-Übergabe ersetzt oder erweitert den Planner

Ziel: Eine neue Main-Hub-Chance auch dann berechenbar machen, wenn der Planner
einen alten, möglicherweise ungültigen Entwurf, ein berechnetes Ergebnis oder
alte BPO-/BPC-Auswahlen wiederhergestellt hat.

Diagnose: Die Übergabe hängte ihre gültige neue Eingabezeile bisher immer an
den vorhandenen Planner-Text an. Eine unvollständige alte Zeile blieb dadurch
ein Eingabefehler für den gesamten Entwurf und deaktivierte **Berechnen**. Für
ein vorhandenes Ergebnis existierte außerdem keine ausdrückliche
Ersetzen-Entscheidung.

Entwicklung:

- den gemischten Checkout vor der Änderung unter
  `/private/tmp/EVE-NEXUS-SIMPLE-before-planner-handoff-replacement-2026-08-16-145145.tar.gz`
  gesichert, gzip-geprüft und mit SHA-256
  `67654ec8dc9f14d613b8fd5621770d341b048cad3d468dc8804b3a9287f00b48`
  bestätigt;
- bei vorhandenem Entwurf oder Ergebnis eine sichtbare Vorschau mit drei
  ausdrücklichen Aktionen ergänzt: **Aktuelle Berechnung ersetzen**, **Zum
  aktuellen Entwurf hinzufügen** und **Aktuelle Berechnung behalten**;
- beim Ersetzen alte sitzungsgebundene Produktionsbaum-, BPO-/BPC-Quellen-,
  ME-/TE- und Make-or-Buy-Auswahlen entfernt. Der neue Entwurf enthält genau die
  übergebene Zeile und ist wieder parsebar;
- den bisher aktiven Plan bei dieser Ersatzberechnung vorläufig aus dem
  Reservierungseingang ausgeschlossen. Er wird in der lokalen Speicherung erst
  nach einer erfolgreichen neuen Berechnung deaktiviert; ein fehlgeschlagener
  Versuch löscht weder seine gespeicherte Historie noch Ingame-Daten;
- den allgemeinen Planner-Produktpicker unverändert gelassen: Er fügt weiterhin
  bewusst eine weitere Zeile an und ersetzt keinen Entwurf;
- deutsche und englische Texte sowie Handoff- und Abnahmedokumentation
  aktualisiert.

Prüfung: Der fokussierte App-Test belegt die Ersetzen-Entscheidung aus einem
ungültigen wiederhergestellten Entwurf, die danach gültige einzelne neue Zeile,
die konfliktfreie Direktübernahme in einen leeren Planner und das weiterhin
verfügbare Anhängen. Der vollständige isolierte SwiftPM-Lauf baut Core und App
und besteht mit 399 Swift-Testing-Tests in 26 Suiten plus elf
App-XCTest-Fällen, insgesamt 410 Tests. Striktes Swift-Formatting und beide
Lokalisierungskataloge bestehen. Ein neuer nativer Xcode-Nachweis wurde nicht
als bestanden ausgeführt.

Offen: Die Auswahlkarte und anschließend **Berechnen** müssen mit dem
betroffenen befüllten Planner in der laufenden App visuell, per Tastatur und
VoiceOver sowie ausdrücklich durch den Owner abgenommen werden.

## 16. August 2026 – Planner-Absturz bei wiederholtem Blueprint-Typ

Ziel: Den reproduzierten Planner-Absturz nach einer Berechnung mit leerer
erster Eingabezeile beseitigen, ohne rekursive Blueprint-Bedarfe oder konkrete
BPC-Jobs zusammenzuziehen.

Diagnose: Der Xcode-Stack und die Konsole endeten übereinstimmend mit
`Swift/NativeDictionary.swift:792: Fatal error: Duplicate values for key:
'46178'` in `BlueprintSupplyPlanner.plans`. Der Produktionsbaum darf dieselbe
bereits typweit aggregierte Blueprint-Bewertung an mehreren rekursiven Knoten
tragen. Die Versorgungsschicht konstruierte daraus fälschlich ein Wörterbuch,
das eindeutige Blueprint-Type-IDs voraussetzte. Meldungen zu
`DetachedSignatures`, WAL-Checkpoint, fehlendem SF Symbol, TCP und ViewBridge
waren nicht die Absturzursache.

Entwicklung:

- den gemischten Checkout vor der Änderung unter
  `/private/tmp/EVE-NEXUS-SIMPLE-before-duplicate-blueprint-crash-fix-2026-08-16-143446.tar.gz`
  gesichert, gzip-geprüft und mit SHA-256
  `339a140febf5c6559bfbab9339bd77873b7f08e83c8dbeb8188aaed03bf2f6a1`
  bestätigt;
- Blueprint-Bewertungen im Supply Planner nach Blueprint-Type-ID gruppiert.
  Wiederholte Projektionen verwenden dadurch einen gemeinsamen typweiten
  Quellnachweis, während benötigte Runs weiterhin über alle produzierten
  Knoten summiert und konkrete BPCs weiterhin als getrennte Jobs reserviert
  werden;
- auch eine versehentlich doppelte bevorzugte Quellenreferenz wird stabil nur
  einmal eingeordnet und kann keinen gleichartigen Dictionary-Absturz mehr
  auslösen;
- den vorhandenen BPC-Jobtest um eine absichtlich doppelte Bewertung erweitert
  und einen eigenen Parserfall für eine leere erste Eingabezeile ergänzt.

Prüfung: Beide fokussierten Regressionen bestehen. Der vollständige isolierte
SwiftPM-Lauf baut Core und App und besteht mit 399 Swift-Testing-Tests in 26
Suiten plus zehn App-XCTest-Fällen, insgesamt 409 Tests. Striktes Formatting
der geänderten Swift-Dateien besteht. Der erste fokussierte Versuch erreichte
wegen `sandbox_apply: Operation not permitted` nicht die Kompilierung; der
identische erlaubte Lauf mit isolierten Cache-/Buildpfaden bestand. Ein nativer
Xcode-Lauf wurde für diesen kleinen Core-Fix nicht erneut als Erfolg belegt.

Offen: Die konkrete befüllte Planner-Eingabe mit leerer erster Zeile und dem
betroffenen Produktionsbaum muss nach einem App-Neustart noch vom Owner
ausgeführt werden. Visuelle, Tastatur- und VoiceOver-Abnahme bleiben getrennt.

## 16. August 2026 – Stabile Chancenzeilen, T1-Standard und direkter Planner-Handoff

Ziel: Beim Ändern von Runs, ME oder TE die bearbeitete Main-Hub-Chancenzeile an
ihrer Position halten, Tech-I-Module mit der gewünschten Forschungsannahme
anzeigen und den wirkungslosen **Bauen**-Klick wieder direkt an den Planner
übergeben.

Entwicklung:

- den vollständigen gemischten Checkout vor der Änderung unter
  `/private/tmp/EVE-NEXUS-SIMPLE-before-main-hub-edit-fixes-2026-08-16-140127.tar.gz`
  gesichert, gzip-geprüft und mit SHA-256
  `394e122dff413a310b05d4a033e2777d920c7e34ee029db71b0d1f747f98cfc8`
  bestätigt;
- die nach jeder lokalen Runs-/ME-/TE-Projektion ausgeführte automatische
  Neusortierung entfernt. Die bereits dargestellte typisierte Sortierung bleibt
  während der Eingabe eingefroren; erst ein bewusster Spaltenkopfklick sortiert
  erneut anhand der dann sichtbaren Werte;
- einen zentral getesteten Chancenstandard ergänzt: Tech-I-Module verwenden
  ME 10/TE 20, ein im gespeicherten öffentlichen LP-Katalog belegter
  Blueprinttyp hat als Loyalty-Store-BPC mit ME 0/TE 0 Vorrang, Tech-II bleibt
  bei der Planungsannahme ME 3/TE 2. Andere Produkte behalten ihren belegten
  Ausgangswert;
- den veralteten Build-Button-Vertrag entfernt, der auf einen zuvor aus der
  kompakten Chancenansicht entfernten Produktionsbaum wartete. **Bauen** erzeugt
  nun mit einem Klick die normale Planner-Eingabe aus sichtbarer Ausgabemenge,
  Runs, ME und TE und wechselt zum Planner. Da in der kompakten Tabelle keine
  konkrete Blueprintquelle gewählt wird, wird kein fiktiver Supply-Plan
  erzeugt; die Quellenwahl bleibt beim Planner;
- deutsche und englische Hilfetexte sowie aktuelles Verhalten, Handoff-Vertrag
  und Abnahmematrix berichtigt.

Prüfung: Der erste vollständige Lauf wurde verworfen, weil sich
`MarketBrowserTests.swift` während des Compilierens im gemeinsam genutzten
Arbeitsstand änderte. Der anschließende stabile isolierte SwiftPM-Lauf baute
Core und App und bestand mit 398 Swift-Testing-Tests in 26 Suiten plus zehn
App-XCTest-Fällen, insgesamt 408 Tests. Darin bestehen der neue T1-/LP-Fall und
der direkte Planner-Handoff. Striktes Swift-Formatting, beide
Lokalisierungskataloge und `git diff --check` bestehen. Drei unsigned
Xcode-Debug-Versuche blieben bereits vor der normalen Build-Ausgabe ohne
Diagnose stehen und wurden beendet; sie gelten weder als bestanden noch als
Compilerfehler.

Offen: Sichtprüfung in der befüllten App mit einer sortierten Liste, mehreren
Runs-/ME-/TE-Änderungen, Occult XL, einem Tech-I-Modul und einem
Loyalty-Store-BPC; außerdem nativer Xcode-Nachweis, Tastatur, VoiceOver und
ausdrückliche Owner-Abnahme.

## 16. August 2026 – Konkrete Blueprintversorgung v2

Ziel: Die BPO/BPC-Behandlung in Planner und Market-Chancen gegen die aktuellen
CCP-Regeln korrigieren, ohne den umfangreichen gemischten Arbeitsstand oder
unvollständige ESI-/Contract-Evidenz zu verlieren.

Entwicklung:

- vor den Änderungen den vollständigen Checkout als geprüftes Archiv
  `/private/tmp/EVE-NEXUS-SIMPLE-before-bpo-bpc-implementation-2026-08-16-124032.tar.gz`
  außerhalb des Checkouts gesichert; SHA-256
  `62e822ffc5d7a3a1db43cf64380a3299577d1227e34cca3573338a939b10b881`;
- `BlueprintDemandID`, konkrete Quellenreferenzen, Run-Zuordnungen,
  Fertigungs-/Science-Jobs, Transfers, Reservierungen und
  `BlueprintSupplyPlan` eingeführt; Regelversion auf
  `2026.08-blueprint-supply-v2` angehoben;
- jede eigene oder vertragliche BPC als einzelne Instanz und einzelnen
  Fertigungsjob erhalten. Gleiche und gemischte Qualitäten dürfen gemeinsam
  den Bedarf decken, behalten aber getrennte Materialrundung und Rest-Runs;
- persönliche BPC-Runs aktiver Pläne nach Plan- und Item-ID reserviert. Drafts,
  Handoff und aktive Snapshots speichern konkrete Quellen, Jobs, Transfers und
  Reservierungen; alte Snapshots bleiben optional decodierbar;
- BPO-Verträge und tatsächliche Main-Hub-BPO-Sell-Orders getrennt. Ihr Preis
  bleibt Kapitalbedarf, während nur die gewählte Chargenumlage kostenwirksam
  ist; normale Marktorders werden nie als BPC interpretiert;
- Quellen außerhalb der Produktionsanlage erzeugen einen expliziten Transfer;
  unbekannte Transferendpunkte blockieren;
- Market-Chancen rechnen nach konkreter Quellenwahl den vollständigen Baum neu
  und übergeben denselben Supply-Plan an den Planner;
- die pauschale Tech-II-ME-4-Grenze entfernt. Faktische Provenienzwerte bleiben
  erhalten; manuelle Annahmen verwenden ME 0...10/TE 0...20;
- SDE-Katalogadapter v4 um Science-Skills und Decryptor-Dogmawerte ergänzt.
  Der gemeinsame Science-Kern bildet Kopien × Runs je Kopie, BPO-Forschung,
  drei Erfindungs-Skills, Ergebniswahl, Verbrauch je Versuch, Decryptorwerte,
  Erwartungskosten und den kleinsten 95%-Binomialplan ab. Ein Process Decryptor
  erreicht aus ME 2 den gültigen Wert ME 5; Tech-III-Reverse-Engineering wird
  abgewiesen;
- Copying, Forschung und Erfindung im Planner weiterhin sichtbar, aber bis zur
  vollständigen Anlagen-/Kosten- und Persistenzoberfläche gesperrt. Die
  ausdrücklich manuelle externe BPC bleibt der Übergang, damit keine
  unvollständige Science-Rechnung als faktisch erscheint;
- Besitzer- und Ortsnamen im Blueprintbereich auf die gemeinsame kopierbare
  EVE-Namenskomponente vereinheitlicht.

Prüfung: Die fokussierten Blueprint-, Planner-, Market- und SQLite-SDE-Suiten
bestehen mit 109 Tests; der zusätzliche gezielte Transferfall besteht. Der
vollständige isolierte SwiftPM-Lauf baut Core und App und besteht mit 397
Swift-Testing-Tests in 26 Suiten plus zehn App-XCTest-Fällen, insgesamt 407
Tests. Das verschachtelte EVEStaticDataKit entdeckt acht Tests und besteht mit
den sieben deterministischen Fällen; der ausdrücklich optionale Real-SDE-Test
wird ohne bereitgestellten Paketpfad erwartungsgemäß übersprungen. Der unsigned
native Xcode-Debug-Build endet mit `BUILD SUCCEEDED`. Striktes Swift-Formatting,
beide Lokalisierungskataloge und die Diff-Whitespace-Prüfung bestehen.

Offen: Ein befüllter Livevergleich mit EVE für zwei gleiche und gemischte BPCs,
Contract-BPC, Markt-/Contract-BPO, Copying und T2-Erfindung; Science-UI-
Aktivierung, Corporation-Reservierung, visuelle/Tastatur-/VoiceOver- und
Owner-Abnahme.

## 16. August 2026 – ME/TE und gruppierte eigene Baupläne im Planner

Ziel: Die BPO/BPC-Bedienung des etablierten Planners einklappbar und nach
fachlichen Gruppen steuerbar machen, konkrete eigene Bauplanqualitäten am
Produktionsort verwenden und die widersprüchlichen Prospect-Werte zwischen
Main-Hub-Chancen und Planner nachvollziehbar korrigieren.

Entwicklung:

- den vollständigen gemischten Checkout vor dieser Änderung unter
  `/private/tmp/EVE-NEXUS-SIMPLE-Backup-2026-08-16_11-40-27_CEST.tar.gz`
  gesichert; das gzip-geprüfte Archiv enthält 12.544 Einträge, ist
  347.147.255 Byte groß und hat SHA-256
  `fbbb2f53a501e82ea605c31cfdf052798aa4c2c0f2e448bedfc71685af0e98c7`;
- die gesamte BPO/BPC-Fläche sowie ihre Reaktions-, Komponenten- und übrigen
  SDE-Kategoriegruppen einklappbar gemacht. Eine Gruppenquelle wird nur auf
  kompatible Bauschritte angewendet und weist unveränderte Schritte sichtbar
  aus; jede Zeile bleibt einzeln einstellbar;
- eigene BPOs und BPCs am exakten Produktionsort nach BPO/BPC, ME und TE
  gruppiert. Eine BPC-Qualität muss die benötigten Runs allein beziehungsweise
  gemeinsam mit weiteren BPCs gleicher Qualität abdecken; verschiedene
  Qualitäten werden nicht zu einem erfundenen gemeinsamen Wert vermischt.
  Besitzer, Quellenstatus, Anzahl und Runs bleiben sichtbar. Die gewählte
  Qualität übernimmt ME/TE schreibgeschützt in Vorprüfung und Endrechnung;
- für manuelle, Copy-, Invention- und sonstige Quellen ME/TE je Zeile ergänzt,
  das SDE-Techlevel durch den Produktionsgraphen geführt und Tech-II-ME auf 0
  bis 4 begrenzt. Reaktionen bleiben als nicht erforschbare Formeln ohne ME/TE;
- Main-Hub-Chancen um sortierbare Runs-, ME- und TE-Spalten ergänzt. Tech II
  startet als editierbare Planungsannahme mit 3/2. Ein neuer Scan speichert die
  SDE-Grundmengen und Anlagenmultiplikatoren für exakte EVE-Rundung; ältere
  Scans warnen bei einer ME-Änderung ausdrücklich vor der Näherung;
- **Bauen** übergibt Produkt, Runs, tatsächliche Ausgabemenge, ME und TE an den
  Planner. Der Hinweis erklärt, dass ein direkter gespeicherter Chancen-Scan
  und ein rekursiver Planner nur mit gleicher Charge, Quelle, Blueprintkosten,
  Markttiefe und Route unmittelbar vergleichbar sind;
- den falschen Nulltransport korrigiert: Ein mit Jita übereinstimmender
  Handelskontext darf den ausdrücklich abweichenden Produktionsort UALX-3
  nicht mehr als Main-Hub-Produktion behandeln. Beim anschließenden
  Regressionstest wurde zusätzlich eine Gleitkomma-Aufrundung beseitigt, die
  bei unveränderter TE aus exakt fünf Sekunden sechs machen konnte;
- deutsche und englische UI-Texte sowie Architektur-, Handoff-, aktuelle
  Funktions- und Abnahmedokumentation fortgeschrieben.

Diagnose der gelieferten Prospect-Bilder: Der gespeicherte Chancenwert nutzte
einen Run mit ME/TE 0/0 und ergab +3.949.795 ISK. Der aktive Planner nutzte zehn
Runs mit 3/2 und ergab -18.014.120 ISK einschließlich rekursiver
Zwischenprodukt-/Quellenbehandlung und Transport. Zusätzlich entfernte der
oben korrigierte Ortsvergleich im Chancenwert fälschlich den Transport. Die
beiden alten Screenshots waren daher weder dieselbe Charge noch dieselbe
Rechenbasis; die Übergabe hält diese Annahmen nun zusammen und benennt die
verbleibende Vergleichsgrenze.

Prüfung: Der vollständige isolierte SwiftPM-Lauf bestand 391
Swift-Testing-Tests in 26 Suites sowie zehn App-XCTest-Fälle, insgesamt 401
Tests. Der native unsignierte Xcode-Debug-Build endete mit `BUILD SUCCEEDED`;
die native Xcode-Testaktion bestand 370 Tests in 23 Suites mit
`TEST SUCCEEDED`. Der ausdrücklich opt-in-abhängige Real-SDE-Test wurde
planmäßig übersprungen. Striktes Swift-Format, beide Lokalisierungsdateien,
schlüsselweise Dublettenprüfung und `git diff --check` bestanden.

Offen: Es wurde keine Live-ESI- oder aktuelle Marktanfrage ausgeführt und die
befüllte App nicht gestartet. Der visuelle Vergleich nach einem neuen
Main-Hub-Scan, konkrete Besitzer-/BPC-Runs gegen EVE, Tastatur/VoiceOver,
laufende Planner-Latenz und RSS, Signierung/Notarisierung sowie ausdrückliche
Owner-Abnahme stehen noch aus.

## 16. August 2026 – Market-Chancen an Planner übergeben und BPO/BPC dort bündeln

Ziel: Market Opportunities wieder auf Kandidatensuche und Rangfolge begrenzen,
den früheren Lager-/Main-Hub-/Einkaufslisten-/Kosten-Arbeitsbereich entfernen
und jede konkrete Bauentscheidung einschließlich BPO/BPC-Behandlung im
etablierten Planner ausführen.

Entwicklung:

- den vollständigen gemischten Checkout einschließlich `.git`, nicht
  eingecheckter und unbeobachteter Dateien vor der Änderung unter
  `/private/tmp/EVE-NEXUS-SIMPLE-Backup-2026-08-16_10-49-56_CEST.tar.gz`
  gesichert; das geprüfte Archiv enthält 12.514 Einträge, ist 346.532.805 Byte
  groß und hat SHA-256
  `9dafeec070a1949ddbef93b3c01028aaeb91a57583e9c0e2c04d5f77e52c7cda`;
- den unteren Market-Opportunities-Arbeitsbereich mit Lager, Main-Hub-Tiefe,
  Einkaufsliste, Kostendetails und inline Produktionsbaum aus dem sichtbaren
  Ablauf entfernt; die sortierbare Kandidatenliste nutzt den frei gewordenen
  Platz;
- **Bauen** übergibt Produkt, tatsächliche Ausgabemenge sowie ME/TE an den
  etablierten Planner und hängt dafür eine normale, erneut parsebare
  Planner-Eingabezeile an;
- im Planner eine eigene BPO/BPC-Fläche ergänzt. Sie übernimmt exakte
  Produktionsorte, Besitzer, Runs, Frische-/Teilevidenz, andere Standorte,
  eigene BPOs/BPCs, Copy/Invention/LP-Quellen und eindeutig zurechenbare
  Main-Hub-BPC-Verträge aus dem bisherigen Produktionsbaumvertrag;
- BPC-Vertragspreise werden vollständig zugerechnet, während eigene oder
  gekaufte BPOs weiterhin eine ausdrückliche Umlage verlangen. Eine manuelle
  BPO/BPC-Angabe der obersten Planner-Zeile bleibt maßgeblich; automatische
  Kosten einer schließlich gekauften statt gebauten Zwischenstufe werden nicht
  belastet. Fehlende oder unvollständige Blueprintkosten bleiben unverfügbar
  und werden nicht als null erfunden;
- deutsche und englische Oberflächentexte, Handoff-Vertrag, aktuelle
  Dokumentation und Abnahmematrix an den neuen alleinigen Planner-Ablauf
  angepasst.

Ergebnis: Market Opportunities analysiert und sortiert Chancen; die konkrete
Produktion wird ohne paralleles Untermenü im Planner fortgesetzt. Der Planner
zeigt und bewertet dort die für jeden tatsächlich gebauten Knoten belegbare
BPO/BPC-Quelle.

Prüfung: Die fokussierte Industry-Planner-Suite bestand 31 Tests. Die
vollständige isolierte SwiftPM-Aktion bestand 389 Swift-Testing-Tests in 26
Suites sowie zehn XCTest-Fälle, 399 Tests insgesamt. Der native, unsignierte
Xcode-Debug-Build endete mit `BUILD SUCCEEDED`; die native Xcode-Testaktion
bestand 368 Tests in 23 Suites mit `TEST SUCCEEDED`, während der ausdrücklich
opt-in-abhängige Real-SDE-Test planmäßig übersprungen wurde. Striktes
Swift-Format, beide Lokalisierungsdateien, schlüsselweise Dublettenprüfung und
`git diff --check` bestanden.

Offen: Keine Live-ESI- oder aktuelle Marktanfrage wurde ausgeführt. Visuelle
Prüfung im befüllten deutschen und englischen App-Fenster, Tastatur/VoiceOver,
laufende Planner-Latenz und RSS, Signierung/Notarisierung sowie ausdrückliche
Owner-Abnahme stehen noch aus.

## 16. August 2026 – Vertragsgebühr aus persönlicher ESI-Historie nachweisen

Ziel: Die öffentliche Vertragsgebühr ohne erfundene historische Formel aus
eigenen abgeschlossenen Verträgen ableiten und für den Planner kontrolliert
nutzbar machen.

Entwicklung:

- den vollständigen gemischten Checkout einschließlich `.git`, nicht
  eingecheckter und unbeobachteter Dateien vor der Änderung unter
  `/private/tmp/EVE-NEXUS-SIMPLE-backup-2026-08-16T09-42-59.tar.gz` gesichert;
  das Archiv wurde erfolgreich gelesen, Größe 330 MB, SHA-256
  `7fc8b72dbfcbf0e8f28541813caaa98ae603a6df0a46abf1b742b0bb9d026e9c`;
- persönliche öffentliche Item-Exchange-Verträge und Wallet-Journal mit den
  beiden erforderlichen ESI-Scopes synchronisiert und strikt über
  `contract_id`, Händler und exakten Ort verbunden;
- nur Brokergebühr und Vertragsverkaufssteuer als nicht erstattbare Kosten
  zusammengeführt; Kaution und Rückzahlung bleiben getrennt, untrennbare
  Sammelbuchungen ausdrücklich unvollständig;
- den neuesten vollständigen Nachweis samt Quelle im Marktprofil gespeichert,
  ohne ihn automatisch zu aktivieren. Erst die sichtbare Bestätigung übernimmt
  den beobachteten Satz; Händler- oder Ortswechsel löscht den gebundenen
  Nachweis;
- manuelle Eingabe als Fallback beibehalten und fehlende, verbotene,
  unvollständige oder nicht passende ESI-Daten weiterhin nicht als null
  behandelt; deutsche und englische Oberflächentexte sowie die aktuelle
  Dokumentation ergänzt.

Ergebnis: Der Planner kann eine nachweislich beobachtete persönliche
Vertragsgebühr verwenden, ohne sie als aktuelle ESI-Preisvorschau auszugeben.
Ohne ausdrückliche Bestätigung bleibt die vorhandene Planung unverändert.

Prüfung: Die fünf fokussierten Swift-Testing-Tests für Scope-Prüfung,
Journalzuordnung, Kautionsausschluss, untrennbare Buchungen, Persistenz und
Bestätigung bestanden. Die vollständige isolierte SwiftPM-Aktion baute Core und
App und bestand 387 Swift-Testing-Tests in 26 Suites sowie neun XCTest-Fälle.
Der native, unsignierte Xcode-Test bestand 366 Tests in 23 Suites mit
`TEST SUCCEEDED`. Striktes Swift-Format, beide Lokalisierungsdateien und
`git diff --check` bestanden. Es wurden keine persönlichen Live-ESI-Daten
abgerufen.

Offen: Ein Live-Abgleich mit einem echten abgeschlossenen Vertrag, visuelle
Prüfung, Tastatur/VoiceOver und ausdrückliche Owner-Abnahme stehen noch aus.

## 16. August 2026 – Ark-Sprungrouten, Refining-Erklärung und Planner-Offenlegungen korrigiert

Ziel: Die unerwartet nicht verfügbaren Koalitions-Hub-Szenarien eines gebauten
Jump Freighters erklären und korrigieren, die tatsächlich enthaltene
Main-Hub-Eingangslogistik sichtbar einordnen und die langen Refining- und
Historienbereiche kompakt bedienbar machen.

Diagnose und Entwicklung:

- vor der Änderung die betroffenen Planner-, Refining-, UI-, Test- und
  Dokumentationsdateien außerhalb des Checkouts unter
  `/Users/svenstolze/Documents/EVE NEXUS SIMPLE Backups/2026-08-16-Planner-Routen-Refining-vor-Korrektur.tar.gz`
  gesichert;
- den aktiven lokalen Ark-Plan ausschließlich lesend geprüft. Seine
  Main-Hub-zu-Home-Hub-Fracht war nicht verschwunden: 54 Frachtzeilen mit
  225.308,41 m³ werden nach der Erzsubstitution in einem Vertrag für
  203.000.000 ISK befördert und sind in den bekannten Gesamtkosten von
  6.084.445.401,38 ISK enthalten;
- als Ursache der Koalitions-Hub-Sperre das gespeicherte vollständige
  Sprungprofil `UALX-3 → B9E-H6 → MN-Q26 → C-J6MT` gefunden. Die bisherige
  Auswertung setzte Start und Ziel zusätzlich davor beziehungsweise dahinter
  und erzeugte dadurch zwei künstliche Nullsprünge. Festprofile akzeptieren
  nun wahlweise nur Zwischenpunkte oder eine vollständige Route; passende
  Endpunkte werden vor der Paarbildung genau einmal normalisiert;
- für einen produzierten Jump Freighter die Eigenschaft `Jump Freighters`
  zusätzlich zu `Jump Drive Calibration` und `Jump Fuel Conservation` in den
  hull-spezifischen Selbstsprung übernommen. Andere Capitals verwenden
  weiterhin nur die für sie zutreffenden allgemeinen Sprungfertigkeiten;
- die angezeigten 76,33769 % für die aktuell gespeicherte Tatara-Konfiguration
  reproduziert: 50 % Standup Reprocessing Facility I, 5,5 % Tatara-Bonus,
  Skillfaktoren 1,15 × 1,10 × 1,10, geplantes RX-804 mit 1,04 und kein
  passendes Reprocessing-Rig. Mit 53 % Rig-Basis und dem
  Nullsicherheitsmultiplikator 1,12 aus dem aktuellen SDE-Wert des
  `Standup L-Set Reprocessing Monitor II` ergeben dieselben Eingaben
  90,628106 %. Die Anlage nennt nun die tatsächlich verwendete Yield-Quelle
  und warnt gezielt, wenn das passende Rig nicht hinterlegt ist; ein nicht
  bestätigtes Rig wird weiterhin niemals stillschweigend angenommen;
- sowohl die Refining-Auswahl für komprimierte Erze als auch „Letzte fünf
  Produktionen“ in dauerhaft gespeicherte, standardmäßig geschlossene
  Offenlegungsbereiche umgewandelt. Zusammenfassungen bleiben im
  geschlossenen Zustand sichtbar.

Prüfung:

- 67 fokussierte Jump-/Production-Basis-Tests bestehen, darunter vollständige
  Festprofile mit Endpunkten, Jump-Freighter-Skillübergabe sowie
  Service-gegen-Rig-Yield;
- der vollständige isolierte SwiftPM-Lauf baut Core und App und besteht 381
  Swift-Testing-Tests in 26 Suites sowie 9 XCTest-Fälle. Der ausdrücklich
  zuschaltbare Test mit einem echten öffentlichen SDE-Paket bleibt ohne
  gesetzten Paketpfad übersprungen;
- der frische unsignierte native Xcode-Debug-Build endet mit
  `BUILD SUCCEEDED`; strikte Swift-Formatierung der betroffenen Dateien, beide
  Lokalisierungskataloge, doppelte Lokalisierungsschlüssel und
  `git diff --check` bestehen;
- das Sicherungsarchiv ist lesbar, enthält 19 Einträge, ist 499 KiB groß und
  hat SHA-256
  `da20fb33e2b87492ae3c8fd6cc2a2f0356d283a8811dcd7f98e985f694c3c3b6`.

Offen bleiben eine neue Berechnung im laufenden befüllten Programm, der echte
DOTLAN-/Markt-/ESI-Vergleich, die Bestätigung des tatsächlich montierten
Tatara-Rigs in EVE, Tastatur/VoiceOver, visuelle Prüfung und ausdrückliche
Owner-Abnahme.

## 16. August 2026 – Planner-Finanzübersicht und Verkaufsszenarien wieder aufklappbar

Ziel: Die nach der Verdichtung nur noch passiv dargestellten Verkaufsszenarien
wieder prüfbar machen und gemeinsame Produktionskosten in derselben kompakten,
aber aufklappbaren Form darstellen.

Entwicklung:

- vor dem Umbau die betroffenen Planner-, Lokalisierungs-, Test- und
  Dokumentationsdateien außerhalb des Checkouts unter
  `/Users/svenstolze/Documents/EVE NEXUS SIMPLE Backups/2026-08-15-Planner-Finanzansicht-vor-Umbau.tar.gz`
  gesichert;
- die bereits erhaltenen neun Offenlegungszustände wieder mit den kompakten
  Verkaufskarten verbunden. Die gesamte Kartenüberschrift ist jetzt eine
  Schaltfläche und öffnet Verkaufsort, Ausgangsroute, Szenariokosten, Erlös,
  Gebühren, Gewinn, Marge, ROI, Rechengleichungen und Quote-Eingaben;
- eine adaptive Finanzübersicht mit eigenen Karten für Materialbeschaffung,
  Lagerverbrauch, BPC/BPO, Installation, Eingangslogistik,
  Produktionszwischensumme und Kosten inklusive Lieferung ergänzt;
- BPC-/BPO-Zuordnungen und Logistikfracht bleiben in den jeweiligen
  Detailkarten vollständig prüfbar. Lagerverbrauch und Refining-Gebühr sind als
  bereits enthalten gekennzeichnet und werden nicht doppelt addiert;
- deutsche und englische Bedien- und Erklärungstexte sowie den UI-Handoff und
  Acceptance-Vertrag aktualisiert.

Prüfung:

- die neue App-Regression bestätigt neun getrennte Hub-/Verkaufsarten und
  unabhängig gespeicherte Offenlegungszustände der sieben Finanzkarten;
- der vollständige isolierte SwiftPM-Lauf baut Core, App und App-Tests und
  besteht 379 Swift-Testing-Tests in 26 Suites sowie 9 XCTest-Fälle, insgesamt
  388 Tests. Der ausdrücklich zuschaltbare Test mit einem echten öffentlichen
  SDE-Paket bleibt ohne gesetzten Paketpfad übersprungen;
- der frische unsignierte native Xcode-Debug-Build endet mit
  `BUILD SUCCEEDED`; strikte Swift-Formatierung, beide Lokalisierungskataloge,
  die Prüfung auf doppelte Lokalisierungsschlüssel und `git diff --check`
  bestehen;
- das vorab erstellte Sicherungsarchiv ist lesbar, enthält elf Einträge, ist
  325.918 Byte groß und hat SHA-256
  `309655a796f64b128811e2cd1cb35a2c9237452be230229f27430a852df79662`.

Offen bleiben die Sichtprüfung mit einem befüllten Plan bei schmalem und
breitem Fenster, Tastatur- und VoiceOver-Bedienung, Live-ESI-/Marktvergleich
und die ausdrückliche Owner-Abnahme.

## 15. August 2026 – Upwell-Reprocessing gegen Quelle und aktuelles SDE abgeglichen

Ziel: Die Refining-Kalkulation mit der verlinkten EVE-University-Darstellung
der CCP-Regeln abgleichen und die tatsächlich verwendeten aktuellen Werte
gegen das installierte öffentliche SDE verifizieren.

Entwicklung:

- vor der materiellen Änderung die betroffenen Dateien außerhalb des Checkouts
  unter
  `/Users/svenstolze/Documents/EVE NEXUS SIMPLE Backups/2026-08-15-Refining-vor-CCP-Abgleich.tar.gz`
  gesichert; das lesbare Archiv hat 212.884 Byte und SHA-256
  `2aa95864687e35ae662427d879c3bb0fc7b57501f3d40d62fd86c06abc43d785`;
- die Upwell-Formel aus der EVE-University-Seite ausgewertet, ihre dort selbst
  ausgewiesene veraltete Skillbeschreibung nicht als aktuelle Autorität
  übernommen und Struktur-, Service-, Rig- und Sicherheitswerte gegen den
  installierten öffentlichen CCP-SDE-Build 3466501 geprüft;
- den SDE-Strukturvertrag um den Reprocessing-Bonus aus Dogma-Attribut 2722
  ergänzt. Athanor verwendet damit 2 %, Tatara 5,5 %; ältere Profile bleiben
  kompatibel und erhalten für bekannte Strukturtypen den dokumentierten
  Fallback, ohne unbekannte Strukturen zu erfinden;
- die Anlagenbasis auf die SDE-Einheiten präzisiert: Das bessere Ergebnis aus
  50-%-Service und passendem Rig-Gesamtwert wird gewählt, der
  Sicherheitsraummultiplikator gilt nur mit diesem kompatiblen Rig und der
  Strukturbonus wird danach multiplikativ angewendet. Anschließend folgen
  Reprocessing, Reprocessing Efficiency, erzspezifisches Processing und das
  im Profil gewählte theoretische Implantat;
- SDE-Import und Anlagenanzeige um Eis-Ausbeute sowie die allgemeinen L-Set-
  und XL-Set-Reprocessing-Monitore erweitert. Diese Monitore liefern ihren
  SDE-Wert für Asteroiderz, Monderz und Eis; unpassende Größen bleiben
  wirkungslos;
- die Chargenwahl korrigiert: Der Planner sucht die kleinste ganze
  Chargenzahl, deren gemeinsam abgerundete Gesamtausgabe den Bedarf deckt,
  statt jede Charge vor der Hochrechnung einzeln abzurunden. Die Gebühr bleibt
  auf dem Adjusted-Price-Schätzwert aller tatsächlich erzeugten Mineralien;
- Regelversion, Bedienbeschreibung, Production-Basis-Vertrag, Handoff und
  Acceptance-Nachweis aktualisiert.

Ergebnis: Eine Tatara mit Reprocessing-Service und ohne Rig startet für
Asteroiderz, Monderz und Eis bei 52,75 % Anlagenbasis statt 50 %. Ein passender
T2-Rig in Lowsec verwendet `0,53 × 1,06 × 1,055`; Skills und ein ausgewähltes
RX-Implantat werden erst danach multipliziert. Der normale Planner verwendet
dieselbe korrigierte Anlagenbasis, Batchmenge, Gebühr und endgültige
Compressed-Ore-Fracht für Kosten, Einkaufsliste und Vertragsaufteilung.

Prüfung: 47 Production-Basis-Tests, der fokussierte vollständige
Compressed-Ore-Plannertest und elf SQLite-Katalogtests bestanden. Der
Opt-in-Test importierte den installierten öffentlichen SDE-Build 3466501 in
eine isolierte temporäre Datenbank und bestand ebenfalls. Der vollständige
isolierte SwiftPM-Lauf baute Core und App und bestand 379 Swift-Testing-Tests
in 26 Suites sowie acht XCTest-Fälle, insgesamt 387 Tests. Der native
unsignierte Xcode-Debug-Build endete mit `BUILD SUCCEEDED`; striktes
Swift-Format bestand.

Offen: Es wurden keine privaten ESI-Daten oder produktiven App-Daten verändert.
Der Vergleich mit der konkreten in EVE gefitteten Tatara, realen Skills,
ausgewähltem Klonimplantat, angezeigter Gebühr, Main-Hub-Markttiefe und dem
resultierenden Kuriervertrag sowie visuelle Prüfung, Tastatur, VoiceOver und
ausdrückliche Owner-Abnahme bleiben getrennt offen.

## 15. August 2026 – Planner-Logistik geprüft und Ergebnis verdichtet

Ziel: Die nach dem Umbau gemeldete Main-Hub→Home-Hub-Logistik fachlich prüfen
und die wiederholten vollständigen Verkaufskarten auf die entscheidenden
Vergleichswerte reduzieren.

Entwicklung:

- den aktuellen aktiven Planner-Snapshot nur lesend kontrolliert: Die
  Compressed-Ore-Fracht enthält 217.079,39 m³, wird in genau einen Vertrag
  geteilt und kostet nach dem gespeicherten Tarif 196.000.000 ISK; dieser Wert
  ist bereits in der Produktionskostensumme und in den Verkaufsszenarien
  enthalten;
- die Produktionskosten pro Einheit, die aufklappbare Lieferung
  **Main Hub → Home Hub** mit Frachtpositionen und die Produktionskosten
  einschließlich Lieferung einmalig in die gemeinsame Kostenkarte verschoben;
- alle vorhandenen Strategien für Main Hub, Home Hub und Koalitions-Hub als
  kompakte Vorschaukarten mit absolutem Gewinn und ROI dargestellt; gemeinsame
  Kosten werden dort nicht mehr wiederholt, unbekannte oder vorläufige Werte
  bleiben ausdrücklich erkennbar;
- beim Öffnen der Logistikeinstellungen wird nun die gespeicherte Production
  Basis mit derselben ID wie die aktive Runtime-Basis gewählt. Eine andere,
  lediglich zuletzt aktualisierte Basis kann nicht mehr versehentlich ihre
  Logistikwerte liefern;
- deutsche und englische UI-Texte sowie aktuelle Bedien- und
  Acceptance-Dokumentation angepasst.

Sicherung: Die zentrale Planner-Ansicht sowie die betroffenen Test-,
Lokalisierungs- und Dokumentationsdateien wurden vorher unter
`/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-planner-logistics-summary` mit
SHA-256-Nachweisen gesichert.

Prüfung: Der fokussierte Lauf aller 29 Industry-Planner-Tests bestand. Darin
sind die vollständige Hin-/Rückwegkostenrechnung und die Regression enthalten,
die drei direkte Mineralverträge bei wirtschaftlicher Erzsubstitution durch
genau einen Compressed-Ore-Vertrag ersetzt. Core und App einschließlich der
neuen Planner-Ansicht wurden dabei erfolgreich gebaut. Der vollständige
isolierte Lauf bestand zusätzlich acht XCTest- und 377 Swift-Testing-Tests in
26 Suites; ein ausdrücklich opt-in-gebundener Real-SDE-Test blieb planmäßig
übersprungen. Der frische unsignierte native Xcode-Debug-Build endete mit
`BUILD SUCCEEDED`. Strikte Swift-Formatprüfung, beide
Lokalisierungskataloge, Whitespace-Prüfung und der modulübergreifende
Dokumentations-Linkcheck bestanden ebenfalls.

Offen: Visuelle Prüfung mit dem befüllten Owner-Plan, Fenstergrößen, Tastatur,
VoiceOver sowie ausdrückliche Owner-Abnahme bleiben getrennte Schritte.

## 15. August 2026 – Planer 2 entfernt und Logistik in Einstellungen verschoben

Ziel: Den nicht bewährten experimentellen Planer vollständig zurücknehmen und
die Logistikpflege aus der Hauptnavigation in den bestehenden horizontalen
Bereich **Daten & Einstellungen** verschieben.

Entwicklung:

- die experimentelle View, ihren Navigationsfall, die nur dafür vorhandenen
  Intent-/Szenariotypen, den Runtime-Einstieg, Tests, Projektverweise und
  Lokalisierungen entfernt;
- die etablierte Planner-Ansicht und sämtliche gemeinsame Industrie-,
  Refining-, Kurier- und Sprunglogik unverändert beibehalten;
- **Logistik** als eigenen horizontalen Reiter zwischen
  **Industrieeinstellungen** und **Markteinstellungen** ergänzt und denselben
  Speichern-/Verwerfen-Schutz wie die übrigen Einstellungen beibehalten;
- aktuelle Architektur-, Handoff-, Bedien- und Acceptance-Dokumentation auf
  den neuen Navigationsstand gebracht; ältere Prüfnachweise des Experiments als
  historisch und superseded markiert.

Sicherung: Die entfernte experimentelle Datei und alle direkt betroffenen
Integrationsdateien wurden vor der Änderung unter
`/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-remove-planner2-move-logistics`
mit SHA-256-Nachweisen gesichert.

Prüfung: Elf fokussierte Runtime-/Navigationstests, 18 fokussierte
Sprunglogistiktests und sieben fokussierte Industrieregeltests bestanden. Der
vollständige SwiftPM-Lauf bestand acht XCTest- sowie 377 Swift-Testing-Tests in
26 Suites. Der native unsignierte Debug-Xcode-Build der App einschließlich der
in eine eigene Datei getrennten rekursiven Kalkulation war erfolgreich. Siehe
den aktuellen Nachweis in
[`Documentation/ACCEPTANCE.md`](Documentation/ACCEPTANCE.md).

Offen: Die visuelle Prüfung des horizontalen Logistikreiters in der laufenden,
befüllten App, Tastatur und VoiceOver sowie die ausdrückliche Owner-Abnahme
bleiben getrennte Freigabeschritte.

## 15. August 2026 – Refining-Implantate, korrekte Erzfracht und geführter Planner

Ziel: Die Refining-Ausbeute vollständig pro Charakter modellieren, die nach
einer Erzsubstitution tatsächlich benötigte Vertragsanzahl verwenden und einen
weniger überfordernden Planner-Versuch bereitstellen, ohne den etablierten Weg
zu ersetzen.

Entwicklung:

- pro Refining-Anlage und Charakter die ausdrückliche Auswahl **kein
  Implantat**, RX-801, RX-802 oder RX-804 ergänzt; automatische
  Charakterauswahl und Refining-Snapshot berücksichtigen den jeweiligen
  Ertragsbonus;
- Implantatauswahl direkt neben dem vorgesehenen Refiner als theoretische
  Planannahme gekennzeichnet; sie wird bewusst nicht aus dem aktuell aktiven
  EVE-Klon synchronisiert und kann vor dem späteren Klonwechsel gesetzt werden;
- alte Anlagenprofile ohne Implantatfeld kompatibel als **kein Implantat**
  beibehalten;
- die Main-Hub-Fracht nach der wirtschaftlichen Erzentscheidung neu
  zusammengesetzt: gedeckte direkte Mineralien werden zuerst entfernt,
  anschließend werden komprimiertes Erz und verbleibende Einkäufe gemeinsam
  zum Home Hub auf Verträge verteilt;
- das **Geführte Produktionslabor** in die drei Schritte Produkt,
  Einstellungen und Ergebnis gegliedert; erweiterte Filter und Ergebnisdetails
  standardmäßig eingeklappt und zunächst acht Kandidaten mit einer
  ausdrücklichen Vollansicht gezeigt;
- sichtbare Implantat-, Produkt-, Charakter- und Ortsnamen weiterhin über die
  gemeinsame EVE-Kopierinteraktion dargestellt; der etablierte Planner bleibt
  unverändert verfügbar.

Ergebnis: Die Refining-Entscheidung enthält Anlage, Skills und das gewählte
Implantat. Die Vertragsanzahl entsteht aus der endgültigen Fracht statt aus
vorher getrennten Mineral- und Refining-Teilstrecken. Der experimentelle Weg
führt durch die Entscheidung, bleibt aber sitzungsgebunden und schreibt keinen
zweiten Planbestand.

Prüfung: Der fokussierte Logistiktest belegt den Wechsel von drei direkten
Mineralverträgen zu genau einem Vertrag mit komprimiertem Erz sowie den
Rückfall auf drei Verträge bei einer unwirtschaftlichen Erzoption. Die
vollständige isolierte SwiftPM-Prüfung bestand 379 Swift-Testing-Tests in 26
Suites und acht XCTest-Fälle, insgesamt 387 Tests. Der frische unsignierte
native Xcode-Debug-Build endete mit `BUILD SUCCEEDED`.

Sicherung: Der vorherige vollständige Stand liegt unter
`/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-planner-speed.tar.gz`; der
unmittelbare gemischte Arbeitsstand wurde zusätzlich als geprüfter Patch und
separates Archiv der unversionierten Dateien unter `/private/tmp` gesichert.

Offen: Vergleich der Implantat- und Tatara-Ausbeute mit dem laufenden EVE-
Client, reale Main-Hub-Markttiefe und Kurierpreise, visuelle Prüfung sowie
Keyboard-, VoiceOver-, Performance- und Owner-Abnahme beider Planner-Wege.

## 5. August 2026 – Deutlicher Laufzeithinweis beim Contract-Erstimport

Ziel: Die praktisch beobachtete Belastung durch den Erstimport öffentlicher
Verträge vor und während des lang laufenden Vorgangs unmissverständlich machen.

Entwicklung:

- den bisherigen einklappbaren und zu optimistischen Zeithinweis durch einen
  dauerhaft sichtbaren, fett und rot gestalteten Warnkasten ersetzt;
- erwartete Laufzeit von zwei bis drei Tagen für alle zu Importbeginn noch
  bestehenden Verträge sowie Fortsetzung im Hintergrund und nach App-Neustart
  benannt;
- deutliche Verlangsamung und nur eingeschränkte Nutzbarkeit während des
  Erstimports sowie die fortlaufende Optimierung ausdrücklich dokumentiert;
- deutsche und englische Lokalisierung ergänzt.

Ergebnis: Der Warnhinweis bleibt sichtbar, solange Regions- oder
Vertragsdetail-Erstimport noch unvollständig sind. Er enthält keine Behauptung,
dass die Anwendung währenddessen normal schnell oder uneingeschränkt nutzbar
sei.

Prüfung: `swift format lint --strict` für die geänderte Swift-Datei und
`plutil -lint` für beide Lokalisierungskataloge bestanden. Der isolierte
SwiftPM-Lauf baute die vollständige App und bestand 260 Tests in 21 Suites. Der
erste Lauf erreichte wegen des bekannten nicht beschreibbaren globalen
Clang-Modulcaches noch keinen Build; die Wiederholung mit Cache- und
Scratch-Pfaden unter `/private/tmp` war erfolgreich.

Offen: Visuelle Prüfung in heller und dunkler Darstellung sowie Owner-Abnahme
des Warntextes in der laufenden App; weitere Laufzeit-, CPU-, Speicher- und
Bandbreitenoptimierung des Erstimports.

## 30. Juli 2026 – Projektvorbereitung und Sicherheitsrahmen

Ziel: Eine prüfbare Grundlage für die native EVE-Anwendung schaffen.

Entwicklung:

- erster Testplatzhalter im Repository;
- Sicherheits- und Robustheitsprüfung für lokale Daten, Tokens, Netzwerkgrenzen
  und Fehlerbehandlung;
- Trennung der Nachweise in Spezifikation, Implementierung, automatische Tests,
  Live-EVE-Prüfung und Owner-Abnahme.

Ergebnis: Der Sicherheitsrahmen und die später verwendete Acceptance-Struktur
waren definiert. Offene Punkte wie stabile Signierung, Notarisierung und
visuelle Abnahme blieben ausdrücklich getrennt.

Nachweis: Git-Commit `64f7202` und
[`Documentation/SECURITY_AUDIT_2026-07-30.md`](Documentation/SECURITY_AUDIT_2026-07-30.md).

## 31. Juli 2026 – Native Basis und modulare Datenwege

Ziel: Eine lauffähige Swift-6-/SwiftUI-Anwendung mit klaren EVE-Domänengrenzen
aufbauen.

Entwicklung:

- Swift Package mit `EVENexusCore`, App-Target und Live-Acceptance-Target;
- lokale native Architektur für SDE, Auth, ESI, Charaktere, Assets,
  Blueprints, Markt, Reaktionen und Industrie;
- EVE SSO mit PKCE und Refresh-Token-Speicherung im Schlüsselbund;
- paginierter ESI-Transport mit Cache-, Fehler- und Provenienzmodell;
- SDE-Download, Validierung, SQLite-Aktivierung und Abfrage über das lokale
  `EVEStaticDataKit`;
- erste Planungs-, Synchronisations- und UI-Abläufe.

Ergebnis: Die Anwendung konnte Domänendaten getrennt beziehen und für Planung
und Darstellung zusammensetzen. Fehlende oder verbotene Daten wurden als
Zustand modelliert und nicht als Nullwert ausgegeben.

Nachweis: Git-Commits `8e5dafc` und `bee9a6a`,
[`Documentation/ADR-001-local-native-modular.md`](Documentation/ADR-001-local-native-modular.md)
und [`Documentation/ARCHITECTURE.md`](Documentation/ARCHITECTURE.md).

## 1. August 2026 – Produktionsgrundlage, Persistenz und Bestände

Ziel: Die Industrieplanung von einer Eingabemaske zu einem nachvollziehbaren,
persistierten Arbeitsablauf erweitern.

Entwicklung:

- Produktionsbasis mit Anlagen, Systemindizes, Steuern, Zuschlägen und
  Logistikparametern;
- persistierter Planner-Entwurf und unveränderliche berechnete Pläne;
- Produktionsübersicht mit Kosten-, Mengen-, Verkaufs- und Profiterfassung;
- persönlicher Asset-Bestand, Warehouse-Projektion, Schutzbestände und
  Reservierungen;
- Blueprints mit BPO/BPC-, ME/TE- und Forschungswert-Semantik;
- belastbarere App-Datenpfade, Sicherung und Wiederherstellung.

Ergebnis: Planner, Warehouse und Produktionshistorie teilten einen
quellenbewussten Datenvertrag. Faktischer Bestand, geschützter Bestand und
planbare Verfügbarkeit blieben unterscheidbar.

Nachweis: Git-Commit `c50e005`,
[`Documentation/PRODUCTION_BASIS.md`](Documentation/PRODUCTION_BASIS.md) und
die datierten Einträge in der Acceptance-Matrix.

## 2. August 2026 – Marktrollen, Analysen und Corporation-Daten

Ziel: Markt- und Produktionsentscheidungen auf exakte Orte, vollständige Mengen
und explizite Berechtigungen stützen.

Entwicklung:

- Trennung von Main Hub, Home Hub und Coalition Hub;
- ortsgebundene Trader-, Steuer- und Brokergebühren-Nachweise;
- Mondmaterial-Kaufanalyse einschließlich vollständigem PNG-Tabellenexport;
- Main-Hub-Fertigungschancen und rekursiver Produktionsbaum;
- Corporation-Assets mit Director-/Scope-Prüfung, Divisionen und
  Deduplizierung je Corporation;
- vollständige Reaktionsanalyse mit Installation, Inbound-Logistik,
  Batch-Mengen und Make-or-Buy;
- öffentlicher Contract-Index mit resumierbarer Synchronisation, Teilstatus,
  Rate-Limit-Beachtung und sicherem Stopp.

Ergebnis: Markt- und Produktionsvergleiche verwendeten vollständige Mengen und
behielten unvollständige Markttiefe, fehlende Rollen und fehlende
Structure-Zugriffe als Blocker. Ein unbekannter Wert wurde nicht zu einer
scheinbar sicheren Null.

Prüfung: Deterministische Fachtests und native Builds sind in den Abschnitten
vom 2. August in
[`Documentation/ACCEPTANCE.md`](Documentation/ACCEPTANCE.md) protokolliert.

Offen: Live-Abgleich von Corporation-Hangars und privaten Structure-Märkten,
vollständiger Contract-Erstimport sowie visuelle und barrierearme Owner-Abnahme.

## 3. August 2026 – Gemeinsame EVE-Interaktion und breitere Marktoberfläche

Ziel: Wiederkehrende UI-Regeln appweit vereinheitlichen und die Analyseflächen
ausbauen.

Entwicklung:

- gemeinsame `EVEEntityText`-/`EVEEntityLabel`-Darstellung für direkt
  kopierbare EVE-Namen mit lokalisierter Rückmeldung;
- Schutz vor unbeabsichtigter Zeilenauswahl, Disclosure- oder
  Doppelklick-Auslösung beim Kopieren;
- sortierbare Tabellenköpfe mit typisierter Sortierung, stabiler Tie-Breaker-
  Regel und expliziter Anordnung fehlender Werte;
- regionsübergreifender Market Browser mit Käufer-/Verkäuferansichten,
  Standort- und Security-Auflösung sowie Teilquellenstatus;
- Dashboard-Struktur und verbesserte Navigation;
- technische Metadaten aus der Normalansicht entfernt, ohne ihre
  Datenherkunft oder Fehlerzustände zu verlieren.

Ergebnis: EVE-Namen und Datentabellen erhielten appweit konsistente
Interaktionsverträge. Markt- und Herkunftsdaten blieben trotz kompakterer UI
prüfbar.

Prüfung und offene Owner-Schritte:
[`Documentation/HANDOFFS.md`](Documentation/HANDOFFS.md), Abschnitte „Shared
EVE entity presentation“ und „Dashboard“, sowie die zugehörige
Acceptance-Matrix.

## 4. August 2026 – Dashboard, Jobs, Net Worth und Hintergrundarbeit

Ziel: Den laufenden Betrieb und die finanzielle Gesamtsicht transparenter und
ressourcenschonender machen.

Entwicklung:

- Dashboard-Gruppen für Industrie/Jobs, Finanzen und Markt/Chancen;
- Industry-Jobs mit gespeicherten Aktivitäts-, Status-, Zeit- und
  Anlageninformationen;
- Net-Worth-Historie mit persönlichen und zugänglichen Corporation-Anteilen,
  Orders, Contracts, Escrow und expliziten Preis- oder Rechte-Lücken;
- getrennte Main-/Home-Hub-Verkaufsszenarien einschließlich Hin- und
  Rücklogistik;
- explizites Opt-in, Zeitplanung, Fortschritt und Pause/Fortsetzung für
  automatische Markt- und Contract-Aktualisierungen;
- Speicher- und Request-Begrenzungen für große öffentliche Contract- und
  Marktdatenmengen.

Ergebnis: Hintergrundarbeit wurde sichtbar und steuerbar. Finanzwerte wurden
in Komponenten zerlegt; Blueprint Copies, unbewertete Typen, fehlende Rollen
und Teilimporte blieben vom bekannten Teilwert getrennt.

Prüfung: Datierte Dashboard-, Net-Worth- und Dual-Hub-Nachweise in
[`Documentation/ACCEPTANCE.md`](Documentation/ACCEPTANCE.md).

Offen: reale Mehrtageshistorie, Langzeit-CPU/RSS, aktuelle private ESI-Daten,
Tastatur/VoiceOver und finale Layout-Abnahme.

## 5. August 2026 – Kanonische Persistenz und Dokumentationspflege

Ziel: Bestehende Nutzerdaten bei unterschiedlichen Startwegen und
Schemaänderungen schützen und die Projektkenntnis zentral auffindbar machen.

Entwicklung:

- stabiler, von SwiftPM-/Xcode-Startnamen unabhängiger SwiftData-Pfad;
- explizite V1-zu-V2-Migration, Sicherung des Legacy-Stores und geschützte
  einmalige Zusammenführung neuerer Teildaten;
- stabiler `UserDefaults`-Bereich mit einmaliger Übernahme alter App-Werte;
- privater, in den Build integrierter CCP-Operator-Kontakt mit lokaler
  Entwicklungsüberschreibung statt normalem UI-Feld;
- zentrale deutschsprachige [`dokumentation.md`](dokumentation.md);
- dieses Entwicklungstagebuch;
- verbindliche Regel zur stetigen Dokumentationspflege in [`AGENTS.md`](AGENTS.md).

Ergebnis: Die Wiederherstellungs- und Migrationsgrenze ist dokumentiert, ohne
Keychain-Tokens mit SwiftData zu vermischen. Aktueller Betrieb, historische
Entwicklung und Prüfnachweise besitzen nun getrennte, verlinkte Einstiegspunkte.

Dokumentierter Prüfstand vor dieser Doku-Änderung: Eine geschützte Kopie und der
aktivierte kanonische Store bestanden die SQLite-Integritätsprüfung; SwiftPM
bestand 260 Tests und der unsigned native Xcode-Build war erfolgreich. Diese
Nachweise gelten für den in der Acceptance-Matrix bezeichneten Stand und nicht
automatisch für spätere lokale Änderungen.

Offen: Normalstart der bevölkerten App mit visueller Prüfung aller erwarteten
Charakter-, Markt-, SDE- und Einstellungsdaten; Signierung, Notarisierung und
Release-Abnahme.

## 5. August 2026 – Öffentliche Projekt-Kontaktadresse

Ziel: Den zuvor privaten CCP-Operator-Kontakt durch eine ausdrücklich zur
Veröffentlichung freigegebene Projektadresse ersetzen.

Entwicklung:

- eingebauten ESI-/SDE-User-Agent-Fallback auf `projekt-st@gmx.de` geändert;
- Architektur-, Betriebs- und Übergabedokumentation vom privaten auf den
  öffentlichen Kontaktvertrag aktualisiert;
- lokale Umgebungsüberschreibung und versteckten Legacy-Fallback unverändert
  beibehalten.

Ergebnis: Die Projektadresse darf im öffentlichen Repository und als
User-Agent-Kontakt sichtbar sein. Sie bleibt von SSO, Tokens und sonstigen
Anmeldeinformationen getrennt.

Prüfung: Der isolierte SwiftPM-Lauf baute die App einschließlich
`AppOperatorConfiguration.swift`; 58 fokussierte ESI-, Wallet- und
Dashboard-Tests in drei Suites bestanden. `git diff --check` und die Prüfung
auf verbliebene aktuelle Vorkommen der ersetzten Adresse ergänzen diesen
Nachweis.

Offen: Das Projektpostfach muss dauerhaft erreichbar und überwacht bleiben.

## 5. August 2026 – Swift-6.1-Kompatibilität der GitHub-CI

Ziel: Den fehlgeschlagenen öffentlichen GitHub-Actions-Check auf derselben
Swift-Werkzeugkette reproduzierbar kompilierbar machen, ohne Fachverhalten oder
Persistenzschema zu ändern.

Entwicklung:

- die CI-Diagnosen des Laufs `30987413552` gegen den lokal grünen Stand
  abgegrenzt: GitHub verwendete Swift 6.1.2, lokal lief Swift 6.3.3;
- gespeicherte statische SwiftData-Schemametadaten in berechnete statische
  Werte mit unveränderten V1-/V2-Kennungen und unveränderter Migrationsfolge
  überführt;
- vier für Swift 6.1 zu komplexe SwiftUI-Identitäts- und Triggerausdrücke in
  explizit typisierte Teilwerte zerlegt, ohne Felder, Reihenfolge oder Trenner
  zu verändern;
- nach dem dadurch erstmals vollständigen CI-Build die zwei verbleibenden
  Statusseiten-Tests abgegrenzt: Foundation unter Swift 6.1 verwarf den
  offiziellen ISO-8601-Zeitstempel mit Sekundenbruchteilen;
- den Statusseiten-Decoder auf eine explizite Strategie für Zeitstempel mit und
  ohne Sekundenbruchteile umgestellt und beide Formen durch Fixtures belegt;
- Architektur-, Betriebs- und Acceptance-Dokumentation um die öffentliche
  CI-Kompatibilitätsgrenze ergänzt.

Ergebnis: Die bekannten Fehler sind als Compiler-/SDK-Kompatibilitätsprobleme
behoben. Die Persistenz- und UI-Refaktorierungen führen weder eine neue
Migration noch neue UI- oder Domänenlogik ein; der Statusseiten-Decoder bildet
die beiden gültigen Zeitstempelformen jetzt unabhängig von der Toolchain ab.

Prüfung: `git diff --check` und striktes `swift-format` bestanden. Die
isolierten SwiftPM- und unsigned nativen Xcode-Läufe bauten die Anwendung und
bestanden auf dem korrigierten Stand jeweils 261 Tests in 21 Suites. Der erste
Ersatzlauf `30989387141` auf GitHub baute unter Swift 6.1.2 vollständig und
startete alle damals 260 Tests; nur die zwei anschließend behobenen
Zeitstempel-Decodierungen schlugen fehl. Der abschließende öffentliche Lauf
`30989905311`, Job `92253308844`, baute den korrigierten Stand und bestand alle
261 Tests.

Offen: Live-EVE-/ESI-Abgleich, visuelle und barrierearme Owner-Abnahme sowie
Signierung und Notarisierung bleiben von diesem CI-Nachweis getrennt.

## 5. August 2026 – Geführte Produktauswahl im Planer

Ziel: Produzierbare Items ohne manuelle Namens- und Mengenrechnung über eine
große Drei-Zeichen-Suche auswählen, Runs sowie ME/TE eingeben und als neue
Zeile am Ende der vorhandenen Planereingabe ergänzen.

Entwicklung:

- neuen aktiven-SDE-Suchvertrag für veröffentlichte, vollständig aufgelöste
  Manufacturing-Produkte samt Output je Run ergänzt;
- 680 × 480 Punkte großes Ergebnisfeld mit Start ab drei Zeichen,
  getrenntem Namenskopieren und Auswahlknopf umgesetzt;
- Runs, ME `0...10` und TE `0...20` als geführte Eingabe ergänzt und die
  Run-Zahl über den SDE-Output in den bestehenden `Product Want ME TE`-Vertrag
  überführt, ohne vorhandene Eingabezeilen zu ersetzen;
- deutsche und englische UI-Texte, Produktionsbasisvertrag, Handoff und
  Acceptance-Matrix aktualisiert.

Ergebnis: Ein ausgewähltes Manufacturing-Produkt kann mit exakter Run-Anzahl
als neue letzte Planerzeile ergänzt werden. Mehrfach-Outputs bleiben korrekt,
weil `Want = Runs × Output je Run` gilt. Die Auswahl ist bewusst SDE- und nicht
loginabhängig; ein unbekannter oder unvollständiger Blueprint wird nicht als
produzierbar angeboten.

Prüfung: Zehn fokussierte Production-Input-Tests und sechs fokussierte
SQLite-Katalogtests bestanden isoliert. Die vollständige isolierte
SwiftPM-Suite und der unsigned native Xcode-Testlauf bauten die App und
bestanden jeweils alle 264 Tests in 21 Suites. Lokalisierungs-, Link-, Format-
und Diff-Prüfungen bestanden ebenfalls und sind im Acceptance-Eintrag getrennt
festgehalten.

Offen: Visuelle Prüfung mit bevölkertem aktiven Katalog, schmalem Fenster,
deutscher und englischer Sprache sowie Tastatur und VoiceOver; keine
Live-ESI-Prüfung wird für diese statische Blueprintsuche beansprucht.

## 8. August 2026 – Crash- und Hintergrundlast-Diagnose

Ziel: Den gemeldeten Absturz sowie hohe CPU- und Speicherlast anhand realer
macOS-Diagnoseberichte abgrenzen und bestätigte wiederholte Hintergrundarbeit
reduzieren, ohne fehlende EVE-Daten als leer oder null umzudeuten.

Entwicklung:

- den einzigen vorhandenen App-Crashbericht vom 3. August ausgewertet: Der
  Prozess endete nach etwa 31 Sekunden mit `EXC_BREAKPOINT`/`SIGTRAP` in einem
  AppKit-/SwiftUI-Constraint-Update, während eine Accessibility-Aktion einen
  segmentierten Schalter auslöste; der vollständige sprachabhängige Detailbaum
  wird deshalb bei der Sprachwahl nicht mehr synchron über `.id(...)` ersetzt;
- drei macOS-CPU-Ressourcenberichte vom 3. und 4. August abgegrenzt. Sie weisen
  über 99 bis 177 Sekunden durchschnittlich 51 %, 91 % und 51 % CPU aus; die
  anwendungseigenen Samples zeigen wiederholtes Base64-/JSON-Decoding von
  Industry Jobs und Character Capabilities in mehreren Dashboard-Gettern;
- eine unveränderliche `DashboardIndustrySnapshot`-Projektion ergänzt. Sie
  dekodiert Jobs und Skills einmal je geänderter gespeicherter Eingabe außerhalb
  des Main-Actors, aggregiert Kapazität und Quellenvollständigkeit und wird bei
  fremden Runtime-Fortschrittsupdates wiederverwendet;
- automatische Contract- und Main-Hub-Tasks auf Utility-Priorität begrenzt,
  während ein manueller Contract-Start nutzerinitiiert bleibt;
- den globalen Runtime-Besitz von der Beobachtung getrennt: App-Szene und
  Navigationscontainer halten den Runtime-Zugriff, werden aber nicht mehr bei
  jeder fachlich unabhängigen `@Published`-Änderung neu ausgewertet;
- schnell aufeinanderfolgende Contract- und Main-Hub-Fortschrittsmeldungen mit
  einem deterministischen 500-ms-Publikationsfenster gebündelt. Start,
  Phasenwechsel und terminale Zustände umgehen die Bündelung; Netzwerk- und
  Importarbeit selbst bleiben unverändert;
- den etwa 27,7-MB-großen Main-Hub-Nachfrage-Ledger um eine kleine abgeleitete
  Startzusammenfassung ergänzt. Der Ledger bleibt autoritativ; eine fehlende
  oder unlesbare Zusammenfassung fällt sicher auf ihn zurück;
- den zeitnahen Jetsam-Bericht getrennt bewertet: Die App belegte dort etwa
  322 MiB resident und maximal etwa 414 MiB, wurde aber nicht als größter oder
  beendeter Prozess ausgewiesen; der größte Prozess war der Debugger
  `lldb-rpc-server`. Ein Speichermangel-Absturz der App ist damit nicht belegt.

Ergebnis: Der durch Systemberichte belegte Dashboard-Hotspot ist aus dem
normalen SwiftUI-Neuberechnungspfad entfernt, automatische Langläufer konkurrieren
mit geringerer Priorität um CPU-Zeit, Fortschrittsereignisse lösen höchstens
zwei UI-Aktualisierungen pro Sekunde aus, und spätere Starts können die kompakte
Nachfragezusammenfassung lesen. Der bekannte Accessibility-Layoutpfad ist
entschärft, aber noch nicht als live behoben abgenommen.

Prüfung: Der fokussierte isolierte SwiftPM-Lauf baute Core und App und bestand
5 Industry-Regeltests in einer Suite. Der neue Test belegt Jobprojektion,
partielle Quellenvollständigkeit und bekannte statt erfundener Kapazität. Die
vollständige isolierte SwiftPM-Suite und der unsigned native Xcode-Testlauf
bauten anschließend die App und bestanden nach der Interaktionslatenz-Ergänzung
jeweils 267 Tests in 22 Suites. Zwei deterministische Tests belegen das
500-ms-Fenster, sofortige Grenzzustände, Reset und einen rückwärts springenden
Testzeitgeber. `swift-format` wurde auf die geänderten Swift-Dateien angewendet;
`git diff --check` bestand. Ein zusätzlicher Testlauf mit macOS-`time -l`
bestand zwar alle Tests, dessen Wrapper endete aber wegen eines in der Sandbox
gesperrten `sysctl` mit Status 1 und lieferte deshalb keinen verwertbaren
Speichernachweis. Es wurden keine Live-ESI-Anfragen, kein Commit und kein Push
ausgeführt.

Offen: Wiederholter Sprachwechsel per Maus, Tastatur und VoiceOver;
mehrstündige laufende App mit
automatischem Public-Contract-Import und Main-Hub-Scan samt CPU-, RSS- und
Speicherdruckmessung. Der historische Bericht allein beweist weder einen
Speicherleck-Fix noch Owner-Abnahme.

## 8. August 2026 – Public-Contracts-CPU-Pfad

Ziel: Den gemeldeten Absturz bei 100 % CPU im Bereich **Public Contracts**
anhand des realen lokalen Datenvolumens eingrenzen und wiederholte SQLite- sowie
SwiftUI-Arbeit entfernen, ohne den fortsetzbaren Teilindex zu verändern.

Entwicklung:

- die lokale Produktionsdatenbank ausschließlich lesend geprüft: 114 Regionen,
  47.828 Contracts, 353.313 Contract-Items und 1.346 noch ausstehende
  Detail-Contracts; `PRAGMA quick_check` meldete `ok`;
- den Query-Plan der Namenssuche und Facets untersucht. Die bisherige
  `%Suchtext%`-Abfrage scannte alle Contract-Items; Kategorie und Gruppe bauten
  zusätzlich temporäre `GROUP BY`-, `COUNT(DISTINCT ...)`- und Sortierstrukturen
  über den vollständigen Itembestand auf;
- einen kleinen abgeleiteten `contract_item_types`-Index ergänzt. Eine Kopie der
  realen Daten enthielt 10.838 unterschiedliche Typen statt 353.313 Itemzeilen;
  die neue Namenssuche scannt diese Typmenge und verwendet anschließend den
  bestehenden indexierten Typ-Join. Bestehende Daten werden einmalig und
  transaktional aus einer konsistent gewählten Zeile pro Typ migriert. Auf der
  temporären Kopie dauerte Aufbau plus `quick_check` rund 0,71 Sekunden;
- die automatische vollständige Facet- und Ergebnisaktualisierung nach jeweils
  250 importierten Items entfernt. Facets werden je Runtime einmal sowie nach
  Importende aktualisiert; vorhandene Teilzustände und Ergebnisse bleiben
  währenddessen sichtbar;
- Contract-Fortschritt auf ein Zwei-Sekunden-Fenster begrenzt, wobei
  Phasenwechsel, Abbruch, Teilstatus, Ratenlimit, Fehler und Abschluss weiterhin
  sofort veröffentlicht werden;
- Such- und Facet-Tasks prüfen Cancellation vor und nach dem Actor-/SQLite-Pfad.
  Eine Runtime-Generation verhindert, dass eine ältere Suche nach einer neueren
  Eingabe Ergebnisse oder Fehler überschreibt.

Ergebnis: Der im realen Datenbestand bestätigte wiederholte Vollscan-Pfad ist
aus dem laufenden Import und aus der Namenssuche entfernt. Der ESI-Importer,
seine Seiten-/Ratenbegrenzungen, die lokale SQLite-WAL-Datenbank und alle
partiellen, fortsetzbaren oder fehlgeschlagenen Zustände bleiben erhalten.

Prüfung: 19 fokussierte Public-Contracts-Tests bestanden einschließlich
Legacy-Migration, Ark/Arkonor-Trennung, sicherem Stopp, Ratenlimit,
Teilfortsetzung und vollständiger Seitennutzung. Die vollständigen isolierten
SwiftPM- und unsigned nativen Xcode-Läufe bauten die App und bestanden jeweils
267 Tests in 22 Suites. Striktes Swift-Formatting und `git diff --check`
bestanden. Die reale Datenbank wurde nicht migriert oder beschrieben; Query- und
Migrationstests liefen auf einer temporären Kopie.

Offen: Die optimierte App muss mit der realen Datenbank gestartet werden, damit
die einmalige Typindex-Migration und ein längerer fortgesetzter Import unter
Activity Monitor oder Instruments als Owner-/Live-Nachweis gemessen werden.
Ohne neuen `.ips`- oder CPU-Ressourcenbericht ist der gemeldete Absturzpfad
diagnostisch plausibel und gezielt entschärft, aber noch nicht live reproduziert
oder als behoben abgenommen.

## 8. August 2026 – Planner-Laufzeit und Interaktionslatenz

Ziel: Den Planner deutlich flüssiger machen und seine CPU-Laufzeit reduzieren,
ohne Mengen-, ME/TE-, Markt-, Lager-, Gebühren-, Logistik-, Installations-,
Make-or-Buy- oder Rundungslogik inhaltlich zu verändern.

Entwicklung:

- den Marktquote-Pfad profiliert. Derselbe unveränderte Orderbestand wurde für
  Kauf, Lagerwert, vollständigen Ersatzwert, Make-or-Buy, Logistik sowie Main-
  und Home-Verkauf wiederholt gefiltert und sortiert;
- `PreparedMarketOrderBook` ergänzt. Es validiert und sortiert Kauf- und
  Verkaufsorders jedes Typs einmal je Standort-Snapshot und ruft danach
  weiterhin die gemeinsame `MarketPriceEngine`-Quoteformel auf;
- die lineare Suche durch sämtliche ESI-Systemindizes je Job und
  Make-or-Buy-Analyse durch einen einmaligen, die erste Fundstelle bewahrenden
  Index nach System und Aktivität ersetzt;
- Top-Level-Produktknoten einmal je Request indiziert, statt sie für Main- und
  Home-Verkauf wiederholt rückwärts im vollständigen Planknotenbestand zu
  suchen;
- einen abweichenden Home-Hub parallel zu Main-Hub, Adjusted Prices und
  Industry Systems gestartet. Ein identischer Main/Home-Ort verwendet weiter
  exakt denselben Snapshot und nun auch dieselbe vorbereitete Orderbuchsicht;
- Planner-Neuberechnungen auf Latest-Wins umgestellt: Eine neue Quellenwahl
  bricht den vorherigen UI-Task ab, ältere Generationen dürfen keinen Plan mehr
  veröffentlichen, und der globale Working-Zustand bleibt bei überlappenden
  Operationen korrekt aktiv;
- Dekodierung gespeicherter Planreservierungen und Berechtigungen sowie die
  JSON-Kodierung des fertigen Snapshots aus dem Main-Actor verlagert;
- Fortschrittsveröffentlichungen des parallelen Main-Hub-Hintergrundscans wie
  den Contract-Fortschritt auf ein Zwei-Sekunden-Fenster begrenzt. Abschluss
  und Grenzzustände bleiben unmittelbar sichtbar.

Ergebnis: Fachliche Eingaben und Ergebnisse bleiben unverändert, während
wiederholte Order-Sortierungen, lineare Systemindex-Suchen, veraltete parallele
Planner-Läufe und große JSON-Arbeit auf dem UI-Thread entfallen. Ein separater
Home-Markt verlängert die Main-Marktphase nicht mehr seriell.

Prüfung: Eine deterministische Fixture mit 180 Typen und 57.600 Orders verglich
Materialkauf, Immediate Sale und Listed Sale einschließlich Steuern und
Brokergebühr exakt zwischen direkter und vorbereiteter Quote. Vier Quote-Pässe
benötigten im isolierten Debug-Test rund 65 ms mit wiederholter Vorbereitung;
die einmalige Vorbereitung benötigte rund 19 ms und die vier vorbereiteten
Pässe rund 12 ms. Die fokussierten Planner-, Performance- und Markt-Fixtures
bestanden. Der vollständige isolierte SwiftPM-Lauf und der unsigned native
Xcode-Testlauf bauten die App und bestanden jeweils 269 Tests in 22 Suites.
Der erste Xcode-Versuch scheiterte ausschließlich am gesperrten SwiftPM-
Diagnosecache der Sandbox; die Wiederholung außerhalb dieser Beschränkung
bestand und erzeugte ein vollständiges `xcresult`-Bundle.

Offen: Ein synthetischer Debug-Test belegt weder Release-Laufzeit noch
Live-ESI- oder Owner-Akzeptanz. Die laufende App muss mit einem tiefen realen
Plan wiederholt berechnet und bei gleichzeitigem Contract-/Main-Hub-
Hintergrundbetrieb mit Instruments beziehungsweise Activity Monitor auf
Latenz, CPU und RSS geprüft werden.

## 8. August 2026 – Public-Contracts-Start entkoppelt

Ziel: Die einmalige Migration des großen lokalen Contract-Typindex darf beim
App-Start nicht mehr den Main Actor blockieren oder die Oberfläche einfrieren.

Entwicklung:

- einen asynchronen Store-Einstieg ergänzt, der Öffnen, Schema-Prüfung und den
  unveränderten transaktionalen Backfill in einem Utility-Task ausführt;
- `RuntimeState` startet ohne synchronen SQLite-Zugriff und veröffentlicht die
  Zustände deaktiviert, vorbereitend, bereit oder fehlgeschlagen;
- Public Contracts zeigt Vorbereitung und Fehler sichtbar an, sperrt nur die
  noch nicht nutzbaren Filter und bietet einen zugänglichen Wiederholungsbutton;
- `Optimierung.md` als schlanke, verbindliche Reihenfolge für die sechs
  ermittelten Optimierungspunkte mit kurzen Folge-Prompts angelegt.

Ergebnis: Der datenabhängige Backfill konkurriert nicht mehr mit SwiftUI auf
dem Main Actor. Migration, vorhandene Contract-/Itemdaten, unbekannte
`for_corporation`-Werte und explizite Fehler-/Teilzustände bleiben erhalten.

Prüfung: Der fokussierte isolierte SwiftPM-Lauf baute die App und bestand alle
19 `PublicContractTests`. Der Legacy-Migrationstest verwendet nun denselben
asynchronen Öffnungspfad wie die App und bestätigt Contract, Item und den
unbekannten Corporation-Zustand. Anschließend bestanden am 8. August 2026 die
vollständige isolierte SwiftPM-Suite und der unsigned native Xcode-Testlauf
jeweils 269 Tests in 22 Suites. Strict Swift-Format-Lint, beide
Lokalisierungskataloge, Suite-Link-Prüfung und `git diff --check` bestanden
ebenfalls.

Offen: Erste Migration der realen Produktionsdatenbank sowie laufende CPU-/RSS-,
VoiceOver- und Owner-Abnahme. Automatische Tests belegen noch nicht, dass der
gemeldete Langzeitlauf im befüllten App-Prozess visuell und unter Last abgenommen
ist.

## 8. August 2026 – CPU-/RSS-Messung im befüllten Prozess

Ziel: Die verbleibende Dauerlast nach den Contract- und Planner-Optimierungen
im real befüllten App-Prozess lokalisieren und CPU von Speicherindikatoren
trennen.

Messung:

- laufende Debug-App zunächst mit ihrem normalen Produktionsdatenbestand
  beobachtet. Public Contracts war in allen 114 Regionen frisch; der Typindex
  enthielt 10.934 Typen, keine unterschiedliche Item-Type-ID fehlte und SQLite
  meldete `quick_check = ok`. Der bereits erfolgte erste Backfill lag zeitlich
  vor der Messung und seine Lastspitze kann deshalb nicht nachträglich belegt
  werden;
- nach dem Zurücksetzen der durch eine Accessibility-Baumabfrage verursachten
  Zusatzarbeit denselben Prozess jeweils 30 Sekunden auf Dashboard und Planer
  gemessen. Das Dashboard verbrauchte aus der Prozesszeit berechnet rund
  31,8 % CPU im Mittel, erreichte auf der macOS-Mehrkernskala 121 % und lag bei
  277 bis 457 MiB RSS. Der Planer blieb im Vergleich bei 0 % CPU und stabil
  344 MiB RSS;
- der bereinigte Stack-Sample zeigte wiederholte SwiftUI-/AttributeGraph-Arbeit
  in `DashboardMineralTicker.body` und `tickerContent`. Der Ticker verwendet
  dauerhaft eine 30-Hz-`TimelineView` und erzeugt für die Endlosschleife bei
  jedem Aufbau eine verdoppelte, enumerierte Zeilenfolge;
- der Sample meldete rund 296 MiB physischen Footprint und einen bisherigen
  Prozesspeak von rund 829 MiB. Die abweichenden RSS-Schnappschüsse und der
  kurze Zeitraum reichen nicht als Nachweis eines Speicherlecks;
- zusätzlich eine unsigned Release-App gegen eine Copy-on-write-Kopie des
  Application-Support-Verzeichnisses gebaut. Der isolierte Prozess blieb bei
  0 % CPU und 70 MiB RSS, stellte aber keine vergleichbare sichtbare
  Dashboard-Arbeitslast her. Dieser Wert gilt deshalb nur als kalter
  Hintergrundwert und nicht als Release-Vergleich des Tickers.

Ergebnis: Die reproduzierbare Dauerlast hing in dieser Messung an der sichtbaren
Dashboard-Animation, nicht an einer laufenden Contract-Synchronisation oder
Planerberechnung. Der befüllte Planer war im Ruhezustand CPU-idle. Es wurde in
diesem Schritt bewusst keine Ticker-Implementierung verändert.

Prüfung: Prozesszeit und RSS wurden sekundengenau über `top` verglichen; ein
15-Sekunden-Stack-Sample lokalisierte den Hotspot bis auf
`ContentView.swift:1631` und `ContentView.swift:1651`. Die Bedienung über die
Accessibility-Schnittstelle wurde als Messstörung erkannt, zurückgesetzt und
die A/B-Reihe danach ohne weitere Baumabfragen wiederholt. Die Produktionsdaten
wurden nur gelesen; die temporäre Release-Instanz wurde beendet und ihre
Copy-on-write-Datenkopie entfernt. Die normale App blieb im CPU-idlen Planer
geöffnet.

Offen: Sichtbaren Release-Dashboard-A/B-Vergleich durchführen, den Ticker ohne
inhaltliche Änderung CPU-sparend umsetzen und anschließend dieselbe Reihe sowie
einen mehrstündigen Lauf unter Contract-/Main-Hub-Arbeit und Speicherdruck
wiederholen. Ein Crash wurde in dieser kurzen Messung nicht reproduziert.

## 8. August 2026 – Dashboard-Ticker in den Compositor verlagert

Ziel: Die gemessene CPU-Dauerlast des sichtbaren Mineralpreistickers beseitigen,
ohne Preise, Reihenfolge, Farben, 32-Sekunden-Umlauf, Accessibility oder
Reduced-Motion-Verhalten zu ändern.

Entwicklung:

- einen ersten Umbau auf eine gewöhnliche lineare SwiftUI-Offsetanimation im
  sichtbaren befüllten Release-Dashboard gemessen. Trotz stabiler Zeilenstruktur
  verbrauchte sie dauerhaft rund 38 % CPU, weil SwiftUI und AppKit weiterhin pro
  Frame Layoutzyklen ausführten; diese Variante wurde verworfen;
- die doppelte Mineralzeilenfolge stattdessen einmal in einer `NSHostingView`
  aufgebaut und nur deren Layer mit einer linearen `CABasicAnimation` bewegt;
- die Layeranimation bei inaktiver App entfernt. Die vorhandene statische,
  horizontal scrollbare Ansicht für **Bewegung reduzieren** bleibt getrennt;
- keine Markt-, Preis-, Aktualisierungs- oder Persistenzlogik verändert.

Ergebnis: Im sichtbaren isolierten Release-Dashboard sank die Prozessarbeit auf
0,07 CPU-Sekunden in rund 34 Sekunden, entsprechend etwa 0,2 % im Mittel. 33
von 35 Stichproben meldeten 0 %, die einzige materielle Spitze 5,7 %. In einem
frischen Abschlusslauf ohne vorherige Accessibility-Abfrage blieb RSS stabil
bei 193 bis 194 MiB und die Prozesszeit stieg ebenfalls nur um 0,07 Sekunden.
Der Release-Planer-Kontrolllauf benötigte 0,01 CPU-Sekunden in rund 24 Sekunden
bei stabilen 174 MiB RSS.

Prüfung: Zwei sichtbare Dashboard-Frames im Abstand von 1,8 Sekunden zeigten
die weiterlaufende Verschiebung bei identischen Mineralen, Werten und
Reihenfolge. Strict Swift-Format-Lint und `git diff --check` bestanden. Der
unsigned universelle Release-Build war erfolgreich; die vollständige
SwiftPM-Suite baute die App und bestand 269 Tests in 22 Suites. Mess-App und
Produktions-App verwendeten getrennte Daten- und Einstellungswurzeln; die
temporäre Messinstanz und alle dafür erzeugten Daten-, Build- und Sample-Dateien
wurden anschließend entfernt.

Offen: Mehrstündiger Lauf unter realer Contract-/Main-Hub-Arbeit und
Speicherdruck sowie Owner-Abnahme von Bewegung, Reduced Motion und VoiceOver.
Die kurzen stabilen RSS-Reihen beweisen allein noch nicht, dass kein
Langzeit-Speicherleck existiert. Punkt 2 des Optimierungsplans bleibt der nächste
größere Schritt.

## 8. August 2026 – Planer-Invalidierung vom Gesamtlaufzeitzustand getrennt

Ziel: Public-Contract-, Markt-, Dashboard- und sonstige Hintergrundmeldungen
dürfen den großen Planer-View-Baum nicht unnötig neu auswerten; Rechenbefehle,
Fachzustände und gespeicherte Fakten bleiben unverändert.

Entwicklung:

- einen schmalen beobachtbaren `RuntimeFeatureState` als
  Planer-Invalidierungskanal ergänzt. `RuntimeState` bleibt alleiniger
  Koordinator und fachliche Quelle;
- nur Änderungen an Produktionsbasis, Plan, globalem Rechenstatus/-fehler,
  Lagerfreigabe und Planer-Konfigurationsbereitschaft invalidieren diesen
  Kanal;
- `PlannerView` und die eingebettete Manufacturing-Produktsuche erhalten den
  Runtime-Koordinator explizit, beobachten ihn aber nicht mehr vollständig;
- einen eigenen SwiftPM-App-Testtarget ergänzt, damit die tatsächliche
  Runtime-/SwiftUI-Grenze ohne Live-ESI-Daten geprüft werden kann.

Ergebnis: Allgemeine Status-, SDE-Installations- und Public-Contract-
Publikationen ändern die Planer-Revision nicht. Ein echter `NSHostingView`-
Test zeigt außerdem, dass dessen beobachtender View-Körper dabei unverändert
bleibt und erst eine planerspezifische Veröffentlichung neu ausgewertet wird.
Die fachliche Planerlogik wurde nicht verändert.

Prüfung: Drei fokussierte Runtime-/Hosting-Tests bestanden. Die vollständige
isolierte SwiftPM-Suite bestand 272 Tests in 23 Suites. Strict Swift-Format-Lint
und `git diff --check` bestanden; der nicht signierte universelle native
Release-Build war erfolgreich. Der bereits zuvor gemessene befüllte
Release-Planer war im Ruhezustand mit 0,01 CPU-Sekunden in rund 24 Sekunden und
stabilen 174 MiB RSS CPU-idle.

Offen: Ein längerer sichtbarer Planer-Lauf während einer echten Contract- oder
Main-Hub-Hintergrundsynchronisation, ein Instruments-Vergleich der SwiftUI-
Updates, Speicherdruck und Owner-Abnahme. Die strukturelle Trennung und die
kurze Ruhemessung beweisen keinen mehrstündigen Speicherverlauf.

## 8. August 2026 – Planner-Persistenz und Historie begrenzt

Ziel: Punkt 3 des Optimierungsplans umsetzen, ohne aktive Reservierungen,
historische Werte, Summen, Provenienz oder gespeicherte Quelldaten zu ändern.

Entwicklung:

- die vollständigen `StoredProductionRecord`- und
  `StoredProductionOverviewRow`-Queries aus dem Planner entfernt. Der Planner
  hält nur noch fünf aktuelle Produktionszeilen; Legacy-Fallback und ein
  angeforderter Historieneintrag werden mit begrenzten Direktabfragen gelesen;
- die nächste Produktionsnummer über eine auf einen Datensatz begrenzte
  Maximalwertabfrage ermittelt, statt dafür alle Historienzeilen zu laden;
- die Produktionsübersicht auf stabil geordnete Seiten mit höchstens 100
  Zeilen umgestellt. Die sichtbare Seite bleibt vollständig editier- und über
  alle Spalten sortierbar;
- vollständige Anzahl-, Unit- und Gewinnsummen in einen eigenen SwiftData-
  Model-Actor verlagert. Unbekannte Teilwerte halten die jeweilige Summe weiter
  unverfügbar;
- Plan-Snapshots und Request-Projektionen je unveränderlichem Plan einmal
  dekodiert und zwischen seinen Produktionszeilen geteilt. Beim Seitenwechsel
  werden nicht mehr benötigte Cacheeinträge verworfen;
- deutsche und englische Paging-, Lade- und Fehlertexte ergänzt.

Migrationsvorschau: Das SwiftData-Schema bleibt unverändert bei Version 2; es
werden keine Zeilen, Snapshotbytes oder Provenienzfelder migriert, geleert oder
gelöscht. Die Produktionsdatenbank wurde ausschließlich lesend geprüft:
`quick_check = ok`, 87 gespeicherte Pläne (1 aktiv, 86 inaktiv), 10
Produktionszeilen und keine Legacy-Produktionsrecords. Die bestehenden
Plan-Snapshots belegen 38.871.606 Byte, die unveränderten Historien-Snapshots
3.569.858 Byte. Der kanonische V2-Backupmarker und eine vollständige
V2-Sicherheitskopie sind vorhanden; wegen der fehlenden Schemaänderung wurde
keine neue Migration ausgelöst.

Ergebnis: Der normale Planner hält nicht länger die vollständige
Produktionshistorie im beobachteten UI-Kontext. Eine geöffnete
Produktionsübersicht begrenzt ihre editierbaren Modelle auf eine Seite, während
die fachlich vollständigen Summen separat berechnet werden. Bestehende Daten
bleiben unverändert und lesbar.

Prüfung: Sechs deterministische App-Tests mit bis zu 205 Historienzeilen
bestätigen das Fünf-Zeilen-Limit, 100er-Seiten, stabile Reihenfolge, direkte
Fallback-/ID-Abfragen, die unveränderte aktive Warehouse-Reservierung, die
nächste Produktionsnummer, identische vollständige Gewinnsummen und genau eine
Snapshot-Dekodierung für zwei Zeilen desselben Plans. Der fokussierte Lauf
bestand. Strict Swift-Format-Lint, beide Lokalisierungsdateien und
`git diff --check` bestanden. Die vollständige isolierte SwiftPM-Suite bestand
278 Tests in 24 Suites. Der native unsigned Xcode-Lauf baute die App und
bestand 269 Core-Tests in 22 Suites; die sechs neuen App-Persistenztests sind
im SwiftPM-Lauf enthalten, weil das aktuelle native Projekt nur den
Core-Testtarget führt. Der unsigned universelle Release-Build war erfolgreich;
`lipo` bestätigte `arm64` und `x86_64`. Xcodes wiederholte Hinweise auf ein
gesperrtes angeschlossenes Mobilgerät betrafen nur die Geräteerkennung und
nicht den erfolgreichen macOS-Test oder Build.

Offen: Sichtbare Owner-Abnahme der Seitennavigation und Bearbeitung mit einer
Historie über 100 Zeilen sowie ein längerer CPU-/RSS-Lauf. Die bestehende
Produktionsdatenbank enthält derzeit nur zehn Historienzeilen und kann das
Paging deshalb nicht live auslösen.

## 8. August 2026 – Kompakter Demand-Ledger und Planner-Vorrang

Ziel: Punkt 4 des Optimierungsplans umsetzen: Den großen exakten Main-Hub-
Nachfrage-Ledger schneller und speicherschonender verarbeiten und schwere
automatische Scans während interaktiver Planner-Berechnungen aussetzen, ohne
Order-ID-, Hub-, Seiten- oder UTC-Tagessemantik zu ändern.

Entwicklung:

- das Ledger-Schema V2 ergänzt. Die vorherige Vergleichsbaseline wird nicht
  mehr als ausführliches Objekt je Order, sondern als kompakte Zeile aus
  Order-ID, Typ-ID, Standort-ID, Seite und Restmenge kodiert;
- den V1-Decoder beibehalten. Eine vorhandene Datei wird weder beim App-Start
  noch durch eine separate Migration verändert, sondern erst nach einem
  vollständigen neuen Snapshot atomar im V2-Format geschrieben;
- Vergleich und Aufbau der nächsten Baseline zu einem Durchlauf verbunden.
  Alle 2.048 Orders wird die Task-Abbruchanforderung geprüft; erst nach einem
  vollständigen Durchlauf werden Nachfrage und Baseline gemeinsam ersetzt;
- eine gemeinsame Planner-Koordination für automatische Main-Hub- und Public-
  Contracts-Arbeit ergänzt. Ein Planner-Lauf entfernt geplante Timer, bricht
  bereits laufende automatische Tasks kooperativ ab und stellt die Zeitpläne
  erst nach dem letzten überlappenden Planner-Lauf wieder her;
- manuelle Scans ausdrücklich aus dieser automatischen Unterbrechungsregel
  ausgenommen. Contract-Teilindex und letzte vollständige Main-Hub-Analyse
  bleiben bei einem Abbruch erhalten.

Read-only-Messung: Die unveränderte lokale V1-Produktionsdatei enthält 327.835
Baseline-Orders und belegt 27.749.835 Byte. Eine Projektion genau derselben
Daten in die neue kompakte JSON-Form ergab 10.793.617 Byte, also rund 61 %
weniger. Die Produktionsdatei blieb dabei unverändert und wird erst durch einen
späteren erfolgreichen App-Scan migriert.

Ergebnis: Die fachliche Nachfragesemantik bleibt gleich, der synchrone
Orderdurchlauf erzeugt keinen getrennten vollständigen aktuellen Zwischenindex
mehr, und interaktive Planner-Arbeit konkurriert nicht länger mit implizit
gestarteten Main-Hub- oder Contract-Scans. Abbruch veröffentlicht keine
teilweise Demand-Baseline; automatische Arbeit bleibt anschließend
wiederaufnehmbar.

Prüfung: 21 fokussierte Markt-/Ledger-Tests bestätigen V1-zu-V2-Migration,
identische überlebende Order-ID-Abnahme, UTC-Tagesreset, unverfügbare erste
Messung und unveränderten Ledger nach Abbruch. Fünf App-Koordinierungstests
bestätigen die Unterbrechung beider Automatikarten sowie die Wiederaufnahme erst
nach dem letzten parallelen Planner-Lauf. Die vollständige isolierte SwiftPM-
Suite baute Core und App und bestand 282 Tests in 24 Suites. Der unsigned native
Xcode-Lauf baute die App und bestand die dort eingebundenen 271 Core-Tests in 22
Suites; die zwei App-Koordinierungstests laufen im SwiftPM-App-Testtarget. Der
unsigned universelle Release-Build war erfolgreich, und `lipo` bestätigte
`arm64` sowie `x86_64`. Strict Swift-Format-Lint und `git diff --check`
bestanden. Es wurden keine Live-ESI-Anfragen, kein Commit und kein Push
ausgeführt.

Offen: Ein realer langer App-Lauf mit gleichzeitig aktiviertem Main-Hub- und
Contract-Automatismus sowie wiederholten tiefen Planner-Berechnungen muss CPU,
RSS, Abbruchfortschritt und Wiederaufnahme noch per Instruments beziehungsweise
Activity Monitor bestätigen. Automatische Tests sind keine Live-ESI- oder
Owner-Abnahme.

## 8. August 2026 – Globale ESI-Grenze und Cache-Speicherdruck

Ziel: Punkt 5 des Optimierungsplans umsetzen: Gleichzeitige ESI-Arbeit so
begrenzen und priorisieren, dass automatische Hintergrundimporte die
interaktive Arbeit nicht fluten, und große abgeleitete Antwort-Caches nach
Nutzung oder bei macOS-Speicherdruck freigeben. Paging, Rate-/Error-Limit,
Header, Retry und explizite Teilzustände sollten fachlich unverändert bleiben.

Entwicklung:

- einen gemeinsamen, abbruchfesten ESI-Anfragekoordinator in den vom App-
  Prozess geteilten `ESIClient` aufgenommen. Insgesamt dürfen sechs
  Transportanfragen laufen, automatische Arbeit höchstens zwei; innerhalb
  einer Priorität bleibt die Warteschlange stabil, interaktive Arbeit erhält
  vor noch nicht gestarteter Automatik Vorrang;
- die Zulassung auf einzelne Transportversuche gelegt. Cache-Treffer benötigen
  keinen Slot, und ein idempotenter GET-Retry hält während seiner Wartezeit
  keinen Slot. POST bleibt ohne generischen Retry;
- automatische Manufacturing-Opportunity-, Public-Contract- und Main-Hub-
  Arbeit als automatisch, manuell gestartete beziehungsweise Planner-Arbeit
  als interaktiv gekennzeichnet. Die bestehende Punkt-4-Koordination bleibt
  erhalten;
- den ESI-Antwortcache um gezieltes LRU-Trimming ergänzt. Nach Planner-Arbeit
  bleiben höchstens 32 MiB, bei macOS-Warnspeicherdruck 16 MiB und bei
  kritischem Druck keine abgeleiteten Antwortkörper. Regional- und Item-Seiten
  des Contract-Imports werden nach ihrer fachlichen Übernahme freigegeben;
- die große dekodierte Manufacturing-Opportunity-Kopie nach Speicherung oder
  Speicherdruck freigegeben. Der persistierte letzte gültige Snapshot bleibt
  unverändert und wird beim nächsten Zugriff erneut dekodiert;
- Architektur-, Handoff-, Akzeptanz- und Bedienungsdokumentation sowie den
  Optimierungsplan aktualisiert. Die aktuellen offiziellen ESI-Hinweise zu
  Cache-Nutzung, Bucket-/Error-Limit-Headern und `Retry-After` wurden geprüft.

Ergebnis: Unabhängige ESI-Konsumenten können die CPU- und Transportarbeit des
gemeinsam genutzten App-Clients nicht mehr unbegrenzt vervielfachen.
Interaktive Berechnungen werden vor wartender Automatik bedient, während
laufende Anfragen, Antwortsemantik, Paging, gespeicherte letzte gültige Daten
und sichtbare Teil-/Fehlerzustände erhalten bleiben. Abbruch und Retry geben
ihre Zulassung sauber frei.

Prüfung: 110 fokussierte ESI-, Public-Contract-, Market- und Runtime-Tests
bestanden. Die vollständige isolierte SwiftPM-Suite baute Core und App und
bestand 289 Tests in 24 Suites. Der unsigned native Xcode-Lauf baute die App
und bestand 278 Core-Tests in 22 Suites. Der unsigned universelle Release-Build
war erfolgreich; `lipo` bestätigte `arm64` und `x86_64`. Strict Swift-Format-
Lint und `git diff --check` bestanden. Ein synthetischer Lauf mit 120
gleichzeitigen eindeutigen ESI-Anfragen bestätigte die Grenze und lief in 0,203
Sekunden; `/usr/bin/time -l` meldete für den Testprozess maximal 69.042.176 Byte
RSS (rund 65,8 MiB) und keine Swaps. Es wurden keine Live-ESI-Anfragen, keine
Produktionsdatenänderung, kein Commit und kein Push ausgeführt.

Offen: Der synthetische Testprozess ersetzt keinen mehrstündigen Lauf der
befüllten signierten App. Noch zu messen sind RSS-Abfall unter echtem
macOS-Speicherdruck, UI-Reaktionszeit und Durchsatz bei gleichzeitigem
Contract-/Main-Hub-Automatismus und tiefen Planner-Läufen sowie Verhalten unter
realen aktuellen ESI-Bucket- und Fehlergrenzen. Automatische Nachweise sind
keine Live-ESI- oder Owner-Abnahme.

## 8. August 2026 – Geführtes Produktionslabor als getrennter Weg

Ziel: Den zuvor geprüften alternativen Weg der Produktions- und Gewinnplanung
als klar abgegrenztes Experiment einbauen, ohne den etablierten Planner oder
seine gespeicherten Daten zu ersetzen. Die spätere Entscheidung sollte alter
Weg, neuer Weg, beide Wege oder das Verwerfen des Experiments ausdrücklich
offenlassen.

Entwicklung:

- die Seitenleiste in etablierte und experimentelle Abläufe gegliedert und das
  **Geführte Produktionslabor** ausschließlich dem experimentellen Abschnitt
  zugeordnet; der bisherige Planner bleibt mit eigener Route erhalten;
- Produktauswahl aus dem gespeicherten Main-Hub-Chancen-Snapshot oder über die
  aktive lokale SDE-Manufacturing-Suche ergänzt. Produktname, Typ-ID,
  Zielmenge, ME/TE und Auswahlherkunft werden als sitzungsgebundene Absicht an
  die bestehende Planereingabe übergeben;
- dieselbe Industry-Planner-, Warehouse-, Reservierungs-, Blueprint-,
  Anlagen-, Gebühren- und Logistiklogik wiederverwendet. Der neue Weg lädt nur
  für sich die getrennten Main-/Home-Märkte und lässt Main/Home ×
  Sofortverkauf/Verkaufsorder bewusst auswählen, statt automatisch einen
  angeblich besten Weg festzulegen;
- mehrere Make-or-Buy-Änderungen lokal gesammelt und erst nach einer expliziten
  gemeinsamen Neuberechnung angewendet. Damit startet nicht jeder einzelne
  Auswahlklick den vollständigen Produktionsgraphen und die Marktberechnung;
- Einkaufsliste mit Multibuy-Kopie, Blueprint-Bereitschaft und explizite
  Warnungen für fehlende Daten dargestellt. Alle sichtbaren EVE-Produkt-,
  Material-, Blueprint- und Ortsnamen verwenden die gemeinsame kopierbare
  Namenskomponente;
- den neuen Ablauf ausdrücklich ohne `RuntimeState.plan`, `StoredPlan`,
  Planner-Entwurf, Produktionsübersichtszeile oder Schemaänderung umgesetzt.
  Interaktive Berechnungen nutzen die vorhandene Hintergrundarbeits-Pause und
  das anschließende ESI-Cache-Trimming.

Ergebnis: Beide Wege sind gleichzeitig vorhanden und technisch getrennt. Das
Produktionslabor führt von der Auswahl über lokale Eingaben und gebündelte
Bezugsentscheidungen bis zum Vergleich eines bewusst gewählten Verkaufswegs,
ohne bestehende Planner-Daten zu verändern. Es gibt noch keine Entscheidung,
welcher Weg dauerhaft Produktstandard wird.

Prüfung: Drei neue Core-Tests bestätigen die verlustfreie Eingabe- und
Provenienzübergabe, ungültige Grenzwerte und die eindeutige Auswahl der vier
Verkaufswege. Ein App-Test bestätigt die getrennte experimentelle Menügruppe
und die weiter vorhandene Planner-Route. Der vollständige isolierte SwiftPM-
Lauf baute Core und App und bestand 293 Tests in 24 Suites. Beide
Lokalisierungskataloge bestanden `plutil -lint`, enthalten keine doppelten
Schlüssel, und `git diff --check` bestand. Der unsigned native Xcode-Lauf baute
die App einschließlich des neuen expliziten Source-Eintrags und bestand 281
Core-Tests in 22 Suites; der Navigationstest liegt im SwiftPM-App-Testtarget.
Xcodes Hinweis auf ein gesperrtes angeschlossenes Mobilgerät betraf nur die
Geräteerkennung und nicht den erfolgreichen macOS-Test. Es wurden keine
Produktionsdaten geschrieben, keine Live-ESI-Abnahme durchgeführt und kein
Commit oder Push erstellt.

Offen: Ein befüllter laufender App-Vergleich muss Layout, Produktsuche,
Main-/Home-Hub-Ergebnisse, tatsächliche Latenz, CPU/RSS, Abbruch,
Tastaturbedienung und VoiceOver prüfen. Erst danach folgt die Owner-
Produktentscheidung, ob alter Weg, neuer Weg oder beide bleiben beziehungsweise
welcher Weg verworfen wird.

## 9. August 2026 – Main-Hub-Chancen: Tagesbedarf, Rundlauf und Runs

Ziel: Die Main-Hub-Chancenanalyse so korrigieren, dass Nachfrage und Gewinn
nicht mehr als voneinander getrennte Einzelwerte missverstanden werden. Der
vollständige wirtschaftliche Weg sollte Kauf am Main Hub, Transport zum Home
Hub, Produktion, Rücktransport und gelisteten Verkauf abbilden. Zusätzlich
sollte die Anzahl der Blueprint-Durchläufe direkt planbar sein.

Entwicklung:

- den Nachfrage-Ledger auf V3 erweitert. Vergleichsabdeckung wird nun pro
  Typ-ID geführt; nur fortbestehende identische Order-ID-/Typ-/Seiten-/Orts-
  Paare liefern eine beobachtete Untergrenze. Kleine Intervalle werden über UTC-
  Mitternacht in einem rollierenden 24-Stunden-Fenster gehalten und erst ab 30
  Minuten auf eine Tagesrate normiert. Nicht vergleichbare Typen bleiben
  unverfügbar statt fälschlich Bedarf null zu erhalten;
- das tägliche Gewinnpotenzial als `Gewinn je produzierte Einheit ×
  beobachteter Tagesbedarf` ergänzt und als Standardsortierung verwendet. Der
  Vergleich 1.000 Einheiten/Tag × 1 Mio. ISK und 1 Einheit/Tag × 1 Mrd. ISK
  ergibt in beiden Fällen 1 Mrd. ISK/Tag;
- die Chancenrechnung auf einen verpflichtenden vollständigen Rundlauf
  umgestellt. Unterschiedliche exakte Main-/Home-Identitäten benötigen
  aktivierte, vollständige Logistik. Eingekauft und inbound transportiert wird
  nur der nach Warehouse, Schutzbestand und Reservierungen verbleibende
  Materialbedarf; der vollständige Output wird zurück zum Main Hub
  transportiert. Fehlende Logistik macht Gewinn und ROI unverfügbar, identische
  Standort-IDs ergeben dagegen belegbar null Transportkosten;
- die Szenarioeingabe von einer mehrdeutigen Zielmenge auf Blueprint-Runs
  umgestellt. Runs skalieren SDE-Ausgabe, Materialrundung, Installation,
  Produktionszeit, beide Transporte und Verkaufserlös. Der aufgeklappte
  Produktionsbaum rechnet Runs × Output je Run in den bestehenden exakten
  Zielmengenvertrag um;
- Tagesbedarf, tägliches Gewinnpotenzial und geschätzte Verkaufsdauer in der
  sortierbaren Tabelle beziehungsweise Kostendetailansicht ergänzt. Beide
  Transportwege werden mit getrennt kopierbaren Ortsnamen gezeigt;
  Produktkopie, Chancenauswahl und Baumöffnung sind getrennte Aktionen.

Ergebnis: Die Main-Hub-Rangfolge kann hohe Stückzahl mit kleiner Marge und
niedrige Stückzahl mit großer Marge auf derselben täglichen ISK-Basis
vergleichen. Unbeobachtete Nachfrage, unvollständige Preise, Gebühren,
Warehouse- oder Logistikdaten bleiben ausdrücklich unverfügbar.

Prüfung: 27 fokussierte Markt-/Chancen-Tests bestanden, einschließlich
Nachfragenormierung, Mindestintervall, UTC-Mitternacht, Abbruch, V1→V3-
Migration, expliziter Runs, exakter Standort-IDs und Rundlauf. Der vollständige
SwiftPM-Lauf bestand 299 Tests in 24 Suites; der unsigned native Xcode-Lauf
bestand 287 Core-Tests ohne Fehler oder Überspringungen. Swift-Format,
Lokalisierungs-Plists, doppelte Schlüssel, Dokumentationslinks und
`git diff --check` wurden geprüft. Es wurden keine Live-ESI-Daten abgerufen,
keine Produktionsdatei migriert und kein Commit oder Push erstellt.

Offen: Für eine fachliche Owner-Abnahme sind zwei reale exakte Main-Hub-
Snapshots mit mindestens 30 Minuten Abstand, ein Vergleich der Tagesrate mit
sichtbarer Orderbewegung sowie Szenarien mit 1, 10 und 100 Runs gegen EVE,
SDE-Ausgabe, Produktionsjobs und Transportanbieter erforderlich. Vollständig
gefüllte, verschwundene, abgelaufene oder stornierte Orders bleiben absichtlich
nicht geraten; die Rate ist deshalb eine konservative Untergrenze.

## 9. August 2026 – Kombinierte Main-Hub-Produktfilter

Ziel: Die bereits vorhandene Mehrfachauswahl für Schiffe, Module, Rigs,
Komponenten und weitere Produktarten um belastbare Filter für Tech I, Tech II,
Tech III und Faction zu ergänzen. Beide Dimensionen sollten gleichzeitig
anklickbar und kombinierbar sein.

Entwicklung:

- das wiederverwendbare SDE-Typmodell um die bereits im offiziellen
  `types.jsonl` vorhandenen optionalen Felder `metaGroupID` und `techLevel`
  erweitert und beide im zielseitigen SQLite-Katalog gespeichert;
- die Industry-Klassifikation und gespeicherte Main-Hub-Chancen-Zeile um diese
  Rohmetadaten ergänzt. Die fachliche Einteilung umfasst Tech I, Tech II, Tech
  III, Faction, Storyline und Sonstige / nicht klassifiziert;
- die deaktivierten Platzhalter im erweiterten Filter durch zugängliche
  Mehrfachauswahl-Schalter ersetzt. Innerhalb einer Filtergruppe gilt ODER,
  zwischen Produktionsklasse und Produktart UND. **Alles auswählen**, **Alle
  abwählen** und **Filter löschen** wirken auf beide Gruppen;
- alte SQLite-Kataloge über eine Spalteninventur kompatibel gehalten. Fehlen
  die neuen Felder, bleiben Einträge nicht klassifiziert und die UI verlangt
  einen SDE-Update-/Neuanalyse-Schritt, statt Tech-Level aus Produktnamen zu
  raten.

Ergebnis: Kombinationen wie **Faction + Schiffe**, **Tech II + Module** oder
**Tech I + Tech II + Komponenten + Rigs** werden lokal über den unveränderlichen
Chancen-Snapshot gefiltert und lösen keine ESI-Anfrage oder Neuberechnung der
Gewinnlogik aus.

Prüfung: 33 fokussierte Market-/SQLite-Tests in zwei Suites, 6 Tests der
vendorten EVEStaticDataKit-Kopie, 299 vollständige SwiftPM-Tests in 24 Suites
und 287 unsigned native Xcode-Tests in 22 Suites bestanden. Swift-Format,
beide Lokalisierungs-Plists, doppelte Schlüssel, Dokumentationslinks und Diff-
Whitespace wurden geprüft. Die lokale aktive SDE-Paketdatei wurde nur
read-only auf die vorhandenen Felder untersucht; ein Live-SDE-Import und die
visuelle/VoiceOver-Owner-Abnahme wurden nicht durchgeführt. Es wurde nichts
committed oder gepusht.

Offen: Der bereits aktivierte lokale SQLite-Katalog wurde noch mit dem älteren
Adapter erzeugt und enthält die beiden Spalten nicht. Nach Aktivierung eines
neu importierten SDE-Katalogs und einer erneuten Main-Hub-Analyse müssen die
Kombinationen mit repräsentativen EVE-Typen visuell geprüft werden.

## 9. August 2026 – Sicherer Neuimport desselben SDE-Builds

Ziel: Einen bereits aktuellen offiziellen SDE-Build nach einer Erweiterung des
lokalen Katalogadapters erneut importieren können, ohne die Update-Regel zu
lockern oder den aktiven Legacy-Katalog vorzeitig zu ersetzen.

Entwicklung:

- in **Data & Settings → SDE** eine getrennte Aktion für den Neuimport des
  aktuellen Katalogs ergänzt. Sie erscheint ausschließlich, wenn aktiver und
  offizieller Build übereinstimmen, und besitzt einen eigenen
  Bestätigungsdialog mit Sicherungs-, Staging- und Aktivierungshinweis;
- normalen Update und Same-Build-Neuimport im Lifecycle als unterschiedliche
  bestätigte Befehle modelliert. Beide binden die Freigabe an eine unmittelbar
  erneut geladene, unveränderte Vorschau und dieselbe Schema-Prüfgrenze;
- den zielseitigen SQLite-Katalogadapter auf Dateiformat V2 gehoben. V2 nutzt
  für denselben Build und Hash einen eigenen Dateinamen, sodass die alte Datei
  weder überschrieben noch als vermeintlich fertiger Import wiederverwendet
  wird. Legacy-Zeiger bleiben streng validiert und lesbar; ein Rollback nach
  Build bevorzugt regulär den aktuellen Adapter. Während einer Installation
  hält der Katalog zusätzlich den exakt gesicherten vorherigen Zeiger, damit
  die Fehlerbehandlung auch bei identischer Buildnummer auf die Legacy-Datei
  zurücksetzen kann;
- deutsche und englische Bedienhinweise sowie Lifecycle-, Handoff- und
  Betriebsdokumentation ergänzt.

Ergebnis: Derselbe offizielle JSONL-Build kann jetzt bewusst durch die bereits
vorhandene Download-, isolierte Validierungs-, Sicherheitskopie- und atomare
Aktivierungskette laufen. Erst danach kann eine neue Main-Hub-Analyse die
ergänzten `metaGroupID`-/`techLevel`-Spalten faktisch verwenden.

Prüfung: Elf fokussierte Tests in zwei Suites bestanden. Der neue
Migrationsfixture startet mit einem gültigen Legacy-Zeiger, erstellt eine
Sicherheitssicherung, importiert denselben Build als Adapter V2 neu, behält die
Legacy-Datei, aktiviert erst danach V2 und setzt über denselben Build wieder
gezielt auf den gesicherten Legacy-Zeiger zurück. Die App und beide betroffenen
Targets kompilierten dabei. Der vollständige SwiftPM-Lauf bestand 300 Tests in
24 Suites; der unsigned native Xcode-Lauf bestand 288 Core-Tests in 22 Suites.
Swift-Format und beide Lokalisierungs-Plists sind fehlerfrei. Ein echter
SDE-Import wurde nicht ausgeführt und bleibt getrennt nachzuweisen.

Offen: Den Neuimport im laufenden, befüllten Programm ausführen, verfügbare
Platte und Laufzeit beobachten, anschließend die Main-Hub-Analyse neu starten
und Faction-/Tech-Kombinationen mit repräsentativen EVE-Typen visuell sowie mit
VoiceOver prüfen. Bis dahin ist die Funktion implementiert und automatisch,
nicht aber live oder durch den Owner abgenommen.

## 9. August 2026 – Sichtbarer Neustart-Hinweis nach SDE-Aktivierung

Ziel: Den aktuell notwendigen Betriebsablauf nach einem SDE-Update oder
Same-Build-Neuimport unmissverständlich in der App anzeigen.

Entwicklung:

- im SDE-Panel einen dauerhaft sichtbaren, lokalisierten Warnhinweis ergänzt;
- denselben Hinweis in die Bestätigungsdialoge für Update und Neuimport
  aufgenommen;
- ausdrücklich festgehalten, dass die App vollständig beendet und neu geöffnet
  und danach die Main-Hub-Analyse erneut ausgeführt werden muss;
- Betriebs-, Handoff- und Acceptance-Dokumentation aktualisiert.

Ergebnis: Der notwendige Neustart wird vor der Aktivierung und dauerhaft im
SDE-Bereich sichtbar. Es wurde keine automatische Laufzeitumschaltung und keine
automatische Main-Hub-Analyse behauptet oder eingebaut.

Prüfung: Der fokussierte SDE-Lauf baute Core und App und bestand vier Tests.
Striktes Swift-Format, beide Lokalisierungs-Plists, doppelte
Lokalisierungsschlüssel, Suite-Links und Diff-Whitespace wurden geprüft. Die
visuelle und VoiceOver-Abnahme im laufenden Programm bleibt Owner-Evidence.

## 9. August 2026 – Build-Spalten, Blueprintkosten und LP-BPC-Filter

Ziel: Den verschobenen Spaltenkopf beim Öffnen von Build korrigieren und
Blueprintquellen in der Produktions- und Gewinnrechnung ehrlich abbilden,
ohne Filterwechsel mit erneuten Netzwerkabrufen zu koppeln.

Entwicklung:

- laufende Main-Hub-Chancen-Oberfläche auf dem entsperrten Mac geprüft und den
  angehefteten äußeren Opportunity-Kopf über dem abweichenden Build-Raster als
  sichtbare Ursache bestätigt;
- das äußere Pinning entfernt, sodass Opportunity- und Produktionsbaumkopf mit
  ihrem jeweiligen Spaltenschema scrollen;
- Public-Contract-DTO, SQLite-Schema und transaktionale Migration um offizielle
  BPC-Kennung, Runs, ME und TE erweitert;
- eine strikte Zurechnung für positive, aktive, exakte Main-Hub-Verträge mit
  genau einer angebotenen Blueprintposition, keiner angeforderten Position und
  vollständigen Blueprintdaten ergänzt;
- BPC-Vertragskosten automatisch in den ausgewählten Produktionsplan
  übernommen; BPO-Kauf, eigene BPC/BPO, Kopieren, Erfinden und LP-BPC verlangen
  eine ausdrückliche Planumlage beziehungsweise vollständige Erwerbskosten;
- vollständige Blueprintkosten zur Voraussetzung für Gesamtproduktionskosten
  und Gewinn des Build-Baums gemacht;
- einen manuell aktualisierbaren, lokal atomar gespeicherten LP-Shop-Snapshot
  ergänzt. Der NPC-Corporation-Abruf läuft sequenziell mit automatischer
  ESI-Priorität; anschließende kombinierte LP-/Faction-/Tech-/Produktfilter sind
  reine lokale Set-Operationen;
- Vertragskarten zeigen BPC/BPO, Runs, ME, TE und die sichere
  Zurechenbarkeit; neue deutsche und englische UI-Texte ergänzt.

Ergebnis: Filterwechsel lösen weiterhin keinen Markt-, SDE-, Contract- oder
LP-Abruf aus. Ein fehlender oder nicht sicher zurechenbarer Blueprintpreis kann
keinen künstlich hohen Gewinn mehr erzeugen. Alte Vertragszeilen bleiben nach
der Schemaerweiterung erhalten und werden erst nach ihrem normalen Detailabruf
mit Runs/ME/TE kalkulierbar.

Prüfung: Die fokussierten Public-Contract-Tests einschließlich App-Build
bestanden zunächst mit 19 Tests. Der anschließende vollständige isolierte
SwiftPM-Lauf bestand 305 Tests in 25 Suites einschließlich Runs/ME/TE-Decoding,
Bundle-Ausschluss, strikter Blueprintkosten und LP-Snapshot. Striktes
Swift-Format, beide Lokalisierungsdateien, doppelte Lokalisierungsschlüssel und
Diff-Whitespace bestanden. Der native unsigned Xcode-Debug-Build war
erfolgreich. Im daraus gestarteten deutschen Build wurden der lokale
LP-BPC-Filter samt manuellem Katalogabruf sowie der geöffnete Produktionsbaum
geprüft: Sein eigener Kopf `Schritt / Gegenstand` bis `Blueprint / Formel`
steht direkt über den Baumzeilen; der abweichende Opportunity-Kopf liegt nicht
mehr darüber. Eine Live-LP-Aktualisierung, VoiceOver-Abnahme und ein
Langzeit-CPU-/RSS-Lauf wurden dabei nicht behauptet.

Offen: ESI liefert bei LP-Angeboten keine BPC-Runs, ME oder TE. Bis eine
separat belegte Zuordnung existiert, bleibt der vollständige LP-ISK-Gegenwert
eine explizite Nutzereingabe. Die automatische Kombination mehrerer kleiner
BPC-Verträge zur Deckung einer Run-Menge ist noch nicht implementiert.

## 9. August 2026 – Vollständige Chancenwahl, ISK-Limit und Blueprint-Nachpflege

Ziel: Main-Hub- und experimentelle Produktauswahl auf realistisch finanzierbare
Materialeinkäufe begrenzen, die vollständige Gewinnrangfolge erreichbar machen
und Runs/ME/TE bestehender Blueprintverträge nachpflegen.

Entwicklung:

- ein gemeinsames persistiertes Limit für neues Wallet-Geld ergänzt; es zählt
  ausschließlich die Materialfehlmenge nach Warehouse, Schutzbestand und
  aktiven Reservierungen, während Lagerbestand seinen Wiederbeschaffungswert
  behält;
- Main-Hub-Chancen filtern dieses Limit aus bereits vorbereiteten
  Beschaffungswerten, ohne Kosten, Logistik und Sortierung erneut zu
  projizieren;
- das Geführte Produktionslabor von der festen Top-10-Grenze auf die
  vollständige Gewinnrangfolge in einer virtualisierten Scrollliste umgestellt
  und für seine große Auswahl einen allokationsgleichen Cash-only-Pfad ergänzt;
- Public-Contract-DTO, Store und UI übernehmen die offiziellen BPC/BPO-, Runs-,
  ME- und TE-Felder. Eine einmalige transaktionale Migration stellt vorhandene
  fertige Blueprintverträge erneut in die begrenzte Detailwarteschlange, behält
  ihre Itemzeilen aber bis zum atomaren Ersatz durch den Importer;
- deutsche und englische Filter-, Status- und Kostenhinweise sowie Architektur,
  Handoffs und Acceptance-Evidence aktualisiert.

Ergebnis: Ein 100-Millionen-ISK-Test reduzierte die lokale Main-Hub-Auswahl von
3.969 auf 3.458 Chancen; dieselben 3.458 Möglichkeiten waren im experimentellen
Bereich vollständig scrollbar. Das Testlimit wurde anschließend gelöscht.
Runs/ME/TE werden bei neuen Vertragsdetails direkt gespeichert; 27.356 ältere
Blueprintverträge wurden ohne Datenverlust zur Nachpflege vorgemerkt.
Nach dem lokalen Cached-Filter-Umbau fiel die gemessene Computer-Use-Aktionszeit
für dasselbe Limit von ungefähr 30 auf 6,9 Sekunden; dieser Wert enthält die
Automations- und Accessibility-Wartezeit und ist kein reines Core-Benchmark.

Prüfung: Der vollständige Live-LP-Abruf erreichte 283 von 283 NPC-Corporations
ohne Fehler und speicherte 2.964 angebotene Itemtypen. Der gestartete aktuelle
Build behielt nach der fortgesetzten Regionensynchronisierung 366.109
Contract-Itemzeilen; eine begrenzte Live-Fortsetzung füllte bereits für 978
Verträge beziehungsweise 6.875 Itemzeilen offizielle Blueprintdetails. Die
fokussierten 29 Market-Tests bestanden einschließlich Cash-only-Äquivalenz. Der
vollständige isolierte SwiftPM-Lauf bestand 308 Tests in 25 Suites; der native
unsigned Xcode-Debug-Build war erfolgreich.

Offen: Die große bestehende Blueprint-Detailwarteschlange ist nicht als
vollständig abgearbeitet behauptet. Reale Langzeit-CPU/RSS-, VoiceOver- und
In-game-Vergleiche repräsentativer LP-/BPC-Angebote bleiben Owner-Evidence.

## 9. August 2026 – CPU-Rückfall der öffentlichen Verträge korrigiert

Ziel: Den nach der Blueprint-Nachpflege erneut auftretenden CPU-Rückfall im
öffentlichen Vertragsindex beseitigen, ohne bestehende Vertragsdaten, echte
Fehlerzustände oder bereits geladene Runs/ME/TE zu verlieren.

Entwicklung:

- aktuelle Crashdiagnosen, den seit der letzten Stabilisierung geänderten
  Store-/Indexer-Pfad und die befüllte Produktionsdatenbank read-only geprüft;
- als neue Lastquelle die v1-Migration bestätigt, die sämtliche erkannten
  älteren Blueprintverträge in die normale ESI-Detailwarteschlange gestellt
  hatte;
- den unbeschränkten Bestandsabruf entfernt und eine einmalige transaktionale
  Reparatur ergänzt: Nur unberührte v1-Einträge mit vorhandenem Blueprintitem,
  ohne Itemfehler und weiterhin ohne Runs/ME/TE werden wieder `ready`;
- bereits erfolgreich aktualisierte Verträge sowie echte `pending`-Fehlerfälle
  bleiben unverändert; unbekannte alte Blueprintdetails bleiben ehrlich
  unbekannt;
- fokussierte Migrationsregression und Dokumentations-/Handoff-/Acceptance-
  Nachweise ergänzt.

Ergebnis: Die 93-MiB-Produktionsdatenbank enthielt read-only 49.204 Verträge,
368.542 Itemzeilen und 15.133 wartende Verträge. 15.132 davon entsprachen exakt
den unberührten v1-Nachpflegekandidaten; nur ein wartender Vertrag trug einen
echten Fehler. Der korrigierte Store startet für bestehende Blueprintzeilen
keinen Massenabruf mehr und repariert diese Kandidaten beim nächsten Öffnen,
ohne die Datenbank während dieser Diagnose vorab zu verändern. Nach dem
3. August lag kein neuer App-`.ips`-Bericht vor; belegt ist daher der neue
Dauerlastpfad, nicht ein neuer Crash-Stack.

Prüfung: Striktes Swift-Format für Store und Public-Contract-Tests bestand. Der
isolierte fokussierte Lauf baute App und Tests und bestand 23 Public-Contract-
Tests einschließlich der Unterscheidung zwischen unberührtem v1-Kandidaten und
echtem wartendem Fehlerfall. Der vollständige isolierte SwiftPM-Lauf bestand
310 Tests in 25 Suites; die unsigned native Xcode-Aktion bestand 296 Core-Tests
in 22 Suites. Die exakte Reparatur auf einer temporären SQLite-Sicherung behielt
368.542 Itemzeilen, ließ nur den einen echten Fehlerfall `pending` und bestand
`PRAGMA quick_check`. Suite-Links und Diff-Whitespace bestanden ebenfalls.

Offen: Der korrigierte Build muss gegen die befüllte Datenbank neu gestartet
und bis zum Idle-Zustand mit realer CPU/RSS-Messung beobachtet werden. Ein neuer
`.ips`-Bericht wäre weiterhin getrennt von einem CPU-bedingten UI-Stall oder
erzwungenen Beenden auszuwerten. Alte Zeilen ohne Runs/ME/TE bleiben bis zu
einem regulären neuen Detailimport unkalkulierbar.

## 9. August 2026 – Kombinierte Filter im Geführten Produktionslabor

Ziel: Die bereits im Main-Hub-Chancenbereich vorhandenen Produktfilter auch im
getrennten experimentellen Planungsweg verfügbar machen, ohne Berechnungsregeln
oder den etablierten Planner zu verändern.

Entwicklung:

- das Geführte Produktionslabor um exakte Kategorie-/Gruppenfilter,
  Produktfamilien, Tech I/II/III, Faction, Storyline,
  sonstige/nicht klassifizierte Produktion und Loyalty-Store-BPC erweitert;
- dieselbe lokale Filterkomposition auf den gespeicherten Main-Hub-Chancen und
  auf den Ergebnissen der aktiven SDE-Fertigungssuche angewendet;
- SDE-Suchergebnisse um faktische Blueprint-, Kategorie-, Gruppen-, Meta- und
  Tech-Metadaten ergänzt; fehlende Klassifikation bleibt ausdrücklich
  unbekannt/sonstig und wird nicht aus dem Namen geraten;
- Filterwechsel vom Netzwerk getrennt. Nur die vorhandene ausdrückliche
  LP-Katalogaktualisierung ruft ESI auf;
- deutsche und englische Zustände sowie Architektur, Handoff und
  Acceptance-Evidence aktualisiert.

Ergebnis: Der experimentelle Planer kann seine vollständige Gewinnrangfolge
jetzt mit denselben kombinierbaren fachlichen Kriterien wie die
Main-Hub-Chancen eingrenzen. Auswahl, ISK-Limit, Runs sowie die vorhandenen
Produktions- und Gewinnberechnungen bleiben unverändert und sitzungsgebunden.

Prüfung: 37 fokussierte Market-/SQLite-Tests und der vollständige SwiftPM-Lauf
mit 310 Tests in 25 Suites bestanden. Der unsigned native Xcode-Debug-Build war
erfolgreich. Im gestarteten deutschen Build zeigte die ungefilterte Auswahl
3.970 Möglichkeiten, **Schiffe + Faction** 113 und zusätzlich
**Loyalty Store BPC** 87; die Filter wechselten lokal und wurden danach
zurückgesetzt.

Offen: Repräsentative Faction-/LP-BPC-Ergebnisse müssen noch mit EVE verglichen
werden. Langzeit-CPU/RSS, Tastaturbedienung, VoiceOver und Owner-Abnahme bleiben
separate Nachweise.

## 9. August 2026 – Gemeinsame Chancenfilter und Tagesbedarfshistorie

Ziel: Die drei voneinander getrennten Bedienflächen im Main-Hub-Chancenbereich
zusammenführen und belastbare Tagesbedarfswerte über mehrere Tage erhalten,
ohne Produktions-, Kosten- oder Gewinnlogik inhaltlich zu verändern.

Entwicklung:

- die Reiter Einfaches Profil, Kostenschema und Erweiterte Filter durch eine
  gemeinsame, standardmäßig geöffnete und als Ganzes einklappbare Fläche mit
  acht adaptiven Karten ersetzt;
- Besitz, Baupläne, Produkt- und Produktionsfilter, Katalog-/Ergebnisfilter,
  Runs/ME/TE, Blueprintumlage und Materialeinkaufsgrenze an ihre bestehenden
  Zustände und Projektionen gebunden;
- das exakte Main-Hub-Nachfrage-Ledger auf Schema v4 erweitert und pro UTC-Tag
  den letzten gültigen Stand für höchstens 30 Tage erhalten;
- Vortag, Durchschnitt bekannter Tage, Anzahl belegter Tage und ungefähre
  Veränderung als eingefrorene Zeilenwerte ergänzt; fehlende Tage und Typen
  bleiben unbekannt statt null;
- die vollständigen Tageswörterbücher auf das kompakte Nachfrage-Ledger
  begrenzt, damit der große Chancen-Snapshot sie nicht dupliziert;
- deutsche und englische Darstellung sowie Architektur, Handoffs und
  Acceptance-Evidence aktualisiert.

Ergebnis: Alle Einstellungen des Main-Hub-Chancenbereichs sind im unveränderten
Menüweg gemeinsam erreichbar. Neue gültige Aktualisierungen bauen eine
faktische Tageshistorie auf; die bestehende aktuelle Tagesbedarfs- und
Gewinnrangfolge bleibt unverändert und nutzt weiterhin die rollierende
konservative Untergrenze.

Prüfung: Der fokussierte Market-Lauf bestand 32 Tests und der vollständige
SwiftPM-Lauf 312 Tests in 25 Suites. Der unsigned native Xcode-Debug-Build war
erfolgreich. Der finale deutsche Build lud den bestehenden Snapshot mit
3.970/3.970 Chancen, zeigte alle acht Kartengruppen gemeinsam, ließ die Fläche
ohne Ergebnisverlust ein- und wieder ausklappen und wies die noch leere
v4-Historie korrekt als `0 UTC-Tage` aus. Die dabei gefundene
Abwärtskompatibilitätslücke für alte Chancenzeilen wurde behoben, durch einen
eigenen Fixture-Test abgesichert und anschließend live bestätigt. Striktes
Format, beide Lokalisierungen, doppelte Schlüssel, Dokumentationslinks und
Diff-Whitespace bestanden.

Offen: Alte Ledger enthalten keine rekonstruierbaren früheren Tagesstände; ein
realer Vortagsvergleich erscheint erst nach gültigen Beobachtungen an
aufeinanderfolgenden UTC-Tagen. Mehrtägiger Live-Abgleich, Langzeit-CPU/RSS,
Tastatur, VoiceOver und Owner-Abnahme bleiben offen.

## 9. August 2026 – Programmweiter Code- und Performance-Audit

Ziel: Core, UI, Persistenz, ESI, SDE, Assets, Markt, Planner und Tests erneut
auf sichere Verschlankung und messbare Laufzeitverbesserungen prüfen, ohne
Funktionsumfang, Datenzustände oder CCP-/ESI-Sicherheitsregeln zu verändern.

Entwicklung:

- vor jeder Änderung ein vollständiges Archiv einschließlich `.git`,
  uncommittierter und unversionierter Dateien außerhalb des Projekts angelegt;
  das 212.613.263-Byte-Archiv enthält 11.001 Einträge und besitzt SHA-256
  `085bb5dc98b7811ae245b40ebc53e76abd482931f14475ca8dacda90be8d2908`;
- 111 Swift-/SQL-Dateien mit rund 82.000 Swift-Zeilen über Zielzugehörigkeit,
  Sichtbarkeit, modulweiten Referenzgraph, Compiler, Tests sowie bekannte
  Main-Actor-, Datenbank-, ESI- und Markt-Hotpaths geprüft;
- ausschließlich private oder modulinterne Deklarationen entfernt, die im
  vollständigen Ziel samt Tests nur an ihrer eigenen Deklaration vorkamen:
  darunter der abgeschaltete und nie instanziierte `LegacyProfilesView`, zwei
  ersetzte UI-Helfertypen sowie verwaiste Asset-, Profil-, Markt-, Planner- und
  Runtime-Helfer; implizit von `Codable` verwendete `CodingKeys` blieben
  ausdrücklich erhalten;
- die lokale Public-Contracts-SQLite-Verbindung wiederverwendet vorbereitete
  Schreibstatements und setzt Bindings nach jeder Ausführung zurück;
  Abfragespaltennamen werden einmal je Statement statt für jede Ergebniszeile
  erneut dekodiert;
- den einzigen `try!`-Pfad des Markt-Nachfrage-Ledgers durch einen
  `rethrows`-Vertrag ersetzt, sodass der nicht abbrechbare Aufruf ohne
  erzwungenen Fehlerausstieg bleibt und der Hintergrundpfad weiterhin
  kooperativ abbrechbar ist;
- aktuelle Laufzeitbeschreibung und Optimierungsplan ergänzt. Die 201
  Kommentarzeilen in den Swift-Quellen wurden nicht pauschal entfernt, weil sie
  gemessen kein Mengen- oder Laufzeitproblem darstellen und überwiegend
  Sicherheits-, Migrations- und Zustandsinvarianten erklären.

Ergebnis: Der identische isolierte Import von 10.000 synthetischen Verträgen
sank von 0,139462833 auf 0,059020959 Sekunden, also um rund 57,7 Prozent. Die
Optimierung betrifft die lokale Übernahme und Suche; ESI-Parallelität,
Abstände, Pagination, Cache, Retry, Fehlerbudget, WAL, Transaktionen und
unbekannte/partielle Zustände bleiben unverändert. Die erneute Referenzprüfung
findet keine weitere nur einmal vorkommende private Deklaration; die einzige
Ausnahme ist das für `Codable` notwendige `CodingKeys`.

Prüfung: Der unveränderte Ausgangsstand bestand 312 Tests in 25 Suites. Nach
der Änderung bestanden der vollständige isolierte SwiftPM-Lauf mit 313 Tests
in 25 Suites, das getrennte EVEStaticDataKit mit 6 Tests und die unsigned native
Xcode-Aktion mit 299 Core-Tests in 22 Suites (`** TEST SUCCEEDED **`). Der
10.000-Verträge-Test prüft neben der Zeit alle gespeicherten Zeilen. Striktes
Swift-Format der geänderten Swift-Dateien, `git diff --check` sowie statische
Suchen nach `try!`, `fatalError`, synchronem Main-Queue-Warten und blockierenden
Waits bestanden.

Offen: Die Messung ist synthetisch und isoliert. Ein vollständiger Live-ESI-
Erstimport, ein mehrstündiger Lauf mit befüllter Produktionsdatenbank und
Vorher-/Nachher-CPU/RSS, laufende UI-Reaktionszeit, Tastatur, VoiceOver sowie
Owner-Abnahme wurden nicht durchgeführt. SDE-Retention und jede Löschung alter
lokaler Kataloge bleiben Punkt 6 und benötigen weiterhin eine separate
Vorschau und Bestätigung.

## 9. August 2026 – Main-Hub-Schnellfilter und Erklärhilfen

Ziel: Die Main-Hub-Chancenoberfläche auf die für den Vergleich nötige
Run-Eingabe reduzieren, Chancen nach dem durchschnittlichen Tagesbedarf
schnell eingrenzen und Herkunft sowie Lesbarkeit aller zentralen Kennzahlen
erklären.

Entwicklung:

- ME und TE aus Szenariokarte und Chancentabelle entfernt; jeder manuelle oder
  automatische neue Chancenlauf normalisiert alte Einstellungen auf eine
  neutrale 0/0-Basis ohne Forschungsbonus, während konkrete Produktion und
  gespeicherte Altmodelle ihre ME-/TE-Verträge behalten;
- einen persistenten lokalen Mindestfilter für den bekannten mehrtägigen
  durchschnittlichen Tagesbedarf ergänzt; `0` ist aus, positive Schwellen
  schließen unbekannte Werte ausdrücklich aus;
- Klartext-Hoverhilfen für Besitz, Baupläne, Produkte, Produktionsklasse,
  Katalog, Ergebnis, Szenario und Kosten/Budget sowie genaue Formelhilfen für
  Tagesbedarf, Kosten, Erlös, Verkaufssteuer, Brokergebühr, Gewinn, tägliches
  Gewinnpotenzial, ROI, ISK/h und ISK/m³ ergänzt;
- Ganzzahlen und ISK-Werte im Chancenbereich an die gewählte App-Sprache
  gebunden und gruppiert; deutsche Anzeigen und Eingaben verwenden damit
  automatisch Punkte als Tausendertrennzeichen;
- deutsche und englische Lokalisierung, Domänentests und die laufende
  Dokumentation erweitert.

Ergebnis: Die Main-Hub-Chancen zeigen keine missverständliche ME-/TE-Gruppe
mehr. Runs bleiben die einzige Szenariogröße; der Tagesbedarfsdurchschnitt ist
sofort lokal filterbar, Beträge sind gruppiert lesbar und die Herkunft jeder
zentralen Wirtschaftskennzahl ist per Hover zugänglich.

Prüfung: Der isolierte fokussierte Market-Lauf bestand 34 Tests in einer Suite;
der vollständige isolierte SwiftPM-Lauf bestand 316 Tests in 25 Suites. Die
native, unsignierte macOS-Xcode-Testaktion bestand weitere 301 Tests in 22
Suites mit `** TEST SUCCEEDED **`. Striktes Swift-Format, beide
Lokalisierungsdateien, die Prüfung auf doppelte Lokalisierungsschlüssel sowie
der abschließende Diff-Whitespace-Check bestanden ebenfalls.

Offen: Live-ESI-Kompatibilität wurde durch diese lokale UI-/Projektionsänderung
nicht erneut geprüft. Laufende App, Hover-Verzögerung, Tastatur, VoiceOver und
Owner-Abnahme bleiben getrennte Nachweise.

## 10. August 2026 – Main-Hub-Zielstückzahl statt Ein-Run-Szenario

Ziel: Chancen und den zugehörigen Produktionsbaum nicht auf einen einzelnen
Run beschränken, sondern eine frei erhöhte Stückzahl des fertigen Produkts
kosten- und gewinnwirksam planen.

Entwicklung:

- die persistente Main-Hub-Szenarioeingabe von Runs auf eine positive,
  sprachabhängig gruppierte Zielstückzahl bis zur bestehenden Planner-Grenze
  von einer Milliarde Stück umgestellt;
- pro Produkt die nötigen vollständigen Blueprint-Runs mit Aufrundung aus der
  SDE-Ausgabemenge je Run abgeleitet und Ziel, Runs sowie tatsächliche Ausgabe
  getrennt gehalten;
- den aufgeklappten Produktionsbaum ebenfalls auf eine direkte Zielstückzahl
  umgestellt; er zeigt vor der Neuberechnung abgeleitete Runs und tatsächliche
  Ausgabemenge;
- Legacy-Snapshots bleiben dekodierbar, aber jeder neue manuelle oder
  automatische Main-Hub-Lauf verwirft den alten Run-Override und verwendet die
  Zielstückzahl mit der neutralen ME-/TE-Basis;
- deutsche und englische Erläuterungen, Domänentests, Architektur-, Handoff-
  und Anwenderdokumentation aktualisiert.

Ergebnis: Eine Zielstückzahl von beispielsweise `3` bei einer SDE-Ausgabe von
`2` je Run plant `2` Runs und `4` tatsächlich produzierte Stück. Materialien,
Installation, Dauer, beide Logistikwege, Erlös und Gesamtgewinn beziehen sich
auf diese vollständige Charge.

Prüfung: Der fokussierte isolierte Market-Lauf bestand 34 Tests in einer Suite.
Der vollständige isolierte SwiftPM-Lauf bestand 331 Swift-Testing-Tests in 25
Suites sowie zwei XCTest-Fälle. Die native, unsignierte macOS-Xcode-Testaktion
bestand 313 Tests in 22 Suites mit `** TEST SUCCEEDED **`. Striktes
Swift-Format, beide Lokalisierungsdateien, die Prüfung auf doppelte
Lokalisierungsschlüssel sowie der Diff-Whitespace-Check bestanden ebenfalls.

Offen: Eine laufende visuelle Prüfung der gruppierten Mengeneingabe, der
Stepper, der Batch-Überschussanzeige, Tastatur und VoiceOver sowie die
Owner-Abnahme wurden noch nicht durchgeführt. Live-ESI-Daten waren für diese
lokale Szenarioänderung nicht erforderlich und wurden nicht abgerufen.

## 9. August 2026 – Öffentliche Verträge außerhalb der Liste steuerbar

Ziel: Die minutenlang als blockierend erlebte Navigation in den Bereich
**Öffentliche Verträge** vermeiden, den mehrtägigen Erstimport ohne Öffnen der
Liste starten können und Fortschritt sowie sicheres Pausieren bei einem
Bereichswechsel erreichbar halten.

Entwicklung:

- eine dauerhaft sichtbare Contract-Steuerkarte in der Navigationsseitenleiste
  ergänzt; sie trennt Vorbereitung, Fehler mit Wiederholung, unvollständigen
  Erstimport, laufenden Hintergrundimport, sicheres Anhalten, geplante
  Fortsetzung und aktuellen Stand;
- Start/Fortsetzung und Pause aus dem Lebenszyklus der Vertragsansicht gelöst;
  die gemeinsame Runtime hält den resumierbaren Task, sodass ein Bereichswechsel
  ihn nicht beendet;
- auch ausdrücklich manuell gestartete mehrtägige Contract-Läufe nach dem Start
  auf Utility-Task- und begrenzte ESI-Hintergrundpriorität gelegt; Paging,
  zwei Detailworker, Request-Abstände, Cache, Retry, Fehlerbudget und sichere
  Teilzustände bleiben unverändert;
- einen sichtbaren Zustand für kooperatives Anhalten ergänzt und den roten
  Erstimporthinweis um freie Navigation sowie die Steuerung in der Seitenleiste
  erweitert;
- deutsche und englische Texte, Acceptance- und Handoff-Verträge aktualisiert.

Ergebnis: Der Contract-Import kann jetzt aus der Seitenleiste gestartet oder
fortgesetzt werden, ohne die Ergebnisliste zu öffnen. Während er läuft, bleiben
Fortschritt und Pause außerhalb des Detailbereichs erreichbar; der Import nutzt
die niedrig priorisierte Hintergrundspur und bleibt nach Navigation erhalten.

Prüfung: Der produktive 93-MiB-Contract-Store wurde ausschließlich lesend
geprüft: `quick_check = ok`, 114 Regionen, 49.193 Verträge, 358.045 Items,
11.241 Typen und 667 ausstehende Detailverträge. Die beiden Facet-Abfragen
benötigten zusammen rund 2,16 Sekunden und erklären damit keine minutenlange
Main-Thread-Sperre. Striktes Swift-Format und beide Lokalisierungskataloge
bestanden. Ein erster fokussierter SwiftPM-Lauf wurde durch eine zeitgleiche,
fremde Änderung an `MarketBrowserTests.swift` abgebrochen; nach stabilem Stand
bestanden 24 Public-Contracts-Tests, sieben Runtime-/UI-Zustandstests und der
vollständige SwiftPM-Lauf mit 316 Tests in 25 Suites.

Offen: Ein mehrstündiger Lauf der gebauten App mit aktivem Import, gemessener
Menüreaktionszeit, CPU/RSS, Tastatur, VoiceOver, Hell/Dunkel und ausdrücklicher
Owner-Abnahme bleibt erforderlich. Die vorhandene Produktionsdatenbank wurde
nicht verändert und es wurde kein Live-ESI-Import gestartet.

## 9. August 2026 – Lokale Vertragsaktualisierung blockiert die Oberfläche

Ziel: Den nach der ersten UI-Entkopplung erneut beobachteten vollständigen
Bedienverlust während eines laufenden Public-Contracts-Imports anhand der
Laufzeitdaten eingrenzen und die lokale Schreiblast sowie Stopp-Latenz senken.

Entwicklung:

- das bereitgestellte Xcode-Bild ausgewertet: etwa 103 Prozent CPU,
  268,8 MiB Speicher, 33,6 MiB/s Datenträger und 0 KB/s Netzwerk; der zufällige
  Stopp in `CFStringAppendFormat` mit `SIGTERM` ist ohne neuen `.ips`-Bericht
  kein belegter Crash-Stack und wurde nicht als Quellursache interpretiert;
- den produktiven Store erneut ausschließlich lesend geprüft: alle 114 Regionen
  waren frisch, 49.196 Contracts und 362.688 Items lagen vor, nur sechs
  Detailverträge waren noch ausstehend; der blockierende Lauf hatte somit
  fachlich weitergearbeitet und vor allem lokale Arbeit erzeugt;
- Contract-Upserts um einen nullsicheren Vergleich aller fachlichen Felder
  ergänzt, sodass ein identischer Vertrag nicht allein wegen eines neuen
  Beobachtungszeitpunkts erneut in SQLite und das WAL geschrieben wird;
- einen Revalidierungspfad ergänzt: Nur wenn jede Regionsseite mit
  `304 Not Modified` bestätigt wurde, werden ausschließlich Regionsfrische und
  nächste Abrufzeit aktualisiert. Der ESI-Transport bewahrt dabei die gecachte
  Seitenzahl, wenn eine 304-Antwort `X-Pages` auslässt;
- die transaktionalen Mengenloops prüfen vor Beginn und alle 128 Zeilen auf
  Abbruch; die offene Region wird bei Stopp zurückgerollt. Der Runtime-Task
  verwendet nun Background- statt Utility-Priorität. Paging, Abstände,
  Parallelitätsgrenzen, Retry, Fehlerbudget und unbekannte/partielle Zustände
  bleiben erhalten;
- laufende Dokumentation, Architektur, Acceptance und Handoffs aktualisiert.

Ergebnis: Unveränderte regionsweite Aktualisierungen erzeugen nicht mehr für jede
bereits bekannte Vertragszeile einen SQLite-Update. Eine echte 304-Bestätigung
schreibt überhaupt keine Contract- oder Itemzeile. Echte Änderungen und
Löschungen bleiben transaktional, lassen sich aber deutlich früher sicher
stoppen; die Arbeit konkurriert mit geringerer Systempriorität um CPU und I/O.

Prüfung: Die aktuelle offizielle ESI-Dokumentation bestätigt, dass eine 304 bei
passendem ETag unveränderte Daten bedeutet, `X-Pages` die Seitenzahl trägt und
`Last-Modified` bei einer paginierten Repräsentation konsistent sein soll. 66
fokussierte ESI-/Transporttests in drei Suites und 26 Public-Contracts-Tests
bestanden. Darunter belegen neue Fixtures den erhaltenen Seitenzähler nach 304,
die reine Regionsrevalidierung und das ausbleibende Update eines identischen
Contract-Datensatzes. Der isolierte 10.000-Contracts-Test benötigte rund
0,08 Sekunden. Der vollständige isolierte SwiftPM-Lauf baute Core und App und
bestand 319 Tests in 25 Suites. Striktes Swift-Format und Diff-Whitespace
bestanden.

Offen: Die geänderte App wurde noch nicht mit dem gefüllten Produktionsstore
gestartet. Reale Menüreaktionszeit, CPU/RSS, Datenträgerlast, Stopp-Latenz,
Tastatur, VoiceOver und ausdrückliche Owner-Abnahme bleiben getrennte
Laufzeitnachweise. Die vorhandene Produktionsdatenbank wurde nicht verändert.

## 9. August 2026 – Vertragssuche wartet auf das fertig getippte Wort

Ziel: Verhindern, dass die lokale Suche der öffentlichen Verträge bei normaler
Worteingabe nach fast jedem Buchstaben eine vollständige SQLite-Abfrage startet.

Entwicklung:

- den vorhandenen SwiftUI-Suchpfad geprüft: Die Suchidentität brach ältere
  Tasks korrekt ab, die Wartezeit von nur 250 Millisekunden lief zwischen
  normalen Tastendrücken jedoch häufig bereits ab;
- die Tipp-Pause auf 700 Millisekunden erhöht. Jede Änderung an Suchtext,
  Kategorie, Gruppe oder Vertragsseite erzeugt weiterhin eine neue Identität
  und bricht den wartenden vorherigen Task ab;
- die Eingabetaste als ausdrücklichen Sofortstart ergänzt. Der Auftrag friert
  Suchtext, Kategorie, Gruppe und Vertragsseite ein, statt diese Werte erst
  später erneut aus der View zu lesen;
- einen lokalisierten Bedienhinweis, eine deterministische Policy-Regression
  sowie Hauptdokumentation, Acceptance und Handoff ergänzt.

Ergebnis: Beim normalen Schreiben eines Worts läuft erst 700 Millisekunden nach
dem letzten Tastendruck eine Suche. Return sucht ohne Wartezeit. Bereits
laufende ältere Abfragen behalten den vorhandenen Generationenschutz und dürfen
neuere Ergebnisse nicht überschreiben.

Prüfung: Der fokussierte App-Lauf baute die App und bestand acht Runtime-/UI-
Zustandstests. Der vollständige isolierte SwiftPM-Lauf baute Core und App und
bestand 320 Tests in 25 Suites. Striktes Swift-Format, beide
Lokalisierungskataloge und Diff-Whitespace bestanden.

Offen: Reales Tippgefühl, Return-Fokus, VoiceOver und Owner-Abnahme wurden in
der laufenden App noch nicht geprüft. Es wurden keine Produktionsdaten und
keine ESI-Regeln verändert.

## 10. August 2026 – Rekursive Nachkalkulation vergessener Produktion

Ziel: Eine nicht oder nur teilweise getrackte EVE-Produktion nachträglich aus
fertigen Gegenständen und Mengen vollständig kalkulierbar machen.

Entwicklung:

- einen Parser für einfache `Gegenstand Menge`-Zeilen und vollständige
  tabulatorgetrennte EVE-Gegenstandszeilen ergänzt; deutsche EVE-Zahlen werden
  erkannt, Gruppe, angezeigtes Volumen und ungefährer ISK-Wert bleiben
  nicht-authoritative Referenz;
- einen eigenen etablierten Navigationsbereich **Rekursive Kalkulation**
  ergänzt, ohne Planner-Entwurf, aktiven Plan oder Produktionsübersicht zu
  verändern;
- alle herstellbaren Zwischenprodukte für diese Rekonstruktion ausdrücklich
  auf Produktion gesetzt, während faktischer Warehouse-Bestand, Schutzmengen
  und aktive Reservierungen weiterhin zuerst berücksichtigt werden;
- nach der ersten Graphauflösung pro normalem Blueprint-Bauschritt die manuelle
  Auswahl **BPC verwendet** oder **BPO verwendet** sowie vorhandene belegte
  Besitz-, Kopier-, Erfindungs-, Contract- und LP-Quellen angeboten. Verbrauchte
  BPC-/Aktivitätskosten und BPO-Umlagen werden ausdrücklich eingegeben;
  Reaktionen erhalten keine erfundene BPO/BPC-Auswahl;
- die Routen Main Hub → Home Hub und Main Hub → Home Hub → Main Hub über die
  vorhandenen Planner-Logistikregeln getrennt ausgewiesen; fehlende Blueprint-,
  Markt-, Volumen-, Tarif- oder Installationswerte bleiben unverfügbar;
- deutsche/englische Lokalisierung, Architektur, Handoff, Acceptance und
  Hauptdokumentation aktualisiert.

Ergebnis: Mehrere importierte Endprodukte werden als ein gemeinsames rekursives
Szenario berechnet. Gemeinsame Zwischenprodukte, Warehouse-Zuordnung,
Blueprintkosten und Logistik werden deshalb nicht als voneinander unabhängige
Einzelkalkulationen doppelt geschätzt. Der eingefügte ungefähre EVE-Wert wird
nicht als Kostenersatz verwendet.

Prüfung: Der fokussierte Importlauf baute Core und App und bestand 15 Tests.
Der vollständige isolierte SwiftPM-Lauf baute Core und App und bestand 325 Tests
in 25 Suites. Der native unsigned Xcode-Lauf bestand 309 Core-Tests in 22
Suites. Striktes Swift-Format, beide Lokalisierungskataloge, doppelte
Lokalisierungsschlüssel und Diff-Whitespace wurden geprüft.

Offen: Kein Live-ESI-Abruf, keine Produktionsdatenänderung und keine visuelle
Abnahme wurden durchgeführt. Vergleich mit tatsächlich vergessenen EVE-Jobs,
Home-Structure-Zugriff, große Mehrproduktlisten, CPU/RSS, Tastatur, VoiceOver,
helle/dunkle Darstellung und Owner-Abnahme bleiben getrennte Laufzeitnachweise.

### Nachtrag: Gruppenregeln für Blueprintquelle sowie ME/TE

Nach dem ersten Betriebshinweis wurde die Einzelkonfiguration reduziert:

- jeder produzierte Knoten behält nun SDE-Kategorie und SDE-Gruppe;
- oberhalb der einzelnen Blueprintzeilen lassen sich BPO/BPC sowie ME/TE für
  eine vollständige EVE-Gruppe setzen;
- ME/TE werden als produktbezogene `IndustryProductionEfficiency` in die
  erneute rekursive Planung gegeben und bleiben pro Blueprint überschreibbar;
- Reaktionen werden korrekt als Formeln ohne ME/TE behandelt. Die sichtbare,
  standardmäßig aktive Annahme „alle Reaktionsformeln vorhanden“ erzeugt eine
  ausdrückliche 0-ISK-Formelkostenallokation, lässt sich abschalten und ist
  keine aus Assets abgeleitete Besitzbehauptung;
- deutsche und englische Bedienungstexte sowie Architektur-, Handoff- und
  Acceptance-Dokumentation wurden entsprechend aktualisiert.

Prüfung: 16 fokussierte Production-Input-Tests und 21 fokussierte
Industry-Planner-Tests bestanden. Der vollständige isolierte SwiftPM-Lauf baute
Core und App und bestand 328 Tests in 25 Suites. Der native unsignierte
Xcode-Lauf baute die App und bestand 312 Core-Tests in 22 Suites. Striktes
Swift-Format, beide Lokalisierungsdateien, doppelte Lokalisierungsschlüssel,
Suite-Links und Diff-Whitespace wurden geprüft. Visuelle Bedienung, VoiceOver
und Owner-Abnahme bleiben offen.

### Nachtrag: Kontrollierte Übernahme ins Produktionsbuch

Ziel: Aus derselben rekursiven Nachkalkulation die fehlenden Zeilen des
Produktionsbuchs ergänzen, ohne aktuelle Marktwerte als historische Ist-Werte
auszugeben oder gemeinsame Kosten mehrfach anzusetzen.

Entwicklung:

- nach der Kalkulation eine zeilenweise Vorschau je importiertem Endprodukt mit
  Units, Runs, Produktionssystem, Material, Installation, Logistik,
  Blueprintkosten, Verkaufssteuer, Brokergebühr, Produktionskosten und
  Verkaufspreis ergänzt;
- die Route in einen unveränderlichen Produktionsbuch-Snapshot eingefroren:
  Main → Home verwendet Home-Hub-Listed-Preis und dortige Gebühren, Main → Home
  → Main verwendet Main-Hub-Listed-Preis und addiert die Rücklogistik der
  Endprodukte;
- gemeinsame Installations-, Blueprint- und Logistikkosten proportional zu den
  bekannten Materialwerten, ersatzweise gleichmäßig, genau einmal über die
  Endproduktzeilen verteilt; fehlende Werte bleiben unverfügbar;
- einen ausdrücklichen Bestätigungsdialog und eine Sitzungssperre gegen
  versehentliches erneutes Speichern desselben Kalkulationslaufs ergänzt;
- die SwiftData-Zeilen als eine Charge gespeichert; ein Speicherfehler löst ein
  Rollback der gesamten Charge aus;
- Bedienung und Snapshot-Herkunft ausdrücklich als Rekonstruktion mit aktuellem
  Markt- und Gebührenstand gekennzeichnet, nicht als historische Ist-Kosten;
- Core-, UI-, Persistenz-, Handoff-, Acceptance- und Hauptdokumentation sowie
  deutsche und englische Lokalisierung aktualisiert.

Ergebnis: Die rekursive Kalkulation kann jetzt nach Vorschau und Bestätigung
pro eingegebenem fertigem Gegenstand einen Produktionsbucheintrag erzeugen.
Der aktive Planner bleibt unangetastet; die vollständige Kalkulations- und
Preisprovenienz wird mit jeder Zeile eingefroren.

Prüfung: Acht fokussierte Production-Overview-Tests und acht fokussierte
Planner-Persistenztests bestanden. Der vollständige isolierte SwiftPM-Lauf
baute Core und App und bestand 331 Tests in 25 Suites. Der native unsignierte
Xcode-Lauf baute die App und bestand 313 Core-Tests in 22 Suites.
Swift-Format, beide Lokalisierungskataloge, doppelte Schlüssel und
Diff-Whitespace wurden geprüft.

Offen: Es wurden weder Live-ESI/Marktdaten neu verifiziert noch echte
Produktionsbuchzeilen geschrieben. Visuelle Prüfung der Vorschau und des
Bestätigungsdialogs, VoiceOver, große reale Mehrproduktlisten, Vergleich mit
tatsächlich vergessenen EVE-Jobs und Owner-Abnahme bleiben offen.

## 10. August 2026 – Kleine EVE-Itembilder vor aufgelösten Namen

Ziel: Aufgelöste Items in den verschiedenen Arbeitsbereichen schneller visuell
erkennbar machen, ohne Kopierverhalten oder unbekannte Datenzustände zu
verfälschen.

Entwicklung:

- mit `EVEItemIcon` und `EVEItemText` eine gemeinsame SwiftUI-Darstellung aus
  offizieller Type-ID-basierter Bildquelle und dem vorhandenen kopierbaren
  `EVEEntityText` ergänzt;
- kompakte Größen für Tabellen und Ticker, eine normale Zeilengröße sowie eine
  etwas größere Detailgröße festgelegt; Lade- und Fehlerfälle zeigen lokale
  neutrale Platzhalter, während der Itemname sichtbar bleibt;
- aufgelöste Items in Dashboard, Assets/Warehouse, Blueprints, Industry Jobs,
  Planner, Guided Production, Market Browser und Main-Hub-Chancen, Public
  Contracts, Reaktionen, Moon-Analyse, Net Worth und Produktionshistorie auf
  die gemeinsame Darstellung umgestellt; SDE-Sucher, Service-Module und Rigs
  zeigen das gleiche Type-Icon in ihren Auswahlzeilen;
- historische und importierte Namen ohne faktisch verfügbare Type-ID bewusst
  ohne geratenes Bild belassen; Persistenz-, SDE-, ESI- und Kalkulationslogik
  nicht verändert;
- den Darstellungsvertrag unter
  [`Documentation/ITEM_PRESENTATION.md`](Documentation/ITEM_PRESENTATION.md)
  sowie die aktuelle Hauptdokumentation ergänzt.

Ergebnis: In den zentralen Itemlisten und Detailansichten steht nun ein kleines,
noch erkennbares EVE-Type-Icon vor dem Namen. Der Name bleibt über die bestehende
gemeinsame Komponente kopierbar. Bildfehler löschen oder ersetzen keine
Fachdaten und eine fehlende Type-ID wird nicht aus dem Namen erraten.

Prüfung: Der fokussierte SwiftPM-Lauf baute `EVEStaticDataKit`, Core, die
vollständige App und die App-Tests; beide neuen URL-Vertragstests bestanden.
Anschließend bestand der vollständige SwiftPM-Lauf 325 Tests in 25 Suites. Der
erste fokussierte Lauf innerhalb der eingeschränkten Sandbox erreichte wegen
`sandbox_apply: Operation not permitted` noch keinen Manifest-Build; die
freigegebene Wiederholung mit isoliertem Scratch- und Modulcache war
erfolgreich. Die verwendete Type-Icon-Route und die 64-Pixel-Größe wurden mit
der aktuellen offiziellen EVE-Image-Server-Dokumentation abgeglichen.

Eine isoliert gebaute App-Vorschau wurde im dunklen Erscheinungsbild mit den
vorhandenen Dashboard- und Main-Hub-Daten geprüft. Die unterschiedlichen
Itembilder wurden kompakt und erkennbar vor den Namen geladen; Kopier-Buttons,
Zeilenhöhen und Tabellenspalten blieben visuell intakt. Die Vorschau löste
keine manuelle Datenaktualisierung aus.

Offen: Langzeit-CDN-/Cache-Verhalten, Offline- und Fehlerfall, große scrollende
Listen, PNG-Export der Moon-Tabelle, das helle Erscheinungsbild, Tastatur,
VoiceOver und ausdrückliche Owner-Abnahme bleiben getrennte Nachweise.

## 10. August 2026 – Lesbare und angeheftete Main-Hub-Kalkulationsspalten

Ziel: Die optisch zusammenlaufenden Kennzahlen am rechten Rand der
Main-Hub-Kalkulation trennen und die Spaltenüberschriften beim vertikalen
Scrollen dauerhaft sichtbar halten.

Entwicklung:

- zwischen **ISK/h**, **ISK/m³** und **Gruppe** denselben zusätzlichen Abstand
  in Kopf und Datenzeilen ergänzt, sodass Spaltenausrichtung und Sortierziele
  erhalten bleiben;
- den sortierbaren Opportunity-Kopf als native angeheftete Section-Kopfzeile
  aktiviert und mit einem deckenden Hintergrund sowie einer unteren Trennlinie
  versehen;
- den abweichenden lokalen Spaltenkopf des aufgeklappten Build-Baums
  unverändert erhalten; Kalkulation, Sortierwerte, Persistenz und ESI-Verhalten
  wurden nicht geändert;
- die aktuelle Hauptdokumentation an das neue Scrollverhalten angepasst.

Ergebnis: Die drei zuvor schwer unterscheidbaren Spalten sind visuell getrennt.
Beim vertikalen Scrollen bleiben alle anklickbaren Kalkulationsüberschriften
sichtbar und behalten ihre auf-/absteigende Sortierung.

Prüfung: `swift format lint --strict` für die geänderte View und
`git diff --check` bestanden. Der isolierte SwiftPM-Lauf baute Core und die
vollständige App; zunächst bestanden zwei fokussierte App-Tests, anschließend
die vollständige Suite mit 325 Tests in 25 Suites.

Offen: Die visuelle Prüfung in der laufenden App, helle/dunkle Darstellung,
Tastatur, VoiceOver und ausdrückliche Owner-Abnahme bleiben getrennte
Laufzeitnachweise.

## 10. August 2026 – Falsche Produktbilder im Produktionsbuch korrigiert

Ziel: Die im Planner-Produktionsbuch sichtbaren Icons müssen zum gespeicherten
Fertigprodukt gehören und dürfen nicht von einem Material- oder
Zwischenzustandsknoten derselben Planung stammen.

Entwicklung:

- die Type-ID-Auflösung der historischen Zeile auf den letzten produzierenden
  Top-Level-Knoten der zugehörigen Anfrage eingeschränkt;
- die zuvor verwendete erste beliebige Knotenübereinstimmung entfernt, weil sie
  auch Kauf-, Lager- oder Materialknoten auswählen konnte;
- einen Regressionstest mit einem früheren Materialknoten und einem späteren
  produzierten Endprodukt ergänzt;
- Hauptdokumentation und Item-Darstellungsvertrag an die korrigierte fachliche
  Zuordnung angepasst.

Ergebnis: Das Produktionsbuch verwendet für das Bild dieselbe fachliche
Endproduktwahl wie Projektion und Aufzeichnung. Fehlt ein produzierender
Top-Level-Knoten, bleibt das Bild weiterhin bewusst aus, statt eine Type-ID zu
raten.

Prüfung: Der fokussierte Regressionstest bestand. Der vollständige isolierte
SwiftPM-Lauf baute Core und App und bestand 329 Tests in 25 Suites; der native
unsigned macOS-Xcode-Build war erfolgreich. Striktes Swift-Format und
Diff-Whitespace bestanden. Der erste Sandbox-Buildversuch scheiterte nur an
geschützten SwiftPM-/Xcode-Caches; die freigegebenen Wiederholungen mit
isolierten Caches waren erfolgreich.

Eine separat gebaute App-Vorschau wurde im dunklen Erscheinungsbild mit den
fünf vorhandenen historischen Zeilen Avalanche, Orca, salvation, Nomad und bane
geprüft. Alle fünf zeigten nun unterschiedliche, zum jeweiligen produzierten
Endprodukt gehörende Schiffsbilder; Namen, Zeilenhöhe und Tabellenspalten
blieben intakt. Es wurde keine manuelle Aktualisierung ausgelöst.

Offen: Weitere ältere Produktionsstände, das helle Erscheinungsbild, Tastatur,
VoiceOver und ausdrückliche Owner-Abnahme bleiben getrennte Nachweise.

## 11. August 2026 – Kompakte Main-Hub-Filter mit Klickerklärungen

Ziel: Den oberen Main-Hub-Chancenbereich platzsparend in einer Kartenreihe
ordnen, unklare Bauplanfilter erklären und den langen Text unter der
Gegenstandssuche einklappbar machen.

Entwicklung:

- die bisher adaptiv auf mehrere Zeilen umbrechenden Filterkarten durch sieben
  feste Karten in einer horizontal scrollbaren Reihe ersetzt;
- die separate Szenariokarte entfernt und ihre fachlich wirksame Zielmenge als
  kompaktes, erklärbares Feld direkt in den Kalkulatorkopf verschoben, damit
  keine unsichtbare Einstellung die Ergebnisse beeinflusst;
- **Besitz** in **Bauplanbesitz** und **Baupläne** in **Bauplantyp und -quelle**
  präzisiert; Corporation-Hangars dem Besitz und LP-BPCs der Quelle zugeordnet,
  Favoriten in den Ergebnisfilter verschoben;
- jede Kartenüberschrift samt Informationssymbol als vollständige Schaltfläche
  mit ausführlichem, markierbarem Popover umgesetzt. Persönlich, Corporation,
  Nicht im Besitz, Unbekannt, BPO/BPC-Grenzen, LP-Katalog, UND-/ODER-Verknüpfung,
  lokale Filterwirkung und Kostenfolgen werden ausdrücklich beschrieben;
- relevante gelbe Ausrufezeichen für fehlende Produktionsklassenmetadaten sowie
  ungültige Blueprint- oder Materialbudgetbeträge ebenfalls anklickbar gemacht;
- Datengrundlage und längere Erklärung unter der Gegenstandssuche in eine
  persistent ein-/ausklappbare Gruppe verschoben. Fachliche Fehler und
  Warnungen bleiben außerhalb immer sichtbar;
- Main-Hub- und einzelner Produktionsortname innerhalb der Datengrundlage auf
  die gemeinsame kopierbare EVE-Namensdarstellung umgestellt sowie deutsche und
  englische Lokalisierung und Hauptdokumentation aktualisiert.

Ergebnis: Die Filter benötigen nur noch eine Kartenzeile. Ihre Wirkung ist per
Klick statt nur per Hover nachvollziehbar, während die Kalkulationszielmenge am
inhaltlich passenden Ort bleibt und der lange Sucherklärungstext dauerhaft
weggeklappt werden kann.

Prüfung: Striktes Swift-Format, beide Lokalisierungs-Plists, doppelte
Lokalisierungsschlüssel und Diff-Whitespace bestanden. Der isolierte
SwiftPM-Lauf baute Core und die vollständige App; zwei fokussierte App-Tests
und anschließend alle 331 Swift-Testing-Tests in 25 Suites bestanden.

Offen: Horizontales Scrollgefühl, Popoverpositionen, schmale und breite
Fenstergrößen, helle/dunkle Darstellung, Tastatur, VoiceOver und ausdrückliche
Owner-Abnahme bleiben getrennte Laufzeitnachweise.

## 11. August 2026 – Leere Main-Hub-Ansicht nach Tabellenaufbau korrigiert

Ziel: Verhindern, dass der Main-Hub-Chancenbereich nach dem kurzen
Vorbereitungszustand vollständig leer gezeichnet wird, obwohl Daten und
Accessibility-Hierarchie weiterhin vorhanden sind.

Ursache und Entwicklung:

- der Fehler wurde mit dem produktiv gefüllten Snapshot reproduziert: Nach dem
  Aufbau von 2.443 sichtbaren Kandidaten blieb der vollständige Accessibility-
  Baum erhalten, während AppKit nur leere Split-View-Flächen zeichnete;
- die gleichzeitig sichtbaren `tcp_input`-Reset-Zeilen waren nicht ursächlich.
  Das Systemprotokoll zeigte danach erfolgreiche HTTP-200-Anfragen, aber auch
  AppKit-Faults für negative Breiten und Höhen;
- die tatsächliche Überlastung entstand, weil der aufgeklappte Filter- und
  Erklärbereich zusammen mit festen Mindesthöhen des nativen vertikalen
  Split Views mehr Höhe verlangte, als das Fenster bereitstellte. Der
  Kalkulator erhielt dadurch während des dynamischen Wechsels eine ungültige
  Restgeometrie;
- Filter, Status und Datengrundlage liegen jetzt in einem eigenen vertikalen
  Scrollbereich mit einer endlichen, aus der Fensterhöhe abgeleiteten
  Obergrenze. Der Kalkulator behält deshalb stets eine gültige Restfläche;
- Kalkulator und Workbench sowie die beiden unteren Workbench-Spalten werden
  ohne native Split Views anhand endlicher Viewport-Werte deterministisch
  geteilt. Unvereinbare Mindesthöhen und Mindestbreiten entfallen;
- den zweiachsigen Tabellen-`ScrollView` mit angeheftetem Lazy-Section-Kopf
  durch getrennte Achsen ersetzt: außen horizontal, innen vertikal. Der Kopf
  liegt außerhalb des vertikalen Zeilenscrollers und bleibt trotzdem
  horizontal spaltensynchron;
- vorgeschlagene nicht endliche oder negative Viewport-Längen werden auf null
  begrenzt, bevor AppKit sie erhält;
- die kleine horizontale Filterkartenzeile verwendet nun einen normal
  vermessenen, vertikal fest auf seinen Inhalt begrenzten `HStack` statt einer
  trägen, vertikal flexiblen Zeile.

Ergebnis: Der Main-Hub-Chancenbereich bleibt nach dem Aufbau des gefüllten
Snapshots sichtbar. Der Tabellenkopf bleibt beim vertikalen Scrollen sichtbar,
ohne die frühere Kombination aus zweiachsigem Scrollen, angehefteter Section
und unvereinbaren Split-View-Mindestgrößen. Fachwerte, Filterzustände,
Sortierung, gespeicherte Snapshots und ESI-Verhalten wurden nicht verändert.

Prüfung: Der isolierte SwiftPM-Lauf baute Core und die vollständige App. Sechs
fokussierte App-XCTest-Fälle einschließlich negativer, nicht endlicher, sehr
kleiner und gültiger Seiten-, Tabellen-, Workspace- und Workbench-Geometrien
sowie anschließend alle 331 Swift-Testing-Tests in 25 Suites bestanden. Das
isolierte native Xcode-Bundle baute erfolgreich. Mit dem vollständigen lokalen
Snapshot wurden 2.443 von 3.971 Kandidaten sichtbar gezeichnet; drei weitere
Wechsel Dashboard → Main-Hub-Chancen blieben sichtbar. Der Tabellenkopf war
am Anfang und nach `AXScrollToBottom` weiterhin vorhanden. Striktes
Swift-Format und `git diff --check` bestanden. Das System protokolliert während
des Navigationswechsels weiterhin kurz AppKit-Hinweise auf negative Geometrie,
der zuvor daran anschließende leere Renderzustand trat in diesen Läufen jedoch
nicht mehr auf; diese verbliebene Framework-Diagnostik wird deshalb nicht als
vollständig beseitigt dargestellt.

Offen: Die ausdrückliche Owner-Abnahme bleibt nach der automatisierten und
lokalen Laufzeitprüfung getrennt.

## 11. August 2026 – Einzelne Runs und adaptive Main-Hub-Fläche

Ziel: Die globale Zielmenge durch eine zeilenbezogene Run-Eingabe ersetzen,
unnötige Bauplanfilter vorläufig entfernen und den Kalkulator beim Einklappen
der oberen Bereiche automatisch vergrößern.

Entwicklung:

- die globale Zielmengeneingabe aus dem Main-Hub-Kalkulator entfernt und die
  vorhandene Spalte **Runs** je Gegenstand editierbar gemacht;
- eine getrennte Run-Projektion ergänzt, die nur den geänderten Kandidaten aus
  dem gespeicherten Szenario neu berechnet. Sie skaliert Ausgabe, Material,
  Dauer, Installation, Erlös und Gebühren, berechnet anschließend Beschaffung,
  Logistik und Kosten dieser Zeile neu und kennzeichnet die Wiederverwendung
  der erfassten gewichteten Stückpreise ausdrücklich;
- Run-Overrides bewusst nicht in den Trigger der vollständigen
  Kandidatenvorbereitung aufgenommen und bei einem neuen Chancen-Snapshot
  verworfen;
- Bauplanbesitz, Bauplantyp/-quelle und LP-BPC-Quelle aus sichtbaren Filtern und
  Main-Hub-Kandidatenprojektion entfernt, ohne die zugrunde liegenden Daten oder
  andere Programmabläufe zu löschen;
- Favoriten in eine eigene Karte direkt unter den Produktionsklassen verschoben
  und die übrigen Filterkarten in ein breitenadaptives Raster ohne horizontalen
  Kartenscroller gesetzt;
- die Höhe des oberen Filter-/Datengrundlagenbereichs an beide
  Aufklappzustände gebunden, sodass der Kalkulator den frei werdenden Platz
  unmittelbar übernimmt;
- deutsche und englische Texte, Domänen- und Layouttests sowie die laufende
  Dokumentation aktualisiert.

Ergebnis: Eine Run-Änderung betrifft nur das gewählte Item; andere vorbereitete
Chancen werden nicht erneut berechnet. Die Filter nutzen die Fensterbreite,
Favoriten sind fachlich getrennt, und eingeklappte obere Bereiche geben ihre
Höhe an den Kalkulator zurück.

Prüfung: Der isolierte fokussierte Market-Lauf bestand 36 Tests; sieben
fokussierte App-Layout-/Darstellungstests bestanden ebenfalls. Der vollständige
isolierte SwiftPM-Lauf bestand 333 Swift-Testing-Tests in 25 Suites sowie sieben
XCTest-Fälle. Der native, unsignierte Xcode-Build war erfolgreich. Striktes
Swift-Format, beide Lokalisierungs-Plists, doppelte Lokalisierungsschlüssel und
`git diff --check` bestanden.

Das isolierte Xcode-Bundle wurde mit dem vorhandenen vollständigen Snapshot
visuell geprüft: Bauplanbesitz und Bauplantyp/-quelle waren nicht mehr
vorhanden; Favoriten stand direkt unter Produktionsklasse; die Karten brachen
breitenadaptiv ohne eigenen horizontalen Kartenscroller um. Nach dem Einklappen
von Filter und Datengrundlage dockte der Kalkulator unmittelbar oben an. Beim
ersten Kandidaten änderte die Eingabe von einem auf zwei Runs nur diese Zeile:
Menge `200 → 400`, Dauer `38 Min. → 1 Std., 15 Min.`, Kosten `228.950 →
457.901 ISK` und Erlös `2.448.000 → 4.896.000 ISK`; die Kandidatenzahl blieb
`2.446 / 3.971`, die folgenden Run-Felder und Zeilenwerte unverändert. Das
Informationssymbol zur Preis-Snapshot-Grenze war sichtbar und zugänglich.

Offen: Aktuelle Markttiefe wird absichtlich erst durch **Aktualisieren**
geladen. Live-ESI-Prüfung und ausdrückliche Owner-Abnahme bleiben getrennt.

## 11. August 2026 – Eine Runs-Quelle und standortgenaue Blaupausen

Ziel: Die zweite Zielmenge im Produktionsbaum beseitigen und eigene
BPCs/BPOs beziehungsweise öffentliche BPC-Verträge für genau die im
Kalkulator gewählten Runs auswerten.

Entwicklung:

- die editierbaren Runs der Kalkulatorzeile zur einzigen Mengenquelle für den
  zugehörigen Produktionsbaum gemacht; der Baum übernimmt die vollständige
  Ausgabe automatisch und wird bei einer Run-Änderung nur für dieses Item
  verzögert neu geladen;
- das tägliche Gewinnpotenzial auf die verkaufbare Menge der gewählten Charge
  begrenzt: ausreichender Tagesbedarf ergibt höchstens den Chargengewinn,
  geringerer Bedarf reduziert ihn proportional;
- die Blueprint-Bestände weiterhin aus den persönlichen, auch vom
  Blaupausenbereich verwendeten Snapshots gelesen, aber auswählbare BPCs/BPOs
  auf frische Quellen und den eindeutig passenden Produktionsort begrenzt;
- mehrere eigene BPCs am richtigen Ort als gemeinsame Run-Abdeckung
  zugelassen und Charaktere, Kopien, verfügbare Runs und Standort in Auswahl
  und Hilfe sichtbar gemacht;
- einen begrenzten deterministischen Vertragsselektor ergänzt, der nur exakt
  zuordenbare Main-Hub-Einzel-BPC-Verträge verwendet, mehrere Verträge bis zur
  benötigten Run-Zahl kombinieren kann und deren vollständige Preise in die
  strikte Planrechnung übernimmt; Bündel und unvollständige Details bleiben
  ausgeschlossen;
- ungültig gewordene Blueprint-Auswahlen nach einer Mengenänderung auf die
  aktuelle belegte Empfehlung zurückgeführt sowie Lokalisierung, Verträge,
  Tests und laufende Dokumentation aktualisiert.

Ergebnis: Kalkulator und Produktionsbaum verwenden dieselben Runs. Eigene
Blaupausen an anderen oder nicht eindeutig zugeordneten Orten erscheinen nicht
als verfügbar; mehrere passende BPCs oder mehrere eindeutige BPC-Verträge
können die angeforderte Run-Zahl gemeinsam decken. Unbekannte BPC-/BPO-Kosten
bleiben ausdrücklich unverfügbar, sofern sie nicht aus eindeutigen Verträgen
oder einer manuellen Umlage stammen.

Prüfung: Der fokussierte isolierte Market-Lauf bestand 36 Tests und der
fokussierte Industry-Lauf 22 Tests. Der vollständige isolierte SwiftPM-Lauf
bestand 334 Swift-Testing-Tests in 25 Suites sowie sieben XCTest-Fälle.
Striktes Swift-Format, beide Lokalisierungs-Plists, doppelte
Lokalisierungsschlüssel und `git diff --check` bestanden. Der native,
unsignierte macOS-Xcode-Build endete mit `** BUILD SUCCEEDED **`.

Offen: Live-ESI-Vertragsangebote, eine visuelle Prüfung mit realen
Charakter-BPCs/BPOs, VoiceOver und ausdrückliche Owner-Abnahme bleiben
getrennte Nachweise. Eine einzelne konkrete BPC-Instanz wird noch nicht als
persistente Reservierung verbucht; die Auswahl gilt für die geöffnete Sitzung.

## 11. August 2026 – Persistente Chancenfilter und erklärbarer BPO-Standort

Ziel: Die zuletzt verwendeten Main-Hub-Chancenfilter nach einem Neustart
beibehalten und einen vorhandenen, aber nicht auswählbaren BPO/BPC-Bestand
verständlich auflösen.

Entwicklung:

- Suchtext, Produkt- und Produktionsklassen, Favoritenmodus, Kategorie, Gruppe,
  Ergebnisfilter und Filter-Aufklappzustand in der bestehenden lokalen
  App-Defaults-Domäne gespeichert; Tagesbedarf und Materialbudget waren dort
  bereits persistent;
- leere Mehrfachauswahlen als echten gespeicherten Zustand von einer noch nicht
  vorhandenen Einstellung unterschieden und veraltete exakte Kategorie- oder
  Gruppenauswahlen erst nach Laden eines neuen Snapshots gezielt verworfen;
- konkrete beibehaltene Blueprintinstanzen aus frischen, teilweisen oder
  veralteten Quellen wieder auswählbar gemacht, ohne einen nicht-frischen
  Gesamtbestand als vollständig auszugeben;
- den Standort einer Blueprintinstanz über ihren Asset-Wurzelstandort
  aufgelöst, damit BPOs/BPCs in Containern am exakten Produktionsort nicht mehr
  fälschlich herausfallen;
- BPOs und BPCs an anderen Standorten getrennt gezählt und den generischen
  Status **ungeklärt** in diesem Fall durch **Eigenes BPO/BPC an einem anderen
  Standort** samt Verschiebe- und Aktualisierungshinweis ersetzt;
- deutsche und englische Texte, fokussierte Regressionstests und die laufende
  Dokumentation ergänzt.

Ergebnis: Die Main-Hub-Filter stellen den letzten lokalen Zustand wieder her.
Eine faktisch gespeicherte Blaupause am exakten Standort bleibt auch als
gekennzeichneter letzter Bestand auswählbar; ein BPO an einem anderen Standort
wird nicht fälschlich verwendbar, erklärt aber jetzt unmittelbar den nötigen
nächsten Schritt. Die schreibgeschützte Prüfung des aktuellen lokalen Bestands
bestätigte frische Blueprintquellen und für den naheliegenden Industrial-Fall
einen vom konfigurierten Fertigungsstandort abweichenden BPO-Standort.

Prüfung: Der fokussierte isolierte Industry-Lauf bestand 23 Tests einschließlich
der neuen Regression für ein veraltetes BPO in einem Container am exakten
Produktionsstandort. Der vollständige isolierte SwiftPM-Lauf bestand 335
Swift-Testing-Tests in 25 Suites sowie sieben XCTest-Fälle. Der native,
unsignierte macOS-Xcode-Build endete mit `** BUILD SUCCEEDED **`; beide
Lokalisierungsdateien und `git diff --check` bestanden. Striktes Swift-Format
wurde für die drei geänderten Swift-Dateien geprüft.

Offen: Die visuelle Prüfung der wiederhergestellten Filter und der neuen
Standortmeldung, VoiceOver, ein erneuter Live-ESI-Abgleich sowie die ausdrückliche
Owner-Abnahme bleiben manuelle Nachweise. Eine Blaupause muss nach einem
tatsächlichen Standortwechsel weiterhin über Blaupausen und Besitz aktualisiert
werden.

## 2026-08-13 – Drei-Hub-Verkaufsstrategien und Direkthandel im Planner

Ziel: Die Produktionskosten sollten wieder klar von Lagerverbrauch und
Verkaufswegen getrennt werden. Main-, Home- und Koalitions-Hub sollten jeweils
fachlich passende Marktgebühren und Logistikketten erhalten; Home und Coalition
zusätzlich einen gebührenfreien Direkthandel.

Entwicklung:

- vor der Änderung den vollständigen Checkout einschließlich der vorhandenen
  gemischten Nutzeränderungen als
  `/private/tmp/EVE_NEXUS_SIMPLE-backup-2026-08-13-planner-before.tar.gz`
  gesichert und das Archivverzeichnis lesend geprüft;
- `IndustryPlanningContext` und `IndustryPlanSnapshot` um einen getrennten
  Coalition-Marktsnapshot sowie Home-/Coalition-Direkthandel erweitert;
- Main-, Home- und Coalition-Marktwerte parallel und ortsgebunden geladen;
  fehlender oder verbotener Zugriff auf einen sekundären Hub lässt nur dessen
  Strategien unverfügbar;
- den bestehenden Preisvertrag um `directTrade` ergänzt: niedrigster aktueller
  Sell-Order-Preis des exakten Hubs als Referenz, ohne Markttiefenverbrauch,
  EVE-Markt-Verkaufssteuer oder Markt-Brokergebühr;
- Sofortverkauf weiterhin aus vollständig gedeckter Buy-Order-Tiefe mit
  Verkaufssteuer und 0 Brokergebühr berechnet; eingestellten Verkauf weiterhin
  aus dem niedrigsten Sell-Order-Preis mit Verkaufssteuer und Brokergebühr;
  für die ESI-Region `10001004` wird dabei CCPs zusätzlicher Exordium-Aufschlag
  von 5 % auf nicht sofort ausgeführte Orders eingerechnet und durch einen
  eigenen deterministischen Gebühren-Test abgesichert;
- Produktionskosten unverändert aus vollständigem Main-Hub-Materialersatzwert,
  BPC/BPO, Installation und eingehender Materiallogistik gebildet. Main-Verkauf
  ergänzt die Fertigproduktlogistik zurück zum Main Hub, Coalition-Marktverkauf
  die Route zur Coalition-Struktur; Home-Verkauf und beide Direkthandel-Fälle
  ergänzen keine Fertigproduktlogistik;
- Planner-Layout so geordnet, dass Lagerverbrauch direkt unter Kosten steht.
  Verkaufssteuer und Brokergebühr erscheinen genau einmal in der jeweiligen
  Strategiekarte; das doppelte Sammelfeld wurde entfernt;
- deutsche und englische Texte sowie `dokumentation.md`,
  `Documentation/PRODUCTION_BASIS.md`, `Documentation/HANDOFFS.md` und
  `Documentation/ACCEPTANCE.md` aktualisiert.

Ergebnis: Der etablierte Planner zeigt Sofortverkauf und eingestellten Verkauf
am Main Hub sowie Sofortverkauf, eingestellten Verkauf und Direkthandel am Home
und Coalition Hub mit der jeweils zutreffenden Kosten-, Logistik- und
Gebührenzusammensetzung. Unbekannte Markt-, Tarif-, Volumen- oder
Zugriffsinformationen bleiben unbekannt; vertragsspezifische Kosten werden nicht
erfunden.

Prüfung: Das App- und App-Testziel kompilierten im isolierten SwiftPM-Build.
Fokussiert bestanden 23 Industry-, 16 Market-Pricing- und 8
Production-Overview-Tests. Der abschließende vollständige isolierte
SwiftPM-Lauf bestand 337 Swift-Testing-Tests in 25 Suites sowie 7 XCTest-Fälle,
einschließlich des neuen Exordium-Gebührentests. Striktes Swift-Format,
beide Lokalisierungskataloge, Duplikatprüfung und `git diff --check` bestanden.
Ein erster Build im gemeinsam genutzten `.build` wurde wegen einer während des
Linkens veränderten vorhandenen Objektdatei verworfen; der danach vollständig
isolierte Scratch-Build lief sauber. Zwei native, unsignierte Xcode-Versuche
blieben bereits in der lokalen Paketauflösung bei 0 Prozent CPU stehen und
legten kein DerivedData an, auch mit deaktivierter Paketaktualisierung; sie
wurden kontrolliert beendet und nicht als Build-Nachweis gewertet.

Offen: Live ESI/Player-Structure-Zugriff, Abgleich realer Händlergebühren und
Hauling-Tarife, Vertragspreis-/Vertragskostenentscheidung, visuelles Layout,
Tastatur, VoiceOver und ausdrückliche Owner-Abnahme.

## 2026-08-13 – Vertragsreferenz, Routenstatus und Capital-Grenzen

Ziel: Der Direkthandel sollte reale öffentliche Verträge statt Marktorders als
Vergleich verwenden und seine feste Vertragsgebühr berücksichtigen. Jede
Verkaufsstrategie sollte beide Transportrichtungen sichtbar bewerten; zu große
oder im Highsec unzulässige Produkte durften dabei nicht als kostenlos gelten.

Entwicklung:

- vor der Änderung den vollständigen Checkout einschließlich der vorhandenen
  gemischten Nutzeränderungen in
  `/private/tmp/EVE_NEXUS_SIMPLE-backup-2026-08-13-direct-trade-before.tar.gz`
  gesichert und das Archivverzeichnis lesend geprüft;
- einen vollständigkeitsgebundenen `PublicContractReferenceSnapshot` ergänzt,
  der nur exakte, öffentliche Item-Exchange-Angebote mit einem angebotenen Typ,
  ohne angeforderte Position und mit positivem Preis zulässt und nach Stückpreis
  statt Gesamtpreis auswählt;
- Direkthandel vom Markt-Orderbuch getrennt, die feste
  Vertragserstellungsgebühr von 10.000 ISK je Produktvertrag aufgenommen und
  Verkaufssteuer sowie Brokergebühr weiterhin mit 0 ISK ausgewiesen;
- `LogisticsRouteAssessment` mit `calculated`, `notRequired`,
  `manualTransferRequired`, `prohibited` und `unavailable` eingeführt. Jede
  Strategiekarte zeigt Main Hub → Produktion sowie Produktion → Verkaufsort;
  eigenständige Logistikkarten und Logistik in der sichtbaren Kosten-
  Zwischensumme wurden entfernt;
- übergroße Einzelstücke als manuell zu planenden Transport modelliert; bis zur
  manuellen Klärung bleiben Szenariogesamtkosten, Gewinn, Marge und ROI
  unverfügbar;
- die dokumentierte Highsec-Beschränkung für Capital-Schiffe auf den
  Produktionsrückweg zum Main Hub angewendet. Main-Marktverkauf bleibt für die
  betroffenen Capital-Gruppen gesperrt, Home-/Coalition-Verkauf bleibt an
  konfigurierten erreichbaren Orten möglich; Freighter und Jump Freighter sind
  ausdrücklich ausgenommen;
- deutsche/englische Oberfläche sowie `dokumentation.md`,
  `Documentation/PRODUCTION_BASIS.md`, `Documentation/HANDOFFS.md` und
  `Documentation/ACCEPTANCE.md` auf den aktuellen Vertrag gebracht.

Ergebnis: Produktionskosten zeigen Materialwiederbeschaffung, BPC/BPO und
Installation ohne Logistik. Jede Verkaufsstrategie addiert ihre tatsächlich
erforderlichen Routen genau einmal. Der Direkthandel nutzt einen belastbaren
öffentlichen Vertragsvergleich und seine Vertragsgebühr, ohne Marktgebühren zu
erfinden. Unvollständige Vertragsabdeckung, manuelle Transporte und verbotene
Capital-Routen bleiben explizit unverfügbar.

Prüfung: Der isolierte App-Ziel-Build bestand. Neue deterministische Tests
decken niedrigsten Vertragsstückpreis, Ausschluss von Bündeln und
Tauschforderungen, unvollständige/trunkierte Vertragsabdeckung, beide
Logistikrichtungen, übergroße Einzelstücke, Capital-Highsec-Sperre sowie
Freighter-/Jump-Freighter-Ausnahmen ab. Der fokussierte isolierte Lauf bestand
69 Tests in drei Suites. Der vollständige isolierte SwiftPM-Lauf baute Core,
App und App-Tests und bestand 341 Swift-Testing-Tests in 25 Suites sowie 7
XCTest-Fälle. Striktes Swift-Format, beide Lokalisierungskataloge,
Duplikatprüfung und `git diff --check` bestanden. Native Xcode-Evidenz wurde
nicht erneut beansprucht, nachdem die unmittelbar vorherigen Versuche in
diesem Checkout bereits vor der DerivedData-Erzeugung in der lokalen
Paketauflösung stehen geblieben waren.

Offen: Live-Abgleich der Vertragserstellungsgebühr und repräsentativer
öffentlicher Verträge im Spiel, tatsächliche Capital-/Hauling-Routen,
Player-Structure-Zugriff, visuelles Layout, Tastatur, VoiceOver und ausdrückliche
Owner-Abnahme. Dieser Stand wurde durch den nachfolgenden Eintrag zur
universumsweiten Referenz und zur Trennung von Vertragshandel und Direkthandel
fachlich abgelöst.

## 2026-08-13 – Universumsweite Vertragsreferenz und getrennter Vertragshandel

Ziel: Der im gemeldeten Ark-Plan sichtbare Bruttoerlös sollte seine Quelle
eindeutig als Markt oder öffentliche Verträge ausweisen. Direkthandel sollte
den niedrigsten vergleichbaren öffentlichen Vertragspreis im gesamten
importierten Universum verwenden, aber keine Vertrags- oder Marktgebühren
abziehen. Ein tatsächlich veröffentlichter Vertrag sollte als eigene
Verkaufsstrategie mit Vertragskosten berechnet werden. Historische
Coalition-Pläne ohne auswertbare Rückroute durften fehlende Gesamtkosten nicht
als 0 ISK behandeln.

Entwicklung:

- vor der Korrektur den vollständigen gemischten Checkout in
  `/private/tmp/EVE_NEXUS_SIMPLE-backup-2026-08-13-contract-pricing-before.tar.gz`
  gesichert und das Archiv lesend geprüft;
- die Public-Contracts-Projektion um einen vollständigkeitsgebundenen
  universumsweiten Mindeststückpreis ergänzt. Ein optionaler Satz erlaubter
  Regions-IDs ist bereits Teil des Datenvertrags, die spätere Auswahl in den
  Einstellungen bleibt jedoch bewusst offen;
- Home und Coalition jeweils um einen eigenständigen Vertragshandel ergänzt.
  Vertragshandel verwendet die öffentliche Vertragsreferenz, 0 ISK
  Markt-Verkaufssteuer und 0 ISK Markt-Brokergebühr sowie einen je Hub manuell
  bestätigten kombinierten Satz nicht erstattbarer öffentlicher
  Vertragsgebühren. Ein unbekannter Satz hält Nettoerlös und Gewinn
  unverfügbar; eine erstattbare Kaution wird nicht als Kosten behandelt;
- Direkthandel als gebührenfreien Vergleich korrigiert: keine Verkaufssteuer,
  keine Brokergebühr und keine Vertragsgebühr. Damit wurde die zuvor
  angenommene feste 10.000-ISK-Vertragsgebühr entfernt;
- Bruttozeilen und Berechnungsdetails nach Datenquelle getrennt: Markt,
  öffentlicher Vertragsumsatz oder öffentlicher Vertragsvergleich;
- den historischen Fallback für fehlende ausgehende Routen präzisiert. Ein
  alter Plan zeigt weiterhin keine erfundenen Gesamtkosten oder Gewinne und
  fordert nun ausdrücklich zu einer Neuberechnung für Route 2 auf;
- Persistenz rückwärtskompatibel um optionale Vertragshandels-Szenarien und
  Vertragssätze erweitert; deutsche und englische Texte sowie die fachlichen
  Verträge und Akzeptanznachweise aktualisiert.

Ergebnis: Marktstrategien beziehen ihren Bruttoerlös weiterhin aus dem
jeweiligen Hub-Markt. Vertragshandel und Direkthandel beziehen ihre Referenz aus
dem niedrigsten vergleichbaren vollständigen öffentlichen Item-Exchange-Angebot
des importierten Universums. Nur Vertragshandel zieht den manuell bestätigten
nicht erstattbaren Vertragskostensatz ab. Der gemeldete historische
Coalition-Fall bleibt bis zur Neuberechnung ehrlich unverfügbar, statt eine
fehlende Rückroute als kostenlos zu werten.

Prüfung: Fokussiert bestanden 54 Public-Contract- und Industry-Tests in zwei
Suites. Der vollständige isolierte SwiftPM-Lauf baute Core, App und App-Tests
und bestand 343 Swift-Testing-Tests in 25 Suites sowie 7 XCTest-Fälle. Der
native unsignierte Xcode-App-Build bestand. Striktes Swift-Format, beide
Lokalisierungskataloge, die Prüfung auf doppelte Schlüssel und
`git diff --check` bestanden.

Offen: Vergleich repräsentativer öffentlicher Verträge und der aktuellen
öffentlichen Vertragsgebühren im Spiel, UI-Auswahl der erlaubten Regionen,
Live ESI/Player-Structure-Zugriff, Neuberechnung und Sichtprüfung des gemeldeten
Ark-Plans, Tastatur, VoiceOver und ausdrückliche Owner-Abnahme.

## 2026-08-13 – Vorläufige Rentabilität bei manuellem Transport

Ziel: Bei einem über dem Kuriervertragslimit liegenden Produkt wie der Ark
sollten bekannte Produktions- und Routenkosten nicht länger vollständig
verschwinden. Gewinn, Marge und ROI sollten trotz noch unbekanntem manuellem
Transport als klar gekennzeichnete Vorabrechnung sichtbar sein. Der
Vertragshandel sollte den universumsweit niedrigsten öffentlichen
Vertragspreis weiterhin verwenden und auch bei einer noch nicht belegten
persönlichen Vertragsgebühr eine ehrliche Vorabrechnung liefern.

Entwicklung:

- vor der Änderung den vollständigen gemischten Checkout in
  `/private/tmp/EVE_NEXUS_SIMPLE-backup-2026-08-13-manual-route-contract-profit-before.tar.gz`
  gesichert und das Archivverzeichnis lesend geprüft;
- `manualTransferRequired` von einer verbotenen oder anderweitig nicht
  verfügbaren Route getrennt. Produktionskosten und alle berechenbaren
  Teilrouten werden nun als bekannte Szenariokosten summiert; nur der manuelle
  Transport bleibt als zusätzlicher unbekannter Kostenbestandteil offen;
- Gewinn, Marge und ROI für diesen Fall als vorläufige Obergrenzen vor
  Transport berechnet und in Karte, Hilfetext und Berechnungsdetails eindeutig
  so bezeichnet. Verbotene oder anderweitig nicht verfügbare Routen bleiben
  weiterhin vollständig sperrend;
- den universumsweiten Public-Contracts-Mindeststückpreis unverändert als
  Erlösbasis für Vertragshandel und Direkthandel beibehalten. Markt-
  Brokergebühr und Markt-Verkaufssteuer bleiben dort 0 ISK;
- beim Vertragshandel einen fehlenden persönlichen öffentlichen
  Vertragsgebührensatz nicht als 0 ISK behauptet. Stattdessen erscheinen
  Erlös, Gewinn, Marge und ROI bis zur Profilhinterlegung ausdrücklich **vor
  öffentlicher Vertragsgebühr**. ESI stellt weder beim beobachteten Vertrag noch
  für einen hypothetisch neu erstellten Vertrag ein persönliches Gebührenangebot
  bereit;
- deutsche und englische Darstellung sowie `dokumentation.md`,
  `Documentation/PRODUCTION_BASIS.md`, `Documentation/HANDOFFS.md` und
  `Documentation/ACCEPTANCE.md` auf den neuen Vorbehaltsvertrag aktualisiert.

Ergebnis: Ein manueller Transport löscht die wirtschaftliche Vergleichbarkeit
nicht mehr. Die App zeigt die bekannte Kostenbasis als „plus Transportkosten“
und kennzeichnet die daraus berechneten Kennzahlen als Obergrenzen. Beim
Vertragshandel stammt der Bruttoerlös weiterhin aus dem niedrigsten passenden
öffentlichen Vertrag des vollständig importierten Universums; ein bestätigter
Vertragsgebührensatz führt zur endgültigen Netto-Rechnung, ein fehlender Satz
zu einer sichtbar vorläufigen Rechnung statt zu einem erfundenen Gebührenwert.

Prüfung: Der fokussierte isolierte Industry-Lauf bestand 25 Tests. Der
vollständige isolierte SwiftPM-Lauf baute Core, App und App-Tests und bestand
343 Swift-Testing-Tests in 25 Suites sowie 7 XCTest-Fälle. Striktes
Swift-Format, beide Lokalisierungskataloge, Duplikatprüfung,
Dokumentations-Linkprüfung und `git diff --check` bestanden. Der abschließende
native unsignierte Xcode-App-Build bestand ebenfalls.

Offen: Sichtprüfung des gemeldeten Ark-Plans, Eingabe und Vergleich der aktuell
von EVE angezeigten persönlichen öffentlichen Vertragsgebühr, ein realer
manueller Transportpreis, Live ESI/Public-Contracts-Vollständigkeit, Tastatur,
VoiceOver und ausdrückliche Owner-Abnahme.

## 2026-08-13 – Drei Verkaufswege je Hub und Ark-Produktbild

Ziel: Der Planner sollte den getrennten Spieler-Direkthandel vollständig
entfernen und an Main Hub, Home Hub und Koalitions-Hub ausschließlich
Sofortverkauf, eingestellten Marktverkauf und öffentlichen Vertragshandel
zeigen. Jeder Vertragshandel sollte den universumsweit niedrigsten passenden
öffentlichen Vertragspreis und die Vertragsgebühr berücksichtigen. In der
BPC/BPO-Kostenkarte sollte die Ark außerdem als Schiff statt mit einem
unpassenden Typsymbol erscheinen.

Entwicklung:

- vor der Änderung den vollständigen gemischten Checkout in
  `/private/tmp/EVE_NEXUS_SIMPLE-backup-2026-08-13-three-sale-strategies-before.tar.gz`
  gesichert und das Archiv lesend geprüft;
- `directTrade` aus dem Preisvertrag, den neuen Plansnapshots, Berechnungen,
  Karten und Tests entfernt. Alte serialisierte Direkthandelsfelder bleiben als
  unbekannte JSON-Schlüssel lesbar und blockieren das Dekodieren nicht;
- Vertragshandel am Main Hub ergänzt. Ein einziger vollständiger,
  universumsweiter Public-Contracts-Snapshot versorgt Main, Home und Coalition
  mit dem niedrigsten vergleichbaren Stückpreis für exakt einen angebotenen
  Produkttyp ohne angeforderte Positionen oder Bündel;
- den pro Hub hinterlegten, in EVE bestätigten kombinierten nicht erstattbaren
  Vertragsgebührensatz nun auch am Main Hub weitergereicht und vom
  Vertragserlös abgezogen. Markt-Verkaufssteuer und Markt-Brokergebühr bleiben
  dort 0 ISK. Fehlt der persönliche Satz, bleibt die Rechnung ausdrücklich
  vor dieser Gebühr vorläufig;
- die offiziellen CCP-Unterlagen erneut geprüft: Der Support beschreibt den
  öffentlichen Item-Exchange-Ablauf, veröffentlicht aber keine persönliche
  Vertragsgebührenformel. Die dokumentierten Market-Order-Sätze werden deshalb
  nicht als Vertragsgebühr umgedeutet; ESI liefert keine Gebührenvorschau für
  einen hypothetisch neu erstellten Vertrag;
- die BPC/BPO-Kostenzeile auf die offizielle Renderdarstellung des produzierten
  Typs mit offiziellem Icon-Fallback umgestellt. Für die Ark wird damit Typ
  `28850` gerendert. Der Produktname verwendet einen separaten gemeinsamen
  Kopierknopf; nur der Chevron öffnet die Details;
- deutsche und englische Texte sowie `dokumentation.md`,
  `Documentation/PRODUCTION_BASIS.md`, `Documentation/HANDOFFS.md` und
  `Documentation/ACCEPTANCE.md` auf den neuen Dreiervertrag aktualisiert.

Ergebnis: Jeder der drei Hubs besitzt genau die drei gewünschten
Verkaufsstrategien. Der Vertragspreis stammt aus dem vollständigen importierten
Universum, seine bestätigte Vertragsgebühr fließt als eigener Abzug ein, und
keine Marktorder kann stillschweigend als Vertragsreferenz dienen. Die Ark-
Kostenzeile verwendet die Schiffsdarstellung und bleibt kopier- sowie
aufklappbar, ohne beide Klickziele zu vermischen.

Prüfung: Der vollständige isolierte SwiftPM-Lauf baute Core, App und App-Tests
und bestand 343 Swift-Testing-Tests in 25 Suites sowie 8 XCTest-Fälle. Der
frische native unsignierte Xcode-App-Build endete mit `BUILD SUCCEEDED`.
Striktes Swift-Format für die betroffenen Dateien, beide
Lokalisierungskataloge, doppelte Lokalisierungsschlüssel, lokale
Dokumentationslinks und `git diff --check` wurden erfolgreich geprüft.

Offen: Sichtprüfung des Ark-Bilds und der neun Karten, Tastatur und VoiceOver,
Live-Vergleich des universumsweiten Vertragspreises, Eingabe der aktuell in EVE
angezeigten persönlichen Vertragsgebühr, spätere Regionsauswahl und
ausdrückliche Owner-Abnahme.

## 2026-08-13 – Verpacktes Transportvolumen statt Schiffsvolumen

Ziel: Die vom Planner für fertige Schiffe berechneten Kurierverträge sollten
das Volumen des verpackten Gegenstands verwenden. Der gemeldete Zehn-Hulk-Plan
hatte aus dem entpackten Volumen fünf Verträge und dadurch stark überhöhte
Transportkosten gebildet.

Entwicklung:

- vor der Änderung den vollständigen gemischten Checkout unter
  `/private/tmp/EVE_NEXUS_SIMPLE-backup-2026-08-13-packaged-volume-before.tar.gz`
  gesichert und das Archiv lesend geprüft;
- den aktiven SDE-Build `3458726`, seine ursprüngliche `types.jsonl` und den
  SQLite-Katalog lesend geprüft. Alle 26.992 veröffentlichten Katalogtypen
  hatten `packaged_volume = NULL`; Hulk und Ark enthielten im aktuellen
  clientbasierten SDE nur die entpackten Werte 150.000 beziehungsweise
  18.500.000 m³. `COALESCE(packaged_volume, volume)` war damit die konkrete
  Ursache der falschen Verträge;
- aktuelle öffentliche ESI-Typdetails mit Kompatibilitätsheader geprüft: Hulk
  Typ `22544` liefert `packaged_volume = 3.750`, Ark Typ `28850` liefert
  `packaged_volume = 1.300.000` m³;
- den SDE-Katalog so geändert, dass ausschließlich ein tatsächlich vorhandenes
  `packaged_volume` zurückgegeben wird. Das entpackte `volume` ist kein
  Transportfallback mehr;
- `UniverseTypeVolumeService` ergänzt. Er lädt nur die bereits vom
  Produktionsgraph ermittelten Typen über das öffentliche ESI, begrenzt die
  Parallelität, nutzt den bestehenden ESI-Cache und liefert einen
  quellengebundenen vollständigen, partiellen oder unverfügbaren Snapshot;
- `PackagedVolumeSnapshotCatalog` komponiert diesen unveränderlichen Snapshot
  mit den statischen Blueprint-, Typ- und Klassifikationsdaten. Planner,
  experimentelle geführte Planung, Reaktionen und Main-Hub-Chancen verwenden
  dieselbe verpackte Volumenquelle. Fehlende ESI-Typen bleiben unverfügbar;
- deutsche und englische Warntexte sowie Architektur-, Produktionsbasis-,
  Übergabe- und Akzeptanzdokumentation auf die getrennten SDE-/ESI-Quellen
  aktualisiert.

Ergebnis: Zehn Hulks werden mit dem aktuellen CCP-Wert als 37.500 m³ in genau
einen 350.000-m³-Kuriervertrag eingeordnet. Der angenommene Wert 25.000 m³ ist
aktuell nicht der von CCP gelieferte Wert; die fachliche Korrektur von fünf auf
einen Vertrag bleibt bestehen. Eine Ark ist auch verpackt 1.300.000 m³ groß und
bleibt deshalb als einzelner Gegenstand oberhalb des Standardlimits sichtbar.

Prüfung: Drei gezielte Swift-Tests bestanden: öffentliche ESI-Werte und Cache,
fehlender SDE-Rückfall sowie zehn Hulks mit 37.500 m³ in einem Vertrag. Der
vollständige isolierte SwiftPM-Lauf bestand anschließend 346 Swift-Testing-Tests
in 25 Suites sowie 8 XCTest-Fälle. Auch der frische unsignierte native
Xcode-Debug-Build war erfolgreich. Striktes Swift-Format, die beiden
Lokalisierungskataloge, doppelte Schlüssel, lokale Dokumentationslinks und
`git diff --check` wurden abschließend geprüft.

Offen: Reale Neuberechnung des gemeldeten Zehn-Hulk-Plans im laufenden Programm,
Vergleich der daraus entstehenden Kosten mit dem Transportanbieter, visuelle
Warnungs-/Routendarstellung, Tastatur, VoiceOver und Owner-Abnahme.

## 2026-08-14 – Korrekte EVE-Bilder für rekursive Produktionspläne

Ziel: Sichtbare EVE-Gegenstände sollten programmweit das Bild ihrer exakten
Type-ID zeigen. Im gemeldeten Rhea-Plan stand neben dem Produktnamen das blaue
Symbol eines anderen Gegenstands.

Entwicklung:

- vor der Änderung den vollständigen gemischten Checkout unter
  `/private/tmp/EVE_NEXUS_SIMPLE-backup-2026-08-14-item-images-before.tar.gz`
  gesichert und das Archiv lesend geprüft;
- den aktiven SDE-Katalog und den gespeicherten Rhea-Plan ausschließlich lesend
  untersucht. Die Produktionsanfrage beginnt mit Self-Harmonizing Power Core
  Typ `2872`; der produzierte, nicht von einem anderen Planknoten referenzierte
  Wurzelknoten ist Rhea Typ `28844`. Das gezeigte blaue Bild gehörte damit exakt
  zum fälschlich ausgewählten ersten Rohstoffknoten;
- `IndustryPlanSnapshot.topLevelProductNode(for:)` als gemeinsamen fachlichen
  Resolver ergänzt. Er wählt je Anfrage den produzierten Wurzelknoten statt des
  ersten beliebigen Knotens eines rekursiv kind-zuerst gespeicherten Plans;
- BPC/BPO-Kostenzeile, historische Planner-Darstellung,
  Produktionsübersichtsprojektion und -entwürfe sowie das Produktionsbuch auf
  denselben Resolver umgestellt. Ein Regressionstest beweist die Auswahl des
  Endprodukts, obwohl ein Rohstoff der erste gespeicherte Knoten ist;
- alle Bild-Aufrufstellen in Core, App und Tests geprüft. Blueprint-, Material-
  und Strukturzeilen verwenden weiterhin die Type-ID ihrer eigenen sichtbaren
  Entität. Die letzte separat aufgebaute Typbild-URL der Strukturdarstellung
  verwendet nun ebenfalls `EVETypeImageURL`; direkte EVE-Typbild-URLs liegen im
  App-Quelltext nur noch an dieser gemeinsamen Grenze;
- Itemvertrag, Architektur, Skill-Übergabe, Hauptdokumentation und
  Akzeptanzmatrix auf die gemeinsame Produktwurzel und die getrennte
  Bild-/Namensidentität aktualisiert.

Ergebnis: Eine rekursive Planung kann keinen Rohstoff oder ein Zwischenprodukt
mehr als Bild für das beschriftete Endprodukt verwenden. Der gemeldete Rhea-Fall
liefert Typ `28844` an die offizielle Schiffsdarstellung; fehlende oder
unaufgelöste Type-IDs bleiben weiterhin explizit und werden nicht geraten.

Prüfung: Der gezielte Produktwurzeltest bestand. Der vollständige isolierte
SwiftPM-Lauf baute Core, App und App-Tests und bestand 347 Swift-Testing-Tests in
25 Suites sowie 8 XCTest-Fälle. Der frische unsignierte native Xcode-Debug-Build
war erfolgreich. Striktes Swift-Format, beide Lokalisierungskataloge, doppelte
Schlüssel, lokale Dokumentationslinks und `git diff --check` wurden erfolgreich
geprüft.

Offen: Den Rhea-Plan im neu gebauten laufenden Programm erneut öffnen und das
Schiffsbild visuell bestätigen. Stichproben in allen Modulen, langsamer oder
fehlgeschlagener Bildabruf, Tastatur, VoiceOver und ausdrückliche Owner-Abnahme
bleiben getrennte Sichtprüfungen.

## 2026-08-14 – Capital-Mindestpreis und Gewinn ohne Highsec-Brokergebühr

Ziel: In der Produktionsübersicht sollten Capitals mit ausdrücklich
verbotenem Highsec-Main-Hub-Verkauf trotz nicht anwendbarer Brokergebühr ihren
Kosten-plus-10-Prozent-Mindestpreis sowie Steuer und Gewinn aus einem manuell
eingetragenen Verkaufspreis berechnen. Eine wirklich unbekannte, aber
anwendbare Brokergebühr durfte dabei nicht still zu null werden.

Entwicklung:

- vor der Änderung den vollständigen gemischten Checkout ohne Build- und
  Git-Verwaltungsdaten unter
  `/private/tmp/EVE-NEXUS-SIMPLE-before-production-overview-fix-2026-08-14-205016.tar.gz`
  gesichert; SHA-256
  `e96749a39c96e3fdbbf2ca25caaba6871b7df20e9641a85f0962d47befbfdf8d`;
- `SaleScenarioResult` um die getrennt eingefrorenen Verkaufssteuer- und
  Brokergebührensätze sowie die Broker-Anwendbarkeit ergänzt. Auch ein wegen
  der Capital-Highsec-Regel nicht ausführbares Szenario behält damit den
  belegten Steuersatz, ohne einen Brokerbetrag zu erfinden;
- `ProductionOverviewProjector` auf die expliziten Satzfelder umgestellt und
  für historische Capital-Snapshots einen ausschließlich snapshotinternen
  Home-/Coalition-Fallback ergänzt. Aktuelle Profildaten werden nicht in die
  Historie eingemischt;
- Mindestpreis, prognostizierten Gewinn, Marge und realen Gewinn so getrennt,
  dass eine ausdrücklich nicht anwendbare Brokergebühr als `—` sichtbar
  bleibt, rechnerisch aber keinen Abzug bildet. Ein lediglich unbekannter Satz
  für einen möglichen Listenverkauf blockiert die Nettowerte weiterhin;
- die deutsche und englische Produktionsübersicht um den Capital-Hinweis
  ergänzt sowie Architektur-, Übergabe-, Akzeptanz- und Anwenderdokumentation
  aktualisiert.

Ergebnis: Bei einem Highsec-gesperrten Capital verwendet `Min. +10 %` die
vollständigen Produktionskosten plus zehn Prozent und rechnet den bekannten
Verkaufssteuersatz brutto hoch. Nach Eingabe eines Verkaufspreises erscheinen
Steuer, prognostizierter Gewinn und Marge; der reale Gewinn berücksichtigt die
verkaufte Menge. Ohne Verkaufspreis bleibt ein Steuerbetrag weiterhin
unberechenbar. Die Broker-Spalte bleibt als nicht anwendbar `—`.

Prüfung: Der isolierte fokussierte SwiftPM-Lauf baute Core, App und Tests und
bestand zehn Tests in den Suites Produktionsübersicht und Industry Planner.
Abgedeckt sind der neue Capital-Fall, der weiterhin blockierende wirklich
unbekannte Brokergebührensatz und das Lesen eines historischen Snapshots ohne
die neuen Satzfelder. Der anschließende vollständige isolierte SwiftPM-Lauf
bestand 347 Swift-Testing-Tests in 25 Suites sowie 8 XCTest-Fälle. Der frische
native unsignierte Xcode-Debug-Build war erfolgreich. Striktes Swift-Format,
beide Lokalisierungskataloge, doppelte Lokalisierungsschlüssel, lokale
Dokumentationslinks und `git diff --check` bestanden ebenfalls.

Offen: Sichtprüfung der gemeldeten Bane-/Rorqual-Zeilen im laufenden Programm,
Tastatur, VoiceOver und ausdrückliche Owner-Abnahme bleiben eigenständige
Nachweise. Eine Zeile ohne eingetragenen Verkaufspreis kann weiterhin keinen
Steuerbetrag oder Verkaufsgewinn anzeigen.

## 2026-08-15 – Planner-Eingabefehler direkt an der Eingabe

Ziel: Kontinuierlich erkannte Eingabefehler sollten im Planner unmittelbar bei
der betroffenen Eingabe auffallen und nicht erst unterhalb der letzten
Produktionen erscheinen.

Entwicklung:

- vor der Änderung den vollständigen gemischten Checkout ohne Build- und
  Git-Verwaltungsdaten unter
  `/private/tmp/EVE-NEXUS-SIMPLE-before-planner-input-error-placement-2026-08-15-072734.tar.gz`
  gesichert; SHA-256
  `2dcdcd562d0e139cc8e17db4ffdfeb477e0e27535bbec68e85e0a138e155f700`;
- die vorhandene nummerierte Fehlerausgabe unverändert in die Fläche
  **Produzieren** direkt unter die Zeile mit **Berechnen** verschoben;
- die Fehlerfläche mit einer stabilen Accessibility-Kennung versehen und
  Anwenderdokumentation sowie Akzeptanzmatrix an die tatsächliche Platzierung
  angepasst.

Ergebnis: Ungültige oder unvollständige Zeilen werden weiterhin während des
Tippens erkannt. Der zugehörige Hinweis steht nun vor Lageroptionen und letzten
Produktionen direkt bei der Eingabe; **Berechnen** bleibt bei Fehlern wie bisher
deaktiviert. Parser und Kalkulationslogik wurden nicht verändert.

Prüfung: Der gezielte Parser-Test für BPC/BPO ohne vollständigen Kostenbetrag
bestand; dabei wurde der geänderte App-Target vollständig kompiliert. Der
anschließende vollständige isolierte SwiftPM-Lauf bestand 347
Swift-Testing-Tests in 25 Suites sowie 8 XCTest-Fälle. Der frische native
unsignierte Xcode-Debug-Build war erfolgreich. Striktes Swift-Format,
Skill-Suite-Links, beide Lokalisierungskataloge, doppelte
Lokalisierungsschlüssel und `git diff --check` wurden abschließend geprüft.

Offen: Sichtprüfung im laufenden bevölkerten Programm sowie Tastatur,
VoiceOver und ausdrückliche Owner-Abnahme.

## 2026-08-15 – Dashboard-Startsync und täglicher Vermögensverlauf

Ziel: Das Dashboard sollte beim Programmstart seine privaten Finanz- und
Bestandsquellen tatsächlich aktualisieren, den Wallet-Stand nachvollziehbar
auffrischen und statt eines schwer lesbaren Index-Graphen einen belastbaren
täglichen Verlauf zeigen. Bereits in laufender Produktion verbrauchte
Materialien sollten im Vermögen sichtbar bleiben.

Entwicklung:

- vor der Änderung den gemischten Checkout außerhalb des Arbeitsverzeichnisses
  unter `/private/tmp/EVE-NEXUS-SIMPLE-backup-2026-08-15-dashboard.tar.gz`
  gesichert; Gzip-Integrität und Inhaltsverzeichnis wurden geprüft, SHA-256
  `cb67d3e7b5550932d094470d2692a41db622443affba487baaf598a7b0cfca9c`;
- beim ersten Dashboard-Aufruf pro App-Prozess einen vollständigen Sync aller
  verbundenen Charaktere reserviert. Wallet, Assets, Industry Jobs, Orders,
  private Contracts sowie berechtigte Corporation-Wallets/-Assets werden mit
  ihren Quellzuständen gespeichert; die Wallet-Karte kann denselben Ablauf
  manuell wiederholen und zeigt vollständige oder partielle Ergebnisse;
- Vermögenshistorie weiterhin auf höchstens einen ersetzbaren Punkt pro lokalem
  Kalendertag begrenzt, aber Diagramme auf echte Datumsabstände und eine
  adaptive Werteskala umgestellt. Gesamtwert, Wallet, Assets und **In
  Produktion** sind getrennt betrachtbar; auf Net Worth lassen sich die
  Komponenten einzeln ein- und ausblenden;
- aktive, pausierte und abholbereite Manufacturing-/Reaction-Jobs aus den
  gespeicherten Jobquellen mit ihren SDE-Materialanforderungen bewertet.
  Bekannte Blueprint-ME wird berücksichtigt, ausgelieferte, abgebrochene und
  zurückgesetzte Jobs werden ausgeschlossen. Unbekannte Facility-/Rig-Abzüge,
  fehlende SDE-Definitionen oder Preise bleiben ausdrücklich geschätzt oder
  unvollständig;
- deutsche und englische Oberfläche, Anwenderdokumentation, Skill-Handoffs und
  Akzeptanzmatrix aktualisiert.

Ergebnis: Der erste Dashboard-Aufruf stößt genau einmal einen sichtbaren
privaten Charakter-Sync an und erzeugt nach erfolgreicher öffentlicher
Preisaktualisierung den Tagespunkt. Fehlgeschlagene Einzelquellen behalten den
letzten bekannten Stand statt null. Die Verlaufsgrafik zeigt reale Tage und
hebt auch kleinere Veränderungen hervor; gebundene Produktionsmaterialien
verschwinden nicht mehr vollständig aus dem bekannten Vermögen.

Prüfung: Der fokussierte isolierte SwiftPM-Lauf bestand 15
Dashboard-Projektionstests einschließlich der neuen Produktionsmaterial-
Bewertung. Zehn Runtime-Feature-Tests bestanden einschließlich der
Einmalreservierung des Startsyncs, ungleicher Tagesabstände und adaptiver
Skalierung. Der anschließende vollständige isolierte SwiftPM-Lauf baute Core,
App und Tests und bestand 350 Swift-Testing-Tests in 25 Suites sowie 8
XCTest-Fälle. Striktes Swift-Format für die geänderten Swift-Dateien, beide
Lokalisierungskataloge, doppelte Lokalisierungsschlüssel und
`git diff --check` bestanden. Der native unsignierte Xcode-Build erreichte die
Dashboard-Dateien, ist im gemischten Arbeitsstand aber nicht abgeschlossen:
die parallel neu angelegte `OreRefining.swift` ist noch nicht im
Xcode-Projekt registriert, sodass dort fachfremde `CompressedOreOption`- und
`CompressedOreRefiningPlan`-Typen fehlen.

Offen: Ein echter Start mit privaten ESI-Daten wurde nicht ausgelöst. Vergleich
mit Wallet, Assets und laufenden Jobs im EVE-Client, mehrere reale Tagespunkte,
enge Fensterbreite, Tastatur, VoiceOver, CPU/RSS und ausdrückliche
Owner-Abnahme bleiben eigenständige Live- und Sichtnachweise.

## 2026-08-15 – Compressed-Ore-Refining für Planner-Logistik

Ziel: Ungedeckte Mineralien sollten nicht mehr grundsätzlich unkomprimiert vom
Main Hub zum Produktionsort transportiert werden. Der Planner sollte
komprimierte Erze einschließlich Markttiefe, skillabhängiger Ausbeute,
Refining-Anlage, Gebühr und vollständiger Logistik prüfen und nur bei einem
echten vollständigen Kostenvorteil auswählen.

Entwicklung:

- vor der Änderung den vollständigen gemischten Checkout einschließlich
  `.git` außerhalb des Arbeitsverzeichnisses unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-compressed-ore-refining-full.tar.gz`
  gesichert; das lesbare 38-MB-Archiv hat SHA-256
  `1259082bae3a5f4f0273758096dc47cd7c798c8dd891bbe74d9e08b6e066b5f1`;
- die persistierte Production Basis um die optionale
  Compressed-Ore-Refining-Regel, mehrere bereits vorhandene
  Strukturkonfigurationen als Refining-Ziele, eine bestätigte optionale
  Refining-Gebühr und eine optionale feste Charakterzuordnung je Anlage
  erweitert. Ohne feste Zuordnung wird pro Erz der ertragsstärkste verbundene
  Charakter anhand von Reprocessing, Reprocessing Efficiency und
  erzspezifischem Processing bestimmt;
- EVEStaticDataKit und den SQLite-Katalogadapter 3 um das offizielle
  `typeMaterials`-Dataset, Refining-Ausgaben, Dogma-Skillzuordnung und
  Asteroiden-/Monderz-Rig-Ausbeuten erweitert. Vorhandene ältere Kataloge
  bleiben lesbar; fehlende Tabellen führen zur ausdrücklichen direkten
  Mineralroute und benötigen vor Nutzung einen sicheren gleichen Build-
  Neuimport oder ein SDE-Update;
- die Planner-Domäne so erweitert, dass sie direkte Mineralbeschaffung und
  -logistik gegen vollständigen Erzeinkauf, Transport zur gewählten Anlage,
  skillabhängige gerundete Ausgabe, Adjusted-Price-basierte Refining-Gebühr und
  die tatsächliche Kuriervertragsaufteilung vergleicht. Nur positive
  Gesamtersparnis bleibt ausgewählt; unvollständige Skills, SDE-Daten, Preise,
  Gebühren, Volumina oder Raten werden nicht als null behandelt;
- Ergebnis-Snapshot, Kostenkarte, Refining-Aufschlüsselung und
  EVE-Multibuy-Liste um gewähltes Erz, Restmineralien, Anlage, kopierbares
  System, kopierbaren Charakter, Ausbeute, Gebühr, beide vollständigen Wege und
  Ersparnis erweitert. Refining-Implantate bleiben ausdrücklich unberücksichtigt;
- deutsche und englische Lokalisierung, Xcode-Projektmitgliedschaft,
  `dokumentation.md` und
  [Production-Basis-Vertrag](Documentation/PRODUCTION_BASIS.md) aktualisiert.

Ergebnis: Der normale Planner kann mehrere Refining-Anlagen in verschiedenen
Systemen bewerten und je Erz automatisch den besten belegten Charakter wählen.
Eine teurere oder unvollständige Erzroute verändert weder Mineralcargo noch
Einkaufsliste; eine günstigere vollständige Route ersetzt nur die gedeckten
Mineralien und bleibt als eigener Kosten- und Logistiknachweis sichtbar.

Prüfung: Der vollständige isolierte SwiftPM-Lauf baute Core, App und Tests und
bestand 353 Swift-Testing-Tests in 25 Suites sowie 8 XCTest-Fälle. Darin
enthalten sind neue Nachweise für SDE-`typeMaterials`, Skillformel und
Abrundung, Auswahl des besseren Charakters, günstige Erzroute, Rückfall bei
teurem Erz sowie angepasste Multibuy-Zeilen. Der native unsignierte
Xcode-Debug-Build mit isoliertem DerivedData endete mit `BUILD SUCCEEDED` und
kompilierte `OreRefining.swift` im Core-Target. Striktes Swift-Format, beide
Lokalisierungskataloge, doppelte Lokalisierungsschlüssel und
`git diff --check` bestanden.

Offen: Ein sicherer SDE-Neuimport des lokal aktiven echten Builds, Live-ESI-
Markttiefe, reale Charakter-Skills, die konkrete Darfnor-Tatara einschließlich
in EVE bestätigter Gebühr/Rigs, ein realer Planner-Vergleich, visuelle Prüfung
bei verschiedenen Fensterbreiten, VoiceOver, CPU/RSS und ausdrückliche
Owner-Abnahme wurden nicht durchgeführt. Refining-Implantate benötigen einen
eigenen verifizierten Datenvertrag, bevor sie eingerechnet werden dürfen.

## 2026-08-15 – SDE-Zeiger, Dashboard-Raster und ESI-Teilstatus

Ziel: Der in der laufenden App als nicht installiert gemeldete SDE-Katalog mit
dem Rohfehler `invalidPointer`, die unausgewogene Industriekapazität im
Dashboard und die gelben Asset-Hinweise der ESI-Charaktere sollten gemeinsam,
aber mit getrennten Ursachen geprüft und behoben werden.

Entwicklung:

- vor den Änderungen den vollständigen gemischten Checkout außerhalb des
  Arbeitsverzeichnisses unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-sde-dashboard-esi-fix.tar.gz`
  gesichert; das lesbare 39-MB-Archiv hat SHA-256
  `b117af2707c7c310cb0dcb20273a6ddeb592680d85b57ceac80a7b88e5d04573`;
- den echten aktiven Katalogzeiger und die zugehörige SQLite-Datei nur lesend
  geprüft. Der aktive, vollständig vorhandene Build 3458726 verwendete den
  früheren kanonischen Adapter-v2-Dateinamen; die auf Adapter 3 angehobene
  Prüfung akzeptierte dagegen nur noch die aktuelle v3-Datei oder den
  unversionierten Legacy-Namen. Dadurch wurde ein gültiger Katalog fälschlich
  als `invalidPointer` und anschließend als nicht installiert behandelt;
- die Zeigerprüfung so erweitert, dass kanonische versionierte Katalogdateien
  ab Version 1 bis zur aktuellen Adapterversion lesbar bleiben. Neue Dateien
  werden weiter ausschließlich mit Adapter 3 erzeugt; fremde Pfade,
  nichtkanonische und zukünftige Versionen bleiben gesperrt. Ein Regressionstest
  belegt die Lesbarkeit des v2-Zeigers, und die App übersetzt einen tatsächlich
  ungültigen Zeiger nun in einen verständlichen, datenbewahrenden Hinweis;
- die sechs Industriekapazitätskarten von einem frei adaptiven Raster auf
  stabile Alternativen 3×2, 2×3 und 1×6 umgestellt. Dadurch bleibt das
  Dashboard bei breiten Fenstern ausgeglichen und bei engen Fenstern lesbar;
- Callback-Anzeige, PKCE-Anfrage, Loopback-Server und Rückrufvalidierung geprüft:
  alle verwenden exakt `http://localhost:52722/callback`. Die gespeicherten
  Snapshots zeigten erfolgreiche ESI-Aktualisierungen; die gelben Hinweise
  stammten stattdessen aus nicht erreichbaren beziehungsweise nicht auflösbaren
  Player-Structure-Orten in den Asset-Daten. Die ESI-Seite bezeichnet diesen
  Zustand jetzt ausdrücklich als teilweise verfügbare Assets, nennt die Zahl
  der Orte und bestätigt, dass die Assets erhalten bleiben;
- deutsche und englische Lokalisierung sowie `dokumentation.md` aktualisiert.

Ergebnis: Der vorhandene Adapter-v2-Katalog wird wieder als installierter Build
3458726 erkannt und blockiert die sichere Update- oder Neuimportvorschau nicht
mehr. Das Dashboard zeigt bei der geprüften breiten Fenstergröße drei mal zwei
Kapazitätskarten. Der ESI-Hinweis unterscheidet unaufgelöste Strukturorte von
einem Berechtigungs- oder Callbackfehler.

Prüfung: Ein fokussierter isolierter SwiftPM-Lauf bestand 33 Tests aus den
`SQLiteStaticCatalogTests` und `AuthAndBlueprintTests`, einschließlich des
neuen v2-Zeigerfalls und der bestehenden exakten Callbacktests. Striktes
Swift-Format für die geänderten Swift-Dateien, beide Lokalisierungskataloge und
`git diff --check` bestanden. Der native unsignierte Xcode-Debug-Build mit
isoliertem DerivedData endete mit `BUILD SUCCEEDED`. Ein App-Start mit leerem
isoliertem Datenroot bestätigte visuell das 3×2-Dashboard-Raster. Ein zweiter
App-Start mit einer Kopie ausschließlich des echten SDE-Verzeichnisses erkannte
Build 3458726 und erreichte über **Nach SDE-Update suchen** die offizielle
Metadatenvorschau; sie meldete einen neueren offiziellen Build und die
erforderliche Schemafreigabe. Es wurde weder importiert noch aktiviert und die
Produktionsdaten wurden nicht verändert. Nach der Dokumentationsänderung baute
der vollständige isolierte SwiftPM-Lauf Core, App und Tests und bestand 354
Swift-Testing-Tests in 25 Suites sowie 8 XCTest-Fälle.

Offen: Ein SDE-Update oder Neuimport im produktiven Datenroot, Schemafreigabe,
vollständiger App-Neustart und Owner-Abnahme bleiben bewusst offen. Ebenso
offen sind ein neuer Live-SSO-Browserdurchlauf, der externe Abgleich der im
EVE-Developer-Portal registrierten Redirect-URL, ein Live-ESI-Vergleich der
unzugänglichen Strukturen, VoiceOver sowie CPU/RSS. Der erfolgreiche vorhandene
ESI-Sync belegt keinen neuen Login, und die isolierte Live-Metadatenprüfung
belegt keine SDE-Aktivierung.

## 2026-08-15 – Fehlende `typeDogma.dogmaEffects` im SDE-Update

Ziel: Der vom Owner bestätigte Import des neueren offiziellen SDE-Builds
3466501 scheiterte in der Mappingphase mit
`invalidField(dataset: typeDogma, line: 1, field: "dogmaEffects")`, während
der aktive Build 3458726 weiterhin verfügbar blieb.

Entwicklung:

- vor der Änderung den vollständigen gemischten Checkout einschließlich der
  bestehenden Arbeitsstände unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-typedogma-optional-effects-fix.tar.gz`
  gesichert; das lesbare 298-MB-Archiv hat SHA-256
  `efa09d494fb701f2a22588ab73aea657264f0c99f95619d2f6c457865b925307`;
- die fehlgeschlagene SDE-Operation und das beibehaltene öffentliche Paket nur
  lesend untersucht. Build 3466501, Inhaltshash
  `5b53a5c03a9e3116ff6f1ed6a3f97ecacc471155ec7a58dde33926927c064950`
  und die vollständigen acht benötigten Datasets waren vorhanden. In
  `typeDogma` fehlt `dogmaEffects` bei 10.713 von 26.828 Typen; Zeile 1 für
  Typ 18 enthält Attribute, aber erwartungsgemäß keine Effekte. Die erste
  Mapper-Erweiterung für `typeMaterials` bezog diesen reprocessbaren Typ nun
  erstmals ein und behandelte das ausgelassene optionale Feld fälschlich als
  ungültig;
- `JSONLinesSDECatalogMapper` so korrigiert, dass ausschließlich ein
  ausgelassenes `dogmaEffects` als leere Effektmenge gilt. Ein vorhandener
  falscher Typ, ungültige Effekt-IDs und Dubletten werden weiterhin abgewiesen;
  Reaktionsskill und Reaction-Rigs müssen ihre fachlich erforderlichen Effekte
  weiterhin in der nachfolgenden Profilvalidierung belegen;
- einen deterministischen Regressionstest für das ausgelassene Feld sowie je
  einen ausdrücklich opt-in geschalteten Real-SDE-Mapper- und SQLite-
  Aktivierungstest ergänzt. Ohne Pfadvariable bleiben reale öffentliche
  Pakete aus dem normalen Testsatz ausgeschlossen;
- `dokumentation.md` und die Acceptance-Matrix um die aktuelle Feldsemantik,
  Teststufen, temporäre Aktivierung und offene Owner-Abnahme ergänzt.

Ergebnis: Das vollständig vorbereitete offizielle Build-3466501-Paket passiert
nun die gesamte Mappingphase. Es kann in eine isolierte SQLite-Datenbank
gestreamt, erneut geöffnet und atomar aktiviert werden. Der produktive aktive
Katalog wurde durch Diagnose und Nachweise nicht verändert und blieb auf Build
3458726.

Prüfung: Der fokussierte deterministische Regressionstest bestand. Der
opt-in Real-SDE-Mapper verarbeitete das vollständige öffentliche Paket in
22,539 Sekunden. Der weitergehende opt-in Test schrieb denselben Build in einen
neuen temporären SQLite-Katalog, öffnete ihn erneut und aktivierte ihn dort in
48,084 Sekunden. Das eigenständige EVEStaticDataKit bestand sieben
deterministische Tests; sein Real-SDE-Test wurde ohne Opt-in erwartungsgemäß
übersprungen. Der vollständige App-Lauf bestand 354 deterministische
Swift-Testing-Tests in 25 Suites und 8 XCTest-Fälle; der getrennte Real-SDE-
Test wurde im Standardsatz erwartungsgemäß übersprungen. Der native unsignierte
Xcode-Debug-Build endete mit `BUILD SUCCEEDED`. Striktes Swift-Format und
`git diff --check` bestanden. Der erste native Buildversuch scheiterte nur an
der Dateisandbox für globale Swift-/Clang-Caches; der identische erlaubte Lauf
war erfolgreich.

Offen: Der Owner muss den neu gebauten App-Stand starten und das produktive
Update erneut bestätigen. Erst ein dort erfolgreich sichtbarer Abschluss,
vollständiges Beenden und Neuöffnen sowie die anschließende Main-Hub-Analyse
belegen die produktive Aktivierung. Sichtprüfung der neuen Refining-Daten,
Tastatur, VoiceOver, längerfristige CPU/RSS-Messung und ausdrückliche
Owner-Abnahme bleiben getrennt offen.

## 2026-08-15 – Hauptfenster startet maximiert

Ziel: Die App soll nach jedem neuen Start mit einem maximierten Hauptfenster
erscheinen, ohne in den nativen macOS-Vollbildmodus zu wechseln.

Entwicklung:

- einen kleinen AppKit-Starthelfer in die gemeinsame Wurzel beider
  Persistenzzustände eingebunden;
- den sichtbaren Arbeitsbereich des aktuellen Bildschirms als einmaligen
  Fensterrahmen verwendet, sodass Menüleiste und Dock frei bleiben;
- die Anwendung nach der ersten Maximierung bewusst nicht mehr in manuelle
  Größenänderungen eingreifen lassen;
- das aktuelle Verhalten und den getrennten Abnahmestand in
  `dokumentation.md` und der Acceptance-Matrix festgehalten.

Ergebnis: Jedes neu erzeugte App-Hauptfenster wird einmal auf den sichtbaren
Arbeitsbereich seines Bildschirms erweitert. Die bisherige SwiftUI-Startgröße
1180 × 760 bleibt als Rückfall erhalten, die Mindestinhaltsgröße 640 × 480 und
freie spätere Größenänderungen bleiben unverändert.

Prüfung: Striktes Swift-Format bestand. Ein fokussierter AppKit-Test setzte ein
Testfenster exakt auf den vorgegebenen sichtbaren Bildschirmrahmen und belegte,
dass ein anschließendes manuelles Skalieren durch einen zweiten Aufruf nicht
überschrieben wird. Der anschließende vollständige SwiftPM-Lauf bestand 356
Swift-Testing-Tests in 25 Suites und 8 XCTest-Fälle. Der erste Versuch wurde
ausschließlich durch Apples lokale
SwiftPM-Dateisandbox blockiert; derselbe Lauf mit isolierten Build- und
Modulcache-Pfaden war erfolgreich.

Offen: Visuelle Prüfung nach vollständigem Beenden und Neustart, Verhalten an
einem zweiten Bildschirm, Tastatur, VoiceOver und ausdrückliche Owner-Abnahme
bleiben getrennte Laufzeitnachweise.

## 2026-08-15 – Frachtpositionen und ESI-Volumen für Compressed Ore

Ziel: Die Planner-Logistik sollte je Kuriervertrag offenlegen, welche
Main-Hub-Einkäufe tatsächlich zum Produktions-/Home Hub transportiert werden.
Außerdem sollte der vorhandene Vergleich zwischen direkten Mineralien und
komprimiertem Erz das bereits geladene öffentliche ESI-Transportvolumen auch
im eigentlichen Ore-Vergleich zuverlässig verwenden.

Entwicklung:

- vor der Änderung den gemischten Checkout außerhalb des Arbeitsverzeichnisses
  unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-logistics-breakdown-ore-fix.tar.gz`
  gesichert; das lesbare 40-MB-Archiv hat SHA-256
  `53645fdc0c8ed4ebcf947aaffe7fd5a9086b6cdfd875a27d1c8f88e489556534`;
- die unveränderliche Logistikdomäne um Frachtpositionen je erzeugtem Vertrag
  erweitert. Die ganzzahlige Vertragsaufteilung führt Typ, aufgelösten Namen,
  Menge, Volumen und anteilige Sicherheitsleistung mit und speichert diese
  Daten im Plan-Snapshot. Ältere Snapshots ohne Positionen bleiben lesbar und
  werden nicht nachträglich geschätzt;
- den `PackagedVolumeSnapshotCatalog` korrigiert: Das bereits von öffentlichem
  ESI geladene `packaged_volume` wird nun auch in jede komprimierte Erzoption
  übernommen. Das SDE bleibt ausschließlich für Chargengröße,
  Mineralausgaben und erzspezifischen Processing-Skill zuständig;
- die aufgeklappte Planner-Logistikkarte um die konkreten Positionen erweitert.
  Aufgelöste Gegenstandsnamen verwenden `EVEEntityText` und sind getrennt vom
  Disclosure direkt kopierbar; ein fehlender Name bleibt ausdrücklich
  unverfügbar;
- deutsche/englische Lokalisierung, Production-Basis-Vertrag, Skill-Handoff,
  Acceptance-Matrix und `dokumentation.md` aktualisiert.

Ergebnis: Nach einer neuen Berechnung lässt sich jeder Inbound-Vertrag direkt
mit der Einkaufsliste abgleichen. Bei einer wirtschaftlich besseren
Compressed-Ore-Route zeigt dieselbe Aufschlüsselung das gekaufte Erz und die
verbleibenden direkten Materialien. Ore ersetzt Mineralien weiterhin nur dann,
wenn Einkauf, Refining-Gebühr und vollständig gerundete Logistik zusammen
günstiger sind.

Prüfung: Die fokussierten Regressionen belegen eine gesplittete 383-Einheiten-
Fracht einschließlich exakter Vertragsmengen/-volumina, das Dekodieren eines
historischen Vertrags ohne Inhaltsfeld sowie die Auswahl des besten Refining-
Charakters und der günstigeren Ore-Route mit einem ausschließlich durch den
ESI-Snapshot gelieferten Erzvolumen; teures Erz lässt die direkte Mineralroute
unverändert. Der vollständige isolierte SwiftPM-Lauf baute Core und App und
bestand 357 Swift-Testing-Tests in 25 Suites sowie 8 XCTest-Fälle. Beide
Lokalisierungskataloge, doppelte Schlüssel und `git diff --check` bestanden.
Der native unsignierte Xcode-Debug-Build endete mit `BUILD SUCCEEDED`.

Offen: Es wurden keine aktuellen Main-Hub-Orders, privaten Charakter-Skills,
Tatara-Einstellungen oder Providerpreise live abgefragt. Ein realer
Tritanium-/Pyerite-lastiger Plan, der Abgleich mit EVE und dem Courier-
Kalkulator sowie Sichtprüfung, Tastatur, VoiceOver, CPU/RSS und ausdrückliche
Owner-Abnahme bleiben getrennt offen.

## 2026-08-15 – Logistikroute und Refining-Bereitschaft nachvollziehbar

Ziel: Die in den Verkaufsstrategien sichtbare Main-Hub-Route sollte dieselben
tatsächlichen Verträge und Frachtpositionen wie die Einkaufsliste ausweisen.
Zugleich sollte eine nicht ausgeführte Compressed-Ore-Optimierung ihren
konkreten Sperrgrund zeigen und nicht wie eine ausgebliebene Aktualisierung
wirken.

Entwicklung:

- den gemischten Checkout vor der Änderung außerhalb des Arbeitsverzeichnisses
  unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-logistics-route-audit.tar.gz`
  gesichert; das geprüfte Archiv hat SHA-256
  `579a0f801d7d00fada18e58f66663093b3ca6abc433ca10578403113c32e73f8`;
- die Refining-Bereitschaft als vollständige Ursachenliste modelliert:
  fehlender Service, fehlende Erzausbeute und unbestätigte Gebühr bleiben
  getrennte Zustände. Ein bestätigtes 0 % ist weiterhin von einem leeren,
  unbekannten Feld verschieden;
- in den Industrieeinstellungen jede relevante Refining-Anlage mit ihrem
  konkreten Bereitschaftsstatus ergänzt. Ein bereits berechneter Planner-
  Snapshot weist zusätzlich Sperrgrund und Berechnungszeit aus und fordert
  nach einer Einstellungsänderung zur neuen Berechnung auf;
- jede Verkaufsstrategie um die tatsächlichen Kurierabschnitte und deren
  aufklappbare, kopierbare Frachtpositionen ergänzt. Die Zusammenfassung zählt
  ausschließlich diese Abschnitte; der missverständliche Hinweis einer
  einzelnen Zwischenroute wird nicht mehr als abweichende Gesamtanzahl
  angezeigt;
- Produktionshistorie und Dokumentation stellen klar, dass gespeicherte
  Logistik- und Refiningwerte von aktuellen Einstellungen nicht nachträglich
  verändert werden.

Ergebnis: Der auf den Screenshots vorhandene Reprocessing-Service und die
50-%-Erzausbeute reichen bei leerer Refining-Gebühr bewusst nicht für den
Ore-Vergleich. Die Oberfläche benennt nun genau die fehlende Gebührenbestätigung.
Nach Eingabe der tatsächlichen Gebühr und einer neuen Berechnung zeigen die
Strategiekarten sämtliche Main-Hub-Lieferverträge und ihre Items. Historische
434-Mio.-ISK-Zeilen dürfen dabei von einer aktuellen 402-Mio.-ISK-Rechnung
abweichen und bleiben unverändert.

Prüfung: Die neuen fokussierten Regressionen für vollständige Refining-
Bereitschaft sowie konsistente Routenhinweise bestanden. Der vollständige
isolierte SwiftPM-Lauf baute Core und App und bestand 358 Swift-Testing-Tests
in 25 Suites sowie 8 XCTest-Fälle. Striktes Swift-Format und beide
Lokalisierungskataloge bestanden; der unsignierte native Xcode-Debug-Build
endete erfolgreich. Keine Live-ESI- oder Marktanfrage wurde ausgeführt.

Offen: Die tatsächliche Refining-Gebühr der Tatara muss der Owner aus EVE
übernehmen und danach den Plan neu berechnen. Die visuelle Laufzeitprüfung des
neuen Status- und Vertragsbereichs, der Abgleich mit aktuellen Main-Hub-Orders,
Providerpreis, Tastatur, VoiceOver, CPU/RSS und ausdrückliche Owner-Abnahme
bleiben offen.

## 2026-08-15 – Jump-Freighter-Transport zum Coalition Hub

Ziel: Die Route vom Home Hub zum Coalition Hub sollte nicht länger mit dem
allgemeinen Kurierpreis berechnet werden. Stattdessen sollte ein auswählbarer
Jump Freighter mit aktuellem Pilotenkönnen, einer realen Sprungroute und dem
vorgegebenen Durchschnittspreis aller vier Isotope bewertet werden.

Entwicklung:

- den gemischten Checkout vor der Änderung außerhalb des Arbeitsverzeichnisses
  unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-jump-freighter-logistics.tar.gz`
  gesichert; das geprüfte Archiv hat SHA-256
  `b0343bbb394cdbbe1ceea1efe4a3599f8f4fc42dbd2ca7eb19fbd78be32c5156`;
- eine eigene unveränderliche Jump-Freighter-Domäne für Schiff, Isotop,
  Pilotenwahl, Skills, DOTLAN-Route, Flugladung, vier Preisnachweise und
  Gesamtkosten ergänzt. Ältere Profile und Plan-Snapshots bleiben durch
  optionale Felder und sichere Standardwerte lesbar;
- die Laufzeitkoordination löst Home- und Coalition-Hub-Systeme über ESI auf,
  verwendet nur frische geeignete Charakter-Skills, lädt den passenden
  DOTLAN-Plan und die vier Main-Hub-Isotopenorderbücher. Planner erhält nur
  unveränderliche Quellensnapshots und startet selbst keine Netzwerkanfrage;
- Produkte werden in ganzen Einheiten auf die sichtbare nutzbare Kapazität je
  Einwegflug verteilt. Die DOTLAN-Menge pro Flug wird mit der Fluganzahl und
  dem arithmetischen Mittel aus Helium, Oxygen, Nitrogen und Hydrogen Isotopes
  bewertet. Fehlende Daten bleiben unverfügbar; übergroße Einzelitems verlangen
  weiterhin einen manuellen Transport;
- die Industrieeinstellungen um Aktivierung, Schiff, automatische oder feste
  Pilotenwahl und nutzbare Kapazität ergänzt. Die Coalition-Strategie zeigt die
  vollständige Route, Skills, Kraftstoff, vier Preise, Mittelwert, Flüge und
  konkrete Frachtpositionen; sämtliche EVE-Namen verwenden die gemeinsame
  Kopierinteraktion;
- Production-Basis, Architektur, Handoff, Acceptance-Matrix und aktuelle
  Anwenderdokumentation an den neuen Quellennachweis angepasst.

Ergebnis: Nach Aktivierung ersetzt die Jump-Freighter-Gesamtsumme den normalen
Kurierpreis ausschließlich auf Route 2 zum Coalition Hub. Der bisherige
Kurierweg bleibt bei deaktivierter Option unverändert. Die Standardkapazität
von 350.000 m³ ist ausdrücklich nur eine änderbare Fit-Annahme; Rückflugtreibstoff
ist nicht enthalten.

Prüfung: Acht fokussierte Core-Tests decken URL-Aufbau, aktuellen DOTLAN-HTML-
Parser, die Ablehnung widersprüchlicher Isotop-, Summen- und Volumennachweise,
automatische Pilotenwahl, ganzzahlige Flugaufteilung, Vier-Isotopen-Mittelwert,
fehlenden Preis und historische Dekodierung ab. Die vorhandene
Drei-Hub-Regression belegt zusätzlich, dass der neue Betrag alle Coalition-
Strategien erreicht. Der öffentliche DOTLAN-Plan für Ark 5/5/5 von UALX-3 nach
C-J6MT wurde am 15. August 2026 live gelesen: drei Sprünge, 20,314 Lichtjahre
und 44.690 Helium Isotopes pro Flug. Der vollständige isolierte SwiftPM-Lauf
baute Core und App und bestand 366 Swift-Testing-Tests in 26 Suites sowie 8
XCTest-Fälle. Striktes Swift-Format, beide Lokalisierungskataloge, doppelte
Lokalisierungsschlüssel, die Xcode-Projektdatei und `git diff --check`
bestanden; der unsignierte native Xcode-Debug-Build endete mit
`BUILD SUCCEEDED`.

Offen: Es wurden keine privaten Skills und keine aktuellen Main-Hub-Preise des
Owners live abgefragt. Auswahl des tatsächlich verwendeten Schiffs/Piloten,
nutzbare Fit-Kapazität, Abgleich der Route und Kraftstoffmenge, Rückflugpolicy,
visuelle Prüfung, Tastatur, VoiceOver, CPU/RSS und ausdrückliche Owner-Abnahme
bleiben getrennt offen.

## 2026-08-15 – Gebaute Capitals springen selbst zum Coalition Hub

Ziel: Ein im Plan fertiggestelltes sprungfähiges Capital durfte nicht als
Fracht des konfigurierten Jump Freighters behandelt werden. Jede gebaute Hülle
sollte ihre eigene Strecke und ihren eigenen Treibstoffbedarf erhalten.

Entwicklung:

- den gemischten Checkout vor der Änderung außerhalb des Arbeitsverzeichnisses
  unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-capital-self-jump.tar.gz`
  gesichert; SHA-256
  `f847d0181f7fb372196132447c3b5a8ecc75bc91e3b67a5ac39117773467b67b`;
- eine explizite Selbstsprung-Policy für Carrier-, Dreadnought-, Force-
  Auxiliary-, Supercarrier-, Titan-, Capital-Industrial- und
  Jump-Freighter-Gruppen ergänzt. Ein gewöhnlicher Freighter bleibt außerhalb
  dieser Policy;
- Capital-Produkte vor der Frachtaufteilung aus dem Cargo entfernt. Runtime
  lädt je Produkttyp eine eigene DOTLAN-Route mit dem exakten Typnamen und
  JDC/JFC; Planner multipliziert die Isotopenmenge dieser Route mit der Zahl der
  fertiggestellten Hüllen;
- die bisherigen Jump-Freighter-Flüge für alle übrigen Produkte unverändert
  beibehalten und beide Kostenbestandteile mit demselben aktuellen
  Vier-Isotopen-Mittelwert zusammengeführt. Fehlende Selbstsprungdaten bleiben
  blockierend und fallen weder auf Fracht, Kurierkosten noch 0 ISK zurück;
- Strategieansicht und Industrieeinstellungen um getrennte Capital-Hüllen,
  Pilot, Sprungabschnitte, Isotop, Menge je Hülle, Gesamtmenge und Kosten
  ergänzt. Gerenderte EVE-Namen verwenden die gemeinsame Kopierinteraktion;
- Fachvertrag, Architektur, Handoff und Anwenderdokumentation an die neue
  Grenze zwischen Fracht und selbstspringender Hülle angepasst.

Ergebnis: Ein gebauter Jump Freighter, eine Rorqual oder ein anderes durch die
Policy als selbst sprungfähig ausgewiesenes Capital belegt keine
Frachterkapazität. Bei zwei gebauten Hüllen wird derselbe verifizierte
Einweg-Sprungplan zweimal berechnet. Ist die Sprunglogistik deaktiviert oder
fehlt eine Route, bleibt die Coalition-Rentabilität unverfügbar. Die konkrete
Hull-Command-Berechtigung des ausgewählten Charakters ist noch kein
automatischer Nachweis und bleibt als Owner-Abgleich offen.

Prüfung: 13 fokussierte Sprunglogistiktests und alle 29 Industry-Planner-Tests
bestanden. Sie decken insbesondere die Rorqual-URL mit Skillziffern `550`, den
beibehaltenen DOTLAN-HTML-Nachweis, Capital-Piloten ohne Jump-Freighters-Skill,
Hüllenmultiplikation, Gruppengrenze, historische Dekodierung und die
Planner-Regression ab, in der die Rorqual trotz eines vorhandenen
Jump-Freighter-Routensnapshots ausschließlich als Selbstsprung berechnet wird.
Der öffentliche DOTLAN-Plan für Rorqual JDC 5/JFC 5 von UALX-3 nach C-J6MT
wurde am 15. August 2026 live gelesen: drei Sprünge, 20,314 Lichtjahre und
40.627 Oxygen Isotopes je Hülle.

Der vollständige isolierte SwiftPM-Lauf baute Core und App und bestand 371
Swift-Testing-Tests in 26 Suites sowie 8 XCTest-Fälle. Striktes Swift-Format
der geänderten Swift-Dateien, beide Lokalisierungskataloge, die
Xcode-Projektdatei und `git diff --check` bestanden. Der unsignierte native
Xcode-Debug-Build endete mit `BUILD SUCCEEDED`.

Offen: Private Skilldaten, tatsächliche Hull-Command-Berechtigung, aktuelle
Main-Hub-Preise, visueller Abgleich, Tastatur, VoiceOver, CPU/RSS und
ausdrückliche Owner-Abnahme bleiben getrennt offen.

## 2026-08-15 – Feste Sprungroutenprofile je Capital-Klasse

Ziel: Die Route vom Home Hub zum Coalition Hub sollte wahlweise als konkrete,
vom Owner festgelegte Folge direkter Sprünge berechnet werden. Jump Freighter,
Carrier, Dreadnought, Force Auxiliary, Supercarrier, Titan und Capital
Industrial sollten dieselbe Route bewusst teilen oder jeweils ein eigenes
Profil erhalten können.

Entwicklung:

- den gemischten Checkout vor der Änderung außerhalb des Arbeitsverzeichnisses
  unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-fixed-capital-routes.tar.gz`
  gesichert; SHA-256
  `dccea5f8788339435687e1a140a4d349f1ab7777043e3b52d0911d27d4dff73b`;
- persistierbare Sprungroutenprofile mit geordneten ESI-Sonnensystemen und
  optionalen Cyno-Struktur- oder Einsatzortnamen ergänzt. Die sieben
  Schiffsklassen besitzen getrennte Zuordnungen; mehrere dürfen ausdrücklich
  dieselbe Profil-ID verwenden. Alte Profile dekodieren ohne erfundene
  Zuordnung als automatische DOTLAN-Route;
- bei einem festen Profil jeden Abschnitt zwischen Home Hub, Zwischenpunkten
  und Coalition Hub einzeln für das tatsächliche Schiff und den gewählten
  Piloten geladen. Nur genau ein passender direkter DOTLAN-Sprung wird
  akzeptiert; Lichtjahre und Isotope werden über die geprüften Abschnitte
  addiert;
- unvollständige, gelöschte, nicht direkte oder außerhalb der Reichweite
  liegende Profile als blockierend behandelt. Es gibt keinen stillen Rückfall
  auf automatische DOTLAN-Routenwahl, Fracht, Kurierkosten oder 0 ISK;
- die Industrieeinstellungen um Profilpflege, Zwischenpunkte und Zuordnung je
  Klasse ergänzt. Die Strategiedetails zeigen automatische oder feste Quelle,
  Profil, kopierbare Systeme und Cyno-Orte sowie jeden gespeicherten
  DOTLAN-Abschnitt;
- Produktionsvertrag, Architektur, Handoff, Acceptance-Matrix und
  Anwenderdokumentation an die feste Routenquelle angepasst.

Ergebnis: Der Owner kann wenige gemeinsame Routenprofile pflegen und trotzdem
für jede Klasse einzeln bestimmen, ob sie ein Profil oder automatische
Routenwahl verwendet. Ein gemeinsam genutztes Profil wird nicht pauschal als
passend angenommen, sondern für jede konkrete Hülle und den Piloten erneut
geprüft. Cyno-Namen dokumentieren den Einsatzort, beeinflussen aber weder
Reichweite noch Treibstoff.

Prüfung: 18 fokussierte Sprunglogistiktests bestanden. Sie decken insbesondere
geteilte und getrennte Klassenzuordnungen, Löschbereinigung, historische
Dekodierung, geordnete direkte Teilstrecken, gespeicherte Profil-/Cyno- und
Quellnachweise, Ablehnung unterbrochener Routen und Capital-Treibstoff ab. Der
vollständige isolierte SwiftPM-Lauf baute Core und App und bestand 376
Swift-Testing-Tests in 26 Suites sowie 8 XCTest-Fälle. Striktes Swift-Format,
beide Lokalisierungskataloge, die Xcode-Projektdatei und `git diff --check`
bestanden; der unsignierte native Xcode-Debug-Build endete mit
`BUILD SUCCEEDED`.

Offen: Es wurde noch kein tatsächlich gewünschtes festes Routenprofil des
Owners eingegeben oder live mit jeder Hüllenklasse abgeflogen. Cyno-Zugang,
Hull-Command-Berechtigung, aktuelle Isotopenpreise, Rückflugpolicy, visuelle
Prüfung, Tastatur, VoiceOver, CPU/RSS und ausdrückliche Owner-Abnahme bleiben
getrennt offen.

## 2026-08-15 – Planner-Eingabe und SDE-Baum wiederverwenden

Ziel: Wiederholte Planner-Berechnungen mit derselben Produktliste sollten nicht
mehrfach dieselbe Eingabe parsen, Produkttypen auflösen und den gleichen
rekursiven SDE-Baum für Marktbedarf und Capital-Erkennung durchlaufen.

Entwicklung:

- den gemischten Checkout vor der Änderung außerhalb des Arbeitsverzeichnisses
  unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-15-pre-planner-speed.tar.gz`
  gesichert; SHA-256
  `7a6c85b98a95ef2cef7045ac8d9e945317f7cdc2f1e923d73d179d7001a98b84`;
- `IndustryPlannerInputPreparation` ergänzt. Ein Durchlauf löst wiederholte
  Produktnamen einmal auf, besucht gemeinsam verwendete Produktionszweige
  einmal und liefert Markt-Typen, angeforderte Produkte und selbstspringende
  Capitals gemeinsam;
- die eigentliche Kalkulation an dieselbe vorbereitete Request-/Typ-Zuordnung
  angebunden. Der geführte Produktionsweg verwendet sie für Referenz- und
  Auswahlplan ebenfalls erneut;
- in `RuntimeState` einen bewusst auf genau einen Eintrag begrenzten Cache
  ergänzt. Sein Schlüssel enthält SDE-Build, SDE-Inhaltshash, exakten
  Eingabetext sowie Compressed-Ore- und Sprungtreibstoffoption. Änderungen
  ersetzen den Eintrag; Markt, Assets, Gebühren, Routen und Ergebnis-Snapshots
  bleiben aktuelle Berechnungseingaben;
- einen deterministischen Query-Count-Test ergänzt, der zwei gleiche
  Produktzeilen vorbereitet und berechnet, ohne die zugrunde liegende
  Typauflösung, Definition, Benennung oder Klassifikation zu wiederholen.

Ergebnis: Die erste Berechnung bereitet weiterhin den vollständigen benötigten
Graphen vor. Folgeberechnungen desselben Entwurfs, etwa nach einer Lager- oder
Make-or-Buy-Änderung, überspringen diese unveränderte SDE-Vorarbeit. Fachliche
Mengen, Preise, Logistik und explizite unbekannte Zustände bleiben unverändert.

Prüfung: Die fokussierte Performance-Suite bestand fünf Tests. Der neue Test
belegt je genau einen zugrunde liegenden Aufruf für Produktname, Definition,
Typname und Klassifikation trotz zweier gleicher Eingabezeilen und
anschließender Planung. Alle 29 Industry-Planner-Tests bestanden. Der
synthetische Marktbenchmark blieb fachlich identisch und lag bei rund 70 ms für
vier unvorbereitete Quote-Pässe gegenüber rund 19 ms Vorbereitung plus rund
13 ms für vier vorbereitete Pässe. Der vollständige isolierte SwiftPM-Lauf
bestand 377 Swift-Testing-Tests in 26 Suites sowie acht XCTest-Fälle. Der
native, unsignierte Xcode-Debug-Build wurde nach mehreren Minuten ohne weiteren
Buildfortschritt abgebrochen; macOS hielt die ausgelagerten Projektdateien bei
der Bereitstellung fest. Das ist keine erfolgreiche native Build-Evidenz und
auch kein gemeldeter Swift-Compilerfehler. Striktes Swift-Format, beide
Lokalisierungskataloge, die Xcode-Projektdatei und der auf diese Änderung
begrenzte `git diff --check` bestanden.

Offen: Die tatsächliche Verbesserung eines tiefen Plans mit der gefüllten
Produktionsdatenbank ist noch nicht in der laufenden App gemessen. CPU, RSS,
erste gegenüber wiederholter Laufzeit sowie visuelle, Tastatur-, VoiceOver- und
Owner-Abnahme bleiben getrennt offen.

## 2026-08-15 – Logistik als eigener Arbeitsbereich und flüssigere Routeneingabe

Ziel: Die Kurier-, Jump-Freighter- und festen Capital-Routen sollten nicht mehr
in den Industrieeinstellungen verborgen sein. Die als hakelig und langsam
empfundene Routeneingabe sollte auf ihre konkrete Ursache geprüft und
entsprechend entlastet werden.

Entwicklung:

- den gemischten Checkout vor der Änderung außerhalb des Arbeitsverzeichnisses
  unter `/private/tmp/EVE-NEXUS-SIMPLE-backup-20260815-0100.tar.gz` gesichert;
  SHA-256
  `38fe706ffa5e3560a522535dd70cc17c4f159376a2c7fe08eb8a75629e6f1d55`;
- `Logistik` als eigenen etablierten Eintrag der Hauptnavigation ergänzt und
  die beiden Logistikbereiche aus **Industry Settings** entfernt. Compressed
  Ore Refining bleibt als Produktions-/Refining-Einstellung in Industrie;
- die Logistikseite auf einen kompakten lokalen Entwurf umgestellt. Änderungen
  an Tarif, Frachtraum, Pilot, Profilnamen, Wegpunkten und Cyno-Orten publizieren
  dadurch nicht mehr bei jedem Tastendruck die vollständige `ProductionBasis`
  und bauen nicht die große Industrieeinstellungsansicht neu auf. Erst ein
  erfolgreicher Persistenzvorgang übernimmt den Entwurf; Abbrechen und ein
  fehlgeschlagenes Speichern erhalten den letzten gespeicherten Stand;
- die zweite Verzögerungsquelle beseitigt: Der bisherige erste Suchbegriff
  musste den vollständigen öffentlichen ESI-Sonnensystemindex samt
  Namensauflösung erst aufbauen. **Logistik** startet diesen geteilten Index nun
  beim Öffnen im Hintergrund. Die interaktive Darstellung ist auf 50 Treffer
  begrenzt, der vollständige Cache bleibt erhalten, und vorhandene Treffer
  verschwinden während einer Folgesuche nicht mehr;
- unbekannte Hubnamen bleiben als `Nicht konfiguriert` sichtbar und werden
  nicht als erfundener kopierbarer EVE-Ortsname ausgegeben;
- Anwenderdokumentation, Architekturvertrag, Production-Basis-Vertrag,
  Acceptance-Matrix und deutsche/englische Lokalisierung aktualisiert.

Ergebnis: Logistik ist unabhängig von Industrie auffindbar und pflegbar. Die
Routenbearbeitung verursacht deutlich weniger SwiftUI-/Observable-Arbeit, und
der unvermeidliche erste öffentliche ESI-Indexaufbau beginnt vor der ersten
Eingabe. Fehler beim Indexaufbau löschen keine vorhandene Route und erzeugen
keinen erfundenen leeren oder kostenlosen Transportzustand.

Prüfung: Der fokussierte Core-Test belegt, dass das Vorwärmen genau den
öffentlichen GET-/POST-Indexaufbau ausführt und die anschließende begrenzte
Suche keine weitere Anfrage erzeugt. Der fokussierte App-Test belegt den neuen
etablierten Navigationspunkt. Der vollständige isolierte SwiftPM-Lauf baute
Core und App und bestand 379 Swift-Testing-Tests in 26 Suites sowie acht
XCTest-Fälle. Striktes Swift-Format, beide Lokalisierungskataloge und
`git diff --check` bestanden. Der native unsignierte Xcode-Debug-Build mit
isoliertem DerivedData endete mit `BUILD SUCCEEDED`. Es wurden keine privaten
ESI-Daten oder Live-DOTLAN-Routen abgerufen.

Offen: Die wahrgenommene Geschwindigkeit muss mit den tatsächlich gepflegten
Routen in der laufenden, befüllten App verglichen werden. Visuelles Layout,
Tastatur, VoiceOver, CPU/RSS, aktuelle ESI-Netzlaufzeit und ausdrückliche
Owner-Abnahme bleiben getrennt offen.

## 2026-08-15 – Planer 2: schlanker Gewinnvergleich und gemeinsame Rechenbeschleunigung

Ziel: Einen klar getrennten, experimentellen Planungsweg mit sehr wenigen
sichtbaren Eingaben, sofort vergleichbarem Gewinn/ROI und einer direkt
nutzbaren Einkaufsliste bereitstellen. Gleichzeitig sollten die langen
Produktions- und Make-or-Buy-Berechnungen aller Planner ohne Änderung der
etablierten Markt-, Gebühren-, Rundungs- oder Produktionsregeln weniger
doppelte Arbeit ausführen.

Entwicklung:

- den bereits gemischten Checkout vor der Änderung vollständig außerhalb des
  Arbeitsverzeichnisses unter
  `/private/tmp/EVE-NEXUS-SIMPLE-backup-2026-08-15_20-27-14_CEST.zip`
  gesichert; der ZIP-Test bestand, Größe `337198059` Byte, SHA-256
  `146e87bda11286cc76626a94f771ddde425a9f9b75acf580d5103f2876eb2db1`;
- das bisherige geführte Experiment als **Planer 2 (Experiment)** klar vom
  etablierten Planner benannt. Item und Menge sind die sichtbaren
  Haupteingaben; ME/TE bleiben in **Erweiterte Produktionswerte** erreichbar;
- die erste Ergebnisstufe auf Gewinn und ROI für alle verfügbaren Main- und
  Home-Hub-Verkaufswege reduziert. Ein Klick öffnet erst dann Erlös, Kosten,
  Steuern, Gebühren, Logistik, Jobs und Dauer. Vorläufige oder unvollständige
  Ergebnisse sind bereits auf der eingeklappten Karte bezeichnet;
- EVE-Ortsnamen im geöffneten Detail bewusst als getrennte
  `EVEEntityText`-Kopierziele umgesetzt, damit Kopieren nicht gleichzeitig die
  Ergebnis-Karte schließt;
- die Einkaufsliste unmittelbar unter den Gewinnkarten sichtbar gemacht. Sie
  benennt Main Hub und Produktionsziel, zeigt zu kaufende Typen und Einheiten
  und verwendet für Anzeige und Multibuy-Export dieselbe endgültige,
  gegebenenfalls durch Compressed Ore ersetzte Einkaufsliste;
- die etablierten Katalogverträge um gebündelte Abfragen für Namen,
  Industrieklassifikationen und verpackte Volumen ergänzt. Vorbereitung und
  Logistik laden unterschiedliche Typen dadurch gesammelt und der vorhandene
  Memoisierungskatalog speichert auch gebündelte Treffer und Fehlwerte;
- Referenz- und Auswahlrechnung innerhalb desselben unveränderlichen
  Planungsdurchlaufs entdoppelt: Eine Make-or-Buy-Analyse wird nur bei exakt
  gleicher benötigter Menge, SDE-Version, Regelversion und Markt-Snapshot-ID
  wiederverwendet. Ein geänderter Markt-Snapshot berechnet neu;
- nur Planer 2 darf Gewinn und ROI vor noch ungeklärten Bauplankosten als
  ausdrücklich **vorläufig** anzeigen. Der etablierte Planner und rekursive
  Produktionswege behalten ihre bisherige strikte Kostenvollständigkeit;
- die bestehende Marktakquise sowie Preis-, Gebühren-, Rundungs-,
  Produktions- und Einkaufsregeln nicht umgebaut; Anwenderdokumentation,
  Architektur, Handoffs und Acceptance-Matrix aktualisiert.

Ergebnis: Planer 2 ist eine sitzungsgebundene, deutlich ruhigere
Vergleichsansicht und verändert weder den aktiven Plan noch die
Produktionsübersicht. Die gemeinsame Planungsengine vermeidet wiederholte
Metadaten-, Volumen- und identische Make-or-Buy-Arbeit, sodass auch der
etablierte Planner von der Rechenentlastung profitiert. Fehlende Bauplan-,
Routen-, Gebühren- oder Marktdaten bleiben ausdrücklich sichtbar und werden
nicht als null angenommen.

Prüfung: Die fokussierte Query-Efficiency-Suite bestand sechs Tests. Der neue
Regressionstest belegt Wiederverwendung bei identischem Snapshot und eine neue
Quote-ID nach geändertem Snapshot. Der synthetische Quote-Test blieb fachlich
gleich und maß in diesem Lauf rund 71 ms für die unvorbereitete Vergleichslast
gegenüber rund 19 ms Vorbereitung plus rund 13 ms für die vorbereitete Last;
dies ist kein Messwert einer befüllten App. Die vollständige isolierte
SwiftPM-Aktion baute Core und App und bestand 380 Swift-Testing-Tests in 26
Suites sowie acht XCTest-Fälle. Die native, unsignierte Xcode-Testaktion baute
die App und bestand 359 Tests in 23 Suites mit `TEST SUCCEEDED`. Striktes
Swift-Format, beide Lokalisierungskataloge, die Prüfung auf doppelte
Lokalisierungsschlüssel und `git diff --check` bestanden.

Offen: Die tatsächliche Laufzeit eines tiefen Plans mit der befüllten
Produktionsdatenbank wurde nicht gemessen. Vergleich von erster und
wiederholter Berechnung, CPU/RSS, visuelles Layout, Größenänderung, Tastatur,
VoiceOver, Live-Marktwerte und ausdrückliche Owner-Abnahme bleiben getrennt
offen.

## 2026-08-16 – Aufgelöste Refining-Ausgaben und kostenneutraler Lagerüberschuss

Ziel: Der Planner zeigte bei `Compressed Bountiful Loparite` die bekannte
Scandium-Type-ID 16639 als „Nicht aufgelöster Mineraltyp“. Zugleich sollte
eindeutig belegt und sichtbar werden, dass nicht benötigte Raffinerieausgaben
ins Lager gehen, aber keine Kostengutschrift für das hergestellte Produkt
erzeugen.

Entwicklung:

- den vollständigen gemischten Checkout einschließlich `.git` und lokaler
  Buildablage vor der Änderung unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-16-152103-pre-refining-surplus-fix-full.tar`
  gesichert; das lesbare 1,0-GB-Archiv hat SHA-256
  `5bfd174975285067efb114123a3992026e7a38f756eb876270559f3e5e01b594`;
- für jede konkrete Raffinerieausgabe den SDE-Namen, Gesamtmenge, im aktuellen
  Plan verwendete Menge und geplanten Lagerüberschuss im unveränderlichen
  Snapshot ergänzt. Alte Ausgaben ohne diese optionalen Felder bleiben lesbar;
- den bisherigen Namensabruf von den aktuell benötigten Mineralpositionen auf
  alle Ausgaben der geprüften Erzoptionen erweitert. Damit werden auch reine
  Nebenprodukte wie Scandium aufgelöst und über die gemeinsame kopierbare
  EVE-Typdarstellung ausgegeben. Ein tatsächlich nicht auflösbarer SDE-Typ
  bleibt mit Type-ID, Menge und ausdrücklicher Warnung erhalten;
- die Planner-Oberfläche um die getrennten Angaben **In diesem Plan verwendet**
  und **Geplanter Lagerüberschuss** sowie den Kostenhinweis ergänzt. Der
  geplante Zugang verändert keinen faktischen ESI-/Asset-Snapshot;
- die bestehende Kostenregel unverändert explizit abgesichert: Nur verwendete
  Ausgaben reduzieren direkte Mineralbedarfe. Nebenprodukt und
  Chargenüberschuss erhalten keine Wertgutschrift; vollständiger Erzeinkauf,
  Transport und Refining-Gebühr bleiben im Produkt;
- `dokumentation.md`, Architektur-, Production-Basis-, Handoff- und
  Acceptance-Vertrag sowie deutsche und englische Lokalisierung aktualisiert.

Ergebnis: Eine neu berechnete Loparite-Raffineriezeile zeigt Scandium statt der
rohen Type-ID. Jede Ausgabe trennt Gesamtmenge, Planverbrauch und den in das
Lager einzuplanenden Rest, ohne diesen Rest gegen die Produktkosten zu rechnen.

Prüfung: Der lokale aktive SDE-Katalog Build `3466501` wurde ausschließlich
lesend geprüft. Er löst Type-ID 16639 als **Scandium** auf und enthält für
`Compressed Bountiful Loparite` Hydrocarbons, Scandium, Platinum und Promethium.
Der fokussierte Refining-Test und anschließend alle 34 Industry-Planner-Tests
bestanden. Der vollständige isolierte SwiftPM-Lauf baute Core und App und
bestand 400 Swift-Testing-Tests in 26 Suites sowie 11 App-XCTest-Fälle, 411
Tests insgesamt. Striktes Swift-Format, beide Lokalisierungskataloge und die
begrenzte Diff-Whitespace-Prüfung bestanden. Die ersten beiden nicht isolierten
beziehungsweise verschachtelt gesandboxten Versuche endeten vor der
Kompilierung am globalen Modulcache beziehungsweise `sandbox_apply`; der
identische erlaubte isolierte Lauf bestand.

Offen: Die betroffene gespeicherte alte Berechnung wird nicht still mit neuen
Regeln umgeschrieben. Sie muss in der laufenden App neu berechnet und danach mit
dem EVE-Reprocessing-Fenster verglichen werden. Visuelles Layout bei enger und
weiter Breite, Tastatur, VoiceOver, native Xcode-/Signierungsprüfung und
ausdrückliche Owner-Abnahme bleiben getrennt offen.

## 2026-08-16 – Reaktionen im Main-Hub-Chancen-Katalog

Ziel: Vollständige veröffentlichte Reaktionsprodukte wie `Hypnagogic Neurolink
Enhancer` fehlten im Main-Hub-Chancenbereich, obwohl Dashboard und
Reaktionsanalyse sie kannten. Der sichtbare Filter **Reaktionen** klassifizierte
nur bereits vorhandene Manufacturing-Zeilen nach Namen und aktivierte keine
SDE-Reaktionsdefinitionen.

Entwicklung:

- vor der Änderung den aktuellen Quell- und Git-Arbeitsstand einschließlich
  unversionierter Dateien unter
  `/private/tmp/EVE-NEXUS-SIMPLE-2026-08-16-162159-pre-market-reaction-opportunities-worktree.tar`
  gesichert; nur die reproduzierbaren beiden `.build`-Caches und die seit der
  geprüften Vollsicherung von 15:21 unveränderte `.git/objects`-Ablage wurden
  ausgelassen. SHA-256:
  `2318b6afd0b194e6b07e0a77667a41a897e91c368338867e4dfcbb21ea0a6d14`;
- den Chancen-Scan um vollständige `reactionDefinitions()` ergänzt und den
  ausgewählten Reaktionsanlagen-Kontext samt Reaktions-Systemkostenindex in die
  unveränderliche Analyse übergeben;
- die vorhandene Reaktionslogik für Materialmultiplikator, Run-Rundung, Dauer
  und EIV-Installation als gemeinsame Produktionskostenprojektion
  wiederverwendet. Reaktionen erhalten keine Manufacturing-ME-/TE-Regeln und
  keine Blueprint-Umlage;
- die Zeilenaktivität optional und rückwärtskompatibel gespeichert. Alte
  Chancen-Snapshots ohne Aktivität bleiben als Manufacturing lesbar;
- den Produktfilter **Reaktionen** an die tatsächliche SDE-Aktivität gebunden.
  Reaktionszeilen zeigen ME/TE als nicht anwendbar, lassen Runs weiter ändern
  und projizieren diese Änderung mit Reaktionsrundung;
- vollständige Produkte ohne aktive Main-Hub-Verkaufsorder nicht mehr aus dem
  Katalog entfernt. Erlös und abhängige Gewinnwerte bleiben mit blockierender
  Ursache unverfügbar;
- UI-Texte, deutsche und englische Lokalisierung, Dokumentation,
  Architektur-, Handoff-, Production-Basis- und Acceptance-Vertrag
  aktualisiert.

Ergebnis: Nach einem neuen Main-Hub-Update sind die 119 im aktiven SDE
veröffentlichten Reaktionsformeln grundsätzlich Teil des Chancen-Snapshots.
Hypnagogic, Meta-Operant und andere Molecular-Forged Materials werden über ihre
Reaktionsaktivität gefiltert. Ihre Markt-Chancen-Zeile berechnet den möglichen
Verkaufserfolg getrennt vom Make-or-Buy-Wert der Reaktionsanalyse.

Prüfung: Die fokussierte Market-Browser-Suite bestand 40 Tests; der separate
Reaktionsvertrag bestand 7 Tests. Der vollständige isolierte SwiftPM-Lauf baute
Core und App und bestand 401 Swift-Testing-Tests in 26 Suites sowie 11
App-XCTest-Fälle, insgesamt 412 Tests. Das verschachtelte EVEStaticDataKit
bestand sieben deterministische Tests; der ausdrücklich optionale Real-SDE-Test
wurde ohne Paketpfad übersprungen. Striktes Swift-Format, beide
Lokalisierungskataloge und die begrenzte Diff-Whitespace-Prüfung bestanden. Der
erste nicht isolierte Versuch scheiterte vor der Kompilierung am gesperrten
globalen Modulcache, der zweite am verschachtelten SwiftPM-Sandbox; die in
beschreibbare lokale Pfade gelegten identischen Läufe bestanden. Der aktuelle
unsigned Xcode-Versuch scheiterte zunächst vor der Kompilierung an gesperrten
Caches; der freigegebene identische Lauf blieb nach dem Aufruf ohne normalen
Buildfortschritt und wurde beendet. Er ist weder Erfolg noch Compilerfehler.

Offen: Ein neuer Main-Hub-Live-Scan wurde nicht gestartet. Nach **Update** müssen
Hypnagogic und Meta-Operant in der laufenden App gesucht und Materialien,
Installation, Dauer, Gewinn sowie Reaktionsfilter gegen Reaktionsanalyse und
EVE verglichen werden. Visuelles Layout, Sortierung, Tastatur, VoiceOver,
native Xcode-/Signierungsprüfung und Owner-Abnahme bleiben getrennt offen.

## 2026-09-24 – Gesicherter lokaler Neustart nach Neuinstallation

Ziel: Nach ausdrücklich freigegebenem Neustart den vorhandenen Projektstand
weiterverwenden und die App mit einem neuen EVE-Datenspeicher betreiben.

Durchgeführt:

- Originalprojekt ausschließlich als Quellbasis verwendet; keine Swift-, Paket-
  oder Xcode-Projektdateien verändert und das Vollbackup unverändert belassen.
- Die drei gefundenen Store-Kandidaten an Kopien geprüft: SQLite intakt, jedoch
  fremdes leeres Modell `APIRequestModel`. Keine EVE-Altdaten wiederhergestellt.
- Einen frischen Schema-v2-Store isoliert erzeugt und geöffnet. Den bisherigen
  App-Datenordner vor Aktivierung unter
  `~/Library/Application Support/com.local.EVENexusSimple.vor-Neustart-20260924-223323`
  unverändert gesichert; Dateihashes nach dem Wechsel bestätigt. Die globale
  `default.store` blieb unangetastet.
- Die getestete native App unter `~/Applications/EVE Nexus Simple.app` lokal
  ad-hoc signiert installiert; tiefe strikte Signaturprüfung bestanden.
- Offizielles CCP-SDE 3542233 über die vorhandene Download-, Validierungs-,
  Staging- und Aktivierungsstrecke installiert. Katalogadapter v4 enthält
  53.060 Typen, 5.082 Blueprints und 19.138 Aktivitäten. Die 21 unaufgelösten
  Typreferenzen bleiben als Quelldatenbefund erhalten. Es gab keinen alten
  SDE-Katalog, für den eine separate SDE-Rollbacksicherung anzulegen war.
- Dashboard ohne Wiederherstellungsfehler geöffnet; die SDE-Seite zeigt den
  installierten Build und bestätigt nach Updateprüfung die Aktualität.
  Persönliche Charaktere sind noch nicht angemeldet. Die ESI-Seite ist für
  die Anmeldung geöffnet; automatische Vertrags- und Main-Hub-Scans pausieren.

Prüfung: Xcode 27.0 / Swift 6.4, macOS arm64. Isolierter SwiftPM-Lauf:
416 bestandene Tests und ein zunächst übersprungener Real-SDE-Test.
Nativer Xcode-Debuglauf: 383 bestandene Tests und ein zunächst übersprungener
Real-SDE-Test. Separates StaticDataKit: sieben bestanden, ein Real-SDE-Test
zunächst übersprungen. Anschließend wurden beide unterschiedlichen Real-SDE-
Tests mit dem tatsächlich heruntergeladenen Paket gesondert ausgeführt
und bestanden (je ein Test; SQLite-Aktivierung und Paket-Mapping). Frischer Store startet mit Exit 0,
der fremde Altstore reproduziert an einer Kopie den Migrationsfehler 134504.

Offen: Persönliche EVE-SSO-Anmeldung, Charakter-Synchronisation und anschließende
Anlagen-/Markt-/Logistik-Konfiguration sowie fachliche Owner-Abnahme. Der
Neustart ist keine Wiederherstellung früherer lokaler Pläne. Der bekannte
Legacy-Import ohne Modellzuordnungsprüfung wurde nicht im Quellcode verändert.

## Vorlage für neue Einträge

```markdown
## JJJJ-MM-TT – Kurzer Titel

Ziel: Welches Problem oder welcher Nutzerablauf wurde bearbeitet?

Entwicklung:

- konkrete Änderung und betroffene Module;
- geänderte Daten-, Sicherheits- oder Migrationsgrenzen;
- aktualisierte Verträge und Dokumente.

Ergebnis: Was ist jetzt implementiert oder entschieden?

Prüfung: Exakter Test-, Build-, Live- oder Owner-Nachweis. Nicht ausgeführte
Ebenen ausdrücklich offen lassen.

Offen: Restarbeit, Risiken, Migration, Live-Abgleich und Owner-Abnahme.
```

## 24. September 2026 – Abgeschnittene Kopfmenüs korrigiert

Fehler: Mit vorbereiteter Vertragsdatenbank verschoben sich der oberste
Navigationseintrag und die Einstellungsreiter unter die Titelleiste. Der
Navigationsbereich maß im 1077 Punkte hohen Fenster 1305,5 Punkte und begann
bei y = -88. Die mehrzeilige, vertikal fest dimensionierte Statusmeldung
wurde für die Mindestgrößenberechnung mit zu geringer Breite gemessen.

Änderung: `PublicContractSidebarStatus` begrenzt seine Messbreite auf die
bestehende minimale Seitenleistenbreite von 180 Punkten. Die Darstellung bei
normaler Breite bleibt erhalten. Fenstermaximierung und native Titelleiste
bleiben unverändert. Die Komponente ist für den Layout-Regressionstest
modulintern zugänglich.

Prüfung: `sidebarStatusMinimumMeasurementDoesNotInflateWindowHeight` scheitert
mit dem bisherigen Layout (752 Punkte minimale Fußleistenhöhe gegenüber rund
102 Punkten bei Seitenleistenbreite) und besteht mit der Korrektur. Alle
13 Tests von `RuntimeFeatureStateTests`, der isolierte native Xcode-Build und
striktes `swift-format` für beide geänderten Swift-Dateien bestehen.
Visuell durch Codex geprüft: Kopfmenüs und oberster Navigationseintrag im
maximierten Fenster sowie im kleinen Fenster (901 × 539 Punkte) erreichbar;
bei kleiner Höhe scrollt die Seitenleiste. Der korrigierte Navigationsbereich
misst bei maximiertem Fenster 1077 Punkte und beginnt bei y = 0.

Die lokal signierte App wurde unter
`/Users/svenstolze/Applications/EVE Nexus Simple.app` aktualisiert und mit den
vorhandenen drei Charakteren gestartet. Die Einstellungsreiter sind in der
installierten Version sichtbar. Die vorherige App liegt gesichert im
Arbeitsordner der Wiederherstellungsaufgabe unter
`work/layout-fix/previous-app/EVE Nexus Simple.app`. Während des Austauschs
blieben die Datenbankdateien nach SHA-256-Vergleich unverändert. Quellbackup,
App-Daten und Schlüsselbund wurden nicht zurückgesetzt.

Offen: Abnahme durch den Nutzer und ein breiterer Layout-Check aller Module.
Im kleinen Einstellungsfenster ist weiterhin die vorhandene Darstellung der
Schriftgrößen-Auswahl zu eng; dies betrifft nicht die korrigierte Kopfmenü-
Verschiebung.

## Konsolidierungsnachweis 25.09.2026

SwiftPM 417 bestanden / 1 Skip, Kit 7 / 1, Xcode Build erfolgreich und native Tests
385 / 1. Nur opt-in Real-SDE-Skips; keine Fachlogikänderung durch die Konsolidierung.
Originalarbeitsbäume samt Git und Index recoverbar archiviert. Technische und
historische Namensausnahmen sowie die nicht integrierten Nexus-Komponenten sind
im Konsolidierungsbericht offen ausgewiesen. Kein neues Feature geplant.


## 25.09.2026 – Fachliche Konsolidierung nach Checkpoint 182f1a9

Der ausdrücklich freigegebene Implementierungsauftrag ersetzt die frühere Beschränkung auf
organisatorische Zusammenführung. Vorhandene Projekt-, Lager-/CSV-, Reservierungs-, Preis-/Einkaufs-,
Wissenschafts-, Beleg- und Sicherungsabläufe sind in die aktive App integriert. SwiftData V3 ist
additiv; alte Snapshots und technische Identitäten bleiben erhalten. CSV-Parser und ISK-Werttyp
wurden aus der Legacy-Quelle adaptiert, UI-/Persistenzkonflikte über aktive Adapter aufgelöst.
Die entfernte Finanzansicht, alte Datenbankimporte und nur geplante Vorhaben bleiben ausgeschlossen.

Bei der Prüfung wurden insbesondere macOS-Pfadkanonisierung und temporäre SQLite-Begleitdateien
in Sicherungen, centgenaue Journalteilbeträge, veraltete Vorschauen, Archivstatus und konkrete
Wissenschaftsdauern abgesichert. Nachweise und verbleibende Live-/Owner-Grenzen stehen in
[FUNCTIONAL_VALIDATION.md](Documentation/Consolidation/FUNCTIONAL_VALIDATION.md).
Es folgt kein automatischer Featureauftrag.

Abschlussnachtrag 25.09.2026: Vorschauen zeigen zusätzlich konkrete gespeicherte Mengen/Beträge;
fehlender SDE-Katalog wird verständlich erklärt. Isolierter nativer Bedien-Smoketest mit Projekt,
Lager, Wissenschaftssperre, Verkaufsbeleg-Einstieg und geprüfter Sicherung durchgeführt.
V2-Wiederherstellung nach absichtlich unvollständiger V3-Initialisierung ergänzt. Letzte sichtbare
Altbezeichnungen in den Berechtigungserklärungen bereinigt. Finale Zahlen: SwiftPM 451 bestanden +
1 opt-in Skip, Kit 7 + 1, native Core-Tests 415 + 1; Details und Legacy-Einzelfehler im aktuellen Prüfbericht.

Legacy-Nachprüfung: 715 Fälle bestanden, ein alter Architektur-/UI-Texttest mit sieben Assertions
zur ausdrücklich entfernten Finanzansicht. Nur dessen großer Accounts-Bildschirm wurde in der
temporären Testkopie wegen einer Compilergrenze ausgeklammert; keine Testdatei oder Archivquelle geändert.
Die sieben Aussagen sind in LEGACY_TEST_DISPOSITIONS einzeln eingeordnet. Finale Reservierungsvorschauen
bewahren außerdem die manuelle Herkunft eines ohne ESI gerechneten Plans und verlangen frische ESI-Daten.


## 25.09.2026 – Lokale Release-App und separate DEV-Datenkopie

Auf ausdrücklichen Folgeauftrag normale `.app` und `-DEV.app` unter `dist/` erstellt.
DEV ist ein Export desselben aktiven Projekts, kein zweiter Quellprojektstand. Ein kleiner
Paketstarter prüft die eingebettete Datenkopie und übernimmt sie beim ersten Start atomar
in einen eigenen Datenordner. Eigene Bundle-ID, UserDefaults-Domäne und Schlüsselbunddienst
halten DEV-Schreibzugriffe getrennt; produktive Identitäten bleiben unverändert.
Der lokale Schlüsselbund wird nicht exportiert. DEV-Live-Abfragen erfordern erneute Anmeldung.

Release- und nativer Debug-Build erfolgreich. SwiftPM: 452 bestanden + 1 optionaler Skip;
EVEStaticDataKit: 7 + 1; native Tests: 416 + 1. Der neue Test prüft DEV-Schlüsselbundabfragen
und unveränderte produktive Dienstnamen. Synthetischer Pakettest prüft committed WAL-Inhalte,
Erststart, isolierte Daten/Einstellungen und tatsächliche Bundle-ID nach dem Start, Erhalt von
DEV-Änderungen beim Wiederstart sowie Ablehnung beschädigter Seeds und unvollständiger Ziele.
Bei dieser Prüfung wurden macOS-Pfadkanonisierung und das explizite Schließen der temporären
SQLite-Sicherungen abgesichert. Prüfprotokolle: `/private/tmp/eve-dev-*.log`, natives Ergebnis
`/private/tmp/eve-dev-native-tests.xcresult`.

Finaler Datenexport: 29 Dateien einschließlich Einstellungen, 437.424.810 Bytes, fünf
konsistente SQLite-Sicherungen einschließlich der lokalen Katalog- und Sicherungsdateien.
Originaldaten und Einstellungen vor/nach Export identisch geprüft; Schlüsselbund nicht gelesen.
Die finale private Datenkopie wurde nicht für Funktionstests gestartet. Starter und App wurden
mit ausschließlich synthetischen Daten geprüft. Lokale Ad-hoc-Signatur; keine Notarisierung,
keine Installation über die bestehende App, kein Live-Service-Test und keine Nutzerabnahme.
Details und reproduzierbare Prüfung: [DEV_EXPORT.md](Documentation/DEV_EXPORT.md).


Exportnachtrag: Die fertigen Apps liegen unter `~/Downloads/`. Der File Provider ergänzte im
synchronisierten Dokumente-Ordner wiederholt Finder-Metadaten an den Frameworks und störte damit
die strikte Signaturprüfung. Beide Pakete wurden deshalb aus `dist/` an den lokalen Zielort
verschoben und dort erneut geprüft. Es wurde kein ZIP-/Cloud-Archiv angelegt; `dist/` enthält
nur Build-Metadaten. Die installierte produktive App wurde nicht ersetzt.


## 25.09.2026 – DEV-Startfehler und native Fensterzuordnung korrigiert

Nutzerbefund: „DEV-Einstellungen sind nicht lesbar.“ Die eingebettete und bereits kopierte
Einstellungsdatei waren intakt. macOS liefert bei `UserDefaults(suiteName:)` für die eigene
Bundle-ID keinen zusätzlichen Einstellungsbereich. Die bisherigen Tests verwendeten eine
abweichende Smoke-Domäne und deckten den normalen Erststart deshalb nicht vollständig ab.
Der neue synthetische Test reproduzierte den identischen Fehler mit eigener Bundle-Domäne;
`.standard` löst ihn ohne Datenersetzung.

Die anschließende native Prüfung deckte zusätzlich eine fehlerhafte LaunchServices-Zuordnung
beim `exec`-Wechsel vom Hilfsstarter auf: Der UI-Prozess lief, wurde aber mit PID -1 zugeordnet.
DEV übernimmt die Daten jetzt über `DevelopmentAppBootstrap` vor dem Erzeugen der SwiftUI-App
im tatsächlichen App-Executable. Der zusätzliche Starter entfällt. Standard- und DEV-Domänen,
Schlüsselbundtrennung und Datenpfade bleiben erhalten. `AppDefaults` behandelt ebenfalls die
eigene Bundle-ID ausdrücklich als Standarddomäne. Keine fachlichen Berechnungen verändert.

Prüfung: SwiftPM 452 bestanden + 1 opt-in Skip, Kit 7 + 1, native Tests 416 + 1; Release- und
Debug-Build erfolgreich. Erweiterter synthetischer Pakettest prüft zehn Grenzen einschließlich
nativer Executable-Zuordnung, eigener Bundle-Domäne, gemischter Property-List-Typen, Wiederaufnahme
eines unterbrochenen Einstellungsimports und Erhalt geänderter DEV-Einstellungen bei Neustart.
Protokolle: `/private/tmp/eve-dev-own-domain-red.log`, `eve-dev-native-entry-export-checks.log`,
`eve-dev-native-entry-tests.log`, `eve-dev-start-fix-kit-tests.log`, `eve-dev-native-entry-debug.log`,
`eve-dev-native-entry-release.log`; natives Ergebnis `/private/tmp/eve-dev-native-entry.xcresult`.

Die Programmdateien der DEV-App unter Downloads wurden aktualisiert und lokal neu signiert.
Vorherige Programmdateien liegen lokal unter
`/private/var/folders/ss/lwz_fgl94c36jczpz9p9vq8h0000gn/T/eve-dev-code-before-native-fix-yihxc7x_`.
Eingebettete Daten und die bereits angelegte DEV-Arbeitskopie wurden nicht ersetzt. Die normale
App wurde nicht aktualisiert oder beendet. Regulärer Start über Finder anschließend beobachtet:
DEV-Hauptfenster „Dashboard“ erreichbar, kopierte Charakter- und Bestandsdaten sichtbar,
keine Startfehlermeldung. Keine neue Anmeldung durchgeführt; Live-Zugriffe nicht abgenommen.


## 25.09.2026 – Einstellungsreiter unter der Titelleiste stabilisiert

Nutzerbefund: Die obere Bereichsauswahl schwankte in ihrer Höhe und verschwand
teilweise unter dem Fensterrahmen. In der laufenden DEV-App auf Allgemein und ESI
sichtbar nachvollzogen. Die bisherige Geschwister-VStack reservierte den oberen
sicheren Bereich nicht für die Reiter; der innere Scrollbereich berücksichtigte
den Fensterabstand separat.

`SettingsWorkspaceLayout` reserviert die Navigation mit `safeAreaInset` oberhalb
des Seiteninhalts. `DataSettingsNavigationBar` behält ihre Eigenhöhe, erstreckt den
Hintergrund über die verfügbare Breite und verwendet unverändert Reiter bzw. die
bestehende kompakte Menüauswahl. Keine festen Titelleisten-Pixelabstände eingeführt.
Berechnungen, Einstellungen, Datenpfade und Anmeldung bleiben unverändert.

Automatische Prüfung mit synthetischen Daten: SwiftPM 454 bestanden + 1 opt-in Skip,
EVEStaticDataKit 7 + 1, native Core-Tests 416 + 1; Xcode Debug und Release erfolgreich.
Neue UI-Geometrieprüfungen: Eigenhöhe bei 420/900/2300 Punkten Breite und 80/1300
Punkten Angebotshöhe; Reiter unter der nativen Toolbar bei 2555 × 1300 und
900 × 540 Punkten. Die ursprüngliche Überdeckung trat im vereinfachten nativen
Testfenster nicht auf; diese Tests sind zusätzliche Layoutabdeckung, kein
behaupteter automatischer Rot-/Grün-Nachweis. Protokolle liegen lokal unter
`/private/tmp/eve-settings-layout-{tests,kit,debug,release,native-tests}.log`.

Die bestehende DEV-App unter Downloads wurde aktualisiert, signiert und regulär
geöffnet. Reiter auf Allgemein, ESI und Industrieeinstellungen vollständig sichtbar;
maximiertes Fenster (Screenshot 2560 × 1357) und Bildschirmviertel (1281 × 679),
Seitenwechsel sowie Scrollen geprüft. Anschließend ESI und ursprüngliche Fenstergröße
wiederhergestellt. Vorherige Programmdateien für Rücknahme:
`/private/tmp/eve-dev-code-before-layout-fix-1790330772`.

Seed einschließlich Manifest (30 Dateien) und vorhandene DEV-Arbeitskopie
(38 Dateien) direkt vor/nach Programmaustausch per SHA-256 unverändert. Keine
Benutzerdaten in Tests oder Git übernommen. Normale App nicht ersetzt oder beendet.
Keine Live-Service-Abnahme oder Nutzerabnahme behauptet. Keine weiteren offenen
Probleme in dieser Layoutkorrektur; weitere Funktionsarbeit ist nicht Bestandteil.


## 25.09.2026 – Geprüften Build auf normale App übertragen

Auf ausdrücklichen Benutzerauftrag den bereits geprüften Release-Build des Quellstands
`8beff4ce2bd2b439b0c621a69e4f504a07e44b05` auf die normale App unter Downloads übertragen.
Keine Codeänderung und kein zusätzlicher Datenexport. Bisherige App regulär beendet und
lokal unter `/private/tmp/eve-normal-build-before-layout-j520kqe9/` zur Rücknahme gesichert.
Paket mit unveränderter produktiver Bundle-ID lokal signiert; strikte Signaturprüfung
bestanden. Alle 38 vorhandenen Daten-/Einstellungsdateien waren unmittelbar vor/nach
Austausch per SHA-256 identisch. DEV-App bei dieser Übertragung unverändert.

Normale App anschließend regulär geöffnet: Dashboard vorhanden, Allgemeine Einstellungen
zeigen die Reiter vollständig unterhalb der Titelleiste. Die erfolgreichen Debug-/Release-
Builds und Tests der vorherigen Korrektur gelten für denselben unveränderten Build;
keine erneuten Fachtests mit Benutzerdaten durchgeführt. `dist/BUILD_INFO.json` aktualisiert.
Keine offenen Übertragungsprobleme, keine neue Funktionsplanung oder Live-Service-Abnahme.


## 26.09.2026 – Market Browser aus der Navigation entfernt

Auf Nutzerauftrag den eigenständigen Market Browser vollständig aus der
Hauptnavigation und aus den sichtbaren Modulhinweisen der ESI-Berechtigungen
entfernt. Der Dashboard-Hinweis bezeichnet die verbleibenden Abläufe nur noch
als Marktanalysen. Planner, Main-Hub-Chancen sowie Moon- und
Mineralien-Kaufanalyse behalten ihre bestehenden gemeinsamen Markt-, Struktur-
und Preisroutinen; Berechnungsregeln, Datenpfade und Berechtigungen wurden nicht
verändert.

Ein App-Test sichert ab, dass `marketBrowser` nicht mehr als primärer
Navigationsfall vorhanden ist. Der vollständige isolierte SwiftPM-Lauf besteht
mit 455 Tests; der ausdrücklich opt-in Real-SDE-Test bleibt wie vorgesehen
übersprungen. Das separate `EVEStaticDataKit` besteht mit 8 Tests einschließlich
dieses vorgesehenen Skips. Der native, unsignierte Xcode-Debug-Build endet mit
`BUILD SUCCEEDED`. Die vorhandenen Build-Ausgaben im synchronisierten
Projektpfad trugen zunächst Finder-/Resource-Fork-Metadaten; deshalb liefen die
erfolgreichen Prüfungen mit isolierten temporären Build-Verzeichnissen. Keine
Live-ESI- oder Nutzerabnahme behauptet.


## 26.09.2026 – Rekursive Produktionskalkulation entfernt

Auf Nutzerauftrag den eigenständigen Bereich „Rekursive Kalkulation“ aus der
Hauptnavigation und dem App-Build entfernt. Ebenfalls entfernt wurden dessen
dedizierter EVE-Zeilenimport, die erzwungene Vollproduktion herstellbarer
Zwischenprodukte, die besondere Main→Home-/Rückroutenprojektion, die
Produktionsbuch-Rekonstruktion und der separate Runtime-Einstieg.

Planner und Main-Hub-Chancen behalten den gemeinsamen rekursiven
Produktionsgraphen, Lager-/Reservierungslogik, Blueprintquellen, ME/TE,
Reaktionsformeln, Markt-, Installations- und Logistikberechnung. Der vom
Planner-Parametereditor weiterhin benötigte lokalisierte Zahlenparser wurde
neutral benannt und mit eigenem Regressionstest erhalten. Die laufende bzw.
installierte DEV-App wurde in diesem Schritt nicht ersetzt.

Der vollständige isolierte SwiftPM-Lauf besteht mit 450 Tests. Das separate
`EVEStaticDataKit` besteht mit 8 Tests einschließlich des vorgesehenen
opt-in Real-SDE-Skips. Beide Lokalisierungskataloge sind gültig; der native,
unsignierte Xcode-Debug-Build endet mit `BUILD SUCCEEDED`. Keine Live-ESI-,
installierte-App- oder Nutzerabnahme behauptet.


## 26.09.2026 – Eigenständige Industriejobs-Ansicht entfernt

Auf Nutzerauftrag den eigenständigen Bereich „Industriejobs“ aus der
Hauptnavigation und dem App-Build entfernt. Die ausschließlich dort verwendete
sortierbare Jobtabelle mit Status-/Aktivitätsfiltern, eigener Standortauflösung
und ihren Textressourcen wurde ebenfalls entfernt.

Die ESI-Jobabfrage, Quellzustände und per Charakter gespeicherten Job-Snapshots
bleiben erhalten. Das Dashboard integriert weiterhin Slot-Auslastung,
Aktivitätskapazitäten, bereite und bevorstehende Jobs; der vollständige
Dashboard-Refresh synchronisiert die Jobdaten weiterhin manuell und beim ersten
Aufruf eines App-Laufs. Nettowert behält aktive Fertigungs- und Reaktionsjobs
für die geschätzte laufende Produktion. Der Berechtigungsdialog nennt dafür nun
Dashboard und Nettowert statt des entfernten Bereichs. Die laufende bzw.
installierte DEV-App wurde nicht ersetzt.

Der vollständige isolierte SwiftPM-Lauf besteht mit 450 Tests. Das separate
`EVEStaticDataKit` besteht mit 8 Tests; beide Läufe enthalten nur den
vorgesehenen opt-in Real-SDE-Skip. Die deutschen und englischen
Lokalisierungskataloge sind gültig, und der native unsignierte Xcode-Debug-Build
endet mit `BUILD SUCCEEDED`. Keine Live-ESI-, installierte-App- oder
Nutzerabnahme behauptet.


## 27.09.2026 – Preisprofile und Sicherung in Einstellungen integriert

Auf Nutzerauftrag den gemeinsamen Toolbar-Einstieg „Preisprofile & Sicherung“
und die beiden eigenständigen Bereiche der Projektverwaltung entfernt. Manuelle
Preisprofile einschließlich Gültigkeit, Einzelpreisen, CSV-Import und
Bestätigungsvorschau sind nun direkt in den Markteinstellungen eingebettet.
Lokale Sicherung, Prüfung, vorbereitete Wiederherstellung, anonymisierter
Diagnoseexport und letzte Importberichte liegen in den allgemeinen Einstellungen.

Die zugehörigen Fachmodelle und Verträge bleiben erhalten: Projektzuweisungen
verwenden weiterhin manuelle Preisprofile, aktive Marktpreise bleiben der
Standard, und Wiederherstellungen werden weiterhin geprüft beim nächsten
App-Start ausgeführt. Automatische Sicherheitskopien für Migrationen und
SDE-Aktualisierungen wurden nicht verändert. Die laufende beziehungsweise
installierte DEV-App wurde in diesem Schritt nicht ersetzt.

Der vollständige isolierte SwiftPM-Lauf besteht mit 450 Tests. Das separate
`EVEStaticDataKit` besteht mit 8 Tests einschließlich des vorgesehenen opt-in
Real-SDE-Skips. Der native unsignierte Xcode-Debug-Build endet mit
`BUILD SUCCEEDED`; die einzige fachfremde Compiler-Warnung bleibt die bereits
bekannte TaskLocal-Abkündigung im ESI-Client. Keine Live-ESI-, installierte-App-
oder visuelle Nutzerabnahme behauptet.


## 27.09.2026 – Projektverwaltung in Planner-Abläufe integriert

Auf Nutzerauftrag den Toolbar-Einstieg „Projekte & Einkauf“ und den gemeinsamen,
bereichsumschaltenden Dialog „Projektverwaltung“ entfernt. Projektwahl und
-einstellungen sind jetzt unmittelbar im Planner sichtbar beziehungsweise
einklappbar. Nach einer Berechnung erscheinen Reservierungen bei der
Lagerverwendung sowie Einkaufsbudget und -fortschritt direkt nach der
Einkaufsliste. Manuelle Lager, Wissenschaftsaufträge und Verkaufsbelege bleiben
ausschließlich über ihre fachlich passenden Arbeitsbereiche erreichbar.

Die Fachmodelle und Funktionen bleiben erhalten: Projektlebenszyklus,
Lagerfreigaben, Preisprofilzuweisung, Kostenersatzwerte, persistente
Reservierungen, Konfliktauflösung, Budget, Teilkäufe und Exporte verwenden
weiterhin denselben `ConsolidationWorkspace`. Der Planner aktualisiert den für
Reservierungen erforderlichen ESI-Bestand weiterhin über seinen vorhandenen
Bestandsablauf. Eine Regression sichert ab, dass Projekte, Reservierungen und
Einkauf nicht erneut als Bereiche des gemeinsamen Dialogs erscheinen.

Der vollständige isolierte SwiftPM-Lauf besteht mit 450 Tests. Das separate
`EVEStaticDataKit` besteht mit 8 Tests einschließlich des vorgesehenen opt-in
Real-SDE-Skips. Der native unsignierte Xcode-Debug-Build endet mit
`BUILD SUCCEEDED`; die einzige fachfremde Compiler-Warnung bleibt die bereits
bekannte TaskLocal-Abkündigung im ESI-Client. Keine Live-ESI-, installierte-App-
oder visuelle Nutzerabnahme behauptet.


## 27.09.2026 – Wallet in das Dashboard integriert

Auf Nutzerauftrag den eigenständigen Wallet-Eintrag aus der Hauptnavigation und
die separate Wallet-Ansicht entfernt. Die Finanzsektion des Dashboards zeigt
weiterhin den verfügbaren Gesamtsaldo und jetzt zusätzlich je Charakter den
Quellzustand, den letzten Aktualisierungszeitpunkt, eine gezielte
Wallet-Aktualisierung und den unmittelbar zugehörigen Fehlerzustand. Der
Dashboard-Gesamtsync bleibt der gemeinsame Weg zur Aktualisierung aller
privaten Finanz-, Bestands- und Jobdaten.

Die bestehenden Wallet-Verträge und Routinen bleiben erhalten:
`WalletPortfolioSnapshot` summiert ausschließlich verfügbare Werte,
`CharacterWalletService` führt den gezielten ESI-Abruf aus, der letzte bekannte
Wert wird bei einem fehlgeschlagenen Abruf bewahrt und Snapshot-Metadaten werden
weiterhin zusammen mit dem Charakterstand gespeichert. Eine
Navigationsregression sichert ab, dass Wallet nicht erneut als eigenständiger
Bereich erscheint. Die laufende beziehungsweise installierte DEV-App wurde in
diesem Schritt nicht ersetzt.

Der vollständige isolierte SwiftPM-Lauf besteht mit 450 Tests. Das separate
`EVEStaticDataKit` besteht mit 8 Tests einschließlich des vorgesehenen opt-in
Real-SDE-Skips. Beide Lokalisierungskataloge sind gültig. Der native
unsignierte Xcode-Debug-Build endet mit `BUILD SUCCEEDED`; die einzige
fachfremde Compiler-Warnung bleibt die bereits bekannte TaskLocal-Abkündigung
im ESI-Client. Keine Live-ESI-, installierte-App- oder visuelle Nutzerabnahme
behauptet.


## 29.09.2026 – Horizontales Einstellungsmenü stabilisiert

Das horizontale Menü unter „Daten & Einstellungen“ ist nun ausschließlich an
die verfügbare Breite der Detailspalte gebunden. Zuvor konnte insbesondere der
intrinsisch breite ESI-Inhalt die Vermessung des oberen `safeAreaInset`
verbreitern und die Navigation unter die Sidebar verschieben. Ein
`GeometryReader` begrenzt jetzt sowohl den Seiteninhalt als auch den
Inset-Inhalt auf den realen Detailspaltenrahmen; überbreiter Inhalt wird an
dieser Grenze abgeschnitten, ohne Auswahlzustand, Navigationstitel oder
Datenlogik zu verändern. Bei ausreichender Breite bleibt der segmentierte
Picker zentriert, bei wenig Platz greift weiterhin die kompakte Menüauswahl.

Ein neuer Geometrietest vergleicht normale und absichtlich 4.000 Punkte breite
Seiteninhalte bei 900 × 540 und 2.555 × 1.300 Punkten. Er sichert ab, dass die
Navigation in beiden Fällen dieselben horizontalen Grenzen besitzt und nicht
aus der Detailspalte herausragt. Der vollständige isolierte SwiftPM-Lauf
besteht mit 451 Tests. Das separate `EVEStaticDataKit` besteht mit 8 Tests
einschließlich des vorgesehenen opt-in Real-SDE-Skips. Der native unsignierte
Xcode-Debug-Build endet mit `BUILD SUCCEEDED`; die native Xcode-Testaktion
besteht mit 412 Tests und `TEST SUCCEEDED`. Die bekannte fachfremde
TaskLocal-Abkündigung im ESI-Client bleibt unverändert.

Für die Sichtprüfung wurde eine isolierte, frisch gebaute Debug-App mit
getrenntem Datenverzeichnis verwendet. Alle sechs Einstellungsbereiche wurden
mehrfach gewechselt. Zusätzlich wurde die Sidebar ein- und ausgeblendet sowie
von 220 über 480 bis auf 1.600 Punkte verbreitert. Das Menü blieb jeweils in
der Detailspalte; bei der extrem schmalen Detailspalte erschien wie vorgesehen
die kompakte Auswahl. Die installierte DEV-App und reale ESI-Nutzerdaten wurden
nicht verändert.

## 02.10.2026 – Review-Fehler korrigiert und vollständige Wiederherstellung ergänzt

Auf Nutzerauftrag drei konkret reproduzierte Fehler im aktiven Projekt korrigiert:
Die Legacy-Übernahme veröffentlicht erst einen vollständigen WAL-bewussten
SQLite-Snapshot. Der Planner berechnet Zwischenprodukte nur für gekaufte und
aus dem Lager verbrauchte Mengen, wodurch der Teilbestandsfall 23 statt 38 ISK
ergibt und mit Übersicht sowie neuer Historie übereinstimmt. Das ESI-Kennzeichen
für Blueprint-Kopien bleibt durch Synchronisierung und Speicherung erhalten;
Kopien werden ausgeschlossen, unbekannte ältere Werte bleiben sichtbar unvollständig.

Die zusätzlich freigegebene vollständige Wiederherstellung aktiviert nach Neustart
und ausdrücklicher Bestätigung ausschließlich den gewählten früheren SwiftData-Bestand.
Beide Stände bleiben gesichert; es wird nicht zusammengeführt. Datensperre,
Unterprozess-Sperrerhalt, Modell-/Nutzdatenprüfung und ein dauerhaftes
Austauschprotokoll mit geprüfter Rücknahme schützen den Vorgang. Die aktuelle
V3-Kette wurde statt der veralteten Planannahme V2 verwendet. Vorhandene lokale
Dokumentations- und Konfigurationsänderungen wurden erhalten; kein Commit oder
Push durchgeführt.

Der vollständige isolierte SwiftPM-Lauf besteht mit 477 Fällen: 476 bestanden,
ein vorgesehener Real-SDE-Skip. Das separate Kit besteht mit 7 von 8 Fällen
plus einem Skip. Der native unsignierte Debug-/Testlauf endet mit
`TEST SUCCEEDED` (430 bestanden, ein Skip). Isolierter nativer Start und
separater V3-Prüfprozess sind erfolgreich. Quellen, gezielte Abbruch-/WAL-/
Migrations-/Bewertungsregressionen und verbleibende Grenzen stehen im
[Prüfnachweis](Documentation/REVIEW_FIXES_2026-10-02.md).

GPT-6.1 Sol High übernahm Kosten, Blueprint-Datenfluss, UI/Lokalisierung,
Regressionen und native Dateizuordnung; GPT-Astra High übernahm die komplexe
Wiederherstellung und ihre unabhängige Prüfung. Dabei entdeckte Lücken beim
Sperrerhalt des Prüfprozesses und bei bekannten JSON-Einstellungssnapshots wurden
vor dem erfolgreichen Abschluss korrigiert. Fremde gültige SQLite-Dateien werden
vor SwiftData zurückgewiesen. Live-, visuelle, vollständige VoiceOver- und
Eigentümerabnahmen bleiben offen; produktive Daten und installierte Apps wurden
nicht als Fixtures verwendet.

## 17.10.2026 – Kompaktes Dashboard mit gemeinsamen Analyseergebnissen

Der freigegebene Dashboardplan ist lokal umgesetzt. Unter der Kapazität stehen
abholbereite Jobs, die nächsten 48 Stunden und die fünf offenen Produktionsjobs
mit dem höchsten Rohstoffwert. Die ersten beiden Listen zeigen fünf Einträge
und lassen sich vollständig öffnen. Wallet- und Nettowertdetails sind zunächst
zugeklappt; das Finanzlayout verteilt die Breite 1:2 zugunsten des 280 Punkte
hohen Graphen. Schmale Fenster stapeln die Karten. Zeit- und Wertbeschriftungen
haben eigenen Platz; auch ein einzelner Nullwert wird auf seiner Wertachse
korrekt positioniert.

Die bestehende Produktionsbewertung liefert Einzeljobwerte an Top 5 und
Vermögenssumme. Fehlende Preise bleiben außerhalb der Rangfolge und sichtbar
unvollständig. Die Reaktionskarte verwendet alle negativen Ergebnisse des
gemeinsamen Snapshots mit dessen Markt, Runs und tatsächlichem Transportziel.
Ihr Detailknopf übergibt einen einmaligen Negativfilter. Die beiden
Einkaufsanalysen bereiten je Material eine gemeinsame Kaufempfehlung vor;
Dashboard, Detailansicht und Mineralienticker konsumieren diese Ergebnisse.
Der separate Tageshistorienabruf des Tickers ist entfernt. Identische laufende
Aktualisierungen werden geteilt, geänderte Kontexte nacheinander abgearbeitet
und Ergebnisse innerhalb von fünf Minuten wiederverwendet. Konfigurationsfremde
Ergebnisse werden nicht als aktuelle Empfehlungen dargestellt.

Abschließende Prüfung des fertigen Quellstands:

- Vollständiges SwiftPM: 39 App-Tests und 427 Core-Tests erfolgreich.
- Separates `EVEStaticDataKit`: 8 Tests erfolgreich.
- Nativer macOS-arm64-Debug-Build und Xcode-Tests erfolgreich; Ergebnisbericht
  meldet 434 bestandene Tests, keine Fehler und einen übersprungenen opt-in
  Test für ein echtes öffentliches SDE-Paket. Dynamische Parameter ergeben
  zusätzliche Einzelausführungen; die Zahl 434 folgt der Berichtszusammenfassung.
- Synthetische Komponentenansichten mit 0, 5 und 50 Einträgen bei 600, 1000
  und 1440 Punkten Breite gerendert und visuell geprüft; lange Namen, große
  ISK-Beträge, zugeklappte Charakterdetails und Graphbeschriftungen passen.
  Ein anfänglich zu knapp bemessener Testgrenzwert für drei gestapelte
  Aufklappknöpfe wurde korrigiert; der abschließende Lauf ist erfolgreich.
- `git diff --check` und beide Lokalisierungsdateien fehlerfrei geprüft.

Lokale Nachweise: `/private/tmp/eve-dashboard-20261017/swift-final-tests.log`,
`kit-tests.log`, `native-verified-tests.log` und
`native-verified-tests.xcresult` im selben Ordner. Die neun synthetischen
Renderbilder liegen im temporären Systemordner unter
`eve-dashboard-20261017/visual-checks/`.

Bestehende lokale Änderungen wurden erhalten. Das vorhandene Xcode-Projekt
wurde verwendet; diese Dashboardänderung benötigt keine zusätzlichen
Dateizuordnungen oder persistierten Schemas. Produktbeschreibung und Architektur
sind aktualisiert. Keine Veröffentlichung, Installation oder Prüfung mit
produktiven Charakterdaten; echte ESI-/SSO-, vollständige UI-/VoiceOver- und
Eigentümerabnahme bleiben offen. Die native Prüfung verwendete
`CODE_SIGNING_ALLOWED=NO` und ist keine notarierte Release-Auslieferung.

## 17.10.2026 – Aktualisierte Dashboard-App zum Ausprobieren bereitgestellt

Auf ausdrücklichen Wunsch wurde der aktuelle lokale Arbeitsstand als Release
mit dem vorhandenen `EVENexusSimple.xcodeproj` gebaut und separat nach
`/Users/svenstolze/Downloads/EVE New Eden Nexus - Assets, Industry, Markets-Dashboard-2026-10-17.app`
übertragen. Die ältere App vom 15.10.2026 wurde nicht überschrieben. Der Build
enthält HEAD `44d85b4d0bb44b5348e8944f7bd617ec0f7ba7d9` einschließlich der
vorhandenen lokalen Änderungen und des Dashboardumbaus; er stellt keinen
unveränderten Git-Release dar. Keine Codeänderung, kein Commit oder Push im
Rahmen dieses Build-Auftrags.

Der Release-Build endete mit Exit 0. Beide Architekturen `x86_64 arm64`, die
kanonische Bundle-ID, die neuen deutschen Dashboardressourcen sowie die lokale
Ad-hoc-Signatur einschließlich beider eingebetteter Frameworks wurden geprüft.
Ein Start mit separatem leerem Application-Support-Ordner, eigener
Test-Einstellungsdomäne, deaktivierten Hintergrunddiensten und automatischem
Beenden nach dem Öffnen des Test-Stores endete mit Exit 0. Nach dem Übertragen
nach Downloads wurde die vollständige Signatur nochmals erfolgreich geprüft;
der Finder zeigt die neue Datei. Die normale App wurde nicht mit produktiven
Daten gestartet. Beim späteren Nutzerstart verwendet sie die unveränderte
kanonische Datenidentität und damit den vorhandenen Datenstand.

Quelleninventar und erneuter Prüfsummenvergleich belegen unveränderte
Build-Eingaben während der Erstellung. Nachweise liegen unter
`/private/tmp/eve-dashboard-release-20261017.OgLPkU/`: `release-build.log`,
`source-manifest.sha256`, `source-verification.log`, `startup-smoke.log`,
`signature-verification.log` und `app-binary.sha256`.
Xcode gab neben bestehenden Swift-/Simulatorwarnungen eine widersprüchliche
Diagnose über einen Compile-Aufruf mit Exit 0 aus; der Gesamtbuild, die
Paketprüfung und der isolierte Start waren erfolgreich. Die vollständigen
automatischen Tests des Dashboardumbaus wurden im vorigen Schritt bestanden
und bei diesem unveränderten Build-Auftrag nicht erneut ausgeführt.
Die Ausgabe ist lokal signiert, nicht notarisiert; Live-Dashboard- und
Eigentümerabnahme erfolgen durch den Nutzer.

## 17.10.2026 – Drei Marktübersichten direkt nebeneinander

Auf Wunsch stehen negative Reaktionen, Mondmaterialkaufanalyse und
Mineralienkaufanalyse jetzt unter dem Mineralienticker in einer gemeinsamen
Zeile mit drei gleich breiten, oben ausgerichteten Karten. Das vorhandene
responsive Kartenlayout stapelt sie nur bei zu geringer Fensterbreite.
Berechnungen, gemeinsame Datenquellen, Aufklappverhalten und Kopieraktionen
bleiben erhalten. Produktbeschreibung ist aktualisiert; bestehende lokale
Änderungen wurden erhalten.

Die vollständigen SwiftPM-Prüfungen sind erfolgreich (39 App- und 427
Core-Tests), ebenso das separate StaticDataKit (8 Tests) und der native
macOS-Debug-Build mit Tests (434 bestanden, ein opt-in Echt-SDE-Test
übersprungen). Die vorhandenen Layoutprüfungen für das verwendete
Dreispaltenlayout sind enthalten. Nachweise:
`/private/tmp/eve-dashboard-20261017/swift-market-layout-tests.log`,
`kit-market-layout-tests.log`, `native-market-layout-tests.log` und
`native-market-layout-tests.xcresult` im selben Ordner.

Zusätzlich wurde die Universal-Release-App neu gebaut, lokal ad-hoc-signiert
und mit isolierten leeren Testdaten und deaktivierten Hintergrunddiensten
erfolgreich bis zum Öffnen des Stores gestartet. Sie liegt separat als
`/Users/svenstolze/Downloads/EVE New Eden Nexus - Assets, Industry, Markets-Dashboard-2026-10-17-v2.app`
bereit und wurde im Finder angezeigt. Frühere App-Dateien bleiben erhalten.
Build-, Quellen-, Signatur- und Startnachweise liegen unter
`/private/tmp/eve-dashboard-market-layout-20261017.VpHSj3/`.
`git diff --check` ist erfolgreich. Kein Commit, Push oder produktiver
Teststart; die App ist nicht notarisiert. Nutzerabnahme der neuen Anordnung
bleibt offen.

## 19.10.2026 – Übergabe an Claude, neuer Projektordner, Feature-Sperre aufgehoben

Auf Wunsch des Nutzers wird das bisher mit Codex entwickelte Projekt mit Claude
weitergeführt. Anlass für den Umzug: Im iCloud-synchronisierten Ordner
`~/Documents/EVE New Eden Nexus - Assets, Industry, Markets` waren nahezu alle
Quell-, Test- und `.git`-Dateien ausgelagert („nur in iCloud“). Der Nutzer hat
das Projekt nach `/Users/svenstolze/Developer/EVE New Eden Nexus - Assets, Industry, Markets`
kopiert; das ist der neue einzige Arbeitsstand.

Änderungen (nur Steuerdokumente, kein Code): neuer Pfad in AGENTS, README,
WORKFLOW und PROJECT_STATE; neue `CLAUDE.md`, die `AGENTS.md` einbindet;
MODEL_POLICY nach Werkzeug getrennt (Codex-Vorgabe unverändert, für Claude keine
feste Vorgabe); die Sperre gegen neue Funktionen in AGENTS, WORKFLOW, ROADMAP und
PROJECT_STATE ist aufgehoben – Weiterentwicklung nur auf ausdrücklichen Auftrag.
Datierte Nachweise unter `Documentation/` nennen weiterhin den alten Pfad und
bleiben als historische Belege unverändert.

Prüfung: Im neuen Ordner sind alle 367 Projektdateien lesbar; Git erkennt Branch
`consolidation/2026-09-25-single-source`, HEAD `44d85b4`. Die uncommitteten
Codex-Änderungen (29 geänderte, 4 neue Dateien) sind unverändert erhalten.
Kein Build/Test ausgeführt (Bearbeitung ohne Xcode-Umgebung), kein Commit, kein Push.
Offen: uncommittete Änderungen auf dem Mac prüfen, testen und committen; alte
Kopie unter `~/Documents` umbenennen oder entfernen.

## 19.10.2026 – Uncommittete Codex-Änderungen im neuen Ordner verifiziert

Auftrag: den uncommitteten Stand auf `consolidation/2026-09-25-single-source`
(HEAD `44d85b4`) sichten, Zustand bewerten und das Begonnene abschließen.
Umfang: Review-Fehlerkorrekturen und vollständige Wiederherstellung (02.10.),
kompaktes Dashboard und Marktübersichten (17.10.), Steuerdokumente (19.10.).
Ergebnis: Die Arbeit war inhaltlich abgeschlossen; offen war nur die erneute
Prüfung nach dem Ordnerumzug. Keine Codeänderung nötig.

Prüfung (Claude, Xcode 27.1, Swift 6.4, isolierte Pfade unter
`/private/tmp/eve-claude-verify-20261019/`, eigener Application-Support-Root,
eigene Preferences-Suite, `EVE_NEXUS_DISABLE_BACKGROUND_SERVICES=1`):

- SwiftPM `swift test --disable-sandbox`: 427 Core- und 39 App-Swift-Testing-Fälle
  sowie 19 XCTest-Fälle bestanden, ein vorgesehener Real-SDE-Skip; Exit 0
  (`swift-tests.log`).
- `Packages/EVEStaticDataKit`: 8 Fälle, 7 bestanden, ein Real-SDE-Skip
  (`kit-tests.log`).
- Natives `xcodebuild` Scheme `EVENexusSimple`, Debug, macOS arm64,
  `CODE_SIGNING_ALLOWED=NO build test`: `BUILD SUCCEEDED`, `TEST SUCCEEDED`,
  434 bestanden, ein Skip (`native-tests.log`, `native-tests.xcresult`).
- Neue Dateien `StoreFullRestore.swift`, `FullStoreRecovery.swift` und
  `StoreFullRestoreTests.swift` sind in SwiftPM und in den Xcode-Build-Phasen
  enthalten; `git diff --check` fehlerfrei; DE-/EN-Kataloge mit `plutil -lint`
  gültig, ohne doppelte Schlüssel und ohne neue Abdeckungslücken gegenüber HEAD.

Offen: lokaler Commit (nur auf ausdrücklichen Auftrag), Live-ESI-/SSO-,
visuelle, VoiceOver- und Eigentümerabnahme. Kein Push. Anschließend auf
Nutzerauftrag lokal als `90b4cc4` committet. Die alte Kopie hat der Nutzer in
`~/Documents/EVE New Eden Nexus - Assets, Industry, Markets - Alt` umbenannt;
sie ist kein Arbeitsstand.

## 19.10.2026 – Übernahmeprüfung durch Claude auf HEAD `81d258b`

Auftrag: nach der Übernahme von Codex alle Prüfungen isoliert ausführen und den
Arbeitsstand committen. Vorgefunden: Arbeitsbaum sauber, HEAD `81d258b`; die
erwarteten rund 39 uncommitteten Änderungen waren bereits als `90b4cc4`
committet. Keine Codeänderung.

Prüfung (Xcode 27.1, Swift 6.4, macOS arm64; Daten, Preferences-Suite
`com.local.EVENexusSimple.claude-handover-20261019`, Modulcaches, TMPDIR und
DerivedData unter `/private/tmp/eve-nexus-claude-handover-20261019/`,
`EVE_NEXUS_DISABLE_BACKGROUND_SERVICES=1`):

- `swift test --disable-sandbox`: 427 Core- und 39 App-Swift-Testing-Fälle sowie
  19 XCTest-Fälle bestanden, ein Real-SDE-Skip; Exit 0 (`swift-tests.log`).
- `Packages/EVEStaticDataKit`: 8 Fälle, ein Real-SDE-Skip; Exit 0 (`kit-tests.log`).
- `xcodebuild` Scheme `EVENexusSimple`, Debug, `platform=macOS,arch=arm64`,
  `CODE_SIGNING_ALLOWED=NO`: `BUILD SUCCEEDED` (`native-build.log`),
  `TEST SUCCEEDED` mit 434 bestanden, ein Skip (`native-tests.log`,
  `native-tests.xcresult`).
- `git diff --check` fehlerfrei (`diff-check.log`).

Offen: Live-ESI-/SSO-, visuelle, VoiceOver- und Eigentümerabnahme. Kein Push.

## 19.10.2026 – Eigentümerprüfung, Blueprint-Standorte, VoiceOver

Eigentümerprüfung mit dem signierten Debug-Build
`~/Developer/EVE New Eden Nexus Builds/2026-10-19-debug-8961e00/` (Apple
Development, Team `99K5WATB4A`, nicht notarisiert), vorher Datensicherung durch
den Eigentümer: SSO und ESI funktionieren live; Dashboard, Märkte, Kosten und
Blueprint-Kopien in Ordnung.

Fehler: In der Blueprint-Übersicht standen BPO und BPC immer bei „Unbekannter
Ort“. Ursache: `BlueprintsView` nutzte die rohe ESI-`location_id`; bei
Blueprints in Containern, Schiffen oder Büros ist das die Item-ID des Behälters,
und alle IDs ab 10¹² (auch nicht eingerichtete Spielerstrukturen) wurden ohne
Namensquelle verworfen. Korrektur: neue Core-Funktion
`AssetWarehouse.rootLocationsByItemID()` (auch von `ProductionTree` genutzt,
fachlich unverändert); die Übersicht ordnet Blueprints damit über den
Asset-Bestand der Charaktere ihrem Wurzelstandort zu und nimmt den gespeicherten
Strukturnamen, dann die eingerichtete Struktur, dann den öffentlichen ESI-Namen.
Nicht auflösbare Orte bleiben ausdrücklich unbekannt. Neuer Test
`mapsNestedBlueprintItemsToTheirNamedRootStructure` mit synthetischen Daten.

VoiceOver: auf Entscheidung des Eigentümers kein Abnahmeschritt mehr, da es nur
im Hauptmenü zuverlässig funktioniert; Code und Beschriftungen unverändert.

Prüfung (isoliert, `/private/tmp/eve-nexus-claude-bplocations-20261019/`):
SwiftPM 428 Core- und 39 App-Swift-Testing- sowie 19 XCTest-Fälle bestanden, ein
Real-SDE-Skip; Kit 8 Fälle, ein Skip; `xcodebuild` Debug arm64 `BUILD SUCCEEDED`
und `TEST SUCCEEDED` (435 bestanden, ein Skip); `git diff --check` fehlerfrei.

Live geprüft: Mit dem signierten Build
`~/Developer/EVE New Eden Nexus Builds/2026-10-19-debug-8961e00-bplocations/`
(Basis `8961e00` plus diese Korrektur) hat der Eigentümer die korrekten
Blueprint-Standorte bestätigt. Auf Auftrag lokal committet.

Offen: Real-SDE-Tests (opt-in), Tastaturprüfung, Notarisierung. Kein Push.

## 19.10.2026 – Push, Sicherungs-Tag, Arbeitsbranch `main`

Auf Auftrag des Eigentümers: `consolidation/2026-09-25-single-source` per
Fast-Forward nach `origin/main` gepusht (`44d85b4..ce5eb0b`, vorher Suche nach
Tokens und Schlüsseln ohne Fund); lokaler `main` von `c50e005` auf `ce5eb0b`
nachgezogen; annotierter Tag `stand-2026-10-19` auf `ce5eb0b` gesetzt und
gepusht; Konsolidierungsbranch lokal gelöscht (vollständig in `main`
enthalten). AGENTS.md und WORKFLOW.md: Arbeitsbranch `main`; Commit, Push und
Tags nur auf ausdrücklichen Auftrag, weiterhin kein Force-Push und kein
Umschreiben der Historie. Keine Codeänderung, daher kein Testlauf.
Diese Steuerdatei-Änderungen auf Auftrag auf `main` committet und nach
`origin` gepusht.

## 19.10.2026 – Fertigungsprojekte aus dem Planner entfernt

Auftrag des Eigentümers: Den Bereich „Produktionsprojekt“ aus Code, Berechnung und Workflow
entfernen; nur das Produkt eintragen und rechnen lassen. Entscheidungen: Reservierungen und
Einkaufsbudget/-fortschritt ganz entfernen, Wissenschaftsaufträge global, manuelle Lager nicht
einrechnen. Details: `Documentation/Consolidation/DECISIONS.md`.

Umsetzung:
- **Planner:** Ohne Projektpanel sowie ohne Reservierungs- und Einkaufspanel. Die Sperre „Ein aktives
  Fertigungsprojekt auswählen“ ist entfernt. Eingabe und Plan kommen ausschließlich aus
  `StoredPlannerDraft`/`StoredPlan`. Kein projektbezogener Bestandsersatz und keine Reservierungen aus
  Plänen anderer Projekte mehr. Die Wissenschaftsversorgung kommt aus allen nicht archivierten Aufträgen.
- **Core:** Projekt-, Reservierungs-, Konflikt-, Einkaufs- und Budgetlogik entfernt. Die Datenfelder
  bleiben als Altdaten erhalten. `SavedScienceJob.projectID` ist optional. `validate()` prüft keine
  Projektbezüge mehr.
- **Wissenschaftsansicht** ohne Projektauswahl. Preisprofile sind Referenzpreise; der Marktimport
  liest den aktuellen Plan. Diagnoseexport weist Altdaten getrennt aus. Der Erststart legt kein Projekt an.
- **Tests:** Projekt-, Reservierungs- und Budgettests entfernt. Neu sind Altdaten-Roundtrip, globale
  Wissenschaftsreservierungen, Lager-Vorschau, Revisions- und Bestandsinvalidierung ohne Projekte sowie
  Migration ohne Projektanlage.

Prüfung: SwiftPM 422 Core- und 39 App-Swift-Testing- sowie 19 XCTest-Fälle bestanden, ein
Real-SDE-Skip. Kit 8 Fälle bestanden. `xcodebuild` Debug arm64 `TEST SUCCEEDED`. `git diff --check`
fehlerfrei. Hinweis: SwiftPM-Builds scheiterten zunächst am Codesign wegen erweiterter Attribute im
`.build`-Ordner; nach `xattr -cr` auf die Build-Produkte erfolgreich.

Live geprüft: Der Eigentümer hat im Debug-Build aus Xcode eine Ishtar-Berechnung ohne Projekt
bestätigt; BPO/BPC-Quellen und Reaktionsgruppen funktionieren. Auf Auftrag lokal committet.

Offen: Neustart-Wiederherstellung und Wissenschaftsauftrag mit Versorgung nicht gesondert live
geprüft. Weitere Hinweise aus der Live-Prüfung (Finanzübersicht, Sofortverkauf, Compressed-Erze,
belegte BPOs) sind eigene Aufträge.

## 19.10.2026 – Freighter und Jump Freighter als Large Ships

Auftrag des Eigentümers aus der Live-Prüfung: Items sollen an den in den Einstellungen je
Produktklasse festgelegten Stationen gebaut werden; Jump Freighter gehören dabei zu den Large Ships,
nicht zu den Capitals. Eigentümerentscheid: Freighter und Jump Freighter werden „Large“.

Befund: Die Zuordnung je Produktklasse funktionierte. Die feste Einordnung in
`SQLiteStaticCatalog.manufacturingCategory` zählte „Freighter“ und „Jump Freighter“ aber zu
Capital. Dadurch liefen sie an die Capital-Anlage mit Capital-Rig-Boni.

Änderung: Beide Gruppen sind jetzt Large. Die Selbstsprung-Regel (`CapitalSelfJumpPolicy`)
hing zusätzlich an der Kategorie Capital. Sie entscheidet jetzt nur über die sprungfähige
Schiffsgruppe, damit ein gebauter Jump Freighter weiterhin selbst springt. Die Highsec-Regel
für Capitals bleibt im Ergebnis unverändert, weil Frachter dort schon Ausnahmen waren.

Prüfung: Neue Tests zur Einordnung und zum Selbstsprung eines als Large eingeordneten Jump
Freighters. SwiftPM: 423 Core- und 39 App-Swift-Testing- sowie 19 XCTest-Fälle bestanden, ein
Real-SDE-Skip. `xcodebuild` Debug arm64 `TEST SUCCEEDED`. `git diff --check` fehlerfrei.

Offen: Live-Prüfung mit einem Jump Freighter im Planner (Anlage, Rig-Boni, Selbstsprung in der
Logistik). Nicht committet.

## 19.10.2026 – Kein Kauf nicht transportierbarer Items in der Kauf-/Bauanalyse

Auftrag des Eigentümers aus der Live-Prüfung: „Empfehlungen übernehmen“ hat zum Beispiel
Freighter am Main Hub gekauft statt gebaut. Items, die nicht per Jump Freighter oder Vertrag
transportiert werden können, müssen an der Produktionsstation gebaut werden.

Ursache: In der Logistikrechnung wurde ein Item, das verpackt größer als das Transportlimit ist
(bei dir 350.000 m³), nur mit einer Warnung aus der Fracht genommen. Die Kauf-Variante erhielt
dadurch 0 ISK Transport und wirkte günstiger.

Änderung: In `makeOrBuyAnalysis` gilt ein solcher Kauf als unmöglich. Kaufkosten und
Kauflogistik sind nicht verfügbar, die Empfehlung lautet „Bauen“ mit der Warnung
`make-or-buy.purchase-not-transportable`, und die Übernahme setzt das Item auf Bauen. Liegt der
Main Hub an der Anlage selbst, gibt es keinen Transport, und der Kauf bleibt vergleichbar. Eine
manuell gewählte Bezugsart „Kaufen“ wird nicht gesperrt; dort bleibt die bestehende
Logistikwarnung sichtbar.

Prüfung: Der bestehende Kauf-/Bauanalysetest prüft zusätzlich eine 400.000-m³-Komponente
(Empfehlung Bauen, kein Kaufpreis, Übernahme Bauen). SwiftPM: 423 Core- und 39 App-Tests
bestanden, XCTest grün. `xcodebuild` Debug arm64 `TEST SUCCEEDED`. `git diff --check` fehlerfrei.

Offen: Live-Prüfung mit einem Jump Freighter (Freighter als Komponente). Nicht committet.

## 19.10.2026 – Eigene Blueprints mit 0 ISK, Kosten pro Einheit inklusive Lieferung

Befund aus der Live-Prüfung: „Produktionskosten inklusive Lieferung“ war im Ark-Plan nicht
verfügbar, obwohl Zwischensumme (5,25 Mrd. ISK) und Lieferung (348 Mio. ISK) angezeigt wurden.
Ursache: 26 gebaute Knoten mit eigener BPO/BPC ohne eingetragene Kosten. Nach der bisherigen Regel
blieb die Gesamtsumme deshalb unverfügbar. Zwischensumme und Kosten pro Einheit zeigten trotzdem
nur die bekannten Blueprint-Kosten, und „pro Einheit“ rechnete ohne Lieferung, obwohl die Erklärung
„inklusive Lieferung“ sagte.

Eigentümerentscheide:
- Eigene BPOs/BPCs ohne Betrag zählen mit 0 ISK.
- Kosten pro Einheit enthalten die Lieferung.

Änderung:
- `ProductionTreeBlueprintCostProjector` ordnet `useOwnedBPO`/`useOwnedBPC` ohne Betrag eine
  0-ISK-Zuordnung zu. Kopieren, Invention und Käufe brauchen weiterhin einen Betrag.
- Neuer Hinweis `industry.blueprint-owned-counted-zero`.
- `productionCostPerOutputUnit` basiert auf `totalProductionCost`.
- Deutsche Übersetzung der Erklärung ergänzt.

Prüfung: Projektor-Test erweitert (eigene BPO/BPC → 0 ISK; Invention, Kopie und fehlender Blueprint
bleiben ungelöst). Die Kosten-pro-Einheit-Erwartungen in zwei Tests sind auf die neue Regel
umgestellt. SwiftPM: 423 Core- und 39 App-Tests bestanden. `xcodebuild` Debug arm64 `TEST SUCCEEDED`.
`git diff --check` fehlerfrei.

Offen: Live-Prüfung im Ark-Plan. Ob alle 26 Knoten eigene Blueprints sind, zeigt erst diese
Prüfung; ohne Blueprint bleibt die Summe weiter unverfügbar. Nicht committet.

## 19.10.2026 – Nur Standardmineralien, verständliche Planner-Warnungen

Auftrag des Eigentümers aus der Live-Prüfung:
1. Die Mineralien-Kaufempfehlung zeigte 15 Items, darunter seltene Sondermineralien
   (Chromodynamic Tricarboxyls, Neo-Jadarite, Eleutrium, Crystalline Raspite/Polycrase/
   Moissanite/Kangite). Sie spielen im Spiel keine Rolle und sollen verschwinden.
2. Die Planner-Warnungen waren unverständlich (Typ-IDs statt Namen, Informationshinweise
   gemischt mit echten Problemen). Nur entscheidende Warnungen mit echten Namen anzeigen.

Änderung:
- `MaterialPurchaseCatalogKind.includedTypeIDs` beschränkt `.minerals` auf die acht
  Standardmineralien (34–40, 11399); `SQLiteStaticCatalog.materialPurchaseCatalog` filtert
  danach. Analyse, Kaufempfehlung und Dashboard-Ticker nutzen denselben Katalog. Erklärtext
  (de/en) angepasst. Mondmaterialien unverändert.
- `IndustryWarningText.blueprintRunsShort` als gemeinsame Formulierung für
  `industry.blueprint-supply-insufficient-runs` in Planner und Produktionsbaum, mit
  Blueprintnamen statt Typ-ID. Der Planner löst den Namen über den SDE-Katalog auf; ohne
  Namen bleibt „an unresolved Blueprint (type ID …)“ sichtbar.
- `logistics.single-item-volume-exceeded` nennt den Itemnamen und sagt, dass das Item
  manuell transportiert werden muss. `industry.warehouse-source-not-fresh` umformuliert.
- `PlannerView.decisiveWarnings` blendet `.information` aus, entfernt gleichlautende
  Meldungen und stellt blockierende Warnungen voran. Codes, Schweregrade und Rechenregeln
  sind unverändert; nur die Anzeige im Warnungspanel ist gefiltert.

Prüfung: Katalogtest um Crystalline Kangite in Gruppe 18 erweitert (wird ausgeschlossen);
App-Test für Filter, Deduplizierung, Reihenfolge und Blueprint-Text; Logistiktest prüft den
neuen Text ohne „Type “-Präfix. SwiftPM: 423 Core-Tests und App-Tests bestanden,
`EVEStaticDataKit` 8 Tests bestanden. `xcodebuild` Debug arm64 `TEST SUCCEEDED`;
der Erklärtext in den `.strings`-Dateien wurde danach angepasst und mit `plutil -lint` und
`swift build` geprüft. `git diff --check` fehlerfrei.

Offen: Meldungstexte bleiben englisch (keine Lokalisierung dynamischer Warnungen).
Live-Prüfung durch den Eigentümer. Nicht committet.

## 19.10.2026 – Bauplanauswahl nach Ort, Runs, ME und TE

Auftrag des Eigentümers: In der Auswahl des bevorzugten konkreten Bauplans standen
Item-IDs („Item 1037196637011 · 6 runs · ME 10 · TE 20“). Wichtig sind stattdessen Standort,
ME, Runs und TE; der Bauplanname steht bereits darüber. Gleiche Baupläne sollen als
„10× … ME 9 · TE 14“ zusammengefasst werden.

Änderung:
- Gemeinsame Aufbereitung `ConcreteBlueprintSourceMenu` (in `PlaceholderViews.swift`) für
  Planner (**Bevorzugter Bauplan**) und Produktionsbaum (**Konkreter Bauplan**). Titel:
  Anzahl bei mehr als einem Exemplar, Standort (bzw. „Ort ungeklärt“, „(anderer Ort)“),
  Runs, ME, TE und bei Verträgen/Marktaufträgen der Preis. Keine Item-, Vertrags- oder
  Auftrags-IDs mehr.
- Gruppierung nach Original/Kopie, Produktionsort ja/nein, Standortname, Runs, ME, TE und
  Preis; Reihenfolge bleibt die bisherige (Produktionsort zuerst).
- Auswahl eines Eintrags speichert alle Instanzen der Gruppe als bevorzugte Quellen; die
  Zuteilung (`BlueprintSupplyPlanner`, unverändert) ordnet sie entsprechend vor. Jede
  Instanz bleibt ein eigener Fertigungsjob.
- Neue Lokalisierungen (de/en) für Ort ungeklärt, anderer Ort, 1 Durchlauf, unbegrenzte
  Durchläufe und die bisher unübersetzten Picker-Beschriftungen.

Prüfung: App-Test `testConcreteBlueprintChoicesMergeIdenticalCopiesWithoutItemIDs`
(Gruppierung, Reihenfolge, Titel ohne IDs, Auswahl-Zuordnung). `swift test` bestanden
(423 Core-Tests, App-Tests inkl. neuem Test), `EVEStaticDataKit` 8 Tests bestanden,
`xcodebuild` Debug arm64 `TEST SUCCEEDED`, `plutil -lint` für beide `.strings` OK.

Offen: Sichtprüfung in der laufenden App durch den Eigentümer. Nicht committet.

## 19.10.2026 – Eigentümerabnahme für Commit `dcc067e`

Der Eigentümer hat die Änderungen aus Commit `dcc067e` in der laufenden App geprüft und als in
Ordnung abgenommen: Standardmineralien, Planner-Warnungen, Bauplanauswahl nach Ort/Runs/ME/TE,
eigene Blueprints mit 0 ISK und Kosten pro Einheit inklusive Lieferung, Kauf-/Bauanalyse für
nicht transportierbare Items sowie Freighter und Jump Freighter als Large Ships. Die vorherigen
Einträge vom 19.10.2026 mit dem Vermerk „Nicht committet“ sind damit committet, gepusht
(`origin/main`) und vom Eigentümer abgenommen.

Offen: nichts aus diesen Aufträgen. Warnungstexte bleiben englisch (bewusst nicht Teil des
Auftrags).

## 19.10.2026 – Komprimiertes Erz statt Mineralien im Planner überprüft

Auftrag des Eigentümers: Prüfen, dass der Planner Mineralbedarf lieber als komprimiertes
Erz am Main Hub kauft und zum Home Hub liefert, weil die Lieferung der Mineralien selbst
zu teuer ist.

Befund:
- Die Prüfung existierte bereits (`optimizeCompressedOreRefining`). In der lokalen
  Production Basis des Eigentümers ist sie jedoch **ausgeschaltet**. Der Planner gab dazu
  keinen Hinweis. Zusätzlich hat die Tatara „B9E-H6 - GEZ T2 React Reproc“ keine
  bestätigte Refining-Gebühr; ohne sie gilt die Anlage nicht als Refining-fähig.
  Die lokalen Daten wurden nur aus einer Kopie gelesen und nicht verändert.
- Zum Vergleich der letzte Ark-Plan: etwa 21,7 Mio. Mineralieneinheiten, also etwa
  217.000 m³. Bei 900 ISK/m³ kostet die direkte Lieferung damit etwa 195 Mio. ISK.
- Schwächen im Code: Ein Erz musste eine Mineralposition allein vollständig decken.
  Reichte die Markttiefe nicht, fiel es ganz weg. Außerdem wurden Erz- und
  vermiedener Mineraltransport je Vorschlag getrennt auf Millionen gerundet,
  nicht im gemeinsamen Lieferpaket bewertet.

Änderung:
- Jeder Erzvorschlag wird über die Kurierkosten des gemeinsamen Lieferpakets
  Main Hub → Home Hub bewertet: verbleibende Direktkäufe plus bereits gewählte Erze,
  vorher und nachher. Grundlage sind dieselbe Vertragsaufteilung und Rundung.
- Reicht die Markttiefe nicht aus, werden die tatsächlich verfügbaren ganzen Chargen
  gekauft. Den Rest decken andere Erze oder der Direktkauf. Dazu gibt es den neuen
  Hinweis `refining.ore-depth-limited`.
- Ist der Vergleich ausgeschaltet und es existiert ein passendes komprimiertes Erz für
  gelieferte Mineralien, zeigt der Planner `refining.comparison-disabled` im Bereich
  **Compressed-Ore-Vergleich** (de/en lokalisiert). Der Grundtext dieses Bereichs wird
  jetzt über die Lokalisierung ausgegeben.
- Die abschließende Gesamtprüfung beider Wege und alle übrigen Rechenregeln
  (Ausbeute, Chargenrundung, Gebühr, Überschuss ohne Wertgutschrift) bleiben
  unverändert.

Prüfung: Neue Core-Tests `compressedOreIsValuedInsideTheSharedInboundCourierCargo`,
`compressedOreUsesAvailableDepthAndKeepsTheRestDirect` und
`disabledCompressedOreComparisonIsReportedForShippedMinerals`. `swift test` bestanden
(426 Core-Tests, 39 App-Tests), `EVEStaticDataKit` 8 Tests bestanden, `xcodebuild` Debug arm64 `TEST SUCCEEDED`,
`plutil -lint` für beide `.strings` OK.

Offen: Der Eigentümer muss den Vergleich in **Data & Settings → Industrie**
einschalten und die Refining-Gebühr der Tatara bestätigen; danach neu berechnen.
Nicht modelliert ist der Weitertransport der Mineralien von der Refining-Anlage
(B9E-H6) zum Produktionsort (UALX-3). Nicht committet; keine Eigentümerabnahme.

## 19.10.2026 – Standard-Refining-Gebühr 1 % für Tatara

Auftrag des Eigentümers: Für die Tatara als Standard eine Refining-Gebühr von 1 % einrichten.

Änderung:
- `IndustryStructureKind.defaultReprocessingTaxRate` ist für `.tatara` 1 %, für alle anderen
  Anlagen `nil`. `ConfiguredIndustryStructure.effectiveReprocessingTaxRate` verwendet die
  eingetragene Gebühr, sonst diesen Standard. Readiness-Prüfung und Planner rechnen damit.
- Die gespeicherte Gebühr bleibt unverändert, ein leeres Feld also `nil`. Ein eingetragener
  Wert, auch 0 %, hat Vorrang. Es gibt keine Migration und keine Schemaänderung.
- Das Einstellungsfeld zeigt bei einer Tatara den Platzhalter „Standard 1 %“ und einen
  angepassten Hinweistext (de/en).
- Folge für den Eigentümerstand: Die Tatara „B9E-H6 - GEZ T2 React Reproc“ (Gebührenfeld leer)
  ist damit Refining-fähig. Der Compressed-Ore-Vergleich selbst muss weiterhin in
  **Daten & Einstellungen → Industrie** eingeschaltet werden.

Prüfung: Test `tataraUsesTheOnePercentStandardUntilATaxIsEntered`. Der Readiness-Test
verwendet für den Fall „Gebühr unbekannt“ jetzt eine Athanor. `swift test` bestanden
(427 Core-Tests, 39 App-Tests), `EVEStaticDataKit` 8 Tests bestanden, `xcodebuild` Debug
arm64 `TEST SUCCEEDED`, `plutil -lint` für beide `.strings` OK.

Offen: Sichtprüfung in der App durch den Eigentümer. Nicht committet.

## 19.10.2026 – Standard-Refining-Gebühr 1 % für alle Spielerstrukturen

Auftrag des Eigentümers: Bei allen Strukturservices soll standardmäßig 1 % Servicegebühr
anfallen; eine Änderung bleibt in den Einstellungen möglich.

Änderung: `IndustryStructureKind.defaultReprocessingTaxRate` ist jetzt für jeden Strukturtyp außer
`.npcStation` 1 %, nicht mehr nur für die Tatara. Ein eingetragener Wert (auch 0 %) hat Vorrang;
gespeicherte Werte bleiben unverändert, ein leeres Feld also `nil`. Das Einstellungsfeld zeigt
„Standard 1 %“, der Hinweistext spricht vom Strukturstandard (de/en). Die Job-Facility-Tax für
Fertigung, Reaktionen und Forschung (`facilityTaxRate`) ist von dieser Änderung nicht betroffen.

Prüfung: `playerStructuresUseTheOnePercentStandardUntilATaxIsEntered` prüft alle Strukturtypen
außer der NPC-Station sowie den Vorrang eingetragener Werte. Der Readiness-Test erwartet für eine
Athanor ohne Service nur noch die fehlenden Angaben zu Service und Ausbeute. `swift test`
bestanden (427 Core-Tests, 39 App-Tests), `EVEStaticDataKit` 8 Tests bestanden, `xcodebuild`
Debug arm64 `TEST SUCCEEDED`, `plutil -lint` OK.

Offen: Ob die Job-Facility-Tax ebenfalls einen Standard von 1 % erhalten soll, ist noch nicht
entschieden. Sichtprüfung in der App durch den Eigentümer. Nicht committet.

## 19.10.2026 – Standard-Facility-Tax 1 % für Fertigung, Reaktionen und Forschung

Auftrag des Eigentümers: Die Job-Facility-Tax für Fertigung, Reaktionen und Forschung soll
standardmäßig 1 % betragen, solange er nichts anderes einträgt.

Änderung:
- `IndustryStructureKind.defaultFacilityTaxRate`: 1 % für alle Strukturtypen außer
  `.npcStation`.
- `ConfiguredIndustryStructure.facilityTaxRate` ist jetzt der wirksame Wert: eingetragener
  Wert, sonst Strukturstandard. Alle bestehenden Kostenrechnungen (Planner, Reaktionen,
  Forschung, Main-Hub-Chancen) lesen ihn unverändert über diese Eigenschaft.
  `enteredFacilityTaxRate` ist der optionale Eingabewert; `nil` bedeutet Standard.
- Persistenz: Der Wert bleibt unter dem bisherigen Schlüssel `facilityTaxRate` gespeichert,
  neu kommt `facilityTaxRateIsEntered` hinzu (explizite `CodingKeys`, keine Schemaänderung
  der Store-Tabellen). Altdaten ohne dieses Feld: gespeicherte 0 % war der frühere
  Vorgabewert und wird als nicht eingetragen gelesen (also 1 %), andere Werte als
  eingetragen. Eine wirklich gebührenfreie Struktur muss einmal ausdrücklich 0 % erhalten.
- Einstellungsfeld **Anlagensteuer**: Platzhalter „Standard 1 %“ und Hinweistext (de/en).
- Die Fallback-Profile ohne konfigurierte Struktur (`ManufacturingProfile`, `ReactionProfile`)
  bleiben unverändert.

Folge für den Eigentümerstand: Alle gespeicherten Strukturen hatten 0 %; Planner, Reaktionen
und Forschung rechnen nach dem nächsten Start mit 1 % Anlagensteuer. Installationskosten
steigen entsprechend.

Prüfung: Tests `playerStructuresUseTheOnePercentJobFacilityTaxUntilATaxIsEntered` und
`legacyStructureZeroFacilityTaxBecomesTheStandard` (Altdaten 0 → Standard, 0,05 → eingetragen,
bestätigte 0 % übersteht das Speichern). `recommendsBuildAndShowsSavingsForTheCompleteRequiredQuantity`
setzt seine Struktur jetzt ausdrücklich auf 0 %, weil seine Erwartungswerte darauf beruhen.
`swift test` bestanden (429 Core-Tests, 39 App-Tests), `EVEStaticDataKit` 8 Tests bestanden,
`xcodebuild` Debug arm64 `TEST SUCCEEDED`, `plutil -lint` OK.

Offen: Sichtprüfung in der App durch den Eigentümer. Nicht committet.

## 19.10.2026 – CI-Fehler: Typprüfung in `ConcreteBlueprintSourceMenu.groupKey`

Befund: Die GitHub-CI (macos-15, Swift 6.1.2) schlug für `6f2f533` und `d1b089d` fehl. Der Compiler
konnte den Array-Ausdruck in `groupKey` (`PlaceholderViews.swift`, aus `dcc067e`) nicht in
angemessener Zeit typprüfen. Lokal mit neuerem Xcode trat das nicht auf.

Änderung: Der Ausdruck ist in einzelne, ausdrücklich als `String` typisierte Teile zerlegt.
Schlüsselinhalt und Reihenfolge sind unverändert.

Prüfung: lokaler Build mit `-warn-long-expression-type-checking=300` ohne Meldung, `swift test`
bestanden. Ob die CI wieder grün ist, zeigt erst der nächste Push.

Nachtrag: Der CI-Lauf für `68ac548` kam an der Typprüfung vorbei, scheiterte aber am App-Test
`EVEItemPresentationTests` (aus `dcc067e`). Swift 6.1.2 erlaubt den synchronen Aufruf von
`PlannerView.decisiveWarnings` aus einem Test ohne Main Actor nicht. Die reine Filterfunktion ist
jetzt `nonisolated`. Lokal (Swift 6.4) ist `swift test` bestanden. Eine Swift-6.1-Toolchain steht
lokal nicht zur Verfügung; den Nachweis liefert die CI.

## 20.10.2026 – Kaufanalysen: „Alle anzeigen“ verdrängte die übrige Ansicht

Befund: In Moon- und Mineralien-Kaufanalyse lag der Inhalt in einem festen,
nicht scrollbaren `VStack` in Fensterhöhe. Klappte man die Liste „Empfohlene
Kauforte“ auf (20 Mondmaterialien), wurde der Stapel höher als das Fenster: Die
Vergleichstabelle schrumpfte auf null Höhe und der Kopfbereich rutschte oben aus
dem Bild.

Änderung: Die ganze Seite liegt in einer senkrechten `ScrollView`; die
Vergleichstabelle scrollt nur noch waagerecht und zeigt alle Zeilen in voller
Höhe. Lade- und Leerzustand erhalten eine Mindesthöhe statt `Spacer`. Rechenregeln,
Sortierung und Bildexport sind unverändert.

Prüfung: `xcodebuild … build` und `xcodebuild … test` (Debug, arm64) erfolgreich,
`swift test` mit 429 Tests bestanden. Nicht geprüft: Sichtkontrolle in der laufenden App mit Live-Marktdaten,
Eigentümerabnahme offen.

## 20.10.2026 – Kompakte Kaufort-Empfehlungen in den Kaufanalysen

Auftrag: Die Karte „Empfohlene Kauforte“ in Moon- und Mineralien-Kaufanalyse
nahm mit einer Zeile pro Material zu viel Platz ein.

Änderung: Die Fachansichten zeigen die Empfehlungen jetzt als kompaktes Raster
(Name, Kaufort, Preis untereinander je Zelle, Zellen nebeneinander, ohne
Aufklappen). Mondmaterialien sind nach den Klassen R4 bis R64 gruppiert, über
eine feste Zuordnung der 20 Typ-IDs in `MoonMaterialRarityClass` (gegen die
lokale SDE 3607705 abgeglichen). Mineralien bleiben alphabetisch. Die
Dashboard-Karten behalten die bisherige Fünfer-Vorschau. Rechenregeln unverändert.

Prüfung: Neuer Core-Test zur Klassengruppierung; `swift test` (430 Tests),
`xcodebuild … build` und `xcodebuild … test` erfolgreich. Nicht geprüft:
Sichtkontrolle mit Live-Marktdaten, Eigentümerabnahme offen.

## 20.10.2026 – Nettowert: Baupläne bewerten, Charaktertabelle ausrichten

Auftrag: In der Nettowert-Seite war die Charaktertabelle verschoben, BPOs blieben
als „Blaupausenstatus unbekannt“ unbewertet und BPCs wurden ausgeschlossen.
BPOs sollen mit dem Wiederbeschaffungswert aus Baupläne (Forschung bis zum
aktuellen ME/TE), BPCs mit einem Marktwert, laufende Industrie geschätzt bzw.
rekursiv bewertet werden.

Änderung:
- Ursache der Verschiebung: Die Charakterspalte hatte nur eine Mindestbreite und
  wuchs mit der Hinweiszeile. Jetzt feste Spaltenbreiten, umbrechende Hinweise.
- Ursache der unbekannten Bauplanstatus: ESI liefert `is_blueprint_copy` nur für
  Kopien; Originale wurden ohne Kennzeichen als unbekannt gezählt. Der Projektor
  nutzt jetzt den gespeicherten Blueprint-Datensatz (gleiche Item-ID) und die
  Stapelregel.
- BPO: `DashboardBlueprintValuationBuilder` verwendet
  `BlueprintResearchCostCalculator` (gleiche Regel wie Baupläne). Ohne
  Forschungsanlage bei erforschten BPOs: SDE-Basispreis als sichtbare Schätzung.
- BPC: niedrigster Preis je Run aus zurechenbaren öffentlichen Einzel-BPC-Verträgen
  × eigene Runs. Ohne Angebot weiterhin unbewertet („ohne Vertragspreis“).
  Abweichung vom Wunsch „Markt-Durchschnitt“: BPCs haben keine Marktorders; der
  ESI-Preis des Typs ist der BPO-Preis.
- In Produktion: Materialien ohne Referenzpreis rekursiv über ihre SDE-Eingänge.
  Weiterhin ESI-Referenzpreise (Average, Fallback Adjusted), nicht Jita-Orderbuch.
- Bewertungsrichtlinie `…-bpo-research-bpc-contracts-v4`; ältere Tagespunkte
  behalten ihren Regelstand, neue Felder werden abwärtskompatibel dekodiert.

Prüfung: Neue Core-Tests `NetWorthBlueprintValuationTests` (BPO-Forschungswert,
Basispreis-Fallback, unerforschte BPOs, BPC-Run-Preis, rekursive Materialien);
`swift test` (435 Tests, ein einmaliger Dateisystem-Flake in
`interruptedTransactionsRollBack` war einzeln und im Wiederholungslauf grün),
`EVEStaticDataKit` separat grün, `xcodebuild … test` (Debug, arm64) grün.
Der neue Code liegt in bestehenden Dateien, weil XcodeGen lokal fehlt. Nicht geprüft:
Sichtkontrolle mit echten Charakterdaten und befülltem Vertragsindex;
Eigentümerabnahme offen.

## 20.10.2026 – Planner: Produktionskosten inklusive Lieferung „nicht verfügbar“

Auftrag: Im Planner (Siege Module I, 5 Runs, ME 10/TE 20) war „Produktionskosten
inklusive Lieferung“ und damit der Stückpreis nicht verfügbar, obwohl
Zwischensumme und Lieferung berechnet waren. Bereich im Abgleich mit den
EVE-Regeln prüfen; BPC-Kosten aus den Verträgen mit passender Run-Zahl ermitteln
(Eigentümerentscheidung).

Befund:
- Der gespeicherte Plan enthielt einen konkreten BPC-Versorgungsplan aus zwei
  Jita-Verträgen (3 Runs ME 8 für 3,5 Mio., 2 von 3 Runs ME 10 für 3,98 Mio.,
  zusammen 7,48 Mio. ISK), aber keine Bauplan-Kostenzuordnung. Der Planner nahm
  die Kosten des Versorgungsplans nur bei Wissenschaftsaufträgen, für Vertrags-BPCs
  dagegen den Preis des Baum-Selektors. Fehlte dieser (z. B. nach einem
  wiederhergestellten Versorgungsplan), blieb der Bauplan ungeklärt.
- Widerspruch in der Anzeige: BPC/BPO zeigte 0 ISK, Zwischensumme und
  Verkaufsszenarien rechneten mit 0 ISK Bauplankosten, nur die Gesamtsumme war
  „nicht verfügbar“.

Änderung:
- `ProductionTreeBlueprintCostProjector.contractBPCAllocations` bewertet einen
  vollständig durch öffentliche BPC-Verträge gedeckten Versorgungsplan mit den
  vollen Vertragspreisen; der Planner verwendet diesen Betrag bei der Aktion
  „BPC per Vertrag kaufen“. Run-Fehlmengen, andere Quellen oder fehlende Preise
  bleiben ungeklärt.
- `BlueprintCostBreakdown.unresolvedBlueprintCount` und `acceptedTotal`: Bei
  ungeklärter Quelle sind BPC/BPO, Zwischensumme, Gesamtkosten, Stückkosten,
  Verkaufsszenarien, Produktionsübersicht und Produktionsaufzeichnung
  einheitlich „nicht verfügbar“. Historische Pläne ohne das Feld bleiben unverändert.

Nachtrag nach Eigentümertest (gleicher Tag): Die erste Korrektur reichte nicht,
die App zeigte „0 Bauschritte“. Eigentliche Ursache: `RuntimeState` setzt beim
Produktionsbaum für alle Markt-Typen ohne Make-or-Buy-Empfehlung die Vorgabe
„kaufen“, auch für das angefragte Endprodukt. Der Planner baut Endprodukte
trotzdem, der Baum blendete aber deren Bauschritt aus. Damit fehlten
Bauplanaktion, Vertragspreis und Kostenzuordnung jedes Endprodukts. Jetzt gelten
angefragte Wurzelknoten im `ManufacturingProductionTreeProjector` immer als
„bauen“. Test: `requestedRootStaysABlueprintStepDespiteBuyPreference`.

EVE-Abgleich (EVE University Wiki, Manufacturing/Research/Blueprints): Jobkosten
= EIV × (SCI × Strukturbonus + Anlagensteuer + SCC 4 % + Alpha 0,25 %) entsprechen
der Umsetzung; Materialmenge max(Runs, aufrunden(Basis × Runs × ME × Anlage)) ebenso.
Offen: Das Wiki nennt kein Runden auf zwei Nachkommastellen vor dem Aufrunden;
Drittwerkzeuge tun das. Ohne belastbare Primärquelle unverändert gelassen.

Prüfung: Neue Core-Tests `contractBPCSupplyChargesWholeContractsCoveringRequiredRuns`
und `requestedRootStaysABlueprintStepDespiteBuyPreference`,
erweiterter Test `strictProductionTreeCostsRequireEveryProducedBlueprintAllocation`;
`swift test` (437 Swift-Testing-Tests) und `xcodebuild … test` (Debug, arm64) grün.
Nicht geprüft: `EVEStaticDataKit` (unverändert), Sichtkontrolle in der
App mit Live-Verträgen; Eigentümerabnahme offen.

## 20.10.2026 – Lagerwarnung nur bei möglicherweise unvollständigem Bestand

Auftrag: Die Planner-Warnung „Some character assets in the production warehouse
are not up to date (partial)“ erschien, obwohl alle 14 Charaktere frisch
synchronisiert waren. Ursache: 11 Asset-Snapshots stehen auf „partial“, weil ESI
für 1–10 Spielerstrukturen ohne Zugriff keinen Namen liefert. Die Mengen waren
vollständig, keine Item-Position war ohne Ort.

Änderung:
- `AssetWarehouse.stockSourceStates`/`stockRelevantSourceStates`: Ein nur wegen
  fehlender Struktur- oder Divisionsnamen teilweiser Snapshot gilt für den Bestand
  als frisch (gleiche Diagnose-Präfixe wie die Nettowert-Bewertung).
  `structureNameGaps` nennt Charakter und Anzahl. Ältere kodierte Lager ohne die
  Felder verhalten sich wie bisher.
- Planner-Warnung, Produktionsbaum-Warnung und Projektbestand („known“) verwenden
  den bestandsrelevanten Status. Neue Planner-Warnung bei Asset-Orten, die nicht
  zugeordnet werden können; fehlende Strukturnamen nur als Informationshinweis.
- Lageransicht: Warnzeile nach bestandsrelevantem Status, darunter ein Hinweis je
  Charakter mit kopierbarem Namen und Zahl fehlender Strukturnamen.

Prüfung: Neuer Core-Test `missingStructureNamesAloneDoNotMakeStockIncomplete`;
`swift test` und `xcodebuild … test` (Debug, arm64) grün. Nicht geprüft:
Sichtkontrolle in der App; Eigentümerabnahme offen.

## 20.10.2026 – Produktionsübersicht: fehlende Gebührensätze aus dem Main Hub

Auftrag: In der Produktionsübersicht blieben Steuer, Broker, `Min. +10 %`,
prognostizierter und realer Gewinn sowie die Marge einer verkauften Ark leer.
Ursache: Die Zeile wurde am 19.10.2026 um 16:01 aufgezeichnet, die Jita-Sätze
(Händlercharakter, 4,2 % Steuer, 1,8 % Broker) wurden erst um 21:12
eingerichtet. Der Main-Hub-Verkauf im Plansnapshot hatte daher weder Steuer-
noch Brokersatz. Home- und Coalition-Szenarien kannten nur die Steuer, keinen
Structure-Brokersatz. Diagnose an einer schreibgeschützten Kopie der lokalen
Datenbank; die Nutzdaten wurden nicht verändert.

Entscheidung des Eigentümers: Fehlende Sätze werden aus den aktuellen
Main-Hub-Einstellungen ergänzt und gekennzeichnet.

Änderung:
- Core: `ProductionOverviewRequestProjection.fillingMissingFeeRates(from:)`
  ergänzt nur fehlende Sätze; gespeicherte Sätze haben Vorrang, eine nicht
  anwendbare Brokergebühr bleibt nicht anwendbar. Neue Kennzeichen
  `salesTaxRateIsCurrentSetting`/`brokerFeeRateIsCurrentSetting`,
  `ProductionOverviewFeeRates` und `ProductionBasis.productionOverviewFeeRates`.
- App: Der Projektions-Cache ergänzt beim Lesen. Tabelle, Seitensortierung und
  die Gesamtsummen verwenden die aktuellen Main-Hub-Sätze; die Summen werden bei
  einer Satzänderung neu geladen. Ergänzte Steuer- und Brokerbeträge erscheinen
  kursiv mit Herkunftshinweis im Tooltip, dazu ein Erklärtext über der Tabelle (de/en).

Prüfung: Neue Core-Tests `missingRecordedFeeRatesUseCurrentMainHubRates`,
`recordedFeeRatesWinOverCurrentMainHubRates` und
`unavailableCurrentRatesKeepMissingFeeRatesExplicit`; `swift test`
(441 Swift-Testing-Tests), `swift test` in `Packages/EVEStaticDataKit` und
`xcodebuild … test` (Debug, arm64) grün. Nicht geprüft: Sichtkontrolle in der
App; Eigentümerabnahme offen. Erwartung für die Ark-Zeile (nicht in der App
geprüft): Steuer ≈ 264,6 Mio., Broker ≈ 113,4 Mio., realer Gewinn ≈ 0,48 Mrd. ISK.

## 20.10.2026 – Planner: BPO/BPC-Auflösung und endgültige Berechnung angleichen

Auftrag: Gesamten Planner-Workflow prüfen (Rhea, ME 3/TE 2). Finanzübersicht und
Verkaufsszenarien zeigten „nicht verfügbar“, dazu fünf Run-Fehlmengen-Warnungen,
obwohl passende BPCs (z. B. Capital Cargo Bay mit 40 Runs) und BPOs vorhanden sind.

Befund aus dem gespeicherten Plan: 52 von 62 produzierten Blueprints ohne
Kostenquelle (41 Reaktionen, 11 Komponenten), Versorgungspläne für kleinere
Run-Zahlen als benötigt (Capital Cargo Bay 27 statt 44, Capital Quantum
Microprocessor 705 statt 962 auf einem BPO). Ursache: Der Produktionsbaum für die
BPO/BPC-Auflösung setzte Typen ohne Planner-Vorgabe auf die Kauf-/Bauempfehlung
bzw. pauschal auf „kaufen“ und erzwang Lagerverbrauch; die endgültige Berechnung
baut dagegen alles Baubare mit den eigenen Vorgaben. Bauschritte, die der Baum als
Kauf sah, bekamen keine Blueprint-Kosten, und die Versorgung wurde für einen
anderen Produktionsgraphen geplant.

Änderung:
- `manufacturingProductionTree(usesExactPlannerPreferences:)`: Der Planner lässt
  den Baum mit genau seinen Vorgaben rechnen; fehlende Typen übernehmen die
  Entscheidung des Planner-Vorlaufs. Main-Hub-Chancen bleiben unverändert.
- `consumeBlueprintJobs`: Mehrbedarf auf einem Blueprint-Original läuft auf
  demselben Original weiter statt als Run-Fehlmenge.

Nicht geändert: Die Warnung „Rhea is too large for a courier contract“ ist
fachlich korrekt (1.300.000 m³ verpackt, Kurierlimit 350.000 m³); Szenarien mit
dieser Route weisen den Transport als ausstehend aus.

Prüfung: Neuer Core-Test `ownedOriginalCoversRunsBeyondItsPlannedSupply`;
`swift test` und `xcodebuild … test` (Debug, arm64) grün. Die Angleichung im
Baum (App-Schicht) ist nicht automatisch getestet. Nicht geprüft: Sichtkontrolle
mit dem Rhea-Plan; Eigentümerabnahme offen.

## 20.10.2026 – Gestapelte Blueprint-Originale (Reaktionsformeln)

Befund (Rhea-Plan): 13 Reaktionsformeln blieben ohne Kostenquelle, obwohl sie im
Besitz sind. Sie liegen als Stapel unbenutzter Originale vor (z. B. 24× Hexite);
ESI meldet dann eine positive Menge statt `-1`. `OwnedBlueprintInstance` stufte
das als `unknown` ein, daher galten sie weder als BPO noch als Formel.

Änderung: `OwnedBlueprintInstance.kind(quantity:runs:)` – positive Menge mit
`runs = -1` ist ein Original. Der Dekoder stuft gespeicherte `unknown`-Einträge
neu ein, damit vorhandene Snapshots ohne neue Synchronisation greifen.

Prüfung: Neuer Core-Test `stackedUnusedOriginalsAreOriginalsIncludingStoredSnapshots`;
`swift test` und `xcodebuild … test` (Debug, arm64) grün. Nicht geprüft:
Sichtkontrolle mit dem Rhea-Plan; Eigentümerabnahme offen.

## 20.10.2026 – Bewertung eigener BPCs im Planner

Auftrag (Eigentümerentscheidung): Eigene BPCs ohne eingetragenen Betrag nicht mehr
mit 0 ISK, sondern „Markt, sonst Herstellung“ bewerten.

Änderung:
- Core `OwnedBPCValuation` (in `BlueprintResearch.swift`): Vertragswert je Run
  (nur Angebote mit mindestens gleichem ME/TE), Itemwert, Science-Gebühr je Run,
  Decryptor-Ableitung aus ME/TE/Runs, erwartete Inventionskosten je Run.
- `RuntimeState.ownedBPCValues`: Kopierkosten (T1) bzw. erwartete
  Inventionskosten (T2) mit SDE-Definitionen, Adjusted Prices, Systemindizes
  der konfigurierten Kopier-/Inventionsanlage, Main-Hub-Preisen für Datacores
  und Decryptor und den besten Skills aller Charaktere. Gebührenfaktor der
  Forschungsanlagen in `scienceFacilityContext` zusammengeführt.
- Planner (`valuingOwnedBPCs`): ersetzt die 0-ISK-Zuordnung eigener BPCs durch
  den Wert, mit lokalisierter Herkunftsangabe.
- `BlueprintMaterial` erhält einen öffentlichen Initialisierer.

Beispiel: Die Rhea-BPC (8 Runs, ME 4, TE 4) entspricht einer Invention mit
Optimized Augmentation Decryptor (Basis 1 Run, ME 2, TE 4).

Annahme: Inventionsgebühr = Itemwert des T2-Produkts × 2 % × Gebührenfaktor;
das EVE University Wiki belegt den Itemwert-Bezug, den Faktor 2 % nur fürs Kopieren.

Prüfung: Neuer Core-Test `ownedBPCValuationUsesMarketThenInferredInventionInputs`;
`swift test` und `xcodebuild … test` (Debug, arm64) grün. Die App-seitige
Datenbeschaffung ist nicht automatisch getestet. Nicht geprüft: Werte im
Rhea-Plan, Plausibilität gegen Spielwerte; Eigentümerabnahme offen.

Nachtrag (Eigentümerentscheidung, gleicher Tag): Ist der Decryptor nicht eindeutig
bestimmbar, wird der Mittelwert der erwarteten Inventionskosten aller passenden
Decryptoren verwendet (`OwnedBPCValuation.decryptorCandidates`, `average`).

## 21.10.2026 – Eingaben des Allianzmarkts (manuell)

Auftrag (Eigentümer): Preisfeld mit Tausenderpunkten und Nachkommastellen,
Menge automatisch aus der Produktion mit Pfeil hoch/runter, Gebühr als
öffentliche Vertragsgebühr übernehmen.

Änderung:
- `PlannerAllianceInputParser.groupedEditingText` gruppiert Preis und Menge beim
  Tippen nach App-Sprache; Menge ohne Nachkommastellen.
- Menge vorbelegt mit der produzierten Stückzahl, Stepper und Pfeiltasten
  (1 … produzierte Menge); die volle Menge bleibt als `nil` („alles“) gespeichert.
- `PlannerAllianceSaleCalculator.calculate(…, publicContractFeeRate:)`: ohne
  manuellen Satz gilt die bestätigte öffentliche Vertragsgebühr des Lieferhubs;
  Ergebnis trägt `feeSource` und `appliedFeeRate` (ältere Snapshots: `nil`).
  Am Produktionsort gibt es keinen Handelsort und damit keinen Satz; dann
  bleibt die 0-%-Annahme sichtbar.

Prüfung: Neue Tests `allianceSaleUsesTheDeliveryHubContractFeeUnlessAManualRateExists`,
`allianceEditingTextGroupsThousandsAndKeepsTheDecimalSeparator`, erweiterter
Parser-Test; `swift test` und `xcodebuild … test` (Debug, arm64) grün.
Nicht geprüft: Sichtkontrolle in der laufenden App, insbesondere Pfeiltasten im
Mengenfeld und Cursorverhalten beim Gruppieren; Eigentümerabnahme offen.

## 22.10.2026 – Allianzmarkt rechnet live

Befund (Eigentümer-Screenshot): Preis eingetragen, Karte zeigte trotzdem
„Nicht verfügbar – Trage einen Allianzpreis ein“. Ursache: Die Karte rechnete
nur mit dem zuletzt per Button übernommenen Stand, nicht mit den Feldern.
Die Kostenbasis selbst (`totalProductionCost` = Material + Blaupausen +
Installation + Eingangslogistik, plus Lieferung) war korrekt.

Änderung: Die editierbare Karte rechnet aus den aktuellen Feldwerten; gültige
Eingaben werden nach 600 ms automatisch übernommen und gespeichert. Neue
Rechenzeile Erlös − Gebühr − Kosten (Produktion + Lieferung) = Gewinn.
Rechenregeln unverändert.

Prüfung: `swift test` und `xcodebuild … test` (Debug, arm64) grün. Nicht
geprüft: Sichtkontrolle in der laufenden App; Eigentümerabnahme offen.

## 23.10.2026 – Laufzeit: weniger Neuzeichnen, keine Zeilen-Set-Bauten, parallele ESI-Seiten

Auftrag (Eigentümer): Alle Berechnungsschritte und Abläufe auf Geschwindigkeit
prüfen; die App fühlt sich durch die vielen Abrufe und Daten träge an.

Befund (statische Durchsicht, keine Messung in der laufenden App):
- `RuntimeState` war ein `ObservableObject` mit rund 90 `@Published`-Werten.
  Jede Änderung (auch gedrosselter Fortschritt von Contracts und Hub-Scans)
  zeichnete alle rund 40 beobachtenden Ansichten neu, darunter Dashboard,
  Hub-Chancen und Handel.
- Hub-Chancen: `defaultEfficiencyAssumption` baute für jede Zeile zweimal ein
  Set aller LP-Store-Typen; im Sortiervergleich zusätzlich für jeden der
  n·log n Vergleiche. Bei Tausenden Zeilen und Katalogen mit Tausenden Typen
  entstanden so Millionen Hash-Operationen auf dem Hauptthread.
- `marketAnalysisContextIdentity` kodierte die gesamte Produktionsbasis bei
  jedem Lesen als JSON (Dashboard, Mond-/Mineralanalysen, Reaktionen).
- Dashboard und Net Worth dekodierten den gespeicherten Vermögensverlauf (bis
  365 Stände) bei jedem Zeichnen mehrfach, im Dashboard zusätzlich je
  Charakterzeile.
- `getAllPages` und das Regions-Orderbuch der NPC-Hub-Scans (The Forge rund
  400 Seiten) luden strikt nacheinander; private Vertragsitems (bis 500 je
  Charakter) ebenso.
- Nach jedem Charakterabgleich wurden die vorherigen großen Snapshots auf dem
  Hauptthread dekodiert, obwohl sie nur bei fehlgeschlagenem Abruf nötig sind.

Änderung:
- `RuntimeState` auf `@Observable` umgestellt; Ansichten verwenden
  `@Environment(RuntimeState.self)`, die Profilbindungen `Bindable`. Der
  Feature-Kanal des Planers bleibt.
- `loyaltyStoreOfferedTypeIDSet` einmal je Katalog im Runtime-Zustand;
  Chancenfilter liest Einstellungen einmal je Durchlauf; Sortierung projiziert
  jede Zeile einmal (Decorate-Sort, gleicher Komparator mit Tie-Breaker).
- Gecachte Markt-Kontextkennung (ungültig bei jeder Basisänderung, Lesezugriff
  bleibt beobachtet); `DashboardWealthHistoryCache` für Dashboard und Net
  Worth.
- `ESIOrderedLoader` (höchstens vier offene Elemente, Auslieferung streng in
  Reihenfolge) für `getAllPages`, `locationOrderSnapshot` und private
  Vertragsitems; Seitenzahlprüfung, Fortschritt, Abbruch und Teilzustände
  unverändert. Public-Contracts-Import unverändert gedrosselt.
- `CharacterSyncPersistence` dekodiert vorherige Snapshots nur, wenn der neue
  Abruf keinen Wert hat (identisch zu `retainingLastKnownValue`).

Rechenregeln, Datenmodelle, Schema und Migrationskette sind unverändert.

Prüfung (automatisch):
- Neue Tests: Beobachtung nur gelesener Runtime-Werte, gecachte
  Markt-Kontextkennung samt Invalidierung, Vermögensverlauf-Cache, geordneter
  Loader mit Fensterbegrenzung, sechsseitiges `getAllPages` mit
  Ausführung außer Reihenfolge, vierseitiger Orderbuchscan mit monotonem
  Fortschritt, Weiterführung des letzten bekannten Standes nach
  fehlgeschlagenem Abruf.
- `swift test` isoliert: 525 Swift-Testing-Tests in 35 Suites plus 70 Tests in
  3 Suites bestanden (ein vorgesehener Real-SDE-Skip).
- `EVEStaticDataKit`: 11 Tests bestanden.
- `xcodebuild … test` (Debug, arm64, unsigniert): 525 Tests, `TEST SUCCEEDED`.
- `swift-format lint --strict` der geänderten Dateien: 320 statt zuvor 325
  Befunde, keine neuen; `git diff --check` fehlerfrei.
- Isolierter Start der Debug-App (eigener Datenordner und Preferences, ohne
  Hintergrunddienste, nur per PID beendet): 15 Sekunden ohne Absturz. Die
  Bereiche wurden dabei nicht visuell durchgeklickt.

Nicht geprüft: Messung von Latenz, CPU und RSS in der laufenden App mit
echten Daten (Instruments), Live-ESI-Laufzeit der parallelen Seiten,
Eigentümerabnahme. Bewusst nicht umgesetzt: parallele Home-/Coalition-Scans
(dokumentierte Reihenfolge, Token-Refresh ohne Single-Flight), Kodierung der
Sync-Snapshots abseits des Hauptthreads, externe Speicherung großer
SwiftData-Blobs (Schemaänderung).

## 23.10.2026 – ESI-Regelprüfung: globale Limits und Seitenkonsistenz

Auftrag (Eigentümer): Prüfen, dass alle ESI-Regeln eingehalten werden.

Quellen (am 23.10.2026 gelesen): CCP-Seiten
[Best Practices](https://developers.eveonline.com/docs/services/esi/best-practices/),
[Rate Limiting](https://developers.eveonline.com/docs/services/esi/rate-limiting/),
[X-Pages](https://developers.eveonline.com/docs/services/esi/pagination/x-pages/),
[Overview](https://developers.eveonline.com/docs/services/esi/overview/), die
CCP-Blogposts zu paralleler Paginierung und zum Fehlerlimit (2017) sowie die
OpenAPI-Spezifikation für `2025-12-16` (Token-Gruppen der genutzten Routen,
z. B. `char-contract` 600/15m, `char-wallet` 150/15m, `market-order`
12000/15m).

Befund:
- Eingehalten: User-Agent mit App-Name, Version und Kontakt; gültiges
  `X-Compatibility-Date` 2025-12-16 und `X-Tenant`; Wiederverwendung bis
  `Expires`; `If-None-Match`/`If-Modified-Since`; Prüfung von `X-Pages`;
  Automatikläufe planen ab Laufende statt im festen Takt; der Statusabruf geht
  an status.eveonline.com, nicht an ESI.
- Verletzt bzw. lückenhaft: Fehler- und Rate-Limit-Header wertete nur der
  Public-Contracts-Import aus. Ein 420 oder 429 pausierte nur die eine Anfrage,
  parallele Anfragen liefen weiter; knappe Token-Budgets bremsten nichts.
  Besonders `char-contract`: bis zu 500 Vertragsitems je Abgleich kosten bis
  1.000 Tokens bei 600 je 15 Minuten. `getAllPages` und der Regions-
  Orderbuchscan prüften nicht, dass alle Seiten denselben `Last-Modified`
  haben (offener Punkt SEC-OPEN-07 aus dem Sicherheitsaudit).
- Paralleles Seitenladen ist von CCP ausdrücklich empfohlen (Blog 2017) und
  ohne Obergrenze; die eigenen Grenzen (4 je Ressource, 6 global, 2
  automatisch) bleiben.

Änderung:
- `ESIRequestCoordinator` zeichnet jede Antwort auf: Fehlerlimit ≤ 20 oder 420
  hält alle neuen Anfragen bis Fensterende + 1 s; 429 hält das Bucket
  (Gruppe × Charakter/öffentlich) bzw. die Routenfamilie bis `Retry-After`;
  knappe Buckets werden auf Fenster ÷ Tokens × 2 Sekunden gestreckt. Warten
  ohne Transportplatz, abbrechbar. Wiederholte 420/429 warten über diese
  Sperren statt über einen eigenen Schlaf.
- `firstPage` wartet bei Ablauf von Seite 1 innerhalb von 5 s auf die
  Aktualisierung; `ESIPageSnapshotChange` erzwingt gleiche `Last-Modified`
  über alle Seiten, mit einmaligem Neulesen nur der veralteten Seiten.
- Nach Hub-Scans wird nur das Regions-Orderbuch aus dem Cache entfernt,
  Einzeltyp-Preise (`type_id`) bleiben bis zu ihrem `Expires`.

Prüfung (automatisch): zehn neue Tests (Fehlerlimit-Pause, 420-Wiederholung
nach Reset, 429 nur im eigenen Bucket, Drosselung und Aufhebung, Parsen von
`150/15m`, Routenfamilien, Neulesen nach Aktualisierung, Ablehnung dauerhaft
gemischter Stände, Warten auf bevorstehende Aktualisierung, gezielter
Cache-Abwurf). `swift test` isoliert: 535 + 70 Tests bestanden;
`EVEStaticDataKit` 11; `xcodebuild … test` `TEST SUCCEEDED`;
`swift-format lint --strict` der geänderten ESI-Dateien ohne Befund;
`git diff --check` fehlerfrei.

Nicht geprüft: Verhalten gegen Live-ESI (echte Limit-Header, 420/429),
Laufzeit großer Vertragslisten unter Drosselung. Offen: Jitter beim Backoff
(SEC-OPEN-07); nach einer Speicher-Verdrängung oder dem Freigeben großer
Antworten kann ein späterer Abruf vor `Expires` erneut gesendet werden – ESI
liefert dann seine zwischengespeicherte Antwort, es entstehen also nur
vermeidbare Abrufe, keine Cache-Umgehung.

## 23.10.2026 – Statische EVE-Daten: weniger ESI-Abrufe und Katalogabfragen

Anlass: Eigentümerfrage, ob sich das Programm durch vorab lokal gespeicherte,
unveränderliche EVE-Daten (Blueprints, Materialien, Items, Schiffe)
beschleunigen lässt.

Befund:
- Das ist größtenteils bereits umgesetzt. Das SDE liegt als SQLite-Katalog
  lokal vor (Build 3632936, 26 MB: 53.288 Typen, 5.100 Blueprints, 36.558
  Materialzeilen). Blueprints und Items werden nie per ESI geholt.
- Verbleibende statische Lasten:
  - Für das verpackte Volumen fragte `UniverseTypeVolumeService` je Typ ein
    ESI-Typdetail ab. Beim Main-Hub-Scan sind das 4.765 Typen, nach jedem
    Neustart erneut. Das SDE enthält inzwischen für 26.347 von 27.309
    veröffentlichten Typen ein echtes `packagedVolume`, darunter für alle
    4.765. Die alte ESI-Regel stammt aus Build 3458726 (nur NULL-Werte).
  - `manufacturingDefinitions()`/`reactionDefinitions()` liefen als eine
    Abfragefolge je Produkt: 4.054 Produkte × 3 Abfragen, die
    Produktabfrage je Blueprint ohne Index (`SCAN blueprint_products`).
  - Beim Start dekodierte `industryFacilityReferences()` rund 74 % der
    27,7 MB großen Paketdatei `typeDogma.jsonl` für 152 Typen.
- Nicht statisch und daher nicht vorab speicherbar: Orderbücher, öffentliche
  Verträge und Charakterdaten. Lasten auf dem Hauptthread und in den Ansichten
  sind laut Eigentümer ein eigener späterer Auftrag.

Änderung (Eigentümerentscheidung zur Volumenquelle in
[DECISIONS.md](Documentation/Consolidation/DECISIONS.md)):
- `UniverseTypeVolumeService` nimmt zuerst das SDE-`packagedVolume` über
  `catalog.packagedVolumes(typeIDs:)` und fragt ESI nur noch für Typen ohne
  SDE-Wert. Quelle des Snapshots: `CCP SDE`, `ESI universe types` oder beides;
  Diagnose `sde.packaged-volume:<n>`. Ist das SDE nicht lesbar, bleibt der
  ESI-Weg. Das entpackte `volume` ersetzt weiterhin nie einen fehlenden Wert.
- `SQLiteStaticCatalog` lädt vollständige Definitionen mit drei
  mengenbasierten Abfragen und hält sie je Aktivität für die aktive
  Katalogdatei. Ein Produkt mit mehreren qualifizierten Blueprints nutzt die
  bisherige Einzelabfrage (im aktiven SDE: 0 Fälle). Die Produktreihenfolge
  ist auf dem aktiven Katalog lesend identisch geprüft.
- Katalogadapter 6:
  - Der Mapper übernimmt die Dogma-Attribute der Kategorien 65 und 66 in die
    neue Tabelle `type_dogma`, eine JSON-Liste je Typ im SDE-eigenen Format.
    So bleibt ein vorhandener Typ mit leerer Attributliste vorhanden, statt zu
    fehlen. Das weicht im Detail vom Plan ab (eine Zeile je Attribut).
  - Neu sind außerdem die Indizes `idx_product_blueprint` und
    `idx_skill_blueprint`.
  - Kataloge bis Adapter 5 lesen Dogma weiter aus der Paketdatei.
- Dokumentation: `PRODUCT.md`, `ARCHITECTURE.md`, `DECISIONS.md`,
  `PROJECT_STATE.md`.

Prüfung (automatisch):
- Neue Tests:
  - vier Tests zur Volumenquelle: nur SDE ohne ESI-Anfrage, Mischfall, Lücke
    in beiden Quellen, SDE nicht lesbar;
  - Gleichheit der mengenbasierten und der Einzel-Definitionen samt Material-
    und Produktreihenfolge, zweitem Produkt, Doppel-Blueprint und
    unaufgelöstem Material;
  - Cache bis zum Katalogwechsel;
  - Indizes und Dogma-Tabelle in beiden Schreibwegen;
  - Facility-Daten aus der Tabelle ohne Paketdatei sowie aus der Paketdatei
    ohne Tabelle;
  - Dogma-Auswahl im Mapper.
- Bestehende Tests auf den Dateinamen `catalog-v6` angepasst.
- Opt-in gegen das reale öffentliche SDE-Paket des Builds 3632936
  (`EVE_STATIC_DATA_KIT_REAL_PACKAGE`):
  - Der Mapper liefert die Raitaru-Dogma (23 s).
  - Isolierter Import (50 s): die mengenbasierten Definitionen gleichen für
    alle Fertigungs- und Reaktionsprodukte der Einzelabfrage.
  - Die Facility-Referenz aus der Tabelle ist identisch mit der aus der
    Paketdatei.
- `swift test` 548 + 70 Tests bestanden; `EVEStaticDataKit` 12 Tests (1
  Opt-in übersprungen); `xcodebuild … test` `TEST SUCCEEDED`.
- `swift-format lint --strict`: keine neuen Befunde. `SQLiteStaticCatalog.swift`
  (7) und `RuntimeState.swift` (72) hatten dieselben Befunde schon vor dem
  Commit. Korrektur vom 23.10.2026: Der ursprüngliche Lint-Lauf hatte die
  Dateiliste nicht richtig übergeben; der Vorher-/Nachher-Vergleich wurde
  nachgeholt. `git diff --check` fehlerfrei.
- Die Läufe umfassen auch die uncommitteten Änderungen paralleler Sitzungen.
- Datenbankebene, Kopie des aktiven Katalogs mit `sqlite3`:
  - alle 4.054 Fertigungsdefinitionen alt 0,60 s, neu 0,04 s;
  - die Einzelabfrage je Blueprint mit den neuen Indizes 0,23 s statt 0,60 s;
  - `EXPLAIN QUERY PLAN`: `SEARCH … USING INDEX` statt `SCAN`.

Nicht geprüft:
- Laufzeit in der echten App: Startzeit, Dauer des Main-Hub-Scans, ESI-Last.
- Live-Vergleich SDE- gegen ESI-Volumen über die Stichproben hinaus.
- Eigentümerabnahme.
- Die Dogma-Beschleunigung braucht einmal „SDE → Neuimport des aktuellen
  Katalogs“ (etwa 5 Minuten) und einen Neustart. Bis dahin arbeitet die App mit
  dem v5-Katalog wie bisher.

Offen (eigene Aufträge):
- Universumsdaten lokal (kleiner Effekt).
- Persistenter ESI-HTTP-Cache und Vertrags-304-Pfad.
- UI- und Hauptthread-Lasten:
  - O(n²) in der Lager-Tabelle;
  - Dashboard-Dekodierung alle 60 s;
  - große `StoredCharacter`-Blobs ohne `.externalStorage`;
  - Synchronisationsspeicherung auf dem Hauptthread.
- Alte SDE-Pakete: rund 1,3 GB Speicher, ohne Geschwindigkeitseffekt.

Nachtrag 23.10.2026 – Neuimport und isolierte Prüfung:
- Commit `3100021` (nur eigene Änderungen, nicht gepusht).
- „SDE → Neuimport des aktuellen Katalogs“ lief laut Installationsprotokoll
  von 09:12:09 bis 09:13:11 Uhr (Download 99 MB, Status `completed`).
- Lesend geprüft: Der aktive Zeiger nennt
  `sde-3632936-fd6749fdcf9c-catalog-v6.sqlite`. Der Katalog enthält:
  - `type_dogma` mit 491 Typen, darunter Raitaru;
  - `idx_product_blueprint` und `idx_skill_blueprint`;
  - unverändert 53.288 Typen und 5.100 Blueprints.
- Die Debug-App läuft seit 10:17 Uhr, also nach dem Neuimport.
- Isolierter Testlauf nur des committeten Stands (`git archive` von
  `02b61a2`, ohne uncommittete Änderungen paralleler Sitzungen, eigene
  DerivedData): `swift test` 535 + 66 Tests, `EVEStaticDataKit` 12,
  `xcodebuild … test` `TEST SUCCEEDED`.
- Weiter offen:
  - Messung in der laufenden App (Startzeit, Dauer des Main-Hub-Scans,
    ESI-Last);
  - Eigentümerabnahme.

## 23.10.2026 – Messprotokoll mit CCP-Regelprüfung und Offline-Benchmark

Anlass: Offene Messung von Startzeit, Main-Hub-Scan und ESI-Last. Vorgabe des
Eigentümers: Alle CCP-Vorgaben für ESI müssen erfüllt sein.

Entscheidungen des Eigentümers:
- Ein kleines, dauerhaftes Messprotokoll ohne Charakterdaten.
- Vorher-/Nachher-Werte kommen aus einem Offline-Benchmark.
- Der Live-Lauf folgt erst nach einem ESI-Cache, der Neustarts übersteht. Der
  ist ein eigener Auftrag, sobald die ESI-Sitzung ihre Änderungen an
  `ESIClient.swift` committet hat.

Quellen der CCP-Regeln (gelesen am 23.10.2026):
[Best Practices](https://developers.eveonline.com/docs/services/esi/best-practices/),
[Rate Limiting](https://developers.eveonline.com/docs/services/esi/rate-limiting/),
[Overview](https://developers.eveonline.com/docs/services/esi/overview/),
[X-Pages](https://developers.eveonline.com/docs/services/esi/pagination/x-pages/).
Bekannte Lücke dazu: Laut Best Practices soll vor `Expires` nicht aktualisiert
werden. Der Cache liegt aber nur im Arbeitsspeicher, also ruft jeder App-Start
noch gültige Daten erneut ab.

Änderung:
- `PerformanceLog`/`PerformanceStopwatch` (Core) schreiben ins Systemprotokoll
  (Subsystem `com.local.EVENexusSimple`, Kategorie `performance`, Stufe notice).
  Erfasst werden:
  - Startmeilensteine relativ zum Prozessstart;
  - die Profil-Referenzdaten;
  - Dogma- und Definitionsladen des SDE-Katalogs mit Quelle bzw.
    Cache-Treffer;
  - jede Phase des Main-Hub-Scans samt Home-/Coalition-Hub, die
    Volumendiagnose und die ESI-Differenz des Scans.
- `MeasuringESITransport` hängt rein beobachtend unter dem App-ESI-Client. Er
  verändert nichts, sendet nichts selbst und wiederholt nichts. Er zählt je
  Routenfamilie (`{id}` statt Kennungen) und prüft die CCP-Vorgaben passiv:
  - fehlender User-Agent oder fehlendes Compatibility-Date;
  - ein Compatibility-Date in der Zukunft;
  - frühe GET-Abrufe vor `Expires`;
  - 420/429;
  - die niedrigsten Fehler- und Token-Budgets.
- `ESIClient.swift` blieb unberührt.
- Die vier neuen Dateien sind von Hand in `project.pbxproj` eingetragen
  (ID-Präfix `01A0D001`), weil XcodeGen nicht verwendet wird.

Prüfung (automatisch):
- Sechs neue Transport-Tests:
  - Routenvorlage;
  - unveränderte Weitergabe von Anfrage, Antwort und Fehler;
  - Statusklassen;
  - früher Abruf vor bzw. nach `Expires`, POST zählt nicht;
  - fehlende Header und Compatibility-Date in der Zukunft;
  - 420/429 samt Mindestbudgets und Zusammenfassung ohne Kennungen.
- `swift test` 555 + 70 Tests; `EVEStaticDataKit` 12; `xcodebuild … test`
  555 Tests, `TEST SUCCEEDED`.
- `swift-format lint --strict`: neue Dateien ohne Befund, in den geänderten
  Dateien keine neuen Befunde. `git diff --check` fehlerfrei.
- Das Systemprotokoll der Testläufe enthält 66 Zeilen der Kategorie
  `performance`, nur mit Namen, Dauern und Anzahlen.
- Opt-in-Benchmark `StaticCatalogBenchmarkTests` (`EVE_NEXUS_RUN_BENCHMARKS=1`,
  echtes SDE-Paket 3632936, isolierter Import, ohne Netz, Debug-Build, Median
  aus drei Läufen):

  | Messung | alt | neu |
  |---|---|---|
  | Facility-Dogma | 529,3 ms aus der Paketdatei | 58,0 ms aus der Tabelle |
  | 4.054 Fertigungsdefinitionen | 654,5 ms, Einzelabfragen ohne Indizes | 53,2 ms mengenbasiert kalt, 0,0 ms aus dem Cache |
  | ESI-Volumenabrufe je Main-Hub-Scan | 4.765 | 0 |

Nicht geprüft:
- Live-Lauf in der echten App: Startzeit, Scan-Dauer, ESI-Last und
  CCP-Zähler. Er ist bewusst zurückgestellt, bis der dauerhafte Cache steht.
- Eigentümerabnahme.

Offen (Folgeaufträge in dieser Reihenfolge):
1. ESI-Cache, der Neustarts übersteht (Ablaufzeiten, Validatoren, Antworten),
   damit kein Abruf vor `Expires` erfolgt.
2. Live-Lauf mit Auswertung des Messprotokolls und Abnahmeliste.

## 23.10.2026 – Dauerhafter ESI-Antwortcache

Anlass: Laut CCP Best Practices soll vor `Expires` nicht aktualisiert werden.
Der ESI-Cache lag nur im Arbeitsspeicher. Jeder App-Start und jede Verdrängung
führte zu Abrufen noch gültiger Daten. Entscheidungen des Eigentümers in
[DECISIONS.md](Documentation/Consolidation/DECISIONS.md).

Änderung:
- `ESIResponseDiskCache` (`ESIResponseStoring`) ist eine eigene SQLite-Datei
  `caches/esi-responses.sqlite` mit Schema v1, WAL und einem eigenen kleinen
  Wrapper mit BLOB-Spalten.
  - Je Eintrag: Inhalt, ETag, Last-Modified, Expires, Seitenzahl, Status und
    Herkunft. Der Schlüssel `partition|url` ist derselbe wie im Speicher.
  - LRU-Grenze 512 MB, Räumung auf 90 %.
  - Einträge eines anderen Compatibility-Date fallen beim Öffnen weg.
  - Bei einem Datenbankfehler wird der Speicher für den Lauf abgeschaltet,
    ohne dass ein Abruf scheitert.
  - Ins Messprotokoll schreibt er Öffnen, Treffer, Speichern und Räumungen.
- Einbindung in `ESIClient`:
  - Bei einem Fehltreffer im Speicher wird zuerst die Platte gefragt.
  - Frische Einträge kommen ohne Netz zurück; abgelaufene liefern die
    Validatoren für einen bedingten Abruf.
  - Neue Antworten werden durchgeschrieben.
  - Ein nicht mehr lesbarer Inhalt von der Platte wird verworfen und neu
    geladen.
  - `persistsDurably` hält das öffentliche Regions-Orderbuch ohne `type_id`
    und `/contracts/public/` nur im Speicher.
  - Charakter-Trennung, Seitenwechsel bei neuem Snapshot und gezielte
    Massenfreigabe löschen auch die dauerhaften Kopien. Speicher-Trim und
    Speicherdruck tun das nicht.
- `RuntimeState` übergibt den Speicher. Der Ordner `caches` steht auf der
  Ausnahmeliste von `ConsolidationBackup`.
- Zwei neue Dateien sind im Xcode-Projekt eingetragen (Präfix `01A0D002`).

Prüfung (automatisch):
- Neun neue Tests:
  - Neustart mit frischem Eintrag ohne Netzabruf;
  - Neustart mit abgelaufenem Eintrag: bedingter Abruf mit `If-None-Match`,
    304 verlängert die Ablaufzeit;
  - Massenabrufe nur im Speicher, Strukturbuch und Einzeltyp-Preise dauerhaft;
  - Charakter-Trennung löscht nur dessen Einträge;
  - LRU-Räumung;
  - anderes Compatibility-Date verworfen;
  - unlesbarer Inhalt wird aus dem Netz ersetzt;
  - unbenutzbare Datei lässt Abrufe weiterlaufen;
  - Seiten eines anderen Snapshots werden dauerhaft entfernt.
- Der Sicherungstest prüft, dass `caches` nicht in der `.nexusbackup` landet.
- `swift test` 564 + 70 Tests; `EVEStaticDataKit` 12; `xcodebuild … test`
  564 Tests, `TEST SUCCEEDED`.
- `swift-format lint --strict`: neue Dateien ohne Befund, keine neuen Befunde
  in den geänderten Dateien. `git diff --check` fehlerfrei.

Nicht geprüft:
- Verhalten in der laufenden App: Zähler `early` nach einem Neustart, Dauer
  und Dateigröße mit echten Charakteren.
- Eigentümerabnahme.

Offen: Auftrag 3, der Live-Lauf mit Auswertung (Startzeit, Main-Hub-Scan,
ESI-Last, CCP-Zähler) und Abnahmeliste.

## 23.10.2026 – Live-Lauf: Start, Main-Hub-Scan und ESI-Last

Ablauf:
- Der Eigentümer hat die App beendet und in Xcode neu gebaut und gestartet
  (Stand `3236ae9`): erster Start mit leerem dauerhaftem Cache um 21:29.
- Danach folgten ein zweiter Start um 21:31 und um 21:34 ein manueller
  Main-Hub-Scan über **Update**.
- Aufgezeichnet wurde mit `/usr/bin/log stream` (Kategorie `performance`). Die
  echte App wurde nicht ferngesteuert.

Ergebnisse (live geprüft, echte Daten):

| Messung | 1. Start (Cache leer) | 2. Start (Cache gefüllt) |
|---|---|---|
| Konfiguration bereit | 6,0 s | 5,3 s |
| Charaktere synchronisiert | 26,6 s | 17,8 s |
| Start abgeschlossen | 26,9 s | 18,2 s |
| Dauerhafter Cache beim Öffnen | 0 Einträge | 818 Einträge, 41 MB |

- Facility-Dogma kam beide Male aus der Katalogtabelle: 152 Typen in 4–5 ms.
- Zweiter Start bis zum Scan (2,8 min):
  - 780 Antworten von der Platte statt von ESI;
  - 343 Netzabrufe, davon 163 als 304.
  - Für den ersten Start fehlt die Anzahl der Netzabrufe, weil die
    ESI-Zusammenfassung erst beim nächsten Abruf nach 60 s erscheint und die
    App vorher beendet wurde (Messlücke).
- Main-Hub-Scan manuell, 24,5 s gesamt:

  | Phase | Dauer |
  |---|---|
  | Definitionen, Orderbuch, Preise, Systeme | 9,8 s |
  | Nachfrage | 0,9 s |
  | Namen, Klassifikationen, Volumen | 0,08 s (4.765 Volumen aus dem SDE, kein `/universe/types`-Abruf) |
  | Analyse | 1,0 s |
  | Speichern | 0,8 s |
  | Home-Hub | 1,5 s |
  | Coalition-Hub | 10,3 s |

  - Die ESI-Last des Scans: 458 Anfragen, davon 404 Seiten des
    Regions-Orderbuchs und 54 Strukturmarkt-Abrufe, rund 102 MB.
- Cache-Ordner danach: 55 MB.

CCP-Regelprüfung (live):
- Erfüllt:
  - User-Agent und Compatibility-Date bei allen Anfragen vorhanden, kein
    Datum in der Zukunft;
  - keine 420 und keine 429;
  - Token-Budgets weit im grünen Bereich (niedrigster Restwert `char-wallet`
    142);
  - im Scan selbst kein früher Abruf.
- Befund 1: 51 Antworten mit 4xx vor dem Scan, rechnerisch genau die 51
  Strukturdetail-Abrufe `/universe/structures/{id}` ohne 304.
  `PlayerStructureSearchService` fragt nicht zugängliche Strukturen bei jedem
  Start erneut ab (403, „inaccessible“) und merkt sich das nicht.
  - Folge: Das Fehlerbudget sank auf 49 von 100. Die App bremst erst bei 20;
    CCP rät von wiederholten 4xx ab, die je 5 Tokens kosten.
- Befund 2: Sechs frühe Abrufe des Strukturmarkt-Orderbuchs
  `/markets/structures/{id}/` vor dem Scan. Die Ursache ist nicht geklärt.
  Möglich sind ein zweiter Abruf derselben URL mit einem anderen Charakter
  oder ein Neulesen nach einem Snapshot-Wechsel. Der Zähler erkennt Abrufe
  nur je URL.

Eigentümerabnahme: am 23.10.2026 erteilt, für die statischen Daten aus dem
SDE, das Messprotokoll und den dauerhaften ESI-Cache. Grundlage war die
Abnahmeliste: Industrieprofile (Strukturen, Service-Module, Rigs),
Main-/Home-/Coalition-Hub-Chancen nach dem Scan, verpackte Volumen im Planner,
Charakterdaten nach dem Neustart und Geschwindigkeit.

Offen:
- Folgeaufträge:
  - nicht zugängliche Strukturen merken statt bei jedem Start erneut abfragen;
  - Ursache der frühen Strukturmarkt-Abrufe klären;
  - ESI-Zusammenfassung zusätzlich beim Startende schreiben.

## 23.10.2026 – Wiederholte 403/404 bei Strukturdetails abgestellt

Anlass: Befund aus dem Live-Lauf. Je Start kamen 51 Antworten mit 4xx von
`/universe/structures/{id}`, und das Fehlerbudget sank auf 49 von 100.
Entscheidungen in [DECISIONS.md](Documentation/Consolidation/DECISIONS.md).

Änderung:
- `ESIEndpoint.rememberedFailureDuration`: Ein 403/404 dieses GET wird je
  Partition (Charakter) und URL gemerkt und bis zum Ablauf lokal als
  `forbidden`/`notFound` beantwortet, ohne Netzabruf.
- Gemerkt wird im Speicher von `ESIClient` und dauerhaft in
  `caches/esi-responses.sqlite`: neue Tabelle `esi_failures`, Schema v2 mit
  Migration von v1.
- Ein Erfolg löscht den Merker. `get(..., revalidatingRememberedFailure:)`
  fragt trotzdem neu; die Profil-Struktursuche nutzt das.
- Die Charakter-Trennung löscht die Merker.
- `PlayerStructureSearchService.detailEndpoint` setzt 24 Stunden für den
  Abgleich (`resolveKnownStructures`) und die Suche.

Prüfung (automatisch):
- Sechs neue Tests:
  - 403 innerhalb von 24 h ohne erneuten Abruf, danach erneute Prüfung mit
    Erfolg;
  - 404 bleibt über einen Neustart gemerkt, getrennt je Charakter;
  - Suche fragt neu und löscht den Merker;
  - andere 4xx und Endpunkte ohne Frist werden nicht gemerkt;
  - Charakter-Trennung vergisst die Merker;
  - Migration einer v1-Datei.
- Der Lint ist für die geänderten Dateien ohne Befund, und
  `git diff --check` ist fehlerfrei.
- `swift test` 570 + 70 Tests; `EVEStaticDataKit` 12; `xcodebuild … test`
  570 Tests, `TEST SUCCEEDED`.

Nicht geprüft: Live-Wirkung (4xx-Zähler und niedrigstes Fehlerbudget beim
nächsten und übernächsten Start) und die Eigentümerabnahme.

## 23.10.2026 – Token-Erneuerung je Charakter nur einmal gleichzeitig

Anlass: Nach dem Neubau meldete die App um 21:50 bei Donna Aumer „Die lokale
EVE-Autorisierung fehlt“, obwohl ihr Refresh-Token im Schlüsselbund lag. Er
war um 21:50:27 neu geschrieben worden.

Ursache:
- `EVESSOService.accessTokenLease` hatte keinen Schutz gegen gleichzeitige
  Aufrufe. Während `await exchange.refresh` konnte ein zweiter Aufruf für
  denselben Charakter in den Actor eintreten und ebenfalls erneuern.
- Die unsignierte Debug-App nutzt den Datei-Schlüsselbund. Nach einem Neubau
  ersetzt sie fremd signierte Einträge durch Löschen und Neuanlegen. Ein
  Lesen in dieser Lücke liefert „kein Token“.
- Die Gegenprobe mit den neuen Tests am alten Code zeigte eine zweite Lücke:
  Ein Widerruf während einer laufenden Erneuerung wurde von deren Ergebnis
  überschrieben, der Token landete wieder im Schlüsselbund.

Änderung:
- Pro Charakter läuft höchstens ein Erneuerungs-Task. Weitere Aufrufe warten
  auf dessen Ergebnis.
- Der Task ist unstrukturiert, sodass ein abgebrochener Aufrufer einen schon
  rotierten Token nicht verliert.
- Eine Generationsnummer je Charakter, erhöht bei Widerruf und bei neuer
  Anmeldung, verhindert, dass eine ältere Erneuerung speichert.
- Rechenregeln, Scopes und Schlüsselbund-Ablage bleiben unverändert.

Prüfung (automatisch):
- Zwei neue Tests:
  - fünf gleichzeitige Aufrufe: 1 Erneuerung, 1 Laden, 1 Speichern;
  - Widerruf während der Erneuerung: kein Speichern, Token bleibt gelöscht.
- Gegenprobe gegen den alten Code: Beide Tests scheitern dort, mit 6
  Befunden.
- Lint: keine neuen Befunde.
- `swift test` 572 + 70 Tests; `EVEStaticDataKit` 12; `xcodebuild … test`
  572 Tests, `TEST SUCCEEDED`. Nach der Lint-Korrektur der Testhilfe liefen
  die Auth-Tests erneut grün (32).

Nicht geprüft: Live-Wirkung beim nächsten Abgleich nach einem Neubau und die
Eigentümerabnahme.

## 23.10.2026 – Live-Bestätigung: Strukturmerker und Token-Erneuerung

Ablauf (Eigentümer startet, Aufzeichnung per `/usr/bin/log stream`):
- Start A um 22:56 nach Neubau in Xcode (Stand `440b6fd` plus uncommittete
  Handel-Änderungen einer anderen Sitzung).
- Start B um 23:07 ohne Neubau.

Ergebnisse (live geprüft, echte Daten):
- **Token-Erneuerung:** Nach dem Neubau wurden alle 15 Charaktere um 22:57
  synchronisiert, auch Donna Aumer. Keine Meldung „Autorisierung fehlt“.
- **Strukturmerker:** Start A legte 51 Merker an (alle 403). Start B:
  - `4xx=0` (vorher 51 je Start);
  - niedrigstes Fehlerbudget 89 von 100 (vorher 49);
  - keine 420/429;
  - Header vollständig.
- Start B lief mit 593 Netzabrufen, davon 340 als 304, und 770 Antworten von
  der Platte. Der Cache war rund 1,5 Stunden alt; die meisten Einträge waren
  abgelaufen und wurden bedingt geprüft.
- Startdauer B: 79,5 s, Charaktere 74,5 s; zuvor gemessen 18,2 s.
  - Ursache nicht belegt. Wahrscheinlich die bedingten Prüfabrufe der
    abgelaufenen Einträge und die zur Startzeit laufenden Marktanalysen.
  - Eine Verlangsamung durch die beiden Fixes ist nicht erkennbar: Beide
    sparen nur Abrufe ein.
- **Befund 2 aufgeklärt:** Die „frühen“ Abrufe (31 Strukturdetails, 13
  Strukturmarkt) sind dieselbe URL für verschiedene Charaktere. Der Cache hält
  210 Strukturdetail-Einträge für 71 Strukturen.
  - Jeder Charakter fragt mit eigenem Token und hat einen eigenen
    Cache-Eintrag. Es ist kein erneuter Abruf derselben Antwort vor `Expires`.
  - Der Messzähler `early` erkennt nur die URL, nicht den Charakter.

Offen:
- Entscheidung, ob Strukturdetails und Strukturmärkte nur über einen
  berechtigten Charakter geladen werden sollen (weniger Abrufe).
- Zähler `early` je Charakter-Partition statt je URL.
- Abnahme der beiden Fixes durch den Eigentümer.

## 24.10.2026 – Strukturdaten teilen, Messzähler je Charakter, Startdauer untersucht

Änderung (Entscheidungen in [DECISIONS.md](Documentation/Consolidation/DECISIONS.md)):
- `ESIEndpoint.sharesResponsesAcrossCharacters`: Eine frische
  authentifizierte Antwort liegt zusätzlich unter `shared|url`, im Speicher
  und dauerhaft.
  - Jeder Charakter bekommt sie bis `Expires`, und zwar vor der Prüfung
    seiner gemerkten 403/404.
  - Das Neulesen bei einem Seiten-Snapshot-Wechsel entfernt auch die
    geteilten Seiten.
- Gesetzt für Strukturdetails (`PlayerStructureSearchService.detailEndpoint`)
  und Strukturmarkt-Orderbücher (`structureOrderSnapshot`).
- Ursache der frühen Strukturmarkt-Abrufe: Mond-/Mineralanalysen (Händler je
  Hub), Reaktionen (niedrigste Charakter-ID) und Home-/Coalition-Scans (eigener
  Händler) wählten für dasselbe Buch verschiedene Charaktere.
- `MeasuringESITransport` zählt frühe Abrufe je Charakter. Den Charakter
  liest er aus dem `sub` des Access-Tokens, nur im Speicher und nie
  protokolliert.

Prüfung (automatisch):
- Vier neue Tests:
  - Strukturdetails eines Charakters dienen allen, auch nach einem Neustart,
    und werden nach Ablauf je Charakter neu geladen;
  - die geteilte Kopie bedient auch einen Charakter mit gemerktem 403;
  - ein Snapshot-Wechsel verwirft die geteilte Seite;
  - frühe Abrufe werden je Charakter gezählt.
- `swift test` 577 + 70 Tests; `EVEStaticDataKit` 12; `xcodebuild … test`
  577 Tests, `TEST SUCCEEDED`.
- Lint ohne Befund, `git diff --check` fehlerfrei.

Untersuchung der Startdauer (Start B am 23.10.2026, 23:07, Cache rund 1,5 h
alt):
- 15 Charaktere wurden nacheinander abgeglichen, von 23:07:20 bis 23:08:22.
  - Im Schnitt gut 4 s je Charakter, einzelne 8–10 s.
  - Danach 7 s Nacharbeiten (LP, Handelslogbuch, Abgleich) und 5 s Analysen.
- Erster Start mit leerem Cache (21:29): Charaktere nach 26,6 s.
  - Der Start mit abgelaufenem Cache war also langsamer als der mit leerem.
  - Das widerspricht der Erwartung, denn 304 sind kleiner als 200.
- Kandidaten, nicht belegt:
  1. Jede 304-Antwort schreibt den vollen Inhalt erneut in die Cache-Datei
     (591 Schreibvorgänge). Der ESI-Client wartet auf jeden Schreibvorgang,
     und diese laufen nacheinander über einen Actor.
  2. Die Marktanalysen beim Start konkurrieren mit dem Abgleich um die sechs
     Transportplätze: 243 Einzeltyp-Orders und 175 Strukturbuch-Abrufe; die
     Strukturbücher halbieren sich jetzt durch das Teilen.
  3. Die Antwortzeiten von ESI zur späten Abendzeit.
- Die vorhandene Messung zeigt keine Dauer je Charakter und keine
  Antwortzeiten. Vorschlag:
  - Meilenstein je Charakter-Abgleich;
  - Antwortzeiten je Routenfamilie im Messprotokoll;
  - Schreibdauer der Cache-Datei;
  - danach zwei Starts mit abgelaufenem Cache vergleichen.

Nicht geprüft: Live-Wirkung des Teilens, Abnahme.

## 30.10.2026 – Manuelle Lager entfernt

Auftrag: Schaltfläche **Manuelle Lager** und die manuelle Eingabe im Lager
vollständig entfernen, ohne Funktionen des Planers oder der übrigen App zu
verändern.

Ergebnis:
- Entfernt:
  - Schaltfläche, Dialog, Bestandsbearbeitung und zusätzliche Warnschwellen;
  - CSV-Import mit Parser und Dateileser (`ConsolidationImports`,
    `ConsolidationCSV`) samt deren Tests;
  - Abschnitt **Letzte Importberichte** in den allgemeinen Einstellungen;
  - nur dafür genutzte Hilfen und Vorschauzeilen.
- Unverändert: Planner-Handeingabe **Manueller Lagerbestand**, Mindestbestände
  und Alarme im Lager, synchronisierte Bestände und alle Rechenregeln.
- Altdaten: `warehouses`, `imports` und `warningThresholds` bleiben im
  `ConsolidationWorkspace` und werden unverändert gespeichert. Schema, Format
  und Sicherungen sind unverändert
  ([Entscheidung](Documentation/Consolidation/DECISIONS.md)).

Prüfung:
- `swift test` 655 + 84 Tests; `EVEStaticDataKit` 13 Tests;
  `xcodebuild … test` 655 Tests, `TEST SUCCEEDED`.
- Neuer Roundtrip-Test für die Altdaten; `git diff --check` fehlerfrei.

Nicht geprüft: Sichtprüfung in der laufenden App, Abnahme.

## 30.10.2026 – Reaktionen: Kostenanalyse bis zu den Ursprungsmaterialien

Auftrag: Im aufgeklappten Reaktionsergebnis die vollständig zurückverfolgte
Kette zeigen und die günstigste Variante dem Direktkauf gegenüberstellen.
Eigentümerentscheidungen: auch Fertigung auflösen, vier Varianten, Kopfwerte
rechnen mit der günstigsten Kette.

Ergebnis:
- `ComponentCostResolver` um Strategie, Transportaufschlag und Versorgungsbaum
  erweitert; ohne die neuen Parameter rechnet er wie bisher.
- `ReactionProfitabilityAnalyzer` bewertet Zwischenproduktkauf, reine Kette und
  Mischung über die summierte Einkaufsliste und übernimmt die günstigste in die
  Kopfwerte. Marktdaten, Namen und Volumina umfassen die ganze Kette.
- Regeländerung auf Auftrag: Wertschöpfung, Filter, Sortierung, Kacheln und
  Dashboard-Kachel können gegenüber dem bisherigen Stand abweichen
  ([PRODUCT.md](PRODUCT.md)).

Prüfung:
- `swift test` 659 + 84 Tests, davon vier neue; `EVEStaticDataKit` 13 Tests;
  `xcodebuild … test` 659 Tests, `TEST SUCCEEDED`.

Nicht geprüft: Sichtprüfung und Laufzeit in der App mit Live-Marktdaten, Abnahme.

## 30.10.2026 – Planer: Empfehlung mit günstigster Kette

Auftrag: Die Planer-Empfehlung soll die günstigste Kette oder den Direktkauf
wählen, falls dieser günstiger ist.

Ergebnis:
- `makeOrBuyAnalysis` bewertet zusätzlich die Kette bis zu den Rohstoffen mit den
  Planner-Regeln und übernimmt sie, wenn sie günstiger als der einstufige Bau ist.
- `MakeOrBuyRecommendationApplication` setzt verdeckte Kettenstufen in einem
  Schritt.
- Unverändert: Standard **Bauen** ohne Übernahme; Planzahlen rechnet der Planner.

Prüfung: `swift test` 662 + 84 Tests, davon drei neue; `EVEStaticDataKit` 13 Tests;
`xcodebuild … test` 662 Tests, `TEST SUCCEEDED`.

Nicht geprüft: Sichtprüfung und Rechenzeit mit Live-Daten, Abnahme.

## 30.10.2026 – Planer: feste Blueprint-Quelle (Prompt 1 von 4)

Auftrag: Reihenfolge eigene BPO am Produktionsort, eigene BPC am Produktionsort,
Kauf aus Verträgen; beste BPC nach Material- plus Vertragskosten.

Ergebnis:
- `blueprintAssessment` nutzt die neue feste Kette. Eigene Blueprints an anderen
  Orten bleiben nur manuell wählbar.
- Neue Quelle `useOwnedBPCWithContracts`: eigene BPC-Runs am Ort, Rest aus Verträgen.
- `ProductionTreeBPCContractSelector` bewertet über `BlueprintMaterialValuation`
  Material plus Vertragspreis; der Supply-Planner folgt derselben Auswahl.
- Bewertung und Versorgung nutzen dieselben Runs und Reservierungen. Die
  Baumrechnung bewertet gekaufte BPOs wie der Planner.

Prüfung: `swift test` 673 + 84 Tests, davon elf neue; `EVEStaticDataKit` 13 Tests;
`xcodebuild … test` 673 Tests, `TEST SUCCEEDED`; `git diff --check` fehlerfrei.

Nicht geprüft: Sichtprüfung und Vergleich mit Live-Daten, Abnahme.

Offen: Bereits in der Sitzung festgeschriebene Quellen werden erst mit Prompt 3
von neuen Empfehlungen getrennt. Einkaufsorte, Automatik und Oberfläche folgen in
den Prompts 2 bis 4.

## 30.10.2026 – Planer: Einkaufsorte (Prompt 2 von 4)

Auftrag: Einkaufsorte vor der Berechnung wählen, je Material der billigste Ort
einschließlich Transport, Aufteilung bei fehlender Tiefe, Liste je Ort.

Ergebnis:
- Neues `PlannerPurchaseBook` füllt Mengen über alle gewählten Orte und liefert
  Preise und `purchaseAllocations`. Ohne `purchaseMarkets` bleibt der Main-Hub-Pfad.
- Material, Make-or-Buy, Kette und Eingangslogistik rechnen damit, je Herkunft mit
  eigener Strecke. Auswahl unter `planner.purchase-locations.draft.v1`, ohne
  Schemaänderung.
- Einkaufsliste und Multibuy über `EVEShoppingList.locationGroups` je Ort.

Abweichung vom Plan: Das Überschreiben von `purchaseLocation` auf den Main Hub blieb
stehen, weil das Feld den Einkauf nicht mehr steuert. Die Anzeige nutzt die
Allokationen.

Prüfung: `swift test` 679 + 84 Tests, davon sechs neue; `EVEStaticDataKit` 13 Tests;
`xcodebuild … test` 679 Tests, `TEST SUCCEEDED`; `git diff --check` fehlerfrei.

Nicht geprüft: GUI-Durchlauf mit isoliertem Testbestand, Live-Märkte, Abnahme.

Offen: Bauplan-Baum und Materialwert des Vertragsvergleichs rechnen weiter mit
Main-Hub-Preisen. Automatik und Oberfläche folgen in den Prompts 3 und 4.

## 30.10.2026 – Planer: Automatik (Prompt 3 von 4)

Auftrag: günstigste Variante als Standard, Blueprint-Kosten und echtes ME in der
Bauseite, Trennung automatischer und manueller Wahl, automatisches Neurechnen.

Ergebnis:
- `IndustryPlanningContext.automaticSupply` lässt den Planner Bauen oder Kaufen in
  bis zu fünf Durchläufen selbst festlegen; andere Bereiche bleiben unverändert.
- Die Bauseite zählt im Planer Blueprint-Kosten und das ME der Quelle mit.
- `PlannerManualDecisions` hält nur Eingriffe, `PlannerCalculationScheduler` bündelt
  Änderungen, bricht alte Läufe ab und holt den letzten Wunsch nach.
- „Empfehlungen übernehmen“ ist durch „Manuelle Eingriffe zurücksetzen“ ersetzt.

Prüfung: `swift test` 688 + 84 Tests, davon neun neue; `EVEStaticDataKit` 13 Tests;
`xcodebuild … test` 688 Tests, `TEST SUCCEEDED`; `git diff --check` fehlerfrei.

Nicht geprüft: Die isoliert gestartete App lief zwölf Sekunden ohne Absturz, aber
Fensteraufnahme und Bedienung kamen nicht zustande, und der Testbestand hatte keine
Planer-Grundlage. Automatik und Neurechnen wurden also nie in der App ausgelöst.
Live-Märkte und Abnahme stehen ebenfalls aus.

Offen: Die Blueprint-Wahl entscheidet zuerst mit Main-Hub-Preisen. Oberfläche folgt in
Prompt 4; „Berechnen“ und „BPO/BPC übernehmen“ bestehen bis dahin als Sofortstart.

## 31.10.2026 – Planer: Design und Workflow (Prompt 4 von 4)

Auftrag: neuer Aufbau, Status, Markierung und Zurücksetzen von Eingriffen, Blueprint-
Stufe mit Grund, Weg zu fehlenden Einstellungen.

Ergebnis:
- Reihenfolge wie in `PRODUCT.md`; Details aufklappbar, historische Pläne ohne Einklappen.
- Neue Datei `PlannerAutomationViews.swift`; Regeln für Status, Weg, Stufe und fehlende
  Einstellungen in `PlannerAutomation.swift`.
- „Berechnen“ heißt „Jetzt neu berechnen“; „BPO/BPC übernehmen“ und Neu-berechnen-Hinweise
  entfallen. Eingriffe lassen sich je Zeile zurücknehmen.

Abweichung vom Plan: Kein Hinweis auf fehlende Anlagen, weil immer eine Standardanlage besteht.

Prüfung: `swift test` 691 + 84 Tests; `EVEStaticDataKit` 13 Tests; `xcodebuild … test`
691 Tests, `TEST SUCCEEDED`; isolierte App per PID: Planer geöffnet, Status und Hinweisweg zu SDE bedient.

Nicht geprüft: Mangels SDE im leeren Testbestand lief keine Berechnung in der App. Ergebnis,
Details, Markierungen und automatisches Neurechnen wurden nicht gesehen. Live-Märkte und
Abnahme stehen aus.

## 31.10.2026 – Planer: Start nur über Berechnen

Auftrag: Der Eigentümer meldet, dass der Planer nicht mehr funktioniert; die Rechnung
soll erst über „Berechnen“ starten.

Ergebnis: Automatischer Start entfernt, Knopf „Berechnen“ wiederhergestellt. Der
Aktiv-Zustand hängt nicht mehr am nicht beobachteten Scheduler, der den Knopf gesperrt
lassen konnte.

Prüfung: `swift test` 691 + 84 Tests; `xcodebuild … test` `TEST SUCCEEDED`; `EVEStaticDataKit` unverändert.

Nicht geprüft: Die gemeldete Störung wurde nicht nachgestellt, ihre Ursache ist nicht
belegt. Eine Berechnung in der App und die Abnahme stehen aus.

## 31.10.2026 – Planer: Gekaufte Reaktionsformeln

Auftrag: Ursache der nicht verfügbaren Gewinne finden, Formeln ermitteln, Automatik bauen.

Befund: Im Ark-Plan hatten vier Reaktionen keine Kosten. ESI zeigt ihre Formeln in The
Forge ab 10 bzw. 15 Mio. ISK bei NPC-Stationen; in Jita 4-4 teurer oder gar nicht.

Ergebnis: Formelkosten nur aus der günstigsten NPC-Order der Region (365 Tage Laufzeit),
einmalig; eigene Formel ohne weitere Kosten; Kauf des Produkts, wenn keine Quelle besteht.

Prüfung: `swift test` 695 + 84 Tests; `EVEStaticDataKit` 13 Tests; `xcodebuild … test` 695 Tests, `TEST SUCCEEDED`.

Nicht geprüft: Ark-Plan in der App neu gerechnet; Abnahme.

## 31.10.2026 – Planer: Formel am Main Hub

Auftrag: Eine eigene Formel gilt auch am Main Hub als vorhanden, weil sie von dort mit den
Materialien per JF-Service mitgeht.

Ergebnis: Formel am Produktionsort oder Main Hub ohne Kosten, Produktionsort hat Vorrang.
Fertigungs-BPOs bleiben unverändert. Die EVE-Einkaufsliste nennt die Formel unter „Mit den
Materialien versenden“; Volumen und NPC-Preis, ersatzweise ESI-Durchschnittspreis, als
Collateral laufen in die Eingangslogistik.

Prüfung: `swift test` 701 + 84 Tests; `EVEStaticDataKit` 13 Tests; `xcodebuild … test` 701 Tests, `TEST SUCCEEDED`.

Eigentümerrückmeldung: Der Ark-Plan zeigt nach „Berechnen“ wieder Gewinne.

Nicht geprüft: Hinweis „Mit den Materialien versenden“ in der App; formale Abnahme.

## 31.10.2026: Lagerbewertung und Mehrprodukt-Weg im Planer

- **Umfang:** Lagerverbrauch trotz fehlender Markttiefe bewerten (beide Hubs, dann günstigste Produktionskette); Kosten, Zielmarkt und Allianzverkauf je Produkt; Panel „Produkte im Plan“; Produktionsübersicht übernimmt Produktanteile und Zielmarkt.
- **Anlass:** Im Ark-Plan fehlten alle Kosten und Gewinne, weil der Main Hub nur 486 von 614 Capital Linear Shield Emitter und 703 von 962 Capital Tesseract Capacitor Unit anbot, obwohl das Lager beide vollständig deckte.
- **Ergebnis:** Umgesetzt, Entscheidungen in `Documentation/Consolidation/DECISIONS.md`.
- **Prüfung:** `swift test` (705 und 92 Tests), `EVEStaticDataKit` (13 Tests) und natives `xcodebuild test` bestanden. Das neue Panel wurde einmalig mit Fixture-Daten außerhalb der App gerendert und angesehen. Der Ablauf in der laufenden App wurde nicht durchgeklickt, weil ein isolierter Datenordner weder SDE noch Marktdaten enthält.
- **Korrektur am selben Tag:** Lagerverbrauch zählt zum günstigeren Wert aus Markt und Versorgungskette; der Ark-Plan lag zuvor mit 8,08 Mrd. ISK weit über dem Vergleichswert von Ravworks (rund 5,47 Mrd. ISK).
- **Zweite Korrektur:** Lagerwert aus einem Referenzlauf ohne Lager, damit die Summe mit und ohne Lager gleich ist (Ark vorher 5.613 zu 5.416 Mio. ISK).
- **Info-Panel:** „So rechnet der Planer“ für Finanzübersicht, Zielmarkt und Verkaufsentscheidung aktualisiert.
- **Offen:** Live-Abnahme mit dem echten Ark-Plan und einem Mehrprodukt-Plan durch den Eigentümer; vorhandene Zeilen der Produktionsübersicht bleiben absichtlich unverändert.
- **Restlücken Produktionsübersicht:** Allianzmarkt ohne Preis übernimmt nicht mehr den Main-Hub-Preis; mehrere Produkte ohne Zielmarkt bleiben ohne Vorschlagspreis und erwarteten Gewinn; der Haken „Vollständig verkauft“ setzt die abgenommene Menge; ausstehende Kosten stehen als „~“ am Gewinn, ausstehender Eingangstransport zählt in der Zeile wie im Panel als 0. Entscheidungen 6 und 7 in `Documentation/Consolidation/DECISIONS.md`.
- **Prüfung Restlücken:** `swift test` (712 und 92 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (712 Tests, `TEST SUCCEEDED`), `check_planner_guide.py --self-test` bestanden. Nicht geprüft: Liste und Haken in der laufenden App; Abnahme durch den Eigentümer.
- **Commit-Stände:** Lagerbewertung und Info-Panel als zwei Commits, beide isoliert exportiert und geprüft. Nur Lagerbewertung: `swift test` (712 und 84 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (712 Tests, `TEST SUCCEEDED`). Mit Info-Panel: `swift test` (712 und 92 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (712 Tests, `TEST SUCCEEDED`). Die Info-Panel-Prüfung besteht erst über beide Commits zusammen, weil der Lagerbewertungs-Commit Planer-Quellen ohne das noch nicht vorhandene Panel ändert.

## 31.10.2026: Planer in Schritten, Rentabilität und Sammelproduktion

- **Umfang:** Nach der Skizze des Eigentümers führt eine Schrittleiste durch acht Abteilungen (Einstellungen, Produkte, Lager, Kosten, Anpassen, Einkauf, Bauaufträge, Verkauf). Neu sind die Prüfung „Rentabel?“ gegen alle Verkaufsszenarien mit Warnung und „Trotzdem produzieren“, die Auswahl Einzel- oder Sammelproduktion, Entfernen unrentabler Produkte und die Materialprüfung.
- **Ergebnis:** Umgesetzt, Entscheidungen in `Documentation/Consolidation/DECISIONS.md`. Rechenregeln unverändert, die vorhandenen Panels sind nur verschoben. Geändertes Verhalten: Lager = Nein ignoriert eine manuelle Liste, Lagerwahl und manueller Bestand zählen als Änderung, Vermerken ist ohne aktuellen Plan oder Zielmarkt gesperrt. Die Statuszeile und der Button Berechnen stehen in Schritt 3 und im Hinweis „Plan veraltet“, ⌘↩ wirkt daher nur dort.
- **Prüfung:** `swift test` (727 und 92 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (727 Tests, `TEST SUCCEEDED`), `check_planner_guide.py --self-test` bestanden. Sichtprüfung in einer isolierten App ohne Nutzerdaten, nur per PID, mit einem Fixture-Plan aus zwei Produkten: Schritte 1 bis 8, Sperren, Hinweis zur Produktionsart, „Trotzdem produzieren“, Entfernen, Hinweis „Plan veraltet“, Sperre beim Vermerken; Deutsch hell und Schritt 4 Englisch dunkel.
- **Nicht geprüft:** Eine echte Berechnung über die neuen Schritte und der Sprung danach zu Schritt 4 in der App, weil ein isolierter Datenordner weder SDE noch Marktdaten enthält; Einzelproduktion mit Plan, Lager = Nein, Materialprüfung mit echtem Lagerverbrauch, tatsächliches Vermerken und Absprung aus anderen Bereichen in der App; VoiceOver und Tastaturbedienung.
- **Offen:** Abnahme durch den Eigentümer mit einem echten Einzel- und einem Sammelplan.

## 31.10.2026: Manueller Bestand ersetzt das Lager im ganzen Ablauf

- **Umfang:** Auftrag des Eigentümers: Eine manuelle Liste ersetzt das normale Lager, der Ablauf bleibt derselbe wie beim Planen mit Lager. Die Endrechnung tat das schon; die Blueprint-Auflösung rechnete aber weiter mit dem echten Lager und plante so Bauschritte und Runs für einen anderen Bestand.
- **Ergebnis:** Die Blueprint-Auflösung nutzt die Liste, der Vergleichsgang ohne Bestand bleibt ohne Bestand. Ohne Liste ändert sich nichts. Ungültige Zeilen stoppen die Berechnung jetzt vor dem ersten Rechengang, der bisherige Plan bleibt. Der Schalter für das kombinierte Lager ist bei gefüllter Liste gesperrt, ein Hinweis nennt den Grund. Info-Panel, beide `Localizable.strings`, `PRODUCT.md`, `DECISIONS.md` und `ACCEPTANCE.md` angepasst. Eigene BPO/BPC bleiben nutzbar (vom Eigentümer bestätigt). Mengenziele des Lagers gelten für die Liste nicht.
- **Prüfung:** `swift test` (729 und 92 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (729 Tests, `TEST SUCCEEDED`), `check_planner_guide.py --self-test` bestanden. Zwei neue Tests prüfen die Bestandswahl als reine Regel.
- **Nicht geprüft:** Eine echte Berechnung mit manueller Liste in der App; dafür fehlen im isolierten Datenordner SDE und Marktdaten, und der RuntimeState-Pfad hat keinen eigenen Test. Hinweis und gesperrter Schalter wurden nicht sichtgeprüft, weil der Bildschirmschoner lief und die isolierte App kein Fenster lieferte.
- **Offen:** Abnahme durch den Eigentümer.

## 31.10.2026: Fehleranzeige, Blueprint-Runs und Verkaufswahl je Produkt

- **Anlass:** Erster echter Test des Schrittplaners durch den Eigentümer. Belegt durch lesenden Blick in den gespeicherten Plan: Die Eingabe `Rheag` brach die Blueprint-Auflösung ab, der Plan von 13:19 (`Nomad × 3`) blieb stehen und der Status zeigte nur „Veraltet“. Der Plan brauchte 39 und 36 Runs bei 38 und 35 reservierten, obwohl die BPCs 2 und 5 freie Runs hatten.
- **Ergebnis:** Fehler nennen Zeile und Namen und stehen als „Berechnung gestoppt“ in jedem Schritt; der alte Plan bleibt mit Hinweis sichtbar. Ein abgebrochener Lauf stellt auch den vorherigen Plan wieder her, statt den Vergleichsgang ohne Bestand stehen zu lassen. Schritt 2 prüft Namen gegen das SDE. Der Kontrollgang löst Blueprints mit dem echten Run-Bedarf neu auf. Schritt 4 zeigt je Produkt Kosten und Verkaufswahl, der beste Verkauf ist Vorschlag, die Warnung hängt am gewählten Verkauf, Schritt 8 teilt dieselbe Wahl, die Produktionsübersicht übernimmt das gewählte Szenario. Entscheidungen in `Documentation/Consolidation/DECISIONS.md`. Die Rechenregeln der Szenarien und die Kostenverteilung sind unverändert.
- **Prüfung:** `swift test` (745 und 92 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (745 Tests, `TEST SUCCEEDED`), `check_planner_guide.py --self-test` bestanden. Sichtprüfung in einer isolierten App mit Testplan aus zwei Produkten: Tabelle in Schritt 4 und 8, Auswahlmenü, Verlust und Warnung, Allianz-Eingabe samt Grund bei fehlendem Preis, Freigabe der Schritte, Vermerken mit Sofortverkauf (Preis 200, Steuer 10) und Allianzpreis 1.000.
- **Nicht geprüft:** Echte Berechnung über SDE und Marktdaten, also auch der tatsächliche Wegfall der Blueprint-Warnung, die Anzeige von „Berechnung gestoppt“ nach einem echten Abbruch und die Namensprüfung in Schritt 2. Der RuntimeState-Pfad hat keinen eigenen Test, die neuen Regeln sind im Core getestet. Dass die Abweichung von der Aufteilung der Fenrir-Jobs kommt, ist plausibel, aber nicht bewiesen. Vertragshandel beim Vermerken ist nur am Code geprüft; die Testdaten hatten keinen Vertragspreis. VoiceOver und Tastatur.
- **Offen:** Abnahme durch den Eigentümer mit `Ark`, `Nomad`, `Rhea`.

## 01.11.2026: Werteprüfung, kompakter Schritt 4, deutsche Warnungen, Abschluss in Schritt 8

- **Anlass:** Lauf des Eigentümers mit Ark, Nomad und Rhea. Auftrag: Werte prüfen, Verkaufsauswahl und Allianzeingabe kompakter, Warnungen auf Deutsch, Multibuy-Gesamtliste in Schritt 6, Schritt 8 nur noch als Abschluss.
- **Werteprüfung (am gespeicherten Plan, nur lesend):** Summen und Installation stimmen, der EIV ist aus SDE und CCP-Preisen auf den ISK bestätigt. Gefunden und korrigiert: Blueprint-Kosten fielen wegen zufälliger IDs auf den Materialanteil zurück, die Lieferung wurde auch auf Home-Hub-Käufe verteilt, Kosten und Mindestpreis der Tabelle ließen den Produkttransport aus. Gegen eine temporäre Kopie des Plans nachgerechnet: BPC/BPO 75.250.000 / 141.734.141 / 101.411.176 ISK, Lieferung 0 / 772.399 / 1.227.600 ISK, Summe unverändert 16.657.358.947 ISK.
- **Ergebnis:** Verkaufsmenü mit kurzer Bezeichnung, Allianztabelle je Produkt, Details zugeklappt in Schritt 4, rund 90 Warnungstexte in beiden Sprachen mit Format und Argumenten (`DomainWarning.text`), Sichtbarkeit je gewähltem Verkauf (`PlannerWarningRelevance`), Gesamtliste je Hub (`EVEShoppingList.restockGroups`, `MaterialRequirement.restockAllocations`), Zusammenfassung in Schritt 8. Entscheidungen in `Documentation/Consolidation/DECISIONS.md`.
- **Prüfung:** `swift test` (753 und 93 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (753 Tests, `TEST SUCCEEDED`), `check_planner_guide.py --self-test`. Sichtprüfung in einer isolierten App ohne Benutzerdaten mit einem Testplan aus zwei Produkten: Menü, Allianztabelle samt abgelehnter Menge, deutsche Warnungen und ihre Sichtbarkeit, Gesamtliste, Zusammenfassung, Erfassen (Allianzpreis 1.000 ISK, Gebühr 20 ISK; Testdaten danach entfernt).
- **Nicht geprüft:** Eine echte Berechnung mit SDE und Marktdaten in der App, also auch die Aufteilung der Gesamtliste auf mehrere Hubs mit echten Orders. Einfügen der Multibuy-Listen in EVE, VoiceOver und Tastaturbedienung.
- **Offen:** Abnahme durch den Eigentümer nach einer neuen Berechnung.

## 01.11.2026: Zähler für Allianz-Einheiten, Korrektur der Aussage zu den Installationskosten

- **Anlass:** Der Eigentümer widersprach der Aussage, die Installationskosten unterschieden sich wegen unterschiedlicher Warenwerte, und vermisste einen Zähler für die Einheiten.
- **Befund:** Die Aussage war falsch formuliert. Zu Marktpreisen liegt der Materialwert der drei Schiffe nah beieinander (Ark 8.119, Nomad 8.172, Rhea 7.676 Mio. ISK; der T1-Frachter jeweils zum CCP-Durchschnittspreis). Der EIV (4.636, 8.195, 6.428 Mio. ISK) rechnet dagegen mit den Adjusted Prices von CCP, die bei diesen Capital-Komponenten stark vom Markt abweichen, etwa Capital Radar Sensor Cluster 29.836 statt 948.729 ISK und Capital Nanomechanical Microprocessor 2.361.433 statt 704.185 ISK. Die Rechnung folgt der Formel, der Abgleich mit dem EVE-Jobfenster steht aus. Die Rechenregel bleibt unverändert.
- **Ergebnis:** Die Allianztabelle hat einen Zähler mit Pfeilen, Pfeiltasten und „von N“. Eine größere Eingabe wird sofort auf die produzierte Menge begrenzt, 0 auf 1.
- **Prüfung:** `swift test` (753 und 93 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (753 Tests, `TEST SUCCEEDED`), `check_planner_guide.py --self-test`. Isolierte App ohne Benutzerdaten: 99 wird bei 3 produzierten Einheiten sofort zu 3, 2 bleibt 2, der Zähler folgt.
- **Nicht geprüft:** Jobkosten im EVE-Jobfenster, Klick auf die Zählerpfeile und die Pfeiltasten in der App (geprüft sind Eingabe und Begrenzung).
- **Offen:** Abgleich und Abnahme durch den Eigentümer.

## 01.11.2026: Abgleich der Jobkosten mit dem EVE-Jobfenster

- **Umfang:** Der Eigentümer hat Screenshots des Jobfensters für Ark, Nomad und Rhea in B9E-H6 geliefert (live geprüft, kein automatischer Test).
- **Ergebnis:** Jobkosten EVE / Planer: Ark 443.316.908 / 443.165.068, Nomad 783.722.584 / 783.454.151, Rhea 614.683.149 / 614.472.613 ISK. Die Abweichung beträgt bei allen dreien 0,0343 %. Rechnerisch entspricht sie einem Systemindex von 0,04803 statt der von ESI gelieferten 0,0480; das passt zur Rundung auf vier Stellen, ist aber nicht direkt belegt. Die fehlenden Materialmengen im Jobfenster stimmen mit den Bauzeilen des Plans überein. Die Unterschiede bei den Jobkosten der drei Schiffe sind damit echt.
- **Befund, nicht geändert:** Die Jobdauer weicht ab: EVE 9 T 23:11:45, Planer 16 T 05:45:36 (Faktor 0,614). `jobDurationSeconds` rechnet mit Basiszeit, Runs, Anlage und TE, aber ohne Charakter-Skills.
- **Offen:** Entscheidung des Eigentümers zur Jobdauer und Abnahme.

## 01.11.2026: Jobdauer mit Produktionscharakter, Skills und Implantaten

- **Auftrag:** Skills und Implantate in die Jobdauer einrechnen. Der Charakter wird vor dem Berechnen gewählt, Implantate werden manuell je Charakter eingestellt.
- **Ergebnis:** `IndustryJobTimeProfile` rechnet die Faktoren je Tätigkeit nach den SDE-Effekten, `IndustryTimeImplant` führt die Beancounter-Implantate BX, SC, RR und MY. Schritt 3 hat die Auswahl **Produktionscharakter**, die Slot-Zuordnung unter Daten & Einstellungen die Implantate, Schritt 7 nennt den Charakter. Blueprint-Skills kommen neu aus dem Katalog (`requiredSkillTypeIDs`), auch im Sammelpfad `completeDefinitions`. Ein Wechsel des Charakters macht den Plan veraltet. Die Kosten ändern sich nicht.
- **Prüfung:** `swift test` (758 und 93 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (758 Tests), `check_planner_guide.py --self-test`. Ein Test rechnet den Ark-Job aus dem EVE-Jobfenster nach und ergibt genau 861.105 Sekunden (9 T 23:11:45). Der aktive SDE-Katalog liefert für die Ark die Skills 11444, 11529, 22242 und 3380.
- **Nicht geprüft:** Die neuen Bedienelemente auf dem Bildschirm: Die isolierte App öffnete kein Fenster, während EVE im Vordergrund lief, und wurde deshalb beendet. Außerdem eine echte Berechnung, ein Lauf mit eingesetztem Implantat im Spiel und die Umrechnung von Kopieren, Forschung, Invention und Reaktionen gegen das Jobfenster.
- **Offen:** Abnahme durch den Eigentümer. Der Zeitplan rechnet alle Jobs mit dem einen gewählten Charakter.

## 01.11.2026: Planer zurücksetzen

- **Auftrag:** Button zum Zurücksetzen am Beginn des Planers.
- **Ergebnis:** Der Button steht neben dem Titel und fragt vorher nach. Er leert Produkte, manuellen Bestand, manuelle Eingriffe, übergebene Blueprints, Verkaufsentscheidungen und den aktiven Plan (`PlannerPersistenceController.resetPlanner`) und führt zu Schritt 1. Einstellungen, Produktionscharakter und erfasste Produktionen bleiben, gespeicherte Pläne werden nur inaktiv. Der Umfang ist von Claude festgelegt.
- **Prüfung:** `swift test` (758 und 94 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (758 Tests), `check_planner_guide.py --self-test`. Isolierte App ohne Benutzerdaten: Abbrechen ändert nichts; Bestätigen führt zu Schritt 1, der Plan bleibt gespeichert, aber inaktiv, der Entwurf ist leer. Die Auswahl **Produktionscharakter** aus dem vorigen Auftrag ist in Schritt 3 sichtbar.
- **Offen:** Abnahme durch den Eigentümer.

## 01.11.2026: Charakter je Produkt und Produzenten je Standort

- **Auftrag:** In Schritt 3 die Tabelle der Items mit Charakter-Auswahl je Item, Wahl merken, Vorauswahl der Produzenten je Produktionsstandort in den Einstellungen, ähnlich dem Refiner.
- **Ergebnis:** `PlannerProductCharacterTable` ersetzt die eine Auswahl vom selben Tag, `IndustryJobCharacterAssignment` ordnet jeden Job einem Charakter zu, `ConfiguredIndustryStructure.productionCharacterIDs` hält die Produzenten. Schritt 7 nennt den Charakter je Auftrag.
- **Prüfung:** `swift test` (760 und 94 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (760 Tests, `TEST SUCCEEDED` in frischem DerivedData-Ordner; der Standardordner scheiterte vorher an einem veralteten inkrementellen Testpaket), `check_planner_guide.py --self-test`. Isolierte App ohne Benutzerdaten: Tabelle in Schritt 3, Produzenten je Struktur und Implantat-Felder auf dem Bildschirm gesehen. Ohne SDE zeigt der Produktionsort dort „Nicht verfügbar“; die Begrenzung der Liste durch Produzenten ist deshalb nur im Core-Test geprüft, nicht in der App.
- **Offen:** Abnahme durch den Eigentümer.

## 01.11.2026: Charaktere und Implantate je Standort und Tätigkeit

- **Auftrag:** Implantatauswahl direkt an der Produzentenliste, beim Tatara Reaktions-Charaktere statt Produzenten, Charaktere und Implantate an allen Produktionsorten, Wirkung im Planer.
- **Ergebnis:** `IndustryLocationCrew` und `ConfiguredIndustryStructure.jobCrews` halten je Tätigkeit Charaktere und Implantate, `StructureCrewSection` zeigt nur die Listen, die der Standort kann. `IndustryJobCharacterAssignment` nutzt die Implantate des Standorts, auch für Wissenschaftsjobs. `IndustrySlotScheduler` und die Aufteilung zählen nur die Slots der Crew. Neue Warnung `industry.slots.location-without-slot`. Alte Produzentenlisten und Implantate je Charakter werden beim Laden übernommen.
- **Prüfung:** `swift test` (764 und 94 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (764 Tests, `TEST SUCCEEDED` in frischem DerivedData-Ordner), `check_planner_guide.py --self-test`. Die isolierte App startete, war aber nicht bedienbar, weil der Bildschirm gesperrt war. Die Einstellungsansicht wurde deshalb nur ohne Bildschirm mit erfundenen Charakteren gerendert: Listen je Tätigkeit, Implantat-Auswahl und Hinweise sind richtig, die deutschen Texte dieser Ansicht und das Anklicken sind dabei nicht geprüft.
- **Offen:** Sichtprüfung in der laufenden App, Abnahme mit echter Berechnung und im Spiel, siehe `Documentation/ACCEPTANCE.md`.

## 01.11.2026: Vergleichsmärkte als Einkaufsorte

- **Auftrag:** Alle unter Einstellungen festgelegten Märkte sollen bei den Einkaufsorten wählbar sein und in die Planung einfließen. Geklärt: Hubs und Vergleichsmärkte, Transportweg je Markt in den Einstellungen, nur Einkauf.
- **Ergebnis:** `ProductionBasis.plannerPurchaseLocations`, `MarketTransportSetting` und `LogisticsConfiguration.marketRoutes`, `PlannerPurchaseRoute` ersetzt in der Einkaufsquelle die reine Hub-Strecke. `MarketTransportEditor` in der Logistik, Hinweis am Markt in Schritt 1. Gewählte Vergleichsmärkte werden parallel geladen.
- **Prüfung:** `swift test` (767 und 94 Tests), `EVEStaticDataKit` (13 Tests), natives `xcodebuild test` (767 Tests, `TEST SUCCEEDED`), `check_planner_guide.py --self-test`. Der neue Test deckte auf, dass der Ausschlussgrund mit Marktnamen nicht übersetzbar war; er ist jetzt ein ganzer Satz ohne Namen. Der Logistik-Bereich wurde mit Beispielmärkten ohne Bildschirm gerendert. Der Hinweis in Schritt 1 und eine Berechnung in der laufenden App mit echten Marktdaten sind nicht geprüft.
- **Offen:** Abnahme mit echten Marktdaten, siehe `Documentation/ACCEPTANCE.md`.

## 02.11.2026: Analyse Stärken, Schwächen, Geschwindigkeit

- **Auftrag:** Die gesamte App auf Stärken und Schwächen prüfen, auch in Abläufen und Konsistenz, mit Schwerpunkt Planer und Handel, und Möglichkeiten nennen, sie ohne Genauigkeitsverlust schneller zu machen. Geklärt: Bericht ablegen und eine Prompt-Reihe für die Umsetzung anlegen; der unterschiedliche Sell-Preis von Planer und Handel bleibt.
- **Ergebnis:** [Documentation/ANALYSE_2026-11-02.md](Documentation/ANALYSE_2026-11-02.md) mit Stärken, Schwächen (P-L1 bis P-L8, H-L1 bis H-L4, Struktur), 14 Geschwindigkeitsmaßnahmen G0 bis G13 und der Prompt-Reihe A1 bis A8. Hauptbefunde: Die Planer-Ablaufsteuerung liegt in der Ansicht; ein Klick rechnet mindestens 4 bzw. mit Lager 8 volle Pläne und lädt dabei die Marktdaten jedes Mal neu; DOTLAN-Routen werden nicht zwischengespeichert; der Handel berechnet alle Zeilen bei jedem Neuzeichnen. Neuer Eintrag in `DECISIONS.md` und ein Satz in `PRODUCT.md` zum Sell-Preis ohne Preisschritt im Planer. Kein Code geändert, keine Rechenregel geändert.
- **Prüfung:** Nur statische Durchsicht von Quellcode, Steuerdateien und dev-diary. Keine Messung, kein Build, kein Test, keine Live-Prüfung; alle Durchlaufzahlen sind aus dem Code abgeleitet, Effekte geschätzt. `git diff --check` fehlerfrei.
- **Offen:** Umsetzung nur auf Auftrag, Start mit Prompt A1 (Messung und Golden-Master). Eigentümerentscheide zu P-L5, H-L1 und G10.

## 02.11.2026: A1 – Messpunkte und Golden-Master für den Planer

- **Auftrag:** Prompt A1 aus [ANALYSE_2026-11-02.md](Documentation/ANALYSE_2026-11-02.md): Messpunkte im Planer-Ablauf und im Handel, Golden-Master-Test, Messung eines typischen Klicks. Geklärt: Referenz als JSON-Datei, Test auf Runtime-Ebene, Messung mit einem signierten Release-Build durch den Eigentümer.
- **Ergebnis:**
  - Neu in `PerformanceLog.swift`: `PlannerCalculationMetrics` (Zähler je Klick über ein Task-Local) und `PerformanceAccumulator` (eine Logzeile je Fenster).
  - Gezählt bzw. gemessen werden Planberechnungen (`IndustryPlanner.singlePlan`), Marktabrufe (`TradeHubMarketService`), DOTLAN-Abrufe, Phasen von `RuntimeState.calculate` und `manufacturingProductionTree`, der ganze Klick (`planner.click`) und die Handelszeilen (`trade.rows`).
  - `RuntimeState.init` hat einen Test-Zugang `esiTransport`.
  - Neuer Test `PlannerGoldenMasterTests` mit Referenzen in `Tests/GoldenMaster/`: synthetischer SDE-Katalog und synthetisches ESI für Jita und Amarr; Fall 1 mit Reaktion, Zwischenprodukt, Lager und zwei Einkaufsorten, Fall 2 als Sammelproduktion. Neu aufzeichnen mit `EVE_NEXUS_RECORD_GOLDEN=1`.
  - Neuer Befund P-L9: Die Reihenfolge von `stockAllocations` folgt der Hash-Reihenfolge des Prozesses (Mengen gleich). Der Test vergleicht diese Liste als Menge; die App bleibt unverändert.
  - Keine Rechenregel und kein Ergebnis geändert.
- **Prüfung:**
  - Golden-Master in 13 Läufen grün, davon 5 mit Byte-Prüfung byte-identisch.
  - Der Stand `f1d6c6c` ohne Messpunkte, nur mit Test-Zugang, besteht gegen dieselben Referenzen in 3 von 3 Läufen byte-identisch. Damit ist belegt, dass die Messpunkte die Ergebnisse nicht verändern.
  - `swift test`: 767 und 97 Tests grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 767 Tests.
  - Logs unter `/private/tmp/eve-a1/logs/`.
- **Messung (live, Eigentümer-Klick mit echten Daten):**
  - Gemessen hat ein Debug-Build aus Xcodes DerivedData, nicht der bereitgelegte signierte Release-Build `~/Developer/EVE New Eden Nexus Builds/2026-11-02-release-f1d6c6c-a1/`.
  - Ein Klick dauerte 34,0 s: 14 Planberechnungen, 3 Blueprint-Bäume, 2 Rechenläufe, 561 ESI-Anfragen. Rund 30 s davon sind Datenladen, das nacheinander läuft (Hauptmarkt 8,9 s, Blueprint-/Formelmarkt 5,4 s, Strukturmärkte 12,3 s); Rechnen 3,6 s.
  - Während des Klicks lieferte ESI für 13 Typen neue Orderbücher (P-L3 bestätigt).
  - Handel: `calculatedRows` lief bei sichtbarem Handel im Median 6,8-mal pro Sekunde mit rund 1.100 Zeilen, im Median 21 % der Hauptthread-Zeit.
  - Einzelheiten in Abschnitt 9 des Berichts.
- **Offen:** Der Golden-Master deckt die Ablaufsteuerung der Planer-Ansicht noch nicht ab; sie folgt in A3. Eigentümerentscheid, ob A3 und A4 vor A2 kommen. Eine Messung mit dem Release-Build ist optional.

## 03.11.2026: A2 – Schnellgewinne (DOTLAN-Cache, Cache-Kürzung, Vergleichsmärkte, Logbuch-Abgleich)

- **Auftrag:** Prompt A2 aus [ANALYSE_2026-11-02.md](Documentation/ANALYSE_2026-11-02.md). Geklärt: DOTLAN-Seiten gelten während der App-Laufzeit, höchstens 24 Stunden; gemessen wird wie in A1 per Xcode-Debug.
- **Ergebnis:**
  - G2: `DOTLANJumpRouteService` hält ausgewertete Seiten je Abfrage-URL höchstens 24 Stunden (höchstens 64 Seiten); Fehler und nicht auswertbare Seiten werden nie gehalten. Der Nachweis nennt den Zeitpunkt des tatsächlichen Abrufs. Neuer Zähler `dotlan-cache-hits`.
  - G4: `RuntimeState.finishPlannerClick` kürzt den ESI-Speichercache nach dem ganzen Klick statt nach jedem `calculate`.
  - G6: Vergleichsmärkte laden parallel zu den Hubs (`plannerComparisonMarketLoads`); Blueprint-Namen, Invention-Definitionen und Produktcharaktere kommen aus dem memoisierten Planungskatalog.
  - G8: `reconcileTradeLogbook` rechnet die Zuordnung in einem `Task.detached`.
  - Keine Rechenregel und kein Ergebnis geändert; Planer-Info-Panel nicht betroffen.
- **Prüfung:**
  - Neue Tests: vier zum DOTLAN-Cache (`DOTLANRouteCacheTests`), ein Golden-Master des Logbuch-Abgleichs (`TradeReconciliationRuntimeTests`, Referenz `Tests/GoldenMaster/trade-reconciliation.json`). Der unveränderte Stand erfüllt diese Referenz byte-identisch.
  - Planer-Golden-Master aus A1 unverändert und byte-identisch.
  - `swift test`: 771 und 98 Tests grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 771 Tests; `git diff --check` fehlerfrei. Logs unter `/private/tmp/eve-a2/logs/`.
- **Live gemessen (Eigentümer, Xcode-Debug, derselbe Plan wie in A1):**
  - Die erste Messung lief versehentlich noch im Prozess von A1 und dient als warme Basis: 14,3 s und 8,4 s, je 4 DOTLAN-Abrufe.
  - Mit A2 nach Neustart: 30,8 s und 9,7 s, 0 DOTLAN-Abrufe (4 aus dem Speicher).
  - Der Unterschied der warmen Klicks kommt vom ESI-Zeitpunkt (59 statt 42 nachgefragte Typen), nicht von A2. Der große Hebel bleibt das gleichzeitige Laden in A3.
- **Offen:** G6, G4 und G8 sind live nicht wirksam geworden bzw. nicht beobachtet (keine Vergleichsmärkte im Plan, Cache unter der Grenze, Handel nicht geöffnet). Eigentümerentscheid zu höherer ESI-Parallelität (für A3/A5).

## 03.11.2026: A3 – Planer-Pipeline im Core und Datensitzung je Klick

- **Auftrag:** Prompt A3 aus [ANALYSE_2026-11-02.md](Documentation/ANALYSE_2026-11-02.md). Geklärt: Ablauf und Entscheidungen in den Core, Blueprint-Auflösung bleibt als Schritt in der Ansicht; Blueprint- und Formelmärkte werden vorab geladen.
- **Ergebnis:**
  - `PlannerCalculationPipeline`, `PlannerPassDecisions` und `PlannerClickDataCache` im Core (`PlannerAutomation.swift`).
  - `RuntimeState.prefetchPlannerClickData` lädt alle Daten eines Klicks gemeinsam; `manufacturingProductionTree` und `calculate` lesen sie aus der Sitzung, ohne Sitzung laden sie selbst wie bisher.
  - `calculate` gibt den Plan zurück; die Planer-Ansicht setzt nur den Endplan.
  - Rechenregeln unverändert; offengelegt: Alle Durchläufe nutzen den Marktstand vom Klickbeginn. Planer-Info-Panel geprüft, keine Änderung nötig.
  - PRODUCT.md und ARCHITECTURE.md ergänzt; neue Testdatei `PlannerCalculationPipelineTests.swift` auch im Xcode-Projekt.
- **Prüfung:**
  - 7 Pipeline-Tests und 1 Cache-Test; Golden-Master ohne Sitzung unverändert, mit Sitzung byte-identisch, in mehreren Läufen stabil.
  - `swift test`: 779 und 99 Tests grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 779 Tests; `check_planner_guide.py --self-test` bestanden; `git diff --check` fehlerfrei. Logs unter `/private/tmp/eve-a3/logs/`.
- **Live gemessen (Eigentümer, Xcode-Debug, derselbe Plan, zwei Klicks nach Neustart):** 12,8 s und 5,3 s (A2: 30,8 s und 9,7 s). 5 statt 18 Marktabzüge je Klick, nach dem ersten Laden keine ESI-Anfrage mehr.
- **Offen:** Eigentümerentscheid zu höherer ESI-Parallelität (A5). Eigentümerabnahme.

## 03.11.2026: A4 – Zeilen-Cache im Handel

- **Auftrag:** Prompt A4 aus [ANALYSE_2026-11-02.md](Documentation/ANALYSE_2026-11-02.md). Geklärt: Tooltip-Werte aller Zeiträume weiter berechnen, aber nur einmal je Datenänderung; Ladefortschritt der Regionshistorie von der Handelsansicht entkoppeln.
- **Ergebnis:**
  - Ursache des ständigen Neuzeichnens belegt: Der Historienfortschritt wurde je Typ gesetzt und im Rumpf der ganzen Handelsansicht gelesen.
  - `TradeVolumeHistoryStatus` als eigene Ansicht; `tradeVolumeHistoryLoadingRegions` ändert sich nur bei Start und Ende des Ladens.
  - `TradeRowCache` in `TradeView.swift`: eine Zeile je Item und Seitenpaar, neu berechnet nur bei geänderten Eingängen; dafür Revisionszähler für Bestandshistorie, Regionshistorie und Logbuch im `RuntimeState`. Top-20 und Item-Suche nutzen dieselben Zeilen.
  - Messpunkt `trade.render` neu; `trade.rows` zählt nur neu berechnete Zeilen. Rechenregeln und Anzeige unverändert. Planer-Quellen nicht betroffen.
  - PRODUCT.md ergänzt; neue Testdatei `TradeRowCacheTests.swift` (nur SwiftPM, wie alle App-Tests).
- **Prüfung:**
  - 5 neue Tests; Golden-Master unverändert.
  - `swift test`: 779 und 104 Tests grün (nach der letzten Änderung erneut gelaufen); `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 779 Tests; `git diff --check` fehlerfrei. Logs unter `/private/tmp/eve-a4/logs/`.
- **Live gemessen (Eigentümer, Xcode-Debug, Marktgruppe mit 3.232 Items):** Während die Historie lud (145 s), 7 Neuaufbauten und 4 Neuberechnungen; Hauptthread-Anteil der Zeilenberechnung 0,09 % statt 21 % in A1. Ohne Eingabe 144 s ganz ohne Neuaufbau. Ein Wechsel von Zeitraum oder Seite kostet eine Neuberechnung von 37–74 ms.
- **Offen:** Eigentümerabnahme der unveränderten Anzeige (Fortschrittszeile, Tooltips, Tabellen). Eigentümerentscheid zu höherer ESI-Parallelität (A5).

## 03.11.2026: A5 – Dekodierung und SQLite geprüft, zurückgestellt

- **Auftrag:** Prompt A5 aus [ANALYSE_2026-11-02.md](Documentation/ANALYSE_2026-11-02.md): G5 und G11 nur umsetzen, wenn die Messung sie als nennenswert zeigt; REAL-Genauigkeit vorher berichten.
- **Ergebnis:**
  - SDE-Abfragen laut A1/A3-Messung klein (8–18 ms je Eingabevorbereitung, 74 ms Definitionen einmal beim Start).
  - REAL-Textweg verlustfrei: alle 109.572 Kommawerte des aktiven Katalogs bitgleich zum typisierten Lesen (SQLite 3.54.0), keiner braucht mehr als 15 Stellen.
  - Dekodierung synthetisch rund 90 MB/s; geschätzt rund 1 s im Main-Hub-Scan und 0,3 s im ersten Planer-Klick, größtenteils überlappend mit dem Netz.
  - Eigentümerentscheid: A5 zurückgestellt, keine Codeänderung. Neuer Prompt A5b für die ESI-Parallelität.
  - PRODUCT.md unverändert, da sich kein Verhalten ändert.
- **Prüfung:** Zwei Prüfprogramme außerhalb des Repositorys auf einer Kopie des aktiven SDE-Katalogs (öffentliche CCP-Daten) und mit synthetischen Orderseiten. Keine Tests nötig, da kein Code geändert wurde; `git diff --check` fehlerfrei.
- **Offen:** A5b (ESI-Parallelität), Eigentümerabnahme von A4.

## 05.11.2026: A5b – ESI-Parallelität auf zwölf

- **Auftrag:** Prompt A5b aus [ANALYSE_2026-11-02.md](Documentation/ANALYSE_2026-11-02.md). CCP-Vorgaben geprüft: keine Höchstzahl gleichzeitiger Anfragen; Bucket-Limit, Fehlerlimit und Cache-Regeln gelten weiter. Eigentümerentscheide: zwölf gleichzeitige Anfragen, automatische weiter zwei, nur der Koordinator ändert sich.
- **Ergebnis:**
  - `ESIRequestCoordinator.defaultMaximumConcurrent = 12`, `defaultMaximumAutomaticConcurrent = 2`; `ESIClient` übernimmt beide als Vorgabe.
  - Der Marktdienst lädt je Marktabzug weiter höchstens sechs Typen, mehrseitige Abrufe weiter höchstens vier Seiten.
  - DECISIONS.md (04.11.2026), PRODUCT.md und ARCHITECTURE.md nennen zwölf.
- **Prüfung:**
  - 3 neue Tests in `ESIClientTests`, 8 Wiederholungen stabil; Golden-Master unverändert.
  - `swift test`: 782 und 104 Tests grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 782 Tests; `git diff --check` fehlerfrei. Logs unter `/private/tmp/eve-a5b/logs/`.
- **Live gemessen (Eigentümer, Xcode-Debug, derselbe Plan, zwei Klicks nach Neustart):** Erstes Laden im ersten Klick 5,0 s statt 14,3 s mit sechs am Vortag (8,4 s in A3); erster Klick 11,4 s statt 19,7 s. Keine 4xx, 420 oder 429 im Klick. Der warme Klick profitiert nicht. Der automatische Hub-Scan war als Kontrolle unbrauchbar, weil der Mac nach dem Build ausgelastet war.
- **Offen:** 5xx und Transportfehler stehen nicht im Messprotokoll. Rund 50 Fehlerantworten beim automatischen LP-Store-Abruf je Start (Ursache nicht belegt). Eigentümerabnahme von A4.

## 05.11.2026: A6 – Home und Coalition gleichzeitig, G9 zurückgestellt

- **Auftrag:** Prompt A6 aus [ANALYSE_2026-11-02.md](Documentation/ANALYSE_2026-11-02.md). Eigentümerentscheide: G9 zurückgestellt (nicht bitgleich wie geplant, bitgleiche Überlappung bringt geschätzt 0,4–0,7 s je Klick), G10 umgesetzt; dazu 5xx/Transportfehler im ESI-Protokoll und Korrektur eines datumsabhängigen Tests. Ersatzcharaktere beim Strukturmarkt werden Prompt A6b.
- **Ergebnis:**
  - `SecondaryHubScan` (Core, `MarketBrowserModels.swift`) startet Home- und Coalition-Analyse gleichzeitig; Abbruch beendet beide. Messphase `secondary-hubs` mit Dauer je Rolle.
  - `MeasuringESITransport` schreibt `5xx=` und `failures=` in die Zusammenfassung.
  - `hubScansRecordMarketStockPointsInTheirOwnFile` rechnet mit einem Datum relativ zu heute.
  - PRODUCT.md und DECISIONS.md (05.11.2026) ergänzt; Planer-Quellen nicht geändert.
- **Prüfung:**
  - 3 neue Tests; Golden-Master unverändert. Der datumsabhängige Test schlug auch auf dem unveränderten Stand fehl (geprüft auf einer Kopie von HEAD).
  - `swift test`: 785 und 104 Tests grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; `git diff --check` fehlerfrei. Logs unter `/private/tmp/eve-a6/logs/`.
- **Live gemessen (Eigentümer, 05.11. abends):** nicht aussagekräftig. ESI war gestört (Fehlerbudget schon vor dem Scan von 83 auf 17 ohne 4xx). Home und Coalition liefen gleichzeitig 323 s und endeten ohne Marktdaten („Nicht erlaubt“, vermutlich Folgefehler der Ersatzcharaktere); der alte Build ohne G10 brauchte am selben Abend ebenfalls Minuten.
- **Offen:** Messung in normaler ESI-Lage (bei erneutem Scheitern Reihenfolge zurück), A6b, Eigentümerabnahme.

## 07.11.2026: D1 – Oberflächenstil „New Eden HUD“, Umschalter und gemeinsame Bausteine

- **Auftrag:** Prompt D1 aus [DESIGN_HUD_2026-11-07.md](Documentation/DESIGN_HUD_2026-11-07.md). Eigentümerentscheide vor der Umsetzung: Farbschema-Auswahl bei HUD ausgegraut mit Hinweis; Baustein deckt nur die Panel-Varianten A (`Panel`, mit Schatten) und B (handgebaut, ohne Schatten) ab; `Panel` nutzt den Baustein schon in D1. Entscheidung in DECISIONS.md (07.11.2026).
- **Ergebnis:**
  - `AppInterfaceStyle` (`classic`, `hud`) in `AppLanguage.swift`, Schlüssel `app.appearance.interface-style`, Standard `classic`; Environment-Value `interfaceStyle`. `EVENexusSimpleApp` setzt bei HUD `preferredColorScheme(.dark)`, sonst das gespeicherte Farbschema.
  - Allgemeine Einstellungen, Panel „Farben“: Auswahl „Oberflächenstil“ über dem Farbschema; bei HUD ist das Farbschema gesperrt, der Hinweis nennt, dass der gespeicherte Wert wieder in „Klassisch“ gilt. Neue Texte in beiden `Localizable.strings`.
  - Neue Datei `InterfaceStyleComponents.swift` (auch im Xcode-Projekt): `nexusPanelSurface(.standard/.flat)`, `NexusPanelTitle`, `HUDDiamond`, `HUDCornerBrackets`, `HUDGridBackground`, `nexusCanvasBackground()`. `Panel` verwendet Titel und Fläche daraus. Keine Ansichtsdatei umgestellt; Rastergrund noch nirgends eingesetzt.
  - Erhobene Panel-Varianten A–F mit Fundstellen: Notiz außerhalb des Repositorys (Sitzungsnotizen D1); die Zuordnung steht in DECISIONS.md.
- **Prüfung:**
  - 10 neue Tests in `AppInterfaceStyleTests` (Schlüssel, Standard, unbekannte Werte, Wiederherstellung, Farbschema-Zuordnung, Rückkehr zum gespeicherten Farbschema, Environment, Varianten, HUD-Maße).
  - `swift test`: 785 und 104 Tests (Swift Testing) und 23 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; `git diff --check` fehlerfrei.
  - Sichtprüfung in einer isolierten Debug-App (eigener Datenordner, eigene UserDefaults-Suite, ohne Hintergrunddienste, Beenden per PID): Umschalten Klassisch → HUD → Klassisch in den Allgemeinen Einstellungen; HUD dunkel mit Eckwinkeln und Rauten an Dashboard- und Einstellungs-Panels; gesperrte Farbschema-Auswahl behält „Hell“, auch nach Klick auf „Dunkel“, und „Hell“ gilt nach der Rückkehr wieder.
  - „Klassisch“ unverändert: Pixelvergleich gegen einen Build des Arbeitsbaums ohne D1 (gleiche Fenstergröße, leere isolierte Daten). Dashboard-Detailbereich 0 abweichende Pixel; 4 Einzelpixel in Symbolen der durchscheinenden Seitenleiste (von D1 nicht berührt). Allgemeine Einstellungen bis zur neuen Zeile im Panel „Farben“ 0 abweichende Pixel.
- **Offen:** Eigentümerabnahme; Platzierung der Auswahl im Panel „Farben“ nicht ausdrücklich bestätigt; VoiceOver nicht geprüft; D2–D8.

## 07.11.2026: D2 – HUD-Rahmen: Seitenleiste in Gruppen, Rastergrund, Bereichszeile; Farbschema-Korrektur

- **Auftrag:** Prompt D2 aus [DESIGN_HUD_2026-11-07.md](Documentation/DESIGN_HUD_2026-11-07.md). Eigentümerentscheide: Seitenkopf als Bereichszeile über dem vorhandenen Titel (wie die Boards), schon in D2 in allen Ansichten; macOS-Auswahl in der Seitenleiste bleibt; den bei der Prüfung gefundenen Farbschema-Fehler sofort beheben. DECISIONS.md (07.11.2026, D2).
- **Ergebnis:**
  - `NavigationGroup` und `NavigationSection.group` (`ContentView.swift`): Übersicht, Industrie, Chancen, Markt, Assets, System. Im HUD zeigt die Seitenleiste diese Gruppen mit Titeln im Panel-Titel-Stil; „Klassisch“ zeigt unverändert „Etablierte Abläufe“. Identifier `navigation.<rawValue>`, Auswahl und Navigationswächter unverändert; neu `navigation.group.<rawValue>`.
  - Detailbereich: `nexusCanvasBackground()` statt `.background(DesignTokens.canvas)`; Bereich der Ansicht als Environment-Value `navigationGroup`.
  - Bereichszeile `.nexusPageTitle()` (6-pt-Raute, Gruppenname) an 20 Titeln: alle 19 Bereiche, Daten & Einstellungen an jeder Unterseite. Titel mit Knöpfen auf der Grundlinie (Planer, Lager, Baupläne) behalten die Ausrichtung.
  - Gemeinsamer Stil `nexusCaptionTitle()` für Panel-Titel, Gruppentitel und Bereichszeile.
  - Farbschema-Fehler (bestand schon vor D1, in D1 übersehen): Nach HUD → „Klassisch“ und nach Dunkel → System blieb die App bis zum Neustart dunkel. Das Farbschema läuft jetzt über `NSApp.appearance` (`AppAppearanceApplier`, `EVENexusSimpleApp.swift`) statt über `preferredColorScheme`. Ein erster Versuch, nur Fenster-Darstellungen zurückzusetzen, wirkte nicht.
  - Neue Texte (Gruppentitel) in beiden `Localizable.strings`; PRODUCT.md und Plan aktualisiert. `PlaceholderViews.swift` (Planer-Quelle) bekommt nur die Bereichszeile am Titel; `PlannerFlowGuide.swift` bleibt inhaltlich gleich. Für einen späteren Commit gilt „Planer-Info: geprüft, keine Änderung nötig“.
- **Prüfung:**
  - Neu: `HUDNavigationGroupTests` (5 Tests: Klassisch-Reihenfolge, Gruppenreihenfolge laut Plan, jede Ansicht genau einmal, Gruppentitel in beiden Sprachen, Environment) und ein Test zur AppKit-Zuordnung in `AppInterfaceStyleTests`.
  - `swift test`: 785 und 104 Tests (Swift Testing) und 29 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; `check_planner_guide.py --self-test` bestanden; `git diff --check` fehlerfrei.
  - Sichtprüfung in isolierten Debug-Apps (eigener Datenordner, eigene UserDefaults-Suite, ohne Hintergrunddienste, Beenden per PID): HUD mit Gruppen bis „System“, Rastergrund, Bereichszeile in Dashboard, Planer, Chancen und Einstellungen; Rückkehr zu „Klassisch“ mit flacher Liste und erhaltener Auswahl; Neustart mit gespeichertem HUD startet dunkel mit Gruppen.
  - Farbschema: 12 Wechsel gemessen (Helligkeit des Detailbereichs), alle wie erwartet, darunter HUD → Klassisch/System hell und Dunkel → System hell.
  - „Klassisch“ unverändert: Pixelvergleich unter gleichen Bedingungen ab der Titelleiste abwärts, je 8 Ansichten hell gegen D1 und 7 Ansichten dunkel gegen den Stand vor D1: 0 abweichende Pixel. Unterschiede zwischen getrennten Läufen kamen von wechselnder Bildlaufleisten-Darstellung und Übergängen in der Titelleiste, nicht vom Code.
- **Offen:** Eigentümerabnahme von D1 und D2. Die Menüleisten-Ansicht und eigenständige Hinweisfenster folgen jetzt dem App-Farbschema statt immer macOS; das ist nicht in der App geprüft. VoiceOver nicht geprüft. D3–D8.

## 07.11.2026: D3 – HUD-Übersicht: Dashboard und Nettowert

- **Auftrag:** Prompt D3 aus [DESIGN_HUD_2026-11-07.md](Documentation/DESIGN_HUD_2026-11-07.md). Boards `Main.dc.html` und `Nettowert.dc.html` mit der App verglichen; Abweichungen dem Eigentümer vorgelegt. Entscheide: Dashboard-Anordnung des Boards nicht übernehmen, Nettowert-Texte („· heute“, „ggü. gestern“) und eigener Block „EVE-Typen ohne Preis“ nicht übernehmen. DECISIONS.md (07.11.2026, D3).
- **Ergebnis:**
  - Dashboard: nutzt bereits ausschließlich `Panel` (seit D1 auf dem Baustein); kein Code geändert.
  - Nettowert: Summenkarte von handgebautem Panel (Variante B) auf `nexusPanelSurface(.flat)`, ihr Titel auf `NexusPanelTitle`. Bestandteil-Karten, Chart-Zwischentitel und Tabellenköpfe bleiben, sie sind keine Panels der Varianten A/B.
  - Raute vor Panel-Titel und Bereichszeile als Overlay (`hudDiamondPrefix`), damit Grundlinien-Ausrichtungen neben dem Titel im HUD erhalten bleiben; optisch unverändert.
  - Neuer Test `NexusPanelSurfaceRenderingTests`: rendert Baustein und handgebaute Varianten A und B sowie den Panel-Titel offscreen in Hell und Dunkel und verlangt in „Klassisch“ gleiche Bitmaps; Gegenproben für Schatten und HUD-Zusätze.
  - PRODUCT.md, Plan (D3 erledigt) gepflegt. Keine neuen sichtbaren Texte, keine Planer-Quelle geändert.
- **Prüfung:**
  - `swift test`: 785 und 104 Tests (Swift Testing) und 34 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; `git diff --check` fehlerfrei.
  - Sichtprüfung in isolierten Debug-Apps (eigener Datenordner, eigene UserDefaults-Suite, ohne Hintergrunddienste, Beenden per PID), D2- und D3-Build direkt nacheinander: „Klassisch“ in 8 Ansichten und HUD in Dashboard, Nettowert und Einstellungen ab der Titelleiste abwärts 0 abweichende Pixel.
- **Offen:** Die Nettowert-Summenkarte erscheint nur mit Charakterdaten und wurde deshalb in der App nicht gesehen; „Klassisch“ ist dafür über den Render-Test belegt, die HUD-Optik entspricht den übrigen Panels. Eigentümerabnahme von D1–D3; D4–D8.

## 07.11.2026: D4 – HUD-Planer

- **Auftrag:** Prompt D4 aus [DESIGN_HUD_2026-11-07.md](Documentation/DESIGN_HUD_2026-11-07.md). Board `Planer.dc.html` mit der App verglichen. Eigentümerentscheide: App-Aufbau bleibt; Info-Panel bekommt im HUD Eckwinkel. DECISIONS.md (07.11.2026, D4).
- **Ergebnis:**
  - `PlannerView`, `PlannerSteps`, `PlannerProfitabilityPanel`, `PlannerProductEconomicsPanel` und `PlannerAutomationViews` nutzen bereits ausschließlich `Panel` (seit D1 auf dem Baustein); keine handgebauten Panels der Varianten A/B. Kleine Karten und Unterkarten auf `elevated` bleiben.
  - Neuer Modifier `hudCornerBrackets()` (`InterfaceStyleComponents.swift`) für Sonderformen; die Panel-Fläche nutzt ihn ebenfalls. Eingesetzt am Info-Panel (`PlannerFlowGuideView.swift`).
  - `PlannerFlowGuide.swift` inhaltlich unverändert, nur Optik geändert. Für einen späteren Commit gilt „Planer-Info: geprüft, keine Änderung nötig“ (wegen `PlaceholderViews.swift` aus D2).
  - PRODUCT.md und Plan (D4 erledigt) gepflegt; keine neuen sichtbaren Texte.
- **Prüfung:**
  - Neuer Render-Test: Eckwinkel an einer Info-Panel-Form ändern „Klassisch“ in Hell und Dunkel nicht, im HUD schon.
  - `swift test`: 785 und 104 Tests (Swift Testing, Golden-Master „Planner golden master“ grün) und 35 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; `check_planner_guide.py --self-test` bestanden; `git diff --check` fehlerfrei.
  - Sichtprüfung in isolierten Debug-Apps (eigener Datenordner, eigene UserDefaults-Suite, ohne Hintergrunddienste, Beenden per PID), D3- gegen D4-Build: Planer und geöffnetes Info-Panel in „Klassisch“ 0 abweichende Pixel; im HUD Planer 0, Info-Panel nur an den beiden Eckwinkeln abweichend (311 Pixel).
- **Offen:** Planer-Schritte mit Daten (ohne SDE im isolierten Datenordner nur Schritt 1 mit Hinweisen sichtbar) nicht im HUD gesehen; sie bestehen aus `Panel` und Unterkarten wie geprüft. Eigentümerabnahme von D1–D4; D5–D8.

## 07.11.2026: D5 – HUD-Industrie und Chancen

- **Auftrag:** Prompt D5 aus [DESIGN_HUD_2026-11-07.md](Documentation/DESIGN_HUD_2026-11-07.md). Boards `Reaktionen.dc.html`, `Bauplaene.dc.html`, `Produktion.dc.html` und `Chancen.dc.html` mit der App verglichen. Eigentümerentscheide: App-Anordnung und App-Texte bleiben; Hub-Chancen-Flächen bekommen im HUD Eckwinkel; Bauplanliste bleibt ohne Panel; akzentgefüllter Tabellenkopf der Produktionsübersicht bleibt. DECISIONS.md (07.11.2026, D5).
- **Ergebnis:**
  - Reaktionen (`PlaceholderViews.swift`): Kennzahlkarten von handgebauter Variante B auf `nexusPanelSurface(.flat)`. Alle übrigen Panels nutzten bereits `Panel`; Ergebniszeilen (Unterkarten auf `elevated`) bleiben wie im Board ohne Eckwinkel.
  - Baupläne (`BlueprintsView.swift`): nutzten bereits nur `Panel`; keine Codeänderung.
  - Produktionsübersicht (`ProductionBookViews.swift`): Tabellenrahmen (Variante B) auf `nexusPanelSurface(.flat)`; Kennzahlen nutzten bereits `Panel`.
  - Hub-Chancen (`MarketBrowserView.swift`, `ManufacturingOpportunitiesView` für Main, Home und Coalition Hub): Filterdeck und Analysegrundlage mit `hudCornerBrackets(cornerRadius: DesignTokens.badgeRadius)`, die drei Rechner-Zustände (leer, in Vorbereitung, mit Kandidaten) mit `hudCornerBrackets(cornerRadius: 2)`. Form, Radius und Kopfleiste bleiben.
  - `PlannerFlowGuide.swift` nicht betroffen; für einen späteren Commit gilt weiter „Planer-Info: geprüft, keine Änderung nötig“ (wegen `PlaceholderViews.swift`). Keine neuen sichtbaren Texte.
  - PRODUCT.md und Plan (D5 erledigt) gepflegt.
- **Prüfung:**
  - Neuer Render-Test: Eckwinkel an Karten mit Radius 6 (Rahmen unter dem Clip) und an der Rechner-Fläche mit Radius 2 ändern „Klassisch“ in Hell und Dunkel nicht, im HUD schon. Kennzahlkarten und Tabellenrahmen entsprechen exakt der vom bestehenden Test abgesicherten Variante B.
  - `swift test`: 785 und 104 Tests (Swift Testing, Golden-Master „Planner golden master“ grün) und 36 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; `check_planner_guide.py --self-test` bestanden; `git diff --check` fehlerfrei.
  - Sichtprüfung in isolierten Debug-Apps (eigener Datenordner, eigene UserDefaults-Suite, ohne Hintergrunddienste, Beenden per PID), D4- gegen D5-Build, je sechs Ansichten (Reaktionen, Baupläne, Produktionsübersicht, Main-, Home-, Coalition-Hub-Chancen): „Klassisch“ überall 0 abweichende Pixel. HUD: Reaktionen, Baupläne, Home- und Coalition-Hub 0; Produktionsübersicht 292 und Main Hub 468 Pixel, nur an den Eckwinkeln.
- **Offen:**
  - Im isolierten Datenordner fehlen SDE, Charaktere und Scan: Reaktions-Kennzahlkarten, Bauplan-Detailpanels, Analysegrundlage der Hub-Chancen und Home-/Coalition-Hub mit konfiguriertem Hub (dort nur „Kein Home Hub konfiguriert“) wurden nicht in der App gesehen. Sie nutzen dieselben, per Render-Test abgesicherten Formen bzw. dieselbe Ansicht wie der Main Hub.
  - Beobachtung für D8: Am Tabellenrahmen der Produktionsübersicht fällt der Eckwinkel oben links mit dem akzentgefüllten Tabellenkopf zusammen; sichtbar ist im HUD nur der Eckwinkel unten rechts.
  - Eigentümerabnahme von D1–D5; D6–D8.

## 07.11.2026: D6 – HUD-Markt I

- **Auftrag:** Prompt D6 aus [DESIGN_HUD_2026-11-07.md](Documentation/DESIGN_HUD_2026-11-07.md). Boards `Handel.dc.html`, `Logbuch.dc.html`, `Marktbestand.dc.html` und `Lagerverkauf.dc.html` mit der App verglichen. Eigentümerentscheide: App-Anordnung und App-Texte bleiben; Handelskacheln bekommen im HUD Eckwinkel; Marktbestand bleibt ohne Panels. DECISIONS.md (07.11.2026, D6).
- **Ergebnis:**
  - Handel (`TradeView.swift`): Die gemeinsame Kachelform `tileFrame` (Artikelsuche, Top-Kachel, Marktgruppen-Kacheln) bekommt `hudCornerBrackets(cornerRadius: 10)`; Fläche, Verlaufsbalken und Titel bleiben. „Route und Grundlage“ und „Marktgruppe und Item“ nutzten bereits `Panel`.
  - Handelslogbuch (`TradeLogbookView.swift`) und Lagerverkauf-Abgleich (`StockSaleComparisonView.swift`) nutzten bereits ausschließlich `Panel`; keine Codeänderung. Der Logbuch-Editor bleibt ein natives Formular-Sheet.
  - Marktbestand (`MarketStockView.swift`, `MarketStockItemDetailView.swift`): bleibt ohne Panels; keine Codeänderung. Sortierbare Tabellenköpfe und der Zeilen-Cache aus A4 sind unberührt.
  - Keine Planer-Quelle betroffen; keine neuen sichtbaren Texte. PRODUCT.md und Plan (D6 erledigt) gepflegt.
- **Prüfung:**
  - Neuer Render-Test: Eckwinkel an einer Kachelform ohne Rahmen mit Verlaufsbalken ändern „Klassisch“ in Hell und Dunkel nicht, im HUD schon.
  - `swift test`: 785 und 104 Tests (Swift Testing, Golden-Master „Planner golden master“ grün) und 37 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; `git diff --check` fehlerfrei.
  - Sichtprüfung in isolierten Debug-Apps (eigener Datenordner, eigene UserDefaults-Suite, ohne Hintergrunddienste, Beenden per PID), D5- gegen D6-Build: Handel, Handelslogbuch, Marktbestand und Lagerverkauf-Abgleich in „Klassisch“ und im HUD je 0 abweichende Pixel.
  - Ohne SDE zeigt der Handel keine Kacheln („Kein SDE-Katalog“). Die Kachelform wurde deshalb zusätzlich offscreen mit dem echten Modifier gerendert (temporärer Test, danach entfernt): HUD mit Eckwinkeln, oben links teils auf dem Verlaufsbalken; „Klassisch“ ohne Winkel.
- **Offen:**
  - Handelskacheln, Marktbestand-Tabelle mit Daten und das Item-Verlauf-Sheet wurden mangels SDE und Bestandspunkten im isolierten Datenordner nicht in der App gesehen.
  - Eigentümerabnahme von D1–D6; D7–D8.

## 07.11.2026: D7 – HUD-Markt II und Assets

- **Auftrag:** Prompt D7 aus [DESIGN_HUD_2026-11-07.md](Documentation/DESIGN_HUD_2026-11-07.md). Boards `Vertraege.dc.html`, `Moonkauf.dc.html`, `Mineralkauf.dc.html`, `Gegenstaende.dc.html` und `Lager.dc.html` mit der App verglichen. Eigentümerentscheide: App-Anordnung und App-Texte bleiben; Karten in Listen ohne Eckwinkel; Sync-Panel mit Raute; PNG-Export in beiden Stilen gleich. DECISIONS.md (07.11.2026, D7).
- **Ergebnis:**
  - Öffentliche Verträge (`PublicContractsView.swift`): `DisclosurePanel` („ESI-sichere Synchronisierung“) von handgebauter Variante B auf `nexusPanelSurface(.flat)` und `NexusPanelTitle`. Ergebniskarten und Erstimport-Warnkarte unverändert.
  - Moon-/Mineralien-Kaufanalyse (`MoonMaterialPurchaseAnalysisView.swift`): Panels nutzten bereits `Panel`; Vergleichstabelle bleibt. Das PNG-Rendering liegt jetzt in `MaterialPurchaseImageExportRenderer` (unverändert: eigene Exportansicht, `.dark`, doppelte Auflösung) und setzt ausdrücklich den Stil „Klassisch“. Sichern-Dialog und Meldungen bleiben.
  - Alle Gegenstände und Lager (`AssetsWarehouseView.swift`): Panels nutzten bereits `Panel`; Standortkarten unverändert. Keine Codeänderung.
  - Keine Planer-Quelle betroffen; keine neuen sichtbaren Texte. PRODUCT.md und Plan (D7 erledigt) gepflegt.
- **Prüfung:**
  - Neuer Test `MaterialPurchaseImageExportTests`: Der Export für Moon-Materialien und Mineralien ist bei hellem und dunklem App-Erscheinungsbild (Klassisch hell bzw. Klassisch dunkel/HUD) gleich groß, weicht höchstens um eine Farbstufe an Textkanten ab (Toleranz 2) und zeigt im Rand die dunkle Hintergrundfarbe. Exakte Byte-Gleichheit gilt nicht: In der vollen Suite wichen 1.384 Pixel um genau eine Stufe ab (Kantenglättung nach vorherigem Rendering im Prozess), einzeln 0.
  - `swift test`: 785 und 104 Tests (Swift Testing, Golden-Master „Planner golden master“ grün) und 38 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; `git diff --check` fehlerfrei.
  - Sichtprüfung in isolierten Debug-Apps (eigener Datenordner, eigene UserDefaults-Suite, ohne Hintergrunddienste, Beenden per PID), D6- gegen D7-Build: Öffentliche Verträge, Moon- und Mineralien-Kaufanalyse, Alle Gegenstände und Lager in „Klassisch“ je 0 abweichende Pixel; im HUD 0 außer dem Sync-Panel der Verträge (Eckwinkel und Raute, 4.860 Pixel).
  - Beispiel-Exporte der Mineralien-Kaufanalyse bei hellem und dunklem App-Erscheinungsbild über einen temporären Test (danach entfernt): beide dunkel im Klassisch-Aussehen.
- **Offen:**
  - Kaufanalysen mit Marktdaten, Ergebniskarten der Verträge und Standortkarten wurden mangels Daten im isolierten Datenordner nicht in der App gesehen; der Export aus der laufenden App (Sichern-Dialog) wurde nicht ausgelöst.
  - Eigentümerabnahme von D1–D7; D8.

## 07.11.2026: D8 – HUD-Abschluss: Daten & Einstellungen, Gesamtdurchsicht, Abnahme-Checkliste

- **Auftrag:** Prompt D8 aus [DESIGN_HUD_2026-11-07.md](Documentation/DESIGN_HUD_2026-11-07.md). Eigentümerentscheide: In Daten & Einstellungen nichts weiter ändern; „Klassisch“ bleibt Standard für neue Installationen. DECISIONS.md (07.11.2026, D8).
- **Ergebnis:**
  - Daten & Einstellungen (Allgemein, SDE, ESI, Industrie-Einstellungen, Logistik, Markteinstellungen) nutzten bereits ausschließlich `Panel`. Navigationsleiste, Unterkarten und kleine Karten bleiben. Keine Codeänderung in D8.
  - Suche nach verbliebenen handgebauten Flächen (`DesignTokens.panel` ohne Baustein): Liste mit Einordnung im Plan, Abschnitt 7. Auffällig: `MarketBrowserView` ist nirgends mehr eingebunden.
  - Abnahme-Checkliste für den Eigentümer im Plan, Abschnitt 7; optionaler Prompt D9 nur für Befunde aus der Abnahme. PRODUCT.md, Plan (D8 erledigt) und DECISIONS.md gepflegt.
- **Prüfung:**
  - `swift test`: 785 und 104 Tests (Swift Testing, Golden-Master „Planner golden master“ grün) und 38 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; `git diff --check` fehlerfrei.
  - Gesamtdurchsicht in isolierten Debug-Apps (eigener Datenordner, eigene UserDefaults-Suite, ohne Hintergrunddienste, Beenden per PID): 18 Ansichten und 6 Einstellungsseiten je Stil, „Klassisch“ hell und „New Eden HUD“, 48 Bilder und Übersichtsbögen im Notizordner (`D8_gesamtdurchsicht`). Die Einstellungsseiten ließen sich per Mausklick auf die Segmente nicht umschalten und wurden per Accessibility-Aktion aufgenommen.
- **Offen:**
  - Eigentümerabnahme D1–D8 mit echten Daten nach Abschnitt 7 des Plans.
  - Altbestand außerhalb der Gestaltung: Seitenkopf der Baupläne ohne Daten steht mittig; `MarketBrowserView` ist unbenutzt.

## 07.11.2026: Market Browser vollständig entfernt

- **Auftrag:** Nutzungsprüfung von `MarketBrowserView` (Hinweis aus D8 und A7 der [App-Analyse](Documentation/ANALYSE_2026-11-02.md)), danach Entfernung nach Eigentümerentscheid „Stufe A und B“. DECISIONS.md (07.11.2026, Market Browser).
- **Befund:** `MarketBrowserView` war seit `4020a14` (26.09.2026) nirgends eingebunden: kein Aufruf, kein Preview, kein Test, nur die Datei im Xcode-Projekt (die Datei bleibt wegen `ManufacturingOpportunitiesView`).
- **Ergebnis:**
  - App: Ansicht (`MarketBrowserView.swift`, rund 880 Zeilen), `MarketOrderSortColumn`, in `RuntimeState.swift` Browser-Zustand, `refreshMarketBrowser`, Strukturnamen-Auflösung und `searchMarketTypes` sowie 47 nur dort genutzte Übersetzungsschlüssel je Sprache entfernt.
  - Core: `MarketBrowserService.swift` gelöscht (Projektverweise entfernt); in `MarketBrowserModels.swift` `MarketBrowserOrder`, `MarketBrowserRegionFailure`, `MarketBrowserSummary` (Regel `eve-tycoon-five-percent-2026-08-01`), `MarketBrowserSnapshot` und `MarketBrowserFilter` entfernt. Vier Tests und die Testhilfe dazu entfernt.
  - Reste auf Eigentümerwunsch: `MarketSecurityBand` ist nur noch eine Hülle für `eveDisplayStatus` (`resolved` und die Fälle entfernt); der Test-Fixture `MarketBrowserFixtureTransport` beantwortet nur noch `/markets/10000001/orders` (Regionen-, Namens-, Systemrouten und Fehlerregion entfernt).
  - Bleibt: `MarketSecurityBand.eveDisplayStatus` (Profile) mit Rundungstest; `ManufacturingOpportunitiesView` unverändert; uncommittete HUD-Änderungen in denselben Dateien erhalten.
  - PRODUCT.md, ARCHITECTURE.md, ACCEPTANCE.md und HANDOFFS.md auf den aktuellen Stand gebracht. Keine Planer-Quelle betroffen.
- **Prüfung:**
  - Nach Stufe A/B und erneut nach Entfernen der Reste: `swift test` (isolierter Build-Ordner): 781 und 104 Tests (Swift Testing, Golden-Master „Planner golden master“ grün) und 38 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip).
  - Natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 781 Tests; keine neue Warnung. `plutil -lint` für beide `Localizable.strings` und `project.pbxproj` OK; `git diff --check` fehlerfrei.
- **Offen:**
  - Die Fundstellen „nicht eingebunden“ in `DESIGN_HUD_2026-11-07.md` und der Punkt in A7 der App-Analyse sind nicht nachgetragen.

## 07.11.2026: Öffentliche Verträge – Fenster leer bis auf den Leerzustand

- **Fehler (Eigentümer-Screenshot):** Nach Klick auf „Öffentliche Verträge“ waren Seitenleiste, Titel und Filter verschwunden; sichtbar blieb nur „Lokalen Vertragsindex durchsuchen“ unten links.
- **Befund:** Die App hing nicht (Hauptthread im Leerlauf). Laut Accessibility-Baum der laufenden Debug-App war die Split-Ansicht 6.055 pt hoch bei 1.077 pt Fensterhöhe; Kopf, Filter und Seitenleiste lagen oberhalb des Fensters. Ursache war der rote Hinweis „Wichtig: Der Erstimport …“ mit `.fixedSize(horizontal: false, vertical: true)`. SwiftUI misst die Seite für die Mindestgröße des Fensters auch bei Breite 0; der fixierte Text brach dann nach jedem Zeichen um und meldete 5.384 pt. Der Hinweis erscheint, solange der Erstimport läuft oder Vertragsdetails ausstehen (hier 5.422), deshalb trat der Fehler nur zeitweise auf. Nicht vom HUD-Umbau verursacht; betrifft beide Oberflächenstile.
- **Änderung:** Hinweis als eigene Ansicht `PublicContractFirstImportNotice` (`PublicContractsView.swift`) ohne vertikales `fixedSize`, mit Layout-Vorrang vor Leerzustand und Ergebnissen; Identifier `public-contracts.first-import-notice`. Text, Farbe und Rechenregeln unverändert. Gleiches Muster wie die frühere Korrektur der Vertrags-Statuskarte in der Seitenleiste.
- **Prüfung:**
  - Neuer Test `publicContractImportNoticeDoesNotInflateWindowHeight` (`RuntimeFeatureStateTests`): Mindesthöhe unter 240 pt, volle Umbruchhöhe bei 600, 1.000 und 1.500 pt Breite. Gegenprobe: mit dem alten `fixedSize` schlägt der Test fehl.
  - Nachbau des Seitenstapels (Skript außerhalb des Repositorys): Hinweishöhe mit und ohne `fixedSize` gleich (144, 96, 64 pt bei 500, 900, 1.580 pt Breite), also kein Abschneiden bei verfügbarem Platz.
  - `swift test`: 781 und 105 Tests (Swift Testing) und 38 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 781 Tests; `git diff --check` fehlerfrei. Lauf auf dem Arbeitsbaum mit den uncommitteten HUD-Änderungen.
- **Offen:** Sichtprüfung mit sichtbarem Hinweis in der App: In der isolierten Instanz ohne Hintergrunddienste bleibt der Vertragsspeicher deaktiviert und der Hinweis erscheint nicht; die Seite selbst wurde dort im HUD-Stil korrekt dargestellt. Prüfung in der Eigentümer-App nach Neustart aus Xcode und Eigentümerabnahme offen. Nicht geändert: Der Hinweis nennt den „Erstimport“, erscheint aber auch bei ausstehenden Details nach späteren Aktualisierungen.

## 07.11.2026: Item-Verlauf – engere Werteachse und Mouse-over je Hub

- **Auftrag (Eigentümer-Screenshot, Gila):** Im Bestandsverlauf lagen die Preise auf einer Achse von 0 bis 400 Mio. eng beieinander. Skalierung so wählen, dass der Preis klar erkennbar ist, und beim Überfahren eines Punkts den Wert zum Messzeitpunkt für alle gewählten Hubs zeigen. Eigentümerentscheide: Zoom für alle drei Kennzahlen; Zeitachse bleibt 30 Tage; Tooltip mit dem nächsten Punkt je Hub (höchstens 3 Stunden, Tageswerte am selben UTC-Tag).
- **Ergebnis:**
  - Core (`MarketStockHistory.swift`): `MarketStockChartScale.valueDomain` (Bereich der Werte plus 8 % Rand, runde Grenzen, nie unter 0 ohne negative Werte) und `MarketStockChartHover` (`anchor`, `sample`, Toleranz 3 Stunden, gleicher Abstand → früherer Punkt).
  - App (`MarketStockItemDetailView.swift`): `chartYScale` mit diesem Bereich; Hover-Overlay rastet bis 36 pt am nächsten Punkt ein, gestrichelte Linie, vergrößerte Treffer, Tooltip mit Zeit (UTC), Hubfarbe, Wert und abweichender Messzeit, sonst „kein Punkt“. Hinweistext unter dem Graphen; drei neue Texte in beiden `Localizable.strings`. Neue Schriftaufrufe nutzen `appFont` wie der parallele HUD-Umbau.
  - PRODUCT.md (Item-Verlauf) ergänzt. Keine Planer-Quelle betroffen; Daten und Rechenregeln unverändert.
- **Prüfung:**
  - 2 neue Tests in der Suite „Market stock chart scale and hover“ (`MarketStockHistoryTests.swift`): Bereich für Preise (225–290 Mio. → 200–300 Mio.), Mengen, konstante Reihe, 0 und leere Werte; Einrasten, Gleichstand, Toleranz genau 3 Stunden, 4 Stunden ohne Punkt, Tageswerte nur am selben UTC-Tag.
  - `swift test` (isolierter Build-Ordner): 783 und 105 Tests (Swift Testing) und 45 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 783 Tests; keine neue Warnung. `plutil -lint` für beide `Localizable.strings` OK; `git diff --check` fehlerfrei. Lauf auf dem Arbeitsbaum mit den uncommitteten HUD-Änderungen paralleler Sitzungen. Logs unter `/private/tmp/eve-nexus-claude-chart/logs/`.
- **Offen:** Sichtprüfung des Mouse-overs mit echten Bestandsdaten (eine isolierte App ohne Nutzerdaten hat keine Bestandspunkte); Tooltip-Lage am linken und rechten Rand, Darstellung im HUD-Stil und VoiceOver nicht in der App geprüft; Eigentümerabnahme.

## 07.11.2026: Schriftgröße wirkt jetzt in der ganzen App

- **Fehler (Eigentümer-Screenshot, Allgemeine Einstellungen):** Die Auswahl Kompakt bis Barrierefreiheit änderte keine Schriftgröße.
- **Befund:** Die App setzte nur `\.dynamicTypeSize`. macOS wendet das nicht auf SwiftUI-Textstile an; gemessen auf macOS 27.2 rendert `.body` bzw. `.caption` in allen fünf Stufen gleich breit (177 bzw. 141 pt). Zusätzlich übernehmen umrandete Buttons, Segment- und Menüauswahl keine `.font`, sondern nur die Control-Größe; `ContentUnavailableView` und die Seitenleistenzeilen ignorieren die Umgebungsschrift und folgen nur einer Schrift direkt am Inhalt.
- **Änderung (`AppLanguage.swift`):**
  - `AppFont` spiegelt die Textstile und Modifikatoren der App; `.appFont(_:)` skaliert sie mit `AppTextSize.scale` (0,9 / 1 / 1,15 / 1,3 / 1,5). Bei „Standard“ entsteht genau der bisherige SwiftUI-Textstil. Grundgrößen und Gewichte der macOS-Textstile (headline fett, caption2 medium) sind hinterlegt und per Test gegen `NSFont` abgesichert.
  - `.appTextSize(_:)` an der Fensterwurzel ersetzt `dynamicTypeSize`: Umgebungswert, skalierte Grundschrift und Control-Größe (klein / groß / extragroß) nur abseits von „Standard“.
  - `AppUnavailableView` ersetzt `ContentUnavailableView` (25 Stellen) mit den gemessenen Systemschriften (Titel `title3` fett, Beschreibung `title3`); `appFontKeepingSystemDefault` für die Seitenleistenzeilen lässt bei „Standard“ die macOS-Seitenleistengröße unangetastet.
  - Mechanisch umgestellt: rund 1.000 Schriftaufrufe in 27 App-Dateien (`.font(.…)` → `.appFont(.…)`, `font: Font` → `font: AppFont`); vorhandene uncommittete HUD- und Item-Verlauf-Änderungen paralleler Sitzungen erhalten. Der dort vermerkte `appFont`-Einsatz stammt aus diesem Auftrag, nicht aus dem HUD-Umbau.
  - PRODUCT.md (Schriftgröße) ergänzt; Texte und Rechenregeln unverändert. Betroffene Planer-Quellen (`PlaceholderViews.swift`, `PlannerAutomationViews.swift`) ändern nur Schriftaufrufe: Planer-Info geprüft, keine Änderung nötig.
- **Prüfung:**
  - Neu `AppTextSizeTests` (11 Fälle): Standard ergibt dieselben `Font`-Werte; skalierte Form bei Faktor 1 so breit wie der macOS-Textstil; jede Stufe rendert breiter; Standard lässt Schrift und Control-Größe unberührt; Leerzustand bei Standard pixelgleich zu `ContentUnavailableView` (mit und ohne Beschreibung, mit Aktionen) und wachsend; Quelltextwächter gegen feste Textstile, `.system(size:)`, `Font`-Parameter und `ContentUnavailableView`.
  - `swift test` (isolierter Build-Ordner): 783 und 105 Tests (Swift Testing) und 49 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 783 Tests; keine neue Warnung; `git diff --check` fehlerfrei. Logs unter `/private/tmp/eve-appfont/`.
  - Isolierte App ohne Nutzerdaten (eigene Defaults-Suite, Hintergrunddienste aus, Steuerung nur per PID), HUD-Stil: Dashboard bei Standard und Barrierefreiheit, Allgemeine Einstellungen bei Barrierefreiheit. Standard nach allen Änderungen pixelgleich zum Zwischenstand bis auf den Hover-Zustand des Seitenleisten-Umschalters.
- **Offen:** Ansichten mit Daten (Tabellenzeilenhöhen, Planer, Handel) bei großen Stufen, Klassisch-Stil, Englisch und Kompakt nicht in der App geprüft; Fenstertitel, Menüs, Tooltips, Spaltenköpfe nativer Tabellen und `ContentUnavailableView.search` (Bauplansuche) skalieren nicht. Bei Barrierefreiheit lässt der Statusbereich der Seitenleiste wenig Platz für die Navigation. Eigentümerabnahme.

## 07.11.2026: Planer ohne Umschalter Einzel-/Sammelproduktion

- **Auftrag (Eigentümer-Screenshot, Schritt 2):** Die Unterscheidung in Einzel- und Sammelproduktion wirkt sinnlos, weil Ablauf und Rechnung gleich sind. Befund bestätigt, Entfernen freigegeben ([DECISIONS](Documentation/Consolidation/DECISIONS.md), 07.11.2026).
- **Befund:** `PlannerProductionMode` sperrte nur „Weiter“ in Schritt 2, wenn bei Einzelproduktion mehrere Produkte eingegeben waren. Die Rechnung erhielt nur den Eingabetext; Tabelle je Produkt, Entfernen und Lagerhinweis in Schritt 4 bis 8 richten sich nach der Zahl der Produkte im Plan.
- **Ergebnis:**
  - Core: Enum `PlannerProductionMode` und sein Test `singleProductionAllowsOneProductOnSeveralLines` entfernt.
  - App: Umschalter, Hinweis und „Zur Sammelproduktion wechseln“ in Schritt 2 entfernt (`PlaceholderViews.swift`, `PlannerSteps.swift`); Schritt 3 braucht nur noch eine gültige Eingabe ohne unbekannte Produkte. Der UserDefaults-Schlüssel `planner.production-mode` wird nicht mehr gelesen, aber nicht gelöscht.
  - Info-Panel (`PlannerFlowGuide.swift`): Produktliste „Ein oder mehrere Produkte …“, „Trotzdem produzieren“ „Bei mehreren Produkten …“. Beide `Localizable.strings`: zwei Texte angepasst, vier Schlüssel entfernt.
  - PRODUCT.md (Schritt 2, Zurücksetzen, Erreichbarkeit, „Mehrere Produkte“, Trotzdem produzieren) und ACCEPTANCE.md (Planer in Schritten) angepasst. Rechenregeln unverändert.
- **Prüfung:**
  - `swift test` (isolierter Build-Ordner): 782 und 105 Tests (Swift Testing) und 49 XCTest-Fälle grün, darunter `PlannerGoldenMasterTests` mit unveränderten Referenzen (`collectiveProductionOfTwoProducts`); `EVEStaticDataKit` 13 Tests; natives `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 782 Tests; keine Warnung in den geänderten Dateien. `plutil -lint` beider `Localizable.strings` OK, `check_planner_guide.py --self-test` OK, `git diff --check` fehlerfrei. Lauf auf dem Arbeitsbaum mit uncommitteten Änderungen paralleler Sitzungen.
  - Isolierte App ohne Nutzerdaten (eigene Defaults-Suite, Hintergrunddienste aus, Steuerung nur per PID): Schritt 2 ohne Umschalter; `Ark` und `Rhea` ergeben „2 gültige Produkte“, Weiter und Schritt 3 frei; Info-Panel zeigt beide neuen Texte.
  - Commit-Stand (HEAD plus nur diese Änderung, als eigener Export) mit `swift test`: 781 Tests grün, darunter `collectiveProductionOfTwoProducts`; von 105 Tests schlägt `hubScansRecordMarketStockPointsInTheirOwnFile` fehl, ebenso auf reinem HEAD. Ursache: Der Test nutzt ein festes Datum, das die 7-Tage-Aufbewahrung der Einzelpunkte seit heute überschreitet. Die uncommittete Testkorrektur einer parallelen Sitzung (`RuntimeFeatureStateTests.swift`, relatives Datum) behebt das, im vollen Arbeitsbaum ist der Test grün. Nicht Teil dieses Commits.
- **Offen:** Berechnung mit mehreren Produkten in der Eigentümer-App (ohne SDE und Marktdaten nicht isoliert prüfbar); Eigentümerabnahme. Nicht Teil des Auftrags: Die Meldungen der Eingabeprüfung (`ProductionInputParser`, z. B. „Enter at least one production job.“) sind nicht übersetzt und erscheinen auch in der deutschen Oberfläche englisch.

## 07.11.2026: Planer – Eingabefehler in Schritt 2 übersetzt

- **Fehler (Befund der vorigen Sitzung):** Das Panel „Eingabefehler“ zeigte in der deutschen Oberfläche „Zeile 1: Enter at least one production job.“ Die zwölf Meldungen von `ProductionInputParser` gingen unübersetzt in `"Line %lld: %@"`; keine hatte einen Eintrag in den `Localizable.strings`. Fünf Meldungen bauten Grenzwerte per `.formatted()` in der Systemsprache ein und taugten deshalb nicht als Schlüssel.
- **Änderung:**
  - Core (`ProductionInputParser.swift`): neues `ProductionInputErrorReason` (`CaseIterable`) mit je einem englischen Formatschlüssel und den Grenzwerten als Argument (`%@`). `ProductionInputError` speichert `reason`; `message` liefert den englischen Satz weiter (Zahlen englisch gruppiert, etwa „Want must not exceed 1,000,000,000.“). Prüfregeln und Grenzen unverändert. `ProductionInputError` wird nirgends gespeichert, die geänderte Codable-Form betrifft keine Daten.
  - App (`PlaceholderViews.swift`): `ProductionInputErrorReason.localizedUI` übersetzt über `AppLanguage.localized` und gruppiert die Grenzwerte in der App-Sprache; das Panel nutzt es statt `message`.
  - Beide `Localizable.strings`: zwölf Einträge, deutsch mit den Begriffen der Eingabezeile („Produkt Bedarf ME TE“, Bauplankosten).
  - PRODUCT.md (Planer, Absatz „Eingabefehler“) ergänzt. Info-Panel geprüft: Es beschreibt das Eingabeformat, das gleich bleibt; Planer-Info: geprüft, keine Änderung nötig.
- **Prüfung:**
  - Neu `ProductionInputParserTests.reportsTheReasonOfEachRejectedInput` (jeder Grund hat eine Eingabe, die genau ihn auslöst; ein neuer Grund erzwingt per `switch` eine Beispieleingabe) und `keepsTheEnglishMessageWithItsLimit`; neu `ProductionInputErrorLocalizationTests` (jeder Grund hat einen deutschen und englischen Eintrag mit passender Platzhalterzahl, Deutsch weicht vom Englischen ab, deutsche Gruppierung, Panelzeile „Zeile 1: Gib mindestens einen Produktionsauftrag ein.“).
  - `swift test` (isolierter Build-Ordner): 784 und 108 Tests (Swift Testing) und 49 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 784 Tests. `plutil -lint` beider `Localizable.strings` OK, `check_planner_guide.py --self-test` OK, `git diff --check` fehlerfrei. Lauf auf dem Arbeitsbaum mit uncommitteten Änderungen paralleler Sitzungen; Logs unter `/private/tmp/eve-parser-l10n/`.
  - Isolierte App ohne Nutzerdaten (eigene Defaults-Suite auf Deutsch, Hintergrunddienste aus, Steuerung nur per PID): Schritt 2 zeigt bei leerer Eingabe „Zeile 1: Gib mindestens einen Produktionsauftrag ein.“ und für neun fehlerhafte Zeilen neun deutsche Meldungen, Grenzen als `1.000.000.000` und `1.000.000.000.000.000.000`.
- **Offen:** Die Meldungen „Eingabe zu groß“ (über 1 MiB) und „zu viele Aufträge“ (über 1.000 Zeilen) nur per Test, nicht in der App geprüft; englische Oberfläche nicht in der App geprüft; Eigentümerabnahme. `IndustryPlannerError.invalidInput` fügt weiter die englischen `message`-Texte ein; die App erreicht diesen Fehler nicht, weil sie nur gültige Eingaben rechnet.

## 07.11.2026: DB1 – Dashboard nach Board „Main.dc.html“, Grundgerüst

- **Auftrag:** Das Dashboard-Board aus dem Claude-Design-Canvas wird die grundlegende Darstellung des Dashboards, alle Funktionen bleiben, fehlende Board-Funktionen kommen hinzu. Auf Wunsch des Eigentümers als Prompt-Reihe DB1–DB7 ([Plan](Documentation/DASHBOARD_BOARD_2026-11-07.md)); Entscheidungen in [DECISIONS](Documentation/Consolidation/DECISIONS.md) („Dashboard nach Board“, ersetzt D3 Nr. 1). Diese Sitzung: Plan und DB1.
- **Ergebnis (DB1, beide Stile):**
  - `DashboardView` (`ContentView.swift`) ohne Abschnittsüberschriften, Untertitel aus dem Board. Über dem Raster bleibt bis DB4 die Industriekapazität. Raster mit zwei gleich breiten Spalten (`dashboardRow`, Mindestbreite je 360 pt): Jobs | Wallets, Nettowert-Verlauf (bis DB2 volle Breite), Top 5 nach Materialwert | negative Reaktionen, Mineralpreise (volle Breite), Moon- | Mineralien-Kauf.
  - `DashboardCardLayout.equalizesHeights`: Panels nebeneinander teilen die Zeilenhöhe; gestapelt behält jedes seine Höhe.
  - Neu `DashboardReadyAndUpcomingJobs`: ein Panel „Industriejobs · bereit und bevorstehend“ statt zwei; erst bereite Jobs, dann laufende mit Ende in 48 Stunden, je nach Endzeit, Jobidentität als letzter Schlüssel. Zeile mit Aktivitätskachel, rechts „Bereit“ (grün) oder Restzeit. Leer: beide bisherigen Leertexte.
  - `DashboardPreviewList.showsSeparators` (Trennlinien wie im Board) für Jobliste und negative Reaktionen; Moon-/Mineralien-Listen unverändert.
  - Wallets nach Board: Kacheln „Summe verfügbar“, „Charaktere“ (einbezogen / gesamt, Bedienhilfe mit dem bisherigen Satz) und „Quellzustand“. Aufklappbereich, Aktualisieren-Knopf (`dashboard.refresh`) und Hinweise unverändert.
  - Board-Titel: „Wallets“, „Nettowert · Verlauf“. Beide `Localizable.strings`: sechs neue Schlüssel, sechs nicht mehr genutzte entfernt.
  - PRODUCT.md (Dashboard, Oberflächenstil) angepasst. Rechenregeln, Datenquellen und `.task`-Abläufe unverändert.
- **Prüfung:**
  - Neu `DashboardBoardLayoutTests` (Reihenfolge bereit vor bevorstehend, 48-Stunden-Grenze, pausierte und geschlossene Jobs, Gleichstand nach Jobidentität, Spaltenbreiten, gleiche Zeilenhöhe nur nebeneinander per Offscreen-Render).
  - `swift test`: 784 und 113 Tests (Swift Testing) und 49 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests; natives `xcodebuild build test` (Debug, unsigniert, eigener DerivedData-Ordner) `BUILD SUCCEEDED`, `TEST SUCCEEDED` mit 784 Tests, keine Warnung in `ContentView.swift`. `plutil -lint` beider `Localizable.strings` OK, `git diff --check` fehlerfrei. Lauf auf dem Arbeitsbaum mit den uncommitteten Änderungen der HUD-Reihe D1–D8.
  - Isolierte Debug-App ohne Nutzerdaten (eigener Datenordner, eigene Defaults-Suite, Hintergrunddienste aus, Fenster und Beenden nur per PID), Deutsch: „Klassisch“ breit, „New Eden HUD“ breit und schmal (980 pt). Raster, gleich hohe Panels je Zeile, Board-Titel, Untertitel, Eckwinkel/Raster/Rauten nur im HUD, Stapeln im schmalen Fenster.
- **Offen:** Jobzeilen, Wallet-Kacheln, Trennlinien und Panels unterhalb der Reaktionen ohne Daten nicht in der App gesehen (nur Leerzustände); Englisch nicht in der App geprüft. DB2–DB6 laut Plan. Eigentümerabnahme. Bekannt, nicht Teil des Auftrags: Die Meldung „No active SDE catalog is installed …“ erscheint im Reaktionen-Panel auch auf Deutsch englisch.

## 07.11.2026: DB2 – Dashboard: Main-Hub-Chancen · Top 5

- **Auftrag:** Prompt DB2 aus dem [Plan](Documentation/DASHBOARD_BOARD_2026-11-07.md). Vorab mit dem Eigentümer geklärt ([DECISIONS](Documentation/Consolidation/DECISIONS.md), „Dashboard DB2“): Dashboard rechnet selbst, Leerzustände mit den Texten der Ansicht ohne Veraltet-Regel, Hub und Marktstand im Panel, „Gewinn“ = Spalte „Gewinn“.
- **Ergebnis:**
  - `MarketBrowserView.swift`: gemeinsame Bausteine ausgelagert und von der Chancen-Ansicht selbst genutzt: `ManufacturingOpportunitySettingKey` (Speicherschlüssel, Werte unverändert), `ManufacturingOpportunityStoredSettings` (gespeicherte Main-Hub-Filter und Kosten mit den Standardwerten der Ansicht), `OpportunityWarehouseInputs` (Lager-Payloads, Lager-Identität, Mindestbestände, aktive Pläne), `OpportunityAcquisitionInputs` (Vertragskontext, LP-Store-Angebote, Laden der Vertrags- und Erfindungsangaben), `ManufacturingOpportunityVisibilityFilter` (Wert-, Budget- und Nachfragefilter der Tabelle), `OpportunityValueFormat`. `ManufacturingOpportunityValueFilter` ist dafür nicht mehr dateiprivat.
  - Neu `MainHubOpportunityTopFiveProjection` (dieselbe Kandidatenprojektion wie die Ansicht, ohne Sitzungs-Runs/ME/TE), `MainHubOpportunityTopSelection` (fünf höchste endliche ROI, Type-ID bei Gleichstand; Kopfsortierung mit fehlenden Werten nach AGENTS.md), Auslöser und Zwischenspeicher für das Dashboard.
  - `DashboardView`: Panel „Main-Hub-Chancen · Top 5“ rechts neben „Nettowert · Verlauf“ (Zeile gleich hoch), Hub und „Aktualisiert …“, „Alle Chancen“, `SortableTableHeader` für Produkt/ROI/Gewinn, `EVEItemText` für Produkte; zwei `.task`, die wie die Ansicht Vertrags- und Erfindungsangaben laden und die Top 5 neu rechnen.
  - Beide `Localizable.strings`: vier neue Schlüssel. PRODUCT.md (Dashboard), Plan (Status, Festlegungen) angepasst. Rechenregeln unverändert.
- **Prüfung:**
  - Neu `DashboardMainHubTopFiveTests` (Rang nach ROI, Grenze fünf, fehlende und nicht endliche ROI, Gleichstand nach Type-ID, Kopfsortierung für Produkt/ROI/Gewinn mit fehlenden Werten, Wert-/Budget-/Nachfragefilter, gespeicherte Einstellungen mit Standardwerten, gleichen Schlüsseln und ungültigen Werten, verworfene Kategorie).
  - `swift test`: 784 und 121 Tests (Swift Testing) und 49 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests; natives `xcodebuild build test` (Debug, unsigniert) `BUILD SUCCEEDED`, `TEST SUCCEEDED` mit 784 Tests; keine Warnung in `MarketBrowserView.swift` und `ContentView.swift`. `plutil -lint` beider `Localizable.strings` OK. Lauf auf dem Arbeitsbaum mit den uncommitteten Änderungen von D1–D8 und DB1.
  - Isolierte Debug-App ohne Nutzerdaten (eigener Datenordner, eigene Defaults-Suite, Hintergrunddienste aus, nur per PID): „Klassisch“ und „New Eden HUD“ breit. Panel rechts neben dem Nettowert, gleich hoch, „Alle Chancen“, Leerzustand „Noch kein Main-Hub-Scan“; HUD mit Eckwinkeln und Raute.
- **Offen:** Tabelle mit echtem Scan (Zeilen, Werte, Kopfsortierung, Kopieren) und Gleichheit mit der Ansicht nicht in der App gesehen; „Alle Chancen“ nicht geklickt; Englisch nicht in der App geprüft. Mehrarbeit beim Öffnen des Dashboards: Es lädt Vertrags- und Erfindungsangaben zum Scan und rechnet die Kandidatenprojektion; Laufzeit mit echten Daten nicht gemessen. Eigentümerabnahme.
- **Befund außerhalb des Auftrags:** In einer von drei HUD-Aufnahmen war das Fenster vier Sekunden nach dem Start noch hell (nach acht Sekunden dunkel). Das Farbschema greift beim Start offenbar verzögert (`AppAppearanceApplier`, D2); nicht untersucht.

## 07.11.2026: DB3 – Dashboard: Nettowert-Zeitraum und Veränderung

- **Auftrag:** Prompt DB3 aus dem [Plan](Documentation/DASHBOARD_BOARD_2026-11-07.md). Vorab mit dem Eigentümer geklärt ([DECISIONS](Documentation/Consolidation/DECISIONS.md), „Dashboard DB3“): Charakterlinien folgen dem Zeitraum, unvollständige Enden rechnen und kennzeichnen, Veränderung bleibt im Panel, Stufen übersetzen.
- **Ergebnis:**
  - `NetWorthView.swift`: `NetWorthHistoryRange` nicht mehr dateiprivat, mit `filter(_:calendar:)` (bisherige Regel der Ansicht unverändert, die Ansicht nutzt sie selbst) und übersetzten Stufen. Neu `NetWorthRangeChange.change(in:)` (jüngster minus ältester bekannter Gesamtwert, Prozent nur bei positivem Start, Kennzeichen für unvollständige Enden) und `NetWorthValueFormat` (ISK, ISK und Prozent mit Vorzeichen); die Ansicht nutzt die ISK-Formate.
  - `DashboardView`: Zeitraumwahl (`dashboard.wealth-range`, Start 30 T, Ansichtslebensdauer) und Veränderung (`dashboard.wealth-range-change`) über der Serienwahl; Hauptdiagramm und Charakterlinien aus dem gefilterten Verlauf. Gespeicherter Verlauf, Serienwahl und Speicherung unverändert.
  - Beide `Localizable.strings`: sieben neue Schlüssel (Stufen, Veränderungstexte). PRODUCT.md (Dashboard) und Plan angepasst. Rechenregeln der Bewertung unverändert.
- **Prüfung:**
  - Neu `DashboardNetWorthRangeTests` (Grenzen 7/30/90/Alle ab dem jüngsten Stand, Uhrzeit der Startgrenze, leerer Verlauf; Veränderung, ein Wert, fehlende und nicht endliche Werte, unvollständige Enden und Zwischenstände, Prozent bei Start 0 und negativ).
  - `swift test`: 784 und 128 Tests (Swift Testing) und 49 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests; natives `xcodebuild build test` (Debug, unsigniert) `BUILD SUCCEEDED`, `TEST SUCCEEDED` mit 784 Tests; keine Warnung in `NetWorthView.swift` und `ContentView.swift`. `plutil -lint` beider `Localizable.strings` OK. Lauf auf dem Arbeitsbaum mit den uncommitteten Änderungen von D1–D8, DB1 und DB2.
  - Isolierte Debug-App mit eigenem Datenordner, eigener Defaults-Suite, ohne Hintergrunddienste, nur per PID; im Testordner ein synthetischer Verlauf über 40 Tage (keine Nutzerdaten), erster Stand im 30-Tage-Zeitraum unvollständig. „Klassisch“ und „New Eden HUD“: Auswahl „7 T / 30 T / 90 T / Alle“ mit 30 T, „+1.010.000.000 ISK · +5,7 % im Zeitraum“ (passt zu den Testwerten) mit „aus bekannten Bestandteilen“, Diagramm über 30 Tage.
- **Offen:** Umschalten der Stufen und Charakterlinien (ohne Charaktere keine) nicht in der App geklickt bzw. gesehen, nur per Test; Nettowert-Ansicht mit den neuen Stufennamen nicht in der App angesehen; Englisch nicht in der App geprüft. Eigentümerabnahme.

## 07.11.2026: DB4 – Dashboard: Kennzahlenreihe

- **Auftrag:** Prompt DB4 aus dem [Plan](Documentation/DASHBOARD_BOARD_2026-11-07.md). Vorab mit dem Eigentümer geklärt ([DECISIONS](Documentation/Consolidation/DECISIONS.md), „Dashboard DB4“): bereite Jobs belegen Slots, Info-Knopf als Popover mit Bewertungsdetails, Aufklappzustand gespeichert (anfangs zu), Gesamtzeile im Kopf des Aufklappbereichs.
- **Ergebnis:**
  - Neu `DashboardSlotFigure` (`ContentView.swift`): laufend, bereit, belegt, frei (nie negativ, bei Teilkapazität Untergrenze) und Balkenanteil (nur bei vollständiger Kapazität) je Slot-Pool.
  - `DashboardView`: Kennzahlenreihe mit vier Karten (`dashboard.key-figures`, je Karte `dashboard.key-figure.*`) statt des Panels „Industriekapazität“; Nettowert mit `NetWorthRangeChange` aus dem Panel-Zeitraum und Info-Popover (`dashboard.key-figure.net-worth.info`), Wallet, Fertigungs-Slots, Gemeinsame Science-Slots mit Reaktionen. Darunter „Kapazität je Aktivität“ (`dashboard.capacity-by-activity`) mit Gesamtzeile im Kopf, aufgeklappt das bisherige Raster und der Jobdaten-Hinweis. Text der Bewertungsdetails einmal definiert und in Panel und Popover genutzt. Nur Slot-Karten und Kapazitätsbereich im Minutentakt.
  - Beide `Localizable.strings`: fünf neue Schlüssel, „Industry capacity“ entfernt. PRODUCT.md (Dashboard) und Plan angepasst. Rechenregeln, Kapazitätsermittlung und Jobdaten unverändert.
- **Prüfung:**
  - Neu `DashboardKeyFigureTests` (bereite Jobs belegen bis zur Auslieferung, pausierte zählen als laufend, ausgelieferte und abgebrochene nicht; Science-Pool aus Kopieren, Erfindung, ME/TE; Reaktionen getrennt; Teilkapazität ohne Balken, fehlende Kapazität, Kapazität 0, Überbuchung).
  - `swift test`: 784 und 132 Tests (Swift Testing) und 49 XCTest-Fälle grün; `EVEStaticDataKit` 13 Tests; natives `xcodebuild build test` (Debug, unsigniert) `BUILD SUCCEEDED`, `TEST SUCCEEDED` mit 784 Tests; keine Warnung in `ContentView.swift`. `plutil -lint` beider `Localizable.strings` OK, `git diff --check` fehlerfrei. Lauf auf dem Arbeitsbaum mit den uncommitteten Änderungen von D1–D8 und DB1–DB3.
  - Isolierte Debug-App (eigener Datenordner mit dem synthetischen Verlauf aus DB3, eigene Defaults-Suite, ohne Hintergrunddienste, nur per PID), breit: „Klassisch“ mit zugeklapptem, „New Eden HUD“ mit aufgeklapptem Bereich (Schlüssel in der Test-Suite gesetzt). Vier gleich hohe Karten, Info-Knopf, „+5,7 % im Zeitraum“ mit Kennzeichen, „Keine verbundenen Charaktere“, „0 / — · 0 bereit · — frei“, „Reaktionen 0 / —“, Gesamtzeile mit „Unvollständig“ im Kopf, Aktivitätsraster und Jobdaten-Hinweis.
- **Offen:** Zwei-Spalten-Anordnung der Karten im schmalen Fenster nicht gesehen: Die Bedienungshilfen-Berechtigung zum Verkleinern des Testfensters per PID stand diesmal nicht zur Verfügung. Info-Popover nicht geöffnet, Auf- und Zuklappen nicht geklickt (Zustand nur über den Schlüssel gesetzt); Slot-Karten mit echten Jobs und Kapazitäten nicht gesehen; Englisch nicht in der App geprüft. Eigentümerabnahme.

## 08.11.2026: DB5 – Dashboard: Seitenkopf mit ESI-Status und „Alles aktualisieren“

- **Auftrag:** Prompt DB5 aus dem [Plan](Documentation/DASHBOARD_BOARD_2026-11-07.md). Vorab mit dem Eigentümer geklärt ([DECISIONS](Documentation/Consolidation/DECISIONS.md), „Dashboard DB5“): Zeit der ältesten Quelle, Meldungen unter dem Seitenkopf, Analysen gleichzeitig, Popover mit Einzelzuständen.
- **Ergebnis:**
  - Neu `DashboardSourceArea`, `DashboardSourceStatus`, `DashboardStatusSummary` und `DashboardStatusProjector` (`ContentView.swift`): reine Projektion aus vorhandenen Zuständen; Charaktere über `StartupDataStatusProjector.characters`, Analysen über `StartupDataStatusProjector.analysis`, Zusammenfassung über `StartupDataStatusProjector.combined`. Keine neue Abrufarbeit.
  - Neu `DashboardHeaderStatusButton`: Status „ESI …“ mit „Stand …“ (`dashboard.esi-status`), Popover mit den sechs Quellen (`dashboard.esi-status.sources`, Zeilen über `AutomaticStatusRow`); beobachtet den Startablauf wie die Seitenleiste.
  - `DashboardView`: Seitenkopf mit Titel links, Status und „Alles aktualisieren“ rechts (`dashboard.refresh`, bisherige Sperrbedingungen plus „ohne Charaktere“); bei Platzmangel darunter. `refreshAll()` ruft die bisherige `refreshDashboardData` und danach Moon-, Mineralien- und Reaktionsanalyse gleichzeitig. Meldungen unter dem Seitenkopf (`dashboard.refresh.message`, `dashboard.refresh.error`); Knopf und Meldungen im Wallet-Panel entfernt, Aktualisieren je Wallet bleibt. Letztes Sync-Ergebnis für den Charakterzustand gemerkt.
  - Beide `Localizable.strings`: sechs neue Schlüssel, „Refresh dashboard“ entfernt. PRODUCT.md (Wallet, Seitenleiste/Dashboard-Kopf, Dashboard) und Plan angepasst. Rechenregeln und Abrufe unverändert.
- **Prüfung:**
  - Neu `DashboardHeaderStatusTests` (alles aktuell mit ältester Zeit, „läuft“ gewinnt, gemischte Zustände wie beim Programmstart, wartende Quellen als fehlend, Charaktere mit Aktualisierung, Teilergebnis und ältestem Sync, Wallets ohne Charaktere, Nettowert fehlend/teilweise/fehlgeschlagen/laufend, Zuordnung der Analysezeilen).
  - `swift test`: im ersten Lauf brach `EVENexusCoreTests` (Swift Testing) ohne Zusammenfassung ab, zuletzt gestartet `interruptedTransactionsRollBack(boundary:)`; DB5 ändert keine Kerndatei. Wiederholung des Ziels und danach der volle Lauf grün: 784 und 140 Tests (Swift Testing) und 49 XCTest-Fälle. `EVEStaticDataKit` 13 Tests; natives `xcodebuild build test` (Debug, unsigniert) `BUILD SUCCEEDED`, `TEST SUCCEEDED` mit 784 Tests; keine Warnung in `ContentView.swift`. `plutil -lint` beider `Localizable.strings` OK. Lauf auf dem Arbeitsbaum mit den uncommitteten Änderungen von D1–D8 und DB1–DB4.
  - Isolierte Debug-App ohne Charaktere (eigener Datenordner mit dem synthetischen Verlauf aus DB3, eigene Defaults-Suite, ohne Hintergrunddienste, nur per PID): „Klassisch“ und „New Eden HUD“ breit. Rechts im Seitenkopf „ESI Nicht verfügbar“ (rot, ohne Zeit, weil keine Quelle eine Zeit hat) und „Alles aktualisieren“ gesperrt; kein Knopf mehr im Wallet-Panel.
- **Offen:** Popover, Aktualisierung mit echten Charakteren und Analysen, Meldungszeile und die gestapelte Anordnung im schmalen Fenster nicht in der App gesehen (ohne Charaktere gesperrt; Fenstersteuerung per Bedienungshilfen weiter nicht verfügbar). Einmaliger Abbruch von `EVENexusCoreTests` nicht untersucht. Englisch nicht in der App geprüft. Eigentümerabnahme.

## 08.11.2026: DB6 – Dashboard: Gesamtdurchsicht und Abnahme-Checkliste

- **Auftrag:** Prompt DB6 aus dem [Plan](Documentation/DASHBOARD_BOARD_2026-11-07.md): Durchsicht in beiden Stilen und Sprachen, schmal und breit, ohne und mit synthetischen Testdaten; Funktionsliste einzeln; Abnahme-Checkliste in Abschnitt 7. Kein Commit.
- **Ergebnis:**
  - Keine Code-Änderung. Plan: Status DB6 erledigt, Vorspann und DB6-Text auf die erweiterte Fassung, DB7-Prompt konkretisiert, Abschnitt 7 mit 7.1 „ohne echte Daten geprüft“ (A1–A23), 7.2 „nur mit echten Daten prüfbar“ (E1–E13) und 7.3 Befunde (B1–B10). PRODUCT.md verweist auf die bekannten Abweichungen; [DECISIONS](Documentation/Consolidation/DECISIONS.md) „Dashboard DB6“.
  - Befunde neu durch DB4/DB5: Popover „ESI-Status“ und „Details zur Bewertung“ zeigen in der englischen Oberfläche deutschen Text (B1); die Kennung `dashboard.key-figure.net-worth.info` ist nicht erreichbar, weil die Kachel-Kennung alle inneren Elemente überdeckt (B2); Kürzung und doppelte Begriffe in den Kennzahlen (B9). Ältere Befunde: unübersetzte SDE-Meldung (B3), roher Fehlername beim Aktualisieren je Wallet (B4), Systemsprache statt App-Sprache bei Restzeiten, Diagrammachsen und ISK (B5), leere Serie ohne Hinweis (B6), irreführender Erstzustand der Kaufpanels (B7), unübersetzte Bedienungshilfe „Refresh“ (B8), zusammengefasste Jobzeile für Bedienungshilfen (B10).
- **Prüfung:**
  - `swift test` grün: 784 und 140 Tests (Swift Testing) und 49 XCTest-Fälle; `EVEStaticDataKit` 13 Tests; natives `xcodebuild build` und `xcodebuild test` (Debug, unsigniert) `BUILD SUCCEEDED`, `TEST SUCCEEDED` mit 784 Tests. Lauf auf dem Arbeitsbaum mit den uncommitteten Änderungen von D1–D8 und DB1–DB5.
  - Isolierte Debug-App (eigener Datenordner, eigene Defaults-Suite, ohne Hintergrunddienste, Netzzugang per `sandbox-exec` gesperrt, Beenden nur per PID; die parallel laufende Eigentümer-App unberührt). Fenstersteuerung per Bedienungshilfen verfügbar, nachdem der Bildschirm entsperrt war. Acht Fälle (Klassisch/HUD × Deutsch/Englisch × ohne Charaktere/synthetische Testdaten), je breit 1600 pt mit drei und schmal 760 pt mit sechs Bildern.
  - Bedient per AX nach PID: ESI-Status-Popover, Nettowert-Info-Popover (über die Bezeichnung, siehe B2), Kapazität auf/zu mit gespeichertem Zustand, Zeitraum 7/30/90/Alle (Werte aus der Formel der Testdaten nachgerechnet: +5,5 %, +19,5 %, +32,3 % „aus bekannten Bestandteilen“), Serienwahl, „Wallets der Charaktere“, Aktualisieren je Wallet, „Alle anzeigen“, „Alles aktualisieren“, „Alle Reaktionen analysieren“, „Alle Chancen“, „Reaktionen öffnen“, alle drei „Einkaufsanalyse öffnen“ und die Aktualisieren-Knöpfe der Kaufpanels. Kennzahlen aus den Testdaten nachgerechnet.
- **Offen:** Eigentümerabnahme nach Abschnitt 7; alles in 7.2 (echte Autorisierung, Preise, SDE, Main-Hub-Scan, Analysen, Speicherfehler). Kopieren per Klick nicht ausgelöst. Die Hilfsprogramme für Testdaten und Bedienung liegen nur im Scratchpad der Sitzung, nicht im Repository. DB7 nach Freigabe der Befunde.

## 08.11.2026: Öffentliche Verträge – Sortierung nach Preis und Regionsfilter

- **Auftrag (Eigentümer-Screenshot, Suche „rhea“, Kategorie Ship):** Sortierfunktion nach Preis und weiterer Filter nach Region.
- **Ergebnis:**
  - `PublicContractSearchFilter` hat `regionID` und `sort` (`PublicContractSearchSort`: `bestMatch` = bisherige Reihenfolge, `priceAscending`, `priceDescending`); die Vorgaben erhalten das bisherige Verhalten aller übrigen Aufrufer.
  - `PublicContractStore.search` filtert per `c.region_id` und sortiert in SQLite vor `LIMIT` nach `COALESCE(price, buyout, reward)`, dem bereits angezeigten Gesamtpreis (neu `PublicContractSearchResult.listedPrice`). Fehlender Preis bleibt von 0 ISK getrennt: aufsteigend hinten, absteigend vorne; Tie-Breaker Ablaufzeit, Vertrags- und Positionsnummer.
  - `facets()` liefert zusätzlich Regionen (im Abrufumfang, mit Verträgen mit indizierten Items); `RuntimeState.publicContractRegionFacets` wird mit Kategorien und Gruppen geladen und nach Abschluss eines Imports oder Änderung des Abrufumfangs aufgefrischt.
  - `PublicContractsView`: Picker **Region** im Vertragsfilter, Picker **Sortierung** rechts neben **Passende Verträge**; Region und Sortierung gehören zur Suchidentität. Eine weggefallene Region springt auf **Alle Regionen** zurück. „Preis nicht verfügbar“ wird jetzt übersetzt (vorher fester englischer Text).
  - Beide `Localizable.strings`: fünf neue Schlüssel, der Hinweis ohne Treffer nennt die Region. PRODUCT.md (Contract-Suche, Abrufumfang).
- **Prüfung:**
  - Neu `searchFiltersByRegionAndSortsByListedPriceBeforeTheLimit` (Standardreihenfolge unverändert, 0 ISK vs. fehlender Preis, Sortierung vor dem Limit, Regionsfilter, Region allein sucht nicht, Regionsfacetten mit Zählung, Abrufumfang begrenzt Facetten und Filter).
  - `swift test` grün: 785 und 148 Tests (Swift Testing) und 49 XCTest-Fälle; `EVEStaticDataKit` 13 Tests; natives `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests, keine Warnung in den geänderten Vertragsdateien; `plutil -lint` beider `Localizable.strings` OK, `git diff --check` fehlerfrei. Lauf auf dem Arbeitsbaum mit den uncommitteten Änderungen anderer Sitzungen (D1–D8, DB1–DB6).
- **Offen:** Sichtprüfung in der App und Eigentümerabnahme. Regionsnamen im Picker und in der Metadatenzeile der Ergebniskarten sind wie bisher Kategorie, Gruppe und Kartenzeile nicht per Klick kopierbar. Ein Wechsel der Sortierung sucht wie die übrigen Filter erst nach 700 ms neu.

## 08.11.2026: DB7 – Dashboard: Abnahme-Nacharbeiten B1–B10

- **Auftrag:** Befunde B1–B10 aus der Durchsicht DB6 ([Plan](Documentation/DASHBOARD_BOARD_2026-11-07.md), Abschnitt 7.3), vom Eigentümer alle freigegeben; Antworten zu B5, B8 und B9 in [DECISIONS](Documentation/Consolidation/DECISIONS.md) „Dashboard DB6“. Vor der Umsetzung je Punkt Ursache und Vorschlag genannt.
- **Ergebnis:**
  - B1: neuer Modifikator `appLanguageLocale()` (`AppLanguage.swift`) an den Popovern „ESI-Status“, „Details zur Bewertung“ und an der Kopier-Rückmeldung von `EVEEntityText` (gilt damit app-weit).
  - B2: die vier Kennzahlkarten gruppieren mit `.accessibilityElement(children: .contain)`; `dashboard.key-figure.net-worth.info` ist erreichbar.
  - B3: die Schlüssel „No active SDE catalog is installed. Install or activate static data first.“ und „The active SDE catalog contains no complete published reaction definitions.“ in beiden `Localizable.strings`.
  - B4: neu `DashboardWalletRefreshMessage`: EVE-Fehler über `EVEConnectionErrorText`, sonst „Der Wallet-Stand konnte lokal nicht aktualisiert werden.“; Schlüssel „Refresh %@'s wallet“.
  - B5: Restzeit der Jobs, Datumsangaben (Wallet-Zeile, Marktstand in „Main-Hub-Chancen · Top 5“, Reaktionsanalyse), Achsen des Nettowert-Graphen, Prozent im Ticker, `NetWorthValueFormat.isk`/`signedISK` (auch Nettowert-Ansicht) und die Zeiten des ESI-Status in der App-Sprache; ISK im Standardformat der Sprache wie `OpportunityValueFormat`.
  - B6: `DashboardWealthSeries.samples(in:)`; ohne Werte „Keine Werte für „…“ im gewählten Zeitraum.“ (`dashboard.wealth-series.empty`), Bedienungshilfe „Nettowertverlauf: …“; der Schlüssel „Total net-worth history“ entfällt.
  - B7: neu `DashboardPurchasePanelState`; ohne Analyse „Noch keine Moon-/Mineralien-Kaufanalyse“, sonst wie bisher „Einstellungen geändert …“.
  - B8: Bedienungshilfe und Tooltip „Kaufanalyse aktualisieren“; im Mineralpreis-Panel steht das Symbol jetzt hinter „Einkaufsanalyse öffnen“.
  - B9: „Gemeinsame Wissenschafts-Slots“ für Kachel und Raster; der Text der Wallet-Kachel bricht um statt zu kürzen.
  - B10: Jobzeilen gruppieren mit `.contain` statt `.combine`.
  - Neu `DashboardAcceptanceFixTests` (8 Tests). PRODUCT.md (Dashboard), Plan (Status, DB8-Prompt, Abschnitt 7.4) und DECISIONS nachgezogen. Rechenregeln, Abrufe, UserDefaults-Schlüssel und bestehende Kennungen unverändert; neu nur `dashboard.wealth-series.empty`.
- **Prüfung:**
  - `swift test` grün: 148 und 784 Tests (Swift Testing) und 49 XCTest-Fälle; `EVEStaticDataKit` 13 Tests; natives `xcodebuild build` und `xcodebuild test` (Debug, unsigniert) `BUILD SUCCEEDED`, `TEST SUCCEEDED` mit 784 Tests; keine Warnung in den geänderten Dateien. `plutil -lint` beider `Localizable.strings` OK. Lauf auf dem Arbeitsbaum mit den uncommitteten Änderungen von D1–D8 und DB1–DB6.
  - Während der Sichtprüfung hat eine andere Sitzung den Sammel-Commit `0b7fb5c` erstellt; er enthält den DB7-Code, den Test und den Plan mit Abschnitt 7.4, die Nachträge in PRODUCT.md, DECISIONS und diesem Eintrag nicht. Danach `swift test` auf dem neuen Stand erneut grün: 148 und 785 Tests (Swift Testing), 49 XCTest-Fälle. `xcodebuild test` auf diesem Stand nicht wiederholt.
  - Isolierte Debug-App wie in DB6 (synthetische Testdaten, ohne Netz, Beenden per PID): Bedienungsläufe HUD/Englisch und Klassisch/Deutsch, Fotos HUD/Englisch und Klassisch/Deutsch mit Testdaten sowie Klassisch/Englisch ohne Daten, breit und schmal, dazu Breitenmessung bei 760–850 pt. Je Befund gelesen und gesehen, Ergebnis in Abschnitt 7.4 des Plans.
- **Offen:** Eigentümerabnahme nach Abschnitt 7 (7.1, 7.2, 7.4). Titel „Gemeinsame Wissenschafts-Slots“ wird bei 2 × 2 zweizeilig. Die isolierte Debug-App teilt Fenster- und Seitenleisten-Autosave mit der echten App (gleiche Bundle-ID); deshalb hängt die schmale Anordnung von der zuletzt gespeicherten Seitenleistenbreite ab. Kopieren per Klick weiter nicht ausgelöst.

## 08.11.2026: DB8 – Dashboard: Kacheltitel „Wissenschafts-Slots“

- **Auftrag:** Prompt DB8 aus dem [Plan](Documentation/DASHBOARD_BOARD_2026-11-07.md). In Abschnitt 7 war nichts als „nicht i. O.“ markiert; auf Nachfrage hat der Eigentümer die Beobachtung aus DB7 zum Kacheltitel genannt und die kürzere Fassung gewählt ([DECISIONS](Documentation/Consolidation/DECISIONS.md), DB8).
- **Ursache:** Der gesperrte Großbuchstabentitel „GEMEINSAME WISSENSCHAFTS-SLOTS“ ist 233 pt breit; eine Kennzahlkarte hat bei 2 × 2 innen etwa 206 pt, bei vier nebeneinander mindestens 198 pt. Der Titel brach um und schob den Wert unter den der Nachbarkarte.
- **Ergebnis:** Deutscher Wert von „Science slots (shared)“ jetzt „Wissenschafts-Slots“ (148 pt), wie „Fertigungs-Slots“. Das Aktivitätsraster behält „Gemeinsame Wissenschafts-Slots“, Englisch bleibt „Shared science slots“. Kein Code geändert außer dem Test; PRODUCT.md, Plan (Status, Abschnitt 5, 7.5) und DECISIONS nachgezogen.
- **Prüfung:**
  - `DashboardAcceptanceFixTests` prüft die neuen Texte. `swift test` grün: 148 und 785 Tests (Swift Testing), 49 XCTest-Fälle; `EVEStaticDataKit` 13 Tests; natives `xcodebuild build` und `xcodebuild test` (Debug, unsigniert) `BUILD SUCCEEDED`, `TEST SUCCEEDED` mit 785 Tests. `plutil -lint` OK.
  - Isolierte Debug-App mit den synthetischen Testdaten aus DB6 (ohne Netz, Beenden per PID): Klassisch und HUD, Deutsch und Englisch bei 820, 760 und 1600 pt fotografiert. Bei 820 und 1600 pt sind beide Slot-Titel einzeilig, die Werte stehen auf gleicher Höhe (per Bedienungshilfen gemessen).
- **Offen:** Eigentümerabnahme nach Abschnitt 7. Nicht committet; DB1–DB7 liegen im Sammel-Commit `0b7fb5c` einer anderen Sitzung.

## 08.11.2026: Dashboard nach Board – Abnahme (DB8, zweiter Durchlauf)

- **Auftrag:** Prompt DB8 erneut. In Abschnitt 7 des [Plans](Documentation/DASHBOARD_BOARD_2026-11-07.md) war nichts als „nicht i. O.“ markiert; auf Nachfrage hat der Eigentümer die Abnahme insgesamt als „i. O.“ erklärt.
- **Ergebnis:** Keine Code-Änderung. Abnahme im Plan (Status, Abschnitt 5, Abschnitt 7), in PRODUCT.md, [DECISIONS](Documentation/Consolidation/DECISIONS.md) und [ACCEPTANCE](Documentation/ACCEPTANCE.md) eingetragen; die Reihe DB1–DB8 ist abgeschlossen.
- **Prüfung:** Keine neuen Prüfläufe nötig, weil nur Dokumentation geändert wurde; letzter Stand aus DB8: `swift test` (148 und 785 Tests, 49 XCTest-Fälle), `EVEStaticDataKit` (13), `xcodebuild build`/`test` (785) grün.
- **Offen:** Die Kästchen der Checkliste sind nicht einzeln angekreuzt; für die Punkte in 7.2 liegen keine Ergebnisse je Punkt mit echten Daten vor. DB8 und die DB7-Nachträge sind nicht committet.

## 08.11.2026: ROADMAP und PROJECT_STATE auf den Stand vom 08.11.2026 nachgezogen

- **Auftrag:** Eigentümerfrage nach den offenen Punkten; danach ROADMAP und PROJECT_STATE nachziehen, die auf dem Stand vom 23./24.10.2026 standen.
- **Ergebnis:**
  - ROADMAP: „Geplant“ nennt die vorbereiteten Prompts A6b, A7, A8 und D9 sowie die zurückgestellten A5 und G9. Neuer Abschnitt „Vom Eigentümer abgenommen“ (Dashboard DB1–DB8 vom 08.11.2026, statische Daten und ESI-Cache vom 23.10.2026). „Umgesetzt, Abnahme offen“ ergänzt um HUD D1–D8, A1–A6, den Planer-Ausbau, die Einzelkorrekturen vom 07./08.11.2026 und die Nachträge vom 24.–30.10.2026.
  - PROJECT_STATE: Stand 08.11.2026. Neuer Abschnitt „Offene Punkte“ mit CI-Befund, Eigentümerentscheidungen (P-L5, H-L1, Planner-Kosten in den Hub-Chancen), Messungen, Befunden ohne Auftrag und dem Stand des Sicherheitsaudits. Git-Stand aktualisiert. Neue Abschnitte vom 24.10. bis 08.11.2026 mit Implementiert, Geprüft und Offen. Ein unvollständiger Satz im Abschnitt „Dauerhafter ESI-Antwortcache“ ist berichtigt.
  - Neuer Befund: Die GitHub-CI scheitert seit `c36c27e` (03.11.2026) bei jedem Push. Im Job „Swift package tests“ (`macos-15`) meldet der Compiler in `PlaceholderViews.swift` beim Erzeugen von `PlannerCalculationPipeline` (`resolveBasis`, `calculate`) „converting non-sendable function value … may introduce data races“. Die Stelle steht unverändert in HEAD. Nicht behoben, kein Auftrag.
- **Prüfung:** Nur Dokumentation. Quellen: dev-diary, Pläne unter `Documentation/`, `git log` und `gh run list`/`gh run view` (Läufe vom 23.10. bis 05.11.2026). Verweise der geänderten Dateien auf vorhandene Dateien geprüft, `git diff --check` fehlerfrei. Keine Tests nötig.
- **Offen:** Committet und gepusht zusammen mit der CI-Korrektur (nächster Eintrag). Abgleich der SEC-OPEN-Liste nur auf Auftrag.

## 08.11.2026: CI – Planer-Pipeline mit Closure-Literalen für Swift 6.1

- **Auftrag:** Den CI-Fehler seit `c36c27e` beheben (Befund aus dem vorigen Eintrag).
- **Ursache:** Die CI (`macos-15`) nutzt Swift 6.1.2. `PlannerCalculationPipeline` erwartet `@MainActor`-Funktionstypen, die als global-actor-isoliert implizit `@Sendable` sind. Die Planer-Ansicht übergab die lokalen Funktionen `basis` und `calculate` direkt. Swift 6.1 lehnt diese Umwandlung ab, Swift 6.4.2 (lokal, Xcode) nimmt sie an. Closure-Literale an `@MainActor`-Parametern mit nicht-Sendable Fängen kompiliert Swift 6.1 dagegen, wie `startupDataLoadSteps` in `ContentView.swift` in den grünen CI-Läufen bis 02.11.2026 zeigt.
- **Ergebnis:** `PlaceholderViews.swift`: `PlannerCalculationPipeline<PlannerBlueprintBasis>` erhält `{ request in await basis(request) }` und `{ request in await calculate(request) }`, mit Kommentar zum Grund. Ablauf, Rechenregeln und Ergebnisse unverändert; PRODUCT.md unverändert, weil sich kein Verhalten ändert. Planer-Quelle betroffen, Info-Panel inhaltlich nicht: Planer-Info: geprüft, keine Änderung nötig.
- **Prüfung:**
  - Isoliert (eigene Scratch-, Cache- und DerivedData-Ordner, eigener Datenordner, eigene Defaults-Suite, Hintergrunddienste aus) mit Swift 6.4.2: `swift test` grün mit 148 und 785 Tests (Swift Testing, darunter „Planner golden master“ und „Planner calculation pipeline“) und 49 XCTest-Fällen; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; keine Warnung in `PlaceholderViews.swift`; `check_planner_guide.py --self-test` bestanden; `git diff --check` fehlerfrei. Lauf auf dem Arbeitsbaum mit den uncommitteten Änderungen der parallelen Sitzung (DB7/DB8).
  - Nicht geprüft: Swift 6.1 selbst. Lokal ist keine 6.1-Toolchain installiert; der Nachweis kommt erst mit dem nächsten CI-Lauf nach einem Push. Die App-Tests seit `c36c27e` und der Code ab `f63dc83` hat die CI nie mit Swift 6.1 kompiliert; weitere 6.1-Fehler sind möglich.
- **Commit und Push:** Am 08.11.2026 auf Auftrag committet und nach `origin/main` gepusht, zusammen mit dem vorigen Eintrag und den bis dahin ungepushten `f63dc83`, `69f285f` und `0b7fb5c`. Committet sind nur diese Korrektur, ROADMAP, PROJECT_STATE und diese beiden Einträge; die uncommitteten DB7/DB8-Änderungen der parallelen Sitzung sind nicht enthalten, die CI prüft also den Stand ohne sie.
- **Offen:** Ergebnis des CI-Laufs zu diesem Push.

## 08.11.2026: CI-Lauf nach dem Push von `abc1b10`

- **Auftrag:** Nach Commit und Push (Eintrag oben) den CI-Lauf auswerten.
- **Ergebnis:** Lauf `42528721333` (`macos-15`, Swift 6.1.2) ist rot, aber nicht mehr am Compiler. Swift 6.1 übersetzt den Stand; alle 933 Swift-Testing-Tests sind grün, darunter „Planner golden master“. Von 49 XCTest-Fällen scheitert einer: `AppTextSizeTests.testUnavailableViewMatchesTheSystemViewAtStandardSize` (eingeführt in `0b7fb5c`) mit drei Abweichungen beim PNG-Vergleich zwischen `ContentUnavailableView` und `AppUnavailableView`.
- **Ursache:** `AppUnavailableView` setzt auch bei „Standard“ feste Schriften (Titel `title3` fett, Beschreibung `title3`). Das gleicht dem Systemleerzustand unter macOS 27.2, wo es gemessen wurde, nicht aber unter macOS 15 auf dem Runner. Die Abweichung betrifft damit auch Nutzer unter macOS 14 und 15: Dort sehen Leerzustände bei „Standard“ anders aus als vor `0b7fb5c`. Welche Schriften das System unter macOS 15 nutzt, ist nicht ermittelt (lokal keine macOS-15-Umgebung).
- **Prüfung:** `gh run view 42528721333 --log-failed` ausgewertet. Der Fehler war bisher vom Übersetzungsfehler verdeckt.
- **Offen:** Korrektur nur auf Auftrag; Vorgehen mit dem Eigentümer klären. Die CI bleibt bis dahin rot.

## 08.11.2026: Leerzustände bei „Standard“ mit den Systemschriften

- **Auftrag:** Den roten CI-Test aus dem vorigen Eintrag beheben; der Eigentümer wählte „Standard unverändert“ statt eines auf macOS 26+ begrenzten Tests.
- **Ergebnis:** `AppLanguage.swift`: `AppUnavailableView` setzt Titel und Beschreibung mit `appFontKeepingSystemDefault` statt `appFont`. Bei „Standard“ bleiben damit die Schriften des Systemleerzustands unberührt, auf jeder macOS-Version; die übrigen Stufen skalieren wie bisher `title3` (Titel fett). Unter macOS 27.2 ändert sich nichts, unter macOS 14 und 15 zeigen Leerzustände bei „Standard“ wieder die Systemschriften wie vor `0b7fb5c`. Doc-Kommentar angepasst. PRODUCT.md unverändert: Die Aussage „Standard zeigt die Darstellung unverändert“ gilt damit auch unter macOS 14 und 15. Keine Planer-Quelle betroffen.
- **Prüfung:**
  - Isoliert wie im Eintrag zur CI-Korrektur, Swift 6.4.2 unter macOS 27.2: `AppTextSizeTests` 11 von 11 grün; `swift test` grün mit 148 und 785 Tests (Swift Testing) und 49 XCTest-Fällen; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); `xcodebuild build` `BUILD SUCCEEDED`, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; keine Warnung in `AppLanguage.swift`; `check_planner_guide.py` ok; `git diff --check` fehlerfrei. Lauf auf dem Arbeitsbaum mit den uncommitteten DB7/DB8-Änderungen der parallelen Sitzung.
  - Nicht geprüft: macOS 15. Ob dort der Pixelvergleich und `testUnavailableViewGrowsWithTheTextSize` halten (die Stufe „Standard“ nutzt dort andere Schriften als die skalierten Stufen), zeigt erst die CI.
- **Commit und Push:** Am 08.11.2026 auf Auftrag committet und nach `origin/main` gepusht, zusammen mit dem vorigen Eintrag; ohne die uncommitteten DB7/DB8-Änderungen der parallelen Sitzung.
- **Offen:** Ergebnis des CI-Laufs zu diesem Push.

## 08.11.2026: CI-Lauf nach dem Push von `178920d`

- **Auftrag:** Nach Commit und Push (Eintrag oben) den CI-Lauf auswerten.
- **Ergebnis:** Lauf `42529888263` (`macos-15`, Swift 6.1.2) ist rot. `testUnavailableViewMatchesTheSystemViewAtStandardSize` ist jetzt auch unter macOS 15 grün, ebenso alle 933 Swift-Testing-Tests. Von 49 XCTest-Fällen scheitert `testUnavailableViewGrowsWithTheTextSize` an der zweiten Prüfung (`AppTextSizeTests.swift:193`): Unter macOS 15 sind zwei der fünf Stufen gleich hoch (vier verschiedene Höhen statt fünf). Die erste Prüfung, aufsteigende Reihenfolge, besteht.
- **Ursache:** Folge der gewählten Lösung. „Standard“ nutzt unter macOS 15 die Systemschriften des Leerzustands, die übrigen Stufen skalieren `title3`; dadurch fällt „Standard“ dort mit einer Nachbarstufe auf dieselbe Höhe. Welche Stufen gleich hoch sind, zeigt das Log nicht. Unter macOS 27.2 sind alle fünf Höhen verschieden.
- **Prüfung:** `gh run view 42529888263 --log-failed` ausgewertet.
- **Offen:** Vorgehen mit dem Eigentümer klären; die CI bleibt bis dahin rot.

## 08.11.2026: Wachstumstest der Leerzustände für macOS 15 angepasst

- **Auftrag:** Den roten CI-Test aus dem vorigen Eintrag beheben; der Eigentümer wählte „Test anpassen“ statt eigener Grundschriften je macOS-Version.
- **Ergebnis:** `AppTextSizeTests.testUnavailableViewGrowsWithTheTextSize` prüft die vier skalierten Stufen (Kompakt, Groß, Sehr groß, Bedienungshilfen) weiter auf aufsteigende und verschiedene Höhen. „Standard“ muss nur zwischen „Kompakt“ und „Groß“ liegen und darf so hoch sein wie eine der beiden, weil diese Stufe bewusst die Systemschriften nutzt, die je macOS-Version verschieden sind. Kommentar am Test nennt den Grund. App-Code und Verhalten unverändert; PRODUCT.md unverändert. Keine Planer-Quelle betroffen.
- **Prüfung:**
  - Isoliert wie in den Einträgen oben, Swift 6.4.2 unter macOS 27.2: `AppTextSizeTests` 11 von 11 grün; `swift test` grün mit 148 und 785 Tests (Swift Testing) und 49 XCTest-Fällen; `EVEStaticDataKit` 13 Tests (ein vorgesehener Real-SDE-Skip); `xcodebuild build` `BUILD SUCCEEDED`, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 785 Tests; keine Warnung in `AppTextSizeTests.swift`; `check_planner_guide.py` ok; `git diff --check` fehlerfrei. Lauf auf dem Arbeitsbaum mit den uncommitteten DB7/DB8-Änderungen der parallelen Sitzung.
  - Nicht geprüft: macOS 15. Erwartet wird, dass die gleich hohen Stufen dort „Standard“ und eine Nachbarstufe sind; belegt ist das erst mit dem nächsten CI-Lauf.
- **Commit und Push:** Am 08.11.2026 auf Auftrag committet und nach `origin/main` gepusht, zusammen mit dem vorigen Eintrag; ohne die uncommitteten DB7/DB8-Änderungen der parallelen Sitzung.
- **Offen:** Ergebnis des CI-Laufs zu diesem Push.

## 08.11.2026: CI wieder grün mit `30105c6`

- **Auftrag:** Nach Commit und Push (Eintrag oben) den CI-Lauf auswerten.
- **Ergebnis:** Lauf `42530746707` (`macos-15`, Swift 6.1.2) ist grün: Planer-Info-Prüfung ok, 933 Swift-Testing-Tests und 49 XCTest-Fälle ohne Fehler, darunter `testUnavailableViewMatchesTheSystemViewAtStandardSize` und `testUnavailableViewGrowsWithTheTextSize`. Die CI war seit `c36c27e` (03.11.2026) rot. PROJECT_STATE: Der CI-Punkt ist aus „Offene Punkte“ in den Git-Stand verschoben.
- **Prüfung:** `gh run view 42530746707 --log` ausgewertet.
- **Commit und Push:** Am 09.11.2026 auf Auftrag zusammen mit dem Nachtrag in PROJECT_STATE committet und nach `origin/main` gepusht; ohne die uncommitteten DB7/DB8-Änderungen der parallelen Sitzung.
- **Offen:** Welche zwei Schriftstufen unter macOS 15 gleich hoch sind, ist weiter nicht ermittelt; nach Wahl des Eigentümers zulässig.

## 09.11.2026: Grundregel – Bestandsverlauf neben jedem Item

- **Auftrag:** Eigentümer: Der Link auf den Hub-Bestandsverlauf, den der Handel neben jedem Item zeigt, soll als Grundregel überall neben jedem Item stehen (Beispiel Lagerverkauf-Abgleich). Der Graph soll nicht je Bereich neu gebaut werden, sondern auf den einen bestehenden verlinken. Rückfragen beantwortet: Öffnen wie im Handel als Sheet; jedes Item mit Type-ID, auch ohne Marktdaten, ausgenommen Such-/Auswahllisten und der Verlaufskopf; reine Namenszeilen auf Bild + Name umstellen; Tagestabelle außerhalb von Handel und Marktbestand mit dem Home Hub.
- **Ergebnis:**
  - Neu in `MarketStockItemDetailView.swift`: `MarketStockHistoryRouter` (Umgebungswert), Modifikator `.marketStockHistoryHost()` und `MarketStockHistoryButton`. Nur der Host erzeugt `MarketStockItemDetailView`; Daten kommen wie bisher aus `RuntimeState.marketStockItemHistory`, keine neue Abfrage und keine zweite Erfassung.
  - `EVEItemText` zeigt den Button automatisch hinter dem Namen (`showsMarketStockHistory`, Standard an). Hosts im Hauptfenster (`ContentView`) und in allen Sheets: Konsolidierung, Logbuch-Editor (Handel und Handelslogbuch), Berechtigungen.
  - Handel und Marktbestand haben ihr eigenes Verlaufs-Sheet verloren und nutzen den gemeinsamen Button an derselben Stelle wie bisher (Handel nach dem Logbuch-Plus mit Ziel-Hub, Marktbestand am Zeilenende mit gewähltem Hub, Kennungen unverändert).
  - Umgestellt von reinem Namen auf `EVEItemText`: Planer-Materialtabelle (`PlannerSteps`), Rentabilität, Allianzverkauf und Verkaufsübersicht (`PlannerProductNameText` über `IndustryPlanSnapshot.productTypeID(for:)` = produzierter Wurzelknoten), Produktkosten, Jobplan, Logistikfracht, Jump-Freighter-Hull, Isotope, Capital-Selbstsprünge, Formelversand, Wissenschaftsaufträge, Jump-Freighter-Hull in den Logistik-Einstellungen. Reaktionskarten: Button neben dem transparenten Kopierziel über dem Disclosure-Kopf. Suchergebnis im Planer-Produktsucher ausgenommen.
  - Ohne aufgelöste Type-ID bleiben: Skill-Zeilen der Jump-Planung, Produktzeilen in Planer-Schritt 3 (Eingabe vor der Berechnung), Wissenschaftsaufträge mit gespeichertem Ersatznamen.
  - Regel in AGENTS.md („Bestandsverlauf je Item“), PRODUCT.md (Itemdarstellung, Item-Verlauf, Tagestabelle), ITEM_PRESENTATION.md und ARCHITECTURE.md; Antworten des Eigentümers in DECISIONS.md. Keine neuen Lokalisierungsschlüssel („Market stock history“ bestand). Rechenregeln, Persistenz, UserDefaults und Schemas unverändert. Planer-Info: Ablauf, Eingaben, Regeln und Ergebnisse des Planers unverändert, `PlannerFlowGuide.swift` nicht geändert; ein Commit braucht deshalb „Planer-Info: geprüft, keine Änderung nötig“.
- **Prüfung:**
  - Neu `MarketStockHistoryLinkTests` (5 Tests): Router, Home Hub als Standard, Button nur mit Host und positiver Type-ID sichtbar (Breitenmessung), `MarketStockItemDetailView(request:` nur im Host, jedes `.sheet(` mit Host.
  - `swift test` grün: 148 und 785 Tests (Swift Testing), 54 XCTest-Fälle; `EVEStaticDataKit` 13 Tests; natives `xcodebuild build` und `xcodebuild test` (Debug, unsigniert) `BUILD SUCCEEDED`, `TEST SUCCEEDED` mit 785 Tests. Lauf auf dem Arbeitsbaum mit den uncommitteten DB7/DB8-Änderungen der parallelen Sitzung.
  - Isolierte Debug-App (eigener Datenordner und Preferences, ohne Hintergrunddienste, ohne SDE, Steuerung nur per PID über Bedienungshilfen): In „Daten & Einstellungen“ steht neben dem Beispiel „Tritanium“ der Button „Bestandsverlauf“; der Klick öffnet den gemeinsamen Verlauf als Sheet mit dem Leerzustand „Für dieses Item gibt es noch keinen gespeicherten Bestandspunkt.“; „Schließen“ schließt ihn.
- **Offen:** Sichtprüfung mit echten Daten in Handel, Lagerverkauf-Abgleich, Planer (Disclosure-Köpfe), Reaktionskarten, Popover „Nettowert“ und im Logbuch-Editor (Verlauf über dem Sheet) nicht durchgeführt, weil die isolierte App ohne SDE keine Items zeigt. Eigentümerabnahme ausstehend.
- **Commit:** Am 09.11.2026 auf Auftrag committet, nicht gepusht. Die zuvor uncommitteten DB7/DB8-Nachträge der parallelen Sitzung liegen davor im eigenen Commit `320da12`; dabei wurde die Leerzeile am Ende von ACCEPTANCE.md entfernt.

## 09.11.2026: Hammer „Im Planer bauen“ neben jedem baubaren Item

- **Auftrag:** Eigentümer: Neben jedem verlinkten Item, das gebaut werden kann (keine Rohstoffe), soll ein Hammer stehen, der in den Planer springt und das Item dort einsetzt: T1 mit ME 10, T2 und T3 mit ME 3 / TE 2; Runs trägt der Benutzer ein. Rückfragen beantwortet (siehe DECISIONS.md, 09.11.2026): T1 TE 20, Hinzufügen-Feld vorbelegen und Runs leer lassen, manuelle Suche mit denselben Vorgaben, Faction/Storyline/Sonstige 0/0, Reaktionsprodukte und Blaupausen-Namen dazu, Planer selbst ohne Hammer, Reihenfolge Kurve · Hammer, Regel in AGENTS.md. Nach Auswertung des aktiven SDE nachgefragt: Produkte ohne Meta-Gruppe und Tech-Level wie T1, Structure Tech I/II/Faction wie T1/T2/Faction. Begonnen erst nach dem Commit der Historie-Sitzung (`4305a4f`).
- **Ergebnis:**
  - Core: neu `PlannerBuildPreset.swift` mit `PlannerBuildEfficiencyPreset` (Vorgabe je Meta-Gruppe/Tech-Level, Reaktion gesperrt) und `PlannerBuildTarget`. `SQLiteStaticCatalog.plannerBuildTargets()` bildet sichtbare Type-IDs auf das gebaute Produkt ab (Produkt → sich selbst, Blaupause/Formel → Produkt; Filter von `productionDefinition` ohne Invention; Cache je Katalogdatei); `plannerBuildTarget(displayedTypeID:)` liefert englischen SDE-Namen, Output je Run und Vorgabe. Im aktiven SDE 3632936 bekommen damit 4.054 Fertigungs- und 119 Reaktionsprodukte (samt ihren Blaupausen und Formeln) einen Hammer.
  - App: neu `PlannerBuildLink.swift` mit `PlannerBuildRouter`, `PlannerBuildButton`, `PlannerAdderPreselection` und `PlannerProductAdderSelectionDefaults`. `EVEItemText` zeigt den Hammer hinter dem Kurvensymbol (`showsPlannerBuild`); Handel, Marktbestand und Reaktionskarten setzen ihn selbst hinter ihr Kurvensymbol; die Suchergebnisse des Planer-Produktsuchers sind ausgenommen. `ContentView` hält den Router (Index aus `RuntimeState.plannerBuildTargetIndex`, geladen in `refreshActiveBuild()` und beim Fensterstart), entfernt ihn im Planer und navigiert über `ProfileNavigationGuard`. `PlannerView` löst das Ziel auf und belegt `PlannerManufacturingProductAdder` vor: Runs leer mit Fokus, ME/TE nach Vorgabe, bei Reaktionen gesperrt mit Hinweis; Fehlerfälle mit eigener Meldung. Die manuelle Suche nutzt dieselbe Vorgabe (T3 jetzt 3/2, Faction 0/0).
  - Fehler aus der Sichtprüfung behoben: Der erste Entwurf schloss mit `@Environment(\.dismiss)` eine vermeintliche Präsentation und schloss damit im Hauptfenster das Fenster selbst. Jetzt schließen Sheets und Popovers eines Bereichs mit dem Bereichswechsel, `ContentView` schließt das Konsolidierungs-Sheet, und nur der Bestandsverlauf reicht sein `dismiss` über `plannerBuildClosesPresentation` weiter.
  - Planer-Info: Erklärung „Produktliste“ in `PlannerFlowGuide.swift` um den Hammer ergänzt, beide `Localizable.strings` nachgezogen (neue Schlüssel für Button, Hinweis, Meldungen, Suchtext). Regel in AGENTS.md („Bauen im Planer je Item“), PRODUCT.md (Itemdarstellung, geführte Produktauswahl), ITEM_PRESENTATION.md, ARCHITECTURE.md, DECISIONS.md, ACCEPTANCE.md. Neue Dateien in SwiftPM und `EVENexusSimple.xcodeproj` eingetragen. Rechenregeln, Persistenz, UserDefaults und Schemas unverändert; `ManufacturingOpportunityProductionClass` und die Hub-Chancen unverändert.
- **Prüfung:**
  - Neu: `PlannerBuildLinkTests` (7 Tests: Router, Sichtbarkeit per Breitenmessung, Vorbelegung, einzige Öffnen-Stelle, kein Fenster-`dismiss`, Übersetzungen und deren Verwendung im Code), `PlannerBuildPresetTests` (4 Tests), in `SQLiteStaticCatalogTests` 2 Tests (Auswahl der Type-IDs inkl. erfundener T2-BPC, Rohstoffe, unveröffentlichter und unvollständiger Blaupausen; Name, Output und Vorgabe).
  - `swift test` grün: 155 und 791 Tests (Swift Testing), 54 XCTest-Fälle; `EVEStaticDataKit` 13 Tests; natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 791 Tests; `plutil -lint` für beide `Localizable.strings` und `project.pbxproj`; `check_planner_guide.py --self-test` sowie die Regel gegen den Arbeitsbaum (Planer-Quelle geändert, Guide mitgeändert: kein Verstoß); `git diff --check`.
  - Isolierte Debug-App (eigener Datenordner mit Kopie des öffentlichen SDE, eigene Preferences, ohne Hintergrunddienste, Steuerung nur per PID über Bedienungshilfen): Reaktionskarten zeigen Kurve und Hammer; der Hammer öffnet „2 Produkte“ mit „Isotropic Neofullerene Gamma-9“, leerem Runs-Feld, gesperrtem ME/TE 0/0 und deutschem Hinweis; im Planer kein Hammer. Hammer im Kopf des Bestandsverlaufs: Sheet schließt, Hauptfenster bleibt und zeigt den Planer. 5 Runs ergeben die Zeile `Isotropic Neofullerene Gamma-9 100 0 0`.
- **Offen:** Sichtprüfung mit echten Charakterdaten (Baupläne, Dashboard-Jobs, Hub-Chancen, Handel, Popover „Nettowert“, Wissenschaftsaufträge, Logbuch-Editor) und eines T1-/T2-Fertigungsprodukts nicht durchgeführt, weil die isolierte App ohne Benutzerdaten dort keine Items zeigt; die Vorgaben sind per Test abgedeckt. Fokus im Runs-Feld nur über den Code gesetzt, nicht sichtbar bestätigt (Fenster im Hintergrund). Eigentümerabnahme ausstehend.
- **Commit:** Am 09.11.2026 auf Auftrag committet, nicht gepusht.

## 09.11.2026: Planer – Absturz beim Aufklappen aller Verkaufswege (Debug-Stack)

- **Auftrag:** Eigentümer: Absturz im Planer bei Reaktionen, Xcode-Debug hält mit `EXC_BAD_ACCESS (code=2)` in `Panel.init` an. Screenshot: Einzelprodukt Plasmonic Metamaterials, Schritt 4 „Kosten“, Bereich „Alle Verkaufswege im Detail“.
- **Ursache:** Kein Reaktionsfehler, sondern ein Stapelüberlauf des Hauptthreads (`___chkstk_darwin`, „Thread stack size exceeded“) im unoptimierten Debug-Build. Ein `IndustryPlanSnapshot` ist inline 17.216 Byte groß, `PlannerView` 55.592 Byte, der Typ von `PlannerView.body` 117.880 Byte, weil alle Schritte inline darin stecken. Debug legt von jedem verschachtelten View-Wert mehrere Kopien auf den Stack. Beim Aufklappen baut ein Plan mit einem Produkt die Szenarioübersicht (neun Karten plus Allianzkarte) inline unter `body` → `plannerStepContent` → `plannerResultStep` → `saleDetailsSection` → `salePanels` → `plannerSaleScenarioPanel`; dort reichen die 8 MB nicht mehr. Pläne mit mehreren Produkten nutzen das eigene View `PlannerProductEconomicsPanel` und waren nicht betroffen. Kurvensymbol und Hammer der beiden vorigen Einträge haben `EVEItemText` vergrößert; ob erst sie die Grenze überschritten haben, ist nicht nachgemessen. Ob ein Release-Build betroffen ist, ist nicht geprüft.
- **Ergebnis:** Neu `DeferredViewBody` (in `PlaceholderViews.swift`): speichert nur die Inhalts-Closure, SwiftUI wertet den Inhalt in einem eigenen Body-Durchlauf aus. Damit gebaut: Schrittinhalt und historischer Plan in `PlannerView.body`, die Szenarioübersicht in `salePanels`, jede Szenariokarte (`saleScenarioPreview` → `saleScenarioCard`) und die Allianzkarte. `PlannerView.body` sinkt auf 4.344 Byte. Darstellung, Rechenregeln, Persistenz, UserDefaults und Schemas unverändert; PRODUCT.md beschreibt das Verhalten bereits richtig und bleibt unverändert. Regel in ARCHITECTURE.md (SwiftUI-Abschnitt). Planer-Info: Ablauf, Eingaben, Regeln und Ergebnisse unverändert, `PlannerFlowGuide.swift` nicht geändert; ein Commit braucht deshalb „Planer-Info: geprüft, keine Änderung nötig“.
- **Prüfung:**
  - Reproduktion mit einem temporären, nicht eingecheckten Test: `PlannerView` mit dem synthetischen Golden-Master-Plan (ein Produkt mit Reaktionsvorprodukt) in `NSHostingController`, eigener Datenordner, eigene Preferences-Suite, ohne Hintergrunddienste; „Alle Verkaufswege im Detail“ über einen vorübergehend auf `true` gesetzten Startwert geöffnet. Ohne Korrektur stürzt der Testprozess ab mit demselben Stack wie in Xcode (`EXC_BAD_ACCESS` code 2, `___chkstk_darwin` in `closure #1 in plannerSaleScenarioPanel` → `Panel.init` → … → `PlannerView.body.getter`). Mit Korrektur besteht der Test, die Momentaufnahme zeigt die Übersicht mit allen Karten, markierter Auswahl und Allianzkarte. Startwert und Test danach zurückgenommen.
  - Neu `PlannerViewStackBudgetTests` (3 Tests): `PlannerView.Body` unter 16 KB, `DeferredViewBody` speichert nur die Closure, mehrteiliger Inhalt hat dieselbe Höhe wie inline.
  - Isoliert (eigener Scratch-Pfad, Datenordner und Preferences-Suite, ohne Hintergrunddienste), Swift 6.4.2 unter macOS 27.2: `swift test` grün mit 158 und 791 Tests (Swift Testing) und 54 XCTest-Fällen; `EVEStaticDataKit` 13 Tests; natives `xcodebuild build` `BUILD SUCCEEDED` und `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 791 Tests; `swift-format lint --strict`: neue Testdatei ohne Befund, in `PlaceholderViews.swift` keine neuen Befunde gegenüber `HEAD`; `check_planner_guide.py --self-test` ok; `git diff --check` fehlerfrei.
- **Offen:** Prüfung im Xcode-Debug mit echten Daten (Plasmonic Metamaterials, Schritt 4, Aufklappen) durch den Eigentümer. Schritt 5 „Anpassen“ und historische Pläne sind über denselben Mechanismus abgesichert, aber nicht eigens mit aufgeklappten Details reproduziert.
- **Commit:** Am 09.11.2026 auf Auftrag committet, nicht gepusht.

## 09.11.2026: Push und CI-Lauf mit `76e5791`

- **Auftrag:** Eigentümer: `main` nach `origin` pushen und den CI-Lauf auswerten.
- **Ergebnis:** Push ohne Force von `427d45a` auf `76e5791`. Damit sind auch `320da12`, `4305a4f` und `0a19949` auf `origin/main`; die Vermerke „nicht gepusht“ in den drei Einträgen oben galten bis zu diesem Push. Lauf `42699039095` (`macos-15`, Swift 6.1.2) ist grün: Planer-Info-Prüfung ok, 949 Swift-Testing-Tests und 54 XCTest-Fälle ohne Fehler. Darunter `PlannerViewStackBudgetTests` (3 Tests) sowie erstmals unter macOS 15 `PlannerBuildLinkTests`, `PlannerBuildPresetTests` und `MarketStockHistoryLinkTests`. Drei Tests sind wie vorgesehen übersprungen (Real-SDE-Paket, Real-SDE-Vergleich, 90-Tage-Messung). PROJECT_STATE: Git-Stand und der Abschnitt zum Planer-Absturz nachgezogen; der veraltete Hinweis auf uncommittete DB7/DB8-Nachträge ist entfernt (seit `320da12` committet).
- **Prüfung:** `gh run view 42699039095 --log` ausgewertet.
- **Offen:** Prüfung der Absturzkorrektur im Xcode-Debug mit echten Daten und Eigentümerabnahme. Dieser Nachtrag ist beim Schreiben nicht committet.

## 09.11.2026: Planer – Markt-BPO ohne BPC-Verträge mit vollem Marktpreis

- **Auftrag:** Eigentümer-Screenshot (Tengu, Schritt 4): BPC/BPO, Produktionskosten, Kosten pro Item und alle Verkaufsszenarien „nicht verfügbar“, Warnung „8 produzierte Blueprint-Quellen haben keine zuordenbaren Beschaffungskosten“. Ursache: Eine noch zu kaufende BPO ohne Umlage wurde nur über öffentliche BPC-Verträge bewertet; ohne solche Verträge (T3-Bauteile, unvollständiger Vertragsindex) blieb die Quelle ungeklärt und sperrte alle Summen. Eigentümerentscheidung: Eine Markt-BPO ohne BPC-Verträge zählt einmal mit ihrem vollen Marktpreis; Vertrags-BPOs bleiben bei der bisherigen Regel.
- **Ergebnis:** `ProductionTreeBlueprintCostChoice.marketBPOPrice` und Quelle `purchasedMarketBPOFullPriceSource`; der Planer setzt den Preis der gewählten Sell Order des Versorgungsplans (`capitalPurchaseCost`), sonst die günstigste Main-Hub-Sell-Order, die Neuberechnung in `RuntimeState` ebenso. Reihenfolge: eingetragene Umlage, BPC-Vertragswert, voller Marktpreis. Reaktionsformeln unverändert. Neuer Test `marketBPOWithoutBPCContractsCountsAtFullMarketPrice`. PRODUCT.md, Planer-Info („Blueprint-Quelle wählen“) und beide `Localizable.strings` nachgezogen.
- **Bewusst nicht gelöst:** Eine Tengu-Blaupause aus Reverse Engineering oder eine externe BPC ohne Markt-BPO braucht weiterhin einen eingetragenen Betrag; solche Quellen können die Summen weiter sperren.
- **Prüfung:** `swift test` (isolierter Scratch-Pfad) grün mit 792 Core- und 158 App-Tests (Swift Testing); ein erster Lauf scheiterte an `PlannerFlowGuideTests.explanationsStayShort` (Text über 180 Zeichen), danach Text gekürzt. `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED` mit 792 Tests, gelaufen vor der rein textlichen Kürzung des Planer-Info-Satzes. `check_planner_guide.py` ok, `git diff --check` fehlerfrei. `EVEStaticDataKit` nicht betroffen, nicht erneut getestet.
- **Offen:** Prüfung im Xcode-Debug mit echten Daten (Tengu, Schritt 4) und Eigentümerabnahme. Nicht committet.

## 09.11.2026: Bestandsverlauf – Hub-Ansichten

- **Auftrag:** Eigentümer-Screenshot (Atmospheric Gases): Ansichten je Hub ergänzen, die Sell-Bestand, Buy-Nachfrage und niedrigsten Sell-Preis nur für den gewählten Hub zeigen; gilt für alle Bestandsverlauf-Diagramme. Rückfrage geklärt: Segmente im Schalter „Anzeigen“, drei Diagramme untereinander.
- **Ergebnis:** `MarketStockItemDetailView` mit `MarketStockChartSelection` (Kennzahl über alle Hubs oder ein Hub). Die Hub-Ansicht zeichnet je Kennzahl ein eigenes Diagramm mit eigener Werteachse, ohne Legende; Hover setzt den gemeinsamen Zeitpunkt in allen drei. Daten, Lücken- und Hover-Regeln unverändert. Da alle Bereiche dieselbe Verlaufsansicht öffnen, gilt es überall. PRODUCT.md nachgezogen; keine neuen Übersetzungen nötig (Hub- und Kennzahlnamen bestehen).
- **Prüfung:** `swift build` und `swift test` grün (792 Core-, 158 App-Tests); natives `xcodebuild build` (Debug, unsigniert) `BUILD SUCCEEDED`; `git diff --check` fehlerfrei. Kein eigener Test für die reine Ansicht; `xcodebuild test` und `EVEStaticDataKit` (nicht betroffen) nicht erneut gelaufen.
- **Offen:** Sichtprüfung mit echten Hub-Daten (die isolierte App hat keine Hub-Historie) und Eigentümerabnahme. Nicht committet.
- **Nachtrag (Eigentümer-Screenshot):** Der Schalter mit sechs Segmenten war breiter als das Sheet und schob den Inhalt nach links aus dem Fenster. Entscheidung des Eigentümers: zwei Zeilen „Alle Hubs“ (Kennzahlen) und „Ein Hub“ (Hubs), eine gemeinsame Auswahl, genau ein Segment aktiv. Neue Übersetzungen „All hubs“/„One hub“ in beiden `Localizable.strings`.
  Geprüft nach dem Nachtrag: `swift build`, `swift test` (792 + 158 Tests) und `xcodebuild build` grün, `git diff --check` fehlerfrei. Sichtprüfung der neuen Anordnung mit echten Daten offen.

## 10.11.2026: Verkaufsbelege – Verkäufe erkennen und mit einem Klick zuordnen

- **Auftrag:** Eigentümer: Belegsystem weiter automatisieren, Eintragung und manuelle Zuordnung erleichtern; ein per Vertrag für 6,2 Mrd. ISK verkaufter Rhea war nicht auswählbar. Vorab geprüft und entschieden: Das Belegsystem bleibt (keine Entfernung). Entscheidungen per Rückfrage: Vorschlag mit Ein-Klick-Bestätigung; Quellen Vertrag, Markt und ISK-Überweisung; bei mehreren Produktionen die älteste zuerst.
- **Ursache Rhea:** Der Dialog las nur `lastCharacterSync` (ein Charakter, nur im Arbeitsspeicher, nur frisch). Der Verkauf lag gespeichert im Handelslogbuch-Journal als `contract_price` mit `contract_id`, nicht als Spende.
- **Ergebnis:** `ProductionSaleDetector` (Core, rein) erkennt Verkäufe aus den gespeicherten Wallet-Daten aller Charaktere. `SoldContractItemSyncService` lädt Vertragsinhalte bezahlter Verträge; `TradeLogbookStore` Schema 4 (Tabelle `wallet_contract_items`, Party-IDs im Journal, additiv). `ConsolidationController.assignSales` ordnet in einem Speicherschritt zu; `removeAllocation` nimmt zurück und stellt die gesicherten manuellen Werte wieder her. Dialog neu in `ProductionSaleReceiptsView.swift` mit sortierbaren Tabellen; Toolbar-Knopf mit Zahl der Vorschläge. `TradeWalletReconciler` überspringt Units, die einer Produktion zugeordnet sind. Bestehende Zuordnungsregeln (centgenau, Überverkaufsschutz, Belegmodus) unverändert.
- **Abweichung vom Plan:** Der Vertragsinhalt wird nach der Charaktersynchronisierung über die Vertrags-ID aus dem gespeicherten Journal geladen (letzte 30 Tage, höchstens 50), nicht innerhalb von `PrivateContractSyncService`; dessen gespeicherter Snapshot bleibt unverändert. Der Sammelknopf heißt „Alle Vorschläge übernehmen“. Zusätzlich: nicht zugeordnete manuelle Altbelege werden gelistet und sind verwerfbar.
- **Prüfung:** `swift test` grün (801 Core-, 159 App-Tests), `EVEStaticDataKit` 13 Tests grün, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`, `Scripts/check_planner_guide.py HEAD` ok. Neue Tests: `ProductionSaleDetectorTests`, Rücknahme in `ConsolidationTests`, Schema 4 und Reconciler in `TradeLogbookTests`, Vertragsitems in `ESIClientTests`, Ein-Klick und Rücknahme in `ConsolidationPersistenceTests`. Sichtprüfung in der isolierten App (per PID, synthetische Daten, Hintergrunddienste aus): Knopf „Verkaufsbelege (2)“, beide Listen, „Alle Vorschläge übernehmen“ und „Zurücknehmen“; die Buchzeilen zeigten danach wieder die vorherigen Werte.
- **Offen:** Live-Abnahme mit echten Daten (Doniition synchronisieren, Rhea-Vertrag erscheint als Vorschlag) und Eigentümerabnahme. Nicht in der App geprüft: Englisch, manueller Beleg, „Verwerfen“, Liste „Item nicht erkannt“ bis zum Übernehmen. Ältere Verträge, deren Inhalt ESI nicht mehr liefert, bleiben „Item nicht erkannt“. Verkaufssteuer/Broker bei Vertragsverkäufen unverändert.
- **Commit:** Am 10.11.2026 auf Auftrag committet, nicht gepusht.

## 13.11.2026: Reaktionsgeschwindigkeit – Analyse und Prompt-Reihe O1–O9

- **Auftrag:** Eigentümer: alle Abläufe beschleunigen, ohne Daten zu verlieren; zuerst das Dashboard (am langsamsten, ruckeliges Scrollen), dann Main- und Home-Hub-Chancen (lange Wartezeit nach dem Klick); klären, ob ESI die Ursache ist. Per Rückfrage entschieden: Das Dashboard ruckelt auch in Ruhe; gemessen wird mit den echten Daten (Eigentümer startet den Debug-Build, die Sitzung zeichnet nur auf); freigegeben sind mehr Arbeitsspeicher, kleine Optik-Vereinfachungen, Runs/ME/TE erst bei Klick als Feld und ein späterer Schema-Schritt; Lieferform ist eine Prompt-Reihe.
- **Ergebnis:** `Documentation/GESCHWINDIGKEIT_2026-11-13.md` mit Befunden, 27 Maßnahmen (T0–T26), vier offenen Eigentümerentscheidungen und den Prompts O1–O9. Kernaussagen: Beim Öffnen der Hub-Chancen lädt die App kein Orderbuch, die Wartezeit entsteht lokal; stärkster Kandidat ist das Nachrechnen der ME/TE-Annahmen auf dem Hauptthread bei jedem Neuzeichnen. Beim Dashboard sprechen Schatten über ganzen Panel-Inhalten, das Laufband und viele Einzelteile je Name für Darstellungslast. App-weit fällt die Lokalisierung ohne Cache auf. Verweise in ROADMAP, PROJECT_STATE und PRODUCT (nur der Link) ergänzt.
- **Nebenbefund:** Das Dashboard-Top-5 rechnet mit ME 0/TE 0, die Hub-Tabelle mit den ME/TE-Annahmen; als Eigentümerentscheidung in PROJECT_STATE eingetragen, nicht geändert.
- **Prüfung:** Nur statische Durchsicht auf HEAD `b57accd`. Kein Swift geändert, deshalb weder `swift test` noch `xcodebuild` noch `EVEStaticDataKit` gelaufen; nichts gebaut, nichts gemessen, nichts live geprüft. Zeilenangaben gegen den Stand geprüft, `git diff --check` fehlerfrei. Planer-Info: nicht betroffen.
- **Offen:** O1 (Messung mit dem Eigentümer) und alle weiteren Prompts; die vier Eigentümerentscheidungen.
- **Commit:** Am 13.11.2026 auf Auftrag committet, nicht gepusht.

## 13.11.2026: Reaktionsgeschwindigkeit O1 – Messpunkte und Debug-Schalter

- **Auftrag:** Prompt O1 aus `Documentation/GESCHWINDIGKEIT_2026-11-13.md`: messen, ohne Verhalten zu ändern.
- **Ergebnis:** Messzeilen `dashboard.body`, `dashboard.identities`, `dashboard.wallet-portfolio`, `dashboard.wealth-history`, `hub.open` (Phasen je Besuch und Rolle, Projektionen mit Hintergrund- und Hauptthread-Dauer), `hub.visible-candidates`, `hub.invention`, `hub.contract-references`. Nur im Debug-Build: `EVE_NEXUS_PERF_DISABLE=shadows,ticker,tooltips` für den A/B-Vergleich der Darstellung; Name ohne Rückfrage nach dem Muster der vorhandenen Variablen gewählt. Rechenregeln, Daten und Optik ohne Variable unverändert. PRODUCT.md und Abschnitte 8 und 10 des Dokuments nachgezogen.
- **Prüfung:** `swift test` grün (801 Core-, 159 App-Tests, XCTest-Suiten mit neun Rendertests samt neuem Schaltertest), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`. Planer-Info: geprüft, keine Änderung nötig (in `RuntimeState.swift` nur zwei Stoppuhren für die Hub-Chancen).
- **Offen:** Messzeilen und Schalter sind noch in keiner laufenden App gelesen oder angesehen. Die Messung mit den echten Daten des Eigentümers (Läufe 1–5) steht aus. Nicht committet.

## 13.11.2026: Reaktionsgeschwindigkeit O1 – erste Messung mit echten Daten

- **Auftrag:** Messung aus Prompt O1; der Eigentümer bediente den Xcode-Debug-Build (PID 1597), aufgezeichnet wurden Messprotokoll, `sample` und `top`, die App wurde nicht bedient.
- **Ergebnis (live gemessen, Debug-Build):** Beim Dashboard-Scrollen ist der Hauptthread zu 89–99 % belegt, 44–63 % davon in `NSHostingView.layout()` → `minSize()` mit vollständigem Vermessen der Seite; `dashboard.body` läuft dabei nicht. WindowServer 45–58 % CPU, solange das Dashboard sichtbar ist, sonst 6–25 %. Hub-Chancen: erste Tabelle nach 4,2–4,9 s, einmal 9,7 s; die Projektion ist kurz (126–221 ms, einmal 1,2 s), die Wartezeit liegt im belegten Hauptthread davor. `hub.contract-references` 4,1 s, `hub.invention` 11,4 s. Die Sprachdatei wird wiederholt geparst (3–11 % des Hauptthreads). Die Annahme H1 der Durchsicht ist widerlegt; neu ist Maßnahme T27 (Fenster-Mindestgröße ohne Vermessen des Inhalts). Einzelheiten in Abschnitt 10 des Dokuments.
- **Eindruck des Eigentümers:** Die gemessenen Wartezeiten passen, auch die 9,7 s; der Hub-Bereich ist insgesamt langsam.
- **Offen:** A/B-Lauf mit `EVE_NEXUS_PERF_DISABLE`, Auslöser der Accessibility-Abfrage, Wirkung von T27 (nur Annahme). Nicht committet.

## 13.11.2026: Reaktionsgeschwindigkeit O1 – A/B-Lauf ohne Laufband

- **Ergebnis (live gemessen, je Variante ein Lauf):** Mit `EVE_NEXUS_PERF_DISABLE=ticker` ist der Hauptthread beim Dashboard-Scrollen zu 14–31 % belegt statt zu 89–99 %, `NSHostingView.layout()` 3–8 % statt 44–63 %, WindowServer 21–42 % statt 45–58 %. Eindruck des Eigentümers: deutlich flüssiger. Das Mineral-Laufband ist damit die Hauptursache des Ruckelns im Dashboard; der Mechanismus ist nicht belegt. Im Dokument (Abschnitt 10) eingetragen, T4 rückt in O2 nach vorn.
- **Offen:** Lauf mit `shadows`; Ursache der Last in den Hub-Chancen. Nicht committet.

## 13.11.2026: Reaktionsgeschwindigkeit O1 – A/B-Lauf ohne Schatten, Abschluss

- **Ergebnis (live gemessen, ein Lauf):** Mit `EVE_NEXUS_PERF_DISABLE=shadows` braucht der WindowServer in Ruhe 36–44 % statt 50–68 %, beim Scrollen 35–51 %; der Hauptthread bleibt beim Scrollen zu 53–95 % belegt. Die Schatten kosten grob 10–15 Prozentpunkte im Bildaufbau, das Laufband wirkt deutlich stärker. O1 ist damit abgeschlossen; der Vorschlag zur Reihenfolge steht in Abschnitt 10 des Dokuments.
- **Nicht gemacht:** A/B-Lauf `tooltips`; eigene Messpunkte für Lager, Marktbestand und Nettowert. Der Eindruck des Eigentümers zum Schatten-Lauf fehlt.
- **Offen:** Mechanismus hinter dem Laufband, Ursache der Hauptthread-Last in den Hub-Chancen, Auslöser der Accessibility-Abfrage. Nicht committet.

## 13.11.2026: Reaktionsgeschwindigkeit O2 – Laufband, Schatten, Layout-Cache

- **Auftrag:** Prompt O2 aus `Documentation/GESCHWINDIGKEIT_2026-11-13.md`.
- **Ergebnis:** T4: innere `NSHostingView` des Mineral-Laufbands ohne Größenbedingungen, kein erzwungenes Layout bei unverändertem Inhalt. T1: Panel-Schatten an der Hintergrundform; nicht bitgleich (bisher schwacher Schatten auch um Schrift, Abweichung höchstens 6 von 255 hell, 2 dunkel), vom Eigentümer auf Rückfrage freigegeben; Rendertest auf Toleranz 8 umgestellt. T8: Layout-Cache in `DashboardCardLayout`. Rechenregeln und Daten unverändert. PRODUCT.md und Dokument nachgezogen.
- **Prüfung:** `swift test` grün (801 Core-, 159 App-Tests, XCTest-Suiten), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`. Planer-Info: nicht betroffen (keine Planer-Quelle geändert).
- **Offen:** Nicht in der App angesehen. Nachmessung mit echten Daten und Sichtabnahme durch den Eigentümer; ob T4 die Ursache aus O1 behebt, ist bis dahin eine Annahme. T2, T3, T5 nicht begonnen. Nicht committet.

## 13.11.2026: Reaktionsgeschwindigkeit O2 – Nachmessung

- **Ergebnis (live gemessen, ein Lauf, neuer Debug-Build):** Hauptthread beim Dashboard-Scrollen 56–84 % statt 89–99 %, `NSHostingView.layout()` 29–32 % statt 44–63 %; das mehrfache Vermessen der Karten (T8) ist fast verschwunden. Die Änderung am Laufband (T4) behebt die Ursache nicht: Die Seite wird weiter je Scroll-Schritt neu vermessen, der Auslöser ist nicht belegt. Wirkung der Schattenänderung am WindowServer nicht belegt.
- **Offen:** Entscheid 2 zum Laufband, Eindruck und Sichtabnahme des Eigentümers. Nicht committet.

## 13.11.2026: Reaktionsgeschwindigkeit O2 – Laufband als SwiftUI-Ansicht

- **Auftrag:** Eigentümerentscheid nach der Nachmessung: Laufband neu bauen, sonst statische Zeile.
- **Ergebnis:** Mineral-Laufband ohne AppKit-Einbettung (`TimelineView` und `offset`), alte `NSViewRepresentable`-Fassung entfernt; PRODUCT.md und Dokument nachgezogen.
- **Prüfung:** `swift test` grün (801 Core-, 160 App-Tests, XCTest-Suiten), `EVEStaticDataKit` 13 Tests, `xcodebuild test` `TEST SUCCEEDED`.
- **Offen:** Nicht in der App angesehen und nicht gemessen; Nachmessung und Sichtabnahme durch den Eigentümer. Nicht committet.

## 13.11.2026: Reaktionsgeschwindigkeit O2 – Nachmessung des SwiftUI-Laufbands

- **Ergebnis (live gemessen, ein Lauf):** Mit dem SwiftUI-Laufband ist der Hauptthread dauerhaft zu 98–99 % belegt, die App braucht 47–76 % CPU auch in Ruhe (vorher 0–3 % in Ruhe); `NSHostingView.layout()` 21–40 %. Eindruck des Eigentümers dagegen: flüssiger, Laufband wie gewohnt, Namen anklickbar, Panels wie vorher. Erkenntnis: Jede SwiftUI-Aktualisierung des Fensters löst das Vermessen der ganzen Seite aus; die AppKit-Einbettung war nicht die Ursache. Ein Lauf um 23:02 Uhr wurde verworfen.
- **Zwischenstand im Code:** Kurzzeitig auf die statische Zeile umgebaut und wieder auf das getestete SwiftUI-Laufband zurückgestellt; `swift test` danach grün (801 Core-, 160 App-Tests). `xcodebuild test` und `EVEStaticDataKit` nach dem Zurückstellen nicht erneut gelaufen.
- **Offen:** Entscheidung des Eigentümers (SwiftUI-Laufband, statische Zeile oder zuerst T27). Nicht committet.

## 13.11.2026: Reaktionsgeschwindigkeit – Versuch zu T27 nicht bestätigt

- **Auftrag:** Eigentümerentscheid: vor der Entscheidung zum Laufband T27 versuchen (Fenster-Mindestgröße ohne Vermessen des Inhalts).
- **Ergebnis:** Ein temporärer Testaufbau (wieder entfernt) zeigte bei sechs Rahmenvarianten keinen Unterschied in der Layoutzeit und stellte das teure Vermessen der echten Seite nicht nach. Die Probe der echten App zeigt, dass beim SwiftUI-Laufband je Bild ein vollständiger Fensterdurchlauf läuft (Aktualisieren und Zeichnen 24 %, Mausbereiche 17–20 %), nicht die Mindestgröße. T27 entfällt; kein Code dafür geändert.
- **Offen:** Entscheidung zum Laufband (seltener aktualisieren oder statische Zeile). `xcodebuild test` und `EVEStaticDataKit` seit dem Zurückstellen des Laufbands nicht erneut gelaufen. Nicht committet.

## 13.11.2026: Dashboard – Mineralienpreise als festes Raster statt Laufband

- **Auftrag:** Eigentümerentscheid nach den Messungen: keine Bewegung, kein Scrollen; bei zu wenig Breite eine weitere Zeile.
- **Ergebnis:** `DashboardMineralTicker` ist ein statisches, umbrechendes Raster; Laufband (zuletzt SwiftUI-Fassung), Phase samt Test und Messschalter `ticker` entfernt. Inhalt je Mineral unverändert. PRODUCT.md und Dokument nachgezogen.
- **Prüfung:** `swift test` grün (801 Core-, 159 App-Tests, XCTest-Suiten), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`. Planer-Info: nicht betroffen.
- **Offen:** Nicht in der App angesehen, nicht gemessen; Nachmessung und Sichtabnahme durch den Eigentümer. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit O2 – Nachmessung des statischen Rasters

- **Ergebnis (live gemessen, ein kurzer Lauf):** Beim Dashboard-Scrollen ist der Hauptthread zu 17 % belegt (vor O2 89–99 %), `NSHostingView.layout()` 3 %, App-CPU 16–30 % statt 43–78 %. WindowServer weiter 34–49 %; Ursache nicht untersucht. Zuordnung von Ruhe und Scrollen nach CPU-Verlauf, nicht belegt.
- **Offen:** Eindruck und Sichtabnahme des Eigentümers. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit O1 und O2 – Abnahme und Commit

- **Eigentümer:** Dashboard mit statischem Preisraster „passt“; Einzelpunkte nicht einzeln bestätigt.
- **Commit:** Am 14.11.2026 auf Auftrag committet, nicht gepusht. Die lokale Änderung am Xcode-Schema (`EVE_NEXUS_PERF_DISABLE`, deaktiviert) ist nicht enthalten.
- **Offen:** T2, T3, T5; Hub-Chancen (O5, O6), Lokalisierung (O4); WindowServer-Last im Dashboard nicht untersucht.

## 14.11.2026: Reaktionsgeschwindigkeit O4/T9 – Lokalisierung ohne wiederholtes Einlesen

- **Auftrag:** Eigentümer: T9 aus `Documentation/GESCHWINDIGKEIT_2026-11-13.md`.
- **Ergebnis:** `AppLanguage` hält Sprach-Bundle und `Locale` je Sprache; bisher wurde das Bundle je Aufruf erzeugt und wieder freigegeben, wodurch `Localizable.strings` wiederholt geparst wurde (O1: 3–11 % des Hauptthreads). Texte, Formate und sofortiger Sprachwechsel unverändert. PRODUCT.md und Dokument nachgezogen.
- **Prüfung:** `swift test` grün (801 Core-, 160 App-Tests, XCTest-Suiten), `EVEStaticDataKit` 13 Tests. Planer-Info: nicht betroffen.
- **Nachtrag:** `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`.
- **Offen:** Nicht in der App angesehen, Sprachwechsel zur Laufzeit nicht bedient, nicht gemessen. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit O4/T9 – Nachmessung ohne Wirkung, Ursache in SwiftUI

- **Ergebnis (live gemessen, ein Lauf, nur Hub-Chancen):** Das Einlesen der Übersetzungstabelle liegt weiter bei 3–9 % des Hauptthreads; T9 hat es nicht beseitigt. Die Aufrufkette zeigt die Ursache: SwiftUI löst jeden `Text` mit Schlüssel über `localizedAttributedStringForKey:…localization:` für die Sprache der Umgebung auf und liest die Tabelle dabei je Auflösung neu ein. T9 bleibt als unschädliche Vereinfachung; neue Maßnahme T28 (Bundle-Sprache an die App-Sprache binden) im Dokument, offen und mit Eigentümerentscheid.
- **Offen:** T28; Dashboard und Sprachwechsel zur Laufzeit in diesem Lauf nicht bedient. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit – Umgebungs-Locale auf SwiftUIs schnellem Textweg (T29)

- **Auftrag:** Eigentümer: zuerst die Hub-Chancen untersuchen.
- **Befund:** Beim Scrollen der Hub-Tabelle kostet das Anlegen und Vermessen neuer Zeilen den Hauptthread; 8–12 % davon ist die Textauflösung von SwiftUI mit erneutem Einlesen der Sprachdatei. Ein temporärer Test (wieder entfernt) zeigt: 300 Texte mit Schlüssel brauchen 0,024 s ohne oder mit Systemlocale, aber 1,07 s mit `\.locale` = `de`.
- **Ergebnis:** `AppLanguage.environmentLocale` nutzt die Systemlocale, wenn App- und Systemsprache übereinstimmen und das Bundle die Sprache bevorzugt; alle fünf Stellen mit `\.locale` umgestellt. Texte unverändert; von SwiftUI selbst formatierte Werte folgen der Systemregion. PRODUCT.md und Dokument nachgezogen.
- **Prüfung:** `swift test` grün (801 Core-, 161 App-Tests, XCTest-Suiten), `EVEStaticDataKit` 13 Tests. Planer-Info: nicht betroffen.
- **Nachtrag:** `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`.
- **Offen:** Nicht in der App angesehen, nicht gemessen, Sprachwechsel nicht bedient. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit T29 – Nachmessung

- **Ergebnis (live gemessen, ein Lauf, App-Sprache Deutsch):** `LocalizedStringKey.resolve` 0 % statt 8–12 % des Hauptthreads, das Einlesen der Sprachdatei taucht in den Proben nicht mehr auf. Der Hub-Bereich bleibt beim Scrollen zu 90–100 % belegt (Zeilen anlegen und platzieren 9–30 %, Fenster-Layout 26–54 %). Home-Hub erste Tabelle nach 3,3 s.
- **Eindruck des Eigentümers:** Hub-Bereich unverändert zäh.
- **Offen:** Sprachwechsel zur Laufzeit nicht bedient, Hub-Tabelle (T19). Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit T19 – Messschalter für die Hub-Zeilen

- **Auftrag:** Eigentümer: T19 beginnen (leichtere Tabellenzeilen der Hub-Chancen).
- **Ergebnis:** Die Proben zeigen keinen einzelnen Verursacher in der Zeile (Eigenzeit vor allem Swift-Laufzeit, SwiftUI, Abhängigkeitsgraph). Statt eines Umbaus auf Verdacht drei weitere Debug-Schalter: `rowfields`, `rowexplain`, `rowlinks`. Ohne Variable keine Änderung. PRODUCT.md und Dokument nachgezogen.
- **Prüfung:** `swift test` grün. `xcodebuild test` und `EVEStaticDataKit` für diesen Stand nicht gelaufen.
- **Offen:** A/B-Läufe mit dem Eigentümer, danach Umbau der Zeilen. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit T19 – A/B-Lauf mit allen drei Zeilen-Schaltern

- **Ergebnis (live gemessen, ein Lauf, 15:48 Uhr):** Mit `rowfields,rowexplain,rowlinks` sinken beim Scrollen der Main-Hub-Chancen der Zeilenaufbau von 9–30 % auf 4–5 % und das Fenster-Layout von 26–54 % auf 15 % des Hauptthreads; die Gesamtbelegung fällt nur von 90–100 % auf rund 85 %. Übrig: `CA::Transaction::commit` 19–21 %, eine Bedienungshilfen-Abfrage von außen („Element unter dem Mauszeiger“, 6–17 %, fragendes Programm nicht belegt) und das Neuzeichnen des Menüleisten-Symbols (5–14 %). Home: Inventionsschätzung 31,2 s überlagert die Scroll-Werte. Details in `Documentation/GESCHWINDIGKEIT_2026-11-13.md`, Abschnitt 10.
- **Hinweis zur Messung:** Drei Aufzeichnungen davor erfassten nur Leerlauf und sind verworfen. In den Hintergrund-Skripten griff zudem die zsh-Funktion `log` statt `/usr/bin/log`; die Messzeilen stammen deshalb aus `log show`.
- **Offen:** Eindruck des Eigentümers, Einzelläufe je Schalter, Auslöser der beiden neuen Posten, T17. Kein Code geändert. Nicht committet.
- **Nachtrag (20:56 Uhr):** Eindruck des Eigentümers zum Lauf mit allen drei Schaltern: kaum Unterschied. Für den Stand mit den Zeilen-Schaltern nachgeholt: `EVEStaticDataKit` 13 Tests grün, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`.

## 14.11.2026: Reaktionsgeschwindigkeit T19 – Lauf mit Mausrad und Rollbalken

- **Ergebnis (live gemessen, ein Lauf, 21:20 Uhr, Zeilen-Schalter weiter aktiv):** Die Bedienungshilfen-Abfrage von außen fehlt diesmal (unter 2 %), obwohl Logi Options+ lief; damit ist Logi Options+ als Auslöser nicht bestätigt. Ohne sie ist der Hauptthread beim Scrollen mit dem Mausrad zu 56–64 % belegt (15:49 Uhr: 85 %). Ziehen am Rollbalken kostet 91–94 % (Fenster-Layout 45 %). Menüleisten-Symbol weiter 3–7 %.
- **Offen:** Eindruck des Eigentümers, Stand von „im Hintergrund weiterlaufen“ im Lauf, Vergleichslauf ohne Zeilen-Schalter. Kein Code geändert. Nicht committet.
- **Eindruck des Eigentümers:** Scrollen mit dem Mausrad im Lauf von 21:20 Uhr flüssiger als am Nachmittag.

## 14.11.2026: Reaktionsgeschwindigkeit T19 – Vergleichslauf mit normaler Tabelle

- **Ergebnis (live gemessen, ein Lauf, 21:37 Uhr, kein Schalter):** Die Bedienungshilfen-Abfrage von außen war wieder da (5–34 % des Hauptthreads, Belegung bis 100 %). In der einzigen Probe ohne Abfrage: 64 % belegt, Zeilenaufbau 11 % (schlichte Zeilen 3–4 %), Layout 27 % (16–22 %).
- **Eindruck des Eigentümers:** nicht so flüssig wie um 21:20 Uhr.
- **Offen:** fragendes Programm benennen, dann sauberer Vergleich. Kein Code geändert. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit – Bedienungshilfen-Abfrage kommt von Magnet

- **Ergebnis (live gemessen, 21:40 Uhr):** Proben von neun in Frage kommenden Programmen während des Scrollens: Nur Magnet ruft `_AXUIElementCopyElementAtPositionIncludeIgnored` auf, bis zur Hälfte der Stichproben eines Threads; gleichzeitig 9–17 % des App-Hauptthreads in der Antwort. Logi Options+ fragt nicht. Ursache außerhalb der App.
- **Offen:** Gegenprobe ohne Magnet, danach sauberer Zeilenvergleich. Kein Code geändert. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit – Gegenprobe ohne Magnet

- **Ergebnis (live gemessen, eine Probe, 21:43 Uhr, normale Tabelle):** Ohne Magnet kein `CopyElementAtPosition` mehr; Magnet als Auslöser bestätigt. Der Hauptthread ist beim Scrollen trotzdem zu 95 % belegt: Fenster-Layout 62 %, Zeilen anlegen und platzieren 18 %. Der Umbau der Zeilen (T19) bleibt nötig.
- **Offen:** Eindruck des Eigentümers, Einzelläufe je Schalter ohne Magnet. Kein Code geändert. Nicht committet.
- **Eindruck des Eigentümers:** ohne Magnet flüssiger.

## 14.11.2026: Reaktionsgeschwindigkeit T19 – Einzellauf `rowexplain`

- **Ergebnis (live gemessen, neun Proben, 21:49 Uhr, ohne Magnet):** Nur mit `rowexplain` bleibt der Hauptthread beim Scrollen bei 77–93 % (Layout 32–45 %, Zeilenaufbau 13–29 %), nahe an der normalen Tabelle und weit über dem Lauf mit allen drei Schaltern (Zeilenaufbau 3–4 %). Die erklärten Zellen sind nicht der Hauptposten.
- **Offen:** Einzelläufe `rowfields` und `rowlinks`. Kein Code geändert. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit T19 – Einzellauf `rowfields`

- **Ergebnis (live gemessen, acht Proben, 21:56 Uhr, ohne Magnet):** Nur mit `rowfields` sinkt das Fenster-Layout auf 18–25 % (nur `rowexplain`: 32–45 %, alle drei: 16–22 %), der Zeilenaufbau auf 7–10 % (13–29 %, 3–4 %). Die drei Eingabefelder je Zeile sind der größte der drei Posten. Menüleisten-Symbol bis 14 %.
- **Offen:** Einzellauf `rowlinks`. Kein Code geändert. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit T19 – Einzellauf `rowlinks`, Zusammenfassung der A/B-Läufe

- **Ergebnis (live gemessen, neun Proben, 22:08 Uhr, ohne Magnet):** Nur mit `rowlinks`: Layout 17–33 %, Zeilenaufbau 5–10 %, ähnlich wie nur `rowfields` (18–25 %, 7–10 %). Eingabefelder und Links am Namen bringen je etwa gleich viel, die erklärten Zellen am wenigsten; eine Rangfolge zwischen Feldern und Links geben die Handläufe nicht her (Scroll-Geschwindigkeit nicht gleich).
- **Geplant, nicht begonnen:** T19 zuerst an den Eingabefeldern, dann leichtere Links ohne Wegfall von Kurvensymbol und Hammer.
- **Offen:** Eigentümerentscheid zum Umbau der Felder. Kein Code geändert. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit T19 – Runs, ME und TE erst beim Klick als Eingabefeld

- **Auftrag:** Eigentümer: „Ja, Felder umbauen“ (nach den A/B-Läufen des Tages).
- **Ergebnis:** In den Tabellen der Hub-Chancen sind Runs, ME und TE umrandete Zahlen (`ClickToEditNumberField`) und werden erst beim Anklicken zum `TextField`; höchstens eine Zelle ist ein Feld (`MarketBrowserView.editingField`). Tab und Umschalt-Tab wechseln über `HubTableFieldNavigation` zur Nachbarzelle (Runs, ME, TE, nächste sichtbare Zeile; Reaktionen nur Runs). Werte, Prüfung, Enter, Tooltip und rote Markierung unverändert, Rechenregeln nicht berührt. PRODUCT.md und Dokument nachgezogen.
- **Bewusste Abweichungen:** Umrandung nachgebaut, nicht pixelgleich; Höhe je Schriftgröße höchstens einen Punkt anders; kein Einstieg per Tabulator von außerhalb der Tabelle; Nachbarzelle außerhalb des gezeichneten Bereichs wird erst beim Hineinscrollen zum Feld.
- **Prüfung:** `swift test` grün (801 Core-Tests, App-XCTest-Suiten inkl. drei neuer Tests in `EVEItemPresentationTests`: Tab-Reihenfolge, gleiche Höhe, Fokus und Tab im Testfenster), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`, `check_planner_guide: ok`. Planer-Info: nicht betroffen (Hub-Tabelle, kein Planer-Ablauf).
- **Offen:** Nicht in der App angesehen, nicht nachgemessen; Links am Namen, erklärte Zellen, T17, Menüleisten-Symbol. Nicht committet.

## 14.11.2026: Reaktionsgeschwindigkeit T19 – Nachmessung der Eingabefelder

- **Ergebnis (live gemessen, vier Proben, 22:24 Uhr, ohne Magnet):** Mit dem Umbau Layout 22–34 % und Zeilenaufbau 9–12 % des Hauptthreads; mit echten Feldern 32–45 % und 13–29 %, mit dem Messschalter `rowfields` 18–25 % und 7–10 %. Der Umbau liegt dazwischen; der Gewinn ist wahrscheinlich, aber wegen der Streuung durch die Scroll-Geschwindigkeit nicht sicher belegt.
- **Offen:** Eindruck des Eigentümers zu Scrollen, Aussehen und Bedienung. Nicht committet.
- **Eigentümer (Sichtprüfung im Lauf 22:24 Uhr):** Scrollen flüssiger; Klick, Enter, Tab, Umschalt-Tab und rote Markierung funktionieren; Aussehen der Zellen in Ordnung.

## 14.11.2026: Reaktionsgeschwindigkeit T19 – Links am Namen als Symbol mit Klickziel

- **Auftrag:** Eigentümer: „Ja, Links angehen“; Entscheid „Symbol mit Klickziel“ für alle Bereiche.
- **Befund (automatischer Zeitvergleich, temporärer Test, wieder entfernt):** 300 Zeilen mit beiden Links kosten bisher 227–350 ms, ohne Links 12 ms. Kostentreiber ist der Schaltflächenstil `borderless` (193 ms ohne jeden Zusatz); ein Symbol mit Klickziel, Tooltip und Bedienungshilfen kostet 51 ms.
- **Ergebnis:** `ItemLinkSymbol` ersetzt die randlose Schaltfläche in `MarketStockHistoryButton` und `PlannerBuildButton`; gleiche Größe und Farbe, Tooltip, Beschriftungen und VoiceOver-Aktion bleiben. Es entfallen das Abdunkeln beim Drücken und die Tabulator-Bedienung bei eingeschalteter macOS-Tastatursteuerung. PRODUCT.md und Dokument nachgezogen.
- **Prüfung:** `swift test` grün (801 Core-Tests, App-Suiten inkl. zwei neuer Tests in `MarketStockHistoryLinkTests`: Aussehen wie die randlose Schaltfläche, Kosten höchstens 60 %), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`, `check_planner_guide: ok`. Planer-Info: nicht betroffen (der Hammer öffnet den Planer unverändert).
- **Offen:** Klick nicht automatisch prüfbar und nicht in der App angesehen; nicht nachgemessen; erklärte Zellen, T17, Menüleisten-Symbol. Nicht committet.

## 15.11.2026: Reaktionsgeschwindigkeit T19 – Nachmessung der Links, neuer Störfaktor

- **Ergebnis (live gemessen, 12:54–12:58 Uhr, ohne Magnet):** Zeilenaufbau in drei von vier Scroll-Proben höchstens 4 % (vorher 9–12 %). Kein sauberer Gesamtvergleich: Die Bedienungshilfen der App waren aktiv (ein anderes Programm liest Attribute, Auslöser nicht belegt), und SwiftUI gleicht dann bei Fokuswechseln alle Bedienungshilfen-Knoten ab (`AccessibilityNode.updateFocus`): bis 48 % einer Probe nach dem Öffnen, 10–16 % beim Scrollen. Am 14.11. ohne Magnet kam das nicht vor.
- **Offen:** Bestätigung der Klicks durch den Eigentümer, Auslöser der Abfrage, mögliche Abhilfe in der App. Kein weiterer Code geändert. Nicht committet.
- **Eigentümer (Sichtprüfung 15.11.):** Kurvensymbol, Hammer und Namens-Kopie funktionieren.
- **Nachtrag, Auslöser am 15.11. (live gemessen, eine Probe):** Das RIFT Intel Fusion Tool fragt über die Bedienungshilfen die Fensterliste der App ab (läuft seit 14.11., 22:36 Uhr). Dass diese Abfrage den Fokus-Abgleich auslöst, ist nicht belegt, passt aber zeitlich. Gegenprobe und mögliche Abhilfe in der App offen.

## 15.11.2026: Verzicht auf Bedienungshilfen im Hauptfenster

- **Auftrag:** Eigentümerentscheid 15.11.2026: Die App verzichtet auf Bedienungshilfen.
- **Ergebnis:** `View.withoutAccessibility()` blendet den Inhalt des Hauptfensters für Hilfstechnik aus; vorhandene Beschriftungen bleiben im Code. Sheets, Popover und Menüleisten-Eintrag sind nicht erfasst. Debug-Schalter `axhidden` lässt das Hauptfenster zum Vergleich zugänglich. Neuer Abschnitt „Bedienungshilfen“ in `AGENTS.md`; PRODUCT.md und Dokument nachgezogen.
- **Prüfung:** `swift test` grün (801 Core-Tests, App-Suiten inkl. neuem Quelltext-Test in `NexusPanelSurfaceRenderingTests`), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`, `check_planner_guide: ok`. Planer-Info: nicht betroffen.
- **Offen:** Wirkung nicht belegt (kein automatischer Nachweis möglich), Nachmessung mit dem Eigentümer bei laufendem RIFT und Magnet. Nicht committet.
- **Nachmessung (live, 15.11., 13:35 Uhr, Magnet und RIFT laufen):** Magnets Abfrage und der Fokus-Abgleich liegen in allen zehn Proben unter 2 % des Hauptthreads (vorher 5–34 % und 10–48 %). Beim Scrollen bleibt der Hauptthread zu 54–88 % belegt (Layout, Darstellung, Treffersuche). Eindruck des Eigentümers offen.
- **Eindruck des Eigentümers (15.11., Lauf 13:35 Uhr):** Scrollen auch mit laufendem Magnet und RIFT flüssig. Committet als `52688ec`; dieser Nachtrag ist noch nicht committet.

## 15.11.2026: Reaktionsgeschwindigkeit T17 – Inventionsschätzung abseits des Hauptthreads

- **Auftrag:** Eigentümer: „weitermachen“ (Inventionsschätzung).
- **Ergebnis:** Die Schätzung ist eine vom Hauptthread unabhängige Funktion mit Werten als Eingabe (`ScienceCostContext`); die Liste der Hub-Chancen wird als Ganzes abseits geschätzt und nutzt das vorab geladene Orderbuch direkt. Vorher mehrere tausend Wechsel zwischen Hauptthread und SDE-Katalog je Lauf (31,2 s beim Home-Besuch vom 14.11.). Rechenregel und fehlende Zustände unverändert; die BPC-Bewertung des Planers nutzt dieselbe Funktion. PRODUCT.md und Dokument nachgezogen.
- **Prüfung:** `swift test` grün (801 Core-Tests, 163 App-Tests inkl. zwei neuer Tests `InventionCostEstimateTests` mit SDE-Fixture), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`, `check_planner_guide: ok`. Planer-Info: geprüft, keine Änderung nötig (Rechenweg und Ergebnisse der BPC-Bewertung unverändert).
- **Offen:** Nicht nachgemessen; kein Vergleich alt gegen neu mit echten Daten. Nicht committet.
- **Nachmessung T17 (live, 15.11., 14:03 Uhr, ein Wert):** `hub.invention` beim Start 1,6 s (frühere Starts 7,1–11,4 s). Schätzung während des Scrollens nicht ausgelöst und damit nicht nachgemessen.
- **Korrektur (15.11., 14:07 Uhr):** Der Fokus-Abgleich der Bedienungshilfen ist trotz ausgeblendetem Hauptfenster wieder gemessen (9–16 % beim Scrollen der Home-Hub-Chancen); um 13:35 Uhr fehlte er. Magnets Abfrage bleibt unter 2 %. Auslöser offen.

## 16.11.2026: Reaktionsgeschwindigkeit – Auslöser des Fokus-Abgleichs im Nachbau (unterbrochen)

- **Ergebnis (automatischer Nachbau, temporärer Test entfernt, Quelle im Scratchpad):** Die Abfrage „Element unter dem Mauszeiger“ (wie Magnet) schaltet die Bedienungshilfen von SwiftUI je Fenster dauerhaft ein; Scrollen kostet danach 16 statt 4,7 ms je Schritt. Fensterliste (wie RIFT) kostet nichts. `accessibilityHidden(true)` hilft nicht. Wirksam: Abfragen am Fenster selbst beantworten.
- **Offen:** Umsetzung in der App; Überprüfung von `withoutAccessibility()`. T17 weiter nicht committet. Unterbrochen auf Wunsch des Eigentümers.

## 20.11.2026: CI rot nach dem Push – Höhe der Klick-Felder unter macOS 15

- **Auftrag:** Eigentümer: „push“, danach „fehler beim push“ (CI-Mail zu `6ff37cc`).
- **Befund (CI-Lauf `44805787045`, `macos-15`, Swift 6.1.2):** Einziger Fehler `testClickToEditFieldKeepsItsHeightWhenEditingStarts`. Unter macOS 15 behält das native Eingabefeld der Hub-Tabelle bei jeder Textgröße 22 pt Höhe; der Text-Platzhalter ist 19 pt (Kompakt), 24 pt (Sehr groß) und 27 pt (Bedienungshilfe) hoch. Die Zeile sprang dort beim Klick also tatsächlich. Unter macOS 27.2 wächst das Feld mit, deshalb lokal grün.
- **Ergebnis:** Im Bearbeitungszustand bestimmt der ausgeblendete Text-Platzhalter (mit einer Ziffer als Muster) die Größe der Zelle, das Eingabefeld liegt darüber. Die Zeilenhöhe hängt damit weder von der macOS-Version noch vom eingegebenen Text ab. Ruhezustand der Tabelle unverändert (keine zusätzlichen Views je Zeile). Der Test verlangt jetzt exakt gleiche Höhen, auch für ein geleertes Feld.
- **Prüfung:** Gegenprobe lokal: Mit einem auf 40 pt erzwungenen Eingabefeld bleibt der Test grün, die Zellhöhe hängt also nicht mehr vom Feld ab (danach zurückgesetzt). Unter macOS 27.2 (Swift 6.4.2): `swift test` grün (801 Core-Tests, 163 App-Tests, XCTest-Suiten inkl. Fokus- und Tab-Test), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`, `check_planner_guide: ok`. macOS 15 nicht lokal geprüft, erst mit dem nächsten CI-Lauf. Sichtprüfung in der App offen.
- **Offen:** Commit und Push nur auf Auftrag; CI-Ergebnis danach.

## 20.11.2026: CI weiter rot – Zeitmessung der Item-Links unter macOS 15

- **Befund (CI-Lauf `44811985315` zu `957b693`, `macos-15`, Swift 6.1.2):** Der Höhentest der Klick-Felder ist grün. Gescheitert ist `testItemLinksStayCheaperThanBorderlessButtons`: 200 Zeilen mit beiden Item-Links 167,6 ms, mit randlosen Schaltflächen 250,7 ms (67 %, Grenze 60 %). Im Lauf `44805787045` hat derselbe Test bestanden; unter macOS 15 liegt das Verhältnis also um die Grenze. Unter macOS 27.2 etwa ein Sechstel. Ursache des Unterschieds nicht untersucht (kein macOS 15 vor Ort).
- **Entscheidung des Eigentümers (20.11.2026):** „Strikt ab macOS 26“.
- **Ergebnis:** Ab macOS 26 müssen die Links weiter unter 60 % der randlosen Schaltflächen bleiben, unter älteren Versionen nur darunter (Grenze 100 %). Versionsabfrage über `ProcessInfo`. App-Code unverändert.
- **Prüfung:** Unter macOS 27.2 (Swift 6.4.2): `swift test` grün (801 Core-Tests, 163 App-Tests, XCTest-Suiten), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`, `check_planner_guide: ok`. macOS 15 erst mit dem nächsten CI-Lauf.

## 20.11.2026: CI weiter rot – Wartezeit im Fokus-Test der Klick-Felder

- **Befund (CI-Lauf `44818785391` zu `a8ceec5`, `macos-15`, Swift 6.1.2):** Der Zeittest der Links ist grün. Gescheitert ist `testClickToEditFieldTakesFocusAndTabMovesToTheNeighbour` mit vier Meldungen; jeder Schritt hinkte um einen hinterher (nach Tab noch kein Feld, nach Umschalt-Tab erst „22“). Der Rechner war langsamer (XCTest-Suiten 14,2 s statt 11,2 s, Lauf 7 statt 5 Minuten). In den beiden Läufen davor war derselbe Test grün, im zweiten schon mit dem Platzhalter aus `957b693`.
- **Ursache (lokal nachgestellt):** Der Test wartete nach jedem Tastendruck fest 0,4 s. Mit verkürzter Wartezeit entsteht lokal dasselbe Fehlerbild. App-Verhalten nicht betroffen.
- **Ergebnis:** Der Test wartet jetzt, bis der Fokus im erwarteten Feld ist (höchstens 5 s), und lässt danach weiter 0,4 s laufen, damit ein doppelter Wechsel im Protokoll auffiele. Geprüft wird dasselbe wie vorher. App-Code unverändert.
- **Prüfung:** Fokus-Test lokal dreimal grün und einmal unter Volllast (28 Lastprozesse auf 14 Kernen, 10,4 s statt 3 s). Die Lastprozesse liefen wegen eines Fehlers im Aufräumbefehl etwa zehn Minuten länger und wurden dann gezielt beendet. Unter macOS 27.2 (Swift 6.4.2): `swift test` grün (801 Core-Tests, 163 App-Tests, XCTest-Suiten), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`, `check_planner_guide: ok`. macOS 15 erst mit dem nächsten CI-Lauf.
- **CI (Nachtrag):** Committet als `c83f726` und gepusht. Lauf `44825859567` (`macos-15`, Swift 6.1.2) grün: 964 Swift-Testing-Tests, XCTest-Suiten und Planer-Info-Prüfung. Damit ist `main` nach drei roten Läufen seit `6ff37cc` wieder grün.

## 22.11.2026: Handelslogbuch – Sammelzuordnung der Verwendung

- **Auftrag (Eigentümer-Screenshot der Einkäufe):** Mehrere Einträge auswählen und auf einmal als Produktion oder Verbrauch kennzeichnen, statt jeden einzeln zu bearbeiten.
- **Ergebnis:** Kästchen vorn in jeder Zeile, Umschalt-Klick für einen Bereich, Kästchen im Tabellenkopf für alle sichtbaren Einträge (gemischt bei Teilauswahl). Die Leiste über der Tabelle setzt Produktion, Verbrauch oder „Verkauf in …“ (Hub) für alle ausgewählten Einträge. Regeln wie im Editor über `TradeLogbookEntry.applyingUsage` (neuer Ziel-Hub übernimmt den Ortsnamen, vollständig verkaufte Einträge bleiben verkauft); `RuntimeState.setTradeLogbookUsage` speichert alle Änderungen in einer Transaktion über das vorhandene `TradeLogbookStore.save(_:)` für mehrere Einträge. Geändert werden nur gefilterte, sichtbare Einträge; ein Filterwechsel hebt die Auswahl auf. Schema, Rechenregeln und Wallet-Abgleich unverändert.
- **Prüfung:** Neue Tests `bulkUsageChangesOnlyEntriesThatDifferAndFollowsTheEditorRules` (Core) und `TradeLogbookBulkUsageTests` (Bereichsauswahl, Laufzeitpfad). Unter macOS 27.2: `swift test` grün (802 Core-Tests, 165 App-Tests, XCTest-Suiten), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`, `check_planner_guide: ok`, `git diff --check` fehlerfrei. Sichtprüfung in der isolierten Debug-App (eigener Datenordner, sechs synthetische Einträge, Steuerung nur per PID-Prüfung): Klick und Umschalt-Klick wählen vier Einträge, „Produktion“ schließt sie (Datenbank bestätigt, Meldung „Verwendung auf Produktion gesetzt · 4 geändert“), „Alle sichtbaren auswählen“ wählt die übrigen zwei. „Verbrauch“ und „Verkauf in …“ nicht in der App geklickt (Fokus wechselte zu einer anderen App), nur durch Tests abgedeckt.
- **Offen:** Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 23.11.2026: Dashboard – „Top 5 nach Produktwert“ statt Rohstoffwert

- **Auftrag (Eigentümer-Screenshot):** Die Beträge der Kachel „Top 5 nach Rohstoffwert“ passten teilweise nicht; erwartet war der Wert dessen, was die Produktion ergibt.
- **Befund:** Die Kachel bewertete die eingesetzten Materialien (SDE-Mengen mit bekanntem Blueprint-ME, ESI-Durchschnittspreise, ohne Facility-/Rig-Bonus). Nachgerechnet aus dem lokalen ESI-Cache stimmten die angezeigten Werte exakt (Ark 8,320 · Nomad 8,136 · Rhea 7,471 · Charon 1,467 · Obelisk 1,411 Mrd. ISK; je 1 Run, ME 4 bei den Jump Freightern, 5 bzw. 9 bei Charon und Obelisk). Der Produktwert liegt teils deutlich darunter (Ark 6,155 · Nomad 6,785 · Rhea 6,918 Mrd. ISK), weil die ESI-Durchschnittspreise der Capital-T2-Bauteile höher liegen als der der fertigen Jump Freighter.
- **Ergebnis nach Eigentümerentscheidung (siehe `Documentation/Consolidation/DECISIONS.md`):** `DashboardIndustryJobValue.productValue` = Runs × SDE-Ausstoß je Run × ESI Average Price des Produkts (Adjusted Price als Fallback). `rankedJobs` sortiert danach, Gleichstand nach Jobidentität; Jobs ohne Produktpreis fallen mit dem Hinweis „Unvollständige Rangfolge · … Jobs ohne Produktbewertung“ heraus. Titel „Top 5 nach Produktwert“, Fußzeile „Geschätzter Produktwert · ESI-Durchschnitts- / angepasste Preise“. Der Nettowert-Posten **In Produktion** bleibt beim Materialwert. Mit dem Cache-Stand vom 23.11.2026 ergäbe sich Rhea 6,918 · Nomad 6,785 · Ark 6,155 · Photon Microprocessor 1,709 (49.999 Runs) · Obelisk 1,503 Mrd. ISK.
- **Prüfung:** Test umgestellt zu `jobProductRankingIncludesReadyJobsAndExcludesUnpricedOrClosedJobs` (Average vor Adjusted, Reaktionsausstoß je Run, Gleichstand, fehlender Materialpreis bei bewertetem Produkt, fehlender Produktpreis bei bewerteten Materialien, Nettowert bleibt Materialwert). Unter macOS 27.2: `swift test` grün (802 Core-Tests), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, unsigniert) `TEST SUCCEEDED`, `git diff --check` fehlerfrei; keine Planer-Quelle berührt.
- **Offen:** Sichtprüfung mit echten Jobs in der App (die isolierte Debug-App hat keine Charakterdaten); Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 25.11.2026: Dashboard – Kachel „Mineralien am Home Hub“

- **Auftrag (Eigentümer-Bild einer fremden Kachel „Minerals at UALX-3“):** Mineralpreise eines eigenen Hubs gegen Jita mit Abweichung in Prozent auf dem Dashboard.
- **Rückfragen und Antworten:** in `Documentation/Consolidation/DECISIONS.md` (25.11.2026). Kurz: fest der Home Hub gegen den Main Hub (statt Jita), Platz neben dem Mineralpreis-Ticker, Bezug die 10-%-Grenze der Kaufanalyse, nur frische Märkte, Rollen in den Köpfen, Startreihenfolge und Zahlenformat wie im Bild.
- **Ergebnis:** `HubMineralComparisonProjector` (Core, `Market/HubMineralComparison.swift`) projiziert die vorhandene Mineralien-Kaufanalyse auf Home und Main Hub: Preis = `MaterialPurchasePriceBand.maximumBandPrice` (1,10 × niedrigster gültiger Sell), Abweichung (Home − Main) / Main, gerundete Anzeige mit einer Nachkommastelle und Farbton danach, explizite Zustände „Kein Angebot“ und Marktzustand statt 0, Status für fehlende Hubs und gleichen Ort, Sortierung nach typisiertem Wert mit fehlenden Werten nach den bekannten (aufsteigend) und Typ-ID als Gleichstandsregel. `RuntimeState.hubMineralComparison` entsteht zusammen mit der Kaufempfehlung; die Kachel lädt nichts zusätzlich. `DashboardView` zeigt Ticker und Kachel in einer gemeinsamen Zeile; Mineralnamen über `EVEItemText`, Hubnamen über `EVEEntityText`, Köpfe über `SortableTableHeader`. `DashboardNavigationRequest` kann jetzt eine Seite von Daten & Einstellungen öffnen (Markteinstellungen bei fehlendem Hub). Texte Deutsch und Englisch, `PRODUCT.md` nachgeführt. Weil beide Preise den Faktor 1,10 tragen, gleicht die Abweichung der der niedrigsten Sell-Preise.
- **Prüfung:** Neue Tests `HubMineralComparisonTests` (8 Core-Tests: 10-%-Grenze, Referenzreihenfolge, Kein Angebot, unbrauchbare Märkte je Zustand, nie geladener Markt und falscher Ort, fehlende Hubs und gleicher Ort, Kopfsortierung, Rundung und Farbton, Zahlenformat) und `DashboardHubMineralTests` (5 App-Tests: Zahlen- und Prozentformat Deutsch/Englisch, Übersetzungen, Zustandstexte, Navigationsziel). Unter macOS 27.2: `swift test` grün (810 Core-Tests, 170 App-Tests, XCTest-Suiten), `EVEStaticDataKit` 13 Tests, `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED`, `check_planner_guide --self-test` ok (keine Planer-Quelle berührt), `git diff --check` fehlerfrei. Sichtprüfung in der isolierten Debug-App (eigener Datenordner und Defaults, Hintergrunddienste aus, Steuerung nur per PID): „Mineralienpreise“ und „Mineralien am Home Hub“ stehen nebeneinander in der Zeile unter den Reaktionen. Der Inhalt der Kachel lag unterhalb des sichtbaren Bereichs; Scrollen per PID erreichte die Ansicht nicht.
- **Offen:** Tabelle mit echten Marktdaten in der App nicht gesehen (die isolierte App hat weder Hubs noch SDE; Live-Abruf ist opt-in); Spaltenbreiten bei schmalem Fenster nicht sichtbar geprüft; Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 25.11.2026: Seite „Doktrin-Bedarf“

- **Auftrag (Eigentümer-Bild der Keelworks-Kachel „Doctrine stock at UALX-3“):** eigene Seite mit den Doktrin-Items und -Schiffen für den Home Hub, Verkäufen je Tag, dem, was gebaut werden muss, und einer Schnellkalkulation Bauen oder Import aus Jita mit Produktions- und Logistikkosten.
- **Rückfragen und Antworten:** in `Documentation/Consolidation/DECISIONS.md` (25.11.2026), Vertrag in `Documentation/DOKTRIN_BEDARF_PLAN.md`. Erkundung mit der Anmeldung des Eigentümers im eingebauten Browser, nur lesend: Keelworks lädt die Daten über einen eigenen Server; die Fits liegen im Mitgliederbereich des Brave-Wikis (35 Doktrin-, 110 Schiffsseiten, 225 Fits, `?do=export_raw` liefert Klartext). 34 Doktrin-Links zeigen auf nicht mehr vorhandene Abschnitte, 2 auf fehlende Seiten.
- **Ergebnis:** Kern `Sources/EVENexusCore/Doctrine/` (EFT- und DokuWiki-Parser mit `useslash`-Ankern und Kommentaren, Bibliothek mit Hinweisen, Bedarf je Typ, Reichweite, Fehlmenge, Empfehlung, Sortierung, Import mit eingespeistem Abruf). App: `DoctrineWikiSession` (eigener persistenter `WKWebsiteDataStore`, Login-Sheet mit der Wiki-Anmeldung, Cookies nur an den Wiki-Host), `DoctrineStockView` (Wiki-Bereich, Doktrin-Tabelle mit Soll, Home-Hub-Grundlage, Item-Tabelle mit Filter), `NavigationSection.doctrineStock` unter Marktbestand, `RuntimeState.doctrineItemCatalogMetadata`, App-Einstellungen `doctrine-stock.library.v1` und `doctrine-stock.targets.v1`, Texte Deutsch und Englisch, `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md` nachgeführt.
- **Prüfung:** neue Suite `DoctrineStockTests` (17 Core-Tests mit künstlichen Wiki-Ausschnitten: EFT, Anker, Kommentare, Links, Verzeichnis, URLs, Bibliothek mit Fallback und Hinweisen, Kodierung, Bedarf, Reichweite, Empfehlung, Sortierung, Import mit Fehlerfällen); Navigationsreihenfolge in `HUDNavigationGroupTests` und `RuntimeFeatureStateTests` angepasst. Die Anker-Regel gegen die gerenderten IDs aller 732 Überschriften der 110 Schiffsseiten abgeglichen: eine Abweichung (auskommentierte Überschrift), danach Kommentarbehandlung ergänzt. Unter macOS 27.2: `swift test` grün (827 Core-Tests, 170 App-Tests, XCTest-Suiten), `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED`. Keine Planer-Quelle berührt. Sichtprüfung in der isolierten Debug-App (eigener Datenordner und Defaults, Hintergrunddienste aus, Steuerung nur nach PID-Prüfung): Eintrag unter Marktbestand, Seite mit Hinweisen ohne Home Hub, Login-Fenster lädt die Anmeldeseite des Wikis; danach Fenstertitel ergänzt.
- **Offen:** Import mit echter Wiki-Sitzung in der App und Tabelle mit echten Daten (die isolierte App hat keine Hubs); Brave-Login im eingebauten Fenster nicht zu Ende geführt; Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 26.11.2026: Doktrin-Bedarf – Live-Import und Wiki-Sitzung

- **Auftrag:** Import mit echter Wiki-Sitzung in der App prüfen (Eigentümer: „Ja, Live-Import prüfen“), Befunde beheben, Doku nachtragen.
- **Live geprüft:** isolierte Debug-App (eigener Datenordner und Defaults, Hintergrunddienste aus, Steuerung nur nach PID-Prüfung). Der Eigentümer hat sich selbst im Fenster der App angemeldet; Claude hat nichts eingegeben. Import: 35 Doktrinen, 225 Fits, 34 Hinweise (32 tote Abschnittsanker, 2 fehlende Schiffsseiten), alle 3.866 Item-Zeilen aufgelöst, 759 Items in der Tabelle; Doktrinliste, Soll und Item-Tabelle mit Kurven- und Hammer-Symbol angesehen. Marktwerte fehlen, weil die isolierte App keinen Home Hub hat.
- **Befunde und Korrekturen:**
  - Verlassen der Seite brach den Import still ab (`onDisappear`). Der Import läuft jetzt im `DoctrineWikiImportController` weiter; die Seite zeigt beim Zurückkehren Fortschritt oder Ergebnis und übernimmt die gespeicherte Bibliothek.
  - Der Import folgt keiner Weiterleitung auf einen anderen Host mehr, weil sie die gesetzten Wiki-Cookies mitnähme.
  - Nach einem Neustart der App war die Wiki-Sitzung weg: Wiki und Brave Core setzen nur Sitzungs-Cookies (im Cookie-Speicher nur Namen und Ablaufdaten geprüft, keine Inhalte). Neu anmelden kostet laut Eigentümer einen Klick, weil EVE SSO sein Konto kennt. Chip („Wiki-Sitzung aktiv“), Hilfetext und Login-Text sagen das jetzt; Nachtrag zum Entscheid in `DECISIONS.md`.
  - Zählzeile „1 Doktrinen mit Soll“ → „Doktrinen mit Soll: 1“.
- **Prüfung:** `swift build`, `swift test` grün (827 Core-Tests, 170 App-Tests, 61 XCTest-Fälle), `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED`, `git diff --check` sauber. Keine Planer-Quelle berührt.
- **Sichtprüfung Seitenwechsel:** nach erneuter Anmeldung des Eigentümers Import gestartet, bei 8 von 144 Seiten auf „Lagerverkauf-Abgleich“ gewechselt und zurück: der Import lief zu Ende (neuer Stand 06:11, 35 Doktrinen, 225 Fits), die Seite zeigte Erfolg und das Ergebnis. Die neuen Sitzungstexte sind gebaut, aber nicht sichtgeprüft (die laufende Debug-App stammte aus dem Build davor).
- **Commit:** auf Auftrag des Eigentümers nur die Doktrin-Teile; die Dashboard-Kachel „Mineralien am Home Hub“ der parallelen Sitzung blieb ungestaged.
- **Offen:** Tabelle mit Markt- und Bestandsdaten eines echten Home Hubs; Eigentümerabnahme.

## 26.11.2026: Doktrin-Bedarf mit Allumis

- **Auftrag:** Allumis (`api.allumis.co.uk/user/doctrines/detailed/`) als Ergänzung zum Brave-Wiki nutzen: Soll-Vorgaben automatisch auslesen und mit dem Soll je Doktrin abgleichen, Doktrin-Zugehörigkeit der Items markieren, Tabelle um Allumis-Angaben ergänzen; die Allumis-Tabelle nicht 1:1 nachbauen.
- **Erkundung:** Anmeldung des Eigentümers im eingebauten Browser (EVE SSO, vom Eigentümer selbst), nur lesend. Die Seite lädt `/api/?path=/doctrine/ships/detailedtable/&loc=staging` (JSON, 232 Fits, 3.847 Item-Zeilen, Zahlen als Text); die Fit-Liste trägt EFT und Wiki-Links. Item-`minStock` = Fit-Soll × Menge, Verluste und 7-Tage-Volumen je Item in allen Fits gleich. Der Staging-Markt ist der Home Hub des Eigentümers. Abgleich per Inhalts-Signatur mit der gespeicherten Wiki-Bibliothek: 205 von 232 Fits inhaltsgleich.
- **Rückfragen und Antworten:** in `Documentation/Consolidation/DECISIONS.md` (26.11.2026), Vertrag in `Documentation/DOKTRIN_BEDARF_PLAN.md`, Abschnitt G.
- **Ergebnis:** Kern `DoctrineAllumis.swift` (Parser mit Text- und Zahlenfeldern, Snapshot `doctrine-stock.allumis.v1`, Import mit eingespeistem Abruf, Zuordnung in drei Durchgängen, Gruppe „Nur bei Allumis“, Item-Werte); `DoctrineStock.swift` um Doktrinen je Item, Allumis-Werte, Main-Hub-Preis und fünf Sortierspalten erweitert. App: `DoctrineAllumisSession` (eigener WebKit-Speicher, Login-Sheet, Import-Steuerung), Login-Fenster erkennt die Anmeldung je Quelle, Weiterleitungssperre wiederverwendet. Seite: Bereich „Allumis“, Allumis-Spalte mit Übernehmen-Pfeil in der Doktrin-Liste, Filter „Doktrin“, Spalten Doktrinen, Soll Allumis, Verkauft/Tag Allumis, Verluste 10 Tage, Home ÷ Main. Texte Deutsch und Englisch; drei veraltete Texte ersetzt.
- **Prüfung:** neue Suite `DoctrineAllumisTests` (11 Tests mit künstlichen JSON-Zeilen: URLs, Parser, Import-Fehlerfälle, Zuordnung, Gleichstand, nur eine Quelle, Namensnormalisierung, Item-Werte, Doktrinen je Item, Preisverhältnis, Sortierung). `swift test` grün (840 Core-Tests, 170 App-Tests, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild build` und `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) erfolgreich. Keine Planer-Quelle berührt.
- **Sichtprüfung:** isolierte Debug-App (eigener Datenordner mit der Wiki-Bibliothek der Prüfung vom 26.11.2026, eigene Defaults, Hintergrunddienste aus, Bedienungshilfen nur für diesen Lauf eingeschaltet, Steuerung nur über die PID nach Prüfung, dass sie vorne liegt). Bereich „Allumis“ mit Sitzungs-Chip und Knöpfen, Doktrin-Liste ohne Allumis-Spalte vor dem ersten Import, Filter „Doktrin“, Spalte „Doktrinen“ (Doktrin mit Soll vorn, übrige als „+n“) und die neuen Spaltentitel angesehen. Allumis-Spalte, Übernehmen-Pfeil, Gruppe „Nur bei Allumis“ und Allumis-Werte in der Tabelle sind ohne Allumis-Import nicht sichtgeprüft.
- **Offen:** Import mit echter Allumis-Sitzung in der App und Sichtprüfung mit Allumis-Daten; Eigentümerabnahme; Commit nur auf Auftrag.

## 26.11.2026: Allumis-Login blieb weiß („Absturz“)

- **Meldung des Eigentümers:** Das Programm stürzt ab, sobald man sich bei Allumis anmelden möchte (Bild: Login-Fenster mit weißer Fläche, Chip „Allumis-Sitzung aktiv“).
- **Befund:** Kein Absturzbericht von macOS; die aus Xcode gestartete App lief weiter. Laut Systemprotokoll lud das Login-Fenster `https://api.allumis.co.uk/login`, Allumis antwortete mit 308 auf `http://api.allumis.co.uk/login/` (Pfade ohne Schrägstrich am Ende gehen bei Allumis auf `http`, mit `curl` geprüft auch für `/user`, `/authenticate` und `/api`). Diese Weiterleitung lud im Web-Fenster nicht; nach 60 Sekunden brach WebKit mit Zeitüberschreitung (-1001) ab, die Fläche blieb weiß. Dasselbe um 18:02 in der isolierten Debug-App. Der Chip zeigte „aktiv“, weil Allumis auch ohne Anmeldung ein Cookie `session` setzt.
- **Korrektur:** Login-Adresse `https://api.allumis.co.uk/login/` (302 direkt zu EVE SSO); das Web-Fenster ersetzt Navigationen und Weiterleitungen auf `http://` eines Allumis-Hosts durch `https` (`AllumisConfiguration.secureReplacement`); der Chip zeigt „aktiv“ nur nach bestätigter Anmeldung oder erfolgreichem Import in diesem App-Lauf, sonst „gespeichert, nicht geprüft“ bzw. „nicht angemeldet“. Vertrag und `PRODUCT.md` nachgeführt.
- **Prüfung:** neuer Test `plainHTTPAllumisAddressesBecomeHTTPS`, Login-URL-Test angepasst; Doktrin-Suiten grün (31 Tests). Isolierte Debug-App (Steuerung nur per PID): „Bei Allumis anmelden …“ zeigt sofort die EVE-SSO-Anmeldung; keine Zugangsdaten eingegeben. `swift test` grün (841 Core-Tests, 170 App-Tests, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild build` und `xcodebuild test` (Debug, arm64, unsigniert) erfolgreich; `git diff --check` sauber. Keine Planer-Quelle berührt.
- **Offen:** Anmeldung und Import mit echter Allumis-Sitzung durch den Eigentümer; Commit nur auf Auftrag.

## 26.11.2026: Doktrin-Bedarf langsam, Login-Fenster baut sich langsam auf

- **Meldung des Eigentümers:** Allumis-Login und Import laufen; die App ist auf der Seite aber sehr langsam, und das Login-Fenster braucht ewig, um sich aufzubauen.
- **Messung (isolierte Debug-App mit der Wiki-Bibliothek, 759 Item-Zeilen, Steuerung nur per PID):** Im Leerlauf 0 % CPU in der Xcode-Instanz des Eigentümers, also keine Schleife. In der Prüf-App 16.300 Bedienungshilfen-Elemente (13.009 Texte, 776 Bilder): alle Zeilen aufgebaut, weil der `LazyVStack` im waagerechten Scrollbereich keinen senkrechten Sichtbereich sieht. `sample` beim Öffnen des Login-Fensters: 1,7 s vom Klick bis zum Fenster, der Hauptthread nur in 276 von 2.023 Proben untätig; rund 850 Proben in der Sheet-Animation, die je Schritt `NSHostingView.minSize()` und das Layout des ganzen Fensters neu rechnet. Eigener Code der Seite nur rund 30 Proben.
- **Korrektur:** Die Tabelle legt Kopfzeile und Zeilen wie die Hub-Chancen-Tabelle an: waagerechter Scrollbereich mit Kopfzeile und eigenem senkrechtem Scrollbereich fester Höhe (Seitenhöhe minus 150 pt, mindestens 240 pt, bei wenigen Zeilen kürzer). Die Kopfzeile bleibt beim Scrollen stehen. Rechenregeln unverändert.
- **Nachmessung:** 1.938 Elemente, 78 Item-Bilder (nur sichtbare Zeilen). Die Zeit bis zum Login-Fenster ist nicht nachgemessen: Der Eigentümer arbeitete inzwischen in einer anderen App im Vollbild, die Fenster-Automatisierung wurde deshalb abgebrochen, um ihm nicht den Fokus zu nehmen.
- **Prüfung:** `swift test` grün (841 Core-Tests, 170 App-Tests, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild build` und `xcodebuild test` (Debug, arm64, unsigniert) erfolgreich; `git diff --check` sauber. Keine Planer-Quelle berührt.
- **Offen:** Eindruck des Eigentümers in seiner App; Commit nur auf Auftrag.

## 26.11.2026: Doktrin-Bedarf – Start der Seite

- **Meldung des Eigentümers:** Nach dem Umbau der Tabelle deutlich besser, aber der Start der Seite braucht noch; er vermutet viele Berechnungen am Anfang.
- **Messung (Xcode-Debug-Instanz des Eigentümers, Neustart, Seite sofort geöffnet, `sample` 90 s per PID, nur lesend):** Hauptthread nur in 554 von 29.563 Proben untätig; 20.145 Proben in SwiftUIs Neuauswertung (`GraphHost.flushTransactions`), rund 4.800 in Layout und Zeichnen. Eigener Code: Allumis-Spalte der Doktrin-Liste mit Tooltip-Texten rund 4.500, `AppLocalization.currentLanguage` (UserDefaults je Zahl und Text) rund 3.600, sichtbare Tabellenzeilen rund 3.600, `computeRows` rund 2.700, Typ-ID-Menge und LP-Auslöser je Auswertung rund 900. Die Seite las den Fortschritt der Regionshistorie (rund 900 Einzelschritte beim ersten Öffnen) und wurde damit bei jedem Schritt ganz neu ausgewertet.
- **Umbau:** Fortschrittszeile als eigene Ansicht; Doktrin-Liste und Tabellenzeilen als `Equatable`-Ansichten mit vorberechneten Texten (`DoctrineListRowModel`) bzw. Berechnungsnummer (`DoctrineStockDisplayRow.revision`); Zahlenformat mit einmal gelesenem Gebietsschema (`DoctrineNumberFormat`), das dem Gebietsschema der Umgebung folgt; Typ-IDs der Bibliothek zwischengespeichert; Tabellenberechnung 150 ms verzögert, damit ein Schub von Datenänderungen nur eine Berechnung auslöst. Rechenregeln, Spalten, Sortierung und Texte unverändert.
- **Prüfung:** `swift test` grün (841 Core-Tests, 170 App-Tests, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert) `TEST SUCCEEDED`. Keine Planer-Quelle berührt.
- **Nachmessung (gleicher Ablauf, Xcode-Instanz des Eigentümers):** Hauptthread untätig in 5.860 von 36.485 Proben (vorher 554 von 29.563). Der Seite zuordenbar noch rund 370 Proben (vorher rund 10.800); Tabellenberechnung rund 760 (vorher 2.700), App-Sprache lesen rund 510 (vorher 3.900), Doktrin-Liste und Tabellenzeilen kaum messbar. Rund 12.000 Proben dieses Laufs gehören zum Dashboard beim App-Start (`DashboardCardLayout` rund 5.800, `DashboardView.body` rund 2.300), im ersten Lauf kaum vorhanden; nicht Teil dieses Auftrags.
- **Offen:** Eindruck des Eigentümers; Commit nur auf Auftrag.

## 27.11.2026: Dashboard – Hauptthread-Last beim App-Start

- **Auftrag:** Die rund 12.000 Dashboard-Proben aus der Nachmessung zum Doktrin-Bedarf (26.11.2026, 23:31 Uhr, PID 82081) untersuchen und senken; Rechenregeln und sichtbares Verhalten unverändert.
- **Befund (Probe und Messprotokoll derselben PID):** `NSHostingView.minSize()` der Detailspalte 10.976 von 36.485 Proben. Nach jeder Aktualisierung vermisst SwiftUI dafür den ganzen Dashboard-Inhalt bei Breite 0, davon 6.595 Proben im `DashboardCardLayout`; dessen Standard-`explicitAlignment` platziert und vermisst jede Karte erneut. `dashboard.body` bis zum Ende des Charakter-Syncs rund zweimal je Sekunde; je Auswertung Wallet-Übersicht rund viermal, Slot-Kennzahlen sechsmal mit je drei Filtern (1.023 Proben). Versuch im Scratchpad bildet den Mechanismus nach. Einzelheiten in `Documentation/GESCHWINDIGKEIT_2026-11-13.md`, Abschnitt 10 („O3, Dashboard beim App-Start“), dort auch die Korrektur zu T27.
- **Umbau (`ContentView.swift`):** `DashboardCardLayout` vermisst und platziert bei Breite 0 nicht mehr (Größe `.zero`, keine horizontale Ausrichtung; bei echter Breite unverändert die Standardantwort). `DashboardSlotFigure.figure` zählt in einem Durchlauf. Neuer `DashboardWalletPortfolioCache`. Nur im Debug-Build protokolliert `_logChanges()` die Auslöser jeder Dashboard-Auswertung. Rechenregeln, Inhalt, Anordnung und Mindestgröße des Fensters unverändert. `PRODUCT.md` nachgeführt.
- **Prüfung:** neue Suite `DashboardStartupLoadTests` (2 Tests; der erste schlägt ohne die Abkürzung bei Breite 0 fehl). `swift test` grün (841 Core-Tests, 172 App-Tests, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert) `TEST SUCCEEDED`. Keine Planer-Quelle berührt.
- **Nachmessung (Xcode-Instanz des Eigentümers, Neustart 05:48 Uhr, Dashboard 90 s offen, `sample` per PID, nur lesend):** Hauptthread untätig in 28.017 von 42.033 Proben (vorher 5.860 von 36.485). Dashboard 6.235 Proben (vorher 12.865), Mindestgrößen-Abfrage 4.111 (vorher 10.976), Kartenlayout 2.453 (vorher 8.048); je Auswertung Dashboard rund 57 statt 129 Proben bei 110 statt rund 100 Auswertungen. Wallet-Übersicht 0,47 statt 1,59 ms je Aufruf. Der Start verlief insgesamt schneller (Sync nach 25,5 statt 61 s), der Anteil „untätig“ ist deshalb nicht allein der Änderung zuzurechnen. Eine erste Probe um 05:45 Uhr ist nicht vergleichbar (nach rund 10 s Doktrin-Bedarf offen). Auslöser der Auswertungen: 46 von 111 durch Einstellungsänderungen, 31 durch Neuaufbau aus `ContentView`, 18 durch `industrySnapshot`. Einzelheiten in `Documentation/GESCHWINDIGKEIT_2026-11-13.md`, Abschnitt 10 („O3, Nachmessung“).
- **Offen:** Eindruck des Eigentümers; Kennzahlenreihe (`ViewThatFits` fragt die Kartenreihen ohne Breitenvorschlag ab, rund 1.500 Proben); weniger Auswertungen durch Einstellungsänderungen und Neuaufbau (T6); `wealthHistory` und `.task(id:)`-Kennungen je Auswertung (T7). Commit nur auf Auftrag.

## 27.11.2026: Dashboard – Einstellungsabfrage auslagern (Versuch, zurückgenommen)

- **Auftrag:** Die Dashboard-Auswertungen senken, die beim Start durch Einstellungen ausgelöst werden (46 von 111 in der Nachmessung von 05:48 Uhr).
- **Versuch (Scratchpad, SwiftData im Arbeitsspeicher):** Jedes Speichern wertet jede Ansicht mit einer `@Query` des gespeicherten Modelltyps dreimal aus, gleich welcher Filter. Baut die Elternansicht eine Ansicht neu auf, werden ihr die Abfragen ihrer Kinder zugeordnet; das galt in allen geprüften Platzierungen, mit und ohne `.equatable()`.
- **Umgesetzt und zurückgenommen:** Leseansicht `DashboardSettingsReader`, die die `dashboard.*`-Zeilen hielt und nur geänderte Werte übergab, mit Test im Fenster. Alle Suiten waren grün.
- **Nachmessung (Xcode-Instanz des Eigentümers, Neustart 06:16 Uhr, Dashboard 90 s offen, `sample` per PID, nur lesend):** 120 statt 110 Auswertungen; das günstigere Lesen sparte rund 54 Proben, die Leseansicht kostete rund 79. Die Summen waren nicht vergleichbar (Laden erst bei +21 s, auch unberührte Posten 2,5- bis 3-mal niedriger). Einzelheiten in `Documentation/GESCHWINDIGKEIT_2026-11-13.md`, Abschnitt 10 („O3, Versuch: Einstellungsabfrage aus dem Dashboard lösen“).
- **Ergebnis:** Die Leseansicht, ihr Test und der Satz in `PRODUCT.md` sind entfernt. Im Code bleibt nur der berichtigte Kommentar an der Einstellungsabfrage. Rechenregeln und Verhalten entsprechen dem Stand vor dem Versuch.
- **Prüfung nach der Rücknahme:** `swift test` grün (841 Core-Tests, 172 App-Tests, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert) `TEST SUCCEEDED`. Keine Planer-Quelle berührt.
- **Offen:** T6 (Panels als eigene Ansichten mit schmalen Eingaben); weniger Speichervorgänge je Charakter im Sync wäre eine Eigentümerentscheidung. Commit nur auf Auftrag.

## 27.11.2026: Doktrin-Bedarf – Soll allein aus Allumis, Abgleich mit dem Ist

- **Auftrag des Eigentümers (mit zwei Bildern der Seite):** Der Import funktioniert, aber das System weiß nicht, was Soll und was Ist ist und wie viel nachproduziert werden muss. Die Allumis-Vorgaben sollen auf die Items verteilt und mit dem aktuellen Bestand abgeglichen werden, damit er keine eigene Tabelle mehr führen muss.
- **Befund:** „Benötigt“ und „Fehlmenge“ rechneten nur mit dem eigenen Soll je Doktrin (überall 0); „Soll Allumis“ wurde nur angezeigt. Der Übernehmen-Pfeil setzte je Doktrin nur den häufigsten Allumis-Wert, obwohl die Fits einer Doktrin verschiedene Sollwerte haben.
- **Eigentümerentscheide per Rückfrage:** Soll nur aus Allumis (eigenes Soll und Pfeil entfallen, gespeicherter Wert bleibt unangetastet); Ist = alle Sell-Orders am Home Hub; Item in mehreren Fits = Summe; Spalten „Soll · Ist · Fehlmenge“ nebeneinander, Standardsortierung Fehlmenge absteigend.
- **Umsetzung:** `DoctrineDemandAggregator.demands(sources:)` rechnet das Soll je Item aus dem Inhalt der Allumis-Fits (jedes Fit einmal, Rumpf einmal je Fit, ohne Refits) und den Anteil je Doktrin; ohne Allumis-Import ist das Soll `nil`. `DoctrineAllumisMerge` führt dazu `hasAllumisImport`, `allumisFitByFitID` und `allTypeIDs`; Items, die nur ein abweichendes Allumis-Fit enthält, bekommen eine Zeile. Fehlmenge = max(0, Soll − Ist), unbekannt ohne Soll oder Ist. `DoctrineAllumisItemFigures` enthält nur noch Verkäufe und Verluste. Seite: Doktrin-Liste ohne Soll-Feld und Pfeil, Spalte „Soll je Fit“, Hinweis ohne Allumis-Import; Item-Tabelle mit „Soll · Ist · Fehlmenge“ hinter „Fits“, Zählerzeile „Soll aus n Allumis-Fits“, Tooltip „Doktrinen“ mit Anteilen. 16 veraltete Texte in beiden Sprachdateien ersetzt, 14 neue. Vertrag Abschnitt H, `PRODUCT.md`, `PROJECT_STATE.md` nachgeführt.
- **Prüfung:** Doktrin-Suiten 31 Tests grün (neu bzw. umgeschrieben: Soll aus Allumis mit unbekanntem Soll ohne Import, Summe über Fits mit geteiltem Fit, abweichendem Inhalt, Refit und Soll 0, Anteile je Doktrin, Fehlmenge bei unbekanntem Soll, Sortierung). `swift test` grün (841 Core-Tests in 61 Suites, 170 App-Tests in 22 Suites; auch auf dem committeten Stand ohne die offenen Dashboard-Änderungen gebaut und getestet), EVEStaticDataKit 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED`. Keine Planer-Quelle berührt.
- **Nicht geprüft:** Sichtprüfung in der App; die abgeschottete Debug-App hat weder Allumis- noch Home-Hub-Daten, Produktivdaten wurden nicht verwendet.
- **Offen:** Sichtprüfung mit den Daten des Eigentümers, Eigentümerabnahme der von Claude festgelegten Punkte (Abschnitt H); Commit nur auf Auftrag.

## 27.11.2026: Doktrin-Bedarf – Doktrin-Liste in mehreren Spalten

- **Auftrag des Eigentümers (mit Bild):** Die Liste „Doktrinen und Sollbestand“ nimmt zu viel Platz ein (36 Zeilen untereinander); gegebenenfalls mehrere Spalten verwenden.
- **Eigentümerentscheid per Rückfrage:** mehrere Spalten, die Zeilen bleiben zweizeilig (Sollwerte, darunter „x von y Fits“).
- **Umsetzung:** `DoctrineListLayout` bestimmt die Spaltenzahl aus der gemessenen Breite (so viele, wie Spalten von mindestens 408 pt mit Allumis-Spalte bzw. 234 pt ohne mit 16 pt Abstand und Trennlinie passen, höchstens vier) und teilt die sortierte Liste von oben nach unten auf, nur die letzte Spalte darf kürzer sein. Jede Spalte hat den sortierbaren Kopf; Namensspalte mindestens 180 statt 220 pt, Fits 50 statt 70 pt. `DoctrineListRowView` liest die Breiten aus dem Layout. `PRODUCT.md`, Vertrag (Abschnitt H) und `DECISIONS.md` nachgeführt.
- **Prüfung:** neue Suite `DoctrineListLayoutTests` (2 Tests: Spaltenzahl nach Breite mit Grenzen, Aufteilung von oben nach unten). `swift test` grün (841 Core-Tests in 61 Suites, 174 App-Tests in 24 Suites), `xcodebuild test` (Debug, arm64, unsigniert) `TEST SUCCEEDED`; EVEStaticDataKit unberührt, zuletzt am selben Tag grün. Keine Planer-Quelle berührt.
- **Sichtprüfung:** Wegwerf-Kopie im Scratchpad, die direkt auf der Doktrin-Seite startet und aus der Wiki-Bibliothek der Prüfung vom 26.11.2026 künstliche Allumis-Sollwerte erzeugt; eigener Datenordner, eigene Defaults, Hintergrunddienste aus, mit `open -g` ohne Fokuswechsel gestartet, nur ihr Fenster per Fenster-ID aufgenommen, keine Klicks. Bei 1.800 pt Fensterbreite drei Spalten mit 12, 12 und 11 Doktrinen, Köpfe und Trennlinien wie vorgesehen. Kopie, Datenordner und Defaults danach entfernt.
- **Offen:** Eindruck des Eigentümers mit seinen echten Daten; Commit nur auf Auftrag.

## 27.11.2026: CI rot nach e1119b7 – Dashboard-Test wartet auf die Mindestbreite

- **Meldung des Eigentümers:** GitHub meldet „Run failed: CI – main (e1119b7)“.
- **Befund:** CI-Lauf 46040711150 (macos-15-arm64, Swift 6.1.2) scheiterte nur an `DashboardStartupLoadTests.cardRowsAreNotMeasuredForTheZeroWidthMinimumSize`, Zeile 45: `window.contentMinSize.width` war 0 statt mindestens 548. Derselbe Test war im Lauf 46032600529 zu b4c7c72 mit gleichem Image und gleicher Swift-Version grün; die Doktrin-Änderung in e1119b7 berührt das Dashboard nicht. Das Fenster übernimmt die Mindestgröße asynchron, und alle Main-Actor-Tests laufen parallel; der Test dauerte im CI rund 6 s. Lokal (macOS 27.2) war der Fehler nicht nachzustellen: auch ohne Wartezeit, in 12 parallelen Läufen der App-Tests und unter Volllast grün.
- **Korrektur:** Der Test wartet nach den Pumpschritten bis zu 5 s, bis die Mindestbreite angekommen ist (Muster von c83f726), und prüft die Messbreiten danach noch einmal. Geprüft wird dasselbe wie vorher; App-Code unverändert.
- **Prüfung:** auf `HEAD` plus korrigiertem Test in eigenem Ordner (ohne die gleichzeitig laufenden Doktrin-Änderungen einer anderen Sitzung im Arbeitsbaum): `swift test` grün (841 Core-, 174 App-Tests), unter Volllast aller Kerne fünf Läufe der App-Tests grün. `xcodebuild test` und EVEStaticDataKit nicht erneut, weil die App-Tests nur in SwiftPM laufen und kein App- oder Kerncode geändert ist. macOS 15 nicht lokal geprüft; Beleg ist der nächste CI-Lauf.

## 27.11.2026: Doktrin-Bedarf – Statistik mit zwei Top-10-Listen

- **Auftrag des Eigentümers:** Bei den Doktrinen eine Statistik, welches Item am meisten verwendet wird, als Top 10, daneben eine Top 10 mit den meisten Gewinnmöglichkeiten.
- **Eigentümerentscheide per Rückfrage:** „am meisten verwendet“ = in den meisten Fits, Gleichstand nach Soll; „Gewinnmöglichkeiten“ = Gewinn/Stück × Fehlmenge, nur Items mit Fehlmenge und positivem Gewinn; eigenes Panel „Statistik“ unter der Doktrin-Liste, beide Listen nebeneinander, schmal untereinander; Tabellenfilter wirken nicht auf die Listen.
- **Umsetzung:** Kern `DoctrineStockRow.shortfallProfit` (Fehlmenge × Gewinn/Stück; 0 ohne Fehlmenge, unbekannt bei unbekannter Fehlmenge oder bei Fehlmenge mit unbekanntem Gewinn), `DoctrineTopRanking` (höchstens zehn, nur Werte über 0, zählt unbekannte und nicht positive Werte; Gleichstand Soll bzw. Typ-ID) und `DoctrineTopEntrySorter` (Sortierung der zehn Zeilen, Gleichstand nach Platz, „Weg“ Bauen vor Import). App: `DoctrineTopListsModel` wird mit jeder Tabellenberechnung gebaut, `DoctrineTopListsView` (vergleichbar wie die Tabellenzeilen) zeigt beide Listen mit sortierbaren Köpfen, Namen über `EVEItemText` (Kopier-Klick, Verlauf, Hammer), Zahl der nicht gerankten Items und Hinweis ohne Allumis-Import; nebeneinander ab 1.065 pt Panelbreite (`DoctrineTopListLayout`). 15 neue Texte in beiden Sprachdateien. Vertrag Abschnitt I, `PRODUCT.md`, `PROJECT_STATE.md`, `DECISIONS.md` nachgeführt.
- **Prüfung:** neue Tests in `DoctrineStockTests` (4: Gewinnmöglichkeit mit 0, unbekannt und Verlust, Rangfolge „am häufigsten verwendet“ mit Gleichstand nach Soll und Typ-ID, Rangfolge der Gewinnmöglichkeiten mit Zählung, Sortierung der Einträge) und neue Suite `DoctrineTopListsTests` (3: Nebeneinander-Grenze, Modell mit Tooltips nur für gelistete Items, Übersetzungen). `swift test` grün (845 Core-Tests in 61 Suites, 177 App-Tests in 25 Suites, 61 XCTest-Fälle), `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED`; EVEStaticDataKit unberührt. `git diff --check` sauber. Keine Planer-Quelle berührt. Sichtprüfung offscreen: `DoctrineTopListsView` mit 14 künstlichen Zeilen per `ImageRenderer` in einem temporären, danach gelöschten Test gerendert (1.300 pt nebeneinander, 800 pt untereinander, hell und dunkel). Dabei fiel auf, dass die Trennlinie zwischen den Listen das Panel über den Inhalt hinaus streckte; behoben mit fester Höhe des Containers (`fixedSize` senkrecht), danach endet das Panel mit der längeren Liste. Texte über `LocalizedStringKey` (Köpfe, Erklärzeilen) erschienen im Renderer englisch, die über `AppLocalization` deutsch; die Köpfe nutzen denselben Weg wie die der Item-Tabelle, die Übersetzung prüft `DoctrineTopListsTests`.
- **Nicht geprüft:** Ansicht mit den echten Allumis- und Marktdaten des Eigentümers; Produktivdaten wurden nicht verwendet.
- **Offen:** Eindruck und Abnahme des Eigentümers (auch der von Claude festgelegten Punkte in Abschnitt I); Commit nur auf Auftrag.

## 27.11.2026: CI weiter rot – Mindestbreiten-Prüfung des Dashboard-Tests erst ab macOS 26

- **Befund:** Auch der CI-Lauf 46045344012 zu dfcf7f1 scheiterte an derselben Prüfung: Die Mindestbreite des nie gezeigten Testfensters blieb unter macOS 15 auch nach 5 s zusätzlichem Warten 0 (Test 10,2 s). Das Warten aus dfcf7f1 half also nicht; die Annahme „nur zu früh geprüft“ war falsch. Kein anderer App-Test greift global auf Fenster oder die App zu. Auf dem Runner bisher 1× grün, 2× rot; lokal unter macOS 27.2 immer grün.
- **Eigentümerentscheid per Rückfrage:** wie bei a8ceec5 – die Prüfung der Mindestbreite gilt erst ab macOS 26; die Kernprüfung, dass Karten nicht bei Breite 0 vermessen werden, läuft überall.
- **Korrektur:** `DashboardStartupLoadTests` prüft `window.contentMinSize.width >= 548` nur ab macOS 26; das Warten aus dfcf7f1 ist entfernt. App-Code unverändert. `GESCHWINDIGKEIT_2026-11-13.md` nachgeführt.
- **Prüfung:** auf `HEAD` plus korrigiertem Test in eigenem Ordner (ohne die Änderungen einer parallelen Sitzung im Arbeitsbaum): `swift test` grün (841 Core-, 174 App-Tests), Dashboard-Test mit aktiver Mindestbreiten-Prüfung (macOS 27) grün. Beleg für macOS 15 ist der nächste CI-Lauf.

## 28.11.2026: Doktrin-Bedarf – Ist und Differenz in der Top-10-Liste „Am häufigsten verwendet“

- **Auftrag des Eigentümers (mit Bild der Liste aus seiner App):** die Spalten Ist-Wert und Differenz ergänzen, rot für zu wenige, grün für ausreichend viel.
- **Eigentümerentscheide per Rückfrage:** Differenz = Ist − Soll mit Vorzeichen (unter 0 rot, ab 0 grün, sortiert nach dem Wert mit Vorzeichen); ohne Soll „–“ ohne Farbe; die Gewinnliste bekommt keine neuen Spalten.
- **Umsetzung:** Kern `DoctrineStockRow.stockDifference` (Ist − Soll; ein negatives Ist zählt wie bei der Fehlmenge als 0; nil ohne Soll und bei unbekanntem Soll oder Ist; kein Überlauf) und die Sortierspalten `listedQuantity` und `stockDifference`. App: Spalten „Ist“ (vorhandener Text „Current stock“ mit Tooltip wie in der Tabelle) und „Differenz“ hinter „Soll“, `differenceCell` mit Rot/Grün, „–“ ohne Soll, „—“ bei unbekanntem Wert; `DoctrineNumberFormat.signedInteger` (Vorzeichen aus dem Zahlenformat der Sprache). Der erste Klick auf „Differenz“ sortiert aufsteigend, die größte Lücke steht oben. Differenz-Spalte 90 pt, die Listen stehen dadurch erst ab 1.233 statt 1.065 pt nebeneinander. Zwei neue Texte in beiden Sprachdateien. Vertrag Abschnitt I („Ergänzung Ist und Differenz“), `PRODUCT.md`, `PROJECT_STATE.md`, `DECISIONS.md` nachgeführt.
- **Prüfung:** neue Tests in `DoctrineStockTests` (2: Differenz mit Vorzeichen, ohne Soll, unbekannt, negativem Ist und ohne Überlauf; Sortierung von Ist und Differenz mit unbekannten Werten) und in `DoctrineTopListsTests` (1 neu: Vorzeichenformat; Breiten und Übersetzungen erweitert). `swift test` grün (847 Core-Tests in 61 Suites, 178 App-Tests in 25 Suites, 61 XCTest-Fälle), `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 847 Core-Tests; EVEStaticDataKit unberührt. Keine Planer-Quelle berührt. Sichtprüfung offscreen wie am 27.11.2026 mit künstlichen Zeilen (temporärer Test, danach gelöscht): 800 pt untereinander und 1.300 pt nebeneinander, hell und dunkel; Differenz rot und grün mit Vorzeichen, „–“ bei Soll 0 und „—“ bei unbekanntem Ist wie vorgesehen. Köpfe erscheinen im Renderer englisch (wie am Vortag beschrieben).
- **Nicht geprüft:** Ansicht mit den echten Allumis- und Marktdaten des Eigentümers; Produktivdaten wurden nicht verwendet.
- **Offen:** Eindruck und Abnahme des Eigentümers (auch der von Claude festgelegten Punkte der Ergänzung); Commit nur auf Auftrag.

## 28.11.2026: Planer – Produkt in Schritt 3 entfernen und neu berechnen

- **Auftrag des Eigentümers (Bildschirmfoto von Schritt 3 „Lager“):** einen Produktionsauftrag wieder entfernen können, danach den Plan neu berechnen.
- **Eigentümerentscheide per Rückfrage:** nach der Neuberechnung in Schritt 3 bleiben; Entfernen ohne Bestätigungsdialog; das letzte Produkt ist nicht entfernbar; der Button entfernt alle Eingabezeilen des Produkts, weil die Tabelle sie zu einer Zeile zusammenfasst. Festgehalten in `DECISIONS.md`.
- **Umsetzung:** Kern `ProductionInputFormatter.removingProduct(named:from:)` entfernt alle gültigen Zeilen mit genau diesem Produktnamen, so wie die Tabelle gruppiert; Leerzeilen und ungültige Zeilen bleiben, `nil` ohne Treffer. `PlannerStepAccess.step(afterCalculationFrom:keepsStep:)` bleibt mit `keepsStep` im aktuellen Schritt, solange er erreichbar ist, sonst gilt die bisherige Regel. App: `PlannerProductCharacterTable` hat eine Aktionsspalte ohne Sortierkopf mit **Entfernen** und Tooltip. Der Button ist beim letzten Produkt und während einer Berechnung gesperrt. `removeProductInStockStep` ändert die Eingabe, speichert den Entwurf und rechnet mit `calculatePlan(keepsStep: true)` neu, wenn die Berechnung möglich ist; sonst bleibt der Plan als veraltet markiert. Info-Panel „So rechnet der Planer“ (Knoten „Berechnen“), drei neue Tooltip-Texte und der geänderte Info-Text in beiden Sprachdateien; `PRODUCT.md` (Schritttabelle, Abschnitt „Produkt in Schritt 3 entfernen“) nachgeführt. Rechenregeln bleiben unverändert.
- **Prüfung:** neue Tests in `PlannerProfitabilityTests` (2: Entfernen aller Zeilen eines Produkts mit exaktem Namen, Leer- und Fehlerzeilen bleiben; Schritt nach der Berechnung mit `keepsStep`). `swift test` in eigenem Build-Ordner grün (849 Core-Tests in 61 Suites, 178 App-Tests in 25 Suites, 61 XCTest-Fälle), `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED`; EVEStaticDataKit unberührt. `Scripts/check_planner_guide.py --self-test` grün, `git diff --check` sauber.
- **Nicht geprüft:** Klick in der laufenden App (Entfernen, Neuberechnung, Verbleib in Schritt 3, Tooltip am gesperrten Button); die Ansicht selbst hat keinen automatischen Test. Produktivdaten wurden nicht verwendet.
- **Offen:** Sichtprüfung und Abnahme durch den Eigentümer.

## 28.11.2026: Planer – Produkt auch in Schritt 4 entfernen, Verkaufswahl rückt mit

- **Auftrag des Eigentümers (Bildschirmfoto von Schritt 4 „Kosten“):** auch in der Tabelle „Rentabel?“ ein Item entfernen und den Plan automatisch neu berechnen.
- **Eigentümerentscheide per Rückfrage:** auch das vorhandene „Entfernen“ im Warnblock bei unrentablen Produkten rechnet jetzt sofort neu; der neue Button steht in einer eigenen Spalte am Ende der Tabelle. Aus Schritt 3 übernommen: keine Rückfrage, letztes Produkt gesperrt, gesperrt während einer Berechnung. Festgehalten in `DECISIONS.md`.
- **Befund beim Umsetzen:** Die Verkaufswahl je Produkt (`PlannerProductDecisionDraft`) ist unter „Zeile:Produkt“ gespeichert. Nach dem Entfernen rücken die Zeilen darunter nach oben, und nach der Neuberechnung hätten diese Produkte ihre Verkaufswahl und Allianzeingabe verloren. Das betraf auch das am selben Tag gebaute Entfernen in Schritt 3.
- **Umsetzung:** Kern `ProductionInputLineRemoval` (neue Eingabe, entfernte Zeilennummern, `lineNumber(after:)`). `ProductionInputFormatter.requestRemoval` entfernt die eigene Zeile, wenn dort noch derselbe Auftrag steht, sonst die erste gleiche Zeile. `productRemoval` ersetzt `removingProduct` aus dem ersten Schritt; `removing` bleibt als Kurzform. App: `PlannerProductDecisionDraft.moving(_:after:)` schreibt die Schlüssel um und verwirft die der entfernten Zeilen. `applyInputRemoval` in `PlannerView` (Eingabe, Entwurf, Verkaufswahl, Neuberechnung mit `keepsStep`) gilt für Schritt 3, die neue Spalte und den Warnblock. `PlannerSaleChoiceTable` hat die Spalte **Entfernen** mit Tooltip; gesperrt beim letzten Produkt, während einer Berechnung und bei einer Zeile, die seit der Berechnung nicht mehr so in der Eingabe steht. Info-Panel (Knoten „Berechnen“ und „Trotzdem produzieren“), zwei neue Tooltip-Texte und zwei geänderte Info-Texte in beiden Sprachdateien. `PRODUCT.md` (Schritttabelle, Abschnitt „Produkt in Schritt 3 oder 4 entfernen“, Absatz „Trotzdem produzieren“) nachgeführt. Rechenregeln bleiben unverändert.
- **Prüfung:** neue Tests in `PlannerProfitabilityTests` (2: Zeilennummern nach dem Entfernen, eigene Zeile bei gleichen Aufträgen; Produkt-Test auf die neue API umgestellt) und die neue Suite `PlannerInputRemovalTests` (2: Verkaufswahl rückt mit, fremde Schlüssel bleiben, Produktname mit Doppelpunkt). `swift test` in eigenem Build-Ordner grün (851 Core-Tests in 61 Suites, 180 App-Tests in 26 Suites, 61 XCTest-Fälle), `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED`; EVEStaticDataKit unberührt. `git diff --check` sauber.
- **Nicht geprüft:** Klicks in der laufenden App (beide Tabellen, Warnblock, Erhalt der Verkaufswahl nach der Neuberechnung, Tooltips an gesperrten Buttons); die Ansichten selbst haben keinen automatischen Test. Produktivdaten wurden nicht verwendet.
- **Offen:** Sichtprüfung und Abnahme durch den Eigentümer. Beide Schritte (3 und 4) auf Auftrag in einem Commit festgehalten und nach `origin/main` gepusht.

## 28.11.2026: Industrie – Produktionsstatistik aus ESI-Charakterjobs

- **Auftrag des Eigentümers:** aus den ESI-Abrufen der Charakterslots eine „ewige“ Statistik der produzierten Items anlegen: Kategorie (Fertigung, Erfindung, Reaktion usw.), Item, Anzahl der Runs, Anzahl der daraus produzierten Items. Keine Items aus dem Planer, nur ESI; Reaktionen gehören dazu.
- **Ausgangslage:** Die App ruft die Charakterjobs bereits mit `include_completed=true` ab, speicherte aber nur den jeweils letzten Snapshot je Charakter im `AppSetting` `dashboard.industry-jobs.<id>` und überschrieb ihn. ESI liefert abgeschlossene Jobs nur etwa 90 Tage rückwirkend, eine Historie gab es nicht.
- **Eigentümerentscheide per Rückfrage:** nur ausgelieferte Jobs zählen; Fertigung/Reaktion Runs × SDE-Ausbringung, Erfindung Runs = Versuche und Items = erfolgreiche Runs, Kopieren Runs = Items = Kopien, ME/TE-Forschung Runs = Stufen ohne Items; eigener Bereich nach „Produktionsübersicht“; Charakter- und Zeitraumfilter, Spalten „Jobs“ und „Zuletzt“; Startsortierung Kategorie, dann Item A–Z; Statistik bleibt beim Trennen eines Charakters; nur Charakterjobs. Festgehalten in `DECISIONS.md`.
- **Umsetzung:**
  - Kern: `IndustryJobHistoryStore` (eigene SQLite-Datei `industry/industry-job-history.sqlite`, Schema 1, nutzt die SQLite-Hülle des Handelslogbuchs). Upsert je Job-ID, nichts wird gelöscht; Endstatus werden nie durch einen laufenden Stand überschrieben, ein neuerer laufender Stand nie durch einen älteren, erfolgreiche Runs und Fertigstellungsdatum nie durch `NULL`.
  - Kern: `ProductionStatistics` (nur `delivered`, Filter, Zeilen je Kategorie und Item, `ProductionStatisticsItems` bekannt/unbekannt/kein Produkt, Zählung unbekannter Aktivitäten), `ProductionStatisticsOutputTable` aus `manufacturingDefinitions()`/`reactionDefinitions()`, `ProductionStatisticsComparator` (fehlende Werte aufsteigend hinten, absteigend vorn; Kategorie hält Items A–Z; Gleichstand Rang, Type-ID).
  - App: `RuntimeState.recordIndustryJobHistory` in `syncCharacter` und `connectCharacter` (Fehler lassen den Sync nicht scheitern), `loadProductionStatistics` mit einmaliger Übernahme der gespeicherten Snapshots und Nachladen, wenn während des Ladens neue Jobs kamen. `ProductionStatisticsView` mit nativer Tabelle, `EVEItemText`, Charakter- und Zeitraumfilter, Kopierziel für den gewählten Charakter, Zuständen und Legende. Bereich `productionStatistics` in der Gruppe Industrie. 21 neue Texte in beiden Sprachdateien. Neue Dateien im Xcode-Projekt eingetragen.
  - Doku: `PRODUCT.md` (Navigation, Bereichstabelle, Abschnitt „Produktionsstatistik“), `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`.
- **Prüfung:** neue Suites `IndustryJobHistoryStoreTests` (6), `ProductionStatisticsTests` (14), `ProductionStatisticsViewTests` (4: Erfassung und Übernahme in die eigene Datei, Dekodieren der gespeicherten Snapshots, Übersetzungen, Navigation); `HUDNavigationGroupTests` angepasst. `swift test` grün (871 Core-Tests in 63 Suites, 184 App-Tests in 27 Suites, 61 XCTest-Fälle), `swift test --package-path Packages/EVEStaticDataKit` 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 871 Core-Tests. `git diff --check` sauber, keine Planer-Quelle berührt. Sichtprüfung offscreen: `ProductionStatisticsView` in einem unsichtbaren Fenster eines temporären, danach gelöschten Tests gerendert, mit künstlichen Jobs zweier Testcharaktere und einer Kopie des öffentlichen SDE-Katalogs in einem temporären Datenordner (hell und dunkel). Werte stimmten (z. B. 80 Runs Antimatter Charge S = 8.000, Erfindung 10 Versuche = 4 Kopien, Forschung „—“, ungelöster Typ „–“, laufende und abgebrochene Jobs ausgeblendet). Dabei fiel auf, dass das Label des Zeitraum-Schalters senkrecht umbrach und die Charakterauswahl eingerückt stand; behoben mit natürlicher Breite (`fixedSize`). Texte über `LocalizedStringKey` erschienen im Renderer englisch (wie am 27.11.2026 beschrieben).
- **Nicht geprüft:** echter Charakter-Sync gegen ESI, Ansicht in der laufenden App (Verlaufslink und Hammer brauchen den Host des Hauptfensters), Klicks auf Filter und Spaltenköpfe. Produktivdaten wurden nicht verwendet.
- **Offen:** Live-Prüfung und Abnahme durch den Eigentümer, auch der von Claude festgelegten Punkte; Commit nur auf Auftrag.

## 28.11.2026: Industrie – Produktionsstatistik mit Wert und Kategorienfilter

- **Auftrag des Eigentümers:** eine grobe Wertigkeit der produzierten Items ergänzen (keine exakte Bewertung, kein Abzug von Kosten oder Verbrauch), etwa produzierte Menge × Main-Hub-Buy-Preis, gerundet auf Mio./Mrd. je nach Größe, sortierbar; dazu ein Filter nach Kategorie. Ein Gewinn aus einer Kauf-/Verkaufshistorie wäre „genial“, falls die Historie vorhanden ist.
- **Eigentümerentscheide per Rückfrage:** Wert nur für Fertigung und Reaktion; ohne Buy-Order am Main Hub der ESI-Durchschnittspreis als gekennzeichneter Ersatz; Kategorienfilter als Mehrfachauswahl; Gesamtwert in der Statuszeile; Gewinn später als eigener Schritt. Festgehalten in `DECISIONS.md`.
- **Umsetzung:**
  - Kern: `ProductionStatisticsPriceTable` (Main-Hub-Buy vor ESI-Durchschnitt, nicht positive oder ungültige Preise unbekannt), `ProductionStatisticsValue` (`estimated` mit Preisquelle, `unknown`, `notApplicable`), `ProductionStatisticsCategory.hasMarketValue`, Wert je Zeile, Gesamtwert, Zahl der Zeilen ohne Preis und mit Ersatzpreis, Kategorienfilter in `ProductionStatistics.result`, Sortierspalte `value`.
  - App: `RuntimeState.loadProductionStatisticsPrices` liest den letzten Main-Hub-Marktbestand als kurzzeitiger Verbraucher (danach freigegeben) und die ESI-Referenzpreise über `JitaMarketService.adjustedPriceSnapshot` (Durchschnitt, ohne diesen Referenzpreis, wie im Dashboard); `applyProductionStatisticsPrices` übernimmt sie. Ansicht: Spalte „Wert (ca.)“ (gerundet mit einer Nachkommastelle, ESI-Ersatz mit „*“ und grau, Tooltips), Gesamtwert, Preisquelle mit Zeit des Main-Hub-Punkts und Hinweise ohne Main-Hub-Punkt oder ESI-Preise in der Statuszeile, Kategorienmenü mit Häkchen und den Schnellwahlen „Alle Kategorien zeigen“ und „Nur Fertigung und Reaktion“, Leerzustand ohne Kategorie. Der Rundungs-Formatierer `compactISK` des Produktionsbuchs ist jetzt dateiübergreifend nutzbar (neuer Parameter `maximumFractionDigits`, Standard unverändert). Zähltexte in der Form „Zeilen ohne Preis: 1“, auch die bisherigen „Ausgelieferte Jobs: … · Zeilen: …“ und der Hinweis auf unbekannte Aktivitäten. 17 neue Texte, vier umbenannt, in beiden Sprachdateien.
  - Doku: `PRODUCT.md` (Spalten, Wert, Gesamtwert, Filter, Sortierung), `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`.
- **Prüfung:** fünf neue Tests in `ProductionStatisticsTests` (Preisvorrang und Ersatz, Wert nur Fertigung/Reaktion mit Summe und Ersatzzählung, unbekannte Items oder fehlender Preis außerhalb der Summe, Kategorienfilter samt unbekannter Aktivität, Sortierung nach Wert), Übersetzungstest erweitert. `swift test` grün (876 Core-Tests in 63 Suites, 184 App-Tests in 27 Suites, 61 XCTest-Fälle), `swift test --package-path Packages/EVEStaticDataKit` 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 876 Core-Tests. `git diff --check` sauber, keine Planer-Quelle berührt. Sichtprüfung offscreen wie zuvor in einem temporären, danach gelöschten Test, mit künstlichen Jobs, öffentlichem SDE und einem Test-ESI-Transport mit festen Preisen (kein Netz): einmal nur ESI-Preise (alle Werte mit „*“, Hinweis ohne Main-Hub-Punkt), einmal mit gesetzten Main-Hub-Preisen (600.000 × 20 ISK ≈ 12 Mio., 8.000 × 32.000 ISK ≈ 256 Mio., Gesamt ≈ 292 Mio.). Dabei fiel „1 Zeilen ohne Preis“ auf; behoben mit der Form „Zeilen ohne Preis: 1“.
- **Nicht geprüft:** echte Main-Hub-Preise aus einem Hub-Scan, echter ESI-Preisabruf, Kategorienmenü und Klicks in der laufenden App. Produktivdaten wurden nicht verwendet.
- **Offen:** Live-Prüfung und Abnahme durch den Eigentümer; Gewinn aus Kauf-/Verkaufshistorie als eigener späterer Schritt; Commit nur auf Auftrag.

## 28.11.2026: Industrie – Produktionsstatistik mit Jobkosten und Rohertrag

- **Vorlauf:** Auf Wunsch des Eigentümers geprüft, welche Historie eine Gewinnrechnung trägt: das Wallet-Logbuch (alle persönlichen Transaktionen und Journalbuchungen dauerhaft), das ESI-Jobfeld `cost` (bisher nicht dekodiert), die regionale ESI-Markthistorie (Tagesdurchschnitt, etwa 13 Monate), die Main-Hub-Tageswerte (90 Tage) und die SDE-Materialien mit der ME aus dem Blueprint-Snapshot. Die Verkaufsbelege hängen an Planer-Zeilen und scheiden aus. Vorgeschlagen: A (geschätzter Rohertrag je Job), B (realisierter Gewinn aus dem Wallet) und C (nur Jobkosten).
- **Auftrag des Eigentümers:** „C und A umsetzen“.
- **Eigentümerentscheide per Rückfrage:** Preise am Produktionstag (ESI-Tagesdurchschnitt der Main-Hub-Region, Produkt am Fertigstellungs-, Material am Starttag), je Job eingefroren; ME der Blaupause, sonst Vorgabe, ohne Struktur-Boni; Jobkosten für alle Kategorien, Materialwert und Rohertrag nur für Fertigung und Reaktion; drei Spalten plus Summe. Festgehalten in `DECISIONS.md`.
- **Umsetzung:**
  - ESI: `ESIIndustryJobDTO.cost` (optional, ältere Snapshots dekodieren weiter).
  - Speicher: `IndustryJobHistoryStore` Schema 2 mit den Spalten `cost` und `blueprint_id` (per `COALESCE` nie durch fehlende Werte ersetzt) und der Tabelle `job_valuations` (`INSERT OR IGNORE`, also eingefroren). Migration 1 → 2 erhält alle Jobs.
  - Markt: `MarketTypeDailyPrices` und `MarketDailyPriceSnapshot` (letzter Handelstag bis 7 Tage vor dem Datum), `TradeHubMarketService.dailyPriceHistory` über dieselben Anfragen und denselben Cache wie `volumeHistory`.
  - Kern: Materialien in `ProductionStatisticsOutputTable`, `ProductionJobValuator` (Materialmengen über `IndustryPlanner.manufacturingMaterialQuantity` mit Strukturfaktor 1, Reaktionen ohne ME; wartet bei fehlender Preisreihe oder unbekanntem Rezept), `ProductionStatisticsAmount`, Zeilen mit Jobkosten, Materialwert und Rohertrag, Summen und offene Bewertungen, Sortierspalten.
  - App: `RuntimeState.valueProductionStatisticsJobs` (offene Jobs, Klassifikation für die ME-Vorgabe, Preisabruf mit Fortschritt, Einfrieren, Hinweise ohne Main Hub oder bei fehlenden Preisreihen). Die Ansicht übergibt die ME je Blueprint-Item aus den Blueprint-Snapshots aller Charaktere. Spalten „Jobkosten“, „Materialwert“ und „Rohertrag (ca.)“ (negativ rot), Rohertragszeile mit Fortschritt und Hinweisen, schmalere Spalten. 16 neue Texte in beiden Sprachdateien.
  - Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`.
- **Prüfung:** neue Tests in `IndustryJobHistoryStoreTests` (3: Kosten und Blueprint-ID, eingefrorene Bewertungen, Migration einer v1-Datei) und `ProductionStatisticsTests` (8: `cost` aus ESI und alten Snapshots, Tagespreis-Regel, Bewertung mit ME und Stichtagen, Reaktion ohne ME und fehlender Handel, Warten auf Preisreihen und unbekannte Rezepte, Summen je Zeile, unbekannte Bestandteile, Sortierung mit negativem Rohertrag); Übersetzungstest erweitert. `swift test` grün (887 Core-Tests in 63 Suites, 184 App-Tests in 27 Suites, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 887 Core-Tests. `git diff --check` sauber, keine Planer-Quelle geändert (`IndustryPlanner` nur aufgerufen). Sichtprüfung offscreen in einem temporären, danach gelöschten Test mit künstlichen Jobs, öffentlichem SDE und einem Test-ESI-Transport mit Preisen und Markthistorie (kein Netz). Dabei lief die echte Kette in `RuntimeState`: drei Jobs bewertet, Rechnung von Hand nachgerechnet (z. B. Ferrogel 8.000 × 31.000 − 72,9 Tsd. − 4,5 Mio. ≈ 243,4 Mio., Antimatter ≈ −1,8 Mio. rot, Caracal ohne Jobkosten „–“). Zwei Befunde: Der erste Test-Transport prüfte den Pfad mit abschließendem Schrägstrich und lieferte 404, ein Fehler nur im Test; und bei 1.500 pt Breite fiel „Zuletzt“ aus der Tabelle, behoben mit schmaleren Spalten.
- **Nicht geprüft:** echter ESI-Abruf von Jobkosten und Markthistorie, Bewertung mit echten Jobs und der ME aus echten Blueprint-Snapshots, Ansicht in der laufenden App. Produktivdaten wurden nicht verwendet.
- **Offen:** Live-Prüfung und Abnahme durch den Eigentümer; Weg B (realisierter Gewinn aus dem Wallet) ist nicht beauftragt; Commit nur auf Auftrag.

## 28.11.2026: Industrie – Produktionsstatistik mit BPC-Kosten

- **Auftrag des Eigentümers:** die Regel „Jobs, deren Blaupause das aktive SDE nicht kennt, bleiben unbewertet“ ändern zu BPC-Kosten als Durchschnittswert aus den öffentlichen Verträgen mit BPC; ohne Angebote 0 ISK und Warnung.
- **Eigentümerentscheide per Rückfrage:** BPC-Kosten für alle Fertigungsjobs mit Kopie (Kopie im Blueprint-Snapshot oder dort nicht mehr vorhanden), Originale kostenlos; Ø Vertragspreis je Run × Job-Runs; bei nicht bereitem Index warten statt einfrieren; eigene Spalte „BPC-Kosten“, Kosten im Rohertrag. Die wörtliche SDE-Regel bleibt damit unverändert. Festgehalten in `DECISIONS.md`.
- **Umsetzung:** Speicherschema 3 mit der Tabelle `job_blueprint_copy_costs` (`INSERT OR IGNORE`). Kern: `IndustryJobBlueprintCopyCost`, `ProductionBlueprintCopyCostValuator` (Durchschnitt je Run nur aus zuordenbaren Einzelkopie-Angeboten nach `isAttributableBlueprintOffer`, Art aus dem Snapshot; „unbekannt“ und nicht gefunden zählen als Kopie), `ProductionStatisticsCategory.usesBlueprintCopies` (nur Fertigung), Zeilenspalte `blueprintCopyCost` mit Zahl der Jobs ohne Angebot, Rohertrag mit BPC-Kosten, offene und 0-ISK-Jobs im Ergebnis. App: `RuntimeState.valueProductionStatisticsBlueprintCopies` liest nur den lokalen Index (`includedOfferSnapshot`, 500 je Blaupause, Regionsbereich der öffentlichen Verträge) und wartet ohne `hasCompleteSearchCoverage`. `ProductionStatisticsBlueprintInventory` liefert ME und Art je Blueprint-Item. Ansicht: Spalte „BPC-Kosten“ mit Warnsymbol und Tooltip, Warn- und Wartehinweis sowie „Jobs ohne BPC-Kosten“ in der Statuszeile; „Zuletzt“ zeigt nur noch das Datum (Zeit im Tooltip), die Spalten sind schmaler, damit elf Spalten bei 1.400 pt passen. Acht neue Texte, ein Tooltip-Text um „− BPC-Kosten“ geändert. Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`.
- **Prüfung:** neue Tests in `IndustryJobHistoryStoreTests` (1: BPC-Kosten eingefroren; Migrationstest prüft die neue Tabelle) und `ProductionStatisticsTests` (4: Durchschnitt nur aus Einzelkopie-Angeboten, Art Original/Kopie/unbekannt/nicht gefunden und 0 ISK ohne Angebot, BPC-Kosten im Rohertrag der Fertigung und nicht der Reaktion, Warten auf BPC-Kosten); Übersetzungstest erweitert. `swift test` grün (892 Core-Tests in 63 Suites, 184 App-Tests in 27 Suites, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 892 Core-Tests. `git diff --check` sauber, keine Planer-Quelle geändert. Sichtprüfung offscreen in einem temporären, danach gelöschten Test mit künstlichen Jobs, öffentlichem SDE und Test-ESI-Transport, ohne Vertragsindex: Wartehinweis, „–“ bei BPC-Kosten und Rohertrag der Fertigung, „—“ bei Reaktion und Erfindung; bei 1.400 pt fielen „Jobs“ und „Zuletzt“ zunächst aus der Tabelle, behoben mit schmaleren Spalten und Datum ohne Uhrzeit.
- **Nicht geprüft:** BPC-Kosten mit einem echten, vollständigen Vertragsindex und echten Blueprint-Snapshots; Warnsymbol bei 0 ISK nur per Test, nicht im Bild. Produktivdaten wurden nicht verwendet.
- **Offen:** Live-Prüfung und Abnahme durch den Eigentümer; Grenze: Originale nur in Corporation-Hangars zählen wie Kopien; Commit nur auf Auftrag.

## 28.11.2026: Industrie – Produktionsstatistik mit 30-Tage-Durchschnitt

- **Anlass:** Frage des Eigentümers, warum die Ark nicht richtig berechnet wird.
- **Befund** (nur lesend an Kopien der lokalen Job-Datei, der Blueprint-Snapshots und des ESI-Caches; die Kopien wurden danach gelöscht): Vier ausgelieferte Ark-Jobs, je 1 Run, Jobkosten 420–440 Mio., BPC-Kosten Ø 121 Mio. je Run aus 33 Verträgen; die Ark-Blaupausen sind Kopien mit mehreren Runs. Die Rechnung folgte der Regel exakt (7,10, 7,64 und 6,57 Mrd. Materialwert nachgerechnet). Der September-Job blieb ohne Materialwert, weil „Capital Linear Shield Emitter“ und „Capital Nanoelectrical Microprocessor“ in The Forge vom 5. bis 12.09. nicht gehandelt wurden; dadurch zeigte die ganze Zeile „–“. Einzelne Tagespreise beruhen auf sehr wenigen Stück (Antimatter Reactor Unit 1,6 Mio. aus einem Stück). Das Minus der bewerteten Arks (−1,2 bis −2,1 Mrd.) entsteht vor allem, weil die selbst gebauten Komponenten zum Marktpreis zählen; auch ein 30-Tage-Durchschnitt lässt die Ark bei −2,0 bis −2,5 Mrd.
- **Eigentümerentscheide per Rückfrage:** zuerst den 30-Tage-Durchschnitt statt des Tagespreises, nach Volumen gewichtet; vorhandene Bewertungen einmal neu berechnen. Festgehalten in `DECISIONS.md`.
- **Umsetzung:** `MarketTypeDailyPrices` hält jetzt auch das Tagesvolumen und bietet `volumeWeightedAverage(endingOn:days:)` (30 Tage bis einschließlich Stichtag, Tage ohne Handel zählen nicht); die bisherige Tagesregel mit 7-Tage-Lücke ist entfernt. `ProductionJobValuator.ruleVersion = 2`; `IndustryJobValuation.ruleVersion`. Speicherschema 4 ergänzt `job_valuations.rule_version` (bestehende Zeilen 1); `recordValuations` ersetzt eine Bewertung nur durch eine neuerer Regel. `recordsNeedingValuation` nimmt ältere Regeln wieder auf, die Statistik nutzt nur Bewertungen der aktuellen Regel. Zwei Tooltip-Texte in beiden Sprachdateien angepasst. Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`.
- **Prüfung:** neue bzw. angepasste Tests: Volumengewichtung und Fenstergrenzen, Bewertung mit Fenster (spätere und zu alte Tage außen vor), Ersetzen einer Bewertung älterer Regel genau einmal (Store), ältere Regel wird wieder offen und nicht gemischt (Statistik). `swift test` grün (894 Core-Tests in 63 Suites, 184 App-Tests in 27 Suites, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 894 Core-Tests. `git diff --check` sauber, keine Planer-Quelle geändert.
- **Nicht geprüft:** Neubewertung in der App des Eigentümers mit echten Daten; keine erneute Sichtprüfung, da sich nur Zahlen und Tooltips ändern.
- **Offen:** Folgefrage „Eigenfertigung zu Eigenkosten“ (selbst gebaute Vorprodukte zu eigenen Herstellkosten, ohne doppelte Zählung); Struktur- und Rig-Boni; Teilsummen; Commit nur auf Auftrag.

## 28.11.2026: Industrie – Produktionsstatistik mit Eigenkosten (Rohertrag Kette)

- **Auftrag des Eigentümers:** „Eigenfertigung zu Eigenkosten“ als Folge des Ark-Befunds: selbst gebaute Vorprodukte sollen nicht zum Marktpreis zählen.
- **Eigentümerentscheide per Rückfrage:** zwei Roherträge (Markt mit Summe, Kette ohne Summe, Materialwert bleibt Markt mit Eigenkosten im Tooltip); Eigenkosten = Ø der eigenen Jobs des Materials, fertig in den 30 Tagen vor dem Start, nach Stückzahl gewichtet; Herstellkosten je Stück = Material (rekursiv zu Eigenkosten) + Jobkosten + BPC-Kosten; vorhandene Bewertungen einmal neu berechnen. Festgehalten in `DECISIONS.md`.
- **Umsetzung:** `IndustryJobValuation.ownMaterialValue` und `ownCostMaterialCount`, Speicherschema 5, `ProductionJobValuator.ruleVersion = 3` (Bewertung mit `ownUnitCosts`; Material ohne Marktpreis, aber mit Eigenkosten zählt im Eigenkostenwert). Neu: `ProductionOwnCostResolver` (Quelljobs je Produkt, Fenster bis einschließlich Start, `.waiting` bei unbewerteter Quelle oder fehlenden BPC-Kosten einer Fertigungsquelle, Ausschluss bei fehlenden Jobkosten, unvollständigem Materialwert oder unbewertbarem Rezept). Zeilen: `ownMaterialValue`, `chainGrossProfit`, Sortierspalte; die Statuszeilensumme bleibt der Markt-Rohertrag. `RuntimeState`: Bewertung in Fertigstellungsreihenfolge mit den im selben Lauf bewerteten Vorprodukten, Hinweis auf wartende Jobs; BPC-Kosten jetzt vor der Bewertung, Originale sofort ohne Vertragsindex. Ansicht: Spalten „Rohertrag (Markt)“ und „Rohertrag (Kette)“, Tooltip des Materialwerts mit Eigenkosten, schmalere Spalten (zwölf Spalten bei 1.400 pt). Vier neue Texte, zwei umbenannt. Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`.
- **Prüfung:** neue Tests in `ProductionStatisticsTests` (4: Eigenkosten ersetzen Marktpreise und decken fehlende Marktpreise ab; Ø der eigenen Jobs im 30-Tage-Fenster mit Gewichtung und Ausschlüssen; Warten auf unbewertete Quellen, ältere Regel und fehlende BPC-Kosten; Ketten-Rohertrag ohne Summe), Store-Test um die neuen Felder erweitert, Übersetzungstest angepasst. Erster `swift test`-Lauf: ein Fehler in `StoreFullRestoreTests` („Bad file descriptor“ beim Schreiben einer `-wal`-Datei im Temp-Ordner; nicht berührter Bereich), danach dieser Test 4× einzeln grün und der zweite Gesamtlauf grün (898 Core-Tests in 63 Suites, 184 App-Tests in 27 Suites, 61 XCTest-Fälle). EVEStaticDataKit 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert) `TEST SUCCEEDED` mit 898 Core-Tests. `git diff --check` sauber, keine Planer-Quelle geändert. Sichtprüfung offscreen (temporärer, danach gelöschter Test, künstliche Jobs, öffentlicher SDE, Test-ESI-Transport ohne Netz): bei 1.400 pt fiel „Zuletzt“ zunächst aus der Tabelle, behoben mit schmaleren Spalten.
- **Nicht geprüft:** Neubewertung und Ketten-Rohertrag mit den echten Jobs des Eigentümers (Ark-Kette); Eigenkosten mit echten BPC-Kosten aus einem vollständigen Vertragsindex. Produktivdaten wurden nicht verwendet.
- **Offen:** Abnahme durch den Eigentümer; Struktur- und Rig-Boni sowie Teilsummen weiter offen; der unzuverlässige Wiederherstellungs-Test ist nicht untersucht; Commit nur auf Auftrag.

## 28.11.2026: Industrie – Produktionsstatistik: Boni, alle früheren Jobs, Verkaufspreis, Erfindung

- **Anlass:** Die Ark zeigte weiter rund −2 Mrd., der Eigentümer macht 0,5–1 Mrd. Gewinn je Ark. Frage: „welchen Fehler machen wir in den formeln?“
- **Befund** (nur lesend an Kopien der Job-Datei, des ESI-Caches und des Wallet-Logbuchs, danach gelöscht): Eine Nachrechnung der Kette traf die App-Werte exakt (Rohertrag Kette −0,67 / −0,55 / −0,46 / −1,26 Mrd.); die Komponenten-Jobs hatten ME 10 aus der Blaupause. Ursachen: fehlende Struktur- und Rig-Boni auf jeder Stufe (größter Posten, geschätzt +0,4–0,6 Mrd. je Ark); 30-Tage-Fenster zu kurz für Vorratsproduktion (letzte Ark −1,26 → −0,52 Mrd. mit allen früheren Jobs); Ark-Verkäufe per Vertrag 6,4 / 6,3 / 6,3 Mrd. gegen Markt-Ø 6,06–6,3 Mrd.; BPC-Vertragspreis 121 Mio. je Run, obwohl der Eigentümer seine Ark-Kopien selbst erfindet (geschätzt rund 35 Mio. je Run). Mit allen vier Korrekturen +0,35 bis +0,56 Mrd. für die drei späteren Arks; die September-Ark bleibt bei etwa ±0, weil ihre Komponenten vor Beginn der Job-Historie gebaut wurden.
- **Eigentümerentscheide per Rückfrage:** „Alle vier“; Boni aus der konfigurierten Struktur (EVE-Struktur-ID = Anlage des Jobs), ohne passende Struktur kein Bonus mit Hinweis; alle früheren eigenen Jobs; Ø eigene Verkäufe der 60 Tage nach Fertigstellung, live, ohne Gebühren; BPC als Erwartungswert der eigenen Erfindung. Festgehalten in `DECISIONS.md`.
- **Umsetzung:** Speicherschema 6 (`industry_jobs.facility_id`, `job_valuations.material_multiplier(_source)`, `job_blueprint_copy_costs.cost_source` und `rule_version`, Upsert nur bei neuerer Regel). Kern: Bewertungsregel 4 mit `materialMultiplier` in `IndustryPlanner.manufacturingMaterialQuantity`; `ProductionOwnCostResolver` ohne Zeitgrenze und nur mit BPC-Kosten der aktuellen Regel; `ProductionBlueprintCopyCostValuator.ruleVersion = 2`, `inventionCost(record:costPerRun:)`, `inventedBlueprints`; `ProductionStatisticsSalePrices` (Marktverkäufe und Verträge mit nur einer Item-Sorte, doppelte Zeilen einmal, 60-Tage-Fenster) im Ergebnis, Zähler für eigene Verkaufspreise und fehlende Strukturen. `RuntimeState`: Verkaufspreise beim Laden aus dem Wallet-Logbuch, Multiplikator aus `productionBasis.structures` (`materialMultiplier(for:)` bzw. `reactionMaterialMultiplier`), BPC-Kosten selbst erfundener Kopien über das vorhandene `inventionCost` mit Decryptor aus ME/TE (`OwnedBPCValuation.decryptorCandidates`) und den Skills des Erfinders. Ansicht: Skills und ME/TE der Blaupausen an die Bewertung, neue Tooltips und Hinweise. Drei neue Texte, vier umformuliert. Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`.
- **Prüfung:** neue bzw. angepasste Tests: Struktur-Multiplikator in der Mengenrechnung, Eigenkosten aus allen früheren Jobs, eigene Verkaufspreise (Markt, Einzelsorten-Vertrag, doppelte Zeile, Fenster, Rohertrag mit Verkaufspreis), Erfinder-Zuordnung und Erfindungskosten samt Neubewertung alter BPC-Regel, Speicherung von Anlage, Multiplikator und BPC-Regel. `swift test` grün (902 Core-Tests in 63 Suites, 184 App-Tests in 27 Suites, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert) `TEST SUCCEEDED` mit 902 Core-Tests. `git diff --check` sauber, keine Planer-Quelle geändert. Keine neue Sichtprüfung, da keine neuen Spalten.
- **Nicht geprüft:** die Neubewertung mit den echten Daten des Eigentümers (Strukturkonfiguration, Erfinder-Skills, Verkäufe); die Anlage füllt sich erst beim nächsten Sync bzw. beim Öffnen aus den gespeicherten Job-Snapshots. Produktivdaten wurden nicht als Testdaten verwendet.
- **Offen:** Abnahme durch den Eigentümer; Jobs vor Beginn der Historie bleiben mit Marktpreisen; Commit nur auf Auftrag.

## 28.11.2026: Hub-Chancen – BPC-Umlage aus Vertragsmedian und Mindestwert-Slider

- **Auftrag des Eigentümers:** In den Marktchancen die BPC-Kosten als Umlage einbeziehen, als Durchschnittswert der BPCs aus öffentlichen Verträgen; ohne Vertrag ein Hinweis, dass die BPC-Kosten fehlen. Dazu Filter mit Slidern für Mindest-ROI, ISK/h und Gewinn bzw. tägliches Gewinnpotenzial, mit Umschalter zwischen den beiden Gewinnkennzahlen.
- **Eigentümerentscheide per Rückfrage:** Vertragsumlage ersetzt „ISK je Run“ (Fertigungszeilen ohne eigene BPC-Route und „Eigene BPCs vorhanden“); ohne Vertrag ohne BPC-Anteil rechnen und markieren; Median je Run; Stufen-Slider mit Zahlenfeld (ROI 0–100 %, ISK-Stufen bis 1 Mrd.). Festgehalten in `DECISIONS.md` samt der von Claude festgelegten Punkte.
- **Umsetzung:** Kern: `ManufacturingOpportunityBlueprintContractPrice.median(offers:)`, `ManufacturingOpportunityBlueprintAllocation`, `ManufacturingOpportunityCostProjection.blueprintContractAllocation`, `ManufacturingOpportunityContractContext.blueprintContractPrices`; `ManufacturingOpportunityCostSheet.blueprintAllocationPerRun` entfällt. `ManufacturingOpportunityMinimumResultFilter` und `ManufacturingOpportunityProfitThresholdMetric`. Der Scan-Hinweis zum Blueprint-Umfang hat einen neuen Text, den die Ansicht auch für ältere Scans zeigt. App: `RuntimeState.loadOpportunityContractReferences(…, allocationBlueprintTypeIDs:)` berechnet die Mediane aller Fertigungs-Blaupausen (`opportunityBlueprintContractPrices`, Revision für die Neuberechnung). `OpportunityAcquisitionInputs.loadContractReferences` ist jetzt auch für Doktrin-Bedarf und Lagerverkauf-Abgleich die einzige Ladestelle. Ansicht: Kostenkarte ohne Feld „ISK je Run“, mit Erklärung; Kostenzelle mit zweiter Zeile „BPC-Kosten fehlen“, Mouse-Over und Zeilendetails mit Median, Vertragszahl und Runs. Neue Filterkarte „Mindestwerte“ mit `OpportunityThresholdControl` (Slider übernimmt beim Loslassen, Feld mit Return oder beim Verlassen) und `OpportunityThresholdSteps`; vier neue Schlüssel je Hub; „Filter löschen“ setzt sie auf 0; die Dashboard-Top-5 lesen sie über `ManufacturingOpportunityStoredSettings.minimumResult` und rechnen nach dem Laden neuer Mediane neu (Revision im `MainHubOpportunityTopFiveTrigger`). 20 neue Texte in beiden Sprachdateien. Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`.
- **Prüfung:** neue Tests in `MarketBrowserTests` (Median je Run mit Ausreißer, gerader Anzahl, doppeltem Datensatz und BPO; Umlage mit Median, fehlendem Vertrag, ausgeschaltet, vorläufig und „Eigene BPCs“; Mindestwerte mit 0, unbekannten Werten, beiden Gewinnkennzahlen und ungültigen Eingaben) und `DashboardMainHubTopFiveTests` (Sichtbarkeitsfilter mit Mindestwerten, Slider-Stufen, gespeicherte Einstellungen); vier bestehende Tests an die entfallene manuelle Umlage angepasst. `swift test` grün (905 Core-Tests in 63 Suites, 186 App-Tests in 27 Suites, 61 XCTest-Fälle), EVEStaticDataKit 13 Tests grün, `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 905 Core-Tests. `git diff --check` sauber, keine Planer-Quelle geändert. Sichtprüfung offscreen in einem temporären, danach gelöschten Test (leerer Datenordner, isolierte UserDefaults-Suite, danach entfernt; ohne Scan): Karte „Mindestwerte“ mit Slidern, Zahlenfeldern, Umschalter und Wertanzeige sowie Kostenkarte bei 1.000, 1.100 und 1.500 pt Breite.
- **Nicht geprüft:** die Tabelle mit echtem Scan und der Hinweis „BPC-Kosten fehlen“ in der Kostenzelle nur per Test, nicht im Bild; Mediane mit dem echten Vertragsindex; Ladezeit des Vertragsindex mit den zusätzlichen Blaupausen. Produktivdaten wurden nicht verwendet.
- **Offen:** Sichtprüfung in der laufenden App und Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 28.11.2026: Hub-Chancen – Filter „Blaupause fehlt“

- **Auftrag des Eigentümers:** Filter für Items, deren Blaupause weder am Markt, in den eigenen Assets noch in öffentlichen Verträgen verfügbar ist.
- **Eigentümerentscheide per Rückfrage:** Auswahl „Alle / Vorhanden / Fehlt“; BPO oder BPC zählt (Main-Hub-BPO-Order, eigene BPO/BPC aller Charaktere an jedem Standort, BPC-/BPO-Verträge in den gewählten Vertragsregionen); nur diese drei Quellen, Reaktionsformeln wie Blaupausen. Die Rückfrage zu nicht geladenen Quellen blieb offen; nach „fortsetzen“ ist die Empfehlung umgesetzt (unbekannt, nur unter „Alle“). Festgehalten in `DECISIONS.md`.
- **Umsetzung:** Kern: `ManufacturingOpportunityBlueprintSources`, `ManufacturingOpportunityBlueprintAvailability` (vorhanden mit Quellen, fehlt, unbekannt mit nicht geladenen Quellen), `ManufacturingOpportunityBlueprintSourceIndex` mit Hilfen für Markt, Verträge und eigene Blaupausen, `ManufacturingOpportunityBlueprintAvailabilityFilter`. App: `RuntimeState.opportunityBlueprintContractTypeIDs` aus `loadOpportunityContractReferences(…, availabilityBlueprintTypeIDs:)` (alle Zeilen, Formeln eingeschlossen; Preise weiter nur aus BPCs); `OpportunityBlueprintSourceInputs` liest die eigenen Blaupausen im Hintergrund und baut den Index. Ansicht: Auswahlfeld „Bauplan“ in der Karte „Ergebnis“ mit Hinweis auf nicht geladene Quellen, Quellenzeile in den Zeilendetails, eigener Schlüssel je Hub, „Filter löschen“ setzt zurück. Dashboard-Top-5 lesen die Einstellung und haben eigene Auslöser für Blueprint-Sync und Main-Hub-Markt. 15 neue Texte (Englisch zusätzlich „Blueprint“). Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`.
- **Prüfung:** neue Tests in `MarketBrowserTests` (Verfügbarkeit aus drei Quellen, unbekannt bei nicht geladener Quelle, Filterregeln; BPO-Vertrag zählt, Bündelvertrag nicht; eigene BPO und BPC, ohne Snapshot unbekannt) und `DashboardMainHubTopFiveTests` (Sichtbarkeitsfilter, gespeicherte Einstellung). `swift test` grün (907 Core-Tests in 63 Suites, 187 App-Tests in 27 Suites, 61 XCTest-Fälle), `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 907 Core-Tests, `git diff --check` sauber, keine Planer-Quelle geändert. Sichtprüfung offscreen in einem temporären, danach gelöschten Test (leerer Datenordner, isolierte und danach entfernte UserDefaults-Suite, ohne Scan): Auswahlfeld in der Karte „Ergebnis“ mit „Blaupause fehlt“ und dem Hinweis auf nicht geladene Quellen.
- **Nicht geprüft:** Ansicht in der laufenden App; Quellen mit echtem Vertragsindex, Main-Hub-Scan und Blueprint-Sync. Produktivdaten wurden nicht verwendet.
- **Offen:** Sichtprüfung und Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 28.11.2026: Logistik – JF-Service-Routen, Mindestpreis und Sammelfracht

- **Auftrag des Eigentümers:** Routen und Preise von Jump-Freighter-Diensten wie im GDSO-Hauling-Rechner (Rate, Steuer, Max-Volumen, Max-Collateral, Mindestpreis, Rush, Pickup/Delivery) in den Logistikeinstellungen pflegen und simulieren; die Kosten sollen in Planer und alle Logistikrechnungen einfließen. Für Einzelprodukte braucht es einen Schalter, damit nicht immer der volle Mindestpreis zählt. Plan mit drei Rückfragerunden, vom Eigentümer freigegeben; Entscheide in `DECISIONS.md`.
- **Umsetzung:**
  - Kern: neue Datei `JumpFreighterServiceRoutes.swift` (`JumpFreighterServiceRoute`, Formel, `LogisticsContractChargeMode`, `LogisticsServiceRouteReference`, `LogisticsHubSystems`, Rechner `JumpFreighterServiceQuote`). `LogisticsConfiguration` mit `serviceRoutes`, `contractChargeMode` und den nur beim Rechnen gesetzten `resolvedHubSystems` (`ProductionBasis.resolvedLogistics`). `HubTransportLegSetting`/`MarketTransportSetting` mit optionalem `usesRush`. `legPricing`/`marketRoutePricing` ordnen passende Routen zu, sonst Ersatzwert, sonst neue Hinweise (`logistics.jf-service-route-missing`, `-hub-system-unknown`, `-rush-route-missing`, Info `-fallback-without-rush`). `LogisticsContractPricing` trägt Formel, Mindestpreis, Max-Collateral, Rush, Route, Modus und Alternativen; der Rechenkern wählt je Fracht die günstigste Route, packt nach Volumen und Collateral (ohne Collateral-Limit bitgleich zu vorher), setzt Mindestpreis und Rush und kennt `LogisticsChargeBasis.minimumPrice` sowie `logistics.single-item-collateral-exceeded` (gemeinsame Liste `manualTransferWarningCodes` an allen sechs Prüfstellen).
  - Verbraucher: Planer (Kontext löst Hub-Systeme auf und setzt den Plan-Modus, Snapshot `logisticsChargeMode`, Aufschlüsselung `chargeMode`, Stückanteile über `unitEstimate`), Einkaufsort-Wahl (Routen nach Formel, Kurier/Ersatzwert unverändert), Reaktionen, Hub-Chancen (Scan friert aufgelöste Systeme ein, Hop zum Home Hub folgt dem Modus), Coalition-Transport (neuer Fall `.contract`, alte Fälle bleiben), Handel (`TradeCourierLeg` mit gemeinsamer Preisstruktur; Kachel anteilig, Mengenangebot mit Mindestpreis/Rush), Doktrin-Bedarf und Lagerverkauf über diese Wege.
  - Oberfläche: neue Datei `LogisticsServiceRoutesView.swift` mit Panel „JF-Service-Routen“ (Vorgabe „Mindestpreis je Vertrag anrechnen“, native sortierbare Tabelle mit 13 Spalten, kompakte Beträge mit Tooltip, kopierbare Systemnamen, Editor-Sheet mit Systemsuche), „Routenrechner“ und Zuordnungsanzeige in Etappen- und Vergleichsmarktkarten samt Schalter „Rush verwenden“ und Ersatzwert-Beschriftung. Logistikseite 1.280 pt breit. Planer: Panel „Transportkosten“ mit „Sammelfracht: nur anteilige Kosten“ in Schritt 1 (Entwurf `planner.logistics-charge-mode.draft.v1`, auch für den Produktionsbaum und die Neuberechnungserkennung), Logistikkarte mit Route, Formel, echtem Collateral-Satz statt fest „0,5 %“, Mindestpreis und Rush. `SolarSystemPicker` und `MissingLast` dateiübergreifend nutzbar. Info-Panel: Knoten „Produktionsbasis“ und „Einkauf aufteilen“. Rund 90 neue Texte in beiden Sprachdateien.
  - Doku: `PRODUCT.md` (Bereichstabelle, Handel, Planer-Einkauf, Coalition-Transport, neuer Abschnitt „JF-Service-Routen“), `Documentation/PRODUCTION_BASIS.md` (Abschnitt „Jump Freighter service routes“ mit Formel), `DECISIONS.md`, `PROJECT_STATE.md`.
- **Prüfung:** neue Suites `JumpFreighterServiceRouteTests` (14: Altdaten, Formeln, Mindestpreis, Sammelfracht, Rush, günstigste Route und Gleichstand, Richtung/Aktiv/Rush-Zuordnung, unbekannte Systeme, Vergleichsmarkt, Collateral-Aufteilung, bitgleiches Volumenpacken, Stückschätzung, Rechner, Handel-Angebot, Speicherung) und `JumpFreighterServiceRouteTableTests` (2: fehlende Werte, Tie-Breaker); `IndustryPlannerTests.plannerLogisticsFollowsChargeModeAndServiceRoutes` (4 Varianten: 1 Mio. / 400.000 / 5 Mio. / 160.000 ISK), `MarketBrowserTests.coalitionTransportBasisPricesResolvedRouteContract`; Übersetzungstest prüft jetzt auch `TradeModels.swift`. Golden Master per `EVE_NEXUS_RECORD_GOLDEN=1` neu aufgenommen: nur neue `null`-Schlüssel, keine Zeile entfernt oder geändert. `swift test` grün (923 Core-Tests in 64 Suites, 189 App-Tests in 28 Suites, 61 XCTest-Fälle), `swift test --package-path Packages/EVEStaticDataKit` 13 Tests grün, `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 923 Core-Tests, `git diff --check` sauber, `check_planner_guide.py --self-test` grün (Info-Panel im selben Arbeitsstand geändert). Sichtprüfung offscreen in einem temporären, danach gelöschten Test (künstliche GDSO-Routen, keine Nutzerdaten, hell und dunkel): Tabelle passt erst nach Verbreiterung der Seite und kompakten Beträgen vollständig; Rechner zeigt für 1.000 m³ / 100 Mio. ISK mit Rush 5 Mio. Mindestpreis + 200 Mio. Rush = 205 Mio. ISK. Texte über `LocalizedStringKey` erschienen im Renderer englisch (bekannt seit 27.11.2026).
- **Hinweis:** Make-or-Buy bewertet jeden Materialvergleich wie bisher als eigene Sendung; bei „Mindestpreis je Vertrag“ zählt dort also der Mindestpreis einer Route wie bisher die 1-Mio.-Rundung des Kuriers. Sammelfracht im Plan vermeidet das.
- **Nicht geprüft:** Bedienung in der laufenden App (Editor-Sheet, Systemsuche gegen ESI, Speichern, Planer-Schalter), echte Hub-Konfiguration mit Sonnensystemen. Produktivdaten wurden nicht verwendet.
- **Offen:** Sichtprüfung und Abnahme durch den Eigentümer, auch der von Claude festgelegten Punkte; Commit nur auf Auftrag.

## 28.11.2026: Hub-Chancen – Filter in vier Spalten, Erklärungen im Overlay

- **Auftrag des Eigentümers (Screenshot Main-Hub-Chancen):** Filterkarten besser anordnen und zusammenfassen, damit kein leerer Platz entsteht („Kosten und Budget“ rutschte allein in eine zweite, abgeschnittene Zeile); die Informationen als Overlay, erreichbar über eine Schaltfläche neben „Update“.
- **Eigentümerentscheide per Rückfrage:** vier Spalten (Produkte/Produktionsklasse, Katalog/Ergebnis, Mindestwerte inkl. Ø Tagesbedarf, Kosten und Budget/Favoriten); ins Overlay nur die Filter-Erklärungen, Warnungen bleiben in den Karten, „Datenbasis und Erläuterungen“ bleibt. Weitere Festlegungen in `DECISIONS.md`.
- **Umsetzung:** neue Datei `OpportunityFilterGuide.swift` (im Xcode-Projekt eingetragen) mit `OpportunityFilterGuide` (alle Erklärungen je Karte, zugleich Karten-Tooltip), `OpportunityFilterRows`/`OpportunityFilterColumnsLayout` (lückenlose, ausgeglichene Zeilen; Mindestbreite je Spalte, mit größerer Schrift bis 1,5-fach erweitert) und `OpportunityFilterGuideOverlay`. In `MarketBrowserView.swift` ersetzt das Layout das adaptive `LazyVGrid`; Kartenköpfe sind schlichte Titel statt ⓘ-Popover; entfernt aus den Karten: Untertitel der Filterfläche, „Automatische Kalkulation“ samt Text, Sortierhinweise, Ø-Bedarf-Hinweis, „0 schaltet einen Filter aus …“, Median-Hinweis zur Blueprint-Umlage, Budget-Hinweis. Neue Schaltfläche „So wirken die Filter“ links neben „Update“ in allen drei Hub-Chancen. Vier neue Texte in beiden Sprachen. Keine Rechen- oder Filterregel geändert, keine Planer-Quelle berührt. Doku: `PRODUCT.md` (Filterfläche, Favoriten, Ø Tagesbedarf, HUD-Sonderflächen), `DECISIONS.md`.
- **Prüfung:** neue Suite `OpportunityFilterGuideTests` (8 Tests: eine Zeile bei voller Breite, 2 + 2 bei mittlerer, gestapelt bei schmaler Breite, überbreite Spalte, volle Zeilenbreite ohne Lücke, ungültige Breiten, Kartenreihenfolge, Übersetzung aller Texte in beiden Sprachen). `swift test` grün (923 Core-Tests in 64 Suites, 197 App-Tests in 29 Suites, XCTest ohne Fehler), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 923 Core-Tests, `EVEStaticDataKit` 13 Tests grün, `git diff --check` sauber. Sichtprüfung in der isolierten Debug-App (eigener Datenordner und Defaults, Hintergrunddienste aus, nur per PID gesteuert, ohne Scan, helles Design): bei 1.512 pt Fensterbreite vier Spalten in einer Zeile, Karten einer Zeile gleich hoch, Filterfläche rund 290 pt hoch; bei 1.100 pt 2 + 2 Spalten mit Scrollen im oberen Bereich; Overlay öffnet über die Schaltfläche und schließt mit Esc.
- **Nicht geprüft:** Ansicht mit echtem Scan und eingeblendeter Datenbasis, dunkles HUD-Design, Home- und Coalition-Hub in der App (gleicher Code). Produktivdaten wurden nicht verwendet.
- **Offen:** Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 29.11.2026: Hub-Chancen – Datengrundlage als Overlay

- **Auftrag des Eigentümers (Screenshot Main-Hub-Chancen):** „Datengrundlage und Erklärungen“ ebenfalls in ein Overlay, erreichbar über eine Schaltfläche neben „Update“.
- **Eigentümerentscheide per Rückfrage:** allgemeine Hinweise ins Overlay, echte Warnungen bleiben sichtbar; Zeitstempel „Aktualisiert …“ im Seitenkopf. Weitere Festlegungen in `DECISIONS.md`.
- **Umsetzung:** `OpportunityFilterGuide.swift` mit gemeinsamem Gerüst `OpportunityInfoOverlay` (Höhe nach Inhalt, Scrollen erst über 85 %), `OpportunityInfoCard` und der Regel `OpportunityScanNotes.isGeneralNote`; das Filter-Overlay nutzt das Gerüst. In `MarketBrowserView.swift`: Schaltfläche „Datengrundlage“ (ohne Scan ausgegraut), Zeitstempel unter dem Automatik-Schalter, `dataBasisDetails` (Hub → Produktionsort kopierbar, Abdeckung, Hinweise zum Scan, Erläuterungen) statt des ausklappbaren Blocks, `scanNotices` für die übrigen Warnungen. `ManufacturingOpportunityPageLayout.upperControlsHeight` nimmt jetzt die gemessene Inhaltshöhe (`onGeometryChange`) statt der Reserve für den Datengrundlage-Block; der gespeicherte Aufklappzustand wird nicht mehr gelesen. Drei neue Texte in beiden Sprachen. Keine Rechen- oder Filterregel geändert, keine Planer-Quelle berührt. Doku: `PRODUCT.md`, `DECISIONS.md`.
- **Prüfung:** `OpportunityFilterGuideTests` um zwei Tests ergänzt (Zuordnung Hinweis/Warnung, Übersetzungen), `EVEItemPresentationTests` an die neue Höhenfunktion angepasst und um gemessene Inhaltshöhe ergänzt. `swift test` grün (923 Core-Tests in 64 Suites, 199 App-Tests in 29 Suites, XCTest ohne Fehler), `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 923 Core-Tests, `EVEStaticDataKit` 13 Tests grün, `git diff --check` sauber. Sichtprüfung in der isolierten Debug-App (eigener Datenordner und Defaults, danach gelöscht, Hintergrunddienste aus, nur per PID gesteuert, ohne Scan, helles Design, 1.512 pt): Schaltfläche „Datengrundlage“ ohne Scan ausgegraut, Kalkulator dockt ohne Lücke unter den Filtern an, auch eingeklappt; Filter-Overlay im gemeinsamen Gerüst scrollt und schließt mit Esc.
- **Nicht geprüft:** Datengrundlage-Overlay mit echtem Scan (Inhalt, Zeitstempel im Kopf, Warnfläche mit echten Warnungen), dunkles HUD-Design, Home- und Coalition-Hub in der App. Ein Scan hätte einen Live-Abruf gebraucht; Produktivdaten wurden nicht verwendet.
- **Offen:** Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 29.11.2026: Hub-Chancen – „Zum Planner hinzufügen“ entfernt, Hammer übergibt die Zeile

- **Auftrag des Eigentümers (Screenshot Main-Hub-Chancen):** Die Schaltfläche „Zum Planner hinzufügen“ kann weg, dafür gibt es das Hammersymbol.
- **Eigentümerentscheid per Rückfrage:** Der Hammer in den Hub-Chancen übernimmt die bisherige Übergabe (Menge, Runs, ME, TE, Zielmarkt) statt nur das Item vorzuwählen. Festgehalten in `DECISIONS.md` und als Ausnahme in `AGENTS.md` („Bauen im Planer je Item“).
- **Umsetzung:**
  - `PlannerBuildButton` hat den optionalen Parameter `rowHandoff`, `EVEItemText` reicht ihn als `plannerBuildRowHandoff` durch. `PlannerBuildRouter.open(typeID:rowHandoff:)` ruft die Übergabe nur für Typen mit Hammer auf, sonst die bisherige Vorauswahl. Der Tooltip nennt bei Übergabe den bisherigen Schaltflächentext.
  - `ManufacturingOpportunitiesView` (Main, Home, Coalition): Schaltfläche und Spalte „Aufgabe“ entfernt; der Hammer neben dem Produktnamen ruft `MainHubOpportunityPlannerHandoff.request(...)` mit `targetMarket: hubRole` auf wie vorher die Schaltfläche. Sortierspalte `task` aus `ManufacturingOpportunitySortColumn` entfernt (nicht gespeichert, nur Cache-Schlüssel).
  - Texte: „Add to Planner“ und Tooltip „Task: …“ entfernt, Tooltip „Item: …“ erwähnt den Hammer (beide Sprachen).
  - Planer-Info: Erklärung „Produktliste“ nennt die Übergabe aus den Hub-Chancen (180-Zeichen-Grenze eingehalten), beide Sprachdateien.
  - Doku: `PRODUCT.md` (Bereichstabelle, Home-/Coalition-Abschnitte, Übergabe, angeheftete Spalten, Zielmarkt-Vorauswahl, Arbeitsablauf, Hammer-Abschnitt). Die dort genannte Schaltfläche in der Dashboard-Karte gab es im Code nicht mehr; die Erwähnung ist entfernt.
- **Prüfung:** `PlannerBuildLinkTests` um zwei Tests ergänzt (Router ruft die Zeilenübergabe nur für Typen mit Hammer auf und setzt dabei keine Vorauswahl; Chancenzeile ohne Schaltfläche und Spalte „Aufgabe“, Hammer mit Übergabe samt Zielmarkt, Tooltip übersetzt). `swift test` in eigenem Build-Ordner grün (923 Core-Tests in 64 Suites, 201 App-Tests in 29 Suites, 62 XCTest-Fälle), `xcodebuild test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 923 Core-Tests. `EVEStaticDataKit` unberührt, nicht erneut getestet. `check_planner_guide.py --self-test` und `git diff --check` sauber.
- **Nicht geprüft:** Klick auf den Hammer in der laufenden App (Übergabe in den Planer-Entwurf, Zielmarkt Home/Coalition, Tooltip, Spaltenbreiten ohne „Aufgabe“). Ohne Hub-Scan zeigt die Tabelle keine Zeilen, ein Scan hätte einen Live-Abruf gebraucht; Produktivdaten wurden nicht verwendet.
- **Offen:** Sichtprüfung und Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 29.11.2026: Hub-Chancen – Blaupausenkosten aus eigenem Besitz oder günstigster Beschaffung

- **Auftrag des Eigentümers (Screenshot Home-Hub-Chancen):** In Main-, Home- und Coalition-Hub-Chancen müssen die BPCs in die Kosten. Besitz am Produktionsstandort (BPO oder BPC) ist in Ordnung; sonst muss die Blaupause beschafft werden (Beispiel Gila-BPC aus öffentlichen Verträgen), damit der Vergleich stimmt.
- **Befund vorher:** BPC-Blaupausen (Tech II/III, LP-Store, Fraktion, Storyline, also auch die Gila) wurden bereits eingepreist, ließen sich aber pauschal mit „Eigene BPCs vorhanden“ abschalten. Tech I hatte nur die optionale Median-Umlage. Tatsächlicher Besitz am Produktionsort floss in keine Kostenrechnung ein, nur in den Filter „Blaupause vorhanden“.
- **Eigentümerentscheide per Rückfrage:** beide Schalter ersetzen; BPO nur anzeigen; nur Besitz am Produktionsort zählt; Tech I ohne Route rechnet ohne Anteil weiter und wird markiert. Weitere Festlegungen in `DECISIONS.md`.
- **Umsetzung:**
  - Core `MarketBrowserModels.swift`: neue Typen `ManufacturingOpportunityOwnedBlueprint`, `ManufacturingOpportunityBlueprintOwnershipIndex` (Aufbau aus Blaupausenständen, Container-Wurzelort, Fertigungsstandorten und Planreservierungen) und `ManufacturingOpportunityBlueprintOriginalPrice` (BPO zum Vergleich). `ManufacturingOpportunityBlueprintAcquisitionProjector.project` prüft für jede Fertigungszeile den Besitz und preist nur die übrigen Runs ein; neue Zustände `owned` und `costMissing`, `ownRights` entfällt. Entfernt: `includesBlueprintAllocation`, `ManufacturingOpportunityBlueprintContractPrice`, `ManufacturingOpportunityBlueprintAllocation`, `blueprintContractAllocation`, `requiresAcquisition`, `usesOwnBlueprintRights`, `blueprintContractPrices`. `StockSaleProductionCost.isBlueprintCostMissing` neu.
  - App: `RuntimeState` lädt BPC-Angebote für alle Fertigungsblaupausen und den günstigsten BPO-Vertrag, hält den gemeinsamen Besitz-Index (`opportunityBlueprintOwnership`). `OpportunityBlueprintOwnershipInputs` baut ihn außerhalb des Hauptthreads und nutzt den gemeinsamen Warehouse-Cache. Hub-Chancen, Dashboard Top 5, Doktrin-Bedarf und Lagerverkauf-Abgleich laden ihn; die beiden Schalter entfallen überall, unter Kosten und Budget steht „Blaupausenkosten automatisch“. Kostenzelle, Mouse-Over und Zeilendetails zeigen Besitz, Teilabdeckung, Besitz anderswo, Route und BPO zum Vergleich; Kennzahl „Blaupausenkosten“.
  - Texte: 21 neue Texte in beiden Sprachen, 26 nicht mehr verwendete Texte der alten Schalter und der Umlage entfernt. Filter-Hilfe, Spaltenhilfen und Scan-Hinweis beschreiben die neue Regel.
  - Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`. Keine Planer-Quelle berührt; das Planer-Info-Panel ist nicht betroffen.
- **Prüfung:** `MarketBrowserTests` angepasst (Faktion/LP mit eigener BPC statt Schalter, Tech I und SDE-T2 ohne Erfindungsquelle jetzt „BPC-Kosten fehlen“, Reaktion ohne Blaupausenkosten) und um drei Tests ergänzt: Besitz-Index (BPO, BPC im Container, Reservierungen, Besitz anderswo, unbekannte Art, Duplikate, ohne Stand `nil`), Tech-I-Kosten (eigene BPO kostenlos, eigene BPC deckt einen von zwei Runs, Besitz anderswo zählt nicht, unbekannter Besitz, kein Vertrag, Vertrag mit zu wenig Runs, vorläufiger Index) und BPO-Vergleichspreis; Median-Test entfernt. `swift test` grün (924 Core-Tests in 64 Suites, 201 App-Tests in 29 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 924 Tests, `EVEStaticDataKit` 13 Tests grün, `git diff --check` sauber.
- **Sichtprüfung in der App des Eigentümers (29.11.2026, nach Commit `360755b`):** Der laufende Xcode-Debug-Build von 13:22 enthält die Änderung (neue Texte und `OpportunityBlueprintOwnershipInputs` im Binary, alte Schaltertexte nicht mehr). Der Eigentümer hat die Ansicht selbst bedient; ausgewertet wurden nur Fenster-Screenshots per Fenster-ID, ohne Klicks. Home-Hub-Chancen: Unter „Kosten und Budget“ steht „Blaupausenkosten automatisch“, die beiden alten Schalter fehlen. Gila-Zeile (1 Run, ME 0, TE 0): Kosten 198.788.397 ISK ohne Markierung, Aufschlüsselung Material 157.622.816 · Installation 1.276.694 · Bauplan 38.888.888 · Logistik 1.000.000 ISK. Hinweis: BPC-Kauf 1 von 1 gekauften Runs aus einem Vertrag, Kaufpreis 38.888.888 ISK, vorläufig (≈), weil der Vertragsindex unvollständig ist. Kein Besitzhinweis, also weder am Produktionsort noch anderswo eine eigene Gila-Blaupause; keine BPO zum Vergleich (keine Main-Hub-Order und kein BPO-Vertrag). Die Gila-BPC war schon vor der Änderung eingepreist (Fraktion); die Kosten lagen vorher bei 198.839.743 ISK.
- **Abgebrochener Prüfweg:** Eine isolierte Debug-Instanz mit konsistenter Kopie der Daten (eigener Datenordner und Defaults, Hintergrunddienste aus) löste beim Dashboard-Start eine Schlüsselbund-Abfrage aus, weil die Startaktualisierung der Charaktere den Schalter `EVE_NEXUS_DISABLE_BACKGROUND_SERVICES` nicht beachtet. Die Instanz wurde sofort beendet, der Dialog nicht bestätigt; Kopie und Test-Defaults sind gelöscht.
- **Sichtprüfung Tech I mit „BPC-Kosten fehlen“ (29.11.2026, gleiche Methode):** Der Eigentümer stellte in den Home-Hub-Chancen „Bauplan: Blaupause fehlt“, „Wert: Alle Werte“, Mindestwerte 0 und nur Tech I ein (149 von 4.172 Zeilen) und öffnete „Abyssal Asteroid Mining Crystal Type C I“. Alle sichtbaren Zeilen zeigen den Kostenwert orange mit „BPC-Kosten fehlen“. Aufschlüsselung: Material 611.686 + Installation 48.865 = 660.551 ISK, Bauplan 0 ISK, Hinweis „Kein zuordenbarer BPC-Vertrag … deckt die 1 zu beschaffenden Runs …“. Kein Besitzhinweis; laut Blaupausenstand besitzt der Eigentümer diese Blaupause nicht (lesend gegen die Daten geprüft). Dabei gefunden: eine einzelne BPO dieser Blaupause für 34.000.000 ISK in The Forge, die weder Filter noch BPO zum Vergleich erkannten; behoben im folgenden Eintrag.
- **Nicht geprüft:** Mouse-Over und Zeilendetails mit LP-Route, eigene Blaupausen am Produktionsort (keine Gila im Besitz), Main- und Coalition-Hub, Dashboard Top 5, Doktrin-Bedarf und Lagerverkauf-Abgleich in der App.
- **Offen:** Abnahme durch den Eigentümer.

## 29.11.2026: Verträge – BPO-Erkennung korrigiert, Vertrags-BPO im Planer zum vollen Preis

- **Auftrag des Eigentümers:** BPO-Erkennung bei Verträgen korrigieren (Befund aus der Tech-I-Sichtprüfung oben).
- **Ursache:** `isAttributableBlueprintOffer` und der Planer erkannten eine BPO nur an `runs == -1`. ESI liefert Originale ohne Kopie-Kennzeichen und ohne Runs, mit ME/TE. Im Vertragsindex des Eigentümers (nur lesend ausgewertet) hatte keine Blaupausen-Zeile `-1`: 126.928 BPC-Zeilen mit Kennzeichen, 18.733 ohne, davon 16.535 mit ME/TE; 1.096 Blaupausen haben eine einzelne BPO im Vertrag am Main Hub. Der Planer stufte eine solche Zeile zudem als Kopie ein.
- **Eigentümerentscheid per Rückfrage:** Eine Vertrags-BPO ohne bewertenden BPC-Vertrag zählt im Planer einmal mit ihrem vollen Vertragspreis (wie die Markt-BPO seit 09.11.2026) statt ungeklärt. Weitere Festlegungen in `DECISIONS.md`.
- **Umsetzung:** `PublicContractSearchResult.isBlueprintOriginal` (kein Kopie-Kennzeichen, keine Runs, ME und TE vorhanden, oder `runs == -1`), genutzt von `isAttributableBlueprintOffer`, `ProductionTree` (BPO-Anzahl, Art der Vertragsoptionen), `ManufacturingOpportunityBlueprintOriginalPrice.lowestContractPrice` und `PublicContractsView` (BPO-Kennzeichen). `ProductionTreeBlueprintCostChoice.contractBPOPrice` (aus `capitalPurchaseCost` der Versorgung, sonst günstigste Vertrags-BPO) und Quelle `purchasedContractBPOFullPriceSource`; beide Planer-Aufrufer (`PlaceholderViews`, `RuntimeState`) übergeben den Preis. Planer-Info „Bauplanquelle wählen“: „Gekaufte BPO ohne BPC-Verträge: voller Preis“, beide Sprachen; neuer Quellentext übersetzt. Doku: `PRODUCT.md`, `PROJECT_STATE.md`, `DECISIONS.md`.
- **Prüfung:** neue Tests `blueprintOriginalIsRecognizedFromTheFieldsESIActuallySends` (Speicher-Rundlauf: Original in ESI-Form, `runs == -1`, Zeile ohne ME/TE ungeklärt, Kopie), `contractOriginalWithoutRunsFieldIsOfferedAsContractBPO` (Planer: Option als Original, Empfehlung Vertrags-BPO, Kapitalbedarf und voller Preis 34 Mio. ISK); `marketBPOWithoutBPCContractsCountsAtFullMarketPrice` um gewählte und günstigste Vertrags-BPO sowie BPC-Bewertung ergänzt; BPO-Vergleichstest auf ESI-Form umgestellt. `swift test` grün (926 Core-Tests in 64 Suites, 201 App-Tests in 29 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 926 Tests, `git diff --check` sauber. `EVEStaticDataKit` unberührt, nicht erneut getestet.
- **Sichtprüfung in der App des Eigentümers (29.11.2026, nach Commit `8ba8f33`):** Xcode-Debug-Build von 15:36 (Core-Framework im Bundle enthält `isBlueprintOriginal` und den neuen Quellentext). Der Eigentümer bediente die Ansicht; ausgewertet wurden nur Fenster-Screenshots per Fenster-ID, ohne Klicks. Home-Hub-Chancen, Suche „aby“, „Bauplan: Alle Blaupausen“: „Abyssal Asteroid Mining Crystal Type C I“ (682 Nocxium) mit Material 610.731 + Installation 48.911 = 659.642 ISK, Bauplan 0 ISK, „BPC-Kosten fehlen“ und neu „BPO zum Vergleich, nicht eingerechnet: Main-Hub-Markt — · Vertrag 34.000.000 ISK“. Mit „Bauplan: Blaupause fehlt“ fehlt die Zeile (8 statt 13 Treffer); es bleiben zwei T2-Kristalle (Erfindung zählt im Filter nicht) und sechs „Expired …“-Commodities mit „BPC-Kosten fehlen“.
- **Sichtprüfung Planer (29.11.2026, gleiche Methode):** Der Eigentümer übernahm „Abyssal Asteroid Mining Crystal Type C I“ mit 1 Run in den Planer. Schritt 4 „Kosten“: BPC/BPO 34.000.000 ISK, Zeile mit Kennzeichen „BPO“; Material-Wiederbeschaffungswert 478.920 + Installation 48.865 + BPC/BPO 34.000.000 = Produktionszwischensumme 34.527.785 ISK. Am Main Hub ist der einzelne BPO-Vertrag 237773074 (34.000.000 ISK) die einzige Quelle; keine Markt-BPO, kein BPC-Vertrag, keine eigene Blaupause. Vor der Korrektur blieb diese Quelle ungeklärt. Rentabilität „Nicht prüfbar“, weil am Home Hub kein Verkaufspreis existiert.
- **Nicht geprüft:** Empfehlung „BPO-Vertrag kaufen“ und Quellentext in Schritt 5 „Anpassen“ (Schritt 5 erst nach Entscheidung über die Rentabilitätswarnung erreichbar).
- **Beobachtet, nicht untersucht:** Für dieselben 682 Nocxium setzt der Planer 478.920 ISK an (rund 702 ISK je Einheit), die Home-Hub-Chancen 610.731 ISK (896 ISK je Einheit).
- **Offen:** Abnahme durch den Eigentümer.

## 29.11.2026: Planer – Materialkarte nennt den Main Hub nur bei Kauf am Main Hub

- **Anlass:** Untersuchung der abweichenden Materialbewertung zwischen Planer und Hub-Chancen (Auftrag des Eigentümers). Für „Abyssal Asteroid Mining Crystal Type C I“ setzten die Home-Hub-Chancen 682 Nocxium zu 895,5 ISK (Jita IV-4, Scan 15:37) = 610.731 ISK an, der Planer 478.920 ISK. Lesend ausgewertet (ESI-Cache, Scan-Dateien, Screenshots): Der Planer baut mit der gekauften Vertrags-BPO und deren ME 10, also 614 Nocxium, und kauft sie am Home Hub UALX-3 - Mothership Bellicose zu 780 ISK (Order mit 16.263 Stück um 15:48), weil der Home Hub unter „Einkaufsorte“ gewählt ist; Jita lag zur selben Zeit bei 895,3 ISK. Beides folgt den bestehenden Regeln. Die Karte hieß trotzdem „Material-Wiederbeschaffungswert (Main Hub)“, die Erklärung nannte den Main-Hub-Einkaufswert.
- **Umsetzung:** `PlannerMaterialCardText` in `PlaceholderViews.swift`: Titel „Material-Wiederbeschaffungswert (Main Hub)“ und dessen Erklärung nur, wenn alle `purchaseAllocations` mit Menge den Main Hub betreffen (ohne aufgezeichnete Orte wie bisher); sonst „Gewählte Materialbeschaffung“ und die neue Erklärung „… an den gewählten Einkaufsorten. Der Einkauf zeigt, wo welcher Einsatzstoff gekauft wird.“ (beide Sprachen). Refining und Lagerbewertung wählen wie bisher den allgemeinen Titel. Keine Rechenregel geändert; das Planer-Info-Panel ist nicht betroffen. Doku: `PRODUCT.md` (Finanzübersicht).
- **Prüfung:** neue Suite `PlannerMaterialCardTextTests` (Kauf am Home Hub, Kauf am Main Hub und ältere Pläne ohne Orte, gemischte Orte, unbekannter Main Hub, Nullmengen, Übersetzungen). `swift test` grün (926 Core-Tests in 64 Suites, 205 App-Tests in 30 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 926 Tests, `git diff --check` sauber. `EVEStaticDataKit` unberührt, nicht erneut getestet.
- **Nicht geprüft:** Ansicht in der App.
- **Offen (Eigentümerentscheidung):** Ob die Hub-Chancen Material auch an den Einkaufsorten des Planers bepreisen und bei beschafften Blaupausen deren ME/TE verwenden sollen; beides würde Rechenregeln ändern.

## 29.11.2026: Hub-Chancen – Material an den Einkaufsorten des Planers, ME/TE aus der Blaupausenquelle

- **Auftrag des Eigentümers:** Hub-Chancen sollen Material an den Einkaufsorten des Planers bepreisen und bei beschafften Blaupausen deren ME/TE verwenden, damit beide Bereiche gleich rechnen (Anlass: Befund des vorigen Eintrags, 610.731 gegen 478.920 ISK für dieselbe Kristallzeile).
- **Eigentümerentscheide per Rückfrage:** Einkaufsorte genau wie im Planer, Vergleichsmärkte eingeschlossen; ohne Blaupausen-ME/TE die Planer-Vorgaben (Tech I 10/20, Tech II/III 3/2, sonst 0/0); BPC-Wahl wie im Planer nach Preis plus Material; auch Zwischenprodukte an den Einkaufsorten. Weitere Festlegungen und Grenzen in `DECISIONS.md`.
- **Umsetzung ME/TE:** `ManufacturingOpportunityEfficiencyDefaults` nutzt `PlannerBuildEfficiencyPreset` (Reaktion und LP-Store 0/0). Der Besitz-Index hält je Blaupause die beste eigene BPO und die eigenen BPCs mit ME/TE. `ManufacturingOpportunityBlueprintAcquisitionProjector` wählt BPC-Verträge über `ProductionTreeBPCContractSelector` mit Material beim Vertrags-ME und liefert `efficiencyParts` (eigene BPO, eigene BPC, Vertrag, Vorgabe). `ManufacturingOpportunityRunProjector.project(_:parts:)` summiert Material und Dauer je Teil. Neuer zentraler Einstieg `ManufacturingOpportunityScenarioProjector.scenario`, genutzt von Zeilenprojektion, Hintergrundprojektion, Wertfilter, Dashboard Top 5, Doktrin-Bedarf und Lagerverkauf-Abgleich. Eine eigene ME/TE-Eingabe ersetzt die Quelle.
- **Umsetzung Einkaufsorte:** `RuntimeState` spiegelt die Planer-Auswahl (`plannerPurchaseLocationIDs`, gesetzt beim Start in `ContentView` und beim Laden/Speichern im Planer) und lädt im Main-Scan vorab die Märkte (`opportunityPurchaseMarkets`: Home ohne Transport, Coalition über Coalition → Home, Vergleichsmärkte über ihre Route; NPC-Märkte über Regionsseiten, Strukturen wie im Planer). `ManufacturingOpportunityAnalyzer.analyze(..., purchaseMarkets:)` bepreist Material, Reaktions-Eingänge und gekaufte Zwischenprodukte mit `PlannerPurchaseBook` (neuer Einstieg `make(markets:logistics:fallbackSnapshot:packagedVolumes:)`), speichert die Zuordnung je Material und die Herkünfte im Snapshot. Die Logistik teilt den Hintransport je Herkunft (`inboundCargoByLocation`). Home- und Coalition-Scan übernehmen die geladenen Märkte. Die Spalte „Herkunft“ zeigt die Einkaufsorte, Zeilendetails die ME/TE-Teile.
- **Texte und Doku:** neue und geänderte Texte in beiden Sprachen (Einkaufsorte, ME/TE-Quellen, Zwischenprodukte, Gesamtkosten-Hilfe), Filter-Hilfe um „Einkaufsorte“ und „ME/TE“ ergänzt. `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`. Planer-Quelle `PlaceholderViews.swift` nur um den Spiegel der Auswahl ergänzt; Ablauf, Eingaben und Ergebnisse des Planers unverändert, das Planer-Info-Panel ist nicht betroffen.
- **Prüfung:** `MarketBrowserTests`: Vorgabetest neu (`opportunityEfficiencyDefaultsFollowThePlannerPresets`), Besitz-Index-Test um beste BPO und BPCs ergänzt, fünf neue Tests: ME/TE aus BPO, Vorgabe, gemischter eigener BPC und Vertrag sowie eigener Eingabe (`scenarioTakesMEAndTEFromTheBlueprintSource`); BPC-Wahl nach Preis plus Material; Scan bepreist an Home Hub und Jita (5 × 7 + 5 × 10 = 85 ISK, nur Main Hub ohne Zuordnung); Home-Hub-Kauf ohne Hintransport; Zuordnung skaliert anteilig. `swift test` grün (931 Core-Tests in 64 Suites, 205 App-Tests in 30 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 931 Tests, `git diff --check` sauber. `EVEStaticDataKit` unberührt, nicht erneut getestet.
- **Nicht geprüft:** Ladezeit des Scans mit NPC-Vergleichsmärkten.
- **Beobachtet im Screenshot des Eigentümers (29.11.2026, Main-Hub-Chancen nach Scan 16:45, Kostenaufschlüsselung „Apocalypse Navy Issue“):** Die Spalte „Bezug“ nennt UALX-3 für Pyerite, Isogen, Mexallon, Tritanium und Nocxium, Jita IV für Megacyte und Zydrine sowie „Eigenbau“ für drei Zwischenprodukte. Keine eigene Prüfung der Beträge.
- **Bekannte Grenzen:** Rohstoffe in selbst gebauten Zwischenprodukten werden an den Einkaufsorten bepreist, aber als Main-Hub-Zulieferung transportiert. Die Wahl zwischen Erfindung, Vertrag und LP-Store bleibt beim günstigsten Blaupausenanteil. Bei gemischten Teilen zeigt die Zeile ME/TE des größten Teils. Eine geänderte Einkaufsort-Auswahl wirkt erst ab dem nächsten Scan.
- **Offen:** Sichtprüfung und Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 29.11.2026: Hub-Chancen – eigene BPCs zum Wiederbeschaffungswert, BPO-Kauf, Formeln und Ampel

- **Auftrag des Eigentümers (Screenshot Main-Hub-Chancen, „Apocalypse Navy Issue“ mit eigener BPC und Bauplan 0 ISK):** BPC-Kosten müssen immer in die Kosten, auch bei vorhandener BPC; nur eine vorhandene BPO darf 0 ISK kosten, außer sie muss eigens gekauft werden. Dazu eine farbige Markierung: vorhanden grün, zu kaufen gelb, nicht erhältlich rot.
- **Befund vorher:** Der Planer bewertet eigene BPCs seit 20.10.2026 mit dem günstigsten BPC-Vertrag je Run (sonst Schätzung); die Hub-Chancen setzten eigene BPCs seit dem Vormittag auf 0 ISK und zeigten eine BPO nur zum Vergleich. Reaktionen hatten keine Formelkosten.
- **Eigentümerentscheide per Rückfrage:** eigene BPC-Runs wie im Planer; BPO-Kauf als günstigster Weg zum vollen Preis; Ampel in der Kostenzelle; Reaktionsformeln wie BPOs. Weitere Festlegungen in `DECISIONS.md`.
- **Umsetzung:**
  - Core `MarketBrowserModels.swift`: Besitz-Index zählt Formeln an Reaktionsstandorten (`formulas`, `ownedFormula`). `ManufacturingOpportunityBlueprintOriginalPrice` liefert `cheapestPurchase` (Markt oder Vertrag mit ME/TE) und `lowestContract`; Kontext trägt `originalPrices`. Beschaffung: neuer Zustand `originalPurchase`, Wiederbeschaffungswert eigener BPC-Runs (`ownedCopyValuation`, in `cost` enthalten), `reactionFormula` für Reaktionen, ME/TE-Teil `purchasedOriginal`, Ampel `signal`. `costs` rechnet `cost` für alle Zustände außer `notRequired` ein.
  - App: `RuntimeState` speichert den günstigsten BPO- bzw. Formelvertrag mit ME/TE für alle Zeilen (`opportunityBlueprintOriginalContracts`, `opportunityBlueprintOriginalTypeIDs`); `OpportunityAcquisitionInputs.originalPrices` ergänzt den Main-Hub-Marktpreis. Besitz-Index erhält die Reaktionsstandorte. Kostenzelle mit farbigem Punkt und Text, neuer Farbton `DesignTokens.signalYellow`. Mouse-Over, Zeilendetails, Spaltenhilfen, Filter-Hilfe und Scan-Hinweis beschreiben die neue Regel; BPO- und Formelkauf mit Preis, Quelle und ME/TE.
  - Texte: 37 neue Texte in beiden Sprachen, 9 nicht mehr verwendete entfernt, Hilfetexte für Home/Coalition und Filter-Hilfe angepasst.
  - Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `PROJECT_STATE.md`, `DECISIONS.md`. Keine Planer-Quelle berührt; das Planer-Info-Panel ist nicht betroffen.
- **Prüfung:** `MarketBrowserTests` angepasst (Reaktion ohne Formelangebot jetzt rot statt ohne Blaupause, eigene BPC ohne Wert rot, Teilabdeckung 40 statt 20 ISK, eigene BPCs für alle Runs 40 ISK grün) und um vier Tests ergänzt: Wiederbeschaffungswert (Vertrag mit mindestens gleichem ME/TE, LP-Store, ohne Wert, Runs ohne erfasste Kopie, Erfindung), BPO-Kauf (Markt mit ME 0, Vertrags-BPO mit ME/TE, günstigere BPC-Route, eigene BPO, Gleichstand), Vertrags-BPO mit ME/TE, Reaktionsformeln (eigen, Kauf, ohne Angebot); Besitz-Index-Test um Reaktionsstandorte ergänzt. `swift test` grün (935 Core-Tests in 64 Suites, 205 App-Tests in 30 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 935 Tests, beide `Localizable.strings` mit `plutil -lint` gültig, `git diff --check` sauber. `EVEStaticDataKit` unberührt, nicht erneut getestet.
- **Nicht geprüft:** Ansicht in der App (Ampelfarben hell und dunkel, Mouse-Over, Zeilendetails, Reaktionszeilen) und die Wirkung auf echte Zeilen; dafür ist ein neuer Xcode-Build nötig, ein neuer Scan nicht.
- **Bekannte Lücke:** Eigene T1-BPCs ohne Vertrag mit mindestens gleichem ME/TE bleiben ohne Wert rot, weil die Hub-Chancen den Kopier-Schätzwert des Planers nicht haben.
- **Offen:** Sichtprüfung in der App und Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 29.11.2026: Hub-Chancen – Verkauf am Markt im Kosten-Popover

- **Auftrag des Eigentümers (Screenshot Home-Hub-Chancen, Kosten-Popover „Einherji I“):** Kosten für das Einstellen am Markt ergänzen oder klarstellen, dass es um Direktverkäufe geht; zu klären, dass alles für Main und Home Hub Gebaute am Markt eingestellt wird.
- **Befund:** Der Erlös ist bereits eine Sell-Order zum niedrigsten aktiven Verkaufspreis am gezeigten Hub; Verkaufssteuer und Brokergebühr (Sätze aus dem Hub-Profil) werden vom Gewinn abgezogen. Beispiel aus dem Screenshot: 100.000.000 − 4.200.000 − 5.000.000 − 51.156.039 = 39.643.961 ISK. Das Kosten-Popover zeigte das nicht.
- **Eigentümerentscheide per Rückfrage:** eigener Popover-Abschnitt, Spalte Kosten und ROI unverändert; Gebühren für Preisänderungen nur nennen, nicht rechnen. Details in `DECISIONS.md`.
- **Umsetzung:** `MarketBrowserView.swift`: neuer Baustein `OpportunityMarketSaleSummary` (Erlöskette, Gewinnkette, Hinweis mit Hub-Anpassung über `OpportunityHubText`), Abschnitt „Verkauf am Markt“ in `OpportunityCostBreakdown` unter der Kostenzeile; `OpportunityValueFormat.signedISK` ersetzt die private Vorzeichenformatierung. Vier neue Texte in beiden `Localizable.strings`. `PRODUCT.md` und `DECISIONS.md` ergänzt. Keine Planer-Quelle berührt; das Planer-Info-Panel ist nicht betroffen.
- **Prüfung:** neue Tests `OpportunityMarketSaleSummaryTests` (Kette mit den Screenshot-Werten, fehlende Gebühren als „—“ statt 0, Hub-Name je Seite, Übersetzungen in beiden Sprachen). `swift test` grün (935 Core-Tests in 64 Suites, 210 App-Tests in 31 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 935 Tests, beide `Localizable.strings` mit `plutil -lint` gültig, `git diff --check` sauber. Der Lauf enthielt parallele, nicht eigene Layout-Änderungen in `ContentView.swift`, `PlaceholderViews.swift` und `RuntimeFeatureStateTests.swift`. `EVEStaticDataKit` unberührt, nicht erneut getestet.
- **Nicht geprüft:** Ansicht des Popovers in der App (Platz, Umbruch, hell und dunkel).
- **Offen:** Sichtprüfung in der App und Abnahme durch den Eigentümer.

## 29.11.2026: Daten & Einstellungen – Seite „Allgemein“ füllt die Fensterbreite

- **Auftrag des Eigentümers (Screenshot „Allgemeine Einstellungen“, HUD, breiter Bildschirm):** Scrollbalken und Breite wirkten fest; die Seite soll sich an breite und schmale Bildschirme anpassen. ESI, Industrieeinstellungen, Logistik und Markteinstellungen sind in Ordnung.
- **Ursache:** `GeneralSettingsView` begrenzte den Inhalt mit `.frame(maxWidth: 1_600, alignment: .leading)`. Eine vertikale `ScrollView` übernimmt die Breite ihres Inhalts, deshalb endete die ganze Scrollansicht samt Scrollbalken nach 1.600 Punkten, rechts davon blieb leere Fläche. SDE, ESI, Industrie- und Markteinstellungen haben keine solche Grenze (ihre Panels füllen die Breite), Logistik setzt nach der Grenze von 1.280 Punkten zusätzlich `.frame(maxWidth: .infinity)`.
- **Umsetzung:** `ContentView.swift`: Die Seite füllt die Detailspalte (`.frame(maxWidth: .infinity, alignment: .leading)`), wie SDE, ESI, Industrie- und Markteinstellungen. `GeneralSettingsView` ist für den Test nicht mehr `private`. `PRODUCT.md` (Abschnitt zur Bereichsauswahl unter „Daten & Einstellungen“) nennt die Breite der Unterseiten. Keine Rechenregel und kein Text der Oberfläche geändert.
- **Prüfung:** neuer Test `generalSettingsScrollViewFillsTheDetailColumn` (`RuntimeFeatureStateTests`): echte Seite in `SettingsWorkspaceLayout` in einem 3.000 × 1.300 und einem 900 × 540 Punkte großen Fenster, Rahmen der Scrollansicht muss links und rechts mit der Navigationsleiste abschließen. Gegenprobe mit der alten Grenze: Test scheitert, Seite endet 1.180 Punkte vor dem rechten Rand. `swift test` grün (935 Core-Tests in 64 Suites, 210 App-Tests in 31 Suites, 62 XCTest-Fälle; Arbeitsbaum enthielt dabei auch die nicht committeten Änderungen einer parallelen Sitzung), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 935 Tests, `git diff --check` für die eigenen Dateien sauber. `EVEStaticDataKit` unberührt, nicht erneut getestet.
- **Sichtprüfung:** isolierte Debug-App ohne Nutzerdaten (eigener Datenordner und Defaults, Hintergrunddienste aus, Bedienung nur per PID), „Daten & Einstellungen → Allgemein“ bei 1.800 × 1.000 Punkten in Klassisch und New Eden HUD sowie bei 900 × 700 Punkten: Panels reichen bis zum rechten Rand, der Scrollbalken liegt am Fensterrand. Breiter als 1.800 Punkte ließ sich das Fenster auf diesem Bildschirm nicht ziehen; die Breite über 2.000 Punkten deckt nur der Test ab. Instanz beendet, Testdaten und Test-Defaults gelöscht.
- **Offen:** Sichtprüfung auf dem breiten Bildschirm und Abnahme durch den Eigentümer.

## 29.11.2026: Reaktionsrentabilität – Raster und Scrollbereich über die ganze Breite

- **Auftrag des Eigentümers (Screenshot Reaktionsrentabilität auf breitem Monitor):** Links und rechts des Inhalts erschienen graue Streifen; das blaue HUD-Raster soll über die ganze Breite reichen.
- **Ursache:** `ReactionsView` begrenzte den Inhalt mit `.frame(maxWidth: 1_500, alignment: .leading)` ohne äußeren Füllrahmen. Die vertikale `ScrollView` übernimmt die Breite ihres Inhalts, schrumpfte also auf 1.500 pt und stand mittig in der Detailspalte. Weil der Canvas samt Raster am Bereichsinhalt in `ContentView` hängt, endete er mit ihr; daneben blieb der graue Fensterhintergrund. Gleiche Fehlerklasse wie bei den Einstellungsseiten (paralleler Eintrag davor).
- **Eigentümerentscheid per Rückfrage:** Inhalt mittig mit höchstens 1.500 pt wie Dashboard und Nettowert (statt volle Breite oder linksbündig).
- **Umsetzung:** `PlaceholderViews.swift` (`ReactionsView`): zusätzlich `.frame(maxWidth: .infinity, alignment: .top)` innerhalb der `ScrollView`. `ContentView.swift`: Der Bereichsinhalt erhält vor `.nexusCanvasBackground()` `.frame(maxWidth: .infinity, maxHeight: .infinity)`, damit Canvas und Raster in jedem Bereich die ganze Detailspalte decken, auch wenn eine Ansicht schmaler bleibt. `PRODUCT.md` (Raster, Seitenbreite der Reaktionen). Rechenregeln unverändert. `PlaceholderViews.swift` ist Planer-Quelle, geändert ist nur die Reaktionsansicht; Ablauf, Eingaben und Ergebnisse des Planers unverändert, das Planer-Info-Panel ist nicht betroffen (Commit-Zeile `Planer-Info: geprüft, keine Änderung nötig`).
- **Prüfung:** neuer Test `ReactionsPageWidthTests.reactionScrollViewFillsTheDetailColumn`: echte `ReactionsView` in einer `NavigationSplitView` bei 3.000 × 1.300 und 900 × 540 pt, der Scrollbereich deckt die Detailspalte auf 1 pt genau. Gegenprobe ohne die neue Zeile: Test scheitert mit je 640 pt Abstand links und rechts, also genau den grauen Streifen. `swift test` grün (935 Core-Tests in 64 Suites, 211 App-Tests in 32 Suites, 62 XCTest-Fälle), `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 935 Tests, `git diff --check` sauber. Der Lauf enthielt parallele, nicht eigene Änderungen (Einstellungsseiten, Hub-Chancen-Popover).
- **Sichtprüfung:** isolierte Debug-App ohne Nutzerdaten (nur SDE-Kopie, eigener Datenordner und Defaults, Hintergrunddienste aus, Bedienung nur per PID), HUD, Fenster 1.800 pt (Bildschirmgrenze): Raster bis an beide Ränder, Inhalt mittig, Scrollbalken am Fensterrand. Breitere Fenster ließen sich auf diesem Bildschirm nicht herstellen; der Breitmonitor-Fall ist nur durch den Test belegt.
- **Offen:** Sichtprüfung auf dem breiten Monitor und Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 29.11.2026: Logistik – Services oder selbst springen

- **Auftrag des Eigentümers (drei Screenshots der Logistikseite):** Die Logistik-Kalkulation und vor allem die Einstellungen prüfen. Profil-Kurier und JF-Service widersprachen sich, die Route „Ualx-Jita“ griff nicht (Etappen standen auf „Profil-Kurier“), eigene Sprünge gab es nur Home → Coalition, feste Sprungroutenprofile mussten von Hand gepflegt werden. Gewünscht: erst Services, dann eigene Sprünge, Profile automatisch per DOTLAN.
- **Eigentümerentscheide per Rückfrage und Planfreigabe:** Profil-Kurier entfällt; Regel je Strecke (Automatik, nur Service, nur selbst springen); Sprungpunkt je Highsec-Markt; ein eigener Jump Freighter für alle Strecken; Ersatzwerte werden Service-Routen; ein Hauptschalter (Handel immer mit Transport); Streckenübersicht mit Beispielfracht; Hub-Chancen mit Anlage abseits des Home Hubs ohne Transport, mit Hinweis. Details und von Claude festgelegte Punkte in `DECISIONS.md`.
- **Umsetzung Core:**
  - Neu `Trade/LogisticsSelfJump.swift`: `HubTransportMode`, `LogisticsJumpPoint`, `LogisticsLegKey`, `LogisticsSelfJumpTariff` (Kosten je Flug, Stückanteil bei voller Ladung, angefangene Flüge), Warnungen, `LogisticsSelfJumpEndpoint.decide` (Sprungpunkt / eigenes System / Highsec ohne Sprungpunkt), `TradeTransportLeg(pricing:origin:destination:)`.
  - `TradeModels.swift`: `mode` an Etappen- und Marktstrecken, `legPricing`/`marketRoutePricing` ohne Kurier und Ersatzwert, `LogisticsLegPricing.selfJump`.
  - `ProductionBasis.swift`: `jumpPoints`, `resolvedSelfJumps`, `selfJumpRequirements()`, `logisticsEndpoints(for:)`, idempotente Migration `migrateLogisticsLayout(systemNames:)`.
  - Planer (`IndustryPlanner.swift`, `PlannerPurchaseBook.swift`): Einkauf über einen oder mehrere Orte, Make-or-Buy, Kettenanteile, Erzvergleich, Verkauf Home → Main und Home → Coalition mit Service-Verträgen oder eigenen Flügen (`LogisticsCostBreakdown.jumpFlights`). Capitals springen immer auf eigenem Rumpf, auch wenn die übrige Fracht per Service fährt.
  - Hub-Chancen, Reaktionen, Lagerverkauf und Handel über dieselbe Preisregel; `JumpFreighterLogisticsCalculator.calculate(tariff:cargo:)`.
- **Umsetzung App:** `RuntimeState` löst eigene Sprünge je Strecke auf (Pilot, Isotopenpreise, Sicherheitsstatus, Sprungpunkt, DOTLAN; Cache mit 300-ms-Auffrischung) und führt die Migration beim Start aus. Neue Seite Logistik (`LogisticsRouteOverviewView.swift`: Streckenübersicht mit sortierbarer Tabelle, Beispielfracht, Sprungpunkte; `ProfilesView.swift`: Kurier-Panel, Etappen-Editor, Ersatzwerte und Profil-Editor entfernt). Texte in `TradeView`, `MarketBrowserView`, `OpportunityFilterGuide`, `PlaceholderViews` (Logistikkarte mit eigenen Flügen), Planer-Info-Panel (`PlannerFlowGuide.swift`), beide `Localizable.strings`.
- **Rechenprüfung:** neue Suite `LogisticsConsistencyTests`: dieselbe Fracht (100 m³, 1.000 ISK Collateral) kostet in Planer, Hub-Chancen, Reaktionen und Handel gleich viel, per Service-Route 80.000 ISK, per eigenem Sprung 5.000.000 ISK (ein Flug). Dazu Stückanteile (800 ISK bzw. 5 Mio. ÷ 300.000 m³), „nicht verfügbar“ in allen vier Bereichen, Regelwechsel je Strecke und die Sprungpunkt-Regel. `LogisticsSelfJumpTests` prüfen Altdaten, Migration, Auflösung und Tarif.
- **Bewusst geänderte Erwartungen (keine 1-Mio.-Rundung mehr):** etwa 60 Kurier-Tests laufen über eine gleichwertige Service-Route (`LogisticsTestSupport`). Beispiele: Fee-Test 1.000.000 → 400.000 ISK, Rundweg 1.000.000 → 10 ISK, Make-or-Buy-Ersparnis 2.499.909,64 → 2.512.400,64 ISK, Erzvergleich 2.000.000 → 1.902.100 ISK, Vertragsaufteilung [4 Mio., 1 Mio.] → [3,5 Mio., 330.000]. Golden Master neu aufgenommen: Planer Einzelplan 1.000.000 → 8.000 ISK Logistik (Gesamt 3.401.900,42 → 2.409.900,42), Sammelplan 1.000.000 → 4.000, Baum-Referenzpläne 1.000.000 → 79.360 bzw. 230.512; Handelsabgleich 1.000.000 → 80.000 bzw. 8.000 ISK. Verschobene UUID-Nummern stammen von der neuen Route im Fixture.
- **Prüfung:** `swift test` grün (949 Core-Tests in 66 Suites, 211 App-Tests in 32 Suites, 62 XCTest-Fälle), `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 949 Tests, `Scripts/check_planner_guide.py` und `--self-test` ok, beide `Localizable.strings` mit `plutil -lint` gültig, `git diff --check` sauber. Die Änderungen paralleler Sitzungen an `ContentView.swift`, `PlaceholderViews.swift` und `MarketBrowserView.swift` waren vor den Schlussläufen bereits committet (bis `bbee582`); die Läufe prüften also nur eigenen ungesicherten Code.
- **Sichtprüfung:** temporärer Offscreen-Rendertest (danach gelöscht) der Streckenübersicht und Sprungpunkte, hell und dunkel, mit GDSO-Route, Vergleichsmarkt und Sprungpunkt Tama: Tabelle, Regeln, Beispielkosten (8.000.000 ISK) und Gründe lesbar. Dabei gefunden und behoben: Bei unbekanntem Sicherheitsstatus behauptete der Hinweis, der Markt sei nicht bedienbar; jetzt nennt er den Versuch über das eigene System.
- **Nicht geprüft:** laufende App mit echten Hubs, Charakteren und Skills, DOTLAN-Abruf und gespeicherten Altdaten (Migration der Ersatzwerte und Profile); die Seite als Ganzes im Einstellungsfenster.
- **Offen:** Abnahme durch den Eigentümer, auch der von Claude festgelegten Punkte; Commit nur auf Auftrag.

## 30.11.2026: CI rot seit 7f27f03 – Literal-Rechnung im Test der Produktionsstatistik

- **Anlass (Benachrichtigung „Run failed: CI – main (bbee582)“):** Alle CI-Läufe seit `7f27f03` (29.11.2026) scheiterten, zuletzt Lauf 46384499301 zu `bbee582`. Letzter grüner Lauf war der zu `6c74641`.
- **Befund:** Jeder rote Lauf (46265895165, 46267430121, 46272916507, 46275078124, 46276569467, 46286952334, 46384499301) brach beim Übersetzen mit demselben einzigen Fehler ab: `ProductionStatisticsTests.swift:427:9` „the compiler is unable to type-check this expression in reasonable time“ für `let weighted: Double = 4 * 300 + 8 * 100 + 1_000 * 1`. Der Runner nutzt `macos-15` mit Swift 6.1.2, lokal läuft Swift 6.4.2; dort braucht der Ausdruck nicht einmal 60 ms (Build mit `-warn-long-expression-type-checking=60`). Tests liefen im CI seit dem 29.11. gar nicht; die App-Tests wurden dort seither nicht übersetzt. Die übrigen, kürzeren Literal-Rechnungen derselben Datei (zwei Produkte) hat der Runner fehlerfrei übersetzt.
- **Korrektur:** Die Summe steht jetzt als `[Double]`-Liste der drei Produkte mit `reduce(0, +)`; der erwartete Wert bleibt exakt 3.000. Nur Testcode geändert, App- und Kerncode unverändert. Keine Planer-Quelle berührt.
- **Prüfung:** auf `2e4a12b` plus Korrektur in eigenem Ordner (ohne die ungesicherten Änderungen paralleler Sitzungen): `swift test` grün (949 Core-Tests in 66 Suites, 211 App-Tests in 32 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 949 Tests, `git diff --check` sauber. `EVEStaticDataKit` unberührt, nicht erneut getestet. Lokal nur Swift 6.4.2; Swift 6.1.2 nicht verfügbar.
- **CI (Nachtrag):** Committet als `413fa3f` und mit `2e4a12b` gepusht. Lauf `46389667301` (`macos-15`, Swift 6.1.2) grün: 1.160 Swift-Testing-Tests (949 Core, 211 App), XCTest-Suiten (darunter 62 App-Fälle) und Planer-Info-Prüfung; übersprungen wie vorgesehen nur Real-SDE-Vergleich und 90-Tage-Messung. Damit ist `main` nach sieben roten Läufen seit `7f27f03` wieder grün, und die bis dahin verdeckten App-Tests sowie die Änderungen aus `2e4a12b` sind unter Swift 6.1.2 bestanden.

## 30.11.2026: Logistik – Capitals erklärt, Hub-Chancen-Hinweis, Sprungpunkt für Capitals

- **Auftrag des Eigentümers:** Frage, wie Capitals vom Home Hub zum Coalition Hub gesprungen werden; die Logistikseite erklärte das nicht. Nach der Antwort mit drei gefundenen Lücken: „Ja, alles drei“ umsetzen.
- **Umsetzung:**
  - `ProfilesView.swift`: Abschnitt „Capitals“ unter „Eigene Sprünge“ (vier kurze Regeln: welche Schiffsgruppen, Route je Rumpf ab Sprungpunkt, Treibstoff, Unabhängigkeit von der Streckenregel, Voraussetzung, Main Hub und Hub-Chancen); auch ohne eigenen Jump Freighter sichtbar. Der Capital-Satz im Einleitungstext ist dorthin verschoben. Fünf neue Texte in beiden `Localizable.strings`, ein Text geändert.
  - `MarketBrowserModels.swift`: Die Coalition-Hub-Chancen nennen für Capitals in jedem Fall `capital-self-jump.opportunity-unsupported` (Route und Treibstoff je Rumpf rechnet der Planer) statt der überholten Hinweise „Etappe nutzt einen JF-Service“ bzw. „Sprunglogistik aktivieren“.
  - `RuntimeState.swift`: `plannerJumpFreighterRouteLoad` lädt nur noch Capital-Routen und bestimmt Start und Ziel nach derselben Endpunktregel wie die Fracht (`selfJumpEndpoint`: Sprungpunkt, sonst System des Hubs; Highsec ohne Sprungpunkt → `logistics.jump-point-missing`). Der seit 29.11.2026 wirkungslose DOTLAN-Abruf einer Frachtroute Home → Coalition entfällt.
  - Doku: `PRODUCT.md`, `Documentation/PRODUCTION_BASIS.md`, `DECISIONS.md`, `PROJECT_STATE.md`. Das Planer-Info-Panel erwähnt Capitals nicht und bleibt zutreffend; keine Planer-Quelle im Sinne von `check_planner_guide.py` berührt.
- **Prüfung:** neue Suite `CapitalJumpPointTests` (App-Tests, ESI-Stub für drei Sonnensysteme, ohne DOTLAN): Highsec-Home-Hub ohne Sprungpunkt → Capital-Route mit `logistics.jump-point-missing` unverfügbar; mit Sprungpunkt läuft die Auflösung bis zur Pilotenwahl; ohne eigenen Jump Freighter wird nichts geladen. `MarketBrowserTests` auf den einheitlichen Hinweis umgestellt.
  `swift test` grün (949 Core-Tests in 66 Suites, 214 App-Tests in 33 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 949 Tests, `check_planner_guide.py` und `--self-test` ok, beide `Localizable.strings` mit `plutil -lint` gültig, `git diff --check` sauber. `EVEStaticDataKit` unberührt, nicht erneut getestet.
- **Sichtprüfung:** temporärer Offscreen-Rendertest der ganzen Logistikseite (Speicher nur im Arbeitsspeicher, danach gelöscht), hell und dunkel: Abschnitt „Capitals“ lesbar unter „Eigene Sprünge“, auch bei ausgeschaltetem eigenem Jump Freighter. Die deutsche Fassung ist dort nicht sichtbar, weil der Testprozess die Texte englisch zeigt.
- **Nicht geprüft:** echter DOTLAN-Abruf einer Capital-Route ab einem Sprungpunkt, echte Charaktere; ob DOTLAN eine Route ab einem Highsec-System überhaupt liefert, ist nicht belegt.
- **Offen:** Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 30.11.2026: Marktaufträge – Übersicht der offenen Orders aus der ESI

- **Auftrag des Eigentümers:** eine Übersicht aller Marktaufträge aus der ESI mit System, Item, Anzahl und Preis.
- **Eigentümerentscheide per Rückfrage:** eigener Bereich „Marktaufträge“ in der Gruppe Markt; offene Kauf- und Verkaufsaufträge aller verbundenen Charaktere (keine Historie); zusätzliche Spalten Kauf/Verkauf, Charakter, Gesamtwert und Station/Struktur; Anzahl als „verbleibend / ursprünglich“. Von Claude festgelegte Punkte (Platz nach dem Lagerverkauf-Abgleich, Ortsauflösung im Sync, getrennte Summen, Startsortierung, Aktualisieren über den Charakter-Sync) in `DECISIONS.md`.
- **Umsetzung Kern:**
  - `ESIDTOs.swift`: `ESICharacterOrderDTO` mit `volumeTotal` (ESI `volume_total`) und den Sync-Feldern `locationName`, `solarSystemID`, `solarSystemName`; alle optional, gespeicherte Altdaten dekodieren mit `nil`. Neuer Initialisierer und `withPlace`.
  - Neu `MarketOrderLocationService.swift`: NPC-Stationen über `/universe/stations/{id}/`, Strukturen über `PlayerStructureSearchService.resolveKnownStructures` (Andockrecht nötig), Systemnamen über `UniverseNameService`.
  - `CharacterSyncService.resolvedOpenOrders` ergänzt jede offene Order um Ort und System. Ein ungelöster Ort ergibt nur die Diagnose `esi.character-orders.unresolved-locations:<n>`; der Datenzustand bleibt, damit Handelslogbuch und Nettowert unberührt sind.
  - Neu `CharacterMarketOrders.swift`: `CharacterMarketOrderOverview` (Zeilen, Zustand je Charakter, Summen getrennt nach Sell und Buy) und `CharacterMarketOrderComparator` (typisierte Sortierung, fehlende Namen aufsteigend hinten, Gleichstand nach Charakter- und Order-ID).
- **Umsetzung App:** neue Ansicht `MarketOrdersView.swift` (liest die gespeicherten Orders `net-worth.open-orders.<id>` über eine gefilterte `@Query`, Itemnamen aus dem SDE, sortierbare Tabelle, Summen, Abrufzeit, Hinweise je Charakter, „Aufträge aktualisieren“ über `CharacterBatchSynchronizer`). `ContentView.swift`: `NavigationSection.marketOrders` nach dem Lagerverkauf-Abgleich. 24 neue Texte in beiden `Localizable.strings`. Xcode-Projekt um drei Quelldateien und eine Core-Testdatei ergänzt. Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `DECISIONS.md`, `PROJECT_STATE.md`. Keine Planer-Quelle berührt; das Planer-Info-Panel ist nicht betroffen.
- **Prüfung:** neue Suiten `CharacterMarketOrdersTests` (8 Tests: DTO mit und ohne neue Felder, Übersicht mit frischen, veralteten, verbotenen und fehlenden Orders, getrennte Summen, fehlende Namen, Sortierung, Ortsauflösung im Sync mit ESI-Stub für Station, Struktur, Struktur ohne Andockrecht und Systemnamen) und `MarketOrdersViewTests` (4 Tests: Platz in der Gruppe Markt, Anzahl- und Preisformat, Übersetzungen); `HUDNavigationGroupTests` um den Bereich ergänzt. Gegenprobe: Ohne Zuordnung der aufgelösten Orte scheitert der Sync-Test. Auf dem Endstand: `swift test` grün (957 Core-Tests in 67 Suites, 218 App-Tests in 34 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 957 Tests, beide `Localizable.strings` mit `plutil -lint` gültig, `git diff --check` sauber. `swift test --package-path Packages/EVEStaticDataKit` vor den letzten Ansichtskorrekturen grün (13 Tests; das Paket ist unberührt). Die einzige fremde ungesicherte Änderung war die Umstellung zweier Einträge in `dev-diary.md`.
- **Sichtprüfung:** temporärer Offscreen-Rendertest (Speicher nur im Arbeitsspeicher, drei künstliche Charaktere, fünf Orders, danach gelöscht), hell und dunkel bei 1.500 × 560 pt. Gefunden und behoben: abgeschnittener Kopf der Anzahl-Spalte und abgeschnittene Spalte Gesamtwert (Spaltenbreiten neu verteilt), blaue „Buy-Order“ wirkte wie ein kopierbarer Name (Farbe entfernt), „1 Aufträge …“ in den Hinweisen (umformuliert). Verlaufslink und Hammer fehlen im Test, weil der Host des Hauptfensters fehlt; die SwiftUI-Texte zeigt der Testprozess englisch.
- **Nicht geprüft:** Live-Abruf gegen ESI mit echten Orders und Strukturen; die Ansicht in der laufenden App (Verlaufslink, Hammer, deutsche Spaltenköpfe); sehr viele Orders.
- **Offen:** Sichtprüfung und Abnahme durch den Eigentümer, auch der von Claude festgelegten Punkte. Vorhandene Order-Snapshots erhalten Ort und ursprüngliche Menge erst mit dem nächsten Charakter-Sync. Commit nur auf Auftrag.

## 01.12.2026: Marktaufträge – getrennte Tabellen für Sell und Buy

- **Auftrag des Eigentümers:** zwei scrollbare Tabellen, die auf die Seite passen, eine für Buy, eine für Sell; Sell nach oben.
- **Eigentümerentscheide per Rückfrage:** Höhe nach Anzahl der Orders, jede Tabelle mindestens ein Viertel; Spalte Kauf/Verkauf entfällt. Von Claude festgelegt: eigene Sortierung je Tabelle, hälftige Teilung ohne Orders, leere Tabelle mit Hinweis (Details in `DECISIONS.md`).
- **Umsetzung:** `CharacterMarketOrders.swift`: `sellRows`/`buyRows`, Summen darüber; Sortierspalte `side` und `sideRank` entfernt. `MarketOrdersView.swift`: Abschnitte Sell (oben) und Buy (unten) in einem `GeometryReader`, Höhe aus `MarketOrderTableLayout.sellShare` (Anteil nach Orders, begrenzt auf 0,25 bis 0,75, ohne Orders 0,5), Überschrift „Sell-Orders: n · Summe“ bzw. „Buy-Orders: …“, eigener Sortierzustand je Tabelle; Summenzeile und Gesamt-Leertext entfallen. Texte: vier neu, vier ungenutzte entfernt (beide `Localizable.strings`). Doku: `PRODUCT.md`, `ARCHITECTURE.md`, `DECISIONS.md`, `PROJECT_STATE.md`. Keine Planer-Quelle berührt.
- **Prüfung:** `CharacterMarketOrdersTests` (Aufteilung in Sell und Buy statt Seiten-Sortierung), `MarketOrdersViewTests` (Höhenregel inklusive Grenzen, Startsortierung, neue Übersetzungen). Auf dem Endstand: `swift test` grün (957 Core-Tests in 67 Suites, 220 App-Tests in 34 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 957 Tests, beide `Localizable.strings` mit `plutil -lint` gültig, `git diff --check` sauber. `EVEStaticDataKit` unberührt, nicht erneut getestet.
- **Sichtprüfung:** temporärer Offscreen-Rendertest (12 Sell-, 4 Buy-Orders, Speicher nur im Arbeitsspeicher, danach gelöscht) bei 1.400 × 760 pt: Sell oben mit drei Vierteln der Höhe, Buy unten mit einem Viertel und eigenem Scrollbereich, Summen in den Überschriften.
- **Offen:** Ansicht mit echten Orders in der laufenden App und Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 01.12.2026: Markteinstellungen – Panel „Marktparameter“ entfernt

- **Auftrag des Eigentümers (Screenshot Markteinstellungen):** prüfen, ob „Mindestmarge für Verkäufe“ und „Zielmarge für Verkäufe“ noch eine Funktion haben; falls nicht, entfernen.
- **Befund:** `MarketProfitabilityConfiguration` in `ProductionBasis` wurde nur gespeichert, beim Sichern auf Ziel ≥ Mindest geprüft und im Panel angezeigt. Keine Rechnung, kein Filter und kein Planervergleich las die Werte; `assessment(for:)` rief nur ein Test auf. Die Panel-Beschreibung („damit Planervergleiche und spätere Marktfilter …“) beschrieb nie umgesetztes Verhalten.
- **Umsetzung:** `ProductionBasis.swift`: `SalesMarginAssessment`, `MarketProfitabilityConfiguration`, Eigenschaft, Init-Parameter, Coding-Key, Dekodierung und Kodierung von `marketProfitability` entfernt. `ProfilesView.swift` (`MarketSettingsView`): Panel, beide Bindings und die Speicherprüfung entfernt. Sechs Texte je `Localizable.strings` entfernt („Not configured“ bleibt, anderweitig genutzt). `PRODUCT.md` (Marktrollen und Preise) und `DECISIONS.md` ergänzt. Gespeicherte Basen mit dem alten Feld dekodieren weiter, das Feld wird ignoriert und beim nächsten Speichern nicht mehr geschrieben; Schema, Pfade und Migrationskette unverändert. Keine Planer-Quelle berührt; das Planer-Info-Panel ist nicht betroffen.
- **Prüfung:** die beiden Schwellen-Tests in `ProductionBasisTests` ersetzt durch `storedBasisWithRemovedSalesMarginThresholdsStillDecodes` (Altdaten mit `marketProfitability` dekodieren gleich wie ohne, Feld wird nicht neu kodiert). `swift test` grün (956 Core-Tests in 67 Suites, 220 App-Tests in 34 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 956 Tests, beide `Localizable.strings` mit `plutil -lint` gültig, `git diff --check` sauber. `EVEStaticDataKit` unberührt, nicht erneut getestet.
- **Nicht geprüft:** Ansicht der Markteinstellungen in der laufenden App; Laden der echten gespeicherten Basis (nur durch den Test belegt).
- **Offen:** Sichtprüfung und Abnahme durch den Eigentümer.

## 01.12.2026: Nettowert – BPC-Angebote über dem Produktwert zählen nicht

- **Auftrag des Eigentümers (Screenshots Nettowert):** klären, warum der Nettowert am 29./30.11.2026 um etwa 220 Mrd. ISK nach oben sprang und am 01.12.2026 zurückfiel, und ob Änderungen die Ursache waren; danach Variante A der vorgeschlagenen Absicherung umsetzen.
- **Befund:** Die gespeicherte Historie (`dashboard.wealth-history.v1`, nur lesend aus einer Kopie ausgewertet) zeigt den Sprung fast ganz im BPC-Anteil der Assets: etwa 31,8 → 230,9 → 234,9 → 30,1 Mrd. ISK. Bewertungsregel `…-v4` unverändert, Preisfunktion und Bewertungscode seit dem 26.11.2026 unverändert; `8ba8f33` betrifft nur Originale. Ursache waren Fantasie-Verträge als günstigstes oder einziges Angebot: Augoror Navy Issue (1 Run für 20 Mrd. ISK, 9 eigene Kopien, etwa 180 Mrd.), Astero (20 Mrd.) und Phantasm (5 Mrd.). Die Begrenzung auf 500 Angebote je Typ ist es nicht (Nachrechnung mit und ohne Grenze gleich). Die Blaupausenbibliothek wechselte zwischen Xanira und Doniition; das verschiebt nur die Werte je Charakter.
- **Eigentümerentscheid:** Variante A – Angebote über dem Marktwert des Produkts eines Runs zählen nicht, ohne plausibles Angebot bleibt die Kopie unbewertet (Details und abgelehnte Varianten in `DECISIONS.md`).
- **Umsetzung:** `SQLiteStaticCatalog.manufacturingProducts(blueprintTypeIDs:)` (erstes aufgelöstes Fertigungsprodukt und Ausstoß je Run). `DashboardBlueprintValuationBuilder`: `copyRunValueCeiling` (Average Price, Adjusted Price als Fallback, mal Ausstoß; ohne positiven Preis keine Grenze), `lowestCopyRunPrice(_:ceiling:)`, neuer Parameter `copyProducts`; Bewertungsregel `…-bpc-contracts-product-ceiling-v5`. `RuntimeState.dashboardBlueprintValuation` lädt die Produkte der Kopie-Typen. Texte: „BPC-Stapel ohne plausiblen Vertragspreis“ und Erläuterung der Berechnungsgrundlage in beiden `Localizable.strings`. Doku: `PRODUCT.md`, `DECISIONS.md`, `PROJECT_STATE.md`. Keine Planer-Quelle berührt; Planer und Hub-Chancen nutzen die Preisfunktion nicht.
- **Prüfung:** neue Tests `copyRunPriceIgnoresOffersAboveTheProductValueOfOneRun`, `copyRunValueCeilingUsesProductAverageThenAdjustedPriceTimesOutput`, `copyWithOnlyImplausibleOffersStaysUnvaluedInNetWorth` (Kopie mit nur einem Fantasie-Angebot zählt als „ohne plausiblen Vertragspreis“) und `manufacturingProductsMapEachBlueprintToItsFirstResolvedProduct`; Erwartung der Regelversion auf `v5`. `swift test` grün (960 Core-Tests in 67 Suites, 220 App-Tests in 34 Suites, 62 XCTest-Fälle), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 960 Tests, beide `Localizable.strings` mit `plutil -lint` gültig, `git diff --check` sauber. `EVEStaticDataKit` unberührt, nicht erneut getestet.
- **Nicht geprüft:** neuer Messpunkt in der laufenden App mit echten Daten; die Auswirkung (14 eigene BPC-Typen mit zusammen etwa 0,18 Mrd. ISK verlieren ihr bisher günstigstes Angebot) stammt aus einer Nachrechnung mit Kopien der Daten vom 01.12.2026, nicht aus der App.
- **Offen:** Sichtprüfung und Abnahme durch den Eigentümer; die Messpunkte vom 29. und 30.11.2026 bleiben unverändert (Löschen nur durch den Eigentümer); Commit nur auf Auftrag.

## 02.12.2026: Planer – Stapel je Item und Teilverkäufe

- **Auftrag des Eigentümers (Screenshots Planer):** Zehn Zeilen „Gila 1 0 0“ erschienen in „Rentabel?“, „Produkte im Plan“ und der Allianztabelle als zehn gleiche Zeilen. Gleiche Produkte sollen ein Stapel sein (z. B. 10 Einheiten), der sich wieder aufteilen lässt, etwa 2 per Allianzvertrag oder 5 Home Hub und 5 Coalition Hub. Die Kostenrechnung bleibt.
- **Eigentümerentscheide per Rückfrage:** Stapel über alle Zeilen desselben Items unabhängig von ME/TE/BPC/BPO; beliebig viele Teilmengen je Verkaufsweg mit exaktem Orderbuch-Erlös, der Allianzrest geht an den Hauptverkauf; Produktionsübersicht behält Zeilen je Eingabezeile mit Anteil nach Einheiten. Von Claude festgelegte Punkte in `DECISIONS.md`.
- **Umsetzung:** neu `PlannerSaleStacks.swift` (Stapel, Teilverkäufe, Ordertiefe, Allianzübernahme). `IndustryPlanner` quotiert je Stapel, speichert `buyOrderDepth` am Sofortverkauf und setzt `stacksSalesByProduct`; `PreparedMarketOrderBook.buyOrderDepth`. `PlannerProductEconomics`/`PlannerProfitability` rechnen je Stapel und Teil (Nettoerlös, Kosten und Gewinn je Teil, Urteil über alle Teile, Sperre fürs Vermerken nur bei Einheiten im Hauptverkauf). `ProductionOverview` und `ProductionBookViews`: Anteil je Zeile, Ziel „Aufgeteilt“ mit Rang nach dem Allianzmarkt. UI: Rentabel-Tabelle mit **Aufteilen**, Unterzeilen Hauptverkauf/Teilverkauf, Allianztabelle und „Produkte im Plan“ je Stapel, Schritt 8 mit Teilzeilen; **Entfernen** nimmt alle Zeilen des Stapels heraus (`ProductionInputFormatter.requestsRemoval`). Info-Panel (`PlannerFlowGuide.swift`) und beide `Localizable.strings` angepasst, Xcode-Projekt um die neue Datei ergänzt. Doku: `PRODUCT.md`, `DECISIONS.md`.
- **Prüfung:** neue Tests in `IndustryPlannerTests` (Stapel aus mehreren Zeilen, ältere Snapshots je Zeile, Teilverkäufe je Szenario, Allianz mit Rest im Hauptverkauf, Teilmengen innerhalb des Stapels, Ordertiefe wie die Markt-Engine) und `PlannerProfitabilityTests` (Entfernen eines Stapels, Urteil über alle Teile). Golden Master neu aufgezeichnet, der Diff enthält nur die neuen Felder `buyOrderDepth` und `stacksSalesByProduct`. `swift test` grün (968 Core-Tests in 67 Suites, 220 App-Tests), `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests), `xcodebuild test` (Debug, unsigniert, eigener DerivedData-Pfad) `TEST SUCCEEDED` mit 968 Tests.
- **Nicht geprüft:** Ansicht in der laufenden App (Aufteilen, Teilzeilen, Allianzübernahme, Produktionsübersicht mit echten Daten).
- **Offen:** Sichtprüfung und Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## 03.12.2026: Produktionsübersicht aus ESI-Jobs – Planung

- **Auftrag des Eigentümers (Screenshots Produktionsübersicht und Handelslogbuch):** die Produktionsübersicht umgestalten, sodass sie die Produktion aus der ESI übernimmt; Produkte zum Verkauf von solchen zum Verbrauch oder zur Weiterproduktion unterscheiden, von Hand einstellbar wie im Handelslogbuch.
- **Befund:** Die Charakter-Industriejobs liegen schon dauerhaft in `industry/industry-job-history.sqlite` (Schema 6) samt eingefrorenen Bewertungen; bisher nutzt sie nur die Produktionsstatistik. Die Übersicht liest nur Planerzeilen (SwiftData). Das Logbuch-FIFO kennt nur Marktverkäufe; die Verkaufsbelege kennen umgekehrt nur Markt-Zuordnungen des Logbuchs. PRODUCT.md nennt für den Allianzverkauf im Planer 2 %, der Code 0 %.
- **Eigentümerentscheide per Rückfrage (vier Runden):** ESI ersetzt die Planerzeilen (Archiv bleibt), eine Zeile je Job, Verwendungen mit Vorschlag „Weiterproduktion“, Material zu Eigenkosten, Verkäufe automatisch per gemeinsamem FIFO mit dem Logbuch, Startdatum 20.11.2026 nach Jobstart, Jobhistorie Schema 7 mit System, Umsetzung als Prompt-Reihe. Vollständig in `DECISIONS.md` (03.12.2026).
- **Ergebnis:** neue Prompt-Reihe `Documentation/PRODUKTIONSUEBERSICHT_ESI_PLAN.md` (P1 Kernmodell, P2 Speicher, P3 FIFO, P4 Laufzeit, P5 Oberfläche, P6 Planer aufräumen, P7 Abschluss); Eintrag in `DECISIONS.md`; Punkt unter „Geplant“ in `ROADMAP.md`.
- **Prüfung:** nur Dokumentation, kein Code geändert; keine Tests ausgeführt.
- **Offen:** Umsetzung ab P1 auf ausdrücklichen Auftrag; Commit nur auf Auftrag.

## 03.12.2026: Produktionsübersicht aus ESI-Jobs – P1 Kernmodell

- **Auftrag des Eigentümers:** P1 der Prompt-Reihe `Documentation/PRODUKTIONSUEBERSICHT_ESI_PLAN.md` umsetzen (reiner Rechenkern nach C1–C4 und C6, ohne Speicher, Laufzeit und UI).
- **Umsetzung:** neue Datei `Sources/EVENexusCore/Industry/ProductionJobOverview.swift`:
  - `ProductionJobUsage` (Verkauf Main/Home/Coalition/Allianz, Weiterproduktion, Verbrauch, Nicht festgelegt; `storageValue`, `sortRank`, `isSale`), `ProductionJobUsageChoice` (Handwahl vor Vorschlag, auch ein von Hand gesetztes „Nicht festgelegt“), `ProductionJobKind`, `ProductionJobStatus.resolve` (Läuft, Pausiert, Fertig, Ausgeliefert; `active` nach Ende = Fertig; abgebrochen, zurückgesetzt und unbekannt werden nicht gezeigt).
  - `ProductionJobUsageSuggester`: „Weiterproduktion“, wenn ein später gestarteter eigener, nicht abgebrochener Job das Produkt als Material (SDE) oder Blaupause nutzt oder es Material eines aktiven Plans ist.
  - `ProductionFacilityResolver`: gespeichertes System, konfigurierte Struktur, Hub-Station, sonst nur Anlagenname; dazu die Hubs am Ort.
  - `ProductionJobOverview.rows`: eine Zeile je Job ab Startdatum (Vorgabe 20.11.2026, Jobstart). Kosten nach C3 über das unveränderte `ProductionOverviewCalculation`; Real und Prog. Gewinn walletbasiert nach C4 (volle Prod.-kosten); Zeilen ohne Verkaufsverwendung „—“ in allen Verkaufs- und Gewinnspalten; Allianz mit Gebühr der Zeile (Vorgabe 0 %), ohne Broker, Logistik 0 und nur Handpreis; laufende Jobs mit vorläufiger Bewertung, ausgelieferte nur mit eingefrorener Bewertung der aktuellen Regel.
  - Filter (Charakter, Zeitraum, „Anzeigen“), Karten-Summary (nur ausgelieferte Verkaufszeilen, laufende getrennt gezählt) und `ProductionJobOverviewComparator`/`Sorter` (typisierte Werte, Fehlendes aufsteigend zuletzt, Job-ID als letzter Schlüssel).
  - Xcode-Projekt um Quelle und Testdatei ergänzt.
- **Von Claude festgelegt (zur Abnahme):** Material einer Erfindung ist der Eigenkostenwert der Bewertung, ohne diesen ihr Marktwert (Datacores werden gekauft). Eine ungültige Handangabe (negativ, nicht endlich) wird ignoriert; ihre Prüfung beim Speichern folgt in P2.
- **Prüfung:** neue `Tests/EVENexusCoreTests/ProductionJobOverviewTests.swift` mit 22 Tests (Einheiten je Art, Status, Sichtbarkeit, Verwendung und Vorschlag, Kosten und Gewinn mit und ohne Verkauf, Allianz, Handwerte, fehlende Strecke, vorläufige und eingefrorene Bewertung, Erfindung und Kopieren, ME/TE, Anlagenauflösung, Filter, Summary, Sortierung). `swift test` grün (990 Core-Tests in 68 Suites, 220 App-Tests in 34 Suites, 62 XCTest-Fälle), `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests), `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 990 Tests, `git diff --check` sauber.
- **PRODUCT.md:** unverändert, weil die App noch kein neues Verhalten zeigt; der Kern wird erst ab P4 genutzt.
- **Offen:** P2 (Speicher) auf Auftrag; die Startsortierung der Tabelle wird in P5 mit dem Eigentümer geklärt; Commit nur auf Auftrag.

## 04.12.2026: Produktionsübersicht aus ESI-Jobs – P2 Speicher

- **Auftrag des Eigentümers:** P1 committen (`b554b46`) und P2 der Prompt-Reihe `Documentation/PRODUKTIONSUEBERSICHT_ESI_PLAN.md` umsetzen (Speicher nach Abschnitt D).
- **Umsetzung `trade/trade-logbook.sqlite`, Schema 5:**
  - Nur neue Tabellen `production_job_settings`, `production_job_sales` (mit Art und Quelle eines Marktverkaufs) und `production_sale_exclusions` samt Indizes; Startdatum unter `production-overview-start` in `trade_settings`.
  - API in `TradeLogbookStore`: Einstellungen lesen; Verwendung für viele Jobs in einer Transaktion setzen oder löschen („Vorschlag wiederherstellen“; ein von Hand gesetztes „Nicht festgelegt“ bleibt); Plan-VK, Logistik und Allianzgebühr je Job (Zeile ohne Handwert wird entfernt); Produktionsverkäufe lesen, von Hand speichern und lösen (mit Ausschluss); „Keine Produktion“ als Ausschluss ohne Zuordnung; Ausschlüsse lesen; Startdatum lesen und schreiben (Vorgabe 20.11.2026); `applyReconciliation` für Logbuch-Einträge und neue FIFO-Verkäufe in einer Transaktion.
  - Neue Fehler `invalidProductionValue`, `productionSaleAlreadyStored`, `productionSaleExcluded`, `walletReferenceUnknown`, `walletReferenceOverused`. Ungültige Handwerte (negativ, nicht endlich, Gebühr ab 100 %) werden jetzt beim Speichern abgelehnt.
  - Neu `ProductionSaleReference`, `ProductionSaleArchiveUsage` und `TradeWalletJournalLink` (vorgezogen aus P3, weil die Doppelnutzungsprüfung ihn braucht); `ProductionJobSale` um Art, Quelle der Art, `reference` und `isValid` ergänzt.
- **Umsetzung `industry/industry-job-history.sqlite`, Schema 7:** Spalten `solar_system_id` und `facility_name` mit `COALESCE`-Upsert (ein bekannter Wert wird nie durch `NULL` ersetzt, ein neu aufgelöster Name ersetzt den alten); `IndustryJobMaterialEfficiencySource.invention` für Bewertungen von Erfindungsjobs. `ESIIndustryJobDTO` trägt `solar_system_id` (optional, ältere Snapshots lesbar) und `withPlace`; `CharacterSyncService.resolvedIndustryJobs` löst Anlagen über `MarketOrderLocationService` auf. `RuntimeState.recordIndustryJobHistory` gibt die DTOs unverändert weiter und braucht keine Änderung.
- **Von Claude festgelegt (zur Abnahme):**
  - Doppelnutzung bei Marktverkäufen: Geprüft wird jede berührte Transaktion, an der ein Produktionsverkauf hängt. Sie muss als Verkauf gespeichert sein, und Logbuch, Produktion und Archivbelege zusammen dürfen höchstens ihre Menge nutzen. Transaktionen nur des Logbuchs prüft die Datei wie bisher nicht, damit vorhandene Logbuchdaten den Abgleich nie blockieren.
  - Verträge: Die Buchung muss ein `contract_price` sein. Mit gespeicherten Vertragspositionen gilt als Grenze die Summe der enthaltenen Mengen aller Sorten. Ohne Positionen gibt es keine Mengenprüfung. Überweisungen tragen keine Units und werden nur auf eine `player_donation`-Buchung geprüft.
  - FIFO-Zuordnungen sind nur für Marktverkäufe und Verträge zulässig; eine von Hand gespeicherte Zuordnung hebt einen Ausschluss nicht auf.
  - Der Sync zählt nur noch nicht aufgelöste Anlagen als Diagnose. Die Diagnosen der Struktursuche fließen nicht mehr ein, wie bei den Marktaufträgen. NPC-Stationen werden über `/universe/stations/{id}` statt `/universe/names` aufgelöst.
- **Prüfung:**
  - Neue `Tests/EVENexusCoreTests/ProductionJobOverviewStoreTests.swift` mit 12 Tests, im Xcode-Projekt eingetragen: Migration 4→5 ohne Verlust, neueres Schema unverändert abgelehnt, Rundlauf aller Werte, Sammel-Setzen mit Abbruch in der Transaktion (Trigger), ungültige Werte, Startdatum, Verkäufe, Lösen und Ausschlüsse, Alles-oder-nichts bei Doppelnutzung, ungültigem Eintrag, belegter ID, Ausschluss und unbekannter Buchung, Vertragsgrenze.
  - `IndustryJobHistoryStoreTests` um 5 Tests ergänzt: Migration 6→7 ohne Verlust, neueres Schema unverändert, System und Anlage nie durch `NULL` ersetzt, Erfindungsbewertung, Auflösung im Sync samt Snapshot.
  - `swift test` grün (1007 Core-Tests in 69 Suites, 220 App-Tests in 34 Suites, 62 XCTest-Fälle). `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests). `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1007 Tests.
- **Dokumentation:** PRODUCT.md (Handelslogbuch Schema 5, Produktionsstatistik Schema 7) und ARCHITECTURE.md (Logbuch Schema 4 und 5, Jobhistorie Schema 7 statt veraltetem „schema 4“, Auflösung im Sync); Plan-Checkliste P2 abgehakt.
- **Stand:** implementiert und automatisch geprüft. Nicht live geprüft: Die Migration der echten Dateien geschieht beim ersten Start mit diesem Stand; danach öffnen ältere App-Stände das Logbuch nicht mehr.
- **Offen:** P3 (gemeinsames FIFO) auf Auftrag; Startsortierung der Tabelle in P5 klären; Commit nur auf Auftrag.

## 04.12.2026: Produktionsübersicht aus ESI-Jobs – P3 Gemeinsames FIFO

- **Auftrag des Eigentümers:** P2 committen (`457471f`) und P3 der Prompt-Reihe umsetzen (Abschnitt C5: gemeinsames FIFO mit dem Handelslogbuch, Verkaufsbelege in Gegenrichtung).
- **Vorab geprüft:** ESI-Ref-Typen der Vertragsgebühren gegen `esi/eve-glue` (`wallet_journal_ref.py`): Alle Vertrags-Ref-Typen 63–84 tragen die Vertrags-ID, darunter `contract_brokers_fee` (72), `contract_sales_tax` (73) und `contract_deposit_sales_tax` (75). Die Zuordnung zum Vertrag ist eindeutig.
- **Eigentümerentscheide 04.12.2026 (Rückfrage):** Eine Sammelbuchung aus Kaution und Steuer macht die Vertragsgebühr unbekannt (Netto und Real Gewinn „—“). Die Sperre durch „Lösen“ und „Keine Produktion“ gilt für das ganze gemeinsame FIFO; die Buchung bleibt von Hand zuordenbar. Festgehalten in `Documentation/Consolidation/DECISIONS.md`.
- **Umsetzung:**
  - `TradeWalletReconciler.reconcile` bekommt `production: ProductionSaleReconciliationInput` mit Vorgabe `.none`. Der Einkaufsdurchlauf bleibt unverändert. Der Verkaufsdurchlauf bietet jeden Marktverkauf offenen Logbuch-Einträgen (ab Logbuch-Importbeginn) und ausgelieferten Produktionszeilen (ab Produktionsstart, Verwendung „Verkauf in“ einem Hub des Verkaufsorts) gemeinsam an: Zugangsdatum, dann Logbuch vor Produktion, dann ID. Gesperrte Buchungen nimmt keiner. Die Broker-Gebühr eines Produktionsverkaufs wird aus dem Hub-Satz eingefroren. `.unavailable` importiert nur Einkäufe und meldet `salesPassSkipped`.
  - Neu `Sources/EVENexusCore/Trade/ProductionSaleReconciliation.swift`: `ProductionSaleInflow` (auch aus einer P1-Zeile), Eingabe, `ProductionContractFee` und `contractFees`, Vertragsdurchlauf (Einzeltyp-Verträge nur an Allianzzeilen, Gebühr anteilig), Liste `ProductionUnassignedSale` (mit Markierung „ausgeschlossen“) und `ProductionSaleAssigner` für die Handzuordnung.
  - `ProductionSaleDetector`: gemeinsame Einzeltyp-Regel `contractContent` (der Detektor nutzt sie selbst), `Input.journalAssigned` und `walletJournalSaleQuantities`.
  - `ProductionJobSale.contractFeeUnknown`; Handelslogbuch Schema 6 mit `production_job_sales.contract_fee_unknown`. Die Spalte wird nur angelegt, wenn sie fehlt.
- **Von Claude festgelegt (zur Abnahme):**
  - Zugang einer Produktionszeile ist ihre Fertigstellung; laufende, pausierte und fertige, nicht ausgelieferte Jobs nehmen keinen Verkauf.
  - Buchungen ohne Units je Sorte (Mehrsorten-Vertrag, Vertrag ohne Positionen, Überweisung) gehen von Hand als Ganzes an eine Zeile und verschwinden danach aus der Liste; so wird kein Betrag nach Sorten geraten. Das entspricht den Verkaufsbelegen.
  - Eine Vertragsgebühr mit positivem Betrag mindert nichts; eine Gebührenbuchung ohne Betrag macht die Gebühr unbekannt.
  - Ein Marktverkauf erscheint in „Nicht zugeordnete Verkäufe“ der Produktion, wenn seine Sorte in einer Zeile ab Produktionsstart vorkommt; Verträge ohne eine Sorte und fremde Überweisungen erscheinen immer.
  - Die Testdatei für das gemeinsame FIFO ist neu (`ProductionSaleReconciliationTests.swift`) statt einer weiteren Suite in `TradeLogbookTests.swift`.
- **Prüfung:** neue `Tests/EVENexusCoreTests/ProductionSaleReconciliationTests.swift` mit 13 Tests, im Xcode-Projekt eingetragen (gemischte Zugänge in beiden Reihenfolgen, eingefrorene Broker-Gebühr, Hubs am selben Ort, Verkauf vor Fertigstellung, unbekannte Units, beide Startdaten, Archivbelege und gespeicherte Zuordnungen, Sperre, Vertrag nur an Allianz mit Gebühr und Sammelbuchung, Mehrsorten-Vertrag und Überweisungen, zweiter Lauf ohne Änderung, unlesbare Jobhistorie, Vertragsgebühren, Handzuordnung); `ProductionSaleDetectorTests` +2, `ProductionJobOverviewStoreTests` +1 (Migration 5→6). Alle bisherigen FIFO-Tests und das Golden Master `trade-reconciliation.json` unverändert grün. `swift test` grün (1023 Core-Tests in 70 Suites, 220 App-Tests in 34 Suites, 62 XCTest-Fälle). `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests). `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1023 Tests.
- **PRODUCT.md:** Schema 6 und Hinweis, dass die App das gemeinsame FIFO noch ohne Produktionszeilen aufruft; der Logbuch-Abgleich arbeitet unverändert. ARCHITECTURE.md beschreibt Schema 6 und den Kern.
- **Stand:** implementiert und automatisch geprüft. In der App noch nicht wirksam (Laufzeit in P4); nicht live geprüft.
- **Offen:** P4 (Laufzeit) auf Auftrag; Startsortierung der Tabelle in P5 klären; Commit nur auf Auftrag.

## 04.12.2026: Produktionsübersicht aus ESI-Jobs – P4 Laufzeit

- **Auftrag des Eigentümers:** P3 committen (`ee1406f`) und P4 der Prompt-Reihe umsetzen (Kern in `RuntimeState` verdrahten).
- **Umsetzung:**
  - Neue Datei `Sources/EVENexusSimpleApp/ProductionJobDataRefresh.swift`: Bündel `TradeReconciliationInputs` (Planmaterialien, Archivbelege für Markt und Journal) und `ProductionJobOverviewContext` (dazu ME/TE der Blaupausen). `ProductionJobDataRefresh` ist aus `ProductionStatisticsView.load()` herausgelöst: Jobhistorie, BPC-Kosten, Bewertungen, neu Erfindungsbewertungen. Statistik und Übersicht nutzen dieselbe Kette; die Statistik lädt ihre Preise wie bisher zwischen Laden und Bewerten.
  - Bewertung und BPC-Kosten sind in „berechnen“ (`computeProductionJobValuations`, `computeBlueprintCopyCosts`) und „speichern“ geteilt. Ausgelieferte Jobs werden wie bisher eingefroren. Nicht ausgelieferte Jobs ab dem Startdatum bewertet `valueRunningProductionJobs` nur im Speicher, je UTC-Tag einmal (Fertigung und Reaktion, Erfindung, BPC-Kosten). `valueProductionInventionJobs` friert den Materialwert ausgelieferter Erfindungen ab dem Startdatum ein. Kern: `ProductionJobValuator.inventionValuation` mit Erfindungsinputs laut SDE × Versuche zum 30-Tage-Preis am Starttag.
  - `loadProductionJobOverview(context:)`: Jobhistorie und Bewertungen der Kette, Einstellungen, Verkäufe, Ausschlüsse und Startdatum aus dem Logbuch. Dazu Anlage und System (Systemnamen einmal je Sitzung über ESI), Gebühren der Hubs, Plan-VK aus dem Hub-Scan der Sitzung, ohne Scan vom letzten Marktbestand-Punkt. Logistik über den neuen Kern `ProductionJobLogisticsEstimator`, ME-Vorgaben des Hammers. Die Zeilen werden abseits des Hauptthreads berechnet.
  - Setter für Verwendung (auch für viele Jobs), Vorschlag wiederherstellen, Plan-VK, Logistik, Allianzgebühr, Handzuordnung, Lösen, „Keine Produktion“ und Startdatum. Jeder speichert, gleicht ab und lädt neu; eine abgelehnte Änderung lässt alles unverändert und setzt einen Hinweis.
  - `reconcileTradeLogbook(inputs:)` baut die Zugänge mit dem neuen Kern `ProductionSaleInflow.inflows` aus der Jobhistorie und schreibt über `applyReconciliation`. Die bisherige Signatur bleibt als Hülle. `ContentView` (nach dem Sync) und `TradeLogbookView` nutzen das Bündel. Ist die Jobhistorie nicht lesbar, werden Einkäufe übernommen und der Verkaufsdurchlauf wartet; das Logbuch zeigt den Hinweis.
  - `productionSaleWalletData()` reicht Markt- und Journalzuordnungen der ESI-Zeilen an die Verkaufsbelege (`journalAssigned`).
  - Fünf neue Texte in beiden `Localizable.strings`.
- **Von Claude festgelegt (zur Abnahme):**
  - Plan-VK: Hat die Sitzung einen Hub-Scan, gilt nur er. Kennt er ein Item nicht, bleibt der Preis offen, statt auf einen älteren Marktbestand-Punkt zurückzufallen (Wortlaut von Entscheid 5).
  - Logistik „gleicher Ort“: Ein Hub in derselben Anlage oder im selben System zählt als Ort der Produktion (Transport 0). Sonst gilt die Handelsroute von dort zum Ziel-Hub; ohne Hub am Produktionsort fehlt die Strecke („—“ mit Hinweis).
  - Erfindungsbewertungen beginnen mit dem Startdatum der Übersicht, damit keine alten Jobs Preisabrufe auslösen. Systemnamen gespeicherter Systeme löst die Übersicht über ESI-Namen auf; ohne Antwort bleibt der Name offen.
  - Der Hinweis zum wartenden Verkaufsdurchlauf steht schon jetzt im Handelslogbuch, weil das Warten dort ab P4 wirkt.
- **Prüfung:**
  - Neue `Tests/EVENexusSimpleAppTests/ProductionJobOverviewRuntimeTests.swift` mit 5 Tests auf der Golden-Planer-Fixture (lokale SDE, Jita und Amarr, kein Netz):
    - Jobs und Wallet: Die Zeile übernimmt den Verkauf erst mit der Verwendung „Verkauf in Home“; der Verwendungswechsel löst den Abgleich aus, die Verkaufsbelege sehen die Units.
    - Startdatum.
    - Handzuordnung, Lösen und „Keine Produktion“, Handwerte und abgelehnter Wert.
    - Unlesbare Jobhistorie: Einkauf übernommen, kein Verkaufsdurchlauf.
    - Übersetzungen.
  - `ProductionJobOverviewTests` +3 (Zugänge, Logistik-Schätzung, Erfindungsbewertung).
  - Golden Master und `ProductionStatisticsViewTests` unverändert grün. `swift test` grün (1026 Core-Tests in 70 Suites, 225 App-Tests in 35 Suites, 62 XCTest-Fälle). `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests). `xcodebuild build test` (Debug, arm64, unsigniert, eigener DerivedData-Pfad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1026 Tests.
- **PRODUCT.md:** Logbuch-Abgleich als gemeinsames FIFO samt Warten bei unlesbarer Jobhistorie; geteilte Bewertungskette mit Erfindungen in der Produktionsstatistik. ARCHITECTURE.md beschreibt die Laufzeit.
- **Stand:** implementiert und automatisch geprüft. Ohne Ansicht (P5) setzt niemand eine Verkaufsverwendung, Produktionszeilen nehmen daher noch keine Verkäufe. Nicht live geprüft.
- **Offen:** P5 (Oberfläche) auf Auftrag, dort die Startsortierung der Tabelle klären; Commit nur auf Auftrag.

## 04.12.2026: Produktionsübersicht aus ESI-Jobs – P5 Oberfläche

- **Auftrag des Eigentümers:** P4 committen (`6315152`) und P5 der Prompt-Reihe umsetzen (Ansicht nach Abschnitt E).
- **Eigentümerentscheide 04.12.2026 (Rückfrage):** Startsortierung Datum, neueste zuerst; Allianzgebühr per Klick in die Steuerspalte der Allianzzeilen (Prozent, Anzeige in ISK). Festgehalten in `Documentation/Consolidation/DECISIONS.md`.
- **Umsetzung:**
  - Neue `Sources/EVENexusSimpleApp/ProductionJobOverviewView.swift`: Kopf mit Hinweisen, Filter (Charakter mit eigenem Kopierziel, Zeitraum, Anzeigen, „Jobs ab“ mit Zurücksetzen), vier Karten, Panel „Nicht zugeordnete Verkäufe“ (Zuordnen-Popover mit Produktion und Menge, „Keine Produktion“, ausgeschlossene aufklappbar), Raster mit `SortableTableHeader` über alle 25 Spalten und eigener Zeilen-View, Klick-Feldern (`ClickToEditNumberField`) für Verkauf/Einheit, Logistik und Allianzgebühr sowie „Verkauft“-Popover mit Lösen und manuellem Verkauf. Sortieren und Filtern laufen einmal je Änderung, nicht je `body`.
  - `ProductionBookViews.swift`: `ProductionBookView` schaltet per Toolbar-Umschalter (`@AppStorage` `production-book.mode`, Vorgabe ESI-Jobs) zwischen neuer Ansicht und dem unveränderten `ProductionPlannerArchiveView`. „Verkaufsbelege“ steht nur im Archiv und öffnet weiter das Konsolidierungs-Sheet von `ContentView`.
  - `CheckboxRangeSelection.swift` (generisch, `TradeLogbookSelection` als Alias); `RuntimeState.addManualProductionSale`; 104 neue Texte in beiden `Localizable.strings`.
- **Von Claude festgelegt (zur Abnahme):**
  - Der Umschalter sitzt mittig in der Toolbar, damit die Archiv-Ansicht unverändert bleibt.
  - Karten ohne einen einzigen bekannten Wert zeigen „–“ statt „0 ISK“.
  - Beträge in der Tabelle haben höchstens zwei Nachkommastellen (Tooltip mit dem genauen Wert).
  - Das „?“ für „System nicht zugeordnet“ steht nur bei unbekanntem System. Bekannte Systeme ohne Namen in der Konfiguration (auch Hub-Stationen) werden einmal je Sitzung über ESI benannt.
  - Ein Startdatum aus dem Datumsfeld gilt als 00:00 UTC des gewählten Tages.
  - Das Panel-Thema heißt „Industriejobs“, weil „Jobs“ bereits als „Aufträge“ übersetzt ist.
- **Prüfung:**
  - Neue `Tests/EVENexusSimpleAppTests/ProductionJobOverviewViewTests.swift` mit 6 Tests: Auswahl mit Job-IDs, verborgene Zeilen bei Sammelzuordnung, Vorgaben von Umschalter und Sortierung, Startdatum in UTC, bearbeitbare Werte je Verwendung, alle Texte der Ansicht in beiden Sprachen (Quelltext-Scan). `TradeLogbookBulkUsageTests`, `MarketStockHistoryLinkTests` und `PlannerBuildLinkTests` grün.
  - `swift test` grün (1026 Core-Tests in 70 Suites, 231 App-Tests in 36 Suites, 62 XCTest-Fälle). `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests). `xcodebuild build test` (Debug) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1026 Tests, nach den Korrekturen der Sichtprüfung wiederholt.
  - **Sichtprüfung:** eigene Debug-Instanz mit eigenem Datenordner und eigener UserDefaults-Suite, ohne Hintergrunddienste, nur öffentliche SDE und erfundene Testjobs (keine Charaktere, keine Nutzerdaten). Bedienung nur über die PID per Bedienungshilfen-API, Aufnahmen nur des eigenen Fensters, danach per PID beendet und die Test-Suite gelöscht; die parallel laufende App des Eigentümers blieb unberührt. Geprüft: Umschalter und Archiv mit „Verkaufsbelege“, Filter, Karten, Panel, beide Tabellenhälften, „Verkauft“-Popover mit automatisch zugeordnetem Marktverkauf. Gefundene Mängel („0 ISK“ ohne Wert, „?“ trotz Hub-Station, vier Nachkommastellen) sind behoben und erneut sichtgeprüft.
- **PRODUCT.md:** neuer Abschnitt „Produktionsübersicht aus ESI-Jobs“; Verkaufsbelege als Teil des Planer-Archivs; Logbuch-Hinweis nachgeführt. ARCHITECTURE.md beschreibt die Ansicht.
- **Stand:** implementiert, automatisch geprüft und mit Testdaten sichtgeprüft; nicht live mit echten Daten geprüft, Eigentümerabnahme offen. „Produktion erfassen“ im Planer bleibt bis P6.
- **Offen:** P6 (Planer aufräumen) auf Auftrag; Commit nur auf Auftrag.

## 04.12.2026: Produktionsübersicht aus ESI-Jobs – P6 Planer aufräumen

- **Auftrag des Eigentümers:** P5 committen (`145d636`) und P6 der Prompt-Reihe umsetzen.
- **Umsetzung:**
  - Im Planer entfernt: die Tafel mit „Produktion erfassen“ in Schritt 8 (`recordProductionPanel`, `recordProduction`) und die Tafel „Letzte fünf Produktionen“ (`RecentProductionsView`, ihre Einbindung samt Offenlegungszustand `planner.disclosure.recent-productions`, die Abfrage der letzten Zeilen und `requestHistoricalPlan`).
  - Im Kern entfernt: `PlannerRecordBlocker` samt Test.
  - Mit entfernt, weil nur noch von der Tafel genutzt: `PlannerPersistenceController.recentProductionOverviewDescriptor` und `recentProductionLimit` sowie `ProductionOverviewGrid.requiredHeight`. Der Test `recentAndPagedQueriesKeepTheirConfiguredBounds` prüft als `pagedQueriesKeepTheirConfiguredBounds` nur noch die Seitenabfrage des Archivs.
  - `PlannerPersistenceController.recordProductionOverview` bleibt für Archiv und Tests.
  - Info-Panel (`PlannerFlowGuide.swift`): Schritt „Zielmarkt und Verkauf“ und der Pfeil zur Verkaufswahl nennen kein Erfassen mehr, je zwei Sätze, in beiden Sprachen.
  - Neun ungenutzte Texte aus beiden `Localizable.strings` entfernt (unter anderem „Record production“, „Last five productions“, „Recalculate the plan before recording it.“).
- **Aus PRODUCT.md verschoben (überholt):** „Vermerken ist gesperrt, solange der Plan nicht aktuell ist oder ein Stapel mit Einheiten im Hauptverkauf weder Wahl noch Vorschlag hat. Beim Vermerken wird ein Vorschlag als Wahl festgehalten.“ und „Auch Letzte fünf Produktionen ist standardmäßig geschlossen und lässt sich über dieselbe vollständige Offenlegungszeile öffnen.“ Schritt 8 der Planer-Tabelle und der Abschnitt „Produktionsübersicht aus ESI-Jobs“ sind nachgeführt. Die übrigen Absätze zur Archiv-Übersicht verschiebt wie geplant P7.
- **Offener Befund ohne Auftrag:** `IndustryPlanSnapshot.applyingSuggestedSales()` (Kern) wurde nur beim Erfassen benutzt und hat jetzt nur noch einen Test (`recordingFixesTheSuggestionAndKeepsTheOwnersChoice`). Der Prompt nennt es nicht, deshalb bleibt es bis zu einer Entscheidung.
- **Prüfung:** `PlannerFlowGuideTests`, `IndustryPlannerTests` und `PlannerPersistencePerformanceTests` grün. Die Regel von `Scripts/check_planner_guide.py` ist auf die Änderungen angewandt (Planer-Quelle und Info-Panel ändern sich gemeinsam), `--self-test` grün. `swift test` grün (1025 Core-Tests in 70 Suites, ein Test weniger durch den entfernten Blocker-Test; 231 App-Tests in 36 Suites; 62 XCTest-Fälle). `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests). `xcodebuild build test` (Debug) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1025 Tests.
- **Stand:** implementiert und automatisch geprüft; nicht live geprüft.
- **Offen:** P7 (Dokumentation und Abschluss) auf Auftrag; nach dem Commit `python3 Scripts/check_planner_guide.py 145d636 HEAD`; Commit nur auf Auftrag.

## 04.12.2026: Produktionsübersicht aus ESI-Jobs – P7 Dokumentation und Abschluss

- **Auftrag des Eigentümers:** P6 committen (`7352eaa`, Info-Panel-Check `ok`) und P7, den Abschluss der Prompt-Reihe, umsetzen.
- **Umsetzung (nur Dokumentation):**
  - PRODUCT.md:
    - Abschnitt „Produktionsübersicht“ mit dem tatsächlichen Verhalten: Zeilen, Einheiten, System, Verwendung und Vorschlag, Kosten, Plan-VK, Gewinn, Verkäufe aus der Wallet, Filter und Karten, Speicher, Grenzen.
    - Handelslogbuch: gemeinsames FIFO und Sperre durch „Lösen“.
    - Verkaufsbelege: Gegenrichtung zu den ESI-Zeilen.
    - Bereichstabelle nachgeführt; Archiv-Absätze sprechen vom „Planer-Archiv“.
  - ARCHITECTURE.md: Datenfluss Sync → Jobhistorie → Bewertungskette → Abgleich (FIFO) → Übersicht. Die Absätze zu „Record production“ und zur Planer-Darstellung sind auf das Archiv umgestellt.
  - PROJECT_STATE.md: neuer Abschnitt und offener Eigentümerentscheid zu `applyingSuggestedSales()`.
  - ROADMAP.md: von „Geplant“ nach „Umgesetzt, Abnahme offen“.
  - Plan: Status oben, Checkliste F, Owner-Testleitfaden J mit 20 Prüfpunkten.
  - DECISIONS.md: Richtigstellung des Befunds zur Allianzgebühr.
- **Allianzgebühr im Planer:** Der Auftrag lautete, PRODUCT.md „auf die 0 %-Annahme des Codes“ zu korrigieren. Geprüft gegen den Code: Die Allianztabelle in Schritt 4 füllt das Feld einer neuen Zeile mit 2 % vor (`PlannerAllianceSaleRow.defaultFeePercent`); nur ein leeres Feld nutzt den bestätigten Vertragssatz oder 0 %. PRODUCT.md stimmte damit im Kern schon. Es ist jetzt präzisiert und nicht pauschal auf 0 % gesetzt, die Rechenregel blieb unverändert. Der Planungsbefund vom 03.12.2026 war ungenau.
- **Aus PRODUCT.md verschoben (überholt seit P6):**
  - „Die Materialkosten je Planzeile in der Produktionsübersicht werden nach den Zweigwerten gewichtet und auf die Materialkosten des Plans skaliert, sodass ihre Summe dem Planwert entspricht.“
  - „Plan, Produktionsübersicht und neue Produktionsaufzeichnungen verwenden denselben Materialkostenbeitrag“ (jetzt: Plan und Planer-Archiv).
  - „Beim Öffnen lädt der Planner … höchstens die fünf neuesten Produktionszeilen …“ und „Die nächste Produktionsnummer wird aus genau dem höchsten gespeicherten Wert ermittelt.“
  - „Produktionsübersicht: Neue Zeilen übernehmen Kostenanteile, Zielmarkt und Szenario des Produkts.“ (jetzt: Jede früher erfasste Zeile im Planer-Archiv trägt …)
  - Bereichstabelle: „Production Overview | gespeicherte Produktionshistorie mit editierbaren Verkaufsdaten und explizit unbekannten Kosten“.
- **Prüfung:** `swift test` grün (1025 Core-Tests in 70 Suites, 231 App-Tests in 36 Suites, 62 XCTest-Fälle). `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests). `xcodebuild build test` (Debug) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1025 Tests. `git diff --check` sauber.
- **Stand der Reihe P1–P7:** implementiert und automatisch geprüft, mit isolierten Testdaten sichtgeprüft. Nicht live geprüft, keine Eigentümerabnahme.
- **Offen:**
  - Live- und Eigentümerabnahme nach Abschnitt J des Plans, einschließlich der von Claude festgelegten Punkte aus P1–P7.
  - Entscheid zu `applyingSuggestedSales()`.
  - Commit nur auf Auftrag.

## 04.12.2026: Produktionsübersicht – Filter nach Jobart

- **Auftrag des Eigentümers:** Die acht Commits der Reihe P1–P7 nach `origin` pushen (erledigt, `2e9dedb..51e213d`). Danach: Die Industriejobs der Produktionsübersicht brauchen Filter für die Gruppen Reaktion, Fertigung und so weiter.
- **Eigentümerentscheide 04.12.2026 (Rückfrage):** Mehrfachauswahl wie in der Produktionsstatistik; die Karten folgen der Kategorie. Festgehalten in `Documentation/Consolidation/DECISIONS.md`.
- **Umsetzung:**
  - Kern (`ProductionJobOverview.swift`): `rows`, `filtered` und `summary` nehmen eine Menge `kinds` von `ProductionJobKind`. Vorgabe sind alle Jobarten, bestehende Aufrufer bleiben unverändert. Eine leere Menge ergibt keine Zeile. `ProductionJobKind` ist jetzt `Identifiable`.
  - Ansicht (`ProductionJobOverviewView.swift`): Kategorie-Menü (Tooltip „Angezeigte Kategorien“) zwischen Zeitraum und „Anzeigen“ mit vier Schaltern, „Alle Kategorien zeigen“ und „Nur Fertigung und Reaktion“. Der Titel nennt alle, keine oder die gewählten Jobarten in Rangfolge. Ein Wechsel leert die Auswahl wie die übrigen Filter. Ohne Kategorie steht „Mindestens eine Kategorie wählen.“ statt der Tabelle.
  - Filterzeile: Mit einem langen Menütitel („Fertigung, Reaktion“) schnitt die Zeile bei 1800 pt Fensterbreite „Startdatum zurücksetzen“ ab. Die Zeile nutzt jetzt `ViewThatFits`: eine Zeile, solange sie passt, sonst „Jobs ab“ und „Startdatum zurücksetzen“ in einer zweiten Zeile.
  - Texte: Die Schlüssel der Produktionsstatistik werden wiederverwendet. `en.lproj` bekommt „Manufacturing“, „Reaction“ und „Invention“, die dort bisher nur über den Rückfall auf den Schlüssel erschienen.
- **Von Claude festgelegt (zur Abnahme):**
  - Das Menü sitzt zwischen Zeitraum und „Anzeigen“.
  - Die Wahl wird wie in der Produktionsstatistik nicht gespeichert und startet bei jedem Öffnen mit allen Kategorien.
  - Der Umbruch der Filterzeile in zwei Zeilen bei Platzmangel.
  - Ohne Kategorie zeigen die Karten wie bei jeder leeren Auswahl 0 und 0 ISK (Summe über keine Zeile), nicht „–“.
- **Prüfung:**
  - Neuer Kerntest `theJobKindsNarrowTheTableAndTheCardsAlike` (Tabelle und Karten je Jobart, leere Menge, Vorgabe) und App-Test `theKindMenuNamesAllNoneOrTheChosenKindsInRankOrder`. Der Quelltext-Scan der Ansicht findet alle Texte in beiden Sprachen.
  - `swift test` grün (1026 Core-Tests in 70 Suites, 232 App-Tests in 36 Suites, 62 XCTest-Fälle), nach der Layout-Korrektur wiederholt. `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests). `xcodebuild build test` (Debug) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1026 Tests, nach der Layout-Korrektur wiederholt.
  - **Sichtprüfung:** eigene Debug-Instanz mit dem isolierten Datenordner aus P5 (erfundene Testjobs: Fertigung, Erfindung, Kopieren; keine Charaktere, keine Nutzerdaten), eigener UserDefaults-Suite und ohne Hintergrunddienste. Bedienung nur über die PID, Aufnahmen nur des eigenen Fensters, danach per PID beendet und die Suite gelöscht; die parallel laufende App des Eigentümers blieb unberührt. Geprüft: Menüeinträge, „Nur Fertigung und Reaktion“ (Erfindung und Kopieren verschwinden, Titel „Fertigung, Reaktion“), Umbruch der Filterzeile, Leerzustand „Keine Kategorie“. Reaktionsjobs enthält der Testdatensatz nicht.
- **Stand:** implementiert, automatisch geprüft und mit Testdaten sichtgeprüft; nicht live geprüft, Eigentümerabnahme offen.
- **Offen:** Commit nur auf Auftrag.

## 04.12.2026: Offene Sell-Orders den Produktionen zuordnen – Planung

- **Auftrag des Eigentümers:** Produktionsübersicht und Marktaufträge mit allen Marktorders der Charaktere sollen automatisch zugeordnet werden; daraus soll der potenzielle Gewinn entstehen.
- **Befund:** Offene Orders liegen je Charakter mit Restmenge, Preis, Ort und Ausgabezeit im SwiftData-Speicher (`AppSettingKey.openOrders`); `wallet_orders` im Logbuch kennt keine Restmenge. Nur der gemeinsame Wallet-FIFO verknüpft abgeschlossene Verkäufe mit Logbuch und Produktion, und zwar nur bei Zeilen mit Handwahl „Verkauf in“. Prog. Gewinn rechnet offene Units allein mit dem Plan-VK.
- **Eigentümerentscheide per Rückfrage (zwei Runden):** Anzeige in beiden Ansichten; Prog. Gewinn mit Order-Preisen verfeinern; Zeilen ohne Handwahl mit Vorschlag „Nicht festgelegt“ bekommen „Verkauf in <Hub>“ aus der Order gespeichert; Logbuch konkurriert im gemeinsamen FIFO; Broker zum aktuellen Hub-Satz; nur zugeordnete Units bewerten; Spalten „Aus Produktion“, „Aus Logbuch“, „Kosten/Einheit“, „Pot. Gewinn“; Umsetzung als Prompt-Reihe. Vollständig in `DECISIONS.md` (04.12.2026).
- **Ergebnis:** neue Prompt-Reihe `Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md` (O1 Kernmodell, O2 Speicher mit Logbuch Schema 7, O3 Abgleich, O4 Laufzeit, O5 Oberfläche, O6 Abschluss); Eintrag in `DECISIONS.md`; Punkt unter „Geplant“ in `ROADMAP.md`.
- **Von Claude festgelegt (zur Abnahme):** acht Punkte in Abschnitt A des Plans, unter anderem charakterunabhängige Zuordnung, nur Orders an Hub-Orten, Zuordnung live und nur die automatische Verwendung gespeichert.
- **Prüfung:** nur Dokumentation, kein Code geändert; keine Tests ausgeführt.
- **Stand:** geplant, nichts implementiert.
- **Offen:** Umsetzung ab O1 auf ausdrücklichen Auftrag; Commit nur auf Auftrag.

## 04.12.2026: Offene Sell-Orders den Produktionen zuordnen – O1 Kernmodell

- **Auftrag des Eigentümers:** Prompt O1 der Reihe `Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md` hier umsetzen: reiner Rechenkern nach C1, C3 und C4, ohne Speicher, Abgleich, Laufzeit und Anzeige.
- **Umsetzung:**
  - Neu `Sources/EVENexusCore/Trade/OpenSellOrderAllocation.swift`: `OpenSellOrder` (auch aus den gespeicherten Charakter-Orders, gleiche Zustandsregel wie die Marktaufträge), Allokator `OpenSellOrderAllocation.allocate` mit Anteilen je Order, gelisteten Units je Job und je Logbuch-Eintrag, Rest ohne Zugang mit Grund und `orderUsages` für Zeilen ohne gespeicherte Verwendung.
  - Die Kandidatenordnung des Wallet-FIFO (`SaleCandidate`) ist jetzt der gemeinsame interne Typ `TradeInflowCandidate` in `TradeWalletReconciler.swift`; Order-Zuordnung und Wallet-Abgleich nutzen dieselbe Reihenfolge. Verhalten des Abgleichs unverändert.
  - `ProductionJobOverview.swift`: `ProductionJobUsageOrigin` und `ProductionJobSettings.usageOrigin`; `ProductionJobUsageChoice` kennt die Quelle (Hand, aus Order, Vorschlag), `isManual` heißt weiter „von Hand“, neu `acceptsOrderUsage`. `ProductionJobOverviewInput.listings` (Vorgabe `nil` = keine Orderdaten), Zeilenfelder `listedUnits` (bekannt, unbekannt, nicht anwendbar), `listings`, `listedNet`. Prog. Gewinn und Marge rechnen gelistete Units zum Order-Preis und nur den Rest zum Plan-VK; sind alle offenen Units gelistet, braucht die Zeile keinen Plan-VK. Neue Sortierspalte `.listed`.
  - `ProductionSaleInflow.acceptsOrderUsage` (Vorgabe `false`, aus einer Zeile übernommen). `ProductionSaleInflow.inflows(...)` füllt es erst mit O3.
  - `CharacterMarketOrders.swift`: `CharacterMarketOrderProfit.evaluate` (Units aus Produktion und Logbuch, Rest ohne Zugang, Kosten/Einheit gewichtet, Pot. Gewinn), `CharacterMarketOrderOverview.withProfits` und `profitSummary`, Sortierspalten für Produktion, Logbuch, Kosten/Einheit und Pot. Gewinn mit fehlenden Werten aufsteigend hinten.
  - `TradeLogbookEntry.keepFraction(for:)` ist öffentlich, ohne Rechenänderung.
  - Ansicht: Die Kopfzeile der Produktionsübersicht blendet `.listed` bis O5 aus (`ProductionJobOverviewLayout.shownColumns`); der Titel „Listed“/„Gelistet“ existiert in beiden Sprachen.
- **Von Claude festgelegt (zur Abnahme):**
  - Eine Order mit ungültigem Preis verteilt nichts (Grund „ungültiger Preis“); im Plan unter C1 ergänzt.
  - Ohne Orderdaten zeigen Hub-Verkaufszeilen „Gelistet“ und „Netto gelistet“ als unbekannt; Prog. Gewinn rechnet dann wie bisher alle offenen Units zum Plan-VK.
  - Produktionsanteile in den Marktaufträgen nutzen die aktuellen Sätze des Hubs, an dem der Anteil verkauft wird; bei Hub-Verkaufszeilen sind das dieselben Sätze wie in der Zeile.
  - Eine Zeile mit Verwendung „aus Order“ zählt nicht als Handwahl (`isManual` falsch). Bis O5 würde die Ansicht sie mit „(Vorschlag)“ beschriften; solche Zeilen entstehen erst mit O2/O3.
- **Prüfung:**
  - 22 neue Tests: `OpenSellOrderAllocationTests` (12), `ProductionJobOverviewTests` (7), `CharacterMarketOrdersTests` (3). Alle bisherigen FIFO-Tests und der Golden Master des Abgleichs grün.
  - `swift test` grün: 1048 Core-Tests in 71 Suites, 232 App-Tests in 36 Suites, 62 XCTest-Fälle. `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild build test` (Debug, abgeleitete Daten im Sitzungs-Scratchpad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1048 Tests in 71 Suites.
  - `git diff --check` fehlerfrei. PRODUCT.md bleibt unverändert, weil sich das sichtbare Verhalten nicht ändert (wie bei P1 der Produktionsübersicht).
- **Stand:** O1 implementiert und automatisch geprüft; nicht live geprüft, nichts sichtbar, Eigentümerabnahme offen.
- **Offen:** O2 Speicher bis O6 Abschluss auf Auftrag; Commit nur auf Auftrag. Die Dateien `ProductionJobOverview.swift`, `ProductionJobOverviewView.swift`, `ProductionJobOverviewTests.swift` enthalten zugleich die noch nicht committeten Änderungen des Jobart-Filters.

## 04.12.2026: Offene Sell-Orders den Produktionen zuordnen – O2 Speicher

- **Auftrag des Eigentümers:** Prompt O2 der Reihe `Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md` hier umsetzen: Handelslogbuch auf Schema 7 mit der Herkunft einer Verwendung.
- **Umsetzung:**
  - `TradeLogbookStore` Schema 7: Die Migration fügt `production_job_settings.usage_origin TEXT` hinzu, nur wenn die Spalte fehlt (wie Schema 6). Bestehende Verwendungen bleiben Handwahl (`NULL`).
  - `ProductionJobUsageOrigin` hat einen stabilen Speicherwert (`NULL` = Hand, `sell-order` = aus Order); ein unbekannter Wert ist eine ungültige Zeile.
  - `productionJobSettings()` liest die Herkunft. `setProductionJobUsage` schreibt Verwendung und Herkunft (`NULL`) in einem Schritt; eine Wahl von Hand macht eine Verwendung „aus Order“ zur Handwahl, das Löschen entfernt beide. Dafür setzt der interne Helfer jetzt mehrere Spalten in einer Transaktion.
  - `applyReconciliation(…, orderUsages:)` (Vorgabe leer) schreibt „Verkauf in <Hub>“ mit Herkunft „aus Order“ in derselben Transaktion wie Logbuch und Produktionsverkäufe, per Upsert nur wo `usage IS NULL`. Ungültige Job-IDs scheitern vor dem Schreiben; jeder Fehler im Lauf rollt auch die Verwendungen zurück.
  - Die App schreibt noch keine Verwendung aus Orders (folgt mit O3/O4).
- **Von Claude festgelegt (zur Abnahme):**
  - Setzt eine zweite Order für eine schon „aus Order“ gesetzte Zeile einen anderen Hub, bleibt der erste Hub (die Zeile hat dann eine gespeicherte Verwendung).
  - Ein unbekannter gespeicherter Herkunftswert gilt wie eine unbekannte Verwendung als ungültige Zeile, statt still als Handwahl gelesen zu werden.
- **Prüfung:**
  - 5 neue Tests in `ProductionJobOverviewStoreTests`: Schema 6 → 7 ohne Verlust (Einträge, Wallet, Produktionsverkäufe, Ausschlüsse, Startdatum, Verwendungen bleiben Handwahl), Rundlauf der Herkunft samt Wechsel zur Handwahl und „Vorschlag wiederherstellen“, keine Überschreibung einer gespeicherten Verwendung, unbekannter Herkunftswert, Rücknahme des ganzen Laufs. Die Prüfungen „neueres Schema wird abgelehnt“ (`TradeLogbookTests`, `ProductionJobOverviewStoreTests`) rechnen jetzt mit `schemaVersion + 1`, der Schema-5-Test mit der aktuellen Version.
  - `swift test` grün: 1053 Core-Tests in 71 Suites, 232 App-Tests in 36 Suites, 62 XCTest-Fälle. `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild build test` (Debug, abgeleitete Daten im Sitzungs-Scratchpad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1053 Tests in 71 Suites.
  - PRODUCT.md (Handelslogbuch Schema 7, Speicher der Produktionsübersicht) und ARCHITECTURE.md (Schema 7, Datenfluss) nachgeführt.
- **Stand:** O2 implementiert und automatisch geprüft; nicht live geprüft, Eigentümerabnahme offen. Beim ersten Start mit diesem Stand wandert das Handelslogbuch auf Schema 7; ältere App-Stände öffnen es danach nicht mehr.
- **Offen:** O3 Abgleich bis O6 Abschluss auf Auftrag; Commit nur auf Auftrag.

## 04.12.2026: Offene Sell-Orders den Produktionen zuordnen – O3 Abgleich

- **Auftrag des Eigentümers:** Prompt O3 der Reihe `Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md` hier umsetzen: Verwendung aus offenen Sell-Orders im Wallet-Abgleich (Abschnitt C2).
- **Umsetzung:**
  - `ProductionSaleInflow.inflows(...)` füllt `acceptsOrderUsage` aus gespeicherter Verwendung, Herkunft und Vorschlag: nur Zeilen ohne gespeicherte Verwendung mit Vorschlag „Nicht festgelegt“. Eine Verwendung „aus Order“ zählt als gespeichert.
  - `ProductionSaleReconciliationInput.openSellOrders` (Vorgabe leer).
  - `TradeWalletReconciler.reconcile`: Nach dem Einkaufsdurchlauf und vor dem Verkaufsdurchlauf läuft die Allokation aus O1 auf dem Stand vor diesem Lauf (Logbuch nach dem Einkaufsdurchlauf, offene Units nach den gespeicherten Verkäufen, dieselbe Hub-Ortszuordnung wie der Abgleich). Die Zeilen aus `orderUsages` sind für den Verkaufs- und den Vertragsdurchlauf Verkaufszeilen ihres Hubs.
  - `TradeReconciliationResult.orderUsages` für `applyReconciliation(…, orderUsages:)` aus O2. Ist die Jobhistorie nicht lesbar, entsteht keine Verwendung.
  - Die App übergibt noch keine Orders (folgt mit O4); das sichtbare Verhalten ist unverändert.
- **Von Claude festgelegt (zur Abnahme):** keine neuen Punkte; es gelten die Regeln aus Abschnitt A und C2 des Plans.
- **Prüfung:**
  - 8 neue Tests in `ProductionSaleReconciliationTests`: ohne passende Order (anderer Ort, anderes Item) gleiches Ergebnis wie ohne Orders; nur Zeilen ohne gespeicherte Verwendung mit „Nicht festgelegt“ bekommen eine Verwendung; der Verkauf aus der Order landet im selben Lauf an der neuen Verkaufszeile (Broker zum Home-Satz eingefroren); ein früherer, nicht zugeordneter Verkauf folgt, einer vor der Fertigstellung nicht; ein Logbuch-Einkauf gleichen Datums nimmt die Order zuerst; Ausschlüsse halten; ein zweiter Lauf mit der gespeicherten Verwendung ändert nichts; ohne lesbare Jobs keine Verwendung. `inflowsOfTheSharedFIFOFollowTheRowRules` prüft zusätzlich das Merkmal je Zeile. Golden Master des Abgleichs unverändert grün.
  - `swift test` grün: 1061 Core-Tests in 71 Suites, 232 App-Tests in 36 Suites, 62 XCTest-Fälle. `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild build test` (Debug, abgeleitete Daten im Sitzungs-Scratchpad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1061 Tests in 71 Suites.
  - PRODUCT.md (Handelslogbuch, Schema 7) und ARCHITECTURE.md (Abgleich) nachgeführt.
- **Stand:** O3 implementiert und automatisch geprüft; nicht live geprüft, Eigentümerabnahme offen.
- **Offen:** O4 Laufzeit bis O6 Abschluss auf Auftrag; Commit nur auf Auftrag.

## 04.12.2026: Offene Sell-Orders den Produktionen zuordnen – O4 Laufzeit

- **Auftrag des Eigentümers:** Prompt O4 der Reihe `Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md` hier umsetzen: Kern, Speicher und Abgleich in der App verdrahten.
- **Umsetzung:**
  - Neu `Sources/EVENexusSimpleApp/StoredOpenOrders.swift`: ein Decoder der gespeicherten offenen Orders je Charakter (`AppSettingKey.openOrders`, fehlend oder unlesbar = `unavailable` mit `orders.not-synchronized`). `MarketOrdersView` nutzt ihn statt ihres eigenen; `TradeReconciliationInputs.load` liest damit `openOrders`.
  - `RuntimeState.reconcileTradeLogbook` gibt die nutzbaren Sell-Orders als `openSellOrders` in den Abgleich und `result.orderUsages` an `applyReconciliation`; neue Verwendungen aus Orders lösen wie neue Verkäufe ein Neuladen offener Übersichten aus (`productionJobDataRevision`).
  - Die Hub-Ortszuordnung des Abgleichs ist jetzt `reconciliationHubLocations()`; Abgleich und Allokation nutzen sie.
  - `loadProductionJobOverview` liest zusätzlich die Logbuch-Einträge, verteilt die Orders (`OpenSellOrderAllocation`), gibt `listingsByJob` als `input.listings` (`nil` ohne nutzbare Orderdaten) und veröffentlicht `productionOpenSellOrderAllocation`, `productionOpenSellOrderProfits` (Bewertung je Order) und `productionOpenOrderStates`. Ein gescheitertes Laden leert diese Werte.
  - Kern: öffentliches `ProductionSaleReconciliation.openUnits(inflows:storedSales:)`, `CharacterMarketOrderProfit.evaluate(_ allocation:…)` und `CharacterMarketOrderOverview.withProfits(_:)` mit fertigen Bewertungen.
  - `ProductionJobDataRefresh.refreshOverviewWithMatching` bündelt Kontext, Abgleich, Laden und Bewertungskette; die Produktionsübersicht nutzt es, die Marktaufträge mit O5.
- **Sichtbare Wirkung seit O4:** Nach einem Sync bekommen Zeilen ohne gespeicherte Verwendung mit Vorschlag „Nicht festgelegt“ „Verkauf in <Hub>“, wenn eine offene Sell-Order sie erreicht, und nehmen dann Wallet-Verkäufe; Prog. Gewinn rechnet gelistete Units zum Order-Preis. Die Tabelle beschriftet eine solche Verwendung bis O5 noch mit „(Vorschlag)“, die Spalte „Gelistet“ bleibt bis O5 ausgeblendet. In PRODUCT.md so beschrieben.
- **Von Claude festgelegt (zur Abnahme):**
  - Die Übersicht nimmt die Orders aus dem beim Laden gelesenen Kontext; eine laufende Ansicht sieht neue Orders mit dem nächsten Aktualisieren (Sync oder Öffnen).
  - Ohne nutzbare Orderdaten (alle Charaktere ohne Berechtigung oder ohne Sync) bleibt „Gelistet“ unbekannt; gibt es einen Charakter mit Orders, zählen dessen Orders, die übrigen werden als Zustand geführt.
- **Prüfung:**
  - 5 neue Tests in `ProductionJobOverviewRuntimeTests` mit eigener Fixture (Golden-Fixture, Amarr als Home Hub): offene Order und Job ohne Handwahl → „Verkauf in Home Hub“ aus Order, Verkauf im selben Lauf zugeordnet, „Gelistet“ 1 zum Order-Preis, Bewertung je Order, zweiter Lauf ändert nichts; Handwahl „Nicht festgelegt“ bleibt; Charakter ohne Berechtigung im Zustand, nur solche Daten → „Gelistet“ unbekannt; unlesbare Jobhistorie → keine Verwendung und kein Verkauf; Decoder (gespeichert, fehlend, unlesbar).
  - `swift test` grün: 1061 Core-Tests in 71 Suites, 237 App-Tests in 36 Suites, 62 XCTest-Fälle. `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild build test` (Debug, abgeleitete Daten im Sitzungs-Scratchpad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1061 Tests in 71 Suites.
  - PRODUCT.md (Produktionsübersicht: Stand, Verwendung aus Order, Prog. Gewinn; Handelslogbuch: FIFO-Regel, Schema 7) und ARCHITECTURE.md (Datenfluss, Schema 7) nachgeführt.
- **Stand:** O4 implementiert und automatisch geprüft; nicht sichtgeprüft, nicht live geprüft, Eigentümerabnahme offen.
- **Offen:** O5 Oberfläche und O6 Abschluss auf Auftrag; Commit nur auf Auftrag.

## 04.12.2026: Offene Sell-Orders den Produktionen zuordnen – O5 Oberfläche

- **Auftrag des Eigentümers:** Prompt O5 der Reihe `Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md` hier umsetzen: Anzeige in Produktionsübersicht und Marktaufträgen (Abschnitt E).
- **Umsetzung:**
  - Produktionsübersicht (`ProductionJobOverviewView.swift`): Spalte „Gelistet“ hinter „Verkauf/Einheit“ (die Kopfzeile zeigt wieder alle Spalten), Tooltip mit Ø Order-Preis, je Order Charakter, Ort, Units und Preis und dem Abrufzeitpunkt; Tooltip von „Prog. Gewinn“ mit realisiertem Netto, Gelistet, Rest zum Plan-VK und Prod.-kosten; Verwendung „(aus Order)“ mit eigenem Tooltip; Hinweis, wenn Orders einzelner oder aller Charaktere fehlen; neue Fußnote zu „Gelistet“. Die Texte bauen testbare Helfer in `ProductionJobOverviewText`.
  - Marktaufträge (`MarketOrdersView.swift`): Die Spalten sind ein gemeinsamer Baustein beider Tabellen; die Sell-Tabelle bekommt „Aus Produktion“, „Aus Logbuch“, „Kosten/Einheit“ und „Pot. Gewinn“ mit Tooltips (Texte in `MarketOrderProfitText`). Unter der Sell-Überschrift steht „Pot. Gewinn ≈ …“ mit „n ohne Wert“ und „n mit Einheiten ohne Zugang“. Beim Öffnen und nach jedem Sync läuft `refreshOverviewWithMatching`; eine Anfrage während eines Laufs folgt direkt danach. Bis dahin „…“ und ein Laufhinweis, bei einem Fehler ein Hinweis und „–“. Die Produktionszeilen je Job für die Tooltips entstehen einmal je Laden, nicht je Zelle.
  - Texte: 39 neue Schlüssel in beiden `Localizable.strings`; `en.lproj` bekommt zusätzlich „Unresolved location“, das bisher nur im Deutschen stand.
- **Von Claude festgelegt (zur Abnahme):**
  - Die vier neuen Spalten stehen hinter „Gesamtwert“; die Summe steht als eigene Zeile unter der Sell-Überschrift.
  - Kosten/Einheit mit zwei Nachkommastellen wie der Preis, Pot. Gewinn ohne Nachkommastellen wie der Gesamtwert, grün oder rot.
  - Der Hinweis zu fehlenden Orders nennt Charaktere ohne Berechtigung, ohne geladene oder mit nur teilweise geladenen Orders; veraltete Orders zählen wie im Nettowert und lösen keinen Hinweis aus.
  - Eine Verwendung „aus Order“ erscheint grau wie ein Vorschlag, aber mit eigener Beschriftung.
- **Prüfung:**
  - 7 neue Tests: `ProductionJobOverviewViewTests` (Spaltenfolge, Tooltip „Gelistet“ samt leer, unbekannt und nicht anwendbar, Aufschlüsselung „Prog. Gewinn“, Beschriftung und Tooltip „aus Order“, Hinweis zu fehlenden Orders) und `MarketOrdersViewTests` (Texte zu Anteilen, Rest und Summe; Quelltext-Scan aller Texte der Ansicht in beiden Sprachen). Die bestehenden Scans finden alle Texte in beiden Sprachen; `MarketStockHistoryLinkTests` und `PlannerBuildLinkTests` grün.
  - `swift test` grün: 1061 Core-Tests in 71 Suites, 244 App-Tests in 36 Suites, 62 XCTest-Fälle. `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild build test` (Debug, abgeleitete Daten im Sitzungs-Scratchpad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1061 Tests in 71 Suites.
  - **Nicht sichtgeprüft:** Die neuen Spalten und Tooltips erscheinen nur mit Charakteren, deren offene Orders gespeichert sind. Eine isolierte Instanz mit Charakteren startet die Dashboard-Aktualisierung mit Schlüsselbund-Zugriff (Eigentümerregel aus der Projekt-Erinnerung); ohne Charaktere zeigen beide Ansichten nur leere Zustände. Die Sichtprüfung gehört deshalb zur Eigentümerabnahme (Abschnitt J des Plans).
  - PRODUCT.md (Produktionsübersicht: Spalten, Gelistet, Tooltips, „aus Order“, Hinweis; Marktaufträge: neue Spalten, Summe, Laden) und ARCHITECTURE.md nachgeführt.
- **Stand:** O5 implementiert und automatisch geprüft; nicht sichtgeprüft, nicht live geprüft, Eigentümerabnahme offen.
- **Offen:** O6 Dokumentation und Abschluss auf Auftrag; Commit nur auf Auftrag.

## 04.12.2026: Offene Sell-Orders den Produktionen zuordnen – O6 Dokumentation und Abschluss

- **Auftrag des Eigentümers:** Prompt O6 der Reihe `Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md` hier umsetzen: Dokumentation abgleichen und die Reihe abschließen.
- **Umsetzung:**
  - PRODUCT.md: Übersichtstabelle (Marktaufträge, Produktionsübersicht) um Herkunft, Kosten und Pot. Gewinn bzw. Verwendung aus Order, gelistete Units und Prog. Gewinn zum Order-Preis ergänzt; Grenzen der Produktionsübersicht um Orderstand, FIFO-Annahme, fehlende Relist-Gebühren, Orte ohne Hub und die bleibende Verwendung aus Order. Die Abschnitte Produktionsübersicht, Marktaufträge und Handelslogbuch (Schema 7, FIFO-Regel „von Hand oder aus Order“) waren mit O2–O5 nachgeführt und sind gegengelesen.
  - ARCHITECTURE.md: neuer Absatz zum Datenfluss Sync → gespeicherte Orders → `StoredOpenOrders` → Abgleich (Verwendung aus Order, Schema 7) → `loadProductionJobOverview` (Allokation, Listings, Bewertung je Order) → Produktionsübersicht und Marktaufträge.
  - PROJECT_STATE.md: neuer Abschnitt „Offene Sell-Orders den Produktionen zuordnen (04.12.2026)“ und ein offener Punkt zur Abnahme der von Claude festgelegten Punkte.
  - ROADMAP.md: Eintrag von „Geplant“ nach „Umgesetzt, Abnahme offen“.
  - Plan: Status „O1 bis O6 implementiert und automatisch geprüft“, Abschnitt F abgehakt, Abschnitt J um die Prüfpunkte 8–15 aus O1–O5 ergänzt (sie ersetzen die ausgelassene Sichtprüfung).
- **Prüfung:**
  - `swift test` grün: 1061 Core-Tests in 71 Suites, 244 App-Tests in 36 Suites, 62 XCTest-Fälle. `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild build test` (Debug, abgeleitete Daten im Sitzungs-Scratchpad) `BUILD SUCCEEDED` und `TEST SUCCEEDED` mit 1061 Tests in 71 Suites.
  - `Scripts/check_planner_guide.py` ok; keine Planer-Quelle geändert, daher kein Info-Panel-Nachtrag.
  - `git diff --check` fehlerfrei; alle neuen Links in Plan, DECISIONS, ROADMAP und PRODUCT.md lösen auf.
- **Stand der Reihe O1–O6:** implementiert und automatisch geprüft; nicht sichtgeprüft (Begründung im Eintrag O5), nicht live geprüft, nicht vom Eigentümer abgenommen.
- **Offen:**
  - Sicht-, Live- und Eigentümerabnahme nach Abschnitt J des Plans, einschließlich der von Claude festgelegten Punkte aus Abschnitt A und den Einträgen O1–O5.
  - Commit nur auf Auftrag. Die Änderungen liegen mit den noch nicht committeten Änderungen des Jobart-Filters im selben Arbeitsbaum, teils in denselben Dateien (`ProductionJobOverview.swift`, `ProductionJobOverviewView.swift`, `ProductionJobOverviewTests.swift`, `ProductionJobOverviewViewTests.swift`, `en.lproj/Localizable.strings`, `PRODUCT.md`, `DECISIONS.md`, `dev-diary.md`).

## 05.12.2026 – Seitenleiste und gemeinsame Arbeitsbereiche

- Die Seitenleiste umfasst jetzt 15 statt 22 Ziele. Das HUD zeigt fünf Gruppen. Die klassische Darstellung verwendet die flache Liste.
- Hub-Chancen bündeln die drei Verkaufsstandorte. Kaufanalysen bündeln die beiden Materialarten, Inventar die faktischen Bestände und das Produktionslager. Handel enthält Handelsrouten, Logbuch und Marktaufträge. Unter Produktion sind ESI-Jobs, Planer-Archiv und Statistik direkt erreichbar.
- Die Auswahl gilt je Fenster. Die vorher gespeicherte Produktionsansicht liefert nur den Startwert. Direktaufrufe vom Dashboard wählen den zugehörigen Kontext. Rollenabhängige Berechnung, Filter, Quellzustände und Planer-Übergabe nutzen weiterhin die Fachansichten.
- „Planbar gesamt“ im Produktionslager berücksichtigt den Schutzbestand und die reservierten Mengen aus aktiven Plänen. Die vorhandenen Positionsmengen und die Mindestbestandsalarme sind separat ablesbar. Beide breiten Tabellen lassen sich horizontal scrollen.
- Geprüft mit synthetischen Daten und isolierten Einstellungen. Zwei gleichzeitig gehaltene native Fenster (Klassisch und HUD) behielten bei 640 × 480 Punkten ihre eigene Hub-Auswahl. Nach Korrektur des oberen Abstands erreichte auch ein Klick am oberen Rand den Hub-Umschalter. Ein laufender Scan blieb beim Wechsel Main → Home → Coalition erhalten und ließ sich dort stoppen. Die Prüfung deckte außerdem getrennte Filter, die Chargenübergabe aller drei Hubs, den Material-PNG-Export, Marktaufträge, die Toolbar-Aktion „Verkaufsbelege“ und die Lagerrechnung 100 − 20 − 30 = 50 ab.
- SwiftPM-Hauptprojekt erfolgreich: 65 XCTest-Fälle, 250 Swift-Testing-Fälle der App und 1.061 Core-Fälle, davon drei optionale SDE-/Benchmarktests übersprungen (insgesamt 1.373 bestanden). Separates EVEStaticDataKit: 12 bestanden, ein optionaler Real-SDE-Test übersprungen. Nativer macOS-Debug-Build und Xcode-Tests erfolgreich, 1.058 Core-Tests bestanden und dieselben drei übersprungen. Beide Sprachdateien und `git diff --check` geprüft.
- Der [Produktüberblick](PRODUCT.md#funktionsbereiche) beschreibt die neuen Wege. Live-Prüfung mit ESI-Daten und Eigentümerabnahme stehen aus.

## 05.12.2026: Produktionsübersicht – Überarbeitung der Industriejobs

- **Auftrag des Eigentümers (Screenshot der Tabelle „Industriejobs“):** Logistik fehlte, Steuern teilweise, Prod.-kosten und Real Gewinn nur teilweise berechnet; verkaufte Jobs gesondert gruppieren; Tabelle zu breit, Spalten schmaler und ein Schalter wie in der Produktionsstatistik.
- **Diagnose (Lesekopie der Daten im Sitzungs-Scratchpad, nichts verändert):** Home Hub ist UALX-3, Svipul, Loki und Tengu liefen in B9E-H6 (konfigurierte Struktur, kein Hub-System). `ProductionJobLogisticsEstimator` kannte nur Strecken ab einem Hub am Produktionsort, deshalb Logistik „—“ und damit Prod.-kosten, Kosten/Einheit, Min. +10 %, Prog. und Real Gewinn unbekannt. Steuer „—“ bei der Ark: Allianzzeile ohne Plan-VK, die Steuerspalte rechnete nur mit Plan-VK. Gelistet und Verkauft passten zu Orders und Wallet (z. B. Gila 9 gelistet, 1 verkauft), lagen aber außerhalb des sichtbaren Bereichs.
- **Eigentümerentscheide (zwei Rückfragerunden):** vollständig in `Documentation/Consolidation/DECISIONS.md` (05.12.2026).
- **Umsetzung:**
  - Kern (`ProductionJobOverview.swift`): `ProductionFacilityPlace.isConfiguredStructure`, `countsAsHomeHub` und `transportOrigins`; der Schätzer startet bei einer konfigurierten Struktur außerhalb aller Hub-Systeme am Home Hub. `ProductionJobOverviewInput.allianceContractFeeRate` und `ProductionJobOverviewRow.allianceFeeSource` (Handwert, öffentliche Vertragsgebühr des Home Hubs, sonst 0 %). Neue `ProductionJobSaleSplit`: Verkauf ges., Steuer und Broker aus Wallet für verkaufte und aus Plan für offene Einheiten. `ProductionJobOverviewRow.isCompleted`.
  - Laufzeit (`RuntimeState.loadProductionJobOverview`): übergibt `publicContractFeeRate(for: .home)` und erhält die Strukturkennung beim Nachtragen der Systemnamen.
  - Ansicht (`ProductionJobOverviewView.swift`): Menü „Spalten“ mit vier Gruppen (`ProductionJobOverviewColumnGroup`, gespeichert unter `production-jobs.column-groups`, Vorgabe Job und Planwerte), Zeilen zeichnen nur sichtbare Spalten, schmalere Breiten, eigene eingeklappte Tafel „Abgeschlossen“, Auswahl und Tab nur über sichtbare Zeilen und Spalten, Tooltips für die Aufteilung, die Herkunft der Allianzgebühr und die Logistik ab Struktur, Fußnoten. Texte in beiden `Localizable.strings`, zwei überholte Schlüssel ersetzt.
  - Doku: PRODUCT.md (Produktionsübersicht, Allianzverkauf im Planer), Nachtrag im Plan `PRODUKTIONSUEBERSICHT_ESI_PLAN.md`, DECISIONS.md.
- **Erwartung mit den echten Daten (nachgerechnet, nicht in der App gesehen):** Svipul (12 Runs, Verkauf im Home Hub) bekommt Logistik 0 und Prod.-kosten ≈ 534,18 + 79,86 + 57,65 = 671,69 Mio. ISK, also ≈ 55,97 Mio. ISK je Einheit. Die Allianzgebühr bleibt bei 0 %, solange für UALX-3 keine öffentliche Vertragsgebühr bestätigt ist.
- **Prüfung:**
  - Neue Tests: 6 im Kern (Struktur als Home Hub, Logistik ab Struktur, Allianzgebühr-Vorrang, Echt/Plan-Aufteilung, Vertragsgebühr in der Steuer, Abgeschlossen) und 4 in der App (kompakte Vorgabe, Speicherformat der Gruppen, Spalte je Bearbeitungsfeld, Tooltip der Aufteilung); bestehender Spaltentest angepasst.
  - `swift test` grün: 1067 Core-Tests in 71 Suites, 254 App-Tests in 37 Suites, 65 XCTest-Fälle. `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild … test` (Debug, `CODE_SIGNING_ALLOWED=NO`) `TEST SUCCEEDED`, 1067 Tests in 71 Suites.
  - `Scripts/check_planner_guide.py`: keine Planer-Quelle geändert. `git diff --check` fehlerfrei; `plutil -lint` beider Sprachdateien ok.
- **Nicht geprüft:** Sichtprüfung der neuen Spalten und der Gruppe „Abgeschlossen“. Eine isolierte Instanz bräuchte Charaktere mit Jobs und Orders, das berührt den Schlüsselbund. Live-Prüfung und Eigentümerabnahme stehen aus.
- **Offen:** visuelle Prüfung in der App. Die Punkte „Von Claude festgelegt“ hat der Eigentümer am 05.12.2026 bestätigt; Commit b81ae60, gepusht.

## 05.12.2026: Navigation – Reaktionen als Reiter unter Kaufanalysen

- **Auftrag des Eigentümers (zwei Screenshots):** prüfen, ob Reaktionen und Kaufanalysen zusammenpassen, und nach der Prüfung umsetzen. Entscheid in `Documentation/Consolidation/DECISIONS.md` (05.12.2026).
- **Umsetzung:**
  - `ContentView.swift`: `NavigationSection.reactions` entfällt, die Seitenleiste hat 14 Ziele, Industrie enthält Planer, Baupläne und Produktion. Neue Reiterliste `PurchaseAnalysisPage` (Mondmaterialien, Mineralien, Reaktionen) ersetzt `WorkspaceNavigationState.purchaseKind`. `.purchase(kind)` und `.reactions(negativeOnly:)` öffnen die passende Unterseite; der Dashboard-Link „Reaktionen öffnen“ landet unter Kaufanalysen → Reaktionen mit einmaligem Negativfilter.
  - `ReactionsView`, Rechnung und die Schlüssel `reactions.market-hub-id` und `reactions.analysis-runs` bleiben unverändert. Keine neuen Übersetzungsschlüssel.
  - Tests: `HUDNavigationGroupTests` (14 Ziele, Industrie-Gruppe, gemerkte Unterseite, Reaktions-Link, neue Reiterliste mit Titeln in beiden Sprachen), `DashboardHubMineralTests` angepasst.
  - Doku: PRODUCT.md (Stile, Funktionsbereiche, Dashboard-Link, Abschnitt „Reaktionen: Ort“), ARCHITECTURE.md, PROJECT_STATE.md, DECISIONS.md.
- **Prüfung:**
  - `swift test` grün: 1067 Core-Tests in 71 Suites, 254 App-Tests in 37 Suites, 66 XCTest-Fälle. `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild … test` (Debug, `CODE_SIGNING_ALLOWED=NO`) `TEST SUCCEEDED`, 1067 Tests in 71 Suites.
  - `Scripts/check_planner_guide.py`: ok. `git diff --check` der geänderten Dateien fehlerfrei.
  - Isolierte Debug-App (nur SDE-Katalog, keine Charaktere, eigene Einstellungen): Seitenleiste „Klassisch“ zeigt 14 Einträge ohne „Reaktionen“, „Kaufanalysen“ an seinem Platz.
- **Nicht geprüft:** Reiterwechsel zu „Reaktionen“, Suchfeld der Reaktionen unter der Reiterleiste, HUD-Stil und Dashboard-Link in der App. Die Klicks per PID kamen nicht an, und der Eigentümer spielte parallel; die Sichtprüfung wurde deshalb abgebrochen.
- **Offen:** Sichtprüfung und Eigentümerabnahme; Commit nur auf Auftrag.

## 05.12.2026: Industrie – Wissenschaftsaufträge entfernt

- **Auftrag des Eigentümers (zwei Screenshots der Baupläne):** Der Button „Wissenschaftsaufträge“ ist überflüssig, Wissenschaftsjobs kommen aus der ESI. Rückfrage zum Umfang, weil gespeicherte Aufträge in die Planer-Rechnung einflossen; Entscheid „Button samt Funktion“, Details in `Documentation/Consolidation/DECISIONS.md` (05.12.2026).
- **Umsetzung:**
  - App: Toolbar-Button in `ContentView` entfernt, `ConsolidationScienceView.swift` gelöscht, `ConsolidationArea` kennt nur noch `.sales`. Der `ConsolidationController` führt keinen ESI-Bestand mehr (`esiStock`, `stockRevision`, `updateESIStock`), Vorschauen prüfen nur noch den SDE-Build.
  - Planer (`PlaceholderViews.swift`): keine Einspeisung gespeicherter Aufträge mehr (`loadScienceSupply`, reservierte Input-BPC-Runs, ME/TE- und Kostenübernahme), keine Revisionsprüfung nach der Rechnung. Beim Öffnen verwirft `PlannerManualDecisions.removingLegacyScienceSupply` Versorgungspläne mit Wissenschaftsjobs aus dem Entwurf samt der Bauplanwahl, die sie gesetzt hatten. Hilfetext zur voraussichtlichen Auftragsdauer ohne Wissenschafts-Slots und -Wartezeiten.
  - Kern: `ConsolidationScience.swift` und `ConsolidationWorkspace.scienceRunReservations()` entfernt; `science` und `SavedScienceJob` bleiben als dekodierbare Altdaten. Die Planung von Wissenschaftsjobs in Versorgungsplänen (`IndustryPlanner`) bleibt unverändert, wird aber nicht mehr gespeist.
  - Info-Panel: Schritt „Aktiven Plan speichern“ in `PlannerFlowGuide.swift` und beiden `Localizable.strings` angepasst.
  - Xcode-Projekt: Verweise auf die beiden gelöschten Dateien entfernt.
  - Tests: Reservierungstest wird zum Altdaten-Roundtrip-Test, die zwei Tests des Versorgungsadapters entfallen, der Zeitplantest baut seinen Versorgungsplan selbst, neuer Test `draftDropsLegacyScienceSupplyAndItsBlueprintChoices`. Entfallen ist auch `changingStockInvalidatesPreview`, und `RuntimeFeatureStateTests` prüft `ConsolidationArea == [.sales]`.
  - Doku: PRODUCT.md, ARCHITECTURE.md, PROJECT_STATE.md, FUNCTIONAL_CONSOLIDATION.md, FEATURE_COVERAGE.md, ACCEPTANCE.md, DECISIONS.md.
- **Prüfung:**
  - `swift test` (eigener Build-Ordner): 1066 Core-Tests in 71 Suites und 253 App-Tests in 37 Suites grün. Von 66 XCTest-Fällen schlug `AppTextSizeTests.testUnavailableViewMatchesTheSystemViewAtStandardSize` einmal fehl (Render-Vergleich 12419 statt 12431 Bytes), während parallel der Xcode-Build lief; die Einzelwiederholung der Suite war grün (11 Tests). Der Test ist von der Änderung nicht berührt.
  - `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild … test` (Debug, arm64, `CODE_SIGNING_ALLOWED=NO`, eigener DerivedData-Ordner) `TEST SUCCEEDED`, 1066 Tests in 71 Suites.
  - `Scripts/check_planner_guide.py` (Selbsttest und Regel am Arbeitsbaum) ok, `plutil -lint` beider Sprachdateien ok, `git diff --check` der geänderten Dateien fehlerfrei.
- **Nicht geprüft:** Sichtprüfung in der App (Baupläne ohne Button, Planer mit einem alten Entwurf aus Wissenschaftsaufträgen). Ob in den echten Daten Aufträge gespeichert sind, ist nicht ermittelt; produktive Daten wurden nicht gelesen.
- **Offen:** Eigentümerabnahme der Punkte „Von Claude festgelegt“ im DECISIONS-Eintrag; Commit nur auf Auftrag.

## 05.12.2026: Industrie – BPC-Kosten aus dem Median der Vertragsangebote

- **Auftrag des Eigentümers (Screenshot der Produktionsübersicht):** Ein Gila kostet laut Übersicht rund 1,26 Mrd. ISK, das stimmt nicht. Auch die übrigen Produktionen prüfen; die Kosten sollen sich am Planer orientieren, sonst am Markt.
- **Diagnose (Lesekopie der Datenbanken im Scratch-Ordner):** Material 160,7 Mio. und Installation 1,3 Mio. waren plausibel, die eingefrorenen BPC-Kosten aber 1.098 Mio. je Run. Sie waren der Mittelwert über 34 Einzel-BPC-Verträge, darunter eine 1-Run-Gila-Kopie für 36 Mrd. ISK (übrige 30–45 Mio.). Bei den anderen Produkten lag der Mittelwert höchstens rund 3,5-mal über dem Median (meist kleine Beträge), Material und Installation stimmten. ESI-Jobs sind mit keinem Planer-Plan verknüpft.
- **Entscheid:** Median der Angebote statt Mittelwert; BPC-Kosten und Materialketten rückwirkend einmal neu bewerten. Details und Festlegungen in `Documentation/Consolidation/DECISIONS.md` (05.12.2026).
- **Umsetzung:**
  - `ProductionBlueprintCopyCostValuator.medianPricePerRun` ersetzt `averagePricePerRun` (ein Wert je Vertrag, gerade Anzahl: Mittel der beiden mittleren). Regelversion 2 → 3.
  - `carriedOver`: Originale und Erfindungskosten der Regel 2 gehen unverändert in Regel 3 über; `RuntimeState.valueProductionStatisticsBlueprintCopies` bewertet nur den Rest neu.
  - `ProductionJobValuator.ruleVersion` 4 → 5, damit die Eigenkostenketten mit den neuen BPC-Kosten neu gerechnet werden. `ProductionJobValuator.blueprintMaterialEfficiency` übernimmt bei einer inzwischen verbrauchten Kopie die ME der früheren Bewertung.
  - Init-Vorgabe von `IndustryJobBlueprintCopyCost.ruleVersion` folgt der aktuellen Regel; Tooltip „BPC-Kosten“ der Statistik nennt den Median (beide Sprachen).
  - Doku: PRODUCT.md, ARCHITECTURE.md, DECISIONS.md.
  - Tests: Median gerade/ungerade, Gila-Fall mit Ausreißer, Vertrag zählt einmal, Übernahme der Regel-2-Kosten, ME-Übernahme.
- **Erwartete Wirkung (aus der Lesekopie, aktueller Vertragsindex):** Gila 1.260 → rund 204 Mio. ISK je Stück; Mackinaw (4 Stück) 754,7 → 742,3 Mio.; übrige Jobs ändern sich um wenige Prozent. Die echten Werte entstehen erst bei der Neubewertung in der App mit den dann aktuellen Angeboten.
- **Prüfung:**
  - `swift test` grün: 1070 Core-Tests in 71 Suites, 253 App-Tests in 37 Suites, 66 XCTest-Fälle. Der erste Lauf fand den geänderten Tooltip-Schlüssel im Übersetzungstest `everyStatisticsTextIsTranslatedInBothLanguages`; der Test ist nachgezogen.
  - `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild … test` (Debug, arm64, `CODE_SIGNING_ALLOWED=NO`) `TEST SUCCEEDED`, 1070 Tests in 71 Suites.
  - `git diff --check` fehlerfrei, `plutil -lint` beider Sprachdateien ok. Keine Planer-Quelle geändert.
- **Nicht geprüft:** Neubewertung mit echten Daten in der App (lädt die Preisverläufe aller Jobs erneut über ESI); bis sie durch ist, zeigen ausgelieferte Jobs „–“ bei Material und Prod.-kosten.
- **Offen:** Eigentümerabnahme der Festlegungen im DECISIONS-Eintrag; Commit nur auf Auftrag.

### Nachprüfung des Gila-Tests am 05.12.2026

Swift 6.1.2 brach beim Kompilieren der 33 regulären Testangebote ab, weil die Typinferenz im `map`-Ausdruck zu lange dauerte. [GitHub-Actions-Lauf für 5460d16](https://github.com/Radigat/EVENewEdenNexusSimple/actions/runs/47546855047)

Der Test baut die 34 Angebote einschließlich des Ausreißers jetzt in einer typisierten Liste auf. Eine Schleife berechnet Vertrags-ID und Preis einzeln. Die Eingaben und Erwartungen entsprechen denen des ersten Commits.

Lokal mit Swift 6.4.2 bestanden das Hauptpaket, das separate EVEStaticDataKit und der native Xcode-Debug-Build samt Tests. Drei optionale Core-Tests und ein Kit-Test für reale SDE-Daten wurden übersprungen. GitHub Actions prüft den Folgecommit beim Push mit Swift 6.1.2.

## 05.12.2026: Nettowert – Übergaben zwischen eigenen Charakteren erkennen

- **Auftrag des Eigentümers:** Nach der Diagnose des Asset-Absturzes im Nettowert-Verlauf (Container von Doniition zu Xanira übergeben, Xaninas ESI-Liste noch älter) Variante B umsetzen: Abgänge über Item-IDs erkennen, Bewertung als vorläufig kennzeichnen, letzten bekannten Wert zeigen, ohne ihn einzurechnen, und automatisch neu bewerten.
- **Umsetzung:**
  - `AssetSnapshot` speichert ESI `Last-Modified`/`Expires` der Liste und die `departures` (neue optionale Felder, alte Stände bleiben lesbar).
  - `AssetDepartureTracker` findet zusammengesetzte Items ohne Bauplan, die samt Inhalt aus der Liste verschwunden sind, und führt sie höchstens sechs Stunden mit. `CharacterBatchSynchronizer` rechnet das vor dem Speichern abseits des Hauptthreads (`AssetDepartureTracking`).
  - `DashboardWealthProjector` liefert `DashboardWealthTransit`, wenn ein Abgang nirgends angekommen ist und die Liste eines anderen eigenen Charakters älter ist; die Bewertung ist dann unvollständig. Abgegangene Originale behalten ihren Forschungswert.
  - `DashboardWealthRevaluation` im Hauptfenster liest die betroffenen Charaktere nach Ablauf ihrer Listen neu, bewertet und ersetzt den Tagespunkt (höchstens drei Versuche). Laden und Tagesverlauf sind dafür in `DashboardWealthInputLoader` und `DashboardWealthHistoryStore` zusammengeführt, die Dashboard und Nettowert-Ansicht mitbenutzen.
  - Nettowert-Ansicht: Hinweis unter den Karten, Zeile in der Assets-Karte, Hinweis beim gewählten Tag, Ring am Tagespunkt; Texte auf Deutsch und Englisch.
  - Doku: PRODUCT.md, ARCHITECTURE.md, DECISIONS.md (Festlegungen von Claude).
- **Prüfung:**
  - Neue Tests: `AssetTransitTests` (16 Tests: Abgang samt Inhalt, verschachtelte Container, Baupläne, Mitführen und Verfall, Dekodieren alter Stände, `Last-Modified`, unterwegs/angekommen/Corporation-Hangar/abgegangen, Abrufzeit statt ESI-Zeit, wertlose und unbewertete Abgänge, Zeitpunkt der Nachbewertung), Forschungswert abgegangener BPO, Tagespunkt-Ersetzung und Übersetzungen.
  - `swift test` grün: 1087 Core-Tests in 72 Suites, 255 App-Tests in 37 Suites, 66 XCTest-Fälle.
  - `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild … test` (Debug, arm64, `CODE_SIGNING_ALLOWED=NO`) `TEST SUCCEEDED`, 1087 Tests in 72 Suites.
  - `git diff --check` fehlerfrei, `plutil -lint` beider Sprachdateien ok. Keine Planer-Quelle geändert.
- **Nicht geprüft:** Verhalten mit echten Daten in der App, also eine reale Übergabe zwischen zwei Charakteren samt automatischer Nachbewertung; Sichtprüfung der neuen Hinweise und des Rings.
- **Offen:** Eigentümerabnahme der Festlegungen im DECISIONS-Eintrag; Commit nur auf Auftrag.

## 07.12.2026 – Sicherheit: Refresh Tokens nur im Data-Protection-Schlüsselbund

- **Auftrag:** Den Befund schließen, nach dem der Missing-Entitlement-Fallback einen frisch ausgegebenen oder erneuerten Refresh Token in einen vorher angelegten Legacy-Schlüsselbund-Eintrag schreiben konnte.
- **Umsetzung:** `KeychainRefreshTokenStore.save` schreibt nur noch in den app-eigenen Data-Protection-Schlüsselbund und gibt `errSecMissingEntitlement` unverändert als Fehler weiter. Auch Lesen schlägt ohne diese Berechtigung geschlossen fehl.
- **Legacy-Übernahme:** Ein vorhandener Legacy-Token wird nur nach einem erfolgreichen geschützten Leseversuch als neuer Data-Protection-Eintrag angelegt. Der Legacy-Eintrag wird erst danach gelöscht; die Übernahme aktualisiert keinen bereits vorhandenen geschützten Eintrag.
- **Statische Prüfung:** Neue Regressionstests beschreiben den fehlgeschlagenen Schreib- und Lesepfad ohne Legacy-Zugriff sowie die erfolgreiche einmalige Übernahme in einen neu angelegten geschützten Eintrag. Aufrufer, Fehlermeldungspfad und Dokumentation wurden gegen das neue Fail-closed-Verhalten abgeglichen.
- **Stand:** Implementiert und statisch geprüft; Live- und Eigentümerabnahme bleiben offen.

## 07.12.2026: Login-Webfenster auf bekannte Ursprünge begrenzt

- **Sicherheitsbefund:** Wiki- und Allumis-Login ließen beliebige Navigationen im eingebetteten `WKWebView` zu; auch Links für ein neues Fenster wurden unter der unveränderten Login-Oberfläche in dieselbe Webansicht geladen.
- **Umsetzung:** Die gemeinsame Navigationsgrenze erlaubt eingebettet nur HTTPS am Standard-TLS-Port für die dokumentierten Wiki-, Brave-Core-, Allumis- und EVE-SSO-Ursprünge. Nur die bekannte Allumis-Weiterleitung von `http` wird auf `https` gehoben und danach erneut gegen diese Regel geprüft. Fremde HTTPS-Ziele gehen in den Systembrowser; andere Schemas und Ports werden abgewiesen. Beide Login-Fenster zeigen den aktuellen Ursprung und verwerfen bei einem Regelverstoß ihren bestätigten Anmeldestatus.
- **Prüfquelle:** `DoctrineWebNavigationPolicyTests` hält die erlaubten Anmeldewege, täuschende Host-Suffixe, externe HTTPS-Ziele, unsichere Schemas, abweichende Ports und die enge Allumis-Ausnahme als Regressionserwartungen fest. Die Abschlussprüfung blieb entsprechend dem vorgegebenen statischen Modus bei Quell- und Diff-Inspektion; Laufzeitprüfungen wurden nicht ausgeführt.
- **Offen:** Sicht- und Laufzeitprüfung der beiden echten SSO-Abläufe sowie Eigentümerabnahme.

## 07.12.2026: Handelslogbuch – Verkaufsliste

- **Auftrag des Eigentümers (Screenshot Handelslogbuch):** „Das Handelslogbuch zeigt bisher nur alle Einkäufe, aber keine Verkäufe.“ Bis dahin standen Verkäufe nur im Editor eines Einkaufs oder unter „Nicht zugeordnete Verkäufe“ (nur Items mit Logbuch-Einkauf); Verkäufe aus der Produktion oder ohne Logbuch-Einkauf fehlten ganz.
- **Entscheide des Eigentümers (Rückfrage 07.12.2026):** Markt- und Vertragsverkäufe der Wallet zeigen; ab dem Datum „Käufe übernehmen ab“; ein Umschalter Einkäufe/Verkäufe über der Tabelle; das Panel „Nicht zugeordnete Verkäufe“ bleibt unverändert.
- **Festlegungen von Claude (zur Abnahme):**
  - Im Editor von Hand erfasste Verkäufe ohne Wallet-Buchung stehen mit Quelle „Von Hand erfasst“ ebenfalls in der Liste, weil sie Verkäufe des Logbuchs sind.
  - ISK-Überweisungen (`player_donation`) sind keine Verkäufe und fehlen; Verträge zwischen eigenen Charakteren werden wie im Abgleich nicht herausgefiltert.
  - Spalte Zuordnung mit Logbuch, Produktion, Planer-Archiv, „Mehrfach zugeordnet“, „Teilweise · n offen“, „Nicht zugeordnet“; Tooltip mit den Einheiten je Ziel. Die Liste ändert keine Zuordnung.
  - Kein eigener Filter und keine Gewinnspalte in der Verkaufsliste.
- **Umsetzung:**
  - Kern (`TradeLogbook.swift`): `TradeSalesLedger.walletRecords` (Markt-Transaktionen, positive `contract_price`-Buchungen mit Vertragsinhalt und -gebühr), `manualRecords`, `assignments`, dazu `TradeSaleRecord`, `TradeSaleAssignment` und der typisierte `TradeSaleSorter`. Orderart, gezahlte Steuer und Hub-Zuordnung nutzen dieselben Hilfen wie der Abgleich (`TradeWalletReconciler.ordersByKey`, `ownOrder`, `paidTax`, `rolesByLocation`, jetzt modulintern statt privat).
  - `RuntimeState.reconcileTradeLogbook` liest die Wallet-Verkäufe im selben Hintergrundlauf wie die Zuordnung, löst die Item-Namen über den SDE-Katalog auf und merkt sich die Mengen der Planer-Archiv-Belege. Die gespeicherten Produktionszuordnungen werden dabei immer geladen, damit die Spalte Zuordnung schon vor dem Öffnen der Produktionsübersicht stimmt.
  - `TradeLogbookView`: Umschalter (`trade-logbook.mode`, gespeichert), `TradeLogbookSalesPanel` mit sortierbaren Spalten, kopierbaren Charakter-, Item- und Hub-Namen sowie Verlaufslink und Hammer an Items. Neuer Code liegt in bestehenden Dateien, weil `project.pbxproj` fremde, nicht committete Änderungen enthält.
  - Texte auf Deutsch und Englisch; PRODUCT.md (Übersichtstabelle und Abschnitt „Handelslogbuch“, Verkaufsliste).
- **Prüfung:**
  - Neue Suite `TradeSalesLedgerTests` (4 Tests): Markt- und Vertragsverkäufe ohne Käufe und Überweisungen, Orderart und Steuer, Vertragsinhalt und -gebühr (bekannt, keine, unbekannt), nur von Hand erfasste Logbuch-Verkäufe, Zuordnung je Ziel samt teilweise und mehrfach, typisierte Sortierung mit unbekannten Werten hinten.
  - `swift test` grün: 1092 Core-Tests in 73 Suites, 260 App-Tests in 38 Suites.
  - `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild … test` (Debug, arm64, `CODE_SIGNING_ALLOWED=NO`) `TEST SUCCEEDED`, 1092 Tests in 73 Suites.
  - `git diff --check` fehlerfrei, `plutil -lint` beider Sprachdateien ok. Keine Planer-Quelle geändert.
- **Nicht geprüft:** Sichtprüfung der Verkaufsliste in der App und Verhalten mit echten Wallet-Daten.
- **Abnahme (08.12.2026):** Festlegungen oben abgenommen bis auf „kein eigener Filter“ (nicht Teil der Abnahme); „keine Gewinnspalte“ ist durch den folgenden Eintrag überholt.
- **Offen:** Sichtprüfung mit echten Wallet-Daten; Commit nur auf Auftrag.

## 07.12.2026: Handelslogbuch – Verkaufsliste mit Steuer, Maklergebühr und Reingewinn

- **Auftrag des Eigentümers (Screenshot Verkäufe):** Steuer und Gebühren der Marktverkäufe wirklich ausweisen, und zwar die Steuer beim Verkauf statt der Marktgebühren, dazu je Item den Reingewinn zwischen Produktion und Verkauf nach Abzug aller Kosten.
- **Befund:** Die Spalte „Steuer/Gebühr“ zeigte bei allen Marktverkäufen „—“. Die `transaction_tax`-Buchungen sind gespeichert, ESI liefert sie aber ohne `context_id`. Read-only gelesen in der lokalen Logbuch-Datei: 122 von 122 ohne Kontext. `TradeWalletReconciler.paidTax` verknüpfte nur über den Kontext. Dadurch rechneten Logbuch-Abgleich, Produktionszuordnung und nicht zugeordnete Verkäufe bisher mit dem Steuersatz statt mit der gezahlten Steuer.
- **Entscheide des Eigentümers (Rückfrage 07.12.2026):** siehe `Documentation/Consolidation/DECISIONS.md` (Maklergebühr wie gebucht, ausführliche Spalten, Teilwert markiert, Steuer nachtragen, Kopfsummen, Tafel „Je Item“ darüber mit Sammelzeile).
- **Umsetzung:**
  - `TradeWalletReconciler.paidTax`: Steuerbuchungen ohne Kontext werden mit der `market_transaction`-Buchung desselben Charakters gepaart (höchstens 2 s davor, die älteste freie zuerst, 0 < Steuer < Verkaufsbetrag). Der bisherige Weg über den Kontext bleibt.
  - `TradeWalletReconciler.missingSalesTax` mit `TradeSalesTaxBackfill` und `TradeLogbookStore.fillMissingSalesTax`: Der Abgleich trägt in gespeicherten Logbuch- und Produktionsverkäufen ohne Steuer vor der Zuordnung den Journalanteil nach (`UPDATE … WHERE sales_tax_paid IS NULL`).
  - `ProductionSaleDetector.walletSaleShares`: Anteile der Planer-Archiv-Belege mit eingefrorenen Kosten je Einheit. Sie werden über `TradeReconciliationInputs`/`ProductionSaleReceipts.walletSaleUsage` mit einem einzigen Lesen des Arbeitsbereichs geladen.
  - `TradeSaleProfitCalculator` (in `TradeLogbook.swift`) mit `TradeSaleProfit`, `TradeSaleAmount`, `TradeSaleProfitTotals`, `TradeSaleItemSummaryRow` und `TradeSaleItemSorter`. `TradeSaleSorter` kennt die neuen Spalten. `TradeLogbookEntry` hat neu `brokerFee(of:)` und `salesTax(of:)`; `netRevenue(of:)` nutzt sie und rechnet unverändert.
  - `TradeLogbookSalesPanel`:
    - neue Spalten; Kopfsummen und Hinweis auf unvollständige Verkäufe
    - Tafel „Je Item“ über der Liste
    - lädt die Zeilen der Produktionsübersicht einmal über `ProductionJobDataRefresh.refreshOverview` nach (wie die Marktaufträge), wenn sie noch nicht geladen sind; ohne geladene Bewertungen wären die Materialkosten unbekannt
  - Texte auf Deutsch und Englisch. Für die Spaltenköpfe gibt es eigene Schlüssel („Sale list: …“), damit „Umsatzsteuer“ und „Maklergebühr“ die bestehenden Übersetzungen anderer Ansichten nicht ändern. „Tax/fee“ ist entfernt.
  - PRODUCT.md: Handelslogbuch (Steuerverknüpfung, Nachtrag, Verkaufsliste, Reingewinn, Je Item) und Produktionsübersicht (Netto nutzt die nachgetragene Journalsteuer).
  - Neuer Code liegt weiter in bestehenden Dateien, weil `project.pbxproj` fremde, nicht committete Änderungen enthält.
- **Prüfung:**
  - Neue Suite `TradeSaleProfitTests` (11 Tests):
    - Steuer-Paarung wie bei echten Daten: zwei Verkäufe in derselben Sekunde, Buchung dazwischen, unplausibel, zu weit entfernt, Kontextweg, fremder Charakter
    - Liste zeigt die Journalsteuer
    - Nachtrag nur für leere Werte
    - Reingewinn aus Logbuch, Produktion, Archiv und offenen Einheiten
    - Verträge
    - Hub-Sätze und fehlende Sätze
    - von Hand erfasster Verkauf mit negativem Gewinn
    - fehlende Produktionskosten
    - Kopfsummen
    - Je Item mit Sortierung und Sammelzeile
    - Sortierung nach Reingewinn
  - Weitere Tests: `ProductionSaleArchiveShareTests` (Archivanteile mit und ohne vollständige Kosten) und in `ProductionJobOverviewStoreTests` `missingSalesTaxIsFilledButAStoredTaxIsNeverOverwritten`.
  - `swift test` grün (1108 Core-Tests in 75 Suites, 265 App-Tests in 38 Suites), `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests). Die letzte Runde lief nach den parallel entstandenen Änderungen an `ProductionJobOverviewView.swift` und `ProductionJobOverviewViewTests.swift`. Diese gehören zu einer anderen Sitzung und sind nicht Teil dieses Auftrags.
  - `xcodebuild … test` (Debug, arm64, `CODE_SIGNING_ALLOWED=NO`) `TEST SUCCEEDED`, 1108 Tests in 75 Suites.
  - `plutil -lint` beider Sprachdateien ok. Keine Planer-Quelle geändert.
- **Nicht geprüft:** Sichtprüfung in der App und Werte mit den echten Wallet-Daten, also ob die nachgetragene Steuer und der Reingewinn in der echten Liste stimmen.
- **Abnahme (07.12.2026):** Der Eigentümer hat Zeitfenster und Regel der Steuer-Paarung, die graue berechnete Steuer, „—“ als Maklergebühr bei Verträgen, die Sammelzeile am Ende und die Vorgabe-Sortierung der Tafel „Je Item“ abgenommen.
- **Abnahme (08.12.2026):** Der Eigentümer hat die Archivkosten-Regel abgenommen (nur eingefrorene Kosten der Archivzeile, fehlender Teil = unbekannt, kein Nachholen per Neuberechnung). Nur lesende Prüfung der App-Daten: 11 Archivzeilen ohne fehlende Material-, Installations- oder Blaupausenkosten, 5 Belegzuordnungen zu Wallet-Verkäufen alle mit vollständigen Kosten.
- **Abnahme (08.12.2026, Verkaufsliste selbst):** Der Eigentümer hat die Festlegungen des vorigen Eintrags abgenommen: von Hand erfasste Verkäufe in der Liste, keine ISK-Überweisungen, eigene Verträge nicht gefiltert, Zuordnungskategorien. „Keine Gewinnspalte“ ist durch diesen Eintrag überholt; „kein eigener Filter“ war nicht Teil der Abnahme.
- **Offen:** Sichtprüfung mit den echten Wallet-Daten (siehe „Nicht geprüft“). Möglicher Folgeauftrag: echte Journal-Maklergebühren (`brokers_fee` + SCC-Aufschlag, inklusive Order-Änderungen) den Verkäufen zuordnen. Commit nur auf Auftrag.

## 07.12.2026: Produktionsübersicht – Item-Filter in ESI-Jobs

- **Auftrag des Eigentümers (Screenshot ESI-Jobs):** „Ich brauche einen schnellen Item-Filter, damit ich nach Items suchen kann.“
- **Entscheide des Eigentümers (Rückfrage 07.12.2026):** Der Filter grenzt Industriejobs, „Abgeschlossen“ und „Nicht zugeordnete Verkäufe“ ein; die Karten folgen ihm; nur im Reiter ESI-Jobs, nicht in Planer-Archiv und Statistik.
- **Festlegungen von Claude, vom Eigentümer am 07.12.2026 bestätigt:** Teiltreffer im angezeigten Produktnamen, Groß-/Kleinschreibung und Akzente egal, Leerzeichen am Rand ignoriert. Nicht aufgelöste Items und Verträge mit mehreren Items erscheinen bei aktivem Filter nicht (nie eine Type-ID als Name). Jede Eingabe leert wie die übrigen Filter die Auswahl. Der Text wird nicht gespeichert. Eigener Leerzustand „Keine passenden Items“.
- **Umsetzung:**
  - Kern (`ProductionJobOverview.swift`): `ProductionJobOverview.itemMatches(_:query:)`; `rows`, `filtered` und `summary` nehmen `itemQuery` (Vorgabe leer, bestehende Aufrufer unverändert).
  - `ProductionJobOverviewView`: Suchfeld mit Lupe und Leeren-Knopf vorn in der Filterzeile (`production-jobs.item-search`), Filter der nicht zugeordneten Verkäufe über die aufgelösten Namen, Karten mit Item-Filter, Tooltip der Karten angepasst.
  - Texte auf Deutsch und Englisch; PRODUCT.md (Abschnitt „Produktionsübersicht“, Filter und Karten, Item-Filter).
- **Prüfung:**
  - Neue Tests in `ProductionJobOverviewTests`: Teiltreffer ohne Groß-/Kleinschreibung und Akzente, fehlender Name nie ein Treffer; Filter auf Tabelle und Karten zusammen mit Charakter, Kategorie und „Anzeigen“. `ProductionJobOverviewViewTests` prüft die Übersetzungen der neuen Texte.
  - `swift test` grün: 1094 Core-Tests in 73 Suites, 260 App-Tests in 38 Suites.
  - `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests).
  - `xcodebuild … test` (Debug, arm64, `CODE_SIGNING_ALLOWED=NO`) `TEST SUCCEEDED`, 1094 Tests in 73 Suites.
  - `git diff --check` fehlerfrei, `plutil -lint` beider Sprachdateien ok. Keine Planer-Quelle geändert.
- **Nicht geprüft:** Sichtprüfung in der App und Verhalten mit echten Jobs und Verkäufen.
- **Offen:** Sichtprüfung und Abnahme in der App.

## 07.12.2026: Produktionsübersicht – Fensterbreite und Spalte „Start“

- **Auftrag des Eigentümers (Screenshot ESI-Jobs):** „Die Tabellenbreite und die Fenster passen sich nicht an den Bildschirm an. […] Außerdem wäre es super, ein Startdatum ebenfalls zu haben, nach dem man sortieren kann.“
- **Befund:** Filterzeile (Suchfeld, Charakter, Zeitraum, Kategorie, Spalten, Anzeigen) und Sammelaktionsleiste bestanden aus Steuerungen fester Breite in einer Zeile. Der bisherige `ViewThatFits`-Umbruch verschob nur „Jobs ab“; die übrige Zeile blieb breiter als der Platz neben der Seitenleiste. Diese Mindestbreite erzwang ein Fenster breiter als der Bildschirm, die Seite samt Tafeln wurde rechts abgeschnitten. Die Tabelle hatte feste Spaltenbreiten (kompakt rund 1.830 pt).
- **Entscheide des Eigentümers (Rückfrage 07.12.2026):** Tabelle füllt die Tafel, Zusatzplatz vor allem an Produkt, sonst scrollt nur die Tabelle; Spalte „Start“ ganz links, „Datum“ heißt „Ende“; „Start“ immer sichtbar. Festgehalten in `Documentation/Consolidation/DECISIONS.md`.
- **Festlegungen von Claude (vom Eigentümer am 08.12.2026 mit der Abnahme bestätigt):** Produkt wächst zuerst bis 340 pt, danach alle Spalten im Verhältnis ihrer Mindestbreite; ganze Punkte, Rundungsrest an Produkt. Ein gespeicherter Job ohne Start zeigt „–“ und sortiert wie ein fehlender Wert; „Jobs ab“ und die Verkaufszuordnung behalten das Ende als Ersatz. Die Zeilen „Nicht zugeordnete Verkäufe“ brechen in drei Blöcken um (Verkauf, Herkunft, Aktionen), die Aktionen stehen nicht mehr rechtsbündig.
- **Umsetzung:**
  - Kern (`ProductionJobOverview.swift`): `ProductionJobOverviewRow.recordedStartDate` (Start laut ESI, `nil` ohne Start), neue Spalte `ProductionJobOverviewColumn.start` vor `.date` mit typisiertem Sortwert.
  - Ansicht (`ProductionJobOverviewView.swift`): neues `WrappingRowLayout` (Zeilenumbruch wie Wörter, Mindestbreite = breitestes Element) für Filterzeile, Sammelaktionen und nicht zugeordnete Verkäufe; „Jobs ab“ mit „Startdatum zurücksetzen“ und der Charakter-Picker mit seinem Namen bleiben jeweils zusammen. `ProductionJobOverviewLayout.widths(_:available:)` verteilt die gemessene Tabellenbreite (`onGeometryChange` je Tabelle, offen und „Abgeschlossen“ getrennt); Kopf und Zeilen nutzen dieselben Breiten. Spalte „Start“ (Tooltip „Start des Jobs laut ESI.“), Titel „Datum“ → „Ende“, Tooltip des Menüs „Spalten“ nachgeführt.
  - Texte in beiden `Localizable.strings`; PRODUCT.md (Abschnitt „Produktionsübersicht“: Start/Ende, Breite, Umbruch).
- **Prüfung:**
  - Neue Tests: Kern `theStartColumnSortsByTheReportedStartAndKeepsAMissingStartLast` (Start laut ESI, fehlender Start bleibt fehlend und sortiert hinten bzw. vorn, „Jobs ab“ behält das Ende als Ersatz, Start und Ende getrennt). App `theStartLeadsTheTableAndTheDateIsTitledEnd`, `theColumnsFillAWiderTableAndKeepTheirMinimumInANarrowerOne` (Mindestbreiten bei schmaler oder unbekannter Breite, erst Produkt, dann alle Spalten, exakte Füllung in ganzen Punkten) und `wrappingRowsBreakBeforeTheItemThatDoesNotFit`. Die Spaltenlisten des Kompakttests beginnen mit `.start`.
  - `swift test` grün: 1095 Core-Tests in 73 Suites, 263 App-Tests in 38 Suites, XCTest ohne Fehler. `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests). `xcodebuild … test` (Debug, arm64, `CODE_SIGNING_ALLOWED=NO`) `TEST SUCCEEDED`, 1095 Tests in 73 Suites. Alle Läufe auf dem Endstand.
  - `git diff --check` fehlerfrei, `plutil -lint` beider Sprachdateien ok. Keine Planer-Quelle geändert.
  - **Sichtprüfung:** eigene Debug-Instanz mit eigenem Datenordner (nur öffentlicher SDE-Katalog und elf erfundene Jobs zweier erfundener Charaktere, einer ohne Start), eigener UserDefaults-Suite, ohne Hintergrunddienste; Steuerung nur über die PID per Bedienungshilfen-API, Aufnahmen nur des eigenen Fensters, danach per PID beendet, Datenordner und Suite gelöscht. Die parallel laufende App des Eigentümers blieb unberührt. Ergebnisse: Bei 1.800 pt (Bildschirmbreite) mit kompakten Spalten bleiben Seite und Tafeln im Fenster, nur die Tabelle scrollt in ihrer Tafel (Mindestbreite rund 1.880 pt); bei 1.000 pt Fensterbreite stehen die Filter in drei Zeilen, die Sammelaktionen in zwei, das Fenster lässt sich so schmal ziehen. Ohne Spaltengruppen füllt die Tabelle bei 1.800 pt die Tafel ohne Scrollen, „Capital Construction Parts“ steht ungekürzt. „Start“ zeigt beim Job ohne Start „–“.
  - Beim Sichttest gefunden und behoben: Eine einzeilige Begrenzung schnitt in Start und Ende die Uhrzeit ab („13:…“); beide Datumsspalten brechen wieder wie vorher zweizeilig um.
- **Nicht geprüft:** Ansicht im Design New Eden HUD und mit echten Jobs, Verkäufen und nicht zugeordneten Verkäufen; die Gruppe „Abgeschlossen“ enthielt im Testdatensatz keine Zeile.
- **Stand:** Commit `104b1e5`, am 07.12.2026 nach `origin` gepusht. Am 08.12.2026 hat der Eigentümer die Änderung in der echten App abgenommen („echte App Abnahme erfolgt“), einschließlich der Festlegungen oben.
- **Offen:** nichts.

## 07.12.2026: Produktionsübersicht – Schalter „Nur notwendige Spalten“ und Verwendungsmenü je Zeile

- **Auftrag des Eigentümers (Screenshot ESI-Jobs):** „Füge einen Schalter hinzu, um nur die notwendigen spalten anzuzeigen ohne dass man vertikal scrollen muss. Wichtig ist, dass man leicht die verwendung einstellen kann.“
- **Befund:** In der Vorgabe-Ansicht (kompakte Spalten) braucht die Industriejobs-Tabelle rund 1.940 pt; bei 1.800 pt Bildschirmbreite stand „Verwendung“ rechts außerhalb des Bildes. Die Verwendung ließ sich nur über Kästchen und Sammelaktionen setzen. „Vertikal“ im Auftrag als waagerechtes Scrollen der Tabelle verstanden (in der Rückfrage so benannt).
- **Entscheide des Eigentümers (Rückfrage 07.12.2026):** Arbeitsansicht mit Ende, Status, Produkt, Einheiten, Verkauf/Einheit, Gelistet, Verkauft, Prog. Gewinn, Verwendung; im schmalen Fenster weitere Spalten nach fester Rangfolge ausblenden, Produkt, Einheiten und Verwendung bleiben; Menü direkt in der Zeile in beiden Ansichten; Verwendung mit Schalter direkt hinter Produkt. Festgehalten in `Documentation/Consolidation/DECISIONS.md`.
- **Festlegungen von Claude (zur Abnahme):** Rangfolge des Wegfalls Prog. Gewinn, Verkauf/Einheit, Ende, Verkauft, Gelistet, Status; Hinweis „Fenster zu schmal, ausgeblendet: …“ über der Tabelle; Schalter neben „Spalten“, sperrt dieses Menü, gespeichert unter `production-jobs.necessary-columns` (Vorgabe aus); ausgeblendete Spalten folgen der Regel des Menüs „Spalten“ (Eingabe speichern, Sortierung zurück auf Ende); Zeilenmenü in der Reihenfolge der Sammelaktionen, „Vorschlag wiederherstellen“ bei Vorschlagszeilen gesperrt, Auswahl bleibt stehen.
- **Umsetzung (`ProductionJobOverviewView.swift`):**
  - `ProductionJobOverviewLayout.necessaryColumns`, `necessaryColumnsDropOrder` und `necessaryColumns(available:)`: die Spaltenliste hängt an der gemessenen Breite der angezeigten Tabellen (die schmalere von offen und „Abgeschlossen“, beide mit denselben Spalten). `titleText(_:)` liefert Spaltentitel für den Hinweis aus denselben Schlüsseln wie die Köpfe.
  - Ansicht: `@AppStorage` für den Schalter, `onChange(of: columns)` statt nur der Spaltengruppen, damit auch ein Wegfall durch die Breite offene Eingaben speichert und die Sortierung zurücksetzt.
  - Neue View `ProductionJobUsageMenu` (Menü mit Menüpfeil, Titel aus `AppLocalization`, weil AppKit das Menü zeichnet); `ProductionJobOverviewRowView` gibt die Wahl über `onSetUsage` an `applyUsage(_:toRow:)` → `runtime.setProductionJobUsage` für genau diese Zeile.
  - Vier neue Texte in beiden `Localizable.strings`; PRODUCT.md (Abschnitt „Produktionsübersicht“: Schalter, Verwendung je Zeile).
- **Prüfung:**
  - Neue Tests `theNecessaryColumnsPutTheUsageBehindTheProductAndFitWithoutScrolling` (Reihenfolge, 1.040 pt Mindestbreite, unbekannte Breite zeigt alles, Wegfall in fester Reihenfolge und Tabellenordnung, jede Breite passt bis auf Produkt/Verwendung/Einheiten, Übersetzung) und `theUsageMenuOffersEveryUsageOnceInTheOrderOfTheBulkActions`.
  - Einmaliger Versuch (nicht im Repo, nutzt private SwiftUI-Interna): `ProductionJobUsageMenu` in einem Fenster außerhalb des Bildschirms, Menü über seinen Koordinator gefüllt. Einträge Weiterproduktion, Verbrauch | Verkauf in Main Hub, Home Hub, Koalitions-Hub, Verkauf an Allianz | Nicht festgelegt | Vorschlag wiederherstellen (gesperrt bei Vorschlagszeile); „Verbrauch“ ausgelöst kam als `.consumption` im Rückruf an. Dabei gefunden und behoben: `Section` erzeugte doppelte Trennlinien, „Vorschlag wiederherstellen“ hing an der SwiftUI-Bundle-Übersetzung.
  - **Sichtprüfung:** eigene Debug-Instanz mit eigenem Datenordner (nur öffentlicher SDE-Katalog, zehn erfundene Jobs zweier erfundener Charaktere), eigener UserDefaults-Suite, ohne Hintergrunddienste; Steuerung nur über die PID per Bedienungshilfen-API, Aufnahmen nur des eigenen Fensters; danach beendet, Datenordner und Suite gelöscht. Die laufende App des Eigentümers blieb unberührt. Ergebnisse: Schalter aus wie bisher (Tabelle scrollt); an bei 1.800 pt neun Spalten ohne Scrollen, Verwendung hinter Produkt mit Menüpfeil, „Spalten“ gesperrt; Schalter über Neustart erhalten; Handwahl per Sammelaktion erscheint in Primärfarbe, Vorschläge grau; bei 1.150 pt fallen Verkauf/Einheit und Prog. Gewinn weg, bei 1.000 pt zusätzlich Ende und Verkauft, der Hinweis nennt sie.
  - Endstand: `swift test` grün (1108 Core-Tests in 75 Suites, 265 App-Tests in 38 Suites), `swift test --package-path Packages/EVEStaticDataKit` grün (13 Tests), `xcodebuild … test` (Debug, arm64, `CODE_SIGNING_ALLOWED=NO`) `TEST SUCCEEDED` mit 1108 Tests. `git diff --check` fehlerfrei, `plutil -lint` beider Sprachdateien ok. Keine Planer-Quelle geändert.
- **Nicht geprüft:** Öffnen des Zeilenmenüs per echtem Klick (AX-Druck öffnet es nicht, solange die App nicht vorn ist; die Instanz wurde nicht nach vorn geholt, um die Arbeit des Eigentümers nicht zu stören); Design New Eden HUD; echte Jobs. Unter rund 1.000 pt Fensterbreite wird die Seite selbst rechts abgeschnitten (Filterzeile, Karten) – unabhängig vom Schalter, bestand schon vorher.
- **Offen:** Abnahme durch den Eigentümer, einschließlich der Festlegungen oben. Commit nur auf Auftrag.

## 09.12.2026: Begrenzte ESI- und SSO-Antworten

- **Befund:** Die Live-Transporte bauten ESI- und SSO-Antworten mit
  `URLSession.data(for:)` vollständig auf, bevor die vorhandenen Größenprüfungen
  griffen. Mehrseitige ESI-Abrufe begrenzten Seitenzahl und Parallelität, aber
  nicht die Summe der kodierten Bytes oder dekodierten Elemente.
- **Umsetzung:** `BoundedURLSessionData` liest Live-Bodys stückweise, prüft eine
  deklarierte Länge vor der Iteration und beendet den Transfer am ersten Byte
  oberhalb der Grenze. ESI behält 32 MiB je Antwort, SSO 1 MiB. Ein gemeinsames
  Seitenbudget begrenzt Generic-, Hub-, Wallet- und Public-Contracts-Abrufe auf
  64 MiB und 500.000 Elemente; gültige Werte innerhalb der Grenzen werden wie
  bisher vollständig und in Seitenreihenfolge übernommen.
- **Statische Prüfung:** Neue Quelltests beschreiben die Ablehnung deklarierter
  und tatsächlich empfangener Übergrößen, die Zulässigkeit der exakten Grenze
  sowie beide aggregierten Seitenbudgets. Die direkten Aufrufer und bestehenden
  Mehrseitentests belegen unveränderte Fehlerabbildung, Reihenfolge und normale
  Ergebnisse auf Quelltextebene; Laufzeitprüfungen waren im statischen
  Prüfmodus nicht Bestandteil dieses Auftrags.
- **Offen:** Keine fachliche Änderung oder Live-Abnahme behauptet; Commit nur
  auf Auftrag.
