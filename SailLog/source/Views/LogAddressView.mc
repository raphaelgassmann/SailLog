import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Zeigt die Adresse, unter der das Protokoll ankommt.
//!
//! Man haelt das Handy davor und scannt; die Adresse steht zusaetzlich als
//! Text darunter, falls das Scannen nicht klappt. Danach braucht man diese
//! Ansicht nicht mehr -- sie steht im Menue, weil der erzeugte Name sonst
//! nirgends zu sehen waere.
//!
//! **Weisser Hintergrund, als einzige Ansicht der App.** Ein QR-Code
//! braucht rundherum eine helle Ruhezone, sonst findet der Scanner seine
//! Kanten nicht. Mit einer weissen Karte auf schwarzem Grund bliebe auf
//! dem runden Display kaum Platz fuer den Code selbst: die Ecken einer
//! solchen Karte fielen ueber den Displayrand hinaus. So ist die Ruhezone
//! die ganze uebrige Flaeche, und der Code darf entsprechend gross werden.
class LogAddressView extends WatchUi.View {

    //! Anteil der Displayhoehe, den der Code einnimmt. Der Rest traegt
    //! Titel, Adresse und die Ruhezone.
    //!
    //! Der Wert ist auf die fr955 eingepasst: 260 * 0.50 = 130, geteilt
    //! durch die 25 Module der ueblichen Adresse ergibt **genau 5 Pixel je
    //! Modul**. Mit 0.48 waeren es 124 und damit nach dem Abrunden nur
    //! noch 4 -- ein Fuenftel weniger, ohne dass ein Pixel gewonnen waere.
    const CODE_FRACTION = 0.50;

    //! Ruhezone als Anteil der Codebreite. Bei 25 Modulen sind das die
    //! vier Module, die die Norm verlangt.
    const QUIET_FRACTION = 0.16;

    //! Der Code als fertiges Bild -- nur auf Geraeten mit ScanCode.
    private var _bitmap as Graphics.BufferedBitmap or Null;

    //! Der selbst gerechnete Code, wenn es ScanCode nicht gibt.
    private var _matrix as QrMatrix or Null;

    function initialize() {
        View.initialize();
        _bitmap = null;
        _matrix = null;
    }

    //! Der Code wird hier gebaut, nicht in onUpdate: er haengt nur am
    //! Themennamen, und der aendert sich waehrend der Ansicht nicht.
    function onLayout(dc as Dc) as Void {
        var url = "https://" + NtfyTopic.url();

        // ScanCode ist der bessere Weg, wo es ihn gibt: Garmins eigener
        // Erzeuger beherrscht alle Versionen und Fehlerkorrekturstufen.
        // Er kam erst mit Connect IQ 6.0.0 -- die fr970 hat ihn, die
        // fr955 mit 5.2.0 nicht.
        if (Toybox has :ScanCode) {
            _bitmap = buildBitmap(dc, url);
        }

        if (_bitmap == null) {
            _matrix = Qr.encode(url);
        }
    }

    function onUpdate(dc as Dc) as Void {
        if (_bitmap == null && _matrix == null) {
            drawTextOnly(dc);
            return;
        }

        drawCodePage(dc);
    }

    // ---------------------------------------------------------------
    // Code erzeugen
    // ---------------------------------------------------------------

    private function buildBitmap(dc as Dc, url as String) as Graphics.BufferedBitmap or Null {
        try {
            return ScanCode.createQrCodeImage(url, ScanCode.QR_CODE_ECC_MEDIUM,
                codeSide(dc), null);
        } catch (e) {
            // Reicht der Grafikspeicher nicht, wird unten der eigene
            // Erzeuger versucht und notfalls nur der Text gezeigt.
            return null;
        }
    }

    //! Angestrebte Kantenlaenge des Codes.
    private function codeSide(dc as Dc) as Number {
        return (dc.getHeight() * CODE_FRACTION).toNumber();
    }

    //! Wie breit das runde Display auf der Hoehe y noch ist.
    //!
    //! Fuer eine Textzeile zaehlt ihre **Unterkante**: dort ist sie am
    //! weitesten von der Mitte entfernt und das Display am schmalsten.
    //! Eine feste Prozentzahl der Breite taugt hier nicht -- am unteren
    //! Rand liegt sie um mehr als das Doppelte daneben.
    private function usableWidth(dc as Dc, y as Number) as Number {
        var radius = dc.getWidth();
        if (dc.getHeight() < radius) {
            radius = dc.getHeight();
        }
        radius = radius / 2;

        var offset = y - radius;
        if (offset < 0) {
            offset = -offset;
        }
        if (offset >= radius) {
            return 0;
        }

        return (2 * Math.sqrt(radius * radius - offset * offset)).toNumber();
    }

    // ---------------------------------------------------------------
    // Anzeige mit Code
    // ---------------------------------------------------------------

    private function drawCodePage(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_WHITE);
        dc.clear();

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        // Der Code sitzt in der Mitte des Displays. Auf einem runden
        // Display ist das die Lage, bei der seine Ecken am weitesten vom
        // Rand entfernt sind -- und dort ist die Ruhezone am knappsten.
        var side = drawCode(dc, w, h);
        var top = (h - side) / 2;
        var quiet = (side * QUIET_FRACTION).toNumber();

        var titleHeight = dc.getFontHeight(Graphics.FONT_XTINY);
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, top - quiet - titleHeight, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.MenuLogAddress) as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        drawAddressLine(dc, w, cx, top + side + quiet);
    }

    //! Den Code zeichnen und seine tatsaechliche Kantenlaenge liefern.
    private function drawCode(dc as Dc, w as Number, h as Number) as Number {
        var bitmap = _bitmap;
        if (bitmap != null) {
            var side = bitmap.getWidth();
            dc.drawBitmap((w - side) / 2, (h - side) / 2, bitmap);
            return side;
        }

        var matrix = _matrix as QrMatrix;
        var count = matrix.getSize();

        // Ganzzahlige Modulbreite: ein Modul, das mal zwei und mal drei
        // Pixel breit waere, ergibt ein unregelmaessiges Raster, und genau
        // daran verschlucken sich Scanner.
        var moduleSize = codeSide(dc) / count;
        if (moduleSize < 1) {
            moduleSize = 1;
        }

        var side = count * moduleSize;
        var left = (w - side) / 2;
        var top = (h - side) / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);

        for (var y = 0; y < count; y++) {
            // Zusammenhaengende dunkle Module einer Zeile als ein einziges
            // Rechteck. Einzeln waeren es bis zu 625 Zeichenbefehle je
            // Bild.
            var runStart = -1;

            for (var x = 0; x < count; x++) {
                if (matrix.isDark(x, y)) {
                    if (runStart < 0) {
                        runStart = x;
                    }
                } else if (runStart >= 0) {
                    dc.fillRectangle(left + runStart * moduleSize, top + y * moduleSize,
                        (x - runStart) * moduleSize, moduleSize);
                    runStart = -1;
                }
            }

            if (runStart >= 0) {
                dc.fillRectangle(left + runStart * moduleSize, top + y * moduleSize,
                    (count - runStart) * moduleSize, moduleSize);
            }
        }

        return side;
    }

    //! Die Adresse in einer Zeile unter dem Code, Host grau und Name
    //! schwarz.
    //!
    //! Sie steht da fuer den Fall, dass das Scannen nicht klappt -- dann
    //! muss die ganze Adresse ablesbar sein, nicht nur der Name.
    private function drawAddressLine(dc as Dc, w as Number, cx as Number, y as Number) as Void {
        var host = "ntfy.sh/";
        var topic = NtfyTopic.get();
        var font = Graphics.FONT_XTINY;

        var hostWidth = dc.getTextWidthInPixels(host, font);
        var total = hostWidth + dc.getTextWidthInPixels(topic, font);

        // Passt die ganze Zeile nicht, faellt der Host weg: er steht
        // ohnehin im Code, und in der ntfy-App traegt man ohne ihn nur den
        // Namen ein. Auf der fr955 ist genau das der Normalfall -- die
        // volle Adresse braucht 177 Pixel, unter dem Code stehen an dieser
        // Hoehe aber nur rund 158 zur Verfuegung.
        if (total > usableWidth(dc, y + dc.getFontHeight(font))) {
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y, font, topic, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        var x = cx - total / 2;
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, host, Graphics.TEXT_JUSTIFY_LEFT);

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + hostWidth, y, font, topic, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // ---------------------------------------------------------------
    // Anzeige ohne Code
    // ---------------------------------------------------------------

    //! Rueckfall, wenn sich kein Code erzeugen liess -- etwa weil ein
    //! eigener Themenname zu lang ist. Dunkel wie der Rest der App.
    private function drawTextOnly(dc as Dc) as Void {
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
        // und dann waere die Kennung nicht mehr abzulesen.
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
