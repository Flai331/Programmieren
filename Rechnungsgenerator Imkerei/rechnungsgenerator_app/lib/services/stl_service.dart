import 'dart:math' as math;
import 'dart:typed_data';

import 'package:qr/qr.dart';

import '../models/models.dart';
import 'pdf_label_service.dart';

/// Schilder zum Selbstdrucken — als STL-Datei für den 3D-Drucker.
///
/// **Warum es das gibt:** Ein Aufkleber auf Papier hält am Volk eine Saison,
/// wenn es gut läuft. Am Stand steht er im Regen, am Eimer wandert er in den
/// Kühlraum, und am Wärmeschrank wird er fettig. Ein gedrucktes Schild hält
/// so lange wie die Kiste, auf der es sitzt.
///
/// Was hier entsteht, ist **Geometrie und nichts weiter**: eine Platte, auf
/// der Code und Klartext erhaben stehen, und darunter die Befestigung. Keine
/// Farbe, kein Material, keine Druckeinstellung — das entscheidet der
/// Slicer.
///
/// **Ehrlich dazu:** Ein erhabener QR-Code wird nur gelesen, wenn er sich
/// vom Grund abhebt. Einfarbig gedruckt liest ihn kein Handy. Entweder beim
/// Filamentwechsel die Farbe tauschen, sobald die Platte fertig ist, oder
/// die Vertiefungen hinterher mit einem Stift ausziehen. Das steht auch auf
/// dem Bildschirm, damit niemand umsonst druckt.

// ---------------------------------------------------------------------------
// Geometrie
// ---------------------------------------------------------------------------

/// Ein Punkt im Raum. Nur so viel, wie das Dreiecksnetz braucht.
class StlPoint {
  final double x;
  final double y;
  final double z;

  const StlPoint(this.x, this.y, this.z);
}

/// Ein Dreiecksnetz, das sich als binäre STL-Datei ausgeben kann.
///
/// Dreiecke werden **nicht** zu Flächen zusammengefasst und Punkte nicht
/// geteilt: STL kennt beides nicht. Jedes Dreieck steht für sich, mit seinen
/// drei Punkten und seiner Normalen.
class StlMesh {
  /// Je Dreieck neun Zahlen: drei Punkte mit je drei Koordinaten.
  final List<double> _werte = [];

  int get triangleCount => _werte.length ~/ 9;

  /// Ein Dreieck. Die Punkte gegen den Uhrzeigersinn, von außen gesehen —
  /// daraus wird die Normale gerechnet, und eine falsche Reihenfolge macht
  /// aus der Außenseite eine Innenseite.
  void triangle(StlPoint a, StlPoint b, StlPoint c) {
    _werte.addAll([a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z]);
  }

  /// Ein Viereck als zwei Dreiecke. Dieselbe Umlaufrichtung wie oben.
  void quad(StlPoint a, StlPoint b, StlPoint c, StlPoint d) {
    triangle(a, b, c);
    triangle(a, c, d);
  }

  /// Ein achsenparalleler Kasten mit der Ecke bei (x, y, z).
  ///
  /// Alles an einem Schild, was keine Rundung braucht, ist ein Kasten: die
  /// Platte, ein QR-Punkt, die Magnettasche, die Klemme. Darum steht er hier
  /// einmal und wird nicht an sechs Stellen abgeschrieben.
  void box(double x, double y, double z, double w, double d, double h) {
    if (w <= 0 || d <= 0 || h <= 0) return;
    final x1 = x + w, y1 = y + d, z1 = z + h;
    // unten (-z)
    quad(StlPoint(x, y, z), StlPoint(x, y1, z), StlPoint(x1, y1, z),
        StlPoint(x1, y, z));
    // oben (+z)
    quad(StlPoint(x, y, z1), StlPoint(x1, y, z1), StlPoint(x1, y1, z1),
        StlPoint(x, y1, z1));
    // vorn (-y)
    quad(StlPoint(x, y, z), StlPoint(x1, y, z), StlPoint(x1, y, z1),
        StlPoint(x, y, z1));
    // hinten (+y)
    quad(StlPoint(x, y1, z), StlPoint(x, y1, z1), StlPoint(x1, y1, z1),
        StlPoint(x1, y1, z));
    // links (-x)
    quad(StlPoint(x, y, z), StlPoint(x, y, z1), StlPoint(x, y1, z1),
        StlPoint(x, y1, z));
    // rechts (+x)
    quad(StlPoint(x1, y, z), StlPoint(x1, y1, z), StlPoint(x1, y1, z1),
        StlPoint(x1, y, z1));
  }

  /// Ein Strich von (x1, y1) nach (x2, y2), `width` breit, als Quader.
  ///
  /// Die Enden stehen um die halbe Breite über. Damit füllen sich die Ecken,
  /// wo zwei Striche eines Buchstabens zusammenkommen; stumpfe Enden ließen
  /// dort eine Kerbe stehen, und ein „A" mit Loch in der Spitze liest sich
  /// schlecht.
  void bar(double x1, double y1, double x2, double y2, double width, double z,
      double h) {
    final dx = x2 - x1, dy = y2 - y1;
    final laenge = math.sqrt(dx * dx + dy * dy);
    if (laenge <= 0 || width <= 0 || h <= 0) return;
    final ex = dx / laenge, ey = dy / laenge; // Richtung
    final nx = -ey, ny = ex; // quer dazu
    final hb = width / 2;
    // Um die halbe Breite verlängert, damit die Ecken dicht sind.
    final ax = x1 - ex * hb, ay = y1 - ey * hb;
    final bx = x2 + ex * hb, by = y2 + ey * hb;

    final p = [
      StlPoint(ax + nx * hb, ay + ny * hb, z),
      StlPoint(bx + nx * hb, by + ny * hb, z),
      StlPoint(bx - nx * hb, by - ny * hb, z),
      StlPoint(ax - nx * hb, ay - ny * hb, z),
    ];
    final o = [
      for (final q in p) StlPoint(q.x, q.y, z + h),
    ];
    // unten, oben, und vier Seiten
    quad(p[0], p[1], p[2], p[3]);
    quad(o[3], o[2], o[1], o[0]);
    for (var i = 0; i < 4; i++) {
      final j = (i + 1) % 4;
      quad(p[i], o[i], o[j], p[j]);
    }
  }

  /// Die Datei. Binäres STL: 80 Byte Kopf, die Zahl der Dreiecke, dann je
  /// Dreieck Normale, drei Punkte und zwei ungenutzte Byte.
  Uint8List toBinary({String header = 'BeeBrain'}) {
    final n = triangleCount;
    final bytes = Uint8List(84 + n * 50);
    final data = ByteData.view(bytes.buffer);

    // Der Kopf darf nicht mit „solid" beginnen — manche Programme halten die
    // Datei dann für die Textfassung und lesen Kauderwelsch. Und nur
    // ASCII: ein Umlaut im Kopf sind zwei Byte, und dann stimmt die Länge
    // nicht mehr.
    final kopf = 'BeeBrain ${header.replaceAll(RegExp(r'[^\x20-\x7E]'), '?')}';
    for (var i = 0; i < 80 && i < kopf.length; i++) {
      bytes[i] = kopf.codeUnitAt(i);
    }
    data.setUint32(80, n, Endian.little);

    var off = 84;
    for (var t = 0; t < n; t++) {
      final i = t * 9;
      final ax = _werte[i], ay = _werte[i + 1], az = _werte[i + 2];
      final bx = _werte[i + 3], by = _werte[i + 4], bz = _werte[i + 5];
      final cx = _werte[i + 6], cy = _werte[i + 7], cz = _werte[i + 8];
      // Normale aus dem Kreuzprodukt (b−a) × (c−a).
      final ux = bx - ax, uy = by - ay, uz = bz - az;
      final vx = cx - ax, vy = cy - ay, vz = cz - az;
      var nxx = uy * vz - uz * vy;
      var nyy = uz * vx - ux * vz;
      var nzz = ux * vy - uy * vx;
      final len = math.sqrt(nxx * nxx + nyy * nyy + nzz * nzz);
      if (len > 0) {
        nxx /= len;
        nyy /= len;
        nzz /= len;
      }
      data.setFloat32(off, nxx, Endian.little);
      data.setFloat32(off + 4, nyy, Endian.little);
      data.setFloat32(off + 8, nzz, Endian.little);
      data.setFloat32(off + 12, ax, Endian.little);
      data.setFloat32(off + 16, ay, Endian.little);
      data.setFloat32(off + 20, az, Endian.little);
      data.setFloat32(off + 24, bx, Endian.little);
      data.setFloat32(off + 28, by, Endian.little);
      data.setFloat32(off + 32, bz, Endian.little);
      data.setFloat32(off + 36, cx, Endian.little);
      data.setFloat32(off + 40, cy, Endian.little);
      data.setFloat32(off + 44, cz, Endian.little);
      data.setUint16(off + 48, 0, Endian.little);
      off += 50;
    }
    return bytes;
  }
}

/// Ein Rechteck in der Ebene — für die Platte und ihre Abschnitte.
class StlRect {
  final double x;
  final double y;
  final double w;
  final double h;

  const StlRect(this.x, this.y, this.w, this.h);

  double get x1 => x + w;
  double get y1 => y + h;
}

/// Ein rundes Loch in der Platte.
class StlHole {
  final double cx;
  final double cy;
  final double r;

  const StlHole(this.cx, this.cy, this.r);
}

/// Eine Platte mit runden Löchern.
///
/// Ein Loch ist die eine Stelle, an der ein Schild nicht aus Kästen besteht.
/// Zerlegt wird die Platte in **senkrechte Streifen**: an jeder Stelle x hat
/// der Umriss des Lochs einen unteren und einen oberen Rand, und zwischen
/// zwei benachbarten Stellen liegen zwei Vierecke — eines unter dem Loch,
/// eines darüber. Außerhalb eines Lochs fallen beide Ränder auf die
/// Mittellinie zusammen; dann sind es einfach zwei Vierecke übereinander.
///
/// Warum nicht strahlenförmig vom Lochmittelpunkt aus, was näher läge: Dort
/// stoßen grobe Kanten der Platte auf feine Kanten des Lochs, und an so
/// einer Stoßstelle hat eine Kante keine Gegenkante. Für den Slicer ist der
/// Körper dann nicht dicht, und am Drucker fehlt eine Schicht. Streifen
/// benutzen dieselben Punkte auf beiden Seiten — damit paßt jede Kante.
///
/// **Was das verlangt:** Alle Löcher liegen auf einer Höhe und dürfen sich in
/// der Breite nicht überschneiden. Mehr braucht ein Schild nicht, und was
/// nicht geht, sagt eine Meldung, statt krumm herauszukommen.
void addPlateWithHoles(StlMesh mesh, StlRect plate, double thickness,
    List<StlHole> holes,
    {int segments = 32}) {
  if (thickness <= 0) {
    throw ArgumentError.value(thickness, 'thickness', 'Platte ohne Dicke');
  }
  if (plate.w <= 0 || plate.h <= 0) {
    throw ArgumentError('Platte ohne Maß');
  }
  if (holes.isEmpty) {
    mesh.box(plate.x, plate.y, 0, plate.w, plate.h, thickness);
    return;
  }

  final sortiert = [...holes]..sort((a, b) => a.cx.compareTo(b.cx));
  final cy = sortiert.first.cy;
  for (final loch in sortiert) {
    if (loch.r <= 0) throw ArgumentError('Ein Loch ohne Durchmesser');
    if ((loch.cy - cy).abs() > 1e-9) {
      throw ArgumentError('Die Löcher liegen nicht auf einer Höhe. '
          'So ein Schild baut die App nicht.');
    }
    if (loch.cx - loch.r <= plate.x ||
        loch.cx + loch.r >= plate.x1 ||
        loch.cy - loch.r <= plate.y ||
        loch.cy + loch.r >= plate.y1) {
      throw ArgumentError('Ein Loch reicht bis an den Rand der Platte. '
          'Nimm es kleiner oder die Platte größer.');
    }
  }
  for (var i = 0; i < sortiert.length - 1; i++) {
    if (sortiert[i].cx + sortiert[i].r >=
        sortiert[i + 1].cx - sortiert[i + 1].r) {
      throw ArgumentError('Zwei Löcher stehen sich im Weg. Nimm sie kleiner '
          'oder weiter auseinander.');
    }
  }

  // Die Stellen in x, an denen der Umriss des Lochs abgelesen wird — und
  // dazu der untere und der obere Rand. Außerhalb eines Lochs ist beides
  // die Mittellinie.
  final bogen = math.max(3, segments ~/ 2);
  final xs = <double>[plate.x];
  final unten = <double>[cy];
  final oben = <double>[cy];
  for (final loch in sortiert) {
    for (var j = 0; j <= bogen; j++) {
      final winkel = math.pi * j / bogen;
      final dy = loch.r * math.sin(winkel);
      xs.add(loch.cx - loch.r * math.cos(winkel));
      unten.add(cy - dy);
      oben.add(cy + dy);
    }
  }
  xs.add(plate.x1);
  unten.add(cy);
  oben.add(cy);

  final t = thickness;
  final py = plate.y, py1 = plate.y1;

  for (var k = 0; k + 1 < xs.length; k++) {
    final xa = xs[k], xb = xs[k + 1];
    final ua = unten[k], ub = unten[k + 1];
    final oa = oben[k], ob = oben[k + 1];

    // oben (+z), gegen den Uhrzeigersinn von außen gesehen
    mesh.quad(StlPoint(xa, py, t), StlPoint(xb, py, t), StlPoint(xb, ub, t),
        StlPoint(xa, ua, t));
    mesh.quad(StlPoint(xa, oa, t), StlPoint(xb, ob, t), StlPoint(xb, py1, t),
        StlPoint(xa, py1, t));
    // unten (−z), andersherum
    mesh.quad(StlPoint(xa, ua, 0), StlPoint(xb, ub, 0), StlPoint(xb, py, 0),
        StlPoint(xa, py, 0));
    mesh.quad(StlPoint(xa, py1, 0), StlPoint(xb, py1, 0), StlPoint(xb, ob, 0),
        StlPoint(xa, oa, 0));

    // die Außenwände unten und oben, Stück für Stück wie die Flächen
    mesh.quad(StlPoint(xa, py, 0), StlPoint(xb, py, 0), StlPoint(xb, py, t),
        StlPoint(xa, py, t));
    mesh.quad(StlPoint(xa, py1, 0), StlPoint(xa, py1, t),
        StlPoint(xb, py1, t), StlPoint(xb, py1, 0));

    // die Wand im Loch — nur, wo wirklich ein Loch ist. Ihre Außenseite
    // zeigt in das Loch hinein.
    if (oa - ua > 1e-12 || ob - ub > 1e-12) {
      mesh.quad(StlPoint(xa, ua, 0), StlPoint(xa, ua, t), StlPoint(xb, ub, t),
          StlPoint(xb, ub, 0));
      mesh.quad(StlPoint(xb, ob, 0), StlPoint(xb, ob, t), StlPoint(xa, oa, t),
          StlPoint(xa, oa, 0));
    }
  }

  // Die beiden Seitenwände, in der Mitte geteilt wie die Flächen.
  for (final x in [plate.x, plate.x1]) {
    final links = x == plate.x;
    for (final paar in [
      [py, cy],
      [cy, py1]
    ]) {
      final y0 = paar[0], y1 = paar[1];
      if (links) {
        mesh.quad(StlPoint(x, y0, 0), StlPoint(x, y0, t), StlPoint(x, y1, t),
            StlPoint(x, y1, 0));
      } else {
        mesh.quad(StlPoint(x, y0, 0), StlPoint(x, y1, 0), StlPoint(x, y1, t),
            StlPoint(x, y0, t));
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Strichschrift
// ---------------------------------------------------------------------------

/// Eine Schrift aus Strichen — Großbuchstaben, Zahlen und das Nötigste.
///
/// Warum selbst gemacht: Eine echte Schrift müsste aus Kurven in Dreiecke
/// zerlegt werden, und davon hat ein Schild nichts. Striche drucken sich
/// sauber, lesen sich auf drei Meter und brauchen keine Bibliothek.
///
/// Die Buchstaben stehen in einem Kästchen von 0,6 breit und 1,0 hoch; die
/// Punkte über Ä, Ö und Ü gehen bis 1,2. Jeder Eintrag ist eine Liste von
/// Linienzügen, jeder Linienzug eine Folge von x- und y-Werten.
class StrokeFont {
  StrokeFont._();

  /// Breite eines Zeichens samt Abstand zum nächsten, im Kästchenmaß.
  static const double advance = 0.78;

  /// Die höchste Stelle, die ein Zeichen erreicht — die Punkte über Ä.
  static const double ascent = 1.2;

  static const Map<String, List<List<double>>> _glyphen = {
    ' ': [],
    'A': [
      [0, 0, 0.3, 1, 0.6, 0],
      [0.12, 0.4, 0.48, 0.4]
    ],
    'B': [
      [0, 0, 0, 1, 0.45, 1, 0.6, 0.85, 0.6, 0.65, 0.45, 0.5, 0, 0.5],
      [0.45, 0.5, 0.6, 0.35, 0.6, 0.15, 0.45, 0, 0, 0]
    ],
    'C': [
      [0.6, 0.85, 0.45, 1, 0.15, 1, 0, 0.85, 0, 0.15, 0.15, 0, 0.45, 0, 0.6, 0.15]
    ],
    'D': [
      [0, 0, 0, 1, 0.4, 1, 0.6, 0.8, 0.6, 0.2, 0.4, 0, 0, 0]
    ],
    'E': [
      [0.6, 1, 0, 1, 0, 0, 0.6, 0],
      [0, 0.5, 0.45, 0.5]
    ],
    'F': [
      [0.6, 1, 0, 1, 0, 0],
      [0, 0.5, 0.45, 0.5]
    ],
    'G': [
      [
        0.6, 0.85, 0.45, 1, 0.15, 1, 0, 0.85, 0, 0.15, 0.15, 0, 0.45, 0, 0.6,
        0.15, 0.6, 0.45, 0.3, 0.45
      ]
    ],
    'H': [
      [0, 0, 0, 1],
      [0.6, 0, 0.6, 1],
      [0, 0.5, 0.6, 0.5]
    ],
    'I': [
      [0.1, 1, 0.5, 1],
      [0.3, 1, 0.3, 0],
      [0.1, 0, 0.5, 0]
    ],
    'J': [
      [0.6, 1, 0.6, 0.2, 0.45, 0, 0.15, 0, 0, 0.2]
    ],
    'K': [
      [0, 0, 0, 1],
      [0.6, 1, 0, 0.45],
      [0.15, 0.57, 0.6, 0]
    ],
    'L': [
      [0, 1, 0, 0, 0.6, 0]
    ],
    'M': [
      [0, 0, 0, 1, 0.3, 0.5, 0.6, 1, 0.6, 0]
    ],
    'N': [
      [0, 0, 0, 1, 0.6, 0, 0.6, 1]
    ],
    'O': [
      [
        0, 0.15, 0.15, 0, 0.45, 0, 0.6, 0.15, 0.6, 0.85, 0.45, 1, 0.15, 1, 0,
        0.85, 0, 0.15
      ]
    ],
    'P': [
      [0, 0, 0, 1, 0.45, 1, 0.6, 0.85, 0.6, 0.65, 0.45, 0.5, 0, 0.5]
    ],
    'Q': [
      [
        0, 0.15, 0.15, 0, 0.45, 0, 0.6, 0.15, 0.6, 0.85, 0.45, 1, 0.15, 1, 0,
        0.85, 0, 0.15
      ],
      [0.35, 0.28, 0.6, 0]
    ],
    'R': [
      [0, 0, 0, 1, 0.45, 1, 0.6, 0.85, 0.6, 0.65, 0.45, 0.5, 0, 0.5],
      [0.3, 0.5, 0.6, 0]
    ],
    'S': [
      [
        0.6, 0.85, 0.45, 1, 0.15, 1, 0, 0.85, 0, 0.65, 0.15, 0.5, 0.45, 0.5,
        0.6, 0.35, 0.6, 0.15, 0.45, 0, 0.15, 0, 0, 0.15
      ]
    ],
    'T': [
      [0, 1, 0.6, 1],
      [0.3, 1, 0.3, 0]
    ],
    'U': [
      [0, 1, 0, 0.15, 0.15, 0, 0.45, 0, 0.6, 0.15, 0.6, 1]
    ],
    'V': [
      [0, 1, 0.3, 0, 0.6, 1]
    ],
    'W': [
      [0, 1, 0.15, 0, 0.3, 0.6, 0.45, 0, 0.6, 1]
    ],
    'X': [
      [0, 0, 0.6, 1],
      [0, 1, 0.6, 0]
    ],
    'Y': [
      [0, 1, 0.3, 0.5, 0.6, 1],
      [0.3, 0.5, 0.3, 0]
    ],
    'Z': [
      [0, 1, 0.6, 1, 0, 0, 0.6, 0]
    ],
    'Ä': [
      [0, 0, 0.3, 1, 0.6, 0],
      [0.12, 0.4, 0.48, 0.4],
      [0.1, 1.2, 0.2, 1.2],
      [0.4, 1.2, 0.5, 1.2]
    ],
    'Ö': [
      [
        0, 0.15, 0.15, 0, 0.45, 0, 0.6, 0.15, 0.6, 0.85, 0.45, 1, 0.15, 1, 0,
        0.85, 0, 0.15
      ],
      [0.1, 1.2, 0.2, 1.2],
      [0.4, 1.2, 0.5, 1.2]
    ],
    'Ü': [
      [0, 1, 0, 0.15, 0.15, 0, 0.45, 0, 0.6, 0.15, 0.6, 1],
      [0.1, 1.2, 0.2, 1.2],
      [0.4, 1.2, 0.5, 1.2]
    ],
    'ß': [
      [
        0, 0, 0, 0.85, 0.15, 1, 0.4, 1, 0.55, 0.85, 0.55, 0.68, 0.35, 0.55,
        0.55, 0.4, 0.55, 0.15, 0.4, 0, 0.2, 0.05
      ]
    ],
    '0': [
      [
        0, 0.15, 0.15, 0, 0.45, 0, 0.6, 0.15, 0.6, 0.85, 0.45, 1, 0.15, 1, 0,
        0.85, 0, 0.15
      ],
      [0.15, 0.25, 0.45, 0.75]
    ],
    '1': [
      [0.1, 0.8, 0.3, 1, 0.3, 0],
      [0.1, 0, 0.5, 0]
    ],
    '2': [
      [0, 0.85, 0.15, 1, 0.45, 1, 0.6, 0.85, 0.6, 0.7, 0, 0.15, 0, 0, 0.6, 0]
    ],
    '3': [
      [0, 1, 0.6, 1, 0.25, 0.55],
      [0.3, 0.55, 0.5, 0.55, 0.6, 0.4, 0.6, 0.15, 0.45, 0, 0.15, 0, 0, 0.15]
    ],
    '4': [
      [0.45, 0, 0.45, 1, 0, 0.3, 0.6, 0.3]
    ],
    '5': [
      [0.6, 1, 0, 1, 0, 0.55, 0.45, 0.55, 0.6, 0.4, 0.6, 0.15, 0.45, 0, 0.1, 0, 0, 0.1]
    ],
    '6': [
      [
        0.55, 0.95, 0.4, 1, 0.15, 1, 0, 0.8, 0, 0.15, 0.15, 0, 0.45, 0, 0.6,
        0.15, 0.6, 0.35, 0.45, 0.5, 0.1, 0.5, 0, 0.4
      ]
    ],
    '7': [
      [0, 1, 0.6, 1, 0.2, 0]
    ],
    '8': [
      [
        0.45, 0.5, 0.6, 0.35, 0.6, 0.15, 0.45, 0, 0.15, 0, 0, 0.15, 0, 0.35,
        0.15, 0.5, 0.45, 0.5, 0.55, 0.65, 0.55, 0.87, 0.4, 1, 0.2, 1, 0.05,
        0.87, 0.05, 0.65, 0.15, 0.5
      ]
    ],
    '9': [
      [
        0.05, 0.05, 0.2, 0, 0.45, 0, 0.6, 0.2, 0.6, 0.85, 0.45, 1, 0.15, 1, 0,
        0.85, 0, 0.65, 0.15, 0.5, 0.5, 0.5, 0.6, 0.6
      ]
    ],
    '-': [
      [0.1, 0.5, 0.5, 0.5]
    ],
    '.': [
      [0.26, 0, 0.34, 0]
    ],
    ',': [
      [0.3, 0.12, 0.2, -0.08]
    ],
    '·': [
      [0.26, 0.45, 0.34, 0.45]
    ],
    ':': [
      [0.26, 0.7, 0.34, 0.7],
      [0.26, 0.25, 0.34, 0.25]
    ],
    '/': [
      [0, 0, 0.6, 1]
    ],
    '+': [
      [0.1, 0.45, 0.5, 0.45],
      [0.3, 0.25, 0.3, 0.65]
    ],
    '#': [
      [0.08, 0.3, 0.52, 0.3],
      [0.08, 0.65, 0.52, 0.65],
      [0.18, 0, 0.26, 0.95],
      [0.38, 0, 0.46, 0.95]
    ],
    '(': [
      [0.4, 1, 0.2, 0.7, 0.2, 0.3, 0.4, 0]
    ],
    ')': [
      [0.2, 1, 0.4, 0.7, 0.4, 0.3, 0.2, 0]
    ],
  };

  /// Wie ein Text für die Schrift aussieht: Großbuchstaben, ohne Rand.
  ///
  /// Kleinbuchstaben gibt es nicht — ein Schild wird aus der Entfernung
  /// gelesen, und Großbuchstaben sind dort deutlicher. „ß" bleibt stehen,
  /// wenn die Sprachregel es nicht schon zu „SS" macht.
  static String normalize(String text) =>
      text.trim().replaceAll(RegExp(r'\s+'), ' ').toUpperCase();

  /// Welche Zeichen diese Schrift nicht kann.
  ///
  /// Dafür gibt es diese Stelle: Ein Zeichen stillschweigend weglassen hieße,
  /// ein Schild zu drucken, auf dem etwas anderes steht als gewollt.
  static Set<String> unsupported(String text) {
    final fehlt = <String>{};
    for (final zeichen in normalize(text).split('')) {
      if (!_glyphen.containsKey(zeichen)) fehlt.add(zeichen);
    }
    return fehlt;
  }

  /// Die Breite des Textes bei dieser Zeichenhöhe.
  ///
  /// Der Abstand hinter dem letzten Zeichen zählt nicht mit, sonst stünde
  /// zentrierter Text immer etwas zu weit links.
  static double width(String text, double height) {
    final n = normalize(text).length;
    if (n == 0) return 0;
    return (n * advance - (advance - 0.6)) * height;
  }

  /// Den Text als erhabene Striche ins Netz legen. Die linke untere Ecke des
  /// ersten Zeichens sitzt bei (x, y).
  static void engrave(StlMesh mesh, String text,
      {required double x,
      required double y,
      required double height,
      required double stroke,
      required double z,
      required double depth}) {
    final sauber = normalize(text);
    final fehlt = unsupported(sauber);
    if (fehlt.isNotEmpty) {
      throw ArgumentError('Diese Zeichen kann die Schrift nicht: '
          '${fehlt.join(' ')}');
    }
    var cx = x;
    for (final zeichen in sauber.split('')) {
      for (final zug in _glyphen[zeichen]!) {
        for (var i = 0; i + 3 < zug.length; i += 2) {
          mesh.bar(cx + zug[i] * height, y + zug[i + 1] * height,
              cx + zug[i + 2] * height, y + zug[i + 3] * height, stroke, z,
              depth);
        }
      }
      cx += advance * height;
    }
  }
}

// ---------------------------------------------------------------------------
// QR-Code
// ---------------------------------------------------------------------------

/// Den QR-Code als erhabene Quader ins Netz legen.
///
/// `size` ist das **ganze** Feld samt dem hellen Rand, den ein QR-Code
/// braucht: vier Modulbreiten ringsum. Darum ist es hier das Außenmaß und
/// nicht das Maß der Punkte — wer ein Feld von 30 mm vorsieht, bekommt eins
/// von 30 mm, und der Rand geht nicht verloren.
///
/// Nebeneinanderliegende dunkle Punkte einer Zeile werden zu einem Quader
/// zusammengefasst. Nicht aus Schönheit: ein Code mit 40 Zeilen hat sonst
/// schnell 20 000 Dreiecke, und die Datei lässt sich am Handy nicht mehr
/// weitergeben.
void addQrRelief(StlMesh mesh, String value,
    {required double x,
    required double y,
    required double size,
    required double z,
    required double height}) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, 'value', 'Ein QR-Code ohne Inhalt');
  }
  final bild = QrImage(
      QrCode.fromData(data: value, errorCorrectLevel: QrErrorCorrectLevel.M));
  final module = bild.moduleCount;
  // Vier Module Rand, oben und unten: darum 8 dazu.
  final zelle = size / (module + 8);
  final x0 = x + 4 * zelle;
  final yOben = y + size - 4 * zelle;

  for (var zeile = 0; zeile < module; zeile++) {
    var spalte = 0;
    while (spalte < module) {
      if (!bild.isDark(zeile, spalte)) {
        spalte++;
        continue;
      }
      var ende = spalte;
      while (ende + 1 < module && bild.isDark(zeile, ende + 1)) {
        ende++;
      }
      mesh.box(x0 + spalte * zelle, yOben - (zeile + 1) * zelle, z,
          (ende - spalte + 1) * zelle, zelle, height);
      spalte = ende + 1;
    }
  }
}

// ---------------------------------------------------------------------------
// Schilder
// ---------------------------------------------------------------------------

/// Was auf ein Schild soll.
///
/// Wie `LabelSpec`, aber mit einem Unterschied, der die eigene Klasse
/// rechtfertigt: Ein Schild **darf** ohne Code sein. Ein Platzhalter am
/// leeren Platz trägt nur „Platz 4"; ein Aufkleber ohne Code wäre dagegen
/// sinnlos, und darum verlangt `LabelSpec` einen.
///
/// Was auf dem Schild **steht**, kommt trotzdem von dort: `fromLabel` nimmt
/// Titel und Zeile zwei aus `LabelSpec`, damit ein Eimer auf dem Schild so
/// heißt wie auf dem Aufkleber.
class SignSpec {
  /// Der Inhalt des QR-Codes, oder null für ein Schild ohne Code.
  final String? code;

  /// Die große Zeile.
  final String title;

  /// Die kleine Zeile darunter. Darf leer sein.
  final String subtitle;

  SignSpec({this.code, required this.title, this.subtitle = ''}) {
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'Ein Schild ohne Klartext');
    }
    if (code != null && code!.trim().isEmpty) {
      throw ArgumentError.value(code, 'code',
          'Ein leerer Code ist kein Code. Lass ihn weg, wenn keiner drauf '
              'soll.');
    }
  }

  /// Dasselbe, was auch auf den Aufkleber käme.
  factory SignSpec.fromLabel(LabelSpec label) => SignSpec(
      code: label.value, title: label.title, subtitle: label.subtitle);

  factory SignSpec.forBucket(HoneyBucketModel bucket) =>
      SignSpec.fromLabel(LabelSpec.forBucket(bucket));

  factory SignSpec.forHive(HiveModel hive) =>
      SignSpec.fromLabel(LabelSpec.forHive(hive));

  /// Ein Ort — mit Code, wenn einer dafür vergeben ist, sonst ohne.
  ///
  /// Ohne Code ist kein Mangel: Ein Standschild sagt, wo man ist, und dafür
  /// braucht es kein Handy.
  factory SignSpec.forPlace(String name, {String? code}) =>
      SignSpec(code: code, title: name);

  /// Ein Platzhalter für einen Platz, auf dem noch nichts steht.
  factory SignSpec.blank(String text) => SignSpec(title: text);
}

/// Welche Art Schild.
enum SignTemplate {
  /// Am Volk: Code und Bezeichnung, klein, passt auf den Deckel.
  hive,

  /// Am Eimer: Code groß, Sorte und Jahr klein.
  bucket,

  /// Am Stand: der Name groß, kein Code nötig.
  stand,

  /// Für einen Ort in der Imkerei — Wärmeschrank, Abfüllplatz, Regal.
  place,

  /// Platzhalter ohne Code für einen Platz, der noch frei ist.
  blank,
}

/// Wie das Schild an der Kiste hält.
enum SignMount {
  /// Nur die Platte. Zum Kleben, oder in eine Nut geschoben.
  flat,

  /// Zwei Löcher links und rechts für Schrauben oder Draht.
  screwHoles,

  /// Eine Tasche hinten für einen Magneten.
  magnetPocket,

  /// Eine Klemme, die über die Zargenkante greift.
  clip,
}

/// Die Maße eines Schildes, in Millimetern.
///
/// Alles, was sich **rechnen** lässt, steht hier nicht: die Größe des
/// QR-Feldes, die Breite des Textes, die Höhe der kleinen Zeile. Das kommt
/// aus `SignLayout`.
class SignDimensions {
  final double width;
  final double height;
  final double thickness;

  /// Wie hoch Code und Schrift über der Platte stehen.
  final double relief;

  /// Die Höhe der großen Zeile. Die kleine wird daraus gerechnet.
  final double titleHeight;

  /// Die Strichbreite der Schrift.
  final double stroke;

  /// Der Durchmesser der Schraublöcher.
  final double holeDiameter;

  /// Das Maß des Magneten (quadratisch oder rund — beides passt in eine
  /// quadratische Tasche) und seine Dicke.
  final double magnetSize;
  final double magnetDepth;

  /// Wie dick die Wand der Zarge ist, über die die Klemme greift, und wie
  /// weit sie dahinter herunterreicht.
  final double clipGap;
  final double clipLip;

  const SignDimensions({
    required this.width,
    required this.height,
    required this.thickness,
    this.relief = 0.8,
    required this.titleHeight,
    this.stroke = 1.2,
    this.holeDiameter = 4,
    this.magnetSize = 10,
    this.magnetDepth = 2,
    this.clipGap = 24,
    this.clipLip = 25,
  });

  SignDimensions copyWith({
    double? width,
    double? height,
    double? thickness,
    double? relief,
    double? titleHeight,
    double? stroke,
    double? holeDiameter,
    double? magnetSize,
    double? magnetDepth,
    double? clipGap,
    double? clipLip,
  }) =>
      SignDimensions(
        width: width ?? this.width,
        height: height ?? this.height,
        thickness: thickness ?? this.thickness,
        relief: relief ?? this.relief,
        titleHeight: titleHeight ?? this.titleHeight,
        stroke: stroke ?? this.stroke,
        holeDiameter: holeDiameter ?? this.holeDiameter,
        magnetSize: magnetSize ?? this.magnetSize,
        magnetDepth: magnetDepth ?? this.magnetDepth,
        clipGap: clipGap ?? this.clipGap,
        clipLip: clipLip ?? this.clipLip,
      );

  /// Die Maße, mit denen eine Vorlage anfängt. Jede Zahl ist am Bildschirm
  /// zu ändern — das hier ist der Anfang, nicht die Vorschrift.
  static SignDimensions forTemplate(SignTemplate template) {
    switch (template) {
      case SignTemplate.hive:
        return const SignDimensions(
            width: 70, height: 40, thickness: 2.4, titleHeight: 8);
      case SignTemplate.bucket:
        return const SignDimensions(
            width: 60, height: 40, thickness: 2, titleHeight: 7);
      case SignTemplate.stand:
        return const SignDimensions(
            width: 120, height: 40, thickness: 3, titleHeight: 14);
      case SignTemplate.place:
        return const SignDimensions(
            width: 100, height: 40, thickness: 2.4, titleHeight: 11);
      case SignTemplate.blank:
        return const SignDimensions(
            width: 80, height: 30, thickness: 2.4, titleHeight: 12);
    }
  }
}

/// Wie das Schild aufgeteilt wird — gerechnet, nicht gespeichert.
///
/// Hier steht die eine Regel, nach der sich QR-Feld und Schrift die Platte
/// teilen. Der Bildschirm fragt sie, um seine Hinweise zu schreiben, und das
/// Netz wird daraus gebaut: zwei Rechnungen gingen auseinander, und dann
/// stünde auf dem Bildschirm eine andere Schriftgröße als auf dem Schild.
class SignLayout {
  /// Der Rand, den die Platte ringsum frei lässt.
  final double margin;

  /// Die Seitenlänge des QR-Feldes samt hellem Rand. 0 heißt: kein Code.
  final double qrSize;

  /// Die Höhe der großen und der kleinen Zeile, nachdem sie passend gemacht
  /// wurden. Ohne zweite Zeile ist `subtitleHeight` 0 — daran, und nicht an
  /// zwei verschiedenen Rechnungen, erkennen Bildschirm und Netz, ob es eine
  /// zweite Zeile gibt.
  final double titleHeight;
  final double subtitleHeight;

  /// Ob die Schrift kleiner gemacht werden musste, damit sie aufs Schild
  /// passt. Der Bildschirm sagt es dann.
  final bool shrunk;

  /// Wo der Text anfängt und wie viel Platz er in der Breite hat.
  final double textX;
  final double textWidth;

  const SignLayout({
    required this.margin,
    required this.qrSize,
    required this.titleHeight,
    required this.subtitleHeight,
    required this.shrunk,
    required this.textX,
    required this.textWidth,
  });

  bool get hasQr => qrSize > 0;

  /// Ob eine zweite Zeile dazukommt.
  bool get hasSubtitle => subtitleHeight > 0;

  /// Die Aufteilung für dieses Schild.
  ///
  /// Die Regel in Worten: Rand ist das größere von 2 mm und der Plattendicke.
  /// Ein Code nimmt links ein Quadrat, so groß wie die Platte hoch ist
  /// (ohne Rand), höchstens aber die halbe Breite. Der Rest gehört dem Text;
  /// passt er nicht, wird er so weit verkleinert, dass er passt.
  factory SignLayout.of(SignSpec spec, SignDimensions dim) {
    final margin = math.max(2.0, dim.thickness);
    final innenH = dim.height - 2 * margin;
    final innenW = dim.width - 2 * margin;
    // Das deckt auch ein Schild ohne Maße ab: der Rand ist mindestens 2 mm,
    // also ist bei Breite oder Höhe 0 schon hier Schluss. Eine zweite
    // Prüfung davor wäre dieselbe Regel an einer zweiten Stelle.
    //
    // Die Prüfungen weiter unten würden eine zu kleine Platte auch abweisen —
    // aber mit der falschen Auskunft. „Der Text passt nicht" schickt einen
    // dazu, den Text zu kürzen, und das hilft bei einer 5 mm hohen Platte
    // nichts. Darum steht sie hier, vor allen anderen.
    if (innenH <= 0 || innenW <= 0) {
      throw ArgumentError('Die Platte ist kleiner als ihr Rand. '
          'Nimm sie größer oder dünner.');
    }

    final qr = spec.code == null
        ? 0.0
        : math.min(innenH, dim.width * 0.5);
    final textX = margin + (qr > 0 ? qr + margin : 0);
    final platz = dim.width - margin - textX;
    if (platz <= 0) {
      throw ArgumentError('Für den Klartext bleibt neben dem Code kein Platz. '
          'Nimm das Schild breiter.');
    }

    // Wie hoch darf die große Zeile sein, damit beide Zeilen übereinander in
    // die Höhe passen? Die kleine ist 0,6 davon, dazwischen ein Drittel.
    final zeilen = spec.subtitle.trim().isEmpty ? 1.0 : 1.0 + 0.6 + 0.33;
    var titel = math.min(dim.titleHeight, innenH / (zeilen * StrokeFont.ascent));

    // Und in die Breite? Beide Zeilen müssen hineinpassen.
    final breiteBeiEins = math.max(
      StrokeFont.width(spec.title, 1),
      spec.subtitle.trim().isEmpty ? 0.0 : StrokeFont.width(spec.subtitle, 0.6),
    );
    if (breiteBeiEins > 0) {
      titel = math.min(titel, platz / breiteBeiEins);
    }
    if (titel <= 0) {
      throw ArgumentError('Der Text passt auf dieses Schild nicht. '
          'Nimm es größer oder den Text kürzer.');
    }

    return SignLayout(
      margin: margin,
      qrSize: qr,
      titleHeight: titel,
      subtitleHeight: spec.subtitle.trim().isEmpty ? 0 : titel * 0.6,
      shrunk: titel < dim.titleHeight - 0.01,
      textX: textX,
      textWidth: platz,
    );
  }
}

/// Baut die STL-Datei eines Schildes.
class StlService {
  /// Wie weit alles, was an der Platte hängt, in sie hineinreicht.
  ///
  /// **Warum überhaupt:** Ein Quader, der genau auf der Platte aufsitzt,
  /// berührt sie nur — zwei Flächen liegen dann auf derselben Ebene, und was
  /// der Slicer daraus macht, ist Glückssache. Ein Fünftel Millimeter
  /// Überdeckung macht aus dem Berühren ein Durchdringen, und das rechnet
  /// jeder Slicer sauber zusammen.
  static const double _ueberdeckung = 0.2;

  /// Das fertige Schild als Datei.
  Uint8List build(SignSpec spec,
      {required SignMount mount, required SignDimensions dim}) {
    final layout = SignLayout.of(spec, dim);
    final mesh = StlMesh();

    // Die Platte — mit Löchern, wenn geschraubt wird.
    final platte = StlRect(0, 0, dim.width, dim.height);
    if (mount == SignMount.screwHoles) {
      final r = dim.holeDiameter / 2;
      final rand = layout.margin + r;
      addPlateWithHoles(mesh, platte, dim.thickness, [
        StlHole(rand, dim.height / 2, r),
        StlHole(dim.width - rand, dim.height / 2, r),
      ]);
    } else {
      addPlateWithHoles(mesh, platte, dim.thickness, const []);
    }

    // Der Code, wenn einer drauf soll.
    if (layout.hasQr) {
      addQrRelief(mesh, spec.code!,
          x: layout.margin,
          y: (dim.height - layout.qrSize) / 2,
          size: layout.qrSize,
          z: dim.thickness - _ueberdeckung,
          height: dim.relief + _ueberdeckung);
    }

    // Der Klartext — mittig in dem Platz, der übrig ist.
    final hatZweite = layout.hasSubtitle;
    final hoch = layout.titleHeight +
        (hatZweite ? layout.subtitleHeight + layout.titleHeight * 0.33 : 0);
    var y = (dim.height - hoch) / 2 + (hatZweite ? hoch - layout.titleHeight : 0);
    _zeile(mesh, spec.title, layout.titleHeight, y, layout, dim);
    if (hatZweite) {
      y = (dim.height - hoch) / 2;
      _zeile(mesh, spec.subtitle, layout.subtitleHeight, y, layout, dim);
    }

    // Und die Befestigung.
    switch (mount) {
      case SignMount.flat:
      case SignMount.screwHoles:
        break;
      case SignMount.magnetPocket:
        _magnettasche(mesh, dim);
      case SignMount.clip:
        _klemme(mesh, dim);
    }

    return mesh.toBinary(header: spec.title);
  }

  void _zeile(StlMesh mesh, String text, double hoehe, double y,
      SignLayout layout, SignDimensions dim) {
    final breite = StrokeFont.width(text, hoehe);
    final x = layout.textX + (layout.textWidth - breite) / 2;
    StrokeFont.engrave(mesh, text,
        x: x,
        y: y,
        height: hoehe,
        stroke: dim.stroke,
        z: dim.thickness - _ueberdeckung,
        depth: dim.relief + _ueberdeckung);
  }

  /// Eine Tasche hinten, in die ein Magnet geklebt wird.
  ///
  /// Vier Wände statt eines Lochs: Die Platte bleibt dicht, und der Magnet
  /// sitzt in einem Rahmen auf ihrer Rückseite. Ein Loch durch die Platte
  /// hindurch hätte den Code von vorn zerschnitten.
  void _magnettasche(StlMesh mesh, SignDimensions dim) {
    final w = dim.magnetSize;
    final wand = math.max(1.2, dim.thickness * 0.6);
    final aussen = w + 2 * wand;
    if (aussen > dim.width || aussen > dim.height) {
      throw ArgumentError('Die Magnettasche ist größer als das Schild. '
          'Nimm einen kleineren Magneten oder ein größeres Schild.');
    }
    final x = (dim.width - aussen) / 2;
    final y = (dim.height - aussen) / 2;
    final z = -dim.magnetDepth;
    final h = dim.magnetDepth + _ueberdeckung;
    // Zwei lange Wände oben und unten, zwei kurze dazwischen — so liegt kein
    // Kasten im anderen und die Tasche ist trotzdem ringsum dicht.
    mesh.box(x, y, z, aussen, wand, h);
    mesh.box(x, y + wand + w, z, aussen, wand, h);
    mesh.box(x, y + wand, z, wand, w, h);
    mesh.box(x + wand + w, y + wand, z, wand, w, h);
  }

  /// Eine Klemme, die oben über die Zargenkante greift.
  ///
  /// Die Platte steht an der Zarge, oben geht eine Brücke nach hinten über
  /// die Wand, und dahinter hängt eine Lippe herunter. `clipGap` ist die
  /// Wanddicke der Zarge — ist sie zu klein geraten, klemmt nichts.
  void _klemme(StlMesh mesh, SignDimensions dim) {
    final t = dim.thickness;
    if (dim.clipGap <= 0 || dim.clipLip <= 0) {
      throw ArgumentError('Eine Klemme ohne Maß greift um nichts.');
    }
    if (dim.clipLip + t >= dim.height) {
      throw ArgumentError('Die Lippe der Klemme ist so lang wie das Schild '
          'hoch. Nimm sie kürzer oder das Schild höher.');
    }
    final tiefe = dim.clipGap + t;
    // Die Brücke: oben am Schild, nach hinten über die Wand. Sie reicht ein
    // Stück in die Platte hinein, damit sie nicht nur anliegt.
    mesh.box(0, dim.height - t, -tiefe, dim.width, t, tiefe + _ueberdeckung);
    // Die Lippe: hinter der Wand nach unten, mit demselben Stück Überdeckung
    // zur Brücke hin.
    mesh.box(0, dim.height - t - dim.clipLip, -tiefe, dim.width,
        dim.clipLip + _ueberdeckung, t);
  }

  /// Ein Dateiname, mit dem man die Datei am Rechner wiederfindet.
  static String fileName(SignSpec spec, SignTemplate template) {
    final art = switch (template) {
      SignTemplate.hive => 'Volk',
      SignTemplate.bucket => 'Eimer',
      SignTemplate.stand => 'Stand',
      SignTemplate.place => 'Ort',
      SignTemplate.blank => 'Platzhalter',
    };
    final name = spec.title
        .replaceAll(RegExp(r'[^0-9A-Za-zÄÖÜäöüß#-]+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    return 'Schild-$art-${name.isEmpty ? 'ohne-Namen' : name}';
  }
}
