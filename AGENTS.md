# Finance5 — Agenten-Leitfaden (Zweig auf Kivitendo 4.1.1)

Finance5 ist die Weiterentwicklung des offenen ERP-Systems SQL-Ledger/kivitendo unter
dem Produktnamen Finance5. Dieser Zweig basiert auf **Kivitendo 4.1.1-unstable** und hat
mit dem alten Finance5-Zweig (Stand 2018.4.80) nur die Geschichte gemeinsam, nicht den Baum.

Lizenz: **GNU GPL v2 oder neuer** (`doc/COPYING`, Header in `SL/*.pm`:
„either version 2 of the License, or (at your option) any later version").
Der Text in `LICENSE` ist unveränderter GPL-v2-Text. Beiträge Dritter bleiben unter deren
Angaben (`doc/copyright`, `doc/js/License.jstree.txt`, `doc/modules/LICENSE.*`).

## Verzeichnis und Remotes

Gearbeitet wird in diesem Verzeichnis auf der Entwicklungsmaschine — es ist zugleich der
Apache/FCGI-Auslieferungspfad.

| Remote | Ziel | usage |
|---|---|---|
| `upstream` | `kivitendo/kivitendo-erp` | nur lesen |
| `origin` | `mark-sch/Finance5` | Produktzweig; `master` dort ist seit 2026-12-08 diese Linie |

| Zweig | Inhalt |
|---|---|
| `master` | Arbeitszweig, hat bewusst **keinen** Tracking-Ref |
| `upstream/master` | Referenz auf Kivitendo-Entwicklung, kein lokaler Ast |
| `f5/legacy-2018.4.80` | alter Finance5-Stand inkl. der 12 Port-Kandidaten |
| `f5/graft` | Verbindungsglied zwischen beiden Linien |

## Wie die Linien verbunden wurden

Der Finance5-Zweig von 2013 wurde als Snapshot ohne Upstream-Commits angelegt. Nachträglich
verbindet ein `git merge -s ours` die Linien, ohne Bäume zu mischen:

* `dfdfff082` (`f5/graft`) — Eltern: `1fc1de73` (Finance5) und `1ad3632f` (Upstream).
  Beide Patches haben dieselbe Patch-ID, das ist die Begründung für die Gleichsetzung.
* `8acde949d` auf `master` — hängt denselben Graft an `cb0d392d0`.

Deshalb:

```
git merge-base master upstream/master   → cb0d392d0
git merge-base master f5/legacy-...     → 1fc1de73
```

Regeln daraus:

* Upstream-Update: `git checkout master && git merge upstream/master`.
* **`master` niemals in einen `upstream/*`-Zweig mergen oder darauf rebasieren.**
  Über den Graft sind die 2013er-Bäume Ahn von `master`; ein Rückwärtsmerge würde sie
  wieder in die Höhe holen.
* `git log upstream/master..master` zeigt ~46 Commits, weil die ganze Legacy-Historie
  erreichbar ist. Maßstab ist der Inhalt: `git diff upstream/master master`. Für `master`
  wird die Dateizahl hier nicht mitgeführt — sie hängt an jedem Upstream-Merge und war
  schon überholt, bevor sie je nachgemessen wurde. Nach Dateien aufgeschlüsselt steht der
  Stand unten bei „Stand der Portierung", die Zahl selbst im folgenden Satz für den Zweig,
  der gepusht wird.
  Auf `master` sind es nach dem Upstream-Merge `d913d721e` und
  der Abnahme-Doku 202 Dateien, 60 davon außerhalb von `templates/`. Erlaubnisliste und Begründung
  jeder berührten Upstream-Datei: `doc/finance5-abnahme.md`, Abschnitt 4.2 — der
  Abgleich muss leer ausgehen.

## Arbeitsablauf im Alltag

```bash
git fetch upstream --prune --tags
git checkout master && git merge upstream/master      # selten, dann kleiner Konfliktanteil
git checkout -b f5/<thema> master                     # Arbeit immer auf eigenem Zweig
git checkout master && git merge --no-ff f5/<thema>
git cherry master f5/legacy-2018.4.80                 # noch offene Portierungen
git cherry-pick -x <sha>                              # jetzt mit echtem Drei-Wege-Kontext
```

Änderungen an Upstream-Dateien sind der einzige Konfliktherd. Was upstream-tauglich ist
(Bugfix, Einheitentabelle, konfigurierbarer Produktname), als PR nach `kivitendo` —
ein lokaler Zweig, den man jahrelang pflegen muss, ist teurer als ein Review.

## Belegvorlagen aus häufigen Buchungen

`scripts/belegvorlagen/` erzeugt aus den häufigsten Dialogbuchungen eines Mandanten
Belegvorlagen (`record_templates`, Typ `gl_transaction`) und schreibt sie als prüfbaren
SQL-Patch nach `scripts/belegvorlagen/out/`. Kivitendo kennt Belegvorlagen nur als Dialog
**in** der Buchungsmaske (»mehr« → »Belegvorlagen«); ein Menüpunkt gibt es nicht, und
neue Vorlagen entstehen dort einzeln von Hand. Das Werkzeug liest die häufigsten
Buchungstexte, erzeugt daraus Vorlagen und spielt sie nach einem Trockenlauf ein:

```bash
scripts/belegvorlagen/belegvorlagen.sh clients            # Mandanten und Buchungszahlen
scripts/belegvorlagen/belegvorlagen.sh extract --limit 30  # Patch nach out/
scripts/belegvorlagen/belegvorlagen.sh test               # Transaktion mit ROLLBACK
scripts/belegvorlagen/belegvorlagen.sh apply              # COMMIT nach Rückfrage
scripts/belegvorlagen/belegvorlagen.sh verify             # angelegte Vorlagen listen
```

Die erzeugende Abfrage liegt in
`scripts/belegvorlagen/sql/extract_top_gl_record_templates.sql` — Gruppe, Filter, Texte
und die Dublettenregel `--nod` (je Kontenpaar höchstens eine Vorlage) sind dort änderbar.
Details, Grenzen und die Handarbeit am Patch stehen in
`scripts/belegvorlagen/README.md`. Beide INSERTs sind idempotent
(`WHERE NOT EXISTS`), ein wiederholtes `apply` ist deshalb unkritisch.

Die erzeugten Patchdateien enthalten echte Buchungsdaten eines Mandanten (Konten,
Beträge, Buchungstexte). Sie liegen in `out/`, das über `out/.gitignore` ausgeschlossen
ist, und dürfen nicht committet oder gepusht werden.

## Stand der Portierung

Der ausführliche Umsetzungsplan mit einzeln abarbeitbaren Tasks liegt in
`docs/superpowers/plans/2026-12-08-finance5-gui-port.md`.

Übernommen:

* `SL/Helper/UNECERecommendation20.pm` — kWh, kWp und `x` als Einheiten; ohne sie schlägt
  die Factur-X-Validierung für PV-Belege fehl.
* `SL/DB/Helper/PriceTaxCalculator.pm` — `taxes_by_tax_id` auch ohne Steuerkonto.
  Grund: Upstream-Commit `fa08c2613` hat die ZUGFeRD-Aufschlüsselung BG-23 auf diesen Hash
  umgestellt; 0%-Sätze ohne Konto (Nullsteuersatz §12 Abs. 3 UStG) erzeugten dadurch kein
  BG-23 und verletzen BR-Z-01. Gehört als Fix/Issue nach upstream.
* Druckvorlagensätze `RB` (angepasst), `Standard`, `French`, `Service`, `f-tex`. In
  `Standard` liegen sechs Dateien ausschließlich als Spender für neu angelegte
  Mandantenvorlagen und sind mit `marei/` identisch zu halten — nicht umgestalten, siehe
  „Verifikation".
* `README.md` von der alten Version, Beitragszeitraum auf 2026 fortgeschrieben.
* `f5-images/` — Skin-Bilder, damit die in der README eingebundenen Grafiken wieder
  auflösen. Bewusst nicht übernommen: `Thumbs.db` (Windows-Vorschaucache). Doppelte
  Datei: `lx-office-erp.png` ist bytegleich mit `finance5.png` und nur wegen der
  Referenzen im alten Zweig mit drin.
* **Die Oberfläche** (Tasks 1 bis 6 des Plans, am 2026-12-09 als `ffcb595b1` in `master`): Theme über die
  LESS-Hooks in `public/css/design40/less/finance5/`, Layoutklasse
  `SL/Layout/Finance5.pm` mit dem Wrapper `finance5-skin`, `menustyle = finance5`
  in beiden Masken wählbar, Menü auf die elf 2013er Top-Level überlagert
  (`menus/user/70-finance5.yaml`), Schnellzugriffsleiste aus neun Menü-Knoten,
  responsive Schicht (`finance5/responsive.less`, `public/js/kivi.Finance5Nav.js`)
  und Jahresvorauswahl in Rechnungs- und Hauptbuchliste (`SL/Helper/Finance5.pm`).
  Abnahme gegen 2013, bekannte Abweichungen und offene Entscheidungen stehen in
  **`doc/finance5-abnahme.md`** — die Commits dazu in der Tabelle unten.

Legacy-Commits und ihr Portierungsstand, grob nach Aufwand (`git cherry
master f5/legacy-2018.4.80` listet von den zwölf nur noch die offenen):

| Commit | Datum | Was es tut | Portierung |
|---|---|---|---|
| `e745f1c82` | 2016-02-12 | Jahres-Vorauswahl in Rechnungs- und Hauptbuch-Übersichten | **übernommen** (Task 6: `f7e2cac65`, `fa4483939`). Nicht als Dropdown, sondern als Voreinstellung in den Listen: Helfer `SL/Helper/Finance5.pm`, aufgerufen in `bin/mozilla/ar.pl:1129` und `bin/mozilla/gl.pl:471` — die im Plan geratenen `SL/Controller/{Invoice,GL}.pm` haben an dieser Stelle keine Parameter. Suchmasken-Felder bleiben leer, „alle" hat keinen Schalter, `ap.pl` ist unvoreingestellt: Punkte A5-A7 der Abnahme |
| `a6d99dcd4` | 2016-12-31 | „Dinance5"-Bilanz-PDF und automatische Eröffnung/Schlussbilanz | prüfen, ob upstream-Berichte das schon decken; sonst eigenständiger Controller. **Nicht portiert**, und die Bilanzen-Kachel zeigt deshalb Upstreams Bilanz statt der SuSa mit den Exportknöpfen (Punkt A18) |
| `12868dc3f` | 2018-04-11 | Menüpunkt Bilanz + Verlinkung Online-Service | **teilweise portiert** (Task 4: `94e8c8802`, `bb269912a`): die Kachel „Bilanzen" und ihr Menüpunkt sind da, aber als `reports_balance_sheet` und nicht wie 2013 als SuSa-Sprung (`rp.pl?nextsub=generate_trial_balance…`). Die Verlinkung auf den Online-Service in `templates/webpages/rp/html_report_susa.html` gehört zu `a6d99dcd4` und ist offen |
| `d12d8981c` | 2020-10-09 | Angebote ins Quick-Menü | **übernommen** (Task 4: `94e8c8802`, `bb269912a`) als Kachel auf den Menü-Knoten `ar_reports_quotations` |
| `30b14b0eb` | 2023-01-15 | 0% USt. und Menüpunkt Aufträge | Fachlich erledigt (siehe oben); der `OE.pm`-Zweizeiler `>= 0` ist **nicht** übernommen — er umgeht die `taxrate == 0`-Fallunterscheidung und riskiert „Illegal division by zero" im Auftragsdruck. Menüpunkt **übernommen** (Task 4): eigener Knoten `finance5_sales_orders` in `menus/user/70-finance5.yaml`, weil Upstream den gleich adressierten Punkt zu „Auftragsbestätigungen" umbenannt hat (Punkt A16) |
| `5942c8e78` | 2026-03-11 | Prototyping: Perl-UDS-Server + Node-Client (4329 Zeilen) | eigenes Experiment, nicht Produktkern — vor einer Übernahme Lizenz und Wartung klären |
| `6f4e74ba4` | 2026-03-11 | Startskripte für zwei Umgebungsserver | Umgebungsbezogen, gehört nicht in ein öffentliches Repo |
| `d5985c99a`, `cf416f59e`, `5d28b3d98`, `1ce85eb0c`, `661da1f95` | 2018–2020 | Versionsnummern, README, eine Bilddatei | erledigt oder gegenstandslos |

Die GUI war der große Brocken und ist durchgearbeitet (Plan: Tasks 0 bis
6, Abnahme: Task 7, zusammengeführt in `master` als `ffcb595b1`). Die 2013er Dateien `menus/erp.ini`,
`templates/webpages/menu/header.html`, `login_screen/user_login.html`,
`login/company_logo.html` und `admin/adminlogin.html` existieren in 4.1.1 nicht mehr
(heute `menus/user/` und `templates/design40_webpages/`) und wurden nachgebaut, nicht
kopiert; `css/finance5/` und `css/image/` aus 2013 sind **nicht** übernommen — das
Theme liegt jetzt über die LESS-Hooks in `public/css/design40/less/finance5/`.

Stand der Tasks (gemessen 2026-12-09, jeder Task nach einer Review-Runde abgeschlossen):

| Task | Was er liefert | Commits |
|---|---|---|
| 0 | Testbasis: Test-DB zum Laufen gebracht, Suiten dokumentiert | `8cc7d44ba`, `f893cbe2a`, `ef9916e6a` |
| 1 | Theme über `custom.less`/`custom_less_variables.less` (`@f5-*`), Wrapper-Klasse `finance5-skin`, gebauter Stand in `public/css/design40/style.css` | `f30621bd1`, `7bbf01439` |
| 2 | `SL/Layout/Finance5.pm` (erbt `SL::Layout::V3`), Registrierung in `SL/Layout/Dispatcher.pm`, Haut-Wrapper über `pre_content`/`post_content` | `adade538f`, `64613d50f` |
| 2b | `menustyle = finance5` in beiden Masken wählbar (`SL/Controller/Admin.pm`, `am/config.html`, `admin/edit_user.html`), Locale de+en | `ebed9ac72`, `d3840c4ea`, `b39250816` |
| 3 | Menüüberlagerung auf die elf 2013er Top-Level, `webshop` über `access:` | `6d98db7f9`, `d5aa44579` |
| 4 | Schnellzugriffsleiste aus neun Menü-Knoten (`SL/Layout/Finance5/Quickbar.pm`, `menu/finance5_quickbar.html`, `public/js/kivi.Finance5Quickbar.js`) | `94e8c8802`, `bb269912a` |
| 5 | Responsive Schicht (`finance5/responsive.less`, `public/js/kivi.Finance5Nav.js`): Menüüberzug, einspaltige Masken, Aktionsleiste ohne Beschnitt | `ea8b49f02`, `7596cc1f3`, `0cb4f88b8` |
| 6 | Jahresvorauswahl in Rechnungs- und Hauptbuchliste (`SL/Helper/Finance5.pm`, `bin/mozilla/{ar,gl}.pl`) | `f7e2cac65`, `fa4483939` |
| 7 | Abnahme: `doc/finance5-abnahme.md` | dieser Commit |

Upstream ist mit `d913d721e` auf die Spitze `133784fd5` zusammengeführt. Offen aus der
Abnahme: siebzehn Punkte des Plan-Führers plus sieben eigene Befunde (A18-A24), alle in
`doc/finance5-abnahme.md`, Abschnitt 5.

## Datenpolitik — vor jedem Push prüfen

* `templates/think5/` (echter Mandant: Anschrift, Telefon, E-Mail, Bank-Grafiken) ist über
  `templates/.gitignore` ausgeschlossen (`think5`, `deltamind`, `demo*`) und darf nicht
  committet oder gepusht werden. Ebenso im alten Zweig — Regel nicht erfinden, beibehalten.
* `AGENTS.local.md` ist über `.git/info/exclude` ausgeschlossen: Rechner, Adressen,
  Datenbanknamen, Zugangswege. Nie committen, nie in Tickets/Patches/Antworten zitieren.
* `scripts/belegvorlagen/out/` (erzeugte SQL-Patches mit echten Buchungsdaten eines
  Mandanten: Konten, Beträge, Buchungstexte) ist über `out/.gitignore` ausgeschlossen und
  darf nicht committet oder gepusht werden.
* Noch enthalten und zu bereinigen, bevor ein anderes Repo oder ein Upstream-PR daraus wird:
  `templates/print/RB/firma/{ident.tex,euro_account.tex,briefkopf.png}` — ersetzen die
  Upstream-Demo („kivitendo GmbH") durch eine namentlich genannte dritte Firma samt
  USt-IdNr. und IBAN. Inhaltlich identisch mit dem öffentlichen Legacy-Repo, also keine
  neue Preisgabe, aber unnötig. Upstream-Stand wiederherstellen, wenn der RB-Satz nicht
  für echte Belege gebraucht wird.

Prüflauf vor einem Push:

```bash
git grep -I -E -e "Think5" -e "DE[0-9]{9,}" HEAD -- templates users
git rev-list --objects --all | grep -c templates/think5      # muss 0 sein
git rev-list --objects --all | grep -c 'belegvorlagen/out/record_templates'   # muss 0 sein
```

Der dritte Befehl zählt nur die erzeugten Patchdateien des Belegvorlagen-Werkzeugs:
`out/.gitignore` selbst ist versioniert und erscheint in `git rev-list --objects`,
deshalb der Filter auf `record_templates` — ohne ihn wäre das Ergebnis nie 0.

Das Muster darf **kein Leerzeichen** nach der Länderkennung verlangen: die getrackten IBANen
stehen ohne Leerzeichen (voll ausgeschrieben in den Vorlagen, hier als `DE87…`), das frühere Muster
`DE[0-9]\{2\} [0-9]\{18,20\}` lief deshalb wirkungslos ins Leere. Ebenso nötig ist `-E`:
ohne es liest `git grep` (2.56.1 auf diesem Rechner) `{9,}` wörtlich, und der Lauf wäre
schon wieder leer.

Der erste Befehl ist **nicht leer**, und das ist der Sollzustand — nicht löschen, nur
zur Kenntnis nehmen. Er liefert 13 Treffer, alle in `templates/print/*/firma/`. Elf dieser
Zeilen stehen inhaltlich genauso in `upstream/master` (dessen eigene Demo-Werte `DE50…`,
`DE29…` und `DE87…`), zwei nicht: in `templates/print/RB/firma/euro_account.tex:5` steht
`DE87…` jetzt unter `\bic`, und `templates/print/RB/firma/ident.tex:6` trägt die USt-IdNr.
`DE238…` — der einzige Wert, den `upstream/master` nicht enthält. Beide Dateien sind
absichtlich übernommen und bereits im öffentlichen Legacy-Zweig `f5/legacy-2018.4.80`
enthalten, also keine neue Preisgabe; zu bereinigen sind sie erst vor einem Upstream-PR
(siehe Liste weiter oben). Ein Alarm ist der Lauf erst bei einem Treffer **außerhalb** von
`templates/print/*/firma/`, bei `Think5` selbst (aktuell 0 Treffer) oder in einer Datei, die
es in `upstream/master` nicht gibt.

Der Lauf scannt **nur** `templates` und `users` — `AGENTS.md` selbst also nicht, und die
Datei darf sich nicht auf das Gate verlassen: Kennungen stehen hier gekürzt (`DE87…`,
`DE238…`) und Datenbanknamen nur als Gattung, die echten Namen leben in `AGENTS.local.md`.
Gegenprüfung vor jedem Push: `grep -nE "DE[0-9]{9,}" AGENTS.md` — muss leer sein.

## Verifikation

Menü- und Layout-Änderungen wirken auf dieser Maschine erst nach einem Neustart der
FCGI-Worker: `%SL::Menu::menu_cache` hängt am Prozess. Nach jedem Deploy mit geänderten
`menus/`- oder `SL/Layout/`-Dateien also Worker neu starten, bevor man ein Ergebnis
beurteilt.

Die Testsuite läuft vollständig. Gemessen am 2026-12-16 auf diesem Rechner
(nach dem Upstream-Merge `d913d721e`):
`PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl` → `Result: PASS`,
`Files=126, Tests=44847`, rund 6,3 Minuten (`t/000setup_database.t` läuft vorher und zählt
in `Files` nicht mit). Die Zahlen wachsen mit jeder neuen Testdatei; `Files=122,
Tests=44709` war der Stand am 2026-12-08, `Files=118, Tests=44659` vor den Tests aus
dem GUI-Plan. Die Abnahme der Oberfläche und ihre Gates stehen in
`doc/finance5-abnahme.md`. Es gibt **keine
vorbestehenden Fehlschläge**, gegen die ein Task verstoßen könnte — mit einer
Ausnahme, die am 2026-12-09 auftrat und nicht aus diesem Zweig stammt:
`t/wh/inventory.t` Prüfungen 35 und 53 („Comments for assembly with service
productions are ok") fallen mit `got: undef` gegen einen erwarteten Kommentar.
Reproduziert mit den Zweigdateien auf den Stand davor zurückgesetzt; die Fälle
hängen an datierten Lagerbewegungen und an der Sortierreihenfolge des
Lagerjournals. Bis zur Klärung als bekannt-instabil führen und nicht den Tasks
anlasten; Kandidat für ein Upstream-Issue. Am 2026-12-16 nach dem Upstream-Merge
`d913d721e` trat der Fall nicht mehr auf — die Suite lief grün; ob er damit
erledigt ist, bleibt offen, bis er mit datierten Beständen wieder auftritt.

Zu übersprungenen Tests: Der `Result: PASS`-Sammler allein beweist dafür nichts, denn eine
mit `plan skip_all` erklärte Suite meldet ebenfalls `PASS`. Beobachtet ist hier der
einzelne Fall — `PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/db_helper/*.t`
(11 Dateien, gemessen `Files=11, Tests=779, Result: PASS`) hinterlässt im Output weder
`skipped` noch `skip_all`, keine der Dateien hat sich also übersprungen. Nicht auf diesem
Weg sichtbar ist die eine Überspringstelle im selben Ordner:
`t/db_helper/acts_as_list.t:22-25` erklärt sich `skip_all`, sobald
`SL::DB::RequirementSpec` nicht lädt — dann fehlen Testdatenbank oder ihre Migration, und
das Ergebnis bleibt trotzdem `PASS`. Wer also „grün" meldet, gibt den Befehl mit an, statt
zu behaupten, es werde nichts übersprungen.

Drei Voraussetzungen, alles dokumentierte Entwickler-Abhängigkeiten
(`SL/InstallationCheck.pm:97-108`, `doc/UPGRADE:384-385`, `doc/UPGRADE:604`). Hier ist
kein root verfügbar — `sudo` verlangt ein Passwort, und die Paketierung fehlt (Manjaro:
weder `dnf` noch `apt-get`, kein `sys-cpu`-Paket in den Repos). Also benutzerlokal nach
`$HOME/perl5`:

```bash
cpanm -l "$HOME/perl5" --notest \
  Sys::CPU Thread::Pool::Simple Test::Exception Test::Deep Test::Output HTML::Query \
  URI::Find PPI
```

`cpan -T <Modul>` (der in `doc/UPGRADE` genannte Weg) installiert in die Systemverzeichnisse
und scheitert ohne root; `cpanm -l` ist die wurzellose Entsprechung davon.

`Sys::CPU` und `Thread::Pool::Simple` brauchen `t/001compile.t` und `t/003safesys.t`,
`Test::Exception`/`Test::Deep`/`Test::Output`/`HTML::Query` die Fachsuiten, `PPI` vier
Strukturtests und `URI::Find` `t/007broken_links.t`. Fehlt eines, bricht die betroffene
Suite mit `Can't locate …` oder erklärt sich `skip_all`.

`PERL5LIB` muss bei **jedem** Lauf gesetzt sein, auch bei einzelnen Dateien. Alle Testläufe
in diesem Abschnitt stehen deshalb mit vorgesetztem `PERL5LIB=`, damit sie sich in einer
frischen Shell wörtlich kopieren und ausführen lassen. Ein einmaliger `export` in einem
Block wirkt nicht in die Blöcke danach hinein — wer nur eine Zeile `perl t/test.pl …`
übernimmt, reproduziert genau den Fehler, den dieser Abschnitt beheben will:
`env -u PERL5LIB perl t/test.pl t/001compile.t` bricht mit `Can't locate Sys/CPU.pm` und
`Result: FAIL`.

Alle Befehle dieses Abschnitts laufen aus dem Projektwurzelverzeichnis — dem
Verzeichnis, in dem `config/` und `SL/` liegen.

Für interaktive Arbeit darf der Präfix auch einmalig gesetzt werden, mit
`export PERL5LIB="$HOME/perl5/lib/perl5"` — Agent- und Skriptläufe erben ihn nicht über den
eigenen Aufruf hinaus, darauf verlassen sollte man sich also nicht.

Testdatenbank in `config/kivitendo.conf` (Datei ist git-ignored), Abschnitt
`[testing/database]`; nur `db` war leer:

```ini
host               = localhost
port               = 5432
db                 = kivitendo_test
user               = postgres
password           =
template           = template1
superuser_user     = postgres
superuser_password =
```

Die Suite benutzt diese Datenbank zugleich als Auth-Datenbank (`SL/Auth.pm:142`), rührt die
produktive Mandantendatenbank und die Auth-Datenbank der Produktion also nicht an — ihre
Namen stehen nur in `AGENTS.local.md` und werden hier nicht wiederholt.
`t/000setup_database.t` wirft sie bei jedem Aufruf
weg und legt sie neu an — während eines laufenden Testpasses keine zweite DB-Suite starten.
Da `superuser_user` gleich `user` ist, wird kein zweiter Verbindungshandle geöffnet.

Befehle und am selben Tag gemessene Ergebnisse:

```bash
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/000setup_database.t                 # PASS (1 Test,     ~6 s)
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/001compile.t                        # PASS (1086 Tests, ~80 s)
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/003safesys.t                        # PASS (1086 Tests, ~80 s)
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/db_helper/price_tax_calculator.t    # PASS (62 Tests,   ~2 s)
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/db_helper/zugferd_data.t            # PASS (15 Tests,   ~2 s)
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl -f                                    # PASS (Files=116, Tests=42487, ~3,5 min)
```

Die Zahl ist kein Fixwert: jede neue Testdatei erhöht `Files` und `Tests`. Wer einen
Task abschließt, vergleicht gegen den Stand **vor** dem eigenen Commit, nicht gegen
eine hier festgehaltene Zahl.

Denselben Präfix braucht auch die Einzeldatei ohne Harness, wie die Tasks des Plans sie
verwenden — `-I.` und `-Imodules/override` ersetzen `PERL5LIB` nicht, weil `$HOME/perl5`
außerhalb des Baums liegt:

```bash
PERL5LIB="$HOME/perl5/lib/perl5" perl -I. -Imodules/override t/menu/parse_access_string.t
```

`-f` lässt `t/001compile.t` und `t/003safesys.t` weg (`t/test.pl:21-24`) — die beiden sind
oben einzeln aufgeführt. **Verzeichnisse als Argument funktionieren nicht**:
`PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/menu` bricht mit Exit 21, weil
TAP::Harness das Verzeichnis als Testdatei ausführen will. Stattdessen globben,
`PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/menu/*.t`; das betrifft auch die
Befehle in Task 7 des Plans.

Einzelne Suiten mehrfach hintereinander zu laufen ist nicht ungefahrlich.
`PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl <datei>` lässt `t/000setup_database.t` weg
(`t/test.pl:38-42`), die Datenbank bleibt also stehen. `t/secrets.t` bricht im zweiten Lauf
mit `doppelter Schlüsselwert verletzt Unique-Constraint »secrets_tag_key«`, weil die Zeile
`raffle winner` noch vorhanden ist — vorher noch einmal
`PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/000setup_database.t` laufen lassen, dann
ist sie grün. Einzelne Läufe sind also nur aussagekräftig, wenn die Setup-Datei dabei war
oder vorher lief; sonst meldet die Suite Fehlschläge, die gar keine sind.

Zwei Meldungen im Output sind kein Fehler:

* `Can't opendir(webdav/1): Permission denied` beim DB-Setup
  (`sql/Pg-upgrade2-auth/clients_webdav.pl:93`) — `webdav/1` gehört `http:http`, Modus 750.
* `TODO passed: …` bei `t/db_helper/record_links.t` (Fälle 35, 50) und
  `t/xml_invoice/xml_invoice.t` (36, 62, 76, 98, 116, 142, 160, 174, 200, 214, 240): als
  offen markierte Fälle, die heute schon grün sind. Die Suite gilt trotzdem als `PASS`.

Vor dieser Einrichtung war kein Test ausführbar: `t/001compile.t` brach mit
`Can't locate Sys/CPU.pm` (Exit 2, `No subtests run`), und nach gesetztem `db` brach
`t/000setup_database.t` in `sql/Pg-upgrade2/requirement_specs_print_templates.pl` mit
`File 'templates/print/Standard/images/draft.png' does not exist`. Grund: `6dd0308d2`
ersetzte Upstreams Symlink `templates/print/Standard` → `marei` durch das echte
2013er-Verzeichnis, dem genau die sechs Spenderdateien fehlten, welche die Migration
verlangt — `SL/DBUpgrade2/Base.pm:100` prüft sie, bevor ein Mandantenverzeichnis überhaupt
ausgewertet wird. Nachgetragen in `8cc7d44ba`, bytegleich mit `templates/print/marei/`.
Ohne diesen Nachtrag bricht über `SL/User.pm:521` auch das Anlegen neuer Mandanten.

Regel für genau diese sechs Dateien (`images/draft.png`, `images/hintergrund_seite{1,2}.png`,
`images/schachfiguren.jpg`, `kivitendo.sty`, `requirement_spec.tex`): Sie sind **Spender** —
`SL/DBUpgrade2/Base.pm:108-125` kopiert sie beim Anlegen jedes neuen
Mandantenvorlagenverzeichnisses aus `templates/print/Standard/` in das jeweils konfigurierte
Verzeichnis (Kopie Zeile 122, aufgerufen von
`sql/Pg-upgrade2/requirement_specs_print_templates.pl:14-17`) — und müssen deshalb
inhaltlich mit `templates/print/marei/` synchron bleiben. Es sind keine Gestaltungsvorlagen
des Standard-Satzes und werden nicht umgestaltet: geändert wird in `marei/`, dann dieselbe
Datei nach `Standard/`. Diese Rolle ist im Baum sonst nirgends vermerkt. Drift prüfen:

```bash
for f in images/draft.png images/hintergrund_seite1.png images/hintergrund_seite2.png \
         images/schachfiguren.jpg kivitendo.sty requirement_spec.tex; do
  [ "$(git rev-parse HEAD:templates/print/Standard/$f)" = \
    "$(git rev-parse HEAD:templates/print/marei/$f)" ] || echo "DRIFT: $f"
done
```

ZUGFeRD-Ausgabe eines Belegs erzeugen — ein Bootstrap-Skript außerhalb des Repos genügt.
Es leitet die Wurzel aus seinem eigenen Pfad ab, damit nichts hart verdrahtet ist:

```perl
BEGIN {
  my $r = $ENV{KIVITENDO_ROOT} // do { require Cwd; Cwd::getcwd() };
  unshift @INC, "$r/modules/override";
  push    @INC, $r, "$r/modules/fallback";
}

use SL::LxOfficeConf; SL::LxOfficeConf->read;
use SL::LXDebug; use SL::Auth; use SL::Form; use SL::User; use SL::Locale;
use SL::InstanceConfiguration; use SL::Request; use SL::Layout::None; use CGI ();

our (%myconfig, $form, $auth, $locale, $instance_conf, $lxdebug, $request);
$request       = SL::Request->new(cgi => CGI->new({}), layout => SL::Layout::None->new);
$lxdebug       = LXDebug->new;
$form          = Form->new('');
$auth          = SL::Auth->new;
$instance_conf = SL::InstanceConfiguration->new;

$auth->set_client('<Mandant>') or die 'Mandant nicht gefunden';
%myconfig = $auth->read_user(login => '<benutzer>');
$locale   = Locale->new($myconfig{countrycode}, 'all');
$form->{$_} = $myconfig{$_} for keys %myconfig;

require SL::DB::Invoice;
print SL::DB::Invoice->new(id => $ARGV[0])->load->create_zugferd_data;
```

Aufruf aus dem Auslieferungsverzeichnis heraus (oder `KIVITENDO_ROOT` setzen):
`perl /tmp/<skript>.pl <ar.id> > /tmp/rechnung.xml`

BG-23-Prüfung: genau ein `ram:ApplicableTradeTax` im `ApplicableHeaderTradeSettlement` pro
verwendeter Steuerkategorie; für 0 % `CategoryCode Z` mit `CalculatedAmount 0`.
