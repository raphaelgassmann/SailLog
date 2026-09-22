import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Zeigt die Adresse, unter der das Protokoll ankommt.
//!
//! Nur zum Ablesen: den Namen traegt man einmal in der ntfy-App auf dem
//! Handy ein, danach braucht man diese Ansicht nicht mehr. Sie steht im
//! Menue, weil der erzeugte Name sonst nirgends zu sehen waere.
class LogAddressView extends WatchUi.View {

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.14, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.MenuLogAddress) as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        // Die vollstaendige Adresse, auf zwei Zeilen umgebrochen: als
        // ganze URL passt sie nur in der kleinsten Schrift aufs Display,
        // und dann waere die Kennung nicht mehr abzulesen. Mit dem
        // sichtbaren "https://" ist trotzdem klar, dass das eine Adresse
        // fuer den Browser ist und nicht nur ein Name fuer die App.
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.34, Graphics.FONT_XTINY, "https://ntfy.sh/",
            Graphics.TEXT_JUSTIFY_CENTER);

        var topic = NtfyTopic.get();
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.45, topicFont(dc, w, topic), topic,
            Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.72, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.LogAddressHint) as String,
            Graphics.TEXT_JUSTIFY_CENTER);
    }

    //! Die groesste Schrift, in der der Name noch ganz aufs Display passt.
    //! Er kann in den Einstellungen ueberschrieben und damit beliebig lang
    //! werden -- abgeschnitten waere er wertlos.
    private function topicFont(dc as Dc, w as Number, topic as String) as Graphics.FontType {
        var available = w * 0.86;
        var candidates = [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL,
                          Graphics.FONT_TINY] as Array<Graphics.FontType>;

        for (var i = 0; i < candidates.size(); i++) {
            if (dc.getTextWidthInPixels(topic, candidates[i]) <= available) {
                return candidates[i];
            }
        }

        return Graphics.FONT_XTINY;
    }
}

class LogAddressDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
