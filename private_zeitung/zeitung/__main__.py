"""Kommandozeile:  python -m zeitung <befehl>

  pruefen          vom Timer alle 5 min aufgerufen: druckt, wenn es Zeit ist
  jetzt            sofort eine Ausgabe erstellen und drucken
  pdf              nur PDF erstellen (nicht drucken) – zum Ausprobieren
  kalender         Schichtkalender-Webserver starten
  schicht DATUM X  Schicht eintragen, z. B.:  schicht 2026-12-03 N
  plan [TAGE]      zeigt die nächsten Tage mit Schicht und Druckzeit
"""
from __future__ import annotations

import argparse
import datetime as dt
import logging
import sys

from .konfig import lade_konfig


def main() -> int:
    p = argparse.ArgumentParser(prog="zeitung", description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("befehl", choices=["pruefen", "jetzt", "pdf", "kalender", "schicht", "plan"])
    p.add_argument("args", nargs="*")
    p.add_argument("--config")
    p.add_argument("--ohne-ki", action="store_true", help="keine KI, nur Schlagzeilen")
    p.add_argument("--seiten", type=int, help="Seitenzahl erzwingen")
    a = p.parse_args()

    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s",
                        datefmt="%H:%M:%S")
    for laut in ("fontTools", "weasyprint"):
        logging.getLogger(laut).setLevel(logging.ERROR)
    cfg = lade_konfig(a.config)

    from . import ausgabe, schichten

    if a.befehl == "pruefen":
        if ausgabe.ist_faellig(cfg):
            erg = ausgabe.erstelle_ausgabe(cfg, mit_ki=not a.ohne_ki)
            return 0 if erg["ok"] else 1
        return 0
    if a.befehl in ("jetzt", "pdf"):
        erg = ausgabe.erstelle_ausgabe(cfg, drucken=a.befehl == "jetzt",
                                       mit_ki=not a.ohne_ki, seiten=a.seiten)
        print(erg["meldung"], erg.get("pdf", ""))
        return 0 if erg["ok"] else 1
    if a.befehl == "kalender":
        from .kalender import starte
        starte(cfg)
        return 0
    if a.befehl == "schicht":
        if len(a.args) != 2:
            p.error("Benutzung: schicht 2026-12-03 N")
        schichten.setze_schicht(dt.date.fromisoformat(a.args[0]), a.args[1])
        print("Eingetragen.")
        return 0
    if a.befehl == "plan":
        tage = int(a.args[0]) if a.args else 14
        heute = dt.date.today()
        for i in range(tage):
            d = heute + dt.timedelta(days=i)
            r = schichten.regel_fuer(cfg, d)
            print(f"{'MoDiMiDoFrSaSo'[2*d.weekday():2*d.weekday()+2]} {d:%d.%m.}  Schicht {r['schicht_heute']:>4}  (vorher {r['schicht_vorher']:>4})"
                  f"  -> Druck {r['druck']}, {r['seiten']} Seite(n)")
        return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
