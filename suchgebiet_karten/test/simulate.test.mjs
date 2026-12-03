import test from 'node:test';
import assert from 'node:assert/strict';
import { teamFieldCells, sawtoothOrder, simPath, simStep, simNote, SIM_NOTES, outlinePath, jitterPath } from '../web/simulate.js';
import { newProject } from '../web/store.js';

function withFields() {
  const p = newProject('Test');
  p.area = { north: 1, south: 0, west: 0, east: 1 };
  p.cellM = 100;
  p.marks.push({ id: 't1', kind: 'team', label: 'Team 1', color: '#d50000' });
  // 2x2 Felder: (0,0) (1,0) (0,1) (1,1) – alle Team 1
  p.fills = { '0,0': 't1', '1,0': 't1', '0,1': 't1', '1,1': 't1' };
  return p;
}

test('teamFieldCells: nur Felder des gefragten Teams, mit Feldmitte', () => {
  const p = withFields();
  const cells = teamFieldCells(p, 't1');
  assert.equal(cells.length, 4);
  assert.ok(cells.every((c) => Number.isFinite(c.lat) && Number.isFinite(c.lon)));
  assert.equal(teamFieldCells(p, 'keiner').length, 0);
});

test('sawtoothOrder: Zeilen der Reihe nach, Spalten abwechselnd (Rasenmäher-Muster)', () => {
  const cells = [
    { c: 0, r: 0 }, { c: 1, r: 0 },
    { c: 0, r: 1 }, { c: 1, r: 1 },
  ];
  const order = sawtoothOrder(cells);
  assert.deepEqual(order.map((c) => [c.c, c.r]), [[0, 0], [1, 0], [1, 1], [0, 1]]);
});

test('simPath: Weg über alle Felder eines Teams in Sägezahn-Reihenfolge', () => {
  const p = withFields();
  const path = simPath(p, 't1');
  assert.equal(path.cells.length, 4);
  assert.equal(path.pts.length, 4);
  assert.deepEqual(path.pts[0], [path.cells[0].lat, path.cells[0].lon]);
});

test('simStep: Fortschritt 0..1 -> entsprechend viele Felder/Punkte, ganz fertig bei 1', () => {
  const p = withFields();
  const path = simPath(p, 't1');
  assert.deepEqual(simStep(path, 0), { doneCells: [], pts: [], complete: false, pct: 0 });
  const half = simStep(path, 0.5);
  assert.equal(half.doneCells.length, 2);
  assert.equal(half.complete, false);
  assert.equal(half.pct, 50);
  const full = simStep(path, 1);
  assert.equal(full.doneCells.length, 4);
  assert.equal(full.complete, true);
  // ein einziges Feld erst bei winzigem Fortschritt > 0, nicht erst ab 25 %
  assert.equal(simStep(path, 0.01).doneCells.length, 1);
});

test('outlinePath: Sägezahn-Bahnen innerhalb eines rechteckigen Umrisses, abwechselnde Richtung', () => {
  const rect = [[50.002, 8.0], [50.002, 8.004], [50.0, 8.004], [50.0, 8.0]]; // ~220 x 280 m
  const pts = outlinePath(rect, 50);
  assert.ok(pts.length >= 4);
  for (const [lat, lon] of pts) {
    assert.ok(lat >= 49.999 && lat <= 50.003);
    assert.ok(lon >= 7.999 && lon <= 8.005);
  }
  assert.deepEqual(outlinePath([[1, 1], [1, 2]]), []); // zu wenige Punkte
});

test('simPath: ohne Rasterfelder, aber mit zugeteiltem Umriss (Übung erstellen) -> Bahnen aus dem Umriss', () => {
  const p = newProject('Test');
  p.items = [{ kind: 'track', to: 't1', pts: [[50.002, 8.0], [50.002, 8.004], [50.0, 8.004], [50.0, 8.0]] }];
  const path = simPath(p, 't1');
  assert.ok(path.cells.length >= 4);
  assert.equal(path.pts.length, path.cells.length);
  assert.deepEqual(simPath(p, 'anderes-team'), { cells: [], pts: [] });
});

test('simPath: importiertes Auftrags-Projekt des HF (kein „to“, nur „fromEl“) -> trotzdem Bahnen aus dem Umriss', () => {
  // v130.61: packItem/unpackItem (share.js) geben „to“ beim Senden/Übernehmen eines Auftrags nicht mit –
  // auf dem HF-Gerät trägt das zugeteilte Item nur „fromEl: true“ (und kein „prev“, sonst wäre es die Spur
  // eines früheren Teams). simPath('team') muss das Item trotzdem als eigenen Umriss erkennen.
  const p = newProject('Test');
  p.items = [
    { kind: 'track', fromEl: true, prev: 'altes-team', pts: [[1, 1], [1, 2], [2, 2]] }, // Spur eines früheren Teams -> nicht die eigene
    { kind: 'track', fromEl: true, pts: [[50.002, 8.0], [50.002, 8.004], [50.0, 8.004], [50.0, 8.0]] },
  ];
  const path = simPath(p, 'team');
  assert.ok(path.cells.length >= 4);
  assert.equal(path.pts.length, path.cells.length);
});

test('jitterPath: verschiebt jeden Punkt nur leicht (paar Meter), gleiche Länge, nicht alle identisch', () => {
  const pts = [[50.0, 8.0], [50.001, 8.001], [50.002, 8.0]];
  const out = jitterPath(pts, 8, () => 0.9); // feste "Zufallszahl" -> deterministisch prüfbar
  assert.equal(out.length, pts.length);
  for (let i = 0; i < pts.length; i++) {
    const dLat = Math.abs(out[i][0] - pts[i][0]) * 111320;
    const dLon = Math.abs(out[i][1] - pts[i][1]) * 111320 * Math.cos((pts[i][0] * Math.PI) / 180);
    assert.ok(dLat <= 8.01 && dLon <= 8.01, `Punkt ${i} verschoben um mehr als jitterM`);
  }
  assert.notDeepEqual(out[0], pts[0]);
  const same = jitterPath(pts, 0, () => 0.5);
  assert.deepEqual(same, pts); // jitterM 0 -> keine Verschiebung
});

test('simNote: liefert immer einen der festen Texte', () => {
  assert.ok(SIM_NOTES.includes(simNote(() => 0)));
  assert.ok(SIM_NOTES.includes(simNote(() => 0.999)));
});
