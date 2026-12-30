import 'package:flutter/material.dart';

// Strichfigur in einem 100×100-Raster (Seitenansicht, Blick nach rechts).
// Jede Übung hat eine Start- und Endpose, dazwischen wird hin und her animiert.

Offset o(double x, double y) => Offset(x, y);

Map<String, Offset> pose({
  required Offset head,
  required Offset neck,
  required Offset hip,
  required Offset elbow,
  required Offset hand,
  required Offset knee,
  required Offset ankle,
  required Offset toe,
  Offset? elbowB,
  Offset? handB,
  Offset? kneeB,
  Offset? ankleB,
  Offset? toeB,
  Offset? bar,
}) {
  const d = Offset(-1.5, 0); // hintere Körperseite leicht versetzt
  return {
    'head': head,
    'neck': neck,
    'hip': hip,
    'elbowA': elbow,
    'handA': hand,
    'kneeA': knee,
    'ankleA': ankle,
    'toeA': toe,
    'elbowB': elbowB ?? elbow + d,
    'handB': handB ?? hand + d,
    'kneeB': kneeB ?? knee + d,
    'ankleB': ankleB ?? ankle + d,
    'toeB': toeB ?? toe + d,
    if (bar != null) 'bar': bar,
  };
}

class Prop {
  final Rect? rect;
  final Offset? p1, p2;
  Prop.rect(this.rect)
      : p1 = null,
        p2 = null;
  Prop.line(this.p1, this.p2) : rect = null;
}

class ExerciseAnim {
  final Map<String, Offset> start, end;
  final List<Prop> props;
  final bool plate, dumbbells, band, frontView;
  final String cue;
  ExerciseAnim(
    this.start,
    this.end, {
    required this.cue,
    this.props = const [],
    this.plate = false,
    this.dumbbells = false,
    this.band = false,
    this.frontView = false,
  });
}

final _pullBar = Prop.line(o(28, 10), o(72, 10));

final Map<String, ExerciseAnim> _baseAnims = {
  'Kniebeuge (Langhantel)': ExerciseAnim(
    pose(head: o(50, 18), neck: o(50, 27), hip: o(50, 55), elbow: o(43, 33), hand: o(47, 26),
        knee: o(51, 74), ankle: o(50, 93), toe: o(57, 93), bar: o(48, 26)),
    pose(head: o(56, 37), neck: o(52, 45), hip: o(38, 72), elbow: o(45, 51), hand: o(49, 44),
        knee: o(56, 74), ankle: o(50, 93), toe: o(57, 93), bar: o(50, 44)),
    plate: true,
    cue: 'Brust aufrecht, Knie Richtung Zehen, kontrolliert tief.',
  ),
  'Rumänisches Kreuzheben': ExerciseAnim(
    pose(head: o(50, 18), neck: o(50, 27), hip: o(50, 55), elbow: o(51, 41), hand: o(52, 54),
        knee: o(52, 74), ankle: o(50, 93), toe: o(57, 93), bar: o(52, 55)),
    pose(head: o(73, 62), neck: o(66, 59), hip: o(40, 52), elbow: o(65, 69), hand: o(64, 79),
        knee: o(48, 73), ankle: o(50, 93), toe: o(57, 93), bar: o(64, 80)),
    plate: true,
    cue: 'Hüfte nach hinten schieben, Rücken gerade, Stange nah an den Beinen.',
  ),
  'Bulgarian Split Squat': ExerciseAnim(
    pose(head: o(48, 14), neck: o(48, 23), hip: o(48, 50), elbow: o(48, 36), hand: o(48, 48),
        knee: o(56, 70), ankle: o(60, 93), toe: o(66, 93),
        kneeB: o(40, 67), ankleB: o(27, 75), toeB: o(23, 76)),
    pose(head: o(46, 28), neck: o(46, 37), hip: o(44, 64), elbow: o(46, 50), hand: o(46, 62),
        knee: o(60, 74), ankle: o(60, 93), toe: o(66, 93),
        kneeB: o(40, 86), ankleB: o(27, 75), toeB: o(23, 76)),
    props: [Prop.rect(const Rect.fromLTWH(12, 76, 20, 19))],
    dumbbells: true,
    cue: 'Gewicht auf dem vorderen Bein, hinteres Knie Richtung Boden.',
  ),
  'Wadenheben einbeinig halten': ExerciseAnim(
    pose(head: o(50, 18), neck: o(50, 27), hip: o(50, 55), elbow: o(60, 37), hand: o(70, 34),
        knee: o(50, 74), ankle: o(50, 93), toe: o(57, 93),
        elbowB: o(50, 41), handB: o(52, 53), kneeB: o(49, 74), ankleB: o(40, 83), toeB: o(37, 86)),
    pose(head: o(50, 11), neck: o(50, 20), hip: o(50, 48), elbow: o(60, 31), hand: o(70, 32),
        knee: o(50, 67), ankle: o(51, 86), toe: o(57, 93),
        elbowB: o(50, 34), handB: o(52, 46), kneeB: o(49, 67), ankleB: o(40, 76), toeB: o(37, 79)),
    props: [Prop.line(o(72, 5), o(72, 95))],
    cue: 'Langsam hoch, oben halten, Ferse kontrolliert runter.',
  ),
  'Copenhagen Plank': ExerciseAnim(
    pose(head: o(14, 74), neck: o(22, 78), hip: o(48, 88), elbow: o(22, 93), hand: o(34, 93),
        knee: o(64, 82), ankle: o(80, 72), toe: o(86, 70),
        elbowB: o(36, 80), handB: o(46, 84), kneeB: o(62, 88), ankleB: o(72, 92), toeB: o(76, 93)),
    pose(head: o(14, 72), neck: o(22, 77), hip: o(50, 75), elbow: o(22, 93), hand: o(34, 93),
        knee: o(66, 74), ankle: o(80, 72), toe: o(86, 70),
        elbowB: o(36, 72), handB: o(48, 72), kneeB: o(65, 80), ankleB: o(74, 88), toeB: o(78, 92)),
    props: [Prop.rect(const Rect.fromLTWH(72, 75, 22, 20))],
    cue: 'Hüfte hoch, gerade Linie von Schulter bis Fuß.',
  ),
  'Hip Thrust': ExerciseAnim(
    pose(head: o(18, 64), neck: o(24, 68), hip: o(44, 84), elbow: o(33, 79), hand: o(43, 81),
        knee: o(62, 72), ankle: o(68, 93), toe: o(75, 93), bar: o(44, 80)),
    pose(head: o(18, 64), neck: o(24, 68), hip: o(50, 66), elbow: o(37, 72), hand: o(49, 63),
        knee: o(66, 70), ankle: o(68, 93), toe: o(75, 93), bar: o(50, 62)),
    props: [Prop.rect(const Rect.fromLTWH(4, 70, 20, 25))],
    plate: true,
    cue: 'Kinn zur Brust, oben 1 Sek. das Gesäß fest anspannen.',
  ),
  'Einbeiniges Kreuzheben (KH)': ExerciseAnim(
    pose(head: o(50, 18), neck: o(50, 27), hip: o(50, 55), elbow: o(51, 41), hand: o(52, 54),
        knee: o(51, 74), ankle: o(50, 93), toe: o(57, 93),
        kneeB: o(48, 74), ankleB: o(46, 90), toeB: o(51, 92)),
    pose(head: o(81, 58), neck: o(74, 58), hip: o(48, 55), elbow: o(73, 67), hand: o(72, 76),
        knee: o(51, 74), ankle: o(50, 93), toe: o(57, 93),
        elbowB: o(72, 67), handB: o(71, 76), kneeB: o(30, 54), ankleB: o(12, 53), toeB: o(11, 59)),
    dumbbells: true,
    cue: 'Hüfte bleibt gerade, Oberkörper und hinteres Bein bilden eine Linie.',
  ),
  'Monster Walks mit Band': ExerciseAnim(
    pose(head: o(50, 24), neck: o(50, 33), hip: o(50, 58), elbow: o(38, 46), hand: o(44, 57),
        knee: o(40, 74), ankle: o(38, 93), toe: o(33, 93),
        elbowB: o(62, 46), handB: o(56, 57), kneeB: o(60, 74), ankleB: o(62, 93), toeB: o(67, 93)),
    pose(head: o(56, 24), neck: o(56, 33), hip: o(56, 58), elbow: o(44, 46), hand: o(50, 57),
        knee: o(43, 74), ankle: o(38, 93), toe: o(33, 93),
        elbowB: o(68, 46), handB: o(62, 57), kneeB: o(70, 73), ankleB: o(76, 93), toeB: o(81, 93)),
    band: true,
    frontView: true,
    cue: 'Leicht in die Knie, Knie aktiv nach außen drücken, kleine Schritte.',
  ),
  'Tibialis Raises': ExerciseAnim(
    pose(head: o(32, 16), neck: o(33, 25), hip: o(36, 52), elbow: o(34, 38), hand: o(37, 50),
        knee: o(45, 72), ankle: o(54, 92), toe: o(61, 93)),
    pose(head: o(32, 16), neck: o(33, 25), hip: o(36, 52), elbow: o(34, 38), hand: o(37, 50),
        knee: o(45, 72), ankle: o(54, 92), toe: o(59, 85)),
    props: [Prop.line(o(28, 5), o(28, 95))],
    cue: 'Rücken an die Wand, Fersen bleiben unten, Zehen hochziehen.',
  ),
  'Dips (gewichtet)': ExerciseAnim(
    pose(head: o(50, 19), neck: o(50, 28), hip: o(48, 56), elbow: o(51, 37), hand: o(51, 46),
        knee: o(52, 72), ankle: o(40, 80), toe: o(38, 84)),
    pose(head: o(55, 33), neck: o(53, 41), hip: o(47, 68), elbow: o(41, 45), hand: o(51, 46),
        knee: o(51, 84), ankle: o(39, 90), toe: o(37, 93)),
    props: [
      Prop.line(o(30, 46), o(70, 46)),
      Prop.line(o(34, 46), o(34, 95)),
      Prop.line(o(66, 46), o(66, 95)),
    ],
    cue: 'Gewicht am Gürtel, leicht nach vorne lehnen, runter bis die Oberarme waagerecht sind.',
  ),
  'Klimmzüge (gewichtet)': ExerciseAnim(
    pose(head: o(51, 23), neck: o(50, 32), hip: o(49, 60), elbow: o(52, 21), hand: o(54, 10),
        knee: o(52, 77), ankle: o(46, 90), toe: o(44, 93)),
    pose(head: o(53, 5), neck: o(50, 14), hip: o(49, 42), elbow: o(44, 16), hand: o(54, 10),
        knee: o(52, 59), ankle: o(46, 72), toe: o(44, 75)),
    props: [_pullBar],
    cue: 'Gewicht am Gürtel, ohne Schwung, Kinn über die Stange, kontrolliert runter.',
  ),
  'Toes to Bar': ExerciseAnim(
    pose(head: o(51, 23), neck: o(50, 32), hip: o(49, 60), elbow: o(52, 21), hand: o(54, 10),
        knee: o(49, 76), ankle: o(49, 91), toe: o(53, 93)),
    pose(head: o(47, 24), neck: o(50, 30), hip: o(40, 55), elbow: o(52, 20), hand: o(54, 10),
        knee: o(50, 36), ankle: o(56, 14), toe: o(59, 11)),
    props: [_pullBar],
    cue: 'Aus dem Bauch heraus, Füße zur Stange, langsam absenken.',
  ),
  'Liegestütze': ExerciseAnim(
    pose(head: o(23, 70), neck: o(30, 74), hip: o(58, 80), elbow: o(30, 83), hand: o(30, 93),
        knee: o(72, 86), ankle: o(86, 91), toe: o(88, 93)),
    pose(head: o(23, 84), neck: o(30, 87), hip: o(58, 89), elbow: o(39, 83), hand: o(30, 93),
        knee: o(72, 91), ankle: o(86, 92), toe: o(88, 93)),
    cue: 'Körper gerade wie ein Brett, Brust fast bis zum Boden.',
  ),
};

ExerciseAnim _recue(ExerciseAnim a, String cue) => ExerciseAnim(a.start, a.end,
    cue: cue, props: a.props, plate: a.plate, dumbbells: a.dumbbells, band: a.band,
    frontView: a.frontView);

final Map<String, ExerciseAnim> exerciseAnims = {
  ..._baseAnims,
  'EMOM Klimmzüge': _recue(_baseAnims['Klimmzüge (gewichtet)']!,
      'Ohne Schwung, Kinn über die Stange, kontrolliert runter.'),
  'EMOM Ring-Dips': _recue(_baseAnims['Dips (gewichtet)']!,
      'Ringe nah am Körper, oben ruhig halten, kontrolliert runter.'),
  'Wadenheben beidbeinig': ExerciseAnim(
    pose(head: o(50, 18), neck: o(50, 27), hip: o(50, 55), elbow: o(60, 37), hand: o(70, 34),
        knee: o(50, 74), ankle: o(50, 93), toe: o(57, 93)),
    pose(head: o(50, 13), neck: o(50, 22), hip: o(50, 50), elbow: o(60, 33), hand: o(70, 33),
        knee: o(50, 69), ankle: o(51, 88), toe: o(57, 93), toeB: o(56, 93)),
    props: [Prop.line(o(72, 5), o(72, 95))],
    cue: 'Beide Füße, langsam hoch und noch langsamer runter.',
  ),
  'Glute Bridge': ExerciseAnim(
    pose(head: o(15, 88), neck: o(24, 90), hip: o(50, 90), elbow: o(36, 92), hand: o(48, 93),
        knee: o(63, 74), ankle: o(69, 93), toe: o(76, 93)),
    pose(head: o(15, 88), neck: o(24, 90), hip: o(48, 75), elbow: o(36, 92), hand: o(48, 93),
        knee: o(66, 71), ankle: o(69, 93), toe: o(76, 93)),
    cue: 'Fersen in den Boden, Po anspannen, oben kurz halten. Kein Hohlkreuz.',
  ),
  'Dead Bug': ExerciseAnim(
    pose(head: o(21, 88), neck: o(30, 90), hip: o(57, 90), elbow: o(30, 76), hand: o(30, 63),
        knee: o(57, 71), ankle: o(75, 71), toe: o(77, 65)),
    pose(head: o(21, 88), neck: o(30, 90), hip: o(57, 90), elbow: o(18, 82), hand: o(6, 80),
        knee: o(57, 71), ankle: o(75, 71), toe: o(77, 65),
        elbowB: o(28.5, 76), handB: o(28.5, 63),
        kneeB: o(75, 86), ankleB: o(93, 85), toeB: o(95, 79)),
    cue: 'Unterer Rücken bleibt am Boden. Arm und Gegenbein langsam ablegen.',
  ),
  'Seitstütz': ExerciseAnim(
    pose(head: o(14, 74), neck: o(22, 78), hip: o(48, 90), elbow: o(22, 93), hand: o(34, 93),
        knee: o(67, 91), ankle: o(85, 92), toe: o(90, 90),
        elbowB: o(34, 80), handB: o(45, 87)),
    pose(head: o(14, 69), neck: o(22, 73), hip: o(49, 80), elbow: o(22, 92), hand: o(34, 93),
        knee: o(67, 86), ankle: o(85, 92), toe: o(90, 90),
        elbowB: o(34, 72), handB: o(46, 77)),
    cue: 'Hüfte hoch, gerade Linie von Schulter bis Fuß, ruhig atmen.',
  ),
  'Hüftbeuger dehnen': ExerciseAnim(
    pose(head: o(42, 34), neck: o(42, 43), hip: o(42, 71), elbow: o(50, 54), hand: o(58, 65),
        knee: o(62, 73), ankle: o(64, 93), toe: o(71, 93),
        elbowB: o(37, 56), handB: o(41, 67), kneeB: o(34, 92), ankleB: o(17, 92), toeB: o(12, 93)),
    pose(head: o(52, 35), neck: o(52, 44), hip: o(52, 72), elbow: o(60, 55), hand: o(66, 66),
        knee: o(70, 74), ankle: o(64, 93), toe: o(71, 93),
        elbowB: o(47, 57), handB: o(51, 68), kneeB: o(34, 92), ankleB: o(17, 92), toeB: o(12, 93)),
    cue: 'Po anspannen und das Becken langsam nach vorn schieben.',
  ),
  'Hintere Oberschenkel dehnen': ExerciseAnim(
    pose(head: o(40, 18), neck: o(40, 27), hip: o(40, 55), elbow: o(46, 40), hand: o(52, 52),
        knee: o(58, 61), ankle: o(76, 67), toe: o(80, 61),
        kneeB: o(40, 74), ankleB: o(40, 93), toeB: o(47, 93)),
    pose(head: o(66, 31), neck: o(59, 36), hip: o(38, 55), elbow: o(63, 49), hand: o(69, 60),
        knee: o(57, 61), ankle: o(76, 67), toe: o(80, 61),
        kneeB: o(39, 74), ankleB: o(40, 93), toeB: o(47, 93)),
    props: [Prop.rect(const Rect.fromLTWH(70, 71, 22, 24))],
    cue: 'Rücken lang lassen, aus der Hüfte beugen, Fuß bleibt locker.',
  ),
  'Adduktoren dehnen': ExerciseAnim(
    pose(head: o(50, 25), neck: o(50, 34), hip: o(50, 62), elbow: o(39, 45), hand: o(45, 57),
        knee: o(38, 77), ankle: o(24, 93), toe: o(18, 93),
        elbowB: o(61, 45), handB: o(55, 57), kneeB: o(62, 77), ankleB: o(76, 93), toeB: o(82, 93)),
    pose(head: o(37, 31), neck: o(38, 40), hip: o(40, 68), elbow: o(27, 50), hand: o(31, 63),
        knee: o(24, 74), ankle: o(24, 93), toe: o(18, 93),
        elbowB: o(49, 51), handB: o(45, 63), kneeB: o(58, 80), ankleB: o(76, 93), toeB: o(82, 93)),
    frontView: true,
    cue: 'Ein Bein bleibt gestreckt, Fuß flach am Boden, Rücken aufrecht.',
  ),
  'Latissimus dehnen': ExerciseAnim(
    pose(head: o(50, 18), neck: o(50, 27), hip: o(50, 55), elbow: o(63, 32), hand: o(76, 34),
        knee: o(51, 74), ankle: o(50, 93), toe: o(57, 93)),
    pose(head: o(54, 38), neck: o(53, 47), hip: o(29, 58), elbow: o(65, 41), hand: o(76, 34),
        knee: o(41, 75), ankle: o(50, 93), toe: o(57, 93)),
    props: [Prop.line(o(77, 5), o(77, 95))],
    cue: 'Hüfte nach hinten sinken lassen, Arm lang ziehen.',
  ),
  'Brust dehnen': ExerciseAnim(
    pose(head: o(49, 18), neck: o(48, 27), hip: o(48, 55), elbow: o(38, 32), hand: o(37, 19),
        knee: o(56, 73), ankle: o(60, 93), toe: o(67, 93),
        elbowB: o(50, 41), handB: o(52, 53), kneeB: o(45, 74), ankleB: o(40, 93), toeB: o(47, 93)),
    pose(head: o(59, 18), neck: o(57, 27), hip: o(56, 55), elbow: o(41, 32), hand: o(38, 19),
        knee: o(64, 73), ankle: o(60, 93), toe: o(67, 93),
        elbowB: o(59, 41), handB: o(61, 53), kneeB: o(50, 74), ankleB: o(40, 92), toeB: o(47, 93)),
    props: [Prop.line(o(34, 5), o(34, 95))],
    cue: 'Unterarm bleibt am Rahmen, Schulter tief, Körper nach vorn.',
  ),
  'Beinschwingen': ExerciseAnim(
    pose(head: o(50, 18), neck: o(50, 27), hip: o(50, 55), elbow: o(43, 39), hand: o(40, 51),
        knee: o(37, 69), ankle: o(21, 79), toe: o(17, 85),
        elbowB: o(58, 38), handB: o(65, 48), kneeB: o(50, 74), ankleB: o(50, 93), toeB: o(57, 93)),
    pose(head: o(50, 18), neck: o(50, 27), hip: o(50, 55), elbow: o(58, 38), hand: o(65, 48),
        knee: o(66, 66), ankle: o(82, 75), toe: o(87, 70),
        elbowB: o(43, 39), handB: o(40, 51), kneeB: o(50, 74), ankleB: o(50, 93), toeB: o(57, 93)),
    cue: 'Locker aus der Hüfte schwingen, Oberkörper bleibt ruhig.',
  ),
  'Hüftkreisen': ExerciseAnim(
    pose(head: o(52, 18), neck: o(52, 27), hip: o(52, 55), elbow: o(41, 38), hand: o(47, 51),
        knee: o(47, 63), ankle: o(47, 82), toe: o(45, 87),
        elbowB: o(63, 38), handB: o(57, 51), kneeB: o(56, 74), ankleB: o(56, 93), toeB: o(61, 93)),
    pose(head: o(52, 18), neck: o(52, 27), hip: o(52, 55), elbow: o(41, 38), hand: o(47, 51),
        knee: o(34, 60), ankle: o(31, 79), toe: o(26, 83),
        elbowB: o(63, 38), handB: o(57, 51), kneeB: o(56, 74), ankleB: o(56, 93), toeB: o(61, 93)),
    frontView: true,
    cue: 'Knie anheben, nach außen öffnen und im Kreis zurückführen.',
  ),
  'Brustwirbelsäule drehen': ExerciseAnim(
    pose(head: o(23, 62), neck: o(32, 65), hip: o(60, 66), elbow: o(38, 78), hand: o(48, 86),
        knee: o(60, 92), ankle: o(78, 92), toe: o(83, 93),
        elbowB: o(31, 79), handB: o(31, 93)),
    pose(head: o(23, 58), neck: o(32, 63), hip: o(60, 66), elbow: o(35, 49), hand: o(37, 36),
        knee: o(60, 92), ankle: o(78, 92), toe: o(83, 93),
        elbowB: o(31, 79), handB: o(31, 93)),
    cue: 'Nur der obere Rücken dreht, das Becken bleibt ruhig.',
  ),
  'Arme an der Wand hochschieben': ExerciseAnim(
    pose(head: o(39, 21), neck: o(38, 30), hip: o(38, 58), elbow: o(43, 42), hand: o(40, 29),
        knee: o(47, 75), ankle: o(48, 93), toe: o(55, 93)),
    pose(head: o(39, 21), neck: o(38, 30), hip: o(38, 58), elbow: o(41, 16), hand: o(38, 4),
        knee: o(47, 75), ankle: o(48, 93), toe: o(55, 93)),
    props: [Prop.line(o(34, 2), o(34, 95))],
    cue: 'Rippen unten lassen, Rücken bleibt an der Wand.',
  ),
};

class ExerciseAnimation extends StatefulWidget {
  final ExerciseAnim anim;
  final double? size; // null = füllt den verfügbaren Platz
  const ExerciseAnimation({super.key, required this.anim, this.size});

  @override
  State<ExerciseAnimation> createState() => _ExerciseAnimationState();
}

class _ExerciseAnimationState extends State<ExerciseAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);
  late final Animation<double> curve = CurvedAnimation(parent: c, curve: Curves.easeInOut);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final paint = AnimatedBuilder(
      animation: curve,
      builder: (_, __) => CustomPaint(
        painter: FigurePainter(
          anim: widget.anim,
          t: curve.value,
          color: cs.primary,
          propColor: cs.outline,
          accent: cs.tertiary,
        ),
      ),
    );
    if (widget.size == null) return SizedBox.expand(child: paint);
    return SizedBox(width: widget.size, height: widget.size, child: paint);
  }
}

class FigurePainter extends CustomPainter {
  final ExerciseAnim anim;
  final double t;
  final Color color, propColor, accent;
  FigurePainter({
    required this.anim,
    required this.t,
    required this.color,
    required this.propColor,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100;
    canvas.save();
    canvas.translate((size.width - 100 * s) / 2, (size.height - 100 * s) / 2);
    canvas.scale(s);

    final p = {
      for (final k in anim.start.keys)
        k: Offset.lerp(anim.start[k], anim.end[k] ?? anim.start[k], t)!,
    };

    final propStroke = Paint()
      ..color = propColor
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final propFill = Paint()..color = propColor.withOpacity(0.3);

    canvas.drawLine(o(2, 95), o(98, 95), propStroke);
    for (final prop in anim.props) {
      if (prop.rect != null) {
        final r = RRect.fromRectAndRadius(prop.rect!, const Radius.circular(2));
        canvas.drawRRect(r, propFill);
        canvas.drawRRect(r, propStroke);
      } else {
        canvas.drawLine(prop.p1!, prop.p2!, propStroke);
      }
    }

    Paint limbPaint(Color c) => Paint()
      ..color = c
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final near = limbPaint(color);
    final far = limbPaint(anim.frontView ? color : color.withOpacity(0.4));

    void limb(Paint paint, List<String> keys) {
      final path = Path()..moveTo(p[keys.first]!.dx, p[keys.first]!.dy);
      for (final k in keys.skip(1)) {
        path.lineTo(p[k]!.dx, p[k]!.dy);
      }
      canvas.drawPath(path, paint);
    }

    // hintere Seite zuerst
    limb(far, ['hip', 'kneeB', 'ankleB', 'toeB']);
    limb(far, ['neck', 'elbowB', 'handB']);
    // Rumpf, vordere Seite
    limb(near, ['neck', 'hip']);
    limb(near, ['hip', 'kneeA', 'ankleA', 'toeA']);
    limb(near, ['neck', 'elbowA', 'handA']);
    canvas.drawCircle(p['head']!, 5.5, Paint()..color = color);

    final accentFill = Paint()..color = accent;
    if (anim.band) {
      canvas.drawLine(
          p['kneeA']!,
          p['kneeB']!,
          Paint()
            ..color = accent
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round);
    }
    if (anim.plate && p['bar'] != null) {
      canvas.drawCircle(p['bar']!, 7.5, accentFill);
      canvas.drawCircle(p['bar']!, 2, Paint()..color = propColor);
    }
    if (anim.dumbbells) {
      canvas.drawCircle(p['handB']!, 3.5, Paint()..color = accent.withOpacity(0.5));
      canvas.drawCircle(p['handA']!, 3.5, accentFill);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(FigurePainter old) => old.t != t || old.color != color;
}
