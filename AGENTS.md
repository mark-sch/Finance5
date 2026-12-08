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

Testdatenbank ist nicht eingerichtet (`config/kivitendo.conf`, Abschnitt
`[testing/database]`, `db` ist leer), und `perl t/test.pl t/001compile.t` abbricht an
fehlendem `Sys::CPU` (dokumentierte Entwickler-Abhängigkeit, `doc/UPGRADE`). Beides zuerst
erledigen, sonst ist keine Aussage über die Testsuite möglich.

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
