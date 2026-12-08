package SL::Layout::Finance5;

use strict;
use parent qw(SL::Layout::V3);

use SL::Presenter::EscapedText qw(escape);

use SL::Layout::Finance5::Quickbar;

# Schnellzugriffsleiste: Menü-IDs, keine URLs. Die Auflösung besorgt
# SL::Layout::Finance5::Quickbar über SL::Menu, damit Zugriffsrechte und
# Routen immer die des Menüs sind.
#
# Acht der neun Ziele sind bestehende Knoten des Menüs, jedes zeigt wie 2013 eine
# Liste und keine Anlageformulare. Ein einziger Knot wurde für die Leiste
# angelegt: "Aufträge". Den gleich adressierten Upstream-Knoten hat
# menus/user/90-sales-order-intake.yaml in "Auftragsbestätigungen" umbenannt, und
# die Kachel soll wie 2013 Aufträge nennen und Aufträge anzeigen — siehe
# menus/user/70-finance5.yaml, Abschnitt 3. Die Reihenfolge folgt den neun
# Kacheln des Legacy-Zweigs
# (SL/Layout/Finance5.pm:156-164 in f5/legacy-2018.4.80):
#
#   Kunden       master_data_reports_customers                    controller.pl?action=CustomerVendor/search
#   Waren        master_data_reports_articles                     ic.pl?action=search
#   Lager        warehouse_reports_warehouse_content              wh.pl?action=report
#   Angebote     ar_reports_quotations                            oe.pl?action=search;type=sales_quotation
#   Aufträge     finance5_sales_orders                            oe.pl?action=search;type=sales_order
#   Rechnungen   ar_reports_invoices_credit_notes_ar_transactions ar.pl?action=search;nextsub=ar_transactions
#   Buchungen    general_ledger_reports_journal                   gl.pl?action=search
#   Bilanzen     reports_balance_sheet                            rp.pl?action=report;report=balance_sheet
#   Erinnerungen productivity_reports_follow_ups                  fu.pl?action=search
#
# Eine Abweichung von 2013 bleibt, und sie ist vom Menü vorgegeben: die Kachel
# folgt dem Knotnamen, heisst also 'Artikel' und nicht 'Waren'. Was außerdem an
# der Bilanz-Kachel hängt, steht in menus/user/70-finance5.yaml, Abschnitt 3.
my @QUICKBAR_IDS = qw(
  master_data_reports_customers
  master_data_reports_articles
  warehouse_reports_warehouse_content
  ar_reports_quotations
  finance5_sales_orders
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

  return ($self->SUPER::static_javascripts, 'kivi.Finance5Quickbar.js',
          'kivi.Finance5Nav.js');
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

# Umschaltknopf für das Menü auf schmalen Fenstern. Absichtlich kein eigenes
# Template-Partial: die Erlaubnisliste in Task 7 nennt nur das Leisten-Partial,
# und hier steht ein einzelnes Element ohne Schleife und ohne Bedingung.
#
# aria-controls verweist auf #menuv3 (templates/design40_webpages/menu/menuv3.html:4).
# hidden wie beim Leistenknopf aus Task 4: ohne Skript schaltete der Knopf
# nichts, und public/css/design40/less/finance5/responsive.less nimmt ihn dann
# wieder aus dem Bild (buttons.less:39-43 allein täte das nicht). Den
# Zustandsmarker data-f5-nav-collapsed setzt ausschließlich
# public/js/kivi.Finance5Nav.js — ohne Skript fehlt er, und das Menü bleibt in
# Fluss stehen, also erreichbar.
sub nav_toggle_html {
  return qq|<button type="button" hidden class="finance5-nav-toggle" |
       . qq|aria-expanded="false" aria-controls="menuv3">|
       . escape($::locale->text('Show or hide the menu')) . qq|</button>|;
}

sub pre_content {
  my ($self) = @_;
  return $self->skin_open . $self->nav_toggle_html . $self->SUPER::pre_content;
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
und ergänzt das Finance5-Theme, die Schnellzugriffsleiste und — auf schmalen
Fenstern — den Umschaltknopf für das Menü (C<nav_toggle_html>, bedient von
C<kivi.Finance5Nav.js>). Der Stil wird über den Benutzerwert
C<menustyle = finance5> aktiv.

=cut
