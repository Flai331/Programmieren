"""Wetter von Open-Meteo (kostenlos, ohne API-Schlüssel)."""
from __future__ import annotations

import logging

import requests

log = logging.getLogger(__name__)

WMO = {
    0: "klar", 1: "überwiegend klar", 2: "teils bewölkt", 3: "bedeckt",
    45: "Nebel", 48: "Reifnebel", 51: "leichter Niesel", 53: "Niesel", 55: "starker Niesel",
    56: "gefrierender Niesel", 57: "gefrierender Niesel", 61: "leichter Regen", 63: "Regen",
    65: "starker Regen", 66: "gefrierender Regen", 67: "gefrierender Regen",
    71: "leichter Schneefall", 73: "Schneefall", 75: "starker Schneefall", 77: "Schneegriesel",
    80: "Regenschauer", 81: "Regenschauer", 82: "heftige Schauer", 85: "Schneeschauer",
    86: "Schneeschauer", 95: "Gewitter", 96: "Gewitter mit Hagel", 99: "Gewitter mit Hagel",
}


def hole_wetter(cfg: dict) -> dict | None:
    w = cfg.get("wetter")
    if not w:
        return None
    try:
        r = requests.get(
            "https://api.open-meteo.com/v1/forecast",
            params={
                "latitude": w["breite"], "longitude": w["laenge"],
                "daily": "weather_code,temperature_2m_max,temperature_2m_min,"
                         "precipitation_probability_max,wind_speed_10m_max,sunrise,sunset",
                "timezone": cfg.get("zeitung", {}).get("zeitzone", "Europe/Berlin"),
                "forecast_days": 2,
            },
            timeout=15,
        )
        r.raise_for_status()
        d = r.json()["daily"]
    except Exception as e:
        log.warning("Wetter nicht verfügbar: %s", e)
        return None
    tage = []
    for i, name in enumerate(("Heute", "Morgen")):
        tage.append({
            "name": name,
            "text": WMO.get(d["weather_code"][i], "–"),
            "max": round(d["temperature_2m_max"][i]),
            "min": round(d["temperature_2m_min"][i]),
            "regen": d["precipitation_probability_max"][i],
            "wind": round(d["wind_speed_10m_max"][i]),
            "aufgang": d["sunrise"][i][-5:],
            "untergang": d["sunset"][i][-5:],
        })
    return {"ort": w.get("ort", ""), "tage": tage}
