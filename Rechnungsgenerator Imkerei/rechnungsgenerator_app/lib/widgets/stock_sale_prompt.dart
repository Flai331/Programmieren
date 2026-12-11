import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/stock_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';

/// Nach dem Speichern anbieten, die verkauften Gläser abzubuchen.
///
/// Ein Angebot, nie automatisch: Rechnungsposten sind Freitext, und die
/// Zuordnung über den Namen ist ein Vorschlag. Stillschweigend Bestand
/// abzubuchen würde überraschen – und wäre bei einem Fehltreffer falsch.
///
/// Angebote und Bestellungen bleiben außen vor: Ein Angebot ist kein Verkauf.
///
/// Stand bisher privat im Rechnungs-Editor. Die Schnellrechnung legt dieselbe
/// Rechnung an und muss dasselbe anbieten – ein zweiter Dialog mit derselben
/// Aufgabe würde beim ersten Anfassen auseinanderlaufen.
Future<void> offerStockSale({
  required BuildContext context,
  required InvoiceModel invoice,
  required List<InvoiceItemModel> items,
}) async {
  if (!invoice.isInvoice) return;

  final vorschlag = await StockService().suggestSale(
    invoiceId: invoice.id,
    items: items,
  );
  if (vorschlag == null || !context.mounted) return;

  // Vorauswahl: alle gefundenen Zeilen. Abwählen ist möglich, denn ein
  // Namenstreffer muss nicht bedeuten, dass es derselbe Posten ist.
  final gewaehlt = {for (final z in vorschlag.lines) z.line.id: true};

  final ja = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(
          vorschlag.alreadyBooked
              ? 'Lagerbuchung nachziehen?'
              : 'Aus dem Lager abbuchen?',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                vorschlag.alreadyBooked
                    ? 'Diese Rechnung ist schon gebucht, aber mit anderen '
                          'Mengen. Soll die Buchung der Rechnung folgen?'
                    : 'Diese Posten der Rechnung passen zu Lagerposten. '
                          'Abbuchen?',
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              for (final z in vorschlag.lines)
                CheckboxListTile(
                  value: gewaehlt[z.line.id] ?? false,
                  onChanged: (v) =>
                      setLocal(() => gewaehlt[z.line.id] = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    z.balance.name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${AppUtils.formatQuantity(z.quantity, z.balance.unit)} '
                    'von ${z.balance.quantityLabel}'
                    '${z.exceedsStock ? ' · mehr als vorhanden' : ''}',
                    style: TextStyle(
                      fontSize: 10,
                      color: z.exceedsStock
                          ? const Color(0xFFff6b7a)
                          : const Color(0xFF8a8a94),
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              const Text(
                'Die Zuordnung geht über den Namen des Postens. Passt sie '
                'nicht, Haken weg.',
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xFF8a8a94),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Nicht buchen'),
          ),
          ElevatedButton(
            onPressed: gewaehlt.values.any((v) => v)
                ? () => Navigator.pop(ctx, true)
                : null,
            child: Text(vorschlag.alreadyBooked ? 'Nachziehen' : 'Buchen'),
          ),
        ],
      ),
    ),
  );
  if (ja != true) return;

  final zeilen = vorschlag.lines
      .where((z) => gewaehlt[z.line.id] == true)
      .toList(growable: false);
  if (zeilen.isEmpty) return;

  try {
    await StockService().bookSale(
      invoiceId: invoice.id,
      lines: zeilen,
      date: invoice.date,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('✓ ${zeilen.length} Posten abgebucht')),
    );
  } catch (e) {
    FeedbackService.logError(e.toString(), context: 'offerStockSale');
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Lagerbuchung fehlgeschlagen: $e')),
    );
  }
}
