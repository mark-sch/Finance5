# SSH-Tunnel Scripts

Zwei Varianten zum Starten des Servers mit SSH-Tunnel zur Remote-Datenbank.

## Voraussetzungen

- SSH-Zugang zu `192.168.0.232` eingerichtet (Key-basiert empfohlen)
- PostgreSQL auf Remote-Host läuft auf Port 5432
- Lokaler Port 54320 ist frei

## Varianten

### 1. run.sh - Manuelle Config-Anpassung

Dieses Script startet den Tunnel und den Server, aber Sie müssen zuerst die Config anpassen.

**Schritt 1:** Config anpassen
```bash
# Editieren Sie config/kivitendo.conf
[authentication/database]
host = localhost
port = 54320  # <-- Hier auf Tunnel-Port ändern!
db   = kivitendo_auth
user = postgres
password = ...
```

**Schritt 2:** Script starten
```bash
cd prototyping/perl_service
./run.sh
```

**Vorteile:**
- Einfacher Code, leicht verständlich
- Config bleibt dauerhaft geändert

**Nachteile:**
- Manuelle Config-Änderung nötig
- Vergessenes Zurücksetzen der Config kann Probleme verursachen

---

### 2. run_with_tunnel.sh - Automatische Config (Empfohlen)

Dieses Script passt die Config automatisch an und stellt sie beim Beenden wieder her.

**Einfach starten:**
```bash
cd prototyping/perl_service
./run_with_tunnel.sh
```

**Was passiert automatisch:**
1. Erstellt Backup: `config/kivitendo.conf.backup`
2. Ersetzt Port durch 54320 in der Config
3. Baut SSH-Tunnel auf
4. Startet Perl-Server
5. Bei Beenden: Stellt Original-Config wieder her

**Vorteile:**
- Keine manuelle Config-Änderung
- Original-Config wird automatisch wiederhergestellt
- Keine Seiteneffekte

---

## Credentials anpassen

Öffnen Sie das Script und passen Sie diese Zeilen an:

```bash
# In run.sh oder run_with_tunnel.sh
SSH_USER="user"           # <-- Ihr SSH-Benutzername
SSH_HOST="192.168.0.232"  # <-- Ihre Server-IP
LOCAL_PORT="54320"        # <-- Lokaler Port (falls belegt, ändern)
```

## SSH-Key einrichten (empfohlen)

Für passwortlose Anmeldung:

```bash
# SSH-Key erstellen (falls noch nicht vorhanden)
ssh-keygen -t rsa -b 4096

# Public Key auf Remote-Server kopieren
ssh-copy-id user@192.168.0.232

# Testen
ssh user@192.168.0.232
```

## Fehlerbehebung

### Port bereits belegt
```bash
# Prüfen wer Port 54320 verwendet
lsof -i :54320

# Prozess beenden
kill <PID>

# Oder: Anderen Port im Script wählen
```

### SSH-Verbindung fehlschlägt
```bash
# SSH manuell testen
ssh user@192.168.0.232

# Mit Verbose-Output testen
ssh -v user@192.168.0.232
```

### Tunnel testen
```bash
# Während das Script läuft:
ps aux | grep ssh

# Oder: Verbindung zur DB durch Tunnel testen
psql -h localhost -p 54320 -U postgres -d kivitendo_auth -c "SELECT 1"
```

## Beenden

- **Strg+C** im Terminal drücken
- Oder im anderen Terminal: `pkill -f run.sh`

Das Script räumt automatisch auf:
- Beendet SSH-Tunnel
- Stellt Original-Config wieder her (nur run_with_tunnel.sh)
- Entfernt Unix Socket
