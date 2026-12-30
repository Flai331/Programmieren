import 'package:flutter/material.dart';

import 'main.dart';

// Inhalte des 4-Wochen-Plans (ab Januar 2027). Vier Einheiten pro Woche:
//   A Lauf + Dehnen, B Oberkörper + Kraftausdauer,
//   C kurzer Lauf + Beine/Rumpf, D Lauf + Beweglichkeit.
// Wann sie stattfinden, entscheidet Klaas selbst (Schichtdienst).

const _runHint = 'Tempo 6:40 bis 7:10 /km: Du kannst dich noch unterhalten. '
    'Meldet sich das Knie, geh den Rest.';

Exercise _run(String km, String time, [int restAfter = 0]) => Exercise(
    'Locker laufen', '$km km bei 6:40 bis 7:10 /km (ca. $time Min.)', null, restAfter);

// ---------------------------------------------------------------------------
// Dehnen: dieselben fünf Übungen in Einheit A (3 Durchgänge) und täglich (2).
// ---------------------------------------------------------------------------

const _stretchList = [
  ('Hüftbeuger dehnen',
      'Halbkniend, Po anspannen, Becken nach vorn schieben. Kein Hohlkreuz.'),
  ('Hintere Oberschenkel dehnen',
      'Ferse erhöht ablegen, Rücken gerade, aus der Hüfte vorbeugen. Fuß locker lassen.'),
  ('Adduktoren dehnen',
      'Weite Grätsche, Gewicht langsam auf eine Seite verlagern. Nur so tief, wie es schmerzfrei geht.'),
  ('Latissimus dehnen',
      'An Pfosten oder Stange festhalten, Hüfte nach hinten schieben, Seite lang ziehen.'),
  ('Brust dehnen', 'Unterarm an den Türrahmen, Körper langsam nach vorn schieben.'),
];

List<Exercise> stretches(int perSide, {int rest = 10, int restAfter = 45}) => [
      for (var i = 0; i < _stretchList.length; i++)
        Exercise(
            _stretchList[i].$1,
            '$perSide × 30 Sek. je Seite. ${_stretchList[i].$2}',
            TimerConfig(work: 30, rest: rest, rounds: perSide * 2, workLabel: sideLabel),
            i < _stretchList.length - 1 ? restAfter : 0),
    ];

/// Tägliches Dehnen, zusätzlich zu den Einheiten.
final dailyStretches = stretches(2, rest: 5, restAfter: 10);

// ---------------------------------------------------------------------------
// A: Lauf + Dehnen
// ---------------------------------------------------------------------------

Session _a(String km, String time, int minutes) => Session(
    'A: Lauf + Dehnen', Icons.directions_run, minutes, [_run(km, time, 60), ...stretches(3)],
    hint: _runHint);

final unitA = [
  _a('5', '33–36', 65),
  _a('5', '33–36', 65),
  _a('5,5', '37–39', 70),
  _a('4', '27–29', 60),
];

// ---------------------------------------------------------------------------
// B: Oberkörper + Kraftausdauer
// ---------------------------------------------------------------------------

Session _b(int sets, int minutes, String hint) => Session(
    'B: Oberkörper + Kraftausdauer',
    Icons.fitness_center,
    minutes,
    [
      const Exercise('Aufwärmen', '8 Min.: Schulterkreisen, aktives Hängen, 2 leichte Sätze Klimmzüge',
          TimerConfig(work: 480, workLabel: 'Aufwärmen'), 60),
      Exercise('EMOM Klimmzüge',
          '$sets × 7, jede Minute ein Satz. Ab der ersten unsauberen 7 mit 5 weiter.',
          TimerConfig(work: 60, rounds: sets, workLabel: 'Minute'), 240),
      Exercise('EMOM Ring-Dips', '$sets × 8, jede Minute ein Satz.',
          TimerConfig(work: 60, rounds: sets, workLabel: 'Minute'), 180),
      const Exercise('Kraftausdauer-Zirkel',
          '3 Runden: 8 Toes to Bar, 12 Liegestütze, 30 Sek. Hollow Hold. 1 Min. Pause pro Runde.',
          TimerConfig(rest: 60, rounds: 3, workLabel: 'Runde'), 60, 'Toes to Bar'),
      const Exercise('Dehnen Oberkörper', '10 Min.: Latissimus, Brust und Schultern',
          TimerConfig(work: 600, workLabel: 'Dehnen'), 0, 'Latissimus dehnen'),
    ],
    hint: '${hint}Kampfsport oder Bouldern ersetzt diese Einheit: einfach abschließen und '
        'in die Notiz schreiben, was du gemacht hast.');

final unitB = _b(10, 60, '');
final unitBLight = _b(5, 45, 'Leichte Woche: nur 5 Sätze pro EMOM. ');

// ---------------------------------------------------------------------------
// C: Kurzer Lauf + Beine und Rumpf
// ---------------------------------------------------------------------------

Session _c(String km, String time, int kg, int minutes) => Session(
    'C: Kurzer Lauf + Beine und Rumpf',
    Icons.fitness_center,
    minutes,
    [
      _run(km, time, 180),
      Exercise('Kniebeuge (Langhantel)', '4 × 5 mit $kg kg, nur so tief wie schmerzfrei',
          const TimerConfig(rest: 150, rounds: 4), 180),
      Exercise('Rumänisches Kreuzheben', '3 × 8 mit $kg kg',
          const TimerConfig(rest: 120, rounds: 3), 120),
      const Exercise('Wadenheben beidbeinig',
          '3 × 12, langsam, auf ebenem Boden. Nur so hoch, wie es sich gut anfühlt.',
          TimerConfig(rest: 60, rounds: 3), 60),
      const Exercise('Glute Bridge', '3 × 12', TimerConfig(rest: 45, rounds: 3), 60),
      const Exercise('Dead Bug', '3 × 8 je Seite', TimerConfig(rest: 45, rounds: 3), 60),
      const Exercise('Seitstütz', '3 × 30 Sek. je Seite',
          TimerConfig(work: 30, rest: 15, rounds: 6, workLabel: sideLabel)),
    ],
    hint: 'Steigere das Gewicht nur, wenn die Woche davor beschwerdefrei war. '
        'Danach am besten B oder eine Pause.');

final unitC = [
  _c('3', '20–22', 40, 70),
  _c('4', '27–29', 45, 75),
  _c('4', '27–29', 50, 75),
  _c('3', '20–22', 40, 70),
];

// ---------------------------------------------------------------------------
// D: Lauf + Beweglichkeit
// ---------------------------------------------------------------------------

const _mobility = [
  Exercise('Beinschwingen', 'Je Seite 2 × 1 Min.: vor und zurück, dann seitlich. Locker aus der Hüfte.',
      TimerConfig(work: 60, rest: 10, rounds: 4, workLabel: sideLabel), 20),
  Exercise('Hüftkreisen', 'Je Seite 2 × 1 Min.: Knie anheben und große, langsame Kreise.',
      TimerConfig(work: 60, rest: 10, rounds: 4, workLabel: sideLabel), 20),
  Exercise('Brustwirbelsäule drehen',
      'Je Seite 2 × 1 Min. im Vierfüßlerstand: Arm nach oben öffnen, Blick folgt der Hand.',
      TimerConfig(work: 60, rest: 10, rounds: 4, workLabel: sideLabel), 20),
  Exercise('Arme an der Wand hochschieben',
      '4 × 1 Min.: Rücken an die Wand, Arme langsam hoch und runter, kein Hohlkreuz.',
      TimerConfig(work: 60, rest: 10, rounds: 4, workLabel: 'Durchgang')),
];

Session _d(String km, String time, int minutes, {bool tests = false}) => Session(
    'D: Lauf + Beweglichkeit',
    Icons.directions_run,
    minutes,
    [
      _run(km, time, 60),
      ..._mobility,
      if (tests) ...const [
        Exercise('Test: Vorbeuge',
            'Beine gestreckt, langsam vorbeugen. Start am 31.12.: Schienbein. Ergebnis ins Protokoll schreiben.'),
        Exercise('Test: Arme über Kopf',
            'Rücken an die Wand, Arme gestreckt hoch. Start am 31.12.: 5 bis 8 cm fehlten. Ergebnis ins Protokoll schreiben.'),
      ],
    ],
    hint: _runHint);

final unitD = [
  _d('5', '33–36', 60),
  _d('5', '33–36', 60),
  _d('5,5', '37–39', 65),
  _d('4', '27–29', 60, tests: true),
];

const restDay = Session('Pause', Icons.self_improvement, 10, [
  Exercise('Tägliches Dehnen', '10 Min., siehe Startseite'),
], hint: 'Möglichst ein Tag Pause zwischen zwei Läufen.', isRest: true);

/// Nur 3 Einheiten in der Woche: B zusammen mit dem Kraftteil von C,
/// ohne den kurzen Lauf.
Session combineBC(Session b, Session c) {
  final last = b.exercises.isNotEmpty && b.exercises.last.name.startsWith('Dehnen')
      ? b.exercises.last
      : null;
  return Session(
    'B + C: Oberkörper + Beine',
    Icons.fitness_center,
    b.minutes + 45,
    [
      for (final e in b.exercises)
        if (!identical(e, last)) e,
      for (final e in c.exercises)
        if (e.name != 'Locker laufen') e,
      if (last != null) last,
    ],
    hint: 'Woche mit 3 Einheiten: B und der Kraftteil von C zusammen, ohne den kurzen Lauf. '
        'Kniebeuge nur so tief wie schmerzfrei.',
  );
}
