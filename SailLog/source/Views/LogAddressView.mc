import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Zeigt die Adresse, unter der das Protokoll ankommt.
//!
//! Auf Geraeten mit QR-Code haelt man das Handy davor, sonst traegt man den
//! Namen einmal von Hand in der ntfy-App ein. Danach braucht man diese
//! Ansicht nicht mehr; sie steht im Menue, weil der erzeugte Name sonst
//! nirgends zu sehen waere.
class LogAddressView extends WatchUi.View {

    //! Der fertige QR-Code, einmal erzeugt und behalten.
    //!
    //! Null auf Geraeten ohne ScanCode und immer dann, wenn das Erzeugen
    //! nicht geklappt hat. Beides fuehrt zur reinen Textanzeige.
    private var _qr as Graphics.BufferedBitmap or Null;

    function initialize() {
        View.initialize();
        _qr = null;
    }

    //! Der Code wird hier gebaut, nicht in onUpdate: er haengt nur am
    //! Themennamen, und der aendert sich waehrend der Ansicht nicht.
    function onLayout(dc as Dc) as Void {
        _qr = buildQrCode(dc);
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var qr = _qr;
        if (qr != null) {
            drawWithQrCode(dc, qr);
        } else {
            drawTextOnly(dc);
        }
    }

    // ---------------------------------------------------------------
    // QR-Code
    // ---------------------------------------------------------------

    //! QR-Code mit der vollstaendigen Adresse.
    //!
    //! ScanCode gibt es erst ab Connect IQ 6.0.0 -- die fr970 hat es, die
    //! fr955 mit 5.2.0 nicht. Deshalb die Abfrage mit "has" und bewusst
    //! kein import: auf der fr955 gibt es das Modul nicht, der Block wird
    //! dort nie betreten.
    private function buildQrCode(dc as Dc) as Graphics.BufferedBitmap or Null {
        if (!(Toybox has :ScanCode)) {
            return null;
        }

        try {
            // Mittlere Fehlerkorrektur: sie vertraegt 15 % Stoerung und
            // kostet bei dieser kurzen Adresse keine groessere Version,
            // die Module blieben also gleich gross.
            return ScanCode.createQrCodeImage(
                "https://" + NtfyTopic.url(),
                ScanCode.QR_CODE_ECC_MEDIUM,
                (dc.getHeight() * 0.44).toNumber(),
                null);
        } catch (e) {
            // Reicht der Grafikspeicher nicht oder ist ein eigener
            // Themenname zu lang, bleibt die Textanzeige. Der QR-Code ist
            // die Bequemlichkeit, nicht der Inhalt.
            return null;
        }
    }

    private function drawWithQrCode(dc as Dc, qr as Graphics.BufferedBitmap) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.045, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.MenuLogAddress) as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        // Weisse Flaeche unter dem Code, rundherum breiter als er selbst:
        // ein QR-Code braucht eine helle Ruhezone, sonst laeuft er in den
        // schwarzen Hintergrund und der Scanner findet seine Kanten nicht.
        var size = qr.getWidth();
        var margin = size / 8;
        var card = size + 2 * margin;
        var cardX = cx - card / 2;
        var cardY = (h * 0.13).toNumber();

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_WHITE);
        dc.fillRectangle(cardX, cardY, card, card);
        dc.drawBitmap(cardX + margin, cardY + margin, qr);

        drawAddressLine(dc, w, cx, cardY + card + (h * 0.02).toNumber());
    }

    //! Die Adresse in einer Zeile unter dem Code, Host grau und Name gelb.
    //!
    //! Sie steht da fuer den Fall, dass das Scannen nicht klappt -- dann
    //! muss die ganze Adresse ablesbar sein, nicht nur der Name.
    private function drawAddressLine(dc as Dc, w as Number, cx as Number, y as Number) as Void {
        var host = "ntfy.sh/";
        var topic = NtfyTopic.get();
        var font = Graphics.FONT_XTINY;

        var hostWidth = dc.getTextWidthInPixels(host, font);
        var total = hostWidth + dc.getTextWidthInPixels(topic, font);

        // Ein eigener Themenname kann beliebig lang werden. Passt die
        // ganze Zeile nicht, faellt der Host weg: er steht ohnehin im
        // Code und ist der Teil, den man raten kann.
        if (total > w * 0.88) {
            dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y, topicFont(dc, w, topic), topic,
                Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        var x = cx - total / 2;
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, host, Graphics.TEXT_JUSTIFY_LEFT);

        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + hostWidth, y, font, topic, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // ---------------------------------------------------------------
    // Ohne QR-Code
    // ---------------------------------------------------------------

    private function drawTextOnly(dc as Dc) as Void {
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
