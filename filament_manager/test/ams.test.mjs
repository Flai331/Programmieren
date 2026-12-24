import test from 'node:test';
import assert from 'node:assert/strict';
import * as L from '../web/logic.js';

const set = { amsUnits: 1, boxCount: 2, slotsPerBox: 4 };
const box = (slot) => ({ kind: 'box', box: 1, slot });
const ams = (slot) => ({ kind: 'ams', unit: 1, slot });
const roll = (id, location, extra = {}) => ({ id, material: 'PLA', colorHex: '#ff0000', location, ...extra });
const cloud = (id, slot, extra = {}) => ({ id, typ: 'PLA', imDrucker: slot !== null, ams: slot === null ? null : 0, slot, geaendert: 1, ...extra });

test('AMS: ohne Slot-Angabe landet nichts in Slot 1', () => {
  assert.equal(L.bambuToSpool({ id: 1, imDrucker: true, ams: null, slot: null }).ams, null);
  assert.equal(L.bambuToSpool({ id: 1, imDrucker: true, ams: '', slot: '' }).ams, null);
});

test('AMS: nur Änderungen übernehmen, Handarbeit bleibt', () => {
  const spools = [roll('a', box(1), { cloudId: '10' })];
  const p1 = L.planAmsSync([cloud('10', 0)], spools, set, {});
  L.applyAms(spools, set, p1.moves, p1.removals);
  assert.deepEqual(spools[0].location, ams(1));
  spools[0].location = box(1); // von Hand zurückgelegt
  const p2 = L.planAmsSync([cloud('10', 0)], spools, set, p1.snapshot);
  assert.deepEqual([p2.moves, p2.removals], [[], []]);
});

test('AMS: Tausch, Verdrängen und Herausnehmen', () => {
  const spools = [roll('a', ams(1), { cloudId: '10', homeLocation: box(1) }), roll('b', ams(2), { cloudId: '11', homeLocation: box(2) }), roll('c', box(3), { cloudId: '12' })];
  const swap = L.planAmsSync([cloud('10', 1), cloud('11', 0)], spools, set, { '1:1': '10', '1:2': '11' });
  L.applyAms(spools, set, swap.moves, swap.removals);
  assert.deepEqual([spools[0].location, spools[1].location], [ams(2), ams(1)]);
  const next = L.planAmsSync([cloud('10', null), cloud('11', null), cloud('12', 0)], spools, set, swap.snapshot);
  L.applyAms(spools, set, next.moves, next.removals);
  assert.deepEqual([spools[0].location, spools[1].location, spools[2].location], [box(1), box(2), ams(1)]);
});

test('AMS: fehlender Eintrag, Doppelte und Unbekannte', () => {
  const spools = [roll('a', ams(1), { cloudId: '10' }), roll('h', ams(3))];
  const gone = L.planAmsSync([], spools, set, { '1:1': '10' });
  assert.deepEqual([gone.removals, gone.snapshot], [[], { '1:1': '10' }]);
  const dup = L.planAmsSync([cloud('20', 1), cloud('21', 1, { geaendert: 5 })], spools, set, {});
  assert.deepEqual(dup.unknown.map((x) => x.cloudId), ['21']);
  assert.deepEqual(dup.moves, []);
  assert.deepEqual(L.planAmsSync([cloud('20', 1), cloud('21', 1)], spools, set, {}).unknown, []);
});

test('AMS: unbekannte Rolle ersetzt die bekannte', () => {
  const spools = [roll('a', ams(3), { cloudId: '10', homeLocation: box(1) })];
  const p = L.planAmsSync([cloud('10', null), cloud('99', 2)], spools, set, { '1:3': '10' });
  L.applyAms(spools, set, p.moves, p.removals);
  assert.deepEqual(spools[0].location, box(1));
  assert.deepEqual(p.unknown.map((x) => x.cloudId), ['99']);
});

test('AMS: aus Drucken lernen, aber nie gegen neuere Änderungen', () => {
  const prints = [{ date: '2026-02-02', filaments: [{ spoolId: 'b', amsSlot: 0 }] }, { date: '2026-01-01', filaments: [{ spoolId: 'a', amsSlot: 0 }] }];
  const spools = [roll('a', box(1)), roll('b', box(2))];
  const moves = L.learnAms(prints, spools, set);
  assert.deepEqual(moves.map((m) => [m.spoolId, m.loc]), [['b', ams(1)]]);
  L.applyAms(spools, set, moves);
  assert.equal(spools[1].locAt, '2026-02-02');
  spools[1].location = box(2); // zurückgelegt
  L.stampLocations(spools, '2026-03-01');
  assert.deepEqual(L.learnAms(prints, spools, set).filter((m) => m.spoolId === 'b'), []);
});

test('AMS: Slot-Vorschlag nur bei passender Farbe', () => {
  const spools = [roll('x', box(1)), roll('y', ams(2), { colorHex: '#e02020' })];
  assert.equal(L.suggestSpool({ type: 'PLA', colorHex: '#ff0000', amsSlot: 1 }, spools, []).id, 'y');
  spools[1].colorHex = '#a00060';
  assert.equal(L.suggestSpool({ type: 'PLA', colorHex: '#ff0000', amsSlot: 1 }, spools, []).id, 'x');
  assert.equal(L.unsureSpool({ type: 'PLA', colorHex: '#ff0000', amsSlot: null }, [roll('1', box(1)), roll('2', box(2))], []), true);
});

test('AMS: Abweichungen anzeigen und übernehmen', () => {
  const spools = [roll('a', box(1), { cloudId: '10' }), roll('b', ams(2), { cloudId: '11' })];
  const p = L.planAmsSync([cloud('10', 0), cloud('11', null)], spools, set, { '1:1': '10' });
  assert.deepEqual(p.moves, []);
  const d = L.amsDiff(p, spools);
  L.applyAms(spools, set, d.moves, d.removals);
  assert.deepEqual([spools[0].location, spools[1].location.kind], [ams(1), 'box']);
  assert.deepEqual(L.amsDiff(p, spools), { moves: [], removals: [] });
});

test('AMS: externe Spule als Lagerplatz', () => {
  const ext = { kind: 'printer' };
  assert.deepEqual(L.bambuToSpool({ id: 1, imDrucker: true, ams: 255, slot: 0 }).ams, ext);
  assert.deepEqual(L.bambuToSpool({ id: 1, imDrucker: true, ams: null, slot: '254' }).ams, ext);
  assert.equal(L.bambuToSpool({ id: 1, imDrucker: false, ams: 255, slot: 0 }).ams, null);
  const spools = [roll('a', box(1), { cloudId: '10' }), roll('b', ext, { homeLocation: box(2) })];
  const p = L.planAmsSync([cloud('10', 0, { ams: 255 })], spools, { ...set, amsUnits: 0 }, {});
  L.applyAms(spools, set, p.moves, p.removals);
  assert.deepEqual([spools[0].location, spools[1].location], [ext, box(2)]);
  const out = L.planAmsSync([cloud('10', null)], spools, set, p.snapshot);
  L.applyAms(spools, set, out.moves, out.removals);
  assert.deepEqual(spools[0].location, box(1));
  spools[1].location = ext;
  assert.equal(L.suggestSpool({ type: 'PLA', colorHex: '#ff0000', amsSlot: 254 }, spools, []).id, 'b');
});

test('AMS: externe Spule – alte Doppelbelegung, Handarbeit, anderes Format', () => {
  const ext = { kind: 'printer' };
  assert.deepEqual(L.bambuToSpool({ id: 1, imDrucker: true, ams: 0, slot: '254' }).ams, ext);
  const spools = [roll('a', ext, { homeLocation: box(1) }), roll('b', ext, { homeLocation: box(2) }), roll('c', box(3))];
  L.applyAms(spools, set, [{ spoolId: 'c', loc: ext }]);
  assert.deepEqual(spools.map((s) => s.location), [box(1), box(2), ext]);
  spools[2].cloudId = '10';
  const p = L.planAmsSync([cloud('10', null)], spools, set, {});
  assert.deepEqual([p.removals, L.amsDiff(p, spools).removals], [[], []]);
});
