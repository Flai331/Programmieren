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
| **Zeitung** | Die aktuelle Ausgabe lesen. Tippst du auf eine Quellenangabe, öffnet sich der Originalartikel. Oben findest du 🕘 frühere Ausgaben, das Scan-Symbol zum **Wegstreichen** (siehe unten), 🖨 Drucken/als PDF teilen und ⟳ für eine neue Ausgabe. |
| **Schichten** | Oben eine Schicht wählen und auf die Tage tippen. Unter jedem Tag steht, wann die Zeitung kommt. ⟳ oben trägt ein festes Muster (z. B. F F S S N N – –) für viele Wochen ein. |
| **Quellen** | Rubriken und Nachrichtenquellen festlegen. Du kannst eigene **RSS-Adressen** eintragen oder **Suchbegriffe** (über Google News, z. B. „Rettungshundestaffel“). Unter **Quellensammlungen** gibt es 20 fertige Pakete nach Themen. Antippen einer Quelle testet sie. Dort trägst du auch deine Interessen ein. |
| **Einstellungen** | Name, Wetter-Ort, Benachrichtigung, KI-Modell, API-Schlüssel und **Zeiten & Umfang** (die Regeln je Schicht). |

**Standardregeln** (unter Einstellungen → Zeiten & Umfang änderbar):
heute Frühschicht → 04:20 · nach Nachtschicht → 13:00 · nach Spätschicht → 09:15 ·
heute Spätschicht → 08:30 · heute Nachtschicht → 09:30 (je 3 Seiten) · sonst → 08:00 (4 Seiten).
Jede Ausgabe hat **mindestens 3 Seiten Nachrichten** (höchstens 5). Schreibt die KI zu wenig, füllt
„In aller Kürze“ mit weiteren Schlagzeilen auf. Dazu kommt immer die **Rätselseite** (siehe unten).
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

Schriften: UnifrakturMaguntia, Old Standard TT, IM Fell English SC und die Schachfiguren aus
Noto Sans Symbols 2 (alle SIL Open Font License, siehe `fonts/`).

## Titelseite wie um 1890

Die erste Seite sieht aus wie ein illustriertes Blatt um 1890:
* oben „Morgen-Ausgabe“ zwischen Schnörkeln, darunter der Titel in Fraktur auf einem **geschwungenen
  Zierband** mit Schwalbenschwanz-Enden,
* die Datumszeile „1. Jahrgang · Montag, den 30. November 2026. · Nr. 11“ zwischen doppelten Linien,
* das **Foto zum Aufmacher** über zwei Spalten, mit kräftigem schwarzem Rahmen,
* oben rechts wie die Anzeigenkästen von damals das **Inhaltsverzeichnis** und die **Witterung** in
  gepunkteten Doppelrahmen,
* unten das **Feuilleton „unter dem Strich“** („Erfreuliches“).

**Fotos:** Die App nimmt das Foto, das die Nachrichtenquelle zum Artikel mitliefert (aus dem Feed), in
Farbe. Das gilt für den Aufmacher und bis zu drei weitere Artikel. Fotos kommen **zusätzlich** zum Text:
Ihre Fläche wird auf den Umfang aufgeschlagen, die Zeitung hat dann eher eine Seite mehr, der Text wird
nicht weniger. Ohne Foto im Feed steht dort einfach Text.

Überschriften stehen in einer schmalen, kräftigen Groteskschrift (League Gothic, nach der Alternate
Gothic von 1903), in Versalien und spaltenbreit. Der Blocksatz wird **deutsch getrennt**
(`lib/silben.dart`), damit die schmalen Spalten keine großen Wortlücken bekommen.

## Jeden Morgen drucken oder als Datei speichern

Einstellungen → **Drucken & Speichern**:
* **Nur in der App** (Standard), gedruckt wird per Hand über 🖨.
* **Als PDF-Datei speichern**: jede Ausgabe landet als `Morgenpost-JJJJ-MM-TT.pdf` in
  `Download/Morgenpost` (die letzten 30 bleiben liegen).
* **Automatisch drucken**: Die App schickt die Zeitung direkt an den **Netzwerkdrucker**, ohne
  Druckdialog, auch im Hintergrund. Den Drucker findet „Drucker im WLAN suchen“: Das Handy klopft im eigenen WLAN alle Adressen auf dem
  Druckerport 631 an und zeigt die Drucker mit Namen, antippen genügt. Alternativ trägst du die IP-Adresse von Hand ein. Mit
  „Drucker prüfen“ siehst du, ob er antwortet und was er kann, „Letzte Ausgabe drucken“ ist der
  Probedruck. Verwendet wird **IPP** (das sprechen alle WLAN-Drucker mit AirPrint/Mopria), bevorzugt
  als PDF, sonst als PWG-Raster. Beidseitig, wenn der Drucker es kann. Automatisch wird höchstens
  einmal am Tag gedruckt. Eine neu gesetzte Ausgabe druckst du über das Menü 🖨 → „An
  Netzwerkdrucker“. Das Handy muss im selben WLAN sein. Klappt der Druck nicht, steht der Grund im
  Fehlerprotokoll und die PDF-Datei liegt trotzdem im Ordner.
* Ist der Drucker morgens nicht erreichbar (Handy noch in mobilen Daten, Drucker aus), versucht die App
  es alle 20 Minuten noch einmal, sobald das Handy im WLAN ist (höchstens 4-mal, nur am selben Tag).
  Hat der Router dem Drucker eine neue IP-Adresse gegeben, findet die App ihn über seinen Namen wieder.
* Kann der Drucker kein PDF, bekommt er Bilder der Seiten (PWG-Raster). Verlangt er 600 dpi, rendert die
  App mit 300 dpi und rechnet beim Packen hoch – sonst reicht der Speicher eines Handys nicht. Stürzt das
  Umwandeln trotzdem einmal ab, nimmt die App beim nächsten Mal eine kleinere Auflösung.
* Nach dem Senden fragt die App etwa eine Minute lang nach, was aus dem Auftrag wird. Bricht der
  Drucker ab (z. B. „Datei nicht lesbar“, Papier leer, Papierstau), steht das mit Grund im Fehlerprotokoll.
  Jeder Druck, auch der per Hand, wird protokolliert.
* Drucker, die nur verschlüsselt arbeiten (HTTP 426 „Upgrade Required“), werden automatisch über
  **ipps** angesprochen. Ihr selbst ausgestelltes Zertifikat wird nur im Heimnetz akzeptiert.

## Die kleine Börsenschule

Vor der Rätselseite steht immer eine Seite Börsenwissen für Einsteiger. Es gibt 45 Lektionen in fester
Reihenfolge, eine pro Ausgabe. Sie beginnen bei „Was ist eine Aktie?“ und gehen über Depot, ETF,
Sparplan, Kosten und Ordertypen bis zu Anleihen, Steuern (Abgeltungsteuer, Sparerpauschbetrag),
Kennzahlen und Strategien wie Buy and Hold oder Rebalancing. Eine neu gesetzte Ausgabe behält
ihre Lektion. Die KI schreibt zu jeder Lektion eine Erklärung, ein Rechenbeispiel, einen
„Merke“-Kasten und ein kleines Lexikon. Ohne KI erscheint eine Kurzfassung und ein Ausblick auf die
nächsten Lektionen. Das Ganze ist keine Anlageberatung.

## Rätselseite (letzte Seite)

* **Schachaufgabe:** das kostenlose „Puzzle des Tages“ von lichess.org (Stellung und Lösung in
  deutscher Notation). Ist lichess nicht erreichbar, kommt eine Aufgabe aus der eingebauten
  Sammlung klassischer Mattbilder (alle per Test geprüft).
* **Comic:** ein Streifen aus vier Bildern mit Inspektor Grübel und Wachtmeister Plump. Den Text
  schreibt die KI jeden Tag neu, die Figuren zeichnet die App.
* **Kriminalrätsel:** ein kurzer Fall zum Mitraten im Stil um 1890, von der KI erfunden.
* Die Auflösungen stehen kopfüber am Fuß der Seite. Ohne KI kommen Comic und Krimi aus einer
  kleinen eingebauten Sammlung.

## Artikel wegstreichen

Streich auf dem Ausdruck alles durch, was dich nicht interessiert (ein dickes Kreuz reicht). Dann
tippst du in der Zeitung oben auf das **Scan-Symbol** und fotografierst die Seiten (oder wählst Fotos
aus der Galerie). Die KI (Gemini oder Claude) erkennt die gestrichenen Artikel und schlägt zu jedem
eine Themenart vor, z. B. „Fußball-Transfergerüchte“. Was du bestätigst, landet bei
Quellen → **„Bitte weniger davon“**. Die gestrichenen Artikel selbst kommen nicht wieder.
Mit **„Merken und Zeitung neu setzen“** wird die heutige Ausgabe sofort ohne diese Artikel neu
erstellt, mit anderen Meldungen an ihrer Stelle.
Die Fotos werden nur an die eingestellte KI geschickt und nicht gespeichert.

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
- unerwartete Abstürze: auch harte Abstürze (zu wenig Speicher, Fehler in Android), die die App selbst
  nicht mehr aufschreiben kann. Beim nächsten Start trägt sie nach, was gerade lief (z. B. „Senden an
  den Netzwerkdrucker“) und, ab Android 11, warum Android sie beendet hat.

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
Ist Gemini überlastet (503) oder die Verbindung still, probiert die App höchstens 5 Minuten lang die
Ersatzmodelle. Danach erscheint die Zeitung zunächst ohne KI. Nach 12 Minuten (bis zu 2-mal) setzt
die App sie mit KI neu, und automatisch gedruckt wird erst danach.
Hinweis: Bei der kostenlosen Stufe darf Google die Eingaben (hier: Nachrichtentexte und deine
Interessen) laut seinen Bedingungen zur Verbesserung seiner Produkte verwenden.

## Technik

* Flutter, Ordner `morgenpost_app/`. Die APK baut `.github/workflows/morgenpost-apk.yml`
  (Analyse, Tests, signierter Build, Starttest im Emulator, Release `morgenpost`).
* Nachrichten: RSS/Atom (`lib/feeds.dart`), Claude per HTTP an die Messages API (`lib/claude.dart`,
  strukturierte JSON-Ausgabe), Wetter und Ortssuche über Open-Meteo (`lib/wetter.dart`).
* Hintergrund: `workmanager` (`lib/hintergrund.dart`), Benachrichtigung: `flutter_local_notifications`.
* PDF/Druck: `pdf` + `printing`. Der alte Stil mit eigenem Dreispaltensatz steht in `lib/pdf_alt.dart`, der moderne in `lib/pdf_export.dart`. Gedruckt wird über den Android-Druckdialog.
