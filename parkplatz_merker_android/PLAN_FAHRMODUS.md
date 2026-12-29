# Parkplatz-Merker – Plan „Fahrmodus“ (Nachrichten vorlesen und per Sprache beantworten)

Wie der frühere Fahrmodus von Google Maps: Im Auto werden Nachrichten vorgelesen, eine Karte
liegt über der Navigation, und du antwortest per Sprache – verschickt wird ganz normaler Text.

## Wann aktiv
- An, sobald dein Transmitter erkannt ist (Auto-Sitzung beginnt, wie Blitzer.de); aus beim Aussteigen.
- Hauptschalter „Fahrmodus“ in den Einstellungen (Standard: aus, bis du ihn einrichtest).

## Apps
- WhatsApp, WhatsApp Business, Google Messages (SMS/RCS), Samsung Nachrichten, Signal, Telegram,
  Threema, Facebook Messenger, Instagram (Direktnachrichten), Microsoft Teams, Discord.
- Nur installierte Apps erscheinen in der Liste; jede einzeln an/aus.
- Erkannt über den Benachrichtigungszugriff (hat die App schon). Absender, Text, Gruppenname
  kommen aus der Nachricht in der Benachrichtigung; doppelte Meldungen werden herausgefiltert.

## Ankündigung (alles optional einstellbar)
- Standard für jede App: **komplett vorlesen** („Nachricht von Anna: Bin gleich da.“) + Karte.
- Stufen: komplett vorlesen / nur Absender („Nachricht von Anna“, Text auf „Vorlesen“) / nur Ton / stumm.
- Einstellbar **pro App** und **pro Absender** (Absender überschreibt App).
- **Gruppenchats**: pro App eigene Stufe; Standard wie Einzelchats (also **an**), auf Wunsch aus.
- Optional **je Audio-Ausgabe**: z. B. „nur vorlesen, wenn Kopfhörer verbunden“, „über Lautsprecher
  nur Absender“. Ohne Regel gilt die Stufe der App.
- **Musik/Hörbuch beim Vorlesen** – einstellbar:
  - **Automatisch** (Standard): Hörbuch/Podcast wird **pausiert**, Musik wird **leiser**; danach geht es weiter.
    Erkannt über die gerade spielende App (z. B. Audible, Storytel, BookBeat, Nextory, Podimo,
    Pocket Casts, Google Podcasts-Nachfolger) und – wo die App es meldet – ob gerade Sprache läuft.
    Die Liste „Diese Apps pausieren“ ist einstellbar (z. B. Spotify bei Hörbüchern hinzufügen).
  - **Immer pausieren** / **Immer leiser** / **Nichts ändern**.

## Karte über der Navigation (Overlay)
- **Hochkant und quer**: Die Karte passt sich an, wie das Handy in der Halterung steht.
  - Hochkant: schmale Karte **oben** (Standard) / **unten** / kleine **Blase** am Rand – volle Breite.
  - Quer: schmale Karte **links** / **rechts** (Standard) / **oben** / **Blase** – nur ca. 40 % der
    Breite, damit die Karte von Maps sichtbar bleibt.
  - Dreht sich das Handy, während die Karte zu sehen ist, springt sie an die passende Stelle.
- Dauer bis zum Ausblenden (Standard 10 s); Schriftgröße (normal / groß).
- Inhalt: App-Symbol, Absender, Text, große Knöpfe **Vorlesen**, **Antworten**, **X**.
- Google Maps bleibt darunter sichtbar und bedienbar.

## Antworten per Sprache (einstellbar)
- Standard **freihändig**: nach dem Vorlesen „Antworten?“ – ca. 5 s Mikrofon an.
  „Ja“ → du sprichst → die App liest deinen Text vor → je nach Einstellung:
  - **Bestätigen** (Standard): „Senden?“ → „Ja“ schickt, „Nein“/„Ändern“ verwirft/neu diktieren.
  - **Senden mit Abbruchzeit**: sendet nach 5 s automatisch, außer du sagst „Stopp“.
  - **Direkt senden**.
- Alternativ: Mikrofon nur nach Antippen von „Antworten“.
- Sprachbefehle: „Ja“, „Nein“, „Antworten“, „Nochmal“ (vorlesen), „Stopp“.
- Gesendet wird über die Antworten-Funktion der jeweiligen App (wie bei Android Auto) – als Text.
- Neue Berechtigung: **Mikrofon**.

## Extras
1. **Andere Benachrichtigungen stumm**: eigener Modus „Parkplatz-Merker: Fahren“ („Bitte nicht
   stören“), an/aus mit der Auto-Sitzung. Die gewählten Messenger liest die App selbst vor.
   (Erlaubnis „Bitte nicht stören“ hat die App schon.)
2. **Automatische Antwort**: einmal pro Chat und Fahrt, Text einstellbar („Ich fahre gerade,
   melde mich später.“), pro App/Absender an/aus; Gruppen einstellbar, Standard **an**.
3. **Anrufe ansagen**: „Anruf von Anna“ vorlesen; annehmen/ablehnen per Sprache oder großem Knopf.
   Neue Berechtigungen: Telefon und Kontakte (für den Namen).

## Umsetzung in Schritten (jeweils eigene APK zum Testen)
1. Nachrichten erkennen + vorlesen + Karte + Einstellungen pro App/Absender/Audio-Ausgabe.
2. Antworten per Sprache (freihändig + Antippen, drei Sende-Arten).
3. Andere Benachrichtigungen stumm + automatische Antwort.
4. Anrufe ansagen.

## Offene Risiken (werden am Pixel getestet)
- Mikrofon im Hintergrund: Android erlaubt es nur, wenn die App sichtbar ist. Die Karte über
  Maps sollte dafür reichen; sonst öffnet „Antworten“ kurz ein Fenster der App.
- Manche Apps (z. B. Instagram, Teams) bieten keine Antworten-Funktion in der Benachrichtigung –
  dort nur vorlesen.
- Anrufe annehmen per App klappt nicht auf jedem Handy gleich.

## Regeln
- Anleitung in der App (`help_page.dart`, neuer Abschnitt „Fahrmodus“) + README.
- Texte Deutsch, „du“. In Kotlin/XML nur gerade ASCII-Anführungszeichen als Begrenzer.
