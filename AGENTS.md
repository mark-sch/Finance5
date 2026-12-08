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
  erreichbar ist. Maßstab ist der Inhalt: `git diff upstream/master master` (136 Dateien,
  davon drei außerhalb von `templates/`: `README.md`,
  `SL/DB/Helper/PriceTaxCalculator.pm`, `SL/Helper/UNECERecommendation20.pm`).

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
* Druckvorlagensätze `RB` (angepasst), `Standard`, `French`, `Service`, `f-tex`.
* `README.md` von der alten Version, Beitragszeitraum auf 2026 fortgeschrieben.
* `f5-images/` — Skin-Bilder, damit die in der README eingebundenen Grafiken wieder
  auflösen. Bewusst nicht übernommen: `Thumbs.db` (Windows-Vorschaucache). Doppelte
  Datei: `lx-office-erp.png` ist bytegleich mit `finance5.png` und nur wegen der
  Referenzen im alten Zweig mit drin.

Offen — die 12 Commits des Legacy-Zweigs, grob nach Aufwand:

| Commit | Datum | Was es tut | Portierung |
|---|---|---|---|
| `e745f1c82` | 2016-02-12 | Jahres-Vorauswahl in Rechnungs- und Hauptbuch-Übersichten | neu bauen: Filter in `SL/Controller/{Invoice,GL}.pm` + Presenter, alte Stellen existieren nicht mehr |
| `a6d99dcd4` | 2016-12-31 | „Dinance5"-Bilanz-PDF und automatische Eröffnung/Schlussbilanz | prüfen, ob upstream-Berichte das schon decken; sonst eigenständiger Controller |
| `12868dc3f` | 2018-04-11 | Menüpunkt Bilanz + Verlinkung Online-Service | Teil der GUI-Portierung (`menus/user/`) |
| `d12d8981c` | 2020-10-09 | Angebote ins Quick-Menü | Teil der GUI-Portierung |
| `30b14b0eb` | 2023-01-15 | 0% USt. und Menüpunkt Aufträge | Fachlich erledigt (siehe oben); der `OE.pm`-Zweizeiler `>= 0` ist **nicht** übernommen — er umgeht die `taxrate == 0`-Fallunterscheidung und riskiert „Illegal division by zero" im Auftragsdruck. Menüpunkt gehört zur GUI-Portierung |
| `5942c8e78` | 2026-03-11 | Prototyping: Perl-UDS-Server + Node-Client (4329 Zeilen) | eigenes Experiment, nicht Produktkern — vor einer Übernahme Lizenz und Wartung klären |
| `6f4e74ba4` | 2026-03-11 | Startskripte für zwei Umgebungsserver | Umgebungsbezogen, gehört nicht in ein öffentliches Repo |
| `d5985c99a`, `cf416f59e`, `5d28b3d98`, `1ce85eb0c`, `661da1f95` | 2018–2020 | Versionsnummern, README, eine Bilddatei | erledigt oder gegenstandslos |

Die GUI ist der große Brocken: `menus/erp.ini`,
`templates/webpages/menu/header.html`, `login_screen/user_login.html`,
`login/company_logo.html` und `admin/adminlogin.html` aus 2013 existieren in 4.1.1 nicht
mehr (heute `menus/user/` und `templates/design40_webpages/`). Direkt übernehmbar sind
neue Dateien: `SL/Layout/Finance5.pm`, `css/finance5/` und `css/image/` — `f5-images/`
ist bereits übernommen. Die Registrierung selbst sind zwei Zeilen in
`SL/Layout/Dispatcher.pm`.

## Datenpolitik — vor jedem Push prüfen

* `templates/think5/` (echter Mandant: Anschrift, Telefon, E-Mail, Bank-Grafiken) ist über
  `templates/.gitignore` ausgeschlossen (`think5`, `deltamind`, `demo*`) und darf nicht
  committet oder gepusht werden. Ebenso im alten Zweig — Regel nicht erfinden, beibehalten.
* `AGENTS.local.md` ist über `.git/info/exclude` ausgeschlossen: Rechner, Adressen,
  Datenbanknamen, Zugangswege. Nie committen, nie in Tickets/Patches/Antworten zitieren.
* Noch enthalten und zu bereinigen, bevor ein anderes Repo oder ein Upstream-PR daraus wird:
  `templates/print/RB/firma/{ident.tex,euro_account.tex,briefkopf.png}` — ersetzen die
  Upstream-Demo („kivitendo GmbH") durch eine namentlich genannte dritte Firma samt
  USt-IdNr. und IBAN. Inhaltlich identisch mit dem öffentlichen Legacy-Repo, also keine
  neue Preisgabe, aber unnötig. Upstream-Stand wiederherstellen, wenn der RB-Satz nicht
  für echte Belege gebraucht wird.

Prüflauf vor einem Push:

```bash
git grep -I -e "Think5" -e "DE[0-9]\{2\} [0-9]\{18,20\}" master -- templates users
git rev-list --objects --all | grep -c templates/think5      # muss 0 sein
```

## Verifikation

Die Testsuite läuft vollständig. Gemessen am 2026-12-08 auf diesem Rechner:
`perl t/test.pl` → `Result: PASS`, `Files=118, Tests=44659`, rund 6,5 Minuten
(`t/000setup_database.t` läuft vorher und zählt in `Files` nicht mit). Es gibt **keine
vorbestehenden Fehlschläge**, gegen die ein Task verstoßen könnte, und nichts wird
übersprungen.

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

`PERL5LIB` muss bei **jedem** Lauf gesetzt sein, auch bei einzelnen Dateien:

```bash
cd /home/mark/git/kivitendo-erp
export PERL5LIB="$HOME/perl5/lib/perl5"
```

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

Die Suite benutzt diese Datenbank zugleich als Auth-Datenbank (`SL/Auth.pm:142`), rührt
`think5` und `f5-auth` also nicht an. `t/000setup_database.t` wirft sie bei jedem Aufruf
weg und legt sie neu an — während eines laufenden Testpasses keine zweite DB-Suite starten.
Da `superuser_user` gleich `user` ist, wird kein zweiter Verbindungshandle geöffnet.

Befehle und am selben Tag gemessene Ergebnisse:

```bash
perl t/test.pl t/000setup_database.t             # Result: PASS (1 Test,      ~6 s)
perl t/test.pl t/001compile.t                    # Result: PASS (1086 Tests,  ~80 s)
perl t/test.pl t/003safesys.t                    # Result: PASS (1086 Tests,  ~80 s)
perl t/test.pl t/db_helper/price_tax_calculator.t  # Result: PASS (62 Tests,    ~2 s)
perl t/test.pl t/db_helper/zugferd_data.t        # Result: PASS (15 Tests,     ~2 s)
perl t/test.pl -f                                # Result: PASS (Files=116, Tests=39154, ~3 min)
```

`-f` lässt `t/001compile.t` und `t/003safesys.t` weg (`t/test.pl:21-24`) — die beiden sind
oben einzeln aufgeführt. **Verzeichnisse als Argument funktionieren nicht**:
`perl t/test.pl t/menu` bricht mit Exit 21, weil TAP::Harness das Verzeichnis als Testdatei
ausführen will. Stattdessen globben, `perl t/test.pl t/menu/*.t`; das betrifft auch die
Befehle in Task 7 des Plans.

Einzelne Suiten mehrfach hintereinander zu laufen ist nicht ungefahrlich. `perl t/test.pl
<datei>` lässt `t/000setup_database.t` weg (`t/test.pl:38-42`), die Datenbank bleibt also
stehen. `t/secrets.t` bricht im zweiten Lauf mit `doppelter Schlüsselwert verletzt
Unique-Constraint »secrets_tag_key«`, weil die Zeile `raffle winner` noch vorhanden ist —
vorher noch einmal `perl t/test.pl t/000setup_database.t` laufen lassen, dann ist sie grün.
Einzelne Läufe sind also nur aussagekräftig, wenn die Setup-Datei dabei war oder vorher
lief; sonst meldet die Suite Fehlschläge, die gar keine sind.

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
