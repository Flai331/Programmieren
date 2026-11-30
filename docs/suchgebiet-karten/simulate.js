// v130.56: Testmodus – simulierte Teams (Hund, Trupp/Kette, Fahrzeug/Quad, Drohne), die ihr zugeteiltes
// Gebiet automatisch „absuchen“ (Sägezahn-Spur, Fortschritt, gelegentliche Zwischenmeldung), ohne dass dafür
// ein echtes Gerät oder eine echte Person nötig ist. So lassen sich reale und simulierte Teams mischen
// (z. B. 1 echter Hundeführer + 2 simulierte Hundeführer + 1 simuliertes Fahrzeug/Quad + eine simulierte
// Kette), um den ganzen Ablauf bei der Einsatzleitung (Zuteilen, Status, Zusammenführen der Rückmeldungen)
// zu üben, auch wenn gerade nicht genug Leute für einen vollen Übungs-Einsatz da sind.
// Reine Logik ohne DOM/Timer, damit sie testbar ist – Timer und Zustandsverwaltung laufen in app.js.
import { allGrids } from './store.js';
import { makeGrid, cellBounds } from './grid.js';

// Alle Felder eines Teams über alle Rastergebiete: [{ gridId, key: "c,r", c, r, lat, lon (Feldmitte) }]
export function teamFieldCells(p, teamId) {
  const out = [];
  for (const g of allGrids(p)) {
    const gg = makeGrid(g.area, g.cellM);
    for (const k of Object.keys(g.fills || {})) {
      if (g.fills[k] !== teamId) continue;
      const [c, r] = k.split(',').map(Number);
      const b = cellBounds(gg, c, r);
      out.push({ gridId: g.id, key: k, c, r, lat: (b.north + b.south) / 2, lon: (b.east + b.west) / 2 });
    }
  }
  return out;
}

// Sägezahn-/Bahnen-Reihenfolge (wie beim Rasenmähen): Reihen der Reihe nach, Spalten abwechselnd auf-/absteigend –
// kurze Sprünge zwischen zwei Feldern statt wild durchs Gebiet zu springen.
export function sawtoothOrder(cells) {
  const byRow = new Map();
  for (const c of cells) {
    if (!byRow.has(c.r)) byRow.set(c.r, []);
    byRow.get(c.r).push(c);
  }
  const rows = [...byRow.keys()].sort((a, b) => a - b);
  const out = [];
  rows.forEach((r, i) => {
    const row = [...byRow.get(r)].sort((a, b) => (i % 2 === 0 ? a.c - b.c : b.c - a.c));
    out.push(...row);
  });
  return out;
}

// v130.58: Sägezahn-Bahnen direkt aus einem Umriss (lat/lon-Punkte) – ohne Rasterfelder, für Teams, denen
// (wie bei „Übung erstellen“) ein Umriss statt Rasterfeldern zugeteilt wurde. Eigene, kleine Projektion
// statt forest.js' voller Polygon-Bibliothek, damit dieses Modul leicht und DOM-/Abhängigkeits-frei bleibt.
const M_PER_DEG_LAT = 111320;
function originOf(pts) {
  const lat = pts.reduce((s, p) => s + p[0], 0) / pts.length;
  const lon = pts.reduce((s, p) => s + p[1], 0) / pts.length;
  return { lat, lon, kx: M_PER_DEG_LAT * Math.cos((lat * Math.PI) / 180) || 1 };
}
const toXY = (p, o) => [(p[1] - o.lon) * o.kx, (p[0] - o.lat) * M_PER_DEG_LAT];
const toLL = (q, o) => [o.lat + q[1] / M_PER_DEG_LAT, o.lon + q[0] / o.kx];
// Bahnen quer zur Nord-Süd-Achse, im Abstand spacingM, abwechselnd links-rechts/rechts-links (wie beim
// Rasenmähen) – je Bahn der Schnitt mit dem Umriss (alle Kantenkreuzungen, äußerster Rand je Bahn).
export function outlinePath(pts, spacingM = 40) {
  if (!pts || pts.length < 3) return [];
  const o = originOf(pts);
  const ring = pts.map((p) => toXY(p, o));
  const ys = ring.map((p) => p[1]);
  const minY = Math.min(...ys);
  const maxY = Math.max(...ys);
  const rows = Math.max(1, Math.round((maxY - minY) / spacingM));
  const out = [];
  for (let i = 0; i <= rows; i++) {
    const y = rows ? minY + (i * (maxY - minY)) / rows : (minY + maxY) / 2;
    const xs = [];
    for (let k = 0; k < ring.length; k++) {
      const a = ring[k];
      const b = ring[(k + 1) % ring.length];
      if ((a[1] <= y && b[1] > y) || (b[1] <= y && a[1] > y)) xs.push(a[0] + ((y - a[1]) / (b[1] - a[1])) * (b[0] - a[0]));
    }
    if (xs.length < 2) continue;
    xs.sort((p1, p2) => p1 - p2);
    const lo = xs[0];
    const hi = xs[xs.length - 1];
    const [x1, x2] = i % 2 === 0 ? [lo, hi] : [hi, lo];
    out.push([x1, y], [x2, y]);
  }
  return out.map((q) => toLL(q, o));
}

// Weg + Reihenfolge für ein Team, zum automatischen „Absuchen“ – Hund/Kette/Fahrzeug/Drohne gleich
// behandelt. Hat das Team Rasterfelder (klassischer Testmodus): Feldmitten in Sägezahn-Reihenfolge.
// Sonst (Übung erstellen, v130.57): Sägezahn-Bahnen direkt aus dem zugeteilten Umriss.
export function simPath(p, teamId) {
  const cells = sawtoothOrder(teamFieldCells(p, teamId));
  if (cells.length) return { cells, pts: cells.map((c) => [c.lat, c.lon]) };
  // v130.61 (Klaas' Rückmeldung): beim Testlauf (eigenes, importiertes Auftrags-Projekt des HF) trägt das
  // zugeteilte Umriss-Item kein „to“ mehr – das geht beim Senden/Übernehmen des Auftrags nicht mit (packItem),
  // dort ist es stattdessen „fromEl“ (vom EL gekommen) und kein „prev“ (keine Spur eines früheren Teams).
  const outline = (p.items || []).find((it) => it.kind === 'track' && (it.pts || []).length >= 3
    && (it.to === teamId || (!it.to && it.fromEl && !it.prev)));
  if (!outline) return { cells: [], pts: [] };
  const pts = outlinePath(outline.pts);
  return { cells: pts.map((pt) => ({ lat: pt[0], lon: pt[1] })), pts };
}

// Zustand bei einem Fortschritt (0..1): wie viele Felder sind bis dahin „geschafft“ (mind. 1, sobald f > 0).
export function simStep(path, fraction) {
  const f = Math.max(0, Math.min(1, fraction));
  const n = path.cells.length;
  const done = n ? Math.max(f > 0 ? 1 : 0, Math.ceil(f * n)) : 0;
  return { doneCells: path.cells.slice(0, done), pts: path.pts.slice(0, done), complete: f >= 1, pct: Math.round(f * 100) };
}

// Zufällige Zwischenmeldungs-Notiz, damit beim Simulieren auch mal ein Text durchkommt (zum Testen von
// Status-Verlauf/Benachrichtigungen) – rein kosmetisch, kein echter Fund-Workflow.
export const SIM_NOTES = [
  'Nichts Auffälliges bisher', 'Gelände gut begehbar', 'Dichtes Unterholz, kommt etwas langsamer voran',
  'Hund zeigt kurz an, dann weiter', 'Spur gekreuzt, weiterverfolgt', 'Kurze Pause, dann weiter',
];
export function simNote(rnd = Math.random) {
  return SIM_NOTES[Math.floor(rnd() * SIM_NOTES.length)];
}

// v130.59: 🚶 Testlauf (echter HF, ohne zu laufen) – dieselben Wegpunkte wie beim Testmodus, aber mit
// leichter Zufallsbewegung, damit der aufgezeichnete Weg wie ein echter GPS-Weg aussieht statt einer
// unnatürlich perfekten Geraden/Sägezahn-Linie.
// v130.62 (Klaas' Rückmeldung „nicht so parallel“): ein unabhängiger Zufallswert je Punkt ließ benachbarte
// Sägezahn-Bahnen wie exakt parallele, nur leicht zitternde Kopien aussehen. Jetzt ein „Irrlauf“ (random walk):
// die Abweichung wandert von Punkt zu Punkt weiter, statt bei jedem Punkt neu zu würfeln – dadurch mäandert
// der Weg insgesamt, bleibt aber höchstens jitterM von der ursprünglichen Bahn entfernt (begrenzt/geklemmt).
export function jitterPath(pts, jitterM = 8, rnd = Math.random) {
  if (!pts.length || !jitterM) return pts.slice();
  const dLat0 = jitterM / 111320;
  let oLat = 0;
  let oLon = 0;
  return pts.map(([lat, lon]) => {
    const dLon0 = dLat0 / (Math.cos((lat * Math.PI) / 180) || 1);
    oLat = Math.max(-dLat0, Math.min(dLat0, oLat + (rnd() - 0.5) * dLat0));
    oLon = Math.max(-dLon0, Math.min(dLon0, oLon + (rnd() - 0.5) * dLon0));
    return [lat + oLat, lon + oLon];
  });
}
