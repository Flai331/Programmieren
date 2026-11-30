import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sagen die Uhr und der Schrank dasselbe?
///
/// Der Fall, um den es geht, ist [WarmerMatch.schrankAusAberUhrLaeuft]: Dass
/// der Stecker **an** ist, kann die Tapo-App selbst melden. Dass er **aus**
/// ist, obwohl der Eimer noch Stunden bräuchte, weiß nur diese App – und
/// genau dann steht der Honig halbflüssig im kalten Schrank.
void main() {
  final hinein = DateTime(2026, 11, 30, 8);
  final uhr = HoneyWarmer(startedAt: hinein, requiredHours: 48);
  const an = TapoState(on: true);
  const aus = TapoState(on: false);

  group('Der Abgleich', () {
    test('Uhr läuft, Schrank an – alles in Ordnung', () {
      expect(warmerMatchOf(uhr: uhr, schrank: an), WarmerMatch.passt);
    });

    test('Uhr läuft, Schrank aus – das ist der Befund', () {
      expect(warmerMatchOf(uhr: uhr, schrank: aus),
          WarmerMatch.schrankAusAberUhrLaeuft);
    });

    test('Schrank an, keine Uhr – er heizt leer oder nichts ist eingebucht',
        () {
      expect(warmerMatchOf(uhr: null, schrank: an),
          WarmerMatch.schrankAnAberKeineUhr);
    });

    test('nichts läuft – auch das passt zusammen', () {
      expect(warmerMatchOf(uhr: null, schrank: aus), WarmerMatch.passt);
    });

    test('nicht gefragt ist kein Befund', () {
      // Aus einem unerreichbaren Stecker darf keine Warnung werden: sonst
      // meldet die App „Schrank aus", wenn bloß das WLAN fehlt.
      expect(warmerMatchOf(uhr: uhr, schrank: null), WarmerMatch.nichtGefragt);
      expect(warmerMatchOf(uhr: null, schrank: null),
          WarmerMatch.nichtGefragt);
    });
  });

  group('Der Satz dazu', () {
    test('nennt, wie lange der Eimer noch stehen müsste', () {
      final satz = warmerHinweis(WarmerMatch.schrankAusAberUhrLaeuft,
          uhr: uhr, now: hinein.add(const Duration(hours: 28)));
      expect(satz, 'Der Schrank ist aus – der Eimer müsste noch 20 h stehen.');
    });

    test('ein fertiger Eimer braucht keine Reststunden', () {
      final satz = warmerHinweis(WarmerMatch.schrankAusAberUhrLaeuft,
          uhr: uhr, now: hinein.add(const Duration(hours: 50)));
      expect(satz, 'Der Schrank ist aus, aber die Uhr läuft noch.');
    });

    test('der leer laufende Schrank hat seinen eigenen Satz', () {
      expect(warmerHinweis(WarmerMatch.schrankAnAberKeineUhr),
          'Der Schrank läuft, aber hier ist kein Eimer eingebucht.');
    });

    test('wo nichts zu sagen ist, steht nichts', () {
      expect(warmerHinweis(WarmerMatch.passt, uhr: uhr), isNull);
      expect(warmerHinweis(WarmerMatch.nichtGefragt, uhr: uhr), isNull);
    });
  });
}
