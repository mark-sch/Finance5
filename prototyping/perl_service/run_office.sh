#!/bin/bash

# Finance5 API Server mit SSH-Tunnel
# Baut einen Tunnel zu 192.168.0.232:5432 und startet den Perl-Server

set -e  # Beenden bei Fehlern

# Konfiguration
SSH_USER="sunny5"
SSH_HOST="192.168.0.232"
LOCAL_PORT="54320"
REMOTE_PORT="5432"
SSH_TUNNEL_OPTS="-N -L ${LOCAL_PORT}:localhost:${REMOTE_PORT}"

# Pfade
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SOCKET_PATH="/tmp/finance5_api.sock"

echo "================================================================"
echo "Finance5 API Server - mit SSH-Tunnel"
echo "================================================================"
echo ""
echo "Konfiguration:"
echo "  SSH-Verbindung: ${SSH_USER}@${SSH_HOST}"
echo "  Tunnel: localhost:${LOCAL_PORT} -> ${SSH_HOST}:${REMOTE_PORT}"
echo ""

# Prüfen ob SSH verfügbar ist
if ! command -v ssh &> /dev/null; then
    echo "FEHLER: SSH ist nicht installiert"
    exit 1
fi

# Alten Socket aufräumen
if [ -S "${SOCKET_PATH}" ]; then
    echo "[CLEANUP] Entferne alten Socket..."
    rm -f "${SOCKET_PATH}"
fi

# SSH-Tunnel aufbauen
echo "[1/3] Baue SSH-Tunnel auf..."
echo "      Verbinde mit ${SSH_USER}@${SSH_HOST}..."

# SSH im Hintergrund starten
ssh ${SSH_TUNNEL_OPTS} "${SSH_USER}@${SSH_HOST}" &
SSH_PID=$!

# Kurz warten, damit der Tunnel aufgebaut werden kann
sleep 2

# Prüfen ob SSH-Prozess läuft
if ! kill -0 $SSH_PID 2>/dev/null; then
    echo "FEHLER: SSH-Tunnel konnte nicht aufgebaut werden"
    echo "      Bitte prüfen Sie:"
    echo "      - Ist der SSH-Host erreichbar? (ping ${SSH_HOST})"
    echo "      - Sind die Credentials korrekt?"
    echo "      - Ist der SSH-Key eingerichtet?"
    exit 1
fi

echo "      SSH-Tunnel aktiv (PID: $SSH_PID)"
echo "      Port ${LOCAL_PORT} -> (${SSH_HOST}) localhost:${REMOTE_PORT}"
echo ""

# Cleanup-Funktion für das Beenden
cleanup() {
    echo ""
    echo "================================================================"
    echo "[CLEANUP] Beende Server und Tunnel..."
    
    # Perl-Server beenden (falls noch laufend)
    if [ -n "$PERL_PID" ] && kill -0 $PERL_PID 2>/dev/null; then
        echo "          Beende Perl-Server (PID: $PERL_PID)..."
        kill $PERL_PID 2>/dev/null || true
        wait $PERL_PID 2>/dev/null || true
    fi
    
    # SSH-Tunnel beenden
    if kill -0 $SSH_PID 2>/dev/null; then
        echo "          Beende SSH-Tunnel (PID: $SSH_PID)..."
        kill $SSH_PID 2>/dev/null || true
        wait $SSH_PID 2>/dev/null || true
    fi
    
    # Socket aufräumen
    if [ -S "${SOCKET_PATH}" ]; then
        rm -f "${SOCKET_PATH}"
    fi
    
    echo "          Aufgeräumt."
    echo "================================================================"
}

# Trap für verschiedene Signale
trap cleanup EXIT INT TERM

# Hinweis zur Konfiguration
echo "[2/3] Prüfe Datenbank-Konfiguration..."
echo ""
echo "      WICHTIG: Stellen Sie sicher, dass in config/kivitendo.conf"
echo "      der Port ${LOCAL_PORT} eingestellt ist:"
echo ""
echo "      [authentication/database]"
echo "      host = localhost"
echo "      port = ${LOCAL_PORT}"
echo "      ..."
echo ""

# Temporäre Konfigurationsdatei erstellen (optional)
# Diese überschreibt den Port für diesen Lauf
export DB_PORT_OVERRIDE="${LOCAL_PORT}"

echo "[3/3] Starte Perl-Server..."
echo ""

# Zum Verzeichnis wechseln und Server starten
cd "${SCRIPT_DIR}"
perl server_sl.pl &
PERL_PID=$!

# Warten auf den Perl-Server
wait $PERL_PID
PERL_EXIT_CODE=$?

echo ""
echo "Perl-Server beendet (Exit Code: $PERL_EXIT_CODE)"

# Exit-Code weitergeben
exit $PERL_EXIT_CODE
