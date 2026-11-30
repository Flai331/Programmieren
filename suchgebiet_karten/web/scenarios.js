// v130.57: Übungs-Alarmierungen – fertige Szenarien für den Testmodus (Übung erstellen). Jedes Szenario
// liefert Vermisste-Person-Text, Lage-Hinweis und eine vorgeschlagene Rollen-/Team-Besetzung. Ein festes
// Gebiet gehört NICHT dazu (ein Ort macht nur an einem echten Platz Sinn) – das Gebiet entsteht beim
// Start der Übung aus dem aktuellen Kartenausschnitt (siehe uebung.js: splitGridAmong).
// Reine Daten + kleine Hilfsfunktion, kein DOM.

export const SCENARIOS = [
  {
    id: 'senior-wald', title: 'Vermisster Senior im Wald',
    person: 'Herr M., 78 J., demenziell erkrankt, blaue Jacke, keine Mobiltelefon dabei',
    hint: 'Zuletzt gegen 14:00 Uhr am Waldrand gesehen, vermutlich zu Fuß Richtung Wald unterwegs.',
    roster: [
      { role: 'el', label: 'Einsatzleitung' },
      { role: 'hund1', label: 'Hundeführer 1', ty: 'hund' },
      { role: 'hund2', label: 'Hundeführer 2', ty: 'hund' },
      { role: 'kette1', label: 'Kette', ty: 'kette' },
    ],
  },
  {
    id: 'kind-feld', title: 'Vermisstes Kind im Feld/Siedlungsrand',
    person: 'Mädchen, 6 J., rote Jacke, Gummistiefel', hint: 'Seit ca. 45 Minuten vermisst, Spielplatz am Siedlungsrand zuletzt gesehen.',
    roster: [
      { role: 'el', label: 'Einsatzleitung' },
      { role: 'hund1', label: 'Hundeführer 1', ty: 'hund' },
      { role: 'kette1', label: 'Kette 1', ty: 'kette' },
      { role: 'kette2', label: 'Kette 2', ty: 'kette' },
    ],
  },
  {
    id: 'wanderer-berg', title: 'Vermisster Wanderer im Gebirge',
    person: 'Mann, 45 J., erfahrener Wanderer, rot-schwarze Jacke, Trekkingstöcke',
    hint: 'Handy ohne Empfang, letzte Nachricht vor 3 Stunden, geplante Route bekannt.',
    roster: [
      { role: 'el', label: 'Einsatzleitung' },
      { role: 'hund1', label: 'Hundeführer 1', ty: 'hund' },
      { role: 'hund2', label: 'Hundeführer 2', ty: 'hund' },
      { role: 'drohne1', label: 'Drohnenteam', ty: 'drohne' },
    ],
  },
  {
    id: 'verwirrt-stadt', title: 'Verwirrte Person im Stadtgebiet',
    person: 'Frau, 83 J., grauer Mantel, orientierungslos, zu Fuß unterwegs',
    hint: 'Aus Pflegeheim entwichen, vermutlich innerhalb 2 km Radius, viele Straßen/Gebäude im Gebiet.',
    roster: [
      { role: 'el', label: 'Einsatzleitung' },
      { role: 'kfz1', label: 'Fahrzeug/Quad 1', ty: 'kfz' },
      { role: 'kfz2', label: 'Fahrzeug/Quad 2', ty: 'kfz' },
      { role: 'kette1', label: 'Kette', ty: 'kette' },
    ],
  },
  {
    id: 'grossflaechig-feld', title: 'Großflächige Suche, Feld/Wald gemischt',
    person: 'Jugendlicher, 15 J., schwarze Kleidung, nach Streit von zu Hause weggelaufen',
    hint: 'Kein konkreter Hinweis auf Richtung, großes Gebiet (Feld und Waldrand) absuchen.',
    roster: [
      { role: 'el', label: 'Einsatzleitung' },
      { role: 'hund1', label: 'Hundeführer 1', ty: 'hund' },
      { role: 'hund2', label: 'Hundeführer 2', ty: 'hund' },
      { role: 'hund3', label: 'Hundeführer 3', ty: 'hund' },
      { role: 'kfz1', label: 'Fahrzeug/Quad', ty: 'kfz' },
      { role: 'kette1', label: 'Kette', ty: 'kette' },
    ],
  },
  {
    id: 'nacht-vermisst', title: 'Nachtsuche, orientierungslose Person',
    person: 'Mann, 60 J., leicht bekleidet, Verwirrtheitszustand nach Medikation',
    hint: 'Dunkelheit, eingeschränkte Sicht – Suche konzentriert auf nahes Umfeld, Wege und Gewässer.',
    roster: [
      { role: 'el', label: 'Einsatzleitung' },
      { role: 'hund1', label: 'Hundeführer 1', ty: 'hund' },
      { role: 'kette1', label: 'Kette', ty: 'kette' },
    ],
  },
];

export const scenarioById = (id) => SCENARIOS.find((s) => s.id === id) || null;

// Rollen-Vorschlag eines Szenarios -> frische Kopie mit Standard „real: false“ (alles zunächst simuliert;
// einzelne Zeilen werden beim Einrichten auf „echtes Gerät“ umgeschaltet, je nachdem wer tatsächlich mitspielt).
export function rosterFromScenario(scenario) {
  return (scenario.roster || []).map((r) => ({ ...r, real: false }));
}
