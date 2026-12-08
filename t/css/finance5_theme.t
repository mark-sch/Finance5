#!/usr/bin/perl
use strict;
use utf8;
use FindBin;
use File::Spec;
use Test::More tests => 13;

# Die Datei liegt zwei Ebenen unter der Wurzel (t/css/), also zwei Aufwärts.
my $root = File::Spec->catdir($FindBin::Bin, File::Spec->updir, File::Spec->updir);
my $less = File::Spec->catdir($root, 'public', 'css', 'design40', 'less');

sub slurp {
  my ($p) = @_;
  return undef unless -f $p;
  open my $fh, '<:encoding(utf8)', $p or die "$p: $!";
  local $/;
  return <$fh>;
}

my $custom = slurp(File::Spec->catfile($less, 'custom.less'));
my $vars   = slurp(File::Spec->catfile($less, 'custom_less_variables.less'));

like($custom, qr{\@import\s+'finance5/theme\.less'},
     'custom.less bindet das Finance5-Paket ein');

# Alle fünf Contract-Variablen, nicht nur eine: spätere Tasks referenzieren
# @f5-nav-width und @f5-content-max-width, und eine fehlende Variable fällt
# sonst erst beim Bauen auf.
for my $var (qw(f5-primary f5-primary-dark f5-page-bg f5-nav-width
                f5-content-max-width)) {
  like($vars, qr{\@$var\s*:}, "Variable \@$var ist definiert");
}

my $built = slurp(File::Spec->catfile($root, 'public', 'css', 'design40', 'style.css'));

# Aufgelöste Werte statt Markerwort: eine Nadel fällt, sobald die committete
# style.css die erwarteten Bytes nicht enthält. Guarded ist damit genau das,
# was finance5/README.md von jedem Folgetask verlangt — wer LESS anhängt,
# ergänzt die zugehörige Nadel mit. Hängt jemand LESS an und baut neu, ohne
# eine Nadel aufzunehmen, bleibt das hier unbemerkt; das leistet kein Test.
#
# Kein like(): Test::More dumpt den geprüften Wert in die Diagnose, und bei
# 153 KB style.css wäre ein Fehlalarm eine Logflut. index() prüft dieselbe
# Kette, hält sie aber wörtlich fest — genau die Bytes, die der Minifier
# ausliefert.
sub built_contains {
  my ($kette) = @_;
  return defined $built && index($built, $kette) >= 0;
}

ok(built_contains('.finance5-skin{background-color:#eef1f6}'),
   'gebautes CSS enthält den aufgelösten Seitenhintergrund');
ok(built_contains('.finance5-skin a{color:#1b3f77}'),
   'gebautes CSS enthält die aufgelöste Linkfarbe');

# Die Rahmenregeln aus finance5/finance5.less erreichen das gebaute CSS nur
# über den Import in custom.less; beide Nadeln belegen also Regel und Import
# zusammen. Abgetippt sind sie aus dem gebauten Stand, nicht aus dem LESS
# geraten — geschrieben hat sie der Minifier, und nur seine Bytes zählen.
ok(built_contains('.finance5-skin #content{padding-top:.6em}'),
   'gebautes CSS enthält den aufgelösten Inhaltsabstand des Wrappers');

# Die Kopfzeile ist ein id-Element (templates/design40_webpages/menu/header.html:5),
# keine Klasse: die class-Form .frame-header stand zwar im gebauten CSS, traf
# aber kein Element. Diese Nadel hält die ID-Form fest.
ok(built_contains('.finance5-skin #frame-header{background-color:#1b3f77}'),
   'gebautes CSS enthält die aufgelöste Kopfzeilenfarbe des Wrappers');

my $readme = slurp(File::Spec->catfile($less, 'finance5', 'README.md'));
ok(defined $readme, 'README mit Buildweg existiert');
like($readme, qr{lessc}, 'Buildweg ist dokumentiert');
like($readme, qr{Prüfung|assert},
     'README verlangt den built-CSS-Nachweis in jedem Folgetask');
