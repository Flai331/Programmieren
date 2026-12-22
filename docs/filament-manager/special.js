// Spezialfilament (z. B. aufschäumendes TPU): Temperatur ↔ Härte, ohne KI aus Hersteller-Seiten ausgelesen.

// Werte aus den Siraya-Handbüchern (siraya.tech, geprüft am 22.12.2026); Temperatur-Spannen der Tabelle gemittelt
const SIRAYA = { temp: '230–270', bed: '30–45', speed: '30–60', fan: '100 %', dry: '4–6 h bei 70–80 °C', hint: 'Retraction (Rückzug) ausschalten, immer trocken lagern' };
export const PRESETS = [
  {
    id: 'siraya-tpu-air', ...SIRAYA,
    label: 'Siraya Tech Flex TPU Air (65A–82A)',
    brand: /siraya/i, material: /tpu\s*-?\s*air/i, not: /95\s*a/i,
    url: 'https://siraya.tech/pages/siraya-tech-tpu-air-user-manual',
    table: [{ temp: 235, shore: 85, flow: 88 }, { temp: 250, shore: 75, flow: 68 }, { temp: 260, shore: 70, flow: 58 }, { temp: 270, shore: 65, flow: 53 }],
    source: 'Siraya-Handbuch Flex TPU Air',
  },
  {
    id: 'siraya-tpu-air-95a', ...SIRAYA,
    label: 'Siraya Tech Flex TPU Air 95A',
    brand: /siraya/i, material: /tpu\s*-?\s*air.*95\s*a/i,
    url: 'https://siraya.tech/pages/flex-tpu-air-95a-user-manual',
    table: [{ temp: 235, shore: 90, flow: 88 }, { temp: 250, shore: 83, flow: 65 }, { temp: 260, shore: 78, flow: 53 }, { temp: 270, shore: 75, flow: 53 }],
    source: 'Siraya-Handbuch Flex TPU Air 95A',
  },
];

export const presetById = (id) => PRESETS.find((p) => p.id === id) || null;

export function guessPreset(brand, material) {
  const m = String(material || '');
  return PRESETS.find((p) => p.brand.test(String(brand || '')) && p.material.test(m) && !(p.not && p.not.test(m))) || null;
}

const clean = (rows) => (rows || [])
  .map((r) => ({ temp: Number(r.temp), shore: Number(r.shore), flow: Number(r.flow) || 0 }))
  .filter((r) => r.temp >= 150 && r.temp <= 350 && r.shore >= 30 && r.shore <= 100)
  .sort((a, b) => a.temp - b.temp);

/**
 * Passende Düsentemperatur (und Flussrate) zur gewünschten Shore-Härte, linear zwischen den Tabellenwerten.
 * Außerhalb der Tabelle: nächster Randwert mit clamped = 'weicher' | 'härter' (so ist der Wunsch).
 */
export function tempForShore(table, shore) {
  const t = clean(table);
  const s = Number(shore);
  if (!t.length || !(s > 0)) return null;
  const min = t.reduce((a, b) => (b.shore < a.shore ? b : a));
  const max = t.reduce((a, b) => (b.shore > a.shore ? b : a));
  const out = (r, extra) => ({ temp: Math.round(r.temp), shore: Math.round(r.shore), flow: r.flow ? Math.round(r.flow) : 0, ...extra });
  if (s < min.shore) return out(min, { clamped: 'weicher' });
  if (s > max.shore) return out(max, { clamped: 'härter' });
  for (let i = 0; i < t.length - 1; i++) {
    const a = t[i], b = t[i + 1];
    if ((s - a.shore) * (s - b.shore) > 0) continue;
    const f = a.shore === b.shore ? 0 : (s - a.shore) / (b.shore - a.shore);
    // Flussrate nur, wenn beide Nachbarn eine haben
    const flow = a.flow && b.flow ? a.flow + (b.flow - a.flow) * f : f === 0 ? a.flow : f === 1 ? b.flow : 0;
    return out({ temp: a.temp + (b.temp - a.temp) * f, shore: s, flow }, {});
  }
  return out(t[0], {});
}

/** Tabelle als Text zum Bearbeiten: eine Zeile „Temperatur; Härte; Fluss %“. */
export const tableToText = (table) => clean(table).map((r) => `${r.temp}; ${r.shore}A${r.flow ? `; ${r.flow}%` : ''}`).join('\n');

export function textToTable(text) {
  return clean(String(text || '').split('\n').map((line) => {
    const c = line.split(/[;|\t]/).map((x) => x.trim()).filter(Boolean);
    return { temp: num(c[0]), shore: num(c[1]), flow: num(c[2]) };
  }));
}

// „230–240 °C“ → 235, „~75A“ → 75, „65-70%“ → 68
function num(s) {
  const m = String(s || '').replace(/,/g, '.').match(/(\d+(?:\.\d+)?)(?:\s*(?:°\s*[CF]|A|%)?\s*(?:-|–|—|to|bis)\s*(\d+(?:\.\d+)?))?/i);
  if (!m) return 0;
  return Math.round(m[2] ? (Number(m[1]) + Number(m[2])) / 2 : Number(m[1]));
}

const decode = (s) => s.replace(/&nbsp;/g, ' ').replace(/&deg;/g, '°').replace(/&ndash;|&#8211;/g, '–').replace(/&mdash;|&#8212;/g, '—')
  .replace(/&amp;/g, '&').replace(/&#(\d+);/g, (_, n) => String.fromCharCode(Number(n)));
// HTML: Zeilenumbrüche aus dem Quelltext sind egal, eine Tabellenzeile ist eine Textzeile. Kopierter Text bleibt, wie er ist.
const textOf = (input) => {
  let h = String(input);
  if (/<[a-z!\/]/i.test(h)) {
    h = h.replace(/\s+/g, ' ').replace(/<tr\b[\s\S]*?<\/tr>/gi, (row) => `\n${row.replace(/<[^>]+>/g, ' ')}\n`).replace(/<br\s*\/?>|<\/(p|div|li|h\d)>/gi, '\n');
  }
  return decode(h.replace(/<[^>]+>/g, ' ')).replace(/[ \t ]+/g, ' ');
};

const RE_TEMP = /nozzle|temp|düse/i;
const RE_SHORE = /shore|hardness|härte/i;
const RE_FLOW = /flow|fluss|extrusion multiplier/i;

function fromTable(html) {
  const rows = [...html.matchAll(/<tr\b[\s\S]*?<\/tr>/gi)].map((m) => [...m[0].matchAll(/<t[hd]\b[^>]*>([\s\S]*?)<\/t[hd]>/gi)].map((c) => textOf(c[1]).trim()));
  if (rows.length < 2) return [];
  // Kopfzeile nennt die Spalten – oder die erste Spalte die Zeilen (gedrehte Tabelle)
  let grid = rows;
  // Temperatur und Härte müssen in verschiedenen Zellen stehen (ein Satz mit beiden Wörtern ist keine Überschrift)
  const headerAt = (g) => g.findIndex((r) => r.some((c) => RE_TEMP.test(c) && !RE_SHORE.test(c)) && r.some((c) => RE_SHORE.test(c)));
  let h = headerAt(grid);
  if (h < 0) {
    const width = Math.max(...rows.map((r) => r.length));
    grid = Array.from({ length: width }, (_, i) => rows.map((r) => r[i] || ''));
    h = headerAt(grid);
  }
  if (h < 0) return [];
  const head = grid[h];
  const ti = head.findIndex((c) => RE_TEMP.test(c) && !RE_SHORE.test(c));
  const si = head.findIndex((c) => RE_SHORE.test(c));
  const fi = head.findIndex((c) => RE_FLOW.test(c));
  if (ti < 0 || si < 0) return [];
  return clean(grid.slice(h + 1).map((r) => ({ temp: num(r[ti]), shore: num(r[si]), flow: fi >= 0 ? num(r[fi]) : 0 })));
}

const range = (text, re) => {
  const m = text.match(re);
  return m ? `${m[1]}–${m[2]}` : '';
};

/**
 * Hersteller-Seite (HTML oder kopierter Text) auslesen.
 * Rückgabe: { table, temp, bed, speed, dry, links: [{url, label}] } – leere Felder = nicht gefunden.
 */
export function parsePage(html, baseUrl = '', material = '') {
  const src = String(html || '').replace(/<(script|style|noscript|svg)\b[\s\S]*?<\/\1>/gi, ' ');
  let table = [];
  for (const m of src.matchAll(/<table\b[\s\S]*?<\/table>/gi)) {
    const t = fromTable(m[0]);
    if (t.length > table.length) table = t;
  }
  const text = textOf(src);
  if (table.length < 2) {
    // Fließtext: Zeilen mit genau einer Temperatur und einer Härte („260 °C … 70A“)
    const found = new Map();
    for (const line of text.split('\n')) {
      const t = [...line.matchAll(/(\d{3})\s*°?\s*C\b/g)];
      const s = [...line.matchAll(/(?<![\d.])(\d{2})\s*A\b/g)];
      if (t.length === 1 && s.length === 1 && !found.has(t[0][1])) found.set(t[0][1], { temp: Number(t[0][1]), shore: Number(s[0][1]), flow: num((line.match(/(\d{2,3}(?:\s*[-–]\s*\d{2,3})?)\s*%/) || [])[1]) });
    }
    const lines = clean([...found.values()]);
    if (lines.length > table.length) table = lines;
  }
  const dash = '\\s*(?:°\\s*C)?\\s*(?:-|–|—|to|bis|~)\\s*';
  const dry = text.match(/dry(?:ing)?[^\n]{0,80}?(\d{2}(?:(?:\s*°\s*C)?\s*[-–]\s*\d{2})?)\s*°\s*C[^\d]{0,40}?(\d{1,2}(?:\s*[-–]\s*\d{1,2})?)\s*(?:h\b|hours?)/i);
  const fan = text.match(/(?:cooling fan|fan speed|fan)\b[^\n\d]{0,20}(\d{1,3}(?:\s*[-–]\s*\d{1,3})?)\s*%/i);
  const links = [];
  for (const m of src.matchAll(/<a\b[^>]*href="([^"#]+)"[^>]*>([\s\S]*?)<\/a>/gi)) {
    if (!/manual|setting|guide|tpu|tds|data-?sheet/i.test(m[1] + ' ' + m[2])) continue;
    let url;
    try { url = new URL(decode(m[1]), baseUrl || undefined).href; } catch { continue; }
    if (!/^https?:/.test(url) || links.some((l) => l.url === url)) continue;
    links.push({ url, label: textOf(m[2]).trim().slice(0, 70) || url.split('/').pop() });
  }
  // zum Material passende Handbücher zuerst (Support-Seiten haben Dutzende Links)
  const words = String(material).toLowerCase().match(/[a-z0-9]{2,}/g) || [];
  const score = (l) => {
    const hay = `${l.url.split('/').pop()} ${l.label}`.toLowerCase();
    return words.filter((w) => hay.includes(w)).length * 3 + (/manual|setting/.test(hay) ? 1 : 0);
  };
  links.sort((a, b) => score(b) - score(a));
  return {
    table,
    temp: range(text, new RegExp(`(?:nozzle|print(?:ing)? temp|temperature)[^\\n\\d]{0,40}(\\d{3})${dash}(\\d{3})`, 'i')),
    bed: range(text, new RegExp(`bed[^\\n\\d]{0,40}(\\d{2,3})${dash}(\\d{2,3})`, 'i')),
    speed: range(text, /(\d{2,3})\s*(?:-|–|—|to|bis|~)\s*(\d{2,3})\s*mm\s*\/\s*s/i),
    dry: dry ? `${dry[2]} h bei ${dry[1].replace(/\s*°\s*C/g, '')} °C` : '',
    fan: fan ? `${fan[1]} %` : '',
    links: links.slice(0, 12),
  };
}
