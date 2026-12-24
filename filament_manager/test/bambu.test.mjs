import test from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from './gas-mock.mjs';
import * as L from '../web/logic.js';

const HOUR = 3600 * 1000;
const task = (id, o = {}) => ({
  id, designTitle: 'Teil ' + id, status: 2, weight: 12.5, costTime: 1800,
  startTime: new Date(Date.now() - 2 * HOUR).toISOString(), endTime: new Date(Date.now() - HOUR).toISOString(),
  amsDetailMapping: [{ ams: 1, sourceColor: 'FFFFFFFF', filamentType: 'PLA', weight: 12.5, extra: 'x' }],
  cover: 'https://cover/' + id + '.png', ...o,
});

test('setup legt Zeitauslöser genau einmal an', () => {
  const srv = createServer();
  assert.deepEqual(srv.triggers, ['bambuAbrufen']);
  srv.ctx.setup();
  assert.deepEqual(srv.triggers, ['bambuAbrufen']);
});

test('Anmeldung mit E-Mail-Code, Abruf in den Eingang, Bestätigen', () => {
  const srv = createServer();
  const post = (b) => srv.post({ ...b, key: srv.key });
  assert.equal(post({ a: 'bambuLogin', email: 'a@b.de', password: 'falsch' }).ok, false);
  const r1 = post({ a: 'bambuLogin', email: 'a@b.de', password: 'pw', ab: Date.now() - 10 * 24 * HOUR });
  assert.deepEqual([r1.ok, r1.code], [true, true]);
  assert.equal(srv.bambu.codeSent, 1);
  assert.equal(post({ a: 'bambuCode', code: '000000' }).ok, false);
  assert.equal(post({ a: 'bambuCode', code: '123456' }).angemeldet, true);
  assert.equal(srv.props.get('bambuToken'), 'tok1');
  assert.equal(srv.props.has('bambuEmail'), false);
  for (const v of srv.props.values()) assert.ok(!String(v).includes('pw'), 'Passwort gespeichert!');

  srv.bambu.tasks = [
    task(1),
    task(2, { status: 3 }),
    task(3, { status: 1, endTime: null, startTime: new Date().toISOString() }), // läuft
    task(4, { status: 7, startTime: new Date(Date.now() - 30 * HOUR).toISOString() }), // unklar, alt → übernehmen
    task(5, { endTime: new Date(Date.now() - 20 * 24 * HOUR).toISOString(), startTime: new Date(Date.now() - 20 * 24 * HOUR).toISOString() }), // vor "ab"
  ];
  srv.ctx.bambuAbrufen();
  let inbox = post({ a: 'inbox' });
  assert.deepEqual(inbox.items.map((t) => t.id), [1, 2, 4]);
  assert.equal(inbox.items[0].amsDetailMapping[0].extra, undefined);
  assert.equal(inbox.bambu.angemeldet, true);
  assert.ok(inbox.bambu.zuletzt > 0);
  // Vorschaubild liegt in Drive und ist über "get" abrufbar
  const g = post({ a: 'get', id: 'cthumb_1' });
  assert.equal(Buffer.from(g.b64, 'base64').toString(), 'JPEGDATA');

  // App wertet aus
  const drafts = L.parseCloudTasks({ hits: inbox.items });
  assert.equal(drafts.length, 3);
  assert.equal(drafts[0].thumbId, 'cthumb_1');
  assert.equal(drafts[1].status, 'failed');
  assert.equal(drafts[2].statusUnsure, true);

  // erneuter Abruf: keine Doppelten; Druck 3 ist jetzt fertig
  srv.bambu.tasks[2] = task(3);
  post({ a: 'bambuNow' });
  inbox = post({ a: 'inbox' });
  assert.deepEqual(inbox.items.map((t) => t.id), [1, 2, 4, 3]);

  post({ a: 'inboxDone', ids: ['1', '2', '4'] });
  inbox = post({ a: 'inbox' });
  assert.deepEqual(inbox.items.map((t) => t.id), [3]);
  assert.equal(srv.sheets.get('Eingang').data.length, 5);
});

test('Abgelaufenes Token wird mit Refresh-Token erneuert, sonst klare Meldung', () => {
  const srv = createServer();
  const post = (b) => srv.post({ ...b, key: srv.key });
  post({ a: 'bambuLogin', email: 'a@b.de', password: 'pw' });
  post({ a: 'bambuCode', code: '123456' });
  srv.bambu.validTokens.delete('tok1');
  srv.bambu.tasks = [task(9)];
  assert.equal(post({ a: 'bambuNow' }).ok, true);
  assert.equal(srv.props.get('bambuToken'), 'tok2');

  srv.bambu.validTokens.clear();
  const r = post({ a: 'bambuNow' });
  assert.equal(r.fehler, 'anmeldung');
  assert.match(post({ a: 'inbox' }).bambu.fehler, /neu anmelden/);

  post({ a: 'bambuLogout' });
  assert.equal(post({ a: 'inbox' }).bambu.angemeldet, false);
  srv.ctx.bambuAbrufen(); // ohne Anmeldung: nichts tun, kein Fehler
});

test('Laptop-Rückfall: inboxAdd legt Drucke in den Eingang', () => {
  const srv = createServer();
  const post = (b) => srv.post({ ...b, key: srv.key });
  assert.equal(post({ a: 'inboxAdd', tasks: [task(20), task(21)] }).neu, 2);
  assert.equal(post({ a: 'inboxAdd', tasks: [task(20)] }).neu, 0);
  assert.equal(post({ a: 'inbox' }).items.length, 2);
});

test('Filament-Bibliothek: alle Seiten lesen und mit eigenen Rollen abgleichen', () => {
  const srv = createServer();
  const post = (b) => srv.post({ ...b, key: srv.key });
  assert.equal(post({ a: 'bambuSpools' }).fehler, 'nicht angemeldet');
  post({ a: 'bambuLogin', email: 'a@b.de', password: 'direkt' });
  const hit = (id, o = {}) => ({ id, createType: 'manual', filamentVendor: 'Bambu Lab', filamentType: 'PLA', filamentName: 'PLA Basic', filamentId: 'GFA00', RFID: '0000000000000000', color: '#FFFFFFFF', colorType: 2, colors: null, netWeight: 1000, totalNetWeight: 1000, note: '', status: 0, ...o });
  srv.bambu.spools = Array.from({ length: 45 }, (_, i) => hit(1000 + i));
  srv.bambu.spools[0] = hit(1000, { filamentType: 'PETG', filamentName: 'PETG HF', color: '#000000FF', netWeight: 640, RFID: 'A1B2C3D4E5F60708', createType: 'ams', inPrinter: true, amsId: 0, slotId: 2 });
  const r = post({ a: 'bambuSpools' });
  assert.equal(r.ok, true);
  assert.equal(r.rollen.length, 45); // 3 Seiten à 20
  assert.equal(srv.bambu.calls.filter((u) => u.includes('filament/v2')).length, 3);
  const c = r.rollen[0];
  assert.deepEqual([c.id, c.typ, c.name, c.rest, c.gesamt, c.rfid, c.imDrucker], ['1000', 'PETG', 'PETG HF', 640, 1000, 'A1B2C3D4E5F60708', true]);

  const b = L.bambuToSpool(c);
  assert.deepEqual([b.brand, b.material, b.colorHex, b.colorName, b.netWeight, b.remaining, b.rfid, b.bambuId], ['Bambu Lab', 'PETG HF', '#000000', 'Schwarz', 1000, 640, 'A1B2C3D4E5F60708', 'GFA00']);
  assert.deepEqual(b.ams, { kind: 'ams', unit: 1, slot: 3 });
  assert.equal(L.bambuToSpool(r.rollen[1]).rfid, ''); // Nullen = kein Chip
  assert.equal(L.bambuToSpool({ id: 9, typ: 'PLA', name: 'Matte Ivory', farbe: '#EEEEEE' }).material, 'PLA'); // Name ohne Material → Typ

  // Abgleich: per Cloud-ID, per RFID, per Material+Farbe, sonst neu
  const spools = [
    { id: 'a', brand: 'Bambu Lab', material: 'PETG HF', colorHex: '#050505', netWeight: 1000, rfid: 'a1b2c3d4e5f60708', weighings: [] },
    { id: 'b', brand: 'Bambu Lab', material: 'PLA Basic', colorHex: '#FAFAFA', netWeight: 1000, weighings: [] },
    { id: 'c', brand: 'Sunlu', material: 'PLA', colorHex: '#FFFFFF', netWeight: 1000, weighings: [] }, // andere Marke
    { id: 'd', brand: 'Bambu Lab', material: 'PLA Basic', colorHex: '#FFFFFF', netWeight: 1000, cloudId: '1003', weighings: [] },
  ];
  const prints = [{ id: 'p1', date: '2026-12-01', filaments: [{ spoolId: 'a', grams: 300 }] }];
  const rows = L.matchBambuSpools(r.rollen.slice(0, 5), spools, prints);
  assert.deepEqual(rows.map((x) => [x.c.id, x.how, x.local && x.local.id]), [
    ['1000', 'rfid', 'a'], ['1001', 'guess', 'b'], ['1002', '', null], ['1003', 'id', 'd'], ['1004', '', null],
  ]);
  assert.equal(rows[0].localRemaining, 700);
  assert.equal(rows[0].diff, -60);
});

test('Filament-Bibliothek: Bambu ignoriert offset/limit → keine Doppelten', () => {
  const srv = createServer();
  const post = (b) => srv.post({ ...b, key: srv.key });
  post({ a: 'bambuLogin', email: 'a@b.de', password: 'direkt' });
  const liste = Array.from({ length: 31 }, (_, i) => ({ id: 500 + i, filamentType: 'PLA', filamentName: 'PLA Basic', color: '#FFFFFFFF', netWeight: 1000, totalNetWeight: 1000 }));
  const orig = srv.bambu.response;
  srv.bambu.response = (m, url, opt) => (url.includes('filament/v2') ? (srv.bambu.calls.push(url), { code: 200, json: { hits: liste } }) : orig(m, url, opt));
  const r = post({ a: 'bambuSpools' });
  assert.equal(r.ok, true);
  assert.equal(r.rollen.length, 31);
  assert.equal(new Set(r.rollen.map((x) => x.id)).size, 31);
  assert.ok(srv.bambu.calls.filter((u) => u.includes('filament/v2')).length <= 2);
});

test('In die Bambu-Cloud schreiben: nur Unterschiede, Name bleibt, zweiter Lauf leer, nie löschen', () => {
  const srv = createServer();
  const post = (b) => srv.post({ ...b, key: srv.key });
  post({ a: 'bambuLogin', email: 'a@b.de', password: 'direkt' });
  const hit = (id, o = {}) => ({ id, createType: 'manual', filamentVendor: 'Bambu Lab', filamentType: 'PLA', filamentName: 'Matte Ivory', filamentId: 'GFA01', color: '#EEEEEEFF', netWeight: 1000, totalNetWeight: 1000, status: 0, ...o });
  srv.bambu.spools = [hit(1), hit(2, { filamentName: 'PETG HF', filamentType: 'PETG', color: '#000000FF' })];
  const spool = (id, o) => ({ id, brand: 'Bambu Lab', netWeight: 1000, weighings: [], ...o });
  const spools = [
    spool('a', { material: 'PLA', colorHex: '#EEEEEE', cloudId: '1', weighings: [{ date: '2026-12-01', remaining: 640 }] }),
    spool('passt', { material: 'PETG HF', colorHex: '#000000' }),
    spool('neu', { material: 'PLA Basic', colorHex: '#E01A1A' }),
    spool('weg', { material: 'PLA', colorHex: '#00AE42', cloudId: '999' }),
  ];
  const list = () => post({ a: 'bambuSpools' });
  assert.equal(list().vollstaendig, true);
  const plan = L.planBambuPush(list().rollen, spools, []);
  assert.deepEqual(plan.updates.map((u) => [u.spool.id, u.changes.map((c) => c.key), u.changes[0].pre]), [['a', ['weight'], true]]);
  assert.deepEqual(plan.creates.map((c) => c.spool.id), ['neu']);
  assert.deepEqual(plan.hints.map((h) => h.spool.id).sort(), ['passt', 'weg']);

  const u = plan.updates[0];
  const body = Object.assign({}, u.keep, ...u.changes.map((c) => c.body));
  assert.equal(post({ a: 'bambuWrite', art: 'aendern', id: u.id, daten: { ...body, createType: 'x', RFID: 'y' } }).ok, true);
  assert.equal(srv.bambu.spools[0].filamentName, 'Matte Ivory');
  assert.equal(srv.bambu.spools[0].netWeight, 640);
  const made = post({ a: 'bambuWrite', art: 'neu', daten: plan.creates[0].body });
  assert.equal(made.ok, true);
  spools[2].cloudId = made.id;
  assert.deepEqual(L.checkBambuPush(list().rollen, [{ id: u.id, body, title: 'a' }, { id: made.id, body: plan.creates[0].body, title: 'neu' }]), []);
  const again = L.planBambuPush(list().rollen, spools, []);
  assert.deepEqual([again.updates.length, again.creates.length], [0, 0]);

  // Antwort ohne Nummer: an der neuen Liste erkennen
  const before = new Set(list().rollen.map((c) => c.id));
  srv.bambu.noIdOnCreate = true;
  assert.equal(post({ a: 'bambuWrite', art: 'neu', daten: plan.creates[0].body }).id, '');
  assert.ok(L.findNewCloudSpool(before, list().rollen, plan.creates[0].body));

  srv.bambu.writeStatus = 403;
  const no = post({ a: 'bambuWrite', art: 'aendern', id: '1', daten: body });
  assert.deepEqual([no.ok, no.fehler, no.meldung], [false, 'bambu_403', 'forbidden']);
  assert.equal(post({ a: 'bambuWrite', art: 'loeschen', id: '1' }).ok, false);
  assert.equal(post({ a: 'bambuWrite', art: 'aendern', id: '1;x', daten: body }).fehler, 'id');
  assert.ok(srv.bambu.writes.every((w) => w.method === 'post' || w.method === 'put'));
});

test('Sehr große Rollen-Nummern werden nicht gerundet', () => {
  const srv = createServer();
  const post = (b) => srv.post({ ...b, key: srv.key });
  post({ a: 'bambuLogin', email: 'a@b.de', password: 'direkt' });
  const orig = srv.ctx.UrlFetchApp.fetch;
  let gesendet = '';
  srv.ctx.UrlFetchApp.fetch = (url, opt) => {
    if (!url.includes('filament/v2')) return orig(url, opt);
    if (opt.method === 'put') gesendet = opt.payload;
    return { getResponseCode: () => 200, getContentText: () => (opt.method === 'put' ? '{}' : '{"hits":[{"id":1234567890123456789,"filamentName":"PLA"}]}') };
  };
  const id = post({ a: 'bambuSpools' }).rollen[0].id;
  assert.equal(id, '1234567890123456789');
  post({ a: 'bambuWrite', art: 'aendern', id, daten: { filamentName: 'PLA' } });
  assert.match(gesendet, /^\{"id":1234567890123456789,/);
});

test('Liste gilt nur als vollständig, wenn das sicher ist; gerundete alte Nummern bleiben verknüpft', () => {
  const srv = createServer();
  const post = (b) => srv.post({ ...b, key: srv.key });
  post({ a: 'bambuLogin', email: 'a@b.de', password: 'direkt' });
  const orig = srv.ctx.UrlFetchApp.fetch;
  const reply = (fn) => { srv.ctx.UrlFetchApp.fetch = (url, opt) => (url.includes('filament/v2') ? { getResponseCode: () => 200, getContentText: () => JSON.stringify(fn(url)) } : orig(url, opt)); };
  const rows = Array.from({ length: 20 }, (_, i) => ({ id: i + 1, filamentName: 'PLA' }));
  reply((url) => ({ total: 50, hits: url.includes('offset=0') ? rows : [] }));
  assert.equal(post({ a: 'bambuSpools' }).vollstaendig, false);
  reply(() => ({ etwas: 'anderes' }));
  assert.equal(post({ a: 'bambuSpools' }).vollstaendig, false);

  const cloud = [{ id: '1234567890123456789', name: 'PLA', typ: 'PLA', farbe: '#FFFFFFFF', rest: 500, gesamt: 1000 }];
  const spools = [{ id: 'a', material: 'PLA', colorHex: '#FFFFFF', netWeight: 500, cloudId: String(Number(cloud[0].id)), weighings: [] }];
  const plan = L.planBambuPush(cloud, spools, []);
  assert.deepEqual([plan.creates.length, plan.hints.length], [0, 0]);
  assert.equal(spools[0].cloudId, cloud[0].id);
});
