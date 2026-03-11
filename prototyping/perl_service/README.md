# Finance5 API Server

Unix Domain Socket API Server für Finance5 (kivitendo/SL::DB) mit Unterstützung für Geschäftsnummern-basierte Abfragen.

## Schnellstart

```bash
# Server starten
cd /home/mark/git/Finance5/prototyping/perl_service
perl server_sl.pl

# In anderem Terminal: API verwenden
node client.js get 10494              # Kunde über Kundennummer
node client.js get_quotation 921      # Angebot über Angebotsnummer
```

## Features

- **Geschäftsnummern statt IDs**: Verwende `customernumber` statt `id` für Kunden, `quonumber` statt `id` für Angebote
- **PDF-Generierung**: Direkte PDF-Erstellung für Angebote
- **SL::DB Integration**: Nutzt Finance5 Business Logic direkt

## Endpunkte

### Kunden

| Befehl | Beschreibung |
|--------|--------------|
| `list [limit]` | Liste Kunden |
| `search <query> [limit]` | Suche Kunden |
| `get <customernumber>` | Kunde nach Nummer |
| `count` | Anzahl Kunden |

### Angebote

| Befehl | Beschreibung |
|--------|--------------|
| `list_quotations [limit]` | Liste alle Angebote |
| `list_quotations_customer <customernumber> [limit]` | Angebote eines Kunden |
| `get_quotation <quonumber>` | Angebot nach Nummer |
| `get_quotation_pdf <quonumber> [template]` | PDF erstellen |

## Beispiele

```bash
# Kunde abrufen
node client.js get 10494

# Angebote eines Kunden auflisten
node client.js list_quotations_customer 10494

# Angebot mit Positionen abrufen
node client.js get_quotation 921

# PDF erstellen
node client.js get_quotation_pdf 921
# Erzeugt: Angebot_921.pdf
```

## Technische Details

- **Socket**: `/tmp/finance5_api.sock`
- **Protokoll**: JSON über Unix Domain Socket
- **Datenbank**: PostgreSQL via SL::DB / Rose::DB::Object
- **PDF Engine**: PDF::API2

## Architektur

```
┌─────────────┐      Unix Socket       ┌──────────────┐      ┌─────────────┐
│  Node.js    │  ───────────────────►  │  Perl API    │ ───► │  PostgreSQL │
│   Client    │   JSON Request/Response│  Server      │      │  (SL::DB)   │
└─────────────┘                        └──────────────┘      └─────────────┘
```

## Wichtige Implementierungsdetails

### Geschäftsnummern vs. IDs

Alle Endpunkte bevorzugen Geschäftsnummern:

```javascript
// Richtig: Geschäftsnummer
{ action: 'get_customer', customernumber: '10494' }
{ action: 'get_quotation', quonumber: '921' }

// Möglich aber nicht bevorzugt: Datenbank-ID
{ action: 'get_customer', id: 18921 }
{ action: 'get_quotation', id: 19240 }
```

### Fehlerbehandlung

Alle Antworten enthalten ein `status` Feld:

```json
{ "status": "success", "customer": {...} }
{ "status": "error", "message": "Not found" }
```
