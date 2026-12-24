import test from 'node:test';
import assert from 'node:assert/strict';
import * as S from '../web/special.js';

test('Härte → Temperatur: zwischen den Werten und an den Grenzen', () => {
  const t = S.presetById('siraya-tpu-air').table;
  assert.deepEqual(S.tempForShore(t, 70), { temp: 260, shore: 70, flow: 58 });
  assert.deepEqual(S.tempForShore(t, 72.5), { temp: 255, shore: 73, flow: 63 });
  assert.equal(S.presetById('siraya-tpu-air-95a').table.length, 4);
  assert.equal(S.tempForShore(t, 80).temp, 243);
  assert.equal(S.tempForShore(t, 80).flow, 78);
  assert.equal(S.tempForShore(t, 50).clamped, 'weicher');
  assert.equal(S.tempForShore(t, 50).temp, 270);
  assert.equal(S.tempForShore(t, 95).clamped, 'härter');
  assert.equal(S.tempForShore([], 70), null);
});

test('Vorlage nach Marke/Material, Tabellen-Text hin und zurück', () => {
  assert.equal(S.guessPreset('Siraya Tech', 'TPU Air').id, 'siraya-tpu-air');
  assert.equal(S.guessPreset('Siraya Tech', 'TPU Air 95A').id, 'siraya-tpu-air-95a');
  assert.equal(S.guessPreset('Sunlu', 'TPU Air'), null);
  const t = S.presetById('siraya-tpu-air').table;
  assert.deepEqual(S.textToTable(S.tableToText(t)).map((r) => [r.temp, r.shore, r.flow]), t.map((r) => [r.temp, r.shore, r.flow || 0]));
});

test('Seite auslesen: Tabelle, gedrehte Tabelle, Fließtext, Links', () => {
  const html = `<p>Nozzle temperature: 230 - 270 &deg;C</p><p>Bed Temp: 30–45°C</p><p>Speed 30-60 mm/s</p>
  <p>Dry the filament at 70-80 °C for 4-6 hours.</p>
  <table><tr><th>Print Temp</th><th>Shore Hardness</th><th>Flow Rate</th></tr>
  <tr><td>230-240°C</td><td>~85A</td><td>–</td></tr><tr><td>250 °C</td><td>75A</td><td>65-70%</td></tr></table>
  <a href="/pages/flex-tpu-air-95a-user-manual">95A User Manual</a><a href="/cart">Cart</a>`;
  const r = S.parsePage(html, 'https://siraya.tech/pages/support');
  assert.deepEqual(r.table.map((x) => [x.temp, x.shore, x.flow]), [[235, 85, 0], [250, 75, 68]]);
  assert.equal(r.temp, '230–270');
  assert.equal(r.bed, '30–45');
  assert.equal(r.speed, '30–60');
  assert.equal(r.dry, '4-6 h bei 70-80 °C');
  assert.deepEqual(r.links.map((l) => l.url), ['https://siraya.tech/pages/flex-tpu-air-95a-user-manual']);

  const turned = S.parsePage('<table><tr><td>Temperature</td><td>250°C</td><td>260°C</td></tr><tr><td>Shore A</td><td>75</td><td>70</td></tr></table>');
  assert.deepEqual(turned.table.map((x) => [x.temp, x.shore]), [[250, 75], [260, 70]]);

  const plain = S.parsePage('Bei 240 °C etwa 80A\nBei 270 °C etwa 62A, Fluss 50%');
  assert.deepEqual(plain.table.map((x) => [x.temp, x.shore, x.flow]), [[240, 80, 0], [270, 62, 50]]);
});

test('Umgebrochener Quelltext: Tabellenzeile zählt als eine Zeile', () => {
  const r = S.parsePage(`<table>
    <tr><td><p>Nozzle Temperature</p></td>
        <td><p>230°C - 270°C</p></td></tr>
    <tr><td>Bed Temperature</td>
        <td>30°C - 45°C</td></tr>
    <tr><td>Cooling Fan</td><td>100%</td></tr>
  </table>
  <p>Dry the filament at
     70°C - 80°C for 4-6 hours before printing.</p>`);
  assert.equal(r.temp, '230–270');
  assert.equal(r.bed, '30–45');
  assert.equal(r.fan, '100 %');
  assert.equal(r.dry, '4-6 h bei 70 - 80 °C');
});

test('PDF-Zeilen: Satz mit „temperature … hardness“ ist keine Tabellenüberschrift, Umbruch beim Trocknen', () => {
  const tr = (...c) => `<tr>${c.map((x) => `<td>${x}</td>`).join('')}</tr>`;
  const r = S.parsePage(`<table>${tr('temperature affects hardness and')}${tr('Print Temp (°C)', 'Approx. Shore', 'Flow Rate')}${tr('Hardness', '(%)')}${tr('230°C - 240°C', '~85A', '~85% - 90%')}${tr('250°C', '~75A', '~65% - 70%')}${tr('dry the filament in an oven at 70°C - 80°C')}${tr('for 4-6 hours before printing.')}</table>`);
  assert.deepEqual(r.table, [{ temp: 235, shore: 85, flow: 88 }, { temp: 250, shore: 75, flow: 68 }]);
  assert.equal(r.dry, '4-6 h bei 70 - 80 °C');
});
