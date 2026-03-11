#!/usr/bin/env perl
use strict;
use warnings;
use utf8;

$ENV{PGSSLMODE} = 'disable';

use IO::Socket::UNIX;
use JSON::PP;
use DBI;
use FindBin;
use Cwd qw(realpath);
use File::Spec;
use DateTime;
use PDF::API2;
use Encode qw(encode_utf8);
use MIME::Base64;

my $PROJECT_ROOT;
BEGIN {
    # Bestimme das Verzeichnis des Skripts
    my $script_path = $0;
    unless (File::Spec->file_name_is_absolute($script_path)) {
        # $ENV{PWD} enthält den Pfad OHNE Symlinks aufzulösen (im Gegensatz zu getcwd)
        my $cwd = $ENV{PWD} || Cwd::getcwd();
        $script_path = File::Spec->catfile($cwd, $script_path);
    }
    my $bin = (File::Spec->splitpath($script_path))[1];
    $bin =~ s|/$||;
    
    # 2 Ebenen hoch: perl_service -> prototyping -> [Finance5|kivitendo-erp]
    # Pfadkomponenten manipulieren statt '..' zu verwenden (damit bleibt Symlink erhalten)
    my @dirs = File::Spec->splitdir($bin);
    pop @dirs while @dirs && ($dirs[-1] eq '' || $dirs[-1] eq '/');  # trailing leer/'' entfernen
    pop @dirs;  # perl_service entfernen
    pop @dirs;  # prototyping entfernen
    $PROJECT_ROOT = File::Spec->catdir(@dirs);
    unshift @INC, 
        File::Spec->catdir($PROJECT_ROOT, 'modules', 'fallback'),
        File::Spec->catdir($PROJECT_ROOT, 'modules', 'override'),
        File::Spec->catdir($PROJECT_ROOT, 'modules'),
        $PROJECT_ROOT;
}

# Temporärer Warn-Handler um YAML::Base Warnungen zu filtern
{
    local $SIG{__WARN__} = sub {
        my $msg = shift;
        return if $msg =~ /Redundant argument in sprintf/;
        warn $msg;
    };
    
    print "Loading Finance5 modules...\n";
    print "  Loading SL::DB...\n";
    eval { require SL::DB; SL::DB->import(); };
    die "ERROR: $@" if $@;
    print "  SL::DB loaded\n";
    
    for my $mod (qw(SL::DB::Customer SL::DB::Manager::Customer SL::DB::Contact SL::DB::Shipto SL::DB::Order SL::DB::Manager::Order SL::DB::OrderItem)) {
        print "  Loading $mod...\n";
        eval "require $mod; $mod->import();";
        print $@ ? "  WARNING: $mod\n" : "  OK: $mod\n";
    }
}

$| = 1;

# Config
print "\n================================================================\n";
print "Finance5 UDS Server - Mit SL:: Business Logic API\n";
print "================================================================\n\n";

print "[1/4] Loading configuration...\n";
my $CONFIG_FILE = File::Spec->catfile($PROJECT_ROOT, 'config', 'kivitendo.conf');
print "      Config: $CONFIG_FILE\n";
die "Config not found" unless -f $CONFIG_FILE;

my $cfg = parse_ini($CONFIG_FILE);
my $host = $cfg->{'authentication/database'}{host} || 'localhost';
my $port = $cfg->{'authentication/database'}{port} || 5432;
my $user = $cfg->{'authentication/database'}{user} || 'postgres';
my $pass = $cfg->{'authentication/database'}{password} || '';
my $auth_db = $cfg->{'authentication/database'}{db} || 'kivitendo_auth';

my $dsn = "dbi:Pg:dbname=$auth_db;host=$host;port=$port";
my $dbh = DBI->connect($dsn, $user, $pass, {RaiseError => 1});
my $client = $dbh->selectrow_hashref("SELECT dbname, dbhost, dbport, dbuser, dbpasswd FROM auth.clients ORDER BY id LIMIT 1");
$dbh->disconnect;
die "No client" unless $client;

%::myconfig = (
    dbname => $client->{dbname},
    dbhost => ($client->{dbhost} && $client->{dbhost} ne 'localhost') ? $client->{dbhost} : $host,
    dbport => ($client->{dbport} && $client->{dbport} != 5432) ? $client->{dbport} : $port,
    dbuser => $client->{dbuser},
    dbpasswd => $client->{dbpasswd},
);

SL::DB->register_db(
    domain => 'KIVITENDO', type => 'KIVITENDO_DEFAULT', driver => 'Pg',
    database => $::myconfig{dbname}, host => $::myconfig{dbhost}, port => $::myconfig{dbport},
    username => $::myconfig{dbuser}, password => $::myconfig{dbpasswd},
    connect_options => { pg_enable_utf8 => 1 },
);
SL::DB->default_domain('KIVITENDO');
SL::DB->default_type('KIVITENDO_DEFAULT');
print "      Rose::DB initialized\n\n";

# DB Test
print "[2/4] Testing database connection...\n";
my $test_dsn = "dbi:Pg:dbname=$::myconfig{dbname};host=$::myconfig{dbhost};port=$::myconfig{dbport}";
my $test_dbh = DBI->connect($test_dsn, $::myconfig{dbuser}, $::myconfig{dbpasswd}, {RaiseError => 1});
my ($test) = $test_dbh->selectrow_array("SELECT COUNT(*) FROM customer WHERE obsolete = FALSE");
$test_dbh->disconnect;
print "      Connection: OK\n      Active customers: $test\n\n";

# Socket
print "[3/4] Creating Unix Domain Socket...\n";
my $SOCKET_PATH = "/tmp/finance5_api.sock";
unlink $SOCKET_PATH if -e $SOCKET_PATH;
my $server = IO::Socket::UNIX->new(Local => $SOCKET_PATH, Type => SOCK_STREAM, Listen => SOMAXCONN)
    or die "Cannot create socket: $!\n";
chmod 0666, $SOCKET_PATH;
print "      Socket: $SOCKET_PATH\n\n";

# Server ready
print "[4/4] Server ready\n";
print "================================================================\n";
print "Press Ctrl+C to stop\n";
print "================================================================\n\n";

$SIG{INT} = $SIG{TERM} = sub { unlink $SOCKET_PATH; exit 0; };

# Main loop
while (my $client = $server->accept()) {
    eval {
        my $data = <$client>;
        return unless defined $data;
        chomp $data;
        $data =~ s/\r$//;
        warn "[REQUEST] $data\n";
        
        my $json = JSON::PP->new->utf8;
        my $req = eval { $json->decode($data) };
        my $res = $req ? handle_request($req) : $json->encode({status => 'error', message => 'Invalid JSON'});
        
        warn "[RESPONSE] $res\n";
        print $client "$res\n";
        $client->flush();
    };
    warn "[ERROR] $@\n" if $@;
    close $client;
    warn "[DONE]\n\n";
}

sub parse_ini {
    my ($file) = @_;
    my (%config, $section);
    open my $fh, '<', $file or die $!;
    while (<$fh>) {
        chomp;
        next if /^\s*$/ || /^\s*#/;
        if (/^\s*\[([^\]]+)\]\s*$/) { $section = $1; next; }
        if (/^\s*([^=]+?)\s*=\s*(.*)$/ && $section) {
            $config{$section}{$1} = $2;
        }
    }
    close $fh;
    return \%config;
}

sub handle_request {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8;
    my $action = $req->{action};
    
    if ($action eq 'ping') {
        return $json->encode({status => 'ok', message => 'pong'});
    }
    elsif ($action eq 'list_customers') {
        return list_customers($req);
    }
    elsif ($action eq 'search_customers') {
        return search_customers($req);
    }
    elsif ($action eq 'get_customer') {
        return get_customer($req);
    }
    elsif ($action eq 'count' || $action eq 'get_customer_count') {
        return count_customers($req);
    }
    elsif ($action eq 'list_quotations') {
        return list_quotations($req);
    }
    elsif ($action eq 'list_quotations_customer') {
        return list_quotations_customer($req);
    }
    elsif ($action eq 'get_quotation') {
        return get_quotation($req);
    }
    elsif ($action eq 'get_quotation_pdf') {
        return get_quotation_pdf($req);
    }
    else {
        return $json->encode({status => 'error', message => "Unknown: $action"});
    }
}

sub list_customers {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    my $result;
    eval {
        my $customers = SL::DB::Manager::Customer->get_all(query => [ obsolete => 0 ], sort_by => 'name', limit => ($req->{limit} || 50));
        my @r = map { {id => $_->id, customernumber => $_->customernumber, name => $_->name, city => $_->city} } @$customers;
        $result = $json->encode({status => 'success', count => scalar(@r), customers => \@r});
    };
    return $json->encode({status => 'error', message => $@}) if $@;
    return $result;
}

sub search_customers {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    my $query = $req->{query} // '';
    return $json->encode({status => 'error', message => 'Empty query'}) unless $query =~ /\S/;
    
    my $result;
    eval {
        my $customers = SL::DB::Manager::Customer->get_all(
            query => [ obsolete => 0, or => [ name => { ilike => "%$query%" }, customernumber => { ilike => "%$query%" } ] ],
            sort_by => 'name', limit => ($req->{limit} || 20)
        );
        my @r = map { {id => $_->id, customernumber => $_->customernumber, name => $_->name, city => $_->city} } @$customers;
        $result = $json->encode({status => 'success', query => $query, count => scalar(@r), customers => \@r});
    };
    return $json->encode({status => 'error', message => $@}) if $@;
    return $result;
}

sub get_customer {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    # Unterstützt sowohl ID als auch customernumber
    my $id = $req->{id};
    my $number = $req->{customernumber} || $req->{number};
    
    return $json->encode({status => 'error', message => 'Missing id or customernumber'}) 
        unless ($id && $id =~ /^\d+$/) || $number;
    
    my $result;
    eval {
        my $c;
        if ($id) {
            $c = SL::DB::Manager::Customer->find_by(id => $id);
        } else {
            $c = SL::DB::Manager::Customer->find_by(customernumber => $number);
        }
        unless ($c) {
            $result = $json->encode({status => 'error', message => 'Not found'});
            return;
        }
        $result = $json->encode({status => 'success', customer => {
            id => $c->id, customernumber => $c->customernumber, name => $c->name,
            street => $c->street, zipcode => $c->zipcode, city => $c->city, 
            email => $c->email, phone => $c->phone, fax => $c->fax
        }});
    };
    return $json->encode({status => 'error', message => $@}) if $@;
    return $result;
}

sub count_customers {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    my $result;
    eval {
        my $count = SL::DB::Manager::Customer->get_all_count(query => [ obsolete => 0 ]);
        $result = $json->encode({status => 'success', count => $count});
    };
    return $json->encode({status => 'error', message => $@}) if $@;
    return $result;
}

sub list_quotations {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    my $result;
    eval {
        my $quotations = SL::DB::Manager::Order->get_all(
            query => [ quotation => 1 ], sort_by => 'transdate DESC', limit => ($req->{limit} || 50),
            with_objects => ['customer']
        );
        my @r = map { {
            id => $_->id, quonumber => $_->quonumber,
            transdate => $_->transdate ? $_->transdate->ymd : undef,
            reqdate => $_->reqdate ? $_->reqdate->ymd : undef,
            amount => $_->amount, netamount => $_->netamount,
            closed => $_->closed ? 1 : 0,
            customer => $_->customer ? { customernumber => $_->customer->customernumber, name => $_->customer->name } : undef
        } } @$quotations;
        $result = $json->encode({status => 'success', count => scalar(@r), quotations => \@r});
    };
    return $json->encode({status => 'error', message => $@}) if $@;
    return $result;
}

sub list_quotations_customer {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    my $customer_number = $req->{customernumber} || $req->{customer_number};
    
    return $json->encode({status => 'error', message => 'Missing customernumber'}) unless $customer_number;
    
    my $result;
    eval {
        # Kunde über Kundennummer finden
        my $customer = SL::DB::Manager::Customer->find_by(customernumber => $customer_number, obsolete => 0);
        unless ($customer) {
            $result = $json->encode({status => 'error', message => "Customer not found: $customer_number"});
            return;
        }
        
        my $quotations = SL::DB::Manager::Order->get_all(
            query => [ quotation => 1, customer_id => $customer->id ],
            sort_by => 'transdate DESC', limit => ($req->{limit} || 50)
        );
        my @r = map { {
            id => $_->id, quonumber => $_->quonumber,
            transdate => $_->transdate ? $_->transdate->ymd : undef,
            amount => $_->amount, closed => $_->closed ? 1 : 0
        } } @$quotations;
        $result = $json->encode({status => 'success', customer_number => $customer_number, count => scalar(@r), quotations => \@r});
    };
    return $json->encode({status => 'error', message => $@}) if $@;
    return $result;
}

sub get_quotation {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    # Unterstützt sowohl ID als auch quonumber
    my $id = $req->{id};
    my $number = $req->{quonumber} || $req->{number};
    
    warn "[DEBUG get_quotation] id=" . ($id||'undef') . " number=" . ($number||'undef') . "\n";
    
    return $json->encode({status => 'error', message => 'Missing id or quonumber'}) 
        unless ($id && $id =~ /^\d+$/) || $number;
    
    warn "[DEBUG get_quotation] Starte Suche...\n";
    
    my $result;
    eval {
        my $q;
        if ($id) {
            warn "[DEBUG get_quotation] Suche nach id=$id\n";
            $q = SL::DB::Manager::Order->find_by(id => $id, quotation => 1);
        } else {
            warn "[DEBUG get_quotation] Suche nach quonumber=$number\n";
            $q = SL::DB::Manager::Order->find_by(quonumber => $number, quotation => 1);
            warn "[DEBUG get_quotation] Ergebnis: " . ($q ? "gefunden (id=" . $q->id . ")" : "NICHT GEFUNDEN") . "\n";
        }
        
        unless ($q) {
            warn "[DEBUG get_quotation] Rückgabe: Not found\n";
            $result = $json->encode({status => 'error', message => 'Not found'});
            return;
        }
        
        warn "[DEBUG get_quotation] Lade customer...\n";
        
        my $c = eval { $q->customer };
        warn "[DEBUG get_quotation] Customer geladen: " . ($c ? $c->name : 'undef') . ($@ ? " (ERROR: $@)" : "") . "\n";
        
        warn "[DEBUG get_quotation] Lade orderitems...\n";
        my $items_ref = eval { $q->orderitems };
        warn "[DEBUG get_quotation] Orderitems: " . (defined $items_ref ? scalar(@$items_ref) . " items" : "ERROR: $@") . "\n";
        
        my @items;
        if ($items_ref) {
            @items = map { {
                description => $_->description, qty => $_->qty, 
                sellprice => $_->sellprice, unit => $_->unit, discount => $_->discount
            } } @$items_ref;
        }
        
        warn "[DEBUG get_quotation] Baue Response...\n";
        $result = $json->encode({status => 'success', quotation => {
            id => $q->id, quonumber => $q->quonumber, ordnumber => $q->ordnumber,
            transdate => $q->transdate ? $q->transdate->ymd : undef,
            reqdate => $q->reqdate ? $q->reqdate->ymd : undef,
            amount => $q->amount, netamount => $q->netamount,
            notes => $q->notes, intnotes => $q->intnotes,
            closed => $q->closed ? 1 : 0,
            customer => $c ? { customernumber => $c->customernumber, name => $c->name, city => $c->city } : undef,
            items => \@items, item_count => scalar(@items)
        }});
        warn "[DEBUG get_quotation] Response Länge=" . length($result) . "\n";
    };
    if ($@) {
        warn "[DEBUG get_quotation] ERROR in eval: $@\n";
        return $json->encode({status => 'error', message => $@});
    }
    return $result;
}

sub get_quotation_pdf {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    # Unterstützt sowohl ID als auch quonumber
    my $id = $req->{id};
    my $number = $req->{quonumber} || $req->{number};
    
    return $json->encode({status => 'error', message => 'Missing id or quonumber'}) 
        unless ($id && $id =~ /^\d+$/) || $number;
    
    my $quotation;
    if ($id) {
        $quotation = eval { SL::DB::Manager::Order->find_by(id => $id, quotation => 1) };
    } else {
        $quotation = eval { SL::DB::Manager::Order->find_by(quonumber => $number, quotation => 1) };
    }
    return $json->encode({status => 'error', message => 'Quotation not found'}) unless $quotation;
    
    my $customer = $quotation->customer;
    return $json->encode({status => 'error', message => 'No customer'}) unless $customer;
    
    # PDF erstellen
    my $pdf = PDF::API2->new();
    my $page = $pdf->page();
    $page->mediabox('A4');
    
    my $font_bold = $pdf->corefont('Helvetica-Bold');
    my $font = $pdf->corefont('Helvetica');
    
    my $text = $page->text();
    $text->font($font_bold, 24);
    $text->translate(50, 800);
    $text->text('A N G E B O T');
    
    $text->font($font, 10);
    $text->translate(400, 800);
    $text->text('Nr.: ' . ($quotation->quonumber || ''));
    
    $text->translate(50, 750);
    $text->font($font_bold, 11);
    $text->text('Kunde:');
    
    $text->font($font, 10);
    my $y = 735;
    for my $line ($customer->name, $customer->street, ($customer->zipcode||'') . ' ' . ($customer->city||'')) {
        $text->translate(50, $y);
        $text->text(encode_utf8($line || ''));
        $y -= 15;
    }
    
    # Header Positionen
    $y = 660;
    $text->font($font_bold, 10);
    $text->translate(50, $y);
    $text->text('Pos.');
    $text->translate(90, $y);
    $text->text('Bezeichnung');
    $text->translate(350, $y);
    $text->text('Menge');
    $text->translate(420, $y);
    $text->text('Preis');
    $text->translate(500, $y);
    $text->text('Gesamt');
    
    $y -= 20;
    $text->font($font, 9);
    my $pos = 1;
    my $total = 0;
    
    for my $item (@{$quotation->orderitems || []}) {
        last if $y < 200;
        my $line_total = ($item->qty || 0) * ($item->sellprice || 0);
        $total += $line_total;
        
        my $desc = $item->description || '';
        $desc = substr($desc, 0, 35) if length($desc) > 35;
        
        $text->translate(50, $y);
        $text->text($pos++);
        $text->translate(90, $y);
        $text->text(encode_utf8($desc));
        $text->translate(350, $y);
        $text->text($item->qty || 0);
        $text->translate(420, $y);
        $text->text(sprintf('%.2f', $item->sellprice || 0));
        $text->translate(500, $y);
        $text->text(sprintf('%.2f', $line_total));
        $y -= 15;
    }
    
    # Summe
    $text->font($font_bold, 11);
    $text->translate(420, $y - 20);
    $text->text(sprintf('Gesamt: %.2f EUR', $quotation->amount || $total));
    
    # Speichern
    my $pdf_path = '/tmp/angebot_' . ($quotation->quonumber || 'unknown') . '.pdf';
    $pdf->saveas($pdf_path);
    $pdf->end();
    
    open(my $fh, '<:raw', $pdf_path) or return $json->encode({status => 'error', message => 'Cannot read PDF'});
    my $pdf_data = do { local $/; <$fh> };
    close($fh);
    unlink($pdf_path);
    
    return $json->encode({
        status => 'success',
        source => 'PDF::API2',
        quotation => {id => $quotation->id, quonumber => $quotation->quonumber, customer => $customer->name},
        pdf => {
            filename => 'Angebot_' . ($quotation->quonumber || 'unknown') . '.pdf',
            size_bytes => length($pdf_data),
            base64 => encode_base64($pdf_data, '')
        }
    });
}

1;
