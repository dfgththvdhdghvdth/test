// ONYX playground — appelle le moteur d'obfuscation via /api/obfuscate
const $ = (id) => document.getElementById(id);
const srcEl = $('src'), outEl = $('out'), presetEl = $('preset'), seedEl = $('seed');
const loaderChk = $('loader'), loaderRow = $('loaderRow'), loaderUrl = $('loaderUrl');
const btn = $('obfBtn'), errEl = $('pgError'), statsEl = $('pgStats');

const fmt = (n) => Number(n).toLocaleString('fr-FR');

loaderChk.addEventListener('change', () => {
  loaderRow.classList.toggle('hidden', !loaderChk.checked);
});

function refreshInputSize() {
  const size = new Blob([srcEl.value]).size;
  if (!outEl.value) statsEl.textContent = fmt(size) + ' o en entrée';
}
srcEl.addEventListener('input', refreshInputSize);
refreshInputSize();

// Boutons des cartes presets : définissent le select puis scrollent
document.querySelectorAll('[data-preset]').forEach((b) => {
  b.addEventListener('click', () => {
    presetEl.value = b.dataset.preset;
    document.getElementById('playground').scrollIntoView({ behavior: 'smooth' });
  });
});

btn.addEventListener('click', async () => {
  errEl.classList.add('hidden');
  btn.disabled = true;
  const oldLabel = btn.textContent;
  btn.textContent = 'Obfuscation en cours…';
  const seedRaw = seedEl.value.trim();
  const payload = {
    source: srcEl.value,
    preset: presetEl.value,
    seed: seedRaw === '' ? null : seedRaw,
    loader_url: loaderChk.checked ? loaderUrl.value.trim() : '',
  };
  try {
    const r = await fetch('/api/obfuscate', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });
    const data = await r.json();
    if (!r.ok || data.error) throw new Error(data.error || ('HTTP ' + r.status));
    outEl.value = data.output;
    if (loaderChk.checked) {
      statsEl.textContent = 'Loader généré — héberge le payload protégé à l\'URL indiquée.';
    } else {
      const s = data.stats;
      statsEl.textContent =
        fmt(s.input_bytes) + ' o → ' + fmt(s.output_bytes) + ' o • ' +
        fmt(s.output_lines) + ' lignes • ' + fmt(s.slots) + ' slots • ' +
        s.real_protos + ' protos réels / ' + s.total_protos + ' total • ' +
        s.passes + ' passe(s) de chiffrement';
    }
  } catch (e) {
    errEl.textContent = 'Erreur : ' + e.message;
    errEl.classList.remove('hidden');
  } finally {
    btn.disabled = false;
    btn.textContent = oldLabel;
  }
});

$('copyBtn').addEventListener('click', async (ev) => {
  if (!outEl.value) return;
  try {
    await navigator.clipboard.writeText(outEl.value);
  } catch (_) {
    outEl.select();
    document.execCommand('copy');
  }
  const b = ev.currentTarget, old = b.textContent;
  b.textContent = 'Copié ✓';
  setTimeout(() => (b.textContent = old), 1600);
});

$('dlBtn').addEventListener('click', () => {
  if (!outEl.value) return;
  const blob = new Blob([outEl.value], { type: 'text/plain;charset=utf-8' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = 'onyx_protected.lua';
  a.click();
  URL.revokeObjectURL(a.href);
});
