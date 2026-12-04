pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        // Googles Spiegel von Maven Central, und zwar **vor** der
        // Zentrale selbst.
        //
        // Build 51 ist zweimal daran gescheitert, dass
        // `repo.maven.apache.org` mit „429 Too Many Requests" antwortete,
        // als Gradle `kotlin-gradle-plugins-bom` holen wollte. Die
        // Zentrale drosselt die Bau-Rechner von GitHub, und kein
        // Wiederholversuch hilft dagegen — die Antwort heißt ja „komm
        // später". Der Spiegel liefert dieselben Dateien und wird nicht
        // gedrosselt. Die Zentrale bleibt darunter stehen: Fehlt im
        // Spiegel einmal etwas, wird es dort gefunden.
        maven {
            url = uri("https://maven-central.storage-download.googleapis.com/maven2/")
        }
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.1.0" apply false
    id("org.jetbrains.kotlin.android") version "2.4.0" apply false
}

include(":app")
