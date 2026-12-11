import '../services/app_settings_keys.dart';
import '../utils/app_utils.dart';
import 'payment_reminder_model.dart';

/// Wann eine unbezahlte Rechnung drängt und wie weit die Stufen auseinander
/// liegen.
///
/// Zwei Zahlen und nicht eine: Die **erste** Erinnerung richtet sich nach der
/// Fälligkeit der Rechnung, die **nächste** Stufe nach der vorigen Mahnung.
/// Mit einer Zahl allein müsste die zweite Mahnung wieder von der Fälligkeit
/// aus gerechnet werden – dann wären Erinnerung und erste Mahnung am selben
/// Tag fällig, sobald der Imker eine Woche nicht hingesehen hat.
///
/// Einstellbar wie die Wärmeschrank-Stunden ([HoneyWarmer]): die Zahlen
/// liegen unter [AppNumbers.dunningGraceDays] und
/// [AppNumbers.dunningStepDays] in den App-Einstellungen, werden beim Laden
/// hierher geschoben und von hier gelesen.
class DunningSchedule {
  /// Sieben Tage nach der Fälligkeit. Eine Woche verzeiht die Post, einen
  /// Urlaub und den Freitagnachmittag, an dem die Überweisung liegen blieb.
  static const int defaultGraceDays = 7;

  /// Zehn Tage zwischen zwei Stufen. Kürzer wirkt gehetzt, länger lässt die
  /// Sache einschlafen.
  static const int defaultStepDays = 10;

  /// Null Tage sind erlaubt: Wer am Fälligkeitstag selbst erinnern will,
  /// soll das können. Beim Abstand nicht – zwei Stufen am selben Tag sind
  /// keine zwei Stufen.
  static const int minGraceDays = 0;
  static const int minStepDays = 1;
  static const int maxDays = 365;

  static int _graceDays = defaultGraceDays;
  static int _stepDays = defaultStepDays;

  /// Tage nach der Fälligkeit, bis die erste Erinnerung fällig ist.
  static int get graceDays => _graceDays;

  /// Tage zwischen der letzten verschickten Stufe und der nächsten.
  static int get stepDays => _stepDays;

  /// Die Einstellungen übernehmen. Unbrauchbares fällt auf die Vorgabe
  /// zurück – getrennt je Zahl, damit ein Tippfehler bei der einen nicht
  /// die andere mitnimmt.
  static void apply({double? graceDays, double? stepDays}) {
    _graceDays = _tage(graceDays, defaultGraceDays, minGraceDays);
    _stepDays = _tage(stepDays, defaultStepDays, minStepDays);
  }

  static int _tage(double? wert, int vorgabe, int kleinstes) {
    // `isFinite` statt `isNaN`: auch unendlich muss heraus, sonst wirft
    // `round()` einen UnsupportedError und die App startet nicht mehr.
    if (wert == null || !wert.isFinite) return vorgabe;
    final gerundet = wert.round();
    if (gerundet < kleinstes || gerundet > maxDays) return vorgabe;
    return gerundet;
  }

  static void useDefaults() {
    _graceDays = defaultGraceDays;
    _stepDays = defaultStepDays;
  }
}

/// Die Texte für Zahlungserinnerung und Mahnungen.
///
/// Drei eigene Einstellungen ([AppTexts.dunningTextReminder] und
/// Geschwister) und kein Text mit Trennzeichen: Die Stufen stehen fest
/// ([DunningStage] kennt genau diese drei), anders als die Glasgrößen in
/// [CartonSizes] oder die Beutenarten in [HiveTargetWeights].
///
/// **Der Betreff steht nicht dabei.** Er ergibt sich aus Stufe und
/// Rechnungsnummer ([subjectFor]) – eine eigene Einstellung dafür wäre eine
/// vierte Stelle, an der dasselbe stünde.
class DunningTemplates {
  /// Die Platzhalter, die in einer Vorlage stehen dürfen – in dieser
  /// Schreibweise, mit Klammern.
  ///
  /// Als Liste und nicht nur als Prosa im Kommentar: Der
  /// Einstellungs-Bildschirm zeigt sie dem Imker an, und zwei Listen
  /// liefen auseinander.
  static const List<String> placeholders = [
    '{nummer}',
    '{datum}',
    '{betrag}',
    '{faellig}',
    '{tage}',
    '{kunde}',
  ];

  /// Was jeder Platzhalter bedeutet – für den Einstellungs-Bildschirm.
  static const Map<String, String> placeholderHelp = {
    '{nummer}': 'Rechnungsnummer',
    '{datum}': 'Rechnungsdatum',
    '{betrag}': 'Rechnungsbetrag',
    '{faellig}': 'Fälligkeitstag',
    '{tage}': 'Tage seit der Fälligkeit',
    '{kunde}': 'Name des Kunden',
  };

  static const String standardReminder = '''
Sehr geehrte Damen und Herren,

sicher ist es Ihrer Aufmerksamkeit entgangen: Die Rechnung {nummer} vom {datum} über {betrag} war am {faellig} fällig und ist bis heute nicht bei mir eingegangen – seit {tage} Tagen.

Bitte sehen Sie noch einmal nach. Hat sich unsere Post gekreuzt, betrachten Sie dieses Schreiben als gegenstandslos.

Mit freundlichen Grüßen''';

  static const String standardFirst = '''
Sehr geehrte Damen und Herren,

die Rechnung {nummer} vom {datum} über {betrag} war am {faellig} fällig und ist seit {tage} Tagen offen. Eine Zahlungserinnerung habe ich Ihnen bereits geschickt.

Ich bitte Sie, den Betrag jetzt zu überweisen.

Mit freundlichen Grüßen''';

  static const String standardSecond = '''
Sehr geehrte Damen und Herren,

die Rechnung {nummer} vom {datum} über {betrag} ist trotz Erinnerung und Mahnung nicht bezahlt. Sie war am {faellig} fällig und ist seit {tage} Tagen offen.

Dies ist die letzte Mahnung aus meinem Haus. Geht der Betrag nicht ein, gebe ich die Forderung weiter.

Mit freundlichen Grüßen''';

  static const Map<DunningStage, String> standard = {
    DunningStage.reminder: standardReminder,
    DunningStage.first: standardFirst,
    DunningStage.second: standardSecond,
  };

  static final Map<DunningStage, String> _vorlagen = Map.of(standard);

  /// Die Vorlage einer Stufe, noch mit Platzhaltern.
  static String of(DunningStage stage) =>
      _vorlagen[stage] ?? standard[stage]!;

  /// Der Name der Einstellung zu einer Stufe – damit der
  /// Einstellungs-Bildschirm nicht selbst zuordnen muss.
  static String keyOf(DunningStage stage) => switch (stage) {
        DunningStage.reminder => AppTexts.dunningTextReminder,
        DunningStage.first => AppTexts.dunningTextFirst,
        DunningStage.second => AppTexts.dunningTextSecond,
      };

  /// Die Einstellungen übernehmen.
  ///
  /// **Ein leeres Feld bedeutet die Vorgabe** – wie bei [CartonSizes]. Ein
  /// leerer Mahntext wäre keine Einstellung, sondern eine leere Mail.
  static void apply(Map<DunningStage, String?> texte) {
    for (final stufe in DunningStage.values) {
      final text = texte[stufe];
      _vorlagen[stufe] = (text == null || text.trim().isEmpty)
          ? standard[stufe]!
          : text;
    }
  }

  static void useDefaults() {
    _vorlagen
      ..clear()
      ..addAll(standard);
  }

  /// Der Betreff: „2. Mahnung zur Rechnung 2026-014".
  static String subjectFor(DunningStage stage, String invoiceNumber) =>
      '${stage.label} zur Rechnung $invoiceNumber';

  /// Die Platzhalter ersetzen.
  ///
  /// Hier und nicht im Dienst: Die Vorschau im Dialog und die Mail, die
  /// hinausgeht, müssen denselben Text zeigen. Zweimal ersetzen hieße,
  /// irgendwann zwei verschiedene Texte zu haben.
  ///
  /// Was nicht in [placeholders] steht, bleibt stehen – auch eine geschweifte
  /// Klammer, die der Imker selbst getippt hat. Lieber ein sichtbarer
  /// `{preis}` im Text als ein stillschweigend gelöschtes Wort.
  static String fill(
    String template, {
    required String invoiceNumber,
    required DateTime date,
    required double total,
    required DateTime dueDate,
    required int daysOverdue,
    required String customer,
  }) {
    return template
        .replaceAll('{nummer}', invoiceNumber)
        .replaceAll('{datum}', AppUtils.formatDate(date))
        .replaceAll('{betrag}', AppUtils.formatCurrency(total))
        .replaceAll('{faellig}', AppUtils.formatDate(dueDate))
        .replaceAll('{tage}', '$daysOverdue')
        .replaceAll('{kunde}', customer);
  }
}
