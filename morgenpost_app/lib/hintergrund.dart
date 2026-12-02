import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'absturz.dart';
import 'drucker.dart';
import 'modelle.dart';
import 'protokoll.dart';
import 'redaktion.dart';
import 'stand.dart';

/// Hintergrund: Android startet die Aufgabe kurz vor der Druckzeit, sie erstellt
/// die Ausgabe und meldet sich mit einer Benachrichtigung. Danach plant sie den
/// nächsten Termin. Android kann solche Aufgaben im Energiesparmodus etwas
/// verschieben – öffnest du die App, wird eine fällige Ausgabe sofort erstellt.

const _aufgabe = 'morgenpost_ausgabe';
const _tag = 'morgenpost';

/// Nachholen: Ausgabe nach KI-Störung mit KI neu setzen oder Druck wiederholen
const _nachholen = 'morgenpost_nachholen';
final _benachrichtigungen = FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    imHintergrund = true;
    nachholenPlanen = nachholenEinplanen;
    if (task == _nachholen) {
      try {
        await nachholen(await AppStand.laden());
      } catch (e) {
        await Protokoll.fehler('Hintergrund', 'Nachholen: $e');
      }
      return true;
    }
    try {
      final stand = await AppStand.laden();
      final jetzt = DateTime.now();
      if (stand.istFaellig(jetzt) && await stand.sperren()) {
        try {
          await Protokoll.info('Hintergrund', 'Gestartet, Ausgabe ist fällig');
          final a = await erstelleAusgabe(stand);
          if (stand.einstellungen.benachrichtigung) await zeigeBenachrichtigung(a, stand.einstellungen.titel);
        } finally {
          await stand.entsperren();
        }
      }
      await plane(stand, ausHintergrund: true);
      return true;
    } catch (e) {
      debugPrint('MORGENPOST HINTERGRUND: $e');
      await Protokoll.fehler('Hintergrund', e);
      return false; // Android versucht es später erneut
    }
  });
}

Future<void> hintergrundStarten() async {
  await Workmanager().initialize(callbackDispatcher);
  nachholenPlanen = nachholenEinplanen;
  await _benachrichtigungen.initialize(
    const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
  );
}

Future<bool> erlaubnisFuerBenachrichtigungen() async {
  final android = _benachrichtigungen
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  return await android?.requestNotificationsPermission() ?? true;
}

/// Plant die Hintergrundaufgabe für die nächste Ausgabe.
Future<void> plane(AppStand stand, {bool ausHintergrund = false}) async {
  final jetzt = DateTime.now();
  final start = stand.naechsterStart(jetzt);
  // Innerhalb der laufenden Aufgabe darf sie sich nicht selbst ersetzen,
  // daher bekommt jeder Termin einen eigenen Namen. Alte Termine sind harmlos:
  // sie prüfen nur, ob etwas fällig ist, und planen neu.
  if (!ausHintergrund) await Workmanager().cancelByTag(_tag);
  // Nur ins Protokoll, wenn sich der Termin geändert hat (sonst bei jeder Änderung)
  final text = 'Nächster Start geplant: ${kurzesDatum(start)} ${uhrzeit(start)}';
  try {
    final p = await SharedPreferences.getInstance();
    if (p.getString('plan_protokolliert') != text) {
      await p.setString('plan_protokolliert', text);
      await Protokoll.info('Hintergrund', text);
    }
  } catch (_) {}
  await Workmanager().registerOneOffTask(
    '$_aufgabe-${start.millisecondsSinceEpoch ~/ 60000}',
    _aufgabe,
    tag: _tag,
    initialDelay: start.difference(jetzt),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingWorkPolicy.keep,
  );
}

Future<void> zeigeBenachrichtigung(Ausgabe a, String titel) async {
  final aufmacher = (a.inhalt['aufmacher'] as Map?)?['titel'] as String? ?? '';
  await _benachrichtigungen.show(
    1,
    '$titel ist da ☕',
    aufmacher.isEmpty ? 'Deine Ausgabe für heute liegt bereit.' : aufmacher,
    const NotificationDetails(
      android: AndroidNotificationDetails(
        'ausgabe',
        'Neue Ausgabe',
        channelDescription: 'Meldet, wenn die Morgenzeitung fertig ist',
        importance: Importance.defaultImportance,
      ),
    ),
  );
}

/// Plant einen Nachholversuch (eigener Tag, damit `plane` ihn nicht streicht).
Future<void> nachholenEinplanen(Duration nach, {bool nurWlan = false}) => Workmanager().registerOneOffTask(
      '$_nachholen-${DateTime.now().millisecondsSinceEpoch}',
      _nachholen,
      tag: _nachholen,
      initialDelay: nach,
      constraints: Constraints(networkType: nurWlan ? NetworkType.unmetered : NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );

/// Nur für die heutige Ausgabe und höchstens 6 Stunden danach (wer später
/// erst ins WLAN kommt, hat die Zeitung längst gelesen).
Future<void> nachholen(AppStand stand) async {
  final jetzt = DateTime.now();
  final a = stand.neuesteEchte;
  if (a == null || a.datum != isoDatum(jetzt) || jetzt.difference(a.erstellt) > const Duration(hours: 6)) return;
  if (!await stand.sperren()) return;
  try {
    final e = stand.einstellungen;
    if (a.ohneKi && e.mitKi && await kiVersuche(a.datum) > 0) {
      await Protokoll.info('Hintergrund', 'Neuer Versuch mit KI');
      final neu = await erstelleAusgabe(stand, nachbessern: true);
      if (!neu.ohneKi && e.benachrichtigung) await zeigeBenachrichtigung(neu, e.titel);
      return;
    }
    final p = await SharedPreferences.getInstance();
    await p.reload();
    if (e.zustellung == 'drucker' && p.getString('gedruckt_datum') != a.datum) {
      await Protokoll.info('Hintergrund', 'Druck wird nachgeholt');
      await zustellen(a, e, mitDatei: false, speichern: stand.speichern);
    }
  } finally {
    await stand.entsperren();
  }
}
