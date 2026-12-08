#!/usr/bin/perl
use strict;
use utf8;
use Test::More tests => 8;

use lib 't';
use Support::TestSetup;

Support::TestSetup::login();

BEGIN {
  unshift @INC, 'modules/override';
  push    @INC, '.';
}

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

is_deeply([ $layout->quickbar_nodes ],
          [ qw(master_data_add_customer part_list warehouse_report
               ar_add_quotation sales_order_list invoice_list gl_list
               balance_sheet_report follow_up_list) ],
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
