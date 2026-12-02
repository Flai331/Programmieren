import 'package:beebrain/services/file_picking.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Dateiwähler von Android, von Dart aus gesehen.
///
/// Das Kotlin dazu kann hier nicht laufen, also antwortet an seiner Stelle
/// ein gefälschter Kanal — dasselbe Vorgehen wie in
/// `bucket_scan_error_test.dart`. Geprüft wird, was Dart aus den Antworten
/// macht, und besonders der Fall, der kein Fehler ist: **Abbrechen**.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void waehlerAntwortet(Future<Object?> Function(MethodCall) antwort) {
    messenger.setMockMethodCallHandler(FilePicking.channel, antwort);
  }

  tearDown(() => messenger.setMockMethodCallHandler(FilePicking.channel, null));

  test('eine Datei kommt mit Namen, Typ und Größe zurück', () async {
    waehlerAntwortet((aufruf) async {
      expect(aufruf.method, 'pick');
      return [
        {
          'path': '/data/cache/auswahl/17_Preisliste.pdf',
          'name': 'Preisliste 2027.pdf',
          'mime': 'application/pdf',
          'size': 4096,
        }
      ];
    });

    final dateien = await const FilePicking().pick();

    expect(dateien, hasLength(1));
    expect(dateien.single.name, 'Preisliste 2027.pdf');
    expect(dateien.single.path, '/data/cache/auswahl/17_Preisliste.pdf');
    expect(dateien.single.mime, 'application/pdf');
    expect(dateien.single.sizeBytes, 4096);
  });

  test('mehrere Dateien auf einmal', () async {
    // Sonst wird das Hinterlegen zur Fleißarbeit: Der Wähler darf mehrere.
    waehlerAntwortet((_) async => [
          {'path': '/c/a.pdf', 'name': 'a.pdf', 'size': 1},
          {'path': '/c/b.jpg', 'name': 'b.jpg', 'size': 2},
          {'path': '/c/c.docx', 'name': 'c.docx', 'size': 3},
        ]);

    final dateien = await const FilePicking().pick();

    expect([for (final d in dateien) d.name], ['a.pdf', 'b.jpg', 'c.docx']);
  });

  test('Abbrechen ist eine leere Liste und kein Fehler', () async {
    // Wer den Wähler zumacht, hat nichts falsch gemacht. Eine Meldung
    // „Fehler: abgebrochen" wäre eine Beschwerde über eine Entscheidung.
    waehlerAntwortet((_) async => <Object?>[]);

    expect(await const FilePicking().pick(), isEmpty);
  });

  test('eine Zeile ohne Pfad wird übergangen, nicht geraten', () async {
    waehlerAntwortet((_) async => [
          {'name': 'ohne-pfad.pdf', 'size': 1},
          {'path': '/c/b.pdf', 'name': 'b.pdf', 'size': 2},
          'kein Eintrag',
        ]);

    final dateien = await const FilePicking().pick();

    expect([for (final d in dateien) d.name], ['b.pdf']);
  });

  test('eine Datei ohne Namen heißt „Datei"', () async {
    waehlerAntwortet((_) async => [
          {'path': '/c/x', 'name': '   ', 'size': 1},
        ]);

    expect((await const FilePicking().pick()).single.name, 'Datei');
  });

  test('ohne Dateiwähler steht da, was fehlt', () async {
    waehlerAntwortet((_) async {
      throw PlatformException(
          code: 'kein_waehler', message: 'nichts installiert');
    });

    await expectLater(
      const FilePicking().pick(),
      throwsA(isA<FileInputException>().having(
          (f) => f.message, 'Satz', allOf(contains('keine App'),
              contains('Play Store')))),
    );
  });

  test('ein zweiter Wähler wird abgewiesen', () async {
    waehlerAntwortet((_) async {
      throw PlatformException(code: 'schon_offen');
    });

    await expectLater(
      const FilePicking().pick(),
      throwsA(isA<FileInputException>()
          .having((f) => f.message, 'Satz', contains('schon auf'))),
    );
  });

  test('am Rechner sagt die App, wo es geht', () async {
    // Ohne gefälschten Kanal gibt es den Wähler nicht — so sieht es auch
    // auf dem Rechner aus. Das ist kein „unbekannter Fehler".
    messenger.setMockMethodCallHandler(FilePicking.channel, null);

    await expectLater(
      const FilePicking().pick(),
      throwsA(isA<FileInputException>()
          .having((f) => f.message, 'Satz', contains('auf dem Handy'))),
    );
  });

  test('ein unbekannter Fehler kommt mit seinem Grund', () async {
    waehlerAntwortet((_) async {
      throw PlatformException(code: 'kaputt', message: 'Speicher voll');
    });

    await expectLater(
      const FilePicking().pick(),
      throwsA(isA<FileInputException>()
          .having((f) => f.message, 'Satz', contains('Speicher voll'))),
    );
  });
}
