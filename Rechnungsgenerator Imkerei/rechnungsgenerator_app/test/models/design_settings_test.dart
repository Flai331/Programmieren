import 'package:flutter_test/flutter_test.dart';
import 'package:beebrain/models/design_settings_model.dart';

/// Ein Modell, in dem jedes Feld belegt ist.
DesignSettingsModel vollesModell() {
  return DesignSettingsModel(
    id: 'ds-001',
    companyId: 'company-001',
    headerTextColor: '#123456',
    headerTextSize: 18,
    logoUrl: 'https://res.cloudinary.com/demo/logo.png',
    topHeaderUrl: 'https://res.cloudinary.com/demo/kopf.png',
    logoX: 12.5,
    logoY: 33.25,
    logoWidth: 80.0,
    logoHeight: 40.0,
    headerX: 0.0,
    headerY: 5.5,
    headerWidth: 190.0,
    headerHeight: 25.0,
    logoFlipH: true,
    logoFlipV: false,
    headerFlipH: false,
    headerFlipV: true,
    tableHeaderColor: '#abcdef',
    layoutJson:
        '{"logo": {"x": 12.5, "y": 33.25, "w": 80, "h": 40, "fh": true, "fv": false}}',
    createdAt: DateTime.utc(2026, 3, 14, 9, 26, 53, 589),
    updatedAt: DateTime.utc(2026, 4, 1, 17, 5, 0),
  );
}

/// Nur Pflichtfelder: alle optionalen Felder bleiben leer oder auf Vorgabe.
DesignSettingsModel minimalesModell({DateTime? updatedAt}) {
  return DesignSettingsModel(
    id: 'ds-002',
    companyId: 'company-001',
    createdAt: DateTime.utc(2026, 3, 14, 9, 26, 53, 589),
    updatedAt: updatedAt,
  );
}

/// Liest das volle Modell, nachdem eine Spalte auf [wert] gesetzt wurde.
DesignSettingsModel mitFeld(String spalte, Object? wert) {
  final map = vollesModell().toMap()..[spalte] = wert;
  return DesignSettingsModel.fromMap(map);
}

/// Liest das volle Modell, nachdem eine Spalte ganz entfernt wurde.
DesignSettingsModel ohneFeld(String spalte) {
  final map = vollesModell().toMap()..remove(spalte);
  return DesignSettingsModel.fromMap(map);
}

final Map<String, bool Function(DesignSettingsModel)> flaggen = {
  'logo_flip_h': (m) => m.logoFlipH,
  'logo_flip_v': (m) => m.logoFlipV,
  'header_flip_h': (m) => m.headerFlipH,
  'header_flip_v': (m) => m.headerFlipV,
};

void main() {
  group('DesignSettingsModel – Hin und zurück', () {
    test('ein voll besetztes Modell kommt nach toMap und fromMap unverändert zurück', () {
      final original = vollesModell();
      final zurueck = DesignSettingsModel.fromMap(original.toMap());

      expect(zurueck.id, original.id);
      expect(zurueck.companyId, original.companyId);
      expect(zurueck.headerTextColor, original.headerTextColor);
      expect(zurueck.headerTextSize, original.headerTextSize);
      expect(zurueck.logoUrl, original.logoUrl);
      expect(zurueck.topHeaderUrl, original.topHeaderUrl);
      expect(zurueck.logoX, original.logoX);
      expect(zurueck.logoY, original.logoY);
      expect(zurueck.logoWidth, original.logoWidth);
      expect(zurueck.logoHeight, original.logoHeight);
      expect(zurueck.headerX, original.headerX);
      expect(zurueck.headerY, original.headerY);
      expect(zurueck.headerWidth, original.headerWidth);
      expect(zurueck.headerHeight, original.headerHeight);
      expect(zurueck.logoFlipH, original.logoFlipH);
      expect(zurueck.logoFlipV, original.logoFlipV);
      expect(zurueck.headerFlipH, original.headerFlipH);
      expect(zurueck.headerFlipV, original.headerFlipV);
      expect(zurueck.tableHeaderColor, original.tableHeaderColor);
      expect(zurueck.layoutJson, original.layoutJson);
      expect(zurueck.createdAt, original.createdAt);
      expect(zurueck.updatedAt, original.updatedAt);
    });

    test('nur Pflichtfelder überstehen hin und zurück mit ihren Vorgaben', () {
      final original = minimalesModell();
      final zurueck = DesignSettingsModel.fromMap(original.toMap());

      expect(zurueck.id, original.id);
      expect(zurueck.companyId, original.companyId);
      expect(zurueck.createdAt, original.createdAt);
      expect(zurueck.headerTextColor, '#000000');
      expect(zurueck.headerTextSize, 16);
      expect(zurueck.tableHeaderColor, '#fda085');
    });
  });

  group('DesignSettingsModel – Wahrheitswerte schreiben', () {
    test('Spiegel-Flaggen werden als int geschrieben, nie als bool', () {
      final map = vollesModell().toMap();

      for (final spalte in flaggen.keys) {
        expect(map[spalte], isA<int>(),
            reason: '$spalte muss als int in der Map stehen, sonst bricht sqflite ab');
      }
    });

    test('wahre Spiegel-Flaggen werden zu 1', () {
      final map = minimalesModell().copyWith(
        logoFlipH: true,
        logoFlipV: true,
        headerFlipH: true,
        headerFlipV: true,
      ).toMap();

      expect(map['logo_flip_h'], 1);
      expect(map['logo_flip_v'], 1);
      expect(map['header_flip_h'], 1);
      expect(map['header_flip_v'], 1);
    });

    test('unwahre Spiegel-Flaggen werden zu 0', () {
      final map = minimalesModell().toMap();

      expect(map['logo_flip_h'], 0);
      expect(map['logo_flip_v'], 0);
      expect(map['header_flip_h'], 0);
      expect(map['header_flip_v'], 0);
    });
  });

  group('DesignSettingsModel – Wahrheitswerte lesen', () {
    test('Spiegel-Flaggen mit 1 oder 0 lesen', () {
      for (final e in flaggen.entries) {
        expect(e.value(mitFeld(e.key, 1)), isTrue,
            reason: '${e.key}: 1 aus SQLite ist wahr');
        expect(e.value(mitFeld(e.key, 0)), isFalse,
            reason: '${e.key}: 0 aus SQLite ist unwahr');
      }
    });

    test('Spiegel-Flaggen mit Text \'1\' oder \'true\' lesen', () {
      for (final e in flaggen.entries) {
        expect(e.value(mitFeld(e.key, '1')), isTrue,
            reason: '${e.key}: Text \'1\' gilt als wahr');
        expect(e.value(mitFeld(e.key, 'true')), isTrue,
            reason: '${e.key}: Text \'true\' gilt als wahr');
      }
    });

    test('Spiegel-Flaggen mit Text \'0\' lesen', () {
      for (final e in flaggen.entries) {
        expect(e.value(mitFeld(e.key, '0')), isFalse,
            reason: '${e.key}: Text \'0\' gilt als unwahr');
      }
    });

    test('ein leerer Wert in der Flagge gilt als aus', () {
      for (final e in flaggen.entries) {
        expect(e.value(mitFeld(e.key, null)), isFalse,
            reason: '${e.key}: null in der Spalte zählt als aus');
      }
    });

    test('eine fehlende Flaggen-Spalte gilt als aus', () {
      for (final e in flaggen.entries) {
        expect(e.value(ohneFeld(e.key)), isFalse,
            reason: '${e.key}: fehlt die Spalte, gilt die Flagge als aus');
      }
    });
  });

  group('DesignSettingsModel – Vorgaben beim Lesen', () {
    test('ohne Farbe im Kopf steht Schwarz da', () {
      expect(ohneFeld('header_text_color').headerTextColor, '#000000');
    });

    test('ein ausdrückliches null bei der Kopffarbe ergibt Schwarz', () {
      expect(mitFeld('header_text_color', null).headerTextColor, '#000000');
    });

    test('ohne Schriftgröße im Kopf steht 16 da', () {
      expect(ohneFeld('header_text_size').headerTextSize, 16);
    });

    test('ein ausdrückliches null bei der Schriftgröße ergibt 16', () {
      expect(mitFeld('header_text_size', null).headerTextSize, 16);
    });

    test('ohne Tabellenkopf-Farbe steht #fda085 da', () {
      expect(ohneFeld('table_header_color').tableHeaderColor, '#fda085');
    });

    test('ein ausdrückliches null bei der Tabellenkopf-Farbe ergibt #fda085', () {
      expect(mitFeld('table_header_color', null).tableHeaderColor, '#fda085');
    });
  });

  group('DesignSettingsModel – Zahlen aus der Datenbank', () {
    test('eine ganze Zahl in einer Positions-Spalte wird zu double', () {
      final m = mitFeld('logo_x', 12);

      expect(m.logoX, 12.0);
      expect(m.logoX, isA<double>(),
          reason: 'SQLite kann für eine REAL-Spalte ein int liefern');
    });

    test('ganze Zahlen in allen Positions-Spalten werden zu double', () {
      final map = vollesModell().toMap()
        ..addAll({
          'logo_x': 1,
          'logo_y': 2,
          'logo_width': 3,
          'logo_height': 4,
          'header_x': 5,
          'header_y': 6,
          'header_width': 7,
          'header_height': 8,
        });
      final m = DesignSettingsModel.fromMap(map);

      expect(m.logoX, isA<double>());
      expect(m.logoY, isA<double>());
      expect(m.logoWidth, isA<double>());
      expect(m.logoHeight, isA<double>());
      expect(m.headerX, isA<double>());
      expect(m.headerY, isA<double>());
      expect(m.headerWidth, isA<double>());
      expect(m.headerHeight, isA<double>());
      expect(m.logoX, 1.0);
      expect(m.headerHeight, 8.0);
    });
  });

  group('DesignSettingsModel – Leere Felder bleiben leer', () {
    test('leere Bild-URLs, Layout und Positionen bleiben nach toMap null', () {
      final map = minimalesModell().toMap();

      expect(map['logo_url'], isNull);
      expect(map['top_header_url'], isNull);
      expect(map['layout_json'], isNull);
      expect(map['logo_x'], isNull, reason: 'eine leere Position ist null, nicht 0');
      expect(map['logo_y'], isNull);
      expect(map['logo_width'], isNull);
      expect(map['logo_height'], isNull);
      expect(map['header_x'], isNull);
      expect(map['header_y'], isNull);
      expect(map['header_width'], isNull);
      expect(map['header_height'], isNull);
    });

    test('leere Felder bleiben nach fromMap null und werden nicht zu 0', () {
      final zurueck = DesignSettingsModel.fromMap(minimalesModell().toMap());

      expect(zurueck.logoUrl, isNull);
      expect(zurueck.topHeaderUrl, isNull);
      expect(zurueck.layoutJson, isNull);
      expect(zurueck.logoX, isNull, reason: 'null bleibt null, auch bei Zahlen');
      expect(zurueck.logoY, isNull);
      expect(zurueck.logoWidth, isNull);
      expect(zurueck.logoHeight, isNull);
      expect(zurueck.headerX, isNull);
      expect(zurueck.headerY, isNull);
      expect(zurueck.headerWidth, isNull);
      expect(zurueck.headerHeight, isNull);
    });
  });

  group('DesignSettingsModel – copyWith', () {
    test('ein geändertes Feld ändert nur dieses, alle anderen bleiben', () {
      final original = vollesModell();
      final geaendert = original.copyWith(headerTextSize: 20);

      expect(geaendert.headerTextSize, 20);
      final erwartet = original.toMap()..['header_text_size'] = 20;
      expect(geaendert.toMap(), erwartet,
          reason: 'nur header_text_size darf sich ändern');
    });

    test('ein geänderter Wahrheitswert ändert nur diese Flagge', () {
      final original = vollesModell();
      final geaendert = original.copyWith(logoFlipH: false);

      expect(geaendert.logoFlipH, isFalse);
      final erwartet = original.toMap()..['logo_flip_h'] = 0;
      expect(geaendert.toMap(), erwartet);
    });

    test('copyWith ohne Angabe ergibt ein gleichwertiges Modell', () {
      final original = vollesModell();
      final kopie = original.copyWith();

      expect(kopie.toMap(), original.toMap());
    });
  });

  group('DesignSettingsModel – updatedAt', () {
    test('ohne updatedAt steht in der Map null', () {
      final map = minimalesModell().toMap();

      expect(map['updated_at'], isNull);
      expect(DesignSettingsModel.fromMap(map).updatedAt, isNull);
    });

    test('ein gesetztes updatedAt steht als ISO-Text in der Map', () {
      final zeit = DateTime.utc(2026, 4, 1, 17, 5, 0);
      final map = minimalesModell(updatedAt: zeit).toMap();

      expect(map['updated_at'], zeit.toIso8601String());
    });

    test('ein gesetztes updatedAt wird von fromMap wieder gelesen', () {
      final zeit = DateTime.utc(2026, 4, 1, 17, 5, 0);
      final map = minimalesModell(updatedAt: zeit).toMap();

      expect(DesignSettingsModel.fromMap(map).updatedAt, zeit);
    });
  });

  group('DesignSettingsModel – ein Feld wieder leeren', () {
    // `copyWith` kann über das Feld selbst nichts auf null setzen: null
    // heißt dort „unverändert". Für „Logo abnehmen", „Kopfbild abnehmen"
    // und „Layout zurücksetzen" braucht es darum je einen Schalter.
    test('clearLogo nimmt das Logo weg und lässt das Kopfbild stehen', () {
      final ohne = vollesModell().copyWith(clearLogo: true);

      expect(ohne.logoUrl, isNull);
      expect(
        ohne.topHeaderUrl,
        vollesModell().topHeaderUrl,
        reason: 'abgenommen wird genau eines der beiden Bilder',
      );
    });

    test('clearHeader nimmt das Kopfbild weg und lässt das Logo stehen', () {
      final ohne = vollesModell().copyWith(clearHeader: true);

      expect(ohne.topHeaderUrl, isNull);
      expect(ohne.logoUrl, vollesModell().logoUrl);
    });

    test('clearLayout räumt nur das Layout', () {
      final ohne = vollesModell().copyWith(clearLayout: true);

      expect(ohne.layoutJson, isNull);
      expect(ohne.logoUrl, vollesModell().logoUrl);
      expect(ohne.topHeaderUrl, vollesModell().topHeaderUrl);
      expect(
        ohne.logoX,
        vollesModell().logoX,
        reason: 'die Lage der einzelnen Felder bleibt, nur das freie '
            'Layout geht weg',
      );
    });

    test('ohne Schalter bleibt jedes Bild stehen', () {
      final kopie = vollesModell().copyWith(updatedAt: DateTime(2026, 5, 1));

      expect(kopie.logoUrl, vollesModell().logoUrl);
      expect(kopie.topHeaderUrl, vollesModell().topHeaderUrl);
      expect(kopie.layoutJson, vollesModell().layoutJson);
    });

    test('ein abgenommenes Logo steht auch in der Map als null', () {
      // Sonst stünde die alte Datei beim nächsten Lesen wieder da.
      final map = vollesModell().copyWith(clearLogo: true).toMap();

      expect(map['logo_url'], isNull);
      expect(DesignSettingsModel.fromMap(map).logoUrl, isNull);
    });
  });
}
