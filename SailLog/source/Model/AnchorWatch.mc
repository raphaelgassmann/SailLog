import Toybox.Application;
import Toybox.Lang;
import Toybox.System;

//! Die Ankerwache: gemerkter Ankerplatz, Schwojkreis und der Weg, den das
//! Boot seit dem Ankern zurueckgelegt hat.
//!
//! Der Ankerplatz und der Radius ueberleben einen Neustart der App -- wer
//! nachts aufwacht und die App neu oeffnet, soll die Wache noch vorfinden.
//! Der Schwojverlauf nicht: der ist Anschauung, keine Aufzeichnung, und
//! haette den Speicher der Uhr ueber eine Nacht gefuellt.
class AnchorWatch {

    const STORAGE_ACTIVE = "anchorActive";
    const STORAGE_LAT = "anchorLat";
    const STORAGE_LON = "anchorLon";
    const STORAGE_RADIUS = "anchorRadius";

    //! Abstand zwischen zwei Punkten des Schwojverlaufs.
    //!
    //! Nur der Verlauf ist so grob. Abstand, Peilung und der Alarm werden
    //! bei **jeder** GPS-Messung neu gerechnet -- fuer das Muster reicht
    //! eine Minute, fuer die Ueberwachung nicht.
    const TRACK_INTERVAL_S = 60;

    //! Laenge des Verlaufs: 720 Punkte im Minutentakt sind zwoelf Stunden,
    //! also eine ganze Nacht. Danach faellt der aelteste Punkt heraus.
    const TRACK_MAX = 720;

    //! Meter je Breitengrad. Ueber die paar hundert Meter eines
    //! Schwojkreises ist die Kugelform vernachlaessigbar, damit laesst
    //! sich der Versatz mit zwei Multiplikationen rechnen.
    const METRES_PER_DEGREE_LAT = 111320.0d;

    private var _active as Boolean = false;
    private var _lat as Double or Null = null;
    private var _lon as Double or Null = null;
    private var _radiusM as Number = 50;

    // Schwojverlauf als Meter-Versatz zum Ankerplatz, abwechselnd Nord und
    // Ost in einem flachen Array.
    //
    // Umgerechnet wird einmal beim Einfuegen, nicht beim Zeichnen. Vorher
    // lagen hier Koordinaten, und jeder Bildaufbau rechnete fuer jeden
    // Punkt Haversine und Grosskreispeilung -- bei 200 Punkten rund 3000
    // Winkelfunktionen pro Sekunde. Jetzt sind es zwei Multiplikationen
    // je Punkt, und 720 Punkte kosten weniger als vorher 200.
    //
    // Flach statt verschachtelt, weil 720 einzelne Zweier-Arrays deutlich
    // mehr Speicher und Aufraeumarbeit kosten als ein Array mit 1440
    // Zahlen.
    private var _trackNE as Array<Number> = new [TRACK_MAX * 2];

    // Ringpuffer: _trackHead zeigt auf die naechste Schreibstelle. Vorher
    // wurde mit slice() jedes Mal ein neues Array gebaut -- ueber eine
    // Nacht waeren das tausende Allokationen.
    private var _trackCount as Number = 0;
    private var _trackHead as Number = 0;

    private var _lastSampleS as Number = 0;

    // Meter je Laengengrad auf der Breite des Ankerplatzes. Einmal beim
    // Setzen gerechnet, damit im Betrieb kein Kosinus mehr noetig ist.
    private var _metresPerDegreeLon as Double = METRES_PER_DEGREE_LAT;

    // Aktuelle Lage zum Ankerplatz
    private var _distanceM as Float = 0.0;
    private var _bearing as Number = 0;
    private var _outside as Boolean = false;

    // Seit wann das Boot draussen steht, fuer die Eskalation vom Rutteln
    // zum Ton. 0 heisst: es ist drin.
    private var _outsideSince as Number = 0;

    // Quittiert: der Alarm schweigt, bis das Boot wieder in den Kreis
    // zurueckkehrt und ihn erneut verlaesst.
    private var _acknowledged as Boolean = false;

    function initialize() {
        load();
    }

    // ---------------------------------------------------------------
    // Ein- und ausschalten
    // ---------------------------------------------------------------

    //! Ankerwache setzen. Der Platz ist die Position, an der geankert
    //! wurde -- nicht die aktuelle, denn bis zur Eingabe ist das Boot
    //! schon zurueckgefallen.
    function start(lat as Double, lon as Double, radiusM as Number) as Void {
        _active = true;
        _lat = lat;
        _lon = lon;
        _radiusM = radiusM;

        // Meter je Laengengrad schrumpfen mit dem Kosinus der Breite.
        // Einmal hier gerechnet, danach im Betrieb nie wieder.
        _metresPerDegreeLon = METRES_PER_DEGREE_LAT
            * Math.cos(lat * Math.PI / 180.0);

        clearTrack();
        _lastSampleS = 0;
        _outside = false;
        save();
    }

    function stop() as Void {
        _active = false;
        clearTrack();
        _outside = false;
        save();
    }

    function isActive() as Boolean {
        return _active && _lat != null && _lon != null;
    }

    function getRadius() as Number { return _radiusM; }
    function getLatitude() as Double or Null { return _lat; }
    function getLongitude() as Double or Null { return _lon; }
    function getDistance() as Float { return _distanceM; }
    function getBearing() as Number { return _bearing; }

    //! true, solange das Boot ausserhalb des Schwojkreises steht.
    function isOutside() as Boolean { return _outside; }

    //! Anzahl Punkte im Schwojverlauf.
    function getTrackCount() as Number { return _trackCount; }

    //! Nord- und Ostversatz des i-ten Punktes in Metern, aeltester zuerst.
    //!
    //! Zwei Zugriffe statt eines Paares, damit das Zeichnen kein Array je
    //! Punkt anlegen muss.
    function getTrackNorth(i as Number) as Number {
        return _trackNE[trackSlot(i) * 2];
    }

    function getTrackEast(i as Number) as Number {
        return _trackNE[trackSlot(i) * 2 + 1];
    }

    //! Vom Anzeigeindex auf die Stelle im Ringpuffer.
    private function trackSlot(i as Number) as Number {
        if (_trackCount < TRACK_MAX) {
            return i;
        }
        return (_trackHead + i) % TRACK_MAX;
    }

    private function clearTrack() as Void {
        _trackCount = 0;
        _trackHead = 0;
    }

    // ---------------------------------------------------------------
    // Laufende Ueberwachung
    // ---------------------------------------------------------------

    //! Neue Position verarbeiten. Gibt true zurueck, wenn das Boot den
    //! Kreis gerade **verlassen** hat -- nur dann soll Alarm ausgeloest
    //! werden, nicht bei jeder Messung ausserhalb.
    function onPosition(lat as Double, lon as Double, nowSeconds as Number) as Boolean {
        if (!isActive()) {
            return false;
        }

        var anchorLat = _lat as Double;
        var anchorLon = _lon as Double;

        _distanceM = Geo.distance(anchorLat, anchorLon, lat, lon);
        _bearing = Geo.bearing(anchorLat, anchorLon, lat, lon);

        addTrackPoint(lat, lon, nowSeconds);

        var outsideNow = (_distanceM > _radiusM);
        var justLeft = outsideNow && !_outside;
        _outside = outsideNow;

        if (justLeft) {
            _outsideSince = nowSeconds;
        } else if (!outsideNow) {
            // Wieder drin: die Quittierung gilt nur fuer den einen Vorfall,
            // sonst bliebe der Alarm nach dem ersten Mal fuer immer stumm.
            _outsideSince = 0;
            _acknowledged = false;
        }

        return justLeft;
    }

    //! Wie lange das Boot schon draussen steht, in Sekunden.
    function getOutsideSeconds(nowSeconds as Number) as Number {
        if (_outsideSince == 0) {
            return 0;
        }
        return nowSeconds - _outsideSince;
    }

    //! Alarm bestaetigen: er schweigt bis zum naechsten Austritt.
    function acknowledge() as Void {
        _acknowledged = true;
    }

    function isAcknowledged() as Boolean {
        return _acknowledged;
    }

    //! Schwojkreis nachtraeglich aendern, ohne den Ankerplatz zu verlegen.
    //! Genau das will man, wenn sich herausstellt, dass der Kreis zu eng
    //! gewaehlt war -- der Anker liegt ja weiterhin, wo er liegt.
    function setRadius(radiusM as Number) as Void {
        _radiusM = radiusM;
        _acknowledged = false;
        save();
    }

    //! Punkt in den Verlauf aufnehmen, hoechstens alle TRACK_INTERVAL_S.
    //!
    //! Gespeichert wird der Versatz in Metern, nicht die Koordinate: die
    //! Umrechnung kostet hier einmal zwei Multiplikationen und erspart sie
    //! beim Zeichnen bei jedem Bildaufbau erneut.
    private function addTrackPoint(lat as Double, lon as Double,
                                   nowSeconds as Number) as Void {
        if (_trackCount > 0 && nowSeconds - _lastSampleS < TRACK_INTERVAL_S) {
            return;
        }
        _lastSampleS = nowSeconds;

        var anchorLat = _lat as Double;
        var anchorLon = _lon as Double;

        var north = ((lat - anchorLat) * METRES_PER_DEGREE_LAT).toNumber();
        var east = ((lon - anchorLon) * _metresPerDegreeLon).toNumber();

        _trackNE[_trackHead * 2] = north;
        _trackNE[_trackHead * 2 + 1] = east;

        _trackHead = (_trackHead + 1) % TRACK_MAX;
        if (_trackCount < TRACK_MAX) {
            _trackCount++;
        }
    }

    // ---------------------------------------------------------------
    // Speicherung
    // ---------------------------------------------------------------

    private function load() as Void {
        var active = Application.Storage.getValue(STORAGE_ACTIVE);
        if (!(active instanceof Boolean) || !active) {
            return;
        }

        var lat = Application.Storage.getValue(STORAGE_LAT);
        var lon = Application.Storage.getValue(STORAGE_LON);
        var radius = Application.Storage.getValue(STORAGE_RADIUS);

        if (lat instanceof Number && lon instanceof Number) {
            _lat = lat / 100000.0d;
            _lon = lon / 100000.0d;
            _active = true;
        }
        if (radius instanceof Number) {
            _radiusM = radius;
        }
    }

    private function save() as Void {
        Application.Storage.setValue(STORAGE_ACTIVE, _active);
        Application.Storage.setValue(STORAGE_RADIUS, _radiusM);

        var lat = _lat;
        var lon = _lon;
        if (lat != null && lon != null) {
            Application.Storage.setValue(STORAGE_LAT, (lat * 100000.0).toNumber());
            Application.Storage.setValue(STORAGE_LON, (lon * 100000.0).toNumber());
        }
    }
}
