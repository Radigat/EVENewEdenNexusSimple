# EVE New Eden Nexus - Assets, Industry, Markets – Dokumentation

> Konsolidiert am 25.09.2026. Verbindlicher Status: [PROJECT_STATE.md](PROJECT_STATE.md).
> Fachbeschreibung aus dem aktuellen lokalen Stand vollständig erhalten; historische
> Testzahlen sind datierte Nachweise, keine neue Gesamtabnahme.

Aktueller Konsolidierungsstand: 25. September 2026

## Zusammengeführte vorhandene Fachabläufe

Der Planner rechnet direkt: Produkt und Menge eintragen, berechnen. Grundlage sind der ESI-Bestand nach
der bestehenden Schutzmengenberechnung und die Planner-Handeingabe. Eingabe, Handbestand und aktiver Plan
werden im Planner-Entwurf gespeichert und beim Start wiederhergestellt. Fertigungsprojekte, Projektreservierungen
sowie Einkaufsbudget und -fortschritt gibt es nicht. Manuelle Lager samt CSV-Import gibt es nicht; das Lager
zeigt ausschließlich synchronisierte Bestände. Das Planer-Archiv der Produktionsübersicht öffnet
**Verkaufsbelege**; Baupläne haben keinen eigenen Dialog. Die früheren gemeinsamen Einstiege **Projekte & Einkauf**
und **Preisprofile & Sicherung** samt Projektverwaltungsdialog sind entfernt; Sicherung,
Wiederherstellung und Diagnose liegen in **Daten & Einstellungen → Allgemein**. Manuelle
Preisprofile gibt es nicht mehr. Alle Arbeitsbereiche verwenden denselben lokalen
Datenbestand. Früher gespeicherte Projekt-, Reservierungs-, Einkaufs-, Preisprofil- und manuelle Lagerdatensätze
samt Importberichten und Warnschwellen bleiben
als nicht mehr verwendete Altdaten unverändert erhalten ([Entscheidung](Documentation/Consolidation/DECISIONS.md)).

Wissenschaftsaufträge (Copying, ME-/TE-Forschung, Invention) gibt es seit dem Eigentümerentscheid vom
05.12.2026 nicht mehr: Wissenschaftsjobs kommen aus der ESI, und der Planer rechnet nicht mit gespeicherten
Aufträgen. Früher gespeicherte Aufträge bleiben als unveränderte, nicht mehr verwendete Altdaten in
Datenbank und Sicherung. Hielt ein Planer-Entwurf noch ihre Versorgung, verwirft der Planer sie beim
Öffnen samt der davon gesetzten Bauplanwahl und wählt diese Baupläne wieder selbst.
Verkaufsbelege (Planer-Archiv der Produktionsübersicht) erkennt Verkäufe in den gespeicherten Wallet-Daten aller
Charaktere und ordnet sie mit einem Klick einer Produktion zu; ohne Bestätigung ändert sich nichts.

- **Erkannte Verkäufe:** Marktverkäufe (Wallet-Transaktionen) und Vertragsverkäufe (Journalzeile
  `contract_price` mit genau einem übergebenen Item-Typ im gespeicherten Vertragsinhalt). Vorgeschlagen
  wird die älteste Produktion desselben Items mit Units ohne Beleg; die Produktion ist vor dem
  Übernehmen änderbar. „Alle Vorschläge übernehmen“ ordnet alle auf einmal zu. Verkäufe von Items
  ohne Produktion im Buch werden nicht gelistet.
- **Item nicht erkannt:** ISK-Überweisungen (`player_donation`), Verträge mit mehreren Item-Typen
  oder verlangten Items und Verträge, deren Inhalt ESI nicht (mehr) liefert, stehen mit Grund in
  einer eigenen Liste. Der Benutzer wählt die Produktion; die Menge ist mit deren freien Units
  vorbelegt. Überweisungen eigener Charaktere werden ausgeblendet (Absender-ID, ersatzweise der
  ESI-Buchungstext); ohne erkennbaren Absender steht „Absender unbekannt“.
- **Vertragsinhalt:** Bei der Charaktersynchronisierung lädt die App die Item-Zeilen der Verträge,
  für die in den letzten 30 Tagen ein `contract_price`-Eingang gebucht wurde, höchstens 50 je
  Charakter, und speichert sie im Handelslogbuch (seit Schema 4).
- **Zugeordnet / Zurücknehmen:** Jede Zuordnung lässt sich zurücknehmen. Ohne verbleibende Zuordnung
  endet der Belegmodus der Produktion und ihre gesicherten manuellen Verkaufswerte gelten wieder;
  ein Beleg ohne Zuordnung wird dabei entfernt.
- **Manueller Beleg:** Produktion, Menge, Einzelpreis und Datum; ein Klick legt an und ordnet zu.
  Ein nicht zugeordneter manueller Altbeleg erscheint unter den erkannten Verkäufen und kann
  verworfen werden.
- Im Belegmodus kommen verkaufte Units und Verkaufspreis der Zeile aus den Belegen (centgenaue
  Teilzuordnung, kein Überverkauf); Kostenstände und ursprüngliche manuelle Werte bleiben erhalten.
- Kein Doppelverbrauch: Im Handelslogbuch verbuchte Units eines Marktverkaufs werden nicht
  angeboten, und das Handelslogbuch nimmt Units nicht, die einer Produktion zugeordnet sind.
  Units und Buchungen, die Zeilen der Produktionsübersicht aus ESI-Jobs genommen haben (Markt,
  Vertrag, Überweisung), bieten die Verkaufsbelege ebenfalls nicht an; umgekehrt nimmt die
  Übersicht keine Units, die ein Beleg verwendet.
- Der Knopf „Verkaufsbelege“ zeigt die Zahl der Verkäufe mit Vorschlag.
- Grenze: Verkaufssteuer und Brokergebühr der Zeile folgen weiter den gespeicherten Sätzen, auch
  bei Vertragsverkäufen.
Lokale Sicherungen werden geprüft und bei Wiederherstellung erst beim nächsten Start aktiviert.
Bestätigungsvorschauen zeigen die konkreten geprüften Zielwerte. Ein Bereichswechsel verwirft eine
noch ungespeicherte Vorschau; bereits gespeicherte Daten bleiben erhalten.

Der vollständige Bedien-, Daten- und Konfliktvertrag steht unter
[Fachliche Konsolidierung](Documentation/Consolidation/FUNCTIONAL_CONSOLIDATION.md).
Die heutige Gewinnrechnung, Produktionsnummerierung und Schutzmengenformel bleiben maßgeblich.
Die zurückgezogene Projektfinanzansicht wird nicht wieder eingeführt.

## Zweck und Zielgruppe

EVE New Eden Nexus - Assets, Industry, Markets ist eine lokale, native macOS-Anwendung zur Planung und
Bewertung von Industrie-, Markt- und Bestandsvorgängen in EVE Online. Die App
führt statische Spieldaten aus dem SDE, öffentliche und autorisierte ESI-Daten
sowie lokale Planungs- und Konfigurationsdaten zusammen.

Diese Dokumentation richtet sich an Anwenderinnen und Anwender, Entwickler und
Personen, die Builds oder Datenmigrationen prüfen. Sie beschreibt den aktuellen
Projektaufbau, den vorgesehenen Betrieb und die Grenzen der Anwendung. Die
chronologische Entwicklung steht im [Entwicklungstagebuch](dev-diary.md).
Verbindliche Detailverträge und Prüfnachweise liegen unter
[`Documentation/`](Documentation/).

## Projektstatus und Nachweise

Das Repository enthält eine ausführbare SwiftUI-App, eine wiederverwendbare
Core-Bibliothek, ein Live-Acceptance-Werkzeug und automatisierte Tests. Der
aktuelle fachliche Stand und seine Tests sind im
[aktuellen Konsolidierungsnachweis](Documentation/Consolidation/FUNCTIONAL_VALIDATION.md) dokumentiert.
Historische Buildberichte bleiben datierte Nachweise ihres jeweiligen Stands.

Statusangaben werden in fünf Ebenen getrennt:

| Ebene | Bedeutung | Maßgebliche Quelle |
| --- | --- | --- |
| Spezifiziert | Verhalten oder Vertrag ist beschrieben | [`Documentation/ARCHITECTURE.md`](Documentation/ARCHITECTURE.md) und Fachverträge |
| Implementiert | Quellcode oder Persistenzmodell ist vorhanden | `Sources/` und `Packages/` |
| Automatisch geprüft | Ein benannter Test- oder Buildlauf war erfolgreich | [`Documentation/ACCEPTANCE.md`](Documentation/ACCEPTANCE.md) |
| Live geprüft | Ein konkreter SDE-/ESI-Stand oder EVE-Vorgang wurde geprüft | datierter Eintrag in der Acceptance-Matrix |
| Vom Eigentümer abgenommen | Verhalten wurde in der laufenden App fachlich oder visuell bestätigt | ausdrücklich dokumentierter Owner-Nachweis |

Offene Felder bleiben offen. Automatische Tests ersetzen weder einen aktuellen
Live-ESI-Vergleich noch die visuelle, barrierearme und fachliche Abnahme in der
laufenden App.

## Technische Basis

- Swift 6 und Swift Package Manager
- SwiftUI für eine native macOS-Oberfläche ab macOS 14
- SwiftData für anwendungseigene Einstellungen, Snapshots, Pläne und Historien
- SQLite für aktivierte SDE-Kataloge und den öffentlichen Contract-Index
- lokales Paket `Packages/EVEStaticDataKit` für die SDE-Verarbeitung
- EVE SSO mit Authorization Code und PKCE; Refresh Tokens ausschließlich im
  macOS-Schlüsselbund
- ESI-Transport mit Pagination, Cache-, Fehlerbudget-, Retry- und
  Provenienzbehandlung sowie gemeinsamer priorisierter Transportgrenze
- deutsche und englische Lokalisierung

Das Swift-Paket stellt folgende Produkte bereit:

| Produkt | Aufgabe |
| --- | --- |
| `EVENexusCore` | Domänenmodelle und Dienste ohne SwiftUI-Abhängigkeit |
| `EVE New Eden Nexus - Assets, Industry, Markets` | native macOS-Anwendung |
| `EVENexusLiveAcceptance` | bewusst getrennte Live-Prüfungen |

## Architektur

Die zentrale Trennung lautet:

| Schicht | Verantwortung | Darf nicht übernehmen |
| --- | --- | --- |
| SDE | statische Typen, Blueprints, Aktivitäten, Dogma- und Volumendaten einschließlich des tatsächlich importierten verpackten Transportvolumens | Live-Marktdaten oder Anmeldung; das entpackte Volumen ersetzt nie ein fehlendes verpacktes |
| öffentliches ESI-Typdetail | verpacktes Transportvolumen nur für benötigte Typen ohne SDE-Wert | Produktionsgraph oder Transportkostenentscheidung |
| Auth | SSO, PKCE, Scopes, Token-Lebenszyklus und Keychain | ESI-Fachdaten |
| ESI | HTTP-Transport, Paging, Cache, Rate Limits und Antwortprovenienz | fachliche Persistenz oder UI |
| Domänen | Charaktere, Assets, Blueprints, Markt, Contracts, Reaktionen und Industrie | Token- oder Netzwerkimplementierung |
| Persistenz | versionierte lokale Snapshots, Pläne, Einstellungen und Wiederherstellung | Erfinden fehlender Quelldaten |
| App/UI | Navigation, Darstellung, Eingabe, Fortschritt und Abbruch | Netzwerk-, Token- oder Kalkulationslogik |
| Tests/Dokumentation | reproduzierbare Nachweise, Verträge und offene Abnahmen | Behauptung ungeprüfter Laufzeitwirkung |

Die vollständige Verantwortungsmatrix und die domänenübergreifenden Übergaben
stehen in [`Documentation/ARCHITECTURE.md`](Documentation/ARCHITECTURE.md) und
[`Documentation/HANDOFFS.md`](Documentation/HANDOFFS.md). Die grundlegende
Entscheidung für eine lokale, native und modulare App dokumentiert
[`Documentation/ADR-001-local-native-modular.md`](Documentation/ADR-001-local-native-modular.md).

### Datenzustände

Quellen können `fresh`, `partial`, `stale`, `forbidden` oder `unavailable`
sein. Unaufgelöste Namen, fehlende Markttiefe, fehlende Berechtigungen und
fehlende Preise bleiben eigene Zustände. Sie dürfen weder als Nullwert noch als
leere, aber vollständige Datenmenge ausgegeben oder berechnet werden.

Jeder domänenübergreifende Snapshot soll mindestens Quellidentität, Zeitpunkt,
Schema- oder Kompatibilitätsstand, Aktualität und mögliche Teilfehler bewahren.
SDE-Definitionen, ESI-Live-Daten und lokale Annahmen bleiben unterscheidbar.

### Zahleneingaben

Preise, ISK-Beträge und Mengen erscheinen in der Sprache der App gruppiert:
deutsch mit Punkt als Tausendertrenner und Komma für Dezimalstellen
(`65.590.000,5`), englisch `65,590,000.5`.
- Eigene Eingaben in Text-Feldern werden beim Tippen gruppiert
  (gemeinsame Komponente `groupedNumberInput`, `GroupedNumberText`). Ein
  getipptes Dezimaltrennzeichen und Nachkommastellen bleiben stehen;
  Mengenfelder erlauben keine Nachkommastellen. Andere Zeichen werden
  verworfen; ein Punkt gilt in der deutschen Oberfläche als Tausendertrenner,
  nicht als Dezimalzeichen.
- Betroffen: Handelslogbuch (Menge, Preise, Transport, Verkäufe),
  Marktübersicht (Preis- und Mengenfilter), Industrie-Chancen
  (Blueprint-Kosten, Materialbudget, Kostenbaum), Planer (Blueprint-Kosten,
  Allianzverkauf), Konsolidierung (Belege, Science-Kosten).
- Formatierte Wertfelder (Transportprofile ISK je m³ und m³, Warehouse-
  Zielmengen, Produktionsbuch-Beträge) gruppieren beim Bestätigen in der
  App-Sprache statt in der Systemsprache.
- Prozent-, Runs-, ME/TE- und Tagesfelder bleiben ungruppiert.

### Schriftgröße

**Daten & Einstellungen → Allgemein → Fenster & Schrift** bietet Kompakt,
Standard (Vorgabe), Groß, Extragroß und Barrierefreiheit (Schlüssel
`app.appearance.text-size`); Befehl-Plus, Befehl-Minus und Befehl-0 schalten
ebenso. Die Wahl gilt sofort in allen Ansichten und bleibt nach dem Neustart.

- Die Stufen skalieren die macOS-Textstile mit 0,9 / 1 / 1,15 / 1,3 / 1,5
  (Fließtext 13 pt wird zu 11,7 / 13 / 15 / 16,9 / 19,5 pt). Es wachsen Texte
  und Symbole neben Text, Seitenleistenzeilen und Leerzustände. Native
  Bedienelemente (umrandete Buttons, Segment- und Menüauswahl) folgen über ihre
  Control-Größe: Kompakt klein, Groß und Extragroß groß, Barrierefreiheit
  extragroß.
- „Standard“ zeigt die Darstellung unverändert, einschließlich der
  Seitenleistengröße aus den macOS-Einstellungen.
- Gleich bleiben Fenstertitel, Symbolleiste, Menüs, Tooltips,
  Spaltenköpfe nativer Tabellen und der Suchleerzustand der Bauplanliste.
- In den großen Stufen braucht der Statusbereich unten in der Seitenleiste mehr
  Höhe; die Navigationsliste darüber scrollt, „Automatische Daten“ lässt sich
  einklappen.
- macOS wendet `dynamicTypeSize` nicht auf SwiftUI-Textstile an. Ansichten setzen
  Schriften deshalb mit `.appFont(_:)` und Leerzustände mit `AppUnavailableView`;
  `AppTextSizeTests` weist neue feste Schriften zurück.
- Umgesetzt, automatisch geprüft und in einer isolierten App ohne Nutzerdaten
  visuell geprüft (Dashboard, Allgemeine Einstellungen); Ansichten mit Daten und
  die Abnahme durch den Eigentümer stehen aus.

### Oberflächenstil

**Daten & Einstellungen → Allgemein → Farben** bietet den Oberflächenstil
„Klassisch“ (Standard) oder „New Eden HUD“ (Schlüssel
`app.appearance.interface-style`). Beide zeigen dieselben Inhalte, Spalten,
Texte, Sortierungen und Berechnungen. Entscheidung:
[DECISIONS.md, 07.11.2026](Documentation/Consolidation/DECISIONS.md), Plan:
[DESIGN_HUD_2026-11-07.md](Documentation/DESIGN_HUD_2026-11-07.md).

- „Klassisch“ ist die bisherige Darstellung und folgt dem Farbschema
  System, Hell oder Dunkel. Das Farbschema gilt für die ganze App
  (`NSApp.appearance`); „System“ folgt der macOS-Darstellung sofort, auch
  direkt nach Dunkel oder HUD.
- „New Eden HUD“ läuft immer dunkel. Die Farbschema-Auswahl ist dann gesperrt
  und zeigt den Hinweis „New Eden HUD ist immer dunkel“; der gespeicherte Wert
  bleibt und gilt wieder in „Klassisch“.
- Beide Stile zeigen dieselben 14 Ziele. „Klassisch“ verwendet eine flache Liste.
  Das HUD gliedert die Ziele in fünf Gruppen.
  - **Übersicht** mit Dashboard und Nettowert
  - **Industrie** mit Planer, Bauplänen und Produktion
  - **Markt** mit Hub-Chancen, Handel, Marktbestand, Doktrin-Bedarf, Lagerverkauf-Abgleich, Öffentlichen Verträgen und Kaufanalysen
  - **Assets** mit Inventar
  - **System** mit Daten & Einstellungen
- Im HUD liegt hinter dem Detailbereich ein Raster (32 pt, Akzentfarbe sehr
  schwach). Es füllt immer die ganze Detailspalte bis an den Fensterrand, auch
  wenn eine Ansicht ihren Inhalt schmaler hält; graue Randstreifen gibt es nicht.
  Ansichten mit eigener Hintergrundfläche verdecken es dort.
- Im HUD steht über dem Titel jeder Ansicht die Bereichszeile mit Raute, etwa
  „◆ ÜBERSICHT“ über „Dashboard“; in Daten & Einstellungen über dem Titel jeder
  Unterseite („◆ SYSTEM“).
- Panels mit gemeinsamem Baustein zeigen im HUD Eckwinkel oben links und unten
  rechts und eine Raute vor dem Titel. Das Dashboard folgt seit DB1 in beiden
  Stilen der Board-Anordnung (Abschnitt „Dashboard und Vermögensverlauf“).
  Dashboard, Nettowert (D3), Planer (D4),
  Reaktionen, Baupläne, Produktionsübersicht, Hub-Chancen (D5), Handel,
  Handelslogbuch, Marktbestand, Lagerverkauf-Abgleich (D6) sowie Öffentliche
  Verträge, Moon- und Mineralien-Kaufanalyse, Alle Gegenstände und Lager (D7)
  nutzen ihn vollständig; außer beim Dashboard bleiben Anordnung und Texte wie
  bisher, auch wo die Boards abweichen. Sonderflächen zeigen im HUD ebenfalls Eckwinkel, die ihrem Radius
  folgen: das Planer-Info-Panel „So rechnet der Planer“, die Overlays
  „So wirken die Filter“ und „Datengrundlage und Erklärungen“ der Hub-Chancen,
  Filterdeck, Scan-Warnungen und Rechner der Main-, Home- und
  Coalition-Hub-Chancen und
  die Handelskacheln (Fläche ohne Rahmen mit Verlaufsbalken). Unterkarten
  (etwa die Ergebniszeilen der Reaktionen), Karten in Listen (Ergebniskarten
  der öffentlichen Verträge, Standortkarten in Alle Gegenstände und Lager),
  Warnkarten, Tabellenköpfe, die Bauplanliste, der Marktbestand ohne Panels
  und Sheets wie Item-Verlauf und Logbuch-Editor bleiben in beiden Stilen
  gleich. Daten & Einstellungen nutzen den Baustein auf allen Unterseiten;
  deren Navigationsleiste, Unterkarten und kleine Karten bleiben gleich.
  Umgesetzt und automatisch sowie ohne Daten visuell geprüft; die Abnahme
  durch den Eigentümer steht aus (Checkliste im Plan, Abschnitt 7).
- Der PNG-Export der Moon- und Mineralien-Kaufanalyse ist in beiden Stilen
  und jedem Farbschema dasselbe dunkle Tabellenbild ohne HUD-Elemente.

## Funktionsbereiche

Ein neues Fenster öffnet das Dashboard. Die Startwerte der zusammengefassten Bereiche sind **Main** für den Verkaufs-Hub, **Mondmaterialien** für die Kaufanalysen, **Alle Gegenstände** für das Inventar und **Handelsrouten** für den Handel. Produktion startet mit **ESI-Jobs** oder mit dem früher gespeicherten **Planer-Archiv**.

Die Auswahl der Hub-Rolle, der Unterseite der Kaufanalysen, des Inventarmodus und der Unterseiten von Handel und Produktion bleibt beim Wechsel in einen anderen Bereich in diesem Fenster erhalten. Ein Dashboard-Link öffnet die zum angeklickten Inhalt gehörende Unterseite. Bei ausreichender Breite stehen die Auswahlmöglichkeiten als Reiter über dem Inhalt, bei schmalem Fenster in einem Menü.

Ein manueller Scan unter **Hub-Chancen** läuft beim Umschalten des Verkaufs-Hubs weiter
und kann von der gewählten Rolle aus gestoppt werden. Filter gelten je Hub, Favoriten
für alle drei. „Alle Chancen“ auf der Main-Hub-Karte des Dashboards öffnet immer Main.

Die Tabelle benennt die Arbeitsbereiche und ihre Unterseiten.

| Bereich | Zweck und wesentliche Grenze |
| --- | --- |
| Dashboard | verdichteter Überblick über Jobs, persönliche Wallet-Salden, Finanzen und Markt; übernimmt die Charakterdaten aus dem zentralen Startablauf |
| Planer | Produktionsgraph, Build/Buy/Warehouse-Auswahl, Installation, Logistik, Gebühren, Erlös, Profit und ROI |
| Daten & Einstellungen → Logistik | [Streckenübersicht](#logistik-strecken-services-und-eigene-sprünge) mit Hauptschalter, Regel und Rush je Strecke und Beispielkosten, JF-Service-Routen samt Routenrechner und Mindestpreis-Vorgabe sowie der eigene Jump Freighter mit Sprungpunkten je Highsec-Markt im horizontalen Einstellungsmenü; Änderungen werden erst beim Speichern in die gemeinsame Production Basis übernommen |
| Hub-Chancen → Main | Fertigungskandidaten und sortierbare Chancenkennzahlen für den exakt konfigurierten Main Hub; der Hammer neben dem Produktnamen hängt die konkrete Charge an den Planner-Entwurf an |
| Hub-Chancen → Home | dieselbe Chancenansicht für Verkäufe am Home Hub (Material vom Main Hub, ohne Rückweg); eigene Filter, gemeinsamer Scan mit dem Main Hub |
| Hub-Chancen → Coalition | Chancenansicht für Verkäufe am Coalition Hub inklusive sortierbarem Transport Home → Coalition (JF-Service-Route oder eigener Jump Freighter); eigene Filter, gemeinsamer Scan |
| Handel → Handelsrouten | Kauf und Verkauf zwischen zwei Hubs mit Routenwahl, Transportkosten und Gewinn je Artikel |
| Handel → Handelslogbuch | Umschalter Einkäufe/Verkäufe: Handelskäufe mit Wallet-Abgleich und offenen Mengen; alle Markt- und Vertragsverkäufe aus der Wallet samt im Logbuch erfassten Verkäufen mit Zuordnung, Umsatzsteuer, Maklergebühr, Netto und Reingewinn, darüber die Zusammenfassung je Item (Abschnitt „Handelslogbuch“, Verkaufsliste) |
| Marktbestand | gespeicherte Hub-Bestände sowie Absatz und Bestandsänderungen je Item |
| Doktrin-Bedarf | Doktrin-Bedarf: Items und Schiffe der Allianz-Doktrinen (Import aus dem Brave-Wiki, Soll-Vorgaben, Verkäufe und Verluste aus Allumis) am Home Hub mit Soll aus Allumis, Ist (gelistet), Fehlmenge, Verkäufen je Tag, Reichweite, Doktrin-Zuordnung und Schnellkalkulation Bauen oder Import vom Main Hub |
| Lagerverkauf-Abgleich | Lagerverkauf-Abgleich: aus dem Spiel kopierte Items samt Anzahl je Hub gegen die Neuproduktion bewerten; Mindestpreis für Sell-Order und Direktverkauf, Marktpreise, Gewinn und Empfehlung |
| Handel → Marktaufträge | Marktaufträge: offene Kauf- und Verkaufsaufträge aller verbundenen Charaktere aus dem gespeicherten ESI-Charakter-Sync in zwei scrollbaren Tabellen (Sell oben, Buy unten) mit Charakter, System, Station/Struktur, Item, Anzahl (verbleibend / ursprünglich), Preis und Gesamtwert; Sell-Orders zusätzlich mit Herkunft der Units (Produktion, Handelslogbuch), Kosten/Einheit und potenziellem Gewinn (Abschnitt „Marktaufträge“) |
| Öffentliche Verträge | lokaler, resumierbarer Index öffentlicher ESI-Contracts mit sicherem Stopp und Teilstatus |
| Kaufanalysen → Mondmaterialien | Mengen- und Preisvergleich ausgewählter Marktrollen für Mondmaterialien; vollständiger Tabellenexport als PNG |
| Kaufanalysen → Mineralien | Mengen- und Preisvergleich der acht Standardmineralien (Tritanium, Pyerite, Mexallon, Isogen, Nocxium, Zydrine, Megacyte, Morphite) aus der veröffentlichten SDE-Gruppe `Mineral` an allen ausgewählten Märkten; seltene Sondermineralien der Gruppe (z. B. Crystalline Kangite, Eleutrium, Chromodynamic Tricarboxyls) sind ausgeschlossen; vollständiger Tabellenexport als PNG |
| Kaufanalysen → Reaktionen | veröffentlichte Reaktionsrezepte, vollständige Batch-Kosten, Logistik und Make-or-Buy-Vergleich an einem gewählten Handelsplatz; Handelsplatz und Runs stehen auf der Seite, die Reaktionsanlage kommt aus den Industrieeinstellungen |
| Inventar → Alle Gegenstände | faktische persönliche und optional autorisierte Corporation-Bestände an allen bekannten Orten |
| Inventar → Produktionslager | nur planungsfähiger Bestand an exakt konfigurierten Produktionsorten, abzüglich Schutzbeständen und Reservierungen |
| Baupläne | persönliche BPO/BPC-Instanzen, Runs, ME/TE und belegte Forschungskostenschätzung |
| Produktion → ESI-Jobs und Planer-Archiv | Produktionsübersicht: eine Zeile je ESI-Industriejob mit Verwendung (auch automatisch aus offenen Sell-Orders), Kosten, Plan-VK, gelisteten Units, Prog. Gewinn zum Order-Preis und Verkäufen aus der Wallet; umschaltbar auf das Planer-Archiv der früher im Planer erfassten Zeilen (Abschnitt „Produktionsübersicht“) |
| Produktion → Statistik | Produktionsstatistik: dauerhafte Summe der laut ESI tatsächlich produzierten Items aus den ausgelieferten Industriejobs der Charaktere, ohne Planerdaten (Abschnitt „Produktionsstatistik“) |
| Nettowert | tägliche lokale Bewertung von Wallet, Assets, laufender Produktion, Orders, Contracts und zugänglichen Corporation-Anteilen |
| Daten & Einstellungen | allgemeine Darstellung, SDE, ESI, Industrie- und Marktkonfiguration |

Einen eigenständigen regionsübergreifenden Market Browser gibt es nicht mehr,
weder als Navigationsbereich noch im Code: Ansicht, regionsweiter Abrufdienst,
Browser-Modelle und deren 5-%-Zusammenfassung sind entfernt. Die von Planner,
Main-Hub-Chancen sowie Moon- und Mineralien-Kaufanalyse benötigten Markt-,
Struktur- und Preisroutinen bleiben unverändert in ihren jeweiligen
Arbeitsabläufen aktiv.

Die eigenständige Rekursive Produktionskalkulation ist ebenfalls kein
Navigationsbereich mehr. Planner und Main-Hub-Chancen behalten den gemeinsamen
Produktionsgraphen sowie die benötigten Blueprint-, ME/TE-, Reaktions-, Lager-,
Markt- und Logistikfunktionen. Der nur für die separate Nachkalkulation
bestimmte EVE-Zeilenimport, die erzwungene Vollproduktion und ihre
Routen-/Produktionsbuchprojektion sind entfernt.

Der eigenständige Bereich Industriejobs ist ebenfalls entfernt. Die
Charaktersynchronisierung speichert Jobdaten und Quellzustände weiterhin. Das
Dashboard integriert daraus Slot-Auslastung, Aktivitätskapazitäten, bereite
und bevorstehende Jobs; der Nettowert verwendet aktive Fertigungs- und
Reaktionsjobs weiterhin für die ausdrücklich geschätzte laufende Produktion.
Die Tabellenfilter und die separate Standort-/Jobliste entfallen.

Wallet ist kein eigenständiger Navigationsbereich mehr. Das Dashboard zeigt
zunächst Gesamtsaldo, Charakteranzahl und Quellzustand. Einzelbeträge, letzte
Aktualisierungszeitpunkte und das Aktualisieren einzelner Wallets stehen im
aufklappbaren Charakterbereich. „Alles aktualisieren“ im Seitenkopf
synchronisiert weiterhin alle Wallets.
Letzte bekannte Werte, explizite
Fehlerzustände und ESI-Snapshot-Metadaten bleiben dabei erhalten.

Die Benutzeroberfläche verwendet für sichtbare EVE-Namen die gemeinsame
Komponente `EVEEntityText` beziehungsweise die passende Label-Variante. Namen
sind direkt kopierbar, ohne gleichzeitig Zeilenwahl, Disclosure oder
Doppelklick-Aktionen auszulösen. Tabellarische Peer-Daten besitzen sortierbare
Spaltenköpfe mit stabiler Sortierung und expliziter Behandlung fehlender Werte.

Jedes neu erzeugte Hauptfenster startet einmalig maximiert auf dem sichtbaren
Arbeitsbereich des Bildschirms, auf dem macOS das Fenster anlegt. Menüleiste und
Dock werden nicht überdeckt; der native Vollbildmodus wird nicht aktiviert.
Danach greift die App nicht mehr in die Fenstergröße ein: Das Fenster bleibt
frei verschieb- und skalierbar, seine Mindestinhaltsgröße beträgt weiterhin
640 × 480 Punkte. Die bisherige Größe von 1180 × 760 Punkten bleibt als
SwiftUI-Ausgangsgröße erhalten, falls beim Anlegen noch kein Bildschirmrahmen
verfügbar ist.

Die Fußleiste der Navigationsseitenleiste zeigt von oben nach unten die Karte
**Automatic data** (Stand der automatischen Datenabrufe), den Vertragsimport und
das Logo. **Automatic data** lässt sich über die Kopfzeile ein- und ausklappen;
der Zustand bleibt gespeichert, im eingeklappten Zustand zeigt ein kleiner
Fortschrittsindikator laufende Vertrags- oder Hub-Markt-Abrufe. Das Menü der
Karte pausiert oder setzt die Main-Hub-Aktualisierungen fort. Ist die
Seitenleiste zu schmal, rückt der Zeilenstatus unter den Zeilentitel statt
abgeschnitten zu werden. Das Dashboard zeigt oben Titel und Untertitel, rechts
daneben den ESI-Status und „Alles aktualisieren“.

Die Fußleiste verwendet auch bei der Berechnung der minimalen
Fenstergröße die Mindestbreite der Seitenleiste (180 Punkte). Mehrzeilige
Statusmeldungen vergrößern dadurch nicht den gesamten Navigationsbereich über
die Fensterhöhe hinaus. Kopfmenüs, oberster Navigationseintrag und Logo bleiben
innerhalb des Fensters; bei kleiner Höhe scrollt die Navigationsliste.

Die Bereichsauswahl unter „Daten & Einstellungen“ belegt einen eigenen Bereich
unterhalb der nativen Titelleiste. Ihre Höhe folgt den Bedienelementen und bleibt
von der Fensterhöhe und dem gewählten Seiteninhalt unabhängig. Auch ein breiter
Seiteninhalt verändert weder ihre horizontale Position noch ihre Breite; die
Auswahl bleibt vollständig innerhalb der Detailspalte. Der Seiteninhalt scrollt
darunter. Bei ausreichender Breite erscheinen Reiter; bei wenig Platz bleibt die
bestehende kompakte Menüauswahl verfügbar. Die Seiten „Allgemein“, „SDE“, „ESI“,
„Industrieeinstellungen“ und „Markteinstellungen“ füllen die Breite der
Detailspalte; ihr Scrollbalken liegt am rechten Fensterrand. „Logistik“ begrenzt
den Inhalt auf 1.280 Punkte und zeigt ihn mittig, der Scrollbalken liegt
ebenfalls am Rand.

Aufgelöste EVE-Items mit positiver Type-ID verwenden zusätzlich die gemeinsame
Darstellung `EVEItemText`: Ein kleines, vom offiziellen EVE-Bilddienst geladenes
Type-Icon steht vor dem weiterhin direkt kopierbaren Namen. Während des Ladens
oder bei einem Bildfehler bleibt der Name sichtbar und ein neutraler lokaler
Platzhalter kennzeichnet den Bildzustand. Unaufgelöste historische oder
importierte Namen erhalten kein anhand des Texts geratenes Bild. Größen,
Netzwerkgrenze, Fehlerverhalten, Barrierefreiheit und aktuelle Abdeckung sind in
[`Documentation/ITEM_PRESENTATION.md`](Documentation/ITEM_PRESENTATION.md)
festgehalten. Im Produktionsbuch stammt das Icon aus dem produzierenden
Top-Level-Knoten der unveränderlichen historischen Anfrage. Derselbe gemeinsame
Resolver versorgt die BPC/BPO-Kostenzeile, die historische Planner-Darstellung,
Produktionsentwürfe und das Planer-Archiv der Produktionsübersicht. Rekursiv vorangestellte
Material-, Kauf-, Lager- oder Zwischenproduktknoten werden nicht als
Fertigprodukt dargestellt; Blueprintzeilen behalten dagegen bewusst die
Type-ID des sichtbaren Blueprints.

Neben jedem solchen Item steht in allen Bereichen das Verlaufssymbol
(Kurvensymbol). Es öffnet den einen gemeinsamen
[Item-Verlauf](#marktbestand-historie-erfassung) mit den zentral gespeicherten
Hub-Daten; kein Bereich baut einen eigenen Graphen. Das Symbol ist eine eigene
Schaltfläche neben dem kopierbaren Namen. Es fehlt nur in Such- und
Auswahlergebnissen, im Kopf des Verlaufs selbst und bei Namen ohne aufgelöste
Type-ID. Bisher reine Namenszeilen mit bekannter Type-ID zeigen deshalb jetzt
auch Bild und Symbol: Planer-Materialtabelle, Rentabilität, Allianzverkauf,
Verkaufsübersicht und Produktkosten, Jobplan, Logistikfracht, Jump-Freighter-
Hull, Isotope und Capital-Selbstsprünge, Formelversand
und die Jump-Freighter-Hull in den Logistik-Einstellungen. Reaktionskarten
zeigen das Symbol neben dem Namen im Kartenkopf, ohne die Karte aufzuklappen.
Ohne aufgelöste Type-ID bleiben die Skill-Zeilen der Jump-Planung und die
Produktzeilen in Planer-Schritt 3 (Eingabe vor der Berechnung). Regel:
[AGENTS.md](AGENTS.md), Abschnitt „Bestandsverlauf je Item“.

Hinter dem Kurvensymbol steht bei jedem Item, das der Planer laut aktivem SDE
bauen kann, ein Hammer („Im Planer bauen“). Baubar heißt: Fertigung über eine
Blaupause oder Reaktion über eine Formel; Rohstoffe wie Minerale, Erze oder
Mondmaterialien und reine Invention-Ergebnisse bekommen keinen Hammer. Bei
einer Blaupause oder Reaktionsformel gilt der Hammer ihrem Produkt, etwa in der
Blaupausenliste, den Job-Zeilen des Dashboards oder den Blaupausenquellen der
Hub-Chancen. Ein Klick öffnet den Planer im Schritt „Produzieren“ und wählt das
Item im Feld „Produzierbares Item hinzufügen“ mit der ME/TE-Vorgabe aus; das
Runs-Feld bleibt leer und hat den Fokus. Erst „Am Ende der Planereingabe
hinzufügen“ hängt die Zeile an, Eingabe und berechneter Plan bleiben bis dahin
unverändert. In einem Sheet oder Popover schließt der Klick zuerst die
Präsentation; ungesicherte Einstellungen lösen die bekannte Warnung aus, ein
Abbruch verwirft den Wechsel. Der Hammer fehlt im Planer selbst, in Such- und
Auswahlergebnissen, bei Namen ohne aufgelöste Type-ID und ohne aktives SDE.
Ausnahme sind die Produktzeilen der Main-, Home- und Coalition-Hub-Chancen: Dort
hängt der Hammer die Zeile mit Menge, Runs, ME, TE und Zielmarkt direkt an den
Planer-Entwurf an (siehe Abschnitt zur Planner-Übergabe der Chancen).
Regel: [AGENTS.md](AGENTS.md), Abschnitt „Bauen im Planer je Item“.

### Dashboard und Vermögensverlauf

Das Dashboard folgt in beiden Oberflächenstilen der Anordnung des Boards
`Main.dc.html` (Plan
[DASHBOARD_BOARD_2026-11-07.md](Documentation/DASHBOARD_BOARD_2026-11-07.md),
Stand DB8; die Befunde der Durchsicht DB6 sind behoben, Ergebnisse in
Abschnitt 7.4 und 7.5; vom Eigentümer am 08.11.2026 insgesamt abgenommen).
Unter
Titel und Untertitel „Jobs, Wallets, Vermögen und Markt auf einen Blick“
stehen die Kennzahlenreihe und der aufklappbare Bereich „Kapazität je
Aktivität“, darunter ein Raster aus zwei gleich breiten Spalten. Panels
einer Zeile sind gleich hoch; unter 2 × 360 Punkten stehen sie untereinander.
Zeilen: „Industriejobs · bereit und bevorstehend“ neben „Wallets“; „Nettowert ·
Verlauf“ neben „Main-Hub-Chancen · Top 5“; „Top 5 nach Produktwert“ neben „Reaktionen mit
negativer Wertschöpfung“; der Mineralpreis-Ticker neben „Mineralien am Home
Hub“; Moon- neben Mineralien-Kaufanalyse. Abschnittsüberschriften gibt es nicht mehr.
Eckwinkel, Raster, Rauten und Bereichszeile erscheinen nur im HUD.

Texte, Zeiten und Beträge des Dashboards folgen der App-Sprache, auch in den
Popovern (ESI-Status, Bewertungsdetails, Kopier-Rückmeldung) und unabhängig
von der Systemsprache: Restzeiten der Jobs, Datum und Uhrzeit, Achsen des
Nettowert-Graphen, Prozent und ISK im Standardformat der Sprache (Englisch
„ISK 2,097,354,121“, Deutsch „2.097.354.121 ISK“; der gemeinsame
Nettowert-Formatierer gilt auch in der Nettowert-Ansicht). Kennzahlkarten und
Jobzeilen behalten ihre Elemente für Bedienungshilfen einzeln: der Info-Knopf
ist als `dashboard.key-figure.net-worth.info` erreichbar, Blueprint- und
Charaktername einer Jobzeile sind getrennte Kopierziele.

„Industriejobs · bereit und bevorstehend“ zeigt erst alle abholbereiten Jobs
nach ältestem Fertigstellungsdatum, dann laufende Jobs mit Abschluss in den
nächsten 48 Stunden nach nächstem Abschluss, jeweils mit stabiler Jobidentität
bei Gleichstand. Rechts steht „Bereit“ (grün) oder die Restzeit. Die Liste
beginnt mit fünf Einträgen und Gesamtzahl; „Alle anzeigen“ öffnet sie
vollständig. Ohne Einträge nennt sie beide Leerzustände. Die
„Top 5 nach Produktwert“ enthalten offene Manufacturing- und Reaction-Jobs einschließlich
abholbereiter Jobs. Bewertet wird das Ergebnis des Jobs: Runs × SDE-Ausstoß je
Run × ESI Average Price des Produkts, ohne Average Price der Adjusted Price.
Rangfolge nach diesem Wert, bei Gleichstand nach Jobidentität. Ein Produkt ohne
Referenzpreis oder ohne SDE-Definition schließt den Job aus der Rangfolge aus und
macht sie ausdrücklich unvollständig; Materialwerte ersetzen keinen fehlenden
Produktpreis. **In Produktion** im Nettowert bleibt beim Materialwert.

Rechts im Seitenkopf steht der ESI-Status: „ESI“ mit dem zusammengefassten
Zustand von Charakter-Sync, Wallets, Nettowert-Bewertung sowie Moon-,
Mineralien- und Reaktionsanalyse und „Stand …“ mit der Zeit der ältesten dieser
Quellen (heute nur Uhrzeit, sonst Datum und Uhrzeit). Läuft eine Quelle, heißt
er „Wird aktualisiert“; sonst gilt dieselbe Zusammenfassung wie beim
Programmstart (gemischt nutzbare und fehlende Quellen ergeben „Teilweise“), und
eine noch nie geladene Quelle zählt als fehlend. Ein Klick öffnet ein Popover
mit allen sechs Quellen, je Zustand und Zeit. Daneben startet „Alles
aktualisieren“ (`dashboard.refresh`) die bisherige Dashboard-Aktualisierung
(alle Charaktere synchronisieren, Nettowert neu bewerten) und danach Moon-,
Mineralien- und Reaktionsanalyse gleichzeitig. Gesperrt ist er während einer
Aktualisierung, solange einzelne Wallets aktualisiert werden, ohne Client-ID
und ohne Charaktere. Erfolgs- und Fehlermeldungen der Aktualisierung stehen in
einer Zeile unter dem Seitenkopf bis zur nächsten Aktualisierung. Bei Platzmangel
rücken Status und Knopf unter den Titel.

Die Kennzahlenreihe zeigt vier gleich hohe Karten nebeneinander, bei weniger
als 4 × 230 Punkten zwei je Zeile, noch schmaler untereinander:

- **Nettowert:** bekannter Gesamtwert der aktuellen Bewertung (bei
  unvollständiger Bewertung „Bekannt: …“, ohne Bewertung „Nicht verfügbar“),
  darunter die Veränderung im Zeitraum des Panels „Nettowert · Verlauf“ (Prozent,
  ohne positiven Ausgangswert ISK) mit denselben Regeln und Kennzeichen. Der
  Info-Knopf öffnet die Bewertungsdetails als Popover.
- **Wallet:** Summe der bekannten Salden, Quellzustand und „N von M Charakteren
  einbezogen“ (bricht bei Platzmangel um); ohne Charaktere „Keine verbundenen
  Charaktere“.
- **Fertigungs-Slots:** belegte Slots / Kapazität. Laufende (auch pausierte)
  und fertige, noch nicht ausgelieferte Jobs belegen einen Slot. Darunter „N
  bereit · M frei“, frei = Kapazität − belegt, nie negativ. Bei
  Teilkapazität stehen Kapazität und frei mit „≥“, ohne Kapazität „—“. Der
  Balken erscheint nur bei vollständig bekannter Kapazität.
- **Wissenschafts-Slots** (englisch „Shared science slots“; im Aktivitätsraster
  „Gemeinsame Wissenschafts-Slots“): dasselbe für Kopieren, Erfindung und ME-/TE-
  Forschung, darunter „Reaktionen belegt / Kapazität“.

Nur die beiden Slot-Karten folgen dem Minutentakt. „Kapazität je Aktivität“
zeigt im Kopf auch zugeklappt die Gesamtzeile „X von Y verfügbaren Job-Slots
aktiv“ (nur laufende Jobs, wie bisher) und bei Teilkapazität „Unvollständig“;
aufgeklappt folgen die sechs Aktivitätskarten und der Jobdaten-Hinweis. Der
Aufklappzustand wird gespeichert (`dashboard.capacity-by-activity-expanded`,
anfangs zugeklappt).

„Main-Hub-Chancen · Top 5“ rechnet mit denselben Funktionen wie die
Main-Hub-Chancen: letzter Main-Hub-Scan, gespeicherte Filter (Suche,
Kategorie, Gruppe, Favoriten, Produktfamilien und -klassen, Wertfilter,
Materialbudget, Mindestnachfrage, Mindestwerte für ROI, ISK/h und Gewinn bzw.
tägliches Gewinnpotenzial, Blaupausenfilter), Lager, Mindestbestände, Reservierungen
aktiver Pläne, Vertrags-, LP-Store- und Erfindungsangaben und Kostenblatt. Es
zeigt die fünf sichtbaren Zeilen mit dem höchsten ROI; Zeilen ohne ROI fallen
heraus, gleicher ROI ordnet nach Type-ID. Runs, ME und TE, die man in der
Ansicht je Zeile nur für die Sitzung ändert, gelten im Dashboard nicht. Spalten
Produkt (kopierbar, mit Icon), ROI und Gewinn (Spalte „Gewinn“ der Ansicht) im
Format der Ansicht; die Köpfe sortieren die fünf Zeilen. Unter dem Titel stehen
Hub (kopierbar) und „Aktualisiert …“ mit dem Marktstand, rechts „Alle Chancen“
zur Ansicht. Ohne Scan steht „Noch kein Main-Hub-Scan“; schließen die Filter
alles aus, „Keine Chance passt zu den Filtern der Main-Hub-Chancen.“; bleiben
nur Zeilen ohne ROI, „Keine sichtbare Chance hat einen verfügbaren ROI.“ Das
Dashboard lädt dafür wie die Ansicht die Vertrags- und Erfindungsangaben zum
Scan. Ein unveränderter Stand wird beim erneuten Öffnen wiederverwendet.

„Wallets“ zeigt drei Kacheln: „Summe verfügbar“, „Charaktere“ (einbezogen
von gesamt) und „Quellzustand“; sie stehen bei schmalem Panel untereinander.
Die Charakterdetails sind zunächst zugeklappt. Schlägt „Aktualisieren“ einer
Wallet fehl, steht darunter der Charaktername mit derselben Meldung wie beim
Charakter-Sync; lokale Fehler heißen „Der Wallet-Stand konnte lokal nicht
aktualisiert werden.“ Der Hauptgraph ist 280 Punkte
hoch und reserviert Innenraum für Zeit- und Wertbeschriftungen; die
Serienauswahl wechselt bei Platzmangel von Segmenten auf ein Menü. Hat die
gewählte Serie im Zeitraum keinen Wert, steht statt des Graphen „Keine Werte
für „…“ im gewählten Zeitraum.“; die Bedienungshilfe des Graphen nennt die
Serie.

„Nettowert · Verlauf“ hat eine Zeitraumwahl 7 T / 30 T / 90 T / Alle (Start
30 T, gilt bis zum Verlassen des Dashboards). Sie nutzt dieselbe Auswahl und
Filterung wie die Nettowert-Ansicht: die letzten N Tage einschließlich des Tags
des jüngsten Stands, gerechnet ab dessen Zeitpunkt. Hauptgraph und
Verlaufslinien je Charakter folgen dem Zeitraum. Neben der Auswahl steht die
Veränderung im Zeitraum: jüngster minus ältester Stand mit bekanntem
Gesamtwert, in ISK und Prozent (Prozent nur bei positivem Ausgangswert), grün
mit Pfeil nach oben oder rot nach unten. Ist einer der beiden Stände
unvollständig bewertet, steht gelb „aus bekannten Bestandteilen“ darunter.
Gibt es keine zwei bekannten Werte, steht „Veränderung im Zeitraum nicht
verfügbar“. Ohne gespeicherten Verlauf entfallen Auswahl und Veränderung. Die
Stufen heißen in beiden Ansichten auf Deutsch „7 T“, „30 T“, „90 T“, „Alle“,
auf Englisch „7D“, „30D“, „90D“, „All“.

Das Panel der negativen Reaktionen zeigt alle Reaktionen mit negativer
Wertschöpfung aus dem gemeinsamen Reaktionssnapshot, zunächst fünf und
aufklappbar vollständig. Markt, Run-Zahl, Transportziel und Kostenbasis stammen aus derselben Analyse
wie unter Kaufanalysen → Reaktionen. Der Detailknopf öffnet diese Unterseite
mit einmalig aktivem Negativfilter. Ein früher gespeicherter Dashboard-Gruppenfilter begrenzt die
Treffer nicht mehr. Nach Konfigurationsänderungen werden unpassende
Empfehlungen bis zur gemeinsamen Aktualisierung ausdrücklich zurückgehalten.

Mondmaterialien und Mineralien erhalten je eine kompakte Einkaufsliste mit
Material, günstigstem konfiguriertem Kaufort und Stückpreis, ebenfalls mit
Fünfer-Vorschau und vollständiger Aufklappansicht. Die Fachansichten zeigen
dieselbe vorbereitete Empfehlung zusätzlich zu ihren vorhandenen
Vergleichstabellen, dort jedoch ohne Aufklappen als kompaktes Raster: je
Material eine kleine Zelle mit Name, Kaufort und Stückpreis untereinander, die
Zellen fließend nebeneinander. Mineralien stehen alphabetisch; Mondmaterialien
stehen in je einer Zeile pro Klasse R4, R8, R16, R32 und R64 und darin
alphabetisch. Die Klasse ergibt sich aus einer festen Zuordnung der 20
Typ-IDs, weil die SDE-Gruppe `Moon Materials` keine Klasse trägt; ein
unbekannter Typ erscheint ausdrücklich ohne Klasse am Ende. Nur frische, standortpassende Märkte mit gültigen
Verkaufsangeboten sind Kandidaten; Preisgleichstände folgen der Reihenfolge der
konfigurierten Märkte. Fehlen Vergleichsmärkte, lautet die Angabe
„Günstigster verfügbarer Markt“ mit sichtbarer Einschränkung. Ein Material ohne
frisches Angebot bleibt ausdrücklich ohne Kaufort und Preis.
Auf dem Dashboard steht ohne jede Analyse „Noch keine Moon-Kaufanalyse“ bzw.
„Noch keine Mineralien-Kaufanalyse“, nach geänderten Einstellungen
„Einstellungen geändert. Aktualisiere die Kauforte.“ In beiden Kaufpanels und
im Mineralpreis-Panel steht „Einkaufsanalyse öffnen“ vor dem
Aktualisieren-Symbol („Kaufanalyse aktualisieren“ bzw. „Mineralienpreise
aktualisieren“).
In den beiden Fachansichten scrollt die ganze Seite senkrecht; die aufgeklappte
Einkaufsliste schiebt die Vergleichstabelle nach unten, statt Kopfbereich,
Berechnungsgrundlage oder Tabelle zu verdrängen. Die Vergleichstabelle scrollt
bei vielen Märkten nur noch waagerecht.

Der Mineralienticker übernimmt Mineral, Stückpreis und Kaufort direkt aus
derselben Mineralien-Einkaufsanalyse. Regionale Tagesdurchschnittspreise und
Tagesänderungen gehören nicht mehr zu diesem Ticker. Ansichtenwechsel teilen
laufende Aktualisierungen und nutzen passende vorhandene Ergebnisse innerhalb
des fünfminütigen Wiederverwendungsfensters. Aufklappen startet keine Analyse.

„Mineralien am Home Hub“ steht rechts neben dem Ticker und vergleicht nach dem
Referenzbild des Eigentümers die acht Standardmineralien am Home Hub mit dem
Main Hub (Eigentümerentscheide 25.11.2026, siehe
[DECISIONS.md](Documentation/Consolidation/DECISIONS.md)). Beide Preise stammen
aus derselben Mineralien-Kaufanalyse und sind ihre 10-%-Grenze: genau das
1,10-Fache des niedrigsten gültigen Sell-Preises am exakt konfigurierten Ort.
Die Abweichung „Home vs. Main“ ist (Home − Main) / Main in Prozent mit einer
Nachkommastelle und Vorzeichen; weil beide Preise denselben Faktor tragen,
entspricht sie der Abweichung der niedrigsten Sell-Preise. Grün heißt am Home
Hub günstiger, rot teurer, grau „0,0 %“, jeweils ohne Transport, Steuern und
Gebühren. Preise unter 1.000 ISK stehen mit zwei Nachkommastellen, ab 1.000 ISK
ganzzahlig. Die Zeilen beginnen in der Reihenfolge Tritanium, Pyerite,
Mexallon, Isogen, Nocxium, Zydrine, Megacyte, Morphite; die Köpfe „Mineral“,
„Home Hub“, „Main Hub“ und „Home vs. Main“ sortieren nach Name, Preis bzw.
Abweichung, fehlende Werte aufsteigend nach den bekannten, Gleichstand nach
Typ-ID. Die Sortierung gilt bis zum Verlassen des Dashboards. Unter dem Titel
stehen beide Hubs mit kopierbarem Ortsnamen, die Mineralnamen sind kopierbar
und tragen den Verlaufslink. Nur frische Märkte zählen: Fehlt am frischen Markt
ein Angebot, steht „Kein Angebot“; ist ein Markt veraltet, gesperrt, nicht
erlaubt oder nicht geladen, steht sein Zustand in jeder Zeile und als Hinweis
unter der Tabelle. Die Abweichung zeigt dann „—“, nie 0 %. Alle acht Zeilen
bleiben stehen. Fehlt Home oder Main Hub, nennt die Kachel das und öffnet die
Markteinstellungen; sind beide derselbe Ort, steht „Home Hub und Main Hub sind
derselbe Ort; es gibt nichts zu vergleichen.“ Ohne Analyse oder nach
geänderten Einstellungen gelten dieselben Hinweise wie im Kaufpanel. Öffnen und
Aktualisieren wirken wie im Ticker.

Ressourcenverhalten des Dashboards: Gespeicherte Asset-, Blueprint-, Job-,
Order-, Vertrags- und Wallet-Snapshots werden für die Vermögensbewertung im
Hintergrund dekodiert; auch die Bewertungsprojektionen laufen außerhalb des
Main-Threads. Während eines vollständigen Dashboard-Abgleichs bewertet das
Dashboard das Vermögen einmal nach dem Sync aller Charaktere statt nach jedem
einzelnen; läuft bereits eine Bewertung, werden die Eingaben nicht erneut
dekodiert. Nur die Jobkarten aktualisieren sich minütlich. Das Dashboard liest
nur seine eigenen Einstellungszeilen (`dashboard.*`). Der vorbereitete
Jobsnapshot und der dekodierte Vermögensverlauf bleiben für unveränderte
Eingaben im Arbeitsspeicher, sodass eine Rückkehr zum Dashboard sie ohne
erneutes Dekodieren zeigt. Inhalte, Rechenregeln und fehlende Datenzustände
sind unverändert.

Beim Programmstart lädt die App alle Daten automatisch in einem zentralen
Ablauf (Eigentümerentscheid 20.10.2026, [Entscheidung](Documentation/Consolidation/DECISIONS.md)).

1. **Charaktere und Konfiguration:** Gleichzeitig laufen der vollständige
   Charakter-Sync (jeder verbundene Charakter genau einmal je App-Prozess) und
   das Laden der Planner-Konfiguration.
2. **Analysen:** Danach starten Reaktionen, Mondmaterial- und
   Mineralien-Analyse.
3. **Scans:** Gleichzeitig werden der automatische Main-Hub-Chancen-Scan und
   der Public-Contracts-Import freigegeben. Der Hub-Scan (Main, Home,
   Coalition) läuft nach jedem Programmstart einmal, auch wenn der gespeicherte
   Scan jünger als 6 Stunden ist, weil die Orderbücher für den Handel nur im
   Arbeitsspeicher liegen. Danach gilt wieder der 6-Stunden-Abstand.

Der Ablauf gehört nicht zu einer Ansicht und läuft unabhängig vom gewählten
Bereich weiter. Das Dashboard wartet beim ersten Aufruf auf das Sync-Ergebnis
dieses Ablaufs und synchronisiert nicht ein zweites Mal; ohne Hintergrunddienste
synchronisiert es wie bisher selbst.

Die Seitenleisten-Karte **Automatic data** zeigt unter **Programmstart** den Stand
dieses Ablaufs. Es gibt je eine Zeile für Charaktere, Lager & Baupläne,
Reaktionen, Mondmaterialien und Mineralien; darunter folgen wie bisher die
Zeilen für Verträge und Main-Hub-Markt. Jede Zeile nennt einen Zustand (Wartet,
Laufend, Aktuell, Teilweise, Veraltet, Verboten, Nicht verfügbar) und, falls
bekannt, die Uhrzeit des letzten Datenstands.

- **Charaktere:** Grundlage ist das Sync-Ergebnis des Startablaufs. Scheitern
  einzelne Charaktere, gilt der Stand als Teilweise, scheitern alle, als Nicht
  verfügbar. Unter der Zeile steht dann der Grund je Charakter, gleiche Gründe
  zusammengefasst und die Namen kopierbar. Unterschieden werden: gespeicherte
  Autorisierung nicht lesbar, Fehler bei EVE SSO oder ESI (zum Beispiel
  Schlüsselbund nicht lesbar, fehlende Autorisierung, Berechtigung abgelehnt,
  Ratenlimit, Serverfehler, Dienst nicht erreichbar), Ergebnis eines anderen
  Charakters verworfen und lokales Speichern fehlgeschlagen. Der manuelle
  Dashboard-Abgleich nennt dieselben Gründe in seiner Fehlermeldung. Es werden
  keine Token-Inhalte angezeigt.
- **Lager & Baupläne:** Grundlage sind die gespeicherten ESI-Metadaten der
  Domänen `assets` und `blueprints`. Fehlt für einen Charakter eine davon, ist
  der Stand nicht Aktuell, sondern Teilweise.
- **Analysen:** Sie fassen die Marktzustände ihres Snapshots zusammen. Eine
  fehlgeschlagene Aktualisierung mit erhaltenem Snapshot gilt als Veraltet.

Die Anzeige startet keine Abrufe und macht aus fehlenden Daten weder einen
aktuellen Stand noch null.

Der Charakter-Sync verwendet den bestehenden vollständigen Ablauf. Dazu gehören insbesondere Wallet, Assets, Industriejobdaten,
Orders, private Contracts sowie zugängliche Corporation-Wallets und -Assets.
Offene Orders ergänzt er um Station oder Struktur samt Sonnensystem und die
ursprüngliche Menge (Abschnitt „Marktaufträge“).
Einzelne Fehler behalten den letzten bekannten Quellstand und werden als
partiell gemeldet; sie ersetzen ihn nicht durch null. Die Wallet-Karte bietet
denselben Ablauf zusätzlich als sichtbare manuelle Aktualisierung an und kann
den Saldo eines einzelnen Charakters gezielt aktualisieren.

Nach einer erfolgreichen Aktualisierung der öffentlichen Referenzpreise wird
höchstens ein Vermögenspunkt pro lokalem Kalendertag gespeichert. Eine
weitere Aktualisierung am selben Tag ersetzt diesen Tagespunkt; Tage, an denen
die App keinen Punkt erfasst hat, werden nicht erfunden. Die Zeitachse verwendet
die wirklichen Datumsabstände. Die Wertachse passt sich dem sichtbaren Bereich
an, damit kleine Aenderungen nicht durch einen erzwungenen Nullpunkt
verschwinden. Gesamtwert, Wallet, Assets und **In Produktion** können getrennt
betrachtet werden; auf der Net-Worth-Seite sind Komponenten einzeln ein- und
ausblendbar.

Persönliche und Corporation-Assets erhalten das ESI-Kennzeichen
`is_blueprint_copy` durch Synchronisierung und Speicherung hindurch. Ob ein
Asset ein Original oder eine Kopie ist, entscheidet zuerst der gespeicherte
ESI-Blueprint-Datensatz mit derselben Item-ID, danach das Asset-Kennzeichen;
gestapelte Blueprints sind immer Originale. Einzelne Blueprints ohne Datensatz
und Kennzeichen sowie Assets ohne SDE-Klassifikation bleiben ausdrücklich
unbewertet und sichtbar unvollständig.

- **BPO** werden mit der Wiederbeschaffungsschätzung aus **Baupläne** bewertet:
  SDE-Basispreis plus Forschungskosten bis zum aktuellen ME/TE-Stand mit den
  Forschungsanlagen und Systemindizes des Profils. Unerforschte Originale
  (ME 0/TE 0, auch gestapelte) benötigen dafür keine Forschungsanlage. Fehlt sie
  bei erforschten Originalen, zählt nur der SDE-Basispreis als Untergrenze; die
  Assets gelten dann als Schätzung und unvollständig. Ohne SDE-Basispreis greift
  der ESI-Referenzpreis.
- **BPC** werden mit dem niedrigsten Preis je Durchlauf aus öffentlichen,
  eindeutig zurechenbaren Einzel-BPC-Verträgen (Item Exchange, ein angebotener
  Posten, keine Gegenposten) desselben Bauplantyps aus dem lokalen
  Vertragsindex bewertet, multipliziert mit den verbleibenden Runs des eigenen
  Datensatzes. Der ESI-Preis des Bauplantyps wird für Kopien nie verwendet.
  Ein Angebot zählt nur, wenn sein Preis je Run nicht über dem Marktwert des
  Produkts eines Runs liegt (ESI Average Price des Produkts, Adjusted Price als
  Fallback, mal SDE-Ausstoß je Fertigungs-Run). Teurere Angebote gelten als
  unplausibel und werden ignoriert. Ohne Produktpreis gilt die Regel ohne
  diese Grenze. Kopien ohne Runs oder ohne plausibles Angebot bleiben
  unbewertet und erscheinen als „BPC-Stapel ohne plausiblen Vertragspreis“;
  sie machen die Summe wie bisher nicht unvollständig.

Die Charaktertabelle zeigt BPO- und BPC-Anteil je Charakter unter dem Namen.
Ihre Spalten haben feste Breiten, damit Kopf und Zeilen unabhängig von der
Länge der Hinweiszeile bündig bleiben; Hinweise brechen um, statt die Spalte zu
verbreitern. Eine normale Aktualisierung ergänzt die verfügbaren Quelldaten. Historische Vermögenssummen behalten ihren
ursprünglichen Regelstand; neue Aufzeichnungen verwenden die korrigierte
Bewertungsrichtlinie. Details: [Fehlerkorrekturen und Wiederherstellung](Documentation/REVIEW_FIXES_2026-10-02.md).

**Übergaben zwischen eigenen Charakteren** (Eigentümerentscheid 05.12.2026):
ESI hält die Asset-Liste jedes Charakters bis zu einer Stunde vor. Zwei kurz
nacheinander gelesene Charaktere können deshalb verschiedene Zeitpunkte zeigen.
Der Sync speichert zu jeder Asset-Liste, wann ESI sie erstellt hat
(`Last-Modified`) und wann sie abläuft (`Expires`). Verschwindet ein
zusammengesetztes Item (Container, Schiff o. Ä., kein Bauplan) zwischen zwei
Abrufen samt Inhalt aus der Liste eines Charakters, merkt sich der Sync diesen
Abgang, bis das Item zurückkehrt, höchstens sechs Stunden. Lose Stapel und
Baupläne werden nicht verfolgt, weil sie laufend durch Zusammenlegen,
Verkaufsaufträge und Industriejobs verschwinden.

Bei der Bewertung gilt ein Abgang als **möglicherweise unterwegs**, wenn das
Item in keiner aktuellen Liste eines eigenen Charakters oder einer zugänglichen
Corporation steht und die Liste eines anderen eigenen Charakters älter ist als
der Abgang. Abgänge ohne bekannten Wert zählen nicht. Die Bewertung ist dann
vorläufig und unvollständig; der letzte bekannte Wert wird angezeigt, aber nicht
eingerechnet (mit „mindestens“, wenn Teile unbewertet sind). Die
Nettowert-Ansicht nennt Container und Schiffe, Items, abgebenden Charakter und
Wert, die Assets-Karte den Wert, und der Tagespunkt im Gesamtgraphen trägt einen
Ring. Sobald die älteren Listen abgelaufen sind (ohne `Expires` eine Stunde nach
ihrem Stand), liest die App diese Charaktere 30 Sekunden später automatisch neu,
bewertet erneut und ersetzt den Tagespunkt. Das geschieht höchstens dreimal in
Folge und nicht ohne Hintergrunddienste. Sind danach alle anderen Listen neuer
und fehlt das Item weiter, gilt es als abgegangen (verkauft, zerstört oder in
einen Corporation-Hangar ohne Zugriff gelegt), und der Hinweis entfällt.
Gespeicherte Listen von vor dem 05.12.2026 haben keinen ESI-Zeitstand; für sie
zählt der Abrufzeitpunkt. Entscheidungen:
[DECISIONS.md](Documentation/Consolidation/DECISIONS.md) (05.12.2026).

**In Produktion** bewertet die bereits verbrauchten SDE-Materialmengen aktiver,
pausierter oder abholbereiter Manufacturing- und Reaction-Jobs mit ESI Average
Price und Adjusted Price als Fallback. Bekannte ME-Werte vorhandener
Blueprintinstanzen werden angewendet. Materialien ohne Referenzpreis werden
rekursiv über ihre eigenen SDE-Eingänge (bis zu vier Ebenen, je Ausgabeeinheit)
mit derselben Preisregel bewertet. Ausgelieferte, abgebrochene und
zurueckgesetzte Jobs zaehlen nicht. Da ESI fuer den installierten Job keine
vollständige Facility-/Rig-Materialmodifikation liefert, bleibt dieser Anteil
als Schätzung gekennzeichnet. Fehlende Job-, Blueprint-, SDE- oder Preisdaten
bleiben explizit unvollstaendig und werden weder als null noch als erfundener
Wert behandelt.

Die sechs Karten von „Kapazität je Aktivität“ verwenden ein stabiles Raster: bei
ausreichender Breite drei Spalten und zwei Zeilen, bei mittlerer Breite zwei
Spalten und bei sehr schmaler Darstellung eine Spalte. Die Karten werden damit
nicht mehr als unausgewogene Fünf-plus-eins-Anordnung verteilt. Die fachliche
Reihenfolge und die getrennten unbekannten oder teilweisen Zustände bleiben bei
jedem Raster erhalten.

## Zentrale Fachregeln

### Marktrollen und Preise

Main Hub, Home Hub und Coalition Hub sind getrennte Rollen. Die Planner-Käufe
kommen von den im Planner gewählten **Einkaufsorten** (siehe „Blueprints,
Industrie und Reaktionen“); ohne eigene Wahl ist das der Main Hub. Produktions- und
Verkaufslogistik richtet sich nach den exakten konfigurierten Ortskennungen.
Ein gleicher Start- und Zielort erzeugt keinen Transportweg. Player-Structure-
Märkte bleiben ohne passende Berechtigung oder Dockingzugriff unverfügbar.

Jeder gespeicherte Handelsort trägt neben Station bzw. Struktur und
Sonnensystem auch seine **Region**. NPC-Stationen erhalten sie wie bisher bei
der Auswahl. Spielerstrukturen erhalten sie seit 24.10.2026 ebenfalls bei der
Auswahl: ESI nennt für Strukturen nur das Sonnensystem, die App ermittelt die
Region daraus über die zwischengespeicherte öffentliche Abfrage System →
Konstellation → Region. Für schon gespeicherte Orte ohne Region (Handelsorte
und der ältere Logistik-Hub) trägt die App die Region beim Programmstart auf
demselben Weg nach und schreibt nur dieses Feld in die gespeicherte
Konfiguration. Eine bekannte Region wird nie überschrieben. Ist das System
unbekannt oder ESI nicht erreichbar, bleibt die Region unbekannt; der Handel
meldet das und bittet, den Hub erneut zu wählen.

Die Markteinstellungen kennen keine Mindest- oder Zielmarge für Verkäufe.
Gewinn, Marge und ROI erscheinen in jedem Bereich ohne Schwellenbewertung.
Ältere gespeicherte Margenwerte werden beim Laden ignoriert und beim nächsten
Speichern der Markteinstellungen nicht mehr geschrieben.

Die Mineralien-Kaufanalyse, ihre Kaufempfehlungen, der Dashboard-Ticker und
die Kachel „Mineralien am Home Hub“ umfassen nur die acht Standardmineralien (Typ-IDs 34–40 und 11399). Weitere
veröffentlichte Typen der SDE-Gruppe `Mineral` sind seltene Sondermineralien ohne
Rolle in der regulären Produktion und werden bewusst nicht angezeigt
(Eigentümerentscheid 19.10.2026).

Mondmaterial- und Mineralien-Kaufanalyse verwenden gemeinsam alle ausdrücklich
gewählten Main-, Home- und Coalition-Hubs sowie zusätzliche Vergleichsmärkte.
Ein Ort erscheint auch bei mehreren Rollen nur einmal. Für jeden Gegenstand und
Ort ist der niedrigste gültige Sell-Preis die Basis; die angezeigte
10-%-Preisgrenze liegt exakt beim 1,10-Fachen. Die zugehörige Menge ist die
Summe aller verbleibenden Sell-Order-Mengen bis einschließlich dieser Grenze.
Nur aktuelle Märkte erhalten einen Preisrang, Gleichstände teilen denselben
Rang. Die Analyse berücksichtigt weder Transport noch Steuern oder Gebühren.
Fehlende, gesperrte, teilweise oder veraltete Marktdaten bleiben sichtbar und
werden nicht als Preis oder Menge null ausgegeben.

Preisentscheidungen verwenden die benötigte Gesamtmenge und die verfügbare
Markttiefe. Einzelpreise, SDE-Basispreise oder ESI-Adjusted-Prices sind kein
Ersatz für eine unvollständige Marktquote. Kosten, Ersatzwert, unmittelbarer
Zahlungsbedarf, Logistik, Steuern/Gebühren, Erlös, Wertschöpfung, Profit, Marge
und ROI bleiben getrennt nachvollziehbar.

### Handel

Unter **Handel → Handelsrouten** vergleicht die App Marktgruppen zwischen den Hubs nach dem
Referenzbild des Eigentümers. Die verbindlichen Formeln stehen im
[Handel-Plan, Abschnitt C](Documentation/HANDEL_PLAN.md).

- **Routen:** Main → Home, Main → Coalition, Home → Coalition, Coalition →
  Home, Home → Main und Coalition → Main. Die Routen sind getrennt, die
  zuletzt gewählte wird gespeichert.
  Station Trading innerhalb eines Hubs gibt es nicht (Eigentümerentscheid
  22.10.2026). Sind Quell- und Ziel-Hub derselbe Ort, weist die Ansicht darauf
  hin, dass es keine Handelsroute gibt.
- **Marktgruppen:**
  - Der Nutzer wählt einen Knoten im SDE-Marktgruppenbaum, über die Wurzelliste,
    die Suche oder die Pfadleiste.
  - Jede direkte Untergruppe wird zu einer Kachel mit allen Items ihres
    Teilbaums. Eigene Items des Knotens bilden eine Zusatzkachel.
  - Der gewählte Knoten wird gespeichert und gilt für alle Modi.
  - Ein Katalog ohne Marktgruppen (Adapter 1–4) zeigt „SDE-Neuimport nötig“.
    Ohne aktiven Katalog erscheint „Kein SDE-Katalog“. Beide Zustände verlinken
    die SDE-Einstellungen.
- **Item-Suche:**
  - Das Feld „Item suchen“ findet ab zwei Zeichen veröffentlichte Markt-Items
    über alle Marktgruppen, nach englischem oder deutschem Namen.
  - Solange eine Suche aktiv ist, ersetzt die Kachel „Item-Suche“ die
    Marktgruppen-Kacheln. Sie zeigt dieselbe Tabelle plus ROI für die gewählte
    Route, in der Sortierung der Tabellenspalten.
  - Angezeigt werden höchstens 50 Treffer; gibt es mehr, weist die Kachel
    darauf hin. Die Auswahl bevorzugt exakte Treffer, dann Namensanfänge, dann
    kurze Namen. Kein Treffer und eine fehlgeschlagene Suche sind eigene Zustände.
  - Der Suchtext wird nicht gespeichert. Die gewählte Marktgruppe bleibt erhalten
    und erscheint wieder, sobald das Feld geleert ist.
- **Kachel:**
  - Kopfzeile mit Chips für Quelle, Ziel und Anzahl der Items.
  - Umschalter Min-Sell/Max-Buy für Quelle und Ziel. Quelle Min-Sell bedeutet
    Sofortkauf, Max-Buy eine eigene Buy-Order. Ziel Min-Sell bedeutet eine
    eigene Sell-Order, Max-Buy einen Direktverkauf.
  - Tabelle mit Name, Quellpreis, Zielpreis, Diff % und Gewinn/m³, auch ohne
    Details. Gewinn/m³ setzt den Gewinn ins Verhältnis zum Packvolumen; die
    Formel steht im [Handel-Plan, Abschnitt C](Documentation/HANDEL_PLAN.md).
    Fehlen Gewinn oder Packvolumen, zeigt die Spalte „—“.
  - Pfeile: ab einstellbaren 25 % ein Pfeil nach oben (gelb), ab 30 % ein
    Doppelpfeil (rot), bei negativer Differenz ein Pfeil nach unten (grün).
    Die beiden Schwellen sind gekoppelt: Der Doppelpfeil liegt immer
    mindestens 1 % über dem Pfeil. Wird der Pfeil darüber hinaus erhöht,
    wandert der Doppelpfeil mit; der Doppelpfeil lässt sich nicht unter
    Pfeil + 1 % senken. Ältere gespeicherte Werte werden beim Lesen ebenso
    angehoben.
  - **Details anzeigen** ergänzt die Spalten Einkauf, Transport,
    Netto-Verkauf, Gewinn, Marge, ROI, Ø Bedarf/Tag, Nachfrage heute und Tiefe
    (Stückzahl zum Zielpreis) und Offen (Logbuch). Die Detailtabelle scrollt
    innerhalb der Kachel horizontal.
  - Ohne Details stehen Gruppenkacheln nur dann nebeneinander, wenn jede
    Kachel ihre vollständige Tabelle (Name und neun Zahlenspalten, rund
    1.130 pt) aufnehmen kann; sonst stehen sie untereinander und füllen die
    Fensterbreite. Ist das Fenster schmaler als eine Tabelle, scrollt sie
    innerhalb der Kachel horizontal, statt Spalten abzuschneiden.
  - Ohne Details zeigt ein Buch-Symbol neben dem Namen die offene
    Logbuch-Menge.
  - **Ins Logbuch** (Plus-Symbol neben dem Namen, getrennt vom Kopier-Klick)
    öffnet einen vorbefüllten Logbuch-Eintrag mit:
    - eigenem Orderpreis,
    - eingefrorenen Gebühren,
    - geplantem VK einen Preisschritt unter dem besten Sell bzw. dem besten Buy
      bei Direktverkauf,
    - exaktem Transport für die eingegebene Menge.
  - Alle Spalten sind sortierbar, die Sortierung gilt für alle Kacheln außer
    der Top-20-Kachel. Unbekannte Werte stehen aufsteigend hinten und absteigend
    vorn.
  - Item- und Ortsnamen sind per Klick kopierbar. Fehlende Werte zeigen „—“, ein
    Info-Symbol nennt den Grund.
- **Handelsvolumen** (Regeln im [Handel-Plan, Abschnitte L bis N](Documentation/HANDEL_PLAN.md)):
  - Es gibt zwei getrennt beschriftete Werte: **Zielhub N T** (hub-genau) und
    **Region N T** (ganze Region des Zielhubs). ESI bietet keine Markthistorie
    je Station oder Struktur.
  - **Zielhub N T** stammt aus der Bestandshistorie des Zielhubs (siehe
    [Marktbestand-Historie](#marktbestand-historie-erfassung), Regeln im
    [Handel-Plan, Abschnitt M](Documentation/HANDEL_PLAN.md)). Der Wert ist
    die Summe der **Teilverkäufe**, also der Stück, um die noch gelistete
    Verkaufsorders zwischen zwei Bestandspunkten kleiner wurden. Das ist eine
    Untergrenze.
    - Der Tooltip nennt je Zeitraum die Obergrenze inklusive ganz
      verschwundener Orders (verkauft, storniert oder abgelaufen), die
      erfassten Tage von N und das Ø je erfasstem Tag.
    - Tage ohne bekannte Änderung zählen nicht. Fehlt ein Tag oder ist einer
      nur teilweise erfasst (erster Punkt, Lücke über 72 Stunden), steht der
      Wert in Warnfarbe.
    - Ohne Bestandspunkt oder ohne bekannte Änderung im Zeitraum zeigt die
      Spalte „—“.
  - **Bestand Ziel** (immer sichtbar) zeigt die Sell-Stück des Zielhubs beim
    letzten Bestandspunkt. Der Tooltip nennt Sell-Orders, Buy-Stück,
    Buy-Orders und den Zeitpunkt. **Bestand Quelle** zeigt dasselbe für den
    Quell-Hub, nur mit „Details anzeigen“.
  - **Netto Ziel N T** (immer sichtbar) ist die Veränderung der gelisteten
    Sell-Stück: Zugang minus Teilverkäufe minus verschwundene Orders.
    Positiv grün, negativ rot, unvollständig in Warnfarbe. Der Tooltip
    schlüsselt jeden Zeitraum auf.
  - Die Bestandswerte werden nur geladen, solange der Handel angezeigt wird.
  - Die Zeilen einer Kachel werden nur neu berechnet, wenn sich einer ihrer
    Eingänge ändert: Route, Quell- oder Zielseite, Marktstand, Gebühren,
    Transport, Bestandshistorie, Regionshistorie, Logbuch, Zeitraum oder der
    UTC-Tag. Die Top-20-Kachel und die Item-Suche verwenden dieselben Zeilen.
    Während die Regionshistorie lädt, aktualisiert sich nur die
    Fortschrittszeile; die Tabellen bleiben stehen, bis neue Daten da sind.
  - **Einziger Markt der Region:** Ein Schalter je Handelsort in den
    Markteinstellungen („Einziger Markt der Region“, Standard aus) erklärt,
    dass die Region keinen weiteren Markt hat. Ist er beim Zielhub an, zeigt
    die Zielhub-Spalte die regionale ESI-Historie statt der Ledger-Schätzung,
    beschriftet „Zielhub N T (Region)“; der Tooltip nennt die Quelle. Der
    Zeitraum ist dann vollständig, weil ESI Tage ohne Handel als bekannte 0
    liefert. Der Schalter wird mit der Produktionsbasis gespeichert und beim
    Wechsel auf einen anderen Ort zurückgesetzt.
  - **Region N T**: Quelle ist die öffentliche ESI-Markthistorie
    (`/markets/{region_id}/history/`) der **Region des Zielhubs**, also dort,
    wo verkauft wird. Sie ist regional und nicht hub-genau. Sie nennt nur das
    Gesamtvolumen beider Orderseiten; Kauf- und Verkaufsseite werden weder
    getrennt noch geschätzt.
  - Ein Umschalter 1/2/5/7/30 T wählt den Zeitraum; die Wahl wird gespeichert,
    der Standard ist 7 T.
  - Immer sichtbar sind die Spalten **Zielhub N T**, **Bestand Ziel**,
    **Netto Ziel N T**, **Region N T** (Stück) und **Gewinn/Tag (Region)**. Gewinn/Tag (Region) ist Gewinn je Stück × Ø
    in der Region gehandelte Stück pro Tag. Das ist eine Obergrenze, weil sich
    andere Händler dieses Volumen teilen. Ein negativer Gewinn bleibt negativ.
  - Daneben stehen immer **Gewinnpot. Zielhub N T** und **Gewinnpot. Region
    N T**: Gewinn je Stück × im gewählten Zeitraum am Zielhub bzw. in der
    Region gehandelte Stück, in ganzen ISK, sortierbar. Ohne Gewinn oder
    Volumen bleibt der Wert unbekannt („—“). Der Zielhub-Wert rechnet mit den
    Teilverkäufen. Bei unvollständig erfasstem Zielhub-Zeitraum erscheint
    der Wert in Warnfarbe; bei „Einziger Markt der
    Region“ heißt die Spalte „Gewinnpot. Zielhub N T (Region)“. Beides sind
    Obergrenzen. Regeln: [Handel-Plan, Abschnitt O](Documentation/HANDEL_PLAN.md).
  - Die Details ergänzen **Ø Region/Tag**.
  - Der Tooltip der Spalte „Region“ nennt alle fünf Zeiträume mit Stück und
    Ø/Tag sowie den letzten enthaltenen UTC-Tag.
  - Der Zeitraum endet mit dem Tag vor dem UTC-Datum von `Last-Modified` der
    ESI-Antwort; ohne Header mit dem Tag vor dem Abruf. Ein von ESI
    gemeldeter neuerer Tag verschiebt das Ende nach vorn. Tage ohne Eintrag
    zählen als 0 Stück, weil ESI Tage ohne Handel auslässt.
  - Geladen wird beim Anzeigen einer Marktgruppe für alle ihre Items, mit
    höchstens vier gleichzeitigen Anfragen und sichtbarem Fortschritt.
  - Jede Historie wird je Region (also je Zielhub) und Item nur einmal je
    UTC-Tag geladen. Eine Historie gilt als aktuell, wenn sie bis gestern
    reicht oder heute abgerufen wurde; ein Abruf vor dem täglichen
    ESI-Update wird am selben Tag also nicht wiederholt. Ein Item ohne
    Historie bleibt für die Laufzeit unverfügbar und wird nicht erneut
    angefragt.
  - Je Region läuft höchstens ein Abruf; weitere Items werden angehängt. Der
    Abruf hängt nicht an der Ansicht: Verlassen des Handels oder Wechsel der
    Marktgruppe verwirft keine geladenen Werte. Die Werte liegen nur im
    Arbeitsspeicher.
  - Fehlende Werte zeigen „—“. Der Tooltip nennt den Grund: Region des
    Zielhubs unbekannt, Historie lädt, ESI lieferte keine Historie (404 wird
    24 Stunden gemerkt) oder noch nicht geladen. Eine Statuszeile nennt die
    Zahl der Items ohne Historie bzw. eine unbekannte Region.
  - Die neuen Spalten sind sortierbar, und zwar nach dem Wert des gewählten
    Zeitraums. Die Top-20-Rangfolge bleibt unverändert.
  - **Ø Bedarf/Tag** sind die Teilverkäufe des gewählten Zeitraums je
    erfasstem Tag, **Nachfrage heute** die Teilverkäufe des laufenden
    UTC-Tags. Beide stammen aus der Bestandshistorie, auch bei „Einziger
    Markt der Region“.
- **Top-20-Kachel** (Regeln im [Handel-Plan, Abschnitte J und K](Documentation/HANDEL_PLAN.md)):
  - Sie steht als erste Kachel über den Untergruppen-Kacheln und umfasst alle
    Items der gewählten Marktgruppe.
  - Sie erscheint nur, wenn die Gruppe mehr als eine Kachel oder mehr als 20
    Items hat.
  - **Rangfolge nach** Gewinn/m³ oder ROI. Die Auswahl wird gespeichert; ohne
    gültige Auswahl gilt Gewinn/m³. Eine Rangfolge nach Diff % gibt es nicht.
  - Eigene Umschalter Min-Sell/Max-Buy für Quelle und Ziel.
  - Gerankt werden nur Items mit bekanntem positivem Gewinn und positivem
    Kennzahlwert, höchstens 20. Gibt es weniger, ist die Liste kürzer; der Chip
    nennt „Top N von M Items“.
  - Bei Rangfolge nach ROI steht die Spalte ROI immer sichtbar direkt nach
    Gewinn/m³, auch ohne Details. Die Spalte Diff % bleibt als Information.
  - Eine Fußzeile nennt getrennt, wie viele Items ohne bekannten Wert und wie
    viele ohne positiven Gewinn oder Wert nicht gerankt sind.
  - Hat kein Item einen positiven Wert, sagt die Kachel das ausdrücklich und
    nennt die nötigen Daten: bei Gewinn/m³ Preise, Gebühren, Transport und
    Packvolumen, bei ROI Preise, Gebühren und Transport.
  - Eigene Sortierung: Beim Öffnen und bei jedem Wechsel der Kennzahl steht sie
    auf der Kennzahl absteigend. Klicks auf die Spaltenköpfe sortieren nur diese
    Kachel.
  - Spalten, Details, Kopier-Klick und **Ins Logbuch** wie in jeder Kachel; die
    Vorbefüllung nutzt die Umschalter der Top-20-Kachel.
- **Datenquellen:**
  - Preise und Tiefe: Main Hub aus dem Main-Hub-Scan, Home und Coalition aus
    der Marktübersicht der Hub-Chancen-Scans. Ein Hub, der einem anderen
    entspricht, nutzt dessen Daten.
  - Tagesbedarf: die Bedarfssnapshots der Hub-Chancen.
  - Handelsvolumen: die regionale ESI-Markthistorie der Zielregion.
  - Gebühren: das Händlerprofil der jeweiligen Hub-Rolle.
- **Marktdaten nur im Speicher:** Sie entstehen mit den Hub-Scans und liegen
  nur im Arbeitsspeicher. Nach einem Neustart lädt der automatische Hub-Scan
  sie einmal (15 s nach der Startfreigabe, unabhängig vom 6-Stunden-Abstand);
  bis dahin sagt die App ausdrücklich, dass sie fehlen. Ist die automatische
  Main-Hub-Aktualisierung abgeschaltet, bleibt es beim manuellen Abruf.
  **Hub-Märkte aktualisieren** startet denselben Main-, Home- und
  Coalition-Scan wie die Hub-Chancen.
- **Transport:**
  - Jede Route besteht aus gerichteten Etappen. Main ↔ Home und Home ↔
    Coalition sind je eine Etappe. Main → Coalition und Coalition → Main
    laufen wahlweise über Home (zwei Etappen) oder direkt (eine Etappe);
    die Wahl gilt je Richtung.
  - Jede Etappe folgt ihrer Regel aus der
    [Streckenübersicht](#logistik-strecken-services-und-eigene-sprünge):
    passende JF-Service-Route, sonst eigener Jump Freighter. Dieselbe Regel
    gilt in Planer, Hub-Chancen, Reaktionen und Lagerverkauf.
  - Der Handel rechnet immer mit Transport, unabhängig vom Hauptschalter
    „Transportkosten in Berechnungen einbeziehen“.
  - Die Etappen werden mit ihrer genutzten Route oder ihrem Sprung angezeigt;
    fehlende Angaben verlinken die Logistikeinstellungen.
- **Rechenregeln:**
  - Eigene Orders liegen einen zulässigen Preisschritt besser als die beste
    Order. Zulässig sind höchstens 4 signifikante Stellen und mindestens
    0,01 ISK. Diese Regel stammt aus dem Wissensstand des Assistenten und ist
    nicht gegen eine CCP-Quelle belegt.
  - Gebühren für Relist oder Orderänderung sind nicht enthalten.
  - JF-Service-Route je Einheit: anteilig nach der Formel der günstigsten
    passenden Route, ohne Mindestpreis, Rundung und Rush. Das Mengenangebot
    für eine konkrete Menge (Logbuch, Wallet-Abgleich) enthält Mindestpreis
    und Rush nach der Vorgabe der Logistikeinstellungen. Collateral ist der
    Einkaufswert.
  - Eigener Jump Freighter je Einheit: Kosten je Flug ÷ nutzbare Ladung ×
    Stückvolumen (volle Ladung); das Mengenangebot zahlt jeden angefangenen
    Flug.
  - Fehlende Preise, Gebühren, Packvolumen oder Transportwege bleiben
    unbekannt und werden nie als 0 angesetzt.

### Marktbestand-Historie (Erfassung)

Grundlage ist der [Marktbestand-Plan](Documentation/MARKTBESTAND_PLAN.md).
Umgesetzt sind die Erfassung, der Hintergrundbetrieb, die Bestandsspalten im
Handel (siehe dort), der Item-Verlauf und die Ansicht **Marktbestand**.

- **Ansicht Marktbestand:** eigener Eintrag in der Seitenleiste zwischen
  Handel und Doktrin-Bedarf.
  - **Hub-Auswahl:** Main, Home, Coalition; nur Hubs mit eigenem Ort. Die
    Auswahl wird gespeichert.
  - **Tabelle:** alle Items des letzten Bestandspunkts samt im Zeitraum
    ausverkaufter Items (bekannter Bestand 0). Spalten:
    - Sell-Bestand, Sell-Orders, niedrigster Sell,
    - Buy-Nachfrage, Buy-Orders, höchster Buy,
    - Netto und Abgang (Teilverkäufe plus verschwundene Orders) für 1, 7 und
      30 Tage.
  - **Sortierung:** native Tabelle, alle Spalten sortierbar nach dem
    typisierten Wert. Unbekannte Werte und ungelöste Namen stehen aufsteigend
    am Ende. Die Sortierung bleibt erhalten, wenn neue Punkte eintreffen;
    Standard ist Sell-Bestand absteigend.
  - **Unbekannte und unvollständige Werte:** Ein Zeitraum ohne bekannte
    Änderung zeigt „—“. Fehlen Tage oder sind sie nur teilweise erfasst,
    stehen Netto und Abgang in Warnfarbe. Die Statuszeile nennt den letzten
    Punkt, die Zahl der Items und die erfassten Tage je Zeitraum.
  - **Suche** nach Itemnamen und **Marktgruppen-Filter** über die oberste
    Ebene des SDE-Marktgruppenbaums.
  - **Namen:** Itemnamen sind kopierbar. Ein Typ ohne SDE-Namen erscheint
    ausdrücklich als „Ungelöster Typ (ID …)“.
  - **Verlauf:** Das Verlaufssymbol öffnet den Item-Verlauf mit diesem Hub
    als Tabellen-Hub.
  - Die Werte werden nur geladen, solange die Ansicht oder der Handel
    angezeigt wird.

- **Item-Verlauf:** Das Verlaufssymbol neben einem Item öffnet den
  Bestandsverlauf, im Handel ebenso wie in allen anderen Bereichen (siehe
  Itemdarstellung). Es ist getrennt vom Kopier-Klick und im Handel vom
  Logbuch-Plus. Eine zentrale Stelle des Fensters öffnet den Verlauf als
  Sheet; ein Sheet wie der Logbuch-Editor öffnet ihn über sich.
  - **Graph über 30 Tage** für Main, Home und Coalition; ein Hub am Ort eines
    anderen erscheint einmal („Main Hub = Home Hub“).
  - **Umschaltbar („Alle Hubs“):** Sell-Bestand, Buy-Nachfrage, niedrigster Sell-Preis.
  - **Hub-Ansichten:** Zwei Schalterzeilen mit einer gemeinsamen Auswahl:
    „Alle Hubs“ (die drei Kennzahlen oben) und „Ein Hub“ mit je Hub einem
    Segment (Main Hub, Home Hub, Koalitions-Hub; zusammenfallende Hubs als
    ein Segment „Main Hub = Home Hub“). Aktiv ist genau ein Segment. Es zeigt nur diesen Hub mit drei
    Diagrammen untereinander: Sell-Bestand, Buy-Nachfrage, niedrigster
    Sell-Preis, jedes mit eigener Werteachse und gleicher 30-Tage-Zeitachse.
    Mouse-over markiert den Zeitpunkt in allen drei. Das gilt für jeden
    Bestandsverlauf, da es nur diese eine Ansicht gibt.
  - **Skala:** Die Y-Achse zeigt verkürzte Einheiten (Tsd., Mio., B für
    10⁹, T für 10¹²), keine wissenschaftliche Schreibweise.
    - Bei allen drei Kennzahlen zoomt sie auf den Bereich der gezeichneten
      Werte (8 % Rand, runde Grenzen) und beginnt nicht zwingend bei 0;
      negativ wird sie nur bei negativen Werten. Ein Hinweis unter dem
      Graphen sagt das.
    - Die Zeitachse bleibt fest bei 30 Tagen.
  - **Mouse-over:** Der Zeiger rastet am nächsten Punkt eines beliebigen Hubs
    ein, wenn er höchstens 36 pt entfernt ist; eine gestrichelte Linie
    markiert den Zeitpunkt.
    - Der Tooltip zeigt Zeitpunkt (UTC, bei Tageswerten „Tageswert“) und je
      Hub den Wert seines nächsten Punkts: Einzelpunkte höchstens 3 Stunden
      entfernt, Tageswerte am selben UTC-Tag. Weicht die Messzeit eines Hubs
      ab, steht sie daneben.
    - Ohne passenden Punkt steht „kein Punkt“, nie 0. Preise erscheinen
      ungerundet in ISK, Mengen als ganze Stück.
    - Die getroffenen Punkte werden vergrößert. Regeln in
      `MarketStockChartScale` und `MarketStockChartHover`.
  - **Punkte:** In den letzten 7 Tagen jeder gespeicherte Punkt, davor ein
    Tageswert je UTC-Tag zum Zeitpunkt seines letzten Punkts.
  - **Lücken:** Ein Tag ohne Punkt oder ein fehlender Preis unterbricht die
    Linie und wird nie als 0 gezeichnet.
  - **Tagestabelle** je Hub (Standard: im Handel der Zielhub der Route, im
    Marktbestand der gewählte Hub, sonst der Home Hub) über 30 Tage mit
    Datum (UTC), Sell-Bestand, Zugang, Teilverkauf, Verschwunden und Netto.
    - Alle Spalten sind sortierbar, unbekannte Werte stehen am Ende.
    - Netto ist positiv grün und negativ rot.
    - Nur teilweise erfasste Tage stehen in Warnfarbe; der Tooltip nennt
      den Grund.
  - Der Itemname ist kopierbar.

- **Bestandspunkte:** Nach jedem erfolgreichen Main-, Home- und
  Coalition-Scan schreibt die App aus dem vollständigen Orderbuch des exakten
  Hubs einen Bestandspunkt. Er enthält je Item:
  - Sell- und Buy-Stück,
  - Anzahl Orders,
  - besten Preis,
  - je Seite gegenüber dem vorigen Punkt Zugang, Teilverkauf (sicher
    gehandelt) und verschwundene Orders (verkauft, storniert oder abgelaufen).
- **Was keinen Punkt erzeugt:**
  - Ein unvollständiges Orderbuch erzeugt keinen Punkt.
  - Ein Punkt weniger als 30 Minuten nach dem letzten desselben Hubs wird
    verworfen.
- **Unbekannte Deltas:** Liegen zwei Punkte mehr als 72 Stunden auseinander
  oder fehlt ein voriger Punkt, bleibt das Delta unbekannt, nicht 0.
- **Speicherung:** eigene Datei `market/market-stock-history.sqlite` im
  Datenordner.
  - Einzelpunkte bleiben 7 Tage, Tageswerte nach UTC-Tag 90 Tage.
  - Aufgeräumt wird einmal je UTC-Tag.
  - Die Datei ist Teil der Sicherung.
- **Feste Termine:** Um 06:00 und 13:00 Ortszeit startet die App den
  normalen gemeinsamen Hub-Scan als automatische Arbeit.
  - **Termin entfällt:** wenn ein Hub-Scan höchstens 3 Stunden vorher
    erfolgreich war.
  - **Nachholen:** Verpasste Termine (App geschlossen, Mac im Ruhezustand)
    holt die App nach dem Start oder Aufwachen einmal nach, nur den
    jüngsten. Ein fehlgeschlagener Termin wird erst beim nächsten Termin,
    Neustart oder Aufwachen erneut versucht.
  - **Warten:** Während der Downtime (11:00–11:20 UTC) und bei einer laut
    EVE-Statusseite gestörten ESI oder Wartung wartet der Termin und prüft
    alle 5 Minuten erneut. Er wartet auch, solange ein anderer Scan oder eine
    Planner-Berechnung läuft.
  - **Pause:** Die Pause der Main-Hub-Aktualisierung im Menü von
    **Automatic data** gilt auch für die Termine.
  - Termine nutzen keine eigenen ESI-Anfragen. Während eines Scans hält die
    App App Nap an; der Ruhezustand des Macs bleibt erlaubt.
- **ESI-Cachezeit (gilt für jeden Hub-Scan):** Der Hub-Scan wirft die
  regionalen Orderbuch-Seiten nach dem Scan aus dem Zwischenspeicher. Ein
  neuer Hub-Scan startet deshalb erst, wenn das späteste `Expires` dieser
  Seiten abgelaufen ist, typisch 5 Minuten (Eigentümerauftrag 29.10.2026).
  - „Hub-Märkte aktualisieren“ (Handel, Lagerverkauf-Abgleich) und
    „Aktualisieren“ in den Hub-Chancen sind bis dahin gesperrt; der Tooltip
    nennt die Uhrzeit.
  - Automatik und Termine verschieben sich entsprechend.
  - Einzelabfragen des Planners je Item zählen nicht.
  - Die Ablaufzeit kennt die App nur für den laufenden Programmstart.
- **Status:** Die Karte **Automatic data** zeigt die Zeile **Marktbestand**:
  - letzter Stand und nächster Termin,
  - oder „Wartet auf ESI“, „Pausiert“ bzw. „Speichern fehlgeschlagen“.
  - Der Tooltip nennt den letzten Stand je Hub.
- **Hintergrundbetrieb:** Die Einstellungen stehen unter **Daten &
  Einstellungen → Allgemein → Hintergrundbetrieb**.
  - **Nach dem Schließen im Hintergrund weiterlaufen** (Standard an): Nach
    dem Schließen des Fensters läuft die App weiter, ohne Dock-Symbol, nur
    mit einem Menüleisten-Symbol. Termine und automatische Hub-Scans laufen
    weiter.
    - Ein geöffnetes oder im Dock abgelegtes Fenster bringt das Dock-Symbol
      zurück.
    - Ausgeschaltet beendet das Schließen des letzten Fensters die App.
  - **Menüleisten-Symbol:** Es erscheint nur, solange dieser Schalter an ist.
    Es enthält:
    - **Fenster öffnen**,
    - letzter Bestandspunkt und nächster Termin,
    - **Marktbestand jetzt abrufen**: derselbe gemeinsame Hub-Scan als
      automatische Arbeit, ohne Warten auf einen Termin. Der Knopf ist
      gesperrt, solange ein Scan läuft, die Orderbücher noch in der
      ESI-Cachezeit liegen oder kein neuer Bestandspunkt gespeichert würde,
      also unter 30 Minuten nach dem letzten Punkt jedes Hubs. Die Zeile
      „Abruf möglich ab …“ nennt die Uhrzeit,
    - **Beenden**.
  - **Beim Anmelden starten** (Standard aus): Die App wird über macOS als
    Anmeldeobjekt eingetragen. Die Einstellung zeigt den Status, auch
    „Freigabe in den Systemeinstellungen nötig“ mit Knopf zu den
    Anmeldeobjekten.
  - **Ablauf beim Login-Start:** Die App startet ohne sichtbares Fenster und
    ohne Dock-Symbol. Das Fenster existiert verborgen nur, bis der
    Startablauf (Konfiguration, Charakter-Sync, Freigabe der automatischen
    Scans) fertig ist, und wird dann geschlossen.
    - Ist „Weiterlaufen“ aus, bleibt es verborgen offen, weil das Schließen
      die App beenden würde.
    - Öffnet der Nutzer das Fenster vorher, bleibt es offen.
  - **Ohne Fenster:** Es gibt keine zusätzlichen Abrufe, nur Termine,
    6-Stunden-Scan und den Menüleisten-Knopf. Die Ansichten sind dann
    geschlossen.
- **Messung:** Jede Erfassung schreibt Dauer, Speicher-Footprint und
  Dateigröße in das Leistungsprotokoll (`PerformanceLog`, Ereignis
  `market-stock`), ohne Item- oder Ortsnamen.

### Handelslogbuch

Das **Handelslogbuch** unter **Handel** speichert Einkäufe in einer eigenen SQLite-Datei
`dataRoot/trade/trade-logbook.sqlite` (Migrationen über `user_version`). Die
SwiftData-Datenbank bleibt unberührt.
- Die App-Sicherung erfasst die Datei mit, weil sie den gesamten Datenordner
  einschließlich SQLite-Snapshots sichert.
- Eine Datei einer neueren App-Version wird nicht geöffnet und nicht
  verändert.
- **Schema 5** (03.12.2026) legt zusätzlich die Tabellen der
  Produktionsübersicht an (Abschnitt „Produktionsübersicht“; Schema im
  [Plan](Documentation/PRODUKTIONSUEBERSICHT_ESI_PLAN.md), Abschnitt D1).
  - Inhalt: Verwendung, Plan-VK, Logistik und Allianzgebühr je Job, die
    einem Job zugeordneten Verkäufe, die von der Automatik ausgeschlossenen
    Wallet-Buchungen und das Startdatum der Übersicht (Vorgabe 20.11.2026).
  - Einträge, Wallet-Daten und Vertragspositionen bleiben bei der Migration
    unverändert. Ältere App-Stände öffnen die Datei danach nicht mehr.
  - Ein Abgleich schreibt Logbuch und Produktionsverkäufe ganz oder gar
    nicht. Er scheitert ohne Änderung, wenn Logbuch, Produktionsübersicht und
    Verkaufsbelege zusammen mehr Units einer Wallet-Buchung nutzen würden,
    als sie hat.
- **Schema 6** (04.12.2026) markiert Vertragsverkäufe, deren Gebühr unbekannt
  ist. Bestehende Daten bleiben bei der Migration unverändert.
- **Schema 7** (04.12.2026) merkt sich in `production_job_settings.usage_origin`,
  ob eine Verwendung der Produktionsübersicht von Hand oder automatisch aus
  einer offenen Sell-Order stammt
  ([Plan](Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md), Abschnitt D).
  - Alle bisher gespeicherten Verwendungen bleiben Handwahl; sonst ändert die
    Migration nichts. Ältere App-Stände öffnen die Datei danach nicht mehr.
  - Eine Wahl von Hand macht eine Verwendung „aus Order“ zur Handwahl;
    „Vorschlag wiederherstellen“ löscht Verwendung und Herkunft.
  - Verwendungen aus Orders schreibt nur der Abgleich, in derselben
    Transaktion wie die Verkäufe und nur bei Zeilen ohne gespeicherte
    Verwendung (Abschnitt „Produktionsübersicht“, Verwendung).
- Jeder Abgleich (nach dem Charakter-Sync und beim Öffnen des Logbuchs)
  läuft als gemeinsames FIFO mit der Produktionsübersicht aus ESI-Jobs; Regeln
  im [Plan](Documentation/PRODUKTIONSUEBERSICHT_ESI_PLAN.md), Abschnitt C5.
  - Eine Produktionszeile nimmt erst Verkäufe, wenn ihre Verwendung von Hand
    oder automatisch aus einer offenen Sell-Order auf einen Verkauf gesetzt
    ist (Abschnitt „Produktionsübersicht“). Ohne solche Zeilen ordnet das
    Logbuch wie unten beschrieben zu.
  - Jeder Abgleich bekommt die zuletzt gespeicherten offenen Orders aller
    Charaktere (dieselben wie die Marktaufträge) und verteilt sie vor dem
    Verkaufsdurchlauf auf die ältesten offenen Zugänge desselben Items am
    Hub der Order, Logbuch-Einkäufe eingeschlossen
    ([Plan](Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md), Abschnitt C1/C2).
  - Eine Wallet-Buchung, die in der Produktionsübersicht gelöst oder als
    „Keine Produktion“ markiert ist, nimmt auch das Logbuch nicht
    automatisch; sie steht unter „Nicht zugeordnete Verkäufe“ und bleibt von
    Hand zuordenbar (Eigentümerentscheid 04.12.2026).
  - Ist die Jobhistorie nicht lesbar, übernimmt der Abgleich die Einkäufe,
    ordnet aber keine Verkäufe zu. Das Logbuch zeigt dann einen Hinweis, und
    „Nicht zugeordnete Verkäufe“ bleibt auf dem letzten Stand.

- **Eintrag:**
  - Gegenstand, Kaufzeitpunkt, Menge, Preis je Einheit (ohne Broker),
    Kaufart (Sofortkauf oder eigene Buy-Order) mit eingefrorener
    Broker-Gebühr, Kauf- und Ziel-Hub.
  - Geplanter VK, Transport für die gesamte Menge, eingefrorene Umsatzsteuer
    und Sell-Broker, Status und Notizen.
  - Leere Felder bleiben unbekannt, nie 0.
- **Verwendung:** Das Feld **Verwendung** (früher „Verkaufen in“) bietet
  „Verkauf in“ Main, Home oder Koalitions-Hub sowie **Produktion** und
  **Verbrauch** an. Die Verwendung gilt immer für den ganzen Eintrag, nicht für
  Teilmengen.
  - Produktion und Verbrauch schließen den Eintrag: keine offene Menge, keine
    Anrechnung in der Spalte „Offen (Logbuch)“ im Handel und keine Zuordnung
    von Wallet-Verkäufen. Verkaufsplan-Felder und Status sind dann ausgeblendet;
    schon erfasste Verkäufe bleiben sichtbar.
  - Zurück auf einen Hub gesetzt, wird der Eintrag wieder „gekauft“; der
    zuvor gespeicherte Ziel-Hub bleibt bei Produktion/Verbrauch unverändert.
  - Die Spalte Ziel zeigt bei Produktion/Verbrauch diese Angabe statt eines
    Orts und sortiert nach Main, Home, Coalition, Produktion, Verbrauch.
  - Produktion entspricht dem früheren Status „Fertigung, ignoriert“
    (gespeicherter Wert `manufacturingIgnored` unverändert, keine Migration).
  - **Sammelzuordnung:** Ein Kästchen vorn in jeder Zeile wählt Einträge aus;
    Umschalt-Klick wählt den sichtbaren Bereich ab dem zuletzt angeklickten
    Eintrag, das Kästchen im Tabellenkopf alle sichtbaren Einträge (gemischt,
    wenn nur ein Teil gewählt ist). Ausgewählte Zeilen sind hinterlegt.
    - Die Leiste über der Tabelle setzt für alle ausgewählten Einträge auf
      einmal **Produktion**, **Verbrauch** oder über **Verkauf in …** einen
      Hub. Es gelten dieselben Regeln wie im Editor; ein neuer Ziel-Hub
      übernimmt den aktuellen Ortsnamen, vollständig verkaufte Einträge
      bleiben „verkauft“.
    - Gespeichert wird in einer einzigen Transaktion: Schlägt sie fehl, bleibt
      kein Eintrag verändert und die Auswahl erhalten. Danach zeigt die
      Leiste die Zahl der geänderten Einträge und hebt die Auswahl auf.
    - Geändert werden nur Einträge, die der Filter gerade zeigt; ein
      Filterwechsel hebt die Auswahl auf.
- **Status:** gekauft, im Transport, gelistet, verkauft, Produktion,
  Verbrauch, ausgeschlossen. Nur die ersten drei zählen als offen.
- **Verkäufe:** Datum, Menge, Preis und Art (eigene Sell-Order oder
  Direktverkauf). Sind alle Einheiten verkauft, wechselt ein offener Eintrag
  beim Speichern auf „verkauft“.
- **Berechnung:**
  - Kosten je Einheit = Preis × (1 + Broker bei Buy-Order) + Transport ÷
    Menge.
  - Realisierter Gewinn = Σ verkaufte Menge × Preis × (1 − Steuer −
    Broker bei Sell-Order) − verkaufte Menge × Kosten je Einheit.
  - Fehlt ein Satz, bleibt das Ergebnis unbekannt.
- **Erinnerung (nur in der App):** Je Eintrag stehen der geplante VK und der
  aktuelle beste Sell-Preis am Ziel-Hub nebeneinander. Er kommt aus der
  Marktübersicht der laufenden Sitzung. Offene Einträge mit erreichtem
  Zielpreis werden grün hervorgehoben, sonst zeigt die Zeile die Abweichung
  in Prozent. Es gibt keine Systembenachrichtigung.
- **Tabelle:** Filter für offene Einträge, alle Einträge oder einen Status.
  Alle Spalten sind typisiert sortierbar; unbekannte Werte stehen aufsteigend
  hinten, Status nach Lebenszyklus, Ziel nach Verwendung. Bearbeiten und
  Löschen sitzen vorn in jeder Zeile; Löschen nur nach Bestätigung.
- **Manueller Eintrag:** **Neuer Eintrag** mit Gegenstandssuche über den
  SDE-Katalog (mindestens 3 Zeichen).
- **Wallet-Daten:**
  - Nach jeder Charakter-Synchronisierung speichert die App die persönlichen
    Wallet-Transaktionen und das Wallet-Journal dieses Charakters in der
    Logbuch-Datei. Die Synchronisierung läuft beim Start für alle Charaktere,
    sonst über das Dashboard oder die Charaktereinstellungen.
  - Schlüssel sind Charakter und ESI-ID. Wiederholte Abgleiche fügen nichts
    doppelt hinzu, und ältere Daten bleiben über das 30-Tage-Fenster von ESI
    hinaus erhalten.
  - Ungültige Transaktionen (Menge ≤ 0, ungültiger Preis) werden nicht
    gespeichert.
  - Ort, Journal-Referenz und „persönlich“ sind neue, optionale Felder. Ältere
    gespeicherte Synchronisierungen ohne diese Angaben bleiben lesbar, die
    Felder sind dann unbekannt.
  - Corporation-Wallets werden bewusst nicht einbezogen
    (Eigentümerentscheid 22.10.2026).
  - Der Abschnitt **Wallet-Daten** im Handelslogbuch zeigt je Charakter:
    - den Zustand des letzten Abgleichs, etwa „Wallet-Berechtigung fehlt“ oder
      veraltet,
    - den letzten Abgleich, der Daten geliefert hat,
    - die Zahl der gespeicherten Transaktionen und Journal-Einträge.
  - Ein Fehlschlag überschreibt den letzten erfolgreichen Stand nicht.
  - **Wallets abgleichen** synchronisiert alle autorisierten Charaktere über
    die bestehende Charakter-Synchronisierung.
  - Gespeichert werden auch die offenen Orders und die Orderhistorie des
    Charakters (mit Ausgabedatum und Laufzeit), für die Erkennung der
    Orderart.
- **Automatischer Abgleich** (Handel-Plan P7). Er läuft nach jeder
  Sammel-Synchronisierung der Charaktere (Start, Dashboard, „Wallets
  abgleichen“) und beim Öffnen des Handelslogbuchs. Die Zuordnung selbst
  rechnet abseits des Hauptthreads; die Oberfläche bleibt dabei bedienbar.
  - **Käufe:**
    - Kauftransaktionen ab dem Datum **Käufe übernehmen ab** werden zu je
      einem eigenen Eintrag, wenn sie in einem der drei Hubs liegen. Das
      Startdatum ist beim ersten Abgleich der Beginn des aktuellen UTC-Tags.
    - Gespeichert wird je Charakter und Transaktions-ID; ein erneuter Abgleich
      legt nichts doppelt an.
    - Ziel-Hub: Main → Home, Home → Coalition und Coalition → Home, jeweils
      wenn der andere Hub ein eigener Ort ist; sonst bleibt der Kauf-Hub das
      Ziel.
    - Käufe von Materialien aktiver Planner-Pläne erhalten die Verwendung
      „Produktion“.
    - Der Transport wird für die Menge mit der aktuellen Transportbasis
      geschätzt und als geschätzt markiert. Bleibt das Ziel der Kauf-Hub, ist
      er 0.
    - Kann der SDE-Katalog einen Gegenstand nicht benennen, wird der Kauf
      nicht übernommen und gezählt, statt einen Namen zu erfinden.
  - **Orderart:** Eine eigene Order wird erkannt, wenn ein Order desselben
    Charakters, Gegenstands, Orts und derselben Seite zum Zeitpunkt aktiv war.
    - Treffer: Kauf per Buy-Order mit berechnetem Broker, Verkauf per
      Sell-Order.
    - Bekannte Orders ohne Treffer: Sofortkauf bzw. Direktverkauf.
    - Ohne Orderdaten: Sofortkauf bzw. eigene Sell-Order, markiert als
      angenommen.
  - **Verkäufe:** Verkaufstransaktionen werden nach FIFO je Gegenstand und
    Ziel-Hub den ältesten offenen Zugängen zugeordnet: Einkäufen des Logbuchs
    und ausgelieferten Zeilen der Produktionsübersicht mit „Verkauf in“ diesem
    Hub. Der ältere Zugang geht vor, bei gleichem Datum das Logbuch. Sind alle
    Einheiten verkauft, wechselt der Eintrag auf „verkauft“.
  - **Steuer und Broker:** Die Umsatzsteuer gilt als belegt, aus dem Journal
    (`transaction_tax` zur Transaktion, anteilig je Menge). Die Broker-Gebühr
    bleibt berechnet.
    - Verknüpfung: ESI liefert die Steuerbuchung ohne Transaktion (Kontext
      leer). Sie gehört zur `market_transaction`-Buchung desselben Charakters,
      die die Transaktion nennt und höchstens 2 s vor ihr liegt, noch ohne
      Steuer, die älteste zuerst. Die Steuer muss über 0 und unter dem
      Verkaufsbetrag liegen. Nennt eine Steuerbuchung ihre Transaktion, gilt
      sie direkt. Ohne passende Buchung bleibt die Steuer unbekannt.
    - Gespeicherte Zuordnungen von Logbuch und Produktionsübersicht ohne
      Steuer erhalten beim nächsten Abgleich ihren Anteil der Journalsteuer.
      Ein gespeicherter Wert wird nie überschrieben (Eigentümerentscheid
      07.12.2026).
  - **Nicht zugeordnet:** Verkäufe erfasster Gegenstände ohne passenden
    offenen Einkauf, auch an Orten außerhalb der Hubs, erscheinen im Abschnitt
    „Nicht zugeordnete Verkäufe“ und lassen sich per **Zuordnen** einem
    offenen Einkauf zuweisen.
- **Ist neben Plan:** Die Tabelle zeigt Ø Ist-VK neben dem geplanten VK. Ein
  Ist-Preis unter Plan wird gelb hervorgehoben, ein Tooltip zeigt die
  Abweichung. Plan-Gewinn steht neben dem realisierten Gewinn.
- **Verkaufsliste** (Eigentümerentscheid 07.12.2026): Ein Umschalter über der
  Tabelle wechselt zwischen **Einkäufe** und **Verkäufe**; die Wahl bleibt
  gespeichert, ein Wechsel hebt die Auswahl der Sammelzuordnung auf. Die
  Liste ist nur eine Ansicht und ändert keine Zuordnung.
  - Inhalt: jede gespeicherte Verkaufstransaktion der Wallet (Quelle
    „Markt“), jede positive `contract_price`-Buchung des Journals, also ein
    angenommener eigener Vertrag (Quelle „Vertrag“), und die im Editor von
    Hand erfassten Verkäufe ohne Wallet-Buchung (Quelle „Von Hand erfasst“).
    ISK-Überweisungen (`player_donation`) und Käufe stehen nicht darin.
  - Zeitraum: Verkäufe ab dem Datum **Käufe übernehmen ab**; ältere bleiben
    gespeichert, aber ausgeblendet.
  - Spalten: Verkauft am, Charakter, Gegenstand, Quelle, Menge, Preis/Einheit,
    Brutto, Ort, Verkaufsart, Umsatzsteuer, Maklergebühr, Netto, Kosten,
    Reingewinn, Reingewinn/Einheit und Zuordnung. Über der Tabelle stehen
    Anzahl und Bruttosumme sowie die Summen von Umsatzsteuer, Maklergebühr,
    Netto und Reingewinn. Fehlt der Reingewinn ganz oder teilweise, nennt
    eine Zeile darunter die Zahl dieser Verkäufe; die Summe enthält nur die
    bekannten Teile.
  - Ein Vertrag mit genau einem Item zeigt Item, Menge und Preis je Einheit;
    mit mehreren Items oder angeforderten Items „Mehrere Gegenstände“, ohne
    gespeicherte Positionen „Vertragsinhalt unbekannt“. Menge und Preis
    bleiben dann leer, nie 0.
  - Ort: Hub des Verkaufsorts, sonst „Außerhalb der Hubs“; bei Verträgen
    und von Hand erfassten Verkäufen unbekannt („—“).
  - Verkaufsart: eigene Sell-Order oder Direktverkauf, erkannt oder
    angenommen wie im Abgleich (Abschnitt „Automatischer Abgleich“,
    Orderart); bei Verträgen leer.
  - **Reingewinn** (Eigentümerentscheid 07.12.2026): Die Einheiten eines
    Verkaufs teilen sich auf ihre Ziele auf. Jeder Anteil rechnet Gebühren so,
    wie sein Ziel sie gebucht hat, und zieht die Kosten des Ziels ab:
    - Logbuch: gezahlte Steuer, sonst der eingefrorene Steuersatz;
      Maklergebühr aus dem eingefrorenen Satz des Eintrags (0 bei
      Direktverkauf); Kosten je Einheit = Einkauf mit Broker beim Kauf plus
      Transport.
    - Produktion: gezahlte Steuer, sonst der Satz der Zeile; bei der
      Zuordnung eingefrorene Maklergebühr bzw. Vertragsgebühr-Anteil; volle
      Produktionskosten je Einheit der Zeile in der Produktionsübersicht.
      Sind sie noch nicht geladen, lädt die Ansicht sie einmal über dieselbe
      Aktualisierung wie die Marktaufträge (gespeicherte Jobs und Bewertungen,
      Bewertungskette, Zeilen); bis dahin gelten diese Kosten als unbekannt.
    - Planer-Archiv: Anteil der gezahlten Steuer bzw. Vertragsgebühr,
      Maklergebühr aus dem aktuellen Satz des Verkaufs-Hubs bei eigener
      Sell-Order; Kosten aus den eingefrorenen Produktionskosten der
      Archivzeile (Material, Installation, Blaupause, Logistik je Einheit).
    - Nicht zugeordnete Einheiten: Steuer und Maklergebühr wie beim Archiv,
      keine Kosten.
    - Netto = Brutto − Umsatzsteuer − Maklergebühr, Reingewinn = Netto −
      Kosten, Reingewinn/Einheit = Reingewinn ÷ Einheiten mit bekannten
      Kosten. Ein negativer Reingewinn ist rot, ein positiver grün.
    - Teilwert: Deckt ein Wert nur einen Teil der Einheiten ab, steht er in
      Warnfarbe mit „teilw.“; der Tooltip nennt „für n von m Einheiten“ und
      beim Reingewinn den Rest (nicht zugeordnet, Kosten unbekannt, Netto
      unbekannt). Ohne einen bekannten Anteil bleibt die Zelle leer bzw.
      nennt den Grund („Nicht zugeordnet“, „Kosten unbekannt“, „Netto
      unbekannt“, „Menge unbekannt“), nie 0.
  - Umsatzsteuer: beim Marktverkauf die laut Journal gezahlte Umsatzsteuer;
    aus einem Steuersatz berechnete Anteile stehen in Sekundärfarbe mit dem
    Satz im Tooltip. Beim Vertrag Maklergebühr plus Vertragssteuer aus dem
    Journal; eine kombinierte Kaution mit Steuer zeigt „Gebühr unbekannt“.
    Maklergebühr beim Vertrag „—“ (in der Vertragsgebühr enthalten). Ein
    Vertrag ohne bekannte Menge hat ein Netto, aber keine Kosten und keinen
    Reingewinn.
  - **Je Item** (Eigentümerentscheid 07.12.2026): eine eigene Tafel über der
    Liste fasst dieselben Verkäufe je Item zusammen: Verkäufe, Menge, Brutto,
    Umsatzsteuer, Maklergebühr, Netto, Kosten, Reingewinn und
    Reingewinn/Einheit, mit denselben Teilwert-Regeln. Verträge mit mehreren
    oder unbekannten Gegenständen bilden die Sammelzeile „Ohne einzelnes
    Item“ (Brutto, Gebühr, Netto; ohne Menge, Kosten und Reingewinn). Alle
    Spalten sind typisiert sortierbar (Standard: Reingewinn absteigend);
    unbekannte Werte stehen aufsteigend hinten, letzter Vergleich ist die
    Type-ID, die Sammelzeile steht immer am Ende.
  - Zuordnung: Logbuch (Wallet-Verkäufe an Einkäufen, von Hand erfasste
    Verkäufe), Produktion (gespeicherte Zuordnungen der Produktionsübersicht),
    Planer-Archiv (Verkaufsbelege), „Mehrfach zugeordnet“, „Teilweise · n
    offen“ oder „Nicht zugeordnet“. Der Tooltip zeigt die Einheiten je Ziel.
    Ein Vertrag ohne bekannte Stückzahl gilt als zugeordnet, sobald eine
    Zuordnung auf ihn verweist.
  - Sortierung: alle Spalten typisiert, Geldspalten nach ihrem Betrag;
    Quelle nach Markt, Vertrag, von Hand,
    Ort nach Main, Home, Coalition, außerhalb, Verkaufsart nach Sell-Order,
    Direktverkauf, Zuordnung in der Reihenfolge oben. Unbekannte Werte stehen
    aufsteigend hinten; letzter Vergleich ist die Kennung des Verkaufs.
  - Charakter-, Item- und Hub-Namen sind kopierbar, Items mit Verlaufslink
    und Hammer. Ein nicht aufgelöster Name bleibt als solcher sichtbar.
  - Die Wallet-Verkäufe liest derselbe Abgleich, der beim Öffnen des Logbuchs
    und nach dem Charakter-Sync läuft. Während des ersten Abgleichs zeigt die
    Liste einen Ladehinweis; ist noch keiner gelungen, einen Hinweis auf den
    nächsten. Ein späterer Fehlschlag lässt den zuletzt gelesenen Stand
    stehen.
- **Hinweis-Symbole:** aus der Wallet übernommen, Orderart angenommen,
  Transport geschätzt, Steuer belegt. Eigene Änderungen an Kaufart oder
  Transport im Editor setzen die Herkunft auf manuell.

### Doktrin-Bedarf

Der **Doktrin-Bedarf** steht in der Seitenleiste direkt unter dem
Marktbestand. Er zeigt, welche Items und Schiffe die Allianz-Doktrinen am
Home Hub brauchen (Soll aus Allumis), was gelistet ist (Ist), was noch fehlt,
wie schnell es sich verkauft, wie lange der Bestand reicht und ob Bauen oder
Import vom Main Hub günstiger ist. Verbindliche
Regeln und Eigentümerentscheide: [Doktrin-Bedarf-Plan](Documentation/DOKTRIN_BEDARF_PLAN.md).

- **Allianz-Wiki:** Quelle sind die Doktrin- und Schiffsseiten im
  Mitgliederbereich des Brave-Wikis.
  - **Im Wiki anmelden …** öffnet die Login-Seite des Wikis in einem
    Web-Fenster der App (Brave Core, EVE SSO). Die App sieht kein Passwort; die
    Sitzung liegt in einem eigenen Web-Speicher und gilt bis zum Beenden der
    App, weil Wiki und Brave Core nur Sitzungs-Cookies setzen. Nach einem
    Neustart meldest du dich erneut an; merkt sich EVE SSO dein Konto, reicht
    ein Klick. Das Fenster zeigt jederzeit den aktuellen HTTPS-Ursprung an;
    eingebettet bleiben nur das Brave-Collective-Wiki, Brave Core und EVE SSO
    am Standard-TLS-Port. Andere HTTPS-Ziele öffnen im Systembrowser,
    unverschlüsselte Adressen, fremde Schemas und abweichende Ports lädt das
    Login-Fenster nicht. **Abmelden** löscht den Speicher nach Rückfrage; die
    Doktrinen bleiben.
  - **Aus Wiki aktualisieren** liest mit dieser Sitzung alle Doktrin- und
    Schiffsseiten (rund 150 Seiten, mit kurzen Pausen) und speichert das
    Ergebnis. Es gibt keinen automatischen Abruf. Ein Fortschritt zählt die
    Seiten; **Abbrechen** beendet den Lauf ohne Änderung. Verlässt du die
    Seite, läuft der Import weiter und die Seite zeigt beim Zurückkehren
    Fortschritt oder Ergebnis. Liefert das Wiki die Seiten nicht, bittet die
    Seite um eine neue Anmeldung. Die Cookies gehen nur an den Wiki-Host; einer
    Weiterleitung auf einen anderen Host folgt der Import nicht.
  - Ein Fit ist ein EFT-Block (`[Rumpf, Fitname]`) in einem Code-Block.
    Auskommentierte Abschnitte und Refit-Listen ohne Kopf zählen nicht.
    Item-Namen werden über den SDE-Katalog aufgelöst.
  - Eine Doktrin umfasst ihre eigenen Fits und alle verlinkten Schiffsseiten,
    auch optionale Schiffe („Other ships you can use“). Ein Link auf einen
    Abschnitt nimmt dessen Fits; gibt es den Abschnitt nicht mehr, zählen alle
    Fits der Seite.
  - **Hinweise zum Import** nennen tote Abschnitte, fehlende Seiten, Doktrinen
    ohne Fit, unbekannte oder mehrdeutige Item-Namen und nicht lesbare Seiten.
- **Allumis:** zweite Quelle ist „Brave Doctrine Market Management“ von
  Allumis (`api.allumis.co.uk`) mit dem Soll des Supply Officers je Fit für den
  Staging-Markt, den Verkäufen über 7 Tage und den Verlusten über 10 Tage.
  - **Bei Allumis anmelden …** öffnet den EVE-SSO-Login von Allumis in einem
    Web-Fenster der App. Die App sieht kein Passwort; die Sitzung liegt in
    einem eigenen Web-Speicher, getrennt vom Wiki. Allumis beendet sie nach
    12 Stunden, auch über einen Neustart der App hinweg. Leitet Allumis auf
    eine unverschlüsselte Adresse eines seiner beiden bekannten Hosts um, lädt
    das Fenster nach erneuter Richtlinienprüfung ihre `https`-Form. Das Fenster
    zeigt den aktuellen HTTPS-Ursprung; eingebettet bleiben nur die beiden
    Allumis-Hosts und EVE SSO am Standard-TLS-Port. Andere HTTPS-Ziele öffnen
    im Systembrowser, andere Schemas oder Ports werden abgewiesen. Der Chip
    zeigt „Allumis-Sitzung aktiv“ erst nach einer bestätigten Anmeldung oder
    einem erfolgreichen Import in diesem App-Lauf, sonst „Allumis-Sitzung
    gespeichert, nicht geprüft“ oder „Nicht bei Allumis angemeldet“, weil
    Allumis auch ohne Anmeldung ein Cookie setzt.
    **Abmelden** löscht nach Rückfrage nur den Allumis-Speicher; die
    Allumis-Daten bleiben.
  - **Aus Allumis aktualisieren** liest die Doktrintabelle mit einer Anfrage
    und speichert das Ergebnis; es gibt keinen automatischen Abruf. Ohne
    gültige Sitzung bittet die Seite um eine neue Anmeldung. Die Cookies gehen
    nur an `api.allumis.co.uk`; einer Weiterleitung auf einen anderen Host
    folgt der Import nicht.
  - Jedes Allumis-Fit wird höchstens einem Wiki-Fit zugeordnet: zuerst gleicher
    Inhalt (Rumpf, Items und Mengen) und gleicher Name, dann gleicher Inhalt,
    dann gleicher Rumpf und Name (Name ohne Kürzel wie „[DOC]“, ohne
    Groß-/Kleinschreibung). Refit-Items zählen nicht. Allumis-Fits ohne
    Wiki-Gegenstück bilden die Gruppe **Nur bei Allumis**, die wie eine
    Doktrin zählt.
  - **Allumis-Hinweise** nennen unbekannte oder mehrdeutige Item-Namen, nicht
    lesbare Einträge und Fits, die nur über Rumpf und Name zugeordnet sind,
    weil sich die Items unterscheiden.
- **Soll:** kommt allein aus Allumis, es gibt kein eigenes Soll mehr. Jedes
  Allumis-Fit trägt sein Soll (Anzahl kompletter Fits) × Menge im Fit zum
  Soll jedes seiner Items bei, Rumpf einmal je Fit, Refits nicht. Ein Item in
  mehreren Fits bekommt die Summe; ein Fit, das mehrere Doktrinen nutzen,
  zählt einmal. Bei einem zugeordneten Wiki-Fit zählt der Inhalt des
  Allumis-Fits. Fits, die Allumis nicht kennt, tragen nichts bei. Ohne
  Allumis-Import gibt es kein Soll und keine Fehlmenge; die Seite weist darauf
  hin.
- **Doktrinen und Sollbestand:** Tabelle mit Doktrin (Link auf die Wiki-Seite,
  bei „Nur bei Allumis“ auf die Fit-Liste von Allumis), Anzahl Fits und nach
  einem Allumis-Import **Soll je Fit**: die Allumis-Sollwerte der Fits
  (häufigster zuerst) und „x von y Fits“, ein Warnsymbol, wenn Fits nur über
  Rumpf und Name zugeordnet sind, „nicht bei Allumis“ ohne Treffer. Alle
  Spalten sortierbar (Soll je Fit nach dem häufigsten Wert, bei Gleichstand
  dem größeren). Die Liste steht in so vielen Spalten nebeneinander, wie die
  Breite erlaubt (höchstens vier, jede mindestens so breit wie Name, Fits und
  Soll je Fit); sie füllt jede Spalte von oben nach unten, dann die nächste,
  und jede Spalte hat den sortierbaren Kopf.
- **Statistik:** zwei Top-10-Listen über alle Items der Tabelle, unabhängig
  von deren Filtern; nebeneinander, wenn die Breite für beide reicht, sonst
  untereinander. Beide sind nach jeder Spalte sortierbar, beim Öffnen nach
  Platz; bei Gleichstand bleibt die Rangfolge.
  - **Am häufigsten verwendet:** die Items in den meisten Fits (Wiki und „Nur
    bei Allumis“); bei Gleichstand das größere Soll zuerst (unbekanntes Soll
    danach), dann die Typ-ID. Spalten Platz, Gegenstand (mit Kopier-Klick,
    Verlaufssymbol und Hammer), Fits, Doktrinen (Anzahl; Tooltip mit den
    Doktrinen und ihrem Anteil am Soll), Soll, Ist (gelistet am Home Hub) und
    Differenz = Ist − Soll mit Vorzeichen: unter 0 rot (zu wenig), ab 0 grün
    (genug); ohne Soll „–“, bei unbekanntem Soll oder Ist „—“. Der erste
    Klick auf „Differenz“ stellt die größte Lücke nach oben.
  - **Größte Gewinnmöglichkeiten:** Gewinn/Stück × Fehlmenge, also was das
    Auffüllen des Solls mit einer eigenen Sell-Order am Home Hub einbringt,
    ohne Preisrückgang durch die Menge. Gerankt werden nur Items mit
    Fehlmenge und positivem Gewinn. Spalten Platz, Gegenstand, Gewinn gesamt,
    Gewinn/Stück, Fehlmenge und Weg (Bauen oder Import; Tooltip mit der
    Kostenaufschlüsselung). Darunter die Zahl der nicht gerankten Items ohne
    bekannten Gewinn oder bekannte Fehlmenge bzw. ohne Fehlmenge oder
    positiven Gewinn. Ohne Allumis-Import steht dort ein Hinweis.
- **Home Hub und Grundlage:** Chips für Home und Main Hub sowie die Gebühren
  des Home Hubs, **Hub-Märkte aktualisieren** (gemeinsamer Hub-Scan), Hinweise
  auf fehlende Hubs, Scans, Markt- und Bestandsdaten, Region und Transport mit
  Sprung in die Markt- bzw. Logistik-Einstellungen, Ladefortschritt der
  Regionshistorie und die Rechenannahmen.
- **Tabelle „Doktrin-Items am Home Hub“:** alle aufgelösten Items des
  Wiki-Imports, der zugeordneten Allumis-Fits und der Gruppe „Nur bei
  Allumis“, filterbar nach Alle, Rümpfe,
  Module & Sonstiges, Munition & Ladungen und Drohnen (SDE-Kategorie) und über
  die Auswahl **Doktrin** nach einer einzelnen Doktrin (zum Einkaufen für
  sie; die Zahlen bleiben die über alle Doktrinen). Die Zählerzeile nennt
  Items, ausverkaufte Items, Items mit Fehlmenge und die Zahl der Allumis-Fits
  mit Soll. Spalten:
  - **Gegenstand** mit Bild, Kopier-Klick, Verlaufssymbol und Hammer,
  - **Doktrinen**: die Doktrinen, deren Fits das Item nutzen; die mit Soll
    für dieses Item zuerst in Textfarbe, die übrigen grau oder als „+n“; der
    Tooltip nennt alle, die mit Soll mit ihrem Anteil (ein Fit mehrerer
    Doktrinen zählt dort bei jeder),
  - **Fits** (Fits des Wikis und der Gruppe „Nur bei Allumis“, die das Item
    im Wiki- oder im Allumis-Inhalt enthalten), **Soll** (siehe oben; „–“ ohne
    Allumis-Soll, „—“ ohne Allumis-Import), **Ist** (Sell-Stück aller
    Verkäufer am Home Hub beim letzten Bestandspunkt), **Fehlmenge** (Soll −
    Ist, mindestens 0, rot ab 1: was noch gebaut oder importiert werden muss),
  - **Verkauft/Tag Region** (Ø 30 Tage ESI-Markthistorie der Region des Home
    Hubs), **Verkauft/Tag Hub** (Teilverkäufe der Bestandshistorie,
    Untergrenze, unvollständig in Warnfarbe) und **Verkauft/Tag Allumis**
    (Ø 7 Tage am Staging-Markt laut Allumis),
  - **Verluste 10 Tage** (laut Allumis zerstörte plus gedroppte Stück aus
    Killmails; Tooltip mit beiden Teilen),
  - **Reichweite** (Ist ÷ Region/Tag, „ausverkauft“ rot, „keine
    Verkäufe“),
  - **Bau/Stück** (Rechnung der Home-Hub-Chancen für die Fehlmenge, mindestens
    ein Lauf, mit deren Schaltern und ME/TE-Standards; Tooltip mit
    Aufschlüsselung) oder „nicht baubar“,
  - **Import/Stück** (niedrigster Sell am Main Hub plus Transport Main → Home
    je Stück; Tooltip mit beiden Teilen), **Home Sell**, **Home ÷ Main**
    (bester Sell am Home Hub in Prozent des niedrigsten Sells am Main Hub, aus
    den eigenen Marktdaten; Tooltip mit beiden Preisen),
  - **Empfehlung** Bauen (Hammer) oder Import (Kiste) mit Ersparnis je Stück,
  - **Gewinn/Stück** (eigene Sell-Order einen Preisschritt unter dem besten
    Sell am Home Hub nach Steuer und Makler minus Kosten des empfohlenen Wegs).
- **Scrollen:** Die Zeilen haben einen eigenen Scrollbereich in Höhe des
  Fensters (abzüglich Titel, Filter und Kopfzeile), die Kopfzeile bleibt
  stehen; waagerecht scrollt die Tabelle als Ganzes. Aufgebaut werden nur die
  sichtbaren Zeilen.
- **Sortierung:** alle Spalten nach dem typisierten Wert, Doktrinen nach ihrer
  Anzahl; beim Öffnen Fehlmenge absteigend (größte zuerst). Unbekannte
  Werte stehen aufsteigend hinten und absteigend vorn, „keine Verkäufe“ zählt
  als unbegrenzte Reichweite, danach entscheidet die Typ-ID.
- **Fehlende Daten:** bleiben „—“; ein Info-Symbol nennt den Grund (kein Scan,
  nicht im Scan, unbekannter Kostenanteil, fehlender Preis, Gebühr,
  Packvolumen oder Transport). Eine Empfehlung gibt es nur mit beiden Kosten,
  außer ein Weg ist unmöglich (nicht baubar bzw. kein Sell am Main Hub).
  Orderänderungs- und Relist-Gebühren sind nicht enthalten.
- Bestandshistorie und Regionshistorie werden nur geladen, solange die Seite
  angezeigt wird; die Regionshistorie wie im Handel einmal je UTC-Tag.

### Lagerverkauf-Abgleich

Der **Lagerverkauf-Abgleich** steht in der Seitenleiste direkt unter dem Doktrin-Bedarf. Er beantwortet, zu welchem Preis vorrätige oder schon
produzierte Items am gewählten Hub mindestens verkauft werden müssen, damit
der Verkauf Gewinn gegenüber einer Neuproduktion bringt. Verbindliche Regeln
und Eigentümerentscheide: [Lagerverkauf-Plan](Documentation/LAGERVERKAUF_PLAN.md).

- **Hub:** Main, Home oder Coalition, oben in der Ansicht wählbar; die Wahl wird
  gespeichert. Chips nennen den Ort sowie Verkaufssteuer und Maklergebühr aus
  den Markteinstellungen des Hubs. **Hub-Märkte aktualisieren** startet den
  gemeinsamen Hub-Scan. Ein Hub am selben Ort wie Main bzw. Home nutzt dessen
  Scan und Marktdaten.
- **Einfügen:** Items im EVE-Inventar oder in der Asset-Liste markieren,
  kopieren und einfügen. Über dem Eingabefeld steht der Hinweis zum Format
  (Item ⇥ Typ ⇥ Anzahl) mit Beispielzeile. Bei Tab-getrennten Zeilen ist die
  erste Spalte der Name und die erste rein numerische Spalte danach die
  Anzahl; Spalten mit Buchstaben oder Einheiten (Gruppe/Typ, Kategorie,
  `m3`, `ISK`, …) werden ignoriert, sodass im Client zusätzlich eingeblendete
  Spalten nicht stören. Ohne numerische Spalte zählt das Item einmal; eine
  numerische Spalte mit 0 oder zu großer Menge ist eine ungültige Menge.
  Rein numerische Zusatzspalten (etwa Meta-Stufe) sollten im Client hinter
  der Anzahl stehen, sonst gilt bei leerer Anzahl deren Wert. Ohne Tab
  werden `Name x Menge` und `Name Menge` erkannt; Mengen mit englischen oder
  deutschen Tausendertrennern. **Liste ersetzen** oder **Zur Liste hinzufügen**; gleiche
  Items werden summiert. Englische und deutsche Clientnamen werden über den
  SDE-Katalog aufgelöst; deutsche Namen erst nach einem Neuimport mit
  Katalogadapter 7. Nicht erkannte Zeilen (unbekannt, mehrdeutig, deutsche
  Namen nicht verfügbar, ungültige Menge) stehen mit Grund in einem eigenen
  Abschnitt und lassen sich entfernen. Angezeigt werden nur die Fehler der
  aktuellen Eingabe: Sobald neuer Text in die Eingabebox kommt, verschwinden
  die nicht erkannten Zeilen und Hinweise der vorherigen Eingabe; jede
  Übernahme ersetzt sie durch die Fehler der neuen Eingabe. Erkannte Items
  bleiben dabei unverändert.
- **Speicherung:** Die Liste samt ME/TE-Wahl liegt als JSON im
  Einstellungsschlüssel `stock-sale.items.v1`; keine Schemaänderung. **Liste
  leeren** fragt vorher nach.
- **Neuproduktion:** Hub-Chancen-Rechnung des Hubs, umgerechnet auf die
  eingefügte Menge (ganze Läufe) und auf ME/TE. Es gelten die Hub-Chancen-Regeln
  (Zwischenprodukte selbst bauen, Blaupausenkosten aus eigenem Besitz oder
  günstigster Beschaffung, ME/TE aus der Blaupausenquelle bzw. Planer-Vorgabe);
  ME/TE sind je Zeile änderbar. Alle Materialien werden an den Einkaufsorten
  des Planers neu beschafft, vorhandenes Material wird nicht angerechnet.
  Enthalten sind Material, Installation, Blueprint-Anteil bzw. -Erwerb und die
  Logistik bis zum gewählten Hub.
- **Preise:** Mindestpreis Sell-Order = Kosten je Stück ÷ (1 − Steuer −
  Makler), Mindestpreis Direktverkauf = Kosten ÷ (1 − Steuer). Die eigene Order
  liegt einen Preisschritt unter dem besten Sell. Gewinn je Stück und gesamt
  werden für beide Verkaufsarten gezeigt. Die Buy-Tiefe nennt die Stückzahl zum
  besten Buy; reicht sie nicht für die Menge, steht der Direkt-Gesamtgewinn als
  Obergrenze in Warnfarbe.
- **Hervorhebung:** eigene Order und bester Buy grün, wenn sie den
  Mindestpreis erreichen, sonst rot. **Empfehlung:** Sell-Order oder
  Direktverkauf mit dem höheren positiven Gesamtgewinn (Gleichstand:
  Direktverkauf), sonst „Behalten“.
- **Tabelle:** alle Spalten sortierbar; die Spalten dehnen sich auf die
  sichtbare Breite und scrollen nur horizontal, wenn das Fenster schmaler als
  ihre Mindestbreiten ist; beim Öffnen nach Empfehlung (Gesamtgewinn)
  absteigend. Der Schalter **„Kosten- und Marktdetails anzeigen“** (Standard
  an, gespeichert) blendet bei „aus“ Material-, Installations-, Blueprint- und
  Logistikkosten, Neuproduktion/Stück, bester Sell, bester Buy und Buy-Tiefe
  aus; sichtbar bleiben Item, Menge, ME, TE, beide Mindestpreise, eigene
  Order, Gewinn je Stück und gesamt für Sell-Order und Direktverkauf sowie
  die Empfehlung. Rechenwerte ändern sich dadurch nicht; war eine ausgeblendete Spalte
  die Sortierung, gilt wieder Empfehlung absteigend.
  Unbekannte Werte stehen in dieser Ansicht in beiden Richtungen am Ende
  (dokumentierte Regel dieser Ansicht), danach entscheidet die Typ-ID.
  Itemnamen sind englische SDE-Namen und per Klick kopierbar; ein Symbol nennt
  den abweichend eingefügten Originalnamen.
- **Fehlende Daten:** Ohne Scan-Zeile (nicht herstellbar, ausgeschlossen),
  ohne Preise, Gebühren oder Logistik bleiben Werte „—“; ein Info-Symbol nennt
  den Grund. Relist- und Orderänderungsgebühren sind nicht enthalten. Der
  Transport der Lagerware zum Hub wird nicht gesondert angesetzt, weil die
  Neuproduktion die Lieferung bis zum Hub schon enthält.

### Marktaufträge

Stand 01.12.2026: implementiert und automatisch geprüft; weder live gegen ESI
noch vom Eigentümer abgenommen. Die Eigentümerentscheide stehen in
[DECISIONS.md](Documentation/Consolidation/DECISIONS.md) (30.11. und
01.12.2026).

- **Ort:** unter **Handel → Marktaufträge**.
- **Quelle:** die offenen Orders jedes verbundenen Charakters
  (`/characters/{id}/orders/`, Scope `esi-markets.read_character_orders.v1`)
  aus dem zuletzt gespeicherten Charakter-Sync. Die Ansicht ruft selbst nichts
  ab; „Aufträge aktualisieren“ startet den gemeinsamen Charakter-Sync aller
  Charaktere wie im Handelslogbuch. Auftragshistorie und Corporation-Orders
  erscheinen nicht.
- **Ortsauflösung im Sync:** NPC-Stationen über `/universe/stations/{id}/`,
  Spielerstrukturen über die vorhandene Strukturauflösung
  (`esi-universe.read_structures.v1`, Andockrecht nötig), Systemnamen über
  `/universe/names`. Ein nicht auflösbarer Ort bleibt leer und wird als
  `esi.character-orders.unresolved-locations:<Anzahl>` gemeldet; der
  Datenzustand der Orders bleibt dabei unverändert, damit Handelslogbuch und
  Nettowert nicht betroffen sind.
- **Aufbau:** zwei Tabellen, die zusammen auf die Seite passen und jede für
  sich scrollen: Sell-Orders oben, Buy-Orders unten. Die Höhe teilen sie nach
  der Anzahl ihrer Orders, jede bekommt aber mindestens ein Viertel; ohne
  Orders je die Hälfte. Eine leere Tabelle zeigt „Keine offenen Sell-Orders“
  bzw. „Keine offenen Buy-Orders“.
- **Spalten (beide Tabellen):** Charakter, System, Station/Struktur, Item, Anzahl
  (verbleibend / ursprünglich), Preis (zwei Nachkommastellen) und Gesamtwert
  (verbleibende Anzahl × Preis). Charakter-, System- und Ortsnamen sind per
  Klick kopierbar; Items zeigen Kopierziel, Verlaufslink und gegebenenfalls
  den Hammer wie überall.
- **Sortierung:** jede Tabelle für sich. Jede Spalte sortiert nach ihrem Wert;
  erneuter Klick kehrt die Richtung um. Anzahl nach der verbleibenden Menge,
  Namen textlich, Zahlen numerisch. Fehlende Namen stehen
  aufsteigend hinter, absteigend vor den bekannten; bei Gleichstand
  entscheiden Charakter-ID und Order-ID. Startsortierung System, dann Item.
  Die Sortierung bleibt erhalten, solange die Ansicht offen ist.
- **Summen:** Anzahl und Gesamtwert stehen in der Überschrift der jeweiligen
  Tabelle; Sell und Buy werden nicht addiert. Über den Tabellen der älteste
  Abrufzeitpunkt der gezeigten Orders.
- **Fehlende Daten:** Charaktere ohne verwertbare Orders erscheinen mit Grund
  (Berechtigung fehlt, noch nicht geladen); ein fehlgeschlagener letzter Sync
  zeigt die zuletzt bekannten Orders als veraltet. Ohne aufgelösten Ort steht
  „—“ als System und „Ungelöster Ort (ID …)“ als Ort, ohne SDE-Namen
  „Ungelöster Typ (ID …)“. Vor dem 30.11.2026 gespeicherte Orders haben
  keine ursprüngliche Menge („verbleibend / —“) und keinen Ort; der nächste
  Sync ergänzt beides. Orders ohne verbleibende Menge entfallen.
- **Herkunft und potenzieller Gewinn der Sell-Orders** (Stand 04.12.2026,
  implementiert und automatisch geprüft, weder sichtgeprüft noch live;
  [Plan](Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md), Abschnitt C4):
  - Die Sell-Tabelle hat hinter „Gesamtwert“ vier weitere Spalten:
    **Aus Produktion** und **Aus Logbuch** (Units der Order aus
    Produktionszeilen bzw. Logbuch-Einkäufen, älteste Zugänge zuerst wie im
    gemeinsamen FIFO), **Kosten/Einheit** (nach Units gewichtet) und
    **Pot. Gewinn**. Die Buy-Tabelle bleibt unverändert.
  - Pot. Gewinn = je Produktionsanteil Units × (Preis × (1 − Umsatzsteuer −
    Broker zu den aktuellen Sätzen des Hubs) − Kosten/Einheit der Zeile), je
    Logbuch-Anteil Units × (Preis × Behalte-Anteil des Eintrags − Kosten je
    Einheit des Eintrags). Units ohne Zugang werden nicht bewertet; ihre Zahl
    und der Grund (kein Hub, kein offener Zugang) stehen im Tooltip.
  - Fehlt einem Anteil Kosten oder ein Satz, zeigen Kosten/Einheit und Pot.
    Gewinn „–“; eine Order ganz ohne Zugang zeigt „—“. Die Tooltips der
    beiden Unit-Spalten nennen Fertigstellung, Charakter, Units und Kosten je
    Produktion bzw. Kaufdatum, Units und Kosten je Einkauf.
  - Unter der Überschrift der Sell-Tabelle steht „Pot. Gewinn ≈ …“ als Summe
    der bekannten Werte, dazu „n ohne Wert“ und „n mit Einheiten ohne
    Zugang“.
  - Beim Öffnen und nach jedem Sync läuft dieselbe Aktualisierung wie in der
    Produktionsübersicht (Wallet-Abgleich, Bewertungskette, Laden der
    Übersicht); bis dahin zeigen die neuen Zellen „…“ und ein Hinweis läuft
    mit. Kann die Produktionsübersicht nicht geladen werden, sagt ein Hinweis
    das, und die Zellen zeigen „–“.
  - Die neuen Spalten sortieren nach ihrem Wert, fehlende Werte aufsteigend
    hinten, bei Gleichstand nach Charakter und Order-ID.

### Assets und Warehouse

Unter **Inventar** zeigt **Alle Gegenstände** den faktischen Bestand. **Produktionslager** ist eine Planungsprojektion
für exakt konfigurierte Produktionsorte. Schiffe und deren verschachtelte
Inhalte sind nicht als Produktionsmaterial verfügbar; normale Hangarcontainer
können verfügbar bleiben. **Planbar gesamt** zeigt je Item die Summe über die einbezogenen
Eigentümer und Produktionsorte. Vom Bestand gehen zuerst die Mindestmenge und
anschließend die Lagerreservierungen aktiver Pläne ab. Bei 100 Stück, einem
Mindestbestand von 20 und 30 reservierten Stück sind 50 Stück planbar. Die
Positionsmenge am einzelnen Lagerort und der Alarm für fehlenden Mindestbestand
bleiben separat sichtbar. Beim Laden steht „…“. Fehlt eine belastbare Datenbasis,
steht „—“ mit einem Hinweis.

Corporation-Bestände benötigen die vorgesehenen Scopes und Rollen und werden
je Corporation dedupliziert. Fehlende Rechte ergeben keinen scheinbar leeren
Hangar.

Kann ESI einzelne Player-Structure-Orte eines Asset-Snapshots nicht auflösen,
bleiben die betroffenen Assets erhalten und der Charakter wird ausdrücklich
als **Assets teilweise verfügbar** mit der Zahl der nicht erreichbaren Orte
angezeigt. Dieser Zustand ist von einer abgelaufenen SSO-Berechtigung getrennt;
er wird weder als fehlender Scope noch als leerer Bestand dargestellt.

Fehlen in einem Snapshot nur Struktur- oder Divisionsnamen, gelten seine Mengen
für Lager, Planner, Produktionsbaum und Projektbestand als vollständig. Die
Warnung „Some character assets in the production warehouse are not up to date“
erscheint nur noch, wenn ein Snapshot aus anderem Grund nicht frisch ist
(veraltet, teilweise geladen, verboten, nicht verfügbar). Items, die keinem Ort
zugeordnet werden können, erzeugen eine eigene Planner-Warnung und gehen nicht
in den Bestand ein. Fehlende Strukturnamen stehen in der Lageransicht als
Hinweis mit Charakter und Anzahl; im Planner sind sie nur ein ausgeblendeter
Informationshinweis.

### Blueprints, Industrie und Reaktionen

**Planner: Aufbau** (Eigentümerentscheidung 31.10.2026): Der Planer führt über eine Schrittleiste durch acht Abteilungen; sichtbar ist immer nur der aktuelle Schritt. Weiter und Zurück stehen darunter, erreichte Schritte sind anklickbar. Der Stand ist automatisch geprüft, aber nicht vom Eigentümer abgenommen.

| Schritt | Inhalt |
| --- | --- |
| 1 Einstellungen | Fehlender SDE-Katalog oder Main Hub mit direktem Weg in den Datenbereich, Einkaufsorte, Weg zu den Industrieeinstellungen, letzte Produktionen |
| 2 Produkte | Produkt hinzufügen, Eingabezeilen für ein oder mehrere Produkte, Eingabefehler samt unbekannter Produktnamen |
| 3 Lager | **Lager verwenden?** Bei Ja kombiniertes Lager oder manueller Bestand, Tabelle der Produkte mit Produktionsort, Charakter für die Jobdauer und **Entfernen**, dazu Berechnen mit Statuszeile (rechnet, aktuell, veraltet, gespeichert oder gestoppt samt Preisdatum) |
| 4 Kosten | Immer, also auch bei Lager = Nein und vollständigem Kauf: Finanzen, **Rentabel?** mit der Tabelle je Produkt, der Verkaufswahl, **Entfernen** je Zeile und der Allianztabelle, dazu zugeklappt die Kostenaufschlüsselung und alle Verkaufswege. Nur bei Lager = Ja zusätzlich die Materialprüfung (aus Lager, Nachkauf vom Markt) |
| 5 Anpassen | Blueprints (BPO/BPC), gewählter Produktionsweg, Materialien mit Bauen, Kaufen oder Lager |
| 6 Einkauf | Einkaufsliste je Ort, **Gesamtliste nachkaufen** mit einem Multibuy je Hub, Wiederauffüllliste des Lagers |
| 7 Bauaufträge | Auftragsliste, Dauer und Zeitplan |
| 8 Verkauf | Schreibgeschützte Zusammenfassung der Wahl aus Schritt 4 mit **Verkauf ändern** (zurück zu Schritt 4). Die Produktion erfasst die Produktionsübersicht aus den ESI-Jobs, nicht der Planer |

**Planer zurücksetzen:** Der Button neben dem Titel leert nach einer Sicherheitsabfrage Produkte, manuellen Bestand, manuelle Eingriffe, übergebene Blueprints, Verkaufsentscheidungen und den aktiven Plan und führt zu Schritt 1. Einstellungen wie Einkaufsorte, Lagerwahl, Auftragsaufteilung und die gemerkte Charakterwahl bleiben, ebenso erfasste Produktionen. Gespeicherte Pläne werden nur inaktiv, nicht gelöscht. Während einer Berechnung ist der Button gesperrt, in der historischen Ansicht fehlt er.

**Erreichbarkeit:** Schritt 3 braucht eine gültige Eingabe ohne unbekannte Produkte, Schritt 4 einen Plan, die Schritte 5 bis 8 zusätzlich eine bestandene oder bestätigte Rentabilität. Der Planer öffnet ohne Plan bei Schritt 1, mit gespeichertem Plan bei Schritt 4; ein Absprung aus einem anderen Bereich öffnet Schritt 2. Warnungen stehen in den Schritten 4 bis 8 unter der Leiste. Jede Blueprint-Zeile nennt die automatische Stufe mit Grund. Eine Wahl von Hand zeigt „Zurück zur Automatik“; Übergaben sind als fest markiert.

**Berechnen:** Gerechnet wird nur auf Klick. Nach einer Änderung zeigen die Schritte 4 bis 8 den Plan als veraltet und bieten **Neu berechnen** an. Nach der Rechnung geht es zu Schritt 4, außer sie wurde später gestartet und verlangt keine neue Entscheidung. Auch Lagerwahl und manueller Bestand zählen nun als Änderung.

**Produkt in Schritt 3 oder 4 entfernen:** In Schritt 3 nimmt **Entfernen** in der Tabelle „Produkte und Charaktere“ alle Eingabezeilen dieses Produkts heraus, denn die Tabelle fasst sie zu einer Zeile zusammen. In Schritt 4 steht **Entfernen** in der letzten Spalte der Tabelle **Rentabel?** und nimmt alle Eingabezeilen des Stapels dieser Zeile heraus; ebenso das **Entfernen** in der Warnung bei unrentablen Produkten. Beides geschieht ohne Rückfrage; danach rechnet der Planer sofort neu und bleibt im selben Schritt, aus Schritt 3 geht es mit **Weiter** zu den Kosten. Die gewählten Verkäufe und Allianzeingaben der übrigen Produkte bleiben erhalten, auch wenn ihre Eingabezeile dadurch nach oben rückt. Das letzte Produkt lässt sich nicht entfernen (leeren über **Planer zurücksetzen** oder Schritt 2), während einer Berechnung sind die Buttons gesperrt. In Schritt 4 ist eine Zeile auch gesperrt, wenn sie seit der Berechnung nicht mehr so in der Eingabe steht; dann zuerst neu berechnen. Verhindert etwas die Berechnung, etwa fehlende Einkaufsorte, bleibt das Produkt entfernt und der Plan gilt als veraltet.

**Lager = Nein** rechnet ohne jeden Bestand. Eine manuelle Liste bleibt gespeichert, wird aber nicht verwendet.

**Manueller Bestand** ersetzt bei Lager = Ja das kombinierte Lager in jedem Rechengang, auch bei der Auflösung der Blueprints und ihrer Runs. Der Ablauf bleibt derselbe: Referenzkosten ohne Bestand, Verbrauch vor Kauf und Bewertung wie beim Lager. Mengenziele und Lagerwarnungen gelten dann nicht. Der Schalter für das kombinierte Lager ist gesperrt und ein Hinweis nennt den Grund. Eigene BPO/BPC bleiben nutzbar, denn die Liste enthält nur Mengen. Eine ungültige Zeile stoppt die Berechnung vor dem ersten Rechengang; der bisherige Plan bleibt.

**Mehrere Produkte:** Die Eingabe nimmt ein oder mehrere Produkte an, ein Produkt auch auf mehreren Zeilen. Alle Zeilen werden gemeinsam mit geteiltem Lager gerechnet. Ab zwei Produkten zeigt Schritt 4 eine Tabelle je Produkt mit Summe, sofern alle Werte bekannt sind. Eine Wahl zwischen Einzel- und Sammelproduktion gibt es nicht mehr (Eigentümerentscheidung 07.11.2026, [DECISIONS](Documentation/Consolidation/DECISIONS.md)).

**Eingabefehler:** Schritt 2 prüft die Eingabe beim Tippen und nennt im Panel „Eingabefehler“ je Zeile den Grund in der App-Sprache, etwa „Zeile 1: Gib mindestens einen Produktionsauftrag ein.“ Grenzen wie die höchste Menge erscheinen mit den Tausendertrennern der App-Sprache (`1.000.000.000`). Für jede Meldung der Eingabeprüfung prüft ein Test den deutschen und den englischen Text.

**Stapel je Item:** Alle Eingabezeilen desselben Produkts bilden in Schritt 4 einen Stapel, unabhängig von ME, TE und BPC/BPO; „Gila 1 0 0“ auf zehn Zeilen ergibt also eine Zeile mit 10 Einheiten. Die Kosten sind die Summe der Zeilen, die Kosten pro Item ihr Durchschnitt. Der Sofortverkauf bewertet den ganzen Stapel gegen die Buy Orders statt jede Zeile für sich. Die Wahl des Stapels liegt im Snapshot unter seiner ersten Eingabezeile. Pläne, die vor dieser Regel berechnet wurden (ohne `stacksSalesByProduct`), behalten einen Verkauf je Zeile bis zur nächsten Berechnung (Eigentümerentscheid 02.12.2026).

**Rentabel?** zeigt je Stapel eine Zeile: Einheiten, Zwischensumme (Material, Installation, BPC/BPO), Kosten inklusive Lieferung, Kosten pro Item, Mindestpreis, Verkauf, Nettoerlös, Gewinn, ROI und Status. Kosten, Kosten pro Item und Mindestpreis gelten für den gewählten Verkauf einschließlich seines Transports, sodass Nettoerlös minus Kosten den Gewinn derselben Zeile ergibt. Der Mindestpreis deckt mit den verkauften Einheiten alle Kosten und Gebühren. Die Tabelle ist sortierbar, vorläufige Werte tragen „~“, fehlende bleiben unverfügbar, die Summe erscheint nur bei vollständigen Werten. Beträge ab 1.000 ISK stehen ohne Nachkommastellen. Lagerbestand geht zuerst an die obere Produktzeile: Die Summe bleibt gleich, die Aufteilung auf die Produkte hängt aber von der Reihenfolge ab, worauf ein Hinweis unter der Tabelle aufmerksam macht.

Bei mehreren Produkten entfallen die zusammengefassten Karten Produktionszwischensumme, Produktionskosten inklusive Lieferung und Kosten pro Item; Materialbeschaffung, Lagerverbrauch, BPC/BPO, Installation und Lieferung bleiben als Gesamtwerte.

**Verkaufswahl:** Je Stapel wählt man in Schritt 4 Markt und Szenario in einem Menü. Geschlossen nennt es nur den Verkauf, geöffnet jede Möglichkeit mit ihrem Gewinn. Vorgewählt ist als „Vorschlag“ der höchste endgültige Gewinn, einschließlich eines erfassten Allianzverkaufs; vorläufige Werte sind wählbar, aber nie Vorschlag. Die eigene Wahl bleibt nach einer neuen Berechnung erhalten, solange es das Szenario noch gibt. Schritt 8 zeigt sie nur noch an.

**Stapel aufteilen:** **Aufteilen** legt unter der Stapelzeile einen **Teilverkauf** an, vorbelegt mit der Hälfte der Einheiten des Hauptverkaufs und dem besten anderen Hub-Verkauf. Jeder Teilverkauf hat eigene Einheiten (Feld mit Zähler) und einen eigenen Hub-Verkauf; der **Hauptverkauf** übernimmt den Rest des Stapels und wird nur gebraucht, solange dieser Rest über 0 liegt. Ein Teilverkauf lässt sich wieder entfernen, seine Einheiten gehen an den Hauptverkauf zurück. Die Stapelzeile zeigt dann „Aufgeteilt“ und die Summen aller Teile, jede Unterzeile ihren eigenen Nettoerlös und Gewinn. Kosten und Ausgangstransport gehen nach Einheiten auf die Teile; Sell Orders und Verträge rechnen je Einheit, Sofortverkäufe am selben Hub teilen sich die Buy Orders in der Reihenfolge Hauptverkauf, dann Teilverkäufe. Ein Mindestpreis entfällt bei aufgeteilten Stapeln.

**Allianztabelle:** Unter der Rentabilität steht je Stapel eine Zeile mit Einheiten, Preis je Einheit, Gebühr, Lieferung und **Übernehmen**. Die Einheiten sind mit der produzierten Menge des Stapels vorausgefüllt und lassen sich mit den Pfeilen des Zählers, den Pfeiltasten oder per Eingabe zwischen 1 und dieser Menge ändern; eine größere Zahl wird sofort begrenzt. Die Gebühr ist mit 2 % als überschreibbare Annahme vorausgefüllt. **Übernehmen** oder die Eingabetaste rechnet die Zeile: Nimmt die Allianz weniger ab, als neben den Hub-Teilverkäufen übrig ist, wird sie ein Teilverkauf mit dieser Menge und der Rest bleibt beim Hauptverkauf; war der Allianzmarkt bisher der Hauptverkauf, gilt danach wieder der Vorschlag. Nimmt sie alles Übrige ab, wird der Allianzmarkt der Hauptverkauf. Ohne Preis bleibt die bisherige Wahl und die Zeile nennt den Grund. Fehler und der Grund einer fehlenden Berechnung stehen an der Zeile.

**Gesamtliste nachkaufen** (Schritt 6): Je Hub ein Multibuy aus fehlenden Items und Lagerverbrauch, jeweils am günstigsten gewählten Hub. Was die Märkte nicht decken, bleibt beim Einkaufsort des Materials, sodass die Listen zusammen genau die Gesamtmenge ergeben. Pläne ohne die neuen Aufteilungsdaten führen den Lagerverbrauch bis zur nächsten Berechnung am Einkaufsort des Materials.

| Ergebnis | Bedingung für den gewählten Verkauf | Folge |
| --- | --- | --- |
| Rentabel | Endgültiger Gewinn über 0 | Weiter ist frei |
| Nicht rentabel | Endgültiger Gewinn von höchstens 0 | Warnung, Entscheidung nötig |
| Nicht prüfbar | Kein endgültiger Wert: Preis fehlt oder Kosten sind nur vorläufig | Warnung, Entscheidung nötig |

Ein aufgeteilter Stapel ist nur rentabel, wenn jeder Teil einen endgültigen Gewinn über 0 hat. Ein Teil mit Gewinn von höchstens 0 macht ihn nicht rentabel, sonst macht ein Teil ohne endgültigen Wert ihn nicht prüfbar.

**Trotzdem produzieren** gilt nur für diese Berechnung und die gesehenen Verkäufe und wird nicht gespeichert. Bei mehreren Produkten steht jedes betroffene Produkt mit **Entfernen** in der Warnung, die Entscheidung gilt für alle verbleibenden Produkte zusammen. Entfernen nimmt die Eingabezeile heraus und rechnet sofort neu (siehe „Produkt in Schritt 3 oder 4 entfernen“).

**Gestoppte Berechnung:** Bricht die Berechnung ab, auch schon bei der Blueprint-Auflösung, zeigt der Status „Berechnung gestoppt“ und jeder Schritt nennt den Grund verständlich. Der letzte erfolgreiche Plan bleibt mit dem Hinweis sichtbar, dass seine Zahlen vom alten Stand sind. Unbekannte Produktnamen stehen schon in Schritt 2 als Eingabefehler und sperren Weiter und Berechnen; ohne aktives SDE fallen sie erst bei der Berechnung auf. Eingaben werden nie automatisch korrigiert.

**Blueprint-Runs:** Die Reservierung entsteht vor der Aufteilung auf einzelne Blueprints, und jeder Job rundet seine Eingaben auf. Braucht der fertige Plan dadurch mehr Runs, löst der Planer die Blueprints mit dem echten Bedarf neu auf, höchstens drei Mal. Die Warnung „Not enough Blueprint runs“ bleibt nur, wenn die Runs wirklich fehlen.

**Historische Pläne** zeigen weiter alle Abschnitte ohne Schritte und schreibgeschützt.

Der Button „So rechnet der Planer“ neben dem Titel öffnet ein Info-Panel als
Overlay mit 80 % der Breite und Höhe des Arbeitsbereichs. Das Schaubild zeigt
Eingaben, geladene Daten, Berechnungsschritte, Ergebnisse und die Eingriffe des
Benutzers. Beim Überfahren eines Schritts oder Pfeils erscheint eine große
Erklärungskarte mit höchstens drei kurzen Sätzen; ein Klick fixiert sie, Esc löst
sie und schließt danach das Panel. Der Inhalt liegt in
`Sources/EVENexusSimpleApp/PlannerFlowGuide.swift` und wird bei jeder
Planer-Änderung mitgepflegt (Regel in `AGENTS.md`).

**Planner: Einkaufsorte** (Eigentümerentscheidung 30.10.2026):

- **Auswahl:** In Schritt 1 stehen Main, Home und Coalition Hub sowie die in den
  Markteinstellungen gewählten Vergleichsmärkte zur Wahl. Andere eingetragene
  Märkte erscheinen nicht. Vergleichsmärkte sind zunächst nicht angehakt und werden
  nur geladen, wenn sie angehakt sind. Die Wahl bleibt gespeichert; ohne Wahl gilt
  der Main Hub, und er ist abwählbar. Ohne jeden Ort lässt sich nicht rechnen.
- **Einkauf:** Je Material füllt der Planner die Menge aus den Sell Orders aller
  gewählten Orte, zuerst die im Stückpreis einschließlich Transportanteil
  günstigste Order. Reicht die Tiefe eines Orts nicht, wird aufgeteilt. Der
  Transportanteil entscheidet nur den Ort (bei JF-Service-Routen anteilig nach
  Routenformel, ohne Mindestpreis und Rush); die Einkaufskosten bleiben
  Marktpreise, der Transport läuft je Herkunft über die gesummte Fracht mit
  Mindestpreis je Vertrag (außer bei Sammelfracht) oder mit eigenen Flügen,
  von denen jeder angefangene Flug voll zählt.
- **Strecken:** Main über Main → Home, Coalition über Coalition → Home,
  Vergleichsmärkte über ihre eigene Strecke zum Home Hub. Jede folgt ihrer
  Regel in der [Streckenübersicht](#logistik-strecken-services-und-eigene-sprünge)
  (JF-Service-Route oder eigener Jump Freighter). Ohne nutzbaren Weg nennt
  Schritt 1 den Grund am Markt. Am Home Hub fällt kein Transport an; liegt eine Anlage woanders, nennt das ein Hinweis.
  Ein Ort ohne Preis der Strecke oder mit zu großem Item entfällt für dieses
  Material mit sichtbarer Warnung. Ist nur ein
  Ort gewählt, entfällt er nicht; dann zeigt die Logistik die fehlende Strecke.
- **Ergebnis:** Einkaufsliste und Multibuy sind je Ort getrennt, die
  Materialzeile nennt die Orte. Gespeicherte ältere Pläne behalten ihren Ort.
- **Nur Einkauf:** Vergleichsmärkte sind keine Verkaufswege und bewerten keinen
  Lagerbestand.
- **Unverändert am Main Hub:** BPC- und BPO-Verträge, Markt-BPOs und
  Verkaufsszenarien. Die Hub-Chancen bepreisen Material seit 29.11.2026 an
  denselben Einkaufsorten (siehe dort). Komprimiertes Erz wird nur am Main Hub
  gekauft und daher nur geprüft, wenn er gewählt ist. Der Materialwert im BPC-Vertragsvergleich und die
  Bauplan-Auswahl im Baum rechnen weiter mit Main-Hub-Preisen.

**Reaktionen: Ort** (Eigentümerentscheidung 05.12.2026): Die
Reaktionsrentabilität ist kein eigener Eintrag der Seitenleiste mehr, sondern
der dritte Reiter **Reaktionen** unter **Kaufanalysen** (Gruppe Markt), nach
Mondmaterialien und Mineralien. Rechnung, Handelsplatz, Runs und gespeicherte
Einstellungen bleiben unverändert. Umgesetzt und automatisch geprüft; nicht
vom Eigentümer abgenommen.

**Reaktionen: Seitenbreite** (Eigentümerentscheidung 29.11.2026): Der Inhalt
der Reaktionsrentabilität steht in einer höchstens 1.500 Punkte breiten Spalte
mittig in der Detailspalte, wie Dashboard und Nettowert. Der Scrollbereich füllt
die ganze Detailspalte; Raster und Scrollbalken reichen bis an den Fensterrand.

**Reaktionen: Kostenanalyse bis zu den Ursprungsmaterialien**
(Eigentümerentscheidung 30.10.2026):

- **Varianten:** Das aufgeklappte Ergebnis stellt vier Werte gegenüber:
  Direktkauf, Zwischenprodukte kaufen, aus Ursprungsmaterialien und günstigste
  Variante. Die insgesamt günstigste Option trägt ein Siegel; jede Variante
  zeigt ihren Abstand zum Direktkauf. Baum und Einkaufsliste lassen sich je
  Variante umschalten, Standard ist die günstigste.
- **Auflösung:** Reaktions- und Fertigungsrezepte, also auch Fuel Blocks, werden
  mit den Regeln von **Zwischenprodukte selbst bauen** aufgelöst: Standard-ME
  für Zwischenprodukte, Anlage je Kategorie, Sperrliste, höchstens 12 Ebenen,
  keine Rezeptzyklen. Was sich nicht bauen lässt, bleibt Kaufware.
- **Ursprungsmaterialien:** Jeder vollständig baubare Knoten wird gebaut, auch
  wenn Kaufen günstiger wäre. Diese Variante zeigt die Kettenanalyse zum Vergleich;
  der Plan selbst folgt der Planer-Automatik (siehe unten).
- **Günstigste Variante:** Je Knoten entscheidet Kauf gegen Eigenbau einschließlich
  ungerundetem Transportanteil. Danach werden die Mischung und beide reinen
  Varianten über ihre summierte Einkaufsliste endgültig bewertet; der niedrigste
  vollständige Gesamtwert gilt, bei Gleichstand der mit weniger Aufträgen.
- **Kosten:** Einkauf gesamt gegen die Markttiefe, Transport der Einkaufsliste zur
  Reaktionsanlage, Installation der letzten Reaktion und aller Zwischenaufträge.
  Mengen werden je Knoten auf ganze Durchläufe aufgerundet, ohne Auftragsaufteilung
  und ohne Anrechnung überschüssiger Ausgaben. Dauer und Auftragsgrenze gelten nur
  für die letzte Reaktion.
- **Kopfwerte:** Wertschöpfung, Marge, Herstellen oder kaufen, Eigenfertigungs-
  ersparnis, Sofortverkaufsspanne, Bewertete Reaktionskosten, Kacheln, Filter,
  Sortierung und die Dashboard-Kachel der negativen Reaktionen rechnen mit der
  günstigsten Variante. **Direkte Eingänge zum Marktpreis** zeigt weiter die
  Marktpreise der direkten Eingänge.
- **Fehlende Daten:** Eine Variante ohne vollständige Preise, Mengen oder
  Volumina bleibt „—“, nie 0. Fehlt der Kauf eines Zwischenprodukts, kann die Kette
  trotzdem vollständig sein. Ohne geprüfte Reaktionsanlage entfällt die Analyse
  und es bleibt die SDE-Materialbasis.

BPO und BPC bleiben unterschiedliche Instanzen mit eigener Herkunft. Die Art
folgt der ESI-Menge: `-1` Original, `-2` Kopie; eine positive Menge mit
`runs = -1` ist ein Stapel unbenutzter Originale (Kopien stapeln nie) und gilt
als Original, auch in bereits gespeicherten Snapshots. Eine BPC
kann als verbrauchter Erwerbspreis, eine BPO nur mit einer expliziten lokalen
Kostenallokation in einen Plan eingehen. Jede verwendete BPC bleibt anhand ihrer
Item- oder Contract-Identität ein eigener Fertigungsjob mit eigenen Runs,
ME/TE, Materialrundungen und Rest-Runs. Unbekannte Blueprint- oder
Forschungskosten werden nicht zu null.

Die Blueprint-Übersicht zeigt als Standort die Station, Struktur oder das
Sonnensystem, in dem der Blueprint tatsächlich liegt. ESI meldet bei Blueprints
in Containern, Schiffen oder Büros nur den direkten Behälter; dieser wird wie in
Assets und Produktionsplanung über den gespeicherten Asset-Bestand des
Charakters bis zum Wurzelstandort aufgelöst. Namensfolge: beim Asset-Sync
gespeicherter Struktur-/Stationsname, dann eingerichtete Produktionsstruktur,
dann öffentlicher ESI-Name. Ohne Asset-Snapshot oder bei nicht auflösbarer
Behälterkette bleibt der Standort ausdrücklich „Unbekannter Ort“.

Die fachliche Abgrenzung folgt den CCP-Verträgen
[Blaupausen](https://support.eveonline.com/hc/de/articles/203269951-Blaupausen),
[Kopieren](https://support.eveonline.com/hc/de/articles/203210602-Kopieren) und
[Erfindung](https://support.eveonline.com/hc/de/articles/203210642-Erfindung).
Die EVE-University-Seiten
[Blueprints](https://wiki.eveuniversity.org/Blueprints),
[Research](https://wiki.eveuniversity.org/Research) und
[Invention](https://wiki.eveuniversity.org/Invention) dienen als ergänzende
Spielmechanik-Referenz; bei Abweichungen bleiben CCP und das aktive SDE
maßgeblich.

Der Planner friert eine berechnete Planung als unveränderlichen Snapshot ein.
Ein gekaufter oder aus dem Warehouse verwendeter Zwischenstoff entfernt seinen
Produktionszweig und den zugehörigen Job. Make-or-Buy vergleicht vollständige
Bedarfs- und Batchmengen einschließlich belegter Installation und Logistik.
Die Bau-Seite rechnet mit dem günstigeren Weg aus direktem Einkauf der Eingänge
und der günstigsten Kette bis zu den Rohstoffen (Eigentümerentscheidung
30.10.2026); die Empfehlung lautet **Bauen** nur, wenn das nicht teurer ist als
der Direktkauf. Die Kette folgt den Planner-Regeln für Mengen, Anlage,
Installation und Sperrliste, rundet je Knoten ohne Auftragsaufteilung, geht
höchstens 12 Ebenen tief und rechnet den Transport nur zur Anlage des bewerteten
Materials. Außerhalb des Planers ist sie eine Empfehlungsgrundlage.

**Planer-Automatik** (Eigentümerentscheidung 30.10.2026):

- **Bauen oder Kaufen:** Der Planer übernimmt die günstigere Seite je Material
  selbst, einschließlich verdeckter Kettenstufen, und rechnet so lange erneut, bis
  die Wahl stabil ist (höchstens fünf Durchläufe, sonst Hinweis). Endprodukte werden
  gebaut, vorhandenes Lager wird zuerst verbraucht. Handel und Chancen rechnen
  unverändert.
- **Baukosten:** Im Planer zählt die Bauseite die Blueprint-Kosten der gewählten
  Quelle mit und rechnet mit deren ME. Eine Quelle ohne bekannte Kosten zählt beim
  Vergleich nicht mit; der Plan weist sie weiter als ungeklärt aus.
- **Zwei Schritte:** Die Blueprint-Wahl entscheidet zuerst mit Main-Hub-Preisen, die
  Rechnung dann mit den gewählten Einkaufsorten und Blueprint-Kosten. Weichen die
  gebauten Materialien ab, werden die Blueprints einmal für das Ergebnis neu bestimmt
  und diese Wahl festgehalten. Der Plan ist dadurch stimmig, aber nicht in jedem Fall
  das rechnerische Optimum.
- **Manuelle Eingriffe:** Nur eine Wahl von Hand (Bauen, Kaufen, Lager, Blueprint-
  Quelle) wird im Entwurf gespeichert und bleibt bei jedem Neurechnen. „Manuelle
  Eingriffe zurücksetzen“ gibt sie frei; Übergaben aus anderen Bereichen
  bleiben konkret gebunden.
- **Reaktionsformeln** (Eigentümerentscheidung 31.10.2026): Eine eigene Formel am
  Produktionsort oder am Main Hub kostet nichts weiter; vom Main Hub geht sie mit den
  Materialien zur Anlage. Die EVE-Einkaufsliste nennt sie unter „Mit den Materialien
  versenden“, und ihr Volumen läuft mit dem NPC-Preis als Collateral in die Eingangslogistik
  ein. Fehlt in der Region eine NPC-Order, gilt der ESI-Durchschnittspreis. Nur ohne beide
  Preise, etwa bei ESI-Ausfall, bleibt dieser Transport mit sichtbarer Warnung außerhalb der
  Kosten. Die Bau-oder-Kauf-Entscheidung berücksichtigt ihn nicht. Liegen Formeln an beiden Orten, gilt die am Produktionsort. Fehlt sie dort und am
  Main Hub, zählt einmalig die günstigste NPC-Sell-
  Order der Main-Hub-Region; Spielerangebote und Verträge zählen nicht. NPC-Orders erkennt
  der Planner an 365 Tagen Laufzeit, Spieler können höchstens 90 Tage einstellen. Die
  Abholung zählt nicht als Transport. Ein von Hand eingetragener Betrag hat Vorrang. Ohne
  NPC-Order kauft der Planer das Reaktionsprodukt; ein Endprodukt bleibt ungeklärt.
- **Berechnen:** Eine Rechnung startet nur über **Berechnen** (Eigentümerentscheidung
  31.10.2026). Änderungen an Items, Orten, Lager, Quellen oder Eingriffen wirken erst
  dann; die Statuszeile zeigt solange „veraltet“. **Abbrechen** stoppt die Rechnung.
  Ein gespeicherter Plan wird beim Öffnen nicht neu gerechnet.
Make-or-Buy bewertet Kauf und Bau mit den gewählten Einkaufsorten.
Passt ein Item verpackt nicht in das konfigurierte Transportlimit je Vertrag
(zum Beispiel ein Freighter-Rumpf bei 350.000 m³), ist der Kauf am Main Hub nicht
möglich: Kaufkosten und Kauflogistik bleiben nicht verfügbar, die Empfehlung lautet
**Bauen** an der Produktionsanlage, und der Planer baut es.
Liegt der Main Hub an derselben Station wie die Anlage, entfällt der Transport und
der Kauf bleibt vergleichbar.
Oberhalb der freien Planereingabe steht eine geführte Produktauswahl. Die Suche
startet ab drei Zeichen in einem großen Ergebnisfeld und zeigt ausschließlich
veröffentlichte, vollständig aufgelöste Manufacturing-Produkte des aktiven
SDE-Katalogs. Sie benötigt deshalb weder ESI-Login noch Charakterscopes. Nach
der Auswahl werden Runs, ME und TE eingegeben; der SDE-Output je Run wird
sichtbar ausgewiesen. ME und TE starten mit der gemeinsamen Vorgabe
`PlannerBuildEfficiencyPreset` (Eigentümerentscheidung 09.11.2026): T1,
Structure Tech I und Produkte ohne Meta-Gruppe und Tech-Level (Bauteile, Fuel
Blocks, Upwell-Strukturen) ME 10 / TE 20; T2, Structure Tech II und T3
ME 3 / TE 2; Faction, Structure Faction, Storyline und sonstige Meta-Gruppen
ME 0 / TE 0. Beide Werte bleiben änderbar. Der Hammer neben einem Item-Namen
in anderen Bereichen wählt das Item hier mit derselben Vorgabe vor, lässt das
Runs-Feld leer und setzt den Fokus hinein; über ihn kommen auch
Reaktionsprodukte ins Feld, bei denen ME und TE gesperrt sind, weil der Planer
sie für Reaktionen nicht anwendet. Kann das aktive SDE das Item nicht mehr
liefern, erscheint eine Meldung statt einer Auswahl. Die Suche selbst bleibt
auf Manufacturing-Produkte beschränkt. Beim Hinzufügen rechnet die Domänenschicht Runs mal
Output je Run in den bestehenden `Produkt Bedarf ME TE`-Vertrag um und hängt
die neue Zeile unverändert ans Ende der Planereingabe. Dadurch bleibt die
Run-Anzahl auch bei Mehrfach-Outputs exakt. Der sichtbare Itemname ist über die
gemeinsame EVE-Namenskomponente unabhängig vom Auswahlknopf kopierbar.
Die freie Planereingabe wird weiterhin während des Tippens geprüft. Sobald eine
Zeile unvollständig oder ungültig ist, erscheint die zugehörige nummerierte
Fehlermeldung direkt unter **Berechnen** innerhalb derselben Eingabefläche und
nicht erst hinter der Liste der letzten Produktionen. Solange ein Eingabefehler
besteht, bleibt **Berechnen** deaktiviert.

Der erste gültige Klick auf **Berechnen** setzt sofort einen sichtbaren
Planner-Status und deaktiviert weitere Berechnungsstarts. Die Oberfläche nennt
getrennt die Vorbereitung, BPO-/BPC-Auflösung, Anwendung abweichender
Effizienzen, eigentliche Kalkulation und Speicherung. **Abbrechen** bleibt
währenddessen sichtbar; ein erneuter Klick auf **Berechnen** kann die laufende
Vorbereitung nicht mehr unbemerkt abbrechen und von vorn starten. Der zuletzt
erfolgreiche Plan bleibt sichtbar, bis ein neuer Plan vollständig berechnet und
gespeichert ist.

Für eine Berechnung löst der Planner die Eingabe, die gewünschten Produkttypen,
den rekursiven Materialbaum, mögliche komprimierte Erze und selbstspringende
Capital-Produkte gemeinsam auf. Derselbe vorbereitete Stand wird anschließend
für Markt- und Vertragsabrufe sowie die eigentliche Kalkulation verwendet. Die
Runtime behält höchstens die letzte Vorbereitung. Bleiben SDE-Build samt
Inhaltshash, Eingabetext und die beiden Zusatzoptionen für komprimiertes Erz und
Sprungtreibstoff unverändert, verwenden Folgeberechnungen nach Änderungen an
Lager- oder Beschaffungsentscheidungen diesen Stand erneut. Eine geänderte
Eingabe, ein anderer SDE-Inhalt oder eine geänderte Zusatzoption ersetzt ihn.
Marktpreise, ESI-Snapshots, Lagerstände und Kostenresultate werden dadurch nicht
eingefroren; unbekannte oder unvollständige Werte behalten ihre bisherigen
Zustände.

Die **Main Hub Opportunities** führen die Chargenannahmen direkt je
Kalkulatorzeile. `Produzierte Menge = Runs × SDE-Ausgabe je Run`; Runs, ME und
TE sind dort editierbar und besitzen sortierbare Spalten. Ohne eigene Eingabe
bestimmt die Blaupausenquelle ME und TE (Eigentümerentscheid 29.11.2026): eine
eigene BPO oder eigene BPC am Produktionsort bringt ihre ME/TE mit, ebenso die
gekauften BPC-Verträge und eine gekaufte BPO (Markt-BPO 0/0, Vertrags-BPO mit
ihren ME/TE). Alle übrigen Runs (Erfindung, LP-Store, fehlende
Blaupausenkosten, unverfügbar) nutzen die Planer-Vorgabe: Tech I 10/20, Tech II/III 3/2,
Fraktion, Storyline und Sonstige 0/0; LP-Store-BPCs 0/0, weil ESI für sie keine
ME/TE nennt. Decken eigene BPC-Runs und gekaufte Runs eine Zeile gemeinsam ab
oder haben mehrere Verträge verschiedene ME/TE, werden Material und Dauer je
Teil gerechnet und summiert; die Zeile zeigt ME/TE des Teils mit den meisten
Runs, die Zeilendetails nennen alle Teile. BPC-Verträge werden wie im Planer
nach Vertragspreis plus Material beim ME des jeweiligen Vertrags gewählt. Eine
eigene Eingabe ersetzt ME und TE für alle Runs. Dieselbe Bestimmung gilt in der
Hintergrundprojektion, im Dashboard Top 5, im Doktrin-Bedarf und im
Lagerverkauf-Abgleich. Alle Werte bleiben innerhalb ME 0 bis 10 und TE 0 bis 20
editierbar. Der gespeicherte katalogweite Basisscan bleibt neutral und enthält keine erfundene
konkrete Blaupause. Ein neuer Scan speichert
zusätzlich die SDE-Grundmengen und Anlagenmultiplikatoren, damit lokale
ME-/TE-Änderungen dieselbe Material- und Zeitrundung wie der Planner verwenden.
Bei einem älteren Snapshot wird eine notwendige Näherung sichtbar gewarnt und
**Aktualisieren** liefert die fehlende exakte Basis.

Die vollständige Charge skaliert Materialrundung, Installation,
Produktionszeit, Hintransport des tatsächlichen Einkaufs, Rücktransport des
Produkts, gelisteten Verkauf und Gesamtgewinn gemeinsam. Der Produktionsort
wird dabei aus dem ausdrücklich gespeicherten Produktionsort der
Logistikkonfiguration gelesen. Ein als Main Hub gespeicherter Handelsort darf
einen abweichenden Produktionsort nicht mehr fälschlich zu einer kostenlosen
Route machen. Fehlende oder deaktivierte notwendige Logistik hält Gewinn, ROI
und Raten unverfügbar; nur ein tatsächlich gleicher Produktions- und
Marktstandort erzeugt null Transportkosten.

**Einkaufsorte** (Eigentümerentscheid 29.11.2026): Die Hub-Chancen bepreisen
Materialien und gekaufte Zwischenprodukte an den Einkaufsorten des Planers
(Schritt 1 „Einkaufsorte“; ohne gespeicherte Wahl der Main Hub). Der Scan lädt
die Märkte dieser Orte, bevor er rechnet: Home und Coalition Hub über ihren
Strukturmarkt (die Home- und Coalition-Scans verwenden diese Märkte weiter),
NPC-Vergleichsmärkte über die Regionsseiten, Struktur-Vergleichsmärkte wie im
Planer. Je Material füllt das Einkaufsbuch des Planers die Menge, günstigste
Order zuerst einschließlich Transportanteil; reicht ein Ort nicht, wird
aufgeteilt. Ein nicht ladbarer Ort entfällt mit Scan-Hinweis. Die Zuordnung je
Ort wird mit dem Scan gespeichert und bei geänderten Runs oder ME anteilig
übernommen. Der Hintransport läuft je Herkunft: Main Hub über die gewählte
Main-→-Home-Strecke, Coalition Hub und Vergleichsmärkte über ihre Route der
Profillogistik, Ware vom Home Hub ohne Transport. Die Kostenaufschlüsselung
nennt in der Spalte „Bezug“ den Einkaufsort (voller Name im Tooltip). Eine
geänderte Auswahl wirkt ab dem nächsten Hub-Scan; ältere Scans bleiben beim Main
Hub. Gekaufte Rohstoffe innerhalb selbst gebauter Zwischenprodukte werden an den
Einkaufsorten bepreist, ihr Transport aber weiter als Main-Hub-Zulieferung
gerechnet.

Die Chancenzeile bleibt ein schneller Vergleich des direkten veröffentlichten
Rezepts mit den gewichteten Preisen des gespeicherten Marktsnapshots. Der
Planner ist die maßgebliche konkrete Rechnung und kann andere Blueprintkosten
wählen, Lager und Aufträge je Job aufteilen und für größere Mengen tiefere oder
neuere Marktdaten verwenden.

**Zwischenprodukte selbst bauen** (Eigentümerentscheidung 24.10.2026; Schalter
in der Karte **Kosten und Budget**, standardmäßig an):

- **Rechnung:** Jeder baubare Eingangsstoff, etwa eine Komponente oder ein
  Reaktionsprodukt, wird rekursiv bis zu den gekauften Rohstoffen aus seinen
  Materialien gerechnet. Je Knoten gilt das Günstigere aus Eigenbau und Kauf am
  Main Hub. Ist nur eine Variante vollständig rechenbar, gilt diese.
- **Fertigungsknoten:** Runs = aufgerundete Menge ÷ Ausgabe je Run. Die
  Materialrundung folgt dem Planner, mit der Standard-ME für Zwischenprodukte
  der Production Basis und dem Materialmultiplikator der Anlage für die
  Kategorie des Zwischenprodukts. Die Installation folgt derselben EIV-Formel
  wie beim Endprodukt.
- **Reaktionsknoten:** Reaktionen haben keine ME und TE. Es wirkt nur der
  Materialmultiplikator der konfigurierten Reaktionsanlage, dazu kommen deren
  Reaktionskosten.
- **Nicht gebaut wird**, was kein Rezept hat, auf der Produktionssperrliste
  steht, keine geeignete oder eine zu prüfende Anlage hat, einen fehlenden
  Adjusted Price hat, sich nur über einen Rezeptzyklus versorgen ließe oder
  tiefer als 12 Ebenen liegt. Dann bleibt der Kaufpreis maßgeblich; fehlt auch
  er, bleiben Kosten und Gewinn unverfügbar, nie 0.
- **Wirkung:** Ein gebauter Eingangsstoff zählt in Materialkosten,
  Einkaufsbudget, Lagerabgleich und Logistik mit seinen Eigenbaukosten und dem
  Volumen der gekauften Rohstoffe. Die Installations- und Reaktionskosten der
  Zwischenaufträge stecken in den Materialkosten.
- **Erklärung der Gesamtkosten per Klick** (Eigentümerentscheidung
  25.10.2026): Zellen mit Erklärung (Kosten, Tagesbedarf, Vertragspreis und
  Vertragsgewinn) tragen einen dezenten Leuchtrahmen in Akzentfarbe, der beim
  Überfahren stärker wird. Ein Klick öffnet ein Erklärungsfenster mit
  markierbarem Text. Die Kosten-Erklärung zeigt:
  - oben Gesamtkosten, Material und Installation, darunter Bauplan und
    Logistik;
  - **Verkauf am Markt** (Eigentümerentscheid 29.11.2026): die Kette
    `Erlös − Verkaufssteuer − Brokergebühr = Nettoerlös` und
    `Nettoerlös − Gesamtkosten = Gewinn` mit den Werten der Zeile. Darunter
    der Hinweis, dass jedes Produkt als Sell-Order am gezeigten Hub (Main,
    Home oder Coalition) zum aktuell niedrigsten Verkaufspreis eingestellt
    wird, kein Direktverkauf an Buy-Orders. Verkaufssteuer und Brokergebühr
    fallen einmal zu den Sätzen aus dem Profil dieses Hubs an.
    Preisänderungen der Order (jede kostet erneut Gebühr), Konkurrenz und
    Wartezeit bis zum Verkauf sind nicht eingerechnet. Fehlende Werte bleiben
    „—“. Die Spalte Kosten und der ROI enthalten die Verkaufsgebühren
    weiterhin nicht;
  - eine Liste aller Eingangsstoffe der Zeile mit kopierbarem Namen, Menge,
    Stückpreis, Gesamtpreis und Bezug („Gekauft“ oder „Eigenbau“). Alle
    Spalten sind sortierbar, Standard ist der Gesamtpreis absteigend.
    Unbekannte Preise bleiben „—“ und stehen aufsteigend hinten; bei
    gleichen Werten entscheidet die Typ-ID. Bei Eigenbau ist der Stückpreis
    der Eigenbaupreis je Einheit, einschließlich Installation bzw. Reaktion
    der Zwischenaufträge; die einzelnen Rohstoffe des Eigenbaus werden nicht
    aufgelistet.
  - **Einkaufsliste** (Eigentümerentscheidung 25.10.2026): Unter der
    Kostenaufteilung steht die Liste aller Materialien, die für die Zeile
    tatsächlich gekauft werden müssen. Direkt gekaufte Eingangsstoffe
    erscheinen selbst. Als Eigenbau gerechnete Bauteile werden durch die
    gekauften Rohstoffe ihres ganzen Bauzweigs ersetzt, also bis zu
    Mineralien, Mondmaterial usw.; gleiche Materialien werden zusammengezählt.
    Spalten: Gruppe (SDE-Gruppe, etwa Mineral oder Moon Materials),
    Material (kopierbar), Menge, Auf Lager. Alle Spalten sind sortierbar.
    Standard ist Gruppe aufsteigend und darin Material, damit
    zusammengehörige Materialien als Block stehen; ohne bekannte Gruppe
    („Nicht klassifiziert“) stehen sie aufsteigend hinten. Gleiche Werte
    folgen der Typ-ID. Bei geänderten Runs oder ME werden die gescannten Rohstoffmengen
    anteilig hochskaliert und aufgerundet.
  - **Für EVE Multibuy kopieren:** Der Knopf legt diese Einkaufsliste im
    Multibuy-Format des Planners („Name Menge“, je Zeile) in genau der
    angezeigten Sortierung in die Zwischenablage, standardmäßig nach Gruppen
    geordnet, sodass unerwünschte Gruppen im Markt als Block gelöscht werden
    können, über denselben `EVEMultibuyExport`. Kopiert wird immer die
    volle Menge. Deckt nutzbarer Lagerbestand (nach Schutzbeständen und
    Planreservierungen) Materialien ganz oder teilweise, steht neben dem Knopf
    ein roter Hinweis, und die Spalte „Auf Lager“ zeigt den gedeckten Teil
    rot. Ältere Scans ohne gespeicherte Rohstoffe nennen fehlende
    Eigenbau-Bauteile und bitten um einen neuen Scan. Erfolg oder Fehler des
    Kopierens wird angezeigt.
  - Hinweise zum Eigenbau-Stand und zum Bauplankauf.
- **Gespeicherte Rohstoffe:** Je Eigenbau-Bauteil speichert der Scan die
  gekauften Rohstoffe seines Bauzweigs (Typ und Menge), die Namen einmal je
  Scan. Daraus entsteht die Einkaufsliste.
- **Grenzen:** Gerundet wird je Zwischenprodukt über die ganze Menge, ohne
  Jobaufteilung. Gleiche Zwischenprodukte verschiedener Zweige werden nicht
  zusammengelegt, Lagerbestand zählt nur für die direkten Eingangsstoffe, und
  Bauplankosten der Zwischenprodukte sind nicht enthalten.
- **Ältere Scans** ohne diese Schätzung rechnen weiter mit Kaufpreisen und
  zeigen den Hinweis, den Scan zu aktualisieren. Ausgeschaltet gilt die
  bisherige Rechnung mit gekauften Eingangsstoffen. Ein Zahlenvergleich ist daher nur bei
gleicher Charge, ME/TE, Materialquelle, Blueprintkosten, Markttiefe und Route
gleichartig. Der Hammer neben dem Produktnamen übergibt Runs, tatsächliche
Ausgabemenge, ME und TE unverändert und nennt diese Annahmen im Planner sichtbar.

Optional kann in **Data & Settings → Industrie** der Vergleich mit
komprimierten Erzen aktiviert werden. Dafür lassen sich mehrere Refining-
Strukturen in unterschiedlichen Systemen hinterlegen. Jede verwendbare Anlage
benötigt einen aufgelösten Refining-Service, eine vom aktiven SDE abgeleitete
Erzausbeute und eine bestätigte Refining-Gebühr. Für alle Spielerstrukturen
(Upwell-Strukturen und eigene Strukturtypen) gilt ein leeres Gebührenfeld als
Standard-Servicegebühr von 1 %. Das Feld zeigt dann „Standard 1 %“, und ein
eingetragener Wert hat immer Vorrang. Nur bei NPC-Stationen bedeutet ein leeres
Gebührenfeld unbekannt. 0 % gilt nur als ausdrücklich bestätigte gebührenfreie
Anlage. Pro Anlage kann ein Charakter fest zugeordnet werden. Ohne feste
Zuordnung verwendet der Planner für jedes Erz den verbundenen Charakter mit
der höchsten vollständigen Ausbeute aus **Reprocessing**, **Reprocessing
Efficiency**, dem erzspezifischen **Processing**-Skill und seinem in diesem
Anlagenprofil gewählten Refining-Implantat. Pro Charakter kann ausdrücklich
kein Implantat oder ein **Zainou 'Beancounter' Reprocessing RX-801**, **RX-802**
beziehungsweise **RX-804** mit 1 %, 2 % oder 4 % Ertragsbonus gewählt werden.
Die exakte Implantatbezeichnung bleibt als EVE-Gegenstandsname kopierbar.
Diese Auswahl ist ausdrücklich eine theoretische Planannahme für die jeweilige
Anlage. Sie wird nicht aus dem aktuell aktiven Klon über ESI übernommen und
kann vor einer geplanten Klonumstellung eingestellt werden, ohne einen Wechsel
in EVE durchzuführen. Im Einstellungsbildschirm steht sie direkt neben dem
jeweiligen vorgesehenen Refiner.
Ältere Anlagenprofile ohne diese Auswahl werden als **kein Implantat** gelesen.
Verbotene oder
nicht verfügbare Skilldaten werden nicht als Skillstufe 0 ausgegeben;
beibehaltene teilweise oder veraltete Snapshots bleiben sichtbar.

Die Industrieeinstellungen zeigen für jede grundsätzlich relevante Refining-
Anlage getrennt, ob Refining-Service, Erzausbeute oder bestätigte Gebühr fehlen.
Damit ist insbesondere eine NPC-Station mit bekannter Ausbeute, aber leerem
Gebührenfeld ausdrücklich **unvollständig** und nicht scheinbar
unberücksichtigt. Änderungen an Anlage, Charakter oder Gebühr
werden bei der nächsten Planner-Berechnung verwendet; ein bereits angezeigter
Plan wird nicht still im Hintergrund umgeschrieben.

Zusätzlich nennt die Anlage die tatsächlich gewählte Ertragsquelle, deren
Ausbeute nach Sicherheitsraum-Multiplikator, den separaten Strukturbonus und
die daraus entstehende Grundausbeute vor dem Charakter. Wird bei einer Tatara
nur der Reprocessing-Service wirksam, weist die Oberfläche ausdrücklich auf
das fehlende stärkere kompatible Reprocessing-Rig hin. Ein **Standup L-Set
Reprocessing Monitor II** wird nur gerechnet, wenn es im Anlagenprofil
tatsächlich hinterlegt ist; ESI liefert keinen verlässlichen Nachweis der
eingebauten Rigs einer fremden Player Structure.

Die Anlagenbasis folgt der Upwell-Reprocessing-Formel und den Einheiten des
aktiven CCP-SDE. Zuerst wird das bessere Ergebnis aus dem
Reprocessing-Service und einem zur Materialart und Strukturgröße passenden Rig
gebildet. Der Rig-Wert aus Dogma-Attribut 717 enthält dabei bereits die
vollständige Basis, beispielsweise 0,53 für ein T2-Rig. Nur ein passendes Rig
erhält zusätzlich den Sicherheitsraummultiplikator. Danach werden der
Strukturbonus aus Dogma-Attribut 2722 – aktuell 2 % für Athanor beziehungsweise
5,5 % für Tatara –, die drei Charakter-Skillfaktoren und das gewählte
theoretische Implantat jeweils multiplikativ angewendet. Die allgemeinen
L-Set- und XL-Set-Reprocessing-Monitore gelten für Asteroiderz, Monderz und Eis;
die spezialisierten M-Set-Rigs nur für ihre jeweilige Materialart. Fehlende
oder nicht passende Daten werden nicht durch angenommene Boni ersetzt.

Der Planner berechnet zuerst weiterhin den vollständigen Mineralbedarf. Für
dessen ungedeckten Einkauf prüft er veröffentlichte komprimierte Erze aus dem
aktiven SDE-`typeMaterials`-Katalog gegen die vollständige Markttiefe am Main
Hub. Verglichen werden der direkte Mineraleinkauf und -transport mit
Erzeinkauf, Transport zur gewählten Refining-Anlage, skillabhängiger
Mineralausbeute und bestätigter Refining-Gebühr. Den Transport bewertet der
Planner bereits bei der Auswahl jedes Erzes am gemeinsamen Lieferpaket
Main Hub → Home Hub: Maßgeblich ist, wie sich die Transportkosten aller
verbleibenden Direktkäufe zusammen mit den bereits gewählten Erzen nach
Vertragsaufteilung bzw. Flugzahl ändern. Ein separater Einzeltransport je Erz
wird nicht angesetzt. Reicht die Markttiefe am
Main Hub für eine vollständige Deckung durch ein Erz nicht aus, kauft der
Planner die dort tatsächlich angebotenen ganzen Chargen. Den Rest decken
weitere Erze oder der direkte Mineralkauf. Der Hinweis
`refining.ore-depth-limited` nennt die betroffenen Erze. Anschließend werden
beide vollständigen Wege nochmals mit der tatsächlichen Vertragsaufteilung bzw.
Flugzahl bewertet. Nur ein positiver vollständiger Kostenvorteil
ersetzt Mineralien durch Erz. Ist der Vergleich in **Data & Settings →
Industrie** ausgeschaltet, kommt aber ein komprimiertes Erz für die gelieferten
Mineralien in Frage, zeigt der Planner den Bereich **Compressed-Ore-Vergleich**
mit dem Hinweis, dass der Vergleich ausgeschaltet ist und die Mineralien direkt
geliefert werden (`refining.comparison-disabled`). Andernfalls bleiben Mineralmenge, Logistik und
Multibuy unverändert. Der Ergebnis-Snapshot weist Erz, Chargen, Anlage,
Sonnensystem, Refining-Charakter, Skillzustand, Ausbeute, Mineralausgabe,
Implantat, Gebühr, beide Gesamtwege und Ersparnis getrennt aus. Der
Implantatbonus multipliziert den bereits aus Anlage und Skills ermittelten
Ertrag. Im automatischen Modus kann deshalb ein Charakter mit besserer
Gesamtausbeute einschließlich Implantat gewinnen; eine feste Zuordnung bleibt
bewusst bestehen.
Der Refining-Bereich ist im Planner als kompakte Offenlegung standardmäßig
geschlossen. Seine Kopfzeile zeigt Anzahl der gewählten Erze und Ersparnis;
aufgeklappt trennt er die Anlagen-Grundausbeute von der Gesamtausbeute nach
Skills und geplantem Implantat.

Ergebnisse werden für den gemeinsam aufbereiteten Stapel abgerundet:
`floor(SDE-Ausgabe je Charge × ganze Chargen × Gesamtausbeute)`. Der Planner
wählt die kleinste ganze Chargenzahl, deren einmal gerundetes Gesamtergebnis den
Bedarf deckt. Er rundet nicht jede Charge einzeln ab. Die bestätigte
Refining-Gebühr wird auf den Adjusted-Price-Schätzwert aller tatsächlich
entstehenden Mineralien einschließlich unvermeidbarer Chargenüberschüsse
angewendet.

Jede konkrete Raffinerieausgabe speichert ihren aus dem aktiven SDE aufgelösten
EVE-Typnamen, die gesamte produzierte Menge, den in diesem Plan verwendeten
Anteil und den geplanten Lagerüberschuss. Dadurch bleiben auch Nebenprodukte
wie Scandium sichtbar und kopierbar, obwohl sie im ursprünglichen
Produktionsbedarf nicht vorkommen. Nur der benötigte Anteil deckt offene
Mineralpositionen. Der Rest wird als geplanter Lagerzugang ausgewiesen, verändert
aber weder den faktischen ESI-Lagerbestand noch andere Pläne. Er erzeugt keine
Wertgutschrift: Vollständiger Erzeinkauf, Transport und Refining-Gebühr bleiben
dem hergestellten Produkt zugeordnet. Kann der aktive SDE-Katalog einen
Ausgabetyp wider Erwarten nicht benennen, bleiben Type-ID und Menge mit einer
ausdrücklichen Warnung erhalten; sie werden nicht als null oder als erfundener
Name dargestellt.

Das verpackte Transportvolumen (SDE zuerst, öffentliches ESI-`packaged_volume`
für Lücken) wird dabei nicht nur für normale Materialpositionen, sondern auch
unmittelbar für jede geprüfte komprimierte Erzoption verwendet. Das SDE
bleibt für Chargengröße, Mineralausgabe und den
erzspezifischen Processing-Skill zuständig. Dadurch geht ein vorhandenes
autoritativeres Transportvolumen zwischen Marktladen und Ore-Vergleich nicht
verloren.

Die Funktion benötigt SDE-Katalogadapter 3. Ein zuvor aktivierter Katalog bleibt
für vorhandene Funktionen lesbar, enthält aber nicht automatisch die neue
`typeMaterials`-Tabelle. Vor dem ersten Refining-Vergleich ist deshalb der
sichere Neuimport desselben SDE-Builds oder die Installation eines neueren
Builds und anschließend der dokumentierte App-Neustart erforderlich.
Der Main-Hub-Chancen-Snapshot enthält alle vollständigen veröffentlichten
Manufacturing-Definitionen und Reaktionsformeln des aktiven SDE. Fertigung
verwendet die je Produktklasse konfigurierte Fertigungsanlage. Freighter und Jump
Freighter zählen dabei zu **Large** (Anlage und Rig-Boni wie Battleships); Capital
sind Carrier, Dreadnought, Force Auxiliary, Supercarrier, Titan und Capital
Industrial Ship. Ob ein gebautes Schiff selbst springt, entscheidet seine
Schiffsgruppe, nicht diese Produktklasse; ein gebauter Jump Freighter springt
weiterhin selbst. Reaktionen
verwenden ausschließlich die getrennt konfigurierte Reaktionsanlage, deren
Reaktions-Systemkostenindex sowie die gemeinsame Reaktionsrundung für Material,
Dauer und Installation. Der Produktfilter **Reaktionen** prüft die tatsächliche
SDE-Aktivität und nicht mehr den zufälligen Kategorie- oder Gruppennamen.

Reaktionen besitzen weder ME noch TE; beide Spalten zeigen deshalb **—** und
sind nicht editierbar. Blaupausenkosten betreffen nur Manufacturing-Runs und
werden Reaktionsformeln nie zugerechnet. Fehlt eine aktive
Verkaufsorder am exakten Main Hub, bleibt das vollständige Produkt als
Kandidatenzeile sichtbar. Erlös, Gewinn und davon abhängige Kennzahlen bleiben
dann mit konkreter Ursache unverfügbar, statt dass das Produkt aus dem Katalog
verschwindet. Ältere gespeicherte Chancen-Snapshots ohne Aktivitätskennzeichen
bleiben lesbar und gelten wie ihr damaliger Inhalt ausschließlich als
Manufacturing.

Der Chancen-Kern kann neben dem Main Hub auch Verkäufe am Home oder Coalition Hub
bewerten. Material kommt dabei immer vom Main Hub; Verkaufsmarkt, Bedarf,
Gebühren und Route stammen vom jeweiligen Hub. Es gibt drei Routen:

- **Main Hub:** Hin- und Rücktransport, wie bisher.
- **Home Hub:** nur der Hintransport zur Produktion, plus ein Weg zum Home Hub,
  falls die Produktion woanders liegt.
- **Coalition Hub:** wie Home Hub, zusätzlich der getrennt berechnete Transport
  Home → Coalition. Ist dieser unbekannt, bleibt der Gewinn unverfügbar.

Jede Rolle hat eigene Dateien (`market/home-hub-*.json`,
`market/coalition-hub-*.json`); die Main-Hub-Dateien heißen unverändert
`market/main-hub-*.json`.

Der **Home-Hub-Scan** läuft direkt im Anschluss an jeden Main-Hub-Scan,
gleichzeitig mit dem Coalition-Hub-Scan.

- **Gleiche Steuerung:** Er übernimmt damit dessen 6-Stunden-Wiederverwendung
  (mit dem einmaligen Lauf nach jedem Programmstart),
  die Freigabe nach dem Startablauf, die Abrufpriorität und den
  Planner-Vorrang. Ohne Main-Hub-Scan (kein Main Hub konfiguriert) gibt es
  auch keinen Home-Hub-Scan.
- **Marktdaten:**
  - NPC-Station: das öffentliche Regions-Orderbuch, gefiltert auf die exakte
    Station.
  - Player Structure: `/markets/structures/{id}/` mit dem Scope
    `esi-markets.structure_markets.v1`. Den Zugang liefern die beim Start
    oder vom Dashboard übergebenen Charakter-Autorisierungen; der
    Home-Hub-Händler hat Vorrang.
- **Bedarf:** Ein eigener Bedarfsledger zählt nur die exakte Home-Location.
- **Rechnung:** Material wird zu Main-Hub-Preisen bewertet, Verkauf und
  Gebühren kommen aus dem Home-Hub-Händlerprofil.
- **Speicherung:** `market/home-hub-*.json`.
- **Sonderfälle:**
  - Home = Main: Es läuft kein zweiter Scan, die Main-Hub-Daten gelten.
  - Fehlende Autorisierung, fehlender Scope, verweigerter ACL-Zugriff oder ein
    unvollständiger Ort bleiben sichtbar unverfügbar. Ein vorhandener Stand
    bleibt als veraltet erhalten.
  - Ein Home-Hub-Fehler verändert die Main-Hub-Ergebnisse nicht.

Die Seitenleisten-Karte **Automatic data** zeigt den Stand in der Zeile
**Home-Hub-Markt**.

Unter **Hub-Chancen** wählt **Home** den Verkauf am eigenen Standort.

- **Oberfläche:** dieselbe wie bei den Main-Hub-Chancen, mit Filtern, Spalten,
  Runs/ME/TE, Favoriten und Planer-Übergabe über den Hammer.
- **Daten:** der gespeicherte Home-Hub-Scan.
- **Logistik:** nur der Hintransport vom Main Hub zur Produktion, ohne Rückweg
  zum Main Hub. Er folgt der Regel der Etappe Main → Home (JF-Service-Route
  oder eigener Jump Freighter). Liegt der Produktionsort nicht am Home Hub,
  rechnet die Zeile keinen weiteren Transport und nennt die abweichende Anlage
  in einem Hinweis. Main-Hub-Chancen rechnen Hin- und Rückweg mit den Etappen
  Main → Home und Home → Main.
- **Gespeicherte Filter:** eigene Schlüssel
  (`market-opportunities.home.…`, `manufacturing-opportunity.home.…`).
  Suche, Kategorie, Gruppe, Ergebniswert, Produktarten, Produktionsklassen,
  Mindest-Tagesbedarf, Mindestwerte (ROI, ISK/h, Gewinn bzw. tägliches
  Gewinnpotenzial samt Umschalter), Blaupausenfilter, Materialbudget und
  Aufklappzustände sind
  dadurch vom Main Hub getrennt. Favoriten, Zwischenprodukte selbst bauen und
  der Corporation-Hangar-Schalter gelten für beide Hubs gemeinsam.
- **Texte:** Kopfzeile, Leerzustand, Fortschritt, Markt- und
  Bedarfsgrundlage sowie Verkaufswarnungen nennen den Home Hub. Warnungen zu
  Materialkäufen nennen weiter den Main Hub, weil dort eingekauft wird.
- **Aktualisieren** startet den gemeinsamen Main- und Home-Hub-Scan.
- Der Hammer übergibt zusätzlich den Zielmarkt „Home Hub“; der
  Planner wählt ihn als Zielmarkt vor.
- **Leerzustände:**
  - Ohne Home Hub erscheint ein Hinweis mit Sprung in die Markteinstellungen.
  - Bei Home = Main erscheint ein Hinweis mit Sprung zu den Main-Hub-Chancen.
  - Bei unvollständigem Ort erscheint ein Hinweis auf erneute Auswahl.
  - Ohne bisherigen Scan nennt die Ansicht den nächsten automatischen Lauf.

Der **Coalition-Hub-Scan** läuft im selben Main-Hub-Scan gleichzeitig mit dem
Home Hub, mit denselben Regeln (Eigentümerentscheid 05.11.2026, siehe
[DECISIONS](Documentation/Consolidation/DECISIONS.md)). Vom Home Hub braucht er
nur dessen Konfiguration als Startpunkt des Transports, nicht dessen Ergebnis;
jede Rolle hat eigenen Zustand und eigene Dateien. Ein Abbruch beendet beide.

- **Markt:** Structure-Markt mit Charakter-Lease; der Coalition-Händler hat
  Vorrang.
- **Bedarf und Speicher:** eigener Bedarfsledger und eigener Snapshot unter
  `market/coalition-hub-*.json`.
- **Rechnung:** Material zu Main-Hub-Preisen, Verkauf und Gebühren aus dem
  Coalition-Händlerprofil.
- **Kein eigener Scan:** Ist der Coalition Hub gleich dem Main oder dem Home
  Hub, läuft kein zweiter Scan.
- **Transport Home → Coalition:** Wie im Planner gilt für jede Zeile die
  Regel der Etappe Home → Coalition aus der
  [Streckenübersicht](#logistik-strecken-services-und-eigene-sprünge):
  - **JF-Service-Route:** die günstigste passende
    [JF-Service-Route](#jf-service-routen) mit Mindestpreis und Rush nach der
    Vorgabe der Logistikeinstellungen.
  - **Eigener Jump Freighter:** ein Frachtflug mit der automatischen
    DOTLAN-Route des konfigurierten Rumpfs und Piloten und den
    Isotopenpreisen des Main Hubs.
  - Die Grundlage wird im Snapshot gespeichert, die Kosten entstehen je Zeile aus
    Menge und Erlös.
- **Wann der Transport unverfügbar bleibt:**
  - kein Home Hub,
  - Hauptschalter „Transportkosten in Berechnungen einbeziehen“ aus,
  - keine passende Service-Route und kein eigener Jump Freighter,
  - fehlende DOTLAN-Route, fehlender Pilot oder fehlender Isotopenpreis.

  Der Gewinn ist dann ebenfalls nicht verfügbar und wird nie 0.
- **Capitals:** Sie dürfen am Coalition Hub verkauft werden. Ein selbstspringendes
  Capital wird in der Chancenliste unabhängig von der Streckenregel nicht
  gerechnet: Transport und Gewinn bleiben mit dem Hinweis unverfügbar, dass
  Route und Treibstoff je Rumpf der Planer rechnet.
- **Fehler:** Fehlender Scope oder ACL-Zugriff bleibt sichtbar unverfügbar und
  verändert weder Main- noch Home-Ergebnisse.
- **Strukturmärkte (Home und Coalition):** Ist der Hub eine Spielerstruktur,
  lädt jeder Scan, auch der automatische beim Start, das **vollständige**
  Orderbuch der Struktur.
  - Bedarfsledger, Marktbestand-Historie und Marktübersicht erfassen damit alle
    dort gelisteten Items, nicht nur Fertigungsprodukte. Das ist die
    Grundlage für den Bereich Handel.
  - Die Chancenanalyse erhält das Orderbuch weiterhin auf die
    Fertigungsprodukte beschränkt; ihre Ergebnisse und Abdeckungszahlen bleiben
    unverändert.
  - Die bisherige Bedarfshistorie der Produkte läuft weiter. Neu erfasste Items
    starten ohne Historie und zeigen keinen Tagesbedarf, bis zwei Scans im
    Abstand von mindestens 30 Minuten vorliegen.
  - Der Scan dauert dadurch länger, und die Bedarfsdatei wird größer
    (Eigentümerentscheid 22.10.2026).
- **Marktübersicht:** Sie enthält je Item neben dem besten Sell- und Buy-Preis
  auch die Stückzahl, die genau zu diesem Bestpreis gelistet ist (Ordertiefe).
  Ältere gespeicherte Übersichten ohne diese Angabe bleiben lesbar; die Tiefe
  ist dort unbekannt, nicht 0.

Die Karte **Automatic data** zeigt dazu die Zeile **Coalition-Hub-Markt**.

Unter **Hub-Chancen** wählt **Coalition** den Verkauf am Koalitionsstandort.

- **Grundlage:** dieselbe Oberfläche und Filterlogik, mit eigenen Schlüsseln
  (`market-opportunities.coalition.…`, `manufacturing-opportunity.coalition.…`).
- **Zusätzliche Spalte „Home → Coalition“:** Sie ist sortierbar; unbekannte
  Werte stehen aufsteigend am Ende. Der Betrag ist in den Kosten enthalten und
  wird nach Runs-Änderungen je Zeile neu berechnet.
- **Details:** Die Zeilendetails nennen den Betrag und, falls er unverfügbar
  ist, den konkreten Grund (zum Beispiel fehlende DOTLAN-Route, deaktivierte
  Logistik oder selbstspringendes Capital).
- **Texte:** Kopf- und Verkaufstexte nennen den Coalition Hub.
- Der Hammer übergibt den Zielmarkt „Coalition Hub“.
- **Leerzustände:**
  - kein Coalition Hub,
  - gleich Main Hub (mit Sprung zu den Main-Hub-Chancen),
  - gleich Home Hub (mit Sprung zu den Home-Hub-Chancen),
  - unvollständiger Ort,
  - noch kein Scan.

Alle drei Chancenansichten zeigen zusätzlich die sortierbaren Spalten
**Vertragspreis** und **Vertragsgewinn**.

- **Vertragspreis:** der niedrigste Stückpreis eines vergleichbaren
  öffentlichen Item-Exchange-Vertrags im lokalen Index. Es gilt dieselbe Regel
  wie beim Vertragshandel im Planner: genau der Produkttyp, eine
  Angebotsposition, keine Gegenposition, positiver Preis, Bündel
  ausgeschlossen, gesucht im gesamten importierten Universum, höchstens 500
  Angebote je Typ.
- **Vertragsgewinn:** Vertragspreis × Ausgabe, abzüglich des bestätigten
  Vertragsgebührensatzes des angezeigten Hubs und der Gesamtkosten.
  Marktsteuer und Brokergebühr entfallen. Fehlt ein bestätigter Satz, gelten
  Gewinn und ROI ausdrücklich „vor Vertragsgebühr“.
- **Zeilendetails:** Sie zeigen Vertragspreis, -erlös, -gebühr, -gewinn und
  -ROI sowie Hinweise zu fehlendem Angebot, vorläufigem Index oder fehlendem
  Satz.
- **Vorläufige Werte:** Solange der Index unvollständig ist, sind die Werte
  vorläufig und mit „≈“ markiert. Die Farbe zeigt nur das Vorzeichen:
  Vertragsgewinn grün mit „+“ ist ein Gewinn, rot mit „−“ ein Verlust; der
  Vertragspreis ist neutral. Der Mouse-Over einer Zelle nennt Vorzeichen,
  vorläufigen Index und fehlenden Gebührensatz.
- **Kein Angebot:** Der Wert bleibt unverfügbar, nie 0.
- **Sortierung:** Unbekannte Werte stehen aufsteigend nach den bekannten.
- **Datenquelle:** nur der lokale Vertragsindex, ohne ESI-Abruf, begrenzt auf
  die gewählten **Vertragsregionen** (Standard: gesamtes Universum). Gelesen
  wird gebündelt für die Typen des angezeigten Scans; ein gleicher Typsatz wird
  bei unveränderter Regionsauswahl fünf Minuten wiederverwendet, eine geänderte
  Auswahl lädt die Vertragspreise sofort neu.

Der tägliche Chancenwert ist `Gewinn je Einheit × beobachteter Tagesbedarf`.
Damit sind beispielsweise 1.000 Einheiten pro Tag mit 1 Million ISK Gewinn je
Einheit wirtschaftlich gleichrangig zu einer Einheit pro Tag mit 1 Milliarde
ISK Gewinn. Der Wert ist eine Vergleichskennzahl und keine Verkaufsgarantie.
Der Hammer neben dem Produktnamen öffnet den etablierten Planner und hängt die konkrete
Chancencharge mit Produktname, tatsächlicher Ausgabemenge und Runs an dessen
Eingabe an. Manufacturing-Zeilen übergeben zusätzlich ME/TE; bei Reaktionen
sind diese Werte nicht anwendbar. Die Chancenansicht besitzt dafür keinen eigenen Produktionsbaum,
kein Lager-Unterfenster und keine Untermenüs für Main Hub, Einkaufsliste oder
Kostendetails mehr. Marktchancen bleiben Analyse und Ranking; konkrete
Build/Buy-, Lager-, Einkaufs- und Bauplanentscheidungen gehören zum Planner.

Die frühere Aufteilung in **Einfaches Profil**, **Kostenschema** und
**Erweiterte Filter** ist innerhalb dieses bestehenden Menübereichs durch eine
gemeinsame, standardmäßig geöffnete Fläche **Filter** ersetzt. Ihre Karten
stehen in allen drei Hub-Chancen in vier Spalten (Eigentümerentscheidung
28.11.2026): **Produkte** über **Produktionsklasse**, **Katalog** über
**Ergebnis**, **Mindestwerte** sowie **Kosten und Budget** über **Favoriten**.
Produktarten stehen in drei Spalten zu je vier Zeilen. Ist das Fenster für vier
Spalten zu schmal, verteilt sich das Raster in unveränderter Reihenfolge auf
möglichst wenige, gleichmäßig gefüllte Zeilen (etwa 2 + 2) oder untereinander;
jede Zeile füllt die volle Breite, und die Karten einer Zeile enden auf
derselben Höhe. Die Zielstückzahl ist keine separate Szenariokarte mehr,
sondern ein kompaktes Feld direkt am Kalkulator.

Die Karten enthalten nur Bedienelemente und Warnungen zum aktuellen Datenstand:
unvollständige Produktionsklassen, nicht geladene Bauplanquellen, ein für
Zwischenprodukte nötiger neuer Scan und ein ungültiger ISK-Betrag. Gelbe
Warnungen öffnen weiterhin eine konkrete Ursachen- und Handlungserklärung.
Alle Erklärungen zu Datenquelle, UND-/ODER-Verknüpfung, unbekannten Zuständen,
lokaler Filterwirkung und Kostenfolgen stehen im Overlay **So wirken die
Filter**, das die gleichnamige Schaltfläche links neben **Update** öffnet. Es
dunkelt die Arbeitsfläche ab, zeigt je Karte in Kartenreihenfolge eine
markierbare Erklärung samt der einzelnen Schalter und schließt mit ✕, Esc oder
einem Klick daneben. Hoverhilfen an Karten und Bedienelementen bleiben
ergänzend.

Die Fläche kann als Ganzes eingeklappt werden; Filterzustände, Favoriten,
Kostenwerte und die fachliche Berechnung bleiben unverändert erhalten.

Die Datengrundlage steht ebenfalls in einem Overlay (Eigentümerentscheidung
29.11.2026): Die Schaltfläche **Datengrundlage** rechts neben **So wirken die
Filter** öffnet **Datengrundlage und Erklärungen** im selben Stil. Es zeigt
Hub und Produktionsort (kopierbar), die Abdeckung des Scans, die allgemeinen
Hinweise zum Scan und die Erläuterungen zu Kandidaten, Planner-Übergabe und
Tagesbedarf. Ohne gespeicherten Scan ist die Schaltfläche ausgegraut. Der Stand
des Scans steht als **Aktualisiert …** dauerhaft im Seitenkopf unter dem
Schalter für automatische Aktualisierungen. Allgemeine Hinweise sind Hinweise
der Stufe „Information“ (etwa Tagesbedarf als Untergrenze) und die feste Regel
zu den Blaupausenkosten. Alle übrigen Scan-Warnungen, unaufgelöste
Produktionsorte und Nachfragefehler bleiben in einer schmalen Warnfläche über
dem Kalkulator immer sichtbar; ohne solche Warnungen entfällt die Fläche. Die
sortierbaren Kennzahlen erklären weiterhin ihre Quelle und
Formel, insbesondere Gesamtkosten, Bruttoerlös, Verkaufssteuer, Brokergebühr,
Gewinn, tägliches Gewinnpotenzial, ROI, ISK/h und ISK/m³.

**Charakter je Produkt, Charaktere und Implantate je Standort.** Schritt 3 zeigt vor dem Berechnen eine Tabelle mit einer Zeile je Produkt: Einheiten, Produktionsort und Charakter. Dessen Skills und seine Implantate an diesem Standort bestimmen die Jobdauer; die Charakterwahl ändert die Kosten nicht, ein Wechsel macht den Plan veraltet. Die Wahl wird je Produktname gemerkt und überlebt auch **Planer zurücksetzen**.

Je Standort legt man unter Daten & Einstellungen → Industrieeinstellungen die Charaktere je Tätigkeit fest, und zwar nur für Tätigkeiten, die der Standort kann: **Produzenten** für Fertigung, **Reaktions-Charaktere** und **Charaktere für Kopieren und Forschung**. Ein Tatara nur mit Reaktionen zeigt also nur die Reaktions-Charaktere. Nur die Festgelegten stehen für dort gebaute Produkte zur Wahl, ohne Auswahl stehen alle zur Wahl. Vorausgewählt sind die gemerkte Wahl, sonst der erste für Industrie aktivierte Charakter der Liste, sonst der erste der Liste.

Zwischenprodukte folgen dem Charakter ihres Endprodukts, bei gemeinsamen Bauteilen dem der obersten Zeile. Ist dieser für den Standort und die Tätigkeit des Auftrags nicht festgelegt, gilt der alphabetisch erste dort festgelegte Charakter. Das gilt ebenso für vorgeschaltete Wissenschaftsjobs an ihrem Standort. Schritt 7 nennt den Charakter je Auftrag.

Implantate stellt man in derselben Liste je Charakter, Standort und Tätigkeit ein, je Slot eines: BX bei Produzenten, SC, RR und MY bei Kopieren und Forschung. Die Auswahl erscheint bei festgelegten Charakteren und, solange niemand festgelegt ist, bei allen. Sie sind eine Planungsannahme und werden nicht aus dem aktuellen Klon oder ESI gelesen. Die SDE enthält kein Implantat, das Reaktionen verkürzt, deshalb steht dort nur ein Hinweis. Früher je Charakter gespeicherte Implantate und Produzenten werden beim Laden an die passenden Standorte übernommen. Alle Boni werden multipliziert und zählen die aktiven Skillstufen:

| Tätigkeit | Faktoren je Stufe |
| --- | --- |
| Fertigung | Industry 4 %, Advanced Industry 3 %, jeder vom Blueprint verlangte Science-Skill 1 % (Mutagenic Stabilization 2 %), BX-Implantat |
| Reaktion | Reactions 4 % |
| Kopieren | Science 5 %, Advanced Industry 3 %, SC-Implantat |
| TE-Forschung | Research 5 %, Advanced Industry 3 %, RR-Implantat |
| ME-Forschung | Metallurgy 5 %, Advanced Industry 3 %, MY-Implantat |
| Invention | Advanced Industry 3 % |

Sind an einem Standort Charaktere festgelegt, laufen seine Aufträge im Zeitplan nur in deren Slots, und auch die Aufteilung in Teilaufträge zählt nur diese Slots. Dadurch kann sich die Aufteilung und mit ihr die Rundung von Material und Kosten ändern. Ohne Festlegung gelten die Slots aller aktivierten Charaktere. Hat keiner der Festgelegten einen passenden Slot, nennt eine Warnung den Standort und die voraussichtliche Dauer bleibt nicht verfügbar. Sind die Skills eines Charakters nicht verfügbar, zählen nur die Implantate und eine Warnung nennt das. Ältere Pläne rechnen bis zur nächsten Berechnung ohne Skills.

**Auftragsdauer und Industrie-Charaktere.** Der Planner weist zwei Zeiten aus:
Der **Gesamte Auftragszeitaufwand** addiert die Dauer aller Aufträge. Die
**Voraussichtliche Auftragsdauer** teilt die Aufträge zunächst auf und verteilt
dann alle Teilaufträge gleichzeitig auf die verfügbaren Fertigungs- und
Reaktions-Slots. Reaktionen und Fertigung von Teilen mit gekauften oder
gelagerten Materialien laufen damit parallel ab Planbeginn.

Aufteilung (Industrieeinstellungen → **Job Mode, Slots & Account**):

- **Fertigung** nutzt das Tage-Fenster. Ein Auftrag bis „Don't split jobs
  shorter than“ (Standard 1 Tag) bleibt ganz. Ein längerer Auftrag wird so
  geteilt, dass kein Teil „No jobs longer than“ (Standard 3 Tage) überschreitet,
  und darüber hinaus auf freie passende Slots verteilt, solange jeder Teil
  mindestens die Mindestdauer behält. Beide Grenzen werden in ganzen Runs
  geprüft: Kein Teil wird durch Rundung kürzer als die Mindestdauer oder
  (über einen Run hinaus) länger als die Höchstdauer (6 Runs à 20 Std. →
  3 × 2 statt 2, 2, 1, 1). Ein einzelner Run, der länger als die
  Höchstdauer ist, bleibt ein längerer Auftrag. Widersprechen sich Minimum und
  Maximum, gilt das Maximum.
- **Aufteilung je Plan abschaltbar.** In der **Bauauftragsliste** des Planners
  steuern zwei Schalter getrennt, ob die Aufträge des Zielprodukts und der
  Zwischenprodukte nach diesen Regeln geteilt werden (Standard: beide an). Ist
  ein Schalter aus, wird diese Stufe gar nicht geteilt: Das Zielprodukt behält
  einen Auftrag je Planzeile (12 + 6 + 6 Runs → 12, 6, 6), Zwischenprodukte
  einen Auftrag je Produkt; Höchstdauer, Slot-Verteilung und Reaktionsstapel
  gelten dann für diese Stufe nicht. Von einer BPO/BPC gedeckte Runs bleiben
  eigene Aufträge (eine 12er-Zeile mit BPCs über 4 und 2 Runs → 4, 2 und 6).
  Eine Änderung wirkt bei der nächsten Berechnung. Die Wahl wird im Planer-Entwurf
  und im gespeicherten Plan abgelegt; die historische Ansicht zeigt sie
  schreibgeschützt. Pläne ohne gespeicherte Wahl gelten als „beide an“.
- Bei aktiver Aufteilung werden mehrere Planzeilen desselben Endprodukts vor dem Teilen zu einem
  Auftrag zusammengefasst, sofern Bauplan, ME, TE und Anlage übereinstimmen
  (12 + 6 + 6 Runs → ein Auftrag mit 24 Runs, einmal geteilt). Aufträge an
  einer konkreten BPO/BPC bleiben getrennt.
- **Reaktionen** laufen in Stapeln von mindestens „Reaktions-Runs je Auftrag“
  (Standard 100 Runs, etwa 5–6 Tage). Ein Rest verlängert die Stapel
  gleichmäßig, statt einen kurzen Stapel zu erzeugen (250 Runs → 2 × 125,
  120 Runs → 1 × 120). Mit 0 Runs gilt auch für Reaktionen das Tage-Fenster.
- Runs werden gleichmäßig verteilt, frühere Teile erhalten die Zusatz-Runs; je
  Auftrag höchstens 500 Teile.
- Aufträge, die an eine ausgewählte BPO oder BPC gebunden sind, bleiben ganz.
  Geteilt werden nur Aufträge ohne konkreten Bauplan; das setzt voraus, dass
  genügend Kopien vorhanden oder gekauft sind.

**Bauauftragsliste und Materialrundung.** Die Teilaufträge sind die echten
Aufträge des Plans. Nach dem Aufbau des Produktionsbaums bildet der Planner je
hergestelltem Produkt den Gesamtbedarf über alle Zweige, teilt den Auftrag nach
den obigen Regeln und rundet jeden Input je Teilauftrag, wie EVE es je
installiertem Job tut (Fertigung: ME und Struktur-Multiplikator, mindestens ein
Stück je Run; Reaktionen: Struktur-Multiplikator). Produkte werden nach allen
ihren Verbrauchern berechnet, sodass Rundungsänderungen an die Vorprodukte
weitergegeben werden. Lagerbestand, Einkaufsliste, Herstellungsmengen, Kosten,
Installationskosten und Bauauftragsliste verwenden diese Werte; die
Bauauftragsliste zeigt je Teil „Auftrag k von n“ und die Dauer. Der
Produktionsbaum zeigt weiter den Bedarf je Zweig.

Abhängigkeiten: EVE verbraucht Materialien beim Start. Ein Teilauftrag wartet
deshalb nur auf seinen **Anteil** an im Plan selbst hergestellten Vorprodukten:
Ein Teil, der den Anteil f der Runs seines Produkts abschließt, wartet auf die
Teile des Vorprodukts bis zum Anteil f von dessen Runs. Sobald die ersten
Reaktionsstapel fertig sind, kann so die erste Komponente beginnen.
Gekaufte und gelagerte Materialien sowie vorhandene oder gekaufte BPCs stehen
sofort bereit. Vergeben wird deterministisch nach frühestmöglichem Start, dann
nach längstem verbleibendem kritischem Pfad.

Unter der Dauer nennt der Planner Slot-Quelle, Slot-Zahlen und die verwendete
Aufteilung. Die Aufklappliste **Zeitplan** zeigt jeden eingeplanten Teilauftrag
mit Produkt, Tätigkeit, Runs, Teil, Start, Ende und Dauer (Abstände ab
Planbeginn); alle Spalten sind sortierbar, Standard ist der Start.

Die Slots kommen aus **Industrieeinstellungen → Industrie-Charaktere**. Für jeden
verbundenen Charakter wird festgelegt, ob er für die Industrie verwendet wird,
welche Tätigkeiten er übernehmen darf (Fertigung, Reaktionen, Kopieren,
Forschung, Invention) und optional eine Slot-Grenze je Slot-Art. Das
Skill-Maximum ergibt sich aus den synchronisierten aktiven Skillstufen:
Fertigung 1 + Mass Production + Advanced Mass Production, Wissenschaft
1 + Laboratory Operation + Advanced Laboratory Operation (gemeinsam für Kopieren,
Forschung und Invention), Reaktionen 1 + Mass Reactions + Advanced Mass
Reactions, ohne den Skill Reactions jedoch 0. Wirksam ist das Minimum aus
Skill-Maximum und Grenze; eine leere Grenze bedeutet Skill-Maximum. Sind die
Skills eines Charakters nicht verfügbar, zählt nur eine ausdrücklich
eingetragene Grenze (mit Warnung), sonst trägt er keine Slots bei. Solange kein
Charakter freigegeben ist, rechnet der Planner mit genau einem Slot je
Tätigkeitsbereich (Fertigung, Reaktionen, Wissenschaft) und nennt das unter der
Dauer. Manuelle Slot-Zahlen gibt es nicht mehr; früher gespeicherte Werte
bleiben im Datenformat erhalten, werden aber nicht verwendet. Darf kein
freigegebener Charakter eine benötigte Tätigkeit ausführen, bleibt die
Auftragsdauer ausdrücklich **Nicht verfügbar**. Pläne, die vor dieser Rechnung
gespeichert wurden, zeigen ihre damals berechnete Dauer unverändert und keinen
Zeitplan.

Die Warnungsliste des Planners zeigt nur entscheidende Meldungen: blockierende
Warnungen zuerst, danach Warnungen mit Einfluss auf Ergebnis oder Handlung.
Warnungen stehen in der App-Sprache; EVE- und Fachbegriffe bleiben englisch. Pläne
von vor der Umstellung zeigen Warnungen mit Werten bis zur nächsten Berechnung
englisch. Die Warnung zum unvollständigen Public-Contracts-Index erscheint nur, wenn
ein gewählter Verkauf ein Vertragsverkauf ist. Die Warnung zu einem Produkt, das nicht
in einen Transportvertrag passt, erscheint nur, wenn sein gewählter Verkauf diesen
manuellen Transport braucht; bei Materialien erscheint sie immer. Der Verkauf ohne
Warnung ändert sich dadurch nicht, betroffene Werte tragen weiter „~“.
Reine Informationshinweise (zum Beispiel nicht baubare Fuel Blocks aus der
Produktionssperrliste, die Makespan-Schätzung aus Slotzahlen oder eigene Blueprints
mit 0 ISK) werden dort nicht angezeigt; gleichlautende Meldungen mehrerer
Planungsstufen erscheinen einmal. Meldungen zu fehlenden Blueprint-Runs und zu
Items, die für einen Transportvertrag zu groß sind, nennen den Blueprint- bzw.
Itemnamen statt einer Typ-ID; nur ein nicht auflösbarer Name bleibt ausdrücklich
als unaufgelöster Typ mit ID sichtbar. Die Meldungstexte sind englisch.

Im Planner ist die Blueprintquelle jedes tatsächlich gebauten Knotens
kostenwirksam. Eine vorhandene BPO, für die kein Betrag eingetragen ist, zählt
mit **0 ISK**; ein Hinweis nennt, wie viele Blueprints so eingerechnet sind.
Eine eigene BPC ohne eingetragenen Betrag wird je verbrauchtem Run bewertet
(Eigentümerentscheidung 20.10.2026):
1. günstigster Preis je Run öffentlicher Einzel-BPC-Verträge am Main Hub mit
   mindestens gleichem ME und TE,
2. sonst geschätzte Herstellungskosten: bei T1-Kopien die Kopierauftragskosten
   (geschätzter Itemwert des Produkts aus ME0-Materialien zu Adjusted Prices
   × 2 % × Gebührenfaktor der konfigurierten Kopieranlage), bei erfundenen
   Kopien die erwarteten Inventionskosten je Run: (Kopierkosten eines T1-Runs +
   Datacores + Decryptor zu Main-Hub-Kaufpreisen + Inventionsgebühr, Itemwert des
   T2-Produkts × 2 % × Gebührenfaktor der Inventionsanlage) ÷ (Erfolgschance ×
   Runs je Erfolg). Der Decryptor wird aus ME/TE (Basis ME 2/TE 4) und, bei
   unbenutzten Kopien, den Runs abgeleitet; passen mehrere Decryptoren (z. B.
Parity und Optimized Attainment nach verbrauchten Runs), gilt der Mittelwert
ihrer erwarteten Inventionskosten; die Erfolgschance nutzt die
   höchsten trainierten Skills aller synchronisierten Charaktere,
3. sonst 0 ISK.
Die Herkunft steht in den BPC/BPO-Details; Schätzungen sind als solche
gekennzeichnet. Ohne konfigurierte Kopier- bzw. Inventionsanlage, Itemwerte,
Skills oder Marktpreise ist keine Schätzung möglich. Der Faktor 2 % für die
Inventionsgebühr ist im EVE University Wiki nur für Kopieren belegt und für
Invention eine Annahme. Ein eingetragener Erwerbs-, Aktivitätsbetrag oder eine Umlage
ersetzt diese 0 ISK. Kopieren, Invention, Loyalty-Store- und manuell externe BPCs
benötigen weiterhin einen ausdrücklichen Betrag; gekaufte BPOs folgen der
BPC-Vertragsbewertung weiter unten. Beim Kauf über
öffentliche Verträge werden nur aktive Item-Exchange-Verträge am exakten Main
Hub automatisch zugerechnet, wenn Preis, BPC-Kennung, Runs, ME und TE bekannt
sind und der Vertrag genau eine angebotene Blueprintposition ohne angeforderte
Gegenposition enthält. Mehrere eindeutig zurechenbare BPCs dürfen gemeinsam
alle benötigten Runs decken, erzeugen dabei jedoch immer getrennte Jobs. Als
BPC-Kosten gilt die konkrete Vertragsauswahl des Bauplan-Versorgungsplans, die
auch Runs und ME/TE der Jobs bestimmt: Jeder Vertrag zählt mit seinem vollen
Preis, auch wenn nur ein Teil seiner Runs gebraucht wird (Beispiel: 5 Runs aus
einer 3-Run-BPC und zwei von drei Runs einer weiteren 3-Run-BPC). Decken die
Verträge die benötigten Runs nicht vollständig, bleibt der Bauplan ungeklärt.
Ein angefragtes Endprodukt erscheint in der BPO/BPC-Auflösung immer als
Bauschritt, auch wenn für denselben Typ eine Kauf-Vorgabe besteht. Die
BPO/BPC-Auflösung des Planners verwendet genau die Bau-/Kaufvorgaben der
endgültigen Berechnung; Typen ohne eigene Vorgabe folgen der Planner-Regel
(bauen, wenn möglich, Blacklist beachtet), nicht der Kauf-/Bauempfehlung. Damit
stimmen Bauschritte und Run-Zahlen der Blueprint-Versorgung mit dem
berechneten Plan überein. Reicht ein vorab geplanter Versorgungsjob auf einem
Blueprint-Original (BPO) nicht für alle Runs, läuft der Rest auf demselben
Original weiter; nur endliche BPC-Runs können eine Fehlmenge erzeugen. Ein
BPO-Kaufpreis wird vollständig als Kapitalbedarf angezeigt. Eine noch zu
kaufende BPO (Markt oder Vertrag) ohne eingetragene Umlage wird mit den BPC-Runs
bewertet, die sie ersetzt: genutzte Runs × günstigster Preis pro Run eines
gleich- oder besserwertigen öffentlichen Einzel-BPC-Vertrags am Main Hub. Gibt
es keinen solchen Vertrag, zählt eine Markt-BPO einmal mit ihrem vollen Preis
der gewählten Sell Order am Main Hub (Eigentümerentscheidung 09.11.2026) und
eine Vertrags-BPO einmal mit dem vollen Preis des gewählten Vertrags
(Eigentümerentscheidung 29.11.2026). Eine eigene BPO ohne eingetragene
Kosten zählt weiterhin als 0 ISK. Bündel, Nullpreise und
alte Vertragszeilen ohne Runs/ME/TE bleiben ausdrücklich unkalkulierbar.

Eine Vertragszeile gilt als BPO, wenn ESI sie nicht als Kopie kennzeichnet,
keine Runs nennt und ME und TE angibt; ESI liefert Originale in dieser Form.
Die dokumentierte Angabe `runs = -1` zählt ebenfalls. Eine Blaupausen-Zeile
ohne Kopie-Kennzeichen, Runs, ME und TE bleibt ungeklärt. Dieselbe Erkennung
gilt im Planner, in den Hub-Chancen (Blaupausenfilter, BPO-Kauf) und
in der Ansicht der öffentlichen Verträge. Fehlt
bei irgendeinem produzierten Knoten eine Blueprintkostenquelle (zum Beispiel
gar kein Blueprint vorhanden), bleiben Gesamtkosten und Gewinn unverfügbar.
In diesem Fall zeigen auch die BPC/BPO-Karte, die Produktionszwischensumme und
alle Verkaufsszenarien „nicht verfügbar“ statt 0 ISK; die BPC/BPO-Details nennen
die Zahl der ungeklärten Bauplanquellen.
**Produktionskosten pro Einheit** sind die Produktionskosten inklusive Lieferung
Main Hub → Home Hub geteilt durch die erzeugten Endprodukteinheiten; sind diese
Gesamtkosten nicht verfügbar, ist auch der Wert pro Einheit nicht verfügbar.

Der öffentliche Vertragsindex übernimmt für Blueprintpositionen die von ESI
gelieferten Werte **Runs**, **ME**, **TE** und **BPC/BPO**. Neue
Detailimporte speichern diese Felder direkt. Ältere, bereits fertig indizierte
Vertragszeilen ohne diese Felder bleiben ausdrücklich unbekannt und werden
nicht gesammelt erneut bei ESI angefordert. Die frühere v1-Bestandsnachpflege,
die alle erkannten Blueprintverträge auf einmal in die normale Warteschlange
gestellt hatte, wird beim Öffnen einmalig zurückgenommen: Nur unberührte
Nachpflegeeinträge ohne Fehler und ohne neue Blueprintdetails kehren zu ihrem
letzten durchsuchbaren Zustand zurück. Bereits erfolgreich aktualisierte oder
wirklich fehlgeschlagene Verträge behalten ihren jeweiligen Zustand.

Die Chancenfilter bestehen aus zwei gleichzeitig anwendbaren
Mehrfachauswahlen. Innerhalb der Produktionsklassen können **Tech I**, **Tech
II**, **Tech III**, **Faction**, **Storyline** und **Sonstige / nicht
klassifiziert** gemeinsam gewählt werden; unabhängig davon lassen sich
Produktarten wie **Schiffe**, **Module**, **Rigs**, **Komponenten** oder
**Drohnen** kombinieren. Innerhalb einer Gruppe gilt ODER, zwischen
Produktionsklasse und Produktart gilt UND. Die Einstufung verwendet
ausschließlich `metaGroupID` und `techLevel` des aktiven SDE-Typdatensatzes.
Ein alter Katalog oder gespeicherter Scan ohne diese Felder bleibt ausdrücklich
nicht klassifiziert und wird nicht aus dem Namen geraten.

Die Main-Hub-Ansicht filtert derzeit bewusst weder nach Bauplanbesitz noch nach
Bauplantyp oder Bauplanquelle. Die zugrunde liegenden Besitz- und LP-Katalogdaten
bleiben für andere Abläufe erhalten, beeinflussen diese Chancenliste aber nicht.
**Favoriten** stehen als eigene kleine Filterkarte direkt unter **Kosten und
Budget** und sind nicht Teil der Ergebnisbewertung. In der
Chancentabelle aller drei Hubs stehen Favoriten immer oben
(Eigentümerentscheidung 24.10.2026): Der Favoritenblock und die übrigen Zeilen
folgen jeweils der gewählten Spaltensortierung samt Tie-Breaker. Ein Klick auf
den Stern sortiert sofort um, ohne die Kosten neu zu projizieren; nur bei
aktivem Filter **Nur Favoriten** ändert er die gefilterte Zeilenmenge.

**Laden und Aktualisieren.** Beim ersten Öffnen zeigt die Tabelle genau einen
Ladezustand („Market-Chancen werden vorbereitet …“), bis Scan, Lager und
Planreservierungen vorbereitet sind. Spätere Neuberechnungen, etwa durch
Vertragsreferenzen, Inventionsschätzungen, LP-Angebote, Charaktersynchronisation,
Filter, Sortierung oder einen automatischen Scan, lassen die zuletzt berechnete
Tabelle sichtbar und zeigen im Tabellenkopf „Wird aktualisiert“, bis die neue
Fassung bereitsteht. Unveränderte Planreservierungen und unveränderte
Inventionsschätzungen lösen keine Neuberechnung aus. Die Main-Hub-Ansicht wird
durch den Fortschritt der Home- und Coalition-Scans nicht neu ausgewertet.

Die lokale Main-Hub-Filterauswahl bleibt über App-Neustarts erhalten. Gespeichert
werden Suchtext, Produktarten, Produktionsklassen, Favoritenmodus, Kategorie,
Gruppe, Ergebniswert, Blaupausenfilter, Mindest-Tagesbedarf, die Mindestwerte
samt Umschalter, Materialbudget und der Aufklappzustand der Filter. **Filter
löschen** setzt die Mindestwerte auf `0`, den Blaupausenfilter auf **Alle
Blaupausen** und lässt den Umschalter stehen. **Filter löschen**, **Alle auswählen** und **Alle abwählen** schreiben
ihren neuen Zustand ebenfalls sofort. Existiert eine zuvor gewählte exakte
Kategorie oder Gruppe im neu geladenen Chancen-Snapshot nicht mehr, wird nur
diese ungültige Auswahl auf **Alle** zurückgesetzt; fehlende SDE-Werte werden
nicht erfunden.

In der gemeinsamen Karte **Kosten und Budget** begrenzt **Maximale
Materialeinkäufe (ISK)** das
neue Wallet-Geld für die nach Lager, Schutzbeständen und aktiven Reservierungen
verbleibende Materialfehlmenge. Bereits vorhandener Lagerbestand behält in der
Gewinnrechnung seinen Wiederbeschaffungswert, verbraucht dieses Geldlimit aber
nicht. Bei aktivem Limit werden Kandidaten mit unbekannter Einkaufsabdeckung
ausgeschlossen, nicht als kostenlos angenommen. Das Limit filtert die bereits
lokal vorbereiteten Chancen und löst weder einen ESI-Abruf noch eine erneute
vollständige Kostenprojektion aus.

**Mindestwert Ø Tagesbedarf** in der Karte **Mindestwerte** ist ein lokaler
Schnellfilter auf den belegten
Durchschnitt der bekannten Bedarfstage. `0` deaktiviert ihn und lässt auch
unbekannte Durchschnitte sichtbar. Ab `1` werden nur Zeilen mit einem bekannten
Durchschnitt mindestens in der eingegebenen Höhe angezeigt; unbekannt wird
nicht als null behandelt. Der Filter löst weder ESI noch einen neuen Scan aus.

Das Auswahlfeld **Bauplan** in der Karte **Ergebnis** filtert nach der
Verfügbarkeit der Blaupause (bei Reaktionen der Formel): **Alle Blaupausen**
filtert nicht, **Blaupause vorhanden** zeigt Zeilen mit mindestens einer
Quelle, **Blaupause fehlt** nur Zeilen ohne jede Quelle. Quellen sind eine
BPO-Verkaufsorder am Main Hub im letzten Main-Hub-Scan (BPCs sind am Markt
nicht handelbar), ein eigenes BPO oder BPC irgendeines Charakters an
beliebigem Standort (Blueprint-Sync) und ein zuordenbarer BPC- oder
BPO-Vertrag in den gewählten **Vertragsregionen**. Erfindung und LP-Store
zählen nicht. Ist eine Quelle nicht geladen (kein Main-Hub-Scan, kein
Blueprint-Sync, Vertragsindex nicht bereit) und die Blaupause in den übrigen
nicht gefunden, ist die Verfügbarkeit unbekannt: Die Zeile erscheint nur unter
**Alle Blaupausen**, und unter dem Auswahlfeld steht, was nicht geladen ist.
Die Zeilendetails nennen die gefundenen Quellen oder „Blaupause fehlt“. Der
Filter gilt auch für die Top 5 im Dashboard.

Die Karte **Mindestwerte** filtert die sichtbare Tabelle nach den
Marktkennzahlen der Zeile, mit deren Runs, ME und TE:

- **Mindest-ROI** in Prozent, Slider von 0 bis 100 % in 1-%-Schritten.
- **Mindest-ISK/h**, Slider in Stufen 0, 100 Tsd., 250 Tsd., 500 Tsd., 1 Mio.,
  2,5 Mio., 5 Mio. … bis 1 Mrd. ISK.
- **Gewinn** oder **Tägliches Gewinnpotenzial**: Ein Umschalter wählt, welche
  der beiden Kennzahlen der gemeinsame Slider (gleiche ISK-Stufen) vergleicht;
  es gilt immer nur eine.

Neben jedem Slider steht ein Zahlenfeld für genaue Werte, auch zwischen den
Stufen und über dem Bereich (Übernahme mit Return oder beim Verlassen des
Felds). Der Slider übernimmt beim Loslassen, sodass ein Ziehen die große
Tabelle nur einmal neu filtert; die Anzeige rechts zeigt den Wert schon beim
Ziehen. `0` schaltet einen Mindestwert aus und lässt unbekannte Werte sichtbar;
ein positiver Wert zeigt nur Zeilen, deren bekannter Wert ihn erreicht.
Negative oder ungültige Eingaben schalten den Filter aus. Vertragspreis und
Vertragsgewinn werden nicht gefiltert. Die Mindestwerte gelten auch für
„Main-Hub-Chancen · Top 5“ im Dashboard.

Gesamtkosten bestehen aus Material-Wiederbeschaffungswert, Installation,
Blueprint-Anteil und den erforderlichen Wegen der Profillogistik.

Blueprint-Anteil (Eigentümerentscheid 29.11.2026, gilt für Main-, Home- und
Coalition-Hub-Chancen, Dashboard Top 5, Doktrin-Bedarf und
Lagerverkauf-Abgleich): Jede Manufacturing-Zeile prüft zuerst die eigenen
Blaupausen. Eine eigene BPO an einem Fertigungsstandort des Produktionsprofils
deckt alle Runs; eigene BPCs dort decken ihre freien Runs, also abzüglich der
Runs, die aktive Pläne reserviert haben. Blaupausen in Containern zählen über
die Station oder Struktur, in der der Container liegt. Eigene Blaupausen an
anderen Orten zählen nicht; die Zeilendetails nennen sie als Hinweis. Eine
eigene BPO kostet nichts. Eigene BPC-Runs werden nicht gekauft, zählen aber mit
ihrem Wiederbeschaffungswert (Eigentümerentscheid 29.11.2026, wie im Planner):
günstigster öffentlicher BPC-Vertrag je Run mit mindestens gleichem ME und TE
wie die eigene Kopie; ohne solchen Vertrag der günstigere Wert aus LP-Store je
Run und erwarteten Erfindungskosten je Run. Ohne jeden Wert bleiben diese Runs
ohne Anteil und die Zeile wird rot markiert. Nur die übrigen Runs werden
beschafft. Grundlage sind die Blaupausenstände aller synchronisierten
Charaktere; ohne Blaupausenstand wird jede Blaupause beschafft und das Detail
nennt den Besitz unbekannt.

Für die übrigen Runs wird die günstigste nutzbare Route eingepreist. Erste
Route: Aus dem lokalen Vertragsindex wählt die App die günstigste Abdeckung aus
zuordenbaren BPC-Verträgen (Item Exchange, genau eine BPC, Runs, ME und TE
bekannt) in den gewählten **Vertragsregionen**, höchstens 500 je Blaupause. Der
Kostenanteil ist der Kaufpreis mal genutzte Runs / gekaufte Runs; restliche
Runs behalten ihren Wert für eine spätere Charge. Weitere Route ist der Kauf
einer BPO zum vollen Preis (Eigentümerentscheid 29.11.2026): die günstigste
Verkaufsorder am Main-Hub-Markt oder der günstigste zuordenbare BPO-Vertrag in
den Vertragsregionen, bei gleichem Preis der Markt. Eine Markt-BPO baut mit
ME 0 / TE 0, eine Vertrags-BPO mit ihren ME/TE. Die BPO zählt, wenn sie
günstiger ist als die übrigen Routen oder es keine andere gibt; sonst nennen
Mouse-Over und Zeilendetails sie als teurere Alternative.

Loyalty-Store-, Fraktions- und Storyline-Blaupausen gibt es nur als BPC. Das
gilt, wenn die Blaupause im zuletzt geladenen LP-Store-Katalog angeboten wird
oder ihr Produkt Fraktion (Metagruppe 4) oder Storyline (Metagruppe 3) ist.

Tech-II- und Tech-III-Zeilen (Metagruppe 2 bzw. 14) brauchen eine erfundene
BPC. Ihre Route ist die erwartete Erfindung ohne Decryptor, je Versuch:
Kopierjob der T1-Blaupause (EIV × 2 % × Gebührenfaktor der Kopieranlage),
Datacores zum Orderbuch des Main Hubs und Erfindungsjobgebühr (Gebührenfaktor
der Erfindungsanlage). Geteilt wird durch die Erfolgschance mit den besten
trainierten Skills über alle Charaktere und durch die Output-Runs. Das ergibt
Kosten je Run, die mit den Runs der Zeile multipliziert werden. Es ist dieselbe
Rechnung wie bei der Planner-Bewertung eigener T2-BPCs. Die Schätzungen werden
beim Öffnen eines Hubs für dessen T2/T3-Blaupausen berechnet und eine Stunde
wiederverwendet. Hat die Blaupause laut SDE keine Erfindungsquelle, gilt sie als
normale Blaupause. Reverse Engineering (Tech III) oder fehlende Preise,
Datacore-Orders oder Anlagen machen die Erfindungsroute unverfügbar. Bis eine
Schätzung vorliegt, ist sie ebenfalls unverfügbar, nie kostenlos.

Weitere Route ist der LP-Store. Kosten je Kauf: ISK-Kosten + Pflichtgegenstände
(ESI-Durchschnittspreis) + LP × LP-Wert der anbietenden Corporation. Der
LP-Wert wird selbst berechnet: Für jedes Angebot dieser Corporation mit
bepreistem Produkt und bepreisten Pflichtgegenständen gilt
`(Produktwert − ISK-Kosten − Pflichtgegenstände) / LP`; der LP-Wert ist der
Median der fünf besten positiven Angebote, Blaupausen-Angebote ausgenommen.
ESI nennt die Runs einer LP-Store-BPC nicht. Verwendet wird die häufigste
Run-Zahl unerforschter BPC-Verträge (ME 0, TE 0) desselben Typs; ohne Beleg
wird ein Run je BPC angenommen, was die Kosten höchstens überschätzt. Auch hier
wird anteilig je genutztem Run gerechnet.

Die LP-Route zählt nur, wenn ein Charakter bei der Corporation genug LP hat
(ESI-Scope `esi-characters.read_loyalty.v1`, abgerufen bei jeder
Charaktersynchronisierung, gespeichert in
`market/character-loyalty-points.json`). Unbekannte LP (Scope fehlt oder noch
nicht synchronisiert) sind kein Guthaben von null. Eingepreist wird die
günstigste nutzbare Route (Erfindung, Vertrag, LP-Store oder BPO-Kauf); bei
gleichen Kosten gewinnt eine BPC-Route. Verglichen wird nur der
Blaupausenanteil, nicht die Materialfolge unterschiedlicher ME.

Reaktionsformeln zählen wie BPOs (Eigentümerentscheid 29.11.2026): Eine eigene
Formel an einem Reaktionsstandort des Produktionsprofils kostet nichts,
sonst zählt der Kauf der Formel (Main-Hub-Markt oder Vertrag) mit vollem
Preis. Ohne Angebot wird die Reaktion ohne Formelanteil gerechnet und rot
markiert. Reaktionen haben weiterhin kein ME und TE.

Ohne nutzbare Route gilt: Bei Tech-II/III-, LP-Store-, Fraktions- und
Storyline-Blaupausen bleiben Kosten, Gewinn und davon abhängige Kennzahlen
unverfügbar. Alle übrigen Blaupausen werden ohne Blueprint-Anteil gerechnet
und rot markiert. Kosten sind dann zu niedrig, Gewinn, ROI und ISK-Raten zu
hoch; diese Zeilen können alle Filter passieren. Das gilt auch, solange weder
Vertragsindex noch Main-Hub-Scan einen Preis liefern.

**Ampel in der Kostenzelle** (Eigentümerentscheid 29.11.2026): Unter dem
Kostenbetrag steht farbig die Blaupausenquelle. Grün: eigene BPO, Formel oder
BPC am Produktionsort deckt alle Runs („BPO vorhanden“, „BPC vorhanden“,
„Formel vorhanden“; eigene BPCs zählen trotzdem mit ihrem Wert). Gelb: alle
oder ein Teil der Runs werden beschafft („BPC kaufen“, „BPO kaufen“, „Formel
kaufen“, „BPC über LP-Store“, „BPC erfinden“). Rot: keine Route für die zu
beschaffenden Runs oder eigene BPC-Runs ohne Wert („Keine Quelle“, „BPC-Wert
fehlt“); der Betrag ist dann ebenfalls rot.

Einen Schalter für Blaupausenkosten gibt es nicht. Unter Kosten und Budget
steht der Hinweis **Blaupausenkosten automatisch** mit der Regel im
Mouse-Over; **So wirken die Filter** erklärt sie ebenso.

Die Zeilendetails zeigen die Kennzahl **Blaupausenkosten** und den Abschnitt
**Blaupausenbeschaffung**: gewählte Route oder eigene Blaupause, Abdeckung
durch eigene BPO bzw. BPC-Runs am Produktionsort mit dem Wiederbeschaffungswert
der eigenen BPC-Runs und seiner Grundlage, Hinweis auf eigene
Blaupausen an anderen Orten, für die übrigen Runs Erfindung mit Kosten je
Versuch, Erfolgschance, Runs je Erfolg und Gesamtbetrag, Vertragsroute,
LP-Route mit Corporation, Käufen, Runs, LP, Store-Kosten, Pflichtgegenständen,
LP-Wert und Gesamtanteil sowie ob der Charakter mit den meisten LP genug LP und
genug Wallet-ISK für Store-Kosten und Pflichtgegenstände hat, und den
BPO-Kauf mit Preis, Quelle und ME/TE (bei Reaktionen nur den Formelkauf). Die
LP-Angaben erscheinen nur bei BPC-Blaupausen. Der Mouse-Over der Kostenzelle
fasst den Blueprint-Anteil zusammen. Bei einem unvollständigen Vertragsindex
ist ein Vertragspreis vorläufig. Doktrin-Bedarf und Lagerverkauf-Abgleich
nennen in ihrer Einstellungszeile dieselbe Regel; dort erscheint
**Blaupausenkosten fehlen** im Mouse-Over der Baukosten.

Jeder Spaltenkopf der Chancentabelle erklärt seine Berechnung im Mouse-Over.
Der Bruttoerlös ist der niedrigste aktive Verkaufsorderpreis am exakten Main
Hub mal vollständiger Szenarioausgabe. Verkaufssteuer und Brokergebühr stammen
aus dem konfigurierten Main-Hub-Händlerprofil und werden vom Bruttoerlös
abgezogen. Gerechnet wird also mit einer Sell-Order am Hub, nicht mit einem
Direktverkauf an Buy-Orders; die Kosten-Erklärung zeigt die Kette unter
**Verkauf am Markt**. `Gewinn = Bruttoerlös − Verkaufssteuer − Brokergebühr −
Gesamtkosten`; das tägliche Gewinnpotenzial ist `Gewinn / produzierte Einheiten
× Minimum(produzierte Einheiten, aktuell beobachteter Tagesbedarf)`. Es
entspricht bei ausreichendem Tagesbedarf höchstens dem Gewinn der gewählten
Charge und sinkt bei geringerem Tagesbedarf proportional. Fehlende Eingaben oder Quelldaten bleiben
unverfügbar. Ganzzahlen und ISK-Werte verwenden in der deutschen Oberfläche
automatisch Punkte als Tausendertrennzeichen, auch in Runs-, Kosten- und
Budgeteingaben.

Eine globale Zielmenge für alle Chancen gibt es im Kalkulator nicht mehr. Die
Felder **Runs**, **ME** und **TE** sind je Gegenstand direkt in der
Tabellenzeile editierbar. Eine gültige Änderung projiziert nur diesen Kandidaten
neu: Ausgabe, gerundeter Materialbedarf, Dauer, Installation,
Lager-/Einkaufsaufteilung, Logistik, Gebühren, Kosten und Gewinn werden für
diese Zeile aktualisiert; alle anderen Kandidaten behalten ihre vorbereitete
Projektion. Dabei bleibt auch die aktuelle Zeilenreihenfolge unverändert, damit
das aktive Eingabefeld und die Scrollposition nicht durch eine automatische
Neusortierung verspringen. Erst ein ausdrücklicher Klick auf einen Spaltenkopf
sortiert erneut und verwendet dann die sichtbaren projizierten Werte. Die
schnelle Einzelprojektion verwendet die im gespeicherten
Main-Hub-Snapshot erfassten gewichteten Stückpreise und kennzeichnet diese
Grenze. Erst **Aktualisieren** lädt neue Markttiefe. Beim Wechsel auf einen
neuen Chancen-Snapshot werden die sitzungsgebundenen Runs-/ME-/TE-Änderungen
verworfen.

Die Übergabe an den Planner liegt in den Hub-Chancen auf dem Hammer neben dem
Produktnamen; eine eigene Spalte **Aufgabe** mit Schaltfläche gibt es nicht mehr
(Eigentümerentscheidung 29.11.2026). Anders als der Hammer in anderen Bereichen
wählt er das Item nicht nur vor, sondern übergibt die aktuell sichtbare
Ausgabemenge, Runs, ME, TE und den Zielmarkt mit einem Klick direkt an den
etablierten Planner. Sein Tooltip nennt diese Übergabe. Die kompakte
Chancenansicht besitzt keinen eigenen Produktionsbaum und erfindet deshalb
keine konkrete Blueprintquelle oder einen `BlueprintSupplyPlan`. Der Planner
löst dort den rekursiven Produktionsbaum sowie die konkreten BPO-/BPC-Quellen
auf. Ist der Planner leer und besitzt kein berechnetes Ergebnis, wird die neue
Zeile direkt als Entwurf übernommen. Bei einem vorhandenen Entwurf oder
Ergebnis wird sie ohne Rückfrage als weitere Zeile angehängt
(Eigentümerentscheidung 24.10.2026); der Planner meldet die angehängte Zeile.
Ein vorhandener Entwurf mit Eingabefehlern behält diese Fehler. Der bisher
aktive Plan bleibt bis zu einer erfolgreichen neuen Berechnung aktiv. Die
übergebenen ME/TE-Werte bleiben bis zur Auswahl einer faktischen Quelle eine
gekennzeichnete Screening-Hypothese. Der normale Produktpicker innerhalb des
Planners fügt dagegen weiterhin bewusst eine weitere Zeile an.

**Automatische Blueprint-Quelle** (Eigentümerentscheidung 30.10.2026). Die
Reihenfolge ist fest; eine billigere spätere Stufe schlägt keine frühere:

1. Eigene BPO am Produktionsort, mit ihren tatsächlichen ME/TE aus den Bauplänen.
2. Eigene BPC am Produktionsort. Decken sie nicht alle Runs, kommt der Rest aus
   BPC-Verträgen (**Vorhandene BPC verwenden, Rest aus Verträgen**). Für den
   Rest zählen die vollen Vertragspreise, für die eigenen Runs ihr Wert, soweit
   er bekannt ist.
3. BPC-Verträge: Es gewinnt die Auswahl mit den niedrigsten Materialkosten
   plus Vertragspreisen, auch wenn ein anderer Vertrag billiger ist. Jedes
   direkte Material zählt mit seinem günstigeren vollständigen Stückwert ab
   Anlage, gekauft oder über die günstigste Kette gebaut; ohne solche Analyse
   mit dem Main-Hub-Marktpreis. Runs werden zuerst aus dem besten ME gezogen.
   Fehlt für ein Material jeder Wert, bleibt die Quelle **ungeklärt**, statt
   einen Vertrag nur nach Preis zu wählen.
4. BPO-Vertrag, Markt-BPO, Loyalty Store, manuelle externe BPC.

Eigene BPOs und BPCs an anderen Orten werden nie automatisch gewählt, bleiben
aber manuell wählbar. Eine bereits getroffene Auswahl bleibt in der laufenden
Sitzung bestehen. Bewertung und Versorgung rechnen mit denselben Runs des
gewählten Plans; von anderen Plänen reservierte BPC-Runs zählen nicht als
verfügbar. Die Empfehlung gilt nur für die Quelle; Bauen oder Kaufen entscheidet
die Planer-Automatik. Automatisch gewählte Quellen werden nicht festgeschrieben und
bei jeder Rechnung neu bestimmt.

Die BPO-/BPC-Auswahl des Planners verwendet dasselbe gespeicherte
persönliche Blueprint-Inventar wie der Blaupausenbereich. Eigene BPCs und BPOs
werden nur bei einem konkret gespeicherten Bestand angeboten; Charaktername, Standort,
Anzahl und verfügbare BPC-Runs bleiben sichtbar. Ein frischer, teilweiser oder
ausdrücklich als veraltet beibehaltener Snapshot darf eine konkrete Instanz
belegen. Nicht-frische Evidenz wird sichtbar gewarnt und macht den Gesamtbestand
nie „vollständig“; verbotene oder unverfügbare Quellen ohne beibehaltenen Wert
werden nicht als Besitz ausgelegt. Der Standortabgleich verwendet über den
Asset-Baum den tatsächlichen Wurzelstandort, sodass eine Blaupause in einem
Container am Produktionsstandort korrekt erkannt wird. Liegt ein eigenes BPO
oder BPC an einem anderen bekannten Standort, bleibt die konkrete Instanz
auswählbar und erzeugt einen Transfer zur Produktionsanlage. Ein unbekannter
Quell- oder Zielort blockiert den Plan. Mehrere BPCs gleicher oder
unterschiedlicher ME-/TE-Qualität dürfen gemeinsam die benötigten Runs
abdecken; jede konkrete BPC bleibt dabei ein getrennter Fertigungsjob mit
eigener Rundung und wird nie zu einer fiktiven Kopie zusammengezogen.
Die Auswahl **Bevorzugter Bauplan** (Planner) bzw. **Konkreter Bauplan**
(Produktionsbaum) beschreibt jede Quelle über Standort, Runs, ME und TE, bei
Verträgen und Marktaufträgen zusätzlich über den Preis; Item-, Vertrags- und
Auftrags-IDs erscheinen dort nicht mehr. Eigene Baupläne außerhalb des
Produktionsorts tragen den Zusatz „anderer Ort“, ein unaufgelöster Standort
bleibt als „Ort ungeklärt“ sichtbar. Quellen mit identischem Standort,
Runs, ME, TE und Preis werden zu einem Eintrag wie „10× · Ort · 1 Durchlauf ·
ME 9 · TE 14“ zusammengefasst. Die Wahl eines zusammengefassten Eintrags übergibt
alle enthaltenen Instanzen als bevorzugte Reihenfolge an die Zuteilung; die
Fertigungsjobs bleiben je Instanz getrennt.
Enthält ein rekursiver Produktionsbaum denselben Blueprint-Typ an mehreren
Knoten, darf seine bereits typweit aggregierte Bewertung entsprechend mehrfach
im Baum erscheinen. Die Versorgungsplanung gruppiert diese Projektionen sicher
nach Blueprint-Typ, summiert die Runs über alle tatsächlich produzierten
Knoten genau einmal und verwendet den gemeinsamen konkreten Quellenbestand.
Eine leere erste oder eine andere vollständig leere Planner-Eingabezeile wird
ignoriert; sie erzeugt weder einen Auftrag noch einen Fehler und verändert die
Zeilennummern der folgenden Eingabe nicht.
Reichen eigene BPCs nicht, kann der Planner mehrere eindeutig
zuordenbare Einzel-BPC-Verträge am exakten Main Hub zu einer Run-Abdeckung
zusammenstellen und deren vollständige Vertragspreise als BPC-Kosten der
Charge ansetzen. Bündelverträge, fehlende Blueprint-Details und unvollständige
Contract-Abdeckung werden nicht als billige oder nicht vorhandene Blaupause
interpretiert. Eine ausdrücklich eingegebene Umlage hat für BPO-Kauf und
eigene BPO immer Vorrang. Ohne Umlage zählt eine eigene BPO als 0 ISK, eine
noch zu kaufende BPO mit dem BPC-Vertragswert der genutzten Runs, eine
Markt- oder Vertrags-BPO ohne solchen Vertrag mit ihrem vollen Preis (siehe
oben).

T1-BPOs aus tatsächlichen Sell Orders am Main Hub und BPO-Verträge sind
getrennte Quellen. Der Markt- oder Vertragspreis ist Kapitalbedarf; in die
Charge fließt die eingegebene BPO-Umlage oder, ohne sie, der BPC-Vertragswert
der genutzten Runs ein; fehlt dieser, der volle Markt- bzw. Vertragspreis. Normale Marktorders
werden niemals als BPC interpretiert.

Das Tagesbedarf-Ledger bewahrt für den exakten Main Hub zusätzlich den letzten
gültigen Bedarfsstand jedes UTC-Tages für höchstens 30 Tage. Jede neue
vergleichbare Beobachtung ersetzt nur den Stand ihres UTC-Tages. In der Tabelle
werden – soweit belegt – aktueller Tagesbedarf, der exakt vorherige UTC-Tag,
die ungefähre Veränderung zum Vortag und der gerundete Durchschnitt aller
bekannten Tage angezeigt. Ein fehlender Vortag oder ein für einen Typ nicht
belegter Tag wird ausgelassen und niemals als null angenommen. Ein Wechsel von
Region oder exaktem Hub beginnt eine neue Historie. Bestehende alte Ledger
können frühere Tage nicht rückwirkend rekonstruieren; die Historie wächst ab
den folgenden gültigen Aktualisierungen. Die großen Chancen-Snapshots speichern
nur die abgeleiteten Zeilenwerte, nicht die vollständigen Tageswörterbücher.

Der LP-Store-Katalog wird beim Start automatisch geladen, wenn er fehlt,
noch keine Angebotsdetails enthält oder älter als ein Tag ist
(`market/loyalty-store-catalog.json`). Er speichert alle Angebote der
NPC-Corporations mit LP, ISK, Pflichtgegenständen und Menge, die
Corporation-Namen und die ESI-Durchschnittspreise der angebotenen Produkte und
Pflichtgegenstände. Die Seitenleiste zeigt unter **Automatische Daten** die
Zeile **LP-Stores** mit Angebotszahl, Stand, Anzahl der Charaktere mit
bekannten LP und Charakteren ohne LP-Scope. Der
Main-Hub-Chancenfilter **Loyalty-Store-BPCs** samt Aktualisierungsschaltfläche
ist derzeit ausgeblendet und schränkt die Main-Hub-Kandidaten nicht ein.

Der sortierbare Spaltenkopf der Opportunity-Tabelle bleibt beim vertikalen
Scrollen am oberen Tabellenrand angeheftet. So bleiben Gegenstand,
Tagesbedarf und alle Kalkulationskennzahlen sichtbar. Zwischen **ISK/h**,
**ISK/m³** und **Gruppe** trennen zusätzliche Abstände die Werte eindeutig.
Die Tabelle verwendet getrennte horizontale und vertikale Scrollbereiche:
Der Kopf liegt außerhalb des vertikalen Zeilenscrollers, bewegt sich horizontal
aber gemeinsam mit den Spalten. Dadurch bleibt er sichtbar, ohne eine
zweiachsig angeheftete SwiftUI-Section zu verwenden; ungültige oder negative
Viewport-Geometrie wird in den dynamischen Chancen-Teilansichten vor der
Weiterverwendung verworfen. Seitenkopf, Filter und Scan-Warnungen liegen in
einem eigenen Scrollbereich, der so hoch ist wie sein gemessener Inhalt,
höchstens 420 pt und 48 Prozent der verfügbaren Seitenhöhe; mehr Inhalt
scrollt. Beim Einklappen der Filter schrumpft dieser obere Abschnitt sofort;
der Kalkulator dockt ohne Lücke an und übernimmt den frei werdenden Platz. Die Chancenliste füllt die gesamte verbleibende Fläche; ein unterer
Lager-/Main-Hub-/Einkaufs-/Kosten-Arbeitsbereich wird nicht mehr dargestellt.

Der Rechenkern löst Namen,
Klassifikationen und verpackte Transportvolumina für den gesamten begrenzten
Produktionsgraphen gebündelt auf. Der unmittelbar folgende ausgewählte
Szenariolauf darf einen Make-or-Buy-Vergleich aus seinem Referenzlauf nur bei
identischem SDE-Build, Regelstand, Marktsnapshot und identischer Bedarfsmenge
wiederverwenden; ein neuer Markt-Snapshot erzwingt eine neue Rechnung. Preise,
Markttiefe, Gebühren, Rundungen und Build/Buy-Regeln ändern sich dadurch nicht.
Während der interaktiven Berechnung pausiert die vorhandene Koordination
konkurrierende automatische Main-Hub- und Public-Contracts-Arbeit; der
ESI-Antwortcache wird anschließend wie beim etablierten Planner begrenzt.

Der etablierte Planner trennt die **Produktionskosten** von den
Verkaufsstrategien. Die Kostenkarte addiert den vollständigen
Materialwert einschließlich Lagerverbrauch (Bewertung siehe „Lagerbewertung und
mehrere Produkte“), die
ausdrückliche BPC-/BPO-Umlage und Installation. Direkt darunter stehen einmalig
die Produktionskosten pro Endprodukteinheit, die vollständige Lieferung
**Main Hub → Home Hub** und die Produktionskosten einschließlich dieser
Lieferung. Die Lieferkarte verwendet bereits die nach einer wirtschaftlichen
Compressed-Ore-Substitution neu zusammengesetzte Fracht; ihre aufklappbaren
Verträge enthalten die konkreten Gegenstände und Mengen. Der
**Lagerverbrauch** steht als informativer Teilwert in einer eigenen Karte und
wird nicht ein zweites Mal addiert. Systemindex, Facility Tax, SCC- und
Alpha-Zuschlag bleiben über die Installationsgleichung nachvollziehbar.

Die Facility Tax (Anlagensteuer) für Fertigung, Reaktionen und Forschung
beträgt bei allen Spielerstrukturen standardmäßig 1 %, solange in den
Struktureinstellungen kein eigener Wert eingetragen ist. Das leere Feld zeigt
„Standard 1 %“. Ein eingetragener Wert hat Vorrang, auch ausdrücklich 0 %.
NPC-Stationen haben keinen solchen Standard und verwenden ihren gespeicherten
Wert. Gespeicherte Strukturen aus der Zeit vor diesem Standard enthalten den
früheren Vorgabewert 0 %. Eine solche gespeicherte 0 % wird als nicht
eingetragen gelesen und verwendet deshalb 1 %. Andere gespeicherte Werte gelten
als eingetragen. Eine wirklich gebührenfreie Struktur braucht daher einmal
ausdrücklich 0 %.

Bei teilweise gelagerten Zwischenprodukten werden nur die gekauften und aus
dem Lager verbrauchten Einheiten mit dem gewichteten Stückpreis der vollständigen
Bedarfsquote bewertet. Die zusätzlich hergestellte Menge verursacht ihre
rekursiven Zutatenkosten und keinen zweiten Zwischenproduktwert. Plan und
Planer-Archiv verwenden denselben Materialkostenbeitrag; bestehende
historische Werte werden nicht umgerechnet.

Vor der endgültigen Berechnung löst die Planner-Fläche **BPO/BPC** jeden
tatsächlich gebauten Blueprinttyp gegen persönliche Besitz-Snapshots, den
exakten Produktionsort und eindeutig zurechenbare Main-Hub-Verträge auf. Eine
belegte eigene BPC benötigt ihren vollständigen Erwerbs- oder
Aktivitätsbetrag; eine wiederverwendbare BPO nur die ausdrücklich gewählte
Umlage dieser Produktion. Zurechenbare BPC-Verträge übernehmen ihre
vollständigen Vertragspreise automatisch. Ein manueller BPC-/BPO-Kostenwert in
der Eingabe bleibt gültig und wird nicht zusätzlich automatisch berechnet.
Zuordnungen für später auf **Kaufen** gestellte Zwischenprodukte werden nicht
belastet. Fehlende Kosten lassen Gesamtproduktion und abhängige Gewinne
ausdrücklich unverfügbar.

Die gesamte BPO/BPC-Fläche ist persistent ein- und ausklappbar. Ihre
Bauschritte werden nach Reaktionen, Komponenten und den übrigen belegten
SDE-Kategorien gruppiert; jede Gruppe kann eine Quelle auf alle dafür
geeigneten Schritte anwenden. Nicht geeignete Schritte bleiben unverändert und
werden gezählt, statt still eine unmögliche Quelle zu erhalten. Jede Zeile
besitzt weiterhin ihre eigene Quelle. Für manuelle BPO-Annahmen und externe
BPCs sind ME und TE einzeln einstellbar. Faktische ESI-, Contract- oder
Science-Quellen übernehmen ihre ME-/TE-Werte unverändert. Manuelle Annahmen
erlauben ME 0 bis 10 und TE 0 bis 20. Es gibt keine pauschale Tech-II-Grenze
ME 4: Eine erfundene T2-BPC startet regulär bei ME 2 und kann beispielsweise
mit einem Process Decryptor ME 5 erreichen. Historische T2-BPOs bleiben eine
eigene Provenienz.
Wird dagegen eine konkrete eigene BPO oder eine ausreichend laufstarke Gruppe
eigener BPCs am exakten Produktionsort gewählt, zeigt der Planner die
vorhandenen Qualitätsvarianten und übernimmt deren ME/TE schreibgeschützt in
Produktionsgraph, Materialbedarf, Dauer, Installation und Ergebnisrechnung.
Ein eindeutig zurechenbarer BPC-Vertrag übernimmt seine gemeinsamen ME/TE
ebenfalls automatisch. Reaktionen bleiben ohne ME/TE.

Im Planner wählt man den **Zielmarkt** samt Szenario in der Verkaufswahl von
Schritt 4: Main Hub, Home Hub, Coalition Hub oder Allianzmarkt.

- **Vorschlag:** der Markt des Szenarios mit dem höchsten verfügbaren,
  endgültigen Gewinn unter den neun Karten. Unverfügbare und vorläufige
  Szenarien (ausstehende Transport- oder Vertragsgebühr) werden nie
  vorgeschlagen; bei Gleichstand gilt die Reihenfolge Main, Home, Coalition.
  Er ist vorgewählt, jede manuelle Wahl hat Vorrang.
- **Vorauswahl durch Übergabe:** Der Hammer in den Hub-Chancen setzt den
  Zielmarkt vor.
- **Hervorhebung:** Die Karte des gewählten Verkaufs ist umrandet.
- **Speicherung:**
  - im Entwurf über den Einstellungsschlüssel
    `planner.target-market.draft.v1`;
  - im Plan-Snapshot als optionales Feld `targetMarket`; neue Berechnungen
    übernehmen die Entwurfswahl;
  - in der Snapshot-Kopie früher erfasster Zeilen im Planer-Archiv.

  Eine SwiftData-Schemaänderung ist dafür nicht nötig.
- **Rechnung:** Der Zielmarkt ist eine Entscheidungsmarkierung und ändert
  keine Rechnung.
- **Ältere Pläne und Produktionszeilen** bleiben lesbar und zeigen „Nicht
  gewählt“.
- **Planer-Archiv:** Die sortierbare Spalte **Ziel** sortiert
  nach dem festen Rang Main, Home, Coalition, Allianzmarkt, Aufgeteilt;
  „Nicht gewählt“ steht aufsteigend am Ende. Historische Pläne zeigen den gespeicherten Zielmarkt nur lesend.

Als zehnte Möglichkeit steht **Allianzmarkt (manuell)** für Verkäufe an die Allianz,
etwa nach Absprache in Slack. Eingegeben wird in der Allianztabelle von Schritt 4;
die Detailkarte zeigt das Ergebnis und den Angebotstext zum Kopieren.

- **Eingaben:** Stückpreis (Pflicht), abgenommene Menge, Gebühr in Prozent und
  Lieferort (Produktionsort, Main, Home oder Coalition Hub).
  **Übernehmen** oder die Eingabetaste übernimmt und meldet ungültige Felder.
  - Preis und Menge erhalten beim Tippen Tausenderpunkte der App-Sprache; der
    Preis erlaubt Nachkommastellen mit Dezimalkomma.
  - Die Menge ist mit der produzierten Stückzahl vorbelegt („von N“) und lässt sich
    mit Zähler oder Pfeil hoch/runter im Feld zwischen 1 und der produzierten Menge
    ändern. Eine größere Eingabe wird sofort begrenzt. Die volle Menge wird als „alles“ gespeichert und
    folgt damit einer neu berechneten Plan-Menge.
- **Rechnung:**
  - Erlös = Preis × verkaufte Menge, höchstens die produzierte Menge.
  - Davon geht die Gebühr ab: ein eingetragener Satz hat Vorrang; sonst gilt
    die bestätigte öffentliche Vertragsgebühr des Handelsorts des Lieferhubs
    (Daten & Einstellungen → Markteinstellungen). Die Allianztabelle füllt das
    Feld einer neuen Zeile mit 2 % vor; diese Regel greift also nur bei
    geleertem Feld. Am Produktionsort oder ohne bestätigten Satz gilt dann
    0 %, ausdrücklich als Annahme mit Hinweis. Die Produktionsübersicht aus
    ESI-Jobs rechnet Allianzverkäufe ohne eingetragene Gebühr mit der
    bestätigten öffentlichen Vertragsgebühr des Home Hubs, sonst mit 0 %.
  - Kosten = Produktionskosten inklusive Lieferung Main Hub → Home Hub, plus
    der vorhandene Ausgangstransport des Lieferhubs aus dem Plan.
  - Gewinn = Erlös − Gebühr − Kosten; ROI = Gewinn ÷ Kosten. Die Karte zeigt
    diese Rechnung mit Produktionskosten (Material, Blaupausen, Installation,
    Eingangslogistik) und Lieferung aufgeschlüsselt.
  - Nicht abgenommene Einheiten bleiben unverkauft; ihre Produktionskosten
    sind trotzdem enthalten.
- **Wann die Karte unverfügbar bleibt:** ohne Preis, ohne Transport zum
  Lieferhub oder ohne Produktionskosten. Sie wird dann nie 0. Pläne mit mehreren
  Endprodukten führen den Allianzverkauf je Produkt.
- **Vorläufig:** Ein Lieferweg mit ausstehendem manuellem Transport macht das
  Ergebnis vorläufig.
- **Zielmarkt:** **Allianzmarkt** ist als weiterer Zielmarkt wählbar und wird
  vorgeschlagen, wenn sein vollständiges Ergebnis den höchsten Gewinn hat; bei
  Gleichstand gewinnen die Marktszenarien.
- **Speicherung:** Die Eingaben stehen im Entwurf
  (`planner.alliance-sale.draft.v1`), das Ergebnis im Plan-Snapshot
  (`allianceSale`) und in der Kopie früher erfasster Zeilen im Planer-Archiv. Neue
  Berechnungen übernehmen die Eingaben.
- **Slack-Text:** Ein Angebotstext („WTS Menge× Item @ Preis …“) ist über die
  gemeinsame Kopierrückmeldung kopierbar. Eine Slack-Anbindung gibt es nicht.

Die neun Marktszenarien und ihre Rechnung sind unverändert. Der eingestellte
Verkauf (eigene Sell-Order) rechnet zum niedrigsten aktiven Sell-Preis ohne
Preisschritt; Handel, Logbuch-Vorbefüllung und Lagerverkauf liegen dagegen einen
Preisschritt darunter. Der Unterschied ist gewollt
([Entscheidung vom 02.11.2026](Documentation/Consolidation/DECISIONS.md)).

### Produktionsübersicht

Stand 04.12.2026: implementiert und automatisch geprüft (Prompt-Reihe P1–P7).
Sichtgeprüft nur mit isolierten Testdaten; Live- und Eigentümerabnahme offen
(Prüfpunkte im [Plan](Documentation/PRODUKTIONSUEBERSICHT_ESI_PLAN.md),
Abschnitt J). Die Zuordnung offener Sell-Orders
([Plan](Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md)) ist bis Prompt O5
implementiert und automatisch geprüft, weder sichtgeprüft noch live. Die
Überarbeitung vom 05.12.2026 (Logistik ab Produktionsstruktur, Allianzgebühr,
echte Werte verkaufter Einheiten, Gruppe „Abgeschlossen“, Menü „Spalten“) ist
implementiert und automatisch geprüft, nicht sichtgeprüft und nicht abgenommen.
Spalte „Start“, Umbenennung „Datum“ → „Ende“, mitwachsende Spaltenbreiten und
umbrechende Steuerzeilen (07.12.2026) sind implementiert, automatisch
geprüft und vom Eigentümer am 08.12.2026 in der App abgenommen. Schalter „Nur notwendige Spalten“ und
Verwendungsmenü je Zeile (07.12.2026) sind implementiert, automatisch
geprüft und mit erfundenen Testjobs sichtgeprüft, nicht abgenommen.
Entscheide in [DECISIONS.md](Documentation/Consolidation/DECISIONS.md) vom 03.,
04., 05. und 07.12.2026.

- **Auswahl unter Produktion:** **ESI-Jobs** zeigt die Jobs, **Planer-Archiv**
  die früher im Planer erfassten Zeilen und **Statistik** die Auswertung der ausgelieferten Jobs.
  Ein neues Fenster übernimmt die frühere Auswahl von ESI-Jobs oder Planer-Archiv
  als Startwert. Ohne frühere Auswahl startet es bei ESI-Jobs. Im Archiv lassen sich die
  Zeilen bearbeiten und die **Verkaufsbelege** öffnen. Ein Doppelklick auf eine Zeile
  öffnet den historischen Plan. Der Planer erfasst keine Produktion mehr, das Archiv wächst nicht
  weiter.
- **Zeilen:** eine je ESI-Industriejob der Charaktere: Fertigung, Reaktion,
  Erfindung und Kopieren, laufend, pausiert, fertig oder ausgeliefert.
  Corporation-Jobs, ME/TE-Forschung sowie abgebrochene und zurückgesetzte Jobs
  fehlen. Es zählen Jobs, die ab **Jobs ab** gestartet sind (Vorgabe
  20.11.2026, „Startdatum zurücksetzen“); ältere bleiben gespeichert.
  - Einheiten: Fertigung und Reaktion Runs × Ausbringung je Run laut SDE,
    Erfindung die erfolgreichen Runs, Kopieren die Runs. Unbekannt bleibt „–“.
  - System: gespeichertes System des Jobs, sonst die konfigurierte Struktur,
    sonst die Hub-Station, sonst nur der Anlagenname mit „System nicht
    zugeordnet“.
  - Laufende Jobs zeigen das erwartete Ende kursiv und ihre Werte mit „~“.
  - **Start** zeigt den Start des Jobs laut ESI, **Ende** die Fertigstellung
    oder bei laufenden Jobs das erwartete Ende. Nennt ein gespeicherter Job
    keinen Start, steht „–“ (nie das Ende an seiner Stelle); beim Sortieren
    steht er aufsteigend hinten, absteigend vorn. „Jobs ab“ und die
    Verkaufszuordnung nehmen in diesem Fall weiter das Ende.
  - Spalten: Start, Ende, Status, Charakter, Produkt (mit Bestandsverlauf und
    Hammer), Runs, ME, TE, System, Einheiten, Material, Install., Logistik,
    BPO/BPC, Steuer, Broker, Prod.-kosten, Verkauf ges., Kosten/Einheit,
    Min. +10 %, Verkauf/Einheit, Gelistet, Prog. Gewinn, Marge, Verkauft,
    Real Gewinn und Verwendung. Jede Spalte sortiert nach ihrem Wert; beim Öffnen gilt
    Ende, neueste zuerst.
  - **Breite:** Die Tabelle füllt die Breite ihrer Tafel. Zusätzlicher Platz
    geht zuerst an Produkt (bis 340 pt), der Rest an alle Spalten im
    Verhältnis ihrer Mindestbreite. Ist das Fenster schmaler als die
    Mindestbreiten, scrollt nur die Tabelle in ihrer Tafel waagerecht; Seite
    und Tafeln bleiben im Fenster.
  - Menü **Spalten** (wie die Kategorien der Produktionsstatistik): Gruppen
    ein- und ausblenden. **Job** (Charakter, System), **Blaupause** (Runs,
    ME, TE), **Kostendetails** (Material, Install., Logistik, BPO/BPC, Steuer,
    Broker) und **Planwerte** (Verkauf ges., Min. +10 %, Marge). Immer
    sichtbar sind Start, Ende, Status, Produkt, Einheiten, Prod.-kosten,
    Kosten/Einheit, Verkauf/Einheit, Gelistet, Prog. Gewinn, Verkauft, Real
    Gewinn und Verwendung. Vorgabe „Kompakte Spalten“: Job und Planwerte; die
    Wahl bleibt über Neustarts gespeichert (`production-jobs.column-groups`).
    Logistik und Allianzgebühr sind nur mit eingeblendeten Kostendetails
    bearbeitbar. Wird die sortierte Spalte ausgeblendet, gilt wieder Ende,
    neueste zuerst.
  - Schalter **Nur notwendige Spalten** neben „Spalten“: zeigt nur Ende,
    Status, Produkt, Verwendung (direkt hinter Produkt), Einheiten,
    Verkauf/Einheit, Gelistet, Verkauft und Prog. Gewinn, damit die Tabelle
    ohne waagerechtes Scrollen in die Tafel passt (ab rund 1.040 pt
    Tabellenbreite). Ist die Tafel schmaler, fallen in dieser Reihenfolge Prog.
    Gewinn, Verkauf/Einheit, Ende, Verkauft, Gelistet und Status weg, bis die
    Tabelle passt; ein Hinweis über der Tabelle nennt die ausgeblendeten
    Spalten. Produkt, Verwendung und Einheiten bleiben immer, erst unterhalb
    ihrer Breite scrollt die Tabelle. Solange der Schalter an ist, ist das Menü
    „Spalten“ gesperrt; aus geschaltet gilt wieder dessen Wahl. Der Schalter
    bleibt über Neustarts gespeichert (`production-jobs.necessary-columns`,
    Vorgabe aus). Für ausgeblendete Spalten gelten dieselben Regeln wie beim
    Menü: eine offene Eingabe wird gespeichert, die Sortierung kehrt zu Ende,
    neueste zuerst, zurück.
  - **Abgeschlossen:** Ausgelieferte Jobs, deren Einheiten alle verkauft sind,
    und ausgelieferte Jobs mit Verwendung Weiterproduktion oder Verbrauch
    stehen nicht in der Haupttabelle, sondern in der eigenen, eingeklappten
    Gruppe **Abgeschlossen** darunter, mit denselben Spalten und derselben
    Sortierung. Vor der Auslieferung verkaufte Jobs, Zeilen ohne Verwendung
    und Verkaufszeilen mit unbekannten Einheiten bleiben offen. „Anzeigen“
    wirkt auf beide Tabellen. Zeilen der eingeklappten Gruppe sind nicht
    auswählbar; beim Einklappen fallen sie aus der Auswahl.
  - Unbekannte Werte stehen als „–“, nicht anwendbare als „—“.
- **Verwendung:** Weiterproduktion, Verbrauch, „Verkauf in“ Main, Home oder
  Coalition Hub, „Verkauf an Allianz“ oder „Nicht festgelegt“.
  - Je Zeile: Ein Klick auf die Verwendung öffnet ein Menü mit allen
    Verwendungen in der Reihenfolge der Sammelaktionen und „Vorschlag
    wiederherstellen“ (gesperrt, solange die Zeile ohnehin dem Vorschlag
    folgt). Es ändert nur diese Zeile; die Auswahl bleibt.
  - Für mehrere Zeilen über die Kästchen (Umschalt-Klick für einen Bereich)
    und die Sammelaktionen. Es ändern sich nur sichtbare Zeilen, ein
    Filterwechsel leert die Auswahl.
  - Ohne Handwahl gilt der Vorschlag, markiert mit „(Vorschlag)“:
    „Weiterproduktion“, wenn ein später gestarteter eigener Job das Produkt
    als Material oder Blaupause nutzt oder es Material eines aktiven Plans
    ist, sonst „Nicht festgelegt“. Er wird bei jedem Laden neu berechnet.
  - Eine Handwahl bleibt, auch ein von Hand gesetztes „Nicht festgelegt“.
    „Vorschlag wiederherstellen“ löscht sie.
  - **Aus Order:** Eine Zeile ohne gespeicherte Verwendung mit Vorschlag
    „Nicht festgelegt“ bekommt „Verkauf in <Hub>“ gespeichert, sobald eine
    offene Sell-Order eines beliebigen eigenen Charakters an diesem Hub ihre
    Units aufnimmt. Die Order-Units gehen an die ältesten ausgelieferten
    Zugänge, die bei Ausgabe der Order schon da waren; ein Logbuch-Einkauf
    gleichen Datums geht vor ([Plan](Documentation/SELL_ORDER_ZUORDNUNG_PLAN.md),
    Abschnitt C1/C2, Eigentümerentscheide 04.12.2026).
    - Die Verwendung bleibt gespeichert, auch wenn die Order endet. Eine Wahl
      von Hand ersetzt sie; „Vorschlag wiederherstellen“ löscht sie, und
      solange eine passende Order offen ist, setzt der nächste Abgleich sie
      wieder.
    - Die Tabelle zeigt sie grau mit „(aus Order)“; der Tooltip nennt den
      Grund und dass eine Wahl von Hand sie ersetzt.
- **Kosten:**
  - Material: Eigenkosten der Produktionskette, der Marktwert steht im
    Tooltip. Ausgelieferte Jobs sind eingefroren. Nicht ausgelieferte werden
    zu den Preisen des Starttags nur im Speicher bewertet, einmal je UTC-Tag.
    Erfindung zählt ihre Inputs laut SDE × Versuche zum 30-Tage-Preis am
    Starttag, ohne Decryptor; Kopieren hat kein Material.
  - Install.: das ESI-Feld `cost` des Jobs. BPO/BPC: die BPC-Kosten der
    Fertigung (bei einer Kopie ohne Vertragsangebot 0 ISK mit Warnsymbol).
  - Logistik: Ausgangstransport von einem Hub am Produktionsort zum Ziel-Hub
    nach Volumen aus den Logistik-Einstellungen. Liegt der Ziel-Hub am
    Produktionsort oder in dessen System, kostet er 0. Eine konfigurierte
    Produktionsstruktur außerhalb aller Hub-Systeme (z. B. in B9E-H6 bei
    Home Hub in UALX-3) zählt wie im Planer als Home Hub: Verkauf im Home
    Hub 0, Main und Coalition mit der Strecke ab Home Hub; ein Transport
    zwischen Struktur und Home Hub wird nicht gerechnet (Tooltip nennt das).
    Fremde Anlagen ohne Hub bleiben ohne Strecke. Ohne bekanntes System
    oder ohne Strecke steht „—“ mit Grund. Allianz: 0, Übergabe am
    Produktionsort.
  - Steuer und Broker: die aktuellen Sätze des Ziel-Hubs. Allianz: die
    Allianzgebühr der Zeile in der Steuerspalte, kein Broker. Ohne
    eingetragenen Satz gilt wie im Planer die bestätigte öffentliche
    Vertragsgebühr des Home Hubs (Daten & Einstellungen → Markteinstellungen),
    sonst 0 %; der Tooltip nennt die Herkunft.
  - Verkauf ges., Steuer und Broker teilen sich nach Einheiten: verkaufte
    Einheiten mit den Werten laut Wallet (Brutto; Umsatzsteuer aus dem
    Journal, sonst Satz; eingefrorener Broker; zuordenbare Vertragsgebühr in
    der Steuerspalte; Überweisung und Handverkauf ohne Gebühr), offene
    Einheiten zum Plan-VK und zu den aktuellen Sätzen. Der Tooltip zeigt
    beide Teile. Sind alle Einheiten verkauft, braucht die Zeile keinen
    Plan-VK; fehlt ein Teil, bleibt der Wert unbekannt. Prod.-kosten,
    Kosten/Einheit und Min. +10 % bleiben kostenbasiert.
  - Fehlt ein Bestandteil, bleiben Prod.-kosten und alles Abgeleitete
    unbekannt.
- **Verkauf/Einheit (Plan-VK):** ein Handpreis, sonst der beste Sell am
  Ziel-Hub aus dem Hub-Scan der Sitzung, ohne Scan der letzte
  Marktbestand-Punkt (Tooltip mit Zeit). Allianzverkäufe nutzen nur einen
  Handpreis.
- **Klick-Felder:** Verkauf/Einheit und Logistik jeder Verkaufszeile, bei
  Allianzzeilen auch die Steuer für die Gebühr in Prozent. Ein leeres Feld
  kehrt zum Marktpreis, zur Streckenschätzung oder zur Allianzgebühr des
  Home Hubs (öffentliche Vertragsgebühr, sonst 0 %) zurück. Tab springt nur
  zwischen Feldern sichtbarer Zeilen und Spalten.
- **Gewinn:**
  - Netto eines Verkaufs: Markt = Brutto − gezahlte Umsatzsteuer (Anteil aus
    dem Journal, sonst Satz) − bei der Zuordnung eingefrorene Broker-Gebühr;
    Vertrag = Brutto − Maklergebühr und Vertragssteuer des Vertrags
    (anteilig); Überweisung und manueller Verkauf = Brutto. Verbirgt eine
    Sammelbuchung aus Kaution und Steuer die Vertragsgebühr, bleibt das Netto
    unbekannt. Die Journalsteuer wird über die Verkaufsbuchung verknüpft und
    in gespeicherten Zuordnungen nachgetragen (Abschnitt „Handelslogbuch“,
    Steuer und Broker).
  - Real Gewinn = Netto aller zugeordneten Verkäufe − volle Prod.-kosten.
  - Prog. Gewinn = dieses Netto + Order-Preis × gelistete Einheiten × (1 −
    Steuer − Broker) + Plan-VK × übrige offene Einheiten × (1 − Steuer −
    Broker) − Prod.-kosten. Gelistet sind die offenen Einheiten, die die
    Zuordnung der offenen Sell-Orders der Zeile gibt; Steuer und Broker sind
    die aktuellen Sätze des Ziel-Hubs (Eigentümerentscheid 04.12.2026, ohne
    Relist-Gebühren). Sind alle offenen Einheiten gelistet, braucht die Zeile
    keinen Plan-VK. Ohne nutzbare Orderdaten zählen alle offenen Einheiten
    zum Plan-VK. Der Tooltip von Prog. Gewinn schlüsselt auf: realisiertes
    Netto, Gelistet (Units und Netto), Rest zum Plan-VK und Prod.-kosten.
  - **Gelistet** zeigt die offenen Einheiten der Zeile in offenen Sell-Orders;
    der Tooltip nennt den Ø Order-Preis, je Order Charakter, Ort, Units und
    Preis sowie den Abrufzeitpunkt. Verkaufszeilen an einem Hub ohne Order
    zeigen 0, andere Zeilen „—“, ganz ohne nutzbare Orderdaten „–“.
  - Fehlen die Orders einzelner Charaktere (Berechtigung, nicht geladen, nur
    teilweise geladen), nennt ein Hinweis sie: „Gelistet“ kann dann zu
    niedrig sein; hat kein Charakter nutzbare Orders, bleibt „Gelistet“
    unbekannt.
  - Marge = Prog. Gewinn ÷ (realisiertes + gelistetes + geplantes Netto).
  - Zeilen ohne Verkaufsverwendung zeigen in Verkaufs- und Gewinnspalten „—“.
- **Verkäufe aus der Wallet:** gemeinsames FIFO mit dem Handelslogbuch
  (Abschnitt „Handelslogbuch“) bei jedem Abgleich.
  - Ein Marktverkauf geht an ausgelieferte Zeilen mit „Verkauf in“ dem Hub
    des Verkaufsorts, die vor dem Verkauf fertig wurden. Der ältere Zugang
    geht vor, bei gleichem Datum das Logbuch.
  - Ein Vertrag mit genau einer Item-Sorte geht an Zeilen „Verkauf an
    Allianz“. Verträge mit mehreren Sorten oder ohne gespeicherten Inhalt und
    Überweisungen fremder Charaktere werden nur von Hand zugeordnet, als
    Ganzes an eine Zeile.
  - Gespeicherte Zuordnungen ändern sich nie. Units, die das Logbuch oder ein
    Verkaufsbeleg des Archivs nutzt, nimmt die Übersicht nicht.
  - Ist die Jobhistorie nicht lesbar, wartet der Verkaufsdurchlauf mit
    Hinweis.
- **Verkauft:** Das Popover listet die Zuordnungen (Datum, Bezug, Menge,
  Brutto, Steuer, Broker, Netto). „Lösen“ entfernt eine Zuordnung; die
  Wallet-Buchung nimmt danach an keiner automatischen Zuordnung mehr teil,
  auch nicht im Logbuch. „Manueller Verkauf“ erfasst einen Verkauf ohne
  Wallet-Buchung.
- **Nicht zugeordnete Verkäufe:** Wallet-Verkäufe produzierter Items, Verträge
  ohne eindeutige Sorte und fremde Überweisungen, die keine Zeile automatisch
  übernommen hat. „Zuordnen …“ wählt Produktion und Menge; „Keine Produktion“
  schließt eine Buchung von der Automatik aus. Ausgeschlossene stehen
  aufklappbar darunter und bleiben zuordenbar.
- **Filter und Karten:** Charakter, Zeitraum, **Kategorie** und **Anzeigen**
  (Alle, Verkauf, Weiterproduktion, Verbrauch, Nicht festgelegt, Laufend).
  Das Kategorie-Menü wählt wie in der Produktionsstatistik mehrere Jobarten
  zugleich (Fertigung, Reaktion, Erfindung, Kopieren). Dazu gibt es „Alle
  Kategorien zeigen“ und „Nur Fertigung und Reaktion“. Vorgabe sind alle; ohne
  gewählte Kategorie steht „Mindestens eine Kategorie wählen.“ statt der
  Tabelle. Die Filter, die Sammelaktionen über der Tabelle und die Zeilen der
  nicht zugeordneten Verkäufe brechen in so viele Zeilen um, wie das Fenster
  braucht; „Jobs ab“ und „Startdatum zurücksetzen“ bleiben dabei zusammen, so
  zwingt keine Steuerung das Fenster breiter als den Bildschirm. Die Karten Produktionen, Einheiten, Prog. Gewinn und Real Gewinn
  zählen ausgelieferte Zeilen mit Verkaufsverwendung in Charakter, Zeitraum,
  Kategorie und Item-Filter, unabhängig von „Anzeigen“, mit „n ohne Wert“ und
  „+ n laufend“. Ohne einen bekannten Wert zeigt eine Karte „–“.
- **Item-Filter** (Stand 07.12.2026, implementiert und automatisch geprüft;
  Regeln vom Eigentümer bestätigt, Sichtprüfung und Abnahme in der App offen):
  Das Suchfeld „Items filtern“ vorn in der Filterzeile zeigt nur Jobs, deren
  Produktname den Text enthält.
  Groß- und Kleinschreibung sowie Akzente zählen nicht, Leerzeichen am Rand
  werden ignoriert. Der Filter wirkt auf die offene Tabelle, die Gruppe
  „Abgeschlossen“, die nicht zugeordneten Verkäufe (samt ausgeschlossenen) und
  die Karten. Nicht aufgelöste Items und Verträge mit mehreren Items haben
  keinen Namen und erscheinen bei aktivem Filter nicht. Das Kreuz leert das
  Feld. Jede Eingabe leert wie jeder Filterwechsel die Auswahl. Der Text wird
  nicht gespeichert; ein Wechsel des Reiters oder Bereichs leert ihn. Findet er
  nichts, steht „Keine passenden Items“ statt der Tabelle.
- **Speicher:** Verwendungen, Handwerte, Zuordnungen, Ausschlüsse und das
  Startdatum liegen im Handelslogbuch (Schema 5 bis 7), System und
  Anlagenname der Jobs in der Jobhistorie (Schema 7).
- **Grenzen:** ESI liefert abgeschlossene Jobs nur etwa 90 Tage rückwirkend.
  ESI nennt keinen Decryptor. TE zeigt den aktuellen Stand der Blaupause. Ein
  Verkauf zwischen Fertigstellung im Spiel und dem nächsten Sync kann einem
  anderen Zugang zufallen; das lässt sich von Hand korrigieren.
  - Offene Orders und Wallet stammen aus dem letzten Sync; „Gelistet“ kann
    dem Spiel hinterherhinken. Welche Ware physisch in einer Order liegt,
    nennt ESI nicht; die Zuordnung ist eine FIFO-Annahme.
  - Relist- und Änderungsgebühren fehlen; der Broker gelisteter Units rechnet
    zum aktuellen Satz, nicht zum gezahlten Betrag. Orders außerhalb der
    konfigurierten Hubs und Corporation-Orders bleiben außen vor.
  - Eine Verwendung aus Order bleibt nach dem Ende der Order bestehen; wird
    das Produkt danach anders genutzt, muss die Verwendung von Hand
    umgestellt werden.

### Produktionsstatistik

Stand 28.11.2026: implementiert und automatisch geprüft; weder live gegen ESI
noch vom Eigentümer abgenommen. Die Eigentümerentscheide stehen in
[DECISIONS.md](Documentation/Consolidation/DECISIONS.md) (28.11.2026).

- **Quelle:** ausschließlich die ESI-Industriejobs der Charaktere
  (`/characters/{id}/industry/jobs/?include_completed=true`), also die
  wirklich gelaufenen Jobs in den Charakterslots. Planerdaten, die
  Produktionsübersicht und Corporation-Jobs fließen nicht ein.
- **Erfassung:** Jeder Charakter-Sync (Startabruf, Dashboard, Sync und Sync all
  in der Charakterliste, Verbinden eines Charakters) übergibt alle gelieferten
  Jobs an die eigene Datei `industry/industry-job-history.sqlite` im
  Datenordner (Schema 7: mit Jobkosten, Blueprint-ID, Anlage samt Anlagenname
  und Sonnensystem, den eingefrorenen Bewertungen samt Regel-Version,
  Materialwert zu Eigenkosten und Struktur-Multiplikator und den
  eingefrorenen BPC-Kosten samt Quelle und Regel-Version). Ein Job wird über
  seine Job-ID genau einmal geführt und bei jedem Abruf aktualisiert;
  gelöscht wird nichts.
  - Anlagenname und System löst der Sync wie bei den Marktaufträgen auf
    (NPC-Station oder Struktur mit Andockrecht). Ein bekannter Wert wird nie
    durch einen fehlenden ersetzt; ein neu aufgelöster Name ersetzt den
    alten. Ältere Jobs bekommen beide Werte beim nächsten Sync, solange ESI
    sie noch liefert, sonst bleiben sie unbekannt.
  - Statistik und Produktionsübersicht aus ESI-Jobs teilen dieselbe
    Bewertungskette: erst BPC-Kosten, dann die Bewertungen ausgelieferter
    Fertigungs- und Reaktionsjobs, zuletzt der Materialwert ausgelieferter
    Erfindungsjobs ab dem Startdatum der Übersicht. Dieser umfasst die
    Erfindungsinputs laut SDE × Versuche zum 30-Tage-Preis am Starttag, ohne
    Decryptor, weil ESI ihn nicht nennt. Dafür lädt die Statistik bei Bedarf
    weitere ESI-Preisreihen; sie selbst nutzt diese Bewertungen nicht.
  - Endstatus (`delivered`, `cancelled`, `reverted`) werden nie durch einen
    laufenden Stand überschrieben, ein neuerer laufender Stand nie durch einen
    älteren. Erfolgreiche Runs und das Fertigstellungsdatum werden nie durch
    einen fehlenden Wert ersetzt.
  - Beim Öffnen der Ansicht werden die zuletzt gespeicherten Job-Snapshots der
    Charaktere einmal mit übernommen, ebenfalls ohne Doppelungen.
  - Scheitert das Speichern, scheitert der Sync nicht. Die Ansicht zeigt dann
    einen Hinweis; bereits gespeicherte Jobs bleiben unverändert.
  - Beim Trennen eines Charakters bleiben seine Jobs erhalten. Er bleibt im
    Charakterfilter wählbar.
- **Grenze:** ESI liefert abgeschlossene Jobs nur etwa 90 Tage rückwirkend.
  Jobs, die vor der ersten Erfassung abgeschlossen wurden, fehlen. Läuft
  länger als etwa 90 Tage kein Sync, fehlen die in dieser Zeit
  abgeschlossenen Jobs ebenfalls.
- **Was zählt:** nur ausgelieferte Jobs (`delivered`). Laufende, pausierte,
  fertige noch nicht ausgelieferte, abgebrochene und zurückgesetzte Jobs
  zählen nicht.
- **Mengen je Kategorie:**

  | Kategorie | Runs | Produzierte Items |
  | --- | --- | --- |
  | Fertigung, Reaktion | Runs des Jobs | Runs × Ausbringung je Run laut aktivem SDE |
  | Erfindung | Versuche | erfolgreiche Runs (erfundene T2-Kopien) |
  | Kopieren | Anzahl Kopien | Anzahl Kopien |
  | Materialforschung (ME), Zeitforschung (TE) | Stufen | „—“, kein Produkt |

  Kennt das aktive SDE die Ausbringung nicht oder meldet ESI bei einer
  Erfindung keine erfolgreichen Runs, bleibt der Wert „–“ (unbekannt), nie 0.
  Enthält eine Zeile mindestens einen solchen Job, zeigt sie keine Teilsumme.
  Jobs mit einer der App unbekannten Aktivität werden nicht geraten, sondern
  gezählt und als Hinweis ausgewiesen.
- **Zeilen:** eine Zeile je Kategorie und Item, über alle gewählten
  Charaktere summiert. Item ist das Produkt; bei Forschung die erforschte
  Blaupause. Der Name ist kopierbar und trägt den Bestandsverlauf-Link und,
  wo baubar, den Hammer. Ein ungelöster Name erscheint als „Ungelöster Typ
  (ID …)“.
- **Spalten:** Kategorie, Gegenstand, Runs, Produzierte Items, Wert (ca.),
  Jobkosten, Materialwert, BPC-Kosten, Rohertrag (Markt), Rohertrag (Kette),
  Jobs (Anzahl der Jobs der Zeile) und Zuletzt (Datum der letzten Fertigstellung, die Uhrzeit steht
  im Tooltip, sortiert wird nach der genauen Zeit).
- **Jobkosten:** Summe des ESI-Felds `cost` der Jobs (Installationsgebühr plus
  Anlagensteuer), für jede Kategorie, gerundet wie der Wert, aber ohne „≈“, da
  der Betrag aus ESI genau ist. Fehlt der
  Wert bei mindestens einem Job der Zeile (vor dem 28.11.2026 erfasste Jobs,
  die ESI nicht mehr liefert), steht „–“.
- **Materialwert und Rohertrag (ca.):** nur Fertigung und Reaktion. Jeder
  ausgelieferte Job wird einmal bewertet und die Bewertung dann eingefroren:
  - Materialmenge aus dem aktiven SDE mit der Rundungsregel des Planers, mit
    der ME der benutzten Blaupause (aus den Blueprint-Snapshots der
    Charaktere über die Blueprint-ID des Jobs; ist eine Kopie inzwischen
    verbraucht, die ME, die eine frühere Bewertung desselben Jobs aus ihr
    übernommen hat), sonst der ME-Vorgabe wie beim Hammer; Reaktionen ohne
    ME. Dazu kommt der Struktur- und Rig-Bonus der in
    „Daten & Einstellungen“ konfigurierten Struktur, deren EVE-Struktur-ID die
    Anlage des Jobs ist: für Fertigung je Fertigungskategorie des Produkts, für
    Reaktionen der Reaktionsbonus, jeweils mit Sicherheitszone. Ohne passende
    Struktur gilt kein Bonus; die Statuszeile nennt die Zahl solcher Jobs.
  - Preise: nach Volumen gewichteter ESI-Durchschnitt der Region des Main
    Hubs über die 30 Tage bis einschließlich Stichtag, Summe(Tagesdurchschnitt
    × Volumen) ÷ Summe(Volumen); Stichtag ist für Material der Starttag, für
    das Produkt der Fertigstellungstag. Tage ohne Handel zählen nicht; ohne
    jeden Handel im Fenster bleibt der Preis unbekannt. Ein Tag mit nur wenigen
    gehandelten Stück verschiebt den Preis kaum.
  - Regelwechsel: Bewertungen früherer Regeln (Tagespreis, 30-Tage-Preis ohne
    Eigenkosten, Eigenkosten nur aus 30 Tagen und ohne Boni, Eigenkosten mit
    BPC-Kosten aus dem Vertragsmittelwert) werden einmal mit
    der aktuellen Regel neu berechnet, in der
    Reihenfolge der Fertigstellung, und dann wieder eingefroren; bis dahin
    zählen sie als „Jobs ohne Bewertung“.
  - Produktpreis für den Rohertrag: dein eigener Verkaufspreis, wenn du das
    Item in den 60 Tagen nach Fertigstellung verkauft hast (nach Menge
    gewichteter Ø deiner Marktverkäufe und deiner Verträge mit nur dieser
    Item-Sorte aus dem Wallet-Logbuch, vor Gebühren). Dieser Preis wird nicht
    eingefroren und folgt neuen Verkäufen; ohne Verkauf gilt der eingefrorene
    Markt-Ø. Die Statuszeile und der Tooltip nennen die Zahl der Jobs mit
    eigenem Verkaufspreis.
  - Rohertrag (Markt) = produzierte Items × Produktpreis − Materialwert −
    Jobkosten − BPC-Kosten (nur Fertigung). Fehlt ein Teil, bleibt der
    Rohertrag „–“, nie eine Teilsumme. Negative Roherträge stehen rot. Die
    Statuszeile summiert nur diesen Rohertrag; über alle Stufen einer eigenen
    Kette ergibt die Summe deren Gesamtertrag ohne Doppelzählung.
  - Rohertrag (Kette): wie der Rohertrag (Markt), aber Material, das die
    Charaktere selbst gebaut haben, zählt zu Eigenkosten. Eigenkosten je Stück
    = (Materialwert zu Eigenkosten + Jobkosten + BPC-Kosten) ÷ produzierte
    Stück aller eigenen ausgelieferten Fertigungs- und Reaktionsjobs dieses
    Materials, die bis zum Start fertig wurden (ohne Zeitgrenze), nach
    Stückzahl gewichtet;
    über die ganze eigene Kette bis zum gekauften Rohstoff. Ohne solchen Job
    gilt der Marktpreis. Eigene Jobs ohne Jobkosten oder ohne vollständigen
    Materialwert werden dabei ausgelassen. Ist ein eigener Vorprodukt-Job
    noch nicht bewertet oder fehlen ihm noch die BPC-Kosten, wartet der Job
    (Hinweis in der Statuszeile). Die Spalte wird nicht summiert, weil die
    Vorprodukte eigene Zeilen haben. Der Tooltip des Materialwerts nennt den
    Materialwert zu Eigenkosten.
  - Konnte eine Preisreihe nicht geladen werden, bleibt der Job unbewertet und
    wird beim nächsten Öffnen erneut bewertet. Ohne Main Hub gibt es keine
    Bewertung (Hinweis). Die Statuszeile zeigt „Rohertrag ≈ … ISK“, die Zahl
    der Zeilen ohne Rohertrag und der Jobs ohne Bewertung sowie während der
    Bewertung den Fortschritt der Preisreihen.
- **Wert (ca.):** grobe Größenordnung, kein Gewinn und ohne Kosten. Nur
  Fertigung und Reaktion erhalten einen Wert: produzierte Items × höchster
  Buy-Preis am Main Hub am letzten Marktbestand-Punkt (also der heutige Preis,
  nicht der zum Produktionszeitpunkt). Hat der Main Hub keine Buy-Order für das
  Item oder gibt es noch keinen Main-Hub-Punkt, gilt der ESI-Durchschnittspreis
  (ohne diesen der ESI-Referenzpreis, wie im Dashboard); solche Werte tragen
  ein „*“ und sind grau. Ohne jeden Preis oder bei unbekannten Items bleibt der
  Wert „–“, Erfindung, Kopieren und Forschung zeigen „—“. Anzeige gerundet mit
  Tsd./Mio./Mrd./Bio. und einer Nachkommastelle („≈ 12,3 Mio.“), sortiert wird
  nach dem ungerundeten Wert.
- **Gesamtwert:** Die Statuszeile zeigt „Gesamtwert ≈ … ISK“ über alle
  bekannten Werte der aktuellen Filter, dazu die Zahl der Zeilen ohne Preis
  und der Zeilen mit ESI-Ersatzpreis sowie die Zeit des Main-Hub-Punkts.
  Fehlen der Main-Hub-Punkt oder die ESI-Preise, steht ein Hinweis da.
- **BPC-Kosten:** nur Fertigung, je ausgeliefertem Job einmal ermittelt und
  eingefroren. Ein Job mit Original (laut Blueprint-Snapshot der Charaktere)
  kostet nichts. Ein Job mit Kopie, mit unklarer Art oder mit einer Blaupause,
  die nicht mehr im Snapshot steht (verbrauchte Kopie), kostet bei einer
  Blaupause, die du selbst erfindest (eigene Erfindungsjobs mit ihr als
  Produkt), die erwarteten Kosten deiner Erfindung je Run × Job-Runs:
  (Kopierkosten + Datacores und Decryptor zum Main-Hub-Preis + Erfindungsgebühr)
  ÷ (Erfolgschance × Runs je Kopie), wie bei der Bewertung eigener Kopien im
  Nettowert; die Chance folgt aus SDE, den Skills des zuletzt erfindenden
  Charakters und dem Decryptor, den ME/TE der benutzten Kopie verraten (bei
  verbrauchter Kopie die häufigste ME/TE deiner Kopien dieser Blaupause, sonst
  ohne Decryptor). Lässt sich das nicht berechnen, und bei allen anderen
  Kopien gilt der Median von Vertragspreis ÷ Runs über alle zuordenbaren
  öffentlichen Verträge mit genau einer Kopie dieser Blaupause (im
  eingestellten Regionsbereich der öffentlichen Verträge, jeder Vertrag
  einmal, bei gerader Anzahl der Mittelwert der beiden mittleren Preise) ×
  die Runs des Jobs (Eigentümerentscheid 05.12.2026). Ein einzelnes
  absurdes Angebot verschiebt den Wert damit nicht mehr. Gibt es kein
  solches Angebot, gilt 0 ISK mit Warnsymbol in der Zelle und einer Warnung in
  der Statuszeile. BPC-Kosten früherer Regeln werden einmal neu ermittelt;
  Originale und Kosten aus eigener Erfindung werden dabei unverändert
  übernommen, nur Vertragspreise folgen dem Median mit den Angeboten zum
  Zeitpunkt der Neuermittlung. Jobs mit Original werden sofort ohne Index festgehalten. Ist
  der lokale Index der öffentlichen Verträge noch nicht vollständig und
  aktuell, wartet die Ermittlung für die übrigen Jobs (Hinweis; BPC-Kosten und
  Rohertrag der Fertigung bleiben bis dahin „–“). Grenze: Originale, die nur in
  Corporation-Hangars liegen, stehen nicht im Snapshot der Charaktere und
  zählen deshalb wie Kopien.
- **Filter:** Charakter (alle oder einer, auch getrennte Charaktere), Zeitraum
  (Gesamt, letzte 30, 90 oder 365 Tage) und Kategorien (Mehrfachauswahl mit
  Häkchen, zu Beginn alle; Schnellwahl „Alle Kategorien zeigen“ und „Nur
  Fertigung und Reaktion“). Maßgeblich für den Zeitraum ist das
  Fertigstellungsdatum, ohne dieses das Endedatum des Jobs. Jobs mit
  unbekannter Aktivität werden nur gemeldet, solange alle Kategorien gezeigt
  werden.
- **Sortierung:** native Tabelle, jede Spalte sortierbar. Startsortierung:
  Kategorie in fester Rangfolge (Fertigung, Reaktion, Erfindung, Kopieren,
  ME-, TE-Forschung), darin Gegenstand A–Z. Diese Reihenfolge innerhalb der
  Kategorie bleibt auch bei absteigender Kategorie. Fehlende Werte („–“, „—“
  einschließlich fehlender Werte in „Wert (ca.)“ und ungelöste Namen) stehen
  aufsteigend hinter den bekannten, absteigend
  davor. Gleichstände löst die Kategorie-Rangfolge, dann die Type-ID. Die
  Sortierung bleibt bei Filter- und Datenwechsel erhalten.
- **Zustände:** Laden, Lesefehler, leere Auswahl und ein fehlendes SDE (Items
  aus Fertigung und Reaktion bleiben dann unbekannt) werden ausdrücklich
  angezeigt.

### Lagerbewertung und mehrere Produkte

Stand 31.10.2026. Der Stand ist automatisch geprüft, aber weder live noch vom Eigentümer abgenommen.

**Bewertung des Lagerverbrauchs:** Das Lager ändert nicht, was ein Auftrag kostet, sondern nur, was noch eingekauft und gebaut werden muss (Eigentümerentscheidung 31.10.2026).

1. Mit Lager rechnet der Planer denselben Auftrag zuerst vollständig ohne Lager. Dieser Lauf wird nicht gespeichert. Die Berechnung dauert dadurch länger.
2. Lagerwert = Produktionskosten ohne Lager − Kosten, die mit Lager noch anfallen (Einkauf, Refining, BPC/BPO, Installation, Lieferung). Er wird nie negativ; deckt die Referenz die noch anfallenden Kosten nicht, liegt die Summe entsprechend darüber.
3. Der Lagerwert wird auf die Lagermaterialien verteilt, gewichtet mit dem Einzelwert aus günstigstem Wert von Marktpreis und Versorgungskette.
4. Ist die Rechnung ohne Lager nicht vollständig, gilt dieser Einzelwert selbst: gewählte Einkaufsorte, sonst Orders von Main und Home Hub zusammen, sonst Produktionskette. Gibt es weder Orders noch Kette, bleibt der Wert unverfügbar und wird nie 0.

Die Karten zeigen den tatsächlichen Plan, die Installation zum Beispiel nur die noch anfallenden Jobs. Deshalb liegt die Materialkarte mit Lager höher, die Summe bleibt gleich. Die Karte **Lagerverbrauch** zeigt zusätzlich den Marktwert der Lagermengen als Information; er ist nicht Teil der Kosten und bleibt ohne ausreichende Markttiefe unverfügbar.

Kaufmengen, die kein ausgewählter Markt deckt, bleiben unverfügbar. Der tatsächliche Einkauf folgt weiter den gewählten Einkaufsorten.

**Plan mit mehreren Produkten:** Das Panel **Produkte im Plan** ersetzt das Szenariopanel und steht zugeklappt in Schritt 4 unter „Alle Verkaufswege im Detail“. Einzelne Produkte behalten dort das Szenariopanel.

- Die sortierbare Tabelle zeigt je Stapel (siehe „Stapel je Item“) Einheiten, Material, Installation, BPC/BPO, Logistik, Gesamtkosten, Kosten pro Item, Zielmarkt, Erlös, Gewinn und ROI; ein aufgeteilter Stapel hat den Zielmarkt „Aufgeteilt“. Eine Summe erscheint nur, wenn alle Werte bekannt sind.
- Kosten werden nach Verursachung verteilt: Material und Installation nach dem Bedarf des Produkts im Produktionsbaum, eingetragene Blueprint-Kosten bei ihrer Zeile, automatisch ermittelte nach der gebauten Menge der Produkte, die dieses Item bauen, und die Lieferung nach der Fracht der Transportverträge bzw. Flüge und den Kaufmengen der Produkte. Am Home Hub Gekauftes bekommt also keinen Lieferanteil. Die Anteile ergeben exakt die Plansumme. Gespeicherte Pläne behalten ihre Anteile bis zur nächsten Berechnung.
- Für das markierte Produkt stehen dort Vorschlag, die Szenarien und der Allianzverkauf; bei einem aufgeteilten Stapel sind alle genutzten Verkäufe hervorgehoben. Der Entwurf liegt in `planner.product-decisions.draft.v1`, das Ergebnis im Plan-Snapshot (`productEconomics`, `productDecisions`).

**Planer-Archiv:** Jede früher erfasste Zeile trägt Kostenanteile, Zielmarkt und Szenario ihres Produkts. Beim eingestellten Verkauf gelten Steuer, Broker, Preis und Ausgangstransport des Hubs, beim Sofortverkauf Preis und Steuer ohne Broker, beim Vertragshandel Preis und Vertragsgebühr in der Steuerspalte. Eine Wahl ohne Szenario bleibt beim eingestellten Verkauf. Beim Allianzmarkt gelten der Allianzpreis, die Allianzgebühr (Steuerspalte, Broker nicht anwendbar) und die Lieferung als Logistik, und der erwartete Erlös gilt nur für die abgenommene Menge. Der Haken „Vollständig verkauft“ setzt die abgenommene Menge, das Feld „Verkauft“ bleibt bis zur produzierten Menge frei editierbar. Allianzmarkt ohne Preis und, bei mehreren Produkten, ein Produkt ohne Zielmarkt zeigen die Kosten, aber keinen Vorschlagspreis und keinen erwarteten Gewinn; ein von Hand eingetragener Preis gilt weiter. Einzelne Produkte ohne Zielmarkt behalten den Main-Hub-Vorschlag. Steht ein manueller Transport oder eine Vertragsgebühr aus, steht vor dem Gewinn „~“ mit einem Hinweis auf das vorläufige Ergebnis. Zeilen aus älteren Snapshots behalten ihre Werte.

Das Archiv hat eine Zeile je Eingabezeile, auch wo Schritt 4 sie zu einem Stapel zusammenfasste. Jede Zeile trägt ihre eigenen Kosten und ihren Anteil nach Einheiten am Erlös des Stapels. Ist der Stapel aufgeteilt oder geht ein Stapel aus mehreren Zeilen an den Allianzmarkt, gilt je Zeile der Bruttoerlös je produzierter Einheit über alle Teile, die effektive Gebührenquote in der Steuerspalte (Broker nicht anwendbar) und der Transportanteil nach Einheiten; das Ziel heißt bei Aufteilung „Aufgeteilt“.

Die Verkaufsstrategien bestehen an Main Hub, Home Hub und Koalitions-Hub jeweils
aus Sofortverkauf in vorhandene Buy Orders, eingestelltem Verkauf über Sell
Orders und öffentlichem Vertragshandel. Einen getrennten Direkthandel zwischen
Spielern gibt es im Planner nicht mehr. Jeder konfigurierte Hub besitzt einen
eigenen ortsgebundenen Marktsnapshot und seinen eigenen
Händler-/Gebührennachweis. Die Ergebnisstufe zeigt diese neun Strategien nur
noch als kompakte Vorschaukarten mit **absolutem Gewinn** und **ROI**. Die
gemeinsamen Produktions- und Main-Hub→Home-Hub-Kosten werden nicht in jeder
Karte wiederholt. Beim Main-Hub-Verkauf enthält die Szenariosumme weiterhin den
Materialtransport vom Main Hub zur Produktion und den Rücktransport des
Fertigprodukts zum Main Hub. Home-Hub-Verkäufe enthalten nur den gemeinsamen
Hintransport; Verkäufe am Koalitions-Hub ergänzen den zutreffenden Transport
vom Produktionsort zum Koalitions-Hub. Diese Unterschiede bleiben vollständig
in Gewinn und ROI eingerechnet, auch wenn ihre Detailzeilen nicht mehr in jeder
Vorschau wiederholt werden. Ausstehender manueller Transport oder eine noch
unbekannte persönliche Vertragsgebühr wird als vorläufig gekennzeichnet und
niemals als 0 ISK behandelt. Verbotene Routen sowie unbekannte Volumen, Tarife
oder Marktdaten lassen die abhängigen Vorschauwerte ausdrücklich
**Nicht verfügbar**.

In der aufgeklappten **EVE shopping list** zeigt der Bereich
**Kaufort-Hinweis · Mineralien und Mondmaterialien** für jede Mineral- und
Mondmaterial-Position:

- den günstigsten konfigurierten Kaufort aus der bereits geladenen Mineralien-
  bzw. Mondmaterial-Kaufanalyse,
- den Stückpreis dort,
- den gewichteten Main-Hub-Stückpreis des Plans,
- die Differenz je Einheit (negativ heißt günstiger).

Weitere Eigenschaften:

- **Analyse-Stand:** Je Analyse steht der Zeitpunkt. „Veraltet“ erscheint, wenn
  die Analyse nicht mehr zur aktuellen Marktkonfiguration passt; ohne Analyse
  steht „Analyse nicht geladen“.
- **Fehlende Werte:** Ein Material ohne frisches Angebot bleibt ausdrücklich
  ohne Kaufort. Ohne vollständige Main-Hub-Markttiefe bleibt die Differenz
  unverfügbar.
- **Bedienung:** Die Tabelle ist sortierbar, unbekannte Werte stehen aufsteigend
  am Ende. Material- und Ortsnamen sind kopierbar.
- **Multibuy:** Je empfohlenem Kaufort gibt es einen Export
  **Multibuy kopieren · Ort** mit demselben Zeilenformat wie der
  Main-Hub-Export.
- **Rechnung:** Der Hinweis ist nur Entscheidungshilfe und startet keinen
  ESI-Abruf. Plankosten, Einkaufsliste und Main-Hub-Multibuy bleiben
  unverändert Main-Hub-basiert.

Für jede transportierte Einheit gilt ausschließlich das verpackte Volumen.
Quelle ist zuerst das tatsächlich importierte `packagedVolume` des aktiven SDE
(Eigentümerentscheidung vom 23.10.2026; im Build 3632936 vorhanden für 26.347
von 27.309 veröffentlichten Typen). Nur für Typen ohne SDE-Wert lädt der
Planner das öffentliche ESI-Typfeld `packaged_volume`, mit begrenzter
Parallelität. Das entpackte `volume` dient niemals als Ersatz. Der Planner
ermittelt die begrenzte Menge aller für den Produktionsgraph benötigten Typen
und friert die Werte als eigenen Quellensnapshot ein (`CCP SDE`,
`ESI universe types` oder beides). Fehlt ein verpacktes Volumen in beiden
Quellen, bleibt die betroffene Logistik unverfügbar. Für die am 13. August
2026 live geprüfte Hulk liefert CCP
3.750 m³ je verpacktem Schiff: zehn Hulks ergeben somit 37.500 m³ und passen in
einen 350.000-m³-Vertrag. Das entpackte Volumen von 150.000 m³ je Hulk wird
nicht mehr verwendet.

Jeder neu berechnete Transportvertrag speichert außerdem seine tatsächlich
zugeteilten Frachtpositionen mit Gegenstand, Menge, Volumen und anteiliger
Sicherheitsleistung. Die aufgeklappte Logistikkarte zeigt diese Positionen;
aufgelöste Gegenstandsnamen sind über die gemeinsame EVE-Kopierfunktion direkt
kopierbar. Damit lässt sich der Main-Hub-Einkauf mit der Lieferung zum Home Hub
abgleichen und es ist sichtbar, ob direkte Mineralien oder komprimiertes Erz
transportiert werden. Ältere gespeicherte Pläne ohne diese Positionen bleiben
lesbar; fehlender historischer Inhalt wird nicht nachträglich erfunden.

Für die Vertragsanzahl wird zuerst der durch komprimiertes Erz gedeckte
Mineralbedarf aus den direkten Mineralpositionen entfernt. Erst danach werden
das Erz und alle verbleibenden Main-Hub-Einkäufe zu einer gemeinsamen Fracht
für die konfigurierte Route **Main Hub → Home Hub** zusammengeführt und nach
dem Vertragsvolumen geteilt. Die Refining-Struktur ist der betriebliche Ort der
Aufbereitung, erzeugt aber keinen zusätzlichen künstlichen Langstreckenvertrag;
eine lokale Verteilung innerhalb des Home-Hub-Systems gehört nicht zu dieser
konfigurierten Strecke.

Die gemeinsame Vertrags- und Positionsaufschlüsselung steht einmalig in der
Kostenkarte unter **Lieferung · Main Hub → Home Hub** bereit. Ihre Anzahl stammt
ausschließlich aus den tatsächlich nach der Erzentscheidung erzeugten
Vertragsabschnitten; dadurch kann dieselbe Route nicht mehr mit widersprüchlichen
Anzahlen in mehreren Szenariokarten erscheinen. Ist der Erzvergleich aktiviert,
aber noch nicht ausführbar, zeigt der aktuelle Plan den konkreten ersten
Sperrgrund und den Berechnungszeitpunkt. Nach einer Einstellungsänderung ist
**Berechnen** erneut auszuführen. Die eigenständige Logistikseite lädt bei
mehreren Production Bases ausschließlich die gespeicherte Konfiguration der
aktuell aktiven Basis; eine nur zeitlich jüngere fremde Basis darf deren Werte
nicht überschreiben.

Zeilen der Produktionshistorie behalten dagegen die beim damaligen Speichern
ermittelten Logistik- und Refiningwerte. Aktuelle Tarife, Anlagen oder
Erzentscheidungen schreiben diese historischen Nachweise nicht nachträglich um.

**Transport je Strecke im Planner:** Main → Home (Einkauf, Make-or-Buy,
Erzvergleich), Home → Main (Verkauf am Main Hub), Home → Coalition und die
Strecken der Vergleichsmärkte folgen ihrer Regel in der
[Streckenübersicht](#logistik-strecken-services-und-eigene-sprünge). Eine
Service-Route zeigt in der Kostenkarte Route, Formel, Collateral-Satz,
angewendeten Mindestpreis und Rush; eigene Flüge zeigen Route, Flüge,
Isotope und Kosten je Herkunft. Der Hauptschalter schaltet alle
Transportkosten des Planners ein oder aus. Dieselben Regeln gelten für den
Main-→-Home-Transport der Reaktionen. Ein selbstspringendes Capital springt
immer auf eigenem Rumpf, auch wenn die übrige Fracht per Service-Route fährt,
bei einem Highsec-Hub ab bzw. bis zu dessen Sprungpunkt (siehe
[Capitals](#logistik-strecken-services-und-eigene-sprünge)); ohne eigenen Jump
Freighter (Pilot) bleibt es blockiert.

### Logistik: Strecken, Services und eigene Sprünge

Eigentümerentscheide vom 29.11.2026, Herkunft in
[DECISIONS](Documentation/Consolidation/DECISIONS.md), Vertrag in
[PRODUCTION_BASIS.md](Documentation/PRODUCTION_BASIS.md#logistics-routes-service-or-own-jump).
Stand: implementiert und automatisch geprüft, vom Eigentümer noch nicht abgenommen.

Es gibt nur noch zwei Wege: eine eingerichtete **JF-Service-Route** oder den
**eigenen Jump Freighter**. Der frühere Profil-Kurier (Tarif je m³, 0,5 %,
1-Mio.-Rundung), die Ersatzwerte je Etappe und feste Sprungroutenprofile
entfallen.

- **Seite Daten & Einstellungen → Logistik**, von oben nach unten:
  1. **Strecken:** Hauptschalter „Transportkosten in Berechnungen
     einbeziehen“ (Planer, Hub-Chancen, Reaktionen, Lagerverkauf; der Handel
     rechnet immer mit Transport), Unterschalter „Einkäufe zum Home Hub“,
     Beispielfracht (Vorgabe 10.000 m³ und 1 Mrd. ISK Collateral) und eine
     sortierbare Tabelle mit allen Strecken: Main → Home, Home → Main,
     Home → Coalition, Coalition → Home, Main ↔ Coalition direkt nur bei
     direkter Führung, jeder Vergleichsmarkt → Home. Je Zeile stehen Regel,
     Rush, die genutzte Route oder der Sprung bzw. der Grund der
     Nichtverfügbarkeit und die Beispielkosten. Darunter die Wahl, ob
     Main ↔ Coalition über Home oder direkt läuft.
  2. **JF-Services:** Routentabelle, Mindestpreis-Vorgabe und Routenrechner
     (siehe [JF-Service-Routen](#jf-service-routen)).
  3. **Eigene Sprünge:** „Eigener Jump Freighter vorhanden“, Rumpf, Pilot
     und nutzbare Ladung; **Sprungpunkte** je Highsec-Markt (Main Hub und
     Vergleichsmärkte); Abschnitt **Capitals** mit den Regeln unten.
- **Regel je Strecke:**
  - **Automatik** (Standard): die günstigste passende aktive Service-Route,
    sonst der eigene Jump Freighter. Ein Service geht vor, auch wenn der
    Sprung billiger wäre.
  - **Nur Service:** ohne passende Route bleibt die Strecke mit Grund
    unverfügbar.
  - **Nur selbst springen:** immer der eigene Jump Freighter.
- **Eigener Jump Freighter:** ein Rumpf, Pilot und eine Ladung für alle
  Strecken, auf denen gesprungen wird. Die Route rechnet DOTLAN automatisch
  vom Sprungpunkt bzw. Hub-System aus; die Gate-Strecke zum Highsec-Markt
  kostet keinen Treibstoff. Treibstoff zum Mittel der vier
  Main-Hub-Isotopenpreise, je Einwegflug; ein Rückflug ist nicht enthalten.
  Mengen zahlen jeden angefangenen Flug, Stückschätzungen den Anteil bei
  voller Ladung.
- **Sprungpunkt:** ein Lowsec-System je Highsec-Markt. Ein Highsec-Markt
  ohne Sprungpunkt ist für eigene Sprünge unverfügbar. Ist der
  Sicherheitsstatus nicht abrufbar, versucht die App die direkte Route;
  scheitert sie, steht „nicht verfügbar“ mit Grund.
- **Capitals** (Eigentümerentscheid 30.11.2026 zum Sprungpunkt):
  - Gebaute Jump Freighter, Carrier, Dreadnoughts, Force Auxiliaries,
    Supercarrier, Titans und Capital Industrial Ships sind nie Fracht. Jeder
    Rumpf springt selbst vom Home Hub zum Coalition Hub; andere Strecken
    rechnen keine Capital-Sprünge.
  - DOTLAN rechnet die Route je Schiffstyp mit dem Sprungpiloten, nach
    derselben Endpunktregel wie die Fracht: Sprungpunkt eines Highsec-Hubs,
    sonst das System des Hubs; ein Highsec-Hub ohne Sprungpunkt lässt die
    Capital-Route mit Grund unverfügbar. Treibstoff = Menge je Rumpf × Rümpfe
    zum Mittel der vier Main-Hub-Isotopenpreise, ohne Rückflug.
  - Das gilt unabhängig von der Regel der Strecke Home → Coalition, auch wenn
    die übrige Fracht per Service-Route fährt. Ohne eigenen Jump Freighter
    oder geeigneten Piloten bleibt der Coalition-Verkauf gesperrt.
  - Die Logistikseite erklärt das im Abschnitt **Capitals** unter
    „Eigene Sprünge“.
- **Hub-Chancen:** Liegt die Anlage nicht am Home Hub, entsteht kein
  zusätzlicher Transport, sondern ein Hinweis.
- **Übernahme alter Einstellungen:** Beim Start wandelt die App vollständige
  Ersatzwerte einmalig in Service-Routen um (Name „<Strecke> (übernommen)“,
  Anbieter „Ersatzwert“, Formel „Summe“, kein Mindestpreis). Der Main-seitige
  Endpunkt eines festen Profils wird Sprungpunkt des Main Hubs, wenn keiner
  gesetzt ist. Gespeicherte Strecken auf „Profil-Kurier“ folgen der Automatik.
  Alte Felder bleiben lesbar; gespeicherte Pläne und Scans zeigen ihre
  eingefrorenen Werte weiter.
- **Fehlende Daten:** fehlende Route, Pilot, Isotopenpreis, DOTLAN-Antwort
  oder Sprungpunkt ergeben „nicht verfügbar“ mit Grund, nie 0 ISK.

### JF-Service-Routen

Eigentümerentscheide vom 28.11.2026, Vertrag in
[PRODUCTION_BASIS.md](Documentation/PRODUCTION_BASIS.md#jump-freighter-service-routes).
Stand: implementiert und automatisch geprüft, vom Eigentümer noch nicht abgenommen.

- **Pflege:** Unter **Daten & Einstellungen → Logistik → JF-Service-Routen**
  stehen Routen wie bei öffentlichen Kurierrechnern: Anbieter, Gruppe,
  Routenname, Aktiv, Pickup- und Delivery-Sonnensysteme, Rate ISK/m³,
  Collateral-Steuer, Formel, Max-Volumen (Vorgabe 350.000 m³), Max-Collateral,
  Mindestpreis und Rush-Aufschlag je Vertrag. Leere Felder bedeuten „kein
  Limit“, „kein Mindestpreis“ bzw. „Rush nicht verfügbar“. Die Tabelle ist in
  jeder Spalte sortierbar; fehlende Werte stehen aufsteigend hinten, die Routen-ID
  entscheidet bei Gleichstand. Systemnamen sind kopierbar. Eine unvollständige
  Route bleibt sichtbar, wird aber nicht genutzt.
- **Formel je Route:** „höherer Wert“ = max(Volumen × Rate, Collateral × Steuer)
  (Vorgabe neuer Routen) oder „Summe“ = Volumen × Rate + Collateral × Steuer.
  Danach gilt je Vertrag der Mindestpreis, dann kommt Rush voll hinzu.
- **Zuordnung:** automatisch über Sonnensysteme. Eine Route passt zu einer
  Strecke mit Regel „Automatik“ oder „Nur Service“, wenn sie aktiv und vollständig ist, das System des
  Start-Hubs unter Pickup und das des Ziel-Hubs unter Delivery steht; bei
  Vergleichsmärkten ist der Markt der Start und der Home Hub das Ziel. Passen
  mehrere, gilt je Fracht die günstigste; bei Gleichstand Gruppe, Name,
  Anbieter, ID. Maßgeblich sind die Hub-Rollen der Etappe, nicht die konkrete
  Anlage. Ein Hub ohne bekanntes Sonnensystem passt zu keiner Route.
- **Ohne passende Route** springt bei „Automatik“ der eigene Jump Freighter;
  bei „Nur Service“ bleibt die Strecke mit Hinweis unverfügbar. Frühere
  Ersatzwerte sind seit 29.11.2026 eigene Service-Routen.
- **Rush:** Schalter „Rush verwenden“ je Etappe und je Vergleichsmarkt. Dann
  kommen nur Routen mit Rush in Frage; der Aufschlag zählt voll je Vertrag,
  auch bei Sammelfracht. Bietet keine passende Route Rush an, springt bei
  „Automatik“ der eigene Jump Freighter; bei „Nur Service“ bleibt die Strecke
  mit Hinweis unverfügbar.
- **Max-Collateral:** Die Fracht wird in ganzen Stückzahlen auf Verträge
  verteilt, die Max-Volumen und Max-Collateral einhalten. Ein einzelnes Item
  über dem Collateral-Limit braucht eine manuelle Übergabe und zählt nie als 0.
- **Mindestpreis und Sammelfracht:** Die Logistikeinstellungen geben vor, ob je
  Vertrag der Mindestpreis gilt („Mindestpreis je Vertrag anrechnen“, Standard)
  oder nur der anteilige Preis (Sammelfracht). Handel, Hub-Chancen,
  Lagerverkauf und Reaktionen folgen der Vorgabe; der Planner kann sie je Plan
  in Schritt 1 („Sammelfracht: nur anteilige Kosten“) überschreiben und
  speichert die Wahl im Plan. Stückschätzungen (Handel-Kacheln,
  Doktrin-Import/Stück, Einkaufsort-Wahl, Build/Buy-Vorbewertung) rechnen
  immer anteilig ohne Mindestpreis und Rush.
- **Rechner:** Der Routenrechner simuliert für eine gewählte Route (auch
  inaktiv) Volumen, Collateral und Rush: Vertragsanzahl, Volumen- und
  Collateral-Anteil, angewendeter Mindestpreis, Rush, Preis je Vertrag und
  Summe. Über einem Limit teilt er gleichmäßig auf mehrere Verträge.
- **Anzeige:** Die Streckenübersicht nennt je Strecke die genutzte Route oder
  warum keine passt. Die Logistikkarte des Planners zeigt Route,
  Formel, Collateral-Satz, angewendeten Mindestpreis und Rush je Vertrag.
- **Speicherung:** Routen und Vorgabe liegen in der Production Basis.
  Hub-Chancen-Scans frieren die aufgelösten Hub-Systeme und eigenen Sprünge
  mit ein. Ältere Pläne und Scans laden unverändert und zeigen ihre damaligen
  Werte.

Der eigene Jump Freighter rechnet auf jeder Strecke, deren Regel ihn
verwendet (siehe [Logistik](#logistik-strecken-services-und-eigene-sprünge)),
Sprungtreibstoff statt eines Vertragspreises. Auf der Strecke
**Home Hub → Coalition Hub** werden normale
Produkte als Fracht eines auswählbaren Jump Freighters transportiert;
wählbar sind Rhea, Nomad, Anshar und Ark. Ein selbst sprungfähiges, im Plan
gebautes Capital wird dagegen vor der Frachtaufteilung entfernt und erhält je
fertiggestellter Hülle einen eigenen Sprungplan. Das gilt insbesondere auch für
einen gebauten Jump Freighter und für die Rorqual. Ein normaler Freighter ist
nicht selbst sprungfähig und wird deshalb nicht durch diese Regel zu einem
Selbstspringer erklärt.

Für die Frachtstrecke priorisiert die automatische Pilotenwahl zuerst die
Reichweite aus Jump Drive Calibration und danach den günstigsten
Kraftstofffaktor aus Jump Fuel Conservation und Jump Freighters. Für andere
Capital-Selbstsprünge werden Jump Drive Calibration und Jump Fuel Conservation
verwendet; die dritte DOTLAN-Skillstelle bleibt 0, weil Jump Freighters deren
Treibstoff nicht reduziert. Ein **gebauter Jump Freighter**, der selbst zum
Koalitions-Hub springt, verwendet dagegen wie der Frachtflug alle drei Skills
und wird weiterhin nicht als eigene Fracht behandelt. Veraltete, gesperrte oder fehlende Skilldaten gelten
nicht als geeignet. Die konkrete Berechtigung, jede einzelne Capital-Hülle zu
fliegen, ist noch kein automatisch bestätigter Nachweis und bleibt vor dem
tatsächlichen Transport mit EVE abzugleichen.

Die App löst die Sonnensysteme der Hubs über CCP ESI auf. Frachtflüge und
selbstspringende Capitals (Jump Freighter, Carrier, Dreadnought, Force
Auxiliary, Supercarrier, Titan, Capital Industrial) nutzen seit 29.11.2026
immer die automatische DOTLAN-Route für das tatsächliche Schiff und den
gewählten Piloten, bei einem Highsec-Hub ab oder bis zu dessen Sprungpunkt
(seit 30.11.2026 auch für Capitals). Feste Sprungroutenprofile werden nicht
mehr gepflegt und nicht mehr genutzt; gespeicherte Profile bleiben lesbar.

Eine DOTLAN-Seite, die sich zu einer Route auswerten ließ, gilt während der
App-Laufzeit höchstens 24 Stunden (Eigentümerentscheid 03.11.2026). Der
Schlüssel ist die Abfrage-URL aus Start, Ziel, Schiff und den drei
Skill-Stufen. Ein Fehler oder eine
nicht auswertbare Seite wird nie gespeichert. Der Nachweis nennt den Zeitpunkt
des tatsächlichen Abrufs. Planer, Handel und Logbuch-Abgleich teilen diesen
Speicher.

Der gespeicherte Nachweis enthält die Routenquelle, sämtliche geprüften
Abschnitte und Quelllinks, Lichtjahre und die Isotopenmenge pro Flug oder pro
selbstspringender Hülle. Die
nutzbare Frachterkapazität ist eine sichtbare Planannahme mit 350.000 m³ als
änderbarem Ausgangswert. Daraus werden nur für normale Fracht die benötigten
Einwegflüge und deren konkrete Positionen berechnet. Capitals verbrauchen diese
Kapazität nicht; ihre eigene DOTLAN-Menge wird mit der gebauten Hüllenzahl
multipliziert. Ein Rückflug ist nicht enthalten.

Als Grundpreis dient wie vorgegeben das arithmetische Mittel der jeweils
niedrigsten aktuellen Main-Hub-Verkaufsorder für Helium, Oxygen, Nitrogen und
Hydrogen Isotopes. Die Strategiekarte zeigt alle vier Preise, den Mittelwert,
den tatsächlich von jedem Schiff verwendeten Isotopentyp, Menge je Flug oder
Hülle, Gesamtmenge und Gesamtkosten. Fehlt eine Route, ein geeigneter Pilot, ein
verpacktes Volumen oder auch nur einer der vier Preise, bleibt Route 2 und damit
die vollständige Coalition-Rentabilität ausdrücklich unverfügbar. Ein
DOTLAN-Formatwechsel darf weder 0 ISK noch einen Service-Preis als
vermeintliches Ergebnis erzeugen. Ohne eigenen Jump Freighter blockiert
ein selbstspringendes Capital die Coalition-Berechnung ausdrücklich, statt
unbemerkt in einen gewöhnlichen Transportvertrag zu fallen.

Jede Strategiekarte zeigt ihre Abzüge genau einmal: Ein Sofortverkauf verwendet
vollständig gedeckte Kauforders, zieht die orts- und händlerbezogene
Verkaufssteuer ab und hat 0 ISK Brokergebühr. Ein eingestellter Verkauf verwendet
den niedrigsten aktuellen Verkaufsorderpreis als Referenz und zieht
Verkaufssteuer plus Brokergebühr ab. Der Vertragshandel verwendet
nicht den Marktpreis, sondern den niedrigsten Stückpreis eines passenden
öffentlichen Item-Exchange-Vertrags. Passend bedeutet: genau der angebotene
Produkttyp, genau eine Angebotsposition, keine angeforderte Position und ein
positiver zuordenbarer Vertragspreis. Bündel und Tauschforderungen werden
ausgeschlossen. Bei vollständig frischem, nicht abgeschnittenem
Public-Contracts-Index ist dies der niedrigste belegte Stückpreis des
importierten Universums. Während ein Index aktualisiert wird oder noch
unvollständig ist, darf ein bereits beobachtetes passendes Angebot als
ausdrücklich **vorläufige Vertragsschätzung** verwendet werden. Die Karte
behauptet dann kein vollständiges universumsweites Minimum. Wurde für einen
Produkttyp noch kein passendes Angebot beobachtet, bleiben Vertragserlös und
abhängige Werte unverfügbar; ein fehlendes Angebot wird nie zu 0 ISK. Ein
optionales `allowedRegionIDs`-Feld hält die Projektion bereits für eine spätere
Auswahl erlaubter Preisregionen offen; die Oberfläche verwendet derzeit bewusst
das gesamte Universum. Der **Vertragshandel** modelliert einen
tatsächlich öffentlich eingestellten Vertrag. Er setzt die beiden Marktgebühren
auf 0 ISK und zieht stattdessen den im Marktprofil des Hubs bestätigten,
zusammengefassten nicht erstattbaren Vertragsgebührensatz ab. Der Satz kann
weiterhin manuell eingetragen werden. Zusätzlich kann **Tradergebühren aus ESI
aktualisieren** für den gewählten Händler dessen persönliche Verträge und
Wallet-Journal der jüngsten ESI-Historie (derzeit ungefähr 30 Tage) gemeinsam
auswerten. Die Zuordnung ist nur vollständig, wenn ein abgeschlossener eigener
öffentlicher Item-Exchange-Vertrag, seine positive Vertragssumme, der exakte
Handelsort und die Journalbuchungen über dieselbe `contract_id` zusammenpassen.
Als nicht erstattbare Gebühr zählt ausschließlich
`contract_brokers_fee + contract_sales_tax`; `contract_deposit` und
`contract_deposit_refund` werden getrennt nachgewiesen und nicht abgezogen. Eine
zusammengefasste `contract_deposit_sales_tax`-Buchung bleibt mangels eindeutiger
Trennung unvollständig. Dafür müssen die SSO-Scopes
`esi-contracts.read_character_contracts.v1` und
`esi-wallet.read_character_wallet.v1` vorliegen.

Eine vollständige Beobachtung wird mit Vertrags-ID, Händler, Ort, Zeitpunkt,
Vertragspreis und beiden Gebührenbestandteilen im Marktprofil hinterlegt, aber
nicht automatisch als Planungssatz aktiviert. Erst **Beobachteten Satz für die
Planung verwenden** bestätigt den daraus berechneten Quotienten
`(Brokergebühr + Vertragsverkaufssteuer) / Vertragspreis`. Ein anderer Händler
oder Handelsort verwirft den ortsgebundenen Nachweis und den zuvor bestätigten
Satz. Fehlende Scopes, kein passender Vertrag, unvollständige Buchungen oder ein
ESI-Fehler ersetzen weder einen gespeicherten manuellen Wert noch einen
bestätigten Satz und werden niemals als 0 % interpretiert. Die Beobachtung ist
ein historischer Nachweis, kein Angebot für einen hypothetischen neuen Vertrag.
Grundlage sind der offizielle CCP-Ablauf für
[Tauschverträge](https://support.eveonline.com/hc/de/articles/206758389-Tauschvertrag)
und die im offiziellen [ESI API Explorer](https://developers.eveonline.com/api-explorer)
veröffentlichten Vertrags- und Wallet-Journal-Felder.

Fehlt ein bestätigter Satz,
weist die Karte Erlös, Gewinn, Marge und ROI als vorläufige Werte **vor
öffentlicher Vertragsgebühr** aus und fordert zur Hinterlegung des von EVE
angezeigten persönlichen Satzes auf. ESI liefert den Preis öffentlicher
Verträge, aber kein persönliches Angebot für die Gebühr eines neu erstellten
Vertrags. Eine rückzahlbare Vertragseinlage wird nicht als Kosten behandelt.
CCP veröffentlicht in den aktuell geprüften Supportartikeln keine hinreichend
vollständige aktuelle Formel, deshalb wird keine historische Prozentregel
erfunden. Route 1 und eine gegebenenfalls zum Home- oder Koalitions-Hub nötige
Route 2 bleiben in beiden Fällen Bestandteil der Szenariokosten.

Beim Bruttowert nennt jede Karte die Preisquelle ausdrücklich:
**Bruttoerlös · Markt** oder **Bruttoerlös · Öffentliche Verträge**.
Fehlt in einem gespeicherten Altplan noch die ausdrückliche ausgehende
Routenbewertung, fordert die Karte eine Neuberechnung an; Transport wird nicht
als kostenlos ergänzt und Szenariogesamtkosten sowie Gewinn bleiben unbekannt.

Der Hauptplaner beginnt seine Ergebnisdarstellung mit einer kompakten
**Finanzübersicht**. Materialbeschaffung, Lagerverbrauch, BPC/BPO,
Installation, Lieferung vom Main Hub zum Home Hub, Produktionszwischensumme
Produktionskosten inklusive Lieferung und **Kosten pro Item** stehen als
eigenständige adaptive Karten nebeneinander und bei schmalerem Platz untereinander. Jede Karte ist
vollständig aufklappbar. Ihre Detailansicht zeigt die tatsächlich verwendeten
Teilbeträge, Gleichungen, BPC-/BPO-Zuordnungen beziehungsweise die vollständige
Logistikroute. Lagerverbrauch und Refining-Gebühr sind ausdrücklich als bereits
in der Materialbeschaffung enthalten markiert und werden nicht erneut addiert.
Unbekannte Teilwerte bleiben unbekannt. Die Materialkarte heißt
**Material-Wiederbeschaffungswert (Main Hub)** nur, wenn alle gekauften
Einheiten vom Main Hub kommen und weder Refining noch eine andere
Lagerbewertung greift; kauft der Planner an einem anderen gewählten
Einkaufsort, etwa am Home Hub, heißt sie **Gewählte Materialbeschaffung**, und
die Erklärung der gekauften Materialien nennt die gewählten Einkaufsorte.
Die letzte Karte **Kosten pro Item** zeigt groß den **Mindestverkaufspreis
inklusive Gebühren** und darunter die Produktionskosten pro Einheit (siehe oben)
ohne Gebühren, beide mit bis zu zwei Nachkommastellen. Sind die Gebührensätze
unbekannt, zeigt die Karte groß den Wert ohne Gebühren und kennzeichnet ihn als
„vor Marktgebühren“. Mindestverkaufspreis = Kosten pro Item ÷
(1 − Verkaufssteuer − Maklergebühr), also die
Umkehrung der Nettoerlösregel des eingestellten Verkaufs; eine Verkaufsorder zu
diesem Preis deckt genau Produktion, Lieferung, Verkaufssteuer und Maklergebühr.
Die Sätze stammen aus den Szenarien „Eingestellter Verkauf“ (gemeinsame
Einstellung). Gebühren für Preisänderungen und Weitertransport zu einem anderen
Hub sind nicht enthalten. Bei mehreren Produkten weist die Karte beide Werte
ausdrücklich als zusammengefasste Durchschnitte aus. Die Details nennen
Produktionskosten inklusive Lieferung, erzeugte Einheiten, die Gebührensätze und
den Mindestverkaufspreis; sind Kosten oder Sätze unbekannt, bleibt der
jeweilige Wert „nicht verfügbar“.

Die neun kompakten Verkaufsszenarien zeigen zunächst nur absoluten Gewinn und
ROI. Ein Klick auf die jeweilige Karte öffnet wieder die vollständige
Szenariomaske mit kopierbarem Verkaufsort, Ausgangsroute, Szenariokosten,
Bruttoerlös, Steuer, Broker- oder Vertragsgebühr, Nettoerlös, Gewinn, Marge,
ROI, Rechengleichungen und den verwendeten Markt- oder Vertragsquotes. Jeder
Main-, Home- und Koalitions-Hub-Modus behält seinen eigenen Offenlegungszustand;
das Öffnen einer Karte verändert keine Kalkulation.
Im geschlossenen Zustand ist die gesamte verfügbare Kartenhöhe einschließlich
der zuvor leeren Restfläche anklickbar. Auch die übrigen aufklappbaren Bereiche
verwenden die gemeinsame vollbreite Offenlegungssteuerung; ein Klick auf eine
sichtbare EVE-Namens-Kopiersteuerung bleibt davon getrennt.

Für Schiffe der SDE-Produktionsklasse **Capital** mit den Gruppen Carrier,
Dreadnought, Force Auxiliary, Supercarrier, Titan oder Capital Industrial wird
eine Rückführung und Marktverkaufsstrategie am Highsec-Main-Hub als **nicht
zulässig** behandelt. Sie erhält weder einen fiktiven Transportpreis noch eine
Gewinnberechnung. Home- und Koalitions-Hub bleiben nutzbar, wenn sie als
erreichbare Verkaufsorte konfiguriert sind. Freighter und Jump Freighter bleiben
als reguläre Highsec-Ausnahmen erlaubt. Diese Regel folgt CCPs dokumentierter
mechanischer Highsec-Beschränkung für die meisten Capitals; ein nicht erreichbarer
Hub wird nicht durch einen Vertrag künstlich erreichbar gemacht.

Für NPC-Stationen in Exordium (ESI-Region `10001004`) enthält die Gebühr des
eingestellten Verkaufs zusätzlich den CCP-Aufschlag von 5 % für nicht sofort
nicht. Sofortverkauf und Vertragshandel erhalten diesen Aufschlag
nicht. Maßgeblich ist die ortsgebundene Gebührenregel
`ccp-market-fees-2026-08-13`; fehlende Händler-, Standing- oder Ortsdaten
bleiben unverfügbar und werden nicht als 0 angenommen.

Für eine Berechnung werden gültige Kauf- und Verkaufsorders je Typ einmal
gefiltert und preislich sortiert; Kauf-, Lager-, Ersatzwert-, Make-or-Buy-,
Logistik- und Verkaufsszenarien verwenden danach dieselbe unveränderliche
Orderbuchprojektion. Systemkostenindizes werden ebenfalls einmal nach System
und Aktivität indiziert. Diese Vorbereitung verändert weder Markttiefe,
Rundung, Gebühren noch die Entscheidungsergebnisse. Ein abgelöster
Planner-Lauf wird abgebrochen und darf einen neueren Plan nicht überschreiben.
Ein Klick auf **Berechnen** lädt seine Daten einmal und gleich zu Beginn
gemeinsam: Main-, abweichenden Home- und Koalitions-Hub, die gewählten
Vergleichsmärkte, Adjusted Prices, Systemindizes, verpackte Volumen, die
Vertragsreferenz sowie Blueprint-, Formel- und Vertragsangebote aller baubaren
Typen des Produktionsgraphen. Alle Durchläufe des Klicks rechnen deshalb mit
demselben Marktstand, auch wenn ESI währenddessen neue Orderbücher
veröffentlicht. Jeder Blueprint-Baum nimmt aus den vorab geladenen
Blueprint-Daten genau seine eigenen Typen. Ein fehlgeschlagener oder
unvollständiger Abruf wird im nächsten Durchlauf erneut versucht. Identische
Hubs teilen sich denselben Snapshot. Angezeigt wird nur der fertige Plan eines
Klicks; Zwischenstände der Durchläufe erscheinen nicht, und ein abgebrochener
Klick lässt den bisherigen Plan stehen. Die universumsweite öffentliche
Vertragsreferenz wird einmal geladen und für die drei Vertragskarten gemeinsam
verwendet. JSON-Dekodierung bestehender Reservierungen und die
Kodierung des fertigen Plans laufen außerhalb des Main-Actors.
Beim Öffnen lädt der Planner nur aktive Pläne, den primären Entwurf und genau
einen benötigten Legacy-Fallback. Ein aus dem Planer-Archiv angeforderter
historischer Plan wird direkt über seine eindeutige ID gelesen; die
vollständige Historie wird dafür nicht in den Planner-Kontext geladen.

Das Planer-Archiv lädt die unveränderliche Historie in stabil nach
Produktionsnummer geordneten Seiten zu höchstens 100 Zeilen. Sortieren und
Bearbeiten gelten für die sichtbare Seite. Anzahl, Units, prognostizierter und
realer Gewinn werden separat außerhalb des UI-Kontexts über die vollständige
Historie gebildet; ein unbekannter Bestandteil bleibt deshalb auch in der
Gesamtsumme unbekannt und wird nicht zu null. Mehrere Zeilen desselben
unveränderlichen Plans teilen sich die dekodierte Snapshot- und
Request-Projektion. Beim Seitenwechsel wird dieser Cache auf die aktuell
benötigten Pläne begrenzt. Gespeicherte Snapshotdaten und Provenienz bleiben
unverändert; die Optimierung benötigt weder eine Schemaänderung noch eine
Datenumschreibung.

Neue Plansnapshots bewahren Verkaufssteuersatz, Brokergebührensatz und die
Anwendbarkeit der Brokergebühr auch dann getrennt, wenn keine verkaufbare
Main-Hub-Marktquote existiert. Für ein ausdrücklich vom Highsec-Main-Hub
ausgeschlossenes Capital bleibt die Broker-Spalte `—` als **nicht anwendbar**;
sie ist dabei kein angenommener unbekannter Nullwert. Ein bekannter
Verkaufssteuersatz wird weiterhin auf den manuell eingetragenen
Verkaufspreis angewendet. `Min. +10 %` ist in diesem Fall
`Produktionskosten je Unit × 1,10 ÷ (1 − Verkaufssteuersatz)`; prognostizierter
Gewinn und Marge verwenden `Bruttoerlös − Verkaufssteuer − Produktionskosten`.
Der reale Gewinn verwendet zusätzlich nur die tatsächlich verkaufte Menge.
Ohne Verkaufspreis bleiben Steuerbetrag und Verkaufsgewinn weiterhin
unbekannt. Bei einem grundsätzlich möglichen Market-Order-Verkauf blockiert
ein lediglich unbekannter Brokergebührensatz die Nettowerte weiterhin und wird
nicht zu null. Historische Snapshots ohne die neuen Satzfelder dürfen einen
Steuersatz zuerst aus ihren eigenen belegten Home-/Coalition-Szenarien ableiten.

Hat eine Produktion ihren Verkaufssteuer- oder Brokergebührensatz nicht
gespeichert (z. B. weil der Main Hub bei der Aufzeichnung noch keinen
Händlercharakter hatte), verwendet das Planer-Archiv für genau diesen
fehlenden Satz den aktuell für den Main Hub wirksamen Satz. Gespeicherte Sätze
haben immer Vorrang, eine nicht anwendbare Brokergebühr bleibt nicht anwendbar.
Ergänzte Beträge erscheinen kursiv und nennen ihre Herkunft im Tooltip. Die
Ergänzung wird beim Anzeigen berechnet, nicht in den Snapshot geschrieben;
Zeilen, Seitensortierung und Gesamtsummen folgen einer Änderung der
Main-Hub-Sätze. Ist auch der aktuelle Satz unbekannt, bleibt der Wert
unverfügbar.

Reaktionen verwenden veröffentlichte SDE-Formeln; fehlende Markt-, Volumen-,
Kollateral- oder Tarifdaten machen den betroffenen Vergleich unverfügbar.

Der ausführliche Produktionsvertrag steht in
[`Documentation/PRODUCTION_BASIS.md`](Documentation/PRODUCTION_BASIS.md).

## Lokale Daten, Sicherheit und Wiederherstellung

- Refresh Tokens liegen ausschließlich im macOS-Schlüsselbund. Ein Client
  Secret wird nicht verwendet.
- Neue und erneuerte Refresh Tokens werden ausschließlich im app-eigenen
  Data-Protection-Schlüsselbund mit `AfterFirstUnlockThisDeviceOnly` gespeichert.
  Fehlt die erforderliche Signaturberechtigung, schlagen Lesen und Schreiben
  geschlossen fehl. Ein vorhandener Legacy-Eintrag wird nur einmal in einen neu
  angelegten geschützten Eintrag übernommen und erst nach erfolgreicher
  Übernahme gelöscht; neue Tokens werden nie in den Legacy-Pfad geschrieben.
- Je Charakter läuft höchstens eine Token-Erneuerung gleichzeitig. Weitere
  Abrufe warten auf deren Ergebnis, statt den Token ein zweites Mal zu
  erneuern. So kann ein paralleler Abgleich keine scheinbar fehlende
  Autorisierung mehr melden.
  - Ein Widerruf oder eine neue Anmeldung während einer laufenden
    Erneuerung wird nicht mehr von deren Ergebnis überschrieben.
- Die native PKCE-Anmeldung verwendet durchgängig den festen Loopback-Callback
  `http://localhost:52722/callback`: Anzeige, Autorisierungsanfrage,
  Rückrufserver und Rückrufprüfung teilen dieselbe Konstante. Die URL muss im
  EVE-Developer-Portal einschließlich Port und Pfad exakt ebenso registriert
  sein. Ein teilweise aufgelöster Asset-Snapshot ist kein Beleg für einen
  falschen Callback-Port; eine abgelaufene oder falsche Registrierung wird als
  eigener SSO-Fehler behandelt.
- Der ESI-/SDE-User-Agent verwendet die ausdrücklich öffentliche
  Projekt-Kontaktadresse `projekt-st@gmx.de`. Sie ist keine Anmeldeinformation,
  wird im Build als Fallback mitgeführt und kann für lokale Entwicklung über
  `EVE_NEXUS_CCP_USER_AGENT_CONTACT` überschrieben werden.
- Der dauerhafte ESI-Antwortcache (`caches/esi-responses.sqlite`) enthält
  unverschlüsselte ESI-Rohantworten, auch private Charakterdaten wie Assets
  oder Wallet. Er enthält keine Tokens und keine Anmeldedaten. Als abgeleitete
  Daten gehört der Ordner `caches` nicht zur Datensicherung (`.nexusbackup`).
- Die primäre SwiftData-Datenbank besitzt einen stabilen Pfad unter der
  Anwendungskennung. Schemaänderungen werden versioniert migriert.
- Vor einer Migration wird eine Sicherheitskopie angelegt. Ein Legacy-Store
  wird nur übernommen, wenn noch kein kanonischer Store existiert. Ein geprüfter,
  konsistenter SQLite-Snapshot einschließlich festgeschriebener WAL-Daten wird
  zuerst vollständig vorbereitet und erst dann atomar veröffentlicht. Der alte
  Stand wird nicht gelöscht; vorhandene Zieldaten oder Begleitdateien werden
  nicht automatisch überschrieben.
- Für bereits unvollständig übernommene Daten gibt es eine ausdrücklich gewählte
  vollständige Wiederherstellung im App-Menü und auf dem Fehlerbildschirm. Nach
  Beenden und erneutem Öffnen werden beide Datenstände gesichert und die alte
  Arbeitskopie mit der aktuellen Migrationskette geprüft. Die bestätigte alte
  Datenbank ersetzt ausschließlich den SwiftData-Bestand. Neuere Datensätze
  bleiben in der Sicherung und werden nicht zusammengeführt. Eine exklusive
  Datensperre und ein Vorgangsprotokoll schützen Austausch und Rücknahme; ein
  mehrdeutiger Zustand verhindert den normalen Start. Die genaue Grenze und
  die Sicherungsregeln stehen im [Wiederherstellungsvertrag](Documentation/REVIEW_FIXES_2026-10-02.md).
- Ein gültiger SQLite-Integritätstest allein belegt keinen EVE-Datenbestand.
  Vor einer Wiederherstellung müssen auch die Modellzugehörigkeit und die
  enthaltenen EVE-Entitäten geprüft werden. Der bisherige Legacy-Import prüft
  diese Zugehörigkeit vor dem Kopieren der globalen `default.store` nicht.
- Für einen ausdrücklich freigegebenen Neustart wird ein neuer EVE-Store zuerst
  in einem isolierten Application-Support-Verzeichnis erzeugt und geprüft.
  Erst danach wird er am kanonischen App-Pfad aktiviert; der vorherige
  App-Datenordner bleibt unter einem separaten Sicherungsnamen erhalten.
  Die globale `default.store` wird dabei weder übernommen noch verändert.
  Ein solcher Neustart stellt keine früheren lokalen Produktionspläne wieder her.
- SDE-Kandidaten werden validiert und erst nach einer bestätigten Vorschau
  atomar aktiviert. Ein älterer Metadatenstand darf kein Downgrade auslösen.
- Der offizielle JSONL-Datensatz `typeDogma` lässt `dogmaEffects` bei Typen
  ohne Effekte vollständig aus. Der Mapper behandelt ausschließlich dieses
  fehlende Feld als leere Effektmenge. Ein vorhandener falscher Typ, eine
  ungültige Effekt-ID oder eine Dublette bleibt ein Importfehler. Fachlich
  vorgeschriebene Reaktionsskill- und Rig-Effekte werden anschließend weiterhin
  ausdrücklich geprüft und dürfen nicht fehlen.
- Der SDE-Import übernimmt zusätzlich den offiziellen Datensatz
  `marketGroups.jsonl`. Das ist der Marktgruppen-Baum mit englischem Namen,
  optionaler Elterngruppe und `hasTypes`.
  - Katalogadapter 5 speichert ihn in der Tabelle `market_groups`.
  - Die Kernabfrage `marketGroups()` liefert den Baum.
  - `tradeItems(inMarketGroupSubtree:)` liefert die veröffentlichten Items einer
    Gruppe und aller Untergruppen mit gepacktem Volumen. Ein fehlendes
    Packvolumen bleibt unbekannt; das zusammengebaute Volumen wird nicht
    ersatzweise verwendet.
  - Ein mit Adapter 1–4 aktivierter Katalog bleibt für alle übrigen Bereiche
    voll nutzbar. Für Marktgruppen meldet er ausdrücklich den Zustand „SDE-Neuimport
    nötig“ (`requiresSDEReimport`), statt leere Daten als Ergebnis
    auszugeben. Abhilfe ist der **Neuimport des aktuellen Katalogs**.
  - Durch den zusätzlichen Datensatz ändert sich der Inhalts-Hash eines Builds.
    Ein Neuimport erzeugt daher eine neue Katalogdatei.
  - Der Bereich **Handel** nutzt die Marktgruppen für seine Kacheln
    ([Handel-Plan](Documentation/HANDEL_PLAN.md)).
- Katalogadapter 6 legt beim Import zusätzlich ab:
  - die Dogma-Attribute aller Strukturen und Strukturmodule (Kategorien 65
    und 66) in der Tabelle `type_dogma`. Strukturen, Service-Module und Rigs
    der Industrieprofile werden beim Start daraus gelesen statt aus der rund
    28 MB großen Paketdatei `typeDogma.jsonl`;
  - Indizes für die Produkt- und Skillzeilen je Blueprint und Aktivität.
  - Ein mit Adapter 1–5 aktivierter Katalog funktioniert unverändert weiter
    und liest die Dogma-Werte dann wie bisher aus der Paketdatei. Die
    Beschleunigung greift erst nach einem **Neuimport des aktuellen Katalogs**
    und anschließendem Neustart der App. Der Inhalts-Hash des Builds ändert
    sich dadurch nicht; es entsteht eine neue Datei `catalog-v6`.
- Katalogadapter 7 legt zusätzlich die deutschen Clientnamen (`name.de`) in der
  Tabelle `item_type_localized_names` ab. Der Lagerverkauf-Abgleich löst damit
  eingefügte deutsche Namen auf; angezeigt wird weiter der englische SDE-Name.
  Ein mit Adapter 1–6 aktivierter Katalog bleibt voll nutzbar, meldet für
  deutsche Namen aber ausdrücklich „deutsche Namen erst nach SDE-Neuimport“.
  Abhilfe ist ein **Neuimport des aktuellen Katalogs**; es entsteht eine neue
  Datei `catalog-v7`.
- Vollständige Fertigungs- und Reaktionsdefinitionen (Main-Hub-Chancen,
  Reaktionsanalyse) werden mit drei Katalogabfragen statt einer Abfragefolge je
  Produkt geladen und für den aktiven Katalog während der Laufzeit
  wiederverwendet. Die Auswahl des Blueprints je Produkt ist dieselbe wie bei
  der Einzelabfrage.
- Der aktive SDE-Zeiger akzeptiert den historischen Legacy-Dateinamen und
  kanonische, bereits aktivierte `catalog-vN`-Dateien bis einschließlich der
  aktuellen Adapterversion 6. Dadurch bleibt ein gültiger Katalog einer
  älteren Adapterversion als installierter Build erkennbar und kann sicher neu
  importiert werden. Neue Aktivierungen schreiben ausschließlich Adapter 6;
  fremde Pfade, nichtkanonische Versionsangaben und zukünftige
  Adapterversionen werden abgewiesen. Ein ungültiger Zeiger wird in der
  Oberfläche als verständlicher Wiederherstellungszustand statt als interner
  Fehlername angezeigt, und vorhandene Katalogdateien werden nicht gelöscht.
- Zeigt die Vorschau denselben offiziellen und aktiven Build, bietet die App
  einen getrennten, ausdrücklich zu bestätigenden **Neuimport des aktuellen
  Katalogs** an. Dieser Weg lädt denselben offiziellen JSONL-Build erneut und
  baut ihn mit dem aktuellen Katalogadapter auf. Der bisherige Katalog bleibt
  während Download, isolierter Bereitstellung und Prüfung aktiv; vor der
  atomaren Umschaltung wird eine Sicherheitssicherung erstellt. Versionierte
  Adapterdateien besitzen jeweils einen eigenen Dateinamen, damit ein alter
  Katalog desselben Builds nicht irrtümlich wiederverwendet wird. Der
  Legacy-Dateiname und kanonische ältere Adapterdateien bleiben als gültige,
  unveränderte Rückfallbasis lesbar.
  Die vor der Promotion gesicherte exakte Zeigeridentität wird im laufenden
  Installationsvorgang außerdem für die Fehlerrücksetzung gehalten; dadurch
  kann auch bei identischer Buildnummer gezielt die vorherige Datei reaktiviert
  werden.
- **Data & Settings → SDE** weist dauerhaft sowie in den Bestätigungsdialogen
  für Update und Neuimport darauf hin, dass die App nach erfolgreicher
  Aktivierung vollständig beendet und neu geöffnet werden muss. Erst danach
  sollen SDE-abhängige Bereiche verwendet und die Main-Hub-Analyse erneut
  ausgeführt werden. Der Hinweis beschreibt den derzeit notwendigen
  Betriebsablauf; er behauptet keine automatische Laufzeitumschaltung.
- Öffentliche Contract-Imports starten bzw. laufen nach jedem Programmstart
  automatisch weiter. Ein manueller Stopp pausiert sie bis zum nächsten Start.
  Sie zeigen Fortschritt und Teilstatus,
  können sicher gestoppt werden und bewahren einen letzten erfolgreichen Stand.
  Eine kompakte Steuerkarte bleibt dauerhaft in der Navigationsseitenleiste
  sichtbar. Dort lässt sich der Erstimport starten oder fortsetzen, ohne die
  Vertragsliste zu öffnen; laufende Arbeit kann dort sicher pausiert und eine
  fehlgeschlagene lokale Vorbereitung erneut angestoßen werden. Vorbereitung,
  Import, sicheres Anhalten, geplanter Lauf, unvollständiger und aktueller Stand
  bleiben getrennte sichtbare Zustände. Der Detailbereich kann jederzeit
  verlassen werden; der Import gehört dem gemeinsamen Runtime-State und läuft
  nicht als Lebenszyklusaufgabe der Vertragsansicht.
- **Vertragsregionen** (Daten & Einstellungen → Markteinstellungen) legen den
  Abrufumfang fest: **Gesamtes Universum** (Standard, bisheriges Verhalten)
  oder **Ausgewählte Regionen**. Die Liste stammt aus der ESI-Regionsliste des
  lokalen Index; ist noch keine Region bekannt, lädt die App sie einmalig.
  Hinter dem Namen stehen in Klammern Hinweise wie Main Hub, Home Hub,
  Koalitions-Hub, Vergleichsmarkt, Produktionsort (Region eines konfigurierten
  Aktivitätssystems) oder Trade-Hub Jita/Amarr/Dodixie/Rens/Hek. Kennt ein
  Hub-Ort (etwa eine Spielerstruktur als Coalition Hub) nur sein Sonnensystem,
  ermittelt die App die Region über die zwischengespeicherte ESI-Systemabfrage;
  schlägt sie fehl, bleibt die Region ohne Hinweis. Regionen mit
  Hinweis stehen unter **Empfohlene Regionen** oben (Reihenfolge: Main, Home,
  Koalition, Vergleichsmarkt, Produktionsort, Trade-Hub, dann Name), alle
  übrigen alphabetisch darunter. Beim Wechsel auf die Auswahl sind Hub- und
  Produktionsregionen vorausgewählt; eine leere Auswahl lässt sich nicht
  übernehmen. Die Auswahl wird erst mit **Regionsauswahl übernehmen** im
  lokalen Vertragsindex gespeichert (unabhängig vom Speichern der
  Markteinstellungen).
- Der gewählte Umfang gilt für Regionsabruf, Detailabruf, Fortschritt,
  Vollständigkeit, Suche, Kategorien/Gruppen/Regionsfilter und alle
  Angebotsabfragen. Damit vergleichen Main-, Home- und Coalition-Hub-Chancen,
  der Vertragsverkauf im
  Planner und die Bauplanangebote nur Verträge der gewählten Regionen. Verträge
  abgewählter Regionen bleiben gespeichert, werden aber weder aktualisiert
  noch angezeigt; nach erneuter Auswahl werden sie mit dem nächsten Abruf
  aufgefrischt. „Vollständig“ bezieht sich auf die gewählten Regionen. Ein
  bereits laufender Abruf endet mit seiner bisherigen Regionsliste; die
  automatische Planung wird nach dem Übernehmen sofort neu berechnet.
- Eine Schemaerweiterung darf keinen vollständigen Bestand bereits fertiger
  Contract-Details ungefragt erneut über ESI abrufen. Die zurückgenommene
  Blueprint-Nachpflege v1 repariert beim nächsten Store-Öffnen ausschließlich
  ihre unberührten Warteschlangeneinträge; unbekannte Runs/ME/TE bleiben
  unbekannt, statt durch einen CPU- und netzwerkintensiven Massenabruf ersetzt
  zu werden.
- Die lokale Contract-Suche hält neben den vollständigen Contract-Items einen
  kleinen abgeleiteten Typindex. Bestehende Datenbanken bauen ihn beim ersten
  Öffnen transaktional aus konsistenten gespeicherten Typzeilen auf. Öffnen,
  Schema-Prüfung und Backfill laufen mit Utility-Priorität außerhalb des
  Main Actors. Der Bereich zeigt währenddessen einen Vorbereitungszustand;
  bei einem lokalen Fehler bleiben vorhandene Daten unverändert und die
  Vorbereitung kann gezielt wiederholt werden. Spätere Detailimporte
  aktualisieren den Typindex zusammen mit den Items. Eine Namenssuche
  prüft dadurch die unterschiedlichen Typen und springt anschließend über den
  vorhandenen Typindex zu den Contract-Items, statt sämtliche Itemzeilen nach
  `%Suchtext%` zu durchsuchen. Der vollständige Contract- und Itemindex bleibt
  autoritativ.
- Die Namenseingabe startet die lokale Suche erst nach 700 Millisekunden ohne
  weiteren Tastendruck. Jeder neue Buchstabe bricht den noch wartenden älteren
  Auftrag ab; dadurch wird beim normalen Schreiben eines Wortes nur einmal
  gesucht. Die Eingabetaste überspringt die Wartezeit und sucht sofort.
  Ergebnisaufträge tragen weiterhin ihre vollständige Suchidentität, sodass
  eine ältere Suche niemals Treffer einer neueren Eingabe überschreiben darf.
- **Regionsfilter:** Im Vertragsfilter wählt **Region** eine einzelne Region
  oder **Alle Regionen** (Standard). Angeboten werden nur Regionen des
  gewählten Abrufumfangs mit mindestens einem Vertrag mit indizierten Items;
  die Zahl in Klammern zählt diese Verträge wie bei Kategorie und Gruppe. Die
  Region schränkt eine Namens-, Kategorie- oder Gruppensuche ein, startet aber
  allein keine Suche. Fällt die gewählte Region nach einer Änderung des
  Abrufumfangs weg, springt der Filter auf **Alle Regionen** zurück.
- **Sortierung:** Rechts neben **Passende Verträge** stehen **Beste Treffer**
  (Standard, bisherige Reihenfolge: exakter Itemname zuerst, dann früheste
  Ablaufzeit), **Preis aufsteigend** und **Preis absteigend**. Sortiert wird
  nach dem angezeigten Vertragspreis (`price`, sonst `buyout`, sonst `reward`),
  also dem Gesamtpreis des Vertrags, nicht nach einem Stückpreis. 0 ISK ist ein
  echter Preis; Verträge ohne Preis stehen aufsteigend hinter, absteigend vor
  allen Verträgen mit Preis. Gleiche Preise ordnet die Ablaufzeit, dann
  Vertrags- und Positionsnummer. Die Sortierung erfolgt in SQLite vor der
  Begrenzung auf 300 Treffer, sodass die günstigsten bzw. teuersten Treffer des
  ganzen lokalen Index erscheinen. Wahl von Region und Sortierung bleibt für
  die Lebensdauer der Ansicht erhalten und löst wie die übrigen Filter nach der
  kurzen Wartezeit eine neue Suche aus.
- Wiederholte Contract-Schreiboperationen verwenden innerhalb einer geöffneten
  SQLite-Verbindung vorbereitete Statements erneut. Bindings werden nach jeder
  Ausführung zurückgesetzt; Transaktionsgrenzen, WAL-Modus, Fremdschlüssel und
  die gespeicherten Werte bleiben unverändert. Abfragespalten werden einmal je
  Statement statt erneut je Ergebniszeile aufgelöst. Diese Optimierung verkürzt
  die lokale Übernahme bereits geladener Regions- und Detaildaten; sie erhöht
  weder ESI-Parallelität noch umgeht sie Cache-, Retry- oder Fehlerbudgetregeln.
- Ein unveränderter Contract löst bei einem erneuten erfolgreichen Regionslauf
  kein SQLite-Zeilenupdate mehr aus. Liefert ESI für alle Seiten einer Region
  `304 Not Modified`, werden ausschließlich Versuch, Frische und nächster
  erlaubter Abruf der Region fortgeschrieben; bestehende Contract- und
  Itemzeilen bleiben unverändert. Fehlt bei einer 304-Antwort `X-Pages`, bleibt
  die zur validierten Cache-Repräsentation gehörende Seitenzahl erhalten.
  Echte Änderungen, entfernte Contracts sowie inkonsistente oder doppelte
  Seitensätze behalten ihre bisherigen Aktivierungsregeln.
- Die transaktionale Regionsübernahme prüft vor Beginn und danach alle 128
  Datensätze auf eine Abbruchanforderung. Ein sicherer Stopp rollt die offene
  Regionstransaktion zurück; er muss nicht erst den vollständigen Regionssatz
  fertigschreiben.
- Kategorien und Gruppen werden einmal je Runtime sowie nach Abschluss oder
  sicherem Stopp eines Imports neu aggregiert. Ein laufender Detailimport löst
  nicht mehr nach jeweils 250 neuen Items vollständige Facet- und Suchabfragen
  aus. Contract-Fortschritt wird höchstens alle zwei Sekunden veröffentlicht;
  Phasenwechsel und terminale Zustände bleiben unmittelbar sichtbar.
- Abgebrochene oder durch eine neuere Eingabe überholte Contract-Suchen prüfen
  die Task-Abbruchanforderung vor dem SQLite-Zugriff und dürfen anschließend
  keine älteren Ergebnisse oder Fehler mehr veröffentlichen.
- Solange der Erstimport aller zu diesem Zeitpunkt noch bestehenden öffentlichen
  Verträge unvollständig ist, zeigt der Bereich **Public Contracts** einen nicht
  einklappbaren, fett und rot hervorgehobenen Warnhinweis. Der Hinweis nennt die
  derzeit zu erwartenden zwei bis drei Tage Laufzeit, die automatische
  Fortsetzung im Hintergrund und nach einem App-Neustart sowie eine mögliche
  Verlangsamung. Er stellt außerdem klar, dass der Bereich jederzeit verlassen
  und der Import in der Navigationsseitenleiste gesteuert werden kann. Die
  Importleistung wird weiter optimiert. Der Hinweis bricht in der verfügbaren
  Breite um und erhöht die Mindesthöhe des Fensters nicht; Kopf, Filter und
  Seitenleiste bleiben auch bei sichtbarem Hinweis im Fenster.
- Diagnoseausgaben und Dokumentation dürfen keine Tokens, Secrets oder private
  ESI-Nutzdaten enthalten.
- Löschen, Ersetzen, Migration, Token-Widerruf und andere schwer rückgängig zu
  machende Aktionen benötigen eine klar erkennbare Zielmenge und Bestätigung.

Die datierte Sicherheitsbewertung steht in
[`Documentation/SECURITY_AUDIT_2026-07-30.md`](Documentation/SECURITY_AUDIT_2026-07-30.md).

## Laufzeit und Hintergrundarbeit

Die verbindliche Reihenfolge der nächsten Stabilitäts- und Laufzeitarbeiten
mit kurzen, wiederverwendbaren Prompts steht in
[`Optimierung.md`](Optimierung.md).

- Öffentliche Contract-Aktualisierungen laufen mit Background-Priorität;
  automatische Main-Hub-Aktualisierungen verwenden weiterhin Utility. Auch ein
  ausdrücklich in der Oberfläche gestarteter
  mehrtägiger Contract-Import verwendet nach dem Start die begrenzte
  Hintergrundspur. Die automatische Fortsetzung ist seit 20.10.2026 bei jedem
  Programmstart aktiv. Die bestehenden Seiten-, Worker-, Cache- und Abbruchbegrenzungen
  bleiben unverändert.
- Live-Antworten von ESI werden nur bis 32 MiB, Antworten der EVE-SSO-
  Identitäts- und Token-Endpunkte nur bis 1 MiB im Speicher aufgebaut. Eine
  größere deklarierte Länge beendet den Abruf vor dem Lesen des Bodys; bei
  Antworten ohne verlässliche Länge beendet die App den Transfer am ersten
  Byte über der Grenze. Antworten genau auf der Grenze bleiben zulässig.
- Sämtliche GET- und POST-Transporte desselben App-ESI-Clients passieren eine
  gemeinsame, abbrechbare Warteschlange. Insgesamt laufen höchstens zwölf
  HTTP-Anfragen gleichzeitig; automatische Arbeit darf davon höchstens zwei
  gleichzeitig belegen (Eigentümerentscheid 04.11.2026, siehe
  [DECISIONS](Documentation/Consolidation/DECISIONS.md)). Einzelne Dienste
  behalten ihre engeren Grenzen, etwa sechs Typabfragen je Marktabzug. Interaktive Planner-Anfragen werden vor bereits
  wartenden Contract- und anderen Automatikabrufen gestartet. Ein laufender
  Request wird nicht gewaltsam verdrängt, und Retry-Wartezeit belegt keinen
  Transportplatz.
- Dieselbe Warteschlange setzt CCPs ESI-Grenzen für alle Abrufe durch: Meldet
  ESI höchstens 20 verbleibende Fehler im aktuellen Fehlerfenster oder
  antwortet mit 420, startet bis zum gemeldeten Fensterende keine weitere
  Anfrage. Ein 429 sperrt nur das betroffene Token-Budget (Gruppe und
  Charakter bzw. öffentliche Abrufe) bis `Retry-After`. Wird ein Budget knapp
  (höchstens ein Zehntel, mindestens zehn Tokens übrig), werden dessen
  Anfragen auf die mittlere Rückgabegeschwindigkeit des Fensters verteilt,
  etwa alle 12 Sekunden bei 150 Tokens je 15 Minuten. Wartende Anfragen
  belegen keinen Transportplatz und lassen sich abbrechen.
- Nach einem vollständigen Planer-Klick, nicht schon nach jedem seiner
  Rechenläufe, wird der LRU-Antwortcache nur bei Bedarf auf höchstens 32 MiB
  reduziert. So finden die späteren Durchläufe eines Klicks die Antworten der
  früheren noch im Speicher. Gespeicherte Contract-Regions- und Item-Seiten sowie die
  große Main-Hub-Region werden nach ihrer fachlichen Übernahme gezielt
  freigegeben. Bei macOS-Speicherwarnung bleiben höchstens 16 MiB der zuletzt
  genutzten ESI-Antworten erhalten; bei kritischem Speicherdruck wird dieser
  abgeleitete Cache vollständig verworfen. Persistierte Snapshots und explizite
  Teil-/Fehlerzustände bleiben bestehen und werden nicht als leer interpretiert.
- Hinter dem Arbeitsspeicher liegt ein dauerhafter ESI-Antwortcache
  (`<Datenordner>/caches/esi-responses.sqlite`, Eigentümerentscheidung vom
  23.10.2026). Er speichert je Antwort Inhalt, `Expires`, `ETag`,
  `Last-Modified`, Seitenzahl und Herkunft, getrennt nach öffentlichen Abrufen
  und je Charakter.
  - Nach einem App-Start, einer LRU-Verdrängung oder einer Speicherwarnung
    werden noch gültige Antworten von der Platte bedient statt erneut von ESI
    abgerufen (CCP-Vorgabe: nicht vor `Expires` aktualisieren).
  - Abgelaufene Einträge dienen als Validator für einen bedingten Abruf;
    ESI antwortet dann bei unveränderten Daten mit 304.
  - Nur im Arbeitsspeicher bleiben das öffentliche Regions-Orderbuch eines
    Hub-Scans (ohne `type_id`) und die Public-Contracts-Abrufe. Sie werden
    nach ihrer Übernahme ohnehin verworfen. Einzeltyp-Preise und
    Strukturmarkt-Orderbücher werden dauerhaft gespeichert.
  - Obergrenze 512 MB auf der Platte; darüber fallen die am längsten nicht
    genutzten Einträge heraus.
  - Einträge eines anderen `X-Compatibility-Date` werden beim Öffnen
    verworfen. Ein Inhalt, den eine neuere App-Version nicht mehr lesen kann,
    wird gelöscht und neu von ESI geladen.
  - Das Trennen eines Charakters löscht auch seine dauerhaften Einträge.
- Strukturen ohne Andockberechtigung (403) oder ohne vorhandene Struktur (404)
  merkt sich die App je Charakter 24 Stunden lang, auch über Neustarts. Der
  Charakterabgleich fragt sie in dieser Zeit nicht erneut bei ESI ab und
  zeigt sie weiter als nicht zugänglich. Danach wird einmal neu geprüft. Eine
  ausdrücklich gestartete Struktursuche fragt immer direkt bei ESI und
  aktualisiert den Merker; ein erfolgreicher Abruf löscht ihn
  (Eigentümerentscheidung vom 23.10.2026).
- Strukturdetails (Name, Typ, System, Besitzer) und Strukturmarkt-Orderbücher
  gelten bis zu ihrem `Expires` für alle Charaktere, sobald ein Charakter sie
  geladen hat. Das gilt auch über Neustarts (Eigentümerentscheidung vom
  24.10.2026).
  - Ein Charakter ohne eigenes Andockrecht sieht damit den Namen, den ein
    anderer Charakter geladen hat.
  - Die gemerkten 403/404 gelten weiter je Charakter.
  - Ist die Datei nicht nutzbar, arbeitet die App für diesen Lauf ohne den
    dauerhaften Cache weiter.
- Fortschrittswerte lang laufender Contract- und Main-Hub-Importe werden für
  die Oberfläche auf höchstens eine Aktualisierung alle zwei Sekunden
  gebündelt.
  Start, Phasenwechsel, Fehler, Abbruch und Abschluss werden weiterhin sofort
  veröffentlicht; die fachliche Hintergrundarbeit selbst wird nicht gedrosselt.
- Der gemeinsame `RuntimeState` verwendet Swift Observation (`@Observable`).
  Eine Ansicht wird nur noch neu gezeichnet, wenn sich einer der
  Runtime-Werte ändert, die sie beim Zeichnen tatsächlich gelesen hat. Eine
  Fortschrittsmeldung der Contracts oder des Main-Hub-Scans zeichnet deshalb
  nur die Statusanzeigen neu, die diesen Fortschritt zeigen, nicht mehr
  Dashboard, Hub-Chancen, Handel oder andere offene Bereiche. App-Szene und
  Navigationscontainer besitzen den Runtime-Zustand weiterhin, ohne ihn
  pauschal zu beobachten.
- Der Planer liest Befehle und fachliche Werte weiterhin aus demselben
  `RuntimeState` und beobachtet zusätzlich seinen schmalen Feature-Kanal.
  Dieser Kanal wird durch Produktionsbasis, Plan, Rechenstatus, Rechenfehler,
  Lagerfreigabe und Planer-Konfigurationsbereitschaft invalidiert. Änderungen
  an Public Contracts, Markt, Dashboard, SDE-Installation oder allgemeinem
  Status lösen deshalb keine Neuberechnung des großen Planer-View-Baums aus.
- Abgeleitete Werte werden einmal je Quelländerung statt bei jedem Zeichnen
  berechnet: Die Markt-Kontextkennung (sortiertes JSON der Produktionsbasis)
  nur nach einer Basisänderung, die LP-Store-Typmenge einmal je geladenem
  Katalog statt für jede Chancenzeile, der gespeicherte Vermögensverlauf
  im Dashboard und in **Net Worth** einmal je gespeichertem Stand und die
  Wallet-Übersicht des Dashboards einmal je gespeichertem Wallet-Stand der
  Charaktere. Die Slot-Kennzahlen zählen laufende und fertige Jobs in einem
  Durchlauf.
- Die Hub-Chancen lesen Filtereinstellungen und Budgetgrenze einmal je
  Filterdurchlauf und projizieren angepasste Runs, ME und TE vor dem Sortieren
  einmal je Zeile statt in jedem Sortiervergleich. Ergebnis und Reihenfolge
  bleiben unverändert.
- Mehrseitige ESI-Abrufe (Assets, Blaupausen, Jobs, Orders, Wallet,
  Contracts, Strukturmärkte und das öffentliche Regions-Orderbuch der
  NPC-Hub-Scans) laden die Seiten ab Seite 2 mit höchstens vier gleichzeitig
  offenen Seiten und übernehmen sie streng in Seitenreihenfolge. Ebenso laden
  die Itemlisten privater Item-Exchange- und Auktionsverträge begrenzt
  parallel in Vertragsreihenfolge. Die gemeinsame Warteschlange bleibt die
  obere Grenze (zwölf Transporte, davon höchstens zwei automatische);
  Seitenzahlprüfung, Fortschritt, Abbruch und Teilzustände bleiben erhalten.
  Ein zusammengehöriger Seitenabruf übernimmt höchstens 64 MiB kodierte
  Antwortdaten und 500.000 dekodierte Elemente. Das gilt auch für die
  gefilterte Hub-Region, cursorbasierte Wallet-Transaktionen und die eigenen
  Seitenschleifen des Public-Contracts-Imports; eine Überschreitung bricht ab,
  statt Daten still zu kürzen oder als vollständigen Stand zu speichern.
  Alle Seiten eines Abrufs müssen denselben `Last-Modified`-Stand haben.
  Aktualisiert ESI die Daten während des Lesens, wird einmal neu gelesen;
  dabei kommen nur die veralteten Seiten erneut von ESI. Ein zweiter
  gemischter Stand wird als ungültige Seitenfolge abgelehnt. Läuft Seite 1
  innerhalb von fünf Sekunden ab, wartet der Abruf auf ESIs Aktualisierung.
  Nach einem Hub-Scan wird nur das vollständige Regions-Orderbuch aus dem
  Zwischenspeicher entfernt; Einzeltyp-Preise behalten ihr Cache-Fenster.
  Der Public-Contracts-Import behält seine bewusst gedrosselte Taktung.
- Nach einem Charakterabgleich wird der vorherige gespeicherte Snapshot
  eines Bereichs nur noch dekodiert, wenn der neue Abruf keinen Wert lieferte
  und der letzte bekannte Stand als veraltet weitergeführt werden muss.
  Erfolgreiche Abrufe ersetzen den Stand ohne diesen zusätzlichen
  Hauptthread-Aufwand.
- Das Dashboard dekodiert gespeicherte Industry-Job- und Skill-Snapshots nur
  noch dann neu, wenn sich diese Eingaben oder der aktive SDE-Build ändern. Die
  Dekodierung und Aggregation laufen außerhalb des Main-Actors; reine
  Fortschrittsmeldungen anderer Hintergrundarbeiten verwenden den vorbereiteten
  unveränderlichen Snapshot weiter.
- Fehlende, unlesbare, stale, partielle oder verbotene Job- und Skillquellen
  bleiben im vorbereiteten Dashboard-Snapshot unvollständig. Sie werden nicht
  als leere aktuelle Daten oder als Kapazität null dargestellt.
- Der vollständige Main-Hub-Nachfrage-Ledger bleibt die autoritative Grundlage
  für Vergleiche überlebender Order-IDs. V3 führt diese Vergleiche pro Typ in
  einem rollierenden 24-Stunden-Fenster über UTC-Mitternacht fort. Erst nach
  mindestens 30 Minuten und mindestens einer vergleichbaren Order des Typs wird
  die beobachtete Untergrenze auf eine Tagesrate normiert. Nicht beobachtete
  Typen bleiben unverfügbar und werden nicht als Bedarf null dargestellt.
  Zusätzlich wird eine kleine abgeleitete Zusammenfassung atomar gespeichert,
  damit ein normaler späterer App-Start nicht den vollständigen
  Order-Baseline-Ledger dekodieren muss.
- Der Ledger verarbeitet einen neuen exakten Hub-Snapshot in einem Durchlauf:
  Jede gültige Order wird zugleich mit der vorherigen Baseline verglichen und
  als nächste kompakte Baseline übernommen. Alle 2.048 Orders wird kooperativ
  auf Abbruch geprüft; ein abgebrochener Lauf veröffentlicht und persistiert
  weder eine teilweise Baseline noch teilweise Nachfrage. Das bisherige
  ausführliche V1-JSON und das kompakte V2-Format bleiben lesbar und werden erst
  mit einem nachfolgenden erfolgreichen Snapshot atomar als V3 mit kompakten
  Baseline-Zeilen und kleinen Nachfrageintervallen gespeichert.
- Eine interaktive Planner-Berechnung hat Vorrang vor schweren automatischen
  Main-Hub- und Public-Contracts-Scans. Bereits geplante Automatikstarts werden
  ausgesetzt, laufende automatische Arbeit wird kooperativ abgebrochen und nach
  dem letzten von gegebenenfalls mehreren überlappenden Planner-Läufen wieder
  geplant. Manuell gestartete Scans bleiben eine ausdrückliche Nutzeraktion und
  werden durch diese Regel nicht ungefragt beendet. Ein abgebrochener
  Contract-Lauf behält seinen fortsetzbaren Teilindex; ein abgebrochener
  Main-Hub-Lauf ersetzt nicht die letzte vollständige Chancenanalyse.
- Die App hält je Oberflächensprache das Sprachpaket und die Locale für
  die Laufzeit bereit, statt sie bei jedem übersetzten Text neu zu suchen und
  die Übersetzungstabelle neu einzulesen. Die aktuelle Sprache wird weiter
  bei jedem Text aus den Einstellungen gelesen; ein Sprachwechsel wirkt
  sofort. Texte und Formate sind unverändert.
- Ist die App-Sprache auch die Systemsprache, bekommt die Oberfläche die
  Locale des Systems (zum Beispiel `de_DE`) statt der reinen Sprach-Locale
  (`de`). SwiftUI löst übersetzte Texte sonst rund vierzigmal langsamer auf,
  weil es die Übersetzungstabelle je Text neu einliest. Die Texte sind
  dieselben; von der Oberfläche selbst formatierte Datums- und Zahlenwerte
  folgen damit der Region des Systems. Weicht die App-Sprache von der
  Systemsprache ab, bleibt die Sprach-Locale und damit der langsame Weg.
- Ein Sprachwechsel aktualisiert weiterhin die Locale und die lokalisierten
  Inhalte, ersetzt aber nicht mehr synchron den gesamten sichtbaren Detailbaum
  während der segmentierten Accessibility-Aktion.
- Die Mineralienpreise des Dashboards stehen als festes Raster im Panel
  „Mineralienpreise“ (seit 25.11.2026 links neben „Mineralien am Home Hub“):
  je Mineral Name, Stückpreis und Kaufort. Reicht die
  Breite nicht, bricht das Raster in weitere Zeilen um; nichts bewegt sich
  und nichts muss gescrollt werden (Eigentümerentscheid 13.11.2026). Das
  frühere Laufband ist entfernt, weil seine Animation das Scrollen bremste
  und den Hauptthread dauerhaft belegte. Die Inhalte verwenden weiter die
  gemeinsame Mineralien-Kaufempfehlung und direkt kopierbare Material- und
  Ortsnamen.
- Ein Messprotokoll schreibt Zeiten und Zähler ins macOS-Systemprotokoll
  (Subsystem `com.local.EVENexusSimple`, Kategorie `performance`). Es enthält
  nur Schrittnamen, Dauern und Anzahlen, keine Charakter-, Struktur- oder
  Itemkennungen und keine Tokens. Gelesen wird es mit
  `/usr/bin/log stream --predicate 'subsystem == "com.local.EVENexusSimple" AND category == "performance"'`
  oder nachträglich mit `/usr/bin/log show --last 1h --predicate …`. Erfasst
  werden:
  - Startmeilensteine relativ zum Prozessstart: Startladen begonnen,
    Charaktere synchronisiert, Konfiguration bereit, Analysen gestartet, Start
    beendet;
  - die Dauer der Profil-Referenzdaten sowie Quelle und Dauer der
    Facility-Dogma (`table` oder `package`) und der Blueprint-Definitionen
    (Cache-Treffer oder Neuladen);
  - beim Main-Hub-Scan die Dauer jeder Phase, für die gleichzeitig laufenden
    Home- und Coalition-Hubs eine gemeinsame Phase `secondary-hubs` mit der
    Dauer jeder Rolle, die Gesamtdauer, die Volumendiagnose und die ESI-Last
    des Scans;
  - je Planer-Klick (`planner.click`): Gesamtdauer, Zahl der
    Planberechnungen (`plan-passes`), Blueprint-Bäume, Rechenläufe,
    Marktabrufe samt angefragter Typen, DOTLAN-Abrufe und wiederverwendete
    DOTLAN-Seiten (`dotlan-cache-hits`), die Summenzeiten der
    Phasen (Blueprint-Auflösung, Rechnung ohne und mit Lager, Speichern,
    DOTLAN) und die ESI-Last des Klicks;
  - je Rechenlauf (`planner.calculate`) und je Blueprint-Baum
    (`planner.tree`) die Dauer jeder Phase, die Zahl der Planberechnungen
    und die ESI-Last;
  - im Handel (`trade.rows`) höchstens alle fünf Sekunden eine Zeile mit
    Aufrufen, neu berechneten Zeilen (`units`), Gesamt- und Höchstdauer der
    Zeilenberechnung im Fenster, dazu `trade.render` mit der Zahl der
    Neuaufbauten der Handelsansicht;
  - im Dashboard höchstens alle fünf Sekunden je eine Zeile `dashboard.body`
    (Zahl der Auswertungen der Ansicht), `dashboard.identities` (Aufrufe und
    Dauer der Auslöser-Kennungen), `dashboard.wallet-portfolio` und
    `dashboard.wealth-history`; nur im Debug-Build schreibt SwiftUI zusätzlich
    je Auswertung des Dashboards die auslösende Eigenschaft ins Systemprotokoll
    (Subsystem `com.apple.SwiftUI`, Kategorie `Changed Body Properties`);
  - in den Hub-Chancen je Besuch (`hub.open`, mit Rolle) die Zeit seit dem
    Öffnen für die Phasen `analysis-demand`, `warehouse`, `reservations`,
    jede `projection` (laufende Nummer, Zeilen, Dauer im Hintergrund und auf
    dem Hauptthread, oder `discarded`) und `first-table`; dazu
    `hub.visible-candidates` (Aufrufe, Zeilen, Gesamt- und Höchstdauer im
    Fenster), `hub.invention` und `hub.contract-references` (Dauer und Zahl
    der Typen).

  Die Messung zählt nur und ändert kein Ergebnis; ein Golden-Master-Test
  belegt das (siehe [App-Analyse](Documentation/ANALYSE_2026-11-02.md)).
- Der Schatten der gemeinsamen Panel-Fläche gehört zur Hintergrundform des
  Panels; Texte und andere Inhalte im Panel werfen keinen eigenen Schatten
  (Eigentümerentscheid 13.11.2026). Die Kartenreihen des Dashboards messen
  ihre Karten je Layout-Durchlauf und Breite einmal. Nach jeder
  Aktualisierung fragt das Fenster den Seiteninhalt nach seiner Mindestgröße
  bei Breite 0; dafür vermessen und platzieren die Kartenreihen ihre Karten
  nicht mehr. Inhalt, Anordnung und Mindestgröße des Fensters sind
  unverändert.
- Die Inventionsschätzung der Hub-Chancen und der BPC-Bewertung rechnet
  abseits des Hauptthreads; nur das Ergebnis wird im Hauptthread
  übernommen. Regel und Werte sind unverändert: (T1-Kopierjob +
  Materialien des Versuchs am Main Hub + Inventionsgebühr) ÷
  (Erfolgswahrscheinlichkeit × Output-Runs); fehlende Eingaben bleiben
  ohne Wert.
- Die App verzichtet auf Bedienungshilfen (Eigentümerentscheid 15.11.2026):
  Der Inhalt des Hauptfensters ist für VoiceOver und andere Hilfstechnik
  ausgeblendet. Sheets, Popover, Menüs und der Menüleisten-Eintrag sind
  eigene Fenster und davon nicht erfasst. Maus- und Tastaturbedienung,
  Tooltips und sichtbare Rückmeldungen sind unverändert. Im Debug-Build
  lässt der Messschalter `axhidden` das Hauptfenster zum Vergleich
  zugänglich.
- Kurvensymbol (Bestandsverlauf) und Hammer (Bauen im Planer) neben einem
  Item-Namen sind in allen Bereichen Symbole mit eigenem Klickziel
  (`ItemLinkSymbol`), in Größe und Farbe wie die frühere randlose
  Schaltfläche. Klick, Tooltip und die Bedienung per VoiceOver
  (Schaltfläche mit Standardaktion) bleiben. Es entfallen das kurze
  Abdunkeln beim Drücken und die Tabulator-Bedienung bei eingeschalteter
  macOS-Tastatursteuerung (Eigentümerentscheid 14.11.2026).
- In den Tabellen der Hub-Chancen sind Runs, ME und TE je Zeile umrandete
  Zahlen, die erst beim Anklicken zum Eingabefeld werden; es ist immer nur
  eine Zelle ein Feld. Tab und Umschalt-Tab wechseln zur nächsten und
  vorigen Zelle (Runs, ME, TE, dann die nächste sichtbare Zeile;
  Reaktionen haben nur Runs), am Tabellenanfang und -ende endet die
  Eingabe. Werte, Prüfung, Enter und die rote Markierung ungültiger Eingaben
  sind unverändert. Mit der Tabulatortaste von außerhalb erreicht man die
  Zellen nicht mehr; der Einstieg ist der Klick. Die Zeile behält beim Klick
  in jeder Textgröße ihre Höhe, auch unter macOS 15, wo das native
  Eingabefeld immer gleich hoch ist.
- Nur im Debug-Build gibt es einen Messschalter für den A/B-Vergleich der
  Darstellung: Die Umgebungsvariable
  `EVE_NEXUS_PERF_DISABLE=shadows,tooltips` schaltet beim Start einzeln die
  Panel-Schatten und die Tooltips an Item-Namen samt Verlaufs- und
  Hammer-Link ab. Für die Zeilen der Hub-Chancen ersetzen `rowfields` die
  Felder Runs/ME/TE, `rowexplain` die erklärten Zellen und `rowlinks` die
  Verlaufs- und Hammer-Links jeweils durch schlichte Anzeige. Unbekannte Namen werden ignoriert; aktive
  Schalter stehen als `perf.switches` im Messprotokoll. Ohne die Variable und
  im Release-Build zeichnet die App alles wie gewohnt (siehe
  [Reaktionsgeschwindigkeit](Documentation/GESCHWINDIGKEIT_2026-11-13.md)).
- Die ESI-Last zählt ein rein beobachtender Transport unter dem ESI-Client.
  Er verändert keine Anfrage und keine Antwort und sendet selbst nichts; die
  Grenzen setzt weiter die gemeinsame Warteschlange durch.
  - Je Routenfamilie (Kennungen als `{id}`) zählt er Anfragen, Datenmenge,
    304-Antworten, 4xx/5xx und Fehler.
  - Dazu kommt eine passive Prüfung der CCP-Vorgaben:
    - fehlender `User-Agent` oder fehlendes `X-Compatibility-Date`;
    - ein Compatibility-Date in der Zukunft;
    - GET-Abrufe desselben Charakters vor dem `Expires` der vorherigen
      Antwort („early“; der Charakter wird nur im Speicher aus dem
      Access-Token abgeleitet);
    - 420- und 429-Antworten;
    - die niedrigsten gemeldeten Fehler- und Token-Budgets.
  - Eine Zusammenfassung seit App-Start erscheint höchstens einmal je Minute,
    wenn es neue Abrufe gab. Sie nennt neben 4xx auch 5xx-Antworten und
    Abrufe ohne HTTP-Antwort (`failures`, etwa Zeitüberschreitungen); beide
    verbrauchen ebenfalls das ESI-Fehlerbudget.
  - Der dauerhafte ESI-Antwortcache (oben) verhindert Abrufe vor `Expires`
    auch über App-Neustarts hinweg. Der Zähler „early“ belegt das im
    laufenden Betrieb.

## Installation und Entwicklung

Die fertigen lokalen Release-Apps liegen unter `~/Downloads/` (Apple Silicon, macOS 14+,
lokale Ad-hoc-Signatur). Build-Nachweise liegen unter `dist/`.
Die aktualisierte Dashboard-App liegt zusätzlich als
`EVE New Eden Nexus - Assets, Industry, Markets-Dashboard-2026-10-17-v2.app`
in Downloads. Sie enthält Apple-Silicon- und Intel-Code, ist lokal ad-hoc-signiert
und verwendet als normale App den vorhandenen Datenstand. Vor dem Start eine
bereits laufende normale App beenden. Frühere App-Dateien bleiben erhalten.
Diese lokale Ausgabe ist nicht notarisiert; aktuelle Build- und Startnachweise
liegen unter `/private/tmp/eve-dashboard-market-layout-20261017.VpHSj3/`.
Die separat benannte `EVE New Eden Nexus - Assets, Industry, Markets-DEV.app` enthält eine
geprüfte Kopie der lokalen Daten, Kataloge und Einstellungen zum Exportzeitpunkt. Beim ersten
Start wird sie atomar nach `~/Library/Application Support/com.local.EVENexusSimple.DEV/`
übernommen. Weitere Starts erhalten die dortigen Änderungen. Ein neuer Export überschreibt
keinen bestehenden DEV-Bestand. Der aktive Quellprojektordner bleibt derselbe.

DEV verwendet die eigene Bundle-ID und Einstellungsdomäne `com.local.EVENexusSimple.DEV`
sowie den eigenen Schlüsselbunddienst `com.local.EVENexusSimple.DEV.refresh-token`.
Anmeldeschlüssel sind nicht enthalten; Live-Abfragen erfordern eine erneute Anmeldung in DEV.
Der bestehende lokale SSO-Callback bleibt erhalten; Anmeldungen deshalb nacheinander durchführen.
Normale App, produktive Datenpfade und deren technische Identitäten bleiben unverändert.
Die DEV-Datenübernahme läuft vor der Oberfläche im nativen App-Einstieg; ein zusätzlicher
Hilfsstarter ist nicht erforderlich. Die eigene Einstellungsdomäne wird über die Standard-
Einstellungen dieser DEV-App geöffnet. Ein unterbrochener Einstellungsimport wird beim
nächsten Start fortgesetzt, ohne die vorhandene DEV-Datenbank neu anzulegen. Der Exporter
unter `Scripts/` erzeugt das Paket desselben App-Targets. `dist/` bleibt vorsorglich von Git ausgeschlossen. Die DEV-App enthält private Daten und wird
ausschließlich lokal außerhalb synchronisierter Ordner aufbewahrt.
Normale App und DEV-App enthalten beide die Korrektur der Einstellungsreiter unterhalb
der nativen Titelleiste; ihre bestehenden getrennten Datenbestände bleiben erhalten.
Prüfnachweise und Exportablauf: [DEV_EXPORT.md](Documentation/DEV_EXPORT.md).


Voraussetzungen sind macOS 14 oder neuer, eine passende Xcode-Version mit
Swift 6 für das vorhandene native Projekt. `project.yml` bleibt eine Generatorvorlage;
Regeneration ist ein gesonderter Strukturabgleich, kein notwendiger Startschritt.

Vorhandenes, geprüftes Xcode-Projekt öffnen:

```sh
open EVENexusSimple.xcodeproj
```

Deterministische SwiftPM-Tests:

```sh
swift test
```

Der GitHub-Actions-Lauf **Swift package tests** bildet zusätzlich die
Kompatibilitätsgrenze des öffentlichen Repositories auf `macos-15` mit der dort
bereitgestellten Swift-6.1-Werkzeugkette ab. SwiftData-Schemametadaten werden
deshalb als berechnete statische Werte erzeugt; große SwiftUI-Identitäts- und
Triggerausdrücke sind in explizit typisierte Zwischenschritte zerlegt. Diese
Darstellung ändert weder Schema-Versionen noch die erzeugten Identitätswerte,
verhindert aber toolchainabhängige Sendable- und Type-Checker-Fehler. Der
Statusseiten-Decoder akzeptiert sowohl ISO-8601-Zeitstempel mit als auch ohne
Sekundenbruchteile explizit, weil die Foundation-Standardstrategie diese Formen
zwischen den eingesetzten Swift-Versionen unterschiedlich behandelt.

Unsigned Xcode-Testlauf:

```sh
xcodebuild -project EVENexusSimple.xcodeproj \
  -scheme EVENexusSimple \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/EVENexusSimpleDerivedData \
  test CODE_SIGNING_ALLOWED=NO
```

Falls SwiftPM oder Clang wegen nicht beschreibbarer Cache-Verzeichnisse mit
`Operation not permitted` scheitert, müssen Scratch-, Module-Cache-,
DerivedData- und gegebenenfalls Paketverzeichnisse unter einen beschreibbaren,
isolierten Pfad wie `/private/tmp` gelegt werden. Ein Sandboxfehler ist getrennt
von einem Quellcode- oder Testfehler zu dokumentieren.

Live-SDE-/ESI-Prüfungen sind bewusst opt-in. Sie dürfen keine echten
Zugangsdaten in Fixtures übernehmen und zählen nicht zu den deterministischen
Standardtests.

Für einen vorbereiteten öffentlichen SDE-Kandidaten kann der vollständige
Mapper- und SQLite-Reopen-Nachweis ohne Netzwerk und ohne produktive
Aktivierung mit der Umgebungsvariable
`EVE_STATIC_DATA_KIT_REAL_PACKAGE=/absoluter/pfad/zum/paket.evesde` gezielt
eingeschaltet werden. Ohne diese Variable bleiben die Real-SDE-Tests als
ausdrücklich übersprungene Live-Kompatibilitätsstufe vom deterministischen
Standardsatz getrennt.

## Konfiguration und typischer Arbeitsablauf

1. App bauen und starten.
2. Unter **Data & Settings → SDE** den installierten Katalog prüfen und ein
   Update nur nach Vorschau und Schemafreigabe aktivieren. Ist der offizielle
   Build bereits aktuell, kann **Aktuellen Katalog neu importieren …** genutzt
   werden, um ihn nach einer Adapter- oder Klassifikationserweiterung sicher neu
   aufzubauen. Nach erfolgreichem Update oder Neuimport die App vollständig
   beenden, neu öffnen und danach die Main-Hub-Analyse erneut ausführen.
3. Unter **Data & Settings → ESI** einen Charakter per EVE SSO autorisieren.
   Jeder Charakter benötigt seine eigene Auswahl und Zustimmung im Browser.
4. Synchronisation ausführen und Teil-, Rechte- oder Fehlerzustände prüfen.
5. Unter **Industry Settings** Produktionsorte, Aktivitäten, Steuern und
   Zuschläge konfigurieren.
6. Unter **Data & Settings → Logistik** die Regel je Strecke, JF-Service-Routen
   und den eigenen Jump Freighter samt Sprungpunkten konfigurieren. Die Sonnensystemsuche wird beim Öffnen im
   Hintergrund vorbereitet; bestehende Routen bleiben bei einem ESI-Fehler
   erhalten.
7. Unter **Market Settings** Main, Home und gegebenenfalls Coalition Hub sowie
   Trader- und Gebührennachweise (inklusive bestätigtem Vertragsgebührensatz)
   festlegen.
8. Nach jedem Start lädt die App Charaktere, Analysen und die Hub-Scans
   automatisch; den Stand zeigt die Seitenleisten-Karte **Automatic data**.
9. In den Main-, Home- und Coalition-Hub-Chancen ein Produkt nach Gewinn, ROI, Bedarf oder eigener
   Entscheidung wählen und mit dem Hammer neben dem Produktnamen an den Planner
   übergeben.
10. Schutzbestände setzen und im Planner Bestände und Blueprints, Marktdeckung, Produktionszweige,
    Kostenbestandteile und Warnungen prüfen, den **Zielmarkt** (einschließlich
    Allianzmarkt) wählen und den Kaufort-Hinweis für Mineralien und
    Mondmaterialien beachten; Empfehlungen bleiben übersteuerbar.
11. Produktion nur nach erneuter Kontrolle im etablierten Planner als
    historischen Datensatz erfassen.

## Bekannte Grenzen

- Die App installiert keine Jobs im EVE-Client und verändert keine Ingame-
  Assets oder Orders.
- Der gemeinsame Science-Domänenkern und SDE-Katalog unterstützen Copying,
  ME-/TE-Forschung, Erfindungs-Skills, Decryptor-Modifikatoren sowie Erwartungs-
  und 95%-Plan. Die Planner-Quellen **Copying**, **Forschung** und **Erfindung**
  sind als konkrete lokale Planungsaufträge angebunden. Unvollständige Anlagen-,
  Kosten-, Skill- oder Run-Daten blockieren die Übernahme. Externe manuelle BPCs
  bleiben weiterhin nutzbar. Tech-III-Reverse-Engineering ist nicht unterstützt.
- ESI liefert keine allgemeine Liste aller Player Structures mit Dockingrecht
  und keine vom Eigentümer festgelegte Structure-Brokergebühr.
- Öffentliche Marktorders sind keine abgeschlossene Verkaufshistorie.
- Preis-, Status-, Rollen- und Strukturzugriffe können sich ändern; datierte
  Live-Nachweise sind keine dauerhafte Garantie.
- Signierung, Notarisierung, Langzeit-RSS/CPU, vollständige Tastaturprüfung
  sowie die visuelle Owner-Abnahme bleiben eigenständige Freigabeschritte,
  sofern die Acceptance-Matrix sie nicht ausdrücklich als abgeschlossen ausweist.
- VoiceOver wird nicht unterstützt und ist auf Entscheidung des Eigentümers
  (19.10.2026) kein Abnahmeschritt. Vorhandene Barrierefreiheitsbeschriftungen
  bleiben im Code erhalten; zuverlässig funktioniert VoiceOver nur im Hauptmenü.

## Pflege dieser Dokumentation

`PROJECT_STATE.md` ist der aktuelle Status; `PRODUCT.md` beschreibt den vorhandenen Produktumfang. Jede
Implementierung, Fehlerbehebung, Migration, Konfigurations- oder wesentliche
Verhaltensänderung aktualisiert sie im selben Arbeitsschritt. Historische oder
ersetzte Aussagen werden nicht als aktuelles Verhalten stehen gelassen, sondern
im [Entwicklungstagebuch](dev-diary.md) eingeordnet.

Für agentische Projektarbeit gilt [MODEL_POLICY.md](MODEL_POLICY.md): GPT-5.6 Sol
mit Reasoning-Stufe High ist der Standard. Ein anderes Modell oder eine andere
Reasoning-Stufe erfordert eine ausdrückliche Benutzeranweisung oder – falls der
Standard nicht ausreicht – eine vorherige Auswahl aus konkreten Vorschlägen.

Ein Diary-Eintrag nennt Datum, Ziel, Änderung, Ergebnis, konkrete Prüfung und
offene Arbeit. Prüfergebnisse werden zusätzlich in
[`Documentation/ACCEPTANCE.md`](Documentation/ACCEPTANCE.md) gepflegt; neue oder
geänderte Modulübergaben gehören nach
[`Documentation/HANDOFFS.md`](Documentation/HANDOFFS.md). Architekturänderungen
werden nicht still überschrieben, sondern durch ein neues oder ablösendes ADR
dokumentiert.

## Weiterführende Dokumente

- [README](README.md) – kompakte Start- und Funktionsbeschreibung
- [Architektur](ARCHITECTURE.md) – Modulgrenzen und Fachverträge
- [Acceptance-Matrix](Documentation/ACCEPTANCE.md) – datierte automatisierte,
  Live- und Owner-Nachweise
- [Handoffs](Documentation/HANDOFFS.md) – Übergaben zwischen EVE-Domänen
- [ADR-001](Documentation/ADR-001-local-native-modular.md) – lokale native
  Architekturentscheidung
- [Production Basis](Documentation/PRODUCTION_BASIS.md) – verbindlicher
  Produktions-, Kosten- und Logistikvertrag
- [Invention Skill Matrix](Documentation/INVENTION_SKILL_MATRIX.md) –
  belegter Stand der Invention-Skill-Zuordnung
- [Security Audit](Documentation/SECURITY_AUDIT_2026-07-30.md) – datierte
  Sicherheits- und Robustheitsprüfung
- [App-Analyse 02.11.2026](Documentation/ANALYSE_2026-11-02.md) – Stärken,
  Schwächen und Geschwindigkeit (statische Durchsicht) mit Prompt-Reihe
- [Reaktionsgeschwindigkeit 13.11.2026](Documentation/GESCHWINDIGKEIT_2026-11-13.md)
  – Dashboard, Hub-Chancen und gemeinsame Bausteine (statische Durchsicht,
  noch nicht gemessen) mit Prompt-Reihe O1–O9
