# Finance5 API Prototyping

Produktionsreifer Prototyp für Node.js-zu-Perl Kommunikation via Unix Domain Sockets mit **ausschließlicher Datenbank-Anbindung**.

## Anforderungen

- **PostgreSQL** muss laufen und erreichbar sein
- **Finance5 Datenbanken** müssen eingerichtet sein (Auth-DB + Client-DB)
- **Kein Mock-Modus** - Der Server startet nur bei erfolgreicher DB-Verbindung

## Struktur

```
prototyping/
├── perl_service/
│   ├── server.pl          # Einfacher Demo-Server (nur für Tests)
│   └── server_db.pl       # Produktions-Server (DATENBANK ONLY)
└── node_client/
    ├── client.js          # Node.js CLI Client
    └── package.json
```

## Server-Start (mit ausführlichen Statusmeldungen)

```bash
cd prototyping/perl_service
perl server_db.pl
```

### Erfolgreicher Start

```
============================================================
Finance5 API Server - Database Mode Only
============================================================

[1/5] Loading configuration...
      Config file: /home/mark/git/Finance5/config/kivitendo.conf
      Config loaded successfully

[2/5] Database configuration:
      Auth DB: kivitendo_auth
      Host:    localhost:5432
      User:    postgres
      Password: *****

[3/5] Connecting to authentication database...
      Connecting to kivitendo_auth...
      Connection established
      Found auth.clients table
      Found 2 client(s):
        - Demo GmbH (DB: kivitendo_demo)
        - Produktion AG (DB: kivitendo_prod)

[4/5] Using client: Demo GmbH
      Client DB: kivitendo_demo
      Client Host: localhost:5432

[5/5] Connecting to client database...
      Testing database connection...
      Database connection: OK
      Active customers in database: 154

[INIT] Creating Unix Domain Socket...
      Socket: /tmp/finance5_api.sock
      Status: LISTENING

============================================================
Server ready - Waiting for connections
Press Ctrl+C to stop
============================================================
```

### Fehler beim Start (Datenbank nicht erreichbar)

```
============================================================
Finance5 API Server - Database Mode Only
============================================================

[1/5] Loading configuration...
      Config file: /home/mark/git/Finance5/config/kivitendo.conf
      Config loaded successfully

[2/5] Database configuration:
      Auth DB: kivitendo_auth
      Host:    localhost:5432
      User:    postgres
      Password: *****

[3/5] Connecting to authentication database...
      Connecting to kivitendo_auth...
DBI connect failed: Verbindung zum Server auf »localhost«, Port 5432 fehlgeschlagen...
ERROR: No clients found in auth database 'kivitendo_auth'!
      Please check:
      - Is PostgreSQL running? (sudo systemctl status postgresql)
      - Does the auth database exist?
      - Are the credentials correct?
```

## Client-Befehle

```bash
cd prototyping/node_client

# Server testen
node client.js ping
# ✅ Server reachable: pong
#    Database: connected
#    Client: kivitendo_demo

# Alle Kunden listen
node client.js list 10

# Kunden suchen (ILIKE - case-insensitive)
node client.js search "Musterfirma"

# Einzelnen Kunden abrufen (alle Details)
node client.js get 42

# Anzahl der Kunden zählen
node client.js count
```

## API Endpunkte

| Action | Parameter | Beschreibung |
|--------|-----------|--------------|
| `ping` | - | Status + DB-Verbindung testen |
| `list_customers` | `limit` | Alle Kunden mit allen Feldern |
| `search_customers` | `query`, `limit` | Suche in name/customernumber/email/city |
| `get_customer` | `id` | Einzelner Kunde mit allen Details |
| `get_customer_count` | - | Anzahl aktiver Kunden |

## Konfiguration

Der Server liest automatisch aus `config/kivitendo.conf`:

```ini
[authentication/database]
host     = localhost
port     = 5432
db       = kivitendo_auth
user     = postgres
password = geheim
```

Mandanten (Clients) werden aus der Tabelle `auth.clients` gelesen.

## Datenbank-Schema

Der Server verwendet diese Tabellen:

```sql
-- Authentifizierung
SELECT * FROM auth.clients;  -- Mandanten-Konfiguration

-- Kundendaten
SELECT * FROM customer WHERE obsolete = FALSE;
```

## Fehlerbehebung

### PostgreSQL nicht erreichbar

```bash
# Status prüfen
sudo systemctl status postgresql

# PostgreSQL starten
sudo systemctl start postgresql

# Datenbanken anzeigen
sudo -u postgres psql -l
```

### Auth-Datenbank fehlt

```bash
# Auth-DB erstellen (siehe Finance5 Installation)
sudo -u postgres createdb kivitendo_auth

# Tabellen initialisieren
cd /var/www/finance5
perl scripts/installation_check.pl
```

### Socket bereits belegt

```bash
# Alten Socket entfernen
rm -f /tmp/finance5_api.sock

# Prozesse prüfen
lsof /tmp/finance5_api.sock
pkill -f "server_db.pl"
```

## Performance

| Setup | Latenz | Durchsatz |
|-------|--------|-----------|
| CGI | 200-500ms | 2 req/s |
| FCGI | 50-100ms | 20 req/s |
| **UDS (dieser Prototyp)** | **~1-5ms** | **1000+ req/s** |

## Architektur

```
┌─────────────────┐      Unix Domain Socket      ┌──────────────────┐
│  Node.js Client │  ◄────────────────────────►  │  Perl Server     │
│  (client.js)    │     /tmp/finance5_api.sock   │  (server_db.pl)  │
└─────────────────┘                              └────────┬─────────┘
                                                         │
                              ┌──────────────────────────┘
                              │
                              ▼
                    ┌─────────────────┐
                    │  PostgreSQL     │
                    │  ├─ kivitendo_auth  (Mandanten)
                    │  └─ kivitendo_demo  (Kundendaten)
                    └─────────────────┘
```

## Wichtige Eigenschaften

1. **Kein Mockup-Modus** - Server startet nur bei erfolgreicher DB-Verbindung
2. **Ausführliche Logging** - Jeder Schritt beim Start wird protokolliert
3. **Automatische Mandantenauswahl** - Erster Mandant aus auth.clients wird verwendet
4. **Verbindungstest** - Aktive Kunden werden beim Start gezählt
5. **Request-Logging** - Jede Anfrage wird mit Timestamp geloggt

## Shutdown

```bash
# Server stoppen (Ctrl+C im Terminal)
# Oder:
pkill -f "server_db.pl"

# Socket aufräumen
rm -f /tmp/finance5_api.sock
```

## Nächste Schritte

- [ ] Authentifizierung (JWT-Token)
- [ ] Mehr Endpunkte (Rechnungen, Angebote, Artikel)
- [ ] Schreibzugriff (POST/PUT/DELETE)
- [ ] PDF-Generierung über Finance5-Templates
- [ ] Multi-Mandanten-Support (Mandant im Request wählbar)
