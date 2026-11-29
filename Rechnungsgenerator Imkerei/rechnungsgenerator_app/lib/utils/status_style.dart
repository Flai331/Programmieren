import 'package:flutter/material.dart';

/// Die Farbe eines Dokumentstands – eine Quelle für Liste und Dashboard.
///
/// Die Beschriftung desselben Stands steht in `InvoiceModel.statusLabel`.
/// Beides stand vorher zweimal im Code und war schon auseinandergelaufen:
/// derselbe Stand hieß an einer Stelle „Versendet", an der anderen
/// „Versandt".
class StatusStyle {
  static Color color(String status) => switch (status) {
        // Erledigt: bezahlt, angenommen, geliefert.
        'paid' || 'accepted' || 'delivered' => const Color(0xFF22c55e),
        // Unterwegs: gestellt, versendet, abgefüllt und bereit.
        'sent' || 'ready' => const Color(0xFFf59e0b),
        'rejected' => const Color(0xFFff6b7a),
        // Entwurf, offen, und alles, was wir nicht kennen.
        _ => const Color(0xFF8a8a94),
      };
}
