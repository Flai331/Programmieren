import 'package:beebrain/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Aussehen der App stand bis Build 95 in `main.dart` und ist nach
/// `app_theme.dart` gezogen, damit der Bildermacher (`tool/bildermacher/`)
/// dieselben Farben malt. Beim Verschieben darf sich nichts geändert
/// haben – diese Tests halten fest, woran man das merkt.
void main() {
  group('Das dunkle Thema, das die App trägt', () {
    final thema = BeeBrainTheme.dunkel();

    test('ist dunkel', () {
      expect(thema.brightness, Brightness.dark);
      expect(thema.colorScheme.brightness, Brightness.dark);
    });

    test('trägt den Akzent am runden Knopf und als Leitfarbe', () {
      expect(thema.floatingActionButtonTheme.backgroundColor,
          BeeBrainTheme.akzent);
      expect(thema.colorScheme.primary, BeeBrainTheme.akzent);
    });

    test('hat eine ruhige Kopfleiste, keine orange', () {
      // Im Dunkeln steht der Titel auf dem Untergrund, nicht auf einem
      // farbigen Band – das gibt es nur im hellen Thema.
      expect(thema.appBarTheme.backgroundColor, const Color(0xFF111114));
      expect(thema.appBarTheme.backgroundColor,
          isNot(BeeBrainTheme.akzent));
    });

    test('hat einen eigenen Untergrund, nicht den von Material', () {
      // Ohne diese Zeile stünde die App auf Materials Standardgrau.
      expect(thema.scaffoldBackgroundColor, const Color(0xFF111114));
      expect(thema.colorScheme.surface, const Color(0xFF18181c));
    });

    test('nutzt Material 3', () {
      expect(thema.useMaterial3, isTrue);
    });
  });

  group('Das helle Thema', () {
    final thema = BeeBrainTheme.hell();

    test('ist hell', () {
      expect(thema.brightness, Brightness.light);
    });

    test('trägt denselben Akzent wie das dunkle', () {
      expect(thema.appBarTheme.backgroundColor, BeeBrainTheme.akzent);
      expect(thema.floatingActionButtonTheme.backgroundColor,
          BeeBrainTheme.akzent);
    });
  });

  test('Beide Themen kommen frisch – kein geteilter Stand', () {
    // `ThemeData` ist unveränderlich, aber zwei Aufrufe dürfen sich auch
    // nicht gegenseitig beeinflussen, wenn später jemand `copyWith`
    // dazwischenschiebt.
    expect(BeeBrainTheme.dunkel().colorScheme.primary,
        BeeBrainTheme.dunkel().colorScheme.primary);
    expect(BeeBrainTheme.dunkel().brightness,
        isNot(BeeBrainTheme.hell().brightness));
  });
}
