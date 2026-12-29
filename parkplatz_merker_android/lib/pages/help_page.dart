import 'package:flutter/material.dart';

/// Abschnitte der Anleitung. Die Einstellungen verlinken gezielt hierher.
enum HelpTopic {
  start,
  detection,
  transmitter,
  appInCar,
  routineTest,
  closeApp,
  drive,
  volume,
  powerSaving,
  widgets,
  headphones,
  extras,
  problems,
}

class _Section {
  final HelpTopic topic;
  final IconData icon;
  final String title;
  final List<String> paragraphs;

  const _Section(this.topic, this.icon, this.title, this.paragraphs);
}

/// Alle Anleitungen stehen hier – neue Funktionen bekommen immer einen Abschnitt.
const _sections = <_Section>[
  _Section(HelpTopic.start, Icons.rocket_launch_outlined, 'Erste Schritte', [
    'Einmal einrichten, dann läuft alles von selbst: Einstellungen → Abschnitt „Einrichtung“. '
        'Jede rote Zeile antippen → „Erlauben“.',
    '1. Standort → „Bei Nutzung der App“.\n'
        '2. Standort „Immer zulassen“ – im nächsten Fenster wirklich „Immer zulassen“ wählen, '
        'sonst klappt es nicht bei geschlossener App.\n'
        '3. Aktivitätserkennung („Körperliche Aktivität“).\n'
        '4. Bluetooth-Suche („Geräte in der Nähe“) – nur mit Transmitter/Beacon nötig.\n'
        '5. Benachrichtigungen.\n'
        '6. Akku „Nicht eingeschränkt“. Bei Samsung die App außerdem nicht unter „Apps im Standby“ eintragen.\n'
        '7. + 8. Nur wenn sich im Auto Apps öffnen/beenden sollen: „Über anderen Apps einblenden“ und '
        '„Benachrichtigungszugriff“. Beide sind „eingeschränkte Einstellungen“ – erst wie unten freigeben.',
    'Schalter ausgegraut oder „Eingeschränkte Einstellung“? Einstellungen → „App-Info öffnen“ → '
        'oben rechts ⋮ → „Eingeschränkte Einstellungen zulassen“, dann den Schritt wiederholen.',
    'Wenn auf der Startseite kein Hinweis „Einrichtung unvollständig“ mehr steht, einfach losfahren.',
  ]),
  _Section(HelpTopic.detection, Icons.directions_car_outlined, 'So merkt sich die App dein Auto', [
    'Android meldet, wenn du im Fahrzeug bist. Dann erscheint die Benachrichtigung „Fahrt erkannt“: '
        'die App merkt sich alle 30 Sekunden die Position, sucht alle 2 Minuten kurz nach deinem '
        'Transmitter und achtet aufs Ladekabel.',
    'Beim Aussteigen nimmt sie den genauesten Hinweis: Ladekabel abgezogen → Transmitter verschwunden '
        '(Motor aus) → Aussteigen erkannt. Der Parkplatz ist die Position zu diesem Zeitpunkt. '
        'Unter dem Parkplatz steht, woran er erkannt wurde. Ziehst du das Ladekabel ab und ist kurz danach '
        'der Transmitter weg, zählt dieser Moment – auch wenn du danach noch mit Bus oder einem anderen Auto weiterfährst.',
    'Ignoriert werden Halte unter 2 Minuten (Ampel, Stau) und Fahrten unter 3 Minuten – außer dein '
        'Transmitter war dabei oder du bist mindestens 200 m gefahren (z. B. Tankstelle → Parkplatz um die Ecke). '
        'Ein langer Stau ohne Aussteigen zählt auch nicht.',
    'Ist ein Transmitter eingerichtet und wurde er während der Fahrt nie gesehen, speichert die App '
        'keinen Parkplatz – du warst dann vermutlich im Bus, Taxi oder einem anderen Auto.',
    'Falsch erkannt? Beim Parkplatz auf „Falsch erkannt“ tippen – der Eintrag wird gelöscht.',
  ]),
  _Section(HelpTopic.transmitter, Icons.bluetooth_searching, 'Transmitter oder Beacon einrichten', [
    'Die App verbindet sich nie mit dem Gerät – sie schaut nur, ob es in der Nähe ist. '
        'Dein Handy bleibt also frei für Musik und Anrufe.',
    '1. Auto an, Transmitter steckt. Handy NICHT mit dem Transmitter verbinden.\n'
        '2. Einstellungen → Gerät im Auto: „Transmitter“ → „Transmitter suchen“ → „Suche starten“.\n'
        '3. Nach ca. 15 Sekunden erscheint die Liste. Deiner hat meist das stärkste Signal '
        '(RSSI nahe 0, z. B. −45 dBm). Antippen → „Verwenden“.',
    'So testest du, ob die App deinen Transmitter sieht: Transmitter ausstecken → noch mal suchen → '
        'er darf nicht mehr erscheinen. Wieder einstecken → er ist wieder da.',
    'Nach der ersten Fahrt: Einstellungen → Diagnose → unter „Gerät“ muss „Zuletzt gesehen“ mit '
        'einer Uhrzeit während der Fahrt stehen.',
    'Taucht er nie auf? Bluetooth und Standort (GPS) müssen an sein, und kein anderes Handy darf '
        'gerade mit ihm verbunden sein.',
    'Beacon statt Transmitter: Gerät im Auto „Beacon“ wählen – funktioniert genauso, nur stromsparender '
        'und oft schneller erkannt.',
  ]),
  _Section(HelpTopic.appInCar, Icons.open_in_new, 'Apps im Auto öffnen (z. B. Blitzer.de + Spotify)', [
    'Sobald dein Transmitter/Beacon während der Fahrt erkannt wird, öffnen sich alle gewählten Apps '
        'nacheinander mit je 1,5 Sekunden Abstand. Die letzte liegt danach vorn. Das geht mit jeder App, '
        'die ein Symbol in deiner App-Übersicht hat.',
    'Ohne Transmitter/Beacon: Jede erkannte Fahrt startet die Apps – auch Bus oder Taxi.',
    '1. Einstellungen → „Im Auto: Apps & Lautstärke“ → Apps hinzufügen.\n'
        '2. „Über anderen Apps einblenden“ erlauben – nur dann gehen die Apps von selbst auf. '
        'Ohne kommt eine Benachrichtigung zum Antippen.\n'
        '3. Mit „Apps jetzt öffnen (Test)“ ausprobieren.',
    'Die Suche beginnt, wenn Android „im Fahrzeug“ erkennt – meist 1–2 Minuten nach dem Losfahren '
        '(mit Beacon oft schneller).',
  ]),
  _Section(HelpTopic.routineTest, Icons.science, 'Ganze Routine testen', [
    'Der Test spielt eine echte Fahrt nach (wie in deinen Protokollen): Transmitter gefunden, ein kurzer Aussetzer, '
        'wieder gefunden, beim Aussteigen weg. Du kannst ihn daheim durchführen – Apps gehen wirklich auf und wieder zu, '
        'die Lautstärke ändert sich wirklich.',
    'Im Auto → „Ganze Routine testen“ → „Abstand zwischen den Suchen“ wählen (5/10/20 Sekunden, Standard 10) → „Test starten“.',
    'Der Test zeigt 5 Schritte mit ✓ (ok), ✗ (fehler) oder „–“ (übersprungen):\n'
        '1. Transmitter gefunden (RSSI −51) – Apps öffnen.\n'
        '2. Suche: nicht gefunden (einzelner Aussetzer) – Apps sollen offen bleiben.\n'
        '3. Suche: gefunden (RSSI −47) – Transmitter wieder da, Apps nicht erneut öffnen.\n'
        '4. Suche: gefunden (RSSI −49) – ok.\n'
        '5. Aussteigen: Transmitter weg – Apps beenden, Lautstärke zurücksetzen.',
    'Nach dem Test: „Ergebnis kopieren“ zeigt den vollständigen Text mit allen Ereignissen – '
        'hilfreich zum Weiterschicken, wenn es nicht klappt.',
  ]),
  _Section(HelpTopic.closeApp, Icons.power_settings_new, 'Apps beim Aussteigen komplett beenden', [
    'Ist der Transmitter weg (Motor aus), werden alle Apps geschlossen. Eine einzelne verpasste Suche '
        'während der Fahrt schließt nichts.',
    'Weg 1 – Ausschaltknöpfe (empfohlen): „Benachrichtigungszugriff“ erlauben. Dann drückt die App '
        'den Ausschaltknopf in jeder Benachrichtigung – unsichtbar, auch bei gesperrtem Handy. '
        'Hat ein Knopf nur ein Symbol: Tippe auf die App in der Liste → „Ausschaltknopf“ → „Wählen“ '
        '(die App muss gerade laufen) und teste mit „Beenden jetzt testen“.',
    'Blitzer.de & Co. zeigen oft ein eigenes Widget in der Benachrichtigung mit weiteren Knöpfen. '
        'Die App sieht diese Widget-Knöpfe auch: Wähle einen → teste ihn mit dem Play-Symbol rechts. '
        'Beim richtigen geht die App aus.',
    'Weg 2 – „Beenden erzwingen“ (Fallback): Schalter „Notfalls Beenden erzwingen“ an und die '
        'Bedienungshilfe „Parkplatz-Merker: App beenden“ einschalten (Einstellungen → Bedienungshilfen → '
        'Installierte Apps). Die App öffnet dann kurz die App-Info und drückt „Beenden erzwingen“. '
        'Klappt nur bei entsperrtem Handy – sonst beim nächsten Entsperren.',
    'Die Bedienungshilfe drückt ausschließlich Knöpfe, auf denen wirklich „Beenden erzwingen“ steht.',
  ]),
  _Section(HelpTopic.drive, Icons.record_voice_over_outlined, 'Fahrmodus (Nachrichten vorlesen)', [
    'Kommt im Auto eine Nachricht, liest die App sie vor und zeigt eine Karte über der Navigation. '
        'Der Fahrmodus startet, wenn dein Transmitter erkannt ist, und endet beim Aussteigen. '
        'Du kannst per Sprache antworten.',
    '1. Einstellungen → „Fahrmodus“ → Schalter „Fahrmodus“ an.\n'
        '2. „Benachrichtigungszugriff“ erlauben (so erkennt die App die Nachrichten).\n'
        '3. „Über anderen Apps einblenden“ erlauben (für die Karte).\n'
        '4. Google Maps öffnen und „Testnachricht“ tippen. Stell dafür z. B. die Anzeigedauer höher.',
    'Antworten einrichten: Einstellungen → „Fahrmodus“ → „Mikrofon“ → „Erlauben“. Geantwortet wird '
        'als normaler Text über die Messenger-App. Geht das bei einer App nicht, fehlt der Knopf '
        '„Antworten“.',
    'Freihändig: Nach dem Vorlesen fragt die App „Antworten?“ (nur bei „komplett vorlesen“ und mit '
        '„Über anderen Apps einblenden“). Sag „Ja“, dann deine Antwort. Ohne „Freihändig fragen“ '
        'tippst du auf „Antworten“ (auf der Karte) und diktierst gleich.',
    'Senden: „Bestätigen“ liest deine Antwort vor und fragt „Senden?“. „5 s zum Abbrechen“ sendet, '
        'wenn du nicht „Stopp“ sagst. „sofort“ sendet direkt nach dem Diktat.',
    'Sprachbefehle: „Ja“, „Okay“, „Senden“ – „Nein“, „Stopp“, „Abbrechen“ – „Nochmal“ (noch mal '
        'vorlesen) – „Ändern“ (neu diktieren). Sagst du beim Diktieren nur „Stopp“ oder „Abbrechen“, '
        'wird nichts gesendet. Beim Sprechen erscheint unten eine kleine Leiste; „✕“ bricht ab, '
        'nach dem Ton hört die App zu. Nach spätestens 60 Sekunden endet der Dialog.',
    'Bildschirm teilen: Oben Google Maps, unten (quer: daneben) deine Nachrichten; die neueste hat den '
        'Knopf „Antworten“, Antippen liest vor. Dafür muss die Bedienungshilfe an sein. Teilt dein '
        'Handy nicht von selbst: Übersicht öffnen, bei Maps auf das App-Symbol tippen, „Splitscreen“ '
        'und Parkplatz-Merker wählen.',
    'Google Maps: Beim Einsteigen öffnet sich Maps (abschaltbar: „Google Maps beim Start öffnen“), '
        'Nachrichten liegen als Karte darüber. Die Startseite der App zeigt „Fahrmodus läuft“ mit '
        '„Google Maps“ und „Für diese Fahrt aus“.',
    'Ohne Auto ausprobieren: Einstellungen → „Fahrmodus“ → „Fahrmodus testen“. Dann gilt der '
        'Fahrmodus auch ohne Transmitter und bei ausgeschaltetem Schalter, echte Nachrichten werden '
        'vorgelesen. Google Maps öffnet sich und nach ein paar Sekunden kommt eine Testnachricht; deine anderen Apps '
        'und die Lautstärke bleiben unberührt. Beenden mit '
        '„Test beenden“; spätestens nach 2 Stunden endet der Test von selbst.',
    'Stufen: „komplett vorlesen“ (Absender und Text), „nur Absender“, „nur Ton“ oder „stumm“. '
        'Du stellst sie je App ein, für Gruppenchats getrennt. Eine Regel für einen Absender '
        '(Name genau wie in der Nachricht) geht vor.',
    'Audio-Ausgabe: Für Kopfhörer, Bluetooth im Auto und Lautsprecher kannst du eine Höchststufe '
        'festlegen, z. B. über Lautsprecher „nur Absender“. Als Kopfhörer zählen Kabel-Headsets und '
        'die unter „Kopfhörer wiederfinden“ gewählten Geräte.',
    'Musik und Hörbücher: „automatisch“ pausiert Hörbücher und Podcasts (Liste „Diese Apps '
        'pausieren“) und macht Musik leiser. Danach geht es weiter. Du kannst auch immer pausieren, '
        'immer leiser stellen oder nichts ändern.',
    'Karte: Hochkant oben, unten oder als Blase, quer links, rechts, oben oder als Blase. '
        'Sie passt sich beim Drehen an. Antippen der Nachricht liest sie vor, „Antworten“ diktiert eine '
        'Antwort (geht das nicht, steht dort „Vorlesen“), „✕“ schließt die Karte.',
    'In der Leiste gibt es zusätzlich einen großen Knopf „Antworten“ bzw. „Senden“. Hört die App bei '
        '„Senden?“ nichts, fragt sie einmal nach.',
    'Zuhören: Sprich erst nach dem Piepton. Die App nutzt möglichst die Spracherkennung direkt auf '
        'dem Handy (ohne Netz). Fehlt das deutsche Sprachpaket, hilft in den Handy-Einstellungen '
        'unter „Spracherkennung“ bzw. „Offline-Spracherkennung“ der Download für Deutsch.',
    'Keine Frage nach dem Vorlesen? Prüfe Mikrofon, „Über anderen Apps einblenden“, den Schalter '
        '„Freihändig fragen“ und ob eine Spracherkennung (z. B. Google) installiert ist.',
    'Kommt nichts? Prüfe die beiden Berechtigungen und die Medienlautstärke. Die Nachricht muss '
        'auch als Benachrichtigung ankommen (in der Messenger-App nicht stummgeschaltet oder '
        'abgeschaltet). Ist die Vorschau ausgeblendet, kann die App den Text nicht lesen.',
  ]),
  _Section(HelpTopic.volume, Icons.volume_up_outlined, 'Lautstärke im Auto anpassen', [
    'Mit dem Lautstärke-Profil stellst du Medien, Klingelton und Benachrichtigungen auf feste Werte um, '
        'wenn du einsteigst – z. B. Medien auf 70 %, Klingelton normal, Benachrichtigungen lautlos. '
        'Beim Aussteigen wird alles zurückgesetzt.',
    'Ohne Transmitter/Beacon: Das Profil gilt für jede erkannte Fahrt.',
    'Um Lautstärke auf 0 (lautlos) zu stellen oder den Klingelmodus auf „Lautlos“ zu schalten, '
        'brauchst du „Nicht-stören-Zugriff“ (Einstellungen → Benachrichtigungen → „Nicht-stören-Zugriff“).',
    'Jede Änderung wird sofort gespeichert. Mit den Test-Knöpfen prüfst du, ob es so klingt, wie du es willst.',
  ]),
  _Section(HelpTopic.powerSaving, Icons.battery_saver_outlined, 'Energiesparmodus im Auto (Samsung)', [
    'Android lässt Apps den Energiesparmodus nicht selbst umschalten. Bei Samsung geht es trotzdem '
        'automatisch – mit den eingebauten „Modi und Routinen“. Weil der Parkplatz-Merker Blitzer.de '
        'beim Einsteigen öffnet und beim Aussteigen beendet, dient Blitzer.de als Auslöser.',
    '1. Samsung-Einstellungen → „Modi und Routinen“ → Reiter „Routinen“ → „+“.\n'
        '2. „Wenn“ → „+“ → „App geöffnet“ → Blitzer.de PRO auswählen.\n'
        '3. „Dann“ → „+“ → „Akku“ → „Energiesparmodus“ → „Aus“.\n'
        '4. „Speichern“, Namen vergeben (z. B. „Auto“).',
    'Wird Blitzer.de beendet, endet die Routine und Samsung stellt den Energiesparmodus automatisch '
        'wieder her (so, wie er vorher war).',
    'Wichtig: Samsung prüft bei „App geöffnet“ meist die App im Vordergrund. Wechselst du während der '
        'Fahrt in eine andere App, kann der Energiesparmodus zwischendurch wieder angehen. Liegt '
        'Blitzer.de vorn (in „Im Auto“ als letzte App in der Liste), klappt es am besten.',
    'Probier es einmal im Stand aus: „Im Auto“ → „Apps jetzt öffnen“ → der Energiesparmodus muss '
        'ausgehen; „Beenden jetzt testen“ → er muss wieder angehen.',
  ]),
  _Section(HelpTopic.widgets, Icons.widgets_outlined, 'Widgets und Schnelleinstellung', [
    'Widget „Mein Auto“: Startbildschirm lange drücken → Widgets → Parkplatz-Merker → „Mein Auto“ '
        'hinziehen. Es zeigt eine kleine Karte, seit wann das Auto dort steht, Adresse und Notiz, '
        'dazu „Navigation“ und „Hier geparkt“. Nach dem Aussteigen aktualisiert es sich nach etwa '
        '1 Minute von selbst. Größe ändern: Widget lange drücken → Rahmen ziehen. Ab etwa 3 Zeilen '
        'Höhe zeigt es eine große Karte oben, darunter Adresse und Knöpfe.',
    'Kleines Widget „Hier geparkt“: merkt mit einem Tipp die aktuelle Position.',
    'Schnelleinstellung: Benachrichtigungsleiste ganz herunterziehen → Stift/Bearbeiten → '
        '„Hier geparkt“ in die aktiven Kacheln ziehen.',
  ]),
  _Section(HelpTopic.headphones, Icons.headphones, 'Kopfhörer wiederfinden', [
    'Verbindest du deine Kopfhörer mit dem Handy, merkt sich die App den Ort, wenn sie sich '
        'trennen – auch wenn die App geschlossen ist. So findest du verlorene Kopfhörer wieder.',
    'Einrichten: Kopple deinen Kopfhörer normal in den Bluetooth-Einstellungen. Dann öffne in '
        'der App das Kopfhörer-Symbol oben auf der Startseite (oder Einstellungen → Kopfhörer) → '
        '„Kopfhörer hinzufügen“ → Gerät wählen. Voraussetzungen: Standort „Immer zulassen“ und '
        '„Geräte in der Nähe“.',
    'Wiederfinden: Kopfhörer-Seite zeigt eine kleine Karte mit dem Ort, wo das Handy war, als '
        'sich deine Kopfhörer trennten. Der Ort ist dort, wo dein Handy war – die Kopfhörer '
        'liegen meist in der Nähe (Bluetooth reicht ca. 10 m). Tippe „Navigation“, um in Google '
        'Maps hin zu gehen.',
    'Testen: Kopfhörer verbinden → dann ausschalten oder ins Case legen. Nach ein paar Sekunden '
        'steht auf der Kopfhörer-Seite „Getrennt am …“ mit der Karte und dem Ort.',
  ]),
  _Section(HelpTopic.extras, Icons.sticky_note_2_outlined, 'Parkplatz eingeben, Notiz, Foto, Parkschein, Verlauf', [
    'Parkplatz selbst eingeben (z. B. GPS war ungenau oder du trägst ihn später nach): auf der Startseite '
        'unten den Stift-Knopf neben „Hier geparkt“ antippen. Adresse eintippen und suchen – oder die Karte '
        'verschieben bzw. antippen, bis die rote Nadel auf deinem Auto steht – dann „Hier steht mein Auto“.',
    'Notiz und Foto: beim Parkplatz auf „Notiz“ bzw. „Foto“ tippen (z. B. „Parkhaus Ebene 3, Platz 112“).',
    'Parkschein: „Parkschein“ → wählen, wie lange er gilt (30 Minuten bis 4 Stunden) oder „Uhrzeit wählen …“. '
        'Beim Parkplatz steht dann „Parkschein bis 15:30 · noch 1 Std 5 Min“. Die Erinnerung kommt so früh, dass du zu Fuß rechtzeitig am Auto bist: '
        'Die App schätzt aus deinem Standort die Gehzeit (ca. 4,5 km/h) und erinnert dich mit 5 Minuten '
        'Puffer – mindestens 10 Minuten vor Ablauf. Ohne Standort: 15 Minuten vorher.',
    'Verlauf: Uhr-Symbol oben – die letzten 30 Parkplätze. Wischen oder „Falsch erkannt“ löscht einen Eintrag.',
    'Navigation zum Auto öffnet den Fußweg in Google Maps (sonst eine andere Karten-App).',
  ]),
  _Section(HelpTopic.problems, Icons.bug_report_outlined, 'Probleme? Diagnose', [
    'App aktualisieren: Einstellungen → ganz unten „App aktualisieren“. Die neueste Version wird direkt '
        'in der App geladen und installiert. Beim ersten Mal einmal „Apps aus dieser Quelle installieren“ '
        'erlauben und „Aktualisieren“ bestätigen – danach aktualisiert Android meist ohne Nachfrage '
        '(ab Android 12). Deine Parkplätze und Einstellungen bleiben erhalten. Blockiert Google Play '
        'Protect die Installation: Play Store → Profilbild → Play Protect → Zahnrad → „Apps mit Play '
        'Protect scannen“ kurz aus, danach wieder an. Welche Version installiert ist, steht unter dem Knopf.',
    'Einstellungen → Diagnose zeigt die letzten 100 Ereignisse (Fahrten, Suchen mit Signalstärke, '
        'Ladekabel, Standorte), die Berechtigungen und ob dein Transmitter gesehen wurde.',
    'Oben rechts „Kopieren“ tippen und den Text weiterschicken – daran lässt sich fast jedes Problem erkennen.',
    'Häufigste Ursachen: Standort nicht auf „Immer zulassen“, Akku eingeschränkt, oder die App wurde '
        'über „Beenden erzwingen“ gestoppt (dann einmal öffnen).',
  ]),
];

/// Anleitung zu allen Funktionen. [open] klappt einen Abschnitt direkt auf.
class HelpPage extends StatelessWidget {
  final HelpTopic? open;

  const HelpPage({super.key, this.open});

  static Future<void> show(BuildContext context, [HelpTopic? open]) {
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HelpPage(open: open)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Anleitung')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          for (final s in _sections)
            ExpansionTile(
              key: PageStorageKey(s.topic),
              leading: Icon(s.icon),
              title: Text(s.title),
              initiallyExpanded: s.topic == open,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final p in s.paragraphs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(p, style: theme.textTheme.bodyMedium?.copyWith(height: 1.4)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
