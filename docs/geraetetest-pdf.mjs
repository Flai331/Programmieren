#!/usr/bin/env node
// BeeBrain-Gerätetest.md → BeeBrain-Gerätetest.pdf
//
// Das Dokument wird am Gerät abgearbeitet: Zeile lesen, prüfen, in die
// Spalte „Notiz" schreiben. Darum gibt es die PDF überhaupt — und darum
// gibt es dieses Skript: die PDF war einmal von Hand gedruckt und lief
// dem Markdown danach hinterher.
//
// Aufruf:  node docs/geraetetest-pdf.mjs
//          node docs/geraetetest-pdf.mjs BeeBrain-Funktionen
//
// Ohne Argument wird der Gerätetest gedruckt. Mit Argument das Dokument
// dieses Namens aus `docs/` — der Satz ist für beide derselbe, und ein
// zweites Skript daneben wäre dasselbe Skript zweimal.
//
// Zwei Schritte, beide ohne Netz: pandoc macht HTML daraus, Chromium
// druckt es. Das CSS steht hier und nicht in einer zweiten Datei, weil es
// nur für diesen einen Druck gilt.

import {execFileSync} from 'node:child_process';
import {mkdtempSync, writeFileSync, statSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join, dirname} from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';
import {createRequire} from 'node:module';

// Playwright liegt in dieser Umgebung außerhalb der ESM-Suchpfade; über
// `require` wird es gefunden. Darum hier so und nicht per `import`.
const {chromium} = createRequire(import.meta.url)('playwright');

const hier = dirname(fileURLToPath(import.meta.url));
const name = process.argv[2] ?? 'BeeBrain-Gerätetest';
const quelle = join(hier, `${name}.md`);
const ziel = join(hier, `${name}.pdf`);
// Die Fußzeile wird aus dem Namen gebildet: „BeeBrain-Gerätetest" →
// „BeeBrain · Gerätetest". Der Bindestrich ist die Trennstelle, mehr
// braucht es nicht.
const teile = name.split('-');
const fussnote = teile.join(' · ');
const titel = teile.join(' ');

// Für den Ausdruck in A4 geschrieben, nicht für den Bildschirm: schmale
// Ränder, damit die Tabellen nicht brechen, eine Notizspalte zum
// Hineinschreiben, und Zeilen, die nicht über den Seitenrand reißen.
const css = `
@page { size: A4; margin: 14mm 12mm 16mm 12mm; }
body {
  font-family: "DejaVu Sans", "Liberation Sans", Arial, sans-serif;
  font-size: 9.2pt; line-height: 1.38; color: #1a1a1a; margin: 0;
}
h1 {
  font-size: 19pt; margin: 0 0 4mm 0; color: #c2663a;
  border-bottom: 2px solid #fda085; padding-bottom: 2mm;
}
/* Teil A, Teil B …: jeder Teil fängt auf einer neuen Seite an, damit man
   am Gerät blättern und nicht suchen muss. */
h1:not(:first-of-type) { page-break-before: always; font-size: 15pt; }
h2 {
  font-size: 11.5pt; margin: 6mm 0 2mm 0; color: #8a4520;
  page-break-after: avoid;
}
h3 { font-size: 10pt; margin: 4mm 0 1.5mm 0; page-break-after: avoid; }
p { margin: 0 0 2.2mm 0; }
hr { border: 0; border-top: 1px solid #e0ddd8; margin: 5mm 0; }
table { width: 100%; border-collapse: collapse; margin: 0 0 4mm 0; }
th, td {
  border: 0.6pt solid #b9b4ad; padding: 1.4mm 1.8mm;
  vertical-align: top; text-align: left;
}
th { background: #fdece3; font-weight: bold; font-size: 8.8pt; }
tr { page-break-inside: avoid; }
/* Die letzte Spalte heißt „Notiz" und ist zum Schreiben da. */
td:last-child, th:last-child { width: 26mm; }
/* Die Nummernspalte bricht nicht um, damit der Stern neben der
   Nummer steht statt darüber. Keine feste Breite: sie soll nur so
   breit werden, wie ihre längste Nummer es verlangt. */
td:first-child, th:first-child { width: 1%; white-space: nowrap; }
code {
  font-family: "DejaVu Sans Mono", monospace; font-size: 8.4pt;
  background: #f4f1ec; padding: 0 0.6mm; border-radius: 1mm;
}
strong { color: #000; }
ul, ol { margin: 0 0 2.5mm 0; padding-left: 5mm; }
li { margin-bottom: 0.8mm; }
blockquote {
  margin: 0 0 2.5mm 0; padding-left: 3mm;
  border-left: 2pt solid #fda085; color: #444;
}
`;

const ordner = mkdtempSync(join(tmpdir(), 'geraetetest-'));
const html = join(ordner, 'geraetetest.html');
writeFileSync(join(ordner, 'geraetetest.css'), css, 'utf8');

execFileSync('pandoc', [
  quelle,
  '--from', 'gfm',
  '--to', 'html5',
  '--standalone',
  '--metadata', `title=${titel}`,
  '--css', 'geraetetest.css',
  '--output', html,
], {stdio: ['ignore', 'inherit', 'inherit']});

const browser = await chromium.launch();
const seite = await browser.newPage();
await seite.goto(pathToFileURL(html).href, {waitUntil: 'load'});
await seite.pdf({
  path: ziel,
  format: 'A4',
  printBackground: true,
  // Die Ränder stehen im @page-CSS; hier nur die Fußzeile mit der
  // Seitenzahl, damit am Tisch die Reihenfolge nicht verlorengeht.
  displayHeaderFooter: true,
  headerTemplate: '<div></div>',
  footerTemplate:
      '<div style="width:100%;font-size:7pt;color:#777;' +
      'font-family:Arial,sans-serif;text-align:center;">' +
      `${fussnote} · Seite <span class="pageNumber"></span>` +
      ' von <span class="totalPages"></span></div>',
});
await browser.close();

console.log(`✓ ${name}.pdf geschrieben ` +
    `(${Math.round(statSync(ziel).size / 1024)} KB)`);
