/* Schnellzugriffsleiste: Der Klappzustand bleibt pro Browser über ein
   Neuladen hinweg erhalten. Die Skripte werden im Kopf ausgeliefert
   (SL/Form.pm:459), die Leiste selbst kommt erst danach im Körper —
   gearbeitet wird deshalb, sobald das Dokument gelesen ist. DOMContentLoaded
   gibt dieselbe Garantie wie ein Ready-Handler der jQuery-Kette, und der Plan
   verbietet jQuery für neuen Code
   (docs/superpowers/plans/2026-12-08-finance5-gui-port.md:25). */
document.addEventListener('DOMContentLoaded', function() {
  'use strict';

  const KEY = 'finance5.quickbar.collapsed';
  const bar = document.querySelector('.finance5-quickbar');
  if (!bar) return;

  const button = bar.querySelector('.finance5-quickbar-toggle');
  const items  = bar.querySelector('#finance5-quickbar-items');

  // localStorage kann werfen, etwa wenn der Browser Speicher für diese Seite
  // sperrt (privater Modus, cookies deaktiviert). Ohne Fallback bräche hier der
  // ganze Handler ab — die Listener würden nie angehängt und der Knopf wäre tot.
  const sicher = (funktion, ersatz) => {
    try {
      return funktion();
    } catch (error) {
      return ersatz;
    }
  };

  const apply = collapsed => {
    bar.dataset.f5QuickbarCollapsed = String(collapsed);
    button.setAttribute('aria-expanded', String(!collapsed));
    items.hidden = collapsed;
  };

  const toggle = () => {
    const collapsed = bar.dataset.f5QuickbarCollapsed !== 'true';
    apply(collapsed);
    sicher(() => localStorage.setItem(KEY, String(collapsed)));
  };

  // Der Knopf kommt mit hidden aus dem Template: ohne JavaScript schaltete er
  // nichts, sondern kündigte nur eine Wirkung an, die ausbliebe.
  button.removeAttribute('hidden');

  apply(sicher(() => localStorage.getItem(KEY), null) === 'true');

  button.addEventListener('click', toggle);
  // Der Handler zählt nicht doppelt: preventDefault nimmt dem <button> seinen
  // nativen Klick zu Enter und Leertaste weg, also kommt genau ein toggle an.
  // kivi.Finance5Nav.js:43-53 kommt ohne diesen Handler aus und verlässt sich
  // auf ebenjenen nativen Klick — beide Wege sind richtig, nur einer pro Knopf.
  // Wer hier preventDefault streicht oder dort ohne ihn einen Handler ergänzt,
  // bekommt doppelt schaltende Knöpfe.
  button.addEventListener('keydown', event => {
    if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); toggle(); }
  });
});
