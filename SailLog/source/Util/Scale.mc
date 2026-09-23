import Toybox.Graphics;
import Toybox.Math;
import Toybox.Lang;

//! Rechnet feste Pixelmasse auf die Displaygroesse um.
//!
//! Die Anzeige ist auf der Forerunner 955 entworfen, 260 Pixel hoch. Alle
//! Positionen stehen als Anteil der Displayhoehe und skalieren dadurch von
//! selbst -- Strichstaerken, Symbolgroessen und kleine Abstaende gingen
//! aber als feste Zahlen in den Code. Auf der Forerunner 970 mit 454 Pixeln
//! waeren die zu duenn und zu klein.
//!
//! Mit px() bleiben die Zahlen im Quelltext lesbar: dort steht weiterhin,
//! wie es auf 260 Pixeln aussieht, und das Geraet bekommt den passenden
//! Wert.
module Scale {

    //! Displayhoehe, fuer die die Anzeige entworfen wurde.
    const REFERENCE_HEIGHT = 260.0;

    //! Ein auf 260 Pixel entworfenes Mass auf dieses Geraet umrechnen.
    //!
    //! Nie kleiner als 1: eine Linie mit Staerke 0 waere unsichtbar, und
    //! bei kleineren Displays als der Referenz wuerde genau das passieren.
    function px(dc as Dc, value as Numeric) as Number {
        var scaled = (value * dc.getHeight() / REFERENCE_HEIGHT).toNumber();
        return (scaled < 1) ? 1 : scaled;
    }

    //! Wie breit das runde Display auf der Hoehe y noch ist.
    //!
    //! Fuer eine Textzeile zaehlt ihre **Unterkante**: dort ist sie am
    //! weitesten von der Mitte entfernt und das Display am schmalsten.
    //!
    //! Eine feste Prozentzahl der Breite taugt dafuer nicht. Auf der fr955
    //! sind auf halber Hoehe 260 Pixel Platz, 20 Pixel ueber dem unteren
    //! Rand nur noch 84 -- wer mit einem festen Anteil rechnet, liegt dort
    //! um mehr als das Doppelte daneben und schneidet Text ab.
    function chordWidth(dc as Dc, y as Number) as Number {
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
}
