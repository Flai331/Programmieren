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


def hole_meldungen(cfg: dict, seit: dt.datetime) -> list[Meldung]:
    meldungen: list[Meldung] = []
    gesehen: set[str] = set()
    for rubrik in cfg.get("rubriken", []):
        for url in rubrik.get("feeds", []):
            try:
                r = requests.get(url, timeout=20, headers={"User-Agent": USER_AGENT})
                r.raise_for_status()
                feed = feedparser.parse(r.content)
            except Exception as e:
                log.warning("Feed nicht erreichbar (%s): %s", url, e)
                continue
            quelle = _bereinige(feed.feed.get("title", "")) or url.split("/")[2]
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
                text = _bereinige(e.get("summary", "") or e.get("description", ""))
                meldungen.append(Meldung(rubrik["name"], quelle, titel, text[:700],
                                         e.get("link", ""), zeit))
                anzahl += 1
                if anzahl >= MAX_PRO_FEED:
                    break
            log.info("%-40s %3d Meldungen", quelle[:40], anzahl)
    return meldungen
