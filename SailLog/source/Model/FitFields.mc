import Toybox.ActivityRecording;
import Toybox.FitContributor;
import Toybox.Lang;

//! Schreibt die Ereignisse als eigene Felder in die FIT-Datei, damit sie
//! auch ausserhalb der Uhr auftauchen -- in Garmin Connect und in jedem
//! Programm, das FIT lesen kann.
//!
//! Zwei Ebenen, mehr braucht es nicht:
//!
//!   Record  -- eine Zahl je Sekunde. Beim Ereignis kurz der Code, sonst 0.
//!              In Garmin Connect ergibt das einen Graphen mit Spitzen
//!              genau an den Ereigniszeitpunkten.
//!   Session -- einmal am Ende eine kompakte Zusammenfassung als Text.
//!
//! Lap-Felder gab es hier einmal. Sie sind entfallen, zusammen mit den
//! Laps selbst: die Aktivitaet soll nicht bei jedem Wegpunkt eine Runde
//! bekommen. Das lesbare Protokoll steht ohnehin in Application.Storage
//! und geht von dort aufs Handy.
//!
//! Eine Einschraenkung der API, die den Aufbau erklaert: bei
//! MESG_TYPE_RECORD ist DATA_TYPE_STRING nicht erlaubt. Ein Textprotokoll
//! pro Sekunde geht also nicht, deshalb der Zahlencode.
class FitFields {

    // Feld-Kennungen. Sie stehen so in der FIT-Datei und duerfen sich
    // nachtraeglich nicht mehr aendern, sonst lassen sich aeltere
    // Aufzeichnungen nicht mehr richtig deuten.
    const FIELD_EVENT = 0;
    const FIELD_SUMMARY = 4;

    //! Laenge der Zusammenfassung. Apps duerfen hoechstens 256 Byte pro
    //! Message schreiben, darunter bleiben wir mit Abstand.
    const SUMMARY_MAX = 200;

    //! Wie viele Sekundentakte der Ereigniscode stehen bleibt, bevor wieder
    //! 0 geschrieben wird. Zwei statt einer, weil manche Geraete nicht
    //! streng jede Sekunde einen Record schreiben (Smart Recording) und die
    //! Spitze sonst verlorengehen koennte.
    const PULSE_TICKS = 2;

    private var _event as FitContributor.Field or Null = null;
    private var _summary as FitContributor.Field or Null = null;

    private var _pulseTicks as Number = 0;

    //! Legt die Felder an der frisch erzeugten Session an.
    //!
    //! Schlaegt das fehl -- etwa weil auf dem Geraet kein Platz mehr fuer
    //! FIT-Felder ist -- bleibt es bei null und die Aufzeichnung laeuft
    //! trotzdem weiter. Der Track ist wichtiger als die Zusatzfelder.
    function initialize(session as ActivityRecording.Session) {
        try {
            _event = session.createField("sail_event", FIELD_EVENT,
                FitContributor.DATA_TYPE_UINT8,
                {:mesgType => FitContributor.MESG_TYPE_RECORD});
            _event.setData(0);

            _summary = session.createField("sail_log", FIELD_SUMMARY,
                FitContributor.DATA_TYPE_STRING,
                {:mesgType => FitContributor.MESG_TYPE_SESSION,
                 :count => SUMMARY_MAX});
        } catch (e) {
            // Felder bleiben null, alles Weitere prueft darauf.
            _event = null;
            _summary = null;
        }
    }

    //! Einen Ereigniscode in den laufenden Record schreiben.
    //!
    //! Geschrieben wird typ + 1, nicht der Typ selbst: EventTypes.WAYPOINT
    //! ist 0, und 0 bedeutet in diesem Feld "gerade nichts". Ohne den
    //! Versatz waeren Wegpunkte im Graphen unsichtbar.
    function markEvent(type as Number) as Void {
        var field = _event;
        if (field == null) {
            return;
        }
        field.setData(type + 1);
        _pulseTicks = PULSE_TICKS;
    }

    //! Im Sekundentakt aufrufen. Setzt das Ereignisfeld wieder auf 0
    //! zurueck, damit im Graphen eine Spitze entsteht und keine Stufe.
    function onTick() as Void {
        if (_pulseTicks <= 0) {
            return;
        }

        _pulseTicks--;
        if (_pulseTicks == 0) {
            var field = _event;
            if (field != null) {
                field.setData(0);
            }
        }
    }

    //! Die Zusammenfassung schreiben. Vor session.save() aufrufen.
    function writeSummary(text as String) as Void {
        var field = _summary;
        if (field == null) {
            return;
        }

        var value = text;
        if (value.length() > SUMMARY_MAX - 1) {
            value = value.substring(0, SUMMARY_MAX - 1) as String;
        }
        field.setData(value);
    }
}
