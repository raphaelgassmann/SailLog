import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Tastenlogik der Hauptansicht.
//!
//! Wichtig fuer das Verstaendnis: bei einem BehaviorDelegate laeuft zuerst die
//! Behavior-Funktion (onBack, onMenu, onSelect ...). Nur wenn die false
//! zurueckgibt, wird danach noch onKey() mit dem rohen Tastendruck gerufen.
//! Aus der SDK-Doku zu BehaviorDelegate:
//!
//!   "If a BehaviorDelegate returns true for a function (indicating the input
//!    was used) then the InputDelegate function that corresponds to the
//!    behavior will not be called."
//!
//! Deshalb steht die Wegpunktlogik in onBack() und nicht in onKey().
//!
//! Zweite Eigenheit dieser Uhr: die Forerunner 955 hat keine eigene
//! Lap-Taste, Lap ist die Back-Taste. Solange aufgezeichnet wird, gibt
//! onBack() darum true zurueck -- damit ist das Ereignis verbraucht und die
//! App wird nicht beendet.
class MainDelegate extends WatchUi.BehaviorDelegate {

    private var _model as SailLogModel;

    function initialize(model as SailLogModel) {
        BehaviorDelegate.initialize();
        _model = model;
    }

    //! Back/Lap-Taste -- und auf dieser Uhr auch das Wischen nach rechts.
    //!
    //! Die beiden lassen sich nicht unterscheiden: laut SDK-Doku liefert das
    //! Geraet SWIPE_RIGHT als KEY_ESC aus, beides landet also hier. Ein
    //! Wischer setzt damit ebenfalls einen Wegpunkt.
    function onBack() as Boolean {
        // Offenes Auswahlmenue zuerst schliessen, der Eintrag bleibt dann
        // ein Wegpunkt.
        if (_model.isQuickMenuOpen()) {
            _model.closeQuickMenu();
            return true;
        }

        // Aus dem Protokoll zurueck auf die Daten. Dort setzt Back also
        // keinen Wegpunkt -- wer einen setzen will, geht erst zurueck.
        if (_model.getPage() == SailLogModel.PAGE_LOG) {
            _model.showDataPage();
            return true;
        }

        // Auf der Ankerseite fuehren beide rechten Tasten ins Ankermenue.
        // Vor Anker setzt man keine Wegpunkte, und im Alarmfall greift man
        // nach der Taste, die man gerade trifft -- beide sollen dann das
        // Richtige tun.
        if (_model.getPage() == SailLogModel.PAGE_ANCHOR) {
            showAnchorMenu();
            return true;
        }

        if (_model.isIdle()) {
            // Keine Aufzeichnung: die App darf ganz normal verlassen werden.
            return false;
        }
        _model.addWaypoint();
        WatchUi.requestUpdate();
        return true;
    }

    //! Start-Taste: oeffnet das Menue.
    //!
    //! Aufzeichnung starten, pausieren, beenden -- alles steht dort. Damit
    //! bleibt die Up-Taste frei fuers Blaettern, und die Ereignisse laufen
    //! ueber die Lap-Taste unten rechts.
    function onSelect() as Boolean {
        if (_model.isQuickMenuOpen()) {
            var chosen = _model.confirmQuickMenu();

            // Bei MOB und "Anchor down" ist die Position das Wesentliche --
            // und nur ueber diese Ansicht kommt man an die Ankerwache.
            if (EventTypes.needsPositionView(chosen)) {
                var view = new PositionView(_model, chosen,
                    _model.getLatitude(), _model.getLongitude());
                WatchUi.pushView(view, new PositionDelegate(view), WatchUi.SLIDE_UP);
            }
            return true;
        }

        // Auf der Ankerseite gehoert die Start-Taste der Wache: dort steht
        // man, wenn der Alarm losgeht, und dort will man quittieren oder
        // den Kreis weiter machen.
        if (_model.getPage() == SailLogModel.PAGE_ANCHOR) {
            showAnchorMenu();
            return true;
        }

        showMainMenu();
        return true;
    }

    //! Das Ankermenue mit dem gemerkten Ankerplatz als Bezug.
    private function showAnchorMenu() as Void {
        var watch = _model.getAnchorWatch();
        WatchUi.pushView(buildAnchorMenu(_model),
            new AnchorMenuDelegate(_model, watch.getLatitude(), watch.getLongitude()),
            WatchUi.SLIDE_UP);
    }

    //! Langes Druecken der Up-Taste.
    function onMenu() as Boolean {
        showMainMenu();
        return true;
    }

    //! Down-Taste.
    //!
    //! Direkt nach einem Lap oeffnet sie die Ereignisauswahl. Sonst holt
    //! sie das Protokoll nach vorn und blaettert darin weiter; am Ende der
    //! Liste geht es zurueck zu den Daten. Ein Druck fuehrt damit im Kreis,
    //! ohne dass man ueberlegen muss, wo man gerade ist.
    function onNextPage() as Boolean {
        if (_model.isQuickMenuOpen()) {
            _model.quickMenuNext();
            return true;
        }

        if (_model.isQuickSelectArmed()) {
            _model.openQuickMenu();
            return true;
        }

        var page = _model.getPage();

        // Laeuft die Ankerwache, liegt ihre Seite zwischen Daten und
        // Protokoll in der Runde.
        if (page == SailLogModel.PAGE_ANCHOR) {
            _model.showLogPage();
            return true;
        }

        if (page == SailLogModel.PAGE_DATA) {
            if (_model.getAnchorWatch().isActive()) {
                _model.showAnchorPage();
            } else {
                _model.showLogPage();
            }
            return true;
        }

        if (!_model.scrollLog()) {
            _model.showDataPage();
        }
        return true;
    }

    //! Up-Taste: blaettert rueckwaerts durch die Seiten.
    //!
    //! Seit das Menue auf der Start-Taste liegt, ist sie dafuer frei. Im
    //! Protokoll blaettert sie zurueck, sonst wechselt sie die Seite.
    function onPreviousPage() as Boolean {
        if (_model.isQuickMenuOpen()) {
            _model.quickMenuPrevious();
            return true;
        }

        // Genaue Umkehrung von onNextPage. Die Runde vorwaerts lautet
        // Daten, Anker, Protokoll -- rueckwaerts also Daten, Protokoll,
        // Anker. Vorher sprang das Protokoll direkt auf die Daten und die
        // Ankerseite war nur vorwaerts erreichbar.
        var page = _model.getPage();

        if (page == SailLogModel.PAGE_LOG) {
            // Erst im Protokoll zurueckblaettern, dann eine Seite weiter.
            if (_model.scrollLogBack()) {
                return true;
            }
            if (_model.getAnchorWatch().isActive()) {
                _model.showAnchorPage();
            } else {
                _model.showDataPage();
            }
            return true;
        }

        if (page == SailLogModel.PAGE_ANCHOR) {
            _model.showDataPage();
            return true;
        }

        _model.showLogPage();
        return true;
    }

    //! Roher Tastendruck. Wird nur erreicht, wenn oben keine Behavior-Funktion
    //! true geliefert hat.
    //!
    //! Das ist hier als Sicherheitsnetz fuer die Menue-Taste gedacht: sollte
    //! das Geraet das Halten der Up-Taste nicht als Menu-Behavior melden,
    //! kommt der Tastendruck wenigstens hier an.
    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() == WatchUi.KEY_MENU) {
            showMainMenu();
            return true;
        }
        return false;
    }

    private function showMainMenu() as Void {
        WatchUi.pushView(buildMainMenu(_model), new MainMenuDelegate(_model), WatchUi.SLIDE_UP);
    }
}
