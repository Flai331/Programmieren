import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../utils/feedback_service.dart';
import 'database_service.dart';
import 'quick_invoice_service.dart';

/// Ein Tipp auf einen Schnellknopf, der auf die App wartet.
class HomeWidgetTap {
  final String customerId;
  final String itemKey;
  final double quantity;

  const HomeWidgetTap({
    required this.customerId,
    required this.itemKey,
    required this.quantity,
  });

  /// Aus dem, was Android herübergibt. Fehlt etwas, kommt `null` zurück:
  /// lieber nichts öffnen als die Schnellrechnung mit halben Angaben.
  static HomeWidgetTap? fromMap(Map<Object?, Object?>? daten) {
    if (daten == null) return null;
    final kunde = daten['customerId'];
    final posten = daten['itemKey'];
    if (kunde is! String || kunde.isEmpty) return null;
    if (posten is! String || posten.isEmpty) return null;
    final menge = daten['quantity'];
    return HomeWidgetTap(
      customerId: kunde,
      itemKey: posten,
      quantity: menge is num && menge > 0 ? menge.toDouble() : 1,
    );
  }
}

/// Das Widget auf dem Startbildschirm des Handys.
///
/// Es zeigt, was offen ist, und hat bis zu vier Schnellknöpfe. Android malt
/// es, auch wenn die App nicht läuft – siehe
/// `android/app/src/main/kotlin/com/klaasotte/beebrain/HomeWidget.kt`.
///
/// Darum legt die App die Zahlen ab, sobald sich an den Belegen etwas
/// ändert. Die Ablage ist eine Kopie zum Anzeigen: Gerechnet wird aus
/// `invoices`, hier wie auf dem Start-Bildschirm.
///
/// **Ein Tipp auf einen Knopf verschickt nichts.** Er öffnet die
/// Schnellrechnung mit dem Kunden und dem Posten schon darauf; angelegt wird
/// die Rechnung erst, wenn der Imker sie dort anlegt.
class HomeWidgetService {
  static const MethodChannel _kanal = MethodChannel('beebrain/widget');

  /// Zum Prüfen herausziehbar: im Betrieb geht alles über den Kanal.
  @visibleForTesting
  static Future<void> Function(String zustand)? pushFn;

  /// Dito für den wartenden Tipp.
  @visibleForTesting
  static Future<Map<Object?, Object?>?> Function()? takeTapFn;

  /// Rechnet die Zahlen aus und legt sie für Android ab.
  ///
  /// Schlägt das fehl, bleibt es bei einer Zeile im Protokoll: Ein Widget,
  /// das nicht aktuell ist, darf keine Arbeit in der App abbrechen.
  static Future<void> refresh({DatabaseService? db}) async {
    final datenbank = db ?? DatabaseService();
    try {
      final belege = await datenbank.getAllInvoices();
      final posten = await datenbank.getAllInvoiceItems();
      final kunden = await datenbank.getAllCustomers();
      final namen = {for (final k in kunden) k.id: k.name};
      final zustand = HomeWidgetState.build(
        invoices: belege,
        customerNames: namen,
        buttons: QuickInvoiceService.suggestPairs(
          invoices: belege,
          items: posten,
          customerNames: namen,
        ),
      );
      await _push(jsonEncode(zustand.toMap()));
    } catch (fehler) {
      FeedbackService.logError('Widget konnte nicht aufgefrischt werden',
          context: '$fehler');
    }
  }

  static Future<void> _push(String zustand) async {
    final eigene = pushFn;
    if (eigene != null) return eigene(zustand);
    await _kanal.invokeMethod<void>('update', {'state': zustand});
  }

  /// Holt den Tipp ab, der auf dem Startbildschirm gemacht wurde – und
  /// nimmt ihn dabei weg.
  ///
  /// Weggenommen, damit derselbe Tipp nicht bei jedem Wechsel in den
  /// Vordergrund noch einmal eine Schnellrechnung aufmacht.
  static Future<HomeWidgetTap?> takeTap() async {
    try {
      final eigene = takeTapFn;
      final daten = eigene != null
          ? await eigene()
          : await _kanal.invokeMethod<Map<Object?, Object?>>('takeTap');
      return HomeWidgetTap.fromMap(daten);
    } catch (fehler) {
      FeedbackService.logError('Widget-Tipp konnte nicht gelesen werden',
          context: '$fehler');
      return null;
    }
  }
}
