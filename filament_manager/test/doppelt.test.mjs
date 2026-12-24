import test from 'node:test';
import assert from 'node:assert/strict';
import * as L from '../web/logic.js';

const p = (id, fingerprint, extra = {}) => ({ id, fingerprint, date: '2026-03-01T10:00:00Z', filaments: [{ grams: 20 }], ...extra });

test('doppelt: gleicher Cloud-Druck bleibt nur einmal, der mit Auftrag gewinnt', () => {
  const list = [p('b', 'cloud:1'), p('a', 'cloud:1', { orderId: 'o' }), p('c', 'cloud:2'), p('d', 'manual:1'), p('e', 'manual:1')];
  assert.deepEqual(L.duplicateCloudPrints(list).map((x) => x.id), ['b']);
  assert.deepEqual(L.duplicateCloudPrints([p('z', 'cloud:1'), p('y', 'cloud:1')]).map((x) => x.id), ['z']);
});

test('doppelt: von Hand eingetragener Druck wird erkannt, Serien nicht', () => {
  const d = p('x', 'cloud:9');
  assert.equal(L.likelyBooked(d, [p('m', 'manual:1', { date: '2026-03-02T10:00:00Z' })]).id, 'm');
  assert.equal(L.likelyBooked(d, [p('c', 'cloud:8')]), null);
  assert.equal(L.likelyBooked(d, [p('m', 'manual:1', { date: '2026-03-09T10:00:00Z' })]), null);
  assert.equal(L.likelyBooked(d, [p('m', 'manual:1', { filaments: [{ grams: 40 }] })]), null);
});
