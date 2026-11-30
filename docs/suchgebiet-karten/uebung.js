// v130.57: Übung erstellen – aus einem Szenario (scenarios.js) ein Einsatz-Projekt mit Teams nach der
// vorgeschlagenen Rollen-Besetzung aufbauen, und das aktuelle Kartengebiet automatisch unter allen
// Team-Rollen aufteilen (für den Fall, dass keine echte Einsatzleitung live zuteilt – „EL simuliert“).
// Reine Logik ohne DOM, damit sie testbar ist.
import { uid, MARK_COLORS } from './store.js';
import { cleanUnit } from './units.js';

// Raster in möglichst gleich große, zusammenhängende Streifen aufteilen (Spalten- oder Zeilen-Bänder,
// je nachdem welche Richtung mehr Felder hat) – eine Rolle pro Streifen, Reihenfolge wie in teamIds.
export function splitGridAmong(grid, teamIds) {
  const n = teamIds.length;
  const fills = {};
  if (!n || !grid) return fills;
  const vertical = grid.cols >= grid.rows; // breiter als hoch -> in Spalten aufteilen, sonst in Zeilen
  const total = vertical ? grid.cols : grid.rows;
  const other = vertical ? grid.rows : grid.cols;
  for (let i = 0; i < total; i++) {
    const teamId = teamIds[Math.min(n - 1, Math.floor((i * n) / total))];
    for (let j = 0; j < other; j++) {
      const [c, r] = vertical ? [i, j] : [j, i];
      fills[`${c},${r}`] = teamId;
    }
  }
  return fills;
}

// Team-Markierungen aus der Rollen-Besetzung eines Szenarios anlegen (ohne die 'el'-Rolle, die ist kein
// Team). Jede Rolle mit real:false bekommt den Testmodus-Haken (sim:true), der Funkrufname/die Farbe
// entstehen automatisch wie bei jedem anderen Team.
export function teamsFromRoster(roster) {
  const used = new Set();
  const teams = [];
  for (const r of roster || []) {
    if (!r.ty) continue; // 'el' (oder andere Nicht-Team-Rollen) übersprungen
    const color = MARK_COLORS.find((c) => !used.has(c)) || MARK_COLORS[teams.length % MARK_COLORS.length];
    used.add(color);
    const m = { id: uid(), kind: 'team', label: r.label || 'Team', dog: '', color, ty: r.ty, ...(r.real ? {} : { sim: true }), role: r.role };
    cleanUnit(m);
    teams.push(m);
  }
  return teams;
}
