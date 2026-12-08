#!/usr/bin/perl
use strict;
use utf8;
use Test::More tests => 16;

use lib 't';
use Support::TestSetup;

Support::TestSetup::login();

BEGIN {
  unshift @INC, 'modules/override';
  push    @INC, '.';
}

use List::Util qw(first);

require SL::Layout::Dispatcher;

# Die Kopfzeile sieht auf den Browser (SL/Layout/Top.pm:20), um links-Nutzer
# ohne Verlinkungsleiste auszuliefern. Ohne Wert meldet die Suite
# "Use of uninitialized value" in die Testausgabe — Vorgehen wie
# t/controllers/base/render.t:18.
$ENV{HTTP_USER_AGENT} = 'Perl Tests';

my $layout = SL::Layout::Dispatcher->new(style => 'finance5');
isa_ok($layout, 'SL::Layout::Finance5');
isa_ok($layout, 'SL::Layout::V3', 'erbt von der design40-Kette');

can_ok($layout, qw(quickbar_nodes skin_open skin_close));

# Die neun Kacheln zeigen auf bestehende Menü-Knoten, nicht auf eigene: jede ID
# muss in menus/user/ vorkommen, was t/menu/finance5_menu.t prüft. Hier steht
# die Liste, damit ein stiller Austausch auf einen Vertragsknoten auffällt.
is_deeply([ $layout->quickbar_nodes ],
          [ qw(master_data_add_customer master_data_reports_articles
               warehouse_reports_warehouse_content ar_add_quotation
               ar_reports_sales_orders
               ar_reports_invoices_credit_notes_ar_transactions
               general_ledger_reports_journal reports_balance_sheet
               productivity_reports_follow_ups) ],
  'neun Schnellzugriffs-IDs, jede ein bestehender Menü-Knoten');

# Die Leiste ist ein Unter-Layout und muss direkt nach CssMenu kommen: erst
# Menü, dann Schnellzugriff (SL/Layout/Base.pm:93 verkettet in dieser Folge).
my @unterlayouts = map { ref } @{ $layout->sub_layouts };
my $bei_cssmenu  = first { $unterlayouts[$_] eq 'SL::Layout::CssMenu' } 0 .. $#unterlayouts;
ok(defined $bei_cssmenu, 'CssMenu ist als Unter-Layout dabei');
is($unterlayouts[ $bei_cssmenu + 1 ], 'SL::Layout::Finance5::Quickbar',
   'die Schnellzugriffsleiste folgt unmittelbar auf CssMenu');

# Das Skript für den Klappzustand wird über static_javascripts angemeldet und
# von SL::Layout::Base.pm:199 auf einen auslieferbaren Pfad geprüft.
ok((grep { m{kivi\.Finance5Quickbar\.js$} } $layout->javascripts),
   'kivi.Finance5Quickbar.js hängt in der Skriptliste der Seite');

# Die beiden Überschreibungen der Hautklasse sind das Einzige, was den Wrapper
# überhaupt in eine Antwort bringt. Ohne diese Prüfungen könnte man sie löschen
# und alle Tests blieben grün.
like($layout->skin_open,  qr{<div class="finance5-skin">},
  'Hautklasse wird als Wrapper geöffnet');
like($layout->skin_close, qr{</div>\s*\z},
  'Wrapper wird wieder geschlossen');

my $pre = $layout->pre_content;

like($pre, qr{\A\s*<div class="finance5-skin">},
  'pre_content öffnet den Wrapper vor der Kette');
like($layout->post_content, qr{</div>\s*\z},
  'post_content schließt den Wrapper hinter der Kette');

# Alles Folgende wird auf die Leiste selbst bezogen, nicht auf die Antwort: die
# enthält auch das Menü (CssMenu), und dort stünden dieselben Links und
# denselben Text ein zweites Mal — eine Prüfung auf $pre wäre also schon erfüllt,
# wenn die Leiste einen fremden Text zeigte.
my ($quickbar) = $pre =~ m{(<div class="finance5-quickbar".*?</div>)}s;
$quickbar //= '';

# Die Leiste hängt im Ausgabestrom und beginnt ausgeklappt. Der Marker ist die
# Abmachung mit Task 5 (responsive Regeln) und dem JS.
like($quickbar, qr{\A<div class="finance5-quickbar" data-f5-quickbar-collapsed="false">},
  'pre_content zeichnet die Schnellzugriffsleiste ausgeklappt');

# Umschaltknopf mit den Aria-Angaben, die das JS nachführt. Ein echtes
# <button>-Element ist der Grund, warum die Leiste ohne Zusatzaufwand per
# Tastatur bedienbar ist.
like($quickbar, qr{<button[^>]+class="finance5-quickbar-toggle"[^>]+aria-expanded="true"[^>]+aria-controls="finance5-quickbar-items"},
  'der Umschaltknopf ist ein Button mit aria-expanded und aria-controls');

# Alle neun Kacheln, in der Reihenfolge der IDs, mit data-f5-id als Anker für
# JS und Tests.
my @kacheln = $quickbar =~ /data-f5-id="([^"]*)"/g;
is_deeply(\@kacheln, [ $layout->quickbar_nodes ],
   'die Leiste zeigt genau die neun Kacheln des Menüs, in dessen Reihenfolge');

# Text und Adresse kommen aus dem Menü, nicht aus der Layoutklasse: verglichen
# wird mit dem, was SL::Menu für den Knot ausgibt (name_for_node übersetzt über
# die Locale, href_for_node baut aus module und params). Ein eigener Text oder
# eine eigene URL im Layout fiele hier auf, und die Prüfung hält trotzdem, wenn
# die Suite in einer anderen Sprache läuft.
my $menu   = $layout->menu;
my %knoten = map { $_->{id} => $_ } $menu->nodes;

my $journal_id = 'general_ledger_reports_journal';
my $text       = $menu->name_for_node($knoten{$journal_id});
my $href       = $menu->href_for_node($knoten{$journal_id});
$href =~ s/&/&amp;/g;   # das Partial schreibt die Attribute HTML-escaped

like($quickbar, qr{>\Q$text\E</a>},
     "der Text der Buchungsjournal-Kachel kommt aus dem Menü");
like($quickbar, qr{href="\Q$href\E"},
     'die Adresse der Buchungsjournal-Kachel kommt aus dem Menü');
