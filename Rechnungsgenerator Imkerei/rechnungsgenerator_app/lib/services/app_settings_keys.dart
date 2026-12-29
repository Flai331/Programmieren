/// Die Namen der Einträge in `app_settings`.
///
/// Eine eigene Datei ohne Abhängigkeiten, damit sowohl der
/// `PersonalizationService` als auch die Datenbank-Migrationen sie benutzen
/// können, ohne sich gegenseitig zu importieren.
///
/// Als Konstanten, weil sie in der Datenbank stehen: ein Tippfehler im Namen
/// wäre eine stille Rückkehr zur Vorgabe.
library;

/// Die Namen der einstellbaren Zahlen.
class AppNumbers {
  /// Stunden im Wärmeschrank beim ersten Mal.
  static const String warmerFirstHours = 'waermeschrank_erst_h';

  /// Stunden, wenn der Eimer schon einmal drin war.
  static const String warmerRepeatHours = 'waermeschrank_wieder_h';

  /// Ab wann ein Eimer zu lange im Wärmeschrank steht.
  ///
  /// Nicht dasselbe wie „fertig": fertig ist er nach 48 h, aber bei 40 °C
  /// über Tage steigt der HMF, und Diastase und Invertase gehen kaputt. Diese
  /// Zahl ist die zweite Meldung – die, die den Honig schützt.
  static const String warmerMaxHours = 'waermeschrank_max_h';

  /// Nach wievielen Tagen eine fehlende Rechnung drängt.
  ///
  /// Gemessen vom Liefertag an; gelesen wird sie über
  /// `OrderInvoiceDeadline.days` (hier ohne Verweis, damit diese Datei ohne
  /// Abhängigkeiten bleibt).
  static const String invoiceGraceDays = 'rechnung_frist_tage';

  /// Bis zu welchem Rest in Gramm ein Eimer als leer durchgeht.
  ///
  /// Tara und Rückstellprobe – der Honig, der nie in ein Verkaufsglas kommt.
  /// Gelesen wird sie über `BucketRemainder.grams` (hier ohne Verweis, damit
  /// diese Datei ohne Abhängigkeiten bleibt).
  static const String remainderG = 'eimer_rest_g';

  /// Wie viele Tage nach der Fälligkeit die App an eine Rechnung erinnert.
  ///
  /// Null wäre am Fälligkeitstag selbst – auch das ist erlaubt, denn
  /// manchmal will man genau das. Gelesen wird sie über
  /// `DunningSchedule.graceDays` (hier ohne Verweis, damit diese Datei ohne
  /// Abhängigkeiten bleibt).
  static const String dunningGraceDays = 'mahnung_frist_tage';

  /// Wie viele Tage zwischen zwei Mahnstufen liegen sollen.
  ///
  /// Nicht dasselbe wie die Frist oben: Die erste Erinnerung richtet sich
  /// nach der Fälligkeit, die nächste Stufe nach der vorigen Mahnung.
  /// Gelesen über `DunningSchedule.stepDays`.
  static const String dunningStepDays = 'mahnung_abstand_tage';
}

/// Die Namen der einstellbaren Texte. Siehe [AppNumbers].
class AppTexts {
  /// Die Format-Vorlage für Rechnungsnummern.
  ///
  /// Lag bis v8 als Spalte an der Firma. Das war der falsche Ort: ohne
  /// angelegte Firmendaten war das Format nicht einzustellen – die Karte in
  /// den Einstellungen zeigte dann ein Rädchen, das sich nie wieder
  /// beruhigte –, und jedes Speichern der Firmendaten setzte es still
  /// zurück, weil der Firmen-Bildschirm die Firma ohne das Format neu
  /// aufbaute. Eine App-Einstellung gehört in die App-Einstellungen.
  static const String invoiceNumberPattern = 'rechnungsnummer_format';

  /// Wieviele Gläser je Glasgröße in einen Karton gehen.
  ///
  /// Als **ein** Text, zum Beispiel `250:20, 500:12, 1000:6` – nicht als
  /// eine Zahl je Größe: Welche Glasgrößen es gibt, steht nirgends fest
  /// (`JarSizes` lebt davon, was benutzt wird), und drei Einstellungen für
  /// drei Größen wären vier, sobald eine vierte Größe dazukommt.
  ///
  /// Gelesen wird sie über `CartonSizes.per` (hier ohne Verweis, damit
  /// diese Datei ohne Abhängigkeiten bleibt).
  static const String cartonSizes = 'karton_groessen';

  /// Das Zielgewicht der Völker – was im Herbst draufstehen soll.
  ///
  /// Als **ein** Text, zum Beispiel `20, Ableger:12, MiniPlus:6` – eine
  /// Zahl ohne Art gilt für alle. Nicht als eine Zahl je Art: Welche Arten
  /// es gibt, steht nirgends fest (`HiveKinds` ist freier Text).
  ///
  /// Gelesen wird sie über `HiveTargetWeights.forKind` (hier ohne Verweis,
  /// damit diese Datei ohne Abhängigkeiten bleibt).
  static const String hiveTargetWeights = 'stockgewicht_ziel';

  /// Wieviel Stockgewicht ein Kilo Futtermittel bringt, z.B. `0,75`.
  ///
  /// **Werkseinstellung ist nichts.** Zucker, Sirup und Fertigfutter
  /// bringen unterschiedlich viel, und das hängt am Mittel und am Volk.
  /// Steht nichts da, bleibt der Futterbedarf in Kilo Gewicht stehen – das
  /// ist weniger, aber es ist wahr.
  ///
  /// Gelesen wird sie über `FeedYield.feedFor` (hier ohne Verweis, damit
  /// diese Datei ohne Abhängigkeiten bleibt).
  static const String feedYield = 'futter_ausbeute';

  /// Die Adresse des Tapo-Steckers am Wärmeschrank, z.B. `192.168.1.42`.
  ///
  /// Von Hand, weil es im Netz keine Suche gibt, die wir nicht auch
  /// nachbauen müssten. Dafür der Hinweis, im Router eine feste Adresse zu
  /// vergeben: eine wandernde Adresse ist der häufigste Grund, warum die
  /// Kopplung eines Tages nicht mehr greift.
  static const String tapoHost = 'tapo_adresse';

  /// Der Bericht über die Umstellung auf Orte (Schema v27).
  ///
  /// Steht nur da, bis der Imker ihn abgehakt hat: Er sagt, welcher Platz
  /// zu welchem Ort und welcher Nummer geworden ist, und was sich nicht
  /// eindeutig lesen ließ. Danach wird die Zeile gelöscht — ein Hinweis,
  /// der für immer stehen bleibt, wird nicht gelesen.
  static const String placeMigration = 'orte_umstellung';

  /// Die abgeleiteten Zugangs-Hashes des TP-Link-Kontos, als Hex.
  ///
  /// **Nicht das Passwort.** Das lokale Protokoll rechnet nur mit diesen
  /// Hashes; damit kommt man an den Stecker im eigenen WLAN, aber nicht ins
  /// TP-Link-Konto. Zwei, weil die Stecker zwei Ableitungen benutzen und
  /// erst der Handschlag verrät, welche das Gerät will.
  static const String tapoAuthV2 = 'tapo_auth_v2';
  static const String tapoAuthV1 = 'tapo_auth_v1';

  /// Der Text der Zahlungserinnerung.
  ///
  /// Drei eigene Einträge und nicht ein Text mit Trennzeichen: Die Stufen
  /// stehen fest (`DunningStage` kennt genau diese drei), anders als die
  /// Glasgrößen oder die Beutenarten. Welche Platzhalter es gibt, steht bei
  /// `DunningTemplates` (hier ohne Verweis, damit diese Datei ohne
  /// Abhängigkeiten bleibt).
  static const String dunningTextReminder = 'mahnung_text_erinnerung';

  /// Der Text der 1. Mahnung. Siehe [dunningTextReminder].
  static const String dunningTextFirst = 'mahnung_text_erste';

  /// Der Text der 2. Mahnung. Siehe [dunningTextReminder].
  static const String dunningTextSecond = 'mahnung_text_zweite';

  /// Die Zeile, die im Kopf des Wanderbuchs steht – vom Imker selbst
  /// getippt.
  ///
  /// Name und Anschrift stehen in den Betriebsdaten; was ein Wanderbuch
  /// sonst noch oben tragen soll — eine Registriernummer, eine
  /// Veterinärnummer, ein Kreis —, steht nirgends in der App und wird auch
  /// nicht erfunden. Ein freies Feld ist ehrlicher als eine Pflichtangabe,
  /// die die App sich ausdenkt.
  static const String travelLogHeader = 'wanderbuch_kopf';

  /// Mit welcher Linse die Lupe aufgeht – die Kamera-Kennung, die Android
  /// meldet.
  ///
  /// Gemerkt wird die Kennung und nicht die Stelle in der Liste: Android
  /// darf die Reihenfolge ändern. Welche der Rückkameras am nächsten
  /// scharf stellt, sagt die Kamera-Bibliothek nicht – darum probiert der
  /// Imker einmal durch, und seine Wahl steht hier.
  static const String magnifierCamera = 'lupe_linse';

  /// Welche Oberkategorien unter „Mehr“ aufgeklappt sind.
  ///
  /// Die Schlüssel der aufgeklappten Gruppen, durch Komma getrennt. Leer
  /// heißt: alle zu – so geht der Bildschirm das erste Mal auf, und so
  /// sieht man auf einen Blick, was es überhaupt gibt.
  ///
  /// Gemerkt wird, **was offen ist**, nicht was zu ist: Eine Gruppe, die es
  /// noch nicht gab, ist damit zu und nicht versehentlich offen.
  static const String moreOpenGroups = 'mehr_offene_gruppen';

  /// Welche Einstellungs-Abschnitte unter „Mehr“ aufgeklappt sind.
  ///
  /// Dieselbe Schreibweise wie [moreOpenGroups] – die Kennungen der
  /// offenen Abschnitte, durch Komma getrennt, leer heißt alle zu. Ein
  /// **eigener** Schlüssel, damit sich Abschnitts- und Gruppenkennungen
  /// nicht in die Quere kommen: Beides steht unter „Mehr“, ist aber
  /// zweierlei, und ein gemeinsamer Wert würde beim ersten Namensgleichen
  /// das falsche aufklappen.
  static const String moreOpenSections = 'mehr_offene_abschnitte';

  /// Zeigt der Gerätetest nur die Sternzeilen? „1“ heißt ja.
  static const String deviceTestStarsOnly = 'geraetetest_nur_sterne';

  /// Die Prüfnummer, an der der geführte Durchgang zuletzt stand.
  ///
  /// Leer heißt: Er lief noch nicht, oder er ist durch. Dann fängt er
  /// bei der ersten Zeile ohne Haken an — wer die App neu aufspielt,
  /// soll nicht erst suchen müssen, wo er war.
  static const String guidedTestAt = 'geraetetest_gefuehrt_bei';
}
