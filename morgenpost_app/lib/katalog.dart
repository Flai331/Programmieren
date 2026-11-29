// Vorgefertigte Quellensammlungen (gleicher Inhalt wie private_zeitung/zeitung/quellen_katalog.yaml).
// Feeds ändern sich ab und zu – auf der Quellen-Seite gibt es dafür den Knopf „Testen“.
import 'modelle.dart';

class Paket {
  const Paket(this.thema, this.name, this.beschreibung, this.rubrik, this.feeds);
  final String thema;
  final String name;
  final String beschreibung;
  final String rubrik;
  final List<Map<String, String>> feeds;

  List<Feed> get feedListe => feeds.map((f) => Feed.fromJson(f)!).toList();
}

const katalog = <Paket>[
  Paket("Allgemein", "Top-Nachrichten Deutschland", "Die wichtigsten Meldungen der großen Nachrichtenhäuser.", "Deutschland & Welt", [{"name": "tagesschau", "url": "https://www.tagesschau.de/index~rss2.xml"}, {"name": "Deutschlandfunk", "url": "https://www.deutschlandfunk.de/nachrichten-100.rss"}, {"name": "SPIEGEL Schlagzeilen", "url": "https://www.spiegel.de/schlagzeilen/index.rss"}, {"name": "ZEIT ONLINE", "url": "https://newsfeed.zeit.de/index"}, {"name": "FAZ", "url": "https://www.faz.net/rss/aktuell/"}, {"name": "Süddeutsche", "url": "https://rss.sueddeutsche.de/rss/Topthemen"}]),
  Paket("Allgemein", "Nur öffentlich-rechtlich", "tagesschau Inland/Ausland und Deutschlandfunk.", "Deutschland & Welt", [{"name": "tagesschau Inland", "url": "https://www.tagesschau.de/inland/index~rss2.xml"}, {"name": "tagesschau Ausland", "url": "https://www.tagesschau.de/ausland/index~rss2.xml"}, {"name": "Deutschlandfunk", "url": "https://www.deutschlandfunk.de/nachrichten-100.rss"}]),
  Paket("Allgemein", "Internationale Presse (englisch)", "Der Blick von außen – wird automatisch übersetzt.", "Internationaler Blick", [{"name": "BBC World", "url": "https://feeds.bbci.co.uk/news/world/rss.xml", "sprache": "en"}, {"name": "The Guardian World", "url": "https://www.theguardian.com/world/rss", "sprache": "en"}, {"name": "NPR News", "url": "https://feeds.npr.org/1001/rss.xml", "sprache": "en"}]),
  Paket("Politik & Wirtschaft", "Politik", "Politikressorts von SPIEGEL und ZEIT.", "Politik", [{"name": "SPIEGEL Politik", "url": "https://www.spiegel.de/politik/index.rss"}, {"name": "ZEIT Politik", "url": "https://newsfeed.zeit.de/politik/index"}]),
  Paket("Politik & Wirtschaft", "Wirtschaft & Finanzen", "Konjunktur, Unternehmen, Börse.", "Wirtschaft", [{"name": "tagesschau Wirtschaft", "url": "https://www.tagesschau.de/wirtschaft/index~rss2.xml"}, {"name": "SPIEGEL Wirtschaft", "url": "https://www.spiegel.de/wirtschaft/index.rss"}, {"name": "Handelsblatt", "url": "https://www.handelsblatt.com/contentexport/feed/schlagzeilen"}]),
  Paket("Technik & Digitales", "Technik-News", "IT, Internet, Gadgets.", "Technik", [{"name": "heise online", "url": "https://www.heise.de/rss/heise-top-atom.xml"}, {"name": "Golem", "url": "https://rss.golem.de/rss.php?feed=RSS2.0"}, {"name": "t3n", "url": "https://t3n.de/rss.xml"}, {"name": "SPIEGEL Netzwelt", "url": "https://www.spiegel.de/netzwelt/index.rss"}]),
  Paket("Technik & Digitales", "Maker, Raspberry Pi & Elektronik", "Basteln, Mikrocontroller, 3D-Druck (teils englisch).", "Werkstatt", [{"name": "Raspberry Pi News", "url": "https://www.raspberrypi.com/news/feed/", "sprache": "en"}, {"name": "Hackaday", "url": "https://hackaday.com/blog/feed/", "sprache": "en"}, {"name": "heise Make", "url": "https://www.heise.de/make/rss/hardware-hacks-atom.xml"}]),
  Paket("Technik & Digitales", "Netzpolitik & Datenschutz", "Digitale Grundrechte, Überwachung, Regulierung.", "Netzpolitik", [{"name": "netzpolitik.org", "url": "https://netzpolitik.org/feed/"}]),
  Paket("Wissen & Umwelt", "Wissenschaft", "Forschung, Medizin, Raumfahrt.", "Wissen", [{"name": "tagesschau Wissen", "url": "https://www.tagesschau.de/wissen/index~rss2.xml"}, {"name": "SPIEGEL Wissenschaft", "url": "https://www.spiegel.de/wissenschaft/index.rss"}, {"name": "scinexx", "url": "https://www.scinexx.de/feed/"}]),
  Paket("Wissen & Umwelt", "Natur, Bienen & Umwelt", "Themensuche über Google News – liefert Artikel aus vielen Medien.", "Natur & Umwelt", [{"name": "Thema: Imkerei", "thema": "Imkerei OR Bienen OR Honigbienen"}, {"name": "Thema: Naturschutz", "thema": "Naturschutz Deutschland"}]),
  Paket("Sport", "Sport allgemein", "Ergebnisse und Schlagzeilen.", "Sport", [{"name": "sportschau", "url": "https://www.sportschau.de/index~rss2.xml"}, {"name": "SPIEGEL Sport", "url": "https://www.spiegel.de/sport/index.rss"}]),
  Paket("Sport", "Fußball", "Bundesliga & Co.", "Fußball", [{"name": "kicker", "url": "https://newsfeed.kicker.de/news/aktuell"}]),
  Paket("Kultur & Leben", "Kultur", "Film, Musik, Bücher.", "Kultur", [{"name": "SPIEGEL Kultur", "url": "https://www.spiegel.de/kultur/index.rss"}, {"name": "ZEIT Kultur", "url": "https://newsfeed.zeit.de/kultur/index"}]),
  Paket("Kultur & Leben", "Gute Nachrichten", "Damit der Morgen nicht nur aus Krisen besteht (englisch).", "Gute Nachrichten", [{"name": "Good News Network", "url": "https://www.goodnewsnetwork.org/feed/", "sprache": "en"}, {"name": "Positive News", "url": "https://www.positive.news/feed/", "sprache": "en"}]),
  Paket("Ehrenamt & Einsatz", "Rettungshunde, Katastrophenschutz & Feuerwehr", "Themensuche über Google News.", "Einsatz & Ehrenamt", [{"name": "Thema: Rettungshunde", "thema": "Rettungshunde OR Rettungshundestaffel"}, {"name": "Thema: Katastrophenschutz", "thema": "Katastrophenschutz OR THW"}]),
  Paket("Regional", "Norddeutschland (NDR)", "Niedersachsen, Hamburg, Schleswig-Holstein.", "Aus der Region", [{"name": "NDR Niedersachsen", "url": "https://www.ndr.de/nachrichten/niedersachsen/index-rss.xml"}, {"name": "NDR Hamburg", "url": "https://www.ndr.de/nachrichten/hamburg/index-rss.xml"}, {"name": "NDR Schleswig-Holstein", "url": "https://www.ndr.de/nachrichten/schleswig-holstein/index-rss.xml"}]),
  Paket("Regional", "Nordrhein-Westfalen (WDR)", "WDR-Nachrichten.", "Aus der Region", [{"name": "WDR", "url": "https://www1.wdr.de/uebersicht-100.feed"}]),
  Paket("Regional", "Hessen (hessenschau)", "hessenschau.de", "Aus der Region", [{"name": "hessenschau", "url": "https://www.hessenschau.de/index.rss"}]),
  Paket("Regional", "Berlin & Brandenburg (rbb24)", "rbb24", "Aus der Region", [{"name": "rbb24", "url": "https://www.rbb24.de/aktuell/index.xml/feed=rss.xml"}]),
  Paket("Regional", "Polizeiberichte Osnabrück, Braunschweig, Bremen", "Pressemeldungen der Polizei über das Presseportal (Blaulicht).", "Polizeiberichte", [{"name": "Polizeiinspektion Osnabrück", "url": "https://www.presseportal.de/rss/dienststelle_104236.rss2"}, {"name": "Polizei Braunschweig", "url": "https://www.presseportal.de/rss/dienststelle_11554.rss2"}, {"name": "Polizei Bremen", "url": "https://www.presseportal.de/rss/dienststelle_35235.rss2"}]),
  Paket("Regional", "Mein Ort (Google News)", "Nach dem Hinzufügen den Ortsnamen im Thema anpassen.", "Aus der Region", [{"name": "Thema: Hannover", "thema": "Hannover"}]),
];
