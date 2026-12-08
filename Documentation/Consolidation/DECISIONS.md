# Konsolidierungsentscheidungen – 25.09.2026

Aktuell: Die folgenden nummerierten Entscheidungen beschreiben den organisatorischen
Checkpoint `182f1a9`. Die anschließend ausdrücklich freigegebene fachliche Integration
und deren Konfliktentscheidungen stehen in [FUNCTIONAL_CONSOLIDATION.md](FUNCTIONAL_CONSOLIDATION.md).

Projekt: EVE New Eden Nexus - Assets, Industry, Markets. Standardmodell: Astra Medium.

1. **Ein aktiver Stamm.** `/Users/svenstolze/Documents/EVE New Eden Nexus - Assets, Industry, Markets` ist die alleinige Arbeitswurzel.
   Die beiden ehemaligen Arbeitsordner werden nach erfolgreicher Prüfung nach
   `/Users/svenstolze/Documents/_archive/EVE-Nexus-Konsolidierung-2026-09-25/`
   verschoben. Vorhandene Vollbackups bleiben unveränderte Legacy-Sicherungen.
2. **Keine Nutzerarbeit verwerfen.** Simple-HEAD e3bc7a9 plus vollständiger Arbeitsbaum
   bilden die Basis. 83 Statuszeilen einschließlich teilweise gestagter Dokumente
   sind im Quellinventar und in getrennten Index-/Arbeitsbaum-Patches nachvollziehbar.
   Nexus-HEAD 058d494 plus 266 Statuszeilen werden vollständig als Quellen erhalten.
3. **Backup-Dubletten.** 153 Dateien sind bytegleich. Fünf Dateien unterscheiden sich:
   ContentView enthält den erhaltenen Höhen-Fix der Sidebar, RuntimeFeatureStateTests
   dessen Regressionstest, die beiden Dokumente die jüngsten Nachweise; das aktuelle
   Xcode-Projekt enthält die gültigen Dateizuordnungen. Das Backup ersetzt diese
   Dateien nicht. Seine fünf Varianten sind separat archiviert.
4. **Xcode-Dubletten.** Das bereits gelöschte `EVENexusSimple 2.xcodeproj` wird aus
   HEAD recoverbar als Archiv gesichert. Die neun nummerierten Nexus-Projekte
   2–10 verbleiben im vollständigen Legacy-Quellarchiv. Nur ein Xcode-Projekt ist aktiv.
5. **Architekturkonflikt.** Simple und Nexus sind keine bloßen Namensvarianten.
   Ihre Fachmodelle, APIs, Keychain- und Migrationsverträge sind nicht austauschbar.
   Details und nicht integrierte exklusive Funktionen stehen in COMPONENTS.md.
6. **Dokumentationskanon.** dokumentation.md geht vollständig in PRODUCT.md auf;
   Documentation/ARCHITECTURE.md in ARCHITECTURE.md. Beide alten Pfade werden
   Verweise. README wird zum Einstieg; dessen bisheriger Volltext bleibt im Quellarchiv.
   AGENTS übernimmt bestehende Copy-/Sortierregeln und Datenintegritäts-/Git-Regeln.
   Alte Prompts und Optimierung.md werden archivierte Historie statt aktiver Roadmap.
7. **Namensänderung.** Produkt-/Anzeigename, SwiftPM-Produkt, Scheme-Produktverweise,
   Barrierefreiheitslabel und aktive Dokumentation erhalten den vereinbarten Namen.
   Technische Identitäten und Netzwerk-User-Agent bleiben kompatibel. Keine neue Grafik.
8. **Git.** Eigener Konsolidierungsbranch; lokal autorisierter Checkpoint inklusive
   übernommener Nutzeränderungen. Ursprüngliche Repositories samt Indizes/Historien
   bleiben im Archiv. Kein Push oder Remote-Rename.
9. **Quellenbegrenzung.** Der früher genannte Production-Tracker-Pfad existiert nicht.
   Verfügbar waren zwei lokale Codebasen, das Vollbackup und die Recovery-Berichte.
   Nicht vorhandene Quellen wurden nicht rekonstruiert oder als übernommen behauptet.

Maschinenlesbare Herkunft: [Inventar](source-inventory.json),
[Dubletten](duplicate-inventory.json). Quellarchive mit Prüfsummen:
[Archivregister](../../_archive/README.md).

## Ergebnis der Prüfung und Archivierung

- Beide alten Arbeitsordner sind vollständig verschoben. Quellhashes, ursprünglicher
  Git-Status, HEAD und Index-/Arbeitsbaum-Patches wurden vor dem Verschieben geprüft;
  Hashes, Status und HEAD danach erneut bestätigt. Zielpfade: archive-locations.json.
- Eine vorhandene Testdatei, LoyaltyStoreCatalogTests.swift, war nur über SwiftPM
  eingebunden. Ihre Xcode-Dateireferenz und Core-Testzuordnung sind ergänzt; keine
  Testlogik hinzugefügt oder geändert. Nun sind alle 21 Core-Testdateien enthalten.
- Alle Fachquellen, Tests und Kit-Dateien stimmen bytegenau mit dem übernommenen
  Arbeitsbaum überein. Einzige Quelltextabweichung der Konsolidierung ist das
  neue Barrierefreiheitslabel in ContentView.swift.
- Patchnachweise liegen platzsparend und bytegenau reversibel als .patch.gz vor.
- Der kopierte, bereits verwaiste temporäre CI-Worktree-Eintrag wird im aktiven Git
  bereinigt; die ursprüngliche Git-Metadatenkopie bleibt im Legacy-Ordner erhalten.
- Codex-Oberflächenzugriff ist systemseitig gesperrt. Kein verfügbares Projektwerkzeug
  kann die ChatGPT-Projektanzeige umbenennen. Die Sidebar ist deshalb nicht als
  vollständig vereinheitlicht ausgewiesen. Globale Modelleinstellungen unverändert.

## 19.10.2026 – Fertigungsprojekte entfernt

Eigentümerentscheid: Der Planner soll ohne Projektverwaltung arbeiten. Man trägt das Produkt ein und
lässt rechnen.

- **Entfernt:** Projektwahl, Projekteinstellungen (Status, Priorität, Lagerfreigaben, Ausschlüsse,
  Mengengrenzen, Preisprofil-Zuweisung, Logistik-/Installations-Ersatzwerte, Duplizieren, Archiv),
  Projektreservierungen samt Konfliktvorschlag, Einkaufsbudget, Einkaufsfortschritt und Einkaufsexport.
- **Berechnung:** ESI-Bestand nach der unveränderten Schutzmengenberechnung plus Planner-Handeingabe.
  Pläne anderer Projekte mindern den Bestand nicht mehr. Manuelle Lager fließen nicht ein (seit
  30.10.2026 ganz entfernt). Die übrigen Rechenregeln sind unverändert.
- **Wissenschaft:** Aufträge sind global. Alle nicht archivierten Aufträge liefern Versorgung und
  Input-BPC-Reservierungen. Neue Aufträge speichern keine Projekt-ID; alte Projekt-IDs bleiben erhalten.
  Aufträge, die früher zu archivierten Projekten gehörten, sind dadurch wieder wirksam, bis sie archiviert werden.
- **Preisprofile:** Sie bleiben pflegbar, sind aber reine Referenzpreise. Der Marktimport liest den
  aktuell berechneten Plan. (Am 22.10.2026 entfernt, siehe unten.)
- **Altdaten:** `projects`, `selectedProjectID`, `reservations` und `purchases` bleiben im
  `ConsolidationWorkspace` und werden unverändert dekodiert und wieder gespeichert, aber nicht mehr
  verwendet oder validiert. Format (`formatVersion` 1), SwiftData-Schema und Migrationskette sind
  unverändert, ebenso Sicherungen. Ein neuer Arbeitsdatenverbund legt kein Projekt mehr an.

## 20.10.2026 – Zentraler Startablauf, automatische Scans ohne Opt-in

Eigentümerentscheid: Beim Programmstart lädt die App alle ESI-Daten automatisch.
Grundlage ist das Ablaufdiagramm aus [HUB_CHANCEN_PLAN.md](../HUB_CHANCEN_PLAN.md),
Schritt P1.

- **Reihenfolge:** Zuerst laufen parallel die Synchronisierung aller verbundenen
  Charaktere und die Planner-Konfiguration. Danach starten Reaktionen,
  Mondmaterial- und Mineralien-Analyse sowie die Freigabe der automatischen
  Main-Hub- und Public-Contracts-Scans. Der Ablauf gehört dem `RuntimeState`
  (`StartupDataLoad`) und läuft einmal je App-Prozess.
- **Ersetzt:** Bisher lief der Charakter-Sync erst beim ersten Dashboard-Aufruf.
  Das Dashboard übernimmt jetzt das Ergebnis des Startablaufs und synchronisiert
  nicht ein zweites Mal.
- **Main-Hub-Scan:** Die Einwilligung (`market.main-hub.automatic-updates-*` in den
  App-Defaults) wird nicht mehr gelesen. Die gespeicherten Werte bleiben unverändert
  liegen. „Pausieren“ im Dashboard wirkt nur bis zum nächsten Start.
- **Public Contracts:** Ein ausgeschalteter Automatikschalter im Vertragsindex
  wird beim Start wieder eingeschaltet. Ein manueller Stopp pausiert den Import
  bis zum nächsten Start.
- **Unverändert:**
  - die Transportgrenze (6 Anfragen, davon höchstens 2 automatisch),
  - der Planner-Vorrang mit kooperativem Abbruch,
  - die 6-Stunden-Wiederverwendung und 15 Sekunden Startverzögerung der Scans,
  - das 5-Minuten-Fenster der Analysen.

  Im Recovery-Modus und mit `EVE_NEXUS_DISABLE_BACKGROUND_SERVICES=1` startet
  nichts. Ohne Hintergrunddienste synchronisiert das Dashboard wie bisher selbst.

## 30.10.2026 – Manuelle Lager entfernt

- **Anlass:** Eigentümerauftrag. Manuelle Lager flossen seit 19.10.2026 in keine Berechnung ein.
- **Entfernt:** Schaltfläche **Manuelle Lager** im Lager, Dialog und Bestandsbearbeitung,
  CSV-Import samt Parser und Dateileser, zusätzliche Warnschwellen, Abschnitt **Letzte Importberichte**
  in den allgemeinen Einstellungen und die zugehörigen Vorschauzeilen.
- **Nicht betroffen:** die Planner-Handeingabe **Manueller Lagerbestand** (fließt weiterhin in die
  Planberechnung ein), Mindestbestände und Alarme im Lager sowie synchronisierte Bestände.
- **Altdaten:** `warehouses`, `imports`, `warningThresholds` und `ManualWarehouse` bleiben im
  `ConsolidationWorkspace` und werden unverändert dekodiert und wieder gespeichert, aber nicht mehr
  validiert. Format (`formatVersion` 1), SwiftData-Schema, Migrationskette und Sicherungen sind
  unverändert. Die Diagnose zählt manuelle Lager unter den Altdaten.

## 22.10.2026 – Manuelle Preisprofile entfernt

- **Anlass:** Eigentümerauftrag nach Prüfung. Profile wurden angelegt, mit Einzelpreisen, CSV oder
  Planpreisen gefüllt, angezeigt und gesichert, aber keine Berechnung, kein Filter und keine Ansicht
  las sie. `ConsolidatedProject.priceProfileID` wurde nie gesetzt.
- **Entfernt:** Panel **Preisprofile** in den Markteinstellungen, CSV-Importart `prices`,
  `createPriceProfile`, `ManualPriceProfile.price(_:at:)` und die Vorschauzeilen für Profiländerungen.
- **Altdaten:** `priceProfiles` und `ManualPriceProfile` bleiben im `ConsolidationWorkspace` und
  werden unverändert dekodiert und wieder gespeichert, aber nicht mehr validiert. Format
  (`formatVersion` 1), SwiftData-Schema, Migrationskette und Sicherungen sind unverändert. Die
  Diagnose zählt Profile unter den Altdaten.

## 22.10.2026 – Bereich Handel

- **Anlass:** Eigentümerauftrag mit Referenzbild. Plan und Rückfragen stehen im
  [Handel-Plan](../HANDEL_PLAN.md), Abschnitte A und E.
- **SDE:**
  - Neuer Pflichtdatensatz `marketGroups.jsonl` und Katalogadapter 5.
  - Der Inhalts-Hash eines Builds ändert sich dadurch. Bestehende Kataloge
    bleiben gültig und melden für Marktgruppen „SDE-Neuimport nötig“.
  - Annahme: Die Datei liegt im offiziellen JSONL-Archiv. Belegt ist das nur
    über das Community-Schema `sde.riftforeve.online`, Build 3632936. Fehlt sie
    im Archiv, scheitert ein SDE-Import, bis der Datensatz optional gemacht
    wird.
- **Regeländerung Hub-Scans:**
  - Home- und Coalition-Scans von Spielerstrukturen laden immer das volle
    Orderbuch statt nur der Fertigungsprodukte. Das macht sie länger und die
    Bedarfsdatei größer.
  - Die Chancenanalyse erhält weiterhin nur die Produkttypen.
  - Die bisherige Bedarfshistorie läuft weiter.
- **Handelsrechner:**
  - Die bestehende Kurier-Max-Regel bleibt; Collateral ist der Einkaufswert.
  - Main → Coalition: Kurier Main → Home plus Home → Coalition wie bei den
    Hub-Chancen.
  - Jump Freighter je Einheit bei voller Ladung, mit Menge je angefangenem
    Flug.
  - Eigene Orders liegen einen Preisschritt nach der 4-Stellen-Regel besser.
    Die Regel stammt aus dem Wissensstand des Assistenten und ist nicht gegen
    eine CCP-Quelle belegt.
  - Relist-Gebühren sind nicht enthalten.
- **Speicher:** Das Handelslogbuch nutzt eine eigene SQLite-Datei mit
  `user_version`-Migrationen und keine SwiftData-Schemaänderung. Die
  Datensicherung erfasst die Datei mit, weil sie den ganzen Datenordner
  sichert.
- **Wallet:**
  - Nur persönliche Charakter-Wallets, keine Corporation-Wallet.
  - Gespeichert wird nach jeder Charakter-Synchronisierung, idempotent über
    die 30 ESI-Tage hinaus.
  - Die DTOs von Transaktionen und Orders sind additiv erweitert (Ort,
    Journal-Referenz, Ausgabedatum, Laufzeit).
- **Abgleich:**
  - Ein Eintrag je Kauftransaktion ab einem Startdatum (Standard: Tag der
    Einrichtung).
  - Ziel Main → Home, sonst der Kauf-Hub.
  - Fertigungsmaterial = Materialien aktiver Planner-Pläne.
  - FIFO je Item und Ziel-Hub.
  - Steuer belegt aus dem Journal, Broker berechnet.
  - Die Orderart wird aus eigenen Orders erkannt (Charakter, Item, Ort, Seite,
    Laufzeitfenster, ohne Preis). Ohne Orderdaten gilt Sofortkauf bzw. eigene
    Sell-Order, markiert als angenommen. Diese Regel ist ohne Rückfrage
    abgeleitet aus „Direktverkauf ist selten“.
- **Unverändert:** Bundle-ID, Datenpfade bestehender Dateien, SwiftData-Kette,
  Hub-Chancen-Rechnung und alle bestehenden Marktszenarien.

## 22.10.2026 – Handel: Station Trading entfernt, Home ↔ Coalition ergänzt

- **Anlass:** Eigentümerauftrag nach Abschluss des Handel-Plans
  ([Abschnitt I](../HANDEL_PLAN.md)).
- **Entfernt:** die Modi Station Trading Main, Home und Coalition.
  Gespeicherte Auswahlwerte fallen auf Main → Home zurück.
- **Neu:** die Routen Home → Coalition und Coalition → Home mit der
  Home-↔-Coalition-Etappe, für Coalition → Home in umgekehrter Richtung.
  Annahme: gleiche Jump-Freighter-Treibstoffkosten in beiden Richtungen.
- **Geänderte Regel (Wallet-Abgleich):** Käufe im Home bzw. Coalition Hub
  bekommen jetzt den jeweils anderen Hub als Ziel statt Station Trading im
  Kauf-Hub. Bereits angelegte Logbuch-Einträge bleiben unverändert.

## 23.10.2026 – Verpacktes Volumen zuerst aus dem SDE

- **Anlass:** Eigentümerfrage, ob sich Last durch lokal gespeicherte statische
  EVE-Daten reduzieren lässt. Je Main-Hub-Scan fragte die App rund 5.700
  einzelne ESI-Typdetails nur für das verpackte Volumen ab, nach jedem
  Neustart erneut.
- **Entscheidung (Eigentümer):** Das verpackte Transportvolumen kommt zuerst aus
  dem tatsächlich importierten SDE-Feld `packagedVolume`. ESI wird nur noch für
  Typen ohne SDE-Wert abgefragt.
- **Begründung:** Die frühere Regel (Volumen nur aus ESI) stammte aus SDE-Build
  3458726, in dem alle veröffentlichten Typen `packaged_volume = NULL` hatten.
  Im aktiven Build 3632936 tragen 26.347 von 27.309 veröffentlichten Typen einen
  Wert; Stichproben stimmen mit ESI überein (Hulk 3.750, Ark 1.300.000,
  Rifter 2.500 m³).
- **Unverändert:** Das entpackte `volume` ersetzt nie ein fehlendes verpacktes
  Volumen. Fehlt der Wert in SDE und ESI, bleibt die Logistik unverfügbar.
- **Umfang:** Nur statische Daten. Lasten auf dem Hauptthread und in den
  Ansichten sind ein eigener späterer Auftrag.

## 23.10.2026 – Dauerhafter ESI-Antwortcache

- **Anlass:** CCP empfiehlt, Daten nicht vor `Expires` erneut abzurufen. Der
  ESI-Cache lag nur im Arbeitsspeicher, also lud jeder App-Start noch gültige
  Daten neu.
- **Entscheidungen (Eigentümer):**
  - Gespeichert werden öffentliche und private Antworten. Private Rohantworten
    liegen unverschlüsselt im Datenordner, ohne Tokens; beim Trennen eines
    Charakters werden sie gelöscht.
  - Massenabrufe bleiben nur im Arbeitsspeicher: das öffentliche
    Regions-Orderbuch ohne `type_id` und die Public-Contracts-Abrufe.
  - Strukturmarkt-Orderbücher werden dauerhaft gespeichert.
  - Obergrenze 512 MB auf der Platte.
  - Der Ordner `caches` gehört nicht zur Datensicherung.
- **Unverändert:** Rate- und Fehlerlimits, Warteschlange, Seitenkonsistenz und
  alle fachlichen Regeln.

## 23.10.2026 – Nicht zugängliche Strukturen merken

- **Anlass:** Im Live-Lauf kamen je Start 51 wiederholte 4xx-Antworten der
  Strukturdetails; das ESI-Fehlerbudget sank auf 49 von 100. CCP rät von
  wiederholten 4xx ab, sie kosten je 5 Tokens.
- **Entscheidungen (Eigentümer):**
  - 403 (keine Andockberechtigung) und 404 (Struktur nicht vorhanden) werden
    gemerkt.
  - Neu geprüft wird nach 24 Stunden, je Charakter und dauerhaft über
    Neustarts.
  - Eine ausdrücklich gestartete Struktursuche fragt immer neu bei ESI.

## 24.10.2026 – Strukturdaten für alle Charaktere teilen

- **Anlass:** Im Live-Lauf luden mehrere Charaktere dieselbe Struktur einzeln:
  210 Strukturdetail-Einträge für 71 Strukturen. Die vier Aufrufer der
  Strukturmärkte wählten verschiedene Charaktere für dasselbe Orderbuch.
- **Entscheidung (Eigentümer):**
  - Frisch geladene Strukturdetails und Strukturmarkt-Orderbücher gelten bis
    `Expires` für alle Charaktere.
  - Ein Charakter ohne Andockrecht sieht damit Daten, die ein anderer eigener
    Charakter geladen hat.
  - Die Charakterwahl der Aufrufer bleibt unverändert.
- **Außerdem:** Der Messzähler „early“ zählt je Charakter statt je URL.

## 30.10.2026 – Gekaufte BPO ohne Umlage über BPC-Verträge bewerten

- **Anlass:** Planer „Ark 1 3 2“: Radar-FTL Interlink Communicator und Capital
  Core Temperature Regulator liefen über eine noch zu kaufende Markt-BPO
  (1,59 bzw. 1,50 Mrd. ISK) ohne eingetragene Umlage. Damit blieben BPC/BPO,
  Produktionszwischensumme, Kosten pro Item und alle Gewinne „nicht verfügbar“.
- **Entscheidung (Eigentümer):** Den Preis aus den BPC-Verträgen ableiten; bei
  einer gewählten BPO prüfen, ob sie bereits in Benutzung ist, dann keine
  Kosten ansetzen.
  - Noch zu kaufende BPO (Markt oder Vertrag) ohne Umlage: genutzte Runs ×
    günstigster Preis pro Run eines gleich- oder besserwertigen öffentlichen
    Einzel-BPC-Vertrags am Main Hub.
  - Eigene BPO (bereits vorhanden) ohne Umlage: weiterhin 0 ISK.
  - Eingetragene Umlage hat Vorrang; ohne passenden BPC-Vertrag bleibt die
    Quelle ungeklärt. Der BPO-Kaufpreis bleibt als Kapitalbedarf sichtbar.
- **Ersetzt:** die Regel, dass ein BPO-Kauf immer eine eingetragene Umlage
  benötigt.

## 30.10.2026 – Feste Blueprint-Quelle im Planer

- **Anlass:** Der Planer soll möglichst automatisch den kostengünstigsten Weg
  wählen. Bisher galt BPC am Ort vor BPO und danach eigene Blueprints an anderen
  Orten.
- **Entscheidung (Eigentümer):** Feste Reihenfolge: eigene BPO am Produktionsort,
  eigene BPC am Produktionsort mit Rest aus BPC-Verträgen, BPC-Vertrag mit den
  niedrigsten Material- plus Vertragskosten, dann BPO-Vertrag, Markt-BPO, Loyalty
  Store, manuelle externe BPC. Eigene Blueprints an anderen Orten bleiben nur
  manuell wählbar.
- **Umsetzungsregel:** Fehlt für einen Vertragsvergleich ein Materialwert, bleibt
  die Quelle ungeklärt. Der Vergleich rechnet Materialien ab Anlage, also
  einschließlich Transportanteil.
- **Ersetzt:** die bisherige Prioritätskette der Blueprint-Empfehlung.
- **Noch offen:** Einkaufsorte, automatische Übernahme und neue Oberfläche
  folgen in den Prompts 2 bis 4 der Reihe.

## 30.10.2026 – Einkaufsorte im Planer

- **Entscheidung (Eigentümer):** Mehrfachauswahl im Planer vor der Berechnung; zur
  Wahl stehen nur Märkte mit konfigurierter Strecke (Main, Home, Coalition). Je
  Material gewinnt der billigste Ort einschließlich Transport, bei fehlender
  Tiefe wird aufgeteilt. Unbekannte Strecke: Ort entfällt mit Hinweis. Home Hub:
  Transport 0 mit Hinweis.
- **Ersetzt:** „Plankosten nur am Main Hub“.
- **Umsetzungsregeln:** Ohne Wahl gilt der Main Hub. Komprimiertes Erz bleibt am
  Main Hub und entfällt, wenn er abgewählt ist. Eine Strecke mit eigenem Jump
  Freighter hat keine Kurierpreise und gilt als unbekannt. Das Feld
  `purchaseLocation` der Materialwahl steuert den Einkauf nicht mehr; maßgeblich
  sind die `purchaseAllocations` des Plans.

## 30.10.2026 – Automatik im Planer

- **Entscheidung (Eigentümer):** Der Planer rechnet bei Änderungen selbst und
  übernimmt Bauen oder Kaufen und Blueprints. Manuelle Eingriffe bleiben und sind
  zurücksetzbar. Ein gespeicherter Plan wird beim Öffnen nicht neu gerechnet.
- **Ersetzt:** „Baubar heißt Bauen ohne Übernahme“ im Planer. Handel und Chancen
  behalten ihre Regeln (`automaticSupply` nur im Planer).
- **Umsetzungsregeln:** Neue Entwurfswerte `planner.manual-decisions.draft.v1` und
  `planner.blueprint-supply-draft.v3`. Der neue Schlüssel enthält nur echte Übergaben;
  der alte v2-Entwurf mischte sie mit automatischen Quellen und wird nicht mehr
  gelesen. Eine dort noch offene Übergabe muss neu angestoßen werden.

## 30.10.2026 – Oberfläche des Planers

- **Entscheidung (Eigentümer):** Aufbau Einkaufsorte, Item, Ergebnis, Einkaufsliste je
  Ort, Aufträge, aufklappbare Details. „Berechnen“ als Pflichtschritt und die
  Übernahmeknöpfe entfallen.
- **Umsetzungsregeln:** „Jetzt neu berechnen“ bleibt für frische Preise. Zielmarkt und
  Warnungen bleiben außerhalb der Details, weil sie das Ergebnis erklären.
- **Abweichung:** Der Hinweis nennt nur SDE-Katalog und Main Hub. Eine fehlende Anlage
  gibt es nicht, weil die Produktionsbasis immer eine Standardanlage anlegt.

## 31.10.2026 – Planer rechnet nur auf Klick

- **Entscheidung (Eigentümer):** Der Planer rechnet erst, wenn „Berechnen“ angeklickt
  wird. Bauen oder Kaufen und Blueprints wählt die Rechnung weiter selbst.
- **Ersetzt:** „Rechnet bei jeder Änderung neu“ und „Berechnen entfällt als Pflichtschritt“
  aus den Einträgen vom 30.10.2026.

## 31.10.2026 – Gekaufte Reaktionsformeln

- **Auftrag (Eigentümer):** Fehlende Formeln ermitteln und die Automatik danach bauen.
- **Befund:** Gekaufte BPOs wurden nur über ersetzte BPC-Runs bewertet. Formeln haben
  keine BPC-Verträge, sie blieben daher ohne Kosten und hielten Gesamtkosten und Gewinn
  offen. NPC-Orders liegen außerhalb von Jita 4-4, dort wurde nur der Hub gelesen.
- **Entscheidung (Eigentümer):** Formelkosten kommen nur aus der NPC-Sell-Order und sind
  einmalig; ist die Formel vorhanden, kommen keine weiteren Kosten dazu.
- **Umsetzungsregeln:** NPC-Order heißt 365 Tage Laufzeit (ESI nennt keinen Verkäufer).
  „Vorhanden“ heißt am Produktionsort oder am Main Hub, weil die Formel von dort mit den
  Materialien mitgeht (Eigentümer). Dafür gibt es einen Listenhinweis und Transportkosten
  nach Volumen und Collateral; als Collateral dient der NPC-Preis, sonst der
  ESI-Durchschnittspreis (31.10.2026: bei 19 Formeln 10 bzw. 15 Mio. ISK wie die NPC-Orders);
  ohne beide bleibt der Transport mit Warnung außerhalb der Kosten. Formeln an anderen Orten zählen nicht
  automatisch. Ohne NPC-Order wird das Produkt gekauft.

## 31.10.2026: Lagerbewertung und Verkauf je Produkt

Entscheidungen des Eigentümers:

1. Das Lager wird voll verbraucht. Reicht die Markttiefe nicht, wird der Verbrauch mit den günstigsten Orders von Main und Home Hub zusammen bewertet.
2. Reichen beide nicht, gilt die günstigere Produktion aus Rohstoffen oder der Kauf von Zwischenprodukten.
3. Mit und ohne Lager kostet ein Auftrag gleich viel: Lagerwert = Kosten ohne Lager − noch anfallende Kosten. Das ist eine reguläre Bewertung und darf als Zielmarkt vorgeschlagen werden. Der Einzelwert aus Marktpreis und Versorgungskette bleibt Gewichtung und Rückfall. Das ersetzt zwei zuvor am selben Tag getroffene Regeln (Kettenwert nur als Schätzung, günstigerer Wert je Material); Anlass waren der Vergleich mit Ravworks und die 196 Mio. ISK Abweichung der Ark zwischen beiden Rechnungen.
4. Verkaufsort und Allianzpreis gelten je Produkt, dazu kommt eine Gesamtsumme.
5. Gemeinsame Kosten werden nach Verursachung verteilt.
6. In einem Plan mit mehreren Produkten zeigt ein Produkt ohne Zielmarkt in der Produktionsübersicht keinen Vorschlagspreis und keinen erwarteten Gewinn.
7. Der Haken „Vollständig verkauft“ setzt bei einer Teilabnahme der Allianz die abgenommene Menge; das Feld „Verkauft“ bleibt bis zur produzierten Menge frei.

Im freigegebenen Plan festgelegt: Der Einkauf folgt weiter den gewählten Einkaufsorten, und bereits erfasste Zeilen der Produktionsübersicht bleiben unverändert.

## 31.10.2026: Planer in Schritten, Rentabilität und Sammelproduktion

Entscheidungen des Eigentümers (Skizze und Rückfragen):

1. Der Planer ist in Schritte mit Schrittleiste geteilt, sichtbar ist nur der aktuelle Schritt: Einstellungen, Produkte, Lager, Kosten, Anpassen, Einkauf, Bauaufträge, Verkauf.
2. Die Rentabilität wird schon im Kostenschritt gegen die Verkaufsszenarien geprüft. Ist ein Plan nicht rentabel, warnt der Planer und der Benutzer entscheidet.
3. Mehrere verschiedene Produkte laufen als **Sammelproduktion** mit gemeinsamer Rechnung und einer Tabelle je Produkt; unrentable Produkte lassen sich entfernen.
4. Verkauf auswählen und dann in der Produktionsübersicht vermerken.

Im freigegebenen Plan festgelegt: Rentabel heißt endgültiger Gewinn über 0; ohne endgültigen Wert ist das Ergebnis „nicht prüfbar“ und verlangt ebenfalls eine Entscheidung. Die Entscheidung gilt nur für die jeweilige Berechnung. Lager = Nein rechnet ohne jeden Bestand. Vermerken ist gesperrt, solange der Plan veraltet ist oder ein Zielmarkt fehlt. Historische Pläne behalten die Gesamtansicht. Rechenregeln bleiben unverändert.

Entscheidung des Eigentümers zum manuellen Bestand: Eine manuelle Liste ersetzt das normale Lager, der Produktionsablauf bleibt derselbe wie beim Planen mit Lager. Bisher rechnete die Blueprint-Auflösung trotz Liste mit dem echten Lager; sie nutzt jetzt ebenfalls die Liste. Eigene BPO/BPC bleiben nutzbar, weil die Liste nur Mengen enthält (bestätigt vom Eigentümer). Im Auftrag festgelegt: Mengenziele des Lagers gelten für die Liste nicht.

## 31.10.2026: Verkaufswahl je Produkt im Kostenschritt

Entscheidungen des Eigentümers nach seinem ersten Test des Schrittplaners:

1. Die Tabelle in Schritt 4 zeigt je Produkt eine Zeile mit Kosten und bestem Verkauf; schlechtere Szenarien stehen nur im Auswahlmenü.
2. Produktionszwischensumme, Produktionskosten inklusive Lieferung und Kosten pro Item gelten bei mehreren Produkten je Produkt. Materialbeschaffung, Lagerverbrauch, BPC/BPO, Installation und Lieferung bleiben Gesamtwerte.
3. Der beste Verkauf ist als Vorschlag vorgewählt und änderbar.
4. Die Rentabilitätswarnung hängt am gewählten Verkauf. Das ändert die Regel vom selben Tag, die auf den besten möglichen Verkauf abstellte.
5. Schritt 8 bleibt Übersicht mit Szenario-Details und derselben, dort ebenfalls änderbaren Wahl.
6. Eigene Blueprints mit freien Runs müssen genutzt werden; die Warnung zu fehlenden Runs darf nur bei wirklich fehlenden Runs erscheinen.

Da der Eigentümer bei der Frage keine Präferenz angab, festgelegt: Gewählt wird Markt und Szenario, weil sonst der angezeigte Verkauf von dem abweichen könnte, was die Produktionsübersicht vermerkt. Eine Wahl ohne Szenario, also alle bestehenden Pläne und Zeilen, bleibt beim eingestellten Verkauf. „Trotzdem produzieren“ gilt für die Berechnung und die gesehenen Verkäufe samt Gewinn. Eingaben werden nie automatisch korrigiert; ein unbekannter Name wird nur gemeldet.

## 01.11.2026: Schritt 4 entscheidet, Schritt 8 schließt ab

Entscheidungen des Eigentümers nach dem Lauf mit Ark, Nomad und Rhea:

1. Schritt 8 ist nur noch der Abschluss: Zusammenfassung und Erfassen. Das ersetzt Punkt 5 der Entscheidung vom 31.10.2026. Die Details aller Verkaufswege stehen zugeklappt in Schritt 4.
2. Die Allianzeingabe wird eine Tabelle mit einer Zeile je Produkt, immer für alle Produkte. **Übernehmen** wählt den Allianzmarkt.
3. Einheiten sind mit der produzierten Menge vorausgefüllt, haben einen Zähler mit Pfeilen und können nicht größer als geplant eingegeben werden. Die Gebühr ist mit 2 % als überschreibbare Annahme vorausgefüllt.
4. Das Verkaufsmenü nennt geschlossen nur den Verkauf; der Gewinn steht in der Tabelle und im geöffneten Menü.
5. Warnungen stehen auf Deutsch, Fach- und EVE-Begriffe bleiben englisch. Die Warnungen zum Public-Contracts-Index und zu großen Produkten für Kurieraufträge erscheinen nur, wenn ein gewählter Verkauf betroffen ist.
6. Schritt 6 bekommt eine Gesamtliste aus fehlenden Items und Lagerverbrauch, ein Multibuy je Hub mit den dort günstigen Items. Die Wiederauffüllliste zieht von Schritt 5 nach Schritt 6.

Vom Eigentümer beauftragte Werteprüfung am gespeicherten Plan, nur lesend: Gesamtsummen stimmen; der EIV entspricht auf den ISK genau der Formel aus SDE und CCP-Adjusted-Prices. Das belegt die Rechnung, nicht die Gleichheit mit dem Marktwert: Die Adjusted Prices der Capital-Komponenten weichen stark vom Markt ab (etwa Faktor 0,03 bis 3,4), daher unterscheiden sich die Jobkosten der drei Schiffe viel stärker als ihr Materialwert. Der Abgleich mit dem EVE-Jobfenster durch den Eigentümer bestätigt die Jobkosten bis auf 0,0343 % (siehe `Documentation/ACCEPTANCE.md`). Korrigiert, ohne Änderung der Plansummen:

- Automatisch ermittelte Blueprint-Kosten trugen eine zufällige `requestID` und fielen deshalb auf den Materialanteil zurück. Sie folgen nun der gebauten Menge. Die dokumentierte Regel „beim nutzenden Produkt“ gilt damit erstmals tatsächlich.
- Die Lieferung wurde auch auf am Home Hub gekaufte Items verteilt. Sie folgt nun der Fracht der Kurierverträge.
- Kosten und Mindestpreis der Tabelle enthalten nun den Transport des gewählten Verkaufs.

Von Claude festgelegt, weil eine neutrale Verteilung die Rechenregel ändern würde: Lagerbestand geht weiter zuerst an die obere Produktzeile. Die Summe bleibt gleich, die Aufteilung hängt von der Reihenfolge ab, und Schritt 4 weist darauf hin. Das Allianzfeld des Einzelplans verliert das automatische Übernehmen beim Tippen zugunsten der einen Tabelle.

## 01.11.2026: Jobdauer mit Produktionscharakter und Implantaten

Entscheidungen des Eigentümers: Die Jobdauer berücksichtigt Charakter-Skills und Implantate. Der Charakter wird vor dem Berechnen in Schritt 3 gewählt, die Implantate werden manuell je Charakter eingestellt und nicht aus ESI gelesen.

Die Faktoren stammen aus den SDE-Effekten der Skills und Implantate. Für Ark, Nomad und Rhea ergeben Basiszeit, TE, Anlage, Industry V, Advanced Industry V und die zwei Science-Skills auf V genau die 861.105 Sekunden des EVE-Jobfensters.

Von Claude festgelegt: Ein Charakter gilt für alle Tätigkeiten des Plans, also auch dann, wenn der Zeitplan Slots mehrerer Charaktere nutzt. Eine Zuordnung je Slot wäre genauer, wurde aber nicht gewählt, weil der Eigentümer einen Charakter für die Produktion auswählen will. Vorbelegt ist der erste für Industrie aktivierte Charakter.

## 01.11.2026: Charakter je Produkt und Produzenten je Standort

Entscheidungen des Eigentümers, sie ersetzen den einen Produktionscharakter vom selben Tag:

1. Schritt 3 zeigt eine Tabelle der Produkte mit dem Charakter je Produkt, die Wahl wird gemerkt.
2. In den Industrieeinstellungen legt man je Struktur die Produzenten fest, ähnlich wie beim Refiner. Nur sie stehen im Plan zur Wahl.
3. Zwischenprodukte folgen dem Endprodukt, wenn dessen Charakter am jeweiligen Standort produziert, sonst gilt der erste Produzent des Standorts. Bei gemeinsamen Bauteilen zählt die oberste Zeile.

Von Claude festgelegt: Mehrere Zeilen desselben Produkts haben eine Tabellenzeile, weil der Planer sie zu einem Auftrag zusammenfasst. Erster Produzent heißt alphabetisch erster. Ohne Produzenten-Auswahl stehen alle Charaktere zur Wahl. Die gemerkte Wahl bleibt beim Zurücksetzen erhalten. Die Slot-Verteilung im Zeitplan bleibt unverändert.

## 01.11.2026: Charaktere und Implantate je Standort und Tätigkeit

Entscheidungen des Eigentümers, sie ersetzen die Produzentenliste je Struktur, die Implantate je Charakter und die unveränderte Slot-Verteilung vom selben Tag:

1. Implantate gelten je Standort, wie beim Refiner. Die Auswahl bei den Industrie-Charakteren entfällt.
2. Jeder Standort hat eine eigene Liste je Tätigkeit: Fertigung, Reaktionen sowie Kopieren und Forschung, jeweils nur wenn er das kann.
3. Bei Reaktionen steht ein Hinweis statt einer Auswahl, weil die SDE kein Implantat enthält, das sie verkürzt (geprüft in SDE-Build 3632936).
4. Der Zeitplan nutzt nur die Slots der am Standort festgelegten Charaktere. Ohne Festlegung gilt die bisherige Regel.

Von Claude festgelegt: Ein Haken allein schaltet keine Slots frei, die bleiben bei „Für Industrie verwenden“; ein festgelegter, nicht aktivierter Charakter wird in den Einstellungen markiert, und fehlen dem Standort dadurch alle Slots, warnt der Plan. Vorhandene Implantate werden beim Laden an jeden Standort kopiert, an dem der Charakter die passende Tätigkeit ausführen darf, ohne dortige Werte zu überschreiben. Eine alte Produzentenliste gilt für Fertigung, bei einem reinen Reaktionsstandort für Reaktionen. Auch die Aufteilung in Teilaufträge zählt nur die Slots der Festgelegten.

## 01.11.2026: Vergleichsmärkte als Einkaufsorte mit eigenem Transportweg

Entscheidungen des Eigentümers, sie erweitern die Einkaufsorte vom 30.10.2026:

1. Zur Wahl stehen die Hubs und die Vergleichsmärkte, nicht alle eingetragenen Märkte.
2. Der Transportweg jedes Vergleichsmarkts zum Home Hub wird in den Einstellungen festgelegt und berechnet.
3. Die Märkte gelten nur für den Einkauf, nicht als Verkaufsweg.

Von Claude festgelegt: Der Weg steht in den Logistik-Einstellungen und bietet Profile Courier oder Jump Freighter Service. Ein eigener Jump Freighter fehlt, weil Einkäufe bisher auch auf Hub-Strecken nicht mit ihm rechnen. Standard ist „Nicht festgelegt“, kein stiller Courier-Preis: Der Markt entfällt dann wie jeder Ort ohne Preis mit sichtbarer Warnung. Schritt 1 zeigt den fehlenden Weg mit Sprung in die Logistik. Ein Vergleichsmarkt am Ort eines Hubs erscheint nicht doppelt.

## 02.11.2026: Eigene Sell-Order – Planer zum besten Sell, Handel einen Preisschritt darunter

Entscheidung des Eigentümers aus der [App-Analyse](../ANALYSE_2026-11-02.md) (P-L4): Der Unterschied bleibt bewusst bestehen.

1. Planer und Hub-Chancen setzen den eingestellten Verkauf (eigene Sell-Order) zum niedrigsten aktiven Sell-Preis ohne Preisschritt an (Planer: `MarketPriceEngine`, Szenario `listedSale`; Hub-Chancen: bester Sell der Chancenrechnung).
2. Handel, die Vorbefüllung des Handelslogbuchs und der Lagerverkauf-Abgleich setzen die eigene Sell-Order einen gültigen Preisschritt unter den besten Sell (`MarketPriceTick.nextBelow`).
3. Dasselbe Item am selben Hub kann deshalb im Planer einen etwas höheren Verkaufserlös zeigen als im Handel. Rechenregeln ändern sich durch diese Entscheidung nicht.

## 04.11.2026: ESI-Parallelität – zwölf gleichzeitige Anfragen, automatische bleiben bei zwei

Entscheidung des Eigentümers aus der [App-Analyse](../ANALYSE_2026-11-02.md) (Prompt A5b).

1. Der gemeinsame `ESIRequestCoordinator` lässt höchstens zwölf HTTP-Anfragen gleichzeitig zu (vorher sechs). Automatische Arbeit belegt davon weiter höchstens zwei.
2. Die engeren Grenzen einzelner Dienste bleiben unverändert, etwa sechs Typabfragen je Marktabzug (`TradeHubMarketService`) und vier Seiten je mehrseitigem Abruf.
3. Grundlage: CCP nennt keine Höchstzahl gleichzeitiger Anfragen. Die Zahl der Anfragen ändert sich nicht, nur ihr zeitlicher Abstand. Fehlerlimit, Bucket-Limits, 420/429-Pausen und Cache-Regeln gelten unverändert.
4. Steigen in der Messung 420-, 429- oder 5xx-Antworten, wird auf sechs zurückgestellt. Messergebnis: [App-Analyse, Abschnitt 14](../ANALYSE_2026-11-02.md).
5. Gemessen am 05.11.2026: Das erste Laden im ersten Planer-Klick dauerte 5,0 s statt 14,3 s mit sechs am Vortag (8,4 s in A3); keine 4xx, 420 oder 429 im Klick. Die Grenze bleibt bei zwölf.

## 05.11.2026: Home- und Coalition-Hub-Scan laufen gleichzeitig

Entscheidung des Eigentümers aus der [App-Analyse](../ANALYSE_2026-11-02.md) (Prompt A6, G10).

1. Im Main-Hub-Scan starten Home- und Coalition-Analyse nach der Main-Analyse gleichzeitig (`SecondaryHubScan`), statt Coalition erst nach Home.
2. Grundlage: Jede Rolle hat eigenen Zustand, eigene Nachfrage-, Snapshot- und Bestandsdateien. Coalition braucht vom Home Hub nur dessen Konfiguration als Transport-Startpunkt. Der frühere Grund für die Reihenfolge, die Token-Erneuerung ohne Single-Flight, ist seit dem 23.10.2026 behoben.
3. Ein Abbruch beendet beide. Automatische Scans teilen sich weiter höchstens zwei automatische ESI-Anfragen.
4. Einzige sichtbare Abweichung: Schlägt das Speichern eines Bestandspunkts fehl, zeigt die gemeinsame Bestandsmeldung den Stand der zuletzt fertigen Rolle; vorher überschrieb Coalition stets Home.

## 07.11.2026: Oberflächenstil „New Eden HUD“ neben „Klassisch“

Entscheidungen des Eigentümers, Plan: [DESIGN_HUD_2026-11-07.md](../DESIGN_HUD_2026-11-07.md) (Prompt D1).

1. „Klassisch“ bleibt als gleichwertige Alternative vollständig erhalten. Die Auswahl „Oberflächenstil“ steht in den Allgemeinen Einstellungen (Panel „Farben“, über dem Farbschema) unter dem neuen Schlüssel `app.appearance.interface-style`. Standard ist „Klassisch“, bis D8 abgenommen ist; bestehende Einstellungen bleiben in jedem Fall erhalten.
2. „New Eden HUD“ läuft immer dunkel. Die Farbschema-Auswahl bleibt sichtbar, ist bei HUD gesperrt und zeigt den Hinweis „New Eden HUD ist immer dunkel“. Der gespeicherte Farbschema-Wert bleibt unverändert und gilt wieder in „Klassisch“.
3. Der gemeinsame Panel-Baustein deckt genau zwei heutige Varianten ab: A, das gemeinsame `Panel` mit Schatten, und B, handgebaute Panels mit gleicher Fläche und gleichem Rahmen ohne Schatten. Kleine Karten (Radius 6), Unterkarten auf `elevated`, Sonderformen (Handel mit Verlaufsleiste, schwebendes Planer-Info-Panel, Warnkarte) sowie Tabellenköpfe und -zellen bleiben in beiden Stilen unverändert, bis ein späterer D-Schritt sie ausdrücklich behandelt.
4. Im HUD bleiben Fläche, Rahmen, Radius und Schatten je Variante wie heute; hinzu kommen nur Eckwinkel und Titel-Raute.
5. Das bestehende `Panel` nutzt den Baustein schon ab D1. Ansichtsdateien bleiben dafür unberührt, „Klassisch“ zeichnet unverändert.

Von Claude festgelegt: Unter der Auswahl steht ein kurzer Satz zu beiden Stilen; der HUD-Hinweis nennt zusätzlich, dass das gewählte Farbschema gespeichert bleibt. Die Platzierung im Panel „Farben“ hat der Eigentümer nicht ausdrücklich bestätigt.

## 07.11.2026: HUD-Rahmen – Seitenkopf als Bereichszeile, macOS-Auswahl bleibt

Entscheidungen des Eigentümers zu Prompt D2 aus [DESIGN_HUD_2026-11-07.md](../DESIGN_HUD_2026-11-07.md).

1. Der Seitenkopf im HUD ist wie auf den Boards eine Bereichszeile mit 6-pt-Raute direkt über dem vorhandenen Titel (z. B. „◆ ÜBERSICHT“ über „Dashboard“), keine eigene Kopfzeile „Bereich › Ansicht“. In „Klassisch“ erscheint sie nicht.
2. Die Bereichszeile kommt schon in D2 in alle Ansichten. Alle 19 Bereiche haben heute einen Titel; Daten & Einstellungen zeigt sie über dem Titel jeder Unterseite.
3. Die Auswahl in der Seitenleiste behält die macOS-Markierung. Die cyanfarbene Markierung der Boards wird nicht übernommen.
4. Farbschema-Fehler sofort beheben: Nach HUD → „Klassisch“ und schon vorher nach Dunkel → System blieb die App bis zum Neustart dunkel, weil SwiftUIs `preferredColorScheme` auf macOS eine erzwungene Darstellung bei `nil` nicht zurücksetzt. Das Farbschema wird deshalb über `NSApp.appearance` gesetzt (`AppAppearanceApplier`): Hell → Aqua, Dunkel und HUD → Dark Aqua, System → keine Vorgabe.

Von Claude festgelegt: Die Gruppen und ihre Reihenfolge stehen in `NavigationGroup` (`ContentView.swift`); innerhalb einer Gruppe gilt die bisherige Reihenfolge, sie entspricht dem Plan. Die Symbole bleiben SF Symbols statt der Board-Linienicons. Gruppentitel nutzen den Stil der Panel-Titel ohne Raute; Einzug und Abstände der Gruppentitel bestimmt die macOS-Seitenleiste.

## 07.11.2026: HUD-Übersicht – App-Anordnung und App-Texte bleiben

Entscheidungen des Eigentümers zu Prompt D3 aus [DESIGN_HUD_2026-11-07.md](../DESIGN_HUD_2026-11-07.md).

1. Dashboard: Die Anordnung des Boards `Main.dc.html` (Kennzahlenreihe, Jobliste, Wallets, Nettowert-Verlauf, Main-Hub-Chancen Top 5, „ESI aktuell“ und Aktualisieren im Kopf) wird nicht übernommen. Abschnitte, Panels, Reihenfolge und Texte der App bleiben.
2. Nettowert: Die App-Texte „Bekannter Nettowert“ bzw. „Gesamtnettowert“ und die Änderung ohne Zusatz bleiben; „· heute“ und „ggü. gestern“ aus dem Board entfallen, weil die vorherige Momentaufnahme nicht von gestern sein muss.
3. Nettowert: „EVE-Typen ohne Preis“ wird kein eigener Block in der Summenkarte; Hinweis in der Bestandteil-Karte und Popover bleiben.

Von Claude festgelegt: Die Raute vor Panel-Titel und Bereichszeile sitzt als Overlay vor dem Text, damit Grundlinien-Ausrichtungen neben dem Titel im HUD erhalten bleiben (optisch wie zuvor).

## 07.11.2026: HUD-Planer – App-Aufbau bleibt, Info-Panel mit Eckwinkeln

Entscheidungen des Eigentümers zu Prompt D4 aus [DESIGN_HUD_2026-11-07.md](../DESIGN_HUD_2026-11-07.md).

1. Der Aufbau des Boards `Planer.dc.html` (Auftrag, Ergebnis, Produktionsbaum, Verkaufswege, Titel „Planer“, Preisstatus und „In Produktionsübersicht übernehmen“ im Kopf) wird nicht übernommen. Assistent mit Schritten 1–8, Texte und Knöpfe der App bleiben.
2. Das Info-Panel „So rechnet der Planer“ (Sonderform) bekommt im HUD die Eckwinkel; Fläche, Rahmen und Schatten bleiben. Erklärkarte mit Amber-Rahmen und Schrittkästchen bleiben unverändert. In „Klassisch“ ändert sich nichts.

## 07.11.2026: HUD-Industrie und Chancen – App-Anordnung bleibt, Eckwinkel an Sonderflächen

Entscheidungen des Eigentümers zu Prompt D5 aus [DESIGN_HUD_2026-11-07.md](../DESIGN_HUD_2026-11-07.md).

1. Die Anordnung der Boards `Reaktionen.dc.html`, `Bauplaene.dc.html`, `Produktion.dc.html` und `Chancen.dc.html` wird nicht übernommen. Anordnung, Spalten und Texte der App bleiben, auch die Kennzahlkarten der Reaktionen, die Hinweiszeilen der Produktionsübersicht sowie Filterdeck, Analysegrundlage und Rechner der Hub-Chancen.
2. Hub-Chancen (eine Ansicht für Main, Home und Coalition Hub): Filterdeck und Analysegrundlage (kleine Karten, Radius 6) und der Rechner (Radius 2, Akzent-Kopfleiste) behalten Form, Radius und Kopfleiste. Im HUD kommen Eckwinkel dazu, die dem jeweiligen Radius folgen.
3. Baupläne: Suche, BPO/BPC-Filter und Liste bleiben ohne Panel; die Geometrie ist in beiden Stilen gleich.
4. Produktionsübersicht: Der mit der Akzentfarbe gefüllte Tabellenkopf bleibt in beiden Stilen; nur der Tabellenrahmen nutzt den Baustein.

Von Claude festgelegt: Die Kennzahlkarten der Reaktionen und der Tabellenrahmen der Produktionsübersicht (Variante B) zeichnen über `nexusPanelSurface(.flat)`. Die Ergebniszeilen der Reaktionen (Unterkarten auf `elevated`) bleiben wie im Board ohne Eckwinkel.

## 07.11.2026: HUD-Markt I – App-Anordnung bleibt, Eckwinkel an Handelskacheln

Entscheidungen des Eigentümers zu Prompt D6 aus [DESIGN_HUD_2026-11-07.md](../DESIGN_HUD_2026-11-07.md).

1. Die Anordnung der Boards `Handel.dc.html`, `Logbuch.dc.html`, `Marktbestand.dc.html` und `Lagerverkauf.dc.html` wird nicht übernommen. Anordnung, Sheets (Item-Verlauf des Marktbestands, Logbuch-Editor), Spalten, Texte, sortierbare Tabellenköpfe und der Zeilen-Cache aus A4 bleiben.
2. Handel: Die Handelskacheln (Sonderform: Panel-Fläche mit Radius 10 ohne Rahmen und Schatten, oben 3-pt-Verlauf) behalten Fläche, Verlaufsbalken und Titel. Im HUD kommen Eckwinkel dazu.
3. Marktbestand: Hub-Auswahl, Suche, Marktgruppe, Tabelle und das Item-Verlauf-Sheet bleiben ohne Panels; die Geometrie ist in beiden Stilen gleich.

Von Claude festgelegt: Handelslogbuch und Lagerverkauf-Abgleich nutzten bereits ausschließlich `Panel` und bleiben unverändert; der Logbuch-Editor bleibt ein natives Formular-Sheet.

## 07.11.2026: HUD-Markt II und Assets – App-Anordnung bleibt, Listenkarten ohne Eckwinkel, Export unverändert

Entscheidungen des Eigentümers zu Prompt D7 aus [DESIGN_HUD_2026-11-07.md](../DESIGN_HUD_2026-11-07.md).

1. Die Anordnung der Boards `Vertraege.dc.html`, `Moonkauf.dc.html`, `Mineralkauf.dc.html`, `Gegenstaende.dc.html` und `Lager.dc.html` wird nicht übernommen. Anordnung, Dialoge (macOS-Sichern-Dialog statt Board-Exportdialog), Spalten, Texte und Sortierung der App bleiben.
2. Karten in Listen – Ergebniskarten der öffentlichen Verträge und Standortkarten in Alle Gegenstände/Lager – bleiben in beiden Stilen wie bisher und bekommen keine Eckwinkel. Eckwinkel tragen nur Panels.
3. Das aufklappbare Panel „ESI-sichere Synchronisierung“ nutzt den Baustein und den Panel-Titel; im HUD stehen Eckwinkel und, wie bei allen Panel-Titeln, eine Raute (das Board zeigt dort keine).
4. Der PNG-Export der Moon-/Mineralien-Kaufanalyse liefert in beiden Stilen und jedem Farbschema dasselbe dunkle Bild im heutigen Aussehen, ohne HUD-Elemente.

Von Claude festgelegt: Die Warnkarte zum Erstimport der Verträge (Sonderform mit rotem Rahmen) bleibt wie im Board ohne Eckwinkel. Der Export rendert über `MaterialPurchaseImageExportRenderer` und setzt dort ausdrücklich den Stil „Klassisch“.

## 07.11.2026: HUD-Abschluss – Einstellungen unverändert, „Klassisch“ bleibt Standard

Entscheidungen des Eigentümers zu Prompt D8 aus [DESIGN_HUD_2026-11-07.md](../DESIGN_HUD_2026-11-07.md).

1. Daten & Einstellungen: Alle sechs Unterseiten nutzen bereits den Panel-Baustein. Navigationsleiste, Unterkarten (Transportstrecken, Routen, Aktivitätssysteme, Strukturen) und kleine Karten (Servicemodule, Rigs) bleiben in beiden Stilen gleich.
2. „Klassisch“ bleibt Standard für neue Installationen. Keine Migration; über den Standard wird nach der Abnahme mit echten Daten neu entschieden.

## 07.11.2026: Market Browser vollständig entfernt

Entscheidung des Eigentümers nach der Nutzungsprüfung vom 07.11.2026 (Stufe A und B).

1. App: `MarketBrowserView` war seit dem 26.09.2026 (`4020a14`) nirgends mehr eingebunden. Ansicht, Sortierspalten `MarketOrderSortColumn`, die zugehörigen `RuntimeState`-Teile (Browser-Zustand, Abruf, Strukturnamen-Auflösung, `searchMarketTypes`) und 47 nur dort genutzte Übersetzungsschlüssel je Sprache sind entfernt.
2. Core: `MarketBrowserService` sowie `MarketBrowserOrder`, `MarketBrowserRegionFailure`, `MarketBrowserSummary`, `MarketBrowserSnapshot` und `MarketBrowserFilter` sind entfernt. Damit entfällt die nur dort genutzte Rechenregel `eve-tycoon-five-percent-2026-08-01`; vier Tests, die nur diese Teile prüften, sind entfernt.
3. Bleibt: `MarketSecurityBand` nur noch als Hülle für `eveDisplayStatus` (genutzt in den Profilen) mit dessen Rundungstest; die nur vom Filter genutzte Einteilung `resolved` samt Fällen ist entfernt (Nachtrag auf Eigentümerwunsch). `ManufacturingOpportunitiesView` in derselben Datei ist unverändert.

## 07.11.2026: Planer ohne Umschalter Einzel-/Sammelproduktion

Entscheidung des Eigentümers: Die Unterscheidung ist überflüssig, weil Ablauf und Rechnung für ein und für mehrere Produkte gleich sind. Das ersetzt den Umschalter aus Punkt 3 der Entscheidung „Planer in Schritten, Rentabilität und Sammelproduktion“ vom 31.10.2026. Gemeinsame Rechnung, Tabelle je Produkt und Entfernen bleiben.

1. Befund: `PlannerProductionMode` sperrte nur in Schritt 2 „Weiter“, wenn bei Einzelproduktion mehrere Produkte eingegeben waren. Die Rechnung erhielt nur den Eingabetext; Schritt 4 bis 8 richten sich nach der Zahl der Produkte im Plan.
2. Schritt 2 nimmt ein oder mehrere Produkte an. Umschalter, Hinweis „Zur Sammelproduktion wechseln“, das Enum und sein Test sind entfernt. Rechenregeln unverändert.
3. Von Claude festgelegt: Der UserDefaults-Schlüssel `planner.production-mode` wird nicht mehr gelesen, aber weder gelöscht noch umbenannt. Ein gespeicherter Wert bleibt wirkungslos liegen.

## 07.11.2026: Dashboard nach Board „Main.dc.html“ – ersetzt D3 Nr. 1

Entscheidungen des Eigentümers, Plan: [DASHBOARD_BOARD_2026-11-07.md](../DASHBOARD_BOARD_2026-11-07.md).

1. Das Board `Main.dc.html` wird die grundlegende Anordnung des Dashboards, in „Klassisch“ und „New Eden HUD“; HUD-Akzente nur im HUD. Das ersetzt Nr. 1 der Entscheidung „HUD-Übersicht – App-Anordnung und App-Texte bleiben“ (D3). Nr. 2 und 3 dort (Nettowert-Ansicht) gelten weiter. „Klassisch“ bleibt Standard.
2. Alle heutigen Dashboard-Funktionen bleiben. App-Panels ohne Board-Gegenstück kommen ins Board-Raster, Reihenfolge „Industrie zuerst“: Top 5 nach Materialwert | negative Reaktionen, Mineralpreise, Moon- | Mineralien-Kauf. Die Kapazität je Aktivität wird aufklappbar unter der Kennzahlenreihe (DB4).
3. „Bereit zur Auslieferung“ und „Nächste 48 Stunden“ werden die Liste „Industriejobs · bereit und bevorstehend“: erst bereite Jobs nach Endzeit, dann laufende mit Ende in 48 Stunden nach Endzeit; fünf Zeilen plus „Alle anzeigen“; Zeileninhalt wie bisher.
4. Board-Panels tragen Board-Titel, der Untertitel kommt aus dem Board; übrige Panels und Hinweise behalten App-Texte. Die drei Abschnittsüberschriften entfallen.
5. Neu aus dem Board: Kennzahlenreihe; Seitenkopf mit ESI-Status über Charakter-Sync, Wallets, Nettowert sowie Moon-, Mineralien- und Reaktionsanalyse und „Alles aktualisieren“, das auch diese drei Analysen aktualisiert; Main-Hub-Chancen · Top 5 nach ROI mit den gespeicherten Filtern und der Kostenrechnung der Chancen-Ansicht (Spalten Produkt, ROI, Gewinn); Nettowert-Zeitraum 7/30/90/Alle (Start 30 T, Sitzung), Veränderung = letzter minus erster bekannter Gesamtwert im Zeitraum.

Von Claude festgelegt (DB1): Panels einer Rasterzeile werden gleich hoch gezogen wie im CSS-Raster des Boards. Die Kachel „Charaktere“ der Wallets zeigt „einbezogen von gesamt“, damit die bisherige Angabe erhalten bleibt. Bis DB2 nimmt der Nettowert-Verlauf seine Zeile allein ein; bis DB4 steht „Industriekapazität“ über dem Raster.

## 07.11.2026: Dashboard DB2 – Main-Hub-Chancen · Top 5

Entscheidungen des Eigentümers zu Prompt DB2 aus [DASHBOARD_BOARD_2026-11-07.md](../DASHBOARD_BOARD_2026-11-07.md).

1. Das Dashboard rechnet die Top 5 selbst, mit denselben Funktionen wie die Main-Hub-Chancen: gespeicherte Filter, Lager, Mindestbestände, Planreservierungen, Vertrags-, LP-Store- und Erfindungsangaben, Kostenblatt. Runs, ME und TE, die man in der Ansicht je Zeile nur für die Sitzung ändert, werden nicht gespeichert und gelten im Dashboard nicht; dort gelten die Scanwerte.
2. Leerzustände: ohne Scan „Noch kein Main-Hub-Scan“ wie in der Ansicht; schließen die Filter alles aus, „Keine Chance passt zu den Filtern der Main-Hub-Chancen.“ Keine eigene Veraltet-Regel, weil die App keine kennt; die Zeit des Marktstands steht im Panel.
3. Unter dem Titel stehen Hub-Name (kopierbar) und „Aktualisiert …“ mit Datum und Uhrzeit des Marktstands, wie im Kopf der Ansicht.
4. „Gewinn“ ist die Spalte „Gewinn“ der Ansicht (Erlös minus Verkaufssteuer, Maklergebühr und Gesamtkosten), auf der auch der ROI beruht.

Von Claude festgelegt: Bleiben nach den Filtern Zeilen, aber keine mit ROI, steht „Keine sichtbare Chance hat einen verfügbaren ROI.“ statt des Filtersatzes. Die Spaltenköpfe sortieren die fünf Zeilen (Start ROI absteigend); fehlende Werte stehen aufsteigend hinten, absteigend vorn, letzter Schlüssel ist die Type-ID. Werte erscheinen im Format der Ansicht („—“ für fehlend). Die Speicherschlüssel der Filter stehen jetzt als Konstanten in `ManufacturingOpportunitySettingKey`; Werte und Schlüssel bleiben gleich.

## 07.11.2026: Dashboard DB3 – Nettowert-Zeitraum und Veränderung

Entscheidungen des Eigentümers zu Prompt DB3 aus [DASHBOARD_BOARD_2026-11-07.md](../DASHBOARD_BOARD_2026-11-07.md).

1. Die Verlaufslinien je Charakter im Dashboard folgen dem gewählten Zeitraum wie das Hauptdiagramm.
2. Ist der erste oder letzte verglichene Stand unvollständig bewertet, wird die Veränderung aus den bekannten Gesamtwerten gerechnet und gelb mit „aus bekannten Bestandteilen“ gekennzeichnet.
3. Die Veränderung steht dauerhaft im Panel „Nettowert · Verlauf“; ab DB4 zeigt sie zusätzlich die Kennzahl „Nettowert“.
4. Die Stufen der gemeinsamen Zeitraumwahl werden übersetzt: Deutsch „7 T“, „30 T“, „90 T“, „Alle“, Englisch „7D“, „30D“, „90D“, „All“. Das gilt auch in der Nettowert-Ansicht.

Von Claude festgelegt: „Unvollständig“ heißt `isComplete == false` des Stands, wie bei der Kennzeichnung „Bekannte Bestandteile“ im Dashboard. Die Prozentangabe entfällt, wenn der Ausgangswert nicht positiv ist; dann steht nur der ISK-Betrag. Eine Veränderung von genau 0 erscheint grün mit Pfeil nach oben, wie die Tagesänderung der Nettowert-Ansicht. Zeitraumwahl und Veränderung stehen in einer Zeile über der Serienwahl und rücken bei Platzmangel untereinander.

## 07.11.2026: Dashboard DB4 – Kennzahlenreihe

Entscheidungen des Eigentümers zu Prompt DB4 aus [DASHBOARD_BOARD_2026-11-07.md](../DASHBOARD_BOARD_2026-11-07.md).

1. In den Karten „Fertigungs-Slots“ und „Gemeinsame Science-Slots“ belegen laufende (auch pausierte) und fertige, noch nicht ausgelieferte Jobs einen Slot. Hauptzahl = belegt / Kapazität, darunter „N bereit · M frei“ mit frei = Kapazität − belegt. Das Aktivitätsraster bleibt bei laufenden Jobs.
2. Der Info-Knopf der Karte „Nettowert“ zeigt den vorhandenen Text „Bewertungsdetails“ als Popover; der aufklappbare Bereich im Panel bleibt.
3. Der Aufklappzustand von „Kapazität je Aktivität“ wird unter dem neuen Schlüssel `dashboard.capacity-by-activity-expanded` gespeichert, anfangs zugeklappt.
4. Die Gesamtzeile „X von Y verfügbaren Job-Slots aktiv“ mit „Unvollständig“ steht im Kopf von „Kapazität je Aktivität“, auch zugeklappt.

Von Claude festgelegt: Der Balken erscheint nur bei vollständig bekannter, positiver Kapazität; bei Teilkapazität stehen Kapazität und frei mit „≥“, ohne Kapazität „—“; frei wird nie negativ. Die Nettowert-Karte zeigt die Veränderung kurz als Prozent (ohne positiven Ausgangswert in ISK) mit „im Zeitraum“ und demselben gelben Kennzeichen wie das Panel. Die Karten heißen „Nettowert“, „Wallet“, „Fertigungs-Slots“ (vorhandene App-Texte) und „Gemeinsame Science-Slots“ (Board-Text, neuer Schlüssel, weil „Shared science slots“ in den Aktivitätskarten anders übersetzt ist). Nur die Slot-Karten und der Kapazitätsbereich folgen dem Minutentakt. Der nicht mehr genutzte Schlüssel „Industry capacity“ ist entfernt.

## 08.11.2026: Dashboard DB5 – Seitenkopf mit ESI-Status und „Alles aktualisieren“

Entscheidungen des Eigentümers zu Prompt DB5 aus [DASHBOARD_BOARD_2026-11-07.md](../DASHBOARD_BOARD_2026-11-07.md).

1. Die Zeit am ESI-Status ist die der ältesten der sechs Quellen (Charakter-Sync, Wallets, Nettowert, Moon-, Mineralien-, Reaktionsanalyse).
2. Die Erfolgs- und Fehlermeldungen der Aktualisierung stehen in einer Zeile unter dem Seitenkopf, nicht mehr im Wallet-Panel.
3. „Alles aktualisieren“ startet nach Charakter-Sync und Nettowert-Bewertung die drei Analysen gleichzeitig.
4. Ein Klick auf den Status öffnet ein Popover mit den Einzelzuständen der sechs Quellen.

Von Claude festgelegt: Der Gesamtstatus ist „Wird aktualisiert“, sobald eine Quelle läuft; sonst gilt `StartupDataStatusProjector.combined`. Eine Quelle, die noch nie geladen wurde („Wartet“), zählt dabei als fehlend; nur wenn alle warten, heißt der Status „Wartet“. Ein fehlgeschlagener neuerer Nettowert bei sichtbarer älterer Bewertung gilt als „Veraltet“. Je Quelle zählt ihre älteste Zeit: ältester Charakter- bzw. Wallet-Sync, Zeitpunkt der Bewertung, Stand der Analysen. Für den Charakterzustand gilt das Ergebnis der letzten Aktualisierung im Dashboard, sonst das des Programmstarts. Der Knopf ist zusätzlich ohne Charaktere gesperrt (bisher war er dann nicht erreichbar). Die Analysen laufen wie die Aktualisieren-Knöpfe ihrer Panels ohne Konfigurationsprüfung. Der nicht mehr genutzte Schlüssel „Refresh dashboard“ ist entfernt.

## 08.11.2026: Dashboard DB6 – Gesamtdurchsicht und Abnahme-Checkliste

Prompt DB6 aus [DASHBOARD_BOARD_2026-11-07.md](../DASHBOARD_BOARD_2026-11-07.md); keine Änderung an Code oder Rechenregeln.

Von Claude festgelegt:

1. Befunde der Durchsicht werden in DB6 nicht behoben, sondern im Plan, Abschnitt 7.3, mit Herkunft („neu“ durch DB1–DB6 oder „alt“ vor DB1) und Vorschlag festgehalten; DB7 setzt nur um, was der Eigentümer freigibt.
2. Die synthetischen Testdaten entstehen mit den Codable-Typen von `EVENexusCore` als SQL für einen frischen isolierten Speicher (zwei erfundene Piloten, keine Tokens, kein SDE); die isolierte App läuft ohne Netzzugang, damit keine Live-Abfrage an ESI geht.
3. Kopierbare Namen werden nur über die Bedienungshilfen gelesen, nicht angeklickt, damit die Zwischenablage des Eigentümers unverändert bleibt. Das Kopieren per Klick steht in der Checkliste als Eigentümerprüfung.

Entscheidungen des Eigentümers (08.11.2026) zu DB7:

1. DB7 setzt alle Befunde B1 bis B10 aus Abschnitt 7.3 um.
2. B9: Im Dashboard heißt es einheitlich „Wissenschafts-Slots“, wie im Planer.
3. B8: Das Aktualisieren-Symbol steht in den Panels Mineralienpreise, Moon-Kauf und Mineralien-Kauf hinter „Einkaufsanalyse öffnen“.
4. B5: ISK-Beträge folgen dem Standardformat der App-Sprache wie in den Marktansichten (Englisch „ISK 2,097,354,121“, Deutsch „2.097.354.121 ISK“).

Von Claude festgelegt (DB7): Die Popover übernehmen die App-Sprache über den gemeinsamen Modifikator `appLanguageLocale()`; das gilt auch für die Kopier-Rückmeldung von `EVEEntityText`, weil sie dieselbe Ursache hat. Beim Aktualisieren je Wallet nennen EVE-Fehler (Autorisierung, ESI, Netzwerk) dieselbe Meldung wie der Charakter-Sync, alle übrigen „Der Wallet-Stand konnte lokal nicht aktualisiert werden.“ Die Aktualisieren-Knöpfe der Kaufpanels heißen sprechend „Kaufanalyse aktualisieren“ statt eines allgemeinen Schlüssels „Refresh“, damit Beschriftungen außerhalb des Dashboards unverändert bleiben. Der Leerzustand einer Serie trägt die Kennung `dashboard.wealth-series.empty`; der nicht mehr genutzte Schlüssel „Total net-worth history“ ist entfernt. Der Test für B3 liest die Fehlertexte aus `RuntimeState.swift`, damit ein neuer unübersetzter Analyse-Fehlertext auffällt.

Entscheidungen des Eigentümers (08.11.2026) zu DB8: Bearbeitet wird nur die Beobachtung aus DB7 zum Kacheltitel (in Abschnitt 7 war nichts angekreuzt). Die Kennzahlkarte heißt auf Deutsch kurz „Wissenschafts-Slots“ wie „Fertigungs-Slots“; das Aktivitätsraster behält „Gemeinsame Wissenschafts-Slots“. Damit gilt Punkt 2 der DB7-Entscheidungen für die Karte in dieser kürzeren Form.

Entscheidung des Eigentümers (08.11.2026, zweiter Durchlauf DB8): Die Abnahme des Dashboards nach Abschnitt 7 ist insgesamt „i. O.“; es gibt keine weiteren Nacharbeiten. Die Kästchen der Checkliste wurden nicht einzeln angekreuzt, Ergebnisse je Punkt mit echten Daten (7.2) liegen nicht vor.

## 09.11.2026: Bestandsverlauf neben jedem Item

Grundregel des Eigentümers (09.11.2026): Der Link auf den Hub-Bestandsverlauf steht nicht nur im Handel, sondern neben jedem Item in allen Bereichen. Er verlinkt auf den einen bestehenden Verlauf; kein Bereich baut einen eigenen Graphen. Regel: [AGENTS.md](../../AGENTS.md), „Bestandsverlauf je Item“.

Antworten des Eigentümers auf die Rückfragen:

1. Der Verlauf öffnet überall wie im Handel als Sheet über der Seite.
2. Das Symbol steht bei jedem Item mit Type-ID, auch ohne Marktdaten (der Verlauf zeigt dann seinen Leerzustand); ausgenommen sind Such-/Auswahllisten und der Kopf des Verlaufs.
3. Reine Namenszeilen mit bekannter Type-ID werden auf die gemeinsame Darstellung mit Bild, Name und Symbol umgestellt.
4. Die Tagestabelle startet außerhalb von Handel (Ziel-Hub der Route) und Marktbestand (gewählter Hub) mit dem Home Hub.

Von Claude festgelegt: Ohne Host bleibt das Symbol verborgen, statt einen wirkungslosen Klick anzubieten. Handel und Marktbestand behalten die bisherige Position und Kennung des Symbols. In Reaktionskarten liegt das Symbol wie das Kopierziel über dem Disclosure-Kopf. Skill-Zeilen und Planer-Eingabezeilen ohne aufgelöste Type-ID bleiben ohne Symbol.

## 09.11.2026: Hammer „Im Planer bauen“ neben jedem baubaren Item

Grundregel des Eigentümers (09.11.2026): Neben jedem Item, das gebaut werden kann (keine Rohstoffe), steht ein Hammer. Er öffnet den Planer und setzt das Item dort mit einer ME/TE-Vorgabe ein; Runs trägt der Benutzer ein. Regel: [AGENTS.md](../../AGENTS.md), „Bauen im Planer je Item“.

Antworten des Eigentümers auf die Rückfragen:

1. Vorgaben: T1 ME 10 / TE 20 (statt der zunächst genannten TE 10, wie die bestehende Planer-Suche); T2 und T3 ME 3 / TE 2; Faction, Storyline und sonstige Meta-Gruppen ME 0 / TE 0.
2. Übergabe: Der Hammer belegt das Feld „Produzierbares Item hinzufügen“ vor; das Runs-Feld bleibt leer und bekommt den Fokus. Die manuelle Suche dort nutzt dieselben Vorgaben (T3 jetzt 3/2 statt 10/20, Faction 0/0 statt 10/20).
3. Umfang: alle Bereiche außer dem Planer selbst, einschließlich Reaktionsprodukten (ME/TE gesperrt) und Blaupausen-Namen (Hammer gilt dem Produkt).
4. Reihenfolge hinter dem Namen: Kurvensymbol, dann Hammer. Regel in AGENTS.md aufnehmen.
5. Erst die Sitzung „Item-Historie überall verlinken“ committen, dann aufsetzen (erfolgt mit `4305a4f`).
6. Nachfrage nach Auswertung des aktiven SDE: Produkte ohne Meta-Gruppe und Tech-Level (383 Stück: Bauteile, Capital-Bauteile, Fuel Blocks, R.A.M., Upwell-Strukturen, Container, Booster, POS-Teile) gelten als T1 (10/20). Structure Tech I (54) wie T1, Structure Tech II (53) wie T2, Structure Faction (52) wie Faction. Die Einordnung gilt nur für Hammer und Planer-Suche; `ManufacturingOpportunityProductionClass` und die Hub-Chancen bleiben unverändert.

Von Claude festgelegt: Ohne aktives SDE gibt es keinen Hammer statt eines wirkungslosen Klicks. Der Hammer-Klick geht über die bestehende Warnung für ungesicherte Einstellungen; ein Abbruch verwirft ihn. In Sheets und Popovers schließt der Klick zuerst die Präsentation. Auch der Bestandsverlauf zeigt den Hammer im Kopf, außer er wurde aus dem Planer geöffnet. Die manuelle Suche bleibt auf Fertigungsprodukte beschränkt; Reaktionsprodukte kommen nur über den Hammer ins Feld. Kann das SDE das Item beim Klick nicht mehr liefern, zeigt das Feld eine Meldung statt einer Auswahl.

## 23.11.2026: Dashboard-Kachel „Top 5 nach Produktwert“

Anlass (Eigentümer-Screenshot): Die Kachel „Top 5 nach Rohstoffwert“ zeigte den Wert der eingesetzten Materialien (Ark 8,32 Mrd. ISK), erwartet war der Wert dessen, was die Produktion ergibt (Ark 6,15 Mrd. ISK zum ESI-Durchschnitt). Die Materialbewertung selbst war rechnerisch richtig (ME 4, ESI-Durchschnittspreise, ohne Facility-/Rig-Bonus).

Antworten des Eigentümers auf die Rückfragen:

1. Preisbasis: ESI Average Price des Produkts, ohne ihn der Adjusted Price; kein Jita-Orderbuch.
2. Anzeige: nur der Produktwert je Job, Rangfolge danach, Titel „Top 5 nach Produktwert“.
3. Der Nettowert-Posten **In Produktion** bleibt beim Materialwert.

Von Claude festgelegt: Produktwert = Runs × SDE-Ausstoß je Run × Preis. Ein Produkt ohne Referenzpreis bleibt unbewertet und fällt aus der Rangfolge (Hinweis „Unvollständige Rangfolge“); weder Materialwert noch rekursive Bewertung ersetzen ihn. Fehlende Materialpreise schließen einen Job mit bewertetem Produkt nicht mehr aus.

## 25.11.2026: Dashboard-Kachel „Mineralien am Home Hub“

Anlass (Eigentümer-Bild einer fremden Kachel „Minerals at UALX-3“): Mineralpreise eines eigenen Hubs gegen Jita mit Abweichung in Prozent, grün im Hub günstiger, rot teurer, vor Transport.

Antworten des Eigentümers auf die Rückfragen:

1. Hub: fest der Home Hub.
2. Vergleichsmarkt: der konfigurierte Main Hub statt fest Jita.
3. Platz: neben dem Mineralpreis-Ticker in einer gemeinsamen Zeile; Ticker und Mineralien-Kaufanalyse bleiben.
4. Fehlende oder veraltete Daten: nur frische Märkte wie in der Kaufanalyse; „Kein Angebot“ bzw. der Marktzustand, Abweichung „—“; alle acht Zeilen bleiben stehen.
5. Bezugspreis: die 10-%-Grenze der Kaufanalyse (1,10 × niedrigster Sell), nicht der niedrigste Sell selbst.
6. Namen: Rollen in den Köpfen („Home Hub“, „Main Hub“, „Home vs. Main“), Titel „Mineralien am Home Hub“, beide vollen Ortsnamen kopierbar darunter.
7. Startreihenfolge wie im Bild (Tritanium … Morphite), noch kein Kopf aktiv; Köpfe sortieren danach.
8. Format wie im Bild: unter 1.000 ISK zwei Nachkommastellen, ab 1.000 ISK ganzzahlig; Abweichung mit einer Nachkommastelle und Vorzeichen, 0,0 % neutral grau.

Von Claude festgelegt: Die Kachel liest die vorhandene Mineralien-Kaufanalyse und lädt nichts zusätzlich. Da beide Preise den Faktor 1,10 tragen, ist die Abweichung dieselbe wie bei den niedrigsten Sell-Preisen; nur die angezeigten Preise liegen 10 % höher. Farbe und „0,0 %“ richten sich nach dem angezeigten, auf eine Nachkommastelle gerundeten Wert. Sind Home und Main Hub derselbe Ort (gleiche Rolle oder gleiche Orts-ID), zeigt die Kachel statt der Tabelle einen Hinweis, wie der Handel bei gleicher Route. Fehlt ein Hub, nennt die Kachel das und öffnet die Markteinstellungen. Ein unbrauchbarer Markt steht zusätzlich als Hinweis unter der Tabelle. Öffnen- und Aktualisieren-Knöpfe wie im Ticker.

## 25.11.2026: Seite „Doktrin-Bedarf“

Anlass (Eigentümer-Bild der Keelworks-Kachel „Doctrine stock at UALX-3“): eigene
Seite mit den Doktrin-Items am Home Hub, Verkäufen je Tag, Reichweite, dem, was
gebaut werden muss, und einer Schnellkalkulation Bauen oder Import aus Jita.
Vertrag: [DOKTRIN_BEDARF_PLAN.md](../DOKTRIN_BEDARF_PLAN.md).

Antworten des Eigentümers auf die Rückfragen:

1. Fit-Quelle: Import aus dem Brave-Wiki; da der Doktrin-Bereich nur angemeldet
   sichtbar ist, per Login in der App. Die Sitzung bleibt gespeichert,
   aktualisiert wird nur per Knopf.
2. Bedarf: Soll je Doktrin, streng für jedes Fit der Doktrin (Varianten zählen
   voll).
3. Tabellenumfang: alle Fits des Wikis wie im Bild; Bedarf nur aus Doktrinen mit
   Soll.
4. Toter Abschnittsanker: alle Fits der Schiffsseite plus Hinweis; optionale
   Schiffe („Other ships you can use“) zählen wie Kern-Fits.
5. Verkäufe/Tag: Regionshistorie und Home-Hub-Bestandshistorie als zwei
   Spalten; Reichweite nach Region.
6. Importpreis: Sofortkauf (Min-Sell) am Main Hub plus Transport Main → Home.
7. Nicht baubare Items bleiben mit Import-Kosten in der Tabelle.
8. Name und Platz: „Doktrin-Bedarf“ direkt unter Marktbestand; der
   Lagerverkauf-Abgleich rückt damit einen Eintrag nach unten.

Von Claude festgelegt: Filter nach SDE-Kategorie (Rümpfe, Module & Sonstiges,
Munition & Ladungen, Drohnen); Standardsortierung Reichweite aufsteigend; eine
geladene Ladung zählt je Modul einmal; Gleichstand Bauen/Import empfiehlt
Import; Baukosten für die Fehlmenge, mindestens ein Lauf, mit den Schaltern und
ME/TE-Standards der Hub-Chancen; eine Empfehlung mit nur einer bekannten Seite
nur, wenn der andere Weg unmöglich ist; der Wiki-Ort ist fest im Code
hinterlegt.

Nachtrag 26.11.2026 (Live-Import): Wiki und Brave Core setzen nur
Sitzungs-Cookies, die Wiki-Sitzung endet also mit der App. Entscheid 1 („Sitzung
bleibt gespeichert“) gilt deshalb nur für den Web-Speicher selbst; nach einem
Neustart meldet sich der Eigentümer neu an, laut ihm mit einem Klick, weil EVE
SSO sein Konto kennt. Er hat die angepassten Texte freigegeben. Die App
speichert Sitzungs-Cookies nicht selbst über das Beenden hinaus.

## 26.11.2026: Doktrin-Bedarf mit Allumis

Anlass: Der Eigentümer möchte die Soll-Vorgaben aus Allumis („Brave Doctrine
Market Management“, `api.allumis.co.uk/user/doctrines/detailed/`) automatisch
auslesen, mit seinem Soll je Doktrin abgleichen, sehen, zu welcher Doktrin ein
Item gehört, und die Tabelle um Allumis-Angaben ergänzen, ohne die
Allumis-Tabelle nachzubauen. Vertrag: [DOKTRIN_BEDARF_PLAN.md](../DOKTRIN_BEDARF_PLAN.md), Abschnitt G.

Antworten des Eigentümers auf die Rückfragen:

1. Allumis-Soll: Vergleich in der Doktrin-Liste plus Übernehmen-Knopf (häufigster
   Wert der Fits); das eigene Soll je Doktrin bleibt maßgeblich.
2. Doktrin-Zuordnung: Spalte „Doktrinen“ und Filter „Doktrin“.
3. Spalten: Soll Allumis, Verluste 10 Tage, Preis in % des Main Hubs,
   Verkauft/Tag Allumis (Ø 7 Tage).
4. Allumis-Fits ohne Wiki-Gegenstück: eigene Gruppe „Nur bei Allumis“ mit Soll.

Von Claude festgelegt: eigener WebKit-Speicher für Allumis neben dem des Wikis,
damit „Abmelden“ je Quelle wirkt (Kehrseite: EVE SSO merkt sich das Konto je
Speicher getrennt); Gleichstand beim häufigsten Wert nimmt den größeren;
Refit-Items zählen nicht; „Home ÷ Main“ aus eigenen Marktdaten; der
Doktrin-Filter blendet nur Zeilen aus; Ort fest `staging`, weil der Staging-Markt
von Allumis der Home Hub des Eigentümers ist (Struktur 1046664001931, geprüft
26.11.2026). Allumis ist nicht Teil von Brave IT; die App speichert von dort
nur Fits, Sollwerte, Verkaufs- und Verlustzahlen, keine Sitzungsdaten.

## 27.11.2026: Doktrin-Bedarf – Soll allein aus Allumis

Anlass: Der Import funktioniert, aber die Seite trennt Soll, Ist und
Nachproduktion nicht; die eigene Soll-Spalte je Doktrin war überall 0. Der
Eigentümer möchte die Allumis-Vorgaben auf die Items verteilen und mit dem
Bestand abgleichen, ohne eine eigene Tabelle zu führen. Vertrag:
[DOKTRIN_BEDARF_PLAN.md](../DOKTRIN_BEDARF_PLAN.md), Abschnitt H. Ersetzt Punkt
2 vom 25.11.2026 und Punkt 1 vom 26.11.2026.

Antworten des Eigentümers auf die Rückfragen:

1. Soll-Quelle: nur Allumis (Soll je Fit × Menge im Fit). Eigenes Soll je
   Doktrin und Übernehmen-Pfeil entfallen; der gespeicherte Wert
   `doctrine-stock.targets.v1` bleibt unangetastet und wird nicht mehr gelesen.
2. Ist: alle Sell-Orders am Home Hub, keine eigenen Assets, keine Jobs.
3. Item in mehreren Fits: Summe über alle Fits.
4. Darstellung: „Soll · Ist · Fehlmenge“ nebeneinander, Standardsortierung
   Fehlmenge absteigend.
5. Doktrin-Liste (Nachtrag am selben Tag): mehrere Spalten nebeneinander,
   Zeilen bleiben zweizeilig.

Von Claude festgelegt: Bei einem zugeordneten Wiki-Fit zählt der Inhalt des
Allumis-Fits; „Fits“ und „Doktrinen“ zählen Wiki- und Allumis-Inhalt; der
Tooltip „Doktrinen“ nennt den Anteil je Doktrin (ein geteiltes Fit zählt dort
bei jeder Doktrin); die Zählerzeile nennt die Allumis-Fits mit Soll.

## 27.11.2026: Doktrin-Bedarf – Statistik mit zwei Top-10-Listen

Anlass: Der Eigentümer möchte bei den Doktrinen sehen, welche Items am meisten
verwendet werden (Top 10), und daneben die Top 10 mit den meisten
Gewinnmöglichkeiten. Vertrag:
[DOKTRIN_BEDARF_PLAN.md](../DOKTRIN_BEDARF_PLAN.md), Abschnitt I.

Antworten des Eigentümers auf die Rückfragen:

1. „Am meisten verwendet“ = in den meisten Fits, bei Gleichstand nach Soll.
2. „Gewinnmöglichkeiten“ = Gewinn/Stück × Fehlmenge, nur Items mit Fehlmenge
   und positivem Gewinn.
3. Platz: eigenes Panel „Statistik“ unter der Doktrin-Liste, beide Listen
   nebeneinander, bei schmalem Fenster untereinander.
4. Filter: keine; die Listen gelten immer über alle Items.

Von Claude festgelegt: Gleichstand danach nach Typ-ID; ohne Fehlmenge ist die
Gewinnmöglichkeit 0, mit Fehlmenge und unbekanntem Gewinn unbekannt;
nicht gerankte Items werden gezählt; Spaltenauswahl und Sortierung der zehn
Zeilen wie im Vertrag; nebeneinander ab 1.065 pt Panelbreite.

## 28.11.2026: Doktrin-Bedarf – Ist und Differenz in der Top-10-Liste „Am häufigsten verwendet“

Anlass: Der Eigentümer möchte in der Liste „Am häufigsten verwendet“ zusätzlich
den Ist-Wert und die Differenz sehen, rot für zu wenige, grün für ausreichend
viel. Vertrag: [DOKTRIN_BEDARF_PLAN.md](../DOKTRIN_BEDARF_PLAN.md),
Abschnitt I, „Ergänzung Ist und Differenz“.

Antworten des Eigentümers auf die Rückfragen:

1. Differenz = Ist − Soll mit Vorzeichen; unter 0 rot, ab 0 grün.
2. Ohne Soll (Soll 0) zeigt die Differenz „–“ ohne Farbe.
3. Die Gewinnliste bekommt keine neuen Spalten.

Von Claude festgelegt: Spalten hinter „Soll“; erster Klick auf „Differenz“
aufsteigend (größte Lücke oben); ohne Soll und unbekannt aufsteigend hinter
den bekannten Werten; nebeneinander jetzt ab 1.233 statt 1.065 pt Panelbreite.

## 28.11.2026: Planer – Produkt in Schritt 3 entfernen und neu berechnen

Anlass: Der Eigentümer möchte im Planer-Schritt 3 (Lager) einen
Produktionsauftrag wieder entfernen können, mit anschließender Neuberechnung
des Plans. Beschreibung: [PRODUCT.md](../../PRODUCT.md), Abschnitt
„Produkt in Schritt 3 oder 4 entfernen“.

Antworten des Eigentümers auf die Rückfragen:

1. Nach der Neuberechnung bleibt der Planer in Schritt 3 (bisher führte jede
   Berechnung aus Schritt 3 zu Schritt 4).
2. Entfernen ohne Bestätigungsdialog, wie das vorhandene Entfernen in Schritt 4.
3. Das letzte Produkt ist nicht entfernbar; Leeren weiter über „Planer
   zurücksetzen“ oder Schritt 2.
4. Der Button entfernt alle Eingabezeilen des Produkts, weil die Tabelle sie
   zu einer Zeile zusammenfasst.

Von Claude festgelegt: Button „Entfernen“ in einer eigenen Spalte ohne
Sortierkopf am Zeilenende; während einer Berechnung gesperrt; verhindert ein
anderer Grund die Berechnung (etwa fehlende Einkaufsorte), bleibt das Produkt
entfernt und der Plan als veraltet markiert; auch ohne bisherigen Plan wird nach
dem Entfernen gerechnet.

Ergänzung am selben Tag: Der Eigentümer möchte dasselbe in Schritt 4 (Kosten)
in der Tabelle „Rentabel?“. Antworten auf die Rückfragen:

1. Auch das vorhandene „Entfernen“ im Warnblock bei unrentablen Produkten
   rechnet jetzt sofort neu (bisher blieb der Plan veraltet).
2. Der neue Button steht in einer eigenen Spalte am Ende der Tabelle, hinter
   „Status“.

Übernommen aus Schritt 3: ohne Rückfrage, letztes Produkt gesperrt, gesperrt
während einer Berechnung. Von Claude festgelegt: In Schritt 4 entfernt der
Button genau die Eingabezeile der Tabellenzeile (die Tabelle zeigt eine Zeile
je Eingabezeile), bevorzugt die eigene Zeilennummer, wenn dort derselbe Auftrag
steht; eine Zeile, die seit der Berechnung nicht mehr so in der Eingabe steht,
ist mit Hinweis gesperrt. Die je Eingabezeile gemerkte Verkaufswahl
(`PlannerProductDecisionDraft`, Schlüssel „Zeile:Produkt“) rückt bei jedem
Entfernen in Schritt 3 und 4 mit; ohne das verloren die Produkte unter der
entfernten Zeile nach der Neuberechnung ihre Verkaufswahl und Allianzeingabe.

## 28.11.2026: Industrie – Produktionsstatistik aus ESI-Charakterjobs

Anlass: Der Eigentümer möchte aus den ESI-Abrufen der Charakterslots eine
dauerhafte („ewige“) Statistik der produzierten Items: Kategorie (Fertigung,
Erfindung, Reaktion usw.), Item, Anzahl der Runs und Anzahl der daraus
produzierten Items. Planerdaten werden ausdrücklich nicht übernommen, nur
ESI. Beschreibung: [PRODUCT.md](../../PRODUCT.md), Abschnitt
„Produktionsstatistik“.

Antworten des Eigentümers auf die Rückfragen:

1. Es zählen nur ausgelieferte Jobs (`delivered`). Abgebrochene und
   zurückgesetzte Jobs zählen nie.
2. Mengen: Fertigung und Reaktion = Runs × Ausbringung je Run laut aktivem
   SDE; Erfindung: Runs = Versuche, Items = erfolgreiche Runs (erfundene
   T2-Kopien); Kopieren: Runs = Items = Anzahl Kopien; ME/TE-Forschung:
   Runs = Stufen, Items „—“ (kein Produkt).
3. Ort: eigener Seitenleisten-Bereich „Produktionsstatistik“ in der Gruppe
   Industrie, direkt nach „Produktionsübersicht“.
4. Filter Charakter und Zeitraum (Gesamt, 30, 90, 365 Tage nach
   Fertigstellungsdatum) sowie die Zusatzspalten „Jobs“ und „Zuletzt“.
5. Startsortierung: Kategorie, darin Item A–Z.
6. Beim Trennen eines Charakters bleibt seine Statistik erhalten.
7. Nur Charakterjobs, keine Corporation-Jobs (kein neuer Scope).

Von Claude festgelegt:
- Speicherung in einer eigenen SQLite-Datei
  `industry/industry-job-history.sqlite` (nie der SwiftData-Store),
  Schlüssel Job-ID.
- Endstatus werden nie durch einen laufenden Stand überschrieben, ein neuerer
  laufender Stand nie durch einen älteren (Zeitpunkt des Abrufs); erfolgreiche
  Runs und Fertigstellungsdatum nie durch einen fehlenden Wert.
- Erfassung in `syncCharacter` und zusätzlich in `connectCharacter`; beim
  Öffnen der Ansicht einmalige Übernahme der gespeicherten Job-Snapshots.
- Eine Zeile mit mindestens einem unbekannten Job zeigt „–“ statt einer
  Teilsumme. Jobs unbekannter Aktivität werden gezählt und als Hinweis
  ausgewiesen, nicht geraten.
- Zeitraumfilter nach Fertigstellungsdatum, ohne dieses nach Endedatum.
- Bei Erfindung und Kopieren ist das Item das ESI-Produkt (erfundene bzw.
  kopierte Blaupause), bei Forschung die erforschte Blaupause.
- Absteigende Kategorie hält die Items darin weiter A–Z.
- Kopierziel für den gewählten Charakternamen neben der Auswahl; Spalten
  heißen auf Deutsch „Kategorie, Gegenstand, Runs, Produzierte Items, Jobs,
  Zuletzt“ (vorhandene Übersetzungen für Kategorie, Gegenstand und die
  Aktivitäten, etwa „Erfindung“).

### Ergänzung 28.11.2026: Wert und Kategorienfilter

Anlass: Der Eigentümer möchte eine Größenvorstellung, was die produzierten
Items wert sind (keine Gewinnrechnung, keine Kosten), sortierbar, und einen
Filter nach Kategorie.

Antworten des Eigentümers auf die Rückfragen:

1. Wert = produzierte Items × höchster Buy-Preis am Main Hub; nur Fertigung
   und Reaktion. Ohne Buy-Order am Main Hub gilt der ESI-Durchschnittspreis
   als gekennzeichneter Ersatz.
2. Kategorienfilter als Mehrfachauswahl, zu Beginn alle.
3. Der Gesamtwert der gefilterten Zeilen steht in der Statuszeile.
4. Ein Gewinn aus Kauf-/Verkaufshistorie kommt später als eigener Schritt.

Von Claude festgelegt: Preis vom letzten Marktbestand-Punkt des Main Hubs
(heutiger Preis); ESI-Ersatz wie im Dashboard (Durchschnittspreis, ohne diesen
Referenzpreis), mit „*“ und grauer Schrift; Rundung mit Tsd./Mio./Mrd./Bio. und
einer Nachkommastelle, Sortierung nach dem ungerundeten Wert; Zeilen mit
unbekannten Items oder ohne Preis zählen nicht zum Gesamtwert, ihre Zahl wird
gezeigt; Schnellwahl „Nur Fertigung und Reaktion“ im Kategorienmenü; Jobs
unbekannter Aktivität nur bei allen Kategorien gemeldet; Zähltexte in der Form
„Zeilen ohne Preis: 1“.

### Ergänzung 28.11.2026: Jobkosten, Materialwert und Rohertrag

Anlass: Nach der Prüfung der vorhandenen Historie beauftragt der Eigentümer
zwei Wege: C (exakte ESI-Jobkosten) und A (geschätzter Rohertrag je Job zum
Produktionszeitpunkt). Ein realisierter Gewinn aus Wallet-Käufen und
-Verkäufen (Weg B) ist nicht beauftragt.

Antworten des Eigentümers auf die Rückfragen:

1. Preise am Produktionstag: Produkt am Fertigstellungstag, Material am
   Starttag, jeweils ESI-Tagesdurchschnitt der Main-Hub-Region; je
   ausgeliefertem Job einmal berechnet und eingefroren.
2. Materialmenge mit der ME der Blaupause aus dem Blueprint-Snapshot, sonst
   ME-Vorgabe wie beim Hammer; keine Struktur- oder Rig-Boni.
3. Jobkosten für alle Kategorien; Materialwert und Rohertrag nur für
   Fertigung und Reaktion.
4. Drei Spalten (Jobkosten, Materialwert, Rohertrag) plus Summe in der
   Statuszeile.

Von Claude festgelegt: ohne Handel am Tag gilt der letzte Handelstag bis 7
Tage davor, sonst ist der Preis unbekannt und wird so eingefroren; ein Job,
dessen Preisreihe nicht geladen werden konnte, bleibt unbewertet und wird
erneut versucht; ein Job ohne Rezept im aktiven SDE wird nicht bewertet;
Materialmengen über die vorhandene Planer-Regel
(`IndustryPlanner.manufacturingMaterialQuantity`, Strukturfaktor 1); der
Abruf nutzt dieselbe ESI-Markthistorie wie das Handelsvolumen (gemeinsamer
Antwort-Cache, höchstens vier gleichzeitige Anfragen); Jobkosten ohne „≈“,
Materialwert und Rohertrag mit „≈“; negativer Rohertrag rot; Speicherschema
2 mit `cost`, `blueprint_id` und der Tabelle `job_valuations`, deren Zeilen
nie überschrieben werden.

### Ergänzung 28.11.2026: BPC-Kosten aus öffentlichen Verträgen

Anlass: Der Eigentümer möchte die Regel „Jobs, deren Blaupause das aktive SDE
nicht kennt, bleiben unbewertet“ ersetzen durch BPC-Kosten als Durchschnitt
aus den öffentlichen Verträgen mit BPC, ohne Angebote 0 ISK mit Warnung.

Antworten des Eigentümers auf die Rückfragen:

1. BPC-Kosten gelten für alle Fertigungsjobs mit Kopie: Kopie laut
   Blueprint-Snapshot oder dort nicht mehr vorhanden (verbrauchte Kopie);
   Originale kosten nichts. Die wörtliche Regel für Blaupausen, die das SDE
   nicht kennt, bleibt deshalb unverändert.
2. Durchschnitt von Vertragspreis ÷ Runs der Kopie über alle passenden
   Angebote × Runs des Jobs.
3. Ist der Vertragsindex nicht bereit, wird gewartet und nicht eingefroren;
   0 ISK mit Warnung nur, wenn der fertige Index keine passende Kopie enthält.
4. Eigene Spalte „BPC-Kosten“; die Kosten gehen in den Rohertrag ein.

Von Claude festgelegt: „bereit“ heißt Store bereit und
`hasCompleteSearchCoverage` (vollständig und frisch, wie für alle
Industrie-Nutzer des Index); passende Angebote nach der vorhandenen Regel
`isAttributableBlueprintOffer` mit `isBlueprintCopy`, im eingestellten
Regionsbereich, höchstens 500 je Blaupause; Snapshot-Art „unbekannt“ zählt wie
eine Kopie; nur Fertigung (Reaktionsformeln werden nicht kopiert); die
Ermittlung wird je Job einmal eingefroren, auch mit 0 ISK; eigene Tabelle
`job_blueprint_copy_costs` (Speicherschema 3); „Zuletzt“ zeigt nur noch das
Datum, damit die Tabelle mit elf Spalten passt.

### Ergänzung 28.11.2026: 30-Tage-Durchschnitt statt Tagespreis

Anlass: Der Eigentümer fragt, warum die Ark nicht richtig berechnet wird.
Befund: Die Rechnung folgte der Regel exakt. Die Amarr-T2-Kapitalkomponenten
werden in The Forge aber nur an etwa 100 bis 125 Tagen im Jahr gehandelt:
Ein Job blieb ohne Materialwert (kein Handel in den 7 Tagen vor dem Start),
und einzelne Tagespreise beruhen auf sehr wenigen Stück. Das Minus der
bewerteten Arks entsteht vor allem, weil selbst gebaute Komponenten zum
Marktpreis zählen (offene Folgefrage „Eigenfertigung zu Eigenkosten“). Der
Eigentümer wählt als erste Korrektur den 30-Tage-Durchschnitt.

Antworten des Eigentümers auf die Rückfragen:

1. Nach Volumen gewichtet über die 30 Tage bis einschließlich Start- bzw.
   Fertigstellungstag; Tage ohne Handel zählen nicht.
2. Die mit dem Tagespreis eingefrorenen Bewertungen werden einmal neu
   berechnet und danach wieder eingefroren.

Von Claude festgelegt: Regel-Version je Bewertung (1 = Tagespreis, 2 =
30-Tage-Durchschnitt, Speicherschema 4, bestehende Zeilen gelten als 1); eine
Bewertung einer älteren Regel wird beim nächsten Öffnen genau einmal ersetzt,
bis dahin zählt sie als offen und wird nicht mit neuen Werten gemischt; ohne
Handel im Fenster bleibt der Preis unbekannt und wird so eingefroren; Tage mit
Volumen 0 zählen nicht; Stichtag der Bewertung ist das Fensterende.

### Ergänzung 28.11.2026: Eigenfertigung zu Eigenkosten

Anlass: Folgefrage aus dem Ark-Befund. Selbst gebaute Vorprodukte (bei der Ark
alle T2-Kapitalkomponenten, Capital Jump Drives und die Providence) zählten
zum Marktpreis; die Ark-Zeile zeigte deshalb nur die Marge des letzten
Schritts.

Antworten des Eigentümers auf die Rückfragen:

1. Zwei Roherträge: „Rohertrag (Markt)“ wie bisher mit Summe ohne
   Doppelzählung, neue Spalte „Rohertrag (Kette)“ mit Eigenkosten ohne Summe;
   der Materialwert bleibt Marktwert, der Wert zu Eigenkosten steht im Tooltip.
2. Eigenkosten eines Materials: Ø der eigenen Jobs dieses Materials, fertig in
   den 30 Tagen vor dem Start, nach Stückzahl gewichtet; ohne solche Jobs
   Marktpreis.
3. Herstellkosten je Stück = Material (selbst wieder zu Eigenkosten, ganze
   Kette) + Jobkosten + BPC-Kosten.
4. Die vorhandenen Bewertungen werden einmal neu berechnet.

Von Claude festgelegt: Regel-Version 3, Speicherschema 5
(`own_material_value`, `own_cost_material_count`); Bewertung in der
Reihenfolge der Fertigstellung; ein Job wartet, solange ein eigener
Vorprodukt-Job im Fenster nicht nach aktueller Regel bewertet ist oder (bei
Fertigung) keine BPC-Kosten hat; eigene Jobs ohne Jobkosten, ohne vollständigen
Materialwert oder ohne bewertbares Rezept werden ausgelassen; das Fenster
umfasst Jobs, die bis einschließlich zum Start fertig wurden; Jobs mit Original
bekommen ihre BPC-Kosten (0) sofort ohne Vertragsindex, damit Ketten nicht am
Index hängen; die BPC-Kosten werden vor der Bewertung ermittelt; Material ohne
Marktpreis, aber mit Eigenkosten, zählt im Wert zu Eigenkosten; Spalten
nochmals schmaler, damit zwölf Spalten bei 1.400 pt passen.

### Ergänzung 28.11.2026: Boni, alle früheren Jobs, Verkaufspreis, Erfindung

Anlass: Die Ark zeigte im Rohertrag (Kette) weiter rund −2 Mrd., der Eigentümer
macht aber 0,5–1 Mrd. Gewinn je Ark. Eine Nachrechnung mit seinen Daten (nur
lesend an Kopien) traf die App-Werte exakt; das Minus kam aus vier Annahmen:
fehlende Struktur- und Rig-Boni, zu kurzes 30-Tage-Fenster für
Vorratsproduktion, Markt-Ø statt der tatsächlichen Vertragsverkäufe (6,3–6,4
statt 6,06–6,3 Mrd.) und BPC-Vertragspreis (121 Mio. je Run) statt eigener
Erfindung. Mit allen vier Korrekturen ergab die Nachrechnung +0,35 bis +0,56
Mrd. für die drei späteren Arks.

Antworten des Eigentümers auf die Rückfragen („Alle vier“):

1. Boni aus der konfigurierten Struktur, deren EVE-Struktur-ID zur Anlage des
   Jobs passt; ohne passende Struktur kein Bonus, mit Hinweis.
2. Eigenkosten aus allen früheren eigenen Jobs statt nur 30 Tagen.
3. Produktpreis: Ø eigene Markt- und Einzel-Item-Vertragsverkäufe der 60 Tage
   nach Fertigstellung, ohne Gebührenabzug, live; sonst eingefrorener Markt-Ø.
4. BPC-Kosten als Erwartungswert der eigenen Erfindung, wenn die Blaupause
   selbst erfunden wird; sonst Vertragsdurchschnitt.

Die einmalige Neubewertung war mit „Alle vier“ freigegeben.

Von Claude festgelegt: Bewertungsregel 4 und BPC-Regel 2 (Speicherschema 6
mit `facility_id`, `material_multiplier(_source)`, `cost_source`,
`rule_version`); der Bonus wird mit der Bewertung eingefroren (eine später
konfigurierte Struktur ändert bestehende Bewertungen nicht); Fertigungsbonus
nach der Fertigungskategorie des Produkts (`materialMultiplier(for:)`),
Reaktionsbonus `reactionMaterialMultiplier`; „selbst erfunden“ heißt
mindestens ein eigener Erfindungsjob mit der Blaupause als Produkt, die Skills
kommen vom Charakter des jüngsten solchen Jobs (fehlen sie, von allen
Charakteren); die Erfindungskosten nutzen die vorhandene Rechnung der
Nettowert-Bewertung eigener Kopien (`inventionCost`, Main-Hub-Preise zum
Zeitpunkt der Bewertung, geschätzte Kopier- und Erfindungsgebühr) und werden
eingefroren; der Decryptor kommt aus ME/TE der Kopie, bei verbrauchter Kopie
aus der häufigsten ME/TE der eigenen Kopien dieser Blaupause; doppelte
Vertragszeilen mehrerer Charaktere zählen einmal; Verkaufspreise nur bei
Fertigung und Reaktion.

## 28.11.2026: Hub-Chancen – BPC-Umlage aus Vertragsmedian und Mindestwert-Slider

Anlass: Der Eigentümer möchte in den Marktchancen die BPC-Kosten als Umlage
einbeziehen, als Durchschnittswert der BPCs aus öffentlichen Verträgen; ohne
Angebot ein Hinweis, dass die BPC-Kosten fehlen. Außerdem Slider-Filter für
Mindest-ROI, ISK/h und Gewinn bzw. tägliches Gewinnpotenzial mit Umschalter.

Antworten des Eigentümers auf die Rückfragen:

1. Die Vertragsumlage ersetzt die manuelle Eingabe „ISK je Run“. Sie gilt für
   alle Fertigungszeilen ohne eigene BPC-Route (vor allem T1) und bei „Eigene
   BPCs vorhanden“; T2/T3, LP-Store, Fraktion und Storyline behalten ihre
   günstigste Route.
2. Ohne BPC-Vertrag wird die Zeile ohne BPC-Anteil gerechnet und deutlich mit
   „BPC-Kosten fehlen“ markiert; sie kann alle Filter passieren. Das weicht
   bewusst von der sonstigen Regel ab, fehlende Daten nicht wie null zu
   behandeln; die Markierung hält den fehlenden Zustand sichtbar.
3. „Durchschnittswert“ ist der Median je Run (robust gegen überteuerte
   Verträge). Die Produktionsstatistik nutzt nach eigenem Eigentümerentscheid
   vom selben Tag weiter den arithmetischen Durchschnitt.
4. Stufen-Slider mit Zahlenfeld: ROI 0–100 % in 1-%-Schritten, ISK-Werte in
   Stufen 0, 100 Tsd., 250 Tsd., 500 Tsd., 1 Mio., 2,5 Mio. … bis 1 Mrd.; das
   Feld erlaubt genaue Werte auch darüber.

Von Claude festgelegt: zuordenbare BPC-Verträge nach
`isAttributableBlueprintOffer` mit `isBlueprintCopy`, im Regionsbereich der
öffentlichen Verträge, höchstens 500 je Blaupause, jeder Vertrag einmal mit
Preis / Runs unabhängig von ME und TE; die Mediane werden für alle
Fertigungszeilen geladen, unabhängig vom Schalter; ist der Vertragsindex nicht
bereit, gelten alle Zeilen als „BPC-Kosten fehlen“; bei unvollständigem Index
ist der Median vorläufig (≈). Für die Mindestwerte gilt die Regel des
„Mindestwert Ø Tagesbedarf“ (0 aus, positiver Wert nur bekannte Werte), sie
filtern nur Marktkennzahlen, nicht Vertragspreis oder -gewinn, werden je Hub
gespeichert und gelten auch für die Dashboard-Top-5; der Gewinn-Slider hat
einen gemeinsamen Wert für beide Kennzahlen; „Filter löschen“ setzt die
Mindestwerte auf 0 und lässt den Umschalter stehen; der Slider übernimmt beim
Loslassen, das Feld mit Return oder beim Verlassen; negative oder ungültige
Eingaben schalten den Filter aus. Der alte gespeicherte Betrag
(`market-opportunities.cost.blueprint-per-run`) bleibt in den
UserDefaults, wird aber nicht mehr gelesen. Der Scan-Hinweis zum
Blueprint-Umfang zeigt auch für ältere gespeicherte Scans den aktuellen Text.

### Ergänzung 28.11.2026: Hub-Chancen – Filter „Blaupause fehlt“

Auftrag des Eigentümers: Filter für Items, deren Blaupause weder am Markt,
in den eigenen Assets noch in öffentlichen Verträgen zu finden ist.
Antworten auf die Rückfragen: Auswahlfeld „Alle / Vorhanden / Fehlt“; als
vorhanden zählen BPO oder BPC (Markt: BPO-Verkaufsorder am Main Hub im letzten
Scan; Verträge: zuordenbare BPC- oder BPO-Verträge in den gewählten
Vertragsregionen; Assets: eigene BPO oder BPC aller Charaktere, an jedem
Standort); nur diese drei Quellen, Erfindung und LP-Store zählen nicht,
Reaktionsformeln werden wie Blaupausen geprüft.
Die Frage nach nicht geladenen Quellen blieb unbeantwortet; der Eigentümer
sagte „fortsetzen“. Umgesetzt ist die vorgeschlagene Empfehlung: Fehlt eine
Quelle (kein Main-Hub-Scan, kein Blueprint-Sync, Vertragsindex nicht bereit)
und die Blaupause ist in den übrigen nicht gefunden, gilt sie als unbekannt
und erscheint nur unter „Alle Blaupausen“; unter dem Auswahlfeld steht, was
nicht geladen ist.

Von Claude festgelegt: Markt ist für alle drei Hub-Ansichten der Main Hub
(dort wird eingekauft); eigene Blaupausen gelten als geladen, sobald
mindestens ein Charakter einen lesbaren Blueprint-Snapshot hat;
Corporation-Blaupausen gibt es im Sync nicht und zählen daher nicht; ein
Vertrag zählt nach `isAttributableBlueprintOffer` (BPC oder BPO, genau ein
Item); das Auswahlfeld steht in der Karte „Ergebnis“ und gilt je Hub sowie
für die Dashboard-Top-5; die Zeilendetails nennen die Quellen.

### Ergänzung 28.11.2026: Logistik – JF-Service-Routen, Mindestpreis und Sammelfracht

Auftrag des Eigentümers (Screenshots des GDSO-Hauling-Rechners): Routen und
Preise von Jump-Freighter-Diensten in den Logistikeinstellungen pflegen und
simulieren; die Kosten sollen überall einfließen, wo Logistik gerechnet wird.
Der Mindestpreis soll Einzelprodukte im Planer nicht verzerren, dafür braucht
es einen Schalter. GDSO rechnet serverseitig; das Ergebnis nennt
„ISK/m³ or % collateral“ und den Mindestpreis.

Antworten auf die Rückfragen:

- Formel je Route wählbar („höherer Wert“ oder „Summe“), neue Routen mit
  „höherer Wert“; danach Mindestpreis, dann Rush.
- Mindestpreis: Vorgabe in den Logistikeinstellungen, im Planer je Plan in
  Schritt 1 überschreibbar („Sammelfracht: nur anteilige Kosten“); alle anderen
  Bereiche folgen der Vorgabe. Sammelfracht schaltet auch die 1-Mio.-Rundung
  des Profil-Kuriers ab.
- Zuordnung automatisch über Sonnensysteme (nur Systeme, keine Regionen); bei
  mehreren passenden Routen die für die Fracht günstigste.
- Bisherige JF-Service-Preise je Etappe bleiben als Ersatzwert, der nur ohne
  passende Route gilt.
- Rush je Etappe und Vergleichsmarkt, immer voll je Vertrag (auch bei
  Sammelfracht); Routen ohne Rush scheiden für eine Rush-Etappe aus.
- Max-Collateral: auf Verträge aufteilen; ein Einzelitem darüber blockiert.
- Rechner: Route wählen, Volumen und Collateral eingeben, Rush ankreuzen, ohne
  Ladelisten-Übernahme. Extras: Aktiv/Inaktiv, Anbieter, Gruppe.

Von Claude festgelegt und im freigegebenen Plan genannt: Stückschätzungen
(Handel-Kacheln, Doktrin-Import/Stück, Einkaufsort-Wahl, Build/Buy- und
Reaktions-Vorbewertung) rechnen ohne Mindestpreis, Rundung und Rush. Eine
Rush-Etappe ohne passende Rush-Route nutzt den Ersatzwert ohne Rush mit
Hinweis. Der Rechner teilt über einem Limit gleichmäßig auf. Zugeordnet wird
nach den Hub-Rollen der Etappe. Die Einkaufsort-Wahl behält bei Kurier und
Ersatzwert ihren bisherigen Summen-Aufschlag.

Bei der Umsetzung zusätzlich festgelegt: Die Hub-Systeme werden beim Rechnen
aus der Production Basis aufgelöst (`ProductionBasis.resolvedLogistics`) und
mit Hub-Chancen-Scans eingefroren, statt jede Rechenstelle umzubauen. Ein Hub
ohne bekanntes System passt zu keiner Route. Die Logistik-Einstellungsseite ist
1.280 pt breit (sonst 1.040 pt), damit die Routentabelle alle Felder
nebeneinander zeigt; Beträge stehen dort kompakt mit exaktem Wert als Tooltip.
„Zurücksetzen“ der Logistikeinstellungen leert wie bisher den ganzen Entwurf,
also auch die Routen. Die Golden-Master-Dateien des Planers wurden neu
aufgenommen; sie vergleichen per Reflection und erhielten nur neue `null`-Felder,
kein bestehender Wert änderte sich.

### Ergänzung 28.11.2026: Hub-Chancen – Filterraster in vier Spalten und Info-Overlay

Auftrag: Filterkarten ohne leeren Platz anordnen, Informationen als Overlay
über eine Schaltfläche neben „Update“. Eigentümerentscheide per Rückfrage:

- Vier Spalten: Produkte über Produktionsklasse, Katalog über Ergebnis,
  Mindestwerte (mit „Mindestwert Ø Tagesbedarf“, vorher in Ergebnis), Kosten
  und Budget über Favoriten. Schmaler bricht das Raster um, Karten einer Zeile
  sind gleich hoch.
- Ins Overlay wandern alle Erklärungen der Filterkarten (bisher ⓘ-Popover und
  graue Hinweistexte). Warnungen zum aktuellen Datenstand bleiben in den
  Karten; „Datenbasis und Erläuterungen“ bleibt unverändert.

Von Claude festgelegt: Das Overlay folgt dem Muster „So rechnet der Planer“
(abgedunkelte Arbeitsfläche, Panel, ✕/Esc/Klick daneben) und heißt „So wirken
die Filter“. Beim Umbruch bleibt die Kartenreihenfolge, es gibt möglichst wenige
Zeilen, die breiteste Zeile wird möglichst schmal (also 2 + 2 statt 3 + 1), und
jede Zeile füllt die volle Breite. Produktarten stehen in drei Spalten. Die
Hilfetexte bleiben zusätzlich als Tooltip an Karten und Schaltern. Die
Erklärung zu „Ergebnis“ verlor den Satz zum Tagesbedarf, der als eigener Punkt
unter „Mindestwerte“ steht; die alten Textschlüssel bleiben in den
Sprachdateien. Die Höhenreserve des oberen Bereichs blieb unverändert.

### Ergänzung 29.11.2026: Hub-Chancen – Datengrundlage als Overlay

Auftrag: „Datengrundlage und Erklärungen“ ebenfalls als Overlay mit
Schaltfläche neben „Update“. Eigentümerentscheide per Rückfrage:

- Allgemeine Hinweise wandern ins Overlay, echte Warnungen bleiben sichtbar.
- Der Stand des Scans („Aktualisiert …“) steht dauerhaft im Seitenkopf und
  zusätzlich im Overlay.

Von Claude festgelegt: „Allgemeiner Hinweis“ heißt Stufe `information` oder der
Code `manufacturing-opportunity.blueprint-cost-scope`. Diese Regel zur
Blueprint-Umlage ist intern eine Warnung, beschreibt aber eine feste
Rechenregel und war eine der beiden Zeilen im Screenshot des Eigentümers.
Alles andere (blockierend, übrige Warnungen, unaufgelöste Produktionsorte,
Nachfragefehler) bleibt in einer schmalen Warnfläche über dem Kalkulator. Die
Schaltfläche heißt „Datengrundlage“, steht rechts neben „So wirken die
Filter“ und ist ohne Scan ausgegraut. Beide Overlays teilen ein Gerüst
(`OpportunityInfoOverlay`), höchstens eines ist offen. Weil die feste
Höhenreserve für den Datengrundlage-Block entfiel, folgt der obere Bereich
jetzt seiner gemessenen Inhaltshöhe (höchstens 420 pt und 48 % der Seite);
der gespeicherte Aufklappzustand `market-opportunities.analysis-basis-expanded`
wird nicht mehr gelesen, der Schlüssel bleibt unangetastet.

### Ergänzung 29.11.2026: Hub-Chancen – Planer-Übergabe über den Hammer

Auftrag (Eigentümer-Screenshot Main-Hub-Chancen): „Zum Planner hinzufügen“
entfernen, dafür gibt es den Hammer. Eigentümerentscheid per Rückfrage: Der
Hammer in den Hub-Chancen übernimmt die bisherige Übergabe der Zeile (Menge,
Runs, ME, TE, Zielmarkt) und hängt sie direkt an den Planer-Entwurf an. Damit
weicht er dort bewusst von der Hammer-Regel vom 09.11.2026 (Item vorwählen,
Runs leer) ab; `AGENTS.md` nennt die Ausnahme.

Von Claude festgelegt: Die Spalte „Aufgabe“ entfällt in allen drei
Hub-Chancen samt Sortierspalte `task`; die Sortierung war nicht gespeichert.
Sichtbar ist der Hammer nach denselben Regeln wie überall (Router, Zielindex
aus dem SDE). Sein Tooltip nennt die Übergabe der Zeile mit dem bisherigen Text
der Schaltfläche; der Tooltip der Spalte „Gegenstand“ erwähnt den Hammer. Die
Texte „Add to Planner“ und der Tooltip der Spalte „Aufgabe“ sind aus beiden
Sprachdateien entfernt.

### Ergänzung 29.11.2026: Hub-Chancen – Blaupausenkosten aus eigenem Besitz oder günstigster Beschaffung

Auftrag (Eigentümer-Screenshot Home-Hub-Chancen): In Main-, Home- und
Coalition-Hub-Chancen müssen die BPCs in die Kosten einfließen. Besitzt der
Eigentümer die Blaupause am Produktionsstandort (BPO oder BPC), entstehen keine
Kosten; sonst muss sie beschafft werden, etwa eine Gila-BPC aus öffentlichen
Verträgen, damit der Vergleich stimmt.

Eigentümerentscheide per Rückfrage:

1. Die Schalter „Eigene BPCs vorhanden“ und „Blueprint-Umlage einbeziehen“
   entfallen; die Blaupausenkosten ergeben sich automatisch. Damit ist die
   Median-Umlage vom 28.11.2026 abgelöst.
2. Eine BPO wird nur angezeigt, nicht eingerechnet. Eingerechnet werden
   BPC-Verträge, LP-Store mit eigenen LP und Erfindung.
3. Als vorhanden zählen nur Blaupausen an einem Fertigungsstandort des
   Produktionsprofils (auch in Containern). Blaupausen anderswo zählen nicht,
   werden aber als Hinweis genannt.
4. Eine Tech-I-Blaupause ohne eigene Kopie und ohne deckenden BPC-Vertrag wird
   ohne Blueprint-Anteil gerechnet und als „BPC-Kosten fehlen“ markiert (wie
   die Regel vom 28.11.2026). BPC-Blaupausen (Tech II/III, LP-Store, Fraktion,
   Storyline) ohne Route bleiben wie bisher unverfügbar.

Von Claude festgelegt: Eigene BPC-Runs am Produktionsort zählen abzüglich der
Runs, die aktive Pläne reservieren (Planer-Regel); nur die übrigen Runs werden
beschafft. Eine BPO am Produktionsort deckt alle Runs. Der Containerbezug läuft
über `AssetWarehouse.rootLocationsByItemID()`, ohne Zuordnung gilt die
`locationID` der Blaupause. Fertigungsstandorte sind alle Orte des
Produktionsprofils mit Fertigung. Ohne Blaupausenstand eines Charakters gilt der
Besitz als unbekannt und jede Blaupause wird beschafft. Für Tech I gilt dieselbe
Vertragsauswahl wie bisher für BPC-Blaupausen (günstigste Abdeckung, Anteil der
genutzten Runs) statt des Medians; deckt kein Vertrag alle übrigen Runs, gilt
„BPC-Kosten fehlen“. Die Regel gilt gemeinsam für Hub-Chancen, Dashboard Top 5,
Doktrin-Bedarf und Lagerverkauf-Abgleich, weil sie dieselbe Kostenrechnung und
dieselben gespeicherten Schalter nutzten. Die UserDefaults-Schlüssel
`market-opportunities.cost.blueprint.enabled` und
`market-opportunities.cost.blueprint.own-rights` bleiben unangetastet, werden
aber nicht mehr gelesen. Die BPO zum Vergleich ist die günstigste
Verkaufsorder am Main-Hub-Markt bzw. der günstigste zuordenbare BPO-Vertrag in
den Vertragsregionen. Nicht mehr verwendete Texte der alten Schalter und der
Umlage sind aus beiden Sprachdateien entfernt.

### Ergänzung 29.11.2026: BPO-Verträge werden erkannt; Vertrags-BPO im Planer zum vollen Preis

Anlass: Bei der Sichtprüfung einer Tech-I-Zeile mit „BPC-Kosten fehlen“
(„Abyssal Asteroid Mining Crystal Type C I“) gab es in The Forge eine einzelne
BPO für 34.000.000 ISK, die weder der Blaupausenfilter noch die BPO zum
Vergleich erkannte. Ursache: Die App erkannte eine BPO im Vertrag nur an
`runs == -1`. ESI liefert Originale aber ohne Kopie-Kennzeichen und ohne Runs,
mit ME/TE; im Index des Eigentümers hatte keine Blaupausen-Zeile `-1`
(126.928 BPC-Zeilen mit Kennzeichen, 18.733 Zeilen ohne, davon 16.535 mit
ME/TE). Der Eigentümer hat die Korrektur beauftragt.

Eigentümerentscheid per Rückfrage: Eine Vertrags-BPO, die der Planer jetzt
erkennt und für die kein BPC-Vertrag die Runs bewertet, zählt einmal mit
ihrem vollen Vertragspreis, wie die Markt-BPO seit 09.11.2026. Damit ist die
Regel vom 30.10.2026, nach der sie ungeklärt blieb, abgelöst.

Von Claude festgelegt: `PublicContractSearchResult.isBlueprintOriginal` gilt
bei `runs == -1` oder bei fehlendem Kopie-Kennzeichen, fehlenden Runs und
vorhandenem ME und TE; ohne ME/TE bleibt die Zeile ungeklärt. Diese Erkennung
nutzen `isAttributableBlueprintOffer`, die Planer-Bewertung (Anzahl und Art der
Vertragsoptionen; vorher wurde eine solche Zeile dort als Kopie eingestuft),
die BPO zum Vergleich in den Hub-Chancen und das BPO/BPC-Kennzeichen der
Vertragsansicht. Der volle Preis ist der Preis des konkret gewählten Vertrags
(`capitalPurchaseCost` der Versorgung), ohne ihn der günstigste zuordenbare
BPO-Vertrag am Main Hub. Die Reihenfolge der Planer-Quellen bleibt; eine
Vertrags-BPO am Main Hub geht damit einer Markt-BPO vor.

### Ergänzung 29.11.2026: Hub-Chancen rechnen Material und ME/TE wie der Planer

Anlass: Planer und Hub-Chancen bewerteten dieselbe Kristallzeile
unterschiedlich (478.920 gegen 610.731 ISK Material): Der Planer kauft an seinen
Einkaufsorten (Nocxium am Home Hub für 780 statt in Jita für 895 ISK) und baut
mit dem ME 10 der gekauften BPO, die Hub-Chancen kauften immer am Main Hub und
rechneten mit ME 0. Der Eigentümer hat beides angeglichen.

Eigentümerentscheide per Rückfrage:

1. Einkaufsorte genau wie im Planer, Vergleichsmärkte eingeschlossen; sie
   werden beim Hub-Scan mitgeladen, eine geänderte Auswahl wirkt ab dem
   nächsten Scan.
2. Ohne ME/TE aus eigener oder gekaufter Blaupause gelten die Planer-Vorgaben
   (Tech I 10/20, Tech II/III 3/2, Fraktion, Storyline und Sonstige 0/0). Das
   ändert T1-Nicht-Module (z. B. Munition, Kristalle) von 0/0 auf 10/20.
3. BPC-Verträge werden wie im Planer nach Vertragspreis plus Material beim ME
   des jeweiligen Vertrags gewählt.
4. Auch Zwischenprodukte und deren Rohstoffe werden an den Einkaufsorten
   bepreist.

Von Claude festgelegt: Die Hub-Chancen nutzen das Einkaufsbuch des Planers
(`PlannerPurchaseBook`) mit denselben Routen (Main über Main → Home, Home ohne
Transport, Coalition über Coalition → Home, Vergleichsmarkt über seine Route).
Die Laufzeit spiegelt die Planer-Auswahl (`planner.purchase-locations.draft.v1`)
beim Start und bei jeder Änderung, damit auch automatische Scans sie kennen.
Der Main-Scan lädt Home-, Coalition- und Vergleichsmärkte vor seiner Rechnung;
Home- und Coalition-Scan verwenden die geladenen Märkte weiter. NPC-Vergleichs-
märkte werden über die Regionsseiten geladen, Struktur-Vergleichsmärkte wie im
Planer; ein nicht ladbarer Ort entfällt mit Scan-Hinweis. Die Zuordnung je Ort
liegt je Material im Scan und wird bei anderen Runs/ME anteilig (größte Reste)
übernommen; der Hintransport läuft je Herkunft. Gekaufte Rohstoffe in selbst
gebauten Zwischenprodukten werden an den Einkaufsorten bepreist, ihr Transport
aber weiter als Main-Hub-Zulieferung gerechnet. ME/TE kommen aus der
Blaupausenquelle: eigene BPO am Produktionsort (beste ME/TE), eigene BPC-Runs
(beste zuerst), gekaufte Verträge in ihrer Zugreihenfolge, sonst Vorgabe;
LP-Store-BPCs 0/0. Gemischte Teile werden je Teil gerechnet und summiert, die
Zeile zeigt ME/TE des größten Teils. Eine eigene ME/TE-Eingabe ersetzt beide
Werte für alle Runs. Die Wahl zwischen Erfindung, Vertrag und LP-Store bleibt
beim günstigsten Blaupausenanteil. Die ME/TE-Bestimmung läuft zentral
(`ManufacturingOpportunityScenarioProjector.scenario`) und damit auch in
Hintergrundprojektion, Wertfilter, Dashboard Top 5, Doktrin-Bedarf und
Lagerverkauf-Abgleich; vorher rechneten Hintergrundprojektion und Top 5 mit
dem Scanwert ME 0.

### Ergänzung 29.11.2026: Eigene BPCs zum Wiederbeschaffungswert, BPO-Kauf, Formeln und Ampel

Anlass: In den Main-Hub-Chancen rechnete die „Apocalypse Navy Issue“ mit
eigener BPC am Produktionsort ohne Blaupausenkosten. Der Eigentümer: Die
Wiederbeschaffung der BPC muss immer in die Kosten, auch wenn sie vorhanden
ist, sonst wird ein Verlustgeschäft verdeckt. Nur eine vorhandene BPO kostet
nichts, es sei denn, sie muss eigens gekauft werden. Dazu eine farbige
Markierung: vorhanden grün, zu kaufen gelb, nicht erhältlich rot. Damit ist
der Teil „Besitz am Produktionsort kostet nichts“ der Ergänzung vom selben Tag
für eigene BPCs und „BPO nur anzeigen“ ersetzt.

Eigentümerentscheide per Rückfrage:

1. Eigene BPC-Runs wie im Planer bewerten: günstigster BPC-Vertrag je Run mit
   mindestens gleichem ME/TE (Planer-Regel vom 20.10.2026); ohne passenden
   Vertrag LP-Store oder Erfindung je Run; ohne jede Quelle rot markieren.
2. BPO-Kauf als günstigster Weg: Der volle BPO-Preis zählt, wenn er günstiger
   ist als der BPC-Weg oder es keinen gibt.
3. Ampel in der Kostenzelle (zweite Zeile farbig, Details im Mouse-Over).
4. Reaktionsformeln wie BPOs: eigene Formel am Produktionsort grün und 0 ISK,
   sonst Kaufpreis gelb, ohne Angebot rot.

Von Claude festgelegt: Ohne passenden Vertrag zählt der günstigere der
bekannten Werte aus LP-Store (Kaufwert je Run unabhängig vom eigenen LP-Stand)
und erwarteter Erfindung; der Kopier-Schätzwert des Planers für T1-Kopien steht
in den Hub-Chancen nicht zur Verfügung, solche Runs bleiben ohne Wert rot.
Eigene BPC-Runs ohne erfasste Kopie gelten für die Vertragswahl als ME 0 /
TE 0. Eine BPO zählt mit vollem Preis (Main-Hub-Markt oder Vertrag, bei
gleichem Preis der Markt); eine Markt-BPO baut mit ME 0 / TE 0, eine
Vertrags-BPO mit ihren ME/TE, unbekannt 0/0. Die Routen werden nur nach dem
Blaupausenanteil verglichen; bei gleichen Kosten gewinnt eine BPC-Route.
Werden eigene BPC-Runs mit einer gekauften BPO kombiniert, zählt neben dem
BPO-Preis weiter der Wert der eigenen Runs (Randfall, nicht gesondert
optimiert). Formeln zählen an den Reaktionsstandorten des Produktionsprofils;
ein BPC-Vertrag ist kein Formelkauf. Ampel: Grün, wenn eigene Blaupausen alle
Runs decken und eigene BPC-Runs einen Wert haben; Gelb, wenn eine Route
beschafft; Rot ohne Route oder bei eigenen BPC-Runs ohne Wert, dann ist auch
der Betrag rot. Für Gelb gibt es einen eigenen Farbton, weil der bisherige
Hinweiston orange ist. Die Regel gilt über die gemeinsame Beschaffungsrechnung
auch für Dashboard Top 5, Doktrin-Bedarf und Lagerverkauf-Abgleich. Der Planer
ist unverändert.

### Ergänzung 29.11.2026: Hub-Chancen – Verkauf am Markt im Kosten-Popover

Anlass: Screenshot der Home-Hub-Chancen mit offenem Kosten-Popover
(„Einherji I“). Der Eigentümer vermisste die Kosten für das Einstellen am
Markt und wollte geklärt haben, dass alles, was für Main oder Home Hub gebaut
wird, am Markt eingestellt werden muss. Befund: Die Hub-Chancen rechnen den
Erlös bereits als Sell-Order zum niedrigsten aktiven Verkaufspreis am
gezeigten Hub und ziehen Verkaufssteuer und Brokergebühr vom Gewinn ab
(100.000.000 − 4.200.000 − 5.000.000 − 51.156.039 = 39.643.961 ISK); sichtbar
war das nur in den Spalten und deren Mouse-Over, nicht im Kosten-Popover.

Eigentümerentscheide per Rückfrage:

1. Darstellung als eigener Abschnitt „Verkauf am Markt“ im Kosten-Popover mit
   Erlös, Verkaufssteuer, Brokergebühr, Nettoerlös, Gesamtkosten und Gewinn
   sowie dem Hinweis „Sell-Order am Hub, kein Direktverkauf“. Die Spalte
   Kosten und der ROI bleiben unverändert (Verkaufsgebühren nicht in den
   Kosten).
2. Gebühren für Preisänderungen der Sell-Order werden nicht eingerechnet, aber
   im Hinweis ausdrücklich genannt.

Von Claude festgelegt: Der Abschnitt steht direkt unter der Kostenzeile,
vor der Materialliste. Der Hinweis nennt den gezeigten Hub (Main, Home oder
Coalition) über dieselbe Hub-Anpassung wie die Spaltenhilfen. Fehlende Werte
bleiben „—“. Rechenregeln sind unverändert.

### Ergänzung 29.11.2026: Logistik – Services oder selbst springen

Anlass: Drei Screenshots der Logistikseite. Der Eigentümer fand die
Einstellungen widersprüchlich: neben den JF-Service-Routen gab es den
Profil-Kurier, die eingetragene Route „Ualx-Jita“ griff nicht, weil die
Etappen noch auf „Profil-Kurier“ standen; eigene Sprünge rechnete die App nur
Home → Coalition; feste Sprungroutenprofile mussten von Hand gepflegt werden.
Gewünscht: erst die Services, dann die eigenen Sprünge, Profile automatisch
per DOTLAN, sofern kein Service angegeben ist.

Eigentümerentscheide per Rückfrage:

- Der Profil-Kurier entfällt ganz (Tarif, 0,5 %, 1-Mio.-Rundung, Panel).
- Regel je Strecke: Automatik = günstigste passende aktive Service-Route,
  sonst eigener Jump Freighter per automatischer DOTLAN-Route; je Strecke auf
  „nur Service“ oder „nur selbst springen“ umstellbar.
- Highsec-Märkte bekommen statt fester Profile ein Feld „Sprungpunkt“
  (Lowsec-System) je Markt (Main Hub und Vergleichsmärkte).
- Ein eigener Jump Freighter (Rumpf, Pilot, Ladung) gilt für alle Strecken,
  auf denen gesprungen wird.
- Vollständige Ersatzwerte werden einmalig in Service-Routen umgewandelt
  (Formel „Summe“, kein Mindestpreis); die Felder entfallen.
- Ein Hauptschalter „Transportkosten in Berechnungen einbeziehen“; der Handel
  rechnet immer mit Transport.
- Streckenübersicht mit einstellbarer Beispielfracht.
- Hub-Chancen: Anlage nicht am Home Hub → kein Transport, sondern Hinweis.

Von Claude festgelegt (in der Planfreigabe genannt):

- Stückschätzung eines eigenen Sprungs = Kosten je Flug ÷ nutzbare Ladung ×
  Stückvolumen (volle Ladung); Mengen zahlen jeden angefangenen Flug.
- Automatik nimmt den Service auch dann, wenn ein Sprung billiger wäre.
- Ist der Sicherheitsstatus eines Markts nicht abrufbar, versucht die App die
  direkte Route; scheitert DOTLAN, steht „nicht verfügbar“ mit Grund.
- „Einkäufe zum Home Hub“ (`includeInboundMaterials`) bleibt Unterschalter.
- Alte Felder (Kurier, Profile, `method`) bleiben dekodierbar; alte Pläne und
  Scans zeigen ihre eingefrorenen Werte.

Bei der Umsetzung zusätzlich von Claude festgelegt:

- Produzierte selbstspringende Capitals springen immer auf eigenem Rumpf,
  sobald ein eigener Jump Freighter (Pilot) eingerichtet ist, auch wenn die
  übrige Fracht Home → Coalition per Service-Route fährt. Vorher blockierte
  ein Capital, sobald die Etappe nicht auf „selbst springen“ stand.
- Bei „Automatik“ mit Rush, aber ohne Route mit Rush, springt der eigene Jump
  Freighter; bei „nur Service“ bleibt die Strecke unverfügbar.
- Gespeicherte Strecken auf „Profil-Kurier“ folgen der Automatik.

Herkunft: ersetzt die Etappenwahl vom 27.10.2026 (Profil-Kurier, selbst
springen, JF-Service) und die Ersatzwerte vom 28.11.2026.

### Ergänzung 30.11.2026: Capitals in der Logistik

Anlass: Frage des Eigentümers, wie Capitals vom Home Hub zum Coalition Hub
gesprungen werden; die Logistikseite erklärte das nicht. Beim Nachsehen fielen
drei Lücken auf: keine Erklärung auf der Seite, ein überholter Hinweis in den
Coalition-Hub-Chancen („Etappe nutzt einen JF-Service, darum keine Fracht“)
und Capital-Routen ohne Sprungpunkt.

Eigentümerentscheid (Rückfrage „alles drei“):

- Die Logistikseite erhält unter „Eigene Sprünge“ einen Abschnitt
  „Capitals“.
- Die Coalition-Hub-Chancen nennen für Capitals unabhängig von der
  Streckenregel denselben Grund: Route und Treibstoff je Rumpf rechnet der
  Planer, die Liste lässt Transport und Gewinn unverfügbar.
- Capital-Routen Home → Coalition nutzen dieselbe Endpunktregel wie die
  Fracht: Sprungpunkt eines Highsec-Hubs, sonst das System des Hubs; ein
  Highsec-Hub ohne Sprungpunkt lässt die Capital-Route mit Grund unverfügbar.

Von Claude festgelegt: Der Planer lädt keine eigene DOTLAN-Frachtroute
Home → Coalition mehr; die Fracht rechnet seit 29.11.2026 mit dem
aufgelösten Tarif, der Abruf war ohne Wirkung. Der Abschnitt nennt nur
Schiffsgruppen, keine einzelnen Schiffsnamen.

### Ergänzung 30.11.2026: Marktaufträge aus der ESI

Anlass: Auftrag des Eigentümers, eine Übersicht aller Marktaufträge aus der
ESI mit System, Item, Anzahl und Preis zu erstellen.

Eigentümerentscheide (Rückfrage):

- Eigener Bereich „Marktaufträge“ in der Gruppe Markt.
- Offene Kauf- und Verkaufsaufträge aller verbundenen Charaktere; keine
  Auftragshistorie.
- Zusätzliche Spalten Kauf/Verkauf, Charakter, Gesamtwert und
  Station/Struktur.
- Anzahl als „verbleibend / ursprünglich“; dafür speichert der Sync die
  ursprüngliche Menge (`volume_total`) zusätzlich.

Von Claude festgelegt:

- Platz direkt nach dem Lagerverkauf-Abgleich, weil die Reihenfolge Handel,
  Handelslogbuch, Marktbestand, Doktrin-Bedarf, Lagerverkauf-Abgleich durch
  frühere Eigentümerentscheide fest ist.
- Ort und System löst der Charakter-Sync auf und speichert sie am Auftrag;
  die Ansicht ruft selbst nichts ab. Ein nicht auflösbarer Ort ändert den
  Datenzustand der Orders nicht (nur Diagnose), damit Handelslogbuch und
  Nettowert unverändert bleiben.
- Gesamtwert = verbleibende Anzahl × Preis; Summen getrennt für Sell- und
  Buy-Orders, nicht addiert.
- Startsortierung System, dann Item; Kauf/Verkauf sortiert Verkauf vor Kauf;
  Anzahl sortiert nach der verbleibenden Menge.
- Preis mit zwei Nachkommastellen, Gesamtwert ohne.
- Schaltfläche „Aufträge aktualisieren“ startet den gemeinsamen Charakter-Sync
  wie im Handelslogbuch.
- Deutsche Bezeichnungen „Sell-Order“/„Buy-Order“ wie bisher in der App.

Nachtrag 01.12.2026 (Auftrag „zwei scrollbare Tabellen, die auf die Seite
passen, eine für Buy, eine für Sell; Sell nach oben“), Eigentümerentscheide per
Rückfrage:

- Die Höhe teilen die Tabellen nach der Anzahl ihrer Orders; jede bekommt
  mindestens ein Viertel.
- Die Spalte Kauf/Verkauf entfällt; die Tabellenüberschrift nennt die Seite
  samt Anzahl und Summe.

Von Claude festgelegt: Jede Tabelle sortiert für sich (Start System, dann
Item); ohne Orders teilen sie die Höhe hälftig; eine leere Tabelle bleibt mit
Hinweis sichtbar.

### Ergänzung 01.12.2026: Marktparameter (Margen-Schwellen) entfernt

Anlass: Frage des Eigentümers (Screenshot Markteinstellungen, Panel
„Marktparameter“), ob „Mindestmarge für Verkäufe“ und „Zielmarge für
Verkäufe“ noch eine Funktion haben, sonst entfernen.

Befund: Die Werte stammen aus dem Konsolidierungsstand (`dff3d36`,
`MarketProfitabilityConfiguration` in `ProductionBasis`). Sie wurden nur
gespeichert, beim Sichern auf Ziel ≥ Mindest geprüft und angezeigt. Keine
Rechnung, kein Filter und kein Planervergleich las sie; die Bewertung
`assessment(for:)` rief nur ein Test auf.

Eigentümerentscheid: entfernen. Modell, Panel, Speicherprüfung und Texte sind
entfernt. Gespeicherte Produktionsbasen mit dem Feld `marketProfitability`
dekodieren weiter; das Feld wird ignoriert und beim nächsten Speichern nicht
mehr geschrieben. Schema, Datenbankpfade und Migrationskette bleiben
unverändert.

### Ergänzung 01.12.2026: Nettowert – BPC-Angebote über dem Produktwert zählen nicht

Anlass: Frage des Eigentümers (Screenshots Nettowert) nach dem Sprung von
452,2 auf 675,1 Mrd. ISK am 29.11.2026 und zurück auf 482,4 Mrd. am
01.12.2026. Befund aus der gespeicherten Historie und dem Vertragsindex: Die
Code-Änderungen vom 29.11.2026 waren nicht die Ursache, die Bewertungsregel
war unverändert (`…-v4`). Der Anteil der Kopien stieg von etwa 31,8 auf
230,9 Mrd. ISK, weil bei drei Bauplantypen zeitweise nur Fantasie-Verträge das
günstigste oder einzige Angebot waren: Augoror Navy Issue (1 Run für
20 Mrd. ISK, Vertrag 238629126, 9 eigene Kopien, etwa 180 Mrd.), Astero
(20 Mrd. ISK, etwa 20 Mrd.) und Phantasm (5 Mrd. ISK). Das Produkt eines Runs
war 41,7 Mio., 88,7 Mio. bzw. 213,4 Mio. ISK wert.

Eigentümerentscheid (Variante A von vier vorgeschlagenen): Ein BPC-Angebot
zählt nur, wenn sein Preis je Run nicht über dem Marktwert des Produkts eines
Runs liegt. Teurere Angebote werden ignoriert; bleibt keines übrig, bleibt die
Kopie unbewertet, statt einen Wert zu schätzen. Abgelehnt: Deckeln auf den
Produktwert (Variante B, wäre ein Wert ohne Vertrag), eine Median-Regel
(versagt bei nur einem Angebot, das betraf 106 der 632 eigenen BPC-Typen und
am 29.11. die Augoror) und Glätten über die Zeit.

Von Claude festgelegt: Produktwert = ESI Average Price des ersten
aufgelösten Fertigungsprodukts (SDE-Reihenfolge), Adjusted Price als
Fallback, mal SDE-Ausstoß je Run (`SQLiteStaticCatalog.manufacturingProducts`,
`DashboardBlueprintValuationBuilder.copyRunValueCeiling`). Ein Angebot genau
auf dem Produktwert ist noch plausibel. Ohne positiven Produktpreis gibt es
keine Grenze, die bisherige Regel gilt dann unverändert (am 01.12.2026 fünf
eigene Typen, etwa Bane und Salvation). Bewertungsregel `…-v5`; gespeicherte
Messpunkte behalten ihren Regelstand, die Messpunkte vom 29. und 30.11.2026
werden nicht nachgerechnet, weil die Vertragsdaten von damals fehlen. Der
Hinweis heißt jetzt „BPC-Stapel ohne plausiblen Vertragspreis“. Der Planer
und die Hub-Chancen sind nicht betroffen, sie nutzen diese Preisfunktion
nicht. Auswirkung mit den Daten vom 01.12.2026: 14 eigene BPC-Typen mit
zusammen etwa 0,18 Mrd. ISK verlieren ihr bisher günstigstes Angebot.

### Ergänzung 02.12.2026: Planer – Stapel je Item und Teilverkäufe

Anlass: Zehn Eingabezeilen „Gila 1 0 0“ ergaben in Schritt 4 („Rentabel?“),
in „Produkte im Plan“ und in der Allianztabelle je zehn gleiche Zeilen.

Eigentümerentscheide per Rückfrage:

- **Stapel:** Alle Zeilen desselben Produkts bilden einen Stapel, unabhängig
  von ME, TE und BPC/BPO. Kosten werden summiert, die Kosten pro Item sind der
  Durchschnitt.
- **Aufteilen:** beliebig viele Teilmengen je Stapel mit eigenen Einheiten und
  eigenem Verkaufsweg. Der Allianzmarkt nimmt seine Einheiten aus dem Stapel,
  der Rest geht an den Hauptverkauf statt unverkauft zu bleiben. Der Erlös
  eines Teils ist exakt aus dem Orderbuch gerechnet.
- **Produktionsübersicht:** Die Zeilen bleiben je Eingabezeile; jede trägt
  ihren Anteil nach Einheiten an Erlös und Gewinn des Stapels, das Ziel heißt
  bei Aufteilung „Aufgeteilt“.

Von Claude festgelegt: Stapel nach aufgelöster Type-ID des Endprodukts; die
Wahl liegt unter der ersten Eingabezeile des Stapels. Nur Pläne mit
`stacksSalesByProduct` stapeln, ältere Snapshots behalten einen Verkauf je
Zeile. Der Sofortverkauf bewertet den ganzen Stapel gegen die Buy Orders; die
dafür nötige Ordertiefe liegt als `buyOrderDepth` am Sofortverkauf im
Snapshot, damit Teilmengen ohne Neuberechnung exakt bewertet werden.
Sofortverkäufe am selben Hub teilen sich die Buy Orders in der Reihenfolge
Hauptverkauf, dann Teilverkäufe; Sell Orders und Verträge rechnen je Einheit.
Kosten und Ausgangstransport gehen nach Einheiten auf die Teile. Ein
aufgeteilter Stapel ist nur rentabel, wenn jeder Teil es ist; er hat keinen
Mindestpreis. **Aufteilen** schlägt die Hälfte des Hauptverkaufs am besten
anderen Hub-Verkauf vor. Allianz mit weniger als dem Rest neben den
Hub-Teilen wird Teilverkauf, sonst Hauptverkauf. **Entfernen** in Schritt 4
nimmt alle Zeilen des Stapels heraus.

## 03.12.2026: Industrie – Produktionsübersicht aus ESI-Jobs

Anlass: Der Eigentümer möchte die Produktionsübersicht umgestalten. Statt der
Zeilen aus „Produktion erfassen“ im Planer soll sie die Produktion aus der
ESI zeigen. Für eine richtige Übersicht wird unterschieden, welche Produkte
zum Verkauf sind und welche verbraucht oder weiterverarbeitet werden, von Hand
eingestellt wie im Handelslogbuch. Status: geplant, Umsetzung als Prompt-Reihe
P1–P7 in [PRODUKTIONSUEBERSICHT_ESI_PLAN.md](../PRODUKTIONSUEBERSICHT_ESI_PLAN.md).

Antworten des Eigentümers auf die Rückfragen:

1. ESI ersetzt die Planerzeilen. Die bisherigen Zeilen bleiben unverändert und
   lesbar in einer umschaltbaren Ansicht „Planer-Archiv“, mit Doppelklick in
   den historischen Plan. „Produktion erfassen“ entfällt, ebenso die Tafel
   „Letzte fünf Produktionen“ im Planer.
2. Eine Zeile je ESI-Job.
3. Umfang: ausgelieferte Fertigungs- und Reaktionsjobs der Charaktere, dazu
   laufende, pausierte und fertige, noch nicht ausgelieferte Jobs mit
   Status-Spalte sowie Erfindung und Kopieren als eigene Zeilen. Keine
   Corporation-Jobs, keine ME/TE-Forschung.
4. Verwendungen: Verkauf in Main, Home oder Coalition Hub, Verkauf an Allianz,
   Weiterproduktion, Verbrauch, Nicht festgelegt. Vorbelegung: „Weiterproduktion“,
   wenn das Produkt laut SDE Material eines später gestarteten eigenen Jobs oder
   eines aktiven Plans ist, sonst „Nicht festgelegt“; eine Handwahl wird nie
   automatisch überschrieben. Ein von Hand gesetztes „Nicht festgelegt“ ist eine
   feste Handwahl; „Vorschlag wiederherstellen“ löscht sie.
5. Material = Eigenkosten der Kette (eingefrorene Bewertung „Rohertrag
   (Kette)“), der Marktwert im Tooltip. Laufende Jobs werden vorläufig zum
   Starttag-Preis bewertet und mit „~“ gezeigt; eingefroren wird erst bei
   Auslieferung. Erfindung: Erfindungsinputs zum 30-Tage-Preis am Starttag;
   Kopieren: nur Jobkosten.
6. Plan-VK: aktueller bester Sell am Ziel-Hub, überschreibbar; ohne Hub-Scan
   in der Sitzung der letzte Marktbestand-Punkt. Allianz nur von Hand.
7. Logistik: Ausgangstransport vom Produktionssystem zum Ziel-Hub aus den
   Logistik-Einstellungen; ohne Strecke „—“ mit Hinweis; von Hand
   überschreibbar.
8. Allianzgebühr 0 % wie die Planer-Annahme, je Zeile änderbar; echte
   Vertragsgebühren aus dem Journal mindern den realen Erlös, wenn sie dem
   Vertrag zuordenbar sind.
9. Verkäufe automatisch aus der Wallet, von Hand korrigierbar. Gemeinsames FIFO
   mit dem Handelslogbuch: der älteste offene Zugang (Kaufdatum bzw.
   Fertigstellung) des passenden Ziel-Hubs zuerst. Gespeicherte Zuordnungen
   bleiben unverändert. Verträge mit genau einer Item-Sorte gehen automatisch
   nur an Zeilen „Verkauf an Allianz“. Eine gelöste Zuordnung wird von der
   Automatik ausgeschlossen und wartet auf Handzuordnung.
10. Real Gewinn = Erlös der verkauften Units minus volle Prod.-kosten, wie in
    der heutigen Übersicht.
11. Startdatum einstellbar wie der Logbuch-Importbeginn, Vorgabe 20.11.2026
    (Tag nach der letzten Planerzeile), bezogen auf den Jobstart.
12. System: Die Jobhistorie wird erweitert (Schema 7) und speichert ab jetzt
    System und Anlagenname aus dem Sync.
13. Ansicht wie die Produktionsstatistik: Filter Charakter, Zeitraum und
    „Anzeigen“ (Alle, Verkauf, Weiterproduktion, Verbrauch, Nicht festgelegt,
    Laufend; Vorgabe Alle), alle Zeilen auf einer Seite. Die Summenkarten
    zählen nur ausgelieferte Verkaufszeilen in Charakter und Zeitraum, mit dem
    Zusatz „+ n laufend“.
14. Umsetzung als nummerierte Prompt-Reihe.

Von Claude festgelegt (zur Abnahme):
- Benutzerdaten (Verwendung, Plan-VK, Logistik, Allianzgebühr,
  Produktionsverkäufe, Ausschlüsse, Startdatum) liegen in
  `trade/trade-logbook.sqlite` (Schema 5), nicht in der Jobhistorie: Das
  gemeinsame FIFO muss Logbuch- und Produktionsverkäufe in einer Transaktion
  schreiben, und beide Dateien laufen im WAL-Modus. Die Jobhistorie bleibt bei
  ESI-Fakten und eingefrorenen Bewertungen.
- Der Vorschlag wird live berechnet, gespeichert wird nur die Handwahl.
- Bei gleichem Zugangsdatum geht ein Logbuch-Eintrag vor einer Produktion;
  ohne Produktionszeilen bleibt die bisherige Logbuch-Reihenfolge exakt.
- Die Broker-Gebühr eines zugeordneten Marktverkaufs wird bei der Zuordnung
  eingefroren.
- Eigenes Raster wie im Handelslogbuch statt nativer Tabelle
  (Kontrollkästchen mit Umschalt-Bereichsauswahl, etwa 27 Spalten).
- Statusrang Läuft, Pausiert, Fertig, Ausgeliefert; Verwendungsrang Main,
  Home, Coalition, Allianz, Weiterproduktion, Verbrauch, Nicht festgelegt.

Befund bei der Planung: PRODUCT.md nennt für den Allianzverkauf im Planer eine
vorausgefüllte Gebühr von 2 %. Der Code verwendet ohne Handrate und ohne
bestätigten Vertragsgebührensatz 0 % (`PlannerAllianceSaleInput.feeRate`).
Die Doku wird in P7 an den Code angepasst.

## 04.12.2026: Industrie – Produktionsübersicht aus ESI-Jobs, P3

Vor der Umsetzung des gemeinsamen FIFO (P3) geprüft: In der Zuordnung der
ESI-Journal-Ref-Typen (`esi/eve-glue`, `wallet_journal_ref.py`) tragen alle
Vertrags-Ref-Typen 63–84 die Vertrags-ID, darunter `contract_price` (71),
`contract_brokers_fee` (72), `contract_sales_tax` (73), `contract_deposit` (74),
`contract_deposit_sales_tax` (75) und `contract_deposit_refund` (82). Die
Zuordnung einer Vertragsgebühr zum Vertrag ist damit eindeutig; das Projekt
verknüpft sie bei öffentlichen Verträgen schon über die exakte Vertrags-ID.

Antworten des Eigentümers:

1. **Sammelbuchung aus Kaution und Steuer** (`contract_deposit_sales_tax`):
   Die Vertragsgebühr gilt als unbekannt. Netto und Real Gewinn der Zeile
   zeigen „—“ mit Hinweis; nichts wird geschätzt.
2. **Sperre durch „Lösen“ und „Keine Produktion“:** Sie gilt für das ganze
   gemeinsame FIFO. Weder Logbuch noch Produktion nehmen die Buchung
   automatisch; sie bleibt in „Nicht zugeordnete Verkäufe“ von Hand
   zuordenbar.

Folge: Das Handelslogbuch bekommt Schema 6 mit der Markierung
`production_job_sales.contract_fee_unknown`.

## 04.12.2026: Industrie – Produktionsübersicht aus ESI-Jobs, P5

Antworten des Eigentümers vor dem Bau der Ansicht:

1. **Startsortierung:** Datum, neueste zuerst (Fertigstellung absteigend,
   laufende Jobs nach ihrem erwarteten Ende), wie das Handelslogbuch.
2. **Allianzgebühr:** Bei Zeilen „Verkauf an Allianz“ öffnet ein Klick in die
   Steuerspalte das Feld für den Satz in Prozent; angezeigt wird der
   ISK-Betrag, der Satz steht im Tooltip. Keine eigene Spalte.

## 04.12.2026: Industrie – Produktionsübersicht aus ESI-Jobs, P7 (Richtigstellung)

Der Planungsbefund vom 03.12.2026 („PRODUCT.md nennt 2 %, der Code verwendet
0 %“) war ungenau. Beides stimmt für verschiedene Stellen: Die Allianztabelle
in Schritt 4 füllt das Gebührenfeld einer neuen Zeile mit 2 % vor
(`PlannerAllianceSaleRow.defaultFeePercent`). Erst ein leeres Feld nutzt den
bestätigten öffentlichen Vertragssatz des Lieferhubs oder die 0 %-Annahme
(`PlannerAllianceSaleInput.feeRate == nil`). PRODUCT.md beschreibt das jetzt
genau so; die Rechenregel bleibt unverändert. Die Produktionsübersicht aus
ESI-Jobs rechnet Allianzverkäufe ohne eingetragene Gebühr mit 0 %
(Eigentümerentscheid 03.12.2026).

## 04.12.2026: Industrie – Produktionsübersicht, Filter nach Jobart

Auftrag des Eigentümers: Die Industriejobs der Produktionsübersicht aus
ESI-Jobs brauchen einen Filter für die Gruppen Fertigung, Reaktion und so
weiter. Entscheide nach Rückfrage:

- **Form:** Mehrfachauswahl in einem Kategorie-Menü wie in der
  Produktionsstatistik (Fertigung, Reaktion, Erfindung, Kopieren), mit „Alle
  Kategorien zeigen“ und „Nur Fertigung und Reaktion“. Vorgabe sind alle
  Kategorien; die Wahl gilt für die Lebensdauer der Ansicht.
- **Karten:** Die Kategorien grenzen wie Charakter und Zeitraum auch die
  Karten ein. Nur „Anzeigen“ wirkt weiter allein auf die Tabelle.

## 04.12.2026: Markt – Offene Sell-Orders den Produktionen zuordnen

Anlass: Der Eigentümer möchte, dass die Produktionsübersicht aus ESI-Jobs und
die Marktaufträge mit allen Marktorders der Charaktere automatisch verknüpft
werden und daraus der potenzielle Gewinn entsteht. Bisher verbindet nur der
gemeinsame Wallet-FIFO abgeschlossene Verkäufe mit Logbuch und Produktion;
offene Orders ordnet nichts zu. Status: geplant, Umsetzung als Prompt-Reihe
O1–O6 in [SELL_ORDER_ZUORDNUNG_PLAN.md](../SELL_ORDER_ZUORDNUNG_PLAN.md).

Antworten des Eigentümers auf die Rückfragen:

1. **Anzeige in beiden Ansichten:** Die Produktionsübersicht bekommt die
   Spalte „Gelistet“, die Sell-Tabelle der Marktaufträge neue Spalten und die
   Summe im Tabellenkopf.
2. **Prog. Gewinn verfeinern:** Gelistete Units rechnen mit ihrem echten
   Order-Preis, nur der ungelistete Rest mit dem Plan-VK. Es gibt keine
   zusätzliche Gewinnspalte; der Tooltip schlüsselt auf.
3. **Zeilen ohne Handwahl einbeziehen:** Neben Zeilen mit „Verkauf in“ dem
   Hub der Order nehmen auch Zeilen ohne Handwahl mit Vorschlag „Nicht
   festgelegt“ Order-Units. Sie bekommen „Verkauf in <Hub>“ automatisch
   gespeichert, markiert „aus Order“ und änderbar, damit spätere
   Wallet-Verkäufe ebenfalls folgen. Handwahl und „Weiterproduktion“ bleiben
   unberührt. Damit ändert sich die Regel vom 03.12.2026, dass eine Zeile nur
   nach einer Handwahl Verkäufe nimmt: Es zählt jetzt die Verwendung von
   Hand oder aus einer Sell-Order.
4. **Logbuch im gemeinsamen FIFO:** Offene Logbuch-Einkäufe desselben Items
   am selben Ziel-Hub konkurrieren um die Order-Units wie im Wallet-FIFO,
   damit die Zuordnung der Order zur späteren Zuordnung ihrer Verkäufe passt.
   Die Marktaufträge zeigen den Logbuch-Anteil mit seinem Gewinn aus den
   Logbuch-Kosten.
5. **Broker zum aktuellen Hub-Satz:** Für Units in einer eingestellten Order
   zieht der potenzielle Gewinn Order-Preis × Units × aktuellen Broker-Satz
   des Hubs ab, wie die bei der Wallet-Zuordnung eingefrorene Broker-Gebühr.
   So passen Prog. Gewinn und späterer Real Gewinn zusammen.
   Relist-Gebühren sind nicht enthalten.
6. **Units ohne Zugang:** Hat eine Order mehr Units, als Produktion und
   Logbuch offen haben, bewertet „Pot. Gewinn“ nur die zugeordneten Units.
   Der Rest steht als „ohne Zugang“ im Tooltip, der Tabellenkopf zählt
   solche Orders.
7. **Spalten der Marktaufträge:** „Aus Produktion“ und „Aus Logbuch“ (je
   Units), „Kosten/Einheit“ (gewichteter Mittelwert) und „Pot. Gewinn“, alle
   sortierbar.
8. Umsetzung als nummerierte Prompt-Reihe.

Von Claude festgelegt (zur Abnahme, Einzelheiten im Plan, Abschnitt A):
- Charakterunabhängige Zuordnung wie im Wallet-FIFO.
- Orders im Zustand fresh, partial oder stale zählen; fehlende Orderdaten
  einzelner Charaktere werden genannt.
- Orders nach Ausgabezeit, Kandidaten nach der bestehenden FIFO-Ordnung; ein
  Zugang zählt nur, wenn er vor der Ausgabe der Order bestand.
- Nur Orders an konfigurierten Hub-Orten werden zugeordnet.
- Die Order-Zuordnung wird live berechnet; gespeichert wird nur die
  automatische Verwendung (Logbuch Schema 7, `usage_origin`). Sie bleibt nach
  dem Ende der Order und entsteht im Abgleich vor dem Verkaufsdurchlauf.
- Lage und Inhalt der Spalte „Gelistet“; die Marktaufträge laden die
  Produktionsübersicht beim Öffnen und nach jedem Sync.

## 05.12.2026: Industrie – Produktionsübersicht, Überarbeitung der Industriejobs

Anlass: Der Eigentümer hat die Tabelle „Industriejobs“ geprüft (Screenshot).
Die Logistik fehlte, damit auch Prod.-kosten und Gewinn bei Jobs wie Svipul,
Loki und Tengu. Steuern fehlten teilweise, der Real Gewinn war nur teilweise
berechnet, verkaufte Jobs ließen sich nicht abtrennen, und die Tabelle war zu
breit. Diagnose an einer Lesekopie der Daten: Der Home Hub liegt in UALX-3,
die Jobs liefen in B9E-H6 (konfigurierte Struktur, kein Hub-System). Die
Übersicht kannte nur Strecken ab einem Hub am Produktionsort, deshalb stand
die Logistik auf „—“, und alles Abgeleitete blieb unbekannt. Gelistet und
Verkauft passten zu Orders und Wallet; die Spalten lagen rechts außerhalb des
sichtbaren Bereichs.

Antworten des Eigentümers auf die Rückfragen:

1. **Logistik wie im Planer:** Jede konfigurierte Produktionsstruktur zählt
   als Produktionsbasis am Home Hub. Verkauf im Home Hub kostet 0, Main und
   Coalition rechnen mit der vorhandenen Strecke ab Home Hub. Ein Transport
   zwischen Struktur und Home Hub wird nicht gerechnet.
2. **Verkaufte Jobs gruppieren:** Abgeschlossene Zeilen stehen in einer
   eigenen, einklappbaren Tabelle „Abgeschlossen“ unter der Haupttabelle
   (eingeklappt, gleiche Spalten und Sortierung); die Haupttabelle zeigt nur
   Offenes.
3. **Abgeschlossen** ist eine ausgelieferte Verkaufszeile, deren Einheiten
   alle verkauft sind, und eine ausgelieferte Zeile mit Verwendung
   Weiterproduktion oder Verbrauch. Vor der Auslieferung verkaufte Jobs
   bleiben offen.
4. **Spalten-Menü mit Gruppen** wie die Kategorien der Produktionsstatistik:
   Job (Charakter, System), Blaupause (Runs, ME, TE), Kostendetails
   (Material, Install., Logistik, BPO/BPC, Steuer, Broker) und Planwerte
   (Verkauf ges., Min. +10 %, Marge). Vorgabe: Job und Planwerte; die Wahl
   bleibt gespeichert. Dazu schmalere Spalten.
5. **Echte Werte für Verkauftes:** Verkauf ges., Steuer und Broker rechnen
   verkaufte Einheiten mit den Werten laut Wallet, offene Einheiten mit
   Plan-VK und aktuellen Sätzen; der Tooltip zeigt die Aufteilung. Prod.-kosten
   bleiben unverändert.
6. **Allianzgebühr wie im Planer:** Ohne eingetragenen Satz gilt die
   bestätigte öffentliche Vertragsgebühr des Home Hubs, sonst 0 %. Das ändert
   die 0 %-Vorgabe vom 03.12.2026. Hinweis: Für UALX-3 ist derzeit keine
   Vertragsgebühr bestätigt, praktisch gilt also bis zur Bestätigung weiter
   0 %.
7. **Gelistet und Verkauft:** kein Rechenfehler, die Spalten waren nur nicht
   sichtbar; keine Regeländerung.

Von Claude festgelegt, vom Eigentümer am 05.12.2026 bestätigt:
- „Konfigurierte Struktur“ heißt: Die Anlage des Jobs ist per Struktur-ID
  eine der Strukturen in Daten & Einstellungen. Fremde Anlagen im selben
  System bleiben ohne Strecke. Liegt eine Struktur selbst an einem Hub-Ort oder
  in einem Hub-System, gilt dieser Hub.
- Die Vertragsgebühr eines Vertragsverkaufs (Maklergebühr und
  Vertragssteuer zusammen) steht in der Steuerspalte, wie die Allianzgebühr.
- Verkauf/Einheit bleibt der Plan-VK; eine ganz verkaufte Zeile ohne Plan-VK
  zeigt dort weiter „—“.
- Die Gruppe „Abgeschlossen“ ist bei jedem Öffnen eingeklappt (nicht
  gespeichert). Ihre Zeilen sind nur aufgeklappt auswählbar; beim Einklappen
  fallen sie aus der Auswahl.
- Wird die sortierte Spalte ausgeblendet, gilt wieder Datum, neueste zuerst;
  eine offene Eingabe in einer ausgeblendeten Spalte wird gespeichert. Tab
  springt nur zwischen sichtbaren Feldern.
- Neue Breiten: Datum 104, Status 80, Charakter 116, Produkt 196, System 92,
  Beträge 88 (Plan-VK, Prog. und Real Gewinn 100), Gelistet 64, Verkauft 76,
  Verwendung 156 Punkte.

## 05.12.2026: Navigation – Reaktionen unter Kaufanalysen

Anlass: Der Eigentümer hat Kaufanalysen und Reaktionen nebeneinander
verglichen (zwei Screenshots) und gefragt, ob die Reaktionen unter die
Kaufanalysen passen. Befund im Code: Beide Analysen lesen ihre Märkte aus
`productionBasis.marketHubSnapshots`, die Reaktionsanalyse verwendet die
Refresh-Kennung und das 5-Minuten-Fenster der Mondmaterial-Kaufanalyse, und
das Dashboard führt Reaktionen, Mondmaterialien und Mineralien bereits als
gemeinsame Analysegruppe. Reaktionen verbrauchen die Mondmaterialien und
vergleichen Herstellen mit Kaufen.

Entscheid des Eigentümers (Vorschlag angenommen):
- Reaktionen sind kein eigener Eintrag der Seitenleiste mehr, sondern der
  dritte Reiter **Reaktionen** unter **Kaufanalysen**, nach Mondmaterialien
  und Mineralien. Der Bereich heißt weiter „Kaufanalysen“ und bleibt in der
  Gruppe Markt; die Seitenleiste hat 14 statt 15 Ziele, Industrie enthält
  Planer, Baupläne und Produktion.
- Rechnung, Handelsplatz- und Runs-Auswahl auf der Seite, Reaktionsanlage aus
  den Industrieeinstellungen und die gespeicherten Schlüssel
  `reactions.market-hub-id` und `reactions.analysis-runs` bleiben unverändert.

Von Claude festgelegt (zur Abnahme):
- Eigene Reiterliste `PurchaseAnalysisPage` statt eines dritten Falls in
  `MaterialPurchaseAnalysisKind`, damit die Materialrechnung und ihre
  Laufzeitzustände unberührt bleiben.
- Der Dashboard-Link „Reaktionen öffnen“ öffnet Kaufanalysen → Reaktionen mit
  einmaligem Negativfilter; die gemerkte Unterseite gilt wie bei den anderen
  Reitern je Fenster.

## 05.12.2026: Industrie – Wissenschaftsaufträge entfernt

Anlass: Der Eigentümer hält den Button „Wissenschaftsaufträge“ in den
Bauplänen für überflüssig (zwei Screenshots), weil er dort keine Aufträge
dokumentiert und Wissenschaftsjobs ohnehin aus der ESI kommen. Befund im Code:
Der Dialog war die einzige Stelle, an der Kopier-, Forschungs- und
Inventionsaufträge angelegt und archiviert wurden. Jeder gespeicherte, nicht
archivierte Auftrag floss in jede Planer-Rechnung ein: Bauplan-Versorgung,
ME/TE, Kosten, reservierte Input-BPC-Runs und Wartezeiten im Zeitplan.

Entscheid des Eigentümers (Rückfrage, empfohlene Variante):
- Button, Dialog und Eingabemaske entfallen, und der Planer rechnet nicht mehr
  mit gespeicherten Wissenschaftsaufträgen.
- Vorhandene Datensätze bleiben unverändert als nicht mehr verwendete Altdaten
  im Arbeitsdatenverbund und in Sicherungen, wie früher Projekte und
  Preisprofile.

Von Claude festgelegt (zur Abnahme):
- Ein Planer-Entwurf von vor dem Entscheid kann noch Versorgung aus solchen
  Aufträgen halten. Der Planer verwirft sie beim Öffnen samt der Bauplanwahl,
  die sie gesetzt hatte; diese Baupläne wählt er wieder selbst. Erkennungsmerkmal
  ist ein Versorgungsplan mit Wissenschaftsjobs, den nur der entfernte Dialog
  erzeugte.
- Mit der Einspeisung entfallen die Revisionsprüfung nach der Berechnung
  („Wissenschaftsaufträge oder Ausgangsdaten wurden während der Berechnung
  geändert“) und der ESI-Bestand, den der Planer nur für den Dialog an den
  Controller meldete. Das Info-Panel nennt im Schritt „Aktiven Plan speichern“
  deshalb nur noch, dass eine abgebrochene Berechnung den bisherigen Plan
  behält.
- Der Kern behält die Planung von Wissenschaftsjobs in Versorgungsplänen; sie
  wird nur nicht mehr gespeist. Gespeicherte Pläne mit solchen Jobs zeigen ihre
  damaligen Werte unverändert.

## 05.12.2026: Industrie – BPC-Kosten aus dem Median der Vertragsangebote

Anlass: Der Eigentümer meldete per Screenshot, dass ein Gila in der
Produktionsübersicht rund 1,26 Mrd. ISK Produktionskosten zeigt. Diagnose an
einer Lesekopie der Daten: Material (160,7 Mio.) und Installation (1,3 Mio.)
waren plausibel. Die BPC-Kosten betrugen aber 1,10 Mrd. ISK je Run, weil sie
der Mittelwert über 34 zurechenbare Einzel-BPC-Verträge waren. Einer davon
bot eine 1-Run-Gila-Kopie für 36 Mrd. ISK an, die übrigen lagen bei 30 bis
45 Mio. ESI-Jobs sind mit keinem Planer-Plan verknüpft, Plankosten je Job
gibt es daher nicht.

Antworten des Eigentümers auf die Rückfragen:

1. **Median statt Mittelwert:** Die BPC-Kosten einer Kopie ohne eigene
   Erfindung sind der Median von Vertragspreis ÷ Runs über die zurechenbaren
   Einzel-BPC-Verträge im eingestellten Regionsbereich, × Job-Runs. Das gilt
   für Produktionsübersicht und Produktionsstatistik, die dieselben Werte
   nutzen. Abgelehnt wurden die Planer-Regel (günstigstes Angebot mit
   mindestens gleichem ME/TE) und der Mittelwert mit Obergrenze.
2. **Rückwirkend mit Materialketten:** Alle eingefrorenen BPC-Kosten werden
   einmal mit den Angeboten zum Zeitpunkt der Neuermittlung neu bewertet,
   ebenso alle Materialbewertungen, deren Eigenkostenkette die BPC-Kosten
   früherer Jobs enthält (Regel 5). Die Preisverläufe werden dafür erneut über
   ESI geladen.

Von Claude festgelegt (Abnahme offen):
- Jeder Vertrag zählt einmal; bei gerader Anzahl gilt der Mittelwert der
  beiden mittleren Preise je Run. Ohne Angebot bleibt es bei 0 ISK mit
  Warnung, die Erfindungskosten haben weiter Vorrang.
- Originale und Kosten aus eigener Erfindung der Regel 2 werden unverändert
  in Regel 3 übernommen (gleicher Betrag, gleicher Bewertungszeitpunkt). So
  wird ein Original, das inzwischen nicht mehr im Snapshot steht, nicht zur
  Kopie, und eine Erfindungsschätzung behält ihre damaligen Preise.
- Bei der Neubewertung behält ein Job, dessen Kopie inzwischen verbraucht
  ist, die ME, die seine frühere Bewertung aus der Blaupause übernommen hatte,
  statt auf die Hammer-Vorgabe zurückzufallen.
- Die Spalte heißt in der Datenbank weiter `average_price_per_run`, das
  Swift-Feld weiter `averagePricePerRun`; ab Regel 3 steht dort der Median.

## 05.12.2026: Nettowert – Übergaben zwischen eigenen Charakteren

Anlass: Der Eigentümer fragte per Screenshot nach einem Absturz der Assets im
Nettowert-Verlauf (412,8 → 238,6 Mrd. ISK am 05.12.2026). Diagnose an einer
Lesekopie der Daten: Rund 3.300 Items in Containern einer Struktur waren von
einem Charakter zu einem anderen eigenen Charakter gewechselt. ESI hält die
Asset-Liste jedes Charakters bis zu einer Stunde vor. Beim Abruf war die Liste
des abgebenden Charakters schon nach der Übergabe erstellt, die des
empfangenden noch davor; die Container standen in keiner der beiden Listen.

Entscheid des Eigentümers: Variante B aus dem Vorschlag. Die App erkennt
solche Abgänge über die Item-IDs, markiert die Bewertung als vorläufig, zeigt
Anzahl und letzten bekannten Wert, ohne ihn einzurechnen, und bewertet nach
Ablauf der älteren ESI-Listen automatisch neu. Abgelehnt wurden ein reiner
Hinweis über die Zeitstände (Variante A) und das Weiterzählen des Werts als
Schätzung (Variante C).

Von Claude festgelegt (Abnahme offen):
- Verfolgt werden nur zusammengesetzte Items ohne Bauplan (ESI
  `is_singleton`, z. B. Container und Schiffe) mit ihrem ganzen abgegangenen
  Inhalt. Lose Stapel und Baupläne verschwinden laufend durch Zusammenlegen,
  Verkaufsaufträge, Jobmaterial und installierte Baupläne und würden echte
  Übergaben überdecken.
- Ein Abgang wird höchstens sechs Stunden gemerkt. Abgänge ohne bekannten
  Wert (z. B. eine zugestellte Asset-Safety-Hülle) lösen keinen Hinweis aus.
- Als angekommen gilt ein Item, das in der aktuellen Liste irgendeines eigenen
  Charakters oder einer zugänglichen Corporation steht. Nur Charakterlisten
  mit Wert zählen als mögliche Empfänger; Corporation-Listen nicht.
- Fehlt einer Liste der ESI-Zeitstand (vor dem 05.12.2026 gespeichert), zählt
  ihr Abrufzeitpunkt, der nie vor dem ESI-Stand liegt. Ohne `Expires` gilt
  eine Stunde nach diesem Stand als Ablauf.
- Der letzte bekannte Wert wird zum Bewertungszeitpunkt mit denselben Regeln
  wie die Assets berechnet, einschließlich der Bauplan-Datensätze der
  abgegangenen Baupläne. Die Bewertungsrichtlinie bleibt v5, weil sich die
  eingerechneten Werte nicht ändern; die Bewertung ist nur unvollständig.
- Die Nachbewertung startet 30 Sekunden nach Ablauf der ältesten betroffenen
  Liste, liest nur die betroffenen Charaktere neu, bewertet alle und ersetzt
  den Tagespunkt. Sie läuft höchstens dreimal in Folge, nur mit
  Hintergrunddiensten, und wartet auf laufende Synchronisierungen und
  Bewertungen.
- Sichtbar ist der Zustand in der Nettowert-Ansicht (Hinweis unter den Karten,
  Zeile in der Assets-Karte, Hinweis beim gewählten Tag, Ring am Tagespunkt
  der Gesamtlinie). Das Dashboard zeigt wegen der unvollständigen Bewertung
  „Bekannt: …“, aber keinen eigenen Hinweis.

## 07.12.2026: Industrie – Produktionsübersicht, Fensterbreite und Spalte „Start“

Auftrag des Eigentümers (Screenshot ESI-Jobs): Tabellenbreite und Fenster
passen sich nicht an den Bildschirm an; zusätzlich soll ein Startdatum als
sortierbare Spalte erscheinen. Entscheide nach Rückfrage:

- **Breite:** Seite, Filterzeile und Sammelaktionen passen sich immer ans
  Fenster an und brechen bei Bedarf um. Die Industriejobs-Tabelle füllt die
  Breite ihrer Tafel, zusätzlicher Platz geht vor allem an „Produkt“. Ist das
  Fenster zu schmal, behalten die Spalten ihre Mindestbreite und nur die
  Tabelle scrollt waagerecht in ihrer Tafel.
- **Spalte „Start“:** ganz links, vor der bisherigen Spalte „Datum“, die
  seitdem „Ende“ heißt (Inhalt unverändert). Die Vorgabe-Sortierung bleibt
  Ende, neueste zuerst.
- **Sichtbarkeit:** „Start“ ist wie „Ende“ und „Status“ immer sichtbar, keine
  Spaltengruppe.

Von Claude festgelegt, vom Eigentümer mit der Abnahme in der App am
08.12.2026 bestätigt: Produkt wächst zuerst bis 340 pt, der
Rest verteilt sich auf alle Spalten im Verhältnis ihrer Mindestbreite. Ein
gespeicherter Job ohne Start zeigt „–“ und steht beim Sortieren wie jeder
fehlende Wert; „Jobs ab“ und die Verkaufszuordnung nehmen dann weiter das
Ende. Die Zeilen der nicht zugeordneten Verkäufe brechen in drei Blöcken um
(Verkauf, Herkunft, Aktionen); die Aktionen stehen dadurch direkt hinter der
Charakter-Spalte statt rechtsbündig.

## 07.12.2026: Handel – Verkaufsliste des Handelslogbuchs, Steuer und Reingewinn

Auftrag des Eigentümers (Screenshot Verkäufe): Bei Marktverkäufen soll die
beim Verkauf tatsächlich anfallende Steuer erscheinen, dazu je Verkauf und je
Item der Reingewinn nach Abzug aller Kosten zwischen Produktion bzw. Einkauf
und Verkauf. Ursache der leeren Spalte „Steuer/Gebühr“: ESI liefert die
Buchung `transaction_tax` ohne Transaktions-Kontext, die Verknüpfung über den
Kontext fand deshalb keine Steuer. Entscheide nach Rückfrage:

- **Maklergebühr wie gebucht:** Logbuch mit dem im Eintrag eingefrorenen
  Satz, Produktion mit der bei der Zuordnung eingefrorenen Gebühr,
  Planer-Archiv und nicht zugeordnete Einheiten mit dem aktuellen Satz des
  Verkaufs-Hubs. Echte Journal-Maklergebühren (`brokers_fee` plus
  SCC-Aufschlag) bleiben ein möglicher Folgeauftrag.
- **Spalten:** Umsatzsteuer, Maklergebühr, Netto, Kosten, Reingewinn,
  Reingewinn/Einheit.
- **Teilwert:** Hat nur ein Teil der Einheiten bekannte Kosten, zeigt der
  Reingewinn den Wert dieses Teils in Warnfarbe mit „teilw.“; der Tooltip
  nennt „für n von m Einheiten“ und den Rest.
- **Zusätzlich:** echte Journalsteuer in gespeicherten Zuordnungen von
  Logbuch und Produktionsübersicht nachtragen (nur leere Werte); Summen über
  der Tabelle; Zusammenfassung je Item als eigene Tafel über der Liste, mit
  Sammelzeile „Ohne einzelnes Item“ für Verträge mit mehreren oder
  unbekannten Gegenständen.

Von Claude festgelegt, vom Eigentümer am 07.12.2026 abgenommen:

- Eine Steuerbuchung ohne Kontext gehört zur `market_transaction`-Buchung
  desselben Charakters höchstens 2 s davor, die älteste noch freie zuerst,
  mit 0 < Steuer < Verkaufsbetrag; sonst bleibt die Steuer unbekannt.
- Aus einem Satz berechnete Steuer steht in Sekundärfarbe mit dem Satz im
  Tooltip.
- Beim Vertrag zeigt die Maklergebühr „—“ (in der Vertragsgebühr enthalten).
- Die Sammelzeile „Ohne einzelnes Item“ steht unabhängig von der Sortierung
  am Ende.
- Die Tafel „Je Item“ sortiert anfangs nach Reingewinn absteigend.

Von Claude festgelegt, vom Eigentümer am 08.12.2026 abgenommen: Archivkosten
kommen nur aus den eingefrorenen Produktionskosten der Archivzeile. Fehlt dort
ein Teil, gelten die Kosten als unbekannt. Der Kostensatz entsteht automatisch
mit der ersten Belegzuordnung und übernimmt Material, Installation und
Blaupause der Archivzeile sowie die Logistik des gespeicherten Planstands,
also dieselben Werte, mit denen das Archiv selbst rechnet. Ein fehlender Teil
lässt sich nicht nachholen: Archivzeile und Planstand sind unveränderlich,
und eine Neuberechnung mit heutigen Preisen wäre nicht mehr der Wert der
damaligen Produktion. Bei Bedarf wäre eine als manuell markierte Eingabe ein
eigener Auftrag. Stand 08.12.2026: alle 5 Belegzuordnungen zu Wallet-Verkäufen
haben vollständige Kosten.

Am 07.12.2026 von Claude festgelegt, vom Eigentümer am 08.12.2026 abgenommen
(Verkaufsliste selbst, siehe `dev-diary.md` 07.12.2026):

- Von Hand im Logbuch erfasste Verkäufe ohne Wallet-Buchung stehen mit der
  Quelle „Von Hand erfasst“ in der Liste.
- ISK-Überweisungen (`player_donation`) sind keine Verkäufe und fehlen.
  Verträge zwischen eigenen Charakteren werden wie im Abgleich nicht
  herausgefiltert.
- Die Spalte Zuordnung kennt Logbuch, Produktion, Planer-Archiv, „Mehrfach
  zugeordnet“, „Teilweise · n offen“ und „Nicht zugeordnet“; der Tooltip nennt
  die Einheiten je Ziel. Die Liste ändert keine Zuordnung.

Die frühere Festlegung „keine Gewinnspalte“ ist durch den Auftrag oben
überholt. „Kein eigener Filter“ war nicht Teil der Abnahme.

## 07.12.2026: Industrie – Produktionsübersicht, Schalter „Nur notwendige Spalten“

Auftrag des Eigentümers (Screenshot ESI-Jobs): „Füge einen Schalter hinzu, um
nur die notwendigen spalten anzuzeigen ohne dass man vertikal scrollen muss.
Wichtig ist, dass man leicht die verwendung einstellen kann.“ Gemeint ist das
waagerechte Scrollen der Industriejobs-Tabelle; die Verwendung stand in der
Vorgabe-Ansicht rechts außerhalb des Bildes. Entscheide nach Rückfrage:

- **Spalten:** Ende, Status, Produkt, Einheiten, Verkauf/Einheit, Gelistet,
  Verkauft, Prog. Gewinn und Verwendung (Tabelle ab rund 1.040 pt).
- **Schmales Fenster:** Weitere Spalten fallen nach fester Rangfolge weg, bis
  die Tabelle passt; Produkt, Einheiten und Verwendung bleiben immer.
- **Verwendung einstellen:** Menü direkt in der Zeile, in beiden Ansichten;
  die Sammelaktionen bleiben.
- **Position:** Mit dem Schalter steht „Verwendung“ direkt hinter „Produkt“;
  ohne Schalter bleibt sie ganz rechts.

Von Claude festgelegt (zur Abnahme): Rangfolge des Wegfalls Prog. Gewinn,
Verkauf/Einheit, Ende, Verkauft, Gelistet, Status. Ein Hinweis über der
Tabelle nennt die wegen der Fensterbreite ausgeblendeten Spalten. Der Schalter
heißt „Nur notwendige Spalten“, steht neben „Spalten“, sperrt dieses Menü,
solange er an ist, und bleibt über Neustarts gespeichert (Vorgabe aus). Für
ausgeblendete Spalten gilt die Regel des Menüs „Spalten“: offene Eingabe
speichern, Sortierung zurück auf Ende, neueste zuerst. Das Zeilenmenü ordnet
wie die Sammelaktionen (Weiterproduktion, Verbrauch | Verkauf in Main, Home,
Coalition Hub, Verkauf an Allianz | Nicht festgelegt), darunter „Vorschlag
wiederherstellen“, gesperrt bei einer Zeile, die dem Vorschlag folgt. Es
ändert nur seine Zeile und lässt die Auswahl stehen.
