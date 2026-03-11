# LaTeX-Template Integration für Finance5 API

## Problem
Die aktuelle Implementierung verwendet PDF::API2 für die PDF-Generierung. Für Production sollte das Finance5-Template-System mit LaTeX verwendet werden.

## Lösung: SL::Template::LaTeX Integration

### Benötigte Perl-Module
```bash
# System-Pakete
texlive-latexextra
texlive-fonts-recommended
texlive-lang-german

# Perl-Module (sind meist schon installiert)
SL::Template::LaTeX
SL::Template::Simple
SL::Form
SL::DB::Default
```

### Implementierung

Die Funktion `get_quotation_pdf_rose` muss wie folgt implementiert werden:

```perl
sub get_quotation_pdf_rose {
    my ($req) = @_;
    my $json = JSON::PP->new->utf8->canonical;
    my $id = $req->{id};
    my $template_name = $req->{template} || 'sales_quotation';
    
    return $json->encode({status => 'error', message => 'Invalid id'})
        unless $id && $id =~ /^\d+$/;
    
    eval {
        # Angebot laden
        my $quotation = SL::DB::Manager::Order->find_by(id => $id, quotation => 1);
        return $json->encode({status => 'error', message => 'Quotation not found'}) unless $quotation;
        return $json->encode({status => 'error', message => 'No customer'}) unless $quotation->customer_id;
        
        my $customer = $quotation->customer;
        my $filename = sprintf('Angebot_%s_%s.pdf', $quotation->quonumber || $id, $customer->name =~ s/[^\w-]/_/gr);
        
        # Template-Datei
        my $template_file = (-f "$PROJECT_ROOT/templates/think5/$template_name.tex") 
            ? "$template_name.tex" 
            : 'sales_quotation.tex';
        
        # Temp-Verzeichnis
        my $userspath = "$PROJECT_ROOT/users";
        my ($tex_fh, $tex_file) = File::Temp::tempfile('f5api-printXXXXXX', SUFFIX => '.tex', DIR => $userspath);
        my $pdf_file = $tex_file =~ s/\.tex$/.pdf/r;
        
        # Form-Objekt mit Daten füllen
        my $form = Form->new('');
        $form->{cwd} = $PROJECT_ROOT;
        $form->{IN} = $template_file;
        $form->{tmpfile} = $tex_file;
        $form->{templates} = "$PROJECT_ROOT/templates/think5";
        $form->{tmpdir} = $userspath;
        
        # Kundendaten
        $form->{$_} = $customer->$_ || '' for qw(name street zipcode city country customernumber email phone fax contact);
        
        # Angebotsdaten
        $form->{quonumber} = $quotation->quonumber || '';
        $form->{transdate} = $quotation->transdate ? $quotation->transdate->ymd : '';
        $form->{reqdate} = $quotation->reqdate ? $quotation->reqdate->ymd : '';
        $form->{notes} = $quotation->notes || '';
        $form->{amount} = $quotation->amount || 0;
        $form->{netamount} = $quotation->netamount || 0;
        $form->{currency} = 'EUR';
        
        # Positionen
        my (@items, $running_total, $running_number);
        foreach my $item (@{$quotation->orderitems || []}) {
            my $line_total = ($item->qty || 0) * ($item->sellprice || 0) * (1 - ($item->discount || 0));
            $running_total += $line_total;
            
            push @items, {
                runningnumber => ++$running_number,
                description => $item->description || '',
                qty => $item->qty || 0,
                unit => $item->unit || 'Stk',
                sellprice => sprintf('%.2f', $item->sellprice || 0),
                discount => sprintf('%.2f', ($item->discount || 0) * 100),
                p_discount => sprintf('%.0f', ($item->discount || 0) * 100),
                linetotal => sprintf('%.2f', $line_total),
            };
        }
        
        # Template-Arrays
        for my $key (qw(runningnumber description qty unit sellprice discount p_discount linetotal)) {
            $form->{TEMPLATE_ARRAYS}{$key} = [map { $_->{$key} } @items];
        }
        
        $form->{subtotal} = sprintf('%.2f', $quotation->netamount || $running_total);
        $form->{ordtotal} = sprintf('%.2f', $quotation->amount || $running_total);
        
        # Template verarbeiten
        my $template = SL::Template::LaTeX->new($template_file, $form, \%::myconfig, $userspath);
        
        die "Template error: $template->{error}" unless $template->parse($tex_fh);
        close($tex_fh);
        die "PDF error: $template->{error}" unless $template->convert_to_pdf;
        
        # PDF lesen
        open(my $fh, '<:raw', $pdf_file) or die "Cannot open PDF: $!";
        my $pdf_data = do { local $/; <$fh> };
        close($fh);
        
        unlink($pdf_file, $tex_file) unless $ENV{DEBUG};
        
        return $json->encode({
            status => 'success',
            source => 'SL::Template::LaTeX',
            template => $template_file,
            quotation => {id => $quotation->id, quonumber => $quotation->quonumber, customer => $customer->name},
            pdf => {
                filename => $filename,
                size_bytes => length($pdf_data),
                base64 => encode_base64($pdf_data, ''),
            },
        });
    };
    
    return $json->encode({status => 'error', message => "Error: $@"}) if $@;
}
```

### Globale Variablen initialisieren

```perl
# Am Anfang des Servers (vor den Funktionen):
$::lxdebug = bless({}, 'SL::LXDebug');
$::locale = bless({}, 'SL::Locale');

# Dummy-Methoden
{
    no strict 'refs';
    *SL::LXDebug::enter_sub = *SL::LXDebug::leave_sub = *SL::LXDebug::message = sub {};
    *SL::Locale::text = sub { $_[1] };
    *SL::Locale::quote_special_chars = sub { $_[2] };
}
```

### Template-Dateien

Die Templates werden aus `/templates/think5/` geladen:
- `sales_quotation.tex` - Haupttemplate für Angebote
- `inheaders.tex` - Header-Definitionen
- `insettings.tex` - Einstellungen (Logo, etc.)
- `deutsch.tex` oder `english.tex` - Sprachdateien

### Tests

```bash
# Server starten
cd /home/mark/git/Finance5/prototyping/perl_service
perl server_sl.pl

# PDF generieren
node client.js get_quotation_pdf 19240 /tmp
```

## Aktueller Status

Die aktuelle Implementierung verwendet PDF::API2 (funktioniert sofort). Die LaTeX-Integration erfordert:
1. Korrekte TeX Live Installation
2. Alle Template-Abhängigkeiten
3. Die oben beschriebene Code-Änderung

Für Production-Deployment empfohlen: LaTeX-Integration mit professionellem Template-Layout.
