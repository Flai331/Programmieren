import test from 'node:test';
import assert from 'node:assert/strict';
import { teamFieldCells, sawtoothOrder, simPath, simStep, simNote, SIM_NOTES } from '../web/simulate.js';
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

test('simNote: liefert immer einen der festen Texte', () => {
  assert.ok(SIM_NOTES.includes(simNote(() => 0)));
  assert.ok(SIM_NOTES.includes(simNote(() => 0.999)));
});
