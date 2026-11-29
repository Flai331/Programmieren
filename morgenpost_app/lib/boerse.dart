/// „Die kleine Börsenschule“: eine Seite pro Ausgabe mit leicht verständlichem
/// Wissen rund ums Investieren. Der Lehrplan geht vom Einfachen zum
/// Schwierigen; jede Ausgabe nimmt die nächste Lektion (nach Ausgabennummer).
/// Die KI schreibt den Text; ohne KI erscheint die kurze Erklärung aus dem Lehrplan.
library;

class Lektion {
  const Lektion(this.titel, this.stichpunkte, this.kurz);
  final String titel;

  /// Was die Lektion abdecken soll (für die KI)
  final String stichpunkte;

  /// Kurze Erklärung für Ausgaben ohne KI
  final String kurz;
}

const lehrplan = <Lektion>[
  Lektion('Was ist eine Aktie?', 'Anteil an einem Unternehmen, Aktionär, Mitspracherecht, Gewinnbeteiligung, warum Firmen Aktien ausgeben',
      'Eine Aktie ist ein kleiner Anteil an einem Unternehmen. Wer sie kauft, wird Miteigentümer (Aktionär), ist am Gewinn beteiligt und darf auf der Hauptversammlung mitstimmen. Unternehmen geben Aktien aus, um Geld für Wachstum einzusammeln.'),
  Lektion('Was ist eine Börse?', 'Marktplatz für Wertpapiere, Xetra/Frankfurt, Handelszeiten, Makler, außerbörslicher Handel, Neobroker',
      'Die Börse ist ein Marktplatz, auf dem Käufer und Verkäufer von Wertpapieren zusammenkommen. In Deutschland ist das bekannteste Beispiel Xetra in Frankfurt. Heute läuft fast alles elektronisch; viele Banken und Neobroker handeln auch über eigene Handelsplätze.'),
  Lektion('Depot und Verrechnungskonto', 'Wertpapierdepot eröffnen, Unterschied Bank/Neobroker, Einlagensicherung, Sondervermögen',
      'Um Aktien zu kaufen, brauchst du ein Depot – eine Art Konto für Wertpapiere – und ein Verrechnungskonto für das Geld. Wertpapiere im Depot sind Sondervermögen: Geht die Bank pleite, gehören sie trotzdem dir.'),
  Lektion('Wie entsteht ein Kurs?', 'Angebot und Nachfrage, Geld- und Briefkurs, Nachrichten und Erwartungen, Kurs vs. Wert',
      'Der Kurs ist der Preis, zu dem zuletzt gehandelt wurde. Wollen mehr Leute kaufen als verkaufen, steigt er – und umgekehrt. Kurse spiegeln vor allem Erwartungen über die Zukunft eines Unternehmens wider.'),
  Lektion('Die Dividende', 'Gewinnausschüttung, Hauptversammlung, Dividendenrendite, Ex-Tag, Dividende ist kein Geschenk (Kursabschlag)',
      'Die Dividende ist der Teil des Gewinns, den ein Unternehmen an seine Aktionäre auszahlt, meist einmal im Jahr. Am Tag nach der Hauptversammlung sinkt der Kurs ungefähr um die Dividende – das Geld wandert aus der Firma zu dir.'),
  Lektion('Rendite und Zinseszins', 'Rendite in Prozent pro Jahr, Zinseszinseffekt mit Rechenbeispiel, 72er-Regel, Zeit als wichtigster Faktor',
      'Rendite ist der Ertrag einer Geldanlage in Prozent pro Jahr. Werden Erträge wieder angelegt, wachsen sie mit: der Zinseszins. Faustregel: 72 geteilt durch die Rendite ergibt ungefähr die Jahre, bis sich das Geld verdoppelt.'),
  Lektion('Risiko und Schwankung', 'Volatilität, Kursrückgänge, Zusammenhang Risiko und Rendite, Totalverlust bei Einzelaktien',
      'Aktienkurse schwanken, manchmal stark. Dieses Auf und Ab heißt Volatilität. Grundsatz: Wer mehr Rendite will, muss mehr Schwankung aushalten. Bei einer einzelnen Aktie ist sogar ein Totalverlust möglich.'),
  Lektion('Nicht alles auf eine Karte: Streuung', 'Diversifikation über Branchen, Länder, Anlageklassen, Klumpenrisiko, Beispiel',
      'Streuung (Diversifikation) heißt: das Geld auf viele verschiedene Anlagen verteilen. Geht es einem Unternehmen oder Land schlecht, fällt das kaum ins Gewicht. So sinkt das Risiko, ohne dass die erwartete Rendite stark leidet.'),
  Lektion('Was ist ein Aktienindex?', 'DAX, MDAX, S&P 500, MSCI World, Gewichtung nach Marktwert, Index als Messlatte',
      'Ein Index fasst viele Aktien zu einer Kennzahl zusammen, zum Beispiel der DAX die 40 größten deutschen Firmen oder der MSCI World rund 1.400 Firmen aus Industrieländern. Er zeigt, wie sich ein ganzer Markt entwickelt.'),
  Lektion('Investmentfonds: aktiv und passiv', 'Fondsmanager, Ausgabeaufschlag, aktive Fonds schlagen den Markt selten, passive Fonds bilden Index nach',
      'Ein Fonds sammelt Geld vieler Anleger und kauft damit viele Wertpapiere. Aktive Fonds lassen einen Manager auswählen – das kostet und gelingt langfristig selten besser als der Markt. Passive Fonds bilden einfach einen Index nach.'),
  Lektion('Der ETF', 'Börsengehandelter Indexfonds, niedrige Kosten, Replikation physisch/synthetisch, worauf achten',
      'Ein ETF (Exchange Traded Fund) ist ein Indexfonds, der an der Börse gehandelt wird. Mit einem einzigen Kauf besitzt du kleine Anteile an hunderten Firmen. ETFs sind meist sehr günstig und deshalb bei Privatanlegern beliebt.'),
  Lektion('Sparplan und Durchschnittskosten', 'Regelmäßig kleine Beträge, Cost-Average-Effekt mit Rechenbeispiel, Disziplin, Sparplan einrichten',
      'Mit einem Sparplan investierst du jeden Monat einen festen Betrag, oft schon ab 25 Euro. Bei niedrigen Kursen bekommst du mehr Anteile, bei hohen weniger. Vor allem nimmt er dir die Frage ab, wann der richtige Zeitpunkt ist.'),
  Lektion('Was Geldanlage kostet', 'Ordergebühren, Spread, laufende Kosten (TER), Depotgebühren, Kosten fressen Rendite – Rechenbeispiel',
      'Kosten entstehen beim Kauf (Ordergebühr, Spread zwischen Kauf- und Verkaufskurs) und laufend (TER bei Fonds, manchmal Depotgebühren). Über viele Jahre machen schon ein Prozent Kosten pro Jahr einen großen Unterschied.'),
  Lektion('Ordertypen: Markt und Limit', 'Market-Order, Limit-Order, Gültigkeit, wann welches sinnvoll ist, Handelsplatz wählen',
      'Mit einer Market-Order kaufst du sofort zum aktuellen Kurs. Mit einer Limit-Order legst du einen Höchstpreis (beim Kauf) oder Mindestpreis (beim Verkauf) fest. Limits schützen vor bösen Überraschungen bei starken Schwankungen.'),
  Lektion('Stop-Loss und Stop-Buy', 'Automatische Verkaufs-/Kaufaufträge, Nutzen und Tücken (Ausstoppen bei kurzen Einbrüchen)',
      'Eine Stop-Loss-Order verkauft automatisch, wenn der Kurs unter eine Schwelle fällt – sie soll Verluste begrenzen. Der Haken: Ein kurzer Kurseinbruch kann den Verkauf auslösen, obwohl sich der Kurs gleich wieder erholt.'),
  Lektion('Anleihen', 'Kredit an Staat oder Firma, Kupon, Laufzeit, Rückzahlung, Bonität, Rating',
      'Mit einer Anleihe leihst du einem Staat oder Unternehmen Geld. Dafür bekommst du regelmäßig Zinsen (Kupon) und am Ende der Laufzeit dein Geld zurück. Je unsicherer der Schuldner, desto höher die Zinsen.'),
  Lektion('Warum Anleihekurse schwanken', 'Steigende Zinsen senken Kurse alter Anleihen, Laufzeit und Zinsrisiko, Beispiel',
      'Steigen die Marktzinsen, werden alte Anleihen mit niedrigerem Zins unattraktiver und ihr Kurs fällt. Sinken die Zinsen, steigt ihr Kurs. Je länger die Restlaufzeit, desto stärker ist dieser Effekt.'),
  Lektion('Inflation und Realrendite', 'Kaufkraftverlust, Realrendite = Rendite minus Inflation, warum Geld auf dem Girokonto schrumpft',
      'Inflation bedeutet, dass Geld an Kaufkraft verliert. Wichtig ist daher die Realrendite: Rendite minus Inflation. Bringt das Sparbuch 1 Prozent bei 2 Prozent Inflation, wird das Geld real jedes Jahr weniger wert.'),
  Lektion('Erst der Notgroschen', 'Rücklage für Notfälle (3–6 Nettogehälter) auf Tagesgeld, warum vor dem Investieren',
      'Bevor du investierst, sollte eine Rücklage für Notfälle auf einem Tagesgeldkonto liegen – oft werden drei bis sechs Monatsnettogehälter empfohlen. So musst du bei einer kaputten Waschmaschine keine Aktien im Minus verkaufen.'),
  Lektion('Der Anlagehorizont', 'Wie lange das Geld liegen kann, kurzfristig vs. langfristig, Historische Daten: lange Zeiträume glätten Schwankungen',
      'Der Anlagehorizont ist die Zeit, die das Geld angelegt bleiben kann. Geld, das du in zwei Jahren brauchst, gehört nicht in Aktien. Über 15 Jahre und mehr haben breit gestreute Aktienanlagen in der Vergangenheit meist gut abgeschnitten.'),
  Lektion('Kaufen und Liegenlassen', 'Buy and Hold, wenig Handeln, Kosten und Steuern sparen, Geduld in Krisen',
      'Bei „Buy and Hold“ kaufst du breit gestreut und lässt die Anlage über Jahre liegen, statt ständig zu handeln. Das spart Kosten und Steuern und verhindert, aus Angst im falschen Moment zu verkaufen.'),
  Lektion('Rebalancing', 'Zielaufteilung halten, z. B. 70/30, einmal im Jahr zurückschichten, Wirkung auf Risiko',
      'Beim Rebalancing stellst du deine geplante Aufteilung wieder her, etwa 70 Prozent Aktien und 30 Prozent Sicheres. Sind Aktien stark gestiegen, verkaufst du etwas davon. So bleibt das Risiko so, wie du es wolltest.'),
  Lektion('Ausschüttend oder thesaurierend?', 'Unterschied bei Fonds/ETFs, Wiederanlage, wann was passt',
      'Ausschüttende Fonds zahlen Erträge wie Dividenden aus, thesaurierende legen sie automatisch wieder an. Wer Vermögen aufbauen will, nimmt oft thesaurierende Fonds; wer regelmäßige Einnahmen möchte, ausschüttende.'),
  Lektion('Steuern auf Kapitalerträge', 'Abgeltungsteuer 25 % plus Soli (ggf. Kirchensteuer), Sparerpauschbetrag 1.000 € (Paare 2.000 €), Freistellungsauftrag',
      'Auf Gewinne und Dividenden fällt in Deutschland Abgeltungsteuer an: 25 Prozent plus Solidaritätszuschlag und gegebenenfalls Kirchensteuer. Bis 1.000 Euro im Jahr (Paare 2.000 Euro) bleiben steuerfrei – dafür bei der Bank einen Freistellungsauftrag stellen.'),
  Lektion('Die Vorabpauschale', 'Steuer bei thesaurierenden Fonds, Basiszins, wie hoch ungefähr, wird später verrechnet',
      'Bei thesaurierenden Fonds verlangt das Finanzamt jedes Jahr eine kleine Vorabpauschale, auch ohne Verkauf. Sie hängt vom Basiszins ab und wird beim späteren Verkauf angerechnet, du zahlst also nicht doppelt.'),
  Lektion('Groß und klein: Marktkapitalisierung', 'Börsenwert = Kurs mal Aktienanzahl, Large/Mid/Small Caps, Chancen und Risiken kleiner Firmen',
      'Die Marktkapitalisierung ist der Börsenwert eines Unternehmens: Aktienkurs mal Zahl der Aktien. Man unterscheidet große (Large Caps), mittlere und kleine Firmen (Small Caps). Kleine Firmen schwanken meist stärker.'),
  Lektion('Bilanz und Gewinn lesen', 'Umsatz, Gewinn, Gewinn- und Verlustrechnung, Bilanz: Vermögen, Schulden, Eigenkapital',
      'Unternehmen veröffentlichen Zahlen: Die Gewinn- und Verlustrechnung zeigt Umsatz und Gewinn, die Bilanz das Vermögen und die Schulden. Wer Einzelaktien kauft, sollte wenigstens diese Grundzahlen kennen.'),
  Lektion('Das Kurs-Gewinn-Verhältnis', 'KGV berechnen, Beispiel, was hohes/niedriges KGV bedeutet, Grenzen der Kennzahl',
      'Das KGV teilt den Aktienkurs durch den Gewinn pro Aktie. Ein KGV von 15 heißt: Du zahlst das 15-Fache des Jahresgewinns. Ein niedriges KGV kann günstig sein – oder ein Zeichen für Probleme.'),
  Lektion('Weitere Kennzahlen', 'Dividendenrendite, Kurs-Buchwert-Verhältnis, Eigenkapitalquote, Verschuldung',
      'Neben dem KGV gibt es weitere Kennzahlen: die Dividendenrendite (Dividende geteilt durch Kurs), das Kurs-Buchwert-Verhältnis und die Eigenkapitalquote. Keine Zahl sagt allein alles – erst zusammen ergeben sie ein Bild.'),
  Lektion('Value und Growth', 'Substanzwerte vs. Wachstumswerte, Beispiele für Merkmale, Stilphasen',
      'Value-Anleger suchen günstig bewertete Firmen mit solider Substanz, Growth-Anleger setzen auf schnell wachsende Unternehmen, für die sie mehr bezahlen. Mal läuft der eine Stil besser, mal der andere.'),
  Lektion('Trends folgen: Momentum', 'Momentum-Effekt, Trendfolge, gleitender Durchschnitt (z. B. 200 Tage), Risiken',
      'Momentum-Strategien kaufen, was zuletzt gut gelaufen ist, in der Hoffnung, dass der Trend anhält. Ein bekanntes Werkzeug ist der 200-Tage-Durchschnitt. Kippt der Trend, drohen allerdings schnelle Verluste.'),
  Lektion('Charts lesen – die Grundlagen', 'Linien- und Kerzencharts, Unterstützung und Widerstand, Volumen, Grenzen der Charttechnik',
      'Ein Chart zeigt den Kursverlauf über die Zeit. Charttechniker suchen darin Muster, etwa Unterstützungen, an denen der Kurs oft dreht. Ob das zuverlässig funktioniert, ist umstritten – als Überblick sind Charts aber nützlich.'),
  Lektion('Der Kopf als Gegner', 'Verlustangst, Herdentrieb, Selbstüberschätzung, Bestätigungsfehler, Gegenmittel',
      'Die größten Fehler macht oft das eigene Gefühl: Angst lässt in Krisen verkaufen, Gier im Hoch kaufen, und viele überschätzen sich. Ein fester Plan und automatische Sparpläne helfen, ruhig zu bleiben.'),
  Lektion('Warum Markt-Timing so schwer ist', 'Die besten Tage verpassen – Beispielrechnung, Zeit im Markt statt Timing',
      'Den perfekten Ein- und Ausstiegszeitpunkt trifft kaum jemand. Die besten Börsentage folgen oft direkt auf die schlechtesten. Wer dann nicht investiert ist, verpasst einen großen Teil der Rendite.'),
  Lektion('Crash und Bärenmarkt', 'Begriffe Korrektur, Bärenmarkt, Crash, historische Beispiele (2000, 2008, 2020), Erholungszeiten, Verhalten',
      'Fallen Kurse um mehr als 20 Prozent, spricht man von einem Bärenmarkt, bei einem schnellen Absturz von einem Crash. Beispiele sind 2008 und 2020. Breit gestreute Märkte haben sich bisher immer wieder erholt, das kann aber Jahre dauern.'),
  Lektion('Gold und Rohstoffe', 'Gold als Krisenschutz?, keine Zinsen/Dividenden, Rohstoff-ETCs, Schwankungen',
      'Gold gilt als Krisenwährung, bringt aber weder Zinsen noch Dividenden – verdient wird nur, wenn der Preis steigt. Rohstoffe wie Öl schwanken stark. Viele Anleger halten Gold, wenn überhaupt, nur als kleine Beimischung.'),
  Lektion('Immobilien an der Börse', 'REITs und Immobilienaktien, Unterschied zur eigenen Wohnung, Zinsabhängigkeit',
      'Statt eine Wohnung zu kaufen, kann man über Immobilienaktien oder REITs an Mieten und Wertsteigerungen teilhaben – schon mit kleinen Beträgen und leicht verkäuflich. Sie reagieren allerdings empfindlich auf steigende Zinsen.'),
  Lektion('Das Währungsrisiko', 'Anlagen in Dollar, Wechselkurs beeinflusst Rendite, Beispiel, Absicherung (Hedging)',
      'Kaufst du US-Aktien, hängt dein Ergebnis auch vom Dollarkurs ab. Fällt der Dollar gegenüber dem Euro, schrumpft der Gewinn in Euro – steigt er, wächst er. Bei breit gestreuten Weltfonds gleicht sich das langfristig oft aus.'),
  Lektion('Derivate: Optionen und Zertifikate', 'Was ein Derivat ist, Optionen, Zertifikate, Emittentenrisiko, Komplexität',
      'Derivate sind Finanzprodukte, deren Preis von etwas anderem abhängt, etwa einer Aktie. Optionen und Zertifikate sind oft kompliziert, haben versteckte Kosten und bei Zertifikaten das Risiko, dass der Herausgeber pleitegeht.'),
  Lektion('Vorsicht Hebel', 'Hebelprodukte, Knock-out, CFDs, Statistik: die meisten Privatanleger verlieren, Totalverlust',
      'Hebelprodukte wie Knock-out-Zertifikate oder CFDs vervielfachen Gewinne – und Verluste. Laut Warnhinweisen der Anbieter verliert die Mehrheit der Privatanleger damit Geld. Für den langfristigen Vermögensaufbau sind sie ungeeignet.'),
  Lektion('Kryptowährungen', 'Bitcoin & Co., extreme Schwankungen, kein Ertrag, Verwahrung, Betrugsmaschen, wenn überhaupt kleine Beimischung',
      'Kryptowährungen wie Bitcoin schwanken extrem und werfen keine Erträge ab; ihr Wert hängt allein von Angebot und Nachfrage ab. Dazu kommen Betrugsmaschen. Wer sie kauft, sollte nur Geld einsetzen, dessen Verlust er verkraften kann.'),
  Lektion('Ein einfaches Weltportfolio', 'Wenige breite ETFs (z. B. Welt + Schwellenländer), Anteil Sicheres nach Risikobereitschaft, Beispielaufteilung',
      'Ein einfaches Depot kann aus ein oder zwei breiten Welt-ETFs bestehen, ergänzt um einen sicheren Teil wie Tagesgeld. Wie groß der Aktienanteil ist, hängt davon ab, wie viel Schwankung du nachts verkraftest.'),
  Lektion('Fürs Alter vorsorgen', 'Rentenlücke, früh anfangen, ETF-Sparplan, Kosten, staatliche Förderungen im Überblick',
      'Die gesetzliche Rente reicht vielen später nicht. Wer früh mit einem breit gestreuten ETF-Sparplan beginnt, profitiert am längsten vom Zinseszins. Schon kleine monatliche Beträge machen über Jahrzehnte viel aus.'),
  Lektion('Geld wieder entnehmen', 'Entnahmeplan, 4-Prozent-Regel und ihre Grenzen, Reihenfolge-Risiko',
      'Später soll das Ersparte wieder ausgezahlt werden. Eine bekannte Faustregel ist die 4-Prozent-Regel: im ersten Jahr 4 Prozent entnehmen, danach an die Inflation anpassen. Sie stammt aus US-Daten und ist keine Garantie.'),
  Lektion('Die häufigsten Anfängerfehler', 'Zu wenig Streuung, Tipps hinterherlaufen, zu hohe Kosten, Panikverkäufe, kein Plan – Rückblick auf die Börsenschule',
      'Typische Fehler: alles auf wenige Aktien setzen, heißen Tipps hinterherlaufen, hohe Kosten übersehen und in Krisen panisch verkaufen. Ein einfacher Plan, breite Streuung und Geduld schlagen die meisten cleveren Ideen.'),
];


const boerseSchema = {
  'boerse': {
    'type': 'object',
    'properties': {
      'titel': {'type': 'string'},
      'text': {'type': 'string'},
      'beispiel': {'type': 'string'},
      'merke': {'type': 'string'},
      'begriffe': {
        'type': 'array',
        'items': {
          'type': 'object',
          'properties': {
            'begriff': {'type': 'string'},
            'erklaerung': {'type': 'string'},
          },
          'required': ['begriff', 'erklaerung'],
          'additionalProperties': false,
        },
      },
    },
    'required': ['titel', 'text', 'beispiel', 'merke', 'begriffe'],
    'additionalProperties': false,
  },
};

String boerseAuftrag(int lektion) {
  final l = lehrplan[lektion];
  return '''
"boerse": Die kleine Börsenschule, Lektion ${lektion + 1} von ${lehrplan.length}: „${l.titel}“ \
(Inhalt: ${l.stichpunkte}). Für jemanden ohne Vorwissen, leicht verständlich, freundlich, mit Alltagsvergleichen. \
"titel" = Titel der Lektion, "text" = 550–700 Wörter Erklärung in mehreren Absätzen (Begriffe, wie man vorgeht, \
Vor- und Nachteile), "beispiel" = ein durchgerechnetes Zahlenbeispiel (100–180 Wörter), "merke" = 1–2 Sätze \
zum Merken, "begriffe" = 4–6 Fachbegriffe mit je einem Satz Erklärung. Sachlich und korrekt (deutsches Recht \
und Steuern, Stand heute), keine Kauf- oder Produktempfehlungen, keine Werbung, keine Renditeversprechen. \
Nicht aus den Meldungen, außer ein aktuelles Ereignis passt als Beispiel.''';
}

/// Inhalt der Börsenseite einer Ausgabe – von der KI oder aus dem Lehrplan.
class Boersenstunde {
  Boersenstunde({
    required this.nr,
    required this.titel,
    required this.text,
    this.beispiel = '',
    this.merke = '',
    this.begriffe = const [],
    this.ausKi = false,
    this.ausblick = const [],
  });

  /// Ohne KI: die nächsten Lektionen in Kurzform (füllt die Seite)
  final List<Lektion> ausblick;

  /// Lektion (ab 1)
  final int nr;
  final String titel, text, beispiel, merke;
  final List<(String, String)> begriffe;
  final bool ausKi;
}

Boersenstunde boersenstunde(Map inhalt, int nummer) {
  final index = (inhalt['boerse_lektion'] as num?)?.toInt() ?? 0;
  final l = lehrplan[index % lehrplan.length];
  final b = inhalt['boerse'];
  if (b is Map && (b['text'] ?? '').toString().trim().isNotEmpty) {
    return Boersenstunde(
      nr: index % lehrplan.length + 1,
      titel: (b['titel'] ?? '').toString().trim().isEmpty ? l.titel : b['titel'].toString().trim(),
      text: b['text'].toString().trim(),
      beispiel: (b['beispiel'] ?? '').toString().trim(),
      merke: (b['merke'] ?? '').toString().trim(),
      begriffe: [
        for (final e in ((b['begriffe'] as List?) ?? []).whereType<Map>())
          if ((e['begriff'] ?? '').toString().trim().isNotEmpty)
            (e['begriff'].toString().trim(), (e['erklaerung'] ?? '').toString().trim()),
      ],
      ausKi: true,
    );
  }
  return Boersenstunde(
    nr: index % lehrplan.length + 1,
    titel: l.titel,
    text: l.kurz,
    ausblick: [for (var k = 1; k <= 12; k++) lehrplan[(index + k) % lehrplan.length]],
  );
}

const boerseHinweis = 'Die Börsenschule erklärt Grundlagen und ist keine Anlageberatung. '
    'Geldanlagen können an Wert verlieren.';
