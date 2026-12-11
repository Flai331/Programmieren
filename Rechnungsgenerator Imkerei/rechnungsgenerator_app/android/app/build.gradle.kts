import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Signatur für Veröffentlichungen.
//
// Android lässt eine installierte App nur durch ein Paket mit DERSELBEN
// Signatur ersetzen. Ohne festen Schlüssel erzeugt sich jeder Bau-Rechner
// seinen eigenen Debug-Schlüssel – zwei Bauten derselben App könnten sich
// dann gegenseitig nicht aktualisieren, und genau das macht einen
// Aktualisierungsknopf in der App unmöglich.
//
// `android/key.properties` liegt NICHT im Repository (siehe .gitignore); die
// CI schreibt sie aus den Repo-Secrets. Fehlt sie, fällt der Bau auf die
// Debug-Signatur zurück: Ein lokales `flutter build` läuft damit weiter, das
// Ergebnis kann aber keine vorhandene Installation ersetzen.
val signaturDatei = rootProject.file("key.properties")
val signatur = Properties().apply {
    if (signaturDatei.exists()) {
        FileInputStream(signaturDatei).use { load(it) }
    }
}
val eigeneSignatur = signatur.getProperty("storeFile") != null

android {
    namespace = "com.klaasotte.beebrain"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        // Nötig für die resValue-Einträge in den Build-Typen weiter unten,
        // über die der App-Name je Variante gesetzt wird. Ab AGP 9 ist diese
        // Funktion standardmäßig abgeschaltet; ohne sie bricht die
        // Konfiguration ab mit „Build Type debug contains custom resource
        // values, but the feature is disabled".
        resValues = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.klaasotte.beebrain"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (eigeneSignatur) {
            create("veroeffentlichung") {
                // Der Pfad gilt ab diesem Modul-Ordner (android/app).
                storeFile = file(signatur.getProperty("storeFile"))
                storePassword = signatur.getProperty("storePassword")
                keyAlias = signatur.getProperty("keyAlias")
                keyPassword = signatur.getProperty("keyPassword")
            }
        }
    }

    // Zwei Fassungen, die nebeneinander auf demselben Handy liegen.
    //
    // Android unterscheidet Apps an der Anwendungs-ID. Bekommt die
    // Test-Fassung eine eigene, ist sie für das Gerät eine andere App:
    // eigener Datenbestand, eigene Dateien, eigenes Symbol – und ein
    // Zurücksetzen dort rührt die echte Installation nicht an.
    //
    // Der Name steht hier und nicht mehr im Build-Typ: Von beiden gewinnt
    // sonst der Build-Typ, und jede Fassung hieße „BeeBrain".
    flavorDimensions += "zweck"
    productFlavors {
        create("echt") {
            dimension = "zweck"
            resValue("string", "app_name", "BeeBrain")
        }
        create("pruef") {
            dimension = "zweck"
            applicationIdSuffix = ".test"
            resValue("string", "app_name", "BeeBrain Test")
        }
    }

    buildTypes {
        release {
            signingConfig = if (eigeneSignatur) {
                signingConfigs.getByName("veroeffentlichung")
            } else {
                // Kein Schlüssel hinterlegt: bauen ja, ersetzen nein.
                signingConfigs.getByName("debug")
            }
        }
        debug {
            // Auch ein Debug-Bau bekommt eine eigene ID, damit er eine
            // installierte App nicht ersetzt und deren Datenbank erbt.
            // Liegt die auf einer höheren Schema-Version als dieser Stand
            // kennt, bricht sqflite beim Start ab – und die Daten wären
            // nur noch über ein Backup erreichbar.
            applicationIdSuffix = ".debug"
            resValue("string", "app_name", "BeeBrain Debug")
        }
    }
}

// Keine x86_64-Bibliotheken im Release-Paket.
//
// Das ist nicht dasselbe wie `--target-platform` beim Bau-Befehl, und
// beides ist nötig:
//
//   --target-platform   bestimmt, welche Flutter-Engine eingepackt wird
//   diese Ausnahme hier bestimmt, welche nativen Bibliotheken der Pakete
//                       (ML Kit, sqflite …) aus ihren AARs mitkommen
//
// Gemessen im veröffentlichten Build 14: Mit `--target-platform` allein
// blieben 11,2 MB lib/x86_64 übrig — die Engine war weg, ML Kits
// OCR-Pipeline nicht. Auf einem Handy ist das durchweg toter Ballast.
//
// Und es geht ausdrücklich NICHT über `ndk { abiFilters }` im
// Release-Typ: Build 15 hatte das, Gradle nahm es an, und das Paket war
// byteweise unverändert. Die Ausnahme beim Verpacken greift dagegen auf
// Datei-Ebene.
//
// Nur für Release: Ein Debug-Bau behält alle Architekturen, damit er im
// Emulator läuft.
//
// Mit `-Pbeebrain.nur64bit=true` fliegt auch armeabi-v7a heraus. Das ist
// der Bau des kleinen Pakets in .github/workflows/beebrain-apk.yml: Dort
// ließ `--target-platform android-arm64` allein noch 10,1 MB 32-Bit übrig
// — gemessen an Build 71, wieder ML Kits OCR-Pipeline und barhopper. Für
// das universale Paket bleibt die Eigenschaft ungesetzt.
val nur64Bit = project.findProperty("beebrain.nur64bit") == "true"

androidComponents {
    onVariants(selector().withBuildType("release")) { variante ->
        variante.packaging.jniLibs.excludes.add("**/x86_64/**")
        variante.packaging.jniLibs.excludes.add("**/x86/**")
        if (nur64Bit) {
            variante.packaging.jniLibs.excludes.add("**/armeabi-v7a/**")
        }
    }
}

dependencies {
    // Für androidx.core.content.FileProvider in MainActivity.kt. Die
    // Flutter-Einbettung zieht androidx.core zwar mit herein, aber als
    // durchgereichte Abhängigkeit — darauf zu bauen heißt, dass der Bau
    // bricht, sobald Flutter daran etwas ändert. Gradle nimmt ohnehin die
    // höchste geforderte Fassung, diese Zeile kann also nichts verdrängen.
    implementation("androidx.core:core:1.13.1")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
