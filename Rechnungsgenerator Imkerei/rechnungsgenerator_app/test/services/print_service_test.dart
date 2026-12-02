import 'dart:convert';
import 'dart:typed_data';

import 'package:beebrain/services/print_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was diese App drucken kann und was nicht — und wie sie es sagt.
///
/// Der Imker legt Dateien in der Ablage ab, die er nicht ausgesucht hat:
/// Was der Etikettendruckerei als „Druckvorlage" geschickt wurde, kann
/// ein PDF sein, ein Foto, eine Word-Datei oder etwas ohne Endung. Ein
/// Drucken-Knopf, der bei der Hälfte davon nichts tut, ist schlimmer als
/// keiner — darum entscheidet [PrintService.kindOf], und daneben steht
/// der Satz, der erklärt, was stattdessen geht.
void main() {
  group('Was druckbar ist', () {
    test('PDF druckt, in Groß- wie in Kleinschreibung', () {
      expect(PrintService.kindOf('Preisliste.pdf'), Printable.pdf);
      expect(PrintService.kindOf('Preisliste.PDF'), Printable.pdf);
      expect(PrintService.kindOf('Etiketten.Pdf'), Printable.pdf);
    });

    test('Bilder kommen auf eine Seite', () {
      for (final name in [
        'etikett.jpg',
        'etikett.jpeg',
        'etikett.png',
        'etikett.PNG',
        'etikett.gif',
        'etikett.webp',
      ]) {
        expect(PrintService.kindOf(name), Printable.image, reason: name);
      }
    });

    test('Word, Excel und Text kann die App nicht drucken', () {
      for (final name in [
        'Vorlage.docx',
        'Vorlage.doc',
        'Preise.xlsx',
        'Notiz.txt',
        'Daten.csv',
        'Paket.zip',
      ]) {
        expect(PrintService.kindOf(name), Printable.none, reason: name);
      }
    });

    test('ein Name ohne Punkt hat keine Endung — und ist nicht druckbar',
        () {
      // Die Falle: AppUtils.getFileExtension zerlegt an „." und nimmt das
      // Letzte. Für „Preisliste" kommt „Preisliste" zurück, und eine
      // Datei, die „pdf" heißt, wäre damit ein PDF.
      expect(PrintService.kindOf('Preisliste'), Printable.none);
      expect(PrintService.kindOf('pdf'), Printable.none);
      expect(PrintService.kindOf('png'), Printable.none);
      expect(PrintService.kindOf('Scan 2026'), Printable.none);
    });

    test('ein Punkt am Ende macht noch keine Endung', () {
      expect(PrintService.kindOf('Preisliste.'), Printable.none);
    });

    test('Leerzeichen rundherum ändern nichts', () {
      expect(PrintService.kindOf('  Preisliste.pdf  '), Printable.pdf);
    });
  });

  group('Der Satz an einer Datei, die nicht druckt', () {
    test('nennt die Endung und den Weg, der bleibt', () {
      final satz = PrintService.whyNot('Vorlage.docx');
      expect(satz, contains('DOCX'));
      expect(satz, contains('öffnen'),
          reason: 'ohne den Weg daneben ist es nur eine Absage');
      expect(satz, contains('PDF'));
      expect(satz, contains('Bilder'));
    });

    test('sagt bei einem Namen ohne Endung, woran es liegt', () {
      final satz = PrintService.whyNot('Preisliste');
      expect(satz, contains('Endung'));
      expect(satz, contains('öffnen'));
      // Und erfindet keine Endung „Preisliste".
      expect(satz, isNot(contains('PREISLISTE')));
    });

    test('ist leer, wo ein Knopf steht', () {
      // Bei einer druckbaren Datei steht der Drucken-Knopf selbst da. Ein
      // Satz daneben hätte nichts zu erklären.
      expect(PrintService.whyNot('Preisliste.pdf'), '');
      expect(PrintService.whyNot('etikett.png'), '');
    });
  });

  group('Ein Bild auf eine Seite', () {
    /// Ein PNG von vier Pixeln — klein genug, um es hier hinzuschreiben,
    /// und ein echtes Bild, das das PDF-Paket zerlegen kann.
    final einBild = Uint8List.fromList(base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEElEQVR4nGM4'
        'saACiBggFAA1zgeB8kJMGgAAAABJRU5ErkJggg=='));

    test('aus dem Bild wird ein PDF mit einer Seite', () async {
      final doc = PrintService.imageDocument(einBild);
      final bytes = await doc.save();

      expect(bytes.length, greaterThan(100));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-',
          reason: 'der Druck-Dialog nimmt nur PDF');
      expect(doc.document.pdfPageList.pages, hasLength(1));
    });

    test('Bytes, in denen kein Bild steckt, werfen', () {
      // Lieber eine Meldung auf dem Bildschirm als eine leere Seite im
      // Drucker.
      expect(() => PrintService.imageDocument(Uint8List.fromList([1, 2, 3])),
          throwsA(anything));
    });
  });
}
