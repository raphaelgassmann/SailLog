import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

//! Wandelt Rohwerte in die Darstellung um, die an Bord ueblich ist:
//! Knoten, Seemeilen, Grad und Koordinaten als Grad + Dezimalminuten.
//!
//! Alle Funktionen vertragen null und liefern dann Platzhalter-Striche.
//! So muss keine View selbst auf fehlende GPS-Daten pruefen.
module Formatter {

    // Meter pro Sekunde -> Knoten (1 kn = 1852 m/h)
    const MS_TO_KNOTS = 1.943844;
    // Meter -> Seemeilen
    const M_TO_NM = 1.0 / 1852.0;

    //! Geschwindigkeit in Knoten, eine Nachkommastelle: "6.4"
    function knots(speedMs as Float or Null) as String {
        if (speedMs == null) {
            return "--.-";
        }
        return (speedMs * MS_TO_KNOTS).format("%.1f");
    }

    //! Wie knots(), aber fuer Werte, die bereits in Knoten vorliegen --
    //! etwa die im Protokoll gespeicherten Leg-Durchschnitte.
    function knotsValue(kn as Float or Null) as String {
        if (kn == null) {
            return "--.-";
        }
        return kn.format("%.1f");
    }

    //! Distanz in Seemeilen, eine Nachkommastelle: "12.4"
    function nauticalMiles(meters as Float or Null) as String {
        if (meters == null) {
            return "--.-";
        }
        return (meters * M_TO_NM).format("%.1f");
    }

    //! Distanz in Seemeilen mit zwei Nachkommastellen: "0.42".
    //! Fuer Leg-Laengen gedacht, die oft unter einer Seemeile liegen --
    //! mit nur einer Stelle waere dort zu vieles einfach "0.4".
    function nauticalMilesFine(meters as Number or Null) as String {
        if (meters == null) {
            return "-.--";
        }
        return (meters * M_TO_NM).format("%.2f");
    }

    //! Kurs in Grad, immer dreistellig: "007" / "127"
    function degrees(deg as Number or Null) as String {
        if (deg == null) {
            return "---";
        }
        return deg.format("%03d");
    }

    //! Laufzeit aus Millisekunden: "01:23:45"
    function duration(millis as Number or Null) as String {
        if (millis == null) {
            return "0:00:00";
        }
        var total = millis / 1000;
        var h = total / 3600;
        var m = (total % 3600) / 60;
        var s = total % 60;
        return Lang.format("$1$:$2$:$3$", [h.format("%d"), m.format("%02d"), s.format("%02d")]);
    }

    //! Aktuelle Uhrzeit der Uhr: "14:32"
    function clock() as String {
        var t = System.getClockTime();
        return Lang.format("$1$:$2$", [t.hour.format("%02d"), t.min.format("%02d")]);
    }

    //! Uhrzeit eines gespeicherten Eintrags: "14:32".
    //! Erwartet Sekunden seit der Epoche, wie Time.now().value() sie liefert.
    function timeOfDay(epochSeconds as Number) as String {
        var info = Time.Gregorian.info(new Time.Moment(epochSeconds), Time.FORMAT_SHORT);
        return Lang.format("$1$:$2$", [info.hour.format("%02d"), info.min.format("%02d")]);
    }

    //! Datum und Uhrzeit eines Toernbeginns: "20.09. 14:32".
    //! Fuer die Liste der archivierten Toerns -- das Jahr laesst sich weg,
    //! so alt werden die aufbewahrten Toerns nicht.
    function dateShort(epochSeconds as Number) as String {
        var info = Time.Gregorian.info(new Time.Moment(epochSeconds), Time.FORMAT_SHORT);
        return Lang.format("$1$.$2$. $3$:$4$", [
            info.day.format("%02d"),
            info.month.format("%02d"),
            info.hour.format("%02d"),
            info.min.format("%02d")
        ]);
    }

    //! Der Tag als vergleichbare Zahl: 20260921.
    //! Damit laesst sich ein Tagwechsel erkennen, ohne drei Felder einzeln
    //! zu vergleichen.
    function dayKey(epochSeconds as Number) as Number {
        var info = Time.Gregorian.info(new Time.Moment(epochSeconds), Time.FORMAT_SHORT);
        return info.year * 10000 + info.month * 100 + info.day;
    }

    //! Tag und Monat: "22.09." -- fuer die Trennlinie beim Tagwechsel.
    function dayLabel(epochSeconds as Number) as String {
        var info = Time.Gregorian.info(new Time.Moment(epochSeconds), Time.FORMAT_SHORT);
        return info.day.format("%02d") + "." + info.month.format("%02d") + ".";
    }

    //! Vollstaendiges Datum: "21.09.2026".
    function dateFull(epochSeconds as Number) as String {
        var info = Time.Gregorian.info(new Time.Moment(epochSeconds), Time.FORMAT_SHORT);
        return info.day.format("%02d") + "." + info.month.format("%02d") + "."
            + info.year.format("%04d");
    }

    //! Uhrzeit ohne Trennzeichen: "1432".
    //! Fuer die Zusammenfassung in der FIT-Datei, wo jedes Byte zaehlt.
    function timeOfDayCompact(epochSeconds as Number) as String {
        var info = Time.Gregorian.info(new Time.Moment(epochSeconds), Time.FORMAT_SHORT);
        return info.hour.format("%02d") + info.min.format("%02d");
    }

    //! Uhrzeit inklusive Sekunden: "14:32:07"
    function clockWithSeconds() as String {
        var t = System.getClockTime();
        return Lang.format("$1$:$2$:$3$",
            [t.hour.format("%02d"), t.min.format("%02d"), t.sec.format("%02d")]);
    }

    //! Breitengrad als "47°12.345' N" -- zweistellige Grad, mehr als 90
    //! gibt es nicht.
    function latitude(lat as Double or Null) as String {
        return degreesMinutes(lat, "N", "S", "%02d");
    }

    //! Laengengrad als "008°33.210' E".
    //!
    //! Drei Stellen, auch bei einstelligen Graden: so steht es auf Seekarten
    //! und in jedem Funkspruch. "8°" waere zwar dieselbe Zahl, aber an Bord
    //! unueblich und beim Vorlesen missverstaendlich.
    function longitude(lon as Double or Null) as String {
        return degreesMinutes(lon, "E", "W", "%03d");
    }

    //! Beide Koordinaten in einer Zeile, ohne Leerzeichen vor der
    //! Himmelsrichtung: "47°12.345'N 008°33.210'E".
    //! Fuer die Protokollliste, wo die Zeile knapp ist.
    function positionCompact(lat as Double or Null, lon as Double or Null) as String {
        if (lat == null || lon == null) {
            return "--°--.---' --°--.---'";
        }
        return compactDegreesMinutes(lat, "N", "S", "%02d") + " "
            + compactDegreesMinutes(lon, "E", "W", "%03d");
    }

    //! Wie degreesMinutes, aber ohne Leerzeichen vor der Himmelsrichtung.
    function compactDegreesMinutes(value as Double, positive as String,
                                   negative as String,
                                   degreeFormat as String) as String {
        var hemisphere = positive;
        var v = value;
        if (v < 0.0) {
            hemisphere = negative;
            v = -v;
        }

        var deg = v.toNumber();
        var minutes = (v - deg) * 60.0;
        var minutesText = minutes.format("%.3f");
        if (minutes < 10.0) {
            minutesText = "0" + minutesText;
        }

        return Lang.format("$1$°$2$'$3$",
            [deg.format(degreeFormat), minutesText, hemisphere]);
    }

    //! Grad + Dezimalminuten, das an Bord uebliche Format.
    //! Beispiel: 47.20575 -> "47°12.345' N"
    //! degreeFormat steuert die Stellenzahl der Grade: "%02d" fuer die
    //! Breite, "%03d" fuer die Laenge.
    function degreesMinutes(value as Double or Null, positive as String,
                            negative as String, degreeFormat as String) as String {
        if (value == null) {
            return "--°--.---'";
        }

        // Vorzeichen bestimmt die Himmelsrichtung, gerechnet wird mit dem Betrag.
        var hemisphere = positive;
        var v = value;
        if (v < 0.0) {
            hemisphere = negative;
            v = -v;
        }

        var deg = v.toNumber();
        var minutes = (v - deg) * 60.0;

        // Minuten immer zweistellig vor dem Komma ("07.500" statt "7.500"),
        // damit die Spalte auf dem Display nicht springt.
        var minutesText = minutes.format("%.3f");
        if (minutes < 10.0) {
            minutesText = "0" + minutesText;
        }

        return Lang.format("$1$°$2$' $3$",
            [deg.format(degreeFormat), minutesText, hemisphere]);
    }
}
