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

# Domäne 'user' ist nötig: SL::Menu baut den Pfad aus menus/<domain>
# (SL/Menu.pm:17). Ohne Angabe entsteht 'menus' selbst, das enthält keine
# .yaml-Dateien, und der Test liefe gegen ein leeres Menü.
my $menu = SL::Menu->new('user');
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
#    SL/Layout/Finance5.pm (part_list, warehouse_report, sales_order_list,
#    invoice_list, gl_list, balance_sheet_report, follow_up_list) gab es in
#    menus/user/ vorher nicht — sie entstehen in menus/user/70-finance5.yaml.
#    Fällt diese Prüfung weg, baut Task 4 tote Kacheln.
require SL::Layout::Finance5;
my %ids = map { $_->{id} => $_ } $menu->nodes;
my @missing = grep { !$ids{$_} } SL::Layout::Finance5->quickbar_nodes;
is_deeply(\@missing, [], 'alle Schnellzugriffs-IDs sind im Menü vorhanden');

# 3) Sichtbarkeit kommt aus den Rechten, nicht aus der Datei: SL::Menu setzt
#    ->{visible} selbst (SL/Menu.pm:266). Ein "visible:" in der YAML wäre
#    wirkungslos, also prüfen die nächsten beiden Behauptungen die
#    Zugriffsbedingung und erst danach ihre Wirkung.
#
#    Der Testbenutzer bekommt in t/000setup_database.t:194-195 *jedes* Recht
#    eingetragen, auch developer und shop_order. Für ihn sind beide Zweige
#    sichtbar — über !visible ließe sich die Überlagerung hier also nicht
#    prüfen, das würde der Einrichtung widersprechen. Der zweite Block unten
#    stellt deshalb einen Benutzer ohne diese beiden Rechte dar.
ok($ids{develop} && $ids{develop}{access},
   'develop bleibt über eine Zugriffsbedingung geschützt');
ok($ids{webshop} && $ids{webshop}{access},
   'webshop wird über eine Zugriffsbedingung gesteuert');

# 4) Ein normaler Benutzer — ohne Entwickler- und ohne Shop-Recht — sieht
#    beide Top-Level nicht, die elf Finance5-Zweige aber weiterhin.
{
  no warnings 'redefine';
  local *SL::Auth::check_right = sub {
    my (undef, undef, $right) = @_;
    return $right =~ m{^(?:developer|shop_order)$} ? 0 : 1;
  };

  $menu->clear_access;
  $menu->set_access;

  is_deeply([ grep { $ids{$_}{visible} } qw(develop webshop) ], [],
            'ohne Entwickler- und Shop-Recht sind beide Zweige unsichtbar');

  my %f5_visible = map { $_->{id} => $_->{visible} } grep { !$_->{parent} } $menu->nodes;
  ok((grep { $f5_visible{$_} } @expected) == @expected,
     'alle elf Finance5-Top-Level bleiben für den normalen Benutzer sichtbar');
}

done_testing();
