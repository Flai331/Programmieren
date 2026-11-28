"""Holt aktuelle Meldungen aus RSS-/Atom-Feeds."""
from __future__ import annotations

import calendar
import datetime as dt
import html
import logging
import re
from dataclasses import dataclass

import feedparser
import requests

from . import quellen

log = logging.getLogger(__name__)
USER_AGENT = "Mozilla/5.0 (private-morgenzeitung; RSS-Leser)"
MAX_PRO_FEED = 15


@dataclass
class Meldung:
    rubrik: str
    quelle: str
    titel: str
    text: str
    link: str
    zeit: dt.datetime | None


def _bereinige(text: str) -> str:
    text = re.sub(r"<[^>]+>", " ", text or "")
    text = html.unescape(text)
    return re.sub(r"\s+", " ", text).strip()


def _zeit(eintrag) -> dt.datetime | None:
    for feld in ("published_parsed", "updated_parsed"):
        wert = eintrag.get(feld)
        if wert:
            return dt.datetime.fromtimestamp(calendar.timegm(wert), dt.timezone.utc)
    return None


def lade_feed(url: str):
    r = requests.get(url, timeout=20, headers={"User-Agent": USER_AGENT})
    r.raise_for_status()
    feed = feedparser.parse(r.content)
    if feed.bozo and not feed.entries:
        raise ValueError("Kein gültiger RSS-/Atom-Feed")
    return feed


def teste_feed(eintrag: dict) -> dict:
    """Für den Knopf 'Testen' auf der Quellen-Seite."""
    url = quellen.feed_url(eintrag)
    try:
        feed = lade_feed(url)
    except Exception as e:
        return {"ok": False, "meldung": str(e)[:200]}
    return {"ok": True, "titel": _bereinige(feed.feed.get("title", "")),
            "anzahl": len(feed.entries),
            "beispiele": [_bereinige(e.get("title", "")) for e in feed.entries[:3]]}


def hole_meldungen(cfg: dict, seit: dt.datetime) -> list[Meldung]:
    meldungen: list[Meldung] = []
    gesehen: set[str] = set()
    for rubrik in quellen.auswahl(cfg)["rubriken"]:
        for eintrag in rubrik["feeds"]:
            url = quellen.feed_url(eintrag)
            try:
                feed = lade_feed(url)
            except Exception as e:
                log.warning("Feed nicht erreichbar (%s): %s", eintrag["name"], e)
                continue
            quelle = eintrag.get("name") or _bereinige(feed.feed.get("title", ""))
            if eintrag.get("thema"):  # Google News: echtes Medium steht im Eintrag
                quelle = None
            anzahl = 0
            for e in feed.entries:
                titel = _bereinige(e.get("title", ""))
                schluessel = titel.lower()[:80]
                if not titel or schluessel in gesehen:
                    continue
                zeit = _zeit(e)
                if zeit and zeit < seit:
                    continue
                gesehen.add(schluessel)
                medium = quelle or _bereinige((e.get("source") or {}).get("title", "")) or "Google News"
                if not quelle and titel.endswith(" - " + medium):
                    titel = titel[: -len(medium) - 3]
                text = _bereinige(e.get("summary", "") or e.get("description", ""))
                meldungen.append(Meldung(rubrik["name"], medium, titel, text[:700],
                                         e.get("link", ""), zeit))
                anzahl += 1
                if anzahl >= MAX_PRO_FEED:
                    break
            log.info("%-40s %3d Meldungen", eintrag["name"][:40], anzahl)
    return meldungen
