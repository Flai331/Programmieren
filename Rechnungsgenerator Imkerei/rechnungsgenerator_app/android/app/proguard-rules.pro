# Regeln für R8, den Verkleinerer im Release-Bau.
#
# Flutter zieht diese Datei automatisch dazu, wenn sie hier liegt (siehe
# packages/flutter_tools/gradle/.../FlutterPlugin.kt).

# ML Kit Texterkennung: die ungenutzten Schriften.
#
# google_mlkit_text_recognition kann Chinesisch, Devanagari, Japanisch und
# Koreanisch — bindet die zugehörigen Modelle aber nur `compileOnly` ein.
# Die Klassen stehen also im Quelltext des Pakets, liegen dem APK aber nicht
# bei. R8 sieht die Verweise, findet die Klassen nicht und bricht ab:
#
#   ERROR: Missing class
#   com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
#
# Das ist hier kein verschwiegenes Problem, sondern wirklich toter Code:
# BeeBrain erkennt ausschließlich lateinische Schrift
# (BucketScanService benutzt fest TextRecognitionScript.latin), und nur
# dieses Modell liegt bei. Die vier Zeilen nehmen genau die Schriften aus,
# die nie aufgerufen werden — an das lateinische Modell fassen sie nicht.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ML Kits Bauteile: die Konstruktoren der Registrare.
#
# ML Kit legt seine Bauteile nicht per `new` an, sondern über vier
# „Registrare", die nur mit ihrem NAMEN im App-Manifest stehen
# (meta-data an MlKitComponentDiscoveryService). Zur Laufzeit lädt ML Kit
# sie über diesen Namen und ruft ihren parameterlosen Konstruktor.
#
# R8 sieht davon nichts: Im Java-Code legt niemand diese Klassen an, also
# wirft er den Konstruktor als unbenutzt weg. Die Klasse bleibt (ihr Name
# ist aus dem Manifest heraus geschützt), der Konstruktor geht — und damit
# wird kein einziges Bauteil registriert. Nachgesehen im Paket von Build 35:
#
#   KEIN CTOR  CommonComponentRegistrar      [a]
#   KEIN CTOR  BarcodeRegistrar              [a]
#   KEIN CTOR  VisionCommonRegistrar         [a]
#   KEIN CTOR  TextRegistrar                 [a]
#
# Auf dem Gerät kommt das als Fehlschlag jeder Erkennung heraus: Der Griff
# nach einem Bauteil liefert null, und der nächste Konstruktor prüft es:
#
#   PlatformException(error, Attempt to invoke virtual method
#   'java.lang.Class java.lang.Object.getClass()' on a null object reference
#
# Das betrifft QR genauso wie die Handschrift — dieselben Registrare. Im
# Debug-Bau läuft R8 nicht, darum fällt es nur am veröffentlichten APK auf.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    <init>();
}

# Der QR-Leser von ML Kit, über die JNI-Grenze.
#
# Diese Klassen reicht ML Kit an seinen nativen Teil (libbarhopper_v3.so)
# weiter, und der sucht sie samt Feldern über ihre echten Namen. Die Felder
# schützen schon die Regeln aus dem AAR; `BarhopperV3` selbst hatte in
# Build 35 trotzdem keinen Konstruktor mehr. Hier bleibt alles stehen: Der
# Platz dafür ist in Kilobyte zu messen, der Ausfall in „geht nicht".
-keep class com.google.android.libraries.barhopper.** { *; }
