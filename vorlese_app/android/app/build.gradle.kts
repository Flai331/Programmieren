plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.klaasotte.vorlese_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.klaasotte.vorlese_app"
        minSdk = 31
        // Bewusst fest: der Prototyp prüft das Hintergrund-Verhalten genau für API 36.
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Fester Signaturschlüssel (wie beim Parkplatz-Merker), damit sich jede neue APK als
    // Update installieren lässt. Das Passwort liegt nur als GitHub-Secret
    // MERKER_KEYSTORE_PASSWORD vor. Fehlt es (z. B. lokal), wird mit dem Debug-Schlüssel signiert.
    val keystorePassword = System.getenv("MERKER_KEYSTORE_PASSWORD")
    signingConfigs {
        create("release") {
            storeFile = file("../../../spotify_merker_android/android/app/merker-release.p12")
            storeType = "pkcs12"
            storePassword = keystorePassword
            keyAlias = "merker"
            keyPassword = keystorePassword
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePassword.isNullOrEmpty()) {
                signingConfigs.getByName("debug")
            } else {
                signingConfigs.getByName("release")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
