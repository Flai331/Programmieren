"""Erstellt (und druckt) eine Ausgabe – wird vom Timer und vom Kalender benutzt."""
from __future__ import annotations

import datetime as dt
import logging
import threading

from . import druck, ki, layout, nachrichten, schichten, wetter
from .konfig import AUSGABEN, lese_json, schreibe_json, zeitzone

log = logging.getLogger(__name__)
_sperre = threading.Lock()


def _situation(cfg: dict, regel: dict) -> tuple[str, str]:
    namen = cfg.get("schichten", {})
    vorher = namen.get(regel["schicht_vorher"], regel["schicht_vorher"])
    heute = namen.get(regel["schicht_heute"], regel["schicht_heute"])
    text = f"Gestern: {vorher}. Heute: {heute}. Die Zeitung wird um {regel['druck']} Uhr gelesen."
    info = f"nach {vorher} · heute {heute}"
    return text, info


def erstelle_ausgabe(cfg: dict, drucken: bool = True, mit_ki: bool = True,
                     seiten: int | None = None) -> dict:
    if not _sperre.acquire(blocking=False):
        return {"ok": False, "meldung": "Es wird bereits eine Ausgabe erstellt."}
    try:
        tz = zeitzone(cfg)
        jetzt = dt.datetime.now(tz)
        regel = schichten.regel_fuer(cfg, jetzt.date())
        seiten = seiten or int(regel.get("seiten", 2))

        status = lese_json("status.json", {})
        # Nachrichten seit der letzten Ausgabe – mindestens 12 h, höchstens 36 h zurück
        letzte = status.get("letzte_ausgabe")
        seit = dt.datetime.fromisoformat(letzte) if letzte else jetzt - dt.timedelta(hours=24)
        seit = max(min(seit, jetzt - dt.timedelta(hours=12)), jetzt - dt.timedelta(hours=36))

        situation, info = _situation(cfg, regel)
        log.info("Erstelle Ausgabe: %s – %d Seite(n), Meldungen seit %s",
                 info, seiten, seit.strftime("%d.%m. %H:%M"))
        meldungen = nachrichten.hole_meldungen(cfg, seit)
        if mit_ki:
            inhalt = ki.zusammenfassen(cfg, meldungen, seiten, situation)
        else:
            inhalt = ki.ohne_ki(meldungen, seiten, "Guten Morgen!")
        pdf = layout.erstelle_pdf(cfg, inhalt, wetter.hole_wetter(cfg), jetzt, info,
                                  AUSGABEN / f"zeitung-{jetzt:%Y-%m-%d_%H%M}.pdf")
        log.info("PDF: %s", pdf)

        gedruckt = druck.drucke(cfg, pdf) if drucken else False
        status.update({"letzte_ausgabe": jetzt.isoformat(), "letzte_datei": str(pdf)})
        if gedruckt:
            status["gedruckt_am"] = jetzt.date().isoformat()
        schreibe_json("status.json", status)
        _aufraeumen()
        return {"ok": True, "pdf": str(pdf), "gedruckt": gedruckt,
                "meldung": "Gedruckt." if gedruckt else "PDF erstellt (nicht gedruckt)."}
    finally:
        _sperre.release()


def ist_faellig(cfg: dict) -> bool:
    tz = zeitzone(cfg)
    jetzt = dt.datetime.now(tz)
    regel = schichten.regel_fuer(cfg, jetzt.date())
    std, minute = map(int, str(regel["druck"]).split(":"))
    druckzeit = jetzt.replace(hour=std, minute=minute, second=0, microsecond=0)
    nachholen = dt.timedelta(hours=float(cfg.get("nachholen_stunden", 3)))
    schon = lese_json("status.json", {}).get("gedruckt_am") == jetzt.date().isoformat()
    return not schon and druckzeit <= jetzt <= druckzeit + nachholen


def _aufraeumen(behalten: int = 30) -> None:
    dateien = sorted(AUSGABEN.glob("zeitung-*"))
    for alt in dateien[:-2 * behalten]:
        alt.unlink(missing_ok=True)
