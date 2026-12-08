package SL::Layout::Finance5::Quickbar;

use strict;
use utf8;

use parent qw(SL::Layout::Base);

use Rose::Object::MakeMethods::Generic (
  'scalar' => [ qw(ids) ],
);

# Baut aus einer Liste von Menü-IDs die Einträge der Schnellzugriffsleiste.
# Alles — Route, Titel, Zugriffsrecht — kommt aus dem Menü, damit die Leiste
# niemals Rechte zeigt, die das Menü selbst nicht zeigen würde.
sub entries {
  my ($menu, $ids) = @_;

  my %by_id = map { $_->{id} => $_ } $menu->nodes;

  my @entries;
  for my $id (@$ids) {
    my $node = $by_id{$id} or next;
    next unless $node->{visible};

    push @entries, {
      id   => $id,
      name => $menu->name_for_node($node),
      href => $menu->href_for_node($node),
    };
  }

  return \@entries;
}

# Unter-Layout: pre_content ist derselbe Haken, den SL/Layout/CssMenu.pm:10
# benutzt; SL::Layout::Base.pm:93 hängt die Beiträge der Unter-Layouts an.
# Ohne sichtbare Knoten liefert die Methode leeren String, also keine Hülle.
sub pre_content {
  my ($self) = @_;

  my $entries = entries($self->menu, $self->ids || []);
  return '' unless @$entries;

  return $self->presenter->render('menu/finance5_quickbar', entries => $entries);
}

1;

__END__

=encoding utf8

=head1 NAME

SL::Layout::Finance5::Quickbar - Schnellzugriffsleiste aus Menü-Knoten

=head1 DESCRIPTION

Referenziert Menü-IDs statt URLs. Ein Eintrag verschwindet, wenn der
Benutzer das Zugriffsrecht für den Menüpunkt nicht hat.

=cut
