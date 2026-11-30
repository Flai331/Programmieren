import test from 'node:test';
import assert from 'node:assert/strict';
import { splitBoundsAmong, teamsFromRoster } from '../web/uebung.js';
import { SCENARIOS, scenarioById, rosterFromScenario } from '../web/scenarios.js';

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

test('splitBoundsAmong: keine Teams -> keine Umrisse', () => {
  const bounds = { north: 50.01, south: 50.0, west: 8.0, east: 8.02 };
  assert.deepEqual(splitBoundsAmong(bounds, []), []);
});

test('splitBoundsAmong: Kartenausschnitt wird unter allen Teams aufgeteilt, jedes bekommt einen Umriss', () => {
  const bounds = { north: 50.01, south: 50.0, west: 8.0, east: 8.03 };
  const teams = [{ id: 'a', label: 'Team A' }, { id: 'b', label: 'Team B' }, { id: 'c', label: 'Team C' }];
  const tracks = splitBoundsAmong(bounds, teams);
  assert.equal(tracks.length, 3);
  assert.deepEqual(tracks.map((t) => t.to).sort(), ['a', 'b', 'c']);
  for (const t of tracks) {
    assert.ok(t.pts.length >= 3, `${t.name}: Umriss braucht mindestens 3 Punkte`);
    for (const [lat, lon] of t.pts) {
      assert.ok(lat >= bounds.south - 1e-3 && lat <= bounds.north + 1e-3);
      assert.ok(lon >= bounds.west - 1e-3 && lon <= bounds.east + 1e-3);
    }
  }
});

test('splitBoundsAmong: zu großer Kartenausschnitt -> keine Umrisse statt Absturz', () => {
  const bounds = { north: 60, south: -60, west: -170, east: 170 }; // weit über 25 km²
  assert.deepEqual(splitBoundsAmong(bounds, [{ id: 'x', label: 'X' }]), []);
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
