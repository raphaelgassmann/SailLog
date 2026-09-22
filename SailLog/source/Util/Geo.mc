import Toybox.Lang;
import Toybox.Math;

//! Peilung und Entfernung zwischen zwei Positionen.
//!
//! Gebraucht wird das fuer "Mann ueber Bord": von der aktuellen Position
//! zurueck zu der, an der die Person ueber Bord ging.
module Geo {

    //! Erdradius in Metern (mittlerer Radius).
    const EARTH_RADIUS_M = 6371000.0;

    //! Rechtweisende Peilung von einer Position zur anderen, in Grad
    //! (0 = Nord, im Uhrzeigersinn).
    //!
    //! Gerechnet wird die Anfangspeilung des Grosskreises. Ueber die paar
    //! hundert Meter eines MOB-Manoevers ist der Unterschied zur einfachen
    //! Rechnung ohnehin verschwindend, aber die Formel ist auch fuer
    //! groessere Abstaende richtig.
    function bearing(fromLat as Double, fromLon as Double,
                     toLat as Double, toLon as Double) as Number {
        var lat1 = toRadians(fromLat);
        var lat2 = toRadians(toLat);
        var dLon = toRadians(toLon - fromLon);

        var y = Math.sin(dLon) * Math.cos(lat2);
        var x = Math.cos(lat1) * Math.sin(lat2)
                - Math.sin(lat1) * Math.cos(lat2) * Math.cos(dLon);

        var deg = (Math.atan2(y, x) * 180.0 / Math.PI).toNumber();
        return ((deg % 360) + 360) % 360;
    }

    //! Entfernung zwischen zwei Positionen in Metern (Haversine).
    function distance(fromLat as Double, fromLon as Double,
                      toLat as Double, toLon as Double) as Float {
        var lat1 = toRadians(fromLat);
        var lat2 = toRadians(toLat);
        var dLat = toRadians(toLat - fromLat);
        var dLon = toRadians(toLon - fromLon);

        var sinLat = Math.sin(dLat / 2.0);
        var sinLon = Math.sin(dLon / 2.0);

        var a = sinLat * sinLat + Math.cos(lat1) * Math.cos(lat2) * sinLon * sinLon;
        var c = 2.0 * Math.atan2(Math.sqrt(a), Math.sqrt(1.0 - a));

        return (EARTH_RADIUS_M * c).toFloat();
    }

    function toRadians(degrees as Double) as Double {
        return degrees * Math.PI / 180.0;
    }
}
