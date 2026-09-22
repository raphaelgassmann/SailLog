import Toybox.Lang;
import Toybox.Math;

//! Sammelt die GPS-Messungen eines Legs, also der Strecke zwischen zwei
//! Protokolleintraegen, und liefert daraus Durchschnittskurs und
//! Durchschnittsgeschwindigkeit.
//!
//! Warum ueberhaupt Durchschnitt: beim Segeln drueckt man die Lap-Taste
//! meist erst mitten im Manoever. Der Momentanwert waere dann der Kurs
//! waehrend der Wende und nicht der Kurs, den man auf dem Schlag gesegelt ist.
class LegStats {

    // Summe der Geschwindigkeitsmessungen in m/s
    private var _speedSum as Float = 0.0;
    private var _speedCount as Number = 0;

    // Fuer den Kurs werden Einheitsvektoren summiert, nicht die Gradzahlen.
    // Das arithmetische Mittel aus 350 Grad und 10 Grad waere 180 Grad --
    // also genau die Gegenrichtung. Ueber Sinus und Kosinus gemittelt kommt
    // korrekt 0 Grad heraus.
    private var _sinSum as Float = 0.0;
    private var _cosSum as Float = 0.0;
    private var _headingCount as Number = 0;

    function initialize() {
    }

    //! Alles verwerfen. Wird nach jedem Protokolleintrag gerufen, denn ab
    //! dort beginnt das naechste Leg.
    function reset() as Void {
        _speedSum = 0.0;
        _speedCount = 0;
        _sinSum = 0.0;
        _cosSum = 0.0;
        _headingCount = 0;
    }

    //! Eine GPS-Messung aufnehmen.
    //!
    //! Der Kurs wird nur beruecksichtigt, wenn er uebergeben wird -- das
    //! Model laesst ihn bei zu langsamer Fahrt weg, weil das GPS-Heading
    //! dann Rauschen ist. Die Geschwindigkeit zaehlt dagegen immer mit,
    //! sonst faelt jede Flaute aus dem Durchschnitt heraus.
    function addSample(speedMs as Float or Null, cogDegrees as Number or Null) as Void {
        if (speedMs != null) {
            _speedSum += speedMs;
            _speedCount++;
        }

        if (cogDegrees != null) {
            var rad = cogDegrees * Math.PI / 180.0;
            _sinSum += Math.sin(rad);
            _cosSum += Math.cos(rad);
            _headingCount++;
        }
    }

    //! Durchschnittsgeschwindigkeit des Legs in m/s, oder null ohne Messungen.
    function getAverageSpeedMs() as Float or Null {
        if (_speedCount == 0) {
            return null;
        }
        return _speedSum / _speedCount;
    }

    //! Durchschnittskurs des Legs in Grad (0..359), oder null ohne Messungen.
    function getAverageCog() as Number or Null {
        if (_headingCount == 0) {
            return null;
        }

        // Zeigen die Vektoren in alle Richtungen, hebt sich die Summe fast
        // auf und die Richtung waere reiner Zufall. Dann lieber nichts sagen.
        var length = Math.sqrt(_sinSum * _sinSum + _cosSum * _cosSum) / _headingCount;
        if (length < 0.1) {
            return null;
        }

        var rad = Math.atan2(_sinSum, _cosSum);
        var deg = (rad * 180.0 / Math.PI).toNumber();
        return ((deg % 360) + 360) % 360;
    }

    //! Anzahl der Geschwindigkeitsmessungen im laufenden Leg.
    function getSampleCount() as Number {
        return _speedCount;
    }
}
