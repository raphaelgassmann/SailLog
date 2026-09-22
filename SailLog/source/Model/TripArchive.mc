import Toybox.Application;
import Toybox.Lang;

//! Bewahrt die Protokolle abgeschlossener Toerns auf.
//!
//! Beim Start einer neuen Aufzeichnung wandert das bisherige Protokoll
//! hierher, statt geloescht zu werden. So beginnen die Wegpunktnummern
//! weiter bei 1, und der Toern von gestern ist trotzdem noch nachlesbar.
//!
//! Jeder Toern liegt unter einem eigenen Speicherschluessel. Das ist
//! wichtig: so muss zum Blaettern in der Liste nie mehr als ein Toern
//! gleichzeitig in den Arbeitsspeicher, und davon hat die Uhr wenig.
//! Der Index haelt nur Schluessel, Startzeit und Anzahl.
class TripArchive {

    //! Index aller archivierten Toerns: [[schluessel, startzeit, anzahl], ...]
    const STORAGE_INDEX = "tripIndex";

    //! Mehr Toerns braucht niemand auf der Uhr, und der Speicher bleibt
    //! ueberschaubar. Der aelteste faellt heraus.
    const MAX_TRIPS = 8;

    // Positionen im Index-Eintrag
    enum IndexField {
        IDX_KEY = 0,
        IDX_START = 1,
        IDX_COUNT = 2
    }

    function initialize() {
    }

    //! Ein abgeschlossenes Protokoll ablegen. Leere Protokolle werden
    //! uebergangen -- eine Aufzeichnung ohne einen einzigen Eintrag ist
    //! nichts, was man spaeter nachlesen will.
    function archive(entries as Array<Array<Number>>) as Void {
        if (entries.size() == 0) {
            return;
        }

        var start = LogEntry.timeOf(entries[0]);
        var key = "trip_" + start.format("%d");

        Application.Storage.setValue(key, entries);

        var index = getIndex();
        index.add([key, start, entries.size()] as Array<Object>);

        // Von vorne kuerzen: der Index ist chronologisch, vorne steht das
        // Aelteste. Der Eintrag verschwindet samt seinen Daten, sonst
        // bliebe der Speicher belegt.
        while (index.size() > MAX_TRIPS) {
            var oldest = index[0] as Array<Object>;
            Application.Storage.deleteValue(oldest[IDX_KEY] as String);
            index = index.slice(1, null);
        }

        Application.Storage.setValue(STORAGE_INDEX, index);
    }

    //! Der Index, aeltester Toern zuerst. Leer, wenn noch nichts da ist.
    function getIndex() as Array<Array<Object> > {
        var stored = Application.Storage.getValue(STORAGE_INDEX);
        if (stored instanceof Array) {
            return stored as Array<Array<Object> >;
        }
        return [] as Array<Array<Object> >;
    }

    function size() as Number {
        return getIndex().size();
    }

    //! Startzeit des Toerns an Indexposition i.
    function startTimeAt(i as Number) as Number {
        var index = getIndex();
        return (index[i] as Array<Object>)[IDX_START] as Number;
    }

    //! Anzahl Eintraege des Toerns an Indexposition i.
    function countAt(i as Number) as Number {
        var index = getIndex();
        return (index[i] as Array<Object>)[IDX_COUNT] as Number;
    }

    //! Die Eintraege eines archivierten Toerns laden.
    //! Nur beim Oeffnen aufrufen, nicht beim Zeichnen -- das liest jedes
    //! Mal aus dem Speicher der Uhr.
    function loadTrip(i as Number) as Array<Array<Number>> {
        var index = getIndex();
        if (i < 0 || i >= index.size()) {
            return [] as Array<Array<Number>>;
        }

        var key = (index[i] as Array<Object>)[IDX_KEY] as String;
        var stored = Application.Storage.getValue(key);
        if (stored instanceof Array) {
            return LogEntry.migrate(stored as Array<Array<Number>>);
        }
        return [] as Array<Array<Number>>;
    }
}
