# Abnahme Finance5-Oberfläche

Diese Liste gehört zum Plan `docs/superpowers/plans/2026-12-08-finance5-gui-port.md`
(Task 7) und dient dem Abnehmen des Portierten gegen die alte Oberfläche aus dem
Legacy-Zweig `f5/legacy-2018.4.80`. Sie ist so geschrieben, dass sie ohne Kenntnis
der Planungssitzung abarbeitbar ist: jeder Prüfpunkt nennt Weg, Erwartung und die
Bedeutung eines Fehlschlags.

Vermessen am 2026-12-09 auf node01, Stand `781c26772` auf dem damaligen Zweig
`f5/gui` (upstream-seitig gemerged bis `65dc5c130`), zusammengeführt in `master`
als `ffcb595b1` am selben Tag. Diese Liste selbst entsteht im Abnahme-Commit
danach und ändert nichts an der Oberfläche.

Dieses Verzeichnis `/home/mark/git/kivitendo-erp` ist zugleich der
Apache/FCGI-Auslieferungspfad (siehe `AGENTS.md`, „Verzeichnis und Remotes").
`master` ist **nicht gepusht** — auf GitHub steht weiterhin der Stand
`e3011d9c5`; ein Leser dort findet dieses Dokument also noch nicht.

**Prüfen, ohne diese Liste zu überschreiben.** Ergebnisse in eine Kopie oder in ein
separates Protokoll schreiben — die beiden letzten Spalten sind dafür vorgesehen.

## 1. Prüfliste

| # | Prüfpunkt | Erwartung | ja/nein | Datum |
|---|-----------|-----------|---------|-------|
| 1 | Top-Menüs | elf Menüs in Reihenfolge Stammdaten, Verkauf, Einkauf, Lager, Finanzbuchhaltung, Zahlungsverkehr, Berichte, Druck, Produktivität, System, Programm | | |
| 2 | Schnellzugriff | neun Kacheln, deutsche Bezeichnungen, Klick führt auf dieselbe Liste wie 2013 | | |
| 3 | Schnellzugriff ohne Recht | Kachel fehlt ersatzlos | | |
| 4 | Klappzustand | bleibt nach Neuladen erhalten, Tastaturbedienbar | | |
| 5 | Rechnungsliste | laufendes Jahr vorausgewählt | | |
| 6 | Hauptbuchliste | laufendes Jahr vorausgewählt | | |
| 7 | Tabelle 1200px breit | scrollt horizontal, Seite scrollt nicht seitlich | | |
| 8 | 400px breit | Menüknopf sichtbar, Leiste einspaltig, Maske einspaltig | | |
| 9 | Druck eines Belegs | unverändert gegenüber vor diesem Plan | | |
| 10 | ZUGFeRD-Export einer 0%-Rechnung | BG-23 mit genau einem Eintrag Kategorie Z; Anlage unter Verkauf → Ausgangsrechnungen, Export über die Combobox „Export" → „Factur-X/ZUGFeRD" (siehe Zeile 10) | | |
| 11 | Upstream-Merge | git merge upstream/master ohne Konflikt in finance5-Eigendateien | maschinell belegt am 2026-12-09, Commit `781c26772` (siehe Zeile 11) | |

Zeile 9 und 10 sind die Regressionssicherung für die Arbeiten, die vor diesem Plan
erledigt wurden (`99244c595` escaptes HTML-Markup im Druck und `a5dde53b4`
`PriceTaxCalculator` für BG-23 ohne Steuerkonto — beide vor Planbeginn auf `master`,
Abschnitt 7).

## 2. Prüfweg zu jeder Zeile

Für Zeile 10 liegt der ZUGFeRD-Bootstrap aus `AGENTS.md` („Verifikation", Abschnitt ab
Zeile 350) außerhalb des Repos; er muss einmal unter `/tmp` angelegt und
`<Mandant>`/`<benutzer>` müssen ausgefüllt sein — Details bei Zeile 10.

Voraussetzung für Zeile 1 bis 8: ein Benutzer mit `menustyle = finance5` und
`stylesheet = design40`. Beides wird pro Benutzer gesetzt — in den eigenen
Einstellungen (`am.pl?action=config`,
`templates/design40_webpages/am/config.html:124`, Option „Finance5 (top menu)") und
in der Benutzerverwaltung des Administrationsbereichs
(`controller.pl?action=Admin/login`, `templates/design40_webpages/admin/edit_user.html:79`,
Drei-Wege-Auswahl `SL/Controller/Admin.pm:539-546`); wählbar ist der Stil in beiden
Masken seit `ebed9ac72` und `b39250816`. Für Zeile 10 braucht der Benutzer außerdem
Mandant und Rechte des Zielmandanten: die Benutzerverwaltung liest
`SL::Auth::DB->get_users` (`SL/Auth/DB.pm:78-79`) **ohne** Rücksicht auf
`%myconfig{menustyle}` — ein dort eingestellter Finance5-Stil wirkt also nicht auf die
Auslieferung, die Abnahme selbst läuft normal über den eigenen Login. **Nach jedem
Wechsel und nach jedem Deploy von `menus/`- oder `SL/Layout/`-Dateien die
FCGI-Worker neu starten** (`%SL::Menu::menu_cache` hängt am Prozess, siehe
Abschnitt 4.4).

### Zeile 1 — Top-Menüs

- **Weg:** Eingeloggt jede Seite aufrufen; die waagerechte Menüleiste lesen.
- **Erwartung:** genau elf oberste Punkte, in dieser Reihenfolge: Stammdaten,
  Verkauf, Einkauf, Lager, Finanzbuchhaltung, Zahlungsverkehr, Berichte, Druck,
  Produktivität, System, Programm. Die Beschriftung kommt aus `locale/de/all`
  (`'AR' => 'Verkauf'`, `'AP' => 'Einkauf'`, `'Batch Printing' => 'Druck'` usf.),
  nicht aus dem Menü — die Reihenfolge setzt `menus/user/70-finance5.yaml` über die
  `order:`-Werte 100 bis 1100.
- **Schon maschinell belegt:** `t/menu/finance5_menu.t` (24 Prüfungen) prüft die
  exakte Menge der Top-Level und dass `webshop` (order 250) und `develop` (1200)
  außerhalb der elf stehen; `webshop` verschwindet ohne `shop_order` **und** ohne
  `shop_part_edit`.
- **Fehlschlag heißt:** entweder liefen die Worker mit altem Menücache (4.4), oder
  eine später geladene `menus/user/90-*.yaml` überschreibt eine ID — dann ist die
  Reihenfolge-Aussage dieses Zweigs gebrochen (`SL/Menu.pm:64`: spätere Dateien
  gewinnen).

### Zeile 2 — Schnellzugriff

- **Weg:** Direkt unter dem Menü die Leiste ansehen; jede Kachel anklicken.
- **Erwartung:** neun Kacheln, deutsch, in der Reihenfolge Kunden, Artikel, Lager,
  Angebote, Aufträge, Rechnungen (Langform „Rechnungen, Gutschriften &
  Debitorenbuchungen"), Buchungen, Bilanzen, Erinnerungen. Die IDs der Ziele stehen
  in `SL/Layout/Finance5.pm` (`@QUICKBAR_IDS`), die Wege baut `SL::Menu`
  (`SL/Layout/Finance5/Quickbar.pm`) — Route, Titel und Recht sind immer die des
  Menüs.
- **Abweichungen, die bei „dieselbe Liste wie 2013" zu bewerten sind:**
  Abschnitt 3.2 stellt beide Adressen gegenüber. Kurz: 2013 sprang die Leiste auf
  voreingestellte **Berichte** (`action=Weiter`/`nextsub=…` mit Spaltenliste),
  heute auf die **Suchmasken** von 4.1.1 (`action=search`/`action=report`).
  Die Kachel „Bilanzen" zeigt heute Upstreams Bilanzbericht statt — wie 2013 — die
  Summen- und Saldenliste (Punkt A18). „Artikel" statt „Waren" ist die Menüvorgabe
  von 4.1.1 (Punkt A19). Bei **allen** neun Kacheln endet der Klick auf eine Such-
  bzw. Filtermaske statt auf einer gefüllten Liste (Punkt A20).
- **Schon maschinell belegt:** `t/layout/finance5_quickbar.t` (Eintrag aus dem
  Knoten, Beschriftung aus dem Menü, Link aus Modul und Parametern, und: ohne
  sichtbare Knoten zeichnet die Leiste gar nichts) und
  `t/layout/finance5_dispatcher.t` (Prüfung „neun Schnellzugriffs-IDs …" sichert die
  Liste und ihre Reihenfolge über `is_deeply`). `t/template/design40_menu_render.t`
  hält zusätzlich das Partial `menu/finance5_quickbar` in der Compile-Prüfung — die
  Vorlage wird über `->render` bezogen und wäre `t/004template.t` sonst unbekannt.
- **Fehlschlag heißt:** `SL::Menu` liefert einen der neun IDs nicht (Menüpunkt
  umbenannt/entfernt — Upstream-Merge), oder `static_javascripts`/`init_sub_layouts`
  in `SL/Layout/Finance5.pm` hängt die Leiste nicht mehr hinter `SL::Layout::CssMenu`.

### Zeile 3 — Schnellzugriff ohne Recht

- **Weg:** Testbenutzer anlegen, dem z. B. `invoice_edit`, `sales_invoice_view`,
  `sales_all_edit` und das Mitarbeiter-Projekt-Recht fehlen; als dieser Benutzer
  neu einloggen.
- **Erwartung:** die Kachel „Rechnungen …" fehlt, die übrigen acht bleiben; es
  entsteht **kein** Platzhalter, keine leere Kachel, kein Fehler. Analog für
  `productivity` (Erinnerungen), `part_service_assembly_details` (Artikel),
  `warehouse_contents|warehouse_management` (Lager), `sales_quotation_*` (Angebote),
  `sales_order_*` (Aufträge), `report & client/feature_balance` (Bilanzen). Die
  vollständigen Bedingungen stehen in `menus/user/00-erp.yaml`, maßgeblich ist immer die
  `access:`-Zeile des Zielknotens: Kunden = `customer_report_view`
  (`00-erp.yaml:132`), Buchungen = `general_ledger | gl_transactions`
  (`00-erp.yaml:761`, beide allein genügen —
  fehlt eines, bleibt die Kachel; die übrigen Bedingungen siehe Zeile 3 des
  Abschnitts 3.2 in `menus/user/70-finance5.yaml`). Rechte verwaltet die
  Administration: `controller.pl?action=Admin/login` → Gruppen → Rechteliste
  (`templates/design40_webpages/admin/edit_group.html:30-37`, angelegt aus
  `SL/Controller/Admin.pm:548`).
- **Schon maschinell belegt:** `SL/Layout/Finance5/Quickbar.pm` verwirft Knoten ohne
  `$node->{visible}`; `t/layout/finance5_quickbar.t` prüft den Fall, dass **kein**
  Knoten sichtbar ist (die Leiste zeichnet dann gar nichts, also auch keine Hülle).
  Der Einzelfall — eine Kachel fehlt, acht bleiben — folgt aus demselben `next
  unless` und ist nur im Browser sichtbar.
- **Fehlschlag heißt:** die Leiste zitiert URLs statt Menü-Knoten — dann wäre die
  Rechtekopplung weg. Eine wegfallende Bilanzen-Kachel ist **kein** Fehler, wenn der
  Mandant `feature_balance` ausgeschaltet hat.

### Zeile 4 — Klappzustand

- **Weg:** Leiste über ihren Knopf (`.finance5-quickbar-toggle`, links über den
  Kacheln) einklappen, Seite neu laden
  (`Strg+R`), Zustand prüfen; dann mit `Tab` zum Knopf und mit `Enter` bzw.
  `Leertaste` schalten; `aria-expanded` in den Developer-Tools beobachten.
- **Erwartung:** eingeklappt bleibt eingeklappt (Merkschlüssel
  `finance5.quickbar.collapsed` in `localStorage`, gesetzt von
  `public/js/kivi.Finance5Quickbar.js`), der Knopf ist per Tastatur erreichbar und
  bedienbar, und sein Fokus ist sichtbar (dunkelblauer Grund + Kontur, nicht das
  Upstream-Grün — `responsive.less`, Block „Tastaturfokus").
- **Welcher Knopf:** hier zählt der Leistenknopf `.finance5-quickbar-toggle`
  (Beschriftung „Schnellzugriff ein-/ausklappen") — **nicht** der Menüknopf
  `.finance5-nav-toggle` („Menü ein-/ausblenden"), der nur im Schmalbild ≤767px
  erscheint und das Menü klappt (Zeile 8). Beide Knöpfe kommen mit `hidden` aus der
  Vorlage und werden erst vom jeweiligen Skript sichtbar.
- **Gegenzustand ohne JavaScript:** Der Knopf kommt mit `hidden` aus der Vorlage und
  wird erst vom Skript sichtbar; die Liste bleibt ausgeklappt.
- **Schon maschinell belegt:** `t/layout/finance5_dispatcher.t` (beide Knöpfe kommen
  mit `hidden` aus der Antwort: Leistenknopf im Template-Ausschnitt ab Zeile 102,
  Menüknopf ab Zeile 146),
  `t/css/finance5_responsive.t` (Nadel auf die aufgelöste Fokus-Kette
  `.finance5-skin .finance5-nav-toggle:focus,.finance5-skin .finance5-quickbar-toggle:focus{outline:2px solid
  #1b3f77;…}`, Zeilen 247-249, und auf `…quickbar-toggle[hidden]{display:none}`,
  `responsive.less:325`). Der Merkschlüssel selbst ist `localStorage` und damit nur im Browser
  prüfbar.
- **Fehlschlag heißt:** Skript wird nicht ausgeliefert (`static_javascripts`,
  Auslieferungspfad `public/js/`), oder `localStorage` wirft (privater Modus) —
  dann ist das Klappen trotzdem möglich, nur nicht dauerhaft.

### Zeile 5 und 6 — Rechnungs- und Hauptbuchliste

- **Weg:** Verkauf → Berichte → „Rechnungen, Gutschriften &
  Debitorenbuchungen" und Finanzbuchhaltung → Berichte → „Journal" — jeweils
  **ohne** Datumsangabe, also über die Kachel bzw. das Menü. Vorher ein Beleg bzw.
  eine Buchung im laufenden und eine in einem früheren Jahr anlegen.
- **Erwartung:** In der Kopfzeile der Liste steht „Von 1. Januar <laufendes Jahr>
  bis 31. Dezember <laufendes Jahr>" — in den Feldern der **Suchmaske** stehen sie
  bewusst nicht (Punkt A5). Belege des laufenden Jahres erscheinen, ältere nicht.
  Ein Lesezeichen/eine URL mit eigenen Datumsparametern gewinnt: ist eine der beiden
  Seiten gesetzt, lässt der Helfer den Zeitraum ganz unberührt
  (`SL/Helper/Finance5.pm:33-34`, `fa4483939` — halboffene Anfragen bleiben halboffen).
- **Orte:** `bin/mozilla/ar.pl:1129` (`sub ar_transactions`, Felder
  `transdatefrom`/`transdateto`), `bin/mozilla/gl.pl:471` (`sub generate_report`,
  Felder `datefrom`/`dateto`).
- **Schon maschinell belegt:** `t/controllers/finance5_year_preselect.t` (34
  Prüfungen, beide Listen werden wirklich ausgeführt, Daten im laufenden Jahr und
  fünf Jahre davor, dazu die halboffenen Zeiträume).
- **Fehlschlag heißt:** die Kopfzeile zeigt das Datum falsch formatiert
  („2026. Januar 2001") → der Helfer liefert ISO statt Benutzerformat; oder die
  Vorauswahl fehlt → `use SL::Helper::Finance5;`/Aufruf nicht im ausgelieferten
  Stand (Worker-Neustart, 4.4); oder die Liste ist leer → Mandant ohne Belege im
  laufenden Jahr.

### Zeile 7 — Breite Tabelle

- **Weg:** Bericht mit breiter Tabelle öffnen (z. B. Hauptbuchjournal mit vielen
  Spalten, oder SuSa) und das Tabellenfenster auf < 1200px ziehen bzw. eine Tabelle
  erzwingen, die breiter als `#content` (max. 1238px, `theme.less`) ist.
- **Erwartung:** Die **Tabelle** scrollt horizontal, die **Seite** nicht. Das
  leistet Upstreams `.horizontal-scroll-wrapper` (`main.less:561`,
  `overflow-x: auto !important`), den `templates/design40_webpages/report_generator/html_report.html:14`
  und 13 weitere Stellen schon setzen. Die Finance5-Regeln ergänzen daran nichts —
  eine eigene Klasse `.finance5-table-scroll` gibt es in diesem Zweig nicht mehr.
- **Grenze:** die Grundseite darf bei 1200px nicht seitlich scrollen; gemessen per
  1px-Sweep 320px–1400px ohne Überstand (Punkt A2/A3).
- **Fehlschlag heißt:** eine Vorlage rendert die Tabelle außerhalb eines
  Scroll-Containers (Upstream-Marke fehlt) — dann ist es kein Designfehler, sondern
  eine fehlende Markup-Stelle; oder die Kopf-/Menüzeile selbst ist zu breit
  (dann ist eine Finance5-Regel schuld, zuerst in
  `public/css/design40/less/finance5/responsive.less` nachsehen).

### Zeile 8 — 400px

- **Weg:** Desktop-Browserfenster auf 400px Breite ziehen (oder DevTools-Emulation
  **ohne** Mobile-User-Agent), jede Maske öffnen.
- **Erwartung:** Der Knopf „Menü ein-/ausblenden" (`.finance5-nav-toggle`) ist
  sichtbar; sein Klick steuert das Menü als Überzug (max. 70vh Höhe, eigener
  Vertikalscroll), Escape schließt es. Die Schnellzugriffsleiste steht **einspaltig**
  (`479`er-Stufe: `grid-template-columns: 1fr`), die Maske ebenfalls (Feldgruppen
  `.wrapper .col` gestapelt). Die Seite scrollt **nicht** seitlich.
- **Wichtig — echtes Handy prüft hier etwas anderes:** `SL/Request.pm:42-46` erkennt
  Mobile am User-Agent (`/Mobi/`) und `SL/Dispatcher/AuthHandler/User.pm:46-48`
  wählt dann das Layout `mobile` (= `SL::Layout::Material`) und **umgeht `menustyle`
  komplett** (Punkt A21). Ein echtes Telefon zeigt also Upstreams Mobile-Oberfläche,
  nicht diese. Wer das Finance5-Bild auf dem Telefon sehen will, setzt in den eigenen
  Einstellungen „Erzwungener Layout-Stil" auf `desktop`. Diese Liste prüft bewusst das
  schmale **Fenster** (Punkt A21).
- **Schon maschinell belegt:** `t/css/finance5_responsive.t` (25 Prüfungen, Nadeln
  auf Quelltext **und** aufgelöste Werte im gebauten `style.css`).
- **Fehlschlag heißt:** Skript fehlt (Menü bleibt in Fluss, kein Knopf — gewollt,
  aber dann ist Zeile 8 nur halb erfüllt), oder eine Upstream-Regel hat gewonnen
  (`float:none` verlor z. B. gegen `scaffolding.less:142` und `lists.less:112`,
  solange `#content` im Selektor fehlte).

### Zeile 9 — Druck

- **Weg:** Einen Beleg (Rechnung, Lieferschein) drucken — Vorschau genügt — und mit
  dem Stand vor diesem Plan vergleichen. Der Zweig hat seit `99244c595` **keine**
  Druckvorlage geändert, außer den sechs Spenderdateien von `8cc7d44ba`; das lässt
  sich maschinell zeigen, der Sichtvergleich dient nur der Absicherung.
- **Maschinell nachprüfbar:**
  ```bash
  git log --oneline --first-parent 99244c595..HEAD -- templates/print SL/Template
  ```
  Erwartet: nur `8cc7d44ba` (sechs Spenderdateien in `templates/print/Standard`,
  bytegleich mit `marei/`, damit das DB-Setup überhaupt durchläuft). Kein eigener
  Treffer außer diesem. **`--first-parent` ist nötig:** ohne die Option sammelt git
  auch die gemergten Upstream-Zweige ein — schon `781c26772` erscheint in der vollen
  Lesart (`git log --oneline --full-history 99244c595..HEAD -- templates/print
  SL/Template`, heute zwei Treffer), und nach jedem weiteren Merge kämen alle
  Upstream-Commits dazu, die je `templates/print` oder `SL/Template` geändert
  haben. **Zwei Lesarten trennen:** *eigene Commits* = das Kommando oben, gleichwertig
  `git log --oneline ^99244c595 ^upstream/master HEAD -- templates/print SL/Template`
  (beide heute: nur `8cc7d44ba`); *alles einschließlich Upstream* = die
  `--full-history`-Variante — sie dient dem Nachschauen, nicht dem Gate. Ein
  Zusatztreiber, der von `upstream/master` aus erreichbar ist, ist **kein**
  Planverstoß. Zusätzlich die Drift-Prüfung aus `AGENTS.md` („Verifikation") —
  erwartet: keine `DRIFT:`-Zeile.
- **Fehlschlag heißt:** ein GUI-Task hat ins Drucksystem gegriffen — das ist ein
  Planverstoß, kein Optikproblem. Für `99244c595` (escaptes HTML-Markup in
  Langtexten) gilt die Abnahme ausdrücklich **nicht**: das ist Vorarbeit außerhalb
  dieses Plans.

### Zeile 10 — ZUGFeRD/Factur-X einer 0%-Rechnung

- **Weg:** Rechnung mit Nullsteuersatz (§12 Abs. 3 UStG, ohne Steuerkonto) anlegen —
  Verkauf → Ausgangsrechnungen → Neue Rechnung, Maske `ar.pl?action=add` — und
  **exportieren**: auf dem Beleg die Combobox „Export" → „Factur-X/ZUGFeRD"
  (`SL/Controller/Invoice.pm:1211`, sendet `action=download_factur_x_xml` mit dem
  Formular; Knopf deaktiviert, wenn der Mandant Factur-X nicht freigeschaltet hat).
  Alternativ, ohne Browser: das XML direkt mit dem Bootstrap-Skript aus `AGENTS.md`
  erzeugen — „Verifikation", Abschnitt ab Zeile 350 („ZUGFeRD-Ausgabe eines Belegs
  erzeugen"); es liegt **außerhalb des Repos** (z. B. `/tmp/<skript>.pl`), und die
  Platzhalter `<Mandant>` und `<benutzer>` sind vor dem Lauf auszufüllen. Aufruf:
  `perl /tmp/<skript>.pl <ar.id> > /tmp/rechnung.xml`.
- **Erwartung:** Im `ApplicableHeaderTradeSettlement` genau **ein**
  `ram:ApplicableTradeTax` je verwendeter Steuerkategorie; für 0 % mit
  `<ram:CategoryCode>Z</ram:CategoryCode>` und `CalculatedAmount` 0.
  Prüfen: `grep -c '<ram:ApplicableTradeTax>' /tmp/rechnung.xml`.
- **Schon maschinell belegt:** `t/db_helper/zugferd_data.t` (15) und
  `t/db_helper/price_tax_calculator.t` (62, `taxes_by_tax_id` in sieben Szenarien) —
  sie sichern den Mechanismus, nicht den konkreten Beleg eines Mandanten.
- **Fehlschlag heißt:** Regression an `SL/DB/Helper/PriceTaxCalculator.pm`
  (BG-23-Aufschlüsselung, upstream `fa08c2613`) → Verstoß gegen BR-Z-01; das ist ein
  Fall für den Upstream-Fix, nicht für die GUI.

### Zeile 11 — Upstream-Merge

- **Weg (künftig):** `git fetch upstream --prune --tags`, dann auf `master`
  `git merge upstream/master` und die GUI-Dateien ansehen.
- **Erwartung:** konfliktfrei. Dieser Zweig hat die Merge-Basis bereits
  aktualisiert (`781c26772`, Eltern `37dfba75a` und `65dc5c130`, konfliktfrei).
  Konflikte in Eigendateien sind ausgeschlossen, solange upstream dieselben
  Pfadnamen **nicht** anlegt: `SL/Layout/Finance5*.pm`,
  `public/css/design40/less/finance5/`, `public/js/kivi.Finance5*.js`,
  `menus/user/70-finance5.yaml`, `t/{css,layout,menu,template}/finance5*`,
  `SL/Helper/Finance5.pm`.
- **Maschinell nachprüfbar:** die Erlaubnisliste in Abschnitt 4.2 — sie muss leer
  bleiben; jede gefundene Datei ist ein ungelisteter Upstream-Griff.
- **Fehlschlag heißt:** Upstream hat einen gleichen Pfadnamen erfunden, oder hier
  wurde ohne eigenen Begründungscommit an einer Upstream-Datei gearbeitet.

## 3. Vergleichsbasis: die alte Oberfläche

### 3.1 Referenzstand holen

Screenshots werden **nicht** committet (sie zeigen echte Mandantendaten). Zum
Vergleich die drei Legacy-Dateien in ein Temp-Verzeichnis legen und gegen eine
**lokale Instanz ohne Echtdaten** prüfen:

```bash
mkdir -p /tmp/f5-abnahme
git show f5/legacy-2018.4.80:menus/erp.ini   > /tmp/f5-abnahme/menu.ini
git show f5/legacy-2018.4.80:SL/Layout/Finance5.pm > /tmp/f5-abnahme/layout.pm
git show f5/legacy-2018.4.80:templates/webpages/layout/javascript_setup.js \
  > /tmp/f5-abnahme/javascript_setup.js
```

Erwartet: drei Dateien (`menu.ini` 742 Zeilen mit genau den elf Top-Level-Abschnitten
`[Master Data]`, `[AR]`, `[AP]`, `[Warehouse]`, `[General Ledger]`, `[Cash]`,
`[Reports]`, `[Batch Printing]`, `[Productivity]`, `[System]`, `[Program]`;
`layout.pm` 199 Zeilen, Kachelblock Zeilen 156-164; `javascript_setup.js` mit
`gotoAngebote`/`gotoAuftraege`/`gotoRechnungen`/`gotoBuchungen`/`gotoBilanzen`
und dem Jahres-Cookie `yearDD`). Der Legacy-Zweig ist lesbar, solange er existiert —
nach einem Löschen des Zweigs sind die Auszüge aus diesen Dateien die einzige
Referenz.

### 3.2 Kachelziele: 2013 und heute

| Kachel | Ziel im Legacy-Zweig (`SL/Layout/Finance5.pm:156-164`, `javascript_setup.js`) | Ziel heute (Menü-ID) | Bewertung |
|---|---|---|---|
| Kunden | `ct.pl?…nextsub=list_names&…status=all` (Liste direkt) | `controller.pl?action=CustomerVendor/search&db=customer` → `ct.pl?action=search` (`master_data_reports_customers`) | Liste → Suchmaske (A20) |
| Waren → heute „Artikel" | `ic.pl?searchitems=part&title=Waren&…generate_report…` | `ic.pl?action=search&searchitems=article` (`master_data_reports_articles`) | Bericht → Suchmaske; Name folgt dem Menü (A19) |
| Lager | `wh.pl?action=generate_report&l_warehousedescription=Y&…` | `wh.pl?action=report` (`warehouse_reports_warehouse_content`) | gleicher Bericht, andere Parameter |
| Angebote | `oe.pl?…nextsub=orders&…type=sales_quotation` + Jahr-Cookie | `oe.pl?action=search&type=sales_quotation` (`ar_reports_quotations`) | Bericht → Suchmaske; Cookie entfällt (A6) |
| Aufträge | `oe.pl?action=orders&…type=sales_order` + Jahr-Cookie | `oe.pl?action=search&type=sales_order` (`finance5_sales_orders`) | eigener Knoten, eigene Beschriftung (A16) |
| Rechnungen | `ar.pl?action=Weiter&nextsub=ar_transactions&open=1&closed=1&l_…` + Jahr-Cookie | `ar.pl?action=search&nextsub=ar_transactions` (`ar_reports_invoices_credit_notes_ar_transactions`) | Vorauswahl wirkt erst in der Liste (A5) |
| Buchungen | `gl.pl?action=generate_report&…category=X&…` + Jahr-Cookie | `gl.pl?action=search` (`general_ledger_reports_journal`) | dito |
| Bilanzen | `rp.pl?title=Summen-+und+Saldenliste&nextsub=generate_trial_balance&reporttype=custom&duetyp=13&…` + Kurz-Jahr-Cookie | `rp.pl?action=report&report=balance_sheet` (`reports_balance_sheet`) | **anderes Dokument** (A18) |
| Erinnerungen | `fu.pl?nextsub=report&…due_only=1&all_users=1&not_done=1…` | `fu.pl?action=search` (`productivity_reports_follow_ups`) | voreingestellte Filter entfallen |

Durchgängige Abweichung: 2013 hingen an den Sprüngen die Spaltenauswahl (`l_…=Y`)
und das Jahres-Cookie (`getYearDDFilterStr`), heute nicht. Die Jahresvorauswahl
übernehmen jetzt die Listen selbst (Zeile 5 und 6), das Cookie und sein Dropdown
sind bewusst nicht portiert (A6).

## 4. Maschinelle Gates

Alle Testläufe brauchen das Präfix — ein einmaliger `export` wirkt nicht über
Agent- und Skriptläufe hinweg, und ohne Präfix bricht `t/001compile.t` mit
`Can't locate Sys/CPU.pm`. **Verzeichnisse als Argument funktionieren nicht**
(`perl t/test.pl t/menu` bricht mit Exit 21): immer globben.

### 4.1 Testsuiten

```bash
cd /home/mark/git/kivitendo-erp
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/css/*.t t/layout/*.t t/menu/*.t t/controllers/finance5_year_preselect.t
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/db_helper/price_tax_calculator.t t/db_helper/zugferd_data.t
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/000setup_database.t
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/001compile.t t/004template.t
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl
```

Ergänzend — die zwei GUI-Suiten, die der Brief nicht nennt, weil sie erst nach ihm
entstanden sind (Task 4 bzw. Task 2b):

```bash
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/template/design40_menu_render.t t/controllers/finance5_menustyle_choice.t
```

- **Erwartet:** `Result: PASS` in jeder Zeile. Am 2026-12-09 gemessen: erste Zeile
  `Files=7, Tests=144`, ergänzende `Files=2, Tests=16`, db_helper `Files=2,
  Tests=77`, Setup `Files=1, Tests=1`, Compile/Template `Files=2, Tests=1255`.
- **Anteile der ersten Zeile** (nach `t/000setup_database.t` einzeln gelaufen, alle
  `Result: PASS`): `finance5_theme.t` 13, `finance5_responsive.t` 25,
  `finance5_dispatcher.t` 22, `finance5_quickbar.t` 7, `finance5_menu.t` 24,
  `parse_access_string.t` 19, `finance5_year_preselect.t` 34; dazu
  `design40_menu_render.t` 7 und `finance5_menustyle_choice.t` 9.
- **Reihenfolge zählt:** Vor einzelnen Suiten mit Datenbankzustand gehört ein frisches
  Setup. Ein Einzellauf ohne `t/000setup_database.t` kann Fehlschläge melden, die keine
  sind (bekannter Fall: `t/secrets.t` → „doppelter Schlüsselwert verletzt
  Unique-Constraint »secrets_tag_key«"). Erst setup, dann erneut prüfen, bevor ein
  Fehlschlag einem Task angelastet wird.
- **Bekannter Ausnahmefall:** `t/wh/inventory.t` kann mit den Prüfungen 35 und 53
  `got: undef` melden und dann den Volllauf auf `Result: FAIL` ziehen (Punkt A15,
  bekannt-instabil, nicht aus diesem Zweig). Am 2026-12-09 trat es weder im Volllauf
  noch im Task-6-Abschlusslauf auf — ein Auftreten ist also kein Gate-Fehlschlag
  dieses Zweigs, aber nach `AGENTS.md` zu belegen, dass genau diese zwei Prüfungen
  gemeckert haben und keine dritte.
- **Zwei Meldungen sind kein Fehler:** `Can't opendir(webdav/1): Permission denied`
  beim DB-Setup und die `TODO passed:`-Zeilen (`record_links.t`, `xml_invoice.t`).
- **Was `PASS` nicht beweist:** eine mit `plan skip_all` erklärte Suite meldet
  ebenfalls `PASS`. Wer grün meldet, gibt den Befehl mit an (siehe `AGENTS.md`,
  Abschnitt „Verifikation").

### 4.2 Prüfungen vor dem Push

```bash
git grep -I -E -e "Think5" -e "DE[0-9]{9,}" HEAD -- templates users
git rev-list --objects --all | grep -c templates/think5
git diff --name-only upstream/master HEAD | grep -v "^templates/print\|^f5-images\|^public/css/design40\|^public/js/kivi.Finance5\|^menus/user/70\|^t/\|^doc/\|^docs/\|^AGENTS.md\|^README.md\|^LICENSE\|^templates/.gitignore\|^templates/design40_webpages/menu/finance5_quickbar.html\|^templates/design40_webpages/am/config.html\|^templates/design40_webpages/admin/edit_user.html\|^locale/\|^SL/Layout/Finance5\|^SL/Dispatcher.pm\|^SL/Layout/Dispatcher.pm\|^SL/DB/Helper/PriceTaxCalculator.pm\|^SL/Helper/UNECERecommendation20.pm\|^SL/Helper/Finance5.pm\|^SL/Controller/\|^SL/Template/\|^bin/mozilla/ar\.pl$\|^bin/mozilla/gl\.pl$"
```

- **Erwartung Zeile 1: genau 13 Treffer — nicht null, nicht mehr** (Grundlinie in
  `AGENTS.md`, „Datenpolitik"). Alle liegen in `templates/print/*/firma/`;
  elf Zeilen stehen inhaltlich genauso in `upstream/master`. **Alarm** ist der Lauf
  bei einem Treffer außerhalb von `templates/print/*/firma/`, bei einem `Think5`-Treffer
  (aktuell 0) oder in einer Datei, die es in `upstream/master` nicht gibt. Vor dem
  Upstream-PR sind `templates/print/RB/firma/{ident.tex,euro_account.tex,briefkopf.png}`
  zu neutralisieren.
- **`AGENTS.md` von diesem Lauf nicht erfasst** — der Befehl scannt nur `templates` und
  `users`. Genau deshalb dürfen in `AGENTS.md` keine vollständigen Kennungen stehen:
  IBAN und USt-IdNr sind dort mit `DE87…` und `DE238…` abgekürzt, die Datenbanknamen heißen
  „die produktive Mandantendatenbank" und „die Auth-Datenbank der Produktion", und die
  echten Namen stehen nur in `AGENTS.local.md`, das über `.git/info/exclude` ausgeschlossen
  ist (Zeile 2 des Befehls bestätigt dasselbe für `templates/think5/`). Wer in `AGENTS.md`
  ausschreibt, umgeht das Gate — vor jedem Push deshalb zusätzlich
  `grep -nE "DE[0-9]{9,}" AGENTS.md`, das muss leer sein.
- **Erwartung Zeile 2: `0`.**

**Legende zur Erlaubnisliste** — jeder Eintrag des dritten Befehls (Code oben) mit
Herkunft und Grund. Bei Präfixen gilt die Begründung für alle darunter fallenden
Dateien der Diff-Liste.

| Eintrag der Liste | Herkunft | Begründung |
|---|---|---|
| `^SL/Template/` | Commit `99244c595` (Planbeginn `9f86907a6`) | escaptes HTML-Markup in Langtexten (`LaTeX.pm`, `OpenDocument.pm`, `Simple.pm`); **paralleler Fix vor Planbeginn, kein GUI-Bestandteil**, Upstream-PR-Kandidat (Abschnitt 7) |
| `^bin/mozilla/ar\.pl$`, `^bin/mozilla/gl\.pl$` | Task 6 (`f7e2cac65`, `fa4483939`) | die Listen wohnen in diesen Legacy-Skripten (`ar.pl:1129` `sub ar_transactions`, `gl.pl:471` `sub generate_report`); ein Filter stattdessen in `SL/AR.pm`/`SL/GL.pm` hätte dieselben Listen für Altzugriffe mitumgestellt und gemergte Belege über `bin/mozilla/cp.pl:196` (Kundenrechnung → `AR->ar_transactions`) **unfindbar gemacht** — Vorsatz, nicht Versehen |
| `^SL/Controller/` (hezu: `Admin.pm`), `^templates/design40_webpages/am/config.html`, `^templates/design40_webpages/admin/edit_user.html` | Task 2/2b (`adade538f` Auswahl, `ebed9ac72`, `d3840c4ea`, `b39250816`) | Menüstil `finance5` in beiden Masken wählbar (`SL/Controller/Admin.pm:539-546`, `edit_user.html:79`, `config.html:124`); die Voreinstellung `neu` in `Admin.pm:123` bleibt unangetastet |
| `^SL/Layout/Dispatcher.pm` | Task 2 (`adade538f`) | zwei Zeilen (`use SL::Layout::Finance5;` + Registrationszeile in `sub new`); **Operatorentscheid gegen eine `modules/override`-Kopie** — die Kette wäre sonst dupliciert und bei jedem Upstream-Wechsel konfliktbehaftet; PR-Kandidat (Abschnitt 7) |
| `^SL/Helper/UNECERecommendation20.pm`, `^SL/DB/Helper/PriceTaxCalculator.pm` | vor dem Plan (Linie `master`, AGENTS.md „Stand der Portierung") | ZUGFeRD-Fixes: Einheiten kWh/kWp/`x`, `taxes_by_tax_id` auch ohne Steuerkonto (BG-23, Verstoß gegen BR-Z-01); gehören als Fix nach upstream, nicht GUI |
| `^locale/` | Task 2b (`ebed9ac72`, `d3840c4ea`) | `t/structure/locales.t` erzwingt Paar-Dateien: jede neue msgid muss in `de/all` **und** `en/all` stehen, englischer msgstr leer |
| `^templates/.gitignore` | `2a9a4e370` | **Datenpolitik**: echtes Mandantengut (`think5`, `deltamind`, `demo*`) dauerhaft aus dem Track, Regel vom alten Zweig übernommen |
| `^public/js/kivi.Finance5`, `^templates/design40_webpages/menu/finance5_quickbar.html`, `^SL/Layout/Finance5` (`.pm`, `Quickbar.pm`), `^SL/Helper/Finance5.pm`, `^public/css/design40/less/finance5/`, `^menus/user/70` | Tasks 1-6 | **neue Dateien**, keine Upstream-Dateien — Konflikte nur, wenn upstream dieselben Pfadnamen erfindet (Zeile 11) |
| `^templates/print`, `^f5-images`, `^README.md`, `^LICENSE` | vor dem Plan | übernommen: Druckvorlagensätze (`RB` angepasst, `marei`/`mersiha` eigen, `Standard` mit sechs Spenderdateien aus `8cc7d44ba`), Skin-Bilder, README, Lizenz — alles Bestand der `master`-Linie, nicht dieses Plans |
| `^AGENTS.md`, `^doc/`, `^docs/`, `^t/` | alle Tasks | Doku dieses Zweigs und **neue** Testdateien. `t/` ist überwiegend Upstream-Bestand — 118 Testdateien in `upstream/master`, 127 hier; keine Upstream-Testdatei ist verändert oder gelöscht. Der Zweig legt seit Planbeginn **acht** eigene darunter: `t/css/finance5_theme.t` (`f30621bd1`), `t/layout/finance5_dispatcher.t` (`adade538f`), `t/controllers/finance5_menustyle_choice.t` (`ebed9ac72`), `t/menu/finance5_menu.t` (`6d98db7f9`), `t/css/finance5_responsive.t` (`ea8b49f02`), `t/layout/finance5_quickbar.t` und `t/template/design40_menu_render.t` (`94e8c8802`), `t/controllers/finance5_year_preselect.t` (`f7e2cac65`). Neunte neue Datei ist `t/template/format_html.t` aus dem Parallel-Fix `99244c595` vor Planbeginn (Zeile `^SL/Template/` oben), also kein GUI-Bestandteil |
| `^SL/Dispatcher.pm` | — | **von diesem Zweig nie berührt** (Diff gegen `upstream/master` ist leer); Listenmitglied nur, weil die Request-Kette je nach Ausprägung dort anfassen *könnte* — bewusst toleriert, damit künftige Griffe nicht sofort als Liste versagt aussehen |

Die Liste ist bei mehreren Präfixen **bewusst permissiv**: `^SL/Controller/`,
`^t/`, `^locale/`, `^doc/`, `^docs/` (und `^public/css/design40`, `^templates/print`)
erlassen jede Datei unter diesem Pfad, nicht nur die tatsächlich berührten. Sie ist
ein Wecker gegen vergessene Begründungen, kein Ersatz für sie — jeder Treffer, den
die Liste durchlässt, muss weiterhin im eigenen Commit begründet sein, und neue
Präfixe kosten einen Begründungscommit.

- **Erwartung Zeile 3: leer.** Der Abgleich steht erst seit dem Upstream-Merge
  `781c26772` unter null; vor dem Merge meldete er `SL/SEPA/XML.pm`,
  `scripts/generate_client_js_actions.tpl` und fünf `public/js/*.js` — das war keine
  Zweigänderung, sondern die fehlende Merge-Basis. Jeder Treffer in diesem Lauf ist
  ein Eingriff in eine Upstream-Datei, der nicht auf der Liste steht: entweder in die
  Liste aufnehmen (mit Begründung im Commit) oder die Änderung zurücknehmen. Vor dem
  Push **nicht** umschiffen, nur weil die Liste bequem ist.

### 4.3 Gebautes CSS und Druckvorlagen

```bash
cd /home/mark/git/kivitendo-erp/public/css/design40/less
npx --yes -p less -p less-plugin-clean-css lessc --clean-css=--advanced style.less /tmp/style-pruefung.css
cmp /tmp/style-pruefung.css ../style.css && echo "bytegleich"
cd /home/mark/git/kivitendo-erp
for f in images/draft.png images/hintergrund_seite1.png images/hintergrund_seite2.png \
         images/schachfiguren.jpg kivitendo.sty requirement_spec.tex; do
  [ "$(git rev-parse HEAD:templates/print/Standard/$f)" = \
    "$(git rev-parse HEAD:templates/print/marei/$f)" ] || echo "DRIFT: $f"
done
```

- **Erwartet:** `bytegleich` (Stand 2026-12-09: 155870 Bytes; `less` 4.9.1,
  `less-plugin-clean-css` 1.6.0) und keine `DRIFT:`-Zeile.
- **Fehlschlag heißt:** LESS geändert und `style.css` nicht nachgebaut — dann ist
  ausgeliefertes Design und Quelltext getrennt. Die Nadeln von
  `t/css/finance5_theme.t`/`t/css/finance5_responsive.t` lesen die committete Datei,
  bemerken einen vergessenen Nachbau also **nicht** (Punkt A22) — dieser Vergleich
  hier ist das einzige Mittel dagegen. Bei abweichenden Bytes zuerst die
  Plugin-Versionen vergleichen.

### 4.4 Nach dem Deploy: FCGI-Worker neu starten

```bash
ps -o pid,lstart,cmd -C perl | grep dispatcher.fcgi    # welche Worker laufen, seit wann
kill <pid>                                            # Worker laufen als $USER, kein sudo nötig
```

Menü- und Layout-Änderungen wirken auf dieser Maschine erst nach einem Worker-Neustart
(`%SL::Menu::menu_cache` hängt am Prozess); der nächste Request startet den Prozess neu.
**Nachgewiesener Stand am 2026-12-09:** die laufenden `fcgi/dispatcher.fcgi` stammen vom
2026-12-08 12:24 und sind damit älter als die Menü-, Layout- und Listen-Commits der
Tasks 3 bis 6 (Punkt A17). Ein Browser-Befund ohne vorherigen Neustart prüft also einen
alten Stand — erst neu starten, dann beurteilen.

## 5. Bekannte Abweichungen und offene Entscheidungen

Die Punkte A1 bis A17 stammen aus dem Führer des Plans — unverändert, aber **nicht**
in dessen Reihenfolge: numeriert ist nach Herkunft (Task 1 bis 6) und Thema, der
Plan-Führer selbst geht durchnummeriert von Task zu Task. A18 bis A21 sind Befunde
dieser Abnahme (Task 7); A22 bis A24 wurden beim Nachlesen der Task-Berichte
(1/2b/5) nachgetragen. Die Herkunft steht in jedem Punkt. Kurz nach Themen: Aussehen A1-A3, A12, A24; Sprache/Typografie A4, A9;
Jahresvorauswahl A5-A7; Scripting, Menü und Kacheln A8, A16, A18-A20;
Testwächter A10, A11, A13, A14, A22, A23; Betrieb und Umgebung A15, A17, A21.

### A1 — Kacheln sind nackte Textlinks, der Leistenknopf bleibt upstream-grün

- **Herkunft:** Task 4/5 (`94e8c8802`, `bb269912a`, `ea8b49f02`); Vorsatz aus dem Plan.
- **Befund:** Die Leiste rendert eine schlichte Liste aus Textlinks
  (`templates/design40_webpages/menu/finance5_quickbar.html`); die Regeln in
  `responsive.less` geben ihr `display:block` und `padding:.2em .5em`, aber keine
  Kacheldeko (kein Rahmen, keine Grundfläche, kein Icon). Der Knopf der
  Schnellzugriffsleiste (`.finance5-quickbar-toggle`) übernimmt deshalb die
  Upstream-Knopffarbe: `@button-strong-bg` = `@brand-color` = `#406449`
  (`variables_color_style.less:47`, `variables.less:505`) — ein Grün, nicht das
  Navigationsblau `@f5-primary` (`#1b3f77`). Der Menüknopf `.finance5-nav-toggle` ist
  nur in der ≤767er-Stufe blau (`responsive.less`, `background: @f5-primary`) und auf
  breiten Fenstern gar nicht im Bild; `theme.less` fasst bisher nur
  `@f5-page-bg`, Linkfarbe und `#content`-Breite.
- **Offene Entscheidung:** Soll die Leiste wie 2013 als Kasten mit Hintergrund
  aussehen (dann: `finance5.less`/`theme.less` ergänzen, Nadel in
  `t/css/finance5_theme.t`), oder bleibt sie bewusst reduziert?
- **Aufwand:** kleine, lokal begrenzte Theme-Arbeit; keine Markup-Änderung nötig.

### A2 — Kacheltext steht bei 857-880px 1-5px über seiner Box

- **Herkunft:** Task 5, gemessen per CDP-Sweep in 1px-Schritten 320px-1400px
  (`0cb4f88b8`).
- **Befund:** Im Band 857px-880px (1023er-Stufe, fünf Spuren) überragt der Text des
  längsten Kachelworts den Kachelrand um 1px bis 5px — er reicht also in den 4,2px
  Zwischenraum und das 7px-Polster der Nachbar-Kachel. **Kein Seitwärtsscroll**
  (Dokumentbreite = Viewport) und kein Zusammenstoß mit Nachbar-Kacheln; bei 768px,
  900px und 1023px misst der Überstand 0px.
- **Zwei Gegenmittel wurden gemessen und verworfen:** Trennung auch im Grundzustand
  (dann vierte Zeile mit 10px Rest bei 900px — auf dem breiten Bild schlimmer als
  der Restbefund) und eine höhere Untergrenze der 1023er-Spur (13em statt 12em → bei
  900px vier Spuren zu 222px in drei Reihen statt fünf zu 176,6px in zwei Reihen —
  anderes Bild als von Task 4/5 beschrieben).
- **Offene Entscheidung:** Band hinnehmen, oder umstellen.
- **Wenn umgestellt:** `public/css/design40/less/finance5/responsive.less`,
  1023er-Stufe, dann `style.css` neu bauen (4.3) und die Nadeln in
  `t/css/finance5_responsive.t` anpassen.

### A3 — Aktionsleiste 201px hoch bei ≤767px, Schnellzugriffsleiste 121px bei 500px

- **Herkunft:** Task 5 (`7596cc1f3`, `0cb4f88b8`), gemessen bei 500px und 600px.
- **Befund:** Die Aktionsleiste ist im schmalen Bild **201px** hoch statt der
  upstream-üblichen 66-72px, weil jede Combobox-Kapsel eine eigene Zeile bekommt
  (`float:none; clear:both` in der 767er-Stufe). Das ist der Preis dafür, dass
  geöffnete Kapseln nicht mehr beschnitten waren: vorher hing „Export" 125px über
  der linken Kante, alle vier Einträge (Vorschau, Drucken und Buchen, E-Mail,
  Factur-X/ZUGFeRD/XRechnung) waren unsichtbar und nicht treffbar; ohne `clear`
  lagen alle Kapseln auf top 245 — also deckungsgleich und nur eine treffbar.
  Die Schnellzugriffsleiste ist 121px statt 105px hoch, weil die längste Kachel
  durch `overflow-wrap: break-word` eine Zeile mehr braucht (54px → 70px).
- **Abwägung:** sichtbar und bedienbar statt kompakt.
- **Offene Entscheidung:** Kompaktheit auf schmalen Fenstern (Akkordeon, eigene
  Zeile nur für die Kapsel „Export", oder kürzere Kacheltexte).

### A4 — Wortumbruch ist hart, ohne Trennstrich

- **Herkunft:** Task 5, gemessen.
- **Befund:** Getrennt wird hart, weil die Auslieferung kein `lang`-Attribut setzt —
  `SL/Form.pm:475` schreibt ein nacktes `<html>`. `hyphens: auto` wirkt dadurch
  nicht; nachträglich gesetztes `lang="de"` bzw. `lang="en"` ließ das Testwort
  dennoch ungetrennt (Überstehen 9px, Höhe 54px).
- **Upstream-fähiger Kandidat:** `lang` aus `$::locale` an `<html>` — klein, allgemein
  nützlich (Sprachausgabe und Screenreader sind darauf angewiesen), gehört als PR nach
  upstream, nicht als Dauerlösung in diesen Zweig. Bis dahin bleibt A2/A3 die harte
  Trennung.

### A5 — Suchmasken-Felder der Rechnungs- und Hauptbuchliste bleiben leer

- **Herkunft:** Task 6 (`f7e2cac65`), Plan-Block „Offene Punkte".
- **Befund:** Die Vorauswahl wirkt in Kopfzeile und Filter der **Liste**
  (`Von 1. Januar 2026 bis 31. Dezember 2026`, gemessen mit Belegen 2026/2021),
  aber `templates/design40_webpages/ar/search.html` und `gl/search.html` zeigen
  leere Datumsfelder: `SL/Presenter::Tag.pm:614` (`date_tag`) nimmt den Wert nur als
  Argument, nicht aus `$::form`. **Im Test gemessen**
  (`t/controllers/finance5_year_preselect.t`, keine Browserbeobachtung): `value=""`,
  auch wenn `$::form->{transdatefrom}` gesetzt ist.
- **Was Vorbelegen bräuchte:** beide Templates ändern (zwei weitere Upstream-Dateien
  auf der Erlaubnisliste) plus denselben Helfer-Aufruf in `sub search` von
  `bin/mozilla/ar.pl` und `bin/mozilla/gl.pl`. Das AP-Gegenstück zeigt, wie es
  aussieht (`ap/search.html:73`: `P.date_tag('transdatefrom', transdatefrom)`).
- **Entscheidung offen:** Felder füllen (Upstream-Griff +1, Nutzen: Lesezeichen und
  „Suche ändern" zeigen den tatsächlichen Bereich) oder leer lassen (weniger Eingriff,
  Kopfzeile der Liste genügt als Anzeige).

### A6 — Kein „alle"-Schalter wie 2013

- **Herkunft:** Task 6, Plan-Block „Offene Punkte".
- **Befund:** 2013/2016 gab es im Menükopf ein Jahresdropdown, dessen Auswahl als
  `year=`-Parameter in jeden Leisten- und Menüsprung wanderte (`yearDD`-Cookie,
  `getYearDDFilterStr` mit Sonderwert `all`). Heute heißt „der ganze Bestand": einen
  umfassenden Bereich eintippen; „beide Felder leer lassen" heißt wieder
  **laufendes Jahr** — der Helfer setzt nur, wenn beide Seiten leer sind.
- **Ein echter „alle"-Schalter wäre** eine eigene Stil-/Cookie-Aufgabe
  (Aufbewahrung pro Benutzer/Browser, Wirkung auf beide Listen) und kein
  Listenfilter. Nicht Teil dieses Plans.

### A7 — Eingangsrechnungsliste (`ap.pl`) bleibt unvoreingestellt

- **Herkunft:** Task 6, Plan-Block „Offene Punkte".
- **Befund:** Der Brief nannte Rechnungs- und Hauptbuchliste; die
  Eingangsrechnungsliste (`bin/mozilla/ap.pl`) wird weiterhin ohne Vorauswahl
  geöffnet. Die Asymmetrie ist bewusst und gehört benannt, nicht stillschweigend
  erweitert.
- **Wenn gewünscht:** ein dritter Aufruf von `SL::Helper::Finance5::preselect_year`
  an der entsprechenden Stelle in `ap.pl` plus die Feldnamen dieser Maske — und ein
  Eintrag `bin/mozilla/ap\.pl` in der Erlaubnisliste (4.2).

### A8 — Kurzes Menü-Aufblitzen vor `DOMContentLoaded` bei Schmalbild

- **Herkunft:** Task 5 (`ea8b49f02`).
- **Befund:** Der Menüknopf kommt mit `hidden` aus der Antwort und wird erst im
  Skript sichtbar; bis dahin ist das Menü im Fluss und kann einen Moment lang
  offen stehen, bevor `.finance5-skin[data-f5-nav-collapsed]` greift.
- **Idee verworfen:** ein `<noscript>`-Block zugunsten von Markup, das **ohne**
  JavaScript in Fluss bleibt (Bedienbarkeit vor Blitzfreiheit).
- **Als Option notiert:** `media`-Attribut am Überzug, oder die
  `data-f5-nav-collapsed`-Anfangsstellung serverseitig setzen (dazu müsste der
  Zustand aus der Session kommen, nicht aus dem Skript).

### A9 — Umlaute in TAP-Beschreibungen erscheinen als Latin-1/`?`

- **Herkunft:** Tasks 0-6 (alle Suiten mit deutschen Testnamen).
- **Befund:** Die Beschreibungen (`ok 1 - Rechnungsliste ohne Datum: …`) erscheinen
  im Terminal fehlerhaft kodiert, weil kein Test im Repo eine Ausgabeschicht setzt
  (kein `binmode STDOUT, ':encoding(UTF-8)'` bzw. `Test::More`-Filter).
- **Folge:** rein kosmetisch, aber störend beim Ablesen. Zweig-Follow-up: entweder
  `t/test.pl`/die betroffenen Suiten auf UTF-8-Ausgabe stellen, oder Beschreibungen
  durchgehend ASCII halten. Nicht Gate-relevant.

### A10 — `mx-`-Guard scannt nur drei Dateien

- **Herkunft:** Task 5 (`7596cc1f3`), Wächter in `t/css/finance5_responsive.t`
  Prüfung 9 (Muster Zeile 116, assertion Zeilen 119-120).
- **Nachgezogen (Hygiene-Commit nach der Abnahme):** das Muster war
  `mx-[a-z][a-z-]*` und erfasste damit nur Namen aus Kleinbuchstaben und
  Bindestrichen — ein Name wie `mx-h3-caption` wäre durchgerutscht, während der
  Kommentar Vollständigkeit behauptete. Es heißt jetzt `mx-[A-Za-z0-9][-A-Za-z0-9_]*`
  und fängt Ziffern und Großbuchstaben mit; der Nadeltest läuft unverändert auf null
  Treffer, weil die drei betroffenen Regeln weg sind.
- **Befund (bleibt):** Der Guard scannt nur drei Dateien (`theme.less`,
  `finance5.less`, `responsive.less`), nicht die Upstream-Hooks
  `custom.less`/`custom_less_variables.less`.
- **Sorge:** Der Guard soll tote Upstream-Mischungsnamen aus den **eigenen** Regeln
  fernhalten; die Hooks sind bewusst nicht gemeint, weil dort keine Finance5-Regeln
  stehen sollen — siehe `public/css/design40/less/finance5/README.md`.
- **Wenn verschärft werden soll:** Dateiliste prüfen und die Nadel selbst nachziehen —
  am Muster ist nichts mehr offen.

### A11 — `stufe()` im Responsive-Test ankert am ersten Vorkommen der Breite

- **Herkunft:** Task 5, Helfer `stufe()` in `t/css/finance5_responsive.t`.
- **Befund:** Der Helfer sucht den ersten Treffer der Breitenzahl in
  `responsive.less`. Ein Kommentar, der dieselbe Zahl früher nennt, oder ein zweiter
  `@media`-Block derselben Breite lenkt alle Nadeln um — der Test prüft dann eine
  andere Stufe, als er sagt, und bleibt grün.
- **Gegenmaßnahme heute:** Prüfung 6 und 19 unterscheiden 767er- und 479er-Stufe
  strukturell, weil beide dieselbe Kette liefern.
- **Robuster wäre:** Anker auf `@media screen and (max-width: NNNpx) {` statt auf
  die nackte Zahl.

### A12 — Kein `flow-root`-Fallback für Altbrowser

- **Herkunft:** Task 5 (`ea8b49f02`).
- **Befund:** Die Aktionsleiste nutzt `display: flow-root`, um die schwimmenden Knöpfe
  einzuschließen, ohne Inhalt abzuschneiden (`overflow:hidden` schnitt die
  Export-Liste still um 125px ab). Browser ohne `flow-root` (vor Chrome 108,
  Firefox 53, Safari 13) zeigen die Leiste ungefasst.
- **Risikoeinschätzung 2026:** gering; ein `display:block`-Fallback mit
  `overflow:visible` wäre möglich, würde aber denselben Beschnitt wie früher
  zurückbringen, wenn er mit `hidden` gearbeitet wird.

### A13 — Nachzug im Test zur Jahresvorauswahl

- **Herkunft:** Task 6 (`t/controllers/finance5_year_preselect.t`).
- **Drei Fundstellen:**
  - Der Kommentar zu `SL/ReportGenerator.pm:416` (Test, Zeilen 176-179) ist
    **falsch herum**: Zeile 416 schaltet `SHOW_EXPORT_BUTTONS` an Daten gebunden,
    die Export-Verstecktfelder selbst (`EXPORT_VARIABLES`, Zeile 420) zeichnet der
    ReportGenerator auch bei leerer Liste. „kein Feld" und „offenes Feld" fallen dort
    also nicht zusammen, wie der Kommentar behauptet.
  - Die Helfer-Abdeckung ist asymmetrisch: der Fall „nur Ende gesetzt" ist
    unit-getestet, „nur Anfang" nicht.
  - `$anfang` und `$ende` (Zeilen 70-71) sind unbenutzt — Überbleibsel aus der
    Vor-Fix-Fassung.
- **Einordnung:** Drei Nachzüge im Test, kein Funktionsfehler — die 34 Prüfungen
  sind grün und beschreiben das Verhalten der Listen korrekt.

### A14 — Veraltete Wortlaute in Tests und Modulkommentaren (Task 4)

- **Herkunft:** Task 4 (`bb269912a`), Minor-Liste des Reviews.
- **Drei Stellen:**
  - `t/menu/finance5_menu.t:45-46` sagt, alle neun IDs seien Knoten „anderer
    Menüdateien"; seit Task 4 liegt einer der neun (`finance5_sales_orders`) in
    `menus/user/70-finance5.yaml` — richtig wäre „acht davon".
  - `t/layout/finance5_dispatcher.t:46` und `SL/Layout/Finance5.pm:14-15` sagen, jede
    Kachel zeige „eine Liste"; zwei Ziele (`reports_balance_sheet`,
    `warehouse_reports_warehouse_content`) sind Berichte. Wortlaut, nicht Substanz.
  - `t/menu/finance5_menu.t:156` (Prüfung 3f) vergleicht gegen die hart kodierte
    Original-ID (`ar_reports_sales_orders`); robuster wäre der aus Prüfung 3d
    ermittelte Duplikat-Knoten.

### A15 — `t/wh/inventory.t` 35/53 bekannt-instabil

- **Herkunft:** Task 0/5, dokumentiert in `AGENTS.md` („Verifikation").
- **Befund:** Die Prüfungen 35 und 53 („Comments for assembly with service
  productions are ok") fallen mit `got: undef` gegen einen erwarteten Kommentar.
  Reproduziert, **nachdem** die Zweigdateien auf den Stand davor zurückgesetzt
  waren — die Fehlstelle hängt also nicht an diesem Zweig. Die Fälle hängen an
  datierten Lagerbewegungen und an der Sortierreihenfolge des Lagerjournals.
- **Regel:** als bekannt-instabil führen, nicht den Tasks anlasten; Kandidat für ein
  Upstream-Issue. Bei einem Volllauf ohne diese zwei Fehlschläge ist nichts kaputt —
  er trat am 2026-12-09 (Task-6-Abschlusslauf) nicht auf.

### A16 — Verkauf → Berichte listet „Aufträge" neben „Auftragsbestätigungen"

- **Herkunft:** Task 4 (`94e8c8802`), bewusste Folge der Umbenennung durch
  `menus/user/90-sales-order-intake.yaml`.
- **Befund:** Der Upstream-Knoten `ar_reports_sales_orders` (order 300) heißt seit
  dieser Datei „Auftragsbestätigungen" und zeigt dieselbe Adresse
  (`oe.pl?action=search&type=sales_order`). Für die 2013er Kachelbeschriftung
  „Aufträge" wurde ein zweiter Knoten `finance5_sales_orders` (order 310, eigenes
  `access:` aus dem Original übernommen) angelegt. Beide stehen also im selben
  Untermenü auf derselben Adresse mit verschiedenen Namen.
- **Status:** einzige erlaubte Doppelroute; `t/menu/finance5_menu.t` (3d/3e/3f)
  whitelisted genau diese eine, jede weitere Doppelroute lässt den Test fallen.
- **Andere Auflösung wäre:** die Leiste doch an `ar_reports_sales_orders` hängen und
  die 2013-falsche Beschriftung „Auftragsbestätigungen" akzeptieren — zugunsten der
  korrekten Bezeichnung verworfen.

### A17 — FCGI-Worker müssen nach Menü-/Layout-Deploys neu starten

- **Herkunft:** Tasks 3-6, dokumentiert in `AGENTS.md` („Verifikation").
- **Befund:** `%SL::Menu::menu_cache` hängt am Prozess; ohne Neustart ist das
  ausgelieferte Menü der Stand beim Worker-Start. Nachgemessen am 2026-12-09: die
  laufenden `fcgi/dispatcher.fcgi` sind seit 2026-12-08 12:24 im Dienst, also älter
  als alle Menü-, Layout- und Listen-Commits der Tasks 3 bis 6. Für die Abnahme heißt
  das: Zeilen 1-4 und 8 sind **erst nach einem Worker-Neustart** gültig zu beurteilen
  (Befehl in Abschnitt 4.4).

### A18 — Die Kachel „Bilanzen" zeigt heute die Bilanz, 2013 die SuSa

- **Herkunft:** bei der Abnahme (Task 7) aufgefallen, durch Vergleich mit
  `javascript_setup.js:98-100` im Legacy-Zweig.
- **Befund:** `gotoBilanzen()` wurde erst mit `12868dc3f` angelegt und zeigte
  `rp.pl?title=Summen-+und+Saldenliste&nextsub=generate_trial_balance&reporttype=custom&duetyp=13&…`
  — eine Summen- und Saldenliste, auf der `a6d99dcd4` die „Dinance5"-Exporte
  (Bilanz-PDF, Eröffnungs-/Schlussbilanzbuchungen) platzierte. Die neue Kachel zeigt
  Upstreams Bilanzbericht (`reports_balance_sheet`).
- **Folge für die Abnahme:** Zeile 2 ist für diese Kachel **nicht** im Sinne „wie
  2013" erfüllbar, solange `a6d99dcd4` nicht portiert ist — die SuSa-Seite bietet
  ohne ihn keine Exporte an. Der Kommentar in `SL/Layout/Finance5.pm:14-15` („jedes
  zeigt wie 2013 eine Liste") liest sich, als sei das der 2013er Ziel; für diese
  Kachel ist er es nicht.
- **Offene Entscheidung:** Kachel auf den Upstream-Knoten `reports_trial_balance`
  (SuSa, `menus/user/00-erp.yaml:926`) umhängen und die Exporte als eigenen Task
  portieren, oder Bilanz als „verbessertes" Ziel bestätigen und den Kommentar in
  `SL/Layout/Finance5.pm` berichtigen?

### A19 — „Waren" heißt die Kachel „Artikel"

- **Herkunft:** Task 4, bewusst hingenommen (in `SL/Layout/Finance5.pm` vermerkt).
- **Befund:** Die Leiste übernimmt Beschriftungen aus dem Menü, und der 4.1.1-Knoten
  heißt „Artikel" (`master_data_reports_articles`, msgid `Articles`). Dazu trägt er
  wie Upstream `searchitems=article`, während 2013 `searchitems=part` plus
  `title=Waren` sendete.
- **Entscheidung:** Name folgt dem Menü, damit Leiste und Menü nicht auseinander-
  laufen; 2013-Nostalgie wäre eine zweite Wahrheit (msgid überschreiben und damit
  auch den Menüpunkt umbenennen).

### A20 — Alle neun Kacheln enden auf einer Such- oder Filtermaske, nicht auf einer Liste

- **Herkunft:** bei der Abnahme (Task 7) nachgemessen, Vergleich mit
  `javascript_setup.js` und `SL/Layout/Finance5.pm:156-164` des Legacy-Zweigs.
- **Befund:** 2013 war die Leiste ein **Direktzugriff auf die fertige Liste** — die
  Sprünge trugen Spaltenauswahl (`l_…=Y`), Filter (`open=1&closed=1`,
  `due_only=1&not_done=1`, `status=all`) und Sortierung gleich mit, und das
  Jahres-Cookie setzte den Zeitraum. Heute löst jede Kachel über den Menü-Knoten die
  zugehörige Maske aus und endet dort: `ct/search` (Kunden), `ic/search` (Artikel),
  `wh/report_filter` (Lager), `oe/search` (Angebote, Aufträge), `ar/search`
  (Rechnungen), `gl/search` (Buchungen), `fu/search` (Erinnerungen), `rp/report`
  (Bilanzen). Ein Klick zeigt also die Maske, erst das Absenden liefert die Liste —
  eine echte Verhaltensänderung gegenüber 2013, die Prüfpunkt 2 berührt.
- **Ausnahme, die für die Abnahme zählt:** Bei Rechnungen und Buchungen sitzt die
  Jahresvorauswahl schon in den Request-Parametern (`bin/mozilla/ar.pl:1129`,
  `bin/mozilla/gl.pl:471`), und bei Bilanzen setzt Upstream den Zeitraum selbst auf
  das laufende Jahr (`bin/mozilla/rp.pl:151-152`). Wo die Liste **mit** Daten kommt,
  entscheidet dieses Verhalten, nicht die Kachel.
- **Warum so gebaut:** die Leiste folgt bewusst den Menü-Knoten (Rechte, Routen,
  Beschriftungen aus einer Quelle — `SL/Layout/Finance5/Quickbar.pm`). Voreingestellte
  Listen würden URLs bedeuten, die das Menü nicht kennt, und Rechte, die es nicht
  prüft.
- **Wenn man doch direkt auf Listen will:** eigene Knoten mit vollen Parametern wie
  bei `finance5_sales_orders` (Abschnitt 3 in `menus/user/70-finance5.yaml` ist dafür
  die Vorlage), plus Anpassung der Duplikat-Whitelist in `t/menu/finance5_menu.t`.
  Das vergrößert die Zahl der Menüeingriffe dieses Zweigs deutlich.

### A21 — Auf echten Mobilgeräten greift Upstreams Mobile-Layout, nicht diese Oberfläche

- **Herkunft:** Task 2b (für Task 7 notiert), nachgeprüft in
  `SL/Request.pm:42-46` und `SL/Dispatcher/AuthHandler/User.pm:46-48`.
- **Befund:** Erkennt der Request einen Mobile-User-Agent (`/Mobi/` in
  `SL/Request.pm:42-46`), wählt `SL/Dispatcher/AuthHandler/User.pm:46-48` das Layout
  `mobile` — das ist `SL::Layout::Material` (`SL/Layout/Dispatcher.pm:25`) —, und
  `menustyle`, also auch `finance5`, wird **gar nicht gelesen**. Der Benutzerwert
  „Erzwungener Layout-Stil" (`am.pl?action=config`, Feld `layout_style`) kann mit
  `desktop` bzw. `mobile` beide Fälle erzwingen; die Maske bietet außer „automatisch"
  nur `desktop` an. Kein Task dieses Plans hat an dieser Schiene etwas geändert.
- **Folge für die Abnahme:** Zeile 8 ist ein Test des **schmalen Fensters**
  (Desktop-Browser oder Emulation ohne Mobile-Agent). Wer die Finance5-Oberfläche auf
  dem Telefon will, stellt „Erzwungener Layout-Stil" auf `desktop` — dann gilt das
  schmale Desktop-Bild.
- **Offene Entscheidung:** Soll `finance5` auch als Mobilvariante angeboten werden
  (dann eigener Task: `SL/Layout/Dispatcher.pm` für `style => 'mobile'` anzapfen oder
  `is_mobile` für diesen Stil aushebeln), oder bleibt 4.1.1s Mobile-Layout
  (`SL::Layout::Material`) der Telefon-Auftritt?

### A22 — Die Theme-Nadeln färben nur ihre eigenen Variablen; ein Alt-Farbwechsel ohne CSS-Bau bleibt grün

- **Herkunft:** Task 1, Nachzug nach dem Review (`t/css/finance5_theme.t`).
- **Befund:** Der Test hält die Farben als **hart kodierten String** in der
  committeten `style.css` fest (`built_contains('.finance5-skin{background-color:
  #eef1f6}')`, Zeile 51) — aufgelöste Werte statt Markerwörter, das war der
  Review-Nachzug. Damit liest er **stets die committete Datei, nie einen frischen
  Build**: wer eine bestehende Upstream-Variable umfärbt — `@brand-color`, erreichbar
  durch einen Overschreib-Eintrag in `custom_less_variables.less` ab Zeile 24
  („MY OVERRIDE VARIABLES"; heute steht dort kein solcher) —, ohne `style.css`
  nachzubauen, lässt die Suite grün; dieselbe Lücke gilt für den Fall „LESS
  angehängt und neu gebaut, aber keine neue Nadel aufgenommen", den der
  Testkommentar (Zeilen 36-40) selbst als „bleibt hier unbemerkt; das leistet kein
  Test" benennt.
- **Maß, das die Lücke heute deckt:** Abschnitt 4.3 (Build gegen committete
  `style.css` `cmp`-testen) — ein Gate, kein Test. Folgetasks haben das wiederholt
  angewandt (Task 5: „Build nach jeder LESS-Änderung, sonst sind die Nadeln der
  Responsive-Suite auf *aufgelöste Werte* blind für vergessene Bauten").
- **Wenn man doch schließen will:** ein Test, der `lessc` aufruft und mit
  `style.css` vergleicht, wäre möglich (Node verfügbar), bremst aber die Suite und
  dupliziert 4.3; eine Nadel auf `@brand-color` allein hälfe nichts, weil die
  Umfärbung selbst ungetestet bliebe. Bewusst nicht geschehen — dokumentieren statt
  bauen.

### A23 — `t/` compilt `->render`-Vorlagen nicht: Masken wie `admin/edit_user.html` waren durch `t/004template.t` nicht gedeckt

- **Herkunft:** Task 2b, Nebenbefund (`task-2b-report.md`, Abschnitt
  „Nachweis über den grep hinaus"); für diese Abnahme fortgeschrieben durch
  `t/template/design40_menu_render.t` (`94e8c8802`, Task 4).
- **Befund:** `t/Support/Templates.pm:135-149` sammelt nur per `->display`
  referenzierte Vorlagen ein. `admin/edit_user.html` läuft über
  `->render('admin/edit_user', …)` (`SL/Controller/Admin.pm:617`) — die Datei war
  zwar vorhanden, aber `t/004template.t` hat nie über sie gesagt, ob sie syntaktisch
  läuft. Analog die neue `menu/finance5_quickbar`: sie hängt an
  `->render('menu/finance5_quickbar', …)` (`SL/Layout/Finance5/Quickbar.pm:44`), also
  außerhalb des Sammlers. Die Leisten-Vorlage ist zweifach gedeckt, aber nicht so, wie
  diese Zeile anfangs behauptete: `t/template/design40_menu_render.t` sucht alle
  `->render`-Partials der Layout-Klassen und **kompiliert** sie über
  `Template::Provider->fetch` — es wird nichts ausgegeben. Einen echten Renderlauf mit
  Einträgen fährt `t/layout/finance5_dispatcher.t` (Zeilen 69-131, `$layout->pre_content`
  und die Kacheln darin); der leere Fall rendert bewusst gar nichts, denn
  `Quickbar.pm:42` bricht mit `return ''` ab, bevor der Presenter überhaupt erreicht ist
  (`t/layout/finance5_quickbar.t:72` hält fest, dass die Leiste dann gar nichts zeichnet).
  `edit_user.html` bleibt offen: nachgeprüft ist dort nur die Bindung an
  `all_menustyles` im Dateitext (`t/controllers/finance5_menustyle_choice.t:64-67`), ein
  TT-Renderlauf durch die Maske existiert nicht. Ein allgemeiner Strukturtest für alle
  `->render`-Vorlagen wäre die eigentliche Lösung und ist **offen** —
  Upstream-Anfrage oder eigener Nachzug, nicht Teil dieses Plans.
- **Folge für die Abnahme:** Wo diese Liste Compile-Prüfung durch
  `t/004template.t` anführt, gilt sie nur für `->display`-Vorlagen;
  die Leisten-Vorlage ist durch Compile- (`design40_menu_render.t`) und echten
  Renderlauf (`finance5_dispatcher.t`) belegt, die Admin-Maske dagegen **nicht** — dort
  steht nur der Textvergleich auf `all_menustyles`.

### A24 — Der 1110px-Breakpoint trägt bewusst keine einzige Regel

- **Herkunft:** Task 5 (Plan: „Breakpoints übernehmen, die Upstream schon benutzt:
  479/767/1023/1110 — keine neuen"); Begründung gemessen und verworfen
  (`task-5-report.md`).
- **Befund:** Upstreams 1110er-Stufe (`public/css/design40/less/responsive.less:117`)
  ist ein leerer Block. Die Vorgabe „alle vier benutzt" ist hier **bewusst nicht**
  erfüllt, weil nichts bricht: der Menüstreifen braucht 1303px für eine Reihe (eine
  Reihe also erst ab ~1330px, nicht bei 1110px), die Aktionsleiste übersteht erst
  unterhalb ~597px, die Maskengruppen erst unterhalb 767px. Eine Regel auf dieser
  Stufe wäre toter Code; „keine neuen Breakpoints" bleibt erfüllt.
- **Offene Entscheidung:** gilt die Planvorgabe wörtlich (dann: 1110er-Stufe
  füllen, obwohl nichts umschlägt) oder gemessen (dann: Abweichung dokumentieren —
  dieser Punkt). Nachtrag der Abnahme: die 1023er-Stufe liegt in Upstream als
  **Gerätebreite** — `responsive.less:66` bindet `(min-device-width: 768px) and
  (max-device-width: 1023px)` —, in der Finance5-Schicht als **Viewportbreite**
  (`finance5/responsive.less:106`, `max-width: 1023px`) — dieselbe Zahl, zwei
  verschiedene Messgrößen,
  aus dem Plan so übernommen und in Punkt A2 dieser Liste als 1023er-Stufe mit
  fünf Spuren gemessen beschrieben. Verwechselt werden können sie nur, wer die
  LESS-Dateien nebeneinander liest; im gebauten `style.css` stehen beide Ketten.
- **Wenn es jemanden stört:** Nadel in `t/css/finance5_responsive.t` wäre schnell
  möglich (Prüfung zählt `@media`-Stufen), ändert aber nichts am Bild.

## 6. Ergebnis bei Erstellung der Liste (2026-12-09)

Mechanisch geprüft. **Belegort:** die rohen Protokolle aller Läufe — vollständige
TAP-Ausgaben, Shell-Logs der Gates, Umgebungsstand — liegen nur auf dieser Maschine
unter `.superpowers/sdd/` (`task-7-report.md`, `gates/`) und sind **in keinem Clone**:
`.superpowers/sdd/.gitignore` (`*`) schließt sie aus, bewusst, weil sie Pfade,
Benutzernamen und Mandantenkennungen enthalten können. Die Tabelle hier ist die
Abschrift der entscheidenden Zeilen; wer sie nachprüfen will, braucht den Befehl und
läuft ihn selbst (Abschnitte 4.1 bis 4.3). Die drei Zeilen, auf die sich alles
Weitere stützt, wörtlich aus dem Protokoll:

```
$ PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl          (Volllauf)
Files=126, Tests=44847, 374 wallclock secs → Result: PASS
$ git grep -I -E -e "Think5" -e "DE[0-9]{9,}" HEAD -- templates users   (4.2, Zeile 1)
→ 13 Treffer, alle templates/print/*/firma/, kein Think5-Treffer
$ git diff --name-only upstream/master HEAD | grep -v "<Erlaubnisliste 4.2>"  (4.2, Zeile 3)
→ leer (bei 202 geänderten Dateien gegen upstream/master)
```

| Lauf | Ergebnis |
|---|---|
| fokussierte Suiten (css/layout/menu/Jahresliste) | `Files=7, Tests=144`, `Result: PASS` |
| ergänzend: Leisten-Vorlage + Menüstil-Wahl | `Files=2, Tests=16`, `Result: PASS` |
| `t/db_helper/price_tax_calculator.t t/db_helper/zugferd_data.t` | `Files=2, Tests=77`, `Result: PASS` |
| `t/000setup_database.t` | `Files=1, Tests=1`, `Result: PASS` |
| `t/001compile.t t/004template.t` | `Files=2, Tests=1255`, `Result: PASS` |
| Volllauf `perl t/test.pl` | `Files=126, Tests=44847`, 374 s, `Result: PASS` (`t/wh/inventory.t` heute ok) |
| Secret-Grundlinie | 13 Treffer, alle `templates/print/*/firma/`, 0× `Think5` |
| `templates/think5` in der Historie | 0 Objekte |
| Upstream-Erlaubnisliste | leer (202 geänderte Dateien gegen `upstream/master`, alle erlaubt) |
| LESS-Bau gegen committete `style.css` | bytegleich, 155870 Bytes |
| Drift-Prüfung `Standard` ↔ `marei` | keine Drift |
| Nachzug Struktur/Politik **nach** dem Abnahme-Commit (`t/002goodperl.t t/005no_tabs.t t/006spellcheck.t t/007broken_links.t t/011pod.t t/structure/*.t`) | `Files=13, Tests=13946`, `Result: PASS` — der einzige Beleg, dass dieses Dokument und die `AGENTS.md`-Änderung die Rebootests nicht brechen (kein Test scannt Markdown; die Suiten prüfen Perl/Templates/POD/Links) |

Nicht mechanisch prüfbar und damit **dem Operator vorbehalten**: die Zeilen 1-8 in
einem echten Browser (Farben, Klappzustand, Tastaturfokus, Menüüberzug), Zeile 9
(gerendeter Beleg) und Zeile 10 (Export eines echten 0%-Belegs). Ein Headless-Render
belegt die Baukette und die aufgelösten CSS-Werte, nicht das Erscheinungsbild für
einen Benutzer mit Rechten und Mandantendaten — und erst recht nicht nach einem
überholten FCGI-Cache (A17).

## 7. Was außerhalb dieser Abnahme liegt

- `a6d99dcd4` „Dinance5"-Bilanz-PDF und automatische Eröffnung-/Schlussbilanz —
  keine Oberflächenarbeit, eigener Plan nötig (siehe A18).
- `5942c8e78` Prototyping (Perl-UDS-Server + Node-Client) und `6f4e74ba4`
  Startskripte — nicht Produktkern; Lizenz und Wartung vor einer Übernahme klären.
- `99244c595` escaptes HTML-Markup in Langtexten (`SL/Template/{LaTeX,OpenDocument,Simple}.pm`)
  — steht auf der Erlaubnisliste, ist aber Vorarbeit und kein GUI-Bestandteil;
  gehört in den Upstream-PR-Kandidaten.
- Die `is_mobile`-Schiene (Upstreams Layout `mobile` umgeht `menustyle`) — bewusst
  unberührt, als Abnahmepunkt A21 festgehalten, siehe Zeile 8.
- Upstream-PR-Kandidaten, die dieser Zweig angesammelt hat: `lang`-Attribut an
  `<html>` (A4, betrifft `SL/Form.pm:475`, in diesem Zweig **nicht** geändert),
  `SL/Layout/Top.pm:20` ohne Guard auf `HTTP_USER_AGENT`,
  `SL/DB/Helper/PriceTaxCalculator.pm` (BG-23), `SL/Helper/UNECERecommendation20.pm`
  (Einheiten kWh/kWp/`x`) und die zwei Zeilen Layout-Registrierung in
  `SL/Layout/Dispatcher.pm`.
