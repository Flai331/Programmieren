import 'package:flutter/foundation.dart' show visibleForTesting;

import '../models/models.dart';
import '../utils/feedback_service.dart';
import 'personalization_service.dart';
import 'tapo_klap.dart';

/// Der Wärmeschrank-Stecker, wie die App ihn benutzt.
///
/// Die Kopplung ist bewusst um das **Schreiben** gebaut und nicht um das
/// Horchen. Der Grund steht in einem Satz: Wer den Eimer hineinstellt, steht
/// in dem Moment neben dem Schrank und damit im richtigen WLAN – danach nicht
/// mehr. Also wird genau dann alles erledigt, was später nicht mehr geht:
/// einschalten und **die Abschaltzeit in den Stecker schreiben**. Was danach
/// passiert, braucht kein Handy mehr.
///
/// Darum gibt es hier auch keine Hintergrund-Abfrage. Sie würde Akku kosten
/// und fast nie im richtigen Augenblick laufen. Die Meldung „der Stecker ist
/// an" kann die Tapo-App selbst, über TP-Links Cloud, von überall – das
/// können wir nicht besser machen, nur schlechter.
class TapoService {
  static final TapoService _instance = TapoService._internal();
  TapoService._internal();
  factory TapoService() => _instance;

  final PersonalizationService _einstellungen = PersonalizationService();

  /// Nur für Tests: woher der Client kommt. So kann ein vorgetäuschter
  /// Stecker auf 127.0.0.1 untergeschoben werden, ohne dass dieser Dienst
  /// etwas von Ports wissen muss.
  @visibleForTesting
  TapoKlap Function(String host, TapoCredentials zugang)? clientFactory;

  /// Welche Sprache der Stecker beim letzten Handschlag sprach – für die
  /// Diagnose. Null, solange keiner gelang.
  String? protokoll;

  // ── Einrichtung ────────────────────────────────────────────────

  String get host => _einstellungen.text(AppTexts.tapoHost, '');

  TapoCredentials? get _zugang => TapoCredentials.fromHex(
        _einstellungen.text(AppTexts.tapoAuthV2, ''),
        _einstellungen.text(AppTexts.tapoAuthV1, ''),
      );

  /// Ist ein Stecker eingerichtet? Ohne Adresse **und** Zugang wird nichts
  /// gefragt – und schon gar nicht ins Netz gegriffen.
  bool get isConfigured => host.isNotEmpty && _zugang != null;

  /// Adresse und Zugangsdaten übernehmen.
  ///
  /// Das Passwort wird hier zu Hashes und danach fallen gelassen: gespeichert
  /// wird nur, was das lokale Protokoll braucht. Mit den Hashes kommt man an
  /// den Stecker, aber nicht ins TP-Link-Konto.
  Future<void> save({
    required String host,
    required String mail,
    required String password,
  }) async {
    final zugang = TapoCredentials.derive(mail: mail, password: password);
    await _einstellungen.setText(AppTexts.tapoHost, host.trim());
    await _einstellungen.setText(AppTexts.tapoAuthV2, zugang.hexV2);
    await _einstellungen.setText(AppTexts.tapoAuthV1, zugang.hexV1);
    FeedbackService.logUserAction('Wärmeschrank-Stecker eingerichtet');
  }

  Future<void> forget() async {
    await _einstellungen.setText(AppTexts.tapoHost, '');
    await _einstellungen.setText(AppTexts.tapoAuthV2, '');
    await _einstellungen.setText(AppTexts.tapoAuthV1, '');
    protokoll = null;
    FeedbackService.logUserAction('Wärmeschrank-Stecker entfernt');
  }

  // ── Fragen und schalten ────────────────────────────────────────

  /// Was der Stecker gerade sagt.
  Future<TapoResult<TapoState>> read() => _mitClient((klap) async {
        final info = await klap.getDeviceInfo();
        if (!info.ok) return info.cast<TapoState>();

        // Die Countdown-Regel ist eine Zugabe: eine Firmware, die den Aufruf
        // nicht kennt, soll nicht den ganzen Zustand unlesbar machen.
        final regeln = await klap.getCountdownRules();
        return TapoResult.ok(TapoState(
          on: info.value?['device_on'] == true,
          shutdownAt: regeln.ok ? _abschaltungAus(regeln.value!) : null,
          model: '${info.value?['model'] ?? ''}',
          firmware: '${info.value?['fw_ver'] ?? ''}',
        ));
      });

  Future<TapoResult<void>> switchOff() =>
      _mitClient((klap) => klap.setDeviceOn(false));

  /// „Schalte dich in [rest] von allein ab."
  ///
  /// Das Ergebnis ist `true`, wenn die Regel **nachgelesen** im Stecker
  /// stand. Das Format von `add_countdown_rule` ist nirgends dokumentiert –
  /// ein „gesetzt", das niemand geprüft hat, wäre hier das Gefährlichste von
  /// allem: Der Imker würde sich darauf verlassen, dass der Schrank sich
  /// abschaltet, und er täte es nicht.
  Future<TapoResult<bool>> setShutdownIn(Duration rest) =>
      _mitClient((klap) => _abschaltungSchreiben(klap, rest));

  /// Die Abschaltung wieder abnehmen – wenn der Eimer früher herauskommt.
  Future<TapoResult<void>> clearShutdown() =>
      _mitClient((klap) => klap.removeCountdownRules());

  /// Der Weg, den „Timer starten" nimmt: einschalten und die Abschaltung
  /// setzen, in einer Sitzung.
  ///
  /// Gibt zurück, was wirklich gelang – die Rückmeldung an den Imker soll
  /// nichts behaupten, was nicht geprüft ist. `false` heißt „an, aber er
  /// schaltet sich nicht selbst ab": eingeschaltet ist er dann trotzdem, und
  /// darum wird ein Fehler beim Schreiben der Regel hier nicht zum Fehler des
  /// ganzen Auftrags – das wäre die größere Unwahrheit.
  Future<TapoResult<bool>> startWarming(Duration dauer) =>
      _mitClient((klap) async {
        final ein = await klap.setDeviceOn(true);
        if (!ein.ok) return ein.cast<bool>();
        final abschaltung = await _abschaltungSchreiben(klap, dauer);
        return TapoResult.ok(abschaltung.ok && abschaltung.value == true);
      });

  // ── Innereien ──────────────────────────────────────────────────

  /// Schreiben und nachlesen – eine Stelle, damit „Timer starten" und
  /// „Abschaltung nachtragen" nicht zwei verschiedene Begriffe von
  /// „gesetzt" bekommen.
  static Future<TapoResult<bool>> _abschaltungSchreiben(
      TapoKlap klap, Duration rest) async {
    if (rest <= Duration.zero) return TapoResult.ok(false);

    // Erst aufräumen: die Geräte halten nur wenige Regeln, und eine alte
    // Abschaltung aus einem früheren Durchgang wäre die falsche.
    await klap.removeCountdownRules();
    final gesetzt = await klap.addCountdownRule(delay: rest, turnOn: false);
    if (!gesetzt.ok) return gesetzt.cast<bool>();

    final nachgelesen = await klap.getCountdownRules();
    if (!nachgelesen.ok) return nachgelesen.cast<bool>();
    final steht = nachgelesen.value!.any((r) => r['delay'] != null);
    if (!steht) {
      FeedbackService.log('⚠️ Wärmeschrank: der Stecker hat die '
          'Abschaltung stillschweigend verworfen');
    }
    return TapoResult.ok(steht);
  }

  /// Macht einen Client, führt den Auftrag aus und räumt ihn wieder weg.
  ///
  /// Ohne eingerichteten Stecker wird **nicht ins Netz gegriffen**: die App
  /// läuft auch am Bienenstand ohne Netz, und ein Dienst, der dort in
  /// Zeitgrenzen läuft, macht die Oberfläche langsam.
  Future<TapoResult<T>> _mitClient<T>(
      Future<TapoResult<T>> Function(TapoKlap) auftrag) async {
    final zugang = _zugang;
    final adresse = host;
    if (adresse.isEmpty || zugang == null) {
      return TapoResult<T>.fail(TapoFailure.nichtEingerichtet);
    }
    final klap = clientFactory?.call(adresse, zugang) ??
        TapoKlap(host: adresse, credentials: zugang);
    try {
      final ergebnis = await auftrag(klap);
      protokoll = klap.protokoll ?? protokoll;
      return ergebnis;
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'TapoService');
      return TapoResult<T>.fail(TapoFailure.unverstaendlich,
          host: adresse, detail: e.toString());
    } finally {
      klap.close();
    }
  }

  /// Wann sich der Stecker abschaltet, aus seinen Regeln gelesen.
  ///
  /// Gezählt wird `remain`, nicht `delay`: `delay` ist, was einmal
  /// eingestellt wurde, `remain` ist, was noch übrig ist.
  static DateTime? _abschaltungAus(List<Map<String, dynamic>> regeln) {
    for (final regel in regeln) {
      if (regel['enable'] == false) continue;
      final zustand = regel['desired_states'];
      // Nur eine Regel, die *ausschaltet*, ist eine Abschaltung.
      if (zustand is Map && zustand['on'] == true) continue;
      final rest = regel['remain'] ?? regel['delay'];
      if (rest is int && rest > 0) {
        return DateTime.now().add(Duration(seconds: rest));
      }
    }
    return null;
  }
}
