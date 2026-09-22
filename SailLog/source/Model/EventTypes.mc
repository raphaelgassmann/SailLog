import Toybox.Lang;
import Toybox.WatchUi;

//! Die Typen, die im Protokoll vorkommen koennen.
//!
//! Die Zahlenwerte landen unveraendert im gespeicherten Protokoll und ab
//! Etappe 4 auch als Event-Code in der FIT-Datei. Sie duerfen deshalb
//! nachtraeglich nicht mehr geaendert werden, sonst lassen sich alte
//! Aufzeichnungen falsch lesen. Neue Typen kommen hinten dazu.
module EventTypes {

    const WAYPOINT = 0;      // per Lap-Taste gesetzter Wegpunkt
    const MOB = 1;           // Mann ueber Bord
    const TACK = 2;          // Wende
    const GYBE = 3;          // Halse
    const SAIL_UP = 4;       // Segel setzen
    const SAIL_DOWN = 5;     // Segel bergen
    const REEF_IN = 6;       // Reffen
    const REEF_OUT = 7;      // Ausreffen
    const ENGINE_ON = 8;     // Motor an
    const ENGINE_OFF = 9;    // Motor aus
    const ANCHOR_DOWN = 10;  // Anker ab
    const ANCHOR_UP = 11;    // Anker auf
    const NOTE = 12;         // Notiz / Sonstiges
    const WIND = 13;         // Beobachtung: Windrichtung und -staerke
    const WEATHER = 14;      // Beobachtung: Wetterlage

    // Wetterlagen. Die Zahlen landen im Protokoll und duerfen sich
    // nachtraeglich nicht mehr aendern.
    const WX_CLEAR = 1;
    const WX_PARTLY = 2;
    const WX_OVERCAST = 3;
    const WX_RAIN = 4;
    const WX_FOG = 5;
    const WX_THUNDER = 6;

    //! Beobachtungen halten den Zustand fest, sie markieren keinen Punkt
    //! der Fahrt. Sie erzeugen deshalb keinen Lap, keine Wegpunktnummer,
    //! und sie beenden den laufenden Schlag nicht -- ein Blick aufs
    //! Barometer aendert den Kurs ja nicht.
    function isObservation(type as Number) as Boolean {
        return type == WIND || type == WEATHER;
    }

    //! Die waehlbaren Wetterlagen in Menuereihenfolge.
    function weatherList() as Array<Number> {
        return [WX_CLEAR, WX_PARTLY, WX_OVERCAST, WX_RAIN, WX_FOG, WX_THUNDER]
            as Array<Number>;
    }

    //! Name einer Wetterlage.
    function weatherLabel(code as Number) as String {
        var resource;
        switch (code) {
            case WX_CLEAR:    resource = Rez.Strings.WxClear; break;
            case WX_PARTLY:   resource = Rez.Strings.WxPartly; break;
            case WX_OVERCAST: resource = Rez.Strings.WxOvercast; break;
            case WX_RAIN:     resource = Rez.Strings.WxRain; break;
            case WX_FOG:      resource = Rez.Strings.WxFog; break;
            case WX_THUNDER:  resource = Rez.Strings.WxThunder; break;
            default:          resource = Rez.Strings.WxClear; break;
        }
        return WatchUi.loadResource(resource) as String;
    }

    //! Die Schnellauswahl, die nach einem Lap-Druck erscheint.
    //!
    //! Nach Haeufigkeit sortiert, damit die ueblichen Manoever nach ein bis
    //! zwei Down-Druecken erreicht sind. "Mann ueber Bord" fehlt hier
    //! bewusst: ein versehentlicher Down-Druck soll keinen MOB ausloesen.
    //! Der steht im vollen Ereignismenue ganz oben.
    function quickList() as Array<Number> {
        return [TACK, GYBE, REEF_IN, REEF_OUT, SAIL_UP, SAIL_DOWN,
                ENGINE_ON, ENGINE_OFF, ANCHOR_DOWN, ANCHOR_UP, NOTE] as Array<Number>;
    }

    //! Das vollstaendige Ereignismenue, erreichbar mit der Start-Taste
    //! waehrend der Aufzeichnung. MOB steht oben, damit er im Notfall
    //! ohne Blaettern erreichbar ist.
    function fullList() as Array<Number> {
        return [MOB, TACK, GYBE, REEF_IN, REEF_OUT, SAIL_UP, SAIL_DOWN,
                ENGINE_ON, ENGINE_OFF, ANCHOR_DOWN, ANCHOR_UP, NOTE] as Array<Number>;
    }

    //! true, wenn bei diesem Typ die Position das Wesentliche ist und
    //! deshalb gross angezeigt gehoert -- mit Peilung und Entfernung zurueck.
    //!
    //! Gespeichert wird die Position bei **jedem** Eintrag; hier geht es
    //! nur darum, wann sie von sich aus in den Vordergrund tritt.
    function needsPositionView(type as Number) as Boolean {
        return type == MOB || type == ANCHOR_DOWN;
    }

    //! Ausgeschriebener Name fuer die Anzeige, z.B. "Wende".
    function label(type as Number) as String {
        var resource;
        switch (type) {
            case WAYPOINT:    resource = Rez.Strings.EvtWaypoint; break;
            case MOB:         resource = Rez.Strings.EvtMob; break;
            case TACK:        resource = Rez.Strings.EvtTack; break;
            case GYBE:        resource = Rez.Strings.EvtGybe; break;
            case SAIL_UP:     resource = Rez.Strings.EvtSailUp; break;
            case SAIL_DOWN:   resource = Rez.Strings.EvtSailDown; break;
            case REEF_IN:     resource = Rez.Strings.EvtReefIn; break;
            case REEF_OUT:    resource = Rez.Strings.EvtReefOut; break;
            case ENGINE_ON:   resource = Rez.Strings.EvtEngineOn; break;
            case ENGINE_OFF:  resource = Rez.Strings.EvtEngineOff; break;
            case ANCHOR_DOWN: resource = Rez.Strings.EvtAnchorDown; break;
            case ANCHOR_UP:   resource = Rez.Strings.EvtAnchorUp; break;
            case NOTE:        resource = Rez.Strings.EvtNote; break;
            case WIND:        resource = Rez.Strings.EvtWind; break;
            case WEATHER:     resource = Rez.Strings.EvtWeather; break;
            default:          resource = Rez.Strings.EvtNote; break;
        }
        return WatchUi.loadResource(resource) as String;
    }

    //! Zweibuchstabiges Kuerzel fuer die kompakte Zusammenfassung, die ab
    //! Etappe 4 als Session-Feld in die FIT-Datei geschrieben wird. Dort
    //! zaehlt jedes Byte, deshalb bewusst kurz und ohne Resource.
    function shortLabel(type as Number) as String {
        switch (type) {
            case WAYPOINT:    return "WP";
            case MOB:         return "!!";
            case TACK:        return "WE";
            case GYBE:        return "HA";
            case SAIL_UP:     return "S+";
            case SAIL_DOWN:   return "S-";
            case REEF_IN:     return "R+";
            case REEF_OUT:    return "R-";
            case ENGINE_ON:   return "M+";
            case ENGINE_OFF:  return "M-";
            case ANCHOR_DOWN: return "A-";
            case ANCHOR_UP:   return "A+";
            case NOTE:        return "NO";
            case WIND:        return "WD";
            case WEATHER:     return "WX";
            default:          return "??";
        }
    }
}
