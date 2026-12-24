import test from 'node:test';
import assert from 'node:assert/strict';
import * as L from '../web/logic.js';

const p = (id, fingerprint, extra = {}) => ({ id, fingerprint, date: '2026-03-01T10:00:00Z', filaments: [{ grams: 20 }], ...extra });

test('doppelt: kleinste id bleibt und übernimmt Auftrag und Rolle', () => {
  const list = [p('b', 'cloud:1', { orderId: 'o', pieces: 2, filaments: [{ grams: 20, spoolId: 's' }] }), p('a', 'cloud:1'), p('c', 'cloud:2'), p('d', 'cloud:c:x:1'), p('e', 'cloud:c:x:1')];
  assert.deepEqual(L.mergeDuplicatePrints(list).map((x) => x.id), ['b']);
  assert.deepEqual([list[1].orderId, list[1].pieces, list[1].filaments[0].spoolId], ['o', 2, 's']);
});

test('doppelt: von Hand eingetragener Druck wird erkannt, Serien nicht', () => {
  const d = p('x', 'cloud:9', { filaments: [{ grams: 3, type: 'PLA' }] });
  const m = (id, grams, extra = {}) => p(id, 'manual:' + id, { filaments: [{ grams, type: 'PLA' }], ...extra });
  assert.equal(L.likelyBooked(d, [m('far', 3.5), m('near', 3)]).id, 'near');
  assert.equal(L.likelyBooked(d, [m('a', 2)]), null);
  assert.equal(L.likelyBooked(d, [m('a', 3, { filaments: [{ grams: 3, type: 'PETG' }] })]), null);
  assert.equal(L.likelyBooked(d, [m('a', 3, { cloudRef: 'cloud:8' })]), null);
  assert.equal(L.likelyBooked(d, [m('a', 3, { date: '2026-03-09T10:00:00Z' })]), null);
  assert.equal(L.likelyBooked(d, [p('c', 'cloud:8', { filaments: [{ grams: 3 }] })]), null);
});
