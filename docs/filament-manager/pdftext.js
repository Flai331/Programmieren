// Text aus einer PDF holen (pdf.js, erst bei Bedarf geladen). Ergebnis als einfache HTML-Tabelle:
// eine Textzeile = eine Tabellenzeile, größere Lücken = neue Zelle. So kann special.parsePage sie lesen.

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

/** Textstücke einer Seite ({str, x, y, w, h}) zu Zeilen mit Zellen ordnen (von oben nach unten). */
export function itemsToRows(items) {
  const rows = [];
  for (const it of items.filter((i) => i.str.trim()).sort((a, b) => b.y - a.y || a.x - b.x)) {
    const row = rows.find((r) => Math.abs(r.y - it.y) < Math.max(2, (it.h || 10) * 0.45));
    if (row) row.items.push(it); else rows.push({ y: it.y, items: [it] });
  }
  return rows.map((r) => {
    const cells = [];
    let end = -Infinity;
    for (const it of r.items.sort((a, b) => a.x - b.x)) {
      const gap = it.x - end;
      if (!cells.length || gap > (it.h || 10) * 1.2) cells.push(it.str);
      else cells[cells.length - 1] += (gap > 1 ? ' ' : '') + it.str;
      end = it.x + it.w;
    }
    return cells.map((c) => c.replace(/\s+/g, ' ').trim());
  });
}

export const rowsToHtml = (rows) => `<table>${rows.map((r) => `<tr>${r.map((c) => `<td>${esc(c)}</td>`).join('')}</tr>`).join('\n')}</table>`;

export async function pdfToHtml(data, maxPages = 30) {
  const pdfjs = await import('./lib/pdf.min.js');
  pdfjs.GlobalWorkerOptions.workerSrc = new URL('./lib/pdf.worker.min.js', import.meta.url).href;
  const task = pdfjs.getDocument({ data, isEvalSupported: false });
  const doc = await task.promise;
  try {
    const rows = [];
    for (let n = 1; n <= Math.min(doc.numPages, maxPages); n++) {
      const text = await (await doc.getPage(n)).getTextContent();
      rows.push(...itemsToRows(text.items.filter((i) => typeof i.str === 'string')
        .map((i) => ({ str: i.str, x: i.transform[4], y: i.transform[5], w: i.width, h: i.height }))));
    }
    return rowsToHtml(rows);
  } finally {
    await task.destroy();
  }
}
