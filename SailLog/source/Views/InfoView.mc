import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Was zur App selbst gehoert: Name, Version und das Geraet, auf dem sie
//! laeuft.
//!
//! Die Version steht als String-Ressource und nicht im Manifest -- das
//! Manifest in Version 3 hat kein Versionsfeld, die Nummer vergibt sonst
//! der Connect IQ Store. Beim Sideload gibt es die also nicht, und ohne
//! Anzeige laesst sich nicht sagen, welcher Stand auf der Uhr liegt.
class InfoView extends WatchUi.View {

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.20, Graphics.FONT_MEDIUM,
            WatchUi.loadResource(Rez.Strings.AppName) as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.40, Graphics.FONT_TINY,
            WatchUi.loadResource(Rez.Strings.AppVersion) as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        // Das Geraet dazu: die Anzeige ist auf 260 px ausgelegt, und beim
        // Nachfragen ist es gut zu wissen, worauf sie gerade laeuft.
        var settings = System.getDeviceSettings();
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.58, Graphics.FONT_XTINY,
            settings.screenWidth.format("%d") + " x "
                + settings.screenHeight.format("%d"),
            Graphics.TEXT_JUSTIFY_CENTER);

        var version = settings.monkeyVersion;
        dc.drawText(cx, h * 0.70, Graphics.FONT_XTINY,
            "CIQ " + version[0].format("%d") + "." + version[1].format("%d")
                + "." + version[2].format("%d"),
            Graphics.TEXT_JUSTIFY_CENTER);
    }
}

class InfoDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
