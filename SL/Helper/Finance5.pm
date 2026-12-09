package SL::Helper::Finance5;

use strict;
use utf8;

use SL::Helper::DateTime;

# Jahresvorauswahl für Listen, deren Suche direkt aus dem Request gefüllt wird.
#
# Vorbild ist der Legacy-Zweig (e745f1c82, 2016-02-12): dort setzte ein
# Jahresdropdown in Kopfzeile und Links der Rechnungs- und Hauptbuchübersicht
# das laufende Jahr voraus, statt alle Belege seit Anbeginn zu zeigen. Die
# 2013er Stellen existieren hier nicht mehr — vgl. bin/mozilla/ar.pl
# (ar_transactions) und bin/mozilla/gl.pl (generate_report) —, deshalb steht
# die Voraussetzung in diesem Helfer und nicht in einem Controller.
#
# Die Werte müssen im Format des Benutzers stehen, nicht in ISO: sie laufen durch
# dieselben Stellen wie eine abgeschickte Maske, und die lesen $::locale->date
# für die Kopfzeile der Liste sowie die SQL-Vergleiche mit DateStyle des
# Benutzers. Ein ISO-Wert wird von beidem falsch verstanden.
sub preselect_year {
  my ($params, %options) = @_;

  my $year = DateTime->today_local->year;

  my $von = $options{from} // 'transdatefrom';
  my $bis = $options{to}   // 'transdateto';

  $params->{$von} ||= DateTime->new_local(year => $year, month => 1,  day => 1)->to_kivitendo;
  $params->{$bis} ||= DateTime->new_local(year => $year, month => 12, day => 31)->to_kivitendo;

  return;
}

1;

__END__

=encoding utf8

=head1 NAME

SL::Helper::Finance5 - Helper für die Finance5-eigenen Listen-Voreinstellungen

=head1 SYNOPSIS

  require SL::Helper::Finance5;

  SL::Helper::Finance5::preselect_year($form, from => 'transdatefrom', to => 'transdateto');

=head1 FUNCTIONS

=over 2

=item * C<preselect_year $params, from => $anfangsfeld, to => $endsfeld>

Setzt die beiden Datumsfelder der Hash-Referenz C<$params> auf den 1. Januar und
den 31. Dezember des laufenden Jahres, sofern dort nichts steht. Bereits
gesetzte Werte — etwa aus einem Lesezeichen oder einer ausgefüllten Maske —
bleiben unverändert. C<from> und C<to> bezeichnen die Feldnamen der jeweiligen
Liste; ohne Angabe gilt das Paar C<transdatefrom>/C<transdateto>.

=back

=cut
