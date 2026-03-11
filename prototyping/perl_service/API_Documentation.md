# Finance5 API Server - Modul-Dokumentation

## Übersicht

Diese Dokumentation beschreibt die verfügbaren SL::DB Module und deren Business Logic Funktionen für den API Server.

---

## Core Architektur

```
┌─────────────────────────────────────────────────────────────────┐
│                        SL::DB::Object                            │
│                      (Rose::DB::Object)                          │
│                      Basis-Klasse für alle                       │
├─────────────────────────────────────────────────────────────────┤
│  • new()                    • save()                             │
│  • load()                   • delete()                           │
│  • assign_attributes()      • update_attributes()                │
│  • get_first_conflicting()  • init_db()                          │
└─────────────────────────────────────────────────────────────────┘
                              │
        ┌─────────────────────┼─────────────────────┐
        │                     │                     │
   ┌────▼────┐          ┌────▼────┐          ┌────▼────┐
   │ Customer │          │Invoice  │          │  Order  │
   │  (CT)    │          │  (AR)   │          │  (OE)   │
   └──────────┘          └─────────┘          └─────────┘
```

---

## 1. SL::DB::Customer - Kundenverwaltung

### Datenbank-Schema (Tabelle: `customer`)

| Feld | Typ | Beschreibung | API-Relevant |
|------|-----|--------------|--------------|
| `id` | integer (PK) | Eindeutige ID | ✓ |
| `customernumber` | text | Kundennummer | ✓ |
| `name` | text (not null) | Firmenname | ✓ |
| `street` | varchar(75) | Straße | ✓ |
| `zipcode` | varchar(10) | PLZ | ✓ |
| `city` | varchar(75) | Ort | ✓ |
| `country` | varchar(75) | Land | ✓ |
| `email` | text | E-Mail | ✓ |
| `phone` | text | Telefon | ✓ |
| `fax` | varchar(30) | Fax | ✓ |
| `contact` | text | Hauptkontakt | ✓ |
| `taxnumber` | text | Steuernummer | ✓ |
| `ustid` | text | USt-IdNr. | ✓ |
| `bank` | text | Bankname | ✓ |
| `bank_code` | text | BLZ | ✓ |
| `account_number` | text | Kontonummer | ✓ |
| `iban` | varchar(100) | IBAN | ✓ |
| `bic` | varchar(100) | BIC | ✓ |
| `creditlimit` | numeric | Kreditlimit | ✓ |
| `discount` | float | Rabatt % | ✓ |
| `payment_id` | integer | Zahlungsbedingung (FK) | ✓ |
| `language_id` | integer | Sprache (FK) | ✓ |
| `currency_id` | integer (not null) | Währung (FK) | ✓ |
| `business_id` | integer | Branche (FK) | ✓ |
| `salesman_id` | integer | Vertriebsmitarbeiter (FK) | ✓ |
| `taxzone_id` | integer | Steuerzone (FK) | ✓ |
| `obsolete` | boolean | Inaktiv | ✓ |
| `direct_debit` | boolean | Lastschrift | ✓ |
| `notes` | text | Notizen | ✓ |
| `greeting` | text | Anrede | ✓ |
| `homepage` | text | Webseite | ✓ |
| `department_1` | varchar(75) | Abteilung 1 | ✓ |
| `department_2` | varchar(75) | Abteilung 2 | ✓ |
| `terms` | integer | Zahlungsziel | ✓ |
| `username` | varchar(50) | Login-Name | ✗ |
| `user_password` | text | Passwort | ✗ |

### Relationen

```perl
# SL::DB::Customer
shipto    => one-to-many   # SL::DB::Shipto (module => 'CT')
contacts  => one-to-many   # SL::DB::Contact

# Foreign Keys
currency  => SL::DB::Currency
business  => SL::DB::Business
language  => SL::DB::Language
payment   => SL::DB::PaymentTerm
```

### Instanz-Methoden

| Methode | Rückgabe | Beschreibung |
|---------|----------|--------------|
| `displayable_name()` | string | "KDNR Name" Format |
| `short_address()` | string | "Straße, PLZ, Ort" |
| `is_customer()` | 1 | Immer true |
| `is_vendor()` | 0 | Immer false |

### Manager-Methoden (SL::DB::Manager::Customer)

| Methode | Parameter | Rückgabe | Beschreibung |
|---------|-----------|----------|--------------|
| `get_all()` | `%options` | ArrayRef | Liste aller Kunden |
| `get_all_count()` | `%options` | Integer | Anzahl Kunden |
| `get_first()` | `%options` | Object | Erster passender Eintrag |
| `find_by()` | `@conditions` | Object | Suche nach Bedingungen |
| `find_by_or_create()` | `@conditions` | Object | Suche oder erstelle |
| `delete_all()` | `%options` | Integer | Löscht Einträge |
| `update_all()` | `%options` | Integer | Aktualisiert Einträge |

#### get_all() Optionen

```perl
SL::DB::Manager::Customer->get_all(
    query   => [ obsolete => 0 ],           # WHERE Bedingungen
    sort_by => 'name',                       # Sortierung
    limit   => 50,                           # Limit
    offset  => 0,                            # Offset
    with_objects => ['contacts'],            # Eager Loading
);
```

---

## 2. SL::DB::Contact - Ansprechpartner

### Datenbank-Schema (Tabelle: `contacts`)

| Feld | Typ | Beschreibung |
|------|-----|--------------|
| `cp_id` | integer (PK) | Eindeutige ID |
| `cp_cv_id` | integer | Kunde/Lieferant ID (FK) |
| `cp_name` | varchar(75) | Nachname |
| `cp_givenname` | varchar(75) | Vorname |
| `cp_title` | varchar(75) | Titel |
| `cp_position` | varchar(75) | Position/Funktion |
| `cp_abteilung` | text | Abteilung |
| `cp_street` | text | Straße |
| `cp_zipcode` | text | PLZ |
| `cp_city` | text | Ort |
| `cp_phone1` | varchar(75) | Telefon 1 |
| `cp_phone2` | varchar(75) | Telefon 2 |
| `cp_mobile1` | text | Mobil 1 |
| `cp_mobile2` | text | Mobil 2 |
| `cp_fax` | text | Fax |
| `cp_email` | text | E-Mail geschäftlich |
| `cp_privatemail` | text | E-Mail privat |
| `cp_privatphone` | text | Telefon privat |
| `cp_satphone` | text | Satellitentelefon |
| `cp_satfax` | text | Satellitenfax |
| `cp_gender` | char(1) | Geschlecht (m/f) |
| `cp_birthday` | date | Geburtstag |
| `cp_project` | text | Projekt |

### Instanz-Methoden

| Methode | Rückgabe | Beschreibung |
|---------|----------|--------------|
| `full_name()` | string | "Name, Vorname" |
| `full_name_dep()` | string | "Name, Vorname (Abteilung)" |
| `used()` | integer | Anzahl Verwendungen in Belegen |
| `detach()` | self | Entfernt Kontakt vom Kunden |

---

## 3. SL::DB::Shipto - Lieferadressen

### Datenbank-Schema (Tabelle: `shipto`)

| Feld | Typ | Beschreibung |
|------|-----|--------------|
| `shipto_id` | integer (PK) | Eindeutige ID |
| `trans_id` | integer | Kunde/Lieferant ID |
| `module` | text | 'CT' für Kunden, 'VT' für Lieferanten |
| `shiptoname` | varchar(75) | Firmenname |
| `shiptostreet` | varchar(75) | Straße |
| `shiptozipcode` | varchar(75) | PLZ |
| `shiptocity` | varchar(75) | Ort |
| `shiptocountry` | varchar(75) | Land |
| `shiptocontact` | varchar(75) | Kontakt |
| `shiptophone` | varchar(30) | Telefon |
| `shiptofax` | varchar(30) | Fax |
| `shiptoemail` | text | E-Mail |
| `shiptodepartment_1` | varchar(75) | Abteilung 1 |
| `shiptodepartment_2` | varchar(75) | Abteilung 2 |
| `shiptocp_gender` | text | Geschlecht |

### Instanz-Methoden

| Methode | Rückgabe | Beschreibung |
|---------|----------|--------------|
| `displayable_id()` | string | Format: "Name; Straße; PLZ Ort" |
| `used()` | integer/boolean | Wird in Belegen verwendet? |
| `detach()` | self | Entfernt Adresse vom Kunden |

---

## 4. SL::DB::Invoice - Rechnungen (AR)

### Datenbank-Schema (Tabelle: `ar`)

| Feld | Typ | Beschreibung |
|------|-----|--------------|
| `id` | integer (PK) | Eindeutige ID |
| `invnumber` | text | Rechnungsnummer |
| `ordnumber` | text | Auftragsnummer |
| `quonumber` | text | Angebotsnummer |
| `customer_id` | integer | Kunde (FK) |
| `transdate` | date | Belegdatum |
| `duedate` | date | Fälligkeitsdatum |
| `gldate` | date | Buchungsdatum |
| `amount` | numeric | Bruttobetrag |
| `netamount` | numeric | Nettobetrag |
| `paid` | numeric | Bereits bezahlt |
| `invoice` | boolean | Ist Rechnung? |
| `type` | text | 'invoice', 'credit_note' |
| `storno` | boolean | Storniert? |
| `abschlag` | boolean | Abschlagsrechnung? |
| `closed` | boolean | Abgeschlossen? |
| `notes` | text | Notizen |
| `intnotes` | text | Interne Notizen |
| `employee_id` | integer | Bearbeiter (FK) |
| `salesman_id` | integer | Vertriebsmitarbeiter (FK) |
| `payment_id` | integer | Zahlungsbedingung (FK) |
| `currency_id` | integer | Währung (FK) |
| `taxzone_id` | integer | Steuerzone (FK) |
| `shipto_id` | integer | Lieferadresse (FK) |
| `cp_id` | integer | Ansprechpartner (FK) |
| `delivery_customer_id` | integer | Lieferadresse Kunde (FK) |

### Relationen

```perl
invoiceitems      => one-to-many   # SL::DB::InvoiceItem
storno_invoices   => one-to-many   # SL::DB::Invoice (selbstreferenzierend)
sepa_export_items => one-to-many   # SL::DB::SepaExportItem
customer          => many-to-one   # SL::DB::Customer
```

### Instanz-Methoden

| Methode | Rückgabe | Beschreibung |
|---------|----------|--------------|
| `items()` | ArrayRef | Rechnungspositionen |
| `items_sorted()` | ArrayRef | Sortierte Positionen |
| `is_sales()` | 1 | Immer true für AR |
| `taxamount()` | numeric | Steuerbetrag (amount - netamount) |
| `closed()` | boolean | paid >= amount? |
| `invoice_type()` | string | 'invoice', 'credit_note', 'invoice_storno' etc. |
| `displayable_state()` | string | "offen" oder "bezahlt" |
| `first_order_by_ordnumber()` | Order | Zugehöriger Auftrag |
| `abschlag_percentage()` | numeric | Abschlag-Prozentsatz |
| `new_from($source)` | Invoice | Erstellt Rechnung aus Auftrag/Angebot |
| `post(%params)` | self/undef | Bucht die Rechnung |
| `date()` | date | Alias für transdate |

---

## 5. SL::DB::Order - Aufträge & Angebote (OE)

### Datenbank-Schema (Tabelle: `oe`)

| Feld | Typ | Beschreibung |
|------|-----|--------------|
| `id` | integer (PK) | Eindeutige ID |
| `ordnumber` | text | Auftragsnummer |
| `quonumber` | text | Angebotsnummer |
| `customer_id` | integer | Kunde (FK) |
| `vendor_id` | integer | Lieferant (FK) |
| `quotation` | boolean | Ist Angebot? |
| `transdate` | date | Belegdatum |
| `reqdate` | date | Liefertermin |
| `amount` | numeric | Bruttobetrag |
| `netamount` | numeric | Nettobetrag |
| `closed` | boolean | Abgeschlossen? |
| `type` | text | Wird berechnet |

### Order-Typen

| Typ | Bedingung |
|-----|-----------|
| `sales_order` | customer_id && !quotation |
| `purchase_order` | vendor_id && !quotation |
| `sales_quotation` | customer_id && quotation |
| `request_quotation` | vendor_id && quotation |

### Instanz-Methoden

| Methode | Rückgabe | Beschreibung |
|---------|----------|--------------|
| `type()` | string | Einer der 4 Typen oben |
| `is_type($type)` | boolean | Prüft auf bestimmten Typ |
| `is_sales()` | boolean | customer_id gesetzt? |
| `items()` | ArrayRef | Positionen |
| `items_sorted()` | ArrayRef | Sortierte Positionen |
| `invoices()` | ArrayRef | Zugehörige Rechnungen |
| `abschlag_invoices()` | ArrayRef | Abschlagsrechnungen |
| `end_invoice()` | Invoice | Schlussrechnung |
| `convert_to_invoice(%params)` | Invoice | Erstellt Rechnung |
| `displayable_type()` | string | Lokalisierte Bezeichnung |
| `displayable_state()` | string | "offen" oder "geschlossen" |
| `number()` | string | Ordnumber oder Quonumber |
| `date()` | date | Alias für transdate |

---

## 6. SL::DB::Vendor - Lieferanten

### Datenbank-Schema (Tabelle: `vendor`)

| Feld | Typ | Beschreibung |
|------|-----|--------------|
| `id` | integer (PK) | Eindeutige ID |
| `vendornumber` | text | Lieferantennummer |
| `name` | varchar(75) (not null) | Firmenname |
| `street` | varchar(75) | Straße |
| `zipcode` | varchar(10) | PLZ |
| `city` | varchar(75) | Ort |
| `country` | varchar(75) | Land |
| `email` | text | E-Mail |
| `phone` | text | Telefon |
| `fax` | varchar(30) | Fax |
| `contact` | varchar(75) | Kontakt |
| `taxnumber` | text | Steuernummer |
| `ustid` | varchar(14) | USt-IdNr. |
| `bank` | text | Bankname |
| `bank_code` | varchar(10) | BLZ |
| `account_number` | varchar(15) | Kontonummer |
| `iban` | varchar(100) | IBAN |
| `bic` | varchar(100) | BIC |
| `creditlimit` | numeric | Kreditlimit |
| `discount` | float | Rabatt % |
| `payment_id` | integer | Zahlungsbedingung (FK) |
| `currency_id` | integer (not null) | Währung (FK) |
| `language_id` | integer | Sprache (FK) |
| `business_id` | integer | Branche (FK) |
| `salesman_id` | integer | Vertriebsmitarbeiter (FK) |
| `taxzone_id` | integer | Steuerzone (FK) |
| `obsolete` | boolean | Inaktiv |
| `direct_debit` | boolean | Lastschrift |
| `notes` | text | Notizen |
| `homepage` | text | Webseite |
| `department_1` | varchar(75) | Abteilung 1 |
| `department_2` | varchar(75) | Abteilung 2 |
| `terms` | integer | Zahlungsziel |
| `v_customer_id` | text | Externe Kundennummer |

### Relationen

```perl
shipto    => one-to-many   # SL::DB::Shipto
contacts  => one-to-many   # SL::DB::Contact

currency  => SL::DB::Currency
business  => SL::DB::Business
language  => SL::DB::Language
payment   => SL::DB::PaymentTerm
```

### Instanz-Methoden

| Methode | Rückgabe | Beschreibung |
|---------|----------|--------------|
| `is_customer()` | 0 | Immer false |
| `is_vendor()` | 1 | Immer true |

---

## 7. SL::DB::Part - Artikelstamm

### Datenbank-Schema (Tabelle: `parts`)

| Feld | Typ | Beschreibung |
|------|-----|--------------|
| `id` | integer (PK) | Eindeutige ID |
| `partnumber` | text (not null) | Artikelnummer |
| `description` | text | Beschreibung |
| `unit` | varchar(20) (not null) | Einheit |
| `listprice` | numeric | Listenpreis (Einkauf) |
| `sellprice` | numeric | Verkaufspreis |
| `lastcost` | numeric | Letzter Einkaufspreis |
| `onhand` | numeric | Lagerbestand |
| `rop` | float | Mindestbestand |
| `weight` | float | Gewicht |
| `notes` | text | Notizen |
| `drawing` | text | Zeichnungsnummer |
| `microfiche` | text | Mikrofilm |
| `ean` | text | EAN-Code |
| `image` | text | Bild-Datei |
| `formel` | text | Formel |
| `assembly` | boolean | Ist Fertigungsartikel? |
| `bom` | boolean | Ist Stückliste? |
| `alternate` | boolean | Alternativartikel? |
| `makemodel` | boolean | Hersteller/Modell? |
| `obsolete` | boolean | Inaktiv |
| `shop` | boolean | Im Webshop? |
| `stockable` | boolean | Lagerfähig? |
| `has_sernumber` | boolean | Seriennummer erforderlich? |
| `not_discountable` | boolean | Nicht rabattfähig? |
| `partsgroup_id` | integer | Warengruppe (FK) |
| `buchungsgruppen_id` | integer | Buchungsgruppe (FK) |
| `payment_id` | integer | Zahlungsbedingung (FK) |
| `price_factor_id` | integer | Preisfaktor (FK) |
| `bin_id` | integer | Lagerplatz (FK) |
| `warehouse_id` | integer | Lager (FK) |
| `income_accno_id` | integer | Erlöskonto (FK) |
| `expense_accno_id` | integer | Aufwandskonto (FK) |
| `inventory_accno_id` | integer | Bestandskonto (FK) |

### Relationen

```perl
partsgroup      => SL::DB::PartsGroup
buchungsgruppen => SL::DB::Buchungsgruppe
payment         => SL::DB::PaymentTerm
price_factor    => SL::DB::PriceFactor
unit_obj        => SL::DB::Unit
bin             => SL::DB::Bin
warehouse       => SL::DB::Warehouse
```

---

## 8. SL::DB::Chart - Buchungskonten

### Datenbank-Schema (Tabelle: `chart`)

| Feld | Typ | Beschreibung |
|------|-----|--------------|
| `id` | integer (PK) | Eindeutige ID |
| `accno` | text (not null) | Kontonummer |
| `description` | text | Bezeichnung |
| `charttype` | char(1) | 'A' = Konto, 'H' = Heading |
| `category` | char(1) | Kategorie (A=Asset, L=Liability, Q=Equity, I=Income, E=Expense) |
| `link` | text (not null) | Verknüpfung (AR, AP, IC, etc.) |
| `taxkey_id` | integer | Steuerschlüssel (FK) |
| `datevautomatik` | boolean | DATEV-Automatik? |
| `pos_bilanz` | integer | Bilanzposition |
| `pos_bwa` | integer | BWA-Position |
| `pos_eur` | integer | EU-Position |
| `new_chart_id` | integer | Nachfolgekonto (FK) |
| `valid_from` | date | Gültig ab |

### Link-Typen (Buchungskonto-Verwendung)

| Link | Beschreibung |
|------|--------------|
| `AR` | Forderungen (Debitoren) |
| `AR_amount` | Erlöskonten |
| `AR_tax` | Umsatzsteuer |
| `AP` | Verbindlichkeiten (Kreditoren) |
| `AP_amount` | Aufwandskonten |
| `AP_tax` | Vorsteuer |
| `IC` | Warenkonto |
| `IC_income` | Warenerlös |
| `IC_expense` | Warenaufwand |
| `IC_sale` | Verkauf |
| `IC_cogs` | COGS |

---

## 9. SL::DB::Employee - Mitarbeiter

### Datenbank-Schema (Tabelle: `employee`)

| Feld | Typ | Beschreibung |
|------|-----|--------------|
| `id` | integer (PK) | Eindeutige ID |
| `login` | text (unique) | Benutzername |
| `name` | text | Name |
| `addr1` | text | Adresse 1 |
| `addr2` | text | Adresse 2 |
| `addr3` | text | Adresse 3 |
| `addr4` | text | Adresse 4 |
| `workphone` | text | Telefon Arbeit |
| `homephone` | text | Telefon Privat |
| `notes` | text | Notizen |
| `sales` | boolean (default true) | Ist Vertriebsmitarbeiter? |
| `deleted` | boolean | Inaktiv |
| `startdate` | date | Eintrittsdatum |
| `enddate` | date | Austrittsdatum |

---

## 10. Zusätzliche Module (für Erweiterungen)

### 10.1 SL::DB::PurchaseInvoice - Eingangsrechnungen (AP)

Analog zu Invoice, aber für Lieferanten (Tabelle: `ap`).

**Wichtige Felder:**
- `invnumber` - Rechnungsnummer
- `vendor_id` - Lieferant (FK)
- `amount`, `netamount`, `paid` - Beträge
- `transdate`, `duedate` - Daten
- `invoice` - Ist Rechnung (vs. Buchungssatz)
- `storno` - Storniert?
- `direct_debit` - Lastschrift?

### 10.2 SL::DB::DeliveryOrder - Lieferscheine

**Tabelle:** `delivery_orders`

| Feld | Beschreibung |
|------|--------------|
| `donumber` | Lieferscheinnummer |
| `is_sales` | Ausgangs- (true) oder Eingangslieferschein (false) |
| `customer_id` | Kunde (bei Ausgang) |
| `vendor_id` | Lieferant (bei Eingang) |
| `delivered` | Geliefert? |
| `closed` | Geschlossen? |
| `transdate` | Datum |
| `reqdate` | Liefertermin |
| `ordnumber` | Auftragsreferenz |

### 10.3 SL::DB::Project - Projekte

**Tabelle:** `project`

| Feld | Beschreibung |
|------|--------------|
| `projectnumber` | Projektnummer (unique) |
| `description` | Beschreibung |
| `customer_id` | Kunde (FK) |
| `active` | Aktiv? |
| `valid` | Gültig? |
| `type` | Projekttyp |

### 10.4 SL::DB::Currency - Währungen

**Tabelle:** `currencies`

| Feld | Beschreibung |
|------|--------------|
| `name` | Währungscode (EUR, USD, etc.) |

### 10.5 SL::DB::PaymentTerm - Zahlungsbedingungen

**Tabelle:** `payment_terms`

| Feld | Beschreibung |
|------|--------------|
| `description` | Kurzbezeichnung |
| `description_long` | Langbezeichnung |
| `terms_netto` | Tage Netto |
| `terms_skonto` | Tage Skonto |
| `percent_skonto` | Skonto-Prozentsatz |
| `sortkey` | Sortierung |
| `ranking` | Rang |

### 10.6 SL::DB::Warehouse - Lager

**Tabelle:** `warehouse`

| Feld | Beschreibung |
|------|--------------|
| `description` | Lagerbezeichnung |
| `invalid` | Ungültig? |
| `sortkey` | Sortierung |

### 10.7 SL::DB::Tax - Steuern

**Tabelle:** `tax`

| Feld | Beschreibung |
|------|--------------|
| `taxkey` | Steuerschlüssel |
| `taxdescription` | Bezeichnung |
| `rate` | Steuersatz (0.19 = 19%) |
| `chart_id` | Buchungskonto (FK) |
| `chart_categories` | Kontenkategorien |

### 10.8 SL::DB::Pricegroup - Preisgruppen

**Tabelle:** `pricegroup`

| Feld | Beschreibung |
|------|--------------|
| `pricegroup` | Bezeichnung |

### 10.9 SL::DB::PartsGroup - Warengruppen

**Tabelle:** `partsgroup`

| Feld | Beschreibung |
|------|--------------|
| `partsgroup` | Bezeichnung |

### 10.10 SL::DB::SepaExport - SEPA-Überweisungen

**Tabelle:** `sepa_export`

| Feld | Beschreibung |
|------|--------------|
| `vc` | 'customer' oder 'vendor' |
| `executed` | Ausgeführt? |
| `closed` | Abgeschlossen? |
| `employee_id` | Erstellt von (FK) |

---

## 11. SL::DB::Object - Basis-Klasse

### Allgemeine Methoden (verfügbar in allen Modellen)

| Methode | Parameter | Rückgabe | Beschreibung |
|---------|-----------|----------|--------------|
| `new(%attributes)` | Hash | Object | Neues Objekt erstellen |
| `save()` | - | self | Objekt speichern |
| `load()` | - | self | Objekt aus DB laden |
| `delete()` | - | self | Objekt löschen |
| `assign_attributes(%attrs)` | Hash | self | Attribute setzen |
| `update_attributes(%attrs)` | Hash | self | Setzen & speichern |
| `get_first_conflicting(@attrs)` | Array | Object | Duplikat-Check |

### CRUD-Operationen

```perl
# CREATE
my $customer = SL::DB::Customer->new(
    name => "Muster GmbH",
    city => "Berlin"
)->save;

# READ
my $customer = SL::DB::Manager::Customer->find_by(id => 123);
my $customers = SL::DB::Manager::Customer->get_all(
    query => [ city => 'Berlin' ]
);

# UPDATE
$customer->update_attributes(email => 'new@example.com');
# oder
$customer->assign_attributes(email => 'new@example.com')->save;

# DELETE
$customer->delete;
```

---

## 12. Manager-Methoden Referenz

### SL::DB::Helper::Manager

Jeder Manager erbt diese Methoden:

| Methode | Parameter | Rückgabe |
|---------|-----------|----------|
| `get_all()` | `query`, `sort_by`, `limit`, `offset`, `with_objects` | ArrayRef |
| `get_all_count()` | `query` | Integer |
| `get_all_iterator()` | `query`, `sort_by` | Iterator |
| `get_first()` | `query`, `sort_by` | Object |
| `find_by()` | `@conditions` | Object |
| `find_by_or_create()` | `@conditions` | Object |
| `delete_all()` | `where` | Integer (Anzahl) |
| `update_all()` | `set`, `where` | Integer (Anzahl) |

### Query-Syntax

```perl
# Einfache Bedingung
query => [ obsolete => 0 ]

# Mehrere Bedingungen (AND)
query => [ obsolete => 0, city => 'Berlin' ]

# OR-Bedingung
query => [ 
    obsolete => 0,
    or => [
        name => { ilike => '%Müller%' },
        customernumber => { ilike => '%1000%' }
    ]
]

# Vergleichsoperatoren
query => [ 
    amount => { gt => 1000 },       # >
    amount => { lt => 5000 },       # <
    date => { ge => '2024-01-01' }  # >=
]

# LIKE (case-insensitive)
query => [ name => { ilike => '%müller%' } ]

# IN
query => [ id => [1, 2, 3, 4, 5] ]

# NOT
query => [ '!obsolete' => 1 ]
```

### Sortierung

```perl
sort_by => 'name'                    # ASC
sort_by => 'name DESC'               # DESC
sort_by => ['city', 'name']          # Mehrere Spalten
```

### Eager Loading (mit Beziehungen)

```perl
with_objects => ['contacts']         # Kontakte laden
with_objects => ['shipto']           # Lieferadressen laden
with_objects => ['invoiceitems.part'] # Positionen mit Artikeln
```

---

## 13. Vollständige Liste der vorgeschlagenen API-Endpunkte

### 13.1 Kunden (Customers)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_customers` | Kundenliste | `limit`, `offset`, `obsolete` | Array von Kunden |
| `search_customers` | Kundensuche | `query`, `limit` | Array von Kunden |
| `get_customer` | Einzelner Kunde | `id` | Kunde + Kontakte + Lieferadressen |
| `get_customer_by_number` | Kunde nach Nummer | `number` | Kunde |
| `create_customer` | Kunde erstellen | `data` (Felder) | Erstellter Kunde |
| `update_customer` | Kunde aktualisieren | `id`, `data` | Aktualisierter Kunde |
| `delete_customer` | Kunde löschen | `id` | Erfolg/Fehler |
| `get_customer_count` | Kundenanzahl | `obsolete` | Count |
| `get_customer_contacts` | Kontakte des Kunden | `customer_id` | Array von Kontakten |
| `get_customer_shiptos` | Lieferadressen des Kunden | `customer_id` | Array von Lieferadressen |
| `get_customer_invoices` | Rechnungen des Kunden | `customer_id`, `limit` | Array von Rechnungen |
| `get_customer_orders` | Aufträge des Kunden | `customer_id`, `limit` | Array von Aufträgen |
| `get_customer_open_items` | Offene Posten | `customer_id` | Saldo, offene Rechnungen |

### 13.2 Lieferanten (Vendors)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_vendors` | Lieferantenliste | `limit`, `offset`, `obsolete` | Array von Lieferanten |
| `search_vendors` | Lieferantensuche | `query`, `limit` | Array von Lieferanten |
| `get_vendor` | Einzelner Lieferant | `id` | Lieferant |
| `get_vendor_by_number` | Lieferant nach Nummer | `number` | Lieferant |
| `create_vendor` | Lieferant erstellen | `data` | Erstellter Lieferant |
| `update_vendor` | Lieferant aktualisieren | `id`, `data` | Aktualisierter Lieferant |
| `delete_vendor` | Lieferant löschen | `id` | Erfolg/Fehler |
| `get_vendor_count` | Lieferantenanzahl | `obsolete` | Count |
| `get_vendor_purchase_invoices` | Eingangsrechnungen | `vendor_id` | Array von Rechnungen |

### 13.3 Kontakte (Contacts)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_contacts` | Kontaktliste | `customer_id`, `limit` | Array von Kontakten |
| `search_contacts` | Kontaktsuche | `query`, `customer_id` | Array von Kontakten |
| `get_contact` | Einzelner Kontakt | `id` | Kontakt |
| `create_contact` | Kontakt erstellen | `customer_id`, `data` | Erstellter Kontakt |
| `update_contact` | Kontakt aktualisieren | `id`, `data` | Aktualisierter Kontakt |
| `delete_contact` | Kontakt löschen | `id` | Erfolg/Fehler |
| `detach_contact` | Kontakt entkoppeln | `id` | Erfolg/Fehler |

### 13.4 Lieferadressen (Shipto)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_shiptos` | Lieferadressen | `customer_id`, `limit` | Array von Adressen |
| `get_shipto` | Einzelne Adresse | `id` | Lieferadresse |
| `create_shipto` | Adresse erstellen | `customer_id`, `data` | Erstellte Adresse |
| `update_shipto` | Adresse aktualisieren | `id`, `data` | Aktualisierte Adresse |
| `delete_shipto` | Adresse löschen | `id` | Erfolg/Fehler |

### 13.5 Artikel (Parts)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_parts` | Artikelliste | `limit`, `offset`, `obsolete` | Array von Artikeln |
| `search_parts` | Artikelsuche | `query`, `limit` | Array von Artikeln |
| `get_part` | Einzelner Artikel | `id` | Artikel |
| `get_part_by_number` | Artikel nach Nummer | `number` | Artikel |
| `create_part` | Artikel erstellen | `data` | Erstellter Artikel |
| `update_part` | Artikel aktualisieren | `id`, `data` | Aktualisierter Artikel |
| `delete_part` | Artikel löschen | `id` | Erfolg/Fehler |
| `get_part_stock` | Lagerbestand | `id` | Bestand |
| `get_part_prices` | Preisinformationen | `id` | Einkauf/Verkaufspreis |

### 13.6 Rechnungen - Ausgangsrechnungen (Invoices / AR)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_invoices` | Rechnungsliste | `limit`, `offset`, `customer_id`, `open` | Array von Rechnungen |
| `get_invoice` | Einzelne Rechnung | `id` | Rechnung + Positionen |
| `get_invoice_by_number` | Rechnung nach Nummer | `number` | Rechnung |
| `create_invoice` | Rechnung erstellen | `customer_id`, `data`, `items` | Erstellte Rechnung |
| `update_invoice` | Rechnung aktualisieren | `id`, `data` | Aktualisierte Rechnung |
| `delete_invoice` | Rechnung löschen | `id` | Erfolg/Fehler |
| `post_invoice` | Rechnung buchen | `id` | Gebuchte Rechnung |
| `storno_invoice` | Rechnung stornieren | `id` | Stornobeleg |
| `get_invoice_pdf` | PDF erzeugen | `id` | PDF-Daten |
| `get_overdue_invoices` | Überfällige Rechnungen | `days`, `customer_id` | Array von Rechnungen |
| `get_open_items` | Offene Posten | `customer_id` | Saldo, Liste |

### 13.7 Eingangsrechnungen (Purchase Invoices / AP)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_purchase_invoices` | Eingangsrechnungen | `limit`, `vendor_id`, `open` | Array von Rechnungen |
| `get_purchase_invoice` | Einzelne Eingangsrechnung | `id` | Rechnung + Positionen |
| `create_purchase_invoice` | Eingangsrechnung erstellen | `vendor_id`, `data` | Erstellte Rechnung |
| `update_purchase_invoice` | Eingangsrechnung aktualisieren | `id`, `data` | Aktualisierte Rechnung |
| `post_purchase_invoice` | Eingangsrechnung buchen | `id` | Gebuchte Rechnung |
| `get_open_purchase_items` | Offene Verbindlichkeiten | `vendor_id` | Saldo, Liste |

### 13.8 Angebote (Quotations)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_quotations` | Angebotsliste | `type` (sales/request), `customer_id`/`vendor_id`, `closed` | Array von Angeboten |
| `get_quotation` | Einzelnes Angebot laden | `id` | Angebot + Positionen + Kunde/Lieferant |
| `get_quotation_by_number` | Angebot nach Nummer | `number` | Angebot |
| `create_quotation` | Angebot erstellen | `type`, `customer_id`/`vendor_id`, `data`, `items` | Erstelltes Angebot |
| `update_quotation` | Angebot aktualisieren | `id`, `data`, `items` | Aktualisiertes Angebot |
| `delete_quotation` | Angebot löschen | `id` | Erfolg/Fehler |
| `close_quotation` | Angebot abschließen | `id` | Geschlossenes Angebot |
| `convert_quotation_to_order` | Angebot → Auftrag | `id` | Erstellter Auftrag |
| `convert_quotation_to_invoice` | Angebot direkt → Rechnung | `id` | Erstellte Rechnung |
| `duplicate_quotation` | Angebot duplizieren | `id` | Neues Angebot (Kopie) |
| `get_quotation_pdf` | Angebot als PDF | `id`, `template` | PDF-Daten |
| `send_quotation_email` | Angebot per E-Mail | `id`, `to`, `subject`, `body` | Erfolg/Fehler |
| `list_quotation_items` | Positionen eines Angebots | `quotation_id` | Array von Positionen |
| `add_quotation_item` | Position hinzufügen | `quotation_id`, `data` (parts_id, qty, price) | Erstellte Position |
| `update_quotation_item` | Position aktualisieren | `item_id`, `data` | Aktualisierte Position |
| `delete_quotation_item` | Position löschen | `item_id` | Erfolg/Fehler |
| `get_quotation_status` | Angebotsstatus | `id` | Status (offen/angenommen/abgelehnt/überfällig) |
| `mark_quotation_accepted` | Als angenommen markieren | `id` | Erfolg/Fehler |
| `mark_quotation_rejected` | Als abgelehnt markieren | `id`, `reason` | Erfolg/Fehler |

**Angebotstypen:**
- `sales_quotation` - Verkaufsangebot (Kunde)
- `request_quotation` - Anfrage/Lieferantenangebot (Lieferant)

### 13.9 Aufträge (Orders)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_orders` | Auftragsliste | `type` (sales/purchase), `customer_id`/`vendor_id`, `closed`, `delivered` | Array von Aufträgen |
| `get_order` | Einzelnen Auftrag laden | `id` | Auftrag + Positionen + Kunde/Lieferant |
| `get_order_by_number` | Auftrag nach Nummer | `number` | Auftrag |
| `create_order` | Auftrag erstellen | `type`, `customer_id`/`vendor_id`, `data`, `items` | Erstellter Auftrag |
| `update_order` | Auftrag aktualisieren | `id`, `data`, `items` | Aktualisierter Auftrag |
| `delete_order` | Auftrag löschen | `id` | Erfolg/Fehler |
| `close_order` | Auftrag abschließen | `id` | Geschlossener Auftrag |
| `reopen_order` | Auftrag wieder öffnen | `id` | Geöffneter Auftrag |
| `convert_order_to_invoice` | Auftrag → Rechnung | `id` | Erstellte Rechnung |
| `create_partial_invoice` | Teillieferung/Rechnung | `id`, `items` (Teilmengen) | Erstellte Rechnung |
| `get_order_pdf` | Auftragsbestätigung als PDF | `id`, `template` | PDF-Daten |
| `send_order_confirmation` | Auftragsbestätigung per Mail | `id`, `to`, `subject`, `body` | Erfolg/Fehler |
| `list_order_items` | Positionen eines Auftrags | `order_id` | Array von Positionen |
| `add_order_item` | Position hinzufügen | `order_id`, `data` | Erstellte Position |
| `update_order_item` | Position aktualisieren | `item_id`, `data` | Aktualisierte Position |
| `delete_order_item` | Position löschen | `item_id` | Erfolg/Fehler |
| `get_order_status` | Auftragsstatus | `id` | Status, offener Betrag, Lieferstatus |
| `get_order_delivery_status` | Lieferstatus | `id` | Geliefert/Teilgeliefert/Offen |
| `link_order_to_invoice` | Mit Rechnung verknüpfen | `order_id`, `invoice_id` | Erfolg/Fehler |
| `get_linked_invoices` | Verknüpfte Rechnungen | `order_id` | Array von Rechnungen |
| `get_linked_delivery_orders` | Verknüpfte Lieferscheine | `order_id` | Array von Lieferscheinen |

**Auftragstypen:**
- `sales_order` - Kundenauftrag
- `purchase_order` - Lieferantenauftrag/Einkaufsbestellung

### 13.10 Lieferscheine (Delivery Orders)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_delivery_orders` | Lieferscheinliste | `is_sales`, `customer_id` | Array von Lieferscheinen |
| `get_delivery_order` | Einzelner Lieferschein | `id` | Lieferschein + Positionen |
| `create_delivery_order` | Lieferschein erstellen | `data`, `items` | Erstellter Lieferschein |
| `update_delivery_order` | Lieferschein aktualisieren | `id`, `data` | Aktualisierter Lieferschein |
| `deliver_delivery_order` | Als geliefert markieren | `id` | Erfolg/Fehler |
| `close_delivery_order` | Lieferschein abschließen | `id` | Geschlossener Lieferschein |

### 13.11 Projekte (Projects)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_projects` | Projektliste | `active`, `customer_id` | Array von Projekten |
| `get_project` | Einzelnes Projekt | `id` | Projekt |
| `get_project_by_number` | Projekt nach Nummer | `number` | Projekt |
| `create_project` | Projekt erstellen | `data` | Erstelltes Projekt |
| `update_project` | Projekt aktualisieren | `id`, `data` | Aktualisiertes Projekt |
| `close_project` | Projekt abschließen | `id` | Geschlossenes Projekt |
| `get_project_turnover` | Projektumsatz | `id` | Umsatz, Kosten, Ergebnis |

### 13.12 Stammdaten (Master Data)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `list_currencies` | Währungen | - | Array von Währungen |
| `list_payment_terms` | Zahlungsbedingungen | - | Array von Zahlungsbedingungen |
| `list_warehouses` | Lager | - | Array von Lagern |
| `list_tax_zones` | Steuerzonen | - | Array von Steuerzonen |
| `list_taxes` | Steuersätze | `taxzone_id` | Array von Steuern |
| `list_pricegroups` | Preisgruppen | - | Array von Preisgruppen |
| `list_partsgroups` | Warengruppen | - | Array von Warengruppen |
| `list_departments` | Abteilungen | - | Array von Abteilungen |
| `list_employees` | Mitarbeiter | `sales` | Array von Mitarbeitern |
| `list_charts` | Buchungskonten | `link`, `category` | Array von Konten |

### 13.13 Berichte & Auswertungen (Reports)

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `get_sales_report` | Umsatzbericht | `from`, `to`, `customer_id` | Umsatz, Ergebnis |
| `get_customer_turnover` | Kundenumsatz | `customer_id`, `year` | Umsatz pro Monat |
| `get_open_items_report` | Offene-Posten-Liste | `customer_id`, `vendor_id` | Liste mit Saldo |
| `get_aging_report` | Debitorenliste | `customer_id` | Fälligkeiten |
| `get_inventory_report` | Lagerbestandsbericht | `warehouse_id` | Bestandsliste |

### 13.14 SEPA-Zahlungen

| Aktion | Beschreibung | Eingabe | Ausgabe |
|--------|--------------|---------|---------|
| `create_sepa_export` | SEPA-Datei erstellen | `invoice_ids`, `type` | SEPA-Export |
| `get_sepa_exports` | SEPA-Dateien | `executed` | Array von Exports |
| `execute_sepa_export` | SEPA-Datei als ausgeführt markieren | `id` | Erfolg/Fehler |

---

## 14. API Request/Response Beispiele

### Kundenliste abrufen

**Request:**
```json
{
  "action": "list_customers",
  "limit": 5,
  "offset": 0
}
```

**Response:**
```json
{
  "status": "success",
  "source": "SL::DB::Manager::Customer",
  "count": 5,
  "customers": [
    {
      "id": 1,
      "customernumber": "K1000",
      "name": "Mustermann GmbH",
      "city": "Berlin",
      "email": "info@mustermann.de",
      "display_name": "K1000 Mustermann GmbH"
    }
  ]
}
```

### Kundensuche

**Request:**
```json
{
  "action": "search_customers",
  "query": "Berlin",
  "limit": 10
}
```

**Response:**
```json
{
  "status": "success",
  "source": "SL::DB::Manager::Customer",
  "query": "Berlin",
  "count": 3,
  "customers": [...]
}
```

### Einzelner Kunde mit Kontakten

**Request:**
```json
{
  "action": "get_customer",
  "id": 123,
  "with_contacts": true
}
```

**Response:**
```json
{
  "status": "success",
  "source": "SL::DB::Customer",
  "customer": {
    "id": 123,
    "customernumber": "K1000",
    "name": "Mustermann GmbH",
    "street": "Musterstraße 1",
    "zipcode": "12345",
    "city": "Berlin",
    "contacts": [
      {
        "cp_id": 456,
        "cp_name": "Müller",
        "cp_givenname": "Hans",
        "cp_email": "hans@mustermann.de"
      }
    ]
  }
}
```

### Angebot erstellen

**Request:**
```json
{
  "action": "create_quotation",
  "type": "sales_quotation",
  "customer_id": 123,
  "data": {
    "transdate": "2024-01-15",
    "notes": "Angebot gültig bis 15.02.2024",
    "intnotes": "Intern: Priorität hoch"
  },
  "items": [
    {
      "parts_id": 1,
      "qty": 10,
      "sellprice": 150.00,
      "description": "Software-Lizenz Enterprise",
      "discount": 10
    },
    {
      "parts_id": 2,
      "qty": 1,
      "sellprice": 2500.00,
      "description": "Implementierungsservice"
    }
  ]
}
```

**Response:**
```json
{
  "status": "success",
  "quotation": {
    "id": 456,
    "quonumber": "AN-2024-0042",
    "type": "sales_quotation",
    "amount": 3850.00,
    "netamount": 3235.29,
    "customer": {
      "id": 123,
      "name": "Mustermann GmbH"
    },
    "items": [
      {
        "id": 789,
        "parts_id": 1,
        "qty": 10,
        "sellprice": 150.00,
        "discount": 10,
        "linetotal": 1350.00
      },
      {
        "id": 790,
        "parts_id": 2,
        "qty": 1,
        "sellprice": 2500.00,
        "linetotal": 2500.00
      }
    ]
  }
}
```

### Angebot zu Auftrag konvertieren

**Request:**
```json
{
  "action": "convert_quotation_to_order",
  "id": 456
}
```

**Response:**
```json
{
  "status": "success",
  "order": {
    "id": 567,
    "ordnumber": "AU-2024-0018",
    "type": "sales_order",
    "amount": 3850.00,
    "netamount": 3235.29,
    "quotation_id": 456,
    "items": [...]
  }
}
```

### Angebot als PDF abrufen

**Request:**
```json
{
  "action": "get_quotation_pdf",
  "id": 456,
  "template": "angebot_standard"
}
```

**Response:**
```json
{
  "status": "success",
  "pdf_base64": "JVBERi0xLjQKJdPr6eEKMSAwIG9iago8PAovVHlw...",
  "filename": "Angebot_AN-2024-0042_Mustermann.pdf"
}
```

### Angebot per E-Mail senden

**Request:**
```json
{
  "action": "send_quotation_email",
  "id": 456,
  "to": "hans@mustermann.de",
  "cc": "info@mustermann.de",
  "subject": "Ihr Angebot AN-2024-0042",
  "body": "Sehr geehrter Herr Müller,\n\nanbei erhalten Sie unser Angebot.\n\nMit freundlichen Grüßen",
  "attach_pdf": true
}
```

**Response:**
```json
{
  "status": "success",
  "message": "E-Mail erfolgreich versendet",
  "sent_at": "2024-01-15T14:30:00Z"
}
```

### Rechnung erstellen

**Request:**
```json
{
  "action": "create_invoice",
  "customer_id": 123,
  "data": {
    "transdate": "2024-01-15",
    "duedate": "2024-02-15",
    "notes": "Bitte überweisen Sie innerhalb von 30 Tagen."
  },
  "items": [
    {
      "parts_id": 1,
      "qty": 2,
      "sellprice": 100.00,
      "description": "Beratungsleistung"
    }
  ]
}
```

**Response:**
```json
{
  "status": "success",
  "invoice": {
    "id": 789,
    "invnumber": "RE-2024-001",
    "amount": 238.00,
    "netamount": 200.00
  }
}
```

---

## 15. Fehlerbehandlung

### Standard-Fehler-Response

```json
{
  "status": "error",
  "message": "Kunde nicht gefunden"
}
```

### Datenbank-Fehler

```json
{
  "status": "error",
  "message": "DB Error: column 'invalid' does not exist"
}
```

### Validierungsfehler

```json
{
  "status": "error",
  "message": "Validation failed",
  "errors": {
    "name": "Pflichtfeld",
    "email": "Ungültiges Format"
  }
}
```

---

## 16. Best Practices

1. **Immer mit `obsolete => 0` filtern** bei Kunden/Lieferanten
2. **Pagination verwenden**: `limit` + `offset`
3. **Eager Loading** für Relationen verwenden
4. **Transactions** bei mehreren Operationen
5. **Fehlerbehandlung** mit eval { } immer implementieren
6. **SQL-Injection vermeiden**: Keine direkten SQL-Queries, nur Rose::DB Methoden

---

*Dokumentation generiert für Finance5 API Server Prototyp*
