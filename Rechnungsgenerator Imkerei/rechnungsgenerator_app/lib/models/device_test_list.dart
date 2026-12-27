/// Die Prüfliste für den Gerätetest, wie sie in `assets/pruefliste.json`
/// steht.
class DeviceTestList {
  final int build;
  final List<DeviceTestSection> sections;

  const DeviceTestList({required this.build, required this.sections});

  /// Alle Zeilen über alle Abschnitte.
  Iterable<DeviceTestLine> get lines => sections.expand((s) => s.lines);

  factory DeviceTestList.fromJson(Map<String, dynamic> j) => DeviceTestList(
        build: j['build'] as int,
        sections: [
          for (final a in j['abschnitte'] as List)
            DeviceTestSection.fromJson(a as Map<String, dynamic>),
        ],
      );
}

/// Ein Abschnitt mit dem Bildschirm, auf dem er geprüft wird.
class DeviceTestSection {
  final String title;

  /// Schlüssel aus `ScreenRegistry`; leer heißt: kein Bildschirm.
  final String screen;
  final List<DeviceTestLine> lines;

  const DeviceTestSection({
    required this.title,
    required this.screen,
    required this.lines,
  });

  factory DeviceTestSection.fromJson(Map<String, dynamic> j) =>
      DeviceTestSection(
        title: j['titel'] as String,
        screen: (j['bildschirm'] as String?) ?? '',
        lines: [
          for (final z in j['zeilen'] as List)
            DeviceTestLine.fromJson(z as Map<String, dynamic>),
        ],
      );
}

/// Eine Prüfzeile: was man tut und was dann dastehen muss.
class DeviceTestLine {
  final String number;
  final bool star;
  final String action;
  final String expected;

  const DeviceTestLine({
    required this.number,
    required this.star,
    required this.action,
    required this.expected,
  });

  factory DeviceTestLine.fromJson(Map<String, dynamic> j) => DeviceTestLine(
        number: j['nr'] as String,
        star: (j['stern'] as bool?) ?? false,
        action: (j['tun'] as String?) ?? '',
        expected: (j['soll'] as String?) ?? '',
      );
}
