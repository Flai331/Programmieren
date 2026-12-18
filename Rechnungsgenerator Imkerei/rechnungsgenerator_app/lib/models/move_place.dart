import 'hive_model.dart';

/// Ein Platz, an dem ein Volk gestanden hat oder steht.
///
/// Drei Angaben, die zusammen einen Platz ausmachen: Stand, Aufstellungsort
/// und Nummer. Die Beschriftung steht **hier** und nirgends sonst — in der
/// Vorschau beim Umsetzen, im Verlauf, im Wanderbuch und auf dem Ausdruck
/// wird derselbe Platz sonst viermal verschieden geschrieben.
class MovePlace {
  final String location;
  final String position;
  final int? number;

  const MovePlace({
    this.location = '',
    this.position = '',
    this.number,
  });

  /// Der Platz, wie er dasteht: „Zuhause · Reihe 1 · Nr. 3".
  ///
  /// Ohne jede Angabe heißt es **„ohne Stand"** und nicht etwa nichts: Ein
  /// Volk steht auch dann irgendwo, nur eben nirgends Eingetragenem.
  String get label {
    final teile = <String>[];
    if (location.trim().isNotEmpty) teile.add(location.trim());
    if (position.trim().isNotEmpty) teile.add(position.trim());
    if (number != null) teile.add('Nr. $number');
    if (teile.isEmpty) return 'ohne Stand';
    return teile.join(' · ');
  }

  /// Steht hier überhaupt ein Stand?
  bool get hasApiary => location.trim().isNotEmpty;

  /// Steht hier überhaupt etwas?
  bool get isEmpty =>
      location.trim().isEmpty && position.trim().isEmpty && number == null;

  /// Der Platz eines Volkes, so wie es gerade dasteht.
  factory MovePlace.ofHive(HiveModel hive) => MovePlace(
        location: (hive.location ?? '').trim(),
        position: (hive.position ?? '').trim(),
        number: hive.number,
      );
}
