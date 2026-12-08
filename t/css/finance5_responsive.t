#!/usr/bin/perl
use strict;
use utf8;
use FindBin;
use File::Spec;
use Test::More tests => 14;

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
my $less  = slurp(File::Spec->catfile($less_dir, 'finance5', 'responsive.less')) // '';
my $theme = slurp(File::Spec->catfile($less_dir, 'finance5', 'theme.less')) // '';
my $built = slurp(File::Spec->catfile($root, 'public', 'css', 'design40', 'style.css'));

my @breakpoints = $less =~ /\(max-width:\s*(\d+)px\)|\(min-width:\s*(\d+)px\)/g;
my %seen = map { $_ => 1 } grep { $_ } @breakpoints;

ok($seen{479},  'Breakpoint 479px vorhanden');
ok($seen{767},  'Breakpoint 767px vorhanden');
ok($seen{1023}, 'Breakpoint 1023px vorhanden');
like($less, qr/finance5-nav-toggle/,      'Menüknopf ist definiert');
like($less, qr/finance5-table-scroll/,    'Tabellen-Scrollcontainer ist definiert');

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

# Nur die vier Breakpoints, die Upstream in responsive.less:9,16,66,117 selbst
# benutzt (479, 767, 1023, 1110). Ein eigener Wert wäre eine fünfte Stufe, die
# niemand pflegt.
my @fremde = sort grep { !/^(?:479|767|1023|1110)$/ } keys %seen;
is_deeply(\@fremde, [], 'keine eigenen Breakpoints erfunden');

# Die einspaltigen Masken müssen im gebauten CSS stehen, sonst ist der
# wichtigste Task-Bestandteil nur Quelltext. Abgetippt aus den Bytes des
# Minifiers, nicht aus dem LESS geraten. Der #content-Anker ist kein Schmuck:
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
  # hidden-Regel ist der Gegenstand von Prüfung 7, nicht dieser hier.
  next unless $waehler =~ /\.finance5-quickbar(?![\w-])/
           && $block =~ /(?:^|;)\s*display\s*:/;
  push @ohne_guard, $waehler unless $waehler =~ /data-f5-quickbar-collapsed/;
}
is_deeply(\@ohne_guard, [],
  'jede display-Regel der Leiste ist an das Zustand-Attribut gebunden');

# Selektoren, die niemand rendert, sind toter Code. Nachgeprüft am Baum:
#   grep -rn "mx-field-group\|mx-form" templates/design40_webpages/  → 0 Treffer
#   git grep -n "mx-content"            → nur diese Theme-Dateien selbst
#   grep -rn 'id="content"' templates/design40_webpages/ → 0 Treffer, aber
#   SL/Layout/Content.pm:7 schreibt <div id='content'> — #content also real.
# Diese Prüfung hält die Verworfenen fern, nachdem sie einmal rausgeflogen
# sind — auch in theme.less: dort stand seit Task 1 ein Selektor .mx-content
# neben #content, den niemand rendert. Er ist in diesem Task weg. Kommentare
# werden vorher entfernt, denn die Begründung der Streichung nennt den Namen
# gerade eben doch.
(my $regeln = $less . $theme) =~ s{//[^\n]*}{}g;
my @tote = $regeln =~ /\b(?:mx-form|mx-field-group|mx-content)\b/g;
# is_deeply statt unlike: ein Treffer wird als Liste der Fundstellen ausgegeben,
# nicht als die beiden Dateien.
is_deeply(\@tote, [],
   'die nicht gerenderten mx-*-Selektoren stehen in keiner Finance5-Regel');

# Kein zweiter Scrollmechanismus: .finance5-table-scroll wird mit :extend an
# Upstreams bestehende Regel für .horizontal-scroll-wrapper gehängt, statt
# overflow-x ein zweites Mal zu setzen. Die Nadel zeigt beide Namen in EINER
# Regel — in der Reihenfolge, die LESS bei der :extend-Auflösung bildet (der
# eigene Selektor zuerst), wie am gebauten Stand abgetippt.
ok(defined $built
   && index($built, '.finance5-skin .finance5-table-scroll,.horizontal-scroll-wrapper{overflow-x:auto!important}') >= 0,
   'Tabellen-Scrollcontainer nutzt Upstreams bestehende Regel');

# Zwei weitere Ketten aus dem gebauten Stand:
#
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
