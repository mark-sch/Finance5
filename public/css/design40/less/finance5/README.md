# Finance5-Theme

Das Theme ergänzt design40 über die Upstream-Hooks `custom.less` und
`custom_less_variables.less`. Eigene Regeln nur hier, nie in `menu.less`,
`tables.less` oder `scaffolding.less`.

Bauen (aus `public/css/design40/less/`, ein Entry-Point wie in `READ_ME.md` beschrieben):

    npx --yes -p less -p less-plugin-clean-css lessc --clean-css=--advanced style.less ../style.css

`main.css` im gleichen Ordner ist ein Symlink auf `style.css`, `main.less` ist ein
Teilchenwerk ohne eigene Variablen und wird nicht direkt gebaut. Die generierte
`style.css` wird committet, weil Upstream sie ebenfalls generiert ausliefert.
Der Build ist auf node01 byte-reproduzierbar geprüft: ohne eigene Änderungen erzeugt
`style.less` die von Upstream ausgelieferte `style.css` exakt (153385 Bytes). Ein
globales Installieren von `lessc` ist nicht nötig; das Paket heißt `less`, das
Programm darin `lessc`.
