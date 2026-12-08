#!/usr/bin/perl
use strict;
use utf8;
use Test::More tests => 7;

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

# Die Namen sind absichtlich keine msgids der Übersetzung: $::locale->text
# liefert sie unverändert zurück, die Prüfung kann also nicht durch einen im
# Modul hart verdrahteten Text erfüllt werden. Mit einem übersetzten Namen
# (etwa 'Add Customer' -> 'Kunde erfassen') hinge der Ausgang vom Anmeldegebiet
# der Testbenutzerin ab.
my $menu = FakeMenu->new(
  { id      => 'master_data_add_customer',
    name    => 'Quickbar probe node',
    visible => 1,
    module  => 'controller.pl',
    params  => { action => 'CustomerVendor/add', db => 'customer' } },

  # Bekannte ID, aber ohne Zugriffsrecht: SL::Menu rechnet visible aus access
  # (SL/Menu.pm:266), und die Leiste darf daraus keine Kachel bauen. Das ist
  # die Rechtezusage der Klasse, nicht ein Nebeneffekt.
  { id      => 'part_list',
    name    => 'Quickbar probe node two',
    visible => 0,
    module  => 'ic.pl',
    params  => { action => 'search' } },
);

can_ok('SL::Layout::Finance5::Quickbar', qw(entries pre_content));

my $entries = SL::Layout::Finance5::Quickbar::entries($menu, \@ids);

is(scalar @$entries, 1, 'ein bekannter Knoten ergibt genau einen Eintrag');
is($entries->[0]{name}, 'Quickbar probe node', 'Beschriftung kommt aus dem Menü');
like($entries->[0]{href}, qr{controller\.pl}, 'Link wird aus Modul und Parametern gebaut');

is_deeply([ map { $_->{id} } @$entries ], ['master_data_add_customer'],
           'ein Knot ohne Zugriffsrecht ergibt keine Kachel');

# Unbekannte IDs dürfen keine halbfertige Kachel erzeugen.
is(scalar @{ SL::Layout::Finance5::Quickbar::entries(FakeMenu->new, \@ids) }, 0,
   'fehlende Knoten ergeben keine Einträge');

# Kein einziges sichtbares Ziel darf keine leere Hülle lassen: pre_content muss
# vor dem Rendern abbrechen, sonst hinge ein Knopf ohne Kacheln auf der Seite.
# Das Unter-Layout bekommt den Menüträger über den Zugriff, SL::Layout::Base.pm:13
# deklariert menu als get_set_init — init_menu läuft dann nicht.
my $leere_leiste = SL::Layout::Finance5::Quickbar->new(
  menu => FakeMenu->new({ id => 'part_list', name => 'Parts', visible => 0, module => 'ic.pl' }),
  ids  => \@ids,
);

is($leere_leiste->pre_content, '', 'ohne sichtbare Knoten zeichnet die Leiste gar nichts');
