package SL::Layout::Finance5;

use strict;
use parent qw(SL::Layout::V3);

# Schnellzugriffsleiste: Menü-IDs, keine URLs. Die Auflösung besorgt
# SL::Layout::Finance5::Quickbar über SL::Menu, damit Zugriffsrechte und
# Routen immer die des Menüs sind.
my @QUICKBAR_IDS = qw(
  master_data_add_customer
  part_list
  warehouse_report
  ar_add_quotation
  sales_order_list
  invoice_list
  gl_list
  balance_sheet_report
  follow_up_list
);

sub quickbar_nodes {
  my ($self) = @_;
  return @QUICKBAR_IDS;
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
