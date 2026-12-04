import 'package:flutter/material.dart';

import '../models/models.dart';
import '../screens/booking_rules_screen.dart';
import '../screens/stock_item_screen.dart';
import '../services/booking_service.dart';
import '../services/database_service.dart';
import '../services/honey_service.dart';
import '../services/warmer_alarms.dart';
import '../utils/app_utils.dart';

const _peach = Color(0xFFfda085);
const _muted = Color(0xFF8a8a94);
const _green = Color(0xFF22c55e);
const _red = Color(0xFFff6b7a);

/// Was eine Abfüllung hinterlassen hat – und der Satz dazu.
///
/// Gerechnet wird hier nichts: [plan] und [bookings] sind genau die Zahlen,
/// die im Dialog standen und gebucht wurden.
class BottlingOutcome {
  final BottlingPlan plan;

  /// Die Liste, die gebucht wurde – dieselbe, die im Dialog stand.
  final List<PlannedBooking> bookings;

  /// Wurde der Eimer dabei leer gebucht?
  final bool emptied;

  const BottlingOutcome({
    required this.plan,
    required this.bookings,
    required this.emptied,
  });

  /// Wie viele Abgänge gebucht wurden – Leergut, Etiketten, Verschlüsse.
  int get bookedOut =>
      bookings.where((b) => b.isBookable && !b.isInbound).length;

  /// Wie viele Zeilen keinen Posten hatten und darum nicht gebucht wurden.
  ///
  /// Gezählt wird der **fehlende Posten** und nicht jede Zeile, die nicht
  /// gebucht wird: Bei weniger als einem Glas steht an jeder Zeile eine
  /// Menge von null, und „drei ohne Posten" wäre dann einfach nicht wahr.
  int get withoutItem => bookings.where((b) => b.item == null).length;

  /// Der Satz, der nach dem Buchen dasteht.
  ///
  /// Steht hier und nicht beim Aufrufer: sonst sagte der Abfüllplatz etwas
  /// anderes als der Eimer, obwohl dasselbe gebucht wurde.
  String get sentence {
    // Unter einem Glas: die Menge ist aus dem Eimer heraus, in Gläsern
    // steht nichts. „0 Gläser im Lager" allein verschwiege das Erste – und
    // das ist die Zahl, die am Eimer fehlt.
    final kopf = plan.jars > 0
        ? '✓ ${plan.jars} Gläser im Lager'
        : '✓ ${AppUtils.formatNumber(plan.kg)} kg heraus, kein volles Glas';
    return '$kopf'
        '${bookedOut > 0 ? ' · $bookedOut Abgänge gebucht' : ''}'
        '${withoutItem > 0 ? ' · $withoutItem ohne Posten' : ''}'
        '${emptied ? ' · Eimer leer' : ''}';
  }
}

/// Warum aus diesem Eimer nicht abgefüllt werden kann – `null` heißt: es geht.
///
/// Der Satz ist der, der dem Imker gezeigt wird. Eine Stelle für beide Wege:
/// die Kamera-Lesung kommt auch bei einem Eimer an, der neben der Kette
/// steht, und dann soll überall dasselbe dastehen.
String? bottlingBlocked(HoneyBucketStatus stand) {
  if (stand.currentKg <= 0) return 'Der Eimer ist leer';
  if (stand.bucket.isAside) {
    return '${stand.bucket.stateLabel}: dieser Honig geht nicht in Gläser. '
        'Buche eine Entnahme, oder stelle ihn zurück in die Kette.';
  }
  return null;
}

/// Abfüllen: fragen, buchen, den Satz zurückgeben.
///
/// `null` heißt: nichts gebucht – abgebrochen, oder gar nicht erst gefragt.
/// Sonst steht die Buchung schon in der Datenbank, und
/// [BottlingOutcome.sentence] sagt, was geschehen ist. Fehler beim Buchen
/// kommen als Ausnahme heraus; wer fragt, zeigt sie an.
///
/// **Die Abweisung steht hier und nicht beim Aufrufer:** Aus einem leeren
/// Eimer und aus Honig neben der Kette wird nicht abgefüllt, und der Satz
/// dazu kommt aus [bottlingBlocked]. Eine Prüfung je Weg wäre dieselbe
/// Regel zweimal – und der Weg, der sie vergisst, bucht 0 kg in Gläser.
Future<BottlingOutcome?> askForBottling(
  BuildContext context, {
  required HoneyBucketStatus stand,
  DatabaseService? db,
  HoneyService? honey,
}) async {
  final grund = bottlingBlocked(stand);
  if (grund != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(grund)));
    return null;
  }
  final datenbank = db ?? DatabaseService();
  final dienst = honey ?? HoneyService();
  final bucket = stand.bucket;
  final rest = stand.currentKg;

  // Gewählt wird die **Glasgröße**, nicht der Posten: welches Glas es ist,
  // folgt aus der Sorte des Eimers. So kann ein Eimer Sommerblüte nicht
  // mehr in den Raps-Posten laufen.
  var posten = await datenbank.getAllStockItems();
  var regeln = await datenbank.getBookingRules(BookingActions.bottling);
  if (!context.mounted) return null;

  final groessen = _angeboteneGroessen(posten, regeln);
  var groesse = _vorauswahlGroesse(bucket, posten, regeln, groessen);

  final kgCtrl = TextEditingController(text: AppUtils.formatNumber(rest));
  final glaeserCtrl = TextEditingController();
  var datum = DateTime.now();
  // Welche Seite hat der Nutzer zuletzt angefasst? Die andere wird
  // gerechnet, damit keine Eingabe unter den Händen wegspringt.
  var letzteEingabe = 'kg';
  // Antworten auf Rückfragen des Dialogs: Zeilenkennung → Posten-Id.
  final gewaehlt = <String, String>{};
  // Der Haken „Eimer ist leer". `null` heißt „noch nicht angefasst" – dann
  // entscheidet die Restmenge, ob er vorbelegt ist. Sobald der Imker ihn
  // setzt oder wegnimmt, bleibt seine Wahl stehen, auch wenn sich die
  // Zahlen danach noch ändern: ein Haken, der unter den Händen wegspringt,
  // ist schlimmer als einer, der einmal zu oft nachgesehen werden muss.
  bool? leerHandisch;

  BottlingPlan planen() {
    final kg = AppUtils.parseNumber(kgCtrl.text);
    final anzahl = int.tryParse(glaeserCtrl.text.trim());
    if (letzteEingabe == 'glaeser' && anzahl != null) {
      return HoneyService.planBottling(jarSizeG: groesse, jars: anzahl);
    }
    return HoneyService.planBottling(jarSizeG: groesse, kg: kg);
  }

  /// Wird der Eimer mit dieser Abfüllung leer gebucht?
  ///
  /// Eine Quelle für den Haken im Dialog und für die Buchung danach –
  /// sonst könnte der Haken etwas anderes zeigen als das, was gebucht
  /// wird. Bleibt nichts übrig, ist der Eimer von sich aus leer: dann
  /// steht der Haken nicht da und es gibt nichts wegzubuchen.
  bool istLeer(BottlingPlan plan) {
    final uebrig = rest - plan.kg;
    if (uebrig <= 0.0001) return false;
    return leerHandisch ?? BucketRemainder.looksLikeTare(uebrig);
  }

  // Dieselbe Rechnung für Anzeige und Buchung – siehe
  // [HoneyService.planBookings].
  List<PlannedBooking> buchungen(BottlingPlan plan) =>
      HoneyService.planBookings(
        plan: plan,
        variety: bucket.variety,
        jarSizeG: groesse,
        rules: regeln,
        items: posten,
        varietyLabel: bucket.varietyLabel,
        chosen: gewaehlt,
      );

  try {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final plan = planen();
          // Die gerechnete Seite nachziehen, ohne die getippte zu
          // überschreiben.
          if (letzteEingabe == 'kg') {
            glaeserCtrl.text = plan.jars == 0 ? '' : plan.jars.toString();
          } else {
            kgCtrl.text = AppUtils.formatNumber(plan.kg);
          }
          final zuViel = plan.kg > rest + 0.0001;
          final liste = buchungen(plan);
          // Was nach dieser Abfüllung rechnerisch im Eimer bliebe.
          final restNachher = rest - plan.kg;
          final leer = istLeer(plan);

          // Einen fehlenden Posten gleich anlegen – mit Warengruppe, Sorte
          // und Füllgewicht schon gesetzt – und danach neu rechnen.
          Future<void> anlegen(BookingGap luecke) async {
            await Navigator.of(ctx).push<bool>(MaterialPageRoute(
              builder: (_) => StockItemScreen(
                initialCategory: luecke.category,
                initialVariety: luecke.variety,
                initialJarSizeG: luecke.jarSizeG,
              ),
            ));
            final frisch = await datenbank.getAllStockItems();
            if (!ctx.mounted) return;
            posten = frisch;
            setLocal(() {});
          }

          Future<void> vorgabeAendern() async {
            await Navigator.of(ctx).push<bool>(MaterialPageRoute(
              builder: (_) => BookingRulesScreen(
                action: BookingActions.bottling,
                highlightSizeG: groesse,
              ),
            ));
            final frischeRegeln =
                await datenbank.getBookingRules(BookingActions.bottling);
            final frischePosten = await datenbank.getAllStockItems();
            if (!ctx.mounted) return;
            regeln = frischeRegeln;
            posten = frischePosten;
            setLocal(() {});
          }

          return AlertDialog(
            title: const Text('Abfüllen'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Im Eimer ${bucket.code}: '
                    '${AppUtils.formatNumber(rest)} kg',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                  const SizedBox(height: 14),
                  const Text('In welche Gläser?',
                      style: TextStyle(fontSize: 11, color: _muted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final g in groessen)
                        ChoiceChip(
                          label: Text(JarSizes.labelOf(g),
                              style: const TextStyle(fontSize: 11)),
                          selected: groesse == g,
                          onSelected: (_) => setLocal(() => groesse = g),
                          selectedColor: _peach.withAlpha(51),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: kgCtrl,
                          keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                          decoration: _dialogDeco('kg'),
                          onChanged: (_) =>
                              setLocal(() => letzteEingabe = 'kg'),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('=',
                            style: TextStyle(color: _muted, fontSize: 16)),
                      ),
                      Expanded(
                        child: TextField(
                          controller: glaeserCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _dialogDeco('Gläser'),
                          onChanged: (_) =>
                              setLocal(() => letzteEingabe = 'glaeser'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ein Glas wiegt '
                    '${AppUtils.formatNumber(groesse / 1000)} kg',
                    style: const TextStyle(fontSize: 10, color: _muted),
                  ),
                  if (zuViel) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Das ist mehr, als im Eimer ist. Gebucht wird es '
                      'trotzdem – dann steht der Eimer rechnerisch im '
                      'Minus und du siehst, dass etwas nicht stimmt.',
                      style: const TextStyle(
                          fontSize: 10, color: _red, height: 1.4),
                    ),
                  ],

                  // Der Haken steht nur da, wo er etwas zu sagen hat: wenn
                  // nach dieser Abfüllung rechnerisch noch etwas übrig
                  // bliebe. Kommt alles heraus, ist der Eimer von sich aus
                  // leer und es gibt nichts zu entscheiden.
                  if (restNachher > 0.0001) ...[
                    const SizedBox(height: 6),
                    CheckboxListTile(
                      value: leer,
                      onChanged: (v) =>
                          setLocal(() => leerHandisch = v ?? false),
                      title: const Text('Eimer ist leer',
                          style: TextStyle(fontSize: 12)),
                      subtitle: Text(
                        '${AppUtils.formatNumber(restNachher)} kg bleiben '
                        'rechnerisch übrig. Mit Haken werden sie als '
                        '${HoneyService.remainderReason} gebucht – sie '
                        'zählen dann nicht als abgefüllt.',
                        style: const TextStyle(
                            fontSize: 10, color: _muted, height: 1.35),
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: _peach,
                    ),
                  ],
                  const SizedBox(height: 14),

                  // Was gebucht wird – vor dem Bestätigen, Zeile für Zeile,
                  // samt dem, was fehlt. Genau diese Liste wird gebucht.
                  Row(
                    children: [
                      const Text('Gebucht wird',
                          style: TextStyle(
                              fontSize: 11,
                              color: _muted,
                              fontWeight: FontWeight.w600)),
                      const Spacer(),
                      TextButton(
                        onPressed: vorgabeAendern,
                        style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                        child: const Text('Vorgabe ändern',
                            style: TextStyle(fontSize: 11, color: _peach)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  for (final b in liste)
                    _buchungsZeile(b, anlegen, (postenId) {
                      gewaehlt[b.key] = postenId;
                      setLocal(() {});
                    }),
                  // Keine einzige Abgangszeile heißt: für diese Größe ist
                  // nichts eingestellt, was draufgeht. Gezählt wird das an
                  // der Liste und nicht an ihrer Länge – das gefüllte Glas
                  // ist seit dem Umbau selbst eine Zeile, die es auch
                  // nicht geben muss.
                  if (!liste.any((b) => !b.isInbound))
                    const Text(
                      'Für diese Größe steht keine Regel: Leergut, '
                      'Etiketten und Verschlüsse bleiben unberührt.',
                      style:
                          TextStyle(fontSize: 10, color: _muted, height: 1.4),
                    ),

                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: datum,
                        firstDate: bucket.harvestDate,
                        lastDate: DateTime.now().add(const Duration(days: 1)),
                      );
                      if (picked != null) setLocal(() => datum = picked);
                    },
                    icon: const Icon(Icons.calendar_today_outlined,
                        size: 15, color: _peach),
                    label: Text(AppUtils.formatDate(datum),
                        style: const TextStyle(color: _peach, fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _peach),
                        minimumSize: const Size.fromHeight(40)),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Abbrechen')),
              ElevatedButton(
                onPressed: plan.jars <= 0 && plan.kg <= 0
                    ? null
                    : () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                    backgroundColor: _peach, foregroundColor: Colors.white),
                child: Text(plan.jars > 0 ? '${plan.jars} Gläser' : 'Abfüllen'),
              ),
            ],
          );
        },
      ),
    );

    if (bestaetigt != true) return null;
    final plan = planen();
    if (plan.jars <= 0 && plan.kg <= 0) return null;

    // Dieselbe Liste, die im Dialog stand.
    final liste = buchungen(plan);
    final leer = istLeer(plan);
    await dienst.bottle(
        bucket: bucket,
        plan: plan,
        bookings: liste,
        date: datum,
        emptyBucket: leer);
    // Ist der Eimer damit leer, hat der Dienst seine Uhren beendet. Die
    // Weckzeiten stehen auf dem Gerät – hier ist die Stelle, an der jeder
    // Abfüllweg vorbeikommt, egal von welchem Bildschirm aus.
    await WarmerAlarms().cancelIfEmptied(bucket.id, honey: dienst);
    return BottlingOutcome(plan: plan, bookings: liste, emptied: leer);
  } finally {
    // Erst hier: bis zur letzten Rechnung stehen die Zahlen in den Feldern.
    kgCtrl.dispose();
    glaeserCtrl.dispose();
  }
}

/// Die Größen, die der Dialog anbietet: die üblichen, dazu jede, zu der
/// es schon eine Regel oder einen Posten mit Füllgewicht gibt – sonst
/// wäre eine selbst angelegte Größe unerreichbar.
List<int> _angeboteneGroessen(
        List<StockItemModel> posten, List<BookingRuleModel> regeln) =>
    JarSizes.offered([
      for (final r in regeln) r.scopeSizeG,
      for (final p in posten) p.jarSizeG,
    ]);

/// Welche Größe beim Öffnen dasteht: die, in die dieser Honig schon
/// abgefüllt wird – sonst die, für die eine Regel steht, sonst 500 g.
int _vorauswahlGroesse(
  HoneyBucketModel bucket,
  List<StockItemModel> posten,
  List<BookingRuleModel> regeln,
  List<int> groessen,
) {
  for (final p in posten) {
    if (p.isFilledJar && p.variety == bucket.variety) return p.jarSizeG!;
  }
  for (final g in groessen) {
    if (regeln.any((r) => r.scopeSizeG == g)) return g;
  }
  return groessen.contains(500) ? 500 : groessen.first;
}

InputDecoration _dialogDeco(String label) => InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      isDense: true,
    );

/// Eine Zeile der Buchungsliste im Abfüll-Dialog.
///
/// Zeilen ohne Posten stehen mit Hinweis da und werden nicht gebucht –
/// still überspringen wäre genau der Fehler, der den Etikettenbestand
/// jahrelang falsch gehalten hat.
Widget _buchungsZeile(
  PlannedBooking b,
  Future<void> Function(BookingGap luecke) anlegen,
  void Function(String postenId) waehlen,
) {
  final farbe = !b.isBookable ? _red : (b.isInbound ? _green : _muted);

  return Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 54,
              child: Text(
                '${b.isInbound ? '+' : '−'} '
                '${AppUtils.formatNumber(b.quantity)}',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: farbe),
              ),
            ),
            Expanded(
              child: Text(
                b.label,
                style:
                    TextStyle(fontSize: 12, color: b.isBookable ? null : _red),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        if (b.gap != null)
          Padding(
            padding: const EdgeInsets.only(left: 54),
            child: Row(
              children: [
                Expanded(
                  child: Text('⚠ ${b.gap!.message}',
                      style: const TextStyle(
                          fontSize: 10, color: _red, height: 1.3)),
                ),
                if (b.gap!.canCreate)
                  TextButton(
                    onPressed: () => anlegen(b.gap!),
                    style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 26),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    child: const Text('anlegen',
                        style: TextStyle(fontSize: 11, color: _peach)),
                  ),
              ],
            ),
          ),
        if (b.isAmbiguous)
          Padding(
            padding: const EdgeInsets.only(left: 54, top: 2),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final p in b.candidates)
                  ActionChip(
                    label: Text(p.displayName,
                        style: const TextStyle(fontSize: 10)),
                    onPressed: () => waehlen(p.id),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}
