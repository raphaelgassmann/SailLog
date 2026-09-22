import Toybox.Lang;

//! Aufbau eines Protokolleintrags und Zugriff auf seine Felder.
//!
//! Ein Eintrag ist ein flaches Array aus sieben Zahlen, kein Dictionary --
//! auf der Uhr ist Speicher knapp, und ein Dictionary wuerde pro Eintrag
//! die Schluessel mitschleppen:
//!
//!   [typ, zeitstempel, lat_e5, lon_e5, sog_x10, cog, leg_meter]
//!
//! Koordinaten sind mit 100000 multipliziert und als ganze Zahl abgelegt
//! (rund 1 m Aufloesung), die Geschwindigkeit mit 10 (0.1 kn). Beides passt
//! damit in Integer statt Floats.
//!
//! Warum ein Modul und keine Methoden auf LogBook: archivierte Toerns
//! liegen als blosses Array im Speicher, ohne LogBook-Instanz drumherum.
//! Als Modul sind die Zugriffe fuer beide Faelle dieselben.
module LogEntry {

    // Positionen im Eintrags-Array
    const IDX_TYPE = 0;
    const IDX_TIME = 1;
    const IDX_LAT = 2;
    const IDX_LON = 3;
    const IDX_SOG = 4;
    const IDX_COG = 5;
    const IDX_DIST = 6;

    // Nur bei Beobachtungen belegt. Welcher Typ der Eintrag ist, sagt
    // schon IDX_TYPE -- deshalb braucht es keinen eigenen Wert fuer
    // "nicht gesetzt", und aeltere Eintraege duerfen hier 0 stehen haben.
    const IDX_WIND_DIR = 7;   // Grad, rechtweisend
    const IDX_WIND_BFT = 8;   // Beaufort 0..12
    const IDX_WEATHER = 9;    // Code aus EventTypes.weatherList()

    //! Anzahl Felder pro Eintrag. Wird beim Laden gebraucht, um aeltere
    //! Aufzeichnungen zu erkennen, die noch weniger Felder hatten.
    const FIELDS = 10;

    //! Steht im Feld COG, wenn kein brauchbarer Kurs vorlag.
    const COG_UNKNOWN = -1;

    function typeOf(entry as Array<Number>) as Number {
        return entry[IDX_TYPE];
    }

    function timeOf(entry as Array<Number>) as Number {
        return entry[IDX_TIME];
    }

    //! Breitengrad als Grad, oder null wenn keine Position vorlag.
    function latitudeOf(entry as Array<Number>) as Double or Null {
        if (entry[IDX_LAT] == 0 && entry[IDX_LON] == 0) {
            return null;
        }
        return entry[IDX_LAT] / 100000.0d;
    }

    function longitudeOf(entry as Array<Number>) as Double or Null {
        if (entry[IDX_LAT] == 0 && entry[IDX_LON] == 0) {
            return null;
        }
        return entry[IDX_LON] / 100000.0d;
    }

    //! Geschwindigkeit in Knoten.
    function knotsOf(entry as Array<Number>) as Float {
        return entry[IDX_SOG] / 10.0;
    }

    //! Kurs in Grad, oder null wenn beim Eintrag keiner bekannt war.
    function cogOf(entry as Array<Number>) as Number or Null {
        var cog = entry[IDX_COG];
        return (cog == COG_UNKNOWN) ? null : cog;
    }

    //! Laenge des Legs in Metern, das mit diesem Eintrag geendet hat.
    function legMetersOf(entry as Array<Number>) as Number {
        return entry[IDX_DIST];
    }

    function windDirectionOf(entry as Array<Number>) as Number {
        return entry[IDX_WIND_DIR];
    }

    function windForceOf(entry as Array<Number>) as Number {
        return entry[IDX_WIND_BFT];
    }

    function weatherOf(entry as Array<Number>) as Number {
        return entry[IDX_WEATHER];
    }

    //! Einen Eintrag aus Rohwerten bauen. Die Beobachtungsfelder bleiben
    //! leer; sie werden nur bei Wind- und Wettereintraegen gesetzt.
    function create(type as Number, timestamp as Number,
                    lat as Double or Null, lon as Double or Null,
                    knots as Float, cog as Number or Null,
                    legMeters as Number) as Array<Number> {
        return [
            type,
            timestamp,
            (lat == null) ? 0 : (lat * 100000.0).toNumber(),
            (lon == null) ? 0 : (lon * 100000.0).toNumber(),
            (knots * 10.0).toNumber(),
            (cog == null) ? COG_UNKNOWN : cog,
            legMeters,
            0,
            0,
            0
        ] as Array<Number>;
    }

    //! Fehlende Felder aelterer Aufzeichnungen mit 0 auffuellen.
    //! Ohne das wuerde jeder Zugriff auf ein neues Feld die App abstuerzen
    //! lassen, sobald sie ein gespeichertes Protokoll aus einer aelteren
    //! Version liest.
    function migrate(entries as Array<Array<Number>>) as Array<Array<Number>> {
        for (var i = 0; i < entries.size(); i++) {
            while (entries[i].size() < FIELDS) {
                entries[i].add(0);
            }
        }
        return entries;
    }
}
