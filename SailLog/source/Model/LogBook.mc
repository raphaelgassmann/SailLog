import Toybox.Application;
import Toybox.Lang;
import Toybox.Time;

//! Das Protokoll des laufenden Toerns: alle Wegpunkte und Ereignisse in
//! chronologischer Reihenfolge.
//!
//! Der Aufbau eines Eintrags und der Zugriff auf seine Felder stehen im
//! Modul LogEntry -- archivierte Toerns brauchen dieselben Zugriffe, haben
//! aber keine LogBook-Instanz um sich herum.
class LogBook {

    //! Mehr Eintraege braucht ein Toern nicht, und die Anzeige bliebe sonst
    //! unbrauchbar. Bei 300 Eintraegen sind das rund 21 KB.
    const MAX_ENTRIES = 300;

    //! Schluessel in Application.Storage
    const STORAGE_ENTRIES = "entries";
    const STORAGE_WAYPOINT_COUNT = "wptCount";

    private var _entries as Array<Array<Number>> = [];
    private var _waypointCount as Number = 0;
    private var _droppedOldest as Boolean = false;

    function initialize() {
        load();
    }

    // ---------------------------------------------------------------
    // Eintraege
    // ---------------------------------------------------------------

    //! Neuen Eintrag anlegen und sofort sichern.
    //!
    //! Gibt die laufende Nummer zurueck, wenn es ein Wegpunkt war, sonst 0.
    //! Fehlende GPS-Daten sind erlaubt: die Position wird dann als 0/0
    //! abgelegt und in der Anzeige als unbekannt behandelt.
    function add(type as Number, lat as Double or Null, lon as Double or Null,
                 sogMs as Float or Null, cog as Number or Null,
                 legMeters as Number) as Number {

        var knots = (sogMs == null) ? 0.0 : sogMs * Formatter.MS_TO_KNOTS;
        var entry = LogEntry.create(type, Time.now().value(), lat, lon,
            knots, cog, legMeters);

        // Ist die Grenze erreicht, faellt der aelteste Eintrag weg. Lieber
        // die letzten Stunden vollstaendig als den Toernbeginn und dann nichts.
        _droppedOldest = false;
        if (_entries.size() >= MAX_ENTRIES) {
            _entries = _entries.slice(1, null);
            _droppedOldest = true;
        }

        _entries.add(entry);

        var number = 0;
        if (type == EventTypes.WAYPOINT) {
            _waypointCount++;
            number = _waypointCount;
        }

        save();
        return number;
    }

    //! Eine Beobachtung ablegen: Wind oder Wetter.
    //!
    //! Anders als ein Wegpunkt haelt sie einen Zustand fest und markiert
    //! keinen Punkt der Fahrt -- deshalb keine Wegpunktnummer, und die
    //! Leg-Werte bleiben leer.
    function addObservation(type as Number, lat as Double or Null,
                            lon as Double or Null, windDirection as Number,
                            windForce as Number, weather as Number) as Void {
        var entry = LogEntry.create(type, Time.now().value(), lat, lon,
            0.0, null, 0);

        entry[LogEntry.IDX_WIND_DIR] = windDirection;
        entry[LogEntry.IDX_WIND_BFT] = windForce;
        entry[LogEntry.IDX_WEATHER] = weather;

        _droppedOldest = false;
        if (_entries.size() >= MAX_ENTRIES) {
            _entries = _entries.slice(1, null);
            _droppedOldest = true;
        }

        _entries.add(entry);
        save();
    }

    //! Den Typ des juengsten Eintrags nachtraeglich aendern.
    //!
    //! Das ist der Weg der Schnellauswahl: die Lap-Taste legt sofort einen
    //! Wegpunkt an, damit auf keinen Fall etwas verlorengeht. Waehlt man
    //! danach ein Ereignis, wird derselbe Eintrag umetikettiert statt ein
    //! zweiter angelegt -- im Protokoll staende sonst beides untereinander.
    function retypeLast(type as Number) as Boolean {
        if (_entries.size() == 0) {
            return false;
        }

        var entry = _entries[_entries.size() - 1];

        // War es ein Wegpunkt und wird jetzt ein Manoever, gibt der Eintrag
        // seine Nummer wieder her. Sonst haette der naechste Wegpunkt eine
        // Luecke in der Zaehlung.
        if (entry[LogEntry.IDX_TYPE] == EventTypes.WAYPOINT
                && type != EventTypes.WAYPOINT && _waypointCount > 0) {
            _waypointCount--;
        }

        entry[LogEntry.IDX_TYPE] = type;
        save();
        return true;
    }

    //! Kompakte Zusammenfassung fuer das Session-Feld der FIT-Datei.
    //!
    //! Format je Eintrag: Kuerzel und Uhrzeit ohne Doppelpunkt, getrennt
    //! durch Semikolon -- etwa "WP0912;TA0930;JI1004". Haesslich, aber es
    //! passen rund 25 Eintraege in die erlaubten 200 Byte.
    //!
    //! Passt nicht alles hinein, gewinnen die juengsten Eintraege: die sind
    //! beim Nachschauen meist die interessanteren.
    function buildSummary() as String {
        // Muss zu FitFields.SUMMARY_MAX passen. Die Zahl steht an beiden
        // Stellen, weil Monkey C ein Klassen-const nicht nach aussen gibt.
        var maxLength = 200;
        var parts = "";

        for (var i = _entries.size() - 1; i >= 0; i--) {
            var entry = _entries[i];
            var piece = EventTypes.shortLabel(LogEntry.typeOf(entry))
                + Formatter.timeOfDayCompact(LogEntry.timeOf(entry));

            // +1 fuer das Semikolon, das beim Anhaengen dazukommt.
            if (parts.length() + piece.length() + 1 > maxLength - 1) {
                break;
            }

            parts = (parts.equals("")) ? piece : (piece + ";" + parts);
        }

        return parts;
    }

    //! Alle Eintraege, aeltester zuerst.
    function getEntries() as Array<Array<Number>> {
        return _entries;
    }

    function size() as Number {
        return _entries.size();
    }

    //! Der juengste Eintrag, oder null wenn das Protokoll leer ist.
    function getLast() as Array<Number> or Null {
        if (_entries.size() == 0) {
            return null;
        }
        return _entries[_entries.size() - 1];
    }

    //! Der n-tletzte Eintrag, der einen Schlag abgeschlossen hat.
    //! offset 0 ist der juengste, 1 der davor.
    //!
    //! Beobachtungen werden uebersprungen: Wind und Wetter beenden keinen
    //! Schlag und tragen deshalb auch keine Leg-Werte. Wer sie mitzaehlt,
    //! zeigt als "vorheriges Leg" eine Zeile aus lauter Nullen.
    function getLegEntry(offset as Number) as Array<Number> or Null {
        var found = 0;

        for (var i = _entries.size() - 1; i >= 0; i--) {
            if (EventTypes.isObservation(LogEntry.typeOf(_entries[i]))) {
                continue;
            }
            if (found == offset) {
                return _entries[i];
            }
            found++;
        }

        return null;
    }

    //! Anzahl bisher gesetzter Wegpunkte.
    function getWaypointCount() as Number {
        return _waypointCount;
    }

    //! true, wenn beim letzten add() der aelteste Eintrag verdraengt wurde.
    function hasDroppedOldest() as Boolean {
        return _droppedOldest;
    }

    //! Das Protokoll ins Archiv legen und neu beginnen.
    //!
    //! Wird beim Start einer neuen Aufzeichnung gerufen, damit die
    //! Wegpunktnummern pro Toern bei 1 anfangen -- der alte Toern bleibt
    //! dabei erhalten und ist ueber das Menue weiter nachlesbar.
    function startNewTrip(archive as TripArchive) as Void {
        archive.archive(_entries);
        _entries = [];
        _waypointCount = 0;
        _droppedOldest = false;
        save();
    }

    // ---------------------------------------------------------------
    // Speicherung
    // ---------------------------------------------------------------

    //! Protokoll aus dem Speicher der Uhr holen. Ueberlebt einen Neustart
    //! der App, damit ein versehentliches Beenden nichts kostet.
    private function load() as Void {
        var stored = Application.Storage.getValue(STORAGE_ENTRIES);
        if (stored instanceof Array) {
            _entries = LogEntry.migrate(stored as Array<Array<Number>>);
        }

        var count = Application.Storage.getValue(STORAGE_WAYPOINT_COUNT);
        if (count instanceof Number) {
            _waypointCount = count;
        }
    }

    //! Nach jeder Aenderung schreiben, nicht im Sekundentakt: Eintraege
    //! entstehen nur auf Tastendruck, das ist selten genug.
    private function save() as Void {
        Application.Storage.setValue(STORAGE_ENTRIES, _entries);
        Application.Storage.setValue(STORAGE_WAYPOINT_COUNT, _waypointCount);
    }
}
