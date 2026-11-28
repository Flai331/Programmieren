"""Fasst die Meldungen mit Claude zu einer Zeitung zusammen."""
from __future__ import annotations

import json
import logging
import os
from collections import defaultdict

from . import quellen
from .nachrichten import Meldung

log = logging.getLogger(__name__)
WOERTER_PRO_SEITE = 700

_TEXT = {"type": "string"}
_QUELLEN = {"type": "array", "items": {"type": "string"}}
SCHEMA = {
    "type": "object",
    "properties": {
        "aufmacher": {
            "type": "object",
            "properties": {"titel": _TEXT, "unterzeile": _TEXT, "text": _TEXT, "quellen": _QUELLEN},
            "required": ["titel", "unterzeile", "text", "quellen"],
            "additionalProperties": False,
        },
        "rubriken": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {
                    "name": _TEXT,
                    "artikel": {
                        "type": "array",
                        "items": {
                            "type": "object",
                            "properties": {"titel": _TEXT, "text": _TEXT, "quellen": _QUELLEN},
                            "required": ["titel", "text", "quellen"],
                            "additionalProperties": False,
                        },
                    },
                },
                "required": ["name", "artikel"],
                "additionalProperties": False,
            },
        },
        "kurz_notiert": {"type": "array", "items": _TEXT},
        "gute_nachricht": {
            "type": "object",
            "properties": {"titel": _TEXT, "text": _TEXT},
            "required": ["titel", "text"],
            "additionalProperties": False,
        },
        "gruss": _TEXT,
    },
    "required": ["aufmacher", "rubriken", "kurz_notiert", "gute_nachricht", "gruss"],
    "additionalProperties": False,
}

SYSTEM = """Du bist Chefredakteur einer kleinen, privaten Tageszeitung, die für genau eine Person \
jeden Morgen auf DIN-A4-Papier gedruckt wird. Du bekommst die Rohmeldungen aus mehreren \
Nachrichtenquellen und machst daraus eine gut lesbare Ausgabe auf Deutsch.

Arbeitsweise:
- Fasse Meldungen zum selben Ereignis aus verschiedenen Quellen zu EINEM Artikel zusammen.
- Schreibe sachlich, klar und neutral wie eine gute Qualitätszeitung; keine Spekulation, \
nichts erfinden, was nicht in den Meldungen steht. Wenn eine Meldung nur eine Schlagzeile \
hergibt, bleibt der Artikel kurz oder wandert in "kurz_notiert".
- Das wichtigste Ereignis wird der Aufmacher. Danach die Rubriken in der vorgegebenen \
Reihenfolge; leere Rubriken lässt du weg.
- Meldungen in anderen Sprachen übersetzt du ins Deutsche.
- "quellen" sind die Namen der Medien (z. B. "tagesschau.de"), keine Links.
- "kurz_notiert": 4–8 Einzeiler zu weiteren Meldungen.
- "gute_nachricht": eine erfreuliche Meldung aus dem Material, falls vorhanden, sonst eine \
kurze, wahre Kuriosität aus den Meldungen.
- "gruss": ein freundlicher Satz an den Leser, passend zur Schichtsituation (z. B. nach der \
Nachtschicht: "Ausgeschlafen? Das ist passiert, während du gearbeitet hast.").
- Halte dich an den Umfang: die Summe aller Texte soll ungefähr die angegebene Wortzahl haben."""


def _material(meldungen: list[Meldung]) -> str:
    nach_rubrik: dict[str, list[Meldung]] = defaultdict(list)
    for m in meldungen:
        nach_rubrik[m.rubrik].append(m)
    teile = []
    for rubrik, liste in nach_rubrik.items():
        teile.append(f"## Rubrik: {rubrik}")
        for m in liste:
            zeit = m.zeit.strftime("%d.%m. %H:%M UTC") if m.zeit else "?"
            teile.append(f"- [{m.quelle} | {zeit}] {m.titel}\n  {m.text}")
    return "\n".join(teile)


def ohne_ki(meldungen: list[Meldung], seiten: int, gruss: str) -> dict:
    """Einfache Ausgabe ohne KI: Schlagzeilen + Anrisstexte."""
    pro_rubrik = max(2, 4 * seiten)
    rubriken: dict[str, list] = defaultdict(list)
    for m in meldungen:
        if len(rubriken[m.rubrik]) < pro_rubrik:
            rubriken[m.rubrik].append({"titel": m.titel, "text": m.text, "quellen": [m.quelle]})
    alle = [a for liste in rubriken.values() for a in liste]
    aufmacher = alle[0] if alle else {"titel": "Keine Meldungen", "text": "", "quellen": []}
    if alle:
        rubriken[meldungen[0].rubrik].pop(0)
    return {
        "aufmacher": {**aufmacher, "unterzeile": ""},
        "rubriken": [{"name": k, "artikel": v} for k, v in rubriken.items() if v],
        "kurz_notiert": [],
        "gute_nachricht": None,
        "gruss": gruss,
        "ohne_ki": True,
    }


def zusammenfassen(cfg: dict, meldungen: list[Meldung], seiten: int, situation: str) -> dict:
    gruss_standard = "Guten Morgen! Hier sind die Nachrichten seit der letzten Ausgabe."
    if not os.environ.get("ANTHROPIC_API_KEY") and not os.environ.get("ANTHROPIC_AUTH_TOKEN"):
        log.warning("Kein ANTHROPIC_API_KEY gesetzt – drucke Schlagzeilen ohne KI.")
        return ohne_ki(meldungen, seiten, gruss_standard)
    if not meldungen:
        return ohne_ki(meldungen, seiten, gruss_standard)

    import anthropic

    ki = cfg.get("ki", {})
    wahl = quellen.auswahl(cfg)
    rubriken = [r["name"] for r in wahl["rubriken"]]
    auftrag = (
        f"Situation des Lesers: {situation}\n"
        f"Umfang: ca. {seiten} DIN-A4-Seite(n), also etwa {seiten * WOERTER_PRO_SEITE} Wörter insgesamt.\n"
        f"Reihenfolge der Rubriken: {', '.join(rubriken)}\n"
        f"Besonders interessiert an: {', '.join(wahl['interessen']) or '–'}\n"
        f"Bitte nur kurz oder gar nicht: {', '.join(wahl['weniger_davon']) or '–'}\n\n"
        f"Rohmeldungen:\n{_material(meldungen)}"
    )

    client = anthropic.Anthropic()
    try:
        with client.beta.messages.stream(
            model=ki.get("modell", "claude-opus-5-5"),
            max_tokens=32000,
            betas=["server-side-fallback-2026-07-01"],
            fallbacks="default",
            output_config={
                "effort": ki.get("aufwand", "medium"),
                "format": {"type": "json_schema", "schema": SCHEMA},
            },
            system=SYSTEM,
            messages=[{"role": "user", "content": auftrag}],
        ) as stream:
            antwort = stream.get_final_message()
    except anthropic.APIConnectionError as e:
        log.error("Claude nicht erreichbar: %s", e)
        return ohne_ki(meldungen, seiten, gruss_standard)
    except anthropic.APIStatusError as e:
        log.error("Claude-API-Fehler %s: %s", e.status_code, e.message)
        return ohne_ki(meldungen, seiten, gruss_standard)

    if antwort.stop_reason in ("refusal", "max_tokens"):
        log.error("Claude hat nicht fertig geantwortet (%s).", antwort.stop_reason)
        return ohne_ki(meldungen, seiten, gruss_standard)

    text = next((b.text for b in antwort.content if b.type == "text"), "")
    try:
        daten = json.loads(text)
    except json.JSONDecodeError:
        log.error("Antwort war kein gültiges JSON.")
        return ohne_ki(meldungen, seiten, gruss_standard)
    u = antwort.usage
    log.info("Claude (%s): %s Eingabe- / %s Ausgabe-Tokens", antwort.model,
             u.input_tokens, u.output_tokens)
    return daten
