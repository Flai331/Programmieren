// Macht aus docs/BeeBrain-Gerätetest.md die Datei, die die Test-App liest.
//
// Die Quelle bleibt das Markdown — dort wird geschrieben, hier wird nur
// übersetzt. Nach jeder Änderung am Prüfdokument:
//
//     node docs/pruefliste-json.mjs
//
// Die Auszeichnung mit ** bleibt stehen: Der Bildschirm baut daraus die
// Fettschrift. Backticks werden zu « » — in der App gibt es keine
// Schreibmaschinenschrift, aber was in Backticks stand, ist wörtlich zu
// tippen, und das muss man sehen.

import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { bildschirmJeZeile } from './pruefliste-ziele.mjs';

const hier = dirname(fileURLToPath(import.meta.url));
const wurzel = dirname(hier);
const quelle = join(hier, 'BeeBrain-Gerätetest.md');
const ziel = join(
  wurzel,
  'Rechnungsgenerator Imkerei/rechnungsgenerator_app/assets/pruefliste.json',
);

// Wo ein Abschnitt anfängt. Der Schlüssel ist der aus
// lib/models/screen_registry.dart.
//
// Das ist der **Rückfall**: Er gilt für jede Zeile, die in
// pruefliste-ziele.mjs kein eigenes Ziel hat.
const bildschirmJeAbschnitt = {
  'Die App auf den neuesten Stand bringen': 'mehr',
  'Wo was steht — die App nach deiner Ordnung': 'mehr',
  'Den Betrieb eintragen': 'firmendaten',
  'Die fünf Bienenstände': 'staende',
  'Orte, Artikel, Lager, Kunden': 'orte',
  'Februar / März — Die Völker kommen': 'voelker',
  'Das Wanderbuch': 'wanderbuch',
  'Dasselbe Volk wiederfinden — Schild, Code, Chip': 'scannen',
  'März / April — Auswinterung, Wabentausch, Schiede': 'voelker',
  'April / Mai — Honigraum, Drohnenrahmen, Blühkalender': 'voelker',
  'Mai / Juni — Schwarmkontrolle, Ableger, Königinnen, Schwärme': 'voelker',
  'Juni — Die Frühtracht ernten': 'honiglager',
  'Juli / August — Behandeln, Sommertracht, verkaufen': 'voelker',
  'August / September — Einfüttern': 'futter',
  'Oktober / November — Wintervorbereitung und Inventur': 'lager',
  'Dezember / Januar — Restentmilbung und Jahresabschluss': 'statistik',
};

const text = readFileSync(quelle, 'utf8');
const buildZeile = text.match(/\*\*Build #(\d+)\*\*/);
if (!buildZeile) {
  console.error('Keine Buildnummer im Prüfdokument gefunden (Nr. 6).');
  process.exit(1);
}

const abschnitte = [];
let offen = null;
for (const zeile of text.split('\n')) {
  if (zeile.startsWith('## ')) {
    const titel = zeile.slice(3).trim();
    offen = { titel, bildschirm: bildschirmJeAbschnitt[titel] ?? '', zeilen: [] };
    abschnitte.push(offen);
    continue;
  }
  const treffer = zeile.match(/^\|\s*(★\s*)?(\d+)\s*\|(.*)$/);
  if (!treffer || !offen) continue;
  const spalten = treffer[3].split('|');
  if (spalten.length < 3) {
    console.error(`Nr. ${treffer[2]}: zu wenige Spalten.`);
    process.exit(1);
  }
  const nr = treffer[2];
  const gebaut = {
    nr,
    stern: Boolean(treffer[1]),
    tun: saeubern(spalten[0]),
    soll: saeubern(spalten[1]),
  };
  // Nur schreiben, was es gibt: ein leeres Feld in jeder Zeile bläht die
  // JSON auf, ohne etwas zu sagen.
  if (bildschirmJeZeile[nr]) gebaut.bildschirm = bildschirmJeZeile[nr];
  offen.zeilen.push(gebaut);
}

function saeubern(s) {
  return s.trim().replace(/`([^`]*)`/g, '«$1»');
}

// Abschnitte ohne Prüfzeilen (Vorwort, „Neu in dieser Fassung", der
// Schluss) gehören nicht in die App.
const mitZeilen = abschnitte.filter((a) => a.zeilen.length > 0);

const ohneBildschirm = mitZeilen.filter((a) => !a.bildschirm);
if (ohneBildschirm.length > 0) {
  console.error(
    'Diese Abschnitte haben keinen Bildschirm in bildschirmJeAbschnitt.\n' +
      'Trag ihn oben ein, sonst führt der Knopf „Hin da“ ins Leere:\n' +
      ohneBildschirm.map((a) => `  ${a.titel}`).join('\n'),
  );
  process.exit(1);
}

const doppelt = [];
for (const a of mitZeilen) {
  for (const z of a.zeilen) {
    if (z.bildschirm && z.bildschirm === a.bildschirm) doppelt.push(z.nr);
  }
}
if (doppelt.length > 0) {
  console.error(
    'Diese Zeilen nennen in pruefliste-ziele.mjs denselben Bildschirm wie\n' +
      'ihr Abschnitt. Das ändert nichts — nimm sie dort heraus:\n' +
      doppelt.map((nr) => `  Nr. ${nr}`).join('\n'),
  );
  process.exit(1);
}

const alleNummern = new Set(
  mitZeilen.flatMap((a) => a.zeilen.map((z) => z.nr)),
);
const verwaist = Object.keys(bildschirmJeZeile).filter(
  (nr) => !alleNummern.has(nr),
);
if (verwaist.length > 0) {
  console.error(
    'Diese Nummern stehen in pruefliste-ziele.mjs, aber nicht mehr im\n' +
      'Prüfdokument. Nimm sie dort heraus — eine Zuordnung zu einer Zeile,\n' +
      'die es nicht gibt, fällt sonst niemandem auf:\n' +
      verwaist.map((nr) => `  Nr. ${nr}`).join('\n'),
  );
  process.exit(1);
}

const anzahl = mitZeilen.reduce((n, a) => n + a.zeilen.length, 0);
const mitEigenem = mitZeilen.reduce(
  (n, a) => n + a.zeilen.filter((z) => z.bildschirm).length,
  0,
);
const sterne = mitZeilen.reduce(
  (n, a) => n + a.zeilen.filter((z) => z.stern).length,
  0,
);

writeFileSync(
  ziel,
  JSON.stringify({ build: Number(buildZeile[1]), abschnitte: mitZeilen }, null, 1),
  'utf8',
);
console.log(
  `✓ pruefliste.json geschrieben: ${mitZeilen.length} Abschnitte, ` +
    `${anzahl} Zeilen, davon ${sterne} mit Stern und ${mitEigenem} mit ` +
    `eigenem Ziel (Build ${buildZeile[1]})`,
);
