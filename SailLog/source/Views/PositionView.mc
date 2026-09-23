import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Timer;
import Toybox.WatchUi;

//! Eine gemerkte Position gross anzeigen, mit Peilung, Richtungspfeil und
//! Entfernung dorthin. Alles wird laufend nachgerechnet, waehrend das Boot
//! faehrt.
//!
//! Gedacht fuer die zwei Faelle, in denen eine Position wirklich zaehlt:
//!
//!   Mann ueber Bord -- zurueckfinden zur Person im Wasser.
//!   Anker ab        -- Ankerwache: wie weit ist das Boot vom Ankerplatz
//!                      abgetrieben, und in welche Richtung.
//!
//! Der Pfeil zeigt, wohin zu steuern ist, also die Peilung **relativ zum
//! aktuellen Kurs**. Oben heisst "geradeaus weiter". Steht das Boot und es
//! gibt keinen Kurs ueber Grund, waere eine relative Angabe sinnlos; dann
//! ist der Kreis nordorientiert und ein "N" sagt das auch.
class PositionView extends WatchUi.View {

    private var _model as SailLogModel;
    private var _type as Number;

    // Die gemerkte Position
    private var _lat as Double or Null;
    private var _lon as Double or Null;

    private var _timer as Timer.Timer or Null = null;

    function initialize(model as SailLogModel, type as Number,
                        lat as Double or Null, lon as Double or Null) {
        View.initialize();
        _model = model;
        _type = type;
        _lat = lat;
        _lon = lon;
    }

    function onShow() as Void {
        // Teil der Rueckkehrkette: liegt die Anforderung an, schliesst
        // sich diese Ansicht sofort wieder und reicht sie nach unten weiter.
        if (_model.shouldReturnToMain()) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return;
        }

        var timer = new Timer.Timer();
        timer.start(method(:onTick), 1000, true);
        _timer = timer;
    }

    function onHide() as Void {
        var timer = _timer;
        if (timer != null) {
            timer.stop();
            _timer = null;
        }
    }

    function onTick() as Void {
        WatchUi.requestUpdate();
    }

    //! Mann ueber Bord in Rot, alles andere ruhiger. Ein Ankerplatz ist
    //! kein Notfall und soll auch nicht so aussehen.
    private function accentColor() as Number {
        return (_type == EventTypes.MOB) ? Graphics.COLOR_RED : Graphics.COLOR_BLUE;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.03, Graphics.FONT_XTINY,
            EventTypes.label(_type), Graphics.TEXT_JUSTIFY_CENTER);

        // Die Position zuerst und so gross wie moeglich: sie ist das, was
        // man notfalls per Funk weitergibt. Leuchtgelb, weil das auf dem
        // MIP-Display auch bei praller Sonne noch herausspringt.
        var latText = Formatter.latitude(_lat);
        var lonText = Formatter.longitude(_lon);
        var font = coordinateFont(dc, w, latText, lonText);

        // Der Zeilenabstand kommt aus der Schrifthoehe, nicht aus einem
        // Anteil der Displayhoehe: welche Schrift es wird, entscheidet
        // sich erst zur Laufzeit. Mit festen Anteilen ueberlappten die
        // beiden Zeilen, sobald die groesste Schrift gewaehlt wurde.
        var lineHeight = dc.getFontHeight(font);
        var latY = (h * 0.123).toNumber();

        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, latY, font, latText, Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(cx, latY + lineHeight, font, lonText, Graphics.TEXT_JUSTIFY_CENTER);

        drawGuidance(dc, w, h, cx);

        // Bei "Anchor down" laesst sich von hier aus die Ankerwache
        // setzen -- genau dann hat man den Platz vor Augen.
        if (_type == EventTypes.ANCHOR_DOWN) {
            drawButtonHint(dc, w, h);

            if (!_model.getAnchorWatch().isActive()) {
                drawAnchorHint(dc, h, cx);
            }
        }
    }

    //! Der Hinweis unter der Peilung, wenn er denn hinpasst.
    //!
    //! Er stand frueher auf 0.93 der Hoehe und war dort gleich doppelt
    //! unbrauchbar: er lief in die Distanzzeile darueber und zwei Pixel
    //! ueber den unteren Displayrand hinaus, und auf dieser Hoehe ist das
    //! runde Display nur noch gut 100 Pixel breit -- zu schmal fuer den
    //! Text.
    private function drawAnchorHint(dc as Dc, h as Number, cx as Number) as Void {
        var text = WatchUi.loadResource(Rez.Strings.AnchorSetHint) as String;
        var y = (h * 0.85).toNumber();

        // Lieber nichts zeigen als etwas Abgeschnittenes: bei einer
        // laengeren Uebersetzung faellt der Hinweis weg, der Balken an der
        // Taste bleibt.
        if (dc.getTextWidthInPixels(text, Graphics.FONT_XTINY)
                > Scale.chordWidth(dc, y + dc.getFontHeight(Graphics.FONT_XTINY))) {
            return;
        }

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, y, Graphics.FONT_XTINY, text, Graphics.TEXT_JUSTIFY_CENTER);
    }

    //! Markierung am Displayrand auf Hoehe der Start-Taste.
    //!
    //! Ohne sie sieht die Ansicht wie eine reine Anzeige aus, und dass
    //! Start hier etwas tut, findet man nur durch Ausprobieren. Die Uhr
    //! selbst markiert belegte Tasten genauso.
    //!
    //! Als **Bogen entlang des Randes**, nicht als gerader Balken: das
    //! Display ist rund, ein senkrechtes Rechteck muesste weit nach innen
    //! rutschen, um nicht ueber die Kante zu laufen, und sitzt dann sichtbar
    //! neben der Taste statt an ihr.
    //!
    //! Die Start-Taste sitzt auf der Forerunner rechts oben. Vom
    //! Mittelpunkt aus sind das rund 12 bis 30 Grad, gemessen ab drei Uhr
    //! gegen den Uhrzeigersinn.
    private function drawButtonHint(dc as Dc, w as Number, h as Number) as Void {
        var radius = (w < h) ? w : h;
        radius = radius / 2 - Scale.px(dc, 3);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Scale.px(dc, 5));
        dc.drawArc(w / 2, h / 2, radius, Graphics.ARC_COUNTER_CLOCKWISE, 12, 30);
        dc.setPenWidth(1);
    }

    //! Start oeffnet bei "Anchor down" das Ankermenue.
    //!
    //! Die Wache laeuft danach immer noch nicht -- sie startet erst, wenn
    //! man sie dort anklickt und den Kreis bestaetigt. Man ankert nicht
    //! jedes Mal fuer die Nacht, und ein Mittagsstopp braucht keinen Alarm.
    function onAnchorMenu() as Boolean {
        if (_type != EventTypes.ANCHOR_DOWN) {
            return false;
        }

        WatchUi.pushView(buildAnchorMenu(_model),
            new AnchorMenuDelegate(_model, _lat, _lon), WatchUi.SLIDE_UP);
        return true;
    }

    //! Die groesste Schrift, in der beide Koordinaten noch ganz aufs
    //! Display passen.
    //!
    //! Gemessen statt geschaetzt: die Breite haengt von der Geraeteschrift
    //! ab, und abgeschnittene Koordinaten waeren hier das Schlimmste, was
    //! passieren kann.
    private function coordinateFont(dc as Dc, w as Number,
                                    latText as String, lonText as String) as Graphics.FontType {
        var available = w * 0.90;
        var candidates = [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY]
            as Array<Graphics.FontType>;

        for (var i = 0; i < candidates.size(); i++) {
            var font = candidates[i];
            var widest = dc.getTextWidthInPixels(latText, font);
            var lonWidth = dc.getTextWidthInPixels(lonText, font);
            if (lonWidth > widest) {
                widest = lonWidth;
            }
            if (widest <= available) {
                return font;
            }
        }

        return Graphics.FONT_XTINY;
    }

    //! Pfeil, Peilung und Entfernung. Fehlt die eigene oder die gemerkte
    //! Position, bleibt nur ein Hinweis -- eine falsche Richtung waere hier
    //! schlimmer als gar keine.
    private function drawGuidance(dc as Dc, w as Number, h as Number, cx as Number) as Void {
        var markLat = _lat;
        var markLon = _lon;
        var ownLat = _model.getLatitude();
        var ownLon = _model.getLongitude();

        if (markLat == null || markLon == null || ownLat == null || ownLon == null) {
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.52, Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.MobNoFix) as String,
                Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        var metres = Geo.distance(ownLat, ownLon, markLat, markLon);
        var circleY = (h * 0.538).toNumber();
        var radius = (h * 0.10).toNumber();

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, circleY, radius);

        // Steht man praktisch auf der Position, gibt es keine sinnvolle
        // Richtung -- die Peilung waere reines Rauschen aus zwei fast
        // gleichen Koordinaten. Das ist direkt nach dem Ausloesen von MOB
        // der Normalfall, deshalb lieber ehrlich nichts zeigen als eine
        // Richtung, der jemand folgt.
        var tooClose = (metres < 5.0);
        var bearingText = "---°";

        if (!tooClose) {
            var bearing = Geo.bearing(ownLat, ownLon, markLat, markLon);
            bearingText = Formatter.degrees(bearing) + "°";

            // Relativ zum eigenen Kurs zeichnen, wenn einer bekannt ist.
            var cog = _model.getCog();
            var relative = (cog != null);

            if (!relative) {
                // Ohne eigenen Kurs ist der Kreis nordorientiert. Das muss
                // dranstehen, sonst steuert man in die falsche Richtung.
                dc.drawText(cx, circleY - radius - Scale.px(dc, 20), Graphics.FONT_XTINY, "N",
                    Graphics.TEXT_JUSTIFY_CENTER);
            }

            drawArrow(dc, cx, circleY, radius, relative ? (bearing - cog) : bearing);
        }

        // Entfernung. Unter einer Kabellaenge in Metern, darueber in
        // Seemeilen -- bei 80 m hilft "0.04 nm" niemandem, und bei der
        // Ankerwache sind Meter ohnehin die einzig brauchbare Einheit.
        var distanceText;
        if (metres < 185.2) {
            distanceText = metres.format("%.0f") + " m";
        } else {
            distanceText = Formatter.nauticalMilesFine(metres.toNumber()) + " nm";
        }

        drawBearingAndDistance(dc, h, cx, bearingText, distanceText, tooClose);
    }

    //! Peilung und Entfernung **nebeneinander** auf einer Zeile.
    //!
    //! Untereinander gingen sie nicht auf, und das war kein knapper Fall:
    //! die Peilungsschrift ist auf der fr955 47 Pixel hoch, die Entfernung
    //! 29, unter dem Kreis bleiben aber nur 86 Pixel bis zum Displayrand.
    //! Die Zeilen liefen ineinander, und die Entfernung stand so weit
    //! unten, dass sie in Seemeilen (96 Pixel breit) nicht mehr in die dort
    //! noch 84 Pixel breite Flaeche passte.
    //!
    //! Nebeneinander stehen sie ausserdem richtiger: wohin und wie weit
    //! gehoeren zusammen und werden zusammen gelesen.
    private function drawBearingAndDistance(dc as Dc, h as Number, cx as Number,
                                            bearingText as String, distanceText as String,
                                            tooClose as Boolean) as Void {
        var distanceFont = Graphics.FONT_TINY;
        var gap = Scale.px(dc, 10);
        var top = (h * 0.654).toNumber();

        var bearingFont = pickBearingFont(dc, top, gap);

        var bearingWidth = dc.getTextWidthInPixels(bearingText, bearingFont);
        var distanceWidth = dc.getTextWidthInPixels(distanceText, distanceFont);

        var left = cx - (bearingWidth + gap + distanceWidth) / 2;

        // Auf gemeinsamer Unterkante statt gemeinsamer Oberkante -- sonst
        // haengt die kleinere Schrift oben in der Luft.
        var distanceTop = top + dc.getFontHeight(bearingFont)
            - dc.getFontHeight(distanceFont);

        dc.setColor(tooClose ? Graphics.COLOR_DK_GRAY : Graphics.COLOR_WHITE,
            Graphics.COLOR_TRANSPARENT);
        dc.drawText(left, top, bearingFont, bearingText, Graphics.TEXT_JUSTIFY_LEFT);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + bearingWidth + gap, distanceTop, distanceFont, distanceText,
            Graphics.TEXT_JUSTIFY_LEFT);
    }

    //! Die groesste Schrift fuer die Peilung, bei der Peilung und
    //! Entfernung nebeneinander noch ganz aufs runde Display passen.
    //!
    //! Gemessen am **breitestmoeglichen** Inhalt, nicht am aktuellen: sonst
    //! bekaeme "---°" eine andere Schrift als "088°", und mit der Schrift
    //! aenderte sich die Hoehe der Zeile, waehrend man draufschaut. Dieselbe
    //! Falle steckt in der Hauptanzeige hinter bigValueFont().
    //!
    //! Auf der fr955 bleibt es bei FONT_NUMBER_MILD. Auf der fr970 nicht:
    //! die Gerateschriften wachsen dort staerker als das Display (47 -> 91
    //! Pixel Hoehe bei 1.75-facher Displaygroesse), die Zeile braeuchte 344
    //! Pixel und haette nur 322.
    private function pickBearingFont(dc as Dc, top as Number, gap as Number) as Graphics.FontType {
        var distanceFont = Graphics.FONT_TINY;
        var distanceHeight = dc.getFontHeight(distanceFont);
        var needed = gap + dc.getTextWidthInPixels("88.88 nm", distanceFont);

        var candidates = [Graphics.FONT_NUMBER_MILD, Graphics.FONT_MEDIUM,
                          Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>;

        for (var i = 0; i < candidates.size(); i++) {
            var font = candidates[i];

            var height = dc.getFontHeight(font);
            if (height < distanceHeight) {
                height = distanceHeight;
            }

            var total = dc.getTextWidthInPixels("888°", font) + needed;
            if (total <= Scale.chordWidth(dc, top + height)) {
                return font;
            }
        }

        return Graphics.FONT_TINY;
    }

    //! Ein Pfeil, gedreht um angle Grad. 0 zeigt nach oben.
    //!
    //! Spitze und Schaft werden getrennt gezeichnet. Ein blosses Dreieck
    //! laesst sich verkehrt herum lesen -- bei einem Pfeil mit Schaft ist
    //! nie zweifelhaft, wo vorne ist, und genau darauf kommt es hier an.
    private function drawArrow(dc as Dc, cx as Number, cy as Number,
                               length as Number, angle as Number) as Void {
        var rad = angle * Math.PI / 180.0;
        var sin = Math.sin(rad);
        var cos = Math.cos(rad);

        dc.setColor(accentColor(), Graphics.COLOR_TRANSPARENT);

        // Spitze
        dc.fillPolygon([
            rotate(cx, cy, 0, -length, sin, cos),
            rotate(cx, cy, -length * 0.5, -length * 0.15, sin, cos),
            rotate(cx, cy, length * 0.5, -length * 0.15, sin, cos)
        ] as Array<[Numeric, Numeric]>);

        // Schaft
        dc.fillPolygon([
            rotate(cx, cy, -length * 0.17, -length * 0.15, sin, cos),
            rotate(cx, cy, length * 0.17, -length * 0.15, sin, cos),
            rotate(cx, cy, length * 0.17, length * 0.75, sin, cos),
            rotate(cx, cy, -length * 0.17, length * 0.75, sin, cos)
        ] as Array<[Numeric, Numeric]>);
    }

    //! Einen Punkt um den Mittelpunkt drehen. x zeigt nach rechts, y nach
    //! unten -- deshalb steht beim Drehen ein Minus vor dem y-Anteil.
    private function rotate(cx as Number, cy as Number, x as Numeric, y as Numeric,
                            sin as Double, cos as Double) as [Numeric, Numeric] {
        return [
            cx + (x * cos - y * sin),
            cy + (x * sin + y * cos)
        ] as [Numeric, Numeric];
    }
}

//! Zurueck zur vorherigen Ansicht. Die Position bleibt im Protokoll, die
//! Ansicht laesst sich von dort jederzeit wieder oeffnen.
class PositionDelegate extends WatchUi.BehaviorDelegate {

    private var _view as PositionView;

    function initialize(view as PositionView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onSelect() as Boolean {
        return _view.onAnchorMenu();
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
