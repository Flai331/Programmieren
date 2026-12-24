import test from 'node:test';
import assert from 'node:assert/strict';
import * as L from '../web/logic.js';

const box = (b, slot) => ({ kind: 'box', box: b, slot });
const sp = (id, material, colorHex, g, location = null, o = {}) => ({ id, material, colorHex, g, location, ...o });
const sort = (spools, boxCount = 3, slotsPerBox = 2) => L.planBoxSort(spools, { boxCount, slotsPerBox }, (s) => s.g);
const unique = (spools) => {
  const used = spools.filter((s) => !s.archived).flatMap((s) => [s.location, s.homeLocation]).filter((l) => l && l.kind === 'box').map((l) => `${l.box}:${l.slot}`);
  assert.equal(used.length, new Set(used).size, used.join(' '));
};

test('nach Material und Farbe, leerste zuerst, zweiter Lauf ohne Umräumen', () => {
  const s = [sp('a', 'PETG', '#000000', 500, box(1, 1)), sp('b', 'PLA', '#000000', 900, box(1, 1)), sp('c', 'PLA Matte', '#FFFFFF', 800, box(9, 9)),
    sp('d', 'PLA', '#000000', 100), sp('e', '', '', 100, box(2, 1))];
  L.applyBoxSort(sort(s, 4));
  unique(s);
  const at = Object.fromEntries(s.map((x) => [x.id, x.location.box]));
  assert.equal(at.c, at.d); // Weiß vor Schwarz in derselben PLA-Box
  assert.ok(s[2].location.slot === 1 && s[3].location.slot === 2);
  assert.notEqual(at.b, at.d);
  assert.notEqual(at.a, at.d); // Material bekommt eigene Box
  assert.ok(![at.b, at.c, at.d].includes(at.e));
  assert.equal(sort(s, 4).moves.length, 0);
});

test('AMS, fehlende Rollen, anderer Ort und Platzmangel', () => {
  const s = [sp('ams', 'PLA', '#FFFFFF', 900, { kind: 'ams', unit: 1, slot: 1 }, { homeLocation: box(1, 1) }),
    sp('x', 'PLA', '#000000', 500, box(1, 1)), sp('y', 'PLA', '#E01A1A', 40), sp('weg', 'PLA', '#000000', 500, { kind: 'none' }, { inventoryMissing: true }),
    sp('o', 'PLA', '#000000', 500, { kind: 'other', text: 'Regal' }), sp('arch', 'PLA', '#000000', 0, { kind: 'empty' }, { archived: true })];
  const plan = sort(s, 1, 2);
  assert.deepEqual(plan.overflow.map((x) => x.id), []);
  L.applyBoxSort(plan);
  unique(s);
  assert.equal(s[0].location.kind, 'ams');
  assert.equal(s[0].homeLocation, null); // Reservierung entfällt zuerst
  assert.equal(s[1].location.kind, 'box');
  assert.equal(s[2].location.kind, 'box');
  assert.equal(s[3].location.kind, 'none');
  assert.equal(s[4].location.kind, 'other');
  const voll = sort(s, 1, 1);
  assert.deepEqual(voll.overflow.map((x) => x.id), ['x']); // die vollste Rolle zuerst raus, angebrochene bleiben trocken
  L.applyBoxSort(voll);
  unique(s);
  L.applyBoxSort(sort(s, 3, 2));
  unique(s);
  assert.equal(s[0].homeLocation.kind, 'box');
  // wieder eingeräumte Rolle gilt nicht mehr als fehlend
  s[3].location = box(3, 2);
  const again = sort(s, 3, 2);
  assert.equal(again.missing.length, 0);
  L.applyBoxSort(again);
  assert.equal(s[3].location.kind, 'box');
  assert.equal(s[3].inventoryMissing, false);
  assert.equal(sort(s, 3, 2).moves.length, 0);
});

test('laufende Inventur: fehlende Rolle mit altem Platz wird nicht eingeplant', () => {
  const s = [sp('da', 'PLA', '#000000', 500, box(1, 1)), sp('weg', 'PLA', '#FFFFFF', 500, box(1, 2), { inventoryMissing: true, inventoryAt: '2026-12-02' })];
  const plan = L.planBoxSort(s, { boxCount: 2, slotsPerBox: 2, inventory: { startedAt: '2026-12-01' } }, (x) => x.g);
  assert.deepEqual(plan.missing.map((x) => x.id), ['weg']);
  L.applyBoxSort(plan);
  assert.equal(s[1].location.kind, 'none');
  assert.equal(s[1].inventoryMissing, true);
});
