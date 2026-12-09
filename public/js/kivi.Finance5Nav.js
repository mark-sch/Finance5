/* Menüüberzug auf schmalen Fenstern (Task 5). Der Knopf sitzt im Kopf der
   Seite (SL/Layout/Finance5.pm), das Menü ist #menuv3 aus
   templates/design40_webpages/menu/menuv3.html.
   Gearbeitet wird, sobald das Dokument gelesen ist: SL/Form.pm:459 liefert die
   Skripte im Kopf aus, die Elemente kommen danach. jQuery ist für neuen Code
   nicht vorgesehen
   (docs/superpowers/plans/2026-12-08-finance5-gui-port.md:25). */
document.addEventListener('DOMContentLoaded', function () {
  'use strict';

  const haut   = document.querySelector('.finance5-skin');
  const knopf  = haut && haut.querySelector('.finance5-nav-toggle');
  const menue  = document.getElementById('menuv3');
  if (!knopf || !menue) return;

  let offen = false;

  /* Ob geschaltet werden kann, steht im Stylesheet: auf breiten Fenstern ist
     der Knopf per display:none nicht da. Gefragt wird deshalb der berechnete
     Stil und nicht eine zweite Zahl — die 767px wären sonst an zwei Stellen zu
     pflegen (public/css/design40/less/finance5/responsive.less). */
  const schaltbar = () => getComputedStyle(knopf).display !== 'none';

  const wenden = () => {
    if (!schaltbar()) {
      /* Breites Bild: das Menü gehört wieder zum Rahmen. Ohne Attribut greift
         keine der Regel-Gruppen in responsive.less. Der Knopf ist dort per
         display:none nicht im Bild; sein Aria-Zustand wird trotzdem
         zurückgesetzt, damit kein „geöffnet" auf einem verborgenen Knopf steht. */
      delete haut.dataset.f5NavCollapsed;
      knopf.setAttribute('aria-expanded', 'false');
      return;
    }
    haut.dataset.f5NavCollapsed = String(!offen);
    knopf.setAttribute('aria-expanded', String(offen));
  };

  /* Der Knopf kommt mit hidden aus der Antwort: ohne dieses Skript schaltete
     er nichts, sondern kündigte eine Wirkung an, die ausbliebe. */
  knopf.removeAttribute('hidden');
  wenden();

  /* Kein eigener keydown-Handler: ein echtes <button>-Element löst für
     Leertaste und Enter selbst einen Klick aus, und ein zweiter Handler würde
     jeden Druck doppelt zählen. kivi.Finance5Quickbar.js:54-56 wählt bewusst den
     anderen Weg — dort steht ein keydown-Handler, dessen preventDefault gerade
     diesen nativen Klick verhindert; beide Knöpfe sind per Tastatur bedienbar,
     nur nicht auf dieselbe Weise. Wer hier einen Handler ergänzt, muss ihn mit
     demselben preventDefault ausstatten. */
  knopf.addEventListener('click', () => {
    offen = !offen;
    wenden();
  });

  document.addEventListener('keydown', event => {
    if (event.key === 'Escape' && offen && schaltbar()) {
      offen = false;
      wenden();
      knopf.focus();
    }
  });

  /* Zurücksetzen nur bei echtem Stufenwechsel. Ein resize heißt nicht, dass
     das Bild umgeschlagen hat: auf dem Telefon löst schon das Ein- und
     Ausblenden der Adressleiste resize aus, und ein offen gelesenes Menü
     schnappte dabei zu. Verglichen wird die Antwort des Stylesheets — schaltbar
     oder nicht —, nicht eine zweite Zahl (siehe schaltbar). */
  let stufe = schaltbar();
  window.addEventListener('resize', () => {
    const jetzt = schaltbar();
    if (jetzt === stufe) return;
    stufe = jetzt;
    offen = false;
    wenden();
  });
});
