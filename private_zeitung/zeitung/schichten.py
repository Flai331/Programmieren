"""Schichten aus dem Pi-Kalender lesen/schreiben und die passende Druckregel finden."""
from __future__ import annotations

import datetime as dt

from .konfig import lese_json, schreibe_json

DATEI = "schichten.json"   # {"2026-12-01": "F", ...}


def alle_schichten() -> dict[str, str]:
    return lese_json(DATEI, {})


def setze_schicht(datum: dt.date, code: str | None) -> None:
    eintraege = alle_schichten()
    if code in (None, "", "frei"):
        eintraege.pop(datum.isoformat(), None)
    else:
        eintraege[datum.isoformat()] = code
    grenze = (dt.date.today() - dt.timedelta(days=120)).isoformat()
    schreibe_json(DATEI, {k: v for k, v in sorted(eintraege.items()) if k >= grenze})


def setze_muster(start: dt.date, muster: list[str], tage: int) -> None:
    """Wiederholt ein Schichtmuster (z. B. F,F,S,S,N,N,frei,frei) ab 'start'."""
    eintraege = alle_schichten()
    for i in range(tage):
        tag = (start + dt.timedelta(days=i)).isoformat()
        code = muster[i % len(muster)]
        if code == "frei":
            eintraege.pop(tag, None)
        else:
            eintraege[tag] = code
    schreibe_json(DATEI, dict(sorted(eintraege.items())))


def schicht_am(datum: dt.date, eintraege: dict | None = None) -> str:
    eintraege = alle_schichten() if eintraege is None else eintraege
    return eintraege.get(datum.isoformat(), "frei")


def regel_fuer(cfg: dict, datum: dt.date, eintraege: dict | None = None) -> dict:
    """Erste passende Regel (Bedingungen: 'vorher' = Vortag, 'heute' = dieser Tag)."""
    eintraege = alle_schichten() if eintraege is None else eintraege
    vorher = schicht_am(datum - dt.timedelta(days=1), eintraege)
    heute = schicht_am(datum, eintraege)
    for regel in cfg.get("regeln", []):
        if "vorher" in regel and str(regel["vorher"]) != vorher:
            continue
        if "heute" in regel and str(regel["heute"]) != heute:
            continue
        return {**regel, "schicht_vorher": vorher, "schicht_heute": heute}
    return {"druck": "08:00", "seiten": 2, "schicht_vorher": vorher, "schicht_heute": heute}
