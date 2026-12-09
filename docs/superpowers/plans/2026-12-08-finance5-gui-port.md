# Finance5-Oberfläche auf Kivitendo 4.1.1 — Umsetzungsplan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Die Navigationsebenen und das Erscheinungsbild der alten Finance5-Oberfläche (Stand 2013, Graft-Linie `f5/legacy-2018.4.80`) als Weiterentwicklung des Kivitendo-4.1.1-Designs `design40` wiederherstellen — responsiv, ohne eine zweite parallele Oberfläche.

**Architecture:** Das Design wohnt als LESS-Paket in den von Upstream dafür vorgesehenen Hooks `custom.less` / `custom_less_variables.less`. Struktur und Verhalten, die reines CSS nicht leisten (Schnellzugriffsleiste, Menüumschaltung auf kleinen screens), kommen aus einer dünnen Layout-Unterklasse `SL::Layout::Finance5`, registriert mit zwei Zeilen in `SL/Layout/Dispatcher.pm`, plus neuen Template-Dateien unter `templates/design40_webpages/`. Die Menüinhalte werden aus dem 2013er `menus/erp.ini` in die moderne YAML-Form überführt; die Schnellzugriffsleiste referenziert **Menü-Knoten-IDs**, keine hartgeschriebenen URLs.

**Tech Stack:** Perl 5 (Modul-`@INC`-Override-Mechanismus), Template Toolkit, LESS → CSS (`lessc` + `less-plugin-clean-css`), Vanilla-JS (ES2017, `localStorage`), PostgreSQL-Test-DB für die Testsuite, `Test::More`.

## Global Constraints

- **Perl-Umgebung auf node01:** die Entwickler-Abhängigkeiten (`Sys::CPU`,
  `Test::Exception`, `Thread::Pool::Simple`, …) liegen benutzerlokal in `~/perl5`, nicht
  systemweit, und kein Shell-Profile setzt `PERL5LIB`. Jeder Testlauf braucht deshalb
  den Präfix `PERL5LIB="$HOME/perl5/lib/perl5"` — ohne ihn scheitern Suiten mit
  `Can't locate ... in @INC`, was wie ein Fachfehler aussieht, aber keiner ist.
- Arbeitsverzeichnis: `/home/mark/git/kivitendo-erp`, Zweig `master`. Upstream wird mit `git merge upstream/master` geholt, nie umgekehrt.
- **Keine Upstream-Quelldatei wird für das Design umgeschrieben**, außer den zwei ausdrücklich dafür vorgesehenen Hooks `public/css/design40/less/custom.less` und `custom_less_variables.less`. Jede andere Änderung an einer Upstream-Datei braucht einen eigenen Commit mit Begründung.
- Neue Dateien sind konfliktfrei und bevorzugt: `SL/Layout/Finance5.pm`, `SL/Layout/Finance5/*.pm`, `public/css/design40/less/finance5/*.less`, `templates/design40_webpages/menu/finance5_*.html`, `public/js/kivi.Finance5*.js`, `tests unter t/`.
- Registrierung des neuen Menüstils erfolgt direkt in `SL/Layout/Dispatcher.pm` mit zwei Zeilen.
  Begründung gegen den `modules/override`-Mechanismus (`scripts/console:12`): eine wörtliche
  Kopie dieser Datei müsste bei jedem Upstream-Merge nachgezogen werden.
- Breakpoints übernehmen, die Upstream schon benutzt: `479px`, `767px`, `1023px`, `1110px` (Quelle `public/css/design40/less/responsive.less:9,16,66,117`). Keine neuen, eigenen Breakpoints erfinden.
- Kein neues JavaScript-Framework, kein jQuery für neuen Code, kein Bundler. Bestehendes jQuery bleibt unangetastet.
- Bedienung ohne Maus gleichwertig: jede Umschalt-Steuerung braucht `aria-expanded`, Tastaturfokus und darf nicht nur auf `click` reagieren.
- `templates/think5/` und `AGENTS.local.md` bleiben unversioniert (`templates/.gitignore`, `.git/info/exclude`). Vor jedem Push: `git grep -I -E -e "Think5" -e "DE[0-9]{9,}" HEAD -- templates users`. Zwei Fehlerquellen, die dieser Befehl schon zweimal hatte: ohne `-E` ist `{9,}` ein wörtlicher Text und die Prüfung läuft leer, und ein Leerzeichen nach der Länderkennung passt zu keiner getrackten IBAN. Der Befehl ist **nicht** erwartungsgemäß leer — er liefert 13 Treffer, davon 11 byteidentisch mit Upstream (dessen eigene Demo-IBANen `DE50…`, `DE29…`, `DE87…`) und zwei aus `templates/print/RB/firma/`, die seit dem öffentlichen Legacy-Zweig bekannt sind. Zweck der Prüfung ist, **neue** Preisgaben zu finden, nicht null Treffer zu zeigen.
- Beschriftungen: die Menü-IDs und `name:`-Werte bleiben englisch wie bei Upstream; die deutsche Sprache kommt über die vorhandenen `locale/de/all`-Einträge. Keine deutschen Namen in die YAML schreiben.
- **Jede neue Sprachkette muss in `locale/de/all` und `locale/en/all` landen.** `t/structure/locales.t` verlangt über `scripts/locales.pl -r` den vollen Bestand je Sprache; eine Kette nur auf Deutsch lässt die volle Suite fallen. Gefunden beim Einbau von Task 2b.
- Mobile-Ansicht: `is_mobile` (`SL/Request.pm:42-46`, `SL/Dispatcher/AuthHandler/User.pm:46-48`) wählt das Material-Layout und umgeht `menustyle` vollständig. Wer das ändern will, gehört in einen eigenen Task mit eigener Begründung — Task 5 darf daran nichts umbauen.
- Jeder Task endet mit grünen Tests und einem Commit. Testbefehl und erwartete Ausgabe stehen im Task.

---

## Task 0: Testbasis freischalten

Ohne sie kann kein folgender Task verifiziert werden. Zwei Hindernisse sind bereits bekannt und belegt:
`perl t/test.pl t/001compile.t` bricht mit `Can't locate Sys/CPU.pm` (dokumentiert in `doc/UPGRADE:384`), und `config/kivitendo.conf` hat im Abschnitt `[testing/database]` ein leeres `db`, die Testsuite braucht aber eine anlegbare Datenbank.

**Files:**
- Modify: `config/kivitendo.conf` (Abschnitt `[testing/database]`, Datei ist git-ignored — die Änderung wird in `AGENTS.md` festgehalten)
- Modify: `AGENTS.md` (Abschnitt „Verifikation")

**Interfaces:**
- Produces: ein Startbefehl `perl t/test.pl <datei>`, der für alle folgenden Tasks funktioniert, und eine Referenzliste der vor diesem Plan bereits fehlgeschlagenen Tests.

- [ ] **Step 1: Perl-Modulpaket installieren**

```bash
sudo dnf install -y perl-Sys-CPU || sudo apt-get install -y libsys-cpu-perl
perl -MSys::CPU -e 'print "ok\n"'
```
Erwartet: `ok`. Scheitert die Paketierung auf diesem System, ist der Fallback das CPAN-Modul direkt:
```bash
cpan -T Sys::CPU && perl -MSys::CPU -e 'print "ok\n"'
```

- [ ] **Step 2: Testdatenbank konfigurieren**

In `config/kivitendo.conf` im Abschnitt `[testing/database]` eintragen (Werte an die lokale Instanz anpassen, Host/Port stehen schon auf `localhost`/`5432`):

```ini
db                 = kivitendo_test
user               = postgres
superuser_user     = postgres
template           = template1
```

- [ ] **Step 3: Test-DB anlegen lassen und Compile-Lauf prüfen**

```bash
cd /home/mark/git/kivitendo-erp
perl t/test.pl t/000setup_database.t
perl t/test.pl t/001compile.t
```
Erwartet: `t/000setup_database.t` erzeugt und befüllt `kivitendo_test`; `t/001compile.t` läuft durch. Erlaubtes Restergebnis: einzelne Compile-Fehler, die **vor** diesem Task schon bestanden — die Liste wird in Schritt 5 festgehalten, damit spätere Tasks nicht dagegen laufen.

- [ ] **Step 4: Zwei fachnahe Testsuiten als Referenz durchlaufen**

```bash
perl t/test.pl t/db_helper/price_tax_calculator.t
perl t/test.pl t/db_helper/zugferd_data.t
```
Erwartet: beide `Result: PASS`. Wird eine Suite rot, ist das vor weiterer Arbeit zu melden und zu klären, ob sie es vor Task 0 auch war.

- [ ] **Step 5: Befund in `AGENTS.md` festschreiben**

Den Abschnitt „Verifikation" in `AGENTS.md` um die konkret funktionierenden Befehle aus Schritt 3/4 und um die Liste eventuell vorbestehender Fehlschläge ergänzen. Formulierung so, dass ein späterer Agent sie unverändert ausführen kann.

- [ ] **Step 6: Commit**

```bash
git add AGENTS.md
git commit -m "AGENTS.md: Testbasis für node01 dokumentiert"
```

---

## Task 1: Theme-Paket in die LESS-Hooks legen

Der Finance5-Look wird ausschließlich über die beiden Upstream-Hooks eingebunden. `custom.less` und `custom_less_variables.less` sagen das ausdrücklich vor (`public/css/design40/less/custom_less_variables.less`: „Do not change variables and less stuff in the original source files, then you will be happy with your git work"). Nachgeprüfte Importreihenfolge in `style.less`: `custom_less_variables.less` kommt früh (Zeile 38), `responsive.less` in der Mitte (Zeile 148), `custom.less` zuletzt (Zeile 158) — die Variablen sind also vor allen Regeln bekannt, und eigene Regeln setzen sich gegen `responsive.less` durch.

**Files:**
- Create: `public/css/design40/less/finance5/theme.less`
- Create: `public/css/design40/less/finance5/README.md`
- Modify: `public/css/design40/less/custom_less_variables.less` (am Dateiende)
- Modify: `public/css/design40/less/custom.less` (am Dateiende)
- Create: `t/css/finance5_theme.t`
- Modify: `public/css/design40/style.css` (generiert, committen wie Upstream;
  `main.css` im selben Ordner ist ein Symlink darauf und ändert sich nicht mit)

**Interfaces:**
- Produces: die LESS-Variablen `@f5-primary`, `@f5-primary-dark`, `@f5-page-bg`, `@f5-nav-width`, `@f5-content-max-width`; alle folgenden Tasks referenzieren genau diese Namen.
- Produces: den Marker-Klassenname `finance5-skin` am `<body>`-artigen Rahmen, mit dem Task 2 und Task 6 arbeiten.

- [ ] **Step 1: Fehlenden Test anlegen**

`t/css/finance5_theme.t`:

```perl
#!/usr/bin/perl
use strict;
use utf8;
use FindBin;
use File::Spec;
use Test::More tests => 11;

my $root = File::Spec->catdir($FindBin::Bin, File::Spec->updir, File::Spec->updir);
my $less = File::Spec->catdir($root, 'public', 'css', 'design40', 'less');

sub slurp {
  my ($p) = @_;
  return undef unless -f $p;
  open my $fh, '<:encoding(utf8)', $p or die "$p: $!";
  local $/;
  return <$fh>;
}

my $custom = slurp(File::Spec->catfile($less, 'custom.less'));
my $vars   = slurp(File::Spec->catfile($less, 'custom_less_variables.less'));

like($custom, qr{\@import\s+'finance5/theme\.less'},
     'custom.less bindet das Finance5-Paket ein');

# Alle fünf Contract-Variablen, nicht nur eine: spätere Tasks referenzieren
# @f5-nav-width und @f5-content-max-width, und eine fehlende Variable fällt
# sonst erst beim Bauen auf.
for my $var (qw(f5-primary f5-primary-dark f5-page-bg f5-nav-width
                f5-content-max-width)) {
  like($vars, qr{\@$var\s*:}, "Variable \@$var ist definiert");
}

my $built = slurp(File::Spec->catfile($root, 'public', 'css', 'design40', 'style.css'));

# Aufgelöste Werte statt Markerwort: sonst bleibt der Test grün, wenn ein
# späterer Task LESS anhängt und den CSS-Bau vergisst.
# index() und nicht like(): die gebaute Datei ist ein einziger 153-KB-Block,
# ein like() würde im Fehlschlag die ganze Datei ausgeben und dabei
# "Wide character in print" erzeugen.
for my $rule ('.finance5-skin{background-color:#eef1f6}',
              '.finance5-skin a{color:#1b3f77}') {
  ok(index($built, $rule) >= 0, "gebautes CSS enthält: $rule");
}

my $readme = slurp(File::Spec->catfile($less, 'finance5', 'README.md'));
ok(defined $readme, 'README mit Buildweg existiert');
like($readme, qr{lessc}, 'Buildweg ist dokumentiert');
like($readme, qr{Prüfung|assert},
     'README verlangt den built-CSS-Nachweis in jedem Folgetask');
```

- [ ] **Step 2: Test laufen lassen und Scheitern sehen**

```bash
perl -I. t/css/finance5_theme.t
```
Erwartet: FAIL — `custom.less bindet das Finance5-Paket ein` und die Folgeprüfungen scheitern, `finance5/theme.less` existiert nicht.

- [ ] **Step 3: Variablen und Theme anlegen**

`public/css/design40/less/custom_less_variables.less`, ans Ende anhängen:

```less
// ---- Finance5 (Port des Erscheinungsbilds aus dem Legacy-Zweig) ----
@f5-primary:       #1b3f77;   // Navigationsblau der alten Oberfläche
@f5-primary-dark:  #122a51;
@f5-page-bg:       #eef1f6;
@f5-nav-width:     168px;
@f5-content-max-width: 1238px; // alte Fensterbreite aus e745f1c.., bewusste Vorgabe
```

`public/css/design40/less/finance5/theme.less`:

```less
// Finance5-Farb- und Rahmen-Thema. Nutzt nur die @f5-*-Variablen aus
// custom_less_variables.less, damit ein Farbumschlag eine Datei betrifft.
.finance5-skin {
  background-color: @f5-page-bg;

  .mx-thead-th { background-color: @f5-primary-dark; }
  a            { color: @f5-primary; }

  #content,
  .mx-content { max-width: @f5-content-max-width; }
}
```

`public/css/design40/less/custom.less`, ans Ende anhängen:

```less
@import 'finance5/theme.less';
```

- [ ] **Step 4: Buildweg dokumentieren**

`public/css/design40/less/finance5/README.md`:

```markdown
# Finance5-Theme

Das Theme ergänzt design40 über die Upstream-Hooks `custom.less` und
`custom_less_variables.less`. Eigene Regeln nur hier, nie in `menu.less`,
`tables.less` oder `scaffolding.less`.

Bauen (aus `public/css/design40/less/`, ein Entry-Point wie in `READ_ME.md` beschrieben):

    npx --yes -p less -p less-plugin-clean-css lessc --clean-css=--advanced style.less ../style.css

`main.css` im gleichen Ordner ist ein Symlink auf `style.css`, `main.less` ist ein
Teilchenwerk ohne eigene Variablen und wird nicht direkt gebaut. Die generierte
`style.css` wird committet, weil Upstream sie ebenfalls generiert ausliefert.
Der Build ist auf node01 byte-reproduzierbar geprüft (153385 Bytes, identisch zum
Stand vor der Änderung). Ein globales Installieren von `lessc` ist nicht nötig;
das Paket heißt `less`, das Programm darin `lessc`.
```

- [ ] **Step 5: CSS neu bauen**

```bash
(cd public/css/design40/less && npx --yes -p less -p less-plugin-clean-css lessc --clean-css=--advanced style.less ../style.css)
git diff --stat public/css/design40/
```
Erwartet: genau eine geänderte Datei — `style.css`. `main.css` ist ein Symlink und ändert sich nicht mit. Der Bau läuft in einem Klammerblock, weil ein `cd ../../..` aus `public/css/design40/less` in `public/` landet, nicht in der Wurzel. Scheint trotzdem `main.less` als Baustelle auf, ist die Annahme falsch: es ist ein Teilchenwerk ohne eigene Variablen und läuft bei direktem Bauen mit `NameError: variable @font-size-base is undefined` auf.

- [ ] **Step 6: Test besteht**

```bash
perl -I. t/css/finance5_theme.t
```
Erwartet: `1..11`, elf `ok`, Exit-Code 0.

- [ ] **Step 7: Hautseite im Browser prüfen**

Anmeldungsmaske und Start frame aufrufen, DevTools: die Farbe von `@f5-primary` muss an den Kopfzeilen-Elementen sichtbar sein, und im gerenderten HTML darf sich gegenüber vorher nichts geändert haben (`git diff` zeigt keine Template-Änderung).

- [ ] **Step 8: Commit**

```bash
git add public/css/design40 t/css/finance5_theme.t
git commit -m "Design40: Finance5-Theme über die LESS-Hooks einbinden"
```

---

## Task 2: Dünne Layout-Klasse registrieren

`design40` ist kein Layout, sondern ein Stylesheet: die Seitenstruktur kommt aus dem per Benutzer eingestellten `menustyle` (`SL/Dispatcher/AuthHandler/User.pm:48`), und `SL/Layout/V3.pm:20` ist die Kette, die `SL::Layout::CssMenu` benutzt — also genau das Markup, das `menuv3.html` erzeugt. Wir erben von `V3` und ersetzen nichts an Upstream.

**Files:**
- Create: `SL/Layout/Finance5.pm`
- Modify: `SL/Layout/Dispatcher.pm` (zwei Zeilen: `use` und die `style`-Weiche)
- Create: `t/layout/finance5_dispatcher.t`

**Interfaces:**
- Consumes: `@f5-*`-Variablen (Task 1), Hautklasse `finance5-skin` (Task 1).
- Produces: Menüstilname `finance5`; die Methode `SL::Layout::Finance5->quickbar_nodes` (Liste von Menü-IDs, Task 4 und Task 5 bauen darauf); die Layout-Instanz liefert `static_javascripts` und `static_stylesheets` für die folgenden Tasks.

- [ ] **Step 1: Fehlenden Test anlegen**

`t/layout/finance5_dispatcher.t`:

```perl
#!/usr/bin/perl
use strict;
use utf8;
use Test::More tests => 8;

use lib 't';
use Support::TestSetup;

Support::TestSetup::login();

# pre_content zeichnet den Kopf, und SL/Layout/Top.pm:20 liest
# $ENV{HTTP_USER_AGENT} ohne Guard — ohne diese Zeile warnt die Suite.
# Muster siehe t/controllers/base/render.t:18.
local $ENV{HTTP_USER_AGENT} = 'Perl Tests';

BEGIN {
  unshift @INC, 'modules/override';
  push    @INC, '.';
}

require SL::Layout::Dispatcher;

my $layout = SL::Layout::Dispatcher->new(style => 'finance5');
isa_ok($layout, 'SL::Layout::Finance5');
isa_ok($layout, 'SL::Layout::V3', 'erbt von der design40-Kette');

can_ok($layout, qw(quickbar_nodes skin_open skin_close));

is_deeply([ $layout->quickbar_nodes ],
          [ qw(master_data_reports_customers master_data_reports_articles
               warehouse_reports_warehouse_content ar_reports_quotations
               finance5_sales_orders
               ar_reports_invoices_credit_notes_ar_transactions
               general_ledger_reports_journal reports_balance_sheet
               productivity_reports_follow_ups) ],
  'neun Schnellzugriffs-IDs, wie Task 3 und Task 4 sie brauchen');

like($layout->skin_open,  qr{<div class="finance5-skin">},
  'Hautklasse wird als Wrapper geöffnet');
like($layout->skin_close, qr{</div>\s*\z},
  'Wrapper wird wieder geschlossen');

# Die beiden Überschreibungen sind das Einzige, was die Hautklasse überhaupt
# in eine Antwort bringt. Ohne diese Prüfungen könnte man sie löschen und alle
# Tests blieben grün.
like($layout->pre_content,  qr{\A\s*<div class="finance5-skin">},
  'pre_content öffnet den Wrapper vor der Kette');
like($layout->post_content, qr{</div>\s*\z},
  'post_content schließt den Wrapper hinter der Kette');
```

Bewusst **kein** `static_stylesheets`-Test auf `finance5.css`: nachgeprüft über
`SL/Layout/Base.pm:149-152` löst `_find_stylesheet` nur Dateien unter
`public/<stylesheet-Verzeichnis>/` auf, und eine `finance5.css` gibt es nicht —
das Theme liegt im gebauten `style.css`, den Upstream ohnehin lädt. Eine Meldung
dieser Datei wäre ein toter Verweis und ein Test, der nichts behauptet.

- [ ] **Step 2: Scheitern bestätigen**

```bash
perl -I. -Imodules/override t/layout/finance5_dispatcher.t
```
Erwartet: FAIL — `SL::Layout::Finance5` existiert nicht, der Dispatcher fällt auf `None` zurück.

- [ ] **Step 3: Dispatcher um zwei Zeilen erweitern**

Entschieden: keine Kopie nach `modules/override`, sondern die Upstream-Datei
direkt patchen. Zwei Eingriffe in `SL/Layout/Dispatcher.pm` — die `use`-Zeile
hinter die bestehende Liste, die Weiche hinter `style eq 'neu'`:

```perl
use SL::Layout::Finance5;
```

```perl
  return SL::Layout::Finance5->new if $params{style} eq 'finance5';
```

Begründung der Entscheidung: eine wörtliche Kopie einer Upstream-Datei muss bei
jedem Merge nachgezogen werden und verdoppelt den Code; der Patch ist zwei Zeilen
und läuft bei einem Upstream-Wechsel auf einen lesbaren Konflikt hinaus.

Vor dem Einbau die bestehende Weichenliste unverändert lassen und nur die beiden
Zeilen ergänzen — Prüfbefehl nach dem Patch:

```bash
git diff --stat SL/Layout/Dispatcher.pm
git diff SL/Layout/Dispatcher.pm | grep -E "^[+-]" | grep -v "^[+-][+-]"
```
Erwartet: genau zwei `+`-Zeilen, keine `-`-Zeile.

- [ ] **Step 4: Layout-Klasse schreiben**

`SL/Layout/Finance5.pm`:

```perl
package SL::Layout::Finance5;

use strict;
use parent qw(SL::Layout::V3);

# Schnellzugriffsleiste: Menü-IDs, keine URLs. Die Auflösung besorgt
# SL::Layout::Finance5::Quickbar über SL::Menu, damit Zugriffsrechte und
# Routen immer die des Menüs sind.
my @QUICKBAR_IDS = qw(
  master_data_reports_customers
  master_data_reports_articles
  warehouse_reports_warehouse_content
  ar_reports_quotations
  finance5_sales_orders
  ar_reports_invoices_credit_notes_ar_transactions
  general_ledger_reports_journal
  reports_balance_sheet
  productivity_reports_follow_ups
);

sub quickbar_nodes {
  my ($self) = @_;
  return @QUICKBAR_IDS;
}

# Die Hautklasse kommt auf einen eigenen Wrapper, nicht auf <body>:
# SL/Form.pm:484 schreibt das <body>-Element hart, und diese Upstream-Datei
# wollen wir für das Design nicht anfassen. pre_content wird zuerst
# ausgegeben, post_content zuletzt (SL/Form.pm:496-499 und footer), der
# Wrapper umschliesst also alles.
sub skin_open  { return '<div class="finance5-skin">' }
sub skin_close { return "</div>\n" }

sub pre_content {
  my ($self) = @_;
  return $self->skin_open . $self->SUPER::pre_content;
}

sub post_content {
  my ($self) = @_;
  return $self->SUPER::post_content . $self->skin_close;
}

1;

__END__

=encoding utf8

=head1 NAME

SL::Layout::Finance5 - design40-Layout mit Finance5-Rahmen und Schnellzugriff

=head1 DESCRIPTION

Erbt die Seitenkette von L<SL::Layout::V3> (CssMenu, Top, ActionBar, Flash)
und ergänzt das Finance5-Theme sowie die Schnellzugriffsleiste. Der Stil wird
über den Benutzerwert C<menustyle = finance5> aktiv.

=cut
```

- [ ] **Step 5: Wrapper-Regeln als LESS-Partial anlegen**

`public/css/design40/less/finance5/finance5.less` trägt die Regeln, die den
Rahmen der alten Oberfläche betreffen; Einbindung in `custom.less` direkt hinter
dem Theme-Import:

```less
// Rahmen der alten Oberfläche: Kopfzeile in Navigationsblau,
// Inhaltsabstand. Nachgeprüfte Selektorform: die Markup-Ausgabe ist
// <div id="frame-header"> (templates/design40_webpages/menu/header.html:5),
// und Upstream styelt sie über die ID (scaffolding.less:57,
// menu_frame_header.less:24). Ein Selektor .frame-header griff ins Leere.
.finance5-skin {
  #content { padding-top: .6em; }
  #frame-header { background-color: @f5-primary; }
}
```

und in `custom.less`:
```less
@import 'finance5/finance5.less';
```

CSS neu bauen wie in Task 1 Schritt 5, und — das ist die Regel aus
`finance5/README.md` — den Nachweis im gebauten Stand **direkt hier** erweitern,
sonst ist der Schritt nicht abgeschlossen: in `t/css/finance5_theme.t` Nadeln für
`.finance5-skin #content{padding-top:.6em}` **und** für
`.finance5-skin #frame-header{background-color:#1b3f77}` aufnehmen, mit `index()`
wie bei den anderen. Erst danach `style.css` committen.

- [ ] **Step 6: Test besteht**

```bash
perl -I. -Imodules/override t/layout/finance5_dispatcher.t
```
Erwartet: `1..8`, acht `ok`.

- [ ] **Step 7: Compile-, Struktur- und Sichtbarkeitstest**

```bash
PERL5LIB="$HOME/perl5/lib/perl5" perl -I. -c SL/Layout/Finance5.pm
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/001compile.t
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/css/*.t t/layout/*.t
```
Erwartet: `syntax OK`, Compile-Suite grün, beide Suiten ohne neuen Fehlschlag.

Zwei Punkte, die erst durch diesen Task sichtbar werden und deshalb hier geprüft
gehören — nicht in Task 1, wo noch kein Element die Hautklasse trägt:

1. `theme.less` setzt `.finance5-skin a { color: @f5-primary }`, ein breiter
   Nachfahren-Selektor. Mit gesetztem `menustyle = finance5` prüfen: Linksfarben in
   Menü, Listen und Masken bleiben lesbar, Besuche- und Fehlerfarben werden nicht
   überdeckt. Wenn etwas klemmt, die Regel in `theme.less` eingrenzen statt die
   Upstream-Regeln zu überschreiben.
2. Wo immer in diesem Task LESS angefasst wird, muss `style.css` neu gebaut werden
   (`finance5/README.md`), und der gebaute Stand ist zu committen. Ein Test, der nur
   das Markerwort sucht, fällt bei einem vergessenen Bau nicht auf — deshalb enthält
   `t/css/finance5_theme.t` aufgelöste Werte.

- [ ] **Step 8: Commit**

```bash
git add SL/Layout/Finance5.pm SL/Layout/Dispatcher.pm \
        t/layout/finance5_dispatcher.t public/css/design40
git commit -m "Layout: dünne Finance5-Klasse auf design40-Kette registrieren"
```
---

## Task 2b: Den neuen Menüstil wählbar machen

Von Task 2 beim Einbau gefunden und zu Recht nicht allein entschieden: der Stil
`finance5` ist registriert, aber nirgends auswählbar. `SL/Controller/Admin.pm:539`
und `templates/design40_webpages/am/config.html:121-123` bieten die Liste
`old` / `v3` / `neu` hart an. Ohne diese Lücke zu schließen, bleibt die gesamte
Portierung für jeden Benutzer unsichtbar — egal wie viel LESS und Layout gebaut
wird.

Der Task ist bewusst abgetrennt, weil er zwei Upstream-Dateien berührt und dafür
eine eigene Begründung im Commit braucht.

**Files:**
- Modify: `SL/Controller/Admin.pm` (Menüstil-Auswahl, Zeile 539)
- Modify: `templates/design40_webpages/am/config.html` (hartgeschriebene Optionsliste, Zeilen 120-124)
- Create: `t/controllers/finance5_menustyle_choice.t`

Nachgeprüfte Abgrenzung: `templates/design40_webpages/admin/edit_user.html:78`
bezieht die Auswahl aus `all_menustyles` und braucht keine Änderung. Und: die
Hautklasse wirkt nur zusammen mit `stylesheet = design40`, weil
`SL/Layout/Design40Switch.pm:6-20` Templates und CSS-Fallback an diesen Wert
bindet. Ein Benutzer mit `menustyle = finance5` und einem anderen Stylesheet
bekommt die Kette ohne das Theme. Dieser Task soll die beiden Felder deshalb
gekoppelt anbieten oder deutlich warnen — das ist Teil seiner Abnahme.

**Interfaces:**
- Consumes: `SL::Layout::Finance5` (Task 2), registriert in `SL/Layout/Dispatcher.pm`.
- Produces: den benutzbaren Wert `menustyle = finance5`, mit dem Task 4 und Task 7 die Oberfläche überhaupt ansehen können.

- [ ] **Step 1: Fehlenden Test anlegen**

`t/controllers/finance5_menustyle_choice.t`:

```perl
#!/usr/bin/perl
use strict;
use utf8;
use FindBin;
use File::Spec;
use Test::More tests => 2;

my $root = File::Spec->catdir($FindBin::Bin, File::Spec->updir, File::Spec->updir);

sub slurp {
  my ($p) = @_;
  return undef unless -f $p;
  open my $fh, '<:encoding(utf8)', $p or die "$p: $!";
  local $/;
  return <$fh>;
}

my $admin = slurp(File::Spec->catfile($root, 'SL', 'Controller', 'Admin.pm'));
my $page  = slurp(File::Spec->catfile($root, 'templates', 'design40_webpages',
                                      'am', 'config.html'));

like($admin, qr{'finance5'}, 'Admin.pm bietet finance5 als Menüstil an');
like($page,  qr{finance5},   'Die Benutzermaske zeigt finance5 in der Auswahl');
```

- [ ] **Step 2: Scheitern bestätigen**

```bash
PERL5LIB="$HOME/perl5/lib/perl5" perl -I. t/controllers/finance5_menustyle_choice.t
```
Erwartet: beide Prüfungen FAIL, `finance5` kommt in keiner der beiden Dateien vor.

- [ ] **Step 3: Auswahl ergänzen**

In `SL/Controller/Admin.pm` die Menüstil-Liste um `finance5` erweitern, in
`templates/design40_webpages/am/config.html` den passenden Eintrag der Auswahlliste
hinzufügen. Beide Stellen vorher ansehen und die vorhandene Schreibweise exakt
übernehmen — die Liste liegt in beiden Dateien, und nur eine von beiden zu ändern
ergibt eine Auswahl, die beim Speichern wieder fällt:

```bash
sed -n '535,545p' SL/Controller/Admin.pm
sed -n '115,130p' templates/design40_webpages/am/config.html
```

Der Beschriftungstext kommt wie bei den anderen Stilen über die Locale, nicht als
hartes deutsches Wort in die Template-Datei.

- [ ] **Step 4: Test besteht**

```bash
PERL5LIB="$HOME/perl5/lib/perl5" perl -I. t/controllers/finance5_menustyle_choice.t
```
Erwartet: `1..2`, zwei `ok`.

- [ ] **Step 5: Umschalten und sehen**

Im Administrationsbereich den eigenen Menüstil auf `finance5` stellen, ab- und
wieder anmelden. Erwartet: die Seite trägt den Wrapper `finance5-skin` und sieht
nach Finance5 aus, nicht nach design40. Zurück mit demselben Weg auf `v3` — dieser
Schritt ist auch die erste gemeinsame Bewährung von Task 1 und Task 2.

- [ ] **Step 6: Commit**

```bash
git add SL/Controller/Admin.pm templates/design40_webpages/am/config.html \
        t/controllers/finance5_menustyle_choice.t
git commit -m "Menüstil finance5 in der Benutzerverwaltung wählbar machen"
```

---

## Task 3: Menüabgleich statt Menüübersetzung

Zwei Befunde bestimmen diesen Task, beide nachgeprüft:

* Der Legacy-Zweig hat 11 Top-Level-Menüs in dieser Reihenfolge (`menus/erp.ini` in `f5/legacy-2018.4.80`, Zeilen 1, 90, 172, 229, 270, 320, 375, 418, 478, 503, 702): `Master Data, AR, AP, Warehouse, General Ledger, Cash, Reports, Batch Printing, Productivity, System, Program`.
* Upstream 4.1.1 hat 13: dieselben elf in derselben Reihenfolge, zusätzlich `webshop` (order 250) und `develop` (order 1200). Quelle: `menus/user/00-erp.yaml`.

Die Navigationsebenen sind also **nicht** verloren gegangen. Zu tun bleibt: die deutschen Beschriftungen auf den 2013er Stand bringen, die alten Einträge ergänzen, die im 4.1.1-Menü fehlen, und die Entwickler-Menüs aus dem sichtbaren Rahmen nehmen.

**Files:**
- Create: `menus/user/70-finance5.yaml`
- Create: `t/menu/finance5_menu.t`
- Modify: `locale/de/all` (nur falls Schritt 2 Abweichungen zeigt)

**Interfaces:**
- Consumes: nichts aus Task 1/2.
- Produces: die Menü-IDs, auf die Task 4 (Schnellzugriff) und Task 6 (Jahresfilter) sich beziehen. Die neun IDs in `SL/Layout/Finance5.pm` (Task 2 Schritt 4) müssen danach in `SL::Menu->nodes` existieren — der Test in Schritt 6 prüft genau das.

- [ ] **Step 1: Bestandsvergleich fahren, keine Datei schreiben**

```bash
cd /home/mark/git/kivitendo-erp
git show f5/legacy-2018.4.80:menus/erp.ini > /tmp/legacy-menu.ini
python3 - <<'PY'
import re
legacy = {}
for b in re.split(r'\n\n+', open('/tmp/legacy-menu.ini', encoding='utf-8').read()):
    m = re.match(r'\[(.+)\]', b)
    if not m: continue
    parts = m.group(1).split('--')
    legacy.setdefault(parts[0], []).append('--'.join(parts[1:]) or '(eigener Knoten)')

modern = {}
for b in re.split(r'\n(?=- )', open('menus/user/00-erp.yaml', encoding='utf-8').read()):
    p = re.search(r'^-?\s*parent: (\S+)', b, re.M)
    n = re.search(r'^\s*name: (.+)', b, re.M)
    if p and n: modern.setdefault(p.group(1), []).append(n.group(1).strip())

for top in ['Master Data','AR','AP','Warehouse','General Ledger','Cash',
             'Reports','Batch Printing','Productivity','System','Program']:
    key = top.lower().replace(' ', '_')
    l, m = len(legacy.get(top, [])), len(modern.get(key, []))
    print(f'{top:<18} legacy {l:>4}   modern {m:>4}   Differenz {m-l:+d}')
PY
```
Erwartet: eine Tabelle pro Top-Level mit Legacy- und Modern-Zahl. Diese Zahlen kommen in den Commit-Text von Schritt 7 — sie sind der Beleg, dass nichts ungeprüft übernommen wurde.

- [ ] **Step 2: Deutsche Beschriftung der elf Top-Level prüfen**

```bash
for s in "Master Data" "AR" "AP" "Warehouse" "General Ledger" "Cash" "Reports" "Batch Printing" "Productivity" "System" "Program"; do
  printf '%-18s -> ' "$s"; grep -A1 -xF "$s" locale/de/all | tail -1
done
```
Erwartet: die 2013er Bezeichnungen aus dem Screenshot — `Stammdaten, Verkauf, Einkauf, Lager, Finanzbuchhaltung, Zahlungsverkehr, Berichte, Druck, Produktivität, System, Programm`. Jede Abweichung wird in Schritt 4 korrigiert; eine Übereinstimmung wird nicht angefasst.

- [ ] **Step 3: Fehlenden Test anlegen**

`t/menu/finance5_menu.t`:

```perl
#!/usr/bin/perl
use strict;
use utf8;
use Test::More;

use lib 't';
use Support::TestSetup;

Support::TestSetup::login();

BEGIN {
  unshift @INC, 'modules/override';
  push    @INC, '.';
}

use SL::Menu;

my $menu = SL::Menu->new;
$menu->set_access();

# 1) Die elf Top-Level des alten Finance5, in alter Reihenfolge.
my @expected = qw(master_data ar ap warehouse general_ledger cash reports
                  batch_printing productivity system program);

my @tops = grep { !$_->{parent} } $menu->nodes;
my %seen = map { $_->{id} => $_->{order} // 0 } @tops;

is_deeply([ sort { $seen{$a} <=> $seen{$b} } grep { exists $seen{$_} } @expected ],
          \@expected, 'alle alten Top-Level vorhanden, Reihenfolge wie 2013');

# 2) Die Schnellzugriffs-IDs müssen existieren, sonst bleibt die Leiste leer.
#    Pflichtprüfung, nicht optional: sieben der neun IDs aus
#    SL/Layout/Finance5.pm (part_list, sales_order_list, invoice_list, gl_list,
#    balance_sheet_report, follow_up_list) gibt es in menus/user/ noch nicht —
#    sie entstehen erst hier. Fällt diese Prüfung weg, baut Task 4 sechs
#    tote Kacheln.
require SL::Layout::Finance5;
my %ids = map { $_->{id} => $_ } $menu->nodes;
my @missing = grep { !$ids{$_} } SL::Layout::Finance5->quickbar_nodes;
is_deeply(\@missing, [], 'alle Schnellzugriffs-IDs sind im Menü vorhanden');

# 3) Sichtbarkeit kommt aus den Rechten, nicht aus der Datei: SL::Menu setzt
#    ->{visible} selbst (SL/Menu.pm:266). Ein "visible:" in der YAML wäre
#    wirkungslos, also prüft der Test die Rechte, nicht die YAML.
ok($ids{develop} && !$ids{develop}{visible},
   'develop bleibt ohne Entwicklerrecht unsichtbar');
ok($ids{webshop} && $ids{webshop}{access},
   'webshop wird über eine Zugriffsbedingung gesteuert');

done_testing();
```

- [ ] **Step 4: Scheitern sehen, dann Menüdatei und Beschriftungen schreiben**

```bash
perl -I. -Imodules/override t/menu/finance5_menu.t
```
Erwartet: Prüfung 2 FAIL (Schnellzugriffs-IDs fehlen) und Prüfung 3 FAIL beim `webshop`, weil der Top-Knoten dort noch keine `access:`-Bedingung hat (`menus/user/00-erp.yaml:405-407`).

`menus/user/70-finance5.yaml` — Überlagerungsdatei nach Upstream-Art (spätere Dateien dürfen IDs überschreiben, Regel in `SL/Menu.pm:64` `_merge`, vor dem Schreiben dort nachlesen). Die Datei enthält drei Abschnitte:

```yaml
# Finance5-Menüüberlagerung.
# Passend zur Navigation des Legacy-Zweigs (Stand 2013). Knoten, die es bei
# Upstream schon gibt, werden nur umbenannt, umgehängt oder mit einer
# Zugriffsbedingung versehen; nichts wird doppelt angelegt.

# --- 1) Top-Level in alter Reihenfolge
- id: ar
  name: AR
  order: 200
- id: ap
  name: AP
  order: 300

# --- 2) Shop-Menü aus dem sichtbaren Rahmen nehmen
#     develop ist bereits über access: developer geschützt
#     (menus/user/00-erp.yaml:1670-1674) und braucht hier keinen Eintrag.
- id: webshop
  name: Webshop
  order: 250
  access: shop_order

# --- 3) Alte Einträge, die 4.1.1 nicht mehr bietet
#     Muster für einen zusätzlichen Knoten ohne Vertragsbindung:
#     ID mit Präfix finance5_, Name englisch, Kommentar nennt den
#     Legacy-Schlüssel. Vertragsknoten aus SL/Layout/Finance5.pm tragen
#     dagegen ihre ID unverändert und kein name: auf überlagerten Knoten.
- parent: warehouse
  id: finance5_warehouse_stock
  name: Stock
  module: controller.pl
  params:
    action: Warehouse/stock
  order: 150
#     (Dieses konkrete Beispiel ist historisch falsch — legacy nutzt
#      Inventory/stock und der Knoten existiert bereits als warehouse_stock.
#      Es zeigt nur die Form, nicht den Inhalt.)
```

Zu Abschnitt 3: die Liste der wirklich fehlenden Einträge kommt aus Schritt 1. Pro fehlendem Eintrag ein Block nach dem Muster oben; `module`/`params` unverändert aus dem Legacy-Block übernommen — die Legacy-Datei benutzt bereits `module=controller.pl` mit `action=<Controller>/<aktion>`, die Formatübertragung ist also eine Umstellung der Schreibweise, keine Routenarbeit. Jeder Block braucht eine kurze Zeile als Kommentar, die den Legacy-Herkunftsschlüssel nennt.

Zwei Regeln, die beim Einbau nachgeschärft wurden: Knoten, deren ID `SL/Layout/Finance5.pm` namentlich vorgibt, tragen genau diese ID **ohne** Präfix; das `finance5_`-Präfix gilt nur für zusätzliche Knoten ohne Vertragsbindung. Und `name:` wird auf überlagerten Knoten nicht wiederholt — die Beschriftung kommt aus dem Upstream-Knoten und aus der Locale; ein wiederholtes `name:` erzeugt bei einer entfernten Upstream-ID einen leeren Blattknoten mit sinnlosem Reiter, statt den Reiter verschwinden zu lassen.

Zu Abschnitt 2, geprüfte Grundlage: `SL::Menu` rechnet Sichtbarkeit selbst aus (`SL/Menu.pm:266` setzt `->{visible}` aus `->{access}`), ein Feld `visible:` in der YAML wäre wirkungslos. Der einzige Weg, einen Knoten unauffällig zu entfernen, ist eine `access:`-Bedingung. Welche Rechtebegriffe erlaubt sind, steht in `SL/Auth/*.pm` und wird für `shop_order` mit dem Test aus Schritt 5 belegt; `develop` ist bereits gedeckt und bleibt unangetastet.

- [ ] **Step 5: Test besteht**

```bash
perl -I. -Imodules/override t/menu/finance5_menu.t
```
Erwartet: drei `ok`, `Result: PASS`.

- [ ] **Step 6: Menü im Browser durchgehen**

Anmelden, `menustyle` des Benutzers auf `finance5` stellen (Benutzereinstellungen), dann die elf Top-Level der Reihe nach öffnen. Erwartet: Beschriftungen wie in Schritt 2, keine Entwickler- oder Shop-Menüs, die Schnellzugriffsziele erreichbar (die Leiste selbst kommt in Task 4 — hier genügt, dass die Ziele existieren).

- [ ] **Step 7: Commit**

```bash
git add menus/user/70-finance5.yaml t/menu/finance5_menu.t locale/de/all
git commit -m "Menü: Navigationsebenen des Finance5-Legacy-Zweigs überlagern"
```
In den Commit-Text die Zahlen-Tabelle aus Schritt 1 aufnehmen.

### Nachtrag aus dem Einbau (2026-12-08, Commit `6d98db7f9`)

Vier Stellen des Tasks waren beim Schreiben falsch und sind jetzt berichtigt, damit
spätere Tasks nicht davon ausgehen:

1. Es fehlten **sieben** Schnellzugriffs-IDs, nicht sechs: zusätzlich `warehouse_report`.
2. Das Präfix `finance5_` gilt nur für Knoten, die der Vertrag nicht namentlich
   vorgibt. Die sieben Vertrags-IDs aus `SL/Layout/Finance5.pm` tragen ihren Namen
   unverändert; die Präfixregel oben ist entsprechend zu lesen.
3. Der Test im Brief war so nicht lauffähig: `SL::Menu->new` ohne Domäne ergibt ein
   leeres Menü, und `!$ids{develop}{visible}` ist unerfüllbar, weil
   `t/000setup_database.t:194-195` der Testbenutzerin jedes Recht vergibt. Der
   committete Test baut das Menü mit Domäne und simuliert fehlende Rechte.
4. Das Beispiel `[Warehouse--Stock] → Warehouse/stock` war falsch: legacy nutzt
   `Inventory/stock`, und der Knoten existiert bereits. Nicht umgesetzt.

Betrieblicher Befund, der für jede Auslieferung gilt: `%SL::Menu::menu_cache` hängt am
FCGI-Prozess. Nach einem Deploy mit geänderten Menüdateien müssen die Worker neu
gestartet werden, sonst bleibt das alte Menü sichtbar.

Offen für Task 4: sieben der neun Kachel-Ziele wiederholen Upstream-Routen unter
Vertrags-IDs. Saubere Auflösung dort: Kacheln auf die bestehenden Upstream-IDs zeigen
lassen und die dann toten Vertragsknoten aus `menus/user/70-finance5.yaml` streichen.

Zwei Designentscheidungen, die Task 3 getroffen hat und die bewusst so bleiben:

- `balance_sheet_report` hängt unter **Finanzbuchhaltung**, nicht unter Berichte wie
  2013. Grund: Upstreams `reports_balance_sheet` ist an `client/feature_balance`
  gebunden (`menus/user/00-erp.yaml:968`); eine Kachel darauf würde für Mandanten ohne
  diesen Schalter verschwinden. Der eigene Knoten ist die stabilere Wahl.
- `master_data_add_customer` und `ar_add_quotation` zeigten auf Anlage-Formulare, wo
  2013 Listen verlinkt waren. **Erledigt in der Task-4-Fixrunde:** die Kacheln zeigen
  jetzt auf `master_data_reports_customers` und `ar_reports_quotations`.
- Die Aufträge-Kachel erbte die Umbenennung aus `menus/user/90-sales-order-intake.yaml`
  („Auftragsbestätigungen"). **Erledigt in der Task-4-Fixrunde** über einen eigenen
  Knoten `finance5_sales_orders` mit dem bestehenden msgid `Sales Orders` („Aufträge");
  die Duplikat-Prüfung 3d in `t/menu/finance5_menu.t` hat dafür eine begründete
  Ausnahmeliste mit genau dieser einen Route.

---

## Task 4: Schnellzugriffsleiste

Die Leiste ist das markanteste Stück der alten Oberfläche: unter der Kopfzeile neun Kacheln (`SL/Layout/Finance5.pm:156-164` im Legacy-Zweig). Neu gebaut wird sie über **Menü-IDs**, damit Zugriffsrechte, Routen und Beschriftungen immer die des Menüs sind und keine URL-Liste gepflegt werden muss.

**Files:**
- Create: `SL/Layout/Finance5/Quickbar.pm`
- Create: `templates/design40_webpages/menu/finance5_quickbar.html`
- Create: `public/js/kivi.Finance5Quickbar.js`
- Modify: `SL/Layout/Finance5.pm` (Einhängen in `pre_content`, `static_javascripts`)
- Create: `t/layout/finance5_quickbar.t`

**Interfaces:**
- Consumes: `SL::Layout::Finance5->quickbar_nodes` (Task 2), Menü-IDs (Task 3), `SL::Menu->nodes` / `href_for_node` / `name_for_node` (`SL/Menu.pm:152,221,238`).
- Produces: die Template-Partial `menu/finance5_quickbar`, die Klasse `.finance5-quickbar` (Task 5 macht sie responsiv) und das Attribut `data-f5-quickbar-collapsed` (Task 5 und der JS-Test).

- [ ] **Step 0: Kachel-Ziele auf bestehende Upstream-IDs umstellen**

Task 3 hat sieben Vertragsknoten angelegt, deren Routen Upstream-Knoten wiederholen
(`part_list`, `warehouse_report`, `sales_order_list`, `invoice_list`, `gl_list`,
`balance_sheet_report`, `follow_up_list`). Bevor die Leiste gebaut wird, für jede der
neun Kacheln prüfen, ob ein Upstream-Knoten dieselbe Route trägt:

```bash
grep -rn "action: " menus/user/*.yaml | grep -iE "part|warehouse|order|invoice|gl|balance|follow" | head -30
```

Wo ein Upstream-Knoten passt, trägt `SL/Layout/Finance5.pm` dessen ID in
`@QUICKBAR_IDS`, und der Vertragsknoten wird aus `menus/user/70-finance5.yaml`
gestrichen. Wo keiner passt, bleibt der Vertragsknoten. Ergebnis in den Commit-Text:
welche Kachel auf welche ID zeigt und warum. Bekannte Duplikat-Paare, die ein Nutzer
im selben Dropdown doppelt sieht, sind mindestens `Lagerbestand` (`warehouse_report`
gegen `warehouse_reports_warehouse_content`), `Buchungsjournal` und `Wiedervorlagen` —
nach diesem Schritt darf keines davon übrig bleiben.

- [ ] **Step 1: Fehlenden Test anlegen**

`t/layout/finance5_quickbar.t`:

```perl
#!/usr/bin/perl
use strict;
use utf8;
use Test::More tests => 5;

use lib 't';
use Support::TestSetup;

Support::TestSetup::login();

BEGIN { unshift @INC, 'modules/override'; push @INC, '.' }

require SL::Layout::Finance5::Quickbar;
require SL::Menu;

# Minimaler Menüträger: echte href_for_node-Methode, aber ohne Dateiladen.
package FakeMenu;
use parent -norequire, 'SL::Menu';
sub new   { my ($class, @nodes) = @_; bless { nodes => [@nodes] }, $class }
sub nodes { @{ $_[0]{nodes} } }

package main;

my @ids = qw(master_data_add_customer part_list);

my $menu = FakeMenu->new(
  { id   => 'master_data_add_customer',
    name => 'Add Customer',
    visible => 1,
    module => 'controller.pl',
    params => { action => 'CustomerVendor/add', db => 'customer' } },
);

can_ok('SL::Layout::Finance5::Quickbar', qw(entries pre_content));

my $entries = SL::Layout::Finance5::Quickbar::entries($menu, \@ids);

is(scalar @$entries, 1, 'ein bekannter Knoten ergibt genau einen Eintrag');
is($entries->[0]{name}, 'Add Customer', 'Beschriftung kommt aus dem Menü');
like($entries->[0]{href}, qr{controller\.pl}, 'Link wird aus Modul und Parametern gebaut');

# Unbekannte IDs dürfen keine halbfertige Kachel erzeugen.
is(scalar @{ SL::Layout::Finance5::Quickbar::entries(FakeMenu->new, \@ids) }, 0,
   'fehlende Knoten ergeben keine Einträge');
```

- [ ] **Step 2: Scheitern bestätigen**

```bash
perl -I. -Imodules/override t/layout/finance5_quickbar.t
```
Erwartet: FAIL — Modul existiert nicht.

- [ ] **Step 3: Eintragsermittlung schreiben**

`SL/Layout/Finance5/Quickbar.pm`:

```perl
package SL::Layout::Finance5::Quickbar;

use strict;
use utf8;

use parent qw(SL::Layout::Base);

# Baut aus einer Liste von Menü-IDs die Einträge der Schnellzugriffsleiste.
# Alles — Route, Titel, Zugriffsrecht — kommt aus dem Menü, damit die Leiste
# niemals Rechte zeigt, die das Menü selbst nicht zeigen würde.
sub entries {
  my ($menu, $ids) = @_;

  my %by_id = map { $_->{id} => $_ } $menu->nodes;

  my @entries;
  for my $id (@$ids) {
    my $node = $by_id{$id} or next;
    next unless $node->{visible};

    push @entries, {
      id   => $id,
      name => $menu->name_for_node($node),
      href => $menu->href_for_node($node),
    };
  }

  return \@entries;
}

# Unter-Layout: pre_content ist derselbe Haken, den SL/Layout/CssMenu.pm:10
# benutzt; SL::Layout::Base.pm:93 hängt die Beiträge der Unter-Layouts an.
sub pre_content {
  my ($self) = @_;

  my $entries = entries($self->menu, $self->{ids} || []);
  return '' unless @$entries;

  return $self->presenter->render('menu/finance5_quickbar', entries => $entries);
}

1;

__END__

=encoding utf8

=head1 NAME

SL::Layout::Finance5::Quickbar - Schnellzugriffsleiste aus Menü-Knoten

=head1 DESCRIPTION

Referenziert Menü-IDs statt URLs. Ein Eintrag verschwindet, wenn der
Benutzer das Zugriffsrecht für den Menüpunkt nicht hat.

=cut
```

Nachgeprüfte Grundlage: `SL::Layout::Base.pm:13` deklariert `menu` als `get_set_init`-Zugriff, `init_menu` (Zeile 35) baut und cacht ihn über `%menu_cache` (Zeile 27). Ein Unter-Layout erbt also `$self->menu` — genau wie `SL/Layout/CssMenu.pm:11`, und das Menü wird nicht ein zweites Mal geladen. `presenter` kommt aus `SL/Layout/Base.pm:220`.

- [ ] **Step 4: Template schreiben**

`templates/design40_webpages/menu/finance5_quickbar.html`:

```html
[% USE L %][% USE HTML %]
[% IF entries.size %]
<div class="finance5-quickbar" data-f5-quickbar-collapsed="false">
  <button type="button" class="finance5-quickbar-toggle"
          aria-expanded="true" aria-controls="finance5-quickbar-items">
    <span class="visually-hidden">Schnellzugriff ein-/ausklappen</span>
  </button>
  <ul id="finance5-quickbar-items">
    [% FOR e = entries %]
    <li><a href="[% HTML.escape(e.href) %]" title="[% HTML.escape(e.name) %]"
           data-f5-id="[% HTML.escape(e.id) %]">[% HTML.escape(e.name) %]</a></li>
    [% END %]
  </ul>
</div>
[% END %]
```

- [ ] **Step 5: Layout einhängen**

In `SL/Layout/Finance5.pm` ergänzen:

```perl
use SL::Layout::Finance5::Quickbar;

sub static_javascripts {
  my ($self) = @_;
  return ($self->SUPER::static_javascripts, 'kivi.Finance5Quickbar.js');
}

sub init_sub_layouts {
  my ($self) = @_;

  my $subs = $self->SUPER::init_sub_layouts;

  # Direkt hinter CssMenu einfügen: erst Menü, dann Schnellzugriff.
  my $pos = 0;
  for my $i (0 .. $#$subs) {
    $pos = $i + 1 if ref $subs->[$i] eq 'SL::Layout::CssMenu';
  }

  splice @$subs, $pos, 0,
    SL::Layout::Finance5::Quickbar->new(ids => [ $self->quickbar_nodes ]);

  return $subs;
}
```

Grundlage, nachgeprüft: `SL::Layout::V3.pm:13-27` liefert die Liste der Unter-Layouts (`None, Top, CssMenu, ActionBar, Flash, Content`), und `SL::Layout::Base.pm:93` hängt deren `pre_content` in dieser Reihenfolge aneinander. Ein eigenes Unter-Layout ist deshalb der vorgesehene Weg — `pre_content` der ganzen Layout-Klasse zu überschreiben, würde Top und CssMenu verschwinden lassen.

- [ ] **Step 6: JS für Klappzustand schreiben**

`public/js/kivi.Finance5Quickbar.js`:

```js
/* Schnellzugriffsleiste: Zustand bleibt pro Browser über reload hinweg. */
(() => {
  'use strict';

  const KEY = 'finance5.quickbar.collapsed';
  const bar = document.querySelector('.finance5-quickbar');
  if (!bar) return;

  const button = bar.querySelector('.finance5-quickbar-toggle');
  const items  = bar.querySelector('#finance5-quickbar-items');

  const apply = collapsed => {
    bar.dataset.f5QuickbarCollapsed = String(collapsed);
    button.setAttribute('aria-expanded', String(!collapsed));
    items.hidden = collapsed;
  };

  apply(localStorage.getItem(KEY) === 'true');

  const toggle = () => {
    const collapsed = bar.dataset.f5QuickbarCollapsed !== 'true';
    apply(collapsed);
    localStorage.setItem(KEY, String(collapsed));
  };

  button.addEventListener('click', toggle);
  button.addEventListener('keydown', event => {
    if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); toggle(); }
  });
})();
```

- [ ] **Step 7: Test besteht**

```bash
perl -I. -Imodules/override t/layout/finance5_quickbar.t
```
Erwartet: `1..5`, fünf `ok`.

- [ ] **Step 8: Manuell prüfen, inklusive Tastatur**

Mit einem Benutzer, dem Rechte fehlen, anmelden. Erwartet: Kacheln fehlen ersatzlos (keine leere Hülle), Leiste klappt per Klick und per Leertaste, der Zustand überlebt einen Neuladen, und im ausgelagerten Zustand ist `items.hidden` gesetzt.

- [ ] **Step 9: Commit**

```bash
git add SL/Layout/Finance5.pm SL/Layout/Finance5 templates/public public/js/kivi.Finance5Quickbar.js \
        templates/design40_webpages/menu/finance5_quickbar.html t/layout/finance5_quickbar.t
git commit -m "Schnellzugriffsleiste aus Menü-Knoten rebuilden"
```

---

## Task 5: Responsiver Rahmen, Menü und Masken

Umfang wie entschieden: Rahmen, Menü und Masken. Tabellen bleiben inhaltlich breit und werden horizontal scrollbar. Breakpoints sind die vorhandenen aus `public/css/design40/less/responsive.less` (479/767/1023/1110) — keine neuen.

**Files:**
- Create: `public/css/design40/less/finance5/responsive.less`
- Modify: `public/css/design40/less/custom.less` (Import)
- Modify: `public/css/design40/less/finance5/theme.less` (Hautklasse am Rahmen anbringen)
- Create: `t/css/finance5_responsive.t`
- Modify: `templates/design40_webpages/menu/finance5_quickbar.html` (nur falls Schritt 4 eine fehlende Umschaltknopf-Markup zeigt)

**Interfaces:**
- Consumes: `.finance5-skin` (Task 1), `.finance5-quickbar` und `data-f5-quickbar-collapsed` (Task 4), `@f5-nav-width`, `@f5-content-max-width` (Task 1).
- Produces: die Klasse `.finance5-nav-toggle` (Menüknopf) und den Tabellen-Scroll über
  `:extend(.horizontal-scroll-wrapper)` auf Upstreams vorhandenen Wrapper. Eine eigene
  Klasse `.finance5-table-scroll` gibt es bewusst nicht mehr: keine Vorlage rendert sie,
  und Upstreams Wrapper ist der Mechanismus, der wirklich greift. Task 7 prüft beides.

- [ ] **Step 1: Fehlenden Test anlegen**

`t/css/finance5_responsive.t`:

```perl
#!/usr/bin/perl
use strict;
use utf8;
use FindBin;
use File::Spec;
use Test::More tests => 7;

my $root = File::Spec->catdir($FindBin::Bin, File::Spec->updir, File::Spec->updir);
my $less_dir = File::Spec->catdir($root, 'public', 'css', 'design40', 'less');

sub slurp {
  my ($p) = @_;
  return undef unless -f $p;
  open my $fh, '<:encoding(utf8)', $p or die "$p: $!";
  local $/;
  return <$fh>;
}

my $less  = slurp(File::Spec->catfile($less_dir, 'finance5', 'responsive.less'));
my $built = slurp(File::Spec->catfile($root, 'public', 'css', 'design40', 'style.css'));

my @breakpoints = $less =~ /\(max-width:\s*(\d+)px\)|\(min-width:\s*(\d+)px\)/g;
my %seen = map { $_ => 1 } grep { $_ } @breakpoints;

ok($seen{479},  'Breakpoint 479px vorhanden');
ok($seen{767},  'Breakpoint 767px vorhanden');
ok($seen{1023}, 'Breakpoint 1023px vorhanden');
like($less, qr/finance5-nav-toggle/,      'Menüknopf ist definiert');
like($less, qr/horizontal-scroll-wrapper/,
     'Tabellen-Scroll bleibt Upstreams Wrapper, kein zweiter Mechanismus');

# Gebautes CSS: index() statt like(), und ein Muster, das im Minifier wirklich
# so vorkommt. like() auf der 153 KB langen Einzelzeile würde im Fehlschlag
# die ganze Datei ausschütten.
ok(defined $built && index($built, '.finance5-skin .finance5-nav-toggle{') >= 0,
   'Menüknopf ist im gebauten CSS enthalten');

# Ohne Scripting muss der Umschaltknopf verschwinden: buttons.less:39-43 gibt
# jedem button display:inline-block und schlägt damit die UA-Regel für
# [hidden]. Diese Nadel belegt die Autor-Regel, die hidden wieder herstellt.
ok(defined $built
   && index($built, '.finance5-skin .finance5-quickbar-toggle[hidden]{display:none}') >= 0,
   'hidden-Umschaltknopf bleibt ohne Scripting unsichtbar');
```

- [ ] **Step 2: Scheitern bestätigen**

```bash
perl -I. t/css/finance5_responsive.t
```
Erwartet: FAIL, Datei existiert nicht.

- [ ] **Step 3: Responsive-Regeln schreiben**

`public/css/design40/less/finance5/responsive.less`:

```less
// Responsiver Rahmen für die Finance5-Oberfläche. Breakpoints wie
// responsive.less von Upstream; hier stehen nur die Regeln, die die
// Schnellzugriffsleiste, das Menü und die Masken betreffen.

// Breites Bild: Leiste und Inhalt nebeneinander.
.finance5-skin {
  .finance5-nav-toggle { display: none; }
}

@media screen and (max-width: 1023px) {
  .finance5-skin {
    #content, .mx-content { max-width: none; }
  }
}

@media screen and (max-width: 767px) {
  .finance5-skin {
    // Menü wird Überzug, umgeschlagen durch .finance5-nav-toggle.
    .finance5-nav-toggle {
      display: inline-block;
      background: @f5-primary;
      color: #fff;
      border: 0;
      padding: .4em .8em;
    }

    .finance5-quickbar[data-f5-quickbar-collapsed="false"] ul {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(9em, 1fr));
      gap: .3em;
    }

    // Masken einspaltig: Feldgruppen stapeln statt nebeneinander.
    form.mx-form .mx-field-group { display: block; }
    form.mx-form .mx-field-group > * { width: 100%; }
  }
}

@media screen and (max-width: 479px) {
  .finance5-skin {
    .finance5-quickbar[data-f5-quickbar-collapsed="false"] ul {
      grid-template-columns: 1fr;
    }
  }
}

// Tabellen bleiben breit und scrollen über Upstreams vorhandenen Wrapper
// .horizontal-scroll-wrapper (main.less:560, overflow-x: auto !important), den
// Upstream selbst in neun Vorlagen rendert. Keine eigene Klasse und kein
// :extend: beides wäre ein zweiter Mechanismus, der bei jedem Upstream-Change
// neu abzugleichen wäre, und eine eigene Klasse rendert ohnehin niemand.
// Der Test pinnt deshalb Upstreams kompilierte Regel, nicht eine eigene.

// Ohne Scripting bleibt der Umschaltknopf der Schnellzugriffsleiste sichtbar,
// weil buttons.less:39-43 dem button display:inline-block gibt und damit die
// UA-Regel für [hidden] schlägt. Ein Autor-Regel-Paar stellt hidden wieder her.
.finance5-skin .finance5-quickbar-toggle[hidden] { display: none; }
```

Die selectors `#content`, `.mx-content`, `.mx-form`, `.mx-field-group` vor dem Übernehmen gegenprüfen:
```bash
grep -rn "mx-field-group\|mx-form" templates/design40_webpages/ | head -5
grep -rn "id=\"content\"\|id='content'" templates/design40_webpages/ | head -3
```
Was es nicht gibt, wird durch den tatsächlich vorhandenen Selector ersetzt — ein Regelblock für eine Klasse, die niemand rendert, ist toter Code und fliegt raus.

- [ ] **Step 4: Menüknopf und Tabellenwrapper bereitstellen**

Der Knopf gehört in den Kopf. In `SL/Layout/Finance5.pm` den Kopfteil ergänzen (Template-Partial neu, Upstream-Template bleibt unangetastet):

```perl
sub nav_toggle_html {
  return qq|<button type="button" class="finance5-nav-toggle" |
       . qq|aria-expanded="false" aria-controls="menuv3">Menü</button>|;
}
```

Das Ziel `#menuv3` kommt aus `templates/design40_webpages/menu/menuv3.html:4`. Wo der Knopf landet, ist die einzige Stelle, an der dieses Planabschnitts Upstream-Markup berührt werden *könnte*: zuerst mit dem bestehenden Haken `pre_content` (Task 4) versuchen; reicht das nicht, ist eine eigene Kopfdatei unter `templates/design40_webpages/menu/` nötig und der Konflikt mit `SL/Layout/Top.pm:17` im Commit bewusst zu begründen.

Tabellen: `t/004template.t`-konform bleibt, wenn der Wrapper per CSS statt per Template erreicht wird. Bevorzugt deshalb zuerst prüfen, ob die bestehenden Tabellencontainer schon scrollen:
```bash
grep -rn "overflow" public/css/design40/less/tables.less | head -5
```
Ist dort schon etwas, die eigene Regel darauf aufbauen statt doppelt zu setzen.

- [ ] **Step 5: CSS bauen, Test besteht**

```bash
(cd public/css/design40/less && npx --yes -p less -p less-plugin-clean-css lessc --clean-css=--advanced style.less ../style.css)
PERL5LIB="$HOME/perl5/lib/perl5" perl -I. t/css/finance5_responsive.t
```
Erwartet: `1..7`, sieben `ok`.

Vor dem Bauen und nach dem Bauen jeweils den Nadeltext der gebauten Datei ansehen
(`grep -o '\.finance5-skin \.finance5-nav-toggle{[^}]*}' public/css/design40/style.css`).
Der Test prüft eine Zeichenkette aus der minifizierten Ausgabe; weicht der Minifier
ab, ist die Kette in `t/css/finance5_responsive.t` anzupassen — nicht die Regel in
`responsive.less` verbiegen, nur damit der Test grün wird.

- [ ] **Step 6: Geräteprüfung im Browser**

DevTools-Emulation bei 400, 600, 900 und 1400 Pixeln Breite. Erwartet: unter 767px erscheint der Menüknopf und die Leiste wird Raster; über 1023px ist sie waagerecht; breiten Tabellen scrollen horizontal, ohne dass die Seite selbst seitlich scrollt; Tastaturfokus bleibt sichtbar.

- [ ] **Step 7: Commit**

```bash
git add public/css/design40 t/css/finance5_responsive.t SL/Layout/Finance5.pm
git commit -m "Responsiver Rahmen, Menüüberzug und einspaltige Masken"
```

---

## Task 6: Jahres-Vorauswahl in Rechnungs- und Hauptbuchlisten

Der einzige funktional eingreifende Legacy-Commit, der das Benutzererlebnis direkt betrifft: `e745f1c82` (2016-02-12) setzte in den Rechnungs- und Hauptbuchübersichten das Jahr voraus, statt alle Belege zu zeigen. Die 2013er Umsetzung kann nicht übernommen werden — die betroffenen Templates und Controller haben andere Namen.

**Files:**
- Create: `SL/Helper/Finance5.pm` — ein Helfer für beide Listen, kein zweites Mechanismus.
  Die Legacy-Scripts teilen sich das Paket `main` und laden einander
  (`bin/mozilla/io.pl:1178`), zwei gleichnamige Helfer mit verschiedenen Feldnamen wären ein
  Last-Write-Wins gewesen.
- Modify: `bin/mozilla/ar.pl` — die Rechnungsliste liegt dort, nicht in
  `SL/Controller/Invoice.pm`: der Controller hat keinen Listen-Action, Liste ist
  `bin/mozilla/ar.pl:1114` (`sub ar_transactions` → `SL::AR.pm:653`, Felder
  `transdatefrom`/`transdateto`).
- Modify: `bin/mozilla/gl.pl` — `SL/Controller/GLTransaction.pm` existiert nicht, und
  `reports_list_transactions` führt auf `SL/Controller/ListTransactions.pm`
  (Kontenübersichten, `CA->all_transactions`). Das Hauptbuchjournal ist der Knoten
  `general_ledger_reports_journal` (`gl.pl?action=search`), Suche in `bin/mozilla/gl.pl:438`
  (`sub generate_report` → `SL/GL.pm:301`, Felder `datefrom`/`dateto`).
- Create: `t/controllers/finance5_year_preselect.t`

Warum nicht in den Modelle `SL/AR.pm`/`SL/GL.pm`: `SL::AR::ar_transactions` ruft auch
`bin/mozilla/cp.pl:196`, um im Zahlungsverkehr eine Rechnung über ihre Nummer zu finden. Ein
Jahresfilter im Modell fände ältere Belege still nicht mehr.

**Interfaces:**
- Consumes: Menü-IDs (Task 3).
- Produces: die Datumsfelder der beiden Listen — `transdatefrom`/`transdateto` in der
  Rechnungsliste, `datefrom`/`dateto` im Journal —, die im ersten Aufruf einer Liste auf den
  1. Januar bis 31. Dezember des laufenden Jahres stehen, und zwar im **Format des Benutzers**,
  weil sie denselben Weg nehmen wie eine abgeschickte Maske (`$locale->date` für die Kopfzeile,
  SQL-Vergleich mit `DateStyle`; aus `2026-01-01` würde bei `dd.mm.yy` ein „2026. Januar 2001").

- [ ] **Step 1: Verhalten der alten Version festhalten**

```bash
git show e745f1c82 --stat
git show e745f1c82 | head -60
```
Erwartet: fünf Dateien, 89 Zeilen. Die Stellen markieren, die später in der neuen Fassung das Pendant sein müssen — ohne sie zu kopieren.

- [ ] **Step 2: Fehlenden Test anlegen**

`t/controllers/finance5_year_preselect.t`:

```perl
#!/usr/bin/perl
use strict;
use utf8;
use Test::More tests => 3;

use lib 't';
use Support::TestSetup;

Support::TestSetup::login();

require SL::Controller::Invoice;

my ($year) = (localtime)[5] + 1900;

# Ohne Datum im Request: laufendes Jahr.
my %params;
SL::Controller::Invoice::_preselect_year(\%params);
is($params{transdatefrom}, "$year-01-01", 'Anfang des laufenden Jahres gesetzt');
is($params{transdateto},   "$year-12-31", 'Ende des laufenden Jahres gesetzt');

# Bereits gesetzte Werte dürfen nicht überschrieben werden.
my %given = (transdatefrom => '2020-03-01', transdateto => '2020-03-31');
SL::Controller::Invoice::_preselect_year(\%given);
is($given{transdatefrom}, '2020-03-01', 'vorgegebener Anfang bleibt');
```

- [ ] **Step 3: Scheitern bestätigen**

```bash
perl -I. -Imodules/override t/controllers/finance5_year_preselect.t
```
Erwartet: FAIL — `_preselect_year` existiert nicht.

- [ ] **Step 4: Voraussetzung implementieren**

In `SL/Controller/Invoice.pm`:

```perl
# Jahresvorauswahl für die Liste: ohne Datum im Request das laufende Jahr.
sub _preselect_year {
  my ($params) = @_;

  my $year = (localtime)[5] + 1900;
  $params->{transdatefrom} ||= "$year-01-01";
  $params->{transdateto}   ||= "$year-12-31";

  return;
}
```

Aufruf dort, wo die Listenfilter aus dem Request gebaut werden — die Stelle vorher suchen:
```bash
grep -n "transdatefrom" SL/Controller/Invoice.pm | head -10
```
An genau der Zeile, an der der Filter in die Suche geht, `_preselect_year` einschieben. Dasselbe Muster für den Hauptbuch-Controller.

Umgesetzt (f7e2cac65) mit drei Abweichungen, die alle aus dem Quelltext folgen: der Helfer heißt
`SL::Helper::Finance5::preselect_year` und nimmt die Feldnamen als Argumente (`from`/`to`), weil
die Liste nicht in `SL/Controller/Invoice.pm` liegt und das Journal ein anderes Paar führt; die
Werte kommen aus `DateTime->...->to_kivitendo` statt als ISO-Zeichenkette; und die Aufrufe sitzen
in `bin/mozilla/ar.pl:1129` bzw. `bin/mozilla/gl.pl:471`, direkt vor dem Modellaufruf.

- [ ] **Step 5: Test besteht**

```bash
perl -I. -Imodules/override t/controllers/finance5_year_preselect.t
```
Erwartet: vier `ok`, `Result: PASS`.

- [ ] **Step 6: Listen prüfen**

Rechnungsliste und Hauptbuchliste öffnen. Erwartet: Datumsfelder sind mit dem laufenden Jahr vorbelegt, ein vorher gemerkter Filter (Lesezeichen mit Datum) wird nicht überschrieben, und ein Klick auf „alle" zeigt weiterhin den ganzen Bestand.

- [ ] **Step 7: Commit**

```bash
git add SL/Controller/Invoice.pm SL/Controller/<Hauptbuch-Controller>.pm t/controllers/finance5_year_preselect.t
git commit -m "Listen: Jahresvorauswahl aus dem Legacy-Zweig wiederherstellen"
```

---

## Task 7: Abnahme gegen die alte Oberfläche und Fortschreibung der Doku

### Offene Punkte aus Task 6, die hier entschieden werden müssen

Drei bewusste Auslassungen von Task 6 stehen nicht im Code, sondern hier, weil sie
eine Abwägung zwischen Upstream-Dateien und Funktionsumfang sind:

1. **Die Suchmasken-Felder bleiben leer.** Die Vorauswahl wirkt in Listenkopf und
   Filter, aber `ar/search.html` und `gl/search.html` zeigen leere Datumsfelder, weil
   `SL/Presenter/Tag.pm:614` (`date_tag`) den Wert nur als Argument annimmt, nicht aus
   `$::form`. Vorbelegen hieße: zwei weitere Upstream-Templates plus ein Aufruf in
   `sub search`. Bewusst nicht getan; Entscheidung für die Abnahme offen.
2. **Kein Jahresdropdown wie 2013.** „Alle Belege" heißt jetzt: einen weiten Bereich
   setzen. Ein echter „alle"-Schalter wäre eine eigene Stil-/Cookie-Aufgabe und kein
   Listenfilter.
3. **Die Eingangsrechnungsliste (`ap.pl`) bleibt unvoreingestellt.** Der Brief nannte
   nur Rechnungs- und Hauptbuchliste; die Asymmetrie ist gewollt und gehört benannt,
   nicht stillschweigend erweitert.

Der Plan gilt als erfüllt, wenn ein Anwender die neue Oberfläche an den Stellen wiedererkennt, die 2013 wichtig waren: Kopfzeile, Schnellzugriff, elf Menüebenen, Maskenaufbau, Verhalten auf dem Handy.

**Files:**
- Create: `doc/finance5-abnahme.md`
- Modify: `AGENTS.md` (Abschnitt „Stand der Portierung")

**Interfaces:**
- Consumes: alles Vorherige.
- Produces: eine Abnahmelist, die ein späterer Mensch oder Agent ohne diesen Plan abarbeiten kann.

- [ ] **Step 1: Referenzstand der alten Oberfläche sichern**

Solange der Legacy-Zweig lesbar ist, die Vergleichsbilder erzeugen — Screenshots werden **nicht** committet, sie zeigen echte Mandantendaten:

```bash
mkdir -p /tmp/f5-abnahme
git show f5/legacy-2018.4.80:menus/erp.ini > /tmp/f5-abnahme/menu.ini
git show f5/legacy-2018.4.80:SL/Layout/Finance5.pm > /tmp/f5-abnahme/layout.pm
```
Erwartet: zwei Dateien in `/tmp/f5-abnahme`. Bildschirmvergleiche nur gegen eine lokale Instanz ohne Echtdaten.

- [ ] **Step 2: Abnahmelist schreiben**

`doc/finance5-abnahme.md`:

```markdown
# Abnahme Finance5-Oberfläche

Prüfen, ohne diese Liste zu überschreiben. Jede Zeile mit ja/nein und Datum.

| # | Prüfpunkt | Erwartung |
|---|-----------|-----------|
| 1 | Top-Menüs | elf Menüs in Reihenfolge Stammdaten, Verkauf, Einkauf, Lager, Finanzbuchhaltung, Zahlungsverkehr, Berichte, Druck, Produktivität, System, Programm |
| 2 | Schnellzugriff | neun Kacheln, deutsche Bezeichnungen, Klick führt auf dieselbe Liste wie 2013 |
| 3 | Schnellzugriff ohne Recht | Kachel fehlt ersatzlos |
| 4 | Klappzustand | bleibt nach Neuladen erhalten, Tastaturbedienbar |
| 5 | Rechnungsliste | laufendes Jahr vorausgewählt |
| 6 | Hauptbuchliste | laufendes Jahr vorausgewählt |
| 7 | Tabelle 1200px breit | scrollt horizontal, Seite scrollt nicht seitlich |
| 8 | 400px breit | Menüknopf sichtbar, Leiste einspaltig, Maske einspaltig |
| 9 | Druck eines Belegs | unverändert gegenüber vor diesem Plan |
| 10 | ZUGFeRD-Export einer 0%-Rechnung | BG-23 mit genau einem Eintrag Kategorie Z |
| 11 | Upstream-Merge | git merge upstream/master ohne Konflikt in finance5-Eigendateien |
```

Zeile 9 und 10 sind die Regressionssicherung für die Arbeiten, die vor diesem Plan erledigt wurden.

- [ ] **Step 3: Alle Testsuiten laufen lassen**

```bash
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/css/*.t t/layout/*.t t/menu/*.t t/controllers/finance5_year_preselect.t
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/db_helper/price_tax_calculator.t t/db_helper/zugferd_data.t
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/000setup_database.t
PERL5LIB="$HOME/perl5/lib/perl5" perl t/test.pl t/001compile.t t/004template.t
```
Jede Zeile trägt den Präfix einzeln — ein `export` in einer Zeile wirkt in der nächsten
nicht, wenn die Blöcke als getrennte Aufrufe laufen. Vor `t/001compile.t` steht der
Setup-Lauf, weil einzeln aufgerufene Suiten das Setup sonst weglassen und
zustandsbehaftete Suiten dann umfallen.
Erwartet: `Result: PASS` in jeder Zeile. Verzeichnisse als Argument funktionieren **nicht** —
`perl t/test.pl t/css` bricht mit Exit 21, weil TAP::Harness das Verzeichnis als Datei
auszuführen versucht. Immer Glob-Form benutzen.

Zustand beachten: ein einzelner Lauf ohne `t/000setup_database.t` zuvor kann nach
vorangegangenen Läufen scheitern (etwa `t/secrets.t` mit doppeltem Schlüsselwert).
Im Zweifel erst das Setup laufen lassen und erneut prüfen, bevor ein Fehlschlag
einem Task angelastet wird.

- [ ] **Step 4: Daten- und Konfliktprüfung vor dem Push**

```bash
git grep -I -E -e "Think5" -e "DE[0-9]{9,}" HEAD -- templates users
git diff --name-only upstream/master HEAD | grep -v "^templates/print\|^f5-images\|^public/css/design40\|^public/js/kivi.Finance5\|^menus/user/70\|^t/\|^doc/\|^docs/\|^AGENTS.md\|^README.md\|^LICENSE\|^templates/.gitignore\|^templates/design40_webpages/menu/finance5_quickbar.html\|^templates/design40_webpages/am/config.html\|^templates/design40_webpages/admin/edit_user.html\|^locale/\|^SL/Layout/Finance5\|^SL/Dispatcher.pm\|^SL/Layout/Dispatcher.pm\|^SL/DB/Helper/PriceTaxCalculator.pm\|^SL/Helper/UNECERecommendation20.pm\|^SL/Helper/Finance5.pm\|^SL/Controller/\|^SL/Template/\|^bin/mozilla/ar\.pl$\|^bin/mozilla/gl\.pl$"
```
Erwartet: der erste Befehl liefert die in `AGENTS.md` hinterlegte Grundlinie von 13 Treffern — nicht null, und nicht mehr. Ein neuer Treffer außerhalb dieser Liste ist ein Alarm und vor jedem Push aufzuklären. Der zweite Befehl muss leer sein: jede berührte Upstream-Datei steht in der Erlaubnisliste, und was nicht drin ist, braucht einen eigenen begründeten Commit.

Zur Erlaubnisliste: `SL/Template/LaTeX.pm`, `SL/Template/OpenDocument.pm` und
`SL/Template/Simple.pm` stammen nicht aus diesem Plan, sondern aus dem parallelen
Commit `99244c595` (escaptes HTML-Markup in Langtexten), der vor Planbeginn auf
`master` landete. Sie bleiben in der Liste, sind aber kein GUI-Bestandteil und
gehören in den Upstream-PR-Kandidaten, nicht in die Abnahme dieses Plans.

`bin/mozilla/ar.pl` und `bin/mozilla/gl.pl` kommen aus Task 6: die Rechnungsliste und das
Hauptbuchjournal liegen in diesen Legacy-Scripts, nicht in `SL/Controller/` — die dortigen
Controller haben keinen Listen-Action bzw. existieren nicht. Jede der beiden Dateien trägt eine
`use`-Zeile und einen Aufruf an der Stelle, wo die Request-Parameter in die Suche gehen
(`bin/mozilla/ar.pl:1129`, `bin/mozilla/gl.pl:471`), sonst nichts. Weil die Modelle
(`SL/AR.pm`, `SL/GL.pm`) von weiteren Seiten benutzt werden — `bin/mozilla/cp.pl:196` sucht dort
Rechnungen über ihre Nummer —, war die Liste der richtige Ort und nicht das Modell.
`SL/Helper/Finance5.pm` ist die gemeinsame Voraussetzung beider Aufrufe und eine neue Datei
dieses Zweigs, keine geänderte Upstream-Datei.

- [ ] **Step 5: Portierungsstand fortschreiben**

`AGENTS.md`, Abschnitt „Stand der Portierung": die Tasks 1 bis 6 als erledigt eintragen, im Menü-Table die Einträge `e745f1c82` (Jahresfilter) auf „übernommen" setzen und die noch offenen (`a6d99dcd4` Dinance5-Bilanz, `12868dc3f`/`d12d8981c` Menüpunkte, `5942c8e78` Prototyping) unverändert lassen.

- [ ] **Step 6: Commit**

```bash
git add doc/finance5-abnahme.md AGENTS.md
git commit -m "Abnahmelist für die Finance5-Oberfläche und Portierungsstand"
```

---

## Selbstprüfung dieses Plans

**Abdeckung der Vorgaben:** Technik-Ablage 1+ ist Task 1 und 2; Navigationsebenen sind Task 3; die eigene Schnellzugriffsleiste ist Task 4; Responsive für Rahmen, Menü und Masken ist Task 5; Testbasis zuerst ist Task 0; Abnahme ist Task 7. Nicht enthalten und bewusst draußen: `a6d99dcd4` (Dinance5-Bilanz), `5942c8e78` (Prototyping), `6f4e74ba4` (Startskripte) — sie sind keine Oberflächenarbeit. Wer die Bilanz-Funktion im alten Look erwartet, braucht einen eigenen Plan.

**Platzhalter:** eine Stelle ist bewusst kein fertiger Wert, sondern ein Prüfschritt mit Befehl und Entscheidungsregel, weil sie von Upstream-Daten abhängt, die sich mit jedem Merge ändern können: vorhandene Overlay-Regeln in `tables.less` (Task 5 Schritt 4). Der Schritt nennt den Befehl und was in jedem der beiden Ergebnisse zu tun ist.

Drei ursprünglich offene Punkte sind inzwischen nachgeprüft und als Tatsache in den Plan eingearbeitet: `SL::Menu` rechnet `->{visible}` selbst (Zeile 266), ein `visible:` in der YAML wirkt nicht — Task 3 nutzt deshalb `access:`. `href_for_node` und `name_for_node` sind Objektmethoden (Zeile 221, 238) — Task 4 übergibt die Menüinstanz. `render_template` gibt es in `SL::Layout::Base` nicht; der Weg läuft über `presenter` (Zeile 220) wie in `SL/Layout/CssMenu.pm:11`, und die Leiste wird als Unter-Layout in `init_sub_layouts` eingefügt, weil `SL::Layout::Base.pm:93` die Beiträge der Unter-Layouts verkettet.

**Namenskonsistenz:** `@f5-*` (Task 1) wird in Task 2 Schritt 5, Task 5 Schritt 3 benutzt; `.finance5-skin` (Task 1) in Task 2, 4, 5; `quickbar_nodes` (Task 2) in Task 3 Schritt 3 und Task 4 Schritt 5; `.finance5-nav-toggle` (Task 5) und der `:extend(.horizontal-scroll-wrapper)`-Mechanismus in Task 7 als Abnahmepunkte. Die neun IDs in `SL/Layout/Finance5.pm` (Task 2, Stand nach der Task-4-Fixrunde) sind identisch mit denen in Task 3 und Task 4.
