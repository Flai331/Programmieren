import 'dart:io';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams, XFile;

import '../utils/feedback_service.dart';

/// Was aus dem Versuch geworden ist, eine Mail zu öffnen.
enum MailOutcome {
  /// Die Mail-App ist auf, mit Empfänger, Betreff, Text und Anhang.
  started,

  /// Auf dem Gerät gibt es keine Mail-App. Kein Fehler – nur ein Grund,
  /// das Teilen-Blatt zu nehmen.
  noApp,

  /// Kein Android (Test oder Rechner): hier gibt es diesen Weg nicht.
  unsupported,

  /// Etwas ist schiefgegangen.
  failed,
}

/// Wie ein Beleg aus der Hand gegeben wurde – für den Satz danach.
enum SendRoute {
  /// Als Mail, mit der Kundenadresse im Empfängerfeld.
  mail,

  /// Über das Teilen-Blatt. Der Empfänger wird dort gewählt.
  share,
}

/// Verschickt einen Beleg.
///
/// Zwei Wege, und einer davon ist der bessere: Steht beim Kunden eine
/// E-Mail-Adresse, geht der Beleg als Mail – mit der Adresse schon im
/// Empfängerfeld. Fehlt sie, oder gibt es keine Mail-App, geht er über das
/// Teilen-Blatt wie bisher.
///
/// Die Wahl steht hier und nicht in den Bildschirmen: Der Beleg geht aus der
/// Rechnungsliste und aus dem Editor raus. Stünde die Regel zweimal da,
/// nähme der eine Weg die Adresse und der andere nicht.
///
/// `ShareParams` kann das nicht: Es hat kein Empfängerfeld. Darum liegt der
/// Mail-Weg in eigenem Kotlin, siehe `MailSender.kt`.
class MailService {
  static const MethodChannel _kanal = MethodChannel('beebrain/mail');

  /// Öffnet eine Mail mit [datei] als Anhang.
  ///
  /// Herausziehbar, damit sich der Rückfall in [sendDocument] ohne Android
  /// prüfen lässt.
  static Future<MailOutcome> openMail({
    required String path,
    String? to,
    required String subject,
    required String body,
  }) async {
    try {
      final ergebnis = await _kanal.invokeMethod<String>('send', {
        'path': path,
        'to': to,
        'subject': subject,
        'body': body,
      });
      return switch (ergebnis) {
        'started' => MailOutcome.started,
        'no_app' => MailOutcome.noApp,
        _ => MailOutcome.failed,
      };
    } on MissingPluginException {
      return MailOutcome.unsupported;
    } on PlatformException catch (e, s) {
      FeedbackService.logError(
        'Mail öffnen fehlgeschlagen: ${e.message}',
        context: 'MailService.openMail',
        stackTrace: s,
      );
      return MailOutcome.failed;
    }
  }

  /// Gibt [datei] aus der Hand und sagt, auf welchem Weg.
  ///
  /// [email] ist die Adresse des Kunden, oder null. Ohne Adresse wird die
  /// Mail-App nicht einmal versucht: Eine Mail ohne Empfänger ist kein
  /// Gewinn gegenüber dem Teilen-Blatt, aus dem sich auch WhatsApp wählen
  /// lässt.
  ///
  /// [openMailFn] und [shareFn] sind nur für den Test da; im Betrieb gelten
  /// die echten Wege.
  static Future<SendRoute> sendDocument({
    required File datei,
    required String betreff,
    required String text,
    String? email,
    Future<MailOutcome> Function({
      required String path,
      String? to,
      required String subject,
      required String body,
    })? openMailFn,
    Future<void> Function(File datei, String betreff, String text)? shareFn,
  }) async {
    final mailWeg = openMailFn ?? openMail;
    final adresse = (email ?? '').trim();

    if (adresse.isNotEmpty) {
      final ergebnis = await mailWeg(
        path: datei.path,
        to: adresse,
        subject: betreff,
        body: text,
      );
      if (ergebnis == MailOutcome.started) return SendRoute.mail;
      // Alles andere fällt auf das Teilen-Blatt zurück. Nichts anderes zu
      // tun hieße: ein Knopf, der nichts macht.
    }

    if (shareFn != null) {
      await shareFn(datei, betreff, text);
    } else {
      await SharePlus.instance.share(ShareParams(
        files: [XFile(datei.path, mimeType: 'application/pdf')],
        subject: betreff,
        text: text,
      ));
    }
    return SendRoute.share;
  }

  /// Der Satz nach dem Verschicken.
  ///
  /// Hier, weil ihn beide Bildschirme brauchen – und weil er sagen muss, was
  /// wirklich passiert ist: „als Mail an klaas@..." nur dann, wenn die
  /// Mail-App wirklich aufging.
  static String routeMessage(SendRoute weg, String? email) {
    final adresse = (email ?? '').trim();
    return switch (weg) {
      SendRoute.mail => 'Als Mail an $adresse',
      SendRoute.share => adresse.isEmpty
          ? 'Zum Teilen gegeben – beim Kunden steht keine E-Mail-Adresse'
          : 'Zum Teilen gegeben – keine Mail-App gefunden',
    };
  }
}
