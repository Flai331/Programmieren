"""Setzt die Zeitung als DIN-A4-PDF (HTML/CSS -> WeasyPrint)."""
from __future__ import annotations

import datetime as dt
from pathlib import Path

from jinja2 import Environment, select_autoescape

WOCHENTAGE = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]
MONATE = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August",
          "September", "Oktober", "November", "Dezember"]

VORLAGE = r"""<!doctype html>
<html lang="de"><head><meta charset="utf-8"><style>
@page { size: A4; margin: 12mm 13mm 14mm 13mm;
  @bottom-center { content: "{{ titel }} · {{ datum_kurz }} · Seite " counter(page) " von " counter(pages);
                   font: 7.5pt "DejaVu Sans", sans-serif; color: #555; } }
* { box-sizing: border-box; }
body { font: 9.6pt/1.38 "DejaVu Serif", Georgia, serif; color: #000; margin: 0; }
h1, h2, h3, .kopf, .meta, .box { font-family: "DejaVu Sans", Helvetica, sans-serif; }
.kopf { text-align: center; border-bottom: 3px double #000; padding-bottom: 2mm; }
.kopf h1 { font: bold 30pt/1 "DejaVu Serif", serif; letter-spacing: .5pt; margin: 0; }
.kopf .unter { font-size: 8.5pt; margin-top: 1mm; }
.meta { display: flex; justify-content: space-between; font-size: 8pt;
        border-bottom: 1px solid #000; padding: 1mm 0; margin-bottom: 3mm; }
.gruss { font-style: italic; margin: 0 0 3mm; }
.aufmacher h2 { font: bold 19pt/1.12 "DejaVu Serif", serif; margin: 0 0 1mm; }
.aufmacher .unterzeile { font: 11pt/1.3 "DejaVu Sans", sans-serif; margin: 0 0 2mm; }
.aufmacher { border-bottom: 1px solid #000; padding-bottom: 3mm; margin-bottom: 3mm; }
.spalten2 { columns: 2; column-gap: 6mm; column-rule: .4pt solid #999; }
.oben { display: flex; gap: 5mm; }
.oben .aufmacher { flex: 1; }
.box { border: 1px solid #000; padding: 2mm 2.5mm; font-size: 8pt; break-inside: avoid; }
.wetter { width: 52mm; align-self: flex-start; }
.wetter h3, .box h3 { font-size: 9pt; margin: 0 0 1mm; text-transform: uppercase; letter-spacing: .6pt; }
.wetter .tag { margin-bottom: 1.5mm; }
.wetter .temp { font-size: 13pt; font-weight: bold; }
.rubrik { font: bold 10pt "DejaVu Sans", sans-serif; text-transform: uppercase; letter-spacing: 1pt;
          border-top: 2px solid #000; border-bottom: .4pt solid #000; padding: .6mm 0;
          margin: 3mm 0 2mm; column-span: all; }
.artikel { break-inside: avoid-column; margin-bottom: 2.6mm; }
.artikel h3 { font: bold 10.5pt/1.2 "DejaVu Sans", sans-serif; margin: 0 0 .8mm; }
p { margin: 0 0 1.4mm; text-align: justify; hyphens: auto; }
.quelle { font: 7pt "DejaVu Sans", sans-serif; color: #444; }
.kurz ul { margin: 0; padding-left: 4mm; } .kurz li { margin-bottom: .8mm; }
.unten { display: flex; gap: 5mm; margin-top: 3mm; break-inside: avoid; }
.unten .box { flex: 1; }
</style></head><body>
<div class="kopf"><h1>{{ titel }}</h1><div class="unter">{{ untertitel }}</div></div>
<div class="meta"><span>{{ datum_lang }}</span><span>Ausgabe für {{ leser }}</span>
  <span>{{ ausgabe_info }}</span></div>
{% if z.gruss %}<p class="gruss">{{ z.gruss }}</p>{% endif %}
<div class="oben">
  <div class="aufmacher">
    <h2>{{ z.aufmacher.titel }}</h2>
    {% if z.aufmacher.unterzeile %}<div class="unterzeile">{{ z.aufmacher.unterzeile }}</div>{% endif %}
    {% for absatz in absaetze(z.aufmacher.text) %}<p>{{ absatz }}</p>{% endfor %}
    {% if z.aufmacher.quellen %}<div class="quelle">Quellen: {{ z.aufmacher.quellen|join(", ") }}</div>{% endif %}
  </div>
  {% if wetter %}<div class="box wetter"><h3>Wetter {{ wetter.ort }}</h3>
    {% for t in wetter.tage %}<div class="tag"><b>{{ t.name }}:</b> {{ t.text }}<br>
      <span class="temp">{{ t.max }}°</span> / {{ t.min }}° · Regen {{ t.regen }} % · Wind {{ t.wind }} km/h
      {% if loop.first %}<br>☀ {{ t.aufgang }} – {{ t.untergang }}{% endif %}</div>{% endfor %}
  </div>{% endif %}
</div>
<div class="spalten2">
{% for r in z.rubriken %}
  <div class="rubrik">{{ r.name }}</div>
  {% for a in r.artikel %}<div class="artikel"><h3>{{ a.titel }}</h3>
    {% for absatz in absaetze(a.text) %}<p>{{ absatz }}</p>{% endfor %}
    {% if a.quellen %}<div class="quelle">{{ a.quellen|join(", ") }}</div>{% endif %}</div>{% endfor %}
{% endfor %}
</div>
{% if z.kurz_notiert or z.gute_nachricht %}<div class="unten">
  {% if z.kurz_notiert %}<div class="box kurz"><h3>Kurz notiert</h3><ul>
    {% for k in z.kurz_notiert %}<li>{{ k }}</li>{% endfor %}</ul></div>{% endif %}
  {% if z.gute_nachricht %}<div class="box"><h3>Die gute Nachricht</h3>
    <b>{{ z.gute_nachricht.titel }}</b><p>{{ z.gute_nachricht.text }}</p></div>{% endif %}
</div>{% endif %}
{% if z.ohne_ki %}<p class="quelle" style="margin-top:3mm">Diese Ausgabe wurde ohne KI-Zusammenfassung erstellt (kein API-Schlüssel oder API nicht erreichbar).</p>{% endif %}
</body></html>"""


def _absaetze(text: str) -> list[str]:
    return [t.strip() for t in (text or "").split("\n") if t.strip()]


def erstelle_pdf(cfg: dict, zeitung: dict, wetter: dict | None, jetzt: dt.datetime,
                 ausgabe_info: str, ziel: Path) -> Path:
    from weasyprint import HTML

    z = cfg.get("zeitung", {})
    env = Environment(autoescape=select_autoescape(default=True))
    html = env.from_string(VORLAGE).render(
        z=zeitung, wetter=wetter, absaetze=_absaetze,
        titel=z.get("titel", "Die Morgenpost"), untertitel=z.get("untertitel", ""),
        leser=z.get("leser", ""), ausgabe_info=ausgabe_info,
        datum_lang=f"{WOCHENTAGE[jetzt.weekday()]}, {jetzt.day}. {MONATE[jetzt.month - 1]} {jetzt.year}",
        datum_kurz=jetzt.strftime("%d.%m.%Y"),
    )
    ziel.parent.mkdir(parents=True, exist_ok=True)
    ziel.with_suffix(".html").write_text(html, encoding="utf-8")
    HTML(string=html).write_pdf(ziel)
    return ziel
