"""Konfiguration und Zustandsdateien."""
from __future__ import annotations

import json
import os
from pathlib import Path
from zoneinfo import ZoneInfo

import yaml

BASIS = Path(__file__).resolve().parent.parent
STATE = Path(os.environ.get("ZEITUNG_STATE", BASIS / "state"))
AUSGABEN = Path(os.environ.get("ZEITUNG_AUSGABEN", BASIS / "ausgaben"))


def lade_konfig(pfad: str | os.PathLike | None = None) -> dict:
    pfad = Path(pfad or os.environ.get("ZEITUNG_CONFIG", BASIS / "config.yaml"))
    if not pfad.exists():
        raise SystemExit(
            f"Keine Konfiguration gefunden: {pfad}\n"
            "Tipp: cp config.example.yaml config.yaml"
        )
    with open(pfad, encoding="utf-8") as f:
        return yaml.safe_load(f)


def zeitzone(cfg: dict) -> ZoneInfo:
    return ZoneInfo(cfg.get("zeitung", {}).get("zeitzone", "Europe/Berlin"))


def lese_json(name: str, standard):
    pfad = STATE / name
    try:
        with open(pfad, encoding="utf-8") as f:
            return json.load(f)
    except (FileNotFoundError, json.JSONDecodeError):
        return standard


def schreibe_json(name: str, daten) -> None:
    STATE.mkdir(parents=True, exist_ok=True)
    tmp = STATE / (name + ".tmp")
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(daten, f, ensure_ascii=False, indent=2)
    tmp.replace(STATE / name)
