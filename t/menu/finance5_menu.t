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
use SL::YAML;

# Domäne 'user' ist nötig: SL::Menu baut den Pfad aus menus/<domain>
# (SL/Menu.pm:17). Ohne Angabe entsteht 'menus' selbst, das enthält keine
# .yaml-Dateien, und der Test liefe gegen ein leeres Menü.
my $menu = SL::Menu->new('user');
$menu->set_access();

my @expected = qw(master_data ar ap warehouse general_ledger cash reports
                  batch_printing productivity system program);

my @tops = grep { !$_->{parent} } $menu->nodes;
my %seen = map { $_->{id} => $_->{order} // 0 } @tops;
my %ids  = map { $_->{id} => $_ }           $menu->nodes;

# 1) Die elf Top-Level des alten Finance5, in alter Reihenfolge.
is_deeply([ sort { $seen{$a} <=> $seen{$b} } grep { exists $seen{$_} } @expected ],
          \@expected, 'alle alten Top-Level vorhanden, Reihenfolge wie 2013');

# 2) Exakte Zugehörigkeit, nicht nur Vorhandensein: die elf plus webshop und
#    develop sind die dreizehn Top-Level von 4.1.1. Ein Phantom-Zwölfter —
#    angelegt durch einen überlagerten Knot, den es bei Upstream nicht (mehr)
#    gibt — wäre mit Prüfung 1 nicht aufgefallen, weil sie nur die erwarteten
#    IDs durchgeht.
is_deeply([ sort map { $_->{id} } @tops ], [ sort(@expected, qw(develop webshop)) ],
          'genau die dreizehn erwarteten Top-Level, kein zusätzliches Tab');

# 3) Die Schnellzugriffs-IDs müssen existieren, sonst bleibt die Leiste leer.
#    Pflichtprüfung, nicht optional: acht der neun IDs in SL/Layout/Finance5.pm sind
#    Knoten anderer Menüdateien — 4.1.1 selbst oder 10-*/90-*; die neunte,
#    `finance5_sales_orders`, legt dieser Zweig in 70-finance5.yaml selbst an. Benennt oder
#    entfernt Upstream einen der acht, baut die Leiste ersatzlos eine tote Kachel
#    weniger, und hier fällt das auf.
require SL::Layout::Finance5;
my @missing = grep { !$ids{$_} } SL::Layout::Finance5->quickbar_nodes;
is_deeply(\@missing, [], 'alle Schnellzugriffs-IDs sind im Menü vorhanden');

# 3b) Dieselbe Liste darf keine ID zweimal nennen, sonst hinge dieselbe Kachel
#     zweimal in der Leiste.
my @kacheln   = SL::Layout::Finance5->quickbar_nodes;
my %einmalige = map { $_ => 1 } @kacheln;
is(scalar @kacheln, scalar keys %einmalige,
   'die Schnellzugriffsliste nennt verschiedene IDs');

# 3c) Step 0 aus Task 4: die sieben Vertragsknoten aus Task 3 durften nicht
#     bleiben, weil jeder von ihnen die Adresse eines bestehenden Upstream-
#     Knotens wiederholte — derselbe Benutzer sähe denselben Punkt zweimal.
my @alten_vertragsknoten =
  grep { $ids{$_} } qw(part_list warehouse_report sales_order_list invoice_list
                       gl_list balance_sheet_report follow_up_list);
is_deeply(\@alten_vertragsknoten, [],
          'die duplizierenden Vertragsknoten aus Task 3 sind gestrichen');

# 3d) Und keine Adresse dieser Überlagerung darf eine Route eines Knotens aus
#     einer anderen Menüdatei tragen — sonst fängt dieselbe Prüfung von vorne
#     an. Verglichen wird module plus params, also genau das, was href_for_node
#     (SL/Menu.pm:221) zu einer Verlinkung macht.
#
#     Eine Ausnahme ist ausdrücklich gesetzt. finance5_sales_orders wiederholt
#     die Adresse von ar_reports_sales_orders, weil 90-sales-order-intake.yaml
#     dessen name: auf "Sales Order Confirmations" überschreibt und die
#     Schnellzugriffsleiste dennoch wie 2013 "Aufträge" sagen soll, während sie
#     Aufträge und nicht Bestätigungen auflistet. Die Ausnahme ist nach Knot-ID
#     hinterlegt, nicht nach Route: die ID steht in der YAML, und die
#     unten folgende Prüfung auf veraltete Einträge meldet sich, sobald der
#     Knot verschwindet. Wer eine weitere Doppelroute anlegt, trägt sie hier
#     ein — und begründet sie an der selben Stelle wie diese.
{
  my %erlaubte_duplikate = (
    finance5_sales_orders => 'siehe menus/user/70-finance5.yaml, Abschnitt 3',
  );

  my $route_fuer = sub {
    my ($knoten) = @_;

    return ($knoten->{href} // $knoten->{module} // 'controller.pl') . '?'
         . join('&', sort map { "$_=" . $knoten->{params}{$_} } keys %{ $knoten->{params} // {} });
  };

  # route -> { datei, knoten }, erster Treffer zählt (Dateinamenreihenfolge)
  my %andere;
  for my $datei (sort glob('menus/user/*.yaml')) {
    next if $datei eq 'menus/user/70-finance5.yaml';

    my $daten = SL::YAML::LoadFile($datei) or die "$datei konnte nicht gelesen werden";
    for my $knoten (@$daten) {
      $andere{ $route_fuer->($knoten) } //= { datei => $datei, knoten => $knoten };
    }
  }

  my $eigene = SL::YAML::LoadFile('menus/user/70-finance5.yaml') or die;

  my (%duplikate, @unerlaubte);
  for my $knoten (@$eigene) {
    next if !$knoten->{module} && !$knoten->{params} && !$knoten->{href};

    my $route = $route_fuer->($knoten);
    next if !$andere{$route};

    if ($erlaubte_duplikate{ $knoten->{id} }) {
      $duplikate{ $knoten->{id} } = $andere{$route};
    } else {
      push @unerlaubte, "$knoten->{id} == $andere{$route}{datei}: $andere{$route}{knoten}{id}";
    }
  }

  is_deeply(\@unerlaubte, [],
            'keine Route dieser Überlagerung ist doppelt, außer auf der Whitelist');

  # Die Whitelist ist Ausnahmeliste, nicht Vorrat: ein Eintrag ohne zugehörigen
  # Knot deckt nichts mehr und muss weg.
  is_deeply([ grep { !$duplikate{$_} } sort keys %erlaubte_duplikate ], [],
            'jeder Whitelist-Eintrag dupliziert noch eine bestehende Route');

  # 3e) Wer eine bestehende Adresse dupliziert, muss auch deren Zugriffsbedingung
  #     tragen: SL::Menu macht einen Knot ohne access für jeden angemeldeten
  #     Benutzer sichtbar (SL/Menu.pm:266), und die Leiste zeigt dann einen
  #     Punkt, den das Menü dem Benutzer vorenthält. Verglichen wird die Menge
  #     der Rechtsterme und nicht der String — "a | b" und "b|a" sind dieselbe
  #     Bedingung.
  my $rechte = sub {
    my ($ausdruck) = @_;
    return join('|', sort grep { length } map { s/^!+//r }
                          split /[\s|&()]+/, $ausdruck // '');
  };

  my @andere_rechte;
  for my $id (sort keys %duplikate) {
    my $mein = $ids{$id} or die "Knoten $id fehlt im Menü";
    my $original = $duplikate{$id}{knoten};
    push @andere_rechte, "$id: '$mein->{access}' statt '$original->{access}'"
      if $rechte->($mein->{access}) ne $rechte->($original->{access});
  }

  is_deeply(\@andere_rechte, [],
            'der duplizierende Knot übernimmt die Zugriffsbedingung des Originals');

  # 3f) Die Ausnahme existiert nur wegen der Beschriftung: trägt der Knot
  #     dieselbe msgid wie das Original, ist er überflüssig und 3d darf ihn
  #     nicht länger decken.
  isnt($ids{finance5_sales_orders}{name}, $ids{ar_reports_sales_orders}{name},
       'finance5_sales_orders beschriftet etwas anderes als der umbenannte Originalknoten');
}

# 4) Jeder Rechtbegriff, den die Überlagerung in einer access:-Bedingung nennt,
#    muss der Auth-Schicht bekannt sein. SL::Auth::check_right (SL/Auth.pm:
#    1210-1231) gibt für einen unbekannten Namen den übergebenen Default 1
#    zurück — ein Tippfehler wie "part_service_asembly_details" macht den Knoten
#    im Produktivbetrieb für alle sichtbar und besteht trotzdem jede
#    Sichtbarkeitsprüfung dieses Tests. Verglichen wird mit $::auth->all_rights
#    (dieselbe Quelle wie t/000setup_database.t:195), also den Rechten ohne
#    Kategorie-Überschriften. Ausgenommen sind die Funktions-Terme client/ und
#    state/, die keine Rechte sind (SL/Menu.pm:200-204).
{
  my $data = SL::YAML::LoadFile('menus/user/70-finance5.yaml')
    or die "menus/user/70-finance5.yaml konnte nicht gelesen werden";
  my %known = map { $_ => 1 } $::auth->all_rights;

  my @unbekannte_rechte;
  for my $node (@$data) {
    next if !$node->{access};

    for my $token (split /[\s|&()]+/, $node->{access}) {
      $token =~ s/^!+//;
      next if !$token || $token =~ m{^(?:client|state)/};
      push @unbekannte_rechte, "$node->{id}: $token" if !$known{$token};
    }
  }

  is_deeply(\@unbekannte_rechte, [],
            'alle Zugriffsrechte aus menus/user/70-finance5.yaml sind der Auth-Schicht bekannt');
}

# 5) Sichtbarkeit kommt aus den Rechten, nicht aus der Datei: SL::Menu setzt
#    ->{visible} selbst (SL/Menu.pm:266). Ein "visible:" in der YAML wäre
#    wirkungslos, also prüfen die nächsten beiden Behauptungen die
#    Zugriffsbedingung und erst danach ihre Wirkung.
ok($ids{develop} && $ids{develop}{access},
   'develop bleibt über eine Zugriffsbedingung geschützt');
ok($ids{webshop} && $ids{webshop}{access},
   'webshop wird über eine Zugriffsbedingung gesteuert');
ok($ids{webshop}{visible},
   'mit allen Rechten ist Webshop sichtbar, die Bedingung sperrt also nicht pauschal');

# Der Testbenutzer bekommt in t/000setup_database.t:194-195 *jedes* Recht
# eingetragen, auch developer und shop_order. Für ihn sind beide Zweige
# sichtbar — über !visible ließe sich die Überlagerung nicht prüfen. Die
# folgenden Blöcke schalten check_right Stellvertretend aus und rechnen die
# Sichtbarkeit neu.

# Sichtbarkeit des zwischengespeicherten Menübaums für einen Benutzer ohne die
# genannten Rechte, als Hash id -> visible.
sub sichtbar_ohne {
  my %verweigert = map { $_ => 1 } @_;

  $menu->clear_access;
  {
    no warnings 'redefine';
    local *SL::Auth::check_right = sub { $verweigert{ $_[2] } ? 0 : 1 };
    $menu->set_access;
  }

  return { map { $_->{id} => $_->{visible} } $menu->nodes };
}

# Was die Oberfläche tatsächlich anzeigt: tree_walk gibt nur sichtbare Knoten
# her und steigt in unsichtbare Eltern nicht ab (SL/Menu.pm:162-165). Ein Kind
# kann also ->{visible} = 1 tragen und trotzdem unerreichbar sein, weil sein
# Parent ausgeblendet ist. Aufgerufen wird das direkt nach sichtbar_ohne, solange
# die Flags stehen.
sub erreichbar {
  return +{ map { $_->{id} => 1 } $menu->tree_walk };
}

# 6) Webshop: bei Upstream hat der Top-Knoten kein access (menus/user/00-erp.yaml
#    :405-407), die Sichtbarkeit folgt den Kindern — webshop_import verlangt
#    shop_order (ebenda:411), webshop_articles shop_part_edit (ebenda:421). Die
#    Überlagerung darf diese abgeleitete Sichtbarkeit nicht verschmälern: wer nur
#    shop_part_edit hat, muss Tab und Unterpunkt weiterhin sehen. access:-Ausdruck
#    und Kinder werden bei SL::Menu unabhängig geprüft (SL/Menu.pm:266-269),
#    deshalb muss die Bedingung beide Rechte nennen. Dieser Benutzer hat weder
#    developer noch shop_order.
{
  my $visible    = sichtbar_ohne(qw(developer shop_order));
  my $erreichbar = erreichbar();

  ok($visible->{webshop},
     'mit shop_part_edit ohne shop_order bleibt das Webshop-Tab sichtbar');
  ok($erreichbar->{webshop_articles},
     'der Unterpunkt Webshop-Artikel (shop_part_edit) ist über das Tab erreichbar');
  ok(!$erreichbar->{webshop_import},
     'der Unterpunkt Webshop Import (shop_order) ist ohne dieses Recht unerreichbar');

  my @sichtbare_f5_tops = sort grep { $visible->{$_} } @expected;
  is_deeply(\@sichtbare_f5_tops, [ sort @expected ],
            'die elf Finance5-Zweige bleiben für diesen Benutzer sichtbar');

  # 7) Die Schnellzugriffsleiste muss für denselben Benutzer funktionieren:
  #    alle neun Ziele sind sichtbar, obwohl developer und shop_order fehlen.
  my @kacheln_unsichtbar = grep { !$visible->{$_} } SL::Layout::Finance5->quickbar_nodes;
  is_deeply(\@kacheln_unsichtbar, [],
            'alle neun Schnellzugriffs-Ziele sind ohne Entwickler- und Shop-Recht sichtbar');
}

# 8) Die Gegenrichtung, nur shop_order: Tab sichtbar, Import erreichbar,
#    Webshop-Artikel nicht. Zusammen mit 6) entspricht die Bedingung in beide
#    Richtungen der Upstream-Ableitung aus den Kinderrechten.
{
  my $visible    = sichtbar_ohne(qw(developer shop_part_edit));
  my $erreichbar = erreichbar();

  ok($visible->{webshop},
     'mit shop_order ohne shop_part_edit ist das Webshop-Tab sichtbar');
  ok($erreichbar->{webshop_import},
     'der Unterpunkt Webshop Import (shop_order) ist erreichbar');
  ok(!$erreichbar->{webshop_articles},
     'der Unterpunkt Webshop-Artikel (shop_part_edit) ist es ohne dieses Recht nicht');
}

# 9) Ein Benutzer ohne Entwicklerrecht und ohne jedes Shop-Recht sieht beide
#    Zweige nicht, die elf Finance5-Top-Level aber vollständig — die sichtbare
#    Menge ist genau die erwartete, auch hier ohne Phantom-Tab.
{
  my $visible = sichtbar_ohne(qw(developer shop_order shop_part_edit));

  is_deeply([ sort grep { $visible->{$_} } qw(develop webshop) ], [],
            'ohne Entwickler- und ohne Shop-Recht sind beide Zweige unsichtbar');

  my @sichtbare_tops = sort grep { $visible->{$_} } map { $_->{id} } @tops;
  is_deeply(\@sichtbare_tops, [ sort @expected ],
            'ohne diese Rechte genau die elf Finance5-Tabs sichtbar');

  # Kind-Knoten erreicht die Oberfläche nur über den sichtbaren Elternknoten:
  # tree_walk steigt in unsichtbare Knoten nicht ab (SL/Menu.pm:162-165).
  my $erreichbar          = erreichbar();
  my @erreichbare_shop_kinder = grep { $erreichbar->{$_} } qw(webshop_import webshop_articles);
  is_deeply(\@erreichbare_shop_kinder, [],
            'ohne beide Shop-Rechte ist auch keiner der Webshop-Unterpunkte erreichbar');
}

# Der Menübaum ist ein Prozess-Cache (%SL::Menu::menu_cache, SL/Menu.pm:11);
# die gestutzten Rechte würden sonst stehen bleiben.
$menu->clear_access;
$menu->set_access;

done_testing();
