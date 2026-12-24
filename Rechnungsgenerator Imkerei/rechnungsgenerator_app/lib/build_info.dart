import 'package:flutter/services.dart' show appFlavor;

// Die laufende Nummer dieser Fassung. Wird bei jeder Änderung manuell
// hochgezählt.
//
// Sie steht in Fehlerberichten, in der App unter Einstellungen, und sie
// benennt das Release: Eine veröffentlichte Fassung trägt den Tag
// `build-<N>`, und daran erkennt die App, ob es etwas Neueres gibt.
//
// Beim Erhöhen auch `version: 1.0.0+N` in pubspec.yaml mitziehen — daraus
// kommt Androids versionCode. test/build_number_test.dart besteht darauf.
const int kBuildNumber = 118;

// Dieselbe Zahl wie im pubspec vor dem `+`. test/build_number_test.dart
// wacht darüber, damit die Anzeige nicht von dem abweicht, was gebaut wird.
const String kAppVersion = '1.0.0';

/// Läuft diese Installation als **Test-App**?
///
/// Die Test-Fassung wird mit `--flavor pruef` gebaut. Android hält sie für
/// eine eigene App: eigene Anwendungs-ID (`…beebrain.test`), eigener Name
/// („BeeBrain Test"), eigener Datenbestand. Sie liegt neben der echten App
/// auf dem Handy, und was in der einen passiert, berührt die andere nicht.
///
/// Daran hängt genau eine Sache: der Knopf, der alles löscht. In der
/// echten App gibt es ihn nicht — nicht versteckt, nicht hinter einer
/// Rückfrage, gar nicht.
///
/// [appFlavor] kommt von Flutter selbst aus dem Bau. Damit gibt es **eine**
/// Umschaltstelle: Wer mit dem Test-Geschmack baut, bekommt die Test-App,
/// ohne daran denken zu müssen, noch irgendwo einen Schalter zu setzen.
bool get kIstTestApp => appFlavor == 'pruef';

// Der Name, unter dem die App läuft. Er stimmt mit dem Startbildschirm
// überein. Umgeschaltet wird nur über kIstTestApp: eine zweite Stelle
// würde mit der Zeit auseinanderlaufen.
String get kAppName => kIstTestApp ? 'BeeBrain Test' : 'BeeBrain';
