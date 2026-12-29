# Fahrmodus – Schritt 1: Vorlesen, Karte, Einstellungen, Testnachricht

Gesamtplan: `PLAN_FAHRMODUS.md`. In diesem Schritt noch **kein** Mikrofon, kein Antworten,
kein Stummschalten, keine Anrufe. Der Knopf „Antworten“ kommt erst in Schritt 2.

## Einstellungen (ein JSON-Objekt, Kotlin speichert es als String)
`SharedPreferences` „parkplatz_config“, Schlüssel `drive` (String, JSON). Fehlt etwas → Standardwert.

```json
{
  "enabled": false,
  "apps": { "com.whatsapp": { "on": true, "level": "full", "group": "full" } },
  "senders": [ { "name": "Mama", "level": "full" } ],
  "audio": { "headphones": "", "bluetooth": "", "speaker": "" },
  "media": "auto",
  "pauseApps": ["com.audible.application"],
  "overlay": { "portrait": "top", "landscape": "right", "seconds": 10, "large": false }
}
```
- Stufen (`level`): `full` (Absender + Text vorlesen), `sender` (nur „Nachricht von X“),
  `sound` (nur kurzer Ton), `mute` (nichts, auch keine Karte). Rangfolge full > sender > sound > mute.
- Fehlt eine App in `apps`: an, `full`, Gruppe `full`.
- `audio.*`: `""` = keine Grenze, sonst Höchststufe für diese Ausgabe.
- `media`: `auto` | `pause` | `duck` | `none`.
- `overlay.portrait`: `top` | `bottom` | `bubble`; `overlay.landscape`: `left` | `right` | `top` | `bubble`.

## Stufe einer Nachricht
1. App nicht in der bekannten Liste oder `on == false` → ignorieren.
2. Grundstufe = Absenderregel (Name exakt, ohne Groß/Klein, getrimmt), sonst `group` bei Gruppenchat,
   sonst `level`.
3. Audio-Grenze: aktuelle Ausgabe bestimmen (siehe unten); ist `audio[ausgabe]` gesetzt →
   Stufe = min(Grundstufe, Grenze).
4. `mute` → nichts. Sonst Karte zeigen und je nach Stufe vorlesen bzw. Ton.

## Aktuelle Audio-Ausgabe
`AudioManager.getDevices(GET_DEVICES_OUTPUTS)`:
- Kabel/USB-Headset, oder Bluetooth-Gerät (A2DP/BLE_HEADSET/BLE_SPEAKER) dessen Adresse in
  `Config.headphones` steht → `headphones`
- anderes Bluetooth-Audiogerät → `bluetooth`
- sonst → `speaker`

## Kotlin (neue Dateien, Paket `com.klaasotte.parkplatz_merker`)
- `DriveConfig.kt`: lesen/schreiben des JSON (`Config` um `var drive: String` ergänzen),
  Hilfsfunktionen `levelFor(pkg, sender, isGroup)`, `outputKind(ctx)`, Konstante
  `MESSENGERS` (Paket → Anzeigename), Standard-`pauseApps`.
- `DriveMode.kt` (object):
  - `isActive()` = `enabled && Config.sessionActive`.
  - `onPosted(ctx, sbn)`: von `NotifListener.onNotificationPosted` aufgerufen (neu überschreiben,
    Hauptthread). Nur wenn aktiv. Überspringen: eigene App, `FLAG_GROUP_SUMMARY`, `FLAG_ONGOING_EVENT`,
    Benachrichtigungen ohne Text. Nachricht holen mit
    `NotificationCompat.MessagingStyle.extractMessagingStyleFromNotification(n)`: letzte Nachricht;
    `person == null` heißt „von mir“ → überspringen; Absender = `person.name`, Text = `text`,
    Gruppe = `isGroupConversation`, Gruppenname = `conversationTitle`. Ohne MessagingStyle:
    `EXTRA_TITLE` als Absender, `EXTRA_TEXT` als Text, keine Gruppe.
    Doppelte vermeiden: Schlüssel `pkg|absender|text` – innerhalb 3 Minuten nur einmal (Map mit Zeit).
  - `test(ctx)`: Beispiel „Anna“ / „Bin gleich da, wartest du am Eingang?“ von WhatsApp, gleiche
    Verarbeitung, aber ohne `isActive`-Prüfung.
  - `stop(ctx)`: Karte weg, Vorlesen beenden. In `CarSession.end` aufrufen.
  - Protokoll (`EventLog.info`): „Fahrmodus: Nachricht von <App> (Stufe x, Ausgabe y)“ – **ohne den
    Nachrichtentext**, nur App und Stufe.
- `Speaker.kt` (object): `TextToSpeech` einmal anlegen (Sprache Deutsch), Warteschlange.
  Vor dem Sprechen Audiofokus anfordern (`AudioFocusRequest`, Attribute
  `USAGE_ASSISTANCE_NAVIGATION_GUIDANCE` + `CONTENT_TYPE_SPEECH`):
  - `pause` → `AUDIOFOCUS_GAIN_TRANSIENT` (Player pausieren und machen danach weiter)
  - `duck` → `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`
  - `none` → kein Fokus
  - `auto` → laufende Wiedergabe über `MediaSessionManager.getActiveSessions(ComponentName(ctx,
    NotifListener::class.java))` suchen (erste mit `PlaybackState.STATE_PLAYING`); Paket in
    `pauseApps` → wie `pause`, sonst wie `duck`.
  - Nach dem letzten Satz (UtteranceProgressListener `onDone`/`onError`) Fokus freigeben.
  - `sound`: kurzer Ton (`ToneGenerator` oder Benachrichtigungston über `RingtoneManager`), gleicher Fokus.
  - Texte: full → „Nachricht von Anna: …“; Gruppe → „Anna in Familie: …“; sender → „Nachricht von Anna“.
- `DriveOverlay.kt` (object): Karte als `WindowManager`-Fenster `TYPE_APPLICATION_OVERLAY`,
  `FLAG_NOT_FOCUSABLE | FLAG_NOT_TOUCH_MODAL | FLAG_LAYOUT_IN_SCREEN`, nur wenn
  `Settings.canDrawOverlays`. Layout `res/layout/drive_card.xml`: App-Name + Absender (fett),
  Text (max 4 Zeilen), Knöpfe „Vorlesen“ (liest vollen Text, egal welche Stufe) und „✕“.
  Dunkelgrauer Hintergrund mit runden Ecken, weiße Schrift; `large` → Schrift 1,3-fach.
  - Lage nach Ausrichtung (`resources.configuration.orientation`):
    hochkant `top`/`bottom` = volle Breite oben/unten (Abstand 8 dp, unter der Statusleiste);
    quer `left`/`right` = 40 % Breite, oben am Rand; quer `top` = 60 % Breite mittig oben;
    `bubble` = runder Knopf 56 dp mit Anfangsbuchstaben am rechten Rand, Antippen klappt die Karte auf.
  - Drehen: `ComponentCallbacks` an `applicationContext` registrieren, solange die Karte sichtbar
    ist; bei `onConfigurationChanged` Lage neu setzen (`updateViewLayout`).
  - Ausblenden nach `seconds`; neue Nachricht ersetzt die alte Karte und startet die Zeit neu.
- MethodChannel (`MainActivity`): `getDriveConfig` → Map, `setDriveConfig(Map)`,
  `driveApps` → Liste installierter bekannter Messenger `{package, label}`, `driveTest`.
- Bekannte Messenger: WhatsApp `com.whatsapp`, WhatsApp Business `com.whatsapp.w4b`,
  Google Messages `com.google.android.apps.messaging`, Samsung Nachrichten
  `com.samsung.android.messaging`, Signal `org.thoughtcrime.securesms`, Telegram
  `org.telegram.messenger`, Threema `ch.threema.app`, Messenger `com.facebook.orca`,
  Instagram `com.instagram.android`, Teams `com.microsoft.teams`, Discord `com.discord`,
  Threema Libre `ch.threema.app.libre`, Threema Work `ch.threema.app.work` (beide Anzeigename „Threema“).
- Standard-`pauseApps`: Audible `com.audible.application`, Storytel `grit.storytel.app`,
  BookBeat `com.bookbeat.android`, Nextory `com.gtl.nextory`, Podimo `com.podimo`,
  Pocket Casts `au.com.shiftyjelly.pocketcasts`, ARD Audiothek `de.ard.audiothek`,
  AntennaPod `de.danoeh.antennapod`, Smart AudioBook Player `ak.alizandro.smartaudiobookplayer`,
  Voice `de.ph1b.audiobook`, Libby `com.overdrive.mobile.android.libby`,
  Onleihe `de.divibib.onleihe3`, Audiobooks.com `com.audiobooks.androidapp`.

## Dart
- `lib/native.dart`: `getDriveConfig()`, `setDriveConfig(Map)`, `driveApps()`, `driveTest()`.
- Neue Seite `lib/pages/drive_page.dart` „Fahrmodus“:
  - Schalter „Fahrmodus“ (Untertitel: „Startet, wenn dein Transmitter erkannt ist“).
  - Knopf „Testnachricht“ (`driveTest`), Hinweis „Am besten mit geöffnetem Google Maps testen“.
  - Berechtigungen (PermTile wie in `car_page.dart`): Benachrichtigungszugriff, Über anderen Apps einblenden.
  - „Apps“: je installiertem Messenger Schalter + Auswahl Stufe + Auswahl Gruppen-Stufe.
  - „Absender“: Liste (Name + Stufe), hinzufügen per Dialog, löschen per Wischen/Knopf.
  - „Audio-Ausgabe“: drei Auswahlen (Kopfhörer / Bluetooth im Auto / Lautsprecher) mit „wie App“.
  - „Musik und Hörbücher“: Auswahl automatisch / immer pausieren / immer leiser / nichts ändern;
    bei automatisch Liste „Diese Apps pausieren“ mit Hinzufügen über `AppPickerPage(returnSelection: true)`.
  - „Karte“: Hochkant oben/unten/Blase, Quer links/rechts/oben/Blase, Dauer (5–30 s),
    Schalter „Große Schrift“.
  - Jede Änderung sofort speichern (`setDriveConfig`).
  - Texte für Stufen: komplett vorlesen / nur Absender / nur Ton / stumm.
- Einstieg: Einstellungen → neuer Abschnitt „Fahrmodus“ mit ListTile → Seite.
- Anleitung: `HelpTopic.drive` + Abschnitt „Fahrmodus (Nachrichten vorlesen)“; README-Abschnitt.

## Regeln
- Texte Deutsch, „du“. In Kotlin/XML nur gerade ASCII-Anführungszeichen als Begrenzer.
- Nachrichtentexte nie ins Protokoll schreiben.
- `flutter analyze` ohne neue Fehler/Warnungen, `flutter test` grün; Test für die Stufen-Logik in Dart
  ist nicht nötig (liegt in Kotlin).
