import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Die Ankerwache als Bild: der Ankerplatz in der Mitte, der Schwojkreis
//! aussen, das Boot dazwischen und der Weg, den es seit dem Ankern
//! genommen hat.
//!
//! Norden ist oben. Bei einer Ankerwache ist das die brauchbare
//! Ausrichtung -- man vergleicht das Bild mit dem, was man an Land sieht,
//! und das Boot dreht sich unter einem weg.
module AnchorView {

    //! Wo der Schwojkreis liegt, als Anteil des Displayradius.
    //!
    //! Nicht ganz aussen: treibt das Boot aus dem Kreis, muss es noch zu
    //! sehen sein. Der Ring dazwischen ist die Alarmzone.
    const CIRCLE_FRACTION = 0.80;

    //! Weiter draussen wird nicht mehr gezeichnet, sonst laege das Boot
    //! ausserhalb des Displays.
    const MAX_FRACTION = 0.97;

    //! Die Ankerwache zeichnen. Nimmt die ganze Flaeche ein.
    function draw(dc as Dc, watch as AnchorWatch) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;

        var displayRadius = ((w < h) ? w : h) / 2;
        var circleRadius = (displayRadius * CIRCLE_FRACTION).toNumber();

        // Meter je Bildpunkt -- damit werden alle Abstaende umgerechnet.
        var scale = circleRadius.toFloat() / watch.getRadius();

        // Der Bootspunkt wird einmal gerechnet und zweimal gebraucht: die
        // Verlaufslinie laeuft bis zu ihm, der Punkt sitzt darauf.
        var boat = boatPoint(cx, cy, displayRadius, scale, watch);

        drawSwingCircle(dc, cx, cy, circleRadius, watch.isOutside());
        drawTrack(dc, cx, cy, scale, watch, boat);
        drawBoat(dc, boat, watch.isOutside());
        drawAnchor(dc, cx, cy);
        drawReadout(dc, cx, h, watch);
    }

    //! Der Schwojkreis. Rot, sobald das Boot heraus ist.
    function drawSwingCircle(dc as Dc, cx as Number, cy as Number,
                             radius as Number, outside as Boolean) as Void {
        dc.setColor(outside ? Graphics.COLOR_RED : Graphics.COLOR_DK_GRAY,
            Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Scale.px(dc, outside ? 4 : 2));
        dc.drawCircle(cx, cy, radius);
        dc.setPenWidth(1);
    }

    //! Der Ankerplatz: ein kleines Kreuz im Mittelpunkt.
    function drawAnchor(dc as Dc, cx as Number, cy as Number) as Void {
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        var arm = Scale.px(dc, 6);
        dc.setPenWidth(Scale.px(dc, 3));
        dc.drawLine(cx - arm, cy, cx + arm, cy);
        dc.drawLine(cx, cy - arm, cx, cy + arm);
        dc.setPenWidth(1);
        dc.fillCircle(cx, cy, Scale.px(dc, 3));
    }

    //! Der gefahrene Weg als Linienzug, bis zum aktuellen Standort.
    //!
    //! Die Punkte liegen bereits als Meter-Versatz vor, gerechnet beim
    //! Einfuegen. Hier bleiben je Punkt zwei Multiplikationen -- vorher
    //! standen hier Haversine und Grosskreispeilung fuer jeden Punkt bei
    //! jedem Bildaufbau, was bei einer Nacht voller Punkte den Watchdog
    //! haette wecken koennen.
    //!
    //! Das letzte Stueck laeuft vom juengsten Verlaufspunkt bis zum
    //! weissen Standortpunkt und wandert mit ihm. Der Verlauf waechst nur
    //! jede Minute; ohne dieses Stueck haengt der Standort scheinbar
    //! losgeloest im Kreis, und es ist nicht zu sehen, dass er das Ende
    //! derselben Spur ist. Nach der naechsten Minute ist aus dem
    //! wandernden Stueck ein fester Abschnitt geworden.
    function drawTrack(dc as Dc, cx as Number, cy as Number, scale as Float,
                       watch as AnchorWatch, boat as [Number, Number]) as Void {
        var count = watch.getTrackCount();
        if (count < 1) {
            return;
        }

        dc.setColor(Graphics.COLOR_DK_BLUE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Scale.px(dc, 2));

        var previousX = cx + (watch.getTrackEast(0) * scale).toNumber();
        var previousY = cy - (watch.getTrackNorth(0) * scale).toNumber();

        for (var i = 1; i < count; i++) {
            // Ost nach rechts, Nord nach oben -- der Bildschirm zaehlt y
            // nach unten, daher das Minus.
            var x = cx + (watch.getTrackEast(i) * scale).toNumber();
            var y = cy - (watch.getTrackNorth(i) * scale).toNumber();

            dc.drawLine(previousX, previousY, x, y);
            previousX = x;
            previousY = y;
        }

        // Das lebende Stueck bis zum Standort.
        dc.drawLine(previousX, previousY, boat[0], boat[1]);
        dc.setPenWidth(1);
    }

    //! Bildschirmposition des Bootes.
    function boatPoint(cx as Number, cy as Number, maxRadius as Number,
                       scale as Float, watch as AnchorWatch) as [Number, Number] {
        return offsetPoint(cx, cy, maxRadius, watch.getDistance() * scale,
            watch.getBearing());
    }

    //! Das Boot als Punkt, rot ausserhalb des Kreises.
    function drawBoat(dc as Dc, boat as [Number, Number], outside as Boolean) as Void {
        dc.setColor(outside ? Graphics.COLOR_RED : Graphics.COLOR_WHITE,
            Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(boat[0], boat[1], Scale.px(dc, 5));
    }

    //! Abstand und Radius als Zahlen, damit die Lage auch ablesbar ist
    //! und nicht nur geschaetzt werden muss.
    function drawReadout(dc as Dc, cx as Number, h as Number,
                         watch as AnchorWatch) as Void {
        var text = watch.getDistance().format("%.0f") + " / "
            + watch.getRadius().format("%d") + " m";

        dc.setColor(watch.isOutside() ? Graphics.COLOR_RED : Graphics.COLOR_LT_GRAY,
            Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.80, Graphics.FONT_XTINY, text,
            Graphics.TEXT_JUSTIFY_CENTER);
    }

    //! Punkt im Abstand pixels unter der Peilung bearing, Norden oben.
    function offsetPoint(cx as Number, cy as Number, maxRadius as Number,
                         pixels as Float, bearing as Number) as [Number, Number] {
        // Nicht ueber den Displayrand hinaus: sonst verschwindet das Boot
        // genau dann, wenn es interessant wird.
        var limit = maxRadius * MAX_FRACTION;
        var r = (pixels > limit) ? limit : pixels;

        // Peilung 0 ist Norden, also nach oben. Der Bildschirm zaehlt y
        // nach unten, daher das Minus beim Kosinus.
        var rad = bearing * Math.PI / 180.0;
        return [
            (cx + r * Math.sin(rad)).toNumber(),
            (cy - r * Math.cos(rad)).toNumber()
        ] as [Number, Number];
    }
}
