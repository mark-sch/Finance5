#!/usr/bin/perl
use strict;
use utf8;
use Test::More tests => 6;

use lib 't';
use Support::TestSetup;

Support::TestSetup::login();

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
          [ qw(master_data_add_customer part_list warehouse_report
               ar_add_quotation sales_order_list invoice_list gl_list
               balance_sheet_report follow_up_list) ],
  'neun Schnellzugriffs-IDs, wie Task 3 und Task 4 sie brauchen');

like($layout->skin_open,  qr{<div class="finance5-skin">},
  'Hautklasse wird als Wrapper geöffnet');
like($layout->skin_close, qr{</div>\s*\z},
  'Wrapper wird wieder geschlossen');
