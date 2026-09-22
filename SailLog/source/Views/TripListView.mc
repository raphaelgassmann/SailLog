import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Liste der archivierten Toerns: Datum, Uhrzeit und Anzahl Eintraege.
//!
//! Mit Start oeffnet sich das Protokoll des markierten Toerns in derselben
//! Ansicht wie das laufende. Geladen wird ein Toern erst beim Oeffnen --
//! im Speicher der Uhr liegt sonst zu viel auf einmal.
class TripListView extends WatchUi.View {

    const ROWS = 5;

    private var _model as SailLogModel;
    private var _archive as TripArchive;
    private var _index as Number = 0;
    private var _top as Number = 0;

    function initialize(model as SailLogModel) {
        View.initialize();
        _model = model;
        _archive = model.getArchive();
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
        if (_index < _archive.size() - 1) {
            _index++;
            scrollIntoView();
        }
        WatchUi.requestUpdate();
    }

    function selectPrevious() as Void {
        if (_index > 0) {
            _index--;
            scrollIntoView();
        }
        WatchUi.requestUpdate();
    }

    private function scrollIntoView() as Void {
        if (_index < _top) {
            _top = _index;
        } else if (_index >= _top + ROWS) {
            _top = _index - ROWS + 1;
        }
    }

    //! Was mit dem markierten Toern geschehen soll.
    //!
    //! Ansehen oder verschicken -- beides ist hier gleich wahrscheinlich,
    //! deshalb die Zwischenfrage statt einer festen Zuordnung. Der Toern
    //! wird erst beim Ansehen geladen, die Liste selbst bleibt leicht.
    function openTrip() as Void {
        if (_archive.size() == 0) {
            return;
        }

        // Die Liste zeigt den juengsten Toern oben, der Index im Archiv
        // laeuft andersherum.
        var archiveIndex = _archive.size() - 1 - _index;

        var menu = new WatchUi.Menu2({
            :title => Formatter.dateShort(_archive.startTimeAt(archiveIndex))
        });
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuTripShow) as String, null, :show, null));
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuSendLog) as String, null, :send, null));

        WatchUi.pushView(menu, new TripActionDelegate(_model, _archive, archiveIndex),
            WatchUi.SLIDE_UP);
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
        var count = _archive.size();

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.08, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.MenuTrips) as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        if (count == 0) {
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.45, Graphics.FONT_TINY,
                WatchUi.loadResource(Rez.Strings.TripsEmpty) as String,
                Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        var rowHeight = h * 0.135;
        var y = h * 0.22;

        for (var i = _top; i < _top + ROWS && i < count; i++) {
            var archiveIndex = count - 1 - i;

            if (i == _index) {
                dc.setColor(Graphics.COLOR_DK_BLUE, Graphics.COLOR_DK_BLUE);
                dc.fillRectangle(0, y - Scale.px(dc, 3), w, h * 0.115);
            }

            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w * 0.16, y, Graphics.FONT_XTINY,
                Formatter.dateShort(_archive.startTimeAt(archiveIndex)),
                Graphics.TEXT_JUSTIFY_LEFT);

            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w * 0.84, y, Graphics.FONT_XTINY,
                _archive.countAt(archiveIndex).format("%d"),
                Graphics.TEXT_JUSTIFY_RIGHT);

            y += rowHeight;
        }
    }
}

//! Ansehen oder verschicken eines archivierten Toerns.
//!
//! Der Toern wird erst hier aus dem Speicher geladen, nicht schon beim
//! Zeichnen der Liste -- so liegt nie mehr als einer im Arbeitsspeicher.
class TripActionDelegate extends WatchUi.Menu2InputDelegate {

    private var _model as SailLogModel;
    private var _archive as TripArchive;
    private var _index as Number;

    function initialize(model as SailLogModel, archive as TripArchive,
                        index as Number) {
        Menu2InputDelegate.initialize();
        _model = model;
        _archive = archive;
        _index = index;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var entries = _archive.loadTrip(_index);

        if (item.getId() == :send) {
            _model.sendEntries(entries);
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return;
        }

        var view = new LogBookView(_model, entries,
            Formatter.dateShort(_archive.startTimeAt(_index)));
        WatchUi.switchToView(view, new LogBookDelegate(view), WatchUi.SLIDE_LEFT);
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

//! Tasten der Toern-Liste.
class TripListDelegate extends WatchUi.BehaviorDelegate {

    private var _view as TripListView;

    function initialize(view as TripListView) {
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
        _view.openTrip();
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
