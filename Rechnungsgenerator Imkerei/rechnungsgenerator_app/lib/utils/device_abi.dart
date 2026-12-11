import 'dart:ffi';

/// Für welche Architektur die laufende App gebaut ist.
///
/// `Abi.current()` kommt aus der Dart-Laufzeit und sagt nicht, was das Gerät
/// könnte, sondern was es gerade ausführt. Genau das ist die Frage, wenn es
/// darum geht, welches Paket auf dieses Handy gehört.
///
/// Eigene Stelle und nicht im Updater: Der Updater redet über
/// Veröffentlichungen, das hier über das Gerät. Angezeigt wird es unter
/// „App-Information" — damit überhaupt festgestellt werden kann, ob ein
/// Paket ohne die 32-Bit-Teile reicht, statt das anzunehmen.
class DeviceAbi {
  const DeviceAbi._();

  static Abi get current => Abi.current();

  /// Läuft die App als 64-Bit-ARM? Das ist jedes Android-Handy von etwa
  /// 2015 oder jünger – aber eben nicht jedes.
  static bool get isAndroidArm64 => current == Abi.androidArm64;

  /// Läuft die App als 32-Bit-ARM? Dann braucht sie das universale Paket.
  static bool get isAndroidArm => current == Abi.androidArm;

  /// Klartext für die Anzeige: „arm64 · 64-Bit", „arm · 32-Bit", sonst der
  /// Name, den die Laufzeit nennt (auf dem Rechner z.B. `linuxX64`).
  ///
  /// Kein geratenes „64-Bit" für alles andere: Auf dem Entwicklungsrechner
  /// stimmte das zwar, sagt aber nichts über das Handy.
  static String get label => labelFor(current);

  /// Dieselbe Zuordnung, aber für eine beliebige Architektur – damit sie
  /// geprüft werden kann. Der Test läuft auf `linuxX64`; keiner der beiden
  /// ARM-Zweige käme dort je dran, also wäre eine Verwechslung sonst nicht
  /// zu merken.
  static String labelFor(Abi abi) {
    if (abi == Abi.androidArm64) return 'arm64 · 64-Bit';
    if (abi == Abi.androidArm) return 'arm · 32-Bit';
    return abi.toString();
  }
}
