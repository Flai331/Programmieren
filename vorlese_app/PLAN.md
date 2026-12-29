# Vorleser – Plan

**Ziel:** Benachrichtigungen über Kopfhörer vorlesen, wenn der Bildschirm gesperrt ist.
Das Mikrofon geht nur nach einem Tipp auf den Bud an.

## Phasen

1. **Prototyp** (diese Version): TTS aus dem Hintergrund, Tipp auf den Bud, Mikrofon und
   Spracherkennung bei gesperrtem Bildschirm, mit und ohne Dauerdienst.
2. **Vorlesen:** Filter, alte und doppelte Meldungen, Kopfhörererkennung, Musik automatisch
   (Hörbuch/Podcast pausieren, Musik leiser), Testnachricht, Diagnose.
3. **Regeln** je App und Absender (komplett / nur Absender / nur Ton / stumm, Gruppen an),
   Ruhezeiten, Stumm-Schalter und Stumm-Geräte; der Parkplatz-Merker meldet den Fahrmodus.
4. **Handeln:** Antworten per RemoteInput, gelesen markieren und Knöpfe auslösen,
   Tastenbelegung.
5. **Drumherum:** Anleitung, Berechtigungsschritte, „App aktualisieren“.

## Datenschutz

Gespeichert werden nur Absendernamen, für die du eine Regel anlegst. Texte und Absender
kommen nie ins Protokoll.

## Aufbau Phase 1

Kotlin unter `android/app/src/main/kotlin/com/klaasotte/vorlese_app/`:
`Trigger` (Countdown bzw. echte Nachricht) → `ReadService` (Vordergrunddienst) → `Flow`
(Ablauf) mit `Speech`, `Keys`, `BudMic`, `Listening`, `Words`; Protokoll in `TestLog`.
