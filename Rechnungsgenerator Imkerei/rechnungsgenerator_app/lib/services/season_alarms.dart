import '../models/season_bundle.dart';
import '../models/year_day.dart';
import '../utils/feedback_service.dart';
import 'season_service.dart';
import 'warmer_alarms.dart';

/// Meldet am Stichtag, den der Imker für einen Gang gesetzt hat.
///
/// Die Weckzeit setzt dieselbe Stelle wie beim Wärmeschrank
/// ([WarmerAlarms.scheduleAt]) – nur unter dem Meldekanal
/// [AlarmChannel.season], damit über der Meldung „Saisonarbeiten" steht.
/// Die Kennung rechnet die Kotlin-Seite aus Gang **und** [kind], also hält
/// jeder Gang seine eigene Meldung.
///
/// **Eine Weckzeit je Gang, immer nur die nächste.** Der Stichtag kommt
/// jedes Jahr wieder, eine Weckzeit gilt aber für einen Zeitpunkt. Gesetzt
/// wird darum die nächste Wiederkehr; die übernächste setzt [reregister]
/// beim nächsten Start der App.
class SeasonAlarms {
  static final SeasonAlarms _instance = SeasonAlarms._internal();
  SeasonAlarms._internal();
  factory SeasonAlarms() => _instance;

  /// Die Art, unter der die Weckzeit eines Gangs hängt.
  static const String kind = 'stichtag';

  /// Zu welcher Stunde die Meldung kommt – morgens um acht.
  ///
  /// Nicht um Mitternacht: Eine Meldung, die um 0 Uhr kommt, ist am Morgen
  /// schon weggewischt. Und keine Uhrzeit zum Einstellen, solange niemand
  /// eine andere braucht – ein Feld, das nur eine Zahl verschiebt, ist eine
  /// Stelle mehr zum Falschmachen.
  static const int hour = 8;

  /// Der Zeitpunkt, zu dem die nächste Meldung für diesen Tag fällig ist –
  /// null, wenn kein Tag steht.
  ///
  /// **Die nächste Wiederkehr**, nicht der Tag in diesem Jahr: Ist der
  /// Stichtag heute um acht schon vorbei, ist die Meldung dieses Jahr
  /// gelaufen, und fällig ist sie im nächsten. Eine Weckzeit in der
  /// Vergangenheit setzt [WarmerAlarms.scheduleAt] ohnehin nicht.
  static DateTime? dueAtOf(YearDay? tag, {DateTime? now}) {
    if (tag == null) return null;
    final jetzt = now ?? DateTime.now();
    final diesesJahr = tag.inYear(jetzt.year);
    final ziel = DateTime(diesesJahr.year, diesesJahr.month, diesesJahr.day,
        hour);
    if (ziel.isAfter(jetzt)) return ziel;
    final naechstes = tag.inYear(jetzt.year + 1);
    return DateTime(
        naechstes.year, naechstes.month, naechstes.day, hour);
  }

  /// Der Titel der Meldung: der Gang, denn danach sucht er in der App.
  static String titleFor(SeasonBundle gang) => '${gang.title}: Stichtag';

  /// Der Text: das Datum und was im Gang steht.
  ///
  /// **Kein „heute"**: Die Meldung kommt ungenau (Doze, siehe
  /// `WarmerAlarms.kt`), und nach Mitternacht wäre „heute" falsch. Das
  /// Datum stimmt dagegen immer.
  static String textFor(SeasonBundle gang, YearDay tag) {
    final arbeiten = [for (final a in gang.tasks) a.title];
    if (arbeiten.isEmpty) return 'Stichtag ist der ${tag.label}.';
    return 'Stichtag ist der ${tag.label}. Im Gang: '
        '${arbeiten.join(", ")}.';
  }

  /// Die Weckzeit eines Gangs setzen – oder nichts tun, wenn kein Tag steht.
  Future<bool> scheduleFor(SeasonBundle gang, {DateTime? now}) async {
    final tag = SeasonService.dayOf(gang.id);
    final wann = dueAtOf(tag, now: now);
    if (tag == null || wann == null) return false;
    return WarmerAlarms().scheduleAt(
      bucketId: gang.id,
      kind: kind,
      dueAt: wann,
      title: titleFor(gang),
      text: textFor(gang, tag),
      alarmChannel: AlarmChannel.season,
      now: now,
    );
  }

  /// Die Weckzeit eines Gangs abnehmen – wenn der Tag weggenommen wurde.
  Future<void> cancelFor(String bundleId) =>
      WarmerAlarms().cancel(bundleId, kinds: const [kind]);

  /// Den gespeicherten Stichtag übernehmen: Weckzeit setzen – oder
  /// abnehmen, wenn keiner mehr steht.
  ///
  /// Die eine Stelle, die der Bildschirm nach jeder Änderung ruft. Ohne das
  /// vorherige Abnehmen bliebe nach dem Wegnehmen des Tages die Weckzeit von
  /// voriger Woche stehen, und die meldete sich.
  ///
  /// Gibt zurück, ob danach eine Weckzeit steht.
  Future<bool> applyDay(SeasonBundle gang, {DateTime? now}) async {
    await cancelFor(gang.id);
    return scheduleFor(gang, now: now);
  }

  /// Alle Weckzeiten für Gänge neu setzen.
  ///
  /// Nötig aus demselben Grund wie [WarmerAlarms.reregister]: Ein Neustart
  /// des Handys löscht die Weckzeiten, die Stichtage stehen aber in den
  /// Einstellungen. Und nötig, weil eine Weckzeit nur für die nächste
  /// Wiederkehr gilt – nach der Meldung setzt der nächste Start die des
  /// folgenden Jahres.
  ///
  /// Abgenommen wird dabei **jeder** Gang zuerst: Ein weggenommener
  /// Stichtag hätte sonst noch seine Weckzeit von voriger Woche stehen, und
  /// die meldete sich.
  ///
  /// Gibt zurück, für wie viele Gänge eine Weckzeit steht.
  Future<int> reregister({DateTime? now}) async {
    try {
      var gesetzt = 0;
      for (final gang in SeasonBundleCatalog.bundles) {
        if (await applyDay(gang, now: now)) gesetzt++;
      }
      if (gesetzt > 0) {
        FeedbackService.log('📅 Saison: $gesetzt Stichtag-Weckzeiten gesetzt');
      }
      return gesetzt;
    } catch (e) {
      FeedbackService.log('⚠️ Stichtag-Weckzeiten nicht gesetzt: $e');
      return 0;
    }
  }
}
