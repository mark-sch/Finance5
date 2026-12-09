#!/usr/bin/perl
use strict;
use utf8;
use Test::More tests => 34;

use lib 't';
use Support::TestSetup;
use Support::Integration;

use DateTime;
use SL::DB::Chart;
use SL::DB::Tax;
use SL::Dev::Record qw(create_sales_invoice create_gl_transaction);

# Die Rechnungsliste liegt in bin/mozilla/ar.pl (action: ar_transactions), das
# Hauptbuchjournal in bin/mozilla/gl.pl (action: generate_report) — von dort
# gehen die Parameter in SL::AR::ar_transactions bzw. SL::GL::all_transactions.
# Beide Actions werden hier wirklich ausgeführt (make_request), nicht aus der
# Quelle abgelesen: was fällt, ist die Voraussetzung, nicht ihr Text.
#
# Das Layout ist keine Kosmetik: SL::ReportGenerator::setup_action_bar (Zeile
# 476) schreibt in die ActionBar, und Support::TestSetup liefert
# SL::Layout::None ohne ActionBar — ohne echtes Layout bricht der Listen-Render
# mit „Can't call method "add" on an undefined value" ab.

Support::Integration::setup();
Support::TestSetup::login();

require SL::Layout::V3;
$::request->{layout} = SL::Layout::V3->new;

require SL::Helper::Finance5;

my $today = DateTime->today_local;
my $year  = $today->year;

# Die Datumsangaben stehen im Format des Benutzers, nicht in ISO: sie laufen
# durch dieselben Stellen wie eine abgeschickte Maske — $::locale->date für die
# Kopfzeile der Liste, und die SQL-Vergleiche mit dem DateStyle des Benutzers.
sub im_format {
  my ($date) = @_;
  return $date->to_kivitendo;
}

# Prüft den Kalendertag statt der Schreibweise: sonst hinge das Ergebnis an
# dateformat des Testbenutzers und wäre bei einem anderen Format falsch grün.
sub tag {
  my ($wert) = @_;
  my $date = (defined $wert && length $wert) ? $::locale->parse_date_to_object($wert) : undef;
  return defined $date ? $date->ymd : '(leer)';
}

# Das Datum, das eine Liste als Filter benutzt, ist im versteckten Feld der
# Report-Generatorsicht zu lesen; es stammt aus demselben $::form-Eintrag, der
# auch in die Suche geht.
sub filterwert {
  my ($html, $name) = @_;
  my ($feld) = $html =~ m{(<input[^>]*\bname="$name"[^>]*>)};
  return undef unless $feld;
  my ($wert) = $feld =~ m{\bvalue="([^"]*)"};
  return $wert;
}

sub gelistet {
  my ($html, $id) = @_;
  return $html =~ m{<input[^>]*\bname="id\[\]"[^>]*\bvalue="$id"}
      || $html =~ m{<input[^>]*\bvalue="$id"[^>]*\bname="id\[\]"} ? 1 : 0;
}

my $vor_anf = im_format(DateTime->new_local(year => $year - 5, month => 1,  day => 1));
my $vor_end = im_format(DateTime->new_local(year => $year - 5, month => 12, day => 31));

# --- 1) Der Helfer allein ------------------------------------

my %ohne_datum;
SL::Helper::Finance5::preselect_year(\%ohne_datum, from => 'transdatefrom', to => 'transdateto');
is(tag($ohne_datum{transdatefrom}), sprintf('%04d-01-01', $year), 'ohne Datum: Anfang des laufenden Jahres');
is(tag($ohne_datum{transdateto}),   sprintf('%04d-12-31', $year), 'ohne Datum: Ende des laufenden Jahres');

my %vorgegeben = (transdatefrom => $vor_anf, transdateto => $vor_end);
SL::Helper::Finance5::preselect_year(\%vorgegeben, from => 'transdatefrom', to => 'transdateto');
is($vorgegeben{transdatefrom}, $vor_anf, 'vorgegebener Anfang bleibt');
is($vorgegeben{transdateto},   $vor_end, 'vorgegebenes Ende bleibt');

# Leere Felder sind keine Eingabe: die abgeschickte Maske ohne Datum soll wie
# der erste Aufruf das laufende Jahr zeigen.
my %leere_felder = (transdatefrom => '', transdateto => '');
SL::Helper::Finance5::preselect_year(\%leere_felder, from => 'transdatefrom', to => 'transdateto');
is(tag($leere_felder{transdatefrom}), sprintf('%04d-01-01', $year),
   'leere Felder einer Maske werden auf das laufende Jahr gesetzt');

# Das Hauptbuch benutzt andere Namen für dasselbe Paar (gl/search.html).
my %journal;
SL::Helper::Finance5::preselect_year(\%journal, from => 'datefrom', to => 'dateto');
is(tag($journal{datefrom}), sprintf('%04d-01-01', $year), 'Hauptbuch-Feldnamen: Anfang');
is(tag($journal{dateto}),   sprintf('%04d-12-31', $year), 'Hauptbuch-Feldnamen: Ende');

# Ein halboffener Zeitraum bleibt halboffen. Die Modelle bauen aus beiden
# Feldern je eine eigene Bedingung (SL/AR.pm:653 und 657, SL/GL.pm:301 und
# 310), wer die Gegenseite auffüllt, macht aus „alles bis vor fünf Jahren"
# einen unmöglichen Zeitraum und aus „alles ab vor fünf Jahren" einen still
# gekappten.
my %nur_bis = (transdateto => $vor_end);
SL::Helper::Finance5::preselect_year(\%nur_bis, from => 'transdatefrom', to => 'transdateto');
ok(!length($nur_bis{transdatefrom} // ''), 'nur Ende vorgegeben: Anfang bleibt ungesetzt');
is($nur_bis{transdateto}, $vor_end, 'nur Ende vorgegeben: das Ende bleibt stehen');

# --- 2) Echtes Datenmaterial ---------------------------------

my $rechnung_neu = create_sales_invoice(transdate => im_format($today));
my $rechnung_alt = create_sales_invoice(
  transdate => im_format(DateTime->new_local(year => $year - 5, month => 6, day => 15)));

# Ein Beleg jenseits des Vorauswahl-Jahres. Ohne ihn wäre die still eingesetzte
# Obergrenze am Ergebnis nicht zu erkennen: beide anderen Belege liegen auch
# innerhalb des 31.12., das der Helfer zu „alles ab …" ergänzen würde.
my $rechnung_spaet = create_sales_invoice(
  transdate => im_format(DateTime->new_local(year => $year + 1, month => 1, day => 1)));

# create_gl_transaction setzt reference und description auf „Reise" zurück,
# solange es ohne Buchungen aufgerufen wird (SL::Dev::Record.pm:672-681) — ohne
# eigene Buchungen sind die beiden Fälle also nicht unterscheidbar.
my $aufwand = SL::DB::Manager::Chart->find_by(accno => '4660') || die "Kein Aufwandskonto 4660";
my $kasse   = SL::DB::Manager::Chart->find_by(accno => '1000') || die "Kein Kassenkonto 1000";
# Steuer ohne Schlüssel über das Objekt: taxkey 0 ist für 4660 nicht eingerichtet,
# und die Buchungen sollen nur den Zeitraum markieren, nicht die Steuermechanik prüfen.
my $keine_steuer = SL::DB::Manager::Tax->find_by(taxkey => 0, rate => 0) || die "Kein 0%-Steuersatz";

# Jede Buchung muss neu übergeben werden: create_gl_transaction entnimmt das
# Feld „chart" dem gegebenen Hash (SL::Dev::Record.pm:721).
sub buchungen {
  return [ { chart => $aufwand, credit => 100, tax => $keine_steuer },
           { chart => $kasse,   debit  => 100, tax => $keine_steuer } ];
}

my $buchung_neu = create_gl_transaction(reference => 'f5-vorauswahl-neu',
                                        description => 'f5-vorauswahl-neu',
                                        bookings => buchungen(),
                                        transdate => $today);
my $buchung_alt = create_gl_transaction(reference => 'f5-vorauswahl-alt',
                                        description => 'f5-vorauswahl-alt',
                                        bookings => buchungen(),
                                        transdate => DateTime->new_local(year => $year - 5, month => 6, day => 15));
# Dasselbe für das Journal: ein Tag im nächsten Jahr, der noch innerhalb der
# Buchungsfrist aus `defaults.max_future_booking_interval` (360 Tage) liegt.
my $buchung_spaet = create_gl_transaction(reference => 'f5-vorauswahl-spaet',
                                          description => 'f5-vorauswahl-spaet',
                                          bookings => buchungen(),
                                          transdate => DateTime->new_local(year => $year + 1, month => 1, day => 1));

# --- 3) Rechnungsliste ---------------------------------------

my ($liste) = make_request('ar', 'ar_transactions', vc => 'customer', open => 1, closed => 1);
is(tag(filterwert($liste, 'report_generator_hidden_transdatefrom')), sprintf('%04d-01-01', $year),
   'Rechnungsliste ohne Datum: Anfang auf laufendes Jahr');
is(tag(filterwert($liste, 'report_generator_hidden_transdateto')), sprintf('%04d-12-31', $year),
   'Rechnungsliste ohne Datum: Ende auf laufendes Jahr');
ok(gelistet($liste, $rechnung_neu->id), 'Rechnung des laufenden Jahres wird gelistet');
ok(!gelistet($liste, $rechnung_alt->id), 'fünf Jahre alte Rechnung fehlt in der Vorauswahl');
ok(!gelistet($liste, $rechnung_spaet->id), 'Rechnung des nächsten Jahres fehlt in der Vorauswahl');

my ($liste_mit_datum) = make_request('ar', 'ar_transactions',
                                     vc => 'customer', open => 1, closed => 1,
                                     transdatefrom => $vor_anf, transdateto => $vor_end);
is(filterwert($liste_mit_datum, 'report_generator_hidden_transdatefrom'), $vor_anf,
   'mitgeschickte Anfangsdaten bleiben in der Liste stehen');
ok(gelistet($liste_mit_datum, $rechnung_alt->id), 'Lesezeichen mit Datum: alte Rechnung wird gelistet');

# Halboffene Lesezeichen. Die Maske lässt jede Seite allein zu, und die Suche
# baut aus beiden Feldern je eine Bedingung — füllt der Helfer die offene
# Gegenseite mit dem laufenden Jahr, wird „alles bis vor fünf Jahren" leer und
# „alles ab vor fünf Jahren" endet still am 31.12.
#
# Das offene Feld ist am Formular der Liste abzulesen, auch wenn die Liste leer
# ist: die Export-Verstecktfelder hängen in html_report.html:75-77 am Block
# SHOW_EXPORT_BUTTONS (SL::ReportGenerator.pm:416), und der ist zwar an
# data_present gekoppelt — gemessen zeichnet die Liste die Felder trotzdem, der
# 1999er-Zeitraum liefert null Zeilen und ein leeres transdatefrom. „kein Feld"
# und „offenes Feld" fallen also nicht zusammen. Der Belegbestand bleibt die
# nachtragende Sicherung: er zeigt, dass die offene Gegenseite wirklich nicht in
# die Suche ging, nicht nur, dass sie im Formular fehlt.
my ($liste_bis) = make_request('ar', 'ar_transactions', vc => 'customer', open => 1, closed => 1,
                               transdateto => $vor_end);
is(tag(filterwert($liste_bis, 'report_generator_hidden_transdatefrom')), '(leer)',
   'Rechnungsliste nur Ende: Anfang bleibt offen');
ok(gelistet($liste_bis, $rechnung_alt->id), 'Rechnungsliste nur Ende: alte Rechnung wird gelistet');
ok(!gelistet($liste_bis, $rechnung_neu->id), 'Rechnungsliste nur Ende: laufendes Jahr bleibt draußen');

my ($liste_ab) = make_request('ar', 'ar_transactions', vc => 'customer', open => 1, closed => 1,
                              transdatefrom => $vor_anf);
is(tag(filterwert($liste_ab, 'report_generator_hidden_transdateto')), '(leer)',
   'Rechnungsliste nur Anfang: Ende bleibt offen');
ok(gelistet($liste_ab, $rechnung_alt->id), 'Rechnungsliste nur Anfang: alte Rechnung wird gelistet');
ok(gelistet($liste_ab, $rechnung_spaet->id), 'Rechnungsliste nur Anfang: Rechnung des nächsten Jahres wird gelistet');

# --- 4) Hauptbuchjournal -------------------------------------

my %journal_filter = (datesort => 'transdate', category => 'X',
                      l_transdate => 'Y', l_reference => 'Y', l_description => 'Y',
                      l_debit => 'Y', l_credit => 'Y', l_accno => 'Y');

my ($journal_liste) = make_request('gl', 'generate_report', %journal_filter);
is(tag(filterwert($journal_liste, 'report_generator_hidden_datefrom')), sprintf('%04d-01-01', $year),
   'Hauptbuch ohne Datum: Anfang auf laufendes Jahr');
is(tag(filterwert($journal_liste, 'report_generator_hidden_dateto')), sprintf('%04d-12-31', $year),
   'Hauptbuch ohne Datum: Ende auf laufendes Jahr');
like($journal_liste, qr{f5-vorauswahl-neu}, 'Buchung des laufenden Jahres steht im Journal');
unlike($journal_liste, qr{f5-vorauswahl-alt}, 'fünf Jahre alte Buchung fehlt im Journal');
unlike($journal_liste, qr{f5-vorauswahl-spaet}, 'Buchung des nächsten Jahres fehlt im Journal');

my ($journal_mit_datum) = make_request('gl', 'generate_report', %journal_filter,
                                       datefrom => $vor_anf, dateto => $vor_end);
like($journal_mit_datum, qr{f5-vorauswahl-alt}, 'Lesezeichen im Hauptbuch: alte Buchung wird gelistet');

# Dasselbe halboffene Paar im Journal: `datefrom`/`dateto` heißen die Felder
# hier, und SL::GL::all_transactions behandelt sie genauso unabhängig.
my ($journal_bis) = make_request('gl', 'generate_report', %journal_filter, dateto => $vor_end);
is(tag(filterwert($journal_bis, 'report_generator_hidden_datefrom')), '(leer)',
   'Hauptbuch nur Ende: Anfang bleibt offen');
like($journal_bis, qr{f5-vorauswahl-alt}, 'Hauptbuch nur Ende: alte Buchung wird gelistet');
unlike($journal_bis, qr{f5-vorauswahl-neu}, 'Hauptbuch nur Ende: laufendes Jahr bleibt draußen');

my ($journal_ab) = make_request('gl', 'generate_report', %journal_filter, datefrom => $vor_anf);
is(tag(filterwert($journal_ab, 'report_generator_hidden_dateto')), '(leer)',
   'Hauptbuch nur Anfang: Ende bleibt offen');
like($journal_ab, qr{f5-vorauswahl-alt}, 'Hauptbuch nur Anfang: alte Buchung wird gelistet');
like($journal_ab, qr{f5-vorauswahl-spaet}, 'Hauptbuch nur Anfang: Buchung des nächsten Jahres wird gelistet');

# --- 5) Aufräumen --------------------------------------------

# Die Zeilen der Rechnungen stehen in orderitems und werden nicht mit der
# Rechnung selbst gelöscht; ohne sie blieben datenlose Posten für spätere Suiten.
for my $rechnung ($rechnung_neu, $rechnung_alt, $rechnung_spaet) {
  $_->delete for grep { defined } @{ $rechnung->invoiceitems }, @{ $rechnung->transactions };
  $rechnung->delete;
}

for my $buchung ($buchung_neu, $buchung_alt, $buchung_spaet) {
  $_->delete for grep { defined } @{ $buchung->transactions };
  $buchung->delete;
}

1;
