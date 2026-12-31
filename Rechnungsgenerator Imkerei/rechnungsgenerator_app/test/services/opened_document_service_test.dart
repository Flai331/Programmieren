import 'dart:convert';
import 'dart:io';

import 'package:beebrain/services/file_picking.dart';
import 'package:beebrain/services/opened_document_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// „Öffnen mit": Was Dart aus der angetippten Datei macht.
///
/// Das Kotlin dazu (`OpenedDocument.kt`) kann hier nicht laufen. Also
/// antwortet an seiner Stelle ein gefälschter Kanal — dasselbe Vorgehen
/// wie in `file_picking_test.dart`.
///
/// Am wichtigsten ist [OpenedDocumentService.kindOf]: Eine Sicherung muss
/// Sicherung bleiben, auch wenn ihre Fassung neuer ist. Sonst bekäme der
/// Imker die falsche Meldung.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(
      OpenedDocumentService.channel, null));

  group('kindOf', () {
    test('eine Sicherung ist eine Sicherung', () {
      final text = jsonEncode({
        'app': 'BeeBrain',
        'format': 1,
        'schema': 47,
        'build': 140,
        'tables': <String, Object?>{},
      });

      expect(OpenedDocumentService.kindOf(text), OpenedKind.backup);
    });

    test('eine Sicherung aus einer neueren Fassung bleibt eine Sicherung', () {
      // Das Kennzeichen entscheidet, nicht der Aufbau. Sonst sähe der
      // Imker „keine Vorlage" statt des Satzes über die neuere Fassung.
      final neuerFormat = jsonEncode({
        'app': 'BeeBrain',
        'format': 99,
        'schema': 47,
        'tables': <String, Object?>{},
      });
      final neuerSchema = jsonEncode({
        'app': 'BeeBrain',
        'format': 1,
        'schema': 999,
        'tables': <String, Object?>{},
      });

      expect(OpenedDocumentService.kindOf(neuerFormat), OpenedKind.backup);
      expect(OpenedDocumentService.kindOf(neuerSchema), OpenedKind.backup);
    });

    test('eine Vorlage mit Hülle ist eine Vorlage', () {
      final text = jsonEncode({
        'beebrain_import': 1,
        'design': {'senderName': 'Imkerei Otte'},
      });

      expect(OpenedDocumentService.kindOf(text), OpenedKind.template);
    });

    test('eine rohe Vorlage ohne Hülle ist eine Vorlage', () {
      final text = jsonEncode({
        'senderName': 'Imkerei Otte',
        'senderCity': '26123 Oldenburg',
      });

      expect(OpenedDocumentService.kindOf(text), OpenedKind.template);
    });

    test('Kunden allein sind eine Vorlage', () {
      final text = jsonEncode({
        'customers': [
          {'name': 'Hans Beispiel'}
        ],
      });

      expect(OpenedDocumentService.kindOf(text), OpenedKind.template);
    });

    test('kaputtes JSON ist unbekannt', () {
      expect(OpenedDocumentService.kindOf('{senderName: "kaputt"'),
          OpenedKind.unknown);
    });

    test('leerer Text ist unbekannt', () {
      expect(OpenedDocumentService.kindOf(''), OpenedKind.unknown);
      expect(OpenedDocumentService.kindOf('   \n'), OpenedKind.unknown);
    });

    test('ein fremdes Objekt ist unbekannt', () {
      expect(OpenedDocumentService.kindOf(jsonEncode({'irgendwas': 1})),
          OpenedKind.unknown);
    });

    test('eine JSON-Liste ist unbekannt', () {
      expect(OpenedDocumentService.kindOf('[1,2,3]'), OpenedKind.unknown);
    });
  });

  group('take', () {
    test('liefert die wartende Datei, wenn der Kanal eine Map schickt',
        () async {
      messenger.setMockMethodCallHandler(OpenedDocumentService.channel,
          (aufruf) async {
        expect(aufruf.method, 'take');
        return {
          'path': '/data/cache/geoeffnet/sicherung.json',
          'name': 'sicherung.json',
          'mime': 'application/json',
          'size': 2048,
        };
      });

      final datei = await const OpenedDocumentService().take();

      expect(datei, isNotNull);
      expect(datei!.path, '/data/cache/geoeffnet/sicherung.json');
      expect(datei.name, 'sicherung.json');
      expect(datei.sizeBytes, 2048);
    });

    test('liefert null, wenn der Kanal null liefert', () async {
      messenger.setMockMethodCallHandler(
          OpenedDocumentService.channel, (_) async => null);

      expect(await const OpenedDocumentService().take(), isNull);
    });

    test('liefert null und wirft nicht bei einer PlatformException', () async {
      messenger.setMockMethodCallHandler(OpenedDocumentService.channel,
          (_) async {
        throw PlatformException(code: 'kaputt', message: 'nichts da');
      });

      expect(await const OpenedDocumentService().take(), isNull);
    });

    test('liefert null, wenn gar kein Handler gesetzt ist', () async {
      // Ohne Handler antwortet niemand: Das ist der Fall auf dem Rechner
      // und im Test, und es darf keine Meldung geben.
      expect(await const OpenedDocumentService().take(), isNull);
    });
  });

  group('readText', () {
    late Directory ordner;

    setUp(() async {
      ordner = await Directory.systemTemp.createTemp('beebrain_geoeffnet');
    });

    tearDown(() async {
      if (ordner.existsSync()) await ordner.delete(recursive: true);
    });

    test('liest den Inhalt einer echten Datei', () async {
      final datei = File(p.join(ordner.path, 'sicherung.json'));
      await datei.writeAsString('{"app":"BeeBrain"}');

      final text = await const OpenedDocumentService().readText(PickedFile(
        path: datei.path,
        name: 'sicherung.json',
        sizeBytes: 18,
      ));

      expect(text, '{"app":"BeeBrain"}');
    });

    test('liefert null bei einem Pfad, den es nicht gibt', () async {
      final text = await const OpenedDocumentService().readText(PickedFile(
        path: p.join(ordner.path, 'gibt-es-nicht.json'),
        name: 'gibt-es-nicht.json',
        sizeBytes: 0,
      ));

      expect(text, isNull);
    });
  });
}
