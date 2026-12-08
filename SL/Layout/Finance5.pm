package SL::Layout::Finance5;

use strict;
use parent qw(SL::Layout::V3);

use SL::Layout::Finance5::Quickbar;

# Schnellzugriffsleiste: Menü-IDs, keine URLs. Die Auflösung besorgt
# SL::Layout::Finance5::Quickbar über SL::Menu, damit Zugriffsrechte und
# Routen immer die des Menüs sind.
#
# Alle neun Ziele sind bestehende Knoten des Menüs — keiner wurde für die Leiste
# angelegt, denn 4.1.1 bietet jede dieser Adressen schon. Ein eigener Knot wäre
# ein zweiter Punkt im selben Zweig für denselben Benutzer. Die Reihenfolge
# folgt den neun Kacheln des Legacy-Zweigs
# (SL/Layout/Finance5.pm:156-164 in f5/legacy-2018.4.80):
#
#   Kunden       master_data_add_customer                         controller.pl?action=CustomerVendor/add
#   Waren        master_data_reports_articles                     ic.pl?action=search
#   Lager        warehouse_reports_warehouse_content              wh.pl?action=report
#   Angebote     ar_add_quotation                                 controller.pl?action=Order/add
#   Aufträge     ar_reports_sales_orders                          oe.pl?action=search;type=sales_order
#   Rechnungen   ar_reports_invoices_credit_notes_ar_transactions ar.pl?action=search;nextsub=ar_transactions
#   Buchungen    general_ledger_reports_journal                   gl.pl?action=search
#   Bilanzen     reports_balance_sheet                            rp.pl?action=report;report=balance_sheet
#   Erinnerungen productivity_reports_follow_ups                  fu.pl?action=search
#
# Zwei Abweichungen von 2013, beide vom Menü vorgegeben: Kunden und Angebote
# zeigen auf Anlageformulare statt auf Listen, und die Kacheltexte folgen den
# Knotnamen ('Artikel' statt 'Waren', 'Auftragsbestätigungen' statt 'Aufträge').
# Was außerdem an der Bilanz-Kachel hängt, steht in
# menus/user/70-finance5.yaml, Abschnitt 3.
my @QUICKBAR_IDS = qw(
  master_data_add_customer
  master_data_reports_articles
  warehouse_reports_warehouse_content
  ar_add_quotation
  ar_reports_sales_orders
  ar_reports_invoices_credit_notes_ar_transactions
  general_ledger_reports_journal
  reports_balance_sheet
  productivity_reports_follow_ups
);

sub quickbar_nodes {
  my ($self) = @_;
  return @QUICKBAR_IDS;
}

sub static_javascripts {
  my ($self) = @_;

  return ($self->SUPER::static_javascripts, 'kivi.Finance5Quickbar.js');
}

# Die Leiste ist ein Unter-Layout, kein überschriebenes pre_content: nur die
# Beiträge der Unter-Layouts verkettet SL::Layout::Base.pm:93, eine eigene
# Überschreibung ließe Top und CssMenu verschwinden.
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

# Die Hautklasse kommt auf einen eigenen Wrapper, nicht auf <body>:
# SL/Form.pm:484 schreibt das <body>-Element hart, und diese Upstream-Datei
# wollen wir für das Design nicht anfassen. pre_content wird zuerst
# ausgegeben, post_content zuletzt (SL/Form.pm:487-488 und footer), der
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
