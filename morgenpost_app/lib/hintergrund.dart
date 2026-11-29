import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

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
final _benachrichtigungen = FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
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
