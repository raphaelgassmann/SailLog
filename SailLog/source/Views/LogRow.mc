import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Zeichnet einen Protokolleintrag als Zeilenblock.
//!
//! Gemeinsam genutzt von der vollen Protokollansicht, der Kurzuebersicht
//! auf der Hauptanzeige und den archivierten Toerns, damit alle gleich
//! aussehen und sich Aenderungen nicht an drei Stellen einschleichen.
//!
//! Ein Eintrag braucht zwei Zeilen:
//!
//!   14:32  Tack
//!      6.4kn  127°  1.24nm
//!
//! Bei MOB und "Anchor down" kommt die Position dazu, weiss und auf Hoehe
//! des Titels eingerueckt -- dort ist sie das Wesentliche:
//!
//!   14:32  MOB
//!          47°12.345'N 008°33.210'E
//!      6.4kn  127°  1.24nm
module LogRow {

    //! Hoehe einer Textzeile als Anteil der Displayhoehe.
    const LINE = 0.075;

    //! Abstand zwischen zwei Eintraegen.
    const GAP = 0.025;

    //! Wie hoch dieser Eintrag wird. Die Ansichten brauchen das, um zu
    //! wissen, wie viele Eintraege auf die Seite passen.
    function height(entry as Array<Number>, h as Number) as Float {
        var lines = EventTypes.needsPositionView(LogEntry.typeOf(entry)) ? 3 : 2;
        return h * (LINE * lines + GAP);
    }

    //! Die zweite Zeile eines Eintrags.
    //!
    //! Bei Beobachtungen stehen dort Wind oder Wetter, sonst die Werte des
    //! Schlags. Eine Windmeldung hat keine Leg-Werte -- sie beendet den
    //! Schlag ja nicht -- und "0.0kn 000° 0.00nm" waere schlicht falsch.
    function detailText(entry as Array<Number>) as String {
        var type = LogEntry.typeOf(entry);

        if (type == EventTypes.WIND) {
            return Formatter.degrees(LogEntry.windDirectionOf(entry)) + "°  "
                + LogEntry.windForceOf(entry).format("%d") + " "
                + (WatchUi.loadResource(Rez.Strings.WindBft) as String);
        }

        if (type == EventTypes.WEATHER) {
            return EventTypes.weatherLabel(LogEntry.weatherOf(entry));
        }

        return Formatter.knotsValue(LogEntry.knotsOf(entry)) + "kn  "
            + Formatter.degrees(LogEntry.cogOf(entry)) + "°  "
            + Formatter.nauticalMilesFine(LogEntry.legMetersOf(entry)) + "nm";
    }

    //! Den Eintrag ab y zeichnen. Gibt die verbrauchte Hoehe zurueck.
    function draw(dc as Dc, entry as Array<Number>, y as Numeric,
                  w as Number, h as Number) as Float {
        var type = LogEntry.typeOf(entry);
        var titleX = w * 0.42;
        var line = h * LINE;
        var cursor = y;

        // Zeile 1: Uhrzeit und Art des Eintrags
        dc.setColor(
            (type == EventTypes.MOB) ? Graphics.COLOR_RED : Graphics.COLOR_WHITE,
            Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.14, cursor, Graphics.FONT_XTINY,
            Formatter.timeOfDay(LogEntry.timeOf(entry)), Graphics.TEXT_JUSTIFY_LEFT);
        dc.drawText(titleX, cursor, Graphics.FONT_XTINY,
            EventTypes.label(type), Graphics.TEXT_JUSTIFY_LEFT);
        cursor += line;

        // Zeile 2 nur bei MOB und Anker: die Position, weiss und deutlich
        if (EventTypes.needsPositionView(type)) {
            var text = Formatter.positionCompact(
                LogEntry.latitudeOf(entry), LogEntry.longitudeOf(entry));

            // Eingerueckt auf Hoehe des Titels -- aber nur, solange die
            // Zeile damit noch aufs Display passt. Sonst rutscht sie so
            // weit nach links, wie noetig ist. Auf dem runden Display ist
            // die nutzbare Breite knapp und haengt von der Schrift ab,
            // deshalb wird sie gemessen statt geschaetzt.
            var textWidth = dc.getTextWidthInPixels(text, Graphics.FONT_XTINY);
            var x = titleX;
            var maxX = w - textWidth - w * 0.08;
            if (x > maxX) {
                x = maxX;
            }
            if (x < w * 0.08) {
                x = w * 0.08;
            }

            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, cursor, Graphics.FONT_XTINY, text, Graphics.TEXT_JUSTIFY_LEFT);
            cursor += line;
        }

        // Letzte Zeile: die Werte des Schlags, der hier geendet hat
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.18, cursor, Graphics.FONT_XTINY, detailText(entry),
            Graphics.TEXT_JUSTIFY_LEFT);

        return height(entry, h);
    }
}
