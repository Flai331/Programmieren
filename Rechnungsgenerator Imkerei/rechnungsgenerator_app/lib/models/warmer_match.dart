import 'honey_bucket_model.dart';

/// Was der Stecker am Wärmeschrank gerade sagt.
///
/// Ein reiner Datenträger, damit der Abgleich unten ohne Netz und ohne
/// Oberfläche prüfbar ist. Er steht bei den Modellen und nicht bei den
/// Diensten, weil er nichts tut.
class TapoState {
  /// Ist der Stecker eingeschaltet?
  ///
  /// Beim P100/P105 heißt das: das Relais ist zu. Ob der Schrank auch
  /// *heizt*, weiß nur ein messendes Modell (P110/P115) – darum steht hier
  /// kein „läuft", sondern nur „an".
  final bool on;

  /// Wann er sich von allein abschaltet, laut der Countdown-Regel im Gerät.
  /// Null heißt: keine Regel – dann bleibt er an, bis jemand kommt.
  final DateTime? shutdownAt;

  final String model;
  final String firmware;

  const TapoState({
    required this.on,
    this.shutdownAt,
    this.model = '',
    this.firmware = '',
  });
}

/// Sagen die Uhr und der Schrank dasselbe?
///
/// Die interessante Antwort ist [schrankAusAberUhrLaeuft]: Dass der Stecker
/// an ist, kann die Tapo-App selbst melden – dass er **aus** ist, obwohl der
/// Eimer noch Stunden bräuchte, weiß nur BeeBrain. Das ist der Fall, in dem
/// der Honig halbflüssig im kalten Schrank steht und niemand es merkt.
enum WarmerMatch {
  /// Uhr und Schrank stimmen überein – beide laufen, oder beide ruhen.
  passt,

  /// Der Schrank ist aus, aber ein Eimer steht noch unter der Uhr.
  schrankAusAberUhrLaeuft,

  /// Der Schrank läuft, aber kein Eimer ist eingebucht. Entweder heizt er
  /// leer, oder der Eimer wurde nur nicht eingetragen.
  schrankAnAberKeineUhr,

  /// Nicht gefragt oder nicht erreichbar. Kein Befund ist kein Befund –
  /// daraus wird keine Warnung gebaut.
  nichtGefragt,
}

/// Der Abgleich. Reine Rechnung: dieselben Eingaben ergeben immer dasselbe.
WarmerMatch warmerMatchOf({HoneyWarmer? uhr, TapoState? schrank}) {
  if (schrank == null) return WarmerMatch.nichtGefragt;
  if (uhr != null) {
    return schrank.on ? WarmerMatch.passt : WarmerMatch.schrankAusAberUhrLaeuft;
  }
  return schrank.on ? WarmerMatch.schrankAnAberKeineUhr : WarmerMatch.passt;
}

/// Der Satz dazu, oder null, wenn es nichts zu sagen gibt.
///
/// Steht hier und nicht in der Oberfläche, damit dieselbe Lage überall
/// denselben Satz ergibt – und damit er prüfbar ist.
String? warmerHinweis(
  WarmerMatch befund, {
  HoneyWarmer? uhr,
  DateTime? now,
}) {
  final jetzt = now ?? DateTime.now();
  switch (befund) {
    case WarmerMatch.schrankAusAberUhrLaeuft:
      final rest = uhr == null || uhr.isDue(jetzt)
          ? null
          : uhr.readableRemaining(jetzt);
      return rest == null
          ? 'Der Schrank ist aus, aber die Uhr läuft noch.'
          : 'Der Schrank ist aus – der Eimer müsste $rest stehen.';
    case WarmerMatch.schrankAnAberKeineUhr:
      return 'Der Schrank läuft, aber hier ist kein Eimer eingebucht.';
    case WarmerMatch.passt:
    case WarmerMatch.nichtGefragt:
      return null;
  }
}
