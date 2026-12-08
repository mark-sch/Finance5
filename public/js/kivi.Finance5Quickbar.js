/* Schnellzugriffsleiste: Der Klappzustand bleibt pro Browser über ein
   Neuladen hinweg erhalten. Die Skripte werden im Kopf ausgeliefert
   (SL/Form.pm:459), die Leiste selbst kommt erst danach im Körper —
   gearbeitet wird deshalb, sobald das Dokument gelesen ist. */
$(function() {
  'use strict';

  const KEY = 'finance5.quickbar.collapsed';
  const bar = document.querySelector('.finance5-quickbar');
  if (!bar) return;

  const button = bar.querySelector('.finance5-quickbar-toggle');
  const items  = bar.querySelector('#finance5-quickbar-items');

  const apply = collapsed => {
    bar.dataset.f5QuickbarCollapsed = String(collapsed);
    button.setAttribute('aria-expanded', String(!collapsed));
    items.hidden = collapsed;
  };

  const toggle = () => {
    const collapsed = bar.dataset.f5QuickbarCollapsed !== 'true';
    apply(collapsed);
    localStorage.setItem(KEY, String(collapsed));
  };

  apply(localStorage.getItem(KEY) === 'true');

  button.addEventListener('click', toggle);
  button.addEventListener('keydown', event => {
    if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); toggle(); }
  });
});
