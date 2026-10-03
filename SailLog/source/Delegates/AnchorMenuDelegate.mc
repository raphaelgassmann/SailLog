import Toybox.Lang;
import Toybox.WatchUi;

//! Das Menue zur laufenden Ankerwache.
//!
//! Erreichbar mit der Start-Taste auf der Ankerseite -- also genau dort,
//! wo man steht, wenn der Alarm losgeht. Es enthaelt nur, was man in dem
//! Moment braucht: Ruhe geben, den Kreis weiter machen, oder den Anker
//! aufnehmen.
function buildAnchorMenu(model as SailLogModel) as WatchUi.Menu2 {
    var menu = new WatchUi.Menu2({
        :title => WatchUi.loadResource(Rez.Strings.MenuAnchorTitle) as String
    });

    var watch = model.getAnchorWatch();

    // Ohne laufende Wache gibt es genau eine sinnvolle Handlung: sie
    // starten. Das geschieht bewusst erst auf diesen Klick hin und nicht
    // schon beim Protokollieren von "Anchor down" -- man ankert nicht
    // jedes Mal fuer die Nacht.
    if (!watch.isActive()) {
        // Der Untertitel nennt die Nebenwirkung, damit sie niemanden
        // ueberrascht -- und nur dann, wenn ueberhaupt aufgezeichnet wird.
        var sub = model.isRecording()
            ? WatchUi.loadResource(Rez.Strings.MenuAnchorStartSub) as String
            : null;

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuAnchorStart) as String,
            sub, :start, null));

        // Derselbe Start, aber mit abgeschlossener Aufzeichnung. Wer am
        // Abend ankommt und den Toern gefahren hat, will die Aktivitaet in
        // Garmin Connect haben und nicht ueber Nacht offen stehen lassen
        // -- eine pausierte Session laeuft Gefahr, mit leerem Akku ganz
        // verloren zu gehen.
        //
        // Die Wache braucht die Aufzeichnung nicht: sie laeuft danach
        // unabhaengig weiter. Gleiche Beschriftung, der Unterschied steht
        // in der zweiten Zeile -- genau dort liegt er auch.
        if (!model.isIdle()) {
            menu.addItem(new WatchUi.MenuItem(
                WatchUi.loadResource(Rez.Strings.MenuAnchorStart) as String,
                WatchUi.loadResource(Rez.Strings.MenuAnchorStartSaveSub) as String,
                :startSave, null));
        }

        return menu;
    }

    // Quittieren steht oben und nur dann, wenn wirklich Alarm ist.
    if (watch.isOutside() && !watch.isAcknowledged()) {
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuAnchorAck) as String,
            null, :ack, null));
    }

    menu.addItem(new WatchUi.MenuItem(
        WatchUi.loadResource(Rez.Strings.MenuAnchorRadius) as String,
        watch.getRadius().format("%d") + " m", :radius, null));

    // "Anker auf" schreibt ein Ereignis ins Protokoll. Das braucht keine
    // laufende Aufzeichnung mehr, wohl aber einen Toern, zu dem der
    // Eintrag gehoert: wer die Wache ohne je gestartete Aufzeichnung
    // setzt, hat keinen -- dann verspraeche der Menuepunkt etwas, das
    // nirgends ankommt, und es bleibt beim Beenden der Wache.
    //
    // Beim Setzen der Wache wird die Aufzeichnung pausiert oder
    // gespeichert. Pausiert existiert die Session weiter, gespeichert
    // nicht -- das Protokoll des Toerns steht in beiden Faellen noch da.
    if (model.getLogBook().size() > 0) {
        menu.addItem(new WatchUi.MenuItem(
            EventTypes.label(EventTypes.ANCHOR_UP),
            anchorUpHint(model), :anchorUp, null));
    } else {
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuAnchorStop) as String,
            resumeHint(model), :stop, null));
    }

    return menu;
}

//! Untertitel fuer "Anker auf": was ausser dem Protokolleintrag noch
//! passiert.
//!
//! Die Wache endet in jedem Fall. Dazu laeuft eine pausierte Aufzeichnung
//! wieder an -- wer den Anker aufnimmt, faehrt weiter. Wurde die
//! Aufzeichnung beim Setzen der Wache gespeichert, gibt es nichts
//! fortzusetzen und die Zeile bleibt kurz.
function anchorUpHint(model as SailLogModel) as String {
    if (model.isPaused()) {
        return WatchUi.loadResource(Rez.Strings.MenuAnchorUpSubResume) as String;
    }
    return WatchUi.loadResource(Rez.Strings.MenuAnchorUpSub) as String;
}

//! Untertitel fuer das Beenden der Wache: nennt die Nebenwirkung, aber
//! nur wenn es eine gibt -- ohne pausierte Aufzeichnung gaebe es nichts
//! fortzusetzen.
//!
//! Gemeinsam genutzt vom Ankermenue und vom Hauptmenue, damit dort nicht
//! zweierlei steht.
function resumeHint(model as SailLogModel) as String or Null {
    if (!model.isPaused()) {
        return null;
    }
    return WatchUi.loadResource(Rez.Strings.MenuAnchorStopSub) as String;
}

class AnchorMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _model as SailLogModel;

    // Der Ankerplatz, mit dem eine neue Wache gesetzt wuerde. Kommt vom
    // Protokolleintrag "Anchor down" und nicht von der aktuellen Position:
    // bis man das Menue bedient, ist das Boot schon zurueckgefallen.
    private var _lat as Double or Null;
    private var _lon as Double or Null;

    function initialize(model as SailLogModel, lat as Double or Null,
                        lon as Double or Null) {
        Menu2InputDelegate.initialize();
        _model = model;
        _lat = lat;
        _lon = lon;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();

        if (id == :start || id == :startSave) {
            // Neu setzen: der Ankerplatz ist die Position dieses Eintrags.
            // Ob die laufende Aufzeichnung dabei pausiert oder gespeichert
            // wird, entscheidet sich erst beim Bestaetigen des Radius.
            var mode = (id == :startSave) ? :startAndSave : :start;
            var startView = new AnchorSetupView(_model, _lat, _lon, mode);
            WatchUi.switchToView(startView, new AnchorSetupDelegate(startView),
                WatchUi.SLIDE_LEFT);

        } else if (id == :ack) {
            _model.acknowledgeAnchorAlarm();
            WatchUi.popView(WatchUi.SLIDE_DOWN);

        } else if (id == :radius) {
            // Der Ankerplatz bleibt, nur der Kreis aendert sich -- deshalb
            // die gemerkte Position weiterreichen und nicht die aktuelle.
            var watch = _model.getAnchorWatch();
            var view = new AnchorSetupView(_model, watch.getLatitude(),
                watch.getLongitude(), :radius);
            WatchUi.switchToView(view, new AnchorSetupDelegate(view),
                WatchUi.SLIDE_LEFT);

        } else if (id == :anchorUp) {
            _model.addEvent(EventTypes.ANCHOR_UP);
            _model.stopAnchorWatch();
            WatchUi.popView(WatchUi.SLIDE_DOWN);

        } else if (id == :stop) {
            _model.stopAnchorWatch();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
