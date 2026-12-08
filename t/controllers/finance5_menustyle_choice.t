#!/usr/bin/perl
use strict;
use utf8;
use FindBin;
use File::Spec;
use Test::More tests => 6;

my $root = File::Spec->catdir($FindBin::Bin, File::Spec->updir, File::Spec->updir);

sub slurp {
  my ($p) = @_;
  return undef unless -f $p;
  open my $fh, '<:encoding(utf8)', $p or die "$p: $!";
  local $/;
  return <$fh>;
}

my $admin = slurp(File::Spec->catfile($root, 'SL', 'Controller', 'Admin.pm'));
my $page  = slurp(File::Spec->catfile($root, 'templates', 'design40_webpages',
                                      'am', 'config.html'));

# index() statt like(): Test::More dumpt den geprüften Wert in die Diagnose, und
# ein Fehlalarm auf Admin.pm wäre ein Dump von 600 Zeilen. Vorgehen wie
# t/css/finance5_theme.t:42.
ok(index($admin, "'finance5'") >= 0, 'Admin.pm bietet finance5 als Menüstil an');
ok(index($page,  'finance5')    >= 0, 'Die Benutzermaske zeigt finance5 in der Auswahl');

# Die Liste liegt an zwei Stellen: einmal als Datenquelle der
# Admin-Benutzermaske (init_all_menustyles), einmal hartgeschrieben in den
# Benutzereinstellungen. Nur eine von beiden zu ändern ergibt einen Stil, der
# sich wählen, aber nicht speichern lässt.
my ($admin_block) = $admin =~ m{(sub \Qinit_all_menustyles\E.*?\n\})}s;
my ($page_block)  = $page  =~ m{(<select name="menustyle".*?</select>)}is;

my @admin_styles = ( $admin_block // '' ) =~ m{\bid\s*=>\s*'([^']*)'}g;
my @page_styles  = ( $page_block  // '' ) =~ m{<option value="([^"]*)"}g;

is_deeply([ sort @admin_styles ], [ sort @page_styles ],
          'beide Auswahllisten nennen dieselben Menüstile');

# SL/Layout/Design40Switch.pm:6-20 bindet Templatepfad und CSS-Fallback an
# stylesheet ~ design40. Ohne den Hinweis bekäme ein Benutzer mit einem anderen
# Stylesheet die Kette ohne das Theme.
my ($page_row) = $page =~ m{<th>\[% 'Setup Menu'[^\n]*</th>(.*?)</tr>}s;
like($page_row // '', qr{design40\.css},
     'die Zeile zum Menüstil nennt die Bindung an design40.css');

my ($finance5_option) = ($page_block // '') =~ m{(<option value="finance5".*?</option>)}is;
like($finance5_option // '', qr{\$T8},
     'die Beschriftung von finance5 läuft über die Locale');

# Nachgeprüfte Abgrenzung: die dritte Maske bezieht ihre Auswahl aus
# all_menustyles und braucht deshalb keine eigene Ergänzung.
my $user_mask = slurp(File::Spec->catfile($root, 'templates', 'design40_webpages',
                                          'admin', 'edit_user.html'));
like($user_mask // '', qr{all_menustyles},
     'die Admin-Benutzermaske folgt derselben Datenquelle');
