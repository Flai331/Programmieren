// Reine Logik ohne DOM: Parser für Bambu-Dateien, Restmengen, Farbabgleich,
// Suche, Aufträge. Wird in den Node-Tests direkt geprüft.

// ---------- Allgemein ----------

export const MATERIAL_DENSITY = {
  PLA: 1.24, PETG: 1.27, ABS: 1.04, ASA: 1.07, TPU: 1.21, PA: 1.14,
  PC: 1.20, PVA: 1.23, HIPS: 1.04, PET: 1.27, PP: 0.90,
};

export const ORDER_STATUS = [
  { id: 'anfrage', label: 'Anfrage' },
  { id: 'angebot', label: 'Angebot raus' },
  { id: 'konstruktion', label: 'Konstruktion' },
  { id: 'druckbereit', label: 'Druckbereit' },
  { id: 'druck', label: 'Im Druck' },
  { id: 'fertig', label: 'Fertig' },
  { id: 'uebergeben', label: 'Übergeben' },
];
export const OPEN_STATUS = ['anfrage', 'angebot', 'konstruktion', 'druckbereit', 'druck'];

export const LICENSES = [
  { id: '', label: '– unbekannt –' },
  { id: 'eigen', label: 'Eigene Konstruktion' },
  { id: 'kommerziell', label: 'Kommerzielle Nutzung erlaubt' },
  { id: 'nc', label: 'Nur nicht-kommerziell (NC)' },
  { id: 'gekauft', label: 'Gekauft / Lizenz vorhanden' },
];

export function uid(prefix = '') {
  return prefix + Date.now().toString(36) + Math.random().toString(36).slice(2, 8);
}

export function round(n, d = 1) {
  const f = 10 ** d;
  return Math.round((Number(n) || 0) * f) / f;
}

export function emptyState() {
  return {
    version: 1,
    settings: {
      boxCount: 6,
      slotsPerBox: 4,
      amsUnits: 1,
      lowThreshold: 150,
      defaultNet: 1000,
      defaultEmpty: 250,
      hourlyRate: 0.3,
      markup: 30,
      laborRate: 25,
      minOrder: 0,
      rounding: 0.1,
      biz: {},
    },
    boxes: {},
    spools: [],
    prints: [],
    orders: [],
    customers: [],
  };
}

export function normalizeState(s) {
  const base = emptyState();
  if (!s || typeof s !== 'object') return base;
  return {
    ...base,
    ...s,
    settings: { ...base.settings, ...(s.settings || {}) },
    boxes: s.boxes || {},
    spools: Array.isArray(s.spools) ? s.spools : [],
    prints: Array.isArray(s.prints) ? s.prints : [],
    orders: Array.isArray(s.orders) ? s.orders : [],
    customers: Array.isArray(s.customers) ? s.customers : [],
  };
}

// ---------- Farben ----------

export function normHex(c) {
  if (!c) return '';
  let h = String(c).trim().replace(/^#/, '').replace(/^0x/i, '');
  if (/^[0-9a-f]{3}$/i.test(h)) h = h.split('').map((x) => x + x).join('');
  if (/^[0-9a-f]{8}$/i.test(h)) h = h.slice(0, 6); // RRGGBBAA (Bambu Cloud)
  if (!/^[0-9a-f]{6}$/i.test(h)) return '';
  return '#' + h.toUpperCase();
}

function hexToRgb(hex) {
  const h = normHex(hex);
  if (!h) return null;
  return [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)];
}

function rgbToLab([r, g, b]) {
  const lin = (v) => {
    v /= 255;
    return v > 0.04045 ? ((v + 0.055) / 1.055) ** 2.4 : v / 12.92;
  };
  const R = lin(r), G = lin(g), B = lin(b);
  let x = (R * 0.4124 + G * 0.3576 + B * 0.1805) / 0.95047;
  let y = R * 0.2126 + G * 0.7152 + B * 0.0722;
  let z = (R * 0.0193 + G * 0.1192 + B * 0.9505) / 1.08883;
  const f = (t) => (t > 0.008856 ? Math.cbrt(t) : 7.787 * t + 16 / 116);
  x = f(x); y = f(y); z = f(z);
  return [116 * y - 16, 500 * (x - y), 200 * (y - z)];
}

/** Farbabstand (Delta E 76). ~0 gleich, <10 sehr ähnlich, >30 deutlich anders. */
export function colorDistance(a, b) {
  const ra = hexToRgb(a), rb = hexToRgb(b);
  if (!ra || !rb) return Infinity;
  const la = rgbToLab(ra), lb = rgbToLab(rb);
  return Math.hypot(la[0] - lb[0], la[1] - lb[1], la[2] - lb[2]);
}

export const BASE_COLORS = [
  ['Weiß', '#FFFFFF'], ['Schwarz', '#000000'], ['Grau', '#8E9089'], ['Silber', '#C0C0C0'],
  ['Rot', '#E01A1A'], ['Dunkelrot', '#8B1A1A'], ['Orange', '#FF7A10'], ['Gelb', '#F4EE2A'], ['Gold', '#E4BD68'],
  ['Grün', '#00AE42'], ['Dunkelgrün', '#1F5E3B'], ['Hellgrün', '#A6E22E'], ['Türkis', '#00B1B7'],
  ['Blau', '#0A2CA5'], ['Hellblau', '#5EB1E8'], ['Lila', '#8E44AD'], ['Pink', '#F55A74'],
  ['Braun', '#6F4E37'], ['Beige', '#E8D8B0'], ['Natur', '#F0E6D2'], ['Transparent', '#E8F0F2'],
];

export function baseColorName(hex) {
  let best = '', bestD = Infinity;
  for (const [name, h] of BASE_COLORS) {
    const d = colorDistance(hex, h);
    if (d < bestD) { bestD = d; best = name; }
  }
  return best;
}

// ---------- Material ----------

export function materialBase(m) {
  const s = String(m || '').toUpperCase().trim();
  if (!s) return '';
  // "PLA Basic", "PLA Matte", "PLA+" → PLA ; "PETG-HF" → PETG ; "PLA-CF" bleibt
  if (/^PLA[-\s]?CF/.test(s)) return 'PLA-CF';
  if (/^PETG[-\s]?CF/.test(s)) return 'PETG-CF';
  if (/^PA\d*[-\s]?CF/.test(s) || /^PAHT/.test(s)) return 'PA-CF';
  const m1 = s.match(/^[A-Z]+/);
  return m1 ? m1[0] : s;
}

export function densityFor(material) {
  const b = materialBase(material).replace(/-CF$/, '');
  return MATERIAL_DENSITY[b] || 1.24;
}

/** Gramm → Meter (bei gegebenem Durchmesser in mm). */
export function gramsToMeters(g, material, diameter = 1.75) {
  const r = diameter / 20; // cm
  const area = Math.PI * r * r; // cm²
  return (g / densityFor(material)) / area / 100;
}

// ---------- Restmenge ----------

/** Alle Verbräuche einer Rolle (Gramm) aus der Druckhistorie. */
export function spoolUsages(spoolId, prints) {
  const out = [];
  for (const p of prints) {
    const factor = p.status === 'failed' ? (Number(p.progress) || 0) / 100 : 1;
    for (const f of p.filaments || []) {
      if (f.spoolId === spoolId) {
        out.push({ date: p.date, grams: (Number(f.grams) || 0) * factor, printId: p.id, name: p.name });
      }
    }
  }
  return out.sort((a, b) => String(a.date).localeCompare(String(b.date)));
}

/**
 * Geschätzte Restmenge in Gramm.
 * Ohne Wiegung: Nettogewicht − Verbrauch.
 * Mit Wiegung: letzte Wiegung − Verbrauch nach der Wiegung.
 */
export function spoolRemaining(spool, prints) {
  const usages = spoolUsages(spool.id, prints);
  const weighings = (spool.weighings || []).slice().sort((a, b) => String(a.date).localeCompare(String(b.date)));
  const last = weighings[weighings.length - 1];
  let start = Number(spool.netWeight) || 0;
  let since = '';
  if (last) {
    start = Number(last.remaining) || 0;
    since = last.date;
  }
  const used = usages.filter((u) => !since || String(u.date) > since).reduce((s, u) => s + u.grams, 0);
  const totalUsed = usages.reduce((s, u) => s + u.grams, 0);
  const remaining = Math.max(0, start - used);
  const net = Number(spool.netWeight) || 0;
  return {
    remaining: round(remaining, 1),
    used: round(totalUsed, 1),
    percent: net > 0 ? Math.max(0, Math.min(100, Math.round((remaining / net) * 100))) : 0,
    meters: round(gramsToMeters(remaining, spool.material, spool.diameter || 1.75), 1),
    weighedAt: last ? last.date : null,
    printCount: new Set(usages.map((u) => u.printId)).size,
  };
}

/**
 * Leergewichte gängiger Spulen (g). Quelle: SpoolmanDB (github.com/Donkie/SpoolmanDB, Community-Datenbank
 * mit Herstellerangaben/Messungen), abgeglichen mit Messungen aus Bambu-/Prusa-Forum und Hersteller-FAQ
 * (Polymaker 140 ± 7 g). Abweichungen von ±5–10 g zwischen Chargen sind normal; Pappe nimmt Feuchte auf.
 * brand: Regex auf die Marke, mat: optional Regex auf das Material (für die automatische Auswahl).
 */
export const SPOOL_TYPES = [
  { id: 'bambu', label: 'Bambu Lab – Kunststoffspule (wiederverwendbar)', weight: 250, net: 1000, brand: /bambu/i },
  { id: 'bambu-ht', label: 'Bambu Lab – Kunststoff grau/schwarz (Hochtemperatur)', weight: 216, net: 1000 },
  { id: 'bambu-pappe', label: 'Bambu Lab – Pappspule (z. B. PPA-CF)', weight: 196, net: 1000, brand: /bambu/i, mat: /\b(PPA|PPS)/i },
  { id: 'sunlu', label: 'Sunlu – Kunststoff', weight: 189, net: 1000, brand: /sunlu/i },
  { id: 'sunlu-leicht', label: 'Sunlu – Kunststoff leicht (transparent)', weight: 139, net: 1000 },
  { id: 'esun-pappe', label: 'eSun – Pappspule', weight: 170, net: 1000, brand: /e-?sun/i },
  { id: 'esun', label: 'eSun – Kunststoff (transparent)', weight: 240, net: 1000 },
  { id: 'elegoo', label: 'Elegoo – Pappspule', weight: 154, net: 1000, brand: /elegoo/i },
  { id: 'polymaker', label: 'Polymaker – Pappspule 1 kg', weight: 140, net: 1000, brand: /polymaker|polyterra|polylite/i },
  { id: 'polymaker-750', label: 'Polymaker – Pappspule 750 g', weight: 125, net: 750 },
  { id: 'prusament', label: 'Prusament – Kunststoff 1 kg', weight: 193, net: 1000, brand: /prusa/i },
  { id: 'jayo', label: 'Jayo – Pappspule (1,1 kg)', weight: 120, net: 1100, brand: /jayo/i },
  { id: 'overture', label: 'Overture – Pappspule', weight: 155, net: 1000, brand: /overture/i },
  { id: 'anycubic', label: 'Anycubic', weight: 127, net: 1000, brand: /anycubic/i },
  { id: 'creality-pappe', label: 'Creality – Pappspule', weight: 120, net: 1000, brand: /creality/i },
  { id: 'creality', label: 'Creality – Kunststoff', weight: 225, net: 1000 },
  { id: 'geeetech', label: 'Geeetech – Kunststoff', weight: 180, net: 1000, brand: /geeetech/i },
  { id: 'qidi', label: 'QIDI – Kunststoff', weight: 245, net: 1000, brand: /qidi/i },
  { id: 'snapmaker', label: 'Snapmaker', weight: 154, net: 1000, brand: /snapmaker/i },
  { id: 'kingroon', label: 'Kingroon – Kunststoff', weight: 142, net: 1000, brand: /kingroon/i },
  { id: 'dasfilament', label: 'Das Filament – Kunststoff', weight: 214, net: 1000, brand: /das ?filament/i },
  { id: 'extrudr', label: 'Extrudr – Kunststoff 750 g', weight: 260, net: 750, brand: /extrudr/i },
  { id: 'devil', label: 'Devil Design – Kunststoff', weight: 260, net: 1000, brand: /devil/i },
  { id: 'fiberlogy', label: 'Fiberlogy – Kunststoff 750 g', weight: 260, net: 750, brand: /fiberlogy/i },
  { id: '3djake', label: '3DJake – Kunststoff', weight: 231, net: 1000, brand: /3d ?jake/i },
  { id: 'hatchbox', label: 'Hatchbox – Kunststoff', weight: 251, net: 1000, brand: /hatchbox/i },
  { id: 'inland', label: 'Inland', weight: 150, net: 1000, brand: /inland/i },
  { id: 'azurefilm', label: 'AzureFilm', weight: 164, net: 1000, brand: /azure/i },
  { id: 'fillamentum', label: 'Fillamentum – Kunststoff 750 g', weight: 230, net: 750, brand: /fillamentum/i },
  { id: 'addnorth', label: 'add:north – Kunststoff 750 g', weight: 207, net: 750, brand: /add.?north/i },
  { id: 'formfutura', label: 'Formfutura – Pappspule 250 g', weight: 130, net: 250 },
  { id: 'rosa3d', label: 'Rosa3D – Kunststoff', weight: 250, net: 1000, brand: /rosa/i },
  { id: 'generic-pappe', label: 'Andere – Pappspule 1 kg (Durchschnitt)', weight: 150, net: 1000 },
  { id: 'generic', label: 'Andere – Kunststoff 1 kg (Durchschnitt)', weight: 220, net: 1000 },
  { id: 'generic-mini', label: 'Andere – Kunststoff 250–500 g (klein)', weight: 140, net: 500 },
];

export function spoolTypeById(id) {
  return SPOOL_TYPES.find((t) => t.id === id) || null;
}

/** Wahrscheinlichste Spulenart zu Marke (+ Material); null wenn unbekannt. */
export function guessSpoolType(brand, material = '') {
  const b = String(brand || '');
  if (!b.trim()) return null;
  const hits = SPOOL_TYPES.filter((t) => t.brand && t.brand.test(b));
  return hits.find((t) => t.mat && t.mat.test(material)) || hits.find((t) => !t.mat) || null;
}

/** Restmenge aus Waagen-Gewicht (Rolle inkl. Spule). */
export function remainingFromScale(gross, emptyWeight) {
  return Math.max(0, round((Number(gross) || 0) - (Number(emptyWeight) || 0), 1));
}

export function pricePerGram(spool) {
  const net = Number(spool && spool.netWeight) || 0;
  const price = Number(spool && spool.price) || 0;
  return net > 0 ? price / net : 0;
}

// ---------- Lagerplatz ----------

export function locationLabel(loc) {
  if (!loc || !loc.kind) return 'Ohne Platz';
  switch (loc.kind) {
    case 'box': return `Box ${loc.box} · Platz ${loc.slot}`;
    case 'ams': return `AMS ${loc.unit || 1} · Slot ${loc.slot}`;
    case 'printer': return 'Externe Spule';
    case 'other': return loc.text || 'Sonstiger Ort';
    case 'empty': return 'Aufgebraucht';
    default: return 'Ohne Platz';
  }
}

export function sameLocation(a, b) {
  if (!a || !b || a.kind !== b.kind) return false;
  if (a.kind === 'box') return Number(a.box) === Number(b.box) && Number(a.slot) === Number(b.slot);
  if (a.kind === 'ams') return Number(a.unit || 1) === Number(b.unit || 1) && Number(a.slot) === Number(b.slot);
  return a.kind === 'printer'; // die externe Spule ist ein einzelner Platz
}

/** Belegung einer Box: Array der Länge slotsPerBox mit Rolle oder null. */
export function boxOccupancy(boxNo, spools, slotsPerBox) {
  const slots = Array.from({ length: slotsPerBox }, () => null);
  for (const s of spools) {
    if (s.archived) continue;
    const l = s.location;
    if (l && l.kind === 'box' && Number(l.box) === Number(boxNo)) {
      const i = Number(l.slot) - 1;
      if (i >= 0 && i < slotsPerBox && !slots[i]) slots[i] = s;
    }
  }
  return slots;
}

/** Erster freier Platz in den Boxen, oder null. */
export function firstFreeSlot(spools, settings, exceptId) {
  const list = spools.filter((s) => s.id !== exceptId);
  for (let b = 1; b <= settings.boxCount; b++) {
    const occ = boxOccupancy(b, list, settings.slotsPerBox);
    const i = occ.findIndex((x) => !x);
    if (i >= 0) return { kind: 'box', box: b, slot: i + 1 };
  }
  return null;
}

/** Wer belegt diesen Platz schon (außer der Rolle selbst)? */
export function occupant(loc, spools, exceptId) {
  if (!loc || !['box', 'ams', 'printer'].includes(loc.kind)) return null;
  return spools.find((s) => !s.archived && s.id !== exceptId && sameLocation(s.location, loc)) || null;
}

// ---------- Suche ----------

export function spoolTitle(s) {
  return [s.brand, s.material, s.colorName].filter(Boolean).join(' ') || 'Rolle';
}

function fold(s) {
  return String(s || '').toLowerCase()
    .replace(/ä/g, 'ae').replace(/ö/g, 'oe').replace(/ü/g, 'ue').replace(/ß/g, 'ss');
}

/** Freitextsuche: alle Wörter müssen passen (Marke, Material, Farbe, Grundfarbe, Ort, Notiz). */
export function searchSpools(spools, query, opts = {}) {
  const words = fold(query).split(/\s+/).filter(Boolean);
  let list = spools.filter((s) => (opts.includeArchived ? true : !s.archived));
  if (words.length) {
    list = list.filter((s) => {
      const hay = fold([
        s.brand, s.material, materialBase(s.material), s.colorName, baseColorName(s.colorHex),
        s.colorHex, locationLabel(s.location), s.note, s.diameter,
      ].join(' '));
      return words.every((w) => hay.includes(w));
    });
  }
  if (opts.colorHex) {
    list = list
      .map((s) => ({ s, d: colorDistance(s.colorHex, opts.colorHex) }))
      .filter((x) => x.d < (opts.maxDistance || 35))
      .sort((a, b) => a.d - b.d)
      .map((x) => x.s);
  }
  return list;
}

// ---------- Rollen-Vorschlag beim Import ----------

/**
 * Sortierte Kandidaten für ein Filament aus einem Druck.
 * Bewertet Material, Farbe, AMS-Slot und ob die Rolle noch genug hat.
 */
export function rankSpools(filament, spools, prints) {
  const fMat = materialBase(filament.type);
  const out = [];
  for (const s of spools) {
    if (s.archived) continue;
    const sMat = materialBase(s.material);
    const d = colorDistance(s.colorHex, filament.colorHex);
    let score = 0;
    if (fMat && sMat) score += fMat === sMat ? 40 : -40;
    if (Number.isFinite(d)) score += Math.max(-30, 40 - d * 2);
    let slotHit = false;
    if (isExtTray(filament.amsSlot) && s.location && s.location.kind === 'printer') {
      slotHit = true;
      score += 30;
    } else if (filament.amsSlot != null && s.location && s.location.kind === 'ams') {
      const global = (Number(s.location.unit || 1) - 1) * 4 + Number(s.location.slot) - 1;
      slotHit = global === Number(filament.amsSlot);
      if (slotHit) score += 30;
    }
    if (s.location && s.location.kind === 'ams') score += 10;
    if (s.location && s.location.kind === 'printer') score += 8;
    if (filament.bambuId && s.bambuId && filament.bambuId === s.bambuId) score += 10;
    const rem = spoolRemaining(s, prints).remaining;
    if (rem <= 0) score -= 50;
    out.push({ spool: s, score, distance: d, remaining: rem, materialMatch: fMat === sMat, slotHit });
  }
  return out.sort((a, b) => b.score - a.score);
}

/** Beste Rolle, wenn sie sicher genug passt – sonst null. */
export function suggestSpool(filament, spools, prints) {
  const ranked = rankSpools(filament, spools, prints);
  // Die Rolle im genutzten AMS-Slot zählt, auch wenn die Farbe etwas abweicht (aber nicht ganz anders ist)
  const near = (x) => {
    const d = filament.trayColor ? colorDistance(x.spool.colorHex, filament.trayColor) : x.distance;
    return !Number.isFinite(d) || d <= 25;
  };
  const inSlot = ranked.find((x) => x.slotHit && x.materialMatch && near(x));
  if (inSlot) return inSlot.spool;
  const top = ranked[0];
  if (!top) return null;
  if (!top.materialMatch && materialBase(filament.type)) return null;
  if (top.distance > 25) return null;
  return top.spool;
}

// ---------- Parser: Bambu Studio 3MF (slice_info.config) ----------

function attrs(tag) {
  const o = {};
  const re = /([\w:-]+)\s*=\s*"([^"]*)"/g;
  let m;
  while ((m = re.exec(tag))) o[m[1]] = m[2];
  return o;
}

/** Liest Metadata/slice_info.config → eine Liste von Platten mit Filamentverbrauch. */
export function parseSliceInfo(xml) {
  const plates = [];
  const plateRe = /<plate>([\s\S]*?)<\/plate>/g;
  let pm;
  while ((pm = plateRe.exec(xml))) {
    const body = pm[1];
    const meta = {};
    const metaRe = /<metadata\b[^>]*\/?>/g;
    let mm;
    while ((mm = metaRe.exec(body))) {
      const a = attrs(mm[0]);
      if (a.key) meta[a.key] = a.value;
    }
    const filaments = [];
    const filRe = /<filament\b[^>]*\/?>/g;
    let fm;
    while ((fm = filRe.exec(body))) {
      const a = attrs(fm[0]);
      const grams = parseFloat(a.used_g);
      if (!(grams > 0)) continue;
      filaments.push({
        slot: Number(a.id) || filaments.length + 1,
        type: a.type || '',
        colorHex: normHex(a.color),
        grams: round(grams, 2),
        meters: round(parseFloat(a.used_m) || 0, 2),
        bambuId: a.tray_info_idx || '',
      });
    }
    const objects = [];
    const objRe = /<object\b[^>]*\/?>/g;
    let om;
    while ((om = objRe.exec(body))) {
      const a = attrs(om[0]);
      if (a.name && a.skipped !== 'true') objects.push(a.name);
    }
    plates.push({
      index: Number(meta.index) || plates.length + 1,
      durationS: Number(meta.prediction) || 0,
      weight: parseFloat(meta.weight) || filaments.reduce((s, f) => s + f.grams, 0),
      filaments,
      objects,
    });
  }
  return plates;
}

function baseName(fileName) {
  return String(fileName || 'Druck')
    .replace(/\.gcode\.3mf$/i, '')
    .replace(/\.(3mf|gcode|bgcode)$/i, '');
}

/** Baut aus Platten eines 3MF die Druck-Entwürfe für den Import. */
export function printsFrom3mf(fileName, plates, dateIso) {
  const name = baseName(fileName);
  const multi = plates.filter((p) => p.filaments.length).length > 1;
  return plates
    .filter((p) => p.filaments.length)
    .map((p) => ({
      name: multi ? `${name} (Platte ${p.index})` : name,
      date: dateIso,
      source: '3mf',
      plate: p.index,
      durationS: p.durationS,
      objects: p.objects,
      filaments: p.filaments,
      fingerprint: fingerprint('3mf', name, p.index, p.filaments),
    }));
}

export function fingerprint(kind, name, plate, filaments) {
  const w = (filaments || []).map((f) => `${f.slot}:${round(f.grams, 1)}`).join('|');
  return `${kind}:${name}:${plate || 1}:${w}`;
}

// ---------- Parser: G-Code (Bambu Studio, Orca, Prusa) ----------

function splitList(v) {
  return String(v || '').split(/[;,]/).map((x) => x.trim()).filter((x) => x !== '');
}

function parseDuration(text) {
  if (!text) return 0;
  let s = 0;
  const re = /(\d+)\s*([dhms])/g;
  let m;
  while ((m = re.exec(text))) {
    const n = Number(m[1]);
    s += m[2] === 'd' ? n * 86400 : m[2] === 'h' ? n * 3600 : m[2] === 'm' ? n * 60 : n;
  }
  return s;
}

/** text = Anfang + Ende der G-Code-Datei (Kommentare reichen). */
export function parseGcode(text, fileName, dateIso) {
  const get = (re) => {
    const m = text.match(re);
    return m ? m[1].trim() : '';
  };
  let grams = splitList(get(/;\s*total filament weight \[g\]\s*[:=]\s*([^\n\r]*)/i)).map(Number);
  if (!grams.length || grams.length === 1) {
    const per = splitList(get(/;\s*filament used \[g\]\s*[:=]\s*([^\n\r]*)/i)).map(Number);
    if (per.length) grams = per;
  }
  if (!grams.length) {
    const tot = Number(get(/;\s*total filament used \[g\]\s*[:=]\s*([^\n\r]*)/i));
    if (tot) grams = [tot];
  }
  let mm = splitList(get(/;\s*total filament length \[mm\]\s*[:=]\s*([^\n\r]*)/i)).map(Number);
  if (!mm.length) mm = splitList(get(/;\s*filament used \[mm\]\s*[:=]\s*([^\n\r]*)/i)).map(Number);
  const colors = splitList(get(/;\s*filament_colou?r\s*=\s*([^\n\r]*)/i));
  const types = splitList(get(/;\s*filament_type\s*=\s*([^\n\r]*)/i));
  const ids = splitList(get(/;\s*filament_ids\s*=\s*([^\n\r]*)/i));
  const duration = parseDuration(
    get(/total estimated time:\s*([^;\n\r]*)/i) || get(/estimated printing time \(normal mode\)\s*=\s*([^\n\r]*)/i),
  );

  const filaments = [];
  grams.forEach((g, i) => {
    if (!(g > 0)) return;
    filaments.push({
      slot: i + 1,
      type: types[i] || types[0] || '',
      colorHex: normHex(colors[i] || colors[0] || ''),
      grams: round(g, 2),
      meters: round((mm[i] || 0) / 1000, 2),
      bambuId: ids[i] || '',
    });
  });
  if (!filaments.length) return [];
  const name = baseName(fileName);
  return [{
    name,
    date: dateIso,
    source: 'gcode',
    plate: 1,
    durationS: duration,
    objects: [],
    filaments,
    fingerprint: fingerprint('gcode', name, 1, filaments),
  }];
}

// ---------- Parser: Bambu Cloud Druckhistorie (JSON) ----------

// Bambu dokumentiert die Status-Codes nicht: 2 = fertig, 3 = abgebrochen/fehlgeschlagen sind sicher,
// 1 = läuft. Andere Codes werden als "unklar" markiert, damit man das Ergebnis selbst prüft.
const CLOUD_STATUS = { 1: 'running', 2: 'ok', 3: 'failed' };

/** Akzeptiert die Antwort von /v1/user-service/my/tasks ({hits:[…]}) oder ein Array. */
export function parseCloudTasks(json) {
  const data = typeof json === 'string' ? JSON.parse(json) : json;
  const tasks = Array.isArray(data) ? data : (data && (data.hits || data.tasks || data.data)) || [];
  const out = [];
  for (const t of tasks) {
    if (!t || typeof t !== 'object') continue;
    const status = CLOUD_STATUS[t.status] || 'ok';
    const statusUnsure = !CLOUD_STATUS[t.status];
    if (status === 'running') continue;
    const mapping = Array.isArray(t.amsDetailMapping) ? t.amsDetailMapping : [];
    let filaments = mapping
      .filter((m) => Number(m.weight) > 0)
      .map((m, i) => ({
        slot: i + 1,
        type: m.filamentType || m.targetFilamentType || '',
        colorHex: normHex(m.sourceColor || m.targetColor || ''),
        trayColor: normHex(m.targetColor || ''),
        grams: round(Number(m.weight), 2),
        meters: 0,
        bambuId: m.filamentId || '',
        amsSlot: Number.isFinite(Number(m.ams)) && Number(m.ams) >= 0 && (Number(m.ams) < 64 || isExtTray(m.ams)) ? Number(m.ams) : null,
      }));
    if (!filaments.length && Number(t.weight) > 0) {
      filaments = [{ slot: 1, type: '', colorHex: '', grams: round(Number(t.weight), 2), meters: 0, bambuId: '', amsSlot: null }];
    }
    if (!filaments.length) continue;
    const date = t.endTime || t.startTime || t.createTime || '';
    out.push({
      name: t.designTitle || t.title || t.modelName || 'Cloud-Druck',
      date: date ? new Date(date).toISOString() : new Date().toISOString(),
      source: 'cloud',
      plate: Number(t.plateIndex) || 1,
      durationS: Number(t.costTime) || 0,
      objects: [],
      filaments,
      status,
      statusUnsure,
      progress: status === 'failed' ? 50 : 100,
      taskId: t.id != null ? String(t.id) : '',
      thumbId: t.id != null ? 'cthumb_' + t.id : '',
      device: t.deviceName || t.deviceModel || '',
      fingerprint: 'cloud:' + (t.id != null ? t.id : fingerprint('c', t.title, t.plateIndex, filaments)),
    });
  }
  return out;
}

// ---------- Aufträge ----------

export function orderProgress(order, prints) {
  const linked = prints.filter((p) => p.orderId === order.id);
  const done = linked
    .filter((p) => p.status !== 'failed')
    .reduce((s, p) => s + (Number(p.pieces) || 0), 0) + (Number(order.manualDone) || 0);
  const qty = Math.max(1, Number(order.quantity) || 1);
  return {
    done,
    quantity: qty,
    open: Math.max(0, qty - done),
    percent: Math.min(100, Math.round((done / qty) * 100)),
    prints: linked.length,
  };
}

/** Material und Kosten eines Auftrags aus den verknüpften Drucken. */
export function orderCosts(order, prints, spools, settings = {}) {
  const linked = prints.filter((p) => p.orderId === order.id);
  let grams = 0, material = 0, seconds = 0;
  for (const p of linked) {
    const factor = p.status === 'failed' ? (Number(p.progress) || 0) / 100 : 1;
    seconds += (Number(p.durationS) || 0) * factor;
    for (const f of p.filaments || []) {
      const g = (Number(f.grams) || 0) * factor;
      grams += g;
      const sp = spools.find((s) => s.id === f.spoolId);
      material += g * pricePerGram(sp);
    }
  }
  const hours = seconds / 3600;
  const machine = hours * (Number(settings.hourlyRate) || 0);
  return {
    grams: round(grams, 1),
    material: round(material, 2),
    hours: round(hours, 1),
    machine: round(machine, 2),
    total: round(material + machine, 2),
  };
}

/** Preisvorschlag für Rest-Stückzahl: Gramm/Stück × €/g + Std/Stück × Stundensatz, plus Aufschlag. */
export function quote({ gramsPerPiece, hoursPerPiece, pieces, pricePerKg, hourlyRate, markup }) {
  const n = Math.max(0, Number(pieces) || 0);
  const mat = (Number(gramsPerPiece) || 0) * n * ((Number(pricePerKg) || 0) / 1000);
  const mach = (Number(hoursPerPiece) || 0) * n * (Number(hourlyRate) || 0);
  const base = mat + mach;
  return {
    material: round(mat, 2),
    machine: round(mach, 2),
    total: round(base * (1 + (Number(markup) || 0) / 100), 2),
    grams: round((Number(gramsPerPiece) || 0) * n, 1),
  };
}

/** Rollen, die für den offenen Rest eines Auftrags reichen würden. */
export function spoolsForOrder(order, spools, prints) {
  const need = (Number(order.gramsPerPiece) || 0) * orderProgress(order, prints).open;
  return spools
    .filter((s) => !s.archived)
    .filter((s) => !order.material || materialBase(s.material) === materialBase(order.material))
    .map((s) => ({
      spool: s,
      remaining: spoolRemaining(s, prints).remaining,
      distance: order.colorHex ? colorDistance(s.colorHex, order.colorHex) : 0,
    }))
    .filter((x) => x.distance < 30)
    .map((x) => ({ ...x, enough: x.remaining >= need, need: round(need, 1) }))
    .sort((a, b) => a.distance - b.distance || b.remaining - a.remaining);
}

export function modelSite(url) {
  const u = String(url || '').toLowerCase();
  if (u.includes('makerworld')) return 'MakerWorld';
  if (u.includes('printables')) return 'Printables';
  if (u.includes('thingiverse')) return 'Thingiverse';
  if (u.includes('cults3d')) return 'Cults3D';
  if (u.includes('myminifactory')) return 'MyMiniFactory';
  if (u.includes('thangs')) return 'Thangs';
  try { return new URL(url).hostname.replace(/^www\./, ''); } catch { return 'Link'; }
}

export function formatDuration(s) {
  s = Math.round(Number(s) || 0);
  if (!s) return '–';
  const h = Math.floor(s / 3600), m = Math.round((s % 3600) / 60);
  return h ? `${h} h ${m} min` : `${m} min`;
}

export function formatGrams(g) {
  g = Number(g) || 0;
  return g >= 1000 ? `${round(g / 1000, 2).toLocaleString('de-DE')} kg` : `${Math.round(g).toLocaleString('de-DE')} g`;
}

export function formatMoney(v) {
  return (Number(v) || 0).toLocaleString('de-DE', { style: 'currency', currency: 'EUR' });
}

export function daysUntil(dateStr, now = new Date()) {
  if (!dateStr) return null;
  const d = new Date(dateStr + 'T00:00:00');
  const t = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  return Math.round((d - t) / 86400000);
}

/**
 * Materialkosten eines Auftrags mit den passenden Rollen aus dem Lager.
 * Je Rolle: €/kg, Kosten pro Stück und für die offenen Stück, ob sie reicht, für wie viele Stück sie reicht.
 * best = bestpassende Rolle mit Preis, die für den Rest reicht (sonst die bestpassende mit Preis).
 */
export function orderSpoolCosts(order, spools, prints) {
  const gpp = Number(order.gramsPerPiece) || 0;
  const open = orderProgress(order, prints).open;
  const rows = spoolsForOrder(order, spools, prints).map((x) => {
    const ppg = pricePerGram(x.spool);
    return {
      ...x,
      hasPrice: ppg > 0,
      pricePerKg: round(ppg * 1000, 2),
      perPiece: round(gpp * ppg, 2),
      total: round(gpp * open * ppg, 2),
      piecesPossible: gpp > 0 ? Math.floor(x.remaining / gpp) : null,
    };
  });
  const priced = rows.filter((r) => r.hasPrice);
  const best = priced.find((r) => r.enough) || priced[0] || null;
  return { rows, best, open, gramsPerPiece: gpp };
}

// ---------- Preiskalkulation, Angebot und Rechnung ----------

export const DEFAULT_PRICING = {
  markup: 30, // Marge in % auf Material + Maschine
  hourlyRate: 0.3, // Maschinenkosten €/Druckstunde (Strom, Verschleiß)
  laborRate: 25, // Stundensatz Arbeit (Konstruktion, Nacharbeit) €/h
  minOrder: 0, // Mindestpreis je Auftrag €
  rounding: 0.1, // Stückpreis aufrunden auf …
};

export const DEFAULT_BIZ = {
  name: '', address: '', email: '', phone: '', taxId: '',
  vatMode: 'klein', vatRate: 19, // 'klein' = Kleinunternehmer § 19 UStG, 'ust' = mit Umsatzsteuer
  iban: '', bic: '', bank: '',
  payDays: 14, offerDays: 30,
  invoicePrefix: 'RE', nextInvoice: 1, offerPrefix: 'AN', nextOffer: 1,
  footer: '',
};

/** Preis-Einstellungen: Vorgaben aus den Einstellungen, im Auftrag überschreibbar (leer = Vorgabe). */
export function pricingFor(settings, order) {
  const base = { ...DEFAULT_PRICING };
  for (const k of Object.keys(base)) {
    if (settings && settings[k] !== undefined && settings[k] !== '' && Number.isFinite(Number(settings[k]))) base[k] = Number(settings[k]);
  }
  const ov = (order && order.pricing) || {};
  for (const k of Object.keys(base)) {
    if (ov[k] !== undefined && ov[k] !== '' && ov[k] !== null && Number.isFinite(Number(ov[k]))) base[k] = Number(ov[k]);
  }
  return base;
}

function roundUp(v, step) {
  const s = Number(step) || 0.01;
  return round(Math.ceil(round(v / s, 6)) * s, 2);
}

/**
 * Kalkulation: Stückpreis = (Material + Maschine) × (1 + Marge), aufgerundet.
 * Arbeit = Stunden × Stundensatz, Extras = Versand/Sonstiges, Mindestpreis füllt auf.
 */
export function priceCalc({ gramsPerPiece, hoursPerPiece, quantity, pricePerKg, materialPiece, designHours, extraCost }, p) {
  const qty = Math.max(1, Number(quantity) || 1);
  // Materialkosten pro Stück direkt (mehrere Zeilen/Rollen) oder aus Gramm × €/kg
  const material = materialPiece !== undefined && materialPiece !== null
    ? Number(materialPiece) || 0
    : (Number(gramsPerPiece) || 0) * (Number(pricePerKg) || 0) / 1000;
  const machine = (Number(hoursPerPiece) || 0) * p.hourlyRate;
  const cost = material + machine;
  const unit = cost > 0 ? roundUp(cost * (1 + p.markup / 100), p.rounding) : 0;
  const pieces = round(unit * qty, 2);
  const labor = round((Number(designHours) || 0) * p.laborRate, 2);
  const extras = round(Number(extraCost) || 0, 2);
  let total = round(pieces + labor + extras, 2);
  const minFill = p.minOrder > total ? round(p.minOrder - total, 2) : 0;
  total = round(total + minFill, 2);
  return {
    qty,
    materialPiece: round(material, 3),
    machinePiece: round(machine, 3),
    costPiece: round(cost, 3),
    unit, pieces, labor, extras, minFill, total,
    costTotal: round(cost * qty + extras, 2),
    profit: round(total - cost * qty - extras, 2), // Gewinn inkl. eigener Arbeitszeit
  };
}

/** Positionen für Angebot/Rechnung aus der Kalkulation. */
export function docLines(order, calc, p) {
  const lines = [];
  // Materialien/Farben aller Zeilen (mehrfarbig), sonst Material/Farbwunsch des Auftrags
  const mats = [...new Set(orderLines(order).map((l) => [l.material, l.colorWish || (l.colorHex ? baseColorName(l.colorHex).toLowerCase() : '')].filter(Boolean).join(' ')).filter(Boolean))];
  const detail = mats.length ? mats.join(' / ') : [order.material, order.colorWish].filter(Boolean).join(', ');
  // mehrere Teile: einzeln aufführen (z. B. „4× Fuß (TPU schwarz), Platte (PETG weiß)“)
  const parts = orderLines(order).filter((l) => l.name);
  const partText = parts.length > 1
    ? parts.map((l) => {
      const n = Math.max(1, parseInt(l.count, 10) || 1);
      const mat = [l.material, l.colorWish || (l.colorHex ? baseColorName(l.colorHex).toLowerCase() : '')].filter(Boolean).join(' ');
      return `${n > 1 ? `${n}× ` : ''}${l.name}${mat ? ` (${mat})` : ''}`;
    }).join(', ')
    : '';
  if (calc.unit > 0) lines.push({ text: order.title || '3D-Druck', detail: partText ? `3D-Druck, bestehend aus: ${partText}` : detail ? `3D-Druck, ${detail}` : '3D-Druck', qty: calc.qty, unit: calc.unit });
  if (calc.labor > 0) {
    lines.push({
      text: order.kind === 'eigen' ? 'Konstruktion / Modellierung' : 'Arbeitszeit (Vorbereitung, Nacharbeit)',
      detail: `${String(Number(order.designHours) || 0).replace('.', ',')} h à ${String(p.laborRate).replace('.', ',')} €`,
      qty: 1, unit: calc.labor,
    });
  }
  if (calc.extras > 0) lines.push({ text: order.extraLabel || 'Versand / Sonstiges', detail: '', qty: 1, unit: calc.extras });
  if (calc.minFill > 0) lines.push({ text: 'Ausgleich Mindestauftragswert', detail: '', qty: 1, unit: calc.minFill });
  return lines;
}

/** Summen eines Dokuments (Netto/Umsatzsteuer/Brutto; Kleinunternehmer ohne USt). */
export function docTotals(lines, biz) {
  const net = round(lines.reduce((t, l) => t + (Number(l.qty) || 0) * (Number(l.unit) || 0), 0), 2);
  const rate = biz && biz.vatMode === 'ust' ? Number(biz.vatRate) || 0 : 0;
  const vat = round(net * rate / 100, 2);
  return { net, vat, rate, gross: round(net + vat, 2) };
}

export function docNumber(prefix, n, date = new Date()) {
  return `${prefix || ''}${prefix ? '-' : ''}${date.getFullYear()}-${String(Math.max(1, Number(n) || 1)).padStart(3, '0')}`;
}

// ---------- Auftrag v2: Filament-Zeilen, Rollenempfehlung, Endpreis, Kunden ----------

/** Alle ausgewerteten Dateien sind mehrteilig und kein Teil ist gewählt – aus den Dateien wird nichts gedruckt. */
export function noPartsSelected(o) {
  const list = ((o && o.photos) || []).map((p) => p.analysis).filter(Boolean);
  return list.length > 0 && list.every((a) => a.parts && a.parts.length && a.parts.every((p) => p.on === false));
}

/**
 * Filament-Zeilen eines Auftrags – ein Teil bzw. eine Farbe je Zeile:
 * { id, name, material, colorHex, colorWish, grams (pro Stück, Modell), supportGrams (pro Stück), spoolId ('' = automatisch), src }
 * Ältere Aufträge ohne Zeilen bekommen eine Zeile aus material/colorHex/gramsPerPiece.
 */
export function orderLines(o) {
  if (o && Array.isArray(o.lines) && o.lines.length) return o.lines;
  if (noPartsSelected(o)) return [];
  if (o && (o.gramsPerPiece || o.material || o.colorHex)) {
    return [{ id: 'l0', name: '', material: o.material || '', colorHex: o.colorHex || '', colorWish: o.colorWish || '', grams: Number(o.gramsPerPiece) || 0, supportGrams: 0, spoolId: '', src: '' }];
  }
  return [];
}

export function lineGrams(l) {
  return (Number(l.grams) || 0) + (Number(l.supportGrams) || 0);
}

export function orderGramsPerPiece(o) {
  return round(orderLines(o).reduce((t, l) => t + lineGrams(l), 0), 1);
}

const colorBucket = (d) => (d < 8 ? 0 : d < 18 ? 1 : 2);

/**
 * Rollen für eine Zeile: Material muss passen, Farbe ähnlich (ΔE < 30; ohne Farbwunsch egal).
 * best = passende Rolle, die reicht – bevorzugt die ähnlichste Farbe, dann die angebrochene mit dem
 * kleinsten Rest, der noch reicht (damit Reste aufgebraucht werden).
 * Reicht keine allein: split = mehrere Rollen gleicher Farbe nacheinander.
 * reserved: {spoolId: g} schon für andere Zeilen eingeplant.
 */
export function recommendSpools(line, needGrams, spools, prints, reserved = {}) {
  const need = Math.max(0, Number(needGrams) || 0);
  const mat = materialBase(line.material);
  const cands = spools
    .filter((s) => !s.archived)
    .filter((s) => !mat || materialBase(s.material) === mat)
    .map((s) => {
      const distance = line.colorHex ? colorDistance(s.colorHex, line.colorHex) : 0;
      const avail = Math.max(0, spoolRemaining(s, prints).remaining - (reserved[s.id] || 0));
      return { spool: s, distance, bucket: colorBucket(distance), avail: round(avail, 1), enough: avail >= need && avail > 0 };
    })
    .filter((x) => x.distance < 30 && x.avail > 0);
  cands.sort((a, b) =>
    (b.enough - a.enough) || (a.bucket - b.bucket) ||
    (a.enough ? a.avail - b.avail : b.avail - a.avail) || (a.distance - b.distance));
  const best = cands.find((c) => c.enough) || null;
  let split = [];
  let missing = 0;
  if (!best && need > 0 && cands.length) {
    const bucket = Math.min(...cands.map((c) => c.bucket));
    let rest = need;
    for (const c of cands.filter((x) => x.bucket === bucket).sort((a, b) => b.avail - a.avail)) {
      if (rest <= 0) break;
      const take = Math.min(rest, c.avail);
      split.push({ spool: c.spool, grams: round(take, 1) });
      rest -= take;
    }
    missing = round(Math.max(0, rest), 1);
  } else if (!best && need > 0) {
    missing = need;
  }
  if (best) split = [{ spool: best.spool, grams: round(need, 1) }];
  return { candidates: cands, best: best ? best.spool : null, split, enough: !!best || (split.length > 0 && missing === 0), missing };
}

/** €/kg einer Rolle, sonst Durchschnitt der Rollen gleichen Materials mit Preis, sonst 20 €/kg */
export function pricePerKgFor(spool, material, spools) {
  if (spool && pricePerGram(spool) > 0) return { value: round(pricePerGram(spool) * 1000, 2), source: 'spool' };
  const mat = materialBase(material || (spool && spool.material));
  const priced = spools.filter((s) => !s.archived && pricePerGram(s) > 0 && (!mat || materialBase(s.material) === mat));
  if (priced.length) return { value: round(priced.reduce((t, s) => t + pricePerGram(s) * 1000, 0) / priced.length, 2), source: 'avg' };
  return { value: 20, source: 'default' };
}

/**
 * Materialplan: je Zeile Bedarf für die offenen Stück, gewählte oder empfohlene Rolle(n), €/kg, Kosten pro Stück.
 * Eine Rolle wird nicht doppelt verplant (reserved über die Zeilen).
 */
export function orderMaterialPlan(o, spools, prints) {
  const open = orderProgress(o, prints).open;
  const reserved = {};
  const rows = orderLines(o).map((line) => {
    const perPiece = lineGrams(line);
    const need = round(perPiece * open, 1);
    const rec = recommendSpools(line, need, spools, prints, reserved);
    const chosen = line.spoolId ? spools.find((s) => s.id === line.spoolId) || null : null;
    const use = chosen ? [{ spool: chosen, grams: need }] : rec.split;
    for (const u of use) reserved[u.spool.id] = (reserved[u.spool.id] || 0) + u.grams;
    const main = chosen || (use[0] && use[0].spool) || null;
    const ppk = pricePerKgFor(main, line.material, spools);
    return {
      line, perPiece, need, rec, chosen, use, spool: main,
      pricePerKg: ppk.value, priceSource: ppk.source,
      costPiece: round(perPiece * ppk.value / 1000, 4),
      enough: chosen ? spoolRemaining(chosen, prints).remaining >= need : rec.enough,
    };
  });
  return { rows, open, gramsPerPiece: round(rows.reduce((t, r) => t + r.perPiece, 0), 1), materialPiece: round(rows.reduce((t, r) => t + r.costPiece, 0), 4) };
}

/**
 * Endpreis eines Auftrags:
 *   Kosten/Stück = Material (je Zeile mit dem €/kg der Rolle) + Druckstunden × Maschinenkosten
 *   Stückpreis   = Kosten/Stück × (1 + Marge), aufgerundet
 *   Gesamt       = Stückpreis × Menge + Arbeitszeit × Stundensatz + Versand/Sonstiges (+ Ausgleich Mindestpreis)
 * Fester Preis (o.priceManual) ersetzt den berechneten Gesamtpreis.
 */
export function orderPrice(o, spools, prints, settings) {
  const p = pricingFor(settings, o);
  const plan = orderMaterialPlan(o, spools, prints);
  const calc = priceCalc({
    materialPiece: plan.materialPiece, hoursPerPiece: o.hoursPerPiece, quantity: o.quantity,
    designHours: o.designHours, extraCost: o.extraCost,
  }, p);
  const manual = !!o.priceManual && Number(o.price) > 0;
  return { p, plan, calc, manual, total: manual ? round(Number(o.price), 2) : calc.total };
}

/** Kunden: nach Namen (ohne Groß/Klein) zusammenführen; leere Felder überschreiben nichts. */
export function upsertCustomer(list, c) {
  const name = String(c.name || '').trim();
  if (!name) return { list, id: '' };
  const out = Array.isArray(list) ? list.slice() : [];
  const i = out.findIndex((x) => String(x.name).trim().toLowerCase() === name.toLowerCase());
  if (i >= 0) {
    const cur = { ...out[i] };
    for (const k of ['contact', 'address']) if (String(c[k] || '').trim()) cur[k] = String(c[k]).trim();
    out[i] = cur;
    return { list: out, id: cur.id };
  }
  const id = uid('k');
  out.push({ id, name, contact: String(c.contact || '').trim(), address: String(c.address || '').trim() });
  out.sort((a, b) => a.name.localeCompare(b.name, 'de'));
  return { list: out, id };
}


// ---------- Filament-Bibliothek aus der Bambu-Cloud (Bambu Studio / Handy) ----------

/** RFID aus Bambu ist nur echt, wenn nicht leer/nur Nullen. */
export function validRfid(r) {
  const x = String(r || '').trim();
  return x.length >= 8 && !/^0+$/.test(x) ? x.toUpperCase() : '';
}

const isExtTray = (n) => Number(n) === 254 || Number(n) === 255;

/** Bambu-Rolle (vom Google-Script, Felder id/typ/name/marke/fid/rfid/farbe/rest/gesamt …) → Felder einer App-Rolle */
export function bambuToSpool(c, settings = {}) {
  const colorHex = normHex(c.farbe || (Array.isArray(c.farben) && c.farben[0]) || '');
  const typ = String(c.typ || '').trim();
  const name = String(c.name || '').trim();
  const material = name && (!typ || name.toUpperCase().includes(typ.toUpperCase())) ? name : (typ || name || 'PLA');
  const gesamt = Number(c.gesamt) > 0 ? Number(c.gesamt) : (settings.defaultNet || 1000);
  const rest = Number.isFinite(Number(c.rest)) && c.rest !== null && c.rest !== '' ? Math.max(0, Math.min(gesamt, Number(c.rest))) : null;
  let ams = null;
  // leer/null darf nicht als 0 (= AMS 1 Slot 1) gelten
  const num = (v) => (v === null || v === undefined || v === '' ? NaN : Number(v));
  const a = num(c.ams), sl = num(c.slot);
  // externe Spule: Bambu meldet Fach 254/255 (ältere Einträge nur als slotId)
  if (c.imDrucker && (isExtTray(a) || isExtTray(sl))) ams = { kind: 'printer' };
  else if (c.imDrucker && Number.isInteger(a) && a >= 0 && a < 16 && Number.isInteger(sl) && sl >= 0 && sl < 4) ams = { kind: 'ams', unit: a + 1, slot: sl + 1 };
  return {
    brand: String(c.marke || '').trim(),
    material,
    colorHex,
    colorName: colorHex ? baseColorName(colorHex) : '',
    netWeight: gesamt,
    remaining: rest,
    cloudId: String(c.id || ''),
    rfid: validRfid(c.rfid),
    bambuId: String(c.fid || '').toUpperCase(),
    note: String(c.notiz || ''),
    ams,
  };
}

function sameMaterial(a, b) {
  const A = fold(a).replace(/[^a-z0-9]/g, ''), B = fold(b).replace(/[^a-z0-9]/g, '');
  return !!A && !!B && (A === B || A.startsWith(B) || B.startsWith(A));
}

/**
 * Verknüpfte Rollen → genaue Cloud-Nummer. Früher gespeicherte sehr große Nummern sind gerundet;
 * sie werden erkannt, wenn genau eine Cloud-Rolle dazu passt.
 */
export function cloudLinks(cloud, spools) {
  const ids = cloud.map((c) => String(c.id));
  const out = new Map();
  for (const s of spools) {
    if (!s.cloudId) continue;
    const id = String(s.cloudId);
    const near = ids.includes(id) ? [id] : ids.filter((x) => String(Number(x)) === id);
    if (near.length === 1) out.set(s.id, near[0]);
  }
  return out;
}

/**
 * Bambu-Bibliothek mit den eigenen Rollen abgleichen.
 * Jede Bambu-Rolle bekommt: how = 'id' (schon verknüpft) | 'rfid' | 'guess' (Vorschlag) | '' (neu), local = App-Rolle.
 */
export function matchBambuSpools(cloud, spools, prints) {
  const used = new Set();
  const live = spools.filter((s) => !s.archived);
  const rows = cloud.map((c) => ({ c, b: bambuToSpool(c), local: null, how: '' }));
  const links = cloudLinks(cloud, live);
  for (const r of rows) {
    const s = live.find((x) => !used.has(x.id) && links.get(x.id) === r.b.cloudId);
    if (s) { r.local = s; r.how = 'id'; used.add(s.id); }
  }
  for (const r of rows) {
    if (r.local || !r.b.rfid) continue;
    const s = live.find((x) => !used.has(x.id) && validRfid(x.rfid) === r.b.rfid);
    if (s) { r.local = s; r.how = 'rfid'; used.add(s.id); }
  }
  for (const r of rows) {
    if (r.local) continue;
    let best = null, bestD = Infinity;
    for (const s of live) {
      if (used.has(s.id) || s.cloudId) continue;
      if (!sameMaterial(s.material, r.b.material) && !sameMaterial(s.material, r.c.typ)) continue;
      if (r.b.brand && s.brand && fold(r.b.brand) !== fold(s.brand)) continue;
      const d = colorDistance(s.colorHex, r.b.colorHex);
      if (d < 12 && d < bestD) { bestD = d; best = s; }
    }
    if (best) { r.local = best; r.how = 'guess'; used.add(best.id); }
  }
  for (const r of rows) {
    r.localRemaining = r.local ? spoolRemaining(r.local, prints).remaining : null;
    r.diff = r.local && r.b.remaining !== null ? round(r.b.remaining - r.localRemaining, 1) : 0;
  }
  return rows;
}

// ---------- In die Bambu-Bibliothek schreiben (anlegen/ändern, nie löschen) ----------

const plain = (s) => fold(s).replace(/[^a-z0-9]/g, '');
const cloudColor = (hex, old) => hex + (/^#[0-9a-f]{8}$/i.test(old || '') ? old.slice(7).toUpperCase() : 'FF');

/**
 * Was würde sich in der Bambu-Bibliothek ändern? cloud = vollständige Liste vom Google-Script.
 * Rückgabe: { updates: [{spool, id, keep, changes: [{key, label, von, zu, body, pre}]}], creates: [{spool, body}], hints: [{spool, text}] }
 */
export function planBambuPush(cloud, spools, prints) {
  const byId = new Map(cloud.map((c) => [String(c.id), c]));
  const live = spools.filter((s) => !s.archived);
  const updates = [], creates = [], hints = [];
  const open = matchBambuSpools(cloud.filter((c) => Number(c.status) !== 2), live, prints);
  const suggested = new Set(open.filter((r) => r.local && r.how !== 'id').map((r) => r.local.id));
  const links = cloudLinks(cloud, live);
  for (const spool of live) {
    const left = Math.round(spoolRemaining(spool, prints).remaining);
    const color = normHex(spool.colorHex);
    const material = String(spool.material || '').trim();
    if (spool.cloudId) {
      const c = byId.get(links.get(spool.id));
      if (!c) { hints.push({ spool, text: 'in Bambu nicht mehr vorhanden – wird nicht neu angelegt' }); continue; }
      spool.cloudId = String(c.id);
      if (Number(c.status) === 2) continue;
      const b = bambuToSpool(c);
      const changes = [];
      if (b.remaining === null || Math.abs(left - b.remaining) >= 1) {
        if (left > b.netWeight) hints.push({ spool, text: `Rest ${left} g ist höher als das Gesamtgewicht in Bambu (${b.netWeight} g) – nicht gesendet` });
        else {
          const last = (spool.weighings || []).slice().sort((x, y) => String(x.date).localeCompare(String(y.date))).pop();
          changes.push({ key: 'weight', label: 'Rest', von: b.remaining === null ? '?' : `${Math.round(b.remaining)} g`, zu: `${left} g`,
            body: { netWeight: left }, pre: !!last && last.source !== 'bambu' && c.art !== 'ams' });
        }
      }
      if (color && color !== b.colorHex && !(Array.isArray(c.farben) && c.farben.length > 1)) {
        const hex = cloudColor(color, c.farbe);
        changes.push({ key: 'color', label: 'Farbe', von: b.colorHex || '?', zu: color, body: { color: hex, colors: [hex], colorType: 2, trayIdName: '' }, pre: false });
      }
      // „PLA“ in der App gegen „PLA Basic“ in Bambu ist keine Änderung – der genauere Name bleibt
      if (material && !plain(b.material).startsWith(plain(material))) {
        changes.push({ key: 'material', label: 'Material', von: b.material, zu: material,
          body: { filamentType: materialBase(material), filamentName: material, ...(spool.bambuId && spool.bambuId !== b.bambuId ? { filamentId: spool.bambuId } : {}) }, pre: false });
      }
      if (spool.brand && b.brand && fold(spool.brand) !== fold(b.brand)) {
        changes.push({ key: 'brand', label: 'Marke', von: b.brand, zu: spool.brand, body: { filamentVendor: spool.brand }, pre: false });
      }
      if (changes.length) updates.push({ spool, id: String(c.id), keep: { filamentName: c.name || c.typ || material }, changes });
      continue;
    }
    if (suggested.has(spool.id)) { hints.push({ spool, text: 'passt zu einer Rolle in Bambu – erst über „Filament-Bibliothek übernehmen“ verknüpfen' }); continue; }
    if (!color || !material) { hints.push({ spool, text: 'ohne Farbe oder Material – kann nicht angelegt werden' }); continue; }
    if (left <= 0) continue;
    const hex = cloudColor(color);
    creates.push({ spool, body: {
      filamentVendor: spool.brand || 'Unbekannt', filamentType: materialBase(material), filamentName: material, filamentId: spool.bambuId || '',
      isSupport: materialBase(material) === 'SUPPORT', color: hex, colorType: 2, colors: [hex], trayIdName: '',
      netWeight: left, totalNetWeight: Math.max(left, Math.round(Number(spool.netWeight) || 1000)),
      ...(spool.note ? { note: String(spool.note).slice(0, 200) } : {}),
    } });
  }
  return { updates, creates, hints };
}

/** Sind die gesendeten Werte wirklich angekommen? Rückgabe: Liste der Abweichungen. */
export function checkBambuPush(cloud, sent) {
  const wrong = [];
  for (const { id, body, title } of sent) {
    const c = cloud.find((x) => String(x.id) === String(id));
    if (!c) { wrong.push(`${title}: in Bambu nicht gefunden`); continue; }
    if (body.netWeight !== undefined && Math.round(Number(c.rest)) !== body.netWeight) wrong.push(`${title}: Rest ${c.rest} statt ${body.netWeight} g`);
    if (body.color !== undefined && normHex(c.farbe) !== normHex(body.color)) wrong.push(`${title}: Farbe ${c.farbe} statt ${body.color}`);
    if (body.filamentName !== undefined && c.name !== body.filamentName) wrong.push(`${title}: Name „${c.name}“ statt „${body.filamentName}“`);
    if (body.filamentVendor !== undefined && c.marke !== body.filamentVendor) wrong.push(`${title}: Marke „${c.marke}“ statt „${body.filamentVendor}“`);
  }
  return wrong;
}

/** Neu aufgetauchte Cloud-Rolle zu einem Anlegen finden, falls die Antwort keine Nummer enthielt. */
export function findNewCloudSpool(beforeIds, cloud, body) {
  const fresh = cloud.filter((c) => !beforeIds.has(String(c.id)) && c.name === body.filamentName && normHex(c.farbe) === normHex(body.color));
  return fresh.length === 1 ? String(fresh[0].id) : '';
}

// ---------- Boxen sortieren ----------

const SORT_MATERIALS = ['PLA', 'PETG', 'TPU', 'ABS', 'ASA'];
const SORT_COLORS = ['Weiß', 'Natur', 'Beige', 'Transparent', 'Gelb', 'Gold', 'Orange', 'Rot', 'Dunkelrot', 'Pink', 'Lila', 'Blau', 'Hellblau', 'Türkis', 'Grün', 'Hellgrün', 'Dunkelgrün', 'Braun', 'Silber', 'Grau', 'Schwarz'];
const rankIn = (list, v) => (list.includes(v) ? list.indexOf(v) : list.length);
export const sortColorName = (s) => (hexToRgb(s.colorHex) ? baseColorName(s.colorHex) : String(s.colorName || ''));

/**
 * Plan: Rollen nach Material, dann Farbe, dann Restmenge (leerste zuerst) auf die Boxplätze verteilen.
 * AMS-/Drucker-Rollen bleiben liegen und bekommen einen Platz für die Rückkehr reserviert; „Sonstiger Ort“ und
 * bei der Inventur als fehlend markierte Rollen werden nicht eingeplant. Ändert nichts, siehe applyBoxSort.
 */
export function planBoxSort(spools, settings, remainingOf) {
  const { boxCount, slotsPerBox } = settings;
  const capacity = boxCount * slotsPerBox;
  const live = spools.filter((s) => !s.archived);
  const kind = (s) => (s.location && s.location.kind) || 'none';
  // „fehlt“ gilt nur, solange die Rolle keinen Platz hat: wer sie wieder einräumt, hat sie gefunden
  // während einer laufenden Inventur zählt „fehlt“ auch, wenn die Rolle noch ihren alten Platz hat
  const since = settings.inventory && settings.inventory.startedAt;
  const missing = live.filter((s) => s.inventoryMissing && (kind(s) === 'none' || (since && s.inventoryAt >= since)));
  let items = live.filter((s) => kind(s) !== 'other' && !missing.includes(s));
  const away = (s) => kind(s) === 'ams' || kind(s) === 'printer';
  const left = (s) => Number(remainingOf(s)) || 0;
  const overflow = [];
  if (items.length > capacity) {
    // zuerst die Reservierungen streichen, dann leere, dann die vollsten (angebrochene gehören in die Trockenbox)
    const drop = new Set(items.slice().sort((a, b) => away(b) - away(a) || (left(b) <= 0) - (left(a) <= 0) || left(b) - left(a) || String(a.id).localeCompare(String(b.id))).slice(0, items.length - capacity));
    overflow.push(...[...drop].filter((s) => !away(s)));
    items = items.filter((s) => !drop.has(s));
  }
  const material = (s) => materialBase(s.material);
  const matRank = (s) => (material(s) ? rankIn(SORT_MATERIALS, material(s)) : 99);
  items.sort((a, b) => matRank(a) - matRank(b) || material(a).localeCompare(material(b))
    || rankIn(SORT_COLORS, sortColorName(a)) - rankIn(SORT_COLORS, sortColorName(b))
    || sortColorName(a).localeCompare(sortColorName(b), 'de') || left(a) - left(b) || String(a.id).localeCompare(String(b.id)));

  const chunk = (list) => Array.from({ length: Math.ceil(list.length / slotsPerBox) }, (_, i) => list.slice(i * slotsPerBox, (i + 1) * slotsPerBox));
  const groups = [...new Set(items.map(material))].map((m) => items.filter((s) => material(s) === m));
  const ownBoxes = groups.reduce((n, g) => n + Math.ceil(g.length / slotsPerBox), 0) <= boxCount;
  const chunks = ownBoxes ? groups.flatMap(chunk) : chunk(items);

  // jeder Inhalt kommt in die Box, in der schon die meisten seiner Rollen liegen (wenig umräumen)
  const inBox = (s, b) => kind(s) === 'box' && Number(s.location.box) === b;
  const free = Array.from({ length: boxCount }, (_, i) => i + 1);
  const pairs = chunks.flatMap((c, i) => free.map((b) => ({ i, b, n: c.filter((s) => inBox(s, b)).length })))
    .filter((x) => x.n).sort((x, y) => y.n - x.n || x.i - y.i || x.b - y.b);
  const boxOf = [];
  for (const { i, b } of pairs) if (boxOf[i] == null && free.includes(b)) { boxOf[i] = b; free.splice(free.indexOf(b), 1); }
  chunks.forEach((c, i) => { if (boxOf[i] == null) boxOf[i] = free.shift(); });

  const boxes = [];
  const target = new Map();
  chunks.forEach((c, i) => {
    const b = boxOf[i];
    // auch innerhalb der Box in Sortierfolge, ab Platz 1
    const slots = Array.from({ length: slotsPerBox }, (_, k) => c[k] || null);
    slots.forEach((s, k) => s && target.set(s.id, { kind: 'box', box: b, slot: k + 1 }));
    boxes.push({ box: b, slots: slots.map((s) => s && { spool: s, reserved: away(s) }) });
  });
  boxes.sort((a, b) => a.box - b.box);

  const changes = live.map((s) => {
    const to = target.get(s.id) || null;
    if (away(s)) return { spool: s, location: s.location, homeLocation: to };
    if (kind(s) === 'other') return { spool: s, location: s.location, homeLocation: null };
    return { spool: s, location: to || { kind: 'none' }, homeLocation: null };
  });
  const moves = changes.filter((c) => !away(c.spool) && kind(c.spool) !== 'other' && !sameLocation(c.spool.location, c.location) && !(kind(c.spool) === 'none' && c.location.kind === 'none'))
    .map((c) => ({ spool: c.spool, from: c.spool.location, to: c.location }));
  return { boxes, moves, overflow, missing, changes };
}

export function applyBoxSort(plan) {
  for (const c of plan.changes) {
    c.spool.location = c.location;
    c.spool.homeLocation = c.homeLocation;
    if (c.location && c.location.kind === 'box') c.spool.inventoryMissing = false;
  }
}

// ---------- AMS automatisch übernehmen ----------

const slotKey = (loc) => (loc.kind === 'printer' ? 'ext' : `${loc.unit || 1}:${loc.slot}`);
const inPrinterLoc = (s) => !!s.location && (s.location.kind === 'ams' || s.location.kind === 'printer');
const changedAt = (c) => Number(c.geaendert) || Date.parse(c.geaendert) || 0;

/**
 * AMS-Belegung aus der Bambu-Bibliothek mit dem letzten gelesenen Stand vergleichen.
 * Nur Änderungen werden übernommen, damit von Hand Umgeräumtes nicht zurückspringt.
 * Sicher erkannt wird eine Rolle nur über die Verknüpfung oder ihren RFID-Chip.
 */
export function planAmsSync(cloud, spools, settings, snapshot = {}) {
  const live = spools.filter((s) => !s.archived);
  const byId = new Map();
  for (const c of cloud) if (Number(c.status) !== 2 && !byId.has(String(c.id))) byId.set(String(c.id), c);
  const rows = [...byId.values()].map((c) => ({ c, b: bambuToSpool(c) }));
  const links = cloudLinks([...byId.values()], live);
  const claims = new Map();
  for (const r of rows) {
    if (!r.b.ams || (r.b.ams.kind === 'ams' && r.b.ams.unit > (Number(settings.amsUnits) || 0))) continue;
    const key = slotKey(r.b.ams);
    claims.set(key, [...(claims.get(key) || []), r]);
  }
  const find = (r) => {
    const linked = live.find((s) => links.get(s.id) === r.b.cloudId);
    if (linked) return linked;
    const same = r.b.rfid ? live.filter((s) => validRfid(s.rfid) === r.b.rfid) : [];
    return same.length === 1 ? same[0] : null;
  };
  const next = { ...snapshot };
  const moves = [], removals = [], unknown = [], seen = [];
  const claimed = new Set();
  for (const [key, list] of claims) {
    list.sort((a, b) => changedAt(b.c) - changedAt(a.c));
    // zwei gleich aktuelle Einträge für einen Slot: nicht raten
    if (list.length > 1 && changedAt(list[0].c) === changedAt(list[1].c)) continue;
    const r = list[0];
    claimed.add(r.b.cloudId);
    const s = find(r);
    if (!s) unknown.push({ cloudId: r.b.cloudId, loc: r.b.ams, title: spoolTitle(r.b), colorHex: r.b.colorHex });
    else seen.push({ spoolId: s.id, loc: r.b.ams });
    if (snapshot[key] === r.b.cloudId) continue;
    // der Slot ist neu belegt: die vorher gemeldete Rolle ist raus, auch wenn die neue unbekannt ist
    const before = snapshot[key] && rows.find((x) => x.b.cloudId === snapshot[key]);
    const old = before && find(before);
    if (old && old !== s && inPrinterLoc(old) && slotKey(old.location) === key) removals.push(old.id);
    next[key] = r.b.cloudId;
    if (s) moves.push({ spoolId: s.id, loc: r.b.ams, cloudId: r.b.cloudId, rfid: r.b.rfid });
  }
  for (const [key, id] of Object.entries(snapshot)) {
    if (claims.has(key)) continue;
    const r = rows.find((x) => x.b.cloudId === id);
    if (!r) continue; // Eintrag fehlt in der Liste: kein Beweis, dass die Rolle raus ist
    delete next[key];
    if (claimed.has(id) || r.b.ams) continue;
    const s = find(r);
    if (s && inPrinterLoc(s) && slotKey(s.location) === key) removals.push(s.id);
  }
  // verknüpfte Rollen, die laut Bambu nicht im Drucker sind
  const out = rows.filter((r) => !r.b.ams).map(find).filter((s) => s && !seen.some((x) => x.spoolId === s.id)).map((s) => s.id);
  return { moves, removals, unknown, seen, out, snapshot: next };
}

/** Wo weicht die App (noch) von dem ab, was Bambu meldet? */
export function amsDiff({ seen = [], out = [] }, spools) {
  const get = (id) => spools.find((s) => s.id === id && !s.archived);
  const moves = seen.filter((m) => get(m.spoolId) && !sameLocation(get(m.spoolId).location, m.loc));
  // die externe Spule hat keinen Chip-Leser: dass Bambu nichts meldet, beweist nichts
  const removals = out.filter((id) => get(id) && get(id).location && get(id).location.kind === 'ams');
  return { moves, removals };
}

/**
 * Rollen in AMS-Slots legen bzw. herausnehmen (verändert die Rollen).
 * Erst alle Beteiligten wegnehmen, dann setzen – so funktioniert auch ein Tausch.
 * Gibt die tatsächlich geänderten Rollen zurück.
 */
export function applyAms(spools, settings, moves, removals = []) {
  const get = (id) => spools.find((s) => s.id === id);
  const before = new Map(spools.map((s) => [s.id, s.location]));
  const lift = (s) => {
    if (s.location && s.location.kind === 'box') s.homeLocation = s.location;
    s.location = { kind: 'none' };
  };
  const goHome = (s, from) => {
    const home = s.homeLocation && !occupant(s.homeLocation, spools, s.id) ? s.homeLocation : null;
    const box = from && from.kind === 'box' && !occupant(from, spools, s.id) ? from : null;
    s.location = home || box || firstFreeSlot(spools, settings, s.id) || { kind: 'none' };
  };
  const todo = moves.map((m) => ({ s: get(m.spoolId), loc: m.loc }))
    .filter((m) => m.s && !sameLocation(m.s.location, m.loc));
  const out = removals.map(get).filter(Boolean);
  for (const s of out) lift(s);
  for (const m of todo) lift(m.s);
  const pushed = [];
  for (const m of todo) {
    // früher konnten mehrere Rollen „am Drucker“ liegen: alle räumen
    for (let occ = occupant(m.loc, spools, m.s.id); occ; occ = occupant(m.loc, spools, m.s.id)) { lift(occ); pushed.push([occ, before.get(m.s.id)]); }
    m.s.location = { ...m.loc };
    m.s.inventoryMissing = false;
  }
  // Verdrängte Rollen: eigener Platz, sonst der Box-Platz der neuen Rolle, sonst irgendein freier
  for (const [s, from] of [...out.map((s) => [s, null]), ...pushed]) {
    if (!todo.some((m) => m.s === s)) goHome(s, from);
  }
  const changed = spools.filter((s) => JSON.stringify(before.get(s.id)) !== JSON.stringify(s.location));
  // gelernte Plätze gelten ab dem Druck, nicht ab jetzt
  const at = moves.map((m) => m.at).filter(Boolean).sort().pop();
  if (at) for (const s of changed) { s.locKey = JSON.stringify(s.location); s.locAt = at; }
  return changed;
}

/** Merkt je Rolle, seit wann sie an ihrem Platz liegt (vor jedem Speichern aufrufen). */
export function stampLocations(spools, at) {
  for (const s of spools) {
    const key = JSON.stringify(s.location || null);
    if (s.locKey !== key) { s.locKey = key; s.locAt = at; }
  }
}

/**
 * Aus gebuchten Drucken lernen, welche Rolle in welchem Slot steckt (nur Handy, ohne Bambu-Bibliothek).
 * Ein Druck zählt nicht, wenn die Rolle oder der Slot seitdem verändert wurde.
 */
export function learnAms(prints, spools, settings) {
  const moves = new Map();
  for (const p of [...prints].sort((a, b) => String(a.date).localeCompare(String(b.date)))) {
    const date = String(p.date);
    for (const f of p.filaments || []) {
      const n = f.amsSlot;
      if (n === null || n === undefined || !f.spoolId || (!isExtTray(n) && n >= (Number(settings.amsUnits) || 0) * 4)) continue;
      const roll = spools.find((s) => s.id === f.spoolId && !s.archived);
      if (!roll || String(roll.locAt || '') > date) continue;
      const loc = isExtTray(n) ? { kind: 'printer' } : { kind: 'ams', unit: Math.floor(n / 4) + 1, slot: (n % 4) + 1 };
      const occ = occupant(loc, spools, roll.id);
      if (occ && String(occ.locAt || '') > date) continue;
      for (const [k, m] of moves) if (m.spoolId === roll.id) moves.delete(k);
      moves.set(slotKey(loc), { spoolId: roll.id, loc, at: date });
    }
  }
  return [...moves.values()];
}

/** Braucht die vorgeschlagene Rolle eine Bestätigung? (kein Treffer im AMS-Slot, aber mehrere passen) */
export function unsureSpool(filament, spools, prints) {
  const fits = rankSpools(filament, spools, prints).filter((x) => x.materialMatch && x.distance <= 25);
  return fits.length >= 2 && !fits.some((x) => x.slotHit);
}

// ---------- Doppelt gebuchte Drucke ----------

const printGrams = (p) => (p.filaments || []).reduce((t, f) => t + (Number(f.grams) || 0), 0);

/**
 * Derselbe Cloud-Druck auf zwei Geräten gebucht (gleiche Druck-Nummer).
 * Behalten wird immer die kleinste id (auf allen Geräten dieselbe); Auftrag und Rollen, die nur an der
 * Kopie hängen, werden übernommen. Verändert die Behaltenen und gibt die überzähligen Einträge zurück.
 */
export function mergeDuplicatePrints(prints) {
  const groups = new Map();
  for (const p of prints) {
    if (!/^cloud:\d+$/.test(String(p.fingerprint || ''))) continue;
    groups.set(p.fingerprint, [...(groups.get(p.fingerprint) || []), p]);
  }
  const out = [];
  for (const list of groups.values()) {
    const [keep, ...rest] = list.sort((a, b) => String(a.id).localeCompare(String(b.id)));
    for (const p of rest) {
      if (!keep.orderId && p.orderId) { keep.orderId = p.orderId; keep.pieces = p.pieces; }
      (keep.filaments || []).forEach((f, i) => { if (!f.spoolId && p.filaments && p.filaments[i]) f.spoolId = p.filaments[i].spoolId || ''; });
      out.push(p);
    }
  }
  return out;
}

/**
 * Wurde dieser Cloud-Druck vermutlich schon von Hand oder per Datei eingetragen?
 * Gleiches Material, fast gleiche Gramm, höchstens 3 Tage Abstand. Andere Cloud-Drucke zählen nicht
 * (Serien sind normal), und jeder Eintrag kann nur für einen Cloud-Druck stehen (cloudRef).
 */
export function likelyBooked(draft, prints, used = new Set()) {
  const g = printGrams(draft), t = Date.parse(draft.date);
  if (!(g > 0)) return null;
  const mats = (p) => (p.filaments || []).map((f) => materialBase(f.type)).filter(Boolean).sort().join();
  const gap = (p) => Math.abs(printGrams(p) - g) * 1e12 + Math.abs(Date.parse(p.date) - t);
  return prints.filter((p) => !used.has(p.id) && !p.cloudRef && !String(p.fingerprint || '').startsWith('cloud:')
    && Math.abs(printGrams(p) - g) <= Math.max(0.6, g * 0.03) && Math.abs(Date.parse(p.date) - t) <= 3 * 86400000
    && (!mats(p) || !mats(draft) || mats(p) === mats(draft))).sort((a, b) => gap(a) - gap(b))[0] || null;
}
