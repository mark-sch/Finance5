#!/usr/bin/perl
use strict;
use utf8;
use Test::More tests => 5;

my $less = 'public/css/design40/less';

sub slurp { my ($p) = @_; open my $fh, '<:encoding(utf8)', $p or die "$p: $!"; local $/; <$fh> }

my $custom = slurp("$less/custom.less");
my $vars   = slurp("$less/custom_less_variables.less");

like($custom, qr{\@import\s+'finance5/theme\.less'},  'custom.less bindet das Finance5-Paket ein');
like($vars,   qr{\@f5-primary\s*:},                   'Finance5-Variablen sind definiert');

ok(-f "$less/finance5/theme.less", 'Theme-Datei existiert');

my $built = slurp('public/css/design40/style.css');
like($built, qr/finance5-skin/, 'generiertes CSS enthält den Skin-Marker');

my $readme = slurp("$less/finance5/README.md");
like($readme, qr/lessc/, 'Buildweg ist dokumentiert');
