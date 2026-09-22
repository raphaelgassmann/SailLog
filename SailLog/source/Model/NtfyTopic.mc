import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;

//! Bestimmt, an welches ntfy.sh-Thema das Protokoll geht.
//!
//! Der Name wird aus der Geraetekennung **abgeleitet**, nicht ausgewuerfelt.
//! Damit hat jede Uhr ihren eigenen, und sie behaelt ihn: auch nach einer
//! Neuinstallation oder geleertem Speicher kommt derselbe Name heraus, das
//! Abonnement auf dem Handy bleibt gueltig.
//!
//! Wer ein eigenes Thema will, traegt es in den App-Einstellungen ein und
//! ueberschreibt damit den abgeleiteten Namen.
module NtfyTopic {

    //! Nur noch Rueckfall: wenn das Geraet keine Kennung herausgibt, wird
    //! einmal gewuerfelt und der Name gespeichert.
    const STORAGE_KEY = "ntfyTopicGenerated";

    const PREFIX = "SailLog";

    //! Laenge des abgeleiteten Teils.
    //!
    //! Ohne Token ist der Themenname das einzige Geheimnis, und das Praefix
    //! ist bekannt -- jemand muesste also nur "SailLog" plus Rest absuchen.
    //! Mit sechs Ziffern waere das eine Million Moeglichkeiten und damit
    //! durchprobierbar. Acht Zeichen aus 36 sind rund 2.8 Billionen, bei
    //! nur zwei Zeichen mehr zum Ablesen.
    const RANDOM_LENGTH = 8;

    const ALPHABET = "abcdefghijklmnopqrstuvwxyz0123456789";

    //! Der Themenname: Einstellung, sonst der aus dem Geraet abgeleitete.
    function get() as String {
        var configured = Application.Properties.getValue("ntfyTopic");
        if (configured instanceof String && (configured as String).length() > 0) {
            return configured as String;
        }

        var id = System.getDeviceSettings().uniqueIdentifier;
        if (id != null) {
            return PREFIX + derive(id as String);
        }

        return fallback();
    }

    //! Die vollstaendige Adresse zum Abonnieren.
    function url() as String {
        return "ntfy.sh/" + get();
    }

    //! Aus der Geraetekennung acht Zeichen ableiten.
    //!
    //! Die Kennung sind 40 Hex-Zeichen. Sie werden reihum auf acht Faecher
    //! verteilt und dort verrechnet, sodass jedes Zeichen der Kennung das
    //! Ergebnis beeinflusst -- nicht nur die ersten acht.
    //!
    //! Bewusst kein Math.rand mit der Kennung als Startwert: dessen
    //! Verfahren ist nirgends zugesichert, ein Firmware-Update koennte die
    //! Folge aendern und damit den Namen. Diese Rechnung bleibt gleich.
    //!
    //! Die Kennung selbst steht nicht im Namen. Ein oeffentlicher Dienst
    //! bekaeme sonst eine dauerhafte Geraetekennung zu sehen.
    function derive(id as String) as String {
        var buckets = new [RANDOM_LENGTH];
        for (var i = 0; i < RANDOM_LENGTH; i++) {
            buckets[i] = 0;
        }

        var chars = id.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var slot = i % RANDOM_LENGTH;
            // Werte bleiben unter 36, die Multiplikation kann also nicht
            // ueberlaufen.
            buckets[slot] = (buckets[slot] * 31 + hexValue(chars[i])) % ALPHABET.length();
        }

        var name = "";
        for (var i = 0; i < RANDOM_LENGTH; i++) {
            var index = buckets[i] as Number;
            name += ALPHABET.substring(index, index + 1) as String;
        }
        return name;
    }

    //! Ein Hex-Zeichen als Zahl. Alles Unerwartete zaehlt als 0 -- die
    //! Kennung ist zwar hexadezimal, aber darauf verlassen muss man sich
    //! nicht.
    function hexValue(c as Char) as Number {
        var code = c.toNumber();

        if (code >= 48 && code <= 57) {   // '0'..'9'
            return code - 48;
        }
        if (code >= 97 && code <= 102) {  // 'a'..'f'
            return code - 87;
        }
        if (code >= 65 && code <= 70) {   // 'A'..'F'
            return code - 55;
        }
        return 0;
    }

    //! Ohne Geraetekennung bleibt nur wuerfeln -- und dann muss der Name
    //! gespeichert werden, sonst waere er bei jedem Aufruf ein anderer.
    function fallback() as String {
        var stored = Application.Storage.getValue(STORAGE_KEY);
        if (stored instanceof String) {
            return stored as String;
        }

        Math.srand(Time.now().value() + System.getTimer());

        var name = PREFIX;
        for (var i = 0; i < RANDOM_LENGTH; i++) {
            var index = Math.rand() % ALPHABET.length();
            name += ALPHABET.substring(index, index + 1) as String;
        }

        Application.Storage.setValue(STORAGE_KEY, name);
        return name;
    }
}
