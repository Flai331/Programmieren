import 'dart:convert';

import 'package:chess/chess.dart' as ch;
import 'package:http/http.dart' as http;

import 'protokoll.dart';

/// Schachaufgabe für die Rätselseite: täglich das kostenlose „Puzzle des Tages“
/// von lichess.org (frei verwendbar, kein Schlüssel nötig). Ist lichess nicht
/// erreichbar, kommt eine Aufgabe aus der eingebauten Sammlung.
class Schachaufgabe {
  Schachaufgabe({required this.fen, required this.aufgabe, required this.loesung, required this.quelle});

  /// Stellung in FEN-Schreibweise
  final String fen;

  /// z. B. "Weiß zieht und setzt in zwei Zügen matt."
  final String aufgabe;

  /// z. B. "1. Dg8+ Txg8 2. Sf7#"
  final String loesung;
  final String quelle;

  bool get weissAmZug => fen.split(' ').length < 2 || fen.split(' ')[1] == 'w';

  /// Brett als 8 Reihen (von Reihe 8 bis 1) mit je 8 Zeichen: Figurbuchstabe
  /// (KDTLSB = weiß wie FEN "KQRBNP", klein = schwarz) oder ' '.
  List<String> get reihen {
    final teile = fen.split(' ').first.split('/');
    return [
      for (final r in teile)
        r.replaceAllMapped(RegExp(r'\d'), (m) => ' ' * int.parse(m[0]!)).padRight(8).substring(0, 8),
    ];
  }

  Map<String, dynamic> toJson() => {'fen': fen, 'aufgabe': aufgabe, 'loesung': loesung, 'quelle': quelle};

  static Schachaufgabe? fromJson(Object? j) {
    if (j is! Map || j['fen'] is! String) return null;
    return Schachaufgabe(
      fen: j['fen'] as String,
      aufgabe: (j['aufgabe'] ?? '').toString(),
      loesung: (j['loesung'] ?? '').toString(),
      quelle: (j['quelle'] ?? '').toString(),
    );
  }
}

/// Unicode-Schachfiguren (gefüllte Formen für beide Farben, Farbe macht der Satz).
const figurZeichen = {
  'k': '♚', 'q': '♛', 'r': '♜', 'b': '♝', 'n': '♞', 'p': '♟',
  'K': '♔', 'Q': '♕', 'R': '♖', 'B': '♗', 'N': '♘', 'P': '♙',
};

/// Englische Figurenbuchstaben (SAN) in deutsche Notation: K D T L S.
String deutscheNotation(String san) => san.replaceAllMapped(
    RegExp(r'[KQRBN]'), (m) => const {'K': 'K', 'Q': 'D', 'R': 'T', 'B': 'L', 'N': 'S'}[m[0]]!);

/// Wandelt Züge im UCI-Format (e2e4, e7e8q) ab einer Stellung in Notation
/// mit Zugnummern um. null, wenn ein Zug nicht erlaubt ist.
String? uciAlsNotation(String fen, List<String> zuege) {
  final c = ch.Chess.fromFEN(fen);
  final b = StringBuffer();
  var nr = int.tryParse(fen.split(' ').last) ?? 1;
  for (var i = 0; i < zuege.length; i++) {
    final u = zuege[i];
    if (u.length < 4) return null;
    final weiss = c.turn == ch.Color.WHITE;
    final passend = c.moves({'verbose': true}).cast<Map>().where((m) =>
        m['from'] == u.substring(0, 2) &&
        m['to'] == u.substring(2, 4) &&
        (u.length < 5 || m['promotion'] == u.substring(4, 5)));
    if (passend.isEmpty) return null;
    final san = passend.first['san'] as String;
    if (weiss) {
      b.write('$nr. ');
    } else if (i == 0) {
      b.write('$nr. … ');
    }
    b.write('${deutscheNotation(san)} ');
    c.move(san);
    if (!weiss) nr++;
  }
  return b.toString().trim();
}

/// Liest das lichess-„Puzzle des Tages“ (GET https://lichess.org/api/puzzle/daily).
Schachaufgabe? ausLichess(Map<String, dynamic> j) {
  final game = j['game'] as Map?;
  final puzzle = j['puzzle'] as Map?;
  if (game == null || puzzle == null) return null;
  final pgn = (game['pgn'] as String? ?? '').split(' ').where((z) => z.isNotEmpty && !z.contains('.')).toList();
  final loesung = ((puzzle['solution'] as List?) ?? []).map((z) => z.toString()).toList();
  if (pgn.isEmpty || loesung.isEmpty) return null;
  final start = (puzzle['initialPly'] as num?)?.toInt();

  // Stellung nachspielen. Je nach Version endet die PGN genau bei initialPly
  // oder einen Halbzug später – es gilt die Länge, bei der die Lösung passt.
  for (final laenge in {if (start != null) start + 1, pgn.length, if (start != null) start}) {
    if (laenge <= 0 || laenge > pgn.length) continue;
    final c = ch.Chess();
    var ok = true;
    for (final z in pgn.take(laenge)) {
      if (!c.move(z)) {
        ok = false;
        break;
      }
    }
    if (!ok) continue;
    final fen = c.fen;
    final notation = uciAlsNotation(fen, loesung);
    if (notation == null) continue;
    final weiss = c.turn == ch.Color.WHITE;
    final themen = ((puzzle['themes'] as List?) ?? []).map((t) => t.toString()).toList();
    final matt = themen.firstWhere((t) => t.startsWith('mateIn'), orElse: () => '');
    final n = int.tryParse(matt.replaceFirst('mateIn', ''));
    final wer = weiss ? 'Weiß' : 'Schwarz';
    final aufgabe = n != null
        ? '$wer zieht und setzt in ${_zahl(n)} matt.'
        : '$wer am Zug findet den entscheidenden Vorteil.';
    final wertung = puzzle['rating'] == null ? '' : ', Wertungszahl ${puzzle['rating']}';
    return Schachaufgabe(fen: fen, aufgabe: aufgabe, loesung: notation, quelle: 'Puzzle des Tages, lichess.org$wertung');
  }
  return null;
}

String _zahl(int n) => switch (n) { 1 => 'einem Zug', 2 => 'zwei Zügen', 3 => 'drei Zügen', 4 => 'vier Zügen', _ => '$n Zügen' };

/// Eingebaute Aufgaben (klassische Mattbilder), geprüft in test/raetsel_test.dart.
final schachSammlung = <Schachaufgabe>[
  Schachaufgabe(
      fen: '5r1k/6pp/7N/8/2Q5/8/6PP/6K1 w - - 0 1',
      aufgabe: 'Weiß zieht und setzt in zwei Zügen matt.',
      loesung: '1. Dg8+ Txg8 2. Sf7# (ersticktes Matt)',
      quelle: 'Klassisches Mattbild'),
  Schachaufgabe(
      fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1',
      aufgabe: 'Weiß zieht und setzt in einem Zug matt.',
      loesung: '1. Td8# (Grundreihenmatt)',
      quelle: 'Klassisches Mattbild'),
  Schachaufgabe(
      fen: '7k/7p/5N2/8/8/6R1/7P/7K w - - 0 1',
      aufgabe: 'Weiß zieht und setzt in einem Zug matt.',
      loesung: '1. Tg8# (Arabisches Matt)',
      quelle: 'Klassisches Mattbild'),
  Schachaufgabe(
      fen: '3rkr2/8/8/8/8/1Q6/8/6K1 w - - 0 1',
      aufgabe: 'Weiß zieht und setzt in einem Zug matt.',
      loesung: '1. De6# (Epaulettenmatt)',
      quelle: 'Klassisches Mattbild'),
  Schachaufgabe(
      fen: '5rk1/6p1/6PQ/8/8/8/8/6K1 w - - 0 1',
      aufgabe: 'Weiß zieht und setzt in einem Zug matt.',
      loesung: '1. Dh7# (Damiano-Matt)',
      quelle: 'Klassisches Mattbild'),
  Schachaufgabe(
      fen: '6k1/8/8/8/8/8/R7/1R4K1 w - - 0 1',
      aufgabe: 'Weiß zieht und setzt in zwei Zügen matt.',
      loesung: '1. Ta7 Kf8 2. Tb8# (Treppenmatt)',
      quelle: 'Klassisches Mattbild'),
];

Schachaufgabe sammlungFuer(DateTime tag) {
  final n = DateTime.utc(tag.year, tag.month, tag.day).difference(DateTime.utc(2026)).inDays;
  return schachSammlung[n % schachSammlung.length];
}

Future<Schachaufgabe> holeSchach(DateTime tag, {http.Client? client}) async {
  final c = client ?? http.Client();
  try {
    final r = await c.get(Uri.parse('https://lichess.org/api/puzzle/daily'),
        headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 20));
    if (r.statusCode == 200) {
      final a = ausLichess(Map<String, dynamic>.from(jsonDecode(utf8.decode(r.bodyBytes)) as Map));
      if (a != null) return a;
      Protokoll.fehler('Schach', 'lichess-Puzzle nicht lesbar – nehme Aufgabe aus der Sammlung');
    } else {
      Protokoll.fehler('Schach', 'lichess antwortet ${r.statusCode} – nehme Aufgabe aus der Sammlung');
    }
  } catch (e) {
    Protokoll.fehler('Schach', 'lichess nicht erreichbar ($e) – nehme Aufgabe aus der Sammlung');
  } finally {
    if (client == null) c.close();
  }
  return sammlungFuer(tag);
}
