// Liest Dateien (File/Blob) und liefert Druck-Entwürfe für den Import-Dialog.
import { listZip, bytesToText } from './zip.js';
import { parseSliceInfo, printsFrom3mf, parseGcode, parseCloudTasks } from './logic.js';
import { parseSTL, parseOBJ, stats3mf, parseModelSettings } from './mesh.js';

const GCODE_CHUNK = 512 * 1024;

function fileDate(file) {
  const t = file.lastModified || Date.now();
  return new Date(t).toISOString();
}

export async function parseFile(file) {
  const name = file.name || 'Datei';
  const lower = name.toLowerCase();

  if (lower.endsWith('.json')) {
    const prints = parseCloudTasks(await file.text());
    if (!prints.length) throw new Error('Keine Drucke in der JSON-Datei gefunden');
    return { prints, thumbs: {} };
  }

  if (lower.endsWith('.3mf')) {
    const zip = await listZip(file);
    if (!zip.has('Metadata/slice_info.config')) {
      throw new Error(
        'Diese 3MF ist nicht gesliced. In Bambu Studio erst „Slicen“ und dann ' +
        '„Datei → Exportieren → Geslicte Datei exportieren“ (.gcode.3mf) verwenden.',
      );
    }
    const plates = parseSliceInfo(bytesToText(await zip.read('Metadata/slice_info.config')));
    const prints = printsFrom3mf(name, plates, fileDate(file));
    if (!prints.length) throw new Error('Kein Filamentverbrauch in der Datei gefunden');
    const thumbs = {};
    for (const p of prints) {
      for (const cand of [`Metadata/plate_${p.plate}.png`, `Metadata/plate_${p.plate}_small.png`, `Metadata/top_${p.plate}.png`]) {
        if (zip.has(cand)) {
          thumbs[p.fingerprint] = new Blob([await zip.read(cand)], { type: 'image/png' });
          break;
        }
      }
    }
    return { prints, thumbs };
  }

  if (lower.endsWith('.gcode')) {
    const head = await file.slice(0, GCODE_CHUNK).text();
    const tail = file.size > GCODE_CHUNK ? await file.slice(Math.max(GCODE_CHUNK, file.size - GCODE_CHUNK)).text() : '';
    const prints = parseGcode(head + '\n' + tail, name, fileDate(file));
    if (!prints.length) throw new Error('Kein Filamentverbrauch im G-Code gefunden');
    return { prints, thumbs: {} };
  }

  throw new Error('Dateityp nicht unterstützt (erlaubt: .gcode.3mf, .3mf, .gcode, .json)');
}

// ---------- 3D-Modell eines Auftrags (STL / OBJ / 3MF) ----------
const MAX_MODEL = 300 * 1024 * 1024;

/**
 * Liest ein 3D-Modell. Rückgabe:
 *  { kind: 'mesh', stats }                 – Geometrie, Filament wird geschätzt
 *  { kind: 'sliced', plates, stats? }      – geslicte 3MF: exakte Gramm aus Bambu Studio
 */
export async function analyzeModelFile(file) {
  const name = (file.name || '').toLowerCase();
  if (file.size > MAX_MODEL) throw new Error('Datei zu groß (über 300 MB)');
  if (name.endsWith('.stl')) return { kind: 'mesh', stats: parseSTL(new Uint8Array(await file.arrayBuffer())) };
  if (name.endsWith('.obj')) return { kind: 'mesh', stats: parseOBJ(await file.text()) };
  if (name.endsWith('.3mf')) {
    const zip = await listZip(file);
    let stats = null;
    const models = new Map();
    for (const e of zip.entries) {
      if (/\.model$/i.test(e.name)) models.set(e.name, bytesToText(await zip.read(e.name)));
    }
    if (models.size) {
      try { stats = stats3mf(models); } catch { stats = null; }
    }
    // Bambu-Projekt: echte Teilenamen und Druckplatten
    if (stats && stats.parts && zip.has('Metadata/model_settings.config')) {
      try {
        const ms = parseModelSettings(bytesToText(await zip.read('Metadata/model_settings.config')));
        for (const p of stats.parts) {
          if (ms.names.has(p.objectid)) p.name = ms.names.get(p.objectid);
          if (ms.plates.has(p.objectid)) p.plate = ms.plates.get(p.objectid);
        }
      } catch { /* ohne Namen weiter */ }
    }
    if (zip.has('Metadata/slice_info.config')) {
      const plates = parseSliceInfo(bytesToText(await zip.read('Metadata/slice_info.config'))).filter((p) => p.filaments.length);
      if (plates.length) return { kind: 'sliced', plates, stats };
    }
    if (!stats) throw new Error('Kein 3D-Modell in der 3MF-Datei gefunden');
    return { kind: 'mesh', stats };
  }
  throw new Error('Bitte eine STL-, OBJ- oder 3MF-Datei wählen');
}

const KNOWN_EXT = /\.(stl|obj|3mf|gcode|json|jpe?g|png|gif|webp|heic|pdf)$/i;

/**
 * Manche Android-Apps (Messenger, Cloud-Speicher, Downloads) liefern Dateien ohne oder mit falscher Endung.
 * Erkennt STL/OBJ/3MF/G-Code am Inhalt und gibt den Dateinamen mit passender Endung zurück.
 */
export async function sniffName(file) {
  const name = String(file.name || 'Datei');
  if (KNOWN_EXT.test(name) || /^image\//.test(file.type || '') || !file.size) return name;
  const base = name.replace(/\.(bin|dat|tmp|octet-stream)$/i, '');
  const head = new Uint8Array(await file.slice(0, 4096).arrayBuffer());
  // ZIP → 3MF (geslict: .gcode.3mf)
  if (head[0] === 0x50 && head[1] === 0x4b && head[2] === 0x03 && head[3] === 0x04) {
    try {
      const zip = await listZip(file);
      if (zip.entries.some((e) => /^3D\/.*\.model$/i.test(e.name))) return base + (zip.has('Metadata/slice_info.config') ? '.gcode.3mf' : '.3mf');
      if (zip.has('Metadata/slice_info.config')) return base + '.gcode.3mf';
    } catch { /* kein gültiges ZIP */ }
    return name;
  }
  // Binär-STL: 80 Byte Kopf + Dreiecksanzahl, Größe passt genau
  if (file.size >= 134) {
    const n = new DataView(head.buffer, head.byteOffset, head.byteLength).getUint32(80, true);
    if (n > 0 && 84 + n * 50 === file.size) return base + '.stl';
  }
  const text = bytesToText(head);
  if (/^\s*solid\b/i.test(text) && /\bfacet\s+normal\b/i.test(text)) return base + '.stl';
  if ((text.match(/^v\s+-?[\d.]+\s+-?[\d.]+\s+-?[\d.]+/gm) || []).length >= 3) return base + '.obj';
  if (/^;\s*(generated by|HEADER_BLOCK_START|FLAVOR)/im.test(text) || /^G[01]\s+[XYZEF]/m.test(text)) return base + '.gcode';
  return name;
}

/** Datei mit erkannter Endung (gleicher Inhalt). */
export async function withSniffedName(file) {
  const n = await sniffName(file).catch(() => file.name);
  return n === file.name ? file : new File([file], n, { type: file.type, lastModified: file.lastModified });
}

/**
 * ZIP-Downloads (Printables, Thingiverse, „alle Dateien“) auspacken: liefert die 3D-Dateien darin als einzelne Dateien.
 * Mehr als max Modelle: das Ergebnis trägt in .skipped, wie viele fehlen.
 * Keine ZIP / kein 3D-Inhalt → [file] unverändert. 3MF-Dateien sind selbst ZIPs und werden nicht ausgepackt.
 */
export async function expandZip(file, max = 60) {
  const name = String(file.name || '');
  if (/\.3mf$/i.test(name) || /^image\//.test(file.type || '')) return [file];
  const head = new Uint8Array(await file.slice(0, 4).arrayBuffer());
  if (!(head[0] === 0x50 && head[1] === 0x4b && head[2] === 0x03 && head[3] === 0x04)) return [file];
  let zip;
  try { zip = await listZip(file); } catch { return [file]; }
  // selbst ein 3MF ohne Endung?
  if (zip.entries.some((e) => /^3D\/.*\.model$/i.test(e.name))) return [file];
  const models = zip.entries.filter((e) => /\.(stl|obj|3mf)$/i.test(e.name) && !/(^|\/)(__MACOSX|\.)/.test(e.name));
  if (!models.length) return [file];
  const out = [];
  for (const e of models.slice(0, max)) {
    const bytes = await zip.read(e.name);
    out.push(new File([bytes], e.name.split('/').pop(), { type: 'application/octet-stream', lastModified: file.lastModified || Date.now() }));
  }
  if (models.length > max) out.skipped = models.length - max;
  return out;
}
