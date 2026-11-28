"""Schickt das PDF über CUPS an den Drucker."""
from __future__ import annotations

import logging
import subprocess
from pathlib import Path

log = logging.getLogger(__name__)


def drucke(cfg: dict, pdf: Path) -> bool:
    d = cfg.get("drucker", {})
    befehl = ["lp", "-o", "media=A4", "-o", "fit-to-page"]
    if d.get("name"):
        befehl += ["-d", d["name"]]
    if d.get("duplex", True):
        befehl += ["-o", "sides=two-sided-long-edge"]
    befehl.append(str(pdf))
    try:
        erg = subprocess.run(befehl, capture_output=True, text=True, timeout=60)
    except FileNotFoundError:
        log.error("'lp' nicht gefunden – ist CUPS installiert? (sudo apt install cups)")
        return False
    if erg.returncode != 0:
        log.error("Druck fehlgeschlagen: %s", erg.stderr.strip())
        return False
    log.info("Gedruckt: %s", erg.stdout.strip())
    return True
