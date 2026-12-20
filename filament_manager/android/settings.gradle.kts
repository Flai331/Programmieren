pluginManagement {
    repositories {
        google()
        // offizieller Google-Spiegel von Maven Central – Maven Central drosselt CI-Rechner oft (HTTP 429)
        maven { url = uri("https://maven-central.storage-download.googleapis.com/maven2/") }
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        // offizieller Google-Spiegel von Maven Central – Maven Central drosselt CI-Rechner oft (HTTP 429)
        maven { url = uri("https://maven-central.storage-download.googleapis.com/maven2/") }
        mavenCentral()
    }
}
rootProject.name = "FilamentManager"
include(":app")
