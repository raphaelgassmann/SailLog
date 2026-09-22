import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Eingabe einer Windbeobachtung in zwei Schritten: erst die Richtung,
//! dann die Staerke.
//!
//! Zwei Schritte statt zweier Menues, weil sich damit beides mit denselben
//! Tasten eingeben laesst: Up und Down aendern den Wert, Start geht weiter,
//! Back einen Schritt zurueck. Ein Menue mit 36 Richtungen waere an Deck
//! unbrauchbar.
class WindEntryView extends WatchUi.View {

    // Schritte der Eingabe
    enum Phase {
        PHASE_DIRECTION = 0,
        PHASE_FORCE = 1
    }

    //! Schrittweite der Richtung. Feiner laesst sich Wind ohnehin nicht
    //! schaetzen, und 36 Schritte sind schnell durchgeblaettert.
    const DIRECTION_STEP = 10;

    //! Beaufort geht bis 12. Darueber gibt es nichts mehr zu protokollieren.
    const MAX_FORCE = 12;

    private var _model as SailLogModel;
    private var _phase as Phase = PHASE_DIRECTION;
    private var _direction as Number = 0;
    private var _force as Number = 4;

    function initialize(model as SailLogModel) {
        View.initialize();
        _model = model;

        // Als Startwert der aktuelle Kurs, auf 10 Grad gerundet: der Wind
        // kommt selten genau von achtern, aber irgendwo in der Naehe der
        // eigenen Richtung anzufangen spart meistens Tastendruecke.
        var cog = model.getCog();
        if (cog != null) {
            _direction = (cog / DIRECTION_STEP) * DIRECTION_STEP;
        }
    }

    // ---------------------------------------------------------------
    // Bedienung
    // ---------------------------------------------------------------

    function increase() as Void {
        if (_phase == PHASE_DIRECTION) {
            _direction = (_direction + DIRECTION_STEP) % 360;
        } else if (_force < MAX_FORCE) {
            _force++;
        }
        WatchUi.requestUpdate();
    }

    function decrease() as Void {
        if (_phase == PHASE_DIRECTION) {
            _direction = (_direction - DIRECTION_STEP + 360) % 360;
        } else if (_force > 0) {
            _force--;
        }
        WatchUi.requestUpdate();
    }

    //! Weiter zum naechsten Schritt, im letzten speichern.
    function advance() as Void {
        if (_phase == PHASE_DIRECTION) {
            _phase = PHASE_FORCE;
            WatchUi.requestUpdate();
            return;
        }

        _model.addWind(_direction, _force);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }

    //! Einen Schritt zurueck, im ersten abbrechen.
    function retreat() as Void {
        if (_phase == PHASE_FORCE) {
            _phase = PHASE_DIRECTION;
            WatchUi.requestUpdate();
            return;
        }

        WatchUi.popView(WatchUi.SLIDE_DOWN);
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

        var title = (_phase == PHASE_DIRECTION)
            ? WatchUi.loadResource(Rez.Strings.WindDirection) as String
            : WatchUi.loadResource(Rez.Strings.WindForce) as String;

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.10, Graphics.FONT_XTINY, title,
            Graphics.TEXT_JUSTIFY_CENTER);

        if (_phase == PHASE_DIRECTION) {
            drawDirection(dc, w, h, cx);
        } else {
            drawForce(dc, w, h, cx);
        }
    }

    //! Richtung als Zahl und als Pfeil im Kreis. Der Pfeil zeigt dorthin,
    //! wo der Wind herkommt -- so wird Windrichtung an Bord angegeben.
    private function drawDirection(dc as Dc, w as Number, h as Number, cx as Number) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.22, Graphics.FONT_NUMBER_MEDIUM,
            Formatter.degrees(_direction) + "°", Graphics.TEXT_JUSTIFY_CENTER);

        var circleY = (h * 0.66).toNumber();
        var radius = (h * 0.16).toNumber();

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, circleY, radius);
        dc.drawText(cx, circleY - radius - Scale.px(dc, 20), Graphics.FONT_XTINY, "N",
            Graphics.TEXT_JUSTIFY_CENTER);

        drawArrow(dc, cx, circleY, radius - Scale.px(dc, 4), _direction);
    }

    //! Staerke als grosse Zahl mit der Beaufort-Skala als Balken.
    private function drawForce(dc as Dc, w as Number, h as Number, cx as Number) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.26, Graphics.FONT_NUMBER_MEDIUM,
            _force.format("%d"), Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.54, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.WindBft) as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        // Ein Balken je Windstaerke: die gewaehlte Stufe und alles darunter
        // gefuellt. Das macht den Wert auf einen Blick abschaetzbar, ohne
        // die Zahl zu lesen.
        var barWidth = (w * 0.055).toNumber();
        var gap = Scale.px(dc, 2);
        var total = (MAX_FORCE + 1) * (barWidth + gap) - gap;
        var x = cx - total / 2;
        var baseY = (h * 0.76).toNumber();

        for (var i = 0; i <= MAX_FORCE; i++) {
            // Hoehe waechst mit der Stufe, damit die Skala auch als Form
            // erkennbar ist.
            var barHeight = (h * 0.04).toNumber() + i * Scale.px(dc, 2);

            dc.setColor(
                (i <= _force) ? Graphics.COLOR_YELLOW : Graphics.COLOR_DK_GRAY,
                Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, baseY - barHeight, barWidth, barHeight);

            x += barWidth + gap;
        }
    }

    //! Gefuellter Pfeil, gedreht um angle Grad. 0 zeigt nach oben.
    private function drawArrow(dc as Dc, cx as Number, cy as Number,
                               length as Number, angle as Number) as Void {
        var rad = angle * Math.PI / 180.0;
        var sin = Math.sin(rad);
        var cos = Math.cos(rad);

        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            rotate(cx, cy, 0, -length, sin, cos),
            rotate(cx, cy, -length * 0.5, -length * 0.15, sin, cos),
            rotate(cx, cy, length * 0.5, -length * 0.15, sin, cos)
        ] as Array<[Numeric, Numeric]>);

        dc.fillPolygon([
            rotate(cx, cy, -length * 0.17, -length * 0.15, sin, cos),
            rotate(cx, cy, length * 0.17, -length * 0.15, sin, cos),
            rotate(cx, cy, length * 0.17, length * 0.75, sin, cos),
            rotate(cx, cy, -length * 0.17, length * 0.75, sin, cos)
        ] as Array<[Numeric, Numeric]>);
    }

    private function rotate(cx as Number, cy as Number, x as Numeric, y as Numeric,
                            sin as Double, cos as Double) as [Numeric, Numeric] {
        return [
            cx + (x * cos - y * sin),
            cy + (x * sin + y * cos)
        ] as [Numeric, Numeric];
    }
}

//! Tasten der Windeingabe.
class WindEntryDelegate extends WatchUi.BehaviorDelegate {

    private var _view as WindEntryView;

    function initialize(view as WindEntryView) {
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
        _view.advance();
        return true;
    }

    function onBack() as Boolean {
        _view.retreat();
        return true;
    }
}
