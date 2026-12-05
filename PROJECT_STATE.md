# EVE New Eden Nexus - Assets, Industry, Markets – Projektstatus

Stand: 05.12.2026. Modellvorgaben je Werkzeug: [MODEL_POLICY.md](MODEL_POLICY.md).
Es gibt nur einen aktiven Projektstand: `/Users/svenstolze/Developer/EVE New Eden Nexus - Assets, Industry, Markets`.
Legacy-Projekte dienen ausschließlich als Quelle für die Konsolidierung.

## Fachlicher Stand

Die organisatorische Basis `182f1a9` ist um die freigegebenen vorhandenen Fachabläufe ergänzt:
Preisprofile (seit 22.10.2026 entfernt), manuelle Lager/CSV (seit 30.10.2026 entfernt),
konkrete Wissenschaftsaufträge (seit 05.12.2026 entfernt), Kosten-/Verkaufsbelege und lokale Sicherung/Wiederherstellung.
Die heutige Oberfläche und aktuelle Berechnungen bleiben Grundlage. V3 ergänzt die Datenhaltung;
bestehende Modelle, Nummern, historische Werte und technische Kennungen werden erhalten.
Fertigungsprojekte, Reservierungen sowie Einkaufsbudget und -fortschritt sind seit 19.10.2026 auf
Eigentümerentscheid entfernt; der Planner rechnet direkt aus Eingabe, ESI-Bestand und Handeingabe.
Manuelle Preisprofile sind seit 22.10.2026 entfernt (keine Berechnung las sie);
Sicherung/Wiederherstellung ist in die allgemeinen Einstellungen integriert. Die früheren gemeinsamen
Toolbar-Einstiege und der bereichsumschaltende Projektverwaltungsdialog sind entfernt.
Der seit 26.09.2026 nicht mehr eingebundene Market Browser ist seit 07.11.2026 entfernt.

Maßgeblich: [Funktionsvertrag](Documentation/Consolidation/FUNCTIONAL_CONSOLIDATION.md),
[Feature-Zuordnung](Documentation/Consolidation/FEATURE_COVERAGE.md) und
[aktuelle Verifikation](Documentation/Consolidation/FUNCTIONAL_VALIDATION.md).

## Grenzen

- Keine Migration alter Nexus-Datenbanken; vorhandene aktuelle Nutzerdaten werden additiv migriert.
- Zurückgezogene Finanzansichten und nur geplante Vorhaben bleiben ausgeschlossen.
- Tests verwenden ausschließlich synthetische Bestände. Reale SDE-Abnahme und
  vollständige Eigentümerabnahme werden nicht behauptet. SSO und ESI hat der
  Eigentümer am 19.10.2026 mit dem signierten Debug-Build live geprüft.
- VoiceOver wird nicht unterstützt und ist kein Abnahmeschritt (Entscheidung des
  Eigentümers vom 19.10.2026); vorhandene Beschriftungen bleiben im Code.
- Die bereits installierte Alt-App und die ChatGPT-Projektanzeige sind separate Oberflächen.
  Dieser Auftrag ersetzt keine produktive Installation und ändert keine globalen Modelleinstellungen.
- Der historisch genannte Production-Tracker-Ordner liegt weiterhin nicht als eigener Quellstand vor.

Die Konsolidierungsphase ist abgeschlossen. Seit 19.10.2026 ist die Weiterentwicklung
auf ausdrücklichen Benutzerauftrag freigegeben (siehe unten).

## Offene Punkte (Stand 08.11.2026)

Sammelstelle für alles, was nicht erledigt ist. Einzelheiten stehen in den
verlinkten Plänen und im [dev-diary.md](dev-diary.md); offene Abnahmen je
Vorhaben in [ROADMAP.md](ROADMAP.md), „Umgesetzt, Abnahme offen“.

- **Eigentümerentscheidungen:**
  - P-L5: Zykluserkennung in der Automatik mit Wahl des günstigsten Zustands
    ([Analyse](Documentation/ANALYSE_2026-11-02.md), Abschnitt 6);
  - H-L1: JF-Treibstoff im Handel aus einem frischen Snapshot statt aus dem
    Hub-Scan;
  - Planner-Kosten auf Abruf in der Hub-Chancen-Ansicht: braucht eine
    Herauslösung der Planner-Endrechnung aus dem Planner-Fenster (dev-diary
    24.10.2026).
  - Produktionsübersicht aus ESI-Jobs: Soll `applyingSuggestedSales()` im
    Kern entfallen? Es diente nur „Produktion erfassen“ und hat seit P6 nur
    noch einen Test (dev-diary 04.12.2026).
  - Offene Sell-Orders den Produktionen zuordnen: Abnahme der von Claude
    festgelegten Punkte (Plan Abschnitt A und dev-diary O1–O5, 04.12.2026).
  - Dashboard-Top-5 mit denselben ME/TE-Annahmen wie die Hub-Tabelle? Heute
    rechnet das Top-5 mit ME 0/TE 0, die Tabelle mit ME 10/TE 20 (T1-Module)
    und ME 3/TE 2 (T2); im Code gesehen, nicht in der App nachgestellt
    ([Reaktionsgeschwindigkeit](Documentation/GESCHWINDIGKEIT_2026-11-13.md),
    Abschnitte 5 und 7; dort auch die Entscheide zu Optik, ESI und Schema).
- **Vorbereitete Prompts:** A6b, A7, A8; zurückgestellt A5 und G9
  ([ROADMAP.md](ROADMAP.md), „Geplant“). Seit 13.11.2026 zusätzlich O1–O9
  zur Reaktionsgeschwindigkeit von Dashboard und Hub-Chancen
  ([GESCHWINDIGKEIT_2026-11-13.md](Documentation/GESCHWINDIGKEIT_2026-11-13.md));
  alle Befunde dort sind statisch, die Messung ist O1.
- **Messungen und ungeklärte Ursachen:**
  - G10 (Home und Coalition gleichzeitig) bei normaler ESI-Lage messen; bei
    erneutem Scheitern zurück zur Reihenfolge;
  - Startdauer mit abgelaufenem Cache (79 s), Ursache nicht belegt;
  - rund 50 Fehlerantworten beim automatischen LP-Store-Abruf je Start,
    Ursache nicht belegt;
  - Messlücke: ESI-Zusammenfassung beim Startende fehlt;
  - Marktbestand: Dateigröße nach 7 Tagen Live-Betrieb, echte Schreibdauer;
  - Hub-Chancen: Größe des gespeicherten Scans und Scandauer mit der
    Rekursion der Zwischenprodukte.
- **Befunde ohne Auftrag:**
  - SEC-OPEN-07: Jitter beim Backoff fehlt;
  - Regionsnamen in den Öffentlichen Verträgen (Picker, Metadatenzeile der
    Ergebniskarten) sind nicht per Klick kopierbar (Regel „Copyable EVE
    names“ in `AGENTS.md`);
  - englische Beschriftungen in der deutschen Oberfläche: „Update“
    (Main-Hub-Chancen) und „Refresh“ (Kaufanalysen);
    `IndustryPlannerError.invalidInput` fügt englische Texte ein, die App
    erreicht diesen Fehler aber nicht;
  - Schriftgröße: Fenstertitel, Menüs, Tooltips, Spaltenköpfe nativer
    Tabellen und die Bauplansuche (`ContentUnavailableView.search`) skalieren
    nicht;
  - Kachel „Kosten pro Item“: Gebühren für Preisänderungen und
    Weitertransport sind nicht enthalten;
  - Farbschema griff in einer von drei HUD-Aufnahmen beim Start verzögert
    (`AppAppearanceApplier`), nicht untersucht;
  - der Hinweis im Vertragsspeicher nennt den „Erstimport“ auch bei späteren
    Aktualisierungen;
  - Seitenkopf der Baupläne ohne Daten steht mittig (Altbestand);
  - die nicht mehr gelesene Datei `market/hub-top-opportunities.json` bleibt
    im Datenordner liegen;
  - die isolierte Debug-App teilt Fenster- und Seitenleisten-Autosave mit der
    echten App (gleiche Bundle-ID);
  - ein einmaliger Abbruch von `EVENexusCoreTests` (DB5) ist nicht
    untersucht.
- **Sicherheitsaudit:** In
  [SECURITY_AUDIT_2026-07-30.md](Documentation/SECURITY_AUDIT_2026-07-30.md)
  stehen SEC-OPEN-01 bis -12 weiter als offen; nur -07 hat einen
  Statusvermerk. Die Liste ist nicht gepflegt: -04 ist überholt, im
  Projektstamm liegt nur noch `EVENexusSimple.xcodeproj`. Ein Abgleich der
  übrigen Punkte steht aus.

## Fehlerkorrekturen vom 02.10.2026

Auf ausdrücklichen Nutzerauftrag sind die unterbrochene Legacy-Übernahme,
doppelt angesetzte Zwischenproduktkosten und die Bewertung von Blueprint-Kopien
korrigiert. Eine zusätzlich freigegebene vollständige Wiederherstellung des
alten SwiftData-Bestands sichert beide Datenstände, prüft bekannte V1/V2/V3-Modelle
und ihre Inhalte und aktiviert erst nach bewusster Bestätigung; neuere Daten
bleiben in der Sicherung und werden nicht zusammengeführt. Fremde Nexus-Modelle
werden dadurch nicht migriert. Technische Kennungen und V3-Migrationskette bleiben
erhalten.

Der lokale Stand besteht 477 SwiftPM-Tests (ein vorgesehener Real-SDE-Skip),
das separate Kit mit 8 Fällen (ein Skip) und den nativen Debug-/Testlauf mit
431 Fällen (ein Skip). Der isolierte native Start und Prüfprozess sind erfolgreich.
Quelle und verbleibende Abnahmegrenzen:
[Vertrag und Prüfnachweis](Documentation/REVIEW_FIXES_2026-10-02.md).
Keine produktive Installation, Live-ESI- oder vollständige Eigentümerabnahme
ist damit verbunden. Die vom Nutzer ausdrücklich gewählten Modelle dieser
Aufgabe sind GPT-6.1 Sol High für die regulären Arbeiten und GPT-Astra High
für komplexe Wiederherstellungslogik und ihre unabhängige Sicherheitsprüfung;
globale Modellvorgaben werden dadurch nicht geändert.

## Übergabe an Claude und neuer Projektordner (19.10.2026)

Der Projektordner wurde aus dem iCloud-synchronisierten `~/Documents` nach
`/Users/svenstolze/Developer/EVE New Eden Nexus - Assets, Industry, Markets`
verschoben, weil iCloud Quell- und `.git`-Dateien ausgelagert hatte. Die
Entwicklung wird mit Claude fortgesetzt (Einstieg `CLAUDE.md`, bindet
`AGENTS.md` ein); Codex bleibt mit seiner Konfiguration nutzbar. Die Sperre
gegen neue Funktionen ist aufgehoben. Die Codex-Änderungen vom 02.–17.10.2026
und die Übergabe-Dokumente sind lokal als `90b4cc4` committet (dev-diary-Nachtrag
`81d258b`). Auf HEAD `81d258b` wurden sie am 19.10.2026 erneut isoliert
automatisch verifiziert: SwiftPM 485 Fälle (427 Core-, 39 App-Swift-Testing-,
19 XCTest-Fälle; ein Real-SDE-Skip), separates Kit 8 Fälle (ein Skip), nativer
unsignierter Debug-Build `BUILD SUCCEEDED` und Tests `TEST SUCCEEDED` (434
bestanden, ein Skip), `git diff --check` fehlerfrei. Logs:
`/private/tmp/eve-nexus-claude-handover-20261019/`. Kein Push; Live-ESI-/SSO-,
visuelle und Eigentümerabnahme bleiben offen.

## Eigentümerprüfung und Blueprint-Standorte (19.10.2026)

Mit dem signierten Debug-Build (Stand `8961e00`) hat der Eigentümer live geprüft:
SSO und ESI funktionieren; Dashboard, Märkte, Kosten und Blueprint-Kopien sind
visuell in Ordnung. Gefunden: BPO-/BPC-Standorte erschienen in der
Blueprint-Übersicht immer als „Unbekannter Ort“. Korrigiert: die
Übersicht löst Behälter wie Assets und Produktionsplanung über den Asset-Bestand
zum Wurzelstandort auf. Automatisch verifiziert: SwiftPM 428 Core-, 39 App-,
19 XCTest-Fälle (ein Skip), Kit 8 (ein Skip), nativ `TEST SUCCEEDED` mit 435
bestanden (ein Skip); Logs `/private/tmp/eve-nexus-claude-bplocations-20261019/`.
Der Eigentümer hat die Korrektur am 19.10.2026 mit dem signierten Build
`~/Developer/EVE New Eden Nexus Builds/2026-10-19-debug-8961e00-bplocations/`
live geprüft: Die Standorte werden korrekt angezeigt.

## Git-Stand (30.11.2026)

- `origin/main` steht seit dem Push vom 30.11.2026 auf `413fa3f`; mit ihm
  ging `2e4a12b` (Logistik mit JF-Services oder eigenem Jump Freighter),
  davor lag es auf `bbee582`. Die Commits nach `c83f726` gingen einzeln nach
  `origin/main`; Einzelheiten im [dev-diary.md](dev-diary.md).
- **CI grün mit `413fa3f`:** Lauf `46389667301` (`macos-15`, Swift 6.1.2)
  mit 1.160 Swift-Testing-Tests, den XCTest-Suiten und der
  Planer-Info-Prüfung; zwei Tests wie vorgesehen übersprungen (Real-SDE-
  Vergleich, 90-Tage-Messung).
- **CI rot von `7f27f03` bis `bbee582` (29./30.11.2026):** Jeder Lauf brach
  beim Übersetzen ab, weil Swift 6.1.2 die Literal-Summe in
  `ProductionStatisticsTests.swift:427` nicht in vertretbarer Zeit prüfen
  konnte; Tests liefen in dieser Zeit im CI nicht. Korrektur `413fa3f`
  (Summe in Schritten, nur Testcode). Einzelheiten im
  [dev-diary.md](dev-diary.md), Eintrag vom 30.11.2026.
- Am 20.11.2026 ging `origin/main` auf `c83f726`. Am
  20.11.2026 gingen die Reaktionsgeschwindigkeits-Commits `831fca1`,
  `48357ea`, `f1a8eb7`, `52688ec` und `6ff37cc` sowie die CI-Korrekturen
  `957b693`, `a8ceec5` und `c83f726` nach `origin/main`; davor lag es auf
  `b57accd` (Verkaufsbelege, mit `eeb9264` am 10.11.2026 gepusht, CI grün).
- **CI grün mit `c83f726`:** Lauf `44825859567` (`macos-15`, Swift 6.1.2)
  mit 964 Swift-Testing-Tests, den XCTest-Suiten und der
  Planer-Info-Prüfung.
- **CI rot von `6ff37cc` bis `a8ceec5`:** Lauf `44805787045` (`macos-15`, Swift 6.1.2),
  einzig `testClickToEditFieldKeepsItsHeightWhenEditingStarts`. Unter
  macOS 15 behält das native Eingabefeld der Hub-Tabelle bei jeder
  Textgröße 22 pt Höhe, die Zeile sprang dort beim Klick. Korrektur: Das
  Feld nimmt seine Höhe vom ausgeblendeten Text-Platzhalter (`957b693`,
  gepusht; im Lauf `44811985315` grün). Derselbe Lauf scheiterte an der
  Zeitmessung `testItemLinksStayCheaperThanBorderlessButtons` (Links 67 %
  der randlosen Schaltflächen, Grenze 60 %; im Lauf davor bestanden). Nach
  Wahl des Eigentümers gilt die Grenze von 60 % ab macOS 26; darunter
  müssen die Links nur günstiger sein (`a8ceec5`, gepusht). Dessen Lauf
  `44818785391` scheiterte am Fokus-Test der Klick-Felder
  (`testClickToEditFieldTakesFocusAndTabMovesToTheNeighbour`): Auf dem
  langsameren Rechner reichten feste 0,4 s Wartezeit nicht, jeder Schritt
  hinkte um einen hinterher. Der Test wartet jetzt bis zum Fokus, höchstens
  5 s (`c83f726`). Einzelheiten im
  [dev-diary.md](dev-diary.md), Einträge vom 20.11.2026.
- Am 09.11.2026 ging `origin/main` auf `76e5791`. Mit ihm
  gingen `320da12` (Dashboard DB7/DB8, Nachträge und Abnahme), `4305a4f`
  (Bestandsverlauf neben jedem Item), `0a19949` (Hammer „Im Planer bauen“)
  und `76e5791` (Planer-Absturz bei den Verkaufswegen) nach `origin/main`.
  Davor lag `origin/main` auf `427d45a`, dem Nachtrag des grünen CI-Laufs zu
  `30105c6`. Am 08.11.2026 gingen nach `origin/main`: `f63dc83` (Erstimport-Hinweis der Öffentlichen Verträge),
  `69f285f` (Planer ohne Umschalter Einzel-/Sammelproduktion), der
  Sammel-Commit `0b7fb5c` (A6, HUD D1–D8, Dashboard DB1–DB7, Market Browser
  entfernt, Item-Verlauf, Schriftgröße, Eingabefehler im Planer,
  Vertragssuche nach Preis und Region) sowie die CI-Korrekturen `abc1b10`
  (mit dem Nachtrag von ROADMAP und PROJECT_STATE), `178920d` und `30105c6`.
  Vorher lag `origin/main` auf `85749de` (A5b, 05.11.2026).
- **CI grün mit `76e5791`:** Lauf `42699039095` (`macos-15`, Swift 6.1.2)
  mit 949 Swift-Testing-Tests, 54 XCTest-Fällen und der Planer-Info-Prüfung;
  drei Tests sind wie vorgesehen übersprungen (Real-SDE-Paket,
  Real-SDE-Vergleich, 90-Tage-Messung). Grün ist sie seit `30105c6` (Lauf
  `42530746707`). Rot war sie von `c36c27e` (03.11.2026) bis `178920d`, mit drei Ursachen,
  die erst nacheinander sichtbar wurden:
  - `abc1b10`: Swift 6.1 lehnte in `PlaceholderViews.swift` die lokalen
    Funktionen als `@MainActor`-Argumente von `PlannerCalculationPipeline`
    ab; die Pipeline erhält jetzt Closure-Literale.
  - `178920d`: `AppUnavailableView` setzte auch bei „Standard“ feste
    Schriften, die nur unter macOS 27.2 dem Systemleerzustand gleichen. Nach
    Wahl des Eigentümers bleiben bei „Standard“ die Systemschriften
    unberührt.
  - `30105c6`: Unter macOS 15 ist der Leerzustand bei „Standard“ dadurch so
    hoch wie bei einer Nachbarstufe. Nach Wahl des Eigentümers verlangt der
    Wachstumstest nur noch bei den vier skalierten Stufen jeweils mehr Höhe.
  - Einzelheiten im [dev-diary.md](dev-diary.md), Einträge vom 08.11.2026.
- Letzter Sicherungs-Tag ist `stand-2026-10-19` (auch auf GitHub). Der
  Konsolidierungsbranch ist am 19.10.2026 in `main` aufgegangen; gearbeitet
  wird auf `main`.

## Hub-Chancen-Ausbau (20./21.10.2026)

Auf Auftrag des Eigentümers ist das Ablaufdiagramm „Programmstart → ESI laden →
Hub-Chancen → Produktionsplanung“ in den Schritten P0–P13 umgesetzt. Plan,
Checkliste, Prompts und Owner-Testleitfaden:
[HUB_CHANCEN_PLAN.md](Documentation/HUB_CHANCEN_PLAN.md).

- **Implementiert:**
  - zentraler, vollautomatischer Startablauf mit Ladestatus auf dem Dashboard;
  - Home- und Coalition-Hub-Chancen mit eigenen Scans, Bedarfsledgern und
    Ansichten sowie Transport Home → Coalition;
  - Vertragspreise in allen Chancenansichten;
  - Dashboard-Karte „Top-Chancen“ (am 26.10.2026 auf Eigentümerauftrag
    wieder entfernt);
  - Zielmarkt im Planner und Allianzmarkt als manuelles zehntes Szenario;
  - Kaufort-Hinweis für Mineralien und Mondmaterialien mit Multibuy je
    Kaufort.

  Bestehende Rechenregeln und die neun Marktszenarien sind unverändert. Es gibt
  keine SwiftData-Schemaänderung. Regeländerung: Die Opt-ins für Main-Hub-Scan
  und Vertragsfortsetzung entfallen
  ([Entscheidung](Documentation/Consolidation/DECISIONS.md)).
- **Automatisch geprüft (21.10.2026):**
  - `swift test`: 461 Swift-Testing-Tests in 29 Suites plus 59 Tests in 3
    Suites;
  - `xcodebuild test` unsigniert: `TEST SUCCEEDED`;
  - `EVEStaticDataKit`: 8 Tests, ein vorgesehener Real-SDE-Skip;
  - `git diff --check` fehlerfrei.

  Nachweise: [ACCEPTANCE.md](Documentation/ACCEPTANCE.md).
- **Offen:**
  - Live-Prüfung mit echten Charakteren, Structure-Märkten, DOTLAN und
    vollständigem Vertragsindex;
  - visuelle und fachliche Eigentümerabnahme.

  Der Stand ist auf Auftrag des Eigentümers als `9000f3f` auf `main`
  committet und nach `origin/main` gepusht (Fast-Forward, kein Tag).

## Bereich Handel (22.10.2026)

Auf Auftrag des Eigentümers ist nach seinem Referenzbild ein Handelsbereich in
den Schritten P0–P8 umgesetzt. Plan, Entscheidungen, Formeln, Prompts und
Abnahme-Checkliste: [HANDEL_PLAN.md](Documentation/HANDEL_PLAN.md).

- **Implementiert:**
  - SDE-Marktgruppen (Datensatz `marketGroups`, Katalogadapter 5) als Kacheln.
  - Handelsrechner mit 4-Stellen-Preisschritt, Steuern, Broker und Transport
    (Kurier, Jump Freighter).
  - Volles Orderbuch für Home-/Coalition-Strukturscans samt Ordertiefe;
    Bedarfsledger und Hub-Chancen-Ergebnisse unverändert.
  - Bereich **Handel** mit vier Routen (Main → Home, Main → Coalition, Home →
    Coalition, Coalition → Home; Station Trading am 22.10.2026 entfernt),
    Tagesbedarf, Pfeilschwellen und „Ins Logbuch“.
  - **Handelslogbuch** in eigener SQLite-Datei
    `dataRoot/trade/trade-logbook.sqlite`, Schema 3. Es enthält Einkäufe,
    Verkäufe, Erinnerung, die Wallet-Daten aller Charaktere und den
    automatischen Abgleich (FIFO, belegte Steuer, berechneter Broker,
    erkannte Orderart).

  Bestehende Rechenregeln sind unverändert. SwiftData-Schema und
  Migrationskette sind unberührt. Bewusste Regeländerungen und Annahmen stehen
  in den [Entscheidungen](Documentation/Consolidation/DECISIONS.md).
- **Automatisch geprüft (22.10.2026):**
  - `swift test`: 521 Swift-Testing-Tests in 35 Suites plus 66 Tests in 3
    Suites;
  - `xcodebuild build` und `test` unsigniert: `BUILD SUCCEEDED`,
    `TEST SUCCEEDED` (521 Swift-Testing-Tests, 8 XCTest-Fälle);
  - `EVEStaticDataKit`: 11 Tests;
  - `git diff --check` fehlerfrei.

  Nachweise: [ACCEPTANCE.md](Documentation/ACCEPTANCE.md).
- **Visuell geprüft:** in einer isolierten Debug-App mit synthetischem Katalog
  und ohne Marktpreise, ohne Nutzerdaten.
- **Offen:**
  - SDE-Neuimport mit dem echten Archiv;
  - Live-Prüfung mit echten Hub-Märkten, Strukturen, DOTLAN, Wallets und
    Orders;
  - Eigentümerabnahme.

  Der Stand ist auf Auftrag des Eigentümers als `9d8f224` auf `main`
  committet und nach `origin` gepusht.

### Nachtrag 23.10.2026: Top-20-Kachel

Auftrag und Eigentümerentscheidungen: [HANDEL_PLAN.md, Abschnitt J](Documentation/HANDEL_PLAN.md).

- **Implementiert:**
  - Spalte Gewinn/m³ in allen Kacheln.
  - Erste Kachel „Top 20“ je gewählter Marktgruppe, Rangfolge nach Gewinn/m³
    oder ROI (Diff % als Rangfolge entfernt, Abschnitt K), nur Items mit
    positivem Gewinn und positivem Wert, eigene Sortierung.
  - Rechenregeln unverändert.
- **Automatisch geprüft:**
  - `swift test`: 548 Tests in 35 Suites plus 70 Tests in 3 Suites;
  - `EVEStaticDataKit`: 11 Tests;
  - `xcodebuild test`: `TEST SUCCEEDED`, 548 Tests;
  - `git diff --check` fehlerfrei.

  Nachweise: [dev-diary.md](dev-diary.md).
- **Visuell geprüft:** isolierte Debug-App mit dem SDE-Katalog, ohne
  Marktpreise und ohne Nutzerdaten:
  - Kachel, Umschalter und Leerzustände;
  - Sortierung nach Gewinn/m³.
- **Offen:**
  - Prüfung mit echten Hub-Marktdaten, also Rangfolge, Werte und die Sortierung
    der Top-Kachel bei vorhandenen Zeilen;
  - Eigentümerabnahme.

  Der Stand ist auf Auftrag des Eigentümers als `9b4462f` auf `main`
  committet und nach `origin` gepusht.

### Nachtrag 24.10.2026: Handelsvolumen aus der ESI-Markthistorie

Auftrag und Eigentümerentscheidungen: [HANDEL_PLAN.md, Abschnitt L](Documentation/HANDEL_PLAN.md).

- **Implementiert:** gehandeltes Gesamtvolumen je Item in der Region des
  Zielhubs für 1/2/5/7/30 Tage (Spalte „Gehandelt N T“, Tooltip mit allen
  Zeiträumen), Ø gehandelt/Tag (Details) und Gewinn/Tag als Obergrenze.
  Alle drei sind sortierbar. Abruf je Item über
  `/markets/{region_id}/history/` mit höchstens vier parallelen Anfragen; der
  ESI-Antwortcache gilt bis `Expires`. Keine Trennung nach Kauf- und
  Verkaufsseite. Top-20-Rangfolge, Bedarfsspalten und Rechenregeln sind
  unverändert. Kein neues Schema, keine Migration.
- **Automatisch geprüft (24.10.2026):** `swift test` (586 Tests in 40 Suites
  plus 70 in 3 Suites), `xcodebuild … test` unsigniert (`TEST SUCCEEDED`),
  `EVEStaticDataKit` (12 Tests), `git diff --check`.
- **Nicht geprüft:** GUI-Sichtprüfung (die isolierte Debug-Instanz öffnete aus
  der Agentenumgebung kein Fenster), Live-Abruf gegen ESI und damit die
  Ankerregel mit echtem `Last-Modified`.
- **Offen:** Live-Abnahme (opt-in) und Eigentümerabnahme. Committet als
  `8a366e7`, nicht gepusht.
- **Region aller Handelsorte (24.10.2026):** Spielerstrukturen speichern bei
  der Auswahl jetzt die Region (über das Sonnensystem). Bereits gespeicherte
  Orte ohne Region werden beim Start nachgetragen und zurückgeschrieben.
  Automatisch geprüft (587 + 70 Tests, Xcode `TEST SUCCEEDED`), in der App
  noch nicht bestätigt. Committet als `20beb2f`, nicht gepusht.
- **Volumen am Zielhub (24.10.2026, [Abschnitt M](Documentation/HANDEL_PLAN.md)):**
  neue Spalte „Zielhub N T“ aus dem Bedarfsledger des Zielhubs (Summe der
  erfassten Tage, Abdeckung sichtbar); Regionswerte heißen „Region N T“,
  „Gewinn/Tag (Region)“, „Ø Region/Tag“. Automatisch geprüft (591 + 70
  Tests, Xcode `TEST SUCCEEDED`), in der App noch nicht bestätigt. Auf
  Auftrag lokal auf `main` committet, nicht gepusht.
- **Einziger Markt der Region (24.10.2026, [Abschnitt N](Documentation/HANDEL_PLAN.md)):**
  Schalter je Handelsort in den Markteinstellungen; am Zielhub gesetzt, zeigt
  „Zielhub N T (Region)“ die Regionshistorie. Automatisch geprüft (593 + 70
  Tests, Xcode `TEST SUCCEEDED`), in der App noch nicht bestätigt. Auf
  Auftrag lokal auf `main` committet, nicht gepusht.

## Laufzeitoptimierung (23.10.2026)

Auf Auftrag des Eigentümers sind Berechnungs- und Abrufabläufe auf
Geschwindigkeit geprüft. Details und Befunde: [dev-diary.md](dev-diary.md).

- **Implementiert:** `RuntimeState` mit Swift Observation (Ansichten zeichnen
  nur bei gelesenen Werten neu), LP-Store-Typmenge einmal je Katalog,
  gecachte Markt-Kontextkennung und Vermögensverlauf, einmalige
  Zeilenprojektion vor dem Sortieren der Hub-Chancen, begrenzt parallele
  ESI-Seiten und private Vertragsitems in fester Reihenfolge, kein
  unnötiges Dekodieren alter Snapshots nach dem Charakterabgleich.
  Rechenregeln, Schema und Migrationskette unverändert.
- **Automatisch geprüft (23.10.2026):** `swift test` 525 + 70 Tests,
  `EVEStaticDataKit` 11 Tests, `xcodebuild test` `TEST SUCCEEDED` (525),
  `git diff --check` fehlerfrei.
- **Offen:** Messung in der laufenden App mit echten Daten, Live-ESI-Laufzeit,
  Eigentümerabnahme.

## ESI-Regelprüfung (23.10.2026)

Abgleich mit CCPs aktueller ESI-Dokumentation und OpenAPI-Spezifikation;
Befund, Quellen und Nachweise im [dev-diary.md](dev-diary.md).

- **Implementiert:** globale Durchsetzung von Fehlerlimit, 420/429 und
  Token-Budgets in der ESI-Warteschlange; gleicher `Last-Modified`-Stand über
  alle Seiten mit einmaligem Neulesen; Warten auf eine unmittelbar
  bevorstehende Aktualisierung; gezielte Cache-Freigabe nach Hub-Scans.
- **Automatisch geprüft (23.10.2026):** `swift test` 535 + 70,
  `EVEStaticDataKit` 11, `xcodebuild test` `TEST SUCCEEDED`.
- **Offen:** Live-ESI-Prüfung, Jitter beim Backoff (SEC-OPEN-07),
  Eigentümerabnahme.

## Statische Daten lokal (23.10.2026)

Eigentümerfrage nach vorab gespeicherten statischen EVE-Daten. Das SDE lag
bereits als SQLite-Katalog vor; geschlossen wurden die verbleibenden Lücken.
Details: [dev-diary.md](dev-diary.md), Entscheidung zur Volumenquelle:
[DECISIONS.md](Documentation/Consolidation/DECISIONS.md).

- **Implementiert:**
  - Verpacktes Volumen kommt zuerst aus dem SDE, ESI nur für Lücken; beim
    Main-Hub-Scan fallen damit 4.765 Einzelabrufe weg.
  - Vollständige Blueprint-Definitionen werden mit drei Abfragen geladen und
    für die Laufzeit gehalten.
  - Katalogadapter 6 bringt Facility-Dogma in der Tabelle `type_dogma` und
    zwei Blueprint-Indizes.
- **Automatisch geprüft (23.10.2026):**
  - `swift test` 548 + 70, `EVEStaticDataKit` 12, `xcodebuild test`
    `TEST SUCCEEDED`;
  - Opt-in gegen das reale SDE-Paket des Builds 3632936 bestanden.
  - Isoliert nur der committete Stand (`02b61a2`, ohne uncommittete
    Änderungen paralleler Sitzungen): `swift test` 535 + 66,
    `EVEStaticDataKit` 12, `xcodebuild test` `TEST SUCCEEDED`.
- **Erledigt (23.10.2026):**
  - Commit `3100021`;
  - „SDE → Neuimport des aktuellen Katalogs“ um 09:12–09:13 Uhr: aktiv ist
    `catalog-v6` mit 491 Dogma-Typen und beiden Indizes;
  - Neustart der Debug-App um 10:17 Uhr;
  - Messung in der laufenden App (siehe „Dauerhafter ESI-Antwortcache“).
- **Vom Eigentümer abgenommen (23.10.2026).**

## Messprotokoll und CCP-Regelprüfung (23.10.2026)

Zeiten, Zähler und passive Prüfung der CCP-Vorgaben für ESI im
Systemprotokoll. Details und Benchmarkwerte: [dev-diary.md](dev-diary.md),
Lesart: [PRODUCT.md](PRODUCT.md), Abschnitt „Laufzeit und Hintergrundarbeit“.

- **Implementiert:**
  - `PerformanceLog` mit Startmeilensteinen, Profil-Referenzdaten,
    SDE-Ladezeiten und allen Main-Hub-Scan-Phasen;
  - `MeasuringESITransport`: ESI-Last je Routenfamilie und Zähler für
    fehlende Header, frühe Abrufe vor `Expires`, 420/429 und Mindestbudgets.
- **Automatisch geprüft (23.10.2026):**
  - `swift test` 555 + 70, `EVEStaticDataKit` 12, `xcodebuild test`
    `TEST SUCCEEDED` (555);
  - Offline-Benchmark auf SDE 3632936:
    - Dogma 529 → 58 ms;
    - Fertigungsdefinitionen 655 → 53 ms;
    - ESI-Volumenabrufe je Scan 4.765 → 0.
- **Live geprüft und vom Eigentümer abgenommen (23.10.2026):** siehe
  „Dauerhafter ESI-Antwortcache“.

## Dauerhafter ESI-Antwortcache (23.10.2026)

ESI-Antworten überstehen App-Neustarts, damit nichts vor `Expires` erneut
abgerufen wird. Entscheidungen: [DECISIONS.md](Documentation/Consolidation/DECISIONS.md),
Verhalten: [PRODUCT.md](PRODUCT.md), Nachweise: [dev-diary.md](dev-diary.md).

- **Implementiert:**
  - `ESIResponseDiskCache` als zweite Stufe hinter dem Speicher-Cache;
  - öffentliche und private Antworten, ohne Massenabrufe;
  - 512 MB, nicht in der Datensicherung.
- **Automatisch geprüft (23.10.2026):** `swift test` 564 + 70,
  `EVEStaticDataKit` 12, `xcodebuild test` `TEST SUCCEEDED` (564).
- **Live geprüft (23.10.2026, echte Daten):**
  - Start 26,9 s mit leerem, 18,2 s mit gefülltem Cache (780 Antworten von
    der Platte);
  - Main-Hub-Scan 24,5 s, Volumen ohne ESI-Abruf;
  - keine 420/429, Header vollständig.
  - Details im [dev-diary.md](dev-diary.md).
- **Vom Eigentümer abgenommen (23.10.2026)** anhand der Abnahmeliste
  (Industrieprofile, Hub-Chancen, Planner-Volumen, Charakterdaten,
  Geschwindigkeit).
- **Offen (Folgeaufträge):**
  - Befund: 51 wiederholte 403/404 bei Strukturen je Start. Behoben am
    23.10.2026: 403/404 werden je Charakter 24 Stunden gemerkt; automatisch
    geprüft mit `swift test` 570 + 70 und `xcodebuild test`. Live bestätigt
    am 23.10.2026: `4xx=0` beim Folgestart, niedrigstes Fehlerbudget 89 von
    100. Offen ist die Abnahme.
  - Befund: frühe Strukturmarkt- und Strukturdetail-Abrufe. Aufgeklärt:
    dieselbe URL für verschiedene Charaktere mit eigenem Cache-Eintrag.
    Umgesetzt am 24.10.2026: Strukturdetails und -bücher gelten für alle
    Charaktere; „early“ zählt je Charakter. Automatisch geprüft (577 + 70),
    live offen;
  - Startdauer mit abgelaufenem Cache (79 s) untersucht. Die Ursache ist nicht
    belegt; vorgeschlagen sind weitere Messpunkte (siehe dev-diary);
  - Behoben am 23.10.2026: gleichzeitige Token-Erneuerung desselben
    Charakters (Meldung „Autorisierung fehlt“ bei Donna Aumer). Automatisch
    geprüft (572 + 70, `xcodebuild test`). Live bestätigt am 23.10.2026:
    Nach einem Neubau wurden alle 15 Charaktere ohne Meldung synchronisiert;
  - Messlücke: ESI-Zusammenfassung beim Startende fehlt.

## Nachträge zu Handel, Hub-Chancen und Planner (24.–30.10.2026)

Einzelheiten und Prüfungen je Eintrag: [dev-diary.md](dev-diary.md)
(Einträge vom 24. bis 30.10.2026 am Dateianfang).

- **Implementiert:**
  - Hub-Chancen: Zwischenprodukte als Eigenbau, Kosten-Erklärung und
    Multibuy-Einkaufsliste; ruhiges Laden, Favoriten oben, „Zum Planner
    hinzufügen“.
  - Handel: Gewinnpotenzial je Zeitraum für Zielhub und Region; Routen
    Home → Main und Coalition → Main; Transportart je Etappe, auch in Planer,
    Hub-Chancen und Reaktionen; gekoppelte Pfeilschwellen; Kachelbreite nach
    Fensterbreite; Item-Suche über alle Marktgruppen; Handelslogbuch mit
    Verwendung Produktion und Verbrauch.
  - Planner: Kachel „Kosten pro Item“ mit Mindestverkaufspreis inklusive
    Gebühren; Auftragsaufteilung je Stufe abschaltbar, Slots nur aus
    Charakteren; Bauauftragsliste ohne zersplitterte Endproduktaufträge;
    gekaufte BPO ohne Umlage über den BPC-Vertragspreis.
  - Allgemein: Zahleneingaben mit Tausenderpunkten; Hub-Scans warten auf die
    ESI-Cachezeit; Dashboard mit geringerem Ressourcenverbrauch, Karte
    „Top-Chancen“ entfernt; CI-Korrekturen für Swift 6.1 (nach den
    Korrekturen vom 24. und 30.10.2026 war die CI bis 02.11.2026 grün).
- **Automatisch geprüft:** je Eintrag `swift test` und natives
  `xcodebuild test`, bei Katalogänderungen auch `EVEStaticDataKit`.
- **Offen:** Sichtprüfung in der App und Eigentümerabnahme; Punkte ohne
  Auftrag unter „Offene Punkte“.
- Commits vom 24. bis 30.10.2026 bis einschließlich `aaec2e5`, gepusht.

## Lagerverkauf-Abgleich (25./26.10.2026)

Plan und Owner-Leitfaden: [LAGERVERKAUF_PLAN.md](Documentation/LAGERVERKAUF_PLAN.md).

- **Implementiert:** Abgleich je Hub mit eingefügten Items (englische und
  deutsche Namen, Katalogadapter 7), Neuproduktionskosten aus der
  Hub-Chancen-Rechnung, Mindestpreise für Sell-Order und Direktverkauf,
  Empfehlung. Nachträge am 26.10.2026: Einfügen aus der Asset-Liste,
  Tabellenbreite, Detailschalter, nur aktuelle Fehler.
- **Automatisch geprüft:** `swift test`, `xcodebuild test` unsigniert
  `TEST SUCCEEDED`.
- **Offen:** einmaliger „Neuimport des aktuellen Katalogs“ für die deutschen
  Namen; Sichtprüfung; Live- und Eigentümerabnahme nach Abschnitt E des Plans.
- Commit `a229503`, Nachträge in `1b23ba5`, gepusht.

## Marktbestand (29./30.10.2026)

Plan und Owner-Leitfaden: [MARKTBESTAND_PLAN.md](Documentation/MARKTBESTAND_PLAN.md),
Nachweise: [ACCEPTANCE.md](Documentation/ACCEPTANCE.md).

- **Implementiert (P1–P8):** Bestandshistorie je Item für Main, Home und
  Coalition Hub aus den Hub-Scans; feste Termine 06:00/13:00, kein Hub-Scan
  vor ESI-`Expires`; Hintergrundbetrieb mit Menüleiste und Login-Start; eigene
  SQLite-Datei (7 Tage Einzelpunkte, 90 Tage Tageswerte); Handel-Spalten,
  Item-Graph und Ansicht „Marktbestand“.
- **Automatisch geprüft:** zuletzt in P7 `swift test` 656 + 81,
  `xcodebuild test` `TEST SUCCEEDED`.
- **Offen (Live und Eigentümer):** erster gespeicherter Punkt und echte
  Schreibdauer; ESI-Sperre; Login-Start, Fenster schließen, Ruhezustand;
  Strukturmärkte ohne Zugang; Handel-Spalten, Graph und Ansicht mit echten
  Daten; Dateigröße nach 7 Tagen.
- Commits `1b23ba5` und `4d742d0` (Y-Achse), gepusht.

## Planer-Ausbau (30.10.–01.11.2026)

Einzelheiten: [dev-diary.md](dev-diary.md), Abnahmepunkte:
[ACCEPTANCE.md](Documentation/ACCEPTANCE.md), Entscheidungen:
[DECISIONS.md](Documentation/Consolidation/DECISIONS.md).

- **Implementiert:**
  - Manuelle Lager und CSV-Import entfernt; die Planner-Handeingabe
    „Manueller Lagerbestand“ bleibt.
  - Reaktionen und Planer-Empfehlung mit der günstigsten Kette bis zu den
    Ursprungsmaterialien (Regeländerung auf Auftrag).
  - Prompts 1–4: feste Blueprint-Quelle, mehrere Einkaufsorte, Automatik,
    Oberfläche; Start nur über „Berechnen“.
  - Gekaufte Reaktionsformeln aus der günstigsten NPC-Order der Region;
    eigene Formel am Produktionsort oder Main Hub ohne Kosten.
  - Lagerbewertung mit Referenzlauf ohne Lager; Kosten, Zielmarkt und
    Verkauf je Produkt; Info-Panel „So rechnet der Planer“.
  - Schrittplaner mit acht Schritten, Prüfung „Rentabel?“ und
    Materialprüfung; manueller Bestand ersetzt das Lager im ganzen Ablauf;
    „Berechnung gestoppt“ mit Zeile und Namen; rund 90 übersetzte Warnungen;
    Multibuy-Gesamtliste je Hub.
  - Jobdauer mit Skills und Implantaten; Charaktere und Implantate je
    Standort und Tätigkeit; Planer zurücksetzen; Vergleichsmärkte als
    Einkaufsorte.
- **Automatisch geprüft:** zuletzt `swift test` 767 + 94, `EVEStaticDataKit`
  13, `xcodebuild test` `TEST SUCCEEDED` (767), `check_planner_guide.py
  --self-test`.
- **Live geprüft:** Der Ark-Plan zeigt nach „Berechnen“ wieder Gewinne
  (Eigentümerrückmeldung 31.10.2026). Jobkosten gegen Screenshots des
  EVE-Jobfensters für Ark, Nomad und Rhea: Abweichung je 0,0343 %. Ein Test
  rechnet die Jobdauer der Ark aus dem Jobfenster auf die Sekunde nach.
- **Offen:** Eigentümerabnahme mit echten Plänen (Ark, Nomad, Rhea);
  Sichtprüfung der Einstellungen zu Charakteren und Implantaten; Jobdauer von
  Kopieren, Forschung, Invention und Reaktionen gegen das Jobfenster.
- Commits `40c145f` bis `f1d6c6c`, gepusht.

## App-Analyse und Geschwindigkeit A1–A6 (02.–05.11.2026)

Bericht, Messwerte und Prompt-Reihe: [ANALYSE_2026-11-02.md](Documentation/ANALYSE_2026-11-02.md).

- **Implementiert:**
  - A1: Messpunkte und Golden-Master für den Planer;
  - A2: DOTLAN-Cache, Cache-Kürzung je Klick, Vergleichsmärkte parallel,
    Logbuch-Abgleich im Hintergrund;
  - A3: Planer-Pipeline im Core mit Datensitzung je Klick;
  - A4: Zeilen-Cache im Handel;
  - A5b: höchstens zwölf gleichzeitige ESI-Anfragen, automatische weiter
    höchstens zwei;
  - A6: Home- und Coalition-Analyse gleichzeitig (G10); 5xx und
    Transportfehler im Messprotokoll.

  Rechenregeln unverändert, Golden-Master byte-identisch. Zurückgestellt:
  A5 (G5, G11) und G9.
- **Automatisch geprüft:** zuletzt (A6) `swift test` 785 + 104,
  `EVEStaticDataKit` 13, `xcodebuild test` `TEST SUCCEEDED` (785).
- **Live gemessen (Eigentümer, Xcode-Debug, derselbe Plan):** Planer-Klick
  nach Neustart 30,8 s (A2) → 12,8 s (A3); mit zwölf parallelen Anfragen
  erster Klick 11,4 s statt 19,7 s am Vortag (A5b). Handel:
  Hauptthread-Anteil der Zeilenberechnung 21 % (A1) → 0,09 % (A4). Die
  A6-Messung war wegen gestörtem ESI nicht aussagekräftig.
- **Offen:** Sichtprüfung von A4; Messung von A6 bei normaler ESI-Lage;
  A6b–A8; Eigentümerabnahme.
- Commits `1195e18` bis `85749de` gepusht; A6 im Sammel-Commit `0b7fb5c`,
  gepusht am 08.11.2026. Die CI scheiterte ab `c36c27e` an der Übersetzung
  und ist seit `30105c6` wieder grün (siehe „Git-Stand“).

## Oberflächenstil „New Eden HUD“ D1–D8 (07.11.2026)

Plan und Abnahme-Checkliste: [DESIGN_HUD_2026-11-07.md](Documentation/DESIGN_HUD_2026-11-07.md).

- **Implementiert:** Umschalter „Klassisch“ / „New Eden HUD“ (Standard
  „Klassisch“), gemeinsame Bausteine in `InterfaceStyleComponents.swift`,
  Seitenleiste in Gruppen, Rastergrund, Bereichszeile, HUD-Fassung aller
  Bereiche. Das Farbschema läuft über `NSApp.appearance`; damit ist ein
  älterer Fehler behoben, bei dem die App bis zum Neustart dunkel blieb.
- **Automatisch geprüft:** zuletzt (D8) `swift test` 785 + 104 und 38
  XCTest-Fälle, `EVEStaticDataKit` 13, `xcodebuild build` und `test` grün.
- **Sichtgeprüft:** isolierte Debug-App ohne Nutzerdaten, 18 Ansichten und
  6 Einstellungsseiten je Stil; „Klassisch“ per Pixelvergleich unverändert.
- **Offen:** Eigentümerabnahme mit echten Daten nach Abschnitt 7 des Plans;
  Menüleisten-Ansicht und Hinweisfenster im App-Farbschema nicht in der App
  geprüft.
- Im Sammel-Commit `0b7fb5c`, gepusht am 08.11.2026.

## Einzelkorrekturen (07./08.11.2026)

- **Implementiert:**
  - Market Browser vollständig entfernt (Ansicht, Service, Modelle, nur dort
    genutzte Texte und Tests).
  - Öffentliche Verträge: Der Erstimport-Hinweis bläht das Fenster nicht mehr
    auf; Sortierung nach Preis und Filter nach Region.
  - Item-Verlauf: engere Werteachse und Mouse-over je Hub.
  - Die Schriftgröße wirkt in der ganzen App (`AppFont`).
  - Planer: Umschalter Einzel-/Sammelproduktion entfernt; Eingabefehler in
    Schritt 2 übersetzt.
- **Automatisch geprüft:** je Eintrag `swift test` und `xcodebuild test`
  grün, zuletzt 785 + 148 Tests und 49 XCTest-Fälle.
- **Offen:** Sichtprüfung mit echten Daten (Vertragshinweis, Mouse-over,
  Schriftgrößen in Ansichten mit Daten, Berechnung mit mehreren Produkten)
  und Eigentümerabnahme. CI-Befund vom 08.11.2026: Leerzustände
  (`AppUnavailableView`) sahen bei „Standard“ unter macOS 14 und 15 anders
  aus als der Systemleerzustand; mit `178920d` korrigiert. Unter macOS 15
  sind seitdem zwei Schriftstufen im Leerzustand gleich hoch; das ist nach
  Wahl des Eigentümers zulässig (siehe „Git-Stand“).
- Commits `f63dc83`, `69f285f` und `0b7fb5c`, gepusht am 08.11.2026.

## Planer-Absturz bei den Verkaufswegen (09.11.2026)

- **Implementiert:** Der Debug-Build stürzte mit einem Stapelüberlauf des
  Hauptthreads ab, wenn in Schritt 4 eines Plans mit einem Produkt „Alle
  Verkaufswege im Detail“ aufgeklappt wurde. Schrittinhalt, historischer
  Plan, Szenarioübersicht und jede Szenariokarte werden jetzt über
  `DeferredViewBody` in eigenen Body-Durchläufen gebaut. Darstellung und
  Rechenregeln sind unverändert.
- **Automatisch geprüft:** Absturz ohne Korrektur in einem temporären Test
  mit demselben Stack reproduziert, mit Korrektur bestanden; neu
  `PlannerViewStackBudgetTests`; `swift test` (158 + 791 Tests, 54
  XCTest-Fälle), `EVEStaticDataKit` und natives `xcodebuild build`/`test`
  grün.
- **Offen:** Prüfung im Xcode-Debug mit echten Daten und Eigentümerabnahme;
  Release-Build nicht untersucht.
- Commit `76e5791`, am 09.11.2026 auf Auftrag gepusht; CI-Lauf
  `42699039095` grün.

## Dashboard nach Board DB1–DB8 (07./08.11.2026)

Plan und Abnahme-Checkliste: [DASHBOARD_BOARD_2026-11-07.md](Documentation/DASHBOARD_BOARD_2026-11-07.md).

- **Implementiert:**
  - DB1–DB5: Grundgerüst, Main-Hub-Chancen · Top 5, Nettowert-Zeitraum und
    Veränderung, Kennzahlenreihe, Seitenkopf mit ESI-Status und „Alles
    aktualisieren“;
  - DB6: Durchsicht und Abnahme-Checkliste;
  - DB7: Nacharbeiten B1–B10 (Sprache der Popover und Formate, Kennungen,
    Leerzustände, Begriffe);
  - DB8: deutscher Kacheltitel „Wissenschafts-Slots“.
- **Automatisch geprüft:** zuletzt (DB8) `swift test` 785 + 148 und 49
  XCTest-Fälle, `EVEStaticDataKit` 13, `xcodebuild build` und `test`
  (785) grün.
- **Sichtgeprüft:** isolierte Debug-App mit synthetischen Testdaten, beide
  Stile und Sprachen, breit und schmal.
- **Vom Eigentümer abgenommen (08.11.2026):** insgesamt als „i. O.“ erklärt,
  ohne Einzelmarkierungen in Abschnitt 7. Für die nur mit echten Daten
  prüfbaren Punkte (7.2, E1–E13) liegen keine Ergebnisse je Punkt vor;
  Kopieren per Klick ist nicht einzeln belegt, die Laufzeit mit echten Daten
  nicht gemessen.
- DB1–DB7 im Sammel-Commit `0b7fb5c`, gepusht am 08.11.2026; DB8, die
  DB7-Nachträge und der Abnahmevermerk sind beim Schreiben dieses Stands
  uncommittet.

## Verkaufsbelege mit Erkennung (10.11.2026)

Implementiert und automatisch geprüft, Live- und Eigentümerabnahme offen; am
10.11.2026 auf Auftrag committet, nicht gepusht: Verkäufe aus den gespeicherten Wallet-Daten aller Charaktere werden
erkannt und mit einem Klick einer Produktion zugeordnet; Zuordnungen sind
rücknehmbar. Handelslogbuch-Schema 4 (additiv). Verhalten in
[PRODUCT.md](PRODUCT.md), Nachweise im [dev-diary.md](dev-diary.md).

## Doktrin-Bedarf (25./26.11.2026)

Plan und Eigentümerentscheide: [DOKTRIN_BEDARF_PLAN.md](Documentation/DOKTRIN_BEDARF_PLAN.md).

- **Implementiert:** Seite „Doktrin-Bedarf“ unter Marktbestand. Import der
  Doktrin- und Schiffsseiten aus dem Brave-Wiki per Login in einem eigenen
  WebKit-Speicher, Soll je Doktrin, Bedarf, Bestand, Verkäufe je Tag
  (Region und Hub), Reichweite, Fehlmenge und Schnellkalkulation Bauen oder
  Import vom Main Hub.
- **Automatisch geprüft:** `swift test` (827 Core-, 170 App-Tests, XCTest-
  Suiten) und `xcodebuild test` unsigniert `TEST SUCCEEDED`; Abschnittsanker
  gegen 732 gerenderte Wiki-Überschriften abgeglichen.
- **Sichtgeprüft:** isolierte Debug-App ohne Hubs: Seite, Hinweise und
  Login-Fenster mit der Wiki-Anmeldeseite.
- **Live geprüft (26.11.2026):** Anmeldung des Eigentümers im Fenster der App
  und Import mit echter Sitzung: 35 Doktrinen, 225 Fits, 34 Hinweise, alle
  Item-Namen aufgelöst. Die Wiki-Sitzung endet mit der App (nur
  Sitzungs-Cookies); neu anmelden kostet einen Klick. Ein Import läuft beim
  Seitenwechsel weiter (in der App geprüft).
- **Offen:** Tabelle mit Markt- und Bestandsdaten eines echten Home Hubs,
  Eigentümerabnahme.

## Doktrin-Bedarf mit Allumis (26.11.2026)

Vertrag: [DOKTRIN_BEDARF_PLAN.md](Documentation/DOKTRIN_BEDARF_PLAN.md), Abschnitt G.

- **Implementiert:** Allumis („Brave Doctrine Market Management“) als zweite
  Quelle mit eigenem Login und WebKit-Speicher: Soll des Supply Officers je
  Fit, Zuordnung zu den Wiki-Fits, Gruppe „Nur bei Allumis“, Allumis-Spalte
  mit Übernehmen-Knopf in der Doktrin-Liste, Spalte und Filter „Doktrinen“,
  neue Spalten Soll Allumis, Verkauft/Tag Allumis, Verluste 10 Tage und
  Home ÷ Main.
- **Automatisch geprüft:** `swift test` (840 Core-, 170 App-Tests, 61
  XCTest-Fälle), EVEStaticDataKit (13 Tests) und `xcodebuild test` unsigniert
  `TEST SUCCEEDED`.
- **Erkundet:** Allumis-Antwort mit Anmeldung des Eigentümers im eingebauten
  Browser, nur lesend (232 Fits; 205 inhaltsgleich mit Wiki-Fits).
- **Sichtgeprüft:** isolierte Debug-App mit Wiki-Bibliothek, ohne
  Allumis-Import: Bereich „Allumis“, Filter „Doktrin“, Spalte „Doktrinen“ und
  neue Spaltentitel.
- **Korrigiert (26.11.2026):** Allumis-Login blieb weiß, weil Allumis Pfade
  ohne Schrägstrich auf `http` umleitet; Login-Adresse mit `/`, `http`-Umleitungen
  werden im Fenster zu `https`, Sitzungs-Chip zeigt „aktiv“ nur nach
  bestätigter Anmeldung. Tests grün; in der isolierten Debug-App lädt das
  Fenster sofort die EVE-SSO-Anmeldung.
- **Live geprüft (Eigentümer, 26.11.2026):** Allumis-Login und Import laufen.
- **Geschwindigkeit (26.11.2026):** Alle 759 Tabellenzeilen waren gleichzeitig
  aufgebaut (Seite träge, Login-Fenster 1,7 s). Die Zeilen haben jetzt einen
  eigenen Scrollbereich, aufgebaut werden nur die sichtbaren (16.300 → 1.938
  Bedienungshilfen-Elemente in der isolierten Debug-App).
- **Seitenstart (26.11.2026):** Fortschritt der Regionshistorie, Doktrin-Liste
  und Tabellenzeilen lösen keinen Neuaufbau der ganzen Seite mehr aus; in der
  Messung beim Eigentümer sank der Anteil der Seite am Hauptthread von rund
  10.800 auf rund 370 Proben. Restlast beim App-Start liegt beim Dashboard.
- **Offen:** Eindruck des Eigentümers, Eigentümerabnahme.

## Doktrin-Bedarf: Soll allein aus Allumis (27.11.2026)

Vertrag: [DOKTRIN_BEDARF_PLAN.md](Documentation/DOKTRIN_BEDARF_PLAN.md), Abschnitt H.

- **Eigentümerentscheide (27.11.2026):** Soll nur aus Allumis (eigenes Soll je
  Doktrin und Übernehmen-Pfeil entfallen), Ist = alle Sell-Orders am Home Hub,
  Item in mehreren Fits = Summe, Spalten „Soll · Ist · Fehlmenge“ mit
  Standardsortierung Fehlmenge absteigend.
- **Implementiert:** Soll je Item = Σ Allumis-Fit-Soll × Menge (Allumis-Inhalt,
  jedes Fit einmal), Fehlmenge = Soll − Ist; ohne Allumis-Import Soll und
  Fehlmenge unbekannt mit Hinweis; Doktrin-Liste mit Spalte „Soll je Fit“;
  Tooltip „Doktrinen“ mit Anteil je Doktrin. Gespeicherte Sollwerte je Doktrin
  bleiben unangetastet, werden aber nicht mehr gelesen.
- **Automatisch geprüft:** `swift test` (841 Core-, 170 App-Tests),
  EVEStaticDataKit (13 Tests), `xcodebuild test` (Debug, arm64, unsigniert)
  `TEST SUCCEEDED`.
- **Doktrin-Liste (27.11.2026):** mehrere Spalten nebeneinander (höchstens
  vier, je nach Breite), Zeilen zweizeilig; automatisch geprüft und in einer
  abgeschotteten Prüf-Kopie mit künstlichen Sollwerten sichtgeprüft.
- **Statistik (27.11.2026):** Panel unter der Doktrin-Liste mit den Top 10
  „am häufigsten verwendet“ (meiste Fits, Gleichstand nach Soll) und „größte
  Gewinnmöglichkeiten“ (Gewinn/Stück × Fehlmenge), immer über alle Items;
  seit 28.11.2026 in der ersten Liste auch Ist und Differenz (Ist − Soll,
  rot zu wenig, grün genug); implementiert und automatisch geprüft (Vertrag
  Abschnitt I).
- **Offen:** Sichtprüfung mit den Allumis- und Marktdaten des Eigentümers,
  Eigentümerabnahme der von Claude festgelegten Punkte (Abschnitte H und I).

## Produktionsstatistik (28.11.2026)

Beschreibung: [PRODUCT.md](PRODUCT.md), Abschnitt „Produktionsstatistik“;
Entscheide: [DECISIONS.md](Documentation/Consolidation/DECISIONS.md).

- **Eigentümerentscheide (28.11.2026):** nur ESI-Charakterjobs, keine
  Planerdaten und keine Corporation-Jobs; es zählen nur ausgelieferte Jobs;
  Mengen je Kategorie (Fertigung/Reaktion Runs × SDE-Ausbringung, Erfindung
  erfolgreiche Runs, Kopieren Kopien, Forschung ohne Items); eigener Bereich
  „Produktionsstatistik“ in der Gruppe Industrie; Filter Charakter und
  Zeitraum, Spalten „Jobs“ und „Zuletzt“; Startsortierung Kategorie, dann
  Item; beim Trennen eines Charakters bleibt seine Statistik erhalten.
- **Implementiert:** eigene Datei `industry/industry-job-history.sqlite`
  (`IndustryJobHistoryStore`, Schema 1), Erfassung bei jedem Charakter-Sync
  und beim Verbinden, einmalige Übernahme der gespeicherten Job-Snapshots,
  reine Statistik `ProductionStatistics` mit Sortierung, Ansicht
  `ProductionStatisticsView`.
- **Automatisch geprüft:** `swift test` (871 Core-, 184 App-Tests, 61
  XCTest-Fälle), EVEStaticDataKit (13 Tests), `xcodebuild test` (Debug,
  arm64, unsigniert) `TEST SUCCEEDED`. Sichtprüfung offscreen mit künstlichen
  Jobs und dem öffentlichen SDE-Katalog.
- **Ergänzung Wert und Kategorienfilter (28.11.2026):** Spalte „Wert (ca.)“
  nur für Fertigung und Reaktion (produzierte Items × höchster Buy-Preis am
  Main Hub, ohne Buy-Order ESI-Durchschnittspreis mit „*“), Gesamtwert in der
  Statuszeile, Kategorienfilter als Mehrfachauswahl; implementiert und
  automatisch geprüft (`swift test` 876 Core-, 184 App-Tests, 61
  XCTest-Fälle; `xcodebuild test` `TEST SUCCEEDED`), offscreen mit festen
  Preisen sichtgeprüft. Gewinn aus Kauf-/Verkaufshistorie: später, eigener
  Schritt.
- **Ergänzung Jobkosten und Rohertrag (28.11.2026):** ESI-Jobkosten (`cost`)
  für alle Kategorien; für Fertigung und Reaktion Materialwert und Rohertrag
  (ca.) zum Produktionszeitpunkt aus ESI-Tagesdurchschnitten der
  Main-Hub-Region, ME aus dem Blueprint-Snapshot oder der Vorgabe, ohne
  Struktur-Boni, je Job einmal eingefroren (Speicherschema 2). Implementiert
  und automatisch geprüft (`swift test` 887 Core-, 184 App-Tests, 61
  XCTest-Fälle; EVEStaticDataKit 13; `xcodebuild test` `TEST SUCCEEDED`),
  offscreen mit Test-Transport sichtgeprüft. Ein realisierter Gewinn aus
  Wallet-Käufen und -Verkäufen ist nicht beauftragt.
- **Ergänzung BPC-Kosten (28.11.2026):** Fertigungsjobs mit Kopie (laut
  Blueprint-Snapshot oder dort nicht mehr vorhanden) tragen BPC-Kosten =
  Ø Vertragspreis je Run der öffentlichen Einzelkopie-Angebote × Job-Runs,
  ohne Angebot 0 ISK mit Warnung; wartet, bis der Vertragsindex vollständig
  und aktuell ist; je Job eingefroren (Speicherschema 3), geht in den
  Rohertrag ein. Implementiert und automatisch geprüft (`swift test` 892
  Core-, 184 App-Tests, 61 XCTest-Fälle; EVEStaticDataKit 13; `xcodebuild
  test` `TEST SUCCEEDED`); offscreen nur ohne Vertragsindex sichtgeprüft.
- **Ergänzung 30-Tage-Durchschnitt (28.11.2026):** Nach dem Ark-Befund
  (dünner Markt der T2-Kapitalkomponenten, ein Job ohne Materialwert) gelten
  für Produkt und Material volumengewichtete ESI-Durchschnitte über die 30
  Tage bis zum Stichtag. Bewertungen mit dem Tagespreis werden einmal neu
  berechnet (Regel-Version, Speicherschema 4). Implementiert und automatisch
  geprüft (`swift test` 894 Core-, 184 App-Tests, 61 XCTest-Fälle;
  EVEStaticDataKit 13; `xcodebuild test` `TEST SUCCEEDED`).
- **Ergänzung Eigenkosten (28.11.2026):** neue Spalte „Rohertrag (Kette)“:
  selbst gebautes Material zählt zu Eigenkosten (Ø eigene Jobs der 30 Tage vor
  dem Start, Material + Jobkosten + BPC, rekursiv); „Rohertrag (Markt)“ bleibt
  die summierte Spalte. Einmalige Neubewertung (Regel-Version 3,
  Speicherschema 5), Bewertung in Fertigstellungsreihenfolge, Originale ohne
  Vertragsindex sofort mit BPC-Kosten 0. Implementiert und automatisch
  geprüft (`swift test` 898 Core-, 184 App-Tests, 61 XCTest-Fälle;
  EVEStaticDataKit 13; `xcodebuild test` `TEST SUCCEEDED`).
- **Ergänzung vier Korrekturen (28.11.2026):** Nach der Ark-Nachrechnung
  (App-Werte exakt bestätigt, Minus aus Annahmen): Struktur- und Rig-Boni aus
  der konfigurierten Struktur der Job-Anlage, Eigenkosten aus allen früheren
  eigenen Jobs, Produktpreis aus eigenen Verkäufen der 60 Tage nach
  Fertigstellung (live), BPC-Kosten als Erwartungswert der eigenen Erfindung.
  Bewertungsregel 4, BPC-Regel 2, Speicherschema 6, einmalige Neubewertung.
  Implementiert und automatisch geprüft (`swift test` 902 Core-, 184
  App-Tests, 61 XCTest-Fälle; EVEStaticDataKit 13; `xcodebuild test` `TEST
  SUCCEEDED`). Offen: Ark und andere Ketten in der App des Eigentümers nach
  der Neubewertung.
- **Grenze:** ESI liefert abgeschlossene Jobs nur etwa 90 Tage rückwirkend;
  ältere Jobs vor der ersten Erfassung fehlen dauerhaft. Der Wert nutzt den
  heutigen Preis, nicht den zum Produktionszeitpunkt.
- **Offen:** Live-Prüfung mit einem echten Charakter-Sync und echten
  Main-Hub-Preisen, Sichtprüfung und Abnahme durch den Eigentümer (auch der
  von Claude festgelegten Punkte).

## Hub-Chancen: BPC-Umlage aus Vertragsmedian und Mindestwert-Slider (28.11.2026)

- **Blueprint-Umlage (abgelöst am 29.11.2026, siehe „Hub-Chancen:
  Blaupausenkosten aus eigenem Besitz“):** Der Schalter „Blueprint-Umlage einbeziehen“ rechnete
  Fertigungszeilen ohne eigene BPC-Route (vor allem T1, auch bei „Eigene BPCs
  vorhanden“) mit dem Median je Run der BPC-Verträge in den gewählten
  Vertragsregionen. Ohne Vertrag wird ohne Blueprint-Anteil gerechnet und
  „BPC-Kosten fehlen“ angezeigt. Die manuelle Eingabe „ISK je Run“ entfällt.
  Gilt auch im Doktrin-Bedarf und im Lagerverkauf-Abgleich.
- **Mindestwerte:** neue Filterkarte mit Stufen-Slidern und Zahlenfeldern für
  Mindest-ROI, Mindest-ISK/h und Mindestgewinn bzw. tägliches
  Gewinnpotenzial (Umschalter), je Hub gespeichert, auch für die Top 5 im
  Dashboard.
- **Blaupausenfilter:** Auswahl „Alle / Vorhanden / Fehlt“ in der
  Ergebnis-Karte; Quellen sind BPO-Orders am Main Hub, eigene BPO/BPC und
  BPC-/BPO-Verträge. Nicht geladene Quellen machen die Verfügbarkeit
  unbekannt (nur unter „Alle“).
- **Stand:** implementiert und automatisch geprüft (Nachweise in
  `dev-diary.md`). Nicht geprüft: Ansicht in der laufenden App, Mediane und
  Blaupausenquellen mit dem echten Vertragsindex und Blueprint-Sync. Offen: Sichtprüfung und Abnahme durch den
  Eigentümer; Commit nur auf Auftrag.

## Hub-Chancen: Blaupausenkosten aus eigenem Besitz (29.11.2026)

- **Regel (für eigene BPCs, BPO und Reaktionen ersetzt, siehe „Hub-Chancen:
  Wiederbeschaffungswert eigener BPCs“):** Eigene BPO oder freie eigene BPC-Runs an einem Fertigungsstandort
  des Produktionsprofils (auch in Containern, abzüglich Planreservierungen)
  kosten nichts. Die übrigen Runs jeder Fertigungszeile werden über die
  günstigste Route eingepreist (BPC-Verträge, LP-Store mit eigenen LP,
  Erfindung). BPO nur als Vergleich. Tech I ohne Route: ohne Anteil gerechnet
  und „BPC-Kosten fehlen“; BPC-Blaupausen ohne Route: unverfügbar.
- **Bedienung:** Schalter „Eigene BPCs vorhanden“ und „Blueprint-Umlage
  einbeziehen“ entfallen, Hinweis „Blaupausenkosten automatisch“. Gilt für
  Main-, Home- und Coalition-Hub-Chancen, Dashboard Top 5, Doktrin-Bedarf und
  Lagerverkauf-Abgleich.
- **Stand:** implementiert, automatisch geprüft und als `360755b` committet.
  Sichtprüfung in der App des Eigentümers an der Gila-Zeile (Home Hub): Bauplan
  38.888.888 ISK aus einem BPC-Vertrag in den Kosten, keine eigene Gila-Blaupause,
  keine BPO; an „Abyssal Asteroid Mining Crystal Type C I“ (Tech I) Bauplan
  0 ISK mit „BPC-Kosten fehlen“ (Nachweise in `dev-diary.md`). Nicht geprüft:
  eigene Blaupausen am Produktionsort, übrige Hubs und Bereiche in der App.
  Offen: Abnahme durch den Eigentümer.

## Verträge: BPO-Erkennung und Vertrags-BPO im Planer (29.11.2026)

- **Fehler:** BPOs in öffentlichen Verträgen wurden nie erkannt, weil ESI sie
  ohne `runs = -1` liefert. Betroffen waren Blaupausenfilter und BPO zum
  Vergleich der Hub-Chancen, die BPO-Vertragsoptionen des Planers und das
  BPO-Kennzeichen der Vertragsansicht.
- **Korrektur:** Original = kein Kopie-Kennzeichen, keine Runs, ME und TE
  vorhanden (oder `runs = -1`). Im Planer zählt eine Vertrags-BPO ohne
  bewertenden BPC-Vertrag mit ihrem vollen Vertragspreis
  (Eigentümerentscheid 29.11.2026); Planer-Info angepasst.
- **Stand:** implementiert, automatisch geprüft und als `8ba8f33` committet.
  Sichtprüfung in der App des Eigentümers: Die Kristallzeile „Abyssal Asteroid
  Mining Crystal Type C I“ zeigt die Vertrags-BPO (34.000.000 ISK) zum
  Vergleich und fehlt unter „Blaupause fehlt“ (Nachweise in `dev-diary.md`).
  Im Planer zählt dieselbe Vertrags-BPO mit 34.000.000 ISK (Schritt „Kosten“).
  Nicht geprüft: Empfehlung und Quellentext in „Anpassen“. Offen: Abnahme
  durch den Eigentümer.

## Hub-Chancen: Wiederbeschaffungswert eigener BPCs, BPO-Kauf, Formeln und Ampel (29.11.2026)

- **Regel:** Eigene BPC-Runs am Produktionsort zählen mit ihrem
  Wiederbeschaffungswert (günstigster BPC-Vertrag je Run mit mindestens
  gleichem ME/TE, sonst LP-Store oder Erfindung je Run, wie im Planer). Nur
  eine eigene BPO oder Reaktionsformel am Produktionsort kostet nichts. Der
  Kauf einer BPO oder Formel (Main-Hub-Markt oder Vertrag) ist eine Route zum
  vollen Preis.
- **Ampel:** Die Kostenzelle zeigt die Blaupausenquelle grün (eigene),
  gelb (zu beschaffen) oder rot (keine Quelle, kein Wert).
- **Stand:** implementiert und automatisch geprüft (Nachweise in
  `dev-diary.md`). Nicht in der App geprüft. Offen: Abnahme durch den
  Eigentümer; Commit nur auf Auftrag.

## Hub-Chancen: Material und ME/TE wie im Planer (29.11.2026)

- **Einkaufsorte:** Material und gekaufte Zwischenprodukte werden an den
  Einkaufsorten des Planers bepreist (Einkaufsbuch des Planers, günstigste
  Order inklusive Transportanteil), der Hintransport läuft je Herkunft. Der
  Scan lädt die Märkte der gewählten Orte vorab; wirksam ab dem nächsten
  Hub-Scan.
- **ME/TE:** aus eigener BPO/BPC am Produktionsort oder gekauften
  BPC-Verträgen, sonst Planer-Vorgabe; BPC-Wahl nach Preis plus Material.
  Gilt auch für Dashboard Top 5, Doktrin-Bedarf und Lagerverkauf-Abgleich.
- **Stand:** implementiert und automatisch geprüft (Nachweise in
  `dev-diary.md`). Nicht geprüft: Hub-Scan mit echten Märkten in der App.
  Offen: Abnahme durch den Eigentümer; Commit nur auf Auftrag.

## Logistik: JF-Service-Routen (28.11.2026)

- **Umfang:** JF-Service-Routen wie bei Kurierrechnern (Anbieter, Gruppe,
  Pickup/Delivery-Systeme, Rate, Collateral-Steuer, Formel, Max-Volumen,
  Max-Collateral, Mindestpreis, Rush, Aktiv) mit sortierbarer Tabelle, Editor
  und Routenrechner unter Daten & Einstellungen → Logistik. Automatische
  Zuordnung über Sonnensysteme, günstigste Route je Fracht, Ersatzwert der
  Etappe ohne passende Route, Rush je Etappe, Aufteilung nach Max-Collateral.
- **Mindestpreis:** Vorgabe „Mindestpreis je Vertrag anrechnen“ für Handel,
  Hub-Chancen, Lagerverkauf und Reaktionen; Planer-Schalter
  „Sammelfracht: nur anteilige Kosten“ in Schritt 1 (auch ohne
  Kurier-Rundung), im Plan gespeichert.
- **Stand:** implementiert und automatisch geprüft (Nachweise in
  `dev-diary.md`), Regeln in `PRODUCT.md` und
  `Documentation/PRODUCTION_BASIS.md`. Nicht geprüft: Bedienung in der
  laufenden App und echte Hub-Konfigurationen. Offen: Sichtprüfung und Abnahme
  durch den Eigentümer, auch der von Claude festgelegten Punkte; Commit nur auf
  Auftrag.

## Logistik: Services oder selbst springen (29.11.2026)

- **Umfang:** Profil-Kurier und Ersatzwerte entfallen. Jede Strecke (Hub-Etappen
  und Vergleichsmärkte) folgt einer Regel: Automatik (Service-Route, sonst
  eigener Jump Freighter), nur Service oder nur selbst springen. Ein eigener
  Jump Freighter für alle Strecken mit automatischer DOTLAN-Route,
  Sprungpunkte je Highsec-Markt, Hauptschalter für Transportkosten (Handel
  immer mit Transport). Neue Seite Logistik: Streckenübersicht mit
  Beispielfracht, JF-Services, eigene Sprünge. Planer, Hub-Chancen,
  Reaktionen, Lagerverkauf und Handel rechnen über dieselbe Preisregel;
  Capitals springen immer auf eigenem Rumpf.
- **Migration:** Ersatzwerte werden beim Start einmalig zu Service-Routen,
  Main-seitige Profilendpunkte zu Sprungpunkten. Ohne 1-Mio.-Rundung sinken
  Transportkosten bewusst (z. B. Golden Master Planer 1.000.000 → 8.000 ISK).
- **Stand:** implementiert und automatisch geprüft (Nachweise und
  Rechenprüfung in `dev-diary.md`), Regeln in `PRODUCT.md`,
  `Documentation/PRODUCTION_BASIS.md` und `DECISIONS.md`. Offscreen-Ansicht der
  neuen Seite hell und dunkel geprüft. Nicht geprüft: laufende App mit echten
  Hubs, Charakteren, DOTLAN und gespeicherten Altdaten (Migration). Offen:
  Abnahme durch den Eigentümer, auch der von Claude festgelegten Punkte.
- **Capitals (30.11.2026):** Abschnitt „Capitals“ auf der Logistikseite,
  einheitlicher Hinweis in den Coalition-Hub-Chancen, Capital-Routen ab dem
  Sprungpunkt eines Highsec-Hubs. Automatisch geprüft; nicht geprüft mit
  echtem DOTLAN-Abruf und Charakteren. Offen: Abnahme; Commit nur auf
  Auftrag.

## Marktaufträge (30.11.2026)

Beschreibung: [PRODUCT.md](PRODUCT.md), Abschnitt „Marktaufträge“;
Entscheide: [DECISIONS.md](Documentation/Consolidation/DECISIONS.md).

- **Eigentümerentscheide (30.11.2026):** eigener Bereich in der Gruppe Markt;
  offene Kauf- und Verkaufsaufträge aller Charaktere; Spalten Kauf/Verkauf,
  Charakter, System, Station/Struktur, Item, Anzahl (verbleibend /
  ursprünglich), Preis und Gesamtwert.
- **Implementiert:** Ortsauflösung und ursprüngliche Menge im Charakter-Sync
  (`MarketOrderLocationService`, `ESICharacterOrderDTO`), reines Modell
  `CharacterMarketOrderOverview` mit Sortierung, Ansicht `MarketOrdersView`.
- **Automatisch geprüft:** siehe `dev-diary.md` (30.11.2026).
- **Ergänzung 01.12.2026:** zwei scrollbare Tabellen, Sell oben, Buy unten,
  Höhe nach Anzahl der Orders (je mindestens ein Viertel), Spalte Kauf/Verkauf
  entfallen; implementiert und automatisch geprüft.
- **Offen:** Sichtprüfung mit echten Orders, Live-Abruf gegen ESI,
  Eigentümerabnahme der von Claude festgelegten Punkte.

## Nettowert: plausible BPC-Vertragspreise (01.12.2026)

Beschreibung: [PRODUCT.md](PRODUCT.md), Abschnitt Nettowert (BPC);
Entscheide: [DECISIONS.md](Documentation/Consolidation/DECISIONS.md).

- **Anlass:** Sprung des Nettowerts am 29./30.11.2026 um etwa 200 Mrd. ISK
  durch BPC-Verträge mit Fantasiepreisen (Augoror Navy Issue, Astero,
  Phantasm); kein Code-Fehler.
- **Eigentümerentscheid (01.12.2026):** BPC-Angebote über dem Marktwert des
  Produkts eines Runs zählen nicht; ohne plausibles Angebot bleibt die Kopie
  unbewertet.
- **Implementiert:** `SQLiteStaticCatalog.manufacturingProducts`,
  Obergrenze in `DashboardBlueprintValuationBuilder`, Bewertungsregel `…-v5`,
  Hinweistexte angepasst.
- **Automatisch geprüft:** siehe `dev-diary.md` (01.12.2026).
- **Offen:** neuer Messpunkt in der laufenden App, Eigentümerabnahme; die
  Messpunkte vom 29. und 30.11.2026 bleiben unverändert (Löschen nur durch
  den Eigentümer).

## Produktionsübersicht aus ESI-Jobs (03./04.12.2026)

Beschreibung: [PRODUCT.md](PRODUCT.md), Abschnitt „Produktionsübersicht“;
Plan mit Prompt-Reihe P1–P7 und Abnahme-Leitfaden:
[PRODUKTIONSUEBERSICHT_ESI_PLAN.md](Documentation/PRODUKTIONSUEBERSICHT_ESI_PLAN.md);
Entscheide: [DECISIONS.md](Documentation/Consolidation/DECISIONS.md)
(03.12.2026 und zweimal 04.12.2026).

- **Eigentümerentscheide:** ESI ersetzt die Planerzeilen (Planer-Archiv
  bleibt), eine Zeile je Job, Verwendungen mit Vorschlag, Material zu
  Eigenkosten der Kette, Plan-VK aus dem Hub-Scan oder dem Marktbestand,
  Logistik nach Strecke, Gebühren des Ziel-Hubs, gemeinsames FIFO mit dem
  Handelslogbuch, Startdatum 20.11.2026. Am 04.12.2026: Sammelbuchung aus
  Kaution und Steuer macht die Vertragsgebühr unbekannt, „Lösen“ sperrt fürs
  ganze FIFO, Startsortierung Datum absteigend, Allianzgebühr in der
  Steuerspalte.
- **Implementiert (P1–P7):** Rechenkern `ProductionJobOverview`, Speicher
  (Handelslogbuch Schema 6, Jobhistorie Schema 7), gemeinsames FIFO
  (`TradeWalletReconciler`, `ProductionSaleReconciliation`), Laufzeit in
  `RuntimeState` mit `ProductionJobDataRefresh`, Ansicht
  `ProductionJobOverviewView` mit Umschalter zum Planer-Archiv; im Planer ohne
  „Produktion erfassen“ und „Letzte fünf Produktionen“.
- **Automatisch geprüft:** `swift test` (1025 Core-, 231 App-Tests, 62
  XCTest-Fälle), EVEStaticDataKit (13 Tests), `xcodebuild build test`
  (Debug) `BUILD SUCCEEDED` und `TEST SUCCEEDED`; Golden Master
  `trade-reconciliation.json` unverändert. Sichtprüfung nur in einer
  isolierten Instanz mit erfundenen Testjobs.
- **Offen:** Live-Abnahme mit echten Jobs und Wallet-Daten (Leitfaden im
  Plan, Abschnitt J), Eigentümerabnahme der von Claude festgelegten Punkte
  (dev-diary 03./04.12.2026), Entscheid zu `applyingSuggestedSales()`.

## Offene Sell-Orders den Produktionen zuordnen (04.12.2026)

Beschreibung: [PRODUCT.md](PRODUCT.md), Abschnitte „Produktionsübersicht“,
„Marktaufträge“ und „Handelslogbuch“; Plan mit Prompt-Reihe O1–O6 und
Abnahme-Leitfaden:
[SELL_ORDER_ZUORDNUNG_PLAN.md](Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md);
Entscheide: [DECISIONS.md](Documentation/Consolidation/DECISIONS.md)
(04.12.2026, „Markt – Offene Sell-Orders den Produktionen zuordnen“).

- **Eigentümerentscheide:** Anzeige in Produktionsübersicht und
  Marktaufträgen; Prog. Gewinn mit Order-Preisen statt eigener Gewinnspalte;
  Zeilen ohne Handwahl mit Vorschlag „Nicht festgelegt“ bekommen „Verkauf in
  <Hub>“ aus der Order gespeichert; Logbuch-Einkäufe im gemeinsamen FIFO;
  Broker zum aktuellen Hub-Satz; nur zugeordnete Units bewertet; Spalten „Aus
  Produktion“, „Aus Logbuch“, „Kosten/Einheit“, „Pot. Gewinn“; Umsetzung als
  Prompt-Reihe.
- **Implementiert (O1–O6):** Allokator `OpenSellOrderAllocation` mit der
  gemeinsamen Kandidatenordnung `TradeInflowCandidate`, Herkunft der
  Verwendung (Handelslogbuch Schema 7, `usage_origin`), Verwendung aus Order
  im Wallet-Abgleich vor dem Verkaufsdurchlauf, gemeinsamer Decoder
  `StoredOpenOrders`, Allokation und Bewertung je Order in
  `loadProductionJobOverview`, Aktualisierung
  `ProductionJobDataRefresh.refreshOverviewWithMatching`; Anzeige „Gelistet“,
  Tooltips und „(aus Order)“ in der Produktionsübersicht, vier Spalten und
  Summe in den Marktaufträgen.
- **Automatisch geprüft:** `swift test` (1061 Core-, 244 App-Tests, 62
  XCTest-Fälle), EVEStaticDataKit (13 Tests), `xcodebuild build test`
  (Debug) `BUILD SUCCEEDED` und `TEST SUCCEEDED`; Golden Master
  `trade-reconciliation.json` unverändert.
- **Nicht geprüft:** Sichtprüfung (die neuen Spalten brauchen Charaktere mit
  gespeicherten Orders; eine isolierte Instanz mit Charakteren berührt den
  Schlüsselbund), Live-Abnahme mit echten Orders, Jobs und Wallet-Daten.
- **Offen:** Sicht-, Live- und Eigentümerabnahme nach Abschnitt J des Plans,
  Abnahme der von Claude festgelegten Punkte; Commit nur auf Auftrag.

## Gemeinsame Navigationsbereiche (05.12.2026)

Die Seitenleiste enthält 14 Ziele. Hub-Chancen, Kaufanalysen und Inventar verwenden Auswahlen innerhalb der Detailansicht. Kaufanalysen bündelt seit dem Eigentümerentscheid vom 05.12.2026 Mondmaterialien, Mineralien und Reaktionen. Handel bündelt Handelsrouten, Handelslogbuch und Marktaufträge. Produktion öffnet ESI-Jobs, Planer-Archiv oder Statistik. Die Zuordnung steht im [Produktüberblick](PRODUCT.md#funktionsbereiche), die Prüfungen im [Entwicklungstagebuch](dev-diary.md).
