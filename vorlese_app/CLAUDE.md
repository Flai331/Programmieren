# Vorleser – Hinweise für Claude

- Plan: `PLAN.md`. Stand: Phase 1 (Prototyp).
- Kein Android-SDK im Container: Kotlin kompiliert erst GitHub Actions (`vorlese-app-apk.yml`).
- Texte Deutsch, Anrede „du“. Anleitungen auch in der App (`lib/main.dart`) und im README.
- Nie Nachrichtentexte, Absender oder diktierten Text protokollieren oder speichern.
- `targetSdk` bleibt fest auf 36, bis das Hintergrund-Verhalten für eine neue Stufe geprüft ist.
- Keine zusätzlichen Pakete ohne Grund.
