import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Ein einzelner Protokolleintrag in voller Breite.
//!
//! Das ist die einzige Stelle, an der die Position ausgeschrieben steht --
//! in Grad und Dezimalminuten, wie es an Bord ueblich ist. Genau dafuer
//! lohnt sich die eigene Ansicht: auf der Liste waeren die Koordinaten
//! nicht lesbar unterzubringen.
class LogEntryView extends WatchUi.View {

    private var _entry as Array<Number>;

    function initialize(entry as Array<Number>) {
        View.initialize();
        _entry = entry;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var type = LogEntry.typeOf(_entry);

        // Uhrzeit
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.09, Graphics.FONT_XTINY,
            Formatter.timeOfDay(LogEntry.timeOf(_entry)), Graphics.TEXT_JUSTIFY_CENTER);

        // Art des Eintrags
        dc.setColor(
            (type == EventTypes.MOB) ? Graphics.COLOR_RED : Graphics.COLOR_WHITE,
            Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.19, Graphics.FONT_TINY,
            EventTypes.label(type), Graphics.TEXT_JUSTIFY_CENTER);

        // Position, zwei Zeilen. Fehlt sie, stehen dort Striche.
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.36, Graphics.FONT_XTINY,
            Formatter.latitude(LogEntry.latitudeOf(_entry)), Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(cx, h * 0.46, Graphics.FONT_XTINY,
            Formatter.longitude(LogEntry.longitudeOf(_entry)), Graphics.TEXT_JUSTIFY_CENTER);

        // Werte des Legs, das mit diesem Eintrag geendet hat
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.60, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.LabelLeg) as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.69, Graphics.FONT_XTINY,
            Formatter.degrees(LogEntry.cogOf(_entry)) + "°   "
                + Formatter.nauticalMilesFine(LogEntry.legMetersOf(_entry)) + " nm",
            Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(cx, h * 0.78, Graphics.FONT_XTINY,
            Formatter.knotsValue(LogEntry.knotsOf(_entry)) + " kn",
            Graphics.TEXT_JUSTIFY_CENTER);
    }
}

//! Zurueck zur Liste.
class LogEntryDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
