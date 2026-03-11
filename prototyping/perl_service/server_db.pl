#!/usr/bin/env perl

use strict;
use warnings;
use utf8;

use IO::Socket::UNIX;
use JSON::PP;
use DBI;
use FindBin;
use Cwd qw(abs_path);
use File::Spec;

# Projekt-Root zur Compile-Zeit berechnen
my $PROJECT_ROOT;
BEGIN {
    my $bin = $FindBin::Bin;
    $PROJECT_ROOT = abs_path(File::Spec->catdir($bin, '..', '..'));
}

# Autoflush für sofortige Ausgabe
$| = 1;

print "=" x 60 . "\n";
print "Finance5 API Server - Database Mode Only\n";
print "=" x 60 . "\n\n";

# Konfiguration
my $CONFIG_FILE = File::Spec->catfile($PROJECT_ROOT, 'config', 'kivitendo.conf');
my $SOCKET_PATH = "/tmp/finance5_api.sock";

print "[1/5] Loading configuration...\n";
print "      Config file: $CONFIG_FILE\n";

unless (-f $CONFIG_FILE) {
    die "ERROR: Configuration file not found: $CONFIG_FILE\n";
}

my $cfg = eval { parse_ini($CONFIG_FILE) };
if ($@) {
    die "ERROR: Cannot read config: $@\n";
}
print "      Config loaded successfully\n\n";

# DB-Konfiguration auslesen
my $db_host = $cfg->{'authentication/database'}{host} || 'localhost';
my $db_port = $cfg->{'authentication/database'}{port} || 5432;
my $db_user = $cfg->{'authentication/database'}{user} || 'postgres';
my $db_pass = $cfg->{'authentication/database'}{password} || '';
my $auth_db = $cfg->{'authentication/database'}{db} || 'kivitendo_auth';

print "[2/5] Database configuration:\n";
print "      Auth DB: $auth_db\n";
print "      Host:    $db_host:$db_port\n";
print "      User:    $db_user\n";
print "      Password: " . ($db_pass ? "*****" : "(empty)") . "\n\n";

# Verbindung zur Auth-DB testen
print "[3/5] Connecting to authentication database...\n";
my @clients = load_clients($db_host, $db_port, $db_user, $db_pass, $auth_db);

if (!@clients) {
    die "ERROR: No clients found in auth database '$auth_db'!\n" .
        "      Please check:\n" .
        "      - Is PostgreSQL running? (sudo systemctl status postgresql)\n" .
        "      - Does the auth database exist?\n" .
        "      - Are the credentials correct?\n";
}

print "      Found " . scalar(@clients) . " client(s):\n";
foreach my $c (@clients) {
    print "        - $c->{name} (DB: $c->{dbname})\n";
}
print "\n";

# Standard-Client verwenden
my $default_client = $clients[0];
print "[4/5] Using client: $default_client->{name}\n";
print "      Client DB: $default_client->{dbname}\n";
print "      Client Host: " . ($default_client->{dbhost} || $db_host) . ":" . 
      ($default_client->{dbport} || $db_port) . "\n\n";

# Verbindung zur Client-DB herstellen
print "[5/5] Connecting to client database...\n";
my $client_dbh = connect_client_db($default_client);

unless ($client_dbh) {
    die "ERROR: Cannot connect to client database '$default_client->{dbname}'!\n" .
        "      DBI Error: $DBI::errstr\n";
}

# Test-Query ausführen
print "      Testing database connection...\n";
my $test_result = eval {
    my $sth = $client_dbh->prepare("SELECT COUNT(*) FROM customer WHERE obsolete = FALSE");
    $sth->execute();
    my ($count) = $sth->fetchrow_array();
    $sth->finish();
    $count;
};

if ($@) {
    die "ERROR: Database test query failed: $@\n";
}

print "      Database connection: OK\n";
print "      Active customers in database: $test_result\n\n";

# Socket erstellen
print "[INIT] Creating Unix Domain Socket...\n";
unlink $SOCKET_PATH if -e $SOCKET_PATH;

my $server = IO::Socket::UNIX->new(
    Local  => $SOCKET_PATH,
    Type   => SOCK_STREAM,
    Listen => SOMAXCONN,
) or die "ERROR: Cannot create socket: $!\n";

chmod 0666, $SOCKET_PATH;

print "      Socket: $SOCKET_PATH\n";
print "      Status: LISTENING\n\n";

print "=" x 60 . "\n";
print "Server ready - Waiting for connections\n";
print "Press Ctrl+C to stop\n";
print "=" x 60 . "\n\n";

# Signal Handler
$SIG{INT} = $SIG{TERM} = sub { 
    print "\n[SHUTDOWN] Closing database connection...\n";
    $client_dbh->disconnect if $client_dbh;
    print "[SHUTDOWN] Removing socket...\n";
    unlink $SOCKET_PATH;
    print "[SHUTDOWN] Server stopped\n";
    exit 0;
};

# Main loop
while (my $client = $server->accept()) {
    my $client_info = sprintf("%s", $client->peername() // 'unknown');
    warn "[REQUEST] New connection from $client_info\n";
    
    eval {
        # Request lesen
        my $data = <$client>;
        unless (defined $data) {
            warn "[REQUEST] Empty request, closing\n";
            return;
        }
        
        chomp $data;
        $data =~ s/\r$//;
        
        warn "[REQUEST] Data: $data\n";
        
        # Verarbeiten
        my $response = handle_request($data);
        warn "[RESPONSE] $response\n";
        
        # Senden
        print $client $response . "\n";
        $client->flush();
    };
    
    if ($@) {
        warn "[ERROR] Request handler failed: $@\n";
        eval {
            print $client JSON::PP->new->utf8->encode({
                status => 'error',
                message => "Internal server error"
            }) . "\n";
        };
    }
    
    close $client;
    warn "[REQUEST] Connection closed\n\n";
}

# Request Handler
sub handle_request {
    my ($raw_data) = @_;
    my $json = JSON::PP->new->utf8;
    
    unless ($raw_data) {
        return $json->encode({status => 'error', message => 'Empty request'});
    }
    
    my $request = eval { $json->decode($raw_data) };
    unless ($request) {
        return $json->encode({status => 'error', message => 'Invalid JSON'});
    }
    
    my $action = $request->{action};
    warn "[ACTION] $action\n";
    
    if ($action eq 'ping') {
        return $json->encode({
            status => 'ok', 
            message => 'pong',
            client => $default_client->{dbname},
            database => 'connected',
        });
    }
    elsif ($action eq 'list_customers') {
        return list_customers($request);
    }
    elsif ($action eq 'search_customers') {
        return search_customers($request);
    }
    elsif ($action eq 'get_customer') {
        return get_customer($request);
    }
    elsif ($action eq 'get_customer_count') {
        return get_customer_count();
    }
    else {
        return $json->encode({status => 'error', message => "Unknown action: $action"});
    }
}

# DB-Funktionen

sub list_customers {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    my $limit = $req->{limit} || 50;
    
    my $sql = qq{
        SELECT id, customernumber, name, street, zipcode, city, 
               email, phone, fax, taxnumber, country, iban, bic,
               discount, creditlimit, notes
        FROM customer
        WHERE obsolete = FALSE
        ORDER BY name
        LIMIT ?
    };
    
    my $customers = eval {
        $client_dbh->selectall_arrayref($sql, {Slice => {}}, $limit);
    };
    
    if ($@) {
        warn "[DB ERROR] list_customers: $@\n";
        return $json->encode({status => 'error', message => "Database error: $@"});
    }
    
    return $json->encode({
        status => 'success',
        count  => scalar(@$customers),
        customers => $customers,
    });
}

sub search_customers {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    my $query = $req->{query} // '';
    my $limit = $req->{limit} || 20;
    
    unless ($query =~ /\S/) {
        return $json->encode({status => 'error', message => 'Empty search query'});
    }
    
    my $term = "%$query%";
    
    my $sql = qq{
        SELECT id, customernumber, name, city, email, phone
        FROM customer
        WHERE obsolete = FALSE
          AND (name ILIKE ? OR customernumber ILIKE ? OR email ILIKE ? OR city ILIKE ?)
        ORDER BY name
        LIMIT ?
    };
    
    my $customers = eval {
        $client_dbh->selectall_arrayref(
            $sql, 
            {Slice => {}}, 
            $term, $term, $term, $term, $limit
        );
    };
    
    if ($@) {
        warn "[DB ERROR] search_customers: $@\n";
        return $json->encode({status => 'error', message => "Database error: $@"});
    }
    
    return $json->encode({
        status => 'success',
        query  => $query,
        count  => scalar(@$customers),
        customers => $customers,
    });
}

sub get_customer {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    my $id = $req->{id};
    
    unless ($id && $id =~ /^\d+$/) {
        return $json->encode({status => 'error', message => 'Invalid or missing id parameter'});
    }
    
    my $sql = qq{
        SELECT id, customernumber, name, street, zipcode, city, country,
               email, phone, fax, taxnumber, iban, bic, notes,
               discount, creditlimit, language_id, payment_id, 
               business_id, taxzone_id, currency_id
        FROM customer
        WHERE id = ? AND obsolete = FALSE
    };
    
    my $customer = eval {
        $client_dbh->selectrow_hashref($sql, undef, $id);
    };
    
    if ($@) {
        warn "[DB ERROR] get_customer: $@\n";
        return $json->encode({status => 'error', message => "Database error: $@"});
    }
    
    unless ($customer) {
        return $json->encode({status => 'error', message => "Customer not found: $id"});
    }
    
    return $json->encode({
        status => 'success',
        customer => $customer,
    });
}

sub get_customer_count {
    my $json = JSON::PP->new->utf8->canonical;
    
    my $count = eval {
        my $sth = $client_dbh->prepare("SELECT COUNT(*) FROM customer WHERE obsolete = FALSE");
        $sth->execute();
        my ($c) = $sth->fetchrow_array();
        $sth->finish();
        $c;
    };
    
    if ($@) {
        return $json->encode({status => 'error', message => "Database error: $@"});
    }
    
    return $json->encode({
        status => 'success',
        count => $count,
    });
}

# Hilfsfunktionen

sub load_clients {
    my ($host, $port, $user, $pass, $auth_db) = @_;
    
    print "      Connecting to $auth_db...\n";
    
    my $dsn = "dbi:Pg:dbname=$auth_db;host=$host;port=$port";
    my $dbh = DBI->connect($dsn, $user, $pass, {
        RaiseError => 0,
        PrintError => 0,
        pg_enable_utf8 => 1,
    });
    
    unless ($dbh) {
        die "DBI connect failed: $DBI::errstr\n";
    }
    
    print "      Connection established\n";
    
    # Prüfen welche Schemas existieren
    print "      Searching for 'clients' table...\n";
    
    # Mögliche Tabellennamen und Schemas probieren
    my @table_options = (
        ['auth', 'clients'],      # auth.clients
        ['public', 'clients'],    # public.clients
        [undef, 'clients'],       # clients (default schema)
    );
    
    my ($found_schema, $found_table);
    foreach my $opt (@table_options) {
        my ($schema, $table) = @$opt;
        print "        Checking: " . ($schema ? "$schema.$table" : $table) . "... ";
        
        my $sth = $dbh->table_info(undef, $schema, $table, 'TABLE');
        if ($sth && $sth->fetchrow_array) {
            print "FOUND\n";
            $found_schema = $schema;
            $found_table = $table;
            last;
        }
        print "not found\n";
    }
    
    unless ($found_table) {
        $dbh->disconnect;
        die "Table 'clients' not found in any schema (tried: auth, public, default)\n";
    }
    
    my $table_name = $found_schema ? "$found_schema.$found_table" : $found_table;
    print "      Using table: $table_name\n";
    
    # Clients laden
    my $sql = "SELECT id, name, dbname, dbhost, dbport, dbuser, dbpasswd FROM $table_name";
    
    # Prüfen ob 'removed' Spalte existiert
    my $has_removed = 0;
    my $col_sth = $dbh->column_info(undef, $found_schema, $found_table, 'removed');
    $has_removed = 1 if $col_sth && $col_sth->fetchrow_array;
    
    if ($has_removed) {
        $sql .= " WHERE NOT COALESCE(removed, FALSE)";
    }
    
    $sql .= " ORDER BY id";
    
    print "      Query: $sql\n";
    
    my $clients = $dbh->selectall_arrayref($sql, { Slice => {} });
    
    if ($@ || !$clients) {
        $dbh->disconnect;
        die "Failed to load clients: " . ($dbh->errstr || $@) . "\n";
    }
    
    $dbh->disconnect;
    return @$clients;
}

sub connect_client_db {
    my ($client) = @_;
    
    my $host = $client->{dbhost} || 'localhost';
    # WICHTIG: Verwende den Port aus der Config (für Tunnel), nicht aus auth.clients
    my $port = $db_port || $client->{dbport} || 5432;
    my $dbname = $client->{dbname};
    my $user = $client->{dbuser};
    my $pass = $client->{dbpasswd};
    
    print "      Host: $host\n";
    print "      Port: $port (auth.clients hat: " . ($client->{dbport} || 'default') . ")\n";
    print "      Database: $dbname\n";
    print "      User: $user\n";
    
    my $dsn = "dbi:Pg:dbname=$dbname;host=$host;port=$port";
    
    my $dbh = DBI->connect($dsn, $user, $pass, {
        RaiseError => 0,
        PrintError => 1,
        pg_enable_utf8 => 1,
    });
    
    return $dbh;
}

sub parse_ini {
    my ($file) = @_;
    my %config;
    my $section;
    
    open my $fh, '<', $file or die "Cannot open $file: $!";
    while (<$fh>) {
        chomp;
        next if /^\s*$/;
        next if /^\s*#/;
        next if /^\s*;/;
        
        if (/^\s*\[([^\]]+)\]\s*$/) {
            $section = $1;
            next;
        }
        
        if (/^\s*([^=]+?)\s*=\s*(.*)$/ && $section) {
            my ($key, $val) = ($1, $2);
            $val =~ s/^\s+//;
            $val =~ s/\s+$//;
            $config{$section}{$key} = $val;
        }
    }
    close $fh;
    return \%config;
}
