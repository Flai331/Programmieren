import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:beebrain/models/design_template_model.dart';
import 'package:beebrain/services/design_template_service.dart';

/// Die Design-Vorlagen: der JSON-Rundlauf im Modell und Laden, Speichern und
/// Löschen im Dienst – gegen einen frischen Ordner, nicht gegen das Gerät.
void main() {
  /// Eine Vorlage mit Testwerten; was nicht angegeben ist, bleibt bei der
  /// Vorgabe.
  DesignTemplateModel vorlage({
    String id = 'v1',
    String name = 'Standard',
    String? description,
    String tableHeaderColor = '#123456',
    String headerTextColor = '#ffffff',
    int headerTextSize = 14,
    String? logoUrl,
    String? topHeaderUrl,
    String? layoutJson,
    DateTime? createdAt,
  }) =>
      DesignTemplateModel(
        id: id,
        name: name,
        description: description,
        tableHeaderColor: tableHeaderColor,
        headerTextColor: headerTextColor,
        headerTextSize: headerTextSize,
        logoUrl: logoUrl,
        topHeaderUrl: topHeaderUrl,
        layoutJson: layoutJson,
        createdAt: createdAt ?? DateTime(2026, 3, 14, 9, 26, 53),
      );

  group('DesignTemplateModel: JSON', () {
    test('toJson und fromJson ergeben einen Rundlauf aller Felder', () {
      final original = vorlage(
        description: 'Für Rechnungen',
        logoUrl: 'logo.png',
        topHeaderUrl: 'kopf.png',
        layoutJson: '{"a":1}',
        createdAt: DateTime(2025, 12, 31, 23, 59, 59),
      );

      final zurueck = DesignTemplateModel.fromJson(original.toJson());

      expect(zurueck.id, original.id);
      expect(zurueck.name, original.name);
      expect(zurueck.description, original.description);
      expect(zurueck.tableHeaderColor, original.tableHeaderColor);
      expect(zurueck.headerTextColor, original.headerTextColor);
      expect(zurueck.headerTextSize, original.headerTextSize);
      expect(zurueck.logoUrl, original.logoUrl);
      expect(zurueck.topHeaderUrl, original.topHeaderUrl);
      expect(zurueck.layoutJson, original.layoutJson);
      expect(zurueck.createdAt, original.createdAt);
    });

    test('createdAt übersteht den Rundlauf unverändert', () {
      final original = vorlage(createdAt: DateTime(2024, 2, 29, 12, 0, 1));

      final zurueck = DesignTemplateModel.fromJson(original.toJson());

      expect(zurueck.createdAt, DateTime(2024, 2, 29, 12, 0, 1));
      expect(zurueck.toJson()['createdAt'], original.toJson()['createdAt']);
    });

    test('fehlende Farben und Größe fallen auf die Vorgaben zurück', () {
      final j = <String, dynamic>{
        'id': 'x',
        'name': 'Ohne Vorgaben',
        'createdAt': '2026-01-01T00:00:00.000',
      };

      final t = DesignTemplateModel.fromJson(j);

      expect(t.tableHeaderColor, '#fda085');
      expect(t.headerTextColor, '#000000');
      expect(t.headerTextSize, 20);
    });

    test('fehlende optionale Felder bleiben null', () {
      final j = <String, dynamic>{
        'id': 'x',
        'name': 'Leer',
        'createdAt': '2026-01-01T00:00:00.000',
      };

      final t = DesignTemplateModel.fromJson(j);

      expect(t.description, isNull);
      expect(t.logoUrl, isNull);
      expect(t.topHeaderUrl, isNull);
      expect(t.layoutJson, isNull);
    });

    test('ausdrücklich gesetzte null-Werte bleiben null', () {
      final j = <String, dynamic>{
        'id': 'x',
        'name': 'Null',
        'description': null,
        'logoUrl': null,
        'topHeaderUrl': null,
        'layoutJson': null,
        'createdAt': '2026-01-01T00:00:00.000',
      };

      final t = DesignTemplateModel.fromJson(j);

      expect(t.description, isNull);
      expect(t.logoUrl, isNull);
      expect(t.topHeaderUrl, isNull);
      expect(t.layoutJson, isNull);
    });

    test('null-Werte kommen beim Rundlauf wieder als null heraus', () {
      final original = vorlage();

      final json = DesignTemplateModel.fromJson(original.toJson()).toJson();

      expect(json['description'], isNull);
      expect(json['logoUrl'], isNull);
      expect(json['topHeaderUrl'], isNull);
      expect(json['layoutJson'], isNull);
    });

    test('listToJson und listFromJson behalten Inhalt und Reihenfolge', () {
      final liste = [
        vorlage(id: 'a', name: 'Erste'),
        vorlage(id: 'b', name: 'Zweite', description: 'mit Text'),
        vorlage(id: 'c', name: 'Dritte', layoutJson: '[]'),
      ];

      final zurueck =
          DesignTemplateModel.listFromJson(DesignTemplateModel.listToJson(liste));

      expect(zurueck.map((t) => t.id).toList(), ['a', 'b', 'c']);
      expect(zurueck.map((t) => t.name).toList(),
          ['Erste', 'Zweite', 'Dritte']);
      expect(zurueck[1].description, 'mit Text');
      expect(zurueck[2].layoutJson, '[]');
      for (var i = 0; i < liste.length; i++) {
        expect(zurueck[i].toJson(), liste[i].toJson());
      }
    });

    test('listFromJson über eine leere Liste gibt eine leere Liste', () {
      expect(DesignTemplateModel.listFromJson('[]'), isEmpty);
    });
  });

  group('DesignTemplateService', () {
    late Directory dir;
    final service = DesignTemplateService();

    File datei() => File('${dir.path}/design_templates.json');

    setUp(() {
      dir = Directory.systemTemp.createTempSync('vorlagen');
      DesignTemplateService.baseForTests = dir;
      addTearDown(() {
        DesignTemplateService.baseForTests = null;
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
    });

    group('loadAll', () {
      test('gibt ohne Datei eine leere Liste zurück', () async {
        expect(await service.loadAll(), isEmpty);
      });

      test('gibt über eine leere Datei eine leere Liste zurück', () async {
        datei().writeAsStringSync('');
        expect(await service.loadAll(), isEmpty);
      });

      test('gibt über eine Datei mit nur Leerzeichen eine leere Liste zurück',
          () async {
        datei().writeAsStringSync('   \n  \t ');
        expect(await service.loadAll(), isEmpty);
      });

      test('wirft bei unlesbarem Inhalt nicht, sondern gibt eine leere Liste',
          () async {
        datei().writeAsStringSync('kein json');
        expect(await service.loadAll(), isEmpty);
      });
    });

    group('save', () {
      test('legt die Datei an und loadAll liest die Vorlage zurück', () async {
        expect(datei().existsSync(), isFalse);

        final t = vorlage(id: 'neu', name: 'Frisch', description: 'Probe');
        await service.save(t);

        expect(datei().existsSync(), isTrue);
        final geladen = await service.loadAll();
        expect(geladen, hasLength(1));
        expect(geladen.first.toJson(), t.toJson());
      });

      test('stellt eine neue Vorlage nach vorn (Index 0)', () async {
        await service.save(vorlage(id: 'alt', name: 'Alt'));
        await service.save(vorlage(id: 'neuer', name: 'Neu'));

        final geladen = await service.loadAll();

        expect(geladen.map((t) => t.id).toList(), ['neuer', 'alt']);
      });

      test('ersetzt eine vorhandene Vorlage statt sie zu verdoppeln', () async {
        await service.save(vorlage(id: 'a', name: 'Erste'));
        await service.save(vorlage(id: 'b', name: 'Zweite'));
        await service.save(vorlage(id: 'c', name: 'Dritte'));

        await service.save(vorlage(id: 'b', name: 'Umbenannt'));

        final geladen = await service.loadAll();
        expect(geladen, hasLength(3));
        expect(geladen.map((t) => t.id).toList(), ['c', 'b', 'a']);
        expect(geladen[1].name, 'Umbenannt');
      });

      test('ersetzt an Ort und Stelle, auch wenn die Vorlage ganz vorn steht',
          () async {
        await service.save(vorlage(id: 'a', name: 'Erste'));
        await service.save(vorlage(id: 'b', name: 'Zweite'));

        await service.save(vorlage(id: 'b', name: 'Zweite neu'));

        final geladen = await service.loadAll();
        expect(geladen.map((t) => t.id).toList(), ['b', 'a']);
        expect(geladen.first.name, 'Zweite neu');
      });
    });

    group('delete', () {
      test('nimmt genau eine Vorlage weg, die anderen bleiben in Reihenfolge',
          () async {
        await service.save(vorlage(id: 'a', name: 'Erste'));
        await service.save(vorlage(id: 'b', name: 'Zweite'));
        await service.save(vorlage(id: 'c', name: 'Dritte'));
        // Reihenfolge jetzt: c, b, a

        await service.delete('b');

        final geladen = await service.loadAll();
        expect(geladen.map((t) => t.id).toList(), ['c', 'a']);
      });

      test('ändert nichts bei einer unbekannten Kennung', () async {
        await service.save(vorlage(id: 'a', name: 'Erste'));
        await service.save(vorlage(id: 'b', name: 'Zweite'));
        final vorher = (await service.loadAll())
            .map((t) => t.toJson())
            .toList();

        await service.delete('gibt-es-nicht');

        final nachher = (await service.loadAll())
            .map((t) => t.toJson())
            .toList();
        expect(nachher, vorher);
      });
    });
  });
}
