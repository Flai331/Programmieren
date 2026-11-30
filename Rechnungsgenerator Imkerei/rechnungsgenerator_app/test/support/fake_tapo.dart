import 'package:beebrain/services/tapo_klap.dart';

/// Ein Stecker-Client, der tut, was der Test ihm sagt.
///
/// Das Protokoll wird hier nicht geprüft – das tut `tapo_klap_test.dart`
/// gegen einen echten Socket auf 127.0.0.1. Dieser Doppelgänger steht für
/// alles, was *über* dem Protokoll liegt: die Entscheidungen des Dienstes
/// und die Sätze in der Oberfläche.
///
/// Gemeinsam statt in jedem Test eine eigene Kopie: zwei Nachbauten desselben
/// Geräts laufen auseinander, und dann prüft einer von beiden ein Gerät, das
/// es nicht gibt.
class FakeTapoKlap extends TapoKlap {
  FakeTapoKlap({
    required super.host,
    required super.credentials,
    this.an = false,
    this.fehler,
    this.schluckt = false,
    this.regelnKaputt = false,
    this.modell = 'P100',
    List<Map<String, dynamic>>? regeln,
  }) : regeln = regeln ?? [];

  /// Ist der Stecker an? Wird von [setDeviceOn] mitgeführt.
  bool an;

  /// Wenn gesetzt, scheitert jeder Aufruf damit.
  final TapoFailure? fehler;

  /// Nimmt die Regel an und behält sie nicht – wie eine Firmware, die den
  /// Aufruf kennt, aber nichts damit tut.
  final bool schluckt;

  /// Kennt `get_countdown_rules` nicht.
  final bool regelnKaputt;

  final String modell;

  final List<Map<String, dynamic>> regeln;

  /// Wurde vor dem Schreiben aufgeräumt?
  bool aufgeraeumt = false;

  TapoResult<T> _fehlschlag<T>() => TapoResult<T>.fail(fehler, host: host);

  @override
  Future<TapoResult<Map<String, dynamic>>> getDeviceInfo() async =>
      fehler != null
          ? _fehlschlag()
          : TapoResult.ok({
              'device_on': an,
              'model': modell,
              'fw_ver': '1.2.3',
            });

  @override
  Future<TapoResult<void>> setDeviceOn(bool on) async {
    if (fehler != null) return _fehlschlag();
    an = on;
    return const TapoResult.ok(null);
  }

  @override
  Future<TapoResult<List<Map<String, dynamic>>>> getCountdownRules() async {
    if (fehler != null) return _fehlschlag();
    if (regelnKaputt) {
      return TapoResult<List<Map<String, dynamic>>>.fail(TapoFailure.abgelehnt,
          detail: '-1002');
    }
    return TapoResult.ok(List.of(regeln));
  }

  @override
  Future<TapoResult<void>> addCountdownRule({
    required Duration delay,
    required bool turnOn,
  }) async {
    if (fehler != null) return _fehlschlag();
    if (!schluckt) {
      regeln.add({
        'delay': delay.inSeconds,
        'remain': delay.inSeconds,
        'desired_states': {'on': turnOn},
        'enable': true,
      });
    }
    return const TapoResult.ok(null);
  }

  @override
  Future<TapoResult<void>> removeCountdownRules() async {
    if (fehler != null) return _fehlschlag();
    aufgeraeumt = true;
    regeln.clear();
    return const TapoResult.ok(null);
  }

  @override
  void close() {}
}
