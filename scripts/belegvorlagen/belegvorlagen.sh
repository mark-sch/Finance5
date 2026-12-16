#!/usr/bin/env bash
#
# belegvorlagen.sh — Belegvorlagen (record_templates) aus den häufigsten
# Dialogbuchungen eines Mandanten erzeugen, prüfen und einspielen.
#
# Befehle:
#   extract  häufigste Buchungstexte lesen und einen Patch (SQL) nach out/
#            schreiben — inklusive Kommentaren je Vorlage, zum Nachprüfen
#   test     Patch in einer Transaktion anwenden und zurückrollen (ROLLBACK):
#            zeigt, was passieren würde, ohne etwas zu ändern
#   apply    Patch einspielen (nach Trockenlauf und Rückfrage mit COMMIT)
#   status   Buchungszahlen und vorhandene Vorlagen eines Mandanten
#   clients  in der Auth-Datenbank registrierte Mandanten auflisten
#   verify   angelegte Vorlagen mit Positionen und Summen listen
#   remove   Vorlagen nach Namen löschen (apply überspringt vorhandene Namen,
#            für «neu anlegen statt behalten» also erst remove, dann apply)
#
# Verbindungen: die Auth-Datenbank kommt aus config/kivitendo.conf, die
# Mandantendatenbanken aus auth.clients (dbhost/dbport/dbname/dbuser/dbpasswd).
# Passwörter werden weder ausgegeben noch in Dateien geschrieben.
#
# Die erzeugten Patchdateien enthalten Buchungsdaten eines Mandanten und liegen
# deshalb in out/, das über out/.gitignore nicht versioniert wird.
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
CONF="${KIVITENDO_CONF:-$ROOT/config/kivitendo.conf}"
SQL_DIR="$HERE/sql"
OUT_DIR="${F5_RT_OUT:-$HERE/out}"
EXTRACT_SQL="$SQL_DIR/extract_top_gl_record_templates.sql"

LIMIT_COUNT=30
MIN_COUNT=2
SINCE_DATE=""
LIMIT_SET=0
MINCOUNT_SET=0
SINCE_SET=0
NO_DUPES=0
REMOVE_ALL=0
SOURCE_CLIENT=""
TARGET_CLIENT=""
PATCH_FILE=""
ASSUME_YES=0
DB_USER_OVERRIDE=""
declare -a REMOVE_NAMES=()

usage() {
  cat <<'EOF'
Verwendung: belegvorlagen.sh BEFEHL [Optionen]

Befehle:
  clients                          Mandanten aus der Auth-Datenbank auflisten
  status    [--client C]           Buchungszahlen und Vorlagen eines Mandanten
  extract   [--client C] [Optionen] Patch aus den häufigsten Buchungen erzeugen
  test      [--target C] [--patch F] Patch-Trockenlauf (Transaktion mit ROLLBACK)
  apply     [--target C] [--patch F] Patch einspielen (COMMIT nach Rückfrage)
  verify    [--target C]           Vorlagen mit Positionen und Summen listen
  remove    [--target C] --name N [--name N ...]  benannte Vorlagen löschen
  remove    [--target C] --all     alle gl_transaction-Vorlagen löschen

Optionen:
  --client C        Quell-Mandant für extract/status: Name, Datenbankname oder id
  --target C        Ziel-Mandant (Default: der Wert von --client)
  --limit N         Anzahl Vorlagen im Patch (Default 30)
  --min-count N     Mindestanzahl Buchungen je Buchungstext (Default 2)
  --since JJJJ-MM-TT  nur Buchungen ab diesem Datum berücksichtigen
  --nod             keine Kontendubletten: je Kombination aus Soll- und
                    Haben-Konten nur eine Vorlage. »Wareneinkauf Hetzner« und
                    »Wareneinkauf Amazon« auf denselben Konten (3400 an 1200)
                    ergeben dann die eine Vorlage mit den meisten Buchungen;
                    die übrigen stehen als Kommentar im Patch. Kontenpaare, die
                    im Mandanten schon als Vorlage bestehen, kommen ebenfalls
                    nicht noch einmal hinein. Verglichen werden die Konten,
                    nicht die Beträge — gleiche Konten, andere Beträge sind
                    dieselbe Vorlage.
  --patch F         Patchdatei (Default: neueste Datei in out/)
  --db-user U       DB-Benutzer der Mandantendatenbank erzwingen
  --yes             ohne Rückfragen durchlaufen
  --help            dieser Text

Rückfragen: 'extract' fragt Anzahl, Mindestanzahl und Datum im Terminal nur,
wenn keine der drei Optionen gegeben ist. Ab einer Option arbeitet die Liste
mit den genannten Werten und den Defaults der übrigen — 'extract --limit 30'
läuft also ohne Frage durch. 'apply' und 'remove' fragen immer nach, bevor sie
ändern; ohne Terminal (Skript, Cron) ist das ein Abbruch, dort --yes nutzen.

Typischer Durchlauf:
  scripts/belegvorlagen/belegvorlagen.sh extract --limit 30
  #  -> out/record_templates-<datum>.sql öffnen und die Buchungssätze prüfen
  scripts/belegvorlagen/belegvorlagen.sh test
  scripts/belegvorlagen/belegvorlagen.sh apply
  scripts/belegvorlagen/belegvorlagen.sh verify
EOF
}

# ------------------------------------------------------------------- Hilfsfunktionen

rel_path() {  # Pfad relativ zur Projektwurzel, egal wie das Skript aufgerufen wurde
  local p="$1"
  case "$p" in /*) ;; *) p="$PWD/$p" ;; esac
  realpath -s --relative-to="$ROOT" "$p" 2>/dev/null || printf '%s' "${p#"$ROOT"/}"
}

TOOL_REL="$(rel_path "${BASH_SOURCE[0]}")"

die()  { printf 'Fehler: %s\n' "$*" >&2; exit 1; }
note() { printf '» %s\n' "$*"; }
have_tty() { [ -t 0 ]; }

ini_get() {  # ini_get SECTION KEY
  awk -v want_sec="$1" -v want_key="$2" '
    /^[[:space:]]*[#;]/ { next }
    /^[[:space:]]*\[/ {
      sec = $0
      gsub(/^[[:space:]]*\[|[[:space:]]*\].*$/, "", sec)
      next
    }
    /=/ {
      eq = index($0, "=")
      key = substr($0, 1, eq - 1)
      val = substr($0, eq + 1)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", key)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", val)
      if (sec == want_sec && key == want_key) { print val; exit }
    }
  ' "$CONF"
}

require_conf() {
  [ -r "$CONF" ] || die "Konfigurationsdatei nicht lesbar: $CONF"
  AUTH_HOST="$(ini_get authentication/database host)"
  AUTH_PORT="$(ini_get authentication/database port)"
  AUTH_DB="$(ini_get authentication/database db)"
  AUTH_USER="$(ini_get authentication/database user)"
  AUTH_PASS="$(ini_get authentication/database password)"
  [ -n "${AUTH_DB:-}" ] || die "[authentication/database] in $CONF enthält keinen Eintrag db"
  : "${AUTH_HOST:=localhost}" "${AUTH_PORT:=5432}" "${AUTH_USER:=postgres}"
}

ask_yes() {  # ask_yes FRAGE STANDARD(j|n)
  local question="$1" def="${2:-n}" reply
  [ "$ASSUME_YES" = 1 ] && return 0
  have_tty || die "Rückfrage nötig, aber kein Terminal — mit --yes laufen lassen"
  printf '%s [j/%s]: ' "$question" "$def"
  IFS= read -r reply || return 1
  reply="${reply:-$def}"
  case "$reply" in
    [jJyY]*) return 0 ;;
    *) return 1 ;;
  esac
}

ask_value() {  # ask_value FRAGE STANDARD
  local question="$1" def="$2" reply
  have_tty || { printf '%s\n' "$def"; return; }
  # Die Frage MUSS auf stderr stehen: der Aufrufer holt den Wert mit
  # $(ask_value …), und was auf stdout geschrieben wird, landet im Wert statt
  # auf dem Bildschirm. Ohne das: stand die Frage unsichtbar in $limit
  # ("Anzahl Vorlagen [30]: 30"), die Zahlprüfung fiel, und das Skript wirkte
  # beim Warten auf eine Eingabe, die niemand sehen konnte, als hinge es.
  printf '%s [%s]: ' "$question" "$def" >&2
  IFS= read -r reply || reply="$def"
  printf '%s\n' "${reply:-$def}"
}

# ------------------------------------------------------------------ Mandantensuche

ps_auth() {  # psql gegen die Auth-Datenbank, maschinenlesbar
  # --pset pager=off: ohne das hält psql auf einem Terminal in less an — bei
  # 'remove --all' mit 30 Vorlagen blieb das Bild stehen und sah wie ein
  # Hänger aus, nicht wie eine Liste.
  PGPASSWORD="$AUTH_PASS" psql -X -q -w -A -t -F $'\t' --pset pager=off \
    -h "$AUTH_HOST" -p "$AUTH_PORT" -U "$AUTH_USER" -d "$AUTH_DB" "$@"
}

CLIENT_ID="" CLIENT_NAME="" CLIENT_HOST="" CLIENT_PORT="" CLIENT_DB="" CLIENT_USER="" CLIENT_PASS=""

client_load() {  # client_load SPEZ|""  ("" = Standardmandant)
  local spec="${1:-}" row
  # psql-Interpolation (:'want') gibt es nur bei SQL aus Datei oder stdin, nicht bei -c
  row="$(printf '%s\n' "
    SELECT id, name, dbhost, dbport, dbname, dbuser, coalesce(dbpasswd,''), coalesce(is_default,false)
      FROM auth.clients
     WHERE name = :'want' OR dbname = :'want' OR id::text = :'want'
        OR (:'want' = '' AND is_default)
     ORDER BY is_default DESC NULLS LAST, id
     LIMIT 1" | ps_auth -v want="$spec" -f -)" \
    || die "Mandant '$spec' konnte nicht gelesen werden (Auth-DB $AUTH_HOST:$AUTH_PORT/$AUTH_DB, Benutzer $AUTH_USER)"
  [ -n "$row" ] || die "Mandant '$spec' nicht gefunden — 'clients' listet die registrierten Mandanten"

  IFS=$'\t' read -r CLIENT_ID CLIENT_NAME CLIENT_HOST CLIENT_PORT CLIENT_DB CLIENT_USER CLIENT_PASS _ <<<"$row"
  [ -n "$DB_USER_OVERRIDE" ] && CLIENT_USER="$DB_USER_OVERRIDE"
  : "${CLIENT_HOST:=localhost}" "${CLIENT_PORT:=5432}"
}

ps_db() {  # psql gegen die zuletzt geladene Mandantendatenbank
  PGPASSWORD="$CLIENT_PASS" psql -X -q -w --pset pager=off \
    -h "$CLIENT_HOST" -p "$CLIENT_PORT" \
    -U "$CLIENT_USER" -d "$CLIENT_DB" "$@"
}

describe_client() {
  printf 'Mandant : %s (id %s) — Datenbank %s auf %s:%s als %s\n' \
    "$CLIENT_NAME" "$CLIENT_ID" "$CLIENT_DB" "$CLIENT_HOST" "$CLIENT_PORT" "$CLIENT_USER"
}

ps_db_check() {  # prüft, ob die Datenbank die Belegvorlagen-Tabellen hat
  local ok
  ok="$(ps_db -A -t -c "select count(*) from information_schema.tables where table_name = 'record_templates'")" \
    || die "Datenbank $CLIENT_DB nicht erreichbar (Benutzer $CLIENT_USER, Host $CLIENT_HOST)"
  [ "${ok:-0}" != "0" ] || die "Datenbank $CLIENT_DB hat keine Tabelle record_templates — dort läuft kein Kivitendo ab 3.5.0"
}

newest_patch() {
  ls -1t "$OUT_DIR"/record_templates-*.sql 2>/dev/null | head -1 || true
}

prepare_patch() {
  if [ -z "$PATCH_FILE" ]; then
    PATCH_FILE="$(newest_patch)"
    [ -n "$PATCH_FILE" ] || die "kein Patch in $OUT_DIR — zuerst 'extract' laufen lassen (--help)"
    note "neuester Patch: $PATCH_FILE"
  fi
  [ -r "$PATCH_FILE" ] || die "Patchdatei nicht lesbar: $PATCH_FILE"
}

count_patch_templates() {
  grep -c '^INSERT INTO record_templates$' "$1" || true
}

# ----------------------------------------------------------------------- Befehle

cmd_clients() {
  require_conf
  note "Mandanten aus $AUTH_HOST:$AUTH_PORT/$AUTH_DB"
  ps_auth -c "
    SELECT '  ' || id || '  ' || name || '  ' || dbhost || ':' || dbport || '/' || dbname ||
           '  (Benutzer ' || dbuser || ')' || CASE WHEN is_default THEN '  [Standard]' ELSE '' END
      FROM auth.clients ORDER BY is_default DESC NULLS LAST, id"
}

cmd_status() {
  require_conf
  client_load "${SOURCE_CLIENT:-$TARGET_CLIENT}"
  describe_client
  ps_db_check

  local drafts='NULL'
  [ "$(ps_db -A -t -c "select count(*) from information_schema.tables where table_name = 'drafts'")" != 0 ] \
    && drafts="(select count(*) from drafts)"

  ps_db -c "
    SELECT 'Dialogbuchungen ohne Bilanz'  AS kennzahl, count(*)::text AS wert
      FROM gl WHERE COALESCE(ob_transaction,false) = false AND COALESCE(cb_transaction,false) = false
    UNION ALL
    SELECT 'davon mit Buchungstext', count(*)::text FROM gl
      WHERE COALESCE(ob_transaction,false) = false AND COALESCE(cb_transaction,false) = false
        AND COALESCE(description,'') <> ''
    UNION ALL
    SELECT 'letzte Buchung', max(transdate)::text FROM gl
    UNION ALL
    SELECT 'Belegvorlagen gl_transaction', count(*)::text FROM record_templates
      WHERE template_type = 'gl_transaction'
    UNION ALL
    SELECT 'Belegvorlagen ar_transaction', count(*)::text FROM record_templates
      WHERE template_type = 'ar_transaction'
    UNION ALL
    SELECT 'Belegvorlagen ap_transaction', count(*)::text FROM record_templates
      WHERE template_type = 'ap_transaction'
    UNION ALL
    SELECT 'Entwürfe (drafts)', $drafts::text"
}

cmd_extract() {
  require_conf
  client_load "$SOURCE_CLIENT"
  describe_client
  ps_db_check

  local limit="$LIMIT_COUNT" minc="$MIN_COUNT" since="$SINCE_DATE"
  # Rückfragen nur, wenn gar kein Wert angegeben wurde. Wer --limit,
  # --min-count oder --since nennt, arbeitet bewusst mit Optionen; die
  # übrigen zwei bleiben dann bei ihrem Default, statt einzeln abgefragt zu
  # werden — 'extract --limit 30' aus der README läuft so ohne jede Frage
  # durch. Ein Wert, der schon dasteht, würde beim Fragen ohnehin überschrieben.
  if have_tty && [ "$ASSUME_YES" != 1 ] \
     && [ "$LIMIT_SET" = 0 ] && [ "$MINCOUNT_SET" = 0 ] && [ "$SINCE_SET" = 0 ]; then
    limit="$(ask_value "Anzahl Vorlagen" "$limit")"
    minc="$(ask_value "Mindestanzahl Buchungen je Buchungstext" "$minc")"
    since="$(ask_value "nur Buchungen ab Datum (leer = alle)" "$since")"
  fi
  [ -n "$limit" ] && [ "$limit" = "${limit//[!0-9]/}" ] \
    || die "--limit braucht eine ganze Zahl (bekommen: '$limit')"
  [ -n "$minc" ] && [ "$minc" = "${minc//[!0-9]/}" ] \
    || die "--min-count braucht eine ganze Zahl (bekommen: '$minc')"
  # since kommt unverändert in ein SQL-Zitat (-v since_date="'…'"): ohne
  # Formstrenge wäre es ein Einbruch in die Abfrage, kein Tippfehler.
  if [ -n "$since" ]; then
    case "$since" in
      [0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]) ;;
      *) die "--since braucht JJJJ-MM-TT (bekommen: '$since')" ;;
    esac
  fi

  mkdir -p "$OUT_DIR"
  local stamp file since_sql=NULL
  stamp="$(date +%Y-%m-%d-%H%M%S)"
  file="$OUT_DIR/record_templates-$stamp.sql"
  [ -n "$since" ] && since_sql="'$since'"

  local patch_rel
  patch_rel="$(rel_path "$file")"

  local nod=$([ "$NO_DUPES" = 1 ] && echo true || echo false)
  note "Erzeuge Patch aus $CLIENT_DB (limit=$limit, min_count=$minc, since=${since:-alle}, nod=$nod)"

  {
    cat <<EOF
-- ============================================================================
-- Belegvorlagen-Patch: Dialogbuchungen als record_templates (gl_transaction)
--
-- erzeugt     : $(date '+%Y-%m-%d %H:%M:%S')
-- Werkzeug    : $TOOL_REL
-- Abfrage     : $(rel_path "$EXTRACT_SQL")
-- Quelle      : Mandant $CLIENT_NAME (id $CLIENT_ID), Datenbank $CLIENT_DB auf $CLIENT_HOST:$CLIENT_PORT
-- Parameter   : limit=$limit, min_count=$minc, since=${since:-keiner}, nod=$nod
--
-- Prüfen und anwenden:
--   $TOOL_REL test  --patch $patch_rel
--   $TOOL_REL apply --patch $patch_rel
--   händisch: psql -X -1 -v ON_ERROR_STOP=1 -h $CLIENT_HOST -U $CLIENT_USER -d $CLIENT_DB -f $patch_rel
--
-- Zum Händisch ändern:
--   Die Kommentare über jedem Block beschreiben die gefundene Buchung. Die
--   VALUES-Zeilen sind die Buchungssätze: (pos, Kontonummer, tax_id, Soll, Haben).
--   Beträge mit Punkt als Dezimaltrenner — das ist SQL, nicht Maskenanzeige.
--   Eine Vorlage ganz entfernen: ihren Block (Kommentar und beide INSERTs) löschen.
--   tax_id 0 bedeutet «keine Steuer»; 778, 379 usw. sind die Steuerkonten dieses
--   Mandanten (siehe Tabelle tax).
--
-- Der Patch ist idempotent: existiert die Vorlage bereits oder hat sie schon
-- Positionen, überspringen die Statements sie.
-- ============================================================================

EOF

    ps_db -v ON_ERROR_STOP=1 -v limit_count="$limit" -v min_count="$minc" \
          -v since_date="$since_sql" -v nod="$nod" -A -t -f "$EXTRACT_SQL"

    cat <<'EOF'
-- ============================================================================
-- Ende des Patches
-- ============================================================================
EOF
  } >"$file"

  local anzahl
  anzahl="$(count_patch_templates "$file")"
  note "Patch geschrieben: $file"
  printf '  Vorlagen im Patch : %s\n' "$anzahl"
  printf '  Größe             : %s\n' "$(du -h "$file" | cut -f1)"
  echo
  if [ "$anzahl" = "0" ]; then
    note "Keine Vorlagen erzeugt — min_count zu hoch, oder keine Buchungen mit Buchungstext?"
  else
    printf 'Weiter: %s test --patch %s\n' "$TOOL_REL" "$file"
  fi
}

run_patch() {  # run_patch ROLLBACK|COMMIT
  local commit="$1" vor
  [ -n "$CLIENT_DB" ] || die "kein Ziel-Mandant geladen"

  vor="$(ps_db -A -t -c "select count(*) from record_templates where template_type = 'gl_transaction'")"

  {
    printf 'BEGIN;\n'
    cat "$PATCH_FILE"
    cat <<EOF
SELECT '  Vorlagen gl_transaction nach dem Patch: ' || count(*)::text || ' (vorher ' || $vor || ')'
  FROM record_templates WHERE template_type = 'gl_transaction';
SELECT '  Positionen dazu: ' || count(*)::text
  FROM record_template_items i
  JOIN record_templates rt ON rt.id = i.record_template_id
 WHERE rt.template_type = 'gl_transaction';
SELECT '  Vorlagen ohne Position (Kontonummer unbekannt?): ' || count(*)::text
  FROM record_templates rt
  LEFT JOIN record_template_items i ON i.record_template_id = rt.id
 WHERE rt.template_type = 'gl_transaction' AND i.id IS NULL;
SELECT '  ohne Position: ' || rt.template_name
  FROM record_templates rt
 WHERE rt.template_type = 'gl_transaction'
   AND NOT EXISTS (SELECT 1 FROM record_template_items i
                    WHERE i.record_template_id = rt.id)
 ORDER BY rt.template_name;
SELECT '  davon Soll ungleich Haben (bei Netto-Eingabe mit Steuer normal): '
       || count(*)::text
  FROM (SELECT i.record_template_id
          FROM record_template_items i
          JOIN record_templates rt ON rt.id = i.record_template_id
         WHERE rt.template_type = 'gl_transaction'
         GROUP BY i.record_template_id
        HAVING round(sum(coalesce(i.amount1,0)),2) <> round(sum(coalesce(i.amount2,0)),2)) x;
EOF
    printf '%s;\n' "$commit"
  } | ps_db -v ON_ERROR_STOP=1 -A -t
}

cmd_test() {
  require_conf
  prepare_patch
  client_load "${TARGET_CLIENT:-$SOURCE_CLIENT}"
  describe_client
  ps_db_check
  note "Trockenlauf: Transaktion wird mit ROLLBACK beendet, die Datenbank bleibt unverändert"
  run_patch ROLLBACK
  note "Trockenlauf fertig"
}

cmd_apply() {
  require_conf
  prepare_patch
  client_load "${TARGET_CLIENT:-$SOURCE_CLIENT}"
  describe_client
  ps_db_check
  printf '  Patchdatei        : %s\n' "$PATCH_FILE"
  printf '  Vorlagen im Patch : %s\n' "$(count_patch_templates "$PATCH_FILE")"
  echo
  note "Trockenlauf:"
  # Die Ausgabe des Trockenlaufs wird eingefangen, um die Vorlagen ohne
  # Positionen zu benennen: der INSERT der Positionen joint chart per INNER
  # JOIN. Fehlt ein Konto in chart (zwischen extract und apply gelöscht),
  # bleiben alle Positionen einer Vorlage aus, und sie steht leer im Mandanten
  # — ohne_positions wäre still.
  local trockenlauf
  trockenlauf="$(run_patch ROLLBACK)"
  printf '%s\n' "$trockenlauf"
  local ohne
  ohne="$(printf '%s\n' "$trockenlauf" \
         | sed -n 's/^  Vorlagen ohne Position[^:]*: \([0-9][0-9]*\)$/\1/p')"
  if [ "${ohne:-0}" != "0" ]; then
    echo
    note "ACHTUNG: $ohne Vorlage(n) blieben ohne Position — das Konto fehlt in chart."
    printf '%s\n' "$trockenlauf" | sed -n 's/^  ohne Position: //p'
    ask_yes "trotzdem anwenden?" n || die "abgebrochen"
  fi
  echo
  ask_yes "Patch wirklich anwenden (COMMIT auf $CLIENT_DB)?" n || die "abgebrochen"
  run_patch COMMIT
  note "Patch eingespielt — Kontrolle mit: $(basename "$0") verify --target '$CLIENT_NAME'"
}

cmd_verify() {
  require_conf
  client_load "${TARGET_CLIENT:-$SOURCE_CLIENT}"
  describe_client
  ps_db_check
  ps_db -c "
    SELECT rt.template_name,
           count(i.id)                                AS positionen,
           coalesce(sum(i.amount1), 0)::numeric(12,2)  AS soll,
           coalesce(sum(i.amount2), 0)::numeric(12,2)  AS haben,
           rt.taxincluded                             AS brutto,
           to_char(rt.itime, 'YYYY-MM-DD HH24:MI')    AS angelegt
      FROM record_templates rt
      LEFT JOIN record_template_items i ON i.record_template_id = rt.id
     WHERE rt.template_type = 'gl_transaction'
     GROUP BY rt.id, rt.template_name, rt.taxincluded, rt.itime
     ORDER BY rt.itime DESC, rt.template_name"
}

cmd_remove() {
  require_conf
  client_load "${TARGET_CLIENT:-$SOURCE_CLIENT}"
  describe_client
  ps_db_check

  [ ${#REMOVE_NAMES[@]} -gt 0 ] || [ "$REMOVE_ALL" = 1 ] \
    || die "kein --name und kein --all angegeben (--help)"
  [ "$REMOVE_ALL" != 1 ] || [ ${#REMOVE_NAMES[@]} -eq 0 ] \
    || die "--all und --name schließen sich aus (--help)"

  # Die Bedingung bestimmt, was gelöscht wird — beide Zweige landen in demselben
  # DELETE, damit die Rückfrage genau das ankündigt, was passiert.
  #   --name : die genannten Vorlagen, jeden Typs
  #   --all  : nur gl_transaction, also was dieses Werkzeug erzeugt. Vorlagen vom
  #            Typ ar_transaction/ap_transaction hat ein Mensch angelegt; die in
  #            einen Sammeldelete zu nehmen wäre nicht wiederzubekommen.
  local bedingung
  if [ "$REMOVE_ALL" = 1 ]; then
    bedingung="template_type = 'gl_transaction'"
  else
    local names=() n
    for n in "${REMOVE_NAMES[@]}"; do
      names+=("$(printf '%s\n' "select quote_literal(:'n')" | ps_db -v n="$n" -A -t -f -)")
    done
    bedingung="template_name IN ($(IFS=,; printf '%s' "${names[*]}"))"
  fi

  local anzahl
  anzahl="$(ps_db -A -t -c "select count(*) from record_templates where $bedingung")"
  if [ "${anzahl:-0}" = "0" ]; then
    note "keine Vorlagen gefunden — nichts zu löschen"
    return
  fi

  note "$anzahl Vorlagen betroffen:"
  ps_db -c "
    SELECT template_name || '  (' || template_type || ', angelegt ' || to_char(itime,'YYYY-MM-DD') || ')'
      FROM record_templates WHERE $bedingung ORDER BY itime, template_name" \
    || die "Vorlagen konnten nicht gelesen werden"

  local angelegte_typen=""
  if [ "$REMOVE_ALL" = 1 ]; then
    angelegte_typen="$(ps_db -A -t -c "
      SELECT COALESCE(string_agg(t, ', '), '')
        FROM (SELECT template_type || ': ' || count(*)::text AS t
                FROM record_templates
               WHERE template_type <> 'gl_transaction'
               GROUP BY template_type) x")"
    # Eigene if-Regel, nicht '[ -n … ] && note …': das letzte Kommando der
    # Funktion bestimmt ihren Rückgabewert, und bei set -e würde ein leerer
    # Befund (nur gl_transaction vorhanden) das Skript beenden.
    if [ -n "$angelegte_typen" ]; then
      note "unangetastet bleiben: $angelegte_typen"
    fi
  fi

  local frage="diese $anzahl Vorlagen samt Positionen löschen?"
  [ "$REMOVE_ALL" = 1 ] && frage="ALLE $anzahl gl_transaction-Vorlagen samt Positionen löschen?"
  ask_yes "$frage" n || die "abgebrochen"
  ps_db -c "DELETE FROM record_templates WHERE $bedingung"
  note "gelöscht (record_template_items hängen über ON DELETE CASCADE mit ab)"
}

# ------------------------------------------------------------------ Argumente

COMMAND="${1:-}"
[ $# -gt 0 ] && shift
while [ $# -gt 0 ]; do
  # Ein Optionswert muss da sein: ohne diese Prüfung bricht 'shift 2' mit
  # "shift: count larger than $#" ab — bei set -e ein Abbruch ohne Meldung.
  case "$1" in
    --client|--source|--target|--limit|--min-count|--since|--patch|--name|--db-user)
      [ $# -ge 2 ] || die "$1 braucht einen Wert (--help)" ;;
  esac
  case "$1" in
    --client|--source) SOURCE_CLIENT="$2"; TARGET_CLIENT="${TARGET_CLIENT:-$2}"; shift 2 ;;
    --target)  TARGET_CLIENT="$2"; shift 2 ;;
    --limit)   LIMIT_COUNT="$2"; LIMIT_SET=1; shift 2 ;;
    --min-count) MIN_COUNT="$2"; MINCOUNT_SET=1; shift 2 ;;
    --since)   SINCE_DATE="$2"; SINCE_SET=1; shift 2 ;;
    --nod)     NO_DUPES=1; shift ;;
    # --all und das nackte 'all' gehören nur zu 'remove': bei extract würde ein
    # stillschweigend ignoriertes --all vorgaukeln, etwas sei gelöscht worden.
    --all|all)
      [ "$COMMAND" = remove ] || die "$1 gehört zu 'remove' (--help)"
      REMOVE_ALL=1; shift ;;
    --patch)   PATCH_FILE="$2"; shift 2 ;;
    --name)    REMOVE_NAMES+=("$2"); shift 2 ;;
    --db-user) DB_USER_OVERRIDE="$2"; shift 2 ;;
    --yes|-y)  ASSUME_YES=1; shift ;;
    --help|-h) usage; exit 0 ;;
    *) die "unbekannte Option: $1 (--help)" ;;
  esac
done

case "$COMMAND" in
  clients) cmd_clients ;;
  status)  cmd_status ;;
  extract) cmd_extract ;;
  test)    cmd_test ;;
  apply)   cmd_apply ;;
  verify)  cmd_verify ;;
  remove)  cmd_remove ;;
  ''|--help|-h) usage ;;
  *) die "unbekannter Befehl: $COMMAND (--help)" ;;
esac
