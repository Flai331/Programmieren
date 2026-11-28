"""Nachrichtenquellen: Katalog mit Themenpaketen + deine eigene Auswahl.

Deine Auswahl wird auf der Quellen-Seite bearbeitet und in state/quellen.json
gespeichert. Solange es diese Datei nicht gibt, gelten die 'rubriken' aus config.yaml.

Ein Feed ist entweder  {name, url}  (RSS/Atom)  oder  {name, thema}  –
dann wird eine Google-News-Suche nach diesem Begriff als Feed benutzt.
"""
from __future__ import annotations

from pathlib import Path
from urllib.parse import quote_plus

import yaml

from .konfig import lese_json, schreibe_json

DATEI = "quellen.json"
KATALOG = Path(__file__).with_name("quellen_katalog.yaml")
MAX_RUBRIKEN, MAX_FEEDS = 30, 40


def google_news_url(thema: str) -> str:
    return f"https://news.google.com/rss/search?q={quote_plus(thema)}&hl=de&gl=DE&ceid=DE:de"


def feed_url(feed: dict) -> str:
    return feed.get("url") or google_news_url(feed.get("thema", ""))


def _feed(f) -> dict | None:
    if isinstance(f, str):
        f = {"url": f}
    if not isinstance(f, dict):
        return None
    url, thema = str(f.get("url") or "").strip(), str(f.get("thema") or "").strip()
    if url and not url.startswith(("http://", "https://")):
        return None
    if not url and not thema:
        return None
    out = {"name": str(f.get("name") or (f"Thema: {thema}" if thema else url.split("/")[2].removeprefix("www.")))[:80]}
    if url:
        out["url"] = url[:500]
    else:
        out["thema"] = thema[:200]
    if f.get("sprache"):
        out["sprache"] = str(f["sprache"])[:5]
    return out


def bereinige(daten: dict) -> dict:
    """Prüft und normalisiert eine Auswahl (z. B. aus dem Browser)."""
    rubriken = []
    for r in (daten.get("rubriken") or [])[:MAX_RUBRIKEN]:
        name = str(r.get("name") or "").strip()[:60]
        feeds = [f for f in map(_feed, (r.get("feeds") or [])[:MAX_FEEDS]) if f]
        if name:
            rubriken.append({"name": name, "feeds": feeds})
    liste = lambda k: [str(x).strip()[:100] for x in (daten.get(k) or []) if str(x).strip()][:30]
    return {"rubriken": rubriken, "interessen": liste("interessen"),
            "weniger_davon": liste("weniger_davon")}


def auswahl(cfg: dict) -> dict:
    gespeichert = lese_json(DATEI, None)
    if gespeichert:
        return bereinige(gespeichert)
    return bereinige({"rubriken": cfg.get("rubriken", []),
                      "interessen": cfg.get("interessen", []),
                      "weniger_davon": cfg.get("weniger_davon", [])})


def speichere(daten: dict) -> dict:
    sauber = bereinige(daten)
    schreibe_json(DATEI, sauber)
    return sauber


def katalog() -> list[dict]:
    with open(KATALOG, encoding="utf-8") as f:
        pakete = yaml.safe_load(f).get("pakete", [])
    for p in pakete:
        p["feeds"] = [f for f in map(_feed, p.get("feeds", [])) if f]
    return pakete
