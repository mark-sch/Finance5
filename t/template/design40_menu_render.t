#!/usr/bin/perl
use strict;
use utf8;
use Test::More;

use lib 't';
use Support::TestSetup;

use File::Slurp qw(read_file);
use Template::Provider;

# Partials, die ein Layout mit ->render zeichnet, stehen außerhalb von
# t/Support/Templates.pm: die Datei — und damit t/004template.t und
# t/template_syntax.t — kennt nur ->parse_html_template. Ein über ->render
# bezogenes Partial würde also ungeprüft ausgeliefert.
#
# Nachgeprüfte Grundlage: Support::TestSetup::template_config() (Zeile 71) ist
# dieselbe Konfiguration, mit der SL::Request den Presenter ausstattet, und
# Template::Provider->fetch kompiliert ohne Ausgabe — so verfährt bereits
# t/template_syntax.t.

my $webpages = 'templates/design40_webpages';

# SL::Layout::Material bezieht seine Menüpartials aus templates/mobile_webpages
# (SL/Layout/Material.pm:17), SL::Layout::MobileLogin aus
# templates/mobile_webpages/login (SL/Layout/MobileLogin.pm:13) — hier geht es
# nur um den design40-Pfad.
my %andere_webpages = map { $_ => 1 } qw(SL/Layout/MaterialMenu.pm SL/Layout/MobileLogin.pm);

my %referenziert;

# Unter-Layouts wohnen teils in Unterordnern (SL/Layout/Finance5/Quickbar.pm,
# SL/Layout/ActionBar/*.pm), also beide Ebenen durchsuchen.
for my $datei (sort (glob('SL/Layout/*.pm'), glob('SL/Layout/*/*.pm'))) {
  next if $andere_webpages{$datei};

  my $quelle = read_file($datei) or die "$datei konnte nicht gelesen werden: $!";
  while ($quelle =~ m{ ->render\( \s* ['"] (menu/[A-Za-z0-9_]+) ['"] }gx) {
    push @{ $referenziert{$1} }, $datei;
  }
}

my @templates = sort keys %referenziert;

# Ein Vorhandenseins- und ein Compile-Fall je Partial, dazu die Sicherung
# darunter: ein wegfallendes Suchmuster dürfte nicht als leere, grüne Suite
# durchgehen.
plan tests => 1 + 2 * scalar @templates;

# Ohne diese Prüfung wäre die Datei leer durchlaufbar: fällt das Muster weg,
# prüft sie nichts mehr und bleibt trotzdem grün.
ok((grep { $_ eq 'menu/finance5_quickbar' } @templates),
   'das Partial der Schnellzugriffsleiste wird von einem Layout bezogen und ist enthalten');

my $provider = Template::Provider->new(Support::TestSetup::template_config());

for my $template (@templates) {
  my $datei = "$webpages/${template}.html";
  my $wo    = join ', ', @{ $referenziert{$template} };

  ok(-f $datei, "${template} exists as ${datei} (referenced by ${wo})");

  my ($ergebnis, $fehler) = $provider->fetch($datei);

  if ($fehler) {
    print STDERR ($ergebnis->as_string . "\n") if ref $ergebnis eq 'Template::Exception';
    ok(0, "${template} compiles without errors");
  } else {
    ok(1, "${template} compiles without errors");
  }
}
