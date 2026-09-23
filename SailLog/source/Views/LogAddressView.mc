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

    //! Der Teil der Adresse vor dem Themennamen.
    const HOST = "ntfy.sh/";

    //! Sicherheitsabstand beim Einpassen der Adresszeile. Ohne ihn saesse
    //! sie pixelgenau an der Displaykante.
    const TEXT_MARGIN = 8;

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
        var cx = w / 2;
        var font = Graphics.FONT_XTINY;
        var lineHeight = dc.getFontHeight(font);

        var side = actualSide(dc);
        var quiet = (side * QUIET_FRACTION).toNumber();
        var top = codeTop(dc, side, quiet, lineHeight);

        drawCodeAt(dc, (w - side) / 2, top, side);

        // Der Titel nur, wenn oberhalb der Ruhezone noch eine Zeile
        // hinpasst. Rueckt der Code wegen der Adresse weit nach oben,
        // faellt er weg -- der Menueeintrag, ueber den man hierher kommt,
        // heisst ohnehin genauso.
        var titleTop = top - quiet - lineHeight;
        if (titleTop >= 0) {
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, titleTop, font,
                WatchUi.loadResource(Rez.Strings.MenuLogAddress) as String,
                Graphics.TEXT_JUSTIFY_CENTER);
        }

        drawAddressLine(dc, cx, top + side + quiet, font);
    }

    //! Die Hoehe, in der der Code sitzt.
    //!
    //! Mittig waere das Naheliegende und war es auch zuerst -- nur wird das
    //! runde Display unter dem Code rasch schmal, und die vollstaendige
    //! Adresse fand dort keinen Platz mehr: auf der fr955 braucht sie 177
    //! Pixel, auf Hoehe der Zeile standen 158 zur Verfuegung.
    //!
    //! Der Code rueckt deshalb so weit nach oben, dass die Zeile darunter
    //! ganz hineinpasst, aber nur so weit, wie seine **oberen Ecken ihre
    //! Ruhezone behalten**. Beide Grenzen kommen aus derselben Rechnung:
    //! auf einem runden Display ist die halbe nutzbare Breite auf der
    //! Hoehe y gleich der Wurzel aus r² - (y - r)².
    private function codeTop(dc as Dc, side as Number, quiet as Number,
                             lineHeight as Number) as Number {
        var r = radius(dc);
        var centered = (dc.getHeight() - side) / 2;

        var half = (addressWidth(dc, Graphics.FONT_XTINY) + TEXT_MARGIN) / 2;
        if (half >= r) {
            return centered;
        }

        // Tiefste Unterkante, auf der die Zeile noch ganz aufs Display passt.
        var lowest = r + Math.sqrt(r * r - half * half);
        var wanted = (lowest - lineHeight - quiet - side).toNumber();
        if (wanted >= centered) {
            return centered;
        }

        // Und nicht hoeher, als die oberen Ecken ihre Ruhezone behalten.
        var inner = r - quiet;
        var room = inner * inner - (side / 2) * (side / 2);
        if (room <= 0) {
            return centered;
        }

        var highest = (r - Math.sqrt(room)).toNumber();
        return (wanted < highest) ? highest : wanted;
    }

    //! Halbe Kantenlaenge des Displays.
    private function radius(dc as Dc) as Number {
        var size = dc.getWidth();
        if (dc.getHeight() < size) {
            size = dc.getHeight();
        }
        return size / 2;
    }

    //! Breite der vollstaendigen Adresse als eine Zeile.
    private function addressWidth(dc as Dc, font as Graphics.FontType) as Number {
        return dc.getTextWidthInPixels(HOST, font)
            + dc.getTextWidthInPixels(NtfyTopic.get(), font);
    }

    //! Tatsaechliche Kantenlaenge des Codes in Pixeln.
    private function actualSide(dc as Dc) as Number {
        var bitmap = _bitmap;
        if (bitmap != null) {
            return bitmap.getWidth();
        }

        return (_matrix as QrMatrix).getSize() * moduleSize(dc);
    }

    //! Breite eines Moduls in Pixeln.
    //!
    //! Ganzzahlig: ein Modul, das mal zwei und mal drei Pixel breit waere,
    //! ergibt ein unregelmaessiges Raster, und genau daran verschlucken
    //! sich Scanner.
    private function moduleSize(dc as Dc) as Number {
        var pixels = codeSide(dc) / (_matrix as QrMatrix).getSize();
        return (pixels < 1) ? 1 : pixels;
    }

    private function drawCodeAt(dc as Dc, left as Number, top as Number,
                                side as Number) as Void {
        var bitmap = _bitmap;
        if (bitmap != null) {
            dc.drawBitmap(left, top, bitmap);
            return;
        }

        var matrix = _matrix as QrMatrix;
        var count = matrix.getSize();
        var unit = moduleSize(dc);

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);

        for (var y = 0; y < count; y++) {
            // Zusammenhaengende dunkle Module einer Zeile als ein einziges
            // Rechteck. Einzeln waeren es bis zu 625 Zeichenbefehle je Bild.
            var runStart = -1;

            for (var x = 0; x < count; x++) {
                if (matrix.isDark(x, y)) {
                    if (runStart < 0) {
                        runStart = x;
                    }
                } else if (runStart >= 0) {
                    dc.fillRectangle(left + runStart * unit, top + y * unit,
                        (x - runStart) * unit, unit);
                    runStart = -1;
                }
            }

            if (runStart >= 0) {
                dc.fillRectangle(left + runStart * unit, top + y * unit,
                    (count - runStart) * unit, unit);
            }
        }
    }

    //! Die Adresse in einer Zeile unter dem Code, Host grau und Name
    //! schwarz.
    //!
    //! Sie steht da fuer den Fall, dass das Scannen nicht klappt -- dann
    //! muss die ganze Adresse ablesbar sein, nicht nur der Name.
    private function drawAddressLine(dc as Dc, cx as Number, y as Number,
                                     font as Graphics.FontType) as Void {
        var topic = NtfyTopic.get();
        var hostWidth = dc.getTextWidthInPixels(HOST, font);
        var total = hostWidth + dc.getTextWidthInPixels(topic, font);

        // Letzter Rueckfall: passt die Zeile selbst nach dem Hochruecken
        // nicht, faellt der Host weg. Er steht ohnehin im Code, und in der
        // ntfy-App traegt man ohne ihn nur den Namen ein. Das greift erst
        // bei einem sehr langen eigenen Themennamen.
        if (total > usableWidth(dc, y + dc.getFontHeight(font))) {
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y, font, topic, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        var x = cx - total / 2;
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, HOST, Graphics.TEXT_JUSTIFY_LEFT);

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
