#!/bin/bash

# Finance5 UDS Server - Installationsskript für Manjaro/Arch Linux
# Installiert alle Perl-Abhängigkeiten für server_sl.pl
# (Rose::DB + alle Finance5 Business Logic Module)

set -e

echo "================================================================"
echo "Finance5 UDS Server - Vollständige Installation"
echo "================================================================"
echo ""

# Prüfen ob pacman verfügbar ist
if ! command -v pacman &> /dev/null; then
    echo "FEHLER: Dieses Script ist für Manjaro/Arch Linux"
    exit 1
fi

echo "[1/4] System-Pakete installieren..."
echo ""

# Perl, PostgreSQL und LaTeX
sudo pacman -S --needed --noconfirm \
    perl \
    perl-dbi \
    perl-dbd-pg \
    postgresql-libs \
    perl-app-cpanminus \
    texlive-latexextra \
    texlive-fonts-recommended \
    texlive-lang-german

echo ""
echo "[2/4] CPAN-Module installieren..."
echo ""

# Rose::DB Module (nicht in Standard-Repos)
echo "  Installing Rose::DB..."
cpanm --sudo --notest Rose::DB

echo "  Installing Rose::DB::Object..."
cpanm --sudo --notest Rose::DB::Object

echo "  Installing Rose::DBx::Cache::Anywhere..."
cpanm --sudo --notest Rose::DBx::Cache::Anywhere

echo ""
echo "[3/4] Zusätzliche Finance5-Abhängigkeiten..."
echo ""

# Vollständige Liste der benötigten Module
modules=(
    "Exception::Lite"
    "DateTime"
    "DateTime::Format::Pg"
    "JSON::PP"
    "YAML::Tiny"
    "List::MoreUtils"
    "Params::Validate"
    "URI::Escape"
    "Try::Tiny"
    "Class::Accessor::Fast"
    "Carp::Assert"
    "PDF::API2"
    "Encode::Locale"
    "MIME::Base64"
    "Scalar::Util"
    "Unicode::Normalize"
    "File::Basename"
    "File::Temp"
    "Template"
    "Text::CSV_XS"
    "Number::Format"
    "Math::BigInt"
    "Math::BigRat"
    "Date::Calc"
    "Sort::Naturally"
)

for mod in "${modules[@]}"; do
    echo "  Checking $mod..."
    perl -M"$mod" -e '' 2>/dev/null || {
        echo "    Installing $mod..."
        cpanm --sudo --notest "$mod"
    }
done

echo ""
echo "[4/4] Installation überprüfen..."
echo ""

# Prüfungsfunktion
check_module() {
    local mod=$1
    if perl -M"$mod" -e '' 2>/dev/null; then
        echo "  ✓ $mod"
        return 0
    else
        echo "  ✗ $mod (FEHLT)"
        return 1
    fi
}

all_ok=1

# Kern-Module prüfen
echo "Kern-Module:"
check_module "DBI" || all_ok=0
check_module "DBD::Pg" || all_ok=0
check_module "Rose::DB" || all_ok=0
check_module "Rose::DB::Object" || all_ok=0
check_module "PDF::API2" || all_ok=0

# Zusätzliche Module prüfen
echo ""
echo "Zusätzliche Module:"
check_module "DateTime" || all_ok=0
check_module "DateTime::Format::Pg" || all_ok=0
check_module "JSON::PP" || all_ok=0
check_module "YAML::Tiny" || all_ok=0
check_module "List::MoreUtils" || all_ok=0

# Finance5-Spezifisch
echo ""
echo "Finance5 Module (müssen im Projekt vorhanden sein):"
echo "  • SL::DB (Rose::DB Erweiterung)"
echo "  • SL::DB::Customer"
echo "  • SL::DB::Manager::Customer"
echo "  • SL::DB::Order"
echo "  • SL::DB::Manager::Order"
echo ""

if [ $all_ok -eq 1 ]; then
    echo "================================================================"
    echo "✓ Alle Perl-Abhängigkeiten installiert!"
    echo "================================================================"
    echo ""
    echo "Server starten mit:"
    echo "  cd prototyping/perl_service"
    echo "  perl server_sl.pl"
    echo ""
    exit 0
else
    echo "================================================================"
    echo "✗ Einige Module fehlen"
    echo "================================================================"
    exit 1
fi
