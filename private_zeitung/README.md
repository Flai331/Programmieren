# Die Morgenpost – deine private Tageszeitung

Ein Raspberry Pi druckt dir jeden Morgen vor dem Aufstehen eine Zeitung auf DIN A4:
die neuesten Nachrichten, von einer KI zusammengefasst, dazu das Wetter.
**Wann** gedruckt wird und **wie dick** die Zeitung ist, hängt von deiner Schicht ab.
Die Schichten trägst du in einem Kalender ein, den der Pi selbst im WLAN bereitstellt.

```
 Handy/PC ──WLAN──▶ Raspberry Pi ──────────────────────────────▶ Drucker (WLAN/USB)
  Schicht-           • Schichtkalender (Webseite, Port 8765)
  kalender           • alle 5 min: "Ist Druckzeit?"
                     • RSS-Nachrichten holen → Claude fasst zusammen
                     • Wetter (Open-Meteo) → PDF setzen → drucken (CUPS)
```

## Was du brauchst

| Teil | Hinweis |
|---|---|
| Raspberry Pi (Zero 2 W, 3, 4 oder 5) | Ein Zero 2 W (~20 €) reicht völlig. |
| microSD-Karte (16 GB+) mit **Raspberry Pi OS Lite** | Im Raspberry Pi Imager gleich WLAN und SSH einstellen. |
| Drucker | Am einfachsten ein WLAN-Drucker mit AirPrint/IPP (fast alle neueren). USB geht auch. |
| Netzteil für den Pi | |
| *optional:* API-Schlüssel von Anthropic | Für die KI-Zusammenfassung. Ohne Schlüssel druckt der Bot nur Schlagzeilen und Anrisstexte. |

## Installation

```bash
# auf dem Pi (per SSH):
sudo apt-get install -y git
git clone <dein-repo> && cd Programmieren/private_zeitung
./installieren.sh
```

Das Skript installiert CUPS und alle Python-Pakete, fragt nach dem API-Schlüssel
(wird in `/etc/private-zeitung.env` gespeichert, nicht im Repo) und richtet zwei Dienste ein:

* `zeitung-kalender.service`: die Kalender-Webseite, läuft immer
* `zeitung-pruefen.timer`: prüft alle 5 Minuten, ob gedruckt werden muss

### Drucker einrichten

WLAN-Drucker (IPP Everywhere / AirPrint) einrichten:

```bash
lpinfo -v | grep -i ipp                        # Drucker suchen
sudo lpadmin -p Zuhause -E -v "ipp://<drucker-ip>/ipp/print" -m everywhere
sudo lpoptions -d Zuhause                      # als Standard setzen
```

Alternativ geht es über die Weboberfläche: `sudo cupsctl --remote-admin` aufrufen, dann
`http://<pi-adresse>:631` öffnen. In `config.yaml` unter `drucker:` kannst du den Namen
eintragen und Duplex ein- oder ausschalten.

## Schichten eintragen

Öffne im Browser **`http://<pi-adresse>:8765`**. Am besten legst du dir die Seite als Lesezeichen
oder auf den Home-Bildschirm.

* Wähle oben eine Schicht (Früh, Spät, Nacht, Frei) und tippe dann auf die Tage, dann sind sie eingetragen.
  Tippst du noch einmal auf einen Tag, wird er wieder frei.
* Unter jedem Tag steht, **wann gedruckt wird** (🖨 04:20) und wie viele Seiten die Zeitung hat.
  So siehst du sofort, ob die Regeln passen.
* Unter **Rhythmus eintragen** kannst du ein festes Schichtmuster wie `F,F,S,S,N,N,frei,frei`
  ab einem Datum für viele Tage auf einmal eintragen. Einzelne Tage änderst du danach per Tippen.
* Mit **Jetzt drucken** oder **Nur PDF erstellen** probierst du es sofort aus.

## Wann wird gedruckt? (Regeln in `config.yaml`)

```yaml
regeln:
  - heute: F        # heute Frühschicht -> 04:20 Uhr, 1 Seite
    druck: "04:20"
    seiten: 1
  - vorher: N       # gestern Nachtschicht -> 13:00 Uhr, 2 Seiten
    druck: "13:00"
    seiten: 2
  - vorher: S       # gestern Spätschicht -> 09:15 Uhr
    druck: "09:15"
    seiten: 2
  - druck: "08:00"  # sonst (frei) -> 08:00 Uhr, 3 Seiten
    seiten: 3
```

* `vorher` ist die Schicht vom Vortag, `heute` die Schicht von diesem Tag.
* Die **erste passende** Regel gilt. Eine Regel ohne Bedingung passt immer, sie gehört also ans Ende.
* Die Zeitung enthält immer die Nachrichten **seit der letzten Ausgabe** (mindestens 12 und
  höchstens 36 Stunden zurück). Nach der Nachtschicht steht also drin, was nachts passiert ist.
* War der Pi zur Druckzeit aus, wird bis zu 3 Stunden später nachgedruckt (`nachholen_stunden`).

## Nachrichtenquellen einstellen

Öffne **`http://<pi-adresse>:8765/quellen`** (oder oben auf der Kalenderseite den Reiter „Quellen“).

* **Meine Zeitung:** Hier stehen deine Rubriken, und jede wird ein eigener Abschnitt in der Zeitung.
  Du kannst Rubriken umbenennen, mit ↑/↓ sortieren und löschen sowie einzelne Quellen entfernen.
* **Eigene Quelle hinzufügen:** Entweder eine **RSS-Adresse** (fast jede Nachrichtenseite und
  viele Lokalzeitungen und Blogs haben eine) oder einen **Suchbegriff**, z. B. „Rettungshundestaffel“.
  Ein Suchbegriff wird über Google News gesucht und liefert passende Artikel aus vielen Medien.
* **Testen:** Prüft sofort, ob die Quelle Meldungen liefert, und zeigt eine Beispiel-Schlagzeile.
* **Quellensammlungen:** Fertige Pakete nach Themen, nämlich Allgemein, Politik & Wirtschaft,
  Technik, Maker/Raspberry Pi, Wissen, Natur & Bienen, Sport, Kultur, Gute Nachrichten,
  Rettungshunde & Katastrophenschutz und Regional. Mit „Hinzufügen“ übernimmst du ein Paket als Rubrik.
  Die Pakete stehen in `zeitung/quellen_katalog.yaml`, dort kannst du auch eigene ergänzen.
* **Was dich interessiert:** Themen, die die KI höher gewichtet oder kürzt.
* Englische Quellen übersetzt die KI automatisch ins Deutsche.

Erst nach **Speichern** gilt die Auswahl, und zwar ab der nächsten Ausgabe.

## Weitere Einstellungen (`config.yaml`)

* **`wetter`**: Ort und Koordinaten.
* **`ki.modell`**: Voreingestellt ist `claude-opus-5-5`. Das kostet bei 2–3 Seiten grob
  15–20 US-Cent pro Ausgabe. Mit `claude-haiku-5-5` liegst du bei unter 1 Cent, die Texte
  sind dann etwas einfacher.

## Befehle zum Testen

```bash
cd private_zeitung
.venv/bin/python -m zeitung pdf              # Probe-PDF erstellen (liegt in ausgaben/)
.venv/bin/python -m zeitung pdf --ohne-ki    # ohne KI, nur Schlagzeilen
.venv/bin/python -m zeitung jetzt            # sofort erstellen und drucken
.venv/bin/python -m zeitung plan 14          # die nächsten 14 Tage: Schicht + Druckzeit
.venv/bin/python -m zeitung schicht 2026-12-03 N   # Schicht per Kommandozeile eintragen
journalctl -u zeitung-pruefen -n 50          # Protokoll des letzten Laufs
```

## Dateien

```
private_zeitung/
├── config.example.yaml   Vorlage für config.yaml
├── installieren.sh       Einrichtung auf dem Pi
├── requirements.txt
├── systemd/              Dienst + Timer
├── state/                (wird angelegt) schichten.json, quellen.json, status.json
├── ausgaben/             (wird angelegt) die letzten 30 PDFs
└── zeitung/
    ├── __main__.py       Kommandozeile
    ├── ausgabe.py        Ablauf: Nachrichten → KI → PDF → Druck
    ├── schichten.py      Schichten + Druckregeln
    ├── kalender.py/.html Webseite: Schichtkalender
    ├── quellen.py/.html  Webseite: Nachrichtenquellen
    ├── quellen_katalog.yaml  fertige Quellensammlungen
    ├── nachrichten.py    RSS-Feeds
    ├── ki.py             Zusammenfassung mit Claude
    ├── wetter.py         Open-Meteo
    ├── layout.py         Zeitungslayout (HTML/CSS → PDF)
    └── druck.py          Druck über CUPS
```

**Hinweis:** Die Kalenderseite hat standardmäßig kein Passwort und ist für das Heim-WLAN gedacht.
Wenn andere in deinem Netz sind, setz in `config.yaml` unter `kalender: passwort:` ein Passwort.
