import test from 'node:test';
import assert from 'node:assert/strict';
import { splitGridAmong, teamsFromRoster } from '../web/uebung.js';
import { SCENARIOS, scenarioById, rosterFromScenario } from '../web/scenarios.js';
import { makeGrid } from '../web/grid.js';

test('scenarios: mindestens 5 Vorlagen, jede mit genau einer EL-Rolle und Team-Rollen mit gültigem Typ', () => {
  assert.ok(SCENARIOS.length >= 5);
  for (const s of SCENARIOS) {
    assert.ok(s.id && s.title && s.person && s.hint);
    const elRoles = s.roster.filter((r) => !r.ty);
    assert.equal(elRoles.length, 1, `${s.id}: genau eine EL-Rolle`);
    for (const r of s.roster) if (r.ty) assert.ok(['hund', 'kette', 'kfz', 'drohne'].includes(r.ty));
  }
  assert.equal(scenarioById(SCENARIOS[0].id), SCENARIOS[0]);
  assert.equal(scenarioById('gibtsnicht'), null);
});

test('rosterFromScenario: Kopie mit real:false, Original bleibt unverändert', () => {
  const s = SCENARIOS[0];
  const roster = rosterFromScenario(s);
  assert.ok(roster.every((r) => r.real === false));
  roster[0].real = true;
  assert.equal(s.roster[0].real, undefined);
});

test('splitGridAmong: breites Raster -> Spalten-Bänder, jedes Feld genau einer Rolle', () => {
  const grid = { cols: 4, rows: 2 };
  const fills = splitGridAmong(grid, ['a', 'b']);
  assert.equal(Object.keys(fills).length, 8);
  // Spalten 0,1 -> a; Spalten 2,3 -> b (vertical split, da cols >= rows)
  assert.equal(fills['0,0'], 'a');
  assert.equal(fills['1,1'], 'a');
  assert.equal(fills['2,0'], 'b');
  assert.equal(fills['3,1'], 'b');
});

test('splitGridAmong: hohes Raster -> Zeilen-Bänder', () => {
  const grid = { cols: 2, rows: 4 };
  const fills = splitGridAmong(grid, ['a', 'b']);
  assert.equal(fills['0,0'], 'a');
  assert.equal(fills['1,1'], 'a');
  assert.equal(fills['0,2'], 'b');
  assert.equal(fills['1,3'], 'b');
});

test('splitGridAmong: echtes Raster aus makeGrid, keine Rollen -> keine Felder', () => {
  const grid = makeGrid({ north: 1, south: 0, west: 0, east: 1 }, 100);
  assert.deepEqual(splitGridAmong(grid, []), {});
  const fills = splitGridAmong(grid, ['x']);
  assert.equal(Object.keys(fills).length, grid.cols * grid.rows);
});

test('teamsFromRoster: EL-Rolle wird übersprungen, Team-Rollen bekommen Typ/Label/Farbe, ohne real: sim-Haken', () => {
  const roster = rosterFromScenario(SCENARIOS[0]);
  const teams = teamsFromRoster(roster);
  assert.equal(teams.length, roster.filter((r) => r.ty).length);
  assert.ok(teams.every((t) => t.kind === 'team' && t.color));
  assert.ok(teams.every((t) => t.sim === true)); // alles Standard "real:false" -> alle simuliert
  // unterschiedliche Farben, solange genug MARK_COLORS vorhanden sind
  assert.equal(new Set(teams.map((t) => t.color)).size, teams.length);
});

test('teamsFromRoster: als "echt" markierte Rolle bekommt keinen sim-Haken', () => {
  const roster = rosterFromScenario(SCENARIOS[0]);
  roster.find((r) => r.ty).real = true;
  const teams = teamsFromRoster(roster);
  assert.equal(teams.filter((t) => t.sim).length, teams.length - 1);
});
