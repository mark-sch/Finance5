-- =============================================================================
-- extract_top_gl_record_templates.sql
--
-- Ermittelt die häufigsten Dialogbuchungen des Mandanten und erzeugt daraus
-- INSERT-Statements für Belegvorlagen (record_templates, template_type
-- 'gl_transaction').
--
-- Die Ausgabe enthält keine BEGIN/COMMIT-Zeilen: die Transaktion setzt die
-- aufrufende Seite — belegvorlagen.sh beim apply, händisch psql -1.
-- Kommentar-Kopf und Fuß der Patchdatei schreibt das Tool.
--
-- Aufruf:
--   psql -X -q -v ON_ERROR_STOP=1 \
--        -v limit_count=30 -v min_count=2 -v since_date=NULL \
--        -f scripts/belegvorlagen/sql/extract_top_gl_record_templates.sql
--
-- Variablen:
--   limit_count   höchstens so viele Vorlagen (Default 30)
--   min_count     Mindestanzahl Buchungen pro Buchungstext (Default 2)
--   since_date    nur Buchungen ab diesem Datum als SQL-Literal ('2024-01-01'),
--                 NULL = alle
--   nod           true = keine Kontendubletten (Default false). Siehe unten.
--
-- nod — keine Kontendubletten:
--   Je Kombination aus Soll- und Haben-Konten höchstens eine Vorlage. Der
--   Schlüssel ist die Kontenfolge OHNE Zeilenreihenfolge und OHNE Beträge
--   (konten_key): »Wareneinkauf Hetzner« und »Wareneinkauf Amazon« über
--   3400 an 1200 ergeben beide '1200/H+3400/S' und damit eine Vorlage — die
--   mit den meisten Buchungen. Besteht das Kontenpaar im Mandanten schon als
--   gl_transaction-Vorlage, kommt es ebenfalls nicht noch einmal hinein
--   (bestehend, verglichen über record_template_items.amount1/amount2).
--   Jeder übersprungene Kandidat steht als Kommentarblock im Patch, damit die
--   Auswahl nachprüfbar bleibt; Nummer und Gesamtzahl der Vorlagen zählen nur
--   die gewählten.
-- Zur Logik:
--   * Basis sind gl-Datensätze ohne Eröffnungs-/Schlussbilanz und ohne Storno,
--     mit Buchungstext.
--   * Gruppiert wird über den Buchungstext (gl.description). Signatur einer
--     Buchung ist die Folge «Kontonummer Soll/Haben»; die häufigste Signatur
--     einer Gruppe bestimmt die Musterbuchung (und innerhalb dieser Signatur
--     die letzte Buchung, weil dort die aktuell gültigen Steuerkonten stehen —
--     Beispiel Umsatzsteuer 16 % -> 19 %). Ohne die Signatur würde eine
--     Rückbuchung als Muster taugen und die Vorlage mit verkehrter Richtung
--     erzeugen.
--   * Die Positionen kommen aus acc_trans. Als automatisch erzeugte Steuerzeile
--     gilt eine Zeile, deren chart_link (bei alten Buchungen: chart.link) AP_tax
--     oder AR_tax enthält UND die eine tax_id trägt. Solche Zeilen sind keine
--     Maskenpositionen; sie werden der vorausgehenden Position zugeschlagen, weil
--     in acc_trans der Netto- und nicht der erfasste Bruttobetrag steht — ohne
--     das wären Bruttoeingaben (gl.taxincluded = true) in der Vorlage nicht
--     ausgleichend. Zeilen auf einem Steuerkonto ohne tax_id (z. B. »Erstattung
--     USt.« auf 1776) sind manuell erfasst und bleiben Positionen.
--   * amount1 ist Soll, amount2 ist Haben; das Vorzeichen aus acc_trans
--     (positiv = Soll) wird darauf umgelegt.
--   * project_id, source und memo bleiben leer — in Dialogbuchungen dieses
--     Mandanten sind sie praktisch nie belegt.
--
-- Der erzeugte Patch ist idempotent: existiert die Vorlage bereits oder hat sie
-- schon Positionen, passiert nichts.
-- =============================================================================

\set ON_ERROR_STOP on
\pset tuples_only on
\pset format unaligned
\pset footer off

-- Defaults, falls die Variablen nicht übergeben wurden.
\if :{?limit_count}
\else
\set limit_count 30
\endif
\if :{?min_count}
\else
\set min_count 2
\endif
\if :{?since_date}
\else
\set since_date NULL
\endif
\if :{?nod}
\else
\set nod false
\endif

WITH buchung AS (
  SELECT g.id,
         btrim(g.description)                           AS description,
         g.transdate,
         g.reference,
         g.transaction_description,
         COALESCE(g.taxincluded, FALSE)                 AS taxincluded,
         g.department_id
    FROM gl g
   WHERE COALESCE(g.ob_transaction, FALSE) = FALSE
     AND COALESCE(g.cb_transaction,  FALSE) = FALSE
     AND COALESCE(g.storno,          FALSE) = FALSE
     AND COALESCE(g.description, '')      <> ''
     AND btrim(g.description)             <> ''
     AND (:since_date::date IS NULL OR g.transdate >= :since_date::date)
),
zeile AS (
  -- Alte Buchungen haben chart_link leer; dann entscheidet das Stammkonto,
  -- ob die Zeile eine automatisch erzeugte Steuerzeile ist.
  SELECT a.trans_id,
         a.acc_trans_id,
         a.chart_id,
         a.amount,
         a.tax_id,
         -- Steuerkonto allein genügt nicht: manuell gebuchte Umsätze auf einem
         -- USt-/VSt-Konto tragen tax_id = 0 und sind echte Positionen.
         (COALESCE(NULLIF(a.chart_link, ''), c.link) ~ '(^|:)(AP_tax|AR_tax)(:|$)')
           AND COALESCE(a.tax_id, 0) <> 0               AS ist_steuerzeile
    FROM acc_trans a
    JOIN buchung b ON b.id = a.trans_id
    JOIN chart   c ON c.id = a.chart_id
),
eigener AS (
  -- Steuerzeile der vorausgehenden Maskenposition derselben Buchung zuordnen
  SELECT z.*,
         MAX(CASE WHEN NOT z.ist_steuerzeile THEN z.acc_trans_id END)
           OVER (PARTITION BY z.trans_id ORDER BY z.acc_trans_id
                 ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS pos_id
    FROM zeile z
),
position AS (
  SELECT e.trans_id,
         e.pos_id,
         MAX(e.chart_id) FILTER (WHERE NOT e.ist_steuerzeile) AS chart_id,
         MAX(e.tax_id)   FILTER (WHERE NOT e.ist_steuerzeile) AS tax_id,
         COALESCE(SUM(e.amount) FILTER (WHERE NOT e.ist_steuerzeile), 0) AS netto,
         COALESCE(SUM(e.amount) FILTER (WHERE     e.ist_steuerzeile), 0) AS steuer
    FROM eigener e
   WHERE e.pos_id IS NOT NULL
   GROUP BY e.trans_id, e.pos_id
),
regel AS (
  SELECT p.trans_id,
         p.pos_id,
         ROW_NUMBER() OVER (PARTITION BY p.trans_id ORDER BY p.pos_id) AS pos_nr,
         c.accno,
         c.description AS konto,
         COALESCE(p.tax_id, 0) AS tax_id,
         COALESCE(t.taxdescription, 'keine Steuer') AS steuer_text,
         COALESCE(t.rate, 0)   AS steuer_rate,
         -- bei Bruttoeingabe hat der Nutzer netto + steuer getippt
         CASE WHEN b.taxincluded THEN p.netto + p.steuer ELSE p.netto END AS betrag
    FROM position p
    JOIN buchung b ON b.id = p.trans_id
    JOIN chart   c ON c.id = p.chart_id
    LEFT JOIN tax t ON t.id = p.tax_id
   WHERE p.netto <> 0 OR p.steuer <> 0
),
signatur AS (
  SELECT trans_id,
         string_agg(accno || CASE WHEN betrag > 0 THEN ' Soll' ELSE ' Haben' END,
                    ' + ' ORDER BY pos_nr) AS sig
    FROM regel GROUP BY trans_id
),
variante AS (
  -- je Buchungstext die Kombinationen und ihre Häufigkeit
  SELECT b.description,
         s.sig,
         COUNT(*)                                                  AS sig_anzahl,
         (array_agg(b.id ORDER BY b.transdate DESC, b.id DESC))[1] AS sig_muster_id
    FROM buchung b
    JOIN signatur s ON s.trans_id = b.id
   GROUP BY b.description, s.sig
),
muster_sig AS (
  -- häufigste Signatur je Buchungstext, bei Gleichstand die letzte Buchung
  SELECT v.description,
         v.sig_anzahl,
         v.sig_muster_id,
         ROW_NUMBER() OVER (PARTITION BY v.description
                            ORDER BY v.sig_anzahl DESC, v.sig_muster_id DESC) AS rn
    FROM variante v
),
gruppe AS (
  SELECT v.description,
         SUM(v.sig_anzahl) AS anzahl,
         COUNT(*)          AS varianten
    FROM variante v
   GROUP BY v.description
),
zeitraum AS (
  SELECT description, MIN(transdate) AS erste, MAX(transdate) AS letzte
    FROM buchung
   GROUP BY description
),
gruppe_muster AS (
  SELECT g.*, z.erste, z.letzte,
         m.sig_anzahl AS muster_anzahl, m.sig_muster_id AS muster_id
    FROM gruppe g
    JOIN zeitraum z    ON z.description = g.description
    JOIN muster_sig m  ON m.description = g.description AND m.rn = 1
),
-- Schlüssel einer Buchung: die Konten mit Richtung, sortiert, ohne Beträge.
-- Sortiert (nicht in Positionenreihenfolge), damit dieselbe Buchung mit
-- vertauschten Maskenzeilen denselben Schlüssel ergibt — sonst entstünde aus
-- '3400 an 1200' und '1200 haben + 3400 haben' versehentlich zweimal dieselbe
-- Vorlage.
--
-- Mit DISTINCT: ein Konto, das in einer Buchung sowohl Soll als auch Haben
-- steht, bekommt zwei Einträge (3400/S und 3400/H) und bleibt im Schlüssel;
-- zweimal dasselbe Konto in derselben Richtung wäre ein Tippfehler und würde
-- zu einem einzigen Eintrag.
konten_key AS (
  SELECT r.trans_id,
         string_agg(DISTINCT r.accno
                    || CASE WHEN r.betrag > 0 THEN '/S' ELSE '/H' END,
                    '+' ORDER BY r.accno
                                 || CASE WHEN r.betrag > 0 THEN '/S' ELSE '/H' END) AS konten_key
    FROM regel r
   GROUP BY r.trans_id
),
-- Dieselben Schlüssel aus dem Bestand: welche Kontenpaare der Mandant schon als
-- Vorlage hat. Vorlagen ohne Positionen zählen nicht mit — ein leeres Rüstzeug
-- deckt kein Kontenpaar ab.
-- DISTINCT ist nicht Verzierung: mehrere Bestandsvorlagen können dasselbe
-- Kontenpaar haben (genau das hält --nod ja von neuen Kandidaten ab). Ohne
-- DISTINCT fächert der LEFT JOIN in 'rang' jeden Kandidaten zu so vielen Zeilen
-- auf, wie Vorlagen mit diesem Paar bestehen — und die Duplikate fallen dann as
-- dublette > 1 aus der Auswahl, mit Namen wie „… (7)".
bestehend AS (
  SELECT DISTINCT string_agg(DISTINCT c.accno
                    || CASE WHEN COALESCE(i.amount1, 0) <> 0 THEN '/S' ELSE '/H' END,
                    '+' ORDER BY c.accno
                                 || CASE WHEN COALESCE(i.amount1, 0) <> 0 THEN '/S' ELSE '/H' END) AS konten_key
    FROM record_templates rt
    JOIN record_template_items i ON i.record_template_id = rt.id
    JOIN chart c ON c.id = i.chart_id
   WHERE rt.template_type = 'gl_transaction'
   GROUP BY rt.id
),
rang AS (
  -- Alle Kandidaten, die min_count erreichen, mit drei Zahlen: rang (Reihenfolge
  -- nach Häufigkeit, ohne --nod), dublette (Nr. innerhalb desselben Kontenpaars)
  -- und im_db (Paar besteht schon als Vorlage).
  SELECT gm.*,
         k.konten_key,
         ROW_NUMBER() OVER (ORDER BY gm.anzahl DESC, gm.description) AS rang,
         ROW_NUMBER() OVER (PARTITION BY k.konten_key
                            ORDER BY gm.anzahl DESC, gm.description) AS dublette,
         first_value(gm.description) OVER (PARTITION BY k.konten_key
                                           ORDER BY gm.anzahl DESC, gm.description) AS dublette_bei,
         (b.konten_key IS NOT NULL) AS im_db
    FROM gruppe_muster gm
    JOIN konten_key k ON k.trans_id = gm.muster_id
    LEFT JOIN bestehend b ON b.konten_key = k.konten_key
   WHERE gm.anzahl >= :min_count
),
gesetzt AS (
  -- nod=false lässt jeden Kandidaten durch — dann ist der Ausgang identisch mit
  -- dem Weg ohne diese CTE. nod=true behält je Kontenpaar den häufigsten
  -- Kandidaten und lässt Paare weg, die schon als Vorlage bestehen.
  SELECT r.*,
         (NOT :nod::boolean OR (r.dublette = 1 AND NOT r.im_db)) AS gewaehlt,
         CASE WHEN NOT :nod::boolean THEN ''
              WHEN r.im_db THEN 'Kontenpaar ' || r.konten_key || ' besteht bereits als Vorlage'
              WHEN r.dublette > 1 THEN 'Kontenpaar ' || r.konten_key || ' deckt schon „'
                                        || r.dublette_bei || '“ ab'
              ELSE '' END AS grund
    FROM rang r
),
auswahl AS (
  -- Nummerierung getrennt nach gewählten und übersprungenen Kandidaten, damit
  -- die Fortlaufnummer im Patch bei 1 beginnt und lückenlos bleibt.
  SELECT g.*,
         ROW_NUMBER() OVER (PARTITION BY g.gewaehlt
                            ORDER BY g.anzahl DESC, g.description) AS nr
    FROM gesetzt g
),
begrenzt AS (
  -- limit_count zählt nur die gewählten Vorlagen. Übersprungene werden gezeigt,
  -- wenn sie ohne nod in den Patch gehört hätten (rang <= limit_count) — sonst
  -- stünde der halbe Buchungsbestand als Kommentar unter dem Patch.
  SELECT * FROM auswahl
   WHERE (gewaehlt AND nr <= :limit_count)
      OR (NOT gewaehlt AND :nod::boolean AND rang <= :limit_count)
),
namens AS (
  SELECT a.*,
         b.description             AS buchungstext,
         b.reference               AS muster_reference,
         b.transaction_description AS muster_transdesc,
         b.taxincluded             AS muster_taxincluded,
         b.department_id,
         -- gleiche gekürzte Namen durchnummerieren, sonst schluckt der
         -- Namensguard die zweite Vorlage
         -- Die Fenster partitionieren auch nach gewaehlt: ein übersprungener
         -- Kandidat darf einer echten Vorlage keine Namensnummer wegnehmen.
         CASE WHEN COUNT(*) OVER (PARTITION BY a.gewaehlt, LEFT(b.description, 80)) > 1
                   AND ROW_NUMBER() OVER (PARTITION BY a.gewaehlt, LEFT(b.description, 80)
                                          ORDER BY a.anzahl DESC, a.nr) > 1
              THEN CASE WHEN LENGTH(b.description) > 80 THEN LEFT(b.description, 77) || '… ('
                   || ROW_NUMBER() OVER (PARTITION BY a.gewaehlt, LEFT(b.description, 80)
                                         ORDER BY a.anzahl DESC, a.nr) || ')'
                   ELSE b.description || ' (' || ROW_NUMBER() OVER (PARTITION BY a.gewaehlt, LEFT(b.description, 80)
                                                                   ORDER BY a.anzahl DESC, a.nr) || ')' END
              WHEN LENGTH(b.description) > 80 THEN LEFT(b.description, 77) || '…'
              ELSE b.description END AS name
    FROM begrenzt a
    JOIN buchung b ON b.id = a.muster_id
),
aufbereitet AS (
  SELECT n.nr,
         n.gewaehlt,
         n.grund,
         n.rang,
         n.konten_key,
         n.name,
         n.anzahl,
         n.varianten,
         n.muster_anzahl,
         n.muster_id,
         to_char(n.erste,  'YYYY-MM-DD') AS erste,
         to_char(n.letzte, 'YYYY-MM-DD') AS letzte,
         CASE WHEN n.muster_taxincluded THEN 'ja' ELSE 'nein' END AS brutto,
         COALESCE(quote_nullable(n.muster_reference), 'NULL')      AS ref_text,
         COALESCE(n.department_id::text, 'NULL')                   AS department_id,
         CASE WHEN n.muster_taxincluded THEN 'true' ELSE 'false' END AS taxincluded,
         CASE WHEN round(SUM(CASE WHEN r.betrag > 0 THEN r.betrag ELSE 0 END), 2)
                <> round(SUM(CASE WHEN r.betrag < 0 THEN -r.betrag ELSE 0 END), 2)
              THEN 'ACHTUNG: Soll und Haben ungleich — Vorlage in der Maske ergänzen '
                   'oder diesen Block löschen (z. B. einseitige USt.-Buchung).'
              ELSE '' END AS hinweis,
         COALESCE(quote_nullable(n.muster_transdesc), 'NULL')      AS transdesc,
         quote_literal(n.name)                                     AS name_sql,
         round(SUM(CASE WHEN r.betrag > 0 THEN r.betrag ELSE 0 END), 2) AS summe_soll,
         round(SUM(CASE WHEN r.betrag < 0 THEN -r.betrag ELSE 0 END), 2) AS summe_haben,
         string_agg(
           format('--     %-6s %-42s %s %14s  Steuer: %s (%s %%)',
                  r.accno, left(r.konto, 42),
                  CASE WHEN r.betrag > 0 THEN 'Soll ' ELSE 'Haben' END,
                  replace(to_char(round(abs(r.betrag), 2), 'FM99999999990.00'), '.', ','),
                  r.steuer_text,
                  replace(to_char(round(r.steuer_rate * 100, 2), 'FM990.00'), '.', ',')),
           E'\n' ORDER BY r.pos_nr) AS kommentar,
         string_agg(
           format('  (%s, %L, %s, %s, %s)',
                  r.pos_nr,
                  r.accno,
                  r.tax_id,
                  CASE WHEN r.betrag > 0 THEN to_char(round(r.betrag,  2), 'FM99999999990.00') ELSE '0.00' END,
                  CASE WHEN r.betrag < 0 THEN to_char(round(-r.betrag, 2), 'FM99999999990.00') ELSE '0.00' END),
           E',\n' ORDER BY r.pos_nr) AS werte
    FROM namens n
    JOIN regel r ON r.trans_id = n.muster_id
   GROUP BY n.nr, n.gewaehlt, n.grund, n.rang, n.konten_key,
            n.name, n.anzahl, n.varianten, n.muster_anzahl, n.muster_id,
            n.erste, n.letzte, n.muster_taxincluded, n.muster_reference,
            n.department_id, n.muster_transdesc
)
-- Ein SELECT für beide Arten von Blöcken: Nummerierung, Reihenfolge und die
-- Gesamtzahl stammen aus derselben Quelle, und der Übersprungene bleibt als
-- Kommentar erhalten, statt einfach zu fehlen.
SELECT CASE
         WHEN NOT a.gewaehlt THEN format(
  E'-- ---------------------------------------------------------------------------\n'
|| E'-- übersprungen (--nod): %1$s\n'
|| E'--   %2$s Buchungen | ohne nod wäre es Vorlage Nr. %3$s | Konten: %4$s\n'
|| E'--   Grund: %5$s\n'
|| E'-- ---------------------------------------------------------------------------\n\n',
  a.name, a.anzahl, a.rang, a.konten_key, a.grund)
         ELSE format(
  E'-- ---------------------------------------------------------------------------\n'
|| E'-- [%1$s/%2$s] %3$s\n'
|| E'--   %4$s Buchungen | %5$s bis %6$s | Brutto erfasst: %7$s | Kontenvarianten: %8$s\n'
|| E'--   Muster: gl.id %9$s (Signatur %10$s/%4$s mal so) | Referenz dort: %11$s\n'
|| E'--   Konten (Schlüssel für nod): %22$s\n'
|| E'--   Positionen:\n'
|| E'%12$s\n'
|| E'--   Summe Soll %19$s | Haben %20$s\n'
|| CASE WHEN a.hinweis = '' THEN '' ELSE E'--   %21$s\n' END
|| E'-- ---------------------------------------------------------------------------\n'
|| E'INSERT INTO record_templates\n'
|| E'       (template_name, template_type, currency_id, department_id, project_id,\n'
|| E'        employee_id, taxincluded, ob_transaction, cb_transaction, reference,\n'
|| E'        description, notes, show_details, transaction_description, bank_import_template)\n'
|| E'SELECT %13$s, %14$s, d.currency_id, %15$s, NULL,\n'
|| E'       NULL, %16$s, false, false, NULL,\n'
|| E'       %13$s, NULL, false, %17$s, false\n'
|| E'  FROM defaults d\n'
|| E' WHERE NOT EXISTS (SELECT 1 FROM record_templates rt\n'
|| E'                    WHERE rt.template_name = %13$s\n'
|| E'                      AND rt.template_type = %14$s);\n'
|| E'\n'
|| E'INSERT INTO record_template_items\n'
|| E'       (record_template_id, chart_id, tax_id, project_id, amount1, amount2, source, memo)\n'
|| E'SELECT rt.id, c.id, v.tax_id, NULL, v.amount1, v.amount2, NULL, NULL\n'
|| E'  FROM record_templates rt\n'
|| E'  CROSS JOIN (VALUES\n'
|| E'%18$s\n'
|| E'        ) AS v (pos, accno, tax_id, amount1, amount2)\n'
|| E'  JOIN chart c ON c.accno = v.accno\n'
|| E' WHERE rt.template_name = %13$s\n'
|| E'   AND rt.template_type = %14$s\n'
|| E'   AND NOT EXISTS (SELECT 1 FROM record_template_items i\n'
|| E'                   WHERE i.record_template_id = rt.id)\n'
|| E' ORDER BY v.pos;\n'
|| E'\n',
  CASE WHEN a.nr < 10 THEN '0' || a.nr::text ELSE a.nr::text END,
  (SELECT COUNT(*) FROM aufbereitet WHERE gewaehlt),
  a.name,
  a.anzahl,
  a.erste,
  a.letzte,
  a.brutto,
  a.varianten,
  a.muster_id,
  a.muster_anzahl,
  a.ref_text,
  a.kommentar,
  a.name_sql,
  '''gl_transaction''::record_template_type',
  a.department_id,
  a.taxincluded,
  a.transdesc,
  a.werte,
  replace(to_char(a.summe_soll,  'FM999999990D00'), '.', ','),
  replace(to_char(a.summe_haben, 'FM999999990D00'), '.', ','),
  a.hinweis,
  a.konten_key
       )
     END AS block
  FROM aufbereitet a
 ORDER BY a.gewaehlt DESC, a.nr;
