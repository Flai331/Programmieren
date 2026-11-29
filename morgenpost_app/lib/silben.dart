/// Einfache deutsche Silbentrennung für den Blocksatz im PDF.
///
/// In schmalen Zeitungsspalten reißt Blocksatz ohne Trennung große Lücken
/// zwischen die Wörter. Damals wurde selbstverständlich getrennt. Das
/// pdf-Paket ruft [trenne] für Wörter auf, die nicht mehr in die Zeile passen,
/// und hängt den Bindestrich selbst an.
///
/// Regeln (vereinfacht nach der Rechtschreibung von 1996):
/// - ein Konsonant zwischen zwei Vokalen kommt auf die neue Zeile (Ta-ge),
/// - von mehreren Konsonanten nur der letzte (Fens-ter, Kis-te),
/// - ch, ck, sch, ph, th, qu bleiben zusammen (Bü-cher, Zu-cker),
/// - Vokalfolgen (ei, au, ie …) werden nie getrennt,
/// - häufige Vorsilben werden als Ganzes abgetrennt (Ver-ant-wor-tung),
/// - vorn bleiben mindestens 2, hinten mindestens 3 Buchstaben.
/// Bei Zusammensetzungen kann sie danebenliegen; das ist selten und lesbar.
library;

const _vokale = 'aeiouyäöüAEIOUYÄÖÜ';
const _zusammen = ['sch', 'ch', 'ck', 'ph', 'th', 'qu'];
const _immerVorsilbe = ['ver', 'zer', 'ent'];
const _vorsilben = ['über', 'unter', 'wieder', 'zurück', 'nach', 'auf', 'aus', 'ein', 'mit', 'vor', 'bei', 'ab', 'an', 'be', 'ge'];

final _buchstabe = RegExp(r'[A-Za-zÄÖÜäöüß]');

bool _vokal(String c) => _vokale.contains(c);

const _anlaute = ['schr', 'spr', 'str', 'sch', 'sp', 'st', 'pr', 'br', 'tr', 'dr', 'kr', 'gr', 'fr', 'pl', 'bl', 'kl', 'gl', 'fl', 'ch', 'qu', 'zw', 'schw'];

/// Beginnt [rest] mit Konsonant + Vokal oder einem üblichen Anlaut (str, pr …)?
bool _anlaut(String rest) {
  if (_vokal(rest[0])) return false;
  if (rest.length > 1 && _vokal(rest[1])) return true;
  return _anlaute.any((a) => rest.startsWith(a) && rest.length > a.length && _vokal(rest[a.length]));
}

List<String> trenne(String wort) {
  // Satzzeichen vorn und hinten abtrennen, nur reine Buchstabenwörter trennen.
  var anfang = 0, ende = wort.length;
  while (anfang < ende && !_buchstabe.hasMatch(wort[anfang])) {
    anfang++;
  }
  while (ende > anfang && !_buchstabe.hasMatch(wort[ende - 1])) {
    ende--;
  }
  final kern = wort.substring(anfang, ende);
  if (kern.length < 6 || kern.split('').any((c) => !_buchstabe.hasMatch(c))) return [wort];
  // Abkürzungen und Großbuchstaben-Wörter (UNO, NATO) nicht trennen.
  if (kern == kern.toUpperCase()) return [wort];

  final stellen = trennstellen(kern);
  if (stellen.isEmpty) return [wort];
  final teile = <String>[];
  var von = 0;
  for (final s in stellen) {
    teile.add(kern.substring(von, s));
    von = s;
  }
  teile.add(kern.substring(von));
  teile[0] = wort.substring(0, anfang) + teile[0];
  teile[teile.length - 1] = teile.last + wort.substring(ende);
  return teile;
}

/// Mögliche Trennstellen (Index, vor dem getrennt wird) in einem Wort aus Buchstaben.
List<int> trennstellen(String kern) {
  final klein = kern.toLowerCase();
  final stellen = <int>{};
  var start = 0;

  // Vorsilbe
  for (final v in [..._immerVorsilbe, ..._vorsilben]) {
    if (!klein.startsWith(v)) continue;
    final rest = klein.substring(v.length);
    if (rest.length < 4 || !rest.split('').any(_vokal)) continue;
    // Andere Vorsilben nur, wenn danach eine Silbe sauber beginnt (Be-richt, aber Ber-lin)
    if (!_immerVorsilbe.contains(v) && !_anlaut(rest)) continue;
    stellen.add(v.length);
    start = v.length;
    break;
  }

  // Silbenkerne finden: Folgen von Vokalen
  final kerne = <(int, int)>[]; // [von, bis)
  var i = start;
  while (i < klein.length) {
    if (_vokal(klein[i])) {
      final von = i;
      while (i < klein.length && _vokal(klein[i])) {
        i++;
      }
      kerne.add((von, i));
    } else {
      i++;
    }
  }

  for (var k = 0; k + 1 < kerne.length; k++) {
    final vonK = kerne[k].$2, bisK = kerne[k + 1].$1;
    if (bisK <= vonK) continue;
    // Konsonanten in Einheiten zerlegen (sch, ch, ck … zählen als eine)
    final einheiten = <int>[];
    var j = vonK;
    while (j < bisK) {
      einheiten.add(j);
      final passt = _zusammen.firstWhere((z) => klein.startsWith(z, j) && j + z.length <= bisK, orElse: () => '');
      j += passt.isEmpty ? 1 : passt.length;
    }
    stellen.add(einheiten.last);
  }

  return (stellen.where((s) => s >= 2 && klein.length - s >= 3).toList()..sort());
}
