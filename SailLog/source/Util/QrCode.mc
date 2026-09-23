import Toybox.Lang;

//! Ein fertiger QR-Code: Kantenlaenge in Modulen und die Module selbst.
//!
//! Ein Modul ist ein Kaestchen, nicht ein Pixel -- wie gross es gezeichnet
//! wird, entscheidet die Ansicht.
class QrMatrix {

    private var _size as Number;
    private var _modules as ByteArray;

    function initialize(size as Number, modules as ByteArray) {
        _size = size;
        _modules = modules;
    }

    //! Kantenlaenge in Modulen.
    function getSize() as Number {
        return _size;
    }

    function isDark(x as Number, y as Number) as Boolean {
        return _modules[y * _size + x] == 1;
    }
}

//! Erzeugt QR-Codes auf Geraeten ohne Toybox.ScanCode.
//!
//! Die fr970 bringt das Modul mit (Connect IQ ab 6.0.0), die fr955 mit
//! 5.2.0 nicht. Damit die Adresse auch dort scannbar ist, wird der Code
//! hier selbst gerechnet.
//!
//! Umfang bewusst klein gehalten: **Byte-Modus, Fehlerkorrektur L,
//! Versionen 1 bis 3.** Das reicht fuer 53 Zeichen, die Adresse braucht
//! 31. Die Beschraenkung ist kein Geiz, sondern der Grund, warum der Code
//! ueberschaubar bleibt: bis Version 5 besteht der Datenteil bei Stufe L
//! aus **einem einzigen Block**. Ab Version 6 werden es mehrere, die
//! ineinander verschraenkt werden muessen -- und ab Version 7 kommt noch
//! ein eigenes Versionsfeld dazu. Beides faellt hier weg.
//!
//! Stufe L vertraegt 7 % Stoerung. Auf einem sauberen Display ist das
//! reichlich, und die niedrige Stufe haelt den Code klein: dieselbe
//! Adresse braucht bei L Version 2 mit 25x25 Modulen, bei M schon
//! Version 3 mit 29x29. Weniger Module heisst groessere Kaestchen auf
//! einem 260 Pixel breiten Display, und das entscheidet darueber, ob eine
//! Handykamera den Code noch liest.
module Qr {

    //! Hoechste verwendete Version -- eine Grenze der Rechenzeit, nicht
    //! des Verfahrens.
    //!
    //! Auf der fr955 gemessen, vollstaendiger Durchlauf je Version:
    //! V1 (21x21) 19 ms, V2 (25x25) 29 ms, V3 (29x29) 48 ms. **V4 (33x33)
    //! bricht mit dem Watchdog ab** -- der Aufwand waechst mit dem
    //! Quadrat der Kantenlaenge, und bei rund 50 ms ist Schluss.
    //!
    //! V3 fasst 53 Zeichen; die Adresse mit dem abgeleiteten Namen
    //! braucht 31 und landet bei V2. Nur ein eigener Themenname von mehr
    //! als 37 Zeichen kaeme darueber hinaus -- dann liefert encode() Null
    //! und die Ansicht zeigt die Adresse als Text. Lieber kein Code als
    //! ein Absturz.
    const MAX_VERSION = 3;

    //! Datencodewoerter je Version 1..4 bei Fehlerkorrektur L.
    //! Der vierte Wert steht der Vollstaendigkeit halber da; MAX_VERSION
    //! laesst ihn nicht zu.
    const DATA_CODEWORDS = [19, 34, 55, 80];

    //! Fehlerkorrekturcodewoerter je Version 1..4 bei Fehlerkorrektur L.
    const ECC_CODEWORDS = [7, 10, 15, 20];

    //! Die verwendete Maske -- fest, nicht gesucht.
    //!
    //! Die Norm sieht vor, alle acht Masken zu bewerten und die beste zu
    //! nehmen. Das ist hier **nicht** moeglich: auf der fr955 gemessen
    //! kostet eine einzige Bewertung rund 26 ms (Maske anwenden 7,
    //! Regel 1 elf, Regel 2 vier, Regel 4 vier), acht davon ueber 200 ms.
    //! Der Watchdog der Uhr bricht bei etwa 50 ms durchgehender Rechnung
    //! ab und laesst die App abstuerzen -- genau das ist beim ersten
    //! Versuch passiert. Mit fester Maske bleibt der ganze Code bei rund
    //! 27 ms.
    //!
    //! Das ist kein Verstoss: welche Maske verwendet wurde, steht in der
    //! Formatinformation im Code selbst, und jeder Scanner rechnet sie
    //! wieder heraus. Die Bewertung dient allein dazu, unguenstige Muster
    //! zu vermeiden.
    //!
    //! Maske 0 ist (x + y) gerade, also ein Schachbrett. Sie verteilt am
    //! gleichmaessigsten und erzeugt deshalb am ehesten keine grossen
    //! einfarbigen Flaechen -- das Muster, das Scanner am meisten stoert.
    //! Fuer die tatsaechliche Adresse nachgemessen: Bewertung 485, ein
    //! unauffaelliger Wert fuer 25x25 Module.
    const MASK = 0;

    //! Ein mit Nullen gefuelltes Zahlenfeld.
    //!
    //! "new [n]" allein ergibt ein Feld aus lauter Null, und der
    //! Typpruefer nimmt das nicht als Array<Number> an. Ausserdem
    //! rechnet der ganze Code hier darauf, dass nicht beschriebene
    //! Stellen null sind.
    function zeros(count as Number) as Array<Number> {
        var result = new [count];
        for (var i = 0; i < count; i++) {
            result[i] = 0;
        }
        return result as Array<Number>;
    }

    // ---------------------------------------------------------------
    // Einstieg
    // ---------------------------------------------------------------

    //! Den Text als QR-Code. Null, wenn er nicht hineinpasst.
    function encode(text as String) as QrMatrix or Null {
        var bytes = toBytes(text);
        if (bytes == null) {
            return null;
        }

        var version = chooseVersion((bytes as Array<Number>).size());
        if (version == 0) {
            return null;
        }

        var dataCount = DATA_CODEWORDS[version - 1] as Number;
        var eccCount = ECC_CODEWORDS[version - 1] as Number;

        // Nutzdaten und Fehlerkorrektur hintereinander -- bei einem
        // einzigen Block ist das die ganze Reihenfolge.
        var exp = zeros(512);
        var log = zeros(256);
        buildTables(exp, log);

        var codewords = buildCodewords(bytes as Array<Number>, dataCount);
        var ecc = remainder(codewords, generatorPoly(eccCount, exp, log), exp, log);

        var all = zeros(dataCount + eccCount);
        for (var i = 0; i < dataCount; i++) {
            all[i] = codewords[i];
        }
        for (var i = 0; i < eccCount; i++) {
            all[dataCount + i] = ecc[i];
        }

        var size = version * 4 + 17;
        var modules = new [size * size]b;
        var isFn = new [size * size]b;

        drawFunctionPatterns(modules, isFn, size, version);

        // Die Formatinformation **vor** den Daten. Sie belegt 31 Module
        // rund um die Suchmuster, und erst dieser Aufruf markiert sie als
        // Funktionsmodule. Stuende er spaeter, wuerde drawCodewords sie
        // fuer freie Datenplaetze halten -- der ganze Datenstrom sitzt
        // dann um 31 Stellen verschoben, und der Code ist unlesbar,
        // obwohl Suchmuster, Taktmuster und Formatbits stimmen.
        drawFormat(modules, isFn, size, MASK);
        drawCodewords(modules, isFn, size, all);

        // Maskiert werden nur Datenmodule. Die Formatinformation traegt
        // ihre eigene Verwuerfelung schon in sich.
        applyMask(modules, isFn, size, MASK);

        return new QrMatrix(size, modules);
    }

    //! Der Text als Bytes, oder Null bei allem jenseits von ASCII.
    //!
    //! Bewusst nicht toUtf8Array(): die Adresse besteht aus Schema, Host
    //! und Themennamen, und ntfy laesst dort nur Buchstaben, Ziffern,
    //! Strich und Unterstrich zu. Steht dort doch etwas anderes, ist die
    //! Textanzeige das ehrlichere Ergebnis als ein Code, der es falsch
    //! kodiert.
    function toBytes(text as String) as Array<Number> or Null {
        var chars = text.toCharArray();
        var bytes = zeros(chars.size());

        for (var i = 0; i < chars.size(); i++) {
            var code = chars[i].toNumber();
            if (code < 0 || code > 127) {
                return null;
            }
            bytes[i] = code;
        }

        return bytes;
    }

    //! Die kleinste Version, in die der Text passt. 0 = passt nirgends.
    function chooseVersion(byteCount as Number) as Number {
        // 4 Bit Moduskennung, 8 Bit Laengenangabe, dann die Daten. Die
        // Laengenangabe ist bis Version 9 acht Bit breit.
        var needed = 4 + 8 + byteCount * 8;

        for (var v = 1; v <= MAX_VERSION; v++) {
            if (needed <= (DATA_CODEWORDS[v - 1] as Number) * 8) {
                return v;
            }
        }

        return 0;
    }

    // ---------------------------------------------------------------
    // Daten
    // ---------------------------------------------------------------

    //! Die Nutzdaten als Codewoerter, aufgefuellt bis zur Kapazitaet.
    function buildCodewords(bytes as Array<Number>, dataCount as Number) as Array<Number> {
        var result = zeros(dataCount);

        var at = 0;
        at = writeBits(result, at, 4, 4);                 // Byte-Modus = 0100
        at = writeBits(result, at, bytes.size(), 8);
        for (var i = 0; i < bytes.size(); i++) {
            at = writeBits(result, at, bytes[i], 8);
        }

        // Abschlusszeichen: bis zu vier Nullbits, weniger wenn die
        // Kapazitaet vorher endet.
        var capacity = dataCount * 8;
        var terminator = capacity - at;
        if (terminator > 4) {
            terminator = 4;
        }
        at += terminator;

        // Auf volle Bytes aufrunden. Die Nullen stehen schon da.
        if (at % 8 != 0) {
            at += 8 - (at % 8);
        }

        // Der Rest wird mit zwei festgelegten Bytes im Wechsel gefuellt.
        // Sie stehen so in der Norm, damit der Fuellbereich kein
        // gleichfoermiges Muster ergibt.
        var pad = 0xEC;
        while (at < capacity) {
            at = writeBits(result, at, pad, 8);
            pad = (pad == 0xEC) ? 0x11 : 0xEC;
        }

        return result;
    }

    //! count Bits aus value ab Bitposition offset ablegen, hoechstes Bit
    //! zuerst. Liefert die neue Position.
    function writeBits(target as Array<Number>, offset as Number,
                       value as Number, count as Number) as Number {
        for (var i = count - 1; i >= 0; i--) {
            if (((value >> i) & 1) == 1) {
                var index = offset / 8;
                target[index] = target[index] | (0x80 >> (offset % 8));
            }
            offset++;
        }
        return offset;
    }

    // ---------------------------------------------------------------
    // Fehlerkorrektur (Reed-Solomon ueber GF(256))
    // ---------------------------------------------------------------

    //! Potenz- und Logarithmentabelle des Galoisfelds GF(256).
    //!
    //! In diesem Feld ist Multiplizieren teuer, Addieren dagegen ein
    //! blosses XOR. Ueber die Tabellen wird aus der Multiplikation eine
    //! Addition von Logarithmen. Die Potenztabelle ist doppelt so lang wie
    //! noetig, damit die Summe zweier Logarithmen nie umgerechnet werden
    //! muss.
    function buildTables(exp as Array<Number>, log as Array<Number>) as Void {
        var x = 1;
        for (var i = 0; i < 255; i++) {
            exp[i] = x;
            log[x] = i;

            // Verdoppeln, und beim Ueberlauf mit dem erzeugenden Polynom
            // 0x11D zurueckfalten.
            x = x << 1;
            if (x >= 256) {
                x = x ^ 0x11D;
            }
        }
        for (var i = 255; i < 512; i++) {
            exp[i] = exp[i - 255];
        }

        // Wird nie gelesen: mul() faengt die Null vorher ab. Steht hier,
        // damit die Tabelle keine Luecke hat.
        log[0] = 0;
    }

    function mul(a as Number, b as Number,
                 exp as Array<Number>, log as Array<Number>) as Number {
        if (a == 0 || b == 0) {
            return 0;
        }
        return exp[(log[a] as Number) + (log[b] as Number)] as Number;
    }

    //! Das erzeugende Polynom fuer degree Fehlerkorrekturbytes: das
    //! Produkt aus (x - a^0) bis (x - a^(degree-1)).
    function generatorPoly(degree as Number,
                           exp as Array<Number>, log as Array<Number>) as Array<Number> {
        var result = zeros(degree);
        result[degree - 1] = 1;

        var root = 1;
        for (var i = 0; i < degree; i++) {
            for (var j = 0; j < degree; j++) {
                result[j] = mul(result[j], root, exp, log);
                if (j + 1 < degree) {
                    result[j] = result[j] ^ result[j + 1];
                }
            }
            root = mul(root, 2, exp, log);
        }

        return result;
    }

    //! Der Rest der Polynomdivision -- das sind die Fehlerkorrekturbytes.
    function remainder(data as Array<Number>, divisor as Array<Number>,
                       exp as Array<Number>, log as Array<Number>) as Array<Number> {
        var degree = divisor.size();
        var result = zeros(degree);

        for (var i = 0; i < data.size(); i++) {
            var factor = data[i] ^ result[0];

            for (var j = 0; j < degree - 1; j++) {
                result[j] = result[j + 1];
            }
            result[degree - 1] = 0;

            for (var j = 0; j < degree; j++) {
                result[j] = result[j] ^ mul(divisor[j], factor, exp, log);
            }
        }

        return result;
    }

    // ---------------------------------------------------------------
    // Feste Muster
    // ---------------------------------------------------------------

    //! Ein Modul setzen und als Funktionsmodul merken.
    //!
    //! Funktionsmodule tragen keine Daten und werden nicht maskiert --
    //! ohne diese Unterscheidung waeren die Suchmuster hinterher zerstoert.
    function setFunction(modules as ByteArray, isFn as ByteArray, size as Number,
                         x as Number, y as Number, dark as Boolean) as Void {
        modules[y * size + x] = dark ? 1 : 0;
        isFn[y * size + x] = 1;
    }

    function drawFunctionPatterns(modules as ByteArray, isFn as ByteArray,
                                  size as Number, version as Number) as Void {
        // Taktmuster: eine durchgehend abwechselnde Zeile und Spalte, an
        // der sich der Scanner ausrichtet. Zuerst ueber die volle Laenge,
        // die Suchmuster ueberschreiben die Enden gleich wieder.
        for (var i = 0; i < size; i++) {
            setFunction(modules, isFn, size, 6, i, i % 2 == 0);
            setFunction(modules, isFn, size, i, 6, i % 2 == 0);
        }

        // Suchmuster in drei Ecken -- an ihnen erkennt der Scanner Lage
        // und Drehung. Die vierte Ecke bleibt frei, sonst waere die
        // Drehung nicht mehr eindeutig.
        drawFinder(modules, isFn, size, 3, 3);
        drawFinder(modules, isFn, size, size - 4, 3);
        drawFinder(modules, isFn, size, 3, size - 4);

        // Ausrichtungsmuster gegen Verzerrung. Ab Version 2 gibt es genau
        // eines, unten rechts; Version 1 hat keines.
        if (version >= 2) {
            drawAlignment(modules, isFn, size, size - 7, size - 7);
        }
    }

    //! Suchmuster samt Trennstreifen, um (cx, cy) als Mittelpunkt.
    //!
    //! Gezeichnet wird ueber den Abstand zum Mittelpunkt: der Ring im
    //! Abstand 2 ist hell, der Rand im Abstand 4 ebenfalls -- das ist
    //! genau der Trennstreifen. Ausserhalb des Codes wird verworfen.
    function drawFinder(modules as ByteArray, isFn as ByteArray, size as Number,
                        cx as Number, cy as Number) as Void {
        for (var dy = -4; dy <= 4; dy++) {
            for (var dx = -4; dx <= 4; dx++) {
                var x = cx + dx;
                var y = cy + dy;
                if (x >= 0 && x < size && y >= 0 && y < size) {
                    var dist = ring(dx, dy);
                    setFunction(modules, isFn, size, x, y, dist != 2 && dist != 4);
                }
            }
        }
    }

    //! Ausrichtungsmuster: 5x5, nur der Ring im Abstand 1 ist hell.
    function drawAlignment(modules as ByteArray, isFn as ByteArray, size as Number,
                           cx as Number, cy as Number) as Void {
        for (var dy = -2; dy <= 2; dy++) {
            for (var dx = -2; dx <= 2; dx++) {
                setFunction(modules, isFn, size, cx + dx, cy + dy, ring(dx, dy) != 1);
            }
        }
    }

    //! Der Abstand zum Mittelpunkt als Quadratring -- der groessere der
    //! beiden Betraege. Damit werden die Muster zu ineinanderliegenden
    //! Quadraten statt zu Kreisen.
    function ring(dx as Number, dy as Number) as Number {
        var ax = (dx < 0) ? -dx : dx;
        var ay = (dy < 0) ? -dy : dy;
        return (ax > ay) ? ax : ay;
    }

    //! Die 15 Bit Formatinformation, zweimal im Code abgelegt.
    //!
    //! Zweimal, weil ohne sie nichts zu lesen ist: sie sagt, welche
    //! Fehlerkorrektur und welche Maske verwendet wurden. Geht eine Ecke
    //! verloren, muss die andere Kopie noch dastehen.
    function drawFormat(modules as ByteArray, isFn as ByteArray,
                        size as Number, mask as Number) as Void {
        var bits = formatBits(mask);

        // Erste Kopie, um das Suchmuster oben links herum.
        for (var i = 0; i <= 5; i++) {
            setFunction(modules, isFn, size, 8, i, bitAt(bits, i));
        }
        setFunction(modules, isFn, size, 8, 7, bitAt(bits, 6));
        setFunction(modules, isFn, size, 8, 8, bitAt(bits, 7));
        setFunction(modules, isFn, size, 7, 8, bitAt(bits, 8));
        for (var i = 9; i < 15; i++) {
            setFunction(modules, isFn, size, 14 - i, 8, bitAt(bits, i));
        }

        // Zweite Kopie, aufgeteilt auf die beiden anderen Suchmuster.
        for (var i = 0; i < 8; i++) {
            setFunction(modules, isFn, size, size - 1 - i, 8, bitAt(bits, i));
        }
        for (var i = 8; i < 15; i++) {
            setFunction(modules, isFn, size, 8, size - 15 + i, bitAt(bits, i));
        }

        // Das eine Modul, das in jedem QR-Code dunkel ist.
        setFunction(modules, isFn, size, 8, size - 8, true);
    }

    //! Fehlerkorrekturstufe und Maske als 15 Bit mit eigener Sicherung.
    //!
    //! Fuenf Bit Nutzinhalt (Stufe L = 01, dann die Maskennummer), dazu
    //! zehn Bit BCH-Sicherung, am Ende mit einem festen Muster verodert.
    //! Das Muster verhindert, dass bei Maske 0 und Stufe M ein Feld aus
    //! lauter Nullen entstuende.
    function formatBits(mask as Number) as Number {
        var data = (1 << 3) | mask;

        var rem = data;
        for (var i = 0; i < 10; i++) {
            rem = (rem << 1) ^ (((rem >> 9) & 1) * 0x537);
        }

        return ((data << 10) | rem) ^ 0x5412;
    }

    function bitAt(value as Number, index as Number) as Boolean {
        return ((value >> index) & 1) == 1;
    }

    // ---------------------------------------------------------------
    // Daten einzeichnen
    // ---------------------------------------------------------------

    //! Die Codewoerter im Zickzack einzeichnen.
    //!
    //! Gelesen wird in zwei Spalten breiten Bahnen von rechts unten nach
    //! links, abwechselnd aufwaerts und abwaerts. Spalte 6 ist das
    //! senkrechte Taktmuster und wird uebersprungen -- ohne diesen Sprung
    //! saesse ab dort alles um eine Spalte daneben.
    function drawCodewords(modules as ByteArray, isFn as ByteArray,
                           size as Number, data as Array<Number>) as Void {
        var i = 0;
        var total = data.size() * 8;

        for (var right = size - 1; right >= 1; right -= 2) {
            if (right == 6) {
                right = 5;
            }

            for (var vert = 0; vert < size; vert++) {
                for (var j = 0; j < 2; j++) {
                    var x = right - j;
                    var upward = ((right + 1) & 2) == 0;
                    var y = upward ? (size - 1 - vert) : vert;

                    if (isFn[y * size + x] == 0 && i < total) {
                        modules[y * size + x] = (data[i / 8] >> (7 - (i % 8))) & 1;
                        i++;
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------
    // Maskierung
    // ---------------------------------------------------------------

    //! Maske auf alle Datenmodule anwenden. Nochmaliges Anwenden hebt sie
    //! wieder auf.
    function applyMask(modules as ByteArray, isFn as ByteArray,
                       size as Number, mask as Number) as Void {
        for (var y = 0; y < size; y++) {
            for (var x = 0; x < size; x++) {
                var index = y * size + x;
                if (isFn[index] == 0 && maskCondition(mask, x, y)) {
                    modules[index] = modules[index] ^ 1;
                }
            }
        }
    }

    //! Die acht Maskenmuster der Norm.
    function maskCondition(mask as Number, x as Number, y as Number) as Boolean {
        if (mask == 0) { return (x + y) % 2 == 0; }
        if (mask == 1) { return y % 2 == 0; }
        if (mask == 2) { return x % 3 == 0; }
        if (mask == 3) { return (x + y) % 3 == 0; }
        if (mask == 4) { return (y / 2 + x / 3) % 2 == 0; }
        if (mask == 5) { return (x * y) % 2 + (x * y) % 3 == 0; }
        if (mask == 6) { return ((x * y) % 2 + (x * y) % 3) % 2 == 0; }
        return ((x + y) % 2 + (x * y) % 3) % 2 == 0;
    }
}
