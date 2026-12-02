import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'absturz.dart';
import 'bilder.dart';
import 'boerse.dart';
import 'claude.dart';
import 'drucker.dart';
import 'feeds.dart';
import 'gemini.dart';
import 'modelle.dart';
import 'protokoll.dart';
import 'schach.dart';
import 'stand.dart';
import 'wetter.dart';

const maxMeldungen = 160;

/// Obergrenze für das gesamte Material an die KI (Zeichen) – hält Anfrage und Kosten im Rahmen.
const maxMaterial = 120000;

/// Kürzt die Texte gleichmäßig, bis alles zusammen unter [maxMaterial] liegt.
List<Meldung> kuerzeMaterial(List<Meldung> meldungen) {
  for (final grenze in [1500, 1000, 700, 450, 300]) {
    final summe = meldungen.fold<int>(0, (n, m) => n + m.titel.length + (m.text.length < grenze ? m.text.length : grenze));
    if (summe <= maxMaterial || grenze == 300) {
      return [
        for (final m in meldungen)
          m.text.length <= grenze
              ? m
              : Meldung(
                  rubrik: m.rubrik,
                  quelle: m.quelle,
                  titel: m.titel,
                  text: '${m.text.substring(0, grenze)}…',
                  link: m.link,
                  zeit: m.zeit,
                  sprache: m.sprache,
                ),
      ];
    }
  }
  return meldungen;
}

/// Einfache Ausgabe ohne KI: Schlagzeilen + Anrisstexte.
Map<String, dynamic> ohneKi(List<Meldung> meldungen, int seiten, String gruss) {
  final proRubrik = 3 + 3 * seiten;
  final rubriken = <String, List<Map<String, dynamic>>>{};
  final ids = <Meldung, int>{for (var i = 0; i < meldungen.length; i++) meldungen[i]: i};
  for (final m in meldungen) {
    final liste = rubriken.putIfAbsent(m.rubrik, () => []);
    if (liste.length < proRubrik) {
      liste.add({'titel': m.titel, 'text': m.text, 'quellen': [m.quelle], 'ids': [ids[m]]});
    }
  }
  Map<String, dynamic> aufmacher = {'titel': 'Keine neuen Meldungen', 'unterzeile': '', 'text': '', 'quellen': [], 'ids': []};
  for (final liste in rubriken.values) {
    if (liste.isNotEmpty) {
      aufmacher = {...liste.removeAt(0), 'unterzeile': ''};
      break;
    }
  }
  return {
    'aufmacher': aufmacher,
    'rubriken': [
      for (final e in rubriken.entries)
        if (e.value.isNotEmpty) {'name': e.key, 'artikel': e.value},
    ],
    'kurz_notiert': <String>[],
    'gute_nachricht': null,
    'gruss': gruss,
  };
}

/// Wie oft eine Ausgabe, die wegen einer KI-Störung (Überlastung, Funkloch)
/// ohne KI erschien, später noch einmal mit KI gesetzt wird.
const kiNachholen = 2;

/// Abstand zwischen den Versuchen (die Ausgabe startet 25 min vor der Lesezeit)
const kiNachholenNach = Duration(minutes: 12);

/// Steht für heute noch ein KI-Nachholversuch aus? (prefs 'nachbessern' = 'datum:n')
Future<int> kiVersuche(String datum) async {
  try {
    final t = ((await SharedPreferences.getInstance()).getString('nachbessern') ?? '').split(':');
    return t.length == 2 && t[0] == datum ? int.tryParse(t[1]) ?? 0 : 0;
  } catch (_) {
    return 0;
  }
}

/// Erstellt eine Ausgabe für heute und speichert sie.
/// [neuSetzen]: die heutige Ausgabe noch einmal setzen (z. B. nachdem Artikel
/// durchgestrichen wurden) – gleiche Nummer, gleicher Zeitraum.
/// [nachbessern]: wie neuSetzen, aber als Nachholversuch nach einer KI-Störung –
/// danach wird wie bei einer neuen Ausgabe gedruckt.
Future<Ausgabe> erstelleAusgabe(
  AppStand stand, {
  void Function(String schritt)? fortschritt,
  DateTime? jetzt,
  bool neuSetzen = false,
  bool nachbessern = false,
  http.Client? client,
}) =>
    mitSchritt(
        nachbessern ? 'Neusetzen mit KI' : neuSetzen ? 'Neusetzen der Ausgabe' : 'Erstellen der Ausgabe',
        () => _erstelle(stand,
            fortschritt: fortschritt, jetzt: jetzt, neuSetzen: neuSetzen, nachbessern: nachbessern, client: client));

Future<Ausgabe> _erstelle(
  AppStand stand, {
  void Function(String schritt)? fortschritt,
  DateTime? jetzt,
  required bool neuSetzen,
  required bool nachbessern,
  http.Client? client,
}) async {
  final now = jetzt ?? DateTime.now();
  final plan = stand.planFuer(now);
  final e = stand.einstellungen;
  final seiten = plan.regel.seiten.clamp(mindestSeiten, hoechstSeiten);
  final ersetzt = (neuSetzen || nachbessern) && stand.neuesteEchte?.datum == isoDatum(now) ? stand.neuesteEchte : null;
  var kiStoerung = false;

  // Nachrichten seit der letzten Ausgabe – mindestens 12 h, höchstens 36 h zurück
  final vorige = ersetzt == null
      ? stand.neuesteEchte
      : stand.ausgaben.where((a) => !a.vorschau && a.erstellt.isBefore(ersetzt.erstellt) && a.datum != ersetzt.datum).firstOrNull;
  var seit = vorige?.erstellt ?? now.subtract(const Duration(hours: 24));
  final min = now.subtract(const Duration(hours: 12));
  final max = now.subtract(const Duration(hours: 36));
  if (seit.isAfter(min)) seit = min;
  if (seit.isBefore(max)) seit = max;

  fortschritt?.call('Hole Nachrichten …');
  final kaputt = <String>[];
  final quellen = stand.rubriken.fold<int>(0, (n, r) => n + r.feeds.length);
  var meldungen = await holeMeldungen(stand.rubriken, seit.toUtc(),
      fortschritt: (f, g) => fortschritt?.call('Hole Nachrichten ($f von $g Quellen) …'),
      beiFehler: (feed, fehler) {
        kaputt.add(feed.name);
        Protokoll.fehler('Quelle', '${feed.name}: $fehler (${feed.adresse})');
      },
      client: client);
  await Protokoll.info('Quellen', '${quellen - kaputt.length} von $quellen Quellen geliefert, ${meldungen.length} neue Meldungen');
  if (meldungen.length > maxMeldungen) meldungen = meldungen.sublist(0, maxMeldungen);
  meldungen = kuerzeMaterial(meldungen);

  fortschritt?.call('Hole Wetter …');
  final wetter = await holeWetter(e.wetterOrt, e.breite, e.laenge);
  if (wetter == null && e.breite != null) Protokoll.fehler('Wetter', 'Open-Meteo nicht erreichbar (${e.wetterOrt})');

  final vorher = schichtNamen[plan.vorher]!;
  final heute = schichtNamen[plan.heute]!;
  final info = 'nach $vorher · heute $heute';
  final situation = 'Gestern: $vorher. Heute: $heute. Gelesen wird gegen ${plan.regel.uhrzeit} Uhr.';
  const grussOhne = 'Guten Morgen! Hier sind die Nachrichten seit der letzten Ausgabe.';

  final nummer = ersetzt?.nummer ?? (stand.neuesteEchte?.nummer ?? 0) + 1;
  // Börsenschule: jede neue Ausgabe die nächste Lektion, neu gesetzt bleibt sie gleich
  final lektion = ((ersetzt?.inhalt['boerse_lektion'] as num?)?.toInt() ?? stand.boerseLektion) % lehrplan.length;
  Map<String, dynamic> inhalt;
  var ohne = true;
  String? hinweis;
  if (meldungen.isEmpty) {
    inhalt = ohneKi(meldungen, seiten, grussOhne);
    hinweis = 'Es kamen keine Meldungen an. Besteht eine Internetverbindung? Liefern die Quellen (Quellen → Testen)?';
  } else if (!e.mitKi) {
    inhalt = ohneKi(meldungen, seiten, grussOhne);
    if (e.modell != 'aus') hinweis = 'Ohne KI erstellt – trag in den Einstellungen einen ${e.istGemini ? 'Gemini-' : 'API-'}Schlüssel ein.';
  } else {
    fortschritt?.call('${e.istGemini ? 'Gemini' : 'Claude'} schreibt die Zeitung … (1–3 Minuten)');
    try {
      final rubrikNamen = stand.rubriken.map((r) => r.name).toList();
      inhalt = e.istGemini
          ? await zusammenfassenGemini(
              apiKey: e.geminiKey,
              modell: e.geminiModell,
              meldungen: meldungen,
              seiten: seiten,
              situation: situation,
              rubriken: rubrikNamen,
              interessen: stand.interessen,
              wenigerDavon: stand.wenigerDavon,
              gestrichen: stand.gestrichen,
              lektion: lektion,
              client: client,
              fortschritt: (n) => fortschritt?.call('Gemini schreibt die Zeitung … $n Zeichen'),
            )
          : await zusammenfassen(
              apiKey: e.apiKey,
              modell: e.modell,
              meldungen: meldungen,
              seiten: seiten,
              situation: situation,
              rubriken: rubrikNamen,
              interessen: stand.interessen,
              wenigerDavon: stand.wenigerDavon,
              gestrichen: stand.gestrichen,
              lektion: lektion,
              client: client,
            );
      ohne = false;
      await Protokoll.info('KI', '${e.istGemini ? 'Gemini ${e.geminiModell}' : e.modell}: Zeitung geschrieben');
    } on KiFehler catch (f) {
      inhalt = ohneKi(meldungen, seiten, grussOhne);
      // Überlastung/Funkloch geht meist vorbei – Schlüssel- oder Formatfehler nicht
      kiStoerung = f.verbindung || (f.status ?? 0) >= 500;
      hinweis = 'KI-Zusammenfassung fehlgeschlagen: ${f.meldung}';
      await Protokoll.fehler('KI', '${e.istGemini ? 'Gemini ${e.geminiModell}' : e.modell}: ${f.meldung}');
    }
  }
  fortschritt?.call('Hole die Schachaufgabe …');
  inhalt['schach'] = (await holeSchach(now, client: client)).toJson();
  inhalt['boerse_lektion'] = lektion;

  final roh = [
    for (var i = 0; i < meldungen.length; i++)
      {
        'id': i,
        'titel': meldungen[i].titel,
        'quelle': meldungen[i].quelle,
        'link': meldungen[i].link,
        if (meldungen[i].bild != null) 'bild': meldungen[i].bild,
      },
  ];
  fortschritt?.call('Hole die Bilder …');
  final bc = client ?? http.Client();
  try {
    await bilderEinsetzen(inhalt, roh, isoDatum(now), client: bc);
  } catch (err) {
    await Protokoll.fehler('Bilder', err);
  } finally {
    if (client == null) bc.close();
  }

  if (kaputt.isNotEmpty) {
    final nicht = 'Nicht erreichbar: ${kaputt.join(', ')}.';
    hinweis = hinweis == null ? nicht : '$hinweis $nicht';
  }

  // Ohne KI wegen einer Störung: gleich noch einmal versuchen, Druck so lange zurückhalten
  var druckZurueck = false;
  final datum = isoDatum(now);
  final versuche = nachbessern ? await kiVersuche(datum) : 0;
  if (kiStoerung && nachholenPlanen != null && versuche < kiNachholen) {
    try {
      await nachholenPlanen!(kiNachholenNach);
      await (await SharedPreferences.getInstance()).setString('nachbessern', '$datum:${versuche + 1}');
      druckZurueck = true;
      final um = uhrzeit(now.add(kiNachholenNach));
      hinweis = '${hinweis == null ? '' : '$hinweis '}Neuer Versuch mit KI gegen $um Uhr – die Ausgabe wird dann ersetzt.';
      await Protokoll.info('KI', 'Neuer Versuch mit KI gegen $um Uhr${e.zustellung == 'drucker' ? ', gedruckt wird danach' : ''}');
    } catch (err) {
      await Protokoll.fehler('KI', 'Neuer Versuch nicht planbar: $err');
    }
  } else if (nachbessern) {
    try {
      await (await SharedPreferences.getInstance()).remove('nachbessern');
    } catch (_) {}
    if (nachbessern && !ohne) await Protokoll.info('KI', 'Ausgabe mit KI nachgeliefert');
  }

  final ausgabe = Ausgabe(
    erstellt: now,
    datum: datum,
    info: ersetzt == null || nachbessern ? info : '$info · neu gesetzt',
    inhalt: inhalt,
    seiten: seiten,
    meldungen: roh,
    wetter: wetter,
    ohneKi: ohne,
    hinweis: hinweis,
    nummer: nummer,
  );
  await stand.ausgabeSpeichern(ausgabe);
  if (ersetzt == null) {
    stand.boerseLektion = (lektion + 1) % lehrplan.length;
    await stand.speichern();
  }
  if (e.zustellung != 'app') {
    final mitDruck = (ersetzt == null || nachbessern) && !druckZurueck;
    fortschritt?.call(e.zustellung == 'drucker' && mitDruck ? 'Speichere und drucke …' : 'Speichere die PDF-Datei …');
    // Neu gesetzte Ausgaben werden nur abgelegt, gedruckt wird dann per Hand.
    await zustellen(ausgabe, e, mitDruck: mitDruck, client: client, speichern: stand.speichern);
  }
  fortschritt?.call('Fertig');
  return ausgabe;
}
