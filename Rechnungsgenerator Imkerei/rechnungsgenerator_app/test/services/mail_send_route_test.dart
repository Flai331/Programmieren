import 'dart:io';

import 'package:beebrain/services/mail_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Versandweg eines Belegs: Mail mit Kundenadresse, sonst oder bei
/// Fehlschlag das Teilen-Blatt.
///
/// Die Mail-App und das Teilen-Blatt sind hier Attrappen; geprüft wird nur,
/// welcher Weg gewählt wird und welcher Satz danach kommt.
void main() {
  final datei = File('beleg.pdf');
  const betreff = 'Rechnungsnummer: RE-2026-001 vom 11.12.2026';
  const text = 'Moin,\n\nanbei die Rechnung.';
  const adresse = 'kunde@example.com';

  /// Zählt, wie oft die Attrappen gerufen wurden, und merkt sich die Werte.
  late int mailRufe;
  late int teilenRufe;
  late String? mailAn;
  late String mailPfad;
  late String mailBetreff;
  late String mailText;

  setUp(() {
    mailRufe = 0;
    teilenRufe = 0;
    mailAn = null;
    mailPfad = '';
    mailBetreff = '';
    mailText = '';
  });

  Future<MailOutcome> mailMit(
    MailOutcome ergebnis, {
    required String path,
    String? to,
    required String subject,
    required String body,
  }) async {
    mailRufe++;
    mailAn = to;
    mailPfad = path;
    mailBetreff = subject;
    mailText = body;
    return ergebnis;
  }

  Future<void> teilenMit(File d, String b, String t) async {
    teilenRufe++;
  }

  group('sendDocument', () {
    test('mit Adresse und geöffneter Mail-App: Weg ist Mail, Teilen bleibt '
        'aus', () async {
      final weg = await MailService.sendDocument(
        datei: datei,
        betreff: betreff,
        text: text,
        email: adresse,
        openMailFn: ({required path, to, required subject, required body}) =>
            mailMit(
              MailOutcome.started,
              path: path,
              to: to,
              subject: subject,
              body: body,
            ),
        shareFn: teilenMit,
      );

      expect(weg, SendRoute.mail);
      expect(mailRufe, 1);
      expect(teilenRufe, 0);
      expect(mailAn, adresse);
      expect(mailPfad, datei.path);
      expect(mailBetreff, betreff);
      expect(mailText, text);
    });

    test(
      'ohne Adresse: Weg ist Teilen, die Mail-App wird gar nicht versucht',
      () async {
        final weg = await MailService.sendDocument(
          datei: datei,
          betreff: betreff,
          text: text,
          email: null,
          openMailFn: ({required path, to, required subject, required body}) =>
              mailMit(
                MailOutcome.started,
                path: path,
                to: to,
                subject: subject,
                body: body,
              ),
          shareFn: teilenMit,
        );

        expect(weg, SendRoute.share);
        expect(mailRufe, 0);
        expect(teilenRufe, 1);
      },
    );

    test('Adresse aus nur Leerzeichen zählt als keine Adresse', () async {
      final weg = await MailService.sendDocument(
        datei: datei,
        betreff: betreff,
        text: text,
        email: '   ',
        openMailFn: ({required path, to, required subject, required body}) =>
            mailMit(
              MailOutcome.started,
              path: path,
              to: to,
              subject: subject,
              body: body,
            ),
        shareFn: teilenMit,
      );

      expect(weg, SendRoute.share);
      expect(mailRufe, 0);
      expect(teilenRufe, 1);
    });

    test(
      'die Adresse wird getrimmt, bevor sie in das Empfängerfeld geht',
      () async {
        await MailService.sendDocument(
          datei: datei,
          betreff: betreff,
          text: text,
          email: '  $adresse  ',
          openMailFn: ({required path, to, required subject, required body}) =>
              mailMit(
                MailOutcome.started,
                path: path,
                to: to,
                subject: subject,
                body: body,
              ),
          shareFn: teilenMit,
        );

        expect(mailAn, adresse);
      },
    );

    for (final fehler in [
      MailOutcome.noApp,
      MailOutcome.unsupported,
      MailOutcome.failed,
    ]) {
      test(
        'mit Adresse, aber $fehler: Rückfall auf das Teilen-Blatt',
        () async {
          final weg = await MailService.sendDocument(
            datei: datei,
            betreff: betreff,
            text: text,
            email: adresse,
            openMailFn:
                ({required path, to, required subject, required body}) =>
                    mailMit(
                      fehler,
                      path: path,
                      to: to,
                      subject: subject,
                      body: body,
                    ),
            shareFn: teilenMit,
          );

          expect(mailRufe, 1, reason: 'Die Mail-App wird zuerst versucht');
          expect(teilenRufe, 1, reason: 'Dann das Teilen-Blatt');
          expect(weg, SendRoute.share);
        },
      );
    }
  });

  group('routeMessage', () {
    test('Mail: nennt die Adresse', () {
      expect(
        MailService.routeMessage(SendRoute.mail, adresse),
        'Als Mail an $adresse',
      );
    });

    test('Teilen ohne Adresse: sagt, dass beim Kunden keine steht', () {
      expect(
        MailService.routeMessage(SendRoute.share, null),
        'Zum Teilen gegeben – beim Kunden steht keine E-Mail-Adresse',
      );
    });

    test('Teilen mit leerer Adresse: gleicher Satz wie ohne Adresse', () {
      expect(
        MailService.routeMessage(SendRoute.share, '  '),
        'Zum Teilen gegeben – beim Kunden steht keine E-Mail-Adresse',
      );
    });

    test('Teilen mit Adresse: sagt, dass keine Mail-App da war', () {
      expect(
        MailService.routeMessage(SendRoute.share, adresse),
        'Zum Teilen gegeben – keine Mail-App gefunden',
      );
    });
  });
}
