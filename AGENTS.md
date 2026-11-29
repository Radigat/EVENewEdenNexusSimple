# EVE New Eden Nexus - Assets, Industry, Markets

Projekt: EVE New Eden Nexus - Assets, Industry, Markets

Werkzeuge: Codex liest diese Datei direkt, Claude über `CLAUDE.md`. Modellvorgaben je Werkzeug: [MODEL_POLICY.md](MODEL_POLICY.md).

Aktuelle Regel: Es gibt nur einen aktiven Projektstand.

Legacy-Projekte dienen ausschließlich als Quelle für die Konsolidierung.

Der Projektordner liegt bewusst außerhalb von iCloud Drive; keine Projektkopie in
`~/Documents` oder anderen synchronisierten Ordnern weiterbearbeiten.

Einziger aktiver Projektordner: `/Users/svenstolze/Developer/EVE New Eden Nexus - Assets, Industry, Markets`.
Diese Regeln ersetzen die Projektsteuerung aller Legacy-Stände; historische
Prompts und AGENTS-Dateien in Archiven sind keine aktiven Aufträge.

## Verbindliche Arbeitsgrenzen

- Die Konsolidierungsphase ist abgeschlossen; seit 19.10.2026 ist die
  Weiterentwicklung freigegeben. Neue Funktionen, Fehlerkorrekturen und
  Verbesserungen werden auf ausdrücklichen Benutzerauftrag umgesetzt. Bestehende
  Rechenregeln erhalten, sofern der Auftrag sie nicht ausdrücklich ändert. Nach
  Prüfung und Abschlussbericht des jeweiligen Auftrags stoppen; keine ungefragten
  Folgefeatures.
- Tatsächlicher Quellcode, vorhandener Diff und konkrete Benutzeranweisung haben
  Vorrang vor historischen Planungen. Geplant, implementiert, getestet und vom
  Eigentümer abgenommen getrennt ausweisen.
- Vor Änderungen Branch, HEAD, Index und Arbeitsbaum prüfen. Vorhandene lokale
  Änderungen erhalten. Altstände nicht löschen; ihre Herkunft und Konflikte
  in `Documentation/Consolidation/DECISIONS.md` dokumentieren.
- Aktuelle Steuerdateien sind README, PROJECT_STATE, ARCHITECTURE, PRODUCT,
  WORKFLOW, MODEL_POLICY und ROADMAP im Projektstamm. Detailverträge unter
  `Documentation/` bleiben erhalten. Alte Einstiegspfade sind nur Verweise.
- Bundle-ID, Swift-Module, Keychain-Dienste, OAuth-Callback, UserDefaults,
  Datenbankpfade, Schemas und Migrationsketten nicht durch Namensbereinigung ändern.
- Bestehende deterministische Fachregeln, explizite fehlende Datenzustände,
  SDE-/ESI-Trennung und lokale Datenintegrität bewahren. Keine produktiven
  Benutzerdaten als Testdaten verwenden; keine Tokens in Git oder Protokollen.
- Bei Code-/Projektänderungen SwiftPM und natives Xcode-Debug prüfen; das lokale
  `EVEStaticDataKit` separat testen. Live-Abnahmen bleiben opt-in.
- Git nur in dieser eigenen Repository-Wurzel verwenden, niemals im
  übergeordneten Home-Repository. Arbeitsbranch ist `main`. Lokale Commits,
  Push nach `origin` und Sicherungs-Tags nur auf ausdrücklichen
  Benutzerauftrag. Kein Force-Push und kein Umschreiben der Historie.
- `MODEL_POLICY.md` ist die verbindliche Modellvorgabe je Werkzeug. Kein automatischer
  Wechsel des Modells oder der Reasoning-Stufe: Reicht das Standardmodell nicht
  aus, vor einem Wechsel nachfragen und zwei oder drei konkrete Vorschläge mit
  exaktem Modell, Reasoning-Stufe, Empfehlung und kurzem Trade-off geben.

## Erhaltene Interaktionsregeln

## Copyable EVE names

- Every visible EVE item or type name, including products, blueprints and reaction outputs, must be directly clickable to copy its exact displayed name.
- Every visible EVE place name, including solar systems, regions, stations and player structures, must be directly clickable to copy its exact displayed name.
- Apply the same behavior to other visible EVE entity names, such as characters and corporations, for a consistent interface.
- Use the shared `EVEEntityText` component so copying provides localized visible success or failure feedback plus an accessible label and hint. Do not implement isolated clipboard variants.
- A copy click must not also select a row, toggle disclosure, activate a picker or trigger a double-click action. If an enclosing control must own the primary click, provide a separate, equally visible copy target instead of leaving the name uncopyable.
- Preserve unresolved or unavailable names as explicit states. Never replace missing domain data with an invented name, raw identifier presented as a resolved name, or zero.

## Bestandsverlauf je Item

- Jedes sichtbare EVE-Item mit aufgelöster Type-ID zeigt direkt neben dem Namen den Link (Kurvensymbol) auf seinen Bestandsverlauf der Hubs, in jedem Bereich und nicht nur im Handel (Eigentümerregel 09.11.2026).
- Es gibt genau eine Verlaufsansicht, `MarketStockItemDetailView`, mit den zentral gespeicherten Hub-Daten. Bereiche bauen keinen eigenen Graphen und kein eigenes Verlaufs-Sheet; sie verlinken über `EVEItemText` (zeigt den Link automatisch) oder den gemeinsamen `MarketStockHistoryButton`.
- Das Hauptfenster und jedes Sheet installieren `.marketStockHistoryHost()`, denn ein zweites Sheet öffnet nur aus dem bereits offenen Sheet heraus. Ohne Host bleibt der Link verborgen.
- Der Link ist eine eigene Schaltfläche neben dem kopierbaren Namen und löst keine andere Aktion aus. Besitzt eine umschließende Steuerung den Zeilenklick, liegt der Link wie das Kopierziel darüber.
- Die Tagestabelle startet im Handel mit dem Ziel-Hub der Route, im Marktbestand mit dem gewählten Hub, sonst mit dem Home Hub.
- Ausgenommen sind nur Such- und Auswahlergebnisse, deren Zeile zum Auswählen da ist, und der Kopf der Verlaufsansicht selbst. Namen ohne aufgelöste Type-ID bleiben ohne Link; nie eine Type-ID raten.
- `Tests/EVENexusSimpleAppTests/MarketStockHistoryLinkTests.swift` prüft die einzige Öffnen-Stelle und die Hosts aller Sheets.

## Bauen im Planer je Item

- Jedes sichtbare EVE-Item, das der Planer laut aktivem SDE bauen kann (Fertigung oder Reaktion, keine Rohstoffe), zeigt hinter dem Kurvensymbol einen Hammer. Ein Klick öffnet den Planer im Schritt „Produzieren“ und wählt das Item im Feld „Produzierbares Item hinzufügen“ vor. Das Runs-Feld bleibt leer, der Benutzer trägt die Runs ein und fügt die Zeile selbst hinzu (Eigentümerregel 09.11.2026).
- Ausnahme Hub-Chancen (Main, Home, Coalition; Eigentümerentscheid 29.11.2026): Dort ersetzt der Hammer die frühere Schaltfläche „Zum Planner hinzufügen“ und übergibt die Zeile mit Menge, Runs, ME, TE und Zielmarkt direkt an den Planer-Entwurf (`PlannerBuildButton.rowHandoff`). Sichtbar ist er nach denselben Regeln wie überall.
- Bei einer Blaupause oder Reaktionsformel setzt der Hammer ihr Produkt ein. Welche Type-ID einen Hammer bekommt, bestimmt allein `SQLiteStaticCatalog.plannerBuildTargets()`; nie eine Type-ID raten.
- ME/TE-Vorgabe (`PlannerBuildEfficiencyPreset`), gleich für Hammer und manuelle Planer-Suche: T1 und Structure Tech I sowie Produkte ohne Meta-Gruppe und Tech-Level 10/20, T2, Structure Tech II und T3 3/2, Faction, Structure Faction, Storyline und sonstige Meta-Gruppen 0/0. Bei Reaktionen sind ME und TE gesperrt.
- Bereiche verlinken über `EVEItemText` (zeigt den Hammer automatisch) oder den gemeinsamen `PlannerBuildButton`. Der Router gehört allein dem Hauptfenster; solange der Planer angezeigt wird, gibt es keinen Router und damit keinen Hammer.
- Der Hammer ist eine eigene Schaltfläche neben dem kopierbaren Namen und löst keine andere Aktion aus. In einem Sheet oder Popover schließt er zuerst die Präsentation. Ungesicherte Einstellungen behalten ihre Warnung; ein abgebrochener Wechsel verwirft die Anfrage.
- Ausgenommen sind der Planer selbst, Such- und Auswahlergebnisse und Namen ohne aufgelöste Type-ID.
- `Tests/EVENexusSimpleAppTests/PlannerBuildLinkTests.swift` und `Tests/EVENexusCoreTests/PlannerBuildPresetTests.swift` prüfen Router, Sichtbarkeit, Vorgaben und Übersetzungen; `SQLiteStaticCatalogTests` prüft die Auswahl der Type-IDs.

## Sortable data tables

- Every column header in a tabular collection of peer data rows must be clickable and sort that column.
- Repeated clicks on the active column must alternate between ascending and descending order, with a visible direction indicator and an accessible label and value.
- Sort by the column's factual typed value, not by a decorated or rounded display string: numbers numerically, dates chronologically, status by an explicit documented rank, and resolved names textually.
- Keep missing or unavailable values distinct from zero. Place them deterministically after known values in ascending order and before known values in descending order unless the screen documents a stronger domain rule.
- Add a stable final tie-breaker, normally the row's persistent identity, so equal values never make rows jump unpredictably.
- Prefer native SwiftUI `Table` sorting. Custom tables must reuse the shared sortable-header presentation or an existing tested domain sort descriptor instead of implementing unrelated arrows or click behavior.
- Preserve the selected sort while filters or live snapshots update during the current view lifetime.
- Do not apply global row sorting to forms, card grids, key/value summaries, or hierarchical/tree tables where reordering would break parent-child or prescribed sequence semantics. If peer rows exist within a hierarchy, sort only within the same parent and keep the hierarchy intact.

## Bedienungshilfen

- Die App verzichtet auf Bedienungshilfen (Eigentümerentscheid 15.11.2026): Das Hauptfenster ist über `withoutAccessibility()` für VoiceOver und andere Hilfstechnik ausgeblendet. Grund ist die Reaktionsgeschwindigkeit: Fensterverwaltungen und Overlay-Werkzeuge sprechen dieselbe Schnittstelle an, und SwiftUI gleicht dann in den großen Tabellen jeden beschrifteten Knoten ab (siehe `Documentation/GESCHWINDIGKEIT_2026-11-13.md`).
- Die Anforderungen an „accessible label“, „hint“ und „value“ in den Abschnitten „Copyable EVE names“ und „Sortable data tables“ gelten deshalb nicht mehr für neuen Code. Vorhandene Beschriftungen bleiben im Code und werden nicht in einem eigenen Durchgang entfernt; sichtbare Rückmeldungen, Tooltips und Klickziele bleiben Pflicht.
- Sheets und Popover sind eigene Fenster und von der Ausblendung nicht erfasst.

## Planer-Info-Panel

- Das Info-Panel „So rechnet der Planer“ muss bei jeder Planer-Änderung stimmen. Jede Änderung an Ablauf, Eingaben, Eingriffen, Regeln oder Ergebnissen des Planers aktualisiert im selben Auftrag `Sources/EVENexusSimpleApp/PlannerFlowGuide.swift` und beide `Localizable.strings`.
- Erklärungen bleiben kurz und prägnant: höchstens drei kurze Sätze je Schritt oder Pfeil.
- `Scripts/check_planner_guide.py` prüft das vor jedem Commit und in der CI. Betrifft eine Änderung einer Planer-Quelle den Inhalt nachweislich nicht, steht in der Commit-Nachricht `Planer-Info: geprüft, keine Änderung nötig`.

## Continuous documentation

- Keep `PRODUCT.md` current as part of every implementation, bug fix, migration, configuration change, or material behavior change. Documentation is part of the change, not a deferred follow-up.
- Record the corresponding development step in `dev-diary.md` with its date, scope, result, verification evidence, and remaining open work.
- Describe only the current factual behavior in `PRODUCT.md`; move chronology and superseded behavior to `dev-diary.md` instead of leaving contradictory guidance in the main documentation.
- Keep planned, implemented, automatically verified, live-service-verified, and owner-accepted states distinct. Never present one evidence level as another.
- Link to the authoritative contract or evidence under `Documentation/` rather than duplicating detailed rules in several files. Preserve explicit unavailable, partial, stale, forbidden, and unresolved states in all documentation.

## Fachliche Konsolidierungsverträge

Maßgeblich sind [Funktionsvertrag](Documentation/Consolidation/FUNCTIONAL_CONSOLIDATION.md) und
[Feature-Zuordnung](Documentation/Consolidation/FEATURE_COVERAGE.md).
Fertigungsprojekte sind Datensätze in der einzigen aktiven App, keine weiteren Arbeitsordner.
