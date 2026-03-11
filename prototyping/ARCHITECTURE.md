# Finance5 API Architektur-Vergleich

## Übersicht: Zwei Implementierungsansätze

| Feature | DBI-Version (server_db.pl) | Rose::DB Version (server_sl.pl) |
|---------|---------------------------|--------------------------------|
| **Code-Größe** | ~400 Zeilen | ~500 Zeilen |
| **Externe Abhängigkeiten** | Nur DBI | Rose::DB, Rose::DB::Object |
| **Business Logic Reuse** | 0% | 100% |
| **Performance** | ⭐⭐⭐⭐⭐ Maximal | ⭐⭐⭐⭐ Gut |
| **Wartbarkeit** | ⭐⭐ Niedrig | ⭐⭐⭐⭐⭐ Hoch |
| **Validierung** | ❌ Keine | ✅ Durch Rose::DB |
| **Relations** | ❌ Manuelle JOINs | ✅ Automatisch |

---

## 1. DBI-Version (server_db.pl)

### Code-Beispiel
```perl
# Direkte SQL-Queries
my $sql = "SELECT * FROM customer WHERE id = ?";
my $row = $dbh->selectrow_hashref($sql, undef, $id);
```

### Vorteile
- **Keine zusätzlichen Perl-Module** nötig
- **Maximale Performance** (kein ORM-Overhead)
- **Einfach zu debuggen**
- **Kontrolle über jedes SQL**

### Nachteile
- ❌ **Keine Business Logic Wiederverwendung**
- ❌ **Duplizierung** von Finance5-Code
- ❌ **Keine Validierung** (DB-Constraints müssen manuell geprüft werden)
- ❌ **Keine Relations** (Contacts, Shipto müssen manuell geladen werden)
- ❌ **Schema-Änderungen** erfordern Code-Updates

### Wann verwenden?
- Für **einfache, schreibgeschützte** APIs
- Wenn **Performance kritisch** ist
- Als **schneller Prototyp**

---

## 2. Rose::DB Version (server_sl.pl)

### Code-Beispiel
```perl
# Business Logic wiederverwenden
my $customer = SL::DB::Manager::Customer->find_by(id => $id);
my $display = $customer->displayable_name;  # Methode aus SL::DB::Customer
my @contacts = $customer->contacts;          # Automatische Relation
```

### Vorteile
- ✅ **100% Business Logic Reuse**
- ✅ **Alle Validierungen** aus Finance5
- ✅ **Automatische Relations** (Kontakte, Lieferadressen)
- ✅ **Schema-Änderungen** werden automatisch übernommen
- ✅ **Transaktionen** durch Rose::DB
- ✅ **Konsistent** mit Web-Interface

### Nachteile
- **Zusätzliche Abhängigkeiten** (Rose::DB, etc.)
- **ORM-Overhead** (minimal, aber vorhanden)
- **Längere Startup-Zeit** (Module laden)

### Wann verwenden?
- Für **vollständige Integration**
- Wenn **Datenkonsistenz** wichtig ist
- Für **schreibende Operationen** (CREATE, UPDATE, DELETE)

---

## Module-Verfügbarkeit

### In Manjaro/Arch Repos verfügbar
```bash
# System-Pakete
sudo pacman -S perl perl-dbi perl-dbd-pg
```

### Via CPAN (automatisch installiert)
```bash
# Notwendig für Rose::DB Version
cpanm Rose::DB
cpanm Rose::DB::Object
cpanm Rose::DBx::Cache::Anywhere
```

### Finance5-eigene Module (im Projekt)
```
SL/DB.pm                      # Rose::DB Basis
SL/DB/Customer.pm             # Kunden-Modell
SL/DB/Manager/Customer.pm     # Query-Manager
SL/DB/Contact.pm              # Kontakt-Relation
SL/DB/Shipto.pm               # Lieferadresse-Relation
SL/DB/Object.pm               # Basis-Klasse
```

---

## Business Logic Methoden (verfügbar in server_sl.pl)

### SL::DB::Customer Methoden
```perl
$customer->displayable_name     # "C-001 Musterfirma GmbH"
$customer->short_address        # "Hauptstraße 1, 10115 Berlin"
$customer->is_customer          # true
$customer->is_vendor            # false
$customer->create_trans_number  # Nächste Kundennummer

# Automatische Relationen
$customer->contacts             # Array von SL::DB::Contact
$customer->shipto              # Array von SL::DB::Shipto
```

### SL::DB::Manager::Customer Queries
```perl
# Einfache Suche
my $c = SL::DB::Manager::Customer->find_by(id => 123);

# Komplexe Queries
my $list = SL::DB::Manager::Customer->get_all(
    query => [
        obsolete => 0,
        or => [
            name => { ilike => '%Muster%' },
            email => { ilike => '%@firma.de' },
        ],
    ],
    sort_by => 'name',
    limit => 50,
    with_objects => ['contacts'],  # Eager Loading
);
```

---

## Empfohlene Architektur für Produktion

```
┌─────────────────┐
│  Node.js API    │  ← Gateway, Auth, Rate-Limiting
│  (WebSocket)    │
└────────┬────────┘
         │ Unix Domain Socket
         ▼
┌─────────────────┐
│  Perl PSGI      │  ← HTTP-Layer (optional)
│  (Starman)      │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  SL::Controller │  ← Business Logic Wrapper
│  (API::V1)      │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  SL::DB::*      │  ← Rose::DB Models
│  (Customer,     │     100% bestehender Code
│   Invoice, ...) │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  PostgreSQL     │
└─────────────────┘
```

---

## Installation

### Schnellstart
```bash
# 1. Abhängigkeiten installieren
./install_deps_arch.sh

# 2. Mit DBI (einfach, schnell)
perl server_db.pl

# 3. ODER mit Rose::DB (vollständig)
perl server_sl.pl
```

### Test
```bash
node client.js get 1232
```

---

## Fazit

| Anforderung | Empfohlene Version |
|------------|-------------------|
| Schneller Prototyp | `server_db.pl` (DBI) |
| Produktion | `server_sl.pl` (Rose::DB) |
| 100% Business Logic | `server_sl.pl` |
| Maximale Performance | `server_db.pl` |
| Minimale Abhängigkeiten | `server_db.pl` |

**Empfehlung:** Starte mit `server_sl.pl` für langfristige Projekte, da die Wiederverwendung bestehender Business Logic den geringen Overhead wettmacht.
