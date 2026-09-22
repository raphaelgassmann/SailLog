import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Radius des Schwojkreises einstellen und die Ankerwache starten.
//!
//! Up und Down aendern den Radius, Start uebernimmt, Back bricht ab --
//! dieselbe Bedienung wie bei der Windeingabe.
class AnchorSetupView extends WatchUi.View {

    const STEP_M = 10;
    const MIN_M = 20;
    const MAX_M = 200;

    private var _model as SailLogModel;
    private var _lat as Double or Null;
    private var _lon as Double or Null;
    private var _radius as Number;

    //! true = Wache neu setzen (Ankerplatz uebernehmen),
    //! false = nur den Kreis einer laufenden Wache aendern.
    //!
    //! Das steht bewusst als Flag hier und wird nicht aus isActive()
    //! abgeleitet: laeuft noch eine alte Wache von gestern und man ankert
    //! neu, muesste der Platz wechseln -- eine Ableitung wuerde dann
    //! stillschweigend den alten Platz behalten.
    private var _restart as Boolean;

    function initialize(model as SailLogModel, lat as Double or Null,
                        lon as Double or Null, restart as Boolean) {
        View.initialize();
        _model = model;
        _lat = lat;
        _lon = lon;
        _restart = restart;

        // Mit dem zuletzt benutzten Radius anfangen: der Ankerplatz
        // wechselt, die Gewohnheit meist nicht.
        _radius = model.getAnchorWatch().getRadius();
        if (_radius < MIN_M) {
            _radius = MIN_M;
        }
    }

    function increase() as Void {
        if (_radius < MAX_M) {
            _radius += STEP_M;
        }
        WatchUi.requestUpdate();
    }

    function decrease() as Void {
        if (_radius > MIN_M) {
            _radius -= STEP_M;
        }
        WatchUi.requestUpdate();
    }

    //! Uebernehmen.
    //!
    //! Laeuft die Wache schon, wird nur der Kreis geaendert -- der
    //! Ankerplatz und der bisherige Schwojverlauf bleiben. Ein erneutes
    //! Starten wuerde beides verwerfen, und der Anker liegt ja weiterhin,
    //! wo er liegt.
    function confirm() as Void {
        if (!_restart) {
            _model.setAnchorRadius(_radius);
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return;
        }

        var lat = _lat;
        var lon = _lon;
        if (lat == null || lon == null) {
            _model.showMessage(WatchUi.loadResource(Rez.Strings.MobNoFix) as String);
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return;
        }

        _model.startAnchorWatch(lat, lon, _radius);

        // Alles oberhalb der Hauptansicht schliessen -- die zeigt jetzt
        // die Ankerseite. Darueber liegen je nach Weg zwei bis vier
        // Ebenen: Positionsansicht, Protokoll, Toernliste. Keine davon
        // ist noch von Interesse, und die Peilung der Positionsansicht
        // zeigt ab jetzt ohnehin auf den eigenen Standort.
        _model.requestReturnToMain();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.12, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.AnchorRadius) as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.28, Graphics.FONT_NUMBER_MEDIUM,
            _radius.format("%d"), Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.56, Graphics.FONT_XTINY, "m",
            Graphics.TEXT_JUSTIFY_CENTER);

        // Der Kreis zeigt den Radius im Verhaeltnis zum Maximum, damit man
        // die eingestellte Weite abschaetzen kann, ohne die Zahl zu deuten.
        var maxRadius = (h * 0.16).toNumber();
        var shown = (maxRadius * _radius) / MAX_M;
        var minimum = Scale.px(dc, 3);
        if (shown < minimum) {
            shown = minimum;
        }

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, h * 0.74, maxRadius);
        dc.setColor(Graphics.COLOR_BLUE, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, h * 0.74, shown);
        dc.fillCircle(cx, h * 0.74, Scale.px(dc, 2));
    }
}

class AnchorSetupDelegate extends WatchUi.BehaviorDelegate {

    private var _view as AnchorSetupView;

    function initialize(view as AnchorSetupView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.increase();
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.decrease();
        return true;
    }

    function onSelect() as Boolean {
        _view.confirm();
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
