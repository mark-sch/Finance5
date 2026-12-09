#!/usr/bin/perl
use strict;
use utf8;
use FindBin;
use File::Spec;
use Test::More tests => 25;

# Responsiver Rahmen, Menü und Masken (Task 5). Geprüft wird zweierlei: die
# LESS-Datei mit ihren Breakpoints und Selektoren, und — nach dem Vorgang aus
# public/css/design40/less/finance5/README.md — dieselben Regeln in den
# Bytes der gebauten style.css. Ein nicht nachgebauter Stand fällt damit aus.

my $root = File::Spec->catdir($FindBin::Bin, File::Spec->updir, File::Spec->updir);
my $less_dir = File::Spec->catdir($root, 'public', 'css', 'design40', 'less');

sub slurp {
  my ($p) = @_;
  return undef unless -f $p;
  open my $fh, '<:encoding(utf8)', $p or die "$p: $!";
  local $/;
  return <$fh>;
}

# '' statt undef: im ersten Lauf fehlt die Quelle noch, und auch, wenn jemand
# die Datei löscht. Ohne Ersatzwert schüttet jeder Match "Use of uninitialized
# value" in die Testausgabe; grün werden die Prüfungen dadurch nicht, sie fallen
# nur sauber auf.
my $less   = slurp(File::Spec->catfile($less_dir, 'finance5', 'responsive.less')) // '';
my $theme  = slurp(File::Spec->catfile($less_dir, 'finance5', 'theme.less')) // '';
my $rahmen = slurp(File::Spec->catfile($less_dir, 'finance5', 'finance5.less')) // '';
my $built  = slurp(File::Spec->catfile($root, 'public', 'css', 'design40', 'style.css'));

# Kommentare sind Begründung, nicht Regel: sie nennen die verworfenen Namen
# gerade eben doch. Diese Datei entfernt sie vor jeder Musterprüfung.
sub ohne_kommentare {
  my ($text) = @_;
  $text =~ s{//[^\n]*}{}g;
  return $text;
}

# Inhalt einer @media-Stufe aus dem LESS-Quelltext, von der öffnenden Klammer
# der Bedingung bis zu ihrer Gegenklammer. Ein Regex wäre zu eng: die Stufen
# enthalten selbst geschweifte Klammern, und die 479er-Stufe ist inzwischen leer
# bis auf eine Begründung — eine Nadel auf die gebaute Datei allein könnte die
# Stapelung also nicht von der richtigen Stufe verlangen.
sub stufe {
  my ($breite) = @_;
  my $anfang = index($less, '(max-width: ' . $breite . 'px)');
  return undef if $anfang < 0;
  my $klammer = index($less, '{', $anfang);
  return undef if $klammer < 0;
  my $tiefe = 0;
  for (my $i = $klammer; $i < length $less; $i++) {
    my $zeichen = substr $less, $i, 1;
    $tiefe++ if $zeichen eq '{';
    if ($zeichen eq '}') {
      $tiefe--;
      return substr($less, $klammer + 1, $i - $klammer - 1) if $tiefe == 0;
    }
  }
  return undef;
}

my @breakpoints = $less =~ /\(max-width:\s*(\d+)px\)|\(min-width:\s*(\d+)px\)/g;
my %seen = map { $_ => 1 } grep { $_ } @breakpoints;

ok($seen{479},  'Breakpoint 479px vorhanden');
ok($seen{767},  'Breakpoint 767px vorhanden');
ok($seen{1023}, 'Breakpoint 1023px vorhanden');
like($less, qr/finance5-nav-toggle/, 'Menüknopf ist definiert');

# Die Kopfzeilen-Stapelung gehört in die 767er-Stufe und nicht in die
# 479er-Stufe: im Band 480–767 war .layout-headline sonst ein flex-Container,
# in dem die Leiste neben der Überschrift schrumpfte — gemessen am Stand vor
# diesem Fix: Überschrift auf Breite null, Leiste beschnitten. Eine Nadel auf
# die gebaute Datei würde diese Prüfung nicht hergeben, weil die 479er-Stufe
# dieselbe Kette liefert.
my $stufe_767 = ohne_kommentare(stufe(767) // '');
like($stufe_767, qr/\.layout-headline\s*\{\s*display\s*:\s*block\b/,
   'die Kopfzeilen-Stapelung steht in der 767er-Stufe, nicht nur in der 479er');

# Das trennbare Kachelwort gehört in die 767er-Stufe. Dort sind die Spuren am
# schmalsten (134px bis 164px), während das längste Wort der Leiste 166px misst
# („Rechnungen, Gutschriften & Debitorenbuchungen" aus dem Menü) — ohne Trennung
# überstand es die Spur und schob die Seite seitlich: Dokument 509 bei 500px,
# 497 bei 480px, und in 550px bis 767px 23px bis 39px weit in die Nachbar-Kachel
# hinein. Am Grundzustand darf die Anweisung nicht stehen: gemessen trennte sie
# dort auch bei 900px die vierte Zeile 10px breit ab, obwohl die Spur dort
# 177px misst. Wie bei der Kopfzeilen-Stapelung kann eine Nadel auf den
# gebauten Stand die Stufe nicht belegen — beide liefern dieselbe Kette.
like($stufe_767,
     qr/\.finance5-quickbar\[data-f5-quickbar-collapsed="false"\]\s+ul\s*>\s*li\s*>\s*a\s*\{[^}]*\boverflow-wrap\s*:\s*break-word\b/,
   'die Kachel trennt ihr längstes Wort in der 767er-Stufe');

# Dasselbe Mittel gegen den Beschnitt der Combobox-Listen: die Kapsel auf voller
# Zeile. clear fehlt zu lassen wäre kein Fehler im gebauten CSS, aber einer im
# Browser — die Kapseln lägen deckungsgleich.
like($stufe_767,
     qr/\.layout-actionbar\s*>\s*div\.layout-actionbar-combobox\s*\{[^}]*\bfloat\s*:\s*none\b[^}]*\bclear\s*:\s*both\b/,
   'Comboboxen bekommen in der 767er-Stufe eine ganze, freigeräumte Zeile');

# Nur die vier Breakpoints, die Upstream in responsive.less:9,16,66,117 selbst
# benutzt (479, 767, 1023, 1110). Ein eigener Wert wäre eine fünfte Stufe, die
# niemand pflegt.
my @fremde = sort grep { !/^(?:479|767|1023|1110)$/ } keys %seen;
is_deeply(\@fremde, [], 'keine eigenen Breakpoints erfunden');

# Selektoren, die niemand rendert, sind toter Code. Nachgeprüft am Baum:
#   grep -hoE 'mx-[A-Za-z0-9][-A-Za-z0-9_]*' templates/design40_webpages/ SL public/js  → 0
# Die mx-Namen sind Upstream-Mischungen (mixins.less:57 .mx-thead-th, aufgerufen
# als .mx-thead-th() in tables.less:303,693,809); als Klasse setzt sie niemand.
#
# Das Muster fängt jeden mx-*-Namen, nicht nur die drei, die einmal durchgefallen
# sind — auch Namen mit Ziffern und Großbuchstaben wie `mx-h3-caption`, die ein
# Muster `[a-z][a-z-]*` durchgelassen hätte. Sonst setzt jemand die nächste
# Mischung als Selektor, und der Wächter schweigt, während sein Kommentar
# Vollständigkeit behauptet.
my @tote = ohne_kommentare($less . $theme . $rahmen) =~ /\bmx-[A-Za-z0-9][-A-Za-z0-9_]*/g;
# is_deeply statt unlike: ein Treffer wird als Liste der Fundstellen ausgegeben,
# nicht als die drei Dateien.
is_deeply(\@tote, [],
   'die nicht gerenderten mx-*-Selektoren stehen in keiner Finance5-Regel');

# .finance5-table-scroll war als Tabellenwrapper gedacht und ist weg: keine
# Vorlage, kein Perl und kein Skript rendert die Klasse. Tabellen scrollen über
# Upstreams .horizontal-scroll-wrapper (main.less:561), das unten mit eigener
# Nadel belegt ist. Der Name bleibt hier verboten, damit er nicht als zweite
# Spur einer zweiten Scrollmethode zurückkehrt.
my @ohne_nutzer = ohne_kommentare($less . $theme . $rahmen) =~ /\bfinance5-table-scroll\b/g;
is_deeply(\@ohne_nutzer, [],
   'ohne Nutzer gibt es keine eigene Tabellenklasse in den Finance5-Regeln');

# ---------------------------------------------------------------------------
# Gebautes CSS
# ---------------------------------------------------------------------------
# index() statt like(): like() auf der 155 KB langen Einzelzeile würde im
# Fehlschlag die ganze Datei ausschütten. Die Ketten sind aus den Bytes des
# Minifiers abgetippt, nicht aus dem LESS geraten.

# Wörtlich die Grundzustands-Regel. Die 767er-Stufe enthält dieselbe Vorsilbe
# mit display:inline-block; eine Nadel, die nur «.finance5-skin
# .finance5-nav-toggle{» sucht, traf beide und blieb grün, wenn die
# Grundzustands-Regel gelöscht wird — der Knopf wäre dann auf dem breiten Bild
# sichtbar, weil buttons.less:39-43 jedem button display:inline-block gibt.
ok(defined $built && index($built, '.finance5-skin .finance5-nav-toggle{display:none}') >= 0,
   'Menüknopf ist im gebauten CSS auf breiten Bildern verborgen');

# Ohne Scripting muss der Umschaltknopf verschwinden: buttons.less:39-43 gibt
# jedem button display:inline-block und schlägt damit die UA-Regel für
# [hidden]. Diese Nadel belegt die Autor-Regel, die hidden wieder herstellt.
ok(defined $built
   && index($built, '.finance5-skin .finance5-quickbar-toggle[hidden]{display:none}') >= 0,
   'hidden-Umschaltknopf bleibt ohne Scripting unsichtbar');

# Die einspaltigen Masken müssen im gebauten CSS stehen, sonst ist der
# wichtigste Task-Bestandteil nur Quelltext. Der #content-Anker ist kein Schmuck:
# scaffolding.less:142 (body #content .wrapper > .col) und lists.less:112
# (div.list.col) setzen float:left ebenfalls über eine ID, und ohne ID in
# diesem Selektor blieb die Regel im Browser wirkungslos — gemessen, indem die
# Maskenspalten bei 600px Breite unverändert nebeneinander standen.
ok(defined $built
   && index($built, '.finance5-skin #content .wrapper .col{float:none;width:auto}') >= 0,
   'Masken-Spalten sind im gebauten CSS eingeschnürt');

# Task 4 klappt die Leiste über items.hidden. Eine Autor-Regel, die display
# auf die Liste setzt, ohne an data-f5-quickbar-collapsed="false" gebunden zu
# sein, gewinnt gegen die UA-Regel [hidden]{display:none} und lässt die Liste
# trotz Klappzustand stehen. Geprüft wird der gebaute Stand, nicht der LESS-
# quelltext: nur dort zählt, was der Browser liest. Der Minifier liefert die
# Regeln als einzelne Zeile, Selector und Block durch geschweifte Klammern
# getrennt — die Klammern der @media-Blöcke bleiben außen vor, weil ein
# Selector selbst keine Klammer enthält.
my @ohne_guard;
while (($built // '') =~ m/([^{}]+)\{([^{}]*)\}/g) {
  my ($waehler, $block) = ($1, $2);
  # .finance5-quickbar allein trifft auch .finance5-quickbar-toggle — dessen
  # hidden-Regel ist der Gegenstand der Prüfung oben, nicht dieser hier.
  next unless $waehler =~ /\.finance5-quickbar(?![\w-])/
           && $block =~ /(?:^|;)\s*display\s*:/;
  push @ohne_guard, $waehler unless $waehler =~ /data-f5-quickbar-collapsed/;
}
is_deeply(\@ohne_guard, [],
  'jede display-Regel der Leiste ist an das Zustand-Attribut gebunden');

# Die drei neuen Ketten aus dem gebauten Stand (Review-Fund Important 1).
ok(defined $built && index($built, '.finance5-skin .layout-headline{display:block}') >= 0,
   'die Kopfzeilen-Stapelung ist im gebauten CSS enthalten');

ok(defined $built
   && index($built, '.finance5-skin .layout-actionbar{flex-shrink:1;height:auto;display:flow-root}') >= 0,
   'die Aktionsleiste schießt ihre Floats ohne Beschnitt ein');

ok(defined $built
   && index($built, '.finance5-skin .layout-actionbar>div.layout-actionbar-combobox{float:none;clear:both;width:auto}') >= 0,
   'die Combobox-Zeile ist im gebauten CSS enthalten');

# Worttrennung der Kachel im gebauten Stand (die andere Hälfte derselben
# Prüfung: die strukturelle oben belegt die Stufe, diese belegt die Bytes).
# Fällt sie aus, während die strukturelle grün bleibt, wurde nach der LESS-
# Änderung nicht gebaut.
ok(defined $built
   && index($built, '.finance5-skin .finance5-quickbar[data-f5-quickbar-collapsed=false] ul>li>a{overflow-wrap:break-word}') >= 0,
   'die Kacheltrennung steht im gebauten CSS');

# Und die Gegenseite: die Grundzustands-Kette der Kachel darf *ohne* die
# Trennung gebaut sein. Wer die Anweisung in den Grundzustand zieht, verliert
# diese Nadel — und bekommt ein gebrochenes Wort auf dem breiten Bild: bei
# 900px trennte die Anweisung dort eine vierte Zeile von 10px ab, obwohl das
# Wort innerhalb des Kachelrands blieb (3px Platz bis an den Rand, gemessen).
ok(defined $built
   && index($built, '.finance5-skin .finance5-quickbar[data-f5-quickbar-collapsed=false] ul>li>a{display:block;padding:.2em .5em}') >= 0,
   'die Kachel-Grundregel trennt keine Worte auf breiten Bildern');

# Die Spezifitätsfalle: die kurze Form (.finance5-skin .layout-actionbar
# div.layout-actionbar-combobox-head) verliert gegen Upstream
# (menu_actionbar.less:143 mit zwei div-Stufen) und war im Browser wirkungslos —
# gemessen blieb float: right stehen und die Kapsel hatte Höhe null. Die Nadel
# hält die lange Kette, nicht bloß float:none irgendwo.
ok(defined $built
   && index($built, '.finance5-skin .layout-actionbar div.layout-actionbar-combobox div.layout-actionbar-combobox-head,.finance5-skin .layout-actionbar div.layout-actionbar-combobox div.layout-actionbar-combobox-list{float:none}') >= 0,
   'Knopf und Liste der Combobox lösen im gebauten CSS von float');

# Kein overflow:hidden mehr an der Aktionsleiste — die Kette oben prüft die
# neue Regel, diese prüft das Verschwinden der alten. Wer overflow:hidden
# zurückholt, bekommt hier einen Ausfall, nicht nur einen anderen Wert.
my @beschnitt;
while (($built // '') =~ m/([^{}]+)\{([^{}]*)\}/g) {
  my ($waehler, $block) = ($1, $2);
  # Nur Regeln, deren *Gegenstand* die Leiste ist: .layout-actionbar am Ende des
  # Selektors. Die Vorsilbe allein traf auch Upstream
  # (.layout-actionbar div.layout-actionbar-combobox-list), und dessen
  # overflow:hidden gehört zur Upstream-Combobox, nicht zur Leiste.
  next unless grep { /\.layout-actionbar(?![\w-])\s*\z/ } split /,/, $waehler;
  push @beschnitt, $waehler if $block =~ /(?:^|;)\s*overflow(?:-x)?\s*:/;
}
is_deeply(\@beschnitt, [],
   'keine Regel der Aktionsleiste beschnitt ihren Inhalt');

# Der Zustandsmarker ist die einzige Verabredung zwischen
# public/js/kivi.Finance5Nav.js und dieser LESS-Datei. Fällt er weg oder wird
# er umbenannt, schaltet der Knopf ins Leere und kein anderer Test fiele aus.
ok(defined $built
   && index($built, '.finance5-skin[data-f5-nav-collapsed=true] #menuv3{display:none}') >= 0,
   'das Zugeklappt-Attribut versteckt das Menü im gebauten CSS');

# Fokus beider Umschaltknöpfe. Upstream färbt button[type=button]:focus grün
# (buttons.less:120ff); ohne diese Regel wäre der Fokus des Menüknopfs ein
# grüner Fleck im Navigationsblau.
ok(defined $built
   && index($built, '.finance5-skin .finance5-nav-toggle:focus,.finance5-skin .finance5-quickbar-toggle:focus{outline:2px solid #1b3f77;outline-offset:2px;background-color:#122a51;color:#fff}') >= 0,
   'Tastaturfokus beider Knöpfe ist im gebauten CSS geregelt');

# Tabellen scrollen über Upstreams eigene Regel — die Nadel hält sie, weil die
# Finance5-Klasse ohne Nutzer weggefallen ist. Fällt sie aus, ist entweder die
# Upstream-Regel nicht mehr gebaut oder der Build vergessen.
ok(defined $built
   && index($built, '.horizontal-scroll-wrapper{overflow-x:auto!important}') >= 0,
   'Upstreams Tabellen-Scrollcontainer steht im gebauten CSS');

# Und die andre Seite desselben Beweises: die gestrichene tote Regel darf auch
# im gebauten Stand nicht mehr stehen. Fällt diese Prüfung aus, wurde nach der
# Löschung von theme.less nicht neu gebaut.
ok(defined $built && index($built, '.finance5-skin .mx-thead-th') < 0,
   'die gestrichene mx-thead-th-Regel steht auch im gebauten CSS nicht mehr');
