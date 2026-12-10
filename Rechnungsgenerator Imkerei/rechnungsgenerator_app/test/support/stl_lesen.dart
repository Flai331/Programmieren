import 'dart:math' as math;
import 'dart:typed_data';

/// Eine fertige STL-Datei wieder auseinandernehmen — für die Tests.
///
/// Geprüft wird an der **Datei** und nicht an dem, was die App beim Bauen
/// gedacht hat: Ein Fehler beim Schreiben der Datei fällt sonst durch jedes
/// Netz.
///
/// Steht hier und nicht zweimal in den Testdateien: Dieselbe Rechnung an
/// zwei Stellen läuft auseinander.

/// Alle Punkte der Datei, je Dreieck drei.
List<List<double>> punkte(Uint8List stl) {
  final data = ByteData.view(stl.buffer);
  final n = data.getUint32(80, Endian.little);
  final alle = <List<double>>[];
  for (var t = 0; t < n; t++) {
    final off = 84 + t * 50 + 12;
    for (var i = 0; i < 3; i++) {
      alle.add([
        data.getFloat32(off + i * 12, Endian.little),
        data.getFloat32(off + i * 12 + 4, Endian.little),
        data.getFloat32(off + i * 12 + 8, Endian.little),
      ]);
    }
  }
  return alle;
}

/// Wie viele Dreiecke in der Datei stehen.
int dreiecke(Uint8List stl) =>
    ByteData.view(stl.buffer).getUint32(80, Endian.little);

/// Wie viele gerichtete Kanten keine Gegenkante haben.
///
/// Ein Körper ist dicht, wenn jede Kante genau zweimal vorkommt — einmal in
/// jeder Richtung. Kommt eine nur einmal vor, hat der Körper ein Loch;
/// kommt sie zweimal in derselben Richtung vor, liegen zwei Flächen
/// verkehrt zueinander. Beides macht der Slicer hinterher krumm, und das
/// merkt man erst am Drucker.
int offeneKanten(Uint8List stl) {
  String schluessel(List<double> a, List<double> b) =>
      '${a[0].toStringAsFixed(4)},${a[1].toStringAsFixed(4)},'
      '${a[2].toStringAsFixed(4)}>'
      '${b[0].toStringAsFixed(4)},${b[1].toStringAsFixed(4)},'
      '${b[2].toStringAsFixed(4)}';

  final alle = punkte(stl);
  final kanten = <String, int>{};
  for (var t = 0; t * 3 < alle.length; t++) {
    final p = alle.sublist(t * 3, t * 3 + 3);
    for (var i = 0; i < 3; i++) {
      final k = schluessel(p[i], p[(i + 1) % 3]);
      kanten[k] = (kanten[k] ?? 0) + 1;
    }
  }
  var offen = 0;
  for (final eintrag in kanten.entries) {
    final teile = eintrag.key.split('>');
    final gegen = '${teile[1]}>${teile[0]}';
    if ((kanten[gegen] ?? 0) != eintrag.value) offen++;
  }
  return offen;
}

/// Der Rauminhalt. Bei einem Körper, dessen Flächen nach außen zeigen, ist
/// er positiv; zeigen sie nach innen, ist er negativ — dann wäre das Schild
/// für den Slicer ein Hohlraum.
double volumen(Uint8List stl) {
  final alle = punkte(stl);
  var v = 0.0;
  for (var t = 0; t * 3 < alle.length; t++) {
    final a = alle[t * 3], b = alle[t * 3 + 1], c = alle[t * 3 + 2];
    v += (a[0] * (b[1] * c[2] - b[2] * c[1]) -
            a[1] * (b[0] * c[2] - b[2] * c[0]) +
            a[2] * (b[0] * c[1] - b[1] * c[0])) /
        6;
  }
  return v;
}

/// Die Oberfläche des Körpers, zusammengezählt aus allen Dreiecken.
///
/// Wofür: Ein dichter Körper kann **zu viele** Flächen haben — Wände, die
/// mitten im Material stehen. Dicht ist er trotzdem, der Rauminhalt stimmt
/// auch, und der Slicer zieht an so einer Wand doch eine Naht. Zu viel
/// Fläche fällt nur so auf.
double flaeche(Uint8List stl) {
  final alle = punkte(stl);
  var f = 0.0;
  for (var t = 0; t * 3 < alle.length; t++) {
    final a = alle[t * 3], b = alle[t * 3 + 1], c = alle[t * 3 + 2];
    final ux = b[0] - a[0], uy = b[1] - a[1], uz = b[2] - a[2];
    final vx = c[0] - a[0], vy = c[1] - a[1], vz = c[2] - a[2];
    final nx = uy * vz - uz * vy;
    final ny = uz * vx - ux * vz;
    final nz = ux * vy - uy * vx;
    f += math.sqrt(nx * nx + ny * ny + nz * nz) / 2;
  }
  return f;
}

/// Die Grenzen eines Netzes — nur die Punkte über `abZ`, wenn gesetzt.
///
/// `abZ` ist dafür da, die erhabenen Teile allein zu betrachten: Was über
/// der Platte steht, ist Schrift und QR-Code.
class Grenzen {
  double minX = double.infinity, maxX = -double.infinity;
  double minY = double.infinity, maxY = -double.infinity;
  double minZ = double.infinity, maxZ = -double.infinity;
  int anzahl = 0;

  Grenzen(Uint8List stl, {double? abZ}) {
    for (final p in punkte(stl)) {
      if (abZ != null && p[2] <= abZ) continue;
      anzahl++;
      if (p[0] < minX) minX = p[0];
      if (p[0] > maxX) maxX = p[0];
      if (p[1] < minY) minY = p[1];
      if (p[1] > maxY) maxY = p[1];
      if (p[2] < minZ) minZ = p[2];
      if (p[2] > maxZ) maxZ = p[2];
    }
  }

  double get breite => maxX - minX;
  double get hoehe => maxY - minY;
}
