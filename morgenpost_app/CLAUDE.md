# Morgenpost (Flutter Android) – Hinweise für Claude

- Zweck: private Morgenzeitung auf dem Handy. Schichtkalender → Druckregeln → Hintergrundaufgabe
  holt RSS, Claude fasst zusammen (JSON-Schema in `lib/claude.dart`), Benachrichtigung, Lesen/PDF/Drucken.
- Gleicher Inhalt wie das Pi-Projekt `../private_zeitung/` (Katalog `lib/katalog.dart` ist aus
  `private_zeitung/zeitung/quellen_katalog.yaml` erzeugt – beide gleich halten).
- Struktur: `modelle.dart` (Daten), `stand.dart` (AppStand: Speicher, Regeln, Termine, Sperre),
  `feeds.dart`, `claude.dart`, `wetter.dart`, `redaktion.dart` (Ablauf), `hintergrund.dart`
  (workmanager), `pdf_export.dart`, `seiten/` (UI).
- Claude: kein Dart-SDK → direkter HTTP-Aufruf, `anthropic-version: 2026-10-21`, keine
  temperature/top_p; Opus mit `fallbacks: "default"` + Beta `server-side-fallback-2026-07-01`.
- Stil 'alt' (Standard, `seiten/alte_zeitung.dart` + `pdf_alt.dart`): Zeitungsblatt um 1890, Schriften in `fonts/`
  (OFL). `pdf_alt.dart` setzt drei Spalten selbst: Blöcke messen (`pw.Context` + `layout`), Absätze per
  Binärsuche wortweise teilen, Überschriften `mitNaechstem`. Stil 'modern': `ZeitungAnsicht` + `modernesPdf`.
- Gemini (`lib/gemini.dart`, modell == 'gemini'): REST `v1beta/models/<m>:generateContent`, Kopf `x-goog-api-key`,
  `systemInstruction` oben, `generationConfig.responseJsonSchema` (ohne additionalProperties), Antworttext aus
  `candidates[0].content.parts` ohne `thought`-Teile. Feldnamen aus dem Google-SDK python-genai übernommen.
- Fehlerprotokoll (`lib/protokoll.dart`, `seiten/protokoll_seite.dart`): nur lokal (SharedPreferences, max. 300),
  bewusst KEIN Server (Entscheidung des Nutzers). `Protokoll.fehler/info(bereich, text)`, Schlüssel werden per
  `schwaerzen` entfernt. Bericht kommt per „Bericht teilen“ in den Chat. Neue Fehlerquellen dort mitprotokollieren.
- Selbst-Update (`lib/update.dart`, wie Suchgebiet-Karten v103): Workflow lädt `version.json`
  (`code` = run_number) neben die APK; App vergleicht mit `PackageInfo.buildNumber`, lädt per `ota_update`
  und öffnet den Installer. FileProvider-Eintrag ergänzt der Workflow im Manifest.
- Umfang: `mindestSeiten` 3 (bis `hoechstSeiten` 5) Seiten Nachrichten, `pdf_alt.dart` füllt mit „In aller Kürze“
  (unbenutzte Rohmeldungen) auf. Danach immer die Rätselseite (`pdf_raetsel.dart`, auch für Stil 'modern' und die
  App-Ansicht `seiten/raetsel_ansicht.dart` per `Printing.raster`): Schach (`schach.dart`, lichess-Puzzle des Tages,
  Paket `chess`, Ersatz `schachSammlung` per Test geprüft), Comic + Krimi aus dem KI-Schema (`raetsel.dart`,
  `raetselSchema`/`raetselAuftrag`), sonst aus der Sammlung. Figuren werden in PDF-Koordinaten gezeichnet (y nach oben).
- Titelseite (`pdf_alt.dart`): Ohren (Witterung / Nr.+Preis), Datumszeile, Inhaltsverzeichnis im Fluss;
  zwei Satzläufe (`setzen`), der erste liefert über `_Fest.marke` die Seitenzahlen. Überschriften nur spaltenbreit.
  `_Umbruch(banner:)` beginnt die Börsenschule-Seite. Nachrichten + Börsenschule ≥ `mindestSeiten`.
- Titelseite um 1890: „Nr. n“ arabisch, `ausgabeArt` (Morgen-/Mittag-/Abend-Ausgabe), `datumszeile` („den …“).
  Feuilleton „unter dem Strich“ = `_Band`: Erfreuliches wird im Band-Modus von `fliesse` (feste Höhe, `_Voll`
  bei Überlauf) in drei Spalten unten auf Seite 1 gesetzt, kleinste passende Höhe ≤ 40 %, sonst normal im Fluss.
  Blocksatz mit `hyphenation: trenne` (`silben.dart`, Regeln + Vorsilben, Test `silben_test.dart`).
- Kopf (`pdf_alt.dart`): Zierband `_malBand` + `_schnoerkel` (PDF-Koordinaten), Kästen `kasten()` (Verzeichnis,
  Witterung) stehen vorab oben in der rechten Spalte (`vorab`, `hoeheFuer(seite, spalte)`). Überschriften in
  `AlteSchriften.titel` (League Gothic, statische Instanz wdth=100).
- Fotos (`bilder.dart`): `Meldung.bild` aus media:content/thumbnail, enclosure, Atom-Link oder <img>
  (`bildAdresse`), `bilderEinsetzen` lädt für Aufmacher + bis 3 Artikel (über `ids`), `alsFoto` beschneidet und
  verkleinert (JPEG, Farbe), Pfad in `art['bild']`/`bild_quelle`. Aufmacherfoto über Spalte 1–2 der Titelseite,
  sonst `_Fest(foto: true)` nach der Überschrift. Fotofläche wird auf `mindest` aufgeschlagen (Text bleibt voll).
  App: `seiten/foto.dart` (`ArtikelFoto`).
- Zustellung (`drucker.dart`, `seiten/zustellung_seite.dart`): `Einstellungen.zustellung` 'app'|'datei'|'drucker'.
  `zustellen()` am Ende von `erstelleAusgabe` (Hintergrund und App): PDF nach Download/Morgenpost (Fallback
  App-Ordner), Druck per IPP selbst kodiert (Get-Printer-Attributes 0x0B, Print-Job 0x02, POST
  http://host:631/ipp/print), PDF oder PWG-Raster (`pwgRaster`, über `Printing.raster`). Nur einmal pro Tag
  (prefs `gedruckt_datum`), nicht nach dem Neusetzen. Workflow setzt `usesCleartextTraffic`.
  `druckerSuchen()`: /24 des WLAN (`eigeneAdressen`) per TCP auf Port 631, dann Get-Printer-Attributes (kein mDNS).
  „Beschäftigt“ (IPP 0x0507/0x0502, HTTP 503) → Wiederholung nach `druckerWarten` (~3,5 min).
  Echter Test: `test/drucker_echt_test.dart` gegen CUPS `ippeveprinter` (apt cups-ipp-utils + avahi-daemon; der
  Container hat kein IPv6 → LD_PRELOAD-Shim, der AF_INET6 vortäuscht), z. B.
  `ippeveprinter -2 -k -f application/pdf,image/pwg-raster -d <spool> -n 127.0.0.1 -p 8631 Test`, dann
  `MORGENPOST_DRUCKER=127.0.0.1:8631 MORGENPOST_SPOOL=<spool> flutter test test/drucker_echt_test.dart`.
  PWG-Raster prüfen: `/usr/lib/cups/filter/pwgtopdf 1 t t 1 "" < x.pwg > x.pdf` (cups-filters).
- Robustheit Druck: HTTP 426 → `_Ziel` wechselt auf https/ipps (gleicher Port), `druckerClient()` akzeptiert
  selbst ausgestellte Zertifikate nur bei `imHeimnetz(host)` (Test `drucker_tls_test.dart`, echter TLS-Server).
  `DruckFehler.spaeter` (nicht erreichbar/beschäftigt) → `drucken` sucht `Einstellungen.druckerName` per
  `druckerWiederfinden` (neue IP), `zustellen` plant über den Haken `nachholenPlanen` (gesetzt in
  `hintergrund.dart`) einen Versuch in 20 min mit `NetworkType.unmetered`, max. `druckNachholen` (prefs `nachdruck`).
- KI-Störung (`verbindung` oder 5xx): `erstelleAusgabe` plant `kiNachholenNach` (12 min), hält den Druck zurück,
  prefs `nachbessern` = 'datum:n' (max. `kiNachholen`). Aufgabe `morgenpost_nachholen` → `nachholen(stand)`:
  `erstelleAusgabe(nachbessern: true)` (gleiche Nummer, druckt danach) oder nur den Druck. Gemini: `geminiGesamt`
  (5 min) begrenzt die Modellkette wegen des 10-min-Limits von WorkManager. Test `nachholen_test.dart`.
- Abstürze (`absturz.dart`): `mitSchritt(was, …)` setzt prefs `schritt_app`/`schritt_hg` (Hintergrund:
  `imHintergrund`) um erstelleAusgabe, ausgabeAlsPdf, drucken, pdfAlsPwgRaster; `abstuerzePruefen()` in `main`
  meldet liegengebliebene Marken (Hintergrund erst nach 15 min) und Androids ApplicationExitInfo + Java-Stack aus
  `android/app/src/main/kotlin/de/klaas/morgenpost/MainActivity.kt` (Kanal `morgenpost/absturz`, eingecheckt,
  `flutter create` überschreibt sie nicht). Bereich 'Absturz' im Protokoll.
- Druck verfolgen: nach Print-Job fragt `_auftragVerfolgen` per Get-Job-Attributes (0x09) bis ~1 min nach
  job-state (9 fertig, 7/8 → DruckFehler mit `job-state-reasons`, 6 angehalten → spaeter). Raster seitenweise packen.
- Raster-Speicher: `Printing.raster` bei 600 dpi = 139 MB Java-Heap → OOM (Build 24). `rasterPlan(ziel)` rendert
  mit ≤ 300 dpi (prefs `raster_grenze`, nach Absturz im Rastern 200/150 via `absturz.dart`) und `_packen(k:)`
  streckt Pixel/Zeilen auf die Druckerauflösung. Workflow setzt `android:largeHeap`.
- Update: ota_update hat fest 10 s OkHttp-Timeout → `_UpdateDialog` setzt bei DOWNLOAD_ERROR bis zu 3-mal neu an.
- Börsenschule (`boerse.dart`): `lehrplan` (45 Lektionen, leicht → schwer), Zähler `stand.boerseLektion`
  (prefs `boerse_lektion`), Lektion steht in `inhalt['boerse_lektion']`, KI-Teil `boerseSchema`/`boerseAuftrag`
  (dynamisch im `auftragText(lektion:)`), Anzeige `seiten/boerse_ansicht.dart`.
- Wegstreichen (`streichen.dart`, `seiten/streichen_seite.dart`): Fotos (image_picker) → Gemini/Claude mit Bild →
  `{gestrichen:[{titel, thema}]}` → `stand.streichungenMerken` (Themen zu wenigerDavon, Titel in `gestrichen`, gehen
  per `auftragText(gestrichen:)` an die KI) → optional `erstelleAusgabe(neuSetzen: true)` (gleiche Nummer).
- Texte Deutsch, Anrede „du“. Neue Funktionen auch in der Hilfe (Einstellungen → Hilfe) und im README.
- Kein Android-SDK im Container: nur `android/app/build.gradle.kts`, `res/xml/filepaths.xml` und `MainActivity.kt` sind eingecheckt, den Rest erzeugt
  der Workflow (`flutter create` + Manifest-Rechte INTERNET/POST_NOTIFICATIONS).
- Paketversionen: `pdf` 3.12 begrenzt `archive` < 4.1 → `image` per Override auf 4.5.4;
  `flutter_local_notifications` 19.x (23.x verlangt compileSdk 37).
- Lokal testen: `flutter analyze` und `flutter test` (Flutter 3.47.1).
