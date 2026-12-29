import 'package:flutter/foundation.dart';

import '../models/device_test_list.dart';
import '../models/screen_registry.dart';
import 'personalization_service.dart';

/// Eine Zeile des geführten Durchgangs mit dem Ort, wo sie geprüft wird.
class GuidedTestStep {
  final DeviceTestLine line;

  /// Der Bildschirm, auf den die App springt. Leer heißt: keiner, dann
  /// bleibt sie stehen, wo sie ist.
  final String screen;

  const GuidedTestStep(this.line, this.screen);
}

/// Der geführte Durchgang durch die Prüfliste.
///
/// Die App bringt ihn zum Bildschirm, das Band sagt, was zu tun ist,
/// und er führt es dort aus, wo es hingehört. Die Reihenfolge ist die
/// der Prüfliste — das Bienenjahr, so wie er es abarbeitet.
///
/// Einer für die ganze App: Das Band liegt über jedem Bildschirm, also
/// kann der Stand nicht an einem einzelnen hängen.
class GuidedTestService extends ChangeNotifier {
  static final GuidedTestService instance = GuidedTestService._();

  GuidedTestService._();

  /// Nur zum Testen: ein eigener Durchgang, der den der App nicht stört.
  @visibleForTesting
  GuidedTestService.fuerTests();

  final PersonalizationService _einstellungen = PersonalizationService();

  /// Wer die App umschalten kann. Die Hauptnavigation meldet sich an.
  ScreenHost? _host;

  List<GuidedTestStep> _schritte = const [];
  int _stelle = 0;
  bool _laeuft = false;

  /// Ist das Band zugeklappt? Dann steht nur die Zeile da, ohne Feld.
  bool _klein = false;

  void setHost(ScreenHost host) => _host = host;

  /// Abmelden beim Verschwinden — aber nur sich selbst: Baut Flutter den
  /// neuen Gastgeber vor dem Abräumen des alten auf, löschte ein blindes
  /// `_host = null` den neuen gleich wieder.
  void removeHost(ScreenHost host) {
    if (identical(_host, host)) _host = null;
  }

  bool get laeuft => _laeuft;
  bool get klein => _klein;

  /// An welcher Zeile er steht. Null heißt: Es läuft gerade keiner.
  GuidedTestStep? get schritt =>
      _laeuft && _stelle < _schritte.length ? _schritte[_stelle] : null;

  /// Die Stelle zum Anzeigen, von 1 an — „12 von 122".
  int get stelle => _stelle + 1;

  int get anzahl => _schritte.length;

  bool get amAnfang => _stelle == 0;

  /// Den Durchgang starten.
  ///
  /// [abNummer] ist die Zeile, an der er stehen soll — sonst die erste.
  /// Eine Nummer, die es in [schritte] nicht gibt, zählt wie keine: Die
  /// Prüfliste wächst mit jedem Build, und eine gestrichene Zeile darf
  /// den Durchgang nicht ins Leere laufen lassen.
  void starten(List<GuidedTestStep> schritte, {String? abNummer}) {
    if (schritte.isEmpty) return;
    _schritte = List.unmodifiable(schritte);
    final gesucht =
        schritte.indexWhere((s) => s.line.number == abNummer);
    _stelle = gesucht < 0 ? 0 : gesucht;
    _laeuft = true;
    _klein = false;
    notifyListeners();
    _springen();
  }

  void weiter() => _gehen(1);

  void zurueck() => _gehen(-1);

  void _gehen(int um) {
    if (!_laeuft) return;
    final neu = _stelle + um;
    // Über das Ende hinaus heißt: durch. Vor den Anfang geht nicht.
    if (neu < 0) return;
    if (neu >= _schritte.length) {
      _stelle = _schritte.length;
      notifyListeners();
      _standMerken(null);
      return;
    }
    _stelle = neu;
    notifyListeners();
    _standMerken(_schritte[_stelle].line.number);
    _springen();
  }

  /// Ist er durch? Dann steht das Band auf dem Schlussbild.
  bool get durch => _laeuft && _stelle >= _schritte.length;

  /// Den Durchgang beenden.
  ///
  /// Der gemerkte Stand bleibt stehen: Wer abbricht, weil die Bienen
  /// warten, soll beim nächsten Mal dort weitermachen, wo er war.
  void beenden() {
    _laeuft = false;
    _schritte = const [];
    _stelle = 0;
    notifyListeners();
  }

  void umklappen() {
    _klein = !_klein;
    notifyListeners();
  }

  /// Die App auf den Bildschirm der jetzigen Zeile bringen.
  void _springen() {
    final ziel = schritt?.screen ?? '';
    if (ziel.isEmpty) return;
    _host?.goToScreen(ziel);
  }

  /// Wartet aufs vorige Schreiben, damit sich zwei schnell
  /// hintereinander gedrückte „Weiter" nicht überholen.
  Future<void> _schreiben = Future<void>.value();

  void _standMerken(String? nummer) {
    _schreiben = _schreiben.then((_) async {
      try {
        await _einstellungen.setText(AppTexts.guidedTestAt, nummer ?? '');
      } catch (_) {
        // Der Stand ist Bequemlichkeit, kein Inhalt: Geht er verloren,
        // fängt der nächste Durchgang vorn an. Dafür mitten im
        // Bienenstand eine Fehlermeldung zu zeigen wäre schlimmer.
      }
    });
  }

  /// Wo er zuletzt stand. Leer heißt: nirgends.
  String letzterStand() => _einstellungen.text(AppTexts.guidedTestAt, '');
}
