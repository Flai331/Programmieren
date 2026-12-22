import test from 'node:test';
import assert from 'node:assert/strict';
import { makeZip } from './helpers.mjs';
import * as M from '../web/mesh.js';
import { analyzeModelFile, sniffName, withSniffedName, expandZip } from '../web/importer.js';
import { SLICE_INFO } from './helpers.mjs';

// Würfel mit Kantenlänge s (12 Dreiecke, nach außen orientiert)
function cubeTris(s = 20, o = [0, 0, 0]) {
  const v = [[0, 0, 0], [s, 0, 0], [s, s, 0], [0, s, 0], [0, 0, s], [s, 0, s], [s, s, s], [0, s, s]].map((p) => p.map((x, i) => x + o[i]));
  const f = [[0, 2, 1], [0, 3, 2], [4, 5, 6], [4, 6, 7], [0, 1, 5], [0, 5, 4], [1, 2, 6], [1, 6, 5], [2, 3, 7], [2, 7, 6], [3, 0, 4], [3, 4, 7]];
  return { v, f };
}

function binarySTL({ v, f }) {
  const buf = Buffer.alloc(84 + f.length * 50);
  buf.write('solid binary-aber-mit-solid-im-Kopf', 0);
  buf.writeUInt32LE(f.length, 80);
  f.forEach((t, i) => {
    const o = 84 + i * 50 + 12;
    t.forEach((vi, k) => v[vi].forEach((c, j) => buf.writeFloatLE(c, o + (k * 3 + j) * 4)));
  });
  return new Uint8Array(buf);
}

function asciiSTL({ v, f }) {
  return 'solid cube\n' + f.map((t) => `facet normal 0 0 0\nouter loop\n${t.map((i) => `vertex ${v[i].join(' ')}`).join('\n')}\nendloop\nendfacet`).join('\n') + '\nendsolid cube\n';
}

const near = (a, b, eps = 1e-6) => assert.ok(Math.abs(a - b) <= eps * Math.max(1, Math.abs(b)), `${a} ≉ ${b}`);

test('STL binär (auch mit "solid" im Kopf) und ASCII', () => {
  for (const st of [M.parseSTL(binarySTL(cubeTris())), M.parseSTL(new TextEncoder().encode(asciiSTL(cubeTris())))]) {
    near(st.volume, 8000);
    near(st.area, 2400);
    assert.deepEqual(st.size.map(Math.round), [20, 20, 20]);
    assert.equal(st.triangles, 12);
  }
});

test('Umgekehrt orientierte Flächen ergeben trotzdem positives Volumen', () => {
  const c = cubeTris();
  c.f = c.f.map((t) => [t[0], t[2], t[1]]);
  near(M.parseSTL(binarySTL(c)).volume, 8000);
});

test('OBJ mit Vierecken und negativen Indizes', () => {
  const obj = `v 0 0 0\nv 10 0 0\nv 10 10 0\nv 0 10 0\nv 0 0 10\nv 10 0 10\nv 10 10 10\nv 0 10 10
f 1 4 3 2\nf 5 6 7 8\nf 1 2 6 5\nf 2 3 7 6\nf 3 4 8 7\nf -4 -8 -5 -1`;
  const st = M.parseOBJ(obj);
  near(st.volume, 1000);
  near(st.area, 600);
});

function modelXml(unit = 'millimeter') {
  const { v, f } = cubeTris(10);
  return `<?xml version="1.0"?><model unit="${unit}" xmlns="http://schemas.microsoft.com/3dmanufacturing/core/2015/02"><resources>
<object id="1" name="Würfel" type="model"><mesh><vertices>${v.map((p) => `<vertex x="${p[0]}" y="${p[1]}" z="${p[2]}"/>`).join('')}</vertices>
<triangles>${f.map((t) => `<triangle v1="${t[0]}" v2="${t[1]}" v3="${t[2]}"/>`).join('')}</triangles></mesh></object></resources><build><item objectid="1"/></build></model>`;
}

test('3MF: Einheit cm, Bambu-Aufbau mit Bauteil-Verweis, Skalierung und zwei Druckteilen', () => {
  near(M.stats3mf(new Map([['3D/3dmodel.model', modelXml('centimeter')]])).volume, 1e6); // 10 cm Würfel

  const sub = modelXml().replace(/<build>[\s\S]*<\/build>/, '<build/>');
  const main = `<?xml version="1.0"?><model unit="millimeter" xmlns:p="http://schemas.microsoft.com/3dmanufacturing/production/2015/06"><resources>
<object id="5" name="Halter" type="model"><components><component p:path="/3D/Objects/object_1.model" objectid="1" transform="2 0 0 0 2 0 0 0 2 0 0 0"/></components></object>
</resources><build><item objectid="5" transform="1 0 0 0 1 0 0 0 1 100 0 0"/><item objectid="5" transform="1 0 0 0 1 0 0 0 1 0 100 0" printable="1"/><item objectid="5" printable="0"/></build></model>`;
  const st = M.stats3mf(new Map([['3D/3dmodel.model', main], ['3D/Objects/object_1.model', sub]]));
  assert.equal(st.parts.length, 2);
  near(st.parts[0].volume, 8000); // 10 mm × 2 = 20 mm Würfel
  assert.equal(st.parts[0].name, 'Halter');
  near(st.volume, 16000);
  assert.deepEqual(st.parts[0].size.map(Math.round), [20, 20, 20]);
  assert.deepEqual(st.size.map(Math.round), [120, 120, 20]);
});

test('Schätzung: Haut + Infill, Grenzen, Bauraum', () => {
  const cube = { volume: 8000, area: 2400 };
  const e = M.estimateGrams(cube, { density: 1.24, infill: 15, walls: 2, extra: 0 });
  // Haut 2400 × 0,84 = 2016 mm³, Inneres 5984 × 15 % = 897,6 → 2913,6 mm³ × 1,24 g/cm³ = 3,61 g
  assert.equal(e.grams, 3.6);
  assert.equal(e.solidGrams, 9.9);
  assert.equal(M.estimateGrams(cube, { density: 1.24, infill: 100, extra: 0 }).grams, 9.9);
  // dünnes Teil: Haut höchstens das ganze Volumen
  assert.equal(M.estimateGrams({ volume: 100, area: 10000 }, { density: 1, extra: 0 }).grams, 0.1);
  assert.equal(M.estimateGrams(cube, { density: 1.24, infill: 15, extra: 10 }).grams, 4);
  assert.equal(M.fitsPrinter([250, 100, 50]), true);
  assert.equal(M.fitsPrinter([100, 300, 50]), false);
  assert.equal(M.fitsPrinter([100, 100, 257]), false);
});

test('analyzeModelFile: STL, ungeslicte und geslicte 3MF', async () => {
  const stl = await analyzeModelFile(new File([binarySTL(cubeTris())], 'Teil.STL'));
  assert.equal(stl.kind, 'mesh');
  near(stl.stats.volume, 8000);

  const raw = await analyzeModelFile(new File([makeZip({ '3D/3dmodel.model': modelXml() })], 'Projekt.3mf'));
  assert.equal(raw.kind, 'mesh');
  near(raw.stats.volume, 1000);

  const sliced = await analyzeModelFile(new File([makeZip({ '3D/3dmodel.model': modelXml(), 'Metadata/slice_info.config': SLICE_INFO })], 'Halter.gcode.3mf'));
  assert.equal(sliced.kind, 'sliced');
  assert.equal(sliced.plates.length, 2);
  assert.equal(sliced.plates[0].filaments[0].grams, 24.96);
  near(sliced.stats.volume, 1000);

  await assert.rejects(analyzeModelFile(new File(['x'], 'bild.png')), /STL/);
});

function box(x0, y0, z0, x1, y1, z1) {
  const v = [[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0], [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]];
  const f = [[0, 2, 1], [0, 3, 2], [4, 5, 6], [4, 6, 7], [0, 1, 5], [0, 5, 4], [1, 2, 6], [1, 6, 5], [2, 3, 7], [2, 7, 6], [3, 0, 4], [3, 4, 7]];
  return { v, f };
}
function joinMeshes(...ms) {
  const v = [], f = [];
  for (const m of ms) { const o = v.length; v.push(...m.v); f.push(...m.f.map((t) => t.map((i) => i + o))); }
  return { v, f };
}

test('Stützen: Würfel auf dem Bett braucht keine, ein „Tisch“ schon – auch bei umgekehrter Orientierung', () => {
  const cube = M.parseSTL(binarySTL(cubeTris(20)));
  assert.equal(cube.overhangArea, 0);
  assert.equal(M.needsSupport(cube), false);
  const e0 = M.estimateGrams(cube, { density: 1.24 });
  assert.equal(e0.supportGrams, 0);
  assert.equal(e0.totalGrams, e0.grams);

  // Bein 10×10×20 mittig, Platte 40×40×5 darüber (z 20–25)
  const table = joinMeshes(box(15, 15, 0, 25, 25, 20), box(0, 0, 20, 40, 40, 25));
  for (const mesh of [table, { v: table.v, f: table.f.map((t) => [t[0], t[2], t[1]]) }]) {
    const st = M.parseSTL(binarySTL(mesh));
    near(st.overhangArea, 1600);
    near(st.supportVolume, 32000);
    assert.equal(M.needsSupport(st), true);
    assert.equal(M.supportLevel(st), 'needed');
    const e = M.estimateGrams(st, { density: 1.24, extra: 5 });
    assert.equal(e.usesSupport, true);
    assert.equal(e.supportGrams, 6.2); // 32 cm³ × 15 % × 1,24 g/cm³ × 1,05
    near(e.totalGrams, e.grams + e.supportGrams, 0.01);
    assert.equal(M.estimateGrams(st, { density: 1.24, supports: 'off' }).supportGrams, 0);
    assert.ok(e.hours > 0);
  }
});

test('Stützen: kleine Überhänge (Brücken) zählen nicht', () => {
  // Bügel: zwei Pfosten, 10×10-Brücke dazwischen → 1 cm² Überhang
  const bridge = joinMeshes(box(0, 0, 0, 5, 10, 10), box(15, 0, 0, 20, 10, 10), box(0, 0, 10, 20, 10, 13));
  const st = M.parseSTL(binarySTL(bridge));
  assert.equal(M.supportLevel(st), 'small');
  assert.equal(M.estimateGrams(st, { density: 1.24 }).supportGrams, 0);
});

test('Dateien ohne Endung (Android-Apps) werden am Inhalt erkannt', async () => {
  const cube = cubeTris(20);
  assert.equal(await sniffName(new File([binarySTL(cube)], 'document:1234')), 'document:1234.stl');
  assert.equal(await sniffName(new File([asciiSTL(cube)], 'Halter')), 'Halter.stl');
  assert.equal(await sniffName(new File([binarySTL(cube)], 'Halter.bin')), 'Halter.stl');
  assert.equal(await sniffName(new File(['# obj\nv 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n'], '12345')), '12345.obj');
  assert.equal(await sniffName(new File([makeZip({ '3D/3dmodel.model': modelXml() })], 'Projekt')), 'Projekt.3mf');
  assert.equal(await sniffName(new File([makeZip({ '3D/3dmodel.model': modelXml(), 'Metadata/slice_info.config': SLICE_INFO })], 'X')), 'X.gcode.3mf');
  // bekannte Endung / Bild / Unbekanntes bleibt
  assert.equal(await sniffName(new File([binarySTL(cube)], 'Teil.stl')), 'Teil.stl');
  assert.equal(await sniffName(new File(['hallo'], 'notiz')), 'notiz');
  assert.equal(await sniffName(new File([new Uint8Array(200)], 'foto', { type: 'image/jpeg' })), 'foto');
  // ohne Endung → danach normal berechenbar
  const f = await withSniffedName(new File([binarySTL(cube)], 'msf:99'));
  const res = await analyzeModelFile(f);
  near(res.stats.volume, 8000);
});

const SETTINGS = `<?xml version="1.0"?><config>
<object id="1"><metadata key="name" value="Fuß"/><part id="1" subtype="normal_part"><metadata key="name" value="Fuß.stl"/></part></object>
<object id="2"><metadata key="name" value="Platte"/></object>
<plate><metadata key="plater_id" value="1"/><model_instance><metadata key="object_id" value="1"/></model_instance></plate>
<plate><metadata key="plater_id" value="2"/><model_instance><metadata key="object_id" value="2"/></model_instance></plate>
</config>`;

test('Bambu-Projekt: Teilenamen, Platten, gleiche Teile zusammengefasst', async () => {
  const ms = M.parseModelSettings(SETTINGS);
  assert.equal(ms.names.get('1'), 'Fuß');
  assert.equal(ms.names.get('2'), 'Platte');
  assert.equal(ms.plates.get('2'), 2);

  // Objekt 1 (10-mm-Würfel) viermal, Objekt 2 (doppelt so groß) einmal
  const cube = (id, s) => {
    const v = [[0,0,0],[s,0,0],[s,s,0],[0,s,0],[0,0,s],[s,0,s],[s,s,s],[0,s,s]].map((p) => `<vertex x="${p[0]}" y="${p[1]}" z="${p[2]}"/>`).join('');
    const t = [[0,2,1],[0,3,2],[4,5,6],[4,6,7],[0,1,5],[0,5,4],[1,2,6],[1,6,5],[2,3,7],[2,7,6],[3,0,4],[3,4,7]].map((x) => `<triangle v1="${x[0]}" v2="${x[1]}" v3="${x[2]}"/>`).join('');
    return `<object id="${id}" type="model"><mesh><vertices>${v}</vertices><triangles>${t}</triangles></mesh></object>`;
  };
  const tr = (x) => `transform="1 0 0 0 1 0 0 0 1 ${x} 0 0"`;
  const xml = `<?xml version="1.0"?><model unit="millimeter"><resources>${cube(1, 10)}${cube(2, 20)}</resources><build>
<item objectid="1" ${tr(0)}/><item objectid="1" ${tr(20)}/><item objectid="1" ${tr(40)}/><item objectid="1" ${tr(60)}/><item objectid="2" ${tr(100)}/></build></model>`;
  const a = await analyzeModelFile(new File([makeZip({ '3D/3dmodel.model': xml, 'Metadata/model_settings.config': SETTINGS })], 'Tisch.3mf'));
  assert.equal(a.kind, 'mesh');
  assert.equal(a.stats.parts.length, 5);
  const g = M.groupParts(a.stats.parts);
  assert.equal(g.length, 2);
  assert.equal(g[0].name, 'Fuß');
  assert.equal(g[0].copies, 4);
  near(g[0].volume, 1000);
  assert.equal(g[1].name, 'Platte');
  assert.equal(g[1].plate, 2);
  near(g[1].volume, 8000);
});

test('ZIP-Download wird in 3D-Dateien ausgepackt', async () => {
  const stl = binarySTL(cubeTris());
  const zip = new File([makeZip({ 'files/Teil A.stl': stl, 'files/Teil B.STL': stl, '__MACOSX/files/._Teil A.stl': 'x', 'images/bild.png': 'x', 'LICENSE.txt': 'cc' })], 'modell.zip');
  const out = await expandZip(zip);
  assert.deepEqual(out.map((f) => f.name), ['Teil A.stl', 'Teil B.STL']);
  near((await analyzeModelFile(out[1])).stats.volume, 8000);
  // keine ZIP / 3MF bleiben unverändert
  const plain = new File([stl], 'x.stl');
  assert.deepEqual(await expandZip(plain), [plain]);
  const tmf = new File([makeZip({ '3D/3dmodel.model': modelXml() })], 'p.3mf');
  assert.deepEqual(await expandZip(tmf), [tmf]);
  const noModel = new File([makeZip({ 'readme.txt': 'hi' })], 'leer.zip');
  assert.deepEqual(await expandZip(noModel), [noModel]);
});

test('3MF ohne Objektnamen: gleiche Kopien („Teil 1/2/3“) werden gruppiert', () => {
  const part = (name, size, volume = 1000) => ({ name, size, volume, area: 600 });
  const g = M.groupParts([
    part('Teil 1', [20, 10, 5]), part('Teil 2', [10, 20, 5]), // um 90° gedreht
    part('Teil 3', [40, 5, 5]), // gleiches Volumen, andere Form
    part('', [20, 10, 5]), part('Teil 5', [20, 10, 5], 1100),
  ]);
  assert.deepEqual(g.map((x) => [x.name, x.copies]), [['Teil 1', 3], ['Teil 2', 1], ['Teil 3', 1]]);
  // echte Namen bleiben getrennt
  assert.equal(M.groupParts([part('Links', [10, 10, 10]), part('Rechts', [10, 10, 10])]).length, 2);

  // aus einer echten 3MF ohne Namen
  const v = [[0, 0, 0], [10, 0, 0], [0, 10, 0], [0, 0, 10]].map(([x, y, z]) => `<vertex x="${x}" y="${y}" z="${z}"/>`).join('');
  const t = [[0, 2, 1], [0, 1, 3], [0, 3, 2], [1, 2, 3]].map(([a, b, c]) => `<triangle v1="${a}" v2="${b}" v3="${c}"/>`).join('');
  const xml = `<model><resources><object id="1"><mesh><vertices>${v}</vertices><triangles>${t}</triangles></mesh></object></resources><build><item objectid="1"/><item objectid="1"/><item objectid="1"/></build></model>`;
  const st = M.stats3mf(new Map([['3D/3dmodel.model', xml]]));
  assert.deepEqual(M.groupParts(st.parts).map((x) => x.copies), [3]);
});

test('Gleiche Teile auf verschiedenen Platten sind eine Gruppe (Platte der ersten)', () => {
  const part = (plate) => ({ name: 'Fuß', plate, size: [10, 10, 10], volume: 1000, area: 600 });
  const g = M.groupParts([part(2), part(1), part(3)]);
  assert.equal(g.length, 1);
  assert.equal(g[0].copies, 3);
  assert.equal(g[0].plate, 2);
});

test('ZIP mit zu vielen Modellen meldet, wie viele fehlen', async () => {
  const stl = binarySTL(cubeTris());
  const zip = new File([makeZip({ 'a.stl': stl, 'b.stl': stl, 'c.stl': stl })], 'viele.zip');
  const out = await expandZip(zip, 2);
  assert.equal(out.length, 2);
  assert.equal(out.skipped, 1);
  assert.equal((await expandZip(zip)).skipped, undefined);
});
