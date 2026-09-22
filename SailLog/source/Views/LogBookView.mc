import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Ein Protokoll in voller Laenge, scrollbar.
//!
//! Dient sowohl dem laufenden Toern (Menue -> Log book) als auch einem
//! archivierten (Menue -> Previous trips). Deshalb bekommt die Ansicht die
//! Eintraege als Array uebergeben und nicht das LogBook selbst -- ein
//! archivierter Toern liegt nur als Array im Speicher.
//!
//! Sortierung: der juengste Eintrag oben. Auf See interessiert zuerst, was
//! gerade war.
class LogBookView extends WatchUi.View {

    //! Oberkante der Liste und nutzbare Hoehe, als Anteil der Displayhoehe.
    //! Wie viele Eintraege hineinpassen, steht nicht fest: MOB- und
    //! Anker-Eintraege brauchen wegen der Positionszeile eine Zeile mehr.
    const LIST_TOP = 0.16;
    const LIST_HEIGHT = 0.78;

    private var _model as SailLogModel;
    private var _entries as Array<Array<Number>>;
    private var _title as String;
    private var _index as Number = 0;  // markierter Eintrag, 0 = juengster
    private var _top as Number = 0;    // erster sichtbarer Eintrag

    //! Das Model wird nur fuer die Positionsansicht gebraucht: die rechnet
    //! Peilung und Entfernung gegen die aktuelle Position.
    function initialize(model as SailLogModel, entries as Array<Array<Number>>,
                        title as String) {
        View.initialize();
        _model = model;
        _entries = entries;
        _title = title;
    }

    //! Teil der Rueckkehrkette zur Hauptansicht, siehe
    //! SailLogModel.requestReturnToMain.
    function onShow() as Void {
        if (_model.shouldReturnToMain()) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
    }

    // ---------------------------------------------------------------
    // Bedienung
    // ---------------------------------------------------------------

    function selectNext() as Void {
        if (_index < _entries.size() - 1) {
            _index++;
        }
        WatchUi.requestUpdate();
    }

    function selectPrevious() as Void {
        if (_index > 0) {
            _index--;
        }
        WatchUi.requestUpdate();
    }

    //! Das sichtbare Fenster so verschieben, dass der markierte Eintrag
    //! darin liegt.
    //!
    //! Das geschieht beim Zeichnen, nicht beim Tastendruck: erst dort ist
    //! die Displayhoehe bekannt, und nur mit ihr laesst sich ausrechnen,
    //! wie viele der unterschiedlich hohen Eintraege hineinpassen.
    private function scrollIntoView(h as Number) as Void {
        if (_index < _top) {
            _top = _index;
            return;
        }

        var available = h * LIST_HEIGHT;

        // Solange der markierte Eintrag unten herausfaellt, oben einen
        // wegschieben.
        while (_top < _index) {
            var used = 0.0;
            for (var i = _top; i <= _index; i++) {
                var entry = entryAt(i);
                if (entry != null) {
                    used += LogRow.height(entry, h);
                }
            }
            if (used <= available) {
                return;
            }
            _top++;
        }
    }

    //! Details zum markierten Eintrag zeigen.
    //!
    //! Bei MOB und "Anchor down" nicht die Textansicht, sondern die
    //! Positionsansicht mit Peilung und Entfernung: dort will man nicht
    //! nachlesen, sondern hinfahren.
    function openDetail() as Void {
        var entry = entryAt(_index);
        if (entry == null) {
            return;
        }

        var type = LogEntry.typeOf(entry);
        if (EventTypes.needsPositionView(type)) {
            var view = new PositionView(_model, type,
                LogEntry.latitudeOf(entry), LogEntry.longitudeOf(entry));
            WatchUi.pushView(view, new PositionDelegate(view), WatchUi.SLIDE_LEFT);
            return;
        }

        WatchUi.pushView(
            new LogEntryView(entry),
            new LogEntryDelegate(),
            WatchUi.SLIDE_LEFT);
    }

    //! Eintrag an Anzeigeposition i, gezaehlt vom juengsten.
    private function entryAt(i as Number) as Array<Number> or Null {
        if (i < 0 || i >= _entries.size()) {
            return null;
        }
        return _entries[_entries.size() - 1 - i];
    }

    // ---------------------------------------------------------------
    // Anzeige
    // ---------------------------------------------------------------

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var count = _entries.size();

        // Kopfzeile mit Position in der Liste
        var title = _title;
        if (count > 0) {
            title = title + "  " + (_index + 1).format("%d") + "/" + count.format("%d");
        }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.07, Graphics.FONT_XTINY, title, Graphics.TEXT_JUSTIFY_CENTER);

        if (count == 0) {
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.45, Graphics.FONT_TINY,
                WatchUi.loadResource(Rez.Strings.LogEmpty) as String,
                Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        scrollIntoView(h);

        var y = h * LIST_TOP;
        var limit = h * (LIST_TOP + LIST_HEIGHT);

        for (var i = _top; i < count; i++) {
            var entry = entryAt(i);
            if (entry == null) {
                break;
            }

            // Nur zeichnen, was vollstaendig hineinpasst -- ein halb
            // abgeschnittener Eintrag sieht nach Fehler aus.
            var rowHeight = LogRow.height(entry, h);
            if (y + rowHeight > limit) {
                break;
            }

            // Der markierte Eintrag bekommt einen Balken hinterlegt. Auf dem
            // MIP-Display mit 64 Farben ist das deutlicher als eine Farbnuance.
            if (i == _index) {
                dc.setColor(Graphics.COLOR_DK_BLUE, Graphics.COLOR_DK_BLUE);
                dc.fillRectangle(0, y - Scale.px(dc, 3), w,
                    rowHeight - h * LogRow.GAP + Scale.px(dc, 5));
            }

            LogRow.draw(dc, entry, y, w, h);
            y += rowHeight;
        }
    }
}

//! Tasten der Protokollansicht.
class LogBookDelegate extends WatchUi.BehaviorDelegate {

    private var _view as LogBookView;

    function initialize(view as LogBookView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.selectNext();
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.selectPrevious();
        return true;
    }

    function onSelect() as Boolean {
        _view.openDetail();
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
