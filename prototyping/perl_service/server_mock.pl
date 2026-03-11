#!/usr/bin/env perl

use strict;
use warnings;
use utf8;
use IO::Socket::UNIX;
use JSON::PP;

# Autoflush for debugging
$| = 1;

# Config
my $SOCKET_PATH = "/tmp/finance5_api.sock";

# Cleanup
unlink $SOCKET_PATH if -e $SOCKET_PATH;

# Create server
my $server = IO::Socket::UNIX->new(
    Local  => $SOCKET_PATH,
    Type   => SOCK_STREAM,
    Listen => SOMAXCONN,
) or die "Cannot create socket: $!";

chmod 0666, $SOCKET_PATH;
warn "Server started on $SOCKET_PATH\n";

# Signal handlers
$SIG{INT} = $SIG{TERM} = sub { unlink $SOCKET_PATH; exit 0 };

# Main loop
while (my $client = $server->accept()) {
    warn "Client connected\n";
    
    # Read line
    my $data = <$client>;
    chomp $data if $data;
    $data =~ s/\r$// if $data;
    warn "Got: $data\n";
    
    # Process
    my $response;
    eval {
        my $req = JSON::PP->new->utf8->decode($data);
        if ($req->{action} eq 'ping') {
            $response = JSON::PP->new->utf8->encode({status => 'ok', message => 'pong'});
        } elsif ($req->{action} eq 'list_customers') {
            $response = JSON::PP->new->utf8->encode({
                status => 'success',
                count => 3,
                customers => [
                    {id => 1, name => 'Musterfirma GmbH', city => 'Berlin'},
                    {id => 2, name => 'Beispiel AG', city => 'Hamburg'},
                    {id => 3, name => 'Test Kunde e.K.', city => 'Muenchen'},
                ]
            });
        } elsif ($req->{action} eq 'search_customers') {
            $response = JSON::PP->new->utf8->encode({
                status => 'success',
                count => 1,
                customers => [{id => 1, name => 'Musterfirma GmbH', city => 'Berlin'}]
            });
        } elsif ($req->{action} eq 'get_customer') {
            $response = JSON::PP->new->utf8->encode({
                status => 'success',
                customer => {id => $req->{id} || 1, name => 'Musterfirma GmbH', city => 'Berlin'}
            });
        } else {
            $response = JSON::PP->new->utf8->encode({status => 'error', message => 'Unknown action'});
        }
    };
    if ($@) {
        $response = JSON::PP->new->utf8->encode({status => 'error', message => $@});
    }
    
    # Send response with newline
    warn "Sending: $response\n";
    print $client $response . "\n";
    
    # Socket sauber schließen:
    # 1. Flush - wartet bis alles gesendet ist
    # 2. shutdown(2) = SHUT_RDWR - beide Richtungen schließen (FIN senden)
    # 3. close - Socket freigeben
    $client->flush();
    shutdown($client, 2);  # SHUT_RDWR - beide Seiten schließen
    close $client;
    warn "Client disconnected\n\n";
}
