"""Schichtkalender als kleine Webseite – läuft auf dem Raspberry Pi.

Im Browser (Handy/PC im selben WLAN) öffnen:  http://<pi-adresse>:8765
"""
from __future__ import annotations

import base64
import calendar
import datetime as dt
import hmac
import json
import logging
import threading
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

from . import ausgabe, nachrichten, quellen, schichten
from .konfig import lese_json

log = logging.getLogger(__name__)
SEITE = (Path(__file__).parent / "kalender.html").read_text(encoding="utf-8")
QUELLEN_SEITE = (Path(__file__).parent / "quellen.html").read_text(encoding="utf-8")


def _monat(cfg: dict, jahr: int, monat: int) -> dict:
    eintraege = schichten.alle_schichten()
    tage = []
    for tag in range(1, calendar.monthrange(jahr, monat)[1] + 1):
        d = dt.date(jahr, monat, tag)
        r = schichten.regel_fuer(cfg, d, eintraege)
        tage.append({"datum": d.isoformat(), "schicht": r["schicht_heute"],
                     "druck": r["druck"], "seiten": r["seiten"]})
    return {"jahr": jahr, "monat": monat, "tage": tage}


def _info(cfg: dict) -> dict:
    status = lese_json("status.json", {})
    return {
        "titel": cfg.get("zeitung", {}).get("titel", "Die Morgenpost"),
        "schichten": cfg.get("schichten", {"frei": "Frei"}),
        "farben": cfg.get("farben", {}),
        "letzte_ausgabe": status.get("letzte_ausgabe"),
        "hat_pdf": bool(status.get("letzte_datei") and Path(status["letzte_datei"]).exists()),
    }


def _handler(cfg: dict):
    passwort = str(cfg.get("kalender", {}).get("passwort") or "")
    codes = set(cfg.get("schichten", {"frei": "Frei"})) | {"frei"}

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):
            log.debug(fmt, *args)

        def _erlaubt(self) -> bool:
            if not passwort:
                return True
            kopf = self.headers.get("Authorization", "")
            if kopf.startswith("Basic "):
                try:
                    _, _, pw = base64.b64decode(kopf[6:]).decode().partition(":")
                    if hmac.compare_digest(pw, passwort):
                        return True
                except Exception:
                    pass
            self.send_response(HTTPStatus.UNAUTHORIZED)
            self.send_header("WWW-Authenticate", 'Basic realm="Schichtkalender"')
            self.end_headers()
            return False

        def _senden(self, daten, typ="application/json", status=HTTPStatus.OK):
            if isinstance(daten, (dict, list)):
                daten = json.dumps(daten, ensure_ascii=False)
            if isinstance(daten, str):
                daten = daten.encode("utf-8")
                typ += "; charset=utf-8"
            self.send_response(status)
            self.send_header("Content-Type", typ)
            self.send_header("Content-Length", str(len(daten)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(daten)

        def _fehler(self, text: str):
            self._senden({"ok": False, "meldung": text}, status=HTTPStatus.BAD_REQUEST)

        def do_GET(self):
            if not self._erlaubt():
                return
            url = urlparse(self.path)
            q = parse_qs(url.query)
            if url.path == "/":
                return self._senden(SEITE, "text/html")
            if url.path == "/quellen":
                return self._senden(QUELLEN_SEITE, "text/html")
            if url.path == "/api/quellen":
                return self._senden({"auswahl": quellen.auswahl(cfg), "katalog": quellen.katalog()})
            if url.path == "/api/info":
                return self._senden(_info(cfg))
            if url.path == "/api/monat":
                heute = dt.date.today()
                try:
                    jahr = int(q.get("jahr", [heute.year])[0])
                    monat = int(q.get("monat", [heute.month])[0])
                    return self._senden(_monat(cfg, jahr, monat))
                except ValueError:
                    return self._fehler("Ungültiger Monat")
            if url.path == "/ausgabe.pdf":
                datei = lese_json("status.json", {}).get("letzte_datei")
                if datei and Path(datei).exists():
                    return self._senden(Path(datei).read_bytes(), "application/pdf")
            self._senden({"ok": False}, status=HTTPStatus.NOT_FOUND)

        def do_POST(self):
            if not self._erlaubt():
                return
            try:
                laenge = int(self.headers.get("Content-Length", 0))
                daten = json.loads(self.rfile.read(min(laenge, 200_000)) or b"{}")
            except (ValueError, json.JSONDecodeError):
                return self._fehler("Ungültige Anfrage")
            pfad = urlparse(self.path).path
            try:
                if pfad == "/api/schicht":
                    code = daten.get("code", "frei")
                    if code not in codes:
                        return self._fehler("Unbekannte Schicht")
                    schichten.setze_schicht(dt.date.fromisoformat(daten["datum"]), code)
                    return self._senden({"ok": True})
                if pfad == "/api/muster":
                    muster = [c.strip() for c in daten.get("muster", [])]
                    tage = int(daten.get("tage", 28))
                    if not muster or any(c not in codes for c in muster) or not 1 <= tage <= 400:
                        return self._fehler("Muster ungültig")
                    schichten.setze_muster(dt.date.fromisoformat(daten["start"]), muster, tage)
                    return self._senden({"ok": True})
                if pfad == "/api/quellen":
                    return self._senden({"ok": True, "auswahl": quellen.speichere(daten)})
                if pfad == "/api/feedtest":
                    eintrag = quellen._feed(daten)
                    if not eintrag:
                        return self._fehler("Bitte eine http(s)-Adresse oder ein Thema angeben")
                    return self._senden(nachrichten.teste_feed(eintrag))
                if pfad == "/api/drucken":
                    drucken = bool(daten.get("drucken", True))
                    threading.Thread(target=ausgabe.erstelle_ausgabe, args=(cfg, drucken),
                                     daemon=True).start()
                    return self._senden({"ok": True, "meldung":
                                         "Zeitung wird erstellt – dauert 1–3 Minuten."})
            except (KeyError, ValueError, TypeError, AttributeError):
                return self._fehler("Ungültige Daten")
            self._senden({"ok": False}, status=HTTPStatus.NOT_FOUND)

    return Handler


def starte(cfg: dict) -> None:
    port = int(cfg.get("kalender", {}).get("port", 8765))
    server = ThreadingHTTPServer(("0.0.0.0", port), _handler(cfg))
    log.info("Schichtkalender läuft auf http://<pi-adresse>:%d", port)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
