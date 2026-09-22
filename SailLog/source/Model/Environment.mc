import Toybox.Activity;
import Toybox.Lang;
import Toybox.Position;
import Toybox.SensorHistory;
import Toybox.Time;
import Toybox.Weather;

//! Umgebungsdaten, die beim Segeln zaehlen, aber nichts mit der
//! Aufzeichnung zu tun haben: das naechste Sonnenereignis und der
//! Luftdruck mit seiner Tendenz.
//!
//! Beides ist nicht auf jedem Geraet vorhanden, deshalb wird ueberall mit
//! `has` geprueft und im Zweifel null geliefert. Die Anzeige kommt damit
//! zurecht.
class Environment {

    // Tendenz des Luftdrucks
    enum Trend {
        TREND_UNKNOWN = 0,
        TREND_FALLING = 1,
        TREND_STEADY = 2,
        TREND_RISING = 3
    }

    //! Ueber diesen Zeitraum wird die Tendenz gebildet. Drei Stunden sind
    //! das Intervall, in dem auch der Seewetterbericht die Tendenz angibt.
    const TREND_PERIOD_S = 3 * 3600;

    //! Ab dieser Aenderung in hPa gilt der Druck als fallend oder steigend.
    //! Darunter ist es Rauschen -- ein Barometer schwankt schon, wenn man
    //! die Uhr eine Etage hoeher traegt.
    const TREND_THRESHOLD_HPA = 1.0;

    // Sonnenzeiten sind teuer zu rechnen und aendern sich langsam. Deshalb
    // gecacht und nur alle paar Minuten erneuert.
    private var _sunIsSunrise as Boolean = false;
    private var _sunMoment as Time.Moment or Null = null;
    private var _sunCheckedAt as Number = 0;

    // Druck, ebenfalls nicht im Sekundentakt neu aus der Historie gelesen.
    private var _pressureHpa as Float or Null = null;
    private var _trend as Trend = TREND_UNKNOWN;
    private var _trendDeltaHpa as Float = 0.0;
    private var _pressureCheckedAt as Number = 0;

    function initialize() {
    }

    // ---------------------------------------------------------------
    // Sonne
    // ---------------------------------------------------------------

    //! Das naechste Sonnenereignis neu bestimmen, hoechstens alle 10 Minuten.
    //! location darf null sein, dann passiert nichts.
    function updateSun(location as Position.Location or Null, nowSeconds as Number) as Void {
        if (location == null) {
            return;
        }
        if (_sunMoment != null && nowSeconds - _sunCheckedAt < 600) {
            return;
        }
        _sunCheckedAt = nowSeconds;

        if (!(Weather has :getSunrise) || !(Weather has :getSunset)) {
            return;
        }

        var now = Time.now();
        var sunrise = Weather.getSunrise(location, now);
        var sunset = Weather.getSunset(location, now);

        // Der naechste noch bevorstehende Termin gewinnt. Liegen beide
        // hinter uns, ist es der Sonnenaufgang von morgen.
        if (sunrise != null && sunrise.greaterThan(now)) {
            _sunIsSunrise = true;
            _sunMoment = sunrise;
            return;
        }
        if (sunset != null && sunset.greaterThan(now)) {
            _sunIsSunrise = false;
            _sunMoment = sunset;
            return;
        }

        var tomorrow = now.add(new Time.Duration(24 * 3600));
        var nextSunrise = Weather.getSunrise(location, tomorrow);
        if (nextSunrise != null) {
            _sunIsSunrise = true;
            _sunMoment = nextSunrise;
        }
    }

    //! Zeitpunkt des naechsten Sonnenereignisses, oder null.
    function getSunMoment() as Time.Moment or Null {
        return _sunMoment;
    }

    //! true, wenn als naechstes die Sonne aufgeht, false bei Untergang.
    function isSunrise() as Boolean {
        return _sunIsSunrise;
    }

    // ---------------------------------------------------------------
    // Mond
    // ---------------------------------------------------------------

    //! Ein bekannter Neumond als Bezugspunkt: 6. Januar 2000, 18:14 UTC,
    //! als Sekunden seit der Epoche.
    const NEW_MOON_EPOCH = 947182440;

    //! Synodischer Monat in Sekunden (29.530588853 Tage) -- die Zeit von
    //! Neumond zu Neumond.
    const SYNODIC_S = 2551443;

    //! Mondphase als Anteil zwischen 0 und 1: 0 ist Neumond, 0.25 das
    //! erste Viertel, 0.5 Vollmond, 0.75 das letzte Viertel.
    //!
    //! Connect IQ kennt dazu nichts, also gerechnet. Der Rest wird auf
    //! Number-Ebene gebildet, damit die grossen Sekundenwerte nicht in
    //! Genauigkeitsprobleme laufen.
    function getMoonPhase(nowSeconds as Number) as Float {
        var elapsed = nowSeconds - NEW_MOON_EPOCH;
        var position = elapsed % SYNODIC_S;

        // Vor dem Bezugsneumond waere der Rest negativ.
        if (position < 0) {
            position += SYNODIC_S;
        }

        return position / SYNODIC_S.toFloat();
    }

    // ---------------------------------------------------------------
    // Luftdruck
    // ---------------------------------------------------------------

    //! Druck und Tendenz neu bestimmen, hoechstens alle 60 Sekunden.
    function updatePressure(nowSeconds as Number) as Void {
        if (_pressureHpa != null && nowSeconds - _pressureCheckedAt < 60) {
            return;
        }
        _pressureCheckedAt = nowSeconds;

        // Aktueller Wert kommt aus der Aktivitaet, in Pascal.
        var pressurePa = Activity.getActivityInfo().ambientPressure;
        if (pressurePa != null) {
            _pressureHpa = pressurePa / 100.0;
        }

        updateTrend();
    }

    //! Tendenz aus der Druckhistorie der letzten Stunden.
    private function updateTrend() as Void {
        if (!(Toybox has :SensorHistory) || !(SensorHistory has :getPressureHistory)) {
            return;
        }

        // getPressureHistory liefert auf diesem Geraet immer einen Iterator,
        // deshalb keine null-Pruefung -- der Compiler wuerde sie als
        // unerreichbar melden. Leer sein kann er trotzdem.
        var iterator = SensorHistory.getPressureHistory({
            :period => new Time.Duration(TREND_PERIOD_S),
            :order => SensorHistory.ORDER_OLDEST_FIRST
        });

        // Der erste Eintrag ist der aelteste im Zeitfenster -- genau der
        // Vergleichswert, den die Tendenz braucht.
        var oldest = iterator.next();
        while (oldest != null && oldest.data == null) {
            oldest = iterator.next();
        }
        if (oldest == null || oldest.data == null) {
            return;
        }

        var current = _pressureHpa;
        if (current == null) {
            return;
        }

        _trendDeltaHpa = current - (oldest.data / 100.0);

        if (_trendDeltaHpa >= TREND_THRESHOLD_HPA) {
            _trend = TREND_RISING;
        } else if (_trendDeltaHpa <= -TREND_THRESHOLD_HPA) {
            _trend = TREND_FALLING;
        } else {
            _trend = TREND_STEADY;
        }
    }

    //! Aktueller Luftdruck in hPa, oder null ohne Barometer.
    function getPressureHpa() as Float or Null {
        return _pressureHpa;
    }

    function getTrend() as Trend {
        return _trend;
    }

    //! Aenderung ueber den Tendenzzeitraum in hPa.
    function getTrendDeltaHpa() as Float {
        return _trendDeltaHpa;
    }
}
