# Morgenpost – deine private Morgenzeitung als Android-App

Die App erstellt dir jeden Morgen eine persönliche Zeitung. Die neuesten Nachrichten fasst
Claude zusammen, dazu kommt das Wetter. **Wann** sie kommt und **wie ausführlich** sie ist,
hängt von deiner Schicht ab. Alles läuft auf dem Handy, ein Raspberry Pi ist nicht nötig.

## Installieren

1. APK herunterladen:
   **https://github.com/Flai331/Programmieren/releases/download/morgenpost/Morgenpost.apk**
2. Auf dem Handy öffnen und die Installation erlauben („Aus unbekannten Quellen“).
3. Nach dem ersten Start: **Einstellungen → API-Schlüssel** eintragen (siehe unten) und den
   **Wetter-Ort** suchen.

Die APK ist mit demselben Schlüssel signiert wie Parkplatz-Merker und Laufplan. Neue Versionen
lassen sich deshalb einfach drüber installieren.

**Updates:** Die App schaut bei jedem Start nach einer neuen Version und fragt dich. Von Hand
geht es über **Einstellungen → „Nach Update suchen“** (dort steht auch die installierte Version).
Android fragt dann einmal „Installieren?“, beim allerersten Mal außerdem, ob die Morgenpost Apps
installieren darf. Deine Daten bleiben erhalten.

## So funktioniert es

| Reiter | Was du dort machst |
|---|---|
| **Zeitung** | Die aktuelle Ausgabe lesen. Tippst du auf eine Quellenangabe, öffnet sich der Originalartikel. Oben findest du 🕘 frühere Ausgaben, 🖨 Drucken/als PDF teilen und ⟳ für eine neue Ausgabe. |
| **Schichten** | Oben eine Schicht wählen und auf die Tage tippen. Unter jedem Tag steht, wann die Zeitung kommt. ⟳ oben trägt ein festes Muster (z. B. F F S S N N – –) für viele Wochen ein. |
| **Quellen** | Rubriken und Nachrichtenquellen festlegen. Du kannst eigene **RSS-Adressen** eintragen oder **Suchbegriffe** (über Google News, z. B. „Rettungshundestaffel“). Unter **Quellensammlungen** gibt es 20 fertige Pakete nach Themen. Antippen einer Quelle testet sie. Dort trägst du auch deine Interessen ein. |
| **Einstellungen** | Name, Wetter-Ort, Benachrichtigung, KI-Modell, API-Schlüssel und **Zeiten & Umfang** (die Regeln je Schicht). |

**Standardregeln** (unter Einstellungen → Zeiten & Umfang änderbar):
heute Frühschicht → 04:20 kurz · nach Nachtschicht → 13:00 normal · nach Spätschicht → 09:15 normal ·
heute Spätschicht → 08:30 · heute Nachtschicht → 09:30 · sonst → 08:00 ausführlich.
Die erste passende Regel von oben gilt.

Etwa 25 Minuten vor der Druckzeit holt das Handy im Hintergrund die Nachrichten seit der letzten
Ausgabe, Claude schreibt die Zeitung, und du bekommst eine Benachrichtigung.
**Hinweis:** Im Energiesparmodus verschiebt Android solche Aufgaben manchmal. Dann wird die
Ausgabe erstellt, sobald du die App öffnest. Zuverlässiger wird es, wenn du unter
Android-Einstellungen → Apps → Morgenpost → Akku die Option **„Nicht eingeschränkt“** wählst.

## Aussehen

Unter **Einstellungen → Aussehen** wählst du zwischen zwei Stilen:

* **Altes Zeitungsblatt** (Standard): eine Zeitung wie um 1890. Der Titel steht in Fraktur, darunter
  folgen doppelte Linien, eine Kopfzeile in Kapitälchen mit Ausgabennummer („No. XXXVII“) und
  „Preis: eine Tasse Kaffee“. Die Artikel stehen im Blocksatz mit Zierlinien, die Rubriken heißen
  „Vermischtes“, „Erfreuliches“ und „Witterung“. In der App ist der Text einspaltig auf vergilbtem
  Papier. **Das gedruckte A4-Blatt hat drei Spalten**, in denen der Text wie in einer echten Zeitung
  von Spalte zu Spalte und über die Seiten weiterläuft.
* **Modern**: schlicht und einspaltig.

Schriften: UnifrakturMaguntia, Old Standard TT, IM Fell English SC (alle SIL Open Font License,
siehe `fonts/`).

## Welche Quellen ab Werk dabei sind

Deutschland & Welt: tagesschau, Deutschlandfunk · Wirtschaft: tagesschau Wirtschaft ·
Technik & Wissen: heise online, tagesschau Wissen · Polizeiberichte: Polizeiinspektion Osnabrück, Polizei Braunschweig, Polizei Bremen (Presseportal) · Sport: sportschau.
Unter Quellen → **Quellensammlungen** kommen per Fingertipp viele weitere dazu, z. B. SPIEGEL,
ZEIT, FAZ, SZ, BBC, Guardian, Golem, t3n, Hackaday, netzpolitik.org, kicker, NDR, WDR, hessenschau
und rbb24, außerdem Suchbegriffe wie Rettungshunde, Imkerei oder dein Ort.

## Fehlerprotokoll

Die App schreibt mit, was bei jeder Ausgabe geklappt hat und was nicht:
- welche Quellen geliefert haben und welche nicht
- ob die KI die Zeitung geschrieben hat
- Wetter, Hintergrundstarts, Druck- und Update-Fehler
- unerwartete Abstürze

Nicht erreichbare Quellen stehen außerdem direkt in der Zeitung („Anmerkung der Redaktion“).

**Einstellungen → Fehlerprotokoll** zeigt alle Einträge. Mit **„Bericht teilen“** oder **Kopieren**
schickst du den Bericht z. B. an Claude im Chat. Das Protokoll bleibt auf dem Handy, es geht nichts
automatisch ins Internet. Der Bericht enthält keine API-Schlüssel (auch versehentlich enthaltene
werden geschwärzt), keine Schichten und keine Zeitungstexte.

## API-Schlüssel und Kosten

Für die Zusammenfassung brauchst du einen API-Schlüssel von Anthropic:
platform.claude.com → Einloggen → **API Keys** → „Create Key“ und etwas Guthaben aufladen.
Der Schlüssel wird nur auf deinem Handy gespeichert.

* **Claude Opus 5.5** (Standard): die besten Texte, ca. 15–20 Cent pro Ausgabe
* **Claude Haiku 5.5**: unter 1 Cent pro Ausgabe, die Texte sind etwas einfacher
* **Google Gemini**: kostenlos über die freie Stufe von Google, eigener Schlüssel nötig (siehe unten)
* **Ohne KI**: kostenlos, dann gibt es nur Schlagzeilen und Anrisstexte

### Kostenlos mit Google Gemini

1. **https://aistudio.google.com/app/apikey** öffnen und mit deinem Google-Konto anmelden
   (in der App: Einstellungen → Google Gemini → „Gemini-Schlüssel besorgen“).
2. „API-Schlüssel erstellen“ antippen und den Schlüssel kopieren. Eine Karte brauchst du nicht.
3. In der App unter **Einstellungen → KI-Zusammenfassung** „Google Gemini“ wählen und den
   **Gemini-Schlüssel** einfügen.

Voreingestellt ist das Modell `gemini-3.8-flash`. Meldet die App „gibt es nicht“ oder
„Kontingent erschöpft“, trag unter „Gemini-Modell“ ein anderes kostenloses Modell aus AI Studio ein.
Hinweis: Bei der kostenlosen Stufe darf Google die Eingaben (hier: Nachrichtentexte und deine
Interessen) laut seinen Bedingungen zur Verbesserung seiner Produkte verwenden.

## Technik

* Flutter, Ordner `morgenpost_app/`. Die APK baut `.github/workflows/morgenpost-apk.yml`
  (Analyse, Tests, signierter Build, Starttest im Emulator, Release `morgenpost`).
* Nachrichten: RSS/Atom (`lib/feeds.dart`), Claude per HTTP an die Messages API (`lib/claude.dart`,
  strukturierte JSON-Ausgabe), Wetter und Ortssuche über Open-Meteo (`lib/wetter.dart`).
* Hintergrund: `workmanager` (`lib/hintergrund.dart`), Benachrichtigung: `flutter_local_notifications`.
* PDF/Druck: `pdf` + `printing`. Der alte Stil mit eigenem Dreispaltensatz steht in `lib/pdf_alt.dart`, der moderne in `lib/pdf_export.dart`. Gedruckt wird über den Android-Druckdialog.
