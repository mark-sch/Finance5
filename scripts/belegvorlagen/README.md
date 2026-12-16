# Belegvorlagen aus häufigen Buchungen

Werkzeug, um aus den schon vorhandenen Dialogbuchungen eines Mandanten
Belegvorlagen (`record_templates`, Typ `gl_transaction`) zu machen. Kivitendo ab
3.5.0 kennt Belegvorlagen nur als Dialog **in** der Buchungsmaske
(»mehr« → »Belegvorlagen«); ein Menüpunkt gibt es nicht. Neue Vorlagen entstehen
dort einzeln von Hand. Dieses Werkzeug liest die häufigsten Buchungstexte und
erzeugt daraus einen prüfbaren SQL-Patch.

Alle Befhle im Folgenden laufen aus dem Projektwurzelverzeichnis (dem
Verzeichnis mit `config/` und `SL/`); Pfade sind relativ dazu angegeben.

## Dateien

| Datei | Inhalt |
|---|---|
| `belegvorlagen.sh` | interaktives Werkzeug: `clients`, `status`, `extract`, `test`, `apply`, `verify`, `remove` |
| `sql/extract_top_gl_record_templates.sql` | die Abfrage, die den Patch erzeugt (hier lassen sich Gruppe, Filter und Texte ändern) |
| `out/` | erzeugte Patchdateien — über `out/.gitignore` nicht versioniert |

## Verbindung zu den Datenbanken

Die Auth-Datenbank kommt aus `config/kivitendo.conf` (Abschnitt
`[authentication/database]`), die Mandantendatenbanken aus `auth.clients`
(`dbhost`, `dbport`, `dbname`, `dbuser`, `dbpasswd`). Passwörter werden weder
ausgegeben noch in Dateien geschrieben. Ohne `config/kivitendo.conf` hilft
`KIVITENDO_CONF=/pfad/zur/datei` vor dem Aufruf.

## Ablauf

```bash
# 1) Was ist da? Mandanten und Buchungszahlen
scripts/belegvorlagen/belegvorlagen.sh clients
scripts/belegvorlagen/belegvorlagen.sh status

# 2) Patch erzeugen und ansehen/bearbeiten
scripts/belegvorlagen/belegvorlagen.sh extract --limit 30
$EDITOR scripts/belegvorlagen/out/record_templates-<stempel>.sql

# 3) Trockenlauf (Transaktion mit ROLLBACK, Datenbank bleibt unverändert)
scripts/belegvorlagen/belegvorlagen.sh test

# 4) Anwenden (nach Rückfrage COMMIT) und kontrollieren
scripts/belegvorlagen/belegvorlagen.sh apply
scripts/belegvorlagen/belegvorlagen.sh verify
```

In der Buchungsmaske erscheinen die Vorlagen danach unter »mehr« →
»Belegvorlagen«.

`extract` fragt Anzahl, Mindestanzahl und Datum im Terminal **nur**, wenn keine
der drei Optionen angegeben ist. Ab einer Option arbeitet die Liste mit den
genannten Werten und den Defaults der übrigen — `extract --limit 30` läuft also
ohne Frage durch. Ohne Terminal (Skript, Cron) wird nicht gefragt, sondern der
Default genommen.

## Ohne Kontendubletten: `--nod`

Ohne `--nod` bekommt jeder Buchungstext eine eigene Vorlage, auch wenn zwei
Buchungstexte auf **denselben Konten** buchen. Das ist häufig: »Wareneinkauf
Hetzner« und »Wareneinkauf Amazon« laufen beide über 3400 an 1200 und ergeben
zwei Vorlagen, die in der Maske denselben Buchungssatz anbieten.

Mit `--nod` gilt je Kombination aus Soll- und Haben-Konten **höchstens eine**
Vorlage:

```bash
scripts/belegvorlagen/belegvorlagen.sh extract --limit 30 --min-count 3 --nod
```

* Verglichen werden die **Konten**, nicht die Beträge: dieselben Konten mit
  anderen Beträgen sind dieselbe Vorlage.
* Der Schlüssel ist die Kontenfolge **ohne Zeilenreihenfolge** — dieselbe
  Buchung mit vertauschten Maskenzeilen ergibt denselben Schlüssel.
* Von mehreren Kandidaten mit gleichem Kontenpaar gewinnt der mit den meisten
  Buchungen; die übrigen werden **nicht** als eigene Vorlage angelegt.
* Besteht das Kontenpaar im Mandanten schon als `gl_transaction`-Vorlage, kommt
  es ebenfalls nicht noch einmal hinein.
* Die übersprungenen Kandidaten stehen als Kommentar im Patch — mit Grund und
  dem Namen der Vorlage, die sie abdeckt. So bleibt die Auswahl nachprüfbar und
  der Patch zeigt, warum ein Buchungstext fehlt.

## Vorlagen löschen

```bash
# einzelne Vorlagen nach Namen
scripts/belegvorlagen/belegvorlagen.sh remove --client 1 --name 'Wareneinkauf …'

# alle gl_transaction-Vorlagen des Mandanten
scripts/belegvorlagen/belegvorlagen.sh remove --client 1 --all
```

`remove` zeigt vor dem Löschen, was betroffen ist, und fragt nach. `--all`
fasst nur die Vorlagen vom Typ `gl_transaction` — also die, die dieses Werkzeug
erzeugt. Vorlagen vom Typ `ar_transaction`/`ap_transaction` hat ein Mensch
angelegt; sie bleiben unangetastet, und das Werkzeug sagt, wie viele es gibt.
`--all` und `--name` schließen sich aus.

## Was der Patch tut

Pro Vorlage genau zwei Statements, beide idempotent:

1. `INSERT INTO record_templates … WHERE NOT EXISTS (gleicher Name)` —
   existiert die Vorlage schon, passiert nichts.
2. `INSERT INTO record_template_items … WHERE NOT EXISTS (Positionen dieser
   Vorlage)` — vorhandene Positionen werden nicht verdoppelt.

Der Patch enthält kein `BEGIN`/`COMMIT`; das Werkzeug wickelt ihn in eine
Transaktion. Händisch entspricht das `psql -X -1 -v ON_ERROR_STOP=1 …`.

## Den Patch von Hand ändern

Jeder Block beginnt mit Kommentaren: Buchungstext, Anzahl der Treffer,
Zeitraum, Kontenvarianten, Musterbuchung (`gl.id`), die Konten (Schlüssel für
`--nod`) und die einzelnen Positionen mit Kontonummer, Betrag und Steuer. Die
`VALUES`-Zeilen sind die Buchungssätze:

```sql
CROSS JOIN (VALUES
  (1, '3400', 778, 0.00, 10.58),
  (2, '1200', 0, 10.58, 0.00)
) AS v (pos, accno, tax_id, amount1, amount2)
```

* `pos` Reihenfolge in der Maske, `accno` Kontonummer (über `chart` aufgelöst),
  `tax_id` Steuernummer aus `tax` (0 = keine Steuer), `amount1` Soll,
  `amount2` Haben.
* Beträge mit **Punkt** als Dezimaltrenner — das ist SQL, nicht Maskenanzeige.
* Eine Vorlage nicht wollen: den kompletten Block (Kommentare und beide INSERTs)
  löschen.
* Einzelne Position ändern: Betrag, Konto oder `tax_id` in der VALUES-Zeile
  anpassen. Danach gilt: Die Vorlage wird übersprungen, wenn sie schon
  existiert — also erst `remove --name '…'` laufen lassen und dann erneut
  `apply`.

Sinnvolle Nacharbeit in der Maske statt im Patch: Referenzen mit
Datumsvariablen (`<%reference_date FORMAT=%m/%Y%>`, `<%current_month_long%>`),
Abteilung, und der Haken »Bankimport Vorlage« für wiederkehrende
Bankbewegungen.

## Wie die Abfrage buchen erkennt

*Gruppiert* wird über `gl.description`. Als Muster dient die Buchung mit der
*häufigsten Kontensignatur* (Folge aus Kontonummer und Soll/Haben) und innerhalb
dieser Signatur die zeitlich letzte — so bleiben Rückbuchungen und alte
Steuersätze (16 % → 19 %) nicht als Vorlage stehen.

Ausgeschlossen sind Eröffnungsbilanz, Schlussbilanz und Storno.

`acc_trans`-Zeilen auf einem USt-/VSt-Konto **mit** `tax_id` sind automatisch
erzeugte Steuerzeilen; sie werden der vorausgehenden Position zugeschlagen, damit
Bruttoeingaben (`gl.taxincluded = true`) wieder als Bruttobetrag in der Vorlage
stehen. Zeilen auf einem Steuerkonto *ohne* `tax_id` sind manuell gebuchte
Positionen (z. B. »Erstattung USt.« auf 1776) und bleiben erhalten.

## Grenzen und Warnungen

* `test` und `apply` melden »Vorlagen ohne Position« (Kontonummer im Ziel nicht
  vorhanden) und »Soll ungleich Haben«. Das ist bei Nettoeingaben mit Steuer
  normal — die Maske rechnet die Steuer beim Buchen dazu. Der Patch-Kopf
  vermerkt es zusätzlich pro Block.
* Fehlt ein Konto in `chart`, bleibt die **ganze** Vorlage ohne Positionen: der
  INSERT der Positionen löst `chart` per INNER JOIN auf. `apply` benennt solche
  Vorlagen vor dem COMMIT und fragt ein zweites Mal nach.
* Es werden nur Dialogbuchungen (`gl_transaction`) erzeugt.
  Debitoren-/Kreditorenvorlagen (`ar_transaction`, `ap_transaction`) haben eine
  andere Struktur (Kunde/Lieferant, `ar_ap_chart_id`); dafür ist diese Abfrage
  nicht gebaut.
* `project_id`, `source` und `memo` bleiben leer — in Dialogbuchungen sind sie
  praktisch nie belegt.
* Gruppierung nur über den Buchungstext: unterschiedliche Schreibweisen desselben
  Vorgangs ergeben unterschiedliche Vorlagen. Nach dem ersten Anwenden aufräumen.

## Datenpolitik

Die Dateien in `out/` enthalten echte Buchungsdaten eines Mandanten
(Kontonummern, Beträge, Buchungstexte). Sie sind über `out/.gitignore`
ausgeschlossen und dürfen nicht committet oder gepusht werden. Vor einem Push
kontrollieren:

```bash
git status --porcelain scripts/belegvorlagen
git rev-list --objects --all | grep -c 'belegvorlagen/out/record_templates'   # muss 0 sein
```

Der zweite Befehl zählt nur die erzeugten Patchdateien. `out/.gitignore` selbst ist
versioniert und taucht in `git rev-list --objects` auf — deshalb der Filter auf
`record_templates`; ohne ihn wäre das Ergebnis nie 0.
