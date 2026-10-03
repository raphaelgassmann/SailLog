import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Die Hauptansicht der App. Sie zeichnet je nach gewaehlter Seite entweder
//! die Live-Daten oder die letzten Protokolleintraege.
//!
//! Alles wird direkt mit dc.drawText gezeichnet statt ueber ein XML-Layout:
//! auf einem runden Display laesst sich die Aufteilung so genauer steuern,
//! und die Werte aendern sich ohnehin jede Sekunde.
class MainView extends WatchUi.View {

    private var _model as SailLogModel;

    function initialize(model as SailLogModel) {
        View.initialize();
        _model = model;
    }

    //! Ende der Rueckkehrkette: hier ist das Ziel erreicht.
    function onShow() as Void {
        _model.clearReturnToMain();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var page = _model.getPage();
        if (page == SailLogModel.PAGE_ANCHOR) {
            AnchorView.draw(dc, _model.getAnchorWatch());
        } else if (page == SailLogModel.PAGE_LOG) {
            drawLogPage(dc);
        } else {
            drawDataPage(dc);
        }

        // Das Auswahlmenue legt sich ueber die untere Haelfte. Solange es
        // offen ist, haben Meldungen und Hinweis dort nichts zu suchen --
        // SOG und COG bleiben aber oben stehen und ablesbar.
        if (_model.isQuickMenuOpen()) {
            drawQuickMenu(dc);
            return;
        }

        // Das Symbol hat Vorrang: waehrend es steht, bleibt der Textkasten
        // weg, sonst ueberlagern sich beide in der Bildmitte.
        if (!drawIcon(dc)) {
            drawMessage(dc);
        }
        drawQuickEditHint(dc);
    }

    // ---------------------------------------------------------------
    // Auswahlmenue als Overlay
    // ---------------------------------------------------------------

    //! Das Ereignismenue in der unteren Displayhaelfte.
    //!
    //! Bewusst kein gepushtes Menu2: das wuerde den Bildschirm ersetzen und
    //! die Fahrtdaten verdecken. Hier bleibt oben sichtbar, was das Boot
    //! gerade macht, waehrend man unten das Manoever waehlt.
    private function drawQuickMenu(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        var types = EventTypes.quickList();
        var index = _model.getQuickMenuIndex();
        var count = types.size();

        var panelY = (h * 0.50).toNumber();

        // Flaeche freiraeumen und mit einer Linie vom Hintergrund absetzen.
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(0, panelY, w, h - panelY);

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Scale.px(dc, 2));
        dc.drawLine(w * 0.10, panelY, w * 0.90, panelY);
        dc.setPenWidth(1);

        // Der Eintrag davor, gedaempft
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.535, Graphics.FONT_XTINY,
            EventTypes.label(types[(index - 1 + count) % count]),
            Graphics.TEXT_JUSTIFY_CENTER);

        // Der markierte Eintrag
        var boxY = (h * 0.625).toNumber();
        var boxH = (h * 0.135).toNumber();
        dc.setColor(Graphics.COLOR_DK_BLUE, Graphics.COLOR_DK_BLUE);
        dc.fillRectangle(w * 0.06, boxY, w * 0.88, boxH);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, boxY + (boxH * 0.1).toNumber(), Graphics.FONT_TINY,
            EventTypes.label(types[index]), Graphics.TEXT_JUSTIFY_CENTER);

        // Der Eintrag danach
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.795, Graphics.FONT_XTINY,
            EventTypes.label(types[(index + 1) % count]),
            Graphics.TEXT_JUSTIFY_CENTER);
    }

    // ---------------------------------------------------------------
    // Seite 1: Live-Daten
    // ---------------------------------------------------------------

    private function drawDataPage(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();

        drawStatusRow(dc, w, h);

        // SOG und COG gleich gross nebeneinander: beide sind beim Segeln
        // gleich wichtig, keiner davon ist die Hauptzahl.
        var sogText = Formatter.knots(_model.getSpeedMs());
        var cogText = Formatter.degrees(_model.getCog());
        var bigFont = bigValueFont(dc);
        var valueY = h * 0.19;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.27, valueY, bigFont, sogText, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.73, valueY, bigFont, cogText, Graphics.TEXT_JUSTIFY_CENTER);

        // Beschriftet mit SOG und COG, nicht mit den Einheiten: an Bord
        // sagt einem "kn" nicht, ob es die Fahrt oder der Wind ist.
        //
        // Die Zeile sitzt unter der tatsaechlichen Schrifthoehe statt auf
        // einem festen Anteil der Displayhoehe -- sonst haengt der Abstand
        // davon ab, welche Schrift gerade gewaehlt wurde.
        //
        // Die Schrifthoehe enthaelt Unterlaenge und Zeilenabstand, die bei
        // reinen Ziffern leer bleiben. Deshalb ein Stueck nach oben ziehen:
        // sonst klafft sichtbar Luft zwischen Zahl und Beschriftung.
        var labelY = valueY + dc.getFontHeight(bigFont) - Scale.px(dc, 8);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.27, labelY, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.LabelSog) as String,
            Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(w * 0.73, labelY, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.LabelCog) as String,
            Graphics.TEXT_JUSTIFY_CENTER);

        // Distanz links unter SOG, Wendewinkel rechts unter COG -- jeder
        // Wert steht damit unter der Zahl, zu der er gehoert.
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.30, h * 0.48, Graphics.FONT_TINY,
            Formatter.nauticalMiles(_model.getDistance()) + " nm",
            Graphics.TEXT_JUSTIFY_CENTER);

        drawTackAngle(dc, w * 0.70, h * 0.48);

        drawLegRows(dc, w, h);
        drawBottomRow(dc, w, h);

        // Zuletzt, damit der Balken ueber den Zahlen liegt und nicht
        // unter ihnen.
        if (_model.isPaused()) {
            drawPauseBar(dc, w, bigFont, valueY);
        }
    }

    //! Gelb-Orange des Pausenbalkens.
    //!
    //! Als Zahl statt COLOR_ORANGE (0xFF5500, das ist schon fast rot und
    //! rot heisst in dieser App Backbord oder fallender Druck) und statt
    //! COLOR_YELLOW (0xFFFF00, grell und die Farbe der Hinweise). 0xFFAA00
    //! liegt genau auf der 64-Farben-Palette der fr955: die kennt je Kanal
    //! nur 00, 55, AA und FF, und jeder andere Ton bekommt dort ein
    //! Rastermuster.
    const PAUSE_COLOR = 0xFFAA00;

    //! Luft links und rechts vom Schriftzug, damit er nicht am Balken
    //! klebt. Auf 260 px gemessen, laeuft durch Scale.px.
    //!
    //! Knapp bemessen, und das mit Grund: zwischen den beiden Zahlen sind
    //! auf der fr955 nur 44 Pixel frei. Jedes Pixel Luft geht von der
    //! Schriftgroesse ab -- mit 5 je Seite blieb nur noch der kleinste
    //! Schnitt uebrig.
    const PAUSE_TEXT_PAD = 3;

    //! Der Pausenbalken: ein durchgehender Streifen quer ueber die
    //! Anzeige, der SOG und COG durchstreicht.
    //!
    //! Eine Pause sieht sonst aus wie eine Flaute -- die Zahlen stehen
    //! einfach still. Ein Streifen mitten durch sie hindurch sagt beides
    //! auf einmal: es ist Pause, und diese Werte gelten gerade nicht.
    //!
    //! Er **durchstreicht**, er verdeckt nicht. Der Streifen ist ein
    //! Fuenftel der Ziffernhoehe hoch, von jeder Ziffer bleibt oben und
    //! unten ein lesbares Stueck stehen. Der Schriftzug sitzt in einer
    //! Luecke in der Mitte -- dort, wo zwischen SOG und COG ohnehin
    //! Platz ist.
    private function drawPauseBar(dc as Dc, w as Number,
                                  bigFont as Graphics.FontType,
                                  valueY as Numeric) as Void {
        // Gerechnet mit der Oberlaenge, nicht mit der Schrifthoehe: die
        // Hoehe enthaelt die Unterlaenge, die bei reinen Ziffern leer
        // bleibt. Auf der fr955 sind das 42 gegen 53 Pixel -- mit der
        // Hoehe laege der Streifen unter den Zahlen statt in ihnen.
        //
        // Gemessen wurden Oberlaenge und Unterlaenge je Geraet, der
        // Faktor 0.55 ist gewaehlt: er sitzt knapp unter der Mitte der
        // Oberlaenge, weil deren oberste Pixel Zeilenabstand sind und die
        // Ziffern dort nicht mehr hinaufreichen. Auf der fr955 ergibt das
        // 72 bei einer Grundlinie von 91.
        var ascent = Graphics.getFontAscent(bigFont);
        var mid = (valueY + ascent * 0.55).toNumber();

        // Ein Fuenftel der Oberlaenge: auf der fr955 8 Pixel. Genug, um
        // ein Balken zu sein und kein Haar, und wenig genug, dass von
        // jeder Ziffer oben und unten ein lesbares Stueck stehen bleibt.
        var barHeight = (ascent * 0.20).toNumber();
        var thinnest = Scale.px(dc, 4);
        if (barHeight < thinnest) {
            barHeight = thinnest;
        }

        var top = mid - barHeight / 2;

        dc.setColor(PAUSE_COLOR, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, top, w, barHeight);

        // Der freie Streifen zwischen den beiden Zahlen. Gemessen am
        // breitestmoeglichen Wert und nicht am aktuellen: die Luecke wird
        // mit der Hintergrundfarbe gefuellt und wuerde sonst, sobald die
        // Fahrt zweistellig wird, Ziffern wegradieren. Und sie wackelte
        // im Sekundentakt mit.
        var freeLeft = w * 0.27 + dc.getTextWidthInPixels("88.8", bigFont) / 2;
        var freeRight = w * 0.73 - dc.getTextWidthInPixels("888", bigFont) / 2;
        var free = (freeRight - freeLeft).toNumber();
        if (free <= 0) {
            return;
        }

        var pad = Scale.px(dc, PAUSE_TEXT_PAD);
        var label = WatchUi.loadResource(Rez.Strings.StatusPause) as String;
        var cx = w / 2;

        var font = pauseFont(dc, free - 2 * pad);
        var textWidth;
        if (font != null) {
            textWidth = dc.getTextWidthInPixels(label, font);
        } else {
            textWidth = dc.getTextWidthInPixels(label, Graphics.FONT_XTINY);
        }

        // Die Luecke darf nie breiter werden als der freie Streifen: sie
        // wird mit der Hintergrundfarbe gefuellt, und alles darueber
        // hinaus radierte Ziffern weg, die schon gezeichnet sind. Deshalb
        // ist die Luft um den Schriftzug der Wunsch und diese Klemme die
        // Zusage.
        //
        // Auf den AMOLED-Uhren greift sie: auf der fenix 8 sind 61 Pixel
        // frei, "paused" misst im kleinsten Schnitt 56, mit Luft waeren es
        // 64. Geklemmt auf 61 bleiben noch gut zwei Pixel je Seite.
        var gap = textWidth + 2 * pad;
        if (gap > free) {
            gap = free;
        }

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(cx - gap / 2, top, gap, barHeight);

        // Hellgrau, nicht weiss: der Schriftzug ist die Beschriftung des
        // Balkens, nicht der Alarm. Die Aufmerksamkeit holt der Streifen.
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        var justify = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        if (font != null) {
            dc.drawText(cx, mid, font, label, justify);
        } else {
            dc.drawText(cx, mid, Graphics.FONT_XTINY, label, justify);
        }
    }

    //! Der kursive Schnitt fuer "paused", so gross wie die Luecke
    //! zwischen SOG und COG erlaubt.
    //!
    //! Kursiv gibt es nur als Vektor-Font: die Bitmap-Fonts des Geraets
    //! haben keine schraege Variante. Die Schnitte heissen je Geraet
    //! anders -- auf der fr955 "RobotoCondensedRegularItalic", auf fenix 8
    //! und fr970 "RobotoItalic". `:face` nimmt eine Liste und waehlt den
    //! ersten vorhandenen, damit muss nicht nach Geraet verzweigt werden.
    //!
    //! Anders als bei drawAvgLabel geht hier kein `:font` mit `:scale`:
    //! abgeleitet wird daraus der vorhandene Bitmap-Schnitt, und der ist
    //! gerade.
    //!
    //! Einmal geholt und behalten: die Anzeige zeichnet jede Sekunde neu,
    //! und die Luecke aendert sich nicht.
    private var _pauseFont as Graphics.VectorFont or Null = null;
    private var _pauseFontChecked as Boolean = false;

    private function pauseFont(dc as Dc, maxWidth as Number) as Graphics.VectorFont or Null {
        if (_pauseFontChecked) {
            return _pauseFont;
        }
        _pauseFontChecked = true;

        if (!(Graphics has :getVectorFont)) {
            return null;
        }

        var label = WatchUi.loadResource(Rez.Strings.StatusPause) as String;

        // Absteigend: die erste Groesse, die in die Luecke passt, ist die
        // groesste passende. Die kleinste wird notfalls auch dann genommen,
        // wenn sie zu breit ist -- kursiv und etwas ueber den Balken hinaus
        // ist besser als gar kein Schriftzug.
        //
        // Nur vier Stufen, keine feine Reihe: jeder Durchlauf legt einen
        // Vektor-Font an, und das passiert beim ersten Zeichnen der
        // Pause -- da ist der Watchdog nicht weit.
        //
        // Gemessen fiel die Wahl auf:
        //
        // | Geraet     | frei | erlaubt | Schnitt | "paused" |
        // |------------|------|---------|---------|----------|
        // | fr955      |  44  |    38   |   15 px |    37    |
        // | fenix843mm |  61  |    53   |   20 px |    56    |
        // | fr970      |  66  |    56   |   22 px |    62    |
        //
        // Auf den beiden AMOLED-Uhren passt keine Stufe ins Budget -- die
        // Zahlenschrift waechst dort schneller als das Display und laesst
        // anteilig weniger Luecke. Dann bleibt die kleinste stehen und die
        // Klemme in drawPauseBar faengt den Rest: 56 von 61 bzw. 62 von 66
        // Pixeln, es bleibt also Luft. Eine noch kleinere Stufe waere nicht
        // besser, sondern nur kleiner.
        var sizes = [20, 17, 15, 13] as Array<Number>;

        for (var i = 0; i < sizes.size(); i++) {
            var font = Graphics.getVectorFont({
                :face => ["RobotoItalic", "RobotoCondensedRegularItalic"],
                :size => Scale.px(dc, sizes[i])
            });

            if (font == null) {
                // Kennt das Geraet keinen der Schnitte, hilft auch eine
                // kleinere Groesse nicht.
                return null;
            }

            _pauseFont = font;
            if (dc.getTextWidthInPixels(label, font) <= maxWidth) {
                return font;
            }
        }

        return _pauseFont;
    }

    //! Der Wende- oder Halsenwinkel: um wie viel Grad sich der Kurs
    //! gegenueber dem vorherigen Schlag geaendert hat.
    //!
    //! Verglichen werden die **Durchschnittskurse** beider Schlaege, nicht
    //! der Momentanwert. Der Momentanwert zappelt und waere waehrend des
    //! Manoevers ohnehin falsch.
    //!
    //! Vorzeichen und Farbe sagen die Seite: plus und gruen nach Steuerbord,
    //! minus und rot nach Backbord.
    private function drawTackAngle(dc as Dc, x as Numeric, y as Numeric) as Void {
        // getLegEntry statt getLast: eine Windmeldung dazwischen beendet
        // keinen Schlag und darf den Vergleich nicht kapern.
        var entry = _model.getLogBook().getLegEntry(0);
        if (entry == null) {
            return;
        }

        var previous = LogEntry.cogOf(entry);
        if (previous == null) {
            return;
        }

        // Der aktuelle Kurs, nicht der Schnitt des laufenden Schlags: nach
        // einer Wende soll sofort stehen, wie weit gedreht wurde. Ein
        // Durchschnitt braucht dafuer zu lange, er zieht den alten Kurs
        // noch minutenlang mit.
        var current = _model.getCog();
        if (current == null) {
            return;
        }

        // Kuerzeste Winkeldifferenz, zwischen -180 und +180. Von 350 Grad
        // auf 010 Grad sind es +20 nach Steuerbord und nicht -340.
        var diff = ((current - previous + 540) % 360) - 180;

        var text;
        var color;
        if (diff >= 0) {
            text = "+" + diff.format("%d") + "°";
            color = Graphics.COLOR_GREEN;
        } else {
            text = diff.format("%d") + "°";
            color = Graphics.COLOR_RED;
        }

        // Winkelzeichen und Zahl zusammen um x zentrieren.
        var textWidth = dc.getTextWidthInPixels(text, Graphics.FONT_TINY);
        var symbolWidth = Scale.px(dc, 10);
        var gap = Scale.px(dc, 3);
        var left = x - (symbolWidth + gap + textWidth) / 2;

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        drawAngleSymbol(dc, left, y, symbolWidth,
            dc.getFontHeight(Graphics.FONT_TINY));
        dc.drawText(left + symbolWidth + gap, y, Graphics.FONT_TINY, text,
            Graphics.TEXT_JUSTIFY_LEFT);
    }

    //! Das Winkelzeichen als zwei Striche.
    //!
    //! Gezeichnet statt als Zeichen gesetzt: U+2220 liegt in den
    //! mathematischen Operatoren, und Garmin beschneidet die Gerätefonts
    //! stark. Fehlt das Zeichen, stuende dort ein leeres Kaestchen.
    private function drawAngleSymbol(dc as Dc, x as Numeric, y as Numeric,
                                     width as Numeric, lineHeight as Numeric) as Void {
        // An der Unterkante der Schrift ausrichten, nicht an der Oberkante:
        // so sitzt das Zeichen auf derselben Linie wie die Ziffern.
        var bottom = y + lineHeight * 0.78;
        var top = bottom - width;

        dc.setPenWidth(Scale.px(dc, 2));
        dc.drawLine(x, bottom, x + width, bottom);
        dc.drawLine(x, bottom, x + width, top);
        dc.setPenWidth(1);
    }

    //! Die Schrift der beiden grossen Zahlen. Einmal bestimmt und behalten.
    private var _bigFont as Graphics.FontType or Null = null;

    //! Die groesste Zahlenschrift, in der SOG und COG nebeneinander passen.
    //!
    //! Gemessen wird der **breitestmoegliche** Wert, nicht der gerade
    //! angezeigte. Sonst waehlt die Anzeige fuer "---" eine groessere
    //! Schrift als fuer "010", und mit der Schrift wechselt die Hoehe --
    //! die Beschriftung darunter wurde dadurch je nach Wert ueberdeckt.
    private function bigValueFont(dc as Dc) as Graphics.FontType {
        var cached = _bigFont;
        if (cached != null) {
            return cached;
        }

        var w = dc.getWidth();

        // Jede Zahl bekommt knapp die halbe Breite, dazwischen bleibt Luft.
        var available = w * 0.44;

        // Ziffern sind in Zahlenschriften die breitesten Zeichen, "88.8"
        // und "888" decken damit jeden echten Wert ab.
        var widestSog = "88.8";
        var widestCog = "888";

        // Absteigend nach Groesse: HOT ist groesser als MEDIUM, MEDIUM
        // groesser als MILD. Vorher stand MEDIUM vorn und HOT hinten --
        // damit wurde nie die groesste passende Schrift genommen, und der
        // Rueckfall ging bei Platzmangel sogar nach oben.
        var candidates = [Graphics.FONT_NUMBER_THAI_HOT, Graphics.FONT_NUMBER_HOT,
                          Graphics.FONT_NUMBER_MEDIUM,
                          Graphics.FONT_NUMBER_MILD] as Array<Graphics.FontType>;

        for (var i = 0; i < candidates.size(); i++) {
            var font = candidates[i];
            var widest = dc.getTextWidthInPixels(widestSog, font);
            var cogWidth = dc.getTextWidthInPixels(widestCog, font);
            if (cogWidth > widest) {
                widest = cogWidth;
            }
            if (widest <= available) {
                _bigFont = font;
                return font;
            }
        }

        _bigFont = Graphics.FONT_TINY;
        return Graphics.FONT_TINY;
    }

    //! Zwei Zeilen mit den Durchschnittswerten: oben das laufende Leg,
    //! darunter das davor. Beide zeigen Fahrt, Kurs und Strecke, damit
    //! sich der aktuelle Schlag direkt mit dem vorherigen vergleichen laesst
    //! -- genau das will man nach einer Wende wissen.
    //! Drei Zeilen Durchschnittswerte: der laufende Schlag und die zwei
    //! davor. Damit sieht man nach einer Wende sofort, ob der neue Schlag
    //! besser laeuft als der vorige -- und ob der Schnitt ueber mehrere
    //! Schlaege haelt.
    private function drawLegRows(dc as Dc, w as Number, h as Number) as Void {
        var labelX = w * 0.20;
        var valueX = w * 0.36;
        var rowY = h * 0.60;
        var rowStep = h * 0.072;
        var logBook = _model.getLogBook();

        // "AVG" hochkant links neben allen drei Zeilen. Es gehoert zu
        // allen, deshalb steht es daneben und nicht in einer davon.
        drawAvgLabel(dc, w * 0.155, rowY + rowStep + h * 0.035);

        // Laufender Schlag
        drawLegRow(dc, labelX, valueX, rowY,
            WatchUi.loadResource(Rez.Strings.LabelLeg) as String,
            legText(Formatter.knotsValue(_model.getLegKnots()),
                    Formatter.degrees(_model.getLegCog()),
                    Formatter.nauticalMilesFine(_model.getLegMeters())),
            Graphics.COLOR_LT_GRAY, Graphics.COLOR_WHITE);

        // Die beiden abgeschlossenen Schlaege davor. getLegEntry
        // ueberspringt Wind- und Wettereintraege: die beenden keinen Schlag.
        var labels = [Rez.Strings.LabelPrevLeg1, Rez.Strings.LabelPrevLeg2];

        for (var i = 0; i < 2; i++) {
            var y = rowY + rowStep * (i + 1);
            var entry = logBook.getLegEntry(i);
            var text = "";

            if (entry != null) {
                text = legText(Formatter.knotsValue(LogEntry.knotsOf(entry)),
                               Formatter.degrees(LogEntry.cogOf(entry)),
                               Formatter.nauticalMilesFine(LogEntry.legMetersOf(entry)));
            }

            drawLegRow(dc, labelX, valueX, y,
                WatchUi.loadResource(labels[i]) as String, text,
                Graphics.COLOR_DK_GRAY, Graphics.COLOR_LT_GRAY);
        }
    }

    private function drawLegRow(dc as Dc, labelX as Numeric, valueX as Numeric,
                                y as Numeric, label as String, value as String,
                                labelColor as Number, valueColor as Number) as Void {
        dc.setColor(labelColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(labelX, y, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT);

        if (value.equals("")) {
            return;
        }

        dc.setColor(valueColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(valueX, y, Graphics.FONT_XTINY, value, Graphics.TEXT_JUSTIFY_LEFT);
    }

    //! Gedrehte Schrift braucht einen Vektor-Font. Einmal geholt und
    //! behalten: die Anzeige zeichnet jede Sekunde neu.
    private var _vectorFont as Graphics.VectorFont or Null = null;
    private var _vectorFontChecked as Boolean = false;

    //! "AVG" hochkant links neben den beiden Leg-Zeilen, 90 Grad gegen den
    //! Uhrzeigersinn gedreht.
    //!
    //! Der Vektor-Font wird aus dem vorhandenen Bitmap-Font abgeleitet
    //! (:font statt :face) -- so muss kein Schriftname geraten werden, den
    //! das Geraet vielleicht gar nicht kennt. Liefert das trotzdem nichts,
    //! werden die Buchstaben gestapelt.
    private function drawAvgLabel(dc as Dc, x as Numeric, cy as Numeric) as Void {
        var label = WatchUi.loadResource(Rez.Strings.LabelAvg) as String;
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);

        if (!_vectorFontChecked) {
            _vectorFontChecked = true;
            if (Graphics has :getVectorFont) {
                // :scale gehoert zwingend zu :font. Ohne den Wert liest die
                // Laufzeit dort null und wirft "Expected Float, given null"
                // -- die App stuerzt beim ersten Zeichnen ab.
                _vectorFont = Graphics.getVectorFont({
                    :font => Graphics.FONT_XTINY,
                    :scale => 1.0
                });
            }
        }

        var font = _vectorFont;
        if (font != null) {
            // 90 Grad = gegen den Uhrzeigersinn ab 3 Uhr, die Schrift liest
            // sich damit von unten nach oben.
            dc.drawAngledText(x, cy, font, label, Graphics.TEXT_JUSTIFY_CENTER, 90);
            return;
        }

        var spacing = dc.getFontHeight(Graphics.FONT_XTINY) * 0.68;
        var y = cy - spacing * 1.5;
        for (var i = 0; i < label.length(); i++) {
            dc.drawText(x, y, Graphics.FONT_XTINY,
                label.substring(i, i + 1) as String, Graphics.TEXT_JUSTIFY_CENTER);
            y += spacing;
        }
    }

    //! Unterste Zeile: Luftdruck mit Tendenz links, naechstes
    //! Sonnenereignis rechts. Beides sind Umgebungsangaben und gehoeren
    //! deshalb zusammen -- oben bleibt die Kopfzeile fuer GPS und Uhrzeit.
    private function drawBottomRow(dc as Dc, w as Number, h as Number) as Void {
        // Enger zusammen als die Displaymitte erlauben wuerde: auf dieser
        // Hoehe ist das runde Display nur noch gut 180 px breit, und aussen
        // wurden Druck und Sonnenzeit angeschnitten. Die drei Angaben
        // ruecken deshalb zur Mitte statt sich auf die Breite zu verteilen.
        var y = h * 0.815;
        drawPressure(dc, w * 0.37, y);
        drawMoonPhase(dc, w * 0.55, y + dc.getFontHeight(Graphics.FONT_XTINY) / 2);
        drawSunEvent(dc, w * 0.72, y);
    }

    //! Die aktuelle Mondphase als kleine Scheibe.
    //!
    //! Gezeichnet wird zuerst die dunkle Scheibe, darauf die beleuchtete
    //! Haelfte, darauf eine Ellipse als Lichtgrenze. Deren Breite folgt
    //! dem Kosinus der Phase: bei Neu- und Vollmond deckt sie die Scheibe
    //! ganz ab, bei den Vierteln ist sie null. Damit ergeben sich Sichel
    //! und Dreiviertelmond von selbst, statt acht Faelle einzeln zu malen.
    //!
    //! Ausrichtung fuer die Nordhalbkugel: zunehmend rechts beleuchtet.
    private function drawMoonPhase(dc as Dc, cx as Numeric, cy as Numeric) as Void {
        var phase = _model.getEnvironment().getMoonPhase(Time.now().value());
        var r = Scale.px(dc, 7);

        var lit = Graphics.COLOR_LT_GRAY;
        var dark = Graphics.COLOR_BLACK;

        // Dunkle Scheibe als Grundlage
        dc.setColor(dark, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, r);

        // Beleuchtete Haelfte: zunehmend rechts, abnehmend links
        var waxing = (phase < 0.5);
        var halfX = waxing ? cx : (cx - r);

        dc.setClip(halfX, cy - r, r + 1, 2 * r + 1);
        dc.setColor(lit, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, r);
        dc.clearClip();

        // Lichtgrenze. Positiver Kosinus heisst Richtung Neumond, dann
        // frisst die Ellipse Licht weg; negativer heisst Richtung Vollmond,
        // dann fuegt sie welches hinzu.
        var k = Math.cos(2 * Math.PI * phase);
        var ellipseWidth = (r * (k < 0 ? -k : k)).toNumber();

        if (ellipseWidth > 0) {
            dc.setColor((k > 0) ? dark : lit, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(cx, cy, ellipseWidth, r);
        }

        // Rand zuletzt, damit die Scheibe auch bei Neumond zu sehen ist
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, r);
    }

    //! Eine Leg-Zeile: "6.1kn 125° 1.24nm". Ohne Leerzeichen vor den
    //! Einheiten, sonst wird die Zeile zu breit.
    private function legText(knots as String, cog as String, miles as String) as String {
        return knots + "kn " + cog + "° " + miles + "nm";
    }

    //! Obere Zeile: GPS links, Uhrzeit rechts.
    //!
    //! Der Aufnahmezustand steht bewusst nicht mehr dabei -- dass
    //! aufgezeichnet wird, sieht man daran, dass die Werte laufen. Nur die
    //! Pause wird gemeldet, denn die sieht sonst genauso aus wie eine
    //! Fahrt ohne Wind.
    private function drawStatusRow(dc as Dc, w as Number, h as Number) as Void {
        // Weit genug nach innen und nach unten: auf Hoehe 0.065 ist das
        // runde Display nur noch gut 150 px breit, dort standen GPS und
        // Uhrzeit vorher genau auf der Kante und wurden angeschnitten.
        var y = h * 0.085;

        // Rechts die Uhrzeit, eine Stufe groesser als der Rest der
        // Kopfzeile: sie wird am haeufigsten abgelesen. Etwas weiter nach
        // innen, damit die breitere Schrift nicht an den Rand stoesst.
        var clockY = y - Scale.px(dc, 2);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.68, clockY, Graphics.FONT_TINY, Formatter.clock(),
            Graphics.TEXT_JUSTIFY_CENTER);

        // Links die Laufzeit der Aufzeichnung, unterkantenbuendig zur
        // Uhrzeit. drawText setzt y als Oberkante -- bei zwei verschiedenen
        // Schriftgroessen liegen die Unterkanten sonst auseinander, und die
        // kleinere Zeile schwebt sichtbar zu hoch.
        var timerY = clockY + dc.getFontHeight(Graphics.FONT_TINY)
            - dc.getFontHeight(Graphics.FONT_XTINY);

        dc.drawText(w * 0.30, timerY, Graphics.FONT_XTINY,
            Formatter.duration(_model.getTimerTime()), Graphics.TEXT_JUSTIFY_CENTER);

        // Die Pause meldet nicht die Kopfzeile, sondern der Balken quer
        // durch SOG und COG -- siehe drawPauseBar(). Hier stand sie einmal
        // als kleines "PAUSED" und war im Gegenlicht zu uebersehen.
    }

    //! Naechstes Sonnenereignis: Symbol und Uhrzeit, um cx zentriert.
    private function drawSunEvent(dc as Dc, cx as Numeric, y as Numeric) as Void {
        var env = _model.getEnvironment();
        var moment = env.getSunMoment();
        if (moment == null) {
            return;
        }

        var text = Formatter.timeOfDay(moment.value());
        var textWidth = dc.getTextWidthInPixels(text, Graphics.FONT_XTINY);

        var lead = Scale.px(dc, 4);
        drawSunIcon(dc, cx - textWidth / 2 - lead,
            y + dc.getFontHeight(Graphics.FONT_XTINY) / 2, env.isSunrise());

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + Scale.px(dc, 3), y, Graphics.FONT_XTINY, text,
            Graphics.TEXT_JUSTIFY_CENTER);
    }

    //! Sonne mit Pfeil: nach oben fuer Aufgang, nach unten fuer Untergang.
    //! Der Pfeil sagt die Richtung schneller als zwei verschiedene Symbole,
    //! die man erst auseinanderhalten muss.
    //!
    //! Grau wie die Uhrzeit daneben: die Zeile ist eine Angabe, kein
    //! Alarm. Farbe ist auf diesem Display fuer Zustaende reserviert --
    //! GPS, Kursseite, Drucktendenz.
    private function drawSunIcon(dc as Dc, cx as Numeric, cy as Numeric,
                                 rising as Boolean) as Void {
        var half = Scale.px(dc, 3);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, half);

        var reach = Scale.px(dc, 7);
        var foot = Scale.px(dc, 4);
        var tip = rising ? (cy - reach) : (cy + reach);
        var base = rising ? (cy - foot) : (cy + foot);
        dc.fillPolygon([
            [cx, tip],
            [cx - half, base],
            [cx + half, base]
        ] as Array<[Numeric, Numeric]>);
    }

    //! Luftdruck mit Tendenzpfeil, um cx zentriert. Kein Graf: die Zahl
    //! und die Richtung sagen an Bord alles, was zaehlt.
    private function drawPressure(dc as Dc, cx as Numeric, y as Numeric) as Void {
        var env = _model.getEnvironment();
        var hpa = env.getPressureHpa();
        if (hpa == null) {
            return;
        }

        var text = hpa.format("%.0f") + "hPa";
        var textWidth = dc.getTextWidthInPixels(text, Graphics.FONT_XTINY);

        // Gedaempft wie die aelteren Leg-Zeilen: der Zahlenwert ist
        // Hintergrundwissen, die Tendenz daneben ist die Nachricht.
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        var shift = Scale.px(dc, 5);
        dc.drawText(cx - shift, y, Graphics.FONT_XTINY, text,
            Graphics.TEXT_JUSTIFY_CENTER);

        drawTrendArrow(dc, cx - shift + textWidth / 2 + Scale.px(dc, 7),
            y + dc.getFontHeight(Graphics.FONT_XTINY) / 2, env.getTrend());
    }

    //! Pfeil fuer die Drucktendenz. Fallender Druck ist rot: das ist die
    //! Richtung, die auf Wind hinauslaeuft.
    private function drawTrendArrow(dc as Dc, cx as Numeric, cy as Numeric,
                                    trend as Environment.Trend) as Void {
        if (trend == Environment.TREND_UNKNOWN) {
            return;
        }

        if (trend == Environment.TREND_STEADY) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(cx - Scale.px(dc, 6), cy - Scale.px(dc, 1),
                Scale.px(dc, 12), Scale.px(dc, 3));
            return;
        }

        var rising = (trend == Environment.TREND_RISING);
        dc.setColor(rising ? Graphics.COLOR_GREEN : Graphics.COLOR_RED,
            Graphics.COLOR_TRANSPARENT);

        var reach = Scale.px(dc, 7);
        var foot = Scale.px(dc, 4);
        var half = Scale.px(dc, 5);
        var tip = rising ? (cy - reach) : (cy + reach);
        var base = rising ? (cy + foot) : (cy - foot);
        dc.fillPolygon([
            [cx, tip],
            [cx - half, base],
            [cx + half, base]
        ] as Array<[Numeric, Numeric]>);
    }

    // ---------------------------------------------------------------
    // Seite 2: Protokoll (ab Etappe 2 mit Inhalt)
    // ---------------------------------------------------------------

    private function drawLogPage(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        var logBook = _model.getLogBook();
        var entries = logBook.getEntries();

        // Kopfzeile mit Anzahl, damit man sieht, dass die Liste gekuerzt ist.
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        var title = WatchUi.loadResource(Rez.Strings.LogTitle) as String;
        if (entries.size() > 0) {
            title = title + " (" + entries.size().format("%d") + ")";
        }
        dc.drawText(cx, h * 0.12, Graphics.FONT_XTINY, title, Graphics.TEXT_JUSTIFY_CENTER);

        if (entries.size() == 0) {
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.45, Graphics.FONT_TINY,
                WatchUi.loadResource(Rez.Strings.LogEmpty) as String, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        // Die juengsten Eintraege zuerst: auf See interessiert, was gerade
        // war, nicht was heute Morgen war. Gezeichnet wird mit demselben
        // Modul wie die volle Protokollansicht, damit beide gleich aussehen
        // und Aenderungen nicht an zwei Stellen gepflegt werden muessen.
        //
        // Wie viele Eintraege hineinpassen, steht nicht fest: MOB- und
        // Anker-Eintraege brauchen wegen der Positionszeile eine mehr.
        var y = h * 0.20;
        var limit = h * 0.94;

        // Der Offset kommt vom Model: die Down-Taste blaettert damit durch
        // die Liste, statt immer nur die juengsten Eintraege zu zeigen.
        var first = entries.size() - 1 - _model.getLogScroll();

        for (var i = first; i >= 0; i--) {
            var entry = entries[i];
            var rowHeight = LogRow.height(entry, h);

            // Nur zeichnen, was ganz hineinpasst. Ein halb abgeschnittener
            // Eintrag sieht nach Fehler aus.
            if (y + rowHeight > limit) {
                break;
            }

            LogRow.draw(dc, entry, y, w, h);
            y += rowHeight;
        }
    }

    // ---------------------------------------------------------------
    // Eingeblendete Rueckmeldung
    // ---------------------------------------------------------------

    //! Kurze Meldung wie "Gespeichert" unten ueber der Anzeige.
    //! Grosses Symbol beim Starten und Stoppen. Ein Zeichen ist auch mit
    //! Gischt auf dem Glas und aus dem Augenwinkel noch zu erkennen -- ein
    //! Wort nicht.
    private function drawIcon(dc as Dc) as Boolean {
        var icon = _model.getIcon();
        if (icon == null) {
            return false;
        }

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = (h * 0.52).toNumber();
        var size = (h * 0.20).toNumber();

        if (icon == :play) {
            // Dreieck nach rechts, gruen
            dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([
                [cx - size / 2, cy - size],
                [cx - size / 2, cy + size],
                [cx + size, cy]
            ] as Array<[Numeric, Numeric]>);
        } else {
            // Quadrat, rot
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(cx - size, cy - size, size * 2, size * 2);
        }

        return true;
    }

    //! Oberkante des gelben Hinweises am unteren Rand. Der Meldungskasten
    //! richtet sich daran aus, damit beide als ein Block zusammenstehen.
    private const HINT_TOP = 0.845;

    private function drawMessage(dc as Dc) as Void {
        var text = _model.getMessage();
        if (text == null) {
            return;
        }

        var w = dc.getWidth();
        var h = dc.getHeight();
        var sub = _model.getMessageSub();
        var boxHeight = Scale.px(dc, (sub == null) ? 30 : 50);

        // Unterkante buendig an die Oberkante des gelben Hinweises: die
        // beiden gehoeren zusammen und sollen als ein Block wirken.
        //
        // Gerechnet wird von unten nach oben, weil der Kasten mit zweiter
        // Zeile hoeher ist -- so schliessen beide Faelle buendig an, statt
        // je nach Inhalt eine andere Luecke zu lassen.
        var boxY = (h * HINT_TOP).toNumber() - boxHeight;

        dc.setColor(Graphics.COLOR_DK_BLUE, Graphics.COLOR_DK_BLUE);
        dc.fillRectangle(0, boxY, w, boxHeight);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, boxY + Scale.px(dc, 2), Graphics.FONT_XTINY, text,
            Graphics.TEXT_JUSTIFY_CENTER);

        if (sub != null) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, boxY + Scale.px(dc, 24), Graphics.FONT_XTINY, sub,
                Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    //! Der Hinweis am unteren Rand, solange sich der letzte Wegpunkt noch
    //! bearbeiten laesst: ein gezeichneter Pfeil nach unten und das Wort
    //! "Ereignis". Der Pfeil sagt ohne Worte, welche Taste gemeint ist.
    //!
    //! Der Kasten wird auf die gemessene Textbreite zugeschnitten statt auf
    //! einen festen Wert. Auf dem runden Display ist unten nur ein schmaler
    //! Streifen nutzbar, und eine zu breite Flaeche wuerde an den Seiten
    //! abgeschnitten.
    private function drawQuickEditHint(dc as Dc) as Void {
        if (!_model.isQuickSelectArmed()) {
            return;
        }

        var w = dc.getWidth();
        var h = dc.getHeight();

        var label = WatchUi.loadResource(Rez.Strings.HintQuickEvent) as String;
        var textWidth = dc.getTextWidthInPixels(label, Graphics.FONT_XTINY);

        var arrowWidth = Scale.px(dc, 14);
        var padding = Scale.px(dc, 10);
        var boxW = textWidth + arrowWidth + padding * 3;
        var boxH = (h * 0.105).toNumber();
        var boxX = (w - boxW) / 2;
        var boxY = (h * 0.845).toNumber();

        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(boxX, boxY, boxW, boxH);

        // Pfeil nach unten, als Dreieck gezeichnet. Ein Unicode-Zeichen
        // waere von der Schrift des Geraets abhaengig, ein Dreieck nicht.
        var arrowX = boxX + padding + arrowWidth / 2;
        var arrowY = boxY + boxH / 2;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [arrowX - arrowWidth / 2, arrowY - Scale.px(dc, 5)],
            [arrowX + arrowWidth / 2, arrowY - Scale.px(dc, 5)],
            [arrowX, arrowY + Scale.px(dc, 6)]
        ] as Array<[Numeric, Numeric]>);

        dc.drawText(boxX + padding * 2 + arrowWidth, boxY + Scale.px(dc, 1),
            Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
