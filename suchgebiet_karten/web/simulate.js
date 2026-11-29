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

// Weg + Reihenfolge der Felder für ein Team, zum automatischen „Absuchen“ – Hund/Kette/Fahrzeug/Drohne
// gleich behandelt (Feldmitte je Feld, in Sägezahn-Reihenfolge angefahren).
export function simPath(p, teamId) {
  const cells = sawtoothOrder(teamFieldCells(p, teamId));
  return { cells, pts: cells.map((c) => [c.lat, c.lon]) };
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
