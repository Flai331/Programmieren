import 'package:flutter/material.dart';

/// Zeigt einen Dialog und gibt dessen Textfeld-Verwalter wieder frei,
/// sobald er wirklich aus dem Baum ist.
///
/// Ein `TextEditingController`, der angelegt und nie freigegeben wird,
/// bleibt liegen, solange die App läuft. Bei einem Dialog, den man an
/// einem Arbeitstag fünfzig Mal öffnet, sind das fünfzig.
///
/// Gleich nach `await showDialog` freizugeben geht dafür **nicht**: Das
/// `await` kehrt zurück, sobald der Dialog geschlossen wird, aber die
/// Route steckt dann noch in der Ausblendanimation und hängt mitsamt
/// Textfeld im Baum. Baut es in diesen Millisekunden neu, greift es auf
/// einen bereits freigegebenen Verwalter zu, und die App bricht ab mit
/// „A TextEditingController was used after being disposed".
///
/// Darum gibt sie ein Wächter-Widget frei, das mit dem Dialog stirbt.
/// Der aufrufende Code legt die Verwalter wie bisher vor dem Dialog an
/// und liest sie gleich nach dem `await` aus — dann leben sie noch.
///
/// ```dart
/// final feld = TextEditingController(text: _kopfzeile);
/// final neu = await showFieldDialog<String>(
///   context: context,
///   fields: [feld],
///   builder: (ctx) => AlertDialog(...),
/// );
/// ```
///
/// Wer die Verwalter als Feld in einem eigenen `StatefulWidget` hält und
/// dort in `dispose()` freigibt, braucht sie nicht — das ist derselbe
/// Weg, nur von Hand.
Future<T?> showFieldDialog<T>({
  required BuildContext context,
  required List<TextEditingController> fields,
  required WidgetBuilder builder,
}) {
  return showDialog<T>(
    context: context,
    builder: (ctx) => _FieldGuard(
      fields: fields,
      child: Builder(builder: builder),
    ),
  );
}

/// Hält nichts und zeigt nichts — gibt nur frei, was ihm anvertraut ist,
/// wenn es aus dem Baum fliegt.
class _FieldGuard extends StatefulWidget {
  final List<TextEditingController> fields;
  final Widget child;

  const _FieldGuard({required this.fields, required this.child});

  @override
  State<_FieldGuard> createState() => _FieldGuardState();
}

class _FieldGuardState extends State<_FieldGuard> {
  @override
  void dispose() {
    for (final feld in widget.fields) {
      feld.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
