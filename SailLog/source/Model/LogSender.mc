import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Schickt das Protokoll als lesbaren Text an ntfy.sh, von wo es als
//! Benachrichtigung auf dem Handy landet.
//!
//! Der Weg fuehrt ueber Communications.makeWebRequest: die Uhr nutzt die
//! Internetverbindung des Handys, eine eigene Begleit-App braucht es nicht.
//! Das setzt aber voraus, dass das Handy verbunden ist und Netz hat --
//! auf See ohne Empfang funktioniert es nicht.
//!
//! Der Themenname steht in den App-Einstellungen und nicht im Quelltext:
//! wer ihn kennt, kann alles mitlesen, was dorthin geschickt wird, und im
//! Protokoll stehen Positionen.
class LogSender {

    const URL = "https://ntfy.sh/";

    //! Obergrenze fuer den Text. Ein langer Toern mit 300 Eintraegen waere
    //! sonst zweistellig kilobytegross, und weder die Anfrage noch eine
    //! Benachrichtigung auf dem Handy sind dafuer gedacht. Die juengsten
    //! Eintraege haben Vorrang.
    const MAX_CHARS = 3000;

    private var _model as SailLogModel;
    private var _busy as Boolean = false;

    function initialize(model as SailLogModel) {
        _model = model;
    }

    //! Ein Protokoll verschicken -- den laufenden Toern oder einen aus
    //! dem Archiv. Die Eintraege kommen von aussen, damit beides denselben
    //! Weg nimmt.
    function send(entries as Array<Array<Number>>) as Void {
        if (_busy) {
            return;
        }

        // Ohne Einstellung wird beim ersten Mal ein Name erzeugt, es gibt
        // also immer ein Thema.
        var topic = NtfyTopic.get();

        // Ohne Handyverbindung geht nichts. Das vorher zu pruefen spart
        // den Fehlschlag und die Wartezeit darauf.
        var settings = System.getDeviceSettings();
        if (!settings.phoneConnected) {
            _model.showMessage(WatchUi.loadResource(Rez.Strings.MsgNoPhone) as String);
            return;
        }

        if (entries.size() == 0) {
            _model.showMessage(WatchUi.loadResource(Rez.Strings.LogEmpty) as String);
            return;
        }

        _busy = true;
        _model.showMessage(WatchUi.loadResource(Rez.Strings.MsgSending) as String);

        // Bei einem geschuetzten Thema kommt der Token als Bearer mit.
        // Ist keiner gesetzt, geht die Anfrage ohne -- dann muss das Thema
        // offen sein, und dann kann es jeder mitlesen, der es kennt.
        // X-Markdown laesst ntfy den Codeblock als Tabelle in Monospace
        // rendern. Das wirkt nur im Web-App -- die Handy-Apps zeigen
        // weiterhin reinen Text, dort sieht man die Backticks.
        var headers = {
            "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON,
            "X-Markdown" => "true"
        };

        var token = Application.Properties.getValue("ntfyToken");
        if (token instanceof String && (token as String).length() > 0) {
            headers["Authorization"] = "Bearer " + token;
        }

        // ntfy nimmt Thema und Text als JSON entgegen. Ein roher Textkoerper
        // ginge nicht: makeWebRequest erlaubt als Parameter nur ein
        // Dictionary.
        Communications.makeWebRequest(
            URL,
            {
                "topic" => topic,
                "title" => WatchUi.loadResource(Rez.Strings.AppName) as String,
                "message" => buildText(entries)
            },
            {
                :method => Communications.HTTP_REQUEST_METHOD_POST,
                :headers => headers,
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            },
            method(:onResponse)
        );
    }

    function onResponse(responseCode as Number, data as Dictionary or String or Null) as Void {
        _busy = false;

        if (responseCode == 200) {
            _model.showMessage(WatchUi.loadResource(Rez.Strings.MsgSent) as String);
            return;
        }

        // Der Code hilft beim Nachsehen, was schiefging.
        _model.showMessageDetail(
            WatchUi.loadResource(Rez.Strings.MsgSendFailed) as String,
            responseCode.format("%d"));
    }

    // Spaltenraster der Tabelle. Alle Zeitangaben stehen auf Spalte 0,
    // Leg-Zeilen auf 2, Koordinaten auf 8.
    const COL_SOG = 10;   // Feldbreite der SOG-Spalte
    const COL_COG = 10;   // Feldbreite der COG-Spalte
    const TABLE_WIDTH = 32;

    //! Das Protokoll als Tabelle, so aufbereitet, dass es sich direkt ins
    //! Logbuch uebertragen laesst.
    //!
    //! Aufbau je Schlag:
    //!
    //!   21:12 ▸ Sails up                 das Manoever, das ihn einleitet
    //!     1   5.2 kn    091°   2.10 nm   seine Durchschnittswerte
    //!   22:40 ▸ Wind     270° 4 Bft      was waehrend des Schlags notiert wurde
    //!
    //! Ein Punkt, der beim Lesen der Daten leicht in die Irre fuehrt: ein
    //! Protokolleintrag **schliesst** den Schlag ab, der gerade lief. Seine
    //! Werte gehoeren also zum Zeitraum davor. In dieser Darstellung steht
    //! die Leg-Zeile aber unter dem Manoever, das den Schlag eroeffnet --
    //! die Werte kommen deshalb aus dem **naechsten** Manoevereintrag.
    private function buildText(entries as Array<Array<Number>>) as String {
        var lines = [] as Array<String>;
        var legNumber = 0;
        var lastDay = 0;

        for (var i = 0; i < entries.size(); i++) {
            var entry = entries[i];
            var time = LogEntry.timeOf(entry);
            var type = LogEntry.typeOf(entry);

            // Tagwechsel als Trennlinie, bevor der erste Eintrag des neuen
            // Tages kommt. Der allererste Tag bekommt keine, der steht
            // schon in der Kopfzeile.
            var day = Formatter.dayKey(time);
            if (lastDay != 0 && day != lastDay) {
                lines.add(daySeparator(time));
            }
            lastDay = day;

            if (EventTypes.isObservation(type)) {
                lines.add(observationLine(entry));
                continue;
            }

            lines.add(Formatter.timeOfDay(time) + " ▸ " + EventTypes.label(type));

            // Bei MOB und Anker ist die Position das Wesentliche.
            if (EventTypes.needsPositionView(type)) {
                lines.add("        " + Formatter.positionCompact(
                    LogEntry.latitudeOf(entry), LogEntry.longitudeOf(entry)));
            }

            // Die Werte des Schlags, den dieses Manoever eroeffnet, stehen
            // im naechsten Manoevereintrag.
            legNumber++;
            var next = nextManoeuvre(entries, i);
            if (next != null) {
                lines.add(legLine(legNumber,
                    Formatter.knotsValue(LogEntry.knotsOf(next)),
                    Formatter.degrees(LogEntry.cogOf(next)),
                    Formatter.nauticalMilesFine(LogEntry.legMetersOf(next))));
            } else {
                // Der letzte Schlag laeuft noch: seine Werte kommen aus den
                // laufenden Durchschnitten, nicht aus einem Eintrag.
                lines.add(legLine(legNumber,
                    Formatter.knotsValue(_model.getLegKnots()),
                    Formatter.degrees(_model.getLegCog()),
                    Formatter.nauticalMilesFine(_model.getLegMeters())));
            }
        }

        return header(entries, legNumber) + join(lines);
    }

    //! Kopfzeile mit Datum oder Zeitspanne, Gesamtdistanz und Anzahl Schlaege.
    private function header(entries as Array<Array<Number>>, legs as Number) as String {
        var firstDay = Formatter.dateFull(LogEntry.timeOf(entries[0]));
        var lastTime = LogEntry.timeOf(entries[entries.size() - 1]);

        var title = firstDay;
        if (Formatter.dayKey(LogEntry.timeOf(entries[0])) != Formatter.dayKey(lastTime)) {
            // Ueber mehrere Tage: Spanne statt eines einzelnen Datums.
            title = Formatter.dayLabel(LogEntry.timeOf(entries[0])) + "–"
                + Formatter.dateFull(lastTime);
        }

        return "```\nSailLog  " + title + "\n"
            + "Total " + Formatter.nauticalMiles(_model.getDistance()) + " nm  ·  "
            + legs.format("%d") + " legs\n\n"
            + "      " + pad("SOG", COL_SOG) + pad("COG", COL_COG) + "Dist\n"
            + repeat("─", TABLE_WIDTH) + "\n";
    }

    //! Die Zeile mit den Durchschnittswerten eines Schlags.
    private function legLine(number as Number, sog as String, cog as String,
                             dist as String) as String {
        return pad("  " + number.format("%d"), 5) + " "
            + pad(sog + " kn", COL_SOG)
            + pad(cog + "°", COL_COG)
            + dist + " nm";
    }

    //! Wind oder Wetter, auf derselben Zeitspalte wie die Manoever.
    private function observationLine(entry as Array<Number>) as String {
        var line = Formatter.timeOfDay(LogEntry.timeOf(entry)) + " ▸ ";

        if (LogEntry.typeOf(entry) == EventTypes.WIND) {
            return line + pad(EventTypes.label(EventTypes.WIND), 9)
                + Formatter.degrees(LogEntry.windDirectionOf(entry)) + "° "
                + LogEntry.windForceOf(entry).format("%d") + " Bft";
        }

        return line + pad(EventTypes.label(EventTypes.WEATHER), 9)
            + EventTypes.weatherLabel(LogEntry.weatherOf(entry));
    }

    //! Trennlinie beim Tagwechsel, mittig das neue Datum.
    private function daySeparator(time as Number) as String {
        var label = " " + Formatter.dayLabel(time) + " ";
        var dashes = (TABLE_WIDTH - label.length()) / 2;
        return repeat("─", dashes) + label + repeat("─", dashes);
    }

    //! Der naechste Eintrag nach i, der einen Schlag abschliesst.
    //! Beobachtungen werden uebersprungen, sie beenden keinen.
    private function nextManoeuvre(entries as Array<Array<Number>>,
                                   i as Number) as Array<Number> or Null {
        for (var j = i + 1; j < entries.size(); j++) {
            if (!EventTypes.isObservation(LogEntry.typeOf(entries[j]))) {
                return entries[j];
            }
        }
        return null;
    }

    // ---------------------------------------------------------------
    // Textwerkzeuge
    //
    // Monkey C kann Strings nicht auf eine Breite auffuellen, format()
    // gilt nur fuer Zahlen. Die Tabelle steht aber nur, wenn jede Spalte
    // an derselben Stelle beginnt.
    // ---------------------------------------------------------------

    private function pad(text as String, width as Number) as String {
        var result = text;
        while (result.length() < width) {
            result += " ";
        }
        return result;
    }

    private function repeat(text as String, count as Number) as String {
        var result = "";
        for (var i = 0; i < count; i++) {
            result += text;
        }
        return result;
    }

    //! Zeilen zusammenfuegen und dabei die Obergrenze einhalten.
    //!
    //! Passt nicht alles hinein, fallen die **aeltesten** Zeilen weg: beim
    //! Nachtragen ins Logbuch ist das Jüngste das Wichtigere.
    private function join(lines as Array<String>) as String {
        var body = "\n```";
        var used = body.length();

        for (var i = lines.size() - 1; i >= 0; i--) {
            var line = lines[i] + "\n";
            if (used + line.length() > MAX_CHARS) {
                body = "...\n" + body;
                break;
            }
            body = line + body;
            used += line.length();
        }

        return body;
    }
}
