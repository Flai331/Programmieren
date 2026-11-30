// v130.57: Übung erstellen – aus einem Szenario (scenarios.js) ein Einsatz-Projekt mit Teams nach der
// vorgeschlagenen Rollen-Besetzung aufbauen, und das aktuelle Kartengebiet automatisch unter allen
// Team-Rollen aufteilen (für den Fall, dass keine echte Einsatzleitung live zuteilt – „EL simuliert“).
// Reine Logik ohne DOM, damit sie testbar ist.
import { uid, MARK_COLORS } from './store.js';
import { cleanUnit } from './units.js';
import { originOf, lassoPolygon, splitArea, toTracks, mpArea, MAX_AREA_M2 } from './forest.js';

// Aktuellen Kartenausschnitt (ein Rechteck) unter den Team-Rollen aufteilen – als echte, unregelmäßig
// geschnittene Umrisse (genau wie „✂️ Umriss aufteilen“), kein Raster: praxisnäher (siehe v130.56/57-
// Rückmeldung „weniger Rastern, mehr Umrisse“) und ohne Rasterfeldgröße/„zu viele Felder“-Problem.
// Ohne Wege-Ausrichtung (schnell, kein Netz nötig) – die Übung soll sofort losgehen können.
// -> [{ name, to (Team-Id), pts: [[lat, lon]…] }] oder [] bei zu großer/ungültiger Fläche.
export function splitBoundsAmong(bounds, teams) {
  const n = teams.length;
  if (!n) return [];
  const corners = [[bounds.north, bounds.west], [bounds.north, bounds.east], [bounds.south, bounds.east], [bounds.south, bounds.west]];
  const o = originOf(corners);
  const mp = lassoPolygon(corners, o);
  if (!mp.length || mpArea(mp) > MAX_AREA_M2) return [];
  const shares = teams.map(() => 1 / n);
  const parts = splitArea(mp, shares, [], { followWays: false });
  return toTracks(parts, teams.map((t) => t.label), teams.map((t) => t.id), o);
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
