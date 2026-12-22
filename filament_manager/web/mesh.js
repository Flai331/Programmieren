// 3D-Modelle (STL, OBJ, 3MF) auslesen und daraus den Filamentbedarf schätzen.
// Reine Logik ohne DOM – getestet in test/mesh.test.mjs.
//
// Schätzung wie ein Slicer, nur grob: Außenhaut (Wände, Boden, Deckel) wird voll gedruckt,
// das Innere mit dem Infill-Anteil. Stützen, Brim und Spülen beim Farbwechsel stecken im Zuschlag.

export const PRINTERS = {
  P1S: { name: 'Bambu P1S', x: 256, y: 256, z: 256 },
};

// ---------- Statistik-Sammler ----------

// Überhänge: Flächen, die flacher als SUPPORT_ANGLE (gegen die Waagerechte) nach unten zeigen,
// brauchen Stützen – wie die Voreinstellung „Schwellwinkel 30°“ in Bambu Studio.
export const SUPPORT_ANGLE = 30;
const SUPPORT_COS = Math.cos((SUPPORT_ANGLE * Math.PI) / 180);

function newStats() {
  return {
    volume: 0, area: 0, triangles: 0,
    min: [Infinity, Infinity, Infinity], max: [-Infinity, -Infinity, -Infinity],
    overhang: [], // [projizierte Fläche mm², Schwerpunkt-z, Normale z (normiert, Vorzeichen roh)]
  };
}

// Umlaufsinn vereinheitlichen: positives Volumen = Normalen zeigen nach außen
function normalize(st) {
  if (st.volume < 0) {
    st.volume = -st.volume;
    for (const o of st.overhang) o[2] = -o[2];
  }
  return st;
}

function addTriangle(st, ax, ay, az, bx, by, bz, cx, cy, cz) {
  // Volumen über Tetraeder zum Ursprung (Vorzeichen je nach Umlaufsinn)
  st.volume += (ax * (by * cz - bz * cy) - ay * (bx * cz - bz * cx) + az * (bx * cy - by * cx)) / 6;
  const ux = bx - ax, uy = by - ay, uz = bz - az;
  const vx = cx - ax, vy = cy - ay, vz = cz - az;
  const nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
  const len = Math.sqrt(nx * nx + ny * ny + nz * nz);
  st.area += len / 2;
  st.triangles++;
  if (len > 0 && Math.abs(nz) / len > SUPPORT_COS) st.overhang.push([Math.abs(nz) / 2, (az + bz + cz) / 3, nz / len]);
  for (const [x, y, z] of [[ax, ay, az], [bx, by, bz], [cx, cy, cz]]) {
    if (x < st.min[0]) st.min[0] = x; if (x > st.max[0]) st.max[0] = x;
    if (y < st.min[1]) st.min[1] = y; if (y > st.max[1]) st.max[1] = y;
    if (z < st.min[2]) st.min[2] = z; if (z > st.max[2]) st.max[2] = z;
  }
}

function finish(st, extra = {}) {
  if (!st.triangles) throw new Error('Keine Dreiecke im Modell gefunden');
  normalize(st);
  const size = st.max.map((v, i) => v - st.min[i]);
  // Nach unten zeigende Flächen, die nicht auf dem Druckbett liegen → Stützen; Raum darunter = Stützvolumen
  let overhangArea = 0, supportVolume = 0;
  for (const [a, zc, nz] of st.overhang) {
    const h = zc - st.min[2];
    if (nz < 0 && h > 0.5) { overhangArea += a; supportVolume += a * h; }
  }
  return {
    volume: st.volume, // mm³
    area: st.area, // mm²
    triangles: st.triangles,
    size, // mm (x, y, z)
    overhangArea, // mm² (Ausrichtung wie in der Datei)
    supportVolume, // mm³ Raum unter Überhängen
    ...extra,
  };
}

function mergeStats(a, b) {
  normalize(a);
  normalize(b);
  for (const o of b.overhang) a.overhang.push(o);
  a.volume += b.volume; a.area += b.area; a.triangles += b.triangles;
  for (let i = 0; i < 3; i++) { a.min[i] = Math.min(a.min[i], b.min[i]); a.max[i] = Math.max(a.max[i], b.max[i]); }
}

// ---------- STL ----------

export function parseSTL(buffer) {
  const bytes = buffer instanceof Uint8Array ? buffer : new Uint8Array(buffer);
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const st = newStats();
  // Binär: 80 Byte Kopf, Anzahl, je Dreieck 50 Byte. Manche Binärdateien beginnen trotzdem mit "solid".
  if (bytes.length >= 84) {
    const n = dv.getUint32(80, true);
    if (84 + n * 50 === bytes.length) {
      for (let i = 0; i < n; i++) {
        const o = 84 + i * 50 + 12;
        const f = (k) => dv.getFloat32(o + k * 4, true);
        addTriangle(st, f(0), f(1), f(2), f(3), f(4), f(5), f(6), f(7), f(8));
      }
      return finish(st, { format: 'STL' });
    }
  }
  const text = new TextDecoder().decode(bytes);
  const re = /vertex\s+(\S+)\s+(\S+)\s+(\S+)/g;
  const v = [];
  let m;
  while ((m = re.exec(text))) {
    v.push(+m[1], +m[2], +m[3]);
    if (v.length === 9) { addTriangle(st, ...v); v.length = 0; }
  }
  return finish(st, { format: 'STL' });
}

// ---------- OBJ ----------

export function parseOBJ(text) {
  const verts = [];
  const st = newStats();
  for (const line of String(text).split(/\r?\n/)) {
    const t = line.trim();
    if (t.startsWith('v ')) {
      const p = t.split(/\s+/);
      verts.push([+p[1], +p[2], +p[3]]);
    } else if (t.startsWith('f ')) {
      const idx = t.split(/\s+/).slice(1).map((s) => {
        const i = parseInt(s.split('/')[0], 10);
        return i < 0 ? verts.length + i : i - 1;
      });
      for (let k = 1; k + 1 < idx.length; k++) {
        const a = verts[idx[0]], b = verts[idx[k]], c = verts[idx[k + 1]];
        if (a && b && c) addTriangle(st, ...a, ...b, ...c);
      }
    }
  }
  return finish(st, { format: 'OBJ' });
}

// ---------- 3MF (Modell-Dateien aus dem ZIP) ----------

const UNITS = { micron: 0.001, millimeter: 1, centimeter: 10, inch: 25.4, foot: 304.8, meter: 1000 };

function attrs(tag) {
  const o = {};
  const re = /([\w:]+)\s*=\s*"([^"]*)"/g;
  let m;
  while ((m = re.exec(tag))) o[m[1]] = m[2];
  return o;
}

function parseTransform(s) {
  if (!s) return null;
  const n = s.trim().split(/\s+/).map(Number);
  return n.length === 12 && n.every(Number.isFinite) ? n : null;
}

// 3MF-Matrix (Zeilen, letzte Zeile = Verschiebung): p' = p · M
function mul(a, b) {
  if (!a) return b;
  if (!b) return a;
  const A = (r, c) => (r < 4 ? a[r * 3 + c] : 0);
  const B = (r, c) => b[r * 3 + c];
  const out = [];
  for (let r = 0; r < 4; r++) {
    for (let c = 0; c < 3; c++) {
      let v = r === 3 ? B(3, c) : 0;
      for (let k = 0; k < 3; k++) v += A(r, k) * B(k, c);
      out.push(v);
    }
  }
  return out;
}

/** Liest eine .model-Datei: { unit, objects: Map(id → {name, verts, tris, components}), items } */
export function parseModelXml(xml) {
  const unitM = xml.match(/<model\b[^>]*\bunit\s*=\s*"([^"]+)"/);
  const unit = UNITS[unitM ? unitM[1] : 'millimeter'] || 1;
  const objects = new Map();
  const objRe = /<object\b([^>]*)>([\s\S]*?)<\/object>/g;
  let om;
  while ((om = objRe.exec(xml))) {
    const a = attrs(om[1]);
    const body = om[2];
    const verts = [];
    const vRe = /<vertex\b([^>]*)\/?>/g;
    let vm;
    while ((vm = vRe.exec(body))) {
      const v = attrs(vm[1]);
      verts.push(+v.x * unit, +v.y * unit, +v.z * unit);
    }
    const tris = [];
    const tRe = /<triangle\b([^>]*)\/?>/g;
    let tm;
    while ((tm = tRe.exec(body))) {
      const t = attrs(tm[1]);
      tris.push(+t.v1, +t.v2, +t.v3);
    }
    const components = [];
    const cRe = /<component\b([^>]*)\/?>/g;
    let cm;
    while ((cm = cRe.exec(body))) {
      const c = attrs(cm[1]);
      components.push({ objectid: c.objectid, path: c['p:path'] || c.path || '', transform: parseTransform(c.transform) });
    }
    objects.set(a.id, { name: a.name || '', verts, tris, components, unit });
  }
  const items = [];
  const iRe = /<item\b([^>]*)\/?>/g;
  let im;
  while ((im = iRe.exec(xml))) {
    const a = attrs(im[1]);
    if (a.printable === '0') continue;
    items.push({ objectid: a.objectid, path: a['p:path'] || '', transform: parseTransform(a.transform) });
  }
  return { unit, objects, items };
}

/**
 * Statistik eines 3MF aus allen .model-Dateien. models: Map(path → Text), path z. B. "/3D/3dmodel.model".
 * Liefert Gesamtwerte und pro Druckteil (Build-Item) die Einzelwerte.
 */
export function stats3mf(models) {
  const parsed = new Map();
  for (const [path, xml] of models) parsed.set(normPath(path), parseModelXml(xml));
  const main = parsed.get('/3D/3dmodel.model') || [...parsed.values()][0];
  if (!main) throw new Error('Kein 3D-Modell in der 3MF-Datei');

  function objectStats(path, id, transform, depth = 0) {
    if (depth > 10) throw new Error('3MF verschachtelt zu tief');
    const file = parsed.get(normPath(path)) || main;
    const obj = file.objects.get(String(id));
    if (!obj) return newStats();
    const st = newStats();
    const { verts, tris } = obj;
    const T = transform;
    const tp = (i) => {
      const x = verts[i * 3], y = verts[i * 3 + 1], z = verts[i * 3 + 2];
      if (!T) return [x, y, z];
      return [
        x * T[0] + y * T[3] + z * T[6] + T[9],
        x * T[1] + y * T[4] + z * T[7] + T[10],
        x * T[2] + y * T[5] + z * T[8] + T[11],
      ];
    };
    for (let k = 0; k + 2 < tris.length; k += 3) {
      addTriangle(st, ...tp(tris[k]), ...tp(tris[k + 1]), ...tp(tris[k + 2]));
    }
    for (const c of obj.components) {
      mergeStats(st, objectStats(c.path || path, c.objectid, mul(c.transform, T), depth + 1));
    }
    return st;
  }

  const total = newStats();
  const parts = [];
  const items = main.items.length ? main.items : [...main.objects.keys()].map((id) => ({ objectid: id, path: '', transform: null }));
  for (const it of items) {
    const st = objectStats(it.path || '/3D/3dmodel.model', it.objectid, it.transform);
    if (!st.triangles) continue;
    const name = (main.objects.get(String(it.objectid)) || {}).name || `Teil ${parts.length + 1}`;
    parts.push({ name, objectid: String(it.objectid), ...finish({ ...st, min: [...st.min], max: [...st.max], overhang: st.overhang.map((o) => [...o]) }) });
    mergeStats(total, st);
  }
  return finish(total, { format: '3MF', parts });
}

/**
 * Bambu-Studio-Projekt (MakerWorld-3MF): Metadata/model_settings.config enthält die echten Teilenamen
 * und welche Teile auf welcher Druckplatte liegen. Rückgabe: { names: Map(objectid → Name), plates: Map(objectid → Platte) }
 */
export function parseModelSettings(xml) {
  const names = new Map();
  const plates = new Map();
  const objRe = /<object\b([^>]*)>([\s\S]*?)<\/object>/g;
  let m;
  while ((m = objRe.exec(xml))) {
    const id = attrs(m[1]).id;
    // nur die Metadaten des Objekts selbst, nicht die seiner Unterteile (<part>)
    const own = m[2].replace(/<part\b[\s\S]*?<\/part>/g, '');
    const nm = own.match(/<metadata\b[^>]*key="name"[^>]*value="([^"]*)"/);
    if (id && nm && nm[1]) names.set(String(id), nm[1]);
  }
  const plateRe = /<plate>([\s\S]*?)<\/plate>/g;
  while ((m = plateRe.exec(xml))) {
    const pid = (m[1].match(/key="plater_id"\s+value="(\d+)"/) || [])[1];
    const instRe = /<model_instance>([\s\S]*?)<\/model_instance>/g;
    let im;
    while ((im = instRe.exec(m[1]))) {
      const oid = (im[1].match(/key="object_id"\s+value="([^"]+)"/) || [])[1];
      if (oid && pid && !plates.has(oid)) plates.set(oid, Number(pid));
    }
  }
  return { names, plates };
}

// Vorgabename aus stats3mf („Teil 3“) zählt wie kein Name
const UNNAMED_RE = /^(Teil( \d+)?)?$/;

// Abmessungen gleich (±1 %, mind. 0,1 mm); x/y dürfen vertauscht sein (auf der Platte um 90° gedreht)
function sameSize(a, b) {
  if (!a || !b) return true;
  const sorted = ([x, y, z]) => [Math.min(x, y), Math.max(x, y), z];
  const sb = sorted(b);
  return sorted(a).every((v, i) => Math.abs(v - sb[i]) <= Math.max(0.1, Math.max(v, sb[i]) * 0.01));
}

/**
 * Teile gruppieren: gleiche Teile (Name + Volumen ±1 %) werden zu einem Eintrag mit Anzahl zusammengefasst,
 * auch über mehrere Druckplatten hinweg (es zählt die Platte des ersten). Namenlose Teile: Volumen + Abmessungen.
 * Rückgabe: [{ name, copies, plate, volume, area, size, overhangArea, supportVolume }]
 */
export function groupParts(parts) {
  const groups = [];
  for (const p of parts) {
    const base = String(p.name || '').replace(/\.(stl|obj|3mf|step|stp)$/i, '');
    const unnamed = UNNAMED_RE.test(base);
    const g = groups.find((x) => (unnamed ? x.unnamed && sameSize(x.size, p.size) : !x.unnamed && x.name === base)
      && Math.abs(x.volume - p.volume) <= Math.max(x.volume, p.volume) * 0.01);
    if (g) { g.copies++; continue; }
    groups.push({
      name: base, unnamed, copies: 1, plate: p.plate || 0,
      volume: p.volume, area: p.area, size: p.size, overhangArea: p.overhangArea || 0, supportVolume: p.supportVolume || 0,
    });
  }
  // namenlose Gruppen fortlaufend nummerieren
  return groups.map(({ unnamed, ...g }, i) => (unnamed ? { ...g, name: `Teil ${i + 1}` } : g));
}

function normPath(p) {
  const s = String(p || '').replace(/\\/g, '/');
  return s.startsWith('/') ? s : '/' + s;
}

// ---------- Filament-Schätzung ----------

export const DEFAULT_SLICE = {
  infill: 15, walls: 2, lineWidth: 0.42, topBottom: 0.8,
  extra: 5, // % Zuschlag (Brim, Spülen, Ausschuss)
  supports: 'auto', // 'auto' = nur wenn nötig, 'on', 'off'
  supportDensity: 15, // % des Raums unter Überhängen, der als Stütze gedruckt wird
  gramsPerHour: 18, // grobe Druckgeschwindigkeit P1S (0,4-mm-Düse, Standardprofil)
};

/**
 * Überhänge (Ausrichtung wie in der Datei):
 * 'none' – keine nennenswerten, 'small' – bis 5 cm² (meist Brücken, z. B. Benchy-Kabinendach; ohne Stützen druckbar),
 * 'needed' – größere Flächen in der Luft → Stützen.
 */
export function supportLevel(stats) {
  const a = stats.overhangArea || 0, v = stats.supportVolume || 0;
  if (a > 500 && v > 2000) return 'needed';
  if (a > 100) return 'small';
  return 'none';
}

export function needsSupport(stats) {
  return supportLevel(stats) === 'needed';
}

/**
 * Gramm aus Volumen und Oberfläche.
 * Haut = Oberfläche × Wandstärke (mind. Boden/Deckel-Dicke), höchstens das ganze Volumen;
 * Inneres = Rest × Infill. Zuschlag in % für Stützen/Brim/Ausschuss.
 */
export function estimateGrams(stats, opts = {}) {
  const o = { ...DEFAULT_SLICE, ...opts };
  const density = Number(o.density) || 1.24; // g/cm³
  const shellT = Math.max(o.walls * o.lineWidth, o.topBottom);
  const shell = Math.min(stats.volume, stats.area * shellT);
  const inner = Math.max(0, stats.volume - shell);
  const printed = shell + inner * Math.min(100, Math.max(0, o.infill)) / 100; // mm³
  const factor = 1 + (Number(o.extra) || 0) / 100;
  const grams = (printed / 1000) * density * factor;
  const needed = needsSupport(stats);
  const useSupport = o.supports === 'on' || (o.supports !== 'off' && needed);
  const supportGrams = useSupport ? ((stats.supportVolume || 0) * (Number(o.supportDensity) || 0) / 100 / 1000) * density * factor : 0;
  const total = grams + supportGrams;
  return {
    grams: Math.round(grams * 10) / 10, // Modell
    supportGrams: Math.round(supportGrams * 10) / 10,
    totalGrams: Math.round(total * 10) / 10,
    needsSupport: needed,
    supportLevel: supportLevel(stats),
    usesSupport: useSupport,
    hours: Math.round((total / (Number(o.gramsPerHour) || 18)) * 100) / 100,
    solidGrams: Math.round((stats.volume / 1000) * density * 10) / 10,
    shellShare: stats.volume ? Math.round((shell / stats.volume) * 100) : 0,
  };
}

/** Passt das Teil in den Bauraum (auch gedreht um die Hochachse)? */
export function fitsPrinter(size, printer = PRINTERS.P1S) {
  const [x, y, z] = size;
  if (z > printer.z) return false;
  return (x <= printer.x && y <= printer.y) || (y <= printer.x && x <= printer.y);
}
